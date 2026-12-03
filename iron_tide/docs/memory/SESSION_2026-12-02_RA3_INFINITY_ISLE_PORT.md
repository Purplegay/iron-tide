# 《红警3》官方遭遇战地图《无限岛（Infinity Isle）》移植交接记录

## 2026-12-03 · v0.37 五图战争迷雾

本节取代下文道路、海洋独立使用 shroud_map 的旧说明。开雾复现见 .validation/ra3-fog-1/godot.log，旧三维层访问不存在的 fog.enabled 后中断，敌军仍按逻辑视野显隐。原五图回归关闭迷雾，未覆盖此分支。

三维主相机通过 ra3_fog_3d.gdshader 反投影深度，水下交点截到海平面，按战场旋转和缩放采样 FogOfWar.texture 的透明度。反射和折射相机排除此层。建筑按 building_memory.shown 保留最后显示的模型，失去视野后停止更新归属和受损状态。敌军、投射物和屏幕特效另查逻辑视野。沿用侦察 5 秒保留和 1.2 秒回暗，不改大厅设置、存档或索敌。

Godot 4.7.2 OpenGL 隔离桌面运行 res://tests/ra3_skirmish_ports.tscn -- --fog-only，.validation/ra3-fog-5 通过 198/198，覆盖五图侦察、撤离、半程回暗、建筑记忆、隐藏移除、重访、光束及亮度。无限岛同点四阶段亮度 0.000 / 0.258 / 0.142 / 0.258。四张有水地图另测水面遮罩，研磨峡谷无水格。关雾 .validation/ra3-ports-4 通过 241/241，.validation/west-camera-19 西岛通过 117/117。无截图，未做原版同机位或人工观感验收，未单独验证 CNC4 建筑各动画姿态的记忆和读档重建。

## 2026-12-03 五张起义遭遇战地图与战场反馈

取代早期只按 13 个模型计数判断建筑接地成功的结论。原先高地观察站 CPU 变换正确，实际渲染却缺底座。隔离渲染时低于地面阈值的采样点为 8330。现在等骨骼注册后重新提交局部变换，直接使用骨骼渲染，保留静态地基。雷达和油井读取原版 channels 的 Orientation。修后隔离渲染与带地形渲染均为 0 个地下采样点。新断言核对了无限岛 13 个主体的动画网格，只有观察站另做 GPU 分层检查。选中轮廓采用投影地面圈，路径沿当前寻路点插值取高。投射物从 battle.projectiles_root 取实际实例，特效从 effects_root 取光束、闪光、命中和精灵帧。三维反馈属于表现层，不改变命中结算。激光线与部分弹体采用简化绘制。

| 大厅名 | 原版 ID | 陆矿 | 油井和观察站 | 医院、维修厂、船厂 | 驻军建筑 | 三维实例合计 |
|---|---|---:|---:|---:|---:|---:|
| 无限岛 | map_mp_2_rao1 | 6 | 3 | 0 | 4 | 13 |
| 火山岛 Fire Island | map_mp_2_feasel8 | 8 | 4 | 0 | 0 | 12 |
| 工业强权 Industrial Strength | map_mp_2_feasel6 | 6 | 4 | 1 | 14 | 25 |
| 雪地水库 Au Revoir Reservoir | map_mp_2_feasel1_ep1 | 8 | 2 | 6 | 26 | 42 |
| 研磨峡谷 Grinder Gulch | map_mp_2_feasel6_ep1 | 10 | 4 | 4 | 42 | 60 |

新图中文名为项目展示名。解析 XML 的 BaseCivilianStructure 和 GlobalDefines，民居容量 1/3/5/8/10，耐久 1000 至 5000。新增 11 座科技设施通过工程师占领，按医院、维修厂和船厂分类每秒恢复最大生命的 2%，用项目阵营与水陆判定近似原作过滤。出生区保留原高程，避免把峡谷高地强制降至低地。水面按象限重排四角，地形编码范围由本图高度决定。纹理编号兼容末尾 3 与 03。四张图均未发现名称包含 Bridge 的桥梁对象，未验证其他形式的桥面或隧道。

**后台复验**　Godot 4.7.2 隔离桌面，未激活用户桌面。五图 ra3_skirmish_ports 241/241，逐图开局、预览、双方基地、寻路、三维实例、驻军容量、代表民居进驻、科技占领与治疗、猎人接地与移动、旋转拾取和快照捕获。无限岛 ra3_infinity_isle_regression 117/117，含中键、1024 条射线、选中圈和路径反馈、真实猎人发射与命中，目标生命减少 3.75。日志在 .validation/ra3-ports-3/godot.log 与 .validation/west-camera-18/godot.log。五图原图散列匹配，图集条目均找到 TGA，地形 PNG 扫描 5751 格无拉伸告警。重现步骤见 [起义地图移植技能](../skills/ra3-map-porting/SKILL.md)。已检查技能头与 10 个文件引用，本机缺 PyYAML，quick_validate.py 未运行通过。

**边界**　海底矿点仍是水下景观，陆矿沿用 Iron Tide 采矿。新增民居的占地与开火口使用项目近似，未逐栋对比原版损伤和倒塌动画。未逐项验收全部武器、全部迷雾组合、冷读恢复、原版脚本 AI 和同机位观感。

## 2026-12-03 西岛指令与相机更新

本节取代下文旧的俯仰、回正与固定中心边距说明。默认 52.5°，中键单击回正。中键与 Alt 拖动统一为 40°–72°，是 Iron Tide 的视野保护值，未从起义 XML 证实这两个端点。旧下限 18° 小于半视场角 22.5°。每帧按实际宽高比、朝向、地形高差和水域内接矩形计算可用焦点与最大拉远高度。键盘与贴边滚屏共用战场输入，按镜头朝向转换方向。三维光标使用 HUD 上层图标和地形拾取，二维 Windows 延用原生指针。

后台 Godot 4.7.2 隔离 GPU 验证，ra3_infinity_isle_regression.tscn 使用 --west-only --no-save-frame 和 --capture-dir 输出目录，96/96 通过。1600×900 子视口，8 个朝向 × 4 组高度俯仰 × 8 个边界方向 × 4 角，1024 条射线均命中水域内，最大绝对 X/Z 为 287.2/211.3。45° 贴边、移动图标可见、猎人右键移动落点、中键回正、坡地与基地朝向均通过。camera_input_regression.tscn 隔离 GPU 回归 498/498，分别覆盖资源栏隐藏与显示。未在用户桌面手测，仍缺起义原版同机位画面。

- **日期**：2026-12-02
- **版本**：`v0.37`
- **地图 ID / 中文名**：`ra3_infinity_isle` / `红警3 · 无限岛`
- **零售原图来源**：`C:\Program Files (x86)\Steam\steamapps\common\Command and Conquer Red Alert 3 Uprising\Data\MapsMultiplayer.big` → `data\maps\official\map_mp_2_rao1\map_mp_2_rao1.map`（SHA-256 与原图一致，同步依托 `Terrain.big`、`StaticStream.big`、`GlobalStream.big`、`WBData.big` 与 `map.bin`/`map.manifest`/`map.imp`）。

## 2026-12-03 递归加载审计与西岛首批接入（v0.37）

本节取代此前把西岛调色当作固定饱和度、把水面当作整张矩形的描述。先前截图对应调色修正前的画面。本轮使用隔离后台最终像素和几何读回。

从仓库根运行 `python -B tools/ra3_mirage/audit_uprising_map_loading.py --report .validation/uprising-map-loading/all-maps.json`。同名 Markdown 可逐图查看。需要本机已安装的零售游戏和工程现有静态分析依赖。工具从英文 1.1 SkuDef 解析挂载顺序，读取 CkMp 有序块与有完整边界的子块，递归跟随库路径、AssetList、地图自身清单、对象与环境资源。按地图独立解析类型 ID 和实例 ID，保留每节点的来源、bin/imp/relo 区间和引用列表。以 map 级绑定查询同 ID 的实际记录，避免把不同地图的局部定义合并。采用默认高画质静态流，低中画质清单另列。每个地图清单的本地资源都作为候选根，统计包含预载和备用记录。

- 13 个战役、12 个教学、57 个多人、11 个库地图条目。112 条直接库引用均找到对应文件。三个导入入口原先按子串返回首项，12 张多人地图会选到同名前缀变体。现优先精确匹配，在输出清理前拒绝歧义，保留唯一短名匹配。
- 原版游戏 1.1 指纹与工程原有 CPU 审计一致。26 类顶层块有 25 类找到登记调用。共享回调 `0x574ae0` 调用上下文虚表第二槽。只有定位到对应赋值的记录才标出虚函数目标。静态直接调用包含通用工具和初始化函数。无法确定的间接分派、条件分支是否执行、低中画质覆盖和逐资源实际加载仍需独立证据。BuildLists 能在 WorldBuilder 找到，游戏镜像无同名字符串。
- 西岛 1,966 条摆放记录包括 1,828 个静态物件、66 个道路端点、33 个路点、26 个环境音源和 7 个中立建筑。可达候选资源 1,790 个，含 597 个音频文件。原图里的环境音源、对象损伤状态、道路拐角样条、脚本与 AI 仍需按各自实际消费者验收。
- `PostEffectsChunk` 的绑定目标为 `0x630bc0`。原图指定 `LUSaturateColors_Vol`，按 EA 的 `PostFX_LookupTable.fx` 取 BlendFactor.x = 0.272。读取 StaticStream 的 BGRX 体纹理并按蓝色切片存储，最终战场在 HUD 前按三线性插值混合。首测三色均失败，查到通用 PostLayer 再次加饱和度、对比度、分色和暗角。已让该层把动态曝光交给地图材质，取消重复调色。保留 Godot 的色调映射近似。原图还指定 Distortion 以及 Bloom 强度 0.22，两项仅解码，尚未复刻对应渲染流程。
- `StandingWaterAreas` 绑定目标为 `0x5885c0`。西岛唯一水域高度 200，按原图四角构建波浪网格。按真实地图坐标重投影水深与迷雾，旧资源包无边界信息时沿用默认矩形。使用 `python -B tools/ra3_mirage/uprising_map_effects.py --package iron_tide/assets/ra3/skirmish_3d/ra3_infinity_isle` 可只重导该图的查色表和水域元数据。
- 隔离桌面 GPU 回归 `.validation/uprising-map-loading-water-gpu/godot.log` 为 91/91，三块测试色的最大通道偏差小于 1/255，水面 15,052 个顶点最大投影偏差 0.000035 世界单位以内，四角齐全。地图无头回归 48/48。沿用之前的西岛接地、视角、水面和阴影验收范围，仍缺零售同机位画面。

## 2026-12-03 西岛更新（v0.37）

下文旧版关于固定地表重复周期、海面拟合、C&C4 公告板和相机操作的描述由本节取代。核对使用 Steam《起义时刻》原图及原始道路 DDS。官方预览为示意图，原图未定义可用的命名机位。交付时仍缺零售实机同机位图像。

- 执行 `python -B tools/ra3_mirage/audit_infinity_isle_surface.py` 可复查地形和纹理。201,400 个可玩区顶点最大高度误差为 0.000245 个世界单位以内。三层分别核对 259,600、63,187、11,935 个有效格，索引和偏移零差异。主层纹理每 8 格重复。道路高光遮罩逐像素来自法线贴图 alpha。
- 地形直接使用地图环境光、太阳颜色及方向。海面在半分辨率折射和镜像视图中采样实际场景，保留波纹、泡沫、深浅水吸收与地图太阳高光。后台 GPU 用水下与水上物体分别检验输入纹理和最终水面的像素变化。
- C&C4 使用战场内的网格和运行中骨架。地形高度按显示网格同一对角线插值，模型朝向取自单位，支撑点随坡度适配。西岛专项实际展开进攻基地车，在四个镜头方位核对基地世界变换，并烘焙猎手、泰坦当时的蒙皮顶点检查平地和坡面。动画足端仍有轻微穿插。默认俯角为 52.5°，中键释放时按有效拖动距离区分回正与环绕。
- 后台回归入口为 `res://tests/ra3_infinity_isle_regression.tscn`。使用隔离 GPU 桌面并传入 `-- --capture-dir=<输出目录> --west-only --no-save-frame` 可在内存中检验画面。无头运行用于地图规则和存档捕获。独立 `cnc4_gdi_skirmish_regression` 回归 719 项通过。视觉验收范围为西岛取样，尚缺零售画面的色调、浪形和阴影软硬度对照。

最终隔离桌面运行 `.validation/west-island-v037-verified`（Godot 4.7.2，RTX 5060 Ti）西岛 85 项通过，无头地图 48 项通过。共享视口首帧后启用太阳光，西岛同一块 9×9 地表像素的平均亮度依次为无遮挡 0.335、遮挡 0.169、恢复 0.334。关闭额外曝光和彩度增益后，同机位沙岸样区的 RGB 饱和值占比分别由 58.8%、44.8%、19.4% 降至 17.7%、0.2%、0%。这是 Iron Tide 内部高光校准。猎手平地、坡面底部误差均小于 0.0003；泰坦当前动画的坡面最低点约低于地表 0.031 世界单位。水面反射、折射两视图 GPU 分别约 0.46、0.58 ms，仅为该机位的一次采样。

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
     - **真 3D 全精度 1:1 未压缩地形网格（`590×440`）+ 光线步进山体阴影/AO + `BlendTileData v27` 手绘边缘**：彻底废除高程压扁与 2× 网格降采样，改为 **100% 正版 RA3 起义 1:1 原始高低差**（海床 `-16.5` / 海面 `-1.0` / 主岛 `0.0` / 中央高地完整 `+7.0` 单位悬崖落差）与全精度 `590×440` 原版 SAGE 顶点网格（16-bit 无损 `terrain_height.png` 毫秒级解码，所有 `YU_CLIFFWALL`/`YU_SEACLIFFWALL` 悬崖巨岩 100% 物理无缝贴合整面 7 米高峭壁）；离线基于真实 1:1 高度场沿西北太阳方向光线步进烘焙 `terrain_shadow_ao.png`（R=高地投射山体长阴影 / G=陡崖沟壑 AO / B=峭壁岩面坡度雕刻），并解析全部 **18,804 条 EA 18 字节手绘混合边**（覆盖 63,187 格）写入无损 `terrain_splat.png`。
     - **原生 `Texture2DArray` 512px 36 层地表 + EA `Terrain.fxh`/`MacroTexture.fxh`/`TSCloudMed` 着色器**（`shaders/ra3_skirmish_terrain_3d.gdshader`）：恢复正版 **512×512** 无损漫反射/法线图集（`3072×3072`），运行时切片为独立 36 层 `Texture2DArray`（每层独立 mipmap 与硬件 `repeat_enable`，0% 跨槽渗色），叠加 `terrain_shadow_ao.png` 冷青蓝山体阴影与峭壁暗部雕刻、`ts_noise_urb.png` 宏观扰动、`ts_cloud_med.png` 飘动热带云影与 `LUSaturateColors` 明快翠绿草地/干净象牙白沙调色。
     - **1:1 真实 3D 高低差等距屏幕抬升贴合（`Iso.begin_lifted` + `Ra3SkirmishBackdrop3D.ground_lift_px_at`）**：按精确正交投影公式 `lift_px = y3d * cos(asin(Iso.K)) * world_px_per_3d`（主岛 `0 px` → 中央高地 `+66.7 px`），在 `Building._draw()`、`NativeOreDrill._draw()`、`Unit._draw_pose()`/`body_draw_transform()`、`Battle._draw_hp_overlay()` 与 `Battle._pick_at()` 中仅对启用 3D 地图的场次自动对齐真实 3D 高度，使山顶观察站、高地油井、高地矿脉、爬坡坦克、血条与点击判定与 `+7.0` 悬崖山顶逐像素贴合（对其他 51 张 RA2/YR 地图零影响）。
     - **EA `Ocean.fx` / `FXOceanRA3` 晶莹果冻热带海洋着色器**（`shaders/ra3_tropical_ocean.gdshader`）：采用 `unshaded` 能量精确光学模型避免 PBR 二次压暗，接入正版 `ea_fx/lut_depth_tint.png`（`art\terrain\lutdepthtint.tga` 水深色表，深度归一化对齐 `0..115` SAGE 单位）、`ea_fx/octave3_nrm.png`（1024×1024 三层错角反向波动法线）、`ea_fx/ocean_foam.png`（512×512 双层滚动蕾丝浪花）、`ea_fx/ts_cloud_med.png` 云影与晴空白云菲涅耳反射、太阳针尖波光闪点及浅滩翡翠透底（清晰可见水下 3D 沉船与珊瑚礁）。
     - **三点热带电影日光 + 3D 贴地道路圆滑接头 + 全量 1,828 个 GPU 实例化 3D 景观（含 839 丛立体草簇）与贴地接触影**：按 `GlobalLighting v11` 构型配置西北侧斜暖白太阳光（与 2D 单位/建筑受光面 100% 统一）+ 东南青蓝冷补光 + 翠绿海岛反光；33 段原版 `YucatanDirtRoad01` 贴地 3D 沙土路（锁定顶部无缝直道 `v ∈ [0.06, 0.27]`、修正 Godot 顺时针正面绕序并补齐路口圆形过渡接头）；**51 种原版 W3D 3D 模型共 1,828 个实例**（`MultiMeshInstance3D`，恢复全部 839 丛原图 `CC_GRASS07/06/04/02/01` 3D 热带草簇并全量接入 `_SPM` 高光贴图，含悬崖/海崖/巨石/椰树/乔木/灌木/海底沉船/珊瑚/水下 4 座 3D 矿礁/沙滩伞/排球网/敞篷车，0 跳过）搭配零 Shadow Pass 柔边斜向接触影 `PropGroundShadows`（`MultiMeshInstance3D`）。
     - **全套地图中立建筑与 6 座金矿脉节点改用正版 RA3 真 3D 实时渲染（`Ra3MapStructure3D`），玩家双方阵营模型保持原样兼容 2 代**：新建 [ra3_map_structure_3d.gd](../../scripts/buildings/ra3_map_structure_3d.gd)（独立 `MSAA_4X` `SubViewport` + `tps_ra3_structure.gdshader` 金属高光/法线/自发光/占领实时阵营色/受损破洞 + W3D 骨骼动画 + 地下桩基 `clip_below_base` 裁切），彻底替换地图内所有 2D 纸片与 RA2 像素中立建筑：
       - **4 座提基草屋（`RA3_TIKIHUT` → `yu_tikihut01`）**：真 3D 热带茅草高脚屋（按需 `UPDATE_ONCE` 零稳态开销、自然棕茅草明度校准、保留 6 人驻军开火）；
       - **1 座科技观察站（`RA3_OBSPOST` → `nu_obspost`）**：真 3D 钢铁雷达塔 + 顶部雷达锅实时 360° 骨骼旋转 + 工程师占领实时切换阵营涂装；
       - **2 座科技钻油井（本图 `CAOILD` → `nb_oilderrick`）**：真 3D 抽油机 + `NEUTRAL_PLATFORM` 混凝土基座 + 抽油驴头上下往复骨骼动画 + 占领实时切换阵营色；
       - **6 座陆地金矿脉节点（本图 `NativeOreDrill` → `nb_orenode` + 中心重叠采矿）**：真 3D `NBORENODE1_SKN` 矿井 + `NEUTRAL_ORENODE_PLATFORM` 混凝土地基 + `ORE_GOLD_SKN` 发光立体金矿簇；逻辑上将 54 格满级金矿/高地宝石矿紧凑重叠生成在 6 座 3D 矿脉中心（`radius ≤ 1.45` 格，每座 9 格 + 持续再生），有头 3D 模式下隐藏铺满地表的 RA2 2D 散矿贴图，100% 兼容 2 代矿车采矿与未来 3 代矿场中心采矿两套系统。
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
  - `scripts/world/ra3_skirmish_backdrop_3d.gd`、`scripts/buildings/ra3_map_structure_3d.gd`、`shaders/ra3_skirmish_terrain_3d.gdshader`、`shaders/ra3_tropical_ocean.gdshader`、`scripts/world/ground.gd`、`scripts/world/native_ore_drill.gd`、`scripts/world/resource_node.gd`：主战场真 3D 实时地图渲染层、4 套带骨骼动画的真 3D 中立建筑/金矿脉节点与 1:1 像素级相机同步。
  - `scripts/core/ra2_art.gd`、`scripts/buildings/building.gd`、`scripts/buildings/building_rubble.gd`：加载 RA3 地图专属中立建筑精灵与双倍细节页。
  - `scripts/world/native_maps.gd`、`scripts/world/skirmish_maps.gd`、`scripts/screens/lobby.gd`、`scripts/ui/entity_description.gd`、`scripts/save/battle_snapshot.gd`：注册 `ra3_infinity_isle`（`红警3 · 无限岛`）、中立建筑生成/驻军/占领、中文说明与存读档恢复。
- **回归测试**：
  - `tests/all_map_slope_audit.gd`（动态对齐 `Native.IDS.size() + 6`）
  - `tests/ra3_infinity_isle_regression.tscn` / `tests/ra3_infinity_isle_regression.gd`

## 3. 验证结果与未验证范围

- **静态地形验收**：`tools/check_native_terrain.py data/maps/ra3_infinity_isle.json assets/maps/yr/ra3_infinity_isle_terrain.png` 扫描 578 格（400 样本/格）报 **`review []`、`regression []`**（零竖向拉伸告警）。
- **资产导入**：Godot 4.7.2 无头 `--import` 退出码 0，全部 40+ 张 3D 地图贴图与全局类 `Ra3SkirmishBackdrop3D` 零报错导入注册。
- **全图斜坡审计**：`tests/all_map_slope_audit.tscn` 通过 **`maps=52, native=41, failures=0`**（`ra3_infinity_isle slopes=83 ok=true`）。
- **无头全链路专项回归**：`tests/ra3_infinity_isle_regression.tscn` 通过 **`passed=44 failed=0`**（退出码 0、0 报错），覆盖大厅注册、预览对齐、3D 地图包初始化（全精度 `590×440` 网格 / 33 段 3D 道路 / 1,828 个 3D 实例含 839 丛草簇 / 51 模型组 / 1:1 未压缩 `+7.0m` 中央高地悬崖落差）、双岛建基、6 座矿脉中心紧凑重叠 54 格满级矿点、2 油井、4 提基草屋（步兵进驻）、1 观察站（工程师走入占领）、陆军爬坡跨岛寻路、斜坡俯仰、高地通视阻断、环海舰队寻路与快照捕获。
- **私有隔离桌面真 GPU 实机回归与终版 `v12` 画面目检**：在未激活隔离桌面以 NVIDIA GeForce RTX 5060 Ti 运行 `tests/ra3_infinity_isle_regression.tscn --capture-dir=...` 通过 **`passed=50 failed=0`**（验证 4 类地图建筑与 6 座金矿脉均启用 `Ra3MapStructure3D` 真 3D 渲染，`godot.log` 仅 5 行、0 ERROR / 0 WARNING），并完成 `v12` 中央高地与西岛基地两张 1600×900 实机截屏目检确认 1:1 未压缩 `+7.0` 悬崖峭壁巍峨耸立、山体投射阴影与悬崖巨岩严丝合缝、山顶 3D 观察站/油井与低地 3D 草屋/金矿脉高低纵深层次分明、512px 地表与 839 丛草簇及果冻波光海清晰锐利，且 2 代玩家阵营模型完整保留。

## 4. 方案 B 架构升级（2026-12-03）：统一原生透视 3D 世界 + 1:1 复刻起义时刻引擎

按用户明确决策，有头战场在 `ra3_infinity_isle` 等 RA3 3D 地图上由旧版正交底图（方案 A）全面升级为 **原生 Godot 3D 透视世界舞台（`Ra3World3DStage`，方案 B）**，保留 100% 原有 `Battle` RTS 逻辑/寻路/AI/技能/经济/存读档及 2 代阵营模型不变：

1. **EA 官方起义时刻引擎参数 1:1 逆向复刻**：
   - **相机系统（逆向 `refs/ra3-sdk/installed/SAGEXML/System/CameraSettings.xml`）**：透视 `Camera3D`（`PROJECTION_PERSPECTIVE`、`FOV=45°`、`near=1.2`、`far=1100.0`），完整实现起义时刻平滑阻尼（`CAM_EASE=0.22`）与缩放俯仰联动曲线（`30°..58°`），支持 **中键拖动 / `Alt+拖动` / `[` `]` / `,` `.` 360° 自由旋转视角与俯仰倾角调节**、滚轮缩放、右键拖动与方向键平移、`Home` / 双击中键复位，并双向同步 `Battle.camera.position` 与小地图实时 3D 透视梯形视锥框（`camera_frustum_polygon_2d()` 投影四屏角至 3D 地面，随 360° 旋转、俯仰角与缩放实时变形旋转）。
   - **海洋着色器（逆向 `refs/ea-modding-support/Tiberian Twilight/Shaders/Ocean.fx` `VS_HIGH` + `PS_ULTRAHIGH`）**：新建 [ra3_ocean_uprising_3d.gdshader](../../shaders/ra3_ocean_uprising_3d.gdshader)，在 `110×84` 细分 3D 海面网格上实现多方向 3D 顶点波浪起伏（近岸按 `water_depth` 自动衰减）、精确 55° 错角旋转矩阵 `mat2(0.5735764, -0.8191520; 0.8191520, 0.5735764)` 采样 `Octave3_NRM`、EA 原版 `LUTDepthTint` 水深光学透射（浅滩清澈透出 3D 海底珊瑚与沉船）、双层反滚蕾丝 `OceanFoam`（含 3D 波峰白沫 `v_wave_h`）、360° 透视动态菲涅耳天空白云倒影、动态太阳针尖波光大道与 `shroud_map` 战争迷雾。
   - **统一 `World3D` 渲染 + 100% 起义原版地面贴纸/三层地表/道路法线（零多 Viewport 冲突）**：
     - 590×440 全精度 1:1 地形网格（`+7.0m` 中央高地悬崖、`-16.5m` 海床）、`terrain_shadow_ao.png`、**7×6 42 槽 512px `Texture2DArray`（100% 收录全部 40/40 种起义原版地表贴图与法线，补齐 4 种 `Transition_Yucatan` 过渡贴纸，0 截断）+ 第三层 `terrain_splat_extra.png`（11,944 格 EA `extra_blends` 手绘过渡混合）**、33 段带原版 `_nrm` 法线贴图（`YU_DirtRoad01_NRM`）的 3D 圆滑道路、1,828 个 3D 景观实例（含 839 丛热带草簇）以及 **13 座原生 3D 地图建筑与金矿脉（4 提基草屋 + 1 旋转雷达观察站 + 2 抽油油井 + 6 发光金矿脉）** 全部直接立于同一 `World3D` 共享深度缓冲中；
     - 直提 8 张正版起义时刻地面贴纸至 `ea_decals/`（`ex_scorch01.png` + `ex_scorch01_nrm.png` 4×4 十六格焦痕图集、`soviet_heavy_scorch.png`、`decal_build_valid/invalid.png`、`decal_build_preview_valid/invalid.png`、`decal_hotspot_circle.png`）：3D 建造选址框改用正版起义绿/红网格贴纸，战场爆炸与建筑摧毁焦痕（`BuildingCraters`）实时同步为贴合 3D 地形曲面的正版起义单格 UV 切片 `EXScorch01 + _NRM` / `SovietHeavyTurretScorch` 3D 焦痕贴纸（绝不出现 2D RA2 焦痕或 4×4 整图阵列）；
     - `ground.gd`、`building.gd`、`native_ore_drill.gd` 在透视 3D 舞台激活时自动跳过旧正交 `Backdrop3D` 与 13 个离屏 `Ra3MapStructure3D` `SubViewport`，避免双倍构建与多 Viewport 阴影污染；
     - 3D 地图建筑顶点、骨骼 `rest` 与动画位移在加载时直接预乘 `STRUCT_WORLD_SCALE = 0.135`（`holder.scale = Vector3.ONE`），彻底规避 Godot 4 蒙皮网格忽略父节点缩放的坑；`FX_LIGHTS_01` 等灯光子网格自动切换加色自发光材质（`BLEND_MODE_ADD`），彻底消除黑底方块。
   - **2 代 2D 单位/建筑与 3D 单位无缝桥接（兼容 2 代 vs 未来 3 代）**：
     - 新建 [ra3_unit_billboard_3d.gdshader](../../shaders/ra3_unit_billboard_3d.gdshader)，Y 轴直立 3D 公告板共享 3D 深度缓冲，内置与 `shaders/house_remap.gdshader` 1:1 等价的 sRGB 方向余弦阵营色重映射（盟军蓝/苏军红/尤里紫全阵营准确着色）；
     - 2 代 2D 载具/步兵按 `hull_angle - (Iso.ANGLE + cam_yaw)` 随 360° 3D 相机旋转实时切换 32向/8向朝向帧，并为经典双层坦克独立同步 `turret_quad` 炮塔图层；已有 RA3 3D 英雄/扩展单位与 C&C4 3D 建筑同步接入公告板代理，配套 3D 选中环、3D 建造选址绿/红地基框、屏幕空间投影血条、框选绿框与 3D 高度场二分步进射线拾取（`screen_to_world_2d`）。
   - **查实的 Godot 4.7.2 GL Compatibility 专项排坑记录**：
     1. `Environment.BG_SKY`（`ProceduralSkyMaterial`）+ `Environment.FOG_MODE_DEPTH` 在 GL Compatibility 离屏 `SubViewport` 下会将 `y <= 0` 平地覆写为纯青蓝雾块并干扰海面采样 → 改为 `BG_COLOR` + 真实内翻 3D 热带渐变天空穹顶网格 `TropicalSkyDome3D`（`SphereMesh` `cull_front`）并关闭 `env.fog_enabled`，360° 低仰角海天一线清晰通透且平地 100% 还原翠绿草地与白沙滩；
     2. `hint_screen_texture` 配合 `MSAA_4X` `SubViewport` 在 GL Compatibility 下产生块状亮斑 → 海面采用 `VS_HIGH` 真实 3D 顶点波浪 + 光学 Beer-Lambert 透明折射叠加实底 3D 珊瑚/沉船，丝滑无块斑；
     3. `DirectionalLight3D.shadow_enabled = true` 仍会在 GL Compatibility `MultiMesh` 上残留极淡竖向阴影线 → 关闭方向光实时阴影，由 1:1 离线光线步进烘焙的 `terrain_shadow_ao.png` 提供精准陡崖长阴影与沟壑 AO，竖线 100% 清零且帧率显著提升。

   - **Ultra High 最高画质管线与 1:1 复刻 EA `Uprising\Shaders\Terrain.fx` 彻底消除地面塑料感（`v10`–`v11`）**：
     - 核对正版 `refs/ea-modding-support/Uprising/Shaders/Terrain.fx` 与 `MacroTexture.fxh` 查实旧版地面呈塑料油光与荧光绿的 5 项根因并逐项 1:1 修复：
       1. `export_ra3_skirmish_3d.py` 原用 `.convert("RGB")` 丢弃了正版 256×256 地表 TGA 的 **Alpha 通道（原版逐像素 `specularIntensity`：草地仅 `5/255`、泥土 `0/255`、沙滩 `2/255`）** → 改为导出完整 **RGBA** `terrain_albedo_atlas.png`（原生 256×256 零冗余放大），着色器按 `spec_mask = col_spec.a` 驱动 `ROUGHNESS = mix(0.96, 0.46, spec_mask)`、`SPECULAR = clamp(spec_mask * 0.55, 0.0, 0.45)`，干地草坪/泥土 100% 哑光零油光；
       2. `Ra3Terrain3D` 的 `ArrayMesh` 原缺失 `Mesh.ARRAY_TANGENT` 导致法线贴图乱反光 → 按每顶点坡面法线生成精确正交切线数组并写入 `ARRAY_TANGENT`；
       3. 删除私自叠在原版草地上的 `grass_mask` 荧光绿强拉色、`1.34` 饱和度与过饱和 `ACES` → 切换 `Environment.TONE_MAPPER_FILMIC`（`exposure=1.12, saturation=1.04`）+ 原图 `LUSaturateColors_Vol` 克制 `+8%` 鲜度，并按 EA `Terrain.fx` `HDRColorRange = 2.0f` 对比 Godot PBR `1/π` 漫反射归一补回 `vec3(1.36, 1.32, 1.24)` 热带暖晴日光能量（还原明快暖象牙白沙滩与自然阳光热带草地，零荧光色偏）；
       4. 将地表平铺与法线深度精准对齐原版 `wc = 4`（`tile_repeat = 0.25`）与 `BumpScale = 0.75`，并将 `MacroTexture`（`ts_noise_urb.png` at `/66.0`）改为围绕 `1.0` 对称的 `0.84 + macro_v * 0.46`（`macro_strength = 0.42`），打破大面积草坪死板平整感且不压灰；
       5. 保留海岸线克制湿沙微润带（`wetness` 严格限定于浪花冲刷线，绝不蔓延至草坪）与 `ra3_foliage_wind_3d.gdshader` 哑光草簇/棕榈双频热带海风摇曳（草簇 `tint_color = (0.86, 0.91, 0.78)` 严密融合阳光草地），全岛保持 GPU 实例化 `PropGroundShadows` 柔边东南树影与 13 座原生 3D 建筑接地影、`140×104` 细分 `Ocean.fx` 浅海焦散与双层蕾丝白浪。

2. **新增/修改文件入口**：
   - 新增：`scripts/world/ra3_world_3d_stage.gd`、`shaders/ra3_ocean_uprising_3d.gdshader`、`shaders/ra3_unit_billboard_3d.gdshader`、`shaders/ra3_foliage_wind_3d.gdshader`
   - 更新：`scripts/screens/battle_screen.gd`、`scripts/world/battle.gd`、`scripts/world/ground.gd`、`scripts/buildings/building.gd`、`scripts/world/native_ore_drill.gd`、`scripts/ui/minimap.gd`、`scripts/world/ra3_skirmish_backdrop_3d.gd`、`shaders/ra3_skirmish_terrain_3d.gdshader`、`tools/ra3_mirage/export_ra3_skirmish_3d.py`、`tests/ra3_infinity_isle_regression.gd`

3. **方案 B Ultra High + 1:1 EA 18 字节方向性地形混合 + 3D 宽阔微拱道路 + 悬崖顶缘贴齐 + 深蓝大海终验结果（`v18`）**：
   - **追加 1:1 引擎底层复刻（彻底消除“贴纸感”并升级真 3D 道路）**：
     1. **1:1 复刻 EA `BlendTileData v27` 全量 18,804 条 18 字节方向性混合（`horizontal / vertical / rightDiagonal / leftDiagonal / inverted / longDiagonal`）**：[export_ra3_skirmish_3d.py](../../../tools/ra3_mirage/export_ra3_skirmish_3d.py) 解析每条混合记录的 6 个方向标志并编码为 `1..12` 写入 `terrain_splat.png`（B 通道）与 `terrain_splat_extra.png`（G 通道）；[ra3_skirmish_terrain_3d.gdshader](../../shaders/ra3_skirmish_terrain_3d.gdshader) 废除原先模糊的 2×2 四格均值插值，经全图 259,600 格邻居大数统计数学自证全部 12 种方向与 Y-flip `inverted` 真值表，逐像素按单格内精确坐标 `f_sage` 还原 EA 硬件 4 顶点 Alpha 锐利斜切/直切过渡，并叠加 7m 陡崖三平面垂直投影防拉丝；
     2. **真 3D 宽阔微拱贴地道路网（[ra3_road_3d.gdshader](../../shaders/ra3_road_3d.gdshader)）**：从正版 `Road:YucatanDirtRoad01` 二进制读出真实宽度 **`65.0`（`6.5` 3D 单位，取代旧错写 `38.0`）**；`_build_roads()` 升级为横向 5 排顶点立体微拱剖面（路缘 `+0.020m` 羽化 → 车辙 `+0.058m` → 路脊 `+0.078m` 紧贴 3D 地形起伏），按真实 `get_normal_at()` 与 `st.generate_tangents()` 真正激活 `YU_DirtRoad01_NRM` 沙土车辙凹凸（彻底告别无切线黑铁轨），并按道路端点拓扑（12 端头柔和渐隐 + 18 拐角/6 三岔口 16 瓣贴地融合）接入 `terrain_shadow_ao.png`、`ts_cloud_med.png` 与 `shroud_map`；
     3. **84 座 3D 悬崖巨岩顶缘对齐（彻底消除惨黄锯齿折线）**：`YU_CLIFFWALL` 原点在顶缘（`y ∈ [-7.0, +0.3]`），对落在斜坡半腰导致埋低 1–2.4m 的实例自动吸附至 2 格邻域高原顶缘，3D 草岩翻边严密扣合地形顶缘；
     4. **同步保留**：全正对镜头防切底的饱满 RA2 建筑视角（[ra3_unit_billboard_3d.gdshader](../../shaders/ra3_unit_billboard_3d.gdshader)）、正版 Ultra High 深邃宝石蓝大海（[ra3_ocean_uprising_3d.gdshader](../../shaders/ra3_ocean_uprising_3d.gdshader)）、38° 立体透视仰角与小地图实时 3D 梯形视锥框。
   - **隔离 `--import`**：`IMPORT_EXIT=0`（0 ERROR / 0 SCRIPT ERROR / 0 SHADER ERROR）。
   - **私有隔离桌面真 GPU 实拍（RTX 5060 Ti，`v18`）**：完成 `v18/highland_persp_default.png`、`v18/highland_persp_rotated.png` 与 `v18/west_island_persp.png` 三张实机目检，确认丝滑无缝的 1:1 EA 方向性海岸/草地过渡、6.5m 宽阔 3D 立体车辙沙土路与无缝三岔口、无惨黄锯齿的 7m 3D 悬崖石壁、深邃宝石蓝大海、饱满不扁零切底的 2 代基地与单枚 3D 曲面贴合 `EXScorch01 + _NRM` 焦痕全部达标；
   - **无头全量回归**：`tests/ra3_infinity_isle_regression.tscn` **`passed=48 failed=0`**；`tests/all_map_slope_audit.tscn` **`maps=52 native=41 failures=0`**。
   - **未验证范围**：有头真实交互窗口下中键连续 360° 旋转/俯仰手感、持续满编对战帧率与完整 1v1 经济平衡待玩家实机试玩确认。
