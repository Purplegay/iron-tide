class_name ChroniclesTowerPlacementPreview
extends Node3D
## 玩家战地防御塔 3D 选点放置虚影预览（纯正 RA2 真 3D 炮台/磁能炉全息虚影 + 射程圈 + 朝向箭头）。

var tower_id: String = ""
var spec: Dictionary = {}
var is_valid_spot: bool = false
var pulse_time: float = 0.0

var pad_mesh: MeshInstance3D
var pad_mat: StandardMaterial3D
var outer_ring: MeshInstance3D
var outer_ring_mat: StandardMaterial3D
var range_ring: MeshInstance3D
var range_ring_mat: StandardMaterial3D
var dir_arrow: MeshInstance3D
var dir_arrow_mat: StandardMaterial3D
var preview_3d: ChroniclesRa2Structures3D

func setup(p_spec: Dictionary) -> void:
	spec = p_spec
	tower_id = str(spec.get("id", "SENTRY"))

	pad_mesh = MeshInstance3D.new()
	pad_mesh.name = "PreviewPad"
	var cm := CylinderMesh.new()
	cm.top_radius = 1.45
	cm.bottom_radius = 1.68
	cm.height = 0.22
	pad_mesh.mesh = cm
	pad_mesh.position = Vector3(0.0, 0.11, 0.0)
	pad_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	pad_mat = StandardMaterial3D.new()
	pad_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	pad_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	pad_mat.albedo_color = Color(0.24, 0.96, 0.58, 0.36)
	pad_mat.emission_enabled = true
	pad_mat.emission = Color(0.24, 0.96, 0.58)
	pad_mat.emission_energy_multiplier = 1.2
	pad_mesh.material_override = pad_mat
	add_child(pad_mesh)

	outer_ring = MeshInstance3D.new()
	outer_ring.name = "PreviewFootprintRing"
	var tm := TorusMesh.new()
	tm.inner_radius = 1.62
	tm.outer_radius = 1.80
	tm.rings = 32
	outer_ring.mesh = tm
	outer_ring.position = Vector3(0.0, 0.08, 0.0)
	outer_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	outer_ring_mat = StandardMaterial3D.new()
	outer_ring_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	outer_ring_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	outer_ring_mat.albedo_color = Color(0.32, 1.0, 0.68, 0.88)
	outer_ring_mat.emission_enabled = true
	outer_ring_mat.emission = Color(0.32, 1.0, 0.68)
	outer_ring_mat.emission_energy_multiplier = 2.0
	outer_ring.material_override = outer_ring_mat
	add_child(outer_ring)

	var is_power := str(spec.get("category", "")) == "power" or int(spec.get("power_delta", 0)) > 0
	var atk_range := 3.2 if is_power else maxf(4.0, float(spec.get("range", 27.0)))
	range_ring = MeshInstance3D.new()
	range_ring.name = "PreviewRangeRing"
	range_ring.mesh = _build_range_ring_mesh(atk_range, 56)
	range_ring.position = Vector3(0.0, 0.10, 0.0)
	range_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	range_ring_mat = StandardMaterial3D.new()
	range_ring_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	range_ring_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	range_ring_mat.albedo_color = Color(0.32, 0.96, 0.68, 0.42)
	range_ring_mat.emission_enabled = true
	range_ring_mat.emission = Color(0.32, 0.96, 0.68)
	range_ring_mat.emission_energy_multiplier = 1.3
	range_ring.material_override = range_ring_mat
	add_child(range_ring)

	dir_arrow = MeshInstance3D.new()
	dir_arrow.name = "PreviewDirectionArrow"
	var am := PrismMesh.new()
	am.size = Vector3(0.68, 0.95, 0.14)
	dir_arrow.mesh = am
	dir_arrow.rotation_degrees.x = -90.0
	dir_arrow.position = Vector3(0.0, 0.16, -2.25)
	dir_arrow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	dir_arrow_mat = StandardMaterial3D.new()
	dir_arrow_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	dir_arrow_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	dir_arrow_mat.albedo_color = Color(0.45, 1.0, 0.72, 0.90)
	dir_arrow_mat.emission_enabled = true
	dir_arrow_mat.emission = Color(0.45, 1.0, 0.72)
	dir_arrow_mat.emission_energy_multiplier = 2.0
	dir_arrow.material_override = dir_arrow_mat
	dir_arrow.visible = not is_power
	add_child(dir_arrow)

	var model_kind := "POWER_PLANT" if is_power else tower_id
	preview_3d = ChroniclesRa2Structures3D.new()
	preview_3d.name = "Preview3DModel"
	add_child(preview_3d)
	preview_3d.setup(model_kind, ChroniclesCatalog.ally_house_hex(), true)
	preview_3d.position = Vector3(0.0, 0.22, 0.0)

	apply_state(false, Vector3(0.0, 0.0, -1.0), Vector3(0.0, 3.0, 10.0), 0.0)

func _build_range_ring_mesh(radius: float, segments: int) -> ImmediateMesh:
	var im := ImmediateMesh.new()
	im.surface_begin(Mesh.PRIMITIVE_LINE_STRIP)
	for i in range(segments + 1):
		var a := float(i) / float(segments) * TAU
		im.surface_add_vertex(Vector3(cos(a) * radius, 0.0, sin(a) * radius))
	im.surface_end()
	return im

func apply_state(valid: bool, facing_dir: Vector3, _camera_pos: Vector3, dt: float) -> void:
	is_valid_spot = valid
	pulse_time += dt
	var pulse := 0.85 + sin(pulse_time * 7.5) * 0.15

	var flat_dir := Vector3(facing_dir.x, 0.0, facing_dir.z)
	if flat_dir.length_squared() < 0.001:
		flat_dir = Vector3(0.0, 0.0, -1.0)
	else:
		flat_dir = flat_dir.normalized()

	var arrow_yaw := atan2(-flat_dir.x, -flat_dir.z)
	if dir_arrow != null:
		dir_arrow.position = Vector3(flat_dir.x * 2.25, 0.16, flat_dir.z * 2.25)
		dir_arrow.rotation = Vector3(-PI * 0.5, arrow_yaw, 0.0)

	var main_col := Color(0.26, 0.98, 0.62) if valid else Color(1.0, 0.28, 0.22)
	var sprite_alpha := (0.64 if valid else 0.50) * pulse

	if pad_mat != null:
		pad_mat.albedo_color = Color(main_col.r, main_col.g, main_col.b, 0.34 * pulse)
		pad_mat.emission = main_col
	if outer_ring_mat != null:
		outer_ring_mat.albedo_color = Color(main_col.r, main_col.g, main_col.b, 0.90 * pulse)
		outer_ring_mat.emission = main_col
	if range_ring_mat != null:
		range_ring_mat.albedo_color = Color(main_col.r, main_col.g, main_col.b, 0.44 if valid else 0.28)
		range_ring_mat.emission = main_col
	if dir_arrow_mat != null:
		dir_arrow_mat.albedo_color = Color(main_col.r, main_col.g, main_col.b, 0.90)
		dir_arrow_mat.emission = main_col

	if preview_3d != null:
		preview_3d.set_holo_color(main_col, sprite_alpha)
		preview_3d.update_pose(dt, flat_dir)
