extends Node2D
## Standalone true-3D material & lighting showcase for C&C4 GDI vs RA3 reference models.
## Renders inside a clean isometric SubViewport gallery (zero Battle/GameData dependency) so
## shaders, normal/spec maps, cubemap reflections, self-shadows, OmniLight3D flashes, and
## translucent 3D shield dome can be inspected side-by-side on real GPU.

const CNC4_SHADER = preload("res://shaders/cnc4_object_gdi.gdshader")
const CNC4_SHIELD_SHADER = preload("res://shaders/cnc4_shield_3d.gdshader")
const RA3_SHADER = preload("res://shaders/ra3_object_surface.gdshader")
const GDI_ENV_CUBE = preload("res://assets/cnc4/gdi/GDI_ENV_cube.dds")
const METAL_ENV_CUBE = preload("res://assets/ra3/EVDefault.dds")
const LIGHTING_SCRIPT = preload("res://scripts/units/ra3_lighting.gd")

const OUT_PATH := "C:/Users/admin/IronTide/refs/cnc4-gdi/visual-check-3dfx/gdi_material_showcase.png"

var _frames := 0
var _entries: Array[Dictionary] = []

static func _load_mip(path: String) -> Texture2D:
	var tex: Texture2D = load(path)
	if tex != null:
		var img := tex.get_image()
		if img != null and not img.is_empty():
			if img.is_compressed():
				img.decompress()
			if not img.has_mipmaps():
				img.generate_mipmaps()
			return ImageTexture.create_from_image(img)
	return tex

static func _build_mesh(part: Dictionary) -> ArrayMesh:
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
	var uv2 := PackedVector2Array()
	uv2.resize(verts.size())
	uv2.fill(Vector2.ZERO)
	arrays[Mesh.ARRAY_TEX_UV2] = uv2
	arrays[Mesh.ARRAY_INDEX] = indices
	arrays[Mesh.ARRAY_BONES] = PackedInt32Array(part.bones)
	arrays[Mesh.ARRAY_WEIGHTS] = PackedFloat32Array(part.weights)
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	var st := SurfaceTool.new()
	st.create_from(mesh, 0)
	st.generate_tangents()
	return st.commit()

static func _setup_lights_uniforms(mat: ShaderMaterial, map_angle: float) -> void:
	var src: Dictionary = LIGHTING_SCRIPT.source
	var dirs := PackedVector3Array()
	var cols := PackedVector3Array()
	var amb := Vector3.ZERO
	for row: Dictionary in src.lights:
		var ray: Array = row.LightPos
		dirs.append(-Vector3(float(ray[0]), float(ray[2]), -float(ray[1])).normalized())
		cols.append(Vector3(float(row.Diffuse[0]), float(row.Diffuse[1]), float(row.Diffuse[2])))
		amb += Vector3(float(row.Ambient[0]), float(row.Ambient[1]), float(row.Ambient[2]))
	mat.set_shader_parameter("light_directions", dirs)
	mat.set_shader_parameter("light_colors", cols)
	mat.set_shader_parameter("ambient_light", amb)
	mat.set_shader_parameter("occluded_light", src.occluded_luminance_scale)
	mat.set_shader_parameter("world_to_map", Basis(Vector3.UP, -map_angle))

func _add_card(title: String, folder: String, is_cnc4: bool, col: Color, yaw_deg: float, cam_size: float, cell: Rect2, extra := {}) -> void:
	var vp := SubViewport.new()
	vp.size = Vector2i(640, 640)
	vp.transparent_bg = true
	vp.own_world_3d = true
	vp.msaa_3d = Viewport.MSAA_4X
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(vp)

	var world := Node3D.new()
	vp.add_child(world)
	var hull := Node3D.new()
	hull.rotation.y = deg_to_rad(yaw_deg)
	world.add_child(hull)

	var skin_doc: Dictionary = AssetIO.load_json(folder + "skin.json", {})
	var sk := Skeleton3D.new()
	hull.add_child(sk)
	var nskin := Skin.new()
	var globals: Array[Transform3D] = []
	for i in skin_doc.bones.size():
		var b: Dictionary = skin_doc.bones[i]
		var q: Array = b.rotation
		var p: Array = b.position
		var rest := Transform3D(Basis(Quaternion(float(q[0]), float(q[1]), float(q[2]), float(q[3])).normalized()), Vector3(float(p[0]), float(p[1]), float(p[2])))
		sk.add_bone(str(b.name))
		sk.set_bone_parent(i, int(b.parent))
		sk.set_bone_rest(i, rest)
		var g := globals[int(b.parent)] * rest if int(b.parent) >= 0 else rest
		globals.append(g)
		nskin.add_bind(i, g.affine_inverse())
	sk.reset_bone_poses()

	var map_angle := 0.0
	for part: Dictionary in skin_doc.meshes:
		if not part.material.has("DiffuseTexture"):
			continue
		var mesh := _build_mesh(part)
		var mat := ShaderMaterial.new()
		if is_cnc4:
			mat.shader = CNC4_SHADER
			mat.set_shader_parameter("environment_map", GDI_ENV_CUBE)
			mat.set_shader_parameter("metal_env_map", METAL_ENV_CUBE)
			mat.set_shader_parameter("scroll_map", _load_mip("res://assets/cnc4/gdi/GDI_Scroll.png"))
			mat.set_shader_parameter("has_normal_map", part.material.has("NormalMap"))
			mat.set_shader_parameter("has_surface_map", part.material.has("SpecMap"))
			mat.set_shader_parameter("bloom_intensity", 1.55)
			mat.set_shader_parameter("flow_time", 1.2)
		else:
			mat.shader = RA3_SHADER
			mat.set_shader_parameter("environment_map", METAL_ENV_CUBE)
			mat.set_shader_parameter("alpha_test", false)
		_setup_lights_uniforms(mat, map_angle)
		for pair in [["DiffuseTexture", "diffuse_map"], ["NormalMap", "normal_map"], ["SpecMap", "surface_map"]]:
			if part.material.has(pair[0]):
				mat.set_shader_parameter(pair[1], _load_mip(folder + str(part.material[pair[0]])))
		mat.set_shader_parameter("house_color", col)
		var mi := MeshInstance3D.new()
		mi.mesh = mesh
		mi.material_override = mat
		hull.add_child(mi)
		mi.skin = nskin
		mi.skeleton = mi.get_path_to(sk)

	if bool(extra.get("shield", false)):
		var shield_json := "res://assets/cnc4/gdi/fx3d/crawler_def_shield.json"
		var sm: Mesh = null
		if FileAccess.file_exists(shield_json):
			var doc: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(shield_json))
			var pieces: Array = doc.get("pieces", [])
			if not pieces.is_empty():
				var sp: Dictionary = pieces[0]
				var sarr := []
				sarr.resize(Mesh.ARRAY_MAX)
				var sv := PackedVector3Array()
				var sn := PackedVector3Array()
				var suv := PackedVector2Array()
				for j in range(0, sp.vertices.size(), 3):
					sv.append(Vector3(sp.vertices[j], sp.vertices[j + 1], sp.vertices[j + 2]))
					sn.append(Vector3(sp.normals[j], sp.normals[j + 1], sp.normals[j + 2]).normalized())
				for j in range(0, sp.uv.size(), 2):
					suv.append(Vector2(sp.uv[j], sp.uv[j + 1]))
				var sind := PackedInt32Array()
				for j in range(0, sp.indices.size(), 3):
					sind.append_array([int(sp.indices[j]), int(sp.indices[j + 2]), int(sp.indices[j + 1])])
				sarr[Mesh.ARRAY_VERTEX] = sv
				sarr[Mesh.ARRAY_NORMAL] = sn
				sarr[Mesh.ARRAY_TEX_UV] = suv
				sarr[Mesh.ARRAY_INDEX] = sind
				var am := ArrayMesh.new()
				am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, sarr)
				sm = am
		if sm != null:
			var sh_mat := ShaderMaterial.new()
			sh_mat.shader = CNC4_SHIELD_SHADER
			sh_mat.set_shader_parameter("env_tex", _load_mip("res://assets/cnc4/gdi/fx3d/FXAbaloneEnv3.png"))
			sh_mat.set_shader_parameter("shield_tex", _load_mip("res://assets/cnc4/gdi/fx3d/FXShieldBlue.png"))
			sh_mat.set_shader_parameter("shield_alpha", 0.76)
			sh_mat.set_shader_parameter("flow_time", 1.4)
			var sh_node := MeshInstance3D.new()
			sh_node.mesh = sm
			sh_node.material_override = sh_mat
			sh_node.scale = Vector3(0.50, 0.44, 0.46)
			sh_node.position = Vector3(0.0, 12.0, 0.0)
			sh_node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			hull.add_child(sh_node)

	if bool(extra.get("muzzle_light", false)):
		var fl := OmniLight3D.new()
		fl.omni_range = 140.0
		fl.light_color = extra.get("light_color", Color(1.0, 0.72, 0.28))
		fl.light_energy = 4.2
		fl.position = Vector3(36.0, 26.0, 14.0)
		hull.add_child(fl)

	var rig_light = LIGHTING_SCRIPT.install(world)
	rig_light.rotation.y = map_angle
	if rig_light != null and not rig_light.lights.is_empty():
		var sun: DirectionalLight3D = rig_light.lights[0]
		sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
		sun.directional_shadow_max_distance = float(extra.get("shadow_dist", 160.0))
		sun.shadow_bias = 0.012
		sun.shadow_normal_bias = 1.15
		sun.shadow_blur = 0.65
		sun.shadow_enabled = true

	var cam := Camera3D.new()
	world.add_child(cam)
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.size = cam_size
	cam.position = Vector3(0, 62, 92)
	cam.rotation_degrees.x = -30.0

	_entries.append({"title": title, "vp": vp, "rect": cell})

func _ready() -> void:
	var vs := get_viewport_rect().size
	if vs.x < 640.0 or vs.y < 360.0:
		vs = Vector2(1280.0, 720.0)
	var gdi_col := Color(0.95, 0.74, 0.18, 1.0)
	var blue_col := Color(0.22, 0.64, 1.0, 1.0)
	var red_col := Color(0.92, 0.24, 0.20, 1.0)
	var pad_x := 10.0
	var pad_y := 10.0
	var cw := (vs.x - pad_x * 5.0) * 0.25
	var ch := (vs.y - pad_y * 3.0) * 0.5
	_add_card("C&C4 进攻爬行者 (1024贴图+自阴影)", "res://assets/cnc4/gdi/C4GDI_CRAWLER/", true, gdi_col, -38.0, 152.0, Rect2(pad_x + 0*(cw+pad_x), pad_y, cw, ch), {"shadow_dist": 175.0})
	_add_card("C&C4 防御爬行者 (原版护盾网+通透罩)", "res://assets/cnc4/gdi/C4GDI_CRAWLER_DEF/", true, gdi_col, -38.0, 160.0, Rect2(pad_x + 1*(cw+pad_x), pad_y, cw, ch), {"shield": true, "shadow_dist": 175.0})
	_add_card("C&C4 泰坦 Mk.II (冷钢高光+电蓝蓄能光)", "res://assets/cnc4/gdi/C4GDI_TITAN/", true, gdi_col, -42.0, 82.0, Rect2(pad_x + 2*(cw+pad_x), pad_y, cw, ch), {"muzzle_light": true, "light_color": Color(0.32, 0.78, 1.0), "shadow_dist": 120.0})
	_add_card("C&C4 猎手坦克 (金属高光+炮口火光)", "res://assets/cnc4/gdi/C4GDI_HUNTER/", true, gdi_col, -42.0, 68.0, Rect2(pad_x + 3*(cw+pad_x), pad_y, cw, ch), {"muzzle_light": true, "light_color": Color(1.0, 0.72, 0.26), "shadow_dist": 110.0})

	_add_card("C&C4 奥卡战机 (512法线+冷天光反射)", "res://assets/cnc4/gdi/C4GDI_ORCA/", true, gdi_col, -36.0, 82.0, Rect2(pad_x + 0*(cw+pad_x), pad_y + ch + pad_y, cw, ch), {"shadow_dist": 120.0})
	_add_card("C&C4 守护者加农炮 (蓝光阵营条)", "res://assets/cnc4/gdi/C4GDI_GUARDIAN/", true, blue_col, -35.0, 86.0, Rect2(pad_x + 1*(cw+pad_x), pad_y + ch + pad_y, cw, ch), {"shadow_dist": 130.0})
	_add_card("参照组: RA3 未来坦克 (同光照512)", "res://assets/ra3/expansion/future/", false, blue_col, -42.0, 76.0, Rect2(pad_x + 2*(cw+pad_x), pad_y + ch + pad_y, cw, ch), {"shadow_dist": 120.0})
	_add_card("参照组: RA3 天启坦克 (同光照512)", "res://assets/ra3/soviet/R3APOC/", false, red_col, -42.0, 88.0, Rect2(pad_x + 3*(cw+pad_x), pad_y + ch + pad_y, cw, ch), {"shadow_dist": 130.0})

func _draw() -> void:
	var vs := get_viewport_rect().size
	draw_rect(Rect2(Vector2.ZERO, vs), Color(0.28, 0.34, 0.26, 1.0))
	var font := ThemeDB.fallback_font
	for e: Dictionary in _entries:
		var r: Rect2 = e.rect
		draw_rect(r, Color(0.36, 0.42, 0.33, 1.0))
		draw_rect(r, Color(0.18, 0.22, 0.18, 1.0), false, 2.0)
		var sq := minf(r.size.x, r.size.y - 28.0)
		var dst := Rect2(r.position.x + (r.size.x - sq) * 0.5, r.position.y + 26.0, sq, sq)
		draw_texture_rect((e.vp as SubViewport).get_texture(), dst, false)
		draw_rect(Rect2(r.position.x, r.position.y, r.size.x, 24.0), Color(0.08, 0.11, 0.15, 0.88))
		draw_string(font, Vector2(r.position.x + 8.0, r.position.y + 17.0), str(e.title), HORIZONTAL_ALIGNMENT_LEFT, r.size.x - 14.0, 13, Color(0.95, 0.97, 1.0))

func _process(_delta: float) -> void:
	_frames += 1
	queue_redraw()
	if _frames == 10:
		var img := get_viewport().get_texture().get_image()
		if img != null and not img.is_empty():
			img.save_png(OUT_PATH)
			print("SHOWCASE_SAVED:", OUT_PATH, " size=", img.get_size())
		get_tree().quit(0)
