class_name Ra3SkirmishBackdrop3D
extends Node2D
## Real-time 3D renderer for ported Red Alert 3 official skirmish maps inside
## Iron Tide's 2D isometric RTS battlefield (Ground layer, z_index = GROUND).
##
## Features:
## - Dedicated SubViewport + orthogonal Camera3D mathematically locked pixel-for-pixel
##   to Battle's isometric Camera2D (arbitrary pan, zoom, window resize & Iso.K presets).
## - Real 3D heightmap mesh (6x6 = 36 lossless RA3 terrain TGA + _nrm.tga normal maps)
##   using full unscaled RA3 normals for crisp 3D cliff/slope relief.
## - Real-time animated 3D tropical coral ocean shader (multi-octave waves, Fresnel
##   reflections, water-depth refraction showing underwater 3D reefs/wrecks, shore foam).
## - Real 3D spline roads and GPU-instanced MultiMeshInstance3D for all ~985 native 3D
##   W3D static props (cliffs, rocks, palms, tropical trees, coral, sunken ships, beach props)
##   with real-time directional sunlight & cast shadows.

const MAPS_3D_ROOT := "res://assets/ra3/skirmish_3d/"
const SHARED_3D_ROOT := "res://assets/ra3/skirmish_3d/_shared/"

static func _resolve_asset(base_dir: String, rel: String) -> String:
	var local := base_dir + rel
	if FileAccess.file_exists(local) or ResourceLoader.exists(local) or (rel.ends_with(".json") and AssetIO.has_json(local)):
		return local
	if rel.to_lower().ends_with(".png"):
		var lw := local.substr(0, local.length() - 4) + ".webp"
		if FileAccess.file_exists(lw) or ResourceLoader.exists(lw):
			return lw
	var shared := SHARED_3D_ROOT + rel
	if FileAccess.file_exists(shared) or ResourceLoader.exists(shared) or (rel.ends_with(".json") and AssetIO.has_json(shared)):
		return shared
	if rel.to_lower().ends_with(".png"):
		var sw := shared.substr(0, shared.length() - 4) + ".webp"
		if FileAccess.file_exists(sw) or ResourceLoader.exists(sw):
			return sw
	return local
const TERRAIN_SHADER := preload("res://shaders/ra3_skirmish_terrain_3d.gdshader")
const OCEAN_SHADER := preload("res://shaders/ra3_tropical_ocean.gdshader")

static var _mesh_cache: Dictionary = {}
static var _tex_cache: Dictionary = {}

var map_id: String = ""
var meta: Dictionary = {}
var world_px_per_3d: float = 11.0
var map_center_2d: Vector2 = Vector2.ZERO
var vw: int = 0
var vh: int = 0
var span_x_3d: float = 590.0
var span_z_3d: float = 440.0
var water_y_3d: float = -0.35
var heights_vis: PackedFloat32Array = PackedFloat32Array()
var prop_instance_count: int = 0
var prop_mesh_groups: int = 0
var road_segment_count: int = 0
var ready_ok: bool = false

var _viewport: SubViewport
var _root_3d: Node3D
var _camera_3d: Camera3D
var _display_poly: Polygon2D
var _last_vp_size := Vector2i.ZERO
var _max_rt_width: int = 1920

static func has_3d_map(p_map_id: String) -> bool:
	return not p_map_id.is_empty() and FileAccess.file_exists(MAPS_3D_ROOT + p_map_id + "/map_meta.json")

func setup(p_map_id: String, p_map_size_px: float) -> bool:
	map_id = p_map_id
	map_center_2d = Vector2(p_map_size_px * 0.5, p_map_size_px * 0.5)
	if not has_3d_map(map_id):
		return false
	var base_dir := MAPS_3D_ROOT + map_id + "/"
	var meta_parsed = JSON.parse_string(FileAccess.get_file_as_string(base_dir + "map_meta.json"))
	if not (meta_parsed is Dictionary):
		return false
	meta = meta_parsed
	world_px_per_3d = float(meta.get("world_px_per_3d_unit", 11.0))
	span_x_3d = float(meta.get("span_x_3d", 589.0))
	span_z_3d = float(meta.get("span_z_3d", 439.0))
	water_y_3d = float(meta.get("water_y_3d", -0.35))

	var hm_parsed = AssetIO.load_json(base_dir + "heightmap.json", null)
	if not (hm_parsed is Dictionary):
		return false
	vw = int(hm_parsed.get("vw", 0))
	vh = int(hm_parsed.get("vh", 0))
	if vw < 2 or vh < 2:
		return false
	heights_vis.resize(vw * vh)
	var heights_raw := PackedFloat32Array()
	heights_raw.resize(vw * vh)
	var h_png := str(hm_parsed.get("height_png", ""))
	if not h_png.is_empty():
		var abs_hp := ProjectSettings.globalize_path(base_dir + h_png)
		var himg := Image.load_from_file(abs_hp) if FileAccess.file_exists(abs_hp) else null
		if himg == null and ResourceLoader.exists(base_dir + h_png):
			var ht := load(base_dir + h_png) as Texture2D
			if ht != null:
				himg = ht.get_image()
		if himg == null:
			return false
		if himg.is_compressed():
			himg.decompress()
		var min_y := float(hm_parsed.get("min_y", -20.0))
		var span_y := float(hm_parsed.get("max_y", 12.0)) - min_y
		var raw_bytes := himg.get_data()
		var bpp := raw_bytes.size() / maxi(1, vw * vh)
		for i in vw * vh:
			var r_b := int(raw_bytes[i * bpp])
			var g_b := int(raw_bytes[i * bpp + 1])
			var q16 := (r_b << 8) | g_b
			var y_val := min_y + (float(q16) / 65535.0) * span_y
			heights_vis[i] = y_val
			heights_raw[i] = y_val
	else:
		var raw_vis: Array = hm_parsed.get("heights_vis", [])
		var raw_full: Array = hm_parsed.get("heights_raw", [])
		if raw_vis.size() < vw * vh:
			return false
		for i in vw * vh:
			heights_vis[i] = float(raw_vis[i])
			heights_raw[i] = float(raw_full[i]) if i < raw_full.size() else float(raw_vis[i])

	_build_viewport()
	_build_environment_and_sun()
	_build_terrain_mesh(base_dir, heights_raw)
	_build_ocean_planes(base_dir)
	_build_roads(base_dir)
	_build_props(base_dir)

	_display_poly = Polygon2D.new()
	_display_poly.name = "Ra3BackdropSurface"
	_display_poly.texture = _viewport.get_texture()
	_display_poly.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	add_child(_display_poly)

	ready_ok = true
	set_process(true)
	sync_camera()
	return true

func _build_viewport() -> void:
	_viewport = SubViewport.new()
	_viewport.name = "Ra3SkirmishViewport3D"
	_viewport.own_world_3d = true
	_viewport.transparent_bg = false
	_viewport.msaa_3d = Viewport.MSAA_2X
	_viewport.use_debanding = true
	_viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	_viewport.positional_shadow_atlas_size = 0
	_viewport.size = Vector2i(1280, 720)
	add_child(_viewport)

	_root_3d = Node3D.new()
	_root_3d.name = "Ra3MapWorld3D"
	_viewport.add_child(_root_3d)

	_camera_3d = Camera3D.new()
	_camera_3d.name = "Ra3OrthoCamera3D"
	_camera_3d.projection = Camera3D.PROJECTION_ORTHOGONAL
	_camera_3d.keep_aspect = Camera3D.KEEP_HEIGHT
	_camera_3d.near = 140.0
	_camera_3d.far = 400.0
	_camera_3d.current = true
	_root_3d.add_child(_camera_3d)

func _build_environment_and_sun() -> void:
	# Authentic RA3 Uprising Infinity Isle tropical daylight (GlobalLighting v11)
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	# Rich RA3 sapphire-turquoise deep ocean border matching our FXOceanRA3 water shader
	env.background_color = Color(0.02, 0.30, 0.46, 1.0)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.36, 0.56, 0.74)
	env.ambient_light_energy = 0.36
	# Filmic preserves vibrant tropical greens & bright ocean blues without clipping highlights
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_exposure = 1.12
	# Note: SubViewport glow is intentionally disabled under GL Compatibility to prevent
	# vertical downsample streak artifacts and keep terrain/sand razor-sharp.
	env.glow_enabled = false
	var we := WorldEnvironment.new()
	we.environment = env
	_root_3d.add_child(we)

	# Light 0: Crisp tropical sunlight from NW-W matching 2D isometric units/buildings lighting.
	# Note: Directional shadow map is intentionally disabled inside this SubViewport because
	# Godot 4 GL Compatibility corrupts orthogonal MultiMesh shadow maps into vertical streaks
	# when multiple own_world_3d SubViewports coexist in Battle; crisp directional contact shadows
	# are rendered cleanly via a dedicated instanced ground-shadow MultiMesh in _build_props().
	var sun := DirectionalLight3D.new()
	sun.name = "TropicalSun"
	sun.light_color = Color(1.0, 0.97, 0.91)
	sun.light_energy = 1.28
	sun.shadow_enabled = false
	sun.look_at_from_position(Vector3(-140.0, 165.0, -70.0), Vector3.ZERO, Vector3.UP)
	_root_3d.add_child(sun)

	# Light 1: Iconic RA3 cyan-blue sky fill from opposite SE side
	var sky_fill := DirectionalLight3D.new()
	sky_fill.name = "Ra3SkyFill"
	sky_fill.light_color = Color(0.44, 0.78, 1.0)
	sky_fill.light_energy = 0.42
	sky_fill.shadow_enabled = false
	sky_fill.look_at_from_position(Vector3(140.0, 95.0, 110.0), Vector3.ZERO, Vector3.UP)
	_root_3d.add_child(sky_fill)

	# Light 2: Tropical island emerald bounce light
	var bounce := DirectionalLight3D.new()
	bounce.name = "TropicalBounce"
	bounce.light_color = Color(0.46, 0.80, 0.64)
	bounce.light_energy = 0.22
	bounce.shadow_enabled = false
	bounce.look_at_from_position(Vector3(-90.0, 110.0, 120.0), Vector3.ZERO, Vector3.UP)
	_root_3d.add_child(bounce)

func get_vis_height_at(x: float, z: float) -> float:
	if vw < 2 or vh < 2 or heights_vis.size() < vw * vh:
		return 0.0
	var fx := clampf((x + span_x_3d * 0.5) / span_x_3d * float(vw - 1), 0.0, float(vw - 1) - 0.0001)
	var fz := clampf((z + span_z_3d * 0.5) / span_z_3d * float(vh - 1), 0.0, float(vh - 1) - 0.0001)
	var ix := int(floor(fx))
	var iz := int(floor(fz))
	var tx := fx - float(ix)
	var tz := fz - float(iz)
	var h00 := heights_vis[iz * vw + ix]
	var h10 := heights_vis[iz * vw + ix + 1]
	var h01 := heights_vis[(iz + 1) * vw + ix]
	var h11 := heights_vis[(iz + 1) * vw + ix + 1]
	return lerpf(lerpf(h00, h10, tx), lerpf(h01, h11, tx), tz)

func world_2d_to_3d_xz(pos_2d: Vector2) -> Vector2:
	var d := (pos_2d - map_center_2d).rotated(-Iso.ANGLE)
	return Vector2(d.x / world_px_per_3d, d.y / world_px_per_3d)

## Exact orthographic screen-space vertical lift (px) matching the real 1:1 3D terrain elevation
## at 2D logical position `pos_2d` (main islands Y=0 => 0 px, central highland Y=+7.0 => ~66.7 px).
func ground_lift_px_at(pos_2d: Vector2) -> float:
	if not ready_ok:
		return 0.0
	var xz := world_2d_to_3d_xz(pos_2d)
	var y3d := get_vis_height_at(xz.x, xz.y)
	if y3d <= 0.01:
		return 0.0
	var k_iso := clampf(Iso.K, 0.18, 0.98)
	var cos_pitch := sqrt(maxf(0.01, 1.0 - k_iso * k_iso))
	return y3d * cos_pitch * world_px_per_3d

func _build_terrain_mesh(base_dir: String, heights_raw: PackedFloat32Array) -> void:
	var vcount := vw * vh
	var verts := PackedVector3Array()
	var norms := PackedVector3Array()
	var uvs := PackedVector2Array()
	verts.resize(vcount)
	norms.resize(vcount)
	uvs.resize(vcount)

	var dx := span_x_3d / float(vw - 1)
	var dz := span_z_3d / float(vh - 1)
	var half_x := span_x_3d * 0.5
	var half_z := span_z_3d * 0.5

	for rz in vh:
		var z := -half_z + float(rz) * dz
		var v := float(rz) / float(vh - 1)
		var row := rz * vw
		for rx in vw:
			var idx := row + rx
			verts[idx] = Vector3(-half_x + float(rx) * dx, heights_vis[idx], z)
			uvs[idx] = Vector2(float(rx) / float(vw - 1), v)

	# Compute dramatic 3D vertex normals from full unscaled RA3 heights!
	for rz in vh:
		var r0 := maxi(0, rz - 1)
		var r1 := mini(vh - 1, rz + 1)
		for rx in vw:
			var c0 := maxi(0, rx - 1)
			var c1 := mini(vw - 1, rx + 1)
			var hl := heights_raw[rz * vw + c0]
			var hr := heights_raw[rz * vw + c1]
			var hu := heights_raw[r0 * vw + rx]
			var hd := heights_raw[r1 * vw + rx]
			var span_lr := float(c1 - c0) * dx
			var span_ud := float(r1 - r0) * dz
			norms[rz * vw + rx] = Vector3((hl - hr) / maxf(0.1, span_lr), 1.0, (hu - hd) / maxf(0.1, span_ud)).normalized()

	var qx := vw - 1
	var qz := vh - 1
	var indices := PackedInt32Array()
	indices.resize(qx * qz * 6)
	var p := 0
	for rz in qz:
		var r0 := rz * vw
		var r1 := (rz + 1) * vw
		for rx in qx:
			var i00 := r0 + rx
			var i10 := i00 + 1
			var i01 := r1 + rx
			var i11 := i01 + 1
			indices[p] = i00; indices[p + 1] = i10; indices[p + 2] = i11
			indices[p + 3] = i00; indices[p + 4] = i11; indices[p + 5] = i01
			p += 6

	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = norms
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_INDEX] = indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)

	var atlas_cols := int(meta.get("atlas_cols", meta.get("atlas_grid", 6)))
	var atlas_rows := int(meta.get("atlas_rows", meta.get("atlas_grid", 6)))
	var slot_stride := float(meta.get("slot_stride", 7))
	var mat := ShaderMaterial.new()
	mat.shader = TERRAIN_SHADER
	mat.set_shader_parameter("albedo_array", _load_atlas_as_array(base_dir + "terrain_albedo_atlas.png", atlas_cols, atlas_rows))
	mat.set_shader_parameter("normal_array", _load_atlas_as_array(base_dir + "terrain_normal_atlas.png", atlas_cols, atlas_rows))
	mat.set_shader_parameter("splat_map", _load_lossless_tex(base_dir + "terrain_splat.png"))
	if bool(meta.get("has_extra_splat", false)) and FileAccess.file_exists(base_dir + "terrain_splat_extra.png"):
		mat.set_shader_parameter("splat_extra_map", _load_lossless_tex(base_dir + "terrain_splat_extra.png"))
		mat.set_shader_parameter("use_extra_splat", true)
	mat.set_shader_parameter("shadow_ao_map", _load_lossless_tex(base_dir + "terrain_shadow_ao.png"))
	mat.set_shader_parameter("macro_tex", _load_tex(_resolve_asset(base_dir, "ea_fx/ts_noise_urb.png"), true))
	mat.set_shader_parameter("cloud_tex", _load_tex(_resolve_asset(base_dir, "ea_fx/ts_cloud_med.png"), true))
	mat.set_shader_parameter("map_tiles", Vector2(float(meta.get("full_tiles_x", 590)), float(meta.get("full_tiles_z", 440))))
	mat.set_shader_parameter("layer_count", float(atlas_cols * atlas_rows))
	mat.set_shader_parameter("slot_stride", slot_stride)
	mat.set_shader_parameter("tile_repeat", 0.22)
	mat.set_shader_parameter("normal_strength", 1.05)

	var mi := MeshInstance3D.new()
	mi.name = "Ra3Terrain3D"
	mi.mesh = mesh
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_root_3d.add_child(mi)

func _build_ocean_planes(base_dir: String) -> void:
	# Main animated tropical ocean using authentic EA FXOceanRA3 textures & LUTDepthTint
	var plane := PlaneMesh.new()
	plane.size = Vector2(span_x_3d, span_z_3d)
	plane.subdivide_width = 16
	plane.subdivide_depth = 12
	var mat := ShaderMaterial.new()
	mat.shader = OCEAN_SHADER
	mat.set_shader_parameter("depth_map", _load_lossless_tex(base_dir + "water_depth.png"))
	mat.set_shader_parameter("lut_depth_tint", _load_lossless_tex(_resolve_asset(base_dir, "ea_fx/lut_depth_tint.png")))
	mat.set_shader_parameter("octave_nrm", _load_tex(_resolve_asset(base_dir, "ea_fx/octave3_nrm.png"), true))
	mat.set_shader_parameter("foam_tex", _load_tex(_resolve_asset(base_dir, "ea_fx/ocean_foam.png"), true))
	mat.set_shader_parameter("cloud_tex", _load_tex(_resolve_asset(base_dir, "ea_fx/ts_cloud_med.png"), true))

	var ocean := MeshInstance3D.new()
	ocean.name = "Ra3TropicalOcean"
	ocean.mesh = plane
	ocean.material_override = mat
	ocean.position = Vector3(0.0, water_y_3d, 0.0)
	ocean.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_root_3d.add_child(ocean)

func _build_roads(base_dir: String) -> void:
	var road_path := base_dir + "roads.json"
	if not FileAccess.file_exists(road_path):
		return
	var parsed = JSON.parse_string(FileAccess.get_file_as_string(road_path))
	if not (parsed is Array) or parsed.is_empty():
		return
	road_segment_count = parsed.size()
	var by_tex: Dictionary = {}
	for seg in parsed:
		var tf := str(seg.get("texture", ""))
		if tf.is_empty():
			continue
		if not by_tex.has(tf):
			by_tex[tf] = []
		by_tex[tf].append(seg)

	for tf: String in by_tex.keys():
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		for seg in by_tex[tf]:
			var a_arr: Array = seg.a
			var b_arr: Array = seg.b
			var a2 := Vector2(float(a_arr[0]), float(a_arr[1]))
			var b2 := Vector2(float(b_arr[0]), float(b_arr[1]))
			var dir := b2 - a2
			var seg_len := dir.length()
			if seg_len < 0.05:
				continue
			var fwd := dir / seg_len
			var right := Vector2(-fwd.y, fwd.x)
			var half_w := float(seg.get("width", 3.6)) * 0.5
			var steps := maxi(2, int(ceil(seg_len / 2.5)))
			var v_scale := seg_len / maxf(1.5, half_w * 2.0)
			for i in steps:
				var t0 := float(i) / float(steps)
				var t1 := float(i + 1) / float(steps)
				var p0 := a2.lerp(b2, t0)
				var p1 := a2.lerp(b2, t1)
				var l0 := p0 - right * half_w
				var r0 := p0 + right * half_w
				var l1 := p1 - right * half_w
				var r1 := p1 + right * half_w
				var v00 := Vector3(l0.x, get_vis_height_at(l0.x, l0.y) + 0.05, l0.y)
				var v10 := Vector3(r0.x, get_vis_height_at(r0.x, r0.y) + 0.05, r0.y)
				var v01 := Vector3(l1.x, get_vis_height_at(l1.x, l1.y) + 0.05, l1.y)
				var v11 := Vector3(r1.x, get_vis_height_at(r1.x, r1.y) + 0.05, r1.y)
				var uv_u0 := t0 * v_scale * 0.45
				var uv_u1 := t1 * v_scale * 0.45
				# Godot front face is CW when viewed from +Y: (v00 -> v11 -> v10) and (v00 -> v01 -> v11)
				# so the upward normal Vector3.UP receives full sunlight (no inverted dark backface!)
				st.set_normal(Vector3.UP); st.set_uv(Vector2(uv_u0, 0.06)); st.add_vertex(v00)
				st.set_normal(Vector3.UP); st.set_uv(Vector2(uv_u1, 0.27)); st.add_vertex(v11)
				st.set_normal(Vector3.UP); st.set_uv(Vector2(uv_u0, 0.27)); st.add_vertex(v10)
				st.set_normal(Vector3.UP); st.set_uv(Vector2(uv_u0, 0.06)); st.add_vertex(v00)
				st.set_normal(Vector3.UP); st.set_uv(Vector2(uv_u1, 0.06)); st.add_vertex(v01)
				st.set_normal(Vector3.UP); st.set_uv(Vector2(uv_u1, 0.27)); st.add_vertex(v11)

		# Add smooth rounded junction caps at road endpoints/intersections so segments blend organically
		var junc_done: Dictionary = {}
		for seg in by_tex[tf]:
			var half_w := float(seg.get("width", 3.6)) * 0.52
			for end_arr in [seg.a, seg.b]:
				var ep := Vector2(float(end_arr[0]), float(end_arr[1]))
				var key := "%d_%d" % [int(round(ep.x * 2.0)), int(round(ep.y * 2.0))]
				if junc_done.has(key):
					continue
				junc_done[key] = true
				var cy := get_vis_height_at(ep.x, ep.y) + 0.045
				var center_v := Vector3(ep.x, cy, ep.y)
				var segs := 8
				for k in segs:
					var a0 := float(k) / float(segs) * TAU
					var a1 := float(k + 1) / float(segs) * TAU
					var p0 := ep + Vector2(cos(a0), sin(a0)) * half_w
					var p1 := ep + Vector2(cos(a1), sin(a1)) * half_w
					var v_p0 := Vector3(p0.x, get_vis_height_at(p0.x, p0.y) + 0.045, p0.y)
					var v_p1 := Vector3(p1.x, get_vis_height_at(p1.x, p1.y) + 0.045, p1.y)
					# CW winding from +Y: center -> v_p0 -> v_p1 (in XZ where +Z is down, angle increases CW!)
					st.set_normal(Vector3.UP); st.set_uv(Vector2(0.5, 0.165)); st.add_vertex(center_v)
					st.set_normal(Vector3.UP); st.set_uv(Vector2(0.5 + cos(a0) * 0.14, 0.165 + sin(a0) * 0.105)); st.add_vertex(v_p0)
					st.set_normal(Vector3.UP); st.set_uv(Vector2(0.5 + cos(a1) * 0.14, 0.165 + sin(a1) * 0.105)); st.add_vertex(v_p1)

		var mesh := st.commit()
		if mesh == null or mesh.get_surface_count() == 0:
			continue
		var mat := StandardMaterial3D.new()
		mat.albedo_texture = _load_tex(_resolve_asset(base_dir, "textures/" + tf), true)
		mat.albedo_color = Color(0.84, 0.80, 0.70, 0.88)
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.diffuse_mode = BaseMaterial3D.DIFFUSE_LAMBERT_WRAP
		mat.roughness = 0.92
		mat.cull_mode = BaseMaterial3D.CULL_BACK
		mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
		var mi := MeshInstance3D.new()
		mi.name = "Road_" + tf.get_basename()
		mi.mesh = mesh
		mi.material_override = mat
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_root_3d.add_child(mi)

func _build_props(base_dir: String) -> void:
	var place_path := base_dir + "placements.json"
	if not FileAccess.file_exists(place_path):
		return
	var parsed = JSON.parse_string(FileAccess.get_file_as_string(place_path))
	if not (parsed is Array) or parsed.is_empty():
		return

	var by_prop: Dictionary = {}
	for entry in parsed:
		var pid := str(entry.get("prop_id", ""))
		if pid.is_empty():
			continue
		if not by_prop.has(pid):
			by_prop[pid] = []
		by_prop[pid].append(entry)

	prop_instance_count = 0
	prop_mesh_groups = 0
	var shadow_xforms: Array[Transform3D] = []
	for pid: String in by_prop.keys():
		var mesh_parts := _load_prop_meshes(base_dir, pid)
		if mesh_parts.is_empty():
			continue
		var list: Array = by_prop[pid]
		prop_instance_count += list.size()
		var pid_l := pid.to_lower()
		var shadow_radius := 0.0
		var shadow_offset := Vector2(1.15, 0.58)
		if pid_l.find("palm") >= 0 or pid_l.find("tree") >= 0:
			shadow_radius = 2.65
			shadow_offset = Vector2(2.1, 1.05)
		elif pid_l.find("umbrella") >= 0:
			shadow_radius = 1.65
			shadow_offset = Vector2(1.1, 0.55)
		elif pid_l.find("bush") >= 0 or pid_l.find("shrub") >= 0:
			shadow_radius = 1.35
			shadow_offset = Vector2(0.75, 0.38)
		elif pid_l.find("rock") >= 0 or pid_l.find("auto") >= 0 or pid_l.find("chair") >= 0:
			shadow_radius = 1.45
			shadow_offset = Vector2(0.85, 0.42)
		for part_info in mesh_parts:
			var mm := MultiMesh.new()
			mm.transform_format = MultiMesh.TRANSFORM_3D
			mm.mesh = part_info.mesh
			mm.instance_count = list.size()
			for i in list.size():
				var e: Dictionary = list[i]
				var pos_arr: Array = e.pos
				var pos := Vector3(float(pos_arr[0]), float(pos_arr[1]), float(pos_arr[2]))
				var yaw := float(e.get("yaw", 0.0))
				mm.set_instance_transform(i, Transform3D(Basis(Vector3.UP, yaw), pos))
			var mmi := MultiMeshInstance3D.new()
			mmi.name = "Prop_" + pid + "_" + str(prop_mesh_groups)
			mmi.multimesh = mm
			mmi.material_override = part_info.mat
			mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			_root_3d.add_child(mmi)
			prop_mesh_groups += 1
		if shadow_radius > 0.0:
			for e in list:
				var pos_arr: Array = e.pos
				var sx := float(pos_arr[0]) + shadow_offset.x
				var sz := float(pos_arr[2]) + shadow_offset.y
				var sy := get_vis_height_at(sx, sz)
				if sy > water_y_3d + 0.05:
					var basis := Basis(Vector3.UP, -0.46).scaled(Vector3(shadow_radius * 1.35, 1.0, shadow_radius * 0.95))
					shadow_xforms.append(Transform3D(basis, Vector3(sx, sy + 0.06, sz)))

	if not shadow_xforms.is_empty():
		_build_prop_contact_shadows(shadow_xforms)

func _build_prop_contact_shadows(xforms: Array[Transform3D]) -> void:
	var quad := PlaneMesh.new()
	quad.size = Vector2(2.0, 2.0)
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	mat.albedo_texture = _get_soft_shadow_tex()
	mat.albedo_color = Color(0.05, 0.12, 0.16, 0.44)
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = quad
	mm.instance_count = xforms.size()
	for i in xforms.size():
		mm.set_instance_transform(i, xforms[i])
	var mmi := MultiMeshInstance3D.new()
	mmi.name = "PropGroundShadows"
	mmi.multimesh = mm
	mmi.material_override = mat
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_root_3d.add_child(mmi)

func _get_soft_shadow_tex() -> Texture2D:
	const KEY := "__ra3_soft_contact_shadow__"
	if _tex_cache.has(KEY):
		return _tex_cache[KEY]
	var sz := 64
	var img := Image.create(sz, sz, false, Image.FORMAT_RGBA8)
	var half := float(sz - 1) * 0.5
	for y in sz:
		for x in sz:
			var dx := (float(x) - half) / half
			var dy := (float(y) - half) / half
			var d := sqrt(dx * dx + dy * dy)
			var a := clampf(1.0 - smoothstep(0.18, 1.0, d), 0.0, 1.0)
			a = a * a
			img.set_pixel(x, y, Color(1.0, 1.0, 1.0, a))
	var tex := ImageTexture.create_from_image(img)
	_tex_cache[KEY] = tex
	return tex

func _load_prop_meshes(base_dir: String, pid: String) -> Array:
	var cache_key := base_dir + pid
	if _mesh_cache.has(cache_key):
		return _mesh_cache[cache_key]
	var prop_file := _resolve_asset(base_dir, "props/" + pid + ".json")
	if not AssetIO.has_json(prop_file):
		_mesh_cache[cache_key] = []
		return []
	var parsed = AssetIO.load_json(prop_file, null)
	if not (parsed is Dictionary):
		_mesh_cache[cache_key] = []
		return []

	var result: Array = []
	for part in parsed.get("parts", []):
		var vraw: Array = part.get("vertices", [])
		var nraw: Array = part.get("normals", [])
		var uraw: Array = part.get("uvs", [])
		var iraw: Array = part.get("indices", [])
		var vc := vraw.size() / 3
		if vc == 0 or iraw.is_empty():
			continue
		var verts := PackedVector3Array(); verts.resize(vc)
		var norms := PackedVector3Array(); norms.resize(vc)
		var uvs := PackedVector2Array(); uvs.resize(vc)
		for i in vc:
			verts[i] = Vector3(float(vraw[i * 3]), float(vraw[i * 3 + 1]), float(vraw[i * 3 + 2]))
			if i * 3 + 2 < nraw.size():
				norms[i] = Vector3(float(nraw[i * 3]), float(nraw[i * 3 + 1]), float(nraw[i * 3 + 2]))
			else:
				norms[i] = Vector3.UP
			if i * 2 + 1 < uraw.size():
				uvs[i] = Vector2(float(uraw[i * 2]), float(uraw[i * 2 + 1]))
		var indices := PackedInt32Array(); indices.resize(iraw.size())
		for i in iraw.size():
			indices[i] = int(iraw[i])

		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = verts
		arrays[Mesh.ARRAY_NORMAL] = norms
		arrays[Mesh.ARRAY_TEX_UV] = uvs
		arrays[Mesh.ARRAY_INDEX] = indices
		var mesh := ArrayMesh.new()
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)

		var mat := StandardMaterial3D.new()
		var diff_name := str(part.get("diffuse", ""))
		if not diff_name.is_empty():
			mat.albedo_texture = _load_tex(_resolve_asset(base_dir, "textures/" + diff_name))
		var nrm_name := str(part.get("normal", ""))
		if not nrm_name.is_empty():
			var nt := _load_tex(_resolve_asset(base_dir, "textures/" + nrm_name))
			if nt != null:
				mat.normal_enabled = true
				mat.normal_texture = nt
				mat.normal_scale = 0.95
		var spm_name := str(part.get("spec", ""))
		if not spm_name.is_empty():
			var stex := _load_tex(_resolve_asset(base_dir, "textures/" + spm_name))
			if stex != null:
				mat.metallic = 0.28
				mat.metallic_texture = stex
				mat.metallic_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_RED
				mat.roughness = 0.62
				mat.metallic_specular = 0.55
		else:
			mat.roughness = 0.80
			mat.metallic_specular = 0.28
		mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
		mat.diffuse_mode = BaseMaterial3D.DIFFUSE_LAMBERT_WRAP
		mat.albedo_color = Color(0.94, 0.96, 0.92, 1.0)
		if bool(part.get("alpha_test", false)):
			mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
			mat.alpha_scissor_threshold = 0.44
			# Native RA3 lush tropical foliage tinting (grass tufts, palms, bushes)
			if diff_name.find("grass") >= 0:
				mat.albedo_color = Color(0.84, 0.98, 0.74, 1.0)
				mat.alpha_scissor_threshold = 0.38
			elif diff_name.find("shrub") >= 0 or diff_name.find("bush") >= 0:
				mat.albedo_color = Color(0.62, 0.80, 0.48, 1.0)
				mat.alpha_scissor_threshold = 0.50
			else:
				mat.albedo_color = Color(0.84, 0.92, 0.78, 1.0)
		if bool(part.get("double_sided", false)):
			mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		result.append({"mesh": mesh, "mat": mat})

	_mesh_cache[cache_key] = result
	return result

func _load_atlas_as_array(path: String, cols: int, rows: int = -1) -> Texture2DArray:
	if rows <= 0:
		rows = cols
	var key := "arr:%dx%d:%s" % [cols, rows, path]
	if _tex_cache.has(key):
		return _tex_cache[key]
	var resolved := AssetIO.resolve_texture_path(path)
	var img: Image = null
	if ResourceLoader.exists(resolved):
		var t := load(resolved) as Texture2D
		if t != null:
			img = t.get_image()
	if img == null:
		var abs_path := ProjectSettings.globalize_path(resolved)
		if FileAccess.file_exists(abs_path):
			img = Image.load_from_file(abs_path)
	if img == null:
		return null
	if img.is_compressed():
		img.decompress()
	if img.get_format() != Image.FORMAT_RGBA8:
		img.convert(Image.FORMAT_RGBA8)
	var cell_w := img.get_width() / cols
	var cell_h := img.get_height() / rows
	var layers: Array[Image] = []
	layers.resize(cols * rows)
	for row in rows:
		for col in cols:
			var tile := Image.create(cell_w, cell_h, false, Image.FORMAT_RGBA8)
			tile.blit_rect(img, Rect2i(col * cell_w, row * cell_h, cell_w, cell_h), Vector2i.ZERO)
			tile.generate_mipmaps()
			layers[row * cols + col] = tile
	var arr := Texture2DArray.new()
	arr.create_from_images(layers)
	_tex_cache[key] = arr
	return arr

func _load_lossless_tex(path: String) -> Texture2D:
	var key := "lossless:" + path
	if _tex_cache.has(key):
		return _tex_cache[key]
	var tex: Texture2D = null
	if ResourceLoader.exists(path):
		tex = load(path) as Texture2D
	if tex == null:
		var abs_path := ProjectSettings.globalize_path(path)
		if FileAccess.file_exists(abs_path):
			var img := Image.load_from_file(abs_path)
			if img != null and not img.is_empty():
				tex = ImageTexture.create_from_image(img)
	_tex_cache[key] = tex
	return tex

static func _ensure_mipmaps(tex: Texture2D) -> Texture2D:
	if tex == null or tex.has_mipmaps():
		return tex
	var img := tex.get_image()
	if img == null or img.is_empty() or img.has_mipmaps():
		return tex
	img = img.duplicate() as Image
	if img.is_compressed():
		img.decompress()
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)

func _load_tex(path: String, force_mipmaps: bool = false) -> Texture2D:
	var key := ("mip:" if force_mipmaps else "") + path
	if _tex_cache.has(key):
		return _tex_cache[key]
	var resolved := AssetIO.resolve_texture_path(path, PackedStringArray([SHARED_3D_ROOT + "textures/"]))
	var tex: Texture2D = null
	if ResourceLoader.exists(resolved):
		tex = load(resolved) as Texture2D
		if tex != null and force_mipmaps:
			tex = _ensure_mipmaps(tex)
	if tex == null:
		var abs_path := ProjectSettings.globalize_path(resolved)
		var file_path := abs_path if FileAccess.file_exists(abs_path) else (resolved if FileAccess.file_exists(resolved) else "")
		if not file_path.is_empty():
			var img := Image.load_from_file(file_path)
			if img != null and not img.is_empty():
				if force_mipmaps and not img.has_mipmaps():
					img.generate_mipmaps()
				tex = ImageTexture.create_from_image(img)
	_tex_cache[key] = tex
	return tex

func _process(_delta: float) -> void:
	if ready_ok:
		sync_camera()

func sync_camera() -> void:
	if not ready_ok or _viewport == null or _camera_3d == null or _display_poly == null:
		return
	var main_vp := get_viewport()
	if main_vp == null:
		return
	var vis_rect := main_vp.get_visible_rect()
	var vp_w := maxi(64, int(round(vis_rect.size.x)))
	var vp_h := maxi(64, int(round(vis_rect.size.y)))
	var rt_w := vp_w
	var rt_h := vp_h
	if rt_w > _max_rt_width:
		var s := float(_max_rt_width) / float(rt_w)
		rt_w = _max_rt_width
		rt_h = maxi(64, int(round(float(rt_h) * s)))
	var target_rt := Vector2i(rt_w, rt_h)
	if _last_vp_size != target_rt:
		_last_vp_size = target_rt
		_viewport.size = target_rt

	var cam2d := main_vp.get_camera_2d()
	var cam_pos := map_center_2d
	var zoom_x := 1.0
	var cam_rot := Iso.eff_angle()
	var k_iso := clampf(Iso.K, 0.18, 0.98)
	if cam2d != null:
		cam_pos = cam2d.get_screen_center_position()
		zoom_x = maxf(0.05, cam2d.zoom.x)
		cam_rot = cam2d.rotation
		k_iso = clampf(cam2d.zoom.y / zoom_x, 0.18, 0.98)

	# Transform 2D world offset from map center into 3D ground plane (+X = East, +Z = South)
	var d := (cam_pos - map_center_2d).rotated(-Iso.ANGLE)
	var target_3d := Vector3(d.x / world_px_per_3d, 0.0, d.y / world_px_per_3d)

	# Match Camera2D yaw difference relative to default +45 deg (supports MIRROR / USE_YAW toggles)
	var yaw_delta := cam_rot - Iso.ANGLE
	var pitch := asin(k_iso)
	var dist := 260.0
	var local_back := Vector3(0.0, sin(pitch) * dist, cos(pitch) * dist)
	var rotated_back := local_back.rotated(Vector3.UP, -yaw_delta)
	_camera_3d.look_at_from_position(target_3d + rotated_back, target_3d, Vector3.UP)
	_camera_3d.size = (float(vp_h) / zoom_x) / world_px_per_3d

	# Map screen corners cleanly back to Ground's 2D world space (pixel-locked 1:1!)
	var inv: Transform2D = main_vp.get_canvas_transform().affine_inverse()
	var s0 := inv * Vector2(0.0, 0.0)
	var s1 := inv * Vector2(float(vp_w), 0.0)
	var s2 := inv * Vector2(float(vp_w), float(vp_h))
	var s3 := inv * Vector2(0.0, float(vp_h))
	_display_poly.polygon = PackedVector2Array([s0, s1, s2, s3])
	var ts := Vector2(float(target_rt.x), float(target_rt.y))
	_display_poly.uv = PackedVector2Array([Vector2.ZERO, Vector2(ts.x, 0.0), ts, Vector2(0.0, ts.y)])
