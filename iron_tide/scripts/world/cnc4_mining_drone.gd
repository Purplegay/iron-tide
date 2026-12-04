extends Node2D
## Render only. Mining and storage advance on the station's native simulation clock.
const FOLDER := "res://assets/cnc4/gdi/C4GDI_MINING_DRONE/"
var model: Node3D
var viewport: SubViewport
var cargo: MeshInstance3D
var stage
var altitude := 0.0

func _ready() -> void:
	var b = get_parent()
	var pack := Cnc4Projectile3D._load_model("mining_drone")
	if pack.is_empty():
		set_process(false)
		return
	model = Node3D.new()
	if Ra3World3DStage.is_active_for(b.battle):
		_attach_ra3_map(b.battle.stage_3d)
	else:
		_attach_ra2_map()
	for i in pack.meshes.size():
		var mesh := MeshInstance3D.new()
		mesh.mesh = pack.meshes[i]
		var mat := ShaderMaterial.new()
		Cnc4BuildingModel.setup_cnc4_surface(mat,pack.doc.pieces[i],FOLDER,b._col,true)
		mesh.material_override = mat
		model.add_child(mesh)
	cargo = MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = Vector3(12,8,12)
	cargo.mesh = box
	cargo.position.y = -5
	var paint := StandardMaterial3D.new()
	paint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	cargo.material_override = paint
	model.add_child(cargo)
	_process(0)

func _attach_ra3_map(active_stage) -> void:
	stage = active_stage
	stage._root_3d.add_child(model)
	model.scale = Vector3.ONE * 0.8 / stage.world_px_per_3d

func _attach_ra2_map() -> void:
	stage = null
	z_index = 20
	viewport = SubViewport.new()
	viewport.own_world_3d = true
	viewport.transparent_bg = true
	viewport.size = Vector2i(128,128)
	viewport.msaa_3d = Viewport.MSAA_4X
	add_child(viewport)
	viewport.add_child(model)
	var camera := Camera3D.new()
	viewport.add_child(camera)
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = 80
	camera.position = Vector3(0,90,140)
	camera.look_at(Vector3.ZERO)
	var lights := Node3D.new()
	viewport.add_child(lights)
	preload("res://scripts/units/ra3_lighting.gd").install(lights)

func _process(_dt: float) -> void:
	if not is_instance_valid(model): return
	var b = get_parent()
	var state: Dictionary = b.special.get("cnc4_mining",{})
	model.visible = not b._dead and state.has("destination") and Ra3World3DStage.actor_visible_for_3d_subviewport(b)
	if is_instance_valid(stage):
		_tick_ra3_map(state)
	else:
		_tick_ra2_map(state)

func _tick_ra2_map(state: Dictionary) -> void:
	if viewport == null: return
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS if model.visible else SubViewport.UPDATE_DISABLED
	if model.visible: _sample_flight(state)
	queue_redraw()

func _tick_ra3_map(state: Dictionary) -> void:
	if not model.visible: return
	_sample_flight(state)
	model.position = stage.world_2d_to_3d(global_position, true, altitude / stage.world_px_per_3d)

func _sample_flight(state: Dictionary) -> void:
	var b = get_parent()
	var t := float(state.elapsed)
	var progress := smoothstep(0.0,1.65,t)-smoothstep(2.05,3.7,t)
	var path: Vector2 = state.destination-b.global_position
	position = path*progress
	altitude = lerpf(66,18,progress)+22*sin(progress*PI)
	model.rotation.y = -path.angle()-PI*0.5+PI*smoothstep(1.75,2.1,t)+PI*smoothstep(3.7,4.0,t)
	cargo.visible = state.cargo>0
	cargo.material_override.albedo_color = Color.MAGENTA if state.kind=="gems" else Color.GOLD

func _draw() -> void:
	if viewport==null or not is_instance_valid(model) or not model.visible: return
	Iso.begin(self)
	draw_circle(Vector2.ZERO,9,Color(0,0,0,0.28))
	draw_texture_rect(viewport.get_texture(),Rect2(-32,-altitude-32,64,64),false)

func _exit_tree() -> void:
	if is_instance_valid(stage) and is_instance_valid(model): model.queue_free()
