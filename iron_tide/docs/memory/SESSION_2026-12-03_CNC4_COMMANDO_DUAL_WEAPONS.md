# 会话记录：C&C4 GDI 突击队员双武器分离与炮口焰校准（2026-12-03）

## 1. 问题现象与 EA 源码依据
- **玩家反馈截图现象**：将区域装甲兵（`C4GDI_TROOPER`）与 GDI 突击队员（`C4GDI_COMMANDO`）混编强攻地面时，突击队员同样只发射蓝色加农弹，且 4 管导弹发射器与加农步枪轮流喷出巨大的坦克级蓝白加农炮口焰。
- **EA 官方 XML 事实源核对**：
  - `GDIInfantryR.xml`（区域装甲兵）：单武器 `GDIInfantryRCannon`，无导弹，仅在 `FXWeapon` 发射 `FXGDICannon`。
  - `GDICommandoA.xml` + `GDICommandoAProps.xml`（GDI 突击队员）：左右手双武器独立分工：
    - `WeaponSlotID="2"` `FXWeapon01`（经 `skin.json` 顶点包围盒确认对应 `bone 1` 4 管导弹发射器）：主武器 `GDICommandoALauncher`（`BaseRocketWeapon`，对地 + 对空，伤害 36，发射 3D `GDIRocketMedium` 导弹 + `FX_GDI_Commando_RocketWeaponFire` 橙黄火箭焰）；
    - `WeaponSlotID="1"` `FXWeapon02`（对应 `bone 28` 长管加农步枪）：联动武器 `GDICommandoCannonWeapon`（`BaseCannonWeapon`，仅对地，伤害 36，通过 `FireOnObjectsNugget` `StatusBitFlagsExclude="AIRBORNE_TARGET"` 在对地攻击时同步触发，仅此加农炮与区域装甲兵共用 `FXGDICannon` 弹体）；
    - `GDICommando_GunMuzzleFlash.xml`：`StartSize=20`，仅为坦克中型炮 `GDICannon_Med_GunMuzzleFlash`（`StartSize=40`）的一半；
    - 攻击动画：对地齐射 `GUS_CommandoA_ATKG`，对空导弹 `GUS_CommandoA_ATKD`；两把武器均带 `<AccuracyParameters xai:joinAction="remove"/>`。

## 2. 实际修改入口
- `iron_tide/data/cnc4_gdi.json`：
  - 将 `C4GDI_COMMANDO.weapon` 改为 `GDICommandoALauncher`（`damage: 58`, `cnc4_fx: "commando_rocket"`, `ra2_aa: true`, `ra2_ag: true`, `report: "CNC4_C4GDI_COMMANDO_rocket_fire"`, `impact_sound: "CNC4_C4GDI_ORCA_impact"`）；
  - 新增 `cnc4_paired_weapon` 为 `GDICommandoCannonWeapon`（`damage: 58`, `cnc4_fx: "commando_cannon"`, `ra2_aa: false`, `ra2_ag: true`, `muzzle_bone: "FXWEAPON02"`, `report: "CNC4_C4GDI_COMMANDO_fire"`），保持对地齐射合伤 `116` 与旧版 `115` 对齐；
  - 在 `sounds` 中注册 `CNC4_C4GDI_COMMANDO_rocket_fire` 独立导弹发射音效。
- `iron_tide/scripts/units/ra3_expansion_model.gd`：
  - `_cnc4_muzzle_bone_name()` 将 `C4GDI_COMMANDO` 从交替轮射分支拆出，主武器固定返回 `FXWEAPON01`；
  - 将 `ATKG` 加入 C&C4 攻击动画集合，突击队员对空播 `ATKD`、对地/强攻播 `ATKG`。
- `iron_tide/scripts/units/unit.gd`：
  - `_fire_shot()` 在生成主 `Projectile` 后，若 `weapon.has("cnc4_paired_weapon")` 且目标域匹配（对空不触发仅对地副武器），从 `muzzle_bone` 同步生成第二枚 `Projectile` 并播放副武器炮口焰与开火音效。
- `iron_tide/scripts/units/cnc4_gdi_fx.gd`、`iron_tide/scripts/units/projectile.gd`、`iron_tide/scripts/units/cnc4_projectile_3d.gd`、`iron_tide/scripts/units/cnc4_gdi_abilities.gd`：
  - 全链路支持 `commando_rocket`（3D `GDIRocketMedium` 步兵缩放 `0.66` + 橙黄火箭焰 + `FXSmoke4x` 尾烟 + 轻型冰蓝尾迹）与 `commando_cannon`（3D `FXGDICANNON` 轻型缩放 `0.42` + 步兵比例 `0.62` 蓝色炮口焰）；
  - `roll_hit()` 对齐 EA 移除突击队员移动命中惩罚并保留目标闪避判定。
- `iron_tide/tests/cnc4_gdi_skirmish_regression.gd`、`iron_tide/tests/cnc4_gdi_visual_capture.gd`：
  - 新增 5 条突击队员双武器分离回归断言及 `IRON_CAPTURE_MODE=commando_dual` 对比截屏场景。

## 3. 测试方法与验证证据
- **零报错导入**：Godot 4.7.2 无头隔离 `APPDATA` 执行 `--headless --import`，`IMPORT_EXIT=0, IMPORT_ERRS=0`。
- **无头回归测试**：运行 `res://tests/cnc4_gdi_skirmish_regression.tscn`（隔离 `APPDATA`），`STDERR` 0 引擎报错；新增 5 条突击队员双武器断言全绿（对地同步产生 `["commando_rocket", "commando_cannon"]`、对空仅产生 `["commando_rocket"]`、双音效注册完整）。同脚本中 3 条支援/防御爬行者存量失败断言属于工作区既有未合入基线，与本次修改无关。
- **私有隔离桌面真机 GPU 目检**：通过未激活隔离桌面执行 `IRON_CAPTURE_MODE=commando_dual res://tests/cnc4_gdi_visual_capture.tscn`（输出 `../refs/cnc4-gdi/visual-check-commando-dual/commando_dual_weapons_closeup.png`），`RC=0, LOG_ERR_WARN=0`；目检确认左边区域装甲兵单射蓝色 3D 加农弹、右边突击队员 4 管导弹筒喷出步兵比例橙黄火箭焰并射出 3D 导弹、长枪管同步射出步兵比例蓝色 3D 加农弹，0 黑边/0 串管/0 糊身。

## 4. 近似与未验证范围
- 突击队员对地双武器伤害按铁潮 T2 平衡由原 115 拆分为导弹 `58` + 加农 `58`（保留 EA 1:1 比例，原版为 36 + 36）。
- `CNC4_C4GDI_COMMANDO_rocket_fire` 复用了仓库已提取的 GDI 轻型火箭发射真声（`cnc4_guminio_weapfire*`），未额外重新拆包 BIG 提取 `NBBrown_wea1fire*`。
- 有头实机连续混战观感与声卡实听待玩家试玩确认。
