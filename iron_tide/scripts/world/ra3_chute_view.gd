extends Node2D
## A live skinned viewport for classic isometric maps. No pre-baked chute sprites.
const Chute = preload("res://scripts/world/ra3_parachute.gd")
var rider
var world
var viewport: SubViewport
var body: Node3D
var elapsed := 0.0
var landed := false
var lift := 0.0

static func ensure(u,w) -> void:
	if DisplayServer.get_name()=="headless" or (is_instance_valid(w.stage_3d) and w.stage_3d.ready_ok): return
	if u.has_meta(&"ra3_chute_view") and is_instance_valid(u.get_meta(&"ra3_chute_view")): return
	var view = new()
	view.rider = u
	view.world = w
	w.effects_root.add_child(view)
	u.set_meta(&"ra3_chute_view",view)
	view.global_position = u.global_position
	view.setup()

func setup() -> void:
	viewport = SubViewport.new()
	viewport.size = Vector2i(256,256)
	viewport.own_world_3d = true
	viewport.transparent_bg = true
	viewport.msaa_3d = Viewport.MSAA_4X
	add_child(viewport)
	var scene := Node3D.new()
	viewport.add_child(scene)
	var camera := Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = 128
	scene.add_child(camera)
	camera.position = Vector3(95,112,95)
	camera.look_at(Vector3(0,29,0))
	var light := DirectionalLight3D.new()
	scene.add_child(light)
	light.rotation_degrees = Vector3(-55,25,0)
	light.light_energy = 1.6
	camera.environment = Environment.new()
	camera.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	camera.environment.ambient_light_color = Color.WHITE
	camera.environment.ambient_light_energy = 0.65
	body = Chute.mount(scene,Chute.faction(rider),1.0)
	_process(0.0)

func _process(delta: float) -> void:
	if not is_instance_valid(rider) or rider._dead or not is_instance_valid(world):
		queue_free()
		return
	if world.paused or world.ended: return
	if not landed and not rider.special.has("t1_fall_rate"):
		landed = true
		global_position = rider.global_position
		lift = 0.0
		rider.remove_meta(&"ra3_chute_view")
	visible = world.position_visible_to("ally",global_position)
	if landed:
		elapsed += BattleClock.native_delta(delta)
		if Chute.pose(body,elapsed,true): queue_free()
	else:
		global_position = rider.global_position
		lift = float(rider.special.para_height)+rider.radius
		Chute.pose(body,BattleClock.native_delta(rider.special.para_age),false)
	queue_redraw()

func _draw() -> void:
	Iso.begin(self)
	draw_texture_rect(viewport.get_texture(),Rect2(-96,-132-lift,192,192),false)
