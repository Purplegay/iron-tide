# 开启 Auto W 战场性能交接快照（O158 基线 · 含 O159–O164 优先清单）

- **冻结时间**：2026-12-01
- **当前版本**：`v0.36`（以 `iron_tide/project.godot` 为准，未经用户要求不自行升版）
- **最终验收目标**：尤复速度 4 基准节奏（`30` 规则刻/秒）、同档全画质 **1× 持续 60 FPS（P95 ≤ 16.67 ms）**、**1.5× 持续 30 FPS（P95 ≤ 33.33 ms，主压力档）**；保留 15 Hz 物理目标、每渲染帧最多 1 物理步与插值，不降画质、不降频、不缩规模。
- **本轮口径**：开启 Auto W（`--include-auto-w`，核验 `runtime.auto_w_disabled=false`），隔离测试进程自动存档关闭。

---

## 一、冻结环境与关键路径（接手直接复用）

- **隔离基线源码**：`c:\Users\admin\IronTide\.validation\opt-20261130-1310\source`
- **隔离测试工程**：`c:\Users\admin\IronTide\.validation\opt-20261130-1310\test-proj`（`test-proj\scripts` 是 `source\scripts` 的 Windows Junction；已清零 `_tmp_*`，`TMP_REMAINING=0`）
- **生产仓库**：`c:\Users\admin\IronTide\iron_tide`（O153–O158 全部 13 文件已双向精准同步，隔离 `APPDATA` 无头加载 `res://scenes/battle.tscn` 退出码 `0`、0 报错；**严禁触碰并行会话文件**：`scripts/warzone/`、`scripts/chronicles_tps/`、`scripts/expedition/`、`assets/ra2/`、`tests/warzone_*`、`scripts/world/allied_retail_script.gd`）
- **Godot 引擎路径**：
  - 无头回归 / ABBA Debug 控制台：`C:\Users\admin\AppData\Local\Programs\Godot\Godot_v4.7.2-stable_win64_console.exe`
  - 原生函数采样：`C:\Users\admin\AppData\Local\Programs\Godot\Godot_v4.7.2-stable_win64.exe`
  - Release 模板：`C:\Users\admin\IronTide\iron_tide\IronTideRuntime.exe`
- **Python 3.12**：`C:\Users\admin\AppData\Local\Programs\Python\Python312\python.exe`（PowerShell `python -c` 会被 Hook 剥离双引号，复杂脚本一律写 `.py` 文件执行）
- **压测脚本**：`c:\Users\admin\IronTide\.validation\opt-20261130-1310\performance_soak.py`
- **满编基准存档**：`c:\Users\admin\IronTide\.validation\yuri4-two-speed-20261130-114119\prepare\end.itsave`（3v3，6 AI，345 单位，300 建筑，`yr_isleland`；测试脚本读档须用 `BattleSaves.read_path(path).snapshot` 与 `snap.context`）
- **冻结 Meta**：`c:\Users\admin\IronTide\.validation\opt-20261130-1310\native-clean-1.5x\profile\CodexIronTideValidation\3v3\iron_tide_meta.json`

---

## 二、当前基线成绩（O158 冻结基线 & O152 上一基线对照）

| 压测目录 | 模式 | FPS | Mean / P50 / P95 / P99 (ms) | 慢帧比例 | 物理步 / 模拟推进 | `otherCPU (meas/all)` | 备注 |
|---|---|---:|---|---:|---:|---:|---|
| `auto-w-after-o158-rel-1.5x` | **Release 1.5× (当前基线)** | **41.96** | **23.83** / **16.60** / **54.24** / **81.05** | **32.8%** | **450 步 / 90.11s** | **7.3% / 7.7%** | 首破 40 FPS（含安静宿主窗口红利）、0 错 |
| `auto-w-after-o158-rel-1.0x` | **Release 1.0× (当前基线)** | **49.79** | **20.08** / **12.62** / **48.47** / 75.87 | **39.8%** | **449 步 / 60.08s** | **6.9% / 7.6%** | 逼近 50 FPS、P50 已低于 16.67 ms（含安静宿主窗口红利）、0 错 |
| `auto-w-after-o158-native-1.5x` | **原生 1.5× (当前基线)** | 12.04 | 83.08 / 81.08 / 122.65 / 177.45 | 98.1% | 355 步 / 70.92s | 6.3% / 6.6% | `gp_self=58.016 ms/f` (`59.160/step`)，**单核降频窗**（未改参考函数普遍慢 +13%～+38%），0 错 |
| `auto-w-after-o152-rel-1.5x` | Release 1.5× (上轮基线) | 26.08 | 38.34 / 42.02 / 69.29 / 96.58 | 58.4% | 450 步 / 90.05s | 19.9% / 21.2% | 上轮参考（宿主机 `otherCPU` 高 +12.6pp） |
| `auto-w-after-o152-rel-1.0x` | Release 1.0× (上轮基线) | 40.81 | 24.50 / 17.31 / 52.80 / 68.12 | 51.6% | 450 步 / 60.10s | 16.4% / 16.0% | 上轮参考（宿主机 `otherCPU` 高 +9.5pp） |
| `auto-w-after-o152-native-1.5x` | 原生 1.5× (上轮基线) | 14.17 | 70.55 / 71.37 / 106.94 / 137.76 | 91.5% | 390 步 / 78.00s | 16.7% / 17.3% | 上轮参考 |

- **已验证回归**：原 16 套官方无头回归 **70,357 / 70,357 全绿** + `ai_dispatch_regression` **29 / 29 全绿** + `expansion_dispatch_regression` 退出码 `0`、0 报错；生产仓库隔离 `APPDATA` 无头加载 `res://scenes/battle.tscn` 退出码 `0`、0 报错。
- **距离最终验收差距**：
  - 当前瓶颈已清晰收敛到 **P95 周期性尖峰帧**（1.0× P50 已降到 `12.62 ms < 16.67 ms`，1.5× P50 已降到 `16.60 ms < 33.33 ms`，但 P95 仍在 `48.47 ms` / `54.24 ms`！）：
    - `1.0×`：P50 `12.62 ms` 已达标，但 P95 `48.47 ms` 距 `16.67 ms` 仍有 ~32 ms 尖峰需削平；
    - `1.5×`：FPS `41.96` 与 P50 `16.60 ms` 均已过 30 FPS 线，但 P95 `54.24 ms` 距 `33.33 ms` 仍有 ~21 ms 尖峰需削平。
- **待验项**：正式全画质有头 1× 60 FPS / 1.5× 30 FPS 验收（需先征求用户同意开有头窗口）。

---

## 三、O158 之后 Top 25 游戏自耗大热点（原生 1.5× 实测，`frames=362, phys=355`）

| 排名 | 函数 | Self (ms/f) | Self (ms/step) | Incl (ms/f) | Calls/f |
|---:|---|---:|---:|---:|---:|
| 1 | `Unit._physics_process` | 3.921 | 3.998 | 34.242 | 337.6 |
| 2 | `Building._process` | 1.536 | 1.566 | 6.949 | 300.6 |
| 3 | `Unit._fire_shot` *(含 `add_child` 跨 C++ 回调)* | 1.421 | 1.449 | 2.233 | 2.7 |
| 4 | `Battle._draw_hp_overlay` | 1.264 | 1.289 | 3.475 | 1.0 |
| 5 | `FogOfWar.rebuild` | 1.207 | 1.230 | 6.915 | 0.5 |
| 6 | `Battle.actor_visible_to` | 1.167 | 1.190 | 1.446 | 490.7 |
| 7 | `Unit._refresh_target` | 0.880 | 0.897 | 4.165 | 107.5 |
| 8 | `Unit._sync_special_flags` | 0.734 | 0.748 | 0.780 | 419.5 |
| 9 | `Battle._update_depth_order` | 0.694 | 0.707 | 0.820 | 1.0 |
| 10 | `Unit._slide_across_bridge_layers` | 0.668 | 0.681 | 1.309 | 66.5 |
| 11 | `FogOfWar._apply_live_masks` | 0.652 | 0.665 | 0.659 | 0.5 |
| 12 | `UnitSelectionOutline.capture` | 0.621 | 0.633 | 0.649 | 164.2 |
| 13 | `FogOfWar.SightBatch.rasterize` | 0.571 | 0.582 | 0.888 | 1.0 |
| 14 | `MiniMap._draw` | 0.541 | 0.551 | 1.147 | 0.3 |
| 15 | `ShpDetail.draw` | 0.478 | 0.488 | 1.787 | 187.9 |
| 16 | `FogOfWar._publish_combat_sight` | 0.464 | 0.473 | 1.319 | 0.5 |
| 17 | `HeldSightLeases.expire` | 0.463 | 0.472 | 0.702 | 1.7 |
| 18 | `AiUnitDispatch._begin` | 0.454 | 0.463 | 0.502 | 2.0 |
| 19 | `Unit._traffic_collision_exceptions` | 0.452 | 0.461 | 0.603 | 67.1 |
| 20 | `Unit._tick_skills` | 0.444 | 0.453 | 1.384 | 313.1 |
| 21 | `Ra2Sfx._cached_stream` *(冷载读盘尖峰)* | 0.441 | 0.450 | 0.444 | 5.1 |
| 22 | `FogOfWar.VacatedScratch.raster_vacated` | 0.427 | 0.435 | 0.445 | 34.7 |
| 23 | `InfantryIdle.tick` | 0.378 | 0.386 | 0.506 | 174.3 |
| 24 | `FogOfWar._hold_vacated_scouts` | 0.378 | 0.385 | 1.271 | 0.5 |
| 25 | `Unit._draw_ra2_sprite_uncached` | 0.365 | 0.372 | 2.141 | 38.0 |

*(含子 Top 10：`Unit._physics_process` 34.242、`Unit._process_combat` 7.475、`FogOfWar._process` 7.417、`Building._process` 6.949、`FogOfWar.rebuild` 6.915、`Unit._draw` 6.636、`HouseAI._process` 6.000、`Unit._draw_pose` 5.704、`HouseAI.run_decisions` 5.358、`Battle._process` 4.403。)*

---

## 四、已判退方案禁区（严禁原样重做）

- **本批新增 3 项 FogOfWar 判退**：
  1. `FogOfWar.SightBatch.raster_disc` 拆 `if py < y0 / elif py > y1` + 合并连续同行 `fill_rect`：**+37.55%**（GDScript 分支慢于 C++ 单行 `fill_rect`）。
  2. `FogOfWar.VacatedScratch.raster_vacated` 用 `if/elif/else` 替换 C++ `clampf` + `range(row + left, ...)`：**+6.31%**。
  3. `FogOfWar.SightBatch.rasterize` 8 分桶静态单位合图缓存（真实连续 10 帧移动）：**+36.44%**（大图 `blit_rect_mask` 远慢于原版 `18×18` 小块缓存）。
- **历史判退摘要（继承自 O152 交接）**：`Battle.actor_visible_to` 去掉内联转子函数；`Unit._sync_special_flags` 纯遍历加速而非减量；`Battle._draw_hp_overlay` 整批改为独立二次遍历；`Unit._physics_process` 强行把已有 `if` 改为字典派发。

---

## 五、推荐第二十九批（`O159–O164`）优先清单（直击 P95 尖峰帧！）

> **核心战略转变**：当前 1.0× P50 (`12.62 ms`) 与 1.5× P50 (`16.60 ms`) 均已低于目标帧预算，**决定 1.0× P95 ≤ 16.67 ms 与 1.5× P95 ≤ 33.33 ms 能否达标的关键，正是把每 2–6 帧爆发一次的周期性大尖峰（`FogOfWar.rebuild` 14+ ms/次、`HouseAI.run_decisions`、`MiniMap._draw`）彻底削平**，并继续收割主干 Top 10 稳态耗时！

1. **O159 — P95 尖峰头号元凶拆解：`FogOfWar` 队级共享与同帧错峰 / `_apply_live_masks` + `HeldSightLeases.expire` 深度减负**：
   - 先用探针在满编 3v3 中实测 P95 慢帧（> 33 ms / > 16.67 ms）的精确帧内归因，核查 `FogOfWar.rebuild`（单次含子 ~14 ms，占 0.5 次/帧）是否与 `HouseAI.run_decisions`、`MiniMap._draw` 撞在同一渲染帧！
   - 核实 3v3 中同队 3 家 `explored_cells` 完全字节一致、`_apply_live_masks`（`0.652 ms/f`）、`_publish_combat_sight`（`1.319 ms/f` 含子）和 `HeldSightLeases.expire`（`0.463 ms/f`）的冗余循环与跨队伍重复计算。
2. **O160 — `Unit._refresh_target`（#7，`0.880 ms/f` 自耗、`4.165 ms/f` 含子、`107.5/f`）+ `Battle.actor_visible_to`（#6，`1.167 ms/f`、`490.7/f`）**：
   - 沿「武器选择 → 目标合法性 → 可见性 → 开火」链路：检查 `_refresh_target` 内层循环的重复 `BattleNeighborhood` / 距离 / `actor_visible_to` 调用，以及 `actor_visible_to` 在 490.7/f 调用中是否仍存在可外提/可整数化的查表。
3. **O161 — `UnitSelectionOutline.capture`（#12，`0.621 ms/f`、`164.2/f`）+ `ShpDetail.draw_region` 实战 `234/step` 穿透排查**：
   - 查清为何 `ShpDetail.draw` 已内联常规态直绘，实战 `draw_region` 仍有 `234.1/step` 且 `UnitSelectionOutline.capture` 高达 `164.2/f`；打通快路并压缩 `capture` 与 `Unit._draw_ra2_sprite_uncached`（`2.141 ms/f` 含子）。
4. **O162 — `Unit._physics_process`（#1，`3.921 ms/f`）+ `Unit._tick_skills`（#20，`1.384 ms/f` 含子）+ `InfantryIdle.tick`（#23，`0.378 ms/f`、`174.3/f`）**：
   - 审视 `_tick_skills` 对 313/f 无技能/全就绪单位的空转，以及 `InfantryIdle.tick` 在静止步兵上的高频字典/状态查询与外层门控。
5. **O163 — `Building._process`（#2，`1.536 ms/f` 自耗、`6.949 ms/f` 含子）二阶段收割**：
   - 核对 `Building._process` 含子 `6.949 ms/f` 的全部子消费者构成（生产、防御索敌、动画重绘、超级武器、自动维修、电厂/矿厂），逐个做外层门控或稳态跳过。
6. **O164 — `HouseAI.run_decisions`（含子 `5.358 ms/f`）+ `MiniMap._draw`（`1.147 ms/f` 含子）P95 尖峰削峰**：
   - 核查 `HouseAI.run_decisions` 内部仍有全图扫描或重复统计的模块（如 `Tactics`、`Assembly`、`Brutal`、`Economy`），并评估 `MiniMap._draw` 静态地形/建筑层复用与脏帧绘制。
