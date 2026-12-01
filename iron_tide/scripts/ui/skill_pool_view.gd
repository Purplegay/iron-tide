extends VBoxContainer
class_name SkillPoolView
## 新版技能抽卡与培养工作台：固定招募顶栏 + 分类导航 + 左右双栏（左：多维筛选卡片网格/契约目录，右：聚焦培养与契约详情）。

signal demo_requested(card_id: String, unit_id: String)
signal draw_requested(count: int, daily_free: bool)
signal state_changed()

const Academy = preload("res://scripts/rules/academy.gd")
const CardScope = preload("res://scripts/rules/skill_scope.gd")
const ContractPool = preload("res://scripts/rules/hero_contract_pool.gd")
const ExpansionContracts = preload("res://scripts/rules/expansion_contracts.gd")
const CostIcon = preload("res://scripts/ui/resource_cost_icon.gd")
const ProgressIcon = preload("res://scripts/ui/progression_icon.gd")
const Upgrade = preload("res://scripts/ui/progression_upgrade.gd")
const NewContent = preload("res://scripts/ui/progression_new.gd")
const PoolEntry = preload("res://scripts/ui/skill_pool_entry.gd")
const FurnacePanel = preload("res://scripts/ui/furnace_contract_panel.gd")
const ExpansionPanel = preload("res://scripts/ui/expansion_contract_panel.gd")

const RARITY_ORDER := {"ultimate": 5, "legend": 4, "epic": 3, "rare": 2, "common": 1}
const GROUP_ORDER: Array[String] = ["全部", "通用", "多单位", "专属", "已退池", "英雄"]
const GOLD_ACCENT := Color("#ffd454")

# 状态
var active_group: String = "全部"
var selected_card: String = ""
var selected_hero: String = ""
var preview_rank: int = -1
var slot_filter: String = "all" # all / active / passive
var rarity_filter: String = "all" # all / legend / epic / rare / common
var status_filter: String = "all" # all / actionable / owned / unowned / new
var sort_mode: String = "default" # default / rarity / rank / unowned
var search_query: String = ""
var rules_expanded: bool = false
var collapsed_sections: Dictionary = {} # section_key("active"/"passive") -> bool
var show_draw_result: bool = false
var last_draw_rows: Array = []
var last_result_text: String = ""

# 顶栏控件
var _collection_label: Label
var _rule_toggle: Button
var _rules_drawer: PanelContainer
var _regular_rules_label: Label
var _contract_rules_label: Label
var _shards_label: Label
var _tickets_label: Label
var _demos_btn: Button
var _free_draw_btn: Button
var _draw_one_btn: Button
var _draw_ten_btn: Button
var _draw_result_panel: PanelContainer
var _draw_result_title: Label
var _draw_result_flow: HFlowContainer

# 分类栏
var _group_bar: HFlowContainer
var _group_buttons: Dictionary = {}

# 主体工作台
var _regular_workspace: HBoxContainer
var _hero_workspace: HBoxContainer

# 左栏：筛选 + 卡片网格
var _search_input: LineEdit
var _search_clear_btn: Button
var _slot_buttons: Dictionary = {}
var _rarity_buttons: Dictionary = {}
var _status_option: OptionButton
var _sort_option: OptionButton
var _match_count_label: Label
var _reset_filter_btn: Button
var catalog_scroll: ScrollContainer
var _catalog_content: VBoxContainer
var _entry_nodes: Dictionary = {}
var _section_toggles: Dictionary = {}
var _section_grids: Dictionary = {}
var _section_meta: Dictionary = {}
var _active_grid: GridContainer
var _passive_grid: GridContainer
var _grid_columns: int = 3

# 右栏：卡牌详情与培养
var _inspector_scroll: ScrollContainer
var _inspector_content: VBoxContainer
var _card_header_icon: TextureRect
var _card_header_frame: PanelContainer
var _card_title_label: Label
var _card_badges_row: HFlowContainer
var _card_scope_label: Label
var _card_demo_btn: Button
var _rank_buttons: Array[Button] = []
var _rank_desc_label: RichTextLabel
var _growth_box: GridContainer
var _upgrade_btn: Button
var _balance_hint_label: Label

# 英雄契约双栏
var _hero_summary_label: Label
var hero_list_scroll: ScrollContainer
var _hero_list_box: VBoxContainer
var _hero_detail_scroll: ScrollContainer
var _hero_detail_host: VBoxContainer

var _built: bool = false
var _all_regular_cards: Array[Dictionary] = []
var _groups_map: Dictionary = {}

func _ready() -> void:
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	size_flags_vertical = Control.SIZE_EXPAND_FILL
	add_theme_constant_override("separation", 5)
	_build_shell()

func _build_shell() -> void:
	if _built:
		return
	_built = true
	_build_top_banner()
	_build_regular_workspace()
	_build_hero_workspace()

func _build_top_banner() -> void:
	var banner := UiKit.ra_panel(Color(0.068, 0.092, 0.132, 0.98), Color(0.28, 0.56, 0.78, 0.95), 6, 6)
	banner.name = "PoolTopBanner"
	banner.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	add_child(banner)

	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 5)
	banner.add_child(col)

	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", 10)
	col.add_child(header)

	# 左侧信息与货币
	var left := VBoxContainer.new()
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left.add_theme_constant_override("separation", 3)
	header.add_child(left)

	var title_row := HFlowContainer.new()
	title_row.add_theme_constant_override("h_separation", 8)
	title_row.add_theme_constant_override("v_separation", 2)
	left.add_child(title_row)

	_collection_label = UiKit.make_label("技能卡池", 15, UiKit.COL_ACCENT_2)
	_collection_label.name = "PoolCollection"
	title_row.add_child(_collection_label)

	_rule_toggle = UiKit.ra_button(12, 24)
	_rule_toggle.name = "RuleToggle"
	_rule_toggle.text = "规则与概率 ▾"
	_rule_toggle.pressed.connect(func():
		rules_expanded = not rules_expanded
		_sync_rules_drawer())
	title_row.add_child(_rule_toggle)

	var wallet_row := HFlowContainer.new()
	wallet_row.add_theme_constant_override("h_separation", 12)
	wallet_row.add_theme_constant_override("v_separation", 2)
	left.add_child(wallet_row)

	_shards_label = CostIcon.balance_label(wallet_row, "card_shards", "兑换碎片 0", 14, UiKit.COL_ACCENT_2)
	_tickets_label = CostIcon.balance_label(wallet_row, "tickets", "技能券 0", 14, UiKit.COL_ACCENT_2)

	_demos_btn = UiKit.ra_button(12, 25)
	_demos_btn.name = "CardDemos"
	_demos_btn.text = "技能卡演示"
	_demos_btn.pressed.connect(func(): demo_requested.emit("", ""))
	wallet_row.add_child(_demos_btn)

	# 右侧抽卡操作组
	var actions := HFlowContainer.new()
	actions.name = "DrawControls"
	actions.alignment = FlowContainer.ALIGNMENT_END
	actions.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	actions.add_theme_constant_override("h_separation", 6)
	actions.add_theme_constant_override("v_separation", 4)
	header.add_child(actions)

	_free_draw_btn = UiKit.make_button("每日免费单抽 · 免费", 13)
	_free_draw_btn.name = "FreeDailySkill"
	_free_draw_btn.custom_minimum_size = Vector2(154, 34)
	_free_draw_btn.pressed.connect(func(): draw_requested.emit(1, true))
	actions.add_child(_free_draw_btn)

	_draw_one_btn = UiKit.make_button("抽 1 次", 13)
	_draw_one_btn.name = "DrawSkill"
	_draw_one_btn.custom_minimum_size = Vector2(144, 34)
	_draw_one_btn.pressed.connect(func(): draw_requested.emit(1, false))
	actions.add_child(_draw_one_btn)

	_draw_ten_btn = UiKit.make_button("抽 10 次", 14)
	_draw_ten_btn.name = "DrawTen"
	_draw_ten_btn.custom_minimum_size = Vector2(188, 34)
	_style_primary_draw_button(_draw_ten_btn)
	_draw_ten_btn.pressed.connect(func(): draw_requested.emit(10, false))
	actions.add_child(_draw_ten_btn)

	# 可折叠规则面板
	_rules_drawer = UiKit.make_panel(Color(0.052, 0.070, 0.098, 0.96), Color(0.24, 0.42, 0.58, 0.8), 4, 1, 6)
	_rules_drawer.name = "RulesDrawer"
	_rules_drawer.visible = false
	col.add_child(_rules_drawer)

	var rules_col := VBoxContainer.new()
	rules_col.add_theme_constant_override("separation", 3)
	_rules_drawer.add_child(rules_col)

	_regular_rules_label = UiKit.make_label("", 12, UiKit.COL_TEXT)
	_regular_rules_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	rules_col.add_child(_regular_rules_label)

	_contract_rules_label = UiKit.make_label("", 12, UiKit.COL_GOLD)
	_contract_rules_label.name = "ContractDrawRules"
	_contract_rules_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	rules_col.add_child(_contract_rules_label)

	var legend := UiKit.make_label("品质色标：究极传说金 / 传说黄 / 史诗紫 / 稀有蓝 / 普通白；获得即为 0 级，最高可培养至 3 级。图标轮廓代表适用场景，右下角代表效果；专属仅限单一兵种。", 12, UiKit.COL_DIM)
	legend.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	rules_col.add_child(legend)

	# 抽卡结果面板（仅抽卡后展示，可手动收起）
	_draw_result_panel = UiKit.make_panel(Color(0.082, 0.112, 0.160, 0.98), Color(0.76, 0.64, 0.28, 0.95), 5, 1, 6)
	_draw_result_panel.name = "DrawResultPanel"
	_draw_result_panel.visible = false
	col.add_child(_draw_result_panel)

	var res_col := VBoxContainer.new()
	res_col.add_theme_constant_override("separation", 5)
	_draw_result_panel.add_child(res_col)

	var res_head := HBoxContainer.new()
	res_head.add_theme_constant_override("separation", 8)
	res_col.add_child(res_head)

	_draw_result_title = UiKit.make_label("本次抽取结果", 13, GOLD_ACCENT)
	_draw_result_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	res_head.add_child(_draw_result_title)

	var dismiss := UiKit.ra_button(12, 22)
	dismiss.name = "DismissDrawResult"
	dismiss.text = "收起结果"
	dismiss.pressed.connect(func():
		show_draw_result = false
		_draw_result_panel.visible = false)
	res_head.add_child(dismiss)

	_draw_result_flow = HFlowContainer.new()
	_draw_result_flow.name = "DrawResultCards"
	_draw_result_flow.add_theme_constant_override("h_separation", 6)
	_draw_result_flow.add_theme_constant_override("v_separation", 5)
	res_col.add_child(_draw_result_flow)

	# 一级分类导航合并至顶栏底部，节省独立容器留白把垂直空间让给双栏工作台
	col.add_child(UiKit.divider())
	_group_bar = HFlowContainer.new()
	_group_bar.name = "PoolGroupBar"
	_group_bar.add_theme_constant_override("h_separation", 5)
	_group_bar.add_theme_constant_override("v_separation", 4)
	col.add_child(_group_bar)

func _build_regular_workspace() -> void:
	_regular_workspace = HBoxContainer.new()
	_regular_workspace.name = "RegularWorkspace"
	_regular_workspace.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_regular_workspace.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_regular_workspace.add_theme_constant_override("separation", 10)
	add_child(_regular_workspace)

	# 左栏：筛选 + 卡片网格
	var left := VBoxContainer.new()
	left.name = "LeftCatalog"
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left.size_flags_vertical = Control.SIZE_EXPAND_FILL
	left.size_flags_stretch_ratio = 1.55
	left.add_theme_constant_override("separation", 6)
	_regular_workspace.add_child(left)

	var filter_panel := UiKit.make_panel(Color(0.062, 0.082, 0.114, 0.96), Color(0.20, 0.34, 0.48, 0.8), 5, 1, 5)
	filter_panel.name = "FilterPanel"
	left.add_child(filter_panel)

	var fcol := VBoxContainer.new()
	fcol.add_theme_constant_override("separation", 4)
	filter_panel.add_child(fcol)

	# 筛选第 1 行：搜索 + 槽位 + 状态
	var row1 := HFlowContainer.new()
	row1.add_theme_constant_override("h_separation", 6)
	row1.add_theme_constant_override("v_separation", 3)
	fcol.add_child(row1)

	_search_input = UiKit.make_line("", 13)
	_search_input.name = "PoolSearch"
	_search_input.placeholder_text = "搜索技能名、适用兵种或效果..."
	_search_input.custom_minimum_size = Vector2(210, 27)
	_search_input.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_search_input.text_changed.connect(func(new_text: String):
		search_query = new_text.strip_edges()
		_search_clear_btn.visible = not search_query.is_empty()
		_rebuild_catalog_entries())
	row1.add_child(_search_input)

	_search_clear_btn = UiKit.ra_button(12, 27)
	_search_clear_btn.name = "ClearSearch"
	_search_clear_btn.text = "清除"
	_search_clear_btn.visible = false
	_search_clear_btn.pressed.connect(func():
		search_query = ""
		_search_input.text = ""
		_search_clear_btn.visible = false
		_rebuild_catalog_entries())
	row1.add_child(_search_clear_btn)

	for item in [["all", "全部槽位"], ["active", "W 主动"], ["passive", "被动"]]:
		var btn := UiKit.ra_button(12, 27)
		btn.name = "SlotFilter_" + item[0]
		btn.text = item[1]
		var key: String = item[0]
		btn.pressed.connect(func():
			slot_filter = key
			if key == "active" or key == "passive":
				collapsed_sections[key] = false
			_sync_filter_button_styles()
			_rebuild_catalog_entries())
		_slot_buttons[key] = btn
		row1.add_child(btn)

	_status_option = UiKit.make_option(["全部状态", "可升级 / 可解锁", "已拥有", "未拥有", "新内容"], 0, 12)
	_status_option.name = "StatusFilter"
	_status_option.custom_minimum_size = Vector2(128, 27)
	var status_keys := ["all", "actionable", "owned", "unowned", "new"]
	for i in status_keys.size():
		_status_option.set_item_metadata(i, status_keys[i])
	_status_option.item_selected.connect(func(idx: int):
		status_filter = str(_status_option.get_item_metadata(idx))
		_rebuild_catalog_entries())
	row1.add_child(_status_option)

	# 筛选第 2 行：品质 + 排序 + 计数 + 重置
	var row2 := HFlowContainer.new()
	row2.add_theme_constant_override("h_separation", 6)
	row2.add_theme_constant_override("v_separation", 3)
	fcol.add_child(row2)

	for item in [
		["all", "全部品质", UiKit.COL_TEXT],
		["legend", "传说", CardScope.RARITY_COLORS.legend],
		["epic", "史诗", CardScope.RARITY_COLORS.epic],
		["rare", "稀有", CardScope.RARITY_COLORS.rare],
		["common", "普通", CardScope.RARITY_COLORS.common],
	]:
		var btn := UiKit.ra_button(12, 25)
		btn.name = "RarityFilter_" + item[0]
		btn.text = item[1]
		btn.add_theme_color_override("font_color", item[2])
		var key: String = item[0]
		btn.pressed.connect(func():
			rarity_filter = key
			_sync_filter_button_styles()
			_rebuild_catalog_entries())
		_rarity_buttons[key] = btn
		row2.add_child(btn)

	_sort_option = UiKit.make_option(["排序：默认(红点→品质)", "排序：品质从高到低", "排序：等级从高到低", "排序：未拥有优先"], 0, 12)
	_sort_option.name = "SortFilter"
	_sort_option.custom_minimum_size = Vector2(164, 25)
	var sort_keys := ["default", "rarity", "rank", "unowned"]
	for i in sort_keys.size():
		_sort_option.set_item_metadata(i, sort_keys[i])
	_sort_option.item_selected.connect(func(idx: int):
		sort_mode = str(_sort_option.get_item_metadata(idx))
		_rebuild_catalog_entries())
	row2.add_child(_sort_option)

	_match_count_label = UiKit.make_label("", 12, UiKit.COL_DIM)
	_match_count_label.name = "CatalogCount"
	_match_count_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row2.add_child(_match_count_label)

	_reset_filter_btn = UiKit.ra_button(12, 26)
	_reset_filter_btn.name = "ResetFilters"
	_reset_filter_btn.text = "重置筛选"
	_reset_filter_btn.visible = false
	_reset_filter_btn.pressed.connect(reset_filters)
	row2.add_child(_reset_filter_btn)

	# 卡片列表滚动区
	catalog_scroll = UiKit.make_scroll()
	catalog_scroll.name = "CatalogScroll"
	catalog_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	catalog_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	catalog_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	catalog_scroll.resized.connect(_update_grid_columns)
	left.add_child(catalog_scroll)

	_catalog_content = VBoxContainer.new()
	_catalog_content.name = "CatalogContent"
	_catalog_content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_catalog_content.add_theme_constant_override("separation", 10)
	catalog_scroll.add_child(_catalog_content)

	# 右栏：详情与培养面板（紧凑无冗余留白，常规分辨率一屏完整显示无滚动条）
	var inspector_panel := UiKit.ra_panel(Color(0.068, 0.090, 0.128, 0.98), Color(0.24, 0.44, 0.64, 0.9), 6, 8)
	inspector_panel.name = "RightInspector"
	inspector_panel.custom_minimum_size = Vector2(380, 0)
	inspector_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	inspector_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	inspector_panel.size_flags_stretch_ratio = 1.0
	_regular_workspace.add_child(inspector_panel)

	var inspector_root := VBoxContainer.new()
	inspector_root.name = "InspectorRoot"
	inspector_root.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	inspector_root.size_flags_vertical = Control.SIZE_EXPAND_FILL
	inspector_root.add_theme_constant_override("separation", 6)
	inspector_panel.add_child(inspector_root)

	_inspector_scroll = UiKit.make_scroll()
	_inspector_scroll.name = "InspectorScroll"
	_inspector_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_inspector_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_inspector_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_inspector_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	inspector_root.add_child(_inspector_scroll)

	_inspector_content = VBoxContainer.new()
	_inspector_content.name = "InspectorContent"
	_inspector_content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_inspector_content.add_theme_constant_override("separation", 6)
	_inspector_scroll.add_child(_inspector_content)

	# 卡牌头部区（图标 + 名称/徽章 + 右侧快捷演示按钮同行整合，消除整行空白）
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 10)
	_inspector_content.add_child(head)

	_card_header_frame = PanelContainer.new()
	_card_header_frame.custom_minimum_size = Vector2(50, 50)
	_card_header_frame.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	head.add_child(_card_header_frame)

	_card_header_icon = TextureRect.new()
	_card_header_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_card_header_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_card_header_icon.custom_minimum_size = Vector2(44, 44)
	_card_header_frame.add_child(_card_header_icon)

	var head_info := VBoxContainer.new()
	head_info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head_info.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	head_info.add_theme_constant_override("separation", 3)
	head.add_child(head_info)

	_card_title_label = UiKit.make_label("请选择一张技能卡", 17, UiKit.COL_ACCENT_2)
	_card_title_label.name = "InspectorCardTitle"
	_card_title_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	head_info.add_child(_card_title_label)

	_card_badges_row = HFlowContainer.new()
	_card_badges_row.add_theme_constant_override("h_separation", 5)
	_card_badges_row.add_theme_constant_override("v_separation", 3)
	head_info.add_child(_card_badges_row)

	_card_demo_btn = UiKit.ra_button(12, 28)
	_card_demo_btn.name = "SelectedCardDemo"
	_card_demo_btn.text = "▶ 查看演示"
	_card_demo_btn.tooltip_text = "查看此技能卡的实机效果演示"
	_card_demo_btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_card_demo_btn.pressed.connect(func():
		if not selected_card.is_empty():
			demo_requested.emit(selected_card, ""))
	head.add_child(_card_demo_btn)

	_card_scope_label = UiKit.make_label("", 12, UiKit.COL_DIM)
	_card_scope_label.name = "InspectorScope"
	_card_scope_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_inspector_content.add_child(_card_scope_label)

	# 等级预览切换区
	var rank_head := HBoxContainer.new()
	rank_head.add_theme_constant_override("separation", 8)
	_inspector_content.add_child(rank_head)

	var rank_title := UiKit.make_label("效果预览与成长（Lv.0 ～ Lv.3）", 13, UiKit.COL_GOLD)
	rank_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rank_head.add_child(rank_title)

	var diff_hint := UiKit.make_label("下划线 = 等级差异", 11, Color("#ffe38a"))
	diff_hint.name = "RankDiffHint"
	diff_hint.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	rank_head.add_child(diff_hint)

	var rank_row := HBoxContainer.new()
	rank_row.name = "PreviewRankTabs"
	rank_row.add_theme_constant_override("separation", 5)
	_inspector_content.add_child(rank_row)
	_rank_buttons.clear()
	for r in range(Academy.CARD_MAX_RANK + 1):
		var rb := UiKit.ra_button(12, 26)
		rb.name = "PreviewRankBtn_%d" % r
		rb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		rb.text = "Lv.%d" % r
		var rank_val := r
		rb.pressed.connect(func(): select_preview_rank(rank_val))
		_rank_buttons.append(rb)
		rank_row.add_child(rb)

	var desc_panel := UiKit.make_panel(Color(0.050, 0.068, 0.098, 0.96), Color(0.22, 0.38, 0.56, 0.85), 5, 1, 7)
	_inspector_content.add_child(desc_panel)

	_rank_desc_label = _make_diff_rich_label(13, UiKit.COL_ACCENT_2)
	_rank_desc_label.name = "TrainingDescription"
	_rank_desc_label.selection_enabled = true
	desc_panel.add_child(_rank_desc_label)

	var growth_title := UiKit.make_label("全等级成长对比", 12, UiKit.COL_DIM)
	_inspector_content.add_child(growth_title)

	_growth_box = GridContainer.new()
	_growth_box.name = "GrowthSteps"
	_growth_box.columns = 2
	_growth_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_growth_box.add_theme_constant_override("h_separation", 6)
	_growth_box.add_theme_constant_override("v_separation", 4)
	_inspector_content.add_child(_growth_box)

	# 升级 / 兑换操作卡固定贴底，不随滚动区裁切
	var action_panel := UiKit.make_panel(Color(0.085, 0.112, 0.155, 0.98), Color(0.32, 0.52, 0.72, 0.9), 5, 1, 7)
	action_panel.name = "TrainingActionPanel"
	inspector_root.add_child(action_panel)

	var action_col := VBoxContainer.new()
	action_col.add_theme_constant_override("separation", 4)
	action_panel.add_child(action_col)

	_upgrade_btn = UiKit.make_button("", 14)
	_upgrade_btn.name = "TrainingUpgrade"
	_upgrade_btn.custom_minimum_size = Vector2(0, 36)
	_upgrade_btn.pressed.connect(_on_upgrade_or_redeem_pressed)
	action_col.add_child(_upgrade_btn)

	_balance_hint_label = UiKit.make_label("", 12, UiKit.COL_DIM)
	_balance_hint_label.name = "TrainingBalanceHint"
	_balance_hint_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	action_col.add_child(_balance_hint_label)

func _build_hero_workspace() -> void:
	_hero_workspace = HBoxContainer.new()
	_hero_workspace.name = "HeroContractWorkspace"
	_hero_workspace.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_hero_workspace.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_hero_workspace.add_theme_constant_override("separation", 10)
	_hero_workspace.visible = false
	add_child(_hero_workspace)

	# 左栏：10 个英雄契约精简列表
	var left_panel := UiKit.ra_panel(Color(0.068, 0.084, 0.112, 0.98), Color(0.62, 0.48, 0.22, 0.9), 6, 8)
	left_panel.name = "HeroContractListPanel"
	left_panel.custom_minimum_size = Vector2(310, 0)
	left_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	left_panel.size_flags_stretch_ratio = 0.72
	_hero_workspace.add_child(left_panel)

	var left_col := VBoxContainer.new()
	left_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left_col.size_flags_vertical = Control.SIZE_EXPAND_FILL
	left_col.add_theme_constant_override("separation", 6)
	left_panel.add_child(left_col)

	_hero_summary_label = UiKit.make_label("英雄契约", 14, GOLD_ACCENT)
	_hero_summary_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	left_col.add_child(_hero_summary_label)

	hero_list_scroll = UiKit.make_scroll()
	hero_list_scroll.name = "HeroListScroll"
	hero_list_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hero_list_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	hero_list_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	left_col.add_child(hero_list_scroll)

	_hero_list_box = VBoxContainer.new()
	_hero_list_box.name = "HeroContractList"
	_hero_list_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_hero_list_box.add_theme_constant_override("separation", 6)
	hero_list_scroll.add_child(_hero_list_box)

	# 右栏：当前选中契约完整详情
	var right_panel := UiKit.ra_panel(Color(0.072, 0.086, 0.114, 0.98), Color(0.72, 0.56, 0.24, 0.9), 6, 10)
	right_panel.name = "HeroContractDetailPanel"
	right_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	right_panel.size_flags_stretch_ratio = 1.28
	_hero_workspace.add_child(right_panel)

	_hero_detail_scroll = UiKit.make_scroll()
	_hero_detail_scroll.name = "HeroDetailScroll"
	_hero_detail_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_hero_detail_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_hero_detail_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	right_panel.add_child(_hero_detail_scroll)

	_hero_detail_host = VBoxContainer.new()
	_hero_detail_host.name = "HeroDetailHost"
	_hero_detail_host.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_hero_detail_host.add_theme_constant_override("separation", 8)
	_hero_detail_scroll.add_child(_hero_detail_host)

# ------------------------------------------------------------------ 公共入口

func show_draw_results(rows: Array, summary_text: String) -> void:
	last_draw_rows = rows.duplicate(true)
	last_result_text = summary_text
	show_draw_result = not rows.is_empty() or not summary_text.is_empty()
	refresh()

func set_group(group: String) -> void:
	if group != active_group:
		active_group = group
		state_changed.emit()
	refresh()

func select_card(id: String, sync_group: bool = false, clear_blocking_filters: bool = false) -> void:
	selected_card = id
	preview_rank = -1
	var selected_type := ""
	if not id.is_empty():
		var card := GameData.get_skill(id)
		if not card.is_empty():
			selected_type = str(card.get("type", ""))
			if sync_group:
				var grp := _card_group_key(card)
				if active_group == "英雄" or (active_group != "全部" and active_group != grp):
					active_group = grp
	if clear_blocking_filters and not id.is_empty():
		_clear_filters_if_hiding(id)
		if not selected_type.is_empty() and bool(collapsed_sections.get(selected_type, false)):
			set_section_collapsed(selected_type, false)
	state_changed.emit()
	if _built:
		_refresh_group_bar()
		_regular_workspace.visible = active_group != "英雄"
		_hero_workspace.visible = active_group == "英雄"
		if active_group != "英雄":
			for cid in _entry_nodes:
				var node = _entry_nodes[cid]
				if is_instance_valid(node):
					node.set_selected_state(str(cid) == selected_card)
			_refresh_inspector()
			if _entry_nodes.has(selected_card) and is_instance_valid(_entry_nodes[selected_card]):
				if _entry_nodes[selected_card].is_visible_in_tree():
					catalog_scroll.ensure_control_visible(_entry_nodes[selected_card])

func is_section_collapsed(section_key: String) -> bool:
	return bool(collapsed_sections.get(section_key, false))

func set_section_collapsed(section_key: String, collapsed: bool) -> void:
	collapsed_sections[section_key] = collapsed
	_sync_section_visual(section_key)

func toggle_section(section_key: String) -> void:
	set_section_collapsed(section_key, not is_section_collapsed(section_key))

func select_hero(hero_id: String) -> void:
	selected_hero = hero_id
	active_group = "英雄"
	state_changed.emit()
	refresh()

func select_preview_rank(rank: int) -> void:
	preview_rank = clampi(rank, 0, Academy.CARD_MAX_RANK)
	_refresh_inspector()

func reset_filters() -> void:
	search_query = ""
	slot_filter = "all"
	rarity_filter = "all"
	status_filter = "all"
	sort_mode = "default"
	if _built:
		_search_input.text = ""
		_search_clear_btn.visible = false
		_status_option.select(0)
		_sort_option.select(0)
		_sync_filter_button_styles()
		_rebuild_catalog_entries()

func refresh() -> void:
	if not _built:
		_build_shell()
	_collect_cards()
	if not _groups_map.has(active_group):
		active_group = "全部"
	_refresh_top_banner()
	_refresh_draw_results()
	_refresh_group_bar()
	_sync_filter_button_styles()

	var hero_mode := active_group == "英雄"
	_regular_workspace.visible = not hero_mode
	_hero_workspace.visible = hero_mode
	if hero_mode:
		_refresh_hero_workspace()
	else:
		_rebuild_catalog_entries()
		_refresh_inspector()

# ------------------------------------------------------------------ 数据归类

func _collect_cards() -> void:
	var candidates := MetaProgress.skill_draw_candidates()
	_all_regular_cards.clear()
	_groups_map = {"全部": [], "通用": [], "多单位": [], "专属": [], "英雄": []}
	for card in candidates:
		_all_regular_cards.append(card)
		_groups_map["全部"].append(card)
		var grp := CardScope.group(card)
		_groups_map.get_or_add(grp, []).append(card)
	for id in MetaProgress.unlocked_skills:
		var card := GameData.get_skill(id)
		if GameData.is_gacha_skill(id) and not card.is_empty() and not candidates.has(card):
			_all_regular_cards.append(card)
			_groups_map["全部"].append(card)
			_groups_map.get_or_add("已退池", []).append(card)

func _card_group_key(card: Dictionary) -> String:
	var candidates := MetaProgress.skill_draw_candidates()
	if not candidates.has(card) and GameData.is_gacha_skill(str(card.get("id", ""))):
		return "已退池"
	return CardScope.group(card)

# ------------------------------------------------------------------ 顶栏与抽卡结果

func _refresh_top_banner() -> void:
	var candidates := MetaProgress.skill_draw_candidates()
	var owned_regular := 0
	for card in candidates:
		if MetaProgress.skill_unlocked(card.id):
			owned_regular += 1
	var contract_count := ContractPool.entries().size()
	var contract_owned := ContractPool.owned_count(MetaProgress)
	_collection_label.text = "技能卡池　已收集 %d / %d（常规卡 %d/%d · 英雄契约 %d/%d）" % [
		owned_regular + contract_owned,
		candidates.size() + contract_count,
		owned_regular,
		candidates.size(),
		contract_owned,
		contract_count,
	]

	var state := MetaProgress.academy
	_shards_label.text = "兑换碎片 %d" % int(state.get("card_shards", 0))
	_tickets_label.text = "技能券 %d" % int(state.get("tickets", 0))
	_demos_btn.text = "技能卡演示 · %d 常规 / %d 契约" % [candidates.size(), contract_count]

	var rarity_rates := PackedStringArray()
	var weights: Dictionary = MetaProgress.skill_draw_rules().get("rarity_weight", {})
	for rarity in weights:
		rarity_rates.append("%s %s%%" % [PoolEntry.rarity_label(str(rarity)), String.num(float(weights[rarity]), 2)])
	_regular_rules_label.text = "常规卡稀有度　" + "　".join(rarity_rates) + "　｜　每抽 1 碎片，重复额外 +1/2/5/12。史诗 50 碎片兑换，传说 200 碎片兑换。"
	_contract_rules_label.text = ContractPool.summary(MetaProgress) + " 未抽中契约时，按上方常规卡稀有度抽取。"
	_rule_toggle.tooltip_text = _regular_rules_label.text + "\n" + _contract_rules_label.text
	_sync_rules_drawer()

	# 每日免费单抽按钮
	var today := Academy.day()
	var available := Academy.daily_draw_available(MetaProgress, today)
	var can_free := available and MetaProgress.skill_draw_enabled()
	_free_draw_btn.text = "每日免费单抽 · 免费" if available else "今日已抽 · 明日刷新"
	_free_draw_btn.disabled = not can_free
	_free_draw_btn.tooltip_text = "今日免费抽取 1 次技能卡，不消耗技能券与钻石。" if can_free else "今日免费单抽已使用，明日零点刷新。"
	_style_free_draw_button(_free_draw_btn, can_free)
	Upgrade.mark(_free_draw_btn, can_free)

	# 单抽与十连按钮（严格显示实际支付资源图标、名称与数量）
	_configure_paid_draw_button(_draw_one_btn, 1, state)
	_configure_paid_draw_button(_draw_ten_btn, 10, state)

func _configure_paid_draw_button(btn: Button, n: int, state: Dictionary) -> void:
	var tickets := mini(n, int(state.get("tickets", 0)))
	var cost: float = (n - tickets) * MetaProgress.skill_draw_cost()
	var cost_int := int(round(cost))
	var price := ""
	if tickets == 0:
		price = "%d 钻石" % cost_int
		btn.icon = CostIcon.texture("diamonds")
	elif cost_int <= 0:
		price = "%d 张技能券" % tickets
		btn.icon = CostIcon.texture("tickets")
	else:
		price = "%d 张技能券 + %d 钻石" % [tickets, cost_int]
		btn.icon = CostIcon.texture("tickets", "diamonds")
	btn.text = "抽 %d 次 · %s" % [n, price]
	btn.disabled = not MetaProgress.skill_draw_enabled() or MetaProgress.balance("diamonds") < cost
	btn.tooltip_text = "消耗 %s，抽取 %d 次技能卡池（每次固定赠送 1 兑换碎片）。" % [price, n]

func _sync_rules_drawer() -> void:
	_rules_drawer.visible = rules_expanded
	_rule_toggle.text = "收起规则 ▴" if rules_expanded else "规则与概率 ▾"

func _refresh_draw_results() -> void:
	_draw_result_panel.visible = show_draw_result
	if not show_draw_result:
		return
	for child in _draw_result_flow.get_children():
		_draw_result_flow.remove_child(child)
		child.queue_free()
	if last_draw_rows.is_empty():
		_draw_result_title.text = "抽取结果：" + last_result_text
		return
	_draw_result_title.text = "本次抽取结果（共 %d 项 · 点击卡片可查看详情与培养）" % last_draw_rows.size()
	for row in last_draw_rows:
		var id := str(row.get("id", ""))
		var contract := ContractPool.entry(id)
		var chip := Button.new()
		chip.custom_minimum_size = Vector2(0, 36)
		chip.add_theme_font_size_override("font_size", 13)
		if not contract.is_empty():
			chip.text = "★ 究极传说 · %s" % str(contract.name)
			chip.icon = ProgressIcon.texture(id)
			chip.add_theme_color_override("font_color", GOLD_ACCENT)
			chip.add_theme_color_override("font_hover_color", Color.WHITE)
			chip.add_theme_stylebox_override("normal", UiKit.panel_style(Color(0.22, 0.16, 0.08, 0.96), GOLD_ACCENT, 4, 1, 8))
			chip.add_theme_stylebox_override("hover", UiKit.panel_style(Color(0.30, 0.22, 0.10, 0.98), Color.WHITE, 4, 1, 8))
			var hero_id := str(contract.hero_id)
			chip.pressed.connect(func(): select_hero(hero_id))
		else:
			var card := GameData.get_skill(id)
			var color := CardScope.rarity_color(card)
			var is_dup := bool(row.get("duplicate", false))
			var extra := int(row.get("extra", 0))
			chip.text = "%s · %s" % [str(card.get("name", id)), "重复 +%d碎片" % extra if is_dup else "新！"]
			chip.icon = ProgressIcon.texture(id)
			chip.add_theme_color_override("font_color", color)
			chip.add_theme_color_override("font_hover_color", Color.WHITE)
			var bg := Color(0.10, 0.14, 0.20, 0.96) if is_dup else Color(0.14, 0.20, 0.28, 0.98)
			var border := color.darkened(0.2) if is_dup else color
			chip.add_theme_stylebox_override("normal", UiKit.panel_style(bg, border, 4, 1, 8))
			chip.add_theme_stylebox_override("hover", UiKit.panel_style(Color(0.18, 0.26, 0.36, 0.98), Color.WHITE, 4, 1, 8))
			chip.pressed.connect(func(): select_card(id, true, true))
		_draw_result_flow.add_child(chip)

# ------------------------------------------------------------------ 一级分类导航栏

func _refresh_group_bar() -> void:
	for child in _group_bar.get_children():
		_group_bar.remove_child(child)
		child.queue_free()
	_group_buttons.clear()

	var contract_count := ContractPool.entries().size()
	var reward_count := ContractPool.reward_count()
	for grp: String in GROUP_ORDER:
		if grp == "已退池" and not _groups_map.has("已退池"):
			continue
		var btn := UiKit.ra_button(12, 28)
		btn.name = "GroupTab_" + grp
		var is_active: bool = grp == active_group
		if grp == "英雄":
			btn.text = "★ 英雄契约（%d 个契约 · %d 张奖励卡）" % [contract_count, reward_count]
			btn.add_theme_color_override("font_color", GOLD_ACCENT if not is_active else Color.WHITE)
		elif grp == "全部":
			btn.text = "全部常规（%d 张）" % _groups_map["全部"].size()
		else:
			btn.text = "%s（%d 张）" % [grp, _groups_map.get(grp, []).size()]

		var has_alert := false
		if grp != "英雄":
			for card in _groups_map.get(grp, []):
				var cid := str(card.id)
				if Upgrade.card(cid) or Upgrade.legend_unlock(cid):
					has_alert = true
					break
		_apply_tab_style(btn, is_active, grp == "英雄")
		Upgrade.mark(btn, has_alert)

		var target_grp: String = grp
		btn.pressed.connect(func(): set_group(target_grp))
		_group_buttons[grp] = btn
		_group_bar.add_child(btn)

func _apply_tab_style(btn: Button, active: bool, is_hero: bool) -> void:
	if active:
		var bg := Color(0.28, 0.21, 0.09, 0.98) if is_hero else Color(0.14, 0.30, 0.46, 0.98)
		var border := GOLD_ACCENT if is_hero else UiKit.RA_CYAN
		var sb := UiKit.ra_style(bg, border, 4, 8, true)
		sb.border_width_bottom = 2
		btn.add_theme_stylebox_override("normal", sb)
		btn.add_theme_stylebox_override("hover", sb)
		btn.add_theme_color_override("font_color", Color.WHITE)
	else:
		var bg := Color(0.14, 0.11, 0.08, 0.92) if is_hero else UiKit.RA_TILE
		var border := Color(0.55, 0.42, 0.18, 0.9) if is_hero else Color(0.18, 0.32, 0.44, 0.9)
		btn.add_theme_stylebox_override("normal", UiKit.ra_style(bg, border, 4, 8, false))
		btn.add_theme_stylebox_override("hover", UiKit.ra_style(UiKit.RA_TILE_HI, GOLD_ACCENT if is_hero else UiKit.RA_CYAN, 4, 8, false))
		btn.add_theme_color_override("font_color", GOLD_ACCENT if is_hero else UiKit.RA_TEXT)

# ------------------------------------------------------------------ 筛选与卡片网格

func _sync_filter_button_styles() -> void:
	for key in _slot_buttons:
		var btn: Button = _slot_buttons[key]
		var on: bool = key == slot_filter
		btn.add_theme_stylebox_override("normal", UiKit.ra_style(
			Color(0.14, 0.30, 0.46, 0.98) if on else UiKit.RA_TILE,
			UiKit.RA_CYAN if on else Color(0.18, 0.30, 0.42, 0.9), 3, 6, false))
		btn.add_theme_color_override("font_color", Color.WHITE if on else UiKit.RA_TEXT)
	for key in _rarity_buttons:
		var btn: Button = _rarity_buttons[key]
		var on: bool = key == rarity_filter
		var col: Color = CardScope.RARITY_COLORS.get(key, UiKit.COL_TEXT)
		btn.add_theme_stylebox_override("normal", UiKit.ra_style(
			Color(0.16, 0.24, 0.34, 0.98) if on else UiKit.RA_TILE,
			col if on else Color(0.18, 0.30, 0.42, 0.9), 3, 6, false))
		btn.add_theme_color_override("font_color", col)

func _has_active_filters() -> bool:
	return not search_query.is_empty() or slot_filter != "all" or rarity_filter != "all" or status_filter != "all" or sort_mode != "default"

func _clear_filters_if_hiding(id: String) -> void:
	var card := GameData.get_skill(id)
	if card.is_empty():
		return
	if not _card_matches_filters(card):
		reset_filters()

func _card_matches_filters(card: Dictionary) -> bool:
	var cid := str(card.get("id", ""))
	if slot_filter != "all" and str(card.get("type", "")) != slot_filter:
		return false
	if rarity_filter != "all" and str(card.get("rarity", "common")) != rarity_filter:
		return false
	var owned := MetaProgress.skill_unlocked(cid)
	match status_filter:
		"actionable":
			if not (Upgrade.card(cid) or Upgrade.legend_unlock(cid)):
				return false
		"owned":
			if not owned:
				return false
		"unowned":
			if owned:
				return false
		"new":
			if not NewContent.card(cid):
				return false
	if not search_query.is_empty():
		var q := search_query.to_lower()
		var rank := Academy.card_rank(MetaProgress, cid) if owned else 0
		var haystack := "%s %s %s %s %s" % [
			str(card.get("name", "")),
			cid,
			CardScope.description(card),
			str(card.get("units", "")),
			Academy.skill_description(card, rank),
		]
		if not haystack.to_lower().contains(q):
			return false
	return true

func _sort_cards(cards: Array) -> Array:
	var list := cards.duplicate()
	list.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		var aid := str(a.id)
		var bid := str(b.id)
		var a_owned := MetaProgress.skill_unlocked(aid)
		var b_owned := MetaProgress.skill_unlocked(bid)
		var a_rar := int(RARITY_ORDER.get(str(a.get("rarity", "common")), 1))
		var b_rar := int(RARITY_ORDER.get(str(b.get("rarity", "common")), 1))
		var a_rank := Academy.card_rank(MetaProgress, aid) if a_owned else -1
		var b_rank := Academy.card_rank(MetaProgress, bid) if b_owned else -1
		var a_alert := 1 if (Upgrade.card(aid) or Upgrade.legend_unlock(aid)) else 0
		var b_alert := 1 if (Upgrade.card(bid) or Upgrade.legend_unlock(bid)) else 0
		match sort_mode:
			"rarity":
				if a_rar != b_rar:
					return a_rar > b_rar
			"rank":
				if a_rank != b_rank:
					return a_rank > b_rank
				if a_rar != b_rar:
					return a_rar > b_rar
			"unowned":
				if a_owned != b_owned:
					return not a_owned
				if a_rar != b_rar:
					return a_rar > b_rar
			_:
				if a_alert != b_alert:
					return a_alert > b_alert
				if a_rar != b_rar:
					return a_rar > b_rar
				if a_owned != b_owned:
					return a_owned
		return str(a.get("name", aid)) < str(b.get("name", bid))
	)
	return list

func _rebuild_catalog_entries() -> void:
	var prev_scroll := catalog_scroll.scroll_vertical
	for child in _catalog_content.get_children():
		_catalog_content.remove_child(child)
		child.queue_free()
	_entry_nodes.clear()
	_section_toggles.clear()
	_section_grids.clear()
	_section_meta.clear()
	_active_grid = null
	_passive_grid = null

	var base_list: Array = _groups_map.get(active_group, [])
	var filtered: Array = []
	for card in base_list:
		if _card_matches_filters(card):
			filtered.append(card)
	filtered = _sort_cards(filtered)

	_match_count_label.text = "显示 %d / %d 张" % [filtered.size(), base_list.size()]
	_reset_filter_btn.visible = _has_active_filters()

	# 若当前选中卡不在任何常规卡中，自动选中首张匹配卡
	if selected_card.is_empty() or GameData.get_skill(selected_card).is_empty():
		if not filtered.is_empty():
			selected_card = str(filtered[0].id)
		elif not base_list.is_empty():
			selected_card = str(base_list[0].id)
	else:
		# 切换分类后若选中卡不属于当前分类，优先选中当前分类第一张以便立即培养
		var in_base := false
		for card in base_list:
			if str(card.id) == selected_card:
				in_base = true
				break
		if not in_base and not filtered.is_empty():
			selected_card = str(filtered[0].id)
			preview_rank = -1
		elif not in_base and not base_list.is_empty():
			selected_card = str(base_list[0].id)
			preview_rank = -1

	if filtered.is_empty():
		var empty_panel := UiKit.make_panel(Color(0.06, 0.08, 0.11, 0.9), Color(0.24, 0.34, 0.46, 0.7), 6, 1, 16)
		_catalog_content.add_child(empty_panel)
		var ec := VBoxContainer.new()
		ec.add_theme_constant_override("separation", 8)
		empty_panel.add_child(ec)
		ec.add_child(UiKit.make_label("当前筛选条件下没有匹配的技能卡。", 15, UiKit.COL_TEXT))
		var reset_btn := UiKit.make_button("重置全部筛选条件", 13)
		reset_btn.custom_minimum_size = Vector2(160, 34)
		reset_btn.pressed.connect(reset_filters)
		ec.add_child(reset_btn)
		return

	_compute_grid_columns()
	var active_cards := filtered.filter(func(c): return str(c.get("type", "")) == "active")
	var passive_cards := filtered.filter(func(c): return str(c.get("type", "")) == "passive")

	if not active_cards.is_empty():
		_active_grid = _add_section("active", "W 主动技能", "PoolEntries_active", active_cards)
	if not passive_cards.is_empty():
		_passive_grid = _add_section("passive", "被动技能", "PoolEntries_passive", passive_cards)

	catalog_scroll.scroll_vertical = prev_scroll

func _add_section(section_key: String, title: String, grid_name: String, cards: Array) -> GridContainer:
	var heading_row := HBoxContainer.new()
	heading_row.name = "SectionHeader_" + section_key
	heading_row.add_theme_constant_override("separation", 8)
	_catalog_content.add_child(heading_row)

	var toggle_btn := UiKit.ra_button(14, 30)
	toggle_btn.name = "SectionToggle_" + section_key
	toggle_btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
	toggle_btn.pressed.connect(func(): toggle_section(section_key))
	heading_row.add_child(toggle_btn)

	var line := UiKit.divider()
	line.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	line.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	heading_row.add_child(line)

	var grid := GridContainer.new()
	grid.name = grid_name
	grid.columns = _grid_columns
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grid.add_theme_constant_override("h_separation", 8)
	grid.add_theme_constant_override("v_separation", 8)
	_catalog_content.add_child(grid)

	for card in cards:
		var cid := str(card.id)
		var entry := PoolEntry.new()
		entry.setup(card, NewContent.card_name(cid), cid == selected_card)
		entry.pressed.connect(func(): select_card(cid, false, false))
		grid.add_child(entry)
		_entry_nodes[cid] = entry

	_section_toggles[section_key] = toggle_btn
	_section_grids[section_key] = grid
	_section_meta[section_key] = {"title": title, "count": cards.size()}
	_sync_section_visual(section_key)
	return grid

func _sync_section_visual(section_key: String) -> void:
	var collapsed := is_section_collapsed(section_key)
	var grid: GridContainer = _section_grids.get(section_key, null)
	if is_instance_valid(grid):
		grid.visible = not collapsed
	var toggle_btn: Button = _section_toggles.get(section_key, null)
	if is_instance_valid(toggle_btn):
		var meta: Dictionary = _section_meta.get(section_key, {})
		var title := str(meta.get("title", section_key))
		var count := int(meta.get("count", 0))
		toggle_btn.text = ("▸ %s（%d 张 · 已折叠）" if collapsed else "▾ %s（%d 张）") % [title, count]
		toggle_btn.tooltip_text = ("点击展开全部 %s" if collapsed else "点击折叠全部 %s，压缩列表空间") % title
		var bg := Color(0.11, 0.14, 0.20, 0.96) if collapsed else Color(0.08, 0.13, 0.19, 0.92)
		var border := UiKit.COL_GOLD.darkened(0.2) if collapsed else Color(0.24, 0.44, 0.62, 0.85)
		toggle_btn.add_theme_stylebox_override("normal", UiKit.ra_style(bg, border, 4, 8, false))
		toggle_btn.add_theme_stylebox_override("hover", UiKit.ra_style(UiKit.RA_TILE_HI, UiKit.RA_CYAN, 4, 8, false))
		toggle_btn.add_theme_color_override("font_color", UiKit.COL_GOLD if collapsed else UiKit.COL_ACCENT)

func _compute_grid_columns() -> void:
	var w := catalog_scroll.size.x
	if w <= 10.0:
		w = 880.0
	_grid_columns = clampi(int((w - 18.0) / 232.0), 1, 4)

func _update_grid_columns() -> void:
	var prev := _grid_columns
	_compute_grid_columns()
	if prev == _grid_columns:
		return
	if is_instance_valid(_active_grid):
		_active_grid.columns = _grid_columns
	if is_instance_valid(_passive_grid):
		_passive_grid.columns = _grid_columns

# ------------------------------------------------------------------ 右栏：卡牌详情与培养

func _refresh_inspector() -> void:
	var card := GameData.get_skill(selected_card)
	if card.is_empty():
		_card_title_label.text = "请选择一张技能卡"
		_card_scope_label.text = ""
		_rank_desc_label.text = _escape_bbcode("点击左侧任意技能卡，即可在此预览 0～3 级完整效果并进行升级或碎片兑换。")
		_card_demo_btn.disabled = true
		_upgrade_btn.disabled = true
		_upgrade_btn.text = "未选择技能卡"
		_upgrade_btn.icon = null
		_balance_hint_label.text = ""
		Upgrade.mark(_upgrade_btn, false)
		return

	var id := str(card.id)
	var owned := MetaProgress.skill_unlocked(id)
	var rank := Academy.card_rank(MetaProgress, id) if owned else 0
	var shown_rank := rank if preview_rank < 0 else clampi(preview_rank, 0, Academy.CARD_MAX_RANK)
	var rarity := str(card.get("rarity", "common"))
	var color := CardScope.rarity_color(card)

	_card_header_icon.texture = ProgressIcon.texture(id)
	_card_header_icon.modulate = Color.WHITE if owned else Color(0.8, 0.84, 0.9, 0.9)
	_card_header_frame.add_theme_stylebox_override("panel", UiKit.panel_style(Color(0.05, 0.07, 0.10, 0.98), color, 6, 2, 4))

	_card_title_label.text = NewContent.card_name(id)
	_card_title_label.add_theme_color_override("font_color", color)

	for child in _card_badges_row.get_children():
		_card_badges_row.remove_child(child)
		child.queue_free()
	_add_badge(PoolEntry.rarity_label(rarity), color)
	_add_badge("W 主动" if str(card.get("type", "")) == "active" else "被动", UiKit.COL_ACCENT_2)
	_add_badge(_card_group_key(card), UiKit.COL_TEXT)
	if owned:
		_add_badge("已满级 Lv.3" if rank >= Academy.CARD_MAX_RANK else "已持有 · Lv.%d / 3" % rank, UiKit.COL_OK if rank >= Academy.CARD_MAX_RANK else UiKit.COL_GOLD)
	else:
		_add_badge("未获得", UiKit.COL_DIM)

	var all_descs: Array[String] = []
	for r in range(Academy.CARD_MAX_RANK + 1):
		all_descs.append(Academy.skill_description(card, r))

	var scope_desc := CardScope.description(card)
	var scope_text := scope_desc if not scope_desc.is_empty() else "适用：所有可装配单位"
	var desc_has_scope := not scope_desc.is_empty() and all_descs[shown_rank].contains(scope_desc)
	_card_scope_label.text = scope_text
	_card_scope_label.visible = not desc_has_scope
	_card_demo_btn.disabled = false

	# 等级切换按钮条
	for r in range(_rank_buttons.size()):
		var rb := _rank_buttons[r]
		var is_current := owned and r == rank
		var is_shown := r == shown_rank
		rb.text = "Lv.%d%s" % [r, "·当前" if is_current else ""]
		rb.tooltip_text = all_descs[r]
		var bg := Color(0.14, 0.30, 0.46, 0.98) if is_shown else UiKit.RA_TILE
		var border := color if is_shown else (UiKit.COL_OK if is_current else Color(0.2, 0.32, 0.44, 0.9))
		rb.add_theme_stylebox_override("normal", UiKit.ra_style(bg, border, 4, 6, is_shown))
		rb.add_theme_color_override("font_color", Color.WHITE if is_shown else (UiKit.COL_OK if is_current else UiKit.RA_TEXT))

	_rank_desc_label.text = format_rank_diff_bbcode(all_descs, shown_rank, "#ffe38a")

	# 0~3 级成长对比明细（常规简短条目采用 2×2 双列网格大幅压缩纵向高度，长文案自动回退单列）
	var all_steps: Array[String] = []
	var max_step_len := 0
	for r in range(Academy.CARD_MAX_RANK + 1):
		var st := growth_step(card, r)
		all_steps.append(st)
		max_step_len = maxi(max_step_len, st.length())

	_growth_box.columns = 1 if max_step_len > 28 else 2
	for child in _growth_box.get_children():
		_growth_box.remove_child(child)
		child.queue_free()
	for r in range(Academy.CARD_MAX_RANK + 1):
		var step_panel := UiKit.make_panel(
			Color(0.10, 0.16, 0.24, 0.95) if r == shown_rank else Color(0.055, 0.072, 0.102, 0.85),
			color if r == shown_rank else Color(0.18, 0.26, 0.36, 0.7),
			4, 1, 5
		)
		step_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var prefix := "▶ " if r == shown_rank else ("✓ " if owned and r <= rank else "· ")
		var base_col := color if r == shown_rank else (UiKit.COL_TEXT if owned and r <= rank else UiKit.COL_DIM)
		var diff_hex := "#ffffff" if r == shown_rank else ("#ffe38a" if owned and r <= rank else "#c8d6e5")
		var lbl := _make_diff_rich_label(12, base_col)
		lbl.name = "GrowthStepLabel_%d" % r
		lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		lbl.text = _escape_bbcode(prefix) + format_rank_diff_bbcode(all_steps, r, diff_hex)
		step_panel.add_child(lbl)
		_growth_box.add_child(step_panel)

	# 培养 / 兑换操作按钮（严格标明资源图标、名称和数量）
	var maxed := owned and rank >= Academy.CARD_MAX_RANK
	var next_cost := Academy.card_upgrade_cost(id, rank)
	var exchange_cost := int(Academy.EXCHANGE.get(rarity, 0))
	var shards := int(MetaProgress.academy.get("card_shards", 0))
	var cores := int(MetaProgress.balance("cores"))

	if owned:
		if maxed:
			_upgrade_btn.text = "技能 3 级 · 已满级"
			_upgrade_btn.disabled = true
			_upgrade_btn.icon = null
			_balance_hint_label.text = "该技能已培养至最高等级，所有适用单位均可享受满级效果。"
		else:
			_upgrade_btn.text = "升级至 Lv.%d · %d 战略核心" % [rank + 1, next_cost]
			_upgrade_btn.disabled = cores < next_cost
			_upgrade_btn.icon = CostIcon.texture("cores")
			_balance_hint_label.text = "当前战略核心：%d（本次升级需要 %d 战略核心）" % [cores, next_cost]
	else:
		if exchange_cost > 0:
			_upgrade_btn.text = "碎片兑换解锁 · %d 兑换碎片" % exchange_cost
			_upgrade_btn.disabled = shards < exchange_cost
			_upgrade_btn.icon = CostIcon.texture("card_shards")
			_balance_hint_label.text = "当前兑换碎片：%d（直接兑换需要 %d 兑换碎片，也可通过抽卡获得）" % [shards, exchange_cost]
		else:
			_upgrade_btn.text = "通过技能卡池抽取获得"
			_upgrade_btn.disabled = true
			_upgrade_btn.icon = null
			_balance_hint_label.text = "普通与稀有技能卡可通过每日免费单抽、技能券或钻石抽取获得。"
	Upgrade.mark(_upgrade_btn, Upgrade.card(id) or Upgrade.legend_unlock(id))

func _add_badge(badge_text: String, color: Color) -> void:
	var p := UiKit.make_panel(Color(0.08, 0.11, 0.16, 0.95), color.darkened(0.25), 3, 1, 4)
	var l := UiKit.make_label(badge_text, 11, color)
	p.add_child(l)
	_card_badges_row.add_child(p)

func _on_upgrade_or_redeem_pressed() -> void:
	if selected_card.is_empty():
		return
	var action := "level" if MetaProgress.skill_unlocked(selected_card) else "redeem"
	if Academy.purchase(MetaProgress, action, selected_card):
		preview_rank = -1

# ------------------------------------------------------------------ 英雄契约双栏

func _refresh_hero_workspace() -> void:
	var entries := ContractPool.entries()
	var owned_count := ContractPool.owned_count(MetaProgress)
	var completed_count := 0
	for row in entries:
		if _contract_complete(str(row.hero_id)):
			completed_count += 1
	_hero_summary_label.text = "英雄契约（%d 个） · 已开启 %d · 已完成 %d" % [entries.size(), owned_count, completed_count]

	var valid_heroes: Array = []
	for row in entries:
		valid_heroes.append(str(row.hero_id))
	if selected_hero.is_empty() or not valid_heroes.has(selected_hero):
		selected_hero = str(valid_heroes[0]) if not valid_heroes.is_empty() else ""

	for child in _hero_list_box.get_children():
		_hero_list_box.remove_child(child)
		child.queue_free()

	var shards := int(MetaProgress.academy.get("card_shards", 0))
	var cost := ContractPool.cost()
	for row in entries:
		var hid := str(row.hero_id)
		var cid := str(row.id)
		var is_sel := hid == selected_hero
		var is_owned := ContractPool.owned(MetaProgress, row)
		var is_done := _contract_complete(hid)
		var hero_name := str(Academy.HEROES.get(hid, hid))

		var btn := Button.new()
		btn.name = "HeroContractSelect_" + hid
		btn.custom_minimum_size = Vector2(0, 62)
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var bg := Color(0.22, 0.17, 0.09, 0.98) if is_sel else Color(0.095, 0.105, 0.135, 0.95)
		var border := GOLD_ACCENT if is_sel else (Color(0.55, 0.44, 0.22, 0.85) if is_owned else Color(0.22, 0.28, 0.36, 0.85))
		var normal := UiKit.panel_style(bg, border, 5, 2 if is_sel else 1, 0)
		btn.add_theme_stylebox_override("normal", normal)
		btn.add_theme_stylebox_override("hover", UiKit.panel_style(Color(0.24, 0.19, 0.11, 0.98), Color.WHITE, 5, 1, 0))
		btn.add_theme_stylebox_override("pressed", UiKit.panel_style(Color(0.28, 0.21, 0.11, 0.98), GOLD_ACCENT, 5, 2, 0))

		var margin := MarginContainer.new()
		margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
		margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		margin.add_theme_constant_override("margin_left", 8)
		margin.add_theme_constant_override("margin_right", 8)
		margin.add_theme_constant_override("margin_top", 6)
		margin.add_theme_constant_override("margin_bottom", 6)
		btn.add_child(margin)

		var hbox := HBoxContainer.new()
		hbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
		hbox.add_theme_constant_override("separation", 10)
		margin.add_child(hbox)

		var icon := TextureRect.new()
		icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
		icon.texture = ProgressIcon.texture(cid)
		icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		icon.custom_minimum_size = Vector2(42, 42)
		ProgressIcon.shine(icon)
		hbox.add_child(icon)

		var vinfo := VBoxContainer.new()
		vinfo.mouse_filter = Control.MOUSE_FILTER_IGNORE
		vinfo.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		vinfo.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		vinfo.add_theme_constant_override("separation", 2)
		hbox.add_child(vinfo)

		var title_lbl := UiKit.make_label("%s · %s" % [str(row.name), hero_name], 14, GOLD_ACCENT)
		title_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		vinfo.add_child(title_lbl)

		var state_text := ""
		var state_col := UiKit.COL_DIM
		if is_done:
			state_text = "✓ 已完成 · 2 张专属卡已解锁"
			state_col = UiKit.COL_OK
		elif is_owned:
			state_text = "进行中 · 任务 %d / 3" % _contract_done_tasks(hid)
			state_col = UiKit.COL_ACCENT_2
		elif shards >= cost:
			state_text = "未开启 · 碎片充足可开启（%d 碎片）" % cost
			state_col = GOLD_ACCENT
		else:
			state_text = "未开启 · 抽卡或 %d 碎片开启" % cost
			state_col = UiKit.COL_DIM
		var state_lbl := UiKit.make_label(state_text, 11, state_col)
		state_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		vinfo.add_child(state_lbl)

		var has_hero_card_upgrade := false
		for reward_id in row.get("cards", []):
			if Upgrade.card(str(reward_id)):
				has_hero_card_upgrade = true
				break
		Upgrade.mark(btn, has_hero_card_upgrade)

		var target_hid := hid
		btn.pressed.connect(func(): select_hero(target_hid))
		_hero_list_box.add_child(btn)

	# 右栏仅渲染当前选中英雄契约详情
	for child in _hero_detail_host.get_children():
		_hero_detail_host.remove_child(child)
		child.queue_free()

	if selected_hero.is_empty():
		return
	if selected_hero == "E2":
		var panel := FurnacePanel.new()
		panel.name = "HeroContract_E2"
		panel.demo_requested.connect(func(c: String, u: String): demo_requested.emit(c, u))
		_hero_detail_host.add_child(panel)
		panel.refresh()
	else:
		var hero_panel := ExpansionPanel.new()
		hero_panel.name = "HeroContract_" + selected_hero
		hero_panel.demo_requested.connect(func(c: String, u: String): demo_requested.emit(c, u))
		_hero_detail_host.add_child(hero_panel)
		hero_panel.refresh(selected_hero)

func _contract_complete(hero_id: String) -> bool:
	if hero_id == "E2":
		return bool(MetaProgress.academy.get("furnace_complete", false))
	return bool(MetaProgress.academy.get("hero_contracts", {}).get(hero_id, {}).get("complete", false))

func _contract_done_tasks(hero_id: String) -> int:
	if hero_id == "E2":
		var tasks: Dictionary = MetaProgress.academy.get("furnace_tasks", {})
		var c := 0
		if bool(tasks.get("takedown", false)):
			c += 1
		if float(tasks.get("damage", 0)) >= 10000.0:
			c += 1
		if bool(tasks.get("peace", false)):
			c += 1
		return c
	var quest: Dictionary = MetaProgress.academy.get("hero_contracts", {}).get(hero_id, {})
	if quest.is_empty() or not ExpansionContracts.GOALS.has(hero_id):
		return 0
	var goals: Array = ExpansionContracts.GOALS[hero_id]
	var count := 0
	if float(quest.get("first", 0)) >= float(goals[0]):
		count += 1
	if float(quest.get("second", 0)) >= float(goals[1]):
		count += 1
	if bool(quest.get("win", false)):
		count += 1
	return count

# ------------------------------------------------------------------ 样式与成长文案工具

func _style_free_draw_button(btn: Button, active: bool) -> void:
	if active:
		btn.add_theme_stylebox_override("normal", UiKit.panel_style(Color(0.11, 0.26, 0.19), Color(0.42, 0.90, 0.58), 5, 1, 8))
		btn.add_theme_stylebox_override("hover", UiKit.panel_style(Color(0.15, 0.34, 0.24), Color(0.65, 1.0, 0.78), 5, 1, 8))
		btn.add_theme_color_override("font_color", Color(0.86, 1.0, 0.90))
	else:
		btn.add_theme_stylebox_override("normal", UiKit.panel_style(Color(0.10, 0.115, 0.145), Color(0.20, 0.24, 0.30), 5, 1, 8))
		btn.add_theme_color_override("font_color", Color(0.46, 0.50, 0.56))

func _style_primary_draw_button(btn: Button) -> void:
	btn.add_theme_stylebox_override("normal", UiKit.panel_style(Color(0.16, 0.26, 0.39), Color(0.55, 0.80, 1.0), 5, 2, 8))
	btn.add_theme_stylebox_override("hover", UiKit.panel_style(Color(0.22, 0.36, 0.52), Color(0.80, 0.95, 1.0), 5, 2, 8))
	btn.add_theme_stylebox_override("pressed", UiKit.panel_style(Color(0.14, 0.40, 0.64), Color.WHITE, 5, 2, 8))
	btn.add_theme_stylebox_override("disabled", UiKit.panel_style(Color(0.10, 0.115, 0.145), Color(0.20, 0.24, 0.30), 5, 1, 8))

static func _split_clauses(text: String) -> PackedStringArray:
	var out := PackedStringArray()
	var buf := ""
	for i in text.length():
		var ch := text[i]
		if ch == "，" or ch == "。" or ch == "；" or ch == "\n":
			var trimmed := buf.strip_edges()
			if not trimmed.is_empty():
				out.append(trimmed)
			buf = ""
		else:
			buf += ch
	var last := buf.strip_edges()
	if not last.is_empty():
		out.append(last)
	return out

static func _compact_expansion_growth_step(card: Dictionary, r: int) -> String:
	var all_clauses: Array[PackedStringArray] = []
	for rank_i in range(Academy.CARD_MAX_RANK + 1):
		var body := _split_rank_prefix(Academy.skill_description(card, rank_i))[1]
		all_clauses.append(_split_clauses(body))
	var cur := all_clauses[r]
	var kept := PackedStringArray()
	for idx in cur.size():
		var clause := cur[idx]
		var differs := false
		for other_r in range(Academy.CARD_MAX_RANK + 1):
			if other_r == r:
				continue
			if idx >= all_clauses[other_r].size() or all_clauses[other_r][idx] != clause:
				differs = true
				break
		if differs:
			kept.append(clause)
	if kept.is_empty():
		return "%d 级 %s" % [r, _split_rank_prefix(Academy.skill_description(card, r))[1]]
	return "%d 级 %s" % [r, " · ".join(kept)]

static func growth_step(card: Dictionary, r: int) -> String:
	if card.get("expansion", false):
		return _compact_expansion_growth_step(card, r)
	if card.has("objective_by_rank"):
		return "%d 级 %d 次" % [r, int(card.objective_by_rank[r])]
	var id: String = str(card.id)
	if id == "ap_tesla_chain":
		return "%d 级 主伤害 +%s%% · 分支 %s%% · 冷却 %s 秒" % [
			r,
			Academy.skill_number(card.primary_bonus_by_rank[r] * 100),
			Academy.skill_number(card.branch_by_rank[r] * 100),
			Ability.cooldown_text(Ability.cooldown_at_rank(card, r)),
		]
	var seconds: bool = id == "ap_buoy" or str(card.get("effect", "")) == "stun"
	var value := float(card.duration if str(card.get("effect", "")) == "stun" else card.value) * Academy.card_strength(r, card)
	if str(card.get("effect", "")) in ["defense_buff", "passive_armor"]:
		value = value / (1.0 + value)
	if id == "ap_shock_pulse":
		return "%d 级 攻击力 %s%% · 冷却 %s 秒" % [
			r,
			Academy.skill_number(value * 100),
			Ability.cooldown_text(Ability.cooldown_at_rank(card, r)),
		]
	var step := "%d 级 %s%s" % [r, Academy.skill_number(value if seconds else value * 100), " 秒" if seconds else "%"]
	if card.has("cooldown_by_rank"):
		step += " · 冷却 %s 秒" % Ability.cooldown_text(Ability.cooldown_at_rank(card, r))
	if id == "ap_twin":
		step += " · 校射窗口 " + Unit.FactionCards.twin_summary(r)
	if id == "ap_slope":
		step += " · 加速 %d%%" % roundi(Unit.FactionCards.slope_speed(r) * 100)
	if id == "ps_contact":
		step += " · 视野 %s 秒 · 冷却 %d 秒" % [Ability.cooldown_text(Unit.FactionCards.contact_seconds(r)), Unit.FactionCards.contact_cooldown(r)]
	return step

static func _make_diff_rich_label(font_size: int, color: Color) -> RichTextLabel:
	var rtl := RichTextLabel.new()
	rtl.bbcode_enabled = true
	rtl.fit_content = true
	rtl.scroll_active = false
	rtl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	rtl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rtl.add_theme_font_size_override("normal_font_size", font_size)
	rtl.add_theme_color_override("default_color", color)
	return rtl

static func _escape_bbcode(s: String) -> String:
	return s.replace("[", "[lb]")

static func _is_ascii_digit(ch: String) -> bool:
	if ch.is_empty():
		return false
	var code := ch.unicode_at(0)
	return code >= 48 and code <= 57

static func _is_ascii_letter(ch: String) -> bool:
	if ch.is_empty():
		return false
	var code := ch.unicode_at(0)
	return (code >= 65 and code <= 90) or (code >= 97 and code <= 122)

static func _is_diff_space(tok: String) -> bool:
	return tok == " " or tok == "　" or tok == "\t" or tok == "\n" or tok == "\r"

static func _is_number_token(tok: String) -> bool:
	if tok.is_empty():
		return false
	var start := 1 if (tok[0] == "+" or tok[0] == "-") else 0
	if start >= tok.length():
		return false
	return _is_ascii_digit(tok[start])

static func _mark_slash_rank_series(tokens: PackedStringArray, rank_index: int, diff_flags: Array[bool]) -> void:
	if rank_index < 0 or rank_index > Academy.CARD_MAX_RANK:
		return
	var n := tokens.size()
	var i := 0
	while i + 6 < n:
		var sep := tokens[i + 1]
		if (sep == "／" or sep == "/") and tokens[i + 3] == sep and tokens[i + 5] == sep:
			var boundary_ok := (i == 0 or tokens[i - 1] != sep) and (i + 7 >= n or tokens[i + 7] != sep)
			if boundary_ok and _is_number_token(tokens[i]) and _is_number_token(tokens[i + 2]) and _is_number_token(tokens[i + 4]) and _is_number_token(tokens[i + 6]):
				diff_flags[i + rank_index * 2] = true
				i += 7
				continue
		i += 1

static func _split_rank_prefix(text: String) -> Array[String]:
	if text.begins_with("Lv.") and text.length() > 3 and _is_ascii_digit(text[3]):
		var j := 3
		while j < text.length() and _is_ascii_digit(text[j]):
			j += 1
		while j < text.length() and (text[j] == " " or text[j] == "　"):
			j += 1
		return [text.substr(0, j), text.substr(j)]
	var k := 0
	while k < text.length() and _is_ascii_digit(text[k]):
		k += 1
	if k > 0 and k < text.length():
		var rest := k
		while rest < text.length() and (text[rest] == " " or text[rest] == "　"):
			rest += 1
		if rest < text.length() and text[rest] == "级":
			var j := rest + 1
			while j < text.length() and (text[j] == " " or text[j] == "　"):
				j += 1
			return [text.substr(0, j), text.substr(j)]
	return ["", text]

static func _diff_tokens(text: String) -> PackedStringArray:
	var tokens := PackedStringArray()
	var n := text.length()
	var i := 0
	while i < n:
		var ch := text[i]
		var prev_is_digit := not tokens.is_empty() and _is_ascii_digit(tokens[tokens.size() - 1].right(1))
		if _is_ascii_digit(ch) or ((ch == "+" or ch == "-") and not prev_is_digit and i + 1 < n and _is_ascii_digit(text[i + 1])):
			var j := i + 1
			while j < n and _is_ascii_digit(text[j]):
				j += 1
			if j + 1 < n and text[j] == "." and _is_ascii_digit(text[j + 1]):
				j += 1
				while j < n and _is_ascii_digit(text[j]):
					j += 1
			if j < n and text[j] == "%":
				j += 1
			tokens.append(text.substr(i, j - i))
			i = j
		elif _is_ascii_letter(ch):
			var j := i + 1
			while j < n and _is_ascii_letter(text[j]):
				j += 1
			tokens.append(text.substr(i, j - i))
			i = j
		else:
			tokens.append(ch)
			i += 1
	return tokens

static func _mark_non_lcs(a: PackedStringArray, b: PackedStringArray, diff_flags: Array[bool]) -> void:
	var m := a.size()
	var n := b.size()
	if m == 0:
		return
	if n == 0:
		for i in m:
			diff_flags[i] = true
		return
	var cols := n + 1
	var dp := PackedInt32Array()
	dp.resize((m + 1) * cols)
	for i in range(m - 1, -1, -1):
		var row_off := i * cols
		var next_off := (i + 1) * cols
		var ai := a[i]
		for j in range(n - 1, -1, -1):
			if ai == b[j]:
				dp[row_off + j] = dp[next_off + j + 1] + 1
			else:
				var down := dp[next_off + j]
				var right := dp[row_off + j + 1]
				dp[row_off + j] = down if down >= right else right
	var matched: Array[bool] = []
	matched.resize(m)
	var i := 0
	var j := 0
	while i < m and j < n:
		if a[i] == b[j]:
			matched[i] = true
			i += 1
			j += 1
		elif dp[(i + 1) * cols + j] >= dp[i * cols + j + 1]:
			i += 1
		else:
			j += 1
	for k in m:
		if not matched[k]:
			diff_flags[k] = true

static func format_rank_diff_bbcode(texts: Array[String], index: int, highlight_hex: String = "#ffe38a") -> String:
	if index < 0 or index >= texts.size():
		return ""
	if texts.size() <= 1:
		return _escape_bbcode(texts[index])
	var prefixes: Array[String] = []
	var bodies: Array[String] = []
	for t in texts:
		var parts := _split_rank_prefix(t)
		prefixes.append(parts[0])
		bodies.append(parts[1])
	var tokens := _diff_tokens(bodies[index])
	var tlen := tokens.size()
	var diff_flags: Array[bool] = []
	diff_flags.resize(tlen)
	for j in texts.size():
		if j == index:
			continue
		if bodies[j] == bodies[index]:
			continue
		_mark_non_lcs(tokens, _diff_tokens(bodies[j]), diff_flags)
	_mark_slash_rank_series(tokens, index, diff_flags)
	var out := _escape_bbcode(prefixes[index])
	var idx := 0
	while idx < tlen:
		if not diff_flags[idx]:
			var start := idx
			while idx < tlen and not diff_flags[idx]:
				idx += 1
			out += _escape_bbcode("".join(tokens.slice(start, idx)))
		else:
			var start := idx
			while idx < tlen and diff_flags[idx]:
				idx += 1
			var lead := start
			while lead < idx and _is_diff_space(tokens[lead]):
				lead += 1
			var trail := idx
			while trail > lead and _is_diff_space(tokens[trail - 1]):
				trail -= 1
			if lead > start:
				out += _escape_bbcode("".join(tokens.slice(start, lead)))
			if trail > lead:
				var seg := _escape_bbcode("".join(tokens.slice(lead, trail)))
				if highlight_hex.is_empty():
					out += "[u]%s[/u]" % seg
				else:
					out += "[color=%s][u]%s[/u][/color]" % [highlight_hex, seg]
			if trail < idx:
				out += _escape_bbcode("".join(tokens.slice(trail, idx)))
	return out
