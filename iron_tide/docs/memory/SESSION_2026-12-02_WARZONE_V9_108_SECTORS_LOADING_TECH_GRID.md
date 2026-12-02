# 会话交接：单机 SLG《铁潮：战区指挥》V9 · 108 战区超大大陆 + 进入 SLG 全息加载界面（零二次加载）+ 保留斜视角全息台回归方案 A 科技感多格走格子（2026-12-02）

## 1. 背景与核心目标

响应用户实机反馈的三项核心诉求：
1. **进入 SLG 要有统一加载界面，消除小地块二次加载**：此前进入 SLG 直接显示界面，首次点进任一小地块仍须现场实例化 `battle.tscn` 并加载地形/素材（耗时约 `1.4s`），且旧热驻留池上限仅 3 个；
2. **走格子回归最初带科技感的版本，同时保留 2.5D 斜视角全息台子**：在保留斜视角 2:1 等距科技沙盘台底座与全息舰桥雷达动态背景 Shader 的前提下，将走格子视觉与交互拉回最初高对比的方案 A 科技全息风格（科技经纬微网格、多步 BFS 可达格发光高亮与步数标牌、悬停/拖拽逐格发光科技道路与定向流动能量光粒、方案 A 多格流光行军弧与四角精密光学取景框）；
3. **地图扩容至 ≥100 块可走格子**：从旧 `6×4 = 24` 格大幅扩容至 **`12×9 = 108` 块可走格子战区**。

## 2. 实际改动文件与查实机制

- [grand_world_map.gd](../../scripts/warzone/grand_world_map.gd)：
  - 扩容至 **`12×9 = 108` 块战区**，覆盖 5 大自然剧场地带（极北霜原 `SNOW` + 高科月面 `LUNAR`、中北翠林河谷 `TEMPERATE`、中央决战走廊→东岸工业重镇 `URBAN/NEWURBAN`、中南群岛海峡、南域荒漠矿带 `DESERT`），108 格均具独立不重复中文地名，复用 33 套已核验原版红警 1v1 / 2v2 / 3方 / 4方零售地图（含 46 块多人战区），全部通过 `SkirmishHouses.valid()` 合法性校验；
  - 首发总指挥部迁至西岸中轴 `s_0_4`（「霜港总指挥部」），终极总司令部位于东岸腹地 `s_11_4`（「铁幕战区司令部」）；新增 `unique_map_ids()` 与 `preview_path_for_map()` 供 108 格零冗余共享 33 张高清预览图。
- [grand_world_state.gd](../../scripts/warzone/grand_world_state.gd)：
  - 升级 `SAVE_VERSION = 4`、`MAX_TURNS = 90`，升级 6 级指挥官军衔晋升阈值（`1/3/8/18/36/64`）与 108 格敌军前沿/黑幕突袭容量（最多 3 路并行预警），`load_state()` 增加 108 格结构完整性核验避免旧 24 格档错位；
  - 新增 `reachable_sectors_for_army()` 多步 BFS 可达格与最短安全走格路径计算，`move_army_to_sector()` 返回完整走格序列 `path`。
- [grand_world_host.gd](../../scripts/warzone/grand_world_host.gd) & [grand_sector_runtime.gd](../../scripts/warzone/grand_sector_runtime.gd)：
  - 新增顶层全息加载层 **`GrandLoadingOverlay`**（`CanvasLayer layer=90`，含进度条、百分比与阶段明细），进入 SLG 时按 4 阶段分帧一次性预热：`battle.tscn` 模板 → 全部 33 套原版预览图与 19 项共享战斗特效池 → 全量 `NativeMaps.data()` 地形寻路格网与前线地形/桥梁贴图 → **直接将当前已探索核心战区（含新开局选完阵营后的首发「霜港总指挥部」）静默无闪屏预实例化进热驻留池 `_hot_sectors`**；
  - 扩大热驻留池上限 **`MAX_HOT_SECTORS` 从 `3 → 12`**，地形贴图缓存池扩至 24 套；新增空闲帧后台静默热预热队列 `_hot_prewarm_queue`，玩家浏览沙盘/探索新地块时自动在后台静默预热已探索小地块（同步同一帧 `hot_suspend()` + 恢复 `camp` BGM 与 `BattleClock.leave_battle()`，零闪屏零切歌），消除进入小地块的二次加载；
  - `grand_sector_runtime.gd` 在 `hot_resume()` 同步刷新顶栏空降 MCV 与敌军突袭提示，修复热驻留淘汰后 `BattleScreen._exit_tree()` 误切音乐的隐患。
- [grand_world_canvas.gd](../../scripts/warzone/grand_world_canvas.gd) & [grand_sector_minimap.gd](../../scripts/warzone/grand_sector_minimap.gd)：
  - 保留 2.5D 斜视角全息科技沙盘台底座与 `warzone_holo_backdrop.gdshader` 360° 雷达动态背景，在台面上叠加方案 A 风格科技经纬微网格，预览图切换为按 `map_id` 共享缓存；
  - 回归科技感多格走格子：选中编队时按 BFS 全量点亮所有可达格子的科技全息边框、半透光膜、四角光点与步数胶囊（`⚡ 1格`/`? 探1格`/`⚔ 1格`）；悬停/拖拽至任意可达格时沿最短多格路径绘制发光科技道床、沿路定向高速流动能量光粒与途经跳点菱环，同时保留方案 A 立体抛物线流光弧 + 白色流星光头 + 落点双层冲击环 + 选中战区四角精密光学取景角标；
  - 在画布右上角新增 **`12×9` 108 格全图战略雷达小地图**（支持点击/拖拽瞬间飞镜至百格大陆任意角落，实时标注黑幕/己方/敌方/交战/总司令部/我方编队脉冲点与视口框）。
- [warzone_sector_transition.gdshader](../../shaders/warzone_sector_transition.gdshader)（新增）& [grand_world_host.gd](../../scripts/warzone/grand_world_host.gd)：新增顶层 `GrandTransitionLayer`（`layer=85`）双段墙钟驱动径向光学渐晕与镜头缩放过渡（进图 `0.21s` 沙盘推近合拢 → 无痕切换热驻留战区 → `0.25s` 战场落焦显影；退图 `0.18s` 战场微拉远合拢 → 无痕挂起 → `0.24s` 沙盘回拉显影），彻底消除进出小地图硬切唐突感。
- [grand_world_canvas.gd](../../scripts/warzone/grand_world_canvas.gd) & [grand_sector_minimap.gd](../../scripts/warzone/grand_sector_minimap.gd)：右上角 108 格战略雷达小地图升级为默认柔和半透融入（`_radar_alpha = 0.50`）+ 鼠标悬停/拖拽丝滑渐显（`0.98`）、4 层边缘渐隐柔光晕、14 段垂直渐变底板与四角科技 L 角标；右侧 `4×3` 交互式小地图同步补齐四边内羽化渐变暗角。
- **4 类实机 Bug 专项根治（同日追加）**：
  - **派遣生效时机**（`grand_world_state.gd`、`grand_sector_runtime.gd`、`grand_world_host.gd`）：新增 `pending_departed_units` / `queue_sector_departures()` / `apply_pending_departures()`，调兵或分流派离时立即从出发地无损快照与热驻留战场同步撤离（保留采矿车、首次冷建清掉遭遇战白送非矿车兵力并移除默认 4×3 幽灵单位图标），实测全军派离霜港后本地战斗单位当场 `8 → 0`。
  - **原子分流、每回合分流次数上限与合编**（`grand_world_state.gd`、`grand_world_host.gd`、`grand_world_canvas.gd`）：分流面板严格绑定单队兵种上限（多队提供切换与「🔗 合编」）；新增每回合分流次数上限（`BASE_SPLITS_PER_TURN = 2`，准将 ≥18 区升至 3 次、铁潮元帅 ≥64 区升至 4 次，`splits_used_this_turn` 兼容旧档且 `end_turn()` 自动归零，带 `target_sid` 预检 `reachable_sectors_for_army` 防超步数白耗），右侧分流面板直显 `本轮余 X/Y 次` 并在用尽后自动置灰按钮且拦截进瞄准态；点分流先入暖金瞄准态不提前拆碎，右键/Esc 取消零碎片，点击目标格一步原子按兵种均匀拆分+跨格派遣+本地扣除。
  - **来回放大缩小防穿透**（`battle.gd`、`grand_sector_runtime.gd`、`grand_world_canvas.gd`、`grand_world_host.gd`）：修复 `zoom_camera()` 漏同步 `view_zoom`；过渡期 `input_locked` 锁输入，进图设 `450ms` 防穿透冷却、退图设 `650ms` 退场冷却，小地图快速滚至 `0.48` 触底先挡停 `180ms` 再下滚才退回。
  - **打小地图势力表与退出**（`grand_sector_runtime.gd`、`hud.gd`）：热驻留实例保存 `_saved_skirmish_config`，`hot_resume()` 恢复专属 `BattleRequest.house_teams` 彻底消除 1v1 与多人图切换串台；`hud.gd:_leave()` 在 `grand_sector_mode` 下安全调用 `request_exit_to_world()` 退回大世界；补齐已解放战区停 AI 与我军全灭败北提示。
- **深度暗雷复查与炫酷玩法再升级（第四轮）**：
  - **4 处暗雷 Bug 彻底清零**（`grand_sector_runtime.gd`、`grand_world_state.gd`、`grand_world_host.gd`）：
    1. 修复热驻留淘汰后带快照冷读重载 `has_snap == true` 分支漏刷 `pending_injected_units` 增援的问题；
    2. 修复 `apply_sector_exit_snapshot()` 战区全灭沦陷时未同步重置 `liberated = false` 与 `superweapon_hp_ratio = 1.0` 的幽灵状态；
    3. 新增 `_ensure_valid_selected_army()` 兜底修复退图或突袭战损后 `selected_army_id` 悬空问题；
    4. 拓宽小地图顶栏 `GrandSectorTopBar` 至 `[-410, 410]` 防长文案裁切退出按钮，且闪电突袭胜利后通过 `_evict_hot_sector()` 清理旧敌军热驻留缓存。
  - **2×2 战略超武矩阵 + 大世界闪电突袭快攻 + 邻接补给链连携 + 电影级特效**（`grand_world_state.gd`、`grand_world_canvas.gd`、`grand_world_host.gd`、`grand_sector_runtime.gd`）：
    - **🌀 超时空跃迁（`2⚡`）**：进入 `chrono_mode` 瞄准任意已探索战区（电青蓝全图高亮+高频量子折射连线，右键/Esc 取消），跨 108 格瞬移编队不耗移动格并即时同步扣除出发地热驻留单位，触发电青蓝双旋涡+高频雷弧电影特效；
    - **⚡ 闪电风暴 / ☢ 战术核弹（`3⚡`）**：按盟/苏阵营切换终极超武，将目标敌区 `superweapon_hp_ratio` 直压至 `0.35` 并直接粉碎该区 `preparing` 敌袭预警，分别触发暗紫积雨云 6 道锯齿落雷与核弹俯冲+白金核闪光+蘑菇云柱+3 层赤橙热浪冲击波；
    - **⚔ 闪电突袭快攻**：右侧实时预演胜率与战力对比，大地图发射 8 发双向曳光炮弹+连续爆炸火球直接结算，大捷立刻解放发赏金、弹 3 选 1 奖励并触发翠绿→暖金全息解放脉冲波，激战削敌 35% 并回写战损；
    - **🔗 邻接补给链连携**：四邻每多 1 座已解放己方战区产矿 `+10%`（最高 `+40%`），接入经济明细与右侧战区抬头展示。
- **彻底移除右侧大块侧栏 + 回归最初「真 3D 透视接斜不规则区块大沙盘」（第五轮）**：
  - [grand_world_3d_stage.gd](../../scripts/warzone/grand_world_3d_stage.gd)（新增）：新建原生 3D 透视战略沙盘舞台（`Camera3D` `fov=42°` / `pitch=50°`），构建深海蓝海面、宏大大陆板块、9 块错落旋转的不规则高原台地、6 条斜切交错的发光浅蓝立体大河水系、3D 多峰雪顶山脉、108 处 3D 立体深灰黑战争迷雾云柱、已探索战区 3D 发光节点圆台/微缩基地体块与旋转选中金环；提供确定性有机错落坐标 `sector_xz()`、Voronoi 不规则区块最近邻拾取 `nearest_sector_at_xz()` 与带数学解析兜底的 3D 透视投影/射线反投影。
  - [grand_world_canvas.gd](../../scripts/warzone/grand_world_canvas.gd)：挂载 `SubViewportContainer (show_behind_parent=true)` → `SubViewport` → `GrandWorld3DStage`，彻底移除发糊的 2D 小地图缩略方砖与 6px 粗橙/粗蓝菱形方格子框，顶层仅绘制清爽翠绿安全斜公路、赤红带箭头进攻路（公路中点标 `可进攻`/`跨N格行军`）、呼吸靶环、零重叠横排红蓝兵牌胶囊（同格激战自动左右错开）、方案 A 流光弧、电影超武特效与右上角 108 格战略雷达。
  - [grand_world_host.gd](../../scripts/warzone/grand_world_host.gd) & [grand_sector_minimap.gd](../../scripts/warzone/grand_sector_minimap.gd)：彻底移除右侧 372px 大块 `GrandSidePanel`，大地图 `world_canvas` 100% 满屏（`offset_right = 0`）；升级为最初满屏经典骨架：全宽极简顶栏 `GrandTopHUD`（新增 `聚焦前线`）+ 左上角紧凑半透 `GrandPowersPanel`（「战略指令 ⚡」竖排 5 枚超武与空降 MCV）+ 右上角 108 格战略雷达 + 贴近选中战区自动避让的细长悬浮操作条 `GrandSectorActionBar` + 底部全宽 116px 低矮指挥坞 `GrandBottomDock`（左区机动编队卡 + `下一可动(Tab)`，中区 `136×90` 迷你交互小图 `GrandSectorMiniMap` 与红警兵种 Cameo 横排卡片带点 `+/-` 选分流，右区方正 `GrandEndTurnBtn` 及正上方紧凑副官提示条 `GrandAdvisorBar`）。
- **真 3D 透视「不规则大陆 + 偏大独立不相连 1:1 方形原版地图预览块（节点圆盘变方块）+ 边到边不规则交错公路网」（第六轮，经交互式 SVG 预览拍板）**：
  - [warzone_v9_detached_square_nodes_preview.svg](../../docs/design/warzone_v9_detached_square_nodes_preview.svg)：先出交互式 SVG 预览图经用户选定「偏大」档后精准落盘。
  - [grand_world_3d_stage.gd](../../scripts/warzone/grand_world_3d_stage.gd)：保留深海平面、9 块错落旋转不规则高原台地、6 条斜切发光浅蓝立体大河、避让独立方块的 3D 多峰雪顶山脉与未探索 3D 立体黑雾云团；采用宽敞节点格距（`CELL_X=16.5`, `CELL_Z=14.5`）与 `±0.15` 格确定性有机不规则偏移，将全部 108 个战区节点脚下原「圆盘」替换为彼此独立不相连的「偏大」1:1 方形 3D 沙盘预览块（`7.80×7.80×0.28` 归属微光厚底座 `TileBase` + 顶面 `7.26×7.26` 原版红警高清方形实景预览板 `TilePlane`，按 `(map_id, visible_now)` 共享缓存最多 `33×2` 份 `SHADING_MODE_UNSHADED` + `TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC` 材质，斜视锐利不拉伸），全图实测最小相邻节点中心距 `10.52 > 7.80`（100% 互不相连、零贴边零重叠），并配 4 条细棱组成的 3D 亮金选中方框 `_select_frame`。
  - [grand_world_canvas.gd](../../scripts/warzone/grand_world_canvas.gd)：同步刷新原版方形预览贴图到 `stage_3d`；新增 `_sector_square_pts()` 精确投影每块独立方形预览块顶面四角，新增 `_road_edge_screen_pair()` 将翠绿安全公路、赤红带箭头进攻路及黑幕探测虚线精准起止于独立方形块外边框（绝不横穿划破中央地图预览）；生产覆盖圈淡青细框、可达格与超时空跃迁 L 形四角光学角标均贴合独立方块外缘；战区铭牌紧挂于方块底边外侧、红蓝兵牌分置方块顶边外侧左右错开防重叠，完整呈现原版红警方形地图预览。
- **选中分队悬浮 Unit 图标弹浮 + 外框四方位闪烁拉线提示 + 可自由拉长/拉短实时战术拉线（第七轮）**：
  - [grand_world_canvas.gd](../../scripts/warzone/grand_world_canvas.gd)：
    - 新增 `_draw_selected_army_floating_unit()` 与弹性上浮动画 `_sel_float_t`（`ease_out_back` + 柔和悬停呼吸 + 接地全息底座环与梯形投影光束）：任意入口选中分队后，正上方立刻弹浮起正版红警主力 Unit Cameo 大图标卡片（带数量金标、分队简称、行动力光珠与双层闪烁发光外框），未选中分队保持紧凑小兵牌避免重影；
    - 外框北/南/西/东四方位外侧绘制周期闪烁与外推律动的 4 向拉线箭头与边槽手柄（`_selected_dir_handles`，按邻接格类型区分绿/红橙/电青/分流暖金，拉线时自动高亮主拉方向），且 4 个方位手柄与悬浮卡片本体全部作为最高优先起手热区（`_army_at()`）；
    - 新增 `_update_drag_path_to_pos()` 并全面重构 `_draw_drag_flow_arc()`，把旧版固定吸附格子中心的拖线升级为**可自由拉长/拉短的实时伸缩战术拉线**：起点从悬浮卡片面向拖拽方向的边缘发光发射口伸出，支持一格格拉长追加路径、往回拉短逐格回退缩短路径、缩回悬浮外框内无损取消不扣 AP，末端自由伸缩光束随长度实时增减测距光点刻度与方向准星，超出行动力上限时自动切换为红橙闪烁警示虚线提示「往回拉短」；`split_target_mode` 分流瞄准线同步接入自由拉长拉短；修复 `_drag_path: Array[String]` 强类型赋值零脚本报错。
- **修复 V9 SLG 战区小地图与战场缺少战役同款红色目标标记点，并新增顶栏一键定位残敌按钮（第八轮）**：
  - [battle.gd](../../scripts/world/battle.gd) & [campaign_objective_marks.gd](../../scripts/ui/campaign_objective_marks.gd)：
    - `battle.gd` 创建 `CampaignObjectiveCanvas`（`layer=1`，位于世界与战争迷雾之上）的条件补齐 `GrandSectorRuntime.is_active()`；
    - `campaign_objective_marks.gd` 的 `eligible()` 与 `marks()` 补齐 `world.grand_sector_mode` 放行，并在 `warzone_enemies()` 按与 `GrandSectorRuntime._is_hostile_side()` 一致的敌对势力判定覆盖 1v1 与多人战区（2v2/3方/4方）全部敌对建筑与单位（战场主画面与右侧小地图均在迷雾之上同步显示 `Color.TOMATO` 红色菱形，击杀/摧毁即时消失、清零解放后归零，普通遭遇战保持零影响）。
  - [grand_sector_runtime.gd](../../scripts/warzone/grand_sector_runtime.gd)：
    - 顶栏 `GrandSectorTopBar` 新增紧凑 **「🎯 残敌×N」** 按钮（`GrandSectorLocateEnemyBtn`，仅场上存在存活敌对目标时显示、清零后自动隐藏），点击调用 `focus_next_enemy()` 轮询将镜头聚焦到残余敌方建筑或单位并在小地图触发雷达红环闪烁；热驻留挂起时由 `_suspend_tree_nodes()` 自动隐藏 `CampaignObjectiveCanvas` 杜绝残留透屏，热恢复时同步刷新红标与残敌计数。
- **取消 SLG 自动白送英雄，改为肉鸽风「大世界地图事件招募英雄 + 10 种地图事件牌 + 16 张战术 Buff 牌（大世界/RTS 双端实时生效）」（第九轮）**：
  - [academy.gd](../../scripts/rules/academy.gd)、[hero_reinforcements.gd](../../scripts/rules/hero_reinforcements.gd)、[pair6_reinforcements.gd](../../scripts/rules/pair6_reinforcements.gd)：`Academy.eligible()` 与全系遭遇战英雄自动增援入口统一排除 `world.grand_sector_mode`，彻底杜绝 SLG 战区内自动白刷/自动晋升任何英雄；同时为 `Academy.promote()` 增加 `force_grand_hero` 显式通道供地图事件招募入队的英雄在战区内激活完整军校皮肤/技能/光环。
  - [grand_cards.gd](../../scripts/warzone/grand_cards.gd)（新增）& [grand_world_state.gd](../../scripts/warzone/grand_world_state.gd)：
    - 在 108 格大陆确定性撒点 34 处地图卡牌节点：6 处当前阵营传奇英雄招募点（盟军北辰/守望者/引片/谭雅/游隼/钨锋；苏军铁脊/炉火/老秤/鲍里斯/雷铸/燃芯，首发霜港东邻 `s_1_4` 首回合即遇第 1 位英雄）、14 处「🃏 地图事件牌」（10 种风险/收益 2~3 选 1 事件）与 14 处「✨ 战术 Buff 牌」（16 张分普通/稀有/史诗/传说 4 档，支持叠加，涵盖 RTS 攻/血/速/射速/射程/开场护盾回满/新兵老兵星级/先手炮击/前沿拨款/英雄指挥光环与大世界行动力/覆盖范围/分流上限/矿产/能量/闪电突袭加成）；
    - 解放战区 3 选 1 空投池新增「✨ 抽取战术 Buff 牌（3选1）」选项；编队踏入/跃迁至卡牌战区自动触发或可通过悬浮条主动翻开，英雄随编队无损跨战区持久保留，阵亡记入 `wounded_heroes` 可通过医疗事件救回。
  - [grand_sector_runtime.gd](../../scripts/warzone/grand_sector_runtime.gd)：仅对带 `hero` 标记的已招募英雄显式晋升；进图/热恢复/范围直造及场内自造单位均自动按签名无重复叠加 SLG 战术 Buff 牌（含 `expedition_shield` 护盾与首次进敌区焦土先手轰击）；退图快照完整写回 `hero` 标记。
  - [grand_world_canvas.gd](../../scripts/warzone/grand_world_canvas.gd) & [grand_world_host.gd](../../scripts/warzone/grand_world_host.gd)：大地图已探索区与相邻黑幕边缘绘制 `⭐英雄` / `✨Buff牌` / `🃏地图事件` 发光角标；顶栏新增「🃏 卡组(Buff×N · ⭐M)」按钮与 `GrandDeckModal` 总览弹窗；新增肉鸽风 `GrandHeroRecruitModal`（配 `HeroPortraits` 电影级英雄头像）、`GrandBuffDraftModal`（3 选 1 竖卡）与 `GrandMapEventModal` 三套卡牌弹窗。
- [warzone_grand_world_regression.gd](../../tests/warzone_grand_world_regression.gd) & [warzone_v7_macro_regression.gd](../../tests/warzone_v7_macro_regression.gd)：全面升级适配 108 格、真 3D 不规则大陆 + 偏大独立不相连 1:1 方形原版地图预览块（全图最小相邻距 `10.52 > 7.80` 校验）+ 边到边不规则交错公路网、选中分队悬浮 Unit 图标弹浮、外框四方位闪烁拉线手柄与可拉长/拉短/回退缩短/缩回取消战术拉线（第 19 组）、V9 多人战区战场/小地图全敌红标与「🎯 残敌」一键定位/清零隐藏/热驻留挂起不透屏、取消 SLG 自动送英雄 + 地图事件招募英雄 + 地图事件牌 + 3 选 1 战术 Buff 牌 + 卡组总览 + RTS 英雄显式晋升/护盾 Buff 生效与退图无损保留（第 20 组）及全部 V9 玩法断言。

## 3. 验证结果与未验证范围

- **Godot 4.7.2 无头隔离存档实测（均 0 失败、0 脚本/着色器报错、退出码 0）**：
  - [warzone_grand_world_regression.tscn](../../tests/warzone_grand_world_regression.tscn)：**92 / 92 PASS**（含军校造满 50 次且建战车厂自动刷出英雄=0、大世界地图事件招募北辰 `MTNK`、地图事件牌与 3 选 1 战术 Buff 牌、顶栏卡组总览弹窗，以及带招募英雄+Buff 牌进图显式晋升+护盾生效+退图 100% 无损保留全链路实测）；
  - [warzone_enemy_marks_regression.tscn](../../tests/warzone_enemy_marks_regression.tscn)：**20 / 20 PASS**（含普通遭遇战零误伤隔离验证）；
    - 实测 108/108 独立中文地名、33 套原版地图数据/预览图共享零冗余、46 块多人战区 100% 通过 `SkirmishHouses.valid()`；
    - 实测进入 SLG 自动弹出 `GrandLoadingOverlay` 一次性预热完毕，开局部署直接将首发「霜港总指挥部 (`s_0_4`)」预建进热驻留池；
    - 实测全军派离霜港后本地战斗单位当场 `8 → 0`（仅留矿车）、原子分流取消零碎片、1v1 与 4 人热驻留切换势力表零串台且 HUD 退出安全回大世界；
    - 实测超时空跃迁（`2⚡`）跨图瞬移与双旋涡雷弧特效、阵营终极超武（`3⚡`）直削至 `35%` 并清零 `preparing` 敌袭预警、闪电突袭快攻大捷解放并触发曳光炮火+解放脉冲波、邻接补给链 `+10%` 收益、战区沦陷重置及热驻留淘汰后冷读重载仍刷出 2 辆待注入 `MTNK`。
  - [warzone_v7_macro_regression.tscn](../../tests/warzone_v7_macro_regression.tscn)：**34 / 34 PASS**（含 `SAVE_VERSION = 4` 108 格存档冷读一致性）。
  - [main_menu_ui_regression.tscn](../../tests/main_menu_ui_regression.tscn)：**70 / 70 PASS**。
- **待有头实机试玩确认范围**：真 3D 透视 50° 俯仰下 1:1 方形原版地图预览贴图的各向异性滤波锐度、底层规整方形地盘叠加不规则交错公路网的实机观感、全息加载界面动画与真实 GPU 进场耗时、右上角雷达小地图跳镜手感、满屏悬浮条避让与底部兵种卡片排版，以及后台空闲帧预热新探索小地块时的丝滑度。
