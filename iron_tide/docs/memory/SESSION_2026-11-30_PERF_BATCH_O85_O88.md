# 开启 Auto W 主干优化第十六批（O85 + O88-v2，2 项合入 / 4 项判退）

> 日期：2026-12-01  
> 基准与隔离环境：`c:\Users\admin\IronTide\.validation\opt-20261130-1310\`（对比基线 `O83`，统一开启 Auto W `--include-auto-w`，核验 `auto_w_disabled=false`；测试进程关闭普通对局自动存档与远征定时检查点）  
> 测试档：6 房湖岛满编基准档（343 活单位 / 300 活建筑 / 5 AI）  
> 生产仓库同步状态：已同步至 `c:\Users\admin\IronTide\iron_tide\`（保留生产独有 `YAGRND` 特殊动画逻辑与单位 `DISK` 逻辑，未触碰 `scripts/warzone/`）

---

## 1. 本批合入与判退清单

### 1.1 已合入（2 项）

1. **O85：`Building._tick_anim_state` 预计算动画标志与 `is_refinery` 布尔缓存**
   - 改动文件：`scripts/buildings/building.gd`
   - 机制：
     - 在 `_ra2_anim` setter 中一次预计算 `_anim_has_special`、`_anim_has_door` 与 `_anim_default_state`（`"active"` / `"idle"` / `"none"`）；
     - 在 `setup()` 中一次初始化 `_is_refinery`，`is_refinery()` 直接返回布尔缓存，消除每帧重复 `(data.get("tags", []) as Array).has("refinery")`；
     - `play_special()` 与 `_tick_anim_state()` 统一查静态常量字典 `REPAIR_ARM_BUILDINGS`，门动画仅在 `_anim_has_door and (_exit_anim_left > 0.0 or not production.is_empty())` 时才进入 `_door_fraction()`；
     - `_exit_anim_left > 0.0` 守卫避免空闲建筑无意义 `maxf()` 赋值。
   - 满编同进程 ABBA（160 栋动画建筑）：`35,251 → 20,527 µs`（**−41.8%**，`diffs = 0`）。

2. **O88-v2：`BattleNeighborhood` 按队伍 Team 分桶空间索引（双队单字典零循环特化 + 同格零维护开销）**
   - 改动文件：`scripts/world/battle_neighborhood.gd`、`scripts/buildings/building.gd`、`scripts/units/unit.gd`
   - 根因定位：3v3 满编档中，98 座防御塔扫描 `neighborhood.nearby()` 返回的 71,740 个候选中 **98.6% 为友军**，超过 55% 耗时消耗在 `e.is_in_group(group)` 过滤友军；289 活作战单位的 `target_contacts()` 候选中 **95.4% 为友军**。此前按 6 个 `side` 拆桶（O88-v1）因单位每格需查 3 个敌方阵营字典反而倒退 +47.7%；改为按 **Team 队伍** 合并分桶后，3v3 / 1v1 均严格只有 2 个交战队伍桶（非交战 `neutral` 阵营不入队桶），查询对手退化为单字典 1 次查找、无额外内层循环。
   - 机制与严密同步：
     - 新增 `team_buckets`、`team_unit_buckets`、`team_structure_buckets`、`actor_team` 与 `_team_sig` / `_team_synced`；
     - 提供 `nearby_opponents(point, reach, observer, units_only := false)` 与 `target_contacts_opponents(point, unit_reach, structure_reach, observer)`（2 队单字典特化 + 3+ 队 FFA 兼容 + 超全图/非有限半径兜底，使用 `INV_CELL := 1.0 / CELL` 精确 2 次幂乘法与平方乘法代替 `pow(..., 2.0)`）；
     - 维护端零同格惩罚：单位同 256px 格内移动不触碰队桶；仅跨 256px 格、移除、或发生心控/占领换阵营（`Unit.side` / `Building.side` setter 调 `relocate_team(self)`）时更新队桶；每次对手查询前 `_ensure_team_sync()` 校验 `_team_sig == BattleRequest.house_teams`，中途动态篡改队伍自动重建；
     - 接入 `Building._acquire_target`、`Unit._refresh_target`（`local_search` 分支）与 `Unit._crush_contacts`，保留原 `e.is_in_group(group)` 兜底校验与 `is_greater_than(e)` 顺序无关平局决胜。
   - 满编同进程 ABBA：
     - 98 座防御塔 `_acquire_target`：候选数 `7,174 → 115`（**−98.4%**），耗时 `141,214 → 53,010 µs`（**−62.5%**，`diffs = 0`）；
     - 289 活作战单位 `target_contacts + is_in_group`：候选数 `15,027 → 686`（**−95.4%**），耗时 `158,915 → 59,129 µs`（**−62.8%**，`diffs = 0`）。

### 1.2 已判退（4 项，均未合入、严禁原样重做）

- **O84**：`Building._acquire_target` 仅去 `_valid_weapon_target` 反射（ABBA `+0.2%`，真正瓶颈是 98.6% 友军过滤，已被 O88-v2 解决）。
- **O86**：`Battle._update_depth_order` 强类型 + 位掩码（ABBA `+1.1%`）。
- **O87**：`PathService.in_water` 内联 `bridge_flags.is_empty()` 快路（ABBA `+45.6%`，湖岛高桥地图快路 0 命中）。
- **O88-v1**：按 6 个 `side` 拆桶（单位侧每格查 3 字典反慢 `+47.7%`，已升级为 O88-v2 按 Team 分桶）。

---

## 2. 回归验证结果

在隔离工程 `test-proj/`（`IRON_TIDE_REPORT_DIR` 隔离输出）无头实测：
- `tests/fog_rules_regression.tscn`：`EXIT=0`（通过）
- `tests/allied_abilities_regression.tscn`：`SELECTION checks=240 failed=0`，`EXIT=0`（通过）
- `tests/passing_traffic_regression.tscn`：`EXIT=0`（通过）
- 注：`friendly_infantry_traffic_regression.tscn` 默认 15Hz 含 6,120 物理帧实时运行超 120s 提醒上限未跑完；三场 30s 满编实战压测（开启 Auto W，含全部动态交战与寻敌）均 **0 脚本报错、0 解析错误**。

---

## 3. 30 秒开启 Auto W 满编重采样对账（O83 → O88）

### 3.1 原生函数采样（`1.5×`，`--native-profile --include-auto-w --host-cpu`）

| 指标 | 基线 O83 | 合入后 O88 | 变化 |
| --- | --- | --- | --- |
| 脚本/解析错误数 | `0` | `0` | 持平 |
| `auto_w_disabled` | `False` | `False` | 一致 |
| 宿主机 `otherCPU` | `20.7%` | `17.1%` | −3.6pp（分列披露） |
| 渲染帧数 / 物理步 / 模拟推进 | `309 f / 308 步 / 61.68s` | `313 f / 313 步 / 62.56s` | +1.3% / +1.6% |
| `logic_mean`（单步逻辑均耗） | `42.39 ms/step` | `42.05 ms/step` | −0.8% |
| `gp_self`（玩法脚本自耗） | `61.49 ms/f` | `62.28 ms/f` | +1.3%（含 O88 维护与采样波动） |

**目标函数调用量 / 自耗 / 含子明细（每渲染帧均值）**：

| 函数 | 调用/f（O83 → O88） | 自耗 ms/f（O83 → O88） | 含子 ms/f（O83 → O88） |
| --- | --- | --- | --- |
| `Building._acquire_target` | `51.0 → 50.4` (−1.2%) | `0.333 → 0.066` (**−80.1%**) | `1.959 → 0.733` (**−62.6%**) |
| `Building._tick_anim_state` | `160.4 → 160.4` (−0.1%) | `0.125 → 0.086` (**−31.7%**) | `1.025 → 0.504` (**−50.9%**) |
| `Building._base_anim_state` | `159.5 → 6.6` (**−95.9%**) | `0.024 → 0.002` (−91.3%) | `0.347 → 0.064` (**−81.7%**) |
| `Building._has_door_anim` | `159.5 → 6.6` (**−95.9%**) | `0.028 → 0.001` (−95.2%) | `0.084 → 0.006` (**−93.2%**) |
| `Building.is_refinery` | `286.5 → 125.6` (**−56.2%**) | `0.075 → 0.010` (−86.1%) | `0.269 → 0.010` (**−96.1%**) |
| `Unit._refresh_target` | `108.1 → 110.6` (+2.3%) | `0.646 → 0.577` (**−10.7%**) | `4.151 → 3.853` (**−7.2%**) |
| `Unit._crush_contacts` | `23.9 → 25.3` (+6.1%) | `0.061 → 0.032` (**−46.6%**) | `0.283 → 0.240` (**−15.1%**) |

**单列 `BattleNeighborhood` 查询替换与新增维护开销**：
- 查询侧替换：`nearby`（`1.119 → 0.453 ms/f`）+ `target_contacts`（`0.273 → 0.000 ms/f`）合计 `1.392 ms/f` → 新 `nearby`（`0.453`）+ `nearby_opponents`（`0.581`）+ `target_contacts_opponents`（`0.208`）合计 `1.242 ms/f`（**查询侧含子本身反降 −0.150 ms/f**）。
- 新增维护成本：`relocate` 含子 `0.169 → 0.238`（`+0.069 ms/f`）、`remove` 含子 `0.041 → 0.075`（`+0.034 ms/f`）、`relocate_team` `0.000 ms/f`，维护侧合计 **`+0.103 ms/f`**（含 `_ensure_team_sync` `0.060 ms/f` 与 `_team_key` `0.038 ms/f`）；全文件 `battle_neighborhood.gd` 总自耗 `0.919 → 1.087 ms/f`（`+0.168 ms/f`）。
- 净收益核对：下游仅 `_acquire_target` + `_refresh_target` + `_crush_contacts` 含子合计实省 **−1.567 ms/f**，O85 `_tick_anim_state` 含子实省 **−0.521 ms/f**，净收益远超新增维护成本（约 **15:1**）。

### 3.2 Release 无头 Frame-Only 双档摸底（`--release-template --frame-only --include-auto-w --host-cpu`）

| 档位 | 版本 | 报错 | FPS | P50 (ms) | P95 (ms) | P99 (ms) | 超预算慢帧 | 物理步 / 模拟推进 | `otherCPU` |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| **1.5×（主压力）** | O83 | 0 | `17.61` | `59.44` | `85.80` | `104.35` | `>33.33ms: 449/529 (84.9%)` | `442 步 / 88.47s` | `20.1%` |
| **1.5×（主压力）** | **O88** | **0** | **`21.13`** | **`50.36`** | **`78.54`** | **`96.65`** | **`>33.33ms: 460/634 (72.6%)`** | **`444 步 / 88.82s`** | **`18.2%`** |
| **1.0×** | O83 | 0 | `23.02` | `47.16` | `72.71` | `91.35` | `>16.67ms: 602/691 (87.1%)` | `450 步 / 60.02s` | `19.7%` |
| **1.0×** | **O88** | **0** | **`26.28`** | **`41.67`** | **`67.37`** | **`92.60`** | **`>16.67ms: 613/789 (77.7%)`** | **`447 步 / 59.75s`** | **`18.2%`** |

- 双档在相近宿主机背景负载（`otherCPU` 差 1.5–1.9pp）下均刷新开启 Auto W 全程历史新高：1.5× 首破 **21 FPS**、P95 首破 **80 ms**（`78.54 ms`）、`>33.33ms` 慢帧占比直降 **12.3pp**；1.0× 首破 **26 FPS**、P95 降至 **67.37 ms**。
- 尚未做干净宿主全画质有头双档（1× 60 FPS / 1.5× 30 FPS）正式验收。

---

## 4. 下一步主要剩余热点线索（供第十七批 O89+ 推进）

1. `Unit._refresh_target`（`3.853 ms/f`，`110.6/f`）中仅 `13.1/f` 命中 `target_contacts_opponents`，排查其余 ~97 次/帧是否因 `outer_limit >= map_size` 或 `retaliator` 或 `unit_id` 绕过局部空间检索。
2. `FogOfWar.rebuild`（含子 `9.378 ms/f`：`_publish_combat_sight` `1.830`、`_hold_vacated_scouts` `1.732`、`SightBatch.rasterize` `1.365`、`held_sight_leases.expire` `0.899`）。
3. `Building._process`（含子 `8.460 ms/f`：`_tick_unit_queue`、`RepairDock.tick`、`unit_prereqs_ok`）。
4. `Unit._slide_across_bridge_layers`（`1.659 ms/f`）+ `_traffic_collision_exceptions`（`0.893 ms/f`）。
5. `MiniMap._draw`（`1.315 ms/f`）+ `Battle._draw_hp_overlay`（`4.099 ms/f`）+ `Battle.actor_visible_to`（`1.917 ms/f`）。
