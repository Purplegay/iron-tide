# C&C4 GDI 全量特效审计与上/里层断链补齐记录（2026-12-03）

## 1. 背景与 EA 官方 XML 核对基线
- 针对《命令与征服4：泰伯利亚黄昏》（C&C4）GDI 全部 38 单位 + 13 建筑 + 15 项指挥官支援技能 + 轨道离子炮超武，对照 `../refs/ea-modding-support/Tiberian Twilight/Xml/`（210 个 `GameObject`、253 个 `WeaponTemplate`、49 个 `LaserDraw`、1113 个 `FXList`）逐函数核对每个上层调用与里层特效实现，彻底排查并补齐所有漏接、断链、3D 舞台平躺/未锚定及 2D 回退缺口。

## 2. 新直提 EA 原版 FX 贴图（全开 Mipmap）
通过 `../tools/cnc4/extract_gdi_fx_assets.mjs` 从本机正版 Steam `StaticStream.big` / `GlobalStream.big` 直提以下 6 张原版贴图至 `iron_tide/assets/cnc4/gdi/fx/`，全部开启 `mipmaps/generate=true`：
- `FXObeliskLaserHeroic.png`（聚焦光束塔强克制强化光束）
- `FXGravityLaser.png`（雷头战机重力激光）
- `FXSightLaser.png`（圣骑士点防御反导激光）
- `FXAlienAABeam02.png`（传导者静滞场光束）
- `FXGDIShellTrail.png`（传导者静滞光束副层纹理）
- `FXGradientCookie.png`（猎鹰多管火箭炮标定激光副层纹理）

## 3. 逐类补齐明细（上层调用 ↔ 里层实现）

| 类别 | 问题 / 漏接点（EA XML 依据） | 实际修复与补齐入口 |
| :--- | :--- | :--- |
| **武器单轨与别名映射** | `C4GDI_RAIDER` 误配置激光 + 抛射体双轨导致开火双发且不走激光 MISS；`GDIVehicleLSweepWeapon`（乳齿象扫射）与 `GDIStructureFRocketBarrage`（猎鹰弹幕）漏出 `attack_profile()` 别名映射；`cast_falcon_barrage()` 原先传固定建筑中心且 `cnc4_fx` 错配，无头调用 `_weapon_muzzle()` 在无 `attack_target` 时空指针 | `data/cnc4_gdi.json` 修正 `C4GDI_RAIDER` 为纯瞬发激光（`projectile_speed: 0`, `cnc4_fx: "striker_laser"`）并重编译 `cnc4_attack_profiles.gd`（保持 45 项）；`unit.gd` 激光 MISS 改为数据驱动；`cnc4_gdi_fx.gd` 补别名并新增 `fire_building_at()`；`cnc4_defense_systems.gd` 改用 `muzzle_world_at(i)` 8 管错开发射；`building.gd` 加固 `_weapon_muzzle()` 空目标回退 |
| **EA 专属武器/技能光束与爆发** | 雷头重力激光缺 `FXGravityLaser`；打击者/聚焦塔强克制缺 `FXObeliskLaser` / `FXObeliskLaserHeroic`；聚焦塔缺双管光束（`muzzle_world_at(1)`）及 EMP 模式命中爆发；区域上尉轨道支援缺 5 束天降迷你离子炮；猎鹰缺标定激光；传导者静滞场/电解、猛犸嘲讽、圣骑士反导、大天使增减益光束未 3D 骨骼/高度锚定 | `cnc4_gdi_fx.gd` 扩展 `spawn_laser()` 支持 `tex1/tex2`、3D 骨骼/目标锚定、`sky_lift` 与 `target_lift_override`；新增 `spawn_mini_ion_strike`、`spawn_emp_burst`、`spawn_gravity_burst`、`spawn_welding_sparks`、`spawn_seismic_deploy_fx`、`spawn_groundpound_fx`、`spawn_burrow_dust_fx`；`building.gd` / `cnc4_gdi_abilities.gd` / `cnc4_native_commands.gd` 全量接线 |
| **离子炮与指挥官支援技能** | 离子炮 3D 舞台垂直光柱平躺地面且缺聚焦收敛期 8 束斜向光束；空投类技能缺轨道降落光柱；火鹰空袭缺高速俯冲掠影；EMP 雷与斯巴达炮塔残骸缺爆发/炮口焰；移除 0 调用死代码 `draw_overlay()` | `cnc4_gdi_fx.gd` 新增 `tick_ion_cannon_converge`、`spawn_ion_cannon_strike`（`sky_lift > 0` 垂直天降光柱）、`spawn_orbital_drop_beam`、`spawn_airstrike_flyby`；`cnc4_player_powers.gd` 全量替换并清理死代码 |
| **3D/2D 抛射物与空袭演出** | 突击队员炸药包（投掷+定时闪烁）、狼式/深水炸弹、主宰粘性雷、火鹰空袭掠影此前无可见抛射体/编队节点；`condor_bomb`/`artillery_shell` 在 2D 回退层漏绘 | `cnc4_gdi_fx.gd` 新增 `Cnc4ArcOrdnanceNode` 与 `spawn_arc_ordnance()`，补齐 `draw_projectile()` 2D 回退；`ra3_stage_feedback.gd` 接入 3D 舞台透视投影绘制 |
| **3D 单位与建筑常驻/状态/环境 FX** | 扩展单位漏接 3D 护盾罩（单兵护盾/停滞/镜面/重甲模式）、6 蓄力能量球（含泰坦双联 `FXWEAPON02`）、5 空军航迹云、16 地面载具轮尘、2 机甲脚步尘、11 空军/悬浮喷口焰与下洗尘；炮口 3D 灯光未按蓝/橙武器分色；受损烟火未取受损骨骼；建筑缺防御爬行者钻地碎石、支援爬行者喷口下洗、离子炮本体充能粒子与停滞/强化 3D 护盾罩 | `native_unit_model.gd`、`cnc4_unit_model.gd`、`cnc4_building_model.gd`、`cnc4_building_rules.gd` 全部补齐；`cnc4_gdi_fx.gd:tick_ability_aura_fx()` 同步补齐全部 7 种状态光环 |
| **死亡爆炸与 3D 物理残骸全覆盖** | `Cnc4UnitDeathNode` 与 `Cnc4Wreck3D.profile_for()` 此前仅覆盖早期少量单位，38 单位 + 12 建筑的大/中/小残骸与爆炸分档不完整 | `native_fx.gd`（`Cnc4UnitDeathNode.setup` & `_process`）与 `cnc4_wreck_3d.gd` 全量补齐 38 单位与 12 建筑分档 |

## 4. 修改文件清单
- `../tools/cnc4/extract_gdi_fx_assets.mjs`
- `iron_tide/assets/cnc4/gdi/fx/{FXObeliskLaserHeroic,FXGravityLaser,FXSightLaser,FXAlienAABeam02,FXGDIShellTrail,FXGradientCookie}.png` 及对应 `.png.import`（`mipmaps/generate=true`）
- `iron_tide/data/cnc4_gdi.json`
- `iron_tide/scripts/units/cnc4_attack_profiles.gd`
- `iron_tide/scripts/units/cnc4_gdi_fx.gd`
- `iron_tide/scripts/units/cnc4_wreck_3d.gd`
- `iron_tide/scripts/units/cnc4_gdi_abilities.gd`
- `iron_tide/scripts/units/cnc4_unit_model.gd`
- `iron_tide/scripts/units/unit.gd`
- `iron_tide/scripts/render/native_unit_model.gd`
- `iron_tide/scripts/render/native_fx.gd`
- `iron_tide/scripts/render/cnc4_building_rules.gd`
- `iron_tide/scripts/buildings/cnc4_building_model.gd`
- `iron_tide/scripts/buildings/building.gd`
- `iron_tide/scripts/rules/cnc4_defense_systems.gd`
- `iron_tide/scripts/rules/cnc4_player_powers.gd`
- `iron_tide/scripts/rules/cnc4_native_commands.gd`
- `iron_tide/scripts/world/ra3_stage_feedback.gd`
- `iron_tide/tests/cnc4_gdi_full_roster_regression.gd`

## 5. 验证结果与未验证范围
- **Godot 4.7.2 无头隔离 `--import`**：`IMPORT_EXIT=0`，`ERR_COUNT=0`，确认 6 张新直提 FX PNG 全部启用 `mipmaps/generate=true`。
- **跨作经济目录校验**：`node ../tools/check-cross-economy.mjs` 通过（`mapped=225, excluded=6, errors=[]`）。
- **无头隔离回归（隔离 `APPDATA` / 自定义用户目录）**：
  - `res://tests/cnc4_gdi_full_roster_regression.tscn`（新增第 10 节 C&C4 全量 FX 专项与实火链路断言）：**867/867 通过（`EXIT=0`, `0 ERROR/SCRIPT ERROR`）**；
  - `res://tests/cnc4_gdi_skirmish_regression.tscn`：**`CNC4_GDI_DONE errors=0`（`EXIT=0`, `0 ERROR`）**；
  - `res://tests/cnc4_repair_regression.tscn`：**96/96 通过（`EXIT=0`, `0 ERROR`）**；
  - `res://tests/cross_economy_regression.tscn`（隔离项目壳与用户目录）：**1,052/1,052 通过（`EXIT=0`, `0 ERROR`）**。

## 6. 二次深度复查追加修复项
- **圣骑士主武器 `attack_profile` 别名漏接**：`C4GDI_PALADIN.weapon.name` 为 `GDIAircraftPAntiRocketLaser1`，在 `cnc4_gdi_fx.gd:attack_profile()` 补齐映射至 `GDIAircraftPMainLaser`。
- **3D 舞台近景镜头垂直天降光柱防裁剪**：修复 `ra3_stage_feedback.gd:_draw_cnc4_laser()` 当 `p0_3d`（高空 `sky_lift=34..48`）越过近景相机近平面时直接 `return` 导致离子炮/空投光柱整根消失的问题，改为沿线段精确裁切至相机前方近平面。
- **喷口与航迹云骨骼名补齐**：`cnc4_unit_model.gd:_cnc4_exhaust_world_points()` 补充 `FX_EXHAUST01..04`（匹配 `C4GDI_HURRICANE` 的 `fx_exhaust03/04`）；`native_unit_model.gd:_update_contrails()` 补充 `GM_RWING/GM_LWING`（火鹰）、`FX_EXHAUST03/04`（飓风）与 `FXENGINE01/02`（锤头）。
- **既有 FX 贴图 Mipmap 全量封口**：补开 `FXCloudCR01.png.import` 与 `FXGDIHealingBeam.png.import` 的 `mipmaps/generate=true`（`assets/cnc4/gdi/fx/` 与 `fx3d/` 剩余未开 Mipmap 数量归零）并重跑 `--headless --import` 零报错验收。
- **未验证范围**：有头真机 GPU 3D 透视战场（`cnc4_3d_stage_fx_regression` / `cnc4_attack_audit` 在无头下跳过 3D 舞台）下 38 单位 + 13 建筑 + 离子炮与 15 项支援技能的实际渲染画面、粒子缩放与多角度观感尚未在 GPU 窗口实拍目检，待后续用户确认是否需要有头 GPU 验收或实机试玩确认。
