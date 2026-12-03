# 禁止 AI 触发任何英雄单位（2026-12-03）

## 背景与根因

此前虽已在 `GameData.UNIQUE_HERO_TYPES` 和 `building.gd` 中禁止 AI 自主生产独立英雄单位（谭雅、鲍里斯、尤里X、娜塔莎、好莱坞三巨星），但英雄学院的**增援/晋升触发机制**仍允许 AI 拥有独立英雄配额：

1. `scripts/rules/academy.gd` 中 `reinforcement_unlocked(id, side)` 写为 `return side != "ally" or ...`，导致所有 AI 阵营（`"enemy"` 及多电脑房）直接通过资格检查；
2. `scripts/rules/hero_reinforcements.gd`（武装采矿车「老秤」、飞机「游隼」）与 `scripts/rules/leizhu_reinforcements.gd`（第 3 辆磁能坦克「雷铸」）均未在入口与 `tick` 中排除 AI；
3. `scripts/units/convoy_heroes.gd` 的 `boarded(u)` 对 `u.side != "ally"` 直接放行，导致 AI 的多功能步兵车 (`FV`) 只要乘载步兵即晋升为英雄「引片」；
4. `Academy.promote`、`Convoy.promote`、`Leizhu.promote`、`TungstenHero.promote`、`SparkcoreHero.promote`、`Stars.promote` 等晋升入口未统一拦断 AI，且 `NEUTRALSTUDIO` 建造与 `YURIKO` 未统一纳入防线。

## 实际修改入口

- `scripts/autoload/game_data.gd`：`UNIQUE_HERO_TYPES` 补入 `"YURIKO"`，覆盖 `ai_product_allowed`、建筑生产与克隆缸拦截。
- `scripts/rules/academy.gd`：`reinforcement_unlocked`、`built`、`promote` 统一拒绝 `side != "ally"` 或 `BattleRequest.is_ai_house(side)`。
- `scripts/rules/hero_reinforcements.gd`、`scripts/rules/leizhu_reinforcements.gd`、`scripts/rules/pair6_reinforcements.gd`：`produced`、`building_ready`、`_evaluate` 入口拦断 AI；`tick` 中对旧存档可能残留的 AI `pending` 记录直接置 `false` 退役，不刷英雄。
- `scripts/units/convoy_heroes.gd`：`boarded` 仅允许玩家 (`ally`) 触发 `FV` 英雄解锁/晋升；`promote` 入口拦截 AI。
- `scripts/units/leizhu.gd`、`scripts/units/peregrine.gd`、`scripts/units/tungsten_hero.gd`、`scripts/units/sparkcore_hero.gd`、`scripts/rules/hollywood_heroes.gd`：各英雄 `promote` / `eligible_owner` 入口统一拦截 AI。
- `scripts/world/battle.gd`：`NEUTRALSTUDIO` 建造队列（`request_structure`）与出兵晋升（`spawn_unit`）仅限玩家方。
- `scripts/world/retail_team_planner.gd`：AIMD 编队补兵跳过 `not GameData.ai_product_allowed(id)` 的英雄单位。
- `tests/ai_hero_production.gd`、`tests/convoy_hero_regression.gd`、`tests/leizhu_base_regression.gd`：更新原“敌方独立配额”旧断言，扩充覆盖独立英雄、中立制造所、全部 15 位学院英雄、多电脑房（含友军 AI）及旧存档残留 AI 待增援记录退役的无头验证。

## 验证范围与结果

在 Godot 4.7.2 无头模式 + `.validation/CodexIronTideValidation/` 隔离存档下实测：

- `tests/ai_hero_production.tscn`：**109/109** 全部通过（涵盖全部 8 个 `UNIQUE_HERO_TYPES`、中立制造所、15 位学院英雄、`FV` 上车、`HARV`/`TTNK`/`ORCA`/`TNKD`/`TERROR` 触发与直接 `promote`、多电脑房 `enemy`/`house2`/`house3`、旧存档 AI `pending` 退役及玩家自身资格保留）。
- `tests/peregrine_faction_regression.tscn`：**91/91** 全部通过。
- `tests/hollywood_heroes.tscn`：**144/144** 全部通过。
- `tests/tank_hero_regression.tscn`：退出码 0 全部通过。
- `tests/convoy_hero_regression.tscn`：AI 禁英雄断言（`enemy AI boarding IFV never triggers hero`）及遭遇战老秤/引片用例通过（该脚本末尾远征用例存在既有无关失败）。
- `tests/leizhu_base_regression.tscn`：AI 禁英雄断言（`enemy AI production never triggers Leizhu gift`）通过（该脚本同步 `_process` 生产循环存在既有无关失败）。

### 未验证范围

- 尚未进行有头长局实机多 AI 对战观感试玩；战役脚本显式剧情放置的敌方角色（如指定阵营直接 `spawn_unit` 的尤里X）保持既有规则不变。
