# 会话交接：单机 SLG《铁潮：战区指挥》108 战区强离散布局 + 多样化迷雾云团 + 全图连接路（未探索灰色 / 断桥断路）（2026-12-02）

## 1. 背景与诉求

响应用户实机截图反馈：
1. **节点仍不够分散、排列过于规整**：旧版格距 `16.5×14.5` 偏紧、偏移仅 `±0.15` 格，且 108 处 3D 迷雾云团使用完全一致的 5 瓣花朝向与大半径（约 `11.0`），拉远视角下呈现明显横平竖直的印章网格感；
2. **连接路需全图提示，未探索呈灰色，且部分路段可能中断**：旧版 `_draw_sector_links()` 直接跳过双端均未探索的公路，且 195 条网格边全连通无断路/断桥。

## 2. 实际改动与查实机制

- [grand_world_map.gd](../../scripts/warzone/grand_world_map.gd)：
  - 沉淀 `RIVER_PATHS` 为 6 条大河的单一真相源，在 `_ensure_index()` / `_build_road_network()` 中构建 195 条战略连接路并自动判定跨河桥梁（`kind = "bridge"`）与陆路（`kind = "road"`）；
  - 保护开局核心走廊（`s_0_4` 周边、`s_1_4` 四向与 `s_1_4→s_2_4→s_3_4`、`s_2_3` 与终局 `s_11_4` 主通道），确定性均衡生成 **38 处断路（22 处跨河断桥 + 16 处内陆塌方断路）**，并通过 BFS 严守全部 108 战区单一连通且每节点至少保留 2 条通路；
  - 新增 `road_key()`、`all_roads()`、`broken_roads()`、`road_info()`、`is_road_broken()`、`are_connected()`、`raw_grid_neighbors()`；`neighbors()` 改为仅返回完好可通行邻接，使行军 BFS、寻路、生产覆盖跳数、邻接连携与 AI 进攻统一遵循断路规则。
- [grand_world_3d_stage.gd](../../scripts/warzone/grand_world_3d_stage.gd)：
  - 扩大沙盘格距至 `CELL_X = 22.5`、`CELL_Z = 20.0`（`MAP_W = 270.0`、`MAP_H = 180.0`，`MAX_CAM_DIST = 264.0`），保持 `TILE_BASE_SIZE = 7.80` 独立方形块宽不变，大幅释放节点间地形留白；
  - 新增静态缓存布局 `_ensure_layout_cache()`：结合奇偶行错峰、宏观行列蛇形波、`±0.42` 格强确定性个体散落、外圈有机凹凸与 18 轮物理松弛（全对互斥最小距 `14.8`、平面拓扑保序零道路交叉、河岸轻退让），实测全图任意两点最小距 `14.54`、平均偏离规整格心 `0.44` 格；`nearest_sector_at_xz()` 升级为全图 108 点精确 Voronoi 拾取；
  - 3D 河流直接驱动自 `WorldGrid.RIVER_PATHS`；非跨河陆地断路中点自动点缀 3D 塌方山岩；108 处未探索 3D 迷雾云团收紧尺寸（`SHROUD_EDGE_RADIUS = 4.45`）并随机化 `3~5` 朵云泡、35 档 Y 轴旋转、缩放与三档深浅材质。
- [grand_world_canvas.gd](../../scripts/warzone/grand_world_canvas.gd)：
  - 新增 `_road_curve_xz_spec()` / `_road_curve_screen_pts()` / `_road_point_screen()`，使每条公路在 XZ 平面按确定性微弧自然弯曲、精准起止于已探索方块外缘与未探索迷雾云团边缘；
  - 重构 `_draw_sector_links()` 绘制全图 195 条路：未探索完好路显示清晰灰色公路（含跨河桥栏），前沿半探索路自蓝青过渡为灰色虚线，双端已探索保留翠绿/赤红/暗红公路；断桥/断路两侧仅绘 `0.0~0.30` 与 `0.70~1.0` 截断残路配锯齿断口、中段留空并绘灰色（未探）或红橙（已探/聚焦）`✕` 与 `✕ 断桥`/`✕ 断路` 标牌；
  - 同步更新 `_draw_reachable_sector_glow()`、`_draw_tech_walk_path_preview()` 贴合弯曲公路，`_draw_selected_army_floating_unit()` 在断路方向禁用拉线手柄并绘灰红 `✕`，`_update_drag_path_to_pos()` 标出「断桥/断路受阻 · 需绕行」，右上角 108 格雷达底层同步绘制淡灰连通网（断路留空）。
- [grand_world_state.gd](../../scripts/warzone/grand_world_state.gd)：
  - `move_army_to_sector()` 增加直接穿越断路时的清晰绕行拦截文案（提示需绕行格数）。
- [warzone_grand_world_regression.gd](../../tests/warzone_grand_world_regression.gd)：
  - 新增第 21 组回归，覆盖 195 条连接路 / 22 断桥 + 16 陆地断路 / 108 战区全连通、强离散最小全对间距（`14.54 ≥ 13.0`）与平均偏移（`0.44 ≥ 0.30`）、迷雾云团 35 档朝向多样性，以及断路真实阻挡直行与悬浮方向手柄禁用态。

## 3. 验证结果与未验证范围

- **Godot 4.7.2 无头隔离存档实测（均 0 失败、0 脚本/着色器报错、退出码 0）**：
  - [warzone_grand_world_regression.tscn](../../tests/warzone_grand_world_regression.tscn)：**98 / 98 PASS**
  - [warzone_v7_macro_regression.tscn](../../tests/warzone_v7_macro_regression.tscn)：**41 / 41 PASS**
- **待有头实机试玩确认范围**：不同缩放倍率下强离散节点与大片留白的构图观感、灰色未探索连接路与深色大陆/发光大河的亮度对比度、断桥/断路锯齿断口与 `✕` 提示的可读性。
