# 开启 Auto W 战场主干性能优化第二十一批（O112–O115）

- **日期**：2026-12-01
- **适用版本**：`v0.36`（`iron_tide/project.godot`，保持不变）
- **基准口径**：尤复速度 4（30 规则刻/秒）、开启 Auto W（`--include-auto-w`，`auto_w_disabled=false`）、15 Hz 物理上限（每渲染帧最多 1 物理步 + 插值）、全画质与 345 单位满编规模不变、隔离测试进程关闭普通对局自动存档与远征定时检查点。
- **验收目标**：1× 持续 60 FPS（P95 ≤ 16.67 ms）、1.5× 持续 30 FPS（P95 ≤ 33.33 ms，主压力档）。

---

## 一、合入改动（4 项，全 0 差异、双向同步隔离与生产仓库）

### 1. O112：2× 细节页绘制、RA2 贴图辅助与单位精灵热路径（`shp_detail.gd`、`ra2_art.gd`、`unit.gd`）
- **`ShpDetail`**（`scripts/core/shp_detail.gd`）：
  - `manifest()` 为每个有效页条目预存 `entry.page_file` 字符串，消除绘制时 `detail.pages[page_idx].file` 二级查找；
  - `draw()` 新增可选 `known_detail` 透传、改用单次 `canvas.get_meta(META_TEX, false)` / `get_meta(META_PREV, false)` 哨兵查表（1 次 C++ `get_meta` 替代 `has_meta` + `get_meta` 2 次）及 `entry.get("uv_rect")` 单次查表。
  - 满编 479 细节样本同进程 ABBA（12 轮）：**`−10.48%`**（`348,855 → 312,305 us`，`diffs=0`）。
- **`RA2Art`**（`scripts/core/ra2_art.gd`）：
  - `begin_detail_draw()` 改用 `ShpDetail.META_TEX` / `META_PREV` `StringName` 常量 + 单次 `get_meta(..., false)` + 双空字典跳过交换（645 画布 ABBA：**`−2.45%`**）；
  - `draw_sprite()` 单次 `art_data.get("detail")` 并直传 `known_detail`；
  - `sprite_grade()` 增字典级 `_grade` 缓存；`span_anchor()`、`visible_sprite_rect()` 消除 `get(..., [])` 与 `get_or_add(..., {})` 每次调用产生的临时堆分配（645 贴图 ABBA：**`−14.00%`**，`diffs=0`）。
- **`Unit`**（`scripts/units/unit.gd`）：
  - `_draw_ra2_sprite_uncached()` 静态化 9 组常量集合/空数组（消灭每次绘制 6–7 处临时 Array 分配与 `str(kind)` 转换）、`sp_has` 短路 12 处 `special` 查询、`_is_underwater_type` 短路 `NavalContact.dive_fraction`、`CloakVisual._active_ids` 短路 `Ra3Mirage.CloakVisual.opacity`、合并 `body_rect` 并向 `draw_body_sprite()` 透传 `known_missile_pitch`（生产仓库同步时完整保留 `has_slope_pose()`）。

### 2. O113：履带采样静止早退与合批裁剪优化（`vehicle_tracks.gd`）
- **`VehicleTracks.sample()`**：
  - 新增 `TRACKED_SET` 常量字典、`StringName` 键常量 `_META_POS/_META_HEAD/_META_REM/_META_CHEV` 与 `_battle_layers` 节点缓存；
  - 对位置未变（`prev_raw == current`）、无余量（`track_remainder == 0.0`）且无 `chevron_stop` 的静止履带车，仅在车体转向时更新 `_META_HEAD` 后直接 `return`（与死亡/隐身/不可见及静止分支行为 100% 逐位一致），免除 `MetaProgress.cosmetic_style`、`actor_visible_to` 与 `AlliedAbilities.concealed` 调用；
  - 23 辆满编履带车（75% 静止 / 25% 移动）同进程 ABBA：**`−50.91%`**（`108,045 → 53,044 us`，`diffs=0`）。
- **`VehicleTracks._refresh_batches()`**：
  - 将 `is_instance_valid(world)` 外提至循环前，直取 `mm0/mm1/mm2` 引用并内联 `fog.visible_cells["ally"]`（注：专项回归阶段捕获并修正了 `FogOfWar` 仅具 `width` 无 `height` 的属性访问，改用正方形 `fog_w` 与 `ally_cells.size()` 双边界校验）；
  - 800 履带印同进程 ABBA：**`−34.18%`**（`152,193 → 100,173 us`，`diffs=0`）。

### 3. O114：AI 战力筛选缓存与调度队列强类型化（`unit.gd`、`skirmish_tactics.gd`、`ai_unit_dispatch.gd`）
- **`Unit.deploy_building_id()` & `SkirmishTactics.fighter()`**：
  - `Unit.deploy_building_id()` 新增 `_source_deploy_bid_cache` 按 `unit_id` 缓存 `GameData.ra2_source_units` 的 `DeploysInto` 解析结果；
  - `SkirmishTactics.fighter()` 强类型化 `u: Unit`、单键 `progression_v1` 跳过 6 项 `special` 键查表，对常规单武器未部署非精英单位直检 `u.weapon["damage"]` 免调 `_active_weapon()`；
  - 345 满编单位同进程 ABBA：**`−22.41%`**（`181,835 → 141,090 us`，`diffs=0`）。
- **`AiUnitDispatch`**（`scripts/world/ai_unit_dispatch.gd`）：
  - `_begin()` 增加空队列早退、循环内强类型 `u: Unit`、内联 `BattleRequest.house_teams` 替代每条跨脚本调 `BattleRequest.is_ai_house()`（满编拥塞队列 ABBA：**`−17.25%`**，`54,865 → 45,399 us`，`diffs=0`）；
  - `pump()` / `defer_job()` / `cancel_order()` 消除 `admitted.keys()` 数组拷贝与 `get(..., {})` / `get_or_add("jobs", {})` 临时空字典堆分配。

### 4. O115：`LocalTraffic` 候选缓存与避让几何优化（`local_traffic.gd`）
- `_query_watch` 强类型化为 `Array[Unit]`；`_can_reuse_candidates()` 强类型遍历与标量距离判断（200 载具同进程 ABBA：**`−17.71%`**，`144,229 → 118,688 us`，`diffs=0`）；
- `_rebuild_candidates()` 标量距离与局部 `n_near` 计数（ABBA：**`−11.57%`**，`248,584 → 219,813 us`，`diffs=0`）；
- `_exact_avoidance_contacts()` 在 `rank_candidates` 路径跳过 `[nearby]` 初始分配、内联 `BattleRequest.house_teams`、非车道检测路径在距离淘汰时跳过 `dot`/`cross` 与 `Vector2` 构造（ABBA：**`−4.52%`**，`130,055 → 124,176 us`，`diffs=0`）；
- `tick_congestion()` 空 `special` 字典短路。

---

## 二、严格判退项（均已完整还原，未合入）

| 候选 | 目标 | 同进程 ABBA 结果 | 判退原因 |
| :--- | :--- | :--- | :--- |
| O115-blocker | `LocalTraffic._congestion_blocker_ahead` | **`+17.45%`**（`diffs=0`） | 多数单位 `contacts` 极少且在点积前淘汰，提前查 `BattleRequest.house_teams` 与拆标量引入净开销 |
| O116 | `MiniMap._draw` 视野直通与标量投影 | **`+4.79%`**（`diffs=0`） | GDScript 标量展开 6 次乘加慢于 C++ `Transform2D * Vector2` 内置算子，且额外守卫分支带来净成本 |
| O117 | `Unit._refresh_target` 循环体拆标量与 `StringName` | **`+2.57%`**（`diffs=0`） | GDScript 标量距离慢于 C++ `Vector2.distance_squared_to()`，抵消 `StringName(group)` 收益 |

---

## 三、回归与加载验证

- **隔离工程 10 套官方无头回归（`reg-o115`）**：共 **4,395 / 4,395 项通过（0 失败，`EXIT=0`）**
  - 8 套核心回归（`4,304 / 4,304`）：`fog_rules_regression` (582)、`fog_expiry_equivalence_regression` (714)、`fog_hold_equivalence_regression` (300)、`allied_abilities_regression` (240)、`passing_traffic_regression` (872)、`ai_wall_clearance_regression` (104)、`wall_fire_regression` (68)、`wall_regression` (1,424)
  - 2 套本轮专项回归（`91 / 91`）：`ai_dispatch_regression` (29)、`skirmish_tactics_regression` (62)
  - 另核对 `vehicle_tracks_regression`：修复 `fog.height` → `fog.width` 后 `0 SCRIPT ERROR`，与原版 `HEAD` 在无头模式下 31/31 逐条结果完全一致（8 条 MultiMesh GPU 读回断言为无头模式固有行为）。
- **生产仓库无头加载校验**：带 Autoload 加载 `res://scenes/battle.tscn` 确证 **`PROD_LOAD_EXIT=0`**、零编译/运行错误。

---

## 四、30s 开启 Auto W 满编重采样与双档压测对账

### 1. 原生 1.5× 函数级对账（`auto-w-after-o115-native-1.5x` vs `auto-w-after-o111-native-1.5x`）
- 运行核验：`exit=0`、`errs=0`、`auto_w_disabled=false`、`frames: 269 → 305`、`steps: 269 → 303`、`sim: 53.79s → 60.52s`。
- **宿主机负载校准**：本场 `otherCPU(meas)` 为 `22.1%`（O111 为 `36.6%`，低 `14.5pp`），未改标尺函数 `FogOfWar.rebuild` 单次含子变化 **`−12.8%`**（`19,918.5 → 17,360.7 us`）。下列目标函数的确定性调用量削减与单次含子超额降幅均显著超过标尺基线：

| 函数 | 调用量/帧（O111 → O115） | 每帧含子 ms/f（O111 → O115） | 单次含子 μs（O111 → O115） |
| :--- | :---: | :---: | :---: |
| `NavalContact.dive_fraction` | `41.8 → 0.0`（**−99.9%**） | `0.030 → 0.000`（**−99.8%**） | — |
| `RA2Art.sprite_grade` | `43.7 → 40.5`（−7.3%） | `0.059 → 0.013`（**−77.6%**） | `1.3 → 0.3`（**−75.9%**） |
| `Unit.deploy_building_id` | `46.1 → 49.8`（+7.9%） | `0.077 → 0.037`（**−52.3%**） | `1.7 → 0.7`（**−55.8%**） |
| `VehicleTracks.sample` | `21.7 → 20.5`（−5.4%） | `0.785 → 0.337`（**−57.1%**） | `36.2 → 16.4`（**−54.6%**） |
| `VehicleTracks._refresh_batches` | `0.3 → 0.3`（0.0%） | `0.269 → 0.186`（**−30.8%**） | `964.3 → 667.4`（**−30.8%**） |
| `BattleRequest.is_ai_house` | `845.7 → 634.3`（**−25.0%**） | `0.206 → 0.153`（**−25.5%**） | `0.2 → 0.2`（−0.7%） |
| `Unit._draw_ra2_sprite_uncached` | `41.8 → 38.5`（−7.7%） | `3.096 → 2.288`（**−26.1%**） | `74.1 → 59.4`（**−19.9%**） |
| `ShpDetail.draw` | `186.2 → 183.5`（−1.4%） | `1.907 → 1.559`（**−18.2%**） | `10.2 → 8.5`（**−17.0%**） |
| `SkirmishTactics.fighter` | `325.2 → 339.6`（+4.4%） | `0.536 → 0.468`（−12.7%） | `1.6 → 1.4`（**−16.4%**） |
| `AiUnitDispatch._begin` | `2.0 → 2.0`（−0.3%） | `0.883 → 0.737`（**−16.6%**） | `441.7 → 369.6`（**−16.3%**） |
| `LocalTraffic._can_reuse_candidates` | `43.4 → 42.1`（−2.9%） | `0.494 → 0.404`（**−18.2%**） | `11.4 → 9.6`（**−15.7%**） |
| `Unit._sync_special_flags`（转移校验） | `464.5 → 463.9`（**−0.1%**） | `0.916 → 0.791`（−13.7%） | `2.0 → 1.7`（−13.6%） |

### 2. Release 无头 Frame-Only 双档实测（`auto_w_disabled=false`，0 报错）
> 注：本轮测量窗宿主机 `otherCPU(meas)` 为 `23.0%–23.4%`，低于 O111 高负载区（`43.1%`），严禁将跨宿主负载档位的绝对 FPS/P95 变化直接等同于本轮净收益；以下单列本轮实测值与实际物理步/模拟推进供后续同档对照：

| 档位 | 目录 | 窗口 / 帧数 | FPS | P50 | P95 | P99 | 超预算慢帧 | 实际物理步 | 模拟推进 | 宿主 `otherCPU(meas/all)` |
| :--- | :--- | :---: | :---: | :---: | :---: | :---: | :---: | :---: | :---: | :---: |
| **1.5×（主压力档）** | `auto-w-after-o115-rel-1.5x` | `30.05s / 572` | `19.03` | `55.70 ms` | `78.34 ms` | `102.04 ms` | `456 / 572 (79.7%)`（>33.33ms） | `446` 步 | `89.31 s` | `23.0% / 24.0%` |
| **1.0×** | `auto-w-after-o115-rel-1.0x` | `30.02s / 792` | `26.38` | `41.92 ms` | `67.31 ms` | `87.81 ms` | `614 / 792 (77.5%)`（>16.67ms） | `448` 步 | `59.89 s` | `23.4% / 24.2%` |

- **验收状态**：尚未达到最终验收标准（1.5× 持续 30 FPS / P95 ≤ 33.33 ms；1.0× 持续 60 FPS / P95 ≤ 16.67 ms）；全画质有头正式双档验收与干净宿主对照待后续批次继续收口后执行。
