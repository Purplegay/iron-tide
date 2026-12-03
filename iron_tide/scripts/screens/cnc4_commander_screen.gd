extends Control
class_name Cnc4CommanderScreen
## C&C4 GDI 指挥官独立养成界面：展示指挥官等级、经验进度、20 级自动激活轨道与全量图标化授权卡片。

const Commander = preload("res://scripts/rules/cnc4_commander.gd")
const Catalog = preload("res://scripts/rules/cnc4_commander_catalog.gd")

const COL_BG := Color(0.032, 0.048, 0.072)
const COL_BAR := Color(0.055, 0.088, 0.138, 0.96)
const COL_BAR_BORDER := Color(0.20, 0.42, 0.62, 0.58)
const COL_CARD := Color(0.062, 0.092, 0.138, 0.96)
const COL_CARD_ACTIVE := Color(0.055, 0.110, 0.125, 0.96)
const COL_CARD_LOCKED := Color(0.048, 0.064, 0.092, 0.90)
const COL_TEXT := Color(0.93, 0.96, 0.99)
const COL_SUB := Color(0.58, 0.67, 0.76)
const COL_MUTE := Color(0.42, 0.50, 0.58)
const COL_GOLD := Color(0.98, 0.80, 0.34)
const COL_EMERALD := Color(0.30, 0.86, 0.56)
const COL_CYAN := Color(0.36, 0.78, 0.98)

class XpBar extends Control:
	var ratio: float = 0.0:
		set(v):
			ratio = clampf(v, 0.0, 1.0)
			queue_redraw()

	func _init() -> void:
		custom_minimum_size = Vector2(180, 8)
		size_flags_vertical = Control.SIZE_SHRINK_CENTER
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var r := Rect2(Vector2.ZERO, size)
		draw_rect(r, Color(0.10, 0.16, 0.24, 0.95), true)
		var fill_w := size.x * ratio
		if fill_w > 1.0:
			var col := Color(0.98, 0.78, 0.28) if ratio >= 0.999 else Color(0.28, 0.76, 0.98)
			draw_rect(Rect2(Vector2.ZERO, Vector2(fill_w, size.y)), col, true)
		draw_rect(r, Color(0.24, 0.44, 0.64, 0.65), false, 1.0)

var _return_scene: String = "res://scenes/main.tscn"
var _class_filter: String = "ALL"
var _cat_filter: String = "all"
var _level_filter: int = 0
var _only_playable: bool = false
var _only_active: bool = false
var _grid_cols: int = 3

var _back_btn: Button
var _level_lbl: Label
var _xp_lbl: Label
var _xp_bar: XpBar
var _progress_lbl: Label
var _auto_badge_lbl: Label
var _class_buttons: Dictionary = {}
var _cat_buttons: Dictionary = {}
var _level_buttons: Dictionary = {}
var _playable_chk: CheckBox
var _active_chk: CheckBox
var _cards_scroll: ScrollContainer
var _cards_grid: GridContainer
var _footer_lbl: Label

func _ready() -> void:
	Music.set_context("menu")
	set_anchors_preset(Control.PRESET_FULL_RECT)
	if get_tree().has_meta("cnc4_commander_return"):
		var target := str(get_tree().get_meta("cnc4_commander_return"))
		get_tree().remove_meta("cnc4_commander_return")
		if target == "lobby":
			_return_scene = "res://scenes/lobby.tscn"
	_build()
	Events.meta_changed.connect(_refresh)
	resized.connect(_on_resized)
	_on_resized()
	_refresh()

func _exit_tree() -> void:
	if Events.meta_changed.is_connected(_refresh):
		Events.meta_changed.disconnect(_refresh)

func _build() -> void:
	var bg := ColorRect.new()
	bg.color = COL_BG
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)

	var root := VBoxContainer.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_theme_constant_override("separation", 10)
	root.offset_left = 16
	root.offset_right = -16
	root.offset_top = 12
	root.offset_bottom = -12
	add_child(root)

	root.add_child(_build_top_bar())
	root.add_child(_build_level_ribbon())
	root.add_child(_build_filter_bar())

	_cards_scroll = UiKit.make_scroll()
	_cards_scroll.name = "CommanderEntitlementScroll"
	_cards_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_cards_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_cards_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	root.add_child(_cards_scroll)

	var grid_pad := MarginContainer.new()
	grid_pad.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grid_pad.add_theme_constant_override("margin_right", 6)
	grid_pad.add_theme_constant_override("margin_bottom", 8)
	_cards_scroll.add_child(grid_pad)

	_cards_grid = GridContainer.new()
	_cards_grid.name = "CommanderEntitlementGrid"
	_cards_grid.columns = _grid_cols
	_cards_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_cards_grid.add_theme_constant_override("h_separation", 10)
	_cards_grid.add_theme_constant_override("v_separation", 10)
	grid_pad.add_child(_cards_grid)

	root.add_child(_build_footer())

func _build_top_bar() -> PanelContainer:
	var bar := PanelContainer.new()
	bar.name = "CommanderTopBar"
	bar.add_theme_stylebox_override("panel", _panel_box(COL_BAR, COL_BAR_BORDER, 8, 12, 8))

	var hb := HBoxContainer.new()
	hb.alignment = BoxContainer.ALIGNMENT_CENTER
	hb.add_theme_constant_override("separation", 12)
	bar.add_child(hb)

	_back_btn = UiKit.make_button("← 返回大厅" if _return_scene.ends_with("lobby.tscn") else "← 主菜单", 13)
	_back_btn.name = "CommanderBackButton"
	_back_btn.custom_minimum_size = Vector2(92, 34)
	_back_btn.pressed.connect(func(): get_tree().change_scene_to_file(_return_scene))
	hb.add_child(_back_btn)

	hb.add_child(_vsep(22))

	var emblem := TextureRect.new()
	emblem.name = "CommanderEmblemIcon"
	emblem.texture = Catalog.class_icon("ALL")
	emblem.custom_minimum_size = Vector2(32, 32)
	emblem.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	emblem.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	emblem.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	hb.add_child(emblem)

	var title_box := VBoxContainer.new()
	title_box.add_theme_constant_override("separation", 1)
	hb.add_child(title_box)

	var title := UiKit.make_label("C&C4 GDI 指挥官养成", 18, COL_TEXT)
	title_box.add_child(title)
	var sub := UiKit.make_label("遭遇战实战积累指挥官经验 · 升级后自动激活对应作战单位、防御建筑与科技研发授权", 11, COL_SUB)
	title_box.add_child(sub)

	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hb.add_child(spacer)

	# 经验与等级胶囊
	var xp_panel := PanelContainer.new()
	xp_panel.name = "CommanderXpCapsule"
	xp_panel.add_theme_stylebox_override("panel", _panel_box(Color(0.036, 0.062, 0.100, 0.95), Color(0.24, 0.48, 0.72, 0.55), 8, 12, 6))
	hb.add_child(xp_panel)

	var xp_hb := HBoxContainer.new()
	xp_hb.alignment = BoxContainer.ALIGNMENT_CENTER
	xp_hb.add_theme_constant_override("separation", 12)
	xp_panel.add_child(xp_hb)

	_level_lbl = UiKit.make_label("Lv.1", 18, COL_GOLD)
	_level_lbl.name = "CommanderLevelLabel"
	xp_hb.add_child(_level_lbl)

	var xp_col := VBoxContainer.new()
	xp_col.add_theme_constant_override("separation", 3)
	xp_hb.add_child(xp_col)

	_xp_lbl = UiKit.make_label("0 / 1000 XP", 12, COL_TEXT)
	_xp_lbl.name = "CommanderXpLabel"
	xp_col.add_child(_xp_lbl)

	_xp_bar = XpBar.new()
	_xp_bar.name = "CommanderXpBar"
	xp_col.add_child(_xp_bar)

	xp_hb.add_child(_vsep(22))

	_progress_lbl = UiKit.make_label("已激活 0 / 106", 12, COL_EMERALD)
	_progress_lbl.name = "CommanderActiveCountLabel"
	xp_hb.add_child(_progress_lbl)

	var auto_badge := PanelContainer.new()
	auto_badge.name = "CommanderAutoBadge"
	auto_badge.add_theme_stylebox_override("panel", _panel_box(Color(0.06, 0.18, 0.14, 0.92), Color(0.24, 0.70, 0.48, 0.75), 6, 10, 5))
	hb.add_child(auto_badge)

	_auto_badge_lbl = UiKit.make_label("随等级自动激活", 12, Color(0.56, 0.96, 0.74))
	auto_badge.add_child(_auto_badge_lbl)

	return bar

func _build_level_ribbon() -> PanelContainer:
	var panel := PanelContainer.new()
	panel.name = "CommanderLevelRibbon"
	panel.add_theme_stylebox_override("panel", _panel_box(Color(0.044, 0.068, 0.106, 0.92), Color(0.15, 0.28, 0.42, 0.50), 6, 10, 6))

	var hb := HBoxContainer.new()
	hb.alignment = BoxContainer.ALIGNMENT_CENTER
	hb.add_theme_constant_override("separation", 4)
	panel.add_child(hb)

	var lead := UiKit.make_label("等级轨道", 12, COL_SUB)
	lead.custom_minimum_size = Vector2(58, 0)
	hb.add_child(lead)

	var all_lv := Button.new()
	all_lv.text = "全部"
	all_lv.custom_minimum_size = Vector2(46, 26)
	all_lv.add_theme_font_size_override("font_size", 11)
	all_lv.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	all_lv.pressed.connect(_set_level_filter.bind(0))
	hb.add_child(all_lv)
	_level_buttons[0] = all_lv

	for lv_row in Commander.rules().levels:
		var lv := int(lv_row.level)
		var btn := Button.new()
		btn.text = "%d" % lv
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		btn.custom_minimum_size = Vector2(32, 26)
		btn.add_theme_font_size_override("font_size", 11)
		btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		btn.tooltip_text = "Lv.%d（需要 %d XP）· 点击按等级筛选" % [lv, int(lv_row.xp)]
		btn.pressed.connect(_set_level_filter.bind(lv))
		hb.add_child(btn)
		_level_buttons[lv] = btn

	return panel

func _build_filter_bar() -> PanelContainer:
	var panel := PanelContainer.new()
	panel.name = "CommanderFilterBar"
	panel.add_theme_stylebox_override("panel", _panel_box(Color(0.048, 0.075, 0.116, 0.94), Color(0.16, 0.30, 0.45, 0.52), 6, 10, 7))

	var hb := HBoxContainer.new()
	hb.alignment = BoxContainer.ALIGNMENT_CENTER
	hb.add_theme_constant_override("separation", 8)
	panel.add_child(hb)

	# 左侧：职业页签（带官方爬行者 / GDI 图标）
	for spec in [
		["ALL", "全部职业"],
		["HEAVY", "进攻系"],
		["DEFENSE", "防御系"],
		["SUPPORT", "支援系"],
	]:
		var key: String = spec[0]
		var label_txt: String = spec[1]
		var btn := Button.new()
		btn.name = "ClassTab_" + key
		btn.text = label_txt
		btn.icon = Catalog.class_icon(key)
		btn.expand_icon = true
		btn.add_theme_constant_override("icon_max_width", 22)
		btn.add_theme_font_size_override("font_size", 13)
		btn.custom_minimum_size = Vector2(108, 34)
		btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		btn.pressed.connect(_set_class_filter.bind(key))
		hb.add_child(btn)
		_class_buttons[key] = btn

	hb.add_child(_vsep(20))

	# 中部：类型筛选
	for cspec in [
		["all", "全部类型"],
		["unit", "作战单位"],
		["structure", "防御建筑"],
		["upgrade", "科技与升级"],
		["power", "支援技能"],
	]:
		var ck: String = cspec[0]
		var btn := Button.new()
		btn.name = "CatTab_" + ck
		btn.text = cspec[1]
		btn.add_theme_font_size_override("font_size", 12)
		btn.custom_minimum_size = Vector2(72, 30)
		btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		btn.pressed.connect(_set_cat_filter.bind(ck))
		hb.add_child(btn)
		_cat_buttons[ck] = btn

	var sp := Control.new()
	sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hb.add_child(sp)

	# 右侧：快速开关
	_playable_chk = CheckBox.new()
	_playable_chk.name = "OnlyPlayableCheck"
	_playable_chk.text = "仅看已实装"
	_playable_chk.add_theme_font_size_override("font_size", 12)
	_playable_chk.add_theme_color_override("font_color", COL_SUB)
	_playable_chk.toggled.connect(func(v: bool):
		_only_playable = v
		_rebuild_cards())
	hb.add_child(_playable_chk)

	_active_chk = CheckBox.new()
	_active_chk.name = "OnlyActiveCheck"
	_active_chk.text = "仅看已激活"
	_active_chk.add_theme_font_size_override("font_size", 12)
	_active_chk.add_theme_color_override("font_color", COL_EMERALD)
	_active_chk.toggled.connect(func(v: bool):
		_only_active = v
		_rebuild_cards())
	hb.add_child(_active_chk)

	return panel

func _build_footer() -> PanelContainer:
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", _panel_box(Color(0.042, 0.064, 0.098, 0.94), Color(0.14, 0.24, 0.36, 0.50), 6, 12, 6))

	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 12)
	panel.add_child(hb)

	_footer_lbl = UiKit.make_label("", 12, COL_SUB)
	_footer_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hb.add_child(_footer_lbl)

	var tip := UiKit.make_label("提示：达到对应指挥官等级后自动激活单位、防御建筑与研发授权，无需手动领取", 11, COL_MUTE)
	hb.add_child(tip)
	return panel

func _on_resized() -> void:
	var w := size.x if size.x > 0.0 else get_viewport_rect().size.x
	var target_cols := 4 if w >= 1500.0 else (3 if w >= 1060.0 else 2)
	if target_cols != _grid_cols:
		_grid_cols = target_cols
		if is_instance_valid(_cards_grid):
			_cards_grid.columns = _grid_cols

func _set_class_filter(cls: String) -> void:
	if _class_filter == cls:
		return
	_class_filter = cls
	_refresh()

func _set_cat_filter(cat: String) -> void:
	if _cat_filter == cat:
		return
	_cat_filter = cat
	_refresh()

func _set_level_filter(lv: int) -> void:
	if lv > 0 and _level_filter == lv:
		_level_filter = 0
	else:
		_level_filter = lv
	_refresh()

func _refresh() -> void:
	if not is_instance_valid(_cards_grid):
		return
	var xp_info := Catalog.xp_progress("GDI")
	var st := Catalog.stats("GDI")
	var lv := int(xp_info.level)

	_level_lbl.text = "Lv.%d" % lv
	if bool(xp_info.is_max):
		_xp_lbl.text = "%d XP · 已满级 (Lv.%d)" % [int(xp_info.xp), int(xp_info.max_level)]
	else:
		_xp_lbl.text = "%d / %d XP（升级还差 %d）" % [int(xp_info.xp), int(xp_info.next_xp), maxi(0, int(xp_info.next_xp) - int(xp_info.xp))]
	_xp_bar.ratio = float(xp_info.ratio)
	_progress_lbl.text = "已激活 %d / %d" % [int(st.active), int(st.total)]
	_auto_badge_lbl.text = "升级自动激活 · 已实装 %d/%d" % [int(st.playable_active), int(st.playable_total)]

	# 刷新职业页签与已激活进度
	for key: String in _class_buttons:
		var btn: Button = _class_buttons[key]
		var base_name: String = {"ALL": "全部职业", "HEAVY": "进攻系", "DEFENSE": "防御系", "SUPPORT": "支援系"}[key]
		var counts := _count_class_progress(key)
		btn.text = "%s %d/%d" % [base_name, int(counts.active), int(counts.total)]
		var accent: Color = Catalog.CLASS_COLORS.get(key, COL_CYAN)
		_style_pill_button(btn, _class_filter == key, accent)

	# 刷新分类页签
	for ck: String in _cat_buttons:
		_style_pill_button(_cat_buttons[ck], _cat_filter == ck, COL_CYAN)

	# 刷新 20 级轨道状态
	var lv_states := _compute_level_states(lv)
	for lv_key: int in _level_buttons:
		var btn: Button = _level_buttons[lv_key]
		var selected := (_level_filter == lv_key)
		if lv_key == 0:
			_style_level_button(btn, selected, "all")
		else:
			var info: Dictionary = lv_states.get(lv_key, {})
			var state := "active" if lv >= lv_key else "locked"
			_style_level_button(btn, selected, state)
			var xp_req := 0
			for lr in Commander.rules().levels:
				if int(lr.level) == lv_key:
					xp_req = int(lr.xp)
					break
			var cnt := int(info.get("total", 0))
			btn.tooltip_text = "Lv.%d（%d XP）· %s %d 项授权" % [
				lv_key, xp_req, "已自动激活" if lv >= lv_key else "达到后自动激活", cnt
			]

	_rebuild_cards()

func _count_class_progress(cls: String) -> Dictionary:
	var active := 0
	var total := 0
	for eid: String in Commander.rules().entitlements:
		var row: Dictionary = Commander.rules().entitlements[eid]
		if str(row.get("faction", "")) != "GDI": continue
		if cls != "ALL" and str(row.get("class", "")) != cls: continue
		total += 1
		if Commander.owned(eid):
			active += 1
	return {"active": active, "total": total}

func _compute_level_states(cur_lv: int) -> Dictionary:
	var out := {}
	for eid: String in Commander.rules().entitlements:
		var row: Dictionary = Commander.rules().entitlements[eid]
		if str(row.get("faction", "")) != "GDI": continue
		if _class_filter != "ALL" and str(row.get("class", "")) != _class_filter: continue
		var rl := int(row.level)
		var slot: Dictionary = out.get_or_add(rl, {"total": 0, "active": 0})
		slot.total = int(slot.total) + 1
		if cur_lv >= rl:
			slot.active = int(slot.active) + 1
	return out

func _rebuild_cards() -> void:
	for child in _cards_grid.get_children():
		child.queue_free()

	var xp := int(MetaProgress.cnc4_commander.get("GDI", {}).get("xp", 0))
	var xp_by_lv := {}
	for lr in Commander.rules().levels:
		xp_by_lv[int(lr.level)] = int(lr.xp)

	var entries: Array = []
	for eid: String in Commander.rules().entitlements:
		var row: Dictionary = Commander.rules().entitlements[eid]
		if str(row.get("faction", "")) != "GDI": continue
		if _class_filter != "ALL" and str(row.get("class", "")) != _class_filter: continue
		var cat := Catalog.category(row)
		if _cat_filter != "all" and cat != _cat_filter: continue
		if _level_filter > 0 and int(row.level) != _level_filter: continue
		var playable := Catalog.is_playable(row)
		if _only_playable and not playable: continue
		var active := Commander.owned(eid)
		if _only_active and not active: continue
		entries.append({
			"eid": eid,
			"row": row,
			"cat": cat,
			"playable": playable,
			"active": active,
			"level": int(row.level),
		})

	# 排序：已激活优先 -> 等级升序 -> 已实装优先 -> 类别（单位/建筑/升级/技能）-> 职业顺序
	var cat_rank := {"unit": 0, "structure": 1, "upgrade": 2, "power": 3}
	var cls_rank := {"HEAVY": 0, "DEFENSE": 1, "SUPPORT": 2}
	entries.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		if a.active != b.active:
			return a.active
		if a.level != b.level:
			return a.level < b.level
		if a.playable != b.playable:
			return a.playable
		var ca := int(cat_rank.get(a.cat, 9))
		var cb := int(cat_rank.get(b.cat, 9))
		if ca != cb:
			return ca < cb
		var ra := int(cls_rank.get(str(a.row["class"]), 9))
		var rb := int(cls_rank.get(str(b.row["class"]), 9))
		if ra != rb:
			return ra < rb
		return str(a.eid) < str(b.eid))

	if entries.is_empty():
		var empty_card := PanelContainer.new()
		empty_card.add_theme_stylebox_override("panel", _panel_box(COL_CARD, Color(0.16, 0.26, 0.38, 0.65), 8, 20, 18))
		var lbl := UiKit.make_label("当前筛选条件下暂无符合的指挥官授权项目。", 14, COL_SUB)
		empty_card.add_child(lbl)
		_cards_grid.add_child(empty_card)
	else:
		for item in entries:
			_cards_grid.add_child(_build_entitlement_card(item, xp, xp_by_lv))

	var st := Catalog.stats("GDI")
	_footer_lbl.text = "当前显示 %d 项 · 全阵营已自动激活 %d / %d · 已实装已激活 %d / %d" % [
		entries.size(), int(st.active), int(st.total), int(st.playable_active), int(st.playable_total)
	]

func _build_entitlement_card(item: Dictionary, cur_xp: int, xp_by_lv: Dictionary) -> PanelContainer:
	var eid: String = item.eid
	var row: Dictionary = item.row
	var cat: String = item.cat
	var playable: bool = item.playable
	var active: bool = item.active
	var req_lv: int = item.level
	var cls_key := str(row["class"])
	var cls_col: Color = Catalog.CLASS_COLORS.get(cls_key, COL_CYAN)

	var bg_col := COL_CARD_ACTIVE if active else COL_CARD_LOCKED
	var bd_col := Color(0.24, 0.68, 0.48, 0.78) if active else Color(0.14, 0.21, 0.30, 0.72)

	var card := PanelContainer.new()
	card.name = "Card_" + eid
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	card.custom_minimum_size = Vector2(0, 114)
	card.add_theme_stylebox_override("panel", _panel_box(bg_col, bd_col, 7, 10, 9))

	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 10)
	card.add_child(hb)

	# 左侧官方原版 Icon 框 + 等级角标
	var icon_wrap := PanelContainer.new()
	icon_wrap.custom_minimum_size = Vector2(68, 68)
	icon_wrap.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var icon_bd := COL_EMERALD.darkened(0.10) if active else Color(0.22, 0.32, 0.44, 0.80)
	icon_wrap.add_theme_stylebox_override("panel", _panel_box(Color(0.025, 0.040, 0.064, 0.98), icon_bd, 6, 3, 3))
	hb.add_child(icon_wrap)

	var icon_box := Control.new()
	icon_box.custom_minimum_size = Vector2(60, 60)
	icon_wrap.add_child(icon_box)

	var icon_rect := TextureRect.new()
	icon_rect.name = "EntitlementIcon"
	icon_rect.texture = Catalog.icon_texture(row)
	icon_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	icon_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	if not active:
		icon_rect.modulate = Color(0.55, 0.60, 0.68, 0.85)
	icon_box.add_child(icon_rect)

	var lv_badge := PanelContainer.new()
	lv_badge.anchor_left = 0.0
	lv_badge.anchor_top = 0.0
	lv_badge.offset_left = -2
	lv_badge.offset_top = -2
	var lv_bg := Color(0.10, 0.36, 0.24, 0.94) if active else Color(0.08, 0.12, 0.18, 0.92)
	lv_badge.add_theme_stylebox_override("panel", _panel_box(lv_bg, icon_bd, 3, 4, 1))
	icon_box.add_child(lv_badge)
	var lv_txt := UiKit.make_label("Lv.%d" % req_lv, 10, COL_TEXT if active else COL_SUB)
	lv_badge.add_child(lv_txt)

	# 右侧信息与状态区
	var right := VBoxContainer.new()
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right.add_theme_constant_override("separation", 4)
	hb.add_child(right)

	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 6)
	right.add_child(head)

	var title := UiKit.make_label(Catalog.display_name(row), 14, COL_TEXT if active else Color(0.72, 0.78, 0.85))
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	head.add_child(title)

	head.add_child(_make_tag(Catalog.CLASS_NAMES.get(cls_key, cls_key), Color(cls_col.r * 0.22, cls_col.g * 0.22, cls_col.b * 0.22, 0.92), cls_col))
	if playable:
		head.add_child(_make_tag("已实装", Color(0.06, 0.22, 0.24, 0.92), Color(0.42, 0.92, 0.84)))
	else:
		head.add_child(_make_tag("档案", Color(0.10, 0.14, 0.20, 0.85), COL_MUTE))

	var meta_text := Catalog.category_label(cat)
	if str(row.get("kind", "")) == "Upgrade":
		var upg: Dictionary = Commander.rules().upgrades.get(str(row.asset), {})
		var pts := int(upg.get("points", 0))
		if pts > 0:
			meta_text += " · 局内需 %d 升级点" % pts
	var meta_lbl := UiKit.make_label(meta_text, 11, COL_MUTE)
	right.add_child(meta_lbl)

	var desc_text := Catalog.description(row)
	var desc_lbl := UiKit.make_label(desc_text, 11, COL_SUB if active else COL_MUTE)
	desc_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	desc_lbl.max_lines_visible = 2
	desc_lbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	desc_lbl.size_flags_vertical = Control.SIZE_EXPAND_FILL
	right.add_child(desc_lbl)
	card.tooltip_text = "%s（%s · Lv.%d）\n%s" % [Catalog.display_name(row), Catalog.CLASS_NAMES.get(cls_key, cls_key), req_lv, desc_text]

	var status_pill := PanelContainer.new()
	status_pill.name = "StatusPill"
	status_pill.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var st_lbl := UiKit.make_label("", 11, COL_MUTE)
	st_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	if active:
		status_pill.add_theme_stylebox_override("panel", _panel_box(Color(0.06, 0.19, 0.14, 0.90), Color(0.24, 0.64, 0.44, 0.72), 4, 8, 3))
		st_lbl.text = "✓ 已自动激活"
		st_lbl.add_theme_color_override("font_color", Color(0.56, 0.94, 0.72))
	else:
		var req_xp := int(xp_by_lv.get(req_lv, 0))
		var diff_xp := maxi(0, req_xp - cur_xp)
		status_pill.add_theme_stylebox_override("panel", _panel_box(Color(0.055, 0.082, 0.120, 0.88), Color(0.16, 0.24, 0.34, 0.65), 4, 8, 3))
		st_lbl.text = "Lv.%d 自动激活（差 %d XP）" % [req_lv, diff_xp]
		st_lbl.add_theme_color_override("font_color", COL_MUTE)
	status_pill.add_child(st_lbl)
	right.add_child(status_pill)

	return card

func _make_tag(txt: String, bg_col: Color, fg_col: Color) -> PanelContainer:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", _panel_box(bg_col, Color(fg_col.r, fg_col.g, fg_col.b, 0.55), 3, 5, 1))
	var l := UiKit.make_label(txt, 10, fg_col)
	p.add_child(l)
	return p

func _vsep(h: int) -> ColorRect:
	var r := ColorRect.new()
	r.color = Color(0.24, 0.36, 0.48, 0.55)
	r.custom_minimum_size = Vector2(1, h)
	r.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	return r

func _panel_box(bg_col: Color, border_col: Color, radius: int, pad_x: int, pad_y: int) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg_col
	sb.border_color = border_col
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(radius)
	sb.content_margin_left = pad_x
	sb.content_margin_right = pad_x
	sb.content_margin_top = pad_y
	sb.content_margin_bottom = pad_y
	return sb

func _style_pill_button(btn: Button, active: bool, accent: Color) -> void:
	var normal := _panel_box(Color(0.06, 0.095, 0.145, 0.90), Color(0.18, 0.28, 0.40, 0.72), 5, 10, 4)
	var hover := _panel_box(Color(0.10, 0.16, 0.24, 0.96), accent, 5, 10, 4)
	var act_box := _panel_box(Color(accent.r * 0.22, accent.g * 0.26, accent.b * 0.32, 0.96), accent, 5, 10, 4)
	act_box.border_width_bottom = 2
	btn.add_theme_stylebox_override("normal", act_box if active else normal)
	btn.add_theme_stylebox_override("hover", act_box if active else hover)
	btn.add_theme_stylebox_override("pressed", act_box)
	btn.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	btn.add_theme_color_override("font_color", COL_TEXT if active else COL_SUB)
	btn.add_theme_color_override("font_hover_color", COL_TEXT)

func _style_level_button(btn: Button, selected: bool, state: String) -> void:
	var bg := Color(0.055, 0.080, 0.120, 0.88)
	var bd := Color(0.15, 0.24, 0.34, 0.65)
	var fg := COL_MUTE
	match state:
		"all":
			bg = Color(0.07, 0.11, 0.17, 0.92)
			bd = Color(0.24, 0.44, 0.64, 0.75)
			fg = COL_SUB
		"active":
			bg = Color(0.06, 0.20, 0.15, 0.92)
			bd = COL_EMERALD
			fg = COL_EMERALD
	if selected:
		bd = Color(0.95, 0.98, 1.0)
		fg = Color(1.0, 1.0, 1.0)
	var box := _panel_box(bg, bd, 4, 4, 2)
	if selected:
		box.set_border_width_all(2)
	btn.add_theme_stylebox_override("normal", box)
	btn.add_theme_stylebox_override("hover", _panel_box(bg.lightened(0.12), bd.lightened(0.2), 4, 4, 2))
	btn.add_theme_stylebox_override("pressed", box)
	btn.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	btn.add_theme_color_override("font_color", fg)
	btn.add_theme_color_override("font_hover_color", COL_TEXT)
