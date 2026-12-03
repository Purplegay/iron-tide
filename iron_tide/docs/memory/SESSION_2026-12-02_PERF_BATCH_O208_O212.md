# 战场大头热点性能优化第三十八批交付记录（O208–O212-clean · v0.37）

- **日期**：2026-12-02
- **版本**：`v0.37`（以 [project.godot](file:///c:/Users/admin/IronTide/iron_tide/project.godot) 为准，未升版本）
- **基线与口径**：延续 [O207 交接手册](file:///c:/Users/admin/IronTide/iron_tide/docs/memory/SESSION_2026-12-02_AUTO_W_PERF_HANDOFF_O207.md) 冻结基线 **`O207-clean`**；严守用户「**只扣真大头，大头打下去再扣新的大头**」铁律，保持尤复速度 4 基准节奏（`BattleClock.set_speed`）、**开启 Auto W（`--include-auto-w`，全部场次核验 `auto_w_disabled=False`）**、隔离进程关闭自动存档、保留 `15 Hz` 物理目标与每渲染帧最多 `1` 物理步、满编 3v3（`yr_isleland`，345 单位 / 300 建筑 / 6 AI）、零降低 AI 思考频率/强度与画质、零行为差异。
- **隔离验证与生产同步**：全部编码、ABBA、26 套全量无头回归与同窗压测在 `c:\Users\admin\IronTide\.validation\opt-20261130-1310\source` 完成；30s 实战复核中抓出并当场剥离 1 项倒贴子项（`ShpDetail.draw` / `RA2Art.begin_detail_draw`）后，纯净版 **`O212-clean`（13 个修改脚本）** 经 3-way 精准合入生产仓库 `c:\Users\admin\IronTide\iron_tide`（完整保留 `_BSF_DISK_DRAIN := 1 << 11` / `_BSF_OVERLAY := 1 << 12` 并将新增 `_BSF_FOG_VIS` 避让至 `1 << 13`，完整保留 `fog_of_war.gd` 生产独有 `known_observer` / `expired_out`，未触碰任何并行会话目录）。

---

## 一、本批实际合入的 5 项大头优化（`O208–O212-clean`，共 13 个脚本）

1. **O208 · `FogOfWar` 迷雾架构级降本与误清缓存 Bug 修复**（[fog_of_war.gd](file:///c:/Users/admin/IronTide/iron_tide/scripts/world/fog_of_war.gd)、[building.gd](file:///c:/Users/admin/IronTide/iron_tide/scripts/buildings/building.gd)）
   - **修复 O207-clean 隐藏 Bug**：删除 `_apply_live_masks()` 末尾误清 `_broadcast_masks` / `_broadcast_keys` 的两行（原先导致每 0.2s 全量重建 10 座超武广播掩码），并将 10 座超武 `(bid, global_position, combat_sight_rect)` 提到 `for target_team` 外层只算 1 次。
   - **视野快路大扩面**：`rebuild()` 将 `Unit._SF_BONUS` 精准收窄为 `Unit._SF_PROG_V2`，并内联 60 辆常规防空单位（`_has_anti_air_weapon and _is_plain_aa_vision and not _deployed`）视野半径计算；`_hold_vacated_scouts_delta()` 对同盟全等成员复用 leader `visible_cells`（C++ `duplicate()` 拷贝）且仅同步 `changed_leases`。
   - **建筑可见性位掩码**：`Building` 新增 `_BSF_FOG_VIS`（隔离仓 `1 << 12`，生产仓顺移避让至 **`1 << 13`**）覆盖 `"reed_watch"` / `"contact_reporters"` / `"echo_cloaked"`；`_publish_combat_sight()` 300 栋建筑改用 `_BSF_FOG_VIS` 省去 250 栋敌建筑字典查表；`Building.fog_pose()` 复用预缓存字段 `_ra2_is_shp`/`_ra2_is_wall`/`_is_natbnk`/`_ra2_civ_garr_shadow`。
   - **同源 0 差异 ABBA**：40× `fog.rebuild()`（60 移动单位，6 阵营三重哈希 0 差异）`337.31 → 328.68 ms`（**−2.56%**，稳态 `−4.9%`）；4 套迷雾回归 **1,650/1,650** 全绿。

2. **O209 · 轮廓与小地图渲染降本**（[unit_selection_outline.gd](file:///c:/Users/admin/IronTide/iron_tide/scripts/ui/unit_selection_outline.gd)、[minimap.gd](file:///c:/Users/admin/IronTide/iron_tide/scripts/ui/minimap.gd)）
   - `UnitSelectionOutline` 新增 `_frame_w_cam` 缓存消除 `begin_known` 34k 次 `is Battle` RTTI；`capture_active` 提前命中全等快退并新增纯动画换帧快路；`end()` `matched` 路径命中 `used_cnt > 0 and used_cnt == count and outline.visible` 直接快退。
   - `MiniMap._draw` 300 栋建筑敌方可见性改走 `Building._BSF_FOG_VIS`；`_refresh_ore_marks` 将 `fog != null` 外提、局部变量化 Packed 数组并消灭 `bins.get(..., [])` 空数组分配。
   - **同源 0 差异 ABBA**：72 友方单位/建筑 200 轮轮廓绘制（`h=221284168` 0 差异）`61.80 → 53.49 ms`（**−13.45%**，稳态 `−16.0%`）；3 套轮廓回归 **170/170** 全绿。

3. **O210 · 目标可见性与建筑合法性快路**（[unit.gd](file:///c:/Users/admin/IronTide/iron_tide/scripts/units/unit.gd)、[battle.gd](file:///c:/Users/admin/IronTide/iron_tide/scripts/world/battle.gd)）
   - `Unit._weapon_domain_valid()` 建筑 `force_shield_left` 加 `_BSF_SHIELD_FLASH` 前置守卫，并新增 `target_is_building` 迷雾直查快路（`Ra3Mirage._source_ids.is_empty()` 且无 `_BSF_FOG_VIS` 时直接查 `vis_cells` 绕过 `actor_visible_to_slot`）。
   - `Battle.actor_visible_to_slot()` 新增 `is_bldg` 分支走 `_BSF_FOG_VIS` 整型快路。
   - **同源 0 差异 ABBA**：满编 313 单位 / 301 建筑（`h_tgt` / `h_vis` 双哈希 0 差异）可见性与合法性路径 `104.23 → 96.38 ms`（**−7.53%**）。

4. **O211 · AI 矿区选址、建造范围与基地管理架构级削峰**（[build_range_preview.gd](file:///c:/Users/admin/IronTide/iron_tide/scripts/world/build_range_preview.gd)、[skirmish_economy.gd](file:///c:/Users/admin/IronTide/iron_tide/scripts/world/skirmish_economy.gd)、[skirmish_tactics.gd](file:///c:/Users/admin/IronTide/iron_tide/scripts/world/skirmish_tactics.gd)、[house_ai.gd](file:///c:/Users/admin/IronTide/iron_tide/scripts/world/house_ai.gd)）
   - **修复 `provides_range` / `adjacency_distance` 99.6% 缓存穿透**：原 `is_same(data, GameData.building_index.get(id))` 对 `Building.data` 深拷贝字典几乎恒为 `false`，改为基于 `id` + 值守卫（完整保留 `hollywood_mission.gd` 运行期 `data.base_normal = true` 语义）命中缓存。
   - **`SkirmishEconomy.placement()` 前置边界与 `zones` 标量快筛**：将 `cached_placement_aabb` 与 `cached_placement_zones` 提前解包为总外包盒 + 4 个 `PackedFloat32Array`，在 64 向偏移循环内先筛除 80%–95% 超建造范围假候选点，跳过后续 `_nearest_distance`、堆排序与 `expansion_site_ok`，并透传 `proven_zones_ok = true`。
   - **`HouseAI.building_site()` 72 向偏移前置 `zones_allow` + 消除闭包分配**：`prepare_air_defense`、`next_structure`、`train_army` 的 `Array.any(func)` / `Array.filter(func)` 改为零分配循环。
   - **同源 0 差异 ABBA（满编 5 AI，3 组哈希 0 差异）**：`placement_zones` `108.85 → 99.81 ms`（**−8.30%**）、`SkirmishEconomy.placement` **`1,138.47 → 252.99 ms`（−77.78%）**、`HouseAI.building_site` **`2,315.85 → 398.71 ms`（−82.78%）**，总计 **`3,563.17 → 751.52 ms`（−78.91%）**。

5. **O212 · `LocalTraffic` 避障与 `BattleNeighborhood` 64px 精细网格平铺化**（[local_traffic.gd](file:///c:/Users/admin/IronTide/iron_tide/scripts/units/local_traffic.gd)、[battle_neighborhood.gd](file:///c:/Users/admin/IronTide/iron_tide/scripts/world/battle_neighborhood.gd)、[path_service.gd](file:///c:/Users/admin/IronTide/iron_tide/scripts/world/path_service.gd)、[unit.gd](file:///c:/Users/admin/IronTide/iron_tide/scripts/units/unit.gd)）
   - **`BattleNeighborhood` 64px 精细网格升级**：新增 `128×128` 平铺数组 `_tgrid` 与 `_traffic_buckets` 双写维护，使 `traffic_contact_buckets` 与 `nearby_traffic_units` 在 `[0, 8192)` 内完全 O(1) 数组查表；新增零 Dictionary 分配的 `traffic_region_lt` / `unit_region_unchanged_lt` 直接读写 `LocalTraffic` 强类型 `_qr_*` 成员并复用 `PackedInt32Array`。
   - **`LocalTraffic` 高频快路**：将 `LocalTraffic.CONGESTION` 合并入 `Unit._SF_TRAFFIC` 位掩码跳过 99% `Dictionary.has`；`apply()` 新增 `nearby.is_empty()` 空近邻 0 开销快退；`_congestion_blocker_ahead()` 改用 64px `_tgrid` 细网格与 `_side_slot` 同队位判别；`bridge_direction()` 走 `_combat_world` + `_deck_cells == 0` 4 指令秒退（保留 `_COUNTERS.owner == 0` 守卫）；`PathService.bridge_at()` 除法改乘法 `_INV_DECK_CELL`。
   - **同源 0 差异 ABBA（满编 146 载具，3 组哈希 0 差异）**：`apply` `62.33 → 58.20 ms`（**−6.63%**）、`_congestion_blocker_ahead` `22.53 → 21.18 ms`（**−6.00%**）、`bridge_direction` `10.71 → 10.65 ms`（**−0.56%**），合计 `95.57 → 90.03 ms`（**−5.80%**）。

---

## 二、本批实证判退与当场剥离的子项（共 3 项，严禁原样重做）

1. **O210 判退（满编 ABBA 证伪）**：在 `Unit._refresh_target()` 内新增 `can_pre_fog` 前置迷雾查表与 `contacts.is_empty()` 空数组分支 → 近距离接触目标 95%+ 本就在视野内且 `contacts` 极少为空，多查一遍 `vis_cells` 并增加栈帧分支使 `_refresh_target` 反慢 `+3.61% ~ +5.01%`，已当场剥离。
2. **O212 判退（满编 ABBA 证伪）**：`LocalTraffic.can_settle()` 用 64px GDScript 网格替代 C++ 原生 BVH `intersect_shape` → `136px` 半径需扫 25 格并 GDScript 循环过滤，反而慢 `+47.78%` 且与刚读档物理空间边界存在哈希差异，已当场剥离还原。
3. **O209 判退（30s 满编实战证伪）**：`ShpDetail.draw` + `RA2Art.begin_detail_draw` 单文件缓存 `_shp_last_file` → 单位/建筑多层（阴影/车身/炮塔/炮管）频繁切换图集导致缓存频繁失配，30s Native 1.5× 实战反亏 `ShpDetail.draw +14.3%`、`begin_detail_draw +17.9%`，并把 `Unit._draw` 拖涨 `+0.7%`、`Building._draw` 拖涨 `+3.3%`；已彻底剥离（还原 `shp_detail.gd`/`ra2_art.gd` 及 4 个 `_shp_last_*` 字段），剥离后 `Unit._draw` 立刻翻盘净降 **−4.6%**、`Building._draw` 净降 **−1.3%**！

---

## 三、全量回归与生产仓库同步验证

- **临时探针清理**：`TMP_REMAINING=0`（`test-proj/tmp_o2*.*` 全部清理）。
- **全量无头回归（26 套全部 `EC=0 / failed=0`）**：
  - 18 套官方标准回归：`fog_rules` (**582/582**)、`fog_expiry_equivalence` (**714/714**)、`fog_hold_equivalence` (**300/300**)、`allied_abilities` (**240/240**)、`unit_neighborhood` (**121/121**)、`garrison_indicator` (**44/44**)、`yr_movement` (`EC=0`)、`passing_traffic` (**872/872**)、`attack_outline` (**34/34**)、`friendly_outline` (**82/82**)、`building_membership` (**1,202/1,202**)、`passage_index` (**65,732/65,732**)、`stuck_retry_fairness` (**12/12**)、`skirmish_tactics` (**62/62**)、`ai_base_access` (**52/52**)、`skill_clock_edge` (**24/24**)、`ai_dispatch` (**29/29**)、`expansion_dispatch` (`EC=0`)。
  - 3 套桥/建筑动画专项回归：`bridge_art` (**168/168**)、`bridge_damage` (**76/76**)、`building_animation` (**704/704**)。
  - 2 套存档节拍/战略预算回归：`cadence_saved` (**64/64**)、`ai_strategy_cadence_saved` (**63/63**)。
  - 3 套附加回归：`fog_building_memory_regression` (**54/54**)、`selection_outline_regression` (**54/54**)、`world_health_batch_regression` (`EC=0`)。
  - 剥离 `ShpDetail` 子项后复跑 `selection_outline`/`attack_outline`/`friendly_outline`/`building_animation`（**874/874**）全绿。
- **生产仓库同步验证**：13 个纯净脚本 3-way 合并零冲突残留（`CONFLICT_MARKERS=0`），隔离 `APPDATA` 无头加载 `res://scenes/battle.tscn --quit-after 1` 实测 **`PROD_LOAD_FINAL EC=0 ERR_COUNT=0`**。

---

## 四、同窗 6 场 30s 开启 Auto W 满编压测对账（`O207-clean` vs `O212-clean`）

> 所有 6 场均在满编 3v3 `yr_isleland`（345 单位 / 300 建筑 / 6 AI）、开启 Auto W（`auto_w_disabled=False`）、关闭自动存档、尤复速度 4 基准节奏下连续同窗完成，0 报错。

### 4.1 整帧与模拟推进对照（分开报告，单列物理步与 `otherCPU`）

| 档位 | 版本 | FPS | P50 | P95 | P99 | 超预算慢帧 | 物理步 / 模拟推进 | Logic Mean / P95 | `otherCPU` |
|---|---|---:|---:|---:|---:|---:|---:|---:|---:|
| **Release 1.5×**（预算 33.33 ms） | `O207-clean` | 28.78 | 38.90 ms | 60.90 ms | 74.33 ms | 459/865 (53.1%) | 450 步 / 90.00 s | 27.35 / 33.03 ms | 22.9% |
| **Release 1.5×**（预算 33.33 ms） | **`O212-clean`** | **31.02 (+2.24)** | **28.72 ms (−10.18)** | **58.04 ms (−2.86)** | **72.53 ms (−1.80)** | **457/932 (49.0%)** | **450 步 / 90.12 s** | **26.88 / 32.52 ms** | **22.3%** |
| **Release 1.0×**（预算 16.67 ms） | `O207-clean` | 33.34 | 24.03 ms | 57.55 ms | 65.86 ms | 615/1001 (61.4%) | 449 步 / 59.98 s | 26.95 / 32.78 ms | 26.8% |
| **Release 1.0×**（预算 16.67 ms） | **`O212-clean`** | **33.96 (+0.62)** | **22.62 ms (−1.41)** | **56.76 ms (−0.79)** | 69.57 ms | **619/1019 (60.7%)** | **450 步 / 60.09 s** | 27.01 / 33.29 ms | **30.4%** *(逆风 +3.6pp)* |
| **Native 1.5×**（诊断用） | `O207-clean` | 11.89 | 80.72 ms | 120.63 ms | 141.58 ms | 350/357 (98.0%) | 350 步 / 69.99 s | 40.09 / 53.59 ms | 24.6% |
| **Native 1.5×**（诊断用） | **`O212-clean`** | **12.30 (+0.41)** | 81.81 ms | **114.81 ms (−5.82)** | **141.01 ms** | **352/369 (95.4%)** | **352 步 / 70.30 s** | **39.80 / 51.63 ms** | 25.5% |

> 注：Release 1.5× 在同窗背景负载高度一致（`22.9%` vs `22.3%`）下，帧率首次突破 **31.02 FPS**、P50 暴降 **−10.18 ms（−26.2%）**、P95 降至 **58.04 ms（−2.86 ms）**；此前剥离前同窗低噪声场（`otherCPU 23.3%`）下 Release 1.0× 亦录得 `37.22 FPS / P50 19.86 ms / P95 54.37 ms`。

### 4.2 Native 1.5× 局部函数净耗时对账（经 4 个未改探针中位比 `1.021` 归一化，单位 `ms/step`）

| 批次 | 目标函数 / 子链路 | `O207-clean` | `O212-clean` (归一化) | 净变化 |
|---|---|---:|---:|---:|
| 宏入口 | `Unit._physics_process` (Incl) | 37.661 | **36.694** | **−2.6% (−0.967 ms/step)** |
| 宏入口 | `Unit._draw` (Incl) | 7.296 | **6.961** | **−4.6% (−0.335 ms/step)** |
| 宏入口 | `Building._draw` (Incl) | 2.898 | **2.859** | **−1.3%** |
| 宏入口 | `Building._process` (Incl) | 6.974 | **6.936** | **−0.5%** |
| O208 | `FogOfWar.rebuild` (Incl) | 7.366 | **6.918** | **−6.1% (−0.448 ms/step)** |
| O208 | `FogOfWar._hold_vacated_scouts_delta` | 1.488 | **1.315** | **−11.7%** |
| O208 | `FogOfWar._publish_combat_sight` | 1.476 | **1.416** | **−4.1%** |
| O208 | `FogOfWar._unit_vision_radius` | 0.399 (`20,050c`) | **0.309 (`10,342c`)** | **−22.5% (调用 −48.4%)** |
| O208 | `Building.fog_pose` | 0.384 | **0.343** | **−10.8%** |
| O209 | `UnitSelectionOutline.begin_known` | 0.610 | **0.568** | **−6.9%** |
| O209 | `UnitSelectionOutline.end` | 0.168 | **0.114** | **−32.0%** |
| O209 | `MiniMap._draw` / `_refresh_ore_marks` | 0.948 / 0.263 | **0.880 / 0.205** | **−7.2% / −22.2%** |
| O210 | `Unit._weapon_domain_valid` | 1.733 | **1.616** | **−6.7%** |
| O210 | `Battle.actor_visible_to_slot` | 1.155 | **1.073** | **−7.2% (self −7.9%)** |
| O211 | `HouseAI.run_decisions` / `_manage_base` | 4.709 / 2.676 | **4.393 / 2.462** | **−6.7% / −8.0%** |
| O211 | `SkirmishTactics.expansion_site_ok` | 0.744 (`4,371c`) | **0.669 (`3,707c`)** | **−10.1% (调用 −15.2%)** |
| O211 | `BuildRangePreview.placement_zones` / `provides_range` | 0.265 / 0.116 | **0.246 / 0.096** | **−7.2% / −16.6%** |
| O212 | `LocalTraffic.apply` (Incl / Self) | 2.179 / 0.209 | **1.962 / 0.182** | **−10.0% / −13.1%** |
| O212 | `LocalTraffic._exact_avoidance_contacts` | 0.478 | **0.405** | **−15.3%** |
| O212 | `LocalTraffic.tick_congestion` / `_congestion_blocker_ahead` | 0.638 / 0.333 | **0.569 / 0.269** | **−10.9% / −19.1%** |
| O212 | `BattleNeighborhood.traffic_contact_buckets` | 0.120 | **0.090** | **−24.7%** |
| O212 | `BattleNeighborhood.unit_region_unchanged_lt` vs 旧 | 0.129 | **0.095** | **−26.4%** |
| O212 | `Unit._traffic_collision_exceptions` / `_slide_across_bridge_layers` | 0.307 / 1.479 | **0.247 / 1.415** | **−19.5% / −4.3%** |

---

## 五、未验证与待续范围

1. **有头真实 GPU 与终极帧率验收尚未达标**：本批验证为无头模式 + 隔离存档；虽然 Release 1.5× 帧率已跃升至 **31.02 FPS**（P50 `28.72 ms`），但 1.5× P95 仍为 `58.04 ms`（目标 `≤ 33.33 ms`）、1.0× 仍为 `33.96–37.22 FPS / P95 54.37–56.76 ms`（目标 `60 FPS / P95 ≤ 16.67 ms`），仍需按 [O212 交接手册](file:///c:/Users/admin/IronTide/iron_tide/docs/memory/SESSION_2026-12-02_AUTO_W_PERF_HANDOFF_O212.md) 继续专打新一批大头热点。
2. **`shp_detail_regression` / `cameo_regression`**：属有头渲染专项，未在无头执行；本批已还原 `shp_detail.gd`/`ra2_art.gd` 无新增风险。
