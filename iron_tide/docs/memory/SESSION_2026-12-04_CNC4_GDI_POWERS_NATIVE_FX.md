# C&C4 GDI 指挥官援助与轨道离子炮原版特效逆向直提与双路替换（2026-12-04）

## 1. 背景与原版 EA XML 对账
- 原实现中 15 项 GDI 指挥官支援技能与轨道离子炮超武大量复用通用 `spawn_repair_pulse` / `spawn_heal_pulse` / `spawn_orbital_drop_beam` / `spawn_death_explosion` 与手绘几何圆点/三角形，未使用《命令与征服 4：泰伯利亚黄昏》（C&C4）原版 3D 模型、瞄准贴地贴花（`TargetingDecal*`）、裂地贴花与专属 Buff 全息图腾。
- 对照 `../refs/ea-modding-support/Tiberian Twilight/Xml/` 下 `System/PlayerSpellBook.xml`、`GlobalData/{SpecialPowerTemplates,ObjectCreationLists,Weapon,AttributeModifier}_PlayerPowers.xml`、`GlobalData/FXListGDI.xml`、`GDI/PlayerPowers/**/*.xml`、`GDI/Props/GDIDropPodBaseSML.xml` 及 `FXParticleSystems/*.xml`，逐项确认全部 15 项 GDI 援助 + 轨道离子炮超武的真实 3D 模型、动画、粒子与贴花引用。

## 2. 新增正版 BIG 直提资产清单（`../tools/cnc4/extract_gdi_powers_fx.mjs`）
全部从正版 Steam `StaticStream.big` / `GlobalStream.big` 直提，63 张新增 PNG 均开启 `mipmaps/generate=true`：
- **2 套原版 3D 骨骼动画模型**：
  - `assets/cnc4/gdi/C4GDI_DROPPOD_SML/`：`GDI_DROPPOD_SML_SKN`（5 骨含 `FXEXHAUST01..03`、50 帧 `DROP` @ 30fps、`GDI_Crawler_DP/_NRM/_SPM` PBR 材质）——供精英工程师空投、EMP 地雷空投、轨道补给空投共用。
  - `assets/cnc4/gdi/C4GDI_ION_STRIKE/`：`FXIONCANNONEXPLOSION`（25 骨、17 个光束/光晕子网格、225 帧 `STRIKE` 含 `Visibility` 通道：`f0..163` 7 束副离子束依次点亮并合拢，`f169..223` `FXIONCANNONBEAM` 垂直主光柱爆发、`FXIonCannon` + `FXLenzFlare02`）。
- **4 套原版静态/单容器 3D 模型（`assets/cnc4/gdi/fx3d/`）**：
  - `scout_drone.json`（`GDIAIRCRAFTZ`, 862 三角形, `GDIAircraftZ/_NRM/_SPM`）
  - `gdi_mine.json`（`GDIMINE`, 30 三角形, `GDIMine/_NRM/_SPM`）
  - `levelup_rays.json`（`FXLEVELUPRAYS`, 100 三角形, `FXLightStreaks`）
  - `healing_sphere.json`（`FXHEALINGSPHERE`, 544 三角形, `FXHealingSphere + FXFractalGrad`）
- **16 张原版 `512×512` 贴地贴花（`assets/cnc4/gdi/fx/decals/`）**：
  - 15 项 GDI 援助与离子炮专属 `TargetingDecalReconDrone` / `FieldRepairs` / `StatusReboot` / `Overkill` / `TechSupport` / `EMPMineDrop` / `PointDefenceShields` / `SupplyDrop` / `MirrorCoat` / `BattleHardening` / `DisplacementField` / `SonicArtillery` / `FireHawkAirstrike` / `SeismicDisturbance` / `IonCannonStrike`；
  - 地震冲击波原版大地裂缝 `FXTiberium_Blast_Cracks`。
- **33 张原版 GDI 援助粒子/图腾/闪电/核爆贴图（`assets/cnc4/gdi/fx/`）**：
  - Buff 全息图腾与光环：`FXGDI_SP_StatusReboot`、`FXGDI_AcceleratedConstruction`、`FXShieldStructure`、`FXGDI_SP_Overkill`、`FXGDI_SP_BattleHardening`、`FXGDI_SP_DisplacementField`、`FXMGDefense`；
  - 维修/预警：`FXHealingFlare`、`FXHealingSpotlight`、`FXRing04`；
  - 声波炮/EMP/离子炮：`FXLightning01Centered_5x5`（`2048×2048`）、`FXLightning01_5x5`、`FXLightning01_BW`、`FXIonCannon`、`FXIonCannonBlast_6x6`（`1024×1024`）、`FXIonCannonFire`、`FXIonLightning_5x5`、`FXIonPulse`；
  - 地震/空降舱/火鹰空袭：`FX_Blades_White`、`FXRocks`、`FXSmokeBallA`、`FXSmoke01`、`FXBloomAdd`、`FXLenzFlare02`、`FXSparks`、`FX_Debris01`、`FXFireball4x4_02`、`FXAlienBlood`、`FXCloud4xNRM`、`FXEmbers`、`FXBloom`、`FXtracers02`、`FXDebris02`。

## 3. 实际修改入口与双路渲染
- 新建 [cnc4_power_fx_3d.gd](../../scripts/units/cnc4_power_fx_3d.gd)（`Cnc4PowerFx3D`）：实现 6 类原版 3D/贴地演出节点（`SmallDropPodNode`、`IonCannonStrike3DNode`、`ScoutDrone3DNode`、`FirehawkStrike3DNode` 复用原版 `C4GDI_FIREHAWK` `GUAircraftM_SKN`、`MineScatter3DNode`、`GroundDecalNode`）与 3D 舞台 4×4 地形网格贴地贴花投影 `draw_3d_ground_decal()`、共享离屏 3D `SubViewport` 缓存 `shared_prop_texture()`（`gdi_mine`/`levelup_rays`/`healing_sphere`），发光子网格统一采用 `smoothstep + discard` 物理去黑底着色器。
- 修改 [cnc4_gdi_fx.gd](../../scripts/units/cnc4_gdi_fx.gd)：新增并替换全部 15 项援助 + 轨道离子炮原版特效发射函数（`spawn_warning_flare`、`spawn_small_droppod`、`spawn_droppod_sml_impact`、`spawn_scout_drone_fx`、`spawn_repair_zone_fx`、`spawn_status_reboot_fx`、`spawn_enhance_construction_fx`、`spawn_overkill_fx`、`spawn_personal_shields_fx`、`spawn_mirror_coat_fx`、`spawn_mass_promotion_fx`、`spawn_resonance_fx`、`spawn_sonic_artillery_strike`、`spawn_seismic_disturbance_fx`、`spawn_firehawk_salvo_fx`、`spawn_firehawk_impact_fx`、`spawn_ion_cannon_lock_fx`），升级 `spawn_ion_cannon_strike`、`spawn_airstrike_flyby`、`spawn_emp_burst` 与 `tick_ability_aura_fx`。
- 修改 [cnc4_player_powers.gd](../../scripts/rules/cnc4_player_powers.gd)：将全部 15 项援助与轨道离子炮的 `cast()` 与 `tick()` 切至上述原版特效接口，保持数值、冷却、能量与存读档数据结构不变。
- 修改 [ra3_stage_feedback.gd](../../scripts/world/ra3_stage_feedback.gd)：在 `draw_fx()` 补齐全部 6 类 `Cnc4PowerFx3D` 节点在 RA3 3D 透视舞台的投影渲染。
- 修改 [support_target_overlay.gd](../../scripts/ui/support_target_overlay.gd)：2D 等距与 3D 舞台瞄准 GDI 援助时同步贴地绘制对应原版 `TargetingDecal*` 贴花，地面活跃 EMP 地雷改绘原版 3D `GDIMine` PBR 纹理。
- 修改 [cnc4_gdi_full_roster_regression.gd](../../tests/cnc4_gdi_full_roster_regression.gd)：更新火鹰空袭 3D 断言并追加第 11 节 55 项原版援助贴图/贴花/3D 模型与实发链路断言。

## 4. 验证结果与未验证范围
- **Godot 4.7.2 无头隔离 `--import`（全开 Mipmap 后二次导入）**：`MIPMAP_PATCHED=63`，`REIMPORT_EXIT=0`，`ERR_COUNT=0`。
- **无头隔离回归测试**：
  - `res://tests/cnc4_gdi_full_roster_regression.tscn`：**926/926 通过**（`failed=0`, `EXIT=0`）；
  - `res://tests/support_target_ui_regression.tscn`：**162/162 通过**（`FAIL=0`, `EXIT=0`）；
  - `res://tests/cnc4_gdi_skirmish_regression.tscn`：**`CNC4_GDI_DONE errors=0`**（`EXIT=0`）；
  - `res://tests/map_render_split_regression.tscn`：**55/55 通过**（`failed=0`, `REAL_ERRS=0`, `EXIT=0`）。
- **未验证范围**：尚未进行有头 GPU 真机窗口实拍目检（2D 等距与 3D 透视舞台下 15 项援助 + 轨道离子炮的实时光束、小空降舱落点缩放、火鹰编队俯冲高度、大地裂缝与各瞄准贴花的实机视觉观感待有头验收或玩家试玩确认）。
