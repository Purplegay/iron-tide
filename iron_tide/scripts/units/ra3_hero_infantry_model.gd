class_name Ra3HeroInfantryModel
extends Node
## Real-time 3D SubViewport PBR renderer for RA3-based Hero Infantry:
##   - sparkcore (燃芯 / TERROR)
##   - sentinel  (守望者 / E1)
##   - ember     (炉火 / E2)
##   - tanya     (谭雅 / TANY)
##   - boris     (鲍里斯 / BORIS)
## Renders native RA3 skeletal animations + 1024px full-body PBR UV maps (Diffuse + Normal + SPM)
## + custom beveled, UV-textured, normal-mapped 3D bone-attached gear meshes (zero flat primitive blocks).

const GEAR_PATCHES := ["sentinel_wing_frames", "ember_twin_furnaces", "boris_radio_pack", "sparkcore_pack_armor", "tanya_cyber_pauldrons"]
const INFANTRY_SHADER := preload("res://shaders/ra3_hero_infantry.gdshader")
const ENV_DEFAULT := preload("res://assets/ra3/EVDefault.dds")
const Density := preload("res://scripts/units/ra3_fx_resolution.gd")
const Lighting := preload("res://scripts/units/ra3_lighting.gd")
const Outline := preload("res://scripts/ui/unit_selection_outline.gd")

const MIN_RESOLUTION := 384
const MAX_RESOLUTION := 1024
const DEFAULT_FRAME_SIZE := Vector2(52.0, 52.0)
const DEFAULT_CAMERA_SIZE := 34.0

static var _cache: Dictionary = {}

var hero_key := "sparkcore"
var folder := "res://assets/ra3/heroes/sparkcore/"
var actor: Node2D
var viewport: SubViewport
var camera: Camera3D
var hull: Node3D
var rig: Skeleton3D
var native_skin: Skin
var rests: Array[Transform3D] = []
var bone_indices: Dictionary = {}
var materials: Array[ShaderMaterial] = []
var gear_materials: Array[ShaderMaterial] = []
var emissive_gear_mats: Array[ShaderMaterial] = []
var conditional_gear: Dictionary = {}
var source: Dictionary = {}
var clips: Dictionary = {}
var render_cfg: Dictionary = {}

var clip_name := "idle"
var clip_time := 0.0
var _anim_accum := 0.0
var _clock := 0.0
var _last_yaw := INF
var _last_map_angle := INF
var _last_color := Color.TRANSPARENT
var _suspended := true
var _render_needed := true
var _was_prone := false
var _transition_clip := ""
var _transition_time := 0.0
var frame_size := DEFAULT_FRAME_SIZE
var draw_rect := Rect2(-26.0, -37.5, 52.0, 52.0)


static func attach(unit: Node2D, key: String = "sparkcore") -> Ra3HeroInfantryModel:
	if DisplayServer.get_name() == "headless":
		return null
	var existing := unit.get_node_or_null("Ra3HeroInfantryModel")
	if existing != null and existing is Ra3HeroInfantryModel:
		if existing.hero_key == key:
			return existing
		existing.queue_free()
	var model := Ra3HeroInfantryModel.new()
	model.name = "Ra3HeroInfantryModel"
	model.hero_key = key
	model.folder = "res://assets/ra3/heroes/" + key + "/"
	model.actor = unit
	unit.add_child(model)
	model._build()
	return model


static func _build_array_mesh(part: Dictionary, skinned: bool) -> ArrayMesh:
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
	var flip_winding: bool = bool(part.get("flip_winding", skinned))
	for j in range(0, part.indices.size(), 3):
		if flip_winding:
			indices.append_array([int(part.indices[j]), int(part.indices[j + 2]), int(part.indices[j + 1])])
		else:
			indices.append_array([int(part.indices[j]), int(part.indices[j + 1]), int(part.indices[j + 2])])
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_TEX_UV] = uv
	arrays[Mesh.ARRAY_INDEX] = indices
	if skinned:
		arrays[Mesh.ARRAY_BONES] = PackedInt32Array(part.bones)
		arrays[Mesh.ARRAY_WEIGHTS] = PackedFloat32Array(part.weights)
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	var st := SurfaceTool.new()
	st.create_from(mesh, 0)
	st.generate_tangents()
	return st.commit()


static func _load_resources(path_dir: String) -> Dictionary:
	if _cache.has(path_dir):
		return _cache[path_dir]
	var skin_dict: Dictionary = AssetIO.load_json(path_dir + "skin.json", {})
	var anim_dict: Dictionary = AssetIO.load_json(path_dir + "animations.json", {})
	var meshes: Array[ArrayMesh] = []
	for part: Dictionary in skin_dict.meshes:
		meshes.append(_build_array_mesh(part, true))
	var gear_list: Array = []
	var gear_path := path_dir + "gear.json"
	if FileAccess.file_exists(gear_path):
		var gear_data = JSON.parse_string(FileAccess.get_file_as_string(gear_path))
		if gear_data is Array:
			for g: Dictionary in gear_data:
				gear_list.append({
					"spec": g,
					"mesh": _build_array_mesh(g, false),
				})
	var entry := {"skin": skin_dict, "clips": anim_dict, "meshes": meshes, "gear": gear_list}
	_cache[path_dir] = entry
	return entry


static func _setup_pbr_material(path_dir: String, mat_def: Dictionary, house_col: Color, rim_col: Vector3) -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = INFANTRY_SHADER
	mat.set_shader_parameter("environment_map", ENV_DEFAULT)
	var diff_name := str(mat_def.get("DiffuseTexture", ""))
	if not diff_name.is_empty():
		mat.set_shader_parameter("diffuse_map", load(path_dir + diff_name))
	var nrm_name := str(mat_def.get("NormalMap", ""))
	if not nrm_name.is_empty() and ResourceLoader.exists(path_dir + nrm_name):
		mat.set_shader_parameter("normal_map", load(path_dir + nrm_name))
		mat.set_shader_parameter("has_normal_map", true)
		mat.set_shader_parameter("normal_strength", float(mat_def.get("normal_strength", 1.15)))
	else:
		mat.set_shader_parameter("has_normal_map", false)
	var spm_name := str(mat_def.get("SpecMap", ""))
	if not spm_name.is_empty() and ResourceLoader.exists(path_dir + spm_name):
		mat.set_shader_parameter("spm_map", load(path_dir + spm_name))
		mat.set_shader_parameter("has_spm_map", true)
	else:
		mat.set_shader_parameter("has_spm_map", false)
	mat.set_shader_parameter("emissive_boost", float(mat_def.get("emissive_boost", 2.2)))
	var et: Array = mat_def.get("emissive_tint", [1.0, 1.0, 1.0])
	mat.set_shader_parameter("emissive_tint", Color(float(et[0]), float(et[1]), float(et[2]), 1.0))
	mat.set_shader_parameter("team_blend", float(mat_def.get("team_blend", 0.88)))
	mat.set_shader_parameter("rim_boost", float(mat_def.get("rim_boost", 0.24)))
	mat.set_shader_parameter("rim_color", rim_col)
	mat.set_shader_parameter("house_color", house_col)
	mat.set_shader_parameter("occluded_light", 0.22)
	mat.set_shader_parameter("skin_sss", float(mat_def.get("skin_sss", 0.0)))
	var directions := PackedVector3Array()
	var colors := PackedVector3Array()
	var ambient := Vector3.ZERO
	for row: Dictionary in Lighting.source.lights:
		var ray: Array = row.LightPos
		directions.append(-Vector3(ray[0], ray[2], -ray[1]).normalized())
		colors.append(Vector3(row.Diffuse[0], row.Diffuse[1], row.Diffuse[2]))
		ambient += Vector3(row.Ambient[0], row.Ambient[1], row.Ambient[2])
	mat.set_shader_parameter("ambient_light", ambient)
	mat.set_shader_parameter("light_directions", directions)
	mat.set_shader_parameter("light_colors", colors)
	mat.set_shader_parameter("world_to_map", Basis(Vector3.UP, -Iso.eff_angle()))
	return mat


static func _setup_holo_material(path_dir: String, mat_def: Dictionary) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	var diff_name := str(mat_def.get("DiffuseTexture", ""))
	if not diff_name.is_empty() and ResourceLoader.exists(path_dir + diff_name):
		var tex: Texture2D = load(path_dir + diff_name)
		m.albedo_texture = tex
		m.emission_texture = tex
	var col_arr: Array = mat_def.get("albedo", [1.0, 1.0, 1.0, 0.72])
	m.albedo_color = Color(float(col_arr[0]), float(col_arr[1]), float(col_arr[2]), float(col_arr[3]))
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.emission_enabled = true
	var em_arr: Array = mat_def.get("emissive_tint", [col_arr[0], col_arr[1], col_arr[2]])
	m.emission = Color(float(em_arr[0]), float(em_arr[1]), float(em_arr[2]))
	m.emission_energy_multiplier = float(mat_def.get("emissive_boost", 1.8))
	return m


func _build() -> void:
	var res := _load_resources(folder)
	source = res.skin
	clips = res.clips
	render_cfg = source.get("render", {})

	var fs_arr: Array = render_cfg.get("frame_size", [DEFAULT_FRAME_SIZE.x, DEFAULT_FRAME_SIZE.y])
	frame_size = Vector2(float(fs_arr[0]), float(fs_arr[1]))
	var cam_size := float(render_cfg.get("camera_size", DEFAULT_CAMERA_SIZE))
	var cam_target_y := float(render_cfg.get("camera_target_y", 9.6))
	var draw_y_ratio := float(render_cfg.get("draw_y_ratio", 0.72))
	var rim_arr: Array = render_cfg.get("rim_color", [0.95, 0.76, 0.52])
	var rim_vec := Vector3(float(rim_arr[0]), float(rim_arr[1]), float(rim_arr[2]))

	viewport = SubViewport.new()
	viewport.size = Vector2i(MIN_RESOLUTION, MIN_RESOLUTION)
	viewport.transparent_bg = true
	viewport.own_world_3d = true
	viewport.msaa_3d = Viewport.MSAA_4X
	viewport.positional_shadow_atlas_size = 0
	viewport.render_target_update_mode = SubViewport.UPDATE_ONCE
	add_child(viewport)

	var world := Node3D.new()
	viewport.add_child(world)
	var light_rig := Lighting.install(world)
	if light_rig != null and "lights" in light_rig and light_rig.lights.size() > 0:
		var sun: DirectionalLight3D = light_rig.lights[0]
		sun.shadow_enabled = true
		sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
		sun.directional_shadow_max_distance = 140.0
		sun.shadow_bias = 0.04
		sun.shadow_normal_bias = 0.65
		sun.shadow_blur = 1.4
	hull = Node3D.new()
	world.add_child(hull)

	rig = Skeleton3D.new()
	rig.name = "HeroSkeleton"
	hull.add_child(rig)
	native_skin = Skin.new()
	var globals: Array[Transform3D] = []
	for i in source.bones.size():
		var b: Dictionary = source.bones[i]
		var bname := str(b.name)
		bone_indices[bname.to_upper()] = i
		var rest := Transform3D(Basis(Ra3BoneAnimation.quaternion(b.rotation)), Ra3BoneAnimation.vector(b.position))
		rests.append(rest)
		rig.add_bone(bname)
		rig.set_bone_parent(i, int(b.parent))
		rig.set_bone_rest(i, rest)
		var g_rest := globals[int(b.parent)] * rest if int(b.parent) >= 0 else rest
		globals.append(g_rest)
		native_skin.add_bind(i, g_rest.affine_inverse())
	rig.reset_bone_poses()

	var init_col: Color = actor._col if (actor != null and "_col" in actor) else Color(0.85, 0.20, 0.20)
	var cached_meshes: Array = res.meshes
	for i in source.meshes.size():
		var part: Dictionary = source.meshes[i]
		var mat := _setup_pbr_material(folder, part.material, init_col, rim_vec)
		materials.append(mat)
		var mi := MeshInstance3D.new()
		mi.mesh = cached_meshes[i]
		mi.material_override = mat
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		hull.add_child(mi)
		mi.skin = native_skin
		mi.skeleton = mi.get_path_to(rig)

	_attach_custom_gear(res.gear, init_col, rim_vec)

	camera = Camera3D.new()
	world.add_child(camera)
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = cam_size
	camera.position = Vector3(0.0, 58.0, 86.60254)
	camera.look_at(Vector3(0.0, cam_target_y, 0.0), Vector3.UP)

	draw_rect = Rect2(-frame_size.x * 0.5, -frame_size.y * draw_y_ratio, frame_size.x, frame_size.y)
	_sample_clip("idle", 0.0)
	_sync_hero_fx()
	sync_pose(true)


func _attach_custom_gear(gear_list: Array, init_col: Color, rim_vec: Vector3) -> void:
	if gear_list.is_empty():
		return
	var roots: Dictionary = {}
	for entry: Dictionary in gear_list:
		var spec: Dictionary = entry.spec
		var bkey := str(spec.get("bone", "SPINE1")).to_upper()
		var bidx := int(bone_indices.get(bkey, int(spec.get("bone_fallback", 3))))
		bidx = clampi(bidx, 0, maxi(0, rig.get_bone_count() - 1))
		var local_space := bool(spec.get("local_bone_space", false))
		var root_key := str(bidx) + ("_local" if local_space else "_world")
		var root: Node3D
		if roots.has(root_key):
			root = roots[root_key]
		else:
			var att := BoneAttachment3D.new()
			att.bone_idx = bidx
			rig.add_child(att)
			root = Node3D.new()
			if not local_space:
				# Counteract bone rest rotation so upright body gear uses intuitive world space (+X forward, +Y up, +Z right)
				root.transform = Transform3D(rig.get_bone_global_rest(bidx).basis.inverse(), Vector3.ZERO)
			att.add_child(root)
			roots[root_key] = root
		var mi := MeshInstance3D.new()
		mi.mesh = entry.mesh
		var mdef: Dictionary = spec.get("material", {})
		if bool(mdef.get("alpha_blend", false)):
			mi.material_override = _setup_holo_material(folder, mdef)
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		else:
			var smat := _setup_pbr_material(folder, mdef, init_col, rim_vec)
			materials.append(smat)
			var surface := HeroVehicle3DModel._load_armor_tex(hero_key + "_surface.res")
			if surface != null:
				smat.set_shader_parameter("gear_surface", surface)
				smat.set_shader_parameter("has_gear_surface", true)
			var patch := GEAR_PATCHES.find(str(spec.get("name", "")))
			if patch >= 0:
				var bounds := mi.mesh.get_aabb()
				smat.set_shader_parameter("patch_id", patch + 1)
				smat.set_shader_parameter("patch_center", bounds.get_center())
				smat.set_shader_parameter("patch_size", bounds.size.max(Vector3.ONE * 0.01))
			gear_materials.append(smat)
			if bool(spec.get("pulse_emissive", false)):
				emissive_gear_mats.append(smat)
			mi.material_override = smat
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		var pos_arr: Array = spec.get("position", [0.0, 0.0, 0.0])
		var rot_arr: Array = spec.get("rotation_deg", [0.0, 0.0, 0.0])
		var scl_arr: Array = spec.get("scale", [1.0, 1.0, 1.0])
		mi.position = Vector3(float(pos_arr[0]), float(pos_arr[1]), float(pos_arr[2]))
		mi.rotation_degrees = Vector3(float(rot_arr[0]), float(rot_arr[1]), float(rot_arr[2]))
		mi.scale = Vector3(float(scl_arr[0]), float(scl_arr[1]), float(scl_arr[2]))
		root.add_child(mi)
		var cond := str(spec.get("condition", ""))
		if not cond.is_empty():
			conditional_gear.get_or_add(cond, []).append(mi)


func _is_furnace_prone() -> bool:
	return hero_key == "ember" and actor != null and "special" in actor and actor.special.has("furnace_prone")


func _is_any_prone() -> bool:
	if actor == null:
		return false
	if _is_furnace_prone():
		return true
	if "special" in actor and actor.special.has("prone_left"):
		return true
	if actor.has_method("is_prone") and bool(actor.is_prone()):
		return true
	return false


func _is_firing() -> bool:
	if actor == null:
		return false
	var mf = actor.get("_muzzle_flash")
	if (mf is float or mf is int) and float(mf) > 0.0:
		return true
	var fat = actor.get("_fire_anim_time")
	if (fat is float or fat is int) and float(fat) >= 0.0:
		return true
	var cd = actor.get("_cd_timer")
	if (cd is float or cd is int) and float(cd) > 0.65:
		return true
	return false


func _choose_clip(adv: float = 0.0) -> String:
	if actor == null:
		return "idle"
	var prone_now := _is_any_prone()
	if bool(actor.get("_dead")):
		_transition_clip = ""
		if (prone_now or _was_prone) and clips.has("prone_die"):
			return "prone_die"
		return "die" if clips.has("die") else "idle"

	var firing := _is_firing()
	var vel: Vector2 = actor.get("velocity") if "velocity" in actor else Vector2.ZERO
	var has_prone_clips := clips.has("prone_idle")

	if has_prone_clips:
		if prone_now and not _was_prone:
			_transition_clip = "prone_down" if clips.has("prone_down") else ""
			_transition_time = 0.0
		elif not prone_now and _was_prone:
			_transition_clip = "prone_up" if clips.has("prone_up") else ""
			_transition_time = 0.0
		_was_prone = prone_now

		if not _transition_clip.is_empty():
			# Firing or moving interrupts transition immediately for snappy RTS responsiveness
			var move_thresh := 0.5 if prone_now else 9.0
			if firing or vel.length_squared() > move_thresh:
				_transition_clip = ""
			else:
				var tdata: Dictionary = clips[_transition_clip]
				var tdur := maxf(0.05, (float(tdata.frames) - 1.0) / maxf(1.0, float(tdata.get("fps", 30.0))))
				_transition_time += adv * 2.2
				if _transition_time < tdur:
					return _transition_clip
				_transition_clip = ""

		if prone_now:
			if firing:
				return "prone_attack" if clips.has("prone_attack") else "prone_idle"
			# Low speed threshold (0.5) so Rank 0 Furnace Bastion's 5% crawl speed still animates crawling
			if vel.length_squared() > 0.5:
				return "prone_crawl" if clips.has("prone_crawl") else "prone_idle"
			return "prone_idle"

	if hero_key == "sparkcore":
		var state: Dictionary = actor.special.get("sparkcore", {}) if "special" in actor else {}
		if float(state.get("leap_left", 0.0)) > 0.0 or float(state.get("dash_left", 0.0)) > 0.0:
			return "throw" if clips.has("throw") else "run"
	if firing:
		return "attack" if clips.has("attack") else "ready"
	if vel.length_squared() > 9.0:
		return "run" if clips.has("run") else "idle"
	if bool(actor.get("selected")):
		return "ready" if clips.has("ready") else "idle"
	return "idle"


func _sample_clip(name: String, seconds: float) -> void:
	if not clips.has(name):
		return
	var data: Dictionary = clips[name]
	var nframes := float(data.frames)
	var fps := float(data.get("fps", 30.0))
	var once := name in ["die", "prone_die", "prone_down", "prone_up"]
	var frame := minf(seconds * fps, nframes - 1.0) if once else fposmod(seconds * fps, maxf(1.0, nframes))
	rig.reset_bone_poses()
	var pos_offsets: Dictionary = {}
	for channel: Dictionary in data.channels:
		var b := int(channel.bone)
		if b < 0 or b >= rests.size():
			continue
		var values: Array = channel.frames
		if values.is_empty():
			continue
		var cursor := clampf(frame, 0.0, float(values.size() - 1))
		var lo := int(cursor)
		var hi := mini(lo + 1, values.size() - 1)
		var frac := cursor - float(lo)
		if channel.type == "Orientation":
			var q := Ra3BoneAnimation.quaternion(values[lo]).slerp(Ra3BoneAnimation.quaternion(values[hi]), frac)
			rig.set_bone_pose_rotation(b, (rests[b].basis.get_rotation_quaternion() * Quaternion(q.x, q.z, -q.y, q.w)).normalized())
		else:
			var amount := lerpf(float(values[lo]), float(values[hi]), frac)
			var off: Vector3 = pos_offsets.get(b, Vector3.ZERO)
			match str(channel.type):
				"XTranslation": off.x += amount
				"YTranslation": off.z -= amount
				"ZTranslation": off.y += amount
			pos_offsets[b] = off
	# W3D translation channels live in each bone's bind-pose local space (requires rests[b].basis transform!)
	for b_key in pos_offsets.keys():
		var bi := int(b_key)
		rig.set_bone_pose_position(bi, rests[bi].origin + rests[bi].basis * (pos_offsets[b_key] as Vector3))
	rig.force_update_all_bone_transforms()


func _update_resolution(on_screen: bool) -> void:
	var side := MIN_RESOLUTION
	if on_screen and actor != null:
		var d := Density.pixel_density(actor)
		side = clampi(ceili(frame_size.x * d * 2.0 / 128.0) * 128, MIN_RESOLUTION, MAX_RESOLUTION)
	var target := Vector2i(side, side)
	if viewport.size != target:
		viewport.size = target
		viewport.render_target_update_mode = SubViewport.UPDATE_ONCE
		_render_needed = true


func set_house_color(col: Color) -> void:
	_last_color = col
	for mat in materials:
		mat.set_shader_parameter("house_color", col)
	if viewport != null:
		viewport.render_target_update_mode = SubViewport.UPDATE_ONCE
	_render_needed = true


func sync_pose(force: bool = false) -> void:
	if actor == null:
		return
	var map_angle := Iso.eff_angle()
	var hull_angle: float = float(actor.hull_angle) if "hull_angle" in actor else 0.0
	var yaw := map_angle - hull_angle
	var col: Color = _last_color if _last_color != Color.TRANSPARENT else (actor._col if "_col" in actor else Color(0.85, 0.20, 0.20))
	if "_col" in actor and actor._col != Color.TRANSPARENT and _last_color != Color.TRANSPARENT:
		col = actor._col
	if force or not is_equal_approx(yaw, _last_yaw) or not is_equal_approx(map_angle, _last_map_angle) or col != _last_color:
		hull.rotation.y = yaw
		var to_map := Basis(Vector3.UP, -map_angle)
		for mat in materials:
			mat.set_shader_parameter("house_color", col)
			mat.set_shader_parameter("world_to_map", to_map)
		_last_yaw = yaw
		_last_map_angle = map_angle
		_last_color = col
		viewport.render_target_update_mode = SubViewport.UPDATE_ONCE
		_render_needed = true


func _sync_hero_fx() -> void:
	if actor == null:
		return
	var dead := bool(actor.get("_dead"))
	var pulse := 0.78 + 0.22 * sin(_clock * 5.0)
	for smat in emissive_gear_mats:
		smat.set_shader_parameter("emissive_boost", 0.25 if dead else (2.4 * pulse))
	if conditional_gear.has("sparkcore_shield"):
		var state: Dictionary = actor.special.get("sparkcore", {}) if "special" in actor else {}
		var shield_on := (float(state.get("shield_hp", 0.0)) > 1.0 or float(state.get("dash_left", 0.0)) > 0.0) and not dead
		for node: MeshInstance3D in conditional_gear["sparkcore_shield"]:
			node.visible = shield_on
	if conditional_gear.has("ember_prone"):
		var prone_on := _is_furnace_prone() and not dead
		for node: MeshInstance3D in conditional_gear["ember_prone"]:
			node.visible = prone_on


func tick_model(dt: float) -> void:
	var on_3d_stage := Ra3World3DStage.stage_active_for_actor(actor)
	if not is_instance_valid(actor) or actor.get("embarked_in") != null or not Ra3World3DStage.actor_visible_for_3d_subviewport(actor):
		_update_resolution(false)
		viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
		_suspended = true
		return
	if not on_3d_stage:
		var sp := actor.get_global_transform_with_canvas().origin
		if not actor.get_viewport_rect().grow(160).has_point(sp):
			_update_resolution(false)
			viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
			_suspended = true
			return
		_update_resolution(true)
	elif viewport.render_target_update_mode != SubViewport.UPDATE_DISABLED:
		viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
	if _is_any_prone() != _was_prone:
		_render_needed = true
	sync_pose(_suspended)
	_suspended = false
	var step := maxf(0.0, dt)
	_clock = fposmod(_clock + step, 600.0)
	_anim_accum += step
	if _anim_accum >= 1.0 / 30.0 or _render_needed:
		var adv := _anim_accum
		_anim_accum = 0.0
		var next_clip := _choose_clip(adv)
		if next_clip != clip_name:
			clip_name = next_clip
			clip_time = _transition_time if (next_clip == _transition_clip and not _transition_clip.is_empty()) else 0.0
		else:
			clip_time = _transition_time if (next_clip == _transition_clip and not _transition_clip.is_empty()) else (clip_time + adv)
		_sample_clip(clip_name, clip_time)
		_sync_hero_fx()
		_render_needed = false
		if on_3d_stage:
			# The stage mirrors the animated rig and meshes directly.
			if viewport.render_target_update_mode != SubViewport.UPDATE_DISABLED:
				viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
		else:
			viewport.render_target_update_mode = SubViewport.UPDATE_ONCE
			actor.queue_redraw()


func draw_on(u: Node2D, opacity: float, lift: float) -> void:
	var tex := viewport.get_texture()
	if tex == null:
		return
	var rect := Rect2(draw_rect.position - Vector2(0.0, lift), draw_rect.size)
	var dead := bool(u.get("_dead"))
	var prone := _is_any_prone() and not dead
	var furnace_prone := _is_furnace_prone() and not dead
	var furnace_shield := 0.0
	if furnace_prone and "special" in u:
		furnace_shield = float((u.special.get("furnace_prone", {}) as Dictionary).get("hp", 0.0))
	var pulse := 0.55 + 0.45 * sin(_clock * 4.8)
	Iso.shadow(u, Vector2(1.5, 2.4 if prone else 2.0), u.radius * (1.22 if prone else 0.95), (0.36 if prone else 0.34) * opacity)

	if not dead:
		var aura_arr: Array = render_cfg.get("aura_color", [])
		var show_aura := not aura_arr.is_empty()
		if hero_key == "sparkcore":
			var state: Dictionary = u.special.get("sparkcore", {}) if "special" in u else {}
			show_aura = float(state.get("shield_hp", 0.0)) > 1.0 or bool(state.get("reserve_ready", false)) or float(state.get("dash_left", 0.0)) > 0.0
		if show_aura:
			var ac := Color(float(aura_arr[0]), float(aura_arr[1]), float(aura_arr[2])) if aura_arr.size() >= 3 else Color(1.0, 0.45, 0.10)
			if furnace_prone:
				ac = Color(1.0, 0.72, 0.22)
			var xform: Transform2D = u.body_draw_transform()
			var ring_r := 15.2 if furnace_prone else 11.2
			u.draw_set_transform_matrix(xform * Transform2D(Vector2(1.0, 0.0), Vector2(0.0, 0.52), Vector2(0.0, 4.0 - lift)))
			u.draw_circle(Vector2.ZERO, ring_r + 1.4 + 1.2 * pulse, Color(ac.r, ac.g, ac.b, (0.18 if furnace_prone else 0.12) * pulse * opacity))
			u.draw_arc(Vector2.ZERO, ring_r + 0.9 * pulse, 0.0, TAU, 28, Color(minf(1.0, ac.r + 0.15), minf(1.0, ac.g + 0.15), minf(1.0, ac.b + 0.15), (0.55 if furnace_prone else 0.38) * pulse * opacity), 1.5 if furnace_prone else 1.2, true)
			u.draw_set_transform_matrix(xform)

	u.draw_texture_rect(tex, rect, false, Color(1.0, 1.0, 1.0, opacity))
	Outline.capture(u, tex, rect, Rect2(Vector2.ZERO, Vector2(tex.get_size())), opacity)

	# Golden Scale Bastion (金鳞战垒) active energy shield dome when shielded in prone stance
	if furnace_shield > 0.0:
		var sc := Vector2(0.0, -7.0 - lift)
		var sh_r := 19.5 + 1.0 * pulse
		u.draw_circle(sc, sh_r, Color(0.45, 0.88, 0.96, 0.11 * opacity))
		u.draw_arc(sc, sh_r, 0.0, TAU, 36, Color(0.47, 0.86, 0.92, (0.68 + 0.22 * pulse) * opacity), 1.8, true)
		u.draw_arc(sc, sh_r - 2.2, 0.0, TAU, 32, Color(1.0, 0.84, 0.42, (0.36 + 0.20 * pulse) * opacity), 1.1, true)

	# Rising furnace/thermobaric ember sparks for Ember & Sparkcore
	if not dead and hero_key in ["sparkcore", "ember"]:
		var seed_f := float(u.get_instance_id() % 17) * 0.37
		var base_y := (-8.5 if prone else -16.0) - lift
		for k in 3:
			var et := fposmod(_clock * 0.95 + seed_f + float(k) * 0.33, 1.0)
			var ex := sin(et * TAU + float(k) * 2.1) * (8.0 if prone else 6.5)
			var ey := base_y - et * 14.0
			u.draw_circle(Vector2(ex, ey), lerpf(1.35, 0.45, et), Color(1.0, 0.72, 0.22, (1.0 - et) * 0.82 * opacity))

	if prone:
		u._body_bounds = Rect2(-22.0, -18.0 - lift, 44.0, 26.0)
	else:
		u._body_bounds = Rect2(-14.0, -30.0 - lift, 28.0, 36.0)
