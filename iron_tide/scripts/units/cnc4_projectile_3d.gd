class_name Cnc4Projectile3D
extends Node2D
## Native C&C4 3D projectile renderer supporting:
## - GDIRocketMedium / GDIRocketMedium_Veteran (Orca, Missile Turret, Support Crawler)
## - FXGDICANNON / FXGDICANNON_VETERAN 3-plane crossed 3D glowing bolt (Zone Trooper, Hunter Tank, Guardian Cannon, Crawlers)
## Modeled directly on RA3's ra3_neutron_projectile.gd 3D SubViewport architecture.

const ROOT := "res://assets/cnc4/gdi/fx3d/"
const ADD_2D_SHADER = preload("res://shaders/cnc4_fx_additive.gdshader")
static var _cache: Dictionary = {}
static var _fx_shader: Shader
static var _add_2d_mat: ShaderMaterial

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
	float mask = smoothstep(0.05, 0.24, luma) * c.a;
	if (mask < 0.01) {
		discard;
	}
	ALBEDO = c.rgb * tint.rgb * mask;
	ALPHA = clamp(mask * tint.a * 1.45, 0.0, 1.0);
}
"""
	return _fx_shader

static func _get_add_2d_mat() -> ShaderMaterial:
	if _add_2d_mat == null:
		_add_2d_mat = ShaderMaterial.new()
		_add_2d_mat.shader = ADD_2D_SHADER
		_add_2d_mat.set_shader_parameter("tint", Color.WHITE)
		_add_2d_mat.set_shader_parameter("boost", 1.30)
	return _add_2d_mat

var _shot
var _viewport: SubViewport
var _space: Node3D
var _model: Node3D
var _camera: Camera3D
var _light: OmniLight3D
var _draw_size := 64.0
var _accum := 0.0
var _kind := "rocket"

static func attach(projectile, kind := "rocket", veteran := false) -> Cnc4Projectile3D:
	if projectile == null or DisplayServer.get_name() == "headless":
		return null
	var node := Cnc4Projectile3D.new()
	node._shot = projectile
	node._kind = kind
	projectile.add_child(node)
	var pack_id := ("cannon_bolt_vet" if veteran else "cannon_bolt") if kind == "cannon" else ("rocket_medium_vet" if veteran else "rocket_medium")
	node._build(pack_id, veteran)
	return node

static func _load_model(pack_id: String) -> Dictionary:
	if _cache.has(pack_id):
		return _cache[pack_id]
	var path := ROOT + pack_id + ".json"
	if not FileAccess.file_exists(path):
		return {}
	var doc: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(path))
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
	_draw_size = 72.0 if is_cannon else 64.0
	if is_cannon:
		material = _get_add_2d_mat()
	_viewport = SubViewport.new()
	_viewport.size = Vector2i(128, 128)
	_viewport.transparent_bg = true
	_viewport.own_world_3d = true
	_viewport.msaa_3d = Viewport.MSAA_4X
	_viewport.render_target_update_mode = SubViewport.UPDATE_ONCE
	add_child(_viewport)

	_space = Node3D.new()
	_viewport.add_child(_space)
	_model = Node3D.new()
	var sc := 0.85 if is_cannon else 1.65
	if is_cannon and is_instance_valid(_shot) and str(_shot.cnc4_fx) in ["trooper_cannon", "rail_rifle"]:
		sc = 0.58
	elif is_cannon and is_instance_valid(_shot) and str(_shot.cnc4_fx) in ["guardian_cannon", "artillery_cannon"]:
		sc = 1.08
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
	preload("res://scripts/units/ra3_lighting.gd").install(light_root)

	var pieces: Array = pack.doc.pieces
	var meshes: Array = pack.meshes
	for i in pieces.size():
		var p: Dictionary = pieces[i]
		var mi := MeshInstance3D.new()
		mi.mesh = meshes[i]
		var pmat: Dictionary = p.get("material", {})
		var is_fx := is_cannon or pmat.has("Texture_0") or ("FX" in str(p.get("name", "")).to_upper())
		var tex_key := "Texture_0" if pmat.has("Texture_0") else ("DiffuseTexture" if pmat.has("DiffuseTexture") else "")
		var tex: Texture2D = Cnc4BuildingModel.load_mip_texture(ROOT + str(pmat[tex_key])) if not tex_key.is_empty() else null
		if is_fx:
			var smat := ShaderMaterial.new()
			smat.shader = _get_fx_shader()
			if tex != null:
				smat.set_shader_parameter("albedo_tex", tex)
			if is_cannon:
				# EA GDICannonProjectiles.xml: cobalt blue (0.15, 0.07, 0.86) / Veteran purple-blue (0.5, 0.0, 1.0)
				smat.set_shader_parameter("tint", Color(0.88, 0.62, 1.0, 1.0) if veteran else Color(0.58, 0.88, 1.0, 1.0))
			else:
				smat.set_shader_parameter("tint", Color(0.55, 0.85, 1.0, 0.95))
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
		_model.add_child(mi)

	_light = OmniLight3D.new()
	_light.omni_range = 52.0 if is_cannon else 45.0
	_light.light_color = (Color(0.50, 0.15, 1.0) if veteran else Color(0.15, 0.38, 1.0)) if is_cannon else Color(0.45, 0.82, 1.0)
	_light.light_energy = 3.2 if is_cannon else 2.6
	_light.position = Vector3(-4.0, 0.0, 0.0)
	_model.add_child(_light)
	_sample()

func _sample() -> void:
	if not is_instance_valid(_shot) or _space == null or _model == null:
		return
	var heading := (_shot._heading as Vector2).angle() if _shot._heading is Vector2 else float(_shot._heading)
	_space.rotation.y = Iso.eff_angle()
	_model.rotation.y = -heading
	_model.rotation.z = clampf(-float(_shot._arc_z) * 0.008, -0.35, 0.35)
	_viewport.render_target_update_mode = SubViewport.UPDATE_ONCE if _shot.visible else SubViewport.UPDATE_DISABLED
	queue_redraw()

func _process(delta: float) -> void:
	if not is_instance_valid(_shot):
		queue_free()
		return
	if get_tree().paused:
		return
	_accum += delta
	if _accum < 1.0 / 30.0:
		return
	_accum = 0.0
	_sample()

func _draw() -> void:
	if _viewport == null:
		return
	Iso.begin(self)
	var lift := -float(_shot.presentation_lift(0.0)) if is_instance_valid(_shot) else 0.0
	draw_texture_rect(_viewport.get_texture(), Rect2(Vector2(-_draw_size * 0.5, -_draw_size * 0.5 + lift), Vector2(_draw_size, _draw_size)), false)
