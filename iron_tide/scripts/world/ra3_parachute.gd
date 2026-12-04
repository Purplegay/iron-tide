extends RefCounted

const BASE := "res://assets/ra3/targeting/"
static var packs := {}

static func descend(u, dt: float) -> void:
	var w = u._battle_world()
	if w.paused or w.ended or w.get_tree().paused: return
	var s: Dictionary = u.special
	if s.has("t1_flight"):
		dt = preload("res://scripts/units/ra3_soviet_t1.gd").advance_flight(u,dt)
		if dt <= 0: return
	preload("res://scripts/world/ra3_chute_view.gd").ensure(u,w)
	s.para_age += dt
	s.para_height = move_toward(s.para_height,0.0,s.t1_fall_rate*dt)
	u.queue_redraw()
	if s.para_height > 0.0: return
	var site := landing(u,w)
	u.collision_layer = int(s.para_collision[0])
	u.collision_mask = int(s.para_collision[1])
	u.remove_from_group("air_units")
	u.add_to_group("ground_units")
	for key in ["para_height","para_age","para_collision","t1_fall_rate"]: s.erase(key)
	if not site.is_finite():
		u.hp = 0
		u._die()
		return
	u.position = site
	if s.has("para_order_goal"):
		var goal: Vector2 = s.para_order_goal
		s.erase("para_order_goal")
		if goal.is_finite(): u.order_move(goal,true)

static func landing(u,w) -> Vector2:
	for i in 49:
		var p: Vector2 = u.global_position + Vector2.RIGHT.rotated(i*TAU/12)*ceilf(i/12.0)*26
		if u.logistics.landing_clear(w,p,u.radius,u): return p
	return Vector2.INF

static func faction(u) -> String:
	match str(u.data.get("faction","")):
		"allied","allies","ra2_allied","ra3_allied","ra3_allies": return "ALLIED"
		"ra3_japan","ra3_empire": return "JAPAN"
	return "SOVIET"

static func mount(parent: Node3D, side: String, sc: float) -> Node3D:
	var folder := BASE+side+"/"
	if not packs.has(side):
		var skin: Dictionary = AssetIO.load_json(folder+"skin.json",{})
		var parts := []
		for part in skin.meshes:
			var arrays := []
			arrays.resize(Mesh.ARRAY_MAX)
			var vertices := PackedVector3Array()
			var normals := PackedVector3Array()
			var uv := PackedVector2Array()
			for i in range(0,part.vertices.size(),3):
				vertices.append(Vector3(part.vertices[i],part.vertices[i+1],part.vertices[i+2]))
				normals.append(Vector3(part.normals[i],part.normals[i+1],part.normals[i+2]))
			for i in range(0,part.uv.size(),2): uv.append(Vector2(part.uv[i],part.uv[i+1]))
			arrays[Mesh.ARRAY_VERTEX] = vertices
			arrays[Mesh.ARRAY_NORMAL] = normals
			arrays[Mesh.ARRAY_TEX_UV] = uv
			arrays[Mesh.ARRAY_BONES] = PackedInt32Array(part.bones)
			arrays[Mesh.ARRAY_WEIGHTS] = PackedFloat32Array(part.weights)
			arrays[Mesh.ARRAY_INDEX] = PackedInt32Array(part.indices)
			var mesh := ArrayMesh.new()
			mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
			var mat := StandardMaterial3D.new()
			mat.albedo_texture = load(folder+part.material.Texture_0)
			mat.cull_mode = BaseMaterial3D.CULL_DISABLED
			# The retail canopy and cords use opaque, double-sided fabric.
			mat.emission_enabled = true
			mat.emission = Color.WHITE
			mat.emission_texture = mat.albedo_texture
			mat.emission_energy_multiplier = 0.24
			mat.roughness = 0.88
			mesh.surface_set_material(0,mat)
			parts.append(mesh)
		packs[side] = {"skin":skin,"parts":parts,"clips":AssetIO.load_json(folder+"animations.json",{})}
	var pack: Dictionary = packs[side]
	var root := Node3D.new()
	parent.add_child(root)
	root.scale = Vector3.ONE*sc
	var rig := Ra3BoneAnimation.new()
	rig.build(root,pack.skin)
	for mesh in pack.parts:
		var part := MeshInstance3D.new()
		part.mesh = mesh
		rig.skeleton.add_child(part)
		part.skeleton = NodePath("..")
		part.skin = rig.skin
	root.set_meta("rig",rig)
	root.set_meta("clips",pack.clips)
	return root

static func pose(root: Node3D, age: float, landed: bool) -> bool:
	var clips: Dictionary = root.get_meta("clips")
	var rig: Ra3BoneAnimation = root.get_meta("rig")
	var opening := float(clips.OPEN.frames)/float(clips.OPEN.fps)
	if landed:
		rig.sample_channels(clips.LAND,age,true)
		return age >= float(clips.LAND.frames)/float(clips.LAND.fps)
	if age < opening: rig.sample_channels(clips.OPEN,age,true)
	else: rig.sample_channels(clips.FALL,age-opening)
	return false

static func sync(rec: Dictionary,u,stage,dt: float) -> void:
	var falling: bool = (u.special.has("t1_fall_rate") or u.special.has("para_height")) and not u.special.has("t1_flight")
	var node: Node3D = rec.get("chute")
	if falling:
		if not is_instance_valid(node):
			var size := 1.5 if u.special.has("t1_fall_rate") else 0.72
			node = mount(rec.root,faction(u),size/stage.world_px_per_3d)
			rec.chute = node
		node.position.y = u.radius/stage.world_px_per_3d
		rec.chute_time = 0.0
		pose(node,BattleClock.native_delta(float(u.special.get("para_age",0.0))),false)
	elif is_instance_valid(node):
		if not node.top_level:
			var landing_transform := node.global_transform
			node.top_level = true
			node.global_transform = landing_transform
			node.global_position = stage.world_2d_to_3d(u.global_position)
		rec.chute_time += BattleClock.native_delta(dt)
		if pose(node,rec.chute_time,true):
			node.queue_free()
			rec.erase("chute")
			rec.erase("chute_time")
