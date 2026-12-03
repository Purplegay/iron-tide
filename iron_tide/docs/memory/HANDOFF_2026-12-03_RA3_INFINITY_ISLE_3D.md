# 《红警3 · 无限岛（ra3_infinity_isle）》真 3D 透视世界移植交接文档

## v0.38 矿场吸附与开局赠车

- 《起义》地图的玩家和 AI 预建普通矿场优先选离基地最近的合法矿口，没有可用位置时保留原选址兜底。玩家开局由尝试出两辆改为一辆。红警 2 地图、尤里奴隶矿场和 GDI 保留原规则。已有存档不移动建筑、不删除矿车。
- scripts/world/battle.gd 的 refinery_pad 读取 IsleOre 矿脉原点和朝向，沿局部 +X 偏移 180 SAGE 单位（198 逻辑像素）。鼠标靠近矿脉中心或推荐点 2.5 格内吸附，范围外仍可自由放置。苏联三代精炼厂出口对准矿口，锁定拖动朝向。二代固定朝向建筑只调整位置。scripts/world/ra3_build_preview.gd 显示吸附提示，地形、占用、范围照常校验。
- Godot 4.7.2 使用隔离 APPDATA 执行 `--headless --path . --fixed-fps 60 --quit-after 15000 res://tests/ra3_infinity_isle_regression.tscn -- --mine-only`，254 项通过。无限岛六处吸附朝向、实际拖放、禁止重叠、竣工赠车、读档与回款通过。无限岛和火山岛苏联各一矿一车，无指令满载 40 后入账 1000。yr_isleland 仍为普通网格和两辆车。
- 独立 mcv_opening_regression 场景因未配置专用用户目录和报告目录退出，未计入结果。未逐图验收，未做有头目检。

以下为此前移植时的记录。

- **交接日期**：2026-12-03
- **当前版本**：`v0.37`（以 `iron_tide/project.godot` 为准，未经用户要求严禁自行升版）
- **原图来源**：Steam 正版《命令与征服：红色警戒3 · 起义时刻》`MapsMultiplayer.big` → `data\maps\official\map_mp_2_rao1\map_mp_2_rao1.map`（配套 `Terrain.big`、`StaticStream.big`、`GlobalStream.big`、`WBData.big` 与 `refs/ea-modding-support/Uprising/Shaders/{Terrain.fx, Ocean.fx, MacroTexture.fxh}`）
- **关联历史记录**：[SESSION_2026-12-02_RA3_INFINITY_ISLE_PORT.md](SESSION_2026-12-02_RA3_INFINITY_ISLE_PORT.md)

---

## 1. 用户硬性需求与当前真实差距（请接手者第一时间读完）

### 用户明确拍板的核心需求
1. **原生真 3D 透视世界（方案 B，绝不再退回 2D）**：与「英雄列传」FPS 同源的 Godot 原生透视 3D 世界（`PROJECTION_PERSPECTIVE` `Camera3D`），支持 **360° 自由旋转、俯仰调节、滚轮缩放与点击中键回正**，右上角小地图显示实时变形的 **3D 透视梯形视锥框**。
2. **1:1 复刻《红警3：起义时刻》Ultra High 最高画质**：
   - 地形高低差、悬崖、岛屿、道路、海水、地表贴图、地面贴纸（焦痕/建基格网）、全部中立建筑与 6 座陆地金矿脉均为正版真 3D 与起义原版资产；
   - **彻底杜绝“塑料感”和“一整张平面贴纸连在一起的感觉”**，道路也必须有真 3D 质感与立体贴合；
   - 海水必须是起义高画质的 **深邃宝石蓝大海**，不是低画质浅白青色水。
3. **2 代阵营对战兼容（面向未来 2 代 vs 3 代）**：玩家双方 2 代基地、坦克、步兵模型保持不变，在 3D 世界中**不能被俯视角拍扁**，必须保持经典饱满的建筑视角。

### 当前真实差距与用户未满意痛点（坦诚记录，避免重复踩坑）
1. **【P0 未实机闭环】点击鼠标中键回正视角**：
   - 用户反馈「点击中间好像不能回正」。
   - 当前 [ra3_world_3d_stage.gd](../../scripts/world/ra3_world_3d_stage.gd#L1136-L1161) 已在 `_input()` 中加入中键单击回正逻辑（松开时若 `!_middle_dragged` 且位移 `<= 6.0 px` 则调 `reset_camera_view()`），但**尚未经有头真实窗口手工验证**；且 6px 抖动阈值偏严（按下滚轮中键极易产生 7–15px 微移导致误判为拖动）、也未排查是否有上游 HUD / `Battle` 节点先截获中键或 `reset_camera_view()` 与 `_update_camera_transform()` 联动异常。
2. **【P0 核心视觉差距】距离用户心中“真正 1:1 起义 Ultra High + FPS 级 3D 立体感”仍有架构天花板**：
   - **实时方向光阴影被关闭**：由于 `Ra3World3DStage` 挂在 `CanvasLayer → SubViewportContainer → SubViewport (own_world_3d = true)` 中，而 Godot 4.7.2 **GL Compatibility** 在 `own_world_3d SubViewport` 里开启 `DirectionalLight3D.shadow_enabled = true` 会损坏平地深度，导致全图平地满屏黑麻点（`v12`–`v14` 实拍已证）。反观 FPS（「英雄列传」）直接挂在主根 `Viewport` 下，可以无瑕疵开启 `SHADOW_PARALLEL_2_SPLITS` 实时阴影，所以用户一眼觉得「FPS 地形很 3D，到这边就不行了」。
   - **3D 道路仍是直段拼补而非真正样条/交叉口 3D 网格**：虽已从 `3.8m` 改为原版 `6.5m` 并加了横向 5 点微拱 + `generate_tangents()` + `ra3_road_3d.gdshader`，但拐角与三岔口（18 拐角 + 6 三岔口）目前仍是端头渐隐 + 圆形扇面贴片，**尚未按 EA 原版样条圆弧网格与 `YU_DirtRoad01` 图集中下排原版 T/Y/弯道 UV 子块真正生成一体化 3D 道路网格**。
   - **海水仍缺真实平面反射与水下实时折射**：因 GL Compatibility `MSAA_4X` + `hint_screen_texture` 有块状白斑，当前 `ra3_ocean_uprising_3d.gdshader` 用解析式天空反射 + Beer-Lambert 深度透明近似，尚未实现起义 Ultra High 原版 `WaterReflectionTexture`（倒映岛屿、悬崖、棕榈树与单位）及真实水波折射。
   - **2D 建筑公告板与 3D 世界的融合局限**：目前已改为 Full Camera-Facing 公告板 + `forward_clear` 防切底（`v16`–`v18` 不再压扁和切底），但在 360° 大幅旋转或低仰角下，2D 建筑本身固定为单朝向等距图，仍需评估建筑多角度/阴影接地与点击框选的实机手感。

---

## 2. 已落地代码与资产文件总清单

### 导出与烘焙工具（`tools/ra3_mirage/`）
- [export_ra3_skirmish_3d.py](../../../tools/ra3_mirage/export_ra3_skirmish_3d.py)：通用 RA3 3D 地图导出器。当前已实现：
  - `590×440` 1:1 未压缩 Q8.8 高度场导出（`terrain_height.png` 16-bit 无损，海床 `-16.5`、海面 `-1.0`、主岛 `0.0`、中央高地 `+7.0`）+ 光线步进 `terrain_shadow_ao.png`；
  - 7×6 42 槽原生 `256×256` **RGBA** 地表图集（40/40 起义地表完整收录，保留 TGA Alpha = 原版逐像素 `specularIntensity`）+ 法线图集；
  - 完整解析 `BlendTileData v27` 全部 **18,804 条 18 字节方向性混合**（`horizontal / vertical / rightDiagonal / leftDiagonal / inverted / longDiagonal`）写入 `terrain_splat.png`（B 通道）与第 3 层 `terrain_splat_extra.png`（G 通道）；
  - 从 `Road:YucatanDirtRoad01` 二进制自动读取真实路宽 **`65.0`（`6.5` 3D 单位）** 导出 33 段道路；
  - 导出 51 种原版 W3D 模型共 **1,828 个 3D 实例**（含 839 丛草簇、84 座 `YU_CLIFFWALL`/`YU_SEACLIFFWALL` 悬崖顶缘吸附对齐、沉船、珊瑚、沙滩伞等，0 跳过）；
  - 导出 `ea_fx/`（5 张海洋/噪声/云影核心贴图）、`ea_decals/`（8 张原版起义焦痕与建基格网贴纸）与 `structures/`（4 套带骨骼动画的 3D 中立建筑与金矿脉）。
- [bake_ra3_skirmish_map.py](../../../tools/ra3_mirage/bake_ra3_skirmish_map.py)：2D 逻辑格网、83 格 21 型斜坡、无头兜底底图与小地图预览烘焙器。

### 运行时 3D 世界与着色器（`iron_tide/`）
- [ra3_world_3d_stage.gd](../../scripts/world/ra3_world_3d_stage.gd)：方案 B 原生透视 3D 世界主舞台（透视 `Camera3D`、3D 天空穹顶、`590×440` 带 `ARRAY_TANGENT` 地形网格、`140×104` 3D 海面、横向 5 点微拱 3D 道路、1,828 个 3D 物件与柔边树影 `PropGroundShadows`、13 座原生 3D 地图建筑与发光金矿脉、2 代 2D 建筑/双层坦克/步兵公告板桥接、3D 高度场二分射线拾取、小地图 3D 透视梯形视锥 `camera_frustum_polygon_2d()`、原版 3D 建基格网与单格 UV 切片焦痕）。
- [ra3_skirmish_terrain_3d.gdshader](../../shaders/ra3_skirmish_terrain_3d.gdshader)：1:1 EA `Terrain.fx` + `BlendTileData v27` 12 向精确混合 + 7m 陡崖三平面防拉丝 + Alpha 逐像素哑光高光遮罩 + `MacroTexture` + 云影 + 海岸微湿带。
- [ra3_road_3d.gdshader](../../shaders/ra3_road_3d.gdshader)：3D 贴地道路专属着色器（原版 `YU_DirtRoad01` + `_NRM` 车辙法线 + `terrain_shadow_ao` + 云影 + 迷雾 + `HDRColorRange` 暖晴光比）。
- [ra3_ocean_uprising_3d.gdshader](../../shaders/ra3_ocean_uprising_3d.gdshader)：1:1 EA `Ocean.fx` 深邃宝石蓝大海（3D 顶点波浪、3 层 55° 错角 `Octave3_NRM`、Beer-Lambert 深蓝吸收、深蓝菲涅耳、碎钻波光、蕾丝岸浪）。
- [ra3_unit_billboard_3d.gdshader](../../shaders/ra3_unit_billboard_3d.gdshader)：全正对镜头（Full Camera-Facing）+ `forward_clear` 防切底 + 1:1 `house_remap` 阵营色重映射公告板。
- [ra3_foliage_wind_3d.gdshader](../../shaders/ra3_foliage_wind_3d.gdshader)：哑光热带海风双频摇曳植被着色器（839 丛草簇与棕榈）。

### 战场接线与测试
- 接线文件：`scripts/screens/battle_screen.gd`、`scripts/world/battle.gd`、`scripts/world/ground.gd`、`scripts/buildings/building.gd`、`scripts/world/native_ore_drill.gd`、`scripts/ui/minimap.gd`、`scripts/world/ra3_skirmish_backdrop_3d.gd`。
- 专项回归：[ra3_infinity_isle_regression.gd](../../tests/ra3_infinity_isle_regression.gd)（无头 48 项断言、有头真 GPU 57 项断言 + 三视角截图）。
- 导出资产包目录：`iron_tide/assets/ra3/skirmish_3d/ra3_infinity_isle/`（总计 `27.73 MB`）。

---

## 3. 已查实的 EA 原版二进制铁证与 Godot 4.7.2 排坑速查

### EA 原版二进制铁证（均经脚本直接从 Steam 零售包核验）
1. **`HeightMapData v6`**：`590×440`（`border = 30`，可玩 `530×380`），Q8.8 定点 `height_SAGE = u16 * 10.0 / 256.0`。水面 `200.0`、主岛 `210.0`、中央高地 `280.0`（`+70` = `+7.0` 3D 单位）、深海 `45.0`。
2. **`BlendTileData v27` 18 字节 `BlendDescription`**：
   - `0..3`: `uint32 secondary_tile`（`>> 2` 得次纹理 tile id）
   - `4..9`: 6 个单字节标志 `(horizontal, vertical, rightDiagonal, leftDiagonal, flags_inv, longDiagonal)`
   - **已通过全图 259,600 格大数邻居统计自证全部 12 向真值表**（核心坑：对角线的 `inverted` 在 SAGE 中是 **Y 轴翻转**，不是对角翻转；`ra3_skirmish_terrain_3d.gdshader` 的 `eval_ea_blend_weight()` 已完全对齐）。
3. **`Terrain.fx` 与 `Terrain.big` 地表 TGA**：
   - 全部 40/40 种地表 TGA 原始分辨率均为 `256×256`；
   - 漫反射 **Alpha 通道 = 逐像素 `specularIntensity`**（草地 `5/255`、泥土 `0/255`、沙滩 `2/255`），导出时绝不能 `.convert("RGB")` 丢弃 Alpha，否则草地变塑料反光；
   - 所有地表类精确 `wc = 4`（`tile_repeat = 0.25`），`BumpScale = 0.75`，`HDRColorRange = 2.0f`，`MacroTexture` 频率 `1 / (66 * MapCellSize)`。
4. **`Road:YucatanDirtRoad01`**：二进制 `float[3] = 65.0`（真实宽 `6.5` 3D 单位）；地图共有 33 段、拓扑度数为 `12` 端头（deg=1）、`18` 拐角（deg=2）、`6` 三岔口（deg=3）。贴图 `road_yucatandirtroad01.png` 含顶部直道带 `y=[34..159]` 与中下排端头/弯道/T字/十字路口图块。
5. **`YU_CLIFFWALL` 原点与坐标系**：`ium.cv([x,y,z]) = [x, z, -y]`（行列式 `+1`，绕 `+Y` 旋转角度与原图 `angle` 同号）；模型原点在悬崖顶缘（`y ∈ [-7.0, +0.3]`）。

### Godot 4.7.2 GL Compatibility 实证坑清单（请勿重复踩）
1. **`own_world_3d SubViewport` + `DirectionalLight3D.shadow_enabled = true`**：平地深度损坏，造成满地黑麻点与灰沙横纹（且 `MultiMesh` 会拉出满屏垂直阴影竖线）。若下一任要实现真正的 FPS 级实时动态阴影，**不能靠在当前 `SubViewport` 里调 `shadow_bias` 解决**，需要考虑改变渲染挂载方式（例如把 3D 舞台升到主 `Viewport` 底层、2D HUD 挂在 `CanvasLayer`，完全复刻「英雄列传」FPS 的结构！）。
2. **`SubViewport` + `Environment.BG_SKY` + `FOG_MODE_DEPTH`**：会把 `y <= 0` 平地覆写为青蓝雾块；必须用 `BG_COLOR` + 内翻 3D 天空穹顶球。
3. **`SubViewport (MSAA_4X)` + `hint_screen_texture`**：水面出现块状白斑。
4. **蒙皮 `Skeleton3D` 忽略父节点 `scale`**：加载 3D 建筑时已直接将顶点/骨骼/动画预乘 `STRUCT_WORLD_SCALE = 0.135`，`holder.scale = Vector3.ONE`。
5. **`ex_scorch01.png` 是 4×4 十六格图集**：焦痕必须按单格 UV 切片（带 3% 内缩）。
6. **`ArrayMesh` / `SurfaceTool` 必须提供切线**：无 `ARRAY_TANGENT` / `st.generate_tangents()` 时，GL Compatibility 下法线贴图会大面积发黑或乱反光。

---

## 4. 最新验证状态与参考截图

- **最新隔离 `--import`**：`IMPORT_EXIT=0`（0 报错）。
- **最新无头回归（2026-12-03）**：
  - `tests/ra3_infinity_isle_regression.tscn`：**`passed=48 failed=0`**（`EXIT=0`）
  - `tests/all_map_slope_audit.tscn`：**`maps=52 native=41 failures=0`**（`EXIT=0`）
- **最新真 GPU 实拍（RTX 5060 Ti 私有隔离桌面，`v18`）**：
  - 默认 38° 高地 + 6.5m 3D 沙土路 + 7m 3D 悬崖：`C:\Users\admin\IronTide\.validation\ra3_infinity_persp_v18\highland_persp_default.png`
  - 135° 旋转低仰角：`C:\Users\admin\IronTide\.validation\ra3_infinity_persp_v18\highland_persp_rotated.png`
  - 西岛 2 代混编基地 + 丝滑方向性海岸：`C:\Users\admin\IronTide\.validation\ra3_infinity_persp_v18\west_island_persp.png`
- **未验证范围**：有头交互实机下的中键单击回正、中键 360° 旋转/俯仰手感、长局满编对战帧率、以及与正版《红警3：起义时刻》原版实机截屏的逐帧视觉对标。

---

## 5. 给下一任接手者的建议优先级

1. **P0 — 立刻修复并实机验证“点击鼠标中键回正”**：
   - 检查 `ra3_world_3d_stage.gd` 第 1136–1161 行：适当放宽中键单击抖动阈值（如 `10–12px`）或区分短按释放（`< 260ms` 且位移 `< 12px` 即触发 `reset_camera_view()`），核对是否被 `Battle` / `BattleHUD` / `SubViewportContainer` 拦截，并用自动化输入事件测试验证“旋转 + 仰角变化 → 单击中键 → `cam_goal_yaw == 0`、`cam_pitch_user_bias == 0`、`cam_goal_height == CAM_DEFAULT_HEIGHT`”。
2. **P0 — 彻底打通“像 FPS 一样真 3D 实时立体渲染”（突破 `SubViewport` 阴影天花板）**：
   - 对比 [stage.gd](../../scripts/chronicles_tps/stage.gd) 与 [level_builder.gd](../../scripts/chronicles_tps/level_builder.gd)，评估在 RA3 3D 地图场次将 `Ra3World3DStage` 直接挂在 **主根 `Viewport`**（`Battle` 的 2D 绘制隐藏、仅保留逻辑节点，HUD 照常位于 `CanvasLayer` 上层）——这样即可像 FPS 一样 **直接解锁无瑕疵的实时级联太阳阴影（`SHADOW_PARALLEL_2_SPLITS`）、真正的大气雾与高质量 `Sky`**，所有悬崖、建筑、棕榈、单位都会拥有真正实时的动态 3D 阴影和立体体积感！
3. **P1 — 道路升级为真正样条圆弧与原版交叉口 3D 网格 + 对比原版起义实机截图逐项校准**：
   - 利用 `road_yucatandirtroad01.png` 中下排的弯道、T 字口、十字口、端头原版贴图块，把 33 段道路合并为真正平滑的样条与交叉口网格（彻底告别端头叠片）；
   - 如有条件对照正版《红警3：起义时刻》无限岛 Ultra High 实机截图，补齐水体平面反射（岛屿/悬崖倒影）与细节材质校准。
4. **P2 — 性能与完整对局验收**：
   - 实测 1× / 1.5× 满编对战帧率与 `Ra3World3DStage._process()` 每帧同步开销，确保不拖慢 RTS 战场表现。

## 2026-12-03 v0.37 悬崖顶缘黑带修复
在 ra3_world_3d_stage.gd 中仅对 yu_cliffwall01.png 和 yu_seacliffwall01.png 补充透明裁剪（0.44），覆盖这些物件导出 alpha_test=false 的默认行为。加载原图时先 fix_alpha_edges 再生成 mipmap。未改变地形、模型或碰撞。
后台隔离桌面 Godot 4.7.2 GPU 测试 ra3_infinity_isle_regression.tscn 117/117。独立对照场景 78/78，检查 14 种材质（51 个陆地、33 个海岸实例）。.validation/cliff-rim-1203/rim.tscn 与 rim_{角度}_{0关闭或2启用}.png 保存三组对照。-48 度近景关闭裁剪复现黑带，开启后黑带消失，未见崖顶露底。-80 和 165 度整帧近黑像素减少，仅作辅助证据。未逐处人工验收全部实例，未重启玩家进程。

## 2026-12-03 v0.37 崖顶草地融合
此前两张 Yucatan 悬崖贴图的通用材质 0.44 裁剪方案由专用 ra3_cliff_3d.gdshader 取代。14 种网格在零售流绑定 ObjectsTerrain.fx。当前采用 Common.fxh 的 96/255 裁剪，保留透明边缘 RGB 扩展；SPM 红通道控制非金属高光。地面与崖顶共用 ra3_ground_layers.gdshaderinc 的地图图层、世界宏纹理及云影。按局部高度、朝上程度和黄草颜色排除小石块，崖顶向下投影地表时跳过下方陡坡投影。这是工程增强，未逐项还原原版顶点色及光照。未改地形、通行或碰撞。
Godot 4.7.2 隔离桌面 GPU。对照 .validation/cliff-rim-1203 与 .validation/cliff-grass-final 的 rim_*_2.png，三机位 75/75，14 种材质共用地图 splat。近景石块保留，草皮网格分界减弱。海岸 165 度岩面原有深色三角块仍可见。未逐实例检查或与零售运行画面逐像素对齐。初轮出现航点失败、hunter_id 访问错误，另一次 Battle 解析失败；工作区并行变化后独立重跑 .validation/cliff-check-full/gpu.log 131/131、cliff-check-ports/gpu.log 五图 241/241。未改动这些玩法脚本。流程见 docs/skills/ra3-map-porting/SKILL.md。
