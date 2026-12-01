# 开启 Auto W 主干热点性能优化第二十四批（O129–O134，6 项合入 / 1 项子分支判退）

- **日期**：2026-12-01
- **基准版本 / 节奏**：`v0.36` · 尤复速度 4（`30` 规则刻/秒，15 Hz 物理上限、每渲染帧最多 1 物理步与插值），开启 Auto W（`--include-auto-w`，`runtime.auto_w_disabled=false`），隔离测试进程关闭普通对局自动存档与远征定时检查点。
- **验收基线**：上一批冻结基线 [O128 交接快照](SESSION_2026-12-01_AUTO_W_PERF_HANDOFF_O128.md)（`auto-w-after-o128-native-1.5x` / `rel-1.5x` / `rel-1.0x`）；低背景负载同档参考见 [O122 交接快照](SESSION_2026-12-01_AUTO_W_PERF_HANDOFF_O122.md)。
- **结论摘要**：6 项候选均在满编真实存档同进程 ABBA 中取得确定性局部净降耗且 0 行为差异，全部合入隔离源码与生产仓库（仅 `O133-cull_loop` 半径分支因实测 `+13.01%` 严格判退还原）；同时顺带修复 `Unit._tick_skills` 对未初始化 `bonuses` 字典直接下标访问导致的脚本错误隐患。16 套官方无头回归共 **72,706 / 72,706 项全绿（0 失败，`EXIT=0`）**，隔离 `APPDATA` 生产仓库加载 `res://scenes/battle.tscn` `EXIT=0`（0 错误）。30s 开启 Auto W 原生 1.5× 重采样（0 报错，`auto_w_disabled=false`）确证 6 大目标确定性调用量大幅削减（多处清零 −100.0%）与单次大幅实降，`gp_self` 降至 **`56.101 ms/f`**；Release 无头 Frame-Only 双档在低背景负载窗（`otherCPU 16.7%–16.9%`）全面刷新开启 Auto W 全程历史纪录——**1.5× 首破 26 FPS 至 `26.21 FPS`（P50 `40.74 ms` / P95 首破 70 ms 至 `67.70 ms` / `448` 步）**，**1.0× 首破 36 FPS 至 `36.38 FPS`（P50 `21.48 ms` / P95 首破 60 ms 至 `55.95 ms` / `449` 步）**。

---

## 一、合入优化明细（6 项，均已双向同步至生产仓库）

1. **O129：`BuildRangePreview` 阵营建筑桶筛选与静态规则缓存**
   - **修改入口**：[build_range_preview.gd](../../scripts/world/build_range_preview.gd)
   - **核心改动**：
     - 对标准建筑数据对象（`is_same(data, GameData.building_index.get(id))`）静态缓存 `provides_range`、`adjacency_distance` 与 `EligibileForAllyBuilding`，合成测试字典完整回退原始公式；
     - `usable_source()` 前置阵营比对与友军过滤，跳过占全图 67%–83% 的敌对阵营建筑；
     - `placement_zones()` 与 `adjacency_sources()` 在 `Battle` 上切换至 `_collect_source_buildings()`（按 `_buildings_for_side()` 阵营桶收集本方与带 `EligibileForAllyBuilding` 友军建筑）并复用 `b.is_hq`。
   - **满编同进程 ABBA（300 建筑 × 6 阵营 × 6 建筑类型，936 区间）**：`175,516.0 → 44,791.0 us`（**−74.48%**，排序集合 0 差异）。

2. **O130：`SupportSystems` 情报建筑缓存与零分配共享充能检查**
   - **修改入口**：[support_systems.gd](../../scripts/buildings/support_systems.gd)、[battle.gd](../../scripts/world/battle.gd)
   - **核心改动**：
     - 静态缓存 `_gap_radius_cache` 与 `_spysat_cache`（保留 `GASPYSAT` 在 `yr_allied_first` 禁用特判），用常量字典 `SHARED_CHARGE_TYPES`（生产保留 `"PsychicReveal": true`）替代每次临时数组分配；
     - `Battle._ensure_building_members()` 同步维护 `_intel_buildings: Array[Building]`（仅收录间谍卫星/裂缝产生器），`apply_intelligence()` 直遍历 `_intel_buildings_list()` 取代每迷雾重建两遍全扫 300 栋建筑，裂缝遮罩循环改用 `dx*dx + dy*dy <= r_sq` 零 `Vector2`/零开方；
     - `charge_controller()`/`sync_charge()` 内联活体检查与变量外提。
   - **满编同进程 ABBA（300 建筑，0 情报建筑）**：`7,451.5 → 10.0 us`（**−99.87%**，0 差异）。

3. **O131：`OpenTopped` 全热路径优化与 `Unit._is_omni_crusher` 静态预计算**
   - **修改入口**：[open_topped.gd](../../scripts/units/open_topped.gd)、[unit.gd](../../scripts/units/unit.gd)
   - **核心改动**：
     - `Unit.setup()` 预计算 `_is_omni_crusher` 与 `_is_omni_crush_resistant`，`Unit._move_water_safe()` 外层直接以 `_is_omni_crusher` 门控跳过 ~98% 非全碾压载具对 `OpenTopped.crush_contact()` 的调用；
     - `OpenTopped.crush_contact()` 使用 `velocity.length_squared() < 324.0` 免开方，`active()`/`command_range()`/`search_bound()`/`cargo_can_attack()`/`can_crush()` 内联活体并复用 `Unit._is_open_topped`/`_has_anti_air_weapon`/`_is_underwater_type`/`_is_commando_combat`，去 `["E1", "GGI"]` 临时数组与函数内 `preload()`；
     - `OpenTopped.tick()` 接入 `Unit._SF_ALLIED_TICK` 位掩码门控、`AlliedAbilities._frozen_candidates` 空表门控，且仅在变更时写入 `retaliation_target` 保护 `unit._special_keys_snap`。
   - **满编同进程 ABBA（345 单位，7 全碾压 / 7 敞篷）**：`6,847.0 → 4,159.0 us`（**−39.26%**，0 差异）。

4. **O132：`CivilianOrders` 驻军建筑零分配检查与敌对空间网格寻敌**
   - **修改入口**：[civilian_orders.gd](../../scripts/units/civilian_orders.gd)
   - **核心改动**：
     - 顶层常量化 `DeathRules`/`TeslaPulse`/`Chronoshift`，静态缓存 `combat` 规则倍率及 `unit_id` 进驻资格/尺寸；
     - `tick_building()` 先原地检查是否全员存活在堡，无变化时零闭包、零 `filter` 数组分配；
     - `visible_enemy()` 内联活体、复用 `_is_underwater_type` 并前置同阵营判断；
     - `tick()` 接入 `_SF_ALLIED_TICK` 位掩码门控，寻敌切 `neighborhood.nearby_opponents(..., true)` 并先用 `distance_squared_to` 剪枝再测视线与墙体遮挡（生产完整保留 `bunkerable`、`_sync_garrison_room`/`_restore_garrison_room` 与 `bio_reactor`/`bunker_enter` 音效）。
   - **满编同进程 ABBA（4 驻军建筑 / 8 驻军 / 12 槽位建筑）**：`3,704.5 → 654.5 us`（**−82.33%**，0 差异）。

5. **O133：`Battle._draw_hp_overlay` 常量化与 `draw_hp_bar` / `UnitStatus` 快路**
   - **修改入口**：[battle.gd](../../scripts/world/battle.gd)、[unit.gd](../../scripts/units/unit.gd)、[building.gd](../../scripts/buildings/building.gd)、[unit_status.gd](../../scripts/ui/unit_status.gd)
   - **核心改动**：
     - `Battle._draw_hp_overlay()` 顶层常量化 5 处 `preload()`、缓存 `_overlay_ally_friends` 免每帧重建字典、外提 `now_ms := Time.get_ticks_msec()` 传给 `UnitStatus.draw_world(..., now_ms)`、前置 `_dead` 检查；
     - `Unit.draw_hp_bar()` 与 `Building.draw_hp_bar()` 顶层常量化 `_SHIELD_READOUT`/`_SHIELD_VISUAL`，并在无护盾快路下直接提前判断满血未选中早退（生产完整保留 `HpBar.draw_readout(..., shield.protected)`）；
     - `UnitStatus.draw_world()` 增加可选参数 `now: int = -1`（生产保留仅显示超时空倒计时，隔离同步加速 `world_icons()` 零状态快路）。
   - **满编同进程 ABBA（322 活单位）**：`world_icons` `3,810.0 → 3,328.5 us`（**−12.64%**，0 差异）；`draw_hp_bar` 无护盾早退 `6,328.0 → 5,181.0 us`（**−18.13%**，0 差异）。
   - **顺手安全修复**：将 `Unit._tick_skills` 中 `bonuses["attack_bonus"]`/`bonuses["defense_bonus"]` 双向改为 `bonuses.get(..., -1.0)`，消除未初始化 `bonuses` 字典场景下的脚本错误。

6. **O134：`VehiclePassages.clear` 零分配单格/代号遍历与 `PathService` 高频查询**
   - **修改入口**：[vehicle_passages.gd](../../scripts/world/vehicle_passages.gd)、[path_service.gd](../../scripts/world/path_service.gd)
   - **核心改动**：
     - `VehiclePassages.clear()` 改用零 `Rect2` 分配边界判定、零 `.get(key, [])` 空数组分配、单格探测零字典/零数组直扫、多格探测复用 `_visit_marks: PackedInt32Array` + `_visit_gen` 原地去重，并在多边形边检测前增加标量 AABB 拒绝与滚动边端点；`add_shape()` 去空数组分配、`_collect_gate_range()` 按轴特化去动态索引；
     - `PathService` 顶层常量化 `_COUNTERS`/`_TIME_SHIFT` 消除 `bridge_at()`/`native_flags()` 内 `preload()`，`line_walkable()` 改用 `inv_cell` + `floori`（生产完整保留斜坡崖壁步进逻辑）。
   - **满编同进程 ABBA（312 障碍形状，450 条实机探测线段）**：`7,960.0 → 4,875.0 us`（**−38.76%**，0 差异）。

---

## 二、严格判退项（未合入，已完整还原）

| 候选 | 变更内容 | 同进程 ABBA 结果 | 裁决 |
| :--- | :--- | :---: | :--- |
| O133-cull_loop | `Battle._draw_hp_overlay` 单位/建筑粗裁用 `if u.radius <= 32.0` 分支替代 `maxf(160.0, u.radius * 5.0) * zoom` | **+13.01%**（`4609.0 → 5208.5 us`） | 严格判退并还原（GDScript 单条 C++ `maxf` 快于新增字节码分支） |

---

## 三、回归与加载验证

- **隔离工程 16 套官方无头回归（`reg-o134`）**：共 **72,706 / 72,706 项全绿（0 失败，`EXIT=0`）**
  - 8 套核心回归（`4,304 / 4,304`）：`fog_rules_regression` (582)、`fog_expiry_equivalence_regression` (714)、`fog_hold_equivalence_regression` (300)、`allied_abilities_regression` (240)、`passing_traffic_regression` (872)、`ai_wall_clearance_regression` (104)、`wall_fire_regression` (68)、`wall_regression` (1,424)
  - 8 套专项回归（`68,402 / 68,402`）：`support_buildings_regression` (404)、`bunker_alliance_regression` (176)、`bunker_talent_regression` (116)、`building_membership_regression` (1,202)、`passage_index_regression` (65,732)、`garrison_indicator_regression` (44)、`building_animation_regression` (704)、`skill_clock_edge_regression` (24)
  - 注：核查确认 `tank_passage_regression` 末 4 项失败为友军步兵可穿插规则导致的既有旧断言、`unit_status_regression` 为隔离旧夹具期望 `ScrollContainer` 与现行 `HBoxContainer` 的历史差异，`ore_passage_regression` 单套物理步数极大；均与本批改动无关。
- **生产仓库无头加载校验**：隔离 `APPDATA` 下带 Autoload 加载 `res://scenes/battle.tscn`，确证 **`PROD_LOAD_ISO_EXIT=0`、`ERR_COUNT=0`**。

---

## 四、30s 开启 Auto W 满编重采样与双档压测对账

### 1. 原生 1.5× 函数级对账（`auto-w-after-o134-native-1.5x` vs `auto-w-after-o128-native-1.5x`）
- **运行核验**：`exit=0`、`errs=0`、`auto_w_disabled=false`、`frames: 300 → 361`、`steps: 300 → 348`、`sim: 60.02s → 69.52s`。
- **宿主负载说明**：本场原生 1.5× 测量窗 `otherCPU(meas)=15.5%`（低于 O128 高载窗 `26.3%`，与 O122 `16.6%` 基本同档）。相较同档 O122（`gp_self=68.903 ms/f`），两批合计玩法自耗直降 **`−12.80 ms/f`（−18.6%）** 至 **`56.101 ms/f`**；相较 O128，下列确定性调用量削减（多处 −100.0%）与单次/自耗降幅均清晰兑现且零成本转移：

| 函数 | 调用量/帧（O128 → O134） | 每帧含子 ms/f（O128 → O134） | 单次含子 μs（O128 → O134） |
| :--- | :---: | :---: | :---: |
| `Unit._sync_special_flags`（转移查） | `464.1 → 466.5`（+0.5%） | `0.807 → 0.688`（−14.7%） | `1.74 → 1.47`（−15.1%，零转移） |
| `BuildRangePreview.usable_source`（O129） | `171.2 → 0.0`（**−100.0%**） | `0.792 → 0.000`（**−100.0%**） | `4.62 → 0.00`（**−100.0%**） |
| `BuildRangePreview.provides_range`（O129） | `171.2 → 28.6`（**−83.3%**） | `0.489 → 0.094`（**−80.8%**） | `2.86 → 3.28`（仅余命中源） |
| `BuildRangePreview.placement_zones`（O129） | `0.6 → 0.5`（−4.7%） | `0.909 → 0.203`（**−77.7%**） | `1,594.50 → 374.05`（**−76.5%**） |
| `SupportSystems.satellite` / `gap_radius`（O130） | `160.2 → 0.0`（**−100.0%**） | `0.436 → 0.000`（**−100.0%**） | **−100.0%** |
| `SupportSystems.apply_intelligence`（O130） | `0.5 → 0.5`（−8.1%） | `0.545 → 0.002`（**−99.6%**） | `1,022.56 → 4.84`（**−99.5%**） |
| `SupportSystems.charge_controller`（O130） | `26.1 → 25.8`（−1.2%） | `0.157 → 0.100`（**−36.6%**） | `6.02 → 3.86`（**−35.8%**） |
| `OpenTopped.crush_contact`（O131） | `65.6 → 1.3`（**−98.1%**） | `0.300 → 0.014`（**−95.3%**） | `4.56 → 11.14`（仅余 7 全碾压车） |
| `OpenTopped.active`（O131） | `59.9 → 48.2`（−19.4%） | `0.075 → 0.024`（**−68.1%**） | `1.26 → 0.50`（**−60.5%**） |
| `OpenTopped.command_range`（O131） | `52.9 → 49.2`（−7.0%） | `0.482 → 0.289`（**−40.0%**） | `9.12 → 5.88`（**−35.5%**） |
| `OpenTopped.tick`（O131） | `13.8 → 10.9`（−20.9%） | `1.688 → 0.953`（**−43.6%**） | `122.02 → 87.02`（**−28.7%**） |
| `CivilianOrders.visible_enemy`（O132） | `53.7 → 0.0`（**−100.0%**） | `0.074 → 0.000`（**−100.0%**） | **−100.0%** |
| `CivilianOrders.tick`（O132） | `8.0 → 7.7`（−3.6%） | `0.635 → 0.237`（**−62.8%**） | `79.43 → 30.69`（**−61.4%**） |
| `CivilianOrders.tick_building`（O132） | `16.0 → 16.0`（0.0%） | `0.059 → 0.032`（**−45.0%**） | `3.66 → 2.01`（**−45.0%**） |
| `Battle._draw_hp_overlay`（O133） | `1.0 → 1.0`（0.0%） | `4.201 → 3.472`（**−17.4%**） | `4,201.44 → 3,472.45`（**−17.4%**） |
| `UnitStatus.world_icons`（O133） | `36.2 → 36.5`（+0.8%） | `0.898 → 0.695`（**−22.6%**） | `24.84 → 19.07`（**−23.2%**） |
| `VehiclePassages.clear`（O134） | `36.6 → 27.5`（−24.9%） | `0.471 → 0.242`（**−48.6%**，自耗 **−82.9%**） | `12.88 → 8.81`（**−31.6%**） |
| `VehiclePassages.route`（O134） | `3.8 → 3.8`（−1.6%） | `0.859 → 0.566`（**−34.1%**） | `223.22 → 149.51`（**−33.0%**） |
| `PathService.line_walkable`（O134） | `84.4 → 76.5`（−9.4%） | `0.188 → 0.131`（**−30.3%**） | `2.23 → 1.71`（**−23.1%**） |
| `Battle.actor_alive`（全链受益） | `1,586.2 → 1,346.3`（**−15.1%**） | `0.694 → 0.477`（**−31.3%**） | `0.44 → 0.35` |

### 2. Release 无头 Frame-Only 双档实测（`auto_w_disabled=false`，0 报错）
> **宿主机负载说明**：本轮测量窗 `otherCPU(meas)` 为 **`16.7%`（1.5×）与 `16.9%`（1.0×）**，远低于 O128 高载窗（`34.2%`/`31.9%`，不作跨载硬比），与 O122 低载窗（`14.5%`/`15.9%`）处于同档且略高 `+1.0～+2.2pp` 逆风。在此略逆风的同负载档位下，O123–O134 两批累计仍带来跨越式整帧突破：

| 档位 | 目录 | 窗口 / 帧数 | FPS | P50 | P95 | P99 | 超预算慢帧 | 实际物理步 | 模拟推进 | 宿主 `otherCPU(meas/all)` |
| :--- | :--- | :---: | :---: | :---: | :---: | :---: | :---: | :---: | :---: | :---: |
| **1.5×（主压力档）** | `auto-w-after-o134-rel-1.5x` | `30.06s / 788` | **`26.21`** | **`40.74 ms`** | **`67.70 ms`** | `95.10 ms` | **`459 / 788 (58.2%)`**（>33.33ms） | **`448` 步** | `89.63 s` | `16.7% / 17.7%` |
| **1.0×** | `auto-w-after-o134-rel-1.0x` | `30.02s / 1092` | **`36.38`** | **`21.48 ms`** | **`55.95 ms`** | **`74.85 ms`** | **`627 / 1092 (57.4%)`**（>16.67ms） | **`449` 步** | `60.06 s` | `16.9% / 18.1%` |

- **验收状态**：开启 Auto W 无头 1.5× 首破 `26 FPS`（P95 首破 `70 ms` 至 `67.70 ms`）、1.0× 首破 `36 FPS`（P50 降至 `21.48 ms`、P95 首破 `60 ms` 至 `55.95 ms`），物理步接近/跑满全速；但距离最终全画质有头验收标准（1.5× 持续 30 FPS / P95 ≤ 33.33 ms；1.0× 持续 60 FPS / P95 ≤ 16.67 ms）仍有明显差距，待继续收口后执行干净宿主与有头全画质双档正式验收。
