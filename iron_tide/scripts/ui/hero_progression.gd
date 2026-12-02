extends ScrollContainer

const Parameters=preload("res://scripts/rules/progression_parameters.gd")
const Academy = preload("res://scripts/rules/academy.gd")
const Portraits = preload("res://scripts/ui/hero_portraits.gd")
const Showcase = preload("res://scripts/ui/unit_showcase.gd")
const Icon = preload("res://scripts/ui/progression_icon.gd")
const HoldUpgrade = preload("res://scripts/ui/hold_upgrade_button.gd")
const Upgrade=preload("res://scripts/ui/progression_upgrade.gd")

## 纯矢量 4px 纤细进度槽（替代厚重默认 ProgressBar）
class HeroMiniGauge extends Control:
	var ratio: float = 0.0:
		set(v):
			var clamped := clampf(v, 0.0, 1.0)
			if not is_equal_approx(ratio, clamped):
				ratio = clamped
				queue_redraw()
	var fill_color: Color = Color(0.28, 0.78, 1.0, 0.96)

	func _init(col: Color = Color(0.28, 0.78, 1.0, 0.96)) -> void:
		fill_color = col
		custom_minimum_size = Vector2(60, 6)
		size_flags_horizontal = Control.SIZE_EXPAND_FILL
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		if size.x <= 4.0:
			return
		var h := 4.0
		var y := (size.y - h) * 0.5
		draw_rect(Rect2(Vector2(0.0, y), Vector2(size.x, h)), Color(0.07, 0.13, 0.20, 0.95), true)
		var fill_w := size.x * ratio
		if fill_w > 1.0:
			draw_rect(Rect2(Vector2(0.0, y), Vector2(fill_w, h)), fill_color, true)

const WIDE_BREAKPOINT := 960.0

var bookmarks = preload("res://scripts/ui/progression_bookmarks.gd").new()
var contract_panel:=preload("res://scripts/ui/furnace_contract_panel.gd").new()
var expansion_contract:=preload("res://scripts/ui/expansion_contract_panel.gd").new()
var selected := ""
var picker := OptionButton.new()
var portrait_switch := UiKit.make_button("", 12)
var pixel_skin_switch := UiKit.make_button("", 12)
var hero_grid := GridContainer.new()
var hero_buttons:Dictionary={}
var preview := Showcase.new()
var talent_demo:=preload("res://scripts/ui/hero_talent_demo.gd").new()
var trial := CheckButton.new()
var skin_description := Label.new()
var progress_label := preload("res://scripts/ui/hero_production_requirement.gd").new()
var affinity := Label.new()
var reward_toggle := Button.new()
var reward_panel := VBoxContainer.new()
var reward_page := OptionButton.new()
var reward_list := Label.new()
const REWARD_PAGE_SIZE := 10
var firepower := HoldUpgrade.new()
var health := HoldUpgrade.new()
var chronicle_self_label := Label.new()
var outfit := Button.new()
var survival := Button.new()
var survival_detail := RichTextLabel.new()
var escort := Button.new()
var escort_detail := RichTextLabel.new()
var escort_title:Label
var survival_title:Label
var equipment=preload("res://scripts/ui/hero_equipment.gd").new()

# 方案 B+：左侧英雄侧边栏 + 右侧全高 4 子界面切换（彻底消灭内嵌滚条与截断）
var active_subpage := "overview" # overview / talents / loadout / contract
var _root_shell := VBoxContainer.new()
var _wide_split := HBoxContainer.new()
var _narrow_stack := VBoxContainer.new()
var _sidebar_panel: PanelContainer
var _sidebar_scroll: ScrollContainer
var _sidebar_count_label: Label
var _search_input: LineEdit
var _filter_mode := "all" # all / actionable / locked
var _filter_buttons: Dictionary = {}

var _main_panel: PanelContainer
var _header_bar: HBoxContainer
var _hero_name_label: Label
var _hero_sub_label: Label
var _subtab_bar := HBoxContainer.new()
var _subtab_buttons: Dictionary = {}
var _subpage_host := VBoxContainer.new()

# 4 个全高子界面容器（均无内部嵌套滚动条！）
var _page_overview := VBoxContainer.new()
var _page_talents := VBoxContainer.new()
var _page_loadout := VBoxContainer.new()
var _page_contract := VBoxContainer.new()

var _overview_split := BoxContainer.new()
var _talents_split := BoxContainer.new()
var _affinity_gauge := HeroMiniGauge.new(Color(0.96, 0.76, 0.28, 0.98))
var _firepower_gauge := HeroMiniGauge.new(Color(0.26, 0.78, 1.0, 0.96))
var _health_gauge := HeroMiniGauge.new(Color(0.32, 0.88, 0.54, 0.96))
var _training_row := BoxContainer.new()

var _escort_rank_badge: Label
var _survival_rank_badge: Label
var _escort_pills: HBoxContainer
var _survival_pills: HBoxContainer
var _contract_empty_hint: PanelContainer
var _is_narrow_layout := false
var _layout_initialized := false

func _make_card(border := Color(0.18, 0.36, 0.56, 0.78), bg := Color(0.055, 0.086, 0.130, 0.97), pad := 10) -> PanelContainer:
	var p := PanelContainer.new()
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = border
	s.set_border_width_all(1)
	s.border_width_top = 2
	s.set_corner_radius_all(8)
	s.content_margin_left = pad
	s.content_margin_right = pad
	s.content_margin_top = maxi(6, pad - 2)
	s.content_margin_bottom = maxi(6, pad - 2)
	p.add_theme_stylebox_override("panel", s)
	return p

func _style_filter_pill(btn: Button, active: bool) -> void:
	btn.add_theme_font_size_override("font_size", 11)
	btn.custom_minimum_size = Vector2(0, 24)
	var bg := Color(0.10, 0.25, 0.40, 0.96) if active else Color(0.06, 0.10, 0.16, 0.92)
	var bd := Color(0.28, 0.78, 1.0, 0.95) if active else Color(0.16, 0.28, 0.42, 0.75)
	btn.add_theme_stylebox_override("normal", UiKit.panel_style(bg, bd, 4, 1, 5))
	btn.add_theme_stylebox_override("hover", UiKit.panel_style(Color(0.14, 0.30, 0.46, 0.98), Color(0.45, 0.85, 1.0), 4, 1, 5))
	btn.add_theme_stylebox_override("pressed", UiKit.panel_style(Color(0.12, 0.28, 0.44, 0.98), Color(0.55, 0.90, 1.0), 4, 1, 5))
	btn.add_theme_color_override("font_color", Color.WHITE if active else UiKit.COL_DIM)

func _style_subtab(btn: Button, active: bool, gold := false) -> void:
	btn.add_theme_font_size_override("font_size", 13)
	btn.custom_minimum_size = Vector2(108, 32)
	var bg := (Color(0.24, 0.17, 0.07, 0.96) if gold else Color(0.10, 0.26, 0.42, 0.96)) if active else Color(0.055, 0.092, 0.145, 0.92)
	var bd := (Color(0.96, 0.74, 0.24, 0.98) if gold else Color(0.32, 0.82, 1.0, 0.98)) if active else (Color(0.58, 0.42, 0.16, 0.75) if gold else Color(0.18, 0.32, 0.48, 0.72))
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = bd
	s.set_border_width_all(1)
	if active:
		s.border_width_bottom = 2
	s.set_corner_radius_all(6)
	s.content_margin_left = 10
	s.content_margin_right = 10
	s.content_margin_top = 4
	s.content_margin_bottom = 4
	var hov := s.duplicate()
	hov.bg_color = bg.lightened(0.08)
	btn.add_theme_stylebox_override("normal", s)
	btn.add_theme_stylebox_override("hover", hov)
	btn.add_theme_stylebox_override("pressed", s)
	btn.add_theme_stylebox_override("focus", hov)
	btn.add_theme_stylebox_override("disabled", s)
	var text_col := Color.WHITE if active else (Color("#fde047") if gold else UiKit.COL_TEXT)
	btn.add_theme_color_override("font_color", text_col)
	btn.add_theme_color_override("font_hover_color", Color.WHITE)
	btn.add_theme_color_override("font_disabled_color", Color.WHITE if active else UiKit.COL_DIM)

func _style_hero_button(btn: Button, is_selected: bool, unlocked: bool) -> void:
	var bg := Color(0.095, 0.22, 0.35, 0.98) if is_selected else (Color(0.068, 0.108, 0.162, 0.95) if unlocked else Color(0.050, 0.074, 0.112, 0.82))
	var bd := Color(0.32, 0.80, 1.0, 0.98) if is_selected else (Color(0.16, 0.29, 0.44, 0.72) if unlocked else Color(0.13, 0.19, 0.27, 0.65))
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = bd
	s.set_border_width_all(1)
	if is_selected:
		s.border_width_left = 4
	s.set_corner_radius_all(6)
	s.content_margin_left = 8
	s.content_margin_right = 8
	s.content_margin_top = 4
	s.content_margin_bottom = 4
	var hov := s.duplicate()
	hov.bg_color = bg.lightened(0.08)
	hov.border_color = Color(0.42, 0.84, 1.0, 0.95)
	btn.add_theme_stylebox_override("normal", s)
	btn.add_theme_stylebox_override("hover", hov)
	btn.add_theme_stylebox_override("pressed", s)
	btn.add_theme_stylebox_override("focus", hov)
	btn.add_theme_color_override("font_color", Color.WHITE if is_selected else (UiKit.COL_TEXT if unlocked else UiKit.COL_DIM))
	btn.add_theme_color_override("font_pressed_color", Color.WHITE)

func _ready() -> void:
	horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO

	_root_shell.name = "HeroProgressionRoot"
	_root_shell.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_root_shell.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_root_shell.add_theme_constant_override("separation", 6)
	add_child(_root_shell)

	_root_shell.add_child(picker)
	picker.hide()

	_wide_split.name = "HeroWorkspaceSplit"
	_wide_split.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_wide_split.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_wide_split.add_theme_constant_override("separation", 10)
	_root_shell.add_child(_wide_split)

	_narrow_stack.name = "HeroNarrowStack"
	_narrow_stack.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_narrow_stack.add_theme_constant_override("separation", 8)
	_narrow_stack.visible = false
	_root_shell.add_child(_narrow_stack)

	_build_sidebar()
	_build_main_workspace()

	_wide_split.add_child(_sidebar_panel)
	_wide_split.add_child(_main_panel)

	picker.item_selected.connect(func(index):
		_cancel_training_hold()
		bookmarks.remember(self)
		selected = picker.get_item_metadata(index)
		bookmarks.set_value("hero", selected)
		bookmarks.save()
		refresh()
		bookmarks.restore(self, "hero/" + selected))
	trial.toggled.connect(_try_skin)
	firepower.purchase = _purchase.bind("firepower")
	health.purchase = _purchase.bind("health")
	outfit.pressed.connect(_purchase.bind("skin"))
	portrait_switch.pressed.connect(_switch_portrait)
	pixel_skin_switch.pressed.connect(_switch_pixel_skin)
	escort.pressed.connect(_purchase.bind("escort"))
	survival.pressed.connect(_purchase.bind("survival"))

	set_subpage("overview")
	resized.connect(_apply_responsive_layout)
	_apply_responsive_layout()

func _build_sidebar() -> void:
	_sidebar_panel = _make_card(Color(0.20, 0.42, 0.64, 0.82), Color(0.048, 0.076, 0.118, 0.98), 8)
	_sidebar_panel.name = "HeroSidebar"
	_sidebar_panel.custom_minimum_size = Vector2(248, 0)
	_sidebar_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL

	var col := VBoxContainer.new()
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.size_flags_vertical = Control.SIZE_EXPAND_FILL
	col.add_theme_constant_override("separation", 6)
	_sidebar_panel.add_child(col)

	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 6)
	col.add_child(head)
	var title := UiKit.make_label("英雄侧栏", 15, UiKit.COL_ACCENT_2)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(title)
	_sidebar_count_label = UiKit.make_label("", 12, UiKit.COL_DIM)
	_sidebar_count_label.name = "HeroUnlockCount"
	head.add_child(_sidebar_count_label)

	_search_input = LineEdit.new()
	_search_input.name = "HeroSearchInput"
	_search_input.placeholder_text = "筛英雄名 / 兵种…"
	_search_input.clear_button_enabled = true
	_search_input.custom_minimum_size = Vector2(0, 28)
	_search_input.add_theme_font_size_override("font_size", 12)
	_search_input.add_theme_stylebox_override("normal", UiKit.panel_style(Color(0.04, 0.07, 0.11, 0.96), Color(0.18, 0.34, 0.50, 0.78), 4, 1, 6))
	_search_input.add_theme_stylebox_override("focus", UiKit.panel_style(Color(0.05, 0.09, 0.15, 0.98), Color(0.32, 0.78, 1.0, 0.95), 4, 1, 6))
	_search_input.text_changed.connect(func(_t: String): _apply_sidebar_filter())
	col.add_child(_search_input)

	var filter_row := HBoxContainer.new()
	filter_row.add_theme_constant_override("separation", 4)
	col.add_child(filter_row)
	for entry in [["all", "全部"], ["actionable", "可升级"], ["locked", "未解锁"]]:
		var key: String = entry[0]
		var btn := Button.new()
		btn.name = "HeroFilter_" + key
		btn.text = entry[1]
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		btn.pressed.connect(func():
			_filter_mode = key
			_refresh_filter_buttons()
			_apply_sidebar_filter())
		filter_row.add_child(btn)
		_filter_buttons[key] = btn
	_refresh_filter_buttons()

	_sidebar_scroll = UiKit.make_scroll(false)
	_sidebar_scroll.name = "HeroSidebarScroll"
	_sidebar_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_sidebar_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	col.add_child(_sidebar_scroll)

	hero_grid.columns = 1
	hero_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hero_grid.add_theme_constant_override("h_separation", 6)
	hero_grid.add_theme_constant_override("v_separation", 5)
	_sidebar_scroll.add_child(hero_grid)

func _build_main_workspace() -> void:
	_main_panel = _make_card(Color(0.18, 0.36, 0.56, 0.78), Color(0.048, 0.075, 0.115, 0.97), 10)
	_main_panel.name = "HeroMainWorkspace"
	_main_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_main_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL

	var main_col := VBoxContainer.new()
	main_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	main_col.size_flags_vertical = Control.SIZE_EXPAND_FILL
	main_col.add_theme_constant_override("separation", 8)
	_main_panel.add_child(main_col)

	# 顶部融合行：当前英雄名 + 立绘切换 + 4 枚子界面切换胶囊（合并一行，不新增额外 Bar！）
	_header_bar = HBoxContainer.new()
	_header_bar.name = "HeroHeaderSubtabBar"
	_header_bar.add_theme_constant_override("separation", 8)
	main_col.add_child(_header_bar)

	_hero_name_label = UiKit.make_label("英雄养成", 20, Color.WHITE)
	_header_bar.add_child(_hero_name_label)

	_hero_sub_label = UiKit.make_label("", 12, UiKit.COL_ACCENT_2)
	_hero_sub_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_header_bar.add_child(_hero_sub_label)

	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_header_bar.add_child(spacer)

	_subtab_bar.name = "HeroSubtabBar"
	_subtab_bar.add_theme_constant_override("separation", 6)
	_header_bar.add_child(_subtab_bar)

	for spec in [
		["overview", "档案与训练"],
		["talents", "专属天赋"],
		["loadout", "技能与装配"],
		["contract", "英雄契约"],
	]:
		var key: String = spec[0]
		var btn := Button.new()
		btn.name = "HeroSubtab_" + key
		btn.text = spec[1]
		btn.pressed.connect(set_subpage.bind(key))
		_subtab_bar.add_child(btn)
		_subtab_buttons[key] = btn

	main_col.add_child(UiKit.divider())

	# 子界面内容宿主（全高铺满，零嵌套滚动条！）
	_subpage_host.name = "HeroSubpageHost"
	_subpage_host.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_subpage_host.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_subpage_host.add_theme_constant_override("separation", 8)
	main_col.add_child(_subpage_host)

	_build_page_overview()
	_build_page_talents()
	_build_page_loadout()
	_build_page_contract()

	_subpage_host.add_child(_page_overview)
	_subpage_host.add_child(_page_talents)
	_subpage_host.add_child(_page_loadout)
	_subpage_host.add_child(_page_contract)
	_page_talents.visible = false
	_page_loadout.visible = false
	_page_contract.visible = false

func _build_page_overview() -> void:
	_page_overview.name = "HeroSubpage_overview"
	_page_overview.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_page_overview.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_page_overview.add_theme_constant_override("separation", 8)

	# 解锁与出场条件（完整保留鼠标悬浮模型预览链接）
	var prog_box := UiKit.make_panel(Color(0.045, 0.088, 0.118, 0.90), Color(0.18, 0.42, 0.54, 0.65), 6, 1, 8)
	prog_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_page_overview.add_child(prog_box)
	progress_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	progress_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	prog_box.add_child(progress_label)

	_overview_split.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_overview_split.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_overview_split.add_theme_constant_override("separation", 12)
	_page_overview.add_child(_overview_split)

	# 左栏：大号模型展示台 + 皮肤切换
	var stage_card := _make_card(Color(0.18, 0.38, 0.56, 0.72), Color(0.045, 0.075, 0.115, 0.96), 10)
	stage_card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	stage_card.size_flags_vertical = Control.SIZE_EXPAND_FILL
	stage_card.size_flags_stretch_ratio = 0.95
	_overview_split.add_child(stage_card)

	var stage_col := VBoxContainer.new()
	stage_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	stage_col.size_flags_vertical = Control.SIZE_EXPAND_FILL
	stage_col.add_theme_constant_override("separation", 6)
	stage_card.add_child(stage_col)

	preview.hero_gallery = true
	preview.size_flags_vertical = Control.SIZE_EXPAND_FILL
	stage_col.add_child(preview)

	var drag_hint := UiKit.make_label("左键点击暂停 · 按住左右拖动查看朝向", 12, UiKit.COL_DIM)
	drag_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	stage_col.add_child(drag_hint)

	var skin_bar := UiKit.make_panel(Color(0.04, 0.068, 0.105, 0.94), Color(0.18, 0.34, 0.50, 0.72), 6, 1, 8)
	stage_col.add_child(skin_bar)
	var skin_col := VBoxContainer.new()
	skin_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	skin_col.add_theme_constant_override("separation", 5)
	skin_bar.add_child(skin_col)
	portrait_switch.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	portrait_switch.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	portrait_switch.alignment = HORIZONTAL_ALIGNMENT_LEFT
	portrait_switch.custom_minimum_size = Vector2(0, 30)
	skin_col.add_child(portrait_switch)
	pixel_skin_switch.name = "SwitchHeroPixelSkin"
	pixel_skin_switch.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pixel_skin_switch.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	pixel_skin_switch.alignment = HORIZONTAL_ALIGNMENT_LEFT
	pixel_skin_switch.custom_minimum_size = Vector2(0, 30)
	skin_col.add_child(pixel_skin_switch)
	trial.add_theme_font_size_override("font_size", 13)
	skin_col.add_child(trial)
	outfit.add_theme_font_size_override("font_size", 13)
	outfit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	outfit.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	outfit.custom_minimum_size.y = 32
	skin_col.add_child(outfit)
	skin_description.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	skin_description.add_theme_font_size_override("font_size", 12)
	skin_description.add_theme_color_override("font_color", UiKit.COL_DIM)
	skin_col.add_child(skin_description)

	# 右栏：英雄训练 + 好感度 + 保存恢复示意
	var right_col := VBoxContainer.new()
	right_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right_col.size_flags_vertical = Control.SIZE_EXPAND_FILL
	right_col.size_flags_stretch_ratio = 1.05
	right_col.add_theme_constant_override("separation", 10)
	_overview_split.add_child(right_col)

	# 1. 英雄训练卡（火力 & 生命并排）
	var train_card := _make_card(Color(0.22, 0.44, 0.66, 0.80), Color(0.052, 0.084, 0.128, 0.96), 10)
	right_col.add_child(train_card)
	var train_col := VBoxContainer.new()
	train_col.add_theme_constant_override("separation", 8)
	train_card.add_child(train_col)
	var t_head := HBoxContainer.new()
	train_col.add_child(t_head)
	var t_title := UiKit.make_label("英雄训练（支持长按连续升级）", 15, UiKit.COL_ACCENT_2)
	t_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	t_head.add_child(t_title)
	t_head.add_child(UiKit.make_label("与本体改造叠加生效", 12, UiKit.COL_DIM))

	_training_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_training_row.add_theme_constant_override("separation", 10)
	train_col.add_child(_training_row)
	for pair in [[firepower, _firepower_gauge], [health, _health_gauge]]:
		var wrap := VBoxContainer.new()
		wrap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		wrap.add_theme_constant_override("separation", 5)
		var btn: Button = pair[0]
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		wrap.add_child(btn)
		wrap.add_child(pair[1])
		_training_row.add_child(wrap)

	chronicle_self_label.name = "ChronicleSelfBonusLabel"
	chronicle_self_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	chronicle_self_label.add_theme_font_size_override("font_size", 12)
	train_col.add_child(chronicle_self_label)

	# 2. 好感度卡（全宽舒展，奖励表按需展开）
	var aff_card := _make_card(Color(0.20, 0.38, 0.56, 0.72), Color(0.052, 0.084, 0.128, 0.96), 10)
	right_col.add_child(aff_card)
	var aff_col := VBoxContainer.new()
	aff_col.add_theme_constant_override("separation", 6)
	aff_card.add_child(aff_col)
	var aff_head := HBoxContainer.new()
	aff_head.add_theme_constant_override("separation", 8)
	aff_col.add_child(aff_head)
	affinity.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	affinity.add_theme_font_size_override("font_size", 13)
	affinity.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	aff_head.add_child(affinity)
	reward_toggle.text = "预览好感度奖励 ▾"
	reward_toggle.toggle_mode = true
	reward_toggle.add_theme_font_size_override("font_size", 12)
	reward_toggle.custom_minimum_size = Vector2(128, 28)
	aff_head.add_child(reward_toggle)

	aff_col.add_child(_affinity_gauge)
	var help := UiKit.make_label("好感经验　出场 +10　击杀 +5　助攻 +2　参战获胜 +20。升级奖励在结算时自动发放。", 12, UiKit.COL_DIM)
	help.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	aff_col.add_child(help)

	aff_col.add_child(reward_panel)
	reward_panel.add_theme_constant_override("separation", 6)
	reward_panel.hide()
	reward_panel.add_child(reward_page)
	reward_list.add_theme_font_size_override("font_size", 12)
	reward_list.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	reward_panel.add_child(reward_list)
	for first in range(1, Academy.AFFINITY_CAP + 1, REWARD_PAGE_SIZE):
		reward_page.add_item("Lv.%d ～ %d" % [first, mini(first + REWARD_PAGE_SIZE - 1, Academy.AFFINITY_CAP)])
	reward_toggle.toggled.connect(func(open: bool):
		reward_panel.visible = open
		reward_toggle.text = "收起好感度奖励 ▴" if open else "预览好感度奖励 ▾"
		if open:
			_show_current_rewards())
	reward_page.item_selected.connect(_show_reward_page)

	# 3. 保存恢复机制示意（保持原节点名与懒加载）
	var cont_card := _make_card(Color(0.16, 0.32, 0.48, 0.68), Color(0.050, 0.080, 0.122, 0.95), 10)
	right_col.add_child(cont_card)
	var cont_col := VBoxContainer.new()
	cont_col.add_theme_constant_override("separation", 6)
	cont_card.add_child(cont_col)
	var cont_head := HBoxContainer.new()
	cont_col.add_child(cont_head)
	var cont_lbl := UiKit.make_label("战局状态连续性示意（存读档机制）", 13, UiKit.COL_ACCENT_2)
	cont_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cont_head.add_child(cont_lbl)
	var continuity_toggle := UiKit.make_button("查看保存恢复示意", 12)
	continuity_toggle.name = "ContinuityDemoToggle"
	continuity_toggle.toggle_mode = true
	continuity_toggle.custom_minimum_size = Vector2(140, 28)
	cont_head.add_child(continuity_toggle)
	var continuity_host := VBoxContainer.new()
	continuity_host.name = "ContinuityDemoHost"
	cont_col.add_child(continuity_host)
	continuity_host.hide()
	continuity_toggle.toggled.connect(func(open: bool):
		if open and continuity_host.get_child_count() == 0:
			var demo = preload("res://scripts/ui/state_continuity_demo.gd").new()
			demo.name = "StateContinuityDemo"
			continuity_host.add_child(demo)
		continuity_host.visible = open
		continuity_toggle.text = "收起保存恢复示意" if open else "查看保存恢复示意")

func _build_talent_column(parent: Control, kind: String) -> Dictionary:
	var panel := _make_card(Color(0.20, 0.42, 0.64, 0.80), Color(0.052, 0.084, 0.128, 0.97), 10)
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	parent.add_child(panel)

	var box := VBoxContainer.new()
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	box.size_flags_vertical = Control.SIZE_EXPAND_FILL
	box.add_theme_constant_override("separation", 6)
	panel.add_child(box)

	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", 6)
	box.add_child(header)

	var title_lbl := UiKit.make_label("英雄专属天赋", 15, UiKit.COL_ACCENT_2)
	title_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(title_lbl)

	var rank_badge := UiKit.make_label("Lv.0", 13, Color("#7dd3fc"))
	header.add_child(rank_badge)

	var preview_btn := UiKit.make_button("▶ 演示", 12)
	preview_btn.custom_minimum_size = Vector2(68, 26)
	preview_btn.pressed.connect(func():
		var t_idx := 0 if kind == "escort" else 1
		talent_demo.talent.select(t_idx)
		talent_demo.talent.item_selected.emit(t_idx))
	header.add_child(preview_btn)

	var pills := HBoxContainer.new()
	pills.add_theme_constant_override("separation", 4)
	pills.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	box.add_child(pills)

	# 直接平铺完整富文本，不套内部 ScrollContainer，彻底杜绝滚中滚与半行截断！
	var detail: RichTextLabel = escort_detail if kind == "escort" else survival_detail
	detail.bbcode_enabled = true
	detail.fit_content = true
	detail.scroll_active = false
	detail.mouse_filter = Control.MOUSE_FILTER_IGNORE
	detail.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	detail.size_flags_vertical = Control.SIZE_EXPAND_FILL
	detail.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	detail.add_theme_font_size_override("normal_font_size", 13)
	box.add_child(detail)

	var upgrade_btn: Button = escort if kind == "escort" else survival
	upgrade_btn.custom_minimum_size = Vector2(0, 38)
	upgrade_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	upgrade_btn.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	upgrade_btn.add_theme_font_size_override("font_size", 13)
	box.add_child(upgrade_btn)

	return {"title": title_lbl, "badge": rank_badge, "pills": pills}

func _build_page_talents() -> void:
	_page_talents.name = "HeroSubpage_talents"
	_page_talents.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_page_talents.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_page_talents.add_theme_constant_override("separation", 10)

	# 上半：双天赋左右并列完整展开（0 内嵌滚动条！）
	_talents_split.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_talents_split.add_theme_constant_override("separation", 10)
	_page_talents.add_child(_talents_split)

	var b0 := _build_talent_column(_talents_split, "escort")
	escort_title = b0.title
	_escort_rank_badge = b0.badge
	_escort_pills = b0.pills

	var b1 := _build_talent_column(_talents_split, "survival")
	survival_title = b1.title
	_survival_rank_badge = b1.badge
	_survival_pills = b1.pills

	# 下半：全宽完整天赋演示舞台（不再被下方契约挤成半截！）
	var demo_card := _make_card(Color(0.20, 0.40, 0.60, 0.78), Color(0.042, 0.072, 0.110, 0.97), 10)
	demo_card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	demo_card.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_page_talents.add_child(demo_card)
	demo_card.add_child(talent_demo)

func _build_page_loadout() -> void:
	_page_loadout.name = "HeroSubpage_loadout"
	_page_loadout.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_page_loadout.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_page_loadout.add_theme_constant_override("separation", 10)
	_page_loadout.add_child(equipment)

func _build_page_contract() -> void:
	_page_contract.name = "HeroSubpage_contract"
	_page_contract.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_page_contract.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_page_contract.add_theme_constant_override("separation", 10)

	_page_contract.add_child(contract_panel)
	_page_contract.add_child(expansion_contract)

	_contract_empty_hint = _make_card(Color(0.20, 0.38, 0.55, 0.70), Color(0.055, 0.085, 0.125, 0.94), 14)
	var empty_col := VBoxContainer.new()
	empty_col.add_theme_constant_override("separation", 6)
	_contract_empty_hint.add_child(empty_col)
	empty_col.add_child(UiKit.make_label("当前英雄无独立英雄契约", 16, UiKit.COL_ACCENT_2))
	var empty_desc := UiKit.make_label("该英雄通过远征招募或本体累计生产解锁与成长，可在「档案与训练」和「专属天赋」中强化全部能力。", 13, UiKit.COL_DIM)
	empty_desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	empty_col.add_child(empty_desc)
	_contract_empty_hint.hide()
	_page_contract.add_child(_contract_empty_hint)

func set_subpage(page_key: String) -> void:
	if page_key not in ["overview", "talents", "loadout", "contract"]:
		page_key = "overview"
	active_subpage = page_key
	scroll_vertical = 0
	if not _is_narrow_layout:
		_page_overview.visible = active_subpage == "overview"
		_page_talents.visible = active_subpage == "talents"
		_page_loadout.visible = active_subpage == "loadout"
		_page_contract.visible = active_subpage == "contract"
		_root_shell.reset_size()
	_refresh_subtab_styles()

func _refresh_subtab_styles() -> void:
	var has_contract := contract_panel.visible or expansion_contract.visible
	for key: String in _subtab_buttons:
		var btn: Button = _subtab_buttons[key]
		var active := active_subpage == key
		_style_subtab(btn, active, key == "contract" and has_contract)
		btn.disabled = active and not _is_narrow_layout
	if _subtab_buttons.has("talents") and not selected.is_empty():
		var talent_dot := Upgrade.hero_talent(selected, "escort") or Upgrade.hero_talent(selected, "survival")
		Upgrade.mark(_subtab_buttons["talents"], talent_dot)
	if _subtab_buttons.has("loadout") and not selected.is_empty():
		var slot_flags := Upgrade.skill_slots(selected, true)
		Upgrade.mark(_subtab_buttons["loadout"], bool(slot_flags.get("active", false)) or bool(slot_flags.get("passive", false)))
	if _subtab_buttons.has("contract") and not selected.is_empty():
		var contract_btn: Button = _subtab_buttons["contract"]
		contract_btn.text = "炉火契约" if selected == "E2" else ("英雄契约" if has_contract else "契约（无）")
		var c_dot := false
		if contract_panel.visible:
			c_dot = contract_panel.find_children("UpgradeDot", "Control", true, false).any(func(n): return n.visible)
		elif expansion_contract.visible:
			c_dot = expansion_contract.find_children("UpgradeDot", "Control", true, false).any(func(n): return n.visible)
		Upgrade.mark(contract_btn, c_dot)

func _reparent_to(node: Control, target: Control) -> void:
	if node.get_parent() == target:
		return
	if node.get_parent() != null:
		node.get_parent().remove_child(node)
	target.add_child(node)

func _apply_responsive_layout() -> void:
	var w := size.x if size.x > 0.0 else get_viewport_rect().size.x
	var want_narrow := w > 0.0 and w < WIDE_BREAKPOINT

	if _layout_initialized and want_narrow == _is_narrow_layout:
		return
	_layout_initialized = true
	_is_narrow_layout = want_narrow

	if want_narrow:
		_wide_split.visible = false
		_narrow_stack.visible = true
		hero_grid.columns = 2
		_sidebar_panel.custom_minimum_size = Vector2(0, 0)
		_sidebar_scroll.custom_minimum_size = Vector2(0, 220)
		_overview_split.vertical = true
		_talents_split.vertical = true
		_training_row.vertical = true
		_subtab_bar.visible = false
		_escort_pills.visible = false
		_survival_pills.visible = false
		_page_overview.visible = true
		_page_contract.visible = true
		_page_loadout.visible = true
		_page_talents.visible = true
		_reparent_to(_sidebar_panel, _narrow_stack)
		_reparent_to(_page_overview, _narrow_stack)
		_reparent_to(_page_contract, _narrow_stack)
		_reparent_to(_page_loadout, _narrow_stack)
		_reparent_to(_page_talents, _narrow_stack)
	else:
		_narrow_stack.visible = false
		_wide_split.visible = true
		hero_grid.columns = 1
		_sidebar_panel.custom_minimum_size = Vector2(248, 0)
		_sidebar_scroll.custom_minimum_size = Vector2(0, 0)
		_overview_split.vertical = false
		_talents_split.vertical = false
		_training_row.vertical = false
		_subtab_bar.visible = true
		_escort_pills.visible = true
		_survival_pills.visible = true
		_reparent_to(_sidebar_panel, _wide_split)
		_wide_split.move_child(_sidebar_panel, 0)
		_reparent_to(_page_overview, _subpage_host)
		_reparent_to(_page_talents, _subpage_host)
		_reparent_to(_page_loadout, _subpage_host)
		_reparent_to(_page_contract, _subpage_host)
		set_subpage(active_subpage)

func _refresh_filter_buttons() -> void:
	for key: String in _filter_buttons:
		_style_filter_pill(_filter_buttons[key], key == _filter_mode)

func _apply_sidebar_filter() -> void:
	var query := _search_input.text.strip_edges().to_lower() if is_instance_valid(_search_input) else ""
	for id: String in hero_buttons:
		var btn: Button = hero_buttons[id]
		var unlocked := Academy.hero_build_count(MetaProgress, id) >= Academy.hero_requirement(id)
		var actionable := Upgrade.hero(id)
		var mode_ok := true
		if _filter_mode == "actionable":
			mode_ok = actionable
		elif _filter_mode == "locked":
			mode_ok = not unlocked
		var text_ok := true
		if not query.is_empty():
			var h_name := str(Academy.HEROES.get(id, "")).to_lower()
			var u_name := str(GameData.get_unit(id).get("name", "")).to_lower()
			text_ok = h_name.contains(query) or u_name.contains(query) or id.to_lower().contains(query)
		btn.visible = mode_ok and text_ok

func _rebuild_rank_pills(container: HBoxContainer, kind: String, total_levels: int, current_rank: int, unlocked: bool) -> void:
	for child in container.get_children():
		container.remove_child(child)
		child.queue_free()
	var t_idx := 0 if kind == "escort" else 1
	for lv in total_levels:
		var is_active := unlocked and lv <= current_rank
		var is_cur := unlocked and lv == current_rank
		var is_next := unlocked and lv == current_rank + 1
		var pill := Button.new()
		pill.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		pill.custom_minimum_size = Vector2(0, 24)
		pill.add_theme_font_size_override("font_size", 11)
		if is_cur:
			pill.text = "Lv.%d 当前" % lv if total_levels <= 4 else "Lv.%d ★" % lv
		elif is_next:
			pill.text = "Lv.%d →" % lv
		elif is_active:
			pill.text = "Lv.%d ✓" % lv
		else:
			pill.text = "Lv.%d" % lv
		var bg := Color(0.05, 0.14, 0.10, 0.94) if is_active else (Color(0.18, 0.13, 0.06, 0.94) if is_next else Color(0.05, 0.08, 0.13, 0.88))
		var bd := Color(0.28, 0.86, 0.50, 0.98) if is_cur else (Color(0.16, 0.52, 0.30, 0.85) if is_active else (Color(0.92, 0.68, 0.20, 0.92) if is_next else Color(0.16, 0.24, 0.34, 0.72)))
		pill.add_theme_stylebox_override("normal", UiKit.panel_style(bg, bd, 4, 1, 3))
		pill.add_theme_stylebox_override("hover", UiKit.panel_style(bg.lightened(0.10), Color(0.45, 0.88, 1.0), 4, 1, 3))
		pill.add_theme_stylebox_override("pressed", UiKit.panel_style(bg.lightened(0.12), Color.WHITE, 4, 1, 3))
		pill.add_theme_color_override("font_color", Color.WHITE if is_cur else (Color("#86efac") if is_active else (Color("#fde047") if is_next else UiKit.COL_DIM)))
		pill.tooltip_text = "点击在下方演练舞台预览 Lv.%d 效果" % lv
		pill.pressed.connect(func():
			talent_demo.talent.select(t_idx)
			talent_demo.talent.item_selected.emit(t_idx)
			if lv < talent_demo.levels.item_count:
				talent_demo.levels.select(lv)
				talent_demo.levels.item_selected.emit(lv))
		container.add_child(pill)

func _purchase(action: String) -> bool:
	if not Academy.purchase(MetaProgress,action,selected):
		Events.emit_message("操作未完成，请检查解锁条件、余额或存档。",UiKit.COL_WARN)
		return false
	elif action == "skin":
		trial.button_pressed = MetaProgress.academy.get("hero_skin",{}).get(selected,false)
		refresh()
	return true

func _cancel_training_hold() -> void:
	firepower.cancel_hold()
	health.cancel_hold()

func _try_skin(enabled: bool) -> void:
	preview.actor.special.academy_hero = selected
	preview.actor.special.hero_skin = enabled
	if selected in ["MTNK","HTNK"]:
		preview.actor.special.hero_skin_pixel = Portraits.showing_driver(selected)
	elif selected in Academy.CLASSIC_PIXEL_SKIN_IDS:
		preview.actor.special.hero_skin_pixel = Academy.using_classic_pixel_skin(MetaProgress, selected)
	else:
		preview.actor.special.erase("hero_skin_pixel")
	if selected=="TTNK":preload("res://scripts/units/leizhu_art.gd").install_preview(preview.actor)
	if selected=="ORCA":preload("res://scripts/units/peregrine_visual.gd").install_preview(preview.actor)
	if selected=="TNKD":preload("res://scripts/units/tungsten_art.gd").install_preview(preview.actor)
	if selected=="TERROR":preload("res://scripts/units/sparkcore_art.gd").install_preview(preview.actor)
	preview.refresh_outfit()

func open_page() -> void:
	bookmarks.remember(self)
	_cancel_training_hold()
	var state := MetaProgress.academy
	var builds: Dictionary = state.get("hero_builds",{})
	var recent: Array = state.get("hero_recency",[])
	var ids := Academy.HEROES.keys().filter(func(id):return id not in Academy.Stars.IDS or int(builds.get(id,0))>0)
	ids.sort_custom(func(a,b):
		var count_a := Academy.hero_build_count(MetaProgress, a)
		var count_b := Academy.hero_build_count(MetaProgress, b)
		var unlocked_a := count_a >= Academy.hero_requirement(a)
		if unlocked_a != (count_b >= Academy.hero_requirement(b)): return unlocked_a
		var pos_a := recent.find(a)
		var pos_b := recent.find(b)
		if pos_a != pos_b: return pos_a >= 0 and (pos_b < 0 or pos_a < pos_b)
		if count_a != count_b: return count_a > count_b
		return a < b)
	picker.clear()
	for child in hero_grid.get_children():hero_grid.remove_child(child);child.queue_free()
	hero_buttons.clear()
	for id in ids:
		var locked := " · 未解锁" if Academy.hero_build_count(MetaProgress, id) < Academy.hero_requirement(id) else ""
		var unit_name:String=GameData.get_unit(id).name
		var hero_name:String=Academy.HEROES[id]
		picker.add_item((hero_name if unit_name==hero_name else "%s · %s"%[unit_name,hero_name])+locked)
		picker.set_item_metadata(picker.item_count-1,id)
		var button:=UiKit.make_button("", 12)
		button.icon=Portraits.texture(id)
		if id in Academy.Stars.IDS:
			button.draw.connect(Portraits.draw_button_name.bind(button,id))
		button.add_theme_constant_override("icon_max_width",44)
		button.alignment = HORIZONTAL_ALIGNMENT_LEFT
		button.name="HeroSelect_"+id;button.toggle_mode=true
		button.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		button.custom_minimum_size.y=48
		button.pressed.connect(_select_hero.bind(id))
		hero_grid.add_child(button);hero_buttons[id]=button
	if selected.is_empty():selected=str(bookmarks.get_value("hero",""))
	if not ids.has(selected):selected=ids[0]
	picker.select(ids.find(selected))
	bookmarks.set_value("hero",selected)
	refresh()
	bookmarks.restore(self,"hero/"+selected)

func _select_hero(id:String) -> void:
	for index in picker.item_count:
		if picker.get_item_metadata(index)==id:
			picker.select(index)
			picker.item_selected.emit(index)
			return

func _switch_portrait() -> void:
	if Portraits.choose_driver(selected, not Portraits.showing_driver(selected)):
		if hero_buttons.has(selected):
			hero_buttons[selected].icon = Portraits.texture(selected)
		portrait_switch.text = Portraits.switch_action(selected)
		if selected in ["MTNK","HTNK"] and preview.actor != null:
			if Portraits.showing_driver(selected) and not trial.button_pressed:
				trial.set_pressed_no_signal(true)
			_try_skin(trial.button_pressed)
			refresh()
	else:
		portrait_switch.text = "保存失败，点击重试"

func _switch_pixel_skin() -> void:
	var next := not Academy.using_classic_pixel_skin(MetaProgress, selected)
	if Academy.set_classic_pixel_skin(MetaProgress, selected, next):
		if next:
			if not trial.button_pressed:
				trial.set_pressed_no_signal(true)
			var unlocked := Academy.hero_build_count(MetaProgress, selected) >= Academy.hero_requirement(selected)
			if unlocked and not bool(MetaProgress.academy.get("hero_skin", {}).get(selected, false)):
				Academy.purchase(MetaProgress, "skin", selected)
		if preview.actor != null:
			_try_skin(trial.button_pressed)
		refresh()
	else:
		pixel_skin_switch.text = "保存失败，点击重试"

func _refresh_hero_buttons() -> void:
	var unlocked_total := 0
	for id:String in hero_buttons:
		var requirement:=Academy.hero_requirement(id)
		var count:=Academy.hero_build_count(MetaProgress,id)
		var is_unlocked := count >= requirement
		if is_unlocked:
			unlocked_total += 1
		var status:="已解锁" if is_unlocked else "未解锁 · %d / %d"%[count,requirement]
		var unit_name:String=GameData.get_unit(id).name
		if id in Academy.Stars.IDS:status+=" · 中立"
		if id=="ORCA":status+=" · 多机型合计"
		elif unit_name!=Academy.HEROES[id]:status+=" · "+unit_name
		var btn: Button = hero_buttons[id]
		btn.text=Academy.HEROES[id]+"\n"+status
		btn.set_pressed_no_signal(id==selected)
		_style_hero_button(btn, id==selected, is_unlocked)
		Upgrade.mark(btn,Upgrade.hero(id))
	if is_instance_valid(_sidebar_count_label):
		_sidebar_count_label.text = "%d / %d" % [unlocked_total, hero_buttons.size()]
	_apply_sidebar_filter()

func _reward_text(level:int) -> String:
	var reward:=Academy.affinity_reward(level)
	var parts:=PackedStringArray()
	for key in reward:
		parts.append("%d %s" % [reward[key],MetaProgress.currency_name(key)])
	return " ＋ ".join(parts)

func _show_current_rewards() -> void:
	var level:=Academy.affinity_level(int(MetaProgress.academy.get("affinity",{}).get(selected,0)))
	var page:=mini(level,Academy.AFFINITY_CAP-1)/REWARD_PAGE_SIZE
	reward_page.select(page)
	_show_reward_page(page)

func _show_reward_page(page:int) -> void:
	var reached:=Academy.affinity_level(int(MetaProgress.academy.get("affinity",{}).get(selected,0)))
	var first:=page*REWARD_PAGE_SIZE+1
	var rows:=PackedStringArray()
	for level in range(first,mini(first+REWARD_PAGE_SIZE,Academy.AFFINITY_CAP+1)):
		var status:="已发放" if level<=reached else ("下一级" if level==reached+1 else "未达到")
		rows.append("Lv.%d　%s　·　%s" % [level,_reward_text(level),status])
	reward_list.text="\n".join(rows)

func _training_button(button:Button,track:String,title:String,unlocked:bool) -> void:
	var level:=Academy.training_rank(MetaProgress.academy.get("hero_training",{}),selected,track)
	var cap:=Academy.training_cap(track)
	var cost:=Academy.hero_training_cost(level)
	var description:="%s Lv.%d/%d · +%s%%" % [title,level,cap,Academy.skill_number(Academy.training_percent(track,level))]
	if level<cap:description+="→+%s%%"%Academy.skill_number(Academy.training_percent(track,level+1))
	else:description+=" · 满级"
	button.disabled=not unlocked or level>=cap or MetaProgress.balance("credits")<cost
	var row:=button.get_node_or_null("TrainingPrice") as HBoxContainer
	if row==null:
		row=HBoxContainer.new()
		row.name="TrainingPrice"
		row.alignment=BoxContainer.ALIGNMENT_CENTER
		row.add_theme_constant_override("separation", 6)
		row.mouse_filter=Control.MOUSE_FILTER_IGNORE
		button.add_child(row)
		row.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		var label:=UiKit.make_label("",13)
		label.mouse_filter=Control.MOUSE_FILTER_IGNORE
		row.add_child(label)
		var price_label:=preload("res://scripts/ui/resource_cost_icon.gd").balance_label(row,"credits","",13,UiKit.COL_GOLD)
		price_label.mouse_filter=Control.MOUSE_FILTER_IGNORE
		price_label.get_parent().mouse_filter=Control.MOUSE_FILTER_IGNORE
	row.get_child(0).text=description
	var price_row:=row.get_child(1) as HBoxContainer
	price_row.visible=level<cap
	price_row.get_child(1).text="%d 军需券"%cost
	row.modulate=Color(0.65,0.65,0.65) if button.disabled else Color.WHITE
	button.accessibility_name=description+(" %d 军需券"%cost if level<cap else "")
	button.custom_minimum_size=Vector2(0.0, maxf(38.0, row.get_combined_minimum_size().y + 10.0))
	Upgrade.mark(button,false)
	var gauge := _firepower_gauge if track == "firepower" else _health_gauge
	gauge.ratio = float(level) / float(maxi(1, cap))

func refresh() -> void:
	_refresh_hero_buttons()
	if selected.is_empty():
		return
	var hero_title := str(Academy.HEROES.get(selected, selected))
	var unit_info := GameData.get_unit(selected)
	var unit_name := str(unit_info.get("name", selected))
	_hero_name_label.text = hero_title
	if selected in Academy.Stars.IDS:
		_hero_sub_label.text = "中立好莱坞英雄"
	elif selected == "ORCA":
		_hero_sub_label.text = "极地游隼 · 多机型合计解锁"
	elif unit_name != hero_title:
		_hero_sub_label.text = "%s英雄" % unit_name
	else:
		_hero_sub_label.text = "专属特种英雄"

	portrait_switch.visible = selected in Portraits.DRIVER_IDS
	if portrait_switch.visible:
		portrait_switch.disabled = not Portraits.driver_unlocked(selected)
		portrait_switch.text = Portraits.DRIVER_UNLOCK_HINT if portrait_switch.disabled else Portraits.switch_action(selected)
	var classic_inf_hero := selected in Academy.CLASSIC_PIXEL_SKIN_IDS
	pixel_skin_switch.visible = classic_inf_hero
	if pixel_skin_switch.visible:
		pixel_skin_switch.disabled = not Academy.classic_pixel_skin_unlocked(MetaProgress, selected)
		pixel_skin_switch.text = Academy.CLASSIC_PIXEL_UNLOCK_HINT if pixel_skin_switch.disabled else Academy.classic_pixel_switch_action(MetaProgress, selected)
	Upgrade.mark(escort,Upgrade.hero_talent(selected,"escort"))
	Upgrade.mark(survival,Upgrade.hero_talent(selected,"survival"))
	expansion_contract.refresh(selected)
	contract_panel.visible=selected=="E2"
	if contract_panel.visible:contract_panel.refresh()
	_contract_empty_hint.visible = not contract_panel.visible and not expansion_contract.visible
	equipment.refresh(selected)
	var state := MetaProgress.academy
	var builds := Academy.hero_build_count(MetaProgress,selected)
	var unlocked := builds >= Academy.hero_requirement(selected)
	var xp := int(state.get("affinity",{}).get(selected,0))
	var equipped := bool(state.get("hero_skin",{}).get(selected,false))
	var tank_hero:=selected in Unit.TankHero.IDS
	trial.visible=true
	outfit.visible=true
	skin_description.visible=true
	var skin_name:String={"TANY":"霓虹断线","BORIS":"汽水假日","FV":"雨幕放映师","HARV":"第九地磅","E1":"极夜哨兵","E2":"炉前赤卫","MTNK":"北辰 · 星铠","HTNK":"铁脊 · 熔炉"}.get(selected,"")
	var pixel_variant := (tank_hero and Portraits.showing_driver(selected)) or (classic_inf_hero and Academy.using_classic_pixel_skin(MetaProgress, selected))
	var display_skin_name := (skin_name + " · 经典像素风") if pixel_variant else skin_name
	talent_demo.show_hero(selected)
	var changed_hero:=preview.unit_id != selected
	if changed_hero:
		preview.show_unit(selected)
		trial.set_pressed_no_signal(equipped)
		_try_skin(equipped)
	elif (tank_hero or classic_inf_hero) and preview.actor != null and bool(preview.actor.special.get("hero_skin_pixel", false)) != pixel_variant:
		preview.actor.special.hero_skin_pixel = pixel_variant
		preview.refresh_outfit()
	trial.text = "试穿英雄装甲 · " + display_skin_name
	skin_description.text = "%s · %s" % [display_skin_name,MetaProgress.Cosmetics.HERO_SKIN_TEXT.get(selected,"")]
	if tank_hero:
		skin_description.text += "\n当前外观版本：经典像素风（驾驶员 NPC 头像专属；切回载具头像可换回高清硬表面 PBR 版）" if pixel_variant else "\n当前外观版本：高清硬表面 PBR（解锁并换用驾驶员 NPC 头像后切换为经典像素风版）"
	elif classic_inf_hero:
		skin_description.text += "\n当前外观：经典像素风（远征同行剧情获赠，可随时切回高清 3D）" if pixel_variant else "\n当前外观：高清 3D（随其完成任意一章远征同行委托后获赠经典像素风）"
	progress_label.show_requirement(selected,builds)
	var level:=Academy.affinity_level(xp)
	_affinity_gauge.ratio = 1.0 if level >= Academy.AFFINITY_CAP else float(xp % 100) / 100.0
	affinity.text="好感度 Lv.%d / %d" % [level,Academy.AFFINITY_CAP]
	if level<Academy.AFFINITY_CAP:
		affinity.text+="　·　本级经验 %d / 100　·　下一级 %s" % [xp%100,_reward_text(level+1)]
	else: affinity.text+="　·　全部奖励已发放"
	if reward_panel.visible:
		if changed_hero: _show_current_rewards()
		else: _show_reward_page(reward_page.selected)
	_training_button(firepower,"firepower","火力",unlocked)
	_training_button(health,"health","生命",unlocked)
	if ChroniclesCatalog.has_playable_hero(selected):
		var cb := ChroniclesProgress.hero_self_permanent_bonus(selected)
		chronicle_self_label.visible = true
		if bool(cb.get("has_any", false)):
			chronicle_self_label.add_theme_color_override("font_color", UiKit.COL_OK)
			chronicle_self_label.text = "列传自身永久加成（仅对%s本人生效 · 全模式统一）：攻击 +%d%% · 生命 +%d%% · 金鳞护盾/破盾 +%d%% · 龙卫截空 +%.1fs" % [
				Academy.HEROES.get(selected, selected),
				roundi((float(cb.get("attack_mult", 1.0)) - 1.0) * 100.0),
				roundi((float(cb.get("hp_mult", 1.0)) - 1.0) * 100.0),
				roundi((float(cb.get("shield_mult", 1.0)) - 1.0) * 100.0),
				float(cb.get("flak_extra_life", 0.0)),
			]
		else:
			chronicle_self_label.add_theme_color_override("font_color", UiKit.COL_DIM)
			chronicle_self_label.text = "列传自身永久加成：在「英雄列传」养成后仅对%s本人永久生效，且单位加成在列传与常规战场完全一致。" % Academy.HEROES.get(selected, selected)
	else:
		chronicle_self_label.visible = false
	outfit.text = ("当前英雄皮肤：%s　·　换回英雄原版" % display_skin_name) if equipped else ("当前英雄皮肤：原版　·　装备%s" % display_skin_name)
	outfit.disabled = not unlocked
	if selected in Academy.Stars.IDS:
		trial.hide();outfit.hide();skin_description.hide()
		_refresh_commando(unlocked)
		_refresh_subtab_styles()
		return
	if selected=="ORCA":
		_refresh_peregrine()
		_refresh_subtab_styles()
		return
	if selected=="TTNK":
		_refresh_leizhu()
		_refresh_subtab_styles()
		return
	if selected in ["TNKD","TERROR"]:
		_refresh_pair6(selected)
		_refresh_subtab_styles()
		return
	if selected in ["FV","HARV"]:
		_refresh_commando(unlocked)
		outfit.disabled=not unlocked or not state.get("hero_contracts",{}).get(selected,{}).get("complete",false)
		if outfit.disabled:outfit.text="完成英雄契约后可装备"+skin_name
		_refresh_subtab_styles()
		return
	if selected in Academy.Commandos.IDS:
		_refresh_commando(unlocked)
		_refresh_subtab_styles()
		return
	escort_title.text="英雄专属天赋 · 战术中枢" if tank_hero else "英雄专属天赋 · 随行护卫"
	survival_title.text="英雄专属天赋 · 重装生存" if tank_hero else "英雄专属天赋 · 战场生存"
	var talent:=clampi(int(state.get("hero_escort_ranks",{}).get(selected,0)),0,Academy.ESCORT_RANKS.size()-1)
	var maxed:=talent==Academy.ESCORT_RANKS.size()-1
	_escort_rank_badge.text = "Lv.%d / %d" % [talent, Academy.ESCORT_RANKS.size() - 1]
	_rebuild_rank_pills(_escort_pills, "escort", Unit.TankHero.COMMAND.size() if tank_hero else Academy.ESCORT_RANKS.size(), talent, unlocked)
	escort_detail.text="英雄自身射程 +1 格。英雄出厂时，%s护卫随队出厂并前往兵营集结点。\n当前 Lv.%d　%s" % [GameData.get_unit(selected).name,talent,Academy.escort_description(talent)]
	if not maxed: escort_detail.text+="\n下一级　"+Academy.escort_description(talent+1)
	if tank_hero:
		escort_detail.text="英雄自身射程 +1 格。\n"
		for i in Unit.TankHero.COMMAND.size():escort_detail.text+="Lv.%d　%s　%s\n" % [i,_talent_status(unlocked and i<=talent),Unit.TankHero.COMMAND[i]]
	escort.icon=Icon.texture("hero_command_"+selected if tank_hero else "hero_escort_"+selected)
	var escort_cost:=Academy.hero_talent_cost("escort",talent)
	escort.text=("解锁英雄后开启" if not unlocked else ("随行护卫已满级" if maxed else "强化护卫 · %d 战略核心" % escort_cost))
	if tank_hero:escort.text=("解锁英雄后开启" if not unlocked else ("战术中枢已满级" if maxed else "升级战术中枢 · %d 战略核心" % escort_cost))
	if escort.text.contains("战略核心"):escort.icon=preload("res://scripts/ui/resource_cost_icon.gd").texture("cores")
	escort.disabled=not unlocked or maxed or escort_cost<=0 or MetaProgress.balance("cores")<escort_cost
	var rank:=clampi(int(state.get("hero_survival_ranks",{}).get(selected,0)),0,Academy.SURVIVAL_STAGES.size()-1)
	_survival_rank_badge.text = "Lv.%d / %d" % [rank, Academy.SURVIVAL_STAGES.size() - 1]
	_rebuild_rank_pills(_survival_pills, "survival", Academy.SURVIVAL_STAGES.size(), rank, unlocked)
	var stages:=PackedStringArray()
	for i in Academy.SURVIVAL_STAGES.size():
		stages.append("Lv.%d　%s　%s" % [i,_talent_status(unlocked and i<=rank),(Unit.TankHero.DEFENSE if tank_hero else Academy.SURVIVAL_STAGES)[i]])
	survival_detail.text="\n".join(stages)
	survival.icon=Icon.texture("hero_survival_"+selected)
	var survival_cost:=Academy.hero_talent_cost("survival",rank)
	survival.text="解锁英雄后开启" if not unlocked else ("战场生存已满级" if rank==5 else "升级战场生存 · %d 战略核心" % survival_cost)
	if survival.text.contains("战略核心"):survival.icon=preload("res://scripts/ui/resource_cost_icon.gd").texture("cores")
	survival.disabled=not unlocked or rank==5 or survival_cost<=0 or MetaProgress.balance("cores")<survival_cost
	_refresh_subtab_styles()

static func _talent_status(active:bool) -> String:
	return "[color=#%s]%s[/color]" % [(UiKit.COL_OK if active else UiKit.COL_DIM).to_html(false),"已生效" if active else "待解锁"]

func _refresh_commando(unlocked:bool) -> void:
	var convoy:=selected in ["FV","HARV"]
	var star:=selected in Academy.Stars.IDS
	var titles:Array=Academy.Stars.TITLES[selected] if star else Unit.Convoy.Talents.TITLES[selected] if convoy else Academy.Commandos.TITLES[selected]
	escort_title.text="英雄专属天赋 · "+str(titles[0])
	survival_title.text="英雄专属天赋 · "+str(titles[1])
	for i in 2:
		var detail=escort_detail if i==0 else survival_detail
		var button=escort if i==0 else survival
		var badge=_escort_rank_badge if i==0 else _survival_rank_badge
		var pills=_escort_pills if i==0 else _survival_pills
		var kind:="escort" if i==0 else "survival"
		if star or convoy or selected in ["TANY","BORIS"]:
			var action:="escort" if i==0 else "survival"
			var key:="hero_escort_ranks" if i==0 else "hero_survival_ranks"
			var rank:=clampi(int(MetaProgress.academy.get(key,{}).get(selected,0)),0,5)
			var traits:Array=preload("res://scripts/units/tanya_talents.gd").COMMAND if i==0 else preload("res://scripts/units/tanya_talents.gd").DEFENSE
			if selected=="BORIS":traits=preload("res://scripts/units/boris_command.gd").COMMAND if i==0 else preload("res://scripts/units/boris_radio.gd").DEFENSE
			if convoy:traits=Unit.Convoy.Talents.TRAITS[selected][i]
			if star:traits=Academy.Stars.TRAITS[selected][i]
			badge.text = "Lv.%d / %d" % [rank, traits.size() - 1]
			_rebuild_rank_pills(pills, kind, traits.size(), rank, unlocked)
			detail.text=""
			for level in traits.size():detail.text+="Lv.%d　%s　%s\n"%[level,_talent_status(unlocked and level<=rank),traits[level]]
			var cost:=Academy.hero_talent_cost(action,rank,selected)
			button.icon=Icon.texture("attack" if i==0 else "guard")
			button.text="解锁英雄后开启" if not unlocked else ("已满级" if rank>=traits.size()-1 else "升级%s · %d 战略核心"%[titles[i],cost])
			if button.text.contains("战略核心"):button.icon=preload("res://scripts/ui/resource_cost_icon.gd").texture("cores")
			button.disabled=not unlocked or rank>=traits.size()-1 or cost<=0 or MetaProgress.balance("cores")<cost
			continue
		badge.text = "Lv.0 / 0"
		_rebuild_rank_pills(pills, kind, 1, 0, unlocked)
		detail.text="Lv.0　%s　%s\nLv.1～5 将在后续批次开放；专属双卡见上方英雄契约。"%[_talent_status(unlocked),Academy.Commandos.BASE_TEXT[selected][i]]
		button.icon=Icon.texture("attack" if i==0 else "guard")
		button.text="后续等级尚未开放"
		button.disabled=true

func _exit_tree() -> void:
	if visible:bookmarks.remember(self,true)
	bookmarks.save()

func _refresh_peregrine() -> void:
	trial.hide();outfit.hide();skin_description.show()
	skin_description.text="极地游隼 · 英雄自带外观。白金翼甲、双涡轮与阵营标识；悬停时发动机呼吸发光，降落收束气流，迫降后熄灯。"
	var count:=Academy.hero_build_count(MetaProgress,"ORCA")
	var unlocked:=count>=Academy.hero_requirement("ORCA")
	var P=preload("res://scripts/units/peregrine.gd")
	for i in 2:
		var title=escort_title if i==0 else survival_title
		var detail=escort_detail if i==0 else survival_detail
		var button=escort if i==0 else survival
		var badge=_escort_rank_badge if i==0 else _survival_rank_badge
		var pills=_escort_pills if i==0 else _survival_pills
		title.text="英雄专属天赋 · "+P.TITLES[i]
		if i==0:
			var rank:=clampi(int(MetaProgress.academy.get("hero_escort_ranks",{}).get("ORCA",0)),0,5)
			var cost:=Academy.hero_talent_cost("escort",rank,"ORCA")
			badge.text = "Lv.%d / 5" % rank
			_rebuild_rank_pills(pills, "escort", P.Command.COMMAND.size(), rank, unlocked)
			detail.text="当前 Lv.%d / 5 · 基础空中补弹 %s 秒/发；每升一级缩短 %s 秒。\n"%[rank,Academy.skill_number(maxf(.1,Parameters.number("hero/ORCA/command","reload_base")-rank*Parameters.number("hero/ORCA/command","reload_per_rank"))),Academy.skill_number(Parameters.number("hero/ORCA/command","reload_per_rank"))]
			for level in P.Command.COMMAND.size():
				detail.text+="Lv.%d　%s　%s\n"%[level,_talent_status(unlocked and level<=rank),P.Command.COMMAND[level]]
			button.text="已满级" if rank==5 else "升级王牌航线 · %d 战略核心"%cost
			if button.text.contains("战略核心"):button.icon=preload("res://scripts/ui/resource_cost_icon.gd").texture("cores")
			button.disabled=rank==5 or MetaProgress.balance("cores")<cost
		else:
			var rank:=clampi(int(MetaProgress.academy.get("hero_survival_ranks",{}).get("ORCA",0)),0,P.Defense.OPEN_RANK)
			var cost:=Academy.hero_talent_cost("survival",rank,"ORCA")
			badge.text = "Lv.%d / %d" % [rank, P.Defense.OPEN_RANK]
			_rebuild_rank_pills(pills, "survival", P.Defense.DEFENSE.size(), rank, unlocked)
			detail.text=""
			for level in P.Defense.DEFENSE.size():
				detail.text+="Lv.%d　%s　%s\n"%[level,_talent_status(unlocked and level<=rank),P.Defense.DEFENSE[level]]
			button.text="已满级" if rank==P.Defense.OPEN_RANK else "升级滞空保障 · %d 战略核心"%cost
			if button.text.contains("战略核心"):button.icon=preload("res://scripts/ui/resource_cost_icon.gd").texture("cores")
			button.disabled=rank==P.Defense.OPEN_RANK or MetaProgress.balance("cores")<cost
		if not unlocked:button.text="解锁英雄后开启";button.disabled=true

func _refresh_leizhu() -> void:
	trial.hide();outfit.hide();skin_description.show()
	skin_description.text="铜冕雷炉 · 英雄自带外观。铜环线圈、阵营装甲与琥珀炉芯；供电时增强亮度，停堆时熄灯。"
	var count:=Academy.hero_build_count(MetaProgress,"TTNK")
	var unlocked:=count>=Academy.hero_requirement("TTNK")
	var L=preload("res://scripts/units/leizhu.gd")
	for i in 2:
		var title=escort_title if i==0 else survival_title
		var detail=escort_detail if i==0 else survival_detail
		var button=escort if i==0 else survival
		var badge=_escort_rank_badge if i==0 else _survival_rank_badge
		var pills=_escort_pills if i==0 else _survival_pills
		title.text="英雄专属天赋 · "+L.TITLES[i]
		var defense=preload("res://scripts/units/leizhu_defense.gd")
		var defense_rank:=clampi(int(MetaProgress.academy.get("hero_survival_ranks",{}).get("TTNK",0)),0,defense.OPEN_RANK)
		badge.text = "Lv.%d / %d" % [defense_rank, defense.OPEN_RANK]
		_rebuild_rank_pills(pills, "survival", defense.OPEN_RANK + 1, defense_rank, unlocked)
		detail.text=""
		for level in defense.OPEN_RANK+1:detail.text+="Lv.%d　%s　%s\n"%[level,_talent_status(unlocked and level<=defense_rank),defense.DEFENSE[level]]

		var defense_cost:=Academy.hero_talent_cost("survival",defense_rank,"TTNK")
		button.text="已满级" if defense_rank>=defense.OPEN_RANK else "升级过载保险 · %d 战略核心"%defense_cost
		if button.text.contains("战略核心"):button.icon=preload("res://scripts/ui/resource_cost_icon.gd").texture("cores")
		button.disabled=defense_rank>=defense.OPEN_RANK or defense_cost<=0 or MetaProgress.balance("cores")<defense_cost
		if i==0:
			var command=preload("res://scripts/units/leizhu_command.gd")
			var rank:=clampi(int(MetaProgress.academy.get("hero_escort_ranks",{}).get("TTNK",0)),0,command.OPEN_RANK)
			badge.text = "Lv.%d / %d" % [rank, command.OPEN_RANK]
			_rebuild_rank_pills(pills, "escort", command.OPEN_RANK + 1, rank, unlocked)
			detail.text=""
			for level in command.OPEN_RANK+1:detail.text+="Lv.%d　%s　%s\n"%[level,_talent_status(unlocked and level<=rank),command.COMMAND[level]]

			var cost:=Academy.hero_talent_cost("escort",rank,"TTNK")
			button.text="已满级" if rank>=command.OPEN_RANK else "升级移动变电站 · %d 战略核心"%cost
			if button.text.contains("战略核心"):button.icon=preload("res://scripts/ui/resource_cost_icon.gd").texture("cores")
			button.disabled=rank>=command.OPEN_RANK or cost<=0 or MetaProgress.balance("cores")<cost
		if not unlocked:button.text="解锁英雄后开启";button.disabled=true

func _refresh_pair6(id: String) -> void:
	trial.hide(); outfit.hide(); skin_description.show()
	skin_description.text = (
		"未来科技双轨电磁炮原型车 · 英雄自带外观。珍珠白钛隐身重甲、冰青电磁导轨、香槟金加速环与可展开液压锁地驻锄。"
		if id == "TNKD"
		else "焦铜防爆工兵 · 英雄自带外观。红星防爆焊盔、暗铁 EOD 护甲、三联焦铜热核背囊、定向爆破筒与弧形防爆推盾（绝不自杀）。"
	)
	var count := Academy.hero_build_count(MetaProgress, id)
	var unlocked := count >= Academy.hero_requirement(id)
	var H = preload("res://scripts/units/tungsten_hero.gd") if id == "TNKD" else preload("res://scripts/units/sparkcore_hero.gd")
	for i in 2:
		var title = escort_title if i == 0 else survival_title
		var detail = escort_detail if i == 0 else survival_detail
		var button = escort if i == 0 else survival
		var badge = _escort_rank_badge if i == 0 else _survival_rank_badge
		var pills = _escort_pills if i == 0 else _survival_pills
		var action := "escort" if i == 0 else "survival"
		var key := "hero_escort_ranks" if i == 0 else "hero_survival_ranks"
		var lines: Array = H.COMMAND if i == 0 else H.DEFENSE
		var rank := clampi(int(MetaProgress.academy.get(key, {}).get(id, 0)), 0, H.OPEN_RANK)
		title.text = "英雄专属天赋 · " + str(H.TITLES[i])
		badge.text = "Lv.%d / %d" % [rank, H.OPEN_RANK]
		_rebuild_rank_pills(pills, action, H.OPEN_RANK + 1, rank, unlocked)
		detail.text = ""
		for level in H.OPEN_RANK + 1:
			detail.text += "Lv.%d　%s　%s\n" % [level, _talent_status(unlocked and level <= rank), lines[level]]
		var cost := Academy.hero_talent_cost(action, rank, id)
		button.text = "已满级" if rank >= H.OPEN_RANK else "升级%s · %d 战略核心" % [H.TITLES[i], cost]
		if button.text.contains("战略核心"):
			button.icon = preload("res://scripts/ui/resource_cost_icon.gd").texture("cores")
		button.disabled = rank >= H.OPEN_RANK or cost <= 0 or MetaProgress.balance("cores") < cost
		if not unlocked:
			button.text = "解锁英雄后开启"
			button.disabled = true
