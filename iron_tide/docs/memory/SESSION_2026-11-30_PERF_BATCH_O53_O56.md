# 开启 Auto W 主干优化第八批（O53–O56，4 合入 / 0 判退）

- **日期**：2026-11-30
- **验证口径**：严格开启 Auto W（`--include-auto-w`，核验 `auto_w_disabled=false`），隔离湖岛 6 房满编档（345 单位 / 300 建筑 / 5 AI），禁用测试进程自动存档与远征检查点；与历史关闭 Auto W 组严格分列、不混比。
- **隔离源码与生产同步**：`c:\Users\admin\IronTide\.validation\opt-20261130-1310\source` 与生产 `c:\Users\admin\IronTide\iron_tide` 已同步全部 6 个文件。
- **附注调研结论**：剖析确认 `Unit._fire_shot` 单次自耗高（`~2.0 ms/f`）是因为 `ra2_inviso` 弹药在 `add_child(p)` 触发 `Projectile._ready()` 时同步执行 `_explode()`（`1.909 ms/f`），被 Godot 原生采样计入 C++ `add_child` 调用方 `self_ms`，并非 `_fire_shot` 自身低效，故未误改 `_fire_shot`。

## 一、本批四项独立优化与同进程实战 ABBA 对拍（`o53_o56_shadow.tscn`，EXIT=0）

| 编号 | 改动内容与实际文件 | 样本规模 | 差异数 | 旧耗时 (ms) | 新耗时 (ms) | 局部净变化 | 结论 |
|---|---|---:|---:|---:|---:|---:|---|
| **O53** | `world/ai_bridge_repair.gd::tick` 先筛选待修可见 `CABHUT` 桥头小屋（无待修直接早退），再按友方阵营桶查已分派与工程师，并用 `const Operations = preload(...)` 取代循环内 `load(...)` | 300 次 | **0** | 429.044 | 321.019 | **−25.2%** | 合入 |
| **O54** | 剩余 AI 广扫全量切阵营桶并内联活体：`skirmish_operations.gd`（`targets` / `count` / `enqueue` / `limited_navy_turn` / `train_navy`）、`ai_base_access.gd`（`lanes`）、`skirmish_tactics.gd`（`visible_opponents` 去 `.filter` 闭包、`visible_kirovs`、`base_threat`、`attack_position` 去 645 元素拼接与闭包） | 150 轮 | **0** | 671.234 | 443.846 | **−33.9%** | 合入 |
| **O55** | `world/fog_of_war.gd::rebuild` 分离单位/建筑循环、内联活体判断并复用静止 `prev_scouts` 字典（省掉每次 rebuild ~645 次 `Battle.actor_alive` 调用与大数组拼接） | 40 轮 | **0** | 117.326 | 99.204 | **−15.4%** | 合入 |
| **O56** | `ui/attack_cooldown_indicator.gd` `paint` / `state` 前置 `unit.side != "ally"` 并内联活体，绕过非友方实体调 `AlliedAbilities.alive` | 25,800 次 | **0** | 17.888 | 10.596 | **−40.8%** | 合入 |

## 二、同源 30 秒三场重采样对账（O51 → O56，全 0 报错、`auto_w_disabled=false`）

### 2.1 原生 1.5× 函数级实测（`auto-w-after-o51-native-1.5x` → `auto-w-after-o56-native-1.5x`）
- **运行概况**（注明宿主竞争差异）：
  - O51：0 报错，249 帧，`gp_self=74.84 ms/f`，`logic_mean=53.28 ms/step`，`steps=249`，`sim=49.79s`，宿主机 `otherCPU=30.0%`
  - O56：0 报错，221 帧，`gp_self=83.42 ms/f`，`logic_mean=61.06 ms/step`，`steps=221`，`sim=44.12s`，宿主机 `otherCPU=31.6%`（未改动对照 `AutoW.tick` 含子被动拉长 +14.3%）
- **逆风下仍确证大幅削减的确定性调用量与含子**：
  - `Battle.actor_alive`：调用 **`3,091.9 → 1,869.7/f`（−39.5%，自 O33 的 7,098.8/f 累计暴跌 −73.7%）**，自耗 **`1.445 → 0.954 ms/f`（−34.0%）**
  - `FogOfWar.vision_radius`：调用 **`348.5 → 22.1/f`（−93.7%）**，含子 `1.461 → 0.133 ms/f`（−90.9%）
  - `ai_bridge_repair.tick`：含子 **`0.782 → 0.458 ms/f`（−41.5%）**
  - `skirmish_operations.targets`：自耗 −26.0%，含子 **`1.454 → 1.148 ms/f`（−21.0%，按单次折合 −39.3%）**
  - `skirmish_operations.count`：含子 **`0.097 → 0.014 ms/f`（−85.4%）**
  - `skirmish_operations.train_navy`：自耗 **−63.1%**，含子 −11.2%
  - `ai_base_access.lanes`：含子 **`0.106 → 0.065 ms/f`（−38.7%）**
  - `skirmish_tactics.visible_opponents`：含子 **`0.525 → 0.453 ms/f`（−13.7%）**；`attack_position` 自耗 **−39.4%**

### 2.2 Release 无头双档摸底（30s，`--frame-only --include-auto-w --host-cpu`，0 报错）
- **1.0× 档**：**`15.79 FPS`**（O51 `14.15 FPS`，同 `otherCPU` 36.5% vs 36.9% 提升 **+11.6%**），P50 `62.74 ms`，P95 `98.55 ms`，>33.33ms 慢帧 `427/474`（90.1%，O51 96.7%），实际物理步 `421`，模拟推进 `56.18s`，`auto_w_disabled=false`，宿主机 `otherCPU=36.5%`
- **1.5× 主压力档**：`11.84 FPS`，P50 `80.59 ms`，P95 `132.79 ms`，>33.33ms 慢帧 `344/356`（96.6%），实际物理步 `343`，模拟推进 `68.56s`，`auto_w_disabled=false`，宿主机 `otherCPU=42.2%`（较 O51 `27.6%` 飙升 +14.6pp，不作跨轮绝对帧率硬比）
- **未验证范围**：宿主机外部常驻 Godot 进程导致 `otherCPU` 在 `31.6%–42.2%` 剧烈波动；尚未进行干净宿主全画质有头 1× 60 FPS / 1.5× 30 FPS 正式验收。

## 三、O56 后剩余核心自耗热点（下一批 O57+ 攻关方向）
1. `Projectile._explode`（`inc=3.482 ms/f`, `3.3/f`）：拆解单次爆炸 ~1.05ms 中的 AOE 目标枚举与弹头结算。
2. `FogOfWar.rebuild` 剩余子阶段：`SightBatch.rasterize`（`1.112`）、`_publish_combat_sight`（`0.698`/`inc=2.233`）、`_apply_live_masks`（`0.659`）、`_expire_held_sight`（`0.644`/`inc=1.465`）。
3. `Battle.actor_visible_to`（`574.6/f`, `inc=2.749`）、`AlliedAbilities.alive`（`1,410.4/f`, `0.661`）、`AlliedAbilities.tick_actor` 单位侧（`443.3/f`, `1.282`）、`Battle._draw_hp_overlay`（`inc=6.598`）。
4. `Unit._physics_process`（`self=4.483`）、`Unit._refresh_target`（`inc=5.541`）、`Unit._slide_across_bridge_layers` / `_traffic_collision_exceptions`（`inc=2.189 + 1.117`）。
