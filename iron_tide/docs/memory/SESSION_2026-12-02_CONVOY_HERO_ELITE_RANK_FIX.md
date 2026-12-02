# 2026-12-02 车队双雄英雄（老秤 `HARV` / 引片 `FV`）出场补齐三星精英军衔

## 问题现象与查实机制

- 玩家反馈截图：战场中「英雄 · 老秤」（`HARV`）出场后状态栏显示 `Lv.1 · 新兵`，而非满级三星精英。
- 查实全军 15 位英雄晋升入口：
  - `scripts/rules/academy.gd:326`（`E1`/`E2`/`MTNK`/`HTNK`/`TANY`/`BORIS`）
  - `scripts/rules/hollywood_heroes.gd:62`（`CLNT`/`ARND`/`STLN`）
  - `scripts/units/peregrine.gd:42`（`ORCA`）
  - `scripts/units/leizhu.gd:27`（`TTNK`）
  - `scripts/units/tungsten_hero.gd:60`（`TNKD`）
  - `scripts/units/sparkcore_hero.gd:67`（`TERROR`）
  上述入口全部在 `promote()` 中调用 `_grant_veteran(cap, false)` 授予 RA2 满级老兵等级（`veteran_level = 2`，UI 显示 `Lv.3 · 精英` / 三星徽章）。
- 唯独 `scripts/units/convoy_heroes.gd:promote(u, w, meta)`（负责遭遇战、远征与战区指挥中「老秤 `HARV`」与「引片 `FV`」的英雄晋升）漏掉了 `_grant_veteran(...)`，导致两位英雄出场均为 `veteran_level = 0`（`Lv.1 · 新兵`）。
- 核对原生数据：`HARV`（`data/ra2/units.json` & `data/yr_soviet.json`）与 `FV`（`data/ra2/units.json` & `scripts/units/unit.gd:1395-1400`）均完整配置了 `VeteranAbilities`、`EliteAbilities` 与精英武器（`HARV`：`20mmRapidE` / `ra2_weapon_id = "YR_SOV_20mmRapidE"`；`FV`：`HoverMissileE` 及乘员对应 `EliteWeaponN`）。

## 实际修改

1. `scripts/units/convoy_heroes.gd`：在 `promote(u, w, meta)` 中计算血量比例 `fraction` 后、叠加训练血量/火力倍率前，补齐 `u._grant_veteran(int(GameData.ra2_veteran_rules().get("cap", 2)), false)`。
   - 保持与其他英雄完全一致的授衔时机（不播晋升音效/飘字，并先刷新 `bonuses` 再按比例保留当前生命）。
   - 同时覆盖遭遇战（`hero_reinforcements.gd` / `convoy_heroes.gd:boarded`）、远征（`expedition/runtime.gd:437-439` 用 `maxi(unit.veteran_level, ...)` 保留）和战区指挥（`academy.gd:296` `force_grand_hero`）。
2. `tests/convoy_hero_regression.gd`：新增两条断言，验证 `FV`（引片）和 `HARV`（老秤）晋升后 `veteran_level == 2`、`veterancy_status().maxed == true`，且老秤当前生效武器切换为 `20mmRapidE`。

## 验证方法与范围

- 环境：Godot 4.7.2 无头模式（`--headless`）+ 隔离 `user://`（`CodexIronTideValidation/...`）。
- 实测结果：
  - `res://tests/hero_miner_attack.tscn`：**7 / 7 全通**（`exit=0`）。
  - `res://tests/convoy_hero_regression.tscn`：新增两条三星精英与精英武器断言及主体 **177 / 177 全部通过**；末尾 15 项失败来自共用基类 `commando_hero_regression.gd:expedition_case` 面向突击兵（`TANY`/`BORIS` 限造 1、名称前缀 `☆`）的历史遗留用例，与本次修改无关。
- 未验证范围：
  - `miner_selection_regression.tscn` 依赖 `RenderingServer.frame_post_draw`（需有头渲染环境），未在无头模式下完成。
  - 有头实机界面中三星徽章图标、状态栏 `Lv.3 · 精英` 文本与 `20mmRapidE` 弹道特效观感待实机试玩确认。
