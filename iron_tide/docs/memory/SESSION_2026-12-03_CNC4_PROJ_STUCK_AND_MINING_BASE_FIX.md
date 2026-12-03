# 2026-12-03 C&C4 导弹滞留地面与敌方自动采集站空降我方基地修复

## 问题现象与根因查实

1. **导弹/加农弹滞留地面（多发生在阵亡单位与绿箱子附近）**
   - 根因：在 Godot 4.7.2 GDScript 中，对已被 `free()` 释放的对象执行 `is` 类型判断会抛出运行时错误 `Left operand of 'is' is a previously freed instance.` 并中止当前函数。
   - 实锤入口：[projectile.gd](../../scripts/units/projectile.gd#L598) 中 `elif splinters.has("cnc4_weapon") and not (target is ForceFirePoint):` 与 [projectile.gd](../../scripts/units/projectile.gd#L660) 中 `elif target is Unit and AlliedAbilities.alive(target):` 均在未先判定 `is_instance_valid(target)` 的情况下直接对 `target` 使用 `is`。
   - 触发链路：一轮齐射中前一发弹体先击杀并释放目标（同时掉落绿色升级箱），紧随其后的在途 C&C4 导弹/加农弹抵达落点调用 `_explode()` 时，第 578 行已先置 `_detonated = true`，随后在第 598 行因 `target` 已释放抛错中断，未能执行第 671 行 `queue_free()`；后续帧 `_physics_process()` 在第 336 行见 `_detonated == true` 直接 `break`，不再扣减 `life`，导致弹体永久滞留在 `projectiles_root` 中并被 `ra3_stage_projectiles.gd` 持续渲染在地面（绿箱子旁）。
   - 同类隐患一并排查加固：`projectile.gd` 第 139 行 `target is Building`、`cnc4_commander.gd` 第 87/166 行与 `cnc4_supplies.gd` 第 95 行均补齐 `is_instance_valid(...)` 前置守卫。

2. **敌方自动采集站（`C4GDI_MINING_STATION`）可直接放进我方老家并拖延短局胜利判定**
   - 根因：`battle.gd:build_spot_ok()` 对 `C4GDI_MINING_STATION` 走专属分支 `Cnc4Progression.Mining.site_reason()`，跳过常规 `cached_placement_zones` 建造领地校验；而原 `site_reason()` 仅检查「300 范围内有矿」与「距己方采集站 ≥ 300」，未拦截战争迷雾盲放、未拦截敌方建筑/部队控制区；同时 `Cnc4Mining.expansion_site()` 从 `known_ore(ai)` 按距离遍历所有矿点，当 AI 铺完自家与中立矿后便直接将采集站部署到玩家主基地矿区。
   - 由于 `C4GDI_MINING_STATION` 带有 `["building", "economy"]` 标签且计入 `has_base_assets()`，即使推平敌方主基地，该隐蔽落在玩家家里的敌方采集站也会导致对局暂不结算胜利，直到拆毁该采集站才胜利。

## 实际修改入口

- [projectile.gd](../../scripts/units/projectile.gd)：第 139、598、660 行对 `target` 的 `is` 判断补齐 `is_instance_valid(target)` 守卫，确保目标中途阵亡释放后在途 C&C4 弹体正常完成 `_explode()` 并 `queue_free()`。
- [cnc4_commander.gd](../../scripts/rules/cnc4_commander.gd)：第 87 行 `tick_medkit` 与第 166 行 `progress_amount` 补齐 `is_instance_valid(...)` 前置守卫。
- [cnc4_supplies.gd](../../scripts/rules/cnc4_supplies.gd)：第 95 行 `on_kill` 补齐 `is_instance_valid(killer)` 前置守卫。
- [cnc4_mining.gd](../../scripts/rules/cnc4_mining.gd)：
  - `site_reason()`（2026-12-03 玩家实战反馈修订）：取消「附近有敌方建筑」与「附近有敌方部队」两项通用禁建拦截，仅保留 `300` 范围内有可采矿藏、距己方采集站 ≥ `300`、以及战争迷雾开启时须拥有当前视野（`position_visible_to`）的校验（常规地形/建筑/矿点/单位重叠仍由 `battle.gd:build_spot_ok()` 拦截）。
  - `expansion_site()`（AI 专属选址保护）：保留对尚未战败的敌对阵营出生点 `720` 范围内或更靠近敌方主基地一侧（`eh_d2 < home_d2 * 0.85`）且无己方/友军驻守时的远程空降禁令，并额外增加 `_near_hostile_building()` 检查（避开敌方存活建筑 `520 + radius` 范围），确保取消手动近距拦截后 AI 仍不会将采集站空降进玩家老家。
- [cnc4_gdi_skirmish_regression.gd](../../tests/cnc4_gdi_skirmish_regression.gd)：新增 7.13 专项断言，覆盖目标中途释放后在途沙暴导弹与守护者炮弹均正常引爆并 `is_queued_for_deletion()`。
- [cnc4_mining_regression.gd](../../tests/cnc4_mining_regression.gd)：覆盖附近存在敌方部队/敌方建筑（非重叠、有视野）时仍允许手动部署采集站、AI `expansion_site()` 避开玩家基地与存活建筑、无限岛 6 轮连续扩矿不落入玩家老家（`near_player=0`）、以及开启战争迷雾时禁止盲放远程采集站断言。

## 验证结果与未覆盖范围

- Godot 4.7.2 控制台版无头模式 + 独立 `%TEMP%` 隔离 `APPDATA`：
  - `res://tests/cnc4_gdi_skirmish_regression.tscn`：`CNC4_GDI_DONE errors=0`，`STDERR` 为空。
  - `res://tests/cnc4_mining_regression.tscn`：`MINE DONE errors=0`（含敌方部队/建筑附近允许手动部署、AI 选址避开玩家基地与建筑、无限岛 6 轮扩矿 `near_player=0` 及战争迷雾拦截断言），`STDERR` 为空。
  - `res://tests/ra3_3d_build_preview_regression.tscn`：`PASS=7 FAIL=0`，`STDERR` 为空。
- 未覆盖范围：有头真机 3D 透视战场长局实战体验待玩家试玩确认。
