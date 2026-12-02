# 战场主干热点性能优化第三十四批记录（v0.37 · O188–O192 · 开启 Auto W 口径）

- **日期**：2026-12-02
- **版本号**：`v0.37`（`iron_tide/project.godot`，保持不升版本）
- **基线版本**：`O187`（同窗重测 `auto-w-b34-base-o187-*`）→ 本批合入后冻结为 **`O192`**
- **压测口径**：尤复速度 4 基准节奏（`BattleClock.set_speed`）、**开启 Auto W（`--include-auto-w`，核验 `auto_w_disabled=false`）**、隔离进程关闭自动存档、保留 `15 Hz` 物理目标与每渲染帧最多 `1` 物理步、全画质满编 3v3（`yr_isleland`，345 单位 / 300 建筑 / 6 AI）。

---

## 一、本批 5 项独立优化与实机 0 差异 ABBA 证据

> 以下 5 项均先在 `slot1` 满编实机快照完成独立 ABBA 同输入行为 0 差异验证后逐项合入，随后清理全部临时微探针（`TMP_REMAINING=0`）。

### 1. O188 — 战斗中同步磁盘/解码 I/O 大尖刺清零（`CombatMediaWarmup`）
- **改动文件**：
  - [combat_media_warmup.gd](file:///c:/Users/admin/IronTide/iron_tide/scripts/world/combat_media_warmup.gd)
- **优化机制**：
  - 查实战斗中首次触发冷加载的 3 大漏项来源：① `RA2Art._load` 漏预热建筑全部动画层/受损层（`GAPRIS_A`/`GAREFNOR` 等）、载具炮塔影子（`<turret>_shd` 如 `MGTK_tur_shd`）、`SCHP` 部署变体（`SCHPDEPL`/`SCHD`/`SCHD_shd`/`SCHD_tur`）及体素弹体（`ZBOMB`/`SUBT`）；② `RA2Art.fx` 漏预热建筑受损火焰 `BuildingDamageFire.config.types`（`FIRE01`/`FIRE02`）与 `SGRYSMK1`/`WARPOUT`/`WARPIN`；③ `Ra2Sfx._cached_stream` 漏走 `Ra2Sfx.voice_id(data, kind)` 导致全部 `GameData.ra2_voice_overrides` 死亡/碾压/部署语音未预热，同时漏预热 `DeathRules` 爆炸/坠毁/撞地音（`S_CLSN58`/`voicecrashing`/`crashingsound`/`impactlandsound`）、建造中生产队列单位与玩家阵营高频战斗 EVA 语音。
  - 在 `CombatMediaWarmup.install()` 加载期（第一模拟步前，零 RNG 消费、零发声副作用）补齐上述系统级派生预热，并保留战斗中新单位后台线程非阻塞预热。
- **实机战斗冷加载探测对照（`slot1` 满编 18s 激战）**：
  - 战斗中首次 `RA2Art._load`：**`9 → 0`（−100.0%）**
  - 战斗中首次 `RA2Art.fx`：**`4 → 0`（−100.0%）**
  - 战斗中首次 `Ra2Sfx._cached_stream`：**`28 → 3`（−89.3%）**（仅余 3 条新造单位偶发语音），加载增量仅 `+0.69s`。
- **Native 1.5× 实战对账（彻底踢出 Top 15 Spikes 与 Top 20 Self）**：
  - `ra2_art.gd::RA2Art._load`：调用 **`18 → 3` 次**，`in/st −90.8%`
  - `ra2_sfx.gd::_cached_stream`：`in/c 1.690 → 0.313 ms/c`（**−81.5%**），`in/st −88.9%`
  - `ra2_sfx.gd::_stream_eva`：`in/c 1.927 → 0.009 ms/c`（**−99.5%**），`in/st −99.6%`
  - `ra2_art.gd::RA2Art.fx`：`in/st −66.0%`

### 2. O189 — 死亡爆炸全图扫描消除 + 死亡特效缓存 + 弹道碎片门控（`YrDeathCombat` + `YrDeathFx` + `Projectile` + `BridgeDamage`）
- **改动文件**：
  - [yr_death_combat.gd](file:///c:/Users/admin/IronTide/iron_tide/scripts/core/yr_death_combat.gd)
  - [yr_death_fx.gd](file:///c:/Users/admin/IronTide/iron_tide/scripts/core/yr_death_fx.gd)
  - [projectile.gd](file:///c:/Users/admin/IronTide/iron_tide/scripts/units/projectile.gd)
  - [bridge_damage.gd](file:///c:/Users/admin/IronTide/iron_tide/scripts/world/bridge_damage.gd)
- **优化机制**：
  - `yr_death_combat.gd::apply_blast` 消除每次死亡爆炸对 `world.units.duplicate() + world.buildings.duplicate()`（645 节点）的全数组拷贝与全图遍历，改用 `world.neighborhood.nearby(point, spread_px + nb.max_footprint + 1.0)` 精确收窄候选集，按「先单位后建筑 + 场景树原序」严格保序结算，并将 `warhead_blocks_friendly_damage`、槽位队伍与 `spread_px` 全部外提。
  - `yr_death_fx.gd::play` 新增静态 `_tex_cache` 与非 `isflamingguy` 只读帧序 `_playback_cache`（`park()` 改赋空数组 `playback = []` 绝不 mutate 共享缓存），消除每次爆炸/碎片烟雾重复 `ResourceLoader.exists + load + range`。
  - `projectile.gd` 仅当 `shrapnel_count > 0` 时分配 `splinters.visited` 与进入 `_spawn_splinters()`，碎片选敌改用 `world.neighborhood.nearby_opponents()` 替代全图 `get_nodes_in_group()`。
  - `bridge_damage.gd::blast` 对已迁至 `VERSION` 且无 `LEGACY_KEY` 的对局跳过 `migrate()`，并在 `decks` 循环前做标量 AABB 外包排斥。
- **ABBA 同输入实测（0 差异）**：
  - `yr_death_combat.apply_blast`（`total=192, units=345/345, buildings=300/300, diffs=0, order_diffs=0`）：**`2,286.5 → 129.0 us/call`（−94.36%，单次直省 2.16 ms）**。
- **Native 1.5× 实战对账**：
  - `yr_death_combat.gd::apply_blast`：`in/c 3.780 → 0.545 ms/c`（**−85.6%**），`in/st −89.7%`
  - `yr_death_combat.gd::queue_blast` / `drain`：`in/st −89.5%` / `−88.4%`
  - `yr_vehicle_debris.gd::advance`：`in/c 0.106 → 0.014 ms/c`（**−86.6%**），`in/st −87.2%`
  - `yr_death_fx.gd::play`：`in/c 0.433 → 0.117 ms/c`（**−73.0%**），`in/st −76.1%`
  - `projectile.gd::Projectile._spawn_splinters`：调用 **`994 → 11` 次（−98.9%）**，`in/st −95.0%`
  - `projectile.gd::Projectile._explode`：`in/st −33.2%`；`unit.gd::Unit._die`：`in/st −31.0%`；`bridge_damage.gd::blast`：`in/st −35.4%`

### 3. O190 — `BattleHUD` 去建筑就绪全量重建 + 顶部电力皮肤级联清零（`BattleHUD`）
- **改动文件**：
  - [hud.gd](file:///c:/Users/admin/IronTide/iron_tide/scripts/ui/hud.gd)
- **优化机制**：
  - `_prod_signature()` 移除每有建筑开工/就绪/放置即触发全页拆毁重建 11 个 cameo 按钮的 `struct_ready`/`sjob.id` 签名项（仅保留目录与可用性布尔态）；`_refresh_production_impl()` 将建筑按钮 `base_tooltip` 固定为基础文案，并在 `_update_production_live()` 中差分同步 `btn.modulate`（就绪绿/在建蓝/常驻白），使所有建筑建造状态切换 100% 走原地刷新。
  - `_refresh_top()` 为 `power_label.add_theme_color_override(&"font_color", pcol)` 及全部顶部标签文本/tooltip 补齐差分守卫，消除无变更时重复发射 `theme_changed → _apply_pending_skins()` 级联（生产仓完整保留 `power_bar.mouse_filter/tooltip_text` 特性）。
  - `_watch_skin(node)` 首行前置 `if not (node is Control): return`，99% 战场 `Node2D` 节点 1 次判定直退。
- **ABBA 同输入实测（0 差异）**：
  - `BattleHUD._refresh_production` 建筑就绪状态切换（`runs=24, diffs=0`）：**`13,634.7 → 2,341.4 us/call`（−82.83%，单次省 11.29 ms）**；皮肤级联 **`1,080 → 6`（−99.44%）**；20 次 `_refresh_top()` 皮肤入队 **`0`**。
- **Native 1.5× 实战对账**：
  - `hud.gd::BattleHUD._apply_pending_skins`：调用 **`52 → 17` 次（−67.3%）**，`in/st −44.7%`
  - `ra3_skin.gd::Ra3Skin.upgrade_control`：`in/st −44.3%`
  - `hud.gd::BattleHUD._watch_skin`：`in/st −56.8%`
  - `hud.gd::BattleHUD._refresh_production` / `_refresh_production_impl`：`in/st −28.6%`

### 4. O191 — 战争迷雾视野包围盒缓存 + 开火覆盖友方扁平网格快路（`Building` + `FogOfWar` + `BattleNeighborhood`）
- **改动文件**：
  - [building.gd](file:///c:/Users/admin/IronTide/iron_tide/scripts/buildings/building.gd)
  - [fog_of_war.gd](file:///c:/Users/admin/IronTide/iron_tide/scripts/world/fog_of_war.gd)
  - [battle_neighborhood.gd](file:///c:/Users/admin/IronTide/iron_tide/scripts/world/battle_neighborhood.gd)
- **优化机制**：
  - `Building.combat_sight_rect()` 缓存静态地基投影矩形 `_cs_foot_rect` 及按 `(视角, _art_source/_frame, _ra2/伤害帧, 炮塔状态, 各动画层帧号)` 校验的完整 `_cs_rect_val`，并直取 O185 的 `_ra2_regions`；`FogOfWar._building_sight_indices()` 缓存视角投影矩阵 `_proj_xform`/`_proj_margin`/`_proj_inv`。
  - `BattleNeighborhood` 新增 `nearby_allies(point, reach, observer)` 直扫单盟 `64×64` 扁平网格 `_team_grid_all[obs_tk]`（跳过全部敌方阵营）；`FogOfWar._scout_covers_firing()` 改用 `nearby_allies` + `max_clear_sq` 距离平方前置排斥 + 内联存活判定。
- **ABBA 同输入实测（0 差异）**：
  - `Building.combat_sight_rect`（`n=1200, diffs=0`）：**`15.8 → 5.9 us/call`（−62.63%）**。
  - `FogOfWar._scout_covers_firing`（`n=324, diffs=0`）：**`322.3 → 170.1 us/call`（−47.23%）**。
- **Native 1.5× 实战对账**：
  - `building.gd::Building.combat_sight_rect`：`in/c −48.0%`，`in/st −51.0%`
  - `fog_of_war.gd::_building_sight_indices`：`in/c −46.1%`，`in/st −49.3%`
  - `fog_of_war.gd::_broadcast_site_sight`：`in/st −39.4%`
  - `fog_of_war.gd::_scout_covers_firing`：`in/c −55.0%`，`in/st −60.2%`
  - `fog_of_war.gd::rebuild`：`in/c 18.101 → 14.533 ms/c`（**−19.7%**），`in/st −23.8%`

### 5. O192 — AI 矿厂选址三角不等式剪枝 + 矿车卸矿通道优化（`SkirmishEconomy` + `EconomyCycle`）
- **改动文件**：
  - [skirmish_economy.gd](file:///c:/Users/admin/IronTide/iron_tide/scripts/world/skirmish_economy.gd)
  - [economy_cycle.gd](file:///c:/Users/admin/IronTide/iron_tide/scripts/world/economy_cycle.gd)
- **优化机制**：
  - `SkirmishEconomy.known_ore()` 消除 `filter(func(n): ...)` 匿名闭包，改为显式循环 + 直接查表 `fog.explored_cells[owner]`。
  - `SkirmishEconomy.placement()` 引入严格三角不等式建筑级剪枝：每栋 `anchor` 先算 1 次到矿区/敌军距离，远离矿区超 `lim + 560 + 1.5 * BUILD_GRID` 直接跳过该建筑全部 64 个偏移点；远离敌军超 `450 + 560 + 1.5 * BUILD_GRID` 直接免除 64 次敌军最近邻查询；拥挤度计算改用 `distance_squared_to < 302500.0` 前置。
  - `EconomyCycle._static_sites_clear()` 预计算 8 方向常量 `_ring8` 消除 3.8 万次 `Vector2.rotated()`，预先计算 `sites` 包围盒对建筑/障碍物/油井做 AABB 排斥并以 `distance_squared_to` 替代 `distance_to`；`unload_seconds()`/`normalize_unload()` 增加字典引用缓存与未变快退。
- **ABBA 同输入实测（0 差异）**：
  - `SkirmishEconomy.known_ore`（`n=20, diffs=0`）：**`1,572.3 → 989.9 us/call`（−37.05%）**。
  - `SkirmishEconomy.placement`（`n=20, diffs=0`）：**`14,135.0 → 11,992.0 us/call`（−15.16%，单次省 2.14 ms）**。
  - `EconomyCycle._static_sites_clear`（`n=360, diffs=0`）：**`48.8 → 30.5 us/call`（−37.59%）**。
- **Native 1.5× 实战对账**：
  - `skirmish_economy.gd::known_ore`：`in/c 2.397 → 1.156 ms/c`（**−51.8%**），`in/st −42.4%`
  - `skirmish_economy.gd::placement`：`in/c 15.863 → 12.187 ms/c`（**−23.2%**）
  - `skirmish_economy.gd::_nearest_distance`：调用 **`32,828 → 18,899`（按步 −54.2%）**，`in/st −41.6%`
  - `economy_cycle.gd::normalize_unload`：`in/c −46.1%`，`in/st −46.1%`
  - `economy_cycle.gd::_static_sites_clear` / `refinery_accessible`：`in/c −25.2%` / `−22.2%`

---

## 二、本批严格判退还原项（记入禁区）

1. **`FogOfWar.rebuild()` 单位循环内联 `_is_plain_aa_vision` 防空单位视野公式**：
   - ABBA 实测（`n=3220, diffs=0`）：`3.13 → 3.22 us/call`（**+2.88%**）。因开启 Auto W 满编存档中仅 `5.3%` 单位满足其余前置条件（多数单位携带 `_PF_SCOUT` 或 `_SF_BONUS`），额外分支反增主循环成本，已严格还原并记入禁区。

---

## 三、回归测试与生产仓库同步校验

- **临时微探针清零**：`TMP_REMAINING=0`。
- **18 套官方标准无头回归（Godot 4.7.2 控制台版 + 独立 `IRON_TIDE_REPORT_DIR`）100% 全绿**：
  - 原 16 套合计 **70,357 / 70,357**（`fog_rules` 582/582、`fog_expiry_equivalence` 714/714、`fog_hold_equivalence` 300/300、`allied_abilities` 240/240、`unit_neighborhood` 121/121、`garrison_indicator` 44/44、`yr_movement` 284/284、`passing_traffic` 872/872、`attack_outline` 34/34、`friendly_outline` 82/82、`building_membership` 1,202/1,202、`passage_index` 65,732/65,732、`stuck_retry_fairness` 12/12、`skirmish_tactics` 62/62、`ai_base_access` 52/52、`skill_clock_edge` 24/24）。
  - `ai_dispatch_regression`：**29 / 29**；`expansion_dispatch_regression`：`EC=0`。
- **3 套专项无头回归 100% 全绿**：
  - `bridge_art_regression`：**168 / 168**；
  - `bridge_damage_regression`：**76 / 76**；
  - `building_animation_regression`：**704 / 704**。
- **生产仓库 11 文件精准同步 & 无头加载验收**：
  - 全部 11 个脚本已精准同步至 `c:\Users\admin\IronTide\iron_tide`，100% 保留生产仓独有特性（`hud.gd` 的 `_is_inactive()`/`power_bar.tooltip_text`/`_warzone_editor_mode`、`bridge_damage.gd` 的 `INITIAL_BREAKS_KEY`、`skirmish_economy.gd` 的尤里 `desired_miners`、`fog_of_war.gd` 的 `GM.reveal_map`、`building.gd` 的门动画层等）。
  - 隔离 `APPDATA`（`prod-load-o192`）无头加载 `res://scenes/battle.tscn --quit-after 1`：**`PROD_LOAD EC=0 ERR_COUNT=0`**。

---

## 四、3 场 30s 开启 Auto W 串行满编压测实测对账（O187 同窗重测 vs O192）

> **宿主机背景负载透明记录**：本轮 A 组（O187 同窗重测）宿主机 `otherCPU = 31.1%–35.4%`，B 组（O192）宿主机 `otherCPU = 28.4%–32.7%`；Native 1.5× 中 5 个未改动参考函数（`_draw_hp_overlay`/`_update_depth_order`/`minimap._draw`/`_sync_special_flags`/`ai_unit_dispatch._begin`）因背景负载微降而自然快 `−12.1% ~ −21.9%`。上述 5 项优化目标函数全部录得 **`−23.6% ~ −99.6%`** 的远超基准波动降幅，叠加 5 项 0 差异隔离 ABBA 双重确证真实工作量大幅落袋。

| 压测项（30s 满编 3v3，开启 Auto W） | 版本 | FPS | Mean (ms) | P50 (ms) | P95 (ms) | P99 (ms) | Max (ms) | 慢帧占比 | 物理步 / 模拟推进 | 宿主机 `otherCPU` | 报错 / `autoW_off` |
| :--- | :---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | :---: | :---: | :---: |
| Native 1.5× | `O187` | 9.59 | 104.23 | 100.06 | 150.09 | 174.54 | 207.3 | 100.0% | `288` 步 / `57.49s` | `35.3%/35.9%` (pk `55.3%`) | `0` / `False` |
| Native 1.5× | **`O192`** | **12.27 (+27.9%)** | **81.52 (−21.8%)** | **80.55** | **111.41 (−25.8%)** | **155.89** | **191.2** | 98.6% | **`362` 步 / `72.31s`** | `32.7%/29.7%` (pk `56.2%`) | `0` / `False` |
| Release 1.5× | `O187` | 21.15 | 47.27 | 51.14 | 77.77 | 96.31 | 126.8 | 71.5% | `447` 步 / `89.45s` | `31.1%/32.3%` (pk `49.0%`) | `0` / `False` |
| Release 1.5× | **`O192`** | **22.02 (+4.1%)** | **45.41 (−3.9%)** | **50.09** | **72.02 (−7.4%)** | **85.07 (−11.7%)** | **109.6 (−13.5%)** | **69.3%** | **`450` 步 / `89.88s`** | `28.4%/29.1%` (pk `41.8%`) | `0` / `False` |
| Release 1.0× | `O187` | 26.31 | 38.00 | 42.73 | 65.62 | 82.73 | 181.3 | 76.7% | `449` 步 / `60.02s` | `33.0%/35.4%` (pk `49.8%`) | `0` / `False` |
| Release 1.0× | **`O192`** | **28.45 (+8.1%)** | **35.14 (−7.5%)** | **40.62** | **62.98 (−4.0%)** | 83.13 | **121.6 (−32.9%)** | **70.3%** | **`450` 步 / `60.07s`** | `30.3%/31.3%` (pk `54.9%`) | `0` / `False` |

- **Native 1.5× 总脚本自耗**：`gp_self = 20,797.4 ms`（**`56.515 ms/f` / `57.451 ms/step`，较同窗 O187 `72.782 ms/step` 下降 `−21.06%`**），`diag = 553.4 ms`。

---

## 五、未验证与待办范围

1. **安静宿主机窗口（`otherCPU < 10%`）Release 无头 1.5× / 1.0× 整帧复核**：本轮宿主机背景负载持续在 `28%–35%`，安静窗真实帧率待下轮开跑前在同窗重测对齐。
2. **有头全画质 1× 60 FPS（P95 ≤ 16.67 ms）与 1.5× 30 FPS（P95 ≤ 33.33 ms）正式验收**：待继续削减剩余周期性大尖峰（`FogOfWar.rebuild`、`SkirmishEconomy.placement`、`BattleHUD._refresh_production` 剩余重建、`AI` 决策与 `Unit._physics_process`）后再择机执行。
3. **下一轮交接手册**：见 [SESSION_2026-12-02_AUTO_W_PERF_HANDOFF_O192.md](file:///c:/Users/admin/IronTide/iron_tide/docs/memory/SESSION_2026-12-02_AUTO_W_PERF_HANDOFF_O192.md)。
