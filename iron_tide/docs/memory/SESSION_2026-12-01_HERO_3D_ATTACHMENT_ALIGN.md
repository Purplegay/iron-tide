# 2026-12-01 3D 英雄列传/后花园炉火贴图与挂件错位修复记录

## 玩家反馈现象
- 在 3D「后花园」（`★ 炉火` 单独观察）中，炉火（`E2`）行走时身体朝左伸枪，双排气炉匣（`ember_furnace.svg`）却悬空飘在人物左侧枪口前方，铜钢护肩（`ember_pauldron.svg`）浮在人物胸前，贴图未完整贴合身体。

## 查实的四项根因
1. **2× 高清细节页缺失水平裁剪偏移 `off_x`**
   - `scripts/chronicles_tps/sprite_billboard.gd` `_apply_frame()` 在使用 2× 细节页（`E2.json` 的 `crop_pos` / `crop_size`）时，仅计算 `off_y` 并写入 `sprite_mesh.position = Vector3(0.0, quad_center_y + off_y, 0.0)`，水平偏移 `off_x` 直接置零。
   - 当步兵处于伸枪、迈步、卧倒等非对称帧时（如 `E2` 朝左持枪帧实测 `off_x = -0.237 m`，爬行帧水平偏移可达 10 原版像素），身体被强制居中，但挂件（`pixel_to_billboard_offset`）与卧倒金鳞甲（`prone_armor_mesh`）仍在未裁剪原帧坐标系下定位，导致明显错位。
2. **8 朝向映射顺逆时针写反**
   - 核对原版 `assets/ra2/detail/E2_0.png` 与 2D `scripts/units/hero_armor.gd`，RA2 步兵 SHP 帧序为 **逆时针**：`0=N(上), 1=NW(左上), 2=W(左), 3=SW(左下), 4=S(下), 5=SE(右下), 6=E(右), 7=NE(右上)`。
   - `sprite_billboard.gd` `_compute_relative_facing()` 原实现按顺时针写了 `atan2(sx, -sy)`，且使用 `camera_pos - global_position` 与 shader 的 `INV_VIEW_MATRIX[2]` 存在偏心夹角差。结果角色向右走时身体播成朝左（`idx=2`），挂件按真实朝右计算后背，导致炉匣直接跑到枪口正前方。
3. **护肩左肩向量符号反置**
   - 原版 2D `hero_armor.gd` 为 `shoulder = Vector2(forward.y, -forward.x)`（左肩）。
   - `scripts/chronicles_tps/hero_3d_visual.gd` 原实现误写成 `Vector2(-sy, sx)`，左右侧与前后遮挡判断完全颠倒，护肩垂直中心亦未计入原版 `Rect2(-6.25, -6, 12.5, 14)` 的 `+1.0 px` 偏移。
4. **挂件未锁定当前播放帧的真实姿态朝向**
   - 原实现使用连续 `actor_forward` 计算挂件，导致旋转视角时挂件早于 45° 离散切帧漂移，且播放单朝向动画（`Idle1` / `Idle2` / `Cheer` / `Paradrop`）时挂件仍随 `yaw` 乱转。

## 实际修改文件
- `shaders/tps_billboard_remap.gdshader`：新增 `uniform vec2 quad_offset = vec2(0.0, 0.0);`，在 `billboard_y` 顶点变换中按 `right * quad_offset.x + up * quad_offset.y` 平移公告板，不受父节点旋转影响。
- `scripts/chronicles_tps/sprite_billboard.gd`：
  - 新增 `_camera_axes_xz()` 优先取活跃 3D 相机水平 `basis.z` 与 shader 同源；
  - 修正 `_compute_relative_facing()` 为 `atan2(-sx, -sy)`（匹配 RA2 逆时针 8 朝向），并补齐降级 VXL 的 `facing_offset`；
  - `_apply_frame()` 对 2× 细节页同步写入 `quad_offset = Vector2(off_x, off_y)`，未命中细节页时归零。
- `scripts/chronicles_tps/hero_3d_visual.gd`：
  - 新增 `_resolve_pose_bearing()` 复用 `HeroArmor.IDLE_BEARINGS`、单朝向序列固定正面 `4.0` 与 8 方向离散 `last_facing`；
  - 用 `Vector2.UP.rotated(-bearing * TAU / 8.0)` 与 `shoulder2 = Vector2(f2.y, -f2.x)` 完全对齐原版 2D `hero_armor.gd`，对齐护肩垂直中心 `head_px.y + 11.0`，并将初始挂件设为隐藏直到首帧定位。
- `tests/chronicles_tps_regression.gd`：升级 8 朝向精确逆时针映射、2× `quad_offset` 水平/垂直裁剪偏移及炉火四正朝向 + 单朝向 `Cheer` 挂件逐像素对齐与前后遮挡回归断言。
- `../docs/CHANGELOG.md`、`../README.md`：同步 v0.36 更新记录。

## 验证范围与结果
- 引擎与环境：`%LOCALAPPDATA%\Programs\Godot\Godot_v4.7.2-stable_win64_console.exe`，隐藏窗口无头模式，独立 `%TEMP%\CodexIronTideValidation\*` 隔离 `APPDATA` 存档。
- 实测通过 `res://tests/chronicles_tps_regression.tscn`：**226 / 226 项通过，0 失败，stderr 为空**（包含实测 `FireUp` 朝左 2× 帧 `quad_offset = (-0.237, 0.711)m` 精确匹配、逆时针 8 朝向全匹配、四正朝向与 `Cheer` 挂件零偏移同遮挡）。
- 待验证范围：有头实机窗口下 3D 后花园与 TPS 战场中炉火行走、转视角、挥手与卧倒的实际贴合观感待试玩确认。
