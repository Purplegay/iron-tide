# RA3 天启坦克磁力鱼叉发光球与 3D 舞台骨骼特效飘移修复（2026-12-03）

## 现象与根因

玩家在 3D 舞台下开启 RA3 天启坦克（`R3APOC`）磁力鱼叉（`soviet_mode = true`）并旋转视角时，炮塔前部鱼叉发射口（`FX_Harpoon`）的黄色发光球（`Sov_Apoc_TB_Glow`，贴图 `FXJapanLaserMuzzle.png`）与火花（`Sov_Apoc_TB_Spark`）会脱离车体，漂浮在天启旁边的空地上。

查实由三层叠加缺陷导致：

1. **`Ra3ExpansionModel.bone_world()` 混入 3D 镜头偏航与 2D 伪高度水平位移**（`scripts/units/ra3_expansion_model.gd`）：
   - `sync_pose()` 为旧 2D SubViewport 将 `hull.rotation.y` 设为 `Iso.eff_angle() + cam_yaw - actor.hull_angle`；`bone_world()` 直接用 `RA2Art.art_dir(draw_rect.position + project(hull.transform * point))` 反解 2D 坐标，既没有消去 `cam_yaw`（导致骨骼坐标随 3D 镜头旋转绕车身公转），又把 `FX_Harpoon` 高度（`y = 19.35`）经等距投影除以 `Iso.K = 0.5` 换算成约 `30 px` 的水平西北偏置。
   - 随后 3D 舞台在 `_draw_crash_particles()` 中再以写死高度 `0.9` 投影这个已被偏移的 2D 坐标，导致光球彻底飘出车外。
2. **磁力鱼叉与炮口/挂点粒子未在 3D 舞台绑定真实 3D 骨骼坐标与 3D 粒子位移**（`scripts/units/ra3_tank_presentation.gd`、`scripts/units/ra3_tank_fx.gd`、`scripts/units/ra3_tank_muzzle.gd`、`scripts/world/ra3_stage_ra3_fx.gd`）：
   - `ra3_tank_presentation.gd` 发射 `Sov_Apoc_TB_Spark`/`Sov_Apoc_TB_Glow` 时传入 `unit.hull_angle`（应为炮塔朝向 `unit.turret_angle`），且未传递骨骼锚点。
   - `_draw_crash_particles()` 此前只用 2D 等距固定视角算出的 `sp.position` 叠加到写死高度 `0.9` 的 `base` 上，忽略 3D 镜头偏航、俯仰与骨骼真实高度。
3. **`R3APOC` 损坏挂点 `FX_BONE01` 与主炮开火闪光同样依赖 `bone_world()`**：
   - `FX_BONE01` 使用硬编码车体局部坐标 `apoc_damage_socket`，同样受 `hull.transform` 影响。

## 实际改动入口

- `scripts/units/ra3_expansion_model.gd`：新增 `local_world(point: Vector3)`，在 `Ra3World3DStage.stage_active_for_actor(actor)` 时按真实水平投影 `actor.global_position + Vector2(p.x, p.z).rotated(actor.hull_angle) * 1.5` 输出 2D 地面投影（保留 2D 模式原有等距逻辑不变），`bone_world()`（兼容大小写）与 `muzzle()` 的 C&C4 分支统一复用。
- `scripts/world/ra3_world_3d_stage.gd`：新增 `actor_local_pos_3d(id, local_pt)`，支持非骨骼局部挂点（如 `R3APOC` `FX_BONE01`）直接换算 3D 世界坐标。
- `scripts/units/ra3_crash_fx.gd`、`scripts/units/ra3_tank_muzzle.gd`、`scripts/units/ra3_tank_fx.gd`：增加轻量可选 3D 锚点属性（`anchor_actor_id`、`anchor_bone`、`anchor_follow`、`anchor_pos_3d`、`has_anchor_3d`、`offsets_in_stage_3d`）；`Ra3TankFx._init()` 开启 `offsets_in_stage_3d = true`，`event`/`emit_entries` 在 3D 舞台激活时记录精确 3D 骨骼或局部挂点锚点。
- `scripts/units/ra3_tank_presentation.gd`、`scripts/units/ra3_soviet.gd`：
  - `R3APOC` 磁力鱼叉发光球改为传入 `unit.turret_angle` 并启用 `anchor_bone = "FX_HARPOON", anchor_follow = true`；
  - `R3APOC`/`R3TESLA`/`R3REAPER` 排烟、履带扬尘与损坏烟火接入 3D 骨骼或 `apoc_damage_socket` 快照锚点；
  - `R3APOC` 主炮开火传入 `FX_MUZZLEFLASH01/02` 3D 锚点。
- `scripts/world/ra3_stage_ra3_fx.gd`：`_draw_tank_muzzle()` 优先使用 `fx.anchor_pos_3d`；`_draw_crash_particles()` 优先跟随/使用 3D 骨骼锚点，并按 `offsets_in_stage_3d` 将粒子三维位移与重力直接投射到 3D 舞台世界坐标后经 3D 相机投影。

## 验证范围与未验证项

- **已验证（无头隔离环境，Godot 4.7.2 控制台版）**：
  - 8 个涉及脚本全部零编译错误加载；
  - 专项校验场景 `verify_apoc_harpoon.tscn` 通过（`ALL_APOC_HARPOON_3D_CHECKS_PASSED`，覆盖 `Ra3TankFx.offsets_in_stage_3d`、`Ra3TankMuzzle` 锚点字段、`Ra3World3DStage.actor_local_pos_3d()` 及多车体角度下 3D 舞台水平投影恒等式校验误差 `< 1e-5`）；
  - `apoc_fire_fx_regression.tscn` 无头运行零报错退出。
- **待实机验证**：
  - 有头 3D 战场中打开天启磁力鱼叉并在旋转/缩放镜头与炮塔转动时的实机贴合观感（注：截图中天启背后的恶魔翼与炉渣收集链支架为玩家当前存档 `iron_tide_meta.json` 中自配的装饰挂件）。
