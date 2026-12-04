# v1.00.20.02 · 修复 RA3 与 C&C4 鼠标左右键同按阵型预览无响应与缩放/反馈缺失

2026-12-04。排查并修复玩家反馈「RA3 和 C&C4 左右键一起没感觉」的跨地图与跨作问题，补齐 RA3 三维战场双键阵型手势接管、真实 3D 全息虚影预览、2D C&C4/RA3 模型缩放校准与三代战场光标联动。

## 根因查实

1. **RA3 3D 地图（`Ra3World3DStage`，50+ 张 `ra3_*` 遭遇战地图）完全未接入双键阵型手势**：
   - `scripts/world/battle.gd:2850` 在 `stage_3d.ready_ok` 为真时直接拦截返回全部鼠标事件，绕过了 `formation_gesture.handle(self, event)`。
   - `scripts/world/ra3_world_3d_stage.gd` 原 `_input()` / `_unhandled_input()` 仅处理单左键框选、单右键拖屏/下令与中键旋转镜头，完全无左右键同按接管逻辑，也无任何 3D 阵型预览渲染或地面槽位/朝向提示；在 3D 地图上选中 RA3 或 C&C4 单位同时按下左右键时，后按下的键只会被当成拖屏或互相覆写 `_box_start_screen`，既无预览也不下达阵型指令。
2. **2D 地图（RA2 等距）下 C&C4 / RA3 单位双键阵型预览存在缩放、骨骼与触发缺陷**：
   - `scripts/world/formation_mesh_view.gd` 构建 3D 预览 `SubViewport` 时未复制 `model.hull.scale`（导致全部带 `cnc4_scale: 0.56–0.88` 的 C&C4 GDI 单位及部分 RA3 单位绿影尺寸失真甚至裁切出视口），也未复制 `camera.near` / `far`，且炮塔归中仅匹配骨骼名含 `"TURRET"`，漏了 `model.turret_bones` 中的 C&C4/RA3 炮塔骨（如 `GAB_BODY`、`T3_CANNONBULK`、`GAP_BIRDYBACK`）。
   - `scripts/world/formation_gesture.gd` 缺少对 `cnc4_pending_power`（C&C4 指挥官支援瞄准态）的拦截与空投下落中单位 `is_cnc4_orbital_dropping()` 的过滤；原触发位移容错仅 `7px`（`_click_slop`），玩家自然并按左右键微移即易漏触发；且在右半屏拖拽旋转若鼠标滑过右侧边栏松手会静默丢弃整次阵型指令。
3. **三代光标与地面朝向视觉反馈缺失**：
   - `scripts/ui/battle_cursor.gd` 在 `formation_gesture.held != 0` 时未锁定移动光标（RA3/C&C4 均已有原版 `MoveTo` 光标），且未抑制悬停单位名牌；2D/3D 地面也均缺少槽位圈与实时朝向箭头提示。

## 实际改动入口

- [scripts/world/formation_gesture.gd](../../scripts/world/formation_gesture.gd)：
  - `available()` 过滤正在轨道空投下落的 C&C4 单位（`is_cnc4_orbital_dropping()`）。
  - 抽离 `_begin_chord()` 与 `_handle_active()`，保留 2D `handle()` 并新增 3D 舞台专用 `handle_3d(world, stage, event)`；补齐 `cnc4_pending_power` 拦截；将双键切入位移容错统一放宽至 `maxf(_click_slop, Battle.SELECTION_CLICK_SLOP)`（14px）；拖拽旋转期间即使松手位置滑过侧边栏仍正常提交阵型移动（`Esc` 取消不变）。
  - 遵循双地图渲染分流：`update()` 在 `Ra3World3DStage.is_active_for(world)` 时跳过 2D `preview_root` / `SubViewport` 构建，交由 3D 舞台独立渲染；新增 `paint_2d_ground()` 在 RA2 2D 地图 `move_order_overlay` 上绘制地面槽位圈与前方朝向箭头。
- [scripts/world/formation_mesh_view.gd](../../scripts/world/formation_mesh_view.gd)：复制 `model.hull.scale`、`camera.near` / `far`，安全夹紧 `SubViewport` 尺寸，炮塔归中同时核对 `model.turret_bones`。
- [scripts/world/ra3_formation_preview.gd](../../scripts/world/ra3_formation_preview.gd)（新增）：RA3 三维舞台专属阵型全息预览：
  - 在 `stage._root_3d` 为 RA3/C&C4/英雄 3D 单位克隆静态网格与归中骨骼，套用 EA 风格 `(1 - N·V)^2.5` 鲜绿边缘全息着色器并贴合地形高度与坡度、保留 `hull.scale`；为 RA2 2D 精灵单位渲染匹配 `heading` 与当前 3D 视角的绿色全息 billboard。
  - 在 `stage._overlay_2d` 投影绘制地形贴合槽位绿圈、单位到目标槽位的浅绿引导虚线、锚点前方朝向箭头与「`阵型 · N列` / `朝向预览`」紧凑浮标；结束或取消时 100% 释放全部节点。
- [scripts/world/ra3_world_3d_stage.gd](../../scripts/world/ra3_world_3d_stage.gd)：在 `_input()` 接入 `formation_gesture.handle_3d()`、右键平移增加 6px 起始死区（`_pan_moved`，消除先右后左并按时的镜头微抖）、阵型拖拽期间锁定边缘/键盘滚屏、在 `_process()` / `_draw_screen_overlay()` / `_exit_tree()` / 暂停与模态分支同步 `formation_preview`。
- [scripts/world/battle.gd](../../scripts/world/battle.gd)：在 `move_order_overlay.draw` 接入 `formation_gesture.paint_2d_ground(move_order_overlay)`。
- [scripts/ui/battle_cursor.gd](../../scripts/ui/battle_cursor.gd)：双键阵型按住期间锁定 `"move"` 光标（RA2 `move` / RA3 `MoveTo` / C&C4 `MoveTo`）并隐藏悬停名牌；同步支持 3D 舞台右键拖屏显示 `"pan"` 滚动光标。
- [tests/formation_3d_cnc4_regression.gd](../../tests/formation_3d_cnc4_regression.gd) / `.tscn`（新增）：覆盖 2D/3D 双地图左先右后与右先左后、10px 自然微移切入、`cnc4_pending_power` 拦截、`cnc4_scale` 与 `turret_bones` 归中、3D 全息模型与 RA2 billboard 生命周期、侧边栏上方松手提交、Esc 取消与三代光标联动。

## 验证范围与未覆盖范围

- Godot 4.7.2 隔离无头回归全通过（零新增脚本报错）：
  - `formation_3d_cnc4_regression`：**46 / 46**（`EXIT=0`，0 stderr）
  - `map_render_split_regression`：**206 / 206**（`EXIT=0`，0 stderr）
  - `cnc4_cursor_regression`：**1,232 / 1,232**（`EXIT=0`，0 stderr）
  - `cursor_regression`：**122 / 122**（`EXIT=0`，0 stderr）
  - `formation_gesture_regression`：**64 / 66**（仅 2 项既有无头不构建 3D 模型导致的 `correct preview model sources` 基线失败，与改动前一致，0 stderr）
- 尚未验证：有头 GPU 实机在 RA3 3D 地图与 RA2 2D 地图下拖拽 RA3 苏联 / C&C4 GDI 大编队全息绿影、坡面贴合与朝向箭头的肉眼观感及手感验收；未打包。
