# 会话记录：2026-11-30 单机 SLG《铁潮：战区指挥》V2 方案 A 现代化重构

## 结论摘要

- 针对首版单机 SLG“右侧 600px 表单式操作体验差、资金与 RTS 战场硬编码割裂、缺少红警 MCV 基地车核心、三阶段强制锁屏节奏拖沓”四大痛点，先出具了 3 版 SVG 视觉与玩法重构方案供决策；用户拍板 **方案 A（《铁潮：MCV 移动战区》）** 并选定「实时 2-AP 行动」「精简 4 槽前线基地」「空槽带兵 + 超编 60% 折现 + 余款 80% 回流」组合。
- 已完成方案 A 全部代码落地，保持默认锁定门禁与后台 GM 开关不变，在隔离存档目录 `.validation/CodexIronTideValidation/slg_v2_planA_clean` 下运行 `tests/warzone_slg_regression.tscn` 取得 **73 / 73 通过、0 失败、退出码 0、stderr 长度为 0**，并通过 `launch_game.ps1 -PrepareOnly`（6/6 导入 + 4/4 启动核对全绿）。

## 实际改动入口

- `scripts/warzone/world_map.gd`：新增 4 槽基地设施表 `FACILITIES`（精炼厂/战车厂/维修厂/防御阵地）及盟苏真实建筑 ID（`GAREFN`/`NAREFN`、`GAWEAP`/`NAWEAP`、`GADEPT`/`NADEPT`、`ATESLA`/`TESLA`）、MCV 配置（`AMCV`/`SMCV`，造价 `$1200`、上限 2、打包返还 `70%`）、单货币招募目录与每回合轻度单位维护费 `UNIT_UPKEEP`。
- `scripts/warzone/rules.gd`：将补给网络升级为**多源 BFS**（`west_hq` 与全部已展开 MCV 基地均为独立补给源），新增全军编制运力上限计算 `capacity_used / capacity_max`、单货币净收支 `gross_funds - upkeep_funds`、设施光环查询 `node_in_facility_aura` 及 RTS 战场模式战前预演。
- `scripts/warzone/manager.gd`：升级 `SAVE_VERSION = 2` 与实时 AP 行动接口（`move_or_attack_legion`、`fortify_legion`、`recon_legion`、`resupply_legion`、`evacuate_legion`、`repair_bridge`、`move_mcv`、`deploy_mcv`、`pack_mcv`、`build_facility`、`build_new_mcv`、`end_turn`），接通战前滑块真实扣款进入 RTS 与战后**空编制槽带出新造单位 + 超编 60% 折现 + 结余资金 80% 回流（采矿增量上限 `$1500`）+ 投影基地设施损毁回写**。
- `scripts/warzone/battle_runtime.gd`：实现 RTS 基地真实投影（有展开基地时保留/生成建造厂与大地图 4 槽设施含 2 座防御塔及配套电厂；随行机动 MCV 部署真实可展开 `AMCV`/`SMCV`；野战带拨款保留前线战车厂以便即时花掉拨款），同时修复移除多余建筑后的 `path_service.rebuild_terrain` 与 `minimap_markers()` 的 `position`/`status`/`title` 标准键名。
- `scripts/warzone/map_canvas.gd`：升级为 90% 全屏交互沙盘，新增左键拖拽行军发光路径预览、悬停敌方节点实时战力对比条、已展开基地 4 槽微缩图标与维修厂光环、军团/MCV 棋子 AP 绿点与点击命中检测。
- `scripts/warzone/screen.gd`：彻底拆除旧版右侧长滚动表单与锁屏战报页，重构为「顶部悬浮净收支/事件胶囊 HUD + 全屏大地图 + 节点环形快捷菜单 + 底部横向指挥坞（军团/MCV 卡片、可视化单位格、+招募浮窗、MCV 4 槽建造栏与结束回合按钮）+ 中央战前军费拨款模态浮窗」。
- `tests/warzone_slg_regression.gd`：升级至 73 项全量回归断言，覆盖默认锁定与 GM 解锁、新全屏 UI/指挥坞/环形菜单、实时 AP、`$600` 拨款扣款与空槽带兵/60% 超编折现/80% 余款回流、MCV 跨河展开破断桥断供、4 槽全建造与增产第 2 辆 MCV、RTS 真实投影 2 座 `ATESLA` 与维修厂损毁回写、维修厂回合末免费回血、MCV 打包返还 70%、以及苏军断供 RTS 撤离锁 0 拨款闭环。

## 查实的引擎机制细节

1. `PathService` 移除建筑阻挡的标准接口是 `path_service.rebuild_terrain(world._path_blockers(), world.allied_state.get("convoy_roads", []))`，而非 `remove_blocker`。
2. `MiniMap.objective_marks()` 读取目标标记的坐标键名为 `position`（且需配合 `status` / `title`），此前首版误写为 `pos` 会在战中绘制小地图时触发 Dictionary key 报错，本次已一并修正并确认 stderr 清零。

## 3D 立体沙盘与真实红警单位/建筑模型补充（同日二次迭代）

- 针对玩家实机截图反馈的“2D 平面图缺乏立体感、底部指挥坞纯文字看不清部队是什么、顶栏/左下贴边裁切与节点按钮重叠”，追加完成了全套 3D 立体化与高清单位模型改造：
  - `scripts/warzone/unit_model_view.gd`：实现基于 `RA2Art` 2× 双倍细节页 + 独立炮塔偏移拼接 + 精确盟军蓝 `#57a8ff` 房色重映射的高清纹理缓存 `build_sprite3d_texture()`，以及可嵌入底部指挥坞/招募栏/基地建造栏的 `UnitModelView` 动态旋转单位模型组件。
  - `scripts/warzone/map_3d_stage.gd`：构建原生 Godot 3D 战区沙盘舞台（`SubViewport` + `Camera3D` + 双方向光），包含有厚度大陆板块、多峰雪顶 3D 山脉、反光立体卡斯蒂尔河谷、3D 钢架跨河大桥（断桥塌陷红光柱）、发光双轨铁路与公路、六边形战略台座、真实红警建筑与 4 槽设施模型 `Sprite3D`、军团多单位编队与金色 MCV 模型、以及拖拽行军时的 3D 空间抛物线弧线；支持滚轮缩放与中键平移。
  - `scripts/warzone/map_canvas.gd` 与 `scripts/warzone/screen.gd`：底层切换为 `SubViewportContainer -> SubViewport -> Map3DStage`，顶层叠加锐利 2D 中文标牌与 3D 模型大命中区；底部指挥坞全部单位卡、部队卡、招募卡与 4 槽设施卡挂载真实高清红警模型；节点操作改为避让式水平悬浮栏并加大顶/底边距彻底解决边缘裁切与按钮重叠。
- **二次迭代验证结果**：`tests/warzone_slg_regression.tscn` 升级至 **77 / 77 通过**。

## 无基地车纯野战与基地自建采矿车规则收口（同日三次迭代）

- 严格落实玩家提出的“没带基地车开局就是没基地车；自己基地造了采矿车才可以采矿”两条核心规则：
  - `scripts/warzone/battle_runtime.gd`：无已展开基地且未携带机动 MCV 随行时，RTS 开局彻底清空全部我方默认建筑，做到 **0 建筑、0 基地车、0 采矿车**；携带机动 MCV 随行时清空默认建筑并部署 1 辆可展开 `AMCV`/`SMCV`（0 采矿车）；已展开基地按大地图自建 `harvesters` 数量出动采矿车（0 辆就是 0 辆，不白送）。
  - `scripts/buildings/building.gd`：`notify_construction_placed()` 在战区模式我方建造精炼厂时跳过 `CONSTRUCTION_FREE_UNITS`，杜绝现场建矿场白送免费矿车（战役/遭遇战/远征原有原版规则不受影响）。
  - `scripts/warzone/world_map.gd`、`rules.gd`、`manager.gd`、`screen.gd`、`map_3d_stage.gd`：新增基地采矿车建造（`$220`，单基地上限 2 辆，需精炼厂或战车厂，每辆采矿 `+$180/回合`、精炼厂加成 `+$60/辆`，矿区无采矿车时不白给矿钱）；未带 MCV 纯野战锁死战前拨款并清晰提示将 MCV 拖至出发节点随行；3D 沙盘与基地建造弹窗同步展示真实 `CMIN`/`HARV` 采矿车模型；RTS 战后存活采矿车数同步回写大地图。
- **三次迭代验证结果**：隔离存档无头回归 `tests/warzone_slg_regression.tscn` 取得 **90 / 90 通过**。

## 40 节点超大疆域、22 支敌军集团与三层战争迷雾升级（同日四次迭代）

- 响应玩家“敌人要多、地图要大、分未探索区域、按钮不写免费统一用行动点”四项反馈，完成大疆域与战争迷雾全面升级：
  - `scripts/warzone/world_map.gd`：扩容至 **40 个战略节点（5 大战区：霜港西岸、中游走廊、霜原北翼工业带、焦土南翼矿带、铁幕东岸核心腹地）、80 条干线/支线路网、3 条立体大河、8 组山脉、36 回合上限**，部署 **22 支重兵敌军集团**，开放 MCV 上限至 3 辆、军团上限至 4 支（战车厂可 `$650` 组建新军团）。
  - `scripts/warzone/rules.gd` & `manager.gd`：升级 `SAVE_VERSION = 3`，实现 `visible / explored / unexplored` 三层战争迷雾与持久化 `explored` 追踪，未探索区敌军完全隐蔽不泄露，侦察与占领雷达站/机场可驱散 2 跳黑雾；新增多战区邻近空虚反扑 AI 与 `recruit_new_legion`。
  - `scripts/warzone/map_3d_stage.gd`、`map_canvas.gd`、`screen.gd`：3D 陆块物理面积放大至 **76×44**，未探索区域以立体 3D 黑雾云层彻底笼罩（仅在边缘显示 `??? 未探索`），新增左键空白处拖拽平移、WASD/方向键平移、大范围滚轮缩放、顶栏「全图俯瞰 / 聚焦前线 / 探索进度 / 敌军股数」与点击部队自动聚焦镜头，同时清空所有「免费」按钮文案统一标注 `(-1 AP)`。
- **四次迭代验证结果**：隔离存档无头回归 `tests/warzone_slg_regression.tscn` 取得 **98 / 98 通过**。

## 3D 模型防压扁与同节点多部队挤开分离（同日五次迭代）

- 针对玩家实机截图反馈的“团都扁了”与“叠在一起的时候很难操作，至少挤出去吧”两项观感与交互问题，完成精准修复：
  - `scripts/warzone/map_3d_stage.gd`：将全部 `Sprite3D` 由 `BILLBOARD_FIXED_Y` 改为完整 `BILLBOARD_ENABLED` 彻底消除 50° 俯视压扁；新增 `ally_node_slots()`、`ally_actor_world_pos()`、`enemy_actor_world_pos()` 与 `_spawn_ground_tether()`，当同一节点停放多支部队（如军团 + 未展开 MCV）时按宽距停泊槽位绕节点散开（3D 间距 `>= 2.0` 世界单位）并在地面绘制柔和归属细连线。
  - `scripts/warzone/map_canvas.gd`：记录 `_node_label_rects` 为静态障碍物，重写 `_draw_force_badges()` 并新增 `_separate_badge_rects()` 执行 7 轮 2D 碰撞挤开排斥（保留 6px 间距，既彼此分离又绝不压节点名），被挤开的标牌自动绘制细引线连回对应 3D 模型，同时在挤开后的标牌与 3D 模型本体上分别挂载独立点击/拖拽命中盒。
  - `tests/warzone_slg_regression.gd`：新增全员 `BILLBOARD_ENABLED` 校验、同节点军团与 MCV 独立 3D 停泊槽间距 `>= 2.0` 校验，以及 `_separate_badge_rects()` 重叠标牌与节点名障碍完全分离校验。
- **五次迭代验证结果**：隔离存档无头回归 `tests/warzone_slg_regression.tscn` 取得 **101 / 101 通过**。

## 战前指挥简报与全弹窗退出/Esc 键位补齐（同日六次迭代）

- 针对玩家实机截图反馈的“战前指挥简报弹窗没有退出键位”问题：
  - `scripts/warzone/manager.gd`：为主动发起的进攻（`assault`）与战术撤离（`evacuate`）记录 `cancelable: true`、`ap_spent: 1` 及 `prev_fortified`，新增 `can_cancel_engagement()` 与 `cancel_engagement()`，取消时精确返还消耗的 1 点 AP、还原工事状态并恢复大地图 `active` 态；敌方主动来袭防卫战（`defend_bridge` 等）保持不可取消以防逃避。
  - `scripts/warzone/screen.gd`：战前指挥简报弹窗右上角新增 `✕ 取消 (Esc)`、底部按钮行新增「取消返回」、点击半透明背景外框也可一键取消；同时补齐全局 `Esc` 快捷键（关闭招募/建造/战报浮窗、取消可取消的战前简报、或在开局选阵营/锁定门禁时返回主菜单），并为开局选阵营、待续战与结算弹窗全部补齐「返回主菜单」退出按钮。
  - `tests/warzone_slg_regression.gd`：新增战前简报取消键位存在性、`Esc` 取消并精确返还 1 点 AP，以及敌方来袭防卫战不可取消 5 项断言。
- **六次迭代验证结果**：隔离存档无头回归 `tests/warzone_slg_regression.tscn` 取得 **106 / 106 通过**。

## 自动战斗实景动画与可移动单位全方位提示（同日七次迭代）

- 响应玩家“自动战斗做动画，还有可移动单位得提示”两项反馈：
  - `scripts/warzone/auto_battle_overlay.gd`（新增）& `scripts/warzone/manager.gd`（新增 `last_auto_resolve_result`）& `scripts/warzone/map_3d_stage.gd`（新增 `play_auto_battle_fx`）：点「自动战斗」后自动飞镜聚焦交战节点并在 3D 沙盘发射 3 波双向抛物线炮弹与爆炸火球，同时在中央弹出双军真实红警高清单位阵列演播面板，按真实战损逐轮发射曳光炮火、后坐力、受击红闪、飘字、血条衰减与阵亡引爆，支持 `Space / Enter / Esc` 一键跳过定格或确认关闭。
  - `scripts/warzone/map_3d_stage.gd`、`scripts/warzone/map_canvas.gd`、`scripts/warzone/screen.gd`：为所有 `AP > 0` 的军团与机动 MCV 补齐 3D 呼吸光环 + 头顶跳动发光菱形浮标（已耗尽 AP 单位压暗）、选中常驻可达节点 `可移动`/`可进攻` 呼吸箭头与圆环、2D 标牌呼吸边框与脉冲亮灯、大疆域缩放下视野外可动单位屏幕边缘可点击飞镜指引胶囊、以及底部待命高亮卡与 **`Tab` 快捷键** 轮切聚焦。
  - `tests/warzone_slg_regression.gd`：新增 3D 待命悬浮浮标、`Tab` 下一可动轮切、自动战斗演播面板与 3D 沙盘炮火联动、按 `Space` 跳过定格与确认释放 6 项断言。
- **七次迭代验证结果**：隔离存档无头回归 `tests/warzone_slg_regression.tscn` 取得 **112 / 112 通过**。

## 9 倍大世界、野区、未来公司白色军队骚扰、五维新收益与皮肤预览（同日八次迭代）

- 响应玩家“地图再 9 倍、要有野区、有随机未来公司（肉鸽的白色军队）骚扰、收益重新整理、预览带皮肤”五项史诗升级需求：
  - `scripts/warzone/world_map.gd` & `map_3d_stage.gd` & `map_canvas.gd`：3D 陆块物理面积精确扩容 **9 倍**（`228×132 = 30,096`），节点扩展至 **160 个（9 大战区，含 72 处中立野区/荒野营地/野矿/遗迹/未来金库）、296 条 O(1) 邻接路网、6 条大河与 24 组山脉**，上线 `60` 回合上限、最多 6 军团与 4 辆 MCV，并在画布右上角新增可点击/可拖拽跳转的 **9× 大世界战略小地图雷达**。
  - `scripts/warzone/manager.gd` & `rules.gd` & `battle_runtime.gd`：升级 `SAVE_VERSION = 4`；接入 **未来公司（FutureTech · `#f4f8ff` 亮白色军队）** 初始 18 支野区卫队与第 2 回合起随机跃迁出没的机动骚扰队（大地图 3D/2D 冰白高亮、自动战斗亮白敌军与青白曳光、RTS 实战通过 `expedition_reinforcement_paint = true` 复用肉鸽同款亮白色涂装）；清剿野区立爆 `$360~$720` 一次性宝箱，击溃未来公司白军立获 `$300~$580` 悬赏。
  - `scripts/warzone/rules.gd` & `screen.gd`：重做五维净收支体系——连通领地税（`territory_funds`）+ 铁路枢纽/兵站贸易红利（`rail_bonus_funds`，`+$45/座`）+ 基地自建采矿车收入（`mining_funds`，基础 `$240` + 精炼厂 `+$100` + 富矿/野矿 `+$120`，无矿车严格为 0）+ 野区/白军一次性横财 − 轻度维护费（维修厂覆盖区内军团维护减半），顶栏与悬停账单清晰分项呈现。
  - `scripts/warzone/unit_model_view.gd` & `map_3d_stage.gd` & `auto_battle_overlay.gd`：全面打通玩家已装备皮肤预览——2D 卡片直走 `HouseColor.material_for(..., skin_code)` GPU shader，3D 模型与自动战斗演播纹理按 `house_remap.gdshader` 同源公式像素重烘 `unit_skin 2..9`（雪地迷彩、夜班精钢、钴蓝白瓷、余烬重钢、日冕玻璃、岸防导弹手、皮卡丘雷霆机甲、北境天文台）。
- **最终验收结果**：隔离存档无头回归 `tests/warzone_slg_regression.tscn` 取得 **121 / 121 通过、0 失败、退出码 0、stderr 为空**，`launch_game.ps1 -PrepareOnly` 6/6 + 4/4 全通过。有头实机窗口下的 9 倍大地图流畅度、小地图导航、未来公司骚扰、皮肤呈现与 60 回合长局平衡待玩家试玩确认。

## 点击单位/节点即时高亮可行走道路（同日补充迭代）

- 响应玩家实机截图反馈“点上去要告诉我可行走的道路”：
  - `scripts/warzone/map_3d_stage.gd`：新增独立 3D 图层 `_road_highlight_root` 与 `set_road_preview()`（O(邻接度数) 即时更新，不触发全图 160 节点重建），为全部可行走邻接路生成宽幅发光 3D 道床（铁路呈高亮双轨）、沿起点流向终点的 3D 发光光粒（`_road_flow_markers` 在 `_process` 中平滑推进）与目标外圈高亮环，同时以红/橙虚线警示段标注断桥或 MCV 禁入的阻断邻接路。
  - `scripts/warzone/map_canvas.gd`：新增 `_compute_road_preview()` 与 `road_preview_info()` 统一计算点击/选中/按下拖拽起点的可行走与阻断道路，覆盖可动军团、机动 MCV、AP 耗尽单位及任意已探空节点/敌方节点；严格遵守战争迷雾（未探索邻点标为青色「可探索」，不泄露隐藏敌军或地名）；升级 `_draw_reachable_hints()` 为 2D 发光道床 + 流动 V 形方向箭头 + 路段中点状态标牌 + 缩放视野外边缘方向胶囊 + 阻断路 `✕ 断桥 / ✕ MCV禁入` 标识，并修复 `_draw_drag_tooltip` 与 `_draw_hover_combat_preview` 对未探索节点的迷雾防泄密。
  - `scripts/warzone/screen.gd`：在 `RadialMenu` 顶部新增紧凑 `RoadSummaryLabel`（`_format_road_summary()`），直接列出当前起点的可行走道路条数、去向清单（未探索终点显示为「未探索区」）、阻断数及 AP 耗尽提示。
  - `tests/warzone_slg_regression.gd`：补充铁河大桥军团、无驻军己方节点（灰岩矿区）、已探敌方节点（红松枢纽）、机动 MCV 敌占阻断与 0 AP 部队道路预览断言。
- **验证范围**：Godot 4.7.2 无头隔离存档专项脚本（覆盖上述全 8 类场景含鹰巢前线机场不误连冰原富矿、迷雾不泄密、断桥与拖拽即时切换）**18 / 18 通过，0 失败，退出码 0，stderr 为空**；`launch_game.ps1 -PrepareOnly` **6/6 + 4/4 全通过**（既有 `warzone_slg_regression.tscn` 运行至前段时本次新增断言全通，后段遇工作区既有 `eagle_airfield` 等无关失败，未越界改动）。有头实机窗口下的道路高亮亮度、流动光粒节奏与缩放可读性待玩家实机确认。


## 敌方纯军队无兵营与其他建筑收口（同日九次迭代）

- 针对玩家反馈“slg 如果敌人只有军队，那也不应该有兵营其他的”，排查发现 `scripts/warzone/battle_runtime.gd` 此前仅清理/投影了 `side == "ally"` 的我方建筑，未清理遭遇战默认 `_build_house_base(..., "enemy")` 生成的敌方建造厂、电厂、精炼厂、兵营、战车厂与碉堡，且 `assault` 胜利判定存在 `target_b == null` 误判速胜隐患。
- **实际改动入口**：
  - `scripts/warzone/rules.gd`：新增 `enemy_battle_mode(state, node_id, kind, enemy_faction)`，按大地图真实态势将敌方分为 `army_only`（来袭防守、撤离战、未来公司、中立野区及普通据点驻军）、`fortress`（敌方重装要塞）与 `hq`（敌方总司令部 `east_hq`），并同步体现在 `preview_auto_resolve()` 战前简报 `rts_mode` 文案。
  - `scripts/warzone/manager.gd`：`prepare_battle_request()` 向战场上下文写入 `enemy_country` 与 `enemy_base_mode`。
  - `scripts/warzone/battle_runtime.gd`：新增 `_setup_enemy_projection()` 与 `_tick_field_enemy_ai()`——`army_only` 清空全部敌方建筑、清空敌方资金与建筑队列并停用 `SkirmishAI`；`fortress` 清空全部默认与生产建筑，仅部署 2 座前沿要塞防御塔与 1 座配套电厂；仅 `hq` 保留总司令部完整基地。修正 `assault` 胜利判定（`army_only` 需歼灭全部敌军、`fortress` 需歼灭守军并拔除 2 座要塞防塔、`hq` 维持摧毁指挥部或歼灭守军），并同步更新 HUD、小地图与定位按钮逻辑。
  - `tests/warzone_enemy_army_only_regression.gd/.tscn`（新增）与 `tests/warzone_slg_regression.gd`：补齐普通节点进攻、未来公司野区卫队、敌军来袭防守战、断供撤离战、重装要塞与总司令部六类实机 RTS 断言。
- **验证结果**：隔离存档无头运行 `tests/warzone_enemy_army_only_regression.tscn` 取得 **21 / 21 通过、0 失败、退出码 0、stderr 长度为 0**。有头实机窗口下的纯野战交火与要塞攻防节奏待玩家试玩确认。

## 40 节点战区科技树、基地出厂行军招募与跨格单纯行军（同日十次迭代）

- 响应玩家三项战略体验需求：“招募军队不能直接出来，必须基地出来行军；加 40 个科技树，数值用军需券、性质用战略点；单纯行军可跨 2 个格子，科技树可增加”。
- **实际改动入口**：
  - `scripts/warzone/tech_tree.gd`（新增）& `scripts/autoload/meta_progress.gd`：新增 4 大分支（行军机动 / 后勤经济 / 军工基地 / 实战情报）× 10 = **40 节点**永久战区科技树，严格按 20 数值型消耗军需券（`credits`）、20 性质型消耗战略点（`cores`）分工，持久化保存于 `iron_tide_meta.json` 的 `warzone_techs`（含事务回滚）。
  - `scripts/warzone/rules.gd`：新增 `BASE_MARCH_RANGE = 2`、`march_range()`、BFS 安全跨格寻路 `collect_safe_march_paths()` / `find_safe_march_path()`、`nearest_recruit_base()` 及全套科技树上限/倍率查询，并将科技效果接入税收、采矿、铁路、维护、运力、视野、防塔、整补与自动结算。
  - `scripts/warzone/manager.gd`：重构 `can_move_legion()` / `can_move_mcv()` / `reachable_move_targets()` 支持跨 2~5 格单纯安全行军（遇敌进攻仍须相邻 1 格）；重构 `can_recruit_at_base()` / `recruit_at_base()` / `can_recruit_unit()` / `recruit_unit()` 禁止前线空降补员，必须从己方基地生产出厂并在基地集结「基地增援纵队」行军，新增 0 AP 同点合编 `can_merge_legions()` / `merge_legions()`；同步接入全部 40 项科技效果与 RTS `tech_mods` 上下文传递。
  - `scripts/warzone/battle_runtime.gd`：将科技树攻击/生命/老兵光环与断供应急军费接入 RTS 实战，并查实修复需同步修改 `Unit._base_atk` 与 `_base_speed`（避免每帧 Buff 刷新覆写 `bonuses.attack_bonus`）。
  - `scripts/warzone/map_canvas.gd`、`map_3d_stage.gd`、`screen.gd`：打通 2D/3D 多段跨格发光路径与拖拽磁吸、基地快捷「基地征兵出厂」与同点「汇合整编」按钮，以及顶栏「战略科技树 (X/40)」入口与居中 4 分支树状弹窗（按钮带货币图标、名称与数量）。
- **验证结果**：隔离存档无头运行 `tests/warzone_tech_march_recruit_regression.tscn` **52 / 52 通过（退出码 0，stderr 长度为 0）**、复测 `tests/warzone_enemy_army_only_regression.tscn` **21 / 21 通过**、`launch_game.ps1 -PrepareOnly` **6/6 + 4/4 全通过**。有头实机窗口下的科技树视觉排版、跨格路径观感与出兵行军手感待试玩确认。

## 修复自动战斗演播面板飞左上角裁切问题（同日补充）

- **查实机制**：`scripts/warzone/screen.gd` 动态 `new()` 创建 `AutoBattleOverlay` 并直接 `auto_battle_layer.add_child(ov)` 后，`auto_battle_overlay.gd` 的 `_ready()` 才调用 `set_anchors_preset(Control.PRESET_FULL_RECT)`（未重置 `offsets`）。在 Godot 4 中，节点已进树且当前尺寸为 `0×0` 时，不带 offset 重置的 `set_anchors_preset` 会将 `offset_right/bottom` 反算为 `-parent_size`，使演播根节点和暗化遮罩永久坍缩在 `(0, 0)`，从而让按 `PRESET_CENTER` 偏移 `(-390, -238, +390, +238)` 的主卡片以屏幕左上角为中心飞出屏外、仅露出右下角四分之一。
- **实际改动**：
  - `scripts/warzone/auto_battle_overlay.gd`：`_ready()` 与遮罩均改为 `set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)`；主卡片改挂在满屏 `CenterContainer`（`AutoBattleCenter`）下并设 `custom_minimum_size = Vector2(780.0, 476.0)`；交火画布 `AutoBattleArena` 补齐 `SIZE_EXPAND_FILL` 与 `clip_contents = true`。
  - `scripts/warzone/screen.gd`：`_show_auto_battle_overlay()` 在 `add_child(ov)` 前先行 `ov.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)`。
  - `tests/warzone_slg_regression.gd`：在自动战斗演播段补充根节点铺满视口、暗化遮罩覆盖、主卡片居中误差 ≤2.5px 及交火画布尺寸 4 项回归断言。
- **验证范围**：Godot 4.7.2 无头隔离存档专项脚本实测 **17/17 通过（0 失败，退出码 0，stderr 空）**，`1600×900` 视口下 `ov`/`dim` 尺寸均为 `1600×900`、`AutoBattleCard` 位于 `(410, 212)` 大小 `780×476`（中心误差 `0.00 px`）、`AutoBattleArena` `748×348`、首轮 9 发炮弹与双方单位全在画布内，跳过与确认释放正常。注：全量 `tests/warzone_slg_regression.tscn` 运行到第 534 行遇到工作区既有未同步的 `eagle_airfield` 节点键报错（与本次修复无关）；有头实机观感待试玩确认。

## 修复与强化无行动点（AP）右下角闪烁提醒（同日十次迭代）

- **查实机制**：
  1. `scripts/warzone/manager.gd` 的 `ready_actor_count()` 此前统计 `player_mcvs` 时未排除 `deployed == true` 的已展开基地车；玩家一旦展开前线基地，每回合基地车仍重置 2 AP，导致 `ready_actor_count()` 永远 `>= 1`、`no_ap_left` 永远为 `false`，右下角「结束回合」闪烁提醒实机永远不亮。
  2. 玩家把战斗军团 AP 用完仅剩后方未展开机动 MCV、或当前选中的军团 AP 耗尽时，此前右下角缺乏持续可视化指引（仅报错后在底栏内塞出 2.4 秒暗淡小条并挤占按钮高度）。
  3. `scripts/warzone/screen.gd` 的 `_clear()` 仅调用 `queue_free()` 未先 `remove_child()`，当 `Warzone.commit()` 触发 `state_changed` 后同帧再次 `_rebuild()` 时，直接挂在 `map_overlay_layer` 下的命名控件会因同父重名被自动改名。
- **实际改动**：
  - `scripts/warzone/manager.gd`：新增 `ready_actor_breakdown()` 区分仍有 AP 的军团与未展开机动 MCV，并将 `ready_actor_count()` 改为返回其 `total`（彻底排除已展开基地 MCV）。
  - `scripts/warzone/screen.gd`：将 `EndTurnPulseBadge` 改造为右下角紧贴「结束回合」按钮正上方的独立可点击悬浮外发光闪烁卡（`PRESET_BOTTOM_RIGHT`，`offset = (-296, -196, -14, -156)`），`EndTurnButton` 同步支持 `normal`/`hover`/`pressed`/`focus` 全态外发光脉冲；按 `no_ap_all`（全军无行动最强高频金橙↔明黄白脉冲，点击浮条直接结束回合）、`legions_done_mcv_only`（全军团无行动仅剩机动 MCV 呼吸闪烁，提示切 MCV 或结束回合）与 `actor_spent`（当前部队无 AP 即时亮起切换提醒，触发 AP 耗尽报错时进入 3.2 秒急促快闪并联动按钮边框）三档分级响应；修正 `_clear()` 先 `remove_child()` 再 `queue_free()`。
  - `tests/warzone_no_ap_alert_regression.gd/.tscn`（新增）与 `tests/warzone_slg_regression.gd`：覆盖开局静默、当前军团无 AP 提醒与报错快闪、切下一可动自动熄灭、仅剩机动 MCV 提醒、已展开 MCV 保留 2 AP 时可动数准确归零与最强闪烁、颜色动态变化及点击浮条推进回合。
- **验证范围**：Godot 4.7.2 无头隔离存档运行 `tests/warzone_no_ap_alert_regression.tscn` 取得 **14/14 通过、0 失败、退出码 0、stderr 长度为 0**；`launch_game.ps1 -PrepareOnly` 复核导入与脚本无报错。注：全量 `warzone_slg_regression.tscn` 仍受工作区既有未提交的 `eagle_airfield` 节点键变动影响在 588 行中断，未越界修改他人基线；有头实机窗口下的右下角闪烁亮度与视觉排版待玩家试玩确认。

## 拖动行军按住提示/幽灵轨迹强化与底部全员动态模型（同日十一次迭代）

- **查实机制**：
  1. `scripts/warzone/unit_model_view.gd` 此前对 `kind != "vxl"` 与 `is_building == true` 直接静态返回，导致底部军团卡片中的所有 SHP 步兵（大兵/重装大兵/动员兵等）与建筑卡完全静止；VXL 载具转速仅 `0.45` 帧/秒（32 朝向需约 71 秒才转一圈，肉眼几乎静止）；且 `screen.gd` 中 `_make_actor_tab_card` 仅给 `selected == true` 开了旋转，未选中部队/MCV 卡片全部静态。
  2. `scripts/warzone/map_canvas.gd` 此前左键按下未超过 6px 时缺乏醒目起手视觉反馈，拖动中仅有细直线与单行文字、没有跟随鼠标的部队幽灵模型预览，松手后亦缺少行军尾迹过渡。
- **实际改动**：
  - `scripts/warzone/unit_model_view.gd`：VXL 改为 `4.8 秒/圈` 流畅 360° 旋转（同步炮塔与多姿态、悬停 `2.2×` 加速）；SHP 步兵按 `Hover/Walk/Idle1/Guard` 以 `8 FPS` 播放原版动作并缓存全周期合并可见包围盒消除缩放抖动；建筑卡自动叠加 `RA2Art.building_anims` 的 `activeanim`/`idleanim` 原版工作帧；新增错峰初始相位与按帧脏检查重绘。
  - `scripts/warzone/screen.gd`：底部左侧全部部队/MCV 卡、中间全员单位卡及建筑设施卡统一默认开启 `spin_enabled = true` 并绑定悬停加速；`_on_drag_move()` 行军成功后触发 `map_canvas.play_move_trail()`。
  - `scripts/warzone/map_canvas.gd` & `scripts/warzone/map_3d_stage.gd`：拖拽阈值降至 `4 px`、磁吸半径扩至 `82 px`；按住瞬间立即绘制起点扩散抓取波纹、四向可拖动脉冲箭头、标牌高光外框与双行按住拖动引导卡；拖动中绘制二次贝塞尔拱弧三层流光轨 + 高速白光珠 + 跟随鼠标/吸附落点的真实红警单位幽灵模型（含皮肤与房色）+ 原位虚线「起」影，磁吸时显示双层靶环、四角瞄准括号与 3D 沙盘 16 段加粗弧线 + 落点 3D 发光环；新增 `_move_trails` 播放松手行军尾迹。
  - `tests/warzone_drag_and_dock_anim_regression.gd/.tscn`（新增）：专项回归验证底部全员动态与按住/拖动/磁吸/尾迹全闭环。
- **验证范围**：Godot 4.7.2 无头隔离存档通过 `tests/warzone_drag_and_dock_anim_regression.tscn` **19/19 通过、0 失败、退出码 0、stderr 为空**，复跑 `tests/warzone_no_ap_alert_regression.tscn` **14/14 通过、stderr 为空**（注：末次 `launch_game.ps1 -PrepareOnly` 受工作区并行改动 `manager.gd:1038` 招募函数 `direct_into_pref` 类型推断报错阻断，与本次改动无关）；有头实机窗口下的拖动幽灵观感、弧线亮度与底部全员动画节奏待玩家试玩确认。

## 后期特殊蓝图寻宝、科技距离可视化、遭遇战全 12 座建筑带入与突发防守闭环（同日十二次迭代）

- **查实机制与收口点**：
  1. 遭遇战基地建筑此前仅覆 10 座，缺盟军间谍卫星（`GASPYSAT`）/超时空传送仪（`GACSPH`）与苏军复制中心（`NACLON`）/铁幕装置（`NAIRON`），且苏军防御缺高科心灵探测器（`NAPSIS`）。
  2. 科技跳数覆盖范围此前仅在按钮禁用文案体现，大地图缺乏可视化覆盖圈；特殊蓝图遗迹/未来金库在大地图标牌与招募页缺少直观寻宝标识和点击定位线索；突发防守战前简报未明确列出节点已提前建好的防御工事清单。
- **实际改动**：
  - `scripts/warzone/world_map.gd`：`MAX_FACILITY_SLOTS` 升至 `12`，`FACILITY_ORDER` 补齐 `spy_clone`（`GASPYSAT`/`NACLON`）与 `tactical_sw`（`GACSPH`/`NAIRON`）；`DEFENSE_CATALOG` 苏军侧补齐 `NAPSIS`；新增 `defense_name()`。
  - `scripts/warzone/rules.gd` & `manager.gd` & `battle_runtime.gd` & `defense_editor_runtime.gd`：`spy_clone` 赋予大地图 4 跳实时视野及苏军 4 跳内步兵招募 75 折，`tactical_sw` 赋予 4 跳 `+12%` 战力威慑；两座新建筑同步接入 RTS 真实投影、配套电厂、实景布防编辑器占位参照及战损精准回写；`NAPSIS` 纳入突发防守战野战供电统计。
  - `scripts/warzone/map_canvas.gd` & `screen.gd`：顶栏新增「科技覆盖网」（`TechOverlayBtn`）并在打开招募/建造/布防浮窗时自动点亮，大地图实时绘制各科技建筑覆盖圈与跳数角标；已探未搜刮的 `wild_ruin`/`wild_vault` 标牌加注 `📜蓝图`，招募弹窗「后期特殊特色蓝图」页签新增 `SpecialBlueprintClueRow` 一键飞镜线索栏；战前简报在突发防守战存在预建防御时显示 `EngagementPrebuiltDefenseBanner` 绿色就绪清单。
  - `tests/warzone_tech_buildings_defense_regression.gd/.tscn`（新增）：专项验证全部 4 大体系完整闭环。
- **验证范围**：Godot 4.7.2 无头隔离存档运行 `tests/warzone_tech_buildings_defense_regression.tscn` 取得 **41/41 通过、0 失败、退出码 0、stderr 长度为 0**，`launch_game.ps1 -PrepareOnly` **6/6 + 4/4 全通过，零报错**；有头实机窗口下的科技覆盖网观感、蓝图线索体验与全 12 座建筑 RTS 排布待玩家试玩确认。

## 未耗尽 AP 常驻提醒与结束回合防误点确认（同日十三次迭代）

- **查实机制**：此前右下角提醒条仅在全军无 AP、仅剩机动 MCV 或当前选中部队耗尽 AP 时显示，当仍有部队未耗尽 AP 且选中可动单位时右下角静默隐藏，且玩家误点「结束回合」会直接跳过回合白白浪费剩余 AP。
- **实际改动**：
  - `scripts/warzone/manager.gd`：扩展 `ready_actor_breakdown()` 返回 `total_ap`（全部未耗尽 AP 总点数）及 `actors` 明细数组（含 `kind`/`id`/`name`/`node`/`ap`/`max_ap`）。
  - `scripts/warzone/screen.gd`：新增第四档模式 `has_unspent_ap`（右下角常驻翡翠绿呼吸外发光提醒条 `● 尚有 N 支未耗尽 AP（余 X 点）· 点此/Tab`，按钮同步标示剩余点数，点击悬浮条一键切至下一未耗尽 AP 部队）；新增 `_request_end_turn()` 与 `_build_unspent_ap_confirm_modal()`，尚有未耗尽 AP 时点击「结束回合」弹出 `UnspentApConfirmModal` 逐项列出剩余单位并提供「定位操作」「定位下一可动 (Tab)」「仍要结束回合」与 `Esc` 取消；全军无 AP 时点击直接零弹窗推进。
  - `tests/warzone_no_ap_alert_regression.gd`：扩充至 20 项断言，覆盖未耗尽 AP 常驻绿提醒、点击结束回合防误点弹窗、弹窗定位与仍要结束回合推进、四档状态切换及全军无 AP 直接推进。
- **验证范围**：Godot 4.7.2 无头隔离存档运行 `tests/warzone_no_ap_alert_regression.tscn` 取得 **20/20 通过、0 失败、退出码 0、stderr 为空**，`launch_game.ps1 -PrepareOnly` **6/6 + 4/4 全通过，零报错**；有头实机窗口下的绿色呼吸亮度与确认弹窗排版待玩家试玩确认。

## 实景地图自由放置防御工事（同日十二次迭代）

- **查实机制**：
  1. 此前节点防御工事仅支持在 `DefenseLayoutPopup` 中选择 5 个抽象扇区槽位（`rear/north/center/south/front`）点击建造，玩家无法看到该节点真实 RTS 地形、桥口、道路、矿区或已有基地布局，也无法自由选址拉防线与查看炮塔射程覆盖。
  2. 工作区既有 `scripts/warzone/manager.gd` 招募与合编函数存在 3 处 `Variant` 变量使用 `:=` 导致 Godot 4.7 解析报错（`direct_into_pref` × 2、`free_slots` × 1）。
- **实际改动**：
  - `scripts/warzone/rules.gd`：新增 `editor_context()` / `editor_active()`、`node_defense_placements()`、`node_defense_max()`、`node_defense_zone_summary()`、`classify_defense_zone()` 与 `wall_segment_positions()`；更新 `node_defense_count()` 与 `node_defense_power()` 同时兼容精确坐标 `defense_placements` 与旧 5 扇区 `defense_slots`。
  - `scripts/warzone/manager.gd`：新增 `can_enter_defense_editor()`、`can_place_map_defense()`、`place_map_defense()`、`remove_map_defense()`（支持本次新建 100% 全额退款与历史防御 70% 退款）、`migrate_slot_defenses_to_placements()` 与 `launch_defense_editor()`；在 `launch_rts_battle()` 注入 `defense_placements`，在 `settle_rts_battle()` 按 `warzone_def_uid` 精确回写存活与损毁；同步修复 3 处 GDScript 4.7 类型推断解析错误。
  - `scripts/warzone/defense_editor_runtime.gd`（新增）：实现实景地图布防编辑器运行时——清理敌方单位与建筑并关闭 AI、按与实战一致的坐标投影已有基地建筑作参照、自动免费迁移旧 5 扇区防御、绘制敌军 380px 集结禁建区与动态主攻方向箭头、复用原生 `build_spot_ok(..., authored_node=true)` 与 `_queue_build_ghost` 提供真实模型幽灵/绿红占地格/真实武器射程预览圈、支持 4 段围墙阵 `R` 键 4 向旋转与 `X` 键拆除模式，并挂载顶部状态栏与底部防御建造坞。
  - `scripts/world/battle.gd`、`scripts/ui/hud.gd`、`scripts/screens/battle_screen.gd`：以最小侵入式钩子接入 `warzone_defense_editor` 模式（跳过 AI/波次/胜负/自动存档、隐藏常规战斗 HUD 仅留小地图、桥接左/右键与绘制回调）。
  - `scripts/warzone/battle_runtime.gd`：实战 `_spawn_positioned_defenses()` 优先按 `defense_placements` 精确坐标与 `wall_dir` 原样落地并自动配属野战电厂，同时完整向后兼容旧 `defense_slots`。
  - `scripts/warzone/screen.gd` & `scripts/warzone/map_3d_stage.gd`：节点环形菜单新增 `进图布防 (x/10)` 直达入口，防御弹窗顶部新增「进入地图自由放置」按钮并汇总展示实景防御，返回大地图自动聚焦并播报同步提示，3D 沙盘改用 `node_defense_zone_summary()` 同步渲染实景手摆模型。
  - `tests/warzone_defense_map_placement_regression.gd/.tscn`（新增）：30 项端到端无头回归。
- **验证范围**：Godot 4.7.2 无头隔离存档运行 `tests/warzone_defense_map_placement_regression.tscn` 取得 **30/30 通过、0 失败、stderr 为空**（实测实战机枪碉堡与手摆精确坐标误差 `0.00 px`、45° 旋转 4 段围墙完整落地、战损按 `uid` 精准回写），并通过 `launch_game.ps1 -PrepareOnly`（6/6 导入 + 4/4 启动核对全绿）；有头实机窗口下的布防工具栏排版、幽灵与射程圈观感及长局防守体验待玩家试玩确认。

## 战区 RTS 全员敌人战役同款红色标记（同日十三次迭代）

- **查实机制**：
  1. 战役同款红色菱形标记由 `scripts/ui/campaign_objective_marks.gd` 统一实现（深底 `#141820` + `2.5px` 宽 `Color.TOMATO` 菱形 + 中心 `2.5px` 圆点，标记数 `<= 3` 常显标题胶囊、多敌时鼠标靠近 `32px` 浮现文字，且 `No mark grants vision or accepts attack orders`），世界画面挂载在 `scripts/world/battle.gd:557` 创建的 `CampaignObjectiveCanvas`（`CanvasLayer` `layer=1`，位于世界与战争迷雾之上，由 `battle.gd:1711` 每帧 `queue_redraw()` 实时跟随），小地图由 `scripts/ui/minimap.gd:277` 调 `CampaignMarks.marks(battle, true)` 自动同步绘制。
  2. 战区 SLG 战斗底层通过 `skirmish = true` 启动，此前既未满足 `battle.gd:557` 的 `CampaignObjectiveCanvas` 创建条件，又被 `CampaignMarks.eligible(world)` 的 `not world.skirmish` 拦截；`scripts/warzone/battle_runtime.gd` 的 `minimap_markers()` 仅画了一个旧单点红标。
- **实际改动**：
  - `scripts/world/battle.gd`：在 `CampaignObjectiveCanvas` 创建条件加入 `or preload("res://scripts/warzone/rules.gd").active()`，使战区战场自动拥有位于迷雾之上的每帧实时红标绘制层，且防线编辑模式（`editor_active()`）与普通遭遇战不受影响。
  - `scripts/ui/campaign_objective_marks.gd`：`eligible(world)` 与 `marks(world, radar)` 原生支持 `WarzoneRules.active()`，新增 `warzone_enemies(world)`——为场上全部存活且未装载的敌方单位返回 `entry(u.position, "消灭" + uname, u, Color.TOMATO)`，为存活敌方建筑返回 `entry(b.position, "摧毁" + bname, b, Color.TOMATO)`（`warzone_target == "enemy_hq"` 时追加 `（总司令部）`）。
  - `scripts/warzone/battle_runtime.gd`：从 `minimap_markers()` 移除 `assault` 分支旧的单点敌军/防塔/总司令部红标，避免小地图双层菱形重影，保留 `evacuate` 绿色撤离区与 `defend_bridge` 蓝色我方前线指挥所。
  - `tests/warzone_enemy_marks_regression.gd/.tscn`（新增）：20 项无头隔离回归测试。
- **验证范围**：Godot 4.7.2 无头隔离存档运行 `tests/warzone_enemy_marks_regression.tscn` 取得 **20/20 通过、0 失败、退出码 0、stderr 0 字节**（覆盖 `army_only` 纯野战 5 敌 1:1 标记/移动投影实时更新/击杀即时移除/结战清空、`fortress` 要塞 3 建筑 + 7 守军全标、`hq` 总司令部 7 单位 + 8 建筑及总司令部标签与小地图零重影、`evacuate` 绿撤离区 + 5 敌红标共存、普通遭遇战隔离），复测 `tests/warzone_enemy_army_only_regression.tscn` 取得 **21/21 通过、退出码 0、stderr 0 字节**，并通过 `launch_game.ps1 -PrepareOnly`（6/6 导入 + 4/4 启动核对全绿）；有头实机窗口下多敌同屏红菱形视觉观感待玩家试玩确认。

## 矿区独立建造矿场额外加矿（同日十四次迭代）

- **查实机制**：
  1. 此前 `rules.gd:compute_income()` 中 `mine` / `wild_mine` 节点不产生领地税收且受 `manager.gd:can_build_facility()` 限制必须先展开 MCV 才可建造精炼厂，且普通基地精炼厂需造采矿车方产生收入（既有回归 `warzone_slg_regression` 验证非矿区基地无矿车时 `mining_funds == 0`）。
  2. 为在不破坏既有采矿车铁律与测试的前提下满足“SLG 矿区可建造矿场额外加矿，且矿场也是 MCV 附近矿区就行”，采用独立的节点字段 `mine_refineries`（默认 0，向后兼容旧档），并复用与 MCV 布防同源的 `Rules.mcv_defense_range()` 辐射半径（默认 1 跳，科技树可扩展至 2~3 跳），允许总指挥部或已展开 MCV 基地附近（含本点与相邻 1 跳）的己方连通矿区直接建造矿场。
- **实际改动**：
  - `scripts/warzone/world_map.gd`：新增 `MINE_REFINERY_COST = 320`、`MINE_REFINERY_INCOME = 180`、`WILD_MINE_REFINERY_EXTRA = 40`、`MINE_REFINERY_MAX = 2` 及 `mine_refinery_income()`，同步更新矿区/野矿描述文案。
  - `scripts/warzone/rules.gd`：新增 `MINE_REF_TAG`、`node_mine_refineries()`、`mine_refinery_cost()`、`node_mine_refinery_income()` 及 `mcv_mine_coverage_check()`（复用 `mcv_defense_range()` 与 `nearest_base_hops()`，精准区分超距与附近未展开机动 MCV）；在 `compute_income()` 中汇总连通矿区矿场收益 `mine_refinery_funds`（可叠加 `ore_purifier` +30% 与基地采矿车 `harvester_mining_funds`）并入总 `mining_funds`；在 `preview_auto_resolve()` 中同步战前简报矿场说明。
  - `scripts/warzone/tech_tree.gd`：同步 `ind_tech_reach` 与 `ind_mcv_cap` 文案，明确 `mcv_range_bonus` 同时扩大 MCV 布防与矿区矿场建造覆盖范围。
  - `scripts/warzone/manager.gd`：节点初始化写入 `mine_refineries: 0`，新增 `can_build_mine_refinery()`（含 `Rules.mcv_mine_coverage_check()` 校验）与 `build_mine_refinery()`，在 `prepare_battle_request()` / `launch_defense_editor()` 注入 `mine_refineries`，在 `settle_rts_battle()` 按 `MINE_REF_TAG` 精确回写战损并在节点失守/遭偷袭时清零，在回合结算日志注明矿区矿场额外加矿。
  - `scripts/warzone/battle_runtime.gd` & `scripts/warzone/defense_editor_runtime.gd`：在防守战、基地战及实景布防编辑器中按统一偏移 `[(-150, 290), (40, 290)]` 真实投影盟/苏精炼厂并标记 `Rules.MINE_REF_TAG`（绝不白送免费矿车）。
  - `scripts/warzone/screen.gd` & `scripts/warzone/map_3d_stage.gd` & `scripts/warzone/map_canvas.gd`：在己方矿区悬浮栏新增带货币图标/名称/数量的 `MineRefineryBtn`（满建切禁用「矿场已满」，超距/未展开 MCV 自动置灰并给出指引），基地建设弹窗同步提供 `FacilityMineRefineryBtn`，顶栏财政提示展示矿场与矿车分项明细，3D 沙盘立起对应精炼厂模型与金色矿脉光环，2D 标牌显示 `矿场x/2(+$Y)`，且仅对 MCV 覆盖范围内的未建矿区显示 `可建矿场`。
  - `tests/warzone_mine_refinery_regression.gd/.tscn`（新增）：44 项端到端无头隔离回归测试。
- **验证范围**：Godot 4.7.2 无头隔离存档通过 `tests/warzone_mine_refinery_regression.tscn` **44/44 通过、0 失败、退出码 0、stderr 0 字节**（含 1 跳近基地建矿场、远端荒野矿脉超距拦截、附近未展开 MCV 提醒、相邻 1 跳展开 MCV 即刻放行建矿场与完整 RTS/布防投影回写），复测 `tests/warzone_defense_map_placement_regression.tscn` **30/30 通过、退出码 0、stderr 0 字节**，并通过 `launch_game.ps1 -PrepareOnly`（6/6 导入 + 4/4 启动核对全绿）；有头实机窗口下的矿区 3D 模型观感、标牌布局与长局经济平衡待玩家试玩确认。




