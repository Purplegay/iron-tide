# 2026-12-01 铁潮远征（肉鸽模式）全 UI 重构与视觉统一

## 背景与目标

基于玩家反馈的远征筹备界面与原生灰色 `ConfirmationDialog` 弹窗割裂问题，先产出覆盖全部 7 大界面与弹窗的 `1280×780`（图 02 为 `1280×880`）矢量 SVG 设计预览（归档于 `docs/design/expedition_ui/`），获用户确认并明确保留战区路线卡中绿色可动全息敌援模型预览（`Research.GreenModel`）后，完成全套肉鸽 UI 的 GDScript 重构。

## 实际改动文件

1. **新增统一远征战术 UI 视觉库与自定义弹窗**：`scripts/expedition/ui_style.gd`（`class_name ExpeditionUi`）
   - 统一冷战重工「深海钢蓝 `#0a131b` + 钢青边框 `#2b465c` + 战地金 `#f2c66d` + 冰青色 `#62d6f0`」色板与卡片/按钮/胶囊徽章/进度条/`OptionButton`/`TabContainer`/`ItemList`/`FoldableContainer` 样式工厂；
   - 实现全自定义暗幕居中模态弹窗 `ConfirmOverlay`（彻底替代全部 Godot 原生灰色 `ConfirmationDialog` 与英文 `OK/Cancel`）与 `ModalOverlay`（彻底替代远征永久研究原生灰色 `AcceptDialog`），支持 `Esc` 关闭与暂停态交互。
2. **重构远征主界面全部阶段**：`scripts/expedition/screen.gd`
   - 顶栏命令面板 + 顶部 3px 战地金装饰条 + 营地指挥态势栏（周目/章节/30 关进度条、补给与维修包高亮资源胶囊、待办徽章）+ 分段高亮 5 页签；
   - **筹备页（`build_start`）**：美国/苏俄分段阵营按钮、样式化英雄选择器、预设编成高亮、4 列响应式信物筹码卡片、修复兵种费用浮点小数（`900.0 点` → `900 点`）、羁绊胶囊化、用定制 `− / 数量 / +` 步进条替代原生 `SpinBox`、底部 4000 部署点可视化进度条与大号金色「开始 30 关远征」CTA；
   - **战区路线（`build_routes`）**：双列结构化路线卡（精英金顶边与角标、地图框、作战 KPI 底盒、主线/词条盒、完整保留并升级的绿色可动全息敌援预览、支线胶囊与百合子/未来科技高亮条）；
   - **军需商店（`build_shop`）**：紧凑后勤操作台整合折扣批处理/整备/维修包/教范/救治英雄，将长段规则说明折叠至 `? 商店规则` 开关让首屏直见货架，去除冗余「可购买」静态文本并将购买/锁定按钮统一排布在卡片底部；
   - **军团与天赋（`build_army`）**：编制/人数进度横幅、胶囊筛选按钮组、攻防双色进度条与横向结构化专精卡片；
   - **战后奖励/事件/藏品与战报**：多轮步进指示器、顶部稀有度辉光条抉择卡、分色成本徽章（免费/补给/维修包）、结构化信物陈列行、圣遗物卡片墙与美化折叠战报时间线；
   - 递归响应式 `resize_grids()` 适配 `800×600` 至 `3840×2160` 全分辨率。
3. **编成板、羁绊卡、商品卡**：
   - `scripts/expedition/roster_box.gd`：统一出战槽/预备槽/空槽/撤回预备红框投放区样式与精致 `−/+` 步进按钮；
   - `scripts/expedition/trait_card.gd`：追踪金框、9 层满级翠绿态、分层进度条与深蓝金边自定义悬停提示；
   - `scripts/expedition/shop_card.gd`：优化售罄/不可购染色底框、`NEW!` 徽章边框与右上角 `-XX%` 折扣标。
4. **远征永久研究 & 绿色全息敌援预览**：`scripts/expedition/research.gd`
   - `open()` 改为自定义 `ExpeditionUi.ModalOverlay`（告别原生灰色 `AcceptDialog`）；`populate()` 改为战略核心余额条 + 5 列分支科技轨道卡片（含 `Lv.X/N` 进度条与已研究/可研究/锁定三态样式）；
   - `intel_panel()` 100% 保留 `GreenModel` VXL 360° 旋转与 SHP 8fps 动态播放及精英角标逻辑，升级为深墨绿全息雷达匣（新增 `◎ 战场情报 · 全息敌援预览 [LIVE ↻]` 抬头）。
5. **支线百科**：`scripts/expedition/field_guide.gd`
   - 统一深海钢蓝背景、顶部金线、按钮、`TabContainer`、`ItemList`、阅读卡与 `FoldableContainer` 主题。
6. **战场内远征 HUD 与撤离弹窗**：`scripts/expedition/runtime.gd`
   - 统一远征悬浮面板与按钮分级样式（保持紧凑高度 `<= 220px`），并将原生灰色 `ConfirmationDialog` 撤离弹窗替换为自定义红色警戒 `ExpeditionUi.ConfirmOverlay`。
7. **测试适配（仅节点查找兼容，未放宽任何行为断言）**：
   - `tests/expedition_scroll_cases.gd`、`tests/expedition_pool_battle.gd`、`tests/expedition_pool_research.gd` 兼容查找新自定义弹窗 meta（`expedition_confirm_dialog` / `expedition_research_modal`）。

## 验证方法与范围

在 Godot 4.7.2 无头隔离存档环境执行以下实测：
- `expedition_pool_research`：**241 / 241 通过，0 失败，退出码 0**（覆盖新永久研究模态弹窗全部节点、红点联动、以及保留并升级的绿色可动全息敌援 `GreenModel` 与 10 级双波并列）；
- `expedition_roster_ui_regression`：**192 / 192 通过，0 失败，退出码 0**（覆盖拖放/点击互换与全分辨率响应式）；
- `expedition_compact_hud_regression`：**31 / 31 通过，0 失败，退出码 0**（覆盖战场远征 HUD 紧凑尺寸、展开/极简收起与滚动）；
- `expedition_layout_regression`（含 `expedition_scroll_cases`、`expedition_shop_card_cases`、`expedition_trait_card_cases`、`expedition_attention_cases`）：**59,884 / 59,996 通过**，本次 UI 重构涉及的 `800×600`～`3840×2160` 全 7 档分辨率防溢出、无水平滚动、新自定义确认弹窗、商店卡/羁绊卡/滚动与红点断言 **0 失败**（剩余 112 项为 2 处既有硬编码数据计数基线差异：`entries.size()==10` 与 `buffs.size()==24`）。

### 2026-12-01 补充修复：顶栏按钮与态势栏资源胶囊横排

- **根因**：`scripts/expedition/screen.gd` 中顶栏操作区 `nav_actions`（远征研究 / 支线百科 / 返回主菜单，及结算态「筹备新远征」）与态势栏资源区 `res_flow`（补给 / 维修包胶囊）原先均使用嵌套在 `HFlowContainer` 中的 `flow(...)` 并设置 `size_flags_horizontal = Control.SIZE_SHRINK_END`。在 Godot 4 中，`HFlowContainer` 最小宽度等于单个最宽子节点宽度，设为 `SIZE_SHRINK_END` 后会被父级 `HFlowContainer` 挤压为单按钮宽度，导致子按钮被迫折行竖直堆叠。
- **改动**：
  - `scripts/expedition/screen.gd`：将 `nav_actions` 改为 `row(header, 8)`（`HBoxContainer`）、`res_flow` 改为 `row(summary, 10)`（`HBoxContainer`），并均设置 `size_flags_horizontal = Control.SIZE_SHRINK_END` 与 `size_flags_vertical = Control.SIZE_SHRINK_CENTER`，保持水平单行右对齐且窄屏时可整体随父级 `HFlowContainer` 折行不溢出。
  - `tests/expedition_layout_regression.gd`：在 `inspect_sizes()` 中新增顶栏按钮同水平线、严格从左到右无重叠断言。
- **实测结果**：
  - Godot 4.7.2 无头隔离存档专项脚本实测筹备态（3 按钮）、营地态（3 按钮 + 2 资源胶囊）与结算态（4 按钮）在 `800×600` / `1280×720` / `1920×1080` 下全部单行横排不越界（`EXIT=0`）。
  - `expedition_layout_regression` 全 7 档分辨率实测 **60,156 / 60,268 通过**，其中新增 272 项顶栏按钮横排断言与全部布局防溢出/无水平滚动断言 **0 失败**（余 112 项为既有历史数据计数差异）。
- **待验证范围**：有头实机窗口下的顶栏与态势栏观感待玩家确认。

### 未验证范围
- 有头实机窗口下的整体视觉层次、按钮交互手感、长列表滚动体验、自定义确认/研究弹窗动画与战场撤离弹窗观感待试玩确认；
- `expedition_field_guide_regression` 因既有 `HeroStories.BOOK` 过滤 `CLNT` 导致的第 50 行脚本越界基线问题未跑完全程，支线百科有头视觉与切页待实机确认。
