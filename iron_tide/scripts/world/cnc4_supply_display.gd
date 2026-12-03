extends Node2D
## One shared offscreen model per type. Draws all ground and carried supplies in map space.
var views := {}
var items: Array = []
var homes := {}
var models: Array[Node3D] = []
const ROOT := Cnc4Projectile3D.ROOT

func texture_for(kind: String) -> Texture2D:
	if views.has(kind): return views[kind].get_texture()
	var key: String = {"green":"crystal_green","blue":"crystal_blue","equipment":"equipment_crate","veterancy":"veterancy_crate"}[kind]
	var pack := Cnc4Projectile3D._load_model(key)
	if pack.is_empty(): return null
	var vp := SubViewport.new()
	vp.size = Vector2i(104,104)
	vp.transparent_bg = true
	vp.own_world_3d = true
	vp.msaa_3d = Viewport.MSAA_4X
	add_child(vp)
	var bounds := AABB()
	for i in pack.meshes.size():
		var part: Dictionary = pack.doc.pieces[i]
		var mesh := MeshInstance3D.new()
		mesh.mesh = pack.meshes[i]
		bounds = mesh.get_aabb() if i == 0 else bounds.merge(mesh.get_aabb())
		var mat := ShaderMaterial.new()
		mat.shader = preload("res://shaders/cnc4_supply.gdshader")
		for pair in [["DiffuseTexture","paint"],["NormalMap","normal_tex"],["SpecMap","surface_tex"],["CrateTiberiumA","fill_a"],["CrateTiberiumB","fill_b"]]:
			if part.material.has(pair[0]):
				mat.set_shader_parameter(pair[1],Cnc4BuildingModel.load_mip_texture(ROOT+str(part.material[pair[0]])))
		var glow: Array = part.constants.get("CrateEmissiveColor",[0,0,0])
		mat.set_shader_parameter("emission_tint",Vector3(glow[0],glow[1],glow[2]))
		mesh.material_override = mat
		vp.add_child(mesh)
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
	var show_equipment: bool = world.roster_faction("ally") == "gdi" and Cnc4Progression.Commander.class_key(world, "ally") == "HEAVY"
	items = []
	for drop in ground.drops:
		if drop.kind == "equipment" and not show_equipment: continue
		items.append(drop)
	homes = ground.homes
	for u in world.units:
		if AlliedAbilities.alive(u) and u.special.has("cnc4_crystal"):
			items.append({"kind":u.special.cnc4_crystal,"carrier":u})
	var used := {}
	for item in items:
		texture_for(item.kind)
		used[item.kind] = true
	for kind in views:
		if kind in ["equipment","veterancy"]:
			views[kind].render_target_update_mode = SubViewport.UPDATE_WHEN_VISIBLE if used.has(kind) else SubViewport.UPDATE_DISABLED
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
			if not views.has(item.kind): continue
			model = Node3D.new()
			model.set_meta("kind",item.kind)
			stage._root_3d.add_child(model)
			models[i] = model
			model.scale = Vector3.ONE * (1.5/stage.world_px_per_3d)
			for part in views[item.kind].get_children():
				if part is MeshInstance3D:
					var instance := MeshInstance3D.new()
					instance.mesh = part.mesh
					instance.material_override = part.material_override
					model.add_child(instance)
		if item.has("carrier"):
			model.visible = is_instance_valid(item.carrier)
			if model.visible: model.position = stage.world_2d_to_3d(item.carrier.global_position, true, 50.0 / stage.world_px_per_3d)
		else:
			model.visible = true
			model.position = stage.world_2d_to_3d(item.pos, true)

func _exit_tree() -> void:
	for model in models:
		if is_instance_valid(model): model.queue_free()
	models.clear()

func _draw() -> void:
	for side in homes:
		draw_arc(homes[side],125,0,TAU,64,Color(0.35,0.95,0.79,0.55),2.0,true)
	Iso.begin(self)
	for item in items:
		if not views.has(item.kind): continue
		var p: Vector2
		if item.has("carrier"):
			if not is_instance_valid(item.carrier): continue
			p = Iso.dir(item.carrier.global_position) - Vector2(0,50)
		else: p = Iso.dir(item.pos)
		draw_texture_rect(views[item.kind].get_texture(),Rect2(p-Vector2(27,39),Vector2(54,54)),false)

