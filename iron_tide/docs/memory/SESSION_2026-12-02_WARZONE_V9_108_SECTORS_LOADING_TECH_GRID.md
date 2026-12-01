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
  - **原子分流与合编**（`grand_world_state.gd`、`grand_world_host.gd`、`grand_world_canvas.gd`）：分流面板严格绑定单队兵种上限（多队提供切换与「🔗 合编」）；点分流先入暖金瞄准态不提前拆碎，右键/Esc 取消零碎片，点击目标格一步原子按兵种均匀拆分+跨格派遣+本地扣除。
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
- [warzone_grand_world_regression.gd](../../tests/warzone_grand_world_regression.gd) & [warzone_v7_macro_regression.gd](../../tests/warzone_v7_macro_regression.gd)：全面升级适配 108 格、加载界面、全息光学渐变 Shader、原子分流、派遣本地即刻清零、多战区势力表零串台、HUD 安全退出、超时空跃迁、阵营终极超武打断集结、闪电突袭快攻与解放脉冲波、邻接补给链连携、沦陷重置及冷读重载待注入增援落位断言。

## 3. 验证结果与未验证范围

- **Godot 4.7.2 无头隔离存档实测（均 0 失败、0 脚本/着色器报错、退出码 0，合计 170 / 170 PASS）**：
  - [warzone_grand_world_regression.tscn](../../tests/warzone_grand_world_regression.tscn)：**66 / 66 PASS**（覆盖全部 4 类实机 Bug + 4 处暗雷修复 + 全部新超武/快攻/连携玩法，首次进霜港直接命中热驻留 **`81.9 ms`**、二次重进 **`17.4 ms`**）；
    - 实测 108/108 独立中文地名、33 套原版地图数据/预览图共享零冗余、46 块多人战区 100% 通过 `SkirmishHouses.valid()`；
    - 实测进入 SLG 自动弹出 `GrandLoadingOverlay` 一次性预热完毕，开局部署直接将首发「霜港总指挥部 (`s_0_4`)」预建进热驻留池；
    - 实测全军派离霜港后本地战斗单位当场 `8 → 0`（仅留矿车）、原子分流取消零碎片、1v1 与 4 人热驻留切换势力表零串台且 HUD 退出安全回大世界；
    - 实测超时空跃迁（`2⚡`）跨图瞬移与双旋涡雷弧特效、阵营终极超武（`3⚡`）直削至 `35%` 并清零 `preparing` 敌袭预警、闪电突袭快攻大捷解放并触发曳光炮火+解放脉冲波、邻接补给链 `+10%` 收益、战区沦陷重置及热驻留淘汰后冷读重载仍刷出 2 辆待注入 `MTNK`。
  - [warzone_v7_macro_regression.tscn](../../tests/warzone_v7_macro_regression.tscn)：**34 / 34 PASS**（含 `SAVE_VERSION = 4` 108 格存档冷读一致性）。
  - [main_menu_ui_regression.tscn](../../tests/main_menu_ui_regression.tscn)：**70 / 70 PASS**。
- **待有头实机试玩确认范围**：全息加载界面动画与真实 GPU 进场耗时、108 格斜视角科技沙盘的缩放/平移与右上角雷达小地图跳镜手感、超时空跃迁/闪电风暴/战术核弹/闪电突袭/解放脉冲波的真实画面表现力、多格科技发光道路与方案 A 流光弧实机观感，以及后台空闲帧预热新探索小地块时的丝滑度。
