# RA3 3D 地图选择圆圈与移动单位 15 Hz 卡顿修复记录

- **日期**：2026-12-03
- **当前版本**：`v0.38`（`iron_tide/project.godot`）

## 1. 现象与根因

玩家在 RA3 3D 透视地图（`Ra3World3DStage`，如无限岛等起义 3D 地图）选中高速移动单位（如 GDI 奥卡战机 `C4GDI_ORCA`）并下达移动指令时，画面中相机、水面、植被和指令涟漪均按屏幕满帧率（60+ FPS）运行，但**绿色选择圆圈及移动单位位置仅以 15 FPS 阶梯跳动**，肉眼明显感觉“圆圈帧数跟不上”。

查实机制如下：
1. `BattleFramePacing` 将战场逻辑帧率设为 `Engine.physics_ticks_per_second = 15`，并开启 `get_tree().physics_interpolation = true`；同时将 `BattleScreen.physics_interpolation_mode` 设为 `OFF`，仅让 2D `Unit` 显式设为 `ON` 并通过 `Unit.motion_pose`（`presentation_position()` / `hull()` / `turret()`）在 2D 模式下做全渲染帧率插值。
2. 在 RA3 3D 地图（`Ra3World3DStage`）中，3D 舞台节点（`_root_3d`、`UnitProxy_*`、`_overlay_2d`）全部继承 `OFF`，且 `Ra3World3DStage` 全链路直接读取 15 Hz 的逻辑属性 `u.global_position`、`u.hull_angle`、`u.turret_angle`，完全未接入 `Unit.motion_pose` 物理插值：
   - `_draw_screen_overlay()` 中的地面选择圆圈 `feedback.draw_ring()` 与血条/弹药条投影直接用 `u.global_position`；
   - `_update_unit_proxy()`、`_place_world_model()`、`_sync_vehicle()`、`_spawn_unit_proxy()` 直接用 `u.global_position` 与 `u.hull_angle` / `u.turret_angle`；
   - `MovementOrderPreview.routes()` 直接用 `unit.global_position` 作为移动虚线起点。
3. `ra3_stage_feedback.gd` 的 `draw_ring()` 原实现每圈每帧循环 65 次调用 `Vector2.from_angle`、`rotated(-Iso.ANGLE)`、`get_global_rect()`，且未对相机背后顶点做分段跳过，存在冗余 GDScript 开销与越界拉线风险。
4. `Unit._physics_process()` 原先在 `cnc4_deploying_left` / `R3S_` `T1.tick` 等早退分支之后才捕获 `motion_pose.previous_*`，可能导致部署等早退态残留上一物理步坐标并在插值期间轻微抖动。

## 2. 实际修改入口

- `iron_tide/scripts/world/ra3_world_3d_stage.gd`
  - 新增 `_unit_interp_blend(u)`、`actor_visual_position(actor)`、`unit_visual_hull(u)`、`unit_visual_turret(u)`：仅在 `ready_ok`、未暂停（`not battle.paused`）且 `u.can_process()` 时采用 `u.motion_pose` 按 `Engine.get_physics_interpolation_fraction()` 平滑插值，严禁回灌任何战斗逻辑坐标。
  - 将 `_draw_screen_overlay()`（选择圆圈与血条/弹药条）、`_update_unit_proxy()`、`_place_world_model()`、`_sync_vehicle()`、`_spawn_unit_proxy()`、`actor_in_view()` 及 `pick_actor_at_screen()` 回退分支统一切换至渲染插值位姿，确保选择圆圈、3D 模型、黄色描边、血条与移动路线锁定在同一满帧率插值位姿。
- `iron_tide/scripts/world/movement_order_preview.gd`
  - 为 `routes(world, interpolated := false)` 增加可选渲染插值参数（默认 `false` 保持逻辑断言兼容），启用时虚线起点及移动目标终点随 `presentation_position()` 平滑推进。
- `iron_tide/scripts/world/ra3_stage_feedback.gd`
  - 调用 `Preview.routes(world, not world.paused)` 与选择圆圈圆心同步。
  - 优化 `draw_ring()`：预计算 64 段单位圆顶点表，单圈只计算一次 `world_2d_to_3d_xz` 与视口矩形缩放，并分段跳过位于相机背后的顶点。
- `iron_tide/scripts/units/unit.gd`
  - 将 `_physics_process()` 中的 `motion_pose.previous_*` 快照提前到方法入口，消除部署等早退态残留旧位姿。
- `iron_tide/tests/ra3_infinity_isle_regression.gd`
  - 新增 `_check_stage_interpolation()`（7 项断言），验证 0.0 / 0.25 / 0.50 / 0.75 / 1.0 插值分数下圆圈中心、UnitProxy、车体/炮塔朝向、移动虚线起点同步平滑推进、暂停冻结无抖动、相机背后圆环安全跳过与部署早退刷新位姿。

## 3. 验证方法与范围

- **已实测（无头隔离存档，Godot 4.7.2）**：
  - `tests/ra3_infinity_isle_regression.tscn`：**`passed=77 failed=0`**（`EXIT=0`，含新增 7 项插值与 `draw_ring` 专项断言，零报错）；
  - `tests/unit_presentation_regression.tscn`（`CodexIronTideValidation` 隔离目录）：**`failed=0`**（`EXIT=0`，确认 2D 单位插值呈现无回归）；
  - `--check-only scripts/world/ra3_world_3d_stage.gd`：`EXIT=0`。
- **未验证范围**：
  - 有头真实 GPU 窗口下 60/120+ FPS 连续飞行的肉眼观感与大量选中单位同屏时的实测帧时间，待玩家实机试玩确认。
