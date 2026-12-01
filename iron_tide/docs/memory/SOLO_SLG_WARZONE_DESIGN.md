# 单机 SLG 设计：《铁潮：战区指挥》（V9 · 108 战区斜视角全息科技沙盘 + 进场加载界面零二次加载 + 回归方案 A 科技感走格子）

状态：2026-12-02 已完成 **V9 百格全息科技沙盘全面升级 + 深度 Bug 复查清零 + 炫酷超武/快攻/连携玩法升级**（大世界从 24 格扩容至 **`12×9 = 108` 块可走格子战区**，覆盖极北霜原/高科月面/翠林河谷/东岸重镇/南域荒漠 5 大剧场地带、108 个不重复中文地名、共用 33 套原版红警 1v1 与多人图含 46 块多人战区且 100% 通过 `SkirmishHouses.valid()`；新增进入 SLG 专属全息科技加载界面 **`GrandLoadingOverlay`** 分 4 阶段一次性预热 `battle.tscn`、全部 33 套预览图、19 项共享特效、全量 `NativeMaps.data()` 与前线地形贴图，并直接将首发「霜港总指挥部 (`s_0_4`)」/已探索核心战区预实例化入热驻留池，同时将热驻留上限由 `3 → 12` 并新增空闲帧后台静默预热新探索小地块，彻底消除进入小地块的二次加载——无头实测**首次进入霜港直接命中热驻留仅 `81.9 ms`**、二次重进仅 **`17.4 ms`**；保留 2.5D 斜视角全息台底座与全息雷达背景 Shader，回归方案 A 科技感多格走格子与右上角 108 格全图战略雷达小地图柔和渐隐融入，同步接入 `warzone_sector_transition.gdshader` 进出小地图双段全息径向光学渐变；全面根治派遣本地残留、原子分流碎片、来回放大缩小滚轮穿透、1v1/多人热驻留势力表串台、HUD 退出跳大厅、冷读重载漏刷待注入增援及战区沦陷/选队悬空问题；新增右侧 **2×2 战略超武矩阵**（`2⚡` 超时空跨全图跃迁 + `3⚡` 盟军闪电风暴 / 苏军战术核弹直削 35% 并粉碎敌袭集结预警，配电影级旋涡雷弧/锯齿落雷/蘑菇云热浪特效）、大世界 **「⚔ 闪电突袭快攻」**（实时胜率预演 + 8 发双向曳光炮弹火球与解放全息脉冲波）与四邻已解放战区 **「🔗 补给链连携」**（每邻 +10% 最高 +40% 产矿加成）；完整保留大小地图部队分流、正版红警 Cameo 小图标、空降 MCV、黑幕敌袭预警、2 选 1 无线电事件、6 级军衔、副官引导、40 节点科技树与军工改造局）；主菜单「战区指挥」直达（[scenes/warzone.tscn](../../scenes/warzone.tscn)），无头回归 [warzone_grand_world_regression.tscn](../../tests/warzone_grand_world_regression.tscn) **66 / 66**、[warzone_v7_macro_regression.tscn](../../tests/warzone_v7_macro_regression.tscn) **34 / 34**、[main_menu_ui_regression.tscn](../../tests/main_menu_ui_regression.tscn) **70 / 70** 全通过（合计 **170 / 170**，0 失败、0 报错）。详述交接见 [SESSION_2026-12-02_WARZONE_V9_108_SECTORS_LOADING_TECH_GRID.md](SESSION_2026-12-02_WARZONE_V9_108_SECTORS_LOADING_TECH_GRID.md)（上一版 V8.5 记录见 [SESSION_2026-12-01_WARZONE_V8_HOLO_SANDBOX_SPLIT_HOT_RESIDENT.md](SESSION_2026-12-01_WARZONE_V8_HOLO_SANDBOX_SPLIT_HOT_RESIDENT.md)）。

## 核心体验（V2 方案 A）

1. **零阻断实时行动点（AP）操作**：取消强制锁屏战报页与盲猜式计划提交阶段；每支军团与每辆 MCV 每回合拥有 2 点 AP，左键拖拽或右键相邻节点立刻移动或触发战前交战浮窗，点击「结束回合」处理维修厂自动回血、敌方 AI 行动与单货币净收支结算。
2. **机动基地车（MCV）与 4 槽前线基地**：
   - 开局霜港总指挥部（`west_hq`）默认配备精炼厂与战车厂，白桦物资站停驻 1 辆机动 MCV（建有战车厂后可花 `$1200` 增产至上限 2 辆）。
   - MCV 在己方安全节点花费 1 AP 展开后成为**独立多源补给核心**（破解后方断桥断供，运力 `+4`），开放 4 槽建造：**精炼厂**（`$360`，`+$160/回合`）、**战车厂**（`$420`，本点及相邻点解锁重装并享 9 折）、**维修厂**（`$300`，回合末免费回血 `35%`）、**防御阵地**（`$340`，大地图守军 `+25%`，RTS 部署 2 座真实防御塔）。
   - 支持 1 AP 打包并拆解回收 `70%` 设施资金。
3. **单货币军费与 RTS 双向打通**：
   - 取消重叠扣费的“补给点货币”，保留单一「战区军费」+ 编制运力上限（`capacity_used / capacity_max`）+ 单位每回合轻度维护费。
   - 进入 RTS 前可通过战前滑块从国库真实拨款（`$0 ~ min(funds, 3000)`）；RTS 中大地图 4 槽建筑真实投影落地（随行机动 MCV 以可展开 `AMCV`/`SMCV` 入场），战后新造作战单位按空编制槽带出（最多填满 10 编队）、超编按 `60%` 折现、战场结余资金按 `80%` 回流大地图（采矿增量回流封顶 `$1500`），且战场中被毁的基地设施同步回写大地图。

## 2026-11-30 V2 方案 A 重构明细

- **地图与配置**：`scripts/warzone/world_map.gd`（新增 `FACILITIES` 4 槽定义、MCV 初始编队与造价、单货币兵种目录与单位维护费、盟苏建筑/MCV 真实 ID 映射）。
- **规则与多源补给**：`scripts/warzone/rules.gd`（多源 BFS 补给网：`west_hq` + 所有已展开 MCV 基地；运力上限与单货币净收支计算；设施覆盖光环查询；RTS 战场模式预演）。
- **状态机与存档**：`scripts/warzone/manager.gd`（`SAVE_VERSION = 2`，`active` / `engagements` / `battle` / `victory` / `defeat` 实时 AP 状态机，MCV 移动/展开/打包/建厂/增产，战前拨款扣款与战后空槽带兵/60% 超编折现/80% 余款回流/设施损毁回写）。
- **RTS 战场投影**：`scripts/warzone/battle_runtime.gd`（真实投影我方基地设施/防御塔与随行 `AMCV`/`SMCV`；同步按 `Rules.enemy_battle_mode()` 投影敌方态势——敌方只有军队时彻底清空遭遇战默认兵营/建造厂/战车厂/精炼厂/电厂/防塔并停用 `SkirmishAI` 建厂爆兵，敌方要塞仅留防御塔与电厂，仅敌方总司令部 `east_hq` 保留完整基地；修正无指挥部不误判速胜与寻路阻挡重建）。
- **现代全屏 UI**：`scripts/warzone/map_canvas.gd` 与 `scripts/warzone/screen.gd`（拆除右侧 600px 长滚动表单，改为顶部极简 HUD、90% 全屏拖拽沙盘、节点微缩 4 槽图标与悬停战力预演、节点环形快捷菜单、底部横向指挥坞及中央战前拨款模态浮窗）。
- **40 节点战区科技树与跨格行军/基地出兵**：`scripts/warzone/tech_tree.gd`（4 大分支 × 10 = 40 项永久科技，20 数值用军需券 `credits` / 20 性质用战略点 `cores`，持久化于 `MetaProgress.warzone_techs`）；`rules.gd` 与 `manager.gd` 实装默认跨 2 格（科技树可扩展至主力 4 格/增援 5 格）单纯安全行军、超出生产覆盖区时由最近覆盖节点出厂「基地增援纵队」沿路行军 + 同点 0 AP 一键合编。
- **MCV 范围建厂布防造兵 / 车厂兵营范围招募 / 科技树升级生产范围（2026-12-01）**：
  - **MCV 范围内就行**：在 `rules.gd` 统一 `mcv_range()` 与 `mcv_coverage_check()`（默认 1 跳，科技树「远程生产中继 I / 前沿基地集群」可升级至 2→3 跳），`manager.gd` 的 `can_build_facility()`、`can_build_defense()`、`can_build_mine_refinery()`、`can_recruit_at_base()` 与 `can_recruit_new_legion()` 全部支持在总指挥部或已展开 MCV 覆盖范围内的任意己方安全连通节点直接执行（不必将 MCV 精确压在同一节点）。
  - **MCV 也可以造军队**：总指挥部与已展开 MCV（及其覆盖范围内）即使周围尚未建成兵营或战车工厂，也可直接招募基础作战步兵/载具并组建全新合成旅军团（高阶单位仍需雷达/作战实验室覆盖）；底部 MCV 指挥坞新增「招募军队」与「科技树升级范围」快捷入口，招募浮窗底部新增一键组建新军团行。
  - **车厂与兵营也是范围内就可以招募**：`Rules.node_can_recruit_hub()` 放开至 MCV（1→3 跳）、战车工厂（2→4 跳）与前线兵营（2→4 跳）全部覆盖范围内的己方安全连通节点；留守车厂/兵营不随 MCV 打包移动，其覆盖范围内的无基地节点均可直接招募对应兵种并在节点悬浮快捷栏展示「招募军队」入口。
  - **点击科技树升级生产范围**：招募浮窗、基地建设浮窗、布防浮窗、底部 MCV 指挥坞与超范围节点悬浮快捷栏均提供直达「军工与基地」科技树的按钮；科技树顶部实时显示当前 MCV 范围与车厂/兵营生产范围，高亮标注「生产范围+1跳」科技节点。
  - **无头回归实测**：`warzone_mcv_wf_rules_regression`（61/61）、`warzone_tech_march_recruit_regression`（52/52）、`warzone_defense_map_placement_regression`（30/30）、`warzone_no_ap_alert_regression`（20/20）、`warzone_drag_and_dock_anim_regression`（19/19）全通过零失败；有头实机窗口的按钮布局与大地图覆盖圈观感待试玩确认。
- **科技全局覆盖 & 车厂/兵营/船厂独立建造范围（2026-12-01）**：
  - **科技全局覆盖**：`radar`（空指部/雷达）、`tech_lab`（作战实验室）、`spy_clone`（间谍卫星/复制中心）在 `WorldMap.GLOBAL_TECH_FACILITIES` 与 `Rules.has_global_tech()` / `tech_coverage_check()` 中改为全战区全局覆盖，任意己方完好节点建成 1 座即全图生效（解锁高阶兵种/蓝图/高阶防塔/雷达电子战火控/苏军复制中心 75 折）。
  - **车厂 / 兵营 / 船厂建造范围**：新增第 13 类基地建筑 `shipyard`（造船厂：`GAYARD`/`NAYARD`）与 6 种盟/苏海军主力舰（`DEST`/`AEGIS`/`CARRIER`/`SUB`/`HYD`/`DRED`），同步扩充 `armory.gd` 至 13 类建筑 26 项改装（含船厂干船坞/岸轰）与 34 种单位改造；车厂、兵营、船厂各自拥有默认 2 跳建造范围（科技树可升至 3→4 跳，船厂干船坞改装再 +1 跳），超出范围严格拦截；携船厂或舰队进入 RTS 自动切入 `river_delta` 水道图真实下水部署与损毁回写；大地图覆盖网与各弹窗同步展示全局科技状态与三厂建造范围。
  - **无头回归实测**：全部 **12 套战区专项回归共 581 / 581 项全通过，0 失败，0 报错**；详述见 [SESSION_2026-12-01_WARZONE_GLOBAL_TECH_SHIPYARD.md](SESSION_2026-12-01_WARZONE_GLOBAL_TECH_SHIPYARD.md)。
- **完整交接记录**：见 [SESSION_2026-11-30_WARZONE_SLG_V2_PLANA.md](SESSION_2026-11-30_WARZONE_SLG_V2_PLANA.md)（首版原型记录留存于 [SESSION_2026-11-30_WARZONE_SLG_V1.md](SESSION_2026-11-30_WARZONE_SLG_V1.md)）。
