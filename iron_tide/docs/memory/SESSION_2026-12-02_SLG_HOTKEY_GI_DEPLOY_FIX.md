# 2026-12-02 交接记录：修复单机 SLG 进入小地图快捷键失效与美国大兵卧倒无反应

## 问题现象

用户在单机 SLG《铁潮：战区指挥》（V9 百格全息科技沙盘）反馈：
1. **进入小地图快捷键失效**（在大世界按 `E` 进入选中战区失效；且进入小地图后，多战区热驻留场景下大量战场快捷键失效）；
2. **美国大兵（`E1`）卧倒没反应**（在 SLG 战区中选中美国大兵按 `E` 卧倒无反应，且若曾在大世界误按 `Space`，进入小地图后整个战场停留在暂停态导致点击/原地部署与鼠标交互一并失效）。

## 根因查证

通过代码追踪与无头实机输入注入复现（[grand_sector_runtime.gd](../../scripts/warzone/grand_sector_runtime.gd)、[grand_world_host.gd](../../scripts/warzone/grand_world_host.gd)、[hud.gd](../../scripts/ui/hud.gd)），定位到同一核心根因及 3 处连锁问题：

1. **热驻留挂起未冻结 `PROCESS_MODE_ALWAYS` 子节点（主根因）**：
   - `GrandWorldHost` 在加载阶段即预热首发战区（霜港 `s_0_4`）进入 `_hot_sectors` 并调用 `hot_suspend()`；游玩探索/切换战区后，热驻留池中会并存多个挂起战区（最多 12 个）。
   - 旧 `hot_suspend()` 仅将 `battle_screen.process_mode = Node.PROCESS_MODE_DISABLED`，但子节点 `BattleHUD`（`scripts/ui/hud.gd:175`）、`BattleCursor`（`scripts/ui/battle_cursor.gd:32`）、`GrandSectorTopBar`、`RedAlertOverlay`、`SavePanel` 等设置了 `Node.PROCESS_MODE_ALWAYS`。在 Godot 4 中，`PROCESS_MODE_ALWAYS` 覆盖父节点的 `DISABLED`，导致所有挂起战区的 `BattleHUD._input()` 与 `BattleCursor._process()` 仍在持续运行。
   - **大世界症状**：预热挂起的 `BattleHUD._input()` 优先级高于 `GrandWorldHost._unhandled_input()`。玩家在大世界按 `E`（进入小地图）直接被后台 `BattleHUD` 的 `KEY_Q/W/E -> _cast_ability -> set_input_as_handled()` 吃掉；按 `Tab`（下支编队）被吃掉并切倍速；按 `Space`（闪电突袭）触发后台 `_toggle_pause()` 直接把整个引擎与后台战区 `battle.paused` 设为 `true`。
   - **小地图战场症状**：当热驻留池存在 ≥2 个战区且玩家切回较早加入场景树的战区时，Godot 逆序 `_input` 派发会先命中排在后面的挂起战区 `BattleHUD._input()`。于是：
     - 选中美国大兵按 `E`（卧倒据守技能槽）：被后台挂起 `BattleHUD` 抢先消费并 `set_input_as_handled()`，前台大兵完全无反应；
     - 按 `Q/W/D/V/Tab/Esc/F2/F3/F4/F5/F8/F9` 全部被后台挂起 `BattleHUD` 吃掉；
     - 按 `Space`（暂停）：后台与前台 `BattleHUD` 各翻转一次暂停互相抵消；
     - 若此前在大世界按过 `Space`，挂起战区 `world.paused` 残留为 `true` 且 `hot_resume()` 未重置，导致进入战区后 `world.world_input_enabled() == false`，左键点击大兵卧倒与常规操作全部锁死。
2. **大世界快捷键受按钮 GUI 焦点拦截**：
   - 玩家在大世界点击侧栏/顶栏按钮后，按钮持有焦点时按 `Tab`/`Space` 会先被 GUI 焦点系统消费；进出战区时也未统一 `gui_release_focus()`。
3. **热驻留全局事件串台与退场空视口报错**：
   - 挂起态 `BattleHUD` 仍响应全局 `Events.*` 信号；`BattleScreen._on_battle_ended` / `_on_wave_started` 与 `Battle._on_unit_died` 未对挂起战区或跨战场归属过滤；销毁离树瞬间 `_layout_unit_menu_toggle()` 调用 `get_viewport().get_visible_rect()` 产生空值报错。

## 实际修改入口

- [scripts/warzone/grand_sector_runtime.gd](../../scripts/warzone/grand_sector_runtime.gd)：
  - `hot_suspend()` 重构为 `_suspend_tree_nodes()` / `_resume_tree_nodes()`：首次挂起时递归记录子树内所有原可见 `CanvasLayer` 与所有非 `INHERIT`/`DISABLED` 节点的原始 `process_mode`，并将它们统一置为 `PROCESS_MODE_DISABLED` 与隐藏；同时重置 `world.paused = false`、取消指针手势并调用 `world.command_cursor.release_pointer()` 归还系统光标。
  - `hot_resume()` 强制复位 `get_tree().paused = false`、`world.paused = false`、同步 `world._window_focused`、释放残留 GUI 焦点、按记录精准恢复子树 `process_mode` 与原本可见的 `CanvasLayer`（不误显已关闭浮窗），并刷新 HUD 暂停按钮文字、倍速、资金、顶栏与选中面板。
- [scripts/ui/hud.gd](../../scripts/ui/hud.gd)：
  - 新增 `_is_inactive()`（`not is_inside_tree() or not visible or not can_process()`），在 `_input`、`_unhandled_input`、`_process`、`_queue_roster_portrait`（叠加归属校验 `unit._battle_world() == battle`）及 `_connect_events()` 全部全局 `Events` 回调入口做纵深屏蔽；正常暂停态 `hud.visible == true && can_process() == true`，完全不受影响。
  - `_layout_unit_menu_toggle()` 补齐 `not is_inside_tree() or get_viewport() == null` 保护，消除退场 `get_visible_rect` 空指针报错。
- [scripts/warzone/grand_world_host.gd](../../scripts/warzone/grand_world_host.gd)：
  - 将大世界快捷键监听改为 `_input(event)` 并排除修饰键与文本输入焦点（`LineEdit`/`TextEdit`），避免按钮默认 GUI 焦点吞掉 `Tab`/`Space`；在 `enter_sector()` 与 `_on_sector_exited()` 中统一调用 `gui_release_focus()`。
- [scripts/screens/battle_screen.gd](../../scripts/screens/battle_screen.gd)：
  - `_on_wave_started()` 与 `_on_battle_ended()` 对已挂起热驻留战区早退。
- [scripts/world/battle.gd](../../scripts/world/battle.gd)：
  - `_on_unit_died()` 入口补齐 `Unit._battle_world() == self` 与 `Building.battle == self` 归属过滤，防止多热驻留战区击杀计数串台。
- [tests/warzone_sector_hotkey_deploy_regression.gd](../../tests/warzone_sector_hotkey_deploy_regression.gd) / [tests/warzone_sector_hotkey_deploy_regression.tscn](../../tests/warzone_sector_hotkey_deploy_regression.tscn)：
  - 新增 23 项无头端到端专项回归测试。

## 验证方法与范围

- **测试引擎与环境**：`Godot_v4.7.2-stable_win64_console.exe` 无头模式、独立 `%TEMP%` 隔离 `APPDATA`、`--campaign-test-no-autosave`。
- **实测结果**：
  - `tests/warzone_sector_hotkey_deploy_regression.tscn`：**23 / 23 PASS，0 FAIL，0 SCRIPT ERROR**（覆盖开局预热挂起子树零活跃节点、大世界按 `Space` 不锁暂停、按钮持焦时按 `E` 进战区、按 `M` 退出、分流进入并退出第二战区 `s_1_4` 后再切回先入树的 `s_0_4`，单选/群选美国大兵 `E1` 按 `E` 卧倒/起身、按 `J` 部署/起身、点击 HUD 技能栏「卧倒据守」按钮，以及 `D` 倒退攻击、`Space` 暂停/恢复、`Tab` 切倍速与退回大世界全员重新冻结）。
  - `tests/warzone_grand_world_regression.tscn`：原有 66+ 核心链路全部通过（本次修复区域 0 报错；该测试末尾另有其他并行改动的新增全局科技断言待其自身收口）。
  - `--headless --import` 全工程导入校验通过。
- **待有头实机试玩确认范围**：有头窗口下连续进出多战区后的自定义鼠标光标还原观感、以及键鼠混操体验待玩家手操确认。
