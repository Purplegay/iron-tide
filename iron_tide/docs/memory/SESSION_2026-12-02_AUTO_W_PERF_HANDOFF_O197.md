# 开启 Auto W 战场性能优化交接手册（v0.37 · O197 冻结基线 → 第三十六批 O198–O202）

- **更新日期**：2026-12-02
- **当前版本**：`v0.37`（`iron_tide/project.godot`）
- **冻结基线**：`O197`（隔离源码 `c:\Users\admin\IronTide\.validation\opt-20261130-1310\source` 与生产仓库 `c:\Users\admin\IronTide\iron_tide` 已精准同步，23 套无头回归——18 套官方标准 + 3 套桥/建筑动画专项 + `cadence_saved` + `ai_strategy_cadence_saved`——100% 全绿，生产无头加载 `battle.tscn` `EC=0 / ERR_COUNT=0`，`TMP_REMAINING=0`）。
- **验收目标**：全画质满编 3v3（`yr_isleland`，345 单位 / 300 建筑 / 6 AI，尤复速度 4 基准节奏、开启 Auto W、隔离进程关闭自动存档、15 Hz 物理目标、每渲染帧最多 1 物理步）下达到 **1× 持续 60 FPS（P95 ≤ 16.67 ms）**、**1.5× 持续 30 FPS（P95 ≤ 33.33 ms）**。

---

## 一、O197 冻结基线参考与宿主机负载说明

> **注意**：`O197` 压测窗宿主机存在较高后台竞争（`otherCPU 31.3%–36.7%`，峰值 `50.4%–56.9%`）。下轮正式 A/B 对照须按规范在**同档、同画质、同倍速下重测 O197（A 组）**，严禁把不同宿主机负载窗的整帧读数跨载硬比。

- **Native 1.5×**（`auto-w-after-o197-native-1.5x`，`otherCPU=33.5%/31.3%，pk=50.4%`）：
  - `9.89 FPS` / Mean `101.08 ms` / P50 `99.84 ms` / P95 `137.71 ms` / P99 `183.45 ms` / Max `282.1 ms` / `297` 物理步 / `59.38s` 模拟推进 / 0 报错 / `auto_w_disabled=False`。
  - `gp_self = 21,104.6 ms`（`71.059 ms/f`，`71.059 ms/step`），`diag = 547.5 ms`。
- **Release 1.5×**（`auto-w-after-o197-rel-1.5x`，`otherCPU=33.0%/31.6%，pk=55.2%`）：
  - `21.40 FPS` / Mean `46.73 ms` / P50 `49.79 ms` / P95 `77.34 ms` / P99 `97.88 ms` / Max `171.0 ms` / 慢帧 `70.7%` / `444` 步 / `88.87s` / 0 报错。
- **Release 1.0×**（`auto-w-after-o197-rel-1.0x`，`otherCPU=36.7%/35.5%，pk=56.9%`）：
  - `27.99 FPS` / Mean `35.73 ms` / P50 `39.58 ms` / P95 `65.75 ms` / P99 `84.63 ms` / Max `153.6 ms` / 慢帧 `69.2%` / `449` 步 / `59.99s` / 0 报错。

---

## 二、O197 最新热点全貌（`297` 步，`ai_bridge_repair.reachable` 与 `skirmish_ai._try_train` 已移出 Top 15 尖峰）

### 2.1 Top 15 Per-Call Spikes（单次调用尖峰，calls ≥ 5）

| # | 函数 | Incl/call (ms) | Self/call (ms) | Calls | Total Incl (ms) |
| :-: | :--- | ---: | ---: | ---: | ---: |
| 1 | `fog_of_war.gd::rebuild` | **17.394** | 3.926 | 155 | 2,696.1 |
| 2 | `bridge_damage.gd::restore` | **15.173** | 0.653 | 15 | 227.6 |
| 3 | `skirmish_economy.gd::placement` | **10.855** | 0.838 | 19 | 206.2 |
| 4 | `hud.gd::BattleHUD.<anonymous lambda>` | **10.012** | 0.001 | 15 | 150.2 |
| 5 | `fog_of_war.gd::_process` | **9.635** | 0.055 | 297 | 2,861.7 |
| 6 | `battle.gd::Battle._refresh_pathing` | **9.327** | 0.615 | 18 | 167.9 |
| 7 | `path_service.gd::PathService.rebuild_terrain` | **8.421** | 0.072 | 18 | 151.6 |
| 8 | `house_ai.gd::_manage_base` | **8.068** | 0.007 | 118 | 952.0 |
| 9 | `house_ai.gd::run_decisions` | **7.331** | 0.093 | 236 | 1,730.2 |
| 10 | `hud.gd::BattleHUD._apply_pending_skins` | **7.263** | 0.070 | 14 | 101.7 |
| 11 | `battle.gd::Battle._process` | **5.487** | 0.069 | 297 | 1,629.5 |
| 12 | `hud.gd::BattleHUD._refresh_production` | **4.912** | 0.010 | 55 | 270.1 |
| 13 | `skirmish_operations.gd::tick` | **4.892** | 0.177 | 39 | 190.8 |
| 14 | `hud.gd::BattleHUD._refresh_production_impl` | **4.845** | 1.243 | 55 | 266.5 |
| 15 | `battle.gd::Battle._draw_hp_overlay` | **4.538** | 1.719 | 297 | 1,347.7 |

### 2.2 Top 20 Gameplay Self Hotspots（总 `gp_self = 21,104.6 ms`）

| # | 函数 | Self (ms) | ms/step | 占比 | Calls | us/call |
| :-: | :--- | ---: | ---: | ---: | ---: | ---: |
| 1 | `unit.gd::Unit._physics_process` | 1,407.3 | 4.738 | 6.7% | 102,327 | 13.75 |
| 2 | `fog_of_war.gd::rebuild` | 608.5 | 2.049 | 2.9% | 155 | 3,925.54 |
| 3 | `building.gd::Building._process` | 584.8 | 1.969 | 2.8% | 89,233 | 6.55 |
| 4 | `battle.gd::Battle._draw_hp_overlay` | 510.5 | 1.719 | 2.4% | 297 | 1,719.00 |
| 5 | `battle.gd::Battle.actor_visible_to_slot` | 448.0 | 1.508 | 2.1% | 138,535 | 3.23 |
| 6 | `unit.gd::Unit._slide_across_bridge_layers` | 409.5 | 1.379 | 1.9% | 21,590 | 18.97 |
| 7 | `unit.gd::Unit._refresh_target` | 401.9 | 1.353 | 1.9% | 32,352 | 12.42 |
| 8 | `unit.gd::Unit._fire_shot` | 396.3 | 1.334 | 1.9% | 884 | 448.31 |
| 9 | `fog_of_war.gd::SightBatch.rasterize` | 294.5 | 0.992 | 1.4% | 310 | 950.03 |
| 10 | `battle.gd::Battle._update_depth_order` | 256.9 | 0.865 | 1.2% | 297 | 864.87 |
| 11 | `unit.gd::Unit._sync_special_flags` | 241.4 | 0.813 | 1.1% | 117,292 | 2.06 |
| 12 | `minimap.gd::MiniMap._draw` | 236.5 | 0.796 | 1.1% | 97 | 2,437.81 |
| 13 | `fog_of_war.gd::_apply_live_masks` | 232.5 | 0.783 | 1.1% | 155 | 1,500.12 |
| 14 | `fog_of_war.gd::_publish_combat_sight` | 221.7 | 0.746 | 1.1% | 180 | 1,231.69 |
| 15 | `held_sight_leases.gd::expire` | 206.0 | 0.694 | 1.0% | 613 | 336.06 |
| 16 | `unit_selection_outline.gd::begin_known` | 178.5 | 0.601 | 0.8% | 28,643 | 6.23 |
| 17 | `ai_unit_dispatch.gd::_begin` | 173.7 | 0.585 | 0.8% | 594 | 292.38 |
| 18 | `shp_detail.gd::draw` | 171.2 | 0.576 | 0.8% | 55,250 | 3.10 |
| 19 | `unit_selection_outline.gd::capture_active` | 169.5 | 0.571 | 0.8% | 48,588 | 3.49 |
| 20 | `unit.gd::Unit._tick_skills` | 168.0 | 0.566 | 0.8% | 94,996 | 1.77 |

---

## 三、历史判退方案禁区（严禁原样重做）

### 第三十五批新增判退禁区
1. **`SkirmishEconomy.placement()` 候选生成阶段（`nearest` 距离过滤之前）前置 `zones_allow()`**：ABBA `+54.18%`（`6,213 → 9,580 µs/c`），因排序前几百个远距候选点全做了 `zones_allow`，而原逻辑排序后前 1–3 个点即命中返回。
2. **`AiUnitDispatch.allow()` / `allow_scan()` 满员拒绝分支额外写入 `u._dispatch_scan_frame` 并二次查 `world.allied_state.get(WAITING)` 做同帧去重**：ABBA `+3.91%`（`19.00 → 19.74 ms`），因多数单位每帧仅查 1–2 次，额外状态写入与字典二次查找得不偿失。
3. **`HouseAI._process()` 在 `_decision_wall >= LARGE_DECISION_INTERVAL` 后跨帧延后执行**：违反 `tests/cadence_saved.gd:34` 契约（`probe._decision_wall < probe.LARGE_DECISION_INTERVAL`），同帧测试循环会直接失败。

### 既有关键禁区与架构红线
- **第三十四批判退**：`FogOfWar.rebuild()` 单位循环内联 `_is_plain_aa_vision`（ABBA `+2.88%`）。
- **第三十三批判退**：`SightBatch` GDScript 逐字节替代 `Image.fill_rect`（`+163.8%`）；`_sync_mask_span` `_mask_rgba` + `set_data()` 替代 `set_pixel`（`+12.62%`）；`BattleNeighborhood` 仅打包整型字典键无扁平数组（`+1.04%`）。
- **核心回归红线**：`Unit._pop_counted` 仅在 `spawn_unit` / `ai_living_count` 重建与 `on_unit_dead_population` 维护；`AiUnitDispatch` 须保持 `admitted` 字典与 `waiting` 字典 100% 同步兼容 `ai_dispatch_regression` 29/29 与存档序列化；严禁触碰并行会话目录（`scripts/warzone/`、`scripts/chronicles_tps/`、`scripts/expedition/`、`assets/ra2/`、`tests/warzone_*`、`scripts/world/allied_retail_script.gd`、`scripts/units/sparkcore_*`）。

---

## 四、第三十六批（O198–O202）推荐候选清单

1. **O198 · `AiUnitDispatch._begin`（`173.7 ms` Top 17 Self）+ `SkirmishOperations.targets`（`308.4 ms / 351` 次）+ `AiWallClearance.allowed` 剩余 3.7 万次调用清零**：
   - 将 `AiUnitDispatch._begin` 全表遍历 `waiting`（200+ 单位）升级为按 `combat`/`normal` 分桶/增量维护，凑齐 16 席位即停；追查 `ai_wall_clearance.gd::allowed` 剩余 37,378 次调用的外层源头并前置 `is_wall_type`；为 `pump()` 同帧内多单位共享 `targets(ai)` 开启缓存。
2. **O199 · `BattleHUD.<anonymous lambda>`（`10.01 ms/c × 15`）+ 剩余 14 次 `_apply_pending_skins` / `_refresh_production` 收口**：
   - 查清第 4 大单次尖峰 `<anonymous lambda>`（`150.2 ms`）与 `production_queue_changed` 同帧重入合批。
3. **O200 · `FogOfWar.rebuild`（`17.39 ms/c`，`self 608.5 ms` Top 2）深层结构优化**：
   - 消除每 2 步新建 645 项 `scouts := {}` 字典的哈希重插（epoch 复用/原位标记）并优化 300 栋静止建筑扫描与 `HeldSightLeases.expire`（`206 ms`），严保 `fog_expiry_equivalence` 714/714。
4. **O201 · `Unit._physics_process`（`1,407.3 ms` Top 1 Self）+ `Unit._refresh_target`（`401.9 ms`）+ `Battle.actor_visible_to_slot`（`448.0 ms / 13.8 万次`）**：
   - 沿「武器选择 → 目标合法性 → 可见性 → 开火」链路深挖 `actor_visible_to_slot` 上游格子快速初筛与 `_physics_process` 空闲/守卫态减负。
5. **O202 · `Battle._draw_hp_overlay`（`510.5 ms` Top 4 Self）+ `Unit._slide_across_bridge_layers`（`409.5 ms`）+ `MiniMap._draw`（`236.5 ms`）**：
   - 削减每帧血条叠加绘制、桥层滑动与小地图 `2.44 ms/c` 尖峰。

---

## 五、新会话一键接力口令

> 「读取 `iron_tide/docs/memory/SESSION_2026-12-02_AUTO_W_PERF_HANDOFF_O197.md`，从 `v0.37 / O197` 冻结基线继续推进第三十六批（`O198–O202`，每轮 5 项）：优先收口多 AI 残余大头 `AiUnitDispatch._begin`（`173.7 ms`）、`SkirmishOperations.targets`（`308.4 ms`）与 `AiWallClearance.allowed` 剩余 3.7 万次调用，再推进 `BattleHUD.<anonymous lambda>`（`10.01 ms/c`）、`FogOfWar.rebuild`（`17.39 ms/c`）与 `Unit._physics_process` / `Battle._draw_hp_overlay`。」
