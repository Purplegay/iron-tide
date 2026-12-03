# v0.38 · 2026-12-03 · 3D 透视战场建造与展开预览补全

## 问题现象与根因

- **现象**：在 3D 透视战场（`Ra3World3DStage`，如《红警3 · 无限岛》）中选择建筑建造（如 C&C4 GDI 自动采集站 `C4GDI_MINING_STATION`、防御塔、经典 RA2/YR 建筑或基地车/爬行者展开 `mcv_site`）时，鼠标仅显示禁止/移动光标，地图上缺少建筑模型预览、占地格网、300 采矿范围圈、建造范围领地及选址原因提示。
- **根因**：
  1. `Ra3World3DStage.setup()` 将传统 2D `battle.visible = false` 隐藏后，2D `Battle._draw_build_preview()`、`_build_ghost_layer`、`BuildRangePreview` 与 `hp_overlay` 建造说明均不可见。
  2. `Ra3World3DStage._sync_build_ghost()` 原仅在 `world_2d_to_3d(snapped, false, 0.16)` 放置一张 1×1 水平 `PlaneMesh` 贴花（无任何 3D/2D 建筑模型预览、未传 `on_water=true` 在水域沉底、无坡面贴合易埋入斜坡草地、未传 `bfacing` 忽略 4 向旋转、不支持 `mcv_site` 与悬停展开预览，也未绘制占地格网、300 采矿范围圈、建造领地边界与说明标签）。
  3. `BuildRangePreview.update_expansion()` 仍直接调用 `world.get_global_mouse_position()` 而非 `world.world_mouse_pos()`；`battle_cursor.gd` 放置光标判定未调用 `snap_build_pos()`、未读取 `struct_ready` 与 `_build_facing`，导致光标与实际落点/朝向判定存在偏差。

## 实际改动入口

- 新增 [ra3_build_preview.gd](../../scripts/world/ra3_build_preview.gd)：3D 透视战场统一建造与展开预览模块：
  - 覆盖 `armed_build`、`mcv_site` 与 `mcv_hover`（悬停展开按钮）三类预览，尊重 `battle.preview_override`、`_build_facing`、`ra3_angle` 及侧栏鼠标遮挡判定。
  - **真 3D 建筑幽灵**：对 `cnc4_model` 建筑（含 C&C4 GDI 自动采集站/防御塔/爬行者基地及 RA3 苏联 T1 建筑）复用 `Cnc4BuildingModel.resources` 网格与骨骼静态展开姿态，直接在 `_root_3d` 渲染带漫反射纹理 + 方向光与 Fresnel 轮廓光的绿/红半透明 3D 模型（`render_priority = 4`，支持水陆 `ground_clip_y` 与精确 `Iso.ANGLE - world_angle` 朝向对齐）；对经典 RA2/YR 2D 建筑渲染带阵营色重映射的绿/红半透明相机公告板幽灵。
  - **贴地 3D 投影战术叠加层**：在 `_overlay_2d` 按 3D 地表/水面高度分段投影绘制建造范围领地（青色当前范围 + 绿色新增范围）、自动采集站 `300` 采矿范围圈、爬行者维修光环与建造半径圈、连墙计划段、真实底盘多边形与内部 `foundation` 格网（`2x2`/`4x3`/`3x4`）、四角标、十字准心、C&C4/RA3 正面朝向箭头（支持 `R` 旋转）及视口内钳位的中文状态说明胶囊框。
- 更新 [ra3_world_3d_stage.gd](../../scripts/world/ra3_world_3d_stage.gd)：接入 `build_preview` 的 `sync()`、`draw_ground_overlay()`、`draw_caption_overlay()` 与 `_exit_tree()` 清理，隐藏旧版平铺 `PlaneMesh` 占位贴花。
- 更新 [build_range_preview.gd](../../scripts/world/build_range_preview.gd)：改用 `world.world_mouse_pos()` 并在新增范围预测中透传 `bfacing`。
- 更新 [battle_cursor.gd](../../scripts/ui/battle_cursor.gd)：放置光标统一按 `snap_build_pos(world)`、`struct_ready` 与 `_build_facing` 判定。
- 顺手修正并行提交遗留的 [ra3_stage_feedback.gd](../../scripts/world/ra3_stage_feedback.gd) 5 处无类型表达式 `:=` 推断报错，恢复项目零报错导入。
- 更新 [cnc4_building_model.gd](../../scripts/buildings/cnc4_building_model.gd)：新增 `world_angle_for_building()` 与 `facing_for_world_dir()`，将鼠标拖拽世界方向向量精确映射到 C&C4 与 RA3 苏联 T1（`ra3_angle`）的 4 向朝向。
- 更新 [battle.gd](../../scripts/world/battle.gd) 与 [hud.gd](../../scripts/ui/hud.gd)：移除 `KEY_R` 旋转建筑预览拦截，新增 2D/3D 共用的起义时刻式按住左键拖动旋转状态机（`begin_build_rotate` / `update_build_rotate` / `finish_build_rotate` / `cancel_build_rotate` / `build_preview_world_pos`）；左键按下锁定落点、拖动超过 14px 实时按方向向量切换朝向并绘制旋转指引环与方向线、松开左键按最终朝向落成、按住期间点击右键/Esc 直接取消，拖出至 HUD 边界松开不丢事件。
- 新增回归与 GPU 验收场景 [ra3_3d_build_preview_regression.tscn](../../tests/ra3_3d_build_preview_regression.tscn) / [ra3_3d_build_preview_regression.gd](../../tests/ra3_3d_build_preview_regression.gd)。

## 验证方法与证据范围

- **引擎与隔离环境**：Godot `4.7.2`（`Godot_v4.7.2-stable_win64_console.exe` / `Godot_v4.7.2-stable_win64.exe`），全部独立隔离 `APPDATA`/`LOCALAPPDATA`（`../.validation/build_preview_3d_20261203/`），不触碰玩家存档。
- **无头导入**：`--headless --import` `IMPORT_EXIT=0, IMPORT_ERRS=0`。
- **无头回归**：
  - `res://tests/cnc4_mining_regression.tscn`：`MINING_EXIT=0`，`MINE DONE errors=0`。
  - `res://tests/ra3_3d_build_preview_regression.tscn`：`PASS=7 FAIL=0`，退出码 `0`。
- **未激活私有隔离桌面真机 GPU 验收**（RTX 5060 Ti，`tools/windows_isolated_desktop.py`）：
  - `res://tests/ra3_3d_build_preview_regression.tscn`：**`PASS=25 FAIL=0 GPU=true`**，`godot.log` **0 ERROR / 0 WARNING**（覆盖 `KEY_R` 不再旋转、按住左键锁定锚点拖动旋转、右键取消不误建、松开左键按旋转后 `NW` 朝向落成、MCV `mcv_site` 展开预览与经典 RA2 建筑公告板+建造领地）。
  - 已目检四象限合图 `../.validation/build_preview_3d_20261203/gpu_out/build_preview_3d_verify.png`：自动采集站合法绿位、按住左键拖动旋转态（贴地旋转指引环 + 锚点至指针青色方向线 + 放大朝向箭头 + 提示框）、爬行者 MCV `mcv_site` 真 3D `4x3` 展开预览、经典 RA2 发电厂公告板幽灵 + 青/绿建造范围领地边界全部清晰准确。
- **未验证范围**：其他 4 张起义 3D 地图（火山岛/工业强权/雪地水库/研磨峡谷）与连墙/水上船坞的多角度实时拖拽手感待有头实机试玩进一步确认。
