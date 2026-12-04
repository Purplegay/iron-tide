extends RefCounted
## 复用小地图的目标状态和坐标，仅在透视战场投影。
static func markers(tasks) -> Array:
	var result:Array=[]
	var state:Dictionary=tasks.state
	for mark:Dictionary in tasks.minimap_markers():
		if mark.get("optional",false) and mark.status!="active" and not mark.get("repair_online",false):continue
		var key:=str(mark.key)
		if key.begins_with("point") and key.trim_prefix("point").is_valid_int():
			var i:=int(key.trim_prefix("point"))
			mark.radius=tasks.POINT_RADIUS if state.kind in ["boss","defend","capture","control","research","rescue"] else 180.0
			match state.kind:
				"capture":mark.meter=float(state.progress)/60.0
				"control":mark.meter=float(state.control_scores[i])/tasks.CONTROL_POINT_CAP
				"defend":mark.meter=float(state.relay_work[i/2])/20.0
				"research":mark.meter=float(state.labs[0 if i==0 else 1])/45.0
				"rescue":mark.meter=tasks.rescue_progress(i)
		elif key=="escort_raid":mark.radius=140.0
		result.append(mark)
	return result

static func draw(stage,canvas:Control,tasks) -> void:
	var font:=ThemeDB.fallback_font
	for order in tasks.get_tree().get_nodes_in_group("expedition_keepsake_orders"):
		if order.world == tasks.world:
			draw_order(stage, canvas, order)
	var bounds:=canvas.get_rect().grow(160.0)
	for mark:Dictionary in markers(tasks):
		var at:Vector2=stage.world_2d_to_screen(mark.position,0.5)
		if not at.is_finite() or not bounds.has_point(at):continue
		var ink:Color=mark.get("color",UiKit.COL_SIDE_MISSION if mark.get("optional",false) else Color("#ffda59"))
		if mark.status=="done":ink=Color("#80ef9a")
		if mark.status=="base":ink=Color("#9ce8d8")
		if mark.status=="locked":ink=Color("#b5bbc7")
		if mark.has("countdown"):ink=Color.TOMATO
		if mark.get("box_phase", "") != "carry":
			stage.feedback.draw_ring(stage,canvas,mark.position,float(mark.get("radius",100.0)),ink)
		draw_object(stage, canvas, mark, at, ink)
		var label:=str(mark.title)
		if mark.get("tracked",false):label="追踪 · "+label
		if mark.status=="done":label="已完成 · "+label
		if mark.status=="locked":label="受保护 · "+label
		var meter:=clampf(float(mark.get("meter",0)),0.0,1.0)
		if mark.has("detail"):label+=" · "+str(mark.detail)
		elif mark.has("meter"):label+=" · %d%%"%floori(meter*100)
		var width:=font.get_string_size(label,HORIZONTAL_ALIGNMENT_LEFT,-1,15).x+16.0
		var origin:=at-Vector2(width/2,102 if mark.get("box_phase","")=="carry" else (70 if mark.has("box_phase") else 56))
		canvas.draw_rect(Rect2(origin,Vector2(width,24)),Color("#081522e6"))
		canvas.draw_string(font,origin+Vector2(8,17),label,HORIZONTAL_ALIGNMENT_LEFT,-1,15,ink)
		if mark.has("meter"):
			canvas.draw_rect(Rect2(origin+Vector2(0,24),Vector2(width,4)),Color("#192635"))
			canvas.draw_rect(Rect2(origin+Vector2(0,24),Vector2(width*meter,4)),ink)

const School = preload("res://scripts/expedition/yuriko_field.gd")
const Crate = preload("res://scripts/expedition/field_crate.gd")

static func draw_object(stage, canvas: Control, mark: Dictionary, at: Vector2, ink: Color) -> void:
	if mark.has("box_phase"):
		var carried: bool = mark.box_phase == "carry"
		var scale_factor := clampf(stage.feedback.pixel_scale(stage, mark.position), 0.65, 1.4)
		var size := Crate.ART.get_size() * (0.85 if carried else scale_factor * 1.25)
		var anchor := at - Vector2(0, 35 if carried else -6)
		var rect := Rect2(anchor - Vector2(size.x / 2, size.y), size)
		if not carried: canvas.draw_circle(at, size.x * 0.34, Color(0,0,0,0.35))
		canvas.draw_texture_rect(Crate.ART, rect, false)
		if carried or rect.grow(6).has_point(canvas.get_local_mouse_position()):
			canvas.draw_rect(rect.grow(2), ink, false, 2)
	elif mark.key == "futuretech_signal":
		canvas.draw_colored_polygon(PackedVector2Array([at+Vector2.UP*14,at+Vector2.RIGHT*11,at+Vector2.DOWN*14,at+Vector2.LEFT*11]),ink)
		canvas.draw_circle(at,5,Color.WHITE)
	elif str(mark.key).begins_with("school_"):
		var kind := str(mark.key).trim_prefix("school_")
		if School.FIND_ICONS.has(kind):
			canvas.draw_texture_rect(School.Icons.texture(School.FIND_ICONS[kind]),Rect2(at-Vector2(16,16),Vector2(32,32)),false)
		elif kind == "archive":
			canvas.draw_rect(Rect2(at-Vector2(10,16),Vector2(20,24)),ink)
		elif kind == "shelter":
			for x in [-18,18]: canvas.draw_line(at+Vector2(x,-18),at+Vector2(x,4),Color("#795c43"),4)
			canvas.draw_rect(Rect2(at-Vector2(26,24),Vector2(52,9)),Color("#798d87"))

static func draw_order(stage, canvas: Control, order) -> void:
	var world = order.world
	var ink: Color = order.COLOR
	if order.state.has("watch_left"):
		for actor in world.units + world.buildings:
			if world.actor_alive(actor) and actor.special.has("reed_watch") and world.actor_visible_to("ally",actor):
				stage.feedback.draw_ring(stage,canvas,actor.position,actor.radius+6,Color.GOLD)
	for event: Dictionary in order.state.get("events", []):
		draw_flight(stage,canvas,order,event)
	if not order.aiming or not order.ready_to_act() or not world.world_input_enabled(): return
	if not order.aim_anchor.is_finite() and world._pointer_over_ui(): return
	var point: Vector2 = order.aim_anchor if order.aim_anchor.is_finite() else world.world_mouse_pos()
	if not Rect2(Vector2.ZERO,Vector2.ONE*world.map_size).has_point(point): return
	var center: Vector2 = stage.world_2d_to_screen(point,0.12)
	if not center.is_finite(): return
	var area: Dictionary = order.area
	if order.id in ["mara","qiao"]:
		var axis: Vector2 = order.aim_heading(point)
		var start := point
		var end := point
		if order.id == "mara":
			for i in 3:
				stage.feedback.draw_ring(stage,canvas,order.beacon_drop(point,axis,i),area.radius,ink)
			start = order.beacon_drop(point,axis,0)
			end = order.beacon_drop(point,axis,2)
		else:
			var route: Dictionary = order.ruler_route(point)
			end = route.end
			axis = route.heading
			for p in [start,end]: stage.feedback.draw_ring(stage,canvas,p,route.width,ink)
			for sign_value in [-1,1]:
				var offset: Vector2 = axis.orthogonal()*route.width*sign_value
				segment(stage,canvas,start+offset,end+offset,ink)
			if order.aim_anchor.is_finite(): sprite(stage,canvas,"HTNK",point,axis,0,Color.WHITE)
		segment(stage,canvas,start,end,ink)
		for angle in [-0.5,0.5]: segment(stage,canvas,end,end-axis.rotated(angle)*32,ink)
		return
	if not area.has("radius"): return
	stage.feedback.draw_ring(stage,canvas,point,area.radius,ink)
	if area.has("reveal"):
		for i in 32:
			var a := TAU * i / 32.0
			var p: Vector2 = stage.world_2d_to_screen(point + Vector2.from_angle(a)*area.reveal,0.12)
			var q: Vector2 = stage.world_2d_to_screen(point + Vector2.from_angle(a+TAU/64.0)*area.reveal,0.12)
			if p.is_finite() and q.is_finite(): canvas.draw_line(p,q,Color(ink,0.8),2,true)
	canvas.draw_circle(center,3,ink)
	if order.id in ["lin","sami","marta"]:
		var targets: Array = order.rescue_targets(point) if order.id=="lin" else order.aid_targets(point)
		for unit in targets: stage.feedback.draw_ring(stage,canvas,unit.position,unit.radius+9,Color.LIGHT_GREEN)

static func segment(stage,canvas: Control,a: Vector2,b: Vector2,ink: Color) -> void:
	var last: Vector2 = stage.world_2d_to_screen(a,0.15)
	for i in range(1,13):
		var p: Vector2 = stage.world_2d_to_screen(a.lerp(b,i/12.0),0.15)
		if last.is_finite() and p.is_finite(): canvas.draw_line(last,p,ink,2,true)
		last = p

static func sprite(stage,canvas: Control,id: String,point: Vector2,axis: Vector2,lift: float,tint: Color) -> void:
	var art := RA2Art.art(id)
	if art.is_empty(): return
	var p: Vector2 = stage.world_2d_to_screen(point,lift/stage.world_px_per_3d)
	if not p.is_finite(): return
	var direction: Vector2 = stage.world_2d_to_screen(point+axis*40,lift/stage.world_px_per_3d)-p
	if not direction.is_finite(): return
	var frame := RA2Art.facing_index(direction.angle(),int(art.get("facings",8)))+int(art.get("facing_offset",0))
	var size: Vector2 = RA2Art.frame_size(art)*stage.feedback.pixel_scale(stage,point)
	RA2Art.draw_sprite(canvas,art,Rect2(p-size*0.5,size),RA2Art.src_rect(art,frame),tint)

static func draw_flight(stage,canvas: Control,order,event: Dictionary) -> void:
	match event.kind:
		"beacon_flight":
			var t: float = order.BEACON_DURATION-event.left
			if t < 0: return
			var axis: Vector2 = event.heading
			var first: Vector2 = order.beacon_drop(event.at,axis,0)
			var pos: Vector2 = first+axis*(t-order.FIRST_IMPACT+0.28)*order.BEACON_SPACING/order.BEACON_INTERVAL
			sprite(stage,canvas,"BEAG" if event.return_strike else "ORCA",pos,axis,72,Color.WHITE)
			for i in 3:
				var left: float = order.FIRST_IMPACT+i*order.BEACON_INTERVAL-t
				if left > 0 and left <= 0.28:
					var p: Vector2 = stage.world_2d_to_screen(order.beacon_drop(event.at,axis,i),72*left/0.28/stage.world_px_per_3d)
					if p.is_finite(): canvas.draw_circle(p,4,Color.GOLD)
		"lark":
			var axis: Vector2 = order.world.player_start().direction_to(event.at)
			if axis == Vector2.ZERO: axis = Vector2.RIGHT
			sprite(stage,canvas,"BEAG",event.at+axis*(1.0-event.left)*400+axis.orthogonal()*(event.lane-1.5)*48,axis,72,Color.WHITE)
		"ruler":
			var lift := clampf((event.left-order.DRIVE_TIME)/order.DROP_TIME,0,1)*260.0
			sprite(stage,canvas,"HTNK",order.drive_position(event,event.left),event.get("heading",Vector2(event.at).direction_to(event.end)),lift,Color.WHITE)
		"echo":
			sprite(stage,canvas,event.art,event.at,Vector2.from_angle(event.angle),0,Color(0.5,0.85,1,0.48))
