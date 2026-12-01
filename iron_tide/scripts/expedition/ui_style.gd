class_name ExpeditionUi
extends RefCounted
## 铁潮远征统一战术 UI 视觉库与自定义弹窗组件（冷战重工 · 深海钢蓝 + 战地金 + 冰青色）。

const BG_DEEP := Color("#0a131b")
const BG_TOP := Color("#0e1c28")
const BG_PANEL := Color("#12212f")
const BG_CARD := Color("#142535")
const BG_CARD_HI := Color("#1a3246")
const BG_SUB := Color("#0c1721")
const BG_DARK_CARD := Color("#0f1a24")

const BORDER := Color("#2b465c")
const BORDER_HI := Color("#4b7b9e")
const BORDER_SOFT := Color("#22384a")

const GOLD := Color("#f2c66d")
const GOLD_BRIGHT := Color("#ffe099")
const GOLD_DIM := Color("#9e7e40")
const GOLD_BG := Color("#2b2314")

const CYAN := Color("#62d6f0")
const CYAN_DIM := Color("#31768e")
const CYAN_BG := Color("#112a38")

const OK := Color("#58dc8e")
const OK_DIM := Color("#358059")
const OK_BG := Color("#122c21")

const WARN := Color("#ff7a5c")
const WARN_BORDER := Color("#d65d5d")
const WARN_BG := Color("#341b1a")

const HOLO_BG := Color("#091616")
const HOLO_HEAD := Color("#0e2421")
const HOLO_BORDER := Color("#2f7053")
const HOLO_TEXT := Color("#8ce8b0")

const TEXT := Color("#e8f0f7")
const TEXT_SUB := Color("#9bb4c7")
const TEXT_DIM := Color("#6e8597")


static func box_style(
	bg: Color = BG_PANEL,
	border: Color = BORDER,
	radius: int = 6,
	pad_x: int = 12,
	pad_y: int = 10,
	top_accent: int = 0,
	left_accent: int = 0
) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = border
	s.set_border_width_all(1)
	if top_accent > 0:
		s.border_width_top = top_accent
	if left_accent > 0:
		s.border_width_left = left_accent
	s.set_corner_radius_all(radius)
	s.content_margin_left = pad_x
	s.content_margin_right = pad_x
	s.content_margin_top = pad_y
	s.content_margin_bottom = pad_y
	return s


static func make_surface(
	bg: Color = BG_PANEL,
	border: Color = BORDER,
	radius: int = 7,
	pad_x: int = 14,
	pad_y: int = 12,
	top_accent: int = 0,
	left_accent: int = 0
) -> PanelContainer:
	var p := PanelContainer.new()
	p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	p.add_theme_stylebox_override("panel", box_style(bg, border, radius, pad_x, pad_y, top_accent, left_accent))
	return p


static func style_button(b: Button, variant: String = "normal", font_size: int = 14, min_height: int = 34) -> Button:
	b.add_theme_font_size_override("font_size", font_size)
	if min_height > 0:
		b.custom_minimum_size.y = maxf(b.custom_minimum_size.y, float(min_height))
	var pad_x := 12 if min_height >= 30 else 8
	var pad_y := 6 if min_height >= 30 else 3
	var n_bg: Color
	var n_bd: Color
	var h_bg: Color
	var h_bd: Color
	var p_bg: Color
	var p_bd: Color
	var tc: Color = TEXT
	var htc: Color = Color.WHITE
	var ptc: Color = Color.WHITE
	match variant:
		"gold":
			n_bg = Color("#cfa042"); n_bd = GOLD_BRIGHT
			h_bg = Color("#e3b455"); h_bd = Color("#fff0bf")
			p_bg = Color("#b3842d"); p_bd = GOLD
			tc = Color("#171104"); htc = Color("#120d02"); ptc = Color("#120d02")
		"gold_soft":
			n_bg = GOLD_BG; n_bd = GOLD
			h_bg = Color("#3d3119"); h_bd = GOLD_BRIGHT
			p_bg = Color("#4a3a1d"); p_bd = GOLD_BRIGHT
			tc = GOLD; htc = GOLD_BRIGHT
		"cyan":
			n_bg = Color("#1d445c"); n_bd = CYAN
			h_bg = Color("#265875"); h_bd = Color("#9beaff")
			p_bg = Color("#163547"); p_bd = CYAN
			tc = Color("#eefaff")
		"danger":
			n_bg = WARN_BG; n_bd = WARN_BORDER
			h_bg = Color("#4d2220"); h_bd = Color("#ff8a7a")
			p_bg = Color("#3e1817"); p_bd = WARN
			tc = Color("#ffb8ab"); htc = Color("#ffe0da")
		"ghost":
			n_bg = Color("#0f1c28"); n_bd = BORDER
			h_bg = Color("#182c3d"); h_bd = BORDER_HI
			p_bg = Color("#122434"); p_bd = CYAN_DIM
			tc = TEXT_SUB
		"tab_active":
			n_bg = Color("#1a3448"); n_bd = CYAN
			h_bg = Color("#1f3d54"); h_bd = CYAN
			p_bg = Color("#1a3448"); p_bd = CYAN
			tc = Color.WHITE
		"tab_idle":
			n_bg = Color("#0e1a24"); n_bd = Color("#1e3344")
			h_bg = Color("#162939"); h_bd = BORDER_HI
			p_bg = Color("#1a3448"); p_bd = CYAN
			tc = TEXT_SUB
		"stepper":
			pad_x = 6; pad_y = 2
			n_bg = Color("#172a3a"); n_bd = Color("#345770")
			h_bg = Color("#213e55"); h_bd = CYAN
			p_bg = Color("#153042"); p_bd = CYAN
			tc = TEXT
		_:
			n_bg = Color("#182c3d"); n_bd = Color("#375a75")
			h_bg = Color("#213c52"); h_bd = CYAN
			p_bg = Color("#153247"); p_bd = CYAN
			tc = TEXT
	var normal_sb := box_style(n_bg, n_bd, 5, pad_x, pad_y, 2 if variant == "tab_active" else 0)
	if variant == "tab_active":
		normal_sb.border_width_top = 1
		normal_sb.border_width_bottom = 3
	b.add_theme_stylebox_override("normal", normal_sb)
	b.add_theme_stylebox_override("hover", box_style(h_bg, h_bd, 5, pad_x, pad_y))
	b.add_theme_stylebox_override("pressed", box_style(p_bg, p_bd, 5, pad_x, pad_y))
	var dis_bg := Color("#172f42") if variant == "tab_active" else Color("#101820")
	var dis_bd := CYAN if variant == "tab_active" else Color("#23313d")
	var dis_sb := box_style(dis_bg, dis_bd, 5, pad_x, pad_y)
	if variant == "tab_active":
		dis_sb.border_width_bottom = 3
	b.add_theme_stylebox_override("disabled", dis_sb)
	b.add_theme_stylebox_override("focus", box_style(Color(0, 0, 0, 0), Color(0, 0, 0, 0), 5, pad_x, pad_y))
	b.add_theme_color_override("font_color", tc)
	b.add_theme_color_override("font_hover_color", htc)
	b.add_theme_color_override("font_pressed_color", ptc)
	b.add_theme_color_override("font_disabled_color", Color.WHITE if variant == "tab_active" else Color("#5c6d7b"))
	return b


static func make_button(text: String, variant: String = "normal", font_size: int = 14, min_height: int = 34) -> Button:
	var b := Button.new()
	b.text = text
	return style_button(b, variant, font_size, min_height)


static func make_badge(text: String, bg: Color = CYAN_BG, border: Color = CYAN_DIM, text_color: Color = CYAN, font_size: int = 12) -> PanelContainer:
	var p := PanelContainer.new()
	p.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	p.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.add_theme_stylebox_override("panel", box_style(bg, border, 4, 8, 2))
	var l := UiKit.make_label(text, font_size, text_color)
	l.autowrap_mode = TextServer.AUTOWRAP_OFF
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.add_child(l)
	return p


static func make_progress(max_value: float, value: float, fill_color: Color = GOLD, height: int = 9) -> ProgressBar:
	var bar := UiKit.ra_progress(fill_color)
	bar.max_value = max_value
	bar.value = value
	bar.custom_minimum_size = Vector2(60, height)
	bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return bar


static func style_option_button(opt: OptionButton, font_size: int = 14) -> OptionButton:
	style_button(opt, "normal", font_size, 34)
	var popup := opt.get_popup()
	if popup != null:
		popup.add_theme_stylebox_override("panel", box_style(Color("#0e1b27"), BORDER_HI, 5, 6, 6))
		popup.add_theme_stylebox_override("hover", box_style(Color("#1d3b52"), CYAN, 4, 6, 4))
		popup.add_theme_color_override("font_color", TEXT)
		popup.add_theme_color_override("font_hover_color", Color.WHITE)
	return opt


static func style_tab_container(tabs: TabContainer, font_size: int = 16) -> void:
	tabs.add_theme_font_size_override("font_size", font_size)
	tabs.add_theme_stylebox_override("panel", box_style(Color("#0e1a25"), BORDER, 6, 14, 14))
	var selected := box_style(Color("#1a3448"), CYAN, 5, 16, 8)
	selected.border_width_bottom = 3
	tabs.add_theme_stylebox_override("tab_selected", selected)
	tabs.add_theme_stylebox_override("tab_unselected", box_style(Color("#0e1a24"), BORDER_SOFT, 5, 16, 8))
	tabs.add_theme_stylebox_override("tab_hovered", box_style(Color("#172c3d"), BORDER_HI, 5, 16, 8))
	tabs.add_theme_stylebox_override("tab_focus", box_style(Color(0, 0, 0, 0), Color(0, 0, 0, 0), 5, 16, 8))
	tabs.add_theme_color_override("font_selected_color", Color.WHITE)
	tabs.add_theme_color_override("font_unselected_color", TEXT_SUB)
	tabs.add_theme_color_override("font_hovered_color", Color.WHITE)


static func style_item_list(list: ItemList, font_size: int = 16) -> void:
	list.add_theme_font_size_override("font_size", font_size)
	list.add_theme_constant_override("v_separation", 8)
	list.add_theme_stylebox_override("panel", box_style(BG_SUB, BORDER, 6, 8, 8))
	var sel := box_style(Color("#193448"), CYAN, 4, 10, 6, 0, 3)
	list.add_theme_stylebox_override("selected", sel)
	list.add_theme_stylebox_override("selected_focus", sel)
	list.add_theme_stylebox_override("hovered", box_style(Color("#152736"), BORDER_HI, 4, 10, 6))
	list.add_theme_stylebox_override("focus", box_style(Color(0, 0, 0, 0), Color(0, 0, 0, 0), 4, 0, 0))
	list.add_theme_color_override("font_color", TEXT_SUB)
	list.add_theme_color_override("font_selected_color", Color.WHITE)
	list.add_theme_color_override("font_hovered_color", TEXT)


static func style_foldable(fold: FoldableContainer, font_size: int = 15) -> void:
	fold.add_theme_font_size_override("font_size", font_size)
	fold.add_theme_stylebox_override("title_panel", box_style(Color("#162838"), BORDER, 5, 12, 8))
	fold.add_theme_stylebox_override("title_hover_panel", box_style(Color("#1e364a"), CYAN, 5, 12, 8))
	fold.add_theme_stylebox_override("title_collapsed_panel", box_style(Color("#12212f"), BORDER_SOFT, 5, 12, 8))
	fold.add_theme_stylebox_override("title_collapsed_hover_panel", box_style(Color("#1a3043"), BORDER_HI, 5, 12, 8))
	fold.add_theme_stylebox_override("panel", box_style(Color("#0e1a25"), BORDER_SOFT, 5, 14, 12))
	fold.add_theme_color_override("font_color", GOLD)
	fold.add_theme_color_override("hover_font_color", GOLD_BRIGHT)
	fold.add_theme_color_override("collapsed_font_color", TEXT)


## 自定义深色战术确认弹窗（彻底替换原生灰色 ConfirmationDialog）
class ConfirmOverlay extends Control:
	signal confirmed
	signal canceled

	var title_label: Label
	var body_label: Label
	var ok_button: Button
	var cancel_button: Button
	var _card: PanelContainer
	var _auto_free := true

	func _init() -> void:
		name = "ExpeditionConfirmDialog"
		set_meta("expedition_confirm_dialog", true)
		set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		mouse_filter = Control.MOUSE_FILTER_STOP
		z_index = 200
		visible = false

	func setup(
		title_text: String,
		message_text: String,
		ok_text: String = "确认",
		cancel_text: String = "取消",
		danger: bool = false,
		auto_free: bool = true
	) -> void:
		_auto_free = auto_free
		for child in get_children():
			child.queue_free()
		var backdrop := ColorRect.new()
		backdrop.color = Color(0.015, 0.035, 0.055, 0.72)
		backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		backdrop.mouse_filter = Control.MOUSE_FILTER_STOP
		add_child(backdrop)

		var center := CenterContainer.new()
		center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		center.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(center)

		var accent := WARN_BORDER if danger else GOLD
		_card = PanelContainer.new()
		_card.custom_minimum_size = Vector2(460, 0)
		_card.add_theme_stylebox_override("panel", ExpeditionUi.box_style(Color("#11202d"), accent, 8, 0, 0, 3))
		center.add_child(_card)

		var root := VBoxContainer.new()
		root.add_theme_constant_override("separation", 0)
		_card.add_child(root)

		var header := PanelContainer.new()
		header.add_theme_stylebox_override("panel", ExpeditionUi.box_style(Color("#2a1718") if danger else Color("#182c3d"), Color(0, 0, 0, 0), 0, 18, 12))
		root.add_child(header)
		var hrow := HBoxContainer.new()
		hrow.add_theme_constant_override("separation", 10)
		header.add_child(hrow)

		var badge := ExpeditionUi.make_badge("!", WARN_BG if danger else GOLD_BG, accent, WARN if danger else GOLD, 14)
		hrow.add_child(badge)
		title_label = UiKit.make_label(title_text, 17, WARN if danger else GOLD)
		title_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		title_label.autowrap_mode = TextServer.AUTOWRAP_OFF
		hrow.add_child(title_label)
		var close_btn := ExpeditionUi.make_button("✕", "ghost", 13, 26)
		close_btn.custom_minimum_size = Vector2(28, 26)
		close_btn.pressed.connect(_on_cancel)
		hrow.add_child(close_btn)

		var content_margin := MarginContainer.new()
		for side in ["left", "right", "top", "bottom"]:
			content_margin.add_theme_constant_override("margin_" + side, 20 if side in ["left", "right"] else 16)
		root.add_child(content_margin)
		var content := VBoxContainer.new()
		content.add_theme_constant_override("separation", 16)
		content_margin.add_child(content)

		var body_box := ExpeditionUi.make_surface(BG_SUB, BORDER_SOFT, 6, 14, 12)
		content.add_child(body_box)
		body_label = UiKit.make_label(message_text, 15, TEXT)
		body_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		body_label.custom_minimum_size.x = 400
		body_box.add_child(body_label)

		var actions := HBoxContainer.new()
		actions.alignment = BoxContainer.ALIGNMENT_END
		actions.add_theme_constant_override("separation", 10)
		content.add_child(actions)

		cancel_button = ExpeditionUi.make_button(cancel_text, "ghost", 14, 36)
		cancel_button.custom_minimum_size.x = 104
		cancel_button.pressed.connect(_on_cancel)
		actions.add_child(cancel_button)

		ok_button = ExpeditionUi.make_button(ok_text, "danger" if danger else "gold", 14, 36)
		ok_button.custom_minimum_size.x = 122
		ok_button.pressed.connect(_on_confirm)
		actions.add_child(ok_button)

	func popup_centered(_size: Vector2i = Vector2i.ZERO) -> void:
		if _card != null and _size.x > 0:
			var max_w := maxf(320.0, get_viewport_rect().size.x - 48.0) if get_viewport() != null else float(_size.x)
			_card.custom_minimum_size.x = minf(float(_size.x), max_w)
		show()
		if ok_button != null:
			ok_button.grab_focus()

	func _unhandled_input(event: InputEvent) -> void:
		if visible and event.is_action_pressed("ui_cancel"):
			get_viewport().set_input_as_handled()
			_on_cancel()

	func _on_confirm() -> void:
		hide()
		confirmed.emit()
		if _auto_free:
			queue_free()

	func _on_cancel() -> void:
		hide()
		canceled.emit()
		if _auto_free:
			queue_free()


## 自定义大尺寸战术模态弹窗（彻底替换原生灰色 AcceptDialog，用于永久研究等页面）
class ModalOverlay extends Control:
	signal closed

	var body_container: VBoxContainer
	var header_extra: HBoxContainer
	var _frame: PanelContainer

	func _init() -> void:
		name = "ExpeditionResearchModal"
		set_meta("expedition_research_modal", true)
		set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		mouse_filter = Control.MOUSE_FILTER_STOP
		z_index = 180

	func setup(title_text: String, close_text: String = "关闭 ✕") -> void:
		var backdrop := ColorRect.new()
		backdrop.color = Color(0.015, 0.035, 0.055, 0.78)
		backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		backdrop.mouse_filter = Control.MOUSE_FILTER_STOP
		add_child(backdrop)

		var outer := MarginContainer.new()
		outer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		for side in ["left", "right", "top", "bottom"]:
			outer.add_theme_constant_override("margin_" + side, 28 if side in ["left", "right"] else 24)
		add_child(outer)

		_frame = PanelContainer.new()
		_frame.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_frame.size_flags_vertical = Control.SIZE_EXPAND_FILL
		_frame.add_theme_stylebox_override("panel", ExpeditionUi.box_style(Color("#0e1b26"), GOLD, 8, 0, 0, 3))
		outer.add_child(_frame)

		var root := VBoxContainer.new()
		root.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		root.size_flags_vertical = Control.SIZE_EXPAND_FILL
		root.add_theme_constant_override("separation", 0)
		_frame.add_child(root)

		var header := PanelContainer.new()
		header.add_theme_stylebox_override("panel", ExpeditionUi.box_style(Color("#162a3b"), BORDER_SOFT, 0, 18, 12))
		root.add_child(header)
		var hrow := HBoxContainer.new()
		hrow.add_theme_constant_override("separation", 12)
		header.add_child(hrow)

		var title := UiKit.make_label(title_text, 20, GOLD)
		title.autowrap_mode = TextServer.AUTOWRAP_OFF
		hrow.add_child(title)

		header_extra = HBoxContainer.new()
		header_extra.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		header_extra.add_theme_constant_override("separation", 10)
		hrow.add_child(header_extra)

		var close_btn := ExpeditionUi.make_button(close_text, "ghost", 13, 32)
		close_btn.pressed.connect(dismiss)
		hrow.add_child(close_btn)

		var scroll := ScrollContainer.new()
		scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
		scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
		root.add_child(scroll)

		var pad := MarginContainer.new()
		pad.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		pad.size_flags_vertical = Control.SIZE_EXPAND_FILL
		for side in ["left", "right", "top", "bottom"]:
			pad.add_theme_constant_override("margin_" + side, 16)
		scroll.add_child(pad)

		body_container = VBoxContainer.new()
		body_container.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		body_container.add_theme_constant_override("separation", 12)
		pad.add_child(body_container)

	func _unhandled_input(event: InputEvent) -> void:
		if visible and event.is_action_pressed("ui_cancel"):
			get_viewport().set_input_as_handled()
			dismiss()

	func dismiss() -> void:
		closed.emit()
		queue_free()
