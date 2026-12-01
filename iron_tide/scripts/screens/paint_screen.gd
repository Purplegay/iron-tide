extends Control
## Player cosmetics are stored per unit; team colours are chosen in the menus.
const NightShift=preload("res://scripts/units/night_shift.gd")
const Styles=preload("res://scripts/units/unit_cosmetics.gd")
const Showcase=preload("res://scripts/ui/unit_showcase.gd")
const EXCLUSIVE_SKINS = MetaProgress.Cosmetics.EXCLUSIVE_SKINS
var exclusive_only: CheckBox
var series: OptionButton
var units: OptionButton
var slots: VBoxContainer
var preview
var view_hint:Label
var wallet: Label
var status: Label
var unit_id := ""
var initial_unit := ""
var return_to_refit := false
var back_button: Button
const SERIES_KEYS := ["ra3", "yr_units", "yr_buildings"]
var bookmarks = preload("res://scripts/ui/progression_bookmarks.gd").new()
class TreadStrip extends Control:
	var tread:Texture2D
	var phase:=0.0
	var sample: Showcase.TrackSample
	func _process(_delta:float) -> void:
		phase = sample.phase * 16.0 / VehicleTracks.STEP
		queue_redraw()
	func _draw() -> void:
		if tread==null:return
		draw_rect(Rect2(Vector2.ZERO,size),UiKit.COL_PANEL_2)
		for row in [-1,1]:
			for col in range(ceili(size.x/16)+1):
				var center:=Vector2(col*16-phase,size.y*(0.5+row*0.21))
				draw_texture_rect(tread,Rect2(center-Vector2(8,7),Vector2(16,14)),false)

var tread_strip:TreadStrip
var tread_button:Button
var structure_trial := ""
var structure: TextureRect
var fx_strip: Control
var fx_host: Node2D
var fx_button: Button
var preview_shot := 0
var workshop: ScrollContainer
var _root_layout: VBoxContainer
var _wide_workspace: HBoxContainer
var _narrow_host: Control
var _unit_sidebar_list: VBoxContainer
var _unit_sidebar_scroll: ScrollContainer
var _unit_sidebar_buttons: Dictionary = {}
var _unit_search: LineEdit
var _stage_card: PanelContainer
var _slots_card: PanelContainer
var _sidebar_card: PanelContainer
var _slots_scroll: ScrollContainer
var _stats_panel: VBoxContainer
var _is_wide_paint := false
var _paint_layout_ready := false

func _make_paint_card(border := Color(0.20, 0.40, 0.60, 0.78), bg := Color(0.055, 0.085, 0.128, 0.97), pad := 10) -> PanelContainer:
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

func _ready() -> void:
	var bg:=ColorRect.new()
	bg.color=Color("#0a1019")
	add_child(bg)
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	_root_layout = VBoxContainer.new()
	_root_layout.name = "PaintRootLayout"
	_root_layout.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_root_layout.offset_left = 14
	_root_layout.offset_right = -14
	_root_layout.offset_top = 10
	_root_layout.offset_bottom = -10
	_root_layout.add_theme_constant_override("separation", 8)
	add_child(_root_layout)

	# 顶部唯一单行极薄条（标题 + 钱包 + 统计 + 返回）
	var top_bar := _make_paint_card(Color(0.20, 0.42, 0.62, 0.68), Color(0.055, 0.090, 0.140, 0.96), 8)
	top_bar.name = "PaintTopBar"
	_root_layout.add_child(top_bar)
	var top_row := HBoxContainer.new()
	top_row.add_theme_constant_override("separation", 12)
	top_bar.add_child(top_row)
	var back=UiKit.make_button("← 返回单位改造" if return_to_refit else "← 返回主菜单", 13)
	back.custom_minimum_size = Vector2(126, 32)
	back_button=back
	back.pressed.connect(func():
		if return_to_refit: queue_free()
		else: get_tree().change_scene_to_file("res://scenes/main.tscn"))
	top_row.add_child(back)
	top_row.add_child(UiKit.make_label("涂装工房",20,UiKit.COL_ACCENT_2))
	var sub_hint := UiKit.make_label("逐兵种独立装配，阵营色在主菜单或开战菜单选择",12,UiKit.COL_DIM)
	sub_hint.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	sub_hint.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top_row.add_child(sub_hint)
	wallet=UiKit.make_label("",13,UiKit.COL_GOLD)
	wallet.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	top_row.add_child(wallet)
	var stats_button=UiKit.make_button("建造统计", 12)
	stats_button.custom_minimum_size = Vector2(88, 30)
	top_row.add_child(stats_button)

	# 建造统计折叠抽屉（默认收起）
	_stats_panel = VBoxContainer.new()
	_stats_panel.hide()
	_root_layout.add_child(_stats_panel)
	var stats_card := _make_paint_card(Color(0.22, 0.42, 0.62, 0.72), Color(0.05, 0.08, 0.12, 0.96), 8)
	_stats_panel.add_child(stats_card)
	var report=UiKit.make_label("",13,UiKit.COL_TEXT)
	report.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	stats_card.add_child(report)
	stats_button.pressed.connect(func():
		_stats_panel.visible = not _stats_panel.visible
		if _stats_panel.visible:
			report.text = preload("res://scripts/world/production_counts.gd").summary()
		stats_button.text = "收起统计" if _stats_panel.visible else "建造统计")

	# 宽屏三栏主体（左：兵种侧栏 / 中：大号模型舞台 / 右：外观槽位工作区）
	_wide_workspace = HBoxContainer.new()
	_wide_workspace.name = "PaintWideWorkspace"
	_wide_workspace.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_wide_workspace.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_wide_workspace.add_theme_constant_override("separation", 10)
	_root_layout.add_child(_wide_workspace)

	# 窄屏兼容滚动宿（< 1080px 如 900×500 书签回归测试自动切此模式）
	var narrow_scroll := UiKit.make_scroll(false)
	narrow_scroll.name = "PaintNarrowScroll"
	narrow_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	narrow_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	narrow_scroll.visible = false
	_root_layout.add_child(narrow_scroll)
	var narrow_col := VBoxContainer.new()
	narrow_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	narrow_col.add_theme_constant_override("separation", 8)
	narrow_scroll.add_child(narrow_col)
	_narrow_host = narrow_scroll

	# 左侧兵种侧边栏
	_sidebar_card = _make_paint_card(Color(0.20, 0.42, 0.64, 0.80), Color(0.048, 0.076, 0.118, 0.98), 8)
	_sidebar_card.name = "PaintSidebar"
	_sidebar_card.custom_minimum_size = Vector2(268, 0)
	_sidebar_card.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var sb_col := VBoxContainer.new()
	sb_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sb_col.size_flags_vertical = Control.SIZE_EXPAND_FILL
	sb_col.add_theme_constant_override("separation", 6)
	_sidebar_card.add_child(sb_col)
	series=UiKit.make_option(["红警 3 · 配件装配","尤里的复仇 · 单位","尤里的复仇 · 建筑"],0,13)
	series.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sb_col.add_child(series)
	units=OptionButton.new()
	units.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	units.hide()
	sb_col.add_child(units)
	_unit_search = LineEdit.new()
	_unit_search.name = "PaintUnitSearch"
	_unit_search.placeholder_text = "搜兵种 / 建筑…"
	_unit_search.clear_button_enabled = true
	_unit_search.custom_minimum_size.y = 28
	_unit_search.add_theme_font_size_override("font_size", 12)
	_unit_search.text_changed.connect(func(_t: String): _filter_sidebar_units())
	sb_col.add_child(_unit_search)
	exclusive_only=CheckBox.new()
	exclusive_only.text="仅看有专属外观"
	exclusive_only.add_theme_font_size_override("font_size", 12)
	exclusive_only.tooltip_text="列出可装配专属皮肤、挂件或武器特效的单位与建筑。"
	sb_col.add_child(exclusive_only)
	exclusive_only.toggled.connect(func(_enabled:bool):_list_units())
	series.item_selected.connect(_change_series)
	units.item_selected.connect(func(i):_select_unit(str(units.get_item_metadata(i))))
	_unit_sidebar_scroll = UiKit.make_scroll(false)
	_unit_sidebar_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_unit_sidebar_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	sb_col.add_child(_unit_sidebar_scroll)
	_unit_sidebar_list = VBoxContainer.new()
	_unit_sidebar_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_unit_sidebar_list.add_theme_constant_override("separation", 4)
	_unit_sidebar_scroll.add_child(_unit_sidebar_list)

	# 中央大号展示舞台
	_stage_card = _make_paint_card(Color(0.20, 0.42, 0.64, 0.78), Color(0.045, 0.072, 0.112, 0.97), 10)
	_stage_card.name = "PaintStageCard"
	_stage_card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_stage_card.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_stage_card.size_flags_stretch_ratio = 1.05
	var stage_col := VBoxContainer.new()
	stage_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	stage_col.size_flags_vertical = Control.SIZE_EXPAND_FILL
	stage_col.add_theme_constant_override("separation", 6)
	_stage_card.add_child(stage_col)
	preview=Showcase.new()
	preview.workshop_view=true
	preview.size_flags_vertical = Control.SIZE_EXPAND_FILL
	stage_col.add_child(preview)
	structure=TextureRect.new()
	structure.custom_minimum_size.y=220
	structure.size_flags_vertical = Control.SIZE_EXPAND_FILL
	structure.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	structure.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	stage_col.add_child(structure)
	structure.draw.connect(_draw_ramp_preview)
	view_hint=UiKit.make_label("左键点击暂停 · 按住左右拖动看朝向 · 静置 5 秒归位",12,UiKit.COL_DIM)
	view_hint.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	stage_col.add_child(view_hint)
	status=UiKit.make_label("",13,UiKit.COL_ACCENT_2)
	status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	stage_col.add_child(status)

	# 右侧外观槽位区
	_slots_card = _make_paint_card(Color(0.20, 0.42, 0.64, 0.78), Color(0.050, 0.080, 0.122, 0.97), 10)
	_slots_card.name = "PaintSlotsCard"
	_slots_card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_slots_card.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_slots_card.size_flags_stretch_ratio = 0.95
	_slots_scroll = UiKit.make_scroll(false)
	_slots_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_slots_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_slots_card.add_child(_slots_scroll)
	slots=VBoxContainer.new()
	slots.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	slots.add_theme_constant_override("separation", 8)
	_slots_scroll.add_child(slots)

	_wide_workspace.add_child(_sidebar_card)
	_wide_workspace.add_child(_stage_card)
	_wide_workspace.add_child(_slots_card)
	workshop = _slots_scroll

	resized.connect(_sync_paint_responsive)
	_sync_paint_responsive()

	var saved_series:=SERIES_KEYS.find(bookmarks.get_value("paint_series","ra3"))
	series.select(maxi(0,saved_series))
	exclusive_only.set_pressed_no_signal(bookmarks.get_value("paint_exclusive",false)==true)
	if not initial_unit.is_empty() and not GameData.get_unit(initial_unit).is_empty():
		series.select(0 if Styles.is_ra3(GameData.get_unit(initial_unit)) else 1)
		unit_id=initial_unit
		if not _has_exclusive(initial_unit): exclusive_only.set_pressed_no_signal(false)
		# A direct link starts at the model and equipment rather than an old scroll offset.
		bookmarks.config.set_value("scroll","paint/"+SERIES_KEYS[series.selected]+"/"+initial_unit,0)
		_list_units()
	else:
		_change_series(series.selected)

func _reparent_paint(node: Control, target: Control) -> void:
	if node.get_parent() == target:
		return
	if node.get_parent() != null:
		node.get_parent().remove_child(node)
	target.add_child(node)

func _sync_paint_responsive() -> void:
	var w := size.x if size.x > 0.0 else get_viewport_rect().size.x
	var want_wide := w <= 0.0 or w >= 1080.0
	if _paint_layout_ready and want_wide == _is_wide_paint:
		return
	_paint_layout_ready = true
	_is_wide_paint = want_wide
	var narrow_scroll := _narrow_host as ScrollContainer
	var narrow_col := narrow_scroll.get_child(0) as VBoxContainer
	if want_wide:
		narrow_scroll.visible = false
		_wide_workspace.visible = true
		units.hide()
		_unit_search.show()
		_unit_sidebar_scroll.show()
		_sidebar_card.custom_minimum_size = Vector2(268, 0)
		_stage_card.custom_minimum_size = Vector2(0, 0)
		_reparent_paint(_sidebar_card, _wide_workspace)
		_reparent_paint(_stage_card, _wide_workspace)
		_reparent_paint(_slots_card, _wide_workspace)
		_reparent_paint(slots, _slots_scroll)
		_slots_scroll.visible = true
		workshop = _slots_scroll
	else:
		_wide_workspace.visible = false
		narrow_scroll.visible = true
		units.show()
		_unit_search.hide()
		_unit_sidebar_scroll.hide()
		_sidebar_card.custom_minimum_size = Vector2(0, 0)
		_stage_card.custom_minimum_size = Vector2(0, 320)
		_reparent_paint(_sidebar_card, narrow_col)
		_reparent_paint(_stage_card, narrow_col)
		_reparent_paint(_slots_card, narrow_col)
		_reparent_paint(slots, _slots_card)
		_slots_scroll.visible = false
		workshop = narrow_scroll
	if not unit_id.is_empty():
		bookmarks.restore(workshop, "paint/" + SERIES_KEYS[series.selected] + "/" + unit_id)

func _filter_sidebar_units() -> void:
	if not is_instance_valid(_unit_search):
		return
	var q := _unit_search.text.strip_edges().to_lower()
	for id: String in _unit_sidebar_buttons:
		var btn: Button = _unit_sidebar_buttons[id]
		if q.is_empty():
			btn.visible = true
		else:
			btn.visible = btn.text.to_lower().contains(q) or id.to_lower().contains(q)

func _refresh_sidebar_unit_styles() -> void:
	for id: String in _unit_sidebar_buttons:
		var btn: Button = _unit_sidebar_buttons[id]
		var sel := id == unit_id
		btn.set_pressed_no_signal(sel)
		var bg := Color(0.10, 0.24, 0.38, 0.98) if sel else Color(0.065, 0.102, 0.152, 0.92)
		var bd := Color(0.32, 0.80, 1.0, 0.98) if sel else Color(0.16, 0.28, 0.42, 0.68)
		var s := StyleBoxFlat.new()
		s.bg_color = bg
		s.border_color = bd
		s.set_border_width_all(1)
		if sel:
			s.border_width_left = 4
		s.set_corner_radius_all(5)
		s.content_margin_left = 8
		s.content_margin_right = 8
		s.content_margin_top = 4
		s.content_margin_bottom = 4
		btn.add_theme_stylebox_override("normal", s)
		btn.add_theme_stylebox_override("pressed", s)
		btn.add_theme_color_override("font_color", Color.WHITE if sel else UiKit.COL_TEXT)

func _change_series(_index:int) -> void:
	unit_id=str(bookmarks.get_value("paint_unit/"+SERIES_KEYS[series.selected],""))
	_list_units()

func _remember_selection() -> void:
	bookmarks.set_value("paint_series",SERIES_KEYS[series.selected])
	bookmarks.set_value("paint_exclusive",exclusive_only.button_pressed)
	if not unit_id.is_empty():
		bookmarks.set_value("paint_unit/"+SERIES_KEYS[series.selected],unit_id)
	bookmarks.save()

func _exit_tree() -> void:
	bookmarks.remember(workshop,true)
	bookmarks.save()

func _list_units() -> void:
	units.clear()
	for child in _unit_sidebar_list.get_children():
		_unit_sidebar_list.remove_child(child)
		child.queue_free()
	_unit_sidebar_buttons.clear()
	if series.selected==2:
		for id in ["TESLA","NABNKR","NAFLAK","NAREFN"]:
			_add_candidate(GameData.get_building(id))
	else:
		for data:Dictionary in GameData.units:
			if Styles.is_ra3(data)!=(series.selected==0):continue
			if series.selected==1 and (not data.get("ra2",false) or not GameData.unit_in_production_catalog(data.id)):continue
			_add_candidate(data)
		# Explicit refit links also support units absent from the normal production catalog.
		if not initial_unit.is_empty():
			var requested:=GameData.get_unit(initial_unit)
			if not requested.is_empty() and Styles.is_ra3(requested)==(series.selected==0):
				var present:=false
				for i in units.item_count:
					if units.get_item_metadata(i)==initial_unit: present=true
				if not present: _add_candidate(requested)
	units.disabled=units.item_count==0
	if units.disabled:
		_select_unit("")
		return
	var index:=0
	for i in units.item_count:
		if units.get_item_metadata(i)==unit_id:
			index=i
			break
	units.select(index)
	_select_unit(str(units.get_item_metadata(index)))

func _has_exclusive(id:String) -> bool:
	return EXCLUSIVE_SKINS.has(id) or Styles.EXCLUSIVE_MOUNTS.has(id) or Effects.Looks.CHOICES.has(id)

func _add_candidate(data:Dictionary) -> void:
	var id:String=data.id
	if exclusive_only.button_pressed and not _has_exclusive(id):return
	var idx := units.item_count
	var label_name := str(data.name)
	units.add_item(label_name)
	units.set_item_metadata(idx,id)
	var btn := UiKit.make_button(label_name + ("  ★" if _has_exclusive(id) else ""), 13)
	btn.name = "PaintSelect_" + id
	btn.toggle_mode = true
	btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
	btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	btn.custom_minimum_size.y = 34
	btn.pressed.connect(func():
		units.select(idx)
		units.item_selected.emit(idx))
	_unit_sidebar_list.add_child(btn)
	_unit_sidebar_buttons[id] = btn

func _select_unit(id:String) -> void:
	bookmarks.remember(workshop)
	unit_id=id
	_remember_selection()
	_refresh_sidebar_unit_styles()
	_filter_sidebar_units()
	if tread_strip != null: _set_tread_preview(false)
	tread_strip=null
	tread_button=null
	structure_trial=""
	wallet.text="钻石　%d　·　皮肤券　%d　·　外观累计胜场　%d"%[MetaProgress.balance("diamonds"),MetaProgress.academy.get("skin_ticket",0),MetaProgress.appearance_wins()]
	preview_shot=0
	fx_button=null
	for child in slots.get_children():
		slots.remove_child(child)
		child.queue_free()
	if id.is_empty():
		preview.hide()
		structure.hide()
		view_hint.hide()
		set_process(false)
		status.text="当前分类暂无符合条件的外观。"
		bookmarks.restore(workshop,"paint/empty")
		return
	if series.selected==0:
		_slot("整机涂装","paint",Styles.PAINT)
		_slot("顶部装饰","top",Styles.TOP)
		_slot("悬浮挂件","wing",Styles.WINGS)
		_slot("尾部挂件","tail",Styles.TAILS)
		if VehicleTracks.supports_tire_skin(id):
			_slot("轮胎印","track",Styles.TRACKS)
			tread_strip=TreadStrip.new()
			tread_strip.sample=preview.track_sample
			tread_strip.custom_minimum_size.y=44
			tread_strip.clip_contents=true
			tread_strip.mouse_filter=Control.MOUSE_FILTER_IGNORE
			slots.add_child(tread_strip)
			tread_strip.hide()
			tread_strip.set_process(false)
	elif series.selected==1 or id=="NAREFN":
		var skins:Dictionary=Styles.SKINS.duplicate() if series.selected==1 else {"stock":"原版"}
		if EXCLUSIVE_SKINS.has(id):
			var exclusive:String=EXCLUSIVE_SKINS[id]
			skins[exclusive]=MetaProgress.Cosmetics.display_name(exclusive)
		_slot("整套皮肤","skin",skins)
	if Effects.Looks.CHOICES.has(id):
		var look:String=Effects.Looks.CHOICES[id]
		var choices:={"stock":"原版"}
		choices[look]=Effects.Looks.NAMES[look]
		_slot("武器特效","weapon_fx",choices)
		var row:=HBoxContainer.new()
		slots.add_child(row)
		fx_button=UiKit.make_button("试放特效")
		fx_button.disabled=MetaProgress.cosmetic_style(id).get("weapon_fx","stock")=="stock"
		fx_button.pressed.connect(_sample)
		row.add_child(fx_button)
		fx_strip=Control.new()
		fx_strip.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		fx_strip.custom_minimum_size=Vector2(200,88 if look in ["love_peace",Effects.Looks.BlueArc.ID] else 55)
		if look in ["molten_duet","reentry","time_fracture","duplex"]:fx_strip.custom_minimum_size.y=106
		if look==Effects.Looks.Sonar.ID:fx_strip.custom_minimum_size.y=106
		fx_strip.clip_contents=true
		row.add_child(fx_strip)
		if look==Effects.Looks.BlueArc.ID:
			fx_strip.custom_minimum_size.y=154
			var terrain:=TextureRect.new()
			terrain.texture=preload("res://assets/ra3/terrain/grass.png")
			terrain.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
			terrain.stretch_mode=TextureRect.STRETCH_TILE
			terrain.mouse_filter=Control.MOUSE_FILTER_IGNORE
			fx_strip.add_child(terrain)
			terrain.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		fx_host=Node2D.new()
		fx_strip.add_child(fx_host)
		fx_host.transform=Transform2D(Iso.eff_angle(),Iso.up(),0,Vector2.ZERO).affine_inverse()
	status.text="外观设置随兵种保存，进入战斗时生效。"
	structure.visible=series.selected==2
	preview.visible=not structure.visible
	view_hint.visible=preview.visible
	if structure.visible:
		var art:=RA2Art.art(id)
		var region:=AtlasTexture.new()
		region.atlas=art.get("tex")
		region.region=RA2Art.src_rect(art,0)
		structure.texture=region
		_update_structure_skin()
	else:
		set_process(false)
		preview.show_unit(id)
	bookmarks.restore(workshop,"paint/"+SERIES_KEYS[series.selected]+"/"+id)

func _structure_skin() -> String:
	return structure_trial if not structure_trial.is_empty() else MetaProgress.cosmetic_style(unit_id).get("skin","stock")

func _try_outfit(key:String,value:String) -> void:
	if structure.visible:
		structure_trial=value
		_update_structure_skin()
	else:
		preview.try_outfit(key,value)
		if key == "track": _set_tread_preview(false)

func _set_tread_preview(enabled: bool) -> void:
	preview.set_track_preview(enabled)
	tread_strip.tread = preview.track_sample.tread
	tread_strip.visible = preview.track_sample.visible
	tread_strip.phase = 0.0
	tread_strip.set_process(tread_strip.visible)
	tread_strip.queue_redraw()
	tread_button.text = "结束预览" if tread_strip.visible else "预览轮胎印"

func _update_structure_skin() -> void:
	var styled:bool=unit_id=="NAREFN" and _structure_skin()==NightShift.ID
	structure.material=HouseColor.material_for(HouseColor.player_color(),HouseColor.PaintMode.NONE,3 if styled else 0)
	set_process(styled and structure.visible)
	structure.queue_redraw()

func _process(_delta:float) -> void:
	if structure.visible:structure.queue_redraw()

func _draw_ramp_preview() -> void:
	if unit_id!="NAREFN" or structure.texture==null or _structure_skin()!=NightShift.ID:return
	var frame:=structure.texture.get_size()
	var scale_factor:=minf(structure.size.x/frame.x,structure.size.y/frame.y)
	NightShift.ramp(structure,(structure.size-frame*scale_factor)/2,scale_factor,1.0-fposmod(Time.get_ticks_msec()/3000.0,1.0))

func _sample() -> void:
	var picker:OptionButton=slots.find_child("weapon_fx",true,false)
	var look:String=picker.get_item_metadata(picker.selected)
	if look=="stock":return
	for child in fx_host.get_children():child.free()
	preview_shot+=1
	var at:=Vector2(fx_strip.size.x*0.62,fx_strip.size.y*0.5)
	if look in ["molten_duet","time_fracture","reentry"]:
		var center:=fx_host.to_local(fx_strip.get_global_transform()*at)
		match look:
			"molten_duet":
				Effects.Looks.Signature.spawn(fx_host,center,"molten_red")
				Effects.Looks.Signature.spawn(fx_host,center,"molten_gold",0.12)
			"time_fracture":Effects.Looks.Signature.spawn(fx_host,center,"chrono_sample")
			"reentry":Effects.Looks.Signature.spawn(fx_host,center,"meteor_sample")
	elif look==Effects.Looks.Sonar.ID:
		var origin:=fx_strip.get_global_transform()
		var muzzle:=fx_host.to_local(origin*(at-Vector2(75,0)))
		var hit:=fx_host.to_local(origin*at)
		Effects.Looks.Sonar.spawn(fx_host,muzzle,true,hit-muzzle,0,hit-muzzle)
		Effects.Looks.Sonar.spawn(fx_host,hit,false,Vector2.RIGHT,0.35)
	elif look==Effects.Looks.BlueArc.ID:
		var origin:=fx_strip.get_global_transform()
		Effects.Looks.BlueArc.spawn(fx_host,fx_host.to_local(origin*(at-Vector2(107,0))),true,Iso.eff_angle())
		Effects.Looks.BlueArc.spawn(fx_host,fx_host.to_local(origin*at),false,0.0,0.09)
	elif look in ["duplex","spectrum"]:
		var kind:="yr_bolt" if look=="spectrum" else "laser"
		if look=="duplex":look="prism_red" if preview_shot%2==0 else "prism_blue"
		var origin:=fx_strip.get_global_transform()
		Effects.spawn_beam(origin*(at-Vector2(110,0)),origin*at,Color.WHITE,kind,2.6,0.45,look,fx_host)
		if look in ["prism_blue","prism_red"]:
			for offset in [Vector2(43,-20),Vector2(38,22)]:
				Effects.spawn_beam(origin*at,origin*(at+offset),Color.WHITE,kind,2.2,0.36,look,fx_host,true)
	else:Effects.Looks.impact(fx_host,fx_host.to_local(fx_strip.get_global_transform()*at),look)

func _mount_controls(row:HBoxContainer,key:String) -> Button:
	var button := UiKit.make_button("调整挂件",14)
	button.tooltip_text="调整位置、三轴旋转、整体缩放和分轴拉伸；支持圆环拖动与快捷键。"
	button.name = "Adjust_"+key
	row.add_child(button)
	button.pressed.connect(_open_mount_editor.bind(key,button))
	return button

func _open_mount_editor(key:String, button:Button) -> void:
	if button.disabled or has_node("MountEditor"): return
	var model:Ra3UnitModel=preview.actor._ra3_model
	if model==null:
		status.text="当前预览无法加载 3D 模型。"
		return
	preview.actor.velocity=Vector2.ZERO
	preview.edit_mount=key
	preview.refresh_outfit()
	_root_layout.hide()
	var editor=preload("res://scripts/ui/mount_position_editor.gd").new()
	editor.name="MountEditor"
	add_child(editor)
	editor.open(model,unit_id,key)
	editor.closed.connect(func(saved:bool):
		remove_child(editor)
		editor.queue_free()
		preview.edit_mount=""
		preview.refresh_outfit()
		_root_layout.show()
		button.grab_focus()
		if saved: status.text="挂件位置、旋转与尺寸已保存。")

func _slot(label:String,key:String,options:Dictionary) -> void:
	if key in ["top","tail"]:
		options=options.duplicate()
		for value in options.keys():
			if not MetaProgress.Cosmetics.available(unit_id,key,value):options.erase(value)
	var row:=HBoxContainer.new()
	slots.add_child(row)
	var caption=UiKit.make_label(label,15,UiKit.COL_TEXT)
	caption.custom_minimum_size.x=110
	row.add_child(caption)
	var picker:=OptionButton.new()
	picker.name=key
	picker.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	row.add_child(picker)
	var adjust:Button=_mount_controls(row,key) if key in Styles.MOUNT_SLOTS else null
	var details := UiKit.make_label("",14,UiKit.COL_TEXT)
	details.name = "EffectText_"+key
	details.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	slots.add_child(details)
	var describe := func(value:String):
		if adjust!=null:
			adjust.disabled=value=="stock" or not MetaProgress.cosmetic_owned(value)
			adjust.tooltip_text="请先装配"+label if adjust.disabled else "调整"+label+"的位置"
		var description := MetaProgress.Cosmetics.effect_text(unit_id,key,value)
		picker.tooltip_text = description
		details.text = description
		details.visible = value!="stock" or key in ["skin","weapon_fx","paint","track"]
	var saved:String=MetaProgress.cosmetic_style(unit_id).get(key,"stock")
	var buy=UiKit.make_button("购买并装配",14)
	buy.name="Buy_"+key
	row.add_child(buy)
	buy.hide()
	if key == "track":
		tread_button = UiKit.make_button("预览轮胎印",14)
		tread_button.name = "Preview_track"
		row.add_child(tread_button)
		tread_button.pressed.connect(func(): _set_tread_preview(not tread_strip.visible))
	for value:String in options:
		var text:String=options[value]
		if not MetaProgress.cosmetic_owned(value):
			var wins:=MetaProgress.Cosmetics.wins_required(value)
			var research:=MetaProgress.Cosmetics.research_required(value)
			if research>0:text+=" · 累计研究 %d 项科技"%research
			elif wins>0:text+=" · %d 胜"%wins
			elif MetaProgress.Cosmetics.win_reward_only(unit_id,value):text+=" · 胜场奖励待开放"
			elif MetaProgress.Cosmetics.victory_tier(value)>0:text+=" · "+MetaProgress.Cosmetics.requirement(value)
			else:text+=" · %d 钻石"%MetaProgress.Cosmetics.price(key)
		picker.add_item(text)
		picker.set_item_metadata(picker.item_count-1,value)
		picker.get_popup().set_item_tooltip(picker.item_count-1,MetaProgress.Cosmetics.effect_text(unit_id,key,value))
		if value==saved:picker.select(picker.item_count-1)
	describe.call(picker.get_item_metadata(picker.selected))
	buy.pressed.connect(func():
		var value:String=picker.get_item_metadata(picker.selected)
		if not MetaProgress.buy_cosmetic(unit_id,key,value):
			status.text="购买未成功，请检查余额或存档。"
			return
		_select_unit(unit_id)
		status.text="已购买并装配「%s」，所有适用单位共享同名外观。"%options[value])
	picker.item_selected.connect(func(i):
		var value:String=picker.get_item_metadata(i)
		describe.call(value)
		var owned:=MetaProgress.cosmetic_owned(value)
		var wins:=MetaProgress.Cosmetics.wins_required(value)
		var award:=MetaProgress.Cosmetics.victory_tier(value)>0
		var wins_only:=MetaProgress.Cosmetics.win_reward_only(unit_id,value)
		buy.visible=not owned and not award and not wins_only
		var ticket := key in ["skin","weapon_fx"] and int(MetaProgress.academy.get("skin_ticket",0)) > 0
		buy.disabled=not ticket and MetaProgress.balance("diamonds")<MetaProgress.Cosmetics.price(key)
		buy.text = "使用皮肤券并装配" if ticket else "购买并装配"
		if not owned:
			var research:=MetaProgress.Cosmetics.research_required(value)
			if research>0:
				status.text="累计研究 %d 项科技解锁「%s」，当前已研究 %d 项。"%[research,options[value],MetaProgress.researched_count()]
			elif wins>0:
				status.text="累计 %d 胜解锁「%s」，还差 %d 胜。"%[wins,options[value],maxi(0,wins-MetaProgress.appearance_wins())]
			elif wins_only:
				status.text="这项胜场奖励尚未开放。"
			elif award:
				status.text=MetaProgress.Cosmetics.requirement(value)+"后解锁。"
			else:
				var message:="余额不足，需 %d 钻石。" if buy.disabled else "购买并装配需 %d 钻石，同名外观仅付费一次。"
				status.text="将使用 1 张皮肤券。" if ticket else message%MetaProgress.Cosmetics.price(key)
			if key!="weapon_fx":
				_try_outfit(key,value)
				status.text="预览中 · "+status.text
			if key=="weapon_fx":
				fx_button.disabled=false
				_sample()
			return
		if MetaProgress.set_cosmetic(unit_id,key,value):
			status.text="%s · %s已保存" % [units.get_item_text(units.selected),label]
			if key=="weapon_fx":
				fx_button.disabled=value=="stock"
				for child in fx_host.get_children():child.free()
				if not fx_button.disabled:_sample()
			else:_try_outfit(key,value)
		else:
			picker.select(maxi(0,options.keys().find(MetaProgress.cosmetic_style(unit_id).get(key,"stock"))))
			describe.call(picker.get_item_metadata(picker.selected))
			status.text="外观未保存，请检查本地存档。")
