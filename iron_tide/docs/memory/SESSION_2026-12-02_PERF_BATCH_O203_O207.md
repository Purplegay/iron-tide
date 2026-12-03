# 工程记忆：开启 Auto W 战场大头热点专项性能优化第三十七批（O203–O207，v0.37）

- **日期**：2026-12-02
- **版本**：`v0.37`（`iron_tide/project.godot`，未升版本）
- **核心策略**：严格执行用户「只扣大头，大头打下去再扣新的大头」策略，聚焦 `O202` Native 1.5× 中占比最高与单次尖峰最重的 5 块大头热点（`FogOfWar` 迷雾广播、`ProgressionExpansion`/`Unit._tick_skills`、`Building._process`/队列、`Unit._weapon_for_target`/`_visual_lift`、`Battle._draw_hp_overlay`/`PathService.rebuild_terrain`/`BridgeDamage.restore`）。
- **验收口径**：尤复速度 4 基准节奏（`BattleClock.set_speed`）、**开启 Auto W（`--include-auto-w`，全 6 场核验 `auto_w_disabled=False`）**、隔离进程关闭自动存档、保留 15 Hz 物理目标与每渲染帧最多 1 物理步、全画质满编 3v3（`yr_isleland`，345 单位 / 300 建筑 / 6 AI），零降低 AI 频率/强度/画质、零行为差异。

---

## 一、本批实施与同源验证明细（合入 5 项硬收益大头 + 严格剥离 6 项负收益判退子项）

### 1.1 正式合入的 5 项硬收益优化（共 11 个脚本）
1. **O203 · `FogOfWar` 超武广播视野合并缓存**（[fog_of_war.gd](file:///c:/Users/admin/IronTide/iron_tide/scripts/world/fog_of_war.gd)）
   - 在 `rebuild()` 的 `has_live_masks` 路径下，将 10 座静止超武建筑的敌方视野广播由每 0.2s 重复调 `_broadcast_site_sight()` + 提前写脏 `visible_cells`/`explored_cells`，改为按目标联盟合并为常驻 `_broadcast_masks`（按 `(bid, global_position, combat_sight_rect)` 与视角投影自失效，不变时仅 **1 次 `blit_rect_mask`** 合入 `_live_masks`）。
   - 实战对账（Native 1.5×，30s）：`_broadcast_site_sight` **`1,770 → 0` calls（−100.0%，实省 `−0.44 ms/step`）**，`_apply_building_sight` **`5,428 → 158` calls（−80.9% incl / −91.0% self）**。
2. **O204 · `ProgressionExpansion.tick` 惰性快路 + `Unit._tick_skills` 零循环/惰性直退**（[unit.gd](file:///c:/Users/admin/IronTide/iron_tide/scripts/units/unit.gd)、[progression_expansion.gd](file:///c:/Users/admin/IronTide/iron_tide/scripts/units/progression_expansion.gd)、[unit_expansion_idle.gd](file:///c:/Users/admin/IronTide/iron_tide/scripts/units/unit_expansion_idle.gd)）
   - `Unit` 新增 `_v1_inert_ref` / `_v1_inert_sz` / `_v2_ineligible_passive` / `_passive_is_spine_scrap`（`_apply_passive()` 同步刷新）。
   - `unit_expansion_idle.gd` 在确认 `progression_v1` 纯 inert 时回写 `_v1_inert_ref`/`_v1_inert_sz` 且 `arc_count == 0` 时免冗余写哈希；`progression_expansion.gd::tick()` 对非玩家单位缓存跳过无 v2 资格的 `Second.tick`/`Second.eligible`，并命中 `is_same(existing, unit._v1_inert_ref)`（实测 98.8% 命中）免 `try_tick_with_state` 调用与 8 键 `has_all` 查找。
   - `Unit._tick_skills()` 单技能（85%）直查 `skills[0]` 免 `for` 循环，且命中 `_v1_inert_ref` 直退免每步 4 次 `v1.has(...)` 查表。
   - 隔离 ABBA（`slot1` 349 单位，`sh=1858456340` 0 差异）：`ProgressionExpansion.tick` **−18.89%**，`_tick_skills` **−7.49%**，合计 **−13.71%**；实战 30s：`ProgressionExpansion.tick` incl/step **−12.7%**，`try_tick_with_state` **`57,696 → 7,051`（−79.9%）**，`_tick_skills` **−3.6%**。
3. **O205 · `Building._process` 单键快路 + 生产/前置/堵塞出口/卸矿全链路瘦身**（[building.gd](file:///c:/Users/admin/IronTide/iron_tide/scripts/buildings/building.gd)）
   - `Building` 新增 `_b_sk0`，`_process()` 首部 1 行零新变量内联 1-key 快路（精准命中 250/301 = 83% 敌方 `{"brutal_shield": ...}` 建筑，消灭 10.5 万次 `has_all` Array 查表）。
   - `production_work_rate()` / `construction_work_rate()` 非玩家/非远征跳过 3 个仅盟军生效的远征脚本，`_ext_enabled` 为真跳过 `factory_speed_factor()`，`GameData.get_unit(uid)` 去重复查表；`unit_prereqs_ok()` 非唯一英雄跳过 `hero_limit_reason`、遭遇战 `mission.is_empty()` 跳过 4 个战役分支；`_tick_unit_queue()` 出口堵塞按 `Engine.get_physics_frames()` 同物理帧防重扫 `_spawn_point` / `_resolve_spawn_exit`；`unloading_miner()` 同物理帧缓存（`_COUNTERS.owner == 0` 生效）。
   - 隔离 ABBA（`slot1` 301 建筑，`h=(111929504, 0, 1632428500)` 0 差异）：`Building._process` **−16.42%**、`unit_prereqs_ok + production_work_rate` **−9.52%**、`unloading_miner` **−76.04%**；实战 30s：`Building._process` self **−9.0%** / incl **−2.0%**、`production_work_rate` **−19.6%**、`_spawn_point` **−8.6%**。
4. **O206 · `Unit._weapon_for_target` 位掩码快路 + `_visual_lift` 整型校验 + `Battle._overpass` 缓存**（[unit.gd](file:///c:/Users/admin/IronTide/iron_tide/scripts/units/unit.gd)、[battle.gd](file:///c:/Users/admin/IronTide/iron_tide/scripts/world/battle.gd)、[ground.gd](file:///c:/Users/admin/IronTide/iron_tide/scripts/world/ground.gd)）
   - `_weapon_for_target()` 改用 `_SF_WEAPON_MOD`（100% 覆盖 5 个武器改写键）替代原失效的 `s.size() == 1 and s.has("progression_v1")`（消灭 54 万次字典查表），常规 `_simple_loadout` 单位直接内联返回 `_ra2_weapon_override / weapon`；`_visual_lift()` 用整型 `_sk_len == s.size()` 替代 `_special_keys_snap.size()` 并保持 `_is_missile_unit` 优先；`Battle` 新增 `_overpass`（`battle.gd` + `ground.gd` 同步）消除 `ow.ground is Ground` RTTI。
   - 隔离 ABBA（`slot1` 349 单位，`h=(992047056, 1408318836)` 0 差异）：`_weapon_for_target` **−22.70%**、`_visual_lift` **−18.76%**；实战 30s：`_weapon_for_target` incl **−8.3%** / self **−14.6%**、`_loadout_for_live_target` `104,059 → 73,500`（self **−20.9%**）、`_visual_lift` incl **−14.9%** / self **−44.5%**。
5. **O207 · `Battle._draw_hp_overlay` 建筑位标过滤 + `PathService.rebuild_terrain` / `VehiclePassages` / `BridgeDamage.restore` 拆尖峰**（[battle.gd](file:///c:/Users/admin/IronTide/iron_tide/scripts/world/battle.gd)、[building.gd](file:///c:/Users/admin/IronTide/iron_tide/scripts/buildings/building.gd)、[unit.gd](file:///c:/Users/admin/IronTide/iron_tide/scripts/units/unit.gd)、[unit_status.gd](file:///c:/Users/admin/IronTide/iron_tide/scripts/ui/unit_status.gd)、[vehicle_passages.gd](file:///c:/Users/admin/IronTide/iron_tide/scripts/world/vehicle_passages.gd)、[path_service.gd](file:///c:/Users/admin/IronTide/iron_tide/scripts/world/path_service.gd)、[bridge_damage.gd](file:///c:/Users/admin/IronTide/iron_tide/scripts/world/bridge_damage.gd)）
   - `Building` 新增 `_BSF_OVERLAY`（含 `controller`/`dominator_source`/`head_games_wing`，生产位 `1 << 12` 避让生产独有 `_BSF_DISK_DRAIN := 1 << 11`）与 `_fp_aabb_local` 局部占地 AABB 缓存；`Battle._draw_hp_overlay()` 预提 `z160`/`z320`/`z5` 并以 `_BSF_OVERLAY` 替代 250 栋敌方建筑每次 `bs.has("brutal_shield")` 哈希查表；`Unit` 拆分 `_SF_PROG_V2` 位优化 `buff_entries()` 免白查 9 个英雄键（同时在 `unit_status.gd` `_fast_empty_world_status` 同步守卫 `Unit._SF_PROG_V2` 保 0 漏图标），`UnitStatus.draw_world()` 改用 `unit._sk_len`。
   - `VehiclePassages.add_shape_with_bounds()` 以 `_visit_marks`/`_visit_gen` 保序替代临时字典 `neighbors := {}`，内联标量 `record_gap()` 去 `Vector2.dot` 与 `Rect2.grow`；`PathService._stamp_blocker()` 强类型直读 `Building._fp_aabb_local` 与 `is_wall_type`，`_stamp_rect()` 外层解包 `_native_maps` 消灭内层字典迭代；`BridgeDamage.restore()` 缓存 `layout`/`row`/`health_map`/`full_hp`、空伤快退并直读 `world.ground` 免遍历 ~800 场景子节点。
   - 隔离 ABBA（`slot1` 349 单位 / 313 遮挡 / 671 通道，`us_h=1798597337 ps_h=1583558613 gh=1968962229 bd_h=608` 全部 0 差异）：`PathService.rebuild_terrain` **−38.3% ~ −46.0%**、`BridgeDamage.restore` **−24.6% ~ −35.8%**、`Battle._draw_hp_overlay` **−2.6% ~ −3.9%**；实战 30s：`Battle._draw_hp_overlay` incl **−20.7%** / self **−10.0%**、`PathService.rebuild_terrain` incl **−18.5%**（单次降至 `5.06 ms/c`）、`_stamp_blocker` **−22.7%**、`BridgeDamage.restore` incl **−25.9%**（单次降至 `9.17 ms/c`）。

### 1.2 本批严格判退与实战剔除清单（共 6 项，均已彻底还原并载入交接禁区）
1. **O203 判退 A（ABBA 证伪）**：`VacatedScratch.raster_vacated()` 中用两角平方距替代 `sqrt` → ABBA 反慢（`10.50 → 11.02 ms`），当场还原。
2. **O203 判退 B（30s 动态实战证伪）**：`SightBatch.settled_mask`（连续静止单位常驻合图）+ `VacatedScratch` 微调 + `HeldSightLeases` 改 `PackedInt32Array` 桶 → 单帧静帧探针虽快 33%，但在 30s 满编动态交火实战中每 0.2s 总有长静止单位离场触发整图重建与 COW 拷贝，导致 `SightBatch.rasterize +13.9%`、`VacatedScratch +10.9%`、`HeldSightLeases.expire +8.3%`，已彻底剥离，仅保留真正净省 `−0.44 ms/step` 的 `_broadcast_masks`。
3. **O204 判退 A（ABBA 证伪）**：在 `Unit._physics_process()` 内引入多个局部栈变量与 12 项内联分支 → ABBA `582.92 → 623.58 ms`（`+6.98%`），当场还原。
4. **O204 判退 B（30s 实战证伪）**：在 `Unit._physics_process()` 开头内联 1 行 `_sync_special_flags()` → `_sync_special_flags` 虽降 `−0.622 ms/step`，但成本全部转移到 `Unit._physics_process` self（`+0.570 ms/step` / `+13.2%`），构成典型成本转移，已剥离还原。
5. **O205 判退（ABBA 证伪）**：`Building._process()` 17 项复合静态快退大 `if` + `_animation_draw_needed()` 矩阵手算 → ABBA `1,169.92 → 1,343.63 ms`（`+14.8%`），当场还原。
6. **O206/O207 判退（30s 实战证伪）**：`Unit._fire_shot()` 强类型分支（实战 self `+5.5%`）与 `UnitStatus._fast_empty_world_status()` 额外分支（实战 `+9.0%`）均已剥离还原。

---

## 二、临时探针清理、全量回归与生产同步

- **临时探针清理**：`TMP_REMAINING=0`（`test-proj/tmp_o20*` 全部清除）。
- **全量无头回归（25 套全部 `EC=0 / failed=0`）**：
  - 18 套官方标准回归：`fog_rules` (**582/582**)、`fog_expiry_equivalence` (**714/714**)、`fog_hold_equivalence` (**300/300**)、`allied_abilities` (**240/240**)、`unit_neighborhood` (**121/121**)、`garrison_indicator` (**44/44**)、`yr_movement` (`EC=0`)、`passing_traffic` (**872/872**)、`attack_outline` (**34/34**)、`friendly_outline` (**82/82**)、`building_membership` (**1,202/1,202**)、`passage_index` (**65,732/65,732**)、`stuck_retry_fairness` (**12/12**)、`skirmish_tactics` (**62/62**)、`ai_base_access` (**52/52**)、`skill_clock_edge` (**24/24**)、`ai_dispatch` (**29/29**)、`expansion_dispatch` (`EC=0`)。
  - 3 套桥/建筑动画专项回归：`bridge_art` (**168/168**)、`bridge_damage` (**76/76**)、`building_animation` (**704/704**)。
  - 2 套 AI 节拍/战略预算回归：`cadence_saved` (**64/64**)、`ai_strategy_cadence_saved` (**63/63**)。
  - 2 套附加回归：`selection_outline_regression` (**54/54**)、`world_health_batch_regression` (`EC=0`)。
  - 剥离 4 项实战判退子项并补齐 `unit_status.gd` `_SF_PROG_V2` 守卫后，复跑 `fog_rules`/`fog_expiry_equivalence`/`fog_hold_equivalence`（1,596/1,596）与 `allied_abilities`/`expansion_dispatch`/`skill_clock_edge` 全绿。
- **生产仓库精准同步**：11 个纯净修改脚本已通过 3-way 精准合入生产仓 `c:\Users\admin\IronTide\iron_tide`（完整保留 `_BSF_DISK_DRAIN := 1 << 11`、`_resolve_spawn_exit`/`doorway_busy`/`use_rollout`、`yr_deja_vu`、战场血条不画 Buff 图标策略、`IdleTick`、`world` 局部变量与 `known_observer`/`expired_out` 等全部生产独有特性，未触碰任何并行会话目录），隔离 `APPDATA` 无头加载 `res://scenes/battle.tscn --quit-after 1` 实测 **`PROD_LOAD_FINAL EC=0 ERR_COUNT=0`**。

---

## 三、同窗背靠背 6 场 30s 开启 Auto W 满编压测对账（O202 同窗重测 vs O207-clean）

> **口径与宿主机背景负载披露**：6 场全部在同窗顺序执行、0 报错、`auto_w_disabled=False`、自动存档关闭。整帧 FPS/P95 与局部调用量/归一化单步脚本耗时分开报告，并单列物理步与模拟推进。

### 3.1 整帧与模拟推进总览

| 场次 | FPS | Mean (ms) | P50 (ms) | P95 (ms) | P99 (ms) | Max (ms) | 超预算慢帧 | 物理步 / 模拟推进 | 宿主机 `otherCPU` (meas/all, pk) |
|---|---:|---:|---:|---:|---:|---:|---:|---:|---:|
| **O202 Native 1.5× (同窗重测)** | 12.99 | 77.01 | 78.04 | 114.41 | 140.00 | 168.1 | 359/390 (92.1%) | 357 步 / 71.39s | 21.8% / 22.3% (pk 39.4%) |
| **O207-clean Native 1.5×** | 12.35 | 80.95 | 80.00 | 118.14 | **135.22** | 192.5 | 356/371 (96.0%) | 356 步 / 71.10s | 23.6% / 23.4% (pk 39.6%) |
| **O202 Release 1.5× (同窗重测)** | 26.71 | 37.44 | 42.21 | 66.93 | 81.79 | 115.0 | 453/802 (56.5%) | 449 步 / 89.81s | 23.2% / 24.6% (pk 38.5%) |
| **O207-clean Release 1.5×** | 26.38 | 37.91 | 42.43 | 67.86 | 86.95 | **109.5** | 454/792 (57.3%) | 449 步 / 89.79s | 24.1% / 25.8% (pk 38.4%) |
| **O202 Release 1.0× (同窗重测)** | 36.13 | 27.68 | 20.74 | 56.24 | 70.77 | 114.5 | 617/1084 (56.9%) | 449 步 / 60.07s | 23.1% / 24.9% (pk 37.9%) |
| **O207-clean Release 1.0×** | **36.97** | **27.05** | **19.82** | **54.59** | **70.31** | **105.2** | **610/1110 (55.0%)** | 450 步 / 60.07s | 22.3% / 23.7% (pk 38.2%) |

### 3.2 7 个未改探针归一化单步算力与目标热点对账（Native 1.5×）

- 7 个未改函数（`Unit._draw` / `_draw_pose` / `_draw_ra2_sprite_uncached` / `_refresh_target` / `_weapon_domain_valid` / `Battle.actor_visible_to_slot` / `_update_depth_order`）中位 CPU 速度比 `B/A = 1.0171`（`O207-clean` 测量期背景 `otherCPU` 高 `+1.8%`）。
- **归一化单步 Gameplay Self 总耗时**：`O202 58.25 ms/step → O207-clean 57.63 ms/step`（**实降 `−1.07%` / `−0.62 ms/step`**；剥离 4 项实战判退子项前仅 `−0.20%`）。
- **目标热点实测对账（按中位 CPU 比归一化，每物理步）**：
  - `FogOfWar._broadcast_site_sight`：calls `1,770 → 0`（**−100.0%**），`_apply_building_sight` calls `5,428 → 158`（incl **−80.9%** / self **−91.0%**）
  - `ProgressionExpansion.tick`：incl/st `1.56 → 1.39`（**−12.7%**），`try_tick_with_state` calls `57,696 → 7,051`（**−79.9%**），`Unit._tick_skills` incl/st **−3.6%**
  - `Building._process`：self/st `1.71 → 1.59`（**−9.0%**）、incl/st **−2.0%**，`production_work_rate` **−19.6%**，`_spawn_point` **−8.6%**
  - `Unit._weapon_for_target`：incl/st `1.27 → 1.18`（**−8.3%**）/ self **−14.6%**，`_loadout_for_live_target` calls `104,059 → 73,500`（self **−20.9%**）
  - `Unit._visual_lift`：incl/st `0.54 → 0.46`（**−14.9%**）/ self **−44.5%**
  - `Battle._draw_hp_overlay`：incl/st `4.07 → 3.28`（**−20.7%**）/ self `1.58 → 1.45`（**−10.0%**）
  - `PathService.rebuild_terrain`：incl/st **−18.5%**（单次 `5.06 ms/c`），`_stamp_blocker` **−22.7%**，`VehiclePassages.add_shape` calls `3,440 → 168`（**−98.6%**）
  - `BridgeDamage.restore`：incl/st **−25.9%**（单次 `11.13 → 9.17 ms/c`）

---

## 四、近似与未验证范围

1. **有头真实 GPU 与终极帧率验收尚未达标**：本批验证均为无头模式 + 隔离存档；`shp_detail_regression` 与 `cameo_regression` 属有头渲染/视口专项测试未在无头执行。当前白天多任务宿主机窗（`otherCPU 22%–25%`）下 Release 1.5× 为 `26.38 FPS / P95 67.86 ms`、1.0× 为 `36.97 FPS / P95 54.59 ms`，距离 `1× 60 FPS (P95 ≤ 16.67 ms)` 与 `1.5× 30 FPS (P95 ≤ 33.33 ms)` 终极目标仍有明显缺口，需按 [O207 交接手册](file:///c:/Users/admin/IronTide/iron_tide/docs/memory/SESSION_2026-12-02_AUTO_W_PERF_HANDOFF_O207.md) 继续专打大头热点。
2. **重要工程教训**：单帧静态 ABBA 无法反映跨帧高动态失效代价（如 `SightBatch.settled_mask` 与 `PackedInt32Array` COW 拷贝）；凡涉及跨步状态缓存或大函数内联的候选，必须同时以 30s 真实满编动态 Native Profile 逐函数对账并立即剥离任何成本转移项。
