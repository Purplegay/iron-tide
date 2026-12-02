class_name Cnc4BuildingModel
extends Node
## Native C&C4 SAGE skinned 3D building/turret renderer via SubViewport.
## Faithful 5-layer cnc4_object_gdi.gdshader + Rest-pose additive skeletal animation
## (BLDA deploy/rise, UT1_DOPN door open, ATKA recoil, AIDA radar/idle, turret tracking, muzzle bones & flash lights).

const CNC4_SHADER = preload("res://shaders/cnc4_object_gdi.gdshader")
const CNC4_SHIELD_SHADER = preload("res://shaders/cnc4_shield_3d.gdshader")
const GDI_ENV_CUBE = preload("res://assets/cnc4/gdi/GDI_ENV_cube.dds")
const GDI_SCROLL = preload("res://assets/cnc4/gdi/GDI_Scroll.png")
const RESOLUTION := Vector2i(512, 512)

static var resources: Dictionary = {}
static var _mip_textures: Dictionary = {}
static var _preview_cache: Dictionary = {}
static var _shield_mesh: ArrayMesh = null

static func preview_texture(bd: Dictionary, host: Node) -> Texture2D:
	if DisplayServer.get_name() == "headless" or not bd.has("cnc4_model") or host == null:
		return null
	var folder := str(bd.get("cnc4_model", ""))
	if folder.is_empty():
		return null
	if _preview_cache.has(folder):
		var cached = _preview_cache[folder]
		if cached is SubViewport and is_instance_valid(cached):
			return (cached as SubViewport).get_texture()
		_preview_cache.erase(folder)
	if not resources.has(folder):
		var skin_path := folder + "skin.json"
		if not FileAccess.file_exists(skin_path):
			return null
		var anim_path := folder + "animations.json"
		var skin_doc: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(skin_path))
		var anim_doc: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(anim_path)) if FileAccess.file_exists(anim_path) else {}
		resources[folder] = {"skin": skin_doc, "clips": anim_doc, "meshes": []}
	var src: Dictionary = resources[folder].skin
	var cache: Array = resources[folder].meshes
	var vp := SubViewport.new()
	vp.size = Vector2i(320, 320)
	vp.transparent_bg = true
	vp.own_world_3d = true
	vp.msaa_3d = Viewport.MSAA_2X
	vp.render_target_update_mode = SubViewport.UPDATE_ONCE
	host.add_child(vp)
	var world := Node3D.new()
	vp.add_child(world)
	var sc := float(bd.get("cnc4_scale", 1.05))
	var h := Node3D.new()
	h.scale = Vector3.ONE * sc
	h.rotation.y = Iso.eff_angle() + PI * 0.25
	world.add_child(h)
	var sk := Skeleton3D.new()
	h.add_child(sk)
	var nskin := Skin.new()
	var globals: Array[Transform3D] = []
	for i in src.bones.size():
		var b: Dictionary = src.bones[i]
		var rest := Transform3D(Basis(Ra3BoneAnimation.quaternion(b.rotation)), Ra3BoneAnimation.vector(b.position))
		sk.add_bone(str(b.name))
		sk.set_bone_parent(i, int(b.parent))
		sk.set_bone_rest(i, rest)
		var g := globals[int(b.parent)] * rest if int(b.parent) >= 0 else rest
		globals.append(g)
		nskin.add_bind(i, g.affine_inverse())
	sk.reset_bone_poses()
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
			uv2.fill(Vector2.ZERO)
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
		h.add_child(mi)
		mi.skin = nskin
		mi.skeleton = mi.get_path_to(sk)
	var cam := Camera3D.new()
	cam.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	world.add_child(cam)
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	var fsize := float(bd.get("cnc4_frame_size", 164.0))
	cam.size = fsize / 1.12
	cam.position = Vector3(0, 145, 250)
	cam.rotation_degrees.x = -30
	preload("res://scripts/units/ra3_lighting.gd").install(world)
	_preview_cache[folder] = vp
	return vp.get_texture()

static func load_mip_texture(path: String) -> Texture2D:
	if _mip_textures.has(path):
		return _mip_textures[path]
	var tex: Texture2D = load(path)
	if tex != null:
		var img := tex.get_image()
		if img != null and not img.is_empty():
			if img.is_compressed():
				img.decompress()
			if not img.has_mipmaps():
				img.generate_mipmaps()
			tex = ImageTexture.create_from_image(img)
	_mip_textures[path] = tex
	return tex

static func setup_cnc4_surface(mat: ShaderMaterial, part: Dictionary, folder: String, house_col: Color, is_small := false) -> void:
	mat.shader = CNC4_SHADER
	mat.set_shader_parameter("environment_map", GDI_ENV_CUBE)
	mat.set_shader_parameter("scroll_map", load_mip_texture("res://assets/cnc4/gdi/GDI_Scroll.png"))
	mat.set_shader_parameter("occluded_light", preload("res://scripts/units/ra3_lighting.gd").source.occluded_luminance_scale)
	var consts: Dictionary = part.get("native_material", {}).get("constants", {})
	mat.set_shader_parameter("alpha_test", bool(consts.get("AlphaTestEnable", false)))
	var em_arr = consts.get("EnvMult", [1.0])
	var em_val := float(em_arr[0]) if (em_arr is Array and not em_arr.is_empty()) else float(em_arr)
	mat.set_shader_parameter("env_mult", maxf(0.5, em_val))
	mat.set_shader_parameter("bloom_intensity", 1.75 if is_small else 1.50)
	var directions := PackedVector3Array()
	var colors := PackedVector3Array()
	var ambient := Vector3.ZERO
	var lighting = preload("res://scripts/units/ra3_lighting.gd").source
	for row: Dictionary in lighting.lights:
		var ray: Array = row.LightPos
		directions.append(-Vector3(float(ray[0]), float(ray[2]), -float(ray[1])).normalized())
		colors.append(Vector3(float(row.Diffuse[0]), float(row.Diffuse[1]), float(row.Diffuse[2])))
		ambient += Vector3(float(row.Ambient[0]), float(row.Ambient[1]), float(row.Ambient[2]))
	mat.set_shader_parameter("light_directions", directions)
	mat.set_shader_parameter("light_colors", colors)
	mat.set_shader_parameter("ambient_light", ambient)
	mat.set_shader_parameter("world_to_map", Basis(Vector3.UP, -Iso.eff_angle()))
	var pmat: Dictionary = part.get("material", {})
	mat.set_shader_parameter("has_normal_map", pmat.has("NormalMap"))
	mat.set_shader_parameter("has_surface_map", pmat.has("SpecMap"))
	for pair in [["DiffuseTexture", "diffuse_map"], ["NormalMap", "normal_map"], ["SpecMap", "surface_map"]]:
		if pmat.has(pair[0]):
			mat.set_shader_parameter(pair[1], load_mip_texture(folder + str(pmat[pair[0]])))
	mat.set_shader_parameter("house_color", house_col)
	mat.set_shader_parameter("is_tread", "TREAD" in str(part.get("name", "")).to_upper())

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
var _anim_accum := 0.0
var _clip_time := 0.0
var _flow_time := 0.0
var _clip_name := ""
var _turret_angle := -PI * 0.25
var _has_aimed := false
var _last_color := Color.TRANSPARENT
var _material_map_angle := INF
var _world_angle := -PI * 0.25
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
var _blend_pos: Dictionary = {}
var _blend_rot: Dictionary = {}
var _blend_t := 0.0
var _blend_dur := 0.0
var _pose_valid := false
var _dmg_tex: Texture2D = null
var _orig_diffuse: Array[Texture2D] = []
var _dmg_active := false
var _detached := false

static func attach(building: Building, play_deploy := false) -> Cnc4BuildingModel:
	if DisplayServer.get_name() == "headless" or not building.data.has("cnc4_model"):
		return null
	var model := Cnc4BuildingModel.new()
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
		var skin_doc: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(skin_path))
		var anim_doc: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(anim_path)) if FileAccess.file_exists(anim_path) else {}
		resources[folder] = {"skin": skin_doc, "clips": anim_doc, "meshes": []}
	source = resources[folder].skin
	clips = resources[folder].clips

	viewport = SubViewport.new()
	viewport.size = RESOLUTION
	viewport.transparent_bg = true
	viewport.own_world_3d = true
	viewport.msaa_3d = Viewport.MSAA_4X
	viewport.render_target_update_mode = SubViewport.UPDATE_ONCE
	add_child(viewport)

	var world := Node3D.new()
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
		if bname in ["TURRET", "B_TURRET", "BONE_TURRET", "T2_TURRET", "T2_TURRET02", "T3_CANNONBULK", "TURRET01", "TURRET02"]:
			turret_bones.append(i)
		if bname.begins_with("FX_WEAPON") or bname.begins_with("FXMG") or bname.begins_with("FXCANNON") or bname.begins_with("FXTURRETTOP") or bname.begins_with("FXTURRETBOTTOM"):
			muzzle_bones.append(i)
		elif bname.begins_with("FX_MUZZLE"):
			exhaust_bones.append(i)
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
			uv2.fill(Vector2.ZERO)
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
		setup_cnc4_surface(mat, part, folder, actor._col, false)
		materials.append(mat)
		_orig_diffuse.append(mat.get_shader_parameter("diffuse_map") as Texture2D)

		var instance := MeshInstance3D.new()
		instance.mesh = cache[i]
		instance.material_override = mat
		hull.add_child(instance)
		instance.skin = native_skin
		instance.skeleton = instance.get_path_to(rig)

	fire_light = OmniLight3D.new()
	fire_light.omni_range = 140.0
	fire_light.light_color = Color(1.0, 0.78, 0.38)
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

	if float(actor.data.get("cnc4_shield_max", 0.0)) > 0.0:
		_attach_shield_dome()

	surface_lighting = preload("res://scripts/units/ra3_lighting.gd").install(world)
	if surface_lighting != null and not surface_lighting.lights.is_empty():
		var sun: DirectionalLight3D = surface_lighting.lights[0]
		sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
		sun.directional_shadow_max_distance = 260.0
		sun.shadow_bias = 0.025
		sun.shadow_normal_bias = 0.5
		sun.shadow_enabled = true
	camera = Camera3D.new()
	world.add_child(camera)
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = frame_size.y / 1.5
	camera.position = Vector3(0, 62, 92)
	camera.rotation_degrees.x = -30

	var dmg_name := str(source.get("damage_texture", ""))
	if not dmg_name.is_empty():
		_dmg_tex = load_mip_texture(folder + dmg_name)
	_sync_ground_clip()
	if play_deploy and (clips.has("UT1") or clips.has("BLDA")):
		trigger_buildup()
	_sample(0.0)
	sync_pose(true)

func _is_crawler() -> bool:
	return actor != null and actor.building_id in ["C4GDI_CRAWLER", "C4GDI_CRAWLER_DEF", "C4GDI_CRAWLER_SUP"]

func _attach_shield_dome() -> void:
	var shield_json := "res://assets/cnc4/gdi/fx3d/crawler_def_shield.json"
	if not FileAccess.file_exists(shield_json):
		return
	if _shield_mesh == null:
		var doc: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(shield_json))
		var pieces: Array = doc.get("pieces", [])
		if pieces.is_empty():
			return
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
	shield_mat = ShaderMaterial.new()
	shield_mat.shader = CNC4_SHIELD_SHADER
	shield_mat.set_shader_parameter("env_tex", load_mip_texture("res://assets/cnc4/gdi/fx3d/FXAbaloneEnv3.png"))
	shield_mat.set_shader_parameter("shield_tex", load_mip_texture("res://assets/cnc4/gdi/fx3d/FXShieldBlue.png"))
	shield_mat.set_shader_parameter("tint", Color(0.32, 0.78, 1.0, 1.0))
	shield_mat.set_shader_parameter("ground_clip_y", -0.5)
	shield_mesh_node = MeshInstance3D.new()
	shield_mesh_node.mesh = _shield_mesh
	shield_mesh_node.material_override = shield_mat
	shield_mesh_node.scale = Vector3(0.38, 0.34, 0.38)
	shield_mesh_node.position = Vector3(0.0, 14.0, 0.0)
	shield_mesh_node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	hull.add_child(shield_mesh_node)

func is_transitioning() -> bool:
	return _drop_left > 0.0 or _buildup_left > 0.0 or _repack_left > 0.0

func _deploy_clip_name() -> String:
	# EA XML: Crawlers play GSX_Crawler*_UT1 on vehicle->structure deploy; turrets play BLDA.
	if _is_crawler() and clips.has("UT1"):
		return "UT1"
	return "BLDA" if clips.has("BLDA") else ""

func _ea_unpack_duration(dc: String) -> float:
	# EA GlobalDefines.xml & GDIStructureC/D.xml exact UnpackTime values
	if actor != null:
		match actor.building_id:
			"C4GDI_GUARDIAN": return 1.50
			"C4GDI_MISSILE": return 1.00
			"C4GDI_CRAWLER", "C4GDI_CRAWLER_DEF": return 2.00
			"C4GDI_CRAWLER_SUP": return 1.50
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

func _sync_ground_clip() -> void:
	var clip_y := -9999.0
	if _is_crawler():
		# Unpacking/repacking clips walls rising from Z=-40.6 cleanly at ground plane;
		# Idle keeps feet down to Y=-10.2 intact while hiding un-upgraded T2/T3 parts buried at Y=-32..-50.
		if _drop_left <= 0.0 and (_buildup_left > 0.0 or _repack_left > 0.0 or (actor != null and actor.under_construction)):
			clip_y = -0.5
		else:
			clip_y = -13.0
	else:
		if _buildup_left > 0.0 or _repack_left > 0.0 or (actor != null and actor.under_construction):
			clip_y = -0.5
	_set_ground_clip_value(clip_y)

func trigger_orbital_drop(crawler_class := "offense") -> float:
	var dc := _deploy_clip_name()
	_drop_class = crawler_class
	_drop_duration = 0.55
	_drop_left = _drop_duration
	_buildup_duration = _ea_unpack_duration(dc) if not dc.is_empty() else 1.5
	_buildup_left = _buildup_duration
	_repack_left = 0.0
	_door_left = 0.0
	_door_stage = 0
	_clip_name = ""
	_sync_ground_clip()
	if not dc.is_empty():
		_switch_clip(dc, 0.0)
	_sample(0.0)
	sync_pose()
	if viewport != null:
		viewport.render_target_update_mode = SubViewport.UPDATE_ONCE
	return _drop_duration + _buildup_duration

func trigger_buildup() -> void:
	var dc := _deploy_clip_name()
	if not dc.is_empty():
		_drop_left = 0.0
		_repack_left = 0.0
		_door_left = 0.0
		_door_stage = 0
		# When placed as an active construction site (under_construction == true),
		# drive BLDA/UT1 strictly from actor.build_elapsed / build_total to prevent double-playing.
		if actor != null and actor.under_construction:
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
			viewport.render_target_update_mode = SubViewport.UPDATE_ONCE

func trigger_repack() -> float:
	# EA XML GDICrawler*Structure -> Vehicle: CRAWLER_TRANSITION_1 plays GSX_Crawler*_UT1 ONCE_BACKWARDS
	var dc := _deploy_clip_name()
	if dc.is_empty():
		return 0.0
	_drop_left = 0.0
	_repack_duration = 1.15 if actor != null and actor.building_id == "C4GDI_CRAWLER_SUP" else 1.45
	_repack_left = _repack_duration
	_buildup_left = 0.0
	_door_left = 0.0
	_door_stage = 0
	_clip_name = ""
	_sync_ground_clip()
	_switch_clip(dc, 0.0)
	_sample(0.0)
	sync_pose()
	if viewport != null:
		viewport.render_target_update_mode = SubViewport.UPDATE_ONCE
	return _repack_duration

func trigger_fire() -> void:
	if is_instance_valid(actor.attack_target):
		var target_pos: Vector2 = actor.attack_target.global_position
		_turret_angle = (target_pos - actor.global_position).angle()
		_has_aimed = true
	if clips.has("ATKA"):
		var cd: Dictionary = clips["ATKA"]
		_attack_duration = maxf(0.45, float(cd.get("frames", 31)) / maxf(1.0, float(cd.get("fps", 30.0))))
		_attack_left = _attack_duration
		_switch_clip("ATKA", 0.08)
	else:
		_attack_duration = 0.45
		_attack_left = _attack_duration
	_sample(0.0)
	sync_pose()
	if viewport != null:
		viewport.render_target_update_mode = SubViewport.UPDATE_ONCE

func trigger_door_open(pre_open := false) -> void:
	# EA XML GDICrawler*Structure 3-stage hangar door cycle:
	#   stage 1: DOOR_1_OPENING       (T1_BLDA forward, accelerated to ~1.35s for crisp readability)
	#   stage 2: DOOR_1_WAITING_OPEN  (UT1_DOPN hold open while unit exits)
	#   stage 3: DOOR_1_CLOSING       (T1_BLDA reverse back to closed -> IDLA)
	if _drop_left > 0.0 or _repack_left > 0.0 or _buildup_left > 0.0:
		return
	if pre_open and _door_stage in [1, 2]:
		return
	if not pre_open and _door_stage == 2:
		_door_left = maxf(_door_left, 0.90)
		return
	if clips.has("BLDA"):
		var cd1: Dictionary = clips["BLDA"]
		var raw_dur := maxf(0.6, float(cd1.get("frames", 67)) / maxf(1.0, float(cd1.get("fps", 30.0))))
		var target_dur := clampf(raw_dur, 0.9, 1.5)
		_door_speed = raw_dur / target_dur
		_door_stage = 1
		_door_left = target_dur
		_clip_name = ""
		_switch_clip("BLDA", 0.16)
		_sample(0.0)
		sync_pose()
		if viewport != null:
			viewport.render_target_update_mode = SubViewport.UPDATE_ONCE
	elif clips.has("UT1_DOPN"):
		_door_speed = 1.0
		_door_stage = 2
		_door_left = 1.0
		_switch_clip("UT1_DOPN", 0.18)

func _switch_clip(next: String, blend_dur := 0.35) -> void:
	if next == _clip_name:
		return
	if _pose_valid and rig != null and blend_dur > 0.0:
		_blend_pos.clear()
		_blend_rot.clear()
		for i in rig.get_bone_count():
			_blend_pos[i] = rig.get_bone_pose_position(i)
			_blend_rot[i] = rig.get_bone_pose_rotation(i)
		_blend_t = 0.0
		_blend_dur = blend_dur
	_clip_name = next
	_clip_time = 0.0

func muzzle_world() -> Vector2:
	if rig == null or muzzle_bones.is_empty():
		return actor.global_position + Vector2(0, -actor.radius * 0.35)
	sync_pose()
	var b := muzzle_bones[_muzzle_cursor % muzzle_bones.size()]
	_muzzle_cursor = (_muzzle_cursor + 1) % muzzle_bones.size()
	var pt := rig.get_bone_global_pose(b).origin
	return actor.global_position + RA2Art.art_dir(draw_rect.position + project(hull.transform * pt))

func exhaust_world() -> Vector2:
	if rig == null or exhaust_bones.is_empty():
		return Vector2.INF
	sync_pose()
	var idx := (_muzzle_cursor - 1 + exhaust_bones.size()) % exhaust_bones.size()
	var pt := rig.get_bone_global_pose(exhaust_bones[idx]).origin
	return actor.global_position + RA2Art.art_dir(draw_rect.position + project(hull.transform * pt))

func project(point: Vector3) -> Vector2:
	return frame_size * 0.5 + Vector2(point.x, point.z * 0.5 - (point.y - 8.0) * sqrt(0.75)) * 1.5

func sync_pose(force := false) -> void:
	if hull == null:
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
			viewport.render_target_update_mode = SubViewport.UPDATE_ONCE
	hull.rotation.y = Iso.eff_angle() - _world_angle
	draw_rect = Rect2((-project(Vector3.ZERO) + Vector2(0, actor.radius * 0.35)).round(), frame_size)

func _update_resolution(on_screen: bool) -> void:
	if viewport == null or not is_instance_valid(actor):
		return
	var pixels := RESOLUTION.x
	if on_screen:
		var density := preload("res://scripts/units/ra3_fx_resolution.gd").pixel_density(actor)
		pixels = clampi(ceili(frame_size.x * density * 2.0 / 128.0) * 128, RESOLUTION.x, 1024)
	var target_size := Vector2i(pixels, pixels)
	if viewport.size != target_size:
		viewport.size = target_size
		viewport.render_target_update_mode = SubViewport.UPDATE_ONCE

func set_damaged(damaged: bool) -> void:
	if _dmg_active == damaged:
		return
	_dmg_active = damaged
	for i in materials.size():
		var m: ShaderMaterial = materials[i]
		if damaged and _dmg_tex != null:
			m.set_shader_parameter("diffuse_map", _dmg_tex)
		elif not damaged and i < _orig_diffuse.size() and _orig_diffuse[i] != null:
			m.set_shader_parameter("diffuse_map", _orig_diffuse[i])
	if viewport != null:
		viewport.render_target_update_mode = SubViewport.UPDATE_ONCE

func sample_collapse(shake: Vector3, sink: float, tilt: float) -> void:
	if hull == null:
		return
	hull.position = Vector3(shake.x, -sink + shake.y, shake.z)
	hull.rotation.x = tilt
	hull.rotation.z = tilt * 0.65
	if fire_light != null:
		fire_light.visible = false
	if viewport != null:
		viewport.render_target_update_mode = SubViewport.UPDATE_ONCE

func _process(delta: float) -> void:
	if _detached:
		return
	if not is_instance_valid(actor) or viewport == null:
		return
	if not actor.is_visible_in_tree():
		_update_resolution(false)
		viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
		return
	_anim_accum += delta
	if _anim_accum < 1.0 / 30.0:
		return
	_update_resolution(true)
	if not get_tree().paused:
		var step := _anim_accum
		var producing := actor.is_cnc4_producing() if actor.has_method("is_cnc4_producing") else false
		_clip_time += step
		_flow_time += step * (2.2 if (producing or _buildup_left > 0.0 or actor.under_construction) else 1.0)
		if _drop_left > 0.0:
			_drop_left = maxf(0.0, _drop_left - step)
			if _drop_left <= 0.0:
				Cnc4GdiFx.spawn_crawler_land_fx(actor.global_position, _drop_class)
				Ra2Sfx.play_voice(actor.data, "deploy", actor.global_position, 150)
				_sync_ground_clip()
		elif _buildup_left > 0.0:
			_buildup_left = maxf(0.0, _buildup_left - step)
			Cnc4GdiFx.tick_unpack_dust(actor, actor.global_position, actor.radius, step, _is_crawler())
		if _repack_left > 0.0:
			_repack_left = maxf(0.0, _repack_left - step)
			Cnc4GdiFx.tick_unpack_dust(actor, actor.global_position, actor.radius, step, _is_crawler())
		elif actor.under_construction:
			Cnc4GdiFx.tick_unpack_dust(actor, actor.global_position, actor.radius, step, _is_crawler())
		if _attack_left > 0.0:
			_attack_left = maxf(0.0, _attack_left - step)
		if _door_left > 0.0:
			_door_left = maxf(0.0, _door_left - step)
			if _door_left <= 0.0:
				if _door_stage == 1:
					# EA XML DOOR_1_OPENING (T1_BLDA) -> DOOR_1_WAITING_OPEN (UT1_DOPN hold open)
					_door_stage = 2
					_door_left = 1.15
					_switch_clip("UT1_DOPN" if clips.has("UT1_DOPN") else "BLDA", 0.16)
				else:
					# EA XML DOOR_1_CLOSING: smoothly blend from UT1_DOPN (doors open) back into IDLA (doors closed)
					# Avoids reversing T1_BLDA whose leaf bone already closed in the 2nd half of the clip.
					_door_stage = 0
					_door_speed = 1.0
		_sync_ground_clip()
		if build_light != null:
			var show_build_glow := _drop_left > 0.0 or _buildup_left > 0.0 or actor.under_construction or producing
			build_light.visible = show_build_glow
			if show_build_glow:
				if _drop_left > 0.0:
					build_light.light_color = Color(1.0, 0.72, 0.32)
					build_light.light_energy = 5.2
					build_light.position = Vector3(0.0, 4.0, 0.0)
				else:
					build_light.light_color = Color(0.35, 0.84, 1.0)
					build_light.light_energy = 2.6 + 1.4 * sin(_flow_time * 7.5)
					build_light.position = Vector3(0.0, 26.0, 0.0)
			else:
				build_light.light_energy = 0.0
		if producing and _drop_left <= 0.0 and _buildup_left <= 0.0 and _repack_left <= 0.0 and _is_crawler():
			Cnc4GdiFx.tick_crawler_build_fx(actor, actor.global_position, actor.radius, step)
		if is_instance_valid(actor.attack_target):
			var target_pos: Vector2 = actor.attack_target.global_position
			var desired: float = (target_pos - actor.global_position).angle()
			_turret_angle = lerp_angle(_turret_angle, desired, minf(1.0, step * 10.0)) if _has_aimed else desired
			_has_aimed = true
		var hp_frac := clampf(actor.hp / maxf(1.0, actor.max_hp), 0.0, 1.0)
		if not actor.under_construction and hp_frac <= 0.50:
			set_damaged(true)
			Cnc4GdiFx.tick_damage_fx(actor, actor.global_position, actor.radius, hp_frac, step, 0.0)
			if dmg_light != null:
				dmg_light.visible = true
				dmg_light.light_energy = (2.2 + 1.8 * (1.0 - hp_frac * 2.0)) * (0.75 + 0.25 * sin(_flow_time * 18.0))
		else:
			if hp_frac > 0.56 and _dmg_active:
				set_damaged(false)
			if dmg_light != null:
				dmg_light.visible = false
		_sample(step)
	_anim_accum = 0.0
	sync_pose()
	for mat in materials:
		mat.set_shader_parameter("flow_time", _flow_time)
	if shield_mesh_node != null and shield_mat != null:
		var sf := Cnc4GdiAbilities.shield_frac(actor)
		var show_sh := sf > 0.01 and _drop_left <= 0.0 and _buildup_left <= 0.0 and _repack_left <= 0.0 and not actor.under_construction
		shield_mesh_node.visible = show_sh
		if show_sh:
			var st_ab: Dictionary = actor.special.get("cnc4_ab", {})
			var hf := clampf(float(st_ab.get("shield_flash", 0.0)) / 0.35, 0.0, 1.0)
			shield_mat.set_shader_parameter("flow_time", _flow_time)
			shield_mat.set_shader_parameter("shield_alpha", lerpf(0.38, 0.78, sf))
			shield_mat.set_shader_parameter("hit_flash", hf)
	viewport.render_target_update_mode = SubViewport.UPDATE_ONCE
	actor.queue_redraw()

func _pick_clip() -> String:
	var dc := _deploy_clip_name()
	if (_drop_left > 0.0 or _repack_left > 0.0 or actor.under_construction or _buildup_left > 0.0) and not dc.is_empty():
		return dc
	if _attack_left > 0.0 and clips.has("ATKA"):
		return "ATKA"
	if _door_left > 0.0:
		if _door_stage == 1 and clips.has("BLDA"):
			return "BLDA"
		if clips.has("UT1_DOPN"):
			return "UT1_DOPN"
		if clips.has("BLDA"):
			return "BLDA"
	for k in ["IDLA", "AIDA", "BIDA", "UT1"]:
		if clips.has(k):
			return k
	return ""

func _sample(step := 0.0) -> void:
	if rig == null:
		return
	var next := _pick_clip()
	if next != _clip_name:
		var blend_s := 0.45 if (_clip_name == "UT1_DOPN" and next in ["IDLA", "AIDA"]) else 0.32
		_switch_clip(next, blend_s)
	rig.reset_bone_poses()
	if clips.has(_clip_name):
		var clip_data: Dictionary = clips[_clip_name]
		var total_frames := float(clip_data.get("frames", 1))
		var fps := float(clip_data.get("fps", 30.0))
		var max_f := maxf(0.0, total_frames - 1.0)
		var frame := fposmod(_clip_time * fps, maxf(1.0, total_frames))
		var dc := _deploy_clip_name()
		if _drop_left > 0.0 and _clip_name == dc:
			# Hold folded frame 0 while descending from orbit before touching down into UT1 unpack
			frame = 0.0
		elif _repack_left > 0.0 and _clip_name == dc:
			# Reverse fold-up (UT1 ONCE_BACKWARDS: expanded -> folded)
			var progress := clampf(1.0 - _repack_left / maxf(0.05, _repack_duration), 0.0, 1.0)
			frame = maxf(0.0, max_f * (1.0 - progress))
		elif _buildup_left > 0.0 and _clip_name == dc:
			# EA XML UnpackTime-stretched buildup (Guardian 1.5s, Missile 1.0s, Crawlers UT1 1.5-2.0s)
			var bprog := clampf(1.0 - _buildup_left / maxf(0.05, _buildup_duration), 0.0, 1.0)
			frame = max_f * bprog
		elif actor.under_construction and _clip_name == dc:
			var cprog := clampf(actor.build_elapsed / maxf(0.05, actor.build_total), 0.0, 1.0)
			frame = max_f * cprog
		elif _door_left > 0.0 and _door_stage == 1 and _clip_name == "BLDA":
			frame = minf(_clip_time * fps * _door_speed, max_f)
		elif _clip_name in ["BLDA", "UT1", "ATKA", "UT1_DOPN"]:
			frame = minf(_clip_time * fps, max_f)
		_sample_channels(clip_data, frame)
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
	_pose_valid = true
	# Apply horizontal turret tracking around world-up (skip during deploy rise so deploy spin plays cleanly)
	if not (_clip_name in ["BLDA", "UT1"]) and (_has_aimed or not (actor.building_id in ["C4GDI_CRAWLER", "C4GDI_CRAWLER_DEF", "C4GDI_CRAWLER_SUP"])):
		rig.force_update_all_bone_transforms()
		var yaw := _world_angle - _turret_angle
		for b in turret_bones:
			var parent_idx := rig.get_bone_parent(b)
			var parent_rot := rig.get_bone_global_pose(parent_idx).basis.get_rotation_quaternion() if parent_idx >= 0 else Quaternion.IDENTITY
			var local_up := (parent_rot.inverse() * Vector3.UP).normalized()
			rig.set_bone_pose_rotation(b, (Quaternion(local_up, yaw) * rig.get_bone_pose_rotation(b)).normalized())
	# Procedural launch recoil kick for turrets without an ATKA clip (Missile Turret pitch kick + Defense Crawler cannon barrel recoil)
	if _attack_left > 0.0 and not clips.has("ATKA"):
		var phase := clampf(1.0 - _attack_left / maxf(0.05, _attack_duration), 0.0, 1.0)
		var kick := sin(phase * PI) * (1.0 - phase * 0.5)
		if bone_indices.has("PITCH"):
			var p_idx: int = bone_indices["PITCH"]
			rig.set_bone_pose_rotation(p_idx, (rig.get_bone_pose_rotation(p_idx) * Quaternion(Vector3.BACK, kick * 0.14)).normalized())
		if actor.building_id == "C4GDI_CRAWLER_DEF":
			for ck in ["CANNON01", "CANNON02", "CANNON03", "CANNON04"]:
				if bone_indices.has(ck):
					var ci: int = bone_indices[ck]
					rig.set_bone_pose_position(ci, rig.get_bone_pose_position(ci) + rests[ci].basis * Vector3(-kick * 5.2, 0.0, 0.0))
	rig.force_update_all_bone_transforms()
	if fire_light != null:
		var flash_window := maxf(0.0, _attack_duration - 0.18)
		if _attack_left > flash_window:
			fire_light.visible = true
			fire_light.light_energy = 4.5 * ((_attack_left - flash_window) / 0.18)
			var mb := muzzle_bones[0] if not muzzle_bones.is_empty() else 0
			fire_light.position = rig.get_bone_global_pose(mb).origin + Vector3.UP * 8.0
		else:
			fire_light.visible = false
			fire_light.light_energy = 0.0

func _sample_channels(clip_data: Dictionary, frame: float) -> void:
	var pos_offsets: Dictionary = {}
	for ch: Dictionary in clip_data.channels:
		if str(ch.type) == "Visibility":
			continue
		var b := int(ch.bone)
		if b < 0 or b >= rests.size():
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
			rig.set_bone_pose_rotation(b, (rests[b].basis.get_rotation_quaternion() * Quaternion(q.x, q.z, -q.y, q.w)).normalized())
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
		rig.set_bone_pose_position(bi, rests[bi].origin + rests[bi].basis * (pos_offsets[b_key] as Vector3))

func draw_on() -> void:
	if viewport == null:
		return
	sync_pose()
	var drop_frac := clampf(_drop_left / maxf(0.05, _drop_duration), 0.0, 1.0)
	var drop_ease := drop_frac * drop_frac
	var drop_lift := drop_ease * 240.0
	var sr := actor.radius * lerpf(1.15, 0.52, drop_ease)
	var shadow_a := lerpf(0.34, 0.14, drop_ease)
	actor.draw_colored_polygon(Iso.ell(Vector2(0, actor.radius * 0.32), sr, sr), Color(0.0, 0.0, 0.0, shadow_a))
	var tint := Color(1, 1, 1, 0.86) if actor.under_construction else Color.WHITE
	var tex := viewport.get_texture()
	var rect := Rect2(draw_rect.position + Vector2(0.0, -drop_lift), draw_rect.size)
	preload("res://scripts/ui/unit_selection_outline.gd").capture(actor, tex, rect, Rect2(Vector2.ZERO, viewport.size), tint.a)
	actor.draw_texture_rect(tex, rect, false, tint)
