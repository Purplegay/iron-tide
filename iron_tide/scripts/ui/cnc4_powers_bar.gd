class_name Cnc4PowersBar
extends PanelContainer
## C&C4 GDI 指挥官支援能量条与 15 项支援技能 + 离子炮控制中心快速释放面板。
## 采用正版 C&C4 Apt.big 原版 GDI 冰蓝全息刻度网格底框、切角技能槽位、扫描线高亮框与能量条。

const UI_DIR := "res://assets/cnc4/gdi/ui/powers_hud/"

var battle = null
var _hdr: HBoxContainer
var _energy_label: Label
var _energy_bar: ProgressBar
var _cp_box: VBoxContainer
var _points: Label
var _points_bar: Cnc4CpBar
var _toggle_btn: Button
var _grid: GridContainer
var _collapsed := false
var _last_layout_key := ""
var _buttons: Dictionary = {} # power_id -> Button
var _cd_labels: Dictionary = {} # power_id -> Label
var _ion_btn: Button

var _slot_normal: StyleBox
var _slot_hover: StyleBox
var _slot_pressed: StyleBox
var _slot_disabled: StyleBox
var _slot_aim: StyleBox

static func _tex(file_name: String) -> Texture2D:
	var p := UI_DIR + file_name
	return load(p) as Texture2D if ResourceLoader.exists(p) else null

static func _box_tex(tex: Texture2D, margin: float, pad: float, mod: Color = Color.WHITE, tile_center := false) -> StyleBox:
	if tex == null:
		var fb := StyleBoxFlat.new()
		fb.bg_color = Color(0.05, 0.09, 0.14, 0.88) * mod
		fb.border_color = Color(0.28, 0.72, 1.0, 0.85) * mod
		fb.set_border_width_all(1)
		fb.set_corner_radius_all(4)
		fb.set_content_margin_all(pad)
		return fb
	var sb := StyleBoxTexture.new()
	sb.texture = tex
	sb.texture_margin_left = margin
	sb.texture_margin_right = margin
	sb.texture_margin_top = margin
	sb.texture_margin_bottom = margin
	sb.content_margin_left = pad
	sb.content_margin_right = pad
	sb.content_margin_top = pad
	sb.content_margin_bottom = pad
	sb.modulate_color = mod
	if tile_center:
		sb.axis_stretch_horizontal = StyleBoxTexture.AXIS_STRETCH_MODE_TILE
		sb.axis_stretch_vertical = StyleBoxTexture.AXIS_STRETCH_MODE_TILE
	return sb

func _mark_native_skin(node: Control) -> void:
	node.set_meta("ra3_skip", true)

func setup(target_battle) -> void:
	battle = target_battle
	name = "Cnc4PowersBar"
	mouse_filter = Control.MOUSE_FILTER_STOP
	_mark_native_skin(self)

	# 1. 正版 C&C4 GDI 冰蓝全息刻度网格大框
	var panel_tex := _tex("panel_frame.png")
	var panel_style := _box_tex(panel_tex, 18.0, 12.0, Color(1.0, 1.0, 1.0, 0.96), true)
	if panel_style is StyleBoxTexture:
		var st := panel_style as StyleBoxTexture
		st.content_margin_top = 11.0
		st.content_margin_bottom = 12.0
		st.content_margin_left = 13.0
		st.content_margin_right = 13.0
	add_theme_stylebox_override("panel", panel_style)

	# 2. 正版 GDI 按钮槽位（冰蓝切角 & 金黄扫描线瞄准框）
	var slot_blue := _tex("slot_blue.png")
	var slot_gold := _tex("slot_gold.png")
	_slot_normal = _box_tex(slot_blue, 10.0, 4.0, Color(0.92, 0.96, 1.0, 0.92))
	_slot_hover = _box_tex(slot_blue, 10.0, 4.0, Color(1.20, 1.28, 1.38, 1.0))
	_slot_pressed = _box_tex(slot_gold, 10.0, 4.0, Color(1.0, 0.96, 0.85, 1.0))
	_slot_disabled = _box_tex(slot_blue, 10.0, 4.0, Color(0.55, 0.64, 0.74, 0.62))
	_slot_aim = _box_tex(slot_gold, 10.0, 4.0, Color(1.12, 1.06, 0.90, 1.0))

	var vbox := VBoxContainer.new()
	_mark_native_skin(vbox)
	vbox.add_theme_constant_override("separation", 5)
	add_child(vbox)

	# 顶部标题栏：原版 GDI 蓝色闪电图标 + 能量读数 + 原版冰蓝切角「收起/展开」按钮
	_hdr = HBoxContainer.new()
	var hdr := _hdr
	_mark_native_skin(hdr)
	hdr.add_theme_constant_override("separation", 5)
	hdr.alignment = BoxContainer.ALIGNMENT_CENTER
	vbox.add_child(hdr)

	var bolt_tex := _tex("energy_bolt.png")
	if bolt_tex != null:
		var bolt := TextureRect.new()
		_mark_native_skin(bolt)
		bolt.texture = bolt_tex
		bolt.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		bolt.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		bolt.custom_minimum_size = Vector2(12, 16)
		bolt.mouse_filter = Control.MOUSE_FILTER_IGNORE
		hdr.add_child(bolt)

	_energy_label = Label.new()
	_mark_native_skin(_energy_label)
	_energy_label.text = "GDI 支援 · 0 / %d" % int(Cnc4PlayerPowers.MAX_ENERGY)
	_energy_label.add_theme_font_size_override("font_size", 12)
	_energy_label.add_theme_color_override("font_color", Color("#b8ecff"))
	_energy_label.add_theme_color_override("font_outline_color", Color(0.02, 0.08, 0.16, 0.95))
	_energy_label.add_theme_constant_override("outline_size", 3)
	_energy_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hdr.add_child(_energy_label)

	var tbtn_tex := _tex("toggle_btn.png")
	_toggle_btn = Button.new()
	_mark_native_skin(_toggle_btn)
	_toggle_btn.text = "收起"
	_toggle_btn.custom_minimum_size = Vector2(46, 22)
	_toggle_btn.add_theme_font_size_override("font_size", 10)
	_toggle_btn.add_theme_color_override("font_color", Color("#dff6ff"))
	_toggle_btn.add_theme_color_override("font_hover_color", Color("#ffffff"))
	_toggle_btn.add_theme_color_override("font_outline_color", Color(0.02, 0.09, 0.18, 0.95))
	_toggle_btn.add_theme_constant_override("outline_size", 2)
	_toggle_btn.add_theme_stylebox_override("normal", _box_tex(tbtn_tex, 7.0, 2.0, Color(0.95, 0.98, 1.0, 0.96)))
	_toggle_btn.add_theme_stylebox_override("hover", _box_tex(tbtn_tex, 7.0, 2.0, Color(1.22, 1.28, 1.35, 1.0)))
	_toggle_btn.add_theme_stylebox_override("pressed", _box_tex(tbtn_tex, 7.0, 2.0, Color(0.82, 0.92, 1.0, 1.0)))
	_toggle_btn.focus_mode = Control.FOCUS_NONE
	_toggle_btn.pressed.connect(func():
		_collapsed = not _collapsed
		_toggle_btn.text = "展开" if _collapsed else "收起")
	hdr.add_child(_toggle_btn)

	# 原版 GDI 能量槽与冰蓝扫描线填充条
	_energy_bar = ProgressBar.new()
	_mark_native_skin(_energy_bar)
	_energy_bar.max_value = Cnc4PlayerPowers.MAX_ENERGY
	_energy_bar.show_percentage = false
	_energy_bar.custom_minimum_size = Vector2(204, 10)
	_energy_bar.add_theme_stylebox_override("background", _box_tex(_tex("energy_bg.png"), 6.0, 2.0, Color(1.0, 1.0, 1.0, 0.95)))
	_energy_bar.add_theme_stylebox_override("fill", _box_tex(_tex("energy_fill.png"), 4.0, 0.0, Color(1.08, 1.15, 1.22, 1.0)))
	vbox.add_child(_energy_bar)

	# 人口 / 指挥点常驻读数与双段进度条（折叠技能网格时依然可见）
	_cp_box = VBoxContainer.new()
	_mark_native_skin(_cp_box)
	_cp_box.name = "CommandPointsBox"
	_cp_box.add_theme_constant_override("separation", 2)
	_cp_box.mouse_filter = Control.MOUSE_FILTER_PASS
	_cp_box.visible = false
	vbox.add_child(_cp_box)

	_points = Label.new()
	_mark_native_skin(_points)
	_points.name = "CommandPointsLabel"
	_points.text = "人口(指挥点) 0/90 · 余 90"
	_points.add_theme_font_size_override("font_size", 11)
	_points.add_theme_color_override("font_color", Color("#9ce6ff"))
	_points.add_theme_color_override("font_outline_color", Color(0.02, 0.08, 0.16, 0.95))
	_points.add_theme_constant_override("outline_size", 3)
	_points.mouse_filter = Control.MOUSE_FILTER_PASS
	_cp_box.add_child(_points)

	_points_bar = Cnc4CpBar.new()
	_points_bar.name = "CommandPointsBar"
	_points_bar.custom_minimum_size = Vector2(204, 7)
	_points_bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_cp_box.add_child(_points_bar)

	_grid = GridContainer.new()
	_mark_native_skin(_grid)
	_grid.columns = 5
	_grid.add_theme_constant_override("h_separation", 4)
	_grid.add_theme_constant_override("v_separation", 4)
	vbox.add_child(_grid)

	for row in Cnc4PlayerPowers.POWERS:
		var btn := _make_power_button(row)
		_grid.add_child(btn)
		_buttons[str(row.id)] = btn

	_ion_btn = _make_power_button(Cnc4PlayerPowers.ION_SPEC)
	_ion_btn.visible = false
	_grid.add_child(_ion_btn)
	_buttons[Cnc4PlayerPowers.ION_SPEC.id] = _ion_btn

func _make_power_button(row: Dictionary) -> Button:
	var pid := str(row.id)
	var btn := Button.new()
	_mark_native_skin(btn)
	btn.name = "Power_" + pid
	btn.custom_minimum_size = Vector2(40, 40)
	btn.focus_mode = Control.FOCUS_NONE
	btn.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	btn.expand_icon = true
	btn.add_theme_constant_override("icon_max_width", 30)
	btn.add_theme_font_size_override("font_size", 10)
	btn.add_theme_stylebox_override("normal", _slot_normal)
	btn.add_theme_stylebox_override("hover", _slot_hover)
	btn.add_theme_stylebox_override("pressed", _slot_pressed)
	btn.add_theme_stylebox_override("disabled", _slot_disabled)
	var ipath := str(row.get("icon", ""))
	if not ipath.is_empty() and ResourceLoader.exists(ipath):
		btn.icon = load(ipath)
	else:
		btn.text = str(row.get("short", "技"))

	# 居中冷却倒计时遮罩文字（不挤偏按钮内图标）
	var cd_lbl := Label.new()
	_mark_native_skin(cd_lbl)
	cd_lbl.set_anchors_preset(Control.PRESET_FULL_RECT)
	cd_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	cd_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	cd_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cd_lbl.add_theme_font_size_override("font_size", 13)
	cd_lbl.add_theme_color_override("font_color", Color("#eaf8ff"))
	cd_lbl.add_theme_color_override("font_outline_color", Color(0.01, 0.05, 0.12, 0.96))
	cd_lbl.add_theme_constant_override("outline_size", 4)
	cd_lbl.visible = false
	btn.add_child(cd_lbl)
	_cd_labels[pid] = cd_lbl

	btn.pressed.connect(func():
		if not is_instance_valid(battle):
			return
		if "cnc4_pending_power" in battle and str(battle.cnc4_pending_power) == pid:
			battle.cancel_cnc4_power_target()
			return
		var reason := Cnc4PlayerPowers.cast_reason(battle, "ally", pid)
		if not reason.is_empty():
			Events.emit_message(reason, Color(0.96, 0.72, 0.36))
			return
		battle.begin_cnc4_power_target(pid))
	return btn

func _apply_aim_highlight(btn: Button, aiming: bool) -> void:
	if aiming:
		btn.add_theme_stylebox_override("normal", _slot_aim)
		btn.add_theme_stylebox_override("hover", _slot_aim)
	else:
		btn.add_theme_stylebox_override("normal", _slot_normal)
		btn.add_theme_stylebox_override("hover", _slot_hover)

func _update_cd_label(pid: String, cd: float) -> void:
	var lbl: Label = _cd_labels.get(pid)
	if not is_instance_valid(lbl):
		return
	if cd > 0.05:
		lbl.text = "%d" % int(ceil(cd))
		lbl.visible = true
	else:
		lbl.visible = false

func _process(_delta: float) -> void:
	if not is_instance_valid(battle) or battle.roster_faction("ally") != "gdi":
		visible = false
		return
	var is_sup := Cnc4PlayerPowers.has_support_crawler(battle, "ally")
	var has_ion := Cnc4PlayerPowers.has_ion_cannon(battle, "ally")
	var show_cp := Cnc4Progression.Points.active(battle, "ally")
	visible = is_sup or has_ion or show_cp
	if not visible:
		return
	if is_instance_valid(_hdr):
		_hdr.visible = is_sup
	if is_instance_valid(_energy_bar):
		_energy_bar.visible = is_sup
	if is_sup:
		var en := Cnc4PlayerPowers.energy(battle, "ally")
		var ranks := int(floor(en / Cnc4PlayerPowers.POINTS_PER_RANK))
		var regen := Cnc4PlayerPowers.current_regen_rate(battle, "ally")
		var sec_per_rank := int(round(Cnc4PlayerPowers.POINTS_PER_RANK / maxf(0.001, regen)))
		_energy_bar.value = en
		_energy_label.text = "GDI 支援 · %d / %d（%d档）" % [int(floor(en)), int(Cnc4PlayerPowers.MAX_ENERGY), ranks]
		var en_tip := "GDI 支援系专属点数（每档 10 点，上限 50 点）\n当前速率：%d 秒 / 档（充能电容器可缩至 30 秒 / 档）\n仅支援爬行者存活时积攒；爬行者阵亡或切离支援系时清零。" % sec_per_rank
		if _energy_label.tooltip_text != en_tip:
			_energy_label.tooltip_text = en_tip
			_energy_bar.tooltip_text = en_tip
	if is_instance_valid(_cp_box):
		_cp_box.visible = show_cp
		if show_cp:
			var u: Vector2i = Cnc4Progression.Points.usage(battle, "ally")
			var cap: int = Cnc4Progression.Points.limit("ally")
			var used: int = u.x + u.y
			var remain: int = maxi(0, cap - used)
			var ptxt := "人口(指挥点) %d/%d（在训 %d）" % [used, cap, u.y] if u.y > 0 else "人口(指挥点) %d/%d · 余 %d" % [used, cap, remain]
			if _points.text != ptxt:
				_points.text = ptxt
			var pcol := Cnc4CpBar.status_color(used, cap)
			if not _points.has_theme_color_override(&"font_color") or _points.get_theme_color(&"font_color") != pcol:
				_points.add_theme_color_override(&"font_color", pcol)
			_points_bar.set_usage(u.x, u.y, cap)
			var cp_tip := "C&C4 人口上限（指挥点）\n在场部队：%d · 在训预占：%d · 上限：%d · 剩余：%d\n爬行者与防御建筑不占人口；阵亡或取消队列立即释放。" % [u.x, u.y, cap, remain]
			if _cp_box.tooltip_text != cp_tip:
				_cp_box.tooltip_text = cp_tip
				_points.tooltip_text = cp_tip
				_points_bar.tooltip_text = cp_tip
	_grid.visible = (is_sup and not _collapsed) or has_ion
	var layout_key := "%s_%s_%s_%s" % [is_sup, has_ion, show_cp, _collapsed]
	if layout_key != _last_layout_key:
		_last_layout_key = layout_key
		reset_size()
	var active_pid: String = str(battle.cnc4_pending_power) if "cnc4_pending_power" in battle else ""
	for row in Cnc4PlayerPowers.POWERS:
		var pid := str(row.id)
		var btn: Button = _buttons.get(pid)
		if not is_instance_valid(btn):
			continue
		btn.visible = is_sup and not _collapsed
		if not btn.visible:
			continue
		var reason := Cnc4PlayerPowers.cast_reason(battle, "ally", pid)
		var cd := Cnc4PlayerPowers.cooldown_left(battle, "ally", pid)
		btn.disabled = not reason.is_empty()
		_update_cd_label(pid, cd)
		var is_aim := active_pid == pid
		_apply_aim_highlight(btn, is_aim)
		if is_aim:
			btn.modulate = Color(1.08, 1.02, 0.86, 1.0)
		elif reason.is_empty():
			btn.modulate = Color(1.0, 1.0, 1.0, 1.0)
		else:
			btn.modulate = Color(0.62, 0.70, 0.80, 0.82)
		var state_line := "瞄准中（再次点击或右键取消）" if is_aim else ("点击选点释放（%d 点 / 第 %d 档 · T%d）" % [int(row.cost), int(row.get("rank", 1)), int(row.tier)] if reason.is_empty() else reason)
		btn.tooltip_text = "%s\n%s\n状态：%s" % [str(row.name), str(row.desc), state_line]

	_ion_btn.visible = has_ion
	if has_ion:
		var ipid := str(Cnc4PlayerPowers.ION_SPEC.id)
		var reason := Cnc4PlayerPowers.cast_reason(battle, "ally", ipid)
		var cd := Cnc4PlayerPowers.cooldown_left(battle, "ally", ipid)
		_ion_btn.disabled = not reason.is_empty()
		_update_cd_label(ipid, cd)
		var ion_aim := active_pid == ipid
		_apply_aim_highlight(_ion_btn, ion_aim)
		if ion_aim:
			_ion_btn.modulate = Color(1.08, 1.02, 0.86, 1.0)
		elif reason.is_empty():
			_ion_btn.modulate = Color(0.76, 0.98, 1.0, 1.0)
		else:
			_ion_btn.modulate = Color(0.62, 0.70, 0.80, 0.82)
		_ion_btn.tooltip_text = "%s\n%s\n状态：%s" % [Cnc4PlayerPowers.ION_SPEC.name, Cnc4PlayerPowers.ION_SPEC.desc, "瞄准中（左键锁定目标 / 右键取消）" if ion_aim else ("就绪！点击全图锁定目标" if reason.is_empty() else reason)]
