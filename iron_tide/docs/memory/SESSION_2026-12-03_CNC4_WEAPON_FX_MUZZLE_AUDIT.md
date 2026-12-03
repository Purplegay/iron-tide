# C&C4 GDI 全员武器、特效与出炮口全量 EA 源码审计与修复（2026-12-03）

## 1. 起因与现象
- 玩家反馈截图：冲击波声波车（`C4GDI_SHOCKWAVE` / EA `GDIVehicleP`）开火时飞出带绿白星芒与细圈的 2D 光点弹丸，观感像一颗错配的小导弹；同时要求全量排查其余全部 C&C4 GDI 单位与建筑的武器类型、武器特效与出炮口位置是否正确。

## 2. EA 官方 XML 与全员 22 模型（17 单位 + 5 建筑）审计结果

基于 `../refs/ea-modding-support/Tiberian Twilight/Xml/GDI/` 与全部 22 份 `assets/cnc4/gdi/*/skin.json` + `animations.json` 的全局骨骼坐标/炮塔层级/后坐力方向全量对账，定位并修复以下问题：

| 对象 | 问题类型 | 根因（EA XML / 骨骼实证） | 实际修复 |
| :--- | :--- | :--- | :--- |
| `C4GDI_SHOCKWAVE`（冲击波声波车） | 弹体与声波特效错配 | `GDIVehiclePProps.xml` 原版弹体为 3D `W3DMesh:FXSONICPROJECTILE`（新月形电钴蓝声波）+ `FXFlamesBlue_6x6` 尾迹 + `FXSonicShockwave`/`FXRing01` 冲击环 + `FXLenzFlare01` 蓝光；旧实现未挂 3D 弹体，用带硬白圆环的 `FXLenzFlare03` + `FXGDICannon` 手绘 2D 纸片导致草地上呈现绿核圆圈小导弹 | 从正版 `StaticStream.big` 直提 `FXSONICPROJECTILE`（`fx3d/sonic_projectile.json` + `FXSonicProjectile.png`）与 `FXFlamesBlue_6x6`/`FXRing01`/`FXSonicShockwave`/`FXSonicShock`（全开 Mipmap）；在 `Cnc4Projectile3D` 新增 `"sonic"` 3D 弹体通道并在 `projectile.gd` / `cnc4_gdi_fx.gd` 全面接管开火、飞行尾迹、命中与 MISS 表现 |
| `C4GDI_MASTODON`（乳齿象四足机甲） | 主武器特效错配 | `GDIVehicleL.xml` 主炮 `GDIVehicleLCannonWeapon` 为 `GDISonicProjectile` + `FX_GDISonicBlast_Large_Fire_WithAudio`（双联巨型声波炮），旧 `data/cnc4_gdi.json` 错配为 `artillery_cannon`（磁轨炮+橙火） | `data/cnc4_gdi.json` 改为 `"cnc4_fx": "sonic_heavy"`，接入大型 3D `FXSONICPROJECTILE`（缩放 `0.56`）与重型声波冲击环及冰蓝 3D 炮口灯光 |
| `C4GDI_BULLDOG` / `C4GDI_WOLF`（斗牛犬 / 狼式） | 机枪曳光弹贴图错用 | `mg_gun` 此前借用竖向蓝色加农贴图 `FXGDICannon` 染黄，未启用已提取的原版横向曳光弹 `FXTracerGDI` / `FXTracerGDIAPAmmoHeroic` | `cnc4_gdi_fx.gd:draw_projectile()` 切换为横向 `FXTracerGDI` / `FXTracerGDIAPAmmoHeroic`（横向 UV `u:0→1` 对齐弹尾→弹尖） |
| `C4GDI_REFRACTOR`（折射棱镜坦克） | 炮口/命中光晕硬圈 | 开火与命中误用带硬白边圆环的 `FXLenzFlare03` | 统一替换为柔和的 `FXLenzFlare01` |
| `C4GDI_CRAWLER`（进攻爬行者基地） | 出炮口漏混基座骨 | `cnc4_building_model.gd:562` `bname.begins_with("T3_CANNON")` 把炮塔转轴基座骨 `T3_CANNONBULK` 也收入 `muzzle_bones`，导致每 3 炮有 1 炮从炮塔后方基座射出 | 严格收窄为 `bname.begins_with("T3_CANNON0")`（仅 `T3_CANNON01`/`T3_CANNON02`） |
| `C4GDI_CRAWLER_SUP`（支援爬行者基地） | 出炮口混入地底废弃骨 | `cnc4_building_model.gd:562` 收入 `FXTURRETBOTTOM01/02`（基地形态埋在地面 `Y=0.1`、朝 `-X` 且不随炮塔旋转），而 `GDICrawlerCStructure.xml` 基地仅用 `FXTurretTop` | 移除 `FXTURRETBOTTOM`，基地形态严格仅由顶炮塔 `FXTURRETTOP01/02` 发射 |
| `C4GDI_MISSILE`（导弹防御塔） | 尾焰骨与发射管错位 | `skin.json` 中 `FX_WEAPON01..08` 与 `FX_MUZZLE01..08` 顺序错乱，此前只排序了 `muzzle_bones` 未排序 `exhaust_bones`，导致 01 管发射时 02 管喷尾焰 | 对 `exhaust_bones` 按骨骼名升序排序与 `muzzle_bones` 1:1 严格配对 |
| `C4GDI_MCV_DEF`（防御移动爬行者） | 缺失炮口骨兜底归零 | `GUX_CrawlerA_SKN` 无 `FXCannon*` 骨，`_cnc4_muzzle_bone_name()` 返回 `""` 退化为 `Vector3.ZERO`（底盘地面中心） | 新增 `_cnc4_muzzle_local_pos()`，基于 `TURRET` 骨骼局部前向 `Vector3(14, 9, ±5)` 兜底双管位置 |
| 全员双管单位 & 建筑 | 3D 炮口点光源闪错管 | `unit.gd` 先取当前 `cnc4_barrel` 炮口，`fire_unit()` 立即翻转 `cnc4_barrel`，导致下帧 `fire_lights[0]` 亮在另一根未开火炮管上；建筑 `fire_light` 恒定写死 `muzzle_bones[0]` | `fire_unit()` 记录 `cnc4_last_barrel`，单位 3D 灯光读 `cnc4_last_barrel`；建筑记录 `_last_muzzle_bone` 供 `fire_light` 使用 |
| 未选中自动接敌单位（区域装甲兵/突击队员/冲击波等） | 首枪低枪 `BIDA` 姿态偏炮口 | `_cnc4_pick_clip()` 仅在 `actor.selected` 时切 `AIDA`，未遵循 EA `ATTACKING -> AIDA`，导致未选中单位首枪从 `BIDA` 低枪/斜挎位开火 | 改为 `combat_ready := sel or AlliedAbilities.alive(actor.attack_target)` 提前抬枪进入 `AIDA` 战斗待机 |
| 其余 14 个单位与建筑 | 经审计核验正确 | 区域装甲兵 `FXWEAPON`、猎手 `BARREL`、泰坦 `FXWEAPON01/02`、奥卡 `FXWEAPON01/02`、斗牛犬 `FXBONE01`、利爪 `ROCKETLAUNCH01/02`、打击者 `FXWEAPON01`、狼式 `FXMUZZLE01/02`、突击队员 `FXWEAPON01`(导弹)+`FXWEAPON02`(加农)、沙暴 `ROCKETLAUNCH01/02`、猛犸 `FXWEAPON01/02`、进攻 MCV `T3_CANNON01/02`+`FXAA01/02`、支援 MCV `FXTURRETTOP/BOTTOM`、守护者 `FX_WEAPON01`、防御爬行者基地 `FXCANNON01..04` 及全部 10 根后坐力骨骼局部 `-X` 方向均实测对齐 `(-1, 0, 0)` | 保持不变 |

## 3. 修改入口
- `../tools/cnc4/extract_gdi_3d_fx.mjs`
- `iron_tide/assets/cnc4/gdi/fx3d/sonic_projectile.json` & `FXSonicProjectile.png`（Mipmap 开启）
- `iron_tide/assets/cnc4/gdi/fx/FXFlamesBlue_6x6.png`、`FXRing01.png`、`FXSonicShockwave.png`、`FXSonicShock.png`（Mipmap 开启）
- `iron_tide/scripts/units/cnc4_projectile_3d.gd`
- `iron_tide/scripts/units/projectile.gd`
- `iron_tide/scripts/units/cnc4_gdi_fx.gd`
- `iron_tide/scripts/units/ra3_expansion_model.gd`
- `iron_tide/scripts/buildings/cnc4_building_model.gd`
- `iron_tide/data/cnc4_gdi.json`
- `iron_tide/tests/cnc4_gdi_skirmish_regression.gd`
- `iron_tide/tests/cnc4_gdi_visual_capture.gd`

## 4. 验证方法、证据与未验证范围
- **零报错导入**：Godot 4.7.2 无头隔离存档 `--import` **0 报错（`IMPORT_EXIT=0`）**，确认全部 5 张新贴图开启 `mipmaps/generate=true`。
- **无头回归**：运行 `res://tests/cnc4_gdi_skirmish_regression.tscn`（隔离 `APPDATA`），**716 项通过、0 引擎/脚本报错**，本次新增全部声波贴图与 3D `sonic_projectile` 网格断言均通过（脚本末尾 2 条与本轮无关的 `Cnc4Progression` 进攻爬行者 T2/T3 `MetaProgress` 血量存量断言未通过，未触碰 `cnc4_progression.gd`）。
- **私有隔离桌面真机 GPU 目检**：通过 `tools/windows_isolated_desktop.py` 运行 `IRON_CAPTURE_MODE=sonic_and_muzzles` 实拍 `sonic_and_muzzles_closeup.png`（`returncode=0`, `LOG_ERRS_OR_WARNS=0`），亲眼目检确认冲击波声波车与乳齿象发射的 3D `FXSONICPROJECTILE` 新月电钴蓝声波弹体与 `FXSonicShockwave` 爆炸冲击环清晰饱满、朝向与弹道 100% 共线、零黑边零绿圈假导弹。
- **未验证范围**：有头实战连续混战下全部 22 个单位/建筑多角度交火观感与声卡实听待玩家试玩确认。
