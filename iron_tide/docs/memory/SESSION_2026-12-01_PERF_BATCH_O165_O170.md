# 开启 Auto W 战场主干性能优化第三十批（O165–O170）实测记录

- **日期**：2026-12-01
- **版本**：`v0.36`（`iron_tide/project.godot`，不升版）
- **基线版本**：`O164`（隔离基线 `c:\Users\admin\IronTide\.validation\opt-20261130-1310\source`）
- **验证口径**：尤复速度 4 基准节奏（30 规则刻/秒）、开启 Auto W（`--include-auto-w`，核验 `runtime.auto_w_disabled=false`）、隔离测试进程关闭普通自动存档与远征定时检查点、保留 15 Hz 物理目标与每渲染帧最多 1 物理步、全画质满编 3v3 规模（`end.itsave`：`yr_isleland`，345 单位 / 300 建筑 / 6 AI）。

---

## 一、本批 6 项独立合入改动与满编 ABBA 验收

每项均在满编 `end.itsave` 解除暂停推进 25 物理帧后的同源状态下做 0 差异行为对照 + 同进程 ABBA 验收，全部通过后独立合入隔离基线并精准同步至生产仓库（共 18 个脚本文件，完整保留生产仓独有逻辑，未触碰任何并行会话文件）。

| 编号 | 改动主题 | 修改入口 | 同源 ABBA 局部实测（满编 0 差异） |
| --- | --- | --- | --- |
| **O165** | `Battle._update_depth_order` 静止地面单位实例整型字段快路 + 零冗余 `z_index` 写入 + `PathService.has_any_decks()` | `scripts/world/path_service.gd`<br>`scripts/units/unit.gd`<br>`scripts/world/battle.gd` | `diffs=0, movers=85/340`：**`579,603 → 538,867 us`（−7.03%）** |
| **O166** | `ProgressionExpansion2.tick` 单遍 `_V2_KEY_BITS` 键掩码门控 6 个子模块 + `UnitExpansionIdle` 静态门控与 `sz==6/0` 快路 | `scripts/units/progression_expansion_2.gd`<br>`scripts/units/unit_expansion_idle.gd` | `PE2`（25 单位 `diffs=0`）：**`397,484 → 219,319 us`（−44.82%）**<br>`UnitExpansionIdle`（159 单位 `diffs=0`）：**−0.48%** |
| **O167** | `Unit._slide_across_bridge_layers` `test_move` 零碰撞快路跳过 `_traffic_collision_exceptions` 与 `move_and_slide()` + `_team_by_slot` / `has_any_decks` | `scripts/units/unit.gd` | `movers=86, diffs=0, max_err=0.000000`：**`200,168 → 189,117 us`（−5.52%，整合版去重后净赢更大）** |
| **O168** | `Battle.actor_visible_to_slot` 剩余高频包装调用直连 + 循环外预取 `pre_cells` | `scripts/world/battle.gd`<br>`scripts/world/skirmish_tactics.gd`<br>`scripts/world/skirmish_operations.gd`<br>`scripts/ui/minimap.gd`<br>`scripts/ui/attack_target_outlines.gd`<br>`scripts/buildings/building.gd`<br>`scripts/units/auto_w.gd` | `actors=640, diffs=0`：**`636,776 → 474,053 us`（−25.55%）** |
| **O169** | `RA2Art.facing_index` 利用尺度不变性去 `sqrt`/缓存轴 + 8 处高频 `AlliedAbilities.frozen` `_frozen_candidates.is_empty()` 门控 + `Unit.is_air_target` 用 `_sk_len` | `scripts/core/ra2_art.gd`<br>`scripts/units/unit.gd`<br>`scripts/buildings/building_damage_fire.gd`<br>`scripts/buildings/building_repair_indicator.gd`<br>`scripts/world/ai_unit_dispatch.gd`<br>`scripts/world/bridge_traffic.gd`<br>`scripts/world/skirmish_campaign.gd`<br>`scripts/world/ai_base_access.gd` | `facing_index`（2,000 角度穷举 `diffs=0`）：**`217,063 → 188,108 us`（−13.34%）**<br>`frozen` 门控（340 单位 `diffs=0`）：**`54,062 → 31,914 us`（−40.97%）** |
| **O170** | `Battle._draw_hp_overlay` 单位血条/状态外层门控（跳过 77.2% `draw_world` 与 54.1% `draw_hp_bar`）+ `UnitStatus._fast_empty_world_status` 补齐 `sz==4/6/0` | `scripts/world/battle.gd`<br>`scripts/ui/unit_status.gd` | 满编 316 活跃单位实测跳过 `244/316`（77.2%）`draw_world` 与 `171/316`（54.1%）`draw_hp_bar` |

### 本批严格判退方案（均已还原，不合入）
1. **`Battle._update_depth_order` 外部字典缓存静止单位（`_d_epoch.get(uid)` / `_d_pos.get(uid)`）**：ABBA 实测 **`+9.75%`**（`598,271 → 656,624 us`），字典哈希查表比浮点投影更贵；改为 `Unit` 实例整型字段 `_depth_epoch` / `_depth_z` 后反赢 **−7.03%**。
2. **`ProgressionExpansion2.tick` 仅用 `s.size() > 1` 粗门控子模块**：ABBA 实测 **`+5.56%`**（`342,390 → 361,437 us`），因满编合格单位普遍含 2–3 个记账键导致粗门控几乎全失效；改用单遍 `_V2_KEY_BITS` 精确键掩码后反赢 **−44.82%**。

---

## 二、回归验证与生产同步校验

- **隔离测试工程（`test-proj`）临时探针清零**：`TMP_REMAINING=0`。
- **18 套官方无头回归（`reg-o170`）100% 全绿**：
  - 原 16 套：**70,357 / 70,357**（含 `yr_movement_regression` **284/284** 直线坦克位移 `177.685546875` 逐位一致、`passing_traffic_regression` **872/872**、`fog_*` 全绿、`attack_outline`/`friendly_outline` 全绿、`allied_abilities_regression` 240/0 失败）；
  - `ai_dispatch_regression`：**29 / 29**；
  - `expansion_dispatch_regression`：退出码 `0`、0 脚本报错。
- **生产仓库同步校验（`c:\Users\admin\IronTide\iron_tide`）**：
  - 全部 18 个改动脚本已精准同步并保留生产仓独有逻辑（`battle.gd` `production_exit_stage == "ramp"` / `_war_factories` / `s07_wing_power`、`unit.gd` `known_world` / `has_slope_pose()`、`auto_w.gd` `think_divisor()` / `firing_window()` / `_resolve_unit_w()`）。
  - 隔离 `APPDATA` 无头解析校验确认：本批同步的 18 个生产脚本 **0 Parse Error**（当前生产仓全项目加载仅存在并行会话开发中的 `scripts/units/sparkcore_art.gd:170` 临时编译错误，未触碰；待并行会话收尾后复验整场景加载）。

---

## 三、3 场 30s 开启 Auto W 满编串行压测实测

> 所有 3 场严格串行运行，均验证 `autoW_off=False`、`errs=0`。宿主机 `otherCPU` 标注格式为 `measurement_only / all_phases (peak)`。

| 场次 | FPS | Mean (ms) | P50 (ms) | P95 (ms) | P99 (ms) | Max (ms) | 超预算慢帧 | 物理步 | 模拟推进 | 宿主 `otherCPU` |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | --- |
| `O158-rel-1.5x`（极静窗参考） | 41.96 | 23.83 | 16.60 | 54.24 | 81.05 | 141.4 | 413 (32.8%) | 450 | 90.11s | 7.3% / 7.7% (pk 20.6%) |
| `O164-rel-1.5x`（前基线·偏忙窗） | 29.49 | 33.91 | 35.84 | 68.47 | 99.36 | 194.8 | 451 (51.0%) | 446 | 89.38s | 17.3% / 18.0% (pk 56.9%) |
| **`O170-rel-1.5x`（本批·偏忙窗）** | **30.90** | **32.36** | **29.48** | **62.23** | **82.13** | **140.2** | **457 (49.3%)** | **449** | **89.93s** | **15.1% / 16.0% (pk 30.9%)** |
| `O158-rel-1.0x`（极静窗参考） | 49.79 | 20.08 | 12.62 | 48.47 | 75.87 | 108.6 | 595 (39.8%) | 449 | 60.08s | 6.9% / 7.6% (pk 20.5%) |
| `O164-rel-1.0x`（前基线·偏忙窗） | 40.47 | 24.71 | 17.19 | 54.06 | 77.13 | 152.0 | 621 (51.1%) | 448 | 59.84s | 16.7% / 17.7% (pk 31.9%) |
| **`O170-rel-1.0x`（本批·偏忙窗）** | **39.41** | **25.37** | **17.87** | **53.53** | **71.27** | **120.6** | **622 (52.6%)** | **449** | **60.01s** | **15.1% / 16.4% (pk 30.0%)** |
| `O158-native-1.5x`（历史） | 12.04 | 83.08 | 81.08 | 122.65 | 177.45 | 201.6 | 355 (98.1%) | 355 | 70.92s | 6.3% / 6.6% (pk 21.8%) |
| `O164-native-1.5x`（前基线） | 13.55 | 73.79 | 72.44 | 112.37 | 148.51 | 180.5 | 385 (94.4%) | 383 | 76.60s | 18.4% / 18.8% (pk 33.1%) |
| **`O170-native-1.5x`（本批）** | **13.94** | **71.76** | **71.37** | **109.68** | **141.44** | **162.9** | **398 (95.0%)** | **398** | **79.66s** | **13.9% / 16.9% (pk 29.8%)** |

- **原生 1.5× 游戏总自耗 `gp_self`**：`50.193 → 49.127 ms/f`（**−2.12%**），`53.469 → 51.719 ms/step`（**−3.27% / −1.750 ms/step**）；物理步从 `383 → 398`（+15 步），模拟推进从 `76.60s → 79.66s`（+3.06s）。
- **未改参考函数时钟校对（O164 → O170）**：`fog_of_war.gd::rebuild` −3.3%、`rasterize` +3.0%、`unit.gd::_sync_special_flags` −2.1%、`ai_unit_dispatch.gd::_begin` −2.4%、`building.gd::_process` −4.2%，两场处于高度一致的单核频率基准（偏忙窗 `otherCPU 13.9%–18.4%`）。

---

## 四、O165–O170 原生采样逐项实机落袋对账（O164 → O170）

| 项目 | 函数 | 调用/帧（c/f） | 自耗/步（ms/step） | 含子/步（ms/step） | 实机结论 |
| --- | --- | ---: | ---: | ---: | --- |
| **O165** | `battle.gd::_update_depth_order` | `1.0 → 1.0` | `0.619 → 0.567` (**−8.5%**) | `0.752 → 0.691` (**−8.1%**) | 静止地面快路 + 零冗余写 `z_index` 稳定落袋 |
| **O166** | `progression_expansion_2.gd::tick` | `27.3 → 28.3` | `0.044 → 0.051` (+17.7%) | `0.678 → 0.411` (**−39.4%**) | 掩码扫描微增自耗，子调用骤降净省 `0.267 ms/step` |
| **O166** | `progression_expansion.gd::tick` | `160.5 → 159.8` | `0.277 → 0.268` (−3.4%) | `1.714 → 1.392` (**−18.8%**) | 整链净省 `0.322 ms/step` |
| **O166** | `unit_expansion_idle.gd::try_tick_with_state` | `151.2 → 149.9` | `0.272 → 0.265` (−2.3%) | `0.354 → 0.325` (**−8.4%**) | `meta_progress.gd::talent_options` **`16.1 → 0.0/f`（−99.9%）** |
| **O167** | `unit.gd::_traffic_collision_exceptions` | `62.6 → 10.7` (**−82.9%**) | `0.447 → 0.111` (**−75.2%**) | `0.590 → 0.212` (**−64.0%**) | 83% 移动单位直接走零碰撞快路 |
| **O167** | `unit.gd::_slide_across_bridge_layers` | `62.6 → 63.5` | `0.645 → 0.872` (+35.3%) | `1.279 → 1.102` (**−13.8%**) | 内联 `test_move` 计入自耗，含子总计净省 **`0.177 ms/step`** |
| **O168** | `battle.gd::actor_visible_to` | `396.4 → 132.4` (**−66.6%**) | `0.043 → 0.021` (**−51.7%**) | `1.286 → 0.492` (**−61.8%**) | 仅余 `132.4/f` 尾矿可下批清零 |
| **O168** | `battle.gd::actor_visible_to_slot` | `477.3 → 491.3` | `1.172 → 1.129` (−3.7%) | `1.445 → 1.327` (**−8.2%**) | `pre_cells` 预取使总调用略增仍净降含子 |
| **O169** | `ra2_art.gd::facing_index` | `107.2 → 110.0` | `0.216 → 0.214` (−0.7%) | `0.238 → 0.214` (**−10.2%**) | 消除 `_facing_axes()` 子调用与 `sqrt` |
| **O169** | `allied_abilities.gd::frozen` | `525.1 → 264.2` (**−49.7%**) | `0.104 → 0.043` (**−58.6%**) | `0.196 → 0.068` (**−65.3%**) | 8 处门控生效，尚余 `264.2/f` 可下批清零 |
| **O169** | `unit.gd::is_air_target` | `484.1 → 440.5` | `0.272 → 0.184` (**−32.3%**) | `0.276 → 0.187` (**−32.1%**) | `_sk_len` 替代 `special.size()` 立竿见影 |
| **O170** | `battle.gd::_draw_hp_overlay` | `1.0 → 1.0` | `1.188 → 1.078` (**−9.2%**) | `3.330 → 3.111` (**−6.6%**) | 整函数净省 `0.219 ms/step` |
| **O170** | `unit_status.gd::draw_world` | `38.2 → 25.7` (**−32.7%**) | `0.058 → 0.049` (**−15.7%**) | `0.820 → 0.768` (**−6.3%**) | `draw_hp_bar` 同步由 `38.2 → 28.7/f`（−24.9%） |

---

## 五、未验证与后续范围
- 本轮两场 Release 无头压测处于宿主机偏忙窗（`otherCPU 15.1%–16.4%`），干净低载窗复测与有头全画质 **1× 60 FPS（P95 ≤ 16.67 ms）/ 1.5× 30 FPS（P95 ≤ 33.33 ms）** 正式验收待后续持续削峰后执行。
- 生产仓待并行会话 `sparkcore_art.gd` 完结后复跑一次生产 `battle.tscn` 整场景加载确认 `ERR_COUNT=0`。
- 下一批（第三十一批 `O171–O176`）接续计划见 [SESSION_2026-12-01_AUTO_W_PERF_HANDOFF_O170.md](SESSION_2026-12-01_AUTO_W_PERF_HANDOFF_O170.md)。
