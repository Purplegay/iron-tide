# 开启 Auto W 主干优化第十九批（O99–O104-clean，7 项合入 / 2 项判退）

> 日期：2026-12-01  
> 基准与隔离环境：`c:\Users\admin\IronTide\.validation\opt-20261130-1310\`（对比基线 `O98`，统一开启 Auto W `--include-auto-w`，核验 `auto_w_disabled=false`；测试进程关闭普通对局自动存档与远征定时检查点）  
> 测试档：6 房湖岛满编基准档（343 活单位 / 300 活建筑 / 5 AI，尤复速度 4 基准节奏）  
> 生产仓库同步状态：已精准无损同步至 `c:\Users\admin\IronTide\iron_tide\`（完整保留生产版 `DISK` / `EXP1_UNITS` / `unit_status` 等独有逻辑，未触碰 `scripts/warzone/` / `scripts/chronicles_tps/` / `assets/ra2/`，带 Autoload 加载 `scenes/battle.tscn` `EXIT=0`）

---

## 1. 本批合入与判退清单

### 1.1 已合入（7 项，全部 0 差异且 `Unit._sync_special_flags` 调用净降 −3.5%）

1. **O99：`AiWallClearance.update_ai` 静止/冷却前置早退 + `Unit._refresh_target` / `_process_combat` 只读 `_SF_TARGET` 位掩码守卫**
   - 改动文件：`scripts/units/unit.gd`、`scripts/units/ai_wall_clearance.gd`
   - 机制：在 `Unit._SPECIAL_KEY_FLAGS` 新增 `_SF_TARGET := 1 << 14`（覆盖 `campaign_area_guard`、`AiEngagement.RESUME`、`AiCounterfire.RESUME`、`AiWallClearance.STATE`、`action`、`expansion_temporary`、`commando_resume`、`peregrine`、`finished_attack_route`、`retaliation_target`、`phase_target`），`_process_combat`（246/f）与 `_refresh_target`（109/f）顶部改用只读位掩码校验（0 新增 `_sync_special_flags` 调用）；`AiWallClearance.update_ai` 对无 `STATE` 单位内联非墙检查跳过 `wall()` 调用、前置 `not unit.has_move_order` 直接早退（拦截 68% 静止 AI 单位免调 `_battle_world()` / 13 项条件 / `restore()` / 空字典 `{}`），并对非 `attack_ordered` 移动单位将 1 秒 `probe` 冷却校验提前至 `_weapon_target_valid(target)` 之前（命中冷却零副作用直接返回 `false`）；`allowed()` 同步去空字典分配。
   - 满编同进程 ABBA（317 个 AI 单位，12,680 次调用）：`53,011 → 34,706 µs`（**−34.5%**，`diffs = 0`，`sf_diffs = 0`）。

2. **O100：`ProgressionExpansion.tick` 外层门控 + `UnitExpansionIdle` / `ExpansionVisual` 零分配充要惰性键快路**
   - 改动文件：`scripts/units/unit.gd`、`scripts/units/progression_expansion.gd`、`scripts/units/unit_expansion_idle.gd`、`scripts/units/expansion_visual.gd`
   - 机制：新增 `_SF_PROG_TICK := 1 << 15`（覆盖 `hero_wreck`、`progression_v2`、`expansion_temporary`、`progression_v1`）与 `Unit._is_gen1_unit` 静态缓存（在 `unit_id` setter 同步）；`Unit._physics_process` 对非 `ally`、非 Gen1、无 `passive` 且无 `_SF_PROG_TICK` 的 51.2% 单位直接跳过 `ProgressionExpansion.tick` 调用；`UnitExpansionIdle.try_tick_with_state` 与 `ExpansionVisual.entries`/`has_visual_state` 针对满编 96%+ 命中的 8 键全集 / 2 键 / 4 键惰性组合内联常量数组 `has_all` 充要判定，消灭高频 `state.keys()` 数组分配。
   - 满编同进程 ABBA（342 活单位）：外层门控跳过 `51.2%`（174 单位独立 **−73.5%**）、内联惰性键快路独立 **−29.7%**、全图 342 单位整体净耗时 `37,150 → 35,189 µs`（**−5.3%**，`diffs = 0`，`inert_diffs = 0`）。

3. **O101：`Unit.is_air_target` 只读 `_SF_AIR_LIFT` + `Unit.decorate_tick` 免 `sqrt`/缓存 `_idle_walk_phase` + `InfantryIdle.tick` 守卫**
   - 改动文件：`scripts/units/unit.gd`、`scripts/units/infantry_idle.gd`
   - 机制：新增 `_SF_AIR_LIFT := 1 << 16`（覆盖 `para_height`、`MagnetPull.KEY`）与 `_SF_INF_IDLE := 1 << 17`（覆盖 `pounce`、`action`、`chrono_left`、`temporal_by`）；`Unit.is_air_target()` 用只读 `_SF_AIR_LIFT` 跳过 99.9% 的双键字典查表；`Unit._moving()` 改 `velocity.length_squared() > 64.0`；`Unit._seed` setter 缓存 `_idle_walk_phase`，`Unit.decorate_tick()` 与 `_physics_process` 改用 `length_squared() > 16.0` 免静止单位 `sqrt`、仅非零时递减 `_recoil`/`_return_timer` 并短路满血 `hp_ghost` 除法；`InfantryIdle.tick()` 标量前置并接入 `_SF_AIR_LIFT` / `_SF_INF_IDLE` 跳过空目标与 4 键字典查表。
   - 满编同进程 ABBA（342 活单位 / 170 步兵）：`is_air_target` **−32.1%**、`decorate_tick` **−48.4%**、`InfantryIdle.tick` **−15.8%**，三项均 `diffs = 0`。

4. **O103a：`CombatMediaWarmup.scan` 增量名册版本号门控与内联去重**
   - 改动文件：`scripts/world/battle.gd`、`scripts/world/combat_media_warmup.gd`
   - 机制：`Battle` 新增单调计数器 `_roster_serial`（于 `buildings.append`/`units.append` 递增）；`CombatMediaWarmup.scan()` 仅当 `_roster_serial` 或 `units.size()`/`buildings.size()` 变化时扫描，且扫描内联 `not types.has(id)`，彻底消灭每 0.25s 对全图 643 实体的空转轮询。
   - 满编同进程 ABBA：`16,147 → 52 µs`（**−99.7% / 310×**，`diffs = 0`）。

5. **O103b：`Building.unloading_miner` 切 `Battle._harvesters_for_side(side)` 阵营矿车桶**
   - 改动文件：`scripts/world/battle.gd`、`scripts/buildings/building.gd`
   - 机制：复用 `Battle._ensure_unit_members()` 与 `spawn_unit` 增量分支同步维护 `_harvester_members` 阵营矿车桶（每阵营仅 3–8 辆），`Building.unloading_miner()` 改读 `battle._harvesters_for_side(side)` 并用 `distance_squared_to`，消灭每帧 18 次 `get_tree().get_nodes_in_group("ore_harvesters")` C++ 数组分配与跨阵营扫描。
   - 满编同进程 ABBA（18 栋矿场）：`9,927 → 4,348 µs`（**−56.2%**，`diffs = 0`）。

6. **O103c：`Unit.buff_entries` 去重复 `_sync_special_flags()` + `UnitStatus` 轻量守卫**
   - 改动文件：`scripts/units/unit.gd`、`scripts/ui/unit_status.gd`
   - 机制：`Unit.buff_entries()` 改用 `_special_flags if _special_keys_snap.size() == s.size() else _sync_special_flags()` 消除重复 `_sync_special_flags()` 调用；`UnitStatus.append_native` 改用 `unit._has_active_skills`、`draw_world` 用只读 `_SF_ALLIED_TICK` 守卫 `chrono_left`。
   - 满编同进程 ABBA（318 存活在场单位）：`32,958 → 26,547 µs`（**−19.5%**，`diffs = 0`）。

7. **O104：`Battle.ai_living_count` 脏标记持久化替代每帧全图重扫**
   - 改动文件：`scripts/world/battle.gd`、`scripts/units/unit.gd`、`scripts/buildings/building.gd`
   - 机制：审计全仓全部单位/建筑存活与 `production` 变更入口，补齐 `Unit._die`/`Unit.side` setter 与 `Building._die`/`Building.side` setter 触发 `invalidate_ai_population()`，将 `Battle.ai_living_count` 的每帧强制重扫替换为 `_population_dirty` 脏标记 + `units.size()/buildings.size()` 双计数安全网，`spawn_unit` 与 `adjust_ai_queued` 在未脏时直接 O(1) 增量维护。
   - 满编 60 物理步实时对拍（每步校验 6 阵营活体与队列数对比全图暴力重算）：`37,860 → 959 µs`（**−97.5% / 39.5×**，`diffs = 0`）。

### 1.2 已判退（2 项，均未合入 / 已双向完整还原）

- **O102a**：`FogOfWar._apply_live_masks` 复用 `Image.set_data` 替代 `Image.create_from_data`（ABBA `15,425 → 15,439 µs` `+0.1%`，耗时主要在 `blit_rect_mask` 与 `get_data()`，无净收益判退）。
- **O102b**：`FogOfWar.SightBatch.rasterize` 静止单位 16 格空间分块合并遮罩（虽在 17 周期短窗 ABBA 得 −21.1%，但在 30 秒 5 AI 真实激烈交战原生采样中因单单位移动牵连整块重建导致 `SightBatch.rasterize` 含子反升 `+17.7%`、`raster_disc` `+27.5%`，严格按真实对局工作量口径判退并已从隔离与生产双向完整还原）。

---

## 2. 回归验证结果

- 隔离工程 `test-proj/`（`IRON_TIDE_REPORT_DIR` 隔离输出）**8 套核心官方无头回归全绿**：
  - `tests/fog_rules_regression.tscn`：`EXIT=0`
  - `tests/fog_expiry_equivalence_regression.tscn`：`EXIT=0`
  - `tests/fog_hold_equivalence_regression.tscn`：`EXIT=0`
  - `tests/allied_abilities_regression.tscn`：`SELECTION checks=240 failed=0`，`EXIT=0`
  - `tests/passing_traffic_regression.tscn`：`EXIT=0`
  - `tests/ai_wall_clearance_regression.tscn`：`AI WALL checks=104 failed=0`，`EXIT=0`
  - `tests/wall_fire_regression.tscn`：`SELECTION checks=68 failed=0`，`EXIT=0`
  - `tests/wall_regression.tscn`：`SELECTION checks=1424 failed=0`，`EXIT=0`
- 生产仓库带 Autoload 无头加载 `res://scenes/battle.tscn`：`PROD_LOAD_EXIT=0`（0 解析错误、0 编译错误）。
- 三场 30s `O104-clean` 满编重采样均 **0 脚本错误、0 运行报错、`auto_w_disabled=false`**。

---

## 3. 30 秒开启 Auto W 满编重采样对账（O98 → O104-clean）

### 3.1 原生函数采样（`1.5×`，`--native-profile --include-auto-w --host-cpu`）

> 宿主负载注记：`O104-clean` 原生采样期间宿主机外部负载 `otherCPU = 33.7%`（`meas 35.9%`），较 `O98` 的 `28.3%`（`meas 27.7%`）高 **`+5.4pp`（逆风）**。在此逆风下仍录得玩法 GDScript 自耗 `gp_self` **`76.715 → 65.353 ms/f`（−14.8%）**、物理回调 `logic_mean` **`50.81 → 46.63 ms/step`（−8.2%）**、实际物理步 **`263 → 296` 步（+12.5%，模拟 `52.56s → 59.12s`）**。

| 函数 | 调用/f（O98 → O104-clean） | 自耗 ms/f（O98 → O104-clean） | 含子 ms/f（O98 → O104-clean） |
| --- | --- | --- | --- |
| `Battle.ai_living_count` | `19.3 → 17.3` (−10.6%) | `0.617 → 0.145` (**−76.6%**) | `0.684 → 0.164` (**−76.0%**) |
| `CombatMediaWarmup.actor` | `361.9 → 0.0` (**−100.0%**) | `0.240 → 0.000` (**−100.0%**) | `0.284 → 0.004` (**−98.8%**) |
| `CombatMediaWarmup.scan` | `0.6 → 0.6` (−0.3%) | `0.058 → 0.118` (+104.3%) | `0.409 → 0.138` (**−66.2%**) |
| `Building.unloading_miner` | `18.0 → 18.0` (+0.0%) | `0.261 → 0.109` (**−58.4%**) | `0.304 → 0.196` (**−35.3%**) |
| `ProgressionExpansion.tick` | `342.4 → 167.3` (**−51.1%**) | `0.585 → 0.300` (**−48.6%**) | `2.376 → 1.923` (**−19.1%**) |
| `UnitExpansionIdle.try_tick_with_state` | `159.0 → 158.3` (−0.5%) | `0.363 → 0.332` (**−8.4%**) | `0.459 → 0.428` (**−6.9%**) |
| `ExpansionVisual.has_visual_state` | `64.0 → 68.3` (+6.6%) | `0.130 → 0.125` (−3.6%) | `0.230 → 0.194` (**−15.5%**) |
| `AiWallClearance.update_ai` | `109.2 → 108.3` (−0.9%) | `0.249 → 0.172` (**−31.0%**) | `0.792 → 0.549` (**−30.7%**) |
| `AiWallClearance.wall` | `130.6 → 23.7` (**−81.9%**) | `0.032 → 0.009` (**−71.3%**) | `0.032 → 0.009` (**−71.3%**) |
| `Unit._refresh_target` | `109.6 → 109.0` (−0.6%) | `0.665 → 0.639` (−3.9%) | `4.284 → 4.001` (**−6.6%**) |
| `Unit._moving` | `185.6 → 89.2` (**−51.9%**) | `0.042 → 0.020` (**−51.6%**) | `0.042 → 0.020` (**−51.6%**) |
| `Unit.is_air_target` | `538.6 → 441.3` (**−18.1%**) | `0.281 → 0.329` (+17.0%) | `0.392 → 0.332` (**−15.4%**) |
| `Unit.decorate_tick` | `312.9 → 318.1` (+1.7%) | `0.270 → 0.211` (**−21.6%**) | `0.295 → 0.239` (**−18.9%**) |
| `InfantryIdle.tick` | `172.8 → 176.8` (+2.4%) | `0.393 → 0.429` (+9.0%) | `0.713 → 0.609` (**−14.7%**) |
| `Unit.buff_entries` | `25.7 → 25.0` (−2.9%) | `0.056 → 0.054` (−2.8%) | `0.959 → 0.822` (**−14.3%**) |
| `UnitStatus.draw_world` | `34.6 → 37.2` (+7.6%) | `0.058 → 0.066` (+13.5%) | `1.253 → 1.109` (**−11.5%**) |
| `Unit._sync_special_flags`（成本转移核验） | `483.8 → 467.1` (**−3.5%**) | `0.907 → 0.802` (**−11.5%**) | `0.930 → 0.823` (**−11.5%**) |
| `Unit._physics_process` | `342.4 → 345.4` (+0.9%) | `3.851 → 3.821` (−0.8%) | `45.995 → 42.865` (**−6.8%**) |
| `Building._process` | `300.6 → 300.9` (+0.1%) | `1.535 → 1.263` (**−17.7%**) | `10.523 → 8.409` (**−20.1%**) |

### 3.2 Release 无头 Frame-Only 双档记录（`O104-clean`，0 报错，`auto_w_disabled=false`）

> 宿主负载注记：本轮 Release 压测期宿主机仍处于高负载区（`otherCPU 39.0%–40.0%`，与 O98 `42.6%–44.6%` 相近），不与低负载 `20%` 档位（如 O88/O92c）跨负载硬比。

- **1.5× 主压力档**：`14.26 FPS`（`428` 帧）/ 均帧 `70.12 ms` / P50 `68.51 ms` / P95 **`108.64 ms`** / P99 `141.77 ms` / 慢帧(>33.33ms) `403/428`（`94.2%`）/ **`400` 步**（模拟 `79.97s`），`otherCPU = 39.0%`（meas `42.1%`）；较同高负载档 O98（`13.19 FPS` / P95 `122.57 ms` / `375` 步）全面改善。
- **1.0× 档**：**`18.04 FPS`**（`542` 帧）/ 均帧 `55.42 ms` / P50 `57.28 ms` / P95 **`85.06 ms`** / P99 `105.14 ms` / 慢帧(>16.67ms) `510/542`（`94.1%`）/ **`443` 步**（模拟 `59.13s`），`otherCPU = 40.0%`（meas `35.2%`）；较同高负载档 O98（`14.80 FPS` / P95 `98.97 ms` / `426` 步）全面改善。
- 尚未做干净宿主全画质有头双档（1× 60 FPS / 1.5× 30 FPS）正式验收（进入有头验收前须先征求用户同意）。
