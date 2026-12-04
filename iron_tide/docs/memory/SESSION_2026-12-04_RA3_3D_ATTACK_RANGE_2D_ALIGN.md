# 2026-12-04 · RA3 三维战场攻击范围圈与 2D 对齐修复

## 现象与根因核实

玩家在 RA3 三维地图中使用 3 辆 `R3APOC`（主炮射程 `225.0 px`）从北偏东方向攻击敌方 2D 建筑 `GAAIRC`（盟军空指部，`3x2`、`188x162` SHP）时，发现单位已停下开火，但青色攻击范围圈却悬在建筑北侧空草地上，红色攻击指令虚线与目标菱形落在建筑最底角、远超射程环，与 2D 地图表现对不上。

经无头 Godot 实测 `GAAIRC` 几何与 3D 透视投影数学核对，定位出三处叠加原因：

1. **`Building.art_center()` 在 3D 地图失效（[building.gd](../../scripts/buildings/building.gd)）**：
   - `Ra3World3DStage` 接管渲染后将 `battle.visible = false`，导致 `Building._draw()` 从不执行，`_art_source` 始终为空且 `_art_frame == -1`。
   - `art_center()` 命中早退分支直接返回 `global_position`（`GAAIRC` 的最南角停机坪尖端），比 2D 中 `RA2Art.draw_center()` 算出的视觉中心（`screen_xz = (-16.5, -127.8)`）偏南约 `128 px`。
   - 因此 `R3APOC` 在极限射程开火时，到 `GAAIRC` 北侧逻辑占地边缘距离为 `225 px`，到 2D `art_center()` 为 `231.5 px`（紧贴射程环），但在 3D 地图上红线终点却被拉长到 `358.8 px`（约 `1.595×` 射程半径）。
2. **2D RA2 建筑广告牌在 3D 舞台锚定在南角而非逻辑占地形心（[ra3_world_3d_stage.gd](../../scripts/world/ra3_world_3d_stage.gd)、[ra3_stage_2d_fx.gd](../../scripts/world/ra3_stage_2d_fx.gd)、[ra3_build_preview.gd](../../scripts/world/ra3_build_preview.gd)）**：
   - 实测 `GAAIRC` 逻辑占地 `footprint_poly()` 在 `screen_xz` 下跨 `z = [-133.8, +18.2]`，形心 `depth_anchor()` 位于 `z = -57.8`，而节点原点 `global_position` 位于 `z = 0`（南角）。
   - 在 2D 等距（`Iso.K = 0.5`）下，`-133.8 × 0.5 = -66.9 px` 恰好等于 SHP 绘制底盘北角，逻辑占地与贴图零缝隙贴合。
   - 在 3D 俯视角（默认 `52.5°`、拉高可达 `72°`，`sin(pitch) = 0.793..0.951`）下，地面南北向展开近 `1.6×..1.9×`，将 2:1 广告牌钉死在南角 `z = 0` 会把全部北向偏差堆在建筑北侧，导致逻辑占地北端伸入空草地，北侧来袭单位的射程环无法接触建筑贴图底盘。
3. **3D 攻击范围环与 2D `AttackRangePreview` 的插值与样式差异（[attack_range_preview.gd](../../scripts/world/attack_range_preview.gd)、[ra3_stage_2d_fx.gd](../../scripts/world/ra3_stage_2d_fx.gd)、[ra3_stage_feedback.gd](../../scripts/world/ra3_stage_feedback.gd)）**：
   - 3D 攻击范围环此前直接使用未插值的 `actor.global_position`，与 3D 单位渲染位置 `stage.actor_visual_position(u)` 和指令预览线存在一帧滞后。
   - 3D 下部署预览环与最小射程盲区环此前绘制为实线，且部署预览在多圈时被错误乘以 `0.65` 透明度、盲区环在停火态未切为 `INACTIVE` 灰显。

## 实际改动

- [scripts/buildings/building.gd](../../scripts/buildings/building.gd)：`art_center()` 在 `_art_source` 未绘制时按成品 `_ra2` / 建造 `_buildup_art` / 围墙 / `depth_anchor()` 回退计算，与 2D 视觉中心一致。
- [scripts/world/ra3_world_3d_stage.gd](../../scripts/world/ra3_world_3d_stage.gd)：2D 非围墙 RA2 建筑代理的 `root.position` 改锚定到 `b.depth_anchor()`，并按 `Building.art_to_ground` 精确逆变换计算 `art_shift` 抵消 `base_px`（同步惠及主体、动画层、炮塔、描边、点选与血条锚点，同时记录 `rec.art_shift`）。
- [scripts/world/ra3_stage_2d_fx.gd](../../scripts/world/ra3_stage_2d_fx.gd)：`_draw_building_fire` 同步减去 `rec.art_shift` 保持火焰贴合建筑像素；`_draw_repair_indicator` 改用 `b.depth_anchor()`；`_draw_tactical_ranges` 对单位使用 `stage.actor_visual_position(actor)` 插值中心，并对部署预览与最小射程调用虚线环并对齐颜色规则。
- [scripts/world/ra3_build_preview.gd](../../scripts/world/ra3_build_preview.gd)：2D 建筑放置虚影着色器补充 `anchor_x`，按 `placement_poly` 形心与 `RA2Art.anchor` 对齐放置虚影与落成建筑。
- [scripts/world/attack_range_preview.gd](../../scripts/world/attack_range_preview.gd)：结果字典补充 `actor` 字段供 3D 舞台读取插值位置（2D 路径不变）。
- [scripts/world/ra3_stage_feedback.gd](../../scripts/world/ra3_stage_feedback.gd)：保持 `draw_ring()` 5 参数签名兼容既有探针，新增 `draw_dashed_ring()` 支持贴地虚线环。
- [tests/ra3_stage_building_turret_regression.gd](../../tests/ra3_stage_building_turret_regression.gd)：新增 6 项回归断言覆盖 3D 隐藏 2D 建筑 `art_center()`、`GAAIRC` 占地形心锚定与 `art_shift`、以及 3D 范围环插值中心与虚线盲区/停火灰显。

## 验证范围与结果

使用 Godot 4.7.2 无头控制台版与独立 `%TEMP%` 隔离 `APPDATA`：
- `tests/ra3_stage_building_turret_regression.tscn`：**103/103** 通过（`EXIT=0`）
- `tests/map_render_split_regression.tscn`：**206/206** 通过（`EXIT=0`）
- `tests/dock_depth_regression.tscn`：**15/15** 通过（`EXIT=0`）
- `tests/ra3_stage_2d_fx_regression.tscn`：**11/11** 通过（`EXIT=0`）
- `tests/ra3_infinity_isle_regression.tscn`：98/99（仅既有 `ORCA stays above water surface over deep seabed` 基线项，无新增回归）

待验证范围：有头 GPU 实机下 RA3 3D 地图攻击 2D 建筑的射程圈、红线、建筑火焰与放置虚影观感待玩家实机确认。
