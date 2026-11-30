# 2026-11-30 · 全量单位与建筑尤复（YR）一致性审计与修复

## 1. 原版事实源依据

- `rulesmd.ini`（`expandmd01.mix > 0x8218f9f4`，SHA-256：`3D341EF8A13A4B5AB24AF2EEF48AC94931AC2BB87D950FE3330A07E2D25672EF`）
- `artmd.ini`（SHA-256：`E1F0378394313C04EBBD5073F47785EE3E46F1B3C62D65724E8F3C310EE7BA31`）
- 参照比对：`extracted/rules.ini`（原版 RA2，用于定位 `data/ra2/*.json` 未同步 YR 改动的残留项）
- 运行时比对口径：通过 Godot 4.7.2 无头隔离进程导出 `GameData` 初始化完成后的全部 `unit_index`（102）、`building_index`（59）、`hollywood_yuri`（28+10）、`naval_support_units`（3）及武器/弹头/弹体/能力表，覆盖 111 个 YR 单位与 66 座 YR 建筑，并按真实 GDScript 读取路径逐项核对。

## 2. 实际修改入口与内容

### 代码修改
- [scripts/units/unit.gd](../../scripts/units/unit.gd)
  - `setup()`（L397）：补充初始化 `crushable = _mv("crushable", false) == true`，修复单位生成首帧未跑 `_physics_process` 时 `crushable` 为 `false` 的问题。
  - 原生自动回血（L494-L499）：由硬编码 `unit_id in ["BORIS","TANY"]` 扩展为所有 `ra2=true` 单位按 `yr_death_rules.type_data(unit_id).selfhealing` 开启 `_hero_heal_interval`，恢复 `APOC`、`ZEP`、`HARV`、`CMIN`、`DESO`、`SQD`、`BRUTE`、`YURIPR`、`MIND`、`DISK` 共 10 个单位的原生自动回血。
  - 老兵/精英升级（L672-L707）：`ensure_source_veterancy()` 纳入 `BRUTE`、`LTNK`、`YTNK`、`TELE`、`DISK`；`can_gain_veterancy()` 回退检查 `yr_death_rules.type_data(unit_id).trainable`，使 `YHVR`（以及 `ROBO`/`MIND`/`CAOS`/`CMIN`）严格遵守 `Trainable=no`。
  - 狂兽人精英副武器（L867）：`BRUTE` 攻击非步兵时在 `veteran_level >= 2` 选用 `elite_secondary_weapon`（`SmashE`）。
- [scripts/units/allied_abilities.gd](../../scripts/units/allied_abilities.gd)、[scripts/units/tanya_operations.gd](../../scripts/units/tanya_operations.gd)、[scripts/units/ra3_mirage.gd](../../scripts/units/ra3_mirage.gd)、[scripts/buildings/building.gd](../../scripts/buildings/building.gd)
  - `SPY_REFINERIES` 加入 `YAREFN`（展开态奴隶矿场支持间谍渗透偷钱）。
  - `flag()` 支持 `DetectDisguise` 读取 `data.detect_disguise`；`building.gd` 对带 `DetectDisguise` 的建筑加入 `disguise_detectors` 组；3 处 `disguise_detectors` 遍历兼容 `Building` 并检查 `is_operational()`（断电时反伪装失效）。
- [scripts/autoload/game_data.gd](../../scripts/autoload/game_data.gd)
  - `CAOUTP`（科技前哨站）补齐 `ra2_armor="concrete"`、`sight=330`（6 格）、`capturable=true` 及原版主武器 `HoverMissile`（25 伤害、ROF 50、6 格、最小射程 1 格、Burst 2、`HE`、`AAHeatSeeker2`、`ra2_aa=true`）。

### 数据文件修改
- [data/ra2_allied.json](../../data/ra2_allied.json)：`GAYARD.powered=false`；`SHAD` 主/精英武器 `ra2_aa=true`；`TANY.move.crushable=false`；`PTROOP.weapon.damage=1`；`CLEG.weapon.ra2_projectile="InvisibleMedium"`；`DOG.weapon` 对齐 `GoodTeeth`/`ADOGJUMP`；27 个盟军单位 `sight` 统一按 `rulesmd.Sight × 55` 换算。
- [data/yr_soviet.json](../../data/yr_soviet.json)：`NANRCT.ra2_prereq=["NATECH","NACNST"]`；`DMISL` `cost=50, sight=0`；`SOV_DOG` `ForbiddenHouses` 补 `YuriCountry`；29 个苏联单位 `sight` 统一按 `rulesmd.Sight × 55` 换算。
- [data/yr_yuri.json](../../data/yr_yuri.json)、[data/head_games.json](../../data/head_games.json)、[data/hollywood_yuri.json](../../data/hollywood_yuri.json)、[data/hollywood_cast.json](../../data/hollywood_cast.json)、[data/hollywood_combat.json](../../data/hollywood_combat.json)
  - 建筑供电/占领/反伪装：`YAYARD.powered=false`；`NAPSIS`/`YAPSYT`/`YAGNTC`/`YAPPET`/`SOV07_BEACON` `powered=true`；`YACNST`/`YAPOWR`/`YABRCK`/`YAWEAP`/`YATECH`/`NAPSIS`/`SOV07_BEACON` `capturable=true`；`NAPSIS`/`YAPSYT`/`SOV07_BEACON` `detect_disguise=true`；`CASLAB.base_normal=true`、`CATRAN03.base_normal=false`；`CAFNCB`/`CAFNCW` `cost=25`。
  - 单位武器/弹头/属性：`BSUB` 新增 `YR_APSplash2` 弹头与 `YR_BoomerTorpedo`/`YR_BoomerTorpedoE`（60×4，弹速 25/18）；`LTNK` `build_time_multiplier=1.5`、`ATGUNE.burst=2`；`CAOS` `build_time_multiplier=1.1`；`TELE` `min_range=165` 并补 `YR_MagneticBeamE`；`VIRUS` `crushable=true` 并补 `YR_VirusgunE`（16 格 / ROF 80）；`BRUTE` 补 `YR_PunchE`/`YR_SmashE`；`DISK` 补 `YR_DiskLaserE`（弹速 40）；`YURI` 补 `detect_disguise=true`、`TypeImmune="yes"`、`crushable=true`；`YENGINEER` 补 `crushable=true` 与 `ForbiddenHouses`；`SMIN`/`YHVR` 补 `crusher=true`，移除 `YHVR` 多余的 `veteran` 块；`CMISL` 补 `cost=50, sight=0, immune_to_psionics=true, ammo=1`；补齐 `INIT`/`VIRUS`/`YURI`/`YURIPR`/`YENGINEER` 的 `IFVMode`。
  - 弹头修正：`YR_HOL_AP`、`YR_HOL_RHINAPE`、`YR_HOL_HowitzerWH`、`YR_HOL_TRexInfWH`、`YR_HOL_TRexWH`、`YR_S07_Battering`、`YR_S07_Smashing` 补 `wall=true, wood=true`；`YR_S07_SA` `prone_damage=0.7`；`YR_S07_SuperPsiPulse` `percent_at_max=0.85` 且 `AffectsAllies="no"`。
- [data/ra2/allied_capabilities.json](../../data/ra2/allied_capabilities.json)、[data/ra2/projectiles.json](../../data/ra2/projectiles.json)、[data/ra2/warheads.json](../../data/ra2/warheads.json)、[data/ra2/units.json](../../data/ra2/units.json)
  - 新增 `InvisibleMedium`（含 `SubjectToCliffs="yes"`）；`QuadShell.aa=true`；`IonWH.verses.concrete=0.02`；`SSAB.verses.plate=0.8`；`YR_CAP_FakeC4WH`/`Mechanical`/`MirageWH`/`Special` `prone_damage=1.0`；`ARND`/`CLNT`/`STLN` 补 `IFVMode="4"`；`ADOG`/`ENGINEER` `ForbiddenHouses` 补 `YuriCountry`。

## 3. 保留的已知主动设计（未改动）

- 好莱坞中立英雄 `ARND`、`CLNT`、`STLN` 的高血量/自愈/心控免疫/造价 1000/20s 工时及史泰龙制造所版 300 伤害榴弹（源自 `all02umd.map` 覆写与 `hollywood_heroes.gd`）。
- `CATRAN03`（尤里的城堡）HP=5000 / `concrete`（`sov07umd.map` 战役覆写）。
- 产线工时统一 ÷4（`BattleClock` 节奏）。

## 4. 验证方法与结果

- **引擎与环境**：Godot 4.7.2-stable 官方无头进程 + 独立隔离用户目录（未触碰玩家存档与主工程配置）。
- **静态/运行时二次全量复审**：重新无头导出 `GameData` 并复跑 `audit_yr_deep.mjs` / `audit_yr_special.mjs`，确认系统性 `Sight` 偏差清零、`IFVMode` 差异清零、全部目标修复项均与 `rulesmd.ini` / `artmd.ini` 对齐。
- **专项实战回归**（`yr_parity_regression.tscn`）：**89 / 89 通过（0 失败）**，覆盖 10 单位自带回血及 3 负对照、7 单位老兵/精英升级及 5 不可升级负对照、船坞与 4 座尤里建筑低电行为、7 座建筑工程师占领、`YAREFN` 间谍渗透、`YURI` 与 `YAPSYT`（通电/断电正反例）反伪装、`SHAD` 对空、谭雅/尤里/奴隶矿场/运输艇碾压、`NANRCT` 前置、弹头不伤友军与拆墙、5 种尤里步兵进 `FV` 切武器、`55 px/格` 视野及建造工时倍率。
- **既有回归套件**（隔离环境 `%TEMP%/yr-parity-reg-0cf11b1f/reports/`）：
  - `allied_abilities_regression`：**240 / 240 通过**
  - `elite_weapon_regression`：**2488 / 2488 通过**
  - `spy_disguise_regression`：**46 / 46 通过**
  - `spy_infiltration_regression`：**834 / 834 通过**
  - `yuri_skirmish`：**全项通过（0 false）**
  - `yr_baseline_regression`：568 / 578（全部单位/建筑 HP、价格、护甲、工时通过；10 条失败均为既有 `structure_queue` 局外科技研究断言）
  - `country_regression`：1592 / 1597（仅 5 条 `iron_tide` 模式盟军飞机出厂计数既有基线失败）
  - `veterancy_regression`：118 / 124（仅 6 条 `roster badge tracks rank 3..6` UI 既有基线失败）
  - `soviet_defense_regression`：89 / 91（仅 2 条碉堡选中面板点击头像 UI 既有基线失败）
## 5. 第二轮深水区机制与底层表补全

### 新增代码修复
- [scripts/units/head_games_weapons.gd](../../scripts/units/head_games_weapons.gd)
  - `YAPSYT` 心灵控制塔抓取冷却修正为原版 `MultipleMindControlTower.ROF=100`（`100.0 / 15.0 = 6.67s`），且改为**实际抓捕目标后**才进入冷却，修复闲置待机时提前空转进冷却的 Bug。
  - `CAOS` 神经突击车混乱毒气半径由 `110px`（2 格）修正为原版 `PsychGasCreate.CellSpread=3`（`165.0px`）。
  - `DISK` 镭射幽浮 `DiskDrain` 补齐对敌方防御武器建筑（`not weapon.is_empty()` 或 `YAGGUN`/`YAPSYT`）的吸取瘫痪（设置 `disk_drain_left = 4.0`）。
- [scripts/units/unit.gd](../../scripts/units/unit.gd) & [scripts/buildings/building.gd](../../scripts/buildings/building.gd)
  - `DISK` 目标为敌方防御建筑时切换 `DiskDrain`；`Building.is_operational()` 在 `disk_drain_left > 0` 时返回 `false`（瘫痪停火，心灵控制塔同步释放受控单位），并在 `_process` 中自动倒计时恢复。
- [scripts/world/yuri_support.gd](../../scripts/world/yuri_support.gd)
  - `YAPPET` 心灵控制器对建筑的冲击波伤害改按 `DominatorWH`（`concrete=6%`、`wood/steel=100%`、`CellSpread=7`、`PercentAtMax=0.2`）计算，调用 5 参 `site.receive_hit(bdmg, "shell", {}, source, "DominatorWH")`。
- [scripts/buildings/production_exit.gd](../../scripts/buildings/production_exit.gd)：`supported()` 加入 `"YAYARD"`。
- [scripts/autoload/game_data.gd](../../scripts/autoload/game_data.gd)：`CAOUTP` 防空导弹音效由不存在的 `"IFVAttack"` 改为原版 `"SeawolfAttack"`。

### 新增数据修复
- [data/ra2/warheads.json](../../data/ra2/warheads.json)：注册 `DominatorWH`，并将无前缀 `FlakWH`、`FlakGuyWH`、`FlakTWH`、`HARVWH`、`OilExplosionWH`、`Mechanical` 同步到 YR 原值。
- [data/ra2/weapons.json](../../data/ra2/weapons.json)：同步 13 把残留旧 RA2 武器（`120mmE`、`90mm`、`CoilBolt`、`OPCoilBolt`、`PrismSupport`、`FlakTrackGun`/`E`、`SquidPunch`、`SuperMindControl`、`LaserFire`/`2`、`Sapper`、`SuicideBomb`）至 YR 原值。
- [data/ra2/units.json](../../data/ra2/units.json)、[data/ra2_allied.json](../../data/ra2_allied.json)、[data/yr_soviet.json](../../data/yr_soviet.json)、[data/yr_yuri.json](../../data/yr_yuri.json)、[data/ra2/economy.json](../../data/ra2/economy.json)：补齐 `TANY.buildlimit=1`、`GACNST`/`NACNST.undeploys_into`、`YAYARD`/`NATBNK.NumberOfDocks="1"` 及 `storage.SMIN=20`。

### 第二轮复验结果
- `yr_parity_regression`：**106 / 106 通过（0 失败）**（新增覆盖心灵控制塔 6.67s 冷却正反例、神经突击车 165px 毒气正反例、镭射幽浮瘫痪光棱塔及 4.5s 恢复、心灵控制器对混凝土建造厂 6% vs 木甲电厂高伤、`YAYARD` `ProductionExit`、`SeawolfAttack` 及无前缀表对齐）。
- `chaos_gas_regression`：**15 / 15 通过**；`yuri_skirmish`：**全通过（0 false）**；`allied_abilities_regression`：**240 / 240 通过**；`elite_weapon_regression`：**2488 / 2488 通过**；`yuri_buildings_and_contacts_regression`：210 / 211（仅 1 条既有 HUD 按钮断言 `YACNST shows repack MCV button in HUD`）。

## 6. 第三轮（1+2+3）：特种机制深度对齐、5 组既有基线修复与遭遇战尤里 AI 补强

### 方向 1：特种单位/超武实战机制对齐
- [scripts/units/allied_abilities.gd](../../scripts/units/allied_abilities.gd)（L24-31）：`flag(unit, "ImmuneToPsionics")` 对 `Building` 按原版 YR 引擎规则默认返回 `true`，仅当 `yr_death_rules.type_data(building_id).get("immunetopsionics", "yes") == "no"`（38 座建筑）时允许被尤里改心控；6 座超武、`YAPSYT`、`YAREFN`、`NACLON`、`GAOREP`、`NAINDP`、`GASPYSAT`、`NABNKR`、三方围墙、`CAOUTP` 等 18 座建筑恢复心控免疫。
- [scripts/units/civilian_orders.gd](../../scripts/units/civilian_orders.gd)（L47、L101、L122）：`YAPOWR`（含 `extra_power`）步兵进驻、撤出或阵亡变化时立即调用 `battle._update_power()` 刷新电网。
- [scripts/units/yr_magnetron_pull.gd](../../scripts/units/yr_magnetron_pull.gd)（L32-39）：`landing_point()` 移除 1~8 圈（4 格）搜救与回退 `origin` 瞬移救活，仅保留 0.35 格局部微偏，落入深水或建筑正上方返回 `Vector2.INF` 直接摔毁。
- [scripts/world/chronoshift.gd](../../scripts/world/chronoshift.gd)（L5-10）：`actors()` 增加 `not GameData.unit_blocks_warp(u.unit_id)` 过滤。
- 核查确认既有已合规项：`NACLON` 复制中心已拦截 `UNIQUE_HERO_TYPES` 且校验 `is_operational()`；`Nuke`/`NANRCT` 爆炸已生成 `RadLevel=500` 辐射区；`ChronoSphere` 已实现传步兵/生物即死、传车入水/入建筑即死、超时空军团免疫致死。

### 方向 2：5 组既有基线回归（24 条失败）根因修复
- [scripts/world/battle.gd](../../scripts/world/battle.gd)（L2245）：`select_building(b)` 末尾补 `_emit_selection()`，修复代码选建筑后受 0.1s 轮询节流导致 HUD 按钮滞后（修复 `yuri_buildings_and_contacts_regression` 1 条失败）。
- [scripts/ui/hud.gd](../../scripts/ui/hud.gd)（L2395-2409）：`_refresh_selection_live()` 在军衔变化时立即同步底栏 `_strip_icons` 并调用 `_refresh_strip_live()`（修复 `veterancy_regression` 6 条失败）。
- [tests/soviet_defense_regression.gd](../../tests/soviet_defense_regression.gd)（L243、L258）：按 `Occupant*` 节点名统计驻军头像数，兼容建筑 `ability_box` 新增的 `EffectDetails` 按钮（修复 2 条失败）。
- [tests/country_regression.gd](../../tests/country_regression.gd)（L14）：在国家循环开始时清空 `MetaProgress.academy.hero_builds`，消除 `ra2` 模式建 `ORCA`/`BEAG` 满 5 架后跨模式触发游隼赠机的测试污染（修复 5 条失败）。
- [tests/yr_baseline_regression.gd](../../tests/yr_baseline_regression.gd)（L147-166）：同步 `structure_queue*` 货币为 `"cores"`，并校验 `technology_tree.gd` 中合并后单卡 `cards["structure_queue"].levels` 暴露全部 3 档容量（修复 10 条失败）。

### 方向 3：遭遇战尤里 AI 行为体检与补强
- [scripts/world/skirmish_economy.gd](../../scripts/world/skirmish_economy.gd)（L27-28）& [scripts/world/house_ai.gd](../../scripts/world/house_ai.gd)（L334-351）：尤里 `desired_miners` 改为 `1`（简单）/`2`（中等及以上），`house_ai.train_army()` 统一使用 `Economy.desired_miners` 扣减 `Economy.miners`，消除每展开 1 座 `YAREFN` 又多造 2 辆 `SMIN` 的指数死循环。
- [scripts/world/skirmish_ai.gd](../../scripts/world/skirmish_ai.gd)（L108、L135、L161-166）& [scripts/world/house_ai.gd](../../scripts/world/house_ai.gd)（L84、L152）：补齐尤里旗舰 `TELE`、主力 `LTNK`、防空载具 `YTNK`、`YAYARD` 盆地间隔检查，并接入 `Operations.staff_yuri_power(self)`。
- [scripts/world/skirmish_tactics.gd](../../scripts/world/skirmish_tactics.gd)：`MIX`/`PROCUREMENT` 补齐尤里全线主力权重；`additional_factory` 兼容 `YAREFN`/`SMIN` 采矿；`expansion_site_ok` 纳入 `YAWEAP`/`YABRCK` 门道保护；`saving_for_armour` 兼容 `LTNK`；`tech_tier` 纳入 `NAPSIS`（T2）；`counter_score` 为 `YURI`/`YURIPR`/`MIND` 提供非免疫目标反制估分并将 `TELE`/`CAOS` 面板分夹限在合理区间；`attack_position` 高优先级建筑纳入 `NAWEAP`/`YAWEAP`/`YAGNTC`/`YAPPET`。
- [scripts/world/skirmish_operations.gd](../../scripts/world/skirmish_operations.gd) & [scripts/world/ai_bridge_repair.gd](../../scripts/world/ai_bridge_repair.gd)：新增 `staff_yuri_power(ai)`（低电或裕度 `<100` 时就近派闲置 `INIT` 进 `YAPOWR`）；`claim_oil` 与断桥抢修支持 `YENGINEER`；`naval_basin`/`train_navy`/`naval_orders`/`preferred` 兼容 `YAYARD` 与 `BSUB` 巡航导弹岸轰。
- [scripts/world/skirmish_support.gd](../../scripts/world/skirmish_support.gd)（L14-73）：`GeneticConverter` 改为 275px 聚类净值评估（敌方非 `BRUTE` 步兵总造价 − 友方非 `BRUTE` 步兵 2× 惩罚，门槛 ≥ 400）；`PsychicDominator` 改为 110px 心控圈 2× 造价 + 385px 冲击波敌方单位/有效建筑伤害估分 − 友方建筑 2.5× 惩罚（门槛 ≥ 600）。

### 第三轮全量复验结果（Godot 4.7.2 无头隔离环境）
- `yr_parity_regression`：**132 / 132 通过（0 失败）**（新增覆盖尤里改建筑心控正反例、`YAPOWR` 进出即时电力刷新、`TELE` 扔建筑正上方返回 `Vector2.INF`、`ChronoShift` 过滤 `Warpable=no`，以及尤里 AI 矿车限额、`tech_tier`、`counter_score`、`additional_factory`、`staff_yuri_power`、`GeneticConverter`/`PsychicDominator` 智能选点与 `claim_oil` 派 `YENGINEER`）
- `yuri_buildings_and_contacts_regression`：**全通过（exit=0）**
- `veterancy_regression`：**124 / 124 通过**
- `soviet_defense_regression`：**91 / 91 通过**
- `country_regression`：**1597 / 1597 通过**
- `yr_baseline_regression`：**578 / 578 通过**
- `yuri_skirmish`：**101 / 101 通过**
- `allied_abilities_regression`：**240 / 240 通过**
- `chaos_gas_regression`：**全通过（exit=0）**
- `elite_weapon_regression`：**2488 / 2488 通过**

## 7. 第四轮（收口 1+2）：边角规则补全与 20 分钟三阵营尤里遭遇战长局压测

### 边角机制与数据收口
- [data/yr_yuri.json](../../data/yr_yuri.json) `source_units`：
  - `SMIN.extra.Parasiteable = "no"`（修复恐怖机器人 `DRON` 可寄生移动态奴隶矿场的漏洞）。
  - `BSUB.extra` 补齐 `Sensors="yes"`、`SensorsSight="8"`、`Cloakable="yes"`。
  - 6 个尤里移动开火单位（`LTNK`/`YTNK`/`TELE`/`MIND`/`DISK`/`SMIN`）补齐原生 `OpportunityFire="yes"` 元数据（保留铁潮现有普通移动不打断射击的手感，不破坏既有操作与 `reverse_attack` 兼容）。
- [data/ra2/units.json](../../data/ra2/units.json)：`vehicles.DLPH.extra.SensorsSight` 由旧 RA2 `"4"` 修正为原版 YR `"8"`。
- [scripts/units/naval_contact.gd](../../scripts/units/naval_contact.gd)（L28）：`surface()` 将 `BSUB` 纳入上浮深度平滑。
- [scripts/world/skirmish_operations.gd](../../scripts/world/skirmish_operations.gd)：
  - `spy()`（L441-445）兼容 `YATECH` -> `RequiresStolenThirdTech` 渗透权重（并在 `FieldCommission.HIDDEN` 隐藏 `PTROOP` 期间避免 AI 浪费间谍）。
  - `train_navy()`（L107-125）修复原有 `transport_capacity` 判断对 `YHVR`/`LCRF`/`SAPC` 恒为 0（容量位于 `ra2_source_units.*.extra.Passengers`）导致无武装运输艇无限狂造的隐蔽 Bug：普通地图限 1 艘、海峡/岛屿图限 2 艘且不再作为 `cheapest` 廉价兜底。
- 核实无需改动的既有机制：`KirovCrash` 已完整驱动 `DISK`/`ZEP` 空军坠毁及 `BlimpBombEffect` 落地 250 伤；`yr_death_combat.gd` 已完整驱动 `APOC`/`IVAN`/`TERROR`/`DTRUCK`/`NANRCT`/三家船坞自爆；`PTROOP` 暂隐与 `CCOMAND`/`CIVAN` 偷科技解锁由 `field_commission_regression` 明确锁定。

### 第四轮全量复验与长局压测结果（Godot 4.7.2 无头隔离环境）
- **3 场尤里遭遇战长局压测**（`yuri_skirmish_soak.tscn`，总计 20 分钟游戏时间）：**18 / 18 通过，0 报错，0 帧低电**
  - 场景 A（美国 vs 尤里，1v1 海岸 7 分钟）：建出全部核心/高科/防御/回收厂，占 3 座油井，主动派新兵进生物反应炉补电，`YHVR` 控制为 1 艘，造出 10 艘 `BSUB` 岸轰 + `CAOS`/`TELE`/`YTNK`/`LTNK`/`YURI`/`VIRUS`，奴隶矿场稳定 4 座。
  - 场景 B（苏俄 vs 尤里，1v1 MCV 开局 7 分钟）：`PCV` 自动展开 `YACNST`，攀出完整科技与 3 艘 `BSUB`（`YHVR=1`），占 2 座油井并击溃敌方。
  - 场景 C（美国 vs 尤里 + 苏俄，多房 `HouseAI` 6 分钟）：扩建 2 兵营 2 车厂 + 回收厂 + 复制中心，奴隶矿场封顶 4 座，产出 `DISK`/`MIND`/`TELE`/`YURI`/`VIRUS`/`LTNK`/`YTNK`/`BRUTE`/`INIT`/`YENGINEER`。
- **12 组全量无头回归套件（全部 0 失败）**：
  - `yr_parity_regression`：**152 / 152 通过**
  - `yuri_buildings_and_contacts_regression`：**全通过（exit=0）**
  - `veterancy_regression`：**124 / 124 通过**
  - `soviet_defense_regression`：**91 / 91 通过**
  - `country_regression`：**1597 / 1597 通过**
  - `yr_baseline_regression`：**578 / 578 通过**
  - `yuri_skirmish`：**101 / 101 通过**
  - `allied_abilities_regression`：**240 / 240 通过**
  - `chaos_gas_regression`：**全通过（exit=0）**
  - `elite_weapon_regression`：**2488 / 2488 通过**
  - `spy_infiltration_regression`：**834 / 834 通过**
  - `field_commission_regression`：**272 / 272 通过**

## 8. 终极核对补充：精英航母大黄蜂 `HornetBombE` 与 `ARND` 原图核实

- [scripts/autoload/game_data.gd](../../scripts/autoload/game_data.gd)（L947-956）：`unit_index["HORNET"]` 补齐 `elite_weapon`（`HornetBombE`，80 伤 `ARTYHE`）与 `immune_to_psionics`。
- [scripts/units/unit.gd](../../scripts/units/unit.gd)（L771-795）& [scripts/units/unit_logistics.gd](../../scripts/units/unit_logistics.gd)（L558-606）：`HORNET`/`ASW` 击杀敌军时将经验回传给母舰 `carrier_owner`；`CARRIER` 升级或放飞大黄蜂时同步军衔与 `HornetBombE`；`apply_carrier_attack` 覆写 `veteran_attack` 防止双乘攻击加成。
- 零售地图 `all02umd.map` 核实：`ALL02UMD [TERMIGUN]` 显式覆写 `Damage=75, Warhead=SA`，`[ARND]` 覆写 `Strength=500, Sight=6`，确认 `data/hollywood_cast.json` 已 100% 忠于原图，无需改动。
- [scripts/units/unit_logistics.gd](../../scripts/units/unit_logistics.gd)（L286-298）：修复两栖运输艇（`LCRF`/`SAPC`）满载卸载仅扫单圈 `ring=[1.0]` 导致最后 2~3 名乘客卡舱的问题，统一扩展为 `[1.0, 1.35, 1.7]` 三圈并沿用不穿障碍的 `is_blocked(unit.position.lerp(p, 0.55), false, true)` 守卫。
- **验证（已归档）**：`logistics_regression` **206 / 206**、`yr_parity_regression` **156 / 156**、`elite_weapon_regression` **2488 / 2488**、`carrier_sortie_regression` **20 / 20**、`yuri_skirmish` **101 / 101** 全部通过；累计 14 组官方/专项回归 + 3 场 20 分钟长局模拟（18/18）全绿零失败。

- **归档状态**：**已归档收官**（全部 111 个尤复单位与 66 座建筑对原版 `rulesmd.ini`/`artmd.ini` 一致性审计、特种机制、遭遇战尤里 AI 长局压测及 6 组既有回归基线修复均已落地并留档）。
- **未验范围**：尚未在有头图形窗口中做人工试玩手感、视效、混音与遭遇战长局节奏验收；未对全部旧版本玩家存档逐一做跨进程冷载验收。
