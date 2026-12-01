# 开启 Auto W 战场性能交接快照（O152 基线 · 含 O153–O158 优先清单）

- **冻结时间**：2026-12-01
- **当前版本**：`v0.36`（以 `iron_tide/project.godot` 为准，未经用户要求不自行升版）
- **最终验收目标**：尤复速度 4 基准节奏（`30` 规则刻/秒）、同档全画质 **1× 持续 60 FPS（P95 ≤ 16.67 ms）**、**1.5× 持续 30 FPS（P95 ≤ 33.33 ms，主压力档）**；保留 15 Hz 物理目标、每渲染帧最多 1 物理步与插值，不降画质、不降频、不缩规模。
- **本轮口径**：开启 Auto W（`--include-auto-w`，核验 `runtime.auto_w_disabled=false`），隔离测试进程自动存档关闭。

---

## 一、冻结环境与关键路径（接手直接复用）

- **隔离基线源码**：`c:\Users\admin\IronTide\.validation\opt-20261130-1310\source`
- **隔离测试工程**：`c:\Users\admin\IronTide\.validation\opt-20261130-1310\test-proj`（`test-proj\scripts` 是 `source\scripts` 的 Windows Junction；已清零 `_tmp_*`，`TMP_REMAINING=0`）
- **生产仓库**：`c:\Users\admin\IronTide\iron_tide`（O147–O152 全部 11 文件已双向精准同步，隔离 `APPDATA` 无头加载 `res://scenes/battle.tscn` 退出码 `0`、0 报错；**严禁触碰并行会话文件**：`scripts/warzone/`、`scripts/chronicles_tps/`、`scripts/expedition/`、`assets/ra2/`、`tests/warzone_*`、`scripts/world/allied_retail_script.gd`）
- **Godot 引擎路径**：
  - 无头回归 / ABBA Debug 控制台：`C:\Users\admin\AppData\Local\Programs\Godot\Godot_v4.7.2-stable_win64_console.exe`
  - 原生函数采样：`C:\Users\admin\AppData\Local\Programs\Godot\Godot_v4.7.2-stable_win64.exe`
  - Release 模板：`C:\Users\admin\IronTide\iron_tide\IronTideRuntime.exe`
- **Python 3.12**：`C:\Users\admin\AppData\Local\Programs\Python\Python312\python.exe`（PowerShell `python -c` 会被 Hook 剥离双引号，复杂脚本一律写 `.py` 文件执行）
- **压测脚本**：`c:\Users\admin\IronTide\.validation\opt-20261130-1310\performance_soak.py`
- **满编基准存档**：`c:\Users\admin\IronTide\.validation\yuri4-two-speed-20261130-114119\prepare\end.itsave`（3v3，6 AI，345 单位，300 建筑，`yr_isleland`）
- **冻结 Meta**：`c:\Users\admin\IronTide\.validation\opt-20261130-1310\native-clean-1.5x\profile\CodexIronTideValidation\3v3\iron_tide_meta.json`

---

## 二、当前基线成绩（O152 冻结低载基线 & 同低载历史参考 O134）

| 压测目录 | 模式 | FPS | Mean / P50 / P95 / P99 (ms) | 慢帧比例 | 物理步 / 模拟推进 | `otherCPU (meas/all)` | 备注 |
|---|---|---:|---|---:|---:|---:|---|
| `auto-w-after-o152-native-1.5x` | **原生 1.5× (当前基线)** | **14.17** | 70.55 / 71.37 / **106.94** / **137.76** | 91.5% | **390 步 / 78.00s** | 16.7% / 17.3% | `gp_self=47.871 ms/f` (`52.290/phys`)、`all_self=82.000 ms/f`（较同低载 O134 **−22.2%**）、0 错 |
| `auto-w-after-o152-rel-1.5x` | **Release 1.5× (当前基线)** | **26.08** | 38.34 / 42.02 / **69.29** / **96.58** | 58.4% | **450 步 / 90.05s** | 19.9% / 21.2% | 满速推进（较 O134 多 +3.3pp 后台负载）、0 错 |
| `auto-w-after-o152-rel-1.0x` | **Release 1.0× (当前基线)** | **40.81** | 24.50 / **17.31** / **52.80** / **68.12** | **51.6%** | **450 步 / 60.10s** | 16.4% / 16.0% | **史上首破 40 FPS**（较同低载 O134 +12.2%，P50 降 19.4%）、0 错 |
| `auto-w-after-o134-native-1.5x` | 原生 1.5× (历史低载) | 12.03 | 83.14 / 80.37 / 124.49 / 171.69 | 96.4% | 348 步 / 69.52s | 15.5% / 15.5% | 历史低载参考（不作当前对照） |
| `auto-w-after-o134-rel-1.5x` | Release 1.5× (历史低载) | 26.21 | 38.15 / 40.74 / 67.70 / 95.10 | 58.2% | 448 步 / 89.63s | 16.6% / 17.7% | 历史低载参考（不作当前对照） |
| `auto-w-after-o134-rel-1.0x` | Release 1.0× (历史低载) | 36.38 | 27.49 / 21.48 / 55.95 / 74.85 | 57.4% | 449 步 / 60.06s | 16.9% / 18.1% | 历史低载参考（不作当前对照） |

- **已验证回归**：16 套官方无头回归（隔离 `test-proj`）**70,357 / 70,357 全绿（0 失败，零新增脚本报错）**；生产仓库隔离 `APPDATA` 无头加载 `res://scenes/battle.tscn` 退出码 `0`、0 报错。
- **距离最终验收差距**：
  - `1.0×`：当前无头 `40.81 FPS` / P95 `52.80 ms` → 目标全画质 **60 FPS / P95 ≤ 16.67 ms**（整帧需再省 ~10–15 ms）
  - `1.5×`：当前无头 `26.08 FPS` / P95 `69.29 ms` → 目标全画质 **30 FPS / P95 ≤ 33.33 ms**（整帧需再省 ~12–18 ms，重点压低 `FogOfWar.rebuild` / `HouseAI.run_decisions` 引发的周期尖峰帧！）
- **待验项**：正式全画质有头 1× 60 FPS / 1.5× 30 FPS 验收（需先征求用户同意开有头窗口）。

---

## 三、O152 之后 Top 25 游戏自耗大热点（原生 1.5× 实测，`frames=426, phys=390`）

| 排名 | 函数 | Self (ms/f) | Incl (ms/f) | Calls/f | Mean Self (us/c) |
|---:|---|---:|---:|---:|---:|
| 1 | `Unit._physics_process` | 3.207 | 28.812 | 316.1 | 10.15 |
| 2 | `Unit._fire_shot` | 1.152 | 2.038 | 2.8 | **408.54** |
| 3 | `Building._process` | 1.113 | 5.894 | 300.5 | 3.71 |
| 4 | `Battle._draw_hp_overlay` | 1.057 | 3.185 | 1.0 | 1,056.85 |
| 5 | `Battle.actor_visible_to` | 1.007 | 1.275 | 495.8 | 2.03 |
| 6 | `FogOfWar.rebuild` | 1.000 | 6.033 | 0.5 | 2,139.80 |
| 7 | `Unit._sync_special_flags` | 0.629 | 0.669 | 392.9 | 1.60 |
| 8 | `Battle._update_depth_order` | 0.569 | 0.690 | 1.0 | 569.45 |
| 9 | `Unit._slide_across_bridge_layers` | 0.564 | 1.136 | 58.3 | 9.69 |
| 10 | `FogOfWar.SightBatch.rasterize` | 0.515 | 0.967 | 0.9 | 551.50 |
| 11 | `MiniMap._draw` | 0.505 | 0.915 | 0.3 | 1,705.94 |
| 12 | `FogOfWar.VacatedScratch.raster_vacated` | 0.498 | 0.512 | 32.9 | 15.13 |
| 13 | `Unit._refresh_target` | 0.495 | 2.805 | 100.8 | 4.91 |
| 14 | `AiUnitDispatch._begin` | 0.491 | 0.606 | 1.9 | 256.32 |
| 15 | `HeldSightLeases.expire` | 0.490 | 0.693 | 2.0 | 243.74 |
| 16 | `FogOfWar._publish_combat_sight` | 0.468 | 1.390 | 0.6 | 841.39 |
| 17 | `UnitSelectionOutline.capture` | 0.463 | 0.488 | 148.8 | 3.11 |
| 18 | `FogOfWar.SightBatch.raster_disc` | 0.443 | 0.443 | 52.0 | 8.52 |
| 19 | `FogOfWar._apply_live_masks` | 0.425 | 0.432 | 0.5 | 910.82 |
| 20 | `Unit._traffic_collision_exceptions` | 0.396 | 0.532 | 58.4 | 6.79 |
| 21 | `ShpDetail.draw` | 0.394 | 1.377 | 175.4 | 2.24 |
| 22 | `Unit._tick_skills` | 0.369 | 1.201 | 289.6 | 1.27 |
| 23 | `FogOfWar._hold_vacated_scouts` | 0.321 | 1.211 | 0.5 | 687.61 |
| 24 | `Unit._draw_ra2_sprite_uncached` | 0.296 | 1.784 | 33.7 | 8.78 |
| 25 | `Unit._process_combat` | 0.294 | 6.303 | 223.3 | 1.32 |

*(注：含子 Top 10 为 `Unit._physics_process` 28.812、`FogOfWar._process` 6.560、`Unit._process_combat` 6.303、`FogOfWar.rebuild` 6.033、`Building._process` 5.894、`Unit._draw` 5.443、`Unit._draw_pose` 4.648、`HouseAI._process` 4.551、`HouseAI.run_decisions` 4.067、`Battle._process` 3.953。)*

---

## 四、推荐第二十八批（`O153–O158`）优先清单（直击 P95 尖峰与剩余大块）

1. **O153（`Battle._draw_hp_overlay` 1.057/3.185 ms/f + `Battle.actor_visible_to` 495.8/f 上游减量）**：
   - 先用轻量调用栈探针归因 `Battle.actor_visible_to` 495.8/f 的调用来源分布（`_draw_hp_overlay`、`_publish_combat_sight`、`MiniMap._draw`、`Unit._refresh_target` 等）。
   - 在 `_draw_hp_overlay` 中对屏幕可见范围先做视口粗裁、对普通非隐身友/敌军直接用 `ally_visible_cells` 单格内联判断跳过 `actor_visible_to` 调用，同时检查 `Unit`/`Building.draw_hp_bar` 剩余分支。
2. **O154（`FogOfWar` 第二阶段核心光栅与过期，合计自耗 `2.69 ms/f`、直接决定 P95 尖峰）**：
   - 攻关 `SightBatch.raster_disc`（0.443）+ `VacatedScratch.raster_vacated`（0.498）：按离散格半径预缓存整数行半宽表 `dx_spans[r_cells]`，把内层逐格平方根/乘法判断改为每行连续下标区间填充。
   - 攻关 `HeldSightLeases.expire`（0.490）：维护每个 observer 的 `_earliest_expiry`（但仍保持与外部原地编辑 `sight_until` 的兼容校验机制，不可删 `source != shadow` 检查），或优化遍历结构；同时检查 `_apply_live_masks`（0.425）仅更新发生实际变动的视野槽位。
3. **O155（`Unit._sync_special_flags` 0.629 ms/f / 392.9/f 彻底根治）**：
   - O150 已查实满编 88%（301/342）单位 `special.size() >= 3`，原因是 AI 脚本往 `special` 塞入大量 `ai_*`/`brutal_*` 等非标志状态键（普遍 7–14 键），令 size 0/1/2 快路命中率低。
   - 先统计 `special` 中占比最高的非标志高频键（如 `ai_*`），评估将其移入 `Unit` 独立字段 `ai_state: Dictionary`（或仅把不参与 `_SPECIAL_KEY_FLAGS` 的 AI 临时态分离），使 95%+ 单位的 `special.size() <= 2` 稳定命中零分配快路，并确保 100% 兼容旧档反序列化！
4. **O156（`Unit._fire_shot` 1.152 ms/f，单次高达 `408.54 us/c`！+ `Projectile._explode` 2.467 ms/f）**：
   - 仅 `2.8` 次/帧却排全游戏自耗第 2！用隔离微剖析拆解 `Unit._fire_shot` 内部 408 us 的真实构成（武器字典查表、节点创建、`Inviso` 同步弹道/爆炸、音效/粒子实例化），对准最大子块下刀。
5. **O157（`Unit._draw` 5.443 ms/f + `Building._draw` 3.211 ms/f 渲染脚本热路径）**：
   - 查实 `Unit._draw`（142.3/f）、`Unit._draw_pose`（57.0/f）、`Unit._draw_ra2_sprite_uncached`（33.7/f）、`ShpDetail.draw`（175.4/f，incl `1.377 ms/f`）、`Unit._notification`（658.1/f，incl `0.478 ms/f`）与 `Unit.<anonymous lambda>`（392.8/f）的触发根源，消除冗余重绘与重复查表。
6. **O158（`HouseAI.run_decisions` 4.067 ms/f + `AiUnitDispatch._begin` 0.491 ms/f + `Battle.actor_alive` 剩余 872/f）**：
   - 追踪 `Battle.actor_alive` 剩余 872/f 与 `AlliedAbilities.alive` 520.9/f 的最大调用方（`house_ai.gd` / `skirmish_ai.gd` / `battle.gd`），以及 `AiUnitDispatch._begin` 256 us/c 的全军扫描开销，压缩 AI 决策尖峰帧以直接压低 P95/P99。

---

## 五、生产同步差异备忘与已判退禁区

### 生产独有逻辑（同步时务必读生产锚点精准 `edit_file`，切勿盲覆盖）
- `scripts/world/battle.gd`：`_update_depth_order()` 保留 `production_exit_stage == "ramp"`、`overpass == null`、三阵营 `_war_factories`、`DejaVu`、`warzone_result`；`actor_visible_to()` 尾行保留 `or preload("res://scripts/units/tanya_operations.gd").detects(self,observer,actor)`。
- `scripts/units/unit.gd`：`unit_id` setter 保留 `ProgressionExpansion.EXP1_UNITS.has(value)`；`setup()` 保留 `BattleClock.authored_speed(...)`；`_physics_process()` 保留 `or s.has("disk_drain_target")`；`_refresh_target()` 保留 `disk_taken`/`disk_drain_target`/`is_disk`；绘制处保留 `has_slope_pose()`；`_traffic_collision_exceptions()` 保留第三参数 `known_world = null`。
- `scripts/buildings/building.gd`：保留 `YAGRND` / `disk_drain_left` / `_actor_power_low()` / `bunkerable` / `_sync_garrison_room` / `bio_reactor`，且 `_process` 武器处保留 `is_operational()` 不跳过（防绕过 `disk_drain_left`）。
- `scripts/world/fog_of_war.gd`：保留 `visible_cells.has(owner)` 与 `GM.reveal_map`。
- `scripts/world/skirmish_economy.gd`：保留 `desired_miners` yuri 独有逻辑。

### 已判退禁区（严禁原样重做）
- `Battle._update_depth_order` 加 `z_index != new_z`（O67 `+1.0%`）
- `Unit._sync_special_flags` 用 GDScript `for k in s` 替代 C++ `ks != _special_keys_snap`（O92b `+57.8%`）
- `MiniMap._draw` 标量展开（O116 `+4.79%`）
- `Unit._refresh_target` 循环体拆标量（O117 `+2.57%`）
- `SightBatch.rasterize` 字典改 4 元 untyped Array（O121a `+31.37%`）、改 `RefCounted` 子类 `ScoutTile`（O151 `+11.31%`）或用 bare `float` 占位 + `is Dictionary` 强转（O151 `+2.01%`）
- `FogOfWar._apply_live_masks` 复用 `Image.set_data`（O121b `+0.47%`）
- `Battle._draw_hp_overlay` `if radius <= 32.0` 替代 `maxf`（O133 `+13.01%`）
- `Battle.actor_visible_to` 早退前提前声明 `var s: Dictionary` 并拆 `is_unit`/`is_b`（O147 `+7.11%`）
- `Unit._physics_process` 顶部内联 `_sync_special_flags` size 0/1/2 快路（O150 `+28.72%`，因 88% 单位 `special.size() >= 3`）
- `Unit._physics_process` 外层 9 条件门控 `decorate_tick`（O150 `+45.88%`）与 4 条件门控 `_limit_turn`（O150 `+5.54%`）
- 严禁缓存长生命周期 `visible_cells` `PackedByteArray` 副本（触发 CoW 分叉且被外部原地 `visible_cells["ally"] = lit` 绕过），严禁删减 `HeldSightLeases.expire` 中的 `source != shadow` 校验，严禁将迷雾 `/ 40.0` 改为 `* 0.025`（浮点精度差异）。
