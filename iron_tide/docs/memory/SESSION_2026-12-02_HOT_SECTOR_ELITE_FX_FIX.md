# 2026-12-02 热驻留多战区下三星攻击特效与弹着爆炸缺失修复

## 问题现象与查实机制

- 玩家反馈截图：战区指挥（SLG）非老家战区中，满级三星英雄「灰熊坦克 · 北辰」（`MTNK`，`veteran_level == 2`）及其召唤的「时差车」（`twin`）向敌方武装采矿车（`HARV`）开火后，仅能看到 tiny `4×4` 原版炮弹贴图 `120MM.png`，三星炮口火光 `VTMUZZLE`、三星爆燃弹着动画 `VTEXPLOD` 及各类炮口闪光/光束/爆炸特效全部消失。
- 查实根因：
  - 战区指挥热驻留池（`scripts/warzone/grand_world_host.gd::_hot_sectors`）会在后台预热及切图保留多个 `BattleScreen` 子节点于 `sector_host` 下；挂起战区经 `grand_sector_runtime.gd::hot_suspend()` 设为 `visible = false` 且 `process_mode = Node.PROCESS_MODE_DISABLED`，但该挂起战区的 `Battle.effects_root` 与 `Battle.projectiles_root` 仍留在全局场景树组 `"effects_root"` / `"projectiles_root"` 中，并排在后进入战区之前。
  - `scripts/core/effects.gd::_host()` 原先直接调用 `tree.get_first_node_in_group("effects_root")`，导致进入第 2 个及后续热驻留战区后，所有走 `Effects._host()` 的特效——包括 `Unit._spawn_muzzle_fx()` 的 `VTMUZZLE`/`GUNFIRE`、`Projectile._spawn_ra2_impact()` 的 `VTEXPLOD`/命中爆炸/弹坑、`Effects.spawn_flash/beam/impact/sparks/text`——全部被错误挂载到隐藏且已禁用的第 1 战区 `effects_root` 中（既不可见，又因父节点禁用而冻结泄漏）。
  - 同时发现同类隐患：`scripts/buildings/building.gd:2777` 的防御建筑发射弹道与 `scripts/units/unit.gd:4087` 的 `_pick_projectile_parent()` 也调用了 `get_first_node_in_group("projectiles_root")`，在多战区热驻留场景下会把建筑弹道射入隐藏的首战区。

## 实际修改

1. `scripts/core/effects.gd`：
   - 新增 `_is_active_host(node)`（沿祖先链检查无 `PROCESS_MODE_DISABLED`，且在 `get_tree().paused` 暂停时仍判为活跃）与 `active_group_node(tree, group)`（单节点直接快退零开销；多节点优先返回活跃且 `is_visible_in_tree()` 的宿主，再回退活跃隐藏宿主与首个有效节点）。
   - `Effects._host()` 改用 `active_group_node(tree, &"effects_root")`。
2. `scripts/units/unit.gd`：
   - 新增 `_effects_host()` 优先返回所属 `_battle_world().effects_root`，再回退 `Effects._host()`；接入 `_spawn_muzzle_fx()`、`_spawn_impact_anim()`、突击兵皮肤开火/命中特效。
   - `_pick_projectile_parent()` 改用 `Effects.active_group_node(tree, _SN_PROJECTILES_ROOT)`。
3. `scripts/units/projectile.gd`：
   - 新增 `_effects_host()` 优先通过 `get_parent().get_parent()` 解析所属 `Battle.effects_root`，再回退 `Effects._host()`；接入 `_spawn_ra2_impact()`、`Ra2Fx.spawn_scorch()` 与静默声呐出场特效。
4. `scripts/buildings/building.gd`：
   - 防御建筑发射弹道优先使用 `battle.projectiles_root`，再回退 `Effects.active_group_node(get_tree(), &"projectiles_root")`；新增 `_effects_host()` 使建筑炮口火光、命中动画与弹坑优先挂到所属 `battle.effects_root`。
5. `tests/hot_sector_elite_fx_regression.gd` & `.tscn`：
   - 新增专项无头回归，模拟双战区热驻留（战区 1 隐藏禁用、战区 2 活跃），覆盖 `Effects._host()` 与 `projectiles_root` 活跃选择、暂停鲁棒性、北辰三星 `105mmE` 开火与命中（`EliteCannonFx` + `VTMUZZLE` + 英雄皮肤闪光 + `VTEXPLOD` 全部落在战区 2 且战区 1 零泄漏）、时差车 `VTMUZZLE`、防御建筑 `GTGCAN` 弹道与炮口特效，以及切回战区 1 后宿主自动恢复。

## 验证方法与范围

- 环境：Godot 4.7.2 无头模式（`--headless`）+ 隔离 `APPDATA`（`CodexIronTideValidation`）。
- 实测结果：
  - `res://tests/hot_sector_elite_fx_regression.tscn`：**22 / 22 全通过（`failed=0`，`EXIT=0`，0 SCRIPT ERROR）**，证据 `.validation/hot-sector-elite-fx/result.json`。
  - `res://tests/elite_cannon_fx_regression.tscn`：**804 / 804 全通过（`failed=0`，`EXIT=0`，0 SCRIPT ERROR）**，证据 `.validation/debug-elite-fx/result.json`。
- 未验证范围：
  - 有头实机窗口中多战区反复切进切出后的三星火光/爆炸观感与完整大世界流程待实机试玩确认。
