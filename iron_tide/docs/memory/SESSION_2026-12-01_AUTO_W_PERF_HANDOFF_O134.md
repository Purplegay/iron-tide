# 开启 Auto W 性能优化交接快照（截至第二十四批 O134）

- **日期**：2026-12-01
- **基线版本**：`v0.36`（尤复速度 4，`30` 规则刻/秒，15 Hz 物理上限，每渲染帧最多 1 物理步 + 插值）
- **当前冻结基线目录**：
  - 原生 1.5× 函数级：`C:\Users\admin\IronTide\.validation\opt-20261130-1310\auto-w-after-o134-native-1.5x`（`361` 帧 / `348` 步 / `sim=69.52s` / `gp_self=56.101 ms/f` / `mean_f=83.14 ms` / `p50=80.37 ms` / `p95=124.49 ms` / `logic_mean=38.14 ms` / `auto_w_disabled=false` / `errs=0` / `otherCPU(meas/all)=15.5%/15.5%`）
  - Release 无头 1.5×：`auto-w-after-o134-rel-1.5x`（**`26.21 FPS`** / P50 **`40.74 ms`** / P95 **`67.70 ms`** / P99 `95.10 ms` / 慢帧 `58.2%` / `448` 步 / `sim=89.63s` / `otherCPU=16.7%/17.7%`）
  - Release 无头 1.0×：`auto-w-after-o134-rel-1.0x`（**`36.38 FPS`** / P50 **`21.48 ms`** / P95 **`55.95 ms`** / P99 **`74.85 ms`** / 慢帧 `57.4%` / `449` 步 / `sim=60.06s` / `otherCPU=16.9%/18.1%`）
  - 详细批次报告：[SESSION_2026-12-01_PERF_BATCH_O129_O134.md](SESSION_2026-12-01_PERF_BATCH_O129_O134.md)

---

## 一、O134 原生 1.5× 玩法自耗时 Top 25 热点（总 `gp_self = 56.101 ms/f`）

| # | 函数 | 调用/帧 | 含子 ms/f | 自耗 ms/f | 占比 |
| :-: | :--- | :---: | :---: | :---: | :---: |
| 1 | `unit.gd::Unit._physics_process` | `332.0` | `33.220` | `3.463` | `6.2%` |
| 2 | `unit.gd::Unit._fire_shot` | `3.0` | `2.603` | `1.589` | `2.8%` |
| 3 | `ra2_sfx.gd::_cached_stream` | `5.9` | `1.196` | `1.189` | `2.1%` |
| 4 | `battle.gd::Battle.actor_visible_to` | `538.6` | `1.581` | `1.183` | `2.1%` |
| 5 | `building.gd::Building._process` | `300.3` | `6.983` | `1.170` | `2.1%` |
| 6 | `battle.gd::Battle._draw_hp_overlay` | `1.0` | `3.472` | `1.136` | `2.0%` |
| 7 | `fog_of_war.gd::rebuild` | `0.5` | `7.345` | `0.933` | `1.7%` |
| 8 | `ra2_art.gd::RA2Art._load` | `0.0` | `0.792` | `0.707` | `1.3%` |
| 9 | `battle.gd::Battle._update_depth_order` | `1.0` | `0.827` | `0.692` | `1.2%` |
| 10 | `unit.gd::Unit._sync_special_flags` | `466.5` | `0.688` | `0.671` | `1.2%` |
| 11 | `unit.gd::Unit._slide_across_bridge_layers` | `64.9` | `1.259` | `0.645` | `1.1%` |
| 12 | `fog_of_war.gd::_publish_combat_sight` | `0.6` | `1.702` | `0.571` | `1.0%` |
| 13 | `fog_of_war.gd::SightBatch.rasterize` | `1.0` | `1.053` | `0.571` | `1.0%` |
| 14 | `minimap.gd::MiniMap._draw` | `0.3` | `1.027` | `0.558` | `1.0%` |
| 15 | `fog_of_war.gd::SightBatch.raster_vacated_bytes` | `35.7` | `0.550` | `0.550` | `1.0%` |
| 16 | `unit.gd::Unit._refresh_target` | `104.6` | `3.210` | `0.526` | `0.9%` |
| 17 | `held_sight_leases.gd::expire` | `2.0` | `0.756` | `0.526` | `0.9%` |
| 18 | `ai_unit_dispatch.gd::_begin` | `2.0` | `0.639` | `0.520` | `0.9%` |
| 19 | `unit_selection_outline.gd::capture` | `154.5` | `0.537` | `0.512` | `0.9%` |
| 20 | `fog_of_war.gd::_apply_live_masks` | `0.5` | `0.489` | `0.480` | `0.9%` |
| 21 | `fog_of_war.gd::SightBatch.raster_disc` | `58.2` | `0.478` | `0.478` | `0.9%` |
| 22 | `battle.gd::Battle.actor_alive` | `1,346.3` | `0.477` | `0.477` | `0.8%` |
| 23 | `yr_vehicle_debris.gd::_draw` | `1.0` | `0.470` | `0.440` | `0.8%` |
| 24 | `shp_detail.gd::draw` | `182.0` | `1.675` | `0.418` | `0.7%` |
| 25 | `unit.gd::Unit._tick_skills` | `307.8` | `1.545` | `0.400` | `0.7%` |

---

## 二、下一轮（第二十五批 O135+）优先切入方向与禁区

### 优先方向
1. **`yr_vehicle_debris.gd::_draw`（`0.470 ms/f` 含子 / `0.440 ms/f` 自耗）**：全新暴露的前 25 热点，每帧全画残骸，核查视口外裁剪与合批/缓存。
2. **`unit.gd::Unit._process_harvester`（`~3.0 ms/f` 含子）**：37 辆矿车的寻矿/找矿场/卸矿状态机尚未系统优化。
3. **`house_ai.gd::run_decisions` + `skirmish_*` + `ai_base_access.gd`（`~7.0 ms/f` 含子）**：AI 建造选址 `building_site`、`place_ready_construction`、`next_structure`、`ai_base_access.sellable`（`73.5/f`）等中腰部大块。
4. **`hud.gd::BattleHUD._refresh_production` / `_update_production_live` / `_process`（`~1.14 ms/f` 含子）**：生产侧栏高频重建与签名计算优化。
5. **`unit_logistics.gd::UnitLogistics.tick` / `unit_flight.gd::process_combat` / `repair_dock.gd::RepairDock.tick`（合计 `~4.1 ms/f` 含子）**：空军战斗、载具物流、维修厂寻路与排队。
6. **顺手修复**：`battle_neighborhood.gd:96` `relocate_team` 在 `side` 切回 `"neutral"` 时的 `String == int` 类型比较警告。

### 已判退禁区（勿原样重做）
- `z_index != new_z`（O67 `+1.0%`）
- `MiniMap._draw` 标量展开（O116 `+4.79%`）
- `Unit._refresh_target` 循环体拆标量（O117 `+2.57%`）
- `SightBatch.rasterize` 字典改 4 元 untyped Array（O121a `+31.37%`）
- `FogOfWar._apply_live_masks` 复用 `Image.set_data`（O121b `+0.47%`）
- `Battle._draw_hp_overlay` 粗裁用 `if radius <= 32.0` 分支替代 `maxf(...) * zoom`（O133-cull_loop `+13.01%`）

### 生产同步差异备忘
- `support_systems.gd`：生产版 `SHARED_CHARGE_TYPES` 含 `"PsychicReveal": true`。
- `unit_status.gd`：生产版 `draw_world` 仅保留超时空恢复倒计时（不绘制血条旁 Buff 图标），保留可选 `now: int = -1`。
- `civilian_orders.gd`：生产版保留 `bunkerable`、`_sync_garrison_room`、`_restore_garrison_room`、`bio_reactor`/`bunker_enter` 音效与 `_update_power()`。
- `path_service.gd`：生产版保留斜坡崖壁步进校验（`_slope_step_allowed`/`_path_crosses_cliff_seam`/`check_slopes`）。
- `battle.gd` / `unit.gd` / `building.gd`：生产版分别保留 `track_s07_wings`/`wing_grids`/三阵营重工、`HpBar.draw_readout(..., shield.protected)`、`YAGRND`/`disk_drain_left`/`_actor_power_low()`/`skip_kind`/`canvas`/`target_canvas`。
