# 开启 Auto W 主干性能优化交接快照（断点：第十八批 O98 完成，待开第十九批 O99+）

> 日期：2026-12-01  
> 任务口径：尤复速度 4 基准节奏，开启 Auto W（`--include-auto-w`，核验 `auto_w_disabled=false`）主干热点滚动性能优化  
> 最终验收目标：同档全画质 **1× 持续 60 FPS（P95 ≤ 16.67 ms）**、**1.5× 持续 30 FPS（P95 ≤ 33.33 ms，主压力档）**；保留 15 Hz 物理目标、每渲染帧最多 1 物理步与插值，不降画质/不降频/不缩规模。

---

## 1. 当前精确状态与代码同步位置

- **已完成至第十八批（O17–O98 + AW1–AW3）**：所有达标候选均已同步合入**隔离源码**与**生产仓库**，无任何半成品改动或残留临时脚本。
  - 第十六批（O85 + O88-v2）：[SESSION_2026-11-30_PERF_BATCH_O85_O88.md](SESSION_2026-11-30_PERF_BATCH_O85_O88.md)
  - 第十七批（O89a–O91c，记 `O92-clean`）：[SESSION_2026-12-01_PERF_BATCH_O89_O92.md](SESSION_2026-12-01_PERF_BATCH_O89_O92.md)
  - 第十八批（O93 + O95–O98）：[SESSION_2026-12-01_PERF_BATCH_O93_O98.md](SESSION_2026-12-01_PERF_BATCH_O93_O98.md)
  - 总索引已更新：[PERFORMANCE.md](PERFORMANCE.md)
- **并行会话边界（严禁触碰）**：生产仓库存在外部会话并行改动（`scripts/warzone/`、`scripts/chronicles_tps/`、`assets/ra2/`、`tests/warzone_*` 等），严禁触碰；合入生产 `building.gd` / `unit.gd` / `production_exit.gd` / `fog_of_war.gd` / `minimap.gd` 前必先 `read_file` 核对精确上下文并完整保留生产独有逻辑（如 `building.gd` `YAGRND` / `disk_drain_left`、`unit.gd` `DISK` 3 处逻辑 / `production_exit_point` / `shoveling`、`production_exit.gd` rollout 动画、`minimap.gd` `campaign_radar_offline`）。
- **清洁度确认**：`c:\Users\admin\IronTide\.validation\opt-20261130-1310\test-proj\` 下无 `_tmp_*` 遗留脚本；无后台运行中的任务。

---

## 2. 核心实测进度（开启 Auto W，6 房湖岛满编 343 活单位 / 300 活建筑 / 5 AI）

### 2.1 Release 无头 Frame-Only 双档轨迹（0 报错，`auto_w_disabled=false`）
| 版本 | 1.5× FPS / P50 / P95 / 慢帧(>33.33ms) / 物理步 / `otherCPU` | 1.0× FPS / P50 / P95 / 慢帧(>16.67ms) / 物理步 / `otherCPU` |
| --- | --- | --- |
| O76 | `15.32` / `65.27` / `89.76` / `95.2%` / `434 步` / `30.1%` | `18.46` / `57.17` / `82.00` / `96.9%` / `446 步` / `32.9%` |
| O83 | `17.61` / `59.44` / `85.80` / `84.9%` / `442 步` / `20.1%` | `23.02` / `47.16` / `72.71` / `87.1%` / `450 步` / `19.7%` |
| **O88** | **`21.13`** / **`50.36`** / **`78.54`** / **`72.6%`** / `444 步` / `18.2%` | **`26.28`** / **`41.67`** / `67.37` / **`77.7%`** / `447 步` / `18.2%` |
| **O92-clean** | `20.23` / `52.49` / `82.41` / `76.0%` / **`447 步`** / `19.9%` | `26.13` / `42.06` / **`66.13`** / `79.5%` / `448 步` / `20.1%` |
| O98 *(高负载窗口)* | `13.19` / `72.54` / `122.57` / `95.2%` / `375 步` / **`44.6%`** | `14.80` / `65.94` / `98.97` / `99.5%` / `426 步` / **`42.6%`** |

> **口径提醒**：绝不跨 `otherCPU` 档位拿绝对 FPS 硬比；O98 压测期宿主机 `otherCPU` 骤升至 `42.6%–44.6%`（原生采样 `28.3%`，未改对照函数被动拉长 `+19%~32%`），下轮可在宿主机空闲时补测 O98 基线或直接以最新原生采样/ABBA 滚动推进。**尚未做干净宿主全画质有头双档（1× 60 FPS / 1.5× 30 FPS）正式验收（进入有头验收前必须先征求用户同意）。**

### 2.2 第十六至十八批实测核心工作量削减亮点（均为确定性实降且零成本转移）
- **O88-v2 队伍分桶空间索引**：`Building._acquire_target` 含子 **−62.6%**（自耗 **−80.1%**，98 塔候选 −98.4%）、`Unit._refresh_target` 含子 −7.2%、`Unit._crush_contacts` 自耗 −46.6%，维护侧仅 `+0.103 ms/f`（收益/维护比 15:1）。
- **O85 建筑动画预计算**：`Building._tick_anim_state` 含子 **−50.9%**，`_base_anim_state`/`_has_door_anim` 调用 **−95.9%**，`is_refinery` 含子 **−96.1%**。
- **O90a/b 生产出口与机场停机位**：`Building._spawn_point` 含子 **−76.9%**（`ProductionExit.water_berth` −99.3%、`_exit_position_clear` −98.7%、`AirportDock.free_slot` −81.4%、`_tick_unit_queue` −27.6%）。
- **O91a 维修追踪集**：`RepairDock.candidates` 含子 **−85.5%**（满编仅 `7/345` 活跃单位），`RepairDock.tick` 含子 **−35.9%**。
- **O91c 武器派生稳态跳过**：`Unit._refresh_weapon_derived` 调用 **−82.6%** / 含子 **−58.9%**，带动 `_active_weapon` 调用 −35.6%、`_weapon_for_target` 调用 −25.0%。
- **O89a 碰撞例外 64px 细网格**：`Unit._traffic_collision_exceptions` 含子 **−17.3%**。
- **O93 / O95 / O96 / O97 / O98（逆风实降）**：`MiniMap._refresh_ore_marks` 自耗 **−55.0%** / 含子 **−47.5%**（ABBA −97.7%）、`Building.broadcasts_superweapon` 调用 **−74.3%** / 含子 **−66.9%**、`SightBatch.raster_vacated_bytes` 逆风实降 **−19.8%**、`unit_shield_visual.sync` 调用 **−31.9%**、`Unit._sync_special_flags` 调用持平 `+0.0%` 确证零成本转移。

---

## 3. 隔离验证环境路径与标准运行口径

- **隔离目录**：`c:\Users\admin\IronTide\.validation\opt-20261130-1310\`
  - 隔离源码：`source/`（与生产同步至 O98）
  - 回归/ABBA 联接工程：`test-proj/`（临时 ABBA 脚本放 `test-proj/` 根目录并配 `.tscn` 加载 `BattleSaves.load_into_scene("slot1")`，设 `$env:IRON_SAVE` 指向满编档，跑完立删）
  - 压测脚本：`performance_soak.py`
  - 满编基准档：`c:\Users\admin\IronTide\.validation\yuri4-two-speed-20261130-114119\prepare\end.itsave`
  - 冻结 meta：`c:\Users\admin\IronTide\.validation\opt-20261130-1310\native-clean-1.5x\profile\CodexIronTideValidation\3v3\iron_tide_meta.json`
- **工具路径**：
  - Python 3.12：`%LOCALAPPDATA%\Programs\Python\Python312\python.exe`
  - Godot Console（回归/ABBA）：`%LOCALAPPDATA%\Programs\Godot\Godot_v4.7.2-stable_win64_console.exe`
  - Godot Debug（`--native-profile`）：`%LOCALAPPDATA%\Programs\Godot\Godot_v4.7.2-stable_win64.exe`
  - Release 运行时：`c:\Users\admin\IronTide\iron_tide\IronTideRuntime.exe`（配 `--release-template`）
- **关键坑点**：
  1. 跑官方回归 `test-proj/tests/*.tscn` 时必设 `$env:IRON_TIDE_REPORT_DIR = <目录>`，且不传 `--user-data-dir`；日常轻量必跑：`fog_rules_regression`、`allied_abilities_regression`、`passing_traffic_regression`（`friendly_infantry_traffic_regression` 与 `traffic_regression` 含数千帧实时物理步，默认速度会超 120s）。
  2. Godot 4 中 `get_meta(key, null)` 在键不存在时会刷 C++ `ERROR`，一律用 `has_meta(key)` 守卫。
  3. **严禁新增 `Unit._sync_special_flags()` 调用**：满编档单位 `special` 平均约 **8.5 个键**，`s.keys()` 分配每次耗时 ~1.35 µs；高频只读消费方一律只读 `u._special_keys_snap.size() == s.size() and (u._special_flags & MASK) == 0`，绝不再增调 `_sync_special_flags()`！
  4. 三场 30 秒压测必须**严格串行**且 `NotificationTimeoutSeconds: 90`；禁止静默死等，严守 3 分钟超时铁律。

---

## 4. 近期已判退方案清单（严禁原样重做）

除历史判退项（O2/O15/O22/O24a/O25a/O26-old/O37/O43-unit/O52/O57b/O61a/O61b/O64-old/O66-old/O67-old/O70/O73b/O75/O75b/O77-old/O79-old/O83b）外，本轮新增判退：
- **O84**：`Building._acquire_target` 仅去 `_valid_weapon_target` 反射（+0.2%，已被 O88-v2 解决）。
- **O86**：`Battle._update_depth_order` 强类型+位掩码（+1.1%）。
- **O87**：`PathService.in_water` `bridge_flags.is_empty()` 快路（+45.6%，高桥图 0 命中）。
- **O88-v1**：按 6 `side` 拆桶（单位侧每格查 3 字典反慢 +47.7%，已由 O88-v2 按 Team 分桶替代）。
- **O89b**：`_slide_across_bridge_layers` `test_move` 无碰撞跳过 `move_and_slide`（坐标 `diffs=1,542`）。
- **O91b / O92a**：在 `_weapon_for_target` / `_unit_vision_radius` 增调 `_sync_special_flags()`（转移 `+405/f` 调用导致 `+0.465 ms/f` 负优化，已还原）。
- **O92b**：`_sync_special_flags()` 改 GDScript `for k in snap: s.has(k)`（因平均 8.5 键反慢 `+57.8%`）。
- **O94**：`_publish_combat_sight` 内联敌方可见性快路（仅 −1.1%，绝大多数敌方已被既有 `in_fog` 快路拦掉）。

---

## 5. 下一会话（第十九批 O99+）优先切入点

按 `auto-w-after-o92c-native-1.5x`（低干扰窗口）与 `o98` Top 热点排序：
1. **`Unit._refresh_target`（`3.624 ms/f`, `108/f`）**：其中仅 `13.1/f` 走 `target_contacts_opponents`，排查其余 ~95 次/帧去向（`allow_scan` 早退 vs `get_tree().get_nodes_in_group(group)` 退化 vs 循环内 `_weapon_domain_valid` `1.778 ms/f`）。
2. **`Unit._physics_process` 自身（`3.270 ms/f`, `342.5/f`）** + **`progression_expansion.tick`（`2.136 ms/f`）** + **`Unit._tick_skills`（`1.684 ms/f`）**：重点拆解 343 活单位每物理帧必经主干代码，继续压缩自耗与热路径子调用。
3. **`Battle._draw_hp_overlay`（`4.117 ms/f`, `self=1.174 ms/f`）** + **`Unit.buff_entries`（`0.755 ms/f`）** + **`unit_status.draw_world`（`1.003 ms/f`）**：排查血条与状态图标绘制的重复计算（如 `unit_status.world_icons` 帧节流/零分配、`ShieldReadout` 对无盾 `progression_v1` 单位的精简）。
4. **`FogOfWar.rebuild` 剩余大头（`9.002 ms/f`）**：`SightBatch.rasterize`（`1.229`）静止单位合并遮罩层、`_apply_live_masks`（`0.526`）复用 `Image`、`held_sight_leases.expire`（`0.854`）剖析与 `_publish_combat_sight`（`1.813`）建筑记忆同步。
5. **`HouseAI.run_decisions` + `Building._process`（`7.887 ms/f`）**：`Building._tick_unit_queue` 剩余 `1.910 ms/f`（`unit_prereqs_ok` `0.495`、`production_work_rate` `0.221`、`ai_production_full` `0.206`）、`Battle.ai_living_count`（`0.464`）。
