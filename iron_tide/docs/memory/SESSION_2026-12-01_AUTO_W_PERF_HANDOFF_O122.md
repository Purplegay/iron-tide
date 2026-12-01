# 开启 Auto W 性能优化交接快照（O122 基线）

- **最新冻结基线**：第二十二批（`O118–O122`，已双向同步至隔离源码 `c:\Users\admin\IronTide\.validation\opt-20261130-1310\source\` 与生产仓库 `c:\Users\admin\IronTide\iron_tide\`）。
- **详细批次报告**：[SESSION_2026-12-01_PERF_BATCH_O118_O122.md](SESSION_2026-12-01_PERF_BATCH_O118_O122.md)
- **最新原生采样目录**：`C:\Users\admin\IronTide\.validation\opt-20261130-1310\auto-w-after-o122-native-1.5x`（`294` 帧，`gameplay_self = 68.903 ms/f`，`otherCPU(meas/all) = 16.6% / 15.9%`，0 报错，`auto_w_disabled=false`）。
- **最新 Release 无头目录**：
  - 1.5×：`auto-w-after-o122-rel-1.5x`（`23.19 FPS` / P50 `45.20 ms` / P95 `77.73 ms` / P99 `93.55 ms` / 慢帧 `67.5%` / `450` 满步 / `90.05s` / `otherCPU 14.5%`）
  - 1.0×：`auto-w-after-o122-rel-1.0x`（`29.07 FPS` / P50 `35.82 ms` / P95 `67.55 ms` / P99 `92.07 ms` / 慢帧 `68.8%` / `445` 步 / `59.43s` / `otherCPU 15.9%`）

## O122 剩余 Top 25 玩法自耗时热点（第二十三批 `O123+` 候选入口）

1. `unit.gd::Unit._physics_process`：`343.7/f` | `40.835 inc` | `4.292 self`（6.2%）
2. `unit.gd::Unit._fire_shot`：`3.2/f` | `3.073 inc` | `1.762 self`（2.6%，含 Inviso 弹药 `add_child` 同步触发 `Projectile._ready -> _explode`）
3. `building.gd::Building._process`：`300.5/f` | `8.387 inc` | `1.587 self`（2.3%）
4. `battle.gd::Battle._draw_hp_overlay`：`1.0/f` | `4.325 inc` | `1.559 self`（2.3%）
5. `battle.gd::Battle.actor_visible_to`：`554.1/f` | `1.954 inc` | `1.477 self`（2.1%）
6. `fog_of_war.gd::rebuild`：`0.5/f` | `10.063 inc` | `1.269 self`（1.8%）
7. `battle.gd::Battle._update_depth_order`：`1.0/f` | `1.119 inc` | `0.967 self`（1.4%）
8. `unit.gd::Unit._sync_special_flags`：`460.6/f` | `0.850 inc` | `0.829 self`（1.2%）
9. `fog_of_war.gd::_apply_live_masks`：`0.5/f` | `0.831 inc` | `0.820 self`（1.2%）
10. `fog_of_war.gd::_publish_combat_sight`：`0.6/f` | `2.064 inc` | `0.815 self`（1.2%）
11. `battle.gd::Battle.actor_alive`：`1597.2/f` | `0.770 inc` | `0.770 self`（1.1%）
12. `held_sight_leases.gd::expire`：`2.3/f` | `1.075 inc` | `0.767 self`（1.1%）
13. `unit.gd::Unit._slide_across_bridge_layers`：`61.9/f` | `1.451 inc` | `0.719 self`（1.0%）
14. `minimap.gd::MiniMap._draw`：`0.3/f` | `1.250 inc` | `0.682 self`（1.0%）
15. `ai_unit_dispatch.gd::_begin`：`2.0/f` | `0.795 inc` | `0.661 self`（1.0%）
16. `unit.gd::Unit._tick_skills`：`314.5/f` | `1.752 inc` | `0.660 self`（1.0%）
17. `fog_of_war.gd::SightBatch.rasterize`：`1.1/f` | `0.946 inc` | `0.649 self`（0.9%）
18. `unit_selection_outline.gd::capture`：`157.9/f` | `0.673 inc` | `0.643 self`（0.9%）
19. `unit.gd::Unit._refresh_target`：`108.4/f` | `3.734 inc` | `0.633 self`（0.9%）
20. `unit.gd::Unit._traffic_collision_exceptions`：`66.7/f` | `0.780 inc` | `0.511 self`（0.7%）
21. `shp_detail.gd::draw`：`184.1/f` | `1.788 inc` | `0.502 self`（0.7%）
22. `fog_of_war.gd::_unit_vision_radius`：`184.3/f` | `0.951 inc` | `0.498 self`（0.7%）
23. `fog_of_war.gd::_hold_vacated_scouts`：`0.5/f` | `1.459 inc` | `0.460 self`（0.7%）
24. `fog_of_war.gd::SightBatch.raster_vacated_bytes`：`36.4/f` | `0.432 inc` | `0.432 self`（0.6%）
25. `infantry_idle.gd::tick`：`177.1/f` | `0.602 inc` | `0.429 self`（0.6%）

## 关键工程经验备忘（含本批新增防坑记录）
- **GDScript 字典属性访问 vs untyped Array 下标**：在 `SightBatch.rasterize` 中将 `tile` 由 3 键字典改为 4 元素 untyped Array（`float(tile[0])` + `tile[3]`）在满编 ABBA 实测反慢 **+31.37%**；仅在强类型容器（如 `Array[Unit]`、`PackedByteArray`）下替代字典才有稳定收益。
- **`Image.set_data` 复用 vs `Image.create_from_data`**：在 `FogOfWar._apply_live_masks` 中复用单个 `Image` 调 `set_data` 实测 `+0.47%`（无净收益），勿重做。
- **生产版 vs 隔离版多处关键差异（同步前必读生产上下文）**：
  - `held_sight_leases.gd`：生产版 `expire(source, size, clock, expired_out = null)` 走参数 `expired_out`，隔离版走成员 `last_expired`；
  - `building.gd`：生产版 `is_operational` 含 `disk_drain_left` 与 `_actor_power_low()`，`_layer_visible` 含 `YAGRND`，`_process` `force_shield_left` 含 `queue_redraw()`；
  - `battle.gd`：生产版 `_update_depth_order` 含 `production_exit_stage == "ramp"`、`overpass == null` 与三阵营重工 `["GAWEAP", "NAWEAP", "YAWEAP"]`；
  - `unit_status.gd`：生产版 `draw_world` 早已精简，隔离版仍保留旧 `world_icons`，严禁改隔离显示逻辑虚增帧率。
- **专项回归补充**：在 `--script` 满编 ABBA 加载 `.itsave` 时须通过 `root.get_node_or_null("BattleSaves")` 设置 `BattleRequest` 上下文并从 `screen.battle` 取战场节点，且若存档初始处于暂停态，需在 ABBA 测量前将 `battle.paused = false; paused = false` 避免早退假零。
