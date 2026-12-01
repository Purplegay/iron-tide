extends VBoxContainer

const Army=preload("res://scripts/expedition/army.gd")
const Plan=preload("res://scripts/expedition/reinforcement_plan.gd")
const Insights=preload("res://scripts/expedition/insights.gd")
const Style=preload("res://scripts/expedition/ui_style.gd")
signal changed(ok:bool)
var picked:=""
var times:Dictionary={}
var plan:Dictionary={}

class Slot extends Button:
	var board
	var unit_id:=""
	var slot_index:=-1

	func _get_drag_data(_at:Vector2) -> Variant:
		if unit_id.is_empty():return null
		board.select_unit(unit_id)
		var ghost:=UiKit.make_label(text,14,Style.CYAN)
		set_drag_preview(ghost)
		return {"board":board,"unit":unit_id}

	func _can_drop_data(_at:Vector2,payload:Variant) -> bool:
		if not payload is Dictionary or payload.get("board")!=board:return false
		var id:String=payload.get("unit","")
		return id!=unit_id and (slot_index>=0 or id in Expedition.state.active_roster)

	func _drop_data(at:Vector2,payload:Variant) -> void:
		if _can_drop_data(at,payload):board.move(payload.unit,self)

func _ready() -> void:
	size_flags_horizontal=Control.SIZE_EXPAND_FILL
	add_theme_constant_override("separation",10)
	var run:Dictionary=Expedition.state
	plan=Army.deployment(run)
	for unit:Dictionary in plan.field+plan.reserve:
		if not str(unit.get("hero","")).is_empty():continue
		var due:=Plan.delay_for(unit.id,"",run,str(unit.get("variant","")))
		times[unit.id]=minf(float(times.get(unit.id,INF)),due)
	var active:=section("本关出战",Style.CYAN_DIM)
	var slots:=make_grid(active,280.0,4)
	var cells:=Expedition.formation_slots()
	for i in cells.size():tile(slots,cells[i],i)
	var reserve:=section("预备兵种",Style.BORDER)
	var reserves:=make_grid(reserve,220.0,6)
	for id:String in Army.available(run):
		if id not in cells:tile(reserves,id,-1)
	tile(reserves,"",-1)

func make_grid(parent:VBoxContainer,card_width:float,max_columns:int) -> GridContainer:
	var grid:=GridContainer.new()
	grid.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	grid.add_theme_constant_override("h_separation",8)
	grid.add_theme_constant_override("v_separation",8)
	parent.add_child(grid)
	var update:=func():
		var viewport_w:=get_viewport_rect().size.x
		var available:=grid.size.x if grid.size.x>0.0 else maxf(0.0,viewport_w-76.0)
		var cap:=2 if viewport_w<=1024.0 else max_columns
		var min_cols:=1 if viewport_w<=1024.0 else 2
		grid.columns=clampi(floori((available+8.0)/(card_width+8.0)),min_cols,cap)
	grid.resized.connect(update)
	update.call()
	return grid

func section(title:String,border_color:Color) -> VBoxContainer:
	var panel:=Style.make_surface(Style.BG_PANEL,border_color,7,12,10)
	add_child(panel)
	var column:=VBoxContainer.new()
	column.add_theme_constant_override("separation",8)
	panel.add_child(column)
	column.add_child(UiKit.make_label(title,16,Style.GOLD))
	return column

func _slot_style(bg:Color,border:Color,pad_left:int,pad_right:int,border_w:=1) -> StyleBoxFlat:
	var sb:=Style.box_style(bg,border,6,8,6)
	sb.set_border_width_all(border_w)
	sb.content_margin_left=pad_left
	sb.content_margin_right=pad_right
	return sb

func tile(parent:Control,id:String,index:int) -> void:
	var button:=Slot.new()
	button.board=self
	button.unit_id=id
	button.slot_index=index
	button.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	button.size_flags_vertical=Control.SIZE_EXPAND_FILL
	button.custom_minimum_size.y=60
	button.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	button.toggle_mode=true
	button.add_theme_font_size_override("font_size",13)
	button.text="↩ 拖回预备栏" if index<0 else "空槽 %02d"%[index+1]
	var current:=int(plan.counts.get(id,0))
	var maximum:=0
	var is_drop_zone:bool=index<0 and id.is_empty()
	var pad_left:=56 if not id.is_empty() else 10
	var pad_right:=58 if (index>=0 and not id.is_empty()) else 10
	var base_bg:Color=Style.WARN_BG if is_drop_zone else (Style.BG_CARD if not id.is_empty() else Style.BG_SUB)
	var base_bd:Color=Style.WARN_BORDER if is_drop_zone else (Style.CYAN_DIM if index>=0 and not id.is_empty() else Style.BORDER)
	button.add_theme_stylebox_override("normal",_slot_style(base_bg,base_bd,pad_left,pad_right,1))
	button.add_theme_stylebox_override("hover",_slot_style(Color("#1d3549") if not is_drop_zone else Color("#4a2220"),Style.CYAN if not is_drop_zone else Style.WARN,pad_left,pad_right,1))
	button.add_theme_stylebox_override("pressed",_slot_style(Color("#203b4f"),Style.GOLD,pad_left,pad_right,2))
	button.add_theme_stylebox_override("hover_pressed",_slot_style(Color("#26465d"),Style.GOLD_BRIGHT,pad_left,pad_right,2))
	button.add_theme_stylebox_override("focus",_slot_style(Color(0,0,0,0),Color(0,0,0,0),pad_left,pad_right,0))
	button.add_theme_color_override("font_color",Style.WARN if is_drop_zone else (Color.WHITE if not id.is_empty() else Style.TEXT_DIM))
	button.add_theme_color_override("font_hover_color",Color.WHITE)
	button.add_theme_color_override("font_pressed_color",Style.GOLD_BRIGHT)

	if not id.is_empty():
		var owned:=int(plan.owned.get(id,0))
		button.text=Army.training_name(id)
		if index>=0:
			maximum=mini(mini(Army.limit(id),owned),current+int(plan.remaining))
			button.text+="\n当前 %d / 最多 %d"%[current,maximum]
		else:
			button.text+="\n预备 %d"%owned
		if times.has(id):button.text+="\n首批 "+Insights.time_text(times[id])
		var portrait:=UnitIcon.new()
		portrait.animate=false;portrait.show_status=false
		portrait.setup(GameData.get_unit(id),Style.CYAN)
		portrait.custom_minimum_size=Vector2(44,36)
		portrait.mouse_filter=Control.MOUSE_FILTER_IGNORE
		button.add_child(portrait)
		portrait.set_anchors_and_offsets_preset(Control.PRESET_CENTER_LEFT)
		portrait.offset_left=6;portrait.offset_right=50
		portrait.offset_top=-18;portrait.offset_bottom=18
		button.alignment=HORIZONTAL_ALIGNMENT_LEFT
	if index>=0 and not id.is_empty():
		var controls:=HBoxContainer.new()
		button.add_child(controls)
		controls.set_anchors_and_offsets_preset(Control.PRESET_CENTER_RIGHT)
		controls.offset_left=-54;controls.offset_right=-4
		controls.offset_top=-12;controls.offset_bottom=12
		controls.add_theme_constant_override("separation",3)
		for delta:int in [-1,1]:
			var step:=Style.make_button("−" if delta<0 else "+","cyan" if delta>0 else "stepper",13,24)
			step.custom_minimum_size=Vector2(24,24)
			step.tooltip_text=("减少" if delta<0 else "增加")+" 1 个"+Army.training_name(id)+"出战"
			step.disabled=current<=0 if delta<0 else current>=maximum
			controls.add_child(step)
			step.pressed.connect(func():changed.emit(Expedition.adjust_deployment(id,delta)))
	parent.add_child(button)
	button.pressed.connect(choose.bind(button))

func select_unit(id:String) -> void:
	picked=id
	for tile_button in find_children("*","Button",true,false):
		if tile_button is Slot:tile_button.set_pressed_no_signal(not id.is_empty() and tile_button.unit_id==id)

func choose(target:Slot) -> void:
	if picked.is_empty() or target.unit_id==picked:
		select_unit("" if picked==target.unit_id else target.unit_id)
	elif target.slot_index<0 and picked not in Expedition.state.active_roster:
		select_unit(target.unit_id)
	else:
		move(picked,target)

func move(id:String,target:Slot) -> void:
	var ok:bool
	if target.slot_index < 0 and not target.unit_id.is_empty():
		# Bring the reserve into the exact slot vacated by the outgoing type.
		var source_slot:=Expedition.formation_slots().find(id)
		ok=source_slot>=0 and target.unit_id not in Expedition.state.active_roster and Expedition.move_formation(target.unit_id,source_slot)
	else:
		ok=Expedition.move_formation(id,target.slot_index)
	select_unit("")
	changed.emit(ok)
