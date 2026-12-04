class_name Cnc4BuildingModel
extends Node
## Shared native building host. Keep the historical type for existing references.
## Faithful 5-layer cnc4_object_gdi.gdshader + Rest-pose additive skeletal animation
## (BLDA deploy/rise, UT1_DOPN door open, ATKA recoil, AIDA radar/idle, turret tracking, muzzle bones & flash lights).

const CNC4_SHADER = preload("res://shaders/cnc4_object_gdi.gdshader")
const CNC4_SHIELD_SHADER = preload("res://shaders/cnc4_shield_3d.gdshader")
const GDI_ENV_CUBE = preload("res://assets/cnc4/gdi/GDI_ENV_cube.dds")
const METAL_ENV_CUBE = preload("res://assets/ra3/EVDefault.dds")
const GDI_SCROLL = preload("res://assets/cnc4/gdi/GDI_Scroll.png")
const RESOLUTION := Vector2i(640, 640)
const CAM_FOCUS_Y := 24.0
const CAM_DIST := 240.0
const CAM_POSITION := Vector3(0.0, CAM_FOCUS_Y + CAM_DIST * 0.5, CAM_DIST * 0.8660254037844386)
## 4-way grid-aligned building facing (0=+X NE 4x3, 1=+Y SE 3x4 default, 2=-X SW 4x3, 3=-Y NW 3x4).
const DEFAULT_FACING := 1
const TURRET_BONE_NAMES := ["TURRET", "B_TURRET", "BONE_TURRET", "T2_TURRET", "T2_TURRET02", "T3_CANNONBULK", "TURRET01", "TURRET02", "GG_HULL"]
static var T1Layers: Script:
	get:
		if T1Layers == null: T1Layers = load("res://scripts/buildings/ra3_soviet_layers.gd")
		return T1Layers
var t1_state := -1
var t1_door := 0.0
var vac_launch := -1.0
var vac_open := 0.0
var air_doors := PackedFloat32Array([0,0,0,0,0])
var t1_return := -1.0

static func draw_rect_for(fsize: float, radius: float) -> Rect2:
	var sz := Vector2(fsize, fsize)
	var proj_zero := sz * 0.5 + Vector2(0.0, CAM_FOCUS_Y * sqrt(0.75) * 1.5)
	return Rect2((-proj_zero + Vector2(0.0, radius * 0.35)).round(), sz)

static var resources: Dictionary = {}
static var _preview_cache: Dictionary = {}
static var _shield_mesh: ArrayMesh = null

static func normalize_facing(facing: int) -> int:
	return posmod(facing, 4)

static func angle_for_facing(facing: int) -> float:
	return float(normalize_facing(facing)) * (PI * 0.5)

static func facing_from_angle(angle: float) -> int:
	return normalize_facing(int(round(angle / (PI * 0.5))))

static func world_angle_for_building(bd: Dictionary, facing: int) -> float:
	var nf := normalize_facing(facing)
	return T1Layers.angle(bd, nf) if bd.has("ra3_angle") else angle_for_facing(nf)

static func facing_for_world_dir(bd: Dictionary, dir: Vector2, fallback: int = DEFAULT_FACING) -> int:
	if dir.length_squared() < 1.0:
		return normalize_facing(fallback)
	var unit_dir := dir.normalized()
	var best_f := normalize_facing(fallback)
	var best_dot := -2.0
	for f in 4:
		var d := Vector2.from_angle(world_angle_for_building(bd, f)).dot(unit_dir)
		if d > best_dot:
			best_dot = d
			best_f = f
	return best_f

static func facing_label(facing: int) -> String:
	match normalize_facing(facing):
		0: return "东北"
		1: return "东南"
		2: return "西南"
		_: return "西北"

static func preview_texture(bd: Dictionary, host: Node, facing: int = DEFAULT_FACING, tech_tier: int = 1) -> Texture2D:
	if DisplayServer.get_name() == "headless" or not bd.has("cnc4_model") or host == null:
		return null
	var folder := str(bd.get("cnc4_model", ""))
	if folder.is_empty():
		return null
	var nf := normalize_facing(facing)
	var tier := clampi(tech_tier, 1, 3)
	var cache_key := "%s:%d:t%d" % [folder, nf, tier]
	var wet:bool=bd.has("ra3_angle") and bd.get("water_bound",false)
	if wet: cache_key+=":water"
	if _preview_cache.has(cache_key):
		var cached = _preview_cache[cache_key]
		if cached is SubViewport and is_instance_valid(cached):
			return (cached as SubViewport).get_texture()
		_preview_cache.erase(cache_key)
	if not resources.has(folder):
		var skin_path := folder + "skin.json"
		if not AssetIO.has_json(skin_path):
			return null
		var anim_path := folder + "animations.json"
		var skin_doc: Dictionary = AssetIO.load_json(skin_path, {})
		var anim_doc: Dictionary = AssetIO.load_json(anim_path, {}) if AssetIO.has_json(anim_path) else {}
		preload("res://scripts/units/cnc4_visual_layers.gd").construction(folder, skin_doc, anim_doc)
		resources[folder] = {"skin": skin_doc, "clips": anim_doc, "meshes": []}
	var src: Dictionary = resources[folder].skin
	var clip_map: Dictionary = resources[folder].clips
	var cache: Array = resources[folder].meshes
	var vp := SubViewport.new()
	vp.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	vp.size = Vector2i(384, 384)
	vp.transparent_bg = true
	vp.own_world_3d = true
	vp.msaa_3d = Viewport.MSAA_4X
	vp.render_target_update_mode = SubViewport.UPDATE_ONCE
	host.add_child(vp)
	var world := Node3D.new()
	world.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	vp.add_child(world)
	var sc := float(bd.get("cnc4_scale", 1.05))
	var h := Node3D.new()
	h.scale = Vector3.ONE * sc
	h.rotation.y = Iso.eff_angle() - (T1Layers.angle(bd,nf) if bd.has("ra3_angle") else angle_for_facing(nf))
	world.add_child(h)
	var sk := Skeleton3D.new()
	h.add_child(sk)
	var nskin := Skin.new()
	var globals: Array[Transform3D] = []
	var bone_rests: Array[Transform3D] = []
	for i in src.bones.size():
		var b: Dictionary = src.bones[i]
		var rest := Transform3D(Basis(Ra3BoneAnimation.quaternion(b.rotation)), Ra3BoneAnimation.vector(b.position))
		bone_rests.append(rest)
		sk.add_bone(str(b.name))
		sk.set_bone_parent(i, int(b.parent))
		sk.set_bone_rest(i, rest)
		var g := globals[int(b.parent)] * rest if int(b.parent) >= 0 else rest
		globals.append(g)
		nskin.add_bind(i, g.affine_inverse())
	sk.reset_bone_poses()
	var preview_clip := ""
	if tier >= 3 and clip_map.has("UT3_IDLA"): preview_clip = "UT3_IDLA"
	elif tier >= 2 and clip_map.has("UT2_IDLA"): preview_clip = "UT2_IDLA"
	else:
		for k in ["IDLA", "AIDA", "BIDA"]:
			if clip_map.has(k):
				preview_clip = k
				break
	if not preview_clip.is_empty():
		_sample_channels_into(sk, bone_rests, clip_map[preview_clip], 0.0)
	sk.force_update_all_bone_transforms()
	var house_col := HouseColor.player_building_preview_color(str(bd.get("faction", "gdi")))
	for i in src.meshes.size():
		var part: Dictionary = src.meshes[i]
		if cache.size() <= i:
			var arrays := []
			arrays.resize(Mesh.ARRAY_MAX)
			var vertices := PackedVector3Array()
			var normals := PackedVector3Array()
			var uv := PackedVector2Array()
			for j in range(0, part.vertices.size(), 3):
				vertices.append(Vector3(part.vertices[j], part.vertices[j + 1], part.vertices[j + 2]))
				normals.append(Vector3(part.normals[j], part.normals[j + 1], part.normals[j + 2]).normalized())
			for j in range(0, part.uv.size(), 2):
				uv.append(Vector2(part.uv[j], part.uv[j + 1]))
			var indices := PackedInt32Array()
			for j in range(0, part.indices.size(), 3):
				indices.append_array([int(part.indices[j]), int(part.indices[j + 2]), int(part.indices[j + 1])])
			arrays[Mesh.ARRAY_VERTEX] = vertices
			arrays[Mesh.ARRAY_NORMAL] = normals
			arrays[Mesh.ARRAY_TEX_UV] = uv
			var uv2 := PackedVector2Array()
			uv2.resize(vertices.size())
			if part.get("uv2",[]).size()==2*vertices.size():
				for j in vertices.size():uv2[j]=Vector2(part.uv2[j*2],part.uv2[j*2+1])
			else:uv2.fill(Vector2.ZERO)
			arrays[Mesh.ARRAY_TEX_UV2] = uv2
			arrays[Mesh.ARRAY_INDEX] = indices
			arrays[Mesh.ARRAY_BONES] = PackedInt32Array(part.bones)
			arrays[Mesh.ARRAY_WEIGHTS] = PackedFloat32Array(part.weights)
			var mesh := ArrayMesh.new()
			mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
			var surface := SurfaceTool.new()
			surface.create_from(mesh, 0)
			surface.generate_tangents()
			cache.append(surface.commit())
		var mat := ShaderMaterial.new()
		setup_cnc4_surface(mat, part, folder, house_col, false)
		var mi := MeshInstance3D.new()
		mi.mesh = cache[i]
		mi.material_override = mat
		var p_tier := int(part.get("tech_tier", 1))
		var p_name := str(part.get("name", "")).to_upper()
		mi.visible = (tier < 2) if ("BEFOREUPGRADE" in p_name) else (p_tier <= tier)
		if part.get("construction", false): mi.visible = false
		if bd.has("ra3_angle"):
			mi.visible = T1Layers.visible_part(p_name,part.get("layer",""),false,wet,false)
			if wet and not p_name.ends_with(".TABLE_WATER"): mat.set_shader_parameter("ground_clip_y",-1.0)
		h.add_child(mi)
		mi.skin = nskin
		mi.skeleton = mi.get_path_to(sk)
	var cam := Camera3D.new()
	cam.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	world.add_child(cam)
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	var fsize := float(bd.get("cnc4_frame_size", 164.0))
	cam.size = fsize / 1.5
	cam.near = 20.0
	cam.far = 650.0
	cam.position = CAM_POSITION
	cam.rotation_degrees.x = -30
	preload("res://scripts/units/ra3_lighting.gd").install(world)
	_preview_cache[cache_key] = vp
	return vp.get_texture()

static func build_fog_snapshot(parent: Node, spec: Dictionary, house_col: Color, radius: float) -> Dictionary:
	if DisplayServer.get_name() == "headless" or parent == null or spec.is_empty():
		return {}
	var folder := str(spec.get("folder", ""))
	if folder.is_empty():
		return {}
	if not resources.has(folder):
		var skin_path := folder + "skin.json"
		if not AssetIO.has_json(skin_path):
			return {}
		var anim_path := folder + "animations.json"
		var skin_doc = AssetIO.load_json(skin_path, null)
		if not (skin_doc is Dictionary):
			return {}
		var anim_doc = AssetIO.load_json(anim_path, {}) if AssetIO.has_json(anim_path) else {}
		preload("res://scripts/units/cnc4_visual_layers.gd").construction(folder, skin_doc, anim_doc)
		resources[folder] = {"skin": skin_doc, "clips": anim_doc if anim_doc is Dictionary else {}, "meshes": []}
	var src: Dictionary = resources[folder].skin
	var clip_map: Dictionary = resources[folder].clips
	var cache: Array = resources[folder].meshes
	var bid := str(spec.get("building_id", ""))
	var is_crawler := bool(load("res://scripts/render/cnc4_building_rules.gd").crawler(bid)) if bid.begins_with("C4") else false
	var tier := clampi(int(spec.get("tech_tier", 1)), 1, 3)
	var world_angle := float(spec.get("world_angle", angle_for_facing(DEFAULT_FACING)))
	var turret_angle := float(spec.get("turret_angle", world_angle))
	var has_aimed := bool(spec.get("has_aimed", false))
	var damaged := bool(spec.get("damaged", false))
	var under_con := bool(spec.get("under_construction", false))
	var bprog := clampf(float(spec.get("build_progress", 1.0)), 0.0, 1.0)
	var dropping := bool(spec.get("dropping", false))
	var fsize := clampf(float(spec.get("frame_size", 164.0)), 32.0, 1024.0)
	var sc := clampf(float(spec.get("scale", 1.05)), 0.1, 8.0)

	var vp := SubViewport.new()
	vp.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	vp.size = Vector2i(384, 384)
	vp.transparent_bg = true
	vp.own_world_3d = true
	vp.msaa_3d = Viewport.MSAA_4X
	vp.render_target_update_mode = SubViewport.UPDATE_ONCE
	parent.add_child(vp)

	var world := Node3D.new()
	world.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	vp.add_child(world)
	var h := Node3D.new()
	h.scale = Vector3.ONE * sc
	h.rotation.y = Iso.eff_angle() - world_angle
	world.add_child(h)
	var sk := Skeleton3D.new()
	h.add_child(sk)
	var nskin := Skin.new()
	var bone_rests: Array[Transform3D] = []
	var globals: Array[Transform3D] = []
	var t_bones: Array[int] = []
	for i in src.bones.size():
		var b: Dictionary = src.bones[i]
		var bname := str(b.name).to_upper()
		var rest := Transform3D(Basis(Ra3BoneAnimation.quaternion(b.rotation)), Ra3BoneAnimation.vector(b.position))
		bone_rests.append(rest)
		sk.add_bone(str(b.name))
		sk.set_bone_parent(i, int(b.parent))
		sk.set_bone_rest(i, rest)
		var g := globals[int(b.parent)] * rest if int(b.parent) >= 0 else rest
		globals.append(g)
		nskin.add_bind(i, g.affine_inverse())
		if bname in TURRET_BONE_NAMES:
			t_bones.append(i)
	if t_bones.size() > 1:
		var has_cannon_bulk := false
		for tb in t_bones:
			if str(src.bones[tb].name).to_upper() == "T3_CANNONBULK":
				has_cannon_bulk = true
				break
		var filtered: Array[int] = []
		for tb in t_bones:
			if has_cannon_bulk and str(src.bones[tb].name).to_upper() == "T2_TURRET":
				continue # GDICrawlerB: T2_Turret is the stationary riser ring; T3_CANNONBULK is TurretID=1
			var p := sk.get_bone_parent(tb)
			var nested := false
			while p >= 0:
				if p in t_bones:
					nested = true
					break
				p = sk.get_bone_parent(p)
			if not nested:
				filtered.append(tb)
		t_bones = filtered
	sk.reset_bone_poses()

	var dmg_tex: Texture2D = null
	if damaged:
		var dmg_name := str(src.get("damage_texture", ""))
		if not dmg_name.is_empty():
			dmg_tex = load_mip_texture(folder + dmg_name)
	var clip_y := -0.5 if under_con or spec.get("t1_water",false) else (-13.0 if is_crawler else -9999.0)
	var mats: Array[ShaderMaterial] = []
	for i in src.meshes.size():
		var part: Dictionary = src.meshes[i]
		if cache.size() <= i:
			var arrays := []
			arrays.resize(Mesh.ARRAY_MAX)
			var vertices := PackedVector3Array()
			var normals := PackedVector3Array()
			var uv := PackedVector2Array()
			for j in range(0, part.vertices.size(), 3):
				vertices.append(Vector3(part.vertices[j], part.vertices[j + 1], part.vertices[j + 2]))
				normals.append(Vector3(part.normals[j], part.normals[j + 1], part.normals[j + 2]).normalized())
			for j in range(0, part.uv.size(), 2):
				uv.append(Vector2(part.uv[j], part.uv[j + 1]))
			var indices := PackedInt32Array()
			for j in range(0, part.indices.size(), 3):
				indices.append_array([int(part.indices[j]), int(part.indices[j + 2]), int(part.indices[j + 1])])
			arrays[Mesh.ARRAY_VERTEX] = vertices
			arrays[Mesh.ARRAY_NORMAL] = normals
			arrays[Mesh.ARRAY_TEX_UV] = uv
			var uv2 := PackedVector2Array()
			uv2.resize(vertices.size())
			if part.get("uv2",[]).size()==2*vertices.size():
				for j in vertices.size():uv2[j]=Vector2(part.uv2[j*2],part.uv2[j*2+1])
			else:uv2.fill(Vector2.ZERO)
			arrays[Mesh.ARRAY_TEX_UV2] = uv2
			arrays[Mesh.ARRAY_INDEX] = indices
			arrays[Mesh.ARRAY_BONES] = PackedInt32Array(part.bones)
			arrays[Mesh.ARRAY_WEIGHTS] = PackedFloat32Array(part.weights)
			var mesh := ArrayMesh.new()
			mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
			var surface := SurfaceTool.new()
			surface.create_from(mesh, 0)
			surface.generate_tangents()
			cache.append(surface.commit())
		var mat := ShaderMaterial.new()
		setup_cnc4_surface(mat, part, folder, house_col, false)
		if damaged and mat.shader == CNC4_SHADER:
			mat.set_shader_parameter("damage_amount", 1.0)
		if dmg_tex != null and mat.shader != preload("res://shaders/cnc4_mesh_fx.gdshader"):
			mat.set_shader_parameter("diffuse_map", dmg_tex)
		mat.set_shader_parameter("ground_clip_y", -9999.0 if str(part.get("name","")).ends_with(".TABLE_WATER") else clip_y)
		mats.append(mat)
		var mi := MeshInstance3D.new()
		mi.mesh = cache[i]
		mi.material_override = mat
		var m_tier := int(part.get("tech_tier", 1))
		var m_name := str(part.get("name", "")).to_upper()
		mi.visible = (tier < 2) if ("BEFOREUPGRADE" in m_name) else (m_tier <= tier)
		if src.get("has_build_layer", false): mi.visible = mi.visible and bool(part.get("construction", false)) == under_con
		if part.has("layer") or m_name.ends_with(".FX_LIGHTNINGCHARGE"): mi.visible = T1Layers.visible_part(m_name,part.get("layer",""),false,bool(spec.get("t1_water",false)),false)
		h.add_child(mi)
		mi.skin = nskin
		mi.skeleton = mi.get_path_to(sk)

	var clip_name := ""
	var sample_frame := 0.0
	if under_con:
		if is_crawler:
			if tier >= 3 and clip_map.has("UT3"): clip_name = "UT3"
			elif tier >= 2 and clip_map.has("UT2"): clip_name = "UT2"
			elif clip_map.has("UT1"): clip_name = "UT1"
		if clip_name.is_empty() and clip_map.has("BLDA"):
			clip_name = "BLDA"
		if not clip_name.is_empty():
			var cd: Dictionary = clip_map[clip_name]
			sample_frame = maxf(0.0, float(cd.get("frames", 1)) - 1.0) * bprog
	else:
		if is_crawler:
			if tier >= 3 and clip_map.has("UT3_IDLA"): clip_name = "UT3_IDLA"
			elif tier >= 2 and clip_map.has("UT2_IDLA"): clip_name = "UT2_IDLA"
		if clip_name.is_empty():
			for k in ["IDLA", "AIDA", "BIDA", "UT1"]:
				if clip_map.has(k):
					clip_name = k
					break
		if clip_name == "UT1" and clip_map.has("UT1"):
			var ucd: Dictionary = clip_map["UT1"]
			sample_frame = maxf(0.0, float(ucd.get("frames", 1)) - 1.0)
	if not clip_name.is_empty() and clip_map.has(clip_name):
		_sample_channels_into(sk, bone_rests, clip_map[clip_name], sample_frame)
	if not under_con and (has_aimed or not is_crawler) and not t_bones.is_empty():
		sk.force_update_all_bone_transforms()
		var yaw := world_angle - turret_angle
		for tb in t_bones:
			var p_idx := sk.get_bone_parent(tb)
			var p_rot := sk.get_bone_global_pose(p_idx).basis.get_rotation_quaternion() if p_idx >= 0 else Quaternion.IDENTITY
			var local_up := (p_rot.inverse() * Vector3.UP).normalized()
			sk.set_bone_pose_rotation(tb, (Quaternion(local_up, yaw) * sk.get_bone_pose_rotation(tb)).normalized())
	sk.force_update_all_bone_transforms()

	var lighting = preload("res://scripts/units/ra3_lighting.gd").install(world)
	if lighting != null and not lighting.lights.is_empty():
		var sun: DirectionalLight3D = lighting.lights[0]
		sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
		sun.directional_shadow_max_distance = 420.0
		sun.shadow_bias = 0.012
		sun.shadow_normal_bias = 1.15
		sun.shadow_blur = 0.65
		sun.shadow_enabled = true

	var cam := Camera3D.new()
	cam.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	world.add_child(cam)
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.size = fsize / 1.5
	cam.near = 20.0
	cam.far = 650.0
	cam.position = CAM_POSITION
	cam.rotation_degrees.x = -30

	return {
		"kind": "cnc4",
		"viewport": vp,
		"hull": h,
		"materials": mats,
		"draw_rect": draw_rect_for(fsize, radius),
		"world_angle": world_angle,
		"under_construction": under_con,
		"dropping": dropping,
	}

static func sync_fog_snapshot_view(snap: Dictionary) -> void:
	var vp: SubViewport = snap.get("viewport")
	var h: Node3D = snap.get("hull")
	if vp == null or not is_instance_valid(vp) or h == null or not is_instance_valid(h):
		return
	var eff := Iso.eff_angle()
	var mats: Array = snap.get("materials", [])
	for mat: ShaderMaterial in mats:
		mat.set_shader_parameter("world_to_map", Basis(Vector3.UP, -eff))
	h.rotation.y = eff - float(snap.get("world_angle", 0.0))
	vp.render_target_update_mode = SubViewport.UPDATE_ONCE

static func load_mip_texture(path: String) -> Texture2D:
	return preload("res://scripts/render/native_assets.gd").load_mip_texture(path)

static func setup_ra3_surface(mat:ShaderMaterial,part:Dictionary,folder:String,house_col:Color) -> void:
	preload("res://scripts/render/ra3_surface.gd").setup_ra3_surface(mat,part,folder,house_col)

static func setup_mesh_fx(mat: ShaderMaterial, part: Dictionary, folder: String) -> void:
	preload("res://scripts/render/cnc4_surface.gd").setup_mesh_fx(mat,part,folder)

static func setup_cnc4_surface(mat: ShaderMaterial, part: Dictionary, folder: String, house_col: Color, is_small := false) -> void:
	if folder.begins_with("res://assets/ra3/") and part.get("material",{}).has("DiffuseTexture"):
		setup_ra3_surface(mat,part,folder,house_col)
		return
	preload("res://scripts/render/cnc4_surface.gd").setup_cnc4_surface(mat,part,folder,house_col,is_small)

var actor: Building
var viewport: SubViewport
var camera: Camera3D
var hull: Node3D
var rig: Skeleton3D
var native_skin: Skin
var rests: Array[Transform3D] = []
var materials: Array[ShaderMaterial] = []
var source: Dictionary = {}
var clips: Dictionary = {}
var turret_bones: Array[int] = []
var muzzle_bones: Array[int] = []
var aa_muzzle_bones: Array[int] = []
var exhaust_bones: Array[int] = []
var bone_indices: Dictionary = {}
var fire_light: OmniLight3D
var dmg_light: OmniLight3D
var build_light: OmniLight3D
var shield_mesh_node: MeshInstance3D
var shield_mat: ShaderMaterial
var surface_lighting: Node3D
var frame_size := Vector2(164, 164)
var model_scale := 1.15
var draw_rect := Rect2()
var _body_box := AABB()
var _anim_accum := 0.0
var _clip_time := 0.0
var _flow_time := 0.0
var _clip_name := ""
var _turret_angle := PI * 0.5
var _has_aimed := false
var _last_color := Color.TRANSPARENT
var _material_map_angle := INF
var _world_angle := PI * 0.5
var _drop_duration := 0.55
var _drop_left := 0.0
var _drop_class := "offense"
var _buildup_duration := 1.0
var _buildup_left := 0.0
var _repack_left := 0.0
var _repack_duration := 1.33
var _attack_left := 0.0
var _attack_duration := 0.55
var _door_left := 0.0
var _door_stage := 0
var _door_speed := 1.0
var _ground_clip_val := -9999.0
var _muzzle_cursor := 0
var _last_muzzle_bone := -1
var _anim_pos: Array[Vector3] = []
var _anim_rot: Array[Quaternion] = []
var _blend_pos: Dictionary = {}
var _blend_rot: Dictionary = {}
var _blend_t := 0.0
var _blend_dur := 0.0
var _pose_valid := false
var _dmg_tex: Texture2D = null
var _orig_diffuse: Array[Texture2D] = []
var _dmg_active := false
var _detached := false
var _mesh_entries: Array[Dictionary] = []
var _tech_tier := 1
var _tech_up_left := 0.0
var _tech_up_duration := 1.8
var _tech_up_clip := ""

static func new_for_data(data: Dictionary) -> Cnc4BuildingModel:
	if data.has("ra3_angle"):
		return load("res://scripts/buildings/ra3_building_renderer.gd").new()
	return load("res://scripts/buildings/cnc4_building_renderer.gd").new()

static func attach(building: Building, play_deploy := false) -> Cnc4BuildingModel:
	if DisplayServer.get_name() == "headless" or not building.data.has("cnc4_model"):
		return null
	var model := new_for_data(building.data)
	model.actor = building
	building.add_child(model)
	model._build(play_deploy)
	return model

func _build(play_deploy := false) -> void:
	var folder := str(actor.data.get("cnc4_model", ""))
	if folder.is_empty():
		return
	var fsize := float(actor.data.get("cnc4_frame_size", 164.0))
	frame_size = Vector2(fsize, fsize)
	model_scale = float(actor.data.get("cnc4_scale", 1.05))

	if not resources.has(folder):
		var skin_path := folder + "skin.json"
		var anim_path := folder + "animations.json"
		var skin_doc: Dictionary = AssetIO.load_json(skin_path, {})
		var anim_doc: Dictionary = AssetIO.load_json(anim_path, {}) if AssetIO.has_json(anim_path) else {}
		preload("res://scripts/units/cnc4_visual_layers.gd").construction(folder, skin_doc, anim_doc)
		resources[folder] = {"skin": skin_doc, "clips": anim_doc, "meshes": []}
	source = resources[folder].skin
	clips = resources[folder].clips

	viewport = SubViewport.new()
	viewport.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	viewport.size = RESOLUTION
	viewport.transparent_bg = true
	viewport.own_world_3d = true
	viewport.msaa_3d = Viewport.MSAA_4X
	Ra3World3DStage.request_actor_capture(actor, viewport)
	add_child(viewport)

	var world := Node3D.new()
	world.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	viewport.add_child(world)
	hull = Node3D.new()
	hull.scale = Vector3.ONE * model_scale
	world.add_child(hull)
	rig = Skeleton3D.new()
	hull.add_child(rig)
	native_skin = Skin.new()

	var globals: Array[Transform3D] = []
	for i in source.bones.size():
		var b: Dictionary = source.bones[i]
		var bname := str(b.name).to_upper()
		if not bone_indices.has(bname):
			bone_indices[bname] = i
		var rest := Transform3D(Basis(Ra3BoneAnimation.quaternion(b.rotation)), Ra3BoneAnimation.vector(b.position))
		rests.append(rest)
		rig.add_bone(str(b.name))
		rig.set_bone_parent(i, int(b.parent))
		rig.set_bone_rest(i, rest)
		var global_rest := globals[int(b.parent)] * rest if int(b.parent) >= 0 else rest
		globals.append(global_rest)
		native_skin.add_bind(i, global_rest.affine_inverse())
		if bname in TURRET_BONE_NAMES:
			turret_bones.append(i)
		if _extra_muzzle(bname):
			muzzle_bones.append(i)
		elif bname.begins_with("FX_WEAPON") or bname.begins_with("FXWEAPON") or bname.begins_with("T3_CANNON0") or bname.begins_with("FXCANNON") or bname.begins_with("FXTURRETTOP"):
			muzzle_bones.append(i)
		elif bname.begins_with("FXAA"):
			aa_muzzle_bones.append(i)
		elif bname.begins_with("FX_MUZZLE"):
			exhaust_bones.append(i)
	if muzzle_bones.is_empty():
		for i in source.bones.size():
			if str(source.bones[i].name).to_upper().begins_with("FXMG"):
				muzzle_bones.append(i)
	if muzzle_bones.size() > 1:
		muzzle_bones.sort_custom(func(a: int, b: int) -> bool: return str(source.bones[a].name).to_upper() < str(source.bones[b].name).to_upper())
	if aa_muzzle_bones.size() > 1:
		aa_muzzle_bones.sort_custom(func(a: int, b: int) -> bool: return str(source.bones[a].name).to_upper() < str(source.bones[b].name).to_upper())
	if exhaust_bones.size() > 1:
		exhaust_bones.sort_custom(func(a: int, b: int) -> bool: return str(source.bones[a].name).to_upper() < str(source.bones[b].name).to_upper())
	if turret_bones.size() > 1:
		var has_cannon_bulk_b := bone_indices.has("T3_CANNONBULK")
		var filtered_turrets: Array[int] = []
		for tb in turret_bones:
			if has_cannon_bulk_b and str(source.bones[tb].name).to_upper() == "T2_TURRET":
				continue # EA GDICrawlerBStructure.xml: T3_CANNONBULK is TurretID=1; T2_Turret is stationary collar
			var p := rig.get_bone_parent(tb)
			var nested := false
			while p >= 0:
				if p in turret_bones:
					nested = true
					break
				p = rig.get_bone_parent(p)
			if not nested or (rig.get_bone_name(tb).to_upper() == "TURRET02" and actor.data.has("cnc4_machine_gun")):
				filtered_turrets.append(tb)
		turret_bones = filtered_turrets
	rig.reset_bone_poses()

	var cache: Array = resources[folder].meshes
	for i in source.meshes.size():
		var part: Dictionary = source.meshes[i]
		if cache.size() <= i:
			var arrays := []
			arrays.resize(Mesh.ARRAY_MAX)
			var vertices := PackedVector3Array()
			var normals := PackedVector3Array()
			var uv := PackedVector2Array()
			for j in range(0, part.vertices.size(), 3):
				vertices.append(Vector3(part.vertices[j], part.vertices[j + 1], part.vertices[j + 2]))
				normals.append(Vector3(part.normals[j], part.normals[j + 1], part.normals[j + 2]).normalized())
			for j in range(0, part.uv.size(), 2):
				uv.append(Vector2(part.uv[j], part.uv[j + 1]))
			var indices := PackedInt32Array()
			for j in range(0, part.indices.size(), 3):
				indices.append_array([int(part.indices[j]), int(part.indices[j + 2]), int(part.indices[j + 1])])
			arrays[Mesh.ARRAY_VERTEX] = vertices
			arrays[Mesh.ARRAY_NORMAL] = normals
			arrays[Mesh.ARRAY_TEX_UV] = uv
			var uv2 := PackedVector2Array()
			uv2.resize(vertices.size())
			if part.get("uv2",[]).size()==2*vertices.size():
				for j in vertices.size():uv2[j]=Vector2(part.uv2[j*2],part.uv2[j*2+1])
			else:uv2.fill(Vector2.ZERO)
			arrays[Mesh.ARRAY_TEX_UV2] = uv2
			arrays[Mesh.ARRAY_INDEX] = indices
			arrays[Mesh.ARRAY_BONES] = PackedInt32Array(part.bones)
			arrays[Mesh.ARRAY_WEIGHTS] = PackedFloat32Array(part.weights)
			if _additive_layer(part):
				preload("res://scripts/units/ra3_gunship_material.gd").attributes(arrays, part)
			var mesh := ArrayMesh.new()
			mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
			var surface := SurfaceTool.new()
			surface.create_from(mesh, 0)
			surface.generate_tangents()
			cache.append(surface.commit())

		var mat := ShaderMaterial.new()
		if _additive_layer(part):
			# Older assembled layers store the first FX sampler as DiffuseTexture.
			var textures: Dictionary = part.material.duplicate()
			if textures.has("DiffuseTexture"): textures["Texture_0"] = textures.DiffuseTexture
			mat = preload("res://scripts/units/ra3_gunship_material.gd").create(part.native_material, textures, folder)
		else:
			setup_cnc4_surface(mat, part, folder, actor._col, false)
		materials.append(mat)
		_orig_diffuse.append(mat.get_shader_parameter("diffuse_map") as Texture2D)

		var instance := MeshInstance3D.new()
		instance.mesh = cache[i]
		if mat.shader == CNC4_SHADER:
			var box := instance.get_aabb()
			_body_box = box if _body_box.size == Vector3.ZERO else _body_box.merge(box)
		instance.material_override = mat
		hull.add_child(instance)
		instance.skin = native_skin
		instance.skeleton = instance.get_path_to(rig)
		_mesh_entries.append({"node": instance, "tier": int(part.get("tech_tier", 1)), "name": str(part.get("name", "")).to_upper()})

	fire_light = OmniLight3D.new()
	fire_light.omni_range = 140.0
	fire_light.light_color = _flash_color()
	fire_light.light_energy = 0.0
	fire_light.visible = false
	hull.add_child(fire_light)
	dmg_light = OmniLight3D.new()
	dmg_light.omni_range = 135.0
	dmg_light.light_color = Color(1.0, 0.46, 0.12)
	dmg_light.light_energy = 0.0
	dmg_light.visible = false
	dmg_light.position = Vector3(0.0, 22.0, 0.0)
	hull.add_child(dmg_light)
	build_light = OmniLight3D.new()
	build_light.omni_range = 150.0
	build_light.light_color = Color(0.35, 0.84, 1.0)
	build_light.light_energy = 0.0
	build_light.visible = false
	build_light.position = Vector3(0.0, 26.0, 0.0)
	hull.add_child(build_light)

	_setup_defenses()

	surface_lighting = preload("res://scripts/units/ra3_lighting.gd").install(world)
	if surface_lighting != null and not surface_lighting.lights.is_empty():
		var sun: DirectionalLight3D = surface_lighting.lights[0]
		sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
		sun.directional_shadow_max_distance = 420.0
		sun.shadow_bias = 0.012
		sun.shadow_normal_bias = 1.15
		sun.shadow_blur = 0.65
		sun.shadow_enabled = true
	camera = Camera3D.new()
	world.add_child(camera)
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = frame_size.y / 1.5
	camera.near = 20.0
	camera.far = 650.0
	camera.position = CAM_POSITION
	camera.rotation_degrees.x = -30

	var dmg_name := str(source.get("damage_texture", ""))
	if not dmg_name.is_empty():
		_dmg_tex = load_mip_texture(folder + dmg_name)
	if _dmg_tex != null:
		for mat in materials:
			if mat.shader == CNC4_SHADER:
				mat.set_shader_parameter("damaged_diffuse_map", _dmg_tex)
				mat.set_shader_parameter("has_damaged_diffuse", true)
	if actor != null and actor.has_method("cnc4_world_angle"):
		_world_angle = actor.cnc4_world_angle()
		_turret_angle = _world_angle
	set_tech_tier(_initial_tier(), false)
	_sync_ground_clip()
	if play_deploy and (clips.has("CPTR") or clips.has("UT1") or clips.has("BLDA")):
		trigger_buildup()
	_sample(0.0)
	sync_pose(true)

func set_tech_tier(tier: int, animate := false) -> void:
	t1_state = -1
	var prev := _tech_tier
	_tech_tier = clampi(tier, 1, 3)
	for entry in _mesh_entries:
		var node: MeshInstance3D = entry.get("node")
		if node == null or not is_instance_valid(node):
			continue
		var m_tier: int = int(entry.get("tier", 1))
		var m_name: String = str(entry.get("name", ""))
		if source.get("has_build_layer", false):
			node.visible = m_name.begins_with("BUILD.") == (actor.under_construction or _buildup_left > 0.0) and m_tier <= _tech_tier
		elif "BEFOREUPGRADE" in m_name:
			node.visible = _tech_tier < 2
		else:
			node.visible = m_tier <= _tech_tier
	if animate and _tech_tier > prev and _is_crawler() and _drop_left <= 0.0 and _repack_left <= 0.0:
		var up_clip := "UT1-UT2" if (_tech_tier == 2 and clips.has("UT1-UT2")) else ("UT2-UT3" if (_tech_tier >= 3 and clips.has("UT2-UT3")) else "")
		if not up_clip.is_empty():
			var cd: Dictionary = clips[up_clip]
			_tech_up_clip = up_clip
			_tech_up_duration = maxf(1.2, float(cd.get("frames", 45)) / maxf(1.0, float(cd.get("fps", 30.0))))
			_tech_up_left = _tech_up_duration
			_switch_clip(up_clip, 0.14, true)
			_sync_ground_clip()
	if viewport != null:
		Ra3World3DStage.request_actor_capture(actor, viewport)

func set_world_angle(angle: float) -> void:
	_world_angle = angle
	if not _has_aimed:
		_turret_angle = angle
	sync_pose(true)
	if viewport != null:
		Ra3World3DStage.request_actor_capture(actor, viewport)

func _is_crawler() -> bool:
	return false

static func shared_shield_mesh() -> ArrayMesh:
	if _shield_mesh != null:
		return _shield_mesh
	var shield_json := "res://assets/cnc4/gdi/fx3d/crawler_def_shield.json"
	if not FileAccess.file_exists(shield_json):
		return null
	var doc: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(shield_json))
	var pieces: Array = doc.get("pieces", [])
	if pieces.is_empty():
		return null
	var part: Dictionary = pieces[0]
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	var verts := PackedVector3Array()
	var norms := PackedVector3Array()
	var uv := PackedVector2Array()
	for j in range(0, part.vertices.size(), 3):
		verts.append(Vector3(part.vertices[j], part.vertices[j + 1], part.vertices[j + 2]))
		norms.append(Vector3(part.normals[j], part.normals[j + 1], part.normals[j + 2]).normalized())
	for j in range(0, part.uv.size(), 2):
		uv.append(Vector2(part.uv[j], part.uv[j + 1]))
	var indices := PackedInt32Array()
	for j in range(0, part.indices.size(), 3):
		indices.append_array([int(part.indices[j]), int(part.indices[j + 2]), int(part.indices[j + 1])])
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = norms
	arrays[Mesh.ARRAY_TEX_UV] = uv
	arrays[Mesh.ARRAY_INDEX] = indices
	var am := ArrayMesh.new()
	am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	_shield_mesh = am
	return _shield_mesh

func is_transitioning() -> bool:
	return _drop_left > 0.0 or _buildup_left > 0.0 or _repack_left > 0.0 or _tech_up_left > 0.0

func _deploy_clip_name() -> String:
	if clips.has("CPTR"): return "CPTR"
	# EA XML: Crawlers play GSX_Crawler*_UT1/UT2/UT3 on vehicle->structure deploy; turrets play BLDA.
	if _is_crawler():
		if _tech_tier >= 3 and clips.has("UT3"): return "UT3"
		if _tech_tier >= 2 and clips.has("UT2"): return "UT2"
		if clips.has("UT1"): return "UT1"
	return "BLDA" if clips.has("BLDA") else ""

func _door_open_clip() -> String:
	if _is_crawler():
		if _tech_tier >= 3 and clips.has("T3_BLDA"): return "T3_BLDA"
		if _tech_tier >= 2 and clips.has("T2_BLDA"): return "T2_BLDA"
	return "BLDA" if clips.has("BLDA") else ""

func _door_hold_clip() -> String:
	if _is_crawler():
		if _tech_tier >= 3 and clips.has("UT3_DOPN"): return "UT3_DOPN"
		if _tech_tier >= 2 and clips.has("UT2_DOPN"): return "UT2_DOPN"
	return "UT1_DOPN" if clips.has("UT1_DOPN") else ""

func _idle_clip_name() -> String:
	for k in ["IDLA", "AIDA", "BIDA", "UT1"]:
		if clips.has(k):
			return k
	return ""

func _ea_unpack_duration(dc: String) -> float:
	if clips.has(dc):
		var cd: Dictionary = clips[dc]
		return maxf(0.45, float(cd.get("frames", 30)) / maxf(1.0, float(cd.get("fps", 30.0))))
	return 1.0

func _set_ground_clip_value(clip_y: float) -> void:
	if is_equal_approx(_ground_clip_val, clip_y):
		return
	_ground_clip_val = clip_y
	for mat in materials:
		mat.set_shader_parameter("ground_clip_y", clip_y)
	_after_ground_clip()

func _ra3_unpacking() -> bool:
	return actor != null and actor.data.has("ra3_angle") and actor._cnc4_unpack_left > 0.0

func _sync_ground_clip() -> void:
	var clip_y := -9999.0
	if _is_crawler():
		# Unpacking/repacking/tech-up clips walls & rising T2/T3 towers cleanly at ground plane;
		# Idle keeps feet down to Y=-10.2 intact while hiding un-upgraded buried parts at Y=-32..-50.
		if _drop_left <= 0.0 and (_buildup_left > 0.0 or _repack_left > 0.0 or _tech_up_left > 0.0 or (actor != null and actor.under_construction)):
			clip_y = -0.5
		else:
			clip_y = -13.0
	else:
		if _buildup_left > 0.0 or _repack_left > 0.0 or (actor != null and actor.under_construction) or _ra3_unpacking():
			clip_y = -0.5
	_set_ground_clip_value(clip_y)

func trigger_orbital_drop(_crawler_class := "offense") -> float:
	return 0.0

func trigger_buildup() -> void:
	var dc := _deploy_clip_name()
	if not dc.is_empty():
		_drop_left = 0.0
		_repack_left = 0.0
		_door_left = 0.0
		_door_stage = 0
		# When placed as an active construction site (under_construction == true)
		# or an RA3 structure unpacking via _cnc4_unpack_left, drive the build clip
		# strictly from actor logic progress so visuals and availability match.
		if actor != null and (actor.under_construction or _ra3_unpacking()):
			_buildup_left = 0.0
		else:
			_buildup_duration = _ea_unpack_duration(dc)
			_buildup_left = _buildup_duration
		_clip_name = ""
		_sync_ground_clip()
		_switch_clip(dc, 0.0)
		_sample(0.0)
		sync_pose()
		if viewport != null:
			Ra3World3DStage.request_actor_capture(actor, viewport)

func trigger_repack() -> float:
	return 0.0

func trigger_fire() -> void:
	if is_instance_valid(actor.attack_target) and not _has_aimed:
		var target_pos: Vector2 = actor.attack_target.global_position
		_turret_angle = (target_pos - actor.global_position).angle()
		_has_aimed = true
	if clips.has("ATKA"):
		var cd: Dictionary = clips["ATKA"]
		_attack_duration = maxf(0.45, float(cd.get("frames", 31)) / maxf(1.0, float(cd.get("fps", 30.0))))
		_attack_left = _attack_duration
		_switch_clip("ATKA", 0.08, true)
	else:
		_attack_duration = _fire_duration()
		_attack_left = _attack_duration
	_sample(0.0)
	sync_pose()
	if viewport != null:
		Ra3World3DStage.request_actor_capture(actor, viewport)

func trigger_door_open(pre_open := false) -> void:
	# EA XML GDICrawler*Structure 3-stage hangar door cycle:
	#   stage 1: DOOR_1_OPENING       (T1_BLDA forward, accelerated to ~1.35s for crisp readability)
	#   stage 2: DOOR_1_WAITING_OPEN  (UT1_DOPN hold open while unit exits)
	#   stage 3: DOOR_1_CLOSING       (smooth blend from UT1_DOPN back to IDLA)
	if _drop_left > 0.0 or _repack_left > 0.0 or _buildup_left > 0.0 or _tech_up_left > 0.0:
		return
	if pre_open and _door_stage in [1, 2]:
		return
	if not pre_open and _door_stage == 1:
		return
	if not pre_open and _door_stage == 2:
		_door_left = maxf(_door_left, 0.90)
		return
	var open_c := _door_open_clip()
	var hold_c := _door_hold_clip()
	if not open_c.is_empty():
		var cd1: Dictionary = clips[open_c]
		var raw_dur := maxf(0.6, float(cd1.get("frames", 67)) / maxf(1.0, float(cd1.get("fps", 30.0))))
		var target_dur := clampf(raw_dur, 0.9, 1.5)
		_door_speed = raw_dur / target_dur
		_door_stage = 1
		_door_left = target_dur
		_switch_clip(open_c, 0.16, true)
		_sample(0.0)
		sync_pose()
		if viewport != null:
			Ra3World3DStage.request_actor_capture(actor, viewport)
	elif not hold_c.is_empty():
		_door_speed = 1.0
		_door_stage = 2
		_door_left = 1.0
		_switch_clip(hold_c, 0.18, true)

func hold_door_open(min_hold := 0.35) -> void:
	if _drop_left > 0.0 or _repack_left > 0.0 or _buildup_left > 0.0 or _tech_up_left > 0.0:
		return
	var hold_c := _door_hold_clip()
	if _door_stage == 2:
		_door_left = maxf(_door_left, min_hold)
	elif _door_stage == 0 and not hold_c.is_empty():
		_door_speed = 1.0
		_door_stage = 2
		_door_left = min_hold
		_switch_clip(hold_c, 0.12, true)

func _switch_clip(next: String, blend_dur := 0.35, force_restart := false) -> void:
	if next == _clip_name and not force_restart:
		return
	if _pose_valid and rig != null and blend_dur > 0.0:
		_blend_pos.clear()
		_blend_rot.clear()
		var bc := rig.get_bone_count()
		var use_cached := _anim_pos.size() == bc and _anim_rot.size() == bc
		# Always capture animation-only pose (pre turret/recoil overlay) to prevent double-rotation snaps on fire/door transitions.
		for i in bc:
			_blend_pos[i] = _anim_pos[i] if use_cached else rig.get_bone_pose_position(i)
			_blend_rot[i] = _anim_rot[i] if use_cached else rig.get_bone_pose_rotation(i)
		_blend_t = 0.0
		_blend_dur = blend_dur
	_clip_name = next
	_clip_time = 0.0

func local_world(point: Vector3) -> Vector2:
	if Ra3World3DStage.stage_active_for_actor(actor):
		return _local_world_ra3_map(point)
	return _local_world_ra2_map(point)

func _local_world_ra3_map(point: Vector3) -> Vector2:
	var p := point * hull.scale
	return actor.global_position + Vector2(p.x, p.z).rotated(_world_angle) * 1.5

func _local_world_ra2_map(point: Vector3) -> Vector2:
	return actor.global_position + RA2Art.art_dir(draw_rect.position + project(hull.transform * point))

func bone_world(bone_name: String) -> Vector2:
	if rig == null or bone_name.is_empty():
		return Vector2.INF
	var b: int = int(bone_indices.get(bone_name.to_upper(), -1))
	if b < 0:
		return Vector2.INF
	sync_pose()
	return local_world(rig.get_bone_global_pose(b).origin)

func last_muzzle_bone_name() -> String:
	if rig != null and _last_muzzle_bone >= 0 and _last_muzzle_bone < rig.get_bone_count():
		return rig.get_bone_name(_last_muzzle_bone)
	return ""

func muzzle_world() -> Vector2:
	if rig == null or muzzle_bones.is_empty():
		return actor.global_position + Vector2(0, -actor.radius * 0.35)
	sync_pose()
	var pool := _muzzle_pool()
	var b := pool[_muzzle_cursor % pool.size()]
	_last_muzzle_bone = b
	_muzzle_cursor = (_muzzle_cursor + 1) % maxi(1, pool.size())
	var pt := rig.get_bone_global_pose(b).origin
	return local_world(pt)

func muzzle_world_at(idx: int) -> Vector2:
	if rig == null or muzzle_bones.is_empty():
		return Vector2.INF
	sync_pose()
	var b := muzzle_bones[posmod(idx, muzzle_bones.size())]
	var pt := rig.get_bone_global_pose(b).origin
	return local_world(pt)

func _cnc4_damage_world_pos() -> Vector2:
	return actor.global_position

func _cnc4_damage_points(_in_3d_stage := false) -> Array[Dictionary]:
	return [{"pos": _cnc4_damage_world_pos(), "lift": 0.0}]

func exhaust_world() -> Vector2:
	if rig == null or exhaust_bones.is_empty():
		return Vector2.INF
	sync_pose()
	var idx := (_muzzle_cursor - 1 + exhaust_bones.size()) % exhaust_bones.size()
	var pt := rig.get_bone_global_pose(exhaust_bones[idx]).origin
	return local_world(pt)

func projected_body_bounds() -> Rect2:
	if hull == null or _body_box.size == Vector3.ZERO: return Rect2()
	var bounds := Rect2(draw_rect.position + project(hull.transform * _body_box.get_endpoint(0)), Vector2.ZERO)
	for i in range(1, 8):
		bounds = bounds.expand(draw_rect.position + project(hull.transform * _body_box.get_endpoint(i)))
	return bounds.intersection(draw_rect)

func project(point: Vector3) -> Vector2:
	return frame_size * 0.5 + Vector2(point.x, point.z * 0.5 - (point.y - CAM_FOCUS_Y) * sqrt(0.75)) * 1.5

func sync_pose(force := false) -> void:
	if hull == null or _detached or not is_instance_valid(actor):
		return
	if not is_equal_approx(_material_map_angle, Iso.eff_angle()):
		_material_map_angle = Iso.eff_angle()
		for mat in materials:
			mat.set_shader_parameter("world_to_map", Basis(Vector3.UP, -_material_map_angle))
	if force or _last_color != actor._col:
		for mat in materials:
			mat.set_shader_parameter("house_color", actor._col)
		_last_color = actor._col
		if viewport != null:
			Ra3World3DStage.request_actor_capture(actor, viewport)
	var cam_yaw := Ra3World3DStage.camera_yaw_for_actor(actor)
	var want_y := Iso.eff_angle() + cam_yaw - _world_angle
	if force or not is_equal_approx(hull.rotation.y, want_y):
		if is_equal_approx(hull.rotation.y, want_y):
			hull.rotation.y = want_y + 0.0005
		hull.rotation.y = want_y
		if hull.is_inside_tree():
			hull.force_update_transform()
		if viewport != null:
			Ra3World3DStage.request_actor_capture(actor, viewport)
	draw_rect = Rect2((-project(Vector3.ZERO) + Vector2(0, actor.radius * 0.35)).round(), frame_size)

func _ready() -> void:
	call_deferred(&"sync_pose", true)

func _notification(what: int) -> void:
	if what == NOTIFICATION_RESET_PHYSICS_INTERPOLATION and hull != null:
		call_deferred(&"sync_pose", true)

func _update_resolution(on_screen: bool) -> void:
	if viewport == null or not is_instance_valid(actor):
		return
	var pixels := 256
	if on_screen:
		var density := preload("res://scripts/units/ra3_fx_resolution.gd").pixel_density(actor)
		pixels = clampi(ceili(frame_size.x * density * 2.5 / 128.0) * 128, RESOLUTION.x, 1024)
	var target_size := Vector2i(pixels, pixels)
	if viewport.size != target_size:
		viewport.size = target_size
		if not Ra3World3DStage.stage_active_for_actor(actor): viewport.render_target_update_mode = SubViewport.UPDATE_ONCE
		actor.queue_redraw()

func set_damaged(damaged: bool) -> void:
	if _dmg_active == damaged:
		return
	_dmg_active = damaged
	for i in materials.size():
		var m: ShaderMaterial = materials[i]
		if m.shader==Ra3UnitModel.OBJECT_SHADER:m.set_shader_parameter("damaged",damaged)
		if m.shader == CNC4_SHADER:
			m.set_shader_parameter("damage_amount", 1.0 if damaged else 0.0)
		if damaged and _dmg_tex != null:
			m.set_shader_parameter("diffuse_map", _dmg_tex)
		elif not damaged and i < _orig_diffuse.size() and _orig_diffuse[i] != null:
			m.set_shader_parameter("diffuse_map", _orig_diffuse[i])
	if viewport != null:
		Ra3World3DStage.request_actor_capture(actor, viewport)

func prepare_collapse(on_water := false) -> void:
	_set_ground_clip_value(-1.0 if on_water else -0.5)
	for light in [fire_light, build_light, dmg_light]:
		if light != null and is_instance_valid(light):
			light.visible = false
			light.light_energy = 0.0
	if shield_mesh_node != null and is_instance_valid(shield_mesh_node):
		shield_mesh_node.visible = false
	set_damaged(true)
	for m in materials:
		if m.shader == CNC4_SHADER:
			m.set_shader_parameter("damage_amount", 1.0)

func sample_collapse(shake: Vector3, sink: float, tilt: float, render_vp := true, collapse_k := -1.0) -> void:
	if hull == null:
		return
	if _ground_clip_val < -100.0:
		_set_ground_clip_value(-0.5)
	hull.position = Vector3(shake.x, -sink + shake.y, shake.z)
	hull.rotation.x = tilt
	hull.rotation.z = tilt * 0.65
	for light in [fire_light, build_light, dmg_light]:
		if light != null and is_instance_valid(light):
			light.visible = false
	if shield_mesh_node != null and is_instance_valid(shield_mesh_node):
		shield_mesh_node.visible = false
	if collapse_k >= 0.0:
		var ck := clampf(collapse_k, 0.0, 1.0)
		for m in materials:
			if m.shader == CNC4_SHADER:
				m.set_shader_parameter("collapse_darken", ck)
				m.set_shader_parameter("damage_amount", 1.0)
	if viewport != null:
		if render_vp:
			var eff := Iso.eff_angle()
			if not is_equal_approx(_material_map_angle, eff):
				_material_map_angle = eff
				for m in materials:
					m.set_shader_parameter("world_to_map", Basis(Vector3.UP, -eff))
			hull.rotation.y = eff - _world_angle
			viewport.render_target_update_mode = SubViewport.UPDATE_ONCE
		else:
			viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED

func _process(delta: float) -> void:
	if _detached:
		return
	if not is_instance_valid(actor) or viewport == null:
		return
	var b_w = actor.battle if actor is Building else null
	var st3d: Ra3World3DStage = (b_w.stage_3d if b_w is Battle else (b_w.stage_3d if "stage_3d" in b_w else null)) if is_instance_valid(b_w) else null
	if st3d != null and is_instance_valid(st3d) and st3d.ready_ok:
		_tick_building_ra3_map(delta, st3d)
	else:
		_tick_building_ra2_map(delta)

func _tick_building_ra2_map(delta: float) -> void:
	if _drop_left <= 0.0 and not Ra3World3DStage.actor_visible_for_3d_subviewport(actor):
		_update_resolution(false)
		viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
		return
	if not _building_frame_due(delta): return
	_update_resolution(true)
	_advance_building_pose(false)
	viewport.render_target_update_mode = SubViewport.UPDATE_ONCE
	actor.queue_redraw()

func _tick_building_ra3_map(delta: float, st3d: Ra3World3DStage = null) -> void:
	if viewport.render_target_update_mode != SubViewport.UPDATE_DISABLED:
		viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
	if _drop_left > 0.0:
		if _building_frame_due(delta):
			_advance_building_pose(preload("res://scripts/world/ra3_stage_particles.gd").owns_damage(actor.building_id, actor.hp, actor.max_hp))
		return
	var vis_3d: bool
	if st3d != null:
		if not actor.visible:
			vis_3d = false
		else:
			var aid: int = actor._cached_instance_id
			if st3d._frame_cache_id == Engine.get_process_frames() and st3d._frame_in_view.has(aid):
				vis_3d = bool(st3d._frame_in_view[aid]) and (bool(st3d._frame_ally_vis[aid]) if st3d._frame_ally_vis.has(aid) else st3d.actor_ally_visible(actor))
			else:
				vis_3d = st3d.actor_in_view(actor) and st3d.actor_ally_visible(actor)
	else:
		vis_3d = Ra3World3DStage.actor_visible_for_3d_subviewport(actor)
	if vis_3d and _building_frame_due(delta):
		_advance_building_pose(preload("res://scripts/world/ra3_stage_particles.gd").owns_damage(actor.building_id, actor.hp, actor.max_hp))

func _building_frame_due(delta: float) -> bool:
	_anim_accum += BattleClock.native_visual_delta(delta)
	return _anim_accum >= 1.0 / 30.0

var _power_dimmed := false
var _offline_lights: Array[MeshInstance3D] = []

func _advance_building_pose(stage_damage: bool) -> void:
	var offline: bool = actor is Building and actor._power_warning_visible and _buildup_left <= 0.0 and _repack_left <= 0.0 and _drop_left <= 0.0 and not _ra3_unpacking()
	if offline != _power_dimmed:
		_power_dimmed = offline
		if offline:
			for i in _mesh_entries.size():
				var part: MeshInstance3D = _mesh_entries[i].node
				if part.visible and _additive_layer(source.meshes[i]):
					_offline_lights.append(part)
					part.hide()
		else:
			for part in _offline_lights: part.show()
			_offline_lights.clear()
		for mat in materials:
			if mat.shader == Ra3UnitModel.OBJECT_SHADER or mat.shader == CNC4_SHADER:
				mat.set_shader_parameter("power_offline", offline)
	if not get_tree().paused:
		var step := _anim_accum
		var producing := actor.is_cnc4_producing() if actor.has_method("is_cnc4_producing") else false
		if not offline: _clip_time += step
		if not offline: _flow_time += step * (2.2 if (producing or _buildup_left > 0.0 or _tech_up_left > 0.0 or actor.under_construction or _ra3_unpacking()) else 1.0)
		if _drop_left > 0.0:
			_drop_left = maxf(0.0, _drop_left - step)
			if _drop_left <= 0.0:
				_land_effect()
				Ra2Sfx.play_voice(actor.data, "deploy", actor.global_position, 150)
				_sync_ground_clip()
				if actor.has_method("on_cnc4_orbital_touchdown"):
					actor.on_cnc4_orbital_touchdown()
		elif _buildup_left > 0.0:
			_buildup_left = maxf(0.0, _buildup_left - step)
			preload("res://scripts/render/native_fx.gd").tick_unpack_dust(actor, actor.global_position, actor.radius, step, _is_crawler())
			_buildup_effect(step)
		if _repack_left > 0.0:
			_repack_left = maxf(0.0, _repack_left - step)
			preload("res://scripts/render/native_fx.gd").tick_unpack_dust(actor, actor.global_position, actor.radius, step, _is_crawler())
		elif _tech_up_left > 0.0:
			_tech_up_left = maxf(0.0, _tech_up_left - step)
			preload("res://scripts/render/native_fx.gd").tick_unpack_dust(actor, actor.global_position, actor.radius, step, _is_crawler())
		elif actor.under_construction or _ra3_unpacking():
			preload("res://scripts/render/native_fx.gd").tick_unpack_dust(actor, actor.global_position, actor.radius, step, _is_crawler())
		if _attack_left > 0.0:
			_attack_left = maxf(0.0, _attack_left - step)
		if _door_left > 0.0:
			_door_left = maxf(0.0, _door_left - step)
			if _door_left <= 0.0:
				if _door_stage == 1:
					# EA XML DOOR_1_OPENING (T*_BLDA) -> DOOR_1_WAITING_OPEN (UT*_DOPN hold open)
					_door_stage = 2
					_door_left = 1.15
					var hold_c := _door_hold_clip()
					var open_c := _door_open_clip()
					_switch_clip(hold_c if not hold_c.is_empty() else open_c, 0.16)
				else:
					# EA XML DOOR_1_CLOSING: smoothly blend from UT*_DOPN (doors open) back into IDLA (doors closed)
					_door_stage = 0
					_door_speed = 1.0
		_sync_ground_clip()
		if build_light != null:
			var show_build_glow := not offline and (_drop_left > 0.0 or _buildup_left > 0.0 or _tech_up_left > 0.0 or actor.under_construction or _ra3_unpacking() or producing)
			build_light.visible = show_build_glow
			if show_build_glow:
				if _drop_left > 0.0:
					build_light.light_color = Color(1.0, 0.72, 0.32)
					build_light.light_energy = 5.2
					build_light.position = Vector3(0.0, 4.0, 0.0)
				else:
					build_light.light_color = _build_color()
					build_light.light_energy = 2.6 + 1.4 * sin(_flow_time * 7.5)
					build_light.position = Vector3(0.0, 26.0, 0.0)
			else:
				build_light.light_energy = 0.0
		_production_effect(step, producing)
		if is_instance_valid(actor.attack_target):
			var target_pos: Vector2 = actor.attack_target.global_position
			var desired: float = (target_pos - actor.global_position).angle()
			_turret_angle = lerp_angle(_turret_angle, desired, minf(1.0, step * 10.0)) if _has_aimed else desired
			_has_aimed = true
		var hp_frac := clampf(actor.hp / maxf(1.0, actor.max_hp), 0.0, 1.0)
		var in_3d_stage := Ra3World3DStage.stage_active_for_actor(actor)
		if not actor.under_construction and hp_frac <= 0.60:
			if hp_frac <= 0.50:
				set_damaged(true)
			elif hp_frac > 0.56 and _dmg_active:
				set_damaged(false)
			if not stage_damage:
				var dmg_pts := _cnc4_damage_points(in_3d_stage)
				preload("res://scripts/render/native_fx.gd").tick_damage_fx_points(actor, dmg_pts, actor.radius, hp_frac, step)
			if dmg_light != null:
				if hp_frac <= 0.50:
					dmg_light.visible = true
					dmg_light.light_energy = (2.2 + 1.8 * (1.0 - hp_frac * 2.0)) * (0.75 + 0.25 * sin(_flow_time * 18.0))
				else:
					dmg_light.visible = false
		else:
			if hp_frac > 0.56 and _dmg_active:
				set_damaged(false)
			if dmg_light != null:
				dmg_light.visible = false
		if not offline: _sample(step)
		elif fire_light != null: fire_light.hide()
	_anim_accum = 0.0
	sync_pose()
	var dmg_amt := 0.0 if actor.under_construction else clampf(1.0 - actor.hp / maxf(actor.max_hp, 1.0), 0.0, 1.0)
	for mat in materials:
		if mat.shader == CNC4_SHADER:
			mat.set_shader_parameter("flow_time", _flow_time)
			mat.set_shader_parameter("damage_amount", dmg_amt)
		elif mat.shader != Ra3UnitModel.OBJECT_SHADER:
			mat.set_shader_parameter("age", _flow_time)
	_sync_shield()

func _pick_clip() -> String:
	var dc := _deploy_clip_name()
	if (_drop_left > 0.0 or _repack_left > 0.0 or actor.under_construction or _buildup_left > 0.0 or _ra3_unpacking()) and not dc.is_empty():
		return dc
	if _tech_up_left > 0.0 and not _tech_up_clip.is_empty() and clips.has(_tech_up_clip):
		return _tech_up_clip
	if _attack_left > 0.0 and clips.has("ATKA"):
		return "ATKA"
	if _door_left > 0.0:
		var open_c := _door_open_clip()
		var hold_c := _door_hold_clip()
		if _door_stage == 1 and not open_c.is_empty():
			return open_c
		if not hold_c.is_empty():
			return hold_c
		if not open_c.is_empty():
			return open_c
	if actor != null and clips.has("AIDU") and _upgraded():
		return "AIDU"
	return _idle_clip_name()

func _sample(step := 0.0) -> void:
	if rig == null:
		return
	var next := _pick_clip()
	if source.get("has_build_layer", false):
		var building := next == "BLDA" or next == "BLDB"
		for entry in _mesh_entries:
			entry.node.visible = str(entry.name).begins_with("BUILD.") == building and int(entry.tier) <= _tech_tier
	if next != _clip_name:
		var blend_s := 0.45 if (_clip_name in ["UT1_DOPN", "UT2_DOPN", "UT3_DOPN"] and next in ["IDLA", "UT2_IDLA", "UT3_IDLA", "AIDA"]) else 0.32
		_switch_clip(next, blend_s)
	rig.reset_bone_poses()
	if clips.has(_clip_name):
		var clip_data: Dictionary = clips[_clip_name]
		var total_frames := float(clip_data.get("frames", 1))
		var fps := float(clip_data.get("fps", 30.0))
		var max_f := maxf(0.0, total_frames - 1.0)
		var frame := fposmod(_clip_time * fps, maxf(1.0, max_f)) if total_frames > 1.0 else 0.0
		var dc := _deploy_clip_name()
		var open_c := _door_open_clip()
		if _drop_left > 0.0 and _clip_name == dc:
			# Hold folded frame 0 while descending from orbit before touching down into UT1/UT2/UT3 unpack
			frame = 0.0
		elif _repack_left > 0.0 and _clip_name == dc:
			# Reverse fold-up (UT* ONCE_BACKWARDS: expanded -> folded)
			var progress := clampf(1.0 - _repack_left / maxf(0.05, _repack_duration), 0.0, 1.0)
			frame = maxf(0.0, max_f * (1.0 - progress))
		elif _buildup_left > 0.0 and _clip_name == dc:
			# EA XML UnpackTime-stretched buildup (Guardian 1.5s, Missile 1.0s, Crawlers UT* 1.5-2.0s)
			var bprog := clampf(1.0 - _buildup_left / maxf(0.05, _buildup_duration), 0.0, 1.0)
			frame = max_f * bprog
		elif _tech_up_left > 0.0 and _clip_name == _tech_up_clip:
			var tprog := clampf(1.0 - _tech_up_left / maxf(0.05, _tech_up_duration), 0.0, 1.0)
			frame = max_f * tprog
		elif actor.under_construction and _clip_name == dc:
			var cprog := clampf(actor.build_elapsed / maxf(0.05, actor.build_total), 0.0, 1.0)
			frame = max_f * cprog
		elif _ra3_unpacking() and _clip_name == dc:
			var uprog := clampf(1.0 - actor._cnc4_unpack_left / maxf(0.05, actor._cnc4_unpack_total), 0.0, 1.0)
			frame = max_f * uprog
		elif _door_left > 0.0 and _door_stage == 1 and _clip_name == open_c:
			frame = minf(_clip_time * fps * _door_speed, max_f)
		elif _clip_name in ["BLDA", "T2_BLDA", "T3_BLDA", "UT1", "UT2", "UT3", "UT1-UT2", "UT2-UT3", "ATKA", "UT1_DOPN", "UT2_DOPN", "UT3_DOPN"]:
			frame = minf(_clip_time * fps, max_f)
		_sample_channels(clip_data, frame)
	_sample_layers(step)
	if _blend_dur > 0.0 and not _blend_pos.is_empty():
		_blend_t += step
		var alpha := clampf(_blend_t / _blend_dur, 0.0, 1.0)
		if alpha >= 1.0:
			_blend_dur = 0.0
			_blend_pos.clear()
			_blend_rot.clear()
		else:
			var w := alpha * alpha * (3.0 - 2.0 * alpha)
			for i in rig.get_bone_count():
				if _blend_pos.has(i):
					rig.set_bone_pose_position(i, (_blend_pos[i] as Vector3).lerp(rig.get_bone_pose_position(i), w))
				if _blend_rot.has(i):
					rig.set_bone_pose_rotation(i, (_blend_rot[i] as Quaternion).slerp(rig.get_bone_pose_rotation(i), w).normalized())
	var bc := rig.get_bone_count()
	if _anim_pos.size() != bc:
		_anim_pos.resize(bc)
		_anim_rot.resize(bc)
	for i in bc:
		_anim_pos[i] = rig.get_bone_pose_position(i)
		_anim_rot[i] = rig.get_bone_pose_rotation(i)
	_pose_valid = true
	# Apply horizontal turret tracking around world-up (skip during deploy rise so deploy spin plays cleanly)
	if not (_clip_name in ["BLDA", "T2_BLDA", "T3_BLDA", "UT1", "UT2", "UT3", "UT1-UT2", "UT2-UT3"]) and (_has_aimed or not _is_crawler()):
		rig.force_update_all_bone_transforms()
		var yaw := _world_angle - _turret_angle
		for b in turret_bones:
			var key := rig.get_bone_name(b).to_upper()
			yaw = deg_to_rad(float(actor.special.mount_yaws[key])) if actor.special.get("mount_yaws",{}).has(key) else _world_angle - _turret_angle
			var parent_idx := rig.get_bone_parent(b)
			var parent_rot := rig.get_bone_global_pose(parent_idx).basis.get_rotation_quaternion() if parent_idx >= 0 else Quaternion.IDENTITY
			var local_up := (parent_rot.inverse() * Vector3.UP).normalized()
			rig.set_bone_pose_rotation(b, (Quaternion(local_up, yaw) * rig.get_bone_pose_rotation(b)).normalized())
	# Procedural launch recoil kick for turrets without an ATKA clip (Missile Turret pitch kick + Offense/Defense Crawler cannon barrel recoil)
	if _attack_left > 0.0 and not clips.has("ATKA"):
		var phase := clampf(1.0 - _attack_left / maxf(0.05, _attack_duration), 0.0, 1.0)
		var kick := sin(phase * PI) * (1.0 - phase * 0.5)
		if bone_indices.has("PITCH"):
			var p_idx: int = bone_indices["PITCH"]
			rig.set_bone_pose_rotation(p_idx, (rig.get_bone_pose_rotation(p_idx) * Quaternion(Vector3.BACK, kick * 0.14)).normalized())
		_apply_kick(kick)
	rig.force_update_all_bone_transforms()
	if fire_light != null:
		var flash_window := maxf(0.0, _attack_duration - 0.18)
		if _attack_left > flash_window:
			fire_light.visible = true
			fire_light.light_energy = 4.5 * ((_attack_left - flash_window) / 0.18)
			var mb := _last_muzzle_bone if _last_muzzle_bone >= 0 else (muzzle_bones[0] if not muzzle_bones.is_empty() else 0)
			fire_light.position = rig.get_bone_global_pose(mb).origin + Vector3.UP * 8.0
		else:
			fire_light.visible = false
			fire_light.light_energy = 0.0

func _sample_channels(clip_data: Dictionary, frame: float) -> void:
	_sample_channels_into(rig, rests, clip_data, frame)

static func _sample_channels_into(target_rig: Skeleton3D, target_rests: Array[Transform3D], clip_data: Dictionary, frame: float) -> void:
	var pos_offsets: Dictionary = {}
	for ch: Dictionary in clip_data.channels:
		if str(ch.type) == "Visibility":
			continue
		var b := int(ch.bone)
		if b < 0 or b >= target_rests.size():
			continue
		var values: Array = ch.frames
		if values.is_empty():
			continue
		var cursor := clampf(frame, 0.0, float(values.size() - 1))
		var lo := int(cursor)
		var hi := mini(lo + 1, values.size() - 1)
		var frac := cursor - float(lo)
		if str(ch.type) == "Orientation":
			var q := Ra3BoneAnimation.quaternion(values[lo]).slerp(Ra3BoneAnimation.quaternion(values[hi]), frac)
			target_rig.set_bone_pose_rotation(b, (target_rests[b].basis.get_rotation_quaternion() * Quaternion(q.x, q.z, -q.y, q.w)).normalized())
		else:
			var amount := lerpf(float(values[lo]), float(values[hi]), frac)
			var off: Vector3 = pos_offsets.get(b, Vector3.ZERO)
			match str(ch.type):
				"XTranslation": off.x += amount
				"YTranslation": off.z -= amount
				"ZTranslation": off.y += amount
			pos_offsets[b] = off
	# W3D HTreeClass: animation translation channels live in each bone's bind-pose local space (rest.basis * delta)
	for b_key in pos_offsets.keys():
		var bi := int(b_key)
		target_rig.set_bone_pose_position(bi, target_rests[bi].origin + target_rests[bi].basis * (pos_offsets[b_key] as Vector3))

func draw_on() -> void:
	if viewport == null:
		return
	sync_pose()
	if _drop_left > 0.0:
		# Crawler rides inside the 3D orbital DropPod until touchdown; draw only the approaching ground shadow here.
		var drop_frac := clampf(_drop_left / maxf(0.05, _drop_duration), 0.0, 1.0)
		var drop_ease := drop_frac * drop_frac
		var sr := actor.radius * lerpf(1.22, 0.52, drop_ease)
		var shadow_a := lerpf(0.38, 0.12, drop_ease)
		actor.draw_colored_polygon(Iso.ell(Vector2(0, actor.radius * 0.32), sr, sr), Color(0.0, 0.0, 0.0, shadow_a))
		return
	actor.draw_colored_polygon(Iso.ell(Vector2(0, actor.radius * 0.32), actor.radius * 1.15, actor.radius * 1.15), Color(0.0, 0.0, 0.0, 0.34))
	var tint := Color(1, 1, 1, 0.86) if actor.under_construction else Color.WHITE
	var tex := viewport.get_texture()
	preload("res://scripts/ui/unit_selection_outline.gd").capture(actor, tex, draw_rect, Rect2(Vector2.ZERO, viewport.size), tint.a)
	actor.draw_texture_rect(tex, draw_rect, false, tint)

func _extra_muzzle(_bone: String) -> bool:
	return false

func _flash_color() -> Color:
	return Color(1.0, 0.78, 0.38)

func _fire_duration() -> float:
	return 0.45

func _setup_defenses() -> void:
	pass

func _initial_tier() -> int:
	return 1

func _after_ground_clip() -> void:
	pass

func _muzzle_pool() -> Array[int]:
	return muzzle_bones

func _land_effect() -> void:
	pass

func _buildup_effect(_step: float) -> void:
	pass

func _production_effect(_step: float, _producing: bool) -> void:
	pass

func _sync_shield() -> void:
	pass

func _upgraded() -> bool:
	return false

func _sample_layers(_step: float) -> void:
	pass

func _apply_kick(_kick: float) -> void:
	pass

func is_ra3_building() -> bool:
	return false

func _additive_layer(_part: Dictionary) -> bool:
	return false

func _build_color() -> Color:
	return Color(0.35, 0.84, 1.0)
