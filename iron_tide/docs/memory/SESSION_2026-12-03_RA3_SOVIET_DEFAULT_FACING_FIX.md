# RA3 苏联 3D 建筑默认朝向统一与开局 0° 锁死修复

日期：2026-12-03  
版本：`v0.38`（`iron_tide/project.godot` 保持不变）

## 1. 问题现象与用户需求

在 2D 经典沙漠地图（如 `yr_dryheat`）开局使用「苏联 (RA3)」阵营时，开局预建的 4 座 3D 建筑（建造厂 `R3S_YARD`、反应堆 `R3S_POWER`、兵营 `R3S_BARR`、矿石精炼厂 `R3S_REF`）全部呈现正水平（`0°`）横置姿态，既与 45° 等距地格不对齐，也与底座和出厂方向违和。

用户明确要求：默认朝向应为**斜 45°（`360° - 45° = 315°` / `-45°`）向下**，例如兵营大门朝向屏幕右下方（东南 SE）。

## 2. 查实的双根因

1. **引擎侧渲染同步缺陷（导致开局建筑全部锁死在 `0°` 水平）**
   - `BattleScreen._ready()` 先调用 `battle.setup()` 创建开局 4 座建筑：此时 `Building.setup()` 在 `parent.add_child(b)` 之前就构造了 `Cnc4BuildingModel` 并写入 `hull.rotation.y`；
   - 随后 `BattleScreen._ready()` 挂入 `BattleFramePacing`、开启 `get_tree().physics_interpolation = true` 并调用 `_presentation_owner.reset_physics_interpolation()`；
   - 此前 `Cnc4BuildingModel` 内部 `SubViewport`（`own_world_3d = true`）与 `world: Node3D` 未关闭物理插值，且 `sync_pose()` 在 `is_equal_approx(hull.rotation.y, want_y)` 为真时直接跳过赋值，导致 Godot 4.7.2 渲染服务端中的 3D 节点变换停留在初始 `0°`，直到节点在入树后再次被脏写旋转为止。
2. **数据与默认朝向公式不统一（导致默认角度反向/背对屏幕）**
   - 原 `Ra3SovietLayers.angle()` 使用 `deg_to_rad(ra3_angle + 45.0)`，带入 `Cnc4BuildingModel.sync_pose()` 的 `hull.rotation.y = Iso.eff_angle() - world_angle` 后得到 `-ra3_angle`（符号取反），使原版 XML 中的 `315°` 变成 `+45°`（朝右上背对屏幕）、兵营 `225°` 变成 `+135°`（大门朝左上背对屏幕）；
   - 同时 `Building`、`Battle.set_build_mode()`、`Ra3BuildPreview` 对含 `ra3_angle` 的建筑单独硬编码了 `facing = 0`，与 `Cnc4BuildingModel.DEFAULT_FACING = 1`（东南 SE，`world_angle = +90°`，`hull.rotation.y = 45° - 90° = -45° = 315°`，且奇数朝向自动互换非正方形占地 `4×3 ↔ 3×4`、`6×3 ↔ 3×6`）不一致。

## 3. 实际修改入口

1. `iron_tide/scripts/buildings/ra3_soviet_layers.gd`
   - `angle(_data: Dictionary, facing: int)` 改为 `float(posmod(facing, 4)) * (PI * 0.5)`，与 `Cnc4BuildingModel.angle_for_facing(facing)` 统一；保留 JSON 中的原始 `ra3_angle` 字段不动，不影响 `audit_soviet_t1.py` 等 XML 审计脚本。
2. `iron_tide/scripts/buildings/building.gd`
   - `setup()` 与读档默认朝向恢复取消 `0 if data.has("ra3_angle")` 特例，统一默认 `Cnc4BuildingModel.DEFAULT_FACING`（`1` = 东南 SE，`world_angle = PI * 0.5`，`hull.rotation.y = -45° = 315°`）。
3. `iron_tide/scripts/world/battle.gd`
   - `set_build_mode()` 对含 `ra3_angle` 的建筑改为初始化 `_build_facing = Cnc4BuildingModel.DEFAULT_FACING`。
4. `iron_tide/scripts/world/ra3_build_preview.gd`
   - `_sync_cnc4_ghost()` 默认朝向改为 `Cnc4BuildingModel.DEFAULT_FACING`。
5. `iron_tide/scripts/buildings/cnc4_building_model.gd`
   - 在 `preview_texture()`、`build_fog_snapshot()`、`_build()` 三处为 `SubViewport` 与 `world: Node3D` 显式设置 `physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF`；
   - 在 `sync_pose(force := false)` 中，当 `force` 或角度变化时强制写入 `hull.rotation.y`，在 `hull.is_inside_tree()` 时调用 `hull.force_update_transform()` 并刷新 `SubViewport.UPDATE_ONCE`；
   - 新增 `_ready()`（`call_deferred(&"sync_pose", true)`）与 `_notification(what)`（响应 `NOTIFICATION_RESET_PHYSICS_INTERPOLATION` 时 `call_deferred(&"sync_pose", true)`），根治入树前设角在 2D 地图被锁死在 `0°` 的问题。
6. `iron_tide/tests/ra3_soviet_t1.gd`
   - 更新默认 `_build_facing` 断言为 `Cnc4BuildingModel.DEFAULT_FACING`，并新增开局 4 座建筑（`R3S_YARD`、`R3S_POWER`、`R3S_BARR`、`R3S_REF`）`cnc4_facing == DEFAULT_FACING` 且 `cnc4_world_angle() == PI * 0.5` 的回归断言。

## 4. 测试方法与实测证据

所有验证均在独立隔离 `APPDATA`/`LOCALAPPDATA` 下使用 Godot `v4.7.2.stable` 执行：

- **资源导入**：`godot --headless --path . --import` -> `EXIT=0`（0 ERROR / 0 WARNING）。
- **无头回归**：
  - `res://tests/ra3_soviet_t1.tscn`：`RA3_T1 checks=435 failed=0`（`EXIT=0`）。
  - `res://tests/ra3_3d_build_preview_regression.tscn`：`PASS=8 FAIL=0`（`EXIT=0`）。
  - `res://tests/cnc4_gdi_skirmish_regression.tscn`：`CNC4_GDI_DONE errors=0`（`EXIT=0`）。
  - `tools/ra3_mirage/audit_soviet_t1.py`：`EXIT=0`（XML 原始朝向与施工片段表无破坏）。
  - `res://tests/ra3_t1_economy.tscn`：在补 `if hull.is_inside_tree():` 前单独运行通过（`EXIT=0`）；末轮与其它两个 Godot 进程并发争抢 CPU 时运行至 180s 被超时守卫中断（`coast` 2 趟完成、`yr_isleland` 已采至第 2 趟途中）。
  - `res://tests/ra3_infinity_isle_regression.tscn`：`passed=97 failed=1`，唯一失败项为 `ORCA stays above water surface over deep seabed`（与本次建筑朝向改动无关的既有项）。
- **私有隔离桌面真机 GPU 终验（NVIDIA GeForce RTX 5060 Ti，OpenGL 3.3，1280×720）**：
  - 在 `yr_dryheat` 启动「苏联 (RA3)」开局预建基地，Godot 完整日志 **0 ERROR / 0 WARNING**；
  - 4 座开局建筑全部实测 `facing=1`、`wa_deg=90.0`、`hull_y_deg=-45.0`（`GPU_FINAL ok=4 bad=0`）；
  - 单帧截图目检确认：建造厂斜坡、兵营双扇大门、反应堆正门及矿石精炼厂黄色倒矿台（含两辆出厂采矿车）全部对齐 45° 等距网格并朝向屏幕右下方（`-45°` / `315°`）。

## 5. 待验证与说明范围

- 本次 GPU 终验聚焦 2D 沙漠图开局 4 座核心建筑（建造厂、反应堆、兵营、矿石精炼厂）；其余 RA3 苏联科技线/防御建筑的逐座人工摆放朝向、3D 透视地图多视角旋转与手动按旋转键/拖拽选址观感待实战试玩进一步确认。
- 旧存档若曾显式保存 `cnc4_facing = 0`，读档会尊重原存档朝向；未保存该字段的新建或旧建筑统一按 `DEFAULT_FACING = 1`（东南 SE，`-45°` / `315°`）渲染。
