# C&C4 绿色经验箱无法拾取与 3 级老兵晋升修复（2026-12-03）

## 问题现象

玩家在战场中发现敌方/单位阵亡掉落的绿色带黄黑警戒条纹的多面体箱子（`veterancy_crate` / EA `VeterancyCrate`）怎么走过去都无法拾取。

## 根因定位（已查实代码与 EA XML 依据）

1. **C&C4 单位 `can_gain_veterancy()` 恒为 `false`（致命原因）**
   - `scripts/rules/cnc4_supplies.gd` 在拾取绿色经验箱（`drop.kind == "veterancy"`）时，必须通过 `u.can_gain_veterancy()` 判断，否则直接 `continue` 不拾取。
   - `scripts/units/unit.gd:1226` 的 `can_gain_veterancy()` 仅对 `Ra3Expansion`、`soviet_ra3` 或非空 `_vet_cfg` 返回 `true`；而 `data/cnc4_gdi.json` 全部 38 个 C&C4 GDI 单位均未配置 `veteran` 字段，导致 `_vet_cfg` 为 `{}`，所有 C&C4 单位既吃不了绿色经验箱，也无法通过击杀获得老兵晋升，HUD 选中面板一直显示「不可晋升」。
2. **C&C4 3 级老兵上限与原版属性未接通**
   - 对照 EA 官方 `refs/ea-modding-support/Tiberian Twilight/Xml/GlobalData/ExperienceLevels.xml` 与 `AttributeModifier.xml`：C&C4 非爬行者单位拥有 3 级晋升（新兵 0 → 老兵 1 → 精英 2 → 英雄 3），爬行者（`CRAWLER_MCVS`）不可晋升且被 `VeterancyCrate.xml` 的 `Exclude="CRAWLER"` 排除。
   - 原版老兵属性：`Unit_Veteran` 承伤 `90%`（`veteran_defense = 1 / 0.9`）、`Unit_Elite` 承伤 `80%`（`1 / 0.8`）、`Unit_Heroic` 承伤 `70%`（`1 / 0.7`）+ 伤害 `110%`（`veteran_attack = 1.1`）。
3. **跨阵营与职业可见性 / 拾取细节**
   - `cnc4_supplies.gd` 原在循环入口用 `not ground.homes.has(u.side)` 一刀切过滤非 GDI 阵营，导致混战中非 GDI 阵营单位也无法拾取掉落的绿色经验箱（按 EA `VeterancyCrate.xml` 为 `Rule="ALL" Exclude="CRAWLER"`，无阵营/职业限制）。
   - `cnc4_supply_display.gd` 原未按 EA `UpgradeCrate.xml` 的 `SelectiveVisibilityBehavior AllowedPlayerClasses="HEAVY"` 过滤，导致非进攻职业/非 GDI 玩家也能看到自己无法拾取的蓝色装备箱。
   - 拾取半径写死 `50px`，大型载具（如猛犸/乳齿象等）容易在贴边时错过；且携带水晶的单位经过经验箱时会被提前 `continue` 跳过；拾取经验箱/装备箱缺少飘字提示。

## 实际修改入口

- `scripts/units/unit.gd`：新增 `is_cnc4_trainable()`（`C4*` 且非 `CRAWLER_MCVS`）；接入 `can_gain_veterancy()`、`veterancy_status()`（0..3 级「新兵/老兵/精英/英雄」）、`credit_kill()`、`_grant_veteran()`（上限 3 级）及 `_refresh_veteran_bonuses()`（套用 EA `Unit_Veteran` / `Unit_Elite` / `Unit_Heroic` 属性并触发晋升表现）。
- `scripts/ui/hp_bar.gd`：`uses_ra3_ranks()` 对 `C4` 前缀启用 3 级军衔徽章显示（兼容 HUD 与 2D/3D 血条星标）。
- `scripts/rules/cnc4_supplies.gd`：将 `ground.homes.has(u.side)` 限制收敛至水晶拾取/归还及蓝色进攻装备箱，允许跨阵营可晋升非爬行者单位拾取绿色经验箱；允许携带水晶的单位顺手吃路过补给箱；拾取半径适配单位体积 `maxf(50.0, u.radius + 26.0)`；为己方拾取补齐中文飘字反馈（`晋升！+10% 生命`、`+20% 生命`、`武器升级！+10% 生命`）。
- `scripts/world/cnc4_supply_display.gd`：按 EA `UpgradeCrate.xml` 仅对 GDI 进攻职业（`HEAVY`）显示蓝色装备箱（`equipment`）。
- `tests/cnc4_growth_regression.gd`：新增 28 项补给箱拾取、爬行者排除、3 级老兵属性倍率、满级回血 20%、蓝箱职业可见性/拾取及跨阵营非 GDI 单位拾取断言。

## 验证范围与未验证项

- **已实测（Godot 4.7.2 无头模式 + `%TEMP%\CodexIronTideValidation\cnc4_crate_fix2` 隔离 `APPDATA` 隐藏控制台）**：
  - `res://tests/cnc4_growth_regression.tscn`：新增全部 28 项补给箱拾取、3 级老兵倍率、满级回血、蓝箱隐藏/拾取及跨阵营拾取断言均通过，0 引擎报错（原有第 27 行随机试用单位前置断言因开局未替换场上爬行者建筑而失败 1 项，与本次改动无关）。
  - `res://tests/cnc4_gdi_skirmish_regression.tscn`：`CNC4_GDI_DONE errors=0`，退出码 `0`，stderr 为空。
- **待验证范围**：有头实机战场上 3D 绿箱拾取的视觉飘字位置、3 级星标大小观感及精英武器特效触发手感待试玩确认。
