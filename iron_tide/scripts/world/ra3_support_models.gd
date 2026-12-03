extends RefCounted

const BASE := "res://assets/ra3/t1_soviet/support/"
const IDS := ["SUSUPPORTBOMBER", "SUSUPPORTBOMBERBOMB", "SUMIRVROCKET_MISSLE", "mini", "SUREPAIRDRONE"]
static var packs := {}

static func mount(root: Node3D, id: String, scale_factor: float, stage, tint: Color) -> void:
	if id not in IDS: return
	var folder := BASE + (IDS[2] if id == "mini" else id) + "/"
	if not packs.has(id):
		var skin: Dictionary = AssetIO.load_json(folder + ("mini.json" if id == "mini" else "skin.json"), {})
		var pack := []
		for part in skin.get("meshes", []):
			var st := SurfaceTool.new()
			if id==IDS[4]:
				st.set_skin_weight_count(SurfaceTool.SKIN_4_WEIGHTS)
			st.begin(Mesh.PRIMITIVE_TRIANGLES)
			for i in range(0, part.vertices.size(), 3):
				var j := i / 3 * 2
				if id==IDS[4]:
					var k:=i/3*4
					st.set_bones(PackedInt32Array(part.bones.slice(k,k+4)))
					st.set_weights(PackedFloat32Array(part.weights.slice(k,k+4)))
				st.set_uv(Vector2(part.uv[j], part.uv[j+1]))
				st.set_normal(Vector3(part.normals[i], part.normals[i+1], part.normals[i+2]).normalized())
				st.add_vertex(Vector3(part.vertices[i], part.vertices[i+1], part.vertices[i+2]))
			for i in range(0, part.indices.size(), 3):
				st.add_index(part.indices[i])
				st.add_index(part.indices[i+2])
				st.add_index(part.indices[i+1])
			st.generate_tangents()
			pack.append([st.commit(), part])
		packs[id] = pack
	var rig:Ra3BoneAnimation
	if id==IDS[4]:
		rig=Ra3BoneAnimation.new()
		rig.build(root,AssetIO.load_json(folder+"skin.json",{}))
		root.set_meta("drone_rig",rig)
		root.set_meta("drone_clip",AssetIO.load_json(folder+"animations.json",{}).IDLA)
		rig.skeleton.scale=Vector3.ONE*scale_factor
	for entry in packs[id]:
		var part: Dictionary = entry[1]
		var mesh := MeshInstance3D.new()
		mesh.mesh = entry[0]
		mesh.scale = Vector3.ONE * scale_factor
		if part.material.has("DiffuseTexture"):
			var mat := ShaderMaterial.new()
			preload("res://scripts/render/ra3_surface.gd").setup_ra3_surface(mat, part, folder, tint)
			if stage != null:
				stage._bind_object_lighting(mat, scale_factor)
			mesh.material_override = mat
		else:
			var blades := StandardMaterial3D.new()
			blades.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			blades.cull_mode = BaseMaterial3D.CULL_DISABLED
			blades.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			blades.albedo_texture = load(folder + part.material.Texture_0)
			mesh.material_override = blades
		if rig!=null:
			mesh.scale=Vector3.ONE
			rig.skeleton.add_child(mesh)
			mesh.skeleton=NodePath("..")
			mesh.skin=rig.skin
		else:
			root.add_child(mesh)

# OCL_SovietBombingRun distances and heights are SAGE units (1.5 map pixels).
static func pose(run: Dictionary, bomb: bool) -> Dictionary:
	var t: float = run.time
	var ratio := t / (1.5 if t < 0.0 else 2.25)
	var height := 150.0 + 350.0 * ratio * ratio
	var slope := 700.0 * ratio / (500.0 if t < 0.0 else 750.0)
	if bomb:
		var drop := clampf(1.0 + t / 0.3, 0.0, 1.0)
		height = 164.0 * (1.0 - drop * drop)
		slope = -3.28 * drop
	return {"pos": run.pos + run.dir * t * 500.0, "height":height, "pitch":atan(slope)}

# All animated vertices descend from pivot 1. Mesh coordinates already include bind pose.
static var clip: Dictionary = {}
static var rest := Transform3D.IDENTITY
static func animate(body: Node3D, seconds: float, sc: float) -> void:
	if clip.is_empty():
		var folder: String = BASE + IDS[0] + "/"
		clip = AssetIO.load_json(folder+"animations.json",{}).get(IDS[0],{})
		if clip.is_empty(): return
		var bone: Dictionary = AssetIO.load_json(folder+"skin.json",{}).bones[1]
		rest = Transform3D(Basis(Ra3BoneAnimation.quaternion(bone.rotation)),Ra3BoneAnimation.vector(bone.position))
	var f := clampf(seconds * float(clip.fps),0.0,float(clip.frames)-1.0)
	var a := int(f)
	var b := mini(a+1,int(clip.frames)-1)
	var current := rest
	for ch in clip.channels:
		var v: Array = ch.frames
		match ch.type:
			"YTranslation": current.origin.z -= lerpf(v[a],v[b],f-a)
			"ZTranslation": current.origin.y += lerpf(v[a],v[b],f-a)
			"Orientation":
				var q := Ra3BoneAnimation.quaternion(v[a]).slerp(Ra3BoneAnimation.quaternion(v[b]),f-a)
				current.basis = rest.basis * Basis(Quaternion(q.x,q.z,-q.y,q.w).normalized())
	var delta := current * rest.affine_inverse()
	delta.origin *= sc
	delta.basis = delta.basis.scaled(Vector3.ONE*sc)
	for mesh in body.get_children():
		if mesh is MeshInstance3D: mesh.transform = delta

static func sync(stage, nodes: Dictionary, alive: Dictionary) -> void:
	var world = stage.battle
	if not is_instance_valid(world) or not world.is_inside_tree(): return
	for b in world.get_tree().get_nodes_in_group("ra3_cranes"):
		if b.battle!=world or b.is_dead(): continue
		var drones:Array=b.special.get("repair_fleet",[])
		for i in drones.size():
			var d:Dictionary=drones[i]
			if d.hp<=0 or not world.position_visible_to("ally",d.pos): continue
			var key:="drone_%s_%d"%[b.get_instance_id(),i]
			alive[key]=true
			var sc:=1.5/maxf(0.01,stage.world_px_per_3d)
			if not nodes.has(key):
				var body:=Node3D.new()
				stage._root_3d.add_child(body)
				mount(body,IDS[4],sc,stage,b._col)
				nodes[key]={"root":body}
			var drone:Node3D=nodes[key].root
			drone.position=stage.world_2d_to_3d(d.pos,true,sc*(12.0 if d.delay<=0 else 26.0))
			drone.get_meta("drone_rig").sample_channels(drone.get_meta("drone_clip"),d.get("age",0.0))
			drone.rotation.y=Iso.ANGLE-d.dir.angle()
	for u in world.get_tree().get_nodes_in_group(&"ra3_support_run"):
		if u._battle_world() != world or not AlliedAbilities.alive(u) or not u.has_meta(&"ra3_flight"): continue
		var run: Dictionary = u.get_meta(&"ra3_flight")
		var time: float = run.time
		var dir: Vector2 = run.dir
		var scale_factor := 1.5 / maxf(0.01, float(stage.world_px_per_3d))
		for i in (2 if time >= -0.3 and time < 0.0 else 1):
			var sample := pose(run,i==1)
			var p: Vector2 = sample.pos
			if not world.position_visible_to("ally", p): continue
			var key := "%s_%s" % [IDS[i], u.get_instance_id()]
			alive[key] = true
			if not nodes.has(key):
				var body := Node3D.new()
				stage._root_3d.add_child(body)
				mount(body, IDS[i], scale_factor, stage, u._col)
				nodes[key] = {"root":body}
			var root: Node3D = nodes[key].root
			root.position = stage.world_2d_to_3d(p, true, sample.height * scale_factor)
			root.rotation = Vector3(0, Iso.ANGLE - dir.angle(), sample.pitch)
			if i == 0: animate(root,time+1.5,scale_factor)
