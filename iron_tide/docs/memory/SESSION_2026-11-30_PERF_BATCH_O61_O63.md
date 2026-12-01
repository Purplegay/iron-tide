# 性能优化批次记录：第十批（O61–O63，开启 Auto W 口径）

- **日期**：2026-11-30
- **口径**：**开启 Auto W（`--include-auto-w`，核验 `auto_w_disabled=false`）**，隔离湖岛 6 房满编档（343 存活单位 / 300 存活建筑 / 5 AI），关闭测试进程自动存档与远征定时检查点，无头隔离采样与同进程实战 ABBA 对拍；不与关闭 Auto W 历史组混比。
- **基线版本**：第九批 O57–O60 冻结版本（详见 [SESSION_2026-11-30_PERF_BATCH_O57_O60.md](SESSION_2026-11-30_PERF_BATCH_O57_O60.md)）。
- **结论**：5 项通过并合入生产（**O61c、O62a、O62b、O62c、O63**），3 项严格判退并彻底还原（**O61a、O61b、O64**）。三场 30 秒开启 Auto W 重采样全部 `0` 报错；`Ra3Mirage.field_conceals`、`expansion_2_infiltration.hidden`、`tanya_talents.hidden` 全部彻底清零（−100%），`AlliedAbilities.alive` 调用再降 −19.0%（`1,342.0 → 1,086.8/f`），`Battle.actor_alive` 累计自 O33 已降 **−80.7%**。

---

## 1. 改动清单与同进程实战 ABBA 对拍

所有候选均在冻结隔离目录 `c:\Users\admin\IronTide\.validation\opt-20261130-1310\source` 上以真实湖岛 6 房满编档（343 存活单位 / 300 存活建筑）同进程两轮独立 ABBA 对拍，仅将 **0 差异 + 跨轮稳定净降耗** 项合入生产：

| 编号 | 目标与改动摘要 | 涉及生产文件 | ABBA 差异 | 同进程 ABBA 净耗时（轮 1 / 轮 2） | 判定 |
| --- | --- | --- | --- | --- | --- |
| **O61a** | *(判退)* `fog_of_war.gd::_publish_combat_sight` 视野格内普通敌军跳过 `actor_visible_to` | *(已还原隔离，未合入)* | `0` | `−0.1%` / `+0.6%`（无净收益） | **判退还原** |
| **O61b** | *(判退)* `fog_of_war.gd::_unit_vision_radius` 增加单键 `progression_v1` 前置判空 | *(已还原隔离，未合入)* | `0` | `−5.3%` / `+4.7%`（不稳定） | **判退还原** |
| **O61c** | `held_sight_leases.gd` 维护 `min_deadline`，在 `clock < min_deadline` 时跳过 `deadlines.keys()` 分配与遍历，到期时同步重算最小截止时间（生产版完整保留 `expired_out` 参数） | `scripts/world/held_sight_leases.gd` | `0`（30 步到期演进） | `549 → 426 µs` (**−22.4%**) / `540 → 410 µs` (**−24.1%**) | **合入** |
| **O62a** | `allied_abilities.gd::concealed` 为 `expansion_2_infiltration.hidden` / `tanya_talents.hidden` / `Ra3Mirage.field_conceals` / `Ra3Mirage.disguised` 补 O(1) 外层守卫与空/单键 `progression_v1` 快路 | `scripts/units/allied_abilities.gd` | `0`（343 单位 × 2 阵营） | `42,052 → 17,625 µs` (**−58.1%**) / `53,302 → 21,553 µs` (**−59.6%**) | **合入** |
| **O62b** | `ra3_cloak_visual.gd::opacity` 按 `unit.special` 守卫 `expansion_2_infiltration.hidden`、去 `{}` 临时字典分配并前置 `_active_ids.is_empty()` | `scripts/units/ra3_cloak_visual.gd` | `0`（343 单位） | `13,978 → 7,274 µs` (**−48.0%**) / `17,006 → 8,296 µs` (**−51.2%**) | **合入** |
| **O62c** | `soviet_specials.gd` 维护静态 `_squid_grip_ids` 避免每帧无条件 `get_node_or_null("SquidGrip")`；`allied_abilities.gd::draw_status` 顶部对空/单键 `progression_v1`/`brutal_shield` 直接早退 | `scripts/units/soviet_specials.gd`<br>`scripts/units/allied_abilities.gd` | `0`（643 单位/建筑） | `38,194 → 22,509 µs` (**−41.1%**) / `40,523 → 23,420 µs` (**−42.2%**) | **合入** |
| **O63** | `unit.gd::_recompute_bonuses` 增加 `s_size == 0` 与单键 `progression_v1`（`only_v1`）快路，跳过 9–10 次无关 `s.has(...)` 查表 | `scripts/units/unit.gd` | `0`（343 单位攻/防/速） | `29,278 → 25,572 µs` (**−12.7%**) / `33,083 → 25,591 µs` (**−22.6%**) | **合入** |
| **O64** | *(判退)* `core/shp_detail.gd::draw` 用 `get_meta(key, EMPTY_STATE) + is_same` 与动态 `as Dictionary` 强转替代原带类型变量与 `has_meta`（且验证 `get_meta(key, null)` 在 Godot 4 会打印 C++ ERROR） | *(已还原隔离，未合入)* | `0` | `+23.5%` / `+23.2%`（反慢） | **判退还原** |

---

## 2. O60 → O63 原生 1.5× 重采样对账（开启 Auto W，`--native-profile`）

> **环境说明**：O60 采样期宿主机 `otherCPU = 13.0%`，O63 采样期升至 `28.3%`（`+15.3pp` 大逆风）。以下优先观察与背景负载无关的**调用次数/帧**以及在逆风下仍净降的含子耗时。

- **O60 原生 1.5×**：`errs=0`, `frames=262`, `gp_self=72.37 ms/f`, `logic_mean=51.24 ms/step`, `frame_mean=114.72 ms`, `steps=262`, `sim=52.30s`, `auto_w_disabled=false`, `otherCPU=13.0%`
- **O63 原生 1.5×**：`errs=0`, `frames=241`, `gp_self=78.62 ms/f`, `logic_mean=56.42 ms/step`, `frame_mean=124.83 ms`, `steps=241`, `sim=48.24s`, `auto_w_disabled=false`, `otherCPU=28.3%`

| 函数 | 调用/帧（O60 → O63） | 自耗时 ms/f | 含子耗时 ms/f（O60 → O63） |
| --- | --- | --- | --- |
| `units/ra3_mirage.gd::Ra3Mirage.field_conceals` | `26.2 → 0.0` (**−100.0%**) | `0.024 → 0.000` | `0.065 → 0.000` (**−100.0%**) |
| `units/expansion_2_infiltration.gd::hidden` | `92.8 → 0.0` (**−100.0%**) | `0.016 → 0.000` | `0.116 → 0.000` (**−100.0%**) |
| `units/tanya_talents.gd::hidden` | `26.2 → 0.0` (**−100.0%**) | `0.005 → 0.000` | `0.036 → 0.000` (**−100.0%**) |
| `units/ra3_mirage.gd::Ra3Mirage.disguised` | `19.5 → 0.6` (**−96.8%**) | `0.006 → 0.000` | `0.016 → 0.001` (**−93.6%**) |
| `units/expansion_2_infiltration.gd::equipped` | `115.6 → 22.3` (**−80.7%**) | `0.054 → 0.013` | `0.090 → 0.024` (**−73.3%**) |
| `units/ra3_cloak_visual.gd::opacity` | `66.6 → 66.7` (+0.1%) | `0.042 → 0.057` | `0.215 → 0.112` (**−48.0%**) |
| `units/allied_abilities.gd::AlliedAbilities.concealed` | `26.2 → 26.8` (+2.5%) | `0.083 → 0.111` | `0.474 → 0.289` (**−39.0%**) |
| `units/soviet_specials.gd::draw_status` | `101.0 → 75.9` (**−24.8%**) | `0.068 → 0.073` | `0.185 → 0.118` (**−36.1%**) |
| `units/allied_abilities.gd::AlliedAbilities.draw_status` | `101.0 → 101.4` (+0.4%) | `0.067 → 0.087` | `0.390 → 0.279` (**−28.5%**) |
| `units/allied_abilities.gd::AlliedAbilities.alive` | `1,342.0 → 1,086.8` (**−19.0%**) | `0.553 → 0.565` | `0.553 → 0.565` (+2.2% 逆风) |
| `world/battle.gd::Battle.actor_alive` | `1,439.8 → 1,368.6` (**−4.9%**) | `0.632 → 0.725` | `0.632 → 0.725` (+14.7% 逆风) |

---

## 3. Release 无头 Frame-Only 整帧实测（开启 Auto W，30 秒）

> 本轮 Release 采样期间宿主机背景负载 `otherCPU` 回升至 `25.3%–31.0%`（O60 时为 `14.2%–15.8%`），不跨负载档位硬比，如实记录供交接参考：

| 档位 | 版本 | 报错 | FPS | P50 (ms) | P95 (ms) | P99 (ms) | >16.67 ms 慢帧 | >33.33 ms 慢帧 | 物理步 | 模拟推进 | `auto_w_disabled` | 宿主机 `otherCPU` |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| **1.5×** | O56 | 0 | 11.84 | 80.59 | 132.79 | 192.75 | 352/356 (98.9%) | 344/356 (96.6%) | 343 | 68.56s | `false` | 42.2% |
| **1.5×** | O60 | 0 | 16.78 | 60.65 | 88.76 | 114.82 | 487/504 (96.6%) | 442/504 (87.7%) | 434 | 86.66s | `false` | 15.8% |
| **1.5×** | **O63** | **0** | **14.65** | **67.76** | **97.42** | **118.67** | 435/440 (98.9%) | 420/440 (95.5%) | 420 | 83.94s | `false` | 25.3% |
| **1.0×** | O56 | 0 | 15.79 | 62.74 | 98.55 | 119.92 | 464/474 (97.9%) | 427/474 (90.1%) | 421 | 56.18s | `false` | 36.5% |
| **1.0×** | O60 | 0 | 24.90 | 43.90 | 68.60 | 86.76 | 632/748 (84.5%) | 463/748 (61.9%) | 449 | 59.92s | `false` | 14.2% |
| **1.0×** | **O63** | **0** | **15.09** | **65.69** | **91.70** | **119.23** | 450/453 (99.3%) | 432/453 (95.4%) | 429 | 57.29s | `false` | 31.0% |

---

## 4. 关键机制发现与下一批（O64+）攻关方向

1. **已查实的 GDScript VM 避坑点**：
   - `Object.get_meta(key, null)` 在 Godot 4 仍会刷 C++ `ERROR` 日志；且无类型变量 + `(x as Dictionary)` 强转在高频热路径显著慢于静态类型标注 `var d: Dictionary = ...`（O64 实测 +23.2% 判退）。
   - `held_sight_leases.gd::expire`（`self=0.577 ms/f`）的大头在 `source != shadow` 全表比对与 `mask.duplicate()` 全图数组拷贝，而不仅是 `deadlines.keys()`。
2. **下一批（O64+）高杠杆攻关方向**：
   - **架构级降大头**：`FogOfWar`（`11.322 ms/f`：`SightBatch.rasterize`、`_apply_live_masks`、`held_sight_leases` 全表比对/拷贝、`fog_building_memory.observe` 围墙与静态建筑缓存）；
   - **`Unit._physics_process`（`52.006 ms/f`）**：拆解 `LocalTraffic.apply`/`ensure_candidates`（`2.248 ms/f`）、`Unit._slide_across_bridge_layers` & `_traffic_collision_exceptions`（`1.870 ms/f`）、`Unit._process_combat` / `_refresh_target`（`5.117 ms/f`）；
   - **`Building._process`（`13.913 ms/f`）** 与 **`Battle._draw_hp_overlay`（`5.900 ms/f`）**。
