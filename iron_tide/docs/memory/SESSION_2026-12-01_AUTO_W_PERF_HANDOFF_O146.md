# 开启 Auto W 战场性能交接快照（O146 基线 · 含 O147+ String 热点审计）

- **冻结时间**：2026-12-01
- **当前版本**：`v0.36`（以 `iron_tide/project.godot` 为准，未经用户要求不自行升版）
- **最终验收目标**：尤复速度 4 基准节奏（`30` 规则刻/秒）、同档全画质 **1× 持续 60 FPS（P95 ≤ 16.67 ms）**、**1.5× 持续 30 FPS（P95 ≤ 33.33 ms，主压力档）**；保留 15 Hz 物理目标、每渲染帧最多 1 物理步与插值，不降画质、不降频、不缩规模。
- **本轮口径**：开启 Auto W（`--include-auto-w`，核验 `runtime.auto_w_disabled=false`），隔离测试进程自动存档关闭。

---

## 一、冻结环境与关键路径（接手直接复用）

- **隔离基线源码**：`c:\Users\admin\IronTide\.validation\opt-20261130-1310\source`
- **隔离测试工程**：`c:\Users\admin\IronTide\.validation\opt-20261130-1310\test-proj`（已清零 `_tmp_*`，`TMP_REMAINING=0`）
- **生产仓库**：`c:\Users\admin\IronTide\iron_tide`（O141–O146 已双向精准同步；**严禁触碰并行会话文件**：`scripts/warzone/`、`scripts/chronicles_tps/`、`scripts/expedition/`、`assets/ra2/`、`tests/warzone_*`、`scripts/world/allied_retail_script.gd`）
- **Godot 引擎路径**：
  - 无头回归 / ABBA Debug 控制台：`C:\Users\admin\AppData\Local\Programs\Godot\Godot_v4.7.2-stable_win64_console.exe`
  - 原生函数采样：`C:\Users\admin\AppData\Local\Programs\Godot\Godot_v4.7.2-stable_win64.exe`
  - Release 模板：`C:\Users\admin\IronTide\iron_tide\IronTideRuntime.exe`
- **Python 3.12**：`C:\Users\admin\AppData\Local\Programs\Python\Python312\python.exe`（注意 PowerShell `python -c` 会被 Hook 剥离双引号，复杂脚本一律写 `.py` 文件执行）
- **压测脚本**：`c:\Users\admin\IronTide\.validation\opt-20261130-1310\performance_soak.py`
- **满编基准存档**：`c:\Users\admin\IronTide\.validation\yuri4-two-speed-20261130-114119\prepare\end.itsave`（3v3，6 AI，345 单位，300 建筑，`yr_isleland`）
- **冻结 Meta**：`c:\Users\admin\IronTide\.validation\opt-20261130-1310\native-clean-1.5x\profile\CodexIronTideValidation\3v3\iron_tide_meta.json`

---

## 二、当前基线成绩（O146 冻结基线 & 低载参考 O134）

| 压测目录 | 模式 | FPS | Mean / P50 / P95 / P99 (ms) | 慢帧比例 | 物理步 / 模拟推进 | `otherCPU (meas/all)` | 备注 |
|---|---|---:|---|---:|---:|---:|---|
| `auto-w-after-o146-native-1.5x` | 原生 1.5× | **11.30** | 88.70 / 86.58 / **131.24** / **155.93** | 99.7% | 338 步 / 67.67s | 34.9% / 35.3% | `gp_self=59.452 ms/f`、`all_self=104.855 ms/f`（较 O140 **−9.56%**，省 `11.08 ms/f`）、0 错 |
| `auto-w-after-o146-rel-1.5x` | Release 1.5× | 12.40 | 80.87 / 70.42 / 167.53 / 334.35 | 94.6% | 350 步 / 69.97s | **58.9% / 59.9%** | 宿主机重度抢核窗，**严禁与 O134 低载窗跨载硬比**；0 错 |
| `auto-w-after-o146-rel-1.0x` | Release 1.0× | 19.93 | 50.21 / 52.68 / 86.99 / 114.00 | 86.8% | 431 步 / 57.57s | **40.4% / 40.4%** | 高载窗，不与低载窗硬比；0 错 |
| `auto-w-after-o134-rel-1.5x` | Release 1.5× (低载历史新高) | 26.27 | 38.15 / 40.74 / 67.70 / 95.10 | 58.2% | 448 步 / 89.63s | 16.7% / 17.7% | 同档低载参考 |
| `auto-w-after-o134-rel-1.0x` | Release 1.0× (低载历史新高) | 36.40 | 27.49 / 21.48 / 55.95 / 74.85 | 57.4% | 449 步 / 60.06s | 16.9% / 18.1% | 同档低载参考 |

- **已验证回归**：16 套官方无头回归（隔离 `test-proj`）**70,357 / 70,357 全绿（0 失败，零新增脚本报错）**。
- **待复验项**：
  1. 生产仓库 `iron_tide/scenes/battle.tscn` 整场景无头加载：本轮同步后复测时因并行会话正编辑 `scripts/warzone/realtime_sim.gd` 与 `scripts/world/allied_retail_script.gd` 导致 `game_data.gd` 级联编译受阻（日志已确证零一条错误来自本批同步文件），待并行会话收尾后补跑一次确证 `PROD_LOAD_ISO_EXIT=0 ERR_COUNT=0`。
  2. 宿主机干净低载窗 Release 双档复测 + 全画质有头 1× 60 FPS / 1.5× 30 FPS 正式验收（需先征得用户同意开有头窗口）。

---

## 三、O146 之后 Top 20 游戏自耗大热点（原生 1.5× 实测）

| 排名 | 函数 | Self (ms/f) | Incl (ms/f) | Calls/f |
|---:|---|---:|---:|---:|
| 1 | `Unit._physics_process` | 4.003 | 36.391 | 342.0 |
| 2 | `Building._process` | 1.388 | 7.700 | 300.4 |
| 3 | `Battle._draw_hp_overlay` | 1.303 | 3.876 | 1.0 |
| 4 | `Battle.actor_visible_to` | 1.238 | 1.549 | 501.9 |
| 5 | `Unit._fire_shot` | 1.169 | 2.238 | 2.7 |
| 6 | `FogOfWar.rebuild` | 1.085 | 8.197 | 0.5 |
| 7 | `Unit._slide_across_bridge_layers` | 0.769 | 1.456 | 66.1 |
| 8 | `Unit._sync_special_flags` | 0.756 | 0.779 | 421.4 |
| 9 | `Battle._update_depth_order` | 0.721 | 0.875 | 1.0 |
| 10 | `FogOfWar._publish_combat_sight` | 0.657 | 1.787 | 0.6 |
| 11 | `HeldSightLeases.expire` | 0.628 | 0.905 | 2.1 |
| 12 | `MiniMap._draw` | 0.622 | 1.122 | 0.3 |
| 13 | `Unit._refresh_target` | 0.591 | 3.467 | 107.9 |
| 14 | `FogOfWar.SightBatch.rasterize` | 0.590 | 1.074 | 1.0 |
| 15 | `AiUnitDispatch._begin` | 0.584 | 0.714 | 2.0 |
| 16 | `UnitSelectionOutline.capture` | 0.574 | 0.604 | 162.1 |
| 17 | `FogOfWar.VacatedScratch.raster_vacated` | 0.550 | 0.571 | 36.0 |
| 18 | `FogOfWar._apply_live_masks` | 0.493 | 0.503 | 0.5 |
| 19 | `Unit._traffic_collision_exceptions` | 0.492 | 0.631 | 66.2 |
| 20 | `Battle.actor_alive` | 0.478 | 0.478 | 1,223.0 |

*(注：原生采样中 `battle_call_counters.gd::enter`/`iterations` 仍显示 `1.39 ms/f`，是因为 `performance_soak.py` 非 `--frame-only` 模式主动开启 `owner != 0`；正常游玩与 Release `--frame-only` 下 O141 已全仓 28 脚本门控归零。)*

---

## 四、O147+ 优先方案：已查实的 4 类 String 大矿与 2 条避坑铁律

本轮末尾对 O146 Top 25 热点做了一次实测源码扫描（核心 4 文件 `unit.gd` / `battle.gd` / `building.gd` / `fog_of_war.gd` 共检出 **`166` 处 `side == "ally"`、`35` 处 `house_teams` 查表、`52` 处普通 `String` 传入 `StringName` 引擎 API、`190` 处 `str()`**），推荐第二十七批（`O147–O152`）按以下顺序逐项满编 ABBA 推进：

### 推荐第二十七批（`O147–O152`）候选清单
1. **O147（`side` / 队伍整数影子缓存 + 迷雾阵营槽位数组）**：
   - **现状**：`Battle.actor_visible_to`（502/f）、`Unit._physics_process`（342/f）、`Building._process`（300/f）、`Unit._refresh_target`（108/f）、`Battle._draw_hp_overlay`（645 实体/f）、`FogOfWar` 4 大热函数反复做 `side == "ally"`、`a_side == observer`、`house_teams.get(side)`、`ally_friends.has(u.side)`、`fog.visible_cells.get(observer)`。
   - **方案**：**完全保留 `side: String` 与存读档格式不变**，在 `Unit` / `Building` 的 `side` setter 自动维护 `_is_ally: bool` + `_team_id: int` + `_side_slot: int`（与 `BattleRequest` 队伍表版本同步，兼容心控变阵营）；`FogOfWar` 同步维护按 `_side_slot` 索引的 `visible_cells` 数组与直连 `ally_visible_cells: PackedByteArray`，把敌我判定与迷雾格查询压成单条整数比较 + 数组下标。
2. **O148（`passive` / `fire_stance` / `harvest_state` / `air_state` 整型影子化 + `uid/bid` 位掩码）**：
   - **现状**：`Unit._physics_process`（342/f）每帧执行 `var pid: String = str(passive.get("id", ""))` + 19 处 `unit_id` 比对；`Unit._refresh_target`（108/f）含 20 处 `unit_id` 比对 + 3 处 `fire_stance` 字符串比对；`Battle._update_depth_order` 含 4 处状态字符串比对（`"parked"` / `"rearming"` / `"unloading"` / `"inside"`）；`Building._process`（300/f）含 10 处 `building_id` 比对 + 4 处 `str()`。
   - **方案**：`passive` 变更时缓存 `_passive_flags: int`（消灭每帧 342 次字典查表与 `str()` 构造）；`fire_stance` / `harvest_state` / `air_state` 加 setter 维护整型枚举影子字段（存档不变）；高频特判 `unit_id` / `building_id` 在 `setup()` 合入 `_uid_flags: int` / `_bid_flags: int`。
3. **O149（引擎 `StringName` API 常量化 + `setup()` 静态 `data.get(...)` 预解析）**：
   - **现状**：核心 4 文件 52 处将普通 `"..."` 传给 `has_meta` / `get_meta` / `set_meta` / `is_in_group` / `has_group` / `get_node_or_null`（如 `get_node_or_null("ReaperMount")`、`has_group(...)`）；`Building._process`（27 处 `dict.get`）、`Unit._draw_ra2_sprite_uncached`（39 处）、`Unit._fire_shot`（39 处）含大量静态配置查表。
   - **方案**：全部热路径 meta/group/node 名提为 `const _NAME := &"..."`，并在 `setup()` 预解析高频不变的静态 `data` 字段。
4. **O150（`Unit._physics_process` 剩余 342/f 空分支 + `_sync_special_flags` 421/f 进一步削减）**：
   - 核查 `_physics_process` 首行每帧 342 次无条件调用 `_sync_special_flags()` 及 `_rock_update` / `_tick_buffs` / `decorate_tick` / `_tick_skills` 中的空转分支。
5. **O151（`FogOfWar` 含子 `8.20 ms/f` 深度优化）**：
   - 攻关 `FogOfWar.rebuild`（1.085 ms/f）、`SightBatch.rasterize` + `raster_disc`（1.061 ms/f）与 `HeldSightLeases.expire`（0.628 ms/f）。
6. **O152（`Building._process` 1.388 ms/f 与 `Battle.actor_alive` 1,223/f 上游内联）**：
   - 剖析 300 栋建筑每帧固定开销，并按真实调用链追 `Battle.actor_alive` 剩余 1,223/f 的热门调用方。

### String 优化两条避坑铁律
1. **严禁把 `special: Dictionary` 的 `String` 键改成 `int` 或 `StringName`**：`special` 直接参与 JSON 存读档且全仓上百脚本读写，改动会破坏存档与回归；其最优解始终是 `_special_flags` 位掩码 + 静态活跃集合 `_active_ids` 把热路径拦截在字典外。
2. **不动冷路径 UI / 日志 / 一次性 `setup()` 字符串**：只优化 Top 25 热循环，每项独立过满编 0 差异 ABBA，无净收益或反慢立刻判退还原。

---

## 五、生产同步差异备忘与已判退禁区

### 生产独有逻辑（同步时务必读生产锚点精准 `edit_file`，切勿盲覆盖）
- `scripts/world/battle.gd`：`_update_depth_order()` 保留 `production_exit_stage == "ramp"`、`overpass == null`、三阵营 `_war_factories`；`actor_visible_to()` 尾行保留 `or preload("res://scripts/units/tanya_operations.gd").detects(self,observer,actor)`。
- `scripts/units/unit.gd`：`_physics_process()` 保留 `or s.has("disk_drain_target")`；`_traffic_collision_exceptions()` 保留第三参数 `known_world = null`。
- `scripts/buildings/building.gd`：保留 `YAGRND` / `disk_drain_left` / `_actor_power_low()` / `bunkerable` / `_sync_garrison_room` / `bio_reactor`。

### 已判退禁区（严禁原样重做）
- `Battle._update_depth_order` 加 `z_index != new_z`（O67 `+1.0%`）
- `Unit._sync_special_flags` 用 GDScript `for k in s` 替代 C++ `ks != _special_keys_snap`（O92b `+57.8%`）
- `MiniMap._draw` 标量展开（O116 `+4.79%`）
- `Unit._refresh_target` 循环体拆标量（O117 `+2.57%`）
- `SightBatch.rasterize` 字典改 4 元 untyped Array（O121a `+31.37%`）
- `FogOfWar._apply_live_masks` 复用 `Image.set_data`（O121b `+0.47%`）
- `Battle._draw_hp_overlay` `if radius <= 32.0` 替代 `maxf`（O133-cull_loop `+13.01%`）
