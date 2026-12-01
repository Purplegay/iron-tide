# 开启 Auto W 性能优化交接快照（O115 基线）

- **最新冻结基线**：第二十一批（`O112–O115`，已双向同步至隔离源码 `c:\Users\admin\IronTide\.validation\opt-20261130-1310\source\` 与生产仓库 `c:\Users\admin\IronTide\iron_tide\`）。
- **详细批次报告**：[SESSION_2026-12-01_PERF_BATCH_O112_O115.md](SESSION_2026-12-01_PERF_BATCH_O112_O115.md)
- **最新原生采样目录**：`C:\Users\admin\IronTide\.validation\opt-20261130-1310\auto-w-after-o115-native-1.5x`（`305` 帧，`gameplay_self = 65.35 ms/f`，`otherCPU(meas) = 22.1%`，0 报错，`auto_w_disabled=false`）。
- **最新 Release 无头目录**：
  - 1.5×：`auto-w-after-o115-rel-1.5x`（`19.03 FPS` / P50 `55.70 ms` / P95 `78.34 ms` / 慢帧 `79.7%` / `446` 步 / `89.31s` / `otherCPU 23.0%`）
  - 1.0×：`auto-w-after-o115-rel-1.0x`（`26.38 FPS` / P50 `41.92 ms` / P95 `67.31 ms` / 慢帧 `77.5%` / `448` 步 / `59.89s` / `otherCPU 23.4%`）

## O115 剩余 Top 25 玩法自耗时热点（第二十二批 `O118+` 候选入口）

1. `unit.gd::Unit._physics_process`：`341.6/f` | `40.909 inc` | `3.960 self`（6.1%）
2. `unit.gd::Unit._fire_shot`：`3.6/f` | `3.541 inc` | `2.181 self`（3.3%，含 Inviso 弹药 `add_child` 同步触发 `Projectile._ready -> _explode`）
3. `battle.gd::Battle.actor_visible_to`：`546.4/f` | `1.803 inc` | `1.349 self`（2.1%）
4. `battle.gd::Battle._draw_hp_overlay`：`1.0/f` | `4.029 inc` | `1.340 self`（2.1%）
5. `building.gd::Building._process`：`300.4/f` | `8.314 inc` | `1.253 self`（1.9%）
6. `fog_of_war.gd::rebuild`：`0.5/f` | `9.278 inc` | `1.122 self`（1.7%）
7. `battle.gd::Battle._update_depth_order`：`1.0/f` | `1.036 inc` | `0.788 self`（1.2%）
8. `unit.gd::Unit._slide_across_bridge_layers`：`64.6/f` | `1.563 inc` | `0.781 self`（1.2%）
9. `unit.gd::Unit._sync_special_flags`：`463.9/f` | `0.791 inc` | `0.770 self`（1.2%）
10. `fog_of_war.gd::_publish_combat_sight`：`0.6/f` | `1.911 inc` | `0.694 self`（1.1%）
11. `battle.gd::Battle.actor_alive`：`1657.7/f` | `0.688 inc` | `0.688 self`（1.1%）
12. `held_sight_leases.gd::expire`：`2.3/f` | `0.937 inc` | `0.671 self`（1.0%）
13. `unit.gd::Unit._tick_skills`：`315.8/f` | `1.772 inc` | `0.629 self`（1.0%）
14. `fog_of_war.gd::SightBatch.rasterize`：`1.1/f` | `1.121 inc` | `0.624 self`（1.0%）
15. `unit.gd::Unit._refresh_target`：`108.6/f` | `3.826 inc` | `0.618 self`（0.9%）
16. `ai_unit_dispatch.gd::_begin`：`2.0/f` | `0.737 inc` | `0.604 self`（0.9%）
17. `fog_of_war.gd::_apply_live_masks`：`0.5/f` | `0.613 inc` | `0.602 self`（0.9%）
18. `unit_selection_outline.gd::capture`：`156.3/f` | `0.627 inc` | `0.596 self`（0.9%）
19. `minimap.gd::MiniMap._draw`：`0.3/f` | `1.101 inc` | `0.582 self`（0.9%）
20. `fog_of_war.gd::SightBatch.raster_vacated_bytes`：`37.6/f` | `0.577 inc` | `0.577 self`（0.9%）
21. `unit.gd::Unit._traffic_collision_exceptions`：`65.0/f` | `0.733 inc` | `0.510 self`（0.8%）
22. `fog_of_war.gd::SightBatch.raster_disc`：`60.8/f` | `0.491 inc` | `0.491 self`（0.8%）
23. `shp_detail.gd::draw`：`183.5/f` | `1.559 inc` | `0.480 self`（0.7%）
24. `fog_of_war.gd::_hold_vacated_scouts`：`0.5/f` | `1.581 inc` | `0.460 self`（0.7%）
25. `infantry_idle.gd::tick`：`175.8/f` | `0.567 inc` | `0.409 self`（0.6%）

## 关键工程经验备忘（防重复踩坑）
- **Godot 4 `get_meta(key, null)` 陷阱**：默认参数传 `null` 会被 C++ 判定为未传默认值并刷屏 `ERROR: The object does not have any 'meta' values...`；须传非 null 哨兵（如 `false`）配合 `is Dictionary` 校验。
- **Godot 4 内置算子 vs GDScript 标量展开**：`Transform2D * Vector2` 与 `Vector2.distance_squared_to()` 在简单循环中往往快于 GDScript 拆 4–6 个标量浮点算术（已由 O116 `+4.79%`、O117 `+2.57%` 实证），改前必做同进程 ABBA。
- **隔离版 vs 生产版 `unit_status.gd`**：生产版 `draw_world` 早已精简为仅显示超时空恢复倒计时，隔离版仍保留旧 `world_icons` 逻辑（`1.024 ms/f`）；禁止通过改动隔离版显示行为来虚增帧率，须始终以同源 0 差异优化推进。
- **专项回归补充**：动 `vehicle_tracks.gd` 须注意 `FogOfWar` 仅具 `width` 无 `height`（正方形地图）；`VeterancyIndicator` / `HealingIndicator` 的 `unit_sparse_dispatch_regression` 会直接 `set_meta(...)` 绕开 `promote()`/`gained()`，不可用静态 `_active_ids` 绕过 `has_meta()`。
