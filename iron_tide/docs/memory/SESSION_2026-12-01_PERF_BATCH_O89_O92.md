# 开启 Auto W 主干优化第十七批（O89a–O91c，5 项合入 / 4 项判退）

> 日期：2026-12-01  
> 基准与隔离环境：`c:\Users\admin\IronTide\.validation\opt-20261130-1310\`（对比基线 `O88`，统一开启 Auto W `--include-auto-w`，核验 `auto_w_disabled=false`；测试进程关闭普通对局自动存档与远征定时检查点）  
> 测试档：6 房湖岛满编基准档（343 活单位 / 300 活建筑 / 5 AI）  
> 生产仓库同步状态：已同步至 `c:\Users\admin\IronTide\iron_tide\`（保留生产版 `production_exit.gd` 车厂出厂 rollout 逻辑、`unit.gd` 独有逻辑，未触碰 `scripts/warzone/`）

---

## 1. 本批合入与判退清单

### 1.1 已合入（5 项，零成本转移）

1. **O89a：`Unit._traffic_collision_exceptions` 切 64px 细网格与短路优化**
   - 改动文件：`scripts/world/battle_neighborhood.gd`、`scripts/units/unit.gd`
   - 机制：在 `BattleNeighborhood` 新增 `INV_TRAFFIC_CELL := 1.0 / TRAFFIC_CELL` 与 `nearby_traffic_units(origin, reach)` 查询 64px 细网格 `_traffic_buckets`（网格面积为 256px 粗网格的 1/16）；`_traffic_collision_exceptions` 切换为 `nearby_traffic_units`，并按 `friendly_unit_pair → near_deck → hollywood_on_deck`（附 `world.ground.overpass != null` 前置）短路执行。
   - 满编同进程 ABBA（322 活单位）：`22,411 → 18,195 µs`（**−18.8%**，`diffs = 0`）。

2. **O90a：`AirportDock.free_slot` 阵营桶单遍位掩码（及隔离版补齐 `from_art` 缓存）**
   - 改动文件：`scripts/buildings/airport_dock.gd`
   - 机制：原实现为每个机位（4 个）重复遍历全图 `battle.units`（4×343 = 1,372 次）；改为 1 遍遍历 `battle._units_for_side(building.side)`（约 50 单位）置位 `used |= (1 << sl)` 并满位提前返回；隔离版同步对齐生产版已有的 `_ground_offset_cache`/`_anchor_cache`。
   - 满编同进程 ABBA（32 座空指部）：`190,036 → 35,018 µs`（**−81.6%**，`diffs = 0`）。

3. **O90b：`ProductionExit.point` / `water_berth` 静态地形与水域泊位缓存 + 64px 动态单位判重**
   - 改动文件：`scripts/buildings/building.gd`、`scripts/buildings/production_exit.gd`
   - 机制：将 `Building._exit_position_clear` 拆为 `_exit_terrain_ok`（9 点越界/地形/水域静态检查）与 `_exit_units_clear`（切 `nearby_traffic_units` 64px 细网格动态单位判重）；`ProductionExit._static_exit_points` 在建筑 meta `_prod_exit_cache` 按 `(path_service.epoch, global_position, uid)` 缓存已通过 `_exit_terrain_ok` 的出兵点与水泊位列表（随建筑销毁自动释放），堵口复检跳过 180 步 `origin`、37×9 点 `is_blocked` 与 512 步 `in_water_world`。
   - 满编同进程 ABBA（38 座生产建筑）：`39,112 → 12,782 µs`（**−67.3%**，`diffs = 0`）。

4. **O91a：`RepairDock.candidates` 活跃维修追踪集**
   - 改动文件：`scripts/buildings/repair_dock.gd`、`scripts/units/unit.gd`
   - 机制：在 `world` 上按需种子化并维护 `_repair_tracked` 活跃维修单位字典，`Unit.repairing` setter 设为 `true` 与 `RepairDock.leave` 写入 `repair_exit_depot` 时调 `RepairDock.track(unit)` 登记，`candidates(world)` 仅遍历活跃维修单位并懒清理离场/失效项（满编档仅 `7 / 345` 单位）。
   - 满编同进程 ABBA：`10,811 → 637 µs`（**−94.1%**，`diffs = 0`）。

5. **O91c：`Unit._physics_process` `_refresh_weapon_derived` 稳态自校验快路**
   - 改动文件：`scripts/units/unit.gd`
   - 机制：新增 `_SF_WEAPON_MOD := 1 << 11`（复用 `_physics_process` 已有 `sf`，0 新增 `_sync_special_flags` 调用）与 `_simple_aa_derived` 布尔缓存；稳态下直接以目标空地属性查出目标武器字典，通过 `is_same(want_w, _last_wd_dict) and _last_wd_range == attack_range and _last_wd_cd == cooldown` 自校验跳过 `_refresh_weapon_derived()`。
   - 满编同进程 ABBA（57 个带防空武器单位）：`6,866 → 3,510 µs`（**−48.9%**，`diffs = 0`）。

### 1.2 已判退（4 项，均未合入或已彻底还原，严禁原样重做）

- **O89b**：`_slide_across_bridge_layers` 在 `test_move` 无碰撞时跳过 `move_and_slide()` 改为 `position += motion`（ABBA 坐标产生 `diffs = 1,542`，严格判退）。
- **O91b**：`Unit._weapon_for_target` 调 `_sync_special_flags()` 走 `_SF_WEAPON_MOD` 快路（实测触发 `+229/f` 额外 `_sync_special_flags` 调用，因满编单位 `special` 平均约 8.5 个键，`s.keys()` 分配把成本转移并放大，已彻底还原）。
- **O92a**：`FogOfWar._unit_vision_radius` 调 `_sync_special_flags()`（实测触发 `+183/f` 额外 `_sync_special_flags` 调用，导致 `_unit_vision_radius` 含子反慢 `+31.3%`，已彻底还原）。
- **O92b**：`_sync_special_flags` 用 GDScript `for k in snap: s.has(k)` 替换 C++ `s.keys() != snap`（满编实测单位 `special` 平均约 8.5 个键，GDScript 逐键循环反慢 `+57.8%`，严格判退）。

---

## 2. 回归验证结果

- 隔离工程 `test-proj/`（`IRON_TIDE_REPORT_DIR` 隔离输出）无头回归全绿：
  - `tests/fog_rules_regression.tscn`：`EXIT=0`
  - `tests/allied_abilities_regression.tscn`：`SELECTION checks=240 failed=0`，`EXIT=0`
  - `tests/passing_traffic_regression.tscn`：`EXIT=0`
- 顺手捕获并修复了 Godot 4 `get_meta(key, null)` 在键不存在时打印 C++ ERROR 的陷阱（统一改为 `has_meta()` 守卫），后续三场 30s 满编重采样均 **0 脚本错误、0 解析错误、0 meta 警告**。

---

## 3. 30 秒开启 Auto W 满编重采样对账（O88 → O92-clean）

### 3.1 原生函数采样（`1.5×`，`--native-profile --include-auto-w --host-cpu`）

| 指标 | 基线 O88 | 合入后 O92-clean | 变化 |
| --- | --- | --- | --- |
| 报错/警告数 | `0` | `0` | 持平 |
| `auto_w_disabled` | `False` | `False` | 一致 |
| 宿主机 `otherCPU` | `17.1%` | `18.5%` | +1.4pp（略逆风，分列披露） |
| 渲染帧数 / 物理步 / 模拟推进 | `313 f / 313 步 / 62.56s` | `318 f / 316 步 / 63.22s` | +1.6% / +1.0% |
| `logic_mean`（单步逻辑均耗） | `42.05 ms/step` | `41.27 ms/step` | **−1.9% (−0.78 ms)** |
| `gp_self`（玩法脚本自耗） | `62.28 ms/f` | `61.18 ms/f` | **−1.8% (−1.10 ms/f)** |
| `frame_mean` | `96.02 ms` | `94.62 ms` | **−1.5% (−1.40 ms)** |

**目标函数与维护函数调用量 / 自耗 / 含子明细（每渲染帧均值）**：

| 函数 | 调用/f（O88 → O92c） | 自耗 ms/f（O88 → O92c） | 含子 ms/f（O88 → O92c） |
| --- | --- | --- | --- |
| `Building._spawn_point` | `3.4 → 3.3` (−2.2%) | `0.002 → 0.002` (−16.1%) | `0.912 → 0.211` (**−76.9%**) |
| `ProductionExit.point` | `3.3 → 3.3` (−1.8%) | `0.007 → 0.003` (−52.9%) | `0.883 → 0.185` (**−79.1%**) |
| `ProductionExit.water_berth` | `1.1 → 0.1` (**−94.5%**) | `0.026 → 0.000` (−98.4%) | `0.479 → 0.003` (**−99.3%**) |
| `Building._exit_position_clear` | `45.3 → 0.4` (**−99.0%**) | `0.049 → 0.000` (−99.9%) | `0.264 → 0.004` (**−98.7%**) |
| `AirportDock.free_slot` | `2.0 → 2.0` (+0.0%) | `0.249 → 0.044` (**−82.5%**) | `0.251 → 0.047` (**−81.4%**) |
| `AirportDock.from_art` | `9.3 → 9.2` (−1.1%) | `0.064 → 0.039` (−38.3%) | `0.182 → 0.102` (**−43.9%**) |
| `Building._tick_unit_queue` | `7.1 → 7.0` (−1.0%) | `0.034 → 0.032` (−7.3%) | `2.638 → 1.910` (**−27.6%**) |
| `RepairDock.candidates` | `7.5 → 6.2` (−17.0%) | `0.184 → 0.016` (**−91.2%**) | `0.262 → 0.038` (**−85.5%**) |
| `RepairDock._queue_state` | `6.3 → 5.6` (−10.8%) | `0.037 → 0.035` (−5.6%) | `0.352 → 0.121` (**−65.6%**) |
| `RepairDock.tick` | `6.7 → 6.0` (−10.1%) | `0.038 → 0.035` (−6.0%) | `1.582 → 1.014` (**−35.9%**) |
| `Unit._refresh_weapon_derived` | `68.7 → 11.9` (**−82.6%**) | `0.039 → 0.033` (−15.4%) | `0.548 → 0.225` (**−58.9%**) |
| `Unit._active_weapon` | `162.4 → 104.6` (**−35.6%**) | `0.015 → 0.009` (−38.3%) | `0.632 → 0.441` (**−30.2%**) |
| `Unit._weapon_for_target` | `299.8 → 224.9` (**−25.0%**) | `0.179 → 0.132` (−26.5%) | `1.018 → 0.793` (**−22.1%**) |
| `Unit._traffic_collision_exceptions` | `77.7 → 70.8` (−8.9%) | `0.535 → 0.471` (**−11.9%**) | `0.893 → 0.739` (**−17.3%**) |
| `Unit._sync_special_flags`（维护核验） | `488.2 → 483.6` (−0.9%) | `0.734 → 0.759` (+3.5%) | `0.752 → 0.776` (+3.2%，零新增调用) |
| `RepairDock.track`（新增维护） | `0.0 → 0.0` | `0.000 → 0.000` | `0.000` |
| `nearby_traffic_units`（替代 `nearby`） | `0.0 → 18.6` | `0.000 → 0.036` | `0.069`（`nearby` 同步降 −0.085 ms/f） |

### 3.2 Release 无头 Frame-Only 双档摸底（`--release-template --frame-only --include-auto-w --host-cpu`）

| 档位 | 版本 | 报错 | FPS | P50 (ms) | P95 (ms) | P99 (ms) | 超预算慢帧 | 物理步 / 模拟推进 | `otherCPU` |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| **1.5×（主压力）** | O83 | 0 | `17.61` | `59.44` | `85.80` | `104.35` | `>33.33ms: 84.9%` | `442 步 / 88.47s` | `20.1%` |
| **1.5×（主压力）** | O88 | 0 | `21.13` | `50.36` | `78.54` | `96.65` | `>33.33ms: 72.6%` | `444 步 / 88.82s` | `18.2%` |
| **1.5×（主压力）** | **O92-clean** | **0** | **`20.23`** | **`52.49`** | **`82.41`** | **`100.38`** | **`>33.33ms: 76.0%`** | **`447 步 / 89.38s`** | **`19.9%`** |
| **1.0×** | O83 | 0 | `23.02` | `47.16` | `72.71` | `91.35` | `>16.67ms: 87.1%` | `450 步 / 60.02s` | `19.7%` |
| **1.0×** | O88 | 0 | `26.28` | `41.67` | `67.37` | `92.60` | `>16.67ms: 77.7%` | `447 步 / 59.75s` | `18.2%` |
| **1.0×** | **O92-clean** | **0** | **`26.13`** | **`42.06`** | **`66.13`** | **`85.19`** | **`>16.67ms: 79.5%`** | **`448 步 / 59.88s`** | **`20.1%`** |

- 宿主机 `otherCPU` 较 O88 略高 +1.7–1.9pp（不作跨负载绝对 FPS 硬比），与同 `otherCPU ≈ 20%` 档位（O83）相比双档均大幅领先，且 **1.0× P95 刷新开启 Auto W 全程历史新低至 `66.13 ms`**、**1.5× 实际物理步刷新新高至 `447` 步（模拟 `89.38s`）**。
- 尚未做干净宿主全画质有头双档（1× 60 FPS / 1.5× 30 FPS）正式验收。
