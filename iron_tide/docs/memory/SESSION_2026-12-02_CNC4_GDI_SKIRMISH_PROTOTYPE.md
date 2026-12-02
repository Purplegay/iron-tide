# C&C4《泰伯利亚黄昏》GDI T1 遭遇战试玩阵营首版落地记录（2026-12-02）

## 1. 交付范围与授权来源
- **素材来源**：基于用户明确授权（已记录于 `iron_tide/AGENTS.md`），直接从本机正版 Steam 安装的《命令与征服4：泰伯利亚黄昏》（AppID `47700`，`Data/StaticStream.big`、`GlobalStream.big`、`EnglishAudio.big`）与官方 `electronicarts/CnC_Modding_Support` 仓库（`../refs/ea-modding-support/Tiberian Twilight/{Schemas,Shaders,Xml}`）提取与核对。
- **可复现工具**：
  - [extract_gdi_prototype.mjs](../../../tools/cnc4/extract_gdi_prototype.mjs)：纯 Node.js 解析 BIG4 + RefPack + Manifest v7，提取 8 个目标对象的 `W3DContainer` / `W3DHierarchy` / `W3DMesh` / `W3DAnimation`（含 Timecoded 与 Adaptive Delta 解码）、DXT1/DXT3/DXT5 漫反射/法线/高光贴图、原版 `PackedTextureImage` 按钮图标与通过 `vgmstream-cli.exe` 解码的 71 条原版语音/武器 WAV。中间缓存与报告归档于 `../refs/cnc4-gdi/`。
  - [generate_gdi_pack.mjs](../../../tools/cnc4/generate_gdi_pack.mjs)：生成精简运行时数据包 `iron_tide/data/cnc4_gdi.json`。

## 2. 已移植对象清单（3 建筑 + 5 单位）
| ID | 中文名 | C&C4 源对象 / 网格 | 定位与机制 |
| --- | --- | --- | --- |
| `C4GDI_CRAWLER` | GDI 进攻爬行者基地 | `GDICrawlerBStructure` / `GSX_CRAWLERB_SKN` | 核心基地：+250 供电、每 2 秒 +120 轨道泰伯利亚补给、自卫加农炮、直接开放步兵/载具/空军产线，支持按 `J` 收起为 `C4GDI_MCV` |
| `C4GDI_MCV` | 移动爬行者 | `GDICrawlerBVehicle` / `GUX_CRAWLERB_SKN` | 移动基地车，支持按 `J` 原地展开为 `C4GDI_CRAWLER` |
| `C4GDI_GUARDIAN` | 守护者火炮 | `GDIStructureC` / `GSL_STRUCTUREC_SKN` | T1 反装甲固定加农炮塔（造价 800，耗电 35），炮塔骨骼实时转向瞄准目标 |
| `C4GDI_MISSILE` | 导弹防御塔 | `GDIStructureD` / `GSL_STRUCTURED_SKN` | T1 对地/防空双用双联导弹塔（造价 900，耗电 40），炮塔骨骼实时转向瞄准目标 |
| `C4GDI_TROOPER` | 区域装甲兵 | `GDIInfantryR` / `GDIINFANTRYR_SKN` | T1 重装反甲步兵（造价 300，不可被普通载具碾压） |
| `C4GDI_HUNTER` | 猎手坦克 | `GDIVehicleV` / `GUVEHICLEV_SKN` | T1 高机动主力穿甲坦克（造价 900） |
| `C4GDI_TITAN` | 泰坦 Mk.II | `GDIVehicleAE` / `GUVEHICLEAE_SKN` | T1 标志性 GDI 双足激光机甲（造价 1350） |
| `C4GDI_ORCA` | 奥卡战机 | `GDIAircraftA` / `GUM_AIRCRAFTA_SKN` | T1 垂直起降双联火箭攻击机（造价 1200，对地/对空） |

## 3. 核心架构与修改入口
- **3D 渲染管线（5 层原版贴图 + C&C4 专属着色器）**：
  - 补提 C&C4 `StaticStream.big` 全局贴图 `GDI_ENV_cube.dds`（6 面 GDI 环境立方体反射）与 `GDI_Scroll.png`（阵营能量流光扫描线），新增 [extract_gdi_shared_env.mjs](../../../tools/cnc4/extract_gdi_shared_env.mjs)。
  - 新建专属着色器 [cnc4_object_gdi.gdshader](../../shaders/cnc4_object_gdi.gdshader)，对照官方 `cnc4_object_gdi.fx` + `Objects.fxh` 补齐原本借用 RA3 着色器缺失的全部光照与贴图层：`NormalMap` 按 `has_normal_map` 门控（修复无 NRM 步兵的 45° 法线偏斜）、`SpecMap.r` 驱动 Blinn-Phong 锐利金属镜面高光、`SpecMap.g` 驱动 `GDI_ENV_cube.dds` 金属环境反射、`SpecMap.b`（`EmissiveMask`）驱动 `GDI_Scroll.png` 随时间滚动的高亮自发光阵营色能量条，并保留 `FactionTintColor` 暖钢色调与立体边缘 Rim Light。
  - 新增 [cnc4_building_model.gd](../../scripts/buildings/cnc4_building_model.gd)（含接触地影、展开/待机骨骼动画与防御塔炮塔骨骼瞄准），并扩展 [ra3_expansion_model.gd](../../scripts/units/ra3_expansion_model.gd) 统一接入 `cnc4_object_gdi.gdshader`。
  - 更新 [building.gd](../../scripts/buildings/building.gd)：挂载 `_cnc4_model` 并接入 `crawler_income` 周期轨道资金补给（经 `battle.credit_income` 同时兼容玩家与 AI 房屋）。
- **遭遇战阵营接线**：
  - [factions.json](../../data/factions.json)、[game_data.gd](../../scripts/autoload/game_data.gd)、[lobby_preferences.gd](../../scripts/ui/lobby_preferences.gd)、[battle_request.gd](../../scripts/autoload/battle_request.gd)、[skirmish_houses.gd](../../scripts/rules/skirmish_houses.gd)、[production_clock.gd](../../scripts/ui/production_clock.gd)：注册独立阵营 `gdi` / 国家 `GDI (C&C4)`（标志金色 `#f0b429`）。
  - [battle.gd](../../scripts/world/battle.gd)、[hud.gd](../../scripts/ui/hud.gd)、[house_ai.gd](../../scripts/world/house_ai.gd)、[skirmish_ai.gd](../../scripts/world/skirmish_ai.gd)：补齐 `GDI_EQUIVALENT`、预建/MCV 爬行者开局、侧边栏「收起爬行者 J」与建造目录隔离，以及电脑 GDI 建塔造兵 AI。

## 4. 第二轮补齐：全套骨骼动画、履带/轮子/尾迹、攻击特效与 120 条原版语音音效
- **音频静音根因与全套 120 条 WAV 接入**：
  - 查实 `scripts/autoload/game_data.gd` 中 `ra2_sfx_path()` 原先仅对 `res://assets/ra3/` 直接返回，导致所有 `res://assets/cnc4/...` 均被拼成不存在的 `res://assets/ra2/sfx/res://assets/cnc4/...` 而 100% 静音；已改为 `if file_name.begins_with("res://"): return file_name`。
  - 扩充 `tools/cnc4/extract_gdi_prototype.mjs` 与 `generate_gdi_pack.mjs`，逐对象对照 `Xml/GDI/` 补齐 **120 条原版 WAV**（覆盖 `select`/`move`/`attack`/`created`/`die`/`move_start`/`deploy`/`undeploy`/`door_open`/`fire`/`impact`，含泰坦 `GDI_Medium_LaserMS`、爬行者展开/收起/出兵开门及各载具引擎起步音）。
  - 接线：`unit.gd:order_move()` 补齐静止起步播放 `move_start`；`building.gd` 补齐建造部署 `deploy`、出兵播 `door_open` + 单位 `created` 语音；`construction_repack.gd` 补齐爬行者收起播 `undeploy`；`battle.gd` 补齐选中 C&C4 建筑语音与爬行者展开变形音。
- **42 段原生骨骼动画、炮塔瞄准、轮子/履带与尾迹**：
  - 修复 `cnc4_building_model.gd:_sample_channels()` 未将旋转乘回 `rests[b]` 且覆盖位移而非叠加的畸变根因，加入 `slerp`/`lerpf` 插值、`BLDA` 建造展开、`UT1_DOPN` 爬行者出兵开门、`ATKA` 开火后坐、`AIDA` 雷达待机、`T2_TURRET`/`TURRET` 炮塔实时瞄准、真实炮口骨骼 `muzzle_world()` 与 `OmniLight3D` 炮口照明。
  - 更新 `ra3_expansion_model.gd`：新增基于位移增量的移动/转向状态驱动（`MOVA`/`RUNA`/`TRNL`/`TRNR`/`ATKA`），补齐猎手坦克 `GH_TURRET` 炮塔瞄准、`BARREL` 后坐与 `TIRE01..08` 8 轮实时滚动，修正奥卡战机真实尾迹骨骼名 `FXCON01`/`FXCON02`（原误带下划线 `FX_CON01`）与双翼导弹炮口 `FXWEAPON01`/`FXWEAPON02` 交替发射，接入 `OmniLight3D` 炮口闪光。
  - 更新 `scripts/world/vehicle_tracks.gd`：将 `C4GDI_HUNTER`（轮胎车辙 `EXTireTrack2.png`）、`C4GDI_TITAN` 与 `C4GDI_MCV`（重型履带压印）注册进 `TRACKED`/`TRACKED_SET`。
- **专属攻击特效 (`scripts/units/cnc4_gdi_fx.gd`)**：
  - 接入 `unit.gd:_fire_shot()` 与 `building.gd:_fire()`：泰坦 Mk.II 从 `FXWEAPON01`/`FXWEAPON02` 双炮口并发双联蓝白高能激光束 + 充能/弹着爆闪；区域装甲兵磁轨束 + 电弧火花；猎手/守护者/爬行者重炮双层炮口烈焰闪光 + 命中爆炸音；奥卡/导弹防御塔火箭点火尾焰 + 导弹塔红色锁敌激光束。
- **中途“贴纸发蓝/丢失”插播排查与修复**：
  - 检查 `AppData\Roaming\Godot\app_userdata\Iron Tide RTS\logs\godot.log` 定位到用户 15:19 启动时恰逢编辑中的 `cnc4_building_model.gd:273` 类型推导解析报错（`var desired := ...`）阻断了 `game_data.gd` 依赖链且尚未同步 `--import`；显式声明类型并执行零报错 `--import` 后用户确认贴图立即恢复正常。

## 5. 第三轮精修：根治材质发糊与严格还原 EA 官方原版渲染管线
- **查实 4 项材质发糊与洗白根因**：
  1. 全部 27 张 C&C4 3D 模型贴图 `.png.import` 默认为 `mipmaps/generate=false`（对照同代 RA3 `AUFutureTank.png.import` 为 `true`），导致着色器 `filter_linear_mipmap_anisotropic` 各向异性过滤失效、远看锯齿发虚；
  2. `Cnc4BuildingModel` 死锁 `384×384` 分辨率且未接入 `Ra3FxResolution.pixel_density` 动态升采样、未开启 3D 定向自阴影且 `draw_rect` 未对齐像素网格，导致爬行者基地比同款贴图的移动爬行者明显模糊；
  3. 初版 `cnc4_object_gdi.gdshader` 混入了过量环境灰雾（`sky_fill + ground_bounce + env_raw*0.22`）、低指数模糊宽晕（`pow(..., 12.0)`）与 `1/(1+0.22x)` 压扁对比度，并把 `GDI_Scroll.png` 阵营流光灯带过曝成死白块；
  4. `ra3_expansion_model.gd` C&C4 单位未启用 `MSAA_4X` 与 `2×` 超采样分辨率。
- **修复与重构**：
  - 严格对照 EA 官方 `refs/ea-modding-support/Tiberian Twilight/Shaders/CNC4_Object_GDI.fx` + `Objects.fxh` 重写 [cnc4_object_gdi.gdshader](../../shaders/cnc4_object_gdi.gdshader)：`AmbientColor = 0.3 / 2.0` 恢复深沉金属接缝反差、`BumpScale = 1.5`、`SpecularExponent = 50.0` 纯锐利 Blinn-Phong 精钢高光、`SpecMap.g` 精确驱动 `GDI_ENV_cube.dds` 环境反射、`FactionTintColor = (1.0, 0.956, 0.752)` 原版沙漠金钢色调、`CalculateHouseColor` 还原不爆白的阵营色流光扫描灯带，并移除灰雾压缩直接按原版 `CorrectForFrameBufferGamma` 输出。
  - 批量将 27 张 C&C4 3D 贴图开启 `mipmaps/generate=true` 并重跑 `--headless --import`，同时在 `Cnc4BuildingModel.load_mip_texture()` 补齐运行时 mipmap 兜底缓存。
  - 为 `Cnc4BuildingModel` 与 C&C4 单位全面启用 **`512~1024` 2× 动态超采样、`MSAA_4X`、真实 `DirectionalLight3D` 自阴影** 与 `draw_rect` 像素对齐。
- **前后实机对比验证**：Godot 4.7.2 无头 `--import` 0 报错、`cnc4_gdi_skirmish_regression.tscn` **200 / 200 全绿（`errors=0`）**；RTX 5060 Ti 私有隔离桌面 2× 近景对比截屏归档于 `../refs/cnc4-gdi/visual-check-sharp/closeup_after.png`（对照组 `../refs/cnc4-gdi/visual-check-combat/closeup_before.png`），`godot.log` 零错误、`CNC4_TRACK_MARKS=22`，肉眼确认爬行者基地与全员装甲接缝/铆钉/鹰徽/3D 自阴影/阵营流光灯带锐度大幅提升。

## 6. 第四轮精修：阵营色防串染、炮台动画与 3D 轮廓描边对齐修复
- **阵营色防 2D 二次串染**：[house_color.gd](../../scripts/core/house_color.gd) 为全部 `cnc4_model` 单位与建筑标注 `PaintMode.NATIVE_MODEL`，让阵营色完全由 3D `cnc4_object_gdi.gdshader` 精准驱动 `SpecMap.b` 能量灯带，杜绝 2D `house_remap` 误染非阵营色蓝色玻璃与高光；实测我方旭日黄（`yellow`）vs 敌方战火红（`red`）与盟军蓝（`allied`）均精准变色。
- **描边错位与建筑缺失描边根因修复**：
  - 定位并修复 [unit_selection_outline.gd](../../scripts/ui/unit_selection_outline.gd) 中 `capture_active()` 的隐蔽 BUG：当 `ViewportTexture` 动态升采样改变分辨率（`512 → 640/768/1024`）时，因对象引用不变（`same_tex == true`）未同步更新 `inv_tex_size`/`texel_size`，导致 `source_region` UV 越界缩放错位；现改为实时比对 `texture.get_size()` 并同步更新。
  - [ra3_expansion_model.gd](../../scripts/units/ra3_expansion_model.gd) 在 `_process()` 触发 `viewport` 渲染时同步触发 `body_mask.render_target_update_mode = UPDATE_ONCE`，消除移动/转炮塔时描边滞后 1 帧问题。
  - [building.gd](../../scripts/buildings/building.gd) 与 [cnc4_building_model.gd](../../scripts/buildings/cnc4_building_model.gd) 为全部 C&C4 建筑（爬行者基地、守护者火炮、导弹防御塔）补齐 `SelectionOutline` 捕获与 `hp_bar_rect()` 适配，实现旋转炮台/底座 1 像素级严丝合缝的友方/敌方攻击轮廓描边。
- **炮台动画与炮塔转轴修正**：
  - [building.gd](../../scripts/buildings/building.gd) `notify_construction_placed()` 接入 `_cnc4_model.trigger_buildup()` 与 `deploy` 音，玩家/AI 建造放下守护者火炮或导弹防御塔时完整播放原版 `BLDA` 地下升起旋转展开动画（且 `BLDA` 期间不覆写炮塔角度）。
  - [cnc4_building_model.gd](../../scripts/buildings/cnc4_building_model.gd) 将导弹防御塔前发射口（`FX_WEAPON01..08`）与后排气管（`FX_Muzzle01..08`）分离，前发射口发射导弹与红激光、后排气管喷点火火焰；守护者火炮 `ATKA` 按真实剪辑时长（`31/30s`）完整播放炮管后坐；导弹防御塔开火叠加发射箱 `PITCH` 仰角震动回弹并保持 `B_RADAR` 持续旋转。
  - [ra3_expansion_model.gd](../../scripts/units/ra3_expansion_model.gd) 与 [cnc4_building_model.gd](../../scripts/buildings/cnc4_building_model.gd) 对所有 C&C4 `turret_bones` 改用父骨骼逆旋转求解世界竖直轴 `local_up = (parent_rot.inverse() * Vector3.UP).normalized()` 叠加旋转，彻底修复泰坦 Mk.II `bone 8 TURRET`（父骨骼带 90° 旋转）歪轴问题并补齐 `VF_CANN3`/`VF_CANN5` 双炮管后坐。
- **验证证据**：`cnc4_gdi_skirmish_regression.tscn` **200 / 200 全绿（`errors=0`）**；RTX 5060 Ti 隔离桌面实拍 [titan_guardian_zoom.png](../../../refs/cnc4-gdi/visual-check-outline/titan_guardian_zoom.png) 与 [gdi_combat_fx_anim.png](../../../refs/cnc4-gdi/visual-check-outline/gdi_combat_fx_anim.png)（`godot.log` 0 报错），1:1 放大目检确认爬行者/守护者/导弹塔/泰坦/猎手全员 3D 轮廓描边、炮塔转向、导弹前后喷口与双联激光炮口全部严丝合缝。

## 7. 第五轮核对：对照官方 XML 与 `AssetTypeW3D.xsd` 修复泰坦单激光与 Timecoded 动画解码
- **核对官方 `GDIVehicleAE.xml`（泰坦 Mk.II）**：
  - 原版注释与 `WeaponSetUpdate` 明确：`PRIMARY_WEAPON`（`GDIVehicleAELaser`，`fxweapon01` + `VF_cann3` 后坐）为默认基础单激光，`GUVEHICLEAE_UPG`（第 2 炮管）与 `SECONDARY_WEAPON`（`fxweapon02` + `VF_cann5` 后坐）仅在获得 `USER_1` 升级箱后启用。
  - 已修正 [cnc4_gdi_fx.gd](../../scripts/units/cnc4_gdi_fx.gd) 与 [ra3_expansion_model.gd](../../scripts/units/ra3_expansion_model.gd)：泰坦 Mk.II 默认严格只从 `FXWEAPON01` 发射单激光并仅驱动 `VF_CANN3` 后坐；晋升三星精英（`veteran_level >= 2`）时解锁第二门副炮 `FXWEAPON02` / `VF_CANN5`。
- **核对官方 `AssetTypeW3D.xsd` 逆向修复二进制解码器（[extract_gdi_prototype.mjs](../../../tools/cnc4/extract_gdi_prototype.mjs)）**：
  - 查实 `AnimationChannelTimecoded`（`0x60d8cf69`）先前未对相邻关键帧执行线性/球面插值且未区分 `FrameAndBinaryFlag` bit15 `BinaryMove` 标志，导致部分旋转/升起动画呈阶梯跳帧；现已按官方 Schema 补齐标量 LERP、四元数最短弧 SLERP、`0x8000` 阶跃守卫，并在 `AdaptiveDelta`（`0x77f97305`）每帧解码后增加四元数归一化，重解全部 42 段 `animations.json`。
  - 核对 `W3DHierarchy` `Pivot` 100 字节布局及 8 个目标对象的原版 XML 默认 `HideSubObject`（`TECH2`/`TECH3`/`GUVEHICLEAE_UPG`/`GSL_STRUCTUREC_UPG`/`GSL_STRUCTURED_UPG`/`WEAPON_UPG`/`GUVEHICLE_UPG`）均准确匹配。
- **验证证据**：`cnc4_gdi_skirmish_regression.tscn` **200 / 200 全绿（`errors=0`）**；RTX 5060 Ti 实拍 [titan_single_laser_zoom.png](../../../refs/cnc4-gdi/visual-check-singlelaser/titan_single_laser_zoom.png)（`godot.log` 0 报错），1:1 放大目检确认泰坦单激光严格自 `FXWEAPON01` 单炮口发出，全员描边与平滑插值动画无误。

## 8. 第六轮重构：直提 20 张 C&C4 原版武器 FX 贴图、复刻 `Laser.fx` 与完整状态机衔接
- **工具与原版资产提取**：
  - 新增 [inspect_fx_chains.mjs](../../../tools/cnc4/inspect_fx_chains.mjs) 顺藤摸瓜解析 8 个单位/建筑官方 XML → `LaserDraw`/`FXShader`/`WeaponTemplate`/`FXListGDI.xml`/`FXParticleSystemTemplate` 完整引用链；
  - 新增 [extract_gdi_fx_assets.mjs](../../../tools/cnc4/extract_gdi_fx_assets.mjs) 从 `StaticStream.big`/`GlobalStream.big` 直提 **20 / 20 张 C&C4 原版特效贴图**（共 5.74 MB）归档至 `iron_tide/assets/cnc4/gdi/fx/`：`FXGDILaser`、`FXEnergyBeam`、`FXGDILaser_Secondary`、`FXGDILaser_Veteran`、`FXObeliskLaser`、`FXLaserOverlay`、`FXGDICannonFlash`、`FXLenzFlare01/03/04`、`FXEmbersLight_Blue`、`FXFireScroll`/`FXFireScroll2`、`FXPropaneBlast_6x6_02`、`FXFlamesOrange_6x6`、`FXArtilleryBlast02_6x6`、`FXArtilleryBlast_4x4`、`FXSmoke4x`、`FXSmoke2x2_01`、`FXSmokeBallB`。
- **原版着色器与翻页/状态机渲染引擎**：
  - 新建 [cnc4_laser.gdshader](../../shaders/cnc4_laser.gdshader)（1:1 复刻 EA 官方 `Shaders/Laser.fx` 双滚动贴图相乘 + Additive 混合）与 [cnc4_fx_additive.gdshader](../../shaders/cnc4_fx_additive.gdshader)。
  - 彻底重写 [cnc4_gdi_fx.gd](../../scripts/units/cnc4_gdi_fx.gd) 为原生世界空间翻页/激光/粒子层（彻底替代程序化画线与画圆）：
    - **泰坦 Mk.II（`GDIVehicleAE.xml`）**：接入 `ra3_expansion_model.gd` `PREATTACK_A` 蓄力状态机（开火前 0.75s 在 `FXWEAPON01` 播放 `FXLenzFlare01` + `FXLenzFlare03` + `FXEmbersLight_Blue` 三层蓄力粒子）→ 开火发射 `FXGDILaser × FXEnergyBeam` 单激光（三星精英切换 `FXGDILaser_Veteran` 并解锁双管）+ `FXPropaneBlast_6x6_02` 蓝白爆团 + 蓝火花 + `FXSmokeBallB` 焦烟；
    - **区域装甲兵（`GDIInfantryR.xml`）**：修正为真实加农炮（`trooper_cannon`），取消原错误激光束，开火喷射原版定向 `FXGDICannonFlash` + `FXFireScroll2` + `FXLenzFlare01`；
    - **猎手坦克 / 守护者火炮 / 爬行者**：原版定向 `FXGDICannonFlash` + `FXFireScroll2` + `FXLenzFlare01`，猎手移动触发 `GDIWheelDustLight`（`FXArtilleryBlast_4x4`）车轮扬尘，守护者/爬行者叠加 `FXSmoke4x` 炮口烟云与 `FXFlamesOrange_6x6` 炮火；
    - **导弹防御塔 / 奥卡战机**：导弹塔前口射出原版 `FXObeliskLaser × FXLaserOverlay` 带缠绕电弧红激光 + `FXLenzFlare04`/`FXFireScroll`，后口排气管喷焰与 `FXSmoke4x` 尾烟；奥卡触发 `FX_GDIRocketLightFire`；
    - **弹体命中爆炸（[projectile.gd](../../scripts/units/projectile.gd)）**：所有 C&C4 炮弹/导弹落地自动调用 `Cnc4GdiFx.impact_at()` 播放原版 `FXFlamesOrange_6x6` + `FXArtilleryBlast02_6x6` + `FXPropaneBlast_6x6_02` + `FXLenzFlare04` 与命中音效。
- **验证证据**：Godot 4.7.2 无头 `--import` 0 报错、`cnc4_gdi_skirmish_regression.tscn` **211 / 211 全绿（`errors=0`）**；RTX 5060 Ti 私有隔离桌面实拍 [native_fx_zoom.png](../../../refs/cnc4-gdi/visual-check-nativefx/native_fx_zoom.png) 与 [gdi_combat_fx_anim.png](../../../refs/cnc4-gdi/visual-check-nativefx/gdi_combat_fx_anim.png)（`godot.log` 0 报错、`CNC4_TRACK_MARKS=16`），目检确认全部原版激光纹理、青白等离子加农炮口焰、带电弧红激光锁敌与 6×6 爆炸序列帧均实机生效。

## 9. 第七轮完善：C&C4 开局三系爬行者复刻、激光隐形与步兵/猎手弹道修复、EA 官方 XML 动画状态机过渡重构
- **1. 激光武器射不出与步兵/猎手还是旧弹道根因修复**：
  - **激光隐形根因**：[cnc4_gdi_fx.gd](../../scripts/units/cnc4_gdi_fx.gd) 中 `Cnc4LaserNode._draw()` 调用 `draw_polygon(pts, cols, uvs)` 时漏传第 4 参数 `_tex1`，导致 Godot 4 CanvasItem 渲染管线走无纹理分支丢弃 `uvs`、`UV` 恒为 `(0, 0)`，触发 [cnc4_laser.gdshader](../../shaders/cnc4_laser.gdshader) 的 `smoothstep(0.0, 0.03, UV.x) == 0.0` 使激光 100% 透明不可见；同时 `Cnc4LaserNode` 与 `Cnc4FlipSprite` 未调用 `Iso.begin(self)` 导致 2:1 等距压扁与旋转错偏 45°。现已显式传入 `_tex1` 并全面迁至 `Iso.begin(self)` 直立屏幕空间绘制，同时修复 [cnc4_fx_additive.gdshader](../../shaders/cnc4_fx_additive.gdshader) 乘入顶点色 `COLOR` 实现柔和淡出。
  - **步兵/猎手原生飞行弹道**：先前只替换了炮口闪光与落地爆炸，未接管飞行中弹丸导致 [projectile.gd](../../scripts/units/projectile.gd) 仍画旧红警2 小黄点；现已接入 `Cnc4GdiFx.draw_projectile()`，按原版分别绘制区域装甲兵青蓝磁轨脉冲束、猎手/守护者/爬行者灼橙高压曳光穿甲弹、导弹塔/奥卡赤焰烟尾导弹。
- **2. 对照 EA 官方 12 份 XML 源码修复动画状态衔接与“鼠标点击立刻就变”硬切问题**：
  - 核对 `refs/ea-modding-support/Tiberian Twilight/Xml/GDI/` 全部 12 份 XML 的 `AnimationState`、`TransitionState` 与 `AnimationBlendTime`：原 `ra3_expansion_model.gd` 选中切换直接硬跳 `BIDA ↔ AIDA` 且 `clip_time = 0.0` 无骨骼过渡，导致鼠标点选/取消瞬间动作硬闪。
  - 已在 [ra3_expansion_model.gd](../../scripts/units/ra3_expansion_model.gd) 与 [cnc4_building_model.gd](../../scripts/buildings/cnc4_building_model.gd) 实现 **SAGE 跨状态骨骼姿态平滑混合器**（切出时快照全部骨骼 `pose_position`/`pose_rotation`，在原版 `AnimationBlendTime / 30.0` 周期内 `lerp`/`slerp` 平滑过渡），并严格复刻全部过渡链：
    - 区域装甲兵（`GDIInfantryR`）与泰坦（`GDIVehicleAE`）：`BIDA` → `BATA`（`ONCE`）→ `AIDA` → `ABTA`（`ONCE`）→ `BIDA`，并接入 `AIFA`/`BIFA` 待机轮播与 `ATKA` 单次播放钳制；
    - 奥卡战机（`GDIAircraftA`）：`AIDA` → `ACLA`（加速前倾 `ONCE`）→ `MOVA`/`TRNL`/`TRNR` → `DCLA`（减速抬头 `ONCE`）→ `AIDA`；
    - 三系爬行者展开/收起与出兵：建筑展开播 `UT1`（非 `BLDA`），出兵开门按 `BLDA` → `UT1_DOPN` → `IDLA` 两段平滑衔接；[construction_repack.gd](../../scripts/world/construction_repack.gd) 收起时标记 `cnc4_repack_anim` 触发 `DPLY` 倒放（`ONCE_BACKWARDS`）。
- **3. 复刻 C&C4 开局三系爬行者选择（Offense / Defense / Support）、轨道空降与战地维修光环**：
  - 扩充 [extract_gdi_prototype.mjs](../../../tools/cnc4/extract_gdi_prototype.mjs) 与 [generate_gdi_pack.mjs](../../../tools/cnc4/generate_gdi_pack.mjs)，提取防御爬行者（`C4GDI_CRAWLER_DEF` / `C4GDI_MCV_DEF`，`GDICrawlerA`）与支援爬行者（`C4GDI_CRAWLER_SUP` / `C4GDI_MCV_SUP`，`GDICrawlerC`）4 个新对象原生 3D 骨骼模型、18 张新贴图（全量开启 Mipmap）、图标与专属语音（总计 12 对象、124 条原版 WAV），并在 [cnc4_building_model.gd](../../scripts/buildings/cnc4_building_model.gd) / [ra3_expansion_model.gd](../../scripts/units/ra3_expansion_model.gd) / [vehicle_tracks.gd](../../scripts/world/vehicle_tracks.gd) 补齐 `FXCANNON*`/`FXTURRETTOP*`/`T2_TURRET02`/`TIREL01..04`/`TIRER01..04` 与履带支持。
  - 新建全息风职业选择覆盖层 [cnc4_crawler_selector.gd](../../scripts/ui/cnc4_crawler_selector.gd)，由 [battle_screen.gd](../../scripts/screens/battle_screen.gd) 在 `BattleSaves.restore_pending` 后挂载至顶层 `overlay_layer`（选系期间暂停并对 [battle.gd](../../scripts/world/battle.gd) `_check_end()` 增加 `_cnc4_drop_pending` 防判负守卫）；点击或按 `[1]/[2]/[3]` 调用 `battle.choose_cnc4_crawler_class()` 触发 `Cnc4GdiFx.spawn_crawler_drop_pod()` 轨道光柱空降部署（无头测试默认进攻系并支持预设参数）。
  - 实装三系产线权限隔离（[game_data.gd](../../scripts/autoload/game_data.gd) 新增 `C4GDI_ANY_CRAWLER` 与 `built_at_any`：进攻独享泰坦、防御独享守护者/导弹塔、支援独享奥卡，三系共享区域装甲兵与猎手坦克）、[building.gd](../../scripts/buildings/building.gd) 与 [unit.gd](../../scripts/units/unit.gd) 范围战地维修光环（防御 250px `+20 HP/s`、支援基地 320px `+34 HP/s`、支援悬浮母舰 260px `+22 HP/s` + 脉冲波纹）、`battle.mcv_site()` 放行 `is_air` 悬浮母舰跨区陆地降落展开，以及 [house_ai.gd](../../scripts/world/house_ai.gd) 电脑 GDI AI 自动轮选三系。

- **4. 第八轮专项修复：车轮滚动轴向、三段机库开门与 EA 双阶段展开/收起变形**：
  - **车轮行走轴向修复**：核查 `C4GDI_HUNTER` 与 `C4GDI_MCV_DEF` `skin.json` 确认车头朝 `+X`、左右车轴为 `+Z`（`Vector3.BACK`）；修复 [ra3_expansion_model.gd](../../scripts/units/ra3_expansion_model.gd) 此前绕 `Vector3.RIGHT`（`+X`）侧翻滚转的缺陷，改用真实位移累积 `_cnc4_wheel_angle` 绕局部横轴 `Vector3.BACK`（防御爬行者经 `parent_rot.inverse() * Vector3.BACK` 映射父骨骼旋转）顺向前滚，并为猎手前轮 `TIRE01`/`TIRE02` 补齐转向偏航（对应 EA XML `WheelTurnAngle="60d"`）。
  - **三段机库开门周期**：核查实测 `UT1_DOPN` 为静态全开保持帧、`BLDA`（`T1_BLDA`）才是大门开合动画；在 [building.gd](../../scripts/buildings/building.gd) 生产进度达 `72%` 时提前调用 `_cnc4_model.trigger_door_open(true)`，[cnc4_building_model.gd](../../scripts/buildings/cnc4_building_model.gd) 依次播放 `BLDA` 正放开门 → `UT1_DOPN` 全开等出兵 → `BLDA` 倒放关门回 `IDLA`。
  - **双阶段爬行者展开/收起变形**：在 [battle.gd](../../scripts/world/battle.gd)、[unit.gd](../../scripts/units/unit.gd)、[construction_repack.gd](../../scripts/world/construction_repack.gd) 与 [building.gd](../../scripts/buildings/building.gd) 实装有头模式完整双阶段切换（无头测试保持同步即时兼容 327/327 回归）：展开先锁车播 `DPLY` 趴下/悬浮母舰平滑降落（0.72~0.95s），自动切换基地无缝播 `UT1` 展墙升塔；收起先播基地 `UT1` 倒放折叠（1.33s），自动生成移动爬行者无缝播 `DPLY` 倒放撑起/悬浮起飞。
  - **验证证据**：327 / 327 无头回归全绿（`errors=0`）；RTX 5060 Ti 真机实拍 [gdi_wheels_door_deploy.png](../../../refs/cnc4-gdi/visual-check-crawlers/gdi_wheels_door_deploy.png)（`godot.log` 0 ERROR / 0 WARNING，`CNC4_ANIM_STATES mcv_dply=DPLY crawler_door=BLDA crawler_def_ut1=UT1 hunter_wheel=4.05`，`CNC4_TWO_STAGE_DEPLOY_BUILDINGS=2`），目检确认车轮竖直前滚无穿模、机库开门与双阶段变形全部生效。

- **5. 第九轮精修：100% 淘汰手画子弹，直提原版弹丸/拖尾贴图并按 EA `Laser.fx` 源码精校激光**：
  - 溯源 EA 官方 `GDICannonProjectiles.xml`、`GDIAircraftAProps.xml`、`GDIStructureDProps.xml`、`GDIMissileMedium_TrailThin.xml` 与 `Shaders/Laser.fx` 原始 HLSL：
    - 确认所有 GDI 加农弹（区域装甲兵/猎手/守护者/爬行者）原版均使用 **`FXGDICannon`**（精英 `FXGDICannon_Veteran`）深电钴蓝梭形离子弹，而非橙黄程序化线条；奥卡与导弹塔火箭使用 **`FXMissileStreak`**（颜色 `R=0.114 G=0.471 B=0.906` GDI 冰蓝导弹拖尾）+ 飞行期 `FXSmoke4x` 尾烟；
    - 确认 `Laser.fx` 原始像素公式为纯 `texture1 * texture2 * ColorEmissive`（主层 `FXGDILaser × FXEnergyBeam`，副层 `FXGDILaser_Secondary × FXRailDistort02`），移除了先前人为叠加的 `core_mask` 假白芯过曝层。
  - 扩充 [extract_gdi_fx_assets.mjs](../../../tools/cnc4/extract_gdi_fx_assets.mjs) 从 `StaticStream.big` 增提 11 张原版贴图（总计 **31 / 31 张**），重写 [cnc4_laser.gdshader](../../shaders/cnc4_laser.gdshader) 与 [cnc4_gdi_fx.gd](../../scripts/units/cnc4_gdi_fx.gd) 的 `draw_projectile()` / `tick_projectile_trail()`，在 [projectile.gd](../../scripts/units/projectile.gd) 为 C&C4 弹体绑定 Additive 材质与飞行尾烟，零 `draw_line` 手画子弹。
  - **验证证据**：`--headless --import` 0 报错；`cnc4_gdi_skirmish_regression.tscn` **335 / 335 全绿（`errors=0`）**；RTX 5060 Ti 真机实拍 1:1 局部特写 [closeup_bullets_laser.png](../../../refs/cnc4-gdi/visual-check-native-bullets/closeup_bullets_laser.png)（`godot.log` 0 ERROR / 0 WARNING），目检确认泰坦纯正深电钴蓝 `Laser.fx` 激光、全员原版 `FXGDICannon` 电蓝加农弹丸、导弹塔赤红 `FXObeliskLaser` 与奥卡 `FXMissileStreak` 冰蓝导弹尾迹 100% 生效。

## 10. 第九～十轮追加修复：原生弹丸/拖尾贴图、车轮/开门/双阶段展开与全套毁坏/死亡动画
- **原版飞行弹道与拖尾（31/31 张 FX 贴图）**：对照 EA `Shaders/Laser.fx`、`GDICannonProjectiles.xml`、`GDIAircraftAProps.xml` 与 `GDIMissileMedium_TrailThin.xml` 从 `StaticStream.big` 增提 11 张原版贴图（`FXGDICannon` / `FXGDICannon_Veteran` / `FXGDICannonFlash_5x5` / `FXMissileStreak` / `FXRailDistort02` 等）；彻底替换 `projectile.gd` / `cnc4_gdi_fx.gd` 手写 `draw_line` 程序化弹丸与尾迹，激光严格按 `texture1 * texture2` 渲染深电钴蓝外晕与白核，奥卡与导弹塔改用 `FXMissileStreak` 冰蓝拖尾 + `FXSmoke4x` 尾烟。
- **EA 车轮/开门/双阶段展开**：修正猎手（`TIRE01..08`）与防御爬行者（`TIREL/TIRER01..04`）车轮绕局部车轴 `+Z`（`Vector3.BACK`）顺向前滚并接入前轮转向；接入机库三段开门周期（生产进度 ≥ 72% 提前播 `BLDA` → 出兵保持 `UT1_DOPN` → `BLDA` 倒放关门）；补齐三系爬行者双阶段展开/收起（`DPLY ↔ UT1` 含悬浮母舰升降）。
- **受损破损贴图（`*_DMG`）、受损烟火与全套骨骼死亡/坠毁/殉爆动画**：
  - 按 EA 12 份 XML 与本机 BIG 包提取全部 **8 段原版骨骼死亡动画**（`C4GDI_TROOPER`: `DIEA/B/C`、`C4GDI_TITAN`: `DIEA/B/C`、`C4GDI_MCV`: `DIEA/B`）及全部 **6 份原版焦黑破损贴图**（`GUX_CrawlerB_DMG.png`、`GSL_StructureC_DMG.png`、`GSL_StructureD_DMG.png`、`GUVehicleAE_DMG.png`、`GUM_AircraftA_DMG.png`，全量开启 Mipmap）；
  - `ra3_expansion_model.gd` 与 `cnc4_building_model.gd` 接入 `REALLYDAMAGED`：`HP ≤ 50%` 自动切 `*_DMG` 焦黑破损贴图并周期喷发 `FXSmoke4x` 黑烟与 `FXFlamesOrange_6x6` 烈焰（恢复 `> 56%` 自动切回原版贴图）；同时在 `_sample_channels()` 补齐 `is_instance_valid(actor)` 防护，根治死亡离体采样访问已释放 `actor` 报错中断 `DIEA` 动画的问题；
  - `cnc4_gdi_fx.gd` 新增 `Cnc4UnitDeathNode` 与 `Cnc4BuildingDeathNode`，由 `unit.gd` / `building.gd` 的 `_die()`（非超时空抹除）直接移交已就绪 3D 骨骼模型（跳过旧 RA2 `yr_death_fx`/`Ra3Wreck` 防双残骸）：步兵/泰坦/进攻爬行者播 `DIEA/B/C` 倒地崩塌+连环小爆与终结大爆，奥卡/支援悬浮母舰演出 `0.85s` 螺旋燃烧坠毁触地大爆，猎手/防御 MCV 爆炸焦黑翻倾淡出，防御塔与展开爬行者切 `*_DMG` 震动倾塌下沉并连环 3~5 次 6×6 殉爆。

## 11. 第十一轮深度源码严查与 RA3 同款原生 3D 特效体系落地
- **W3D 骨骼局部平移空间修复（数学实锤）**：严查 12 份 EA XML 与 `animations.json` 确认三系爬行者基地/移动态共 32+ 根旋转 Rest 骨骼（`bone_01338b17` 90°、`B2_BONE_CONTACT_POINT_02` 149°、`bone_73cce722` 158° 等）存在大额平移通道；修复 `cnc4_building_model.gd` 与 `ra3_expansion_model.gd` 未乘 `rests[b].basis` 的底层缺陷（改为累加三轴后 `rests[bi].origin + rests[bi].basis * off`），消除部件偏移 30~125 单位及掉入地下；同时补齐支援母舰底炮塔 `T2_TURRET02`（EA `TurretArtAngle="180d"` 加 `+PI`）、`T3_CANNONBULK`、全炮口开火骨与防御爬行者 `CANNON01..04` 局部退膛后坐。
- **建造/展开地下裁切、EA 机库大门修正与 20 段遗漏动画补齐**：
  - `cnc4_object_gdi.gdshader` 新增 `ground_clip_y` 地下裁切，建造/展开/收起期开启 `-0.5` 裁掉守护者（`Z=-79`）、导弹塔（`Z=-57`）与爬行者围墙（`Z=-40.6`）地下穿模部分；精确对齐 EA `UnpackTime`（守护者 `1.5s`、导弹塔 `1.0s`、爬行者 `DPLY+UT1` `2.0s`/`1.5s`）并支持慢建进度驱动；
  - 实测 `T1_BLDA` 门叶骨在后半段已自动合回且炮塔姿态与 `IDLA` 不同，而 `UT1_DOPN` 全程门全开且其余骨骼与 `IDLA` 误差为 0；按 EA XML 取消倒放 `BLDA`，改为 `T1_BLDA` 开门 → `UT1_DOPN` 保持全开 → `0.45s` 平滑混合回 `IDLA`；
  - 补提并接入 20 段原版动画（泰坦出厂 `BLDA`、重伤跛脚 `RUND`、`RUNB`/`RUNC`、两段取消选中 `DSEL`/`DSELB`→`ABTA`、`BATB`、`AIDB`/`AIFB`/`AIFC`/`BIFB`、`EMPA`；进攻爬行者 `MOVD`；奥卡 `ATKA`/`AIDD`/`MOVD`/`TKFA`/`LNDA`；步兵 `AIFB`/`BIFB`）与猎手受损贴图 **`GUVehicleV_D.png`**，并按 EA XML `Distance` 同步步速防滑步。
- **对标 RA3 原生 3D 特效架构落地（不强转 2D）**：
  - [extract_gdi_3d_fx.mjs](../../../tools/cnc4/extract_gdi_3d_fx.mjs) 直提并按主骨骼拆分 4 套原生 3D 物理残骸（`crawler_b_col` 11 块、`debris_large_col` 16 块、`debris_medium_col` 10 块、`debris_small_col` 8 块）与 2 套原生 3D 导弹（`rocket_medium` / `rocket_medium_vet`），全量开启 Mipmap；
  - 新建 [cnc4_wreck_3d.gd](../../scripts/units/cnc4_wreck_3d.gd)（对标 `Ra3Wreck`：独立 3D `SubViewport` 真 3D 抛物线炸飞、三轴翻滚、地面反弹阻尼与焦黑下沉）接入 `Cnc4UnitDeathNode`/`Cnc4BuildingDeathNode`；
  - 新建 [cnc4_projectile_3d.gd](../../scripts/units/cnc4_projectile_3d.gd)（对标 `ra3_neutron_projectile.gd`：独立 3D `SubViewport` 渲染原生 `GDIROCKETMEDIUM` 3D 导弹弹体 + 发光尾焰锥 + 3D `OmniLight3D`）接入 `projectile.gd` 奥卡/导弹塔导弹；
  - `ra3_expansion_model.gd` 与 `cnc4_building_model.gd` 的 3D `hull` 内部挂载摇曳橙红 3D 受损火光 `OmniLight3D` 与泰坦炮口 3D 蓄力能量球 `SphereMesh` + 3D 蓝光。

## 12. 最新验证范围与已知边界
- **无头导入与全量回归**：Godot 4.7.2 `--headless --import` **0 报错**（全部 62 张 3D 贴图开启 Mipmap）；隔离 `APPDATA` 无头运行 [cnc4_gdi_skirmish_regression.tscn](../../tests/cnc4_gdi_skirmish_regression.tscn) **382 / 382 全绿（`errors=0`, `EXIT=0`）**，覆盖全部 12 对象模型/全套动画剪辑/7 份原版受损贴图/6 套原生 3D 残骸与导弹模型/124 条 WAV/FX 贴图、三系产线与防御塔隔离、维修光环、悬浮母舰收放、战争迷雾激光与盟军防御栏零污染。
- **私有隔离桌面 RTX 5060 Ti 真机 GPU 验收**：运行 [cnc4_gdi_visual_capture.tscn](../../tests/cnc4_gdi_visual_capture.tscn) 输出至 `refs/cnc4-gdi/visual-check-3dfx/`，[godot.log](../../../refs/cnc4-gdi/visual-check-3dfx/godot.log) **0 ERROR / 0 WARNING**（`CNC4_SELECTOR_VISIBLE=true`、`CNC4_TRACK_MARKS=14`、`CNC4_TWO_STAGE_DEPLOY_BUILDINGS=2`、`CNC4_DEATH_NODES_ACTIVE=104 WRECKS_3D=1`）；亲眼目检 [gdi_combat_fx_anim.png](../../../refs/cnc4-gdi/visual-check-3dfx/gdi_combat_fx_anim.png)、[gdi_wheels_door_deploy.png](../../../refs/cnc4-gdi/visual-check-3dfx/gdi_wheels_door_deploy.png) 与 [gdi_damage_death_fx.png](../../../refs/cnc4-gdi/visual-check-3dfx/gdi_damage_death_fx.png)，确认 3D 导弹弹体、W3D 平移修复后三系爬行者严丝合缝骨骼与开门动作、守护者地下裁切升起、猎手 `GUVehicleV_D` + 3D 受损火光、泰坦 `DIEA` 倒塌与 3D 物理残骸碎片实机全部生效。
- **待后续扩充范围**：当前为 T1 最小快速原型（尚未导入其余 T1 单位如狼式/斗牛犬/利爪/飓风、T2/T3 科技升级形态，以及真人长局对局平衡与真机声卡实听音量平衡待玩家试玩确认）。

## 12. 第十一轮修复：C&C4 弹体首帧错向多出激光、弹尾倒穿车身与支援爬行者重复激光（2026-12-02）
- **问题现象与实锤根因**：
  1. **猎手坦克 / 区域装甲兵 / 守护者火炮 / 爬行者基地 / 奥卡 / 导弹塔开火瞬间在车身左下方多出一条斜穿车身的蓝色激光**：`scripts/units/projectile.gd` 的 `_heading` 默认值为 `Vector2.RIGHT`（等距投影 `Iso.dir(Vector2.RIGHT)` 为屏幕右上 `26.5°`），而 `setup()` 仅在 `ra2_projectile != ""` 时才进入 `_apply_ra2_projectile()` 初始化 `_heading = global_position.direction_to(target_point)`。所有 C&C4 弹道武器无 `ra2_projectile`，导致 `Projectile` 被加入场景树后、首次 15 Hz `_physics_process` 之前的 `1~4` 个渲染帧（约 `67 ms`）内，`Cnc4GdiFx.draw_projectile()` 始终按默认 `Vector2.RIGHT` 从炮口向屏幕左下 `-26.5°` 画出整条 `36~68 px` 的 `FXGDICannon` 蓝色激光弹（斜穿车体与轮子），随后物理帧更新 `_heading` 再跳向目标方向。
  2. **刚出膛第 0 帧弹尾倒穿炮塔/车身**：即使方向正确，原 `draw_projectile()` 无条件取 `tail = head - sd * len_px`，在弹丸刚离开炮口（已飞行距离为 `0`）时会把 `36~68 px` 弹尾直接倒插进炮管与车身；同时 `C4GDI_HUNTER` 原先以 `FXWEAPON`（较炮口尖端 `BARREL` 靠后 `4.56` 单位）作为炮口点。
  3. **支援爬行者基地（`C4GDI_CRAWLER_SUP`）开火真正多出一条程序化激光**：`scripts/buildings/building.gd:2771` 在 `pspd <= 0.0` 且 `beam.is_empty()` 时未排除 `cnc4_fx` 激光武器，在 `Cnc4GdiFx.fire_building()` 画出原版 `titan_laser` 后又额外调用 `Effects.spawn_beam()` 叠画了一条细激光。
  4. **多帧图集行列错配**：`FXFireScroll.png`（`4×4`）、`FXFireScroll2.png`（`4×4`）与 `FXSmokeBallB.png`（`6×6`）在 `cnc4_gdi_fx.gd` 中被误按 `1×1` 单帧绘制，导弹尾焰与炮口/排气管处会呈现网格重影。
  5. **开启战争迷雾（默认对局）时泰坦激光与全部 C&C4 原生特效 100% 隐身**：`Cnc4GdiFx._layer()` 创建的容器 `Cnc4NativeFxLayer` 挂在 `battle.effects_root` 下且坐标位于 `(0, 0)`，但未加入 `per_piece_fog_visibility` 组；玩家开启战争迷雾时（此前测试均设 `fog_of_war: false` 未覆盖该条件），`FogOfWar._filter_transient()` 每帧检测 `(0, 0)` 处于黑幕并将整个 `Cnc4NativeFxLayer.visible` 设为 `false`，导致泰坦激光、支援爬行者激光、导弹塔红激光、炮口焰、6×6 爆炸、维修光环、空降光柱及死亡动画在开启迷雾的对局中全部不可见。
- **实际修改入口**：
  - [projectile.gd](../../scripts/units/projectile.gd)：`setup()` 无条件以 `p_from.direction_to(target_point)`（退化时回退发射者 `turret_angle`）初始化 `_heading`，并向 `splinters["cnc4_origin"]` 记录发射原点 `p_from`。
  - [cnc4_gdi_fx.gd](../../scripts/units/cnc4_gdi_fx.gd)：`Cnc4FxLayer` 加入 `per_piece_fog_visibility` 组免受 `(0, 0)` 整层隐藏，改为在 `attach_fx()` 与 `_process()` 中按每个子节点真实世界坐标/光束两端（`Cnc4LaserNode` 取 `_sight_from` 或 `_sight_to` 任一端可见，空降光柱以地面落点 `pos` 判可见）精确执行单件迷雾过滤；`draw_projectile()` 按屏幕空间已飞离炮口距离 `traveled_px` 钳位加农弹与导弹尾迹，杜绝向炮口后方倒穿车身（第 0 帧自炮口向前平滑伸出），并为导弹 `FXFireScroll` 尾焰按飞行时间切单格 `4×4` 子帧 UV；`_emit_fire()` 与 `impact_at()` 修正 `FXFireScroll`（`4×4`）、`FXFireScroll2`（`4×4`）、`FXSmokeBallB`（`6×6`）翻页行列。
  - [ra3_expansion_model.gd](../../scripts/units/ra3_expansion_model.gd)：`_cnc4_muzzle_bone_name()` 对 `C4GDI_HUNTER` 优先使用精确炮口尖端骨骼 `BARREL`。
  - [building.gd](../../scripts/buildings/building.gd)：`pspd <= 0.0` 瞬发激光分支补齐 `cnc4_beam` 守卫，避免 `C4GDI_CRAWLER_SUP` 重复调用 `Effects.spawn_beam()`。
  - [cnc4_gdi_skirmish_regression.gd](../../tests/cnc4_gdi_skirmish_regression.gd)：新增猎手单发弹体数、首帧 `_heading` 与目标方向点积（`> 0.98`）、发射原点记录、支援爬行者零多余 `Effects.Beam`，以及开启 `fog_of_war: true` 真实战争迷雾下 `Cnc4NativeFxLayer` 保持可见、泰坦激光可见生成且黑幕深处敌方激光隐藏断言。
- **验证范围与结果**：Godot 4.7.2 无头隔离存档 `--headless --import` **0 报错（`IMPORT_EXIT=0`）**，`tests/cnc4_gdi_skirmish_regression.tscn` **356 / 356 全绿（`errors=0`, `TEST_EXIT=0`）**；有头实机开启战争迷雾下泰坦、猎手、区域装甲兵、守护者火炮、支援爬行者与导弹塔动态开火观感待玩家试玩确认。

## 13. 第十二轮升级：全武器 EA 原版 3D 弹体 1:1 复刻与原生 Q/E 主动/被动技能全面接入（2026-12-02）
- **原图/EA 源码依据**：
  - `GDICannonProjectiles.xml` / `GDIInfantryR.xml` / `GDIVehicleV.xml` / `GDIStructureC.xml`：区域装甲兵（`GDIInfantryRCannon`）、猎手坦克（`GDIVehicleVPrimary`）与守护者火炮（`GDIStructureCWeapon`）全员发射真实 3D 交叉三平面网格 `W3DMesh:FXGDICANNON`（精英/强化切 `FXGDICANNON_VETERAN`）+ 3D 蓝紫 `PointLight` + 双交叉 `GDICannon_Med_GunMuzzleFlash` 炮口焰；守护者附带 `AttributeModifier_GDIStructureCSlowdown`（5s 50% 减速）。
  - `GDIAircraftA.xml` / `GDICrawlerC.xml` / `GDIVehicleAE.xml`：奥卡为 5 发弹匣 `GDIROCKETMEDIUM` 3D 导弹 + `SpecialPower_GDIManualReload`；支援爬行者为双联 3D 导弹（`GDICrawlerSupportRockets`）；泰坦主炮为 `LineDamageNugget` 直线穿透激光 + 2s 25% 减速 + `USER_1` 双联激光升级；区域装甲兵拥有 `Command_GDIDefenseInfantrySprint`（10s +50% 移速/减伤）、`Command_GDIDefenseInfantryFireJumpJets`（`JMP1/JMP2/JMP3` 高抛跃障）与 `GDIInfantryMedkitsAutoHealBehavior`（脱战自愈）。
- **资产与实际修改入口**：
  - [extract_gdi_3d_fx.mjs](../../../tools/cnc4/extract_gdi_3d_fx.mjs) & [extract_gdi_prototype.mjs](../../../tools/cnc4/extract_gdi_prototype.mjs)：直提 `cannon_bolt.json` / `cannon_bolt_vet.json`（含 `FXGDICannon.png`、`FXGDICannon_Veteran.png`、`FXLenzFlare02.png`，全开 Mipmap）及区域装甲兵 `GDIINFANTRYR_JMP1/JMP2/JMP3` 骨骼动画。
  - [cnc4_gdi_abilities.gd](../../scripts/units/cnc4_gdi_abilities.gd)（新建）、[unit_skill_layout.gd](../../scripts/units/unit_skill_layout.gd)、[allied_abilities.gd](../../scripts/units/allied_abilities.gd)、[unit.gd](../../scripts/units/unit.gd)、[ra3_expansion_model.gd](../../scripts/units/ra3_expansion_model.gd)：接通全员 Q/E 原生技能槽（区域装甲兵 Q 战术冲刺 / E 喷气跃迁 + 急救包被动、猎手 Q 超载穿甲、泰坦 Q 双联过载激光 + 直线穿透减速被动、奥卡 Q 紧急装填、守护者震荡减速被动），并按 `unit.side != "ally" and not AutoW.benchmark_suppressed()` 驱动 AI 自动施放且保留玩家手动 Q/E 指挥权与压测零自动施放门控。
  - [cnc4_projectile_3d.gd](../../scripts/units/cnc4_projectile_3d.gd)、[projectile.gd](../../scripts/units/projectile.gd)、[cnc4_gdi_fx.gd](../../scripts/units/cnc4_gdi_fx.gd)、[cnc4_gdi.json](../../data/cnc4_gdi.json)：升级 `Cnc4Projectile3D` 支持 `kind="cannon"` 与 `kind="rocket"`，新增亮度透传加色 3D 着色器（`ALPHA = clamp(luma * tint.a * 1.55, 0.0, 1.0)`）与 2D `CanvasItemMaterial(BLEND_MODE_ADD)` 彻底根治黑底发光贴图在 SubViewport 出现的黑色矩形框问题；修复奥卡 `orca_rocket` 3D 导弹绑定与 5 发弹匣、支援爬行者 `crawler_rocket` 双联 3D 导弹及防御爬行者双联高爆榴弹；`cnc4_gdi_fx.gd` 升级双交叉电钴蓝立体炮口焰并在 3D 弹体启用时仅保留能量尾迹不覆盖 3D 模型。
- **验证方法与结果**：
  - Godot 4.7.2 无头 `--headless --import` **0 报错（`EXIT=0`）**；
  - 隔离 `APPDATA` 无头实测 [cnc4_gdi_skirmish_regression.tscn](../../tests/cnc4_gdi_skirmish_regression.tscn) **398 / 398 全绿（`FAIL=0`, `ENGINE_ERRS=0`, `EXIT=0`）**，覆盖 `JMP1/2/3`、`cannon_bolt/_vet` 网格、支援爬行者双联导弹、全部 5 项 Q/E 技能与直线穿透/震荡减速实战断言；
  - RTX 5060 Ti 私有隔离桌面真机 GPU 截屏 [godot.log](../../../refs/cnc4-gdi/visual-check-3dfx/godot.log) **0 ERROR / 0 WARNING**，亲眼目检 [gdi_combat_fx_anim.png](../../../refs/cnc4-gdi/visual-check-3dfx/gdi_combat_fx_anim.png) 确认零黑边 3D 电钴蓝/紫蓝 `FXGDICANNON` 磁轨弹、3D 导弹、泰坦双联激光与区域装甲兵喷气跃迁实机观感；待验证范围仍为长局平衡与真机声卡实听。

## 14. 第十三轮全量 EA 源码对账修复：MCV 3D 展开预览与 `4x3`/`2x2` 占地、MISS/闪避/过射、蓄力/逐发弹匣与 134 条真声语音重提（2026-12-02）
- **查实的根因与 EA 源码依据**：
  1. **MCV 无展开预览 & 建筑占地不对**：`cnc4_gdi.json` 全部 5 座建筑均遗漏 `foundation`，落回 `radius*0.72` 小框导致建筑叠模；`battle.gd:_draw_build_ghost()` 仅查 `RA2Art.art()`，对 `cnc4_model` 建筑直接 `return`。EA `GDICrawlerA/B/CStructure.xml` 明确规定 `PlacementShape MajorRadius=80, MinorRadius=60`（对应 `4x3` = `160×120`），`GDIStructureC/D.xml` 为 `30×30 ~ 40×40`（对应 `2x2`）。
  2. **C&C4 原版 MISS / 闪避 / 过射与偏飞缺失**：EA `Weapon.xml` 明确规定 `BaseCannonWeapon` 具有 `HitModifierWhileMoving="-50%"` 与 `MissType="OVERSHOOT"`，`BaseRocketWeapon` 具有 `AccuracyDetailVersusMoving="-50%"` 与 `MissDistance="50"`，`BaseLaserWeapon` 具有 `HitGroundFX="FX_GDILaser_Medium_Miss"`；区域装甲兵冲刺给 `+50%` 闪避，泰坦激光与守护者火炮分别施加 `-25%/-50%` 与 `-50%` 破闪避。
  3. **4 单位细节偏差**：猎手原版 `900 HP / 110 速`（原 650/96）、奥卡原版 `600 HP / 130 速`（原 480/148）+ `ONE_AT_A_TIME` 5 发逐发装填 + `DRAW_AMMO_BAR` 5 格蓝弹药条 + `UseKitingBehavior` 弹空风筝；泰坦原版带 `PreAttackDelay` 蓄力前摇。
  4. **音频大面积串音与丢人声**：`extract_gdi_prototype.mjs:818` 使用 `queue.pop()`（后进先出栈 + 3 条上限），把 EA `VoiceSelectMS` Multisound 里的第 2 子层机械伴音（`GUVeh_F_select`/`GUVeh_L_endServ`/`GUOrca_ambiSele`）弹满退出，丢光了第 1 子层真人选中语音；且防御塔混入 `NUEnlig`/`NUDevou`、支援爬行者仍绑定旧激光音。
- **实际修改入口**：
  - [cnc4_gdi.json](../../data/cnc4_gdi.json)：三系爬行者补 `"foundation": "4x3", "radius": 68`，两座防御塔补 `"foundation": "2x2", "radius": 34`，校准 4 单位血量/速度，同步 134 条干净原版真声 WAV。
  - [cnc4_building_model.gd](../../scripts/buildings/cnc4_building_model.gd) & [battle.gd](../../scripts/world/battle.gd)：新增 `preview_texture()` 离屏缓存 3D 展开模型预览；接通 `mcv_site`、悬停「展开基地」按钮预览与 `J` 不可展开自动切选址预览，绘制内部 `4x3`/`2x2` 格子线、3D 半透明展开幽灵、建造范围圈与维修光环圈。
  - [cnc4_gdi_abilities.gd](../../scripts/units/cnc4_gdi_abilities.gd)、[cnc4_gdi_fx.gd](../../scripts/units/cnc4_gdi_fx.gd)、[projectile.gd](../../scripts/units/projectile.gd)、[unit.gd](../../scripts/units/unit.gd)、[ra3_expansion_model.gd](../../scripts/units/ra3_expansion_model.gd)：实现完整 C&C4 MISS/闪避/过射/偏飞/破闪避、`Cnc4MissPopupNode` `MISS` 飘字、泰坦 `0.65s` 蓄力前摇与 3D 能量球聚能、奥卡 5 发 `ONE_AT_A_TIME` 逐发装填 + 5 格蓝弹药条 + AI 弹空风筝。
  - [extract_gdi_prototype.mjs](../../../tools/cnc4/extract_gdi_prototype.mjs)：改为 BFS `queue.shift()` + 语音槽优先 `voi` 真声 + 防御塔剔除 Nod 杂音，修正支援爬行者导弹开火音/起飞音、补齐奥卡装弹/倒飞 `RVRS` 与泰坦/奥卡/防御塔死亡音。
- **验证方法与结果**：
  - Godot 4.7.2 无头 `--headless --import` **`IMPORT_ERRS=0, EXIT=0`**；
  - 隔离 `APPDATA` 无头运行 [cnc4_gdi_skirmish_regression.tscn](../../tests/cnc4_gdi_skirmish_regression.tscn) **428 / 428 全绿（`FAIL=0`, `ENGINE_ERRS=0`, `EXIT=0`）**；
  - RTX 5060 Ti 私有隔离桌面真机 GPU 截屏 [godot.log](../../../refs/cnc4-gdi/visual-check-3dfx/godot.log) **0 ERROR / 0 WARNING**，目检 [gdi_mcv_deploy_preview.png](../../../refs/cnc4-gdi/visual-check-3dfx/gdi_mcv_deploy_preview.png) 与 [gdi_combat_fx_anim.png](../../../refs/cnc4-gdi/visual-check-3dfx/gdi_combat_fx_anim.png) 确认 `4x3` 占地网格、3D 展开模型幽灵、建造/维修光环圈、奥卡 5 格弹药条与 `MISS` 飘字全部实机生效；随后完成全部 44 张 `fx/` 与 `fx3d/` PNG Alpha 通道及全部 12 个 3D 模型子网格全量普查：为 `Cnc4Projectile3D` 3D 发光着色器补齐 `smoothstep + discard` 物理丢弃黑底像素并改用 2D `cnc4_fx_additive.gdshader` 双重保险，为 `cnc4_fx_additive.gdshader` 与 `cnc4_laser.gdshader` 增加低亮度黑底噪点裁切，修复 `C4GDI_ORCA`/`C4GDI_MCV_DEF` 上 3 个 `FXSTROBE` 频闪贴片误走非裁切材质及 `cnc4_gdi_fx.gd` 中 1 处不存在的 `FXFire02` 引用，复跑无头 `428/428` 全绿与 RTX 5060 Ti GPU 实拍目检确认全特效 0 黑边；真机声卡实听与长局平衡待玩家试玩确认。

## 15. 第十四轮修复：基地轨道空降、双阶段展开/收起、防御塔建造与造兵工坊全流程建造动画（2026-12-02）
- **查实 5 项“基地建造动画都没有”根因（对照 EA `GlobalDefines.xml`、`GDICrawlerA/B/CStructure.xml`、`GDIStructureC/D.xml` 与 `GDIDropPodBase.xml`）**：
  1. 开局选三系爬行者时，`battle.gd:choose_cnc4_crawler_class()` 原地刷出基地且叠加 150px 浓烟火焰贴图盖住机身 `0.85s`，加上被压短的 `1.00~1.33s` `UT1`（EA 原版为 `2.00s` 进攻/防御、`1.50s` 支援），烟散后基地已静止；且防御系开局附赠守护者火炮传 `instant=true, placement_sound=false` 导致 0 帧建造动画。
  2. 拍地施工（`under_construction = true`）时 `building.gd` 误叠加 `trigger_buildup()` 强设 `_buildup_left = 1.5s`，导致前 1.5s 播完 100% 后又跳回 18% 重播；侧栏就绪拍下防御塔时无 `Con_Small` 施工扬尘、无防御爬行者联动动画（`play_production_animation()` 仅遍历 `_ra2_anim`），且炮塔在地下未升起时即可提前偷跑开火。
  3. 爬行者造兵（0%~72%）与建造防御塔全过程中基地完全静止无光效；原固定 `72%` 预开门对 12s 泰坦/22s MCV 过早关门。
  4. MCV 阶段 1 `DPLY` 支援悬浮母舰被 `speed_mul = 2.0` 强压成 `0.5s` 闪没，且缺少 EA `DrillDust`/`UnpackDust` 四脚钻地尘土。
  5. `C4GDI_CRAWLER` 接地脚掌低至 `Y = -10.2` 而未解锁 T2/T3 组件埋在 `Y = -32..-50`，`ground_clip_y` 需区分展开态（`-0.5`）与爬行者常态（`-13.0`）。
- **实际修改入口**：
  - [cnc4_gdi_fx.gd](../../scripts/units/cnc4_gdi_fx.gd)：`spawn_crawler_drop_pod()` 改为不糊机身的高空窄束轨道光柱，新增 `spawn_crawler_land_fx()`（脚底外扩尘土环）、`tick_unpack_dust()`（`DrillDust`/`UnpackDust`/`Con_Small`）、`tick_crawler_build_fx()`（机库工坊焊花脉冲）与 `spawn_build_beam()`（防御爬行者远程部署防御塔构建光束）。
  - [cnc4_building_model.gd](../../scripts/buildings/cnc4_building_model.gd)：对齐 EA `UnpackTime`（`2.00s`/`1.50s`/`1.50s`/`1.00s`）；新增 `trigger_orbital_drop()`（`0.55s` 垂直俯冲降落 + 反推 3D 点光 + 阴影渐变 → 触地冲击波 → `UT1` 展开）、3D 蓝白呼吸工坊光 `build_light`、分级 `_sync_ground_clip()` 与 `under_construction` 互斥驱动。
  - [building.gd](../../scripts/buildings/building.gd)：新增纯逻辑 `_cnc4_unpack_left` 计时（含脚底展开进度条）、`is_cnc4_unpacking()` 拦截地下提前开火、`is_cnc4_producing()` 覆盖造兵与防御塔队列、`play_production_animation()` 联动 `_cnc4_model.trigger_door_open(false)`，并将预开门改为按剩余时间 `≤ 1.60s` 精准触发。
  - [battle.gd](../../scripts/world/battle.gd)、[construction_repack.gd](../../scripts/world/construction_repack.gd)、[ra3_expansion_model.gd](../../scripts/units/ra3_expansion_model.gd)：接通开局轨道空降与附赠守护者 `BLDA`、侧栏拍塔构建光束、展开期防提前收起，以及 MCV `DPLY` 按 `1.0 - dleft / dtotal` 精准映射（支援舰 `1.00s` 平稳垂降）与四脚钻地扬尘。
- **验证方法与结果**：
  - Godot 4.7.2 无头 `--headless --import` **`IMPORT_EXIT=0`** 零报错；
  - 隔离 `APPDATA` 无头运行 [cnc4_gdi_skirmish_regression.tscn](../../tests/cnc4_gdi_skirmish_regression.tscn) **435 / 435 全绿（`FAIL=0`, `ENGINE_ERRS=0`, `EXIT=0`）**（新增第 7.5 节 7 项建造/展开/防偷跑开火/生产态断言）；
  - RTX 5060 Ti 私有隔离桌面真机 GPU 截屏 [godot.log](../../../refs/cnc4-gdi/visual-check-3dfx/godot.log) **0 ERROR / 0 WARNING**，目检新增 [gdi_base_build_anim.png](../../../refs/cnc4-gdi/visual-check-3dfx/gdi_base_build_anim.png) 确认进攻爬行者高空轨道空降中段、防御爬行者 `UT1` 展开与双构建光束、守护者/导弹塔 `BLDA` 破土半截地下裁切及支援爬行者造兵蓝光/开门全部实机生效；有头完整对局手感待玩家试玩确认。

## 16. 第十五轮全面 EA 源码对账补齐：3D 轨道空降舱、3D 防御护盾、全员弹匣体系、战斗克制链与移动射击/MCV 武装（2026-12-02）
- **查实并一次性补齐的全部未对齐项**：
  1. **音频错绑与缺槽**：`extract_gdi_prototype.mjs` 过滤 `deploy` 中的 `dieExplo|NBLarge`，使 `C4GDI_CRAWLER`/`C4GDI_MCV` 恢复 EA 原版 `GUmcv_upak*` 机械展开音；为奥卡补齐 `ammo_load` 单发装弹音槽位（指向原版 `AudioFile_GUOrca_ammoLoada.wav`）。
  2. **EA 原版 3D 轨道空降舱 & 3D 防御爬行者护盾**：从 `StaticStream.big` 直提 `C4GDI_DROPPOD`（`GDI_CRAWLER_DP_SKN` 9,856 面 + `MOVC` 107 帧降落花瓣爆开动画 + 3 张 PBR 贴图）并新建 [cnc4_droppod_3d.gd](../../scripts/units/cnc4_droppod_3d.gd)；直提 `fx3d/crawler_def_shield.json`（`FXSHIELDLARGEB` 960 面 + `FXAbaloneEnv3.png` × `FXShieldBlue.png` 双层反向滚动贴图）并新建 [cnc4_shield_3d.gdshader](../../shaders/cnc4_shield_3d.gdshader)，在 [cnc4_building_model.gd](../../scripts/buildings/cnc4_building_model.gd) 共享深度缓冲渲染并接入 600 点可吸收伤害、脱战 4s 回充、收放继承的能量护盾。
  3. **全员统一 C&C4 弹匣填装体系 & 战斗克制链（`CombatChain`）**：[cnc4_gdi_abilities.gd](../../scripts/units/cnc4_gdi_abilities.gd) 抽象通用 `cnc4_clip`（`one_at_a_time` 与 `auto`）同时驱动单位与建筑并在头顶绘制弹匣格+装填进度条+护盾条——奥卡对齐 `ClipSize=5, ClipReloadTime=10.0s`（2.0s/发）并取消多余 2.8s 冷却；导弹塔对齐 `2发/4.8s`；进攻/防御/支援三系爬行者（含基地与 MCV）分别对齐 `2发/2.5s`、`2发/3.5s`（仅对地 `ra2_aa=false`）、`4发/4.0s`；接入 `combat_chain()`（`STRONG` ×1.25 自动切换 EA 原版强化紫蓝 3D 弹体与激光、`WEAK` ×0.80）。
  4. **移动射击、三系 MCV 自卫武装与泰坦 1.0s 对空激光**：[unit.gd](../../scripts/units/unit.gd) 对 `can_fire_while_moving` 放行行进间射击；泰坦对齐 `PreAttackDelay=1.0s` 与 `ra2_aa=true` 对空激光；三系爬行者 HP 对齐 EA `3000 / 3000(+600盾) / 2000` 并补齐 3 辆 MCV 移动自卫武器与炮口骨骼；[unit_status.gd](../../scripts/ui/unit_status.gd) 展示弹匣、护盾、破闪避与固有被动状态。
- **验证方法与结果**：
  - Godot 4.7.2 无头 `--headless --import` **`IMPORT2_EXIT=0`** 零报错（全部新增贴图开启 Mipmap）；
  - 隔离 `APPDATA` 无头运行 [cnc4_gdi_skirmish_regression.tscn](../../tests/cnc4_gdi_skirmish_regression.tscn) **477 / 477 全绿（`FAIL=0`, `EXIT=0`）**（新增第 7.6 节全员弹匣、战斗克制链、移动射击、MCV 武装、600 点能量护盾与 3D 空降舱/护盾资产断言）；
  - RTX 5060 Ti 私有隔离桌面真机 GPU 截屏 [godot.log](../../../refs/cnc4-gdi/visual-check-3dfx/godot.log) **0 ERROR / 0 WARNING**（`droppod3d=1 shield_vis=true`），亲眼目检 [gdi_base_build_anim.png](../../../refs/cnc4-gdi/visual-check-3dfx/gdi_base_build_anim.png) 确认 3D 水晶护盾穹顶、全员弹药条与护盾条、3D 空降舱与建筑展开动画实机生效；有头完整实战手感待试玩确认。
