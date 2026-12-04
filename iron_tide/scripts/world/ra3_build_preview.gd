extends RefCounted
## Perspective 3D world-stage build & MCV/Crawler deployment preview.
## Mirrors 2D Battle._draw_build_preview + _draw_build_ghosts + _draw_build_caption + BuildRangePreview
## directly inside Ra3World3DStage (real 3D building ghost in _root_3d + terrain-conforming tactical overlay).

const BuildFeedback = preload("res://scripts/ui/ra3_build_feedback.gd")
const SovietBuild = preload("res://scripts/buildings/ra3_construction.gd")
const T1Layers = preload("res://scripts/buildings/ra3_soviet_layers.gd")
const BuildRangePreview = preload("res://scripts/world/build_range_preview.gd")
const UiKit = preload("res://scripts/ui/ui_kit.gd")

const _GHOST_3D_SHADER_CODE := """shader_type spatial;
render_mode blend_mix, depth_draw_always, cull_disabled, unshaded, fog_disabled;

uniform sampler2D diffuse_map : source_color, filter_linear_mipmap_anisotropic;
uniform bool has_diffuse = true;
uniform bool alpha_test = false;
uniform vec4 ghost_tint : source_color = vec4(0.55, 1.0, 0.72, 0.72);
uniform vec4 rim_color : source_color = vec4(0.45, 1.0, 0.68, 1.0);
uniform float ground_clip_y = -9999.0;
uniform float model_scale_y = 1.0;

varying float v_local_y;

void vertex() {
	v_local_y = VERTEX.y * model_scale_y;
}

void fragment() {
	if (v_local_y < ground_clip_y) {
		discard;
	}
	vec4 tex = has_diffuse ? texture(diffuse_map, UV, -0.5) : vec4(0.85, 0.9, 0.95, 1.0);
	if (alpha_test && tex.a < 0.35) {
		discard;
	}
	vec3 n = normalize(NORMAL);
	vec3 v = normalize(VIEW);
	float ndv = clamp(abs(dot(n, v)), 0.0, 1.0);
	float fresnel = pow(1.0 - ndv, 2.2);
	float key = clamp(dot(n, normalize(vec3(0.42, 0.84, 0.34))) * 0.5 + 0.5, 0.35, 1.0);
	vec3 base = tex.rgb * key;
	vec3 col = mix(base * ghost_tint.rgb * 1.25, rim_color.rgb, 0.24 + fresnel * 0.42);
	ALBEDO = col;
	ALPHA = clamp(tex.a * ghost_tint.a, 0.0, 0.92);
}
"""

const _GHOST_BILLBOARD_SHADER_CODE := """shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled, unshaded, fog_disabled;

uniform sampler2D sprite_tex : source_color, filter_nearest, repeat_disable;
uniform vec4 region_uv = vec4(0.0, 0.0, 1.0, 1.0);
uniform vec4 tint_color : source_color = vec4(0.65, 1.0, 0.75, 0.72);
uniform vec4 house_color = vec4(0.3411764706, 0.6588235294, 1.0, 1.0);
uniform bool apply_house_remap = true;
uniform float anchor_x = 0.0;
uniform float anchor_y = 0.34;
uniform float cam_z_bias = 0.25;

vec3 linear_to_srgb_approx(vec3 c) {
	return pow(max(c, vec3(0.0)), vec3(1.0 / 2.2));
}

vec3 srgb_to_linear_approx(vec3 c) {
	return pow(max(c, vec3(0.0)), vec3(2.2));
}

void vertex() {
	vec3 cam_right = normalize(INV_VIEW_MATRIX[0].xyz);
	vec3 cam_up = normalize(INV_VIEW_MATRIX[1].xyz);
	vec3 cam_back = normalize(INV_VIEW_MATRIX[2].xyz);
	float sx = length(MODEL_MATRIX[0].xyz);
	float sy = length(MODEL_MATRIX[1].xyz);
	float sz = length(MODEL_MATRIX[2].xyz);
	float forward_clear = sy * 0.30 + cam_z_bias;
	vec3 world_origin = MODEL_MATRIX[3].xyz + cam_right * (sx * anchor_x) + cam_up * (sy * anchor_y) + cam_back * forward_clear;
	mat4 bb = mat4(
		vec4(cam_right * sx, 0.0),
		vec4(cam_up * sy, 0.0),
		vec4(cam_back * sz, 0.0),
		vec4(world_origin, 1.0)
	);
	MODELVIEW_MATRIX = VIEW_MATRIX * bb;
}

void fragment() {
	vec2 uv = region_uv.xy + UV * region_uv.zw;
	vec4 c = texture(sprite_tex, uv);
	if (c.a < 0.25) {
		discard;
	}
	vec3 rgb = c.rgb;
	if (apply_house_remap) {
		vec3 srgb = linear_to_srgb_approx(rgb);
		vec3 base_col = vec3(0.3411764706, 0.6588235294, 1.0);
		float bb = dot(base_col, base_col);
		vec3 bn = base_col * inversesqrt(bb);
		float slen = length(srgb);
		if (slen > 0.10) {
			float sim = dot(srgb / slen, bn);
			if (sim >= 0.992) {
				float lv = dot(srgb, base_col) / bb;
				rgb = srgb_to_linear_approx(house_color.rgb * lv);
			}
		}
	}
	ALBEDO = rgb * tint_color.rgb;
	ALPHA = tint_color.a;
}
"""

static var _ghost_3d_shader: Shader = null
static var _ghost_bb_shader: Shader = null

var _host_3d: Node3D = null
var _cnc4_cache: Dictionary = {} # key -> {"root": Node3D, "mats": Array[ShaderMaterial]}
var _active_cnc4_key := ""
var _bb_mesh: MeshInstance3D = null
var _bb_mat: ShaderMaterial = null
var _proj_edges_cache := PackedVector2Array()
var _proj_edges_cam_rev: int = -1
var _proj_edges_rev: int = -1
var _proj_edges_vp_rect := Rect2()
var _proj_exp_cache := PackedVector2Array()
var _proj_exp_cam_rev: int = -1
var _proj_exp_rev: int = -1
var _proj_exp_vp_rect := Rect2()
var _last_req: Dictionary = {}

static func _get_ghost_3d_shader() -> Shader:
	if _ghost_3d_shader == null:
		_ghost_3d_shader = Shader.new()
		_ghost_3d_shader.code = _GHOST_3D_SHADER_CODE
	return _ghost_3d_shader

static func _get_ghost_bb_shader() -> Shader:
	if _ghost_bb_shader == null:
		_ghost_bb_shader = Shader.new()
		_ghost_bb_shader.code = _GHOST_BILLBOARD_SHADER_CODE
	return _ghost_bb_shader

func clear() -> void:
	_last_req.clear()
	_active_cnc4_key = ""
	for rec in _cnc4_cache.values():
		var n = rec.get("root")
		if is_instance_valid(n):
			n.queue_free()
	_cnc4_cache.clear()
	if is_instance_valid(_bb_mesh):
		_bb_mesh.queue_free()
	_bb_mesh = null
	_bb_mat = null
	if is_instance_valid(_host_3d):
		_host_3d.queue_free()
	_host_3d = null

func _ensure_host(stage) -> void:
	if is_instance_valid(_host_3d):
		return
	_host_3d = Node3D.new()
	_host_3d.name = "BuildPreview3DRoot"
	stage._root_3d.add_child(_host_3d)

func _hide_all_3d() -> void:
	for rec in _cnc4_cache.values():
		var n = rec.get("root")
		if is_instance_valid(n):
			n.visible = false
	_active_cnc4_key = ""
	if is_instance_valid(_bb_mesh):
		_bb_mesh.visible = false

func _resolve_request(stage) -> Dictionary:
	var battle = stage.battle
	if not is_instance_valid(battle) or battle.ended:
		return {}
	var has_override: bool = battle.preview_override != Vector2.INF
	var rotating: bool = battle.is_build_rotating()
	var mouse_sp: Vector2 = stage.get_viewport().get_mouse_position()
	var over_hud: bool = (not has_override) and (not rotating) and stage._point_over_hud(mouse_sp)

	if battle.command_mode == "mcv_site" and battle.selected_mcv() != null:
		if over_hud:
			return {}
		var unit = battle.selected_mcv()
		var bid: String = unit.deploy_building_id()
		var bd: Dictionary = GameData.get_building(bid)
		if bd.is_empty():
			return {}
		var raw_pos: Vector2 = battle.preview_override if has_override else stage.screen_to_world_2d(mouse_sp)
		var pos: Vector2 = battle.build_preview_world_pos(raw_pos)
		var chk: Dictionary = battle.mcv_site(pos)
		var facing: int = int(chk.get("facing", battle._build_facing if bd.has("cnc4_model") else -1))
		return {"mode": "mcv_site", "bid": bid, "bd": bd, "pos": pos, "chk": chk, "facing": facing, "ready": true}

	if battle.hover_ability >= 0 and battle.selected_mcv() != null:
		var mcv_u = battle.selected_mcv()
		var hab = mcv_u.ability_at(battle.hover_ability)
		if hab != null and hab.id == "allied_special":
			var bid: String = mcv_u.deploy_building_id()
			var bd: Dictionary = GameData.get_building(bid)
			if bd.is_empty():
				return {}
			var pos: Vector2 = battle.snap_build_pos(mcv_u.global_position)
			var chk: Dictionary = battle.construction_deploy_check(mcv_u, pos)
			var facing: int = int(chk.get("facing", battle._build_facing if bd.has("cnc4_model") else -1))
			return {"mode": "mcv_hover", "bid": bid, "bd": bd, "pos": pos, "chk": chk, "facing": facing, "ready": true}

	var armed := str(battle.armed_build)
	if not armed.is_empty():
		if over_hud:
			return {}
		var bd: Dictionary = GameData.get_building(armed)
		if bd.is_empty():
			return {}
		var raw_pos: Vector2 = battle.preview_override if has_override else stage.screen_to_world_2d(mouse_sp)
		var pos: Vector2 = battle.build_preview_world_pos(raw_pos)
		var facing: int = battle._build_facing if bd.has("cnc4_model") else -1
		var ready: bool = int(battle.struct_ready.get(armed, 0)) > 0
		var chk: Dictionary = battle.build_spot_ok(pos, bd, ready, "ally", null, false, null, false, facing)
		return {"mode": "armed_build", "bid": armed, "bd": bd, "pos": pos, "chk": chk, "facing": facing, "ready": ready}

	return {}

func sync(stage) -> void:
	var battle = stage.battle
	if not is_instance_valid(battle):
		_last_req.clear()
		_hide_all_3d()
		return

	# Keep build-range territory data fresh on 3D maps (2D battle._draw is hidden).
	battle.build_range_preview.update(battle)

	var req := _resolve_request(stage)
	_last_req = req
	if req.is_empty():
		_hide_all_3d()
		return

	_ensure_host(stage)
	var bd: Dictionary = req.bd
	var pos: Vector2 = req.pos
	var ok: bool = bool(req.chk.get("ok", false))
	var facing: int = int(req.facing)

	if bd.has("cnc4_model"):
		if is_instance_valid(_bb_mesh):
			_bb_mesh.visible = false
		_sync_cnc4_ghost(stage, bd, pos, ok, facing)
	else:
		_hide_cnc4_only()
		_sync_billboard_ghost(stage, str(req.bid), bd, pos, ok)

func _hide_cnc4_only() -> void:
	if not _active_cnc4_key.is_empty() and _cnc4_cache.has(_active_cnc4_key):
		var old_n = _cnc4_cache[_active_cnc4_key].get("root")
		if is_instance_valid(old_n):
			old_n.visible = false
	_active_cnc4_key = ""

func _ensure_cnc4_resources(folder: String) -> bool:
	if Cnc4BuildingModel.resources.has(folder):
		return true
	var skin_path := folder + "skin.json"
	if not AssetIO.has_json(skin_path):
		return false
	var anim_path := folder + "animations.json"
	var skin_doc = AssetIO.load_json(skin_path, null)
	if not (skin_doc is Dictionary):
		return false
	var anim_doc = AssetIO.load_json(anim_path, {}) if AssetIO.has_json(anim_path) else {}
	Cnc4BuildingModel.resources[folder] = {
		"skin": skin_doc,
		"clips": anim_doc if anim_doc is Dictionary else {},
		"meshes": [],
	}
	return true

func _get_or_build_cnc4_ghost(bd: Dictionary, tier: int, wet: bool) -> Dictionary:
	var folder := str(bd.get("cnc4_model", ""))
	if folder.is_empty():
		return {}
	var key := "%s:t%d:w%d" % [folder, tier, 1 if wet else 0]
	if _cnc4_cache.has(key):
		var cached: Dictionary = _cnc4_cache[key]
		if is_instance_valid(cached.get("root")):
			return cached
		_cnc4_cache.erase(key)
	if not _ensure_cnc4_resources(folder):
		return {}

	var res: Dictionary = Cnc4BuildingModel.resources[folder]
	var src: Dictionary = res.skin
	var clip_map: Dictionary = res.clips
	var mesh_cache: Array = res.meshes
	var bones_src: Array = src.get("bones", [])
	var meshes_src: Array = src.get("meshes", [])

	var root := Node3D.new()
	root.name = "Cnc4Ghost_%s" % str(bd.get("id", "b"))
	root.visible = false
	_host_3d.add_child(root)

	var sk := Skeleton3D.new()
	root.add_child(sk)
	var nskin := Skin.new()
	var globals: Array[Transform3D] = []
	var bone_rests: Array[Transform3D] = []
	for i in bones_src.size():
		var b: Dictionary = bones_src[i]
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
	if tier >= 3 and clip_map.has("UT3_IDLA"):
		preview_clip = "UT3_IDLA"
	elif tier >= 2 and clip_map.has("UT2_IDLA"):
		preview_clip = "UT2_IDLA"
	else:
		for k in ["IDLA", "AIDA", "BIDA"]:
			if clip_map.has(k):
				preview_clip = k
				break
	if not preview_clip.is_empty():
		Cnc4BuildingModel._sample_channels_into(sk, bone_rests, clip_map[preview_clip], 0.0)
	sk.force_update_all_bone_transforms()

	var sc := float(bd.get("cnc4_scale", 1.05))
	var mats: Array[ShaderMaterial] = []
	for i in meshes_src.size():
		var part: Dictionary = meshes_src[i]
		if mesh_cache.size() <= i:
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
			mesh_cache.append(surface.commit())

		var p_tier := int(part.get("tech_tier", 1))
		var p_name := str(part.get("name", "")).to_upper()
		var part_vis: bool = (tier < 2) if ("BEFOREUPGRADE" in p_name) else (p_tier <= tier)
		if bd.has("ra3_angle"):
			part_vis = T1Layers.visible_part(p_name, part.get("layer", ""), false, wet, false)
		if not part_vis:
			continue

		var mat := ShaderMaterial.new()
		mat.shader = _get_ghost_3d_shader()
		mat.render_priority = 4
		var pmat: Dictionary = part.get("material", {})
		var df := str(pmat.get("DiffuseTexture", ""))
		if not df.is_empty():
			var dtex := Cnc4BuildingModel.load_mip_texture(folder + df)
			if dtex != null:
				mat.set_shader_parameter("diffuse_map", dtex)
				mat.set_shader_parameter("has_diffuse", true)
			else:
				mat.set_shader_parameter("has_diffuse", false)
		else:
			mat.set_shader_parameter("has_diffuse", false)
		var consts: Dictionary = part.get("native_material", {}).get("constants", {})
		mat.set_shader_parameter("alpha_test", bool(consts.get("AlphaTestEnable", false)) or "SCAFFOLD" in str(part.get("layer", "")))
		mat.set_shader_parameter("model_scale_y", sc)
		if bd.has("ra3_angle") and wet and not p_name.ends_with(".TABLE_WATER"):
			mat.set_shader_parameter("ground_clip_y", -1.0)
		else:
			mat.set_shader_parameter("ground_clip_y", -9999.0)

		var mi := MeshInstance3D.new()
		mi.mesh = mesh_cache[i]
		mi.material_override = mat
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(mi)
		mi.skin = nskin
		mi.skeleton = mi.get_path_to(sk)
		mats.append(mat)

	var entry := {"root": root, "mats": mats}
	_cnc4_cache[key] = entry
	return entry

func _sync_cnc4_ghost(stage, bd: Dictionary, pos: Vector2, ok: bool, facing: int) -> void:
	var tier := clampi(Cnc4Progression.tech_tier(stage.battle, "ally"), 1, 3)
	var wet: bool = bd.has("ra3_angle") and (bool(bd.get("water_bound", false)) or stage.battle.on_water(pos))
	var key := "%s:t%d:w%d" % [str(bd.get("cnc4_model", "")), tier, 1 if wet else 0]
	if _active_cnc4_key != key:
		_hide_cnc4_only()
	var entry := _get_or_build_cnc4_ghost(bd, tier, wet)
	if entry.is_empty():
		return
	_active_cnc4_key = key
	var root: Node3D = entry.root
	root.visible = true

	var nf := Cnc4BuildingModel.normalize_facing(facing if facing >= 0 else Cnc4BuildingModel.DEFAULT_FACING)
	var world_angle: float = T1Layers.angle(bd, nf) if bd.has("ra3_angle") else Cnc4BuildingModel.angle_for_facing(nf)
	var yaw: float = Iso.ANGLE - world_angle
	var sc := float(bd.get("cnc4_scale", 1.05))
	var scale_to_map: float = 1.5 / stage.world_px_per_3d
	var base: Vector3 = stage.world_2d_to_3d(pos, true, 0.06)
	root.transform = Transform3D(Basis(Vector3.UP, yaw).scaled_local(Vector3.ONE * sc * scale_to_map), base)

	var tint := Color(0.62, 1.0, 0.76, 0.76) if ok else Color(1.0, 0.40, 0.36, 0.72)
	var rim := Color(0.35, 1.0, 0.62, 1.0) if ok else Color(1.0, 0.28, 0.25, 1.0)
	for mat: ShaderMaterial in entry.mats:
		mat.set_shader_parameter("ghost_tint", tint)
		mat.set_shader_parameter("rim_color", rim)

func _sync_billboard_ghost(stage, bid: String, bd: Dictionary, pos: Vector2, ok: bool) -> void:
	var img := str(bd.get("id", bid))
	var art: Dictionary = RA2Art.art(img)
	var tex: Texture2D = art.get("detail_tex") if art.get("detail_tex") != null else art.get("tex")
	if tex == null:
		if is_instance_valid(_bb_mesh):
			_bb_mesh.visible = false
		return
	var fsz: Vector2 = RA2Art.frame_size(art)
	var frame_idx := 0
	if WallArt.supported(bd, art):
		var mask := WallArt.mask_at(pos, img, "ally", stage.battle.get_tree().get_nodes_in_group("buildings"))
		frame_idx = WallArt.frame(art, mask, 1.0)
	var frect: Rect2 = RA2Art.src_rect(art, frame_idx)
	var tsz := tex.get_size()
	if tsz.x <= 0.0 or tsz.y <= 0.0 or fsz.x <= 0.0 or frect.size.x <= 0.0:
		if is_instance_valid(_bb_mesh):
			_bb_mesh.visible = false
		return

	if not is_instance_valid(_bb_mesh):
		_bb_mat = ShaderMaterial.new()
		_bb_mat.shader = _get_ghost_bb_shader()
		_bb_mat.render_priority = 4
		_bb_mesh = MeshInstance3D.new()
		_bb_mesh.name = "Ra2BuildGhostQuad3D"
		_bb_mesh.mesh = stage._get_unit_quad()
		_bb_mesh.material_override = _bb_mat
		_bb_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_host_3d.add_child(_bb_mesh)

	var sc := float(art.get("detail_scale", 2.0 if art.get("detail_tex") != null else 1.0))
	var u0 := (frect.position.x * sc) / tsz.x
	var v0 := (frect.position.y * sc) / tsz.y
	var du := (frect.size.x * sc) / tsz.x
	var dv := (frect.size.y * sc) / tsz.y
	var faction := str(bd.get("faction", "allied"))
	var house := HouseColor.player_building_preview_color(faction)
	var tint := Color(0.68, 1.0, 0.78, 0.72) if ok else Color(1.0, 0.42, 0.40, 0.68)
	var fp_off := Vector2.ZERO
	var art_shift := Vector2.ZERO
	if not WallArt.is_wall(bd):
		var fpoly := Building.placement_poly(bd, -1)
		if fpoly.size() >= 3:
			for fp in fpoly:
				fp_off += fp
			fp_off /= float(fpoly.size())
			if not fp_off.is_zero_approx():
				var rot := fp_off.rotated(-Iso.eff_angle())
				art_shift = Vector2(rot.x, rot.y / Building.ART_GROUND_K)
	var foot_px := RA2Art.anchor(art, [0])
	var rad := float(bd.get("radius", 30.0))
	var base_px := (Vector2(-foot_px.x, rad * 0.35 - foot_px.y) if foot_px != Vector2.ZERO else Vector2(-fsz.x * 0.5, -fsz.y * 0.84)) - art_shift
	var anchor_x := (base_px.x + fsz.x * 0.5) / fsz.x
	var anchor_y := -(base_px.y + fsz.y * 0.5) / fsz.y
	_bb_mat.set_shader_parameter("sprite_tex", tex)
	_bb_mat.set_shader_parameter("region_uv", Vector4(u0, v0, du, dv))
	_bb_mat.set_shader_parameter("house_color", Color(house.r, house.g, house.b, 1.0))
	_bb_mat.set_shader_parameter("apply_house_remap", true)
	_bb_mat.set_shader_parameter("tint_color", tint)
	_bb_mat.set_shader_parameter("anchor_x", anchor_x)
	_bb_mat.set_shader_parameter("anchor_y", anchor_y)
	_bb_mat.set_shader_parameter("cam_z_bias", 0.35)

	var w3: float = (fsz.x / stage.world_px_per_3d) * 1.10
	var h3: float = (fsz.y / stage.world_px_per_3d) * 1.10
	_bb_mesh.position = stage.world_2d_to_3d(pos + fp_off, true, 0.08)
	_bb_mesh.scale = Vector3(w3, h3, 1.0)
	_bb_mesh.visible = true

# ------------------------------------------------------------------ 2D Screen-Space Tactical Overlay

var _last_screen_poly := PackedVector2Array()

func draw_ground_overlay(stage, canvas: Control) -> void:
	_last_screen_poly = PackedVector2Array()
	var battle = stage.battle
	if not is_instance_valid(battle) or battle.ended:
		return

	# 1. Build-range territory boundaries (cyan = current buildable reach, green = new reach after placement)
	var brp = battle.build_range_preview
	if brp != null and not brp.edges.is_empty():
		var crev: int = stage._cam_view_rev
		var vrect: Rect2 = stage._vp_container.get_global_rect() if stage._vp_container != null else Rect2()
		if _proj_edges_cam_rev != crev or _proj_edges_rev != brp.edges_rev or _proj_edges_vp_rect != vrect:
			_proj_edges_cache = _project_segments_cached(stage, brp.edges)
			_proj_edges_cam_rev = crev
			_proj_edges_rev = brp.edges_rev
			_proj_edges_vp_rect = vrect
		if not _proj_edges_cache.is_empty():
			canvas.draw_multiline(_proj_edges_cache, Color(0.01, 0.12, 0.18, 0.72), 4.2, true)
			canvas.draw_multiline(_proj_edges_cache, Color(0.30, 0.88, 1.0, 0.90), 2.0, true)
	if brp != null and not brp.expansion_edges.is_empty():
		var crev2: int = stage._cam_view_rev
		var vrect2: Rect2 = stage._vp_container.get_global_rect() if stage._vp_container != null else Rect2()
		if _proj_exp_cam_rev != crev2 or _proj_exp_rev != brp.expansion_edges_rev or _proj_exp_vp_rect != vrect2:
			_proj_exp_cache = _project_segments_cached(stage, brp.expansion_edges)
			_proj_exp_cam_rev = crev2
			_proj_exp_rev = brp.expansion_edges_rev
			_proj_exp_vp_rect = vrect2
		if not _proj_exp_cache.is_empty():
			canvas.draw_multiline(_proj_exp_cache, Color(0.02, 0.16, 0.04, 0.76), 4.2, true)
			canvas.draw_multiline(_proj_exp_cache, Color(0.55, 1.0, 0.35, 0.96), 2.0, true)

	if _last_req.is_empty():
		return

	var mode: String = str(_last_req.mode)
	var bid: String = str(_last_req.bid)
	var bd: Dictionary = _last_req.bd
	var pos: Vector2 = _last_req.pos
	var chk: Dictionary = _last_req.chk
	var ok: bool = bool(chk.get("ok", false))
	var facing: int = int(_last_req.facing)
	var ready: bool = bool(_last_req.ready)
	var col := Color(0.45, 1.0, 0.60) if ok else Color(1.0, 0.42, 0.40)

	# 2. Special range rings (Automatic Mining Station 300-range, Crawler heal aura & build radius)
	if bid == Cnc4Progression.Mining.STATION:
		stage.feedback.draw_ring(stage, canvas, pos, Cnc4Progression.Mining.RANGE, Color(col.r, col.g, col.b, 0.92))
	var heal_r := float(bd.get("crawler_heal_radius", 0.0))
	if heal_r > 0.0:
		stage.feedback.draw_ring(stage, canvas, pos, heal_r, Color(0.32, 0.98, 0.72, 0.65))
	var adj_cells := int(bd.get("adjacent", 0))
	if bd.has("cnc4_model") and adj_cells > 0 and str(bd.get("role", "")) == "hq":
		var br: float = float(adj_cells) * battle.BUILD_GRID + float(bd.get("radius", 68.0))
		stage.feedback.draw_ring(stage, canvas, pos, br, Color(col.r, col.g, col.b, 0.45))

	# 3. Wall chain preview segments
	if mode == "armed_build" and ok and ready and WallArt.is_wall(bd):
		var plan := WallArt.plan(battle, bid, "ally", pos)
		var wall_poly := Building.placement_poly(bd, -1)
		for wp: Vector2 in plan.points:
			_draw_projected_footprint(stage, canvas, wp, wall_poly, Color(0.45, 1.0, 0.60), Vector2i.ONE, Vector2.ZERO, false)

	# 4. Main footprint polygon + terrain-conforming foundation grid cells + corner brackets + crosshair
	var fpoly := Building.placement_poly(bd, facing)
	var fcells := Building.foundation_cells_for_data(bd, facing)
	var fhalf := Building.foundation_half_for_data(bd, facing) * Building.FP_ART_SCALE
	var soviet := mode == "armed_build" and SovietBuild.handles(bid)
	if soviet:
		col = BuildFeedback.ground(ok, Time.get_ticks_msec() - battle.build_feedback_ms)
	_last_screen_poly = _draw_projected_footprint(stage, canvas, pos, fpoly, col, fcells, fhalf, true, soviet)

	# 5. C&C4 / RA3 building front / hangar exit facing arrow + hold-LMB rotation guide
	if bd.has("cnc4_model") and facing >= 0:
		var fwd := Vector2.from_angle(Cnc4BuildingModel.world_angle_for_building(bd, facing))
		var side_v := Vector2(-fwd.y, fwd.x)
		var edge_dist := absf(fwd.x) * fhalf.x + absf(fwd.y) * fhalf.y
		var rotating: bool = battle.is_build_rotating()
		var tip := pos + fwd * (edge_dist + (38.0 if rotating else 28.0))
		var base_c := pos + fwd * (edge_dist + 6.0)
		var half_w := 18.0 if rotating else 14.0
		var acol := Color(0.45, 0.95, 1.0, 0.98) if ok else Color(1.0, 0.55, 0.48, 0.92)
		if rotating:
			var rot_r := maxf(fhalf.x, fhalf.y) + 22.0
			stage.feedback.draw_ring(stage, canvas, pos, rot_r, Color(acol.r, acol.g, acol.b, 0.72))
			if battle._build_rotate_cursor_world.is_finite() and battle._build_rotate_dragged:
				_draw_projected_line(stage, canvas, pos, battle._build_rotate_cursor_world, Color(acol.r, acol.g, acol.b, 0.85), 2.2, 6)
		var arrow_pts := PackedVector2Array([
			_surf(stage, tip, 0.22),
			_surf(stage, base_c + side_v * half_w, 0.22),
			_surf(stage, base_c - side_v * half_w, 0.22),
		])
		if _all_on_screen(arrow_pts):
			canvas.draw_colored_polygon(arrow_pts, acol)
			var outline := PackedVector2Array([arrow_pts[0], arrow_pts[1], arrow_pts[2], arrow_pts[0]])
			canvas.draw_polyline(outline, Color(0.02, 0.06, 0.10, 0.85), 1.8, true)

func draw_caption_overlay(stage, canvas: Control) -> void:
	var battle = stage.battle
	if not is_instance_valid(battle) or battle.ended or _last_req.is_empty() or _last_screen_poly.is_empty():
		return
	var mode: String = str(_last_req.mode)
	var bid: String = str(_last_req.bid)
	var bd: Dictionary = _last_req.bd
	var pos: Vector2 = _last_req.pos
	var chk: Dictionary = _last_req.chk
	var ok: bool = bool(chk.get("ok", false))
	var facing: int = int(_last_req.facing)
	var ready: bool = bool(_last_req.ready)
	var caption := _build_caption_text(battle, mode, bid, bd, pos, chk, facing, ready)
	var cap_col := (Color.AQUAMARINE if ok else Color.SALMON) if mode in ["mcv_site", "mcv_hover"] else (Color(0.45, 1.0, 0.60) if ok else Color(1.0, 0.42, 0.40))
	_draw_caption(stage, canvas, _last_screen_poly, caption, cap_col)

static func _surf(stage, point: Vector2, lift := 0.16) -> Vector2:
	return stage.world_3d_to_screen(stage.world_2d_to_3d(point, true, lift))

static func _all_on_screen(pts: PackedVector2Array) -> bool:
	for p in pts:
		if p.x < -5000.0 or p.y < -5000.0:
			return false
	return true

func _project_segments_cached(stage, segs: PackedVector2Array) -> PackedVector2Array:
	var n := segs.size()
	var projected := PackedVector2Array()
	if n < 2:
		return projected
	var i := 0
	while i + 1 < n:
		var pa := _surf(stage, segs[i], 0.14)
		var pb := _surf(stage, segs[i + 1], 0.14)
		if pa.x > -5000.0 and pb.x > -5000.0:
			projected.append(pa)
			projected.append(pb)
		i += 2
	return projected

func _draw_projected_segments(stage, canvas: Control, segs: PackedVector2Array, bg_col: Color, fg_col: Color) -> void:
	var projected := _project_segments_cached(stage, segs)
	if projected.is_empty():
		return
	canvas.draw_multiline(projected, bg_col, 4.2, true)
	canvas.draw_multiline(projected, fg_col, 2.0, true)

func _draw_projected_line(stage, canvas: Control, a: Vector2, b: Vector2, col: Color, width: float, steps: int = 4) -> void:
	var pts := PackedVector2Array()
	var s := maxi(1, steps)
	for i in range(s + 1):
		var sp := _surf(stage, a.lerp(b, float(i) / float(s)), 0.18)
		if sp.x < -5000.0:
			return
		pts.append(sp)
	if pts.size() >= 2:
		canvas.draw_polyline(pts, col, width, true)

func _draw_projected_footprint(stage, canvas: Control, pos: Vector2, poly: PackedVector2Array, col: Color, fcells: Vector2i, fhalf: Vector2, draw_details: bool, soviet := false) -> PackedVector2Array:
	if poly.size() < 3:
		return PackedVector2Array()
	var screen_poly := PackedVector2Array()
	for p in poly:
		var sp := _surf(stage, pos + p, 0.16)
		if sp.x < -5000.0:
			return PackedVector2Array()
		screen_poly.append(sp)

	if soviet:
		var grid := fcells.max(Vector2i.ONE)
		var rect := Placement.aabb(poly, pos)
		var cell_size := rect.size / Vector2(grid)
		var uv := PackedVector2Array([Vector2.ZERO, Vector2.RIGHT, Vector2.ONE, Vector2.DOWN])
		for y in grid.y:
			for x in grid.x:
				var pts := PackedVector2Array()
				for corner in uv:
					var sp := _surf(stage, rect.position + (Vector2(x,y) + corner) * cell_size, 0.16)
					if sp.x < -5000.0: return PackedVector2Array()
					pts.append(sp)
				canvas.draw_colored_polygon(pts, Color(col, 0.5), uv, BuildFeedback.GRID)
	else:
		canvas.draw_colored_polygon(screen_poly, Color(col.r, col.g, col.b, 0.18))

	# Internal foundation grid cells (subdivided along 3D terrain)
	if draw_details and not soviet and (fcells.x > 1 or fcells.y > 1) and fhalf.x > 1.0 and fhalf.y > 1.0:
		var step_x := (fhalf.x * 2.0) / float(fcells.x)
		var step_y := (fhalf.y * 2.0) / float(fcells.y)
		var gcol := Color(col.r, col.g, col.b, 0.56)
		for ix in range(1, fcells.x):
			var gx := pos.x - fhalf.x + step_x * float(ix)
			_draw_projected_line(stage, canvas, Vector2(gx, pos.y - fhalf.y), Vector2(gx, pos.y + fhalf.y), gcol, 1.4, maxi(2, fcells.y))
		for iy in range(1, fcells.y):
			var gy := pos.y - fhalf.y + step_y * float(iy)
			_draw_projected_line(stage, canvas, Vector2(pos.x - fhalf.x, gy), Vector2(pos.x + fhalf.x, gy), gcol, 1.4, maxi(2, fcells.x))

	# Perimeter outline (subdivided per edge so slopes never cut lines)
	var border_pts := PackedVector2Array()
	for i in poly.size():
		var a := pos + poly[i]
		var b := pos + poly[(i + 1) % poly.size()]
		for s in 4:
			var sp := _surf(stage, a.lerp(b, float(s) / 4.0), 0.18)
			if sp.x > -5000.0:
				border_pts.append(sp)
	if border_pts.size() >= 3:
		border_pts.append(border_pts[0])
		canvas.draw_polyline(border_pts, Color(0.02, 0.05, 0.06, 0.78), 4.4, true)
		canvas.draw_polyline(border_pts, col, 2.2, true)

	if draw_details:
		# Corner L-brackets in world space
		var frect := Placement.aabb(poly, pos)
		var cl := minf(minf(frect.size.x, frect.size.y) * 0.32, 22.0)
		for c in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
			var corner := frect.get_center() + Vector2(c.x * frect.size.x * 0.5, c.y * frect.size.y * 0.5)
			var p0 := _surf(stage, corner, 0.22)
			var px := _surf(stage, corner + Vector2(-c.x * cl, 0.0), 0.22)
			var py := _surf(stage, corner + Vector2(0.0, -c.y * cl), 0.22)
			if p0.x > -5000.0 and px.x > -5000.0:
				canvas.draw_line(p0, px, col, 3.0, true)
			if p0.x > -5000.0 and py.x > -5000.0:
				canvas.draw_line(p0, py, col, 3.0, true)
		# Center crosshair
		var c_screen := _surf(stage, pos, 0.22)
		if c_screen.x > -5000.0:
			canvas.draw_line(c_screen - Vector2(8.0, 0.0), c_screen + Vector2(8.0, 0.0), col, 1.6, true)
			canvas.draw_line(c_screen - Vector2(0.0, 8.0), c_screen + Vector2(0.0, 8.0), col, 1.6, true)

	return screen_poly

func _build_caption_text(battle, mode: String, bid: String, bd: Dictionary, pos: Vector2, chk: Dictionary, facing: int, ready: bool) -> String:
	var ok: bool = bool(chk.get("ok", false))
	var reason := str(chk.get("reason", ""))
	var rotating: bool = battle.is_build_rotating()
	if mode == "mcv_site":
		var mcells := Building.foundation_cells_for_data(bd, facing)
		var fp := (" [%dx%d]" % [mcells.x, mcells.y]) if (mcells.x > 0 and mcells.y > 0) else ("" if str(bd.get("foundation", "")).is_empty() else (" [%s]" % str(bd.get("foundation", ""))))
		var rot := (" · 朝向 %s" % Cnc4BuildingModel.facing_label(facing)) if bd.has("cnc4_model") and facing >= 0 else ""
		var tail := "拖动调向 · 松开左键展开 · 右键取消" if rotating else "左键展开 · 按住左键旋转 · 右键取消"
		return "%s%s%s · %s（%s）" % [str(bd.get("name", "基地车")), fp, rot, "可展开" if ok else reason, tail]
	if mode == "mcv_hover":
		var hcells := Building.foundation_cells_for_data(bd, facing)
		var fp_h := (" [%dx%d]" % [hcells.x, hcells.y]) if (hcells.x > 0 and hcells.y > 0) else ("" if str(bd.get("foundation", "")).is_empty() else (" [%s]" % str(bd.get("foundation", ""))))
		return "%s%s · %s（点击/按 E 可自选展开位置并按住左键旋转）" % [str(bd.get("name", "基地车")), fp_h, "当前位置可展开" if ok else reason]

	var rot_lbl := ""
	if bd.has("cnc4_model") and facing >= 0:
		rot_lbl = (" · 朝向 %s（拖动调向 · 松开左键放置 · 右键取消）" % Cnc4BuildingModel.facing_label(facing)) if rotating else (" · 按住左键旋转(%s)" % Cnc4BuildingModel.facing_label(facing))
	var pad: Dictionary = battle.refinery_pad(bid, pos)
	if not pad.is_empty() and pos.is_equal_approx(pad.pos):
		rot_lbl = " · 已吸附矿口"
	var caption := "%s%s · %s" % [str(bd.get("name", bid)), rot_lbl, "可放置" if ok else reason]
	if bid == Cnc4Progression.Mining.STATION:
		caption += " · 300 采矿范围"
	caption += " · 青：当前范围"
	if ok and BuildRangePreview.provides_range(bd):
		caption += " · 绿：落成后新增"
	elif not BuildRangePreview.provides_range(bd):
		caption += " · 不扩展建造范围"
	if WallArt.is_wall(bd) and ready:
		var plan := WallArt.plan(battle, bid, "ally", pos)
		caption += " · 共 %d 段 / 补齐费用 %d" % [1 + plan.points.size(), plan.cost]
		if not plan.reason.is_empty():
			caption += " · " + str(plan.reason)
	return caption

func _draw_caption(stage, canvas: Control, screen_poly: PackedVector2Array, text: String, col: Color) -> void:
	var bounds := Placement.aabb(screen_poly)
	var font := ThemeDB.fallback_font
	var text_size := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 15)
	var box_size := Vector2(text_size.x + 20.0, 28.0)
	var view_size := canvas.get_viewport_rect().size
	var max_x := maxf(8.0, view_size.x - 282.0 - box_size.x)
	var at := Vector2(bounds.get_center().x - box_size.x * 0.5, bounds.end.y + 10.0)
	at.x = clampf(at.x, 8.0, max_x)
	at.y = clampf(at.y, 8.0, maxf(8.0, view_size.y - box_size.y - 8.0))
	canvas.draw_style_box(UiKit.panel_style(Color(0.035, 0.05, 0.07, 0.94), col.darkened(0.45), 4), Rect2(at, box_size))
	canvas.draw_string(font, at + Vector2(10.0, 20.0), text, HORIZONTAL_ALIGNMENT_LEFT, -1, 15, col)
