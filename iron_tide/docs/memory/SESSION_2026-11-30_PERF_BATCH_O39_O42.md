# 开启 Auto W 主干优化第五批（O39–O42，4 合入 / 0 判退）

- **日期**：2026-11-30
- **验证口径**：严格开启 Auto W（`--include-auto-w`，核验 `auto_w_disabled=false`），隔离湖岛 6 房满编档（345 单位 / 300 建筑 / 5 AI），禁用测试进程自动存档与远征检查点；与历史关闭 Auto W 组严格分列、不混比。
- **隔离基准与源码**：`c:\Users\admin\IronTide\.validation\opt-20261130-1310\source`；同源生产已同步全部 15 个文件。

## 一、本批四项独立优化与同进程实战 ABBA 对拍（`o39_o42_shadow.tscn`，EXIT=0）

| 编号 | 改动内容与实际文件 | 样本规模 | 差异数 | 旧耗时 (ms) | 新耗时 (ms) | 局部净变化 | 结论 |
|---|---|---:|---:|---:|---:|---:|---|
| **O39** | `Battle._units_for_side(owner)` 阵营单位桶（复用 `invalidate_ai_population()` 置脏 + `units.size()` 校验）与 `ai_unit_dispatch._begin` 去 `waiting.keys()` 分配并内联活体；同步切换 `skirmish_assembly.park`、`skirmish_operations.staff_soviet_defense`/`staff_yuri_power`、`ai_base_access.inspect`、`house_ai.run_decisions`、`retail_skirmish.recruit`、`retail_team_planner.recruit`、`skirmish_campaign.eligible`/`guards`/`wave`、`skirmish_economy.miners` | 300 轮 | **0** | 38.831 | 7.504 | **−80.7%** | 合入 |
| **O40** | `skirmish_tactics.gd::fighter` 标量/字段前置（`side`/`embarked_in`/`_dead`/`hp`/`is_harvester`/`repairing`），去临时数组 | 17,250 次 | **0** | 54.594 | 47.211 | **−13.5%** | 合入 |
| **O41** | `unit.gd` 缓存 `_has_bonus_uid_hook` / `_is_deploying_infantry`、`_process_harvester` `_ore_block` 非空守卫、`_recompute_bonuses` 去掉无效 `only_v1` 分支并前置 `BattleRequest.combat_context.is_empty()` | 17,250 次 | **0** | 42.892 | 32.333 | **−24.6%** | 合入 |
| **O42** | `AlliedAbilities.frozen` 静态活跃候选集 `_frozen_candidates` O(1) 门控与自清理，接入 `allied_abilities.gd`（`teleport`/`special_shot`）、`yuriko.gd`（`chrono_left`）与 `battle_snapshot.gd` 读档注册 | 38,700 次 | **0** | 13.562 | 4.244 | **−68.7%** | 合入 |

## 二、同源 30 秒三场重采样对账（O38 → O42，全 0 报错、`auto_w_disabled=false`）

### 2.1 原生 1.5× 函数级实测（`auto-w-after-o38-native-1.5x` → `auto-w-after-o42-native-1.5x`）
- **运行概况**：
  - O38：0 报错，213 帧，`gp_self=87.36 ms/f`，`logic_mean=63.31 ms/step`，`steps=213`，`sim=42.49s`，宿主机 `otherCPU=40.4%`
  - O42：0 报错，199 帧，`gp_self=92.20 ms/f`，`logic_mean=69.50 ms/step`，`steps=199`，`sim=39.73s`，宿主机 `otherCPU=44.1%`（背景负载升高 +3.7pp，未改动对照组 `Unit._physics_process` 自耗被动拉长 +6.6%、`AlliedAbilities.tick_actor` +13.9%）
- **目标函数调用量与每帧耗时（不受单核绝对抖动影响的确定性减量显著）**：
  - `Battle.actor_alive`：调用 **`3,886.2 → 2,758.4/f`（−29.0%，自 O33 的 7,098.8/f 累计 −61.1%）**，自耗 `2.150 → 1.745 ms/f`（−18.9%）
  - `AlliedAbilities.frozen`：自耗 `0.330 → 0.187 ms/f`（−43.2%），含子 **`0.530 → 0.187 ms/f`（−64.6%）**
  - `AlliedAbilities.alive`：调用 `1,491.6 → 1,427.5/f`（−4.3%）
  - `skirmish_campaign.eligible`：调用 `123.1 → 60.2/f`（−51.1%），含子 `0.395 → 0.189 ms/f`（−52.0%）
  - `skirmish_tactics.fighter`：调用 `412.5 → 319.0/f`（−22.7%）
  - `skirmish_economy.miners`：自耗 −75.4%，含子 `0.276 → 0.133 ms/f`（−51.9%）
  - `skirmish_assembly.park`：自耗 −43.5%，含子 `0.398 → 0.273 ms/f`（−31.3%）
  - `skirmish_campaign.guards` / `wave`：含子分别 −36.0% / −28.9%
  - `ai_base_access.inspect`：自耗 −57.4%，含子 −26.5%
  - `house_ai.run_decisions`：自耗 −72.7%，含子 **`8.267 → 7.452 ms/f`（−9.9%）**
  - `retail_team_planner.recruit`：自耗 −71.4%，含子 −18.3%

### 2.2 Release 无头双档摸底（30s，`--frame-only --include-auto-w --host-cpu`，0 报错）
- **1.5× 主压力档**：`12.63 FPS`，P50 `77.89 ms`，P95 `117.76 ms`，>33.33ms 慢帧 `372/380`（97.9%），实际物理步 `370`，模拟推进 `73.91s`，`auto_w_disabled=false`，宿主机 `otherCPU=34.6%`（O38 为 `31.8%`）
- **1.0× 档**：`14.46 FPS`，P50 `67.39 ms`，P95 `97.91 ms`，>16.67ms 慢帧 `428/434`（98.6%），实际物理步 `412`，模拟推进 `55.02s`，`auto_w_disabled=false`，宿主机 `otherCPU=36.3%`（O38 为 `28.5%`）
- **说明**：宿主机外部常驻 Godot 进程导致 `otherCPU` 处于 `34.6%–44.1%` 波动高位，本轮不以跨轮绝对整帧 FPS/P95 宣称提速，亦未做干净宿主全画质有头双档正式验收。

## 三、O42 后剩余核心自耗热点（下一批 O43+ 攻关方向）
1. `AlliedAbilities.tick_actor`（`self=1.414`, `inc=1.757`, `634.3/f`）：建筑带 `brutal_shield` 穿透空字典快路、单位带已归零 `reveal: 0.0` 穿透。
2. `Unit._fire_shot`（`self=1.686`, `inc=3.079`, 仅 `2.8/f`）：单次耗时 ~1.1 ms，重点拆解发射期分配与回调。
3. `Unit._slide_across_bridge_layers`（`inc=2.378`, `65.6/f`）与 `Unit._traffic_collision_exceptions`（`inc=1.244`, `65.7/f`）：无高架桥地图仍频繁执行分层滑移与碰撞例外。
4. `FogOfWar.rebuild`（`inc=13.381 ms/f`）、`Battle.actor_alive`（`2,758.4/f`, `1.745 ms/f`）、`Battle._draw_hp_overlay`（`inc=7.814 ms/f`）。
