# Auto W 轮询节拍、`firing_soon` 窗口修复与内外层性能优化（2026-12-01）

## 问题与查实机制
1. **墙钟限流撞上尤复速度 4（`BattleClock.NORMAL_SCALE = 2.0`）**：
   - `scripts/units/auto_w.gd` 原在 `tick()` 中按 `delta / maxf(1.0, Engine.time_scale)` 扣减 `auto_w_think`。
   - 战场切换至尤复速度 4（`BattleClock.NORMAL_SCALE = 2.0`）且 `BattleFramePacing.LOGIC_HZ = 15` 后，正常 `1×` 倍速下 `Engine.time_scale = 2.0`、`1.5×` 下 `Engine.time_scale = 3.0`，导致 `1×` 也被当成 2 倍速快进限流，每次评估被拉长至 4 个物理步（`1×` 下 `0.533` 游戏规则秒、`1.5×` 下 `0.800` 游戏规则秒）。
2. **`firing_soon` 窗口与轮询周期严重失配**：
   - `firing_soon()` 与防御建筑 `ap_focus_fire` 分支仍写死比较 `<= INTERVAL`（`0.25` 规则秒），远小于实际轮询跨越的 `0.533` / `0.800` 规则秒，且 `Unit._physics_process` / `Building._physics_process` 中 `AutoW.tick` 先于冷却扣减执行。
   - 造成集火、双炮校准、电弧链、额外齐射、防空扇幕、曳光标记、哨位、镜像、双星、压舱、观察线、牵引弹头等所有开火前触发类 W 技能在 `1×` 下约一半开火轮次漏检、`1.5×` 下约 60%–75% 漏检。
3. **2 步响应恢复后的性能保障（外层 + 内层全链路优化）**：
   - 仅将轮询由 4 步恢复为 2 步且未优化时（`A1`），纯 Auto W 满编轮询耗时从 `285.4 us/step` 反弹至 `473.8 us/step`（+66.0%）。
   - 逐层归因后确认三大开销来源：① 外层 `unit.gd` 经典模式空进 `tick()` 及 `tick()` 每步非常量化 `meta`、重复时钟计算、无技能单位空进 `evaluate()`；② 内层 `evaluate()` 对占 70%–80% 的冷却中/持续中单位先查科技数组、偏好字典、`get_tree()`、`UnitSkillLayout.index()`、`frozen()`、`power_disabled_reason()` 与 `ability_ready()`，且 `firing_soon()` 把 `actor_visible_to`/`_weapon_target_valid`/`_weapon_aligned` 排在标量 `_cd_timer <= window` 之前；③ `contact_cells()` 遍历全图 600+ 单位/建筑（含友军、同盟 AI、中立建筑、空军与乘客）并构造 `Vector2i` 键，且 `ap_shock_pulse`/`ap_tesla_chain` 分配临时数组与闭包而不短路。

## 实际修改入口
- `iron_tide/scripts/units/auto_w.gd`：
  - **节拍与窗口修复**：新增 `_sync_clock()` 单帧/单速静态缓存（按 `(Engine.time_scale, Engine.physics_ticks_per_second)` 缓存 `_cached_inv_div`、`_cached_think_steps`、`_cached_fire_window`），以 `think_divisor() = maxf(1.0, Engine.time_scale / BattleClock.NORMAL_SCALE)` 按玩家倍速限流（15 Hz 下 `1×`/`1.5×` 均为每 2 步 / 7.5 Hz 墙钟），并将 `firing_window() = maxf(INTERVAL, _think_steps() * step_rule + 0.001)` 接入单位、天启 `R3APOC` 及防御建筑/驻军 `ap_focus_fire`。
  - **外层减负**：常量化 `StringName` 键 `&"auto_w_think"` / `&"auto_w_contacts"`；`tick()` 拆出强类型 `Unit` 快路径（复用 `_is_ally`、`_cached_instance_id`、`s.is_empty()` 门控），且对非装载无技能单位（`embarked_in == null and skills.is_empty()`）直接跳过 `evaluate()`（完整保留装载单位 `auto_w.embarked_rejected` 计数语义）。
  - **内层 `evaluate()` 与 `firing_soon()` 剪枝**：新增 `_resolve_unit_w()` 配合 `Unit._auto_w_slot`/`_auto_w_ab`（带长度+引用校验防脏）O(1) 命中 W 槽位；拿到 `Ability` 后**立刻前置 `ability.active_left > 0.0 or ability.cd_left > 0.0` 早退**（建筑同理前置 `tesla_pulse.left > 0.0`）；用 `unlocked.get("ally").has(TECH)`、`_frozen_candidates.is_empty()`、`_has_powered_by`、`s.is_empty()` 消除常态多余子调用；`firing_soon()` 将 `attack_target == null` 与 `_cd_timer > window` 标量快路前置，且 `_tactical_set`/`_expansion_set` 仅对实际消费 `can_fire` 的卡牌调用 `firing_soon()`。
  - **内层 `contact_cells()` 与短路查询**：改用 `world._units_for_side()` / `world._buildings_for_side()` 仅遍历敌对阵营地面活体单位与建筑（完全跳过友军、同盟 AI、中立建筑、空军与乘客），格子键改用整型编码消除 `Vector2i` 分配；新增零分配早退 `has_ground_enemies()` 供单位/建筑 `ap_shock_pulse` 与 `ap_tesla_chain` 使用。
- `iron_tide/scripts/units/unit.gd`：
  - 新增 4 个轻量 W 槽位缓存字段（`_auto_w_slot`/`_auto_w_ab`/`_auto_w_sig_len`/`_auto_w_sig_hero`，零存档变更）；
  - 第 1584 行外层调用点加 `BattleRequest.extensions_enabled()` 门控，经典模式 100% 跳过 `_AUTO_W.tick()`；
  - `ability_ready()` 消除 `[Ra3Expansion.BEAM, Ra3Expansion.TOGGLE]` 每次调用的临时数组分配。
- `iron_tide/tests/auto_w_regression.gd`、`iron_tide/tests/auto_w_maneuvers_cases.gd`：
  - 对齐 3× 限流断言至 `BattleClock.NORMAL_SCALE * 3.0`，补齐既有冻结夹具 `AlliedAbilities.register_frozen_candidate(...)` 注册，新增 `1×` / `1.5×` × `15 Hz` 节拍校验与全相位 `firing_soon` 零漏检回归断言。

## 验证方法与证据
1. **同源 6 轮对称 ABBA 满编基准（360+ 单位 / 300 建筑，含 115 友军单位 + 12 防御塔，1.5× 15 Hz，无头隔离环境）**：
   - **行为一致性**：`A1`（2 步未优化）与 `B`（2 步全优化）120 步真实施放完全一致（`29` 次：`TESLA_W:12, ap_focus_fire:4, ap_shock_pulse:12, ap_smoke:1`，0 差异）；对照旧 4 步慢速 `A0`（`27` 次，`ap_focus_fire` 仅 `2` 次，漏检 50%）。
   - **纯 Auto W 轮询开销（含周期性 `contact_cells` 重建）**：
     - `A0`（旧 4 步慢速）：`287.7 / 283.1` → 均 **`285.4 us/step`**
     - `A1`（2 步未优化）：`468.2 / 479.4` → 均 **`473.8 us/step`**
     - `B`（2 步内外层全优化）：`151.7 / 162.0` → 均 **`156.9 us/step`**（较 `A1` **−66.9%**，较旧 4 步慢速 `A0` 仍反降 **−45.0%**）
   - **`contact_cells` 单次重建与装桶量**：
     - 装桶对象：`606 → 176`（**−71.0%**）
     - 单次重建耗时：`A0 225.5 us` / `A1 253.7 us` → **`B 110.4 us`**（较 `A1` **−56.5%**，较 `A0` **−51.0%**）
   - **含 120 步真实技能施放总耗时**：`A0 2,633.5 us/step` / `A1 2,913.1 us/step` → **`B 2,349.2 us/step`**（较 `A1` **−19.4%**，较 `A0` **−10.8%**）。
2. **无头隔离回归（Godot 4.7.2，独立 `CodexIronTideValidation` 存档）**：
   - `auto_w_regression`：**450 / 450 全通过（0 失败）**
   - `auto_w_benchmark_isolation`（开启态）：**4 / 4 全通过（0 失败）**
   - `auto_w_benchmark_isolation`（`IRON_DISABLE_AUTO_W=1` 关闭态）：**6 / 6 全通过（0 失败）**
   - 注：复验时因工作区并行会话新增的 `sparkcore_hero.gd` / `tungsten_hero.gd` 临时解析报错影响全仓导入，回归在不含该并发未完成文件的干净隔离项目快照中执行并确证本改动零报错。
3. **待验证范围**：有头实机多倍速下 Auto W 施放手感，以及全仓并发会话收尾后与完整开启 Auto W 30s 满编压测的整帧对账（按规范，Auto W 耗时独立计量，不混入关闭 Auto W 的系统对照）。
