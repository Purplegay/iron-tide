# 开启 Auto W 主干优化第四批（O34–O38，4 合入 / 1 判退）

## 1. 背景与口径
- **执行日期**：2026-11-30
- **验证口径**：全程在**开启 Auto W（`--include-auto-w`，`auto_w_disabled=false`）**口径下推进；隔离关闭普通自动存档与远征定时检查点；严格分列调用量、同进程 ABBA 局部净耗时、原生采样自耗/含子、Release 无头整帧（FPS/P95/慢帧/物理步/模拟推进）及宿主背景 CPU（`otherCPU`）。
- **调用归因证据**：先以 `--alive-branches`（30s，湖岛满编 `end.itsave`）抓出 `Battle.actor_alive`（原 `7,098.8/f`，自耗 `4.184 ms/f`）与 `AlliedAbilities.alive`（原 `1,928.9/f`，自耗 `1.055 ms/f`）的真实前 30 大调用点，定位 8 处全图 300 栋建筑扫描、`Battle.ai_living_count`、`tank_hero.tick_world` 3× 重复校验、`soviet_specials.draw_status` 100% `null` 校验及 `AttackCooldownIndicator` 敌军建筑空跑。
- **结论**：本批共验证 5 项独立候选，**4 项（O34、O35、O36、O38）经同输入实战 ABBA 0 差异且局部净耗时确证大幅下降后直接合入生产**；**1 项（O37 `Battle._update_depth_order` 静止地面单位快路，0 差异但反慢 +33.4%）严格判退并还原隔离**。

---

## 2. 逐项改动、同输入 ABBA 对拍与合入明细

| 编号 | 生产入口 | 核心改动 | 实战 ABBA 对拍（湖岛满编 `end.itsave`） | 状态 |
| :--- | :--- | :--- | :--- | :--- |
| **O34** | `scripts/buildings/building.gd`（`_process`） | 新增 `_last_proc_hp`，仅在 `hp != _last_proc_hp`、首帧或有 `occupants` 时才调用 `_body_damage_frame()`，消除 O31 引入的稳态每帧 `_body_damage_frame()` / `_civilian_garrison_shadow_start()` 空跑 | `18,000` 次，**0 差异**，`15.031 → 5.120 ms`（**−65.9%**） | **已合入** |
| **O35** | `scripts/world/skirmish_tactics.gd::committed`、`scripts/world/battle.gd::limit_reason`、`scripts/units/peregrine_cards.gd::parked`、`scripts/world/skirmish_economy.gd`（`refineries`/`miners`/`replace_miners`）、`scripts/world/skirmish_power.gd`（`margin`/`pending`）、`scripts/world/skirmish_assembly.gd::production_lanes`、`scripts/world/house_ai.gd::run_decisions`、`scripts/world/ai_base_access.gd`（`inspect`/`sellable`） | 8 处全图 300 栋 `buildings` 扫描全部复用 `Battle._buildings_for_side(owner)` 阵营分桶，并去 `refineries`/`house_ai` 的 `.filter(func(...))` 闭包分配与 `sellable` 的 `WallArt.is_wall` 重复解析 | `720` 次多阵营复合查询，**0 差异**，`92.471 → 20.940 ms`（**−77.4%**） | **已合入** |
| **O36** | `scripts/units/tank_hero.gd::tick_world`、`scripts/units/soviet_specials.gd::draw_status`、`scripts/world/battle.gd::_draw_hp_overlay` | `tank_hero.tick_world` 建筑扫描切 `_buildings_for_side("ally")`，单位 2 轮 3× `actor_alive` 合并为单次校验并复用 `alive_units`；`soviet_specials.draw_status` 前置 `squid != null` 消除 100% `null` 活体校验；`_draw_hp_overlay` 建筑冷却图标补齐 `if b.side == "ally":` 门控 | `17,250` 次，**0 差异**，`37.874 → 28.475 ms`（**−24.8%**） | **已合入** |
| **O37** | `scripts/world/battle.gd::_update_depth_order` + `unit.gd` | 尝试为静止地面单位缓存 `_depth_x/_depth_y/_depth_angle/_depth_z` 跳过深度重算 | `20,700` 次 0 差异，但 `20.375 → 27.187 ms`（反慢 **+33.4%**，因门控表达式比 3 次浮点乘法更贵） | **判退还原** |
| **O38** | `scripts/world/battle.gd::ai_living_count` | 单位计数内联活体字段校验（免每帧 ~500 次跨方法 `actor_alive` 与类型分派）；建筑计数前置 `not factory.production.is_empty()` 跳过 95% 非生产建筑 | `38,700` 次，**0 差异**，`21.333 → 14.337 ms`（**−32.8%**） | **已合入** |

---

## 3. 开启 Auto W 同源 30s 重采样对账（0 脚本报错，`auto_w_disabled=false`）

### 3.1 原生函数采样（`auto-w-after-o33-native-1.5x` → `auto-w-after-o38-native-1.5x`）
> **宿主背景说明**：O33 期间 `otherCPU=47.8%`，O38 期间 `otherCPU=40.4%`（未改动对照 `AutoW.tick` 自耗变化 `−13.2%` / 含子 `−7.6%`）。本轮目标函数在**完全不受 CPU 争用影响的每帧调用量**上出现断崖式下跌，且目标含子降幅远超背景波动：

| 函数 | 每帧调用（O33 → O38） | 调用变化 | 原生自耗 ms/f | 原生含子 ms/f（O33 → O38） |
| :--- | :--- | :--- | :--- | :--- |
| `world/battle.gd::Battle.actor_alive` | `7,098.8 → 3,886.2` | **−45.3%** | `4.184 → 2.150` (**−48.6%**) | `4.184 → 2.150` (**−48.6%**) |
| `units/allied_abilities.gd::AlliedAbilities.alive` | `1,928.9 → 1,491.6` | **−22.7%** | `1.055 → 0.696` (**−34.0%**) | `1.055 → 0.696` (**−34.0%**) |
| `buildings/building.gd::Building._body_damage_frame` | `343.3 → 89.9` | **−73.8%** | `0.291 → 0.090` (**−68.9%**) | `0.633 → 0.184` (**−70.9%**) |
| `buildings/building.gd::Building._civilian_garrison_shadow_start` | `421.3 → 169.6` | **−59.7%** | `0.067 → 0.028` (**−58.2%**) | `0.149 → 0.056` (**−62.1%**) |
| `world/battle.gd::Battle.limit_reason` | `12.9 → 11.9` | −8.2% | `0.126 → 0.021` (**−83.7%**) | `0.562 → 0.114` (**−79.7%**) |
| `world/skirmish_tactics.gd::committed` | `2.0 → 1.9` | −4.5% | `0.149 → 0.038` (**−74.4%**) | `0.544 → 0.111` (**−79.6%**) |
| `world/skirmish_economy.gd::refineries` | `0.8 → 0.8` | −8.3% | `0.002 → 0.006` | `0.306 → 0.068` (**−77.8%**) |
| `world/skirmish_power.gd::margin` | `0.7 → 0.7` | −7.9% | `0.054 → 0.009` (**−83.9%**) | `0.236 → 0.056` (**−76.3%**) |
| `world/skirmish_assembly.gd::production_lanes` | `0.5 → 0.5` | −1.3% | `0.043 → 0.013` (**−69.0%**) | `0.174 → 0.058` (**−66.8%**) |
| `units/peregrine_cards.gd::parked` | `0.9 → 0.9` | −4.2% | `0.132 → 0.032` (**−76.0%**) | `0.515 → 0.146` (**−71.6%**) |
| `units/tank_hero.gd::tick_world` | `1.0 → 1.0` | +0.0% | `0.444 → 0.303` (**−31.7%**) | `1.532 → 0.849` (**−44.6%**) |
| `world/battle.gd::Battle.ai_living_count` | `20.9 → 19.2` | −8.1% | `0.483 → 0.741` | `1.477 → 0.960` (**−35.0%**) |
| `world/house_ai.gd::run_decisions` | `0.8 → 0.8` | −0.6% | `0.306 → 0.143` (**−53.1%**) | `11.527 → 8.267` (**−28.3%**) |
| `world/house_ai.gd::_manage_base` | `0.3 → 0.3` | −11.7% | `0.003 → 0.002` | `6.048 → 4.095` (**−32.3%**) |
| `ui/attack_cooldown_indicator.gd::paint` / `state` | `83.9 → 61.2` | **−27.1%** | `0.125 → 0.102` (**−18.0%**) | `0.403 → 0.341` (**−15.5%**) |
| `units/soviet_specials.gd::draw_status` | `99.7 → 105.7` | +6.0% | `0.086 → 0.091` | `0.270 → 0.217` (**−19.6%**) |
| `world/battle.gd::Battle._draw_hp_overlay` | `1.0 → 1.0` | +0.0% | `1.658 → 1.534` (−7.5%) | `8.500 → 7.329` (**−13.8%**) |
| *(未改动参考)* `units/auto_w.gd::AutoW.tick` | `39.9 → 40.2` | +0.7% | `0.081 → 0.071` (−13.2%) | `0.913 → 0.844` (−7.6%) |

### 3.2 Release 无头摸底（`--include-auto-w --release-template --frame-only --host-cpu`，0 报错）
- **1.5× 档**（`auto-w-after-o38-release-1.5x`）：`13.67 FPS`，P95 `100.97 ms`，慢帧 `401/411`（`97.6%`，预算 33.33 ms），实际物理步 `400`，模拟推进 `79.96 s`（`2.660×`），`auto_w_disabled=false`，宿主 `otherCPU=31.8%`。
- **1× 档**（`auto-w-after-o38-release-1x`）：`15.06 FPS`，P95 `93.43 ms`，慢帧 `450/452`（`99.6%`，预算 16.67 ms），实际物理步 `426`，模拟推进 `56.81 s`（`1.893×`），`auto_w_disabled=false`，宿主 `otherCPU=28.5%`。
- **未验证范围**：宿主机仍有外部常驻 Godot 进程（`otherCPU 28.5%–40.4%`），本轮绝对 FPS/P95 仅作摸底记录、不作跨轮硬比，亦未作干净宿主全画质有头验收；距离全画质 1× 60 FPS / 1.5× 30 FPS 目标仍有显著差距。

---

## 4. 下一批（O39+）攻关方向
1. **按阵营单位分桶（`_units_for_side`）**：`alive-ranking.json` 中剩余前 15 名大户绝大多数是遍历全图 345 个 `world.units` 只查单个 `house_id`（`skirmish_operations.gd::staff_soviet_defense`、`ai_base_access.gd::inspect`、`house_ai.gd::run_decisions`、`retail_skirmish.gd::available`、`skirmish_campaign.gd::eligible`、`skirmish_assembly.gd::park`、`ai_unit_dispatch.gd::_begin`），引入阵营单位分桶后可再砍掉 40%+ 剩余 `actor_alive`！
2. **`Unit._fire_shot`（自耗 `2.425 ms/f`，仅 `3.3/f`）**：每次开火耗时高达 ~`0.73 ms`（排查热点开销来源）。
3. **`Unit._physics_process`（自耗 `4.465 / 含子 59.178 ms/f`）与 `Unit._recompute_bonuses`（`1.552 ms/f`）与 `FogOfWar.rebuild`（`12.767 ms/f`）**。
