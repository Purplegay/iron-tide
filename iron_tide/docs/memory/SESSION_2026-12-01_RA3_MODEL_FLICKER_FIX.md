# 2026-12-01 · 全项目移植 RA3 3D 模型（含 3D 后花园）贴图闪烁根治记录

## 1. 查实的五大根因（全量几何与资源实测）

针对用户反馈「移植的 RA3 模型都有点贴图闪烁，包括后花园」，对仓库内全部 25 份 `skin.json`、75 份起义地图 `props/*.json`、538 份 `assets/ra3/**/*.png.import` 及后花园/列传 3D 场景进行了全量几何重叠、绕序校验与导入参数排查，查实 5 类叠加根因：

1. **100% 共面重叠的 `*_FILL` 建造/截面填充子网格（最严重的整面 Z-fighting）**：
   - 红警 3 建筑在 SAGE 引擎中含有 `NEWSKIN_FILL` / `NEWSKIN_FILL01` 子网格（贴 `SBBuilding_Metal.png` / `ABBuilding_Metal.png` / `cbbuilding_wood.png`），供建造溶解或破损切面使用，在正常竣工态会被隐藏；但现有加载器与导出脚本未过滤 `*_FILL`，导致以下 14 座建筑的 `NEWSKIN_FILL` 与 `NEWSKIN` 在完全一致的顶点坐标和朝向上同帧渲染，整栋建筑墙面/屋顶剧烈闪烁：
     - **3D 后花园 5 场景（`chronicles_props`）**：`sb_barracks`（99.2% / 3,084 面）、`sb_warfactory`（98.5% / 1,782 面）、`sb_conyard`（100% / 1,267 面）、`sb_tech`（100% / 3,207 面）、`sb_navalyard`（100% / 3,159 面）；
     - **列传 FPS/TPS 建筑与防塔（`chronicles_animated`）**：`ab_barracks`（100% / 494 面）、`ab_warfactory`（100% / 2,144 面）、`sb_sentry`（100% / 2,977 面）、`sb_power`（100% / 45 面）；
     - **起义 3D 实景地图（`uprising_maps`）**：`sv_buildingpcamp01`（94.6%）、`sv_buildingpcampshack03`（100%）、`sv_buildingpcamptower01`（89.3%）、`sv_buildingshack01`（100%）、`yp_watchtower`（100%）；另查实 `rm_alliedalertlamp` 的 `ALERTLIGHT` 与 `DEFAULT` 共面重叠、`ap_worklight01` 的 `LIGHT_01` 以不透明面片渲染 `fxlenzflare01.png`。
2. **关闭背面剔除（`CULL_DISABLED`）引发背靠背双面壳体自闪烁**：
   - 经逐网格法线×绕序数学校验，全仓 100% 的 RA3 网格（全部 `skin.json`、4 份 `disguise_*.json`、84 组地图物件部件）均严格符合 Godot 4 正面 CW 绕序；
   - 原版 RA3 建筑、碉堡、起重机、磁暴线圈、围栏与灌木大量采用正反背靠背共面三角建模（`sb_tesla` 3,628 对、`sb_outpost` 2,852 对、`sb_warfactory` 2,258 对、`sb_tech` 1,790 对、`sb_navalyard` 1,542 对、`sb_crane` 1,499 对、`sb_barracks` 890 对、`sb_bunker` 434+224 对等）。此前 `ra3_prop_library.gd`、`tps_ra3_structure.gdshader` 与 `uprising_map_loader.gd` 一律设 `cull_disabled`，使受光正面与背光反面在零距离处同帧竞争深度缓冲。
3. **单子网内部同向重复共面三角面 + 缺切线法线采样**：
   - `sb_tech`（610 面）、`sb_airfield`（96 面）、`ab_pillbox`（44 面）、`sv_buildingshack01`（28 面）、`R3TESLA.TURRET`（14 面）内部存在完全重合且同绕序的重复三角面；
   - `ra3_prop_library.gd` 与 `uprising_map_loader.gd` 启用了 `normal_enabled = true`，却未通过 `SurfaceTool.generate_tangents()` 生成 `ARRAY_TANGENT`。
4. **260 张 RA3 3D 贴图缺失 Mipmap（`mipmaps/generate=false`）且未启用各向异性过滤**：
   - `chronicles_animated`（0/39）、`chronicles_props`（0/79）、`uprising_maps`（0/123）、`uprising_molotov`（0/7）及 `AP_MirageDisguises01.png` 等 3D 贴图全部无 Mipmap，在 3D 视角移动与倾斜观察时产生强烈的高频像素抖动/摩尔纹闪烁。
5. **24-bit 深度缓冲精度与场景共面标线/道路重叠**：
   - 后花园相机 `near` 为默认 `0.05`（`far = 240`）、TPS 相机 `near = 0.08`；方向光使用默认阴影偏移；后花园坦克坪与车库黄线四角、冰港甲板护边四角及 H 标线交点共面重叠；起义地图同贴图道路交叉段共享同一 `y_bias` 且旧索引绕序反向依赖 `CULL_DISABLED`。

## 2. 实际修改入口

- **运行时渲染器与着色器**：
  - `iron_tide/scripts/chronicles_tps/ra3_prop_library.gd`：新增 `_is_excluded_submesh()` 过滤 `*_FILL`、`_dedupe_same_facing_indices()` 按绕序循环最小键剔除同向重复面（保留反向双面供背面剔除）、`_commit_mesh_with_tangents()` 生成切线；`_vehicle_material()` 改为 `CULL_BACK` + `TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC`；`_disguise_material()` 仅对单面树叶保留 `CULL_DISABLED` 并启用各向异性过滤。
  - `iron_tide/scripts/chronicles_tps/ra2_structures_3d.gd` + `iron_tide/shaders/tps_ra3_structure.gdshader`：过滤 `*_FILL`、接入同向重复面去重、着色器与全息材质改为 `cull_back`，移除全不透明建筑贴图的冗余 `ALPHA_SCISSOR` 白名单项。
  - `iron_tide/scripts/chronicles_tps/uprising_map_loader.gd`：过滤 `*_FILL` / `ALERTLIGHT` / `fxlenzflare`，接入同向重复面去重与切线生成；对带背靠背双面建模的透空物件（`_has_back_to_back_faces()`）启用 `CULL_BACK`，仅单面树叶/护栏保留 `CULL_DISABLED`；全物件与道路启用各向异性过滤，`_load_tex()` 兜底路径按需自动生成 Mipmap（`terrain_splat.png` 显式传 `false`）；道路段修正俯视 CW 绕序、启用 `CULL_BACK` 并按段加微步进 `y_bias` 消除交叉闪烁。
  - `iron_tide/scripts/chronicles_tps/fx_pool.gd`：燃烧瓶材质启用 `CULL_BACK` 与各向异性过滤。
- **相机、光照与后花园共面标线**：
  - `iron_tide/scripts/chronicles_tps/garden_canvas.gd`：`camera.near = 0.25`。
  - `iron_tide/scripts/chronicles_tps/player_controller.gd`：`camera.near = 0.15`。
  - `iron_tide/scripts/chronicles_tps/garden_builder_3d.gd`、`iron_tide/scripts/chronicles_tps/garden_extra_scenes_3d.gd`、`iron_tide/scripts/chronicles_tps/level_builder.gd`：方向光配置 `shadow_bias = 0.08`、`shadow_normal_bias = 1.6`；后花园坦克坪车位线、车库标线、冰港甲板护边与 H 标线错开净接消除共面重叠。
- **资源导入与提取工具**：
  - 批量更新 260 份 `iron_tide/assets/ra3/**/*.png.import` 为 `mipmaps/generate=true`（严格保留三幕 `terrain_splat.png.import` 为 `false`）并执行 Godot `--headless --import`。
  - `tools/ra3_mirage/import_chronicles_buildings.py`、`import_chronicles_animated.py`、`import_uprising_map.py` 同步过滤 `*_FILL`（及地图物件 `alertlight`/`fxlenzflare`）。
- **回归测试**：
  - `iron_tide/tests/chronicles_tps_regression.gd`、`iron_tide/tests/uprising_map_regression.gd` 新增防闪烁断言（零 `_FILL`、`CULL_BACK`、各向异性过滤、贴图 `has_mipmaps()`、`splat_map` 无 Mipmap 及后花园相机 `near >= 0.20`），同步更新旧 `sb_bunker` `CULL_DISABLED` 断言为 `CULL_BACK`。

## 3. 验证范围与待实机确认项

- **已无头隔离实测（Godot 4.7.2，隐藏窗口，独立 `%TEMP%\CodexIronTideValidation_*` 隔离存档）**：
  - `--headless --path . --import`：退出码 `0`，`stderr = 0` 字节（260 张贴图全部零报错重建）。
  - `tests/chronicles_tps_regression.tscn`：**224 / 224 通过，0 失败，退出码 0，stderr 0 字节**。
  - `tests/uprising_map_regression.tscn`：**40 / 40 通过，0 失败，退出码 0，stderr 0 字节**。
  - `tests/chronicles_fps_tower_placement_regression.tscn`：**13 / 13 通过，0 失败，退出码 0，stderr 0 字节**。
  - `tests/chronicles_molotov_regression.tscn`：**13 / 13 通过，0 失败，退出码 0，stderr 0 字节**。
- **待有头实机确认**：
  - 重启游戏进入 3D 后花园 5 大场景（尤其是主花园苏联兵营/起重机/天启/磁暴、地下车库战车厂、司令室建造厂/作战实验室、实弹靶场碉堡、冰港军港船坞/机场/先锋战艇机）及英雄列传三幕 FPS 战场，实机旋转/移动视角目检贴图稳定性、远景锯齿与各薄墙/铁丝网边缘表现。

## 4. 续修记录：实机截图反馈「直接黑的」（发黑/过暗根治）

- **现象与实测根因**：玩家实机截图显示 `sb_sentry`（苏联哨戒炮）外墙红砖与装甲在亮蓝雪地旁实测仅 `RGB(65, 45, 56)`（整体发黑）。排查确认绕序、切线、Mipmap 与法线通道均正常，发黑由 4 项光学/材质原因叠加造成：
  1. RA3 原版非 PBR 漫反射贴图在线性空间均值仅 `0.05–0.09`（`SBBaseDefenseGround.png` 均值 sRGB `0.34/0.29/0.28`，红砖 `0.52/0.14/0.13` → 线性 `0.24/0.013/0.011`；`SBWarFactory.png` 线性均值仅 `0.05`）；
  2. Act 1/2 夜雪环境光原为冷蓝 `Color(0.36, 0.46, 0.62) × 0.78`，线性红通道仅 `0.082`（仅为蓝通道的 1/3），直接吞没红砖与暖色金属；
  3. 材质 `METALLIC` 高达 `0.36–0.48` 且场景无环境反射探针/天空暗夜近黑，吸收近半漫反射并反射黑天；
  4. 原版 RA3（`assets/ra3/lighting.json`、`ra3_object_surface.gdshader`）具备 2 盏补光与 `occluded_luminance_scale = 0.5` 暗部保底，此前 Godot 3D 场景仅 1 盏方向光且无暗部保底。
- **修复内容**：
  - `iron_tide/shaders/tps_ra3_structure.gdshader`：反照率幂次提亮 `pow(diff, 0.76) * 1.42`、`house_color * 2.35`、`METALLIC` 降至 `surf.r * (1 - surf.b) * 0.18`、`SPECULAR = 0.62`，新增 `col * 0.28 * powered_mult` 暗部保底自发光。
  - `iron_tide/scripts/chronicles_tps/ra3_prop_library.gd`：非焦黑模型 `albedo_color = Color(1.62, 1.62, 1.62)`、`metallic = 0.14`、贴图自发光 `0.24`（焦黑残骸同步提亮至 `0.72/0.64/0.58` + `0.10` 保底；树/石/卡车 `×1.32` + `0.16`）。
  - `iron_tide/scripts/chronicles_tps/uprising_map_loader.gd`：起义地图 3D 物件 `albedo_color × 1.52` + 贴图自发光 `0.24`。
  - `iron_tide/scripts/chronicles_tps/level_builder.gd`、`garden_builder_3d.gd`、`garden_extra_scenes_3d.gd`：调暖雪夜/风雪环境光至 `Color(0.56, 0.62, 0.74) × 0.94`，全场景新增对向无阴影补光 `DirectionalLight3D`（`energy = 0.42–0.48`）。
  - 同步为同期新增 5 座 `chronicles_animated` 建筑（`ab_airfield`/`ab_conyard`/`ab_power`/`ab_prism`/`ab_refinery`）的 18 张贴图开启 `mipmaps/generate=true` 并无头重导。
- **复测结果**：`--headless --import` `EXIT=0` / `stderr=0`；`chronicles_tps_regression` **226/226**、`uprising_map_regression` **40/40**、`chronicles_fps_tower_placement_regression` **13/13**、`chronicles_molotov_regression` **13/13** 全部 0 失败、`stderr = 0` 字节；待重启游戏有头实机复看亮度与色彩层次。
