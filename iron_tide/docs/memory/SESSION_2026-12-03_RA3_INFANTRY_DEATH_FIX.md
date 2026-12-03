# RA3 步兵死亡动画与 3D 舞台死亡渲染修复记录（2026-12-03）

## 问题根因（查实机制）

RA3 苏联 7 种步兵（`R3S_BEAR`、`R3S_CONS`、`R3S_FLAK`、`R3S_ENG`、`R3S_TROOP`、`R3S_NAT`、`R3S_DESOL`）及 C&C4 扩展步兵（`C4GDI_ENGINEER` / `ENFORCER` / `DEFENDER` / `CAPTAIN`）共用 `cnc4_model` 与 `Cnc4GdiFx.spawn_unit_death` 死亡演出链路，存在 6 处叠加缺陷：

1. **死亡剪辑名称不匹配**：`Cnc4UnitDeathNode.setup()` 仅查找 `["DIEA", "DIEB", "DIEC", "DIED"]`，但除战熊（`R3S_BEAR`）外其余 6 种 RA3 步兵在原版 SDK XML（`../refs/ra3-sdk/unpacked/XMLFiles/Soviet/Units/Soviet*Infantry.xml`）及资产包中的死亡动作名均为 `DTBA/DTBB/MDTBA/MDTBB/DTFA/DTPA/DTKA/SDIA/RNDA/WDIEA/DIEE/DIEF/SDIEA` 等，导致 6 种步兵全部跌入无剪辑载具分支（定格倾斜下沉 + 大爆炸 + 刷出 GDI 金属残骸）。
2. **步兵判定硬编码**：`Cnc4UnitDeathNode` 3 处 `is_inf` 判断硬编码为 `uid in ["C4GDI_TROOPER", "C4GDI_COMMANDO"]`，导致全部 RA3 步兵（含战熊）与其余 C&C4 步兵被误当成载具：死亡过程连环爆炸、刷出 `Cnc4Wreck3D` 坦克残骸、强设破损焦黑着色（`dark = 0.55`）并切破损贴图；同时 `ra3_expansion_model.gd` 半血损伤未过滤步兵。
3. **释放后访问 `actor` 崩溃**：`R3S_CONS`（126 动画）与 `R3S_FLAK`（109 动画）的全部剪辑均包含武器显隐 `Visibility` 通道。`Unit._die()` 在生成死亡节点后立刻 `queue_free()`，下一帧 `_sample_channels()` 执行 `if actor.data.has("ra3_source")` 直接访问已释放对象，导致动画卡死。
4. **双死亡动画叠加**：`Unit._die()` 在 `Cnc4GdiFx.spawn_unit_death(self)` 接管后未短路，继续执行 `yr_death_fx.play(..., effect)`，导致步兵受火焰/电击击杀时 3D 倒地与 RA2 2D 死亡精灵同框叠加。
5. **3D 舞台死亡贴片突变**：`Ra3World3DStage` 下存活步兵走 `_sync_cnc4_geometry` 真 3D 透视渲染，死亡后却由 `ra3_stage_feedback.gd` 改画 `SubViewport` 2D 覆盖层贴片，且写死发黑不淡出 `Color(0.65, 0.62, 0.58, 0.92)`，视角、光照、遮挡均突变。

## 实际修改入口

- `scripts/units/ra3_expansion_model.gd`：缓存 `_is_ra3_source`，`_sample_channels()` 改用缓存值脱离 `actor` 安全采样；步兵半血不触发载具受损黑烟与破损贴图；`sample_cnc4_death()` 隐藏受损/蓄力灯光并支持 `render_viewport` 控制，新增 `sync_death_yaw()`。
- `scripts/units/cnc4_gdi_fx.gd`：新增 `pick_infantry_death_clip()`，严格对照原版 RA3 XML 覆盖全部 7 种 RA3 步兵（含 `t1_mode` 燃烧瓶/磁雷/溅射模式、水中 `WDIA`/`WDIEA`、移动 `RNDA`/`RUNDA`/`MRNDA`/`SRNDA`、压制 `SDIA`/`MSDIA`、碾压 `CDTA`/`MCDTA`/`SCDTA`、近战咬死 `BITD`/`MBITD`、火焰 `DTFA`/`MDTFA`、激光/爆 `DTPA`/`MDTPA`、电击/斩击 `DTKA`/`MDTKA`）及 C&C4 步兵；改用 `AlliedAbilities.infantry(unit)` 判定，去除步兵爆炸/金属残骸/焦黑，加入火焰与电击死亡粒子、倒地停留后平滑下沉/淡出与 `render_tint()` / `current_lift()`。
- `scripts/units/unit.gd`：`spawn_unit_death(self, killer)` 传入击杀者，3D 死亡节点接管后直接 `queue_free(); return`，不再叠播 RA2 2D 步兵死亡精灵。
- `scripts/world/ra3_world_3d_stage.gd` & `scripts/world/ra3_stage_feedback.gd`：新增 `_death_proxies` 与 `_sync_death_proxies()`，在 3D 舞台内原生同步 `Cnc4UnitDeathNode` 的 3D 骨骼网格、子件 `Visibility`、贴地/贴水与下沉，避免跳变与前后遮挡穿帮；2D 覆盖层自动跳过已由真 3D 渲染的节点，回退分支改用 `render_tint()` 并同步 `stage.cam_yaw`。
- `tests/ra3_infantry_death_regression.gd` / `.tscn`：新增专项无头回归测试。

## 验证方法与范围

- **无头隔离实测（Godot 4.7.2，隔离 `APPDATA`）**：
  - `res://tests/ra3_infantry_death_regression.tscn`：全部 104 项断言通过（`RA3_INF_DEATH_ERRORS 0`，0 `SCRIPT ERROR`），覆盖 7 种 RA3 步兵 43 组状态剪辑映射、C&C4 步兵映射、实局挂载 3D 骨骼模型并 `queue_free()` 释放 `Unit` 后全程推进至下沉销毁、零金属残骸、零载具爆炸、零 RA2 2D 精灵叠播。
  - `res://tests/ra3_soviet_t1.tscn`：`RA3_T1 checks=388 failed=0`。
  - `res://tests/ra3_soviet_tech.tscn`：`TECH checks=829 failed=0`。
- **待验证范围**：有头真机 3D 舞台（旋转镜头/水中/火焰死亡）与 2D 经典地图的实机动画观感待试玩复核。
