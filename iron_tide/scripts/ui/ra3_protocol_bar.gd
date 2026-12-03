extends Control

const Rules = preload("res://scripts/rules/ra3_soviet_protocols.gd")
const ART = "res://assets/ra3/t1_soviet/protocol_ui/"
const EXP_RING_STEPS := 24
const THREAT_PIP_WIDTHS := [0, 13, 22, 31, 40, 49, 58, 67, 76, 85, 94, 103, 112, 121, 129]
var battle
var entry = TextureButton.new()
var tree_panel = TextureRect.new()
var cards = []
var slots = {}
var pending = []
var confirm = TextureButton.new()
var cancel = TextureButton.new()
var points
var badge
var glow
var exp_ring: TextureProgressBar
var threat_clip: Control
var threat_fill: TextureRect
var threat_pips_shown := 0
var rack = VBoxContainer.new()
var bottom_limit=INF
var textures={}

func art(key:String) -> Texture2D:
	if not textures.has(key): textures[key]=load(ART+key+".png")
	return textures[key]

func place(parent,child,pos:Vector2,extent:Vector2) -> void:
	child.set_meta("ra3_skip",true)
	child.mouse_filter=MOUSE_FILTER_STOP if child is BaseButton else MOUSE_FILTER_IGNORE
	child.position=pos
	child.size=extent
	parent.add_child(child)

func sprite(parent,tex,pos,extent):
	var image=TextureRect.new()
	image.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	image.texture=tex
	place(parent,image,pos,extent)
	return image

func label(parent,text_value,pos,extent,font_size):
	var l=Label.new()
	l.text=text_value
	l.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
	l.add_theme_font_size_override("font_size",font_size)
	l.add_theme_color_override("font_color",Color("#fff2c8"))
	l.add_theme_color_override("font_outline_color",Color("#160f09"))
	l.add_theme_constant_override("outline_size",4)
	place(parent,l,pos,extent)
	return l

func button(parent,b,key,pos,extent) -> void:
	b.ignore_texture_size=true
	b.stretch_mode=TextureButton.STRETCH_SCALE
	b.focus_mode=FOCUS_NONE
	if key!="": b.texture_normal=art(key)
	place(parent,b,pos,extent)
	b.mouse_entered.connect(hover.bind(b))
	b.mouse_exited.connect(unhover.bind(b))
	b.pressed.connect(sound.bind(b,"click"))

func hover(b) -> void:
	if not b.disabled:
		b.self_modulate=Color(1.35,1.27,1.1)
		sound(b,"hover")

func unhover(b) -> void:
	b.self_modulate=Color.WHITE

func sound(b,kind:String) -> void:
	var tag="confirm_" if b==confirm else ("cancel_" if b==cancel else ("node_" if b in cards else ""))
	var key="r3sfx_protocol_"+tag+kind
	if key=="r3sfx_protocol_hover": key="r3sfx_protocol_node_hover"
	if GameData.ra2_sound_specs.has(key): Ra2Sfx.play_interface(key)

func setup(world) -> void:
	battle=world
	name="SovietProtocols"
	mouse_filter=MOUSE_FILTER_IGNORE
	size=Vector2(231,86)
	button(self,entry,"meter",Vector2.ZERO,size)
	threat_clip=Control.new()
	threat_clip.clip_contents=true
	place(entry,threat_clip,Vector2(70,42),Vector2(0,21))
	threat_fill=sprite(threat_clip,art("threat_bar"),Vector2.ZERO,Vector2(129,21))
	exp_ring=TextureProgressBar.new()
	exp_ring.texture_progress=art("exp_ring")
	exp_ring.fill_mode=TextureProgressBar.FILL_CLOCKWISE
	exp_ring.radial_initial_angle=0.0
	exp_ring.min_value=0.0
	exp_ring.max_value=float(EXP_RING_STEPS)
	exp_ring.step=1.0
	exp_ring.nine_patch_stretch=true
	place(entry,exp_ring,Vector2(3,19),Vector2(65,65))
	badge=sprite(entry,art("coin"),Vector2(18,33),Vector2(36,36))
	glow=sprite(entry,art("glow"),Vector2(-11.5,3.5),Vector2(95,95))
	entry.pressed.connect(toggle)
	rack.mouse_filter=MOUSE_FILTER_IGNORE
	rack.add_theme_constant_override("separation",1)
	get_parent().add_child(rack)
	for slot in Rules.ACTIVE_SLOTS:
		var b=TextureButton.new()
		b.custom_minimum_size=Vector2(58,58)
		button(rack,b,"frame",Vector2.ZERO,b.custom_minimum_size)
		b.pressed.connect(arm.bind(slot))
		sprite(b,null,Vector2(6,6),Vector2(46,46)).name="Art"
		var mask=TextureProgressBar.new()
		mask.fill_mode=TextureProgressBar.FILL_CLOCKWISE
		mask.tint_progress=Color(0.06,0.06,0.08,0.78)
		mask.max_value=1.0
		mask.step=0.001
		mask.nine_patch_stretch=true
		place(b,mask,Vector2(6,6),Vector2(46,46))
		mask.name="Charge"
		label(b,"",Vector2.ZERO,b.custom_minimum_size,17).name="Time"
		slots[slot]=b
	build_tree()
	refresh()

func build_tree() -> void:
	tree_panel.texture=art("panel")
	place(get_parent(),tree_panel,Vector2.ZERO,tree_panel.texture.get_size())
	tree_panel.mouse_filter=MOUSE_FILTER_STOP
	tree_panel.hide()
	label(tree_panel,"最高机密协议",Vector2(131,53),Vector2(234,54),26)
	points=sprite(tree_panel,art("coin"),Vector2(385,65),Vector2(36,36))
	for i in Rules.nodes().size():
		var b=TextureButton.new()
		var pos=Vector2(118+(i%3)*90,145+floori(i/3.0)*80)
		button(tree_panel,b,"",pos,Vector2(56,56))
		b.texture_normal=load(Rules.icon_path(Rules.nodes()[i].id))
		b.texture_hover=b.texture_normal
		sprite(b,art("selected"),Vector2(-5,-5),Vector2(66,67)).name="Ring"
		if i>=3: sprite(b,art("arrow"),Vector2(14,-20),Vector2(28,15)).name="Arrow"
		b.pressed.connect(choose.bind(i))
		cards.append(b)
	for b in [confirm,cancel]:
		button(tree_panel,b,"normal",Vector2(53 if b==confirm else 251,575),Vector2(170,47))
		b.texture_hover=art("hover")
		b.texture_pressed=art("hot")
		label(b,"确认" if b==confirm else "取消",Vector2.ZERO,b.size,19)
	confirm.pressed.connect(commit)
	cancel.pressed.connect(close)

func arm(slot:String) -> void:
	close()
	battle.arm_ra3_protocol(slot)

func pulse(item:CanvasItem,active:bool,low:float,seconds:float) -> void:
	if active==item.has_meta("protocol_pulse"): return
	if not active:
		item.get_meta("protocol_pulse").kill()
		item.remove_meta("protocol_pulse")
		item.modulate.a=1.0
		return
	var tween=item.create_tween().set_loops().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	tween.set_ignore_time_scale(true).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tween.tween_property(item,"modulate:a",low,seconds)
	tween.tween_property(item,"modulate:a",1.0,seconds)
	item.set_meta("protocol_pulse",tween)

func close() -> void:
	for i in pending: pulse(cards[i].get_node("Ring"),false,0.4,0.35)
	pending.clear()
	tree_panel.hide()

func toggle() -> void:
	if tree_panel.visible:
		close()
		return
	battle.arm_command("")
	tree_panel.move_to_front()
	tree_panel.show()
	refresh()
	if not can_process(): return
	tree_panel.modulate.a=0.0
	create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS).tween_property(tree_panel,"modulate:a",1.0,0.14)

func _input(event:InputEvent) -> void:
	if tree_panel.visible and event is InputEventKey and event.pressed and event.keycode==KEY_ESCAPE:
		close()
		get_viewport().set_input_as_handled()

func preview() -> Dictionary:
	var s=Rules.side_state(battle,"ally").duplicate(true)
	for i in pending:
		s.unlocked.append(i)
		s.points-=int(Rules.nodes()[i].cost)
	return s

func choose(i:int) -> void:
	if i in pending:
		for j in pending.duplicate():
			if j%3==i%3 and j>=i: pending.erase(j)
	elif Rules.check_unlock(preview(),i).ok:
		pending.append(i)
	refresh()

func commit() -> void:
	if battle.ended or pending.is_empty(): return
	var s=Rules.side_state(battle,"ally").duplicate(true)
	for i in pending:
		if not Rules.check_unlock(s,i).ok:
			close()
			return
		s.unlocked.append(i)
		s.points-=int(Rules.nodes()[i].cost)
	for i in pending: Rules.unlock(battle,"ally",i)
	close()
	refresh()

func arrange_at(bottom:float) -> void:
	bottom_limit=bottom
	var bounds=get_viewport_rect().size
	position=Vector2(0,minf(bounds.y-38,bottom)-size.y-7)
	rack.reset_size()
	rack.position=Vector2(3,maxf(62,minf(position.y-rack.size.y-4,(bounds.y-rack.size.y)*0.48)))
	var factor=minf(1.0,minf((bounds.y-12)/tree_panel.size.y,(bounds.x-12)/tree_panel.size.x))
	tree_panel.scale=Vector2.ONE*factor
	tree_panel.position=((bounds-tree_panel.size*factor)*0.5).round()

func counter(n:int):
	return art("point"+str(n) if n>0 else "coin")

func refresh() -> void:
	var s=Rules.side_state(battle,"ally")
	var cap=Rules.rank_threshold(s.rank)
	var threat_val=maxf(0.0,float(s.get("threat",0.0)))
	var pips=Rules.threat_pips(threat_val)
	var zone_name={"yellow":"黄色警戒","orange":"橙色警戒","red":"红色警戒"}.get(Rules.threat_zone(threat_val),"黄色警戒")
	var xp_mult=Rules.threat_xp_multiplier_for(threat_val)
	entry.tooltip_text="最高机密协议　等级 %d　可用点数 %d"%[s.rank,s.points]
	if cap>0.0: entry.tooltip_text+="\n经验 %d / %d"%[floori(float(s.xp)),roundi(cap)]
	entry.tooltip_text+="\n威胁值 %d / %d（%s · 协议经验 %.1f×）"%[roundi(threat_val),roundi(Rules.threat_max()),zone_name,xp_mult]
	badge.texture=counter(s.points)
	glow.visible=s.points>0
	pulse(glow,glow.visible,0.22,0.65)
	var exp_steps=EXP_RING_STEPS if cap<=0.0 else clampi(floori((float(s.xp)/cap)*float(EXP_RING_STEPS)),0,EXP_RING_STEPS)
	exp_ring.value=float(exp_steps)
	threat_pips_shown=pips
	threat_clip.size=Vector2(float(THREAT_PIP_WIDTHS[pips]),21.0)
	var visible_slots=[]
	for n in Rules.active_slot_nodes(battle,"ally"):
		visible_slots.append(n.slot)
		var b=slots[n.slot]
		var icon=cards[n.index].texture_normal
		b.get_node("Art").texture=icon
		var left=Rules.slot_cooldown_left(battle,"ally",n.slot)
		var mask=b.get_node("Charge")
		mask.texture_progress=icon
		mask.value=left/n.cooldown
		b.disabled=not Rules.can_cast_slot(battle,"ally",n.slot)
		b.get_node("Time").text=str(ceili(left)) if left>0 else ""
		var m=Rules.meta(n.id)
		b.tooltip_text=m.name+"　冷却 %d 秒\n"%n.cooldown+m.desc
		if b.disabled and left<=0: b.tooltip_text+="\n需要可用的苏联建造厂"
	for slot in slots: slots[slot].visible=slot in visible_slots
	arrange_at(bottom_limit)
	if not tree_panel.visible: return
	var draft=preview()
	points.texture=counter(draft.points)
	points.mouse_filter=MOUSE_FILTER_STOP
	points.tooltip_text="可用点数 %d"%draft.points
	confirm.disabled=pending.is_empty()
	confirm.modulate=Color("#939393") if confirm.disabled else Color.WHITE
	for i in cards.size():
		var n=Rules.nodes()[i]
		var m=Rules.meta(n.id)
		var b=cards[i]
		var result=Rules.check_unlock(draft,i)
		var learned=i in s.unlocked
		var chosen=i in pending
		b.disabled=not chosen and not result.ok
		b.modulate=Color.WHITE if learned or chosen or result.ok else Color("#665e59")
		var ring=b.get_node("Ring")
		ring.visible=chosen or learned or result.ok
		ring.texture=art("learned" if learned else "selected")
		pulse(ring,chosen,0.4,0.35)
		if not chosen: ring.modulate.a=0.35 if result.ok else 1.0
		if i>=3: b.get_node("Arrow").visible=n.prev in draft.unlocked
		var kind="被动" if n.cooldown==0 else "冷却 %d 秒"%n.cooldown
		var status="点击撤销" if chosen else ("点击选择" if result.ok else result.reason)
		b.tooltip_text="%s　%s\n%s\n%s"%[m.name,kind,m.desc,status]
