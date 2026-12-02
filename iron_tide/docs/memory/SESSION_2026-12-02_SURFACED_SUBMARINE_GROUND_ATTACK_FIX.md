# 2026-12-02 修复：潜艇浮出水面时地面单位无法攻击

## 问题现象与查实机制

- **玩家反馈**：潜艇浮出水面后，地面单位依然无法攻击它。
- **原版《红色警戒2：尤里的复仇》机制核对**（核对 `rulesmd.ini` / `ts-ra2` `WeaponTargeting.canTargetNaval()`）：
  - `NavalTargeting=0`（`UnderwaterNever`，绝大多数地面单位、普通水面舰船、空军与防御建筑的默认值）仅禁止攻击**处于潜航状态（`submerged`）**的潜艇/水下单位；一旦潜艇因出厂、开火或受击**浮出水面（`dive_remaining` 计时生效）**，所有普通地面单位、防御建筑与驻军建筑均可直接锁定并开火攻击，直到其停火并经过 `dive_delay`（`CloakDelay`）重新潜入水下。
  - `NavalTargeting=6`（`NavalNone`，如军犬 `DOG`/`ADOG`/`SOV_DOG`、恐怖机器人 `DRON`、神盾 `AEGIS`、混沌无人机 `CAOS`）无论潜艇是否浮出水面均不可攻击海军目标。
  - `NavalTargeting=1`（`DEST`/`CDEST` 驱逐舰）对潜艇（含浮出状态）继续保留副武器反潜机分派；`NavalTargeting=2`（`ASW` 鱼鹰反潜机）仍仅允许攻击水下类型单位。
- **根因定位**：
  1. `scripts/units/naval_contact.gd:weapon_allows()` 仅检查目标是否为水下单位类型（`UNDERWATER_UNITS`），未区分潜航态与浮出态，导致所有 `NavalTargeting=0` 单位对浮出水面潜艇一律返回 `false`。
  2. `scripts/buildings/building.gd:_valid_weapon_target()` 第 2540 行直接以 `u._is_underwater_type` 拒绝目标，导致防御塔无法攻击浮出水面的潜艇。
  3. `scripts/units/civilian_orders.gd:visible_enemy()` / `order_block_reason()` 直接以 `_is_underwater_type` / `underwater_type()` 拦截，导致驻军建筑与坦克碉堡无法攻击浮出水面的潜艇。
  4. `scripts/units/head_games_weapons.gd:tower()` 第 67 行直接以 `underwater_type()` 拦截，导致心灵控制塔无法锁定浮出水面的潜艇。
  5. `scripts/units/unit.gd` 第 3864 行与第 5013 行对雷鸣潜艇 `BSUB` 漏了开火（鱼雷）及受击浮出水面调用（此前仅发射 `CruiseLauncher` 导弹时调了 `NavalContact.surface()`）。

## 实际修改入口

- `scripts/units/naval_contact.gd`：更新 `NavalContact.weapon_allows()`：
  - 非水下类型保持 `return unit.unit_id != "ASW"` 零额外开销快路；
  - `targeting == 6` 返回 `false`；
  - `NAVAL_TARGETING_SUB`（`{1,2,3,4,5,7}`）返回 `true`；
  - `targeting == 0` 在目标具有 `dive_remaining`（浮出水面）时返回 `true`；潜航中则仍仅限射程内拥有反潜能力的坦克英雄。
- `scripts/buildings/building.gd`：`_valid_weapon_target()` 改为仅拦截潜航态 `u._is_underwater_type and not u.special.has("dive_remaining")`。
- `scripts/units/civilian_orders.gd`：`visible_enemy()` 与 `order_block_reason()` 改为仅拦截潜航态（`submerged`）。
- `scripts/units/head_games_weapons.gd`：`tower()` 改为 `NavalContact.submerged(unit)`。
- `scripts/units/unit.gd`：补齐 `BSUB` 开火（含鱼雷）及受伤时的 `NavalContact.surface(self)`。
- `tests/asw_regression.gd`：新增 `surfaced_ground_attack()` 覆盖 `ra2` / `iron_tide` 双模式下的潜航拦截、浮出后坦克/大兵/防御塔/驻军锁定与实射命中保持浮出、`NavalNone` 军犬仍拒绝、驱逐舰仍保留鱼鹰而非 155mm、重新下潜恢复不可攻击、雷鸣潜艇受击浮出可被地面坦克锁定。
- `tests/tank_hero_regression.gd` & `tests/full_frame_regression.gd`：确保坦克英雄反潜射程断言针对真实潜航状态潜艇，并同步 `reference_naval_allowed` 对照规则。

## 验证范围与结果

- **运行环境**：Godot 4.7.2 无头控制台（`Godot_v4.7.2-stable_win64_console.exe --headless`），独立临时隔离工程与 `CodexIronTideValidation/surfaced-sub` 自定义用户目录 + 隔离 `APPDATA`，全程传 `--campaign-test-no-autosave`，未触碰玩家存档。
- **实测结果**：
  - `tests/asw_regression.tscn`：**110 / 110** 通过（0 失败，EXIT=0）
  - `tests/tank_hero_regression.tscn`：**79 / 79** 通过（0 失败，EXIT=0）
  - `tests/full_frame_regression.tscn`：**74 / 74** 通过（0 失败，EXIT=0）
  - `tests/soviet_naval_regression.tscn`：**112 / 112** 通过（0 失败，EXIT=0）
  - `tests/sonic_regression.tscn`：**486 / 486** 通过（0 失败，EXIT=0）
  - `tests/yuri_skirmish.tscn`：通过（EXIT=0）
- **备注**：运行期间日志中出现来自工作区既有外部未提交修改的 `res://scripts/warzone/battle_runtime.gd:219` 解析报错，与本次修改无关且未改动该文件；未进行有头实机画面与鼠标交互手感试玩验证。
