---
name: ra3-map-porting
description: 将《红色警戒3 起义时刻》零售遭遇战地图移植到 Iron Tide，或复核已有地图的资源、三维场景、地形、驻军、科技设施、相机和实际对局。适用于 RA3 地图导入和回归，不用于尤复地图或单独移植单位。
---

# 起义遭遇战地图移植

涉及移植或一致性复核时，结合[跨游戏迁移审计](../game-porting-audit/SKILL.md)。从地图清单和局部覆盖出发，追踪地形混合、共享材质、场景对象与通行数据，核对实际载入的关卡和机位。

在 IronTide 仓库根目录执行命令。先读 `iron_tide/docs/memory/SESSION_2026-12-02_RA3_INFINITY_ISLE_PORT.md` 的最新记录和 `iron_tide/docs/memory/TERRAIN_PORT_GATE.md`。涉及桥梁再读 `BRIDGE_PORTING.md`。使用已安装的零售游戏、已有 Python 环境和 Godot，默认后台验证。输出到独立的 `.validation` 子目录，避免覆盖用户存档。

## 选图与来源

1. 从 `MapsMultiplayer.big` 的实际条目选图。用 `tools/ra3_mirage/import_uprising_map.py` 的 `resolve_map_key` 精确匹配完整文件名。裸 ID 和带 `_ep1` 的图常重名，禁止前缀匹配。交叉检查本机 CSF、原版预览、起点和地标。记录原图 SHA-256、原名、中文展示名和唯一地图 ID。
2. 首次审计或零售版本改变时执行 `python -B tools/ra3_mirage/audit_uprising_map_loading.py --report .validation/uprising-map-loading/all-maps.json`。沿地图流、对象引用、资源列表与库依赖查到最终消费者。分开报告静态解析、实际生成和实战可见。
3. 盘点出生点、陆矿和海矿、油井、科技设施、驻军民居、道路、水域、桥头和跨层路线。查看 `refs/ea-modding-support/Uprising/Xml` 的对象继承、GlobalDefines 和模型条件。跨桥、脚本或多玩家需要额外支持时，列出尚不能还原的行为。

## 生成

先核对输出 ID 占用及工作区改动。导出器会重建目标目录下的 props 和 textures，重烘已有图前先确认没有未保留的人工修改。以下为火山岛示例，两个入口的地图 ID、比例和零售包必须一致。

```powershell
python -B tools/ra3_mirage/bake_ra3_skirmish_map.py --map map_mp_2_feasel8 --out-id ra3_fire_island --title "Fire Island"
python -B tools/ra3_mirage/export_ra3_skirmish_3d.py --map map_mp_2_feasel8 --out-id ra3_fire_island
python -B iron_tide/tools/check_native_terrain.py iron_tide/data/maps/ra3_fire_island.json iron_tide/assets/maps/yr/ra3_fire_island_terrain.png
```

- 检查 `data/maps`、`data/maps/ore`、`assets/maps/yr` 与 `assets/ra3/skirmish_3d/<id>`，以上目录相对 Godot 工程。核对地形格数、边框、Y 轴翻转、原图中心和 55 像素逻辑格。出生区保留自身高程。检查坡底至坡顶、两端引道、出生点互通及实际水域连通分量，内陆图无需环海。
- 对照地表图集的每个 tga、纹理编号补零、法线、混合方向和周期。按原图全高度范围编码，避免截掉山头。按水域顶点的实际绕序构网，检查太阳向量、查色表和水面反射折射。地形 PNG 检查仅覆盖二维底图，另查三维实际材质。
- 将可互动对象从静态景观剔除。用 `uprising_civilian_sites.py` 对照民居继承和容量，逐项检查 `skipped_templates`、导出警告及 skin.json。核对占领后的阵营色、修复目标、驻军和存档。原版缺省动画用 channels，不能只读 tracks。
- 地图 ID 和名称同步追加到 `scripts/world/native_maps.gd` 和 `scripts/world/skirmish_maps.gd`，不改变旧索引。新增设施同步核对 CivilianOrders、建筑更新、BattleSnapshot 和三维模型映射。每图独有的矿格调整不可套用到别图。

## 悬崖与地表衔接

1. 从零售 StreamPool 沿地图对象、W3DContainer、W3DMesh 追到实际 shader、材质参数和 Diffuse/NRM/SPM 贴图。核查顶点色、透明通道、局部崖顶高度和法线。不能仅凭文件名或导出 alpha_test=false 判定不透明。无限岛 8 种陆崖和 6 种海崖使用 ObjectsTerrain.fx，其他地貌须逐组查证。
2. 对照 Uprising/Shaders 下 ObjectsTerrain.fx、Terrain.fx、MacroTexture.fxh、Common.fxh。原版地形物件与地面按世界坐标共享 66 格宏纹理，核对光照、云影相位和 SPM 红通道高光。原版透明度还受顶点色和对象不透明度影响，默认裁剪阈值为 96/255。透明边缘先扩展 RGB 再生成 mipmap，保留覆盖率。不要将地表图集的高光 Alpha 当成透明度。
3. IronTide 的局部融合属于画质增强。参考 ra3_cliff_3d.gdshader 和 ra3_ground_layers.gdshaderinc，按世界 XZ 与地图真实跨度复用地面图层、周期、子格偏移、法线、宏纹理与云影。按模型局部高度和朝上程度渐变，只在崖顶做平面投影。下方高度场可能已转为陡坡，不能用它决定外伸草皮的投影。保留岩面细节，勿整图模糊。当前仅适配 yu_cliffwall01.png 和 yu_seacliffwall01.png。新增材质先验证坐标、切线和遮罩，不照抄高度范围。
4. 用隔离 GPU 桌面对同一位置做改前改后对照，覆盖陆崖近景、旋转远景与海崖，检查黑边、露底、色带、网格、纹理随镜头滑动及岩壁长草。记录材质和实例数量，核对实际绑定的地图图层。无限岛参考机位按世界 XZ、偏航、相机高度、俯角排列为 (-27,5,-48,28,47)、(-27,5,-80,49,36)、(8,-47,165,32,48)。其他地图另选实际接缝。区分零售资源证据、工程增强和原版实机对比。

## 验收

在 `iron_tide/tests/ra3_skirmish_ports.gd` 登记独立清点的来源 ID、陆矿及建筑数量。通过 `tools/windows_isolated_desktop.py` 的 run 启动隔离 GPU 桌面，给每次测试单独设置 APPDATA、LOCALAPPDATA 和日志目录。用 Godot 的 --path 指向 iron_tide。运行 `res://tests/ra3_skirmish_ports.tscn`，再运行 `res://tests/ra3_infinity_isle_regression.tscn -- --west-only --no-save-frame --capture-dir=<绝对输出目录>`。核对退出码、失败数、脚本错误和每张图的实际开局记录。

量取动画后的主体与地形间距，排除设计为埋地的地基。CPU 坐标正确时仍要核对 GPU 可见高度，尤其是高地观察站。用渲染高度分层辨别骨骼变换和地面遮挡。选中圈、路线、光标和战斗反馈要在转向、缩放及坡地上核对。检查战争迷雾、两方基地和实际移动命令。仅在数值结果不能解释异常时补少量局部画面。

更新 README、版本日志和项目记忆。注明静态缺失、玩法近似、未实测场景和原版同机位对照缺口。
