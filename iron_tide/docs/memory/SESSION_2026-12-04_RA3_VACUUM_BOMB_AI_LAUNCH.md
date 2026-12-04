# 2026-12-04 · RA3 苏军真空内爆弹遭遇战 AI 主动发射（v1.00.18.00）

## 1. 问题现象与根因

- 现状：v1.00.13.00 已完成 `R3S_VAC`（真空内爆弹，`sw_type() == "VacuumBomb"`）的建成预警、迷雾位置暴露、充能倒计时、发射警报与原版 EVA 语音；v1.00.16.00 拆分的 `ra3_skirmish_ai.gd` 会按难度建造 `R3S_VAC`。
- 缺口：常规遭遇战 AI 超武发射入口位于 [skirmish_operations.gd](../../scripts/world/skirmish_operations.gd)（L448–464）与 [skirmish_support.gd](../../scripts/world/skirmish_support.gd)（`consider()`），此前仅处理了 `LightningStorm`、`MultiMissile`、`IronCurtain`、`PsychicDominator`、`GeneticConverter`、`ChronoSphere`、`ForceShield`、`SpyPlane`、`PsychicReveal`、`AmerParaDrop`/`ParaDrop`，**遗漏了 `VacuumBomb`**，导致 AI 建好并充满 `R3S_VAC` 后不会主动发射。

## 2. 原版《红色警戒 3：起义时刻》核对依据

数据源：`../refs/ea-modding-support/Uprising/Xml/`（对应本机正版 `RA3 Uprising 1.1`）：

1. **`GlobalData/LogicCommand.xml`（`Command_VacuumBomb`，L1379–1392）**：
   - `Heuristic="PLAYER_AOE_ATTACK"`、`Manager="SKIRMISH_AI"`、`MaxTargetSpeed="0.0"`、`RequireKillTargets="false"`、`MinTargetsHit="10"`，引用武器 `VacuumBombIncrementalWeapon`。
   - 含义：由遭遇战 AI 主动寻找高价值敌方聚集区域施放，优先静止目标（建筑或未移动部队），不要求单发必杀。
2. **`GlobalData/Weapon.xml`（`VacuumBombIncrementalWeapon`，L829–851）与 `Soviet/Props/VacuumBombEffect.xml`（L103–116）**：
   - `RadiusDamageAffects="ALLIES ENEMIES NEUTRALS"`：**全友伤**，建筑脉冲（半径 300 EA = 项目 450 px，每 0.25s 造成 45→15 伤害）与单位吸入（`GatherEjectUpdate` 含 `VEHICLE INFANTRY AIRCRAFT TIME_BOMB`，排除 `UNDER_IRON_CURTAIN`）同样作用于友军。
3. **`GlobalData/SpecialPowerTemplates.xml`（`SpecialPowerVacuumBomb`，L106–116）**：
   - 广播倒计时、敌方发射播 `WarnVacuumImploderLaunched`（已在 v1.00.13.00 接入 `building.gd:4088–4094` 与 `ra2_sfx.gd:248–251`）。
4. **项目实装对齐**：
   - [building.gd](../../scripts/buildings/building.gd)（L4033–4040）：`fire_superweapon()` 要求通过 `SovietSpecials.can_aim_at(self, target)`（地图内且该阵营已探索 `position_explored_by`）。
   - [ra3_soviet_protocols.gd](../../scripts/rules/ra3_soviet_protocols.gd)（`_tick_vacuum`，L1081–1121）：单位吸入半径 `radius = 300.0`（含空军，排除 `embarked_in`、潜航 `NavalContact.submerged`、`iron_left`），建筑脉冲半径 `pulse_radius = 450.0`（排除 `iron_left`、`force_shield_left`），持续 8s 共 32 次脉冲（中心累计 1440 伤害，边缘 480 伤害）。

## 3. 实际修改入口

1. **[scripts/world/skirmish_support.gd](../../scripts/world/skirmish_support.gd)**：
   - `consider(ai, launcher, visible)` 新增 `"VacuumBomb"` 分支，调用 `choose_vacuum_target(ai, launcher, visible)` 并在返回有效坐标时通过正式入口 `launcher.fire_superweapon(aim)` 发射。
   - `choose_vacuum_target()` 规则：
     - 仅评估当前可见敌方目标 `visible` 且满足 `SovietSpecials.can_aim_at(launcher, pt)`（不穿雾盲发）。
     - 过滤免疫/无效目标：平民建筑（`civilian`）、铁幕（`iron_left`）、建筑力场（`force_shield_left`）、已装载单位与潜航单位。
     - 双圈价值评分：建筑按 `450 + radius` 预计 32 次脉冲损伤占比计分（主基地/矿场/超武/生产建筑 ×1.25）；陆海空单位按 `300 + radius` 计分（静止目标 ×1.0，移动中目标 ×0.55，体现原版 `MaxTargetSpeed="0.0"` 偏好）。
     - 友军自伤惩罚：按双圈半径扣除友方建筑与单位 `2.5×` 成本，波及己方主基地或发射井自身额外 `-2000.0`，杜绝基地自爆。
     - 防叠放：检查 `world.allied_state.ra3_protocol_events` 中正在进行的 `vacuum` 事件，跳过距离已生效落点 `< 300.0` 的候选点，防止多阵营同队 AI 重叠浪费。
     - 起发门槛：`VACUUM_MIN_SCORE = 600.0`（与核弹/闪电风暴/心灵支配仪同档）。
   - 通过 `Operations.tick(ai)`（[skirmish_operations.gd](../../scripts/world/skirmish_operations.gd) L443–448）统一接入：自动服从 `ra3_skirmish_ai.gd` 的 `allows_superweapons()`（简单难度 `use_superweapons=false` 禁发，普通/困难/凶残启用），同时兼容单 AI、多阵营及他阵营占领 `R3S_VAC` 的情况。
2. **[tests/ra3_cnc4_ai_difficulty_regression.gd](../../tests/ra3_cnc4_ai_difficulty_regression.gd)**：
   - 新增 `_test_ra3_vacuum_bomb_ai_launch()` 专项测试（15 项断言），并在 `_spawn_match()` 统一清除前序快照恢复残留的 `paused` 状态。

## 4. 无头隔离验证证据

全部使用 `Godot_v4.7.2-stable_win64_console.exe --headless` 与隔离 `APPDATA` 运行：

- `tests/ra3_cnc4_ai_difficulty_regression.tscn`：**67/67 通过**（`AI_DIFF_DONE 0, EXIT=0`），验证项覆盖：
  - 无可见敌军时不盲发；
  - 落单低价值单位（`<600`）不浪费；
  - 敌方主力贴近己方基地/`R3S_VAC` 时受友伤重罚拒绝自爆；
  - 全铁幕目标跳过不发射；
  - 正常暴露玩家基地后经 `_manage_base → Operations.tick → Support.consider` 正式发射、消耗充能、生成 `vacuum=true` 事件、落点命中玩家基地集群、触发 `enemy_superweapon_launched` 告警、双雷达 `alert` ping 及原版 `Seva_WarnVacuumImploderLaunch.wav` EVA 语音；
  - 多阵营下简单难度禁发、困难难度正常发射、同队第二家 AI 自动避开正在生效的真空内爆弹落点。
- `tests/ra3_soviet_tech.tscn`：**965/965 通过**（`TECH checks=965 failed=0, EXIT=0`）。
- `tests/yr_difficulty_regression.tscn`：**169/169 通过**（`YR DIFFICULTY checks=169 failed=0, EXIT=0`）。

## 5. 近似适配与待验证范围

- **近似适配**：原版 `MinTargetsHit="10"` 在小规模遭遇战中门槛偏高，本项目改为与核弹/闪电风暴一致的综合资金门槛 `VACUUM_MIN_SCORE = 600.0` 并叠加静止/核心建筑加权，使 AI 在玩家基地暴露且无友伤风险时能稳定发射，避免长期憋弹。
- **待验证范围**：有头实战中后期不同地图/多人混战下 AI 发射真空内爆弹的时机、落点合理性与压迫感待实际游玩确认；另排查时留意到既有 `tests/superweapon_alert_regression.gd` 第 160 行对 `deliver_ready_structure("R3S_VAC")` 未清 RA3 展开态（上游 `building.gd` 新增 `_is_ra3_unpacking()` 检查所致，与本改动无关）。
