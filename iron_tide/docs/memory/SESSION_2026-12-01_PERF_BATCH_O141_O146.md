# 开启 Auto W 战场主干性能优化第二十六批（O141–O146）

- **日期**：2026-12-01
- **版本**：`v0.36`（未升版）
- **口径**：尤复速度 4 基准节奏（30 规则刻/秒）、开启 Auto W（`--include-auto-w`，`runtime.auto_w_disabled=false`）、保留 15 Hz 物理目标、每渲染帧最多 1 物理步与插值、全画质与满编 3v3 规模（345 单位、300 建筑，6 AI），隔离测试进程自动存档关闭。
- **验收状态**：6 项独立优化（8 个独立可验子项）全部 0 差异、全部净赢通过满编同进程 ABBA（**6 项合入 / 0 项判退**），已双向精准同步至隔离源码与生产仓库；16 套官方无头回归 **70,357 / 70,357 全绿**；3 场 30s 开启 Auto W 串行压测 0 报错。

---

## 一、本批 6 项独立优化与满编 ABBA 实测

| 编号 | 优化目标与核心机制 | 修改文件 | 同源 0 差异验证 | 满编 ABBA 实测 | 裁决 |
|---|---|---|---|---|---|
| **O141** | **全工程 `battle_call_counters.gd` 零开销门控**：28 个脚本（零 leftover）统一顶层 `const _COUNTERS` + `if _COUNTERS.owner != 0` 门控全部 `enter(...)` / `iterations(...)`；`bridge_traffic.gd` 复用 `Counters`，`house_ai.gd` 继承 `skirmish_ai.gd._COUNTERS` | 全仓 28 脚本（含 `unit.gd`、`battle.gd`、`fog_of_war.gd`、`building.gd`、`auto_w.gd`、`path_service.gd` 等） | 开启采样冒烟 `active_points=69 recorded_calls=8162` 完整保留 | `2674.9 → 1209.0 us` (**−54.80%**) | **合入** |
| **O142** | **`FogOfWar` 零 CoW `VacatedScratch`**：新增 `VacatedScratch` 类与 `_empty_bytes`，`_hold_vacated_scouts()` 原地 `buf[idx]` 与 `Array[int]` 彻底消除每次移动单位 50KB `PackedByteArray`/`PackedInt32Array` CoW 深拷贝；写回 `visible_cells`/`explored_cells` 前暂置 `_empty_bytes` 降引用计数至 1 实现原地写入；保留 `SightBatch.raster_vacated_bytes` 旧签名 | `scripts/world/fog_of_war.gd` | `SCOUTS=622 MOVED=60 WIDTH=225 DIFFS=0` | `2901.8 → 2792.9 us` (**−3.75%**) | **合入** |
| **O143** | **`Unit._physics_process` 大热点减负**：`AlliedAbilities.tick_actor` 返回 `keys_mutated: bool`、`AutoW.tick` 返回是否触发 `evaluate`；`VeterancyIndicator` / `HealingIndicator` 维护静态 `_active_ids` 替代每帧 2 次 `has_meta`；`unit.gd` 顶层常量化 `_AUTO_W`/`_VET_IND`/`_HEAL_IND`/`_GRIZZLY_REFRESH`，6 个 finish FX 属性加自动维护 `_has_finish_fx` 的 setter，`setup()` 预计算 8 个稀有单位 `_has_special_uid_tick`，`_ready()` 缓存 `_cached_instance_id`，`_physics_process` 仅在变更时调用 `_sync_special_flags()` 并复用 `phys_frame`/`self_id` | `scripts/units/allied_abilities.gd`、`scripts/units/auto_w.gd`、`scripts/ui/veterancy_indicator.gd`、`scripts/ui/healing_indicator.gd`、`scripts/units/unit.gd` | `UNITS=341 FLAG_DIFFS=0 FX_DIFFS=0 UID_DIFFS=0 META_DIFFS=0` | `2744.7 → 1193.3 us` (**−56.52%**) | **合入** |
| **O144** | **`Battle.actor_visible_to` & `FogOfWar._publish_combat_sight` 成长单位可见性解放**：查实满编几乎所有单位均含 `special["progression_v1"]` 导致误触发 `check_dive_cloak=true`（实际仅 `BEAG` 黑鹰 `dive_momentum` 触发）；新增 `AlliedAbilities._dive_cloak_ids` 并在 `expansion_talents.gd` 与 `Unit._sync_special_flags` 维护；`Battle.actor_visible_to` 与 `Unit._ordinary_weapon_visibility` 接入空集门控并复用强类型 `u: Unit`；`FogOfWar._publish_combat_sight` 动态选择 `vis_mask` 解放视野内 95%+ 成长敌军免回落 `actor_visible_to` | `scripts/units/allied_abilities.gd`、`scripts/units/expansion_talents.gd`、`scripts/units/unit.gd`、`scripts/world/battle.gd`、`scripts/world/fog_of_war.gd` | 全图 `345×6` + 人造 `dive_cloak=3.0` 隐身/显形 `DIFFS=0` | `18866.4 → 4198.5 us` (**−77.75%**, `pairs=1035`) | **合入** |
| **O145** | **`UnitSelectionOutline.capture` 稳态早退 + `Unit._traffic_collision_exceptions` 标量内联**：O145a 在 `Layer` 新增 `last_dest`，在 `destination.grow(w)` 前做全参数稳态早退；O145b 外提 `ox`/`oy`/`base_reach`/`teams`/`my_team`/`self_ground`，标量距离平方，内联敌我判定（非友军跳过，地面友军含步兵直判 `true`，其余走 `LocalTraffic._friendly_pair_policy`；生产保留 `known_world = null` 第三参数） | `scripts/ui/unit_selection_outline.gd`、`scripts/units/unit.gd` | O145a `DIFFS=0`；O145b `UNITS=345 EXC=538 DIFFS=0` | O145a `3047.2 → 1980.1 us` (**−35.02%**)；O145b `5394.1 → 3857.4 us` (**−28.49%**) | **合入** |
| **O146** | **`Battle._update_depth_order` & `Battle._draw_hp_overlay` 减负**：O146a 仅在 `u.occluded_by_bridge` 为真时清零，合并 `SF_DEPTH = _SF_AIR_LIFT \| _SF_TRAFFIC` 单次门控，拆分 `is_air` 与非空军快路跳过 95%+ 地面单位 4 重 `deck` 检查（不加已判退 `z_index != z`；生产保留 `production_exit_stage == "ramp"`、`overpass == null`、`_war_factories`）；O146b `_draw_hp_overlay()` 外提 `HealingIndicator._active_ids` 替换每单位 `u.has_meta(heal_pulse_key)` | `scripts/world/battle.gd` | O146a `UNITS=345 DIFFS=0`；O146b `UNITS=345 DIFFS=0` + 合成治疗脉冲验证 | O146a `7242.4 → 6402.6 us` (**−11.59%**)；O146b `1546.9 → 151.9 us` (**−90.18%**) | **合入** |

---

## 二、测试与隔离同步验证

- **临时脚本清理**：删除 `test-proj/_tmp_abba_o141.gd` ~ `_tmp_abba_o145_o146.gd`，确证 `TMP_REMAINING=0`。
- **官方无头回归（隔离 `test-proj` + 隔离 `APPDATA`）**：分 4 批运行 16 套覆盖迷雾、技能、交通、轮廓、建筑成员、通道索引、AI 战术与时钟边界的官方无头回归，**总计 `70,357 / 70,357` 全绿（`failed=0`，零新增脚本错误）**：
  - Batch 1：`fog_rules_regression` 582/582、`fog_expiry_equivalence_regression` 714/714、`fog_hold_equivalence_regression` 300/300、`allied_abilities_regression` 240/240（含 1 条既有旧测试 `unit.gd:909 equip_hero_cards` 无 `attack_bonus` 字典报错，与本批无关）
  - Batch 2：`unit_neighborhood_regression` 121/121、`garrison_indicator_regression` 44/44、`yr_movement_regression` 284/284、`passing_traffic_regression` 872/872
  - Batch 3：`attack_outline_regression` 34/34、`friendly_outline_regression` 82/82、`building_membership_regression` 1,202/1,202、`passage_index_regression` 65,732/65,732
  - Batch 4：`stuck_retry_fairness_regression` 12/12、`skirmish_tactics_regression` 62/62、`ai_base_access_regression` 52/52、`skill_clock_edge_regression` 24/24
- **生产仓库同步与说明**：O141 28 脚本与 O142–O146 9 脚本均已完成生产仓库双向精准同步（保留生产独有逻辑与签名）。同步后测试加载 `iron_tide/scenes/battle.tscn` 时，因并行会话正编辑 `scripts/warzone/realtime_sim.gd` 与 `scripts/world/allied_retail_script.gd`（本任务边界严禁触碰）导致 `game_data.gd` 级联编译受阻；日志确认零一条错误来自本批同步文件，待并行会话收尾后复验生产主工程全场景加载。

---

## 三、30 秒开启 Auto W 满编压测对账（O140 → O146，并列低载参考 O134）

### 3.1 三场串行整帧与物理推进指标（`auto_w_disabled=false`，`errs=0`）

| 压测档位 | 版本 | FPS | Mean (ms) | P50 (ms) | P95 (ms) | P99 (ms) | 慢帧数/比例（超各自预算） | 实际物理步 | 模拟推进 (s) | 宿主机 `otherCPU (meas/all)` |
|---|---|---:|---:|---:|---:|---:|---:|---:|---:|---:|
| 原生 1.5×（带探针） | O134 (低载参考) | 12.03 | 83.14 | 80.37 | 124.49 | 171.69 | 348/361 (96.4%) | 348 | — | 15.5% / 15.5% |
| 原生 1.5×（带探针） | O140 (上轮基线) | 10.80 | 92.87 | 88.99 | 137.88 | 183.63 | 320/324 (98.8%) | 320 | 64.00 | 26.9% / 32.2% |
| **原生 1.5×（带探针）** | **O146 (本轮)** | **11.30** | **88.70** | **86.58** | **131.24** | **155.93** | **338/339 (99.7%)** | **338** | **67.67** | **34.9% / 35.3%** |
| Release 无头 1.5× | O134 (低载参考) | 26.27 | 38.15 | 40.74 | 67.70 | 95.10 | 459/788 (58.2%) | 448 | 89.63 | 16.7% / 17.7% |
| Release 无头 1.5× | O140 (高载窗) | 15.07 | 66.39 | 64.68 | 108.52 | 153.99 | 417/452 (92.3%) | 414 | 82.75 | 49.3% / 50.5% |
| **Release 无头 1.5×** | **O146 (重度抢核窗)** | **12.40** | **80.87** | **70.42** | **167.53** | **334.35** | **352/372 (94.6%)** | **350** | **69.97** | **58.9% / 59.9%** |
| Release 无头 1.0× | O134 (低载参考) | 36.40 | 27.49 | 21.48 | 55.95 | 74.85 | 627/1092 (57.4%) | 449 | 60.06 | 16.9% / 18.1% |
| Release 无头 1.0× | O140 (高载窗) | 20.43 | 49.07 | 51.83 | 84.64 | 111.14 | 525/613 (85.6%) | 437 | 58.32 | 42.3% / 43.3% |
| **Release 无头 1.0×** | **O146 (高载窗)** | **19.93** | **50.21** | **52.68** | **86.99** | **114.00** | **519/598 (86.8%)** | **431** | **57.57** | **40.4% / 40.4%** |

> 注：Release 无头 1.5× 压测期间宿主机后台 CPU 占满近 60%（`otherCPU=58.9%/59.9%`），严禁与低载 O134（`16.7%`）跨负载硬比绝对 FPS；正式双档帧率验收须在干净低载环境重测。原生 1.5× 在 `otherCPU` 从 `26.9% → 34.9%` 进一步恶化的情况下，**FPS 逆势提升 `+4.6%`（`10.80 → 11.30`），P95 降 `6.64 ms`，P99 降 `27.70 ms`，物理推进多跑 `+18` 步（`64.00s → 67.67s`）**。

### 3.2 原生 1.5× 全量函数级剖析（O140 → O146）

- **总脚本自耗**：
  - `All-script self ms/f`：`115.934 → 104.855 ms/f`（**−9.56%**，单帧直省 **`11.08 ms/f`**，甚至在 `otherCPU=34.9%` 下反超低载 O134 的 `105.448 ms/f`！）
  - `Gameplay self ms/f`：`61.662 → 59.452 ms/f`（**−3.58%**；未改参考 Top6 自耗 `+1.13%`，等 CPU 归一化 **−4.66%**）
- **未改参考 Top6 校准**（`Building._process`、`Unit._slide_across_bridge_layers`、`Unit._refresh_target`、`MiniMap._draw`、`ShpDetail.draw`、`AiUnitDispatch._begin`）：合计 `4.372 → 4.421 ms/f`（**+1.13%**，本场微逆风）。
- **逐项真实战场落袋对账（调用量 / 自耗 / 含子严格分列）**：
  - **O141 (`battle_call_counters`)**：`--native-profile` 诊断脚本会主动启动 `owner != 0` 收集计数器，故诊断场仍显示 `2,607 + 730 = 3,338 次/f`（`1.39 ms/f`）；在正常游玩与 `--frame-only` Release 下 `owner == 0`，全部 28 脚本零调用跳过（ABBA −54.80%）。
  - **O142 (`FogOfWar` 零 CoW)**：`SightBatch.raster_vacated_bytes` `37.2 → 0.0/f`（−100%），由 `VacatedScratch.raster_vacated` `0.550 ms/f`（−9.4%）+ `clear_used` `0.008` + `ensure_size` `0.003` 接替；`_hold_vacated_scouts` 自耗 `0.441 → 0.424 ms/f`（−3.9%）、含子 `1.586 → 1.535 ms/f`（**−3.26%**）。
  - **O143 (`Unit._physics_process` 大热点)**：`Unit._sync_special_flags` 调用 **`477.1 → 421.4/f`（−11.7%，每帧实省 55.7 次）**、自耗 `0.784 → 0.756 ms/f`（−3.6%）；`Unit._physics_process` 含子 **`37.955 → 36.391 ms/f`（单帧实省 `1.564 ms/f` / −4.12%）**，自耗 `3.991 → 4.003 ms/f`（微逆风下等 CPU −0.8%）。
  - **O144 (`actor_visible_to` & `_publish_combat_sight`)**：`Battle.actor_visible_to` 调用 **`555.2 → 501.9/f`（−9.6%，每帧省 53.3 次）**、自耗 `1.318 → 1.238 ms/f`（−6.1%）、**含子 `1.780 → 1.549 ms/f`（−13.0%）**；`FogOfWar._publish_combat_sight` 自耗 `0.706 → 0.657 ms/f`（−6.9%）、**含子 `1.995 → 1.787 ms/f`（−10.4%）**；`Unit._ordinary_weapon_visibility` 自耗 **−15.1%**、**含子 `0.082 → 0.045 ms/f`（−45.0%）**。
  - **O145a (`UnitSelectionOutline.capture`)**：调用量略增（`156.9 → 162.1/f`, +3.3%）下，自耗逆势降 `0.590 → 0.574 ms/f`（−2.6%），单次耗时 **−5.8%**。
  - **O145b (`Unit._traffic_collision_exceptions`)**：`LocalTraffic.friendly_unit_pair` 调用 **`41.3 → 22.2/f`（−46.2%）**、含子 **`0.123 → 0.061 ms/f`（−50.3%）**；`_friendly_pair_policy` 含子 **−19.8%**；整体 `_traffic_collision_exceptions` **含子 `0.677 → 0.631 ms/f`（−6.91%）**，零成本转移。
  - **O146a (`Battle._update_depth_order`)**：自耗 **`0.780 → 0.721 ms/f`（−7.6%）**、含子 **`0.922 → 0.875 ms/f`（−5.1%）**。
  - **O146b (`Battle._draw_hp_overlay`)**：自耗 **`1.343 → 1.303 ms/f`（−2.9%）**、含子 **`3.966 → 3.876 ms/f`（−2.3%）**。

---

## 四、O146 最新 Top 20 游戏自耗大热点（供下轮接力）

1. `Unit._physics_process` — self `4.003 ms/f` / incl `36.391 ms/f` (342.0/f)
2. `Building._process` — self `1.388 ms/f` / incl `7.700 ms/f` (300.4/f)
3. `Battle._draw_hp_overlay` — self `1.303 ms/f` / incl `3.876 ms/f` (1.0/f)
4. `Battle.actor_visible_to` — self `1.238 ms/f` / incl `1.549 ms/f` (501.9/f)
5. `Unit._fire_shot` — self `1.169 ms/f` / incl `2.238 ms/f` (2.7/f，含 `Inviso` 同步 `_explode`)
6. `FogOfWar.rebuild` — self `1.085 ms/f` / incl `8.197 ms/f` (0.5/f)
7. `Unit._slide_across_bridge_layers` — self `0.769 ms/f` / incl `1.456 ms/f` (66.1/f)
8. `Unit._sync_special_flags` — self `0.756 ms/f` / incl `0.779 ms/f` (421.4/f)
9. `Battle._update_depth_order` — self `0.721 ms/f` / incl `0.875 ms/f` (1.0/f)
10. `FogOfWar._publish_combat_sight` — self `0.657 ms/f` / incl `1.787 ms/f` (0.6/f)
11. `HeldSightLeases.expire` — self `0.628 ms/f` / incl `0.905 ms/f` (2.1/f)
12. `MiniMap._draw` — self `0.622 ms/f` / incl `1.122 ms/f` (0.3/f)
13. `Unit._refresh_target` — self `0.591 ms/f` / incl `3.467 ms/f` (107.9/f)
14. `FogOfWar.SightBatch.rasterize` — self `0.590 ms/f` / incl `1.074 ms/f` (1.0/f)
15. `AiUnitDispatch._begin` — self `0.584 ms/f` / incl `0.714 ms/f` (2.0/f)
16. `UnitSelectionOutline.capture` — self `0.574 ms/f` / incl `0.604 ms/f` (162.1/f)
17. `FogOfWar.VacatedScratch.raster_vacated` — self `0.550 ms/f` / incl `0.571 ms/f` (36.0/f)
18. `FogOfWar._apply_live_masks` — self `0.493 ms/f` / incl `0.503 ms/f` (0.5/f)
19. `Unit._traffic_collision_exceptions` — self `0.492 ms/f` / incl `0.631 ms/f` (66.2/f)
20. `Battle.actor_alive` — self `0.478 ms/f` / incl `0.478 ms/f` (1,223.0/f)
