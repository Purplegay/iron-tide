class_name ChroniclesRa3Props
extends RefCounted
## 《红警3：起义时刻》原生 3D 网格加载库（直接替换方块占位模型，带静态缓存）：
##   - 静态环境道具（AP_MirageDisguises01.png）：
##       tree_broad（起义阔叶树）、tree_pine（起义针叶松）、rock（起义巨石）、truck（起义军用补给卡车）
##   - 原生 3D 载具 / 战机 / 残骸（含完整骨骼 rest 姿态与原生漫反射/法线贴图）：
##       apoc（苏联天启坦克）、apoc_wreck（天启战损残骸）、tesla（苏联磁暴坦克）、
##       reaper（苏联收割机甲）、future（未来坦克 X-1）、harbinger（先锋武装战艇机）

const DISGUISE_ROOT := "res://assets/ra3/mirage/uprising/"
const DISGUISE_TEX := "res://assets/ra3/mirage/uprising/AP_MirageDisguises01.png"
const RA3_HOUSE_SHADER := preload("res://shaders/tps_ra3_structure.gdshader")

const STATIC_PROPS := {
	"tree_broad": "disguise_tree.json",
	"tree_pine": "disguise_tree02.json",
	"rock": "disguise_rock01.json",
	"truck": "disguise_truck01.json",
}

const VEHICLE_SPECS := {
	# 起义原版完整 3D 载具 / 战机 / 残骸
	"apoc": {"folder": "res://assets/ra3/soviet/R3APOC/", "file": "skin.json"},
	"apoc_wreck": {"folder": "res://assets/ra3/soviet/R3APOC/", "file": "skin.json", "burnt": true},
	"tesla": {"folder": "res://assets/ra3/soviet/R3TESLA/", "file": "skin.json"},
	"reaper": {"folder": "res://assets/ra3/soviet/R3REAPER/", "file": "skin.json"},
	"reaper_wreck": {"folder": "res://assets/ra3/soviet/R3REAPER/", "file": "skin.json", "burnt": true},
	"future": {"folder": "res://assets/ra3/expansion/future/", "file": "skin.json"},
	"harbinger": {"folder": "res://assets/ra3/expansion/harbinger/", "file": "skin.json"},
	# 起义原版完整 3D 基地建筑 / 设施 / 道具（网格 + 原装绑定贴图整套一体）
	"sb_warfactory": {"folder": "res://assets/ra3/chronicles_props/sb_warfactory/", "file": "skin.json"},
	"sb_crane": {"folder": "res://assets/ra3/chronicles_props/sb_crane/", "file": "skin.json"},
	"sb_tech": {"folder": "res://assets/ra3/chronicles_props/sb_tech/", "file": "skin.json"},
	"sb_conyard": {"folder": "res://assets/ra3/chronicles_props/sb_conyard/", "file": "skin.json"},
	"sb_airfield": {"folder": "res://assets/ra3/chronicles_props/sb_airfield/", "file": "skin.json"},
	"sb_navalyard": {"folder": "res://assets/ra3/chronicles_props/sb_navalyard/", "file": "skin.json"},
	"sb_barracks": {"folder": "res://assets/ra3/chronicles_props/sb_barracks/", "file": "skin.json"},
	"sb_bunker": {"folder": "res://assets/ra3/chronicles_props/sb_bunker/", "file": "skin.json"},
	"sb_outpost": {"folder": "res://assets/ra3/chronicles_props/sb_outpost/", "file": "skin.json"},
	"np_healcrate": {"folder": "res://assets/ra3/chronicles_props/np_healcrate/", "file": "skin.json"},
	"np_crate": {"folder": "res://assets/ra3/chronicles_props/np_crate/", "file": "skin.json"},
}

## 确认使用 Alpha 通道做透明镂空（铁丝网、钢架、栏杆、履带齿缘、齿轮边缘）的漫反射贴图白名单。
## 注意：RA3 步兵贴图的 Alpha 通道用于阵营色遮罩（House Color）而非镂空，严禁一刀切全局开启。
const ALPHA_SCISSOR_TEXTURES := {
	"SBBunker.png": 0.45,
	"ABBarracks.png": 0.45,
	"ABBuilding_Metal.png": 0.45,
	"SBTechStructure.png": 0.45,
	"Soviet_Treads.png": 0.45,
	"AUTreads.png": 0.45,
	"RUTeslaTank.png": 0.45,
	"SUAntiNavyShipTech1.png": 0.45,
	"SUAntiAirVehicleTech1.png": 0.45,
}

static var _static_cache: Dictionary = {}
static var _vehicle_cache: Dictionary = {}
static var _disguise_mat_cache: Dictionary = {}

## 放置一个原生起义 3D 静态道具（树 / 松树 / 岩石 / 军用卡车），按 target_height 精准缩放并贴地 y=0
static func spawn_static_prop(
	parent: Node3D,
	prop_id: String,
	pos: Vector3,
	target_height: float,
	yaw_deg: float = 0.0,
	tint: Color = Color.WHITE,
	p_name: String = ""
) -> Node3D:
	var entry := _load_static_entry(prop_id)
	if entry.is_empty():
		return null
	var mesh: ArrayMesh = entry.mesh
	var aabb: AABB = entry.aabb
	var h := maxf(0.01, aabb.size.y)
	var sc := target_height / h

	var holder := Node3D.new()
	holder.name = p_name if not p_name.is_empty() else ("RA3Prop_" + prop_id)
	holder.position = pos
	holder.rotation_degrees.y = yaw_deg
	parent.add_child(holder)

	var mi := MeshInstance3D.new()
	mi.name = "Mesh"
	mi.mesh = mesh
	mi.scale = Vector3.ONE * sc
	mi.position = Vector3(
		-(aabb.position.x + aabb.size.x * 0.5) * sc,
		-aabb.position.y * sc,
		-(aabb.position.z + aabb.size.z * 0.5) * sc
	)
	mi.material_override = _disguise_material(prop_id.begins_with("tree"), tint)
	holder.add_child(mi)
	return holder

## 放置一辆原生起义 3D 载具 / 机甲 / 战机 / 残骸（自动绑定原生骨骼 rest 姿态，按 target_span 缩放并精准贴地；带 SpecMap 的单位/建筑自动接入阵营色）
static func spawn_vehicle(
	parent: Node3D,
	vehicle_id: String,
	pos: Vector3,
	target_span: float,
	yaw_deg: float = 0.0,
	holo_mode: bool = false,
	p_name: String = "",
	house_hex: String = "",
	house_side: String = "ally"
) -> Node3D:
	var entry := _load_vehicle_entry(vehicle_id)
	if entry.is_empty():
		return null

	var holder := Node3D.new()
	holder.name = p_name if not p_name.is_empty() else ("RA3Vehicle_" + vehicle_id)
	holder.position = pos
	holder.rotation_degrees.y = yaw_deg
	parent.add_child(holder)

	var model_root := Node3D.new()
	model_root.name = "ModelRoot"
	holder.add_child(model_root)

	var source: Dictionary = entry.source
	var folder: String = str(entry.folder)
	var meshes: Array = entry.meshes
	var aabb: AABB = entry.aabb
	var max_horiz := maxf(0.01, maxf(aabb.size.x, aabb.size.z))
	var sc := target_span / max_horiz

	var rig := Skeleton3D.new()
	rig.name = "Skeleton"
	model_root.add_child(rig)
	var skin := Skin.new()
	var globals: Array[Transform3D] = []
	var bones_arr: Array = source.get("bones", [])
	for i in bones_arr.size():
		var b: Dictionary = bones_arr[i]
		var rest := Transform3D(Basis(_quat(b.get("rotation", [0.0, 0.0, 0.0, 1.0]))), _vec3(b.get("position", [0.0, 0.0, 0.0])))
		var parent_idx := int(b.get("parent", -1))
		rig.add_bone(str(b.get("name", "bone_%d" % i)))
		rig.set_bone_parent(i, parent_idx)
		rig.set_bone_rest(i, rest)
		var g_rest := globals[parent_idx] * rest if parent_idx >= 0 and parent_idx < globals.size() else rest
		globals.append(g_rest)
		skin.add_bind(i, g_rest.affine_inverse())
	rig.reset_bone_poses()

	var resolved_hex := house_hex
	if resolved_hex.is_empty():
		resolved_hex = ChroniclesCatalog.enemy_house_hex() if house_side == "enemy" else ChroniclesCatalog.ally_house_hex()
	var house_col := Color(resolved_hex)
	var holo_mat: StandardMaterial3D = _make_holo_mat() if holo_mode else null
	var is_burnt := bool(entry.get("burnt", false))
	var house_shader_mats: Array = []
	var src_meshes: Array = source.get("meshes", [])
	for i in src_meshes.size():
		if i >= meshes.size() or meshes[i] == null:
			continue
		var part: Dictionary = src_meshes[i]
		var pmat_dict: Dictionary = part.get("material", {})
		var inst := MeshInstance3D.new()
		inst.name = "Part_%d" % i
		inst.mesh = meshes[i]
		if holo_mode:
			inst.material_override = holo_mat
		else:
			var mat := _vehicle_material(folder, pmat_dict, is_burnt, house_col)
			inst.material_override = mat
			if mat is ShaderMaterial:
				house_shader_mats.append(mat)
		model_root.add_child(inst)
		if not bones_arr.is_empty():
			inst.skin = skin
			inst.skeleton = inst.get_path_to(rig)

	if not house_shader_mats.is_empty():
		holder.set_meta("ra3_house_mats", house_shader_mats)
		holder.set_meta("ra3_house_color", house_col)
		holder.set_meta("ra3_house_side", house_side)

	model_root.scale = Vector3.ONE * sc
	model_root.position = Vector3(
		-(aabb.position.x + aabb.size.x * 0.5) * sc,
		-aabb.position.y * sc,
		-(aabb.position.z + aabb.size.z * 0.5) * sc
	)
	return holder

## 递归刷新场景树内所有由 ChroniclesRa3Props 与动态阵营材质生成的 3D 载具/建筑/物件阵营色
static func refresh_tree_house_color(root: Node, house_col: Color, enemy_col: Color = Color(-1.0, -1.0, -1.0)) -> void:
	if root == null:
		return
	var side := str(root.get_meta("ra3_house_side", "ally"))
	var target_col := enemy_col if (side == "enemy" and enemy_col.r >= 0.0) else house_col
	if root.has_meta("ra3_house_mats"):
		var mats = root.get_meta("ra3_house_mats")
		if mats is Array:
			for m_raw in mats:
				var sm := m_raw as ShaderMaterial
				if sm != null:
					sm.set_shader_parameter("house_color", target_col)
		root.set_meta("ra3_house_color", target_col)
	if root.has_meta("house_std_mats"):
		var std_mats = root.get_meta("house_std_mats")
		if std_mats is Array:
			for sm_raw in std_mats:
				var std_m := sm_raw as StandardMaterial3D
				if std_m != null:
					std_m.albedo_color = target_col
		root.set_meta("ra3_house_color", target_col)
	for child in root.get_children():
		refresh_tree_house_color(child, house_col, enemy_col)

## 生成一个按真实身高归一化、脚底严格贴地 y=0、正面朝向 -Z、支持独立受击闪白的真 3D 步兵/建筑实体
## 返回 {root: Node3D, mats: Array[StandardMaterial3D], height: float, span: float}
static func spawn_unit_3d(
	parent: Node3D,
	model_id: String,
	target_height: float,
	tint: Color = Color.WHITE,
	p_name: String = "",
	face_minus_z: bool = true,
	scale_by_span: bool = false
) -> Dictionary:
	var entry := _load_vehicle_entry(model_id)
	if entry.is_empty():
		return {}
	var holder := Node3D.new()
	holder.name = p_name if not p_name.is_empty() else ("RA3Unit3D_" + model_id)
	parent.add_child(holder)

	var rot_root := Node3D.new()
	rot_root.name = "OrientRoot"
	# RA3 W3D 转换后模型正面默认朝向 +X；绕 +Y 旋 +90° 后严格对齐 Godot 正前方 -Z
	if face_minus_z:
		rot_root.rotation.y = PI * 0.5
	holder.add_child(rot_root)

	var model_root := Node3D.new()
	model_root.name = "ModelRoot"
	rot_root.add_child(model_root)

	var source: Dictionary = entry.source
	var folder: String = str(entry.folder)
	var meshes: Array = entry.meshes
	var aabb: AABB = entry.aabb
	var denom := maxf(0.01, maxf(aabb.size.x, aabb.size.z)) if scale_by_span else maxf(0.01, aabb.size.y)
	var sc := target_height / denom

	var rig := Skeleton3D.new()
	rig.name = "Skeleton"
	model_root.add_child(rig)
	var skin := Skin.new()
	var globals: Array[Transform3D] = []
	var bones_arr: Array = source.get("bones", [])
	for i in bones_arr.size():
		var b: Dictionary = bones_arr[i]
		var rest := Transform3D(Basis(_quat(b.get("rotation", [0.0, 0.0, 0.0, 1.0]))), _vec3(b.get("position", [0.0, 0.0, 0.0])))
		var parent_idx := int(b.get("parent", -1))
		rig.add_bone(str(b.get("name", "bone_%d" % i)))
		rig.set_bone_parent(i, parent_idx)
		rig.set_bone_rest(i, rest)
		var g_rest := globals[parent_idx] * rest if parent_idx >= 0 and parent_idx < globals.size() else rest
		globals.append(g_rest)
		skin.add_bind(i, g_rest.affine_inverse())
	rig.reset_bone_poses()

	var unique_mats: Array = []
	var house_col := ChroniclesCatalog.ally_house_color()
	var src_meshes: Array = source.get("meshes", [])
	for i in src_meshes.size():
		if i >= meshes.size() or meshes[i] == null:
			continue
		var part: Dictionary = src_meshes[i]
		var pmat_dict: Dictionary = part.get("material", {})
		var base_mat := _vehicle_material(folder, pmat_dict, false, house_col)
		var u_mat: Material
		if base_mat is StandardMaterial3D:
			var sm := base_mat.duplicate() as StandardMaterial3D
			sm.albedo_color = Color(tint.r * 1.12, tint.g * 1.12, tint.b * 1.12, tint.a)
			sm.emission_enabled = true
			sm.emission = Color.WHITE
			sm.emission_texture = sm.albedo_texture
			sm.emission_energy_multiplier = 0.06
			u_mat = sm
		else:
			u_mat = base_mat.duplicate()
		unique_mats.append(u_mat)

		var inst := MeshInstance3D.new()
		inst.name = "Part_%d" % i
		inst.mesh = meshes[i]
		inst.material_override = u_mat
		inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		model_root.add_child(inst)
		if not bones_arr.is_empty():
			inst.skin = skin
			inst.skeleton = inst.get_path_to(rig)

	model_root.scale = Vector3.ONE * sc
	model_root.position = Vector3(
		-(aabb.position.x + aabb.size.x * 0.5) * sc,
		-aabb.position.y * sc,
		-(aabb.position.z + aabb.size.z * 0.5) * sc
	)
	return {
		"root": holder,
		"mats": unique_mats,
		"height": aabb.size.y * sc,
		"span": maxf(aabb.size.x, aabb.size.z) * sc,
	}

## 统一驱动真 3D 实体受击闪白效果
static func apply_hit_flash(mats: Array, flash_ratio: float) -> void:
	var f := clampf(flash_ratio, 0.0, 1.0)
	for m_raw in mats:
		if m_raw is ShaderMaterial:
			(m_raw as ShaderMaterial).set_shader_parameter("hit_flash", f)
			continue
		var m := m_raw as StandardMaterial3D
		if m == null:
			continue
		if f > 0.01:
			m.emission_enabled = true
			m.emission_texture = m.albedo_texture
			m.emission = Color(1.0, 0.46, 0.22)
			m.emission_energy_multiplier = 0.06 + f * 0.30
		else:
			m.emission_enabled = m.albedo_texture != null
			m.emission_texture = m.albedo_texture
			m.emission = Color.WHITE
			m.emission_energy_multiplier = 0.06 if m.albedo_texture != null else 0.0

static func _load_static_entry(prop_id: String) -> Dictionary:
	if _static_cache.has(prop_id):
		return _static_cache[prop_id]
	if not STATIC_PROPS.has(prop_id):
		return {}
	var path := DISGUISE_ROOT + str(STATIC_PROPS[prop_id])
	if not AssetIO.has_json(path):
		return {}
	var parsed = AssetIO.load_json(path, null)
	if not (parsed is Dictionary):
		return {}
	var row: Dictionary = parsed
	var v_raw: Array = row.get("vertices", [])
	var n_raw: Array = row.get("normals", [])
	var uv_raw: Array = row.get("uv", [])
	var idx_raw: Array = row.get("indices", [])
	if v_raw.is_empty() or idx_raw.is_empty():
		return {}

	var verts := PackedVector3Array()
	var norms := PackedVector3Array()
	var uvs := PackedVector2Array()
	var aabb := AABB()
	var first := true
	for i in range(0, v_raw.size(), 3):
		var v := Vector3(float(v_raw[i]), float(v_raw[i + 1]), float(v_raw[i + 2]))
		verts.append(v)
		if first:
			aabb = AABB(v, Vector3.ZERO)
			first = false
		else:
			aabb = aabb.expand(v)
		if i + 2 < n_raw.size():
			norms.append(Vector3(float(n_raw[i]), float(n_raw[i + 1]), float(n_raw[i + 2])).normalized())
		else:
			norms.append(Vector3.UP)
	for i in range(0, uv_raw.size(), 2):
		uvs.append(Vector2(float(uv_raw[i]), float(uv_raw[i + 1])))
	var indices := PackedInt32Array()
	for i in range(0, idx_raw.size(), 3):
		indices.append_array([int(idx_raw[i]), int(idx_raw[i + 2]), int(idx_raw[i + 1])])

	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = norms
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_INDEX] = indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	var out := {"mesh": mesh, "aabb": aabb}
	_static_cache[prop_id] = out
	return out

static func _is_excluded_submesh(pname_upper: String) -> bool:
	# 过滤非实体特效片及红警3建造/截面填充共面子网格（*_FILL 与主蒙皮 100% 重叠会导致严重 Z-fighting 闪烁）
	return "FX" in pname_upper or "FLASH" in pname_upper or "_FILL" in pname_upper

static func _dedupe_same_facing_indices(verts: PackedVector3Array, raw_indices: PackedInt32Array) -> PackedInt32Array:
	var out := PackedInt32Array()
	var seen: Dictionary = {}
	var vcount := verts.size()
	for j in range(0, raw_indices.size() - 2, 3):
		var ia := raw_indices[j]
		var ib := raw_indices[j + 1]
		var ic := raw_indices[j + 2]
		if ia < 0 or ib < 0 or ic < 0 or ia >= vcount or ib >= vcount or ic >= vcount:
			continue
		var va := verts[ia]
		var vb := verts[ib]
		var vc := verts[ic]
		var ka := "%d,%d,%d" % [int(round(va.x * 100.0)), int(round(va.y * 100.0)), int(round(va.z * 100.0))]
		var kb := "%d,%d,%d" % [int(round(vb.x * 100.0)), int(round(vb.y * 100.0)), int(round(vb.z * 100.0))]
		var kc := "%d,%d,%d" % [int(round(vc.x * 100.0)), int(round(vc.y * 100.0)), int(round(vc.z * 100.0))]
		if ka == kb or kb == kc or ka == kc:
			continue
		# 按绕序循环最小键去重：仅剔除同向共面重复面，保留反向双面壳体供硬件背面剔除
		var key: String
		if ka <= kb and ka <= kc:
			key = ka + "|" + kb + "|" + kc
		elif kb <= ka and kb <= kc:
			key = kb + "|" + kc + "|" + ka
		else:
			key = kc + "|" + ka + "|" + kb
		if seen.has(key):
			continue
		seen[key] = true
		out.append(ia)
		out.append(ib)
		out.append(ic)
	return out

static func _commit_mesh_with_tangents(arrays: Array, has_uv_norm: bool) -> ArrayMesh:
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	if has_uv_norm:
		var st := SurfaceTool.new()
		st.create_from(mesh, 0)
		st.generate_tangents()
		return st.commit()
	return mesh

static func _load_vehicle_entry(vehicle_id: String) -> Dictionary:
	if _vehicle_cache.has(vehicle_id):
		return _vehicle_cache[vehicle_id]
	if not VEHICLE_SPECS.has(vehicle_id):
		return {}
	var spec: Dictionary = VEHICLE_SPECS[vehicle_id]
	var folder := str(spec.folder)
	var path := folder + str(spec.file)
	if not AssetIO.has_json(path):
		return {}
	var parsed = AssetIO.load_json(path, null)
	if not (parsed is Dictionary):
		return {}
	var source: Dictionary = parsed
	var src_meshes: Array = source.get("meshes", [])
	var cached_meshes: Array = []
	var combined_aabb := AABB()
	var has_aabb := false

	for i in src_meshes.size():
		var part: Dictionary = src_meshes[i]
		var pmat: Dictionary = part.get("material", {})
		var pname := str(part.get("name", "")).to_upper()
		# 过滤非实体特效片及 *_FILL 共面建造填充壳，仅保留带漫反射贴图的真实实体网格
		if not pmat.has("DiffuseTexture") or _is_excluded_submesh(pname):
			cached_meshes.append(null)
			continue
		var v_raw: Array = part.get("vertices", [])
		var n_raw: Array = part.get("normals", [])
		var uv_raw: Array = part.get("uv", [])
		var idx_raw: Array = part.get("indices", [])
		if v_raw.is_empty() or idx_raw.is_empty():
			cached_meshes.append(null)
			continue
		var verts := PackedVector3Array()
		var norms := PackedVector3Array()
		var uvs := PackedVector2Array()
		for j in range(0, v_raw.size(), 3):
			var v := Vector3(float(v_raw[j]), float(v_raw[j + 1]), float(v_raw[j + 2]))
			verts.append(v)
			if not has_aabb:
				combined_aabb = AABB(v, Vector3.ZERO)
				has_aabb = true
			else:
				combined_aabb = combined_aabb.expand(v)
			if j + 2 < n_raw.size():
				norms.append(Vector3(float(n_raw[j]), float(n_raw[j + 1]), float(n_raw[j + 2])).normalized())
			else:
				norms.append(Vector3.UP)
		for j in range(0, uv_raw.size(), 2):
			uvs.append(Vector2(float(uv_raw[j]), float(uv_raw[j + 1])))
		var raw_indices := PackedInt32Array()
		for j in range(0, idx_raw.size(), 3):
			raw_indices.append_array([int(idx_raw[j]), int(idx_raw[j + 2]), int(idx_raw[j + 1])])
		var indices := _dedupe_same_facing_indices(verts, raw_indices)
		if indices.is_empty():
			cached_meshes.append(null)
			continue
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = verts
		arrays[Mesh.ARRAY_NORMAL] = norms
		arrays[Mesh.ARRAY_TEX_UV] = uvs
		arrays[Mesh.ARRAY_INDEX] = indices
		if part.has("bones") and part.has("weights"):
			arrays[Mesh.ARRAY_BONES] = PackedInt32Array(part.get("bones", []))
			arrays[Mesh.ARRAY_WEIGHTS] = PackedFloat32Array(part.get("weights", []))
		var mesh := _commit_mesh_with_tangents(arrays, uvs.size() == verts.size() and norms.size() == verts.size())
		cached_meshes.append(mesh)

	var out := {"source": source, "folder": folder, "meshes": cached_meshes, "aabb": combined_aabb, "burnt": bool(spec.get("burnt", false))}
	_vehicle_cache[vehicle_id] = out
	return out

static func _disguise_material(is_foliage: bool, tint: Color) -> StandardMaterial3D:
	var key := "%s_%s" % [str(is_foliage), tint.to_html()]
	if _disguise_mat_cache.has(key):
		return _disguise_mat_cache[key]
	var m := StandardMaterial3D.new()
	if ResourceLoader.exists(DISGUISE_TEX):
		m.albedo_texture = load(DISGUISE_TEX) as Texture2D
	m.albedo_color = Color(tint.r * 1.02, tint.g * 1.02, tint.b * 1.02, tint.a)
	m.roughness = 0.88 if is_foliage else 0.78
	m.metallic = 0.02 if is_foliage else 0.08
	m.metallic_specular = 0.28 if is_foliage else 0.38
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	if m.albedo_texture != null:
		m.emission_enabled = true
		m.emission = tint
		m.emission_texture = m.albedo_texture
		m.emission_energy_multiplier = 0.04
	if is_foliage:
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
		m.alpha_scissor_threshold = 0.42
	else:
		m.cull_mode = BaseMaterial3D.CULL_BACK
	_disguise_mat_cache[key] = m
	return m

static func _vehicle_material(folder: String, pmat: Dictionary, is_burnt: bool = false, house_col: Color = Color(-1.0, -1.0, -1.0)) -> Material:
	var diff_name := str(pmat.get("DiffuseTexture", ""))
	var nrm_name := str(pmat.get("NormalMap", ""))
	var spec_name := str(pmat.get("SpecMap", ""))
	var has_spec := (not spec_name.is_empty()) and ResourceLoader.exists(folder + spec_name)
	# 带 SpecMap 的 RA3 建筑/载具统一走 tps_ra3_structure.gdshader，启用 B 通道原版阵营色遮罩（支持运行期换色）
	if has_spec and house_col.r >= 0.0:
		var sm := ShaderMaterial.new()
		sm.shader = RA3_HOUSE_SHADER
		if not diff_name.is_empty() and ResourceLoader.exists(folder + diff_name):
			sm.set_shader_parameter("diffuse_map", load(folder + diff_name) as Texture2D)
		if not nrm_name.is_empty() and ResourceLoader.exists(folder + nrm_name):
			sm.set_shader_parameter("normal_map", load(folder + nrm_name) as Texture2D)
			sm.set_shader_parameter("has_normal", true)
		sm.set_shader_parameter("surface_map", load(folder + spec_name) as Texture2D)
		sm.set_shader_parameter("has_surface", true)
		var use_scissor := ALPHA_SCISSOR_TEXTURES.has(diff_name)
		sm.set_shader_parameter("use_alpha_scissor", use_scissor)
		sm.set_shader_parameter("alpha_scissor_threshold", float(ALPHA_SCISSOR_TEXTURES.get(diff_name, 0.45)))
		sm.set_shader_parameter("house_color", house_col)
		sm.set_shader_parameter("powered_mult", 0.44 if is_burnt else 1.0)
		sm.set_shader_parameter("hit_flash", 0.0)
		sm.set_shader_parameter("build_progress", 1.0)
		return sm

	var key := folder + "|" + diff_name + "|" + nrm_name + ("|burnt" if is_burnt else "")
	if _disguise_mat_cache.has(key):
		return _disguise_mat_cache[key]
	var m := StandardMaterial3D.new()
	if not diff_name.is_empty() and ResourceLoader.exists(folder + diff_name):
		m.albedo_texture = load(folder + diff_name) as Texture2D
	if not nrm_name.is_empty() and ResourceLoader.exists(folder + nrm_name):
		m.normal_enabled = true
		m.normal_texture = load(folder + nrm_name) as Texture2D
		m.normal_scale = 0.85
	if is_burnt:
		m.albedo_color = Color(0.72, 0.64, 0.58)
		m.roughness = 0.82
		m.metallic = 0.12
	else:
		# RA3 原版非 PBR 漫反射贴图在线性空间偏暗，温和校正反照率并保留微弱暗部保底反射，避免过曝泛白或雪夜发黑
		m.albedo_color = Color(1.12, 1.12, 1.12)
		m.roughness = 0.68
		m.metallic = 0.12
		m.metallic_specular = 0.40
	if m.albedo_texture != null:
		m.emission_enabled = true
		m.emission = Color(0.68, 0.60, 0.54) if is_burnt else Color.WHITE
		m.emission_texture = m.albedo_texture
		m.emission_energy_multiplier = 0.04 if is_burnt else 0.06
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	if ALPHA_SCISSOR_TEXTURES.has(diff_name):
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
		m.alpha_scissor_threshold = float(ALPHA_SCISSOR_TEXTURES[diff_name])
	# 全仓 RA3 网格经绕序校验 100% 符合 Godot CW 正面朝向；开启硬件背面剔除可彻底消除双面背靠背壳体共面闪烁
	m.cull_mode = BaseMaterial3D.CULL_BACK
	_disguise_mat_cache[key] = m
	return m

static func _make_holo_mat() -> StandardMaterial3D:
	var key := "__holo_cyan__"
	if _disguise_mat_cache.has(key):
		return _disguise_mat_cache[key]
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.28, 0.88, 1.0, 0.72)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.emission_enabled = true
	m.emission = Color(0.24, 0.86, 1.0)
	m.emission_energy_multiplier = 1.25
	m.roughness = 0.25
	_disguise_mat_cache[key] = m
	return m

static func _vec3(a: Array) -> Vector3:
	return Vector3(float(a[0]), float(a[1]), float(a[2])) if a.size() >= 3 else Vector3.ZERO

static func _quat(a: Array) -> Quaternion:
	return Quaternion(float(a[0]), float(a[1]), float(a[2]), float(a[3])).normalized() if a.size() >= 4 else Quaternion.IDENTITY
