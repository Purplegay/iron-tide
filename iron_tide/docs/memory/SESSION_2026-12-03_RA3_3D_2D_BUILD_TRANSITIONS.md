# 2026-12-03 · 3D 透视战场 2D 建筑展开位移、建造厂收起倒放与出售阵营色修复

## 现象与背景

在 RA3 3D 透视战场（`Ra3World3DStage`）游玩 2D RA2/YR 阵营时，常规 2D 建筑放置建造动画（`*MK`）与建造厂施工动画（`productionanim`）已正常工作，但排查中查实 3 处 2D 建造/收起/出售过渡缺口：

1. **2D 建造厂收起变回基地车无动画**：`Ra3World3DStage._update_unit_proxy()` 未接入 `ConstructionTransition.repack_visual(u)`，收起 2D 建造厂/奴隶矿场时会直接切回载具贴图，不播放倒放收起序列。
2. **2D 基地车展开缺少平滑位移过渡**：`Ra3World3DStage._update_building_proxy()` 在 `building_up` 分支计算 `base_px` 时未叠加 `ConstructionTransition.deployment_shift(b)`（2D 侧 `Building._draw_buildup()` 已平滑吸收展开偏移）。
3. **2D 建筑出售倒放丢失阵营色且脱离 3D 深度缓冲**：`ra3_stage_2d_fx.gd` 的 `_draw_building_sale()` 直接在共享 2D 覆盖层 `canvas.draw_texture_rect_region()` 绘制原图，无法应用 `house_remap` 房色重映射，导致苏联/尤里/自定义色 2D 建筑在 3D 地图出售时会短暂显示为默认盟军蓝，且不参与 3D 深度遮挡。

## 实际改动

- `iron_tide/scripts/buildings/building_sale_fx.gd`：
  - 新增 `house_color`、`side`、`on_water` 字段，并在 `play(building)` 中记录被售建筑的真实阵营色（`building._col`）、所属方与水上标记，不影响原有 2D 绘制。
- `iron_tide/scripts/world/ra3_world_3d_stage.gd`：
  - `_update_building_proxy()`：`building_up` 期间在 `base_px` 叠加 `ConstructionTransition.deployment_shift(b)`，与 2D `_draw_buildup()` 展开位移过渡保持同源。
  - `_update_unit_proxy()`：接入 `ConstructionTransition.repack_visual(u)`；收起期间切换至建造序列图集并按倒放帧渲染、保留阵营色重映射、复用 2D 建筑 `1.10` 公告牌缩放与建筑前置深度偏置并隐藏独立炮塔，收起结束后自动恢复载具精灵。
  - 新增 `_sale_proxies` 与 `_sync_sale_proxies()`（由 `_sync_entities()` 每帧调用）：将 `building_sale_visuals` 组中的 2D `BuildingSaleFx` 接入与建筑代理同源的 `BILLBOARD_SHADER` 3D 公告牌（保留阵营色重映射、水上/地形高度、3D 深度缓冲与迷雾可见性），并在倒放结束释放后自动清理代理。
- `iron_tide/scripts/world/ra3_stage_2d_fx.gd`：
  - 当 `stage` 具备 `_sync_sale_proxies` 时跳过 2D 覆盖层的 `_draw_building_sale()`，避免无房色 2D 贴片重复叠画。
- `iron_tide/tests/ra3_stage_building_turret_regression.gd`：
  - 追加 15 项无头断言，覆盖 2D MCV `deployment_shift` 展开位移及完工归零、2D 建造厂收起倒放（`NACNSTMK` 末帧起播、阵营色保留、隐藏炮塔、帧号递减、完工切回 `SMCV`）及 2D 建筑出售 3D 公告牌（贴图绑定、阵营色重映射、帧号倒放推进、结束后自动清理）。

## 验证范围与结果

- **已验证（无头隔离回归）**：
  - 使用 Godot 4.7.2 控制台版（`Godot_v4.7.2-stable_win64_console.exe`）与独立隔离 `APPDATA` 无头执行 `res://tests/ra3_stage_building_turret_regression.tscn`：
    - **`RESULT checks=97 failed=0`**（零报错、零告警）。
- **未验证范围**：
  - 尚未在有头 GPU 窗口中实机目检 3D 地图上 2D MCV 展开/收起连续观感与多阵营 2D 建筑出售深度遮挡表现（待有头试玩确认）。
