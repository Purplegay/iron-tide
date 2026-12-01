# 开启 Auto W 主干优化第三批（O28–O33，6 合入 / 1 判退）

## 1. 背景与口径
- **执行日期**：2026-11-30
- **验证口径**：按用户要求在**开启 Auto W（`--include-auto-w`，全组核验 `auto_w_disabled=false`）**口径下推进；隔离关闭普通自动存档与远征定时检查点；严格分列调用量、同进程 ABBA 局部净耗时、原生采样自耗、Release 无头整帧（FPS/P95/物理步/模拟推进）及宿主背景 CPU（`otherCPU`）。
- **冻结隔离目录**：`c:\Users\admin\IronTide\.validation\opt-20261130-1310\`（基准档 `end.itsave`：345 单位 / 300 建筑 / 5 AI）。
- **结论**：本批共验证 7 项独立候选，**6 项（O28、O29、O30、O31、O32、O33）经同输入实战 ABBA 0 差异且局部净耗时确证下降后直接合入生产**；**1 项（原 O31 候选 `unit_expansion_idle.gd::try_tick_with_state`，仅 −2.5%）按从严口径判退并还原隔离**。

---

## 2. 逐项改动、同输入对拍与合入明细

| 编号 | 生产入口 | 核心改动 | 实战 ABBA 对拍（湖岛满编 `end.itsave`） | 状态 |
| :--- | :--- | :--- | :--- | :--- |
| **O28** | `scripts/world/path_service.gd::native_flags` | `const _NATIVE_MAPS` + `const _NATIVE_CELL := 55.0`；`floori` 去 `Vector2i` 分配；缓存 `_native_query_side`/`_native_query_mask`；`bridge_flags.is_empty()` 短路 | `10,410` 次，**0 差异**，`13.710 → 7.703 ms`（**−43.8%**） | **已合入** |
| **O29** | `scripts/buildings/wall_art.gd::is_wall`、`scripts/buildings/building.gd`、`scripts/units/ai_wall_clearance.gd`、`scripts/world/skirmish_operations.gd`、`scripts/world/skirmish_tactics.gd` | `WallArt.is_wall` 去默认 `[]` 分配；`Building` 缓存 `is_wall_type` 与 `_is_mission_plant_id`，用于 `ignores_warhead`、`is_protected_mission_plant`、`_valid_weapon_target`、AI 围墙清理与遭遇战目标扫描 | `9,000` 次，**0 差异**，`27.562 → 11.503 ms`（**−58.3%**） | **已合入** |
| **O30** | `scripts/world/fog_of_war.gd::is_visible_at` / `is_explored_at` | 内联 `_index(p)` 边界与索引计算，去跨方法调用与重复字典查找 | `10,410` 次，**0 差异**，`11.554 → 9.574 ms`（**−17.1%**）；官方 `fog_rules_regression` **582/582 全过（`failed=0`）** | **已合入** |
| *(判退)* | `scripts/units/unit_expansion_idle.gd::try_tick_with_state` | 去 `state.keys()` 数组分配与 `passive.is_empty()` 短路 | `10,350` 次，0 差异，`32.709 → 31.903 ms`（仅 **−2.5%**） | **判退还原** |
| **O31** | `scripts/buildings/building.gd`（`_process` / `_refresh_power_warning` / `_set_anim_state`） | 受损血条已迁至 `Battle._draw_hp_overlay`，`_process` 保留 `_hp_flash`/`_hp_ghost` 数值推进但改为仅在离散损伤档位 `_last_proc_dmg_tier` 变化时 `queue_redraw()`（消除受损建筑每帧无效本体重绘）；`_set_anim_state` 仅在状态切换时 `queue_redraw()`；`_refresh_power_warning` 顶部 `not powered and not _power_warning_visible` 短路；补齐 `s_has` 对 `sw_discharge_age` 与 `TemporalVisual` 门控 | `18,000` 次，**0 差异**（`tier_diffs=0`）；受损阶跃重绘 `2,700 → 1,127`；电力告警 ABBA `13.781 → 9.726 ms`（**−29.4%**，复测 `16.480 → 15.265 ms` **−7.4%**） | **已合入** |
| **O32** | `scripts/units/allied_abilities.gd::tick_actor`、`scripts/units/temporal_visual.gd`、`scripts/units/ra3_cloak_visual.gd`、`scripts/units/ra3_mirage.gd`、`scripts/units/unit.gd`、`scripts/save/battle_snapshot.gd` | `TemporalVisual` 与 `Ra3Mirage.CloakVisual` 维护 `_active_ids` 活跃集合免无效应实体 `has_meta`；`Ra3Mirage` 维护 `_source_ids` 进出树活跃源免每帧 345 次 `get_tree().has_group`；`Unit` 缓存 `_is_allied_special_uid`；`tick_actor` 增 `live_checked` 参数避免外层已验活体重复校验 | `18,660` 次（622 活体 × 30 轮），**0 差异**，`49.183 → 28.279 ms`（**−42.5%**） | **已合入** |
| **O33** | `scripts/units/unit.gd`（`is_infantry` / `_notification`）、`scripts/units/allied_abilities.gd::infantry`、`scripts/units/local_traffic.gd::tick_congestion`、`scripts/world/battle_neighborhood.gd`（`relocate` / `_relocate_traffic_at`） | `Unit` 缓存 `is_infantry` 与 `_nb_traffic_cx`/`_nb_traffic_cy`（64px 交通格坐标，恰好整除 256px 邻域格）；`Unit._notification` 将高频 `NOTIFICATION_LOCAL_TRANSFORM_CHANGED` 置首并用 `elif`，未跨 64px 格直接跳过 `simulation.relocate`；`BattleNeighborhood.relocate` 单次读 `global_position` + `floori` 去 `Vector2` 分配；`LocalTraffic.tick_congestion` 前置步兵与静止无态短路 | O33A 拥堵 `10,350` 次 **0 差异**（`32.727 → 20.582 ms` **−37.1%**）；O33B 64px 格门控 `20,700` 次 **0 差异**含跨格实测（`36.791 → 7.095 ms` **−80.7%**） | **已合入** |

---

## 3. 开启 Auto W 同源 30s 重采样对账（0 脚本报错，`auto_w_disabled=false`）

### 3.1 原生函数采样（`auto-w-after-o27-native-1.5x` → `auto-w-after-o33-native-1.5x`）
> **宿主机背景说明**：本轮原生与 Release 压测期间，宿主机存在外部常驻 Godot 进程导致 `otherCPU` 处于 **`44.7%–49.6%`** 高位（未改动的对照函数 `AutoW.tick` 自耗被动拉长 `+22.4%`）。因此**绝对 ms/f 与整帧 FPS 不跨轮硬比**，工作量与目标函数净减量以不受宿主争用影响的**每帧调用量**与**目标函数含子下降**核验：

| 函数 | 每帧调用（O27 → O33） | 变化 | 原生自耗 ms/f | 原生含子 ms/f（O27 → O33） |
| :--- | :--- | :--- | :--- | :--- |
| `world/simulation_world.gd::relocate` | `112.5 → 17.6` | **−84.4%** | `0.023 → 0.006` (**−72.2%**) | `0.561 → 0.269` (**−51.9%**) |
| `world/battle_neighborhood.gd::relocate` | `112.8 → 17.9` | **−84.1%** | `0.101 → 0.029` (**−71.5%**) | `0.421 → 0.238` (**−43.4%**) |
| `world/battle_neighborhood.gd::_relocate_traffic` | `112.8 → 0.0` | **−100.0%** | `0.054 → 0.000` (**−100.0%**) | `0.169 → 0.000` (**−100.0%**) |
| `units/unit.gd::Unit._notification` | `703.8 → 718.1` | +2.0% | `0.258 → 0.301` | `1.034 → 0.776` (**−25.0%**) |
| `world/fog_of_war.gd::FogOfWar._index` | `831.9 → 94.8` | **−88.6%** | `0.231 → 0.023` (**−90.3%**) | `0.231 → 0.023` (**−90.3%**) |
| `world/fog_of_war.gd::FogOfWar.is_visible_at` | `643.7 → 691.1` | +7.4% | `0.216 → 0.511` | `0.676 → 0.644` (**−4.7%**) |
| `buildings/building.gd::Building._refresh_power_warning` | `299.9 → 103.5` | **−65.5%** | `0.101 → 0.051` (**−50.2%**) | `0.352 → 0.343` (**−2.3%**) |
| `buildings/building.gd::Building._draw` | `57.1 → 50.4` | **−11.6%** | `0.192 → 0.213` | `5.331 → 5.377` |
| `buildings/wall_art.gd::WallArt.is_wall` | `571.5 → 260.5` | **−54.4%** | `0.157 → 0.087` (**−44.4%**) | `0.533 → 0.220` (**−58.8%**) |
| `buildings/building.gd::Building.ignores_warhead` | `17.7 → 17.8` | +0.6% | `0.003 → 0.002` (**−30.5%**) | `0.022 → 0.002` (**−91.4%**) |
| `buildings/building.gd::Building.is_protected_mission_plant` | `22.3 → 21.8` | −2.3% | `0.011 → 0.005` (**−58.1%**) | `0.011 → 0.005` (**−58.1%**) |
| `units/ai_wall_clearance.gd::wall` | `109.8 → 130.5` | +18.8% | `0.031 → 0.040` | `0.070 → 0.040` (**−42.2%**) |
| `units/allied_abilities.gd::AlliedAbilities.infantry` | `390.6 → 358.4` | **−8.2%** | `0.107 → 0.085` (**−20.5%**) | `0.230 → 0.085` (**−63.0%**) |
| `units/allied_abilities.gd::AlliedAbilities.tick_actor` | `632.6 → 634.5` | +0.3% | `1.049 → 1.398` | `1.815 → 1.733` (**−4.5%**) |
| `units/local_traffic.gd::tick_congestion` | `314.1 → 314.4` | +0.1% | `0.491 → 0.489` | `1.513 → 1.315` (**−13.1%**) |
| `world/path_service.gd::PathService.native_flags` | `612.8 → 599.3` | −2.2% | `0.392 → 0.330` (**−15.8%**) | `0.441 → 0.391` (**−11.2%**) |
| *(未改动参考)* `units/auto_w.gd::AutoW.tick` | `38.0 → 39.9` | +5.1% | `0.066 → 0.081` (+22.4%) | `0.835 → 0.913` (+9.3%) |

### 3.2 Release 无头摸底（`--include-auto-w --release-template --frame-only --host-cpu`，0 报错）
- **1.5× 档**（`auto-w-after-o33-release-1.5x`）：`11.90 FPS`，P95 `120.11 ms`，慢帧 `352/358`（`98.3%`，预算 33.33 ms），物理步 `352`，模拟推进 `70.37 s`（`2.338×`），`auto_w_disabled=false`，宿主 `otherCPU=44.7%`。
- **1× 档**（`auto-w-after-o33-release-1x`）：`12.37 FPS`，P95 `127.83 ms`，慢帧 `367/371`（`98.9%`，预算 16.67 ms），物理步 `358`，模拟推进 `47.85 s`（`1.595×`），`auto_w_disabled=false`，宿主 `otherCPU=49.6%`。
- **未验证范围**：尚未在干净宿主机下执行全画质有头 1× / 1.5× 正式验收（尤复速度 3 全画质 1× 60 FPS / 1.5× 30 FPS 目标仍远未达标）。

---

## 4. 下一批（O34+）高价值热点线索
1. **`Battle.actor_alive`（`7,098.8/f`，自耗 `4.184 ms/f`）与 `AlliedAbilities.alive`（`1,928.9/f`，自耗 `1.055 ms/f`）**：按调用来源拆分（`skirmish_operations` / `skirmish_tactics` / `house_ai` / `unit` 交战与扫描）做外层重复活体检查减量。
2. **`AlliedAbilities.tick_actor`（仍 `634.5/f`，含子 `1.733 ms/f`）**：核查湖岛 300 栋建筑 `special` 非空原因，结合事件驱动标记将无状态实体彻底免进 `tick_actor`。
3. **`FogOfWar.rebuild`（含子 `13.974 ms/f`）**：隔离树尚未同步生产 S5 的迷雾优化，且需继续压低 `SightBatch.rasterize`（`1.189 ms/f`）、`_apply_live_masks`（`0.869 ms/f`）、`_hold_vacated_scouts`（`1.870 ms/f`）、`_expire_held_sight`（`1.603 ms/f`）。
4. **`Unit._physics_process`（自耗 `4.708 / 含子 65.250 ms/f`）与 `Unit._fire_shot`（自耗 `2.690 / 含子 4.478 ms/f`）与 `Unit._slide_across_bridge_layers`（含子 `2.248 ms/f`）**。
