# 2026-12-03 · v0.38 补齐所有战略支援释放瞄准 UI、3D 贴地投影与防穿透修复

## 一、问题根因
玩家反馈点击支援面板（如左上角 `GDI 支援`）释放支援技能时没有任何释放时的 UI，经排查确认由五处叠加缺陷导致：
1. **3D 舞台模式点击穿透误释放**：`Ra3World3DStage._point_over_hud()` 调用了 `hud.gd` 中并不存在的 `blocks_world_click()`，且 `hud.covers_world_pixel()` 漏掉了 `_cnc4_powers_bar`、`_sw_sidebar` 与 `_protocol_bar`；导致在 3D 地图点击左上角支援按钮时，左键释放事件直接穿透到 3D 地图并瞬间触发释放进入冷却，玩家根本来不及看到瞄准 UI。
2. **3D 舞台完全缺少支援瞄准与活跃场域渲染**：`Ra3World3DStage._draw_screen_overlay()` 未绘制 C&C4 指挥官支援/离子炮瞄准圈、已释放场域（侦察/维修/强建/声波共鸣/打击预警/EMP 地雷/残骸/斯巴达炮塔），也未绘制 RA3 机密协议与 RA2/RA3 超级武器的瞄准范围 UI。
3. **2D 战场重绘遗漏与层级过低**：`battle._process()` 的 `queue_redraw()` 条件漏掉 `cnc4_pending_power` 及活跃场域；旧版 C&C4 瞄准圆画在 `z=0` 的 `battle._draw()` 且非等距圆，未选中单位时鼠标移入战场不重绘且易被实体遮挡；2D 超武 `SpyPlane` / `ParaDrop` 也因 `radius=0` 未绘制落点范围圈。
4. **缺少 HUD 顶部命令横幅与鼠标瞄准光标**：`begin_cnc4_power_target()` / `cancel_cnc4_power_target()` 未同步 `Events.command_mode_changed` 驱动 HUD 顶部 `cmd_hint`；`BattleCursor.resolve()` 未接入 `cnc4_pending_power` 与 `ra3_protocol`，指针始终维持普通箭头。
5. **支援栏瞄准状态反馈不全**：`Cnc4PowersBar` 未给瞄准中的按钮（含离子炮）绘制醒目高亮边框，且二次点击同一按钮不能切换取消。

## 二、核心修改入口
- [support_target_overlay.gd](../../scripts/ui/support_target_overlay.gd)（新增 `class_name SupportTargetOverlay`）：
  - 提供只读 `preview_snapshot(battle, point)`、2D 高层级等距渲染 `draw_2d_overlay()`（挂入 `battle.hp_overlay`）与 3D 贴地投影渲染 `draw_3d_overlay()`（挂入 `Ra3World3DStage._overlay_2d`）。
  - 统一渲染 C&C4 全部 15 项指挥官支援 + 离子炮瞄准预览（主题色贴地范围填充 + 双描边外环 + 呼吸脉冲内环 + 雷达扫描/EMP 5 雷/声波火炮 5 弹着点/火鹰 3 波航线/补给 2 箱子落点预览 + 范围内受影响友军绿圈/敌军红圈高亮 + 中心十字准星 + 正立悬浮信息牌：名称/能量/命中数/取消提示）以及已释放场域倒计时、打击预警收缩环、地雷、残骸接管弧与斯巴达自动炮塔。
  - 同步补齐 3D 舞台下的 RA3 机密协议（`ra3_protocol`）与 RA2/RA3 超级武器（`superweapon`，含超时空 3×3 蓝紫框、闪电风暴矩形落雷区、铁幕/核弹/力场/心灵/基因/侦察机/伞兵）瞄准预览。
- [cnc4_player_powers.gd](../../scripts/rules/cnc4_player_powers.gd)：为全部 15+1 项支援补充 `color` / `target` / `cursor` 语义元数据，新增 `has_active_overlay()` 与 `preview_sub_points()`。
- [battle.gd](../../scripts/world/battle.gd)：移除低层级旧版简陋圆圈，改为在 `hp_overlay`（`_draw_hp_overlay`）调用 `SupportTargetOverlay.draw_2d_overlay()`；新增统一释放入口 `confirm_cnc4_power_target()` 并在进入/确认/取消时发出 `Events.command_mode_changed`；补齐 2D 下 `SpyPlane` / `ParaDrop` 范围圈，与其他 `command_mode` 切入互斥清空 `cnc4_pending_power`。
- [ra3_world_3d_stage.gd](../../scripts/world/ra3_world_3d_stage.gd)：在 `_draw_screen_overlay()` 接入 `SupportTargetOverlay.draw_3d_overlay()`；左键确认改走 `battle.confirm_cnc4_power_target(w2)`；修复 `_point_over_hud(sp)` 优先调用 `hud.covers_world_pixel(sp)` 并校验 `hovered.get_global_rect().has_point(sp)`，根治点击支援栏穿透误释放。
- [hud.gd](../../scripts/ui/hud.gd)：将 `_cnc4_powers_bar`、`_sw_sidebar`、`_protocol_bar` 加入 `covers_world_pixel()`；在 `_on_command_mode()` 中为 `cnc4_pending_power` 显示顶部 `cmd_hint` 横幅提示并在释放/取消后自动隐藏。
- [battle_cursor.gd](../../scripts/ui/battle_cursor.gd)：为 `cnc4_pending_power` 与 `ra3_protocol` 接入专属瞄准光标（`spy_plane`/`para_drop`/`boris_airstrike`/`nuke`/`iron`/`chrono`/`power`，越界返回 `blocked`），并保护边缘滚屏判断。
- [cnc4_powers_bar.gd](../../scripts/ui/cnc4_powers_bar.gd)：
  - 从正版 C&C4 `Apt.big`（`tacticalhudcommandmodebar` / `tacticalhudmaincommandbar` / `standardcommandbutton`）提取 7 张原版 GDI HUD 组件（`panel_frame.png` 冰蓝全息刻度网格大框、`slot_blue.png` 冰蓝切角槽位、`slot_gold.png` 金黄扫描线瞄准框、`toggle_btn.png` 冰蓝扫描线切角按钮、`energy_bolt.png` 蓝色闪电、`energy_bg.png`/`energy_fill.png` 全息能量槽与填充条）至 `assets/cnc4/gdi/ui/powers_hud/`（提取脚本：`../tools/cnc4/extract_gdi_hud_probe.mjs` + `../tools/cnc4/extract_gdi_powers_hud.mjs`，中间探测缓存归档于 `../refs/cnc4-gdi/hud_apt_probe/`）；
  - 全节点标记 `set_meta("ra3_skip", true)` 避免被 `ra3_skin.gd` 强行覆盖为 RA3 灰黑金属框；冷却倒计时改为居中独立叠加标签，不挤偏原版技能图标；再次点击同一按钮切换取消瞄准。
- [support_target_ui_regression.tscn](../../tests/support_target_ui_regression.tscn) / [.gd](../../tests/support_target_ui_regression.gd)（新增）：全量覆盖 15+1 项 C&C4 支援、原版 GDI 面板大框与 7 张贴图加载校验、RA3 机密协议、超武预览、HUD 防穿透、光标解析、二次点击取消与 3D 舞台实机渲染。

## 三、验证方法与实测结果
1. **无头资源导入**：`Godot_v4.7.2-stable_win64_console.exe --headless --path . --import`（隔离 `APPDATA`）→ `IMPORT_EXIT=0`，7 张新增原版 GDI HUD PNG 零报错导入。
2. **无头存量协议回归**：`res://tests/ra3_soviet_protocols.tscn` → **121/121 PASS, failed=0, EXIT=0**。
3. **私有隔离桌面真机 GPU 验证与单帧目检**（`../tools/windows_isolated_desktop.py`，`1600×900`，RTX 5060 Ti，`godot.log` 0 ERROR / 0 WARNING）：
   - `res://tests/support_target_ui_regression.tscn` → **166/166 PASS, 0 FAIL, EXIT=0**；
   - 目检 `support_target_3d_keyframe.png` 确认：左上角 `Cnc4PowersBar` 已切换为正版 C&C4 GDI 冰蓝全息刻度网格大框 + 蓝色闪电 + 扫描线能量条 + 冰蓝切角槽位 + 居中冷却数字 + 声波火炮金黄扫描线高亮框；顶部命令横幅、已释放「侦察无人机 25s」贴地双环/雷达扫描线，以及正在瞄准的「声波火炮轰炸」3D 贴地橙红范围圈 + 5 发落点圆 + 2 敌军红圈高亮 + 中心准星与悬浮信息牌均清晰准确渲染。

## 四、已知限制与待验证范围
- 本轮已实机 GPU 目检 3D 舞台下的 C&C4 支援瞄准与活跃侦察区；2D 等距模式与各阵营超武（超时空、闪电风暴、铁幕、核弹等）多角度手操体验待有头实机试玩确认。
