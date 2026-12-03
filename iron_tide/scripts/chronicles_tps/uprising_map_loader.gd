class_name ChroniclesUprisingMap
extends Node3D
## 《红警3：起义时刻》原生 3D 地图运行时加载器（通用可复用）：
##   - 从 res://assets/ra3/uprising_maps/<map_id>/ 加载真实起伏 3D 地形网格与碰撞体
##   - 使用 shaders/uprising_terrain.gdshader 1-DrawCall 渲染 16 层原版地表漫反射与法线混合
##   - 沿真实地形表面铺设原版道路/雪地铁轨/人行道/红砖路缘
##   - 通过 MultiMeshInstance3D 批量实例化原版 3D 苏联哨塔/营房/木屋/铁丝网/雪松/探照灯并生成碰撞掩体
##   - 提供 O(1) 极速双线性高度查询 get_height_at(x, z) 与坡度安全判定

const MAPS_ROOT := "res://assets/ra3/uprising_maps/"
const TERRAIN_SHADER_PATH := "res://shaders/uprising_terrain.gdshader"

static var _prop_mesh_cache: Dictionary = {}
static var _tex_cache: Dictionary = {}

var map_id: String = ""
var meta: Dictionary = {}
var vw: int = 0
var vh: int = 0
var tiles_x: int = 0
var tiles_z: int = 0
var cell_size_m: float = 1.3333
var span_x_m: float = 140.0
var span_z_m: float = 140.0
var min_y_m: float = 0.0
var max_y_m: float = 0.0
var water_enabled: bool = false
var water_y_m: float = -3.0
var heights: PackedFloat32Array = PackedFloat32Array()
var prop_count: int = 0
var road_segment_count: int = 0
var collider_count: int = 0

static func has_map(p_map_id: String) -> bool:
	return FileAccess.file_exists(MAPS_ROOT + p_map_id + "/map_meta.json")

static func load_map(parent: Node3D, p_map_id: String, options: Dictionary = {}) -> ChroniclesUprisingMap:
	if not has_map(p_map_id):
		push_warning("ChroniclesUprisingMap: missing map pack '%s'" % p_map_id)
		return null
	var node := ChroniclesUprisingMap.new()
	node.name = "UprisingMap_" + p_map_id
	node.map_id = p_map_id
	parent.add_child(node)
	if not node._build(options):
		node.queue_free()
		return null
	return node

func get_height_at(x: float, z: float) -> float:
	if vw < 2 or vh < 2 or heights.size() < vw * vh:
		return 0.0
	var fx := (x + span_x_m * 0.5) / cell_size_m
	var fz := (z + span_z_m * 0.5) / cell_size_m
	fx = clampf(fx, 0.0, float(vw - 1) - 0.0001)
	fz = clampf(fz, 0.0, float(vh - 1) - 0.0001)
	var ix := int(floor(fx))
	var iz := int(floor(fz))
	var tx := fx - float(ix)
	var tz := fz - float(iz)
	var h00 := heights[iz * vw + ix]
	var h10 := heights[iz * vw + ix + 1]
	var h01 := heights[(iz + 1) * vw + ix]
	var h11 := heights[(iz + 1) * vw + ix + 1]
	return lerpf(lerpf(h00, h10, tx), lerpf(h01, h11, tx), tz)

func get_normal_at(x: float, z: float) -> Vector3:
	var eps := maxf(0.5, cell_size_m * 0.5)
	var h_l := get_height_at(x - eps, z)
	var h_r := get_height_at(x + eps, z)
	var h_u := get_height_at(x, z - eps)
	var h_d := get_height_at(x, z + eps)
	return Vector3(h_l - h_r, 2.0 * eps, h_u - h_d).normalized()

func is_walkable_land(x: float, z: float) -> bool:
	var h := get_height_at(x, z)
	if water_enabled and h < water_y_m + 0.15:
		return false
	return get_normal_at(x, z).y >= 0.68

func _build(options: Dictionary) -> bool:
	var base_dir := MAPS_ROOT + map_id + "/"
	var meta_parsed = JSON.parse_string(FileAccess.get_file_as_string(base_dir + "map_meta.json"))
	if not (meta_parsed is Dictionary):
		return false
	meta = meta_parsed
	tiles_x = int(meta.get("tiles_x", 0))
	tiles_z = int(meta.get("tiles_z", 0))
	cell_size_m = float(meta.get("cell_size_m", 1.3333))
	span_x_m = float(meta.get("span_x_m", float(tiles_x) * cell_size_m))
	span_z_m = float(meta.get("span_z_m", float(tiles_z) * cell_size_m))
	min_y_m = float(meta.get("min_y_m", 0.0))
	max_y_m = float(meta.get("max_y_m", 0.0))
	water_enabled = bool(meta.get("water_enabled", false))
	water_y_m = float(meta.get("water_y_m", -3.0))

	var hm_parsed = JSON.parse_string(FileAccess.get_file_as_string(base_dir + "heightmap.json"))
	if not (hm_parsed is Dictionary):
		return false
	vw = int(hm_parsed.get("vw", 0))
	vh = int(hm_parsed.get("vh", 0))
	var raw_h: Array = hm_parsed.get("heights", [])
	if vw < 2 or vh < 2 or raw_h.size() < vw * vh:
		return false
	heights.resize(vw * vh)
	for i in vw * vh:
		heights[i] = float(raw_h[i])

	_build_terrain_mesh(base_dir, options)
	if water_enabled and min_y_m < water_y_m + 0.2:
		_build_water_plane()
	_build_roads(base_dir, options)
	_build_props(base_dir, options)
	return true

func _build_terrain_mesh(base_dir: String, options: Dictionary) -> void:
	var half_x := span_x_m * 0.5
	var half_z := span_z_m * 0.5
	var vcount := vw * vh
	var verts := PackedVector3Array()
	var norms := PackedVector3Array()
	var uvs := PackedVector2Array()
	verts.resize(vcount)
	norms.resize(vcount)
	uvs.resize(vcount)

	for rz in vh:
		var wz := -half_z + float(rz) * cell_size_m
		var v_uv := float(rz) / float(tiles_z)
		for rx in vw:
			var idx := rz * vw + rx
			var wx := -half_x + float(rx) * cell_size_m
			var wy := heights[idx]
			verts[idx] = Vector3(wx, wy, wz)
			uvs[idx] = Vector2(float(rx) / float(tiles_x), v_uv)

	# Compute smooth vertex normals from central differences
	for rz in vh:
		var rz0 := maxi(0, rz - 1)
		var rz1 := mini(vh - 1, rz + 1)
		var dz := float(rz1 - rz0) * cell_size_m
		for rx in vw:
			var rx0 := maxi(0, rx - 1)
			var rx1 := mini(vw - 1, rx + 1)
			var dx := float(rx1 - rx0) * cell_size_m
			var h_l := heights[rz * vw + rx0]
			var h_r := heights[rz * vw + rx1]
			var h_u := heights[rz0 * vw + rx]
			var h_d := heights[rz1 * vw + rx]
			var n := Vector3((h_l - h_r) / maxf(0.01, dx), 1.0, (h_u - h_d) / maxf(0.01, dz)).normalized()
			norms[rz * vw + rx] = n

	var indices := PackedInt32Array()
	indices.resize(tiles_x * tiles_z * 6)
	var k := 0
	for rz in tiles_z:
		for rx in tiles_x:
			var a := rz * vw + rx
			var b := a + 1
			var c := a + vw
			var d := c + 1
			# CCW upward-facing triangles
			indices[k] = a
			indices[k + 1] = b
			indices[k + 2] = c
			indices[k + 3] = b
			indices[k + 4] = d
			indices[k + 5] = c
			k += 6

	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = norms
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_INDEX] = indices

	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)

	var mi := MeshInstance3D.new()
	mi.name = "UprisingTerrainMesh"
	mi.mesh = mesh
	# 地形仅接收阴影、无需自投阴影（省去 34k+ 三角面进入级联阴影 Pass）
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	var sh := load(TERRAIN_SHADER_PATH) as Shader
	var smat := ShaderMaterial.new()
	smat.shader = sh
	var t_albedo := _load_tex(base_dir + "terrain_albedo_atlas.png", true)
	var t_normal := _load_tex(base_dir + "terrain_normal_atlas.png", true)
	var t_splat := _load_tex(base_dir + "terrain_splat.png", false)
	if t_albedo != null:
		smat.set_shader_parameter("albedo_atlas", t_albedo)
	if t_normal != null:
		smat.set_shader_parameter("normal_atlas", t_normal)
	if t_splat != null:
		smat.set_shader_parameter("splat_map", t_splat)
	smat.set_shader_parameter("map_tiles", Vector2(float(tiles_x), float(tiles_z)))
	smat.set_shader_parameter("tile_repeat", float(options.get("tile_repeat", 0.25)))
	smat.set_shader_parameter("tint_color", options.get("terrain_tint", Color(0.90, 0.94, 1.0, 1.0)))
	smat.set_shader_parameter("normal_strength", float(options.get("normal_strength", 0.72)))
	mi.material_override = smat
	add_child(mi)

	# Exact terrain physics collider using native HeightMapShape3D (<1ms build, 100% aligned with mesh)
	var body := StaticBody3D.new()
	body.name = "UprisingTerrainBody"
	body.collision_layer = 1
	body.collision_mask = 0
	var cs := CollisionShape3D.new()
	var hshape := HeightMapShape3D.new()
	hshape.map_width = vw
	hshape.map_depth = vh
	hshape.map_data = heights
	cs.shape = hshape
	cs.scale = Vector3(cell_size_m, 1.0, cell_size_m)
	body.add_child(cs)
	add_child(body)

func _build_water_plane() -> void:
	var mi := MeshInstance3D.new()
	mi.name = "UprisingWaterPlane"
	var q := PlaneMesh.new()
	q.size = Vector2(span_x_m + 24.0, span_z_m + 24.0)
	mi.mesh = q
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.position = Vector3(0.0, water_y_m, 0.0)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.10, 0.22, 0.34, 0.86)
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.roughness = 0.16
	mat.metallic = 0.28
	mi.material_override = mat
	add_child(mi)

func _build_roads(base_dir: String, options: Dictionary) -> void:
	var rpath := base_dir + "roads.json"
	if not FileAccess.file_exists(rpath):
		return
	var parsed = JSON.parse_string(FileAccess.get_file_as_string(rpath))
	if not (parsed is Array):
		return
	var road_tint: Color = options.get("road_tint", Color(0.88, 0.92, 0.98, 1.0))
	var by_tex: Dictionary = {}
	for seg_raw in parsed:
		if not (seg_raw is Dictionary):
			continue
		var tex_file := str(seg_raw.get("texture", ""))
		if tex_file.is_empty():
			continue
		if not by_tex.has(tex_file):
			by_tex[tex_file] = []
		(by_tex[tex_file] as Array).append(seg_raw)

	var roads_root := Node3D.new()
	roads_root.name = "UprisingRoads"
	add_child(roads_root)

	var layer_idx := 0
	for tex_file in by_tex.keys():
		var segs: Array = by_tex[tex_file]
		var verts := PackedVector3Array()
		var norms := PackedVector3Array()
		var uvs := PackedVector2Array()
		var indices := PackedInt32Array()
		var y_bias_base := 0.045 + float(layer_idx % 5) * 0.010
		layer_idx += 1

		var seg_local_idx := 0
		for seg in segs:
			var a_arr: Array = seg.get("a", [0.0, 0.0])
			var b_arr: Array = seg.get("b", [0.0, 0.0])
			var pa := Vector2(float(a_arr[0]), float(a_arr[1]))
			var pb := Vector2(float(b_arr[0]), float(b_arr[1]))
			var delta := pb - pa
			var seg_len := delta.length()
			if seg_len < 0.25:
				continue
			var y_bias := y_bias_base + float(seg_local_idx % 6) * 0.0025
			seg_local_idx += 1
			var half_w := float(seg.get("width", 3.2)) * 0.5
			var dir2 := delta / seg_len
			var right2 := Vector2(-dir2.y, dir2.x)
			var steps := maxi(1, int(ceil(seg_len / 2.5)))
			var v_base := verts.size()
			for s in range(steps + 1):
				var frac := float(s) / float(steps)
				var center2 := pa.lerp(pb, frac)
				var p_left := center2 - right2 * half_w
				var p_right := center2 + right2 * half_w
				var hl := get_height_at(p_left.x, p_left.y)
				var hr := get_height_at(p_right.x, p_right.y)
				var hc := get_height_at(center2.x, center2.y)
				var y_l := maxf(hl, hc - 0.15) + y_bias
				var y_r := maxf(hr, hc - 0.15) + y_bias
				verts.append(Vector3(p_left.x, y_l, p_left.y))
				verts.append(Vector3(p_right.x, y_r, p_right.y))
				norms.append(get_normal_at(p_left.x, p_left.y))
				norms.append(get_normal_at(p_right.x, p_right.y))
				var v_coord := (frac * seg_len) / maxf(1.2, half_w * 2.0)
				uvs.append(Vector2(0.0, v_coord))
				uvs.append(Vector2(1.0, v_coord))
				if s > 0:
					var i0 := v_base + (s - 1) * 2
					var i1 := i0 + 1
					var i2 := i0 + 2
					var i3 := i0 + 3
					# Godot 4 俯视正面为 CW 绕序（法线朝 +Y），配合 CULL_BACK 避免双面/交叉闪烁
					indices.append_array([i0, i2, i1, i1, i2, i3])
			road_segment_count += 1

		if verts.is_empty():
			continue
		var arrs := []
		arrs.resize(Mesh.ARRAY_MAX)
		arrs[Mesh.ARRAY_VERTEX] = verts
		arrs[Mesh.ARRAY_NORMAL] = norms
		arrs[Mesh.ARRAY_TEX_UV] = uvs
		arrs[Mesh.ARRAY_INDEX] = indices
		var rmesh := ArrayMesh.new()
		rmesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrs)

		var rmi := MeshInstance3D.new()
		rmi.name = "Road_" + tex_file.get_basename()
		rmi.mesh = rmesh
		rmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var rmat := StandardMaterial3D.new()
		rmat.albedo_texture = _load_tex(base_dir + "textures/" + tex_file, true)
		rmat.albedo_color = road_tint
		rmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		rmat.alpha_scissor_threshold = 0.08
		rmat.roughness = 0.90
		rmat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
		rmat.cull_mode = BaseMaterial3D.CULL_BACK
		rmi.material_override = rmat
		roads_root.add_child(rmi)

func _build_props(base_dir: String, options: Dictionary) -> void:
	var ppath := base_dir + "placements.json"
	if not FileAccess.file_exists(ppath):
		return
	var parsed = JSON.parse_string(FileAccess.get_file_as_string(ppath))
	if not (parsed is Array):
		return

	var props_root := Node3D.new()
	props_root.name = "UprisingProps"
	add_child(props_root)

	var exclude_zones: Array = options.get("exclude_circles", [])
	# gl_compatibility 下超过 8 盏活跃点光会触发整张大地形 Multi-Pass 重绘，默认不额外挂载多盏探照点光
	var max_lights := int(options.get("max_worklights", 0))
	var light_count := 0
	var prop_tint: Color = options.get("prop_tint", Color(0.92, 0.95, 1.0, 1.0))

	# Group placements by prop_id for MultiMeshInstance3D batching
	var groups: Dictionary = {}
	var col_body := StaticBody3D.new()
	col_body.name = "UprisingPropColliders"
	col_body.collision_layer = 1
	col_body.collision_mask = 0
	props_root.add_child(col_body)

	for item_raw in parsed:
		if not (item_raw is Dictionary):
			continue
		var pid := str(item_raw.get("prop_id", ""))
		var pos_arr: Array = item_raw.get("pos", [0.0, 0.0, 0.0])
		if pid.is_empty() or pos_arr.size() < 3:
			continue
		var pos := Vector3(float(pos_arr[0]), float(pos_arr[1]), float(pos_arr[2]))
		# Respect optional gameplay clearance circles (e.g. radio square / enemy barracks / player spawn)
		var blocked := false
		for ez in exclude_zones:
			var ec: Vector3 = ez.get("center", Vector3.ZERO)
			var er := float(ez.get("radius", 0.0))
			if Vector2(pos.x - ec.x, pos.z - ec.z).length() < er:
				blocked = true
				break
		if blocked:
			continue

		var entry := _load_prop_entry(base_dir, pid, prop_tint)
		if entry.is_empty():
			continue

		var yaw := float(item_raw.get("yaw", 0.0))
		var xform := Transform3D(Basis(Vector3.UP, yaw), pos)
		if not groups.has(pid):
			groups[pid] = []
		(groups[pid] as Array).append(xform)
		prop_count += 1

		# Add simplified physics collider on shared StaticBody3D
		var col_mode := str(item_raw.get("collision", "solid"))
		if col_mode != "none":
			var aabb_min: Vector3 = entry.aabb_min
			var aabb_max: Vector3 = entry.aabb_max
			var sz := aabb_max - aabb_min
			var ctr := (aabb_min + aabb_max) * 0.5
			var box_sz := sz
			if col_mode == "solid":
				box_sz = Vector3(maxf(0.6, sz.x * 0.86), maxf(0.8, sz.y * 0.92), maxf(0.6, sz.z * 0.86))
			elif col_mode == "fence":
				box_sz = Vector3(maxf(0.4, sz.x * 0.92), maxf(1.2, sz.y * 0.85), maxf(0.35, minf(sz.z, 0.55)))
			elif col_mode == "trunk":
				box_sz = Vector3(0.75, maxf(2.0, sz.y * 0.55), 0.75)
				ctr = Vector3(0.0, box_sz.y * 0.5, 0.0)
			elif col_mode == "pole":
				box_sz = Vector3(0.55, maxf(2.2, sz.y * 0.75), 0.55)
				ctr = Vector3(0.0, box_sz.y * 0.5, 0.0)
			var cs := CollisionShape3D.new()
			var bshape := BoxShape3D.new()
			bshape.size = box_sz
			cs.shape = bshape
			cs.transform = xform * Transform3D(Basis.IDENTITY, ctr)
			col_body.add_child(cs)
			collider_count += 1

		# Spawn atmospheric dynamic night light atop RA3 Arctic Worklights closest to the action
		if pid.contains("worklight") and light_count < max_lights and Vector2(pos.x, pos.z).length() <= 48.0:
			var lamp := OmniLight3D.new()
			lamp.name = "RA3WorkLight_%d" % light_count
			lamp.position = pos + Vector3(0.0, maxf(4.2, entry.aabb_max.y - 0.5), 0.0)
			lamp.light_color = Color(0.92, 0.95, 1.0) if light_count % 2 == 0 else Color(1.0, 0.84, 0.58)
			lamp.light_energy = 0.72
			lamp.omni_range = 11.5
			lamp.omni_attenuation = 1.7
			lamp.shadow_enabled = false
			props_root.add_child(lamp)
			light_count += 1

	# Build MultiMeshInstance3D per prop part (extreme FPS efficiency!)
	for pid in groups.keys():
		var xforms: Array = groups[pid]
		var entry := _load_prop_entry(base_dir, pid, prop_tint)
		var parts: Array = entry.get("parts", [])
		var p_sz: Vector3 = (entry.get("aabb_max", Vector3.ONE) as Vector3) - (entry.get("aabb_min", Vector3.ZERO) as Vector3)
		var is_large_prop := maxf(p_sz.x, maxf(p_sz.y, p_sz.z)) >= 2.6
		for pi in parts.size():
			var part: Dictionary = parts[pi]
			var mmi := MultiMeshInstance3D.new()
			mmi.name = "PropMM_%s_%d" % [pid, pi]
			var mm := MultiMesh.new()
			mm.transform_format = MultiMesh.TRANSFORM_3D
			mm.mesh = part.mesh
			mm.instance_count = xforms.size()
			for idx in xforms.size():
				mm.set_instance_transform(idx, xforms[idx])
			mmi.multimesh = mm
			mmi.material_override = part.material
			var pmat := part.material as StandardMaterial3D
			var is_alpha_cut := pmat != null and pmat.transparency == BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
			# 小杂物与镂空灌木/铁网不参与阴影 Pass，保留大建筑与高树真实投影
			mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if (is_large_prop and not is_alpha_cut) else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			props_root.add_child(mmi)

static func _has_back_to_back_faces(verts: PackedVector3Array, indices: PackedInt32Array) -> bool:
	var seen: Dictionary = {}
	var opp_pairs := 0
	var vcount := verts.size()
	for j in range(0, indices.size() - 2, 3):
		var ia := indices[j]
		var ib := indices[j + 1]
		var ic := indices[j + 2]
		if ia < 0 or ib < 0 or ic < 0 or ia >= vcount or ib >= vcount or ic >= vcount:
			continue
		var va := verts[ia]
		var vb := verts[ib]
		var vc := verts[ic]
		var fn := (vb - va).cross(vc - va)
		var lsq := fn.length_squared()
		if lsq < 1e-10:
			continue
		fn /= sqrt(lsq)
		var c := (va + vb + vc) / 3.0
		var k := "%d,%d,%d" % [int(round(c.x * 20.0)), int(round(c.y * 20.0)), int(round(c.z * 20.0))]
		if seen.has(k):
			var prev_n: Vector3 = seen[k]
			if prev_n.dot(fn) < -0.7:
				opp_pairs += 1
				if opp_pairs >= 10:
					return true
		else:
			seen[k] = fn
	return false

static func _load_prop_entry(base_dir: String, pid: String, tint: Color) -> Dictionary:
	var cache_key := base_dir + pid
	if _prop_mesh_cache.has(cache_key):
		return _prop_mesh_cache[cache_key]
	var fpath := base_dir + "props/" + pid + ".json"
	if not FileAccess.file_exists(fpath):
		return {}
	var parsed = JSON.parse_string(FileAccess.get_file_as_string(fpath))
	if not (parsed is Dictionary):
		return {}
	var a_min: Array = parsed.get("aabb_min", [0.0, 0.0, 0.0])
	var a_max: Array = parsed.get("aabb_max", [1.0, 1.0, 1.0])
	var raw_parts: Array = parsed.get("parts", [])
	var has_default_part := false
	for rp_raw in raw_parts:
		if rp_raw is Dictionary and str((rp_raw as Dictionary).get("name", "")).to_upper().ends_with(".DEFAULT"):
			has_default_part = true
			break
	var built_parts: Array = []
	for p_raw in raw_parts:
		if not (p_raw is Dictionary):
			continue
		var pname_up := str(p_raw.get("name", "")).to_upper()
		var diff_f := str(p_raw.get("diffuse", ""))
		# 过滤共面建造填充壳（*_FILL）、叠加态灯罩（ALERTLIGHT）及不透明光晕面片（fxlenzflare）
		if "_FILL" in pname_up:
			continue
		if has_default_part and pname_up.ends_with(".ALERTLIGHT"):
			continue
		if diff_f.to_lower().begins_with("fxlenzflare"):
			continue
		var v_raw: Array = p_raw.get("vertices", [])
		var n_raw: Array = p_raw.get("normals", [])
		var uv_raw: Array = p_raw.get("uv", [])
		var idx_raw: Array = p_raw.get("indices", [])
		if v_raw.is_empty() or idx_raw.is_empty():
			continue
		var verts := PackedVector3Array()
		verts.resize(v_raw.size() / 3)
		var norms := PackedVector3Array()
		norms.resize(verts.size())
		for i in verts.size():
			var o := i * 3
			verts[i] = Vector3(float(v_raw[o]), float(v_raw[o + 1]), float(v_raw[o + 2]))
			if o + 2 < n_raw.size():
				norms[i] = Vector3(float(n_raw[o]), float(n_raw[o + 1]), float(n_raw[o + 2])).normalized()
			else:
				norms[i] = Vector3.UP
		var uvs := PackedVector2Array()
		uvs.resize(uv_raw.size() / 2)
		for i in uvs.size():
			uvs[i] = Vector2(float(uv_raw[i * 2]), float(uv_raw[i * 2 + 1]))
		var raw_indices := PackedInt32Array()
		raw_indices.resize(idx_raw.size())
		for i in idx_raw.size():
			raw_indices[i] = int(idx_raw[i])
		var indices := ChroniclesRa3Props._dedupe_same_facing_indices(verts, raw_indices)
		if indices.is_empty():
			continue

		var arrs := []
		arrs.resize(Mesh.ARRAY_MAX)
		arrs[Mesh.ARRAY_VERTEX] = verts
		arrs[Mesh.ARRAY_NORMAL] = norms
		arrs[Mesh.ARRAY_TEX_UV] = uvs
		arrs[Mesh.ARRAY_INDEX] = indices
		var mesh := ChroniclesRa3Props._commit_mesh_with_tangents(arrs, uvs.size() == verts.size() and norms.size() == verts.size())

		var mat := StandardMaterial3D.new()
		if not diff_f.is_empty():
			mat.albedo_texture = _load_tex(base_dir + "textures/" + diff_f, true)
		var nrm_f := str(p_raw.get("normal", ""))
		if not nrm_f.is_empty():
			var ntex := _load_tex(base_dir + "textures/" + nrm_f, true)
			if ntex != null:
				mat.normal_enabled = true
				mat.normal_texture = ntex
				mat.normal_scale = 0.75
		mat.albedo_color = Color(tint.r * 1.06, tint.g * 1.06, tint.b * 1.06, 1.0)
		mat.roughness = 0.84
		mat.metallic = 0.05
		mat.metallic_specular = 0.32
		if mat.albedo_texture != null:
			mat.emission_enabled = true
			mat.emission = tint
			mat.emission_texture = mat.albedo_texture
			mat.emission_energy_multiplier = 0.06
		mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
		if bool(p_raw.get("alpha_test", false)):
			mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
			mat.alpha_scissor_threshold = 0.35
			# 仅对单面叶片/铁网面片关闭背面剔除；自带正反双面重合建模的灌木/围栏启用 CULL_BACK 避免 Z-fighting
			mat.cull_mode = BaseMaterial3D.CULL_BACK if _has_back_to_back_faces(verts, indices) else BaseMaterial3D.CULL_DISABLED
		else:
			mat.cull_mode = BaseMaterial3D.CULL_BACK
		built_parts.append({"mesh": mesh, "material": mat})

	if built_parts.is_empty():
		return {}
	var result := {
		"aabb_min": Vector3(float(a_min[0]), float(a_min[1]), float(a_min[2])),
		"aabb_max": Vector3(float(a_max[0]), float(a_max[1]), float(a_max[2])),
		"parts": built_parts,
	}
	_prop_mesh_cache[cache_key] = result
	return result

static func _load_tex(path: String, generate_mipmaps: bool = true) -> Texture2D:
	var cache_key := ("mip:" if generate_mipmaps else "nomip:") + path
	if _tex_cache.has(cache_key):
		return _tex_cache[cache_key]
	var resolved := AssetIO.resolve_texture_path(path)
	if ResourceLoader.exists(resolved, "Texture2D"):
		var res := ResourceLoader.load(resolved)
		if res is Texture2D:
			var tex_res: Texture2D = res as Texture2D
			if generate_mipmaps and not tex_res.has_mipmaps():
				var img_res := tex_res.get_image()
				if img_res != null and not img_res.is_empty() and not img_res.has_mipmaps():
					img_res = img_res.duplicate() as Image
					if img_res.is_compressed():
						img_res.decompress()
					img_res.generate_mipmaps()
					tex_res = ImageTexture.create_from_image(img_res)
			_tex_cache[cache_key] = tex_res
			return tex_res
	var abs_path := ProjectSettings.globalize_path(resolved)
	if not FileAccess.file_exists(abs_path) and not FileAccess.file_exists(resolved):
		return null
	var img := Image.load_from_file(abs_path if FileAccess.file_exists(abs_path) else resolved)
	if img != null and not img.is_empty():
		if generate_mipmaps and not img.has_mipmaps():
			img.generate_mipmaps()
		var tex := ImageTexture.create_from_image(img)
		_tex_cache[cache_key] = tex
		return tex
	return null
