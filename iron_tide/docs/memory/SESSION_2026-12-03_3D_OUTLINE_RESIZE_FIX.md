# 3D `SubViewport` 动态分辨率变化导致单位/建筑描边错位放大修复（2026-12-03）

## 1. 现象与实锤根因
- **玩家反馈现象**：沙漠地图中 C&C4 GDI 进攻爬行者基地及斗牛犬、乳齿象、泰坦、打击者、狼式、区域装甲兵等全部 3D 单位的黄色己方描边均出现严重异常——描边轮廓被放大至原模型约 1.6×–2.0×、整体向右下偏移，并在右边界与底边界出现笔直的水平/竖直裁切黄线。
- **主根因（`scripts/ui/unit_selection_outline.gd:190-202`）**：
  - `capture_active()` 此前针对 2D SHP 固定尺寸图集换帧做了快路优化：当 `is_same(layer.texture, texture)` 为真且 `destination`/`border`/`alpha`/`color` 不变、仅 `source` 变化时，直接复用缓存的 `layer.inv_tex_size` 计算 `source_region` 并写回 `layer.last_source = source` 后提前返回。
  - C&C4 与 RA3 3D 模型使用动态超采样 `SubViewport`（如爬行者在 `640..1024` 间、单位在 `512..1024` 间随缩放/离屏在 `256..1024` 动态调整 `viewport.size` / `body_mask.size`）。`ViewportTexture` 缩放后仍保持同一对象引用（`is_same == true`），因此当镜头缩小或离屏回屏导致 `viewport.size` 从 `1024` 缩至 `640` / `512` 时，代码命中该快路并拿旧 `inv_tex_size = 1/1024` 乘以新尺寸，算出 `source_region = (0, 0, 0.625, 0.625)` 或 `(0, 0, 0.5, 0.5)`，并因 `layer.last_source` 随后相等而在后续帧永久锁死。
  - 着色器 `shaders/selection_outline.gdshader` 用 `uv = source_region.xy + (p / logical_size) * source_region.zw` 采样，仅取左上角 50%–62.5% 区域拉满整块 `draw_rect`，自然将居中模型的描边放大并推向右下，同时在 `p.x == logical_size.x` 与 `p.y == logical_size.y` 处因 `coverage()` 截断产生笔直的右/底黄边。
- **连带问题**：
  - `begin_known()` 仅检查单位 `_rock_t <= 0.0`，忽略了 `building.gd` / `unit.gd` 实际绘制时的 `_ground_lift_px()` 与单位 `has_slope_pose()` 变换。
  - `ra3_expansion_model.gd` 与 `ra3_unit_model.gd` 在修改 `body_mask.size` 时未同步 `UPDATE_ONCE`、离屏挂起时未挂起 `body_mask`、`frame_phase_exhaust` 改变 `camera.size` 时未同步 `body_mask` 相机；`cnc4_building_model.gd` 改变 `viewport.size` 时未主动 `actor.queue_redraw()`。

## 2. 实际修改入口
- `scripts/ui/unit_selection_outline.gd`：
  - `Layer` 新增 `last_tex_size` 字段；`capture_active()` 对 `ViewportTexture` 实时读取 `texture.get_size()` 并绕过静态图集旧 `inv_tex_size` 快路；当 `ViewportTexture` 尺寸变化时刷新 `inv_tex_size`/`texel_size`，且对全幅 `ViewportTexture`（`source.position == Vector2.ZERO`）恒写入 `source_region = Vector4(0.0, 0.0, 1.0, 1.0)`，彻底杜绝尺寸变化或单帧延迟导致的 UV 失配。
  - `begin_known()` 新增可选参数 `lift_px` 与 `use_body_pose`，在高地抬升与斜坡姿态下与本体绘制矩阵保持一致（平地 0 额外开销）。
- `scripts/units/unit.gd`、`scripts/buildings/building.gd`：绘制入口向 `SelectionOutline.begin_known()` 传入已算好的 `_g_lift` 与 `_has_body_pose`。
- `scripts/units/ra3_expansion_model.gd`、`scripts/units/ra3_unit_model.gd`、`scripts/buildings/cnc4_building_model.gd`：补齐 `body_mask` 尺寸变化 `UPDATE_ONCE`、离屏 `UPDATE_DISABLED`、`frame_phase_exhaust` 相机同步及 `viewport.size` 变更重绘。
- `tests/selection_outline_regression.gd`：扩充 `SubViewport` `1024 → 640 → 512 → 256 → 1024` 连续缩放 `source_region == (0,0,1,1)`、`texel_size` 同步及高地抬升偏移断言。

## 3. 验证方法与范围
- **无头隔离回归**（Godot 4.7.2，隔离 `APPDATA` + `custom_user_dir`）：
  - `res://tests/selection_outline_regression.tscn`：**`EXIT=0, CHECKS=72, FAILED=0`**。
  - `res://tests/friendly_outline_regression.tscn`（含 `attack_outline_regression`）：**`EXIT=0, CHECKS=82, FAILED=0`**。
- **未激活私有隔离桌面真机 GPU 验证**（`tools/windows_isolated_desktop.py`，不切桌面、不弹窗）：
  - 复现 C&C4 GDI 进攻爬行者 + 7 单位（斗牛犬/乳齿象/打击者/泰坦/狼式/2×区域装甲兵）在 `1.8× → 0.9×` 镜头缩放（触发 `1024 → 640 / 512` 动态降采样），`returncode=0`、`godot.log` **0 ERROR**，全部 8 对象 `source_region=(0,0,1,1)`、`texel_size` 与当前 `vp_sz` 精确吻合，目检单张验证画面确认全部黄色描边严丝合缝紧贴模型，无错位、无放大、无边界裁切。
- **未验证/待试玩范围**：高地/斜坡地形与长局多轮连续缩放的有头实机观感待玩家试玩确认。
