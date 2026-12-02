# 战场多 AI 卡顿专项性能优化第三十五批记录（v0.37 · O193–O197）

- **日期**：2026-12-02
- **版本与基线**：`v0.37`（`iron_tide/project.godot`），由 `O192` 冻结基线滚动推进至 `O197`
- **口径与约束**：尤复速度 4 基准节奏、开启 Auto W 专项口径、隔离进程关闭自动存档、保留 `15 Hz` 物理目标与每渲染帧最多 1 物理步、保留全画质满编 3v3（`yr_isleland`，345 单位 / 300 建筑 / 6 AI），**零降低 AI 思考频率、零削弱 AI 强度、零玩法行为差异**。

---

## 一、五项独立优化明细与同源 0 差异 ABBA 验收

| 编号 | 主题与改动入口 | 核心机制 | 同源 ABBA 实测结果（`slot1` 满编） |
| :--- | :--- | :--- | :--- |
| **O193** | AI 建筑选址与扩张探测削峰<br>[battle.gd](file:///c:/Users/admin/IronTide/iron_tide/scripts/world/battle.gd)、[build_range_preview.gd](file:///c:/Users/admin/IronTide/iron_tide/scripts/world/build_range_preview.gd)、[skirmish_tactics.gd](file:///c:/Users/admin/IronTide/iron_tide/scripts/world/skirmish_tactics.gd)、[house_ai.gd](file:///c:/Users/admin/IronTide/iron_tide/scripts/world/house_ai.gd) | 1. `Battle` 新增 `cached_placement_poly()`/`cached_placement_aabb()`/`cached_placement_zones()` 及 `ai_scan_obstacles`/`ai_scan_drills` 决策期缓存；<br>2. `build_spot_ok()` 补 `zones_checked` 尾参，建筑/障碍重叠改中心距 AABB 前置排斥并免 `A + B` 数组拼接，单位重叠用 `nearby(..., true)`；<br>3. `BuildRangePreview.zones_allow()` 展开切比雪夫 AABB 间距为 4 次浮点比较，0 子调用；<br>4. `Tactics.expansion_site_ok()` 前置地图边界与 `zones_allow` 快退后透传 `zones_checked=true`；<br>5. `HouseAI.building_site()` 预计算静态 72 向 `_ring_offsets`。<br>（*注：初版在 `SkirmishEconomy.placement` 候选生成循环内前置 `zones_allow` 经 ABBA 实测 `+54.18%` 负收益，已当场判退还原。*） | `expansion_site_ok` 1,440 探针：`diffs=0`，`397.52 → 73.55 ms`（`276.1 → 51.1 µs/c`，**−81.50%**） |
| **O194** | AI 态势感知、克制评分、目标评分与增量人口计数<br>[battle.gd](file:///c:/Users/admin/IronTide/iron_tide/scripts/world/battle.gd)、[unit.gd](file:///c:/Users/admin/IronTide/iron_tide/scripts/units/unit.gd)、[skirmish_operations.gd](file:///c:/Users/admin/IronTide/iron_tide/scripts/world/skirmish_operations.gd)、[skirmish_tactics.gd](file:///c:/Users/admin/IronTide/iron_tide/scripts/world/skirmish_tactics.gd)、[tactical_targeting.gd](file:///c:/Users/admin/IronTide/iron_tide/scripts/core/tactical_targeting.gd) | 1. `Battle` 新增 `ai_scan_opponents`；`Operations.targets()` 在决策期顺手填充敌方单位表，`Tactics.visible_opponents()`/`visible_kirovs()`/`air_defense_order()`/`attack_position()` 共享 O(1) 复用，零重复全图可见性扫描；<br>2. `Tactics.counter_score()` 预提武器射速系数，对非 `RA3_PRISM` 武器按 `(airborne, prone, armor, ra2_armor)` 缓存基础 DPS 再线性折算防御与生命值；<br>3. `TacticalTargeting.score_at_distance()` 对 `Unit`/`Building` 直读 `armor`/`ra2_armor`/`bonuses` 消除 3 次动态反射 `Object.get()`；<br>4. `Unit._pop_counted` 精确不变式 + `Battle.on_unit_dead_population()` 替代单位死亡无条件全图重建 `_living_by_house`；`Battle._process` 无失效节点时零 `filter` 数组分配。 | 态势感知复用：`diffs=0`，**−59.20%**；<br>`counter_score`：`diffs=0`，**−57.69%**；<br>`score_at_distance`：`diffs=0`，**−11.02%**；<br>增量人口计数：`diffs=0`，**−99.14%** |
| **O195** | `AiUnitDispatch` 多 AI 派兵与门控核心瘦身<br>[ai_unit_dispatch.gd](file:///c:/Users/admin/IronTide/iron_tide/scripts/world/ai_unit_dispatch.gd)、[unit.gd](file:///c:/Users/admin/IronTide/iron_tide/scripts/units/unit.gd) | 1. `Unit` 新增 `_dispatch_admit_owner`/`_dispatch_admit_gen`，`AiUnitDispatch` 新增强类型 `allow_ai_unit()`/`allow_scan_ai_unit()` 内联整型帧门控与直查 `waiting`，省去 `_admit`/`_entry` 函数帧与 `admitted.has(Object)` 哈希；<br>2. `Unit.ai_path_allowed()` 与 `_refresh_target()` 外层预过滤玩家单位及 `_is_ally`/`_side_slot` 快路；<br>3. `pump()` 改遍历连续数组 `_admitted_list`；`_apply()` 内置 `const preload`、`"advance"` 仅扫 `_units_for_side()`、`"attack"` 直读 `is_wall_type`。<br>（*注：初版在 `allow`/`allow_scan` 拒绝分支额外写入 `u._dispatch_scan_frame` 并二次查 `allied_state.get(WAITING)` 经 ABBA 实测 `+3.91%` 负收益，已当场判退精简。*） | `ai_dispatch_regression` **29/29** 全绿；<br>满编拥塞 10,240 次门控：`diffs=0`，`13.59 → 9.17 ms`（**−32.52%**） |
| **O196** | AI 基地通道、围墙清理与修桥可达探测削峰<br>[ai_base_access.gd](file:///c:/Users/admin/IronTide/iron_tide/scripts/world/ai_base_access.gd)、[ai_base_routes.gd](file:///c:/Users/admin/IronTide/iron_tide/scripts/world/ai_base_routes.gd)、[ai_wall_clearance.gd](file:///c:/Users/admin/IronTide/iron_tide/scripts/units/ai_wall_clearance.gd)、[ai_bridge_repair.gd](file:///c:/Users/admin/IronTide/iron_tide/scripts/world/ai_bridge_repair.gd)、[unit.gd](file:///c:/Users/admin/IronTide/iron_tide/scripts/units/unit.gd) | 1. `AiBaseRoutes.obstruction()` 改为仅扫己方 `_units_for_side`/`_buildings_for_side`，前置 `ai_blocked_route` + 距离平方过滤，单遍预统计 `type_counts` 传 `BaseAccess.sellable()` 实现 O(1) 同类建筑计数；<br>2. `BaseAccess.placement_ok()` 复用 `cached_placement_aabb`；<br>3. `Unit._automatic_target_allowed()` 前置 `is_wall_type` 过滤非墙建筑，`_refresh_target()` 外层剪枝无围墙/非移动/空海矿车跳过 `AiWallClearance.update_ai()`；<br>4. `AiBridgeRepair.reachable()` 按 `(nav.epoch, nav_id, hut_id, from_q)` 缓存纯静态地形/建筑可达性，兵营搜索改仅扫己方 `_buildings_for_side`。 | `ai_base_access_regression` **52/52** 全绿；<br>`obstruction`：`diffs=0`，**−64.10%**；<br>`wall_allowed`：`diffs=0`，**−50.94%**；<br>`bridge_reachable`（12 桥屋）：`diffs=0`，**−65.25%** |
| **O197** | 多 AI 动态相位错峰、生产辅助与反击快路<br>[house_ai.gd](file:///c:/Users/admin/IronTide/iron_tide/scripts/world/house_ai.gd)、[skirmish_ai.gd](file:///c:/Users/admin/IronTide/iron_tide/scripts/world/skirmish_ai.gd)、[skirmish_tactics.gd](file:///c:/Users/admin/IronTide/iron_tide/scripts/world/skirmish_tactics.gd)、[ai_counterfire.gd](file:///c:/Users/admin/IronTide/iron_tide/scripts/units/ai_counterfire.gd)、[unit.gd](file:///c:/Users/admin/IronTide/iron_tide/scripts/units/unit.gd) | 1. `HouseAI._process()` 与 `_manage_base()` 解除硬编码 `% 5` / `% 3` 与仅 `tier >= 2` 错峰限制，按实际 AI 总数 `ai_total = max(1, house_teams.size() - 1)` 均匀铺开 0.5s 轮询与 6s 重型 `Operations.tick` 相位（兼容 2..12 家 AI，零降低任何单个 AI 频率）；并将 `BaseAccess.tick` 纳入 `ai_prerequisite_scan` 缓存作用域；<br>2. `Tactics.saving_for_armour()`/`additional_factory()` 改仅扫己方 `_units_for_side`/`_buildings_for_side`；`SkirmishAI._try_train()` 提公共 `barracks_id` 与共享 `navy_contacts`；<br>3. `Unit._refresh_target()` 将 `is_ai` 前置于 `AiCounterfire.update()` 过滤玩家单位，`AiCounterfire.update()` 前置同盟快退与枚举姿态比较。 | `cadence_saved` / `ai_strategy_cadence_saved` 全绿；<br>7-AI（8 阵营）同帧轮询并发峰值 `2 → 1`；<br>`saving_for_armour`：`diffs=0`，**−24.62%** |

---

## 二、临时探针清理、全量无头回归与生产同步

- **临时文件清理**：`TMP_REMAINING=0`（全部 `tmp_o193..o197_abba.*` 与临时目录已清除）。
- **全量无头回归（共 23 套全部 `EC=0 / failed=0`）**：
  - 18 套官方标准回归：`fog_rules` **582/582**、`fog_expiry_equivalence` **714/714**、`fog_hold_equivalence` **300/300**、`allied_abilities` **240/240**、`unit_neighborhood` **121/121**、`garrison_indicator` **44/44**、`yr_movement` `EC=0`、`passing_traffic` **872/872**、`attack_outline` **34/34**、`friendly_outline` **82/82**、`building_membership` **1,202/1,202**、`passage_index` **65,732/65,732**、`stuck_retry_fairness` **12/12**、`skirmish_tactics` **62/62**、`ai_base_access` **52/52**、`skill_clock_edge` **24/24**、`ai_dispatch` **29/29**、`expansion_dispatch` `EC=0`。
  - 3 套桥/建筑动画专项回归：`bridge_art` **168/168**、`bridge_damage` **76/76**、`building_animation` **704/704**。
  - 2 套 AI 节拍/战略预算专项回归：`cadence_saved` `EC=0`、`ai_strategy_cadence_saved` `EC=0`。
- **生产仓库精准同步**：14 个修改脚本全部同步至 `c:\Users\admin\IronTide\iron_tide`（其中 8 个含生产独有尤里/GDI/SLG 特性的脚本逐 hunk 合入，100% 保留生产特性；未触碰任何并行会话目录），隔离 `APPDATA` 无头加载 `res://scenes/battle.tscn --quit-after 1` 实测 **`PROD_LOAD EC=0 ERR_COUNT=0`**。

---

## 三、3 场 30s 开启 Auto W 串行满编压测对账（O192 vs O197）

> **宿主机负载说明**：`O197` 压测窗宿主机后台 CPU 竞争较 `O192` 明显更重（`otherCPU` 普遍高出 `+1% ~ +6.4%`，峰值达 `56.9%`；Native 1.5× 中全程未改动函数如 `FogOfWar.rebuild` 自耗由 `2.90 → 3.93 ms/c`（`+35.5%`）、`Battle._draw_hp_overlay` 由 `1.30 → 1.72 ms/c`（`+32.1%`））。以下严格将**整帧读数**与**调用量 / 每步局部净耗时**分开报告，不跨宿主机负载窗将整帧 FPS 硬比。

### 3.1 整帧与模拟推进总览（全部 0 报错、`auto_w_disabled=False`）

| 场次 | FPS | Mean (ms) | P50 (ms) | P95 (ms) | P99 (ms) | Max (ms) | 超预算慢帧 | 物理步 / 模拟推进 | 宿主机 `otherCPU` |
| :--- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | :--- |
| `O192` Native 1.5× | 12.27 | 81.52 | 80.55 | 111.41 | 155.89 | 191.2 | 363/368 (98.6%) | 362 步 / 72.31s | 32.7%/29.7% (pk 56.2%) |
| `O197` Native 1.5× | 9.89 | 101.08 | 99.84 | 137.71 | 183.45 | 282.1 | 297/297 (100.0%) | 297 步 / 59.38s | 33.5%/31.3% (pk 50.4%) |
| `O192` Release 1.5× | 22.02 | 45.41 | 50.09 | 72.02 | 85.07 | 109.6 | 458/661 (69.3%) | 450 步 / 89.88s | 28.4%/29.1% (pk 41.8%) |
| `O197` Release 1.5× | 21.40 | 46.73 | **49.79** | 77.34 | 97.88 | 171.0 | 454/642 (70.7%) | 444 步 / 88.87s | 33.0%/31.6% (pk 55.2%) |
| `O192` Release 1.0× | 28.45 | 35.14 | 40.62 | 62.98 | 83.13 | 121.6 | 600/854 (70.3%) | 450 步 / 60.07s | 30.3%/31.3% (pk 54.9%) |
| `O197` Release 1.0× | 27.99 | 35.73 | **39.58** | 65.75 | 84.63 | 153.6 | 581/840 (**69.2%**) | 449 步 / 59.99s | 36.7%/35.5% (pk 56.9%) |

*注：尽管 `O197` 宿主机背景负载显著更高，Release 1.5× P50 仍略降至 `49.79 ms`，Release 1.0× P50 降至 `39.58 ms` 且慢帧比例由 `70.3%` 降至 `69.2%`。*

### 3.2 Native 1.5× 真实 6-AI 对局调用量与每步局部净耗时对账（逆风 `+32%` 宿主机降频下仍显著大降）

| 目标热点函数 | 调用量（O192 → O197） | 总含子耗时（ms） | 每步含子（ms/st） | 变化 |
| :--- | ---: | ---: | ---: | ---: |
| `house_ai.gd::building_site` | 196 → 160 | 151.6 → **47.8** | 0.419 → **0.161** | **−61.6%** |
| `battle.gd::Battle.build_spot_ok` | 4,357 → **2,875** | 209.2 → **102.7** | 0.578 → **0.346** | **−40.2%** |
| `skirmish_tactics.gd::attack_position` | 34 → 27 | 64.3 → **22.9** | 0.177 → **0.077** | **−56.6%** |
| `skirmish_tactics.gd::counter_score` | 146 → 130 | 56.8 → **29.8** | 0.157 → **0.100** | **−36.0%** |
| `battle.gd::Battle.actor_visible_to_slot` | 185,259 → **138,535** | —（按步 `511.8 → 466.4/st`） | — | 调用 **−8.9%/st** |
| `ai_unit_dispatch.gd::_admit` | 49,482 → **2,992** | 205.9 → **2.4** | 0.569 → **0.008** | **−98.6%** |
| `ai_unit_dispatch.gd::_entry` | 45,230 → **2,757** | 53.2 → **4.1** | 0.147 → **0.014** | **−90.7%** |
| `ai_unit_dispatch.gd::allow_scan(+_ai_unit)` | 27,344 → **18,560** | 131.2 → **100.5** | 0.362 → **0.338** | **−6.7%**（调用 **−17.3%/st**） |
| `ai_base_access.gd::sellable` | 25,312 → **3,450** | 50.4 → **16.0** | 0.139 → **0.054** | **−61.4%**（调用 **−86.4%**） |
| `ai_base_routes.gd::obstruction` | 112 → 91 | 157.1 → **73.6** | 0.434 → **0.248** | **−42.9%** |
| `ai_base_access.gd::tick` | 289 → 236 | 200.3 → **117.3** | 0.553 → **0.395** | **−28.6%** |
| `ai_wall_clearance.gd::update_ai` | 34,057 → **13,503** | 157.0 → 140.1 | — | 调用 **−51.7%/st** |
| `ai_wall_clearance.gd::allowed` | 49,083 → **37,378** | 46.5 → **13.7** | 0.128 → **0.046** | **−64.1%** |
| `ai_bridge_repair.gd::reachable` | 14 → 13 | 68.4 → **19.7** | 0.189 → **0.066** | **−64.8%**（跌出 Top 15 尖峰） |
| `ai_bridge_repair.gd::tick` | 96 → 78 | 161.9 → **119.8** | 0.447 → **0.403** | **−9.8%** |
| `skirmish_economy.gd::placement` | 21 → 19 | 255.9 → **206.2** | `12.187 → 10.855 ms/c` | **−1.8%/st**（单次降 `1.33 ms`） |
| `skirmish_ai.gd::_try_train` | 37 → 33 | 168.8 → **148.9** | — | **跌出 Top 15 尖峰** |

---

## 四、近似、未验证范围与后续关注点

1. **安静窗整帧 A/B 复核**：本次压测窗宿主机后台竞争偏高（`otherCPU 31%–37%`），需在安静窗或下轮正式同窗 A/B 中复核净整帧 FPS / P95 收益，且距离有头全画质 `1× 60 FPS` / `1.5× 30 FPS` 验收仍有差距。
2. **多 AI 残余大热点已锁定**：
   - `ai_unit_dispatch.gd::_begin`（`173.7 ms / 594` 次）：每次全表遍历 200+ `waiting` 凑 `combat`/`normal` 配额，下轮可拆双队列直接 O(16) 取完；
   - `skirmish_operations.gd::targets`（`308.4 ms / 351` 次）：`pump()` 跨多单位调用未与当帧决策缓存打通；
   - `ai_wall_clearance.gd::allowed` 仍有 `37,378` 次调用（需查清 `unit.gd:2883` 以外的剩余调用源）；
   - 非 AI 主干尖峰 `FogOfWar.rebuild`（`17.39 ms/c`）、`BattleHUD.<anonymous lambda>`（`10.01 ms/c`）与 `Unit._physics_process`（Top 1 Self）仍占主导。
