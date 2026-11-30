# 存档 1 同规则 6 房湖岛重压底座优化（S1–S7）

- **日期**：2026-11-30
- **游戏版本**：`v0.35`（`iron_tide/project.godot`；本轮开始时工作区为 `v0.34` 尤复速度 4，期间工作区同步升至 `v0.35` 并切回尤复速度 3 档 20 规则刻/秒；正式 ABBA 在同一 `v0.35` 速度 3 冻结态下执行同源对照）
- **运行约束**：全程无头隔离（`DisplayServer=headless`，隔离 `CodexIronTideValidation` 用户目录），**未开实机窗口、未改玩家存档、未打包、未升版本号**；自动存档、远征定时检查点与全阵营 Auto W 均在隔离测试进程关闭并经入口断言确认（`autosave_off=1, exp_checkpoint_off=true, auto_w_off=true`）。保留单渲染帧最多 1 个物理步与 15 Hz 目标，通过 `BattleClock.set_speed(1.0 / 1.5)` 控制倍速。

## 1. 基准档说明

- 玩家原存档 `slot1.itsave`（2026-11-30 12:30:55，《时空转移》）与历史湖岛压测档 `yuri4-two-speed-20261130-114119\prepare\end.itsave`（11:46:20）均因 14:31 后的 `data/*.json` 规则更新被 `BattleSaves.load_into_scene()` 正式拒绝（`存档版本或规则数据不兼容`）。
- 严格遵循不放宽哈希校验原则，以当前最新规则在隔离目录暖出可冷读复用的 6 房湖岛基准档：`C:\Users\admin\IronTide\.validation\slot1-perf-20261130\fresh_isleland_slot1.itsave`（sim=180.47s，**328–338 活单位、260–268 建筑、5 家 AI + 玩家席位**）。

## 2. 逐项独立改动与局部/调用量证据（S1–S7，全合入）

| 编号 | 改动文件与要点 | 1.5× 原生剖析实测（调用量 / 局部净耗时） |
| --- | --- | --- |
| **S1** | `scripts/units/unit.gd`：`Unit._physics_process` 顶部约 56 项稀疏 `special.has(...)` 分 4 段加 `if not s.is_empty():` 守卫（保留依赖 `unit_id`/`passive`/`side`/`has_meta` 的分支在外） | `Unit._physics_process` 含子 `61.09 → 55.34 ms/f`，`gameplay self` `84.64 → 73.37 ms/f`（S1 独立重采） |
| **S2** | `scripts/units/local_traffic.gd`：地面步兵对同层地面友军恒走穿行，在 `tick_congestion()` 中 `is_infantry and state.is_empty()` 直接返回；`apply()` 提前步兵早退免建候选；`pow(..., 2)` 改乘法 | `_congestion_blocker_ahead` **`130.3 → 49.6 次/帧（-61.9%）`**，两函数跌出 Top 30 |
| **S3** | `scripts/world/battle.gd`：`build_spot_ok()` 缓存增加 `is_same(cached.ref, bd)` 指针短路，建筑与地面单位重叠改用 `neighborhood.nearby_structures` / `nearby(..., true)`，消除障碍与油井 `+` 数组拼接 | `build_spot_ok` 单次 self **`13.5 → 9.5 µs（-30%）`**、incl `97.0 → 88.8 µs`；`house_ai.building_site` `4.11 → 3.51 ms/f` |
| **S4** | `scripts/units/progression_expansion.gd`、`progression_expansion_2.gd`、`unit.gd`：一代 11 兵种白名单改模块常量 `EXP1_UNITS`、空 `passive` 跳过 `GameData.get_skill("")`、非 `"ally"` 且无被动无 `progression_v2` 跳过 `Second.tick`、`live_checked` 省重复 `AlliedAbilities.alive`；二代 `eligible` 去临时数组并复用 `has_key` | `Second.tick` **`333.3 → 16.0 c/f（-95.2%）`**，`Second.eligible` **`333.3 → 16.0 c/f（-95.2%）`**，`GameData.get_skill` **`217.9 → 10.5 c/f（-95.2%）`**，`AlliedAbilities.alive` **`1,760.6 → 1,279.8 c/f（-27.3%）`**，`progression_expansion.tick` 含子 **`3.37 → 2.33 ms/f（-30.8%）`** |
| **S5** | `scripts/world/fog_of_war.gd`、`held_sight_leases.gd`、`scripts/units/naval_contact.gd`：`SightBatch.rasterize` 改两步缓存（移动单位直接 `raster_disc` 免 `Image.create`+`fill`+`blit_rect_mask`，静止单位第 2 次建小图缓存）；复用 `_live_mask_pool`/`_vacated_mask_pool`；`rebuild` 与 `_publish_combat_sight` 拆分 `units`/`buildings` 循环并复用未动对象 `_scouts` 字典使 `_hold_vacated_scouts` `is_same` 秒跳；`_expire_held_sight` 在 `identical` 路径继续复用主观察者 `HeldSightLeases` 增量过期；`vision_radius`/`_unit_vision_radius`/`NavalContact.sensor_range` 去空字典与冗余类型/英雄检查；同步收紧 HO-06 同帧重建条件以兼容测试同步大步推进 | `FogOfWar.rebuild` 含子 **`13.72 → 9.85 ms/f（-28.2%，-3.87 ms/f）`**，self **`1.45 → 0.83 ms/f（-42.8%）`**；`_expire_held_sight` self **`1.23 → 0.52 ms/f（-57.7%）`**；`_hold_vacated_scouts` self **`0.91 → 0.58 ms/f（-36.3%）`**；`SightBatch.rasterize` 跌出 Top 30；`gameplay self` **`94.77 → 84.38 ms/f`** |
| **S6** | `scripts/buildings/building.gd`、`scripts/units/allied_abilities.gd`、`scripts/ui/minimap.gd`：`Building._process` 加 `special` 非空守卫与 `AlliedAbilities.tick_actor` 外层短路，`AlliedAbilities.tick_actor` 对仅含 `progression_v1/v2` 单键字典走快速收尾；`_tick_anim_state` 维修臂建筑改常量字典并前置 `ks.has("specialanim")`；`Building._valid_weapon_target` 按「兵种域/距离/阵营 → 可见性/遮挡」前置短路；`MiniMap._draw` 外提全局房色判定 | `Building._valid_weapon_target` 含子 **`0.289 → 0.090 ms/f（-68.9%）`**，`Building.is_refinery` **`221.4 → 133.7 c/f（-39.6%）`**，`HouseColor` 辅助调用 **`347.1 → 9.5 c/f（-97.3%）`** |
| **S7** | `scripts/units/unit.gd`、`scripts/world/battle.gd`、`scripts/buildings/airport_dock.gd`：`UnitLogistics.tick` 外层跳过普通陆/海单位；`Unit._tick_skills` 空 `buffs` 跳过 `_tick_buffs`；`Unit._recompute_bonuses` 与 `Battle.actor_visible_to` 增单键 `progression_v1` 快路，潜航改用 `_is_underwater_type` 缓存；`_slide_across_bridge_layers` / `_traffic_collision_exceptions` 复用 `world`、仅存在立交桥才记录、短路化三项碰撞例外判定；`airport_dock.from_art` 缓存静态 `ground_offset` 与建筑 `anchor`（按 `art.key` 索引） | `UnitLogistics.tick` **`306.9 → 53.3 c/f（-82.6%）`**（self **`0.629 → 0.207 ms/f，-67.1%`**），`Unit._tick_buffs` **`311.5 → 4.4 c/f（-98.6%）`**，`Unit._record_overpass_move` **`128.5 → 0.1 c/f（-99.9%）`**，`NavalContact.submerged` **`25.4 → 0.5 c/f（-98.0%）`**，`_slide_across_bridge_layers` **`4.36 → 3.92 ms/f`**，`Unit._physics_process` 含子 **`68.56 → 64.29 ms/f`** |

> 另核查说明：原计划排查的 `Unit._fire_shot`（1.55 ms/f self，仅 2.3 c/f）经查为 `add_child(p)` 同步触发 `Inviso` 弹体 `Projectile._ready() -> _explode()` 被引擎计入调用者自耗时，非单次开火冗余，未作无效改动。

## 3. 回归验证结果（全部无头隔离运行）

- `timed_congestion_regression.tscn`：74 项全部通过（`failed=0`；顺带修复该测试文件 72–75 行既有类型推断 `:=` 为 `=`）。
- `progression_alloc_regression.tscn`、`core_idle_regression.tscn`、`expansion_dispatch_regression.tscn`：全部通过（`failed=0`）。
- 全部 6 项迷雾回归：`fog_tiles_regression`、`fog_expiry_equivalence_regression`、`fog_hold_equivalence_regression`、`fog_fire_cover_regression`、`fog_scout_cover_regression`、`fog_rules_regression`（582 项）全部通过（`failed=0`）。
- `building_animation_regression.tscn`、`allied_abilities_regression.tscn`、`minimap_ore_cache_regression.tscn`、`airport_approach_physics_regression.tscn`：全部通过（`failed=0`）。
- `defense_fire_regression.tscn`：712/716 通过，4 条失败均为 `GTGCAN` 巨炮溅射友伤规则变动（既有数据变更，与本批 S1–S7 无关）。
- `hollywood_campaign.tscn`：A/B 同源交叉核对结果一致（基线 A 与候选 B 均仅 `实地通讯显示对白：战俘营 / 复制人` 2 项受速度 3 档时序变动影响，零新增回归）。

## 4. 331 单位 6 房湖岛基准档背靠背 ABBA 干净无探针对照

- **配置**：同源对照（基线 A 与候选 B 均使用当前 `v0.35` 尤复速度 3 冻结代码，仅差 S1–S7 的 12 个脚本文件）；无探针、无原生剖析；`15s` 窗；`autosave_off=1, exp_checkpoint_off=true, auto_w_off=true, max_steps=1, physics_hz=15`。原始结果存放在 `C:\Users\admin\IronTide\.validation\slot1-perf-20261130\abba-s1-s7\summary.json`。

### 1.5× 主压力档（预算 33.33 ms / 目标 30 FPS）

| 场次 | FPS | 均帧 (ms) | P50 (ms) | P95 (ms) | 超预算慢帧 | 物理步 | 有效推进 | 迷雾推进 (s) | 宿主 CPU |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | --- |
| A1 | 9.84 | 101.66 | 97.58 | 145.08 | 148/148 (100.0%) | 148 | 0.656× | 19.74 | 45%→59% |
| B1 | 10.07 | 99.31 | 93.91 | 140.53 | 152/152 (100.0%) | 152 | 0.671× | 20.30 | 49%→62% |
| B2 | 10.39 | 96.26 | 92.62 | 139.56 | 157/157 (100.0%) | 157 | 0.693× | 20.96 | 57%→51% |
| A2 | 9.88 | 101.22 | 99.11 | 140.82 | 149/149 (100.0%) | 149 | 0.659× | 19.92 | 39%→52% |
| **A 均值** | **9.86** | **101.44** | **98.35** | **142.95** | **100.0%** | **148.5** | **0.657×** | **19.83** | — |
| **B 均值** | **10.23 (+3.8%)** | **97.78 (-3.6%)** | **93.27 (-5.2%)** | **140.05 (-2.0%)** | **100.0%** | **154.5 (+4.0%)** | **0.682×** | **20.63** | — |

- 结论：**1.5× 两对（A1/B1、B2/A2）全维度同向改善**，且物理步与模拟推进同步提高（非慢动作换帧），但距离 30 FPS / P95 ≤ 33.33 ms 目标仍有巨大差距，**未达整体验收停止条件**。

### 1× 档（预算 16.67 ms / 目标 60 FPS）

| 场次 | FPS | 均帧 (ms) | P50 (ms) | P95 (ms) | 超预算慢帧 | 物理步 | 有效推进 | 迷雾推进 (s) | 宿主 CPU |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | --- |
| A1 | 14.09 | 70.97 | 68.41 | 107.01 | 206/212 (97.2%) | 200 | 0.886× | 17.80 | 54%→80%（负载骤降异常） |
| B1 | 10.91 | 91.68 | 87.81 | 126.92 | 164/164 (100.0%) | 164 | 0.727× | 14.53 | 74%→45% |
| B2 | 11.25 | 88.91 | 84.41 | 127.70 | 169/169 (100.0%) | 169 | 0.750× | 15.05 | 54%→51% |
| A2 | 10.80 | 92.60 | 87.69 | 133.69 | 162/162 (100.0%) | 161 | 0.715× | 14.33 | 57%→53% |

- 结论：1× 档 `A1` 期间同机背景 CPU 剧烈波动，导致同版本 `A1 (70.97 ms)` 与 `A2 (92.60 ms)` 自身相差 21.6 ms；负载平稳的后两场 `B2 vs A2` 中 B 优于 A（11.25 vs 10.80 FPS，P95 127.70 vs 133.69 ms，物理步 169 vs 161），但跨对未证稳定整帧提速，亦远未达 60 FPS / P95 ≤ 16.67 ms 目标。

## 5. 未验证范围与下一阶段高优先级热点

- **未验证范围**：未开有头/实机窗口做 1600×900 全画质 GPU 渲染验收；宿主仍存在约 45%–62% 背景 CPU 负载。
- **剩余最大热点（按 `s7-native-1.5x`）**：
  1. `Unit._process_combat`（21.51 ms/f incl）：其中 `Unit._move_toward`（10.31）、`Unit._refresh_target`（6.15）、`Unit._move_water_safe`（5.90，含 `_slide_across_bridge_layers` 3.92）。
  2. `Building._process`（12.86 ms/f incl）：其中 `_tick_unit_queues`（4.17，含 9 栋工厂堵门重复找出口与人口/前置复算）、`_acquire_target`（1.88）。
  3. `HouseAI._process` / `run_decisions`（12.69 / 12.04 ms/f incl，每 3 帧 `_manage_base` 7.41 ms/f 产生大尖峰推高 P95）。
  4. `FogOfWar.rebuild`（9.89 ms/f incl，仍可通过优化 `HeldSightLeases.expire` 的 `source != shadow` O(N) 字典比较与 `SightBatch.raster_vacated` 继续压降）。
  5. `Battle.actor_alive`（3.88 ms/f self，6,070 c/f）与 `Unit._draw`（6.93 ms/f incl）+ `Battle._draw_hp_overlay`（3.20 ms/f incl）。

## 6. 归档状态与接续入口

- **归档状态**：按用户指示于 2026-11-30 归档收工，不再开启新的优化轮次；本批 S1–S7（12 个生产脚本 + 1 处既有测试类型推断修复）均已合入工作区并通过回归与无头 ABBA 对照，未开实机窗口、未改玩家原存档、未打包、未升版本号（保持 `v0.35`）。
- **已同步文档**：`iron_tide/docs/memory/PERFORMANCE.md`、`docs/CHANGELOG.md`（`v0.35`）、`README.md`。
- **可复用验证素材（隔离目录，随时可续测）**：
  - 6 房湖岛新鲜基准档：`C:\Users\admin\IronTide\.validation\slot1-perf-20261130\fresh_isleland_slot1.itsave`
  - ABBA 原始汇总：`C:\Users\admin\IronTide\.validation\slot1-perf-20261130\abba-s1-s7\summary.json`
  - 原生剖析样本：`C:\Users\admin\IronTide\.validation\slot1-perf-20261130\s1-native-1.5x` 至 `s7-native-1.5x`
- **后续接续入口**：若之后重新启动性能压测，直接以当前已合入 S1–S7 的 `v0.35` 尤复速度 3 代码作为新冻结基线，优先沿第 5 节前四大热点（`HouseAI._manage_base` 尖峰、`Building._tick_unit_queues` 工厂堵门与人口/前置复算、`Unit._move_toward`/`_refresh_target`、`FogOfWar.rebuild` 租约对比）继续逐项推进。
