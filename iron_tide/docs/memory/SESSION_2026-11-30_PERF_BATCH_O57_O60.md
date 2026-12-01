# 性能优化批次记录：第九批（O57–O60，开启 Auto W 口径）

- **日期**：2026-11-30
- **口径**：**开启 Auto W（`--include-auto-w`，核验 `auto_w_disabled=false`）**，隔离湖岛 6 房满编档（343–345 单位 / 300 建筑 / 5 AI），关闭测试进程自动存档与远征定时检查点，无头隔离采样与同进程实战 ABBA 对拍；不与关闭 Auto W 历史组混比。
- **基线版本**：第八批 O53–O56 冻结版本（详见 [SESSION_2026-11-30_PERF_BATCH_O53_O56.md](SESSION_2026-11-30_PERF_BATCH_O53_O56.md)）。
- **结论**：4 项通过并合入生产（**O57a+O57c、O58、O59、O60**），1 项判退并彻底还原（**O57b**）。三场 30 秒开启 Auto W 重采样全部 `0` 报错；`selected_talents` 与 `UnitSelectionOutline.eligible` 清零，`Battle.actor_alive` 再降 −23.0%（累计自 O33 降 −79.7%），`progression_expansion.tick` 含子 −24.3%，`tank_hero.tick_world` 含子 −37.4%，`actor_visible_to` 含子 −26.2%，`UnitSelectionOutline.begin/capture` 含子 −32.8% / −21.1%。

---

## 1. 改动清单与同进程实战 ABBA 对拍

所有候选均在冻结隔离目录 `c:\Users\admin\IronTide\.validation\opt-20261130-1310\source` 上以真实湖岛 6 房满编档（343 存活单位 / 300 存活建筑）同进程逐项独立 ABBA 对拍，验证 **0 差异** 且局部净耗时明确下降后合入生产：

| 编号 | 目标与改动摘要 | 涉及生产文件 | ABBA 差异 | 同进程 ABBA 净耗时 | 判定 |
| --- | --- | --- | --- | --- | --- |
| **O57a** | `expansion_rules.gd::talent_rank` 合并直算（内联活体与非临时检查，单次读 `combat_context.unit_talents` 与 `meta_config.unit_talents`，消除对 `BattleRequest.has_unit_talent` / `MetaProgress.selected_talents` 重复查表与 `.keys()` 数组分配）；同步优化 `battle_request.gd::has_unit_talent` 对字典直接 `.has(talent)` | `scripts/units/expansion_rules.gd`<br>`scripts/autoload/battle_request.gd` | `0`（全员 × 8 天赋） | `13,824 → 8,033 µs` (**−41.9%**) | **合入** |
| **O57b** | *(判退)* `unit_expansion_idle.gd::try_tick_with_state` 用 GDScript `for k in state: if not INERT_KEYS.has(k)` 替换 C++ 批处理 `INERT_KEYS.has_all(state.keys())` | *(已还原隔离，未合入生产)* | `0` | `8,965 → 10,339 µs` (**+15.3%** 反慢) | **判退还原** |
| **O57c** | `progression_expansion_2.gd::tick` 对 8 个严格限兵种/状态键的子模块加外层分派；`progression_expansion_2.gd::draw` 单次读取 `special[KEY]` 并按兵种/状态键分派 11 个子绘制；`expansion_2_air.gd`（`tick`/`entries`/`draw`）合并 `observes`/`has_hover`/`airborne` 与参数查表，消除重复 `eligible`/`talent_rank` 调用 | `scripts/units/progression_expansion_2.gd`<br>`scripts/units/expansion_2_air.gd` | `0`（17 符合单位状态与词条） | `20,554 → 13,740 µs` (**−33.2%**) | **合入** |
| **O58** | `tank_hero.gd::tick_world` 首遍仅对含 `academy_hero` 的单位调 `active`/`rank`，在循环外一次性预计算英雄速度基准、射程平方、3 级范围光环及友军阵营集合；第二遍跳过非友军且无旧光环单位；建筑循环复用预计算结果 | `scripts/units/tank_hero.gd` | `0`（12 光环单位完全一致） | `16,085 → 9,619 µs` (**−40.2%**) | **合入** |
| **O59** | 主干「武器选择→目标合法性→可见性」+ HP 覆盖层 O(1) 剪枝：`battle.gd::actor_visible_to` 加 `Ra3Mirage._source_ids.is_empty()` 守卫、单键 `progression_v1`/`brutal_shield` 一次直判、`scout != null` 短路；`unit.gd::_ordinary_weapon_visibility` 加 `Ra3Mirage._source_ids.is_empty()` 与单键 `progression_v1` 快路；`unit.gd::_weapon_for_target` 跳过单键 `progression_v1` 额外查表；`unit.gd::_weapon_domain_valid` 复用 `tu._is_underwater_type`；`battle.gd::_draw_hp_overlay` 建筑守卫补 `brutal_shield` | `scripts/world/battle.gd`<br>`scripts/units/unit.gd` | `0`（643 单位/建筑可见性；343 单位武器/普通可见/水下标记） | `actor_visible_to`: `32,289 → 30,931 µs` (**−4.2%**, 初测 −6.6%)<br>`weapon+ordvis`: `26,697 → 26,060 µs` (**−2.4%**, 初测 −6.0%) | **合入** |
| **O60** | `unit_selection_outline.gd` 将 `_active_outline_ids` 值升级为缓存 `outline` 节点引用（保持 `.has(id)` 兼容），`begin`/`clear`/`end` O(1) 直取免掉 `get_node_or_null("SelectionOutline")`；`outline` 自维护 `layers: Array[Layer]` 替换 `get_child_count()`/`get_child()`/`get_children()`；`begin` 合并重复的 `has_meta` 与 `eligible` 检查，且 `visible`/`transform` 仅变化时写入 | `scripts/ui/unit_selection_outline.gd` | `0`（274 活跃描边实体） | `83,904 → 63,614 µs` (**−24.2%**) | **合入** |

---

## 2. O56 → O60 原生 1.5× 重采样对账（开启 Auto W，`--native-profile`）

> **环境说明**：O56 采样时宿主机 `otherCPU = 31.6%`，O60 采样时回落至 `13.0%`。以下优先看与背景负载无关的**调用次数/帧**与函数占比结构，绝对耗时须结合 `otherCPU` 谨慎解读。

- **O56 原生 1.5×**：`errs=0`, `frames=221`, `gp_self=83.42 ms/f`, `logic_mean=61.06 ms/step`, `frame_mean=136.00 ms`, `steps=221`, `sim=44.12s`, `auto_w_disabled=false`, `otherCPU=31.6%`
- **O60 原生 1.5×**：`errs=0`, `frames=262`, `gp_self=72.37 ms/f`, `logic_mean=51.24 ms/step`, `frame_mean=114.72 ms`, `steps=262`, `sim=52.30s`, `auto_w_disabled=false`, `otherCPU=13.0%`

| 函数 | 调用/帧（O56 → O60） | 自耗时 ms/f | 含子耗时 ms/f（O56 → O60） |
| --- | --- | --- | --- |
| `autoload/meta_progress.gd::selected_talents` | `85.2 → 0.0` (**−100.0%**) | `0.030 → 0.000` | `0.076 → 0.000` (**−100.0%**) |
| `autoload/battle_request.gd::has_unit_talent` | `104.9 → 16.5` (**−84.2%**) | `0.062 → 0.007` | `0.353 → 0.012` (**−96.6%**) |
| `units/expansion_rules.gd::talent_rank` | `106.2 → 63.3` (**−40.4%**) | `0.082 → 0.108` | `0.842 → 0.211` (**−74.9%**) |
| `units/progression_expansion.gd::tick` | `343.3 → 343.1` (−0.1%) | `0.600 → 0.513` | `4.091 → 3.095` (**−24.3%**) |
| `units/progression_expansion_2.gd::tick` | `342.5 → 342.3` (−0.0%) | `0.087 → 0.082` | `1.596 → 1.061` (**−33.5%**) |
| `units/progression_expansion_2.gd::draw` | `18.9 → 16.5` (−12.9%) | `0.015 → 0.024` | `0.846 → 0.303` (**−64.1%**) |
| `units/expansion_2_air.gd::eligible` | `59.3 → 12.8` (**−78.4%**) | `0.035 → 0.007` | `0.608 → 0.061` (**−90.0%**) |
| `units/expansion_2_air.gd::draw` | `18.9 → 10.9` (**−42.2%**) | `0.007 → 0.019` | `0.531 → 0.246` (**−53.6%**) |
| `units/expansion_2_air.gd::entries` | `8.7 → 7.7` (−11.4%) | `0.012 → 0.018` | `0.413 → 0.146` (**−64.6%**) |
| `units/expansion_2_air.gd::tick` | `18.8 → 10.3` (**−45.5%**) | `0.023 → 0.023` | `0.387 → 0.166` (**−57.2%**) |
| `units/tank_hero.gd::tick_world` | `1.0 → 1.0` | `0.326 → 0.402` | `0.917 → 0.574` (**−37.4%**) |
| `units/tank_hero.gd::active` | `432.0 → 56.2` (**−87.0%**) | `0.093 → 0.020` | `0.158 → 0.035` (**−78.0%**) |
| `units/tank_hero.gd::rank` | `235.0 → 38.0` (**−83.8%**) | `0.043 → 0.016` | `0.167 → 0.056` (**−66.4%**) |
| `units/ra3_mirage.gd::Ra3Mirage.field_conceals` | `227.3 → 26.2` (**−88.5%**) | `0.113 → 0.024` | `0.301 → 0.065` (**−78.4%**) |
| `world/battle.gd::Battle.actor_visible_to` | `574.6 → 497.4` (**−13.4%**) | `0.967 → 0.876` | `2.749 → 2.029` (**−26.2%**) |
| `units/unit.gd::Unit._weapon_domain_valid` | `111.1 → 104.8` (−5.7%) | `0.367 → 0.309` | `2.298 → 1.888` (**−17.8%**) |
| `units/unit.gd::Unit._ordinary_weapon_visibility` | `64.2 → 60.9` (−5.1%) | `0.078 → 0.062` | `0.141 → 0.117` (**−17.1%**) |
| `world/battle.gd::Battle._draw_hp_overlay` | `1.0 → 1.0` | `1.478 → 1.366` | `6.598 → 5.376` (**−18.5%**) |
| `ui/unit_selection_outline.gd::eligible` | `97.6 → 0.0` (**−100.0%**) | `0.137 → 0.000` | `0.208 → 0.000` (**−100.0%**) |
| `ui/unit_selection_outline.gd::begin` | `97.6 → 93.4` (−4.3%) | `0.384 → 0.398` | `1.049 → 0.704` (**−32.8%**) |
| `ui/unit_selection_outline.gd::capture` | `165.0 → 159.1` (−3.6%) | `0.638 → 0.603` | `0.912 → 0.720` (**−21.1%**) |
| `world/battle.gd::Battle.actor_alive` | `1,869.7 → 1,439.8` (**−23.0%**) | `0.954 → 0.632` | `0.954 → 0.632` (**−33.8%**) |

---

## 3. Release 无头 Frame-Only 整帧实测（开启 Auto W，30 秒）

> **严禁跨 `otherCPU` 档位硬宣称绝对涨帧**：本轮 Release 采样期间宿主机背景负载显著回落（`14.2%–15.8%` vs O56 的 `36.5%–42.2%`），以下为同源冻结版本实测记录，留作下一批滚动参考：

| 档位 | 版本 | 报错 | FPS | P50 (ms) | P95 (ms) | P99 (ms) | >16.67 ms 慢帧 | >33.33 ms 慢帧 | 物理步 | 模拟推进 | `auto_w_disabled` | 宿主机 `otherCPU` |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| **1.5×** | O51 | 0 | 14.47 | 68.39 | 97.67 | 117.97 | 423/435 (97.2%) | 414/435 (95.2%) | 414 | 82.80s | `false` | 27.6% |
| **1.5×** | O56 | 0 | 11.84 | 80.59 | 132.79 | 192.75 | 352/356 (98.9%) | 344/356 (96.6%) | 343 | 68.56s | `false` | 42.2% |
| **1.5×** | **O60** | **0** | **16.78** | **60.65** | **88.76** | **114.82** | 487/504 (96.6%) | 442/504 (87.7%) | 434 | 86.66s | `false` | 15.8% |
| **1.0×** | O51 | 0 | 14.15 | 67.84 | 103.34 | 146.64 | 423/425 (99.5%) | 411/425 (96.7%) | 409 | 54.55s | `false` | 36.9% |
| **1.0×** | O56 | 0 | 15.79 | 62.74 | 98.55 | 119.92 | 464/474 (97.9%) | 427/474 (90.1%) | 421 | 56.18s | `false` | 36.5% |
| **1.0×** | **O60** | **0** | **24.90** | **43.90** | **68.60** | **86.76** | 632/748 (84.5%) | 463/748 (61.9%) | 449 | 59.92s | `false` | 14.2% |

---

## 4. 下一批（O61+）主要残余热点与方向

按 O60 后原生 1.5× Top 自耗排序，后续优先推进方向：
1. **`FogOfWar` 体系（`rebuild` 含子 `10.017 ms/f`）**：`SightBatch.rasterize` (`0.965`)、`_apply_live_masks` (`0.783`)、`_publish_combat_sight` (`0.676`/`inc=2.190`)、`_expire_held_sight` (`0.576`/`inc=1.402`)、`held_sight_leases.expire` (`0.529`/`inc=0.742`)。
2. **`Unit._physics_process` 剩余热点（`self=4.139, inc=47.455 ms/f`）**：
   - `Unit._recompute_bonuses`（`self=0.682, inc=1.311, 317.5/f`）单键 `progression_v1` 跳过 8 次无关 `s.has(...)`；
   - `Unit._slide_across_bridge_layers`（`self=0.658, inc=1.567, 65.8/f`）与 `_traffic_collision_exceptions`；
   - `Unit._refresh_target`（`self=0.737, inc=4.757, 108.2/f`）与剩余 `Ra3Mirage.field_conceals`（26.2/f 调用点清零）。
3. **`Battle._draw_hp_overlay`（`self=1.366, inc=5.376 ms/f`）**、`Battle._update_depth_order`（`self=0.900, inc=1.152 ms/f`）与 `core/shp_detail.gd::draw`（`self=0.584, inc=1.684 ms/f`）。
4. **`AlliedAbilities.tick_actor`（`self=0.843, inc=1.042, 443.6/f`）** 与 **`AlliedAbilities.alive`（`1,342.0/f`）** 剩余高频调用者。
5. 距离最终整体验收目标（同档全画质有头 **1× 60 FPS / P95 ≤ 16.67 ms**、**1.5× 30 FPS / P95 ≤ 33.33 ms**）仍有明显差距，继续滚动优化。
