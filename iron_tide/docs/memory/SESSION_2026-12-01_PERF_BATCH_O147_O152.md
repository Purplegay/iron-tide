# 开启 Auto W 战场主干性能优化第二十七批（O147–O152）

- **日期**：2026-12-01
- **版本**：`v0.36`（未升版，以 `iron_tide/project.godot` 为准）
- **口径**：尤复速度 4 基准节奏（30 规则刻/秒）、开启 Auto W（`--include-auto-w`，`runtime.auto_w_disabled=false`）、保留 15 Hz 物理目标、每渲染帧最多 1 物理步与插值、全画质与满编 3v3 规模（345 单位、300 建筑，6 AI），隔离测试进程自动存档关闭。
- **验收状态**：6 项独立优化全部 0 差异、全部净赢通过满编同进程 ABBA（**6 项合入 / 4 项子方案严格判退并还原**），已双向精准同步至隔离源码与生产仓库 11 个脚本；16 套官方无头回归 **70,357 / 70,357 全绿**；生产仓库隔离 `APPDATA` 无头加载 `res://scenes/battle.tscn` 退出码 `0`、脚本报错为 `0`；3 场 30s 开启 Auto W 串行满编压测全部 0 报错且宿主机恢复低载（`otherCPU 16.4%–19.9%`），**Release 无头 1.0× 首次突破 40 FPS（`40.81 FPS`，P50 `17.31 ms`）**。

---

## 一、本批 6 项独立优化与满编 ABBA 实测

| 编号 | 优化目标与核心机制 | 修改文件 | 同源 0 差异验证 | 满编 ABBA 实测 | 裁决 |
|---|---|---|---|---|---|
| **O147** | **整数阵营/队伍槽位与迷雾寻址**：`BattleRequest` 新增稳定槽位 `_side_slots`/`slot_for_side()`/`ally_friend_slots()` 及预缓存 `foes_group()`/`foes_group_name() -> StringName`；`Unit`/`Building` 在 `side` setter 自动维护 `_is_ally`/`_is_neutral`/`_side_slot`（兼容心控切换）；`Battle.actor_visible_to` 强类型 `f: _FogOfWar` + 常量 `_FOG_CELL := 40.0` + 复用 `s_empty`；`Battle._draw_hp_overlay` & `FogOfWar._publish_combat_sight` 改用 `ally_friend_slots` 整数下标查表 + `_is_ally`；`FogOfWar.rebuild` 改用 `known_obs_slots`/`batch_by_slot`/`found_by_slot` 数组下标 | `battle_request.gd`、`unit.gd`、`building.gd`、`battle.gd`、`fog_of_war.gd` | 642 实体+心控切换 `diffs=0`；3,852 对 `actor_visible_to` `diffs=0` | `actor_visible_to` `41540 → 36484 us` (**−12.17%**)；`ALLY_SLOTS` `4148 → 2568 us` (**−38.09%**)；`FOES_SN` `13640 → 11752 us` (**−13.84%**)；`FOG_SLOTS` `4334 → 2559 us` (**−40.96%**) | **合入** |
| **O148** | **`passive` / `fire_stance` / `harvest_state` / `air_state` 整型影子化 + `uid/bid` 位掩码**：`Unit.passive` setter 维护 `_passive_flags`（热路径配合 `0 if passive.is_empty() else _passive_flags` 兼容 `passive.clear()`）；`fire_stance` → `FireStanceId`/`_fire_stance_id`；`harvest_state` → `_is_unloading`；`UnitLogistics.air_state` → `AirStateId`/`_air_state_id`；`Unit.unit_id` setter 维护 21 位 `_uid_flags`；`Building.building_id` setter 维护 7 位 `_bid_flags`；接入 `_physics_process`、`decorate_tick`、`_refresh_target`、`_traffic_collision_exceptions`、`Building._process`、`_update_depth_order`、`_draw_hp_overlay`、`FogOfWar` | `unit.gd`、`unit_logistics.gd`、`building.gd`、`battle.gd`、`fog_of_war.gd` | 343 单位+300 建筑+合成切换/`passive.clear()` `diffs=0` | `PASSIVE` `2598 → 1998 us` (**−23.09%**)；`UID_STANCE` `10270 → 3684 us` (**−64.13%**)；`BID_FLAGS` `3694 → 1942 us` (**−47.43%**)；`STATES` `10985 → 5390 us` (**−50.93%**) | **合入** |
| **O149** | **引擎 `StringName` / `NodePath` API 常量化 + `setup()` 静态 `data` 字段预解析**：热路径 `has_meta`/`set_meta`/`remove_meta`/`has_group`/`is_in_group`/`get_nodes_in_group` 常量化为 `&"..."`，`get_node_or_null` 常量化为 `^"..."`；`Unit.setup()` 预解析 `_is_vehicle_role`/`_soviet_ra3_dmg_speed`/`_accel_time` 接入 `_ramped_speed` & `_align_drive_velocity`；`Building.setup()` 预解析 `_has_fire_delay`/`_has_garrison_weapons` 接入 `Building._process` 与 `FogOfWar._building_vision_radius` | `unit.gd`、`building.gd`、`fog_of_war.gd`、`battle.gd` | `O149_EQ` `diffs=0` | `STRINGNAME` `1966 → 1752 us` (**−10.89%**)；`UNIT_DATA` `17520 → 2740 us` (**−84.36%**)；`BLDG_DATA` `7464 → 2125 us` (**−71.53%**) | **合入** |
| **O150** | **`Unit._physics_process` 空分支与 `_sync_special_flags` 削减**：O150a `_sync_special_flags` 新增 `_sk_len`/`_sk0`/`_sk1` 对 `size 0/1/2` 零 `s.keys()` 分配快路；O150b `_rock_update(delta)` 外层 `if _rock_t > 0.0` 门控（跳过 342/342 稳态单位）；O150c `_physics_process` 尾部按 `_hull_weapon_mode` 内联 `_weapon_uses_hull()`、`aim_dir` 稳态缓存（`_aim_sync_angle`/`_aim_sync_vec` + `Vector2.from_angle`）及 `_is_crusher` 前置与 `spd_sq` 复用 | `unit.gd` | O150a/b/c 全员未早退单位 `diffs=0` | O150a `12860 → 12555 us` (**−2.37%**)；O150b `2709 → 993 us` (**−63.34%**)；O150c `8283 → 7317 us` (**−11.66%**) | **合入** |
| **O151** | **`FogOfWar.rebuild` 深度内联与 `is_same` 稳态视野快路**：`Building._ready()` 缓存 `_cached_instance_id`；`Unit`/`Building` 新增 `_fog_scout_dict`/`_fog_scout_pos`/`_fog_scout_rad`/`_fog_scout_slot`；`FogOfWar.rebuild()` 内联建筑视野与单位 80%+ 稳态视野快路，并用 `is_same(prev, actor._fog_scout_dict)` 消除每 rebuild 1,929 次字典字段查表（保留 `HeldSightLeases.expire` 外部原地修改兼容） | `fog_of_war.gd`、`building.gd`、`unit.gd` | `O151_EQ` `vr_diffs=0` | `O151A_REBUILD_LOOPS` `49410 → 40250 us` (**−18.54%**) | **合入** |
| **O152** | **`Building._process` 减负 + `Battle.actor_alive` 上游内联**：O152a `Building` 预解析 `_is_natbnk`/`_is_repair_arm_bldg`/`_anim_static_base`/`_anim_is_base`/`_anim_is_default`，118/160 栋静态常驻动画建筑跳过 `_tick_anim_state` 直接 `_anim_group_t += delta`；`_animation_draw_needed()` 满血跳过 `_dmg_index()` 并对简单层内联 `mode == 0` 帧计算跳过 `_anim_frame_for()`；`unloading_miner()` 改用 `miner._is_unloading`；O152b 5 个 AI 脚本热循环改用 `world._units_for_side`/`world._buildings_for_side` 并内联强类型 `Unit`/`Building` 生存判断替代 `world.actor_alive(...)` | `building.gd`、`skirmish_economy.gd`、`skirmish_tactics.gd`、`retail_skirmish.gd`、`ai_base_access.gd`、`ai_wall_clearance.gd` | O152a `diffs=0`；O152b `diffs=0` | O152a `23373 → 18463 us` (**−21.01%**)；O152b `67291 → 9977 us` (**−85.17%**) | **合入** |

### 本批已判退并还原的 4 项子方案（记入禁区，严禁重做）
1. `Battle.actor_visible_to` 提前声明 `var s: Dictionary` 并拆 `is_unit`/`is_b` 分支：**+7.11%**（GDScript 局部变量 `var s: Dictionary` 在早退分支仍触发空字典堆分配；已还原为干净强类型版净赢 −12.17%）。
2. `Unit._physics_process` 顶部内联 `_sync_special_flags` size 0/1/2 快路：**+28.72%**（实测满编 3v3 中 88% 单位 `special.size() >= 3`，因 AI 单位常驻 `ai_*`/`brutal_*` 等 7–14 键）。
3. `Unit._physics_process` 外层 9 条件门控 `decorate_tick`（**+45.88%**）与 4 条件门控 `_limit_turn`（**+5.54%**）。
4. `FogOfWar.SightBatch.rasterize` 用 `RefCounted` 子类 `ScoutTile`（**+11.31%**，`ObjectDB` 分配过重）或用 bare `float` 占位 + `is Dictionary` 强转（**+2.01%**）。

---

## 二、测试与生产同步验证

- **临时脚本清理**：隔离工程 `test-proj/_tmp_*` 已清零（`TMP_REMAINING=0`）。
- **官方无头回归（隔离 `test-proj` + 隔离 `APPDATA`）**：4 批 16 套官方无头回归 **总计 `70,357 / 70,357` 全绿（`failed=0`，零新增脚本报错）**：
  - Batch 1：`fog_rules_regression` 582/582、`fog_expiry_equivalence_regression` 714/714、`fog_hold_equivalence_regression` 300/300、`allied_abilities_regression` 240/240（含 1 条既有旧测试 `attack_bonus` 字典报错，与 O146 一致）
  - Batch 2：`unit_neighborhood_regression` 121/121、`garrison_indicator_regression` 44/44、`yr_movement_regression` 284/284、`passing_traffic_regression` 872/872
  - Batch 3：`attack_outline_regression` 34/34、`friendly_outline_regression` 82/82、`building_membership_regression` 1,202/1,202、`passage_index_regression` 65,732/65,732
  - Batch 4：`stuck_retry_fairness_regression` 12/12、`skirmish_tactics_regression` 62/62、`ai_base_access_regression` 52/52、`skill_clock_edge_regression` 24/24
- **生产仓库双向精准同步（11 / 11 文件完成）**：完整保留生产独有逻辑（`battle.gd` 的 `production_exit_stage == "ramp"`/`_war_factories`/`DejaVu`/`warzone_result`/`tanya_operations.detects`、`unit.gd` 的 `disk_drain_target`/`disk_taken`/`known_world = null`/`EXP1_UNITS`/`authored_speed`、`building.gd` 的 `disk_drain_left`/`YAGRND`/`_actor_power_low()` 及 weapon 处保留 `is_operational()`、`fog_of_war.gd` 的 `GM.reveal_map`、`skirmish_economy.gd` 的 `desired_miners` yuri 独有逻辑），零触碰并行会话目录。隔离 `APPDATA` 无头加载生产 `res://scenes/battle.tscn` 实测退出码 **`0`**、**STDERR 为空（0 报错）**。

---

## 三、30 秒开启 Auto W 满编压测对账（O134 低载参考 / O146 上轮 / O152 本轮）

### 3.1 三场串行整帧与物理推进指标（`auto_w_disabled=false`，`errs=0`）

| 压测档位 | 版本 | FPS | Mean (ms) | P50 (ms) | P95 (ms) | P99 (ms) | 慢帧数/比例（超各自预算） | 实际物理步 | 模拟推进 (s) | 宿主机 `otherCPU (meas/all)` |
|---|---|---:|---:|---:|---:|---:|---:|---:|---:|---:|
| 原生 1.5×（带探针） | O134 (低载参考) | 12.03 | 83.14 | 80.37 | 124.49 | 171.69 | 348/361 (96.4%) | 348 | 69.52 | 15.5% / 15.5% |
| 原生 1.5×（带探针） | O146 (高载上轮) | 11.27 | 88.70 | 86.58 | 131.24 | 155.93 | 338/339 (99.7%) | 338 | 67.67 | 34.5% / 35.3% |
| **原生 1.5×（带探针）** | **O152 (本轮低载)** | **14.17** | **70.55** | **71.37** | **106.94** | **137.76** | **390/426 (91.5%)** | **390** | **78.00** | **16.7% / 17.3%** |
| Release 无头 1.5× | O134 (低载参考) | 26.21 | 38.15 | 40.74 | 67.70 | 95.10 | 459/788 (58.2%) | 448 | 89.63 | 16.6% / 17.7% |
| Release 无头 1.5× | O146 (重度抢核) | 12.36 | 80.87 | 70.42 | 167.53 | 334.35 | 352/372 (94.6%) | 350 | 69.97 | 58.1% / 59.9% |
| **Release 无头 1.5×** | **O152 (本轮略高载)** | **26.08** | **38.34** | **42.02** | **69.29** | **96.58** | **458/784 (58.4%)** | **450** | **90.05** | **19.9% / 21.2%** |
| Release 无头 1.0× | O134 (低载参考) | 36.38 | 27.49 | 21.48 | 55.95 | 74.85 | 627/1092 (57.4%) | 449 | 60.06 | 16.9% / 18.1% |
| Release 无头 1.0× | O146 (高载上轮) | 19.92 | 50.21 | 52.68 | 86.99 | 114.00 | 519/598 (86.8%) | 431 | 57.57 | 40.2% / 40.4% |
| **Release 无头 1.0×** | **O152 (本轮低载)** | **40.81** | **24.50** | **17.31** | **52.80** | **68.12** | **632/1225 (51.6%)** | **450** | **60.10** | **16.4% / 16.0%** |

> 负载口径说明：O146 三场均处高背景负载（`otherCPU 34.5%–58.1%`），严禁将 O146→O152 的原始整帧跳升全部归因于本批改动。在**同为低载（`otherCPU ~16%`）的 O134 → O152 对照**下：
> - **Release 无头 1.0×**（`16.9%` vs `16.4%`）：FPS **`36.38 → 40.81`（+12.2%，首破 40 FPS）**，Mean `27.49 → 24.50 ms`（−10.9%），**P50 `21.48 → 17.31 ms`（−19.4%，逼近 16.67 ms 线）**，P95 `55.95 → 52.80 ms`（−5.6%），P99 `74.85 → 68.12 ms`（−9.0%），慢帧比例 `57.4% → 51.6%`，满速 450 物理步 / 60.10s。
> - **原生 1.5×**（`15.5%` vs `16.7%`，本轮略逆风 +1.2pp）：FPS **`12.03 → 14.17`（+17.8%）**，Mean `83.14 → 70.55 ms`（−15.1%），**P95 `124.49 → 106.94 ms`（−14.1%，直降 17.55 ms）**，P99 `171.69 → 137.76 ms`（−19.8%），物理推进多跑 **`+42` 步（`69.52s → 78.00s`）**。
> - **Release 无头 1.5×**（`16.6%` vs `19.9%`，本轮多 +3.3pp 后台负载）：满速 **450 物理步 / 90.05s**（高于 O134 的 448 步），FPS `26.08` / P95 `69.29 ms`。

### 3.2 原生 1.5× 全量函数级剖析与等 CPU 校准（O146 → O152）

- **总脚本自耗（单帧 & 单物理步分列）**：
  - `All-script self`：O134 `105.448 ms/f` (`109.387 ms/phys`) → O146 `104.855 ms/f` (`105.165 ms/phys`) → **O152 `82.000 ms/f` (`89.570 ms/phys`)**（较同低载 O134 单帧 **−22.2%** / 单物理步 **−18.1%**）。
  - `Gameplay self`：O134 `56.101 ms/f` (`58.196 ms/phys`) → O146 `59.452 ms/f` (`59.628 ms/phys`) → **O152 `47.871 ms/f` (`52.290 ms/phys`)**（较同低载 O134 单物理步原始 **−10.15%**；较 O146 单物理步原始 **−12.31%**）。
- **未改参考 Top6 校准**（按与帧率无关的单次 `mean_self_us`：`Unit._slide_across_bridge_layers`、`MiniMap._draw`、`ShpDetail.draw`、`AiUnitDispatch._begin`、`UnitSelectionOutline.capture`、`Unit._fire_shot`）：
  - O146 → O152 均值系数 **`0.8841`（−11.6%）**（因宿主机 `otherCPU` 从 34.5% 降至 16.7%）；O134 → O152 均值系数 **`0.9300`（−7.0%**，不含 `_fire_shot` 的 5 项稳态均值为 **−3.8%**）。
- **O147–O152 逐项真实战场落袋对账（调用量、单物理步自耗、含子与等 CPU 归一化 `us/call` 严格分列）**：
  - **O147（整数阵营/队伍槽位 + `foes_group_name`）**：
    - `Battle.actor_visible_to`：调用 `503.4 → 541.6/phys`（交战活跃度增加），单次 `us/c` raw **−17.7%**（等 CPU 净降 **−6.9%**），含子 `1.554 → 1.392 ms/phys`（**−10.4%**）。
    - `Battle._draw_hp_overlay`：单次 `us/c` raw **−18.9%**（等 CPU **−8.3%**），自耗 `1.307 → 1.154 ms/phys`（−11.7%），含子 `3.888 → 3.479 ms/phys`（−10.5%）。
    - `FogOfWar._publish_combat_sight`：单次 `us/c` raw **−24.1%**（等 CPU **−14.1%**），自耗 `0.659 → 0.511 ms/phys`（−22.4%），含子 `1.793 → 1.518 ms/phys`（−15.3%）。
    - `BattleRequest.foes_group`：调用 **`163.4 → 72.8/phys`（−55.4%）**，自耗 `0.069 → 0.016 ms/phys`（−76.4%）；新增 `foes_group_name` 仅 `0.020 ms/phys`、`ally_friend_slots` 仅 `0.007 ms/phys`、`slot_for_side` 仅 `0.002 ms/phys`（总维护仅 `0.029 ms/phys`）。
  - **O148（整型状态影子 + `uid`/`bid` 位掩码）**：
    - `Unit.decorate_tick`：单次 `us/c` raw **−19.4%**（等 CPU **−8.9%**），自耗 `0.221 → 0.177 ms/phys`（−19.7%）。
    - `Battle._update_depth_order`：单次 `us/c` raw **−21.0%**（等 CPU **−10.7%**），自耗 `0.723 → 0.622 ms/phys`（−14.0%）。
    - `UnitLogistics.tick`：含子 **`1.260 → 0.949 ms/phys`（−24.7%）**。
    - `Building.unloading_miner`：单次 `us/c` raw **−32.6%**（等 CPU **−23.7%**），自耗 `0.111 → 0.081 ms/phys`（−26.6%）。
  - **O149（`StringName`/`NodePath` 常量化 + `setup()` 静态字段预解析）**：
    - `Unit._ramped_speed`：单次 `us/c` raw **−29.3%**（等 CPU **−20.1%**），含子 **`0.279 → 0.124 ms/phys`（−55.6%）**。
    - `Unit._align_drive_velocity`：单次 `us/c` raw **−30.1%**（等 CPU **−20.9%**），含子 **`0.231 → 0.152 ms/phys`（−34.4%）**。
  - **O150（`Unit._physics_process` 空分支与 `_sync_special_flags`）**：
    - `Unit._rock_update`：调用 **`338.6 → 1.1/phys`（−99.7%）**，自耗 **`0.045 → 0.001 ms/phys`（−98.1%）**。
    - `Unit._weapon_uses_hull`：调用 **`311.0 → 24.3/phys`（−92.2%）**，自耗 **`0.049 → 0.006 ms/phys`（−87.5%）**。
    - 叠加 O147–O150，`Unit._physics_process` 含子 **`36.499 → 31.472 ms/phys`（−13.8%，单帧 `36.391 → 28.812 ms/f`）**，自耗 `4.015 → 3.503 ms/phys`（−12.8%，单次等 CPU **−1.9%**）。
  - **O151（`FogOfWar.rebuild` 深度内联 + `is_same` 稳态快路）**：
    - `FogOfWar._building_vision_radius`：调用 **`151.1 → 0.0/phys`（−100.0%）**，含子 `0.272 → 0.000 ms/phys`。
    - `FogOfWar._unit_vision_radius`：调用 **`174.2 → 67.7/phys`（−61.1%）**，自耗 `0.364 → 0.131 ms/phys`（−64.1%），含子 `0.736 → 0.420 ms/phys`（−42.9%）。
    - **`FogOfWar.rebuild` 含子 `8.221 → 6.590 ms/phys`（−19.8%，每物理步净省 `1.631 ms`；单帧 `8.197 → 6.033 ms/f`）**，本层自耗仅从 `1.089 → 1.092 ms/phys`（+0.3%）。
  - **O152（`Building._process` + `Battle.actor_alive` 上游内联）**：
    - `Building._tick_anim_state`：调用 **`160.9 → 46.2/phys`（−71.3%）**，自耗 `0.104 → 0.027 ms/phys`（−74.0%），含子 **−31.2%**。
    - `Building._anim_frame_for`：调用 **`158.4 → 99.5/phys`（−37.2%）**，自耗 `0.138 → 0.077 ms/phys`（−43.9%）。
    - `Building._dmg_index`：调用 **`127.8 → 83.1/phys`（−35.0%）**，含子 **−46.5%**。
    - `Building._animation_draw_needed`：内联后本层自耗 `+0.029 ms/phys`，但含子 **`0.377 → 0.284 ms/phys`（−24.8%，净省 `0.093 ms/phys`）**。
    - **`Building._process` 单次 `us/c` raw −19.8%（等 CPU 净降 −9.3%）**，含子 **`7.722 → 6.438 ms/phys`（−16.6%，单帧 `7.700 → 5.894 ms/f`）**。
    - **`Battle.actor_alive`**：调用 **`1,226.6 → 952.5/phys`（−22.3%，单帧 `1,223.0 → 872.0/f`）**，自耗 **`0.479 → 0.305 ms/phys`（−36.4%，单帧 `0.478 → 0.279 ms/f`，跌出 Top 20！）**；`RetailSkirmish.tick` 含子 **−30.3%**。

---

## 四、O152 最新 Top 20 游戏自耗大热点（供下批 O153+ 接力）

1. `Unit._physics_process` — self `3.207 ms/f` / incl `28.812 ms/f` (316.1/f)
2. `Unit._fire_shot` — self `1.152 ms/f` / incl `2.038 ms/f` (2.8/f，单次 `408.5 us/c`！)
3. `Building._process` — self `1.113 ms/f` / incl `5.894 ms/f` (300.5/f)
4. `Battle._draw_hp_overlay` — self `1.057 ms/f` / incl `3.185 ms/f` (1.0/f)
5. `Battle.actor_visible_to` — self `1.007 ms/f` / incl `1.275 ms/f` (495.8/f)
6. `FogOfWar.rebuild` — self `1.000 ms/f` / incl `6.033 ms/f` (0.5/f)
7. `Unit._sync_special_flags` — self `0.629 ms/f` / incl `0.669 ms/f` (392.9/f)
8. `Battle._update_depth_order` — self `0.569 ms/f` / incl `0.690 ms/f` (1.0/f)
9. `Unit._slide_across_bridge_layers` — self `0.564 ms/f` / incl `1.136 ms/f` (58.3/f)
10. `FogOfWar.SightBatch.rasterize` — self `0.515 ms/f` / incl `0.967 ms/f` (0.9/f)
11. `MiniMap._draw` — self `0.505 ms/f` / incl `0.915 ms/f` (0.3/f)
12. `FogOfWar.VacatedScratch.raster_vacated` — self `0.498 ms/f` / incl `0.512 ms/f` (32.9/f)
13. `Unit._refresh_target` — self `0.495 ms/f` / incl `2.805 ms/f` (100.8/f)
14. `AiUnitDispatch._begin` — self `0.491 ms/f` / incl `0.606 ms/f` (1.9/f)
15. `HeldSightLeases.expire` — self `0.490 ms/f` / incl `0.693 ms/f` (2.0/f)
16. `FogOfWar._publish_combat_sight` — self `0.468 ms/f` / incl `1.390 ms/f` (0.6/f)
17. `UnitSelectionOutline.capture` — self `0.463 ms/f` / incl `0.488 ms/f` (148.8/f)
18. `FogOfWar.SightBatch.raster_disc` — self `0.443 ms/f` / incl `0.443 ms/f` (52.0/f)
19. `FogOfWar._apply_live_masks` — self `0.425 ms/f` / incl `0.432 ms/f` (0.5/f)
20. `Unit._traffic_collision_exceptions` — self `0.396 ms/f` / incl `0.532 ms/f` (58.4/f)
