class_name Cnc4CrawlerSelector
extends Control
## C&C4 Tiberian Twilight 开局三系爬行者选择面板（Offense 进攻 / Defense 防御 / Support 支援）
## 严格对应 EA 官方 GDICrawlerB / GDICrawlerA / GDICrawlerC 三职业体系与原版图标。

signal crawler_selected(crawler_class: String)
signal selector_cancelled()

var _battle = null
var _selected := false
var _mode := "opening"

const CLASSES := [
	{
		"id": "offense",
		"key": "1",
		"title": "进攻爬行者",
		"en": "OFFENSE CLASS · GDICrawlerB",
		"accent": Color("f0a830"),
		"badge": "重装突击 · 正面破阵",
		"icon": "res://assets/cnc4/gdi/C4GDI_CRAWLER/button.png",
		"stats": "生命值 3000  |  四足重型步履机动\n能源 +250  |  自动补给 +120/2s（随科技提升）",
		"exclusive": "★ T1：斗牛犬、利爪、打击者、猎手、狼式、泰坦 Mk.II\n★ T2：突击队员、冲击波、沙暴悬浮导弹车\n★ T3：猛犸坦克 Mk.IV、乳齿象四足机甲、折射棱镜坦克",
		"desc": "以完整 T1~T3 重装机甲、高速突击载具与超重型决战兵器为核心的地面矛头，正面摧毁一切防线。",
	},
	{
		"id": "defense",
		"key": "2",
		"title": "防御爬行者",
		"en": "DEFENSE CLASS · GDICrawlerA",
		"accent": Color("4cb8ff"),
		"badge": "堡垒工事 · 阵地固守",
		"icon": "res://assets/cnc4/gdi/C4GDI_CRAWLER_DEF/button.png",
		"stats": "生命值 3000 + 护盾 600~1400  |  重装装甲履带\n维修光环 300px  |  双联范围爆破炮（T3 防空）",
		"exclusive": "★ 专属建筑：守护者火炮、导弹防御塔（T2 强化装甲）\n• 通用单位：猎手坦克、区域装甲兵\n• 开局空降附赠：1× 守护者火炮 + 1× 区域装甲兵",
		"desc": "最厚重的移动要塞，独享固定炮台与防空网修建权，自带 3D 能量护盾与范围友军维修，步步为营锁死战线。",
	},
	{
		"id": "support",
		"key": "3",
		"title": "支援爬行者",
		"en": "SUPPORT CLASS · GDICrawlerC",
		"accent": Color("44e3a8"),
		"badge": "空中机动 · 强力维修",
		"icon": "res://assets/cnc4/gdi/C4GDI_CRAWLER_SUP/button.png",
		"stats": "生命值 2000  |  悬浮飞行母舰（跨海越障）\n强力维修光环 320px (+34~56 HP/s)  |  4 联防空对地导弹",
		"exclusive": "★ 专属单位：奥卡突击战机（制空与对地）\n• 通用单位：猎手坦克、区域装甲兵\n• 开局空降附赠：1× 奥卡战机 + 1× 区域装甲兵",
		"desc": "收起后化身高速空中悬浮母舰无视地形转场，自带大范围强效战地维修光环，掌控立体空袭节奏。",
	},
]

func setup(battle, mode := "opening") -> void:
	_battle = battle
	_mode = mode
	name = "Cnc4CrawlerSelector"
	process_mode = Node.PROCESS_MODE_ALWAYS
	mouse_filter = Control.MOUSE_FILTER_STOP
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_build_ui()

func _build_ui() -> void:
	var backdrop := ColorRect.new()
	backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	backdrop.color = Color(0.03, 0.05, 0.09, 0.78)
	add_child(backdrop)

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)

	var frame := PanelContainer.new()
	frame.custom_minimum_size = Vector2(1060, 560)
	var frame_style := StyleBoxFlat.new()
	frame_style.bg_color = Color(0.06, 0.09, 0.14, 0.96)
	frame_style.border_color = Color("d8a848")
	frame_style.set_border_width_all(2)
	frame_style.set_corner_radius_all(8)
	frame_style.set_content_margin_all(24)
	frame_style.shadow_color = Color(0, 0, 0, 0.6)
	frame_style.shadow_size = 18
	frame.add_theme_stylebox_override("panel", frame_style)
	center.add_child(frame)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 16)
	frame.add_child(vbox)

	# 顶部指挥部标题栏
	var header := VBoxContainer.new()
	header.add_theme_constant_override("separation", 4)
	vbox.add_child(header)

	var sub_lbl := Label.new()
	sub_lbl.text = "GLOBAL DEFENSE INITIATIVE  //  COMMAND & CONQUER 4: TIBERIAN TWILIGHT"
	sub_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sub_lbl.add_theme_font_size_override("font_size", 12)
	sub_lbl.add_theme_color_override("font_color", Color("d8a848"))
	header.add_child(sub_lbl)

	var tier := Cnc4Progression.tech_tier(_battle, "ally") if _battle != null else 1
	var title_lbl := Label.new()
	if _mode == "switch":
		title_lbl.text = "自由切换 GDI 移动爬行者职业（免费轨道换装 · 当前 T%d 科技保留）" % tier
	elif _mode == "respawn":
		title_lbl.text = "轨道重构就绪 — 选择重新空降的 GDI 爬行者职业（T%d 科技保留）" % tier
	else:
		title_lbl.text = "选择你的 GDI 移动爬行者职业（轨道空降部署）"
	title_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title_lbl.add_theme_font_size_override("font_size", 22)
	title_lbl.add_theme_color_override("font_color", Color("f4f8ff"))
	header.add_child(title_lbl)

	var hint_lbl := Label.new()
	if _mode == "switch":
		hint_lbl.text = "选择目标职业立即回收旧爬行者并轨道空降新系（退还队列费用、保留全部已造单位/防御塔与 T%d 科技）；按 [Esc] 取消切换" % tier
	elif _mode == "respawn":
		hint_lbl.text = "点击任意职业卡片或按 [1] 进攻 / [2] 防御 / [3] 支援 立即在基地锚点空降新爬行者"
	else:
		hint_lbl.text = "点击下方任意职业卡片或按快捷键 [1] 进攻 / [2] 防御 / [3] 支援 立即呼叫轨道空降；局内随时可在爬行者面板免费换系与升级科技"
	hint_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hint_lbl.add_theme_font_size_override("font_size", 13)
	hint_lbl.add_theme_color_override("font_color", Color("9ab0cc"))
	header.add_child(hint_lbl)

	# 三系卡片横向排布
	var cards := HBoxContainer.new()
	cards.alignment = BoxContainer.ALIGNMENT_CENTER
	cards.add_theme_constant_override("separation", 18)
	cards.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vbox.add_child(cards)

	for spec in CLASSES:
		cards.add_child(_build_card(spec))

	if _mode == "switch":
		var foot := HBoxContainer.new()
		foot.alignment = BoxContainer.ALIGNMENT_CENTER
		vbox.add_child(foot)
		var cancel_btn := Button.new()
		cancel_btn.text = "取消切换  [Esc]"
		cancel_btn.custom_minimum_size = Vector2(220, 36)
		cancel_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		cancel_btn.pressed.connect(_cancel)
		foot.add_child(cancel_btn)

func _build_card(spec: Dictionary) -> Control:
	var accent: Color = spec["accent"]
	var card := PanelContainer.new()
	card.custom_minimum_size = Vector2(322, 410)
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	card.size_flags_vertical = Control.SIZE_EXPAND_FILL

	var st := StyleBoxFlat.new()
	st.bg_color = Color(0.08, 0.12, 0.19, 0.96)
	st.border_color = Color(accent.r, accent.g, accent.b, 0.72)
	st.set_border_width_all(2)
	st.set_corner_radius_all(6)
	st.set_content_margin_all(16)
	card.add_theme_stylebox_override("panel", st)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 10)
	card.add_child(vb)

	# 顶部徽标 + 快捷键
	var top_row := HBoxContainer.new()
	vb.add_child(top_row)

	var is_current: bool = _mode == "switch" and _battle != null and str(_battle.cnc4_crawler_class) == str(spec["id"])
	var badge := Label.new()
	badge.text = str(spec["badge"]) + ("  [当前职业]" if is_current else "")
	badge.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	badge.add_theme_font_size_override("font_size", 12)
	badge.add_theme_color_override("font_color", accent)
	top_row.add_child(badge)

	var key_lbl := Label.new()
	key_lbl.text = "[ %s ]" % str(spec["key"])
	key_lbl.add_theme_font_size_override("font_size", 13)
	key_lbl.add_theme_color_override("font_color", Color("e8f2ff"))
	top_row.add_child(key_lbl)

	# 图标 + 中英文名称
	var hero_row := HBoxContainer.new()
	hero_row.add_theme_constant_override("separation", 12)
	vb.add_child(hero_row)

	var icon_box := PanelContainer.new()
	icon_box.custom_minimum_size = Vector2(78, 78)
	var icon_st := StyleBoxFlat.new()
	icon_st.bg_color = Color(0.04, 0.06, 0.10, 1.0)
	icon_st.border_color = accent
	icon_st.set_border_width_all(2)
	icon_st.set_corner_radius_all(4)
	icon_st.set_content_margin_all(4)
	icon_box.add_theme_stylebox_override("panel", icon_st)
	hero_row.add_child(icon_box)

	var icon_tex := TextureRect.new()
	icon_tex.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon_tex.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon_tex.custom_minimum_size = Vector2(68, 68)
	var icon_path := str(spec["icon"])
	if ResourceLoader.exists(icon_path):
		icon_tex.texture = load(icon_path)
	icon_box.add_child(icon_tex)

	var name_col := VBoxContainer.new()
	name_col.alignment = BoxContainer.ALIGNMENT_CENTER
	name_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hero_row.add_child(name_col)

	var cname := Label.new()
	cname.text = str(spec["title"])
	cname.add_theme_font_size_override("font_size", 20)
	cname.add_theme_color_override("font_color", Color("ffffff"))
	name_col.add_child(cname)

	var ename := Label.new()
	ename.text = str(spec["en"])
	ename.add_theme_font_size_override("font_size", 11)
	ename.add_theme_color_override("font_color", Color("8ca4c0"))
	name_col.add_child(ename)

	var sep := HSeparator.new()
	vb.add_child(sep)

	# 核心属性
	var stats := Label.new()
	stats.text = str(spec["stats"])
	stats.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	stats.add_theme_font_size_override("font_size", 12)
	stats.add_theme_color_override("font_color", Color("d2e4f8"))
	vb.add_child(stats)

	# 专属产线框
	var ex_panel := PanelContainer.new()
	var ex_st := StyleBoxFlat.new()
	ex_st.bg_color = Color(0.05, 0.08, 0.13, 0.92)
	ex_st.border_color = Color(accent.r, accent.g, accent.b, 0.35)
	ex_st.set_border_width_all(1)
	ex_st.set_corner_radius_all(4)
	ex_st.set_content_margin_all(10)
	ex_panel.add_theme_stylebox_override("panel", ex_st)
	vb.add_child(ex_panel)

	var ex_lbl := Label.new()
	ex_lbl.text = str(spec["exclusive"])
	ex_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	ex_lbl.add_theme_font_size_override("font_size", 12)
	ex_lbl.add_theme_color_override("font_color", Color("f2f7ff"))
	ex_panel.add_child(ex_lbl)

	# 简介
	var desc := Label.new()
	desc.text = str(spec["desc"])
	desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	desc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	desc.add_theme_font_size_override("font_size", 12)
	desc.add_theme_color_override("font_color", Color("9ab2cc"))
	vb.add_child(desc)

	# 底部空降按钮
	var btn := Button.new()
	var verb := "切换并空降" if _mode == "switch" else ("重构空降" if _mode == "respawn" else "轨道空降")
	btn.text = "%s：%s  [%s]" % [verb, str(spec["title"]), str(spec["key"])]
	btn.custom_minimum_size = Vector2(0, 42)
	btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	var btn_st := StyleBoxFlat.new()
	btn_st.bg_color = Color(accent.r * 0.28, accent.g * 0.28, accent.b * 0.28, 0.95)
	btn_st.border_color = accent
	btn_st.set_border_width_all(2)
	btn_st.set_corner_radius_all(4)
	var btn_hover := btn_st.duplicate() as StyleBoxFlat
	btn_hover.bg_color = Color(accent.r * 0.48, accent.g * 0.48, accent.b * 0.48, 1.0)
	btn.add_theme_stylebox_override("normal", btn_st)
	btn.add_theme_stylebox_override("hover", btn_hover)
	btn.add_theme_stylebox_override("pressed", btn_hover)
	btn.add_theme_font_size_override("font_size", 14)
	btn.add_theme_color_override("font_color", Color("ffffff"))
	var cid := str(spec["id"])
	btn.pressed.connect(func(): _choose(cid))
	vb.add_child(btn)
	return card

func _unhandled_key_input(event: InputEvent) -> void:
	if _selected or not visible:
		return
	if event is InputEventKey and event.pressed and not event.echo:
		var kc := (event as InputEventKey).keycode
		if kc == KEY_1 or kc == KEY_KP_1:
			_choose("offense")
			get_viewport().set_input_as_handled()
		elif kc == KEY_2 or kc == KEY_KP_2:
			_choose("defense")
			get_viewport().set_input_as_handled()
		elif kc == KEY_3 or kc == KEY_KP_3:
			_choose("support")
			get_viewport().set_input_as_handled()
		elif kc == KEY_ESCAPE and _mode == "switch":
			_cancel()
			get_viewport().set_input_as_handled()

func _cancel() -> void:
	if _selected:
		return
	_selected = true
	if _battle != null and is_instance_valid(_battle) and _battle.has_method("cancel_cnc4_class_switch"):
		_battle.cancel_cnc4_class_switch()
	selector_cancelled.emit()
	queue_free()

func _choose(crawler_class: String) -> void:
	if _selected:
		return
	_selected = true
	if _battle != null and is_instance_valid(_battle) and _battle.has_method("choose_cnc4_crawler_class"):
		_battle.choose_cnc4_crawler_class(crawler_class)
	crawler_selected.emit(crawler_class)
	queue_free()
