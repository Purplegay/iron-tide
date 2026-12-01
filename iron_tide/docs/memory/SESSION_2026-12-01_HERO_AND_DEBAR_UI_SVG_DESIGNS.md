# 2026-12-01 · 英雄养成侧边栏与全界面“去 Bar 化”三版 SVG 设计稿

- **交付物（全部为 `1920×1080` 纯矢量、零外链资源、零系统 Emoji 的 SVG）**：
  1. **方案 A（左侧基地导航轨 + 英雄侧边栏 + 右侧零滚屏分页工作台）**：[docs/design/hero_progression_v1_command_dock.svg](../design/hero_progression_v1_command_dock.svg)
  2. **方案 B（单行融合顶栏 + 英雄侧边栏 + 2×2 全屏零滚屏战术看板）**：[docs/design/hero_progression_v2_tactical_board.svg](../design/hero_progression_v2_tactical_board.svg)
  3. **方案 C（全界面“去 Bar 化”与全局极细滚动条治理蓝图）**：[docs/design/meta_ui_debar_blueprint_v1.svg](../design/meta_ui_debar_blueprint_v1.svg)
- **修改范围**：仅新增上述 3 份视觉设计稿 SVG 与本设计记录，**未修改运行时代码、场景、存档、`README.md` 或 `docs/CHANGELOG.md`**。
- **核实的现状痛点与代码依据**：
  - **英雄养成单列超长瀑布流（`scripts/ui/hero_progression.gd`）**：整页直接继承 `ScrollContainer`，顶部 2 列 `hero_grid` 排布全部 13 位英雄（`Academy.HEROES`：守望者、炉火、北辰、铁脊、谭雅、鲍里斯、游隼、雷铸、引片、老秤、克林特、阿诺、史泰龙），下方单列垂直串联立绘切换、出场进度、契约面板（`furnace_contract_panel.gd` / `expansion_contract_panel.gd`）、`unit_showcase.gd` 预览、皮肤试穿与说明、`hero_equipment.gd` 继承与独立 W/被动槽、`hero_talent_demo.gd` 演示、保存恢复示意、好感度（上限 200 级）与奖励预览、火力/生命长按训练、列传永久加成、双专属天赋 Lv.0–5 全部逐级展开。选人回顶部与升级拉到底来回折返。
  - **驻防基地顶栏多层横条叠叠乐（`scripts/screens/meta_screen.gd`）**：顶部标题/货币栏 + `HFlowContainer` 9 个大页签（窄屏折行）+ 分隔线；单位养成页再叠加说明筛选栏、尤里锁定紫色横幅、自动装配按钮行、规则说明小字，将真正内容区压扁在底部两道滚动区里。
  - **多处界面窄居中长滚条与粗灰默认滚动条**：
    - `scripts/screens/paint_screen.gd`、`scripts/screens/settings_screen.gd` 均将 `580px` 居中单列塞入全屏 `ScrollContainer`；
    - `scripts/expedition/research.gd` 将 5 分支 × 10 级全部平铺在滚动区；
    - `scripts/autoload/ui_theme.gd` 未定制 `VScrollBar`/`HScrollBar` 样式，`scripts/ui/ui_kit.gd` 的 `make_scroll()` 默认 `horizontal_scroll_mode = SCROLL_MODE_AUTO`，导致深色军工界面遍布粗灰带箭头默认滚动条及意外横向条。
- **验证方法与结果**：
  - PowerShell `[xml]` 严格解析 3 份 SVG 全部通过（`1920×1080`，零语法错误）；
  - 使用隔离配置目录的 Microsoft Edge 无头模式（`--headless=new --window-size=1920,1080`）完成两轮真实渲染截图与逐张人工目检：修正方案 C 象限 1 中 BEFORE 示意滚动条压字问题及 AFTER 规则项右边距贴边问题并复渲确认通过。
- **未验证范围**：Godot 运行时代码重构、多分辨率（1280×720 / 1600×900 / 1920×1080）自适应及现有回归测试适配（待用户选定方案与落地步骤后实施）。

---

## 方案 B 正式落地记录（同日完成）

- **实际修改文件**：
  - [scripts/autoload/ui_theme.gd](../../scripts/autoload/ui_theme.gd)：全局定制 `VScrollBar` / `HScrollBar` 为 `6px` 战术青半透明圆角滑块、半透明极细底槽，并隐藏上下/左右箭头图标。
  - [scripts/ui/ui_kit.gd](../../scripts/ui/ui_kit.gd)：`make_scroll(allow_horizontal: bool = false)` 默认关闭无意义横向滚动条，保持向下兼容。
  - [scripts/ui/hero_progression.gd](../../scripts/ui/hero_progression.gd)：在保持 `extends ScrollContainer` 及全部对外属性/节点名兼容前提下，重构为方案 B——左侧 `248px` 固定英雄侧边栏（含解锁计数、关键词搜索 `HeroSearchInput`、`全部/可升级/未解锁` 过滤药丸、单列紧凑选中态卡片）+ 右侧 2×2 全屏四象限零主滚看板（`HeroProfileCard`、`HeroTrainingEquipCard`、`HeroTalentsCard`、`HeroContractCard`），内置纯矢量 4px `HeroMiniGauge` 进度槽与双天赋 `Lv.0–N` 阶梯药丸联动 `talent_demo`，`< 960px` 自动回退单列兼容窄屏测试；驻防基地单行合一顶栏（`TopUnifiedBar`）复用既有 `meta_screen.gd` 方案 B 外壳。
  - [scripts/ui/hero_equipment.gd](../../scripts/ui/hero_equipment.gd)：将继承本体改造与英雄独立 W 主动 / 被动槽升级为紧凑卡片化排版，保留 `unit_id`、`inheritance`、`active`/`passive`、`demo_requested` 全部接口。
  - 新增专项回归：[tests/hero_progression_layout_b_regression.gd](../../tests/hero_progression_layout_b_regression.gd) / [tests/hero_progression_layout_b_regression.tscn](../../tests/hero_progression_layout_b_regression.tscn)。
- **无头实机验证结果（Godot 4.7.2 + 独立 `CodexIronTideValidation` 隔离存档）**：
  - `tests/hero_progression_layout_b_regression.tscn`：**36 / 36 通过（0 失败，0 报错）**，覆盖全局 6px 细滚动条、默认禁横滚、1280×720 / 1600×900 / 1920×1080 三分辨率侧边栏 + 2×2 看板外层零主滚屏、搜索与状态过滤、阶梯药丸联动演练、零可见 `ProgressBar` 与 540×900 极窄单列回退；
  - `tests/meta_screen_layout_regression.tscn`：**63 / 63 通过（0 失败，0 报错）**；
  - `tests/hero_talent_cost_regression.tscn`：**245 / 245 通过（0 失败）**；
  - `tests/hero_loadout_regression.tscn`：**115 / 115 通过（0 失败）**；
  - `tests/academy_regression.tscn`：全部英雄页相关断言 0 失败、0 回归（该套件 69 项失败均为既有非英雄页/单位卡池项）。
- **待验证范围**：有头实机窗口下不同分辨率的排版密度、长文本契约与演示交互手感待试玩确认；后续按需可继续推进涂装工房/设置页宽屏化与远征养成折叠优化。

---

## 迭代升级：英雄养成 4 子界面零内嵌滚条 + Step 3（涂装 / 设置 / 远征）全落地

- **用户实机反馈迭代**：针对初版 2×2 看板在单列内仍存在嵌套滚动条（天赋小框滚条套卡片滚条、演示台与「被动 · 龙卫截空」被截半）的问题，重构为 **左固定侧边栏 + 右全高 4 子界面切换**，彻底移除主工作区内所有内嵌 `ScrollContainer`：
  - [scripts/ui/hero_progression.gd](../../scripts/ui/hero_progression.gd)：将英雄抬头与 4 枚子界面切换胶囊（`档案与训练` / `专属天赋` / `技能与装配` / `英雄契约`，同步挂红点）合入单行；双天赋全宽左右平铺不再嵌套滚条，下方演练台完整露出；移除与 `ScrollContainer` `SIZE_EXPAND_FILL` 冲突的手动 `custom_minimum_size.y` 覆写，修复 `1600×900` 虚假 1522px 滚条。
  - [scripts/ui/furnace_contract_panel.gd](../../scripts/ui/furnace_contract_panel.gd)、[scripts/ui/expansion_contract_panel.gd](../../scripts/ui/expansion_contract_panel.gd)、[scripts/ui/hero_equipment.gd](../../scripts/ui/hero_equipment.gd)：两张契约奖励卡与 W/被动独立装配槽在宽屏下自动左右并排双卡、窄屏自动竖排，彻底消除底部奖励卡被切半。
- **Step 3 全界面去 Bar 落地**：
  - [scripts/screens/paint_screen.gd](../../scripts/screens/paint_screen.gd)：宽屏（`≥ 1080px`）升级为「左兵种搜索侧边栏 + 中大号展示舞台 + 右外观槽位区」三栏布局，窄屏（如 900×500 书签回归）自动回退并保持 `workshop` 滚动书签恢复兼容。
  - [scripts/screens/settings_screen.gd](../../scripts/screens/settings_screen.gd)：升级为 `1080px` 宽「操控与节奏 / 画面与声音」双列零滚卡片，1280×720 一屏直达返回按钮。
  - [scripts/expedition/research.gd](../../scripts/expedition/research.gd)：新增纯矢量 `ResearchMiniGauge` 替换 5 处 `ProgressBar`，按已研/下一可研/未解锁分层压缩节点高度，保持全部 42 个按钮与红点契约 100% 不变。
- **最终无头实机验证（Godot 4.7.2 + 独立 `CodexIronTideValidation` 隔离存档）**：
  - `tests/hero_progression_layout_b_regression.tscn`：**46 / 46 通过（0 失败）**（覆盖 0 嵌套 ScrollContainer、1600×900 与 1920×1080 全 4 子界面 0 主滚条且演练台/契约双卡无截断、540×900 极窄单列、远征 42 按钮 0 ProgressBar、涂装 1600×900 三栏并排、设置 1280×720 双列零滚屏）；
  - `tests/meta_screen_layout_regression.tscn`：**63 / 63 通过（0 失败）**；
  - `tests/paint_bookmarks_regression.tscn`：**12 / 12 通过（0 失败）**；
  - `tests/hero_talent_cost_regression.tscn`：**245 / 245 通过（0 失败）**。
- **待验证范围**：有头实机窗口多分辨率观感与交互手感待试玩确认；`hero_loadout_regression` 本轮尾段因工作区并行编辑中的 `battle.gd`/`fog_of_war.gd` 解析报错未复跑（前一轮未并发时已 115/115 通过）。
