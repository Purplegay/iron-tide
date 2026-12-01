# 会话记录：2026-12-01 单机 SLG《铁潮：战区指挥》V6 · 24 战区无缝缩放实时大世界重构

## 需求背景与目标
- 用户实机反馈旧版依然带有「节点连线圆点棋盘 + AP 行动点」手感，明确要求彻底替换旧棋盘，升级为真正的 **无缝缩放超大实时大世界**：
  1. **超大拼接世界**：24 块（`6×4`）原版《红警2：尤里的复仇》1v1 及 2v2 / 3方 / 4方多人实景地图无缝拼接成一块宏大大陆，彻底清除 AP、回合制与连线圆点胶囊；
  2. **敌人未侦察纯黑幕（Shroud）**：开局仅首发总指挥部战区可见，其余 23 块战区完全隐没于纯黑幕之下，编队跨界行军或卫星侦察扫描时实时撕开黑幕；
  3. **后台预加载 + 滚轮放大左右迷雾拉开无损切入**：悬停/滚轮放大时后台静默预加载目标战区与主战场，放大跨过阈值（或双击战区）触发左右双扇战争迷雾向两侧丝滑拉开，无缝露出底下活生生的真实红警 1v1 / 多人战场进行现场建造与指挥；
  4. **无损保存 + 固定压缩时间结算**：在战区内建家/打仗时宏观大世界时间自动冻结；滚轮拉远到顶再下滚（或按 `M` / 点返回 / 打赢清敌）后，100% 无损保存该战区全部己方/敌方建筑（精确位置、ID、血量）与部队/矿车，二次重进 1:1 精确还原；同时按固定压缩时间（基准 `12s`，按建造与战损微调至 `10~18s`）结算大世界其他战区产矿与行军进度，解放新战区自动弹出「3 选 1 战地空投强化」。

## 实际改动入口
- `scripts/warzone/grand_world_map.gd`（新增）：定义 `6×4 = 24` 块原版红警零售地图（含 10+ 块 2v2 / 3方 / 4方多人混战图），按北境雪原、中路绿野河谷、南域沙漠海湾、东岸重镇与终极总司令部自然排布，提供 4 邻接拓扑、高清地貌预览图路径与 `SkirmishHouses` 合法多人势力构建。
- `scripts/warzone/grand_world_state.gd`（新增）：独立持久化状态与模拟引擎（`user://warzone_grand_world.itgw`，零 AP、零回合）；实装严格纯黑幕可见性计算、实时资金跳动（随玩家在各战区亲手建造的精炼厂与采矿车挂钩）、跨战区 BFS 实时平滑行军（跨界自动撕黑幕）、卫星侦察扫描、无损战区快照采集与固定压缩时间结算（`apply_sector_exit_snapshot()`），以及战区解放「3 选 1 战地空投强化」。
- `scripts/warzone/grand_sector_runtime.gd`（新增）：挂于嵌套 `battle.tscn` 内的无损战区运行时桥接；为 1v1/多人战区配置 `BattleRequest`（强制 `fog_of_war = true` 原版黑幕），首次进入同步列阵大世界调入部队，再次进入 1:1 精确原位还原上次建造的全部建筑与部队，已解放和平后方战区自动清敌停 AI 供安全发育；顶部挂接 `GrandSectorTopBar`（`🗺 拉远返回大世界 (M)`），支持滚轮拉远至最远视距后再下滚 2 格无缝退回。
- `scripts/warzone/fog_curtain_transition.gd`（新增）：独立 `CanvasLayer`（`layer = 75`）+ FBM 流动云雾着色器，实现左右两片战争迷雾合拢掩护无损切换并向两侧优雅拉开的电影级转场。
- `scripts/warzone/grand_world_canvas.gd`（新增）：无缝拼接渲染 24 张原版高清 `yr_<id>_preview.png` 地貌底图 + 未侦察纯黑幕与柔和羽化边缘 + 极简编队图标（零 AP 点）+ 鼠标指针中心平滑缩放、滚轮预加载触发与环形俯冲进场提示。
- `scripts/warzone/grand_world_host.gd`（新增）& `scenes/warzone.tscn`：主菜单「战区指挥」直接进入全新无缝大世界总控场景；异步预加载 `battle.tscn` 与目标战区地图/地形贴图，同场景无损切换宏观层与真实 1v1/多人战区层，顶部极简实时变速 HUD（零裁切）与底部居中选中操作条。
- `scripts/screens/battle_screen.gd` & `scripts/world/battle.gd`：新增极简 `grand_sector_runtime` 挂载分支与 `grand_sector_mode` 守卫（防止已解放和平后方战区触发普通遭遇战自动结束强退，零影响普通遭遇战/战役/远征）。
- `tests/warzone_grand_world_regression.gd/.tscn`（新增）：端到端覆盖 24 块地图与多人势力校验、严格纯黑幕、零 AP 行军撕黑幕、卫星扫描、预加载、左右迷雾拉开无损切入 1v1 战场、现场建造发电厂与光棱塔、固定压缩时间结算、二次进入 1:1 原位无损还原、4 人多人图切入与解放弹出 3 选 1 奖励。

## 验证方法与结果
- Godot 4.7.2 无头模式 + 独立隔离存档实测：
  - [warzone_grand_world_regression.tscn](../../tests/warzone_grand_world_regression.tscn)：**27 / 27 全通过，0 失败，0 Shader 报错，退出码 0**（实测退出战区按固定压缩时间推进 `13.2s`，二次重进 1:1 还原现场建造的光棱塔，4 人多人图 `yr_hills` 4 家势力完整加载并成功解放弹出 3 选 1 奖励）。
  - [main_menu_ui_regression.tscn](../../tests/main_menu_ui_regression.tscn)：验证主菜单入口回归结果见下方汇总。
- 待验证范围：有头实机窗口下 24 块拼接地貌视觉观感、滚轮放大→左右 FBM 云雾拉开进入 1v1 真实战场的动画节奏、滚轮拉远退回手感及长局 24 战区经济/难度曲线。

## 追加修复：根治战区缩放退回卡死 + 缩略图战略连线
- **根治缩回大地图卡住**（[fog_curtain_transition.gd](../../scripts/warzone/fog_curtain_transition.gd)、[grand_sector_runtime.gd](../../scripts/warzone/grand_sector_runtime.gd)、[grand_world_host.gd](../../scripts/warzone/grand_world_host.gd)）：
  - 将左右迷雾转场改为真墙钟 `Time.get_ticks_usec()` 驱动 + `PROCESS_MODE_ALWAYS`，彻底免疫暂停与 `Engine.time_scale` 导致的 Tween 死锁；
  - 将宏观大世界层迁入独立 `CanvasLayer`（`GrandMacroLayer`，`layer = 1`），与战区 `BattleScreen` 的 2D `Camera2D` 100% 物理隔离；退出时强制解除暂停、调用 `BattleClock.leave_battle()` 并立即 `remove_child` + `queue_free`；
  - `GrandSectorRuntime` 设 `PROCESS_MODE_ALWAYS`，将顶部退回条居中置顶（`PRESET_CENTER_TOP` 防遮挡），拉远至最远视距（`<=0.48`）后再往下滚 **1 格**（或按 `M` / 点按钮）立刻秒退回大世界。
- **缩略图战略连线**（[grand_world_canvas.gd](../../scripts/warzone/grand_world_canvas.gd)）：为 24 张高清实景缩略图留出卡片呼吸间距（`CARD_PAD_X=22 / CARD_PAD_Y=18`），在相邻缩略图之间绘制发光战略连线与流动补给/进攻光粒（己方青蓝补给线、前线橙红进攻线、黑幕边界淡青探索虚线，纯黑幕内部严格隐藏）。
- **验证**：[warzone_grand_world_regression.tscn](../../tests/warzone_grand_world_regression.tscn) 新增“暂停态下滚轮拉远再下滚 1 格无缝退回大世界”断言，实测 **27 / 27 全通过，0 失败，0 报错**。
