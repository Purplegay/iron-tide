# 2026-11-30：0.34 第二批独立性能候选（O11–O16，6 项合入 / 1 项子方案判退）

## 验证口径与边界

- 承接上一批冻结与基线 [SESSION_2026-11-30_PERF_BATCH_O1_O10.md](SESSION_2026-11-30_PERF_BATCH_O1_O10.md)，复用同一隔离冻结工程 `../.validation/opt-20261130-1310/source/`、隔离湖岛 6 房档 `../.validation/yuri4-two-speed-20261130-114119/prepare/end.itsave`（345 单位 / 300 建筑 / 5 AI）与冻结 `iron_tide_meta.json`。
- 全程无头、隔离存档、关闭定时自动存档与远征检查点、系统组关闭全阵营 Auto W（`auto_w_disabled=true`）；仅在隔离测试 `progression_expansion_2_regression` 复验 Auto W 断言时单独放开 `IRON_DISABLE_AUTO_W`。
- 宿主机本轮仍存在 3 个外部并行 Godot 进程（`PID 15756 / 24020 / 31468`）争用 CPU，**绝不停止外部进程，也不以带外部干扰的整帧 FPS/P95 宣称达标**；本批全部合入均以“同输入实战零差异对拍 + 同进程 ABBA 局部净耗时 + 0 报错 `native-after-o10-1.5x` → `native-after-o16-1.5x` 逐项函数调用量与自耗对账”为据。

## 逐项验证与裁决（O11–O16）

| 编号 | 改动位置与内容 | 实战同输入影子对拍与回归 | 外/内层工作量减量（`native-after-o10` 202 帧 → `native-after-o16` 222 帧） | 裁决 |
|---|---|---|---|---|
| **O11** | `scripts/units/unit.gd`（`MISSILE_UNITS` + `_visual_lift()`）：消除每步临时数组分配，非悬浮地面单位跳过 `hover_motion.lift` | 湖岛 1.5× 13,726 次 ABBA **0 差异**，`26.005 → 17.714 ms`（**-31.9%**）；全分支无头定向单测（14 类单位 × 6 状态）**84/84 0 差异** | `Unit._visual_lift` 自耗 `0.526 → 0.233 ms/f`（**-55.7%**），含子 `1.234 → 1.002 ms/f`；零新增维护 | **已合入生产** |
| **O12** | `scripts/world/battle.gd`（`_update_depth_order`）、`scripts/buildings/building.gd`（`_enter_tree`/`_notification` 脏标记）、`scripts/units/unit.gd`（`is_air_target`）：静止建筑按视角/图幅/增改脏标记整段跳过遍历；内联单位 `projected_z`；无桥图跳过海军 `near_deck`；延迟收集 `GAWEAP`；`is_air_target` 空 `special` 快路 | 湖岛 1.5× 60 帧 ABBA：18,000 次建筑检查 + 20,625 次单位检查 **0 差异**，`70.257 → 58.000 ms`（**-17.4%**） | `Battle._update_depth_order` 含子 `1.669 → 0.990 ms/f`（**-40.7%**）；`DepthLayers.projected_z` `589.5 → 0.3/f`（**-100.0%**）；`Building.depth_anchor` `319.1 → 19.8/f`（**-93.8%**）；`Unit.is_air_target` `952.9 → 623.1/f`（**-34.6%**，含子 `1.072 → 0.464 ms/f`）；`MagnetPull.airborne` `952.9 → 0.0/f`（**-100.0%**） | **已合入生产** |
| **O13** | `scripts/buildings/building_damage_fire.gd`、`scripts/buildings/building_repair_indicator.gd`、`scripts/buildings/building.gd`：移除两类子节点独立 `_process` 回调，由 `Building._process` 在 `_process_building_repair` 之后及提前 `return` 前按需驱动 | 湖岛 1.5× 40 帧全生命周期（受损/起火/维修/冻住/解冻/取消/满血）12,000 次检查 **0 差异**，`child_proc=0`（600 次/帧引擎回调归零），ABBA 推进 `23.177 → 9.794 ms`（**-57.7%**）；官方 `building_fire_regression.tscn` **262/262 全过** | `DamageFire._process` `299.9 → 0.0/f`（**-100%**）；`DamageFire.advance` `242.9 → 1.1/f`（**-99.6%**，含子 `0.325 → 0.009 ms/f`）；`RepairIndicator._process` `299.9 → 0.0/f`（**-100%**）；`RepairIndicator.advance` `299.9 → 0.0/f`（**-100%**，含子 `0.217 → 0.000 ms/f`）；上游 `Building._process` 自耗仅 `+0.275 ms/f`，总含子反降 `14.833 → 14.300 ms/f` | **已合入生产** |
| **O14** | `scripts/units/unit.gd`（`setup` + `_physics_process`）：缓存 14 项只读配置/单位类布尔（`_is_soviet_ra3`, `_has_self_repair`, `_has_powered_by`, `_has_anti_air_weapon`, `_is_missile_unit`, `_is_missile_carrier`, `_base_crushable`, `_deployed_crushable`, `_has_turret`, `_is_crusher`, `_is_underwater_type`, `_is_commando_combat`, `_is_harbinger`, `_is_carrier_or_dest`），单次提取局部 `s: Dictionary` 与 `passive.get("id")`（实测 92.7% 单位 `passive` 为空），meta 名常量化，去临时数组与 `sqrt` | 358 个在场+特殊单位标志比对 **0 差异**；14,283 次物理守卫 ABBA **0 差异**，`80.015 → 26.836 ms`（**-66.5%**）；40 帧真实运行 0 报错 | `Unit._physics_process` 自耗 `4.315 → 3.934 ms/f`（**-8.8%**），含子 `61.832 → 57.819 ms/f`（净省 **-4.01 ms/f**）；`Unit._mv` `841.2 → 336.9/f`（**-60.0%**）；`CommandoCombat.handles` `389.6 → 71.4/f`（**-81.7%**）；`NavalContact.underwater_type` `194.7 → 168.1/f`（**-13.7%**） | **已合入生产** |
| **O15** | `scripts/world/battle.gd`（`aircraft_population` + `SUPPORT_FLIGHTS_SET`）；另实测 `Battle.actor_alive` 去 `is Unit/Building` 静态分派子方案 | `aircraft_population` 7 阵营 280 次 ABBA **0 差异**，`47.278 → 22.452 ms`（**-52.5%**）；`actor_alive` 25,720 次 ABBA 测得去类型版反慢 **+6.5%**（`9.375 → 9.987 ms`） | `Battle.aircraft_population` 含子 `0.662 → 0.349 ms/f`（**-47.3%**）；零维护成本 | `aircraft_population` 与 `SUPPORT_FLIGHTS_SET` **已合入生产**；`actor_alive` 简化子方案 **判退保留原版** |
| **O16** | `scripts/units/unit.gd`（`buff_entries`）、`scripts/units/expansion_visual.gd`、`scripts/ui/unit_status.gd`、`scripts/units/expansion_2_air.gd`、`scripts/units/progression_expansion_2.gd`：前置 `progression_v2`/`side=="ally"`/空结果早退；`expansion_visual.entries` 无扩展/纯 `"side"` 惰性态快路；`unit_status` 去临时数组与空早退；`expansion_2_air` 去临时数组与 `{}` 字典；`progression_expansion_2.entries` 子模块前置分派 | 湖岛 1.5× 10,455 次全员（含 665 条非空及注入边缘态）深比对 ABBA **0 差异**，`244.975 → 171.555 ms`（**-30.0%**）；`progression_expansion_regression` 929/930、`progression_expansion_2_regression` 1035/1036（唯一失败为基线已有 V3 静态天赋上限检查） | `Unit.buff_entries` 含子 `2.770 → 2.178 ms/f`（**-21.4%**）；上游 `Battle._draw_hp_overlay` 含子 `8.321 → 7.165 ms/f`（净省 **-1.16 ms/f**）；`ExpV2.entries` **-52.8%**、`Exp2Air.entries` **-49.9%**、`Exp2Overload.entries` **-100.0%**、`UnitStatus.normalize` **-68.8%**、`Expedition.append_status` **-30.6%** | **已合入生产** |

## 累计重采样总账（`native-after-o10-1.5x` → `native-after-o16-1.5x`，0 报错）

- **全玩法 GDScript 自耗（`gameplay_self_ms/frame`）**：`91.99 → 82.11 ms/f`（单批 **`-10.7%`**，净省 **`-9.88 ms/f`**；相较 `native-clean-1.5x` 90.96 ms/f 累计 **`-9.7%`**）。
- **物理回调均耗（`logic_mean`）**：`67.42 → 61.37 ms/step`（单批 **`-9.0%`**，净省 **`-6.05 ms/step`**），30 秒内推进帧数/物理步由 `202 → 222`（模拟推进 `40.31 → 44.42 s`）。
- **已查实的重要反直觉规律**（供后续避坑）：
  1. 湖岛实战中 99.1% 单位（339/342）与 100% 建筑（300/300）的 `special` 非空（因 AI 写入了 `ai_campaign_role` / `brutal_watch_pos` / `progression_v1` 等键），因此**不能靠 `if not special.is_empty():` 期望大幅短路**；而 `passive.is_empty()` 占比达 **92.7%（317/342）**，单次提取 `passive_id` 收益极高。
  2. `Battle.actor_alive` 现有的 `if actor is Unit` / `if actor is Building` 静态类型分派在 Godot 4 中比直接未类型化属性访问快 6.5%，不得盲目“简化”。
  3. 含 `await RenderingServer.frame_post_draw` 的测试场景（如 `flight_motion_regression.tscn`、`building_repair_visual_regression.tscn`）在 `--headless` 下会永不触发回调而挂起，无头回归需用定向分支脚本或不含该等待的回归（如 `building_fire_regression.tscn`）。

## 剩余主要热点与下一批方向（O17+）

`native-after-o16-1.5x` 剩余排名前列热点（均在 `gameplay` 类别）：
1. **`Unit._physics_process`（含子 57.82 ms/f，自耗 3.93 ms/f）**：
   - `Unit._process_combat`（10.77 ms/f）与 `Unit._refresh_target`（7.17 ms/f，107.5 次/帧，含大量 `Battle.actor_alive` 7,898 次/帧 与 `Battle.actor_visible_to` 1,112 次/帧）——可沿「武器选择 → 目标合法性 → 可见性 → 开火」链路深挖减少上游无效候选检查；
   - `Unit._move_toward`（5.54 ms/f）与 `Unit._slide_across_bridge_layers`（2.11 ms/f，自耗 1.00 ms/f，64.8 次/帧）及 `Unit._traffic_collision_exceptions`（0.97 ms/f）；
   - `Unit._fire_shot`（3.43 ms/f，自耗 1.97 ms/f，仅 3.1 次/帧 —— 单次耗时高达 ~1.1 ms，极可能含冷/重复资源查找或音效流查找，重点查！）。
2. **`Building._process`（14.30 ms/f）**：建筑动画帧指纹、炮塔索敌、生产队列与 `Building._draw`（4.66 ms/f）。
3. **`FogOfWar.rebuild`（11.72 ms/f）**：`_hold_vacated_scouts`（1.62 ms/f）、`_expire_held_sight`（1.29 ms/f）、`SightBatch.rasterize`（1.11 ms/f）与侦察者收集。
4. **`HouseAI._process` / `run_decisions`（9.36 ms/f）** 与 **`Unit._draw` / `_draw_pose`（9.01 ms/f）**、**`Battle._draw_hp_overlay`（7.17 ms/f）**。
5. **全画质双档（1× 60 FPS / 1.5× 30 FPS）有头正式验收**：待宿主机无外部并发 Godot 进程且征得用户同意后执行。
