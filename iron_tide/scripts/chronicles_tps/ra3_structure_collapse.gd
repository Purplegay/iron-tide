class_name ChroniclesRa3StructureCollapse
extends Node3D
## RA3 原版 3D 建筑毁坏坍塌演出器（直读 *_COL 多碎片刚体网格 + 官方 DynamicsDraw 物理参数）：
##   - 建筑血量归零瞬间无缝接力，在原位/原缩放炸裂成 9~25 块原版建筑碎块
##   - 每块碎片按原版 Explodiness / FlingPerturbation / Mass / Spinniness 抛物线飞溅、落地弹跳翻滚并拖曳浓烟火星
##   - 稳定成瓦砾堆后按原版沉降节奏缓慢沉入地表淡出，无残余碰撞体阻塞战线

const ASSET_ROOT := "res://assets/ra3/chronicles_animated/"
const FX_TEX_ROOT := "res://assets/ra3/chronicles_animated/_fx/"
const STRUCT_SHADER := preload("res://shaders/tps_ra3_structure.gdshader")
const GRAVITY := 22.0
const SETTLE_TIME := 2.85
const TOTAL_LIFE := 4.45

static var _cache: Dictionary = {} # folder_id -> {explodiness, fling, pieces: [...]}

var folder_id: String = ""
var age: float = 0.0
var ground_y: float = 0.0
var _parts: Array[Dictionary] = []
var _smoke_cd: float = 0.0
var _rng := RandomNumberGenerator.new()

static func _load_collapse_pack(p_folder: String) -> Dictionary:
	if _cache.has(p_folder):
		return _cache[p_folder]
	var dir_path := ASSET_ROOT + p_folder + "/"
	var col_path := dir_path + "collapse.json"
	if not FileAccess.file_exists(col_path):
		return {}
	var parsed = JSON.parse_string(FileAccess.get_file_as_string(col_path))
	if not (parsed is Dictionary):
		return {}
	var src: Dictionary = parsed
	var raw_pieces: Array = src.get("pieces", [])
	if raw_pieces.is_empty():
		return {}

	var holes_name := "SBBuilding_Holes.png" if p_folder.begins_with("sb_") else "ABBuilding_Holes.png"
	var holes_path := FX_TEX_ROOT + holes_name
	var dmg_tex: Texture2D = load(holes_path) as Texture2D if ResourceLoader.exists(holes_path) else null

	var pieces_out: Array = []
	for p_raw in raw_pieces:
		var pd: Dictionary = p_raw
		var v_arr: Array = pd.get("vertices", [])
		var n_arr: Array = pd.get("normals", [])
		var u_arr: Array = pd.get("uv", [])
		var idx_arr: Array = pd.get("indices", [])
		if v_arr.is_empty() or idx_arr.is_empty():
			continue

		var v_cnt := v_arr.size() / 3
		var verts := PackedVector3Array()
		var norms := PackedVector3Array()
		var uvs := PackedVector2Array()
		verts.resize(v_cnt)
		norms.resize(v_cnt)
		uvs.resize(v_cnt)
		for i in v_cnt:
			verts[i] = Vector3(float(v_arr[i * 3]), float(v_arr[i * 3 + 1]), float(v_arr[i * 3 + 2]))
			if i * 3 + 2 < n_arr.size():
				norms[i] = Vector3(float(n_arr[i * 3]), float(n_arr[i * 3 + 1]), float(n_arr[i * 3 + 2])).normalized()
			else:
				norms[i] = Vector3.UP
			if i * 2 + 1 < u_arr.size():
				uvs[i] = Vector2(float(u_arr[i * 2]), float(u_arr[i * 2 + 1]))

		var indices := PackedInt32Array()
		indices.resize(idx_arr.size())
		for j in range(0, idx_arr.size(), 3):
			indices[j] = int(idx_arr[j])
			indices[j + 1] = int(idx_arr[j + 2])
			indices[j + 2] = int(idx_arr[j + 1])

		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = verts
		arrays[Mesh.ARRAY_NORMAL] = norms
		arrays[Mesh.ARRAY_TEX_UV] = uvs
		arrays[Mesh.ARRAY_INDEX] = indices
		var am := ArrayMesh.new()
		am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		var st := SurfaceTool.new()
		st.create_from(am, 0)
		st.generate_tangents()
		var final_mesh := st.commit()

		var mat_info: Dictionary = pd.get("material", {})
		var diff_name := str(mat_info.get("DiffuseTexture", ""))
		var norm_name := str(mat_info.get("NormalMap", ""))
		var spec_name := str(mat_info.get("SpecMap", ""))
		var diff_tex: Texture2D = load(dir_path + diff_name) if (not diff_name.is_empty() and ResourceLoader.exists(dir_path + diff_name)) else null
		var norm_tex: Texture2D = load(dir_path + norm_name) if (not norm_name.is_empty() and ResourceLoader.exists(dir_path + norm_name)) else null
		var spec_tex: Texture2D = load(dir_path + spec_name) if (not spec_name.is_empty() and ResourceLoader.exists(dir_path + spec_name)) else null
		var c_arr: Array = pd.get("center", [0.0, 0.0, 0.0])

		pieces_out.append({
			"name": str(pd.get("name", "piece")),
			"mass": maxf(80.0, float(pd.get("mass", 1200.0))),
			"spinniness": clampf(float(pd.get("spinniness", 3.0)), 0.5, 10.0),
			"center": Vector3(float(c_arr[0]), float(c_arr[1]), float(c_arr[2])),
			"mesh": final_mesh,
			"bounds": final_mesh.get_aabb(),
			"diff_tex": diff_tex,
			"norm_tex": norm_tex,
			"spec_tex": spec_tex,
			"dmg_tex": dmg_tex,
			"alpha_test": bool(pd.get("alpha_test", false)),
		})

	var pack := {
		"explodiness": clampf(float(src.get("explodiness", 3.0)), 1.0, 8.0),
		"fling": clampf(float(src.get("fling_perturbation", 20.0)), 4.0, 80.0),
		"pieces": pieces_out,
	}
	_cache[p_folder] = pack
	return pack

static func has_collapse_asset(p_folder: String) -> bool:
	return FileAccess.file_exists(ASSET_ROOT + p_folder + "/collapse.json")

func setup(p_folder: String, world_pos: Vector3, model_scale: float, rig_base_pos: Vector3, house_col: Color, p_ground_y: float = 0.0) -> bool:
	folder_id = p_folder
	ground_y = p_ground_y
	age = 0.0
	_smoke_cd = 0.0
	_rng.randomize()

	var pack := _load_collapse_pack(p_folder)
	if pack.is_empty():
		return false

	global_position = world_pos
	var explodiness: float = float(pack.explodiness)
	var fling_raw: float = float(pack.fling)
	var sc := maxf(0.005, model_scale)

	_parts.clear()
	for pd_raw in (pack.pieces as Array):
		var pd: Dictionary = pd_raw
		var holder := Node3D.new()
		holder.name = "CollapsePiece_" + str(pd.name)
		var local_c: Vector3 = pd.center
		var start_local := rig_base_pos + local_c * sc
		holder.position = start_local
		add_child(holder)

		var mi := MeshInstance3D.new()
		mi.mesh = pd.mesh
		mi.scale = Vector3.ONE * sc
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		var smat := ShaderMaterial.new()
		smat.shader = STRUCT_SHADER
		if pd.diff_tex != null:
			smat.set_shader_parameter("diffuse_map", pd.diff_tex)
		if pd.norm_tex != null:
			smat.set_shader_parameter("normal_map", pd.norm_tex)
			smat.set_shader_parameter("has_normal", true)
		if pd.spec_tex != null:
			smat.set_shader_parameter("surface_map", pd.spec_tex)
			smat.set_shader_parameter("has_surface", true)
		if pd.dmg_tex != null:
			smat.set_shader_parameter("damaged_map", pd.dmg_tex)
			smat.set_shader_parameter("has_damaged", true)
		smat.set_shader_parameter("use_alpha_scissor", bool(pd.alpha_test))
		smat.set_shader_parameter("house_color", house_col)
		smat.set_shader_parameter("powered_mult", 0.44)
		smat.set_shader_parameter("damage_ratio", 0.92)
		smat.set_shader_parameter("hit_flash", 0.35)
		smat.set_shader_parameter("build_progress", 1.0)
		mi.material_override = smat
		holder.add_child(mi)

		# 按 RA3 DynamicsDraw 参数计算碎块初速度与翻滚角速度（重块沉降、轻块高抛）
		var mass_factor := clampf(sqrt(1200.0 / float(pd.mass)), 0.42, 1.38)
		var horiz := Vector3(start_local.x, 0.0, start_local.z)
		var radial_dir := horiz.normalized() if horiz.length_squared() > 0.01 else Vector3(_rng.randf_range(-1.0, 1.0), 0.0, _rng.randf_range(-1.0, 1.0)).normalized()
		var jitter_dir := Vector3(_rng.randf_range(-1.0, 1.0), _rng.randf_range(0.15, 1.0), _rng.randf_range(-1.0, 1.0)).normalized()
		var out_speed := (explodiness * 1.45 + fling_raw * 0.045) * mass_factor * _rng.randf_range(0.65, 1.35)
		var up_speed := clampf((4.6 + start_local.y * 1.15 + explodiness * 0.85) * mass_factor * _rng.randf_range(0.65, 1.35), 2.8, 13.5)
		var vel := Vector3(
			radial_dir.x * out_speed + jitter_dir.x * out_speed * 0.35,
			up_speed,
			radial_dir.z * out_speed + jitter_dir.z * out_speed * 0.35
		)
		var spin_spd := float(pd.spinniness) * mass_factor * 0.85
		var spin := Vector3(
			_rng.randf_range(-spin_spd, spin_spd),
			_rng.randf_range(-spin_spd, spin_spd),
			_rng.randf_range(-spin_spd, spin_spd)
		)
		var bounds: AABB = pd.bounds
		var half_h := maxf(0.14, bounds.size.y * sc * 0.38)

		_parts.append({
			"node": holder,
			"mat": smat,
			"vel": vel,
			"spin": spin,
			"half_h": half_h,
			"bounces": 0,
			"settled": false,
		})
	return not _parts.is_empty()

func get_piece_count() -> int:
	return _parts.size()

func step_collapse(dt: float, fx_pool: ChroniclesFxPool = null) -> bool:
	age += dt
	if age >= TOTAL_LIFE:
		return false

	var local_floor_y := ground_y - global_position.y
	var sink_phase := maxf(0.0, age - SETTLE_TIME)
	var sink_ratio := clampf(sink_phase / maxf(0.1, TOTAL_LIFE - SETTLE_TIME), 0.0, 1.0)
	var flash_fade := maxf(0.0, 1.0 - age / 0.32)

	for p in _parts:
		var node: Node3D = p.node
		if not is_instance_valid(node):
			continue
		var smat: ShaderMaterial = p.mat
		if smat != null:
			smat.set_shader_parameter("hit_flash", flash_fade * 0.35)
			if sink_ratio > 0.0:
				smat.set_shader_parameter("powered_mult", lerpf(0.44, 0.16, sink_ratio))

		if sink_phase > 0.0:
			node.position.y -= dt * (0.48 + sink_ratio * 0.85)
			var sc_f := lerpf(1.0, 0.35, sink_ratio * sink_ratio)
			node.scale = Vector3.ONE * sc_f
			continue

		if not bool(p.settled):
			var vel: Vector3 = p.vel
			vel.y -= GRAVITY * dt
			var np := node.position + vel * dt
			var spin: Vector3 = p.spin
			node.rotation += spin * dt
			var floor_limit := local_floor_y + float(p.half_h)
			if np.y <= floor_limit:
				np.y = floor_limit
				var bounces := int(p.bounces)
				if bounces < 1 and absf(vel.y) > 2.4:
					vel.y = -vel.y * 0.28
					vel.x *= 0.56
					vel.z *= 0.56
					p.spin = spin * 0.45
					p.bounces = bounces + 1
				else:
					vel.y = 0.0
					vel.x *= maxf(0.0, 1.0 - dt * 6.5)
					vel.z *= maxf(0.0, 1.0 - dt * 6.5)
					p.spin = spin * maxf(0.0, 1.0 - dt * 6.0)
					if vel.length_squared() < 0.06:
						vel = Vector3.ZERO
						p.spin = Vector3.ZERO
						p.settled = true
			p.vel = vel
			node.position = np

	# 坍塌前半段从飞溅碎块与废墟底部持续冒出滚滚黑烟与余烬火星
	if fx_pool != null and age < 2.2:
		_smoke_cd -= dt
		if _smoke_cd <= 0.0:
			_smoke_cd = 0.14 if age < 0.9 else 0.26
			if not _parts.is_empty():
				var pick: Dictionary = _parts[_rng.randi() % _parts.size()]
				var pnode: Node3D = pick.node
				if is_instance_valid(pnode):
					fx_pool.spawn_puff(
						pnode.global_position + Vector3(0.0, 0.25, 0.0),
						Color(0.13, 0.12, 0.14, 0.78),
						1.45 if age < 0.9 else 1.85,
						0.85,
						1.65
					)
					if age < 0.75:
						fx_pool.spawn_sparks_burst(pnode.global_position, 3, Color(1.0, 0.62, 0.18), 2.8, 7.5, 0.45)

	return true
