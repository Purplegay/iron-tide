# 会话记录：2026-12-01 单机 SLG《铁潮：战区指挥》V5 实时活沙盘 + 现场建造 + 严格纯黑幕（Shroud）

## 需求背景与目标
- 针对单机 SLG 传统回合制“点菜单打卡、节奏割裂、新手规则负担重”的痛点，落地 **路线二：实时可暂停 3D 活沙盘（Real-Time with Pause）**：
  - 彻底打破“结束回合 + AP 打卡”限制，引入连续时间流逝（`暂停 Space` / `1×` / `2×` / `4×`）、每秒实时跳钱与飘字、沿真实公路平滑行军、大地图现场拍建筑与防塔实时读条施工、大地图直接实时炮火交锋（随时一键【⚔ 亲自接管 RTS】切入红警战场）、敌军倒计时反扑波次、攻克重要据点弹出「3 选 1 战地空投强化」及新手 3 步轻引导条。
  - **严格纯黑幕战争迷雾（Shroud）**：未侦察前所有敌军、敌方基地与地形完全隐没于不透光漆黑黑幕之下（3D 连续纯黑幕 Shader 平面 + 小地图纯黑幕 + 严密情报过滤），车队沿公路驶入时实时撕开黑幕，或通过建造雷达 / 呼叫侦察机扫描主动探图。

## 实际改动入口
- `scripts/warzone/realtime_sim.gd`（新增）：独立实时活沙盘模拟引擎，实装 `ensure_fields()`、`step(dt)`、每秒连续资金流入与飘字、`find_path()` 跨多格 BFS 公路寻路、`order_march()` 实时连续行军（过半途自动撕开前方黑幕）、`can_queue_build()` / `queue_build()` 现场拍建筑/防塔/矿场/采矿车/造兵实时施工读条、`rt_skirmishes` 大地图实时交火结算与 3D 炮弹事件、敌军反扑进攻波倒计时与沿路出兵、`BOON_POOL` 10 项「3 选 1 战地空投强化」、军团自动补兵托管、新手 3 步轻引导及 `compute_shroud_revealers()` 实时揭幕源计算。
- `scripts/warzone/rules.gd`：升级 `compute_intel()` 支持 `strict_shroud` 严格纯黑幕规则——普通己方据点默认只提供 0 跳自身视野（雷达/机场 2 跳、间谍卫星 4 跳、行军过半途前探视野），未处于实时视野的敌军彻底隐身于黑幕不泄露情报。
- `scripts/warzone/manager.gd`：接入 `RealtimeSim` 与 `realtime_ticked` 信号；新开局默认启用 `realtime_mode = true` 与 `strict_shroud = true`（完全保持 `SAVE_VERSION = 6` 向后兼容旧档）；新增 `tick_realtime()`（支持 `disable_realtime_autosave` 测试关闭自动存档，默认 15s 节流静默落盘）、`set_time_scale()` / `toggle_pause()` / `set_paused()`、`order_realtime_march()`、`can_queue_realtime_build()` / `queue_realtime_build()`、`pick_realtime_boon()`、`toggle_auto_reinforce()`、`scout_scan_node()` 及 `enter_skirmish_rts()` 一键转入现有 RTS 亲自指挥。
- `scripts/warzone/map_3d_stage.gd`：移除未探索点原有半透明漏光球体，新增覆盖整片 3D 大陆的连续纯黑幕遮罩平面 `_shroud_plane`（`160×96` 动态 `ImageTexture` + `ShaderMaterial`，未侦察 `alpha = 0.992` 纯黑带微弱暗栅格、已探暗雾 `alpha = 0.44`、实时视野 `alpha = 0.0`），提供 `shroud_alpha_at_norm()` / `shroud_is_live_at_norm()`；新增轻量级每帧更新通道 `update_realtime_visuals()` 渲染公路行军车队（黑幕内敌军严格隐身）、施工工地旋转环、实时交火脉冲红环与 3D 炮弹/防塔光束特效，以及 `set_placement_preview()` 现场拍建筑 3D 绿/红靶环。
- `scripts/warzone/map_canvas.gd`：升级右上雷达小地图为严格纯黑幕底图（未侦察点不绘制、动态避让右侧快建侧边栏、同步显示实时车队与交火点）；新增 2D 覆盖层绘制实时行军虚线、节点实时施工进度条、交火双方兵力条与可点击的 `[⚔ 亲自接管 RTS 战场]` 按钮、金币/竣工/战果飘字、以及现场拍建筑绿色合法光环与鼠标跟随落点提示。
- `scripts/warzone/screen.gd`：顶栏重构为实时时间控制条（`⏸ 暂停(Space)` / `1×` / `2×` / `4×` / 实时秒表 / `$资金 (+$XX/秒)` / `⚠敌袭倒计时` / 视野敌军数）；新增顶栏下方极简 3 步新手轻引导横幅 `RealtimeGuideBar`；新增可折叠右侧红警风格「战地现场快建栏」`RealtimeBuildSidebar`（【建筑 / 防塔 / 造兵】三页签，支持「拍地图」瞄准直拍与「⚡就地」一键施工，顶部集成「📡侦察黑幕(1⚡)」与「🔁自动补兵」）；新增中央「3 选 1 战地空投强化」模态浮窗 `RealtimeBoonModal`（自动暂停，领后自动继续）；更新开局引导窗说明。
- `tests/warzone_realtime_shroud_regression.gd/.tscn`（新增）：端到端覆盖严格纯黑幕（开局敌军 0 暴露、3D 黑幕 `alpha = 0.992`、己方基地 `alpha = 0.000`）、暂停冻结、2× 实时跳钱、采矿车与前线防塔现场施工读条与竣工、新手引导推进、侦察机扫描实时撕开 3D 黑幕、沿路行军推开黑幕并爆发大地图实时交火、解放据点弹出 3 选 1 奖励并自动暂停/恢复，以及一键「亲自接管 RTS」无缝切入真实战场。
- `tests/warzone_slg_regression.gd`、`tests/warzone_v4_grand_war_regression.gd`、`tests/warzone_mine_refinery_regression.gd`、`tests/warzone_drag_and_dock_anim_regression.gd`：同步对齐 V5 严格黑幕与实时行军规则。

## 验证方法与结果
- 全部采用 Godot 4.7.2 无头模式与 `.validation\CodexIronTideValidation\*` 独立隔离存档目录，**全部 13 套战区专项回归共 607 / 607 项全通过，0 失败，0 Shader 报错**：
  - `warzone_realtime_shroud_regression.tscn`（新增）：**28 / 28**
  - `warzone_slg_regression.tscn`：**167 / 167**
  - `warzone_mcv_wf_rules_regression.tscn`：**67 / 67**
  - `warzone_v4_grand_war_regression.tscn`：**62 / 62**
  - `warzone_tech_buildings_defense_regression.tscn`：**54 / 54**
  - `warzone_tech_march_recruit_regression.tscn`：**52 / 52**
  - `warzone_mine_refinery_regression.tscn`：**44 / 44**
  - `warzone_defense_map_placement_regression.tscn`：**30 / 30**
  - `warzone_scroll_bookmarks_regression.tscn`：**23 / 23**
  - `warzone_enemy_army_only_regression.tscn`：**21 / 21**
  - `warzone_enemy_marks_regression.tscn`：**20 / 20**
  - `warzone_no_ap_alert_regression.tscn`：**20 / 20**
  - `warzone_drag_and_dock_anim_regression.tscn`：**19 / 19**
- 待验证范围：有头实机窗口下 3D 纯黑幕羽化边缘与暗栅格视觉观感、右侧红警快建侧边栏与小地图在 1280×720 / 1920×1080 分辨率下的布局观感，以及 1× / 2× / 4× 长时间实玩节奏与敌军反扑波次平衡手感。
