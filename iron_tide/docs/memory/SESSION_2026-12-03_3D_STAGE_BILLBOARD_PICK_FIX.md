# 3D 透视战场 2D 单位脚底锚点与悬停/点选判定点对齐（v0.38）

日期：2026-12-03 · 版本：`0.38`（`iron_tide/project.godot`）

## 问题与根因

用户反馈 3D 透视战场（`Ra3World3DStage`，如无限岛）中敌方「重装大兵（`GGI`）」的鼠标判定点与悬停红圈明显偏低，落在精灵脚底下方很远处，血条也压在精灵脚下。查实存在两层叠加根因：

1. **2D Billboard 硬编码 `anchor_y = 0.34` 与大画布 `forward_clear = sy * 0.28` 导致 SHP 步兵浮空**：
   - RA2 SHP 步兵贴图底部包含大量透明留白（实测 `GGI` 帧 `94×78`，脚底 `footY = 43`，底留白 `35px`；`E1` 留白 `30px`、`SNIPE` 留白 `38px`、`E2` 留白 `45px`）。
   - `ra3_world_3d_stage.gd` 对所有 2D 单位/建筑硬编码 `anchor_y = 0.34`，而 `ra3_unit_billboard_3d.gdshader` 将整幅含留白画布沿 `cam_up` 上抬 `0.34 * sy` 并沿 `cam_back` 前推 `0.28 * sy`，令步兵脚底漂浮于地面逻辑坐标（地面选中圈）上方约 30–40 屏幕像素，且超过了原本按 `extra_y = 3.2` 投影的血条高度。
2. **3D 舞台下悬停与攻击判定仍走 2D 地面坐标回退**：
   - `Ra3World3DStage.setup()` 隐藏了旧 2D `battle.visible = false`，2D `_draw()` 不运行、单位 `_art_frame == -1`。
   - `battle_cursor.gd`、右键 `_issue_order`、技能与建筑命令调用 `battle._pick_at` / `_pick_enemy_at` / `_pick_building_at` 时，传入的是射线与 3D **地面**的交点 `screen_to_world_2d(mouse)`，在 `unit.hit_test()` 中退回地面小圆 `distance_to(global_position) <= radius + 10.0`。同时 `_handle_single_left_click` 使用另一套硬编码屏幕圆，导致悬停、左键选中、右键攻击互不对齐且判定点偏下。

## 实际修改

- [shaders/ra3_unit_billboard_3d.gdshader](../../shaders/ra3_unit_billboard_3d.gdshader)：新增 `anchor_x`（水平居中锚点）与 `forward_bias`（按可见内容高度控制防穿模前推，负值兼容旧 `sy * 0.28`），在 `vertex()` 中按 `cam_right * (sx * anchor_x) + cam_up * (sy * anchor_y) + cam_back * forward_clear` 定位公告板中心。
- [scripts/world/ra3_world_3d_stage.gd](../../scripts/world/ra3_world_3d_stage.gd)：
  - `_update_unit_proxy()` 与 `_update_building_proxy()` 改按 2D 同源公式 `RA2Art.span_anchor()` / `RA2Art.anchor()` 与 `base = (-a.x, r * 0.35 - a.y)` 精确换算 `anchor_x`、`anchor_y` 及按可见高度缩放的 `forward_bias`；独立炮塔基于车身 `base_px + draw_offset` 像素级对齐。
  - `_draw_screen_overlay()` 对 2D 公告板单位按屏幕可见像素矩形顶边 `vis.position.y - 6.0` 定位血条，保证血条稳落头顶正上方。
  - 新增统一屏幕空间拾取链：`resolve_pick_screen_pos()`（缓存最近一次 `screen_to_world_2d` 屏幕坐标）、`_billboard_screen_rect()`、`_sprite_visible_screen_rect()`、`_sprite_hits_screen_point()`（主体 + 炮塔像素级精确命中 tier 0 与 5px 紧致可见框容差 tier 1）、`_meshes_hit_screen_point()`（3D 模型及原生 3D 地图建筑 AABB 投影凸包 tier 0 / 外框 tier 1）、`pick_actor_at_screen()`；`_sprite_in_box()` 复用同一投影矩形；`_handle_single_left_click()` 统一走 `pick_actor_at_screen()`（悬停与点击一致，支持 Shift 加减选、双击同类、点击部署、点击敌方查看血条）。
- [scripts/world/battle.gd](../../scripts/world/battle.gd)：`_pick_at()`、`_pick_enemy_at()`（保留海豚解救章鱼判断）与 `_pick_building_at()` 在 `stage_3d.ready_ok` 时直接委托 `stage_3d.pick_actor_at_screen(stage_3d.resolve_pick_screen_pos(p), ...)`。
- [tests/ra3_infinity_isle_regression.gd](../../tests/ra3_infinity_isle_regression.gd)：更新原硬编码 `0.34` 的 3D 框选采样，新增 `GI` 四视角脚底贴地、身体命中、脚下 28px 空地不误命中，以及敌方 `GGI` 脚底贴地、身体悬停 `_pick_at` / 攻击 `_pick_enemy_at` 命中与脚下空地未命中回归断言。

## 补充：3D 透视战场单位与建筑轮廓描边恢复

### 根因
- `Battle.attack_target_outlines` 在 3D 透视战场下仍正常刷新 `FRIEND_META`（己方金黄 / 友盟纯白）与 `ATTACK_META`（被我方集火目标鲜红）元数据，但原描边绘制挂在 2D 节点的 `SelectionOutline._draw()` 内；`Ra3World3DStage` 将 `battle.visible` 置为 `false` 后未在 3D 舞台侧渲染描边，导致 2D 公告板与 3D 模型轮廓描边全部丢失。

### 实际修改
- 新增 [shaders/ra3_billboard_outline_3d.gdshader](../../shaders/ra3_billboard_outline_3d.gdshader)：为 2D 公告板单位（车身 + 独立炮塔）与 2D 建筑提供屏幕空间等宽 `1.6px` 轮廓 `next_pass`，深度略退后于本体（车身 `-0.06`、炮塔 `-0.08`），借助硬件深度测试自动消除车身与炮塔交界内描边。
- 新增 [shaders/ra3_model_outline_3d.gdshader](../../shaders/ra3_model_outline_3d.gdshader) 与 [shaders/ra3_stage_outline_overlay.gdshader](../../shaders/ra3_stage_outline_overlay.gdshader)：针对 EA 3D 网格存在双面/反向面导致反面外扩（`cull_front`）糊车身的问题，改用共享主场景 `World3D` + 专属 `OUTLINE_MASK_LAYER (1 << 16)` 透明剪影 `SubViewport` 与全屏 8 邻域外部边缘提取层（严格剔除本体内部像素），100% 跟随 `Skeleton3D` 蒙皮动画且零车身污染。
- [scripts/world/ra3_world_3d_stage.gd](../../scripts/world/ra3_world_3d_stage.gd)：接入 `_actor_outline_color()`（严格复用 `SelectionOutline` 颜色与优先级：红攻击 > 己方金黄 / 友盟白 > 选中绿，迷雾外记忆建筑清除描边，并在 `setup()` 首帧刷新 `attack_target_outlines`），全覆盖 2D 单位/炮塔/建筑、C&C4 3D 单位/建筑、RA3 3D 载具/步兵及原生 3D 地图建筑。
- [tests/ra3_infinity_isle_regression.gd](../../tests/ra3_infinity_isle_regression.gd)：补充 3D 舞台己方 2D 步兵金黄描边、己方 3D 载具金黄描边、未受击敌军无描边、被我方集火敌军鲜红描边 4 项断言。

## 验证范围与结果

- 引擎：Godot 4.7.2（`Godot_v4.7.2-stable_win64_console.exe` / `Godot_v4.7.2-stable_win64.exe`），全部独立 `%TEMP%` 隔离 `APPDATA`/`LOCALAPPDATA`，不触碰玩家存档。
- 无头回归 `tests/ra3_infinity_isle_regression.tscn`：`passed=70 failed=0`。
- 未激活私有隔离桌面（`windows_isolated_desktop.py`，RTX 5060 Ti 真机 GPU）：
  - `tests/ra3_infinity_isle_regression.tscn -- --compat-only`：**`ISLE_COMPAT passed=258 failed=0`，`ERROR_COUNT=0`**；目检自动落盘的 `compat.png`，确认卧倒美国大兵居中落在绿色选中圈内、血条位于头顶上方，2D 步兵/矿车/兵营/重工/电厂与 3D 未来坦克/载具均呈现 1.6px 清晰金黄外轮廓且车身内部零污染。
  - `tests/ra3_infinity_isle_regression.tscn -- --west-only --no-save-frame`：**`RA3_INFINITY_ISLE_REGRESSION passed=48 failed=0`，`ERROR_COUNT=0`**。
- **未验证范围**：尚未在有头真实窗口手工旋转多角度混战试玩全部 SHP/VXL/3D 混合单位、空中单位高速掠过点击手感以及被地形山崖半遮挡时的 3D 描边遮挡观感；未打包。
