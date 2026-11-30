# 2026-11-30：好莱坞开场交控帧与后窗掉帧逐项优化（HO-01–HO-11）

接续 [好莱坞开场 CG、语音与敌军编组](SESSION_2026-11-30_HOLLYWOOD_OPENING.md)（v0.34，盟军 02 `yr_hollywood` / `ALL02UMD`）。本轮全程无头隔离验证，不触碰玩家存档，未打开有头窗口，未打包。

## 一、调用链归因摘要

在隔离副本上使用 Godot 原生脚本剖析器（`EngineDebugger.profiler_enable("scripts", true)`）与自定义父→子边逐帧探针对困难 1× 交控帧及交控后 3 秒窗交叉对账，拆清原交控帧未归因的 ~142 ms 与后窗 13 FPS 掉帧根因：

1. **交控单帧（原 211–252 ms）**：
   - `Battle._process → Hollywood.tick → intro → Battle.spawn_unit → Unit.setup → RA2Art.art → RA2Art._load`：11 次盟军车队冷加载，占 **68–74 ms**。
   - 同帧双 `Fog.rebuild()`：`Hollywood.intro → Fog.rebuild`（18 ms）完成后，同帧 `Fog._process`（`process_priority = 100`）因本帧大 `delta` 立刻再次触发 `Fog.rebuild`（24.7 ms）。
   - `Fog.rebuild` 中对 ~500 个无视野表的 `"neutral"` 建筑/围墙/居民反复计算 `vision_radius`、写入 `scouts` 并调用 `_reveal`（每轮 528 次，交控 + 后窗合计 **11,618 次**无用调用）。
2. **交控后 3 秒窗（原 13.18 FPS / P95 178.06 ms）**：
   - `Battle.spawn_unit → Unit.order_move → Battle.path_for_unit`：开场守备增援（69 人）与奴隶矿场矿奴（20 人）共 **89 次**在生成瞬间白算一条横跨全图指向玩家基地的 A* 路径，紧接着就被下一行进驻/采矿命令覆盖，净浪费 **150.4 ms** 及上万次 `PathService.line_walkable` / `vehicle_passages.clear`。
   - 敌军进驻反应炉/碉堡/民房与中立民房易主时，三处入口（`civilian_orders.gd`、`allied_abilities.gd`、`unit.gd:set_stowed`）无条件触发 `Battle._emit_selection() → HUD._on_selection_changed → _rebuild_ability_bar → Ra3Skin.upgrade_control`，3 秒内冗余重建玩家 HUD 选中栏 **36 次（112.9 ms）**。
   - `Hollywood.order_opening_guard`：106 次选点内嵌 `for b in w.buildings` × `for guard in w.units` 的 O(G×B×U) 三重循环，自耗时 **96.3 ms**。
   - `Building._draw_wall → WallArt.mask_at`：288 次重绘各扫全图 564 栋建筑，占 **104.4 ms incl / 42.0 ms self**。
   - `UnlockGuidance._read_status`：每 0.45 s 生产栏刷新调用 198 次，每次遍历全图 564 栋 `battle.buildings` 查找己方施工中建筑，引发 `HUD._process` 周期性 10–15 ms 尖峰。
   - `Battle._draw_hp_overlay`：每帧对全图 265 单位 + 564 建筑先算 `hp_bar_rect()` 再做屏幕相交裁剪，95% 以上处于屏幕外。

## 二、逐项独立改动与调用量／局部耗时证据

按 `AGENTS.md` 逐项验证并合入，以下将调用量、局部净耗时与整帧结果分开记录：

| 编号 | 修改入口 | 改动内容 | 外层／内层实测减量 |
| --- | --- | --- | --- |
| HO-01 | `scripts/units/civilian_orders.gd` | `enter()` 与 `_evacuate()` 仅在涉及当前选中单位／建筑时发 `_emit_selection()` | `Unit._physics_process → Battle._emit_selection` 36→21 次 |
| HO-02 | `scripts/world/battle.gd`、`hollywood_mission.gd`、`hollywood_bases.gd`、`slave_mining.gd` | `spawn_unit` 新增默认 `auto_order := true`，仅在立即覆写指令的预置／守备／矿奴调用点传 `false` | `spawn_unit → order_move` 89→0 次（省 153.0 ms）；`order_move → path_for_unit` 150→61 次（154.1→7.8 ms）；`PathService.line_walkable` 22,440→2,821 次（-87.4%）；`vehicle_passages.clear` 13,522→1,693 次（-87.5%） |
| HO-03 | `scripts/world/hollywood_mission.gd` | `assemble_opening_crew` / `order_opening_guard` 预先单次统计 `_guard_site_reservations` 并在距离剪枝后查 O(1) 计数 | `order_opening_guard` 106 次：118.5→56.9 ms incl，自耗时 96.3→27.0 ms（-72%） |
| HO-04 | `scripts/world/fog_of_war.gd` | `rebuild()` 跳过不在 `visible_cells` 中的阵营（`"neutral"`）的视野计算与 `scouts` 记录（保留 `ivan_bomb`/`parasite`/`squid` 等附着视野） | `Fog.rebuild → _reveal` 11,618→0 次；单次 `Fog.rebuild` 20.7→14.6 ms（-30%） |
| HO-05 | `scripts/units/allied_abilities.gd` | `change_side()` 中纯非玩家阵营易主且不涉及玩家选中对象时跳过 `_emit_selection()` 与 `production_queue_changed`（保留 `_update_power()`） | `Unit._physics_process → Battle._emit_selection` 25→9 次 |
| HO-06 | `scripts/world/fog_of_war.gd` | `rebuild()` 记录 `_last_rebuild_frame`，同帧无 `reveal_expired` 时 `Fog._process` 不因大 `delta` 立即二次重建 | 交控帧 `Fog._process → Fog.rebuild` 2→1 次，消除交控帧同帧双重建 |
| HO-07 | `scripts/units/unit.gd` | `set_stowed()` 仅在单位本身被移除出 `selected_units` 或载具／建筑处于选中时发 `_emit_selection()` | `Unit._physics_process → Battle._emit_selection` 9→0 次（累计 36→0 次彻底清零） |
| HO-08 | `scripts/world/hollywood_mission.gd` | `setup()` 调用 `_prewarm_convoy_art()` 在加载阶段预热交控车队 5 个固定兵种图集（战斗内 0 新增维护开销） | 交控帧 `RA2Art._load` 11→1 次（68.2→3.9 ms）；`intro → spawn_unit` 74.9→12.5 ms（-83%） |
| HO-09 | `scripts/buildings/wall_art.gd`、`scripts/buildings/building.gd` | 新增 `WallArt.mask_at_world()` 与 `refresh_neighbors()` 走 `battle.wall_cells` O(1) 4-邻查表 | 288 次 `WallArt.mask_at` 全建筑扫描（104.4 ms incl）清零；全图 188 面围墙逐格对拍 `mismatch=0` |
| HO-10 | `scripts/ui/unlock_guidance.gd` | `_read_status()` 改遍历 `ally_buildings` 组（不在树内时回退 `battle.buildings`） | 198 次 × 564 建筑扫描消除，退出原生剖析 Top 25 |
| HO-11 | `scripts/world/battle.gd` | `_draw_hp_overlay()` 在调 `hp_bar_rect()` 前先按屏幕粗包围盒剔除屏幕外未选中对象 | `Unit.hp_bar_rect` 265.0→48.5 次/帧（-81.7%）；`Building.hp_bar_rect` 563.9→115.3 次/帧（-79.6%），实际绘制数一致 |

测试脚本护栏：`tests/yr_opening_live.gd` 在 `patrols_started` 守备断言遍历 `world.units` 时补 `is_instance_valid(u)` 校验，修复 1.5× 帧率提升后偶发访问已释放单位导致的测试中止。

## 三、回归测试与背靠背 ABBA 干净无探针对照

原始日志在仓库根 `.validation/hollywood-perf-20261130/`（`regression-final/` 与 `final-ab/`）。所有性能对照均在隔离 `APPDATA` 下确认 `autosave_off=1 expedition=false auto_w_off=true`，无探针，使用 `BattleClock.set_speed` 设置 1×／1.5×，保留默认单渲染帧最多 1 物理步与 15 Hz 目标。

### 1. 行为、存读档与围墙等价回归
- `tests/hollywood_campaign.tscn -- --opening-only --write-briefing --skip-report`：`HOLLYWOOD OPENING failures=0`，`exit=0`，无脚本错误。
- 同隔离目录三独立进程冷读 `--cold-briefing 1 / 2 / 3`：全部 `exit=0`，无脚本错误。
- `tests/yr_opening_live.tscn -- yr_hollywood`：简单跳过、普通 1.5× 跳过、困难自然回放（两段通讯自然播完，核验 `xa2ev01.wav`/`cevau54.wav`、中文字幕、锁控、静音及全部 7 条守备断言）全部 `exit=0`，无脚本错误。
- 全图围墙连接掩码逐格对拍：`WALL_AUDIT checked=188 mismatch=0`。

### 2. 同版本背靠背 ABBA 无探针对照（困难档 `--skip`，A = 仅撤回 HO-01..HO-11 的同源隔离副本，B = 当前版本）

| 档位与轮次 | 宿主 CPU | 交控帧 (ms) | 后 3s FPS | P95 (ms) | 慢帧数／比例 | 物理步 | 迷雾规则秒 |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| 1× A1 | 56%→59% | 188.82 | 24.84 | 104.95 | 53/76 (69.7%) | 42 | 5.60 |
| 1× B1 | 70%→68% | **97.83** | **36.02** | **74.50** | 65/110 (59.1%) | 44 | 5.86 |
| 1× B2 | 70%→87% | **115.08** | **30.29** | **93.03** | 57/93 (61.3%) | 43 | 5.68 |
| 1× A2 | 90%→74% | 224.57 | 11.32 | 235.30 | 36/36 (100%) | 34 | 4.60 |
| 1.5× A1 | 79%→25% | 206.83 | 12.80 | 204.86 | 34/40 (85.0%) | 33 | 6.58 |
| 1.5× B1 | 60%→60% | **104.22** | **27.95** | **86.71** | 39/85 (45.9%) | 44 | 8.73 |
| 1.5× B2 | 71%→45% | **110.47** | **33.41** | **58.29** | 40/102 (39.2%) | 45 | 8.96 |
| 1.5× A2 | 40%→57% | 187.17 | 17.32 | 158.75 | 37/53 (69.8%) | 36 | 7.35 |

## 四、未达标与未验证范围

- **未达最终帧率目标**：本轮大幅压低了交控单帧尖峰（1×／1.5× 均由 ~200 ms 降至 ~100–115 ms）并将后 3 秒无头帧率拉升至 1× 30–36 FPS、1.5× 28–33 FPS（且实际物理推进提高，非慢动作换帧），但 1× P95（74.5–93.0 ms vs 16.67 ms）与 1.5× P95（58.3–86.7 ms vs 33.33 ms）仍未达标。
- **下阶段剩余热点**（已由 `prof-native-ho10` / `ho11` 标明）：`Unit._physics_process` 底座（250–343 单位单步 ~20–35 ms，含 `_process_combat` / `_refresh_target` / `_slide_across_bridge_layers` / `tick_congestion`）、`Building._process`（564 栋建筑含大量静态围墙空转）、`Fog.rebuild` / `_publish_combat_sight`（每轮 14–16 ms）、`ResidentQueue.advance` 排队短距寻路重试、以及首次加载音效流 `Ra2Sfx._cached_stream`。
- **未做有头图形验收**：未开启游戏窗口，未实测全画质 GPU 帧率、屏幕声画同步或实际听感；未修改玩家存档，未打包。
