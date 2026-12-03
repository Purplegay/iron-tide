# 2026-12-03 · 英雄列传 FPS/TPS 阵营色全链路统一记录

## 问题现象与排查定位

用户反馈「FPS 阵营色没统一」。通查 `scripts/chronicles_tps/` 与 `shaders/tps_*.gdshader` 后定位到 5 类真实不统一根因：

1. **敌方同一盟军阵营内部基准色分裂**：
   - `catalog.gd` 的 `ENEMY_ARCHETYPES` 中 `E1`/坦克/建筑使用 `#57a8ff`，而 `GHOST` 用 `#3b82f6`、`CLEG` 用 `#60a5fa`、`GHOST_BOSS`/`PRISM_TITAN_BOSS` 用 `#fbbf24`；在玩家选 `allied` 或 `cyan` 等色时，敌方小兵、海豹、超时空、Boss 避让后各自成色（红/深蓝/浅蓝/金黄混杂）。
   - `fps_loading.gd` 对 `PRISM_TITAN` 硬编码 `#ff6842`；`enemy_actor.gd` 二阶段觉醒将 `vxl_model` 硬编码覆盖为紫色 `Color(0.84, 0.28, 1.0)`（玩家选虫群紫时直接撞色）。
2. **步兵公告板着色器与主角存在色彩空间色偏**：
   - `tps_billboard_remap.gdshader` 默认 `ambient_tint : source_color = vec3(0.84, 0.87, 0.92)`（转线性后为 `(0.67, 0.73, 0.83)`），而 `hero_3d_visual.gd` 传 `Vector3(1.0, 0.99, 0.98)`，导致主角与同阵营友军步兵并排站立时明暗与色相明显偏暗偏蓝。
3. **战术雷达与头顶血条硬编码红/黄/青**：
   - `hud.gd` `_draw_radar()` 中敌方建筑用 `enemy_rc`，但敌方单位圆点硬编码红色 `Color(1.0, 0.20, 0.16)`、Boss 硬编码黄色，玩家选战火红时敌我同色；己方防空车与电台硬编码青/绿。
   - `hud.gd` `_draw_overhead_bars()` 中 Boss、敌方建造厂及低血 `<30%` 敌方血条硬编码红色，`flak` 血条混入青色。
4. **场景 3D 设施、路障碉堡与后花园存在硬编码苏联红或敌我错色、切色不刷新**：
   - `level_builder.gd` 电台雷达横杆 `_build_radio_post()` 忽略入参硬编码 `soviet_red_armor()`；第二幕北端盟军路障两侧 `ValleyWestBunker`/`ValleyEastBunker` 默认用了己方阵营色、路障闸门硬编码苏联红；己方 `StandardMaterial3D` 阵营材质未注册刷新元数据。
   - `garden_builder_3d.gd` 凯旋纪念碑战旗、`garden_extra_scenes_3d.gd` 车库墙面条纹/司令室指挥椅/靶场警戒旗硬编码 `soviet_red_armor()`。
5. **建造扫光/竣工环与战中热切换遗漏**：
   - `player_defense.gd` 建塔扫光与施工特效硬编码橙色 `Color(1.0, 0.68, 0.24)`；`stage.gd` 敌方竣工扩散环硬编码蓝色；`refresh_house_colors()` 遗漏敌方施工工地 `skirmish_build_site_struct`/`HoloRing`/`HoloPillar`、敌方场景物件与 HUD 重绘；战斗暂停菜单缺少 `HouseColorPicker`。

## 实际修改入口

- `scripts/chronicles_tps/catalog.gd`：统一敌方全兵种（含 `GHOST`/`CLEG`/`GHOST_BOSS`/`PRISM_TITAN_BOSS`）基准 `house_hex` 为 `#57a8ff`。
- `scripts/chronicles_tps/enemy_actor.gd`：Boss 二阶段觉醒保持统一敌方阵营色。
- `scripts/chronicles_tps/fps_loading.gd`：移除 `PRISM_TITAN` `#ff6842` 硬编码，铭牌阵营色标跟随己方/敌方阵营色。
- `shaders/tps_billboard_remap.gdshader`、`scripts/chronicles_tps/hero_3d_visual.gd`、`scripts/chronicles_tps/sprite_billboard.gd`：默认 `ambient_tint` 统一为近中性 `vec3(0.98, 0.98, 0.98)` 且统一以 `Color` 传参匹配 `source_color`。
- `scripts/chronicles_tps/ra3_prop_library.gd`：`spawn_vehicle` 新增 `house_side`（`ally`/`enemy`），`refresh_tree_house_color(root, ally_col, enemy_col)` 支持按阵营区分刷新 `ShaderMaterial` 与 `StandardMaterial3D`（`house_std_mats`）。
- `scripts/chronicles_tps/level_builder.gd`：`_ally_house_armor_mat`/`_enemy_house_armor_mat` 注册 `house_std_mats`；电台雷达横杆改用动态己方材质；第二幕北端盟军路障两侧碉堡与闸门切至敌方阵营色。
- `scripts/chronicles_tps/garden_builder_3d.gd`、`scripts/chronicles_tps/garden_extra_scenes_3d.gd`：凯旋战旗、车库墙面条纹、司令室座椅、靶场旗帜接入动态己方阵营材质（保留番茄/汤碗自然红）。
- `scripts/chronicles_tps/player_defense.gd`、`scripts/chronicles_tps/ra2_structures_3d.gd`、`scripts/chronicles_tps/stage.gd`：己方建造扫光与施工特效改用 `ally_house_color()`，敌方竣工环改用 `enemy_house_color()`，`set_house_color()` 同步刷新建造扫光，`refresh_house_colors()` 补齐施工工地、敌我场景物件与 HUD 重绘。
- `scripts/chronicles_tps/hud.gd`：雷达敌方单位/Boss、己方防空车/电台/玩家箭头及头顶血条全部统一对接 `ally_house_color()`/`enemy_house_color()`，并在暂停菜单挂载 `HouseColor.menu_picker()`。
- `tests/chronicles_tps_regression.gd`：第 10 节扩充全兵种多色统一与防撞色、电台横杆动态刷新、暂停菜单选择器、第二幕敌方路障碉堡/闸门及第四幕 Boss 二阶段不偏色/不撞色断言。

## 验证范围与结果

- 引擎：`%LOCALAPPDATA%\Programs\Godot\Godot_v4.7.2-stable_win64_console.exe` 无头模式，隔离 `APPDATA`（`%TEMP%\CodexIronTideValidation_*`），不接触玩家原档。
- 实测通过 5 套 FPS 无头回归（合计 **399 / 399 全绿，0 失败**）：
  - `tests/chronicles_tps_regression.tscn`：**292 / 292** 通过（0 失败）
  - `tests/chronicles_fps_loading_and_weapon_regression.tscn`：**49 / 49** 通过（0 失败）
  - `tests/chronicles_fps_build_wheel_regression.tscn`：**27 / 27** 通过（0 失败，0 引擎报错）
  - `tests/chronicles_fps_ra3_building_fx_regression.tscn`：**18 / 18** 通过（0 失败，0 引擎报错）
  - `tests/chronicles_fps_tower_placement_regression.tscn`：**13 / 13** 通过（0 失败，0 引擎报错）
- 未验证范围：有头真实 GPU 实机画面下各色板（盟军蓝/战火红/丛林绿/冰原青/虫群紫等）步兵、VXL 载具、RA3 建筑与雷达同屏观感待实机试玩确认。
