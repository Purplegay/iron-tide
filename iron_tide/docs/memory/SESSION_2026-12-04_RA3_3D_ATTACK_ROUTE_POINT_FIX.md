# RA3 三维战场攻击路线目标点错位修复记录（2026-12-04）

## 问题现象与根因

- **用户反馈**：在 RA3 三维雪地地图中，选中己方单位攻击空中 `C4GDI_ORCA`（奥卡战机）时，红色虚线攻击路线的终点菱形落在了奥卡战机上方很远的雪地道路上，未能命中空中目标机体。
- **查实机制**：
  1. `scripts/world/movement_order_preview.gd` 的 `routes()` 原本面向 RA2 二维等距地图，对攻击目标调用 `target.art_center()`。对于空中单位（如 `NativeUnitModel.center()` 或 `RA2Art.draw_center()`），`art_center()` 会把屏幕抬升高度 `-lift` 经 `RA2Art.art_dir()` 按 `1 / Iso.K`（约 `2×`）换算成向北的二维世界地面偏移，以抵消二维等距投影的 Y 轴压缩。
  2. `scripts/world/ra3_stage_feedback.gd` 直接消费 `Preview.routes()` 输出的二维点，再逐段喂给 `stage.world_2d_to_3d(points[i], true, 0.12)`。这会把二维等距假高度偏移当成真实 3D 地面 XZ 位移（且 Y 锁死在 `0.12` 贴地高度），导致攻击空中单位时终点飞到目标后方远处地面，且镜头旋转时偏离屏幕正上方；对高大建筑/载具也会产生等距偏位，同时还会额外调用 `NativeUnitModel.sync_pose()` 误触发 2D SubViewport 重绘。
  3. 选中空中单位在 3D 地图上的攻击/移动路线起点此前也固定贴地（`0.12`），未从空中机体位置引出；2D 路径中 `order_queue` 排队攻击目标此前也使用了 `_visual_origin` 而非 `_visual_target_point`。

## 实际修改入口

1. `scripts/world/movement_order_preview.gd`
   - `routes(world, interpolated := false, use_art_center := true)` 与 `_visual_target_point(..., use_art_center := true)`：
     - 保留默认 `use_art_center = true` 的二维等距行为不变，并将 `order_queue` 排队攻击目标统一改为 `_visual_target_point`。
     - 为每条路线附带与 `points` 等长的 `actors` 数组（实体为 `Unit`/`Building`，地面点与 `ForceFirePoint` 为 `null`）。
     - 3D 舞台传入 `use_art_center = false` 时跳过 `art_center()`，避免在 3D 地图触发 2D 精灵/模型 `sync_pose()`。
2. `scripts/world/ra3_world_3d_stage.gd`
   - 新增 `_meshes_world_center_3d()`（跳过 `layers & 1 == 0`、`fx`/`shield` 着色器）、`_billboard_center_3d()`（带空值保护与 `body_frame_bounds` 可见区域修正）与 `actor_order_point_3d(actor, fallback_2d, ground_origin := false)`。
   - 地面/水面单位的非攻击移动起点保持贴地 `0.12`；攻击起终点、排队实体目标与空中/浮空单位起点直接取 3D 实体主体网格包围盒中心、可见广告牌 3D 中心或真实 `_unit_extra_y()` 高度；`ForceFirePoint` 与地面航点仍锚定在地形/水面 `+0.12`。
3. `scripts/world/ra3_stage_feedback.gd`
   - `draw()` 调用 `Preview.routes(world, not world.paused, false)`，并通过帧内缓存 `_order_point_3d()` 复用同目标 3D 锚点，避免多单位集火同一目标重复遍历网格。
4. `tests/ra3_infinity_isle_regression.gd`
   - 在 `_check_stage_interpolation` 中新增 6 项 3D 攻击点断言：验证 `actors` 实体传递、空中 `C4GDI_ORCA` 攻击点位于真实 3D 飞行高度而非地面漂移、挂接 3D 网格后精确命中包围盒中心、镜头旋转 90° 后仍与机体屏幕对齐、`ForceFirePoint` 保持贴地以及空中单位移动起点位于飞行高度。

## 验证范围与结果

- **引擎与环境**：`%LOCALAPPDATA%\Programs\Godot\Godot_v4.7.2-stable_win64_console.exe` 无头隐藏模式，独立 `%TEMP%` 联接隔离项目 + 无 BOM `override.cfg`（`config/use_custom_user_dir=true`）+ 独立 `APPDATA`，传 `--campaign-test-no-autosave`，未触碰玩家存档。
- **通过项**：
  - `res://tests/movement_order_regression.tscn`：**54/54**（`failed=0`，stderr 为空）。
  - `res://tests/map_render_split_regression.tscn`：**293/293**（`failed=0`，stderr 为空）。
  - `res://tests/ra3_infinity_isle_regression.tscn`：新增 6 项 3D 攻击点与空中起点断言 **6/6 全部通过**，stderr 为空（总计 `passed=103 failed=4`，其中 4 项失败为既有的 `_check_stage_interpolation` 离屏手动帧插值断言，本次未改动 `_frame_interp_frac`）。
  - `res://tests/force_fire_regression.tscn`：路线与排队相关断言通过（总计 `197/199`，2 项失败为既有的 `force_fire_regression.gd:276` 友方建筑炮伤释放问题）。
- **未验证范围**：未启动有头 GPU 窗口对雪地 3D 地图中奥卡战机、旋转镜头与多单位齐射画面做人工目检，需玩家实机试玩复核。
