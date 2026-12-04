# C&C4 GDI 离子炮建造限制/充能与全支援技能派系及点数时间修复记录（2026-12-04）

## 1. 问题与 EA 原版事实源对照

对照 EA 官方《命令与征服 4：泰伯利亚黄昏》XML 源码（`../refs/ea-modding-support/Tiberian Twilight/Xml/`）：

1. **防御建筑与离子炮控制中心（`GDIStructureJ.xml`、`GDIStructureE.xml`、`PlayerLevels.xml`）**：
   - 离子炮控制中心（`GDIStructureJ`）：防御系专属、`NeededUpgrade="Upgrade_Tech_Up_Rank2"`（**T3 科技**）、指挥官 **Lv.20** 解锁、`MaxSimultaneousOfType="1"`（**限造 1 座**）；`AvailableAtStart="false"`，按 `GDISTRUCTUREJ_CHARGE_AMOUNT=100`、`UpdateInterval="2.0s"` 每次 `+1` 充能，完整充能 **200 秒**，摧毁重建需重新充能。
   - 地下隧道网络（`GDIStructureE`）：`NeededUpgrade="Upgrade_Tech_Up_Rank1"`（**T2 科技**）、`MaxSimultaneousOfType="2"`（**限造 2 座**）。
   - **修复前缺陷**：建筑侧栏（`hud.gd:_compute_build_state`）、下单（`battle.gd:request_structure`）与施工读条（`battle.gd:structure_production_block_reason`）均只走 `GameData.ra2_prereq_ok()`，漏检 GDI 建筑 `tech_level` 与 `Cnc4Commander.production_reason()`，且 `cnc4_gdi.json` 缺失 `C4GDI_ION_CANNON` 的 `"buildlimit": 1` 与 `C4GDI_TUNNEL` 的 T2/`buildlimit: 2`；离子炮充能仅 90 秒且初建直接减半为 45 秒、被毁重建不重置。

2. **GDI 15 项指挥官支援技能（`PlayerClassTemplates.xml`、`EntitlementPlayerPowers.xml`、`SpecialPowerTemplates_PlayerPowers.xml`、`GlobalDefines.xml`、`PlayerThreatTracker.xml`）**：
   - **派系限制**：全部 15 项 GDI 支援技能均属于 `PlayerClass_GDISupport`（`Class="SUPPORT"` 支援系专属），进攻系与防御系无权使用或积攒支援点数。
   - **点数与获取时间**：`SUPPORT_THREAT_RANKS=5`、`SUPPORT_THEAT_POINT_COST_PER_RANK=10`（上限 **50 点**）、初始 **0 点**、`SUPPORT_POWER_RANK_GAIN_TIME_SECONDS=60`（基础 **60 秒/档 = 10 点**，`0.1667 点/秒`；升级「充能电容器」`Upgrade_GDI_Support_CrawlerTech3` 翻倍为 **30 秒/档**，`0.3333 点/秒`）；遵循 `REQUIRE_PLAYER_CRAWLER_FOR_THREAT_GAIN` 与 `CLEAR_THREAT_ON_CRAWLER_DEATH`（无支援爬行者不涨点，爬行者阵亡清零）；技能公共冷却 `ReloadTime="2.0s"`。
   - **科技与档位消耗**：Rank 1~3（前 9 项，耗 10/20/30 点）均为 **T1** 可用；Rank 4~5（后 6 项，耗 40/50 点）需 `Upgrade_Tech_Up_Rank1`（**T2** 可用）。
   - **修复前缺陷**：三系均可施放全部 15 项技能且非支援系也按 `1.6/s` 涨能量；上限 100、开局直接送 45 点、支援系 `2.6/s`（升级后 `5.2/s`）约 19~38 秒即可回满；Rank/科技与 EA 原版不符。

## 2. 实际修改入口

- `data/cnc4_gdi.json`：`C4GDI_ION_CANNON` 补 `"buildlimit": 1`；`C4GDI_TUNNEL` 修正为 `"tech_level": 2`、`"buildlimit": 2`；同步更新描述文案。
- `scripts/world/battle.gd`：新增 `structure_build_limit()` 与 `cnc4_structure_block_reason()`，扩充 `limit_reason()` 支持任意正整数上限（1 座保持原提示文案，>1 座提示上限含就绪与在建），并将 GDI 建筑科技等级 + 指挥官等级授权校验接入 `request_structure()`、`structure_production_block_reason()`；在 `choose_cnc4_crawler_class()` 切离支援系时调用 `Cnc4PlayerPowers.on_class_changed()`；`_gm_ready_superweapons()` 顺手补齐离子炮与支援系即时就绪。
- `scripts/ui/hud.gd`：`_compute_build_state()` 接入 `battle.cnc4_structure_block_reason(bid, "ally")`，未达科技或指挥官等级的 GDI 建筑在侧栏自动置灰并提示原因。
- `scripts/rules/cnc4_commander.gd`：`production_reason()` 文案按建筑/单位自动区分“建筑”与“单位”。
- `scripts/buildings/building.gd` & `scripts/units/unit.gd`：离子炮控制中心被毁时调用 `Cnc4PlayerPowers.on_ion_cannon_destroyed()`（最后一座被毁时重置充能回 200 秒并取消瞄准）；爬行者建筑/MCV 被毁时调用 `Cnc4PlayerPowers.on_crawler_destroyed()`（清零支援点数并取消支援瞄准）。
- `scripts/rules/cnc4_player_powers.gd`：
  - 对齐 EA 常量：`MAX_ENERGY=50.0`、`START_ENERGY=0.0`、`POINTS_PER_RANK=10.0`、`RANK_GAIN_SECONDS=60.0`、`BASE_REGEN=0.0`、`SUPPORT_REGEN=10.0/60.0`、`SUPPORT_POWER_COOLDOWN=2.0`、`ION_CHARGE_SECONDS=200.0`；初始 `ion_cd = ION_CHARGE_SECONDS`（取消半价 45 秒）。
  - 15 项技能按 EA `SpecialPowerTemplates_PlayerPowers.xml` 对齐 Rank 1~5（10~50 点）、T1/T2 科技前提与 2.0s 公共冷却。
  - 新增 `has_support_crawler()`、`current_regen_rate()`、`on_ion_cannon_destroyed()`、`on_crawler_destroyed()`、`on_class_changed()`；`cast_reason()`、`tick()` 与 `_tick_ai_powers()` 严格限定 15 项支援技能仅支援系爬行者存活时可用/积攒。
- `scripts/ui/cnc4_powers_bar.gd`：非支援系时隐藏支援能量条与 15 项支援技能按钮，保留人口（指挥点）读数条与（建成离子炮时）离子炮入口，并在可见状态变化时 `reset_size()` 收缩容器；支援系时显示档位与当前每档秒数提示（60s/档，升级充能电容器后 30s/档）。
- `scripts/expedition/gdi_squad.gd` & `scripts/expedition/gdi_patrol.gd`：将远征 NPC 助战小队的能量上限/初始值/恢复速率/技能冷却常量与 C&C4 遭遇战 EA 原版常数解耦，保证远征玩法零回归。
- 回归测试同步更新与扩展：`tests/cnc4_gdi_full_roster_regression.gd`、`tests/support_target_ui_regression.gd`、`tests/cnc4_research_regression.gd`、`tests/repair_feedback_regression.gd`。

## 3. 无头隔离验证结果（Godot 4.7.2，隔离 APPDATA）

- `tests/cnc4_gdi_full_roster_regression.tscn`：**976 / 976** 通过（`EXIT=0, ERRS=0`），含新增指挥官 Lv.1 拦截、T1/T2/T3 防御建筑门禁、离子炮限 1 座与隧道限 2 座、防御系禁支援且隐藏 15 钮、支援系 0 起步 60 秒/档 50 封顶、Rank 1~3(T1)/Rank 4~5(T2)、爬行者阵亡清零能量等全套正反断言。
- `tests/support_target_ui_regression.tscn`：**163 / 163** 通过（`EXIT=0, ERRS=0`），覆盖离子炮初建 `3:20`（200 秒）、发射后 `3:20`、全毁重建重置 `3:20` 与存档回读保留剩余充能。
- `tests/cnc4_research_regression.tscn`：**80 / 80** 通过（`EXIT=0, ERRS=0`），覆盖支援系 T3 充能电容器 30 秒获得 1 档（10 点）。
- `tests/cnc4_growth_regression.tscn`：**84 / 84** 通过（`EXIT=0, ERRS=0`）。
- `tests/expedition_gdi_squad_regression.tscn`：**39 / 39** 通过（`EXIT=0, ERRS=0`），验证远征 GDI 三系小队零回归。
- `tests/repair_feedback_regression.tscn`：**13 / 13** 通过（`EXIT=0, ERRS=0`）。
- `tests/cnc4_gdi_skirmish_regression.tscn`：**EXIT=0, ERRS=0**。

## 4. 待验证范围

- 本次全部验证在隔离无头模式下完成；有头实机对局中三系切换时 `Cnc4PowersBar` 收缩排版观感与整局支援点数节奏体感待试玩确认。
- EA 原版 `PlayerThreatTracker` 中的战斗伤害/治疗加速获取支援点数（`HealingThreatMultiplier=0.000417`）暂未额外叠加，当前按纯自然时间 60 秒/档（充能电容器 30 秒/档）执行。
