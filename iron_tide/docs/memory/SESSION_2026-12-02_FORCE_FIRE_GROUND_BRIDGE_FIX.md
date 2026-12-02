# 强制攻击（Ctrl+左键 / A+左键）不能打空地和桥问题修复（2026-12-02）

## 查实的根因（4 处叠加）

1. **多方结盟遭遇战中 `ForceFirePoint` 与同队电脑友军被误判为不可攻击友军（空地和桥全军失效）**：
   - `ForceFirePoint.side` 缺省值为 `"enemy"`（[force_fire_point.gd](../../scripts/units/force_fire_point.gd)）。在 2v2 / 3v3 / 4v4 等多方结盟遭遇战中，只要玩家将电脑 1（席位 1，ID `"enemy"`）分到与玩家（`"ally"`）同队，`BattleRequest.house_teams["ally"] == BattleRequest.house_teams["enemy"]` 即成立。
   - `ForceFire.reason()` 在正式下令（写入 `special[ForceFire.KEY]`）前调用 `actor.attack_domain_valid(target)` → `unit._weapon_domain_valid()`；因当时 `ForceFire.active(self, target)` 仍为 `false`，且 `_weapon_domain_valid()` 的 `house_teams` 同队拦截分支对 `ForceFirePoint`（`target_slot == -1, target_side == "enemy"`）与同队 AI 友军均未区分显式强制攻击预检，导致所有作战单位对全图每一块空地和每一座桥都返回 `"武器不能攻击这种目标"`、光标变红叉（`"blocked"`）且拒绝开火。
   - 同样原因下，`ForceFire.weapon_reason()` 对 `AffectsAllies=no` 弹头在 `ForceFirePoint` 上误报 `"该武器不能伤害友军"`；`building._valid_weapon_target()`、`unit._weapon_target_valid()`、`unit._refresh_target()` 也未显式排除 `ForceFirePoint` 参与友军/同边判断。
2. **立体抬升高桥（`yr_all02umd` 好莱坞、`yr_hills` 丘陵）点击可见桥面未反投影**：
   - `ForceFire.pick()` 直接用原始屏幕反算世界坐标创建 `ForceFirePoint`，未像移动命令那样调用 `world.ground.overpass.pick_deck(point)`，导致在存在 `RISE` 抬升偏移的高桥上点击可见桥面时，炮弹落点偏离逻辑桥段约 116 px，对桥面造成 0 伤害。
3. **9 张三车道高桥（`OVERPASS_IDS`）外侧车道在 `BridgeDamage.blast()` 中漏算伤害**：
   - `NativeMaps` 为保持存档节段键兼容，在 `bridge_decks` 与 `bridge_sections` 中仅存中心 1 格宽锚点矩形，而实际桥面展开为 3 车道（`yr_all02umd` 为 `anchor - 2..0`，其余 8 张高桥为 `anchor - 1..+1`）。
   - 具有小溅射半径的武器（如灰熊/犀牛/天启 `CellSpread = 0.5`，约 `27.5 px`）命中三车道外侧车道时，到 1 格宽中心矩形的距离超过 `reach`，导致直接命中桥面却 0 伤害或异常衰减。
4. **跨水桥梁 `ForceFirePoint.is_naval` 判定仅查 `in_water()` 排除了桥面**：
   - 跨水高桥与低桥上 `path_service.in_water()` 为 `false`，导致 `LandTargeting=1` 的潜艇（`SUB`）与海豚（`DLPH`）无法强制攻击跨水桥梁（尽管桥梁位于水面之上）。

## 实际修改入口

- [scripts/units/force_fire.gd](../../scripts/units/force_fire.gd)：
  - `pick()` 落回地面点时，若地图挂载了 `overpass` 则先经 `overpass.pick_deck(point)` 反投影到逻辑桥面坐标；新增 `_point_in_water()`，通过 `path_service.in_naval_water(point)` 与原图 `bridge_base & 2` 准确识别水面及跨水桥梁（纯陆地与旱桥仍为 `false`）。
  - `reason()` 调用 `actor.attack_domain_valid(target, true)` 透传显式强制攻击意图；`weapon_reason()` 对 `ForceFirePoint` 跳过 `AffectsAllies=no` 友伤拦截。
- [scripts/units/unit.gd](../../scripts/units/unit.gd) & [scripts/units/open_topped.gd](../../scripts/units/open_topped.gd)：
  - `attack_domain_valid(target, force_order := false)`、`_weapon_domain_valid(..., force_order := false)` 与 `OpenTopped.cargo_can_attack(..., force_order := false)` 支持显式强制攻击透传；`_weapon_domain_valid()` 在 `force_order` 或 `ForceFirePoint` 时跳过 `house_teams` 同队拦截（常规自动索敌仍严格保护同队 AI 友军，且借助 `live_checked` 零增加单位/建筑热路径开销）。
  - `_weapon_target_valid()` 与 `_refresh_target()` 将 `ForceFirePoint` 明确视作地形坐标，不再误判为同边单位。
- [scripts/buildings/building.gd](../../scripts/buildings/building.gd)：
  - `_valid_weapon_target()` 中 `else` 分支对 `ForceFirePoint` 不按 `BattleRequest.friendly()` 判为友军。
- [scripts/world/bridge_damage.gd](../../scripts/world/bridge_damage.gd)：
  - 新增 `_hit_box()`，在不改变 `world.allied_state[KEY]` 原始 `section: Rect2` 存档键的前提下，将全部 9 张三车道高桥的受击与溅射判定盒按原图车道偏移展开至完整 3 车道宽度，保证任意车道直击满额掉桥血。
- [tests/force_fire_ground_bridge_regression.gd](../../tests/force_fire_ground_bridge_regression.gd) & `.tscn`：新增专项无头回归场景。

## 验证范围与结果

Godot 4.7.2 无头隔离存档（`CodexIronTideValidation/forcefire`）：
- `tests/force_fire_ground_bridge_regression.tscn`：**55 / 55 PASS**（0 失败，exit 0），覆盖 `ra2`/`iron_tide` 双规则下 2v2 电脑 1 结盟空地/桥梁/AI 友军/敞篷载具/防御建筑/`AffectsAllies=no` 弹头强制攻击、`yr_hills` 与 `yr_all02umd` 立体抬升高桥可见桥面反投影、`yr_bayopigs` 三车道外侧车道满额掉血及 `yr_bayopigs`/`yr_crctbrd` 潜艇与海豚跨水桥可打、纯陆地仍拒；
- `tests/force_fire_regression.tscn`：**201 / 201 PASS**（含独立冷启动读档恢复强制打地点与在途炮弹，exit 0）；
- `tests/bridge_damage_regression.tscn`：**PASS**（exit 0）；
- `tests/bridge_weapons_regression.tscn`：**216 / 216 PASS**（exit 0）；
- `tests/high_bridge_overpass_regression.tscn`：**93 / 93 PASS**（exit 0）；
- `tests/full_frame_regression.tscn`：**74 / 74 PASS**（exit 0）；
- `--headless --import`：**EXIT=0**，零 `SCRIPT ERROR` / `ERROR`。

## 待验证范围

- 有头实机窗口中，在 2v2 结盟遭遇战、好莱坞/丘陵高桥及跨水桥上使用 `Ctrl+左键` 与 `A+左键` 强制打空地、打桥外侧车道的光标与弹着点实机手感待玩家试玩确认。
