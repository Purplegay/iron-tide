# C&C4 建筑连续战损、多点烟火与双地图 3D 倒塌动画修复记录（2026-12-04）

## 原图与 EA XML 依据

核对 `../refs/ea-modding-support/Tiberian Twilight/Xml/` 下 `GDI/Structures/GDIStructureB..J.xml`、`GDI/Crawlers/GDICrawlerA/B/CStructure.xml` 及 `GDICrawlerA/BStructure_Collapse.xml`：
1. **受损状态（`DAMAGED` / `REALLYDAMAGED`）**：
   - `GDIStructureB/C/D/E/F/G/H/I` 在 `DAMAGED` 切换 `*_DMG` 破损贴图并于 `FXDamage01`/`FXDamage02`（或 `Pitch`）喷发 `BuildingSmokeFx` / `GDIVehicle_DamageSparks`；在 `REALLYDAMAGED` 同时于多骨骼点叠加 `BuildingFire01` 烈焰与黑烟。
   - `GDIStructureJ`（离子炮）在 `GSJ_Disc01`/`GSJ_Disc03` 双点冒烟起火，并自带 `GUObject_Holes.png`（UV2 弹孔）；三座爬行者基地同样具备 `GUObject_Holes.png`（进攻爬行者兼有 `GUX_CrawlerB_DMG.png`）。
   - 泰伯利亚采矿站（`C4GDI_MINING_STATION`）原资产无 `*_DMG` 亦无 `UV2`。
2. **摧毁倒塌（`CreateObjectDie` / `SlowDeath`）**：
   - EA 原版 C&C4 建筑无逐建筑独立骨骼倒塌剪辑，摧毁瞬间大爆炸并立即抛射 3D 物理碎块（`GDICrawlerA/BStructure` 抛 `GUX_CrawlerB_COL` + `GDIDebrisLarge_Collapse`，且每块残骸带 `GDICrawlerDeath_LargeDebrisTrail` 燃烧烟火拖尾；大型防御建筑抛 `GDIDebrisLarge_Collapse` + `GDIDebrisMedium_Collapse`；中型防御塔抛 `GDIDebrisMedium_Collapse`）。

## 修复前的问题

1. **倒塌动画缺陷**：
   - `Cnc4BuildingModel.sample_collapse()` 未启用 `ground_clip_y = -0.5`（非爬行者建筑原为 `-9999.0`），下沉时底座整块悬空向下平移滑出地基；且未隐藏 `shield_mesh_node`、`build_light`、`dmg_light`。
   - `Ra3World3DStage._sync_death_proxies()` 仅接管了 `Cnc4UnitDeathNode`，漏接 `Cnc4BuildingDeathNode`，导致 RA3 三维地图下建筑被毁瞬间从 3D 舞台消失，退化成 `ra3_stage_feedback.gd` 的 2D 覆盖层正交贴片且未同步 `cam_yaw`。
   - 3D 物理残骸拖到 1.0~1.4s 淡出结束后才生成，且滞空碎块缺少燃烧烟火拖尾。
2. **存活受损表现不足**：
   - 8 座防御塔此前仅在 `HP ≤ 50%` 瞬间硬切 `*_DMG.png`，`51%~99%` 无连续视觉过渡；采矿站无任何受损贴图变化。
   - `_cnc4_damage_world_pos()` 只返回首个匹配骨骼，未覆盖多骨骼挂点；在 RA3 三维地图下沿用 RA2 等距 `project()` 反算位置会随镜头旋转偏移。

## 实际修改入口

1. [`shaders/cnc4_object_gdi.gdshader`](../../shaders/cnc4_object_gdi.gdshader)：
   - 新增 `damaged_diffuse_map`、`has_damaged_diffuse`、`collapse_darken` uniform（默认关闭，零破坏既有材质测试）。
   - `damage_amount` 驱动 `92% → 48% HP` 平滑混合至 `*_DMG.png`；保留 `has_damage_map` 原版 UV2 弹孔；既无 `*_DMG` 又无 `GUObject_Holes` 时（采矿站）叠加程序化焦痕灼伤与高光哑光化；倒塌期按 `collapse_darken` 逐步炭化变暗并熄灭阵营发光带。
2. [`scripts/buildings/cnc4_building_model.gd`](../../scripts/buildings/cnc4_building_model.gd) & [`scripts/buildings/cnc4_building_renderer.gd`](../../scripts/buildings/cnc4_building_renderer.gd)：
   - 绑定 `_dmg_tex` 至 `damaged_diffuse_map` / `has_damaged_diffuse`，每帧对全部 `CNC4_SHADER` 材质同步连续 `damage_amount`。
   - 受损烟火扩展为三档：`≤60%` 轻烟、`≤50%` 多点浓烟/电花 + `dmg_light`、`≤28%` 全挂点烈焰/黑烟/电花。
   - 新增 `_cnc4_damage_points(in_3d_stage)` 多骨骼收集，RA3 三维地图下按 `_world_angle` 与模型高度直接换算世界坐标与 3D `lift`，消除镜头旋转偏位。
   - 新增 `prepare_collapse(on_water)` 与升级 `sample_collapse(shake, sink, tilt, render_vp, collapse_k)`：统一开启 `ground_clip_y = -0.5`、隐藏护盾与全部灯光、同步焦黑暗化及按地图模式控制离屏 `SubViewport`。
3. [`scripts/render/native_fx.gd`](../../scripts/render/native_fx.gd)、[`scripts/render/native_death.gd`](../../scripts/render/native_death.gd)、[`scripts/render/cnc4_death.gd`](../../scripts/render/cnc4_death.gd)、[`scripts/units/cnc4_wreck_3d.gd`](../../scripts/units/cnc4_wreck_3d.gd)、[`scripts/render/native_debris.gd`](../../scripts/render/native_debris.gd)：
   - 新增 `tick_damage_fx_points()` 支持多点烟火。
   - 升级 `Cnc4BuildingDeathNode`：双地图分流（`_tick_collapse_ra2_map` / `_tick_collapse_ra3_map`）、倒塌初期（`k >= 0.14`）立即抛射 3D 物理残骸并按 EA OCL 为爬行者与大型建筑补双组残骸、支持暂停冻结与战争迷雾隐身、RA2 地图绘制渐隐地面阴影。
   - `NativeDebris` 补齐滞空碎块燃烧烟火拖尾与等距/3D 镜头朝向同步。
4. [`scripts/world/ra3_world_3d_stage.gd`](../../scripts/world/ra3_world_3d_stage.gd) & [`scripts/world/ra3_stage_feedback.gd`](../../scripts/world/ra3_stage_feedback.gd)：
   - `_sync_death_proxies()` 正式接管 `Cnc4BuildingDeathNode`（过滤护盾网格、绑定 `_bind_object_lighting`、同步动态下沉裁地 `ground_clip_y` 与战争迷雾可见性、停用 `SubViewport`）。
   - `_draw_death_ra3_map()` 在 `_stage_3d_rendered == true` 时跳过 2D 贴片；`_draw_debris_ra3_map()` 同步 `stage.cam_yaw`。

## 验证方法、证据与未验证范围

- **引擎与环境**：Godot 4.7.2 无头模式，独立 `%TEMP%\irontide_cnc4_dmg_iso` 隔离 `APPDATA`/`LOCALAPPDATA`。
- **已通过的无头实测（均 0 ERROR / 0 WARNING）**：
  1. [`tests/cnc4_building_damage_collapse_regression.tscn`](../../tests/cnc4_building_damage_collapse_regression.tscn)：**`CNC4_BLDG_DMG_COLLAPSE checks=384 failed=0`（EXIT=0）**，覆盖全部 13 座 C&C4 建筑的满血/轻损/半血/重损/修复连续 `damage_amount`、贴图绑定、双地图多点受损挂点、火焰黑烟粒子，以及 RA2/RA3 双地图摧毁倒塌（地面裁切、护盾与灯光隐藏、早期残骸抛射、下沉倾倒焦黑、3D 舞台代理创建与释放、暂停冻结、战争迷雾隐身）。
  2. [`tests/map_render_split_regression.tscn`](../../tests/map_render_split_regression.tscn)：**`MAP_RENDER_SPLIT checks=229 failed=0`（EXIT=0）**（含新增 `_check_cnc4_collapse_split()`）。
  3. [`tests/cnc4_gdi_material_regression.tscn`](../../tests/cnc4_gdi_material_regression.tscn)：**`objects=50 materials=[134, 21, 7, 3, 33, 34] FAIL=0`（EXIT=0）**。
  4. [`tests/cnc4_sale_regression.tscn`](../../tests/cnc4_sale_regression.tscn)：**`CNC4_SALE_REGRESSION checks=420 failed=0`（EXIT=0）**。
  5. [`tests/cnc4_gdi_skirmish_regression.tscn`](../../tests/cnc4_gdi_skirmish_regression.tscn)：**`CNC4_GDI_DONE errors=0`（EXIT=0）**。
- **未验证范围**：
  - 尚未运行有头 GPU 实机窗口目检（RA2 等距地图与 RA3 三维地图下各建筑连续战损过渡、多点烟火位置、3D 倒塌裁地观感与残骸拖尾密度待实机试玩确认）。
