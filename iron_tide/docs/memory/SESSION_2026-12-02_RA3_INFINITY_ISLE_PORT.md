# 《红警3》官方遭遇战地图《无限岛（Infinity Isle）》移植交接记录

- **日期**：2026-12-02
- **版本**：`v0.37`
- **地图 ID / 中文名**：`ra3_infinity_isle` / `红警3 · 无限岛`
- **零售原图来源**：`C:\Program Files (x86)\Steam\steamapps\common\Command and Conquer Red Alert 3 Uprising\Data\MapsMultiplayer.big` → `data\maps\official\map_mp_2_rao1\map_mp_2_rao1.map`（SHA-256 与原图一致，同步依托 `Terrain.big`、`StaticStream.big`、`GlobalStream.big`、`WBData.big` 与 `map.bin`/`map.manifest`/`map.imp`）。

## 1. 原图依据与查实机制

1. **高度图精确缩放口径**：
   - `map_mp_2_rao1.map` 的 `HeightMapData v6` 为 `590×440`（`border = 30`，可玩区域 `530×380` 格 = `5300×3800` SAGE 单位）。
   - 核实 `HeightMapData v6` 的 `uint16` 高程采用 **Q8.8 地块高度定点格式**：`height_SAGE = u16 * 10.0 / 256.0`：
     - `StandingWaterAreas v2` 水面高度 `200.0` 精准对应 `raw_u16 = 5120`；
     - 西/东主岛平地 `210.0`（`raw_u16 = 5376`）；
     - 中央高地平台 `280.0`（`raw_u16 = 7168`，高出主岛 `+70` SAGE 单位）；
     - 深海海床最低 `45.0`（`raw_u16 = 1152`）。
2. **45° 保距正交坐标映射（原版朝向 100% 一致）**：
   - Iron Tide 等距相机按 `S(z, z*0.5) * Rot(-45°)` 投影，屏幕右方向对应 `(u + v)`、屏幕北方向对应 `(u - v)`。
   - 按 `SAGE_PER_CELL = 50.0` 将 SAGE `(wx, wy)` 做保距 45° 旋转映射至 `side = 134` 逻辑网格（`CELL = 55`，`3216×3216` 地形 PNG，有效可玩格 `7,972` 格），保证西岛在左、东岛在右、中央高地斜贯西北—东南、四角环海，与原版《无限岛》方向严格一致。
3. **真 3D 实时地图渲染架构与 EA 起义时刻原味着色管线**：
   - 新增通用 3D 遭遇战地图导出器 [export_ra3_skirmish_3d.py](../../../tools/ra3_mirage/export_ra3_skirmish_3d.py)，从正版 `MapsMultiplayer.big` + `Terrain.big` + `StaticStream.big` + `GlobalStream.big` + `WBData.big` 导出完整原生真 3D 地图包 `assets/ra3/skirmish_3d/ra3_infinity_isle/`：
     - **真 3D 地形网格与 `BlendTileData v27` 手绘边缘**：`296×221` 顶点单 DrawCall `ArrayMesh`，视觉高程保留海底全深（`-16.87`）与高地立体抬升（`+1.85`），采用 **100% 未压缩原始 RA3 高程法线**；解析全部 **18,804 条 EA 18 字节手绘混合边**（覆盖 63,187 格）写入无损 `terrain_splat.png`。
     - **原生 `Texture2DArray` 36 层地表 + EA `Terrain.fxh`/`MacroTexture.fxh`/`TSCloudMed` 着色器**（`shaders/ra3_skirmish_terrain_3d.gdshader`）：运行时将 `6×6` 原版漫反射/法线图集切片为独立 36 层 `Texture2DArray`（每层独立 mipmap 与硬件 `repeat_enable`，0% 跨槽渗色），接入正版 `ts_noise_urb.png` 宏观扰动、`ts_cloud_med.png` 飘动热带云影与 `LUSaturateColors` 明快翠绿草地/干净象牙白沙调色。
     - **EA `Ocean.fx` / `FXOceanRA3` 晶莹果冻热带海洋着色器**（`shaders/ra3_tropical_ocean.gdshader`）：采用 `unshaded` 能量精确光学模型避免 PBR 二次压暗，接入正版 `ea_fx/lut_depth_tint.png`（`art\terrain\lutdepthtint.tga` 水深色表，深度归一化对齐 `0..115` SAGE 单位）、`ea_fx/octave3_nrm.png`（1024×1024 三层错角反向波动法线）、`ea_fx/ocean_foam.png`（512×512 双层滚动蕾丝浪花）、`ea_fx/ts_cloud_med.png` 云影与晴空白云菲涅耳反射、太阳针尖波光闪点及浅滩翡翠透底（清晰可见水下 3D 沉船与珊瑚礁）。
     - **三点热带电影日光 + 3D 贴地道路 + 全量 GPU 实例化景观与贴地接触影**：按 `GlobalLighting v11` 构型配置西北侧斜暖白太阳光（与 2D 单位/建筑受光面 100% 统一）+ 东南青蓝冷补光 + 翠绿海岛反光；33 段原版 `YucatanDirtRoad01` 贴地 3D 沙土路（锁定顶部无缝直道 `v ∈ [0.06, 0.27]` 并修正 Godot 顺时针正面绕序消除背面发黑）；**46 种原版 W3D 3D 模型共 989 个实例**（`MultiMeshInstance3D`，含悬崖/海崖/巨石/椰树/乔木/灌木/海底沉船/珊瑚/水下 4 座 3D 矿礁/沙滩伞/排球网/敞篷车，0 跳过）搭配零 Shadow Pass 柔边斜向接触影 `PropGroundShadows`（`MultiMeshInstance3D`）。
     - **正交 `Camera3D` 像素级锁定 `Battle.camera` (`Camera2D`)**：[ra3_skirmish_backdrop_3d.gd](../../scripts/world/ra3_skirmish_backdrop_3d.gd) 挂载于 `Ground`（`z_index = -4000`），`Camera3D`（`near=140, far=400`）按 `pitch = asin(Iso.K)`、`size = (vp_h / cam.zoom.x) / 11.0` 实现任意拖动、缩放、分辨率变化与 `Iso` 预设下的 1:1 像素同步；无头模式自动回退 2D 静态底图与预览图。
   - **RTX 5060 Ti 真 GPU 多轮实拍隔离查实的 4 项根因与修复**：
     1. 外海延展大条带（`2400×2400`）在 GL Compatibility 下引起平地横向深度条纹 → 移除外海条带改由 30 格真实外海边界 + `env.background_color` 承接，条纹 100% 清零；
     2. `6×6` 图集直接生成 mipmap 导致草地槽吸入相邻白沙槽跨界渗色 + 全黑单面 `fx_ocean_cubemap.png` 叠加 PBR 二次压暗导致海水暗沉 → 升级为 36 层独立 `Texture2DArray` 与 `unshaded` `FXOceanRA3` 晴空梯度反射；
     3. 道路三角形绕序逆时针导致 `CULL_DISABLED` 下法线翻转朝地发黑成沥青条 → 修正顺时针正面绕序并设 `CULL_BACK`，恢复暖灰棕沙土路；
     4. Godot 4.7.2 GL Compatibility 下 `Battle` 场景多 `own_world_3d` `SubViewport` 共存时，`DirectionalLight3D` 方向光阴影贴图会把 `MultiMesh` 投影污染拉成满屏垂直阴影竖带（经单 `SubViewport` 对照与真实 `Battle` 4 组开关 A/B 100% 实证：`1_no_shadow` 与 `4_no_props` 竖条纹均 100% 消失）→ 关闭该 `SubViewport` 方向光阴影贴图及 GL Compatibility `SubViewport` Glow，改以专属 3D 贴地接触影 `PropGroundShadows` 呈现一致的东南向柔边投影，竖条纹 100% 清零且免除整遍 989 实例 Shadow Pass。
4. **玩法与立体地形映射（原图对应与近似说明）**：
   - **出生点（2 席对称）**：`Player_1_Start`（西岛）、`Player_2_Start`（东岛）。
   - **高地、斜坡与悬崖**：海洋与主岛平地统一基准层 `elevation = 2`（允许两栖单位沿沙滩自然登岸），中央高地 `elevation = 6`（差 `+4` 级，自动触发 `NativeMaps.cliff_blocks_los()` 悬崖通视阻断）；西坡与东坡经顶点高度松弛生成 **83 格精确 21 型 `RAMP_CORNERS` 斜坡**（支持 `slope_edge_passable()` 与 `Unit.slope_pose()` 爬坡俯仰），四周陡崖与海崖共 **182 格** 标为 `land_kind = 15` 不可通行。
   - **资源（近似说明）**：原图 6 座陆地 `OreNode` 映射为 **6 座持续再生矿柱（`TIBTRE02`）+ 155 格金矿/高地宝石矿**；原图 4 座海底 `OreNode`（水下 88–115 SAGE 单位）保留为水下发光金矿礁视觉地标，不填海阻断海军航道。
   - **中立建筑（100% 对应原图坐标）**：
     - 2 座科技钻油井（`OilDerrick` → `CAOILD`），位于西北/东南高地；
     - 4 座可驻军提基草屋（`YU_TikiHut01` → `RA3_TIKIHUT`），6 驻军位、完整复用民居开火口，2× SSAA 正版 RA3 3D 烘焙精灵与 `_detail.png` 双倍高光页；
     - 1 座可占领中央观察站（`ObservationPostTechStructure` → `RA3_OBSPOST`），工程师可占领、占领后提供 `16 × CELL` 超大战略侦察视野，2× SSAA 正版 RA3 3D 烘焙精灵与 `_detail.png` 双倍高光页。

## 2. 实际改动与产物入口

- **通用 RA3 遭遇战地图管线**：
  - 逻辑格网/预览/中立建筑烘焙：`../tools/ra3_mirage/bake_ra3_skirmish_map.py`
  - 原生真 3D 地图包导出：`../tools/ra3_mirage/export_ra3_skirmish_3d.py`
- **地图数据与 3D/2D 视觉资产**：
  - `data/maps/ra3_infinity_isle.json`、`data/maps/ore/ra3_infinity_isle.json`
  - `assets/ra3/skirmish_3d/ra3_infinity_isle/`（`map_meta.json`、`heightmap.json`、`terrain_albedo_atlas.png`、`terrain_normal_atlas.png`、`terrain_splat.png`、`water_depth.png`、`ea_fx/` 5 张正版起义时刻海洋/云影/宏观噪声核心贴图、`roads.json`、`placements.json`、46 个 `props/*.json` 与全部 512px 原版 DDS 贴图）
  - `assets/maps/yr/ra3_infinity_isle_terrain.png`（无头/回退底图）、`assets/maps/yr/ra3_infinity_isle_preview.png`（大厅/小地图预览）
  - `assets/maps/ra3/RA3_TIKIHUT.{png,_detail.png,json}`、`assets/maps/ra3/RA3_OBSPOST.{png,_detail.png,json}`
- **运行时接入**：
  - `scripts/world/ra3_skirmish_backdrop_3d.gd`、`shaders/ra3_skirmish_terrain_3d.gdshader`、`shaders/ra3_tropical_ocean.gdshader`、`scripts/world/ground.gd`：主战场真 3D 实时地图渲染层与 1:1 像素级相机同步。
  - `scripts/core/ra2_art.gd`、`scripts/buildings/building.gd`、`scripts/buildings/building_rubble.gd`：加载 RA3 地图专属中立建筑精灵与双倍细节页。
  - `scripts/world/native_maps.gd`、`scripts/world/skirmish_maps.gd`、`scripts/screens/lobby.gd`、`scripts/ui/entity_description.gd`、`scripts/save/battle_snapshot.gd`：注册 `ra3_infinity_isle`（`红警3 · 无限岛`）、中立建筑生成/驻军/占领、中文说明与存读档恢复。
- **回归测试**：
  - `tests/all_map_slope_audit.gd`（动态对齐 `Native.IDS.size() + 6`）
  - `tests/ra3_infinity_isle_regression.tscn` / `tests/ra3_infinity_isle_regression.gd`

## 3. 验证结果与未验证范围

- **静态地形验收**：`tools/check_native_terrain.py data/maps/ra3_infinity_isle.json assets/maps/yr/ra3_infinity_isle_terrain.png` 扫描 578 格（400 样本/格）报 **`review []`、`regression []`**（零竖向拉伸告警）。
- **资产导入**：Godot 4.7.2 无头 `--import` 退出码 0，全部 40+ 张 3D 地图贴图与全局类 `Ra3SkirmishBackdrop3D` 零报错导入注册。
- **全图斜坡审计**：`tests/all_map_slope_audit.tscn` 通过 **`maps=52, native=41, failures=0`**（`ra3_infinity_isle slopes=83 ok=true`）。
- **无头全链路专项回归**：`tests/ra3_infinity_isle_regression.tscn` 通过 **`passed=44 failed=0`**（退出码 0、0 报错），覆盖大厅注册、预览对齐、3D 地图包初始化（296×221 网格 / 33 段 3D 道路 / 989 个 3D 实例 / 46+ 网格组）、双岛建基、6 矿柱 + 155 格矿石、2 油井、4 提基草屋（2× 细节页 + 步兵进驻）、1 观察站（2× 细节页 + 工程师走入占领）、陆军爬坡跨岛寻路、斜坡俯仰、高地通视阻断、环海舰队寻路与快照捕获。
- **私有隔离桌面真 GPU 实机回归与终版 `v8` 画面目检**：在未激活隔离桌面以 NVIDIA GeForce RTX 5060 Ti 运行 `tests/ra3_infinity_isle_regression.tscn --capture-dir=...` 通过 **`passed=46 failed=0`**（含激活 `Ra3SkirmishBackdrop3D` 与隐藏旧 2D 底图断言，`godot.log` 0 ERROR / 0 WARNING），并完成 `v8` 中央高地与西岛基地两张 1600×900 实机截屏目检确认竖条纹 100% 清零、正版起义时刻明艳翡翠→蔚蓝果冻波光海与蕾丝浪花、自然暖灰棕沙土路、清爽翠绿草地及东南向柔边 3D 贴地接触影与 2D 建筑光影一致。
- **未验证范围**：有头交互窗口下连续拖屏/缩放动态海浪帧率与完整 1v1 长局经济平衡待玩家实机试玩确认。
