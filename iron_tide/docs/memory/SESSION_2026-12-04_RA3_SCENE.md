# v1.00.06.00 起义遭遇战地图的环境与场景调用

范围为 Steam 起义 1.1 的 50 张 map_mp_ 地图。取代此前全图读取第一套主光、统一云图与水下色表、只按 Buildings 目录认定民居以及水面仅有通用波浪的记录。保留 IronTide 露天矿堆、混战经济、地形融合、游戏时钟和战争迷雾规则。旧存档结构不变，新开局在八爪鱼基地追加民居，不向已保存的对局强插建筑。

## 证据和实现

- 本机零售包 MapsMultiplayer.big 的 50 份地图 SHA-256 与加载审计和本地逻辑地图一致。原版 GlobalLighting v11 的读取器 0x608620 先读时段，再按四组循环，每组三盏灯各九个浮点数。结合 LightingSettings.xsd 和 Terrain.fx，使用该时段主光和两盏无阴影漫反射辅助光。34 张图不再误取第一组。Godot 的光照和 Filmic 响应仍有差异。
- EnvironmentData 控制地表宏纹理、云图和水下色表。五份 CM 云图来自 WBData，FXDepthLutMono 与 FXCoastWaves01 来自 StaticStream。FogSettings 有两图首字段为 1，但 Common.fxh 将距离雾定义为静态关闭。在熊堡同机位验证强开会冲白，最终保留记录、关闭距离雾。独立的战争迷雾照常工作。
- 31 张图启用各自的 Bloom 强度，沿 PostFX_Bloom.scrapeh 依次降采样、三层双向模糊、逐层累加、叠回场景再调色。高、中、低分辨率采用视口的 1/4、1/16、1/64，输入为 Godot 已映射的场景，无法等同原版 HDR。无此块的地图不创建这组视口。
- StandingWaveAreas v4 全量解析 136 条，121 条有 FXShorelineDense01，其中 113 条在 17 图具有至少两点。其余 23 条不生成。按开放路径采样，使用原版波纹、粒子尺寸、寿命和间隔，将位移叠加到海洋横纵卷积前。方向、30 Hz 换算、随机序列和周期为工程近似。所有 RiverAreas 均为零计数。
- 三图 Scorch 共 132 处按原坐标与角度绘制，图集分格和尺寸沿用项目近似。Spring Fever 的 59 个 HotSpringsFX 绑定蒸汽、薄雾及环形水波，使用原贴图和近似粒子行为，未等价实现原版双层折射。
- Battlebase Octopon 有 8 座 FI_Building01 和 4 座 FI_Building02，SDK 位于 Floating_Island_FI/Props，继承 BaseCivilianStructureMedium。按 GlobalDefines 设置每座 3000 耐久、5 个驻军位，原始位置和角度追加进 structures，独立导出零售模型。旧 map_meta 的 skipped_templates 仅记录静态模型导出历史，不能据此判断运行时缺失。
- 无限岛测试跟随现有 projectile_layer 的实例节点，检查投影、隐藏和实发。调色表逐色块断言保留原容差，另查泛光实际增亮。并行代码中的 cnc4_power_fx_3d.gd 仅将 ep 的类型显式标为 Vector2，解决加载失败。

## 复核入口

仓库根运行 python -B tools/ra3_mirage/uprising_scene.py 对照原包，显式 --write 更新场景数据，追加 --textures 时重导七张贴图。沿用 python -B tools/ra3_mirage/audit_uprising_map_loading.py --report .validation/uprising-map-loading/all-maps.json 的输入。用 python -B tools/ra3_mirage/audit_scene_consumers.py --audit .validation/uprising-map-loading/all-maps.json --out .validation/uprising-scene-1204/calls.json 生成逐入口、逐函数与逐图记录。Godot 使用 tests/ra3_skirmish_ports.tscn、tests/map_render_split_regression.tscn 和 tests/ra3_infinity_isle_regression.tscn，GPU 经 tools/windows_isolated_desktop.py 运行。

## 最终验证

2026-12-04 使用 Godot 4.7.2，隔离目录 .validation/uprising-scene-1204。verified-head.log 的 50 张图无头检查 15540 项，verified.log 的 50 张图真实 GPU 检查 23590 项，verified-split.log 地图分流 55 项，verified-west.log 无限岛西侧 135 项，均为零失败，无脚本和着色器错误。GPU 使用 RTX 5060 Ti 私有桌面，没有切换输入桌面。两张开启编辑器雾标记的地图单独检查，熊堡矿区同机位画面为 bear.png 和 bearclear.png，前者是废弃的强开距离雾方案。

岸浪测试将全部路径和最大移动范围投进原位移视口，以黑底隔离通用海浪，最多 30 帧内必须连续 4 帧写入。最终读数为 0、0、0、1.742、2.387、2.496、2.486。读数为浮点位移贴图峰值，不是物理浪高。切图之初单帧读数不能证明效果缺失，未确认最初空帧的引擎内部原因。另修正并行变动中 ra3_stage_feedback.gd 四个尺寸和两个高度变量的静态类型以消除编译阻塞，未改特效数值。

原图回读与 calls.json 静态追踪复跑通过，50 份哈希相符。旧读取脚本中的挑战模式条件、桥梁事件名称和临时对象删除提示只构成线索，不能推断普通遭遇战应执行。未做满载帧率对比、原版进程动态追踪或逐图同机位人工验收。

## 覆盖边界

2,719 个静态方法、7,252 条直接调用边仅对应旧加载审计可达集合。1,647 处间接位置中 288 处定位为导入表，余下 1,350 处寄存器、5 处内存和 4 处索引寻址的实际分派未确定。未录制零售版同机位逐帧轨迹，不能断言完整还原或给出完成百分比。特殊 WaterMarshBump 与零流速在编辑器记录存在，但 Ocean.fx 独立驱动海面，未证实零售高画质使用该贴图。未确认的 BlueZoneStormSkyA、SV_SWoodPile01 及两处战役临时对象未硬套相似模型。独立 Distorter 渲染队列、挑战模式脚本启用条件、跨层通行和全图破坏行为仍需进一步实证。未发布或打包。


## 逐块追踪

地址为起义 1.1 的静态登记或已识别的虚表读取目标。共享分派和未定位项不计作已还原。

| 地图块 | 原版入口 | 工程覆盖及证据边界 |
|---|---|---|
| AssetList | 共享分派 | 零售资源引用已解析，尚未按帧证明所有资源均绘制 |
| GlobalVersion | 0x54b200 | 版本元数据，按地图块版本选解析器 |
| HeightMapData | 0x56d4d0 | 已有三维高度场及逻辑格，采样精度有差异 |
| BlendTileData | 0x608460 | 已有方向混合和图集，未做全图像素对齐 |
| WorldInfo | 0x54b1d0、0x5edc60 | 原图标识和世界设置，部分字段尚未解释 |
| MPPositionList | 0x55ac10 | 现有多人出生点和 2 至 6 人开局检查 |
| SidesList | 0x5ee910 | 使用项目阵营配置，未照搬战役阵营 |
| LibraryMapLists | 0x5ee910 | 已有库依赖解析，脚本触发未全覆核 |
| Teams | 0x5ee910 | 采用项目队伍和 AI，脚本队伍未全覆核 |
| PlayerScriptsList | 共享分派 | 存在指挥官挑战条件和临时物件删除脚本，不把出现等同启用 |
| BuildLists | 未定位 | 未定位专用读取器，生产由项目 AI 管理 |
| ObjectsList | 0x56f760、共享分派 | 补民居、温泉、焦痕，部分特殊标记未证实 |
| TriggerAreas | 共享分派 | 3 图有额外数据，未确认触发条件 |
| GlobalWaterSettings | 共享分派 | 已有默认水位与静水区优先级 |
| FogSettings | 共享分派 | 保留编辑器值，依 Common.fxh 关闭距离雾 |
| MissionHotSpots | 0x65ff30 | 本批仅 4 字节，未发现有效热点列表 |
| MissionObjectives | 0x88f710 | 本批仅 4 字节，未发现有效任务列表 |
| StandingWaterAreas | 0x5885c0 | 多边形遮罩、深度、折反射，特殊水纹绑定未证实 |
| RiverAreas | 0xaf4370 | 50 图均为零计数 |
| StandingWaveAreas | 0x6ded40 | 17 图 113 条路径写入位移，零售间接分派未完全解析 |
| GlobalLighting | 0x608620 | 四时段各三盏灯，按地图选择 |
| PostEffectsChunk | 0x630bc0 | 调色和泛光，独立扭曲队列未完整移植 |
| EnvironmentData | 0x5edcd0 | 宏纹理、云影及水下色表，前两个浮点量未强行赋义 |
| NamedCameras | 0x6084a0 | 本批仅 4 字节，未发现有效命名机位 |
| CameraAnimationList | 共享分派 | 本批仅 4 字节，未发现有效运镜列表 |
| WaypointsList | 0x8944a0 | 7 图有额外数据，未证明各路点脚本在遭遇战启用 |

## 逐图核对

时段依次为晨、午、晚、夜。岸浪列为生成路径数和排除记录数。特殊对象列只列本轮单独追踪的模板，包含未启用项。

| 地图 | 原图 | 时段 | 岸浪生成 / 排除 | 泛光 | 特殊对象 |
|---|---|---|---|---|---|
| ra3_apocalypse_mountain | map_mp_6_feasel1_ep1 | 晨 | 10 / 0 | 0.13 | 无 |
| ra3_assassins_road | map_mp_4_feasel12_ep1 | 午 | 9 / 0 | 0.22 | 无 |
| ra3_au_revoir_reservoir | map_mp_2_feasel1_ep1 | 夜 | 0 / 0 | 0.22 | 无 |
| ra3_battlebase_hexis | map_mp_6_feasel2_ep1 | 夜 | 0 / 0 | 0.27 | 无 |
| ra3_battlebase_octopon | map_mp_4_feasel5 | 晨 | 0 / 0 | 0.22 | FI_Building02 × 4、FI_Building01 × 8 |
| ra3_battlebase_quartus | map_mp_4_feasel4_ep1 | 晨 | 6 / 0 | 0.22 | 无 |
| ra3_bear_zamok | map_mp_4_feasel11_ep1 | 晨 | 0 / 0 | 0.22 | 无 |
| ra3_blitzens_back | map_mp_4_feasel1_ep1 | 晨 | 8 / 0 | 0 | 无 |
| ra3_caldera_of_chaos | map_mp_3_feasel2 | 夜 | 0 / 0 | 0.22 | 无 |
| ra3_canals_of_carnage | map_mp_2_feasel2 | 午 | 0 / 0 | 0 | CAMP_AlliedBomberAircraft_Infantry_1 × 1 |
| ra3_cold_showdown | map_mp_4_stewart_1 | 晚 | 0 / 0 | 0 | 无 |
| ra3_corporate_warfare | map_mp_4_feasel9_ep1 | 晨 | 0 / 0 | 0 | 无 |
| ra3_death_aquatic | map_mp_4_ssmith2-remix | 晚 | 0 / 0 | 0.22 | Scorch × 21 |
| ra3_desolation | map_mp_4_feasel13_ep1 | 晨 | 0 / 0 | 0.22 | Scorch × 35 |
| ra3_fire_island | map_mp_2_feasel8 | 夜 | 0 / 0 | 0.22 | 无 |
| ra3_florazon_basin | map_mp_4_feasel3_ep1 | 午 | 3 / 0 | 0.22 | 无 |
| ra3_fried_river | map_mp_3_feasel2_ep1 | 晚 | 0 / 0 | 0 | 无 |
| ra3_grinder_gulch | map_mp_2_feasel6_ep1 | 午 | 0 / 0 | 0 | 无 |
| ra3_hard_lesson | map_mp_2_feasel3_ep1 | 夜 | 9 / 2 | 0 | 无 |
| ra3_holdout_keep | map_mp_6_feasel3_ep1 | 晨 | 7 / 0 | 0.22 | 无 |
| ra3_honor_bound | map_mp_4_feasel5_ep1_sk | 午 | 13 / 2 | 0 | 无 |
| ra3_hostile_hostel | map_mp_4_black_xslice | 晚 | 0 / 8 | 0.22 | BlueZoneStormSkyA × 2 |
| ra3_industrial_strength | map_mp_2_feasel6 | 午 | 0 / 0 | 0 | 无 |
| ra3_infinity_isle | map_mp_2_rao1 | 晨 | 0 / 0 | 0.22 | 无 |
| ra3_isla_nooblar | map_mp_4_feasel8_ep1 | 夜 | 1 / 0 | 0.27 | 无 |
| ra3_island_arena | map_mp_2_feasel2_ep1 | 午 | 0 / 0 | 0.18 | 无 |
| ra3_islandgrad | map_mp_3_feasel1_ep1 | 午 | 0 / 0 | 0.09 | CAMP_AlliedBomberAircraft_Infantry_1 × 1 |
| ra3_jungle_stalkers | map_mp_4_feasel7_ep1 | 晚 | 7 / 0 | 0.09 | 无 |
| ra3_killington_cove | map_mp_2_feasel9_ep1 | 午 | 1 / 4 | 0.18 | 无 |
| ra3_kodiak_lake | map_mp_2_feasel7_ep1 | 晚 | 0 / 5 | 0 | 无 |
| ra3_last_resort | map_mp_4_feasel4 | 午 | 0 / 0 | 0.22 | 无 |
| ra3_loch_mess | map_mp_5_feasel1 | 晨 | 0 / 0 | 0 | 无 |
| ra3_mirs_landing | map_mp_2_feasel12_ep1 | 午 | 7 / 0 | 0.22 | Scorch × 76 |
| ra3_oil_slick | map_mp_4_feasel2_ep1 | 晚 | 6 / 0 | 0 | 无 |
| ra3_pool_party | map_mp_4_feasel6 | 晚 | 0 / 0 | 0.13 | 无 |
| ra3_pure_oniage | map_mp_2_feasel5_ep1 | 夜 | 2 / 0 | 0.09 | 无 |
| ra3_pyroclasm | map_mp_3_feasel4 | 晚 | 0 / 0 | 0 | 无 |
| ra3_reef_madness | map_mp_4_feasel3 | 午 | 0 / 0 | 0.22 | 无 |
| ra3_repair_bay | map_mp_3_feasel1 | 午 | 0 / 0 | 0 | 无 |
| ra3_ring_of_fire | map_mp_4_feasel7_sk | 午 | 0 / 0 | 0 | 无 |
| ra3_rival_schools | map_mp_2_feasel10_ep1 | 晨 | 3 / 0 | 0 | 无 |
| ra3_shoguns_alley | map_mp_4_feasel10_ep1 | 晚 | 0 / 0 | 0.22 | 无 |
| ra3_snow_plow | map_mp_2_feasel5 | 午 | 0 / 0 | 0.13 | 无 |
| ra3_soundless_hill | map_mp_2_feasel4_ep1_sk | 夜 | 0 / 0 | 0.13 | 无 |
| ra3_spring_fever | map_mp_2_feasel11_ep1 | 晨 | 12 / 1 | 0.22 | HotSpringsFX × 59 |
| ra3_sub_zero_hour | map_mp_6_feasel3 | 晨 | 0 / 0 | 0 | SV_SWoodPile01 × 6 |
| ra3_swimming_hazard | map_mp_6_feasel2 | 晨 | 0 / 0 | 0 | 无 |
| ra3_trench_warfare | map_mp_4_feasel6_ep1 | 夜 | 0 / 0 | 0 | 无 |
| ra3_twisted_terrace | map_mp_2_feasel8_ep1 | 午 | 9 / 1 | 0.09 | 无 |
| ra3_wrong_steppe | map_mp_promo_feasel1 | 晚 | 0 / 0 | 0.22 | 无 |
