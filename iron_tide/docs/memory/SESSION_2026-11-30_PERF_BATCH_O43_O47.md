# 开启 Auto W 主干优化第六批（O43–O47，5 合入 / 0 判退）

- **日期**：2026-11-30
- **验证口径**：严格开启 Auto W（`--include-auto-w`，核验 `auto_w_disabled=false`），隔离湖岛 6 房满编档（345 单位 / 300 建筑 / 5 AI），禁用测试进程自动存档与远征检查点；与历史关闭 Auto W 组严格分列、不混比。
- **隔离源码与生产同步**：`c:\Users\admin\IronTide\.validation\opt-20261130-1310\source` 与生产 `c:\Users\admin\IronTide\iron_tide` 已同步全部 6 个文件。

## 一、本批五项独立优化与同进程实战 ABBA 对拍（`o43_o47_shadow.tscn`，EXIT=0）

| 编号 | 改动内容与实际文件 | 样本规模 | 差异数 | 旧耗时 (ms) | 新耗时 (ms) | 局部净变化 | 结论 |
|---|---|---:|---:|---:|---:|---:|---|
| **O43** | `AlliedAbilities.tick_actor`（B2 方案）：内层快路补 `brutal_shield`、`blackout`/`reveal`/`chrono_left` 归零自动 `erase`（并同步清理 `_frozen_candidates`）；`building.gd` 外层前置排除 `s.size() == 1 and s.has("brutal_shield")`（实测命中 195/300 建筑；单位外层长判断因仅命中 3/345 已实测反慢并剔除） | 25,800 次 | **0** | 25.017 | 20.009 | **−20.0%** | 合入 |
| **O44** | `FogOfWar._unit_vision_radius` 零调用快路：用 `unit._has_anti_air_weapon` 代替 `data.has("anti_air_weapon")`；对无乘客且无特殊武器覆盖的普通防空/常规单位直接读主武器射程，免调 `_active_weapon()` 与 `OpenTopped.command_range(unit)`；隔离侧同步 `NavalContact.SENSOR_CELLS` 与 `SecondExpansion.KEY` 门控 | 17,250 次 | **0** | 63.578 | 39.682 | **−37.6%** | 合入 |
| **O45** | `UnitSelectionOutline` 维护活跃描边集合 `_active_outline_ids`，`unit.gd` 与 `building.gd` 绘制外层仅在选中、存在 RA3 模型、带 `ATTACK_META`/`FRIEND_META` 或在 `_active_outline_ids` 中时才调用 `begin`/`end` | 19,350 次 | **0** | 37.580 | 9.265 | **−75.3%** | 合入 |
| **O46** | `Battle.adjust_ai_queued(owner_side, delta)` 与 `spawn_unit` 增量维护 `_queued_by_house`/`_living_by_house`/`_unit_members`（`building.gd` `enqueue_many`/`enqueue_batch`/`cancel_at`/`_tick_unit_queue` 不再整帧失效全图重扫，卖建筑/死亡仍保留 `invalidate_ai_population()`）；`Battle.aircraft_population` 单位扫描切 `_units_for_side(owner_side)` | 480 轮 | **0** | 118.125 | 9.249 | **−92.2%** | 合入 |
| **O47** | `Unit._physics_process` 调用 `_local_traffic.tick_congestion(self, delta)` 增加外层门控：空军、无拥堵状态的地面步兵、无移动且无拥堵的海军及非 30 帧周期的静止陆军载具直接跳过调用 | 17,250 次 | **0** | 15.631 | 13.022 | **−16.7%** | 合入 |

## 二、同源 30 秒三场重采样对账（O42 → O47，全 0 报错、`auto_w_disabled=false`）

### 2.1 原生 1.5× 函数级实测（`auto-w-after-o42-native-1.5x` → `auto-w-after-o47-native-1.5x`）
- **运行概况**（注明背景负载差异）：
  - O42：0 报错，199 帧，`gp_self=92.20 ms/f`，`logic_mean=69.50 ms/step`，`steps=199`，`sim=39.73s`，宿主机 `otherCPU=44.1%`
  - O47：0 报错，292 帧，`gp_self=62.74 ms/f`，`logic_mean=46.60 ms/step`，`steps=292`，`sim=58.42s`，宿主机 `otherCPU=22.9%`（本场背景竞争明显回落，未改动对照 `AutoW.tick` 自耗亦被动缩小 −36.7%，故绝对耗时受宿主回落与优化叠加影响，重点以确定性调用量减量及同进程 ABBA 为准）
- **确定性调用量与结构化减量**：
  - `LocalTraffic.tick_congestion`：调用 **`313.7 → 44.1/f`（−85.9%）**，自耗 `0.494 → 0.123 ms/f`（−75.1%），含子 `1.325 → 0.599 ms/f`（−54.8%）
  - `NavalContact.sensor_range`：调用 **`210.9 → 19.3/f`（−90.9%）**，含子 `0.368 → 0.051 ms/f`（−86.1%）
  - `OpenTopped.command_range`：调用 **`72.6 → 37.7/f`（−48.1%）**，含子 `0.731 → 0.369 ms/f`（−49.6%）
  - `Unit._active_weapon`：调用 **`193.8 → 154.7/f`（−20.2%）**，含子 `0.935 → 0.541 ms/f`（−42.1%）
  - `FogOfWar.vision_radius` / `_unit_vision_radius`：含子 `2.484 → 1.208 ms/f`（−51.4%） / `1.827 → 0.779 ms/f`（−57.4%）
  - `AlliedAbilities.tick_actor`：调用 **`634.3 → 443.6/f`（−30.1%）**，自耗 `1.414 → 0.812 ms/f`（−42.6%），含子 `1.757 → 1.005 ms/f`（−42.8%）
  - `Battle.ai_living_count`：调用 `17.0 → 19.0/f`（步数增加），自耗 `0.832 → 0.375 ms/f`（−54.9%），含子 `1.091 → 0.490 ms/f`（−55.1%）
  - `Battle.aircraft_population`：自耗 `0.449 → 0.090 ms/f`（−79.9%），含子 `0.475 → 0.121 ms/f`（−74.6%）
  - `UnitSelectionOutline.begin` / `end`：调用 `98.4 → 92.1/f`（−6.4%，本场景中持续触发 `_draw` 的大多为带描边的活跃交战/选中单位）

### 2.2 Release 无头双档摸底（30s，`--frame-only --include-auto-w --host-cpu`，0 报错）
- **1.5× 主压力档**：`13.34 FPS`（O42 `12.63 FPS`），P50 `75.77 ms`，P95 `106.96 ms`（O42 `117.76 ms`），>33.33ms 慢帧 `378/401`（94.3%），实际物理步 `378`，模拟推进 `75.62s`，`auto_w_disabled=false`，宿主机 `otherCPU=38.9%`（高于 O42 的 `34.6%` 仍实现正向改善）
- **1.0× 档**：`15.69 FPS`（O42 `14.46 FPS`），P50 `63.04 ms`，P95 `92.25 ms`（O42 `97.91 ms`），>16.67ms 慢帧 `465/471`（98.7%），实际物理步 `430`，模拟推进 `57.34s`，`auto_w_disabled=false`，宿主机 `otherCPU=30.8%`（O42 `36.3%`）
- **未验证范围**：宿主机仍有外部常驻 Godot 进程导致 `otherCPU` 处于 `22.9%–38.9%` 波动；未做干净宿主全画质有头 1× 60 FPS / 1.5× 30 FPS 正式验收。

## 三、O47 后剩余核心自耗热点（下一批 O48+ 攻关方向）
1. `Unit._physics_process`（`self=3.810`, `inc=43.118`, `342.9/f`）与 `Unit._fire_shot`（`self=1.184`, `inc=2.209`, 仅 `2.8/f`）
2. `FogOfWar.rebuild` 体系（`SightBatch.rasterize` `1.126`、`rebuild` `1.067`、`raster_vacated` `0.566`、`_publish_combat_sight` `0.535`、`_hold_vacated_scouts` `0.528`、`_apply_live_masks` `0.499`）
3. `Battle.actor_alive`（`2,823.8/f`, `1.029 ms/f`）、`Battle._draw_hp_overlay`（`self=1.071`, `inc=5.149`）、`AlliedAbilities.tick_actor` 单位侧（`443.6/f`, `1.005 ms/f`）
4. `Unit._refresh_target`（`inc=4.141`, `108.0/f`）、`Unit._slide_across_bridge_layers` / `_traffic_collision_exceptions`（`inc=1.594 + 0.820`）
