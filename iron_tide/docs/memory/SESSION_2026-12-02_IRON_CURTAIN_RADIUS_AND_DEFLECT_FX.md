# 铁幕判定范围扩大与全模式受击偏折特效升级（2026-12-02）

## 问题与查实机制
1. **RTS 铁幕判定范围过小**：`scripts/units/soviet_specials.gd` 原 `IRON_RADIUS := 1.4 * CELL`（`77.0 px`），远小于力场护盾（`220.0 px`）与基因突变（`275.0 px`），且 `superweapon()` 仅对建筑减去 `footprint_clearance()`，未对载具减去 `target.radius`，导致紧邻边缘的重型装甲极易漏判。
2. **RTS 铁幕受击特效偏暗、偏小且不跟随目标**：`SovietSpecials.deflect_hit()` 虽调用原版 `IRONFX`（`37×38 px`），但设置了 `effect.tint.a = 0.5`、未开启 `is_bright` 叠加发光，且位置锁定在受击瞬间的 `actor.art_center()` 不会随移动单位更新，连发集火期间被单节点 meta 完全静默节流。
3. **战区指挥 SLG 铁幕护盾未走真实铁幕**：`scripts/warzone/battle_runtime.gd` 原通过 `unit.add_buff("convoy_invulnerable", 15.0, 1.0)` 实现开局 15 秒无敌，只在 `unit.gd` 扣血末端归零，缺失黑红铁幕脉冲与 `deflect_hit` 受击偏折特效/音效。
4. **3D 列传 TPS 护盾/无敌受击反馈不足**：`scripts/chronicles_tps/` 中 Boss 极昼护盾/无敌期及玩家护盾吸伤缺少统一的 3D `IRONFX` 序列帧与护盾罩受击震荡反馈。

## 实际修改入口
- [soviet_specials.gd](../../scripts/units/soviet_specials.gd)：
  - `IRON_RADIUS` 由 `1.4 * CELL`（`77.0 px`）扩大至 `3.0 * CELL`（`165.0 px`），并在 `superweapon()` 中为 `Unit` 减去 `float(target.radius)`，同步将施放动画 `IRONBLST` 放大为 `px_scale = 1.6` 且 `is_bright = true`。
  - 升级 `deflect_hit(actor, damage)`：按目标半径自适应缩放 `IRONFX`（`1.35× ~ 2.85×`）、开启 `is_bright = true` 叠加发光（`Color(1.0, 0.46, 0.38, 0.95)`）、绑定 `follow_actor = actor` 跟随移动单位，并叠加 `Effects.spawn_iron_deflect()` 赤红双环波纹、爆闪与火星；保留同目标 `iron_deflection` meta 共享策略，持续集火每 `180 ms` 补放偏折波纹与火星。
- [ra2_fx.gd](../../scripts/core/ra2_fx.gd)：为 `Ra2Fx` 新增可选 `follow_actor: Node`，每帧同步目标 `art_center()`。
- [effects.gd](../../scripts/core/effects.gd)：新增 `Effects.spawn_iron_deflect()` 与内部类 `IronDeflectRing`（叠加混合双层赤红偏折波纹 + 中心亮核 + 6 道辐射电弧棘刺，支持跟随目标）。
- [battle.gd](../../scripts/world/battle.gd)：为 `IronCurtain` 超武瞄准预览圈补充更清晰填充、内环脉冲与中心十字准星（同步使用 `165.0 px` 半径）。
- [battle_runtime.gd](../../scripts/warzone/battle_runtime.gd)：战区指挥「铁幕护盾」由 `convoy_invulnerable` 切换为真实 `unit.special["iron_left"] = 15.0` + `SovietSpecials.sync_tint(unit)`，并在前排铁幕编队质心播放原版 `IRONBLST` 降临动画。
- [fx_pool.gd](../../scripts/chronicles_tps/fx_pool.gd)、[enemy_actor.gd](../../scripts/chronicles_tps/enemy_actor.gd)、[stage.gd](../../scripts/chronicles_tps/stage.gd)：新增 3D `spawn_iron_deflect_fx()`（`IRONFX` 3D 序列帧公告牌 + 双层扩散环 + 点光源 + 弹反火星 + `150 ms` 节流 `IronCurtainDeflect` 音效）与 `boss_shield_dome` 受击瞬时缩放/高亮震荡，全武器（枪弹/爆盾/手雷/友军炮弹/防御塔）命中护盾或无敌 Boss 及玩家护盾吸伤统一触发。
- 回归同步：[strategic_fx_regression.gd](../../tests/strategic_fx_regression.gd)、[superweapon_sidebar_regression.gd](../../tests/superweapon_sidebar_regression.gd)、[warzone_v4_grand_war_regression.gd](../../tests/warzone_v4_grand_war_regression.gd)。

## 验证方法与证据
- 引擎与隔离环境：Godot 4.7.2 无头控制台（`Godot_v4.7.2-stable_win64_console.exe --headless`），独立 `%TEMP%` 联接项目、无 BOM `override.cfg`（`use_custom_user_dir=true`）与独立 `APPDATA`，传 `--campaign-test-no-autosave`，未触碰玩家正式存档。
- 实测结果：
  - `res://tests/strategic_fx_regression.tscn`：**140 / 140 通过（0 失败，exit=0）**，含新增 150px 外围单位受铁幕覆盖、`IRONFX` 叠加发光与移动目标跟随断言。
  - `res://tests/superweapon_sidebar_regression.tscn`：**138 / 138 通过（0 失败，exit=0）**，覆盖 `165.0 px` 铁幕世界半径与瞄准光标校验。
  - `res://tests/chronicles_tps_regression.tscn`：**275 / 275 通过（0 失败，exit=0）**。
  - `res://tests/warzone_v4_grand_war_regression.tscn`：前 27 项战略与 RTS 实战核心断言全通，含新增「铁幕护盾在 RTS 开局为前排单位真实附加原版铁幕护盾（共 34 单位受保护）」与「战区铁幕单位受击无伤并触发真实 `IRONFX` 铁幕偏折特效」双 PASS（注：该旧 V4 测试末尾第 283–287 行的旧版 UI 按钮用例引用已废弃的 `show_armory_popup` 属既有 V9 UI 迁移差异，与本次修改无关）。
- 未验证范围：有头图形窗口下的铁幕赤红偏折波纹亮度、多单位集火视觉层次与 3D 护盾受击震荡实机观感待玩家开局目检确认。
