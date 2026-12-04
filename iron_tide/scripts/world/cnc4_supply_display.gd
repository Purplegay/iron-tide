extends Node2D
## One shared offscreen model per type. Draws all ground and carried supplies in map space.
var views := {}
var items: Array = []
var homes := {}
var models: Array[Node3D] = []
var _world = null
var _has_carriers := false
const ROOT := Cnc4Projectile3D.ROOT

func _ready() -> void:
	set_process(false)
	Events.view_changed.connect(_on_view_changed)

func _on_view_changed(_view) -> void:
	if not Ra3World3DStage.is_active_for(_world):
		queue_redraw()

func _process(_delta: float) -> void:
	if Ra3World3DStage.is_active_for(_world):
		set_process(false)
		return
	var active := false
	for item in items:
		if item.has("carrier") and _carrier_active(item.carrier):
			active = true
			break
	_has_carriers = active
	queue_redraw()
	if not active:
		set_process(false)

static func _carrier_active(carrier) -> bool:
	return AlliedAbilities.alive(carrier) and carrier.special.has("cnc4_crystal")

func _ground_lift_at(pos: Vector2) -> float:
	if is_instance_valid(_world) and _world.has_method("ground_lift_px"):
		return float(_world.ground_lift_px(pos))
	return 0.0

func _item_draw_pos_ra2(item: Dictionary) -> Vector2:
	if item.has("carrier"):
		var u = item.carrier
		var lift := _ground_lift_at(u.global_position)
		if u.has_method("_visual_lift"):
			lift += float(u._visual_lift())
		return Iso.dir(u.global_position) - Vector2(0.0, lift + 50.0)
	var pos: Vector2 = item.pos
	return Iso.dir(pos) - Vector2(0.0, _ground_lift_at(pos))

func _build_parts(kind: String, parent: Node) -> bool:
	var key: String = {"green":"crystal_green","blue":"crystal_blue","equipment":"equipment_crate","veterancy":"veterancy_crate"}[kind]
	var pack := Cnc4Projectile3D._load_model(key)
	if pack.is_empty(): return false
	for i in pack.meshes.size():
		var part: Dictionary = pack.doc.pieces[i]
		var mesh := MeshInstance3D.new()
		mesh.mesh = pack.meshes[i]
		var mat := ShaderMaterial.new()
		mat.shader = preload("res://shaders/cnc4_supply.gdshader")
		for pair in [["DiffuseTexture","paint"],["NormalMap","normal_tex"],["SpecMap","surface_tex"],["CrateTiberiumA","fill_a"],["CrateTiberiumB","fill_b"]]:
			if part.material.has(pair[0]):
				mat.set_shader_parameter(pair[1],Cnc4BuildingModel.load_mip_texture(ROOT+str(part.material[pair[0]])))
		var glow: Array = part.constants.get("CrateEmissiveColor",[0,0,0])
		mat.set_shader_parameter("emission_tint",Vector3(glow[0],glow[1],glow[2]))
		mesh.material_override = mat
		parent.add_child(mesh)
	return true

func texture_for(kind: String) -> Texture2D:
	if views.has(kind): return views[kind].get_texture()
	var vp := SubViewport.new()
	vp.size = Vector2i(104,104)
	vp.transparent_bg = true
	vp.own_world_3d = true
	vp.msaa_3d = Viewport.MSAA_4X
	add_child(vp)
	if not _build_parts(kind, vp):
		vp.queue_free()
		return null
	var bounds := AABB()
	for mesh in vp.get_children():
		bounds = mesh.get_aabb() if mesh.get_index() == 0 else bounds.merge(mesh.get_aabb())
	var light_root := Node3D.new()
	vp.add_child(light_root)
	preload("res://scripts/units/ra3_lighting.gd").install(light_root)
	var camera := Camera3D.new()
	vp.add_child(camera)
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = maxf(2.0,bounds.size.length()*1.05)
	var center := bounds.get_center()
	camera.position = center + Vector3(1.0,0.8,1.2).normalized()*maxf(120.0,camera.size*2.0)
	camera.look_at(center)
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS if kind in ["equipment","veterancy"] else SubViewport.UPDATE_ONCE
	views[kind] = vp
	return vp.get_texture()

func sync(ground: Dictionary, world) -> void:
	_world = world
	var show_equipment: bool = world.roster_faction("ally") == "gdi" and Cnc4Progression.Commander.class_key(world, "ally") == "HEAVY"
	items = []
	for drop in ground.drops:
		if drop.kind == "equipment" and not show_equipment: continue
		items.append(drop)
	homes = ground.homes
	_has_carriers = false
	for u in world.units:
		if _carrier_active(u):
			items.append({"kind":u.special.cnc4_crystal,"carrier":u})
			_has_carriers = true
	if Ra3World3DStage.is_active_for(world):
		# The stage calls sync_stage after camera and entity updates.
		set_process(false)
		for view in views.values(): view.render_target_update_mode = SubViewport.UPDATE_DISABLED
		return
	_sync_ra2_map()

func _sync_ra2_map() -> void:
	var used := {}
	for item in items:
		texture_for(item.kind)
		used[item.kind] = true
	for kind in views:
		if kind in ["equipment","veterancy"]:
			views[kind].render_target_update_mode = SubViewport.UPDATE_WHEN_VISIBLE if used.has(kind) else SubViewport.UPDATE_DISABLED
	set_process(_has_carriers)
	queue_redraw()

func sync_stage(stage) -> void:
	while models.size() > items.size():
		var old = models.pop_back()
		if is_instance_valid(old): old.queue_free()
	for i in items.size():
		var item: Dictionary = items[i]
		if i == models.size(): models.append(null)
		var model := models[i]
		if not is_instance_valid(model) or model.get_meta("kind") != item.kind or model.get_parent() != stage._root_3d:
			if is_instance_valid(model): model.queue_free()
			model = Node3D.new()
			model.set_meta("kind",item.kind)
			stage._root_3d.add_child(model)
			models[i] = model
			model.scale = Vector3.ONE * (1.5/stage.world_px_per_3d)
			if not _build_parts(item.kind, model):
				model.queue_free()
				models[i] = null
				continue
		if item.has("carrier"):
			model.visible = _carrier_active(item.carrier)
			if model.visible: model.position = stage.world_2d_to_3d(item.carrier.global_position, true, 50.0 / stage.world_px_per_3d)
		else:
			model.visible = true
			model.position = stage.world_2d_to_3d(item.pos, true)

func _exit_tree() -> void:
	if Events.view_changed.is_connected(_on_view_changed):
		Events.view_changed.disconnect(_on_view_changed)
	for model in models:
		if is_instance_valid(model): model.queue_free()
	models.clear()

func _draw() -> void:
	if Ra3World3DStage.is_active_for(_world): return
	for side in homes:
		var home_pos: Vector2 = homes[side]
		var lift := _ground_lift_at(home_pos)
		draw_arc(home_pos + Iso.lift_world_offset(lift),125,0,TAU,64,Color(0.35,0.95,0.79,0.55),2.0,true)
	Iso.begin(self)
	for item in items:
		if not views.has(item.kind): continue
		if item.has("carrier") and not _carrier_active(item.carrier): continue
		var p := _item_draw_pos_ra2(item)
		draw_texture_rect(views[item.kind].get_texture(),Rect2(p-Vector2(27,39),Vector2(54,54)),false)

