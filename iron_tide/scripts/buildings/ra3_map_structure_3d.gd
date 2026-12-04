class_name Ra3MapStructure3D
extends Node
## Real-time 3D renderer for authentic Red Alert 3 / Uprising neutral map structures
## and OreNode deposits inside Iron Tide's 2D isometric RTS battlefield.
##
## Features:
## - Dedicated transparent SubViewport (MSAA_4X) + orthogonal Camera3D locked to Iso.K / Iso.eff_angle().
## - Authentic RA3 `tps_ra3_structure.gdshader` (Diffuse + Normal + SpecMap R/G/B + DamagedHoles + HouseColor).
## - Real-time W3D skeletal animation playback (Observation Post spinning radar, Oil Derrick pumping beam,
##   OreNode glowing pulsing gold crystal cluster) + clean ground-plane clipping (`clip_below_base`).
## - Synchronized tropical 3-point sunlight matching `Ra3SkirmishBackdrop3D` + crisp grounded contact shadow.
## - Static structures (e.g. Tiki Hut) render on-demand (`UPDATE_ONCE`) for zero steady-state GPU cost.

const STRUCT_SHADER := preload("res://shaders/tps_ra3_structure.gdshader")
const MAPS_3D_ROOT := "res://assets/ra3/skirmish_3d/"
const SHARED_3D_ROOT := "res://assets/ra3/skirmish_3d/_shared/"

static func _resolve_struct_folder(p_map_id: String, p_struct_id: String) -> String:
	var local := MAPS_3D_ROOT + p_map_id + "/structures/" + p_struct_id + "/"
	if AssetIO.has_json(local + "skin.json"):
		return local
	var shared := SHARED_3D_ROOT + "structures/" + p_struct_id + "/"
	if AssetIO.has_json(shared + "skin.json"):
		return shared
	return ""

## Per-structure visual calibration (model units are raw SAGE units; 1 SAGE = 1.1 world px)
const SPECS := {
	"yu_tikihut01": {
		"resolution": 384,
		"cam_size": 136.0,
		"draw_size": Vector2(148.0, 148.0),
		"draw_offset": Vector2(0.0, -34.0),
		"yaw_deg": 18.0,
		"clip_y": -100.0,
		"shadow_scale": Vector2(46.0, 32.0),
		"shadow_off": Vector2(9.0, 4.0),
	},
	"nu_obspost": {
		"resolution": 448,
		"cam_size": 190.0,
		"draw_size": Vector2(204.0, 204.0),
		"draw_offset": Vector2(0.0, -68.0),
		"yaw_deg": 24.0,
		"clip_y": -100.0,
		"shadow_scale": Vector2(44.0, 36.0),
		"shadow_off": Vector2(14.0, 7.0),
	},
	"nb_oilderrick": {
		"resolution": 448,
		"cam_size": 168.0,
		"draw_size": Vector2(182.0, 182.0),
		"draw_offset": Vector2(0.0, -40.0),
		"yaw_deg": 28.0,
		"clip_y": -2.0,
		"shadow_scale": Vector2(62.0, 48.0),
		"shadow_off": Vector2(10.0, 5.0),
	},
	"nb_orenode": {
		"resolution": 448,
		"cam_size": 176.0,
		"draw_size": Vector2(190.0, 190.0),
		"draw_offset": Vector2(0.0, -40.0),
		"yaw_deg": 20.0,
		"clip_y": -2.0,
		"shadow_scale": Vector2(66.0, 50.0),
		"shadow_off": Vector2(8.0, 4.0),
	},
}

static var _asset_cache: Dictionary = {}
static var _tex_cache: Dictionary = {}
static var _shadow_tex: Texture2D = null

var host_node: Node2D
var map_id: String = ""
var struct_id: String = ""
var spec: Dictionary = {}
var viewport: SubViewport
var root_3d: Node3D
var model_root: Node3D
var camera_3d: Camera3D
var draw_rect: Rect2 = Rect2(-80, -110, 160, 160)
var frame_size: Vector2 = Vector2(160, 160)

var _rigs: Array = []          # [{skeleton, rests, clip, time}]
var _materials: Array = []     # [ShaderMaterial]
var _animated: bool = false
var _last_house: Color = Color(-1, -1, -1, -1)
var _last_dmg: float = -1.0
var _last_hit: float = -1.0
var _last_yaw: float = -999.0
var _last_k: float = -1.0
var _dirty_frames: int = 2
var _ore_gold_node: Node3D = null

static var _map_meta_cache: Dictionary = {}

static func _has_map_meta(p_map_id: String) -> bool:
	if p_map_id.is_empty():
		return false
	if _map_meta_cache.has(p_map_id):
		return bool(_map_meta_cache[p_map_id])
	var exists := FileAccess.file_exists(MAPS_3D_ROOT + p_map_id + "/map_meta.json")
	_map_meta_cache[p_map_id] = exists
	return exists

static func struct_id_for_building(b: Node, p_map_id: String) -> String:
	var bid: String = b.building_id if b is Building else str(b.get("building_id"))
	if bid == "RA3_TIKIHUT":
		return "yu_tikihut01" if _has_map_meta(p_map_id) else ""
	if bid == "RA3_OBSPOST":
		return "nu_obspost" if _has_map_meta(p_map_id) else ""
	if bid == "CAOILD":
		return "nb_oilderrick" if _has_map_meta(p_map_id) else ""
	return ""

static func attach_building(b: Node2D, p_map_id: String) -> Ra3MapStructure3D:
	if DisplayServer.get_name() == "headless" or b == null:
		return null
	var sid := struct_id_for_building(b, p_map_id)
	if sid.is_empty():
		return null
	return attach(b, p_map_id, sid)

static func attach_ore_node(drill_node: Node2D, p_map_id: String) -> Ra3MapStructure3D:
	if DisplayServer.get_name() == "headless" or drill_node == null:
		return null
	if not _has_map_meta(p_map_id):
		return null
	if _resolve_struct_folder(p_map_id, "nb_orenode").is_empty():
		return null
	return attach(drill_node, p_map_id, "nb_orenode")

static func attach(p_host: Node2D, p_map_id: String, p_struct_id: String) -> Ra3MapStructure3D:
	var folder := _resolve_struct_folder(p_map_id, p_struct_id)
	if folder.is_empty():
		return null
	var m := Ra3MapStructure3D.new()
	m.name = "Ra3MapStructure3D_" + p_struct_id
	m.host_node = p_host
	m.map_id = p_map_id
	m.struct_id = p_struct_id
	m.spec = SPECS.get(p_struct_id, SPECS["yu_tikihut01"])
	p_host.add_child(m)
	if not m._build(folder):
		m.queue_free()
		return null
	return m

static func build_fog_snapshot(parent: Node2D, snap_spec: Dictionary, house_col: Color) -> Dictionary:
	if DisplayServer.get_name() == "headless" or parent == null or snap_spec.is_empty():
		return {}
	var p_map_id := str(snap_spec.get("map_id", ""))
	var p_struct_id := str(snap_spec.get("struct_id", ""))
	if p_map_id.is_empty() or p_struct_id.is_empty():
		return {}
	var folder := _resolve_struct_folder(p_map_id, p_struct_id)
	if folder.is_empty():
		return {}
	var m := Ra3MapStructure3D.new()
	m.name = "FogRa3MapStructure3D_" + p_struct_id
	m.host_node = parent
	m.map_id = p_map_id
	m.struct_id = p_struct_id
	m.spec = SPECS.get(p_struct_id, SPECS["yu_tikihut01"])
	parent.add_child(m)
	if not m._build(folder):
		m.queue_free()
		return {}
	m._animated = false
	m.set_process(false)
	var eff_col := Color(0.76, 0.78, 0.76, 1.0) if bool(snap_spec.get("neutral", false)) else house_col
	var dmg := clampf(float(snap_spec.get("damaged", 0.0)), 0.0, 1.0)
	for mat: ShaderMaterial in m._materials:
		mat.set_shader_parameter("house_color", eff_col)
		mat.set_shader_parameter("damage_ratio", dmg)
		mat.set_shader_parameter("hit_flash", 0.0)
	m._sync_static_camera()
	m.viewport.render_target_update_mode = SubViewport.UPDATE_ONCE
	return {
		"kind": "ra3_map",
		"node": m,
		"viewport": m.viewport,
		"draw_rect": m.draw_rect,
	}

static func sync_fog_snapshot_view(snap: Dictionary) -> void:
	var m: Ra3MapStructure3D = snap.get("node")
	if m == null or not is_instance_valid(m) or m.viewport == null:
		return
	m._sync_static_camera()
	m.viewport.render_target_update_mode = SubViewport.UPDATE_ONCE

func _sync_static_camera() -> void:
	if camera_3d == null or model_root == null:
		return
	var k_iso := clampf(Iso.K, 0.18, 0.98)
	var yaw_eff := Iso.eff_angle()
	var pitch := asin(k_iso)
	var dist := 340.0
	camera_3d.look_at_from_position(Vector3(0.0, sin(pitch) * dist + 24.0, cos(pitch) * dist), Vector3(0.0, 24.0, 0.0), Vector3.UP)
	model_root.rotation.y = deg_to_rad(float(spec.get("yaw_deg", 20.0))) - (yaw_eff - Iso.ANGLE)

func _build(folder: String) -> bool:
	var pack := _load_pack(folder)
	if pack.is_empty():
		return false

	var res := int(spec.get("resolution", 384))
	viewport = SubViewport.new()
	viewport.name = "Viewport3D"
	viewport.size = Vector2i(res, res)
	viewport.transparent_bg = true
	viewport.own_world_3d = true
	viewport.msaa_3d = Viewport.MSAA_4X
	viewport.use_debanding = true
	viewport.positional_shadow_atlas_size = 0
	viewport.render_target_update_mode = SubViewport.UPDATE_ONCE
	add_child(viewport)

	root_3d = Node3D.new()
	root_3d.name = "World3D"
	viewport.add_child(root_3d)

	_setup_env_and_lights()

	camera_3d = Camera3D.new()
	camera_3d.name = "Cam3D"
	camera_3d.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera_3d.keep_aspect = Camera3D.KEEP_HEIGHT
	camera_3d.size = float(spec.get("cam_size", 160.0))
	camera_3d.near = 40.0
	camera_3d.far = 900.0
	camera_3d.current = true
	root_3d.add_child(camera_3d)

	model_root = Node3D.new()
	model_root.name = "ModelRoot"
	root_3d.add_child(model_root)

	_build_contact_shadow()

	var clip_y := float(spec.get("clip_y", -100.0))
	var anims: Dictionary = pack.get("anims", {})
	var main_clip: Dictionary = anims.get("idle", {}) if anims is Dictionary else {}
	_instantiate_skin(folder, pack.skin, pack.main_meshes, main_clip, clip_y, "")

	var extras_data: Array = pack.get("extras", [])
	var extras_meshes: Array = pack.get("extra_meshes", [])
	for ei in extras_data.size():
		var ex: Dictionary = extras_data[ei]
		var emeshes: Array = extras_meshes[ei] if ei < extras_meshes.size() else []
		var eclip: Dictionary = ex.get("anim", {}) if (ex.get("anim") is Dictionary) else {}
		var slot_name := str(ex.get("slot", ""))
		var node := _instantiate_skin(folder, ex.skin, emeshes, eclip, clip_y, slot_name)
		if slot_name == "ore_gold":
			_ore_gold_node = node

	frame_size = spec.get("draw_size", Vector2(160.0, 160.0))
	var off: Vector2 = spec.get("draw_offset", Vector2(0.0, -40.0))
	draw_rect = Rect2(off - frame_size * 0.5, frame_size)

	_animated = false
	for rig in _rigs:
		if not (rig.clip as Dictionary).is_empty():
			_animated = true
			break
	if struct_id == "nb_orenode":
		_animated = true

	_sync_camera_and_state(0.0, true)
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS if _animated else SubViewport.UPDATE_ONCE
	set_process(true)
	return true

func _setup_env_and_lights() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_CLEAR_COLOR
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.40, 0.58, 0.74)
	env.ambient_light_energy = 0.36
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_exposure = 1.00
	env.glow_enabled = false
	var we := WorldEnvironment.new()
	we.environment = env
	root_3d.add_child(we)

	# Synchronized 3-point tropical daylight matching Ra3SkirmishBackdrop3D (NW-W sun + SE sky fill + emerald bounce)
	var sun := DirectionalLight3D.new()
	sun.light_color = Color(1.0, 0.96, 0.89)
	sun.light_energy = 1.02
	sun.shadow_enabled = false
	sun.look_at_from_position(Vector3(-140.0, 165.0, -70.0), Vector3.ZERO, Vector3.UP)
	root_3d.add_child(sun)

	var fill := DirectionalLight3D.new()
	fill.light_color = Color(0.46, 0.78, 1.0)
	fill.light_energy = 0.36
	fill.shadow_enabled = false
	fill.look_at_from_position(Vector3(140.0, 95.0, 110.0), Vector3.ZERO, Vector3.UP)
	root_3d.add_child(fill)

	var bounce := DirectionalLight3D.new()
	bounce.light_color = Color(0.50, 0.80, 0.64)
	bounce.light_energy = 0.18
	bounce.shadow_enabled = false
	bounce.look_at_from_position(Vector3(-90.0, 110.0, 120.0), Vector3.ZERO, Vector3.UP)
	root_3d.add_child(bounce)

func _build_contact_shadow() -> void:
	var s_scale: Vector2 = spec.get("shadow_scale", Vector2(48.0, 38.0))
	var s_off: Vector2 = spec.get("shadow_off", Vector2(10.0, 5.0))
	var plane := PlaneMesh.new()
	plane.size = s_scale * 2.0
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	mat.albedo_texture = _get_shadow_tex()
	mat.albedo_color = Color(0.04, 0.10, 0.14, 0.42)
	var mi := MeshInstance3D.new()
	mi.mesh = plane
	mi.material_override = mat
	mi.position = Vector3(s_off.x, 0.4, s_off.y)
	model_root.add_child(mi)

func _instantiate_skin(folder: String, skin_doc: Dictionary, mesh_list: Array, clip: Dictionary, clip_y: float, slot_name: String) -> Node3D:
	var holder := Node3D.new()
	holder.name = "Part_" + (slot_name if not slot_name.is_empty() else "main")
	model_root.add_child(holder)

	var sk := Skeleton3D.new()
	holder.add_child(sk)
	var nskin := Skin.new()
	var rests: Array[Transform3D] = []
	var globals: Array[Transform3D] = []
	var bones_arr: Array = skin_doc.get("bones", [])
	for i in bones_arr.size():
		var b: Dictionary = bones_arr[i]
		var rest := Transform3D(Basis(Ra3BoneAnimation.quaternion(b.rotation)), Ra3BoneAnimation.vector(b.position))
		rests.append(rest)
		sk.add_bone(str(b.name))
		sk.set_bone_parent(i, int(b.parent))
		sk.set_bone_rest(i, rest)
		var g := globals[int(b.parent)] * rest if int(b.parent) >= 0 else rest
		globals.append(g)
		nskin.add_bind(i, g.affine_inverse())
	sk.reset_bone_poses()

	var meshes_meta: Array = skin_doc.get("meshes", [])
	for i in mini(meshes_meta.size(), mesh_list.size()):
		var part: Dictionary = meshes_meta[i]
		var mesh: ArrayMesh = mesh_list[i]
		var mat := ShaderMaterial.new()
		mat.shader = STRUCT_SHADER
		var mat_info: Dictionary = part.get("material", {})
		var diff_f := str(mat_info.get("DiffuseTexture", ""))
		if not diff_f.is_empty():
			mat.set_shader_parameter("diffuse_map", _load_mip_tex(folder + diff_f))
		var nrm_f := str(mat_info.get("NormalMap", ""))
		if not nrm_f.is_empty():
			mat.set_shader_parameter("normal_map", _load_mip_tex(folder + nrm_f))
			mat.set_shader_parameter("has_normal", true)
		var spm_f := str(mat_info.get("SpecMap", ""))
		if not spm_f.is_empty():
			mat.set_shader_parameter("surface_map", _load_mip_tex(folder + spm_f))
			mat.set_shader_parameter("has_surface", true)
		var dmg_f := str(mat_info.get("DamagedTexture", ""))
		if not dmg_f.is_empty():
			mat.set_shader_parameter("damaged_map", _load_mip_tex(folder + dmg_f))
			mat.set_shader_parameter("has_damaged", true)
		if bool(part.get("alpha_test", false)):
			mat.set_shader_parameter("use_alpha_scissor", true)
			mat.set_shader_parameter("alpha_scissor_threshold", 0.45)
		if clip_y > -50.0:
			mat.set_shader_parameter("clip_below_base", true)
			mat.set_shader_parameter("build_base_y", clip_y)
		var pmult := 0.86
		if struct_id == "yu_tikihut01":
			pmult = 0.62
		elif slot_name == "platform":
			pmult = 0.72
		elif slot_name == "ore_gold":
			pmult = 1.02
		mat.set_shader_parameter("powered_mult", pmult)
		_materials.append(mat)

		var mi := MeshInstance3D.new()
		mi.mesh = mesh
		mi.material_override = mat
		holder.add_child(mi)
		mi.skin = nskin
		mi.skeleton = mi.get_path_to(sk)

	_rigs.append({
		"skeleton": sk,
		"rests": rests,
		"clip": clip,
		"time": randf() * 2.5,
	})
	return holder

func _process(delta: float) -> void:
	if not is_instance_valid(host_node) or viewport == null:
		return
	if not host_node.is_visible_in_tree():
		if viewport.render_target_update_mode != SubViewport.UPDATE_DISABLED:
			viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
		return
	var screen_pos := host_node.get_global_transform_with_canvas().origin
	if not host_node.get_viewport_rect().grow(240.0).has_point(screen_pos):
		if viewport.render_target_update_mode != SubViewport.UPDATE_DISABLED:
			viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
		return
	if _animated and viewport.render_target_update_mode != SubViewport.UPDATE_ALWAYS:
		viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	var paused := false
	var p := host_node.get_parent()
	if p != null and p.get("paused") == true:
		paused = true
	elif p != null and p.get_parent() != null and p.get_parent().get("paused") == true:
		paused = true
	_sync_camera_and_state(0.0 if paused else delta, false)

func _sync_camera_and_state(delta: float, force: bool) -> void:
	var dirty := force
	var k_iso := clampf(Iso.K, 0.18, 0.98)
	var yaw_eff := Iso.eff_angle()
	if absf(k_iso - _last_k) > 0.001 or absf(yaw_eff - _last_yaw) > 0.001:
		_last_k = k_iso
		_last_yaw = yaw_eff
		var pitch := asin(k_iso)
		var dist := 340.0
		camera_3d.look_at_from_position(Vector3(0.0, sin(pitch) * dist + 24.0, cos(pitch) * dist), Vector3(0.0, 24.0, 0.0), Vector3.UP)
		model_root.rotation.y = deg_to_rad(float(spec.get("yaw_deg", 20.0))) - (yaw_eff - Iso.ANGLE)
		dirty = true

	var house_col := Color(0.84, 0.86, 0.88, 1.0)
	var dmg_ratio := 0.0
	var hit_f := 0.0
	if host_node is Building:
		var b := host_node as Building
		if b.side == "neutral":
			house_col = Color(0.76, 0.78, 0.76, 1.0)
		else:
			house_col = b._col
		dmg_ratio = clampf(1.0 - (b.hp / maxf(1.0, b.max_hp)), 0.0, 1.0)
		var hf_raw = b.get("hit_flash")
		hit_f = clampf(float(hf_raw) / 0.16, 0.0, 1.0) if hf_raw != null else 0.0
	elif struct_id == "nb_orenode":
		house_col = Color(1.0, 0.86, 0.34, 1.0)

	if not house_col.is_equal_approx(_last_house) or absf(dmg_ratio - _last_dmg) > 0.015 or absf(hit_f - _last_hit) > 0.02:
		_last_house = house_col
		_last_dmg = dmg_ratio
		_last_hit = hit_f
		for mat: ShaderMaterial in _materials:
			mat.set_shader_parameter("house_color", house_col)
			mat.set_shader_parameter("damage_ratio", dmg_ratio)
			mat.set_shader_parameter("hit_flash", hit_f)
		dirty = true

	if _animated and delta > 0.0:
		for rig in _rigs:
			var clip: Dictionary = rig.clip
			if clip.is_empty():
				continue
			rig.time += delta
			_sample_clip(rig.skeleton, rig.rests, clip, rig.time)
		if _ore_gold_node != null:
			var pulse := 0.96 + 0.06 * sin(float(Time.get_ticks_msec()) * 0.0028)
			_ore_gold_node.scale = Vector3(1.0, pulse, 1.0)
		dirty = true
	elif force:
		for rig in _rigs:
			var clip: Dictionary = rig.clip
			if not clip.is_empty():
				_sample_clip(rig.skeleton, rig.rests, clip, rig.time)

	if not _animated and dirty:
		viewport.render_target_update_mode = SubViewport.UPDATE_ONCE
		_dirty_frames = 2
	elif not _animated and _dirty_frames > 0:
		_dirty_frames -= 1
		viewport.render_target_update_mode = SubViewport.UPDATE_ONCE
	if dirty and is_instance_valid(host_node):
		host_node.queue_redraw()

static func _sample_clip(sk: Skeleton3D, rests: Array[Transform3D], clip: Dictionary, seconds: float) -> void:
	var nframes := int(clip.get("frames", 0))
	var fps := maxf(1.0, float(clip.get("fps", 30.0)))
	if nframes <= 0:
		return
	var frame := fposmod(seconds * fps, float(nframes))
	sk.reset_bone_poses()
	var trans_acc: Dictionary = {}
	for ch: Dictionary in clip.get("channels", []):
		var b := int(ch.get("bone", -1))
		if b < 0 or b >= rests.size():
			continue
		var vals: Array = ch.get("frames", [])
		if vals.is_empty():
			continue
		var cursor := clampf(frame, 0.0, float(vals.size() - 1))
		var lo := int(floor(cursor))
		var hi := mini(lo + 1, vals.size() - 1)
		var frac := cursor - float(lo)
		var ctype := str(ch.get("type", ""))
		if ctype == "Orientation":
			var q := Ra3BoneAnimation.quaternion(vals[lo]).slerp(Ra3BoneAnimation.quaternion(vals[hi]), frac)
			var conv := Quaternion(q.x, q.z, -q.y, q.w).normalized()
			sk.set_bone_pose_rotation(b, (rests[b].basis.get_rotation_quaternion() * conv).normalized())
		else:
			var amt := lerpf(float(vals[lo]), float(vals[hi]), frac)
			var off: Vector3 = trans_acc.get(b, Vector3.ZERO)
			match ctype:
				"XTranslation": off.x = amt
				"YTranslation": off.z = -amt
				"ZTranslation": off.y = amt
			trans_acc[b] = off
	for b_idx: int in trans_acc.keys():
		var off: Vector3 = trans_acc[b_idx]
		sk.set_bone_pose_position(b_idx, rests[b_idx].origin + rests[b_idx].basis * off)
	sk.force_update_all_bone_transforms()

func draw_on() -> void:
	if viewport == null or not is_instance_valid(host_node):
		return
	host_node.draw_texture_rect(viewport.get_texture(), draw_rect, false)

static func _load_pack(folder: String) -> Dictionary:
	if _asset_cache.has(folder):
		return _asset_cache[folder]
	var skin_p := folder + "skin.json"
	if not AssetIO.has_json(skin_p):
		return {}
	var skin_doc = AssetIO.load_json(skin_p, null)
	if not (skin_doc is Dictionary):
		return {}
	var anims_p := folder + "animations.json"
	var anims_doc = AssetIO.load_json(anims_p, {}) if AssetIO.has_json(anims_p) else {}
	var extras_p := folder + "extras.json"
	var extras_doc = AssetIO.load_json(extras_p, []) if AssetIO.has_json(extras_p) else []
	if not (extras_doc is Array):
		extras_doc = []

	var main_meshes := _build_meshes_for_skin(skin_doc)
	var extra_meshes: Array = []
	for ex in extras_doc:
		if ex is Dictionary and ex.get("skin") is Dictionary:
			extra_meshes.append(_build_meshes_for_skin(ex.skin))
		else:
			extra_meshes.append([])

	var pack := {
		"skin": skin_doc,
		"anims": anims_doc if anims_doc is Dictionary else {},
		"extras": extras_doc,
		"main_meshes": main_meshes,
		"extra_meshes": extra_meshes,
	}
	_asset_cache[folder] = pack
	return pack

static func _build_meshes_for_skin(skin_doc: Dictionary) -> Array:
	var out: Array = []
	for part: Dictionary in skin_doc.get("meshes", []):
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		var vraw: Array = part.get("vertices", [])
		var nraw: Array = part.get("normals", [])
		var uraw: Array = part.get("uv", [])
		var iraw: Array = part.get("indices", [])
		var vc := vraw.size() / 3
		if vc == 0 or iraw.is_empty():
			continue
		var verts := PackedVector3Array(); verts.resize(vc)
		var norms := PackedVector3Array(); norms.resize(vc)
		var uvs := PackedVector2Array(); uvs.resize(vc)
		for j in vc:
			verts[j] = Vector3(float(vraw[j * 3]), float(vraw[j * 3 + 1]), float(vraw[j * 3 + 2]))
			norms[j] = Vector3(float(nraw[j * 3]), float(nraw[j * 3 + 1]), float(nraw[j * 3 + 2])).normalized()
			uvs[j] = Vector2(float(uraw[j * 2]), float(uraw[j * 2 + 1]))
		var indices := PackedInt32Array(); indices.resize(iraw.size())
		for j in range(0, iraw.size(), 3):
			indices[j] = int(iraw[j])
			indices[j + 1] = int(iraw[j + 2])
			indices[j + 2] = int(iraw[j + 1])
		arrays[Mesh.ARRAY_VERTEX] = verts
		arrays[Mesh.ARRAY_NORMAL] = norms
		arrays[Mesh.ARRAY_TEX_UV] = uvs
		arrays[Mesh.ARRAY_INDEX] = indices
		arrays[Mesh.ARRAY_BONES] = PackedInt32Array(part.get("bones", []))
		arrays[Mesh.ARRAY_WEIGHTS] = PackedFloat32Array(part.get("weights", []))
		var mesh := ArrayMesh.new()
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		var st := SurfaceTool.new()
		st.create_from(mesh, 0)
		st.generate_tangents()
		out.append(st.commit())
	return out

static func _load_mip_tex(path: String) -> Texture2D:
	if _tex_cache.has(path):
		return _tex_cache[path]
	var resolved := AssetIO.resolve_texture_path(path, PackedStringArray([SHARED_3D_ROOT + "textures/"]))
	var tex: Texture2D = null
	if ResourceLoader.exists(resolved):
		tex = load(resolved) as Texture2D
		if tex != null and not tex.has_mipmaps():
			var img := tex.get_image()
			if img != null and not img.is_empty() and not img.has_mipmaps():
				img = img.duplicate() as Image
				if img.is_compressed():
					img.decompress()
				img.generate_mipmaps()
				tex = ImageTexture.create_from_image(img)
	if tex == null:
		var abs_p := ProjectSettings.globalize_path(resolved)
		if FileAccess.file_exists(abs_p):
			var img := Image.load_from_file(abs_p)
			if img != null and not img.is_empty():
				img.generate_mipmaps()
				tex = ImageTexture.create_from_image(img)
	_tex_cache[path] = tex
	return tex

static func _get_shadow_tex() -> Texture2D:
	if _shadow_tex != null:
		return _shadow_tex
	var sz := 64
	var img := Image.create(sz, sz, false, Image.FORMAT_RGBA8)
	var half := float(sz - 1) * 0.5
	for y in sz:
		for x in sz:
			var dx := (float(x) - half) / half
			var dy := (float(y) - half) / half
			var d := sqrt(dx * dx + dy * dy)
			var a := clampf(1.0 - smoothstep(0.18, 1.0, d), 0.0, 1.0)
			img.set_pixel(x, y, Color(1.0, 1.0, 1.0, a * a))
	_shadow_tex = ImageTexture.create_from_image(img)
	return _shadow_tex
