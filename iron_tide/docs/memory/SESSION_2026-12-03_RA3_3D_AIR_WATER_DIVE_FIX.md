# 3D 战场空军/两栖单位飞入深海「直接潜水」排查与修复（2026-12-03）

## 现象与玩家截图核对
- 在 RA3 3D 透视地图（含雪地海岸/深海水域，如 `ra3_blitzens_back` / `ra3_cold_showdown` / `ra3_infinity_isle` 等）中，C&C4 GDI 空中编队（奥卡战机、科迪亚克、大天使等）飞离岸崖进入海面后直接潜入水下：
  - 机身位于海面 `water_y_3d` 以下，被海面/水下延迟着色器叠加水色与波纹；
  - 绿色选中圈仍按水面基准绘在海面上，血条/弹药护盾条按 `world_2d_to_screen(vis_pos, 9.5)`（内部 `on_water=true`）浮在半空，与水下机身明显脱节；
  - 阴影落在下方海床上。

## 查实根因
- RA3 3D 地图的水面高度 `water_y_3d` 一般为 `-1.0` ~ `-1.5`，而深海海床高度 `height_enc_min` 为 `-14.0` ~ `-21.0`（水深 `13` ~ `20` 个 3D 单位）。
- `Ra3World3DStage.world_2d_to_3d(pos_2d, on_water, extra_y)` 仅在 `on_water == true` 时执行 `gy = maxf(gy, water_y_3d)`；否则直接取海床高度 `get_height_at(xz.x, xz.y)`。
- 此前 `scripts/world/ra3_world_3d_stage.gd` 的 `_place_world_model`、`_spawn_unit_proxy`、`_update_unit_proxy` 与 `actor_in_view` 均只对 `u.is_naval` 传入 `on_water = true`：
  - **空中单位（`u.is_air`）**：以海床 `-14 ~ -20` 为基准再加 `actor._visual_lift() / world_px_per_3d`（C&C4 战机约 `5.33`）或 `7.0`（RA2 2D 空军），最终高度约 `-7 ~ -14.7`，远低于水面 `-1.0`，直接潜入深海；
  - **两栖/气垫单位（`u.is_amphibious` / `u._hover_locomotor`）**：入水后同样跌至海床，且 `follows_slope` 按海床坡度倾斜；
  - **滞空/跳跃/伞降/磁力抬升单位（`t1_jump`、`t1_fall_rate`、`para_height`、`psi_air_pull`、`r3p_mag_lift`）**：跨水面跳跃/空降时会下陷至海床基准；
  - **带 `_cnc4_model` 的水上建筑（`b._on_water` / `water_bound`）**：进入 `_place_world_model` 时因 `actor is Unit` 为 `false` 也被覆盖为海床基准；
  - 同步查出同类未锁水面的 3D 附属物：`cnc4_mining_drone.gd`（采矿无人机跨海）、`cnc4_supply_display.gd`（水晶携带与掉落）、`ra3_stage_projectiles.gd`（制导/抛射体最低高度钳位）。

## 实际修改入口
- `scripts/world/ra3_world_3d_stage.gd`
  - 新增 `_unit_is_elevated(u)` 与 `_actor_uses_water_surface(actor)`，统一覆盖海军（`is_naval`）、空军（`is_air`）、两栖（`is_amphibious`）、气垫（`_hover_locomotor`）、滞空状态与水上建筑（`_on_water` / `water_bound`）。
  - `_place_world_model` 改以 `_actor_uses_water_surface(actor)` 决定水面钳位；当 `on_water and gy < water_y_3d` 时关闭 `follows_slope`，确保两栖单位在陆地斜坡正常贴坡、入水后水平浮于 `water_y_3d`，空军与滞空单位严格保持在 `maxf(gy, water_y_3d) + lift` 上方。
  - `_spawn_unit_proxy`、`_update_unit_proxy`、`_spawn_building_proxy`、`_update_building_proxy` 与 `actor_in_view` 统一改用 `_actor_uses_water_surface`。
- `scripts/world/cnc4_mining_drone.gd`：3D 舞台坐标改为 `world_2d_to_3d(global_position, true, altitude / stage.world_px_per_3d)`。
- `scripts/world/cnc4_supply_display.gd`：携带与地面补给 3D 坐标统一传入 `on_water = true`。
- `scripts/world/ra3_stage_projectiles.gd`：制导/抛物弹道最低高度钳位改为 `maxf(get_height_at(...), stage.water_y_3d) + 0.4`。
- `tests/ra3_infinity_isle_regression.gd`：在 `_check_stage_models` 新增深海高度（`water_y_3d = -1.0`、海床 `-16.0 ~ -10.0`）回归断言，覆盖 `C4GDI_ORCA`、`C4GDI_KODIAK`、`R3HARBINGER`、`ORCA`（2D 牌板）、`R3S_BEAR`（两栖水平浮水）及 `t1_jump` 跳跃单位。

## 验证方法与结果
- Godot 4.7.2 无头隔离存档（`APPDATA=C:\Users\admin\IronTide\tmp_test_appdata`）：
  - `res://tests/ra3_infinity_isle_regression.tscn`：**`passed=96 failed=0`**，0 脚本/引擎报错；
  - `res://tests/cnc4_mining_regression.tscn`：**`MINE DONE errors=0`**。
- 未验证范围：有头实机雪地海湾地图多机编队飞越海岸线与水下阴影/反射观感待玩家实机试玩确认。
