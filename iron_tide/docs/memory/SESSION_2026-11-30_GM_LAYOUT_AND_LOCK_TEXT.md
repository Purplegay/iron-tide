# 工程记录：移除玩家侧 GM 解锁提示与 GM 控制台布局重构（2026-11-30）

## 实际改动入口
1. **去掉玩家侧 GM 解锁暴露文案**：
   - `scripts/screens/hud_main_menu.gd`：主菜单「战区指挥」锁态副标题改为「已锁定 · 暂未开放」，解锁态副标题去掉「（GM 已开启）」，悬停锁定说明改为「『战区指挥』暂未开放，敬请期待。」。
   - `scripts/warzone/screen.gd`：`_build_locked_panel()` 移除「如需临时体验或调试，请前往后台 GM…」说明与 `GoAdminGMButton`，仅留简洁提示与「返回主菜单」。
   - `scripts/warzone/map_canvas.gd`：封锁遮罩副标题改为「暂未开放 · 敬请期待」。
2. **GM 命令中枢与战场钩子补齐**：
   - `scripts/autoload/gm.gd`：新增 `reveal_map` 标志；局内命令补齐未开局校验（不再静默假成功），新增 `cmd_ready_superweapons()`、`cmd_heal_allies()`、`cmd_unlock_all_battle_tech()`；局外新增 `cmd_grant_academy_item()`（技能券/皮肤券/技能碎片）、`cmd_grant_talent_points()`、`cmd_unlock_all_technologies()`、`cmd_max_expedition_research()`、`cmd_unlock_all_cg()`、`cmd_unlock_all_cosmetics()`、`cmd_expedition_add_supplies()`、`cmd_warzone_add_resources()`、`cmd_warzone_reset()`。
   - `scripts/world/fog_of_war.gd`：`rebuild()` 接入 `elif GM.reveal_map` 仅填充 `visible_cells` 而不改写 `explored_cells`，确保关闭透视后原未探索战争迷雾无损恢复。
   - `scripts/world/battle.gd`：监听 `Events.gm_flags_changed` 触发 `fog.rebuild()`，注册/注销 `unlock_all_battle_tech`、`ready_superweapons`、`heal_allies` 钩子并在 `_exit_tree()` 清理本实例注册的全部 GM 钩子。
   - `scripts/admin/gm_unit_tools.gd`：新增 `"delete"` 动作，支持直接删除当前框选中的任意单位。
3. **GM 控制台与后台布局重构**：
   - `scripts/admin/gm_console.gd`：重构为 3 个清晰功能分页（「局内战斗」「单位测试」「局外与模式」）+ 圆角卡片 + 多列网格；`embed_mode` 宽屏自动双栏排布，战场浮窗单栏紧凑排布；按场景智能切换默认页（普通战场→0，单位测试场→1，后台→2）；移除「跳过倒计时」「热重载 data/」及失效 `×4 / ×8` 倍速按钮，改为真实 `×0.5 / ×1 / ×1.5 / ×2 / ×3` 并实时高亮；为「重置局外存档」「清空抽取技能」「清空战区存档」增加 4 秒二次点击确认。保留所有既有测试依赖节点名（`ToggleWarzoneSLG`、`EnterWarzoneSLG`、`OpenProgressionEditor`、`UnlockStructureQueue`、`GrantDiamonds`、`UnlockAllHeroes`、`CompleteHeroContracts`、`UnlockYurikoStory`）。
   - `scripts/admin/gm_unit_panel.gd`：重构为双卡片 + 2 列按钮网格（支持 `wide_mode` 左右并排），补齐 `DeleteSelected` 按钮并保留全部既有控件名与方法。
   - `scripts/admin/admin.gd`：将「GM 控制台」设为默认首标签页，更新顶栏副标题，清理「系统状态」中 `cards.json 抽卡占位` 文案并补全货币/票券/科技/英雄/远征研究/CG/外观与远征/战区实时总览。
4. **测试更新与新增**：
   - 新增 `tests/gm_console_layout_regression.gd` + `.tscn`（38 项断言）。
   - 同步更新 `tests/gm_targets_regression.gd` 与 `tests/gm_ra3_damage_regression.gd` 对嵌套按钮采用 `find_child(..., true, false)` 及 `console._unit_panel.stationary`。

## 验证范围与结果
- Godot 4.7.2 无头隔离存档实测通过：
  - `tests/gm_console_layout_regression.tscn`：38/38 通过，0 失败，stderr 空。
  - `tests/warzone_slg_regression.tscn`：73/73 通过，0 失败，stderr 空。
  - `tests/gm_hero_contracts_regression.tscn`：53/53 通过，0 失败，stderr 空。
  - `tests/progression_editor_regression.tscn`：0 失败（含 GM 打开调参器不重复校验）。
  - `tests/yuriko_bonds_regression.tscn`：零报错退出。
  - `launch_game.ps1 -PrepareOnly`：6/6 资源导入与 4/4 启动核对全通过。
- 未覆盖范围：
  - `tests/gm_targets_regression.tscn` 与 `tests/structure_technology_regression.tscn` 要求通过带 `use_custom_user_dir` 写进 `project.godot` 的外部隔离封装器运行，本次不改动 `project.godot` 故跳过直接执行；其引用的所有按钮名与动作接口已在 `gm_console_layout_regression` 与静态核对中覆盖。
  - 有头实机窗口下的宽屏双栏与战场浮窗视觉观感待实玩确认。
