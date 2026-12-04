class_name HeroVehicle3DModel
extends Node
## Real-time 3D Hero Vehicle renderer + Z-buffered 3D energy/lightning/molten/thruster FX
## modeled on RA3's SubViewport 3D pipeline (zero 2D sprite flattening, true 360° yaw & turret rotation,
## real directional self-shadowing, triplanar rolled-steel PBR & dynamic 3D FX illumination!).

const VEHICLE_SHADER := preload("res://shaders/hero_vehicle_3d.gdshader")
const FX_SHADER := preload("res://shaders/hero_fx_3d.gdshader")
const ENV_DEFAULT := preload("res://assets/ra3/EVDefault.dds")
const Lighting := preload("res://scripts/units/ra3_lighting.gd")
const Density := preload("res://scripts/units/ra3_fx_resolution.gd")
const Outline := preload("res://scripts/ui/unit_selection_outline.gd")

const ASSET_ROOT := "res://assets/ra3/hero_vehicles/"
# Local x, distance from centerline, half-width. Applied only to upper body panels.
const MARKINGS := {
	"htnk": Vector3(15.5, 12.4, 3.6), "mtnk": Vector3(14.0, 11.7, 3.1),
	"orca": Vector3(-5.0, 15.0, 4.2), "ttnk": Vector3(16.0, 13.5, 3.4),
	"tnkd": Vector3(12.0, 13.0, 3.2), "fv": Vector3(14.0, 11.0, 3.0),
	"harv": Vector3(12.0, 14.0, 3.8)
}
const MIN_RESOLUTION := 256
const MAX_RESOLUTION := 640
const FLOATS_PER_VERT := 14

static var _cache: Dictionary = {}
static var _tex_cache: Dictionary = {}

var actor: Node2D
var vehicle_key := ""
var manifest: Dictionary = {}
var viewport: SubViewport
var world: Node3D
var hull: Node3D
var turret_root: Node3D
var camera: Camera3D
var part_nodes: Dictionary = {}
var part_materials: Array[ShaderMaterial] = []

# True 3D Z-buffered FX nodes (live inside the same SubViewport world!)
var fx_root: Node3D
var fx_turret_root: Node3D
var fx_arc_mesh: ImmediateMesh
var fx_arc_node: MeshInstance3D
var fx_nodes: Dictionary = {}
var fx_mats: Dictionary = {}

var frame_size := Vector2(120.0, 120.0)
var draw_rect := Rect2(-60.0, -68.0, 120.0, 120.0)
var draw_y_ratio := 0.56
var _clock := 0.0
var _anim_accum := 0.0
var _render_needed := true
var _suspended := false
var _last_angle := INF
var _last_turret := INF
var _last_map_angle := INF
var _recoil_offset := 0.0
var _last_muzzle_flash := 0.0
var _house_color := Color(0.34, 0.66, 1.0)


static func available(key: String) -> bool:
	return DisplayServer.get_name() != "headless" and FileAccess.file_exists(ASSET_ROOT + key + "/vehicle.json")


static func current(u: Node2D) -> HeroVehicle3DModel:
	if u == null or not is_instance_valid(u):
		return null
	if u.has_meta(&"_hero_vehicle_3d"):
		var cached = u.get_meta(&"_hero_vehicle_3d")
		if cached is HeroVehicle3DModel and is_instance_valid(cached) and not (cached as Node).is_queued_for_deletion():
			return cached as HeroVehicle3DModel
		u.remove_meta(&"_hero_vehicle_3d")
	var existing: Node = u.get_node_or_null("HeroVehicle3DModel")
	if existing is HeroVehicle3DModel and is_instance_valid(existing) and not existing.is_queued_for_deletion():
		u.set_meta(&"_hero_vehicle_3d", existing)
		return existing as HeroVehicle3DModel
	return null


static func attach(u: Node2D, key: String) -> HeroVehicle3DModel:
	if not available(key):
		return null
	var live := current(u)
	if live != null:
		if live.vehicle_key == key:
			return live
		detach(u)
	var stale: Node = u.get_node_or_null("HeroVehicle3DModel")
	if stale != null:
		if stale.get_parent() == u:
			u.remove_child(stale)
		if not stale.is_queued_for_deletion():
			stale.queue_free()
	var model := HeroVehicle3DModel.new()
	model.name = "HeroVehicle3DModel"
	model.actor = u
	model.vehicle_key = key
	u.add_child(model)
	u.set_meta(&"_hero_vehicle_3d", model)
	model._build()
	return model


static func detach(u: Node2D) -> void:
	if u == null or not is_instance_valid(u):
		return
	var to_free: Array[Node] = []
	if u.has_meta(&"_hero_vehicle_3d"):
		var cached = u.get_meta(&"_hero_vehicle_3d")
		u.remove_meta(&"_hero_vehicle_3d")
		if cached is Node and is_instance_valid(cached):
			to_free.append(cached as Node)
	var existing: Node = u.get_node_or_null("HeroVehicle3DModel")
	if existing != null and is_instance_valid(existing) and not to_free.has(existing):
		to_free.append(existing)
	for node in to_free:
		if node.get_parent() == u:
			u.remove_child(node)
		if not node.is_queued_for_deletion():
			node.queue_free()


static func _load_armor_tex(tex_name: String) -> Texture2D:
	if _tex_cache.has(tex_name):
		return _tex_cache[tex_name]
	var path := ASSET_ROOT + "tex/" + tex_name
	var tex: Texture2D = load(path) if ResourceLoader.exists(path) else null
	_tex_cache[tex_name] = tex
	return tex


static func _load_bin_mesh(bin_path: String) -> ArrayMesh:
	var f := FileAccess.open(bin_path, FileAccess.READ)
	if f == null:
		return ArrayMesh.new()
	var vert_count: int = f.get_32()
	if vert_count <= 0:
		f.close()
		return ArrayMesh.new()
	var raw_bytes: PackedByteArray = f.get_buffer(vert_count * FLOATS_PER_VERT * 4)
	f.close()
	return mesh_from_vertices(raw_bytes)


static func mesh_from_vertices(raw_bytes: PackedByteArray) -> ArrayMesh:
	if raw_bytes.is_empty() or raw_bytes.size() % (FLOATS_PER_VERT * 12) != 0:
		return ArrayMesh.new()
	var vert_count := raw_bytes.size() / (FLOATS_PER_VERT * 4)
	var data: PackedFloat32Array = raw_bytes.to_float32_array()
	var verts := PackedVector3Array()
	var norms := PackedVector3Array()
	var cols := PackedColorArray()
	var uv1 := PackedVector2Array()
	var uv2 := PackedVector2Array()
	verts.resize(vert_count)
	norms.resize(vert_count)
	cols.resize(vert_count)
	uv1.resize(vert_count)
	uv2.resize(vert_count)
	var p := 0
	for i in vert_count:
		verts[i] = Vector3(data[p], data[p + 1], data[p + 2])
		norms[i] = Vector3(data[p + 3], data[p + 4], data[p + 5])
		cols[i] = Color(data[p + 6], data[p + 7], data[p + 8], data[p + 9])
		uv1[i] = Vector2(data[p + 10], data[p + 11])
		uv2[i] = Vector2(data[p + 12], data[p + 13])
		p += FLOATS_PER_VERT
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = norms
	arrays[Mesh.ARRAY_COLOR] = cols
	arrays[Mesh.ARRAY_TEX_UV] = uv1
	arrays[Mesh.ARRAY_TEX_UV2] = uv2
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh


static func _load_resources(key: String) -> Dictionary:
	if _cache.has(key):
		return _cache[key]
	var dir := ASSET_ROOT + key + "/"
	var man: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(dir + "vehicle.json"))
	var meshes: Dictionary = {}
	var parts_dict: Dictionary = man.get("parts", {})
	for pname: String in parts_dict.keys():
		var pinfo: Dictionary = parts_dict[pname]
		meshes[pname] = _load_bin_mesh(dir + str(pinfo.file))
	var entry := {"manifest": man, "meshes": meshes}
	_cache[key] = entry
	return entry


static func _make_vehicle_material(man: Dictionary, house_col: Color) -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = VEHICLE_SHADER
	mat.set_shader_parameter("environment_map", ENV_DEFAULT)
	var atex := _load_armor_tex(str(man.get("armor_tex", "heavy_industrial_armor_tex.png")))
	if atex != null:
		mat.set_shader_parameter("armor_tex", atex)
	mat.set_shader_parameter("tex_scale", float(man.get("tex_scale", 24.0)))
	mat.set_shader_parameter("bump_strength", float(man.get("bump_strength", 0.55)))
	mat.set_shader_parameter("house_color", house_col)
	mat.set_shader_parameter("occluded_light", 0.22)
	mat.set_shader_parameter("emissive_boost", 2.2)
	mat.set_shader_parameter("power_level", 1.0)
	mat.set_shader_parameter("offline", false)
	var directions := PackedVector3Array()
	var colors := PackedVector3Array()
	var ambient := Vector3.ZERO
	for row: Dictionary in Lighting.source.lights:
		var ray: Array = row.LightPos
		directions.append(-Vector3(float(ray[0]), float(ray[2]), -float(ray[1])).normalized())
		colors.append(Vector3(float(row.Diffuse[0]), float(row.Diffuse[1]), float(row.Diffuse[2])))
		ambient += Vector3(float(row.Ambient[0]), float(row.Ambient[1]), float(row.Ambient[2]))
	mat.set_shader_parameter("ambient_light", ambient)
	mat.set_shader_parameter("light_directions", directions)
	mat.set_shader_parameter("light_colors", colors)
	mat.set_shader_parameter("world_to_map", Basis(Vector3.UP, -Iso.eff_angle()))
	mat.set_shader_parameter("fx_light_count", 0)
	return mat


static func _make_fx_mat(core: Color, edge: Color, intensity := 2.0, scroll := 2.5, scan := 0.0, fresnel := 0.0, fade_ends := 0.0) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = FX_SHADER
	m.set_shader_parameter("tint_core", core)
	m.set_shader_parameter("tint_edge", edge)
	m.set_shader_parameter("intensity", intensity)
	m.set_shader_parameter("scroll_speed", scroll)
	m.set_shader_parameter("scan_freq", scan)
	m.set_shader_parameter("fresnel_power", fresnel)
	m.set_shader_parameter("fade_ends", fade_ends)
	return m


func _build() -> void:
	var res := _load_resources(vehicle_key)
	manifest = res.manifest
	var fs_arr: Array = manifest.get("frame_size", [120.0, 120.0])
	frame_size = Vector2(float(fs_arr[0]), float(fs_arr[1]))
	draw_y_ratio = float(manifest.get("draw_y_ratio", 0.56))
	var cam_size := float(manifest.get("camera_size", 80.0))
	var cam_ty := float(manifest.get("camera_target_y", 10.5))

	viewport = SubViewport.new()
	viewport.size = Vector2i(384, 384)
	viewport.transparent_bg = true
	viewport.own_world_3d = true
	viewport.msaa_3d = Viewport.MSAA_4X
	viewport.positional_shadow_atlas_size = 0
	Ra3World3DStage.request_actor_capture(actor, viewport)
	add_child(viewport)

	world = Node3D.new()
	viewport.add_child(world)
	var light_rig := Lighting.install(world)
	if light_rig != null and "lights" in light_rig and light_rig.lights.size() > 0:
		var sun_light: DirectionalLight3D = light_rig.lights[0]
		sun_light.shadow_enabled = true
		sun_light.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
		sun_light.directional_shadow_max_distance = 180.0
		sun_light.shadow_bias = 0.08
		sun_light.shadow_normal_bias = 1.65
		sun_light.shadow_blur = 2.4

	hull = Node3D.new()
	world.add_child(hull)
	var pivot_arr: Array = manifest.get("turret_pivot", [0.0, 0.0, 0.0])
	turret_root = Node3D.new()
	turret_root.position = Vector3(float(pivot_arr[0]), float(pivot_arr[1]), float(pivot_arr[2]))
	hull.add_child(turret_root)

	fx_root = Node3D.new()
	hull.add_child(fx_root)
	fx_turret_root = Node3D.new()
	turret_root.add_child(fx_turret_root)

	var init_col: Color = actor._col if (actor != null and "_col" in actor) else Color(0.34, 0.66, 1.0)
	_house_color = init_col
	var meshes: Dictionary = res.meshes
	for pname: String in meshes.keys():
		var mat := _make_vehicle_material(manifest, init_col)
		mat.set_shader_parameter("stage_aircraft", vehicle_key == "orca")
		var surface := _load_armor_tex(vehicle_key + "_surface.res")
		if surface != null:
			mat.set_shader_parameter("panel_map", surface)
			mat.set_shader_parameter("has_panels", true)
			if pname not in ["turret", "gun", "rack", "repair"]:
				mat.set_shader_parameter("insignia", MARKINGS.get(vehicle_key, Vector3.ZERO))
				mat.set_shader_parameter("mark_style", MARKINGS.keys().find(vehicle_key))
		part_materials.append(mat)
		var mi := MeshInstance3D.new()
		mi.name = "Part_" + pname
		mi.mesh = meshes[pname]
		mi.material_override = mat
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		var is_turret_part := (pname in ["turret", "gun", "rack", "repair"])
		if is_turret_part:
			# World-built turrets (mtnk/htnk) subtract pivot; local-origin turrets (harv/fv) sit directly at pivot!
			if not bool(manifest.get("turret_local", false)):
				mi.position = -turret_root.position
			turret_root.add_child(mi)
		else:
			hull.add_child(mi)
		part_nodes[pname] = mi

	_build_3d_fx()

	camera = Camera3D.new()
	world.add_child(camera)
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = cam_size
	camera.position = Vector3(0.0, 86.60254, 150.0)
	camera.look_at(Vector3(0.0, cam_ty, 0.0), Vector3.UP)

	draw_rect = Rect2(-frame_size.x * 0.5, -frame_size.y * draw_y_ratio, frame_size.x, frame_size.y)
	sync_pose(true)


func _vec3(arr: Array, fallback := Vector3.ZERO) -> Vector3:
	if arr.size() < 3:
		return fallback
	return Vector3(float(arr[0]), float(arr[1]), float(arr[2]))


func _build_3d_fx() -> void:
	var anchors: Dictionary = manifest.get("anchors", {})
	match vehicle_key:
		"ttnk":
			# 1. Dynamic 3D jagged Tesla crown lightning arcs (saturated electric violet-blue core!)
			fx_arc_mesh = ImmediateMesh.new()
			fx_arc_node = MeshInstance3D.new()
			fx_arc_node.mesh = fx_arc_mesh
			var arc_mat := _make_fx_mat(Color(0.84, 0.66, 1.0, 0.96), Color(0.46, 0.18, 1.0, 0.94), 2.8, 5.0, 0.0, 0.0, 0.0)
			fx_arc_node.material_override = arc_mat
			fx_arc_node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			fx_root.add_child(fx_arc_node)
			fx_mats["arc"] = arc_mat

			# 2. 6 tight luminous 3D violet plasma flares right on the 6 copper electrode tips
			var orb_mat := _make_fx_mat(Color(0.76, 0.42, 1.0, 0.88), Color(0.42, 0.14, 1.0, 0.78), 2.4, 2.0, 0.0, 1.8, 0.0)
			fx_mats["orb"] = orb_mat
			var electrodes: Array = anchors.get("electrodes", [])
			var orbs: Array = []
			for i in electrodes.size():
				var sp := SphereMesh.new()
				sp.radius = 1.42
				sp.height = 2.84
				sp.radial_segments = 14
				sp.rings = 8
				var mi := MeshInstance3D.new()
				mi.mesh = sp
				mi.position = _vec3(electrodes[i])
				mi.material_override = orb_mat
				mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				fx_root.add_child(mi)
				orbs.append(mi)
			fx_nodes["orbs"] = orbs

		"tnkd":
			# 1. Dynamic 3D jagged cyan plasma arc suspended inside open twin railgun channel!
			fx_arc_mesh = ImmediateMesh.new()
			fx_arc_node = MeshInstance3D.new()
			fx_arc_node.mesh = fx_arc_mesh
			var arc_mat := _make_fx_mat(Color(0.82, 0.98, 1.0, 0.98), Color(0.22, 0.84, 1.0, 0.92), 2.9, 6.0, 0.0, 0.0, 0.0)
			fx_arc_node.material_override = arc_mat
			fx_arc_node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			fx_root.add_child(fx_arc_node)
			fx_mats["arc"] = arc_mat

			# 2. Triple true-3D accelerator energy torus rings perpendicular to the +X barrel!
			var ring_mat := _make_fx_mat(Color(0.72, 0.96, 1.0, 0.86), Color(0.18, 0.78, 1.0, 0.78), 2.2, 3.2, 0.0, 0.6, 0.0)
			fx_mats["ring"] = ring_mat
			var barrel_rings: Array = []
			var muzzle := _vec3(anchors.get("muzzle", [43.2, 18.9, 0.0]))
			for k in 3:
				var tm := TorusMesh.new()
				tm.inner_radius = 4.1 + float(k) * 0.55
				tm.outer_radius = 4.75 + float(k) * 0.55
				tm.rings = 24
				tm.ring_segments = 10
				var mi := MeshInstance3D.new()
				mi.mesh = tm
				mi.position = Vector3(muzzle.x - 1.2 - float(k) * 3.8, muzzle.y, muzzle.z)
				# Torus lies in XZ by default; rotate 90° around Z so ring encircles the +X barrel!
				mi.rotation_degrees = Vector3(0.0, 0.0, 90.0)
				mi.material_override = ring_mat
				mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				fx_root.add_child(mi)
				barrel_rings.append(mi)
			fx_nodes["barrel_rings"] = barrel_rings

			# 3. True-3D muzzle plasma corona sphere (naturally Z-occluded by rails)
			var m_orb := SphereMesh.new()
			m_orb.radius = 2.6
			m_orb.height = 5.2
			var m_node := MeshInstance3D.new()
			m_node.mesh = m_orb
			m_node.position = muzzle
			m_node.material_override = _make_fx_mat(Color(0.84, 0.98, 1.0, 0.78), Color(0.20, 0.82, 1.0, 0.62), 2.1, 2.8, 0.0, 1.5, 0.0)
			m_node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			fx_root.add_child(m_node)
			fx_nodes["muzzle_orb"] = m_node

			# 4. True-3D curved holographic radar fan arc right in front of the roof optic turret!
			var opt_pos := _vec3(anchors.get("optic", [0.8, 28.8, 0.0]))
			var holo_mat := _make_fx_mat(Color(0.55, 0.94, 1.0, 0.62), Color(0.14, 0.74, 1.0, 0.52), 1.85, 1.8, 26.0, 0.0, 0.14)
			fx_mats["holo"] = holo_mat
			var fan_mesh := _make_cyl_arc_mesh(5.2, 4.6, -0.78, 0.78, 14)
			var fan_node := MeshInstance3D.new()
			fan_node.mesh = fan_mesh
			fan_node.position = opt_pos + Vector3(1.8, 0.4, 0.0)
			fan_node.material_override = holo_mat
			fan_node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			fx_root.add_child(fan_node)
			fx_nodes["holo_fan"] = fan_node

			# 5. Ground-hugging true-3D magnetic lock rings under both braced hydraulic spades!
			var spade_rings: Array = []
			for sk: String in ["spade_l", "spade_r"]:
				var sp_pos := _vec3(anchors.get(sk, [26.8, 0.6, 15.8]))
				var holder := Node3D.new()
				holder.position = sp_pos
				fx_root.add_child(holder)
				for ri in 2:
					var st := TorusMesh.new()
					st.inner_radius = 4.2 + float(ri) * 2.2
					st.outer_radius = 4.9 + float(ri) * 2.3
					st.rings = 24
					st.ring_segments = 8
					var smi := MeshInstance3D.new()
					smi.mesh = st
					smi.material_override = ring_mat
					smi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
					holder.add_child(smi)
				spade_rings.append(holder)
			fx_nodes["spade_rings"] = spade_rings

		"mtnk":
			# Twin rear star-core 3D thruster exhaust cones + turret muzzle energy ring!
			var plume_mat := _make_fx_mat(Color(0.74, 0.96, 1.0, 0.85), Color(0.18, 0.68, 1.0, 0.72), 2.3, 5.5, 0.0, 0.9, 0.25)
			fx_mats["plume"] = plume_mat
			var plumes: Array = []
			for tk: String in ["thruster_l", "thruster_r"]:
				var cyl := CylinderMesh.new()
				cyl.top_radius = 0.22
				cyl.bottom_radius = 1.65
				cyl.height = 7.5
				cyl.radial_segments = 14
				var mi := MeshInstance3D.new()
				mi.mesh = cyl
				mi.position = _vec3(anchors.get(tk, [-22.4, 9.8, 6.2])) + Vector3(-3.8, 0.0, 0.0)
				mi.rotation_degrees = Vector3(0.0, 0.0, 90.0)
				mi.material_override = plume_mat
				mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				fx_root.add_child(mi)
				plumes.append(mi)
			fx_nodes["plumes"] = plumes

			var m_ring := TorusMesh.new()
			m_ring.inner_radius = 1.9
			m_ring.outer_radius = 2.4
			var mr_node := MeshInstance3D.new()
			mr_node.mesh = m_ring
			mr_node.position = _vec3(anchors.get("muzzle", [32.64, 12.94, 0.71])) - turret_root.position + Vector3(-2.5, 0.0, 0.0)
			mr_node.rotation_degrees = Vector3(0.0, 0.0, 90.0)
			mr_node.material_override = plume_mat
			mr_node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			fx_turret_root.add_child(mr_node)
			fx_nodes["muzzle_ring"] = mr_node

		"htnk":
			# Rising 3D furnace embers from twin chimney stacks + pulsating rear furnace core halo!
			var ember_mat := _make_fx_mat(Color(1.0, 0.78, 0.34, 0.92), Color(1.0, 0.32, 0.06, 0.82), 2.5, 4.0, 0.0, 1.2, 0.0)
			fx_mats["ember"] = ember_mat
			var sparks: Array = []
			for i in 6:
				var sp := SphereMesh.new()
				sp.radius = 0.75
				sp.height = 1.5
				sp.radial_segments = 8
				sp.rings = 6
				var mi := MeshInstance3D.new()
				mi.mesh = sp
				mi.material_override = ember_mat
				mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				fx_turret_root.add_child(mi)
				sparks.append(mi)
			fx_nodes["sparks"] = sparks

			var core_sp := SphereMesh.new()
			core_sp.radius = 3.2
			core_sp.height = 6.4
			var core_mi := MeshInstance3D.new()
			core_mi.mesh = core_sp
			core_mi.position = _vec3(anchors.get("furnace", [-10.0, 21.5, 0.0])) - turret_root.position
			core_mi.material_override = _make_fx_mat(Color(1.0, 0.62, 0.16, 0.55), Color(0.95, 0.24, 0.04, 0.45), 1.8, 2.2, 0.0, 1.8, 0.0)
			core_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			fx_turret_root.add_child(core_mi)
			fx_nodes["furnace_halo"] = core_mi

		"harv":
			# Volumetric 3D molten furnace core inside front claw + forward molten jet cone + 6 3D sparks!
			var lava_mat := _make_fx_mat(Color(1.0, 0.58, 0.10, 0.94), Color(1.0, 0.22, 0.02, 0.90), 2.8, 5.2, 0.0, 0.9, 0.18)
			fx_mats["lava"] = lava_mat
			var claw_pos := _vec3(anchors.get("claw_tip", [32.5, 19.8, 0.0]))
			var c_sp := SphereMesh.new()
			c_sp.radius = 3.1
			c_sp.height = 6.2
			var c_mi := MeshInstance3D.new()
			c_mi.mesh = c_sp
			c_mi.position = claw_pos
			c_mi.material_override = lava_mat
			c_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			fx_root.add_child(c_mi)
			fx_nodes["lava_core"] = c_mi

			var jet := CylinderMesh.new()
			jet.top_radius = 2.6
			jet.bottom_radius = 0.5
			jet.height = 11.0
			var jet_mi := MeshInstance3D.new()
			jet_mi.mesh = jet
			jet_mi.position = claw_pos + Vector3(5.6, -1.2, 0.0)
			jet_mi.rotation_degrees = Vector3(0.0, 0.0, -76.0)
			jet_mi.material_override = lava_mat
			jet_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			fx_root.add_child(jet_mi)
			fx_nodes["lava_jet"] = jet_mi

			var sparks: Array = []
			for i in 6:
				var sp := SphereMesh.new()
				sp.radius = 0.72
				sp.height = 1.44
				var mi := MeshInstance3D.new()
				mi.mesh = sp
				mi.material_override = lava_mat
				mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				fx_root.add_child(mi)
				sparks.append(mi)
			fx_nodes["sparks"] = sparks

		"fv":
			# Twin warm-yellow headlight 3D cones + translucent prism holo aura on deployed butterfly mirrors!
			var beam_mat := _make_fx_mat(Color(1.0, 0.92, 0.62, 0.42), Color(1.0, 0.76, 0.30, 0.25), 1.4, 1.0, 0.0, 0.8, 0.25)
			fx_mats["beam"] = beam_mat
			for lk: String in ["headlight_l", "headlight_r"]:
				var cone := CylinderMesh.new()
				cone.top_radius = 0.6
				cone.bottom_radius = 3.2
				cone.height = 10.5
				var mi := MeshInstance3D.new()
				mi.mesh = cone
				mi.position = _vec3(anchors.get(lk, [22.2, 8.2, 6.2])) + Vector3(5.2, -1.2, 0.0)
				mi.rotation_degrees = Vector3(0.0, 0.0, -78.0)
				mi.material_override = beam_mat
				mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				fx_root.add_child(mi)

			var prism_mat := _make_fx_mat(Color(0.58, 0.94, 1.0, 0.56), Color(1.0, 0.82, 0.42, 0.46), 1.9, 2.2, 24.0, 1.2, 0.12)
			fx_mats["prism"] = prism_mat
			var p_fan := _make_cyl_arc_mesh(8.5, 7.2, -0.85, 0.85, 14)
			var p_node := MeshInstance3D.new()
			p_node.mesh = p_fan
			p_node.position = _vec3(anchors.get("mirror_center", [-14.2, 23.5, 0.0]))
			p_node.material_override = prism_mat
			p_node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			fx_root.add_child(p_node)
			fx_nodes["prism_holo"] = p_node

		"orca":
			# Twin afterburner 3D blue plasma cones + wingtip strobe beacons!
			var ab_mat := _make_fx_mat(Color(0.76, 0.96, 1.0, 0.92), Color(0.18, 0.62, 1.0, 0.82), 2.6, 7.5, 0.0, 0.9, 0.25)
			fx_mats["afterburner"] = ab_mat
			var nozzles: Array = []
			for nk: String in ["nozzle_l", "nozzle_r"]:
				var cyl := CylinderMesh.new()
				cyl.top_radius = 0.28
				cyl.bottom_radius = 2.15
				cyl.height = 11.5
				var mi := MeshInstance3D.new()
				mi.mesh = cyl
				mi.position = _vec3(anchors.get(nk, [-22.5, 8.0, 6.6])) + Vector3(-5.8, 0.0, 0.0)
				mi.rotation_degrees = Vector3(0.0, 0.0, 90.0)
				mi.material_override = ab_mat
				mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				fx_root.add_child(mi)
				nozzles.append(mi)
			fx_nodes["nozzles"] = nozzles

			var tip_mat := _make_fx_mat(Color(0.62, 0.96, 1.0, 0.90), Color(0.15, 0.72, 1.0, 0.75), 2.2, 2.0, 0.0, 1.4, 0.0)
			fx_mats["tip"] = tip_mat
			for wk: String in ["wingtip_l", "wingtip_r"]:
				var sp := SphereMesh.new()
				sp.radius = 1.15
				sp.height = 2.30
				var mi := MeshInstance3D.new()
				mi.mesh = sp
				mi.position = _vec3(anchors.get(wk, [-8.5, 8.5, 22.0]))
				mi.material_override = tip_mat
				mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				fx_root.add_child(mi)


static func _make_cyl_arc_mesh(radius: float, height: float, a0: float, a1: float, segs: int) -> ArrayMesh:
	var verts := PackedVector3Array()
	var norms := PackedVector3Array()
	var uvs := PackedVector2Array()
	var h2 := height * 0.5
	for i in segs:
		var t0 := float(i) / float(segs)
		var t1 := float(i + 1) / float(segs)
		var ang0 := lerpf(a0, a1, t0)
		var ang1 := lerpf(a0, a1, t1)
		var c0 := cos(ang0)
		var s0 := sin(ang0)
		var c1 := cos(ang1)
		var s1 := sin(ang1)
		var p00 := Vector3(c0 * radius, -h2, s0 * radius)
		var p10 := Vector3(c1 * radius, -h2, s1 * radius)
		var p11 := Vector3(c1 * radius, h2, s1 * radius)
		var p01 := Vector3(c0 * radius, h2, s0 * radius)
		var n0 := Vector3(c0, 0.0, s0)
		var n1 := Vector3(c1, 0.0, s1)
		for v in [p00, p10, p11, p00, p11, p01]:
			verts.append(v)
		for nv in [n0, n1, n1, n0, n1, n0]:
			norms.append(nv)
		uvs.append(Vector2(t0, 0.0)); uvs.append(Vector2(t1, 0.0)); uvs.append(Vector2(t1, 1.0))
		uvs.append(Vector2(t0, 0.0)); uvs.append(Vector2(t1, 1.0)); uvs.append(Vector2(t0, 1.0))
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = norms
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return m


func _emit_3d_bolt(p_start: Vector3, p_end: Vector3, segs: int, jitter: float, width: float, seed_val: float) -> void:
	var pts: Array[Vector3] = []
	var dir := (p_end - p_start)
	var d_len := dir.length()
	if d_len < 0.05:
		return
	var fwd := dir / d_len
	var ref_up := Vector3.UP if absf(fwd.y) < 0.92 else Vector3.RIGHT
	var side_u := fwd.cross(ref_up).normalized()
	var side_v := fwd.cross(side_u).normalized()
	for i in segs + 1:
		var t := float(i) / float(segs)
		var p := p_start.lerp(p_end, t)
		if i > 0 and i < segs:
			var env := sin(t * PI)
			var j1 := sin(seed_val * 13.7 + float(i) * 4.31) * cos(seed_val * 5.3 + float(i) * 2.17)
			var j2 := cos(seed_val * 11.1 + float(i) * 3.73) * sin(seed_val * 7.9 + float(i) * 1.91)
			p += (side_u * j1 + side_v * j2) * jitter * env
		pts.append(p)
	# Emit two crossed ribbons along the 3D bolt so it reads crisp from every camera angle!
	for r_axis in [side_u, side_v]:
		var off: Vector3 = r_axis * width
		for i in segs:
			var a := pts[i]
			var b := pts[i + 1]
			var u0 := float(i) / float(segs)
			var u1 := float(i + 1) / float(segs)
			fx_arc_mesh.surface_set_normal(r_axis); fx_arc_mesh.surface_set_uv(Vector2(u0, 0.0)); fx_arc_mesh.surface_add_vertex(a - off)
			fx_arc_mesh.surface_set_normal(r_axis); fx_arc_mesh.surface_set_uv(Vector2(u1, 0.0)); fx_arc_mesh.surface_add_vertex(b - off)
			fx_arc_mesh.surface_set_normal(r_axis); fx_arc_mesh.surface_set_uv(Vector2(u1, 1.0)); fx_arc_mesh.surface_add_vertex(b + off)
			fx_arc_mesh.surface_set_normal(r_axis); fx_arc_mesh.surface_set_uv(Vector2(u0, 0.0)); fx_arc_mesh.surface_add_vertex(a - off)
			fx_arc_mesh.surface_set_normal(r_axis); fx_arc_mesh.surface_set_uv(Vector2(u1, 1.0)); fx_arc_mesh.surface_add_vertex(b + off)
			fx_arc_mesh.surface_set_normal(r_axis); fx_arc_mesh.surface_set_uv(Vector2(u0, 1.0)); fx_arc_mesh.surface_add_vertex(a + off)


func set_house_color(col: Color) -> void:
	_house_color = col
	for mat in part_materials:
		mat.set_shader_parameter("house_color", col)
	_render_needed = true


var _local_lights := PackedVector4Array()
var _stage_lights := PackedVector4Array()
var _light_transform := Transform3D.IDENTITY
var _lights_dirty := true

# Shared materials also serve orthographic previews. Keep stage coordinates separate.
func sync_stage_lights(pose: Transform3D) -> void:
	if _local_lights.is_empty() or (not _lights_dirty and pose == _light_transform):
		return
	_light_transform = pose
	_lights_dirty = false
	_stage_lights.resize(3)
	var scale_to_map := pose.basis.x.length()
	for i in _local_lights.size():
		var src := _local_lights[i]
		var pos := pose * Vector3(src.x, src.y, src.z)
		_stage_lights[i] = Vector4(pos.x, pos.y, pos.z, src.w * scale_to_map)
	for mat in part_materials:
		mat.set_shader_parameter("stage_fx_pos_rad", _stage_lights)

func _set_fx_lights(positions_radii: Array, colors: Array) -> void:
	var count := mini(3, mini(positions_radii.size(), colors.size()))
	if _local_lights.size() != count:
		_local_lights.resize(count)
		_lights_dirty = true
	var pos_arr := PackedVector4Array()
	var col_arr := PackedVector3Array()
	pos_arr.resize(3)
	col_arr.resize(3)
	for i in 3:
		if i < count:
			var pr: Vector4 = positions_radii[i]
			if _local_lights[i] != pr:
				_local_lights[i] = pr
				_lights_dirty = true
			# Transform local hull space into world space inside the SubViewport!
			var wp: Vector3 = hull.global_transform * Vector3(pr.x, pr.y, pr.z)
			pos_arr[i] = Vector4(wp.x, wp.y, wp.z, pr.w)
			col_arr[i] = colors[i]
		else:
			pos_arr[i] = Vector4(0.0, 0.0, 0.0, 1.0)
			col_arr[i] = Vector3.ZERO
	for mat in part_materials:
		mat.set_shader_parameter("fx_light_count", count)
		mat.set_shader_parameter("fx_light_pos_rad", pos_arr)
		mat.set_shader_parameter("fx_light_col", col_arr)


func _update_fx_and_state() -> void:
	var anchors: Dictionary = manifest.get("anchors", {})
	for m: ShaderMaterial in fx_mats.values():
		m.set_shader_parameter("phase", _clock)

	var offline_flag := false
	var pwr_level := 1.0
	var fx_pos: Array = []
	var fx_col: Array = []

	match vehicle_key:
		"ttnk":
			var state: Dictionary = actor.special.get("leizhu", {}) if (actor != null and "special" in actor) else {}
			offline_flag = float(state.get("shutdown_left", 0.0)) > 0.0 or (actor != null and bool(actor.get("_dead")))
			var supplying := bool(state.get("power_active", false)) and not offline_flag
			pwr_level = (1.35 if supplying else 1.0) * (0.90 + 0.14 * sin(_clock * 3.8))
			if fx_arc_mesh != null:
				fx_arc_mesh.clear_surfaces()
				var electrodes: Array = anchors.get("electrodes", [])
				var orbs: Array = fx_nodes.get("orbs", [])
				for o in orbs:
					(o as Node3D).visible = not offline_flag
				if not offline_flag and electrodes.size() >= 6:
					var pulse := 0.85 + 0.25 * sin(_clock * 9.0)
					for i in orbs.size():
						var sc := (1.18 if supplying else 0.92) + 0.16 * sin(_clock * 7.5 + float(i) * 1.1)
						(orbs[i] as Node3D).scale = Vector3.ONE * sc
					fx_arc_mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
					var step_t := floorf(_clock * 14.0)
					var ring_arcs := 6 if supplying else 3
					for k in ring_arcs:
						var i0 := (k * (1 if supplying else 2) + int(step_t)) % 6
						var i1 := (i0 + 1) % 6
						var p0 := _vec3(electrodes[i0])
						var p1 := _vec3(electrodes[i1])
						_emit_3d_bolt(p0, p1, 7, 2.4 if supplying else 1.7, 0.72 if supplying else 0.56, step_t + float(k) * 3.1)
					# Crown spire arcs leaping from center reactor to electrodes
					var apex := _vec3(anchors.get("reactor", [4.2, 24.8, 0.0])) + Vector3(0.0, 2.2, 0.0)
					for s_k in (3 if supplying else 2):
						var ti := (s_k * 2 + int(step_t * 0.7)) % 6
						_emit_3d_bolt(apex, _vec3(electrodes[ti]), 6, 1.9, 0.52, step_t * 1.3 + float(s_k) * 5.7)
					fx_arc_mesh.surface_end()
					var arc_m: ShaderMaterial = fx_mats.get("arc")
					if arc_m != null:
						arc_m.set_shader_parameter("intensity", (3.2 if supplying else 2.5) * pulse)
					# Real-time 3D violet crown light + amber core light bouncing onto copper coils & steel hull!
					fx_pos.append(Vector4(4.2, 30.0, 0.0, 42.0))
					fx_col.append(Vector3(0.68, 0.34, 1.25) * (1.35 if supplying else 0.95) * pulse)
					fx_pos.append(Vector4(4.2, 20.5, 0.0, 28.0))
					fx_col.append(Vector3(1.10, 0.62, 0.16) * (1.1 if supplying else 0.75))

		"tnkd":
			var state: Dictionary = actor.special.get("tungsten", {}) if (actor != null and "special" in actor) else {}
			var braced := bool(state.get("braced", true))
			var gauge_ready := bool(state.get("gauge_ready", false))
			if part_nodes.has("mobile"): (part_nodes["mobile"] as Node3D).visible = not braced
			if part_nodes.has("braced"): (part_nodes["braced"] as Node3D).visible = braced
			var pulse := 0.88 + 0.18 * sin(_clock * 5.5)
			pwr_level = (1.38 if gauge_ready else 1.05) * pulse
			# Animate 3D barrel accelerator rings & spade magnetic rings
			var barrel_rings: Array = fx_nodes.get("barrel_rings", [])
			for k in barrel_rings.size():
				var rnode := barrel_rings[k] as Node3D
				rnode.rotation.x = _clock * (2.6 + float(k) * 0.8) * (1.0 if k % 2 == 0 else -1.0)
				var rsc := 1.0 + 0.07 * sin(_clock * 6.0 - float(k) * 1.4) + (0.12 if gauge_ready else 0.0)
				rnode.scale = Vector3(rsc, 1.0, rsc)
			var spade_rings: Array = fx_nodes.get("spade_rings", [])
			for sr in spade_rings:
				var snode := sr as Node3D
				snode.visible = braced
				if braced:
					snode.rotation.y = _clock * 1.8
			if fx_nodes.has("holo_fan"):
				var hnode := fx_nodes["holo_fan"] as Node3D
				hnode.rotation.y = sin(_clock * 1.6) * 0.18
			if fx_arc_mesh != null:
				fx_arc_mesh.clear_surfaces()
				fx_arc_mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
				var b_start := _vec3(anchors.get("breech", [20.0, 18.9, 0.0]))
				var b_end := _vec3(anchors.get("muzzle", [43.2, 18.9, 0.0]))
				var st_t := floorf(_clock * 16.0)
				_emit_3d_bolt(b_start, b_end, 9, 1.45 if gauge_ready else 1.05, 0.58 if gauge_ready else 0.44, st_t)
				_emit_3d_bolt(b_start + Vector3(2.0, 0.0, 0.0), b_end, 8, 1.25, 0.36, st_t + 9.4)
				fx_arc_mesh.surface_end()
			fx_pos.append(Vector4(36.0, 19.5, 0.0, 40.0))
			fx_col.append(Vector3(0.24, 0.92, 1.28) * (1.35 if gauge_ready else 0.95) * pulse)
			fx_pos.append(Vector4(16.0, 19.0, 0.0, 32.0))
			fx_col.append(Vector3(0.18, 0.78, 1.15) * 0.78)

		"mtnk":
			var vel_m: Vector2 = actor.get("velocity") if (actor != null and "velocity" in actor) else Vector2.ZERO
			var active: bool = actor != null and (vel_m.length_squared() > 1.0 or is_instance_valid(actor.get("attack_target")) or bool(actor.get("selected")))
			var pulse := 0.85 + 0.25 * sin(_clock * 4.2)
			pwr_level = (1.32 if active else 0.92) * pulse
			var plumes: Array = fx_nodes.get("plumes", [])
			for pl in plumes:
				var pn := pl as Node3D
				var len_s := (1.18 if active else 0.65) + 0.18 * sin(_clock * 11.0)
				pn.scale = Vector3(1.0, len_s, 1.0)
			if fx_nodes.has("muzzle_ring"):
				(fx_nodes["muzzle_ring"] as Node3D).rotation.x = _clock * 3.0
			fx_pos.append(Vector4(-23.0, 11.0, 0.0, 30.0))
			fx_col.append(Vector3(0.22, 0.88, 1.25) * (1.05 if active else 0.62) * pulse)

		"htnk":
			var vel_h: Vector2 = actor.get("velocity") if (actor != null and "velocity" in actor) else Vector2.ZERO
			var active: bool = actor != null and (vel_h.length_squared() > 1.0 or is_instance_valid(actor.get("attack_target")) or bool(actor.get("selected")))
			var pulse := 0.86 + 0.22 * sin(_clock * 3.8)
			pwr_level = (1.30 if active else 0.95) * pulse
			var sparks: Array = fx_nodes.get("sparks", [])
			var st_l := _vec3(anchors.get("stack_l", [-12.0, 23.8, 6.6])) - turret_root.position
			var st_r := _vec3(anchors.get("stack_r", [-12.0, 23.8, -6.6])) - turret_root.position
			for i in sparks.size():
				var base_p := st_l if (i % 2 == 0) else st_r
				var t := fposmod(_clock * 1.15 + float(i) * 0.167, 1.0)
				var sp_node := sparks[i] as Node3D
				sp_node.position = base_p + Vector3(sin(t * TAU + float(i)) * 1.4, t * 11.5, cos(t * TAU + float(i)) * 1.4)
				sp_node.scale = Vector3.ONE * lerpf(1.1, 0.18, t)
			fx_pos.append(Vector4(-10.0, 22.5, 0.0, 36.0))
			fx_col.append(Vector3(1.25, 0.48, 0.12) * (1.15 if active else 0.72) * pulse)

		"harv":
			var cargo := float(actor.get("cargo")) if (actor != null and "cargo" in actor) else 0.0
			var is_preview := actor != null and (actor.has_method("cosmetic_preview_travel") or bool(actor.get_meta("stack_preview", false)))
			var laden := cargo > 1.0 or is_preview
			var state: Dictionary = actor.special.get("convoy", {}) if (actor != null and "special" in actor) else {}
			var pressing := float(state.get("press_left", 0.0)) > 0.0
			if part_nodes.has("empty"): (part_nodes["empty"] as Node3D).visible = (not laden and not pressing)
			if part_nodes.has("laden"): (part_nodes["laden"] as Node3D).visible = (laden and not pressing)
			if part_nodes.has("press"): (part_nodes["press"] as Node3D).visible = pressing
			var claw_p := _vec3(anchors.get("claw_press" if pressing else "claw_tip", [32.5, 19.8, 0.0]))
			var pulse := 0.88 + 0.22 * sin(_clock * 6.0)
			if fx_nodes.has("lava_core"):
				var lc := fx_nodes["lava_core"] as Node3D
				lc.position = claw_p
				lc.scale = Vector3.ONE * ((1.25 if pressing else (1.05 if laden else 0.72)) * pulse)
			if fx_nodes.has("lava_jet"):
				var lj := fx_nodes["lava_jet"] as Node3D
				lj.visible = laden or pressing
				lj.position = claw_p + Vector3(5.6, -1.2, 0.0)
				lj.scale = Vector3(1.0, (1.28 if pressing else 0.92) * pulse, 1.0)
			var sparks: Array = fx_nodes.get("sparks", [])
			for i in sparks.size():
				var t := fposmod(_clock * 1.45 + float(i) * 0.167, 1.0)
				var sp_n := sparks[i] as Node3D
				sp_n.position = claw_p + Vector3(3.0 + t * 14.0, sin(t * PI) * 5.2 - t * 6.0, sin(float(i) * 2.3) * 4.5 * t)
				sp_n.scale = Vector3.ONE * lerpf(1.15, 0.2, t)
			fx_pos.append(Vector4(claw_p.x, claw_p.y, claw_p.z, 46.0))
			fx_col.append(Vector3(1.35, 0.56, 0.12) * (1.45 if pressing else (1.05 if laden else 0.55)) * pulse)

		"fv":
			var state: Dictionary = actor.special.get("convoy", {}) if (actor != null and "special" in actor) else {}
			var deployed := _mirror_open_ra3_map(state) if Ra3World3DStage.stage_active_for_actor(actor) else _mirror_open_ra2_map(state)
			if part_nodes.has("cruise"): (part_nodes["cruise"] as Node3D).visible = not deployed
			if part_nodes.has("open"): (part_nodes["open"] as Node3D).visible = deployed
			var head_kind := str(state.get("head", "rack"))
			for hk: String in ["rack", "gun", "repair"]:
				if part_nodes.has(hk):
					(part_nodes[hk] as Node3D).visible = (hk == head_kind)
			if fx_nodes.has("prism_holo"):
				var ph := fx_nodes["prism_holo"] as Node3D
				ph.visible = deployed
				ph.rotation.y = sin(_clock * 1.8) * 0.15
			if deployed:
				fx_pos.append(Vector4(-14.2, 24.5, 0.0, 42.0))
				fx_col.append(Vector3(0.32, 0.88, 1.22) * (0.90 + 0.15 * sin(_clock * 4.0)))

		"orca":
			var vel_o: Vector2 = actor.get("velocity") if (actor != null and "velocity" in actor) else Vector2(40.0, 0.0)
			var speed: float = vel_o.length()
			var boost := clampf(speed / 90.0, 0.55, 1.35)
			var nozzles: Array = fx_nodes.get("nozzles", [])
			for nz in nozzles:
				var nn := nz as Node3D
				nn.scale = Vector3(1.0, boost * (0.90 + 0.18 * sin(_clock * 18.0)), 1.0)
			fx_pos.append(Vector4(-25.0, 8.0, 0.0, 36.0))
			fx_col.append(Vector3(0.24, 0.78, 1.28) * boost)

	for mat in part_materials:
		mat.set_shader_parameter("offline", offline_flag)
		mat.set_shader_parameter("power_level", pwr_level)
	_set_fx_lights(fx_pos, fx_col)


func _mirror_open_ra2_map(state: Dictionary) -> bool:
	return bool(state.get("mirror_open", false)) or (actor != null and (actor.has_method("cosmetic_preview_travel") or bool(actor.get_meta("stack_preview", false))))

func _mirror_open_ra3_map(state: Dictionary) -> bool:
	return float(state.get("projection_cd", 0.0)) > 12.0

func sync_physics_pose() -> bool:
	sync_pose(false)
	if not _render_needed or viewport == null: return false
	if Ra3World3DStage.stage_active_for_actor(actor):
		viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
		return false
	viewport.render_target_update_mode = SubViewport.UPDATE_ONCE
	_render_needed = false
	return true

func sync_pose(force := false) -> void:
	if actor == null or hull == null:
		return
	var map_angle := Iso.eff_angle()
	var angle: float = float(actor.get("hull_angle")) if "hull_angle" in actor else 0.0
	var tur: float = float(actor.get("turret_angle")) if "turret_angle" in actor else angle
	if not force and is_equal_approx(angle, _last_angle) and is_equal_approx(tur, _last_turret) and is_equal_approx(map_angle, _last_map_angle):
		return
	_last_angle = angle
	_last_turret = tur
	_last_map_angle = map_angle
	hull.rotation.y = map_angle - angle
	if turret_root != null:
		var rel_tur := -(tur - angle)
		turret_root.rotation.y = rel_tur
		var piv: Array = manifest.get("turret_pivot", [0.0, 0.0, 0.0])
		var recoil_vec := Vector3(-_recoil_offset, 0.0, 0.0).rotated(Vector3.UP, rel_tur)
		turret_root.position = Vector3(float(piv[0]), float(piv[1]), float(piv[2])) + recoil_vec
	var w2m := Basis(Vector3.UP, -map_angle)
	for mat in part_materials:
		mat.set_shader_parameter("world_to_map", w2m)
	_render_needed = true


func _update_resolution(on_screen: bool) -> void:
	var side := MIN_RESOLUTION
	if on_screen and actor != null:
		var d: float = float(Density.pixel_density(actor))
		side = clampi(ceili(frame_size.x * d * 2.0 / 128.0) * 128, MIN_RESOLUTION, MAX_RESOLUTION)
	var target := Vector2i(side, side)
	if viewport.size != target:
		viewport.size = target
		viewport.render_target_update_mode = SubViewport.UPDATE_ONCE
		_render_needed = true


func tick_model(dt: float) -> void:
	if actor == null or viewport == null:
		return
	if not Ra3World3DStage.actor_visible_for_3d_subviewport(actor):
		if not Ra3World3DStage.stage_active_for_actor(actor): _update_resolution(false)
		viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
		_suspended = true
		return
	if Ra3World3DStage.stage_active_for_actor(actor):
		_tick_hero_ra3_map(dt)
	else:
		_tick_hero_ra2_map(dt)

func _tick_hero_ra2_map(dt: float) -> void:
	var sp := actor.get_global_transform_with_canvas().origin
	if not actor.get_viewport_rect().grow(220).has_point(sp):
		_update_resolution(false)
		viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
		_suspended = true
		return
	_update_resolution(true)
	if _advance_hero_pose(dt):
		viewport.render_target_update_mode = SubViewport.UPDATE_ONCE
		actor.queue_redraw()

func _tick_hero_ra3_map(dt: float) -> void:
	_advance_hero_pose(dt)
	viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED

func _advance_hero_pose(dt: float) -> bool:
	# Detect firing muzzle flash for crisp real-3D turret recoil kick!
	var mf := float(actor.get("_muzzle_flash")) if "_muzzle_flash" in actor else 0.0
	if mf > _last_muzzle_flash + 0.01:
		_recoil_offset = 2.6
	_last_muzzle_flash = mf
	if _recoil_offset > 0.01:
		_recoil_offset = maxf(0.0, _recoil_offset - dt * 11.0)
		_render_needed = true

	sync_pose(_suspended)
	_suspended = false
	var step := maxf(0.0, dt)
	_clock = fposmod(_clock + step, 600.0)
	_anim_accum += step
	if _anim_accum >= 1.0 / 30.0 or _render_needed:
		_anim_accum = 0.0
		_update_fx_and_state()
		_render_needed = false
		return true
	return false

func draw_on(u: Node2D, opacity: float, lift: float) -> void:
	if actor != null and hull != null:
		sync_pose(false)
		if _render_needed and viewport != null:
			viewport.render_target_update_mode = SubViewport.UPDATE_ONCE
			_render_needed = false
	var tex := viewport.get_texture()
	if tex == null:
		return
	var rect := Rect2(draw_rect.position - Vector2(0.0, lift), draw_rect.size)
	Iso.shadow(u, Vector2(2.0, 3.0), u.radius * 1.12, 0.36 * opacity)
	u.draw_texture_rect(tex, rect, false, Color(1.0, 1.0, 1.0, opacity))
	Outline.capture(u, tex, rect, Rect2(Vector2.ZERO, Vector2(tex.get_size())), opacity)
	u._body_bounds = Rect2(rect.position + frame_size * 0.18, frame_size * 0.64)
