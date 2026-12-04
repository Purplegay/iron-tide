# RA3 与 C&C4 独立遭遇战 AI 拆分与原版难度分级（v1.00.16.00）

## 1. 背景与问题根因

此前在遭遇战中，`苏联 (RA3)`（`ra3_soviet`）与 `GDI (C&C4)`（`gdi`）均挂载于 RA2/YR 共用的 `scripts/world/skirmish_ai.gd` / `scripts/world/house_ai.gd` 中通过条件分支拼凑：
- 两者均不走 RA2 原版 `aimd.ini` 驱动的 `retail_team_planner.gd`（`uses_yr_strategy() == false`），直接退化为无难度分层的固定建造链、写死 2 秒思考与 `Campaign.START_COUNT = 32` 总攻。
- RA3 简单难度同样一路攀满超级反应堆/作战实验室/铁幕/真空内爆弹；C&C4 简单难度同样 0.45s 高频自动施放单位 Q/E 技能、自动切爬行者职业反制、速升 T3 并建造天击/离子炮、无差别释放指挥官支援技能。
- 经济与造兵倍率套用 RA2 通用表，导致简单与普通在采矿、建造速度和微操上几乎无体感区别。

## 2. EA 官方原版源码逆向依据

### 2.1 《红色警戒 3：起义时刻》（`../refs/ea-modding-support/Uprising/Xml/SkirmishAI/`）
核对本机 `RA3 Uprising 1.1 Steam` 与 EA 官方 `Uprising/Xml/SkirmishAI/`：
- `Personalities/BasePersonality.xml`、`CoopBasePersonality.xml`、`SovietCoopBasePersonality.xml`、`SovietCoopBaseSkirmishPersonality.xml`：
  - `ResourceMultiplierCheat`：EASY `100%`、MEDIUM `100%`、HARD `100%`、BRUTAL `200%`（困难靠节奏、扩矿与克制出兵，不靠资源作弊）。
  - `RepairBuildingsAtDifficulty="MEDIUM HARD BRUTAL"`（简单不自动维修受伤建筑）。
  - `SpecificUnitCap Difficulty="EASY"`：米格 `0`、双刃 `1`、基洛夫 `1`、无畏 `1`、娜塔莎 `0`、恐怖机器人 `1`；`MEDIUM` 米格 `2`。
- `Personalities/SovietBalanced.xml`（欧列格 `Oleg`）、`SovietAirMarshall.xml`（夏娜 `Zhana`）、`SovietShockSpecialist.xml`（莫斯克文 `Moskvin`）：
  - 各自绑定独立 `OpeningMove`、`UnitModifier` 与 `PowerChoice`（机密协议偏好）。
- `States/SovietBaseStates.xml` & `OpeningMoves/SovietOpeningMoves.xml`：
  - `SovietTechBuildState_EASY`：超级反应堆 `600s`、作战实验室 `900s`、铁幕 `1200s`、真空内爆弹 `1800s`；`SovietTechBuildState`（普通及以上）：`180s` / `360s` 且基地 `700` 范围内敌军价值 `>=1000` 时暂停攀科。
  - `SovietExpansion_*`：简单不扩矿，普通 `240s`、困难 `120s`、凶残 `60s`。
  - 选兵策略：简单走 `*_RANDOM` 随机选兵，普通及以上走 `BEST_UNIT_EXPECTED` 克制评分。
- `States/BalancedStates.xml` & `AIMicroManagerLibrary.xml`：
  - 进攻波次：简单 `BalancedAttackGround_EASY`（`MinUnits=3, MaxUnits=4, MaxTypesOfUnits=1`），普通 `GrowingAttacks_Land_MEDIUM`（最多 2 兵种混编、`180s` 后开启骚扰），困难/凶残 `GrowingAttacks_Land`（`14~24` 台 + 多线骚扰）。
  - 微操管理器：简单 `StandardMicroManager_EASY`（`UpdateTime=3.0s, UseSpecialPowers=false, PullbackInjured=false`）；普通 `2.0s` 慢技能；困难/凶残 `0.5s` 全微操与伤兵回撤（`35%` 血）。

### 2.2 《命令与征服 4：泰伯利亚黄昏》（`../refs/ea-modding-support/Tiberian Twilight/Xml/SkirmishAI/`）
核对 EA 官方 `Tiberian Twilight/Xml/SkirmishAI/`：
- `Personalities/CoopBasePersonality.xml` & `States/BalancedStates.xml`：
  - `AICheatStateDefinition`：
    - `EasySkirmishAICheats`：`ResourceMultiplier=90%`，`ThreatMultiplier=75%`。
    - `Medium`：`100%` 无作弊。
    - `HardSkirmishAICheats_Tier1..3`：T1 `ResourceMultiplier=120%`（T2/T3 回 `100%`），`BuildTimeMultiplier=85%`（T3 `90%`）。
    - `BrutalSkirmishAICheats`：`ResourceMultiplier=150%`，`BuildTimeMultiplier=60%`（即 `1.67×` 造兵速度）。
  - `BuildDelayRange`：简单每次造兵后延迟 `2.0s ~ 4.0s`；普通 `0.0s ~ 0.5s`；困难/凶残 `0s`。
  - 科技时间门控（`T2TechBuildState*` / `T3TechBuildState*`）：简单 T2 须 `360s` / T3 须 `720s`；普通 T2 须 `180s` / T3 须 `360s`；困难/凶残无时间门控。
- `Personalities/GDIOffenseBalanced.xml`、`GDIDefenseBalanced.xml`、`GDISupportBalanced.xml` & `OpeningMoves/GDIOpeningMoves.xml`：
  - 开局时间：简单等 `25s` 出第一台单位且后续每 `20s` 一台；普通等 `7s`；困难/凶残 `0s`。
  - 防御塔限制：显式标注 `<!-- No T3 base defenses for Easy -->`，简单难度禁止天击/水晶护盾/离子炮，并对 T1/T2 兵种与炮塔施加 `SpecificUnitCap`。
  - 选兵策略：简单走 `*_Worst` 弱克制 + 上限，普通走 `*_Random`，困难/凶残走 `BEST_UNIT_EXPECTED` + 职业权重。
- `AIMicroManagerLibrary.xml`：
  - 简单 `StandardMicroManager_EASY`：`UpdateTime=3.0s, UseSpecialPowers=false, CanCollectCrates=false, PullbackInjured=false`（禁用主动 Q/E 技能与抢晶体）。
  - 普通 `StandardMicroManager_MEDIUM`：`UpdateTime=2.0s, SpecialPowerDelay=2~8s, CratePickupDelay=8s`。
  - 困难/凶残 `StandardMicroManager`：`UpdateTime=0.5s, UseSpecialPowers=true, CratePickupDelay=0s, PullbackInjured=true`。

## 3. 架构拆分与实际改动入口

将 RA2/YR、RA3、C&C4 三作遭遇战 AI 彻底分离，各自维护独立配置表与独立控制器：

1. **独立 RA3 遭遇战 AI**：
   - 新增 [data/ra3/skirmish_ai.json](../../data/ra3/skirmish_ai.json)：4 档原版基础难度参数 + 欧列格/夏娜/莫斯克文 3 人格配置。
   - 新增 [scripts/world/ra3_skirmish_ai.gd](../../scripts/world/ra3_skirmish_ai.gd)：实现开局脚本执行器、基地威胁预算切换、科技时间门控、难度分层修建筑/扩矿/防御塔、随机 vs 克制选兵与单位上限、小队规模与骚扰波次、以及受难度和 `AutoW.benchmark_suppressed()` 门控的机密协议自动解锁/施放。
2. **独立 C&C4 遭遇战 AI**：
   - 新增 [data/cnc4/skirmish_ai.json](../../data/cnc4/skirmish_ai.json)：4 档原版基础难度参数 + 三系爬行者（Offense/Defense/Support）开局/兵池/权重/防御塔分级表。
   - 新增 [scripts/world/cnc4_skirmish_ai.gd](../../scripts/world/cnc4_skirmish_ai.gd)：实现原版 Cheat 倍率、`BuildDelayRange` 出兵冷却、T2/T3 科技时间门控、简单禁 T3 防御塔与离子炮、按难度门控动态切爬行者、CP/单位波次进攻与伤兵撤退。
3. **主战场与规则解耦**：
   - [scripts/world/battle.gd](../../scripts/world/battle.gd)：`_spawn_skirmish_ai()` 按阵营路由至 `_new_ai_controller()`；`credit_income()`、`house_starting_funds()`、`ai_build_factor()` 按阵营分别调用 RA3 / C&C4 / RA2 各自规则（凶残 1~3 叠加 Iron Tide 后勤训练与凶残3 专属护盾）。
   - [scripts/world/skirmish_ai.gd](../../scripts/world/skirmish_ai.gd) & [scripts/world/house_ai.gd](../../scripts/world/house_ai.gd)：清理残留的 `ra3_soviet` 与 `gdi` 补丁分支，恢复纯 RA2/YR/虫群实现。
   - [scripts/world/skirmish_operations.gd](../../scripts/world/skirmish_operations.gd)：自动修建筑与超武施放尊重控制器 `allows_building_repair()` / `allows_superweapons()`。
   - [scripts/rules/cnc4_mining.gd](../../scripts/rules/cnc4_mining.gd)、[scripts/world/gdi_ai_class.gd](../../scripts/world/gdi_ai_class.gd)、[scripts/units/cnc4_gdi_abilities.gd](../../scripts/units/cnc4_gdi_abilities.gd)、[scripts/rules/cnc4_player_powers.gd](../../scripts/rules/cnc4_player_powers.gd)：接入 C&C4 难度门控（科技时间、抢晶体、扩矿冷却、动态切职业、单位 Q/E 自动技能延迟与禁用、支援技能与离子炮分级）。
   - [scripts/world/brutal_three.gd](../../scripts/world/brutal_three.gd)：将 `R3S_HAMMER`/`R3S_GRIND` 与 `C4GDI_*` 重型载具纳入凶残 3 坦克白名单，并补 `ra3_soviet -> R3S_WALL`。
   - [scripts/save/battle_snapshot.gd](../../scripts/save/battle_snapshot.gd)：恢复单 AI 快照时优先调用 `on_snapshot_restored()`。

## 4. 适配近似与未验证范围

- **与原版的差异适配**：Iron Tide 遭遇战包含 7 档难度（`简单/普通/困难/凶残/凶残1/凶残2/凶残3`）；其中 `0..3` 直接对齐原版 `EASY/MEDIUM/HARD/BRUTAL`，`4..6`（凶残 1~3）复用原版 `BRUTAL` 战略逻辑并叠加 Iron Tide 扩展养成训练与凶残 3 护盾/减伤。C&C4 原版为占点（Domination）模式，Iron Tide 遭遇战为基地攻防/歼灭模式，因此将原版抢点小队适配为按难度分级的进攻波次与基地/矿站攻防。
- **待验证范围**：有头实机多局不同难度实战节奏与长期平衡体感尚待试玩确认；RA3 单位主动 F 技能的 AI 微操（目前主要接入机密协议与撤退/骚扰，单位个别 F 技能微操可按需继续细化）。

## 5. 隔离无头验证结果

全部使用 Godot `4.7.2` 隔离 `APPDATA` 无头运行：
- 新增 `tests/ra3_cnc4_ai_difficulty_regression.tscn`：**52/52** 通过（`AI_DIFF_DONE 0`）：覆盖三作控制器物理分离、RA3 三指挥官人格绑定、经济/科技时间/修建筑/单位上限/协议门控、C&C4 Cheat 倍率/BuildDelayRange/科技门控/禁 T3 防御塔与离子炮/切职业/Q-E 技能与支援技能门控、以及单 AI 存读档恢复。
- `tests/gdi_ai_class_regression.tscn`：**26/26** 通过（`GDI_AI_DONE 0`）。
- `tests/cnc4_mining_regression.tscn`：全通过（`MINE DONE errors=0`）。
- `tests/yr_difficulty_regression.tscn`：**169/169** 通过（`failed=0, EXIT=0`），确认 RA2/YR AI 零回归。
- `tests/expedition_ra3_soviet_contacts_regression.tscn`：**212/212** 通过（`failed=0, EXIT=0`），确认远征 RA3 友军 AI 与检查点读档零回归。
- `tests/cnc4_gdi_skirmish_regression.tscn`：全量通过（`CNC4_GDI_DONE errors=0, EXIT=0`），确认奥卡残弹风筝、三轨生产与全套 C&C4 战斗机制零回归。
- 注：工作区既有并发修改中的 `ra3_protocol_fx.gd` / `ra3_protocol_native_fx.gd` 存在与本任务无关的编译报错，未予改动；本次所有新增与修改脚本均零报错通过。
