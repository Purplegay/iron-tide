# 开启 Auto W 性能优化交接快照（截至第二十三批 O128）

- **日期**：2026-12-01
- **基线版本**：`v0.36`（尤复速度 4，`30` 规则刻/秒，15 Hz 物理上限，每渲染帧最多 1 物理步 + 插值）
- **当前冻结基线目录**：
  - 原生 1.5× 函数级：`C:\Users\admin\IronTide\.validation\opt-20261130-1310\auto-w-after-o128-native-1.5x`（`300` 帧 / `300` 步 / `sim=60.02s` / `gp_self=66.474 ms/f` / `mean_f=100.06 ms` / `p95=141.75 ms` / `logic_mean=44.62 ms` / `auto_w_disabled=false` / `errs=0` / `otherCPU(meas/all)=26.3%/27.8%`）
  - Release 无头 1.5×：`auto-w-after-o128-rel-1.5x`（`19.00 FPS` / P50 `55.44 ms` / P95 `86.56 ms` / P99 `133.00 ms` / 慢帧 `78.1%` / `436` 步 / `sim=87.07s` / `otherCPU=34.2%/34.5%` 高背景负载窗）
  - Release 无头 1.0×：`auto-w-after-o128-rel-1.0x`（`24.64 FPS` / P50 `44.57 ms` / P95 `69.94 ms` / P99 `89.89 ms` / 慢帧 `80.7%` / 满步 `450` 步 / `sim=60.07s` / `otherCPU=31.9%/31.3%` 高背景负载窗）
  - 详细批次报告：[SESSION_2026-12-01_PERF_BATCH_O123_O128.md](SESSION_2026-12-01_PERF_BATCH_O123_O128.md)

---

## 一、O128 原生 1.5× 玩法自耗时 Top 25 热点（总 `gp_self = 66.474 ms/f`）

| # | 函数 | 调用/帧 | 含子 ms/f | 自耗 ms/f | 占比 |
| :-: | :--- | :---: | :---: | :---: | :---: |
| 1 | `unit.gd::Unit._physics_process` | `343.9` | `41.217` | `4.142` | `6.2%` |
| 2 | `unit.gd::Unit._fire_shot` | `3.2` | `3.031` | `1.757` | `2.6%` |
| 3 | `building.gd::Building._process` | `300.4` | `8.019` | `1.413` | `2.1%` |
| 4 | `battle.gd::Battle.actor_visible_to` | `556.5` | `1.890` | `1.411` | `2.1%` |
| 5 | `battle.gd::Battle._draw_hp_overlay` | `1.0` | `4.201` | `1.411` | `2.1%` |
| 6 | `fog_of_war.gd::rebuild` | `0.5` | `9.749` | `1.179` | `1.8%` |
| 7 | `fog_of_war.gd::_apply_live_masks` | `0.5` | `0.887` | `0.874` | `1.3%` |
| 8 | `battle.gd::Battle._update_depth_order` | `1.0` | `0.981` | `0.830` | `1.2%` |
| 9 | `unit.gd::Unit._slide_across_bridge_layers` | `65.6` | `1.619` | `0.805` | `1.2%` |
| 10 | `unit.gd::Unit._sync_special_flags` | `464.1` | `0.807` | `0.788` | `1.2%` |
| 11 | `fog_of_war.gd::_publish_combat_sight` | `0.6` | `1.991` | `0.731` | `1.1%` |
| 12 | `battle.gd::Battle.actor_alive` | `1586.2` | `0.694` | `0.694` | `1.0%` |
| 13 | `unit.gd::Unit._tick_skills` | `317.0` | `1.785` | `0.668` | `1.0%` |
| 14 | `held_sight_leases.gd::expire` | `2.2` | `0.917` | `0.647` | `1.0%` |
| 15 | `minimap.gd::MiniMap._draw` | `0.3` | `1.175` | `0.636` | `1.0%` |
| 16 | `unit_selection_outline.gd::capture` | `159.7` | `0.656` | `0.625` | `0.9%` |
| 17 | `unit.gd::Unit._refresh_target` | `108.5` | `3.850` | `0.624` | `0.9%` |
| 18 | `ai_unit_dispatch.gd::_begin` | `2.0` | `0.750` | `0.618` | `0.9%` |
| 19 | `fog_of_war.gd::SightBatch.rasterize` | `1.1` | `1.091` | `0.618` | `0.9%` |
| 20 | `unit.gd::Unit._traffic_collision_exceptions` | `73.2` | `0.902` | `0.575` | `0.9%` |
| 21 | `fog_of_war.gd::SightBatch.raster_vacated_bytes` | `38.2` | `0.558` | `0.558` | `0.8%` |
| 22 | `shp_detail.gd::draw` | `184.2` | `1.780` | `0.488` | `0.7%` |
| 23 | `fog_of_war.gd::SightBatch.raster_disc` | `61.2` | `0.466` | `0.466` | `0.7%` |
| 24 | `fog_of_war.gd::_hold_vacated_scouts` | `0.5` | `1.573` | `0.464` | `0.7%` |
| 25 | `fog_of_war.gd::_unit_vision_radius` | `184.4` | `0.843` | `0.416` | `0.6%` |

---

## 二、下一轮（第二十四批 O129+）优先切入方向与禁区

### 优先方向
1. **`Battle._draw_hp_overlay`（`4.201 ms/f` 含子 / `1.411 ms/f` 自耗）**：检查单位/建筑循环中的 `draw_hp_bar` / `UnitStatus.draw_world` / 视野外提前剪枝与强类型化。
2. **`Unit._physics_process` 剩余常态子调用（`41.217 ms/f` 含子 / `4.142 ms/f` 自耗）**：深入 `functions.json` 核查 `_physics_process` 下尚未优化的中腰部热点（如 `Unit._move_step` / 寻路重规划 / `_slide_across_bridge_layers` / `AutoW` 扫描周期 / `Unit._draw` 下游 `Building._draw_ra2_sprite`、`ShpDetail.draw`）。
3. **`FogOfWar` 整体（`rebuild 9.749 ms/f` + `_publish_combat_sight 1.991 ms/f`）**：探索架构级减工作量（如仅在实体跨迷雾格变化时增量标记脏格或复用已构建光栅，同时严守 `fog_rules_regression` / `fog_expiry_equivalence_regression` / `fog_hold_equivalence_regression` 0 差异）。
4. **`Battle.actor_alive`（`1,586.2/f`，`0.694 ms/f`）**：排查剩余高频调用点，继续内联活体或阵营桶剪枝。
5. **低背景负载同档 A/B 验证**：当宿主机无其他并行重负载任务（`otherCPU < 15%`）时，重测同一冻结版本基线 A 与新候选 B 的双档 Release 无头压测，避免跨负载档误判。

### 已判退禁区（勿原样重做）
- `z_index != new_z`（O67 `+1.0%`）
- `MiniMap._draw` 标量展开（O116 `+4.79%`）
- `Unit._refresh_target` 循环体拆标量（O117 `+2.57%`）
- `SightBatch.rasterize` 缓存字典改 4 元 untyped Array（O121a `+31.37%`）
- `FogOfWar._apply_live_masks` 复用 `Image.set_data` 替代 `Image.create_from_data`（O121b `+0.47%`）

### 生产同步差异备忘
- `battle.gd`：保留 `track_s07_wings`/`wing_grids`、`production_exit_stage == "ramp"`、`overpass == null`、三阵营重工 `["GAWEAP", "NAWEAP", "YAWEAP"]`。
- `voxel_renderer.gd`：保留 `unit.has_slope_pose()`。
- `building.gd`：保留 `_draw_ra2_anim` 的 `skip_kind`/`canvas`/`target_canvas` 与 `RA2Art.draw_sprite`/`remember_sprite`、保留 `is_operational` 的 `disk_drain_left`/`_actor_power_low()`、保留 `_layer_visible` 的 `YAGRND`。
- `held_sight_leases.gd`：生产版 `expire(..., expired_out = null)` 走参数，隔离版走 `last_expired`。
