extends Node2D
## Orthographic support models. Their lifetime follows the originating simulation object.
const Models = preload("res://scripts/world/ra3_support_models.gd")
var source
var world
var kind: int
var body: Node3D
var vp: SubViewport

static func attach(actor, battle, index: int) -> void:
	if not is_instance_valid(battle) or Ra3World3DStage.is_active_for(battle): return
	var view = load("res://scripts/world/ra3_support_view.gd").new()
	view.source = actor
	view.world = battle
	view.kind = index
	battle.effects_root.add_child(view)

func _ready() -> void:
	z_index = 6
	vp = SubViewport.new()
	var size_px := 192 if kind == 0 else 96
	vp.size = Vector2i(size_px,size_px)
	vp.transparent_bg = true
	vp.own_world_3d = true
	vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child(vp)
	body = Node3D.new()
	vp.add_child(body)
	var tint: Color = source._col if kind < 2 or kind>=4 else Color.WHITE
	Models.mount(body,Models.IDS[mini(4,kind)],1.0,null,tint)
	var camera := Camera3D.new()
	vp.add_child(camera)
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = float(size_px)/1.5
	camera.position = Vector3(0,100,173.205)
	camera.look_at(Vector3.ZERO)
	var lights := Node3D.new()
	vp.add_child(lights)
	preload("res://scripts/units/ra3_lighting.gd").install(lights)
	_process(0.0)

func _process(_dt: float) -> void:
	if not is_instance_valid(source) or source.is_queued_for_deletion() or not is_instance_valid(world) or Ra3World3DStage.is_active_for(world):
		if kind>=4 and is_instance_valid(source):source.remove_meta("drone_views")
		queue_free()
		return
	var point: Vector2
	var lift: float
	var pitch: float
	var dir: Vector2
	if kind>=4:
		if source.is_dead() or source.special.get("repair_fleet",[]).size()<=kind-4:
			source.remove_meta("drone_views")
			queue_free()
			return
		var d:Dictionary=source.special.repair_fleet[kind-4]
		if d.hp<=0:
			visible=false
			return
		body.get_meta("drone_rig").sample_channels(body.get_meta("drone_clip"),d.get("age",0.0))
		point=d.pos
		dir=d.dir
		lift=18.0 if d.delay<=0 else 39.0
		pitch=0.0
	elif kind < 2:
		if not source.has_meta(&"ra3_flight") or not AlliedAbilities.alive(source):
			queue_free()
			return
		var run: Dictionary = source.get_meta(&"ra3_flight")
		if kind == 1 and (run.time < -0.3 or run.time >= 0.0):
			visible = false
			return
		var pose := Models.pose(run,kind == 1)
		point = pose.pos
		dir = run.dir
		lift = pose.height * 1.5
		pitch = pose.pitch
		if kind == 0: Models.animate(body,run.time+1.5,1.0)
	else:
		point = source.global_position
		dir = source._arc_to-source._arc_from
		lift = source._arc_z
		var progress := clampf(point.distance_to(source._arc_from)/maxf(0.01,source._arc_len),0,1)
		pitch = atan2(PI*source._arc_h*cos(progress*PI)-float(source.splinters.get("mirv_height",0)),maxf(0.01,source._arc_len))
	visible = world.position_visible_to("ally",point)
	if not visible: return
	global_position = point + Iso.lift_world_offset(lift)
	body.rotation = Vector3(0,Iso.eff_angle()-dir.angle(),pitch)
	vp.render_target_update_mode = SubViewport.UPDATE_ONCE
	queue_redraw()

func _draw() -> void:
	Iso.begin(self)
	draw_texture(vp.get_texture(),-Vector2(vp.size)*0.5)
