# C&C4 泰伯利亚矿晶搬运跳跃位移与即时交付修复（v1.00.14.02）

## 问题现象
- 玩家反馈在遭遇战中搬运 C&C4 GDI 绿色泰伯利亚矿晶回基地（出生返还区）时，RA2 等距地图上矿晶会一跳一跳地瞬移位移。

## 查实根因
1. **RA2 等距地图 0.20 秒跳帧**：[cnc4_supplies.gd](../../scripts/rules/cnc4_supplies.gd) 使用 `ground.clock = 0.20` 节流轮询，且仅在 `clock <= 0` 时调用 `display.sync(ground, world)` → `queue_redraw()`；[cnc4_supply_display.gd](../../scripts/world/cnc4_supply_display.gd) 没有 `_process()` 驱动重绘，导致单位每帧平滑移动时头顶矿晶每 0.20 秒才瞬移更新一次。
2. **返还区交付延迟与残留**：单位进入出生点 `RETURN_RADIUS`（125px）后须等到下一个 0.20 秒时钟节点才清除 `cnc4_crystal` 并刷新显示；携带者被击杀时 `on_kill` 清除 `cnc4_crystal` 后未即时同步显示层，且绘制端未校验 `AlliedAbilities.alive(carrier)` 与 `carrier.special.has("cnc4_crystal")`。
3. **高程/视角偏移**：RA2 地图绘制未叠加 `world.ground_lift_px()` 与单位 `_visual_lift()`，且未监听 `Events.view_changed`。
4. **RA3 3D 舞台调用顺序**：[ra3_world_3d_stage.gd](../../scripts/world/ra3_world_3d_stage.gd) 的 `_process()` 在 `_sync_entities()` 之前调用 `supplies.sync_stage(self)`，存在 1 帧滞后。

## 实际改动
- [scripts/world/cnc4_supply_display.gd](../../scripts/world/cnc4_supply_display.gd)：
  - 在 RA2 等距地图有单位携带矿晶时开启 `set_process(true)` 按帧 `queue_redraw()`，全部交付/空载后自动关闭 `set_process(false)`；RA3 3D 舞台激活时始终关闭 2D `_process` 与 `_draw`（保持双路严格分流）。
  - 监听 `Events.view_changed` 并在 `_exit_tree()` 断开。
  - 新增 `_item_draw_pos_ra2()`，叠加地形高程 `ground_lift_px` 与单位 `_visual_lift()`，返还圈同步应用高程偏移。
  - 2D `_draw()` 与 3D `sync_stage()` 统一使用 `_carrier_active()` 校验存活与 `cnc4_crystal` 标记，交付/阵亡后立即隐藏。
- [scripts/rules/cnc4_supplies.gd](../../scripts/rules/cnc4_supplies.gd)：
  - 抽离 `_deliver_crystal()` 与 `_sync_display()`；在 `ground` 中维护可序列化的 `carriers_active` 标记（兼容缺键旧档）。
  - 节流窗口内若 `carriers_active == true`，仅对携带单位做即时返还判定，进入返还区当步结算升级点并立即同步显示；无携带者时保持原 0.20 秒零额外遍历开销。
  - `on_kill()` 清除阵亡单位携带的水晶后立即同步显示。
- [scripts/world/ra3_world_3d_stage.gd](../../scripts/world/ra3_world_3d_stage.gd)：将 `supplies.sync_stage(self)` 移至 `_sync_entities(sim_dt)` 之后。
- [tests/map_render_split_regression.gd](../../tests/map_render_split_regression.gd)、[tests/cnc4_gdi_skirmish_regression.gd](../../tests/cnc4_gdi_skirmish_regression.gd)：补充 2D 每帧跟随开关、坐标对齐、3D 分流禁用 2D 更新、交付立即隐藏与 0.05 秒窗口即时结算断言。

## 验证结果与边界
- **已完成（隔离 `APPDATA` 无头实测）**：
  - Godot 4.7.2 `--headless --import`：退出码 `0`，0 错误。
  - `res://tests/map_render_split_regression.tscn`：`checks=188 failed=0`。
  - `res://tests/cnc4_growth_regression.tscn`：`checks=84 failed=0`。
  - `res://tests/cnc4_mining_regression.tscn`：`errors=0`。
  - `res://tests/cnc4_gdi_skirmish_regression.tscn`：`errors=0`。
- **待验证范围**：有头 GPU 窗口下 RA2 等距含坡地图与 RA3 3D 地图实际搬运/交付矿晶的实机目检观感尚未执行。
