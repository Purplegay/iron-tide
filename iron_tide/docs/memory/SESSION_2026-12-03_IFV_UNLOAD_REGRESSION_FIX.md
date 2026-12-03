# v0.38 · 2026-12-03 · IFV 卸载回归 6 项失败与英雄卡装配空键报错修复

## 1. 问题与根因

隔离回归 `res://tests/allied_abilities_regression.tscn` 在 `iron_tide`（扩展）模式下稳定出现 6 项失败（234 / 240）与 1 处运行时脚本报错：

1. **真实运行时脚本报错（`scripts/units/unit.gd:1110`）**：
   - 在扩展模式遭遇战中，我方第一辆搭载步兵的多功能步兵车（`FV`）登车时会经 `unit_logistics.gd:204 -> convoy_heroes.gd:boarded() -> promote()` 晋升为英雄「银片」（`academy_hero = "FV"`），并在 `promote()` 末尾调用 `Unit.equip_hero_cards()`。
   - `equip_hero_cards()` 直接读取 `bonuses.attack_bonus` 与 `bonuses.defense_bonus`（未用 `.get(..., 1.0)` 兜底），当 `bonuses` 缺失对应键（例如测试 `activate()` 清空 `actor.bonuses = {}` 或精简状态字典）时抛出 `SCRIPT ERROR: Invalid access to property or key 'attack_bonus' on a base object of type 'Dictionary'`，中断 `_init_native_skills()` 与 `UnitSkillLayout.ensure(self)`。
2. **6 项 `iron_tide: unload restores original missile weapon` 失败原因（`tests/allied_abilities_regression.gd:43`）**：
   - 同一辆 `FV` 在首次登车时被 `Convoy.promote()` 按英雄机制直接提升至满星精英（`veteran_level = 2`），`_refresh_veteran_bonuses()` 为其装上 3 星精英导弹武器 `_vet_elite_weapon`（`HoverMissileE`，`damage: 80, burst: 4`）。
   - 随后 6 种步兵（`E1`、`GGI`、`ENGINEER`、`GHOST`、`SNIPE`、`CLEG`）逐一卸载后，`ifv._active_weapon()` 均已正确恢复为该 3 星精英 IFV 对应的空车导弹 `HoverMissileE`（并未卡在乘客武器上）；但测试仍将其与登车前 0 星状态缓存的 `original`（`HoverMissile`，`damage: 25, burst: 2`）做全等比对，导致 6 次全部失败。

## 2. 实际改动

- [unit.gd](../../scripts/units/unit.gd#L1106-L1119)：`equip_hero_cards()` 中 4 处 `bonuses.attack_bonus` / `bonuses.defense_bonus` 改为 `bonuses.get("attack_bonus", 1.0)` / `bonuses.get("defense_bonus", 1.0)`，与同文件 `_apply_passive()` 保持一致，避免空键触发脚本中断且保持正常对局数值 100% 不变。
- [allied_abilities_regression.gd](../../tests/allied_abilities_regression.gd#L41-L45) & [allied_abilities_regression.gd](../../tests/allied_abilities_regression.gd#L341-L344)：
  - 卸载恢复导弹断言按实际星级期望比对（已晋升 2 级精英时比对 `ifv._vet_elite_weapon` `HoverMissileE`，未晋升时比对 0 星 `original` `HoverMissile`）；
  - 在 `stealth_and_swimming()` 的第二辆普通 `FV`（不触发英雄晋升配额）卸载断言中补充 `ifv.veteran_level == 0 and ifv._active_weapon() == ifv.weapon`，同时覆盖扩展模式下普通 0 星 IFV 卸载恢复 0 星导弹与英雄 3 星 IFV 卸载恢复精英导弹两种路径。

## 3. 验证范围与结果

- **资源无头导入**：Godot 4.7.2 隔离 `APPDATA` 执行 `--headless --path . --import`，`EC=0`，`errs=0`。
- **隔离无头回归**（`%TEMP%\CodexIronTideValidation\ifv_unload_run`，`use_custom_user_dir=true`）：
  - `res://tests/allied_abilities_regression.tscn`：**240 / 240 全绿（`EC=0, fail=0, engine_errs=0`）**，原有 6 项失败与 `equip_hero_cards` 脚本报错均清零。
  - `res://tests/logistics_regression.tscn`：**206 / 206 全绿（`EC=0, fail=0, engine_errs=0`）**，基础装载/卸载链路无回归。
  - 备注：复测 `convoy_hero_regression.tscn` 时其前半段全部英雄晋升与卸载检查通过（177/192），后半段 15 项 `chrono slot / barracks queue` 失败属仓库内既有独立问题，未在本次任务越权修改。
- **未验证范围**：未打开有头窗口实机目检（纯逻辑与回归修复）。
