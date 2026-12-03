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

## 17. 第十六轮骨骼动画抽搐根因排查与对标 RA3 平滑重构（2026-12-03）
- **查实的 6 大实锤抽搐根源**（对比 RA3 原生移植管线 [ra3_reaper_pose.gd](../../scripts/units/ra3_reaper_pose.gd) / [ra3_unit_model.gd](../../scripts/units/ra3_unit_model.gd) 与 C&C4 专属分支）：
  1. **15Hz 物理 vs 30Hz 采样下的瞬时乘法跳帧（最严重）**：[ra3_expansion_model.gd](../../scripts/units/ra3_expansion_model.gd) 原先用 `frame = fposmod(clip_time * fps * speed_mul, total_frames)` 且 `speed_mul` 取自单帧 `_cnc4_move_dist / step`，导致偶数渲染帧 `_cnc4_move_dist=0`（`speed_mul=1.0`）、奇数帧 `speed_mul=1.85`，`frame` 每 33ms 瞬移十几帧。改为基于原生秒速度的平滑单调积分 `clip_time += step * _cnc4_clip_speed`。
  2. **15Hz 角度差分导致每 33ms 疯狂横跳 `TRNL/TRNR`**：原先用单帧 `angle_difference(_cnc4_last_angle, actor.hull_angle) > 0.04` 切转向 clip，导致转向时每 1/30 秒在 `TRNL/TRNR` 与 `MOVA/BIDA` 间反复重置 `clip_time=0` 并重启 blend，同时导致猎手前轮高频哆嗦。改为跨真实物理步间隔计算低通滤波角速度 `_cnc4_ang_vel` + 进出迟滞与保持计时器（`_cnc4_stop_hold=0.14s`、`_cnc4_turn_hold=0.22s`），并在 60FPS `hull_angle` 变化时立即同步 `sync_pose()`。
  3. **炮塔/车轮/后坐力污染 blend 起点导致切动作双倍甩头**：单位 `_cnc4_capture_blend_from` 与建筑 [cnc4_building_model.gd](../../scripts/buildings/cnc4_building_model.gd) `_switch_clip` 原先直接从已叠加 `turret_bones` 的 `rig` 抓起点，下一帧混合完又再乘一次 `yaw`；同时过滤了 `T3_CANNONBULK -> turret02` 父子嵌套双倍旋转。现统一对齐 `ra3_reaper_pose.gd` 的 `clip_poses` 模式，在叠加炮塔/后坐力/车轮前缓存纯动画骨骼姿态（`_cnc4_anim_pos`/`_cnc4_anim_rot`、`_anim_pos`/`_anim_rot`），切 clip 仅混合纯动画姿态。
  4. **建筑开火瞬间硬瞬移 `_turret_angle`**：`Cnc4BuildingModel.trigger_fire()` 原先直接覆盖 `_turret_angle = desired`，导致开火瞬间硬甩头（无头实测 `C4GDI_GUARDIAN` 达 `79.2°`、`C4GDI_CRAWLER` 达 `20.5°`）；改为仅首次未瞄准时初始化，其余统一由 `_process` 平滑 `lerp_angle` 追踪，同时支持连射平滑重播 `ATKA` 且 `trigger_door_open()` 不再清空 `_clip_name=""` 破坏过渡。
  5. **`ATKA` 开火动画被 `0.52s` 腰斩并打断移动射击**：改为在 [cnc4_gdi_fx.gd](../../scripts/units/cnc4_gdi_fx.gd) 发射 `cnc4_fire_seq` 脉冲 + 独立 `cnc4_muzzle_flash=0.22s`，站定时播完整 `ATKA`、移动射击时保持 `RUNA`/`MOVA`（由炮塔/后坐力/火光表现开火）。
  6. **循环动画末帧停顿顿挫**：循环帧号由 `fposmod(t * fps, total_frames)` 改为 `fposmod(t * fps, maxf(1.0, total_frames - 1.0))`，消除 `[N-1, N)` 末帧停顿跳变。
- **验证方法与结果**：
  - [cnc4_gdi_skirmish_regression.gd](../../tests/cnc4_gdi_skirmish_regression.gd) 新增第 7.7 节模拟 15Hz 物理 + 30Hz 渲染交替的 120 帧连续性测试，覆盖全部 **7 个 C&C4 单位**（泰坦/装甲兵/猎手/奥卡/三系 MCV）与 **3 个炮塔建筑**（守护者/进攻与防御爬行者）：**10 / 10 项动画防抽搐断言全绿（单位 `switches=0..3, maxTurretJump <= 3.4°`、建筑 `maxTurretJump = 0.0°`、`ENGINE_ERRS=0`）**；另注本轮测试时同仓库并行会话同步修改了 `BattleClock.native_seconds_clock` 导致 8 项旧固定时间步功能断言受其时钟倍速变更影响（非本轮动画改动引入）；有头实机动画观感待玩家试玩复验。

## 18. 第十七轮 EA 原版 1:1 机制深度对账修复：方向性护甲、Armor.xml 5×5 克制链、防御爬行者 BLAST 溅射、奥卡风筝与泰坦防空穿透（2026-12-03）
- **通过脚本全量比对 `refs/ea-modding-support/Tiberian Twilight/Xml/` 查实并修复的全部非 1:1 差异**：
  1. **方向性护甲（Directional Armor：`SideDamageScalar=125%` / `RearDamageScalar=150%`）**：[cnc4_gdi.json](../../data/cnc4_gdi.json) 为全部 12 对象补齐精确 `cnc4_armor` 与 `cnc4_directional_armor`（猎手/泰坦 `MediumGroundArmor`、奥卡 `MediumAirArmor`、三系 MCV `AssaultArmor` 开启方向性；步兵/展开基地/防御塔保持全向 100%）；[cnc4_gdi_abilities.gd](../../scripts/units/cnc4_gdi_abilities.gd) 新增 `directional_armor_zone()` / `apply_directional_armor()`（正面 `≤45°` 1.00×、侧面 `45°..135°` 1.25×、背面 `≥135°` 1.50× 并弹 `背击 ×1.5` 提示）接入 [unit.gd](../../scripts/units/unit.gd) `receive_hit()`。
  2. **EA `GlobalData/Armor.xml` 精确 5×5 `CombatChain` 护甲克制链**：纠正猎手/泰坦（`medium_ground`）与奥卡（`medium_air`）护甲分类，`combat_chain()`/`combat_chain_mult()` 严格对照 `Armor.xml`（`GUN` 克轻甲、`CANNON` 克中甲地面、`ROCKET` 克中甲空军、`LASER` 克重甲含 `HeavyStructureArmor`、`BLAST` 克建筑/强化甲；强克 1.35× 切原版紫蓝特效，受阻 0.75×/0.50×）。
  3. **溅射与移速 1:1 对齐**：防御爬行者基地与 MCV 补齐 EA `GDICrawlerAStructureWeaponWarhead` 的 `BLAST` `splash = 100`；导弹防御塔补齐 `splash = 22` 与 `pre_attack_delay = 0.1s`；三系 MCV 补齐顶层精确 EA 移速 `70 / 60 / 80`。
  4. **奥卡 `UseKitingBehavior` 完整风筝状态机**：AI 奥卡残弹 `≤ 10%`（0 发）停火拉开风筝（`HoldFireWhileKiting="true"` 拦截偷射），直至逐发装填恢复 `≥ 50%`（≥3 发）再解除风筝返场接战。
  5. **泰坦激光升级态 1:1 参数与防空穿透**：`on_titan_laser_fire()` 对齐 `AttributeModifier_GDIVehicleAELaserSlowdown[_Upgraded]`（基础 `2.0s / 25%` 减速 / `-25%` 闪避；双联/精锐 `3.0s / 40%` 减速 / `-50%` 闪避）并按主目标空/地同层直线穿透；[unit_status.gd](../../scripts/ui/unit_status.gd) 同步展示 C&C4 精确护甲与侧背脆弱/风筝补弹状态（修复严格类型推断警告）。
  6. **EA `Locomotor.xml` 转向率、三系爬行者 300px 维修光环、残血提速、5s 跃迁、奥卡动态压坡与防御塔升级甲/动画**：按 `TurnTimeSeconds` 对齐全部机动单位 `rot`/`accel_time`（猎手 `257`、泰坦 `180`、奥卡 `225`、进攻/防御 MCV `72`、支援 MCV `90`）；按 `BaseCrawlerStructure.xml` 为进攻爬行者补齐 `300px` 维修光环并统一防御爬行者半径至 `300px`；为移动爬行者实现 `MaxSpeedDamaged=120%`（HP≤50% 触发 `+20%` 残血撤退加速并在状态栏展示）；区域装甲兵 E「喷气跃迁」CD 对齐 EA `ReloadTime=5s`；为奥卡在 [ra3_expansion_model.gd](../../scripts/units/ra3_expansion_model.gd) 实现 `ForwardVelocityPitchFactor / LateralVelocityRollFactor` 3D 动态飞行前倾俯冲与转弯压坡滚转；为守护者/导弹塔接入 `is_structure_upgraded()` 切换 `ReinforcedArmor`（对激光等 50% 减伤）并启用导弹塔已提取的 `AIDU` 升级待机动画。
- **验证方法与结果**：
  - 隔离 `APPDATA` 无头运行扩充版 [cnc4_gdi_skirmish_regression.tscn](../../tests/cnc4_gdi_skirmish_regression.tscn)（新增第 7.8–7.9 节全量断言）：**`PASS=532 FAIL=0 ENGINE_ERRS=0 EXIT=0`**；有头实机绕后背击手感、高转向微操手感、奥卡压坡与风筝走位待试玩确认。

## 19. 第十八轮轨道空降下落动画升级为全画幅真 3D 渲染（2026-12-03）
- **查实的旧下落动画诡异根因**：
  1. 原版 `GDI_CRAWLER_DP_MOVC`（107 帧）本身包含 `Base/top` 从 `Z=1427.5 → 0.1` 的真实 3D 轨道俯冲与帧 `58..106` 顶盖 `Z=0 → 607.2` 火箭升空轨迹，但旧 `Cnc4DropPod3D` 相机视口仅 `280×280`（`cam.size=186`），导致下落全程被相机裁出画幅外到第 27 帧突然闪现，且 `_draw()` 又强行叠加了 2D `drop_lift = 260px` 假平移；
  2. 旧 `Cnc4BuildingModel.draw_on()` 在 `_drop_left > 0` 期间另用 2D `drop_lift = 240px` 把裸体爬行者建筑本尊挂在空降舱外一起飘落，产生双影错位穿帮。
- **全真 3D 重构方案**：
  - [cnc4_droppod_3d.gd](../../scripts/units/cnc4_droppod_3d.gd)：升级为竖向全景 `512×1024`（逻辑 `360×720`、`MSAA_4X`、`POD_SCALE=0.68`）真 3D `SubViewport`，正交相机严格对齐铁潮 `-30°` 等距角并锚定地面于下方 20% 留出 450+ 3D 单位高空纵深，**彻底移除 2D `drop_lift` 假位移**；完整驱动 EA 原版三段 3D 演出（`0.00..0.65s` `MOVC f14..f28` 真 3D 俯冲砸地 → `f28..f58` 底座 40+ 金属花瓣四散炸开 → `f58..f106` 顶盖旋转加速冲天飞离），并在原版 `FXExhaust01/02/03` 三根喷口骨骼挂接带白炽核心+橘红流动渐隐着色器的 **3 根真 3D 发光等离子反推尾焰锥** + 实时 3D 橙红反推点光源与高空烟尾。
  - [cnc4_building_model.gd](../../scripts/buildings/cnc4_building_model.gd) & [building.gd](../../scripts/buildings/building.gd) & [cnc4_gdi_fx.gd](../../scripts/units/cnc4_gdi_fx.gd)：同步空降落定时长为 `Cnc4DropPod3D.DROP_SECONDS = 0.65s`；下落期彻底隐藏裸体爬行者（仅绘逐渐收紧加深的着陆圆影与细导引光束），触地瞬间现身并无缝接 `UT1` 展墙升塔。
- **验证方法与结果**：
  - 隔离 `APPDATA` 无头运行 [cnc4_gdi_skirmish_regression.tscn](../../tests/cnc4_gdi_skirmish_regression.tscn) **`CNC4_GDI_DONE errors=0`** 全绿；
  - RTX 5060 Ti 私有隔离桌面真机 GPU 实拍 [gdi_base_build_anim.png](../../../refs/cnc4-gdi/visual-check-3dfx/gdi_base_build_anim.png)，[godot.log](../../../refs/cnc4-gdi/visual-check-3dfx/godot.log) **0 ERROR / 0 WARNING**，目检确认高空真 3D 空降舱俯冲 + 3 股白炽橘红等离子反推尾焰、地面紧实投影与另一艘触地开瓣后旋转冲天飞离的顶盖全部实机生效；有头实机完整空降节奏待试玩确认。

## 19. 第十八轮校准：C&C4 特效统一缩放、3D 特效动态超采样与基地/防御塔 4 朝向格子对齐摆放（2026-12-03）
- **原图/源码依据与查实问题**：
  1. **特效无统一缩放且整体偏大**：`cnc4_gdi_fx.gd` 所有 2D 激光宽度与粒子尺寸均为偏大手拍常数；`cnc4_projectile_3d.gd` 中 `rocket_medium`（原始范围 `X: -25.5..+5.4`）被误放大 `1.65` 导致尾部 `-42.1` 超出正交相机半宽 `21.3` 被截断一半，`cannon_bolt` 宽达 `32~40px` 快与车身同宽；`cnc4_droppod_3d.gd` 使用 `cam.size = FRAME_SIZE / 1.4` 偏离全仓 `/ 1.5` 比例；防御爬行者 3D 护盾 `scale=(0.38, 0.34, 0.38)` 偏矮露顶；三大 3D 特效均未接入 `Ra3FxResolution` 动态超采样。
  2. **基地与防御塔写死单一斜角**：`cnc4_building_model.gd` 写死 `_world_angle = -PI * 0.25`（与 `4x3` 等距网格斜偏 45°），展开/收起未继承朝向，无旋转预览交互；核对 EA `BaseCrawlerStructure.xml` 确认出兵口 `NaturalRallyPoint=(140, 0, 0)` 位于局部 `+X`。
- **实际修改入口**：
  - **统一特效缩放与动态超采样**：[cnc4_gdi_fx.gd](../../scripts/units/cnc4_gdi_fx.gd) 新增 `FX_SCALE=0.68`、`LASER_WIDTH_SCALE=0.68`、`PROJECTILE_FX_SCALE=0.72` 与激光收尾渐细；[cnc4_projectile_3d.gd](../../scripts/units/cnc4_projectile_3d.gd) 收敛三档加农弹（`0.42/0.58/0.74`）、居中修正导弹（`ROCKET_CENTER_OFFSET=Vector3(10,0,0)`, `ROCKET_SCALE=0.82`）并按 `sc` 动态计算画框；[cnc4_wreck_3d.gd](../../scripts/units/cnc4_wreck_3d.gd)（`WRECK_SCALE=0.78`）与 [cnc4_droppod_3d.gd](../../scripts/units/cnc4_droppod_3d.gd)（`POD_SCALE=0.76`, `cam.size = FRAME_SIZE.y / 1.5`）统一比例；三大 3D 特效全部接入 `Ra3FxResolution.update()` 动态升采样；[cnc4_building_model.gd](../../scripts/buildings/cnc4_building_model.gd) 护盾调整为 `Vector3(0.50, 0.44, 0.46)`、`Y=12.0`，[cnc4_gdi.json](../../data/cnc4_gdi.json) / [generate_gdi_pack.mjs](../../../tools/cnc4/generate_gdi_pack.mjs) 将防御爬行者 `cnc4_frame_size` 扩至 `296` 防护盾裁边。
  - **4 朝向格子对齐摆放与全链路兼容**：[cnc4_building_model.gd](../../scripts/buildings/cnc4_building_model.gd) 定义 4 向常量（`0=+X 东北 4x3`, `1=+Y 东南 3x4 默认`, `2=-X 西南 4x3`, `3=-Y 西北 3x4`）与 4 向缓存 `preview_texture()`（`cam.size = fsize / 1.5`）；[building.gd](../../scripts/buildings/building.gd) 新增 `foundation_cells_for_data()`、`set_cnc4_facing()`、`cnc4_exit_dir()` 与正面出兵口方向排序（非 `cnc4_model` 传统建筑 0 影响）；[battle.gd](../../scripts/world/battle.gd)、[hud.gd](../../scripts/ui/hud.gd)、[construction_repack.gd](../../scripts/world/construction_repack.gd)、[construction_transition.gd](../../scripts/world/construction_transition.gd)、[unit.gd](../../scripts/units/unit.gd) 与 [battle_snapshot.gd](../../scripts/save/battle_snapshot.gd) 接通选址/放塔 `R`/`Shift+R` 旋转预览、青色正面方向箭头、`build_spot_ok()` 旋转占地校验、MCV 展开/收起朝向继承与存读档持久化。
- **验证方法与结果**：
  - Godot 4.7.2 无头 `--headless --import` **`IMPORT_EXIT=0`** 零报错；
  - 隔离 `APPDATA` 无头运行扩充版 [cnc4_gdi_skirmish_regression.tscn](../../tests/cnc4_gdi_skirmish_regression.tscn)（新增特效缩放、4 向 `4x3 ↔ 3x4` 占地/碰撞/正面出兵/收起继承及传统 RA2 建筑兼容断言）：**`PASS=525 FAIL=0 ENGINE_ERRS=0 EXIT=0`**；
  - RTX 5060 Ti 私有隔离桌面真机 GPU 实拍 [godot.log](../../../refs/cnc4-gdi/visual-check-scale-facing/godot.log) **0 ERROR / 0 WARNING**，目检 [gdi_combat_fx_anim.png](../../../refs/cnc4-gdi/visual-check-scale-facing/gdi_combat_fx_anim.png)、[gdi_mcv_deploy_preview.png](../../../refs/cnc4-gdi/visual-check-scale-facing/gdi_mcv_deploy_preview.png) 与 [gdi_base_build_anim.png](../../../refs/cnc4-gdi/visual-check-scale-facing/gdi_base_build_anim.png) 确认收紧后的战斗特效与空降舱、完整罩住车顶的防御护盾与 4 朝向网格对齐摆放全部实机生效；有头交互按 `R` 旋转手感待玩家试玩确认。

## 20. 第十九轮修复：C&C4 爬行者车辆出厂行为异常修复（接入 `ProductionExit` 大门驶出、对齐朝向、门洞防重置与消除泰坦滑冰）（2026-12-03）
- **原图/EA 源码依据与查实根因**：
  - 对照 EA `BaseCrawlerStructure.xml`（`QueueProductionExitUpdate`：`UnitCreatePoint=(-3,0,0)`、`NaturalRallyPoint=(+140,0,0)`、`ExitDelaySeconds=1s`）与实测 `skin.json`/`animations.json`（三系爬行者机库大门均位于局部 `+X`），查实此前 5 项出厂怪异根因：
    1. `ProductionExit.supported()` 与 `has_door_rollout()` 未注册 `C4GDI_CRAWLER` / `C4GDI_CRAWLER_DEF` / `C4GDI_CRAWLER_SUP`，导致所有 C&C4 单位回退至遗留 `_spawn_point()` 在建筑外 120~140px 空地直接瞬移刷新，不从机库大门驶出；
    2. 因 `ProductionExit.supported()` 为 `false`，`battle.gd:1410` 跳过初始朝向赋值，新造车辆默认锁死 `0°`（东北 `+X`）横着/背着门出来；
    3. 因 `ProductionExit.supported()` 为 `false`，`battle.gd:1460` 跳过无手动集结点时的 `ProductionExit.assembly()` 自动疏散，首车停在生成点堵门，后续车辆绕到侧面甚至背面刷出；
    4. `cnc4_building_model.gd:606` 在提前开门中段（`_door_stage == 1`）遇到完工触发 `trigger_door_open(false)` 时将 `BLDA` 重置回第 0 帧重新关门再开，且未在车辆驶出期间保持 `UT1_DOPN` 全开；
    5. `ra3_expansion_model.gd:619` 的 `interrupt_by_move` 漏掉泰坦 `BLDA`（3.53s 原地蹲起）与奥卡 `TKFA`（3.03s），导致泰坦出门前进时锁死半蹲姿势滑冰 3.5 秒；另查实 `building.gd:set_cnc4_facing()` 修改 `_fp_poly` 时未同步刷新 `battle.path_service` 静态障碍导致运行期改向后碰撞自检把自身旧 AABB 误判为外部障碍。
- **实际修改入口**：
  - [production_exit.gd](../../scripts/buildings/production_exit.gd)：新增 `is_cnc4_crawler()` / `_has_door_port()`，在不影响 RA2 SHP `has_door_overlay()` 的前提下将三系爬行者接入 `supported()`、`has_door_rollout()`、`door_origin()`（机库门洞内 `+18px`）、`direction()`（对齐 `cnc4_exit_dir()`）、`origin()`（空军改由机库上方 `+24px` 起飞）、`start_rollout()`（同步 `_hull_prev`/`_turret_prev`）、`tick_rollout()`（`ramp` 期间调用 `hold_door_open()`）与 `_exit_cache()`（记录 `cnc4_facing`）。
  - [battle.gd](../../scripts/world/battle.gd)：出厂对齐 `u._hull_prev`/`u._turret_prev`；`start_rollout` 与 `_update_depth_order` 按门朝向相对等距深度轴 `axis` 的前后关系分级 `z_index`（正面东南/西南门 `+1`，背面东北/西北门 `-1` 防穿屋顶）。
  - [building.gd](../../scripts/buildings/building.gd)：`set_cnc4_facing()` 朝向变化时同步调用 `battle._refresh_pathing()` 刷新导航障碍。
  - [cnc4_building_model.gd](../../scripts/buildings/cnc4_building_model.gd)：`trigger_door_open(false)` 在 `_door_stage == 1` 时不再重置 `BLDA`，新增 `hold_door_open()` 维持 `UT1_DOPN` 直至车辆驶出。
  - [ra3_expansion_model.gd](../../scripts/units/ra3_expansion_model.gd)：`interrupt_by_move` 补齐 `BLDA` 与 `TKFA`，消除泰坦/奥卡出厂移动滑冰。
  - [cnc4_gdi_skirmish_regression.gd](../../tests/cnc4_gdi_skirmish_regression.gd)：为第 4 节连续出厂补齐门洞 rollout 推进，并新增第 7.9 节全套 C&C4 爬行者 `ProductionExit` 大门驶出、4 朝向刷新、自动疏散与奥卡机库上方起飞断言。
- **验证方法与结果**：
  - Godot 4.7.2 无头隔离存档 `--import` 0 报错；
  - 隔离 `APPDATA` 无头实测扩充版 [cnc4_gdi_skirmish_regression.tscn](../../tests/cnc4_gdi_skirmish_regression.tscn)：**`PASS=548 FAIL=0 ERR_LINES=0 errors=0`**；
  - 待验证范围：有头实机 4 朝向爬行者出车、背门遮挡与大门开合节奏待玩家试玩确认。

## 21. 第二十轮扩展：C&C4 局内自由切换三系爬行者、15 秒损毁重构与 T1→T2→T3 科技升级变形体系（2026-12-03）
- **EA 源码与资产依据**：
  - 对照 EA `GlobalData/upgrade.xml`（`Upgrade_Tech_Up_Rank1/2`，`Type="PLAYER"` 全局继承、`Button_UpgradeGDITechTier1/2/3`、`GDI_Generic_VehicleUpgrade`）与 `GDICrawlerA/B/CStructure.xml` / `GDICrawlerA/B/CCommonModules.xml` / `GDIVehicleAE.xml`；
  - 扩充 [extract_gdi_prototype.mjs](../../../tools/cnc4/extract_gdi_prototype.mjs) 补提三系爬行者基地/MCV 的独立 `TECH2`/`TECH3` 3D 子网格、泰坦 `GUVEHICLEAE_UPG` 第二门激光副炮与 `BEFOREUPGRADE` 盖板、守护者/导弹塔 `_UPG` 强化装甲套件、全部 T2/T3 骨骼变形/待机/开门动画（`UT1-UT2`/`UT2-UT3`/`UT2`/`UT3`/`UT2_IDLA`/`UT3_IDLA`/`T2_BLDA`/`T3_BLDA`/`UT2_DOPN`/`UT3_DOPN`/`DPLY_T2`）、原版 3 张科技徽章 PNG（`assets/cnc4/gdi/ui/tech_t1..3.png`）与 `CNC4_TECH_UPGRADE` 升级音效（增量合入 `data/cnc4_gdi.json` 的 `sounds`）。
- **实际修改入口**：
  - [cnc4_progression.gd](../../scripts/rules/cnc4_progression.gd)（新建）：统一管理 Player-Wide 科技等级（`T1/T2/T3`，存于 `battle.allied_state["cnc4_prog"]` 天然兼容存读档）、壁钟分期扣款研发/右键暂停/再右取消全额退费、全员建筑/单位属性增益（补给 `+120→+155→+195/2s`、防御护盾 `600→1000→1400`、进攻/防御爬行者 T3 防空、泰坦 T2 双联激光、全 GDI 单位伤害 `+12%/+25%` / 装填 `+15%/+30%` / T3 生命 `+15%` / 技能冷却 `-20%`）、20s 换系冷却与 15s 损毁轨道重构倒计时；统一通过 `world_of(actor)` 兼容 `Building` 与 `Unit`。
  - [cnc4_crawler_panel.gd](../../scripts/ui/cnc4_crawler_panel.gd)（新建）、[cnc4_crawler_selector.gd](../../scripts/ui/cnc4_crawler_selector.gd)、[hud.gd](../../scripts/ui/hud.gd)、[battle_screen.gd](../../scripts/screens/battle_screen.gd)、[events.gd](../../scripts/autoload/events.gd)：爬行者基地与移动 MCV 选中面板统一挂载科技升级按钮（原版图标 + `资金 $1500 · 12s` / `资金 $2500 · 18s`）与「自由切换职业（进攻/防御/支援）· 免费」按钮；三系选择面板支持 `opening`/`switch`/`respawn` 三模式、`[当前职业]` 标示与 `Esc` 取消。
  - [battle.gd](../../scripts/world/battle.gd)、[building.gd](../../scripts/buildings/building.gd)、[unit.gd](../../scripts/units/unit.gd)、[battle_snapshot.gd](../../scripts/save/battle_snapshot.gd)、[house_ai.gd](../../scripts/world/house_ai.gd)：接入 `request_cnc4_class_switch()` / `cancel_cnc4_class_switch()` / `notify_cnc4_crawler_destroyed()` / `_on_cnc4_respawn_ready()`、`has_gdi_crawler()` 补齐 `is_queued_for_deletion()` 与 `hp > 0` 防护、`production_prereqs_ok()` 校验 `tech_level <= cnc4_tech_tier`、读档同步视觉、电脑 GDI AI 自动升 T2/T3。
  - [cnc4_building_model.gd](../../scripts/buildings/cnc4_building_model.gd)、[ra3_expansion_model.gd](../../scripts/units/ra3_expansion_model.gd)、[cnc4_gdi_abilities.gd](../../scripts/units/cnc4_gdi_abilities.gd)、[cnc4_gdi_fx.gd](../../scripts/units/cnc4_gdi_fx.gd)：实现 T1/T2/T3 子网格实时显隐、`UT1-UT2`/`UT2-UT3` 升塔变形、`UT2`/`UT3`/`T2_BLDA`/`T3_BLDA`/`UT2_IDLA`/`UT3_IDLA`/`DPLY_T2` 动画衔接与泰坦 T2 双炮后坐/双束发射。
- **验证方法与结果**：
  - Godot 4.7.2 无头隔离存档 `--import` **`ERR_LINES=0`** 零报错；
  - 隔离 `APPDATA` 无头实测扩充版 [cnc4_gdi_skirmish_regression.tscn](../../tests/cnc4_gdi_skirmish_regression.tscn)（新增第 7.10 节全套 T2/T3 网格动画图标音效、HUD 面板文案、右键取消退费、T2/T3 增益、局内自由换系退费/继承/冷却与损毁 15s 重构倒计时断言）：**`PASS=585 FAIL=0 ERR_LINES=0 errors=0`**；
  - 待验证范围：有头实机 T2/T3 爬行者升塔变形、泰坦副炮显隐、局内换系弹窗交互及后续新增 T2/T3 专属单位待试玩与后续迭代确认。


## 21. 第二十轮校对：C&C4 GDI 模型材质精细度、冷钢光照质感、动态点光源与通透 3D 护盾重构（2026-12-03）
- **原图/EA 官方源码校对与查实根因**：
  - 核对 EA 官方 `CNC4_Object_GDI.fx`、`CNC4_Object_GDI_Infantry.fx`、`Objects.fxh`、`DeferredLighting.fx`、`LightingSettings.xml` 与 `StaticStream.big` 原始资产后，先确认模型面数与贴图分辨率并非低模糊图（爬行者 `1024×1024` / 2,653 面，泰坦/猎手/奥卡/守护者/导弹塔均 `512×512` / 976–1,858 面，与本仓 RA3 未来坦克/天启坦克同级，且法线切线手性与漫反射梯度实测完全一致）。
  - 真正导致实机观感「质感发糊、颜色泡茶发黄、暗部发泥、缺乏金属立体感、护盾白成一团」的 **6 项渲染管线硬伤** 实锤如下：
    1. **金属高光与环境反射几乎失效**：PIL 全量统计查实 C&C4 `_SPM.png` 的 `SpecMap.g` 在猎手/守护者/空降舱上 `100%` 为 `0`、在爬行者上均值 `0.000`（仅座舱玻璃非零），`SpecMap.r` 覆盖 30–49% 装甲但均值仅 `20–47/255`；旧 `cnc4_object_gdi.gdshader` 仅用极窄 `pow(N·H, 50)` 且未给金属面接入天光/HDR 环境反射，导致 95% 装甲只剩干瘪 Lambert 漫反射；且 `SpecMap.g` 误写 `env_col.xyx` 把冷蓝天光强行染黄；
    2. **线性蓝通道双重削减与暗部压死**：旧 Shader 在暖黄日光下又在线性空间硬乘 `FACTION_TINT=(1.0, 0.956, 0.752)`（砍掉 25% 蓝通道），且 `ambient_light * 0.15` 无半球冷天光补暗，导致背光面与装甲缝全糊成暗黄泥巴，补光也被砍到 `0.85/0.65` 偏离 `DeferredLighting.fx` 全功率三向光；
    3. **等距斜视角 Mipmap 过糊 + `SubViewport` 被降分辨率**：Shader 采样未带负 LOD 偏移，30° 俯视斜甲自动跳 Mip 1–2 糊平铆钉与刻线；`ra3_expansion_model.gd` 在屏时误走父类下限 `384` 把 `512` 悄悄降回 `384×384`，`cnc4_building_model.gd` 硬死 `512×512`；
    4. **全员 C&C4 单位未开自阴影 + 建筑阴影包围过松**：`ra3_expansion_model.gd` 的 C&C4 单位 `sun.shadow_enabled` 为 `false`，建筑 `directional_shadow_max_distance=260` 浪费 70% 阴影贴图精度；
    5. **`void light()` 吞掉全部 `OmniLight3D` 动态点光源**：旧 Shader 仅处理主太阳方向光，炮口闪光、受损火光、建造工坊蓝光、泰坦蓄能光与空降舱三引擎烈焰全部被丢弃，一丁点都没照到装甲上；
    6. **防御爬行者 3D 能量护盾过曝惨白**：`cnc4_shield_3d.gdshader` 正面基础填充过高导致 `blend_add` 叠加后全白过曝，把内部防御爬行者模型完全盖死。
- **实际修改入口**：
  - [cnc4_object_gdi.gdshader](../../shaders/cnc4_object_gdi.gdshader)：对漫反射/法线/SPM 采样引入 `-0.65` 负 LOD 偏移与 `BumpScale = 1.85` 还原铆钉与装甲接缝锐度；对齐 `DeferredLighting.fx` 三向全功率光照并加入半球冷蓝天光/暖地反弹环境光；校准线性色调至 `(1.0, 0.985, 0.915)` 消除泡茶发黄；在 `SpecMap.r` 接入双瓣金属高光（锐利 50 + 宽金属 16）+ 光照空间 HDR 金属立方体 `metal_env_map`（`EVDefault.dds`）+ `GDI_ENV_cube.dds` 冷天光菲涅尔反射，修复 `SpecMap.g` 座舱玻璃 `.rgb` 完整冷蓝反射，加入平滑高光肩部压缩；在 `void light()` 补齐 `!LIGHT_IS_DIRECTIONAL` 分支，完整接通全部 3D `OmniLight3D` 漫反射与法线高光。
  - [cnc4_shield_3d.gdshader](../../shaders/cnc4_shield_3d.gdshader)：压低正面中心不透明度（~4% 清透淡蓝光网）同时保留锐利冰蓝 Fresnel 边缘罩与受击闪光，彻底消除白花花遮盖爬行者本体的过曝问题。
  - [cnc4_building_model.gd](../../scripts/buildings/cnc4_building_model.gd)、[ra3_expansion_model.gd](../../scripts/units/ra3_expansion_model.gd)、[cnc4_droppod_3d.gd](../../scripts/units/cnc4_droppod_3d.gd)：绑定 `metal_env_map = EVDefault.dds`；建筑基线分辨率升至 `640..1024`（离屏 `256`、预览 `384×384 MSAA_4X`）、单位新增 `_update_cnc4_resolution()` 维持在屏 `512..1024` 不再被降回 `384`；收紧建筑阴影距离至 `175`（`bias=0.012, normal_bias=1.15, blur=0.65`），并为 C&C4 全部单位（`125`）与空降舱（`420`）正式开启高质量正交自阴影。
  - [cnc4_gdi_material_showcase.gd](../../tests/cnc4_gdi_material_showcase.gd) & [cnc4_gdi_material_showcase.tscn](../../tests/cnc4_gdi_material_showcase.tscn)：新增独立真 3D 材质与光照同台对比场景（C&C4 进攻/防御爬行者、泰坦、猎手、奥卡、守护者 vs RA3 未来坦克/天启坦克 4×2 同光照对照）。
- **验证方法与结果**：
  - RTX 5060 Ti 私有隔离桌面真机 GPU 运行 [cnc4_gdi_material_showcase.tscn](../../tests/cnc4_gdi_material_showcase.tscn) 实拍 [gdi_material_showcase.png](../../../refs/cnc4-gdi/visual-check-3dfx/gdi_material_showcase.png)（`2332×1312`、`returncode=0`、[showcase_godot.log](../../../refs/cnc4-gdi/visual-check-3dfx/showcase_godot.log) **0 SHADER/渲染 ERROR**），目检确认 6 大 C&C4 GDI 模型铆钉/装甲缝/冷钢高光/自阴影/电蓝与暖橙 3D 动态点光源/清透原版网格能量护盾全面对齐同台 RA3 未来坦克与天启坦克画质；
  - 独立 GDScript 语法校验 `cnc4_gdi_material_showcase.gd` `EXIT=0`；全量遭遇战无头回归 `cnc4_gdi_skirmish_regression.tscn` 暂受同仓并行会话正在编辑的 `battle.gd`/`cnc4_progression.gd`（`Cnc4Progression` 尚未 `--import` 注册）阻塞未重跑，待并行会话落盘后再联合复验及有头实机战场远近景观感确认。

## 22. 第二十一轮扩展：C&C4 GDI 进攻系全部 10 个新增 T1~T3 专属单位完整移植（2026-12-03）
- **EA 源码与资产依据**：
  - 对照 EA `Tiberian Twilight/Xml/GDI/Units/{GDIVehicleA,AC,AD,AB,P,H,D,L,AF}.xml`、`GDICommandoA.xml` 与 `GDICrawlerBStructure.xml`（完整进攻系 14 项产线）：
    - **T1**：`C4GDI_BULLDOG`（斗牛犬突击车 / `GDIVehicleA`）、`C4GDI_TALON`（利爪导弹机甲 / `GDIVehicleAC`）、`C4GDI_STRIKER`（打击者激光机甲 / `GDIVehicleAD`）、`C4GDI_WOLF`（狼式重机枪机甲 / `GDIVehicleAB`）
    - **T2**：`C4GDI_COMMANDO`（GDI 突击队员 / `GDICommandoA`）、`C4GDI_SHOCKWAVE`（冲击波声波车 / `GDIVehicleP`）、`C4GDI_SANDSTORM`（沙暴悬浮导弹车 / `GDIVehicleH`）
    - **T3**：`C4GDI_MAMMOTH`（猛犸坦克 Mk.IV / `GDIVehicleD`）、`C4GDI_MASTODON`（乳齿象四足机甲 / `GDIVehicleL`）、`C4GDI_REFRACTOR`（折射棱镜坦克 / `GDIVehicleAF`）
  - 扩充 [extract_gdi_prototype.mjs](../../../tools/cnc4/extract_gdi_prototype.mjs) 直提全部 10 个单位的 `skin.json`/`animations.json`/48 张 PBR 贴图（全开 `mipmaps/generate=true`）、9 份受损贴图（`*_DMG`/`*_D`）、全部 T2 `_UPG`/`UPGRADE` 子网格、原版 `button.png`/`portrait.png` 与全阵营共 **280 条** 真声 WAV，合并写入 [cnc4_gdi.json](../../data/cnc4_gdi.json)（总计 17 单位、`C4GDI_CRAWLER` 完整 14 项 `builds`）。
- **实际修改入口**：
  - [ra3_expansion_model.gd](../../scripts/units/ra3_expansion_model.gd) & [vehicle_tracks.gd](../../scripts/world/vehicle_tracks.gd)：接入 10 个新单位的炮塔骨（`GAD_TURRET`/`GAB_BODY`/`B_TURRET01`/`GAF_TURRET`）、交替炮口骨（`FXBONE01`/`ROCKETLAUNCH01..02`/`FXMUZZLE01..02`/`T1_CANNON01..02`/`FXWEAPON01..02`）、炮管后坐（`GA_GUN`/`GAD_GUN`/`GP_BARREL`/`RECOILA01..02`/`T1_CANNON01..02`）、轮式转向与滚动（斗牛犬 `TIRE01..04`、冲击波 `GP_TYRE_04`）及扬尘/轮胎与履带印、机甲步频匹配（利爪/打击者/乳齿象）、开火动作兼容（`ATKD`/`ATKE`/`ATKA1..3`）与折射棱镜 3D 聚能蓄力球。
  - [cnc4_gdi_fx.gd](../../scripts/units/cnc4_gdi_fx.gd) & [unit.gd](../../scripts/units/unit.gd)：新增 `mg_gun` 曳光机枪、`striker_laser` 脉冲激光、`sonic_blast` 声波冲击与 `refractor_laser` 链式折射光束（`spawn_refractor_arc`），并将 `striker_laser`/`refractor_laser` 纳入瞬发激光 `beam_drawn` 与 MISS 判定。
  - [cnc4_gdi_abilities.gd](../../scripts/units/cnc4_gdi_abilities.gd)：补齐全部 10 个新单位原生 Q/E 技能（新增 `allied_cnc4_c4_blast`、`allied_cnc4_taunt_shield`、`allied_cnc4_depth_charge`、`allied_cnc4_refract_shield`，为 5 个悬崖单位接入 E `allied_cnc4_jump`）、泛化 `pre_attack_delay` 覆盖折射棱镜 0.9s 蓄力、突击队员脱战自愈、长弹鼓（>8 发）紧凑进度条、`on_refractor_laser_fire()` 220px 双目标 55% 链式折射与 AI 自动施放（受 `AutoW.benchmark_suppressed()` 门控）。
  - [building.gd](../../scripts/buildings/building.gd)、[house_ai.gd](../../scripts/world/house_ai.gd)、[cnc4_crawler_selector.gd](../../scripts/ui/cnc4_crawler_selector.gd)、[cnc4_crawler_panel.gd](../../scripts/ui/cnc4_crawler_panel.gd)：补齐 GDI T2/T3 产线门控清晰中文提示、电脑进攻爬行者按 T1/T2/T3 动态配兵、更新进攻系职业介绍文案，并压缩 `Cnc4CrawlerPanel` 纵向间距消除 900p 底边贴边。
- **验证方法与结果**：
  - Godot 4.7.2 无头隔离存档 `--import` **`IMP_ERR=0`**（48/48 新增 3D 贴图全部启用 Mipmap）；
  - 隔离 `APPDATA` 无头运行扩充版 [cnc4_gdi_skirmish_regression.tscn](../../tests/cnc4_gdi_skirmish_regression.tscn)（新增第 7.11 节逐项校验 10 个新单位 3D/受损贴图/真声语音、进攻爬行者 14 项产线 T1/T2/T3 科技门控、折射链式伤害与全部新增 Q/E 技能）：**`PASS=674 FAIL=0 ERR_LINES=0 errors=0`**；
  - 未激活私有隔离桌面真实 GPU 渲染全部 10 个新单位同屏合图（`EXIT=0, LOG_ERR=0`），目检确认全部 3D 模型轮廓、高光、阵营涂装、法线与地面阴影正常（零黑块、零错位、零缺失），并顺带发现及收紧了 900p 下 `Cnc4CrawlerPanel` 底部间距；
  - 待验证范围：有头实机多兵种实战数值平衡、声卡实听与 900p 面板微调后观感待玩家试玩确认；防御系与支援系其余专属单位待后续按同管线补全。

## 23. 第二十二轮修复：无限岛真 3D 透视舞台下全部 `SubViewport` 3D 模型（C&C4 / RA3 / 3D 英雄）隐身修复（2026-12-03）
- **查实根因**：`Ra3World3DStage.setup()` 启用真 3D 透视舞台时将旧 2D `battle.visible` 设为 `false`，导致挂在 `battle` 树下的 5 个 3D `SubViewport` 模型脚本（`cnc4_building_model.gd:799`、`ra3_expansion_model.gd:339`、`ra3_unit_model.gd:233`、`ra3_hero_infantry_model.gd:520`、`hero_vehicle_3d_model.gd:912`）因 `actor.is_visible_in_tree()` 恒返回 `false` 而重建空白 256px 纹理并锁死 `SubViewport.UPDATE_DISABLED`，致使 3D 公告板采到全透明纹理，场上只剩选中绿圈与血条。同时 `_update_unit_proxy()` 此前按 `u.radius * 2.8` 估算 3D 单位 Quad 尺寸导致大型 C&C4/RA3 单位偏小且未桥接 `HeroVehicle3DModel`。
- **实际修改入口**：
  - [ra3_world_3d_stage.gd](../../scripts/world/ra3_world_3d_stage.gd)：新增 `actor_visible_for_3d_subviewport()`、`stage_active_for_actor()`、`camera_yaw_for_actor()` 与 `actor_in_view()` 统一 3D 视锥可见性裁剪；`_update_unit_proxy()` 改按 `frame_size / world_px_per_3d` 精确映射并补齐 `HeroVehicle3DModel` 桥接。
  - [cnc4_building_model.gd](../../scripts/buildings/cnc4_building_model.gd)、[ra3_expansion_model.gd](../../scripts/units/ra3_expansion_model.gd)、[ra3_unit_model.gd](../../scripts/units/ra3_unit_model.gd)、[ra3_hero_infantry_model.gd](../../scripts/units/ra3_hero_infantry_model.gd)、[hero_vehicle_3d_model.gd](../../scripts/units/hero_vehicle_3d_model.gd)：全部改用 `Ra3World3DStage.actor_visible_for_3d_subviewport(actor)` 门控，C&C4/RA3 3D 模型在 `sync_pose()` 中叠加 `camera_yaw_for_actor(actor)` 实现随 3D 视角 360° 立体跟转。
  - **2D 与无限岛 3D 舞台双端弹夹/护盾 UI 补齐**：[unit.gd](../../scripts/units/unit.gd) 第 5820 行移除 `unit_id == "C4GDI_ORCA"` 硬编码，放开全部拥有 `clip_spec` 或 `shield_max` 的 C&C4 单位（斗牛犬/利爪/狼式/沙暴/猛犸/乳齿象/奥卡/三系 MCV）；[cnc4_gdi_abilities.gd](../../scripts/units/cnc4_gdi_abilities.gd) 抽离共享 `draw_ammo_bar_on()` 并按单位半径自适应抬高防止遮挡大型单位车身；[ra3_world_3d_stage.gd](../../scripts/world/ra3_world_3d_stage.gd) `_draw_screen_overlay()` 在血条上方补绘 C&C4 弹夹格/长弹鼓进度/装弹橙条/防御护盾蓝条与传统空军弹药格。
- **验证方法与结果**：
  - 未激活私有隔离桌面真实 GPU 实拍 `ra3_infinity_isle` 同屏 T3 GDI 进攻爬行者 + 10 进攻系新单位 + RA3 未来/幻影坦克（`EXIT=0, LOG_ERR=0, ISLE_CNC4_STAGE_ACTIVE=true CRAWLER_VIS=true`），目检确认全部模型清晰呈现、比例准确、900p 爬行者面板无底边裁切；
  - 隔离存档无头回归：`cnc4_gdi_skirmish_regression` **`674/674, ERR=0`**、`ra3_infinity_isle_regression` **`passed=48 failed=0`**；后续补弹夹 UI 修改后单独验证 `unit.gd`/`cnc4_gdi_abilities.gd`/`ra3_world_3d_stage.gd` 本次改动 0 语法错，全量复跑受同仓另一并行会话暂存编辑（`cnc4_gdi_skirmish_regression.gd:966` 及 `lat_p`/`gy`）阻塞待并行会话落盘后联合复验；
  - 待验证范围：有头实机 360° 自由旋转跟转手感、2D/3D 弹夹与护盾 UI 观感及 3D 英雄实机表现待玩家试玩确认。

## 24. 第二十三轮修复：3D 导弹弹道描边根治与利爪导弹机甲（`C4GDI_TALON`）开火转向修复（2026-12-03）
- **查实根因**：
  1. **3D 导弹弹道暗黑描边**：`Cnc4Projectile3D` 渲染 `rocket`（`GDIROCKETMEDIUM` 金属弹体 + `FXGDIROCKETMEDIUM_FLAME` 3 交叉平面尾焰）时，2D 端未挂加色材质而走普通 Alpha 混合；而尾焰贴图 `FXGDICannonFlash.png` 外围自带 7,234 个低亮度高透明灰壳像素，`_get_fx_shader()` 又写入 `ALBEDO = c.rgb * tint.rgb * mask`（边缘压暗近黑）与 `ALPHA = clamp(mask * tint.a * 1.45, 0.0, 1.0)`（边缘接近不透明），经普通 2D Alpha 叠加到亮色草地上形成一圈明显的深黑/暗蓝粗描边；金属弹体 `MSAA_4X` 在非 premultiplied 2D 混合下亦存在轻微抗锯齿暗边。
  2. **利爪导弹机甲开火不转向、背对目标倒射**：对照 EA 官方 `GDIVehicleAC.xml`，`C4GDI_TALON` 使用 `WeaponSlotHardpoint`（`AcceptableAimDelta="22.5d"`），模型只有导弹巢仰角骨 `GAC_Pitch`、并无 360° 水平旋转炮塔骨；此前 `data/cnc4_gdi.json` 误写 `"turret": true` 致使 `_weapon_uses_hull()` 为 `false`（车身不转向）且 `turret_bones` 为空（炮台也不转向）；叠加 `unit.gd:3606` 对无炮塔 `can_fire_while_moving` 单位无条件放宽 `tolerance = PI`，导致即使停步也会不等转身直接背身发弹。
- **实际修改入口**：
  - [cnc4_projectile_3d.gd](../../scripts/units/cnc4_projectile_3d.gd)：为 `rocket` 分离不透明金属弹体（主 `_viewport` + 2D `blend_premul_alpha`）与 3D 发光推进尾焰（独立轻量无光照 `_fx_viewport` + `_AdditiveOverlay` 挂 `ADD_2D_SHADER` 纯 `blend_add`，并补齐老兵紫蓝焰色），同步新增 `_get_alpha_fx_shader()` 供 [ra3_expansion_model.gd](../../scripts/units/ra3_expansion_model.gd) 单位内 `FXSTROBE` 等发光件避免暗晕，补齐 `_ready()` 首帧同步与航向变化即时重采样。
  - [cnc4_gdi.json](../../data/cnc4_gdi.json)：将 `C4GDI_TALON.move.turret` 修正为 `false`（经核查全部 17 个 C&C4 单位中仅 `C4GDI_TALON` 存在 `turret=true` 但无炮塔骨错配）。
  - [unit.gd](../../scripts/units/unit.gd)：修正 `_weapon_aligned()` 仅在真实移动中（`velocity.length_squared() > 16.0`）对无炮塔 `can_fire_while_moving` 单位放宽射击角至 `PI`，静止或攻击停步时对齐 EA `AcceptableAimDelta`（`deg_to_rad(22.5)`）。
  - [cnc4_gdi_skirmish_regression.gd](../../tests/cnc4_gdi_skirmish_regression.gd) & [cnc4_gdi_visual_capture.gd](../../tests/cnc4_gdi_visual_capture.gd)：补齐利爪无炮塔配置、180° 背对拒射与平滑转向 `±22.5°` 回归断言，新增 `IRON_CAPTURE_MODE=talon_rocket` 特写采集分支。
- **验证方法与结果**：
  - 隔离 `APPDATA` 无头运行 `res://tests/cnc4_gdi_skirmish_regression.tscn`：**`PASS=682 FAIL=0 ENGINE_ERRS=0`**（包含新增利爪转向全绿与既有区域装甲兵移动射击回归通过）；
  - 未激活私有隔离桌面 RTX 5060 Ti 真机 GPU 实拍 `../refs/cnc4-gdi/visual-check-talon-fix/talon_missile_closeup.png`（`godot.log` 0 ERROR / 0 WARNING，`TALON_CAPTURED frame=9 rockets=2 err1=6.0deg err2=6.0deg`），亲眼目检确认普通/老兵 3D 导弹均 0 描边/0 黑边且两台初始背对 180° 的利爪导弹机甲均已将机头转向敌人再齐射；
  - 待验证范围：有头实机完整混战中利爪边走边打与多方向导弹齐射动态观感待玩家试玩确认。

## 24. 第二十三轮交互优化：C&C4 GDI 指令甲板「建筑」页签常驻科技升级与免费换系入口（2026-12-03）
- **玩家痛点与查实机制**：
  - C&C4 GDI 建筑仅有 3 座爬行者基地（`tags` 含 `hq`，`_building_catalog()` 默认跳过）与 2 座防御塔（归属「防御」页签），导致纯 GDI 玩家打开右侧指令甲板「建筑」页签时看到的是空的「暂无可建造项目」，而此前科技升级按钮仅在选中爬行者后才出现在左下角选中面板。
- **实际修改入口**：
  - [cnc4_progression.gd](../../scripts/rules/cnc4_progression.gd)：在 `TIERS` 中补全 T2/T3 `unlocks` 解锁单位摘要，新增 `find_crawler(battle, side)` 动态查找己方存活爬行者建筑或 MCV。
  - [cnc4_crawler_panel.gd](../../scripts/ui/cnc4_crawler_panel.gd)：新增 `setup_for_deck(target_battle)` 侧栏模式（自适配 272px 右侧栏宽度、自动换行防裁切、明码展示原版图标与 `资金 $1500 · 12s` / `资金 $2500 · 18s`、实时进度条、解锁兵种提示 `Cnc4TechUnlockHint`、爬行者损毁重构倒计时提示及明码「免费」的自由切换职业按钮）；保留原 `setup(target_actor)` 选中面板模式完全兼容。
  - [hud.gd](../../scripts/ui/hud.gd)：新增 `_has_cnc4_gdi_deck()` 并计入 `_prod_signature()`；在 `_refresh_production_impl()` 的 `prod_tab == "building"` 分支挂载 `Cnc4CrawlerPanel.setup_for_deck(battle)`（纯 GDI 无普通建筑时隐藏空网格并不再显示「暂无可建造项目」）；在 `_update_structure_status()` 改为展示 GDI 科技继承与防御塔位于「防御」页签的简明说明。
  - [building.gd](../../scripts/buildings/building.gd)：T2/T3 单位前置锁定提示更新为「需在「建筑」页签或爬行者面板升级至 T2/T3 科技」。
  - [cnc4_gdi_skirmish_regression.gd](../../tests/cnc4_gdi_skirmish_regression.gd)：新增未选中爬行者时「建筑」页签挂接、明码资费/免费文案、点击直接启动研发、右键暂停/二次右键取消、切防御页签不重复挂载、升 T2/T3 后按钮状态切换及盟军建筑栏零污染断言。
- **验证方法与结果**：
  - Godot 4.7.2 无头隔离存档 `--headless --import` **`IMPORT_EXIT=0, IMPORT_ERR=0`**；
  - 隔离 `APPDATA` 无头实测扩充版 [cnc4_gdi_skirmish_regression.tscn](../../tests/cnc4_gdi_skirmish_regression.tscn)：**`TEST_EXIT=0, PASS=691, FAIL=0, ERR=0`**，全部建筑页签科技升级、未选中爬行者一键发起自由切换职业、T2/T3 按钮联动与盟军建筑栏零污染断言 100% 通过；
  - 待验证范围：有头实机右侧栏排版与交互观感待玩家试玩确认。

## 25. 第二十四轮修复：C&C4 T2/T3 爬行者基地及全员 3D `SubViewport` 裁边与近平面截断修复（2026-12-03）
- **查实根因**：
  1. **正交画框按 T1 估算 + 相机焦点偏低，升 T2/T3 后顶部机械吊臂/外挂件被水平切平**：对全部 5 座 C&C4 建筑 + 17 种 C&C4 单位执行 16 朝向全非死亡动画剪辑（含 `TECH2`/`TECH3`/`_UPG`/`JMP2` 与防御爬行者 3D 护盾罩）蒙皮顶点投影审计，实测旧配置在 `camera.position=(0,62,92)`（聚焦仅 `Y≈8.88`，下半画框浪费 20~30% 空白）与旧 `cnc4_frame_size` 下，进攻爬行者基地顶边溢出 `+20.0`/侧边 `+22.7`、防御爬行者基地顶边溢出 `+37.6`/侧边 `+14.6`、支援爬行者基地顶边溢出 `+14.6`/侧边 `+19.1`、守护者火炮顶边溢出 `+17.8`、导弹塔 `+4.3`，另有 `C4GDI_MCV`/`C4GDI_MCV_DEF`/`C4GDI_ORCA`/`C4GDI_TROOPER`/`C4GDI_TITAN`/`C4GDI_TALON`/`C4GDI_COMMANDO`/`C4GDI_SHOCKWAVE` 存在超框或贴边（选中描边采样 `SubViewport` Alpha 遂沿水平切口画出直线）。
  2. **正交相机距离原点过近导致大型爬行者近平面截断风险**：旧建筑相机距原点沿视线仅 `110.7` 单位，导致 T2/T3 三系爬行者靠近镜头侧顶点深度跌至 `minD=-2.6 / -22.6 / -5.4`（穿入近平面后方）；`C4GDI_MCV` 单位相机距原点 `100.0` 亦仅剩 `minD=7.2`。
- **实际修改入口**：
  - [cnc4_building_model.gd](../../scripts/buildings/cnc4_building_model.gd)：引入 `CAM_FOCUS_Y := 24.0`、`CAM_DIST := 240.0`、`CAM_POSITION := Vector3(0.0, 144.0, 207.8461)` 与 `draw_rect_for(fsize, radius)`；统一应用于 `_build()` 与 `preview_texture()` 的正交相机（`near=20.0, far=650.0`），同步 `project()` 精确对齐 `CAM_FOCUS_Y`（地面脚底位置纹丝不动）并将 `sun.directional_shadow_max_distance` 调整为 `420.0` 保留完整自阴影。
  - [battle.gd](../../scripts/world/battle.gd)：`_draw_build_ghost()` 改用 `Cnc4BuildingModel.draw_rect_for(fsize, rr3)`，使 3D 展开预览与落地建筑像素级重合。
  - [ra3_expansion_model.gd](../../scripts/units/ra3_expansion_model.gd)：仅对 `_is_cnc4` 单位将正交相机沿视线后退至 `D=160.0`（`Vector3(0, 88, 138.56406)`、`near=10.0, far=480.0`、阴影 `220.0`，保持 `CAM_FOCUS_Y=8.0` 与 `project()` 零位移，RA3 单位零改动）。
  - [cnc4_gdi.json](../../data/cnc4_gdi.json)：全量补足超框/贴边 `cnc4_frame_size`——`C4GDI_CRAWLER` `272→368`、`C4GDI_CRAWLER_DEF` `296→400`、`C4GDI_CRAWLER_SUP` `276→360`、`C4GDI_GUARDIAN` `164→208`、`C4GDI_MISSILE` `164→176`、`C4GDI_MCV` `264→336`、`C4GDI_MCV_DEF` `244→272`、`C4GDI_ORCA` `152→200`、`C4GDI_TITAN` `168→192`、`C4GDI_TROOPER` `88→144`、`C4GDI_TALON` `118→144`、`C4GDI_STRIKER` `132→148`、`C4GDI_COMMANDO` `108→128`、`C4GDI_SHOCKWAVE` `156→184`、`C4GDI_MASTODON` `276→288`。
- **验证方法与结果**：
  - 全量 5 建筑 + 17 单位 16 朝向全剪辑投影审计：**22/22 全绿**（所有模型四边安全余量 `≥6.4` 单位，建筑 `minD≥106.7`，单位 `minD≥63.2`）；
  - RTX 5060 Ti 未激活私有隔离桌面真机 GPU 单帧验证（`returncode=0, activated=False`，`godot.log` 0 ERROR / 0 WARNING）：逐像素检测 T3 三系爬行者基地、守护者火炮与 T3 进攻 MCV 的 `SubViewport` 四边 Alpha 均严格 `0.000`（`C4GDI_CRAWLER_T3` 留边 `T=180/B=237/L=210/R=147`，`C4GDI_CRAWLER_DEF_T3` `T=76/B=263/L=182/R=175`，`C4GDI_CRAWLER_SUP_T3` `T=172/B=239/L=216/R=145`，`C4GDI_GUARDIAN_T3` `T=184/B=181/L=214/R=181`，`C4GDI_MCV_T3` `T=138/B=323/L=196/R=195`），目检单帧确认顶部高吊臂、护盾、自阴影与黄色高亮描边 100% 完整无裁边；
  - 隔离 `APPDATA` 无头回归 [cnc4_gdi_skirmish_regression.tscn](../../tests/cnc4_gdi_skirmish_regression.tscn)：**`PASS=691 FAIL=0 ERR=0 CNC4_GDI_DONE errors=0`**；
  - 待验证范围：有头实机 4 朝向展开预览与升级动画过程观感待玩家试玩确认。

## 26. 第二十五轮修复：折射棱镜坦克（`C4GDI_REFRACTOR`）及 C&C4 全员主动 Q 技能真 3D 护盾、动态点光与持续流光特效补齐（2026-12-03）
- **玩家反馈与查实根因**：
  - 玩家在实战中对折射棱镜坦克按下 Q「棱镜折射护盾」（持续 7s）时，发现技能进入 22s 冷却但几乎看不到特效。
  - 查实：`cnc4_gdi_abilities.gd` 中 `allied_cnc4_refract_shield`（以及猛犸 `allied_cnc4_taunt_shield`、`overcharge`、`twin_laser`、`sprint`、`reload`）此前仅在按下瞬间调用 1 次 `0.68s` 消失的 2D 线条圆环 `Cnc4HealRing`，当 260px 内无敌军时甚至不生成任何光束；单位 3D 渲染层（`ra3_expansion_model.gd`）既未挂接 EA 原版 3D 护盾穹顶与 3D 动态点光源，也未在持续期间播原生贴图流光火花；同时 `unit.gd:receive_hit()` 未在护盾持续期间响应受击闪光与棱镜折射反伤。
- **实际修改入口**：
  - [cnc4_building_model.gd](../../scripts/buildings/cnc4_building_model.gd)：抽出 `static func shared_shield_mesh() -> ArrayMesh` 供建筑与单位共享 EA `FXSHIELDLARGEB`（`crawler_def_shield.json`）3D 护盾网格。
  - [cnc4_shield_3d.gdshader](../../shaders/cnc4_shield_3d.gdshader)：校准中心透明度（仅保留 ~4% 底色 + `FXShieldBlue` 能量网纹）、按各自 `tint` 计算高饱和边缘高光并 clamp `ALBEDO <= 1.0` / `ALPHA <= 0.62`，使 `hit_flash` 受限于网纹与 Fresnel 边缘，彻底根治 8-bit `SubViewport` 下护盾发白糊住车身的问题。
  - [ra3_expansion_model.gd](../../scripts/units/ra3_expansion_model.gd)：新增 `_attach_cnc4_unit_shield()` 与 `_update_cnc4_ability_3d_fx()`——为 `C4GDI_REFRACTOR` 接入冰青 3D 折射护盾罩与前盾 `REFRACTION_ARMOR`（EA `cnc4_object_gdi_mirrorplating.fx`）镜面反光强化、为 `C4GDI_MAMMOTH` 接入炽橙 3D 嘲讽护盾罩、为 `C4GDI_MCV_DEF` 补齐被动 600 能量 3D 蓝盾，并为全部持续型 Q 技能点亮对应主题色 3D 动态 `OmniLight3D`（`light_energy 0.95~1.35`）。
  - [cnc4_gdi_fx.gd](../../scripts/units/cnc4_gdi_fx.gd)：新增 `spawn_refract_shield_burst()`、`spawn_refract_shield_hit()`、`spawn_taunt_shield_burst()`、`spawn_ability_cast_burst()` 与 `tick_ability_aura_fx()`，施放瞬间与持续期间均以原版贴图（`FXPropaneBlast_6x6_02`、`FXLenzFlare01/03/04`、`FXEmbersLight_Blue`）输出高可读性爆发与流光火花。
  - [cnc4_gdi_abilities.gd](../../scripts/units/cnc4_gdi_abilities.gd) & [unit.gd](../../scripts/units/unit.gd)：开启护盾技能时写入 `shield_flash=0.55` 并在 `tick()` 平滑衰减；新增 `on_unit_damaged()` 接入 `Unit.receive_hit()`，折射棱镜护盾持续期受击触发护盾波纹、护盾面爆闪，并带 `0.45s` 内置冷却自动向 320px 内攻击者折射反弹一道 `FXGDILaser` 棱镜激光（45% 伤害、防互反递归）；猛犸护盾受击同步触发波纹闪光。
  - [cnc4_gdi_skirmish_regression.gd](../../tests/cnc4_gdi_skirmish_regression.gd) & [cnc4_gdi_visual_capture.gd](../../tests/cnc4_gdi_visual_capture.gd)：新增 4 项折射/猛犸 Q 护盾与持续期受击反弹断言，及 `IRON_CAPTURE_MODE=refract_q_fx` 专用特写采集入口。
- **验证方法与结果**：
  - Godot 4.7.2 无头隔离存档 `--headless --import` **`IMPORT_EXIT=0`**；
  - 隔离 `APPDATA` 无头回归 [cnc4_gdi_skirmish_regression.tscn](../../tests/cnc4_gdi_skirmish_regression.tscn)：首轮 **`PASS=689 FAIL=0 ENGINE_ERRS=0`**（新增 4 项护盾与反弹断言全绿）；二次调优着色器后复跑 `PASS=693 FAIL=3 ENGINE_ERRS=0`（3 项失败位于防御/支援爬行者武器条目，系同仓并行会话同步修改 `data/cnc4_gdi.json` 所致，本轮全部相关断言与引擎零报错均通过）；
  - RTX 5060 Ti 未激活私有隔离桌面真机 GPU 实拍 `../refs/cnc4-gdi/visual-check-refract-q/refract_q_shield_closeup.png`（`returncode=0`，`godot.log` **0 ERROR / 0 WARNING**，`REFRACT_Q_CAPTURED shield_ref=true shield_mam=true`）：首拍发现 `hit_flash`/点光过曝发白后即刻调优并复拍目检，确认折射棱镜冰青 3D 护盾罩、前盾反光、受击反弹深电钴蓝激光与猛犸炽橙 3D 嘲讽护盾罩均通透锐利、零黑框、零裁边；
  - 待验证范围：有头实机完整混战中各 Q 技能持续流光与受击反弹手感待玩家试玩确认。

## 27. 第二十六轮全量对账修复：爬行者 T1 幽灵开火与炮台升起门控、全 22 对象 EA XML 遗漏项补齐（2026-12-03）
- **玩家反馈与 EA 官方 XML 核对根因**：
  - 玩家反馈截图：T1 `C4GDI_CRAWLER`（血量 `3862/3862 = 3000 × 1.2875` 局外 `MetaProgress.hp_bonus`）顶部装甲盖仍为 T1 封闭平顶状态，却直接从封闭屋顶凭空射出电蓝加农弹与白色炮口闪光，并要求顺带全量检查其余已移植 C&C4 GDI 对象的遗漏项。
  - 逐份核对 EA 官方 `refs/ea-modding-support/Tiberian Twilight/Xml/GDI/` 全部 22 份 XML 与 BIG 档案，查实 10 类遗漏与缺陷：
    1. **三系爬行者 T1 幽灵开火**：EA `GDICrawlerBCommonModules.xml`、`GDICrawlerAStructure.xml`、`GDICrawlerAVehicle.xml`、`GDICrawlerCStructure.xml`、`GDICrawlerCVehicle.xml` 均将爬行者自卫武器绑定在 `ObjectStatus="WEAPON_UPGRADED_01"`（须升至 T2 才解锁并播 `UT1-UT2`/`IDLA_T2` 升出 `TECH2` 炮台）；原实现在 T1 就保留 `weapon` 导致封闭平顶凭空开火；`GDICrawlerAVehicle`（移动防御爬行者）为 `POTENTIAL_WEAPON` 车体无炮管仅靠护盾防卫，部署后才开火；
    2. **进攻爬行者底座误转与主炮口缺失**：`T2_Turret`（静止底座环）与 `T3_CANNONBULK`（主炮塔）为兄弟骨，此前误把 `T2_Turret` 纳入 `turret_bones` 且基地模型漏配 `T3_CANNON01/02` 主炮口与 `FXAA01..06` 防空炮口；
    3. **局外 `MetaProgress.hp_bonus` 吞噬 T2/T3 血量增量**：原 `apply_to_building/unit()` 直接比较 `base_hp + hp_bonus` 与当前 `max_hp`，当玩家局外加成使 `max_hp = 3862.5` 时，T2 `3350` 和 T3 `3800` 均小于 `3862.5` 而被跳过；
    4. **移动爬行者漏提 T2/T3 升炮台动画**：`C4GDI_MCV` 缺 `IDLA_T2/T3`、`MOVA_T2/T3`、`MOVD_T2/T3`，`C4GDI_MCV_DEF` 缺 `IDLA_T2`、`MOVA_T2`、`TRNL_T2`、`TRNR_T2`，且 `ra3_expansion_model.gd` 的 `DPLY_T2` 未映射展开进度、T1 生成的 MCV 因武器为空未创建 3D 炮口火光灯；
    5. **防御爬行者 T3 弹匣未扩容与展开预览锁 T1**：EA `GDICrawlerAStructureWeaponUpgraded` 在 T3 升出后双联塔楼后弹匣由 `2 → 4` 管齐射；MCV 展开 3D 幽灵预览此前未传入当前科技等级；
    6. **折射棱镜（`C4GDI_REFRACTOR`）穿模转塔与三段开镜缺失**：EA `GDIVehicleAF.xml` 为无转塔 `WeaponSlotHardpoint`，原 `move.turret=true` 强转 `GAF_TURRET` 导致穿模 4 块反射镜，且未接 `PREATTACK_A -> ATKA1`、`FIRING_A -> ATKA2`、`BETWEEN -> ATKA3`；
    7. **冲击波（`C4GDI_SHOCKWAVE`）缺 3 轮骨名**：原先仅解码 `GP_TYRE_04`，其余 3 轮未滚动；
    8. **多单位漏提动画与后坐**：缺 `C4GDI_TITAN` `ATKB/ATKC`、`C4GDI_STRIKER` `EMPA`、`C4GDI_COMMANDO` `ATKA/ATKB/ATKC`；`C4GDI_MASTODON` 漏接出厂 `BLDA`；`C4GDI_MCV`/`C4GDI_WOLF`/`C4GDI_TALON` 缺后坐骨，`C4GDI_MCV_SUP` 仅用顶 2 管漏底 2 管；
    9. **突击队员与轻型机甲死亡爆炸错配**：`Cnc4UnitDeathNode` 仅把 `C4GDI_TROOPER` 当步兵且漏 `DIED`，导致 `C4GDI_COMMANDO` 死后触发爬行者 `2.15×` 连环殉爆并炸出坦克残骸；
    10. **3D 残骸分级不全**：`Cnc4Wreck3D.profile_for()` 未把 T3 重型（猛犸/乳齿象/折射棱镜）分入 `debris_large_col`、轻型（斗牛犬/利爪/打击者）分入 `debris_small_col`。
- **实际修改入口**：
  - [extract_gdi_prototype.mjs](../../../tools/cnc4/extract_gdi_prototype.mjs)：补提上述 16 段动画并补全 `GP_TYRE_01..04` 骨骼名表后重跑提取。
  - [cnc4_progression.gd](../../scripts/rules/cnc4_progression.gd)：新增 `crawler_weapon_unlocked()`；T1 清空三系爬行者与 MCV 武器、T2 深拷贝解锁武器、T3 解锁进攻爬行者防空与防御爬行者 `4` 发双炮塔弹匣；缓存 `cnc4_hp_mult` 按 `(base_hp + hp_bonus) * hp_mult` 叠加局外血量加成。
  - [cnc4_building_model.gd](../../scripts/buildings/cnc4_building_model.gd) & [battle.gd](../../scripts/world/battle.gd)：`preview_texture()` 新增 `tech_tier` 参数；过滤 `C4GDI_CRAWLER` 静止底座 `T2_Turret`；补齐 `T3_CANNON01/02` 主炮口与 `FXAA01..06` 防空炮口、`C4GDI_CRAWLER` 双管后坐与 `C4GDI_CRAWLER_DEF` T2/T3 分级炮口/后坐。
  - [ra3_expansion_model.gd](../../scripts/units/ra3_expansion_model.gd) & [building.gd](../../scripts/buildings/building.gd)：过滤 `T2_TURRET`、`C4GDI_MCV_DEF` 与 `GAF_TURRET` 误转；T1 生成 MCV 预建 3D 炮口火光灯；接入 `C4GDI_MCV`/`C4GDI_MCV_DEF` T2/T3 升炮台过渡与常驻移动/转向/待机、修复 `DPLY_T2` 进度采样；接入折射棱镜 `ATKA1/2/3` 三段开镜、突击队员/泰坦/打击者多段攻击动画、乳齿象出厂 `BLDA`、冲击波 `GP_TYRE_01..04` 四轮全滚、`C4GDI_MCV`/`C4GDI_WOLF`/`C4GDI_TALON` 后坐与 `C4GDI_MCV_SUP` 4 管轮射。
  - [cnc4_gdi_abilities.gd](../../scripts/units/cnc4_gdi_abilities.gd)：`prepare_fire()` 补 `crawler_weapon_unlocked()` 兜底守卫。
  - [cnc4_gdi_fx.gd](../../scripts/units/cnc4_gdi_fx.gd) & [cnc4_wreck_3d.gd](../../scripts/units/cnc4_wreck_3d.gd)：死亡剪辑补 `DIED`、将 `C4GDI_COMMANDO` 归入步兵死亡、按轻/中/泰坦/重/爬行者分级爆炸与 3D 残骸规格。
  - [cnc4_gdi.json](../../data/cnc4_gdi.json)：将 `C4GDI_REFRACTOR` 与 `C4GDI_MCV_DEF` 的 `move.turret` 修正为 `false`，并同步更新三系爬行者基地与 MCV 中文描述。
  - [cnc4_gdi_skirmish_regression.gd](../../tests/cnc4_gdi_skirmish_regression.gd) & [cnc4_gdi_visual_capture.gd](../../tests/cnc4_gdi_visual_capture.gd)：更新 T1/T2/T3 爬行者武器/弹匣/防空/MetaProgress 倍率/动画/骨骼/无转塔/3D 残骸分级全套回归断言，新增 `IRON_CAPTURE_MODE=crawler_turrets` 2×2 真机合图采集。
- **验证方法与结果**：
  - Godot 4.7.2 无头隔离存档 `--headless --import`：**`IMPORT_EXIT=0, IMPORT_ERRS=0`**；
  - 隔离 `APPDATA` 无头回归 [cnc4_gdi_skirmish_regression.tscn](../../tests/cnc4_gdi_skirmish_regression.tscn)：**`REG_EXIT=0, TRUE=718, FALSE=0, CNC4_GDI_DONE errors=0`**；
  - RTX 5060 Ti 未激活私有隔离桌面真机 GPU 实拍 `../refs/cnc4-gdi/visual-check-crawler-turrets/crawler_turrets_sheet.png`（`returncode=0, activated=false`，`godot.log` **0 ERROR / 0 WARNING**，`TURRET_CHECK T1 fired=false weapon_empty=true`、`T3_OFF off_aa=true`、`MCV_CLIP=IDLA_T3 REF_CLIP=ATKA1`），目检确认：T1 进攻爬行者基地平顶封闭零幽灵开火、T2 升出双联重炮塔旋转瞄准且底座不转、T3 满配双联主炮+防空副炮塔楼实弹射出电蓝加农弹、T3 移动进攻爬行者升炮台齐射且折射棱镜展开 4 片反射镜蓄力无穿模；
  - 待验证范围：有头完整实战中的 T1→T2→T3 升塔动画衔接节奏、声卡实听与长局平衡待玩家试玩确认。
