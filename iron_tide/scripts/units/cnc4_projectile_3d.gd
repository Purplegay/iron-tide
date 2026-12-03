class_name Cnc4Projectile3D
extends Node2D
## Native C&C4 3D projectile renderer supporting:
## - GDIRocketMedium / GDIRocketMedium_Veteran (Orca, Missile Turret, Talon, Sandstorm, Commando, Support Crawler)
## - FXGDICANNON / FXGDICANNON_VETERAN 3-plane crossed 3D glowing bolt (Zone Trooper, Hunter, Commando, Mammoth, Guardian, Crawlers)
## - FXSONICPROJECTILE crossed 3D crescent sonic shockwave shell (Shockwave, Mastodon)
## Modeled directly on RA3's ra3_neutron_projectile.gd 3D SubViewport architecture.

const ROOT := "res://assets/cnc4/gdi/fx3d/"
const ADD_2D_SHADER = preload("res://shaders/cnc4_fx_additive.gdshader")
const FX_RES = preload("res://scripts/units/ra3_fx_resolution.gd")
## Native C&C4 3D projectile scale factors (calibrated against unit hull cnc4_scale ~0.78..1.02).
## Rocket mesh spans X in [-25.5, +5.4], so center offset shifts it onto camera origin to eliminate tail clipping.
const ROCKET_SCALE := 0.82
const ROCKET_SCALE_LIGHT := 0.66
const ROCKET_CENTER_OFFSET := Vector3(10.0, 0.0, 0.0)
const CANNON_SCALE_LIGHT := 0.42
const CANNON_SCALE_MEDIUM := 0.58
const CANNON_SCALE_HEAVY := 0.74
const SONIC_SCALE_MEDIUM := 0.42
const SONIC_SCALE_HEAVY := 0.56
static var _cache: Dictionary = {}
static var _fx_shader: Shader
static var _fx_alpha_shader: Shader
static var _add_2d_mat: ShaderMaterial
static var _premul_2d_mat: ShaderMaterial

## Spatial shader for additive-composited 3D SubViewport FX (rocket flame, cannon bolt).
## Strips dark gray/black halo pixels in EA PNGs (e.g. FXGDICannonFlash.png) cleanly while
## preserving full RGB saturation for 2D blend_add compositing (mathematically zero dark outline).
static func _get_fx_shader() -> Shader:
	if _fx_shader == null:
		_fx_shader = Shader.new()
		_fx_shader.code = """shader_type spatial;
render_mode unshaded, cull_disabled, blend_add, depth_draw_never;
uniform sampler2D albedo_tex : source_color, filter_linear_mipmap;
uniform vec4 tint : source_color = vec4(1.0);
void fragment() {
	vec4 c = texture(albedo_tex, UV);
	float luma = max(c.r, max(c.g, c.b));
	float mask = smoothstep(0.08, 0.30, luma) * c.a;
	if (mask < 0.01) {
		discard;
	}
	ALBEDO = c.rgb * tint.rgb;
	ALPHA = clamp(mask * tint.a, 0.0, 1.0);
}
"""
	return _fx_shader

## Spatial shader for glowing FX meshes embedded inside an alpha-blended unit SubViewport
## (e.g. FXSTROBE navigation lights). Keeps ALBEDO un-darkened and ties ALPHA strictly to high
## luminance so outer fringe pixels never darken bright terrain behind the unit.
static func _get_alpha_fx_shader() -> Shader:
	if _fx_alpha_shader == null:
		_fx_alpha_shader = Shader.new()
		_fx_alpha_shader.code = """shader_type spatial;
render_mode unshaded, cull_disabled, blend_add, depth_draw_never;
uniform sampler2D albedo_tex : source_color, filter_linear_mipmap;
uniform vec4 tint : source_color = vec4(1.0);
void fragment() {
	vec4 c = texture(albedo_tex, UV);
	float luma = max(c.r, max(c.g, c.b));
	float mask = smoothstep(0.18, 0.45, luma) * c.a;
	if (mask < 0.02) {
		discard;
	}
	vec3 bright = (c.rgb / max(luma, 0.001)) * tint.rgb;
	ALBEDO = bright;
	ALPHA = clamp(mask * luma * tint.a, 0.0, 1.0);
}
"""
	return _fx_alpha_shader

static func _get_add_2d_mat() -> ShaderMaterial:
	if _add_2d_mat == null:
		_add_2d_mat = ShaderMaterial.new()
		_add_2d_mat.shader = ADD_2D_SHADER
		_add_2d_mat.set_shader_parameter("tint", Color.WHITE)
		_add_2d_mat.set_shader_parameter("boost", 1.30)
	return _add_2d_mat

static func _get_premul_2d_mat() -> ShaderMaterial:
	if _premul_2d_mat == null:
		var sh := Shader.new()
		sh.code = """shader_type canvas_item;
render_mode blend_premul_alpha, unshaded;
void fragment() {
	COLOR = texture(TEXTURE, UV) * COLOR;
}
"""
		_premul_2d_mat = ShaderMaterial.new()
		_premul_2d_mat.shader = sh
	return _premul_2d_mat

var _shot
var _viewport: SubViewport
var _space: Node3D
var _model: Node3D
var _camera: Camera3D
var _light: OmniLight3D
var _fx_node: Node2D
var _fx_viewport: SubViewport
var _fx_space: Node3D
var _fx_model: Node3D
var _fx_camera: Camera3D
var _draw_size := 64.0
var _accum := 0.0
var _last_heading := INF
var _last_iso_angle := INF
var _kind := "rocket"

static func calibrated_scale(shot, original: float) -> float:
	if not is_instance_valid(shot) or shot.cnc4_visual.is_empty():
		return original
	var profile: Dictionary = shot.cnc4_visual
	var native_scale := float(profile.scale)
	match profile.model:
		"GDI_CondorBomb", "FXGDIArtilleryProjectile": return native_scale
		"GDIRocketMedium": return minf(0.82, native_scale)
		"FXSonicProjectile": return minf(original, native_scale * 0.82)
		"FXGDICannon": return minf(original, native_scale * 0.82)
	return original

static func attach(projectile, kind := "rocket", veteran := false) -> Cnc4Projectile3D:
	if projectile == null or DisplayServer.get_name() == "headless":
		return null
	var node := Cnc4Projectile3D.new()
	node._shot = projectile
	node._kind = kind
	projectile.add_child(node)
	var pack_id := "sonic_projectile" if kind == "sonic" else (("cannon_bolt_vet" if veteran else "cannon_bolt") if kind == "cannon" else ("rocket_medium_vet" if veteran else "rocket_medium"))
	if kind in ["artillery_shell", "condor_bomb"]:
		pack_id = kind
	node._build(pack_id, veteran)
	return node

static func _load_model(pack_id: String) -> Dictionary:
	if _cache.has(pack_id):
		return _cache[pack_id]
	var path := ROOT + pack_id + ".json"
	if pack_id=="mining_drone": path="res://assets/cnc4/gdi/C4GDI_MINING_DRONE/skin.json"
	if not AssetIO.has_json(path):
		return {}
	var doc: Dictionary = AssetIO.load_json(path, {})
	if pack_id=="mining_drone": doc["pieces"]=doc.meshes
	var meshes: Array[ArrayMesh] = []
	for p: Dictionary in doc.get("pieces", []):
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		var verts := PackedVector3Array()
		var nrms := PackedVector3Array()
		var uvs := PackedVector2Array()
		var va: Array = p.vertices
		var na: Array = p.normals
		var ua: Array = p.uv
		for i in range(0, va.size(), 3):
			verts.append(Vector3(float(va[i]), float(va[i + 1]), float(va[i + 2])))
			nrms.append(Vector3(float(na[i]), float(na[i + 1]), float(na[i + 2])).normalized())
		for i in range(0, ua.size(), 2):
			uvs.append(Vector2(float(ua[i]), float(ua[i + 1])))
		var idx := PackedInt32Array()
		var ia: Array = p.indices
		for i in range(0, ia.size(), 3):
			idx.append_array([int(ia[i]), int(ia[i + 2]), int(ia[i + 1])])
		arrays[Mesh.ARRAY_VERTEX] = verts
		arrays[Mesh.ARRAY_NORMAL] = nrms
		arrays[Mesh.ARRAY_TEX_UV] = uvs
		arrays[Mesh.ARRAY_INDEX] = idx
		var am := ArrayMesh.new()
		am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		meshes.append(am)
	var entry := {"doc": doc, "meshes": meshes}
	_cache[pack_id] = entry
	return entry

func _build(pack_id: String, veteran: bool) -> void:
	var pack := _load_model(pack_id)
	if pack.is_empty():
		queue_free()
		return
	var is_cannon := (_kind == "cannon")
	var is_sonic := (_kind == "sonic")
	var is_additive_fx := is_cannon or is_sonic
	var sc := ROCKET_SCALE
	if is_cannon:
		sc = CANNON_SCALE_MEDIUM
		if is_instance_valid(_shot) and str(_shot.cnc4_fx) in ["trooper_cannon", "commando_cannon", "rail_rifle"]:
			sc = CANNON_SCALE_LIGHT
		elif is_instance_valid(_shot) and str(_shot.cnc4_fx) in ["guardian_cannon", "artillery_cannon"]:
			sc = CANNON_SCALE_HEAVY
	elif is_sonic:
		sc = SONIC_SCALE_HEAVY if (is_instance_valid(_shot) and str(_shot.cnc4_fx) == "sonic_heavy") else SONIC_SCALE_MEDIUM
	elif is_instance_valid(_shot) and str(_shot.cnc4_fx) == "commando_rocket":
		sc = ROCKET_SCALE_LIGHT
	sc = calibrated_scale(_shot, sc)
	_draw_size = (88.0 if sc >= SONIC_SCALE_HEAVY - 0.01 else 72.0) if is_sonic else (clampf(ceilf(48.0 * sc * 1.5 / 8.0) * 8.0, 48.0, 72.0) if is_cannon else 64.0)
	if is_additive_fx:
		material = _get_add_2d_mat()
	else:
		# Opaque rocket body rendered with MSAA_4X over transparent_bg uses premultiplied alpha
		# to eliminate dark MSAA fringe, while its glowing 3D flame renders via a separate pure
		# blend_add pass so bright flame fringes can never darken terrain into a dark outline.
		material = _get_premul_2d_mat()
	_viewport = SubViewport.new()
	_viewport.size = Vector2i(128, 128)
	_viewport.transparent_bg = true
	_viewport.own_world_3d = true
	_viewport.msaa_3d = Viewport.MSAA_DISABLED if is_additive_fx else Viewport.MSAA_4X
	_viewport.render_target_update_mode = SubViewport.UPDATE_ONCE
	add_child(_viewport)

	_space = Node3D.new()
	_viewport.add_child(_space)
	_model = Node3D.new()
	_model.scale = Vector3.ONE * sc
	_space.add_child(_model)

	var light_root := Node3D.new()
	_viewport.add_child(light_root)
	_camera = Camera3D.new()
	_camera.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	light_root.add_child(_camera)
	_camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	_camera.size = _draw_size / 1.5
	_camera.position = Vector3(0, 46, 80)
	_camera.rotation_degrees.x = -30
	if not is_additive_fx:
		preload("res://scripts/units/ra3_lighting.gd").install(light_root)

	var pieces: Array = pack.doc.pieces
	var meshes: Array = pack.meshes
	for i in pieces.size():
		var p: Dictionary = pieces[i]
		var mi := MeshInstance3D.new()
		mi.mesh = meshes[i]
		var pmat: Dictionary = p.get("material", {})
		var is_fx := is_additive_fx or pmat.has("Texture_0")
		var tex_key := "Texture_0" if pmat.has("Texture_0") else ("DiffuseTexture" if pmat.has("DiffuseTexture") else "")
		var tex: Texture2D = Cnc4BuildingModel.load_mip_texture(ROOT + str(pmat[tex_key])) if not tex_key.is_empty() else null
		if is_fx:
			var smat := ShaderMaterial.new()
			smat.shader = _get_fx_shader()
			if tex != null:
				smat.set_shader_parameter("albedo_tex", tex)
			if is_sonic:
				# EA GDISonicProjectile / GDIVehiclePSonicShell: electric ice-blue crescent wave / Veteran violet-magenta
				smat.set_shader_parameter("tint", Color(0.96, 0.42, 1.0, 1.0) if veteran else Color(0.72, 0.90, 1.0, 1.0))
			elif is_cannon:
				# EA GDICannonProjectiles.xml: cobalt blue (0.15, 0.07, 0.86) / Veteran purple-blue (0.5, 0.0, 1.0)
				smat.set_shader_parameter("tint", Color(0.88, 0.62, 1.0, 1.0) if veteran else Color(0.58, 0.88, 1.0, 1.0))
			else:
				# EA GDIROCKETMEDIUM / _VETERAN: cobalt ice-blue (0.23, 0.26, 0.99) / Veteran electric violet (0.81, 0.23, 1.0)
				smat.set_shader_parameter("tint", Color(0.88, 0.56, 1.0, 1.0) if veteran else Color(0.52, 0.86, 1.0, 1.0))
			mi.material_override = smat
		else:
			var mat := StandardMaterial3D.new()
			mat.cull_mode = BaseMaterial3D.CULL_DISABLED
			if tex != null:
				mat.albedo_texture = tex
			mat.metallic = 0.45
			mat.roughness = 0.35
			mat.emission_enabled = true
			mat.emission = Color(0.18, 0.32, 0.55)
			mat.emission_energy_multiplier = 0.65
			mi.material_override = mat
		if _kind == "rocket":
			mi.position = ROCKET_CENTER_OFFSET
		if is_fx and not is_additive_fx:
			_ensure_fx_pass(sc)
			_fx_model.add_child(mi)
		else:
			_model.add_child(mi)

	if _kind == "rocket":
		_light = OmniLight3D.new()
		_light.omni_range = 45.0
		_light.light_color = Color(0.72, 0.36, 1.0) if veteran else Color(0.45, 0.82, 1.0)
		_light.light_energy = 2.6
		_light.position = Vector3(-2.0, 0.0, 0.0)
		_model.add_child(_light)
	_sample()

func _ensure_fx_pass(sc: float) -> void:
	if _fx_viewport != null:
		return
	_fx_viewport = SubViewport.new()
	_fx_viewport.size = Vector2i(96, 96)
	_fx_viewport.transparent_bg = true
	_fx_viewport.own_world_3d = true
	_fx_viewport.msaa_3d = Viewport.MSAA_DISABLED
	_fx_viewport.render_target_update_mode = SubViewport.UPDATE_ONCE
	add_child(_fx_viewport)

	_fx_space = Node3D.new()
	_fx_viewport.add_child(_fx_space)
	_fx_model = Node3D.new()
	_fx_model.scale = Vector3.ONE * sc
	_fx_space.add_child(_fx_model)

	var cam_root := Node3D.new()
	_fx_viewport.add_child(cam_root)
	_fx_camera = Camera3D.new()
	_fx_camera.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	cam_root.add_child(_fx_camera)
	_fx_camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	_fx_camera.size = _draw_size / 1.5
	_fx_camera.position = Vector3(0, 46, 80)
	_fx_camera.rotation_degrees.x = -30

	var overlay := _AdditiveOverlay.new()
	overlay.host = self
	overlay.material = _get_add_2d_mat()
	overlay.z_index = 1
	add_child(overlay)
	_fx_node = overlay

func _ready() -> void:
	_sample()

func _sample() -> void:
	if not is_instance_valid(_shot) or _space == null or _model == null:
		return
	var heading := (_shot._heading as Vector2).angle() if _shot._heading is Vector2 else float(_shot._heading)
	var iso_ang := Iso.eff_angle()
	var pitch_z := clampf(-float(_shot._arc_z) * 0.008, -0.35, 0.35)
	_last_heading = heading
	_last_iso_angle = iso_ang
	_space.rotation.y = iso_ang
	_model.rotation.y = -heading
	_model.rotation.z = pitch_z
	FX_RES.update(self, _viewport, _draw_size, 128)
	var upd := SubViewport.UPDATE_ONCE if _shot.visible else SubViewport.UPDATE_DISABLED
	_viewport.render_target_update_mode = upd
	if _fx_viewport != null and _fx_space != null and _fx_model != null:
		_fx_space.rotation.y = iso_ang
		_fx_model.rotation.y = -heading
		_fx_model.rotation.z = pitch_z
		FX_RES.update(self, _fx_viewport, _draw_size, 96)
		_fx_viewport.render_target_update_mode = upd
		if _fx_node != null:
			_fx_node.queue_redraw()
	queue_redraw()

func _process(delta: float) -> void:
	if not is_instance_valid(_shot):
		queue_free()
		return
	if get_tree().paused:
		return
	var heading := (_shot._heading as Vector2).angle() if _shot._heading is Vector2 else float(_shot._heading)
	var turned := not is_finite(_last_heading) or absf(angle_difference(_last_heading, heading)) > 0.015 or not is_equal_approx(_last_iso_angle, Iso.eff_angle())
	_accum += delta
	if not turned and _accum < 1.0 / 30.0:
		return
	_accum = 0.0
	_sample()

func _draw() -> void:
	if _viewport == null:
		return
	Iso.begin(self)
	var lift := -float(_shot.presentation_lift(0.0)) if is_instance_valid(_shot) else 0.0
	draw_texture_rect(_viewport.get_texture(), Rect2(Vector2(-_draw_size * 0.5, -_draw_size * 0.5 + lift), Vector2(_draw_size, _draw_size)), false)

class _AdditiveOverlay extends Node2D:
	var host: Cnc4Projectile3D
	func _draw() -> void:
		if host == null or not is_instance_valid(host) or host._fx_viewport == null:
			return
		Iso.begin(self)
		var lift := -float(host._shot.presentation_lift(0.0)) if is_instance_valid(host._shot) else 0.0
		var sz := host._draw_size
		draw_texture_rect(host._fx_viewport.get_texture(), Rect2(Vector2(-sz * 0.5, -sz * 0.5 + lift), Vector2(sz, sz)), false)
