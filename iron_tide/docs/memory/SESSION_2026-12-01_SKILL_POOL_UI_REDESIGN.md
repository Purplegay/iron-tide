# 2026-12-01 · 技能抽卡 UI 重构交接记录

## 背景与痛点

随着常规技能卡扩展至 95 张（含扩展包 1/2）、英雄契约扩展至 10 个（20 张英雄专属奖励卡），旧版驻防基地「技能抽卡」页面（`scripts/screens/meta_screen.gd` 内联 `_refresh_pool()`）采用单列垂直瀑布流：
- 顶部常驻堆叠收集进度、货币、常规卡概率长文、英雄契约概率长文、抽卡按钮、纯文本抽卡结果、演示按钮与图例，占据大量首屏高度；
- 技能培养依赖 `OptionButton` 下拉菜单逐个翻找，切换「英雄」分组后直接垂直堆叠全部 10 个超长英雄契约面板；
- 底部将全部常规卡以无筛选、无搜索、无图标的文本流平铺，难以查找、筛选与管理。

## 实际改动

1. **新建独立技能抽卡工作台** [skill_pool_view.gd](../../scripts/ui/skill_pool_view.gd)（`class_name SkillPoolView`）
   - **固定顶部招募指挥条**：左侧展示总收集进度（`PoolCollection`）、兑换碎片/技能券余额、「技能卡演示」入口与可折叠「规则与概率」抽屉（默认收起，点击展开/收起，悬停显示完整概率提示）；右侧固定排布每日免费单抽、单抽、十连抽三枚大号按钮，按规范明确标注“免费”及实际支付资源的图标、名称与数量（纯技能券、纯钻石、技能券+钻石混合支付）。
   - **交互式抽卡结果卡片面板**：抽卡后在顶栏下方展开结果卡片流（`DrawResultPanel`），每张卡/契约以带图标与稀有度边框的芯片展示「新！」、「重复 +N 碎片」或「究极传说」标签；点击任意结果芯片直接定位到对应卡牌详情或英雄契约；支持「收起结果」。
   - **一级分类导航条**：横向分段胶囊切换 `全部常规` / `通用` / `多单位` / `专属` / `已退池`（仅拥有时出现）/ `★ 英雄契约`，附带各自计数与可升级/传说可解锁红点，真正将常规技能库与英雄契约物理分离并按分类过滤列表。
   - **常规技能左右双栏工作台**：
     - 左栏：紧凑两行多维筛选条（关键词搜索框：支持按卡名/兵种/效果实时搜索 + 清除按钮；槽位分段：全部/W主动/被动；品质分段：全部/传说/史诗/稀有/普通；状态下拉：全部/可升级与可解锁/已拥有/未拥有/新内容；排序下拉：默认红点→品质 / 品质 / 等级 / 未拥有优先；匹配计数与一键重置筛选）+ 自适应 1～4 列等宽卡片网格滚动区（按 `W 主动` / `被动` 分节，监听尺寸动态调列数）。
     - 右栏：沉浸式选中卡牌详情与培养工作台（`56×56` 图标框、品质/槽位/分组/持有等级徽章、适用范围说明、「▶ 查看此卡演示」直达当前卡演示、`Lv.0 ～ Lv.3` 切换按钮条与高亮效果框、全 4 级成长对比清单、底部带战略核心/兑换碎片图标与余额对照提示的升级/兑换操作卡）。
   - **英雄契约左右双栏工作台**：左栏列出全部英雄契约的紧凑总览卡片（闪光徽章、契约名、英雄名、已完成 / 任务进度 `X/3` / 碎片可开启状态及专属卡可升级红点），右栏仅渲染当前选中那一位英雄的完整契约任务与奖励卡面板，彻底消除 10 个超长面板竖直堆叠。

2. **升级技能卡瓦片组件** [skill_pool_entry.gd](../../scripts/ui/skill_pool_entry.gd)
   - 升级为 `216×58` 紧凑等宽卡片瓦片（左 `36×36` 技能图标框 + 稀有度左色条 + 右侧双行卡名/品质槽位分组与持有等级状态 + 右上角红点）。
   - 保留继承 `production_tooltip.gd` 的 400px 自动换行权威悬浮说明、白色 1px `hover` 边框与稀有度字体高亮、已拥有/未拥有视觉区分及选中态高亮边框。

3. **补齐契约面板资源支付图标**
   - [furnace_contract_panel.gd](../../scripts/ui/furnace_contract_panel.gd)、[expansion_contract_panel.gd](../../scripts/ui/expansion_contract_panel.gd) 的开启契约按钮统一标注「兑换碎片」并挂载兑换碎片图标；
   - [hero_contract_reward.gd](../../scripts/ui/hero_contract_reward.gd) 的升级按钮挂载战略核心图标。

4. **接入驻防基地** [meta_screen.gd](../../scripts/screens/meta_screen.gd)
   - 移除原 180 行单列内联 `_refresh_pool()` / `_build_pool_training()`，接入 `SkillPoolView`，双向同步 `selected_card`、`training_group`、`pool_result` 与 `pool_scroll`（常规模式指向 `catalog_scroll`，英雄契约模式指向 `hero_list_scroll`），并保持「单位改造 → 去卡池获取」直接定位到对应分类与卡牌。

5. **回归测试适配与新增专项测试**
   - 新增 [skill_pool_ui_regression.gd](../../tests/skill_pool_ui_regression.gd) / [skill_pool_ui_regression.tscn](../../tests/skill_pool_ui_regression.tscn)（覆盖顶栏规则折叠、支付资源按钮、免费/十连结果卡片跳转、分类窄化、多维筛选与搜索、右侧等级预览/直达演示/升级、英雄契约双栏切换与 1280×720 / 1600×900 / 2048×1152 三分辨率布局和顶栏固定滚动）。
   - 同步适配 `tests/academy_regression.gd`、`tests/progression_upgrade_regression.gd`、`tests/progression_new_regression.gd`、`tests/skill_pool_hover_regression.gd`、`tests/furnace_contract_regression.gd`、`tests/hero_contract_pool_cases.gd`、`tests/hero_contract_ui_cases.gd`、`tests/card_upgrade_cost_cases.gd`。

## 验证范围与已知说明

- **无头实机验证（Godot 4.7.2 + 隔离存档沙箱）**：
  - 注：当前工作区中其他并行改动（`scripts/world/allied_retail_script.gd:176`、`scripts/warzone/realtime_sim.gd`、`scripts/world/deja_vu.gd`）存在未完工编译错误，未触碰这些无关文件，而是在临时符号链接隔离沙箱中对无关阻断项做最小隔离后执行真实引擎运行验证。
  - `tests/skill_pool_ui_regression.tscn`：**44 / 44 通过（0 失败）**；
  - `tests/daily_free_draw_dot_regression.tscn`：**23 / 23 通过（0 失败）**；
  - `tests/progression_new_regression.tscn`：**68 / 68 通过（0 失败）**；
  - `tests/furnace_contract_regression.tscn`：**1,003 / 1,005 通过**（所有技能卡池 UI、英雄契约双栏切换、三分辨率布局与滚动可达性、20 张奖励卡演示与返回、快捷装配、升级价格、动态配置裁剪全部通过；仅 2 项既有图标哈希冲突 `ap_convoy_crew`/`ap_convoy_press` 与本次 UI 无关）；
  - `tests/academy_regression.tscn`：技能抽卡页等级预览、演示入口、每日免费抽与跨日刷新相关断言全部通过。
- **待验证范围**：
  - 依赖有头显示驱动的 `tests/progression_upgrade_regression.tscn` 与 `tests/skill_pool_hover_regression.tscn` 需待工作区并行编译错误清理后在有头窗口中补测；
  - 有头实机窗口下的整体配色层次、间距密度、悬停与抽卡结果交互手感待试玩确认。

## 2026-12-01 追加迭代：左下技能池分区折叠 + 效果预览等级差异下划线

### 实际改动

1. **左下技能池分组可折叠**（[skill_pool_view.gd](../../scripts/ui/skill_pool_view.gd)）
   - 新增 `collapsed_sections` 状态字典及 `is_section_collapsed` / `set_section_collapsed` / `toggle_section` 接口；
   - `_add_section()` 将原静态标题改造成可点击的折叠标题按钮 `SectionToggle_active` / `SectionToggle_passive`（展开态 `▾ W 主动技能（N 张）`，折叠态金色提示 `▸ W 主动技能（N 张 · 已折叠）`），点击即时隐藏/展开对应 `PoolEntries_active` / `PoolEntries_passive` 网格以压缩列表空间，且折叠状态跨 `refresh()` 保留；
   - 当玩家主动切换单一槽位筛选（`W 主动` / `被动`）或从外部/抽卡结果芯片带 `clear_blocking_filters = true` 定位卡牌时，自动展开对应分组以免看不到目标卡。

2. **效果预览与成长对比的等级差异下划线**（[skill_pool_view.gd](../../scripts/ui/skill_pool_view.gd)）
   - 将右侧「效果预览与成长（Lv.0 ～ Lv.3）」正文 `TrainingDescription` 与「全等级成长对比」4 行（`GrowthStepLabel_0..3`）升级为 `RichTextLabel`（`bbcode_enabled = true`、`fit_content = true`、`scroll_active = false`、`autowrap_mode = AUTOWRAP_WORD_SMART`），标题行右侧新增轻巧图例「下划线 = 等级差异」；
   - 实现词元级多等级后缀 DP LCS 差异算法 `format_rank_diff_bbcode()`：
     - 将完整数字/小数/百分比（含合法正负号，如 `100%`、`22.5`、`+15%`）作为不可拆分原子词元，杜绝 `40%` vs `100%` 或 `26` vs `23` 出现局部字符下划线；
     - 跳过固定等级前缀（`Lv.0　`..`Lv.3　`、`0 级 `..`3 级 `）并修剪首尾空白，仅对真正随等级变化的数值与新增词条（如 `ap_twin` Lv.3 附加句）渲染 `[color=...][u]...[/u][/color]`；
     - 新增 `_mark_slash_rank_series()` 识别 `10／13／16／20`、`4／6／8／10%` 等四档斜杠数值写法，在切换 `Lv.0..3` 时精准为当前预览等级对应的那一档数值画下划线，同时保证无等级变化的静态卡（如 `ps_swimming`）零误标；
     - 对普通文本方括号 `[` 用 `[lb]` 转义，保证 `get_parsed_text()` 与 `Academy.skill_description(card, r)` 逐字符完全一致。
   - 同步适配 [skill_pool_ui_regression.gd](../../tests/skill_pool_ui_regression.gd)、[skill_pool_hover_regression.gd](../../tests/skill_pool_hover_regression.gd) 与 [academy_regression.gd](../../tests/academy_regression.gd) 对 `RichTextLabel.get_parsed_text()` 的读取，并在 `skill_pool_ui_regression.gd` 扩充 27 项覆盖分区折叠持久化/自动展开、`ap_shock_pulse` 精准变化项下划线、`ap_carrier_reserve` / `ps_flank_cover` 四档斜杠数值、`ps_swimming` 零误标、`ap_twin` 变长语句以及全部常规卡池无损扫描的断言。

### 验证范围

- **无头实机验证（Godot 4.7.2 + 隔离存档沙箱，屏蔽同期并发改动中 `scripts/ui/technology_tree.gd:947` 的无关类型推导报错，未改动任何无关文件）**：
  - `tests/skill_pool_ui_regression.tscn`：**75 / 75 通过（0 失败）**（含 1280×720 / 1600×900 / 2048×1152 三分辨率下常规卡 `ap_shock_pulse` 与 1600×900 下扩展卡 `ap_tractor_warhead` 的 `InspectorScroll.get_v_scroll_bar().visible == false` 实测）；
  - `tests/daily_free_draw_dot_regression.tscn`：**23 / 23 通过（0 失败）**；
  - `tests/progression_new_regression.tscn`：**68 / 68 通过（0 失败）**。
- **待验证范围**：
  - 有头实机窗口下的折叠按钮配色/点击手感、紧凑顶栏与无滚动条右栏排版观感，以及 `RichTextLabel` 下划线视觉粗细及高亮层次待试玩确认；
  - 依赖有头显示驱动的 `tests/skill_pool_hover_regression.tscn` 待有头验收时补跑。

## 2026-12-01 空间收敛：压缩上方顶栏并消除右侧滚动条（bar）

### 实际改动

- **压缩上方区域释放垂直空间**（[skill_pool_view.gd](../../scripts/ui/skill_pool_view.gd)）：
  - 将独立外框 `PoolGroupBarPanel` 合并进 `PoolTopBanner` 底部的细分隔行下，省去独立面板双层边框与额外段距；收紧 `PoolTopBanner` 内边距（`10 → 6`）、字号、抽卡按钮高度（`42 → 34`）、分类按钮高度（`34 → 28`）与根间距（`8 → 5`），上方整体多释放约 50px 垂直空间给双栏工作台；同步微紧左栏 `FilterPanel` 高度。
- **右栏内部瘦身以消除垂直滚动条**（[skill_pool_view.gd](../../scripts/ui/skill_pool_view.gd)）：
  - 「▶ 查看演示」按钮从独立整行合并进卡牌头部最右侧，图标框由 `64×64` 收敛为 `50×50`；
  - 当预览描述正文已自带「适用：...」尾行时自动隐藏头部重复的 `_card_scope_label`；
  - 移除头部与预览区、成长区与操作卡之间冗余的 `divider()`；
  - 将「全等级成长对比」`_growth_box` 升级为 `GridContainer`：常规简短条目采用 **2×2 双列网格**（4 行压缩为 2 行），并对 `expansion` 扩展卡新增 `_compact_expansion_growth_step()` 自动提炼随等级变化的短子句，消除 4 遍整段重复文案；
  - 将 `TrainingActionPanel`（升级/兑换按钮与余额提示）固定贴底在 `RightInspector` 底部，上方 `InspectorScroll` 保持 `SCROLL_MODE_AUTO`——常规分辨率下内容高度远小于可视高度，垂直滚动条自动隐藏（视觉上无 bar），极端超长卡仍保留滚轮安全兜底。
