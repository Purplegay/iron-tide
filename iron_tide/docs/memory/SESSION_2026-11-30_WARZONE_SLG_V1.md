# 会话记录：2026-11-30 单机 SLG《铁潮：战区指挥》首版落地与闭环验证

## 结论摘要

- 已将《铁潮：战区指挥》从纯设计推进为首版可玩单机 SLG，主菜单入口为 **「战区指挥」**，虚构世界大地图为 **《卡斯蒂尔走廊》**（12 个手工战略节点、南北双路线）。
- 已在隔离存档目录跑通无头回归测试 `tests/warzone_slg_regression.tscn`（**56 / 56 通过，0 失败，0 报错**）及 `launch_game.ps1 -PrepareOnly`（6/6 导入与 4/4 启动核对全绿）。
- 有头窗口下的视觉排版、大地图点击手感、RTS 实机微操节奏与 12 回合长局平衡仍待玩家实机试玩后反馈确认。

## 实际改动入口

### 新增文件
- `scripts/warzone/world_map.gd`：虚构世界《卡斯蒂尔走廊》12 节点拓扑、铁路/公路边网、大陆/河道/山脉矢量地貌、盟军/苏军可招募目录与初始军团/敌军编制。
- `scripts/warzone/rules.gd`：BFS 铁路/公路/断供补给计算、确认/估计分级情报、受袭预警、自动结算事前预估与真实单位战损执行、可读敌方 AI（切补给、守枢纽、调预备队，含破袭爆破 2 回合冷却 `sabotage_cooldown_until`）。
- `scripts/warzone/manager.gd`：独立 Autoload `Warzone`，维护回合状态机（`briefing` / `orders` / `engagements` / `battle` / `victory` / `defeat`）、独立校验存档 `user://warzone_slg.itwz`、命令结算、RTS 配置注入与战后真实战损回写。
- `scripts/warzone/battle_runtime.gd`：RTS 战场运行时组件，负责按大地图真实单位与残血/老兵等级部署双方部队、绘制攻坚/守桥/撤离目标区与小地图标记、提供主动战术撤退并在战后回写幸存状态。
- `scripts/warzone/map_canvas.gd`：虚构世界大地图可交互画布（手绘地貌、双轨铁路与补给高亮、断桥警示、我方军团残血条、确认/估计敌军标牌、我方计划箭头与敌军突袭红箭头）。
- `scripts/warzone/screen.gd` 与 `scenes/warzone.tscn`：战区大地图主界面（开局阵营选择、战报页、节点情报、2 支军团部署/招募/修桥/撤离、交战预估与 RTS/自动结算入口、终局结算）。
- `tests/warzone_slg_regression.gd` 与 `tests/warzone_slg_regression.tscn`：隔离存档无头全闭环回归测试。

### 修改文件
- `project.godot`：注册 `[autoload]` 项 `Warzone="*res://scripts/warzone/manager.gd"`。
- `scripts/screens/hud_main_menu.gd`：主菜单模式行新增「战区指挥」入口按钮。
- `scripts/world/battle.gd`：接入 `WarzoneRules` 轻量钩子——跳过覆盖 `combat_context.warzone`、断供/撤离时在 `country_block_reason` 阻断前线单位生产、`_check_end` 交由 `WarzoneBattleRuntime` 判定、`end_battle` 调用 `Warzone.settle_rts_battle` 回写战损且不污染局外养成结算。
- `scripts/screens/battle_screen.gd`：挂载 `warzone_runtime`、绑定小地图目标并在 `_show_result` 渲染战区战损结算与「返回战区大地图」按钮。
- `scripts/ui/hud.gd`：战区模式点击退出/返回大厅时按战术撤退结算并回到 `res://scenes/warzone.tscn`。
- `AGENTS.md`、`docs/memory/SOLO_SLG_WARZONE_DESIGN.md`、仓库根目录 `docs/CHANGELOG.md`（v0.34）与 `README.md`。

## 查实的机制与修复记录

1. **单位 ID 核实**：测试阶段捕获到盟军光棱坦克在 `GameData.unit_index` 中的真实 ID 为 `SREF`（非 `PRIS`），已更正并在回归测试中加入全招募目录 ID 存在性断言。
2. **修桥与破袭防死循环**：首轮测试暴露出“玩家抢修铁河大桥当回合的敌军阶段，退回鹰巢机场的敌方破袭群立即再次炸毁空桥”的问题。已补充两项机制：
   - 破袭突击群战败撤退后进入 2 回合整顿冷却（`sabotage_cooldown_until = turn + 2`），符合后勤逻辑并给予玩家反制/巩固窗口；
   - 军团抢修相邻断桥成功后，若桥头无其他己方军团，修桥军团自动进驻并建立阵地守护大桥。
3. **RTS 与肉鸽远征完全隔离**：战区战斗通过 `BattleRequest.combat_context.warzone` 标识，与 `combat_context.expedition` 互斥；战场临时生产的单位不打 `warzone_member` 标签，战后默认不带出大地图。

## 验证方法与证据

- **无头闭环回归**（隔离 `APPDATA` 含 `CodexIronTideValidation`，带 `--campaign-test-no-autosave`）：
  - 命令：`$godot --headless --path . res://tests/warzone_slg_regression.tscn -- --campaign-test-no-autosave`
  - 结果：**56 / 56 通过，0 失败，STDERR 为空**。
  - 覆盖路径：
    1. 主菜单「战区指挥」入口与大地图画布实例化；
    2. 12 节点地图与独立存档 `user://warzone_slg.itwz` 校验读写；
    3. **闭环 A（解围修桥）**：第一装甲集群实入 RTS 战场夺下红松铁路枢纽（验证 40% 残血、2 级老兵、1 名阵亡、临时造兵不带出）→ 敌方破袭群突袭炸毁铁河大桥 → 红松枢纽断供（不扣血，锁死整补/招募）→ 第二机动师强渡夺桥并抢修大桥 → 恢复铁路直通补给并解锁整补；
    4. **闭环 B（战术撤离）**：苏军编制夺枢纽断供 → 选择战术撤离实入 RTS 撤离战（确认战场资金为 0 且前线生产锁死）→ 带回进入撤离区的幸存编队、殿后计损、不判战役失败并正常进入第 3 回合。
- **启动与导入检查**：
  - 命令：`powershell -ExecutionPolicy Bypass -File .\launch_game.ps1 -PrepareOnly`
  - 结果：6/6 阶段完成、4/4 核对通过，无脚本或资源导入错误。

## 待实机验收与续作关注点

- 玩家实机试玩后重点收集以下反馈：
  1. 1600×900 及高分屏下大地图画布与右侧指挥面板的字体、边距和滚动观感；
  2. 12 回合内南北双线推进的资金/补给松紧度与敌军 AI 压迫感；
  3. RTS 战场中攻坚、守桥 120 秒倒计时与撤离区半径（当前 240）的实际微操体验。
