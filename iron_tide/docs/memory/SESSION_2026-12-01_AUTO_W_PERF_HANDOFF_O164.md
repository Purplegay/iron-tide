# 开启 Auto W 战场性能交接快照（O164 基线 · 含 O165–O170 优先清单）

- **冻结时间**：2026-12-01
- **当前版本**：`v0.36`（以 `iron_tide/project.godot` 为准，未经用户要求不自行升版）
- **最终验收目标**：尤复速度 4 基准节奏（`30` 规则刻/秒）、同档全画质 **1× 持续 60 FPS（P95 ≤ 16.67 ms）**、**1.5× 持续 30 FPS（P95 ≤ 33.33 ms，主压力档）**；保留 15 Hz 物理目标、每渲染帧最多 1 物理步与插值，不降画质、不降频、不缩规模。
- **本轮口径**：开启 Auto W（`--include-auto-w`，核验 `runtime.auto_w_disabled=false`），隔离测试进程自动存档关闭。

---

## 一、冻结环境与关键路径（接手直接复用）

- **隔离基线源码**：`c:\Users\admin\IronTide\.validation\opt-20261130-1310\source`
- **隔离测试工程**：`c:\Users\admin\IronTide\.validation\opt-20261130-1310\test-proj`（`test-proj\scripts` 是 `source\scripts` 的 Windows Junction；已清零 `_tmp_*`，`TMP_REMAINING=0`）
- **生产仓库**：`c:\Users\admin\IronTide\iron_tide`（O159–O164 全部 11 个文件已逐 diff 精准同步，完整保留生产独有改动，隔离 `APPDATA` 无头加载 `res://scenes/battle.tscn` `EXIT=0`、0 报错；**严禁触碰并行会话文件**：`scripts/warzone/`、`scripts/chronicles_tps/`、`scripts/expedition/`、`assets/ra2/`、`tests/warzone_*`、`scripts/world/allied_retail_script.gd`）
- **Godot 引擎路径**：
  - 无头回归 / ABBA Debug 控制台：`C:\Users\admin\AppData\Local\Programs\Godot\Godot_v4.7.2-stable_win64_console.exe`
  - 原生函数采样：`C:\Users\admin\AppData\Local\Programs\Godot\Godot_v4.7.2-stable_win64.exe`
  - Release 模板：`C:\Users\admin\IronTide\iron_tide\IronTideRuntime.exe`
- **Python 3.12**：`C:\Users\admin\AppData\Local\Programs\Python\Python312\python.exe`（PowerShell `python -c` 会被 Hook 剥离双引号，复杂脚本一律写 `.py` 文件执行）
- **压测脚本**：`c:\Users\admin\IronTide\.validation\opt-20261130-1310\performance_soak.py`
- **满编基准存档**：`c:\Users\admin\IronTide\.validation\yuri4-two-speed-20261130-114119\prepare\end.itsave`（3v3，6 AI，345 单位，300 建筑，`yr_isleland`；测试探针须通过隔离 `APPDATA` + `BattleSaves.prepare_load("slot1")` 完整装载，确保 `battle.fog != null`）
- **冻结 Meta**：`c:\Users\admin\IronTide\.validation\opt-20261130-1310\native-clean-1.5x\profile\CodexIronTideValidation\3v3\iron_tide_meta.json`

---

## 二、当前基线成绩（O164 冻结基线 & O158 上一基线对照）

| 压测目录 | 模式 | FPS | Mean / P50 / P95 / P99 (ms) | 慢帧比例 | 物理步 / 模拟推进 | `otherCPU (meas/all)` | 备注 |
|---|---|---:|---|---:|---:|---:|---|
| `auto-w-after-o164-rel-1.5x` | **Release 1.5× (O164 基线)** | **29.49** | 33.91 / 35.84 / 68.47 / 99.36 | 51.0% | 446 步 / 89.38s | **17.3% / 18.0%** | **偏忙宿主机窗（峰值 56.9%）**，不与 O158 极静窗跨载硬比，0 错 |
| `auto-w-after-o164-rel-1.0x` | **Release 1.0× (O164 基线)** | **40.47** | 24.71 / 17.19 / 54.06 / 77.13 | 51.1% | 448 步 / 59.84s | **16.7% / 17.7%** | **偏忙宿主机窗（峰值 35.2%）**，0 错 |
| `auto-w-after-o164-native-1.5x` | **原生 1.5× (O164 基线)** | **13.55** | **73.79 / 72.44 / 112.37 / 148.51** | 94.4% | **383 步 / 76.60s** | **18.4% / 18.8%** | `gp_self=50.193 ms/f` (`53.469/step`)，高载下仍逆势比 O158 快 +12.5%，0 错 |
| `auto-w-after-o158-rel-1.5x` | Release 1.5× (O158 参考 · 极静窗) | 41.96 | 23.83 / 16.60 / 54.24 / 81.05 | 32.8% | 450 步 / 90.11s | 7.3% / 7.7% | 极静窗参考（`otherCPU` 低 10pp） |
| `auto-w-after-o158-rel-1.0x` | Release 1.0× (O158 参考 · 极静窗) | 49.79 | 20.08 / 12.62 / 48.47 / 75.87 | 39.8% | 449 步 / 60.08s | 6.9% / 7.6% | 极静窗参考（`otherCPU` 低 9.8pp） |
| `auto-w-after-o158-native-1.5x` | 原生 1.5× (O158 参考 · 降频窗) | 12.04 | 83.08 / 81.08 / 122.65 / 177.45 | 98.1% | 355 步 / 70.92s | 6.3% / 6.6% | `gp_self=58.016 ms/f` (`59.160/step`) |

- **已验证回归**：隔离工程 18 套官方无头回归全绿（原 16 套 **70,357 / 70,357** + `ai_dispatch_regression` **29 / 29** + `expansion_dispatch_regression` 退出码 `0`、0 新增脚本报错）；生产仓库隔离 `APPDATA` 无头加载 `res://scenes/battle.tscn` 退出码 `0`、0 报错。
- **待验项**：安静宿主机窗口（`otherCPU < 10%`）复核 Release 1.5×/1.0× 整帧对比；正式全画质有头 1× 60 FPS / 1.5× 30 FPS 验收（需先征求用户同意开有头窗口）。

---

## 三、O164 之后 Top 25 游戏自耗大热点（原生 1.5× 实测，`frames=408, phys=383, gp_self=50.193 ms/f`）

| 排名 | 函数 | Self (ms/f) | Self (ms/step) | Incl (ms/f) | Calls/f |
|---:|---|---:|---:|---:|---:|
| 1 | `Unit._physics_process` | 3.280 | 3.494 | 30.670 | 324.8 |
| 2 | `Building._process` | 1.148 | 1.223 | 5.894 | 300.6 |
| 3 | `Unit._fire_shot` *(含 `add_child` 跨 C++ 回调)* | 1.118 | 1.191 | 2.004 | 3.0 |
| 4 | `Battle._draw_hp_overlay` | 1.115 | 1.188 | 3.126 | 1.0 |
| 5 | `Battle.actor_visible_to_slot` | 1.100 | 1.172 | 1.357 | 477.3 |
| 6 | `FogOfWar.rebuild` | 1.055 | 1.124 | 6.178 | 0.5 |
| 7 | `Unit._refresh_target` | 0.835 | 0.889 | 3.836 | 103.7 |
| 8 | `Unit._sync_special_flags` | 0.649 | 0.691 | 0.692 | 403.4 |
| 9 | `Unit._slide_across_bridge_layers` | 0.605 | 0.645 | 1.201 | 62.6 |
| 10 | `Battle._update_depth_order` | 0.581 | 0.619 | 0.706 | 1.0 |
| 11 | `FogOfWar.SightBatch.rasterize` | 0.527 | 0.562 | 1.025 | 1.0 |
| 12 | `FogOfWar.VacatedScratch.raster_vacated` | 0.516 | 0.550 | 0.531 | 34.6 |
| 13 | `MiniMap._draw` | 0.501 | 0.534 | 0.801 | 0.3 |
| 14 | `FogOfWar.SightBatch.raster_disc` | 0.497 | 0.530 | 0.497 | 57.7 |
| 15 | `FogOfWar._publish_combat_sight` | 0.465 | 0.495 | 1.274 | 0.5 |
| 16 | `UnitSelectionOutline.capture_active` | 0.464 | 0.495 | 0.489 | 156.9 |
| 17 | `HeldSightLeases.expire` | 0.448 | 0.477 | 0.662 | 1.9 |
| 18 | `ShpDetail.draw` | 0.447 | 0.476 | 1.140 | 182.0 |
| 19 | `FogOfWar._apply_live_masks` | 0.424 | 0.452 | 0.431 | 0.5 |
| 20 | `Unit._traffic_collision_exceptions` | 0.419 | 0.447 | 0.554 | 62.6 |
| 21 | `Unit._tick_skills` | 0.407 | 0.434 | 1.187 | 300.0 |
| 22 | `AiUnitDispatch._begin` | 0.391 | 0.417 | 0.435 | 1.9 |
| 23 | `UnitSelectionOutline.begin_known` | 0.382 | 0.407 | 0.562 | 91.9 |
| 24 | `FogOfWar._hold_vacated_scouts` | 0.343 | 0.365 | 1.272 | 0.5 |
| 25 | `Unit._draw_ra2_sprite_uncached` | 0.331 | 0.353 | 1.888 | 37.1 |

*(含子 Top 12：`Unit._physics_process` 30.670、`FogOfWar._process` 6.699、`Unit._process_combat` 6.679、`FogOfWar.rebuild` 6.178、`Unit._draw` 5.992、`Building._process` 5.894、`HouseAI._process` 5.166、`Unit._draw_pose` 5.140、`HouseAI.run_decisions` 4.648、`Battle._process` 3.972、`Unit._refresh_target` 3.836、`Unit._move_toward` 3.592。)*

---

## 四、已判退方案禁区（严禁原样重做）

- **第二十九批（O159–O164）新增 5 项判退**：
  1. `FogOfWar._apply_live_masks` 池化复用 `Image` 调 `set_data` 替代 `Image.create_from_data`：**+0.39%**（瓶颈在 C++ `blit_rect_mask`）。
  2. `FogOfWar._sync_mask_span` 用增量坐标替代 `i % w` / `i / w`：**+14.07%**。
  3. `FogOfWar.rebuild` 建筑循环加字典 `counts[tm]` 计数跳掩码比对：**+16.18%**。
  4. `Unit._tick_skills` 在 `_physics_process` 外层重复完整早退条件：**+3.69%**（须用原位零重复门控）。
  5. `InfantryIdle.tick` 在 `Unit._physics_process` 外层加 9 标志 `is_reset` 重复门控：**+8.21%**。
- **第二十八批（O153–O158）继承 3 项判退**：`SightBatch.raster_disc` 拆 `if/elif` 合并同行 `fill_rect`（+37.55%）；`VacatedScratch.raster_vacated` 用分支替代 C++ `clampf`（+6.31%）；`SightBatch.rasterize` 8 分桶静态合图缓存（+36.44%）。
- **测试兼容铁律**：`fog.visible_cells[side]` 被 10+ 官方单测直接覆写，`actor_visible_to_slot` 必须保留 `f.visible_cells.get(observer)`，绝不缓存副本。

---

## 五、推荐第三十批（`O165–O170`）优先清单（继续削平 P95 尖峰 + 攻主干 Top 10）

1. **O165 — `Battle.actor_visible_to_slot` 剩余 396/f 调用点全量直连 + `FogOfWar` 同队共享/周期错峰真削峰**：
   - O164 实测显示还有 `396.4/f` 调用经由 `actor_visible_to` 包装壳再转 `actor_visible_to_slot`（主要来自 `SkirmishTactics.visible_opponents`、`AttackTargetOutlines`、`MiniMap`、`Unit._refresh_target`、`HouseAI` 等），统一改为直连 `actor_visible_to_slot` 消除包装层与字符串查表。
   - 用帧级探针测量 `FogOfWar.rebuild`（单次含子 ~`12.4 ms`）、`HouseAI.run_decisions`（~`5.8 ms`）、`MiniMap._draw`（~`2.4 ms`）是否同帧共振，并验证 3v3 中同队 3 家 `sight_until` / `explored_cells`（已查实 `ally/ai2/ai4` 全同！）的队级去重与 `HeldSightLeases.expire`（`0.662 ms/f` 含子）批量淘汰优化。
2. **O166 — `Unit._physics_process`（#1，`3.280 ms/f` 自耗、`30.670 ms/f` 含子）深度剖解**：
   - 按子调用链逐项分解 `_physics_process` 除 `_process_combat`（`6.679`）和 `_move_toward`（`3.592`）外剩余 ~`17 ms/f` 含子与 `3.280 ms/f` 自耗的精确构成（`_sync_special_flags` 403/f、`AutoW`、护盾/回血/状态 tick、步兵/载具/空军分支），优先做“无状态变更零进子函数”的原位门控（避开外层重复条件陷阱）。
3. **O167 — `Unit._draw`（含子 `5.992 ms/f`）& `Unit._draw_pose`（`5.140 ms/f`）& `Unit._draw_ra2_sprite_uncached`（`1.888 ms/f`）**：
   - 核查为何 37.1/f 单位仍在走 `_draw_ra2_sprite_uncached` 而未命中缓存；同时排查 `UnitSelectionOutline.capture_active`（`0.464 ms/f` 自耗、`156.9/f`）在连续静止帧是否还能跳过重复 shader/rect 比较。
4. **O168 — `Battle._draw_hp_overlay`（#4，`1.115 ms/f` 自耗、`3.126 ms/f` 含子）& `Battle._update_depth_order`（#10，`0.581 ms/f`）**：
   - 核查 `_draw_hp_overlay` 剩余 `2.011 ms/f` 子函数大户构成，以及 `_update_depth_order` 对完全静止的 300 建筑 + 静态单位是否每帧重算/重写 `z_index`。
5. **O169 — `Unit._slide_across_bridge_layers`（#9，`0.605 ms/f`、`1.201 ms/f` 含子）& `Unit._traffic_collision_exceptions`（#20，`0.419 ms/f`）**：
   - 检查非桥梁地图（如 `yr_isleland` 无桥区域）与无邻近车辆时 `_slide_across_bridge_layers` 和 `_traffic_collision_exceptions` 能否提前 1-bit 短路。
6. **O170 — `HouseAI.run_decisions`（含子 `4.648 ms/f`）二阶段削峰 + 安静窗口 Release 同档复核**：
   - 追踪 `HouseAI.run_decisions` 内部剩余 Top 子消费者（预算、选址、集结、战术），削减单次决策尖峰时长，并在宿主机 `otherCPU < 10%` 窗口补跑干净 Release 1.5×/1.0× 整帧对账。
