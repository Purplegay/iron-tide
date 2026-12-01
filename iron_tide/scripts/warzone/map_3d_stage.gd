extends Node3D
## 《铁潮：战区指挥》V2 超大疆域 3D 立体战略沙盘舞台（76×44 宽广 3D 大陆 · 40 节点 · 三层战争迷雾云层）。

const WorldMap = preload("res://scripts/warzone/world_map.gd")
const Rules = preload("res://scripts/warzone/rules.gd")
const UnitModelView = preload("res://scripts/warzone/unit_model_view.gd")
const RealtimeSim = preload("res://scripts/warzone/realtime_sim.gd")

const MAP_W := 228.0
const MAP_H := 132.0
const LAND_Y := 0.25
const SHROUD_W := 160
const SHROUD_H := 96

const DEFAULT_CAM_TARGET := Vector3(-62.0, 0.0, -3.5)
const DEFAULT_CAM_DIST := 28.0
const MIN_CAM_DIST := 11.0
const MAX_CAM_DIST := 185.0

var camera: Camera3D
var cam_target: Vector3 = DEFAULT_CAM_TARGET
var cam_dist: float = DEFAULT_CAM_DIST
var cam_pitch_deg: float = 50.0

var _static_root: Node3D
var _dynamic_root: Node3D
var _realtime_root: Node3D
var _road_highlight_root: Node3D
var _placement_root: Node3D
var _drag_root: Node3D
var _fx_root: Node3D
var _shroud_plane: MeshInstance3D
var _shroud_img: Image
var _shroud_tex: ImageTexture
var _shroud_mat: ShaderMaterial
var _shroud_dirty_accum: float = 0.0
var _pulse: float = 0.0
var _select_ring: MeshInstance3D
var _aura_rings: Array = []
var _ready_rings: Array = []
var _ready_beacons: Array = []   # [{node: MeshInstance3D, base_y: float, phase: float}]
var _road_flow_markers: Array = []  # [{node: MeshInstance3D, a: Vector3, b: Vector3, phase: float, speed: float}]
var _fx_items: Array = []        # 3D 沙盘自动战斗炮弹与爆炸特效

var _mat_cache: Dictionary = {}

func _ready() -> void:
	_setup_environment_and_lights()
	_setup_camera()
	_static_root = Node3D.new()
	add_child(_static_root)
	_dynamic_root = Node3D.new()
	add_child(_dynamic_root)
	_realtime_root = Node3D.new()
	add_child(_realtime_root)
	_road_highlight_root = Node3D.new()
	add_child(_road_highlight_root)
	_placement_root = Node3D.new()
	add_child(_placement_root)
	_drag_root = Node3D.new()
	add_child(_drag_root)
	_fx_root = Node3D.new()
	add_child(_fx_root)
	_build_static_terrain()
	_build_shroud_plane()

func _process(delta: float) -> void:
	_pulse = fmod(_pulse + delta * 2.4, TAU)
	if is_instance_valid(_select_ring):
		_select_ring.rotation.y += delta * 1.4
		var sc := 1.0 + 0.06 * sin(_pulse * 1.8)
		_select_ring.scale = Vector3(sc, 1.0, sc)
	for ring in _aura_rings:
		if is_instance_valid(ring):
			ring.rotation.y -= delta * 0.6
	for r_ring in _ready_rings:
		if is_instance_valid(r_ring):
			r_ring.rotation.y += delta * 1.15
			var rsc := 1.0 + 0.11 * sin(_pulse * 2.2)
			r_ring.scale = Vector3(rsc, 1.0, rsc)
	for entry: Dictionary in _ready_beacons:
		var bn: MeshInstance3D = entry.node
		if is_instance_valid(bn):
			var ph := float(entry.phase)
			bn.rotation.y += delta * 2.0
			bn.position.y = float(entry.base_y) + sin(_pulse * 2.6 + ph) * 0.18
	for fm: Dictionary in _road_flow_markers:
		var mn: MeshInstance3D = fm.node
		if is_instance_valid(mn):
			var ph := fmod(float(fm.phase) + delta * float(fm.speed), 1.0)
			fm.phase = ph
			var pos_a: Vector3 = fm.a
			var pos_b: Vector3 = fm.b
			mn.position = pos_a.lerp(pos_b, ph)
			var edge_fade := sin(clampf(ph, 0.0, 1.0) * PI)
			var sc_f := 0.72 + 0.42 * edge_fade
			mn.scale = Vector3(sc_f, 1.0, sc_f)
	_update_3d_fx(delta)

func _setup_environment_and_lights() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("#050d18")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("#7aa2ca")
	env.ambient_light_energy = 0.88
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)

	var sun := DirectionalLight3D.new()
	sun.light_color = Color("#fff4df")
	sun.light_energy = 1.35
	sun.rotation_degrees = Vector3(-52.0, -32.0, 0.0)
	add_child(sun)

	var fill := DirectionalLight3D.new()
	fill.light_color = Color("#5bb4ff")
	fill.light_energy = 0.55
	fill.rotation_degrees = Vector3(-28.0, 145.0, 0.0)
	add_child(fill)

func _setup_camera() -> void:
	camera = Camera3D.new()
	camera.fov = 42.0
	camera.near = 0.5
	camera.far = 420.0
	add_child(camera)
	camera.make_current()
	_apply_camera_transform()

func reset_camera() -> void:
	cam_target = DEFAULT_CAM_TARGET
	cam_dist = DEFAULT_CAM_DIST
	_apply_camera_transform()

func overview_camera() -> void:
	cam_target = Vector3(0.0, 0.0, 0.5)
	cam_dist = 162.0
	_apply_camera_transform()

func focus_node(node_id: String) -> void:
	var wp := node_world_pos(node_id, 0.0)
	cam_target = Vector3(clampf(wp.x, -108.0, 108.0), 0.0, clampf(wp.z, -60.0, 60.0))
	_apply_camera_transform()

func focus_norm_pos(norm: Vector2) -> void:
	var x := (clampf(norm.x, 0.02, 0.98) - 0.5) * MAP_W
	var z := (clampf(norm.y, 0.02, 0.98) - 0.5) * MAP_H
	cam_target = Vector3(clampf(x, -108.0, 108.0), 0.0, clampf(z, -60.0, 60.0))
	_apply_camera_transform()

func camera_norm_pos() -> Vector2:
	return Vector2(clampf(cam_target.x / MAP_W + 0.5, 0.0, 1.0), clampf(cam_target.z / MAP_H + 0.5, 0.0, 1.0))

func zoom_camera(delta_dist: float) -> void:
	cam_dist = clampf(cam_dist + delta_dist, MIN_CAM_DIST, MAX_CAM_DIST)
	_apply_camera_transform()

func pan_camera(screen_delta: Vector2) -> void:
	var scale := cam_dist * 0.00175
	cam_target.x = clampf(cam_target.x - screen_delta.x * scale, -108.0, 108.0)
	cam_target.z = clampf(cam_target.z - screen_delta.y * scale, -60.0, 60.0)
	_apply_camera_transform()

func pan_world(world_delta: Vector2) -> void:
	cam_target.x = clampf(cam_target.x + world_delta.x, -108.0, 108.0)
	cam_target.z = clampf(cam_target.z + world_delta.y, -60.0, 60.0)
	_apply_camera_transform()

func _apply_camera_transform() -> void:
	if not is_instance_valid(camera):
		return
	var pitch := deg_to_rad(cam_pitch_deg)
	var offset := Vector3(0.0, sin(pitch) * cam_dist, cos(pitch) * cam_dist)
	camera.position = cam_target + offset
	camera.look_at(cam_target, Vector3.UP)

func norm_to_world(norm: Vector2, y: float = LAND_Y) -> Vector3:
	return Vector3((norm.x - 0.5) * MAP_W, y, (norm.y - 0.5) * MAP_H)

func node_world_pos(node_id: String, y: float = LAND_Y) -> Vector3:
	var nd := WorldMap.node(node_id)
	if nd.is_empty():
		return Vector3(0, y, 0)
	return norm_to_world(nd.pos, y)

func project_world(world_pos: Vector3) -> Vector2:
	if not is_instance_valid(camera):
		return Vector2.ZERO
	if camera.is_position_behind(world_pos):
		return Vector2(-9999.0, -9999.0)
	return camera.unproject_position(world_pos)

func project_node(node_id: String, y_offset: float = 0.0) -> Vector2:
	return project_world(node_world_pos(node_id, LAND_Y + y_offset))

func _std_mat(key: String, col: Color, roughness: float = 0.72, metallic: float = 0.12, emission: Color = Color.BLACK, emit_e: float = 0.0, alpha: bool = false) -> StandardMaterial3D:
	if _mat_cache.has(key):
		return _mat_cache[key]
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.roughness = roughness
	m.metallic = metallic
	if emit_e > 0.0:
		m.emission_enabled = true
		m.emission = emission
		m.emission_energy_multiplier = emit_e
	if alpha:
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_mat_cache[key] = m
	return m

## ==================== 静态超大 3D 立体大陆地貌 ====================

func _build_static_terrain() -> void:
	# 1) 广袤海洋平面
	var sea := MeshInstance3D.new()
	var sea_mesh := PlaneMesh.new()
	sea_mesh.size = Vector2(160.0, 110.0)
	sea.mesh = sea_mesh
	sea.position = Vector3(0.0, -0.45, 0.0)
	sea.material_override = _std_mat("sea", Color("#071a2d"), 0.25, 0.35)
	_static_root.add_child(sea)

	# 2) 有厚度的宏大大陆板块（岩石底座 + 绿灰主高原 + 北境雪原 + 南翼焦土 + 东岸铁幕台地）
	var rock_base := MeshInstance3D.new()
	var rock_box := BoxMesh.new()
	rock_box.size = Vector3(MAP_W * 0.98, 0.56, MAP_H * 0.95)
	rock_base.mesh = rock_box
	rock_base.position = Vector3(0.0, -0.15, 0.0)
	rock_base.material_override = _std_mat("rock_base", Color("#182532"), 0.88, 0.05)
	_static_root.add_child(rock_base)

	var top_land := MeshInstance3D.new()
	var top_box := BoxMesh.new()
	top_box.size = Vector3(MAP_W * 0.955, 0.16, MAP_H * 0.925)
	top_land.mesh = top_box
	top_land.position = Vector3(0.0, 0.17, 0.0)
	top_land.material_override = _std_mat("top_land", Color("#203542"), 0.80, 0.06)
	_static_root.add_child(top_land)

	# 北翼霜原高地（微冷青灰）
	var north_plat := MeshInstance3D.new()
	var nbox := BoxMesh.new()
	nbox.size = Vector3(MAP_W * 0.55, 0.06, MAP_H * 0.30)
	north_plat.mesh = nbox
	north_plat.position = Vector3(MAP_W * 0.08, 0.22, -MAP_H * 0.29)
	north_plat.material_override = _std_mat("north_plat", Color("#283d4c"), 0.78, 0.06)
	_static_root.add_child(north_plat)

	# 南翼焦土矿带（微暖岩褐）
	var south_plat := MeshInstance3D.new()
	var sbox := BoxMesh.new()
	sbox.size = Vector3(MAP_W * 0.58, 0.06, MAP_H * 0.28)
	south_plat.mesh = sbox
	south_plat.position = Vector3(MAP_W * 0.05, 0.22, MAP_H * 0.30)
	south_plat.material_override = _std_mat("south_plat", Color("#2e2b2b"), 0.85, 0.05)
	_static_root.add_child(south_plat)

	# 东岸铁幕核心台地（暗红铁灰）
	var east_plat := MeshInstance3D.new()
	var ebox := BoxMesh.new()
	ebox.size = Vector3(MAP_W * 0.34, 0.09, MAP_H * 0.82)
	east_plat.mesh = ebox
	east_plat.position = Vector3(MAP_W * 0.29, 0.23, 0.0)
	east_plat.material_override = _std_mat("east_plat", Color("#2a2634"), 0.82, 0.08)
	_static_root.add_child(east_plat)

	# 战术立体经纬网格线（每隔 4 单位一条，轻快不费面数）
	var grid_mat := _std_mat("grid", Color(0.28, 0.56, 0.78, 0.14), 0.5, 0.0, Color("#38bdf8"), 0.22, true)
	for gx in range(-36, 37, 4):
		var bar := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(0.05, 0.012, MAP_H * 0.92)
		bar.mesh = bm
		bar.position = Vector3(float(gx), LAND_Y + 0.02, 0.0)
		bar.material_override = grid_mat
		_static_root.add_child(bar)
	for gz in range(-20, 21, 4):
		var bar2 := MeshInstance3D.new()
		var bm2 := BoxMesh.new()
		bm2.size = Vector3(MAP_W * 0.95, 0.012, 0.05)
		bar2.mesh = bm2
		bar2.position = Vector3(0.0, LAND_Y + 0.02, float(gz))
		bar2.material_override = grid_mat
		_static_root.add_child(bar2)

	# 3) 三条立体大河水系
	for r_spec: Dictionary in WorldMap.TERRAIN_RIVERS:
		_build_3d_river(r_spec.points, float(r_spec.width))

	# 4) 8 组 3D 多峰立体山脉群
	_build_3d_mountains()

func _build_3d_river(pts: Array, width: float) -> void:
	var bank_mat := _std_mat("river_bank", Color("#153046"), 0.7, 0.1)
	var water_mat := _std_mat("river_water", Color("#2378b6"), 0.18, 0.45, Color("#38bdf8"), 0.35)
	for i in range(pts.size() - 1):
		var a := norm_to_world(pts[i], LAND_Y + 0.02)
		var b := norm_to_world(pts[i + 1], LAND_Y + 0.02)
		var seg_len := a.distance_to(b)
		if seg_len < 0.05:
			continue
		var mid := (a + b) * 0.5
		var angle := atan2(b.x - a.x, b.z - a.z)

		var bank := MeshInstance3D.new()
		var bmesh := BoxMesh.new()
		bmesh.size = Vector3(width + 0.45, 0.05, seg_len + 0.42)
		bank.mesh = bmesh
		bank.position = mid
		bank.rotation.y = angle
		bank.material_override = bank_mat
		_static_root.add_child(bank)

		var water := MeshInstance3D.new()
		var wmesh := BoxMesh.new()
		wmesh.size = Vector3(width, 0.07, seg_len + 0.32)
		water.mesh = wmesh
		water.position = mid + Vector3(0, 0.014, 0)
		water.rotation.y = angle
		water.material_override = water_mat
		_static_root.add_child(water)

func _build_3d_mountains() -> void:
	var m_mat := _std_mat("mountain", Color("#374656"), 0.90, 0.04)
	var snow_mat := _std_mat("snow_cap", Color("#bdd2e5"), 0.65, 0.08)
	var rng := RandomNumberGenerator.new()
	rng.seed = 20261130
	for poly: Array in WorldMap.TERRAIN_MOUNTAINS:
		var center := Vector2.ZERO
		for p: Vector2 in poly:
			center += p
		center /= maxf(1.0, float(poly.size()))
		for k in 5:
			var jitter := Vector2(rng.randf_range(-0.028, 0.028), rng.randf_range(-0.024, 0.024))
			var wp := norm_to_world(center + jitter, LAND_Y)
			var h := rng.randf_range(1.4, 2.5) if k < 2 else rng.randf_range(0.85, 1.5)
			var r := rng.randf_range(0.85, 1.55)

			var peak := MeshInstance3D.new()
			var cone := CylinderMesh.new()
			cone.top_radius = 0.08
			cone.bottom_radius = r
			cone.height = h
			cone.radial_segments = 5
			peak.mesh = cone
			peak.position = wp + Vector3(0, h * 0.5, 0)
			peak.rotation.y = rng.randf_range(0.0, TAU)
			peak.material_override = m_mat
			_static_root.add_child(peak)

			if h >= 1.5:
				var cap := MeshInstance3D.new()
				var cmesh := CylinderMesh.new()
				cmesh.top_radius = 0.06
				cmesh.bottom_radius = r * 0.34
				cmesh.height = h * 0.32
				cmesh.radial_segments = 5
				cap.mesh = cmesh
				cap.position = wp + Vector3(0, h * 0.85, 0)
				cap.rotation.y = peak.rotation.y
				cap.material_override = snow_mat
				_static_root.add_child(cap)

## ==================== 动态 3D 态势与三层战争迷雾重建 ====================

func sync_state(state: Dictionary, supply_info: Dictionary, intel_info: Dictionary, selected_node: String, actor_kind: String, actor_id: String, reachable: Dictionary, road_preview: Dictionary = {}) -> void:
	for c in _dynamic_root.get_children():
		c.queue_free()
	_select_ring = null
	_aura_rings.clear()
	_ready_rings.clear()
	_ready_beacons.clear()
	if state.is_empty():
		set_road_preview({})
		return

	var vis_map: Dictionary = intel_info.get("visibility", {})
	_build_edges_3d(state, supply_info, vis_map)
	_build_nodes_and_fog_3d(state, vis_map, selected_node, {} if not road_preview.is_empty() else reachable)
	_build_units_and_mcvs_3d(state, intel_info, vis_map, actor_kind, actor_id)
	set_road_preview(road_preview)
	_update_shroud_texture(state, intel_info)
	update_realtime_visuals(state, intel_info, [])

## 独立高亮当前选中/点击节点的所有可行走道路与阻断道路（O(邻居数)，零卡顿即时响应）
func set_road_preview(preview: Dictionary) -> void:
	if is_instance_valid(_road_highlight_root):
		for c in _road_highlight_root.get_children():
			c.queue_free()
	_road_flow_markers.clear()
	if not is_instance_valid(_road_highlight_root) or preview.is_empty():
		return
	var origin := str(preview.get("origin", ""))
	if origin.is_empty() or WorldMap.node(origin).is_empty():
		return
	var pa := node_world_pos(origin, LAND_Y + 0.095)
	var walkable: Dictionary = preview.get("walkable", {})
	var blocked: Dictionary = preview.get("blocked", {})
	var drawn_segs: Dictionary = {}

	for nb_raw in walkable:
		var nb := str(nb_raw)
		if WorldMap.node(nb).is_empty():
			continue
		var info: Dictionary = walkable[nb_raw]
		var col: Color = info.get("color", Color("#4ade80"))
		var is_rail := bool(info.get("is_rail", false))
		var is_unexplored := bool(info.get("is_unexplored", false))
		var hops := int(info.get("hops", 1))
		var path_arr: Array = info.get("path", [])
		var pb := node_world_pos(nb, LAND_Y + 0.095)
		if hops >= 2 and path_arr.size() >= 3:
			var mat_multi := _std_mat("road_walk_multi_" + col.to_html(false), col, 0.25, 0.1, col, 1.45)
			for si in range(path_arr.size() - 1):
				var sa := str(path_arr[si])
				var sb := str(path_arr[si + 1])
				var seg_key := sa + ">" + sb
				if drawn_segs.has(seg_key) or WorldMap.node(sa).is_empty() or WorldMap.node(sb).is_empty():
					continue
				drawn_segs[seg_key] = true
				var p0 := node_world_pos(sa, LAND_Y + 0.095)
				var p1 := node_world_pos(sb, LAND_Y + 0.095)
				var sdist := p0.distance_to(p1)
				if sdist < 0.25:
					continue
				var seg := MeshInstance3D.new()
				var sm := BoxMesh.new()
				sm.size = Vector3(0.24, 0.042, sdist)
				seg.mesh = sm
				seg.position = (p0 + p1) * 0.5 + Vector3(0.0, 0.008, 0.0)
				seg.rotation.y = atan2(p1.x - p0.x, p1.z - p0.z)
				seg.material_override = mat_multi
				_road_highlight_root.add_child(seg)
			var dst_ring := MeshInstance3D.new()
			var tr := TorusMesh.new()
			tr.inner_radius = 1.05
			tr.outer_radius = 1.24
			dst_ring.mesh = tr
			dst_ring.position = pb + Vector3(0.0, 0.03, 0.0)
			dst_ring.material_override = mat_multi
			_road_highlight_root.add_child(dst_ring)
			continue
		var dist := pa.distance_to(pb)
		if dist < 0.25:
			continue
		var mid := (pa + pb) * 0.5
		var angle := atan2(pb.x - pa.x, pb.z - pa.z)
		var mat_glow := _std_mat("road_walk_glow_" + col.to_html(false), Color(col.r, col.g, col.b, 0.34), 0.3, 0.0, col, 1.15, true)
		var mat_core := _std_mat("road_walk_core_" + col.to_html(false), col, 0.25, 0.1, col, 1.55)

		# 1) 外层宽幅发光道床（在 3D 地形上清晰标出可行走道路）
		var halo := MeshInstance3D.new()
		var hmesh := BoxMesh.new()
		hmesh.size = Vector3(0.46, 0.024, dist)
		halo.mesh = hmesh
		halo.position = mid + Vector3(0.0, -0.01, 0.0)
		halo.rotation.y = angle
		halo.material_override = mat_glow
		_road_highlight_root.add_child(halo)

		# 2) 内核高亮路轨（铁路双轨 / 公路单道）
		if is_rail:
			var perp := Vector3(-(pb.z - pa.z), 0.0, pb.x - pa.x).normalized() * 0.13
			for sgn: float in [-1.0, 1.0]:
				var rail := MeshInstance3D.new()
				var rm := BoxMesh.new()
				rm.size = Vector3(0.09, 0.052, dist)
				rail.mesh = rm
				rail.position = mid + perp * sgn + Vector3(0.0, 0.012, 0.0)
				rail.rotation.y = angle
				rail.material_override = mat_core
				_road_highlight_root.add_child(rail)
		else:
			var lane := MeshInstance3D.new()
			var lmesh := BoxMesh.new()
			lmesh.size = Vector3(0.22, 0.044, dist)
			lane.mesh = lmesh
			lane.position = mid + Vector3(0.0, 0.008, 0.0)
			lane.rotation.y = angle
			lane.material_override = mat_core
			_road_highlight_root.add_child(lane)

		# 3) 沿道路由起点流向终点的 3D 发光行军光粒（方向一目了然）
		var dir := (pb - pa) / dist
		var trim := minf(1.05, dist * 0.18)
		var flow_a := pa + dir * trim + Vector3(0.0, 0.07, 0.0)
		var flow_b := pb - dir * trim + Vector3(0.0, 0.07, 0.0)
		var flow_mat := _std_mat("road_flow_" + col.to_html(false), Color.WHITE.lerp(col, 0.35), 0.15, 0.0, col, 1.95)
		var marker_count := 3 if dist >= 7.0 else 2
		for mi in marker_count:
			var bead := MeshInstance3D.new()
			var bm := BoxMesh.new()
			bm.size = Vector3(0.26, 0.07, 0.56)
			bead.mesh = bm
			var ph := float(mi) / float(marker_count)
			bead.position = flow_a.lerp(flow_b, ph)
			bead.rotation.y = angle
			bead.material_override = flow_mat
			_road_highlight_root.add_child(bead)
			_road_flow_markers.append({
				"node": bead,
				"a": flow_a,
				"b": flow_b,
				"phase": ph,
				"speed": 0.42
			})

		# 4) 目标节点外圈高亮环（未探索黑雾目标环抬高至云层边缘以便辨识）
		var nd_row := WorldMap.node(nb)
		var is_major := str(nd_row.get("kind", "")) in ["hq", "rail_hub", "fortress", "wild_vault"]
		var rad := 1.02 if is_major else 0.80
		var rg := MeshInstance3D.new()
		var rt := TorusMesh.new()
		rt.inner_radius = rad * 1.16
		rt.outer_radius = rad * 1.29
		rg.mesh = rt
		rg.position = node_world_pos(nb, LAND_Y + (0.48 if is_unexplored else 0.11))
		rg.material_override = _std_mat("road_reach_" + col.to_html(false), col, 0.25, 0.1, col, 1.25)
		_road_highlight_root.add_child(rg)

	for nb_raw in blocked:
		var nb := str(nb_raw)
		if WorldMap.node(nb).is_empty():
			continue
		var info: Dictionary = blocked[nb_raw]
		var col: Color = info.get("color", Color("#f87171"))
		var pb := node_world_pos(nb, LAND_Y + 0.09)
		var dist := pa.distance_to(pb)
		if dist < 0.25:
			continue
		var angle := atan2(pb.x - pa.x, pb.z - pa.z)
		var blk_mat := _std_mat("road_blk_" + col.to_html(false), Color(col.r, col.g, col.b, 0.72), 0.4, 0.0, col, 0.85, true)
		var segs := 5
		for si in segs:
			var t0 := 0.14 + float(si) * (0.72 / float(segs))
			var t1 := t0 + (0.42 / float(segs))
			var p0 := pa.lerp(pb, t0)
			var p1 := pa.lerp(pb, t1)
			var dash := MeshInstance3D.new()
			var dm := BoxMesh.new()
			dm.size = Vector3(0.18, 0.036, maxf(0.18, p0.distance_to(p1)))
			dash.mesh = dm
			dash.position = (p0 + p1) * 0.5
			dash.rotation.y = angle
			dash.material_override = blk_mat
			_road_highlight_root.add_child(dash)

func _build_edges_3d(state: Dictionary, supply_info: Dictionary, vis_map: Dictionary) -> void:
	var nodes_state: Dictionary = state.get("nodes", {})
	var sup_map: Dictionary = supply_info.get("status", {})
	for edge: Dictionary in WorldMap.all_edges():
		var a_id := str(edge.a)
		var b_id := str(edge.b)
		var va := str(vis_map.get(a_id, "unexplored"))
		var vb := str(vis_map.get(b_id, "unexplored"))
		# 两端都未探索的路网隐藏在战争黑雾之下！
		if va == "unexplored" and vb == "unexplored":
			continue

		var pa := node_world_pos(a_id, LAND_Y + 0.06)
		var pb := node_world_pos(b_id, LAND_Y + 0.06)
		var dist := pa.distance_to(pb)
		var mid := (pa + pb) * 0.5
		var angle := atan2(pb.x - pa.x, pb.z - pa.z)

		# 一端未探索 → 暗蓝灰探索前沿虚线线索
		if va == "unexplored" or vb == "unexplored":
			var frontier_mat := _std_mat("edge_frontier", Color(0.32, 0.45, 0.58, 0.45), 0.7, 0.0, Color.BLACK, 0.0, true)
			var road_f := MeshInstance3D.new()
			var rmf := BoxMesh.new()
			rmf.size = Vector3(0.08, 0.025, dist * 0.65)
			road_f.mesh = rmf
			var anchor := pa if va != "unexplored" else pb
			var toward := pb if va != "unexplored" else pa
			road_f.position = anchor.lerp(toward, 0.34)
			road_f.rotation.y = angle
			road_f.material_override = frontier_mat
			_dynamic_root.add_child(road_f)
			continue

		var is_rail := bool(edge.get("rail", false))
		var broken := bool(nodes_state.get(a_id, {}).get("bridge_broken", false)) or bool(nodes_state.get(b_id, {}).get("bridge_broken", false))
		var both_ally := str(nodes_state.get(a_id, {}).get("owner", "")) == "ally" and str(nodes_state.get(b_id, {}).get("owner", "")) == "ally"
		var rail_live := is_rail and not broken and str(sup_map.get(a_id, "cut")) == "rail" and str(sup_map.get(b_id, "cut")) == "rail"
		var road_live := not broken and both_ally and str(sup_map.get(a_id, "cut")) != "cut" and str(sup_map.get(b_id, "cut")) != "cut"
		var dim_fog := va == "explored" or vb == "explored"

		var col := Color("#3a4858")
		var emit_e := 0.0
		if broken:
			col = Color("#ef4444")
			emit_e = 0.60
		elif rail_live:
			col = Color("#38bdf8")
			emit_e = 0.85
		elif road_live:
			col = Color("#34d399")
			emit_e = 0.55
		elif both_ally:
			col = Color("#587e96")
		if dim_fog:
			col = col.darkened(0.38)
			emit_e *= 0.25

		var mat := _std_mat("edge_" + col.to_html(false) + ("_d" if dim_fog else ""), col, 0.5, 0.2, col, emit_e)
		if is_rail:
			var perp := Vector3(-(pb.z - pa.z), 0.0, pb.x - pa.x).normalized() * 0.10
			for sgn: float in [-1.0, 1.0]:
				var rail := MeshInstance3D.new()
				var rm := BoxMesh.new()
				rm.size = Vector3(0.06, 0.045, dist)
				rail.mesh = rm
				rail.position = mid + perp * sgn
				rail.rotation.y = angle
				rail.material_override = mat
				_dynamic_root.add_child(rail)
		else:
			var road := MeshInstance3D.new()
			var rmesh := BoxMesh.new()
			rmesh.size = Vector3(0.13, 0.035, dist)
			road.mesh = rmesh
			road.position = mid
			road.rotation.y = angle
			road.material_override = mat
			_dynamic_root.add_child(road)

func _build_nodes_and_fog_3d(state: Dictionary, vis_map: Dictionary, selected_node: String, reachable: Dictionary) -> void:
	var nodes_state: Dictionary = state.get("nodes", {})
	var country := str(state.get("country", WorldMap.FACTION_ALLIED))
	var enemy_country := str(state.get("enemy_country", WorldMap.FACTION_SOVIET))
	var ally_col := HouseColor.player_color()
	var enemy_col := Color("#ff5b4a")

	for row: Dictionary in WorldMap.all_nodes():
		var nid := str(row.id)
		var vis := str(vis_map.get(nid, "unexplored"))
		var p := node_world_pos(nid, LAND_Y)

		# 1) 未探索区域完全隐没于上方连续纯黑幕遮罩之下，不渲染内部节点与敌军模型！
		if vis == "unexplored":
			continue

		var ns: Dictionary = nodes_state.get(nid, {})
		var owner := str(ns.get("owner", "enemy"))
		var broken := bool(ns.get("bridge_broken", false))
		var base_kind := str(ns.get("base_kind", ""))
		var facs := Rules.node_facilities(state, nid)
		var is_wild := bool(row.get("wild", false))
		var wild_unlooted := is_wild and not bool(ns.get("wild_looted", false))
		var is_major := str(row.kind) in ["hq", "rail_hub", "fortress", "wild_vault"] or not base_kind.is_empty() or not facs.is_empty()
		var rad := 1.02 if is_major else 0.80
		var is_dim := vis == "explored"

		var base_col := Color("#1a4d7c") if owner == "ally" else (Color("#27404f") if owner == "neutral" else Color("#6e222b"))
		var rim_col := Color("#5db8ff") if owner == "ally" else (Color("#2dd4bf") if owner == "neutral" else Color("#f87171"))
		if base_kind == "mcv":
			base_col = Color("#6b440f")
			rim_col = Color("#fbbf24")
		elif broken:
			base_col = Color("#4a1515")
			rim_col = Color("#ff4747")
		elif str(row.kind) == "wild_vault" and owner != "ally":
			base_col = Color("#454f5e")
			rim_col = Color("#f4f8ff")
		if is_dim:
			base_col = base_col.darkened(0.45)
			rim_col = rim_col.darkened(0.45)

		var ped := MeshInstance3D.new()
		var cyl := CylinderMesh.new()
		cyl.top_radius = rad * 0.88
		cyl.bottom_radius = rad
		cyl.height = 0.26
		cyl.radial_segments = 6
		ped.mesh = cyl
		ped.position = p + Vector3(0.0, 0.13, 0.0)
		ped.material_override = _std_mat("ped_" + base_col.to_html(false), base_col, 0.55, 0.30)
		_dynamic_root.add_child(ped)

		var rim := MeshInstance3D.new()
		var torus := TorusMesh.new()
		torus.inner_radius = rad * 0.92
		torus.outer_radius = rad * 1.05
		rim.mesh = torus
		rim.position = p + Vector3(0.0, 0.08, 0.0)
		rim.material_override = _std_mat("rim_" + rim_col.to_html(false) + ("_d" if is_dim else ""), rim_col, 0.3, 0.2, rim_col, 0.2 if is_dim else 0.8)
		_dynamic_root.add_child(rim)

		if nid == selected_node:
			var sel := MeshInstance3D.new()
			var st := TorusMesh.new()
			st.inner_radius = rad * 1.20
			st.outer_radius = rad * 1.35
			sel.mesh = st
			sel.position = p + Vector3(0.0, 0.12, 0.0)
			sel.material_override = _std_mat("sel_ring", Color("#fde047"), 0.2, 0.2, Color("#fde047"), 1.35)
			_dynamic_root.add_child(sel)
			_select_ring = sel
		elif reachable.has(nid):
			var r_col := Color("#fbbf24") if bool(reachable[nid].get("is_combat", false)) else Color("#4ade80")
			var rg := MeshInstance3D.new()
			var rt := TorusMesh.new()
			rt.inner_radius = rad * 1.15
			rt.outer_radius = rad * 1.26
			rg.mesh = rt
			rg.position = p + Vector3(0.0, 0.10, 0.0)
			rg.material_override = _std_mat("reach_" + r_col.to_html(false), r_col, 0.3, 0.1, r_col, 1.0)
			_dynamic_root.add_child(rg)

		if bool(row.get("bridge", false)):
			_build_3d_bridge_prop(p, broken)

		var node_country := country if owner == "ally" else enemy_country
		var node_col := ally_col if owner == "ally" else (Color("#f4f8ff") if str(row.kind) == "wild_vault" else (Color("#5eead4") if owner == "neutral" else enemy_col))
		var main_bid := _node_landmark_bid(str(row.kind), base_kind, node_country)
		if not main_bid.is_empty() and not broken:
			_spawn_model_sprite3d(main_bid, true, node_col, p + Vector3(0.0, 0.26, -0.05), 1.48 if is_major else 1.18, 0.375, 0.52 if is_dim else 1.0, owner == "ally")

		if wild_unlooted and not is_dim:
			var chest := MeshInstance3D.new()
			var cmesh := BoxMesh.new()
			cmesh.size = Vector3(0.42, 0.34, 0.42)
			chest.mesh = cmesh
			chest.position = p + Vector3(0.75, 0.44, 0.65)
			chest.rotation_degrees = Vector3(0.0, 35.0, 0.0)
			chest.material_override = _std_mat("wild_loot_box", Color("#fbbf24"), 0.2, 0.4, Color("#fde047"), 1.35)
			_dynamic_root.add_child(chest)

		if owner == "ally" and (not base_kind.is_empty() or not facs.is_empty()):
			var slot_offsets: Array[Vector3] = [
				Vector3(-1.15, 0.0, -0.72), Vector3(1.15, 0.0, -0.72),
				Vector3(-1.15, 0.0, 0.56), Vector3(1.15, 0.0, 0.56),
				Vector3(0.0, 0.0, -1.25), Vector3(-1.75, 0.0, -0.10),
				Vector3(1.75, 0.0, -0.10), Vector3(-0.75, 0.0, 1.15),
				Vector3(0.75, 0.0, 1.15), Vector3(0.0, 0.0, -1.85)
			]
			for i in facs.size():
				var fid := str(facs[i])
				var fbid := WorldMap.facility_rts_bid(country, fid)
				var fpos: Vector3 = p + slot_offsets[i % slot_offsets.size()]
				_spawn_model_sprite3d(fbid, true, ally_col, fpos + Vector3(0.0, 0.10, 0.0), 0.84, 0.375, 1.0, true)
			var h_cnt := int(ns.get("harvesters", 0))
			if h_cnt > 0:
				var harv_uid := WorldMap.harvester_unit_id(country)
				for hi in mini(h_cnt, 2):
					var hpos: Vector3 = p + Vector3(0.58 + float(hi) * 0.48, 0.08, 1.05)
					_spawn_model_sprite3d(harv_uid, false, ally_col, hpos, 0.78, 0.375, 1.0, true)
			if "repair_bay" in facs:
				var aura := MeshInstance3D.new()
				var at := TorusMesh.new()
				at.inner_radius = 2.15
				at.outer_radius = 2.28
				aura.mesh = at
				aura.position = p + Vector3(0.0, 0.08, 0.0)
				aura.material_override = _std_mat("repair_aura", Color(0.22, 0.85, 0.98, 0.45), 0.3, 0.0, Color("#38bdf8"), 0.8, true)
				_dynamic_root.add_child(aura)
				_aura_rings.append(aura)

		# 己方矿区节点直接建造的矿区矿场（无需 MCV 即可在 3D 沙盘立起真实精炼矿场与金色矿脉光环！）
		if owner == "ally":
			var mr_cnt := Rules.node_mine_refineries(state, nid)
			if mr_cnt > 0:
				var mr_bid := WorldMap.facility_rts_bid(country, "refinery")
				var mr_offsets: Array[Vector3] = [Vector3(-1.12, 0.0, 0.96), Vector3(1.12, 0.0, 0.96)]
				for mi in mini(mr_cnt, mr_offsets.size()):
					var mpos: Vector3 = p + mr_offsets[mi]
					_spawn_model_sprite3d(mr_bid, true, ally_col, mpos + Vector3(0.0, 0.12, 0.0), 0.92, 0.375, 1.0, true)
				var mring := MeshInstance3D.new()
				var mt := TorusMesh.new()
				mt.inner_radius = rad * 1.08
				mt.outer_radius = rad * 1.19
				mring.mesh = mt
				mring.position = p + Vector3(0.0, 0.11, 0.0)
				mring.material_override = _std_mat("mine_ref_aura", Color("#fbbf24"), 0.25, 0.2, Color("#fde047"), 1.05)
				_dynamic_root.add_child(mring)

		# 在 3D 沙盘对应扇区真实立起玩家提前修筑的防御站位工事（含实景地图精确放置与快捷扇区布防，带玩家皮肤！）
		if owner == "ally":
			var d_slots := Rules.node_defense_zone_summary(state, nid)
			if not d_slots.is_empty():
				var zone_dirs := {
					"front": Vector3(1.55, 0.0, 0.0),
					"north": Vector3(0.35, 0.0, -1.55),
					"south": Vector3(0.35, 0.0, 1.55),
					"center": Vector3(0.85, 0.0, -0.45),
					"rear": Vector3(-1.45, 0.0, 0.0)
				}
				for zid: String in WorldMap.DEFENSE_ZONE_ORDER:
					var arr = d_slots.get(zid, [])
					if not (arr is Array) or (arr as Array).is_empty():
						continue
					var base_off: Vector3 = zone_dirs.get(zid, Vector3(1.3, 0.0, 0.0))
					for di in (arr as Array).size():
						var dbid := str((arr as Array)[di])
						var dpos: Vector3 = p + base_off + Vector3(0.0, 0.12, -0.35 if di == 0 else 0.35)
						_spawn_model_sprite3d(dbid, true, ally_col, dpos, 0.74, 0.375, 1.0, true)

func _build_3d_bridge_prop(p: Vector3, broken: bool) -> void:
	var steel_mat := _std_mat("bridge_steel", Color("#64748b") if not broken else Color("#7f1d1d"), 0.5, 0.5)
	for side_x: float in [-0.82, 0.82]:
		var pier := MeshInstance3D.new()
		var pm := BoxMesh.new()
		pm.size = Vector3(0.30, 0.44, 0.70)
		pier.mesh = pm
		pier.position = p + Vector3(side_x, 0.16, 0.0)
		pier.material_override = steel_mat
		_dynamic_root.add_child(pier)
	if not broken:
		var deck := MeshInstance3D.new()
		var dm := BoxMesh.new()
		dm.size = Vector3(2.05, 0.11, 0.62)
		deck.mesh = dm
		deck.position = p + Vector3(0.0, 0.34, 0.0)
		deck.material_override = _std_mat("bridge_deck", Color("#475569"), 0.6, 0.3)
		_dynamic_root.add_child(deck)
		for side_z: float in [-0.28, 0.28]:
			var beam := MeshInstance3D.new()
			var bm := BoxMesh.new()
			bm.size = Vector3(1.85, 0.18, 0.07)
			beam.mesh = bm
			beam.position = p + Vector3(0.0, 0.48, side_z)
			beam.material_override = steel_mat
			_dynamic_root.add_child(beam)
	else:
		var beacon := MeshInstance3D.new()
		var bm := CylinderMesh.new()
		bm.top_radius = 0.09
		bm.bottom_radius = 0.20
		bm.height = 1.05
		beacon.mesh = bm
		beacon.position = p + Vector3(0.0, 0.60, 0.0)
		beacon.material_override = _std_mat("broken_beacon", Color("#ef4444"), 0.2, 0.0, Color("#ff3b3b"), 1.6)
		_dynamic_root.add_child(beacon)

## 确定性计算同一节点上第 slot 个己方部队/MCV 的宽距 3D 停泊坐标（多部队自动绕点散开挤出去，绝不叠成一坨！）
func ally_actor_world_pos(node_id: String, slot: int, total_at_node: int) -> Vector3:
	var center := node_world_pos(node_id, LAND_Y)
	if total_at_node <= 1:
		return center + Vector3(-1.55, 0.04, 0.72)
	var presets: Array[Vector3] = [
		Vector3(-2.15, 0.04, 1.05),   # 西南宽位
		Vector3(-2.15, 0.04, -1.35),  # 西北宽位（与槽0拉开 2.4 单位）
		Vector3(2.15, 0.04, -1.25),   # 东北宽位
		Vector3(2.15, 0.04, 1.15),    # 东南宽位
		Vector3(0.0, 0.04, -2.25),    # 正北外圈
		Vector3(0.0, 0.04, 2.25)      # 正南外圈
	]
	if slot < presets.size():
		return center + presets[slot]
	var ang := float(slot) * 1.15
	return center + Vector3(cos(ang) * 2.85, 0.04, sin(ang) * 2.45)

func enemy_actor_world_pos(node_id: String, slot: int, total_at_node: int) -> Vector3:
	var center := node_world_pos(node_id, LAND_Y)
	if total_at_node <= 1:
		return center + Vector3(1.55, 0.04, 0.62)
	var presets: Array[Vector3] = [
		Vector3(2.05, 0.04, 0.95),
		Vector3(2.05, 0.04, -1.15),
		Vector3(0.25, 0.04, -2.05)
	]
	if slot < presets.size():
		return center + presets[slot]
	var ang := -0.4 + float(slot) * 1.05
	return center + Vector3(cos(ang) * 2.65, 0.04, sin(ang) * 2.25)

## 统计每个节点上的所有己方可移动单位（军团 + 未展开 MCV），返回 {actor_key: {slot, total}}
static func ally_node_slots(state: Dictionary) -> Dictionary:
	var by_node: Dictionary = {}
	for leg: Dictionary in state.get("player_legions", []):
		if leg.get("units", []).is_empty():
			continue
		var nid := str(leg.node)
		if not by_node.has(nid):
			by_node[nid] = []
		(by_node[nid] as Array).append("legion:" + str(leg.id))
	for mcv: Dictionary in state.get("player_mcvs", []):
		if not bool(mcv.get("alive", true)) or bool(mcv.get("deployed", false)):
			continue
		var nid := str(mcv.node)
		if not by_node.has(nid):
			by_node[nid] = []
		(by_node[nid] as Array).append("mcv:" + str(mcv.id))
	var result: Dictionary = {}
	for nid in by_node:
		var arr: Array = by_node[nid]
		for i in arr.size():
			result[str(arr[i])] = {"slot": i, "total": arr.size(), "node": str(nid)}
	return result

func _build_units_and_mcvs_3d(state: Dictionary, intel_info: Dictionary, vis_map: Dictionary, actor_kind: String, actor_id: String) -> void:
	var country := str(state.get("country", WorldMap.FACTION_ALLIED))
	var ally_col := HouseColor.player_color()
	var enemy_col := Color("#ff5b4a")
	var slots := ally_node_slots(state)
	var tether_mat := _std_mat("slot_tether", Color(0.45, 0.78, 1.0, 0.38), 0.5, 0.0, Color("#60a5fa"), 0.35, true)

	for leg: Dictionary in state.get("player_legions", []):
		if leg.get("units", []).is_empty():
			continue
		var nid := str(leg.node)
		var info: Dictionary = slots.get("legion:" + str(leg.id), {"slot": 0, "total": 1})
		var base_p := ally_actor_world_pos(nid, int(info.slot), int(info.total))
		if int(info.total) > 1:
			_spawn_ground_tether(node_world_pos(nid, LAND_Y + 0.05), base_p + Vector3(0.0, 0.02, 0.0), tether_mat)
		var is_sel := actor_kind == "legion" and actor_id == str(leg.id)
		var can_act := int(leg.get("ap", 0)) > 0 and str(state.get("phase", "")) == "active"
		var showcase := _pick_showcase_units(leg.units, 3)
		var form_offsets: Array[Vector3] = [Vector3(0.0, 0.0, 0.0), Vector3(-0.46, 0.0, -0.30), Vector3(0.44, 0.0, -0.26)]
		for i in showcase.size():
			var uid := str(showcase[i].id)
			var upos: Vector3 = base_p + form_offsets[i]
			_spawn_model_sprite3d(uid, false, ally_col, upos, 0.96 if i == 0 else 0.76, 0.375, 1.0 if can_act else 0.74, true)
		if is_sel:
			var u_ring := MeshInstance3D.new()
			var ut := TorusMesh.new()
			ut.inner_radius = 0.68
			ut.outer_radius = 0.78
			u_ring.mesh = ut
			u_ring.position = base_p + Vector3(0.0, 0.06, -0.08)
			u_ring.material_override = _std_mat("unit_sel", Color("#fde047"), 0.2, 0.2, Color("#fde047"), 1.3)
			_dynamic_root.add_child(u_ring)
		elif can_act:
			_spawn_ready_indicator(base_p + Vector3(0.0, 0.05, -0.06), Color("#4ade80"), 0.66, float(int(info.slot)) * 1.1)
		if can_act:
			_spawn_ready_beacon(base_p + Vector3(0.0, 1.28, -0.06), Color("#fde047") if is_sel else Color("#4ade80"), float(int(info.slot)) * 0.9)

	var mcv_uid := WorldMap.mcv_unit_id(country)
	for mcv: Dictionary in state.get("player_mcvs", []):
		if not bool(mcv.get("alive", true)) or bool(mcv.get("deployed", false)):
			continue
		var nid := str(mcv.node)
		var info: Dictionary = slots.get("mcv:" + str(mcv.id), {"slot": 0, "total": 1})
		var mp := ally_actor_world_pos(nid, int(info.slot), int(info.total)) + Vector3(0.0, 0.02, 0.0)
		if int(info.total) > 1:
			_spawn_ground_tether(node_world_pos(nid, LAND_Y + 0.05), mp, tether_mat)
		var can_act := int(mcv.get("ap", 0)) > 0 and str(state.get("phase", "")) == "active"
		_spawn_model_sprite3d(mcv_uid, false, Color("#ffd24a"), mp, 1.18, 0.375, 1.0 if can_act else 0.74, true)
		var m_ring := MeshInstance3D.new()
		var mt := TorusMesh.new()
		mt.inner_radius = 0.62
		mt.outer_radius = 0.72
		m_ring.mesh = mt
		m_ring.position = mp + Vector3(0.0, 0.04, 0.0)
		var is_sel := actor_kind == "mcv" and actor_id == str(mcv.id)
		m_ring.material_override = _std_mat("mcv_ring_" + str(is_sel) + "_" + str(can_act), Color("#fde047") if is_sel else (Color("#f59e0b") if can_act else Color("#64748b")), 0.2, 0.2, Color("#fbbf24") if can_act else Color("#475569"), 1.4 if is_sel else (0.95 if can_act else 0.25))
		_dynamic_root.add_child(m_ring)
		if can_act:
			_ready_rings.append(m_ring)
			_spawn_ready_beacon(mp + Vector3(0.0, 1.38, 0.0), Color("#fde047"), 1.7)

	# 统计每节点敌军数量，同样宽距散开
	var enemy_totals: Dictionary = {}
	for entry: Dictionary in intel_info.get("enemies", []):
		var nid := str(entry.get("node", ""))
		if WorldMap.node(nid).is_empty() or str(vis_map.get(nid, "unexplored")) == "unexplored":
			continue
		enemy_totals[nid] = int(enemy_totals.get(nid, 0)) + 1

	var enemy_slot_by_node: Dictionary = {}
	for entry: Dictionary in intel_info.get("enemies", []):
		var nid := str(entry.get("node", ""))
		if WorldMap.node(nid).is_empty() or str(vis_map.get(nid, "unexplored")) == "unexplored":
			continue
		var slot := int(enemy_slot_by_node.get(nid, 0))
		enemy_slot_by_node[nid] = slot + 1
		var confirmed := bool(entry.get("confirmed", false))
		var is_ft := str(entry.get("faction", "enemy")) == WorldMap.FACTION_FUTURETECH
		var unit_col := Color(WorldMap.FUTURETECH_HEX) if is_ft else enemy_col
		var ef := _find_enemy_force(state, str(entry.id))
		var showcase := _pick_showcase_units(ef.get("units", []), 2)
		var ep := enemy_actor_world_pos(nid, slot, int(enemy_totals.get(nid, 1)))
		var e_offsets: Array[Vector3] = [Vector3(0.0, 0.0, 0.0), Vector3(0.44, 0.0, -0.30)]
		for i in showcase.size():
			var uid := str(showcase[i].id)
			_spawn_model_sprite3d(uid, false, unit_col, ep + e_offsets[i], 0.96 if i == 0 else 0.78, 0.875, 1.0 if confirmed else 0.56, false)
		if is_ft:
			var ft_ring := MeshInstance3D.new()
			var ftt := TorusMesh.new()
			ftt.inner_radius = 0.64
			ftt.outer_radius = 0.74
			ft_ring.mesh = ftt
			ft_ring.position = ep + Vector3(0.0, 0.05, 0.0)
			ft_ring.material_override = _std_mat("ft_ring", Color("#f4f8ff"), 0.15, 0.2, Color("#93c5fd"), 1.35)
			_dynamic_root.add_child(ft_ring)

func _spawn_ground_tether(a: Vector3, b: Vector3, mat: Material) -> void:
	var dist := a.distance_to(b)
	if dist < 0.2:
		return
	var seg := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(0.05, 0.015, dist)
	seg.mesh = bm
	seg.position = (a + b) * 0.5
	seg.look_at_from_position((a + b) * 0.5, b, Vector3.UP)
	seg.material_override = mat
	_dynamic_root.add_child(seg)

func _spawn_ready_indicator(pos: Vector3, col: Color, radius: float, _phase: float) -> void:
	var ring := MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = radius
	tm.outer_radius = radius + 0.11
	ring.mesh = tm
	ring.position = pos
	ring.material_override = _std_mat("ready_ring_" + col.to_html(false), col, 0.2, 0.1, col, 1.2)
	_dynamic_root.add_child(ring)
	_ready_rings.append(ring)

func _spawn_ready_beacon(pos: Vector3, col: Color, phase: float) -> void:
	var beacon := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.24
	cm.bottom_radius = 0.01
	cm.height = 0.42
	cm.radial_segments = 4
	beacon.mesh = cm
	beacon.position = pos
	beacon.material_override = _std_mat("ready_beacon_" + col.to_html(false), col, 0.2, 0.1, col, 1.45)
	_dynamic_root.add_child(beacon)
	_ready_beacons.append({"node": beacon, "base_y": pos.y, "phase": phase})

## 在 3D 沙盘交战点播放自动战斗炮火与爆炸特效
func play_auto_battle_fx(from_node: String, target_node: String) -> void:
	if not is_instance_valid(_fx_root):
		return
	var pa := node_world_pos(from_node if not from_node.is_empty() else target_node, LAND_Y + 0.65)
	var pb := node_world_pos(target_node if not target_node.is_empty() else from_node, LAND_Y + 0.65)
	if pa.distance_to(pb) < 0.8:
		pa = pb + Vector3(-2.4, 0.0, 0.6)
	var rng := RandomNumberGenerator.new()
	rng.seed = int(hash(from_node + target_node + str(Time.get_ticks_msec())))
	for wave in 3:
		var base_delay := float(wave) * 0.68
		for k in 2:
			_spawn_3d_shell(pa + Vector3(rng.randf_range(-0.6, 0.6), 0.0, rng.randf_range(-0.6, 0.6)), pb + Vector3(rng.randf_range(-0.6, 0.6), 0.0, rng.randf_range(-0.6, 0.6)), Color("#38bdf8"), base_delay + float(k) * 0.15)
			_spawn_3d_shell(pb + Vector3(rng.randf_range(-0.6, 0.6), 0.0, rng.randf_range(-0.6, 0.6)), pa + Vector3(rng.randf_range(-0.6, 0.6), 0.0, rng.randf_range(-0.6, 0.6)), Color("#ff5b4a"), base_delay + 0.08 + float(k) * 0.15)

func _spawn_3d_shell(from_p: Vector3, to_p: Vector3, col: Color, delay: float) -> void:
	var m := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.18
	sm.height = 0.36
	m.mesh = sm
	m.visible = false
	m.material_override = _std_mat("fx_shell_" + col.to_html(false), col, 0.1, 0.0, col, 1.8)
	_fx_root.add_child(m)
	_fx_items.append({
		"kind": "shell",
		"node": m,
		"from": from_p,
		"to": to_p,
		"t": -delay,
		"dur": 0.42,
		"col": col
	})

func _spawn_3d_explosion(pos: Vector3, col: Color) -> void:
	var m := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.55
	sm.height = 1.10
	m.mesh = sm
	m.position = pos
	m.material_override = _std_mat("fx_exp_" + col.to_html(false), Color(1.0, 0.72, 0.24, 0.80), 0.2, 0.0, Color("#fb923c"), 1.9, true)
	_fx_root.add_child(m)
	_fx_items.append({
		"kind": "exp",
		"node": m,
		"t": 0.0,
		"dur": 0.46
	})

func _update_3d_fx(delta: float) -> void:
	if _fx_items.is_empty():
		return
	var keep: Array = []
	for item: Dictionary in _fx_items:
		var node: MeshInstance3D = item.node
		if not is_instance_valid(node):
			continue
		item.t = float(item.t) + delta
		var t := float(item.t)
		var dur := float(item.dur)
		if str(item.kind) == "shell":
			if t < 0.0:
				keep.append(item)
				continue
			if t >= dur:
				_spawn_3d_explosion(Vector3(item.to), Color(item.col))
				node.queue_free()
				continue
			node.visible = true
			var frac := clampf(t / maxf(0.01, dur), 0.0, 1.0)
			var p := Vector3(item.from).lerp(Vector3(item.to), frac) + Vector3(0.0, sin(frac * PI) * 2.1, 0.0)
			node.position = p
			keep.append(item)
		else:
			if t >= dur:
				node.queue_free()
				continue
			var frac := clampf(t / maxf(0.01, dur), 0.0, 1.0)
			var sc := lerpf(0.35, 2.25, sqrt(frac))
			node.scale = Vector3(sc, sc, sc)
			keep.append(item)
	_fx_items = keep

func _spawn_model_sprite3d(entity_id: String, is_building: bool, col: Color, world_pos: Vector3, world_height: float, facing_ratio: float, opacity: float, apply_player_skin: bool = false) -> void:
	var tex := UnitModelView.build_sprite3d_texture(entity_id, is_building, col, facing_ratio, apply_player_skin)
	if tex == null:
		return
	var th := maxf(1.0, float(tex.get_height()))
	var sp := Sprite3D.new()
	sp.texture = tex
	sp.pixel_size = world_height / th
	# 必须使用完整 BILLBOARD_ENABLED 始终正对 50° 俯视镜头，彻底杜绝 BILLBOARD_FIXED_Y 透视压扁！
	sp.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	sp.shaded = false
	sp.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	sp.alpha_cut = SpriteBase3D.ALPHA_CUT_DISABLED
	sp.modulate = Color(1.0, 1.0, 1.0, opacity)
	sp.position = world_pos + Vector3(0.0, world_height * 0.42, 0.0)
	_dynamic_root.add_child(sp)

	var shadow := MeshInstance3D.new()
	var sm := CylinderMesh.new()
	var sr := world_height * (0.48 if is_building else 0.42)
	sm.top_radius = sr
	sm.bottom_radius = sr
	sm.height = 0.015
	sm.radial_segments = 14
	shadow.mesh = sm
	shadow.position = world_pos + Vector3(0.0, 0.02, 0.0)
	shadow.material_override = _std_mat("ground_shadow", Color(0.02, 0.04, 0.07, 0.50), 1.0, 0.0, Color.BLACK, 0.0, true)
	_dynamic_root.add_child(shadow)

func set_drag_arc(active: bool, from_node: String = "", to_node: String = "", col: Color = Color("#4ade80")) -> void:
	for c in _drag_root.get_children():
		c.queue_free()
	if not active or from_node.is_empty() or to_node.is_empty() or from_node == to_node:
		return
	var pa := node_world_pos(from_node, LAND_Y + 0.38)
	var pb := node_world_pos(to_node, LAND_Y + 0.38)
	var mat := _std_mat("drag_arc_" + col.to_html(false), col, 0.15, 0.0, col, 1.85)
	var steps := 16
	for i in steps:
		var t0 := float(i) / float(steps)
		var t1 := float(i + 1) / float(steps)
		var p0 := pa.lerp(pb, t0) + Vector3(0.0, sin(t0 * PI) * 2.15, 0.0)
		var p1 := pa.lerp(pb, t1) + Vector3(0.0, sin(t1 * PI) * 2.15, 0.0)
		var seg := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(0.17, 0.17, p0.distance_to(p1) * 0.88)
		seg.mesh = bm
		seg.position = (p0 + p1) * 0.5
		seg.look_at_from_position((p0 + p1) * 0.5, p1, Vector3.UP)
		seg.material_override = mat
		_drag_root.add_child(seg)
	# 落点 3D 发光目标环，使 3D 沙盘与 2D 磁吸靶环双层呼应
	var ring := MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = 1.05
	tm.outer_radius = 1.38
	ring.mesh = tm
	ring.position = pb + Vector3(0.0, 0.08, 0.0)
	ring.material_override = mat
	_drag_root.add_child(ring)

func _node_landmark_bid(kind: String, base_kind: String, country: String) -> String:
	var sov := country == WorldMap.FACTION_SOVIET
	if base_kind in ["hq", "mcv"]:
		return "NACNST" if sov else "GACNST"
	match kind:
		"hq": return "NACNST" if sov else "GACNST"
		"mine": return "NAREFN" if sov else "GAREFN"
		"depot": return "NAHAND" if sov else "GAPILE"
		"rail_hub": return "NAWEAP" if sov else "GAWEAP"
		"airfield": return "NARADR" if sov else "GAAIRC"
		"radar": return "NARADR" if sov else "GAAIRC"
		"fortress": return "TESLA" if sov else "ATESLA"
		"pass": return "NABNKR" if sov else "GAPILL"
		"wild_camp": return "NABNKR"
		"wild_mine": return "NAREFN" if sov else "GAREFN"
		"wild_ruin": return "NARADR"
		"wild_vault": return "ATESLA"
	return ""

func _pick_showcase_units(units: Array, max_count: int) -> Array:
	if units.is_empty():
		return []
	var sorted: Array = units.duplicate(true)
	sorted.sort_custom(func(a, b): return WorldMap.unit_power(a) > WorldMap.unit_power(b))
	var chosen: Array = []
	var seen_ids: Dictionary = {}
	for u: Dictionary in sorted:
		var uid := str(u.get("id", ""))
		if not seen_ids.has(uid):
			seen_ids[uid] = true
			chosen.append(u)
			if chosen.size() >= max_count:
				return chosen
	for u: Dictionary in sorted:
		if chosen.size() >= max_count:
			break
		if u not in chosen:
			chosen.append(u)
	return chosen

func _find_enemy_force(state: Dictionary, force_id: String) -> Dictionary:
	for ef: Dictionary in state.get("enemy_forces", []):
		if str(ef.get("id", "")) == force_id:
			return ef
	return {}

## ==================== V5 连续纯黑幕战争迷雾（Shroud）与实时活沙盘渲染 ====================

func _build_shroud_plane() -> void:
	_shroud_img = Image.create(SHROUD_W, SHROUD_H, false, Image.FORMAT_RGBA8)
	_shroud_img.fill(Color(0.0, 0.0, 0.0, 1.0))
	_shroud_tex = ImageTexture.create_from_image(_shroud_img)

	var shader := Shader.new()
	shader.code = """
shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled;

uniform sampler2D shroud_tex : filter_linear, repeat_disable;

void fragment() {
	vec2 map_uv = (UV - vec2(0.5)) * vec2(1.16, 1.20) + vec2(0.5);
	float in_bounds = step(0.0, map_uv.x) * step(map_uv.x, 1.0) * step(0.0, map_uv.y) * step(map_uv.y, 1.0);
	vec4 s = texture(shroud_tex, clamp(map_uv, vec2(0.001), vec2(0.999))) * in_bounds;
	float explored = smoothstep(0.18, 0.62, s.r);
	float live = smoothstep(0.22, 0.68, s.g);

	// 未侦察区域：红警经典深邃纯黑幕（微弱战略暗网格，完全遮蔽山川、节点与敌人）
	vec2 g = abs(fract(map_uv * vec2(44.0, 26.0)) - 0.5);
	float grid_line = smoothstep(0.47, 0.50, max(g.x, g.y)) * 0.035;
	vec3 shroud_col = vec3(0.008, 0.012, 0.018) + vec3(0.04, 0.09, 0.14) * grid_line * (1.0 - explored);
	vec3 fog_col = vec3(0.018, 0.032, 0.055);

	float alpha_unexplored = 0.992;
	float alpha_explored = 0.44;
	float a = mix(alpha_unexplored, mix(alpha_explored, 0.0, live), explored);
	ALBEDO = mix(shroud_col, fog_col, explored);
	ALPHA = a;
}
"""
	_shroud_mat = ShaderMaterial.new()
	_shroud_mat.shader = shader
	_shroud_mat.render_priority = 12
	_shroud_mat.set_shader_parameter("shroud_tex", _shroud_tex)

	_shroud_plane = MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(MAP_W * 1.16, MAP_H * 1.20)
	_shroud_plane.mesh = pm
	_shroud_plane.position = Vector3(0.0, LAND_Y + 3.25, 0.0)
	_shroud_plane.material_override = _shroud_mat
	add_child(_shroud_plane)

func _update_shroud_texture(state: Dictionary, intel_info: Dictionary) -> void:
	if _shroud_img == null or _shroud_tex == null:
		return
	_shroud_img.fill(Color(0.0, 0.0, 0.0, 1.0))
	if state.is_empty():
		_shroud_tex.update(_shroud_img)
		return
	var revealers := RealtimeSim.compute_shroud_revealers(state, intel_info)
	var aspect := MAP_W / MAP_H
	for rev: Dictionary in revealers:
		var pos: Vector2 = rev.get("pos", Vector2.ZERO)
		var rad := float(rev.get("radius", 0.07))
		var is_live := bool(rev.get("live", false))
		var cx := pos.x * float(SHROUD_W)
		var cy := pos.y * float(SHROUD_H)
		var rx := rad * float(SHROUD_W)
		var ry := rad * aspect * float(SHROUD_H)
		var x0 := maxi(0, int(floor(cx - rx - 2.0)))
		var x1 := mini(SHROUD_W - 1, int(ceil(cx + rx + 2.0)))
		var y0 := maxi(0, int(floor(cy - ry - 2.0)))
		var y1 := mini(SHROUD_H - 1, int(ceil(cy + ry + 2.0)))
		for py in range(y0, y1 + 1):
			var dy := (float(py) + 0.5 - cy) / maxf(1.0, ry)
			var dy2 := dy * dy
			if dy2 > 1.25:
				continue
			for px in range(x0, x1 + 1):
				var dx := (float(px) + 0.5 - cx) / maxf(1.0, rx)
				var d := sqrt(dx * dx + dy2)
				if d >= 1.05:
					continue
				var strength := clampf((1.05 - d) / 0.35, 0.0, 1.0)
				var prev := _shroud_img.get_pixel(px, py)
				var nr := maxf(prev.r, strength)
				var ng := maxf(prev.g, strength) if is_live else prev.g
				if nr > prev.r or ng > prev.g:
					_shroud_img.set_pixel(px, py, Color(nr, ng, 0.0, 1.0))
	_shroud_tex.update(_shroud_img)

## 供测试与敌军行军显隐查询：返回归一化坐标处的黑幕不透明度（~0.99 = 纯黑幕未侦察，~0.44 = 暗雾，0.0 = 实时清晰）
func shroud_alpha_at_norm(norm: Vector2) -> float:
	if _shroud_img == null:
		return 1.0
	var px := clampi(int(round(norm.x * float(SHROUD_W - 1))), 0, SHROUD_W - 1)
	var py := clampi(int(round(norm.y * float(SHROUD_H - 1))), 0, SHROUD_H - 1)
	var c := _shroud_img.get_pixel(px, py)
	var explored := smoothstep(0.18, 0.62, c.r)
	var live := smoothstep(0.22, 0.68, c.g)
	return lerpf(0.992, lerpf(0.44, 0.0, live), explored)

func shroud_is_live_at_norm(norm: Vector2) -> bool:
	if _shroud_img == null:
		return false
	var px := clampi(int(round(norm.x * float(SHROUD_W - 1))), 0, SHROUD_W - 1)
	var py := clampi(int(round(norm.y * float(SHROUD_H - 1))), 0, SHROUD_H - 1)
	return _shroud_img.get_pixel(px, py).g >= 0.40

## 轻量级实时每帧刷新：不重建全图 3D 静态节点，仅平滑更新行军车队、施工工地、实时交火炮火与黑幕揭开！
func update_realtime_visuals(state: Dictionary, intel_info: Dictionary, fx_events: Array = [], dt: float = 0.0) -> void:
	if not is_instance_valid(_realtime_root):
		return
	for c in _realtime_root.get_children():
		c.queue_free()
	if state.is_empty():
		return

	# 节流刷新黑幕（有己方行军时每 0.12s 实时推开黑幕！）
	var has_ally_march := false
	for m0: Dictionary in state.get("rt_marches", []):
		if str(m0.get("side", "")) == "ally":
			has_ally_march = true
			break
	if has_ally_march:
		_shroud_dirty_accum += maxf(0.016, dt)
		if _shroud_dirty_accum >= 0.12:
			_shroud_dirty_accum = 0.0
			_update_shroud_texture(state, intel_info)

	# 1) 渲染公路上实时平滑行进的己方/可见敌方车队
	var ally_col := HouseColor.player_color()
	var enemy_col := Color("#ff5b4a")
	for m: Dictionary in state.get("rt_marches", []):
		var side := str(m.get("side", "ally"))
		var norm := RealtimeSim.march_norm_pos(m)
		# 严格黑幕：敌军行军在黑幕中彻底隐身！
		if side != "ally" and not shroud_is_live_at_norm(norm):
			continue
		var wp := norm_to_world(norm, LAND_Y + 0.32)
		var path: Array = m.get("path", [])
		var idx := clampi(int(m.get("seg_idx", 0)), 0, maxi(0, path.size() - 2))
		var col := Color("#fbbf24") if str(m.get("actor_kind", "")) == "mcv" else (ally_col if side == "ally" else enemy_col)
		var marker := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(0.75, 0.36, 1.15) if str(m.get("actor_kind", "")) == "mcv" else Vector3(0.62, 0.30, 0.92)
		marker.mesh = bm
		marker.position = wp
		if idx + 1 < path.size():
			var next_wp := node_world_pos(str(path[idx + 1]), LAND_Y + 0.32)
			if wp.distance_to(next_wp) > 0.1:
				marker.look_at_from_position(wp, next_wp, Vector3.UP)
		marker.material_override = _std_mat("rt_march_" + col.to_html(false), col, 0.25, 0.25, col, 1.35)
		_realtime_root.add_child(marker)

		# 车队底盘发光环
		var ring := MeshInstance3D.new()
		var tm := TorusMesh.new()
		tm.inner_radius = 0.56
		tm.outer_radius = 0.68
		ring.mesh = tm
		ring.position = Vector3(wp.x, LAND_Y + 0.08, wp.z)
		ring.material_override = _std_mat("rt_mring_" + col.to_html(false), col, 0.2, 0.1, col, 1.1)
		_realtime_root.add_child(ring)

	# 2) 渲染正在现场施工中的 3D 工地旋转光环
	var build_nodes_seen: Dictionary = {}
	for bj: Dictionary in state.get("rt_build_queue", []):
		var bnid := str(bj.get("node", ""))
		if bnid.is_empty() or build_nodes_seen.has(bnid):
			continue
		build_nodes_seen[bnid] = true
		var bp := node_world_pos(bnid, LAND_Y + 0.16)
		var b_ring := MeshInstance3D.new()
		var btm := TorusMesh.new()
		btm.inner_radius = 1.36
		btm.outer_radius = 1.52
		b_ring.mesh = btm
		b_ring.position = bp
		b_ring.rotation.y = _pulse * 1.4
		b_ring.material_override = _std_mat("rt_build_ring", Color("#4ade80"), 0.2, 0.2, Color("#4ade80"), 1.55)
		_realtime_root.add_child(b_ring)

	# 3) 渲染实时交火节点的脉冲战火红环
	for sk: Dictionary in state.get("rt_skirmishes", []):
		var snid := str(sk.get("node", ""))
		var sp := node_world_pos(snid, LAND_Y + 0.20)
		var s_ring := MeshInstance3D.new()
		var stm := TorusMesh.new()
		var pulse_r := 1.45 + 0.22 * sin(_pulse * 3.5)
		stm.inner_radius = pulse_r
		stm.outer_radius = pulse_r + 0.18
		s_ring.mesh = stm
		s_ring.position = sp
		s_ring.material_override = _std_mat("rt_sk_ring", Color("#ff4747"), 0.15, 0.1, Color("#ff6b4a"), 1.85)
		_realtime_root.add_child(s_ring)

	# 4) 播放本帧实时交火炮弹与防塔光束特效！
	for ev: Dictionary in fx_events:
		if str(ev.get("kind", "")) == "skirmish_volley":
			_play_skirmish_volley_fx(str(ev.get("node", "")), bool(ev.get("has_tower", false)))

func _play_skirmish_volley_fx(nid: String, has_tower: bool) -> void:
	if not is_instance_valid(_fx_root) or nid.is_empty():
		return
	var center := node_world_pos(nid, LAND_Y + 0.58)
	var rng := RandomNumberGenerator.new()
	rng.seed = int(hash(nid + str(Time.get_ticks_usec())))
	var left_p := center + Vector3(-1.35, 0.0, rng.randf_range(-0.6, 0.6))
	var right_p := center + Vector3(1.35, 0.0, rng.randf_range(-0.6, 0.6))
	_spawn_3d_shell(left_p, right_p, Color("#38bdf8"), 0.0)
	_spawn_3d_shell(right_p, left_p, Color("#ff5b4a"), 0.10)
	if has_tower:
		_spawn_3d_shell(left_p + Vector3(0.0, 0.45, -0.5), right_p, Color("#67e8f9"), 0.05)

## 现场建造瞄准放置光环（绿=可拍建筑 / 红=不可拍）
func set_placement_preview(node_id: String, valid: bool) -> void:
	if not is_instance_valid(_placement_root):
		return
	for c in _placement_root.get_children():
		c.queue_free()
	if node_id.is_empty() or WorldMap.node(node_id).is_empty():
		return
	var wp := node_world_pos(node_id, LAND_Y + 0.22)
	var col := Color("#4ade80") if valid else Color("#ef4444")
	var ring := MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = 1.42
	tm.outer_radius = 1.72
	ring.mesh = tm
	ring.position = wp
	ring.material_override = _std_mat("place_ring_" + col.to_html(false), col, 0.2, 0.1, col, 1.9)
	_placement_root.add_child(ring)
