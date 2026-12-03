# v0.38 起义遭遇战地图高光校准

2026-12-03。适用范围为 skirmish_3d 的 50 张地图。取代此前 3D 地图统一 Filmic 曝光 1、白点 2 以及无调色表时沿用通用二维日光后期的做法。保留原始地图太阳方向、颜色和环境参数，未修改地图资源、HUD、玩法和存档。

## 实现

- scripts/world/ra3_world_3d_stage.gd 和 shaders/ra3_map_lookup.gdshader 在 34 张图使用零售调色表与原混合值，另 16 张混合值显式为零，仍接收闪光曝光。主视口与反射采用 Filmic 曝光 0.80、白点 4.0。两项为本项目 GPU 校准值。
- scripts/world/ra3_support_models.gd 和战场共用材质绑定。shaders/ra3_object_surface.gdshader 在透视战场取地图环境光与地表云图，按 EA Uprising Objects.fxh 的主光漫反射云影规则计算，在兼容渲染器输出前平滑压缩高光。正交预览保留原照明。与同期建筑染色、暗面补光调整一起验证，建筑高光只压缩一次。
- 原始视口已经有亮部丢失，后期进一步加重。沙漠样本关闭局部点光后近白占比基本不变。EA 的完整 SSAO、泛光及原版逐像素对照未在本次实现或验证。

## 后台验收

Godot 4.7.2 Compatibility、RTX 5060 Ti，tools/windows_isolated_desktop.py，隔离 APPDATA/LOCALAPPDATA，未激活桌面。设置 IRON_OUT 和 IRON_LIGHT_MAP，运行 res://tests/ra3_map_light_gpu.tscn。固定预建苏军基地，测量 440×325 样区，RGB 三通道均不低于 0.97 计为近白。各图原始与最终截图和日志在仓库根 .validation/light38/reference 与 accepted 下。动态云影会造成小幅浮动。

|地图|近白占比改前|改后|
|---|---:|---:|
|ra3_grinder_gulch|9.40%|0.109%|
|ra3_infinity_isle|1.88%|0.0007%|
|ra3_snow_plow|6.47%|0.134%|
|ra3_battlebase_octopon|2.68%|0%|

四图均通过近白、单通道饱和、平均亮度及调色路径断言。其余 46 图只核对配置和共享路径。clean 下 ra3_lighting_regression 28 项、ra3_scene_light_regression 12 项通过。accepted 下 ra3_material_gpu 52 个材质样本通过，包含维修无人机。未验证完整自然对局或其他显卡。

## v0.38 后续修正 · C&C4 和 RA3 同场光照

本节取代首轮仅校准 RA3 基地的覆盖结论。保持 50 张 3D 遭遇战地图的曝光、白点和原图参数。scripts/world/ra3_world_3d_stage.gd 通过同一入口给两种材质绑定环境光与地表云图。shaders/stage_lighting.gdshaderinc 复用世界坐标云影和兼容渲染器的高光压缩。shaders/cnc4_object_gdi.gdshader 参照 EA Tiberian Twilight/Shaders/DeferredLighting.fx 第 278 至 284 行，让云影影响主光的漫反射与镜面高光，保留原有金属、阵营发光和预览光照。shaders/ra3_object_surface.gdshader 的云影仍只影响主光漫反射。原有 RA3 建筑保留 0.45 起始值，其余 RA3 对象与 GDI 使用 0.25 起始值和 0.35 的高光余量，均只压缩一次。这些是 Godot 实测校准参数。

在隔离桌面执行 res://tests/dual_map_light_gpu.tscn，设置 IRON_OUT 和 IRON_LIGHT_MAP。用正常不透明战场取色，以单独渲染的模型透明度筛选像素，统计调色表之前的 3D 视口。近白要求三个通道均至少 0.97，检查占比不超过 1%、单通道饱和占比不超过 5%、平均亮度至少 0.07，并检查两套材质绑定。此口径与上节的最终画面固定矩形不同。

四图共 28 组通过，覆盖 GDI 爬行者、地堡、猎手、奥卡与 RA3 苏军基地、铁锤、米格。沙漠图近白占比中，爬行者 2.62%、奥卡 7.01%、铁锤 3.49%、米格 17.90% 均降到 0%，苏军基地约 0.41% 保持不变。暗色地图 Octopon 的铁锤和米格初始取样过于偏远，最终移到基地附近通过，不作同位置前后比较。其余地图未逐图目检，未覆盖所有单位、镜头和战斗特效组合。

后台 Godot 4.7.2、RTX 5060 Ti。仓库根 .validation/light38/dual_ref 与 dual_final 保存前后图及日志。dual_final 下 cnc4_gdi_material_regression 50 个对象、ra3_material_gpu 52 个样本通过。dual_checks 下 ra3_lighting_regression 28 项、ra3_scene_light_regression 12 项、cnc4_3d_stage_fx_regression 38 项通过。

## v0.38 最终调色 · 保留自然高光和阵营色

用户认为上一版偏灰，确认向初次修复前的观感靠拢。本节替代上文的高光压缩参数。shaders/stage_lighting.gdshaderinc 将 RA3 建筑的线性压缩起点从 0.45 调至 0.50，其余 RA3 和 GDI 从 0.25 调至 0.40，余量分别为 0.50 和 0.275。高光区采用 80% 按最亮通道等比缩放、20% 逐通道压缩。80% 是保色混合权重，不能当作原版亮度还原率。保留每图光照、云影、阴影和曝光。只修改共享材质和测量，未改玩法与存档。

tests/dual_map_light_gpu.gd 新增模型像素平均通道差与亮度标准差。原有亮度及过曝断言全部保留。沙漠图上与上次修复对比，米格平均通道差由 0.057 增至 0.099，奥卡由 0.124 增至 0.152。米格近白占比 0.57%，保留少量自然亮点。天空云影随时间变化，结果会有小幅波动。

2026-12-03 Godot 4.7.2 RTX 5060 Ti 未激活桌面运行 dual_map_light_gpu，四图 28 组通过。仓库根 .validation/light38/tone_before 和 tone_verified 为调色前后记录。tone_clean/ra3_lighting_regression 28 项、tone_reg/ra3_scene_light_regression 12 项、tone_reg/cnc4_3d_stage_fx_regression 38 项通过。并行修改期间出现过临时解析错误，相关运行未计入，以上采用的日志无报错。未逐图实拍全部地图，最终审美以玩家目测为准。
