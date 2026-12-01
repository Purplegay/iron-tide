# 2026-12-01 · 英雄列传 RA2 FPS/TPS 全链路接入全局阵营色（HouseColor）与着色器修复记录

## 1. 问题排查与查实根因
针对用户反馈「RA2 FPS 没接阵营色」，经全量排查 `scripts/chronicles_tps/`、`shaders/tps_*.gdshader` 与 `assets/ra2/vxl_3d/*.v3d`、`assets/ra3/` 资产，查实四处独立根因：
1. **全局玩家阵营色系统（`HouseColor`）完全未接入 FPS 模式**：
   - 全项目主菜单、遭遇战、战役、SLG 战区指挥与涂装页均接入了 `HouseColor.player_color()` 与 `HouseColor.enemy_color_for()`，而 `scripts/chronicles_tps/` 中 `HouseColor` 引用为 `0`；
   - 主角、友军步坦、防空车、空降运输机、防御塔/电厂、预览模型与后花园全部硬编码 `"#ff5b4a"`，敌方盟军单位与建筑全部硬编码 `"#57a8ff"`（既不跟随玩家自选阵营色，玩家选盟军蓝时也没有敌方避让防撞色）；大厅与 3D 后花园均未提供 `HouseColor.menu_picker()`。
2. **真 3D VXL 载具着色器（`tps_vxl_3d.gdshader`）把阵营色压黑至 ~17% 亮度**：
   - 实查 `HTNK.v3d`/`TTNK.v3d`/`MTNK.v3d`/`SREF.v3d` 顶点色缓冲，`COLOR.a > 0.5` 的原版 `unittem.pal` 16..31 号阵营色体素均为纯红阶（`R ∈ [0.125..0.753], G = 0, B = 0`）；
   - 原 shader 使用 `dot(rgb, vec3(0.24, 0.46, 0.30)) * 1.48` 计算亮度，导致 `TTNK/MTNK/SREF`（`R ≈ 0.471..0.580`）的阵营色亮度被压至 `0.167..0.206`（几乎全黑看不出阵营色）；且 `vxl_3d_mesh.gd` 向 `: source_color` uniform 传递 `Vector3` 而非 `Color`。
3. **2× 步兵公告板着色器（`tps_billboard_remap.gdshader`）线性空间漏染暗部房色**：
   - `tex : source_color` 在 Godot 4 3D 空间采样结果为线性 RGB，原粗略 `b_dom` 与 `smoothstep(0.18, 0.42, rgb.b)` 阈值在线性空间会裁掉暗半段 16..31 号房色阶，导致换色后暗部残留盟军蓝；且 `sprite_billboard.gd` 同样传 `Vector3` 给 `source_color`。
4. **己方 RA3 3D 基地设施与载具道具（`ChroniclesRa3Props`）未启用 `SpecMap` 阵营色遮罩**：
   - 战场第一/二/三幕与后花园 5 大场景中通过 `ChroniclesRa3Props.spawn_vehicle()` / `spawn_unit_3d()` 摆放的 14 种 RA3 建筑与载具（`sb_warfactory`/`sb_crane`/`sb_navalyard`/`sb_barracks`/`sb_bunker`/`sb_conyard`/`sb_tech`/`sb_airfield`/`sb_outpost`/`apoc`/`tesla`/`reaper`/`future`/`harbinger`）均已提取原版 `*_SPM.png`（B 通道为 House Color Mask），但 `ra3_prop_library.gd` 此前使用 `StandardMaterial3D` 完全未读取 `SpecMap`，呈现无阵营色灰壳。

## 2. 实际修改入口与核心机制
- **统一阵营色事实源**（[catalog.gd](../../scripts/chronicles_tps/catalog.gd)）：新增 `ally_house_color()`/`ally_house_hex()`（对接 `HouseColor.player_color()`）与 `enemy_house_color(default_hex)`/`enemy_house_hex(default_hex)`（对接 `HouseColor.enemy_color_for(...)`，玩家选盟军蓝或相近色时敌方自动高对比度避让）。
- **三大 3D 着色器与渲染器修复**：
  - [tps_vxl_3d.gdshader](../../shaders/tps_vxl_3d.gdshader)、[vxl_3d_mesh.gd](../../scripts/chronicles_tps/vxl_3d_mesh.gd)：`house_color` 改为 `vec4 : source_color` 并直接传 `Color`；改用 `max(rgb.r, max(rgb.g, rgb.b))` 准确提取原版 `unittem.pal` 16..31 号 16 级明暗阶，补齐 `0.22` 暗部保底反射防雪夜背光发黑，并新增 `set_house_color()`/`get_house_color()`。
  - [tps_billboard_remap.gdshader](../../shaders/tps_billboard_remap.gdshader)、[sprite_billboard.gd](../../scripts/chronicles_tps/sprite_billboard.gd)：改传 `Color` 并升级为与主战场 `house_remap.gdshader` 同源的 **sRGB 空间归一化方向精准匹配**（`base = #57a8ff`, `cos_tol = 0.992`, `min_len = 0.08`），16 级房色阶从亮到暗无残留还原，新增 `set_house_color()`/`get_house_color()`。
  - [ra2_structures_3d.gd](../../scripts/chronicles_tps/ra2_structures_3d.gd)：保存 `house_color` 并新增 `set_house_color()`/`get_house_color()`。
  - [ra3_prop_library.gd](../../scripts/chronicles_tps/ra3_prop_library.gd)：凡带 `SpecMap` 的 RA3 3D 建筑/载具统一升级为 `tps_ra3_structure.gdshader` 材质，启用 `SpecMap` B 通道原版阵营色遮罩（战损残骸通过 `powered_mult = 0.44` 保留焦黑感与阵营残漆，镂空贴图保留 `use_alpha_scissor` 阈值 `0.45` 与 `cull_back`）；新增 `refresh_tree_house_color()` 支持场景树热刷。
- **全实体、大厅、HUD、战场与后花园全量接入**：
  - 己方单位与设施：[hero_3d_visual.gd](../../scripts/chronicles_tps/hero_3d_visual.gd)（移除会扭曲玩家自选阵营色的强红/蓝 `ambient_tint` 色偏）、[player_controller.gd](../../scripts/chronicles_tps/player_controller.gd)、[ally_soldier.gd](../../scripts/chronicles_tps/ally_soldier.gd)（含原版 `PARACH` 降落伞 16..31 号伞面条纹与地面空降落点信标光环同步接入己方阵营色及空降中途热切换）、[player_defense.gd](../../scripts/chronicles_tps/player_defense.gd)、[flak_support.gd](../../scripts/chronicles_tps/flak_support.gd)、[paradrop_plane.gd](../../scripts/chronicles_tps/paradrop_plane.gd)、[tower_placement_preview.gd](../../scripts/chronicles_tps/tower_placement_preview.gd)、[level_builder.gd](../../scripts/chronicles_tps/level_builder.gd)（己方电台/热汤箱涂装跟随己方阵营色，路障横杆保留警示红）、[fx_pool.gd](../../scripts/chronicles_tps/fx_pool.gd)（光棱坦克与盟军光谱塔激光外晕接入 `ally_house_color()`/`enemy_house_color()`）。
  - 敌方单位、建筑与施工地基：[enemy_actor.gd](../../scripts/chronicles_tps/enemy_actor.gd)、[enemy_structure.gd](../../scripts/chronicles_tps/enemy_structure.gd)、[stage.gd](../../scripts/chronicles_tps/stage.gd)（新增 `refresh_house_colors()` 并在 `_process` 监听 `HouseColor.player_hex` 热切换，AI 全息施工地基框跟随敌方阵营色）。
  - UI 与后花园：[hud.gd](../../scripts/chronicles_tps/hud.gd)（头顶血条与战术雷达友军/防御塔/敌军/敌营/施工框全面呼应己方与敌方阵营色）、[hub_screen.gd](../../scripts/chronicles_tps/hub_screen.gd) 与 [garden_screen.gd](../../scripts/chronicles_tps/garden_screen.gd)（顶栏接入全局 `HouseColor.menu_picker()`，切色即时落盘并热更新）、[garden_canvas.gd](../../scripts/chronicles_tps/garden_canvas.gd)（驻留英雄与 5 大场景全部 RA3 载具/建筑实时同步玩家阵营色）。

## 3. 测试方法、证据与待验证范围
- **无头隔离存档实测（Godot 4.7.2 控制台版，隐藏窗口，独立 `%TEMP%\CodexIronTideValidation\fps_house_color_*`）**：
  1. `--headless --path . --import`：`EXIT=0`，`stderr = 0` 字节；
  2. `res://tests/chronicles_tps_regression.tscn`（新增 5 项阵营色专项断言：丛林绿选色下主角/友军步兵/反应炉/真 3D VXL 犀牛坦克/空降运输机/敌方 3D 建筑/战场己方 RA3 碉堡全链路验证、切盟军蓝全场景热刷新与敌方避让防撞色 RGB 距离 `1.01 >= 0.30`、列传大厅与 3D 后花园 `HouseColorPicker` 及虫群紫同步）：**246 / 246 通过，0 失败，0 报错**；
  3. `res://tests/chronicles_fps_tower_placement_regression.tscn`：**13 / 13 通过，0 失败，stderr 0 字节**；
  4. `res://tests/chronicles_fps_defense_attack_regression.tscn`：**22 / 22 通过，0 失败，stderr 0 字节**；
  5. `res://tests/chronicles_fps_enemy_seek_regression.tscn`：**10 / 10 通过，0 失败，stderr 0 字节**；
  6. `res://tests/chronicles_fps_power_limit_regression.tscn`：**9 / 9 通过，0 失败，stderr 0 字节**；
  7. `res://tests/chronicles_molotov_regression.tscn`：**13 / 13 通过，0 失败，stderr 0 字节**；
  8. `res://tests/uprising_map_regression.tscn`：**40 / 40 通过，0 失败，stderr 0 字节**。
- **待有头实机验证范围**：
  - 在有头窗口中切换 12 色板阵营色（红/蓝/绿/紫/黄/青等），目视核对 3D VXL 载具（犀牛/磁暴/灰熊/光棱/幻影/IFV/防空车/运输机）提亮后的阵营色饱和度与明暗阶、2× 高清步兵精灵 sRGB 重映射效果、己方 RA3 营地设施/后花园天启与磁暴坦克 `SpecMap` 涂装观感，以及玩家选盟军蓝时敌方自动避让配色的敌我辨识度。
