# RA3 苏联机密协议原版全链路逆向递归复核与 3D/粒子/贴花/残骸替换记录（2026-12-04）

## 1. 背景与目标

用户指出苏联 15 项指挥官机密协议（Top Secret Protocols）的战场表现（含轨道垃圾投放、磁力卫星、磁力奇点、辐射空袭、毒素腐蚀、现金回扣等）均非原版资产，要求按 C&C4 原版特效逆向递归检查规范（参见 `SESSION_2026-12-04_CNC4_GDI_POWERS_NATIVE_FX.md` 与 `SESSION_2026-12-04_NATIVE_RECURSIVE.md`），对照《红色警戒 3：起义时刻》（RA3 Uprising 1.1）零售版 BIG/Manifest 与官方 XML（`refs/ea-modding-support/Uprising/Xml`）逐级追踪全链路调用，并将所有 2D/3D 手绘几何占位全面替换为原版 3D 模型、骨骼动画、`_COL` 物理残骸、原版粒子系统、原版贴地加性贴花与原版音频。

## 2. EA 官方 XML 逆向递归依赖树（Uprising 1.1 实查）

直接从 `Uprising/Xml/GlobalData/PlayerSpellBook.xml`、`SpecialPowerTemplates.xml`、`Soviet/Props/`、`Soviet/Units/`、`GlobalData/FXList.xml`、`Soviet/FXListSoviet.xml` 与 `GlobalData/RadiusDecalTemplates.xml` 递归追踪 `SpecialPowerTemplate → PlayerSpellBook → OCL → GameObject → W3D Model/Animation/_COL → FXList → FXParticleSystemTemplate → RadiusCursor/Decal → AudioEvent`：

| 协议路线 | 零售 ID / 关键对象 | 原版 3D 模型 / 动画 / 残骸 | 原版粒子 / FXList / 贴花 | 原版补充音频 |
| :--- | :--- | :--- | :--- | :--- |
| **现金回扣**<br>Production Kickbacks | `SpecialPower_ProductionKickbacks`<br>`FXProductionKickbacks` | `FXPRODUCTIONKICKBACK`（60 帧循环 3D 全息模型） | 瞄准/爆发贴花 `Target_Soviet_CashBounty` | 保留既有 + 补全事件绑定 |
| **毒素腐蚀**<br>Toxic Corrosion | `SpecialPower_IrradiateTarget`<br>`SovietToxicCorrosionSatellite`<br>`Weapon_IrradiatedTargetDieOneShot`（5000 辐射伤） | `SUTOXICCORROSIONSATELLITE`（22 帧打击光束模型） | 瞄准贴花 `Target_Soviet_Irradiate`、毒液贴花 `FXToxicDecal`、`FX_SovietToxic_FX`（持续毒云）、`FX_SovietToxic_XP`（死亡 5000 爆发） | `SOV_ToxicCorrosion_Cast` / `SOV_ToxicCorrosion_DieExplosion` / `SOV_ToxicCorrosion_Loop` |
| **辐射空袭 I–III**<br>Desolator Airstrike | `SpecialPower_DesolatorAirstrikeLvl1..3`<br>`OCL_DesolatorAirstrike*`<br>`SovietSupportBomber` / `SovietDesolatorBomb` | 复用仓内已提 `SUSUPPORTBOMBER`（巴杰轰炸机）+ `SUSUPPORTBOMBERBOMB`（`ParabolicCurve` 投弹） | 瞄准贴花 `Target_Soviet_DesolatorAirstrike3`、地面积液 `EXToxicDecal` / `FXToxicDecal`、`FX_DesolatorBombExplode` / `FX_DesolatorBombTrail` | `SOV_DesolatorAirstrike_Bomber` / `BombDrop` / `BombImpact` / `AmbientLoop` |
| **轨道垃圾投放 I–III**<br>Orbital Dump | `SpecialPower_OrbitalRefuseLvl1..3`<br>`OCL_OrbitalRefuse*`<br>`OrbitalRefuseMeteor` / `OrbitalRefuseSatelliteLvl1..3` / `orbit_store` 载具 | 信号弹 `GPFLAREGEO`；Lv1 3×`SUSATELITEA`、Lv2 2×`SUSATELITEB`、Lv3 1×`SUSATELITEC` + 被磁力卫星吸入轨道库的真实载具 3D 模型；落地解体 3 套原版 `_COL` 刚体残骸（`SUSATELITEA` 9 块 / `SUSATELITEB` 14 块 / `SUSATELITEC` 17 块 + 焦黑贴图 `SUSatelite_D`） | 瞄准贴花 `Target_Soviet_OrbitalDump3`、预警前奏 4/8/12 枚流星火球、下坠拖尾 `FXMissileStreak`、`FX_OrbitalDebrisLvl1` / `FX_OrbitalDebrisLvl3`、冲击波 `FXRing01` | `SOV_OrbitalDump_Flare` / `MeteorFall` / `SatImpactLand` / `SatImpactWater` / `StationImpact` |
| **磁力卫星 I–III**<br>Magnetic Satellite | `SpecialPower_MagneticSatelliteLvl1..3`<br>`MagneticSatelliteBeam` / `Cursor` / `Distort` | `FXMAGNETICSATELLITECURSOR`（51 帧循环地面光环）+ `FXMAGNETICSATELLITE`（上升磁力光柱网格）+ `FXMAGNETICSATELLITEDISTORT`（扭曲环） | 瞄准贴花 `Target_Soviet_MagneticSatellite3`、`FX_MagneticSatellite*` 持续粒子 | `SOV_MagneticSatellite_Cast` / `BeamLoop` / `LiftUnit` |
| **磁力奇点**<br>Magnetic Singularity | `SpecialPower_MagneticSingularity`<br>`FXTeslaSingularity` + `SqueezeFlingUpdate` | `FXTESLASINGULARITYCORE`（核心滚动雷电球）+ `FXTESLASINGULARITY_SKN`（7 根骨骼 `FX_BONE01..06` + `_A`/`_B`/`_C` 400 帧骨骼动画；网格 `CYLINDER01` 仅作地下隐藏底座，原版实际沿骨骼链绘制 `FXLightningMJ01` 闪电臂抓取目标） | 瞄准贴花 `Target_Soviet_MagneticSingularity`、`FXLightningMJ01` 闪电链、`FX_MagneticSingularity*` 粒子 | `SOV_MagneticSingularity_Cast` / `Loop` / `Explode` |
| **恐怖机器人奇袭 / 工业厂房 / 碾压者 / 大规模生产** | 被动协议与触发协议 | 复用既有单位与建筑模型 | 奇袭触发粒子与原版音频 | `SOV_TerrorDroneSurprise_Pop` |

### 关键底层渲染发现
- 除 `Target_Soviet_CashBounty.png` 外，其余 5 张 `Target_Soviet_*` 瞄准贴花以及 `EXToxicDecal.png`、`FXToxicDecal.png`、`FXIronCurtain.png`、`FXLightningMecha.png`、`FXCloudCR01.png`、`FXIonCannonFire.png` 等均为**黑底不透明贴图（`alpha=[255,255]`）**。
- 因此 2D 与 3D 贴地贴花统一走 `CanvasItemMaterial(BLEND_MODE_ADD)` 加性层，3D 发光网格（光束、奇点核心、磁力光环、扭曲环）统一走 `blend_add + smoothstep/discard` 物理去黑底着色器，彻底杜绝地面黑方块。

## 3. 提取工具与正式资产落盘

- 新增可复现提取工具：[tools/ra3_mirage/import_soviet_protocol_fx.py](../../../tools/ra3_mirage/import_soviet_protocol_fx.py)
- 源包：`C:\Program Files (x86)\Steam\steamapps\common\Command and Conquer Red Alert 3 Uprising`（`StaticStream.big` / `GlobalStream.big` / `EnglishAudio.big`）
- 中间缓存归档：`../refs/ra3-soviet-protocol-fx/`（未污染仓库源码目录）
- 正式产物（`iron_tide/assets/ra3/soviet/protocol_fx/` 与 `iron_tide/data/ra3_protocol_fx_audio.json`）：
  - 11 套新增原版 3D 模型 + 骨骼动画（外加复用仓内已有 `SUSUPPORTBOMBER` 与 `SUSUPPORTBOMBERBOMB`，共 13 套 3D 模型）；
  - 3 套原版卫星 `_COL` 3D 刚体残骸（`collapse/SUSATELITEA` 9 块、`SUSATELITEB` 14 块、`SUSATELITEC` 17 块 + `burnt.png`）；
  - 8 张原版贴地贴花（`decals/Target_Soviet_*.png` × 6 + `EXToxicDecal.png` + `FXToxicDecal.png`）；
  - `source.json`：8 个原版 `FXList`、76 个 `FXParticleSystemTemplate`、20 张粒子贴图 PNG；
  - 全部 63 张新增 PNG 已生成 `.import` 并批量开启 `mipmaps/generate=true`；
  - 16 组 79 条原版补充音频写入 [iron_tide/data/ra3_protocol_fx_audio.json](../../data/ra3_protocol_fx_audio.json)（完整保留既有 `data/ra3_t1_protocol_audio.json` 6 组 17 条不破坏既有回归）。

## 4. 代码修改入口与双路渲染分离

1. **统一原生资产与共享运动学核心**：新建 [ra3_protocol_native_fx.gd](../../scripts/units/ra3_protocol_native_fx.gd)（`class_name Ra3ProtocolNativeFx`）
   - 管理 13 套 3D 模型与骨骼动画加载（含 `FXTESLASINGULARITY_SKN` 6 骨实时采样）、3D 物理去黑底发光/核心滚动雷电/扭曲着色器、支持轨道库真实载具 3D 模型加载；
   - 提供共享运动学 `bomber_pose()`、`bomb_pose()`、`orbital_body_pose()`、原版 `FXList` 粒子触发与 `FXLightningMJ01` 闪电链绘制；
   - 提供 2D/3D 两套独立的加性去黑底贴地贴花函数（`draw_2d_ground_decal` / `draw_3d_ground_decal`）及 RA3 3D 舞台模型直挂入口 `sync_stage_3d()`。
2. **卫星 `_COL` 刚体碎块残骸**：[ra3_wreck.gd](../../scripts/units/ra3_wreck.gd) 新增 `spawn_custom_collapse()`，复用 `ra3_wrecks` 双路投影驱动 `SUSATELITEA/B/C_COL` 落地解体飞散。
3. **协议逻辑补齐**：[ra3_soviet_protocols.gd](../../scripts/rules/ra3_soviet_protocols.gd)
   - 事件统一分配递增 `uid` 供 3D 节点精准复用；
   - 轨道垃圾投放按 `OCL_OrbitalRefuse*` 还原 Lv1/Lv2/Lv3 卫星数量 + 4/8/12 枚前奏流星 + 消费 `orbit_store` 真实载具下坠队列 `falling_bodies` + 途中对空碾压 + 落地原版 `FX_OrbitalDebrisLvl1/3`、3D 卫星/载具残骸与水陆原版音效；
   - 毒素腐蚀补齐 `SUToxicCORROSIONSATELLITE` 打击光束 + 持续毒云粒子 + 死亡瞬间 `Weapon_IrradiatedTargetDieOneShot`（5000 辐射伤）+ `SovietToxic_XP`；
   - 辐射空袭、磁力卫星、磁力奇点（记录 `arm_targets` 供闪电臂动态抓取）、恐怖机器人奇袭全面接入原版周期粒子与 16 组原版音频。
4. **RA2 2D 等距路径**：[ra3_protocol_fx.gd](../../scripts/units/ra3_protocol_fx.gd)
   - 移除全部手绘几何占位（灰色三角形轰炸机、橙线圆点陨石、蓝线磁力光柱、紫球折线、手画 `$`、绿圆点毒泡等），改为按需 `SubViewport(MSAA_4X, transparent_bg=true)` 渲染同源原版 3D 模型 + 加性贴地贴花 + 骨骼闪电链 + 原版尾迹贴图。
5. **RA3 3D 舞台路径**：
   - [ra3_stage_projectiles.gd](../../scripts/world/ra3_stage_projectiles.gd)：在 `sync(stage)` 中接入 `Ra3ProtocolNativeFx.sync_stage_3d(stage, _nodes, alive)`，将信号弹、轰炸机/炸弹、下坠卫星/空间站/被吸载具、毒素光束、现金回扣全息、磁力光柱/光环/扭曲环与奇点核心直接挂载到 `stage._root_3d` 真 3D 场景；
   - [ra3_stage_ra3_fx.gd](../../scripts/world/ra3_stage_ra3_fx.gd)：移除 `draw_protocols()` 中全部 3D 手绘占位几何（完整保留 `reactor_nuke_blast`、真空内爆弹与鱼雷尾迹），改为贴地加性贴花、骨骼闪电链与 `FXMissileStreak` 航迹。
6. **双路瞄准贴花与音频注册**：
   - [support_target_overlay.gd](../../scripts/ui/support_target_overlay.gd) 与 [battle.gd](../../scripts/world/battle.gd)：双地图瞄准苏联协议时贴地加性绘制原版 `Target_Soviet_*` 呼吸贴花；
   - [game_data.gd](../../scripts/autoload/game_data.gd)：加载 `data/ra3_protocol_fx_audio.json`。
7. **回归用例扩展**：
   - [ra3_protocol_2d_3d_regression.gd](../../tests/ra3_protocol_2d_3d_regression.gd)：新增 `_check_native_assets()`（校验全部 8 FXLists / 76 粒子 / 20 贴图 / 8 贴花 / 13 模型 / 3 骨骼动画 / 3 `_COL` 残骸 / 16 组 79 条补充音频）、轨道 `falling_bodies` 队列（12 流星 + `SUSATELITEC` + `orbit_store` 载具）与毒素腐蚀死亡 5000 辐射爆发断言；
   - [map_render_split_regression.gd](../../tests/map_render_split_regression.gd)：更新 `RingProbe` 与 `_check_protocol_projection` 以核对新版原版 `Target_Soviet_CashBounty.png` 贴花直绘路径。

## 5. 无头隔离验证结果

均在独立临时 `APPDATA` + Godot 4.7.2 无头模式下执行，全部 0 脚本错、0 失败：

- `Godot --headless --import`：`EXIT=0`，`IMPORT_ERRS=0`（63 张新增 PNG 全部生成 `.import` 并开启 `mipmaps/generate=true`）
- `res://tests/ra3_protocol_2d_3d_regression.tscn`：**133/133**（`EXIT=0, ERRS=0`）
- `res://tests/ra3_soviet_protocols.tscn`：**160/160**（`EXIT=0`）
- `res://tests/map_render_split_regression.tscn`：**206/206**（`EXIT=0, ERRS=0`）
- `res://tests/support_target_ui_regression.tscn`：**162/162**（`EXIT=0`）
- `res://tests/ra3_stage_2d_fx_regression.tscn`：**11/11**（`EXIT=0`）
- `res://tests/ra3_reactor_blast_regression.tscn`：**37/37**（`EXIT=0, ERRS=0`，确认 `ra3_stage_ra3_fx.gd` 核爆路径零回归）

## 6. 未验证与近似范围

- 尚未执行有头 GPU 实机窗口渲染与截屏目检（遵循无头优先规范，需先征求用户同意后再在隔离桌面跑真实 GPU 画面目检，重点核对 2D `SubViewport` 与 3D 舞台上黑底加性着色器去底边缘、轨道空间站/被吸载具俯冲朝向与 `_COL` 碎块落地观感、奇点 6 臂骨骼闪电动态以及 16 组新音频实机混音听感）。
- 轨道垃圾投放中 `OrbitalRefuseMeteor` 预警小流星采用原版 `FXMissileStreak` 拖尾 + 原版 `FX_OrbitalDebrisLvl1` 落地爆炸粒子表现，未单独为纯火球颗粒另建独立 3D 球体网格；奇点 `FXTESLASINGULARITY_SKN` 的 6 根骨骼沿 `FX_BONE01..06` 动态采样后以原版 `FXLightningMJ01` 闪电带渲染。
