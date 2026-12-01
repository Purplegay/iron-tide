# 会话记录：单位养成新增尤里阵营（肉鸽遭遇解锁）

- **日期**：2026-12-01
- **目标**：在驻防基地「单位养成」中增加尤里阵营（全 16 个可建造单位 + 盖特机炮 `YAGGUN`），且必须先在肉鸽模式（铁潮远征）中遇到尤里才可解锁。

## 查实的机制与发现

1. **单位养成白名单与防御建筑漏检**：
   - `scripts/rules/auto_skill_loadout.gd` 的 `roster()` 原先单位循环仅遍历 `["allied", "soviet"]`，但防御建筑循环 `for id in GameData.building_index: if Scope.defense(id)` 未按阵营过滤，导致 `YAGGUN`（盖特机炮，`faction="yuri"`, 带 `weapon` 与 `defense` tag）在尤里未接入时就可能混入 `roster()`。
   - 现新增 `AutoSkills.refit_factions()` 统一约束单位与防御建筑的阵营范围；`YAPSYT`（心灵控制塔）与 `NATBNK`（坦克碉堡）无普通 `weapon`，不满足 `Scope.defense()`，暂不进入防御建筑技能槽，符合既有防御卡范围定义。
2. **尤里单位目录与固有技能**：
   - `GameData.faction_unit_catalog("yuri", true)` 含 16 个可建造单位：`INIT`、`YENGINEER`、`BRUTE`、`VIRUS`、`YURI`、`YURIPR`、`LTNK`、`YTNK`、`SMIN`、`PCV`、`MIND`、`TELE`、`CAOS`、`DISK`、`YHVR`、`BSUB`（`CMISL` 为 `tech_level=-1` 且无 `built_at`，自动排除）。
   - `UnitSkillLayout.PRIMARY` 原先遗漏了 `YENGINEER`，已补齐 `"YENGINEER": "allied_engineer"`，使单位养成详情页正确显示「Q 固有主动：工程作业」。
3. **肉鸽遭遇尤里的准确边界**：
   - 肉鸽第 1 关起混合增援波次 `Campaign.GROUND_MIX[0]` 就会空降三阵营混编单位（含 `INIT`），因此不能把普通关卡空降混编兵当成解锁条件，否则第 1 关打盟/苏就会误解锁。
   - 改为仅当在铁潮远征中：**① 实际进战对阵含尤里阵营的对手**（单线 `route.enemy == "尤里"`、多线 `Campaign.enemy_roster` 包含 `"尤里"`、战场 `roster_faction(side) == "yuri"`，或友军尤里联络员基地参战），或 **② 在远征战场营救/接触尤里阵营联络员**（`marta` / `karlo` / `elias`）时立即永久解锁。
   - 老档若 `contact_archive` 或 `contact_transcripts`（`rescued == true`）或既有远征档 `field_contacts` / `training_permits` 已含尤里记录，加载时自动兼容解锁。

## 实际修改入口

- [meta_progress.gd](../../scripts/autoload/meta_progress.gd)：新增持久化字段 `yuri_refit_unlocked`，新增 `is_yuri_refit_unlocked()`、`entity_refit_unlocked()`、`unlock_yuri_refit()` 及老档联络员记录迁移；在 `can_buy_unit_upgrade()`、`set_unit_skill()`、`buy_talent_slot()`、`set_unit_talent()` 施加门禁。
- [talent_unlock.gd](../../scripts/rules/talent_unlock.gd)：在 `quote()` 增加 `meta.entity_refit_unlocked(unit_id)` 校验。
- [auto_skill_loadout.gd](../../scripts/rules/auto_skill_loadout.gd)：新增 `refit_factions()`，并在 `roster()` 对单位与防御建筑统一按已解锁阵营过滤。
- [unit_skill_layout.gd](../../scripts/units/unit_skill_layout.gd)：`PRIMARY` 补充 `"YENGINEER": "allied_engineer"`。
- [runtime.gd](../../scripts/expedition/runtime.gd)：进战 `setup()` 末尾检测 `_battle_has_yuri_presence()`，遇尤里即永久解锁并弹出局内通知。
- [field_operations.gd](../../scripts/expedition/field_operations.gd)：营救 `country == "尤里"` 联络员时立即解锁并弹提示。
- [run.gd](../../scripts/expedition/run.gd) & [insights.gd](../../scripts/expedition/insights.gd)：`load_run()` / `flush_income()` / `settle()` / `retreat()` 补齐持久化重投、老远征档恢复及战报标记，战报展示「驻防基地 · 单位养成已解锁『尤里阵营』」。
- [meta_screen.gd](../../scripts/screens/meta_screen.gd)：新增 `_sync_unit_factions()` 与 `YuriRefitLockHint` 锁态提示条，在切页与 `_refresh()` 时动态同步阵营下拉框、`refit_roster` 与锁态可见性。
- [gm.gd](../../scripts/autoload/gm.gd) & [gm_console.gd](../../scripts/admin/gm_console.gd)：新增 `cmd_unlock_yuri_refit()` 与 GM 按钮 `UnlockYuriRefit`。
- [skill_scope_regression.gd](../../tests/skill_scope_regression.gd)：对齐防御建筑 `refit_roster` 门禁断言 `MetaProgress.entity_refit_unlocked(id)`。
- [yuri_refit_unlock_regression.gd](../../tests/yuri_refit_unlock_regression.gd) & [yuri_refit_unlock_regression.tscn](../../tests/yuri_refit_unlock_regression.tscn)：新增端到端无头回归测试。

## 验证方法与证据

- **环境**：Godot 4.7.2 无头模式（`--headless` + 临时隔离 `APPDATA\CodexIronTideValidation` + 隐藏控制台，零污染原存档）。
- **通过结果**：
  - `tests/yuri_refit_unlock_regression.tscn`：**91/91 通过**，0 失败，退出码 0，stderr 为空。
  - `tests/expedition_yuri_opponent_regression.tscn`：**79/79 通过**，0 失败，退出码 0，stderr 为空。
  - `tests/refit_skin_regression.tscn`：**148/148 通过**，0 失败，退出码 0。
  - `tests/progression_bookmarks_regression.tscn`：**16/16 通过**，0 失败，退出码 0，stderr 为空。
  - 另测 `tests/auto_skill_loadout_regression.tscn`：全部 `Auto.roster()`、`refit_roster` 与装配断言通过，仅存既有基线文案 `"没有需要替换的技能。"` vs `"无需调整"` 这一处既有无关失败。
- **未验证范围**：有头实机窗口下驻防基地「单位养成」尤里锁态提示条的视觉排版与 17 项尤里模型切换观感待实机试玩确认。
