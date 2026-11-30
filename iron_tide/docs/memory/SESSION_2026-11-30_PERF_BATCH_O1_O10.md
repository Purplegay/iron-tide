# 2026-11-30：0.34 尤复速度 4 逐层剖析与十项独立候选（P0 + O1–O10，9 合入 / 1 判退）

## 基线、剖析与边界

- 冻结来源：2026-11-30 13:09 从当前 0.34 生产工作树冻结 4,038 个脚本/数据/场景/着色器/测试文件至 `../.validation/opt-20261130-1310/source/`（`assets` 与 `.godot/imported` 共享联接），仅隔离副本加两类定时保存守卫；复用 11:41 冻结湖岛 6 房档 `prepare/end.itsave`（345 单位 / 300 建筑 / 5 AI）与 `iron_tide_meta.json`，全程无头、保留玩家席、关闭 Auto W（`auto_w_disabled=true`）、关闭测试末档保存，未触碰玩家原档，不升版、不打包。
- Release 无头 1.5× 基线（`base-headless-1.5x`，宿主其他 CPU 39.4%）：**13.08 FPS，均帧 76.45 ms，P95 111.61 ms**，372 物理步 / 30 s（实际推进 1.238×）。
- Release 无头 1.5× 引擎四阶段拆分（`phases-headless-1.5x`，305 帧）：
  - `physics_begin -> physics_callbacks_end`（物理脚本回调）：**均值 43.30 ms / P95 65.87 ms（44.1%）**
  - `process_begin -> process_callbacks_end`（`_process` 脚本回调）：**均值 36.07 ms / P95 65.80 ms（36.8%）**
  - `process_callbacks_end -> physics_begin`（`_draw` 重绘提交与帧末维护）：**均值 13.25 ms / P95 20.94 ms（13.5%）**
  - `physics_callbacks_end -> process_begin`（PhysicsServer2D 内部步进）：**均值 5.57 ms / P95 8.60 ms（5.7%）**
- 0 报错 Debug `--native-profile` 全函数对照（`native-clean-1.5x` 197 帧 vs `native-after-o10-1.5x` 202 帧）：宿主机存在 6–7 个其他并行 Godot 进程争 CPU，**只用调用次数、局部同进程 ABBA 净耗时和占比作减量证据，不宣称无干扰整帧 FPS/P95 达标**。

## 逐项验证与裁决（9 合入 / 1 判退）

| 编号 | 改动位置与内容 | 实战同输入影子对拍 | 外/内层工作量减量（含 `native-clean` → `native-after-o10` 实测） | 回归测试与裁决 |
|---|---|---|---|---|
| **P0** | `scripts/world/battle.gd`（`_update_power` / `power_build_factor`）：修复 `house_ai` 含 `"ally"` 时的键越界报错；正常供电直接早退 `1.0` | Debug 1.5× 报错 `769 -> 0` | 消除每帧电力错误与正常供电时 3 层嵌套字典查找 | `ai_power_recovery_regression` **120/120**；**已合入** |
| **O1** | `scripts/world/battle_neighborhood.gd`（新增只读 `nearby_structures`）+ `scripts/world/battle.gd`（`_pick_at` 空间网格筛选） | 1,280 次湖岛对拍 **0 差异**；同进程 ABBA `1644.1 -> 199.1 ms` (**-87.89%**) | `Unit.hit_test` `341.5 -> 0.0` 次/帧 (**-100%**，1.22→0.00 ms/f)；`Building.hit_test` `300.0 -> 0.0` 次/帧 (**-100%**，1.46→0.00 ms/f)；零新增维护 | `boarding_cursor_regression` **194/194**；**已合入** |
| **O2** | 隔离试做 `Building.hp_bar_rect()` 按 `(_ra2, frame)` 缓存 | 6,000 次湖岛对拍 0 差异，但 **命中 0 / 6,000**（实机建筑走默认矩形，不走 `shadow_start`） | 无实际工作量减量 | **判退、已还原、未合入生产** |
| **O3** | `scripts/units/progression_expansion.gd`（`tick`）：`unit_expansion_idle` 命中空转记账时跳过重复 `unit._recompute_bonuses()` | 40 物理步 **6,188 / 6,266（98.76%）命中、0 差异**，省 29.57 ms（~0.74 ms/步） | 与 O10 合计 `_recompute_bonuses` `475.0 -> 316.7` 次/帧 (**-33.3%**，2.87→1.51 ms/f)；零新增维护 | `progression_expansion_regression` 929/930、`progression_expansion_2_regression` 1035/1036（唯一失败为基线已有 V3 静态天赋上限检查）；**已合入** |
| **O4** | `scripts/units/allied_abilities.gd`（`tick_actor`）：消除每次单位临时 Array 分配、内联活体判定、空 `special` 快路、合并重复 `state.has` 并展开 `STATUS_TIMERS` | 16,062 次全员 ABBA 对拍 **0 差异**；局部 `30.43 -> 23.17 ms` (**-23.88%**) | `tick_actor` `2.37 -> 1.78 ms/f`；`AlliedAbilities.alive` `2777.4 -> 2062.5` 次/帧 (**-25.7%**)；省 67,310 次数组分配 | 零差异对拍通过；**已合入** |
| **O5** | `scripts/units/convoy_talents.gd`（`tick`）：`HARV` 停驻矿点检测改用现成 `world.ore_neighborhood.nearby` | 925 次湖岛对拍 **0 差异**；同进程 ABBA `277.69 -> 9.22 ms` (**-96.68%**) | `ConvoyTalents.tick` `2.16 -> 0.03 ms/f`；`ResourceNode.is_empty` `1811.1 -> 294.6` 次/帧 (**-83.7%**，0.74→0.12 ms/f)；零新增维护 | `convoy_hero_regression` 矿车光环项全过（15 项失败为基线已有队列名额测试）；**已合入** |
| **O6** | `scripts/world/fog_of_war.gd`（`_scout_covers_firing`）：动态维护 `_max_scout_reach`，用 `battle.neighborhood.nearby` 局部空间查询并首命中早退 | 1,105 次湖岛对拍 **0 差异**（实测 `max_reach=1375.0`）；同进程 ABBA `4015.1 -> 758.9 ms` (**-81.10%**) | 全图扫描 `-82.5%`、`vision_radius` `-88.0%`；`_scout_covers_firing` `2.33 -> 0.49 ms/f` (**-79.0%**) | `fog_scout_cover_regression` 与 `fog_fire_cover_regression` 全通过；**已合入** |
| **O7** | `scripts/ui/shield_readout.gd`（`summary`）：`panel == false` 时按建筑/单位护盾键集合零分配早退 `EMPTY` | 12,846 次全员 ABBA 对拍 **0 差异**；同进程 ABBA `90.96 -> 39.38 ms` (**-56.70%**) | `ShieldReadout.summary` `1.07 -> 0.88 ms/f`；`entries` `91.1 -> 74.0` 次/帧 (**-18.8%**，0.78→0.51 ms/f) | 零差异对拍通过；**已合入** |
| **O8** | `scripts/ui/unit_selection_outline.gd`（`begin`/`capture`/`end`/`clear`）：同步绘制上下文复用，消除 `capture` 内双倍 `eligible()` 与 `get_node_or_null()` | 9,643 次全员对拍 **0 差异**；仅省去查表/资格校验即达 `50.11 ms / 15 帧` | `Outline.eligible` `528.6 -> 98.0` 次/帧 (**-81.5%**，0.65→0.22 ms/f)；`Outline.capture` `1.27 -> 0.85 ms/f` (**-33.1%**) | 零差异对拍通过；**已合入** |
| **O9** | `scripts/world/battle.gd`（`actor_visible_to`）：缓存 `is_unit`/`special`，空 `special` 跳过隐身链，前置 `GHOST`/`commando_hero_v2`/`is_naval` 与无临时 `{}` 字典分配 | 23,565 次六阵营敌对 ABBA 对拍 **0 差异**；同进程 ABBA `92.69 -> 63.79 ms` (**-31.18%**) | `actor_visible_to` `5.15 -> 3.84 ms/f` (**-25.4%**)；`infiltration.hidden` `-80.4%`、`tanya.hidden` `-93.1%`、`NavalContact.submerged` `-94.1%` | `fog_rules_regression` 通过、`progression_expansion_2_infiltration_regression` **199/199**；**已合入** |
| **O10** | `scripts/units/unit.gd`（`_recompute_bonuses`）：普通单位内联免跨脚本调用 `TankHero.speed` / `progression_expansion.speed` 并免临时 `{}` 字典 | 13,733 次全员 ABBA 对拍 **0 差异**；同进程 ABBA `267.80 -> 225.31 ms` (**-15.87%**) | `TankHero.speed` `-95.7%`（0.47→0.03 ms/f）、`progression.speed` `-96.2%`（0.74→0.09 ms/f） | 零差异对拍通过；**已合入** |

## 剩余主要热点与下一步

重采样（`native-after-o10-1.5x`）显示剩余前几座大山为：
1. `Unit._physics_process`（61.83 ms/f 含子，4.32 ms/f 自耗）：顶部 ~35 次稀疏 `special.has()` 与 `["V3ROCKET","DMISL","CMISL"]` 临时数组；`_process_combat`（11.38 ms/f）、`_refresh_target`、`_fire_shot`、`UnitLogistics.tick`。
2. `Building._process`（14.83 ms/f）：`building_damage_fire` / `building_repair_indicator` 全员 300 栋每帧 `_process` 可改为按需启停；`_tick_unit_queue` / `_acquire_target` / `_draw`。
3. `FogOfWar.rebuild`（12.51 ms/f）：视野收集、`_unit_vision_radius`、`_hold_vacated_scouts`、`_expire_held_sight`、`SightBatch.rasterize`。
4. `HouseAI._process`（10.51 ms/f）与 `Battle._draw_hp_overlay`（8.32 ms/f，内含 `Unit.buff_entries` 2.74 ms/f 尤其是 `expansion_2_air` / `progression_expansion_2.entries`）。
5. **全画质双档（1× 60 FPS / 1.5× 30 FPS）正式有头验收尚未执行**（需宿主无其他并发引擎且经用户同意有头验收后再跑完整对照）。
