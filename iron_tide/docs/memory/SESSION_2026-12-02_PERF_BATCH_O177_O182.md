# 战场主干性能优化第三十二批记录（O177–O182 · 开启 Auto W 口径）

- **日期**：2026-12-02
- **版本**：`v0.36`（`iron_tide/project.godot`，保持不变）
- **基准与口径**：尤复速度 4 基准节奏（30 规则刻/秒）、**开启 Auto W**（`--include-auto-w`，核验 `runtime.auto_w_disabled=false`）、隔离测试进程关闭自动存档、保留 15 Hz 物理目标与每渲染帧最多 1 物理步、全画质满编 3v3（`yr_isleland`，345 单位 / 300 建筑 / 6 AI）。
- **冻结对照基线**：第三十一批 `O176v2`（`auto-w-after-o176v2-*`）。
- **本批结果**：同源 0 差异合入 **6 项独立优化（O177–O182）**，严格判退还原 **4 项负收益微改**；**18 套官方无头回归 100% 全绿**；全部 13 个改动脚本精准同步生产仓库（生产 `battle.gd` 已自带同款指针快路）且零报错加载；3 场 30s 满编串行压测全部 0 报错且 **Native 1.5× 首破 15 FPS（`15.45 FPS` / P95 首破 100 ms 至 `94.55 ms` / `gp_self` 首破 50 ms/step 至 `48.940 ms/step`）**、**Release 1.5× 达 `41.07 FPS`（P95 `52.51 ms` / 慢帧 `34.5%` 均创历史最佳）**、**Release 1.0× 达 `47.37 FPS`（P95 首破 50 ms 至 `48.93 ms`）**。

---

## 一、合入改动清单与隔离 ABBA 实测

| 编号 | 模块与核心改动 | 改动脚本 | 隔离满编 ABBA 实测（同输入 0 差异） |
| :--- | :--- | :--- | :--- |
| **O177** | **扩展规则与成长惰性快路**：`ExpansionRules.active()` 直读 `BattleRequest._ext_enabled` 并内联强类型 `Unit`/`Building` 生存与 `expansion_temporary` 判定，消除 12.5 万次三层嵌套函数调用；`UnitExpansionIdle.try_tick_with_state()` 前置 `sz == 2`（`arc_count`+`shot_idle`）专用快路，跳过 `prism_damage` 查表与 8 键分支；`ProgressionExpansion.tick()` 直读 `BattleRequest._ext_enabled`/`unit._is_ally` 并新增 `_passive_exp_cache` 避免重复 `GameData.get_skill()`。 | `scripts/units/expansion_rules.gd`、`scripts/units/unit_expansion_idle.gd`、`scripts/units/progression_expansion.gd` | `ExpansionRules.active` **−41.90%**（`actors=644, diffs=0`）；`UnitExpansionIdle` **−14.40%**（`units=344, diffs=0`） |
| **O178** | **`LocalTraffic` 避让链全面槽位化与桥面门控**：`_friendly_pair_policy()` 内联 `passing` 字典判定（消减 74.8% `passing()` 调用）、改用 `_is_ally` 与 `_team_by_slot` 整型槽位（并补齐 `_team_by_slot_count != house_teams.size()` 自动同步保护兼容回归直改字典）；`can_settle()` 改 `distance_squared_to`、强类型 `Unit`、`has_any_decks()` 与 `_team_by_slot`；`_exact_avoidance_contacts()`/`apply()` 改 `_team_by_slot`；`bridge_direction()`（在距离早退后）与 `_request_yield_after_pair_check()` 增加 `has_any_decks()` 门控。 | `scripts/units/local_traffic.gd` | `_friendly_pair_policy` **−29.28%**（`pairs=600, diffs=0`）；`can_settle` **−15.87%**（`n=243, diffs=0`）；`_exact_avoidance_contacts` **−9.56%**（`n=199, diffs=0`） |
| **O179** | **`PathService` 强类型与 `in_water` 内联 + `YRMovement` + `_move_water_safe`**：为 `PathService.native_map_id` 添加 setter 同步维护 `_has_native_map`/`_is_yr_sov01` 与 `_ensure_native_query_row()` 预缓存 `_native_query_land`/`_native_has_low_bridge`/`_native_has_bridge_sec`，`native_flags()` 改乘法 `_INV_NATIVE_CELL` 与整型 `_native_query_side <= 0`；`in_water()`/`in_naval_water()` 直接内联查表消除 11 万次 `native_flags()` 子函数帧；`YRMovement.factor_at()` 直读 `PathService` 强类型字段并在 `tbl.tiberium == base_f` 时跳过 `Vector2i` 矿石字典查表；`Unit._move_water_safe()`/`_slide_across_bridge_layers()`/`_domain_ok()` 复用 `vel_zero`/`gp`/`_sk_len`/`_is_yr_sov01`。 | `scripts/world/path_service.gd`、`scripts/rules/yr_movement.gd`、`scripts/units/unit.gd` | `in_water` 内联 **−79.75%**（`n=344, diffs=0`）；`YRMovement.factor_at` **−8.25%**（`n=344, diffs=0`） |
| **O180** | **`UnitSelectionOutline` 帧级缓存 + `Unit._ra2` 静态字段缓存**：`UnitSelectionOutline.begin_known()` 新增渲染帧 `_frame_id` 缓存 `_iso_pose`、对 `_rock_t <= 0.0` 单位跳过 `body_draw_transform()` 并仅在变动时写 `outline.color`/`outline.width`（保留 `vp.get_canvas_transform()` 分量比对兼容同帧连续变焦）；`Unit._ra2` setter 同步缓存 `_ra2_tex`/`_ra2_sz`/`_ra2_is_vxl`/`_ra2_is_shp`/`_ra2_rects`/`_ra2_facings`/`_ra2_poses`/`_ra2_regions`/`_ra2_grade`，使 `_draw_ra2_sprite_uncached()`（15,837 次）零字典查表并在命中 `frame_regions` 时直取数组下标。 | `scripts/ui/unit_selection_outline.gd`、`scripts/units/unit.gd` | `UnitSelectionOutline.begin_known+end` **−13.77%**（`n=180, diffs=0`）；实机 `begin_known` 含子 **−23.0%**、`_draw_ra2_sprite_uncached` 含子 **−12.7%** |
| **O181** | **AI 经济选址 P95 尖峰削峰 + 参战判定掩码化**：`SkirmishEconomy.placement()` 前置 `world.limit_reason()` 并透传 `proven_limit`、静态预计算 64 个偏移 `_placement_offsets`（0 次 `rotated()`）、消除嵌套 `filter`/`all` 闭包与 3,200 次字典分配，改为 `PackedVector2Array` + `Array[Vector3]` 原生 C++ `sort()`（按 `(score, idx, 0)` 严格保序）；`Unit` 新增 `_SF_AI_NON_FIGHTER` 位掩码覆盖 `SkirmishTactics.fighter()`（13.2 万次）全部 7 个键；`SkirmishTactics.expansion_site_ok()` 改为分边桶 `_buildings_for_side()` 与顶层常量 `_BASE_ACCESS`；隔离仓 `battle.gd::build_spot_ok` 补齐 `is_same(cached.get("ref"), bd)` 指针快路（生产仓已自带）。 | `scripts/world/skirmish_economy.gd`、`scripts/world/skirmish_tactics.gd`、`scripts/units/unit.gd`、`scripts/world/battle.gd`（隔离仓） | `SkirmishEconomy.placement` **−28.66%**（`ais=5, diffs=0`，单次 5 AI 立省 `53.7 ms`！）；`SkirmishTactics.fighter` **−19.45%**（实机含子 **−12.8%**） |
| **O182** | **`Ra2Sfx` 缓存扩容与到期时间池 + `AttackTargetOutlines` 扫除短路 + `HeldSightLeases` 尺寸快检**：`Ra2Sfx.CACHE_BYTES` 由 `16 → 64 MB` 防满编 `.wav` 频繁驱逐，`_stream()` 直接缓存命中跳过 `GameData.ra2_sfx_path()`，新增 `_pool_end_msec` / `_global_pool_end_msec` 避免 32 槽满载时每次 32 次 `AudioServer` 锁查 `.playing`（提前 20ms 边界仍查真实 `.playing` 保证等价）；`AttackTargetOutlines.refresh()` 统计唯一活跃键数 `f_seen`/`a_seen`，仅尺寸不符时才调用 `_sweep_stale()`；`HeldSightLeases.expire()` 在 `source != shadow` 前置 `source.size() != shadow.size()`。 | `scripts/core/ra2_sfx.gd`、`scripts/ui/attack_target_outlines.gd`、`scripts/world/held_sight_leases.gd` | `Ra2Sfx._stream` **−48.75%**（`files=24, diffs=0`）；`Ra2Sfx._take_player_index` **−41.40%**（实机 **−80.4%**）；`AttackTargetOutlines._sweep_stale` 实机调用 **−94.3%** |

---

## 二、本批严格判退还原项（记入禁区，严禁原样重做）

1. **`Unit._weapon_for_target` 用 `s.has_all(_special_keys_snap)` 判定 `_SF_WEAPON_MOD`**：**+27.11%**（`5,310.5 → 6,750.0 us`，满编 341/344 单位 `special` 含多键，每次调 `has_all` 反比原逻辑更慢）。
2. **`ExpansionRules.talent_rank` 拆分 `if actor is Unit / elif actor is Building`**：**+17.64%**（`1,281.5 → 1,507.5 us`，满编 83% 非 ally 单位旧版首行 `actor.side != "ally"` 即可直接早退）。
3. **`ExpansionRules.temporary` 前置 `not sp.is_empty()` 检查**：**+6.18%**（`1,326.0 → 1,408.0 us`，满编 99% 单位 `special` 非空，前置 `is_empty()` 为纯额外分支）。
4. **`LocalTraffic.bridge_direction` 把 `has_any_decks()` 提前到 `distance_squared_to(waypoint) < 6400` 之前**：**+53.67%**（`2,807.0 → 4,313.5 us`，静止单位原距离早退无需查 `_navigation_world()`；改为留在距离早退之后、调 `bridge_at` 之前）。

---

## 三、回归测试与生产仓库同步校验

- **临时探针清零**：`test-proj` 中 `TMP_REMAINING=0`。
- **隔离工程 18 套官方无头回归 100% 全绿**：
  - 原 16 套：**70,357 / 70,357**（`fog_rules` 582/582、`fog_expiry_equivalence` 714/714、`fog_hold_equivalence` 300/300、`allied_abilities` 240/240 仅含既有历史 `equip_hero_cards` 1 条 stderr、`unit_neighborhood` 121/121、`garrison_indicator` 44/44、`yr_movement` **284/284** 直线坦克位移 `177.685546875` 逐位一致、`passing_traffic` **872/872**、`attack_outline` 34/34、`friendly_outline` **82/82**、`building_membership` 1,202/1,202、`passage_index` 65,732/65,732、`stuck_retry_fairness` 12/12、`skirmish_tactics` 62/62、`ai_base_access` 52/52、`skill_clock_edge` 24/24）；
  - `ai_dispatch_regression`：**29 / 29**；
  - `expansion_dispatch_regression`：退出码 `0`、0 报错。
- **生产仓库精准同步**：本批 13 个改动脚本（生产 `battle.gd` 已自带 `is_same(cached.ref, bd)`）全部逐 hunk 精准同步至 `c:\Users\admin\IronTide\iron_tide`，完整保留全部生产独有逻辑（含 `local_traffic.gd` 空军友方免避让、`ra2_sfx.gd` 战役语音互斥、`skirmish_tactics.gd` 尤里工厂 `YAWEAP`/`YABRCK`、`unit.gd` 新英雄燃芯绘制等）。隔离 `APPDATA`（`prod-load-o182`）无头加载 `res://scenes/battle.tscn --quit-after 1`：`EXIT_CODE=0`，**`ERR_COUNT=0`**。

---

## 四、30s 开启 Auto W 满编压测实机对账（O176v2 → O182）

### 4.1 整帧与宿主机负载分层表（全 0 脚本报错，`auto_w_disabled=false`）

| 测试场次 | FPS | Mean (ms) | P50 (ms) | P95 (ms) | P99 (ms) | Max (ms) | 超预算慢帧 | 物理步 / 模拟推进 | 宿主 `otherCPU` (meas/all/pk) |
| :--- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | :--- |
| `o176v2-native-1.5x`（冻结基线） | 14.24 | 70.22 | 68.67 | 101.67 | 137.41 | 158.0 | 411 (96.0%) | 409 / 81.81s | 11.2% / 10.6% (pk 24.7%) |
| **`o182-native-1.5x`（最新基线）** | **15.45** | **64.72** | **64.35** | **94.55** | **130.62** | 224.9 | **432 (93.1%)** | **426 / 85.27s** | **8.3% / 8.2% (pk 22.9%)** |
| `o176v2-rel-1.5x`（偏忙窗） | 32.63 | 30.65 | 24.75 | 62.48 | 82.56 | 156.8 | 459 (46.9%) | 447 / 89.45s | 17.6% / 17.6% (pk 31.9%) |
| `o176-rel-1.5x`（清净窗参考） | 38.97 | 25.66 | 18.55 | 54.04 | 77.97 | 116.2 | 440 (37.6%) | 449 / 89.90s | 10.9% / 12.0% (pk 24.4%) |
| **`o182-rel-1.5x`（清净窗）** | **41.07** | **24.35** | **16.99** | **52.51** | **72.45** | 147.4 | **425 (34.5%)** | **449 / 89.92s** | **8.2% / 9.4% (pk 21.2%)** |
| `o176v2-rel-1.0x`（偏忙窗） | 42.84 | 23.34 | 15.40 | 53.12 | 72.17 | 113.7 | 608 (47.3%) | 449 / 60.00s | 15.4% / 15.0% (pk 30.2%) |
| **`o182-rel-1.0x`（清净窗）** | **47.37** | **21.11** | **14.07** | **48.93** | **68.08** | 152.5 | **615 (43.3%)** | **448 / 59.87s** | **8.9% / 10.3% (pk 24.6%)** |

> 注：本轮 3 场均处清净宿主机窗口（`otherCPU 8.2%–8.9%`），参考未改函数单次耗时偏快 `1.8%–3.9%`（整帧提速叠加约 2–4% 低载红利），下方逐函数调用数与含子降幅（`−10% ~ −94%`）确证真实工作量大幅落袋。

### 4.2 Native 1.5× 游戏总自耗与逐项实机落袋（`o176v2` → `o182`）

- **总游戏脚本自耗**：`48.345 → 44.932 ms/f`（**−7.06%**），`50.591 → 48.940 ms/step`（**−3.26%，净省 −1.651 ms/step，首次跌破 50 ms/step 大关！**）。
- **Top 15 含子全线下降**：`unit.gd::_physics_process` **`30.079 → 28.714 ms/st`（−4.5%，净降 −1.365 ms/st）**、`_process_combat` **−7.6%**、`unit.gd::_draw` **−7.7%**（`_draw_pose` **−8.2%**）、`house_ai.gd::run_decisions` **−7.6%**、`_move_toward` **−4.7%**、`_process_harvester` **−5.0%**。
- **逐项落袋核验**：
  - **O177**：`expansion_rules.gd::active` 含子 `0.404 → 0.174 ms/st`（**−56.8%**）；`unit_expansion_idle.gd::try_tick_with_state` 含子 **−8.4%**；`progression_expansion.gd::tick` 含子 **−9.8%**。
  - **O178**：`local_traffic.gd::passing` 调用 **`61,816 → 15,564`（−74.8%）** / 含子 **−71.0%**；`_friendly_pair_policy` 含子 **−30.7%**；`can_settle` 含子 **−15.3%**；`apply` 含子 **−3.2%**。
  - **O179**：`path_service.gd::native_flags` 调用 **`129,745 → 15,382`（−88.1%）** / 含子 **−92.2%**；`path_service.gd::in_water` 含子 **−41.5%**；`yr_movement.gd::factor_at` 含子 **−10.4%**；`unit.gd::_domain_ok` 含子 **−26.2%**；`unit.gd::_move_water_safe` 含子 **−8.5%**。
  - **O180**：`unit_selection_outline.gd::begin_known` 含子 **`0.636 → 0.490 ms/st`（−23.0%）**；`unit.gd::_draw_ra2_sprite_uncached` 自耗 **−10.6%** / 含子 **`1.891 → 1.650 ms/st`（−12.7%）**；`ra2_art.gd::sprite_grade` 调用 **−95.4%**、`frame_size` **−18.1%**、`src_rect` **−15.0%**。
  - **O181**：`skirmish_economy.gd::placement` 自耗 **`2,715.3 → 748.7 us/c`（−73.5%）** / 含子 **−21.9%**；`skirmish_tactics.gd::fighter` 含子 **−12.8%**；`expansion_site_ok` 含子 **−13.5%**；`house_ai.gd::_manage_base` 含子 **−9.8%**。
  - **O182**：`ra2_sfx.gd::_take_player_index` **`14.85 → 2.93 us/c`（−80.4%）**、`_cached_stream` 调用 **`2,384 → 61`（−97.4%）**、`_play_sound` 含子 **−23.9%**；`attack_target_outlines.gd::_sweep_stale` 调用 **`772 → 44`（−94.3%）** / 含子 **−90.3%**；`held_sight_leases.gd::expire` 含子 **−10.1%**。

---

## 五、未验证与待续范围

- 当前所有 30s 满编压测均为无头模式 + 隔离存档；**有头全画质 1× 60 FPS（P95 ≤ 16.67 ms）与 1.5× 30 FPS（P95 ≤ 33.33 ms）** 仍待后续继续削峰（尤其是 Release 1.5× P95 `52.51 → ≤33.33 ms` 与 1.0× P95 `48.93 → ≤16.67 ms` 的尖峰帧压制）后再执行正式验收。
- 下一步交接清单见 [SESSION_2026-12-02_AUTO_W_PERF_HANDOFF_O182.md](SESSION_2026-12-02_AUTO_W_PERF_HANDOFF_O182.md)。
