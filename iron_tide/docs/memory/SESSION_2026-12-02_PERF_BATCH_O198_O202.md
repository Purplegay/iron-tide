# 战场多 AI 与主干热点专项性能优化第三十六批记录（v0.37 · O198–O202）

- **日期**：2026-12-02
- **版本与基线**：`v0.37`（`iron_tide/project.godot`），由 `O197` 冻结基线滚动推进至 `O202`
- **口径与约束**：尤复速度 4 基准节奏（`BattleClock.set_speed`）、开启 Auto W 专项口径（`--include-auto-w`，实测核验 `auto_w_disabled=False`）、隔离进程关闭自动存档、保留 `15 Hz` 物理目标与每渲染帧最多 1 物理步、保留全画质满编 3v3（`yr_isleland`，345 单位 / 300 建筑 / 6 AI），**零降低 AI 思考频率、零削弱 AI 强度、零画质缩水、零玩法行为差异**。

---

## 一、五项独立优化明细与同源 0 差异 ABBA 验收

| 编号 | 主题与改动入口 | 核心机制 | 同源 ABBA 实测结果（`slot1` 满编） |
| :--- | :--- | :--- | :--- |
| **O198** | 多 AI 派兵 `_begin` `O(16+\|combat\|)` 改写 + `SkirmishOperations.targets` 迷雾内联快筛 + `AiWallClearance.allowed` 外层清零<br>[ai_unit_dispatch.gd](file:///c:/Users/admin/IronTide/iron_tide/scripts/world/ai_unit_dispatch.gd)、[skirmish_operations.gd](file:///c:/Users/admin/IronTide/iron_tide/scripts/world/skirmish_operations.gd)、[skirmish_micro.gd](file:///c:/Users/admin/IronTide/iron_tide/scripts/world/skirmish_micro.gd)、[unit.gd](file:///c:/Users/admin/IronTide/iron_tide/scripts/units/unit.gd) | 1. `Unit` 新增 `_dispatch_wait_seq: int`，`AiUnitDispatch` 新增 `_combat_watch` / `_tracked_waiting` / `_wait_seq`，在 `Unit._fire_shot`/`receive_hit`、`AiUnitDispatch.record_exchange`、`SkirmishOperations.naval_counterfire` 登记 AI 交战单位；`_begin()` 拥塞时仅扫描 `_combat_watch` 按 `_dispatch_wait_seq` 选 top-`lim` 交战单位，再从 `waiting` 头部只取 `max(normal_quota, lim - c_len)` 个非战斗单位即 `break`；用 `BattleRequest._team_by_slot` 替代 `teams.has`；`pump()` 前置 `if frame != Engine.get_process_frames(): _begin(world)` 砍半调用；<br>2. `SkirmishOperations.targets()` 对常规敌方单位/建筑内联 `vis_cells` 格子快筛（跳过 `friendly` 校验与大量 `actor_visible_to_slot` 函数帧）；`SkirmishMicro.tick()` 改扫 `world._units_for_side(ai.house_id)`；<br>3. `Unit._refresh_target()` 外层前置 `if live_building.is_wall_type and is_ai and not AiWallClearance.allowed(self, live_building): continue`，将非墙建筑排除在 `AiWallClearance.allowed()` 之外。 | `O198_TARGETS`（400 calls）：`diffs=0`，`374.86 → 239.50 ms`（**−36.11%**）；<br>`O198_BEGIN`（800 calls，317 waiting / 47 combat）：随机分布 `diffs=0`，`63.48 → 52.59 ms`（**−17.15%**），队尾稳态 `diffs=0`，`218.87 → 51.67 ms`（**−76.39%**）；<br>`O198_WALL`（48,000 calls）：`diffs=0`，`15.86 → 6.56 ms`（**−58.65%**） |
| **O199** | `BattleHUD` 匿名回调消除 + 建筑页免重建去皮肤级联 + Tooltip 惰性差分缓存<br>[hud.gd](file:///c:/Users/admin/IronTide/iron_tide/scripts/ui/hud.gd)、[production_factories.gd](file:///c:/Users/admin/IronTide/iron_tide/scripts/ui/production_factories.gd) | 1. `Events.production_queue_changed` 改为命名方法 `_on_production_queue_changed` + 同帧合批去重 `_flush_production_refresh.call_deferred()`（并在 `_refresh_production()` 清空延迟标志）；<br>2. `_prod_signature()` 建筑/防御页去掉 `ok` 的 `+`/`-` 翻转项（免调 11 次 `_build_state`），并将 `_active_producer()` / `under_construction` 限定仅在非建筑/防御页纳入签名，彻底消除建造/完工触发的整页 11 按钮重建与 `_apply_pending_skins` 级联；<br>3. `_update_production_live()` 新增 `_prod_tip_keys` 差分缓存（完整涵盖 `ready_n`/`queue_index`/`disabled`/`prod_secs`/`cost`/缺钱提示/`unlock_source`/`state`/`cached_block` 与包含 `owned_sig`/`rules_mode`/`struct_ready`/`structure_jobs`/施工建筑的 `guide_ctx_sig`），惰性创建 `UnlockGuidanceScript` 并为 `btn.disabled` 补差分守卫；<br>4. `ProductionFactories.candidates()` 改扫 `hud.battle._buildings_for_side("ally")`。 | `SNAP_HASH=1376786117` 逐字节 0 差异：<br>10 次 `under_construction` 切换：`136.31 → 63.14 ms`（**−53.68%**），`_skin_pending` 入队 **`450 → 110`（−75.56%）**；<br>30 次原地刷新：`50.11 → 45.01 ms`（**−10.18%**） |
| **O200** | `FogOfWar.rebuild` 原位 epoch 复用 `_scouts` + `_apply_live_masks` 同盟免比对与 Surface 复用<br>[fog_of_war.gd](file:///c:/Users/admin/IronTide/iron_tide/scripts/world/fog_of_war.gd)、[unit.gd](file:///c:/Users/admin/IronTide/iron_tide/scripts/units/unit.gd)、[building.gd](file:///c:/Users/admin/IronTide/iron_tide/scripts/buildings/building.gd) | 1. `Unit`/`Building` 新增 `_fog_scout_epoch: int`，`FogOfWar` 新增 `_scout_epoch` / `_scout_actors` / `_tracked_scouts_ref` / `_vanished_old_buf`；大局（`_scouts.size() >= 64`）原位复用 `_scouts`，静止节点 0 哈希查找与 0 哈希重插，仅在 `seen_prev < prev_total`（真实发生死亡帧）才扫描清理消失侦察兵并送入 `_hold_vacated_scouts_delta`；<br>2. `_expire_held_sight()` 前置 `held_sz == other_held.size()` 并记录同盟 `_vis_identical_leader`；`_stamp_one`（`live_mask == null`）标记 `_vis_side_mutated = true`；`_apply_live_masks()` 复用常驻 `_surface_img` 并对未独立修改的同盟 `visible_cells` 免字节数组逐字节比对直接 `duplicate()`；<br>3. `_building_sight_cells` 失效 ID 清理改为每 16 次 `rebuild` 清理一次。 | 40 次含 60 移动单位 + 中途死亡：`526.50 → 429.66 ms`（单次 `13.162 → 10.742 ms`，**−18.39%**，单次直省 `2.42 ms`）；<br>6 阵营 `visible_cells`/`explored_cells`/`sight_until`/`scouts=621` digest 逐字节 0 差异 |
| **O201** | 单位物理热路径减负 + `_weapon_domain_valid` 常规目标迷雾快路 + `BattleRequest.ally_friend_slots` 缓存<br>[unit.gd](file:///c:/Users/admin/IronTide/iron_tide/scripts/units/unit.gd)、[battle_request.gd](file:///c:/Users/admin/IronTide/iron_tide/scripts/autoload/battle_request.gd) | 1. `Unit._physics_process()` 外层前置角度未变跳过 `_limit_turn(delta)`（保留 `_COUNTERS.iterations(70, 1)` 统计）、静止满血无动画单位跳过 `decorate_tick(delta)`、`_process_combat()` 前置 `not _is_ally` 跳过玩家单位 `AiCounterfire.update`、全处 `_special_keys_snap.size()` 改直读整型 `_sk_len`；<br>2. `Unit._weapon_domain_valid()` 对 `ordinary_visibility == true` 且非潜艇、非同队强攻、非驱逐/海豚/空军目标内联迷雾格子快路并提早到 `AlliedAbilities.valid_weapon_target` 之前（完整保留 `not force_order` 强攻保护）；<br>3. `BattleRequest.ally_friend_slots()` 按 `(_next_side_slot, house_teams.size(), house_teams.get("ally"))` 缓存 `PackedByteArray`，消除每帧重复分配。<br>（*注：初版在 `Unit._sync_special_flags` / `_physics_process` 入口尝试 1-key / 2-key `_sk0`/`_sk1` 快路，ABBA 实测 `+13.45% ~ +22.03%` 负收益，已当场判退。*） | `O201_DOMAIN`（1,263 对）：`diffs=0`，`164.20 → 140.88 ms`（**−14.20%**） |
| **O202** | `UnitSelectionOutline` 同帧缩放缓存 + `Battle._update_depth_order` / `_draw_hp_overlay` / `ShpDetail` / `MiniMap` / `_slide_across_bridge_layers` 综合减负<br>[unit_selection_outline.gd](file:///c:/Users/admin/IronTide/iron_tide/scripts/ui/unit_selection_outline.gd)、[shp_detail.gd](file:///c:/Users/admin/IronTide/iron_tide/scripts/core/shp_detail.gd)、[battle.gd](file:///c:/Users/admin/IronTide/iron_tide/scripts/world/battle.gd)、[minimap.gd](file:///c:/Users/admin/IronTide/iron_tide/scripts/ui/minimap.gd)、[unit.gd](file:///c:/Users/admin/IronTide/iron_tide/scripts/units/unit.gd) | 1. `UnitSelectionOutline.begin_known()` 用 `u._is_missile_unit` 替代 `MISSILE_IDS.has`、新增 `_iso_pose_gen` / `outline._last_iso_gen` 免重复比较 `outline.transform != pose`、新增 `(_frame_w_world, _frame_w_zoom)` 同帧同缩放缓存免 28,000+ 次 `get_viewport()`/`get_canvas_transform()`；<br>2. `ShpDetail.draw()` 新增 `target.size == source.size` 1:1 比例快路（保留 `_shp_detail_refs` LRU 存活红线）；<br>3. `Battle._update_depth_order()` 将静止地面单位 `u._depth_epoch == epoch` 快退前置并改用 `u._sk_len`；`Battle._draw_hp_overlay()` 仅在 `if on_screen:` 内跳过满血无护盾普通建筑的 `b.draw_hp_bar` 与 `Iso.dir(bp)`；<br>4. `MiniMap._draw()` 展开 `projection * pos` 标量乘加、`/ 40.0 → * (1.0/40.0)`、`u._sk_len`、去临时 `Vector2`；<br>5. `Unit._slide_across_bridge_layers()` 直接复用物理步入参 `dt`（省 `get_physics_process_delta_time()`）并合并 `if s_has:`。<br>（*注：本项同步判退了 2 项负收益方案：`_draw_hp_overlay` 屏幕裁剪前前置 `need_any` `+18.69%`、45° 视口反投影世界 AABB 双层裁剪 `+5.34% / +9.00%`。*） | `UnitSelectionOutline.begin_known + end`（6,680 次）：`28.93 → 18.99 ms`（**−34.36%**）；<br>`Battle._update_depth_order`（200 次）：`z_hash=924855745`（0 差异），`95.50 → 90.66 ms`（**−5.07%**） |

---

## 二、临时探针清理、全量无头回归与生产同步

- **临时文件清理**：`TMP_REMAINING=0`（`test-proj/tmp_*` 全部微探针已彻底清理）。
- **全量无头回归（共 25 套全部 `EC=0 / failed=0`）**：
  - **18 套官方标准回归**：`fog_rules` (`EC=0`)、`fog_expiry_equivalence` (**714/714**)、`fog_hold_equivalence` (**300/300**)、`allied_abilities` (`EC=0`)、`unit_neighborhood` (`EC=0`)、`garrison_indicator` (`EC=0`)、`yr_movement` (`EC=0`)、`passing_traffic` (`EC=0`)、`attack_outline` (**34/34**)、`friendly_outline` (**82/82**)、`building_membership` (`EC=0`)、`passage_index` (`EC=0`)、`stuck_retry_fairness` (`EC=0`)、`skirmish_tactics` (**62/62**)、`ai_base_access` (**52/52**)、`skill_clock_edge` (**24/24**)、`ai_dispatch` (**29/29**)、`expansion_dispatch` (`EC=0`)。
  - **3 套桥/建筑动画专项回归**：`bridge_art` (**168/168**)、`bridge_damage` (**76/76**)、`building_animation` (**704/704**)。
  - **2 套 AI 节拍/战略预算专项回归**：`cadence_saved` (**64/64**)、`ai_strategy_cadence_saved` (**63/63**)。
  - **2 套附加回归**：`selection_outline_regression` (**54/54**)、`world_health_batch_regression` (`EC=0`)。
  - *期间查出并即时修复两处边缘问题*：1）`UnitSelectionOutline` 缓存键补齐 `w_cam.zoom == _frame_w_zoom` 使 `friendly_outline` 82/82 全绿；2）`BattleHUD._prod_tip_keys` 补齐 `guide_ctx_sig`（含 `struct_ready`/`structure_jobs`/施工建筑/`rules_mode`）使 `unlock_guidance_regression` 6 条排队/就绪说明断言转绿。
- **生产仓库精准同步**：13 个修改脚本全部同步至 `c:\Users\admin\IronTide\iron_tide`（10 个含生产独有特性——如 `unit.gd` `force_order`/`total_shield_absorbed`、`hud.gd` `_is_inactive()`/`_warzone_editor_mode`/`introduction_tooltip`、`fog_of_war.gd` `_last_rebuild_frame`/`GM.reveal_map`、`battle.gd` `production_exit_stage`、`minimap.gd` `HouseColor.expedition_reinforcement`——均逐 hunk 精准合入并完整保留；严守并行会话目录红线），隔离 `APPDATA` 无头加载 `res://scenes/battle.tscn --quit-after 1` 实测 **`PROD_LOAD EC=0 ERR_COUNT=0`**。

---

## 三、同窗背靠背 6 场 30s 开启 Auto W 满编压测对账（O197 重测 vs O202）

> **口径与宿主机负载披露**：所有 6 场均在同窗背靠背顺序执行，全部 0 报错、`auto_w_disabled=False`、自动存档关闭。其中 `O202` Release 1.5×/1.0× 宿主机 `otherCPU` 略低于 `O197` 同窗重测 `2%–4%`，而 `O202` Native 1.5× 宿主机 `otherCPU` 高出 `O197` 整整 **`+8.6%`**（`25.7%` vs `17.1%`，峰值 `44.4%` vs `29.7%`）。以下严格将**整帧 FPS / P95** 与**目标函数调用量 / 每步局部净耗时**分开报告，并单列物理步与模拟推进。

### 3.1 整帧与模拟推进总览

| 场次 | FPS | Mean (ms) | P50 (ms) | P95 (ms) | P99 (ms) | Max (ms) | 超预算慢帧 | 物理步 / 模拟推进 | 宿主机 `otherCPU` (meas/all, pk) |
| :--- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | :--- |
| `O197` Native 1.5× (同窗重测) | 14.03 | 71.29 | 71.34 | 96.66 | 109.53 | 150.8 | 410/421 (97.4%) | 410 步 / 82.04s | 17.1%/18.0% (pk 29.7%) |
| `O202` Native 1.5× | **14.32** (+2.1%) | **69.84** | **69.96** | **96.35** | 113.64 | 150.5 | 410/430 (**95.3%**) | 409 步 / 81.81s | 25.7%/25.3% (pk 44.4%) |
| `O197` Release 1.5× (同窗重测) | 28.39 | 35.22 | 40.72 | 62.07 | 76.57 | 100.1 | 455/853 (53.3%) | 450 步 / 90.06s | 18.2%/19.8% (pk 35.1%) |
| `O202` Release 1.5× | **32.34** (**+13.9%**) | **30.92** (−12.2%) | **24.93** (**−38.8%**) | **57.64** (**−7.1%**) | **71.08** (−7.2%) | 104.8 | 451/972 (**46.4%**) | 450 步 / 90.03s | 16.2%/17.2% (pk 29.2%) |
| `O197` Release 1.0× (同窗重测) | 34.89 | 28.66 | 22.15 | 56.71 | 71.61 | 120.0 | 605/1048 (57.7%) | 448 步 / 59.83s | 22.2%/22.1% (pk 40.4%) |
| `O202` Release 1.0× | **38.62** (**+10.7%**) | **25.89** (−9.7%) | **19.13** (−13.6%) | **53.20** (**−6.2%**) | **65.63** (−8.4%) | **103.2** | 619/1159 (**53.4%**) | 450 步 / 60.10s | 18.2%/19.9% (pk 31.7%) |

*注：Release 1.5× 均推进满额 `450` 物理步 / `90.0s` 模拟时间，均帧突破 `32.34 FPS`、P50 由 `40.72 ms` 大降至 `24.93 ms`（已低于 `33.33 ms` 帧预算），但 P95 仍为 `57.64 ms`（尚未达到 `≤ 33.33 ms`）；Release 1.0× 推进满额 `450` 步 / `60.10s`，均帧升至 `38.62 FPS`、P95 `53.20 ms`（尚未达到 `60 FPS / P95 ≤ 16.67 ms`）。即便 Native 1.5× 处于 `+8.6%` 逆风背景负载，`O202` 整帧 FPS 与慢帧比例仍优于 `O197`。*

### 3.2 Native 1.5× 真实 6-AI 对局调用量与局部净耗时对账（`O197` 410 步 vs `O202` 409 步，`O202` 逆风 `+8.6%` `otherCPU`）

| 目标热点函数 | 调用量（O197 → O202） | 总 Self / Incl（ms） | 每步变化 | 尖峰榜变化 |
| :--- | ---: | ---: | ---: | :--- |
| `ai_unit_dispatch.gd::_begin` | `831 → 431`（**−48.1%**） | Self `174.1 → 44.0` / Incl `194.1 → 51.6` | Self **−74.6%/st** / Incl **−73.3%/st** | **踢出 Top 20 Self** |
| `skirmish_operations.gd::targets` | — | Incl `283.9 → 214.7` | Incl **−24.2%/st** | — |
| `ai_wall_clearance.gd::allowed` | `50,537 → 2,249`（**−95.5%**） | Incl `13.9 → 1.7` | Incl **−87.4%/st** | — |
| `skirmish_micro.gd::tick` | — | Self `43.3 → 14.6` / Incl `53.9 → 31.4` | Self **−66.3%/st** / Incl **−41.7%/st** | — |
| `hud.gd::BattleHUD.<anonymous lambda>` | — | Incl `128.9 → 4.6` | Incl **−96.4%/st** | **踢出 Top 15 Spikes** |
| `hud.gd::BattleHUD._make_cameo` | `110 → 0`（**−100.0%**） | 战斗中零重建 | **−100%** | — |
| `hud.gd::BattleHUD._apply_pending_skins` | `18 → 8`（**−55.6%**） | Incl `79.5 → 11.3` | Incl **−85.8%/st** | **踢出 Top 15 Spikes** |
| `hud.gd::BattleHUD._refresh_production` | — | Incl `249.6 → 150.2` | Incl **−39.7%/st** | **踢出 Top 15 Spikes** |
| `hud.gd::BattleHUD._refresh_production_impl` | — | Self `49.6 → 0.3` / Incl `246.9 → 147.2` | Self **−99.3%/st** / Incl **−40.2%/st** | **踢出 Top 15 Spikes** |
| `hud.gd::BattleHUD._prod_signature` | — | Incl `57.5 → 25.3` | Incl **−55.8%/st** | — |
| `unit.gd::Unit._limit_turn` | `123,276 → 46,918`（**−61.9%**） | Incl `101.3 → 41.1` | Incl **−59.3%/st** | — |
| `unit.gd::Unit.decorate_tick` | `131,121 → 48,204`（**−63.2%**） | Incl `84.0 → 45.7` | Incl **−45.4%/st** | — |
| `battle.gd::Battle.actor_visible_to_slot` | `195,154 → 136,640`（**−30.0%**） | Self `429.0 → 330.0` / Incl `505.6 → 385.6` | Self **−22.9%/st** / Incl **−23.5%/st** | — |
| `battle.gd::Battle._update_depth_order` | — | Self `240.8 → 212.4` / Incl `296.9 → 268.1` | Self **−11.6%/st** / Incl **−9.5%/st** | — |
| `unit_selection_outline.gd::begin_known` | — | Incl `221.8 → 204.9` | Incl **−7.4%/st** | — |
| `shp_detail.gd::draw` | — | Incl `502.8 → 450.9` | Incl **−10.1%/st** | — |
| `minimap.gd::MiniMap._draw` | — | Self `223.7 → 212.7` | Self **−4.7%/st** | — |
| `battle_request.gd::ally_friend_slots` | — | Self `3.7 → 0.9` / Incl `6.8 → 1.4` | Self **−76.5%/st** / Incl **−79.8%/st** | — |
| `fog_of_war.gd::rebuild` | 215 calls | Self `531.0 → 523.8`（单次 `12.699 ms`） | Self −1.1%/st（逆风 `+8.6%` 下；独立隔离 ABBA 40 次实测 **−18.39%**） | 仍居 Top 1 Spike |

---

## 四、本批判退方案记录（严禁原样重做）

1. **`Unit._sync_special_flags` / `_physics_process` 入口 1-key / 2-key（`_sk0`/`_sk1`）内联快路**：ABBA `+13.45% ~ +22.03%` 负收益。满编 3v3 中 **301/342（88%）** 单位 `special.size() >= 3`，前置 1/2-key 分支对绝大多数单位是纯未命中负担。
2. **`Battle._draw_hp_overlay` 在屏幕裁剪前前置 `need_any`（满血/护盾判断）**：ABBA `+18.69%` 负收益。满编 250 栋敌方建筑全带 `brutal_shield`，先判护盾徒增屏幕外建筑开销；正确落点是仅在 `if on_screen:` 内跳满血无护盾建筑。
3. **`Battle._draw_hp_overlay` 在 45° 等距屏幕投影前加世界坐标 AABB 反投影双层裁剪**：ABBA 单位 `+5.34%`、建筑 `+9.00%` 负收益。45° 菱形视口反投影成轴对齐 AABB 面积翻倍覆盖半图，反而多算一层比较。

---

## 五、未验证范围与下一步关注点

1. **有头真实 GPU 与终极帧率验收尚未达标**：本批验证均为无头模式 + 隔离存档；`shp_detail_regression` 与 `cameo_regression` 属有头渲染/视口专项测试未在无头跑。尽管 Release 1.5× 均帧已达 `32.34 FPS`、P50 降至 `24.93 ms`，但 P95 仍为 `57.64 ms`（目标 `≤ 33.33 ms`），Release 1.0× 为 `38.62 FPS / P95 53.20 ms`（目标 `60 FPS / P95 ≤ 16.67 ms`），仍须按 [O202 交接手册](file:///c:/Users/admin/IronTide/iron_tide/docs/memory/SESSION_2026-12-02_AUTO_W_PERF_HANDOFF_O202.md) 继续滚动推进第三十七批（`O203–O207`）。
2. **下一轮最肥热点已聚焦**：`Unit._physics_process`（`1,575.7 ms` Top 1 Self）、`Building._process`（`580.9 ms` Top 2 Self）、`FogOfWar` 剩余三大块（`SightBatch.rasterize` `460 ms` + `VacatedScratch.raster_vacated` `266.8 ms` + `HeldSightLeases.expire` `224.9 ms`）、`Battle._draw_hp_overlay`（`509.0 ms`）、`Unit._fire_shot`（`443.8 ms`）、`Unit._slide_across_bridge_layers`（`394.6 ms`）与尖峰 `BridgeDamage.restore`（`11.13 ms/c`）、`Battle._refresh_pathing` / `PathService.rebuild_terrain`（`7.42 / 6.71 ms/c`）。
