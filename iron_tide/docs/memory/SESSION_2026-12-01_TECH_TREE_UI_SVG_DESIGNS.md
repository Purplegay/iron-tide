# 2026-12-01 · 科技树 UI 优化六版 SVG 设计稿（驻防基地 + 战区战略）

- **交付物（全部为 `1920×1080` 纯矢量、零外链资源 SVG）**：
  - **驻防基地科技树（对应 `scripts/ui/technology_tree.gd` + `scripts/rules/production_technology.gd` + `data/meta.json`）**：
    1. 方案 A（军工战术蓝图树状图）：[docs/design/tech_tree_meta_v1_blueprint.svg](../design/tech_tree_meta_v1_blueprint.svg)
    2. 方案 B（高密度指挥官卡片看板）：[docs/design/tech_tree_meta_v2_board.svg](../design/tech_tree_meta_v2_board.svg)
    3. 方案 C（全屏沉浸式科技星图总览）：[docs/design/tech_tree_meta_v3_immersive.svg](../design/tech_tree_meta_v3_immersive.svg)
  - **战区指挥（SLG）40 节点战区战略科技树（对应 `scripts/warzone/tech_tree.gd` + `scripts/warzone/screen.gd` `_build_tech_tree_popup()`）**：
    4. 方案 A（军工战术蓝图树状图）：[docs/design/tech_tree_warzone_v1_blueprint.svg](../design/tech_tree_warzone_v1_blueprint.svg)
    5. 方案 B（高密度指挥官卡片看板）：[docs/design/tech_tree_warzone_v2_board.svg](../design/tech_tree_warzone_v2_board.svg)
    6. 方案 C（全屏沉浸式 40 节点全景星图）：[docs/design/tech_tree_warzone_v3_immersive.svg](../design/tech_tree_warzone_v3_immersive.svg)
- **修改范围**：仅新增上述 6 个视觉设计稿 SVG 与本设计记录，**未修改运行时代码、场景、存档、`README.md` 或 `docs/CHANGELOG.md`**。
- **核实的真实机制与数据口径**：
  - **驻防基地科技树**：8 大科技组共 36 阶（建筑预约 Lv.1–3 9/18/27 项、单位预约 Lv.1–5 27/36/49/64/81 项、矿场矿车制造 Lv.1–2 独立造车/复数 9 辆、空地并行生产单级、一键维修/自动抢修 Lv.1–2、生产配方/开局自动出兵 Lv.1–2 含「预设开局出兵…」入口且当前扩展对局立即生效、自动战术施放 Auto W 单级、超级武器伤害强化 Lv.1–20 每级 +20% 满级 500% 且含 7 档 AI 难度同步强化）；外观奖励里程碑为累计研究 5 项解锁车辙 **「双脊箭纹」**（`chevron_track`）；全部消耗战略核心（`cores`）。
  - **战区战略科技树**：4 大分支（行军与机动 / 后勤与经济 / 军工与基地 / 实战与情报）× 5 阶（T1–T5）× 2 轨道 = 40 个永久战略节点；严格区分双货币分工（数值型 `stat` 耗军需券 `credits`，性质型 `trait` 耗战略点 `cores`），并高亮「远程生产中继 I」「前沿基地集群」两处生产/MCV 建造范围跃迁节点。
- **验证方法与结果**：
  - PowerShell `[xml]` 严格解析全部 6 个 SVG 全部通过（`viewBox="0 0 1920 1080"`，零语法错误）；
  - 使用隔离配置目录的 Microsoft Edge 无头模式（`--headless=new --window-size=1920,1080`）完成两轮实际渲染截图并逐张人工目检：
    - 第一轮→第二轮修正项：驻防基地方案 A 修正 8 组科技的真实并行干线分叉（移除误导性跨组前置线）、分组标题胶囊上移避让卡片顶边、检视舱预设队列文本避让按钮；驻防基地方案 B 去除 emoji 换矢量菱形标并高亮超武下一可升刻度；驻防基地方案 C 扩充超武内环避免文字贴边并补齐「预设出兵…」连线；战区三版全部改用纯矢量冷灰小锁替代系统彩色锁 emoji，方案 A 改用语义断行修复 `-15%`/`+$2000` 拆字，方案 B 对齐左右轨道表头。
  - **未验证范围**：Godot 运行时动态缩放与实机有头视觉观感。

---

## 二、用户拍板实装记录（一用方案 A + 二用方案 B + 波纹呼吸与阻尼滑动条）

- **实际修改入口**：
  1. [scripts/ui/tech_tree_fx.gd](../../scripts/ui/tech_tree_fx.gd)（新增）：
     - `PulseRippleOverlay`：点击精确坐标双层能量扩散波纹（解锁成功触发翠绿双环跃迁波纹）、选中/可研究态轻柔呼吸光晕、悬浮四角微光括号（无头模式自动关闭 `_process`）。
     - `SmoothScrollDriver`：军工细轨胶囊滑动条皮肤（隐藏原生箭头、随分支主题色联动）+ 鼠标滚轮指数阻尼平滑惯性滚动（外部拖拽或书签代码改写 `scroll_vertical` 时立刻让位同步，不破坏书签定位）。
  2. [scripts/ui/technology_tree.gd](../../scripts/ui/technology_tree.gd)：
     - 落地 **方案 A（军工战术蓝图树状图）**：顶部里程碑进度带 + 左侧「后勤指挥网络」枢纽与概览卡 + 三大分支干线流动脉络 + 8 组纯矢量图标科技卡片 + 右侧指挥检视舱；
     - 完整保留 `cards`、`cosmetic_progress`、`result_label`、`grid`、`OptionButton`、`CheckButton`、`OpeningOrders` 与 `SuperDamage.ai_description()` 契约；
     - 根治实机反馈问题：
       - 将 `_main_split` 由 `HBoxContainer` 改为 `BoxContainer`（消除 `Can't change orientation of HBoxContainer` 报错）并移除孤立临时 `canvas_stack`（消除退出 RID 泄漏）；
       - 清理 `_inspector_tiers_box` 与 `_inspector_levels_box` 时先 `remove_child(c)` 再 `c.queue_free()`，改用等宽 3 列 `GridContainer` 替代 `HFlowContainer`、移除会撑宽截断的 `✓ ` 前缀改为 `normal`/`hover`/`pressed` 三态翠绿高亮，彻底解决 `✓ Lv.20` 挤压截断为 `✓ Lv.2` 及悬停变蓝丢选中态问题；
       - 为超级武器 20 级等高阶科技新增军工细轨 `HSlider`（拖动实时预览、松手落盘防重建打断）+ `－/＋` 逐级微调。
  3. [scripts/warzone/tech_tree_board_widgets.gd](../../scripts/warzone/tech_tree_board_widgets.gd)（新增）+ [scripts/warzone/screen.gd](../../scripts/warzone/screen.gd)：
     - 落地 **方案 B（高密度指挥官卡片看板）**：宽屏自适应弹窗 + 左侧 4 分支矢量图标进度导轨与全局已激活战区加成卡 + 右侧定制左右轨道表头与 T1–T5 双轨高密度卡片矩阵 + 层间垂直发光前置能量导管 `TierConnectorStrip`（带流光呼吸）；
     - 接入 `TechFX.enhance_scroll`（`WarzoneTechTreeScroll` 与左侧加成滚动区）与卡片/按钮波纹呼吸；
     - 修复初版误写 `MetaProgress.warzone_modifiers()` 为真实接口 `MetaProgress.warzone_tech_modifiers()`。
  4. 同步更新仓库根目录 `docs/CHANGELOG.md`（v0.36）与 `README.md` 当前版本摘要。
- **验证方法与结果**：
  - Godot 4.7.2 无头隔离 `APPDATA` 实测：
    - `res://tests/warzone_scroll_bookmarks_regression.tscn`：**23/23 全通过（0 失败）**，验证战区科技树弹窗、4 分支切页、点击研究刷新保持滚动位置、分支独立滚动书签与重建恢复全部正常；
    - `res://scenes/technology.tscn` 25 帧启动校验：**0 ERROR、0 WARNING、EXIT=0**；
    - `res://tests/opening_orders_regression.tscn`：**OPENING_ORDERS failures=0、EXIT=0**；
    - `tech_tree_fx.gd` 与 `tech_tree_board_widgets.gd` `--check-only` 全部 `EXIT=0`；
    - 末轮补完超武 20 级滑条与 3 列 `GridContainer` 修复后复跑 `technology.tscn` 时，因并行工作区 `scripts/world/deja_vu.gd:377` 出现临时类型推断解析错误阻塞 `game_data.gd` 导致整场景未复跑（`warzone_scroll_bookmarks_regression` 在该次中依然 23/23 全通过）。
  - **未验证范围**：有头实机多分辨率窗口排版、波纹呼吸动效观感、阻尼滑动条滚轮手感、超武 20 级滑条拖动体验，以及待 `deja_vu.gd:377` 并行改动收口后对 `technology.tscn` / `opening_orders_regression` / `superweapon_damage_regression` 的全量复跑。

---

## 三、远征养成（`scripts/expedition/research.gd`）三版 SVG 设计稿（待评审）

- **真实数据与痛点核对**：5 大分支共 42 项线性永久研究（军团调度 10 级 / 前线后勤 10 级 / 战场情报 10 级 / 野战生产 10 级 / 折扣采购 2 级，全耗战略核心，费用 100→1000）；旧版 5 等宽竖排导致「折扣采购」第 5 列 80% 空白且缺少全部 5 分支累计出征加成汇总。
- **交付物（全部 `1920×1080` 纯矢量、零外链资源 SVG，未改运行时代码）**：
  1. 方案 A（远征战备蓝图拓扑）：[docs/design/expedition_research_v1_blueprint.svg](../design/expedition_research_v1_blueprint.svg)
  2. 方案 B（远征五轨对称战术看板）：[docs/design/expedition_research_v2_board.svg](../design/expedition_research_v2_board.svg)
  3. 方案 C（远征全息征程路线图）：[docs/design/expedition_research_v3_immersive.svg](../design/expedition_research_v3_immersive.svg)
- **验证范围**：PowerShell `[xml]` 严格解析全过（`viewBox="0 0 1920 1080"`），Edge 无头模式两轮实际渲染截图并人工目检，已修正方案 A 数字断行及底部「战略核心」与研究按钮间距，移除方案 C 顶部与图例重叠的旧费用标尺。

---

## 四、远征养成（方案 C · 远征全息征程路线图）实装记录

- **实际修改入口**：
  1. [scripts/expedition/research_route_widgets.gd](../../scripts/expedition/research_route_widgets.gd)（新增）：`BranchIconWidget`（5 大远征分支纯矢量图标）、`VectorGaugeBar`（零 `ProgressBar` 纯矢量总推进条）、`RouteEnergyRail`（横向征程发光推进能源管，自动连接同行直线与 5×2 跨行折返，已研究段带流动能量光点、前沿可研究段鎏金虚线脉冲，无头自动静音）。
  2. [scripts/expedition/research.gd](../../scripts/expedition/research.gd)：重构 `populate(box)` 为方案 C，同时生效于驻防基地「远征养成」页签与远征大厅「远征司令部 · 永久研究」弹窗：
     - 顶部全息征程总览横幅 + 可用战略核心胶囊 + 纯矢量总推进条（全树零可见 `ProgressBar`）；
     - 4 条横向并行 10 级征程轨道（`army`/`supply`/`intel`/`factory`）：左侧分支铭牌含专属图标、`Lv.X/10`、微刻度与本线实时生效摘要，右侧 `RouteEnergyRail` + 5×2 整齐节点网格（40 颗按钮）；
     - 底部双舱全息浮坞：左舱放置「折扣采购」2 节点便携双徽章（树序索引 40–41，保证 `army[0]` 永远为第 0 按钮且全树精确 42 按钮，同时根治旧版第 5 列 80% 空白），右舱展示悬停/前沿节点实时档案与 6 枚「下次出征累计已生效」战备芯片；
     - 同步接入 `TechFX.attach_fx`（点击精确坐标双层波纹、前沿可研究节点鎏金呼吸光晕、关键质变节点强呼吸）与 `TechFX.enhance_scroll`（外层父级 `ScrollContainer` 军工细轨胶囊与指数阻尼滚轮，同步调用避免 `call_deferred` 悬空对象报错）。
  3. 同步更新仓库根目录 `docs/CHANGELOG.md`（v0.36）与 `README.md` 当前版本摘要。
- **验证方法与实测结果**（Godot 4.7.2 无头隔离 `APPDATA`）：
  - `res://scripts/expedition/research_route_widgets.gd` `--check-only`：`EXIT=0`；
  - `res://scenes/expedition_research.tscn` 启动 25 帧校验：**0 ERROR / EXIT=0**；
  - `res://tests/expedition_pool_research.tscn`：**`POOL_RESEARCH checks=241 failures=0`（EXIT=0）**；
  - `res://tests/expedition_pool_battle.tscn`：**`POOL_BATTLE checks=7 failures=0`（EXIT=0，0 报错）**；
  - `res://tests/meta_screen_layout_regression.tscn`：**`META_SCREEN_LAYOUT_B checks=63 failed=0`（EXIT=0，0 报错）**；
  - `res://tests/opening_orders_regression.tscn`：**`OPENING_ORDERS failures=0`（EXIT=0，0 报错）**。
- **未验证范围**：有头实机多分辨率窗口下 4 条征程能源管流光、点击波纹呼吸、底部浮坞悬停切换体验与阻尼滚动条手感，待玩家进入游戏确认。
