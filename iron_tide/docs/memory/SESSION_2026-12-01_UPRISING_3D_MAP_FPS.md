# 《红警3：起义时刻》原生 3D 地图接入英雄列传 FPS 模式交接记录

- **日期**：2026-12-01
- **任务目标**：替换英雄列传 FPS/TPS 模式（`scripts/chronicles_tps/`）的程序化方块场景，建立通用《红警3：起义时刻》原生 3D 地图提取与运行时加载管线，首期以苏联战役图《摩尔曼斯克》（`camp_ep01_s02_murmansk_white`）最精华的 140m×140m 苏联极地前哨军营作为第一章第一幕《雪夜前哨要塞》实景样板验收。

## 1. 已查实的起义原生地图格式与资产来源

- **本地正版源**：`C:\Program Files (x86)\Steam\steamapps\common\Command and Conquer Red Alert 3 Uprising\Data\`
  - `MapsCampaign.big`（13 张官方战役 3D 地图）与 `MapsMultiplayer.big`（58 张对战/挑战 3D 地图）
  - `Terrain.big`（821 张原版 TGA 地表漫反射与 `_nrm.tga` 法线贴图）
  - 地图包内 `map.manifest` + `map.bin` + `map.imp` 辅以 `StaticStream.big` / `GlobalStream.big` / `WBData.big`（完整 `GameObject → W3DContainer/W3DMesh → W3DHierarchy + Texture` 与 `Road → Texture` 依赖链）
- **`.map` 二进制解析口径**：
  - BIG4 条目经一次 RefPack 解压后内含 `EAR\0` + 二次 RefPack → 标准 `CkMp` 块树。
  - `HeightMapData v6`：`u16 / 32.0` 精确对齐 `GlobalWaterSettings` 水位（摩尔曼斯克水位 `200.0`、陆地基准 `220.5`、海床低至 `100.5`）。
  - `BlendTileData v27`：`num_tiles × 9 + ceil(w/8) × h × 8` 字节后为纹理类表（`tile_val >> 2` 映射至 `first_tile .. first_tile + num_tiles`），前缀规则（`Snow_`→`tsnow_`、`Dirt_`→`tdirt_`、`Cliff_`→`tclif_`、`Grass_`→`tgras_`、`Sand_`→`tsand_`）在 `Terrain.big` 中实现 18/18 漫反射+法线 100% 匹配。
  - 坐标变换沿用既有 `cv(x, y, z) = (x, z, -y)`（保手性正交变换），物件 `angle` 直接对应 Godot `+Y` 轴 `yaw`，三角形绕序按 DirectX CW → Godot CCW 反转 `[0, 2, 1]`。

## 2. 本次实际落地内容

1. **通用起义 3D 地图批量提取管线**：[tools/ra3_mirage/import_uprising_map.py](../../../tools/ra3_mirage/import_uprising_map.py)
   - 一条命令即可从 `MapsCampaign.big` / `MapsMultiplayer.big` 任意起义地图截取指定中心与尺度的 FPS 战区，自动导出：
     - `map_meta.json`、`heightmap.json`（精确浮点高度矩阵与水位/光照参数）
     - `terrain_albedo_atlas.png` + `terrain_normal_atlas.png`（4×4 = 16 种原版地表 RGB 图集）+ `terrain_splat.png`（主/副图层索引与平滑过渡权重）
     - `roads.json` + `textures/road_*.png`（原版道路/雪地铁轨/人行道/红砖路缘样条段与贴图）
     - `props/*.json` + `textures/*.png` + `placements.json`（所有静态 3D 建筑、哨塔、营房、木屋、雪覆铁丝网、探照灯、雪松、岩石的 rest 姿态静态网格、贴图与自动分类碰撞盒）
   - 首个示范地图包已导出至 [assets/ra3/uprising_maps/murmansk_outpost/](../../assets/ra3/uprising_maps/murmansk_outpost/)（截取 `SAGE (3780..4830, 0..1050)`，`105×105` 格，按 `1/7.5` 真实 FPS 比例缩放到 `140m × 140m`，主战区 `[-46m, +46m]` 100% 安全陆地，西北外围保留 `-2.73m` 水位 / `-16.0m` 海深的北冰洋冰港景深；导出 16 层地表+法线、130 段道路/铁轨 across 9 张贴图、23/23 种静态 3D 模型共 160 个原版实例，0 缺件）。
   - 已扩展 `import_uprising_map.py` 支持矩形切片（`--span-x` / `--span-y`）与重导目录自动清理，并补齐第二幕与第三幕两张不同官方战役地图包（全 3 幕均 0 缺件）：
     - 第二幕 [assets/ra3/uprising_maps/romania_valley/](../../assets/ra3/uprising_maps/romania_valley/)：源图 `camp_ep01_s01_romania_stewart`（罗马尼亚东欧古堡河谷，`84×108` 格 = `112m×144m`，中心 `1770, 1890`，南/中三路谷底 `0.0m` 畅通、东北角连续可爬升 `0.0m → 4.1m` 缓坡、外围 `[-7.47m, +7.47m]` 立体山峰崖壁、0 水坑；16 层地表/法线、53 段原版石板泥路 across 9 贴图、26/26 种原版 3D 古堡石墙/崖壁/林木/灯柱模型共 92 实例）。
     - 第三幕 [assets/ra3/uprising_maps/vladivostok_harbor/](../../assets/ra3/uprising_maps/vladivostok_harbor/)：源图 `camp_ep01_j03_vladivostok_smith`（海参崴远东冻港，`108×90` 格 = `144m×120m`，中心 `4840, 4750`，主战区陆地平稳 `0.0m ~ +0.53m`、外围 `-2.67m` 冻海港湾水面；16 层海参崴地表/法线、156 段圣彼得堡/海参崴苏联港口街道 across 12 贴图、26/26 种原版 3D 港口建筑/路灯/军需箱模型共 57 实例）。

2. **GPU 多图层地形着色器与通用 3D 运行时加载器**：
   - [shaders/uprising_terrain.gdshader](../../shaders/uprising_terrain.gdshader)：单次 DrawCall 完成 2×2 邻格平滑双线性 16 层图集混合、带安全内边距与 `textureGrad` 防接缝渗色、法线凹凸映射与气候色调适配。
   - [scripts/chronicles_tps/uprising_map_loader.gd](../../scripts/chronicles_tps/uprising_map_loader.gd)（`ChroniclesUprisingMap`）：
     - 生成平滑法线地形网格 + 原生极速 `HeightMapShape3D` 物理碰撞体（`<1ms` 构建，与渲染网格 100% 坐标对齐）及冰原水面；
     - 沿真实地形表面生成贴地道路条带网格（按贴图合批）；
     - 通过 `MultiMeshInstance3D` 批量实例化全部原版 3D 建筑/围墙/雪松/探照灯并生成精准碰撞掩体，为战区近处的原版 `AP_WORKLIGHT01` 探照灯顶部自动挂接雪夜动态照明点光；
     - 提供 O(1) 双线性插值 `get_height_at(x, z)`、`get_normal_at(x, z)` 与 `is_walkable_land(x, z)`，并支持 `exclude_circles` 玩法净空圈防与剧情设施重叠。

3. **第一章全三幕实景替换与全员起伏地形贴地适配**：
   - [scripts/chronicles_tps/level_builder.gd](../../scripts/chronicles_tps/level_builder.gd)：新增 `_ground_y()` / `_grounded()`，第一章全部三幕正式切换为三张风格迥异的《起义时刻》官方战役 3D 实景（第一幕 `murmansk_outpost` 摩尔曼斯克雪港前哨、第二幕 `romania_valley` 罗马尼亚东欧古堡河谷、第三幕 `vladivostok_harbor` 海参崴远东冻港桥头堡），全部掩体、残骸、卡车、碉堡、路障、天启/磁暴车队、灯柱、收集物与出生点自动贴合真实起伏地表并保留净空圈与路线逻辑锚点。
   - [scripts/chronicles_tps/stage.gd](../../scripts/chronicles_tps/stage.gd)：新增 `ground_height_at(x, z)`，使敌方建筑、敌军地面/空军出生、战地建塔与友军增援、战友跟进移动、医疗包掉落及「龙卫截空」防空履带车全部自动贴合真实起伏地形表面。

## 3. 验证范围与待确认项

- **已无头隔离实测**：
  - 扩展三幕专项 [tests/uprising_map_regression.tscn](../../tests/uprising_map_regression.tscn)（[tests/uprising_map_regression.gd](../../tests/uprising_map_regression.gd)）在隔离存档 `.validation/CodexIronTideValidation/uprising_3acts_v1` 通过 **34 / 34 项全通过、0 失败、退出码 0、stderr 为空**（逐幕验证 `murmansk_outpost`、`romania_valley` 与 `vladivostok_harbor` 的高度图维度、16 层着色器、`HeightMapShape3D` 含东北 2.44m 山坡的物理射线落地误差 ≤0.30m、130/53/155 段原版道路、159/84/47 个原版 3D 实例及全部 75 组 `MultiMeshInstance3D` 原版贴图绑定）。
  - 全量 [tests/chronicles_tps_regression.tscn](../../tests/chronicles_tps_regression.tscn) 在隔离存档 `.validation/CodexIronTideValidation/uprising_3acts_full_v2` 通过 **210 / 210 项全通过、0 失败、退出码 0**（覆盖一至三幕无缝切图、全部波次与遭遇战、建塔贴地、爆破路障、天启/磁暴车队会师与 Boss 决战结算）。
- **待有头实机确认**：
  - 实机窗口下的三幕转场视觉反差（雪夜极地前哨 → 暴风雪古堡山地河谷 → 破晓海参崴冻港）、东北山坡攀爬手感、地表法线质感与整体帧率表现；后续可随时用 `import_uprising_map.py` 扩展其他英雄章节或独立起义实景选图列表。
