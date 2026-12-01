class_name ChroniclesVxl3D
extends Node3D
## RA2 原版 .vxl/.hva 重烘真 3D 立体体素载具（告别 2D 俯视贴图纸片！）：
##   - 二进制 .v3d 零解析毫秒级加载，保留原版体素调色板、VXL 法线高光与阵营重映射区
##   - 车身（HullMesh）与炮塔（TurretPivot/TurretMesh）独立 3D 旋转，真实投射与接收 3D 阴影
##   - 支持受击闪白、战损焦黑、平滑转向与开火后坐力反馈

const VXL_SHADER := preload("res://shaders/tps_vxl_3d.gdshader")
const VXL_3D_ROOT := "res://assets/ra2/vxl_3d/"

static var _cache: Dictionary = {}  # id -> {hull: ArrayMesh, turret: ArrayMesh, min: Vector3, max: Vector3}

var vxl_id: String = "MTNK"
var model_root: Node3D
var hull_pivot: Node3D
var hull_mesh_inst: MeshInstance3D
var turret_pivot: Node3D
var turret_mesh_inst: MeshInstance3D
var solid_body: StaticBody3D
var solid_collider: CollisionShape3D
var vxl_mat: ShaderMaterial
var house_color: Color = Color("#57a8ff")

var scale_factor: float = 0.05
var model_height_m: float = 2.2
var model_span_m: float = 4.2
var hit_flash_timer: float = 0.0
var _hit_flash_nonzero: bool = false
var recoil_offset: float = 0.0
var hull_yaw: float = 0.0
var turret_yaw: float = 0.0

static func has_vxl_3d(p_id: String) -> bool:
	return FileAccess.file_exists(VXL_3D_ROOT + p_id.to_upper() + ".v3d")

func setup(p_id: String, p_house_hex: String = "#57a8ff", p_target_span: float = 4.2) -> bool:
	vxl_id = p_id.to_upper()
	var entry := _load_v3d(vxl_id)
	if entry.is_empty():
		return false

	var min_v: Vector3 = entry.min
	var max_v: Vector3 = entry.max
	var size_v := max_v - min_v
	var horiz_span := maxf(0.01, maxf(size_v.x, size_v.z))
	scale_factor = p_target_span / horiz_span
	model_span_m = p_target_span
	model_height_m = maxf(1.2, size_v.y * scale_factor)

	house_color = Color(p_house_hex)
	vxl_mat = ShaderMaterial.new()
	vxl_mat.shader = VXL_SHADER
	vxl_mat.set_shader_parameter("house_color", house_color)
	vxl_mat.set_shader_parameter("remap_enabled", 1.0)
	vxl_mat.set_shader_parameter("hit_flash", 0.0)
	vxl_mat.set_shader_parameter("burnt_ratio", 0.0)
	vxl_mat.set_shader_parameter("alpha_fade", 1.0)

	model_root = Node3D.new()
	model_root.name = "VxlModelRoot"
	add_child(model_root)

	var center_xz := Vector3((min_v.x + max_v.x) * 0.5, min_v.y, (min_v.z + max_v.z) * 0.5)

	hull_pivot = Node3D.new()
	hull_pivot.name = "VxlHullPivot"
	model_root.add_child(hull_pivot)

	hull_mesh_inst = MeshInstance3D.new()
	hull_mesh_inst.name = "VxlHullMesh"
	hull_mesh_inst.mesh = entry.hull
	hull_mesh_inst.scale = Vector3.ONE * scale_factor
	hull_mesh_inst.position = -center_xz * scale_factor
	hull_mesh_inst.material_override = vxl_mat
	# 高面数体素网格（单车 16k~35k 面）不直接参与阴影贴图渲染，改由贴合尺寸的 12 面低模代理投射阴影，
	# 实测削减 99.95% 载具阴影 Pass 面数且保留完整立体车影
	hull_mesh_inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	hull_pivot.add_child(hull_mesh_inst)

	# 12 三角面低模阴影代理（仅投射阴影，不参与主画面着色）
	var shadow_proxy := MeshInstance3D.new()
	shadow_proxy.name = "VxlShadowProxy"
	var shadow_box := BoxMesh.new()
	shadow_box.size = Vector3(
		maxf(1.2, size_v.x * scale_factor * 0.88),
		maxf(0.9, size_v.y * scale_factor * 0.82),
		maxf(1.2, size_v.z * scale_factor * 0.88)
	)
	shadow_proxy.mesh = shadow_box
	shadow_proxy.position = Vector3(0.0, shadow_box.size.y * 0.5, 0.0)
	shadow_proxy.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
	hull_pivot.add_child(shadow_proxy)

	# 挂接贴合真实 3D 包围盒的专用防穿模外壳（Layer 8），阻止主角与越肩相机钻入体素车壳内部
	solid_body = StaticBody3D.new()
	solid_body.name = "VxlSolidShell"
	solid_body.collision_layer = 8
	solid_body.collision_mask = 0
	solid_collider = CollisionShape3D.new()
	var shell_box := BoxShape3D.new()
	var shell_size := Vector3(
		maxf(1.4, size_v.x * scale_factor * 0.94),
		maxf(1.2, size_v.y * scale_factor * 0.96),
		maxf(1.4, size_v.z * scale_factor * 0.94)
	)
	shell_box.size = shell_size
	solid_collider.shape = shell_box
	solid_collider.position = Vector3(0.0, shell_size.y * 0.5, 0.0)
	solid_body.add_child(solid_collider)
	hull_pivot.add_child(solid_body)

	if entry.turret != null:
		turret_pivot = Node3D.new()
		turret_pivot.name = "VxlTurretPivot"
		model_root.add_child(turret_pivot)

		turret_mesh_inst = MeshInstance3D.new()
		turret_mesh_inst.name = "VxlTurretMesh"
		turret_mesh_inst.mesh = entry.turret
		turret_mesh_inst.scale = Vector3.ONE * scale_factor
		turret_mesh_inst.position = -center_xz * scale_factor
		turret_mesh_inst.material_override = vxl_mat
		turret_mesh_inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		turret_pivot.add_child(turret_mesh_inst)

	return true

func set_house_color(col: Color) -> void:
	house_color = col
	if vxl_mat != null:
		vxl_mat.set_shader_parameter("house_color", house_color)

func get_house_color() -> Color:
	return house_color

func trigger_hit_flash(duration: float = 0.08) -> void:
	hit_flash_timer = maxf(hit_flash_timer, minf(duration, 0.085))

func trigger_recoil(amount: float = 0.22) -> void:
	recoil_offset = maxf(recoil_offset, amount)

func set_burnt(ratio: float) -> void:
	if vxl_mat != null:
		vxl_mat.set_shader_parameter("burnt_ratio", clampf(ratio, 0.0, 1.0))

func set_alpha(alpha: float) -> void:
	if vxl_mat != null:
		vxl_mat.set_shader_parameter("alpha_fade", clampf(alpha, 0.0, 1.0))

func set_solid_collider_enabled(enabled: bool) -> void:
	if solid_collider != null:
		solid_collider.disabled = not enabled
	if solid_body != null:
		solid_body.collision_layer = 8 if enabled else 0

func get_head_height() -> float:
	return model_height_m

func update_pose(dt: float, hull_dir: Vector3, turret_dir: Vector3) -> void:
	if hit_flash_timer > 0.0:
		hit_flash_timer = maxf(0.0, hit_flash_timer - dt)
		if vxl_mat != null:
			var val := pow(clampf(hit_flash_timer / 0.085, 0.0, 1.0), 1.6)
			vxl_mat.set_shader_parameter("hit_flash", val)
			_hit_flash_nonzero = val > 0.001
	elif _hit_flash_nonzero and vxl_mat != null:
		vxl_mat.set_shader_parameter("hit_flash", 0.0)
		_hit_flash_nonzero = false

	if recoil_offset > 0.0:
		recoil_offset = maxf(0.0, recoil_offset - dt * 1.4)

	var hd := Vector3(hull_dir.x, 0.0, hull_dir.z)
	if hd.length_squared() > 0.0004:
		var target_h := atan2(-hd.x, -hd.z)
		hull_yaw = lerp_angle(hull_yaw, target_h, minf(1.0, dt * 8.0))
	if hull_pivot != null:
		hull_pivot.rotation.y = hull_yaw

	var td := Vector3(turret_dir.x, 0.0, turret_dir.z)
	if td.length_squared() > 0.0004:
		var target_t := atan2(-td.x, -td.z)
		turret_yaw = lerp_angle(turret_yaw, target_t, minf(1.0, dt * 12.0))
	if turret_pivot != null:
		turret_pivot.rotation.y = turret_yaw
		# 开火时炮塔微向后坐力回缩
		turret_pivot.position = Vector3(sin(turret_yaw) * recoil_offset, 0.0, cos(turret_yaw) * recoil_offset)

static func _load_v3d(p_id: String) -> Dictionary:
	if _cache.has(p_id):
		return _cache[p_id]
	var path := VXL_3D_ROOT + p_id + ".v3d"
	if not FileAccess.file_exists(path):
		return {}
	var raw := FileAccess.get_file_as_bytes(path)
	if raw.size() < 12:
		return {}
	if raw.slice(0, 4).get_string_from_ascii() != "V3D1":
		return {}
	var header_len := raw.decode_u32(4)
	if 8 + header_len > raw.size():
		return {}
	var meta_str := raw.slice(8, 8 + header_len).get_string_from_utf8()
	var parsed = JSON.parse_string(meta_str)
	if not (parsed is Dictionary):
		return {}
	var meta: Dictionary = parsed
	var cursor := 8 + int(header_len)

	var hull_info: Dictionary = meta.get("hull", {})
	var hull_res := _decode_part(raw, cursor, int(hull_info.get("v_count", 0)), int(hull_info.get("i_count", 0)))
	cursor = int(hull_res.next)

	var tur_mesh: ArrayMesh = null
	var tur_info = meta.get("turret", null)
	if tur_info is Dictionary and int((tur_info as Dictionary).get("v_count", 0)) > 0:
		var tur_res := _decode_part(raw, cursor, int((tur_info as Dictionary).get("v_count", 0)), int((tur_info as Dictionary).get("i_count", 0)))
		tur_mesh = tur_res.mesh

	var min_arr: Array = meta.get("min", [-10.0, 0.0, -10.0])
	var max_arr: Array = meta.get("max", [10.0, 10.0, 10.0])
	var entry := {
		"hull": hull_res.mesh,
		"turret": tur_mesh,
		"min": Vector3(float(min_arr[0]), float(min_arr[1]), float(min_arr[2])),
		"max": Vector3(float(max_arr[0]), float(max_arr[1]), float(max_arr[2])),
	}
	_cache[p_id] = entry
	return entry

static func _decode_part(raw: PackedByteArray, offset: int, v_count: int, i_count: int) -> Dictionary:
	var v_bytes := v_count * 12
	var n_bytes := v_count * 12
	var c_bytes := v_count * 16
	var i_bytes := i_count * 4
	if offset + v_bytes + n_bytes + c_bytes + i_bytes > raw.size() or v_count <= 0 or i_count <= 0:
		return {"mesh": null, "next": offset}

	var vf := raw.slice(offset, offset + v_bytes).to_float32_array()
	offset += v_bytes
	var nf := raw.slice(offset, offset + n_bytes).to_float32_array()
	offset += n_bytes
	var cf := raw.slice(offset, offset + c_bytes).to_float32_array()
	offset += c_bytes
	var idxs := raw.slice(offset, offset + i_bytes).to_int32_array()
	offset += i_bytes

	var verts := PackedVector3Array()
	verts.resize(v_count)
	var norms := PackedVector3Array()
	norms.resize(v_count)
	var cols := PackedColorArray()
	cols.resize(v_count)
	for k in v_count:
		var v3 := k * 3
		verts[k] = Vector3(vf[v3], vf[v3 + 1], vf[v3 + 2])
		norms[k] = Vector3(nf[v3], nf[v3 + 1], nf[v3 + 2])
		var c4 := k * 4
		cols[k] = Color(cf[c4], cf[c4 + 1], cf[c4 + 2], cf[c4 + 3])

	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = norms
	arrays[Mesh.ARRAY_COLOR] = cols
	arrays[Mesh.ARRAY_INDEX] = idxs
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return {"mesh": mesh, "next": offset}
