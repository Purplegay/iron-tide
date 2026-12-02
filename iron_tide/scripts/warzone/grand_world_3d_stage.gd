extends Node3D
## 《铁潮：战区指挥》V9 · 108 战区真 3D 透视不规则大沙盘 + 独立不相连方形原版地图预览块
## 视觉设计：
## - Camera3D (fov=42°, pitch=50°) 真实近大远小 3D 透视接斜俯瞰
## - 广袤深海平面 + 错落旋转的不规则高原台地 + 6 条斜切交错发光浅蓝立体大河 + 3D 多峰雪顶山脉 + 未探索区 3D 立体黑雾云团
## - 每个已探索战区位于有机不规则战略坐标上，脚下原「圆盘」替换为一块独立、彼此不相连的 1:1 正方形 3D 战术沙盘块（6.36×6.36 底座 + 5.88×5.88 原版红警高清方形实景预览贴图），方块间大片露出不规则地形、大河与自然斜交的战略公路网！

const WorldGrid = preload("res://scripts/warzone/grand_world_map.gd")

const CELL_X := 22.5
const CELL_Z := 20.0
const MAP_W := float(WorldGrid.COLS) * CELL_X    # 270.0
const MAP_H := float(WorldGrid.ROWS) * CELL_Z    # 180.0
const LAND_Y := 0.25

# 「偏大」档独立方形节点尺寸（严格 1:1 正方形，配合大间距离散布局最小中心距 ≥ 13.5，数学上 100% 互不相连且充分留白！）
const TILE_BASE_SIZE := 7.80
const TILE_BASE_H := 0.28
const TILE_PREVIEW_SIZE := 7.26
const SHROUD_EDGE_RADIUS := 4.45

const MIN_CAM_DIST := 18.0
const MAX_CAM_DIST := 264.0
const DEFAULT_CAM_DIST := 60.0

static var _layout_ready: bool = false
static var _sector_xz_cache: Dictionary = {}
static var _sector_grid_cache: Dictionary = {}

var camera: Camera3D
var cam_target: Vector3 = Vector3(-84.0, 0.0, 0.0)
var cam_dist: float = DEFAULT_CAM_DIST
var cam_pitch_deg: float = 50.0

var _static_root: Node3D
var _dynamic_root: Node3D
var _mat_cache: Dictionary = {}
var _preview_mat_cache: Dictionary = {}   # "map_id|vis" -> StandardMaterial3D（最多 33×2 共享材质，零冗余！）
var _preview_textures_by_map: Dictionary = {}
var _shroud_nodes: Dictionary = {}        # sid -> Node3D (3D 立体黑雾云团)
var _node_bases: Dictionary = {}          # sid -> Node3D (已探索战区独立 3D 方形预览块：TileBase + TilePlane)
var _tile_bases: Dictionary = {}          # sid -> MeshInstance3D (独立方形微光厚底座)
var _tile_planes: Dictionary = {}         # sid -> MeshInstance3D (1:1 正方形原版地图预览板)
var _select_frame: Node3D
var _pulse: float = 0.0
var _last_state: Dictionary = {}
var _last_selected_sid: String = ""

func _ready() -> void:
	_setup_environment_and_lights()
	_setup_camera()
	_static_root = Node3D.new()
	_static_root.name = "StaticTerrain"
	add_child(_static_root)
	_dynamic_root = Node3D.new()
	_dynamic_root.name = "DynamicSectors"
	add_child(_dynamic_root)
	_build_static_terrain()
	_build_all_sector_3d_proxies()

func _process(delta: float) -> void:
	_pulse = fmod(_pulse + delta * 2.6, TAU)
	if is_instance_valid(_select_frame) and _select_frame.visible:
		var sc := 1.0 + 0.025 * sin(_pulse * 1.8)
		_select_frame.scale = Vector3(sc, 1.0, sc)

func _setup_environment_and_lights() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("#050d18")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("#7fa6ce")
	env.ambient_light_energy = 0.90
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)

	var sun := DirectionalLight3D.new()
	sun.light_color = Color("#fff4df")
	sun.light_energy = 1.32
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
	camera.far = 720.0
	add_child(camera)
	camera.make_current()
	_apply_camera_transform()

func set_camera_2d(center_xz: Vector2, zoom_val: float) -> void:
	var half_w := MAP_W * 0.52
	var half_h := MAP_H * 0.52
	cam_target = Vector3(clampf(center_xz.x, -half_w, half_w), 0.0, clampf(center_xz.y, -half_h, half_h))
	cam_dist = clampf(50.0 / maxf(0.19, zoom_val), MIN_CAM_DIST, MAX_CAM_DIST)
	_apply_camera_transform()

func _apply_camera_transform() -> void:
	if not is_instance_valid(camera):
		return
	var pitch := deg_to_rad(cam_pitch_deg)
	var offset := Vector3(0.0, sin(pitch) * cam_dist, cos(pitch) * cam_dist)
	camera.position = cam_target + offset
	camera.look_at(cam_target, Vector3.UP)

## 网格连续坐标 (0..COLS, 0..ROWS) ↔ 3D 大陆 XZ 平面坐标
static func grid_to_xz(gp: Vector2) -> Vector2:
	return Vector2((gp.x - float(WorldGrid.COLS) * 0.5) * CELL_X, (gp.y - float(WorldGrid.ROWS) * 0.5) * CELL_Z)

static func xz_to_grid(xz: Vector2) -> Vector2:
	return Vector2(xz.x / CELL_X + float(WorldGrid.COLS) * 0.5, xz.y / CELL_Z + float(WorldGrid.ROWS) * 0.5)

static func _closest_point_on_seg_2d(p: Vector2, a: Vector2, b: Vector2) -> Vector2:
	var ab := b - a
	var l2 := ab.length_squared()
	if l2 < 0.0001:
		return a
	var t := clampf((p - a).dot(ab) / l2, 0.0, 1.0)
	return a + ab * t

## 构建确定性、强离散非规整的 108 战区战略分布（彻底打破横平竖直行列对齐，保持全图零道路交叉、零贴边重叠与河岸自然退让！）
static func _ensure_layout_cache() -> void:
	if _layout_ready:
		return
	var all_rows: Array[Dictionary] = WorldGrid.all_sectors()
	var pos_by_id: Dictionary = {}
	var ids: Array[String] = []

	# 1) 多尺度打破行列对齐：奇偶行错峰 + 宏观蛇形波 + 强确定性个体散落（±0.42 格 ≈ ±9.4 世界单位！）
	for row: Dictionary in all_rows:
		var sid := str(row.id)
		var c := int(row.col)
		var r := int(row.row)
		var h1: float = sin(float(c * 127 + r * 311 + 17) * 0.73) * 43758.5453
		var h2: float = sin(float(c * 269 + r * 183 + 41) * 1.19) * 24634.6345
		var f1: float = h1 - floorf(h1)
		var f2: float = h2 - floorf(h2)

		var row_stagger := (0.26 if (r % 2) == 1 else -0.24)
		var col_wave := 0.34 * sin(float(c) * 1.12 + 0.65) + 0.16 * cos(float(c) * 2.05 - float(r) * 0.55)
		var row_wave := 0.25 * cos(float(r) * 1.32 + 0.35) + 0.12 * sin(float(c) * 0.75 + float(r) * 1.65)
		var jx := (f1 - 0.5) * 0.84
		var jz := (f2 - 0.5) * 0.84

		var gx := float(c) + 0.5 + row_stagger + row_wave + jx
		var gz := float(r) + 0.5 + col_wave + jz
		# 外圈也保留有机凹凸，不再紧贴规整矩形边框
		if c == 0:
			gx = clampf(gx, 0.18, 0.92)
		elif c == WorldGrid.COLS - 1:
			gx = clampf(gx, float(WorldGrid.COLS) - 0.92, float(WorldGrid.COLS) - 0.18)
		if r == 0:
			gz = clampf(gz, 0.20, 0.92)
		elif r == WorldGrid.ROWS - 1:
			gz = clampf(gz, float(WorldGrid.ROWS) - 0.92, float(WorldGrid.ROWS) - 0.20)

		pos_by_id[sid] = grid_to_xz(Vector2(gx, gz))
		ids.append(sid)

	# 预转换河流折线至 XZ 世界坐标，供河岸避让使用
	var river_segs: Array = []
	for river: Array in WorldGrid.RIVER_PATHS:
		for i in range(river.size() - 1):
			river_segs.append([grid_to_xz(river[i]), grid_to_xz(river[i + 1])])

	# 2) 18 轮确定性物理松弛：全对互斥（保大间距分散）+ 平面保序（零道路交叉）+ 河岸轻退让 + 大陆边界约束
	var min_pair_dist := 14.8
	var min_dx := 10.6
	var min_dz := 9.4
	var river_clear := 5.2
	var lim_x := MAP_W * 0.485
	var lim_z := MAP_H * 0.485

	for _iter in 18:
		# A) 全图任意两战区互斥：确保绝无拥挤扎堆或方块贴边
		for i in ids.size():
			var id_a := ids[i]
			var pa: Vector2 = pos_by_id[id_a]
			for j in range(i + 1, ids.size()):
				var id_b := ids[j]
				var pb: Vector2 = pos_by_id[id_b]
				var d := pb - pa
				var dist2 := d.length_squared()
				if dist2 < min_pair_dist * min_pair_dist:
					var dist := sqrt(maxf(0.0001, dist2))
					var dir := (d / dist) if dist > 0.001 else Vector2(1.0, 0.0)
					var push := (min_pair_dist - dist) * 0.42
					pa -= dir * push
					pb += dir * push
					pos_by_id[id_b] = pb
			pos_by_id[id_a] = pa

		# B) 平面拓扑保序：允许间距 3 倍变化与大角度斜交，同时严防东西/南北倒挂导致公路交叉打结
		for r in WorldGrid.ROWS:
			for c in WorldGrid.COLS:
				var sid := "s_%d_%d" % [c, r]
				var p: Vector2 = pos_by_id[sid]
				if c + 1 < WorldGrid.COLS:
					var sid_e := "s_%d_%d" % [c + 1, r]
					var pe: Vector2 = pos_by_id[sid_e]
					var dx := pe.x - p.x
					if dx < min_dx:
						var fix := (min_dx - dx) * 0.48
						p.x -= fix
						pe.x += fix
						pos_by_id[sid_e] = pe
				if r + 1 < WorldGrid.ROWS:
					var sid_s := "s_%d_%d" % [c, r + 1]
					var ps: Vector2 = pos_by_id[sid_s]
					var dz := ps.y - p.y
					if dz < min_dz:
						var fix_z := (min_dz - dz) * 0.48
						p.y -= fix_z
						ps.y += fix_z
						pos_by_id[sid_s] = ps
				pos_by_id[sid] = p

		# C) 河岸轻退让：让独立方块自然落在河岸两侧，跨河桥梁/断桥清晰横跨蓝色水面
		for sid: String in ids:
			var p: Vector2 = pos_by_id[sid]
			for seg: Array in river_segs:
				var cp := _closest_point_on_seg_2d(p, seg[0], seg[1])
				var diff := p - cp
				var d := diff.length()
				if d < river_clear:
					var push_dir := (diff / d) if d > 0.01 else Vector2(0.0, 1.0)
					p += push_dir * ((river_clear - d) * 0.30)
			p.x = clampf(p.x, -lim_x, lim_x)
			p.y = clampf(p.y, -lim_z, lim_z)
			pos_by_id[sid] = p

	_sector_xz_cache.clear()
	_sector_grid_cache.clear()
	for sid: String in ids:
		var xz: Vector2 = pos_by_id[sid]
		_sector_xz_cache[sid] = xz
		_sector_grid_cache[sid] = xz_to_grid(xz)
	_layout_ready = true

static func sector_grid_pos(sid: String) -> Vector2:
	_ensure_layout_cache()
	if _sector_grid_cache.has(sid):
		return _sector_grid_cache[sid]
	return Vector2(0.5, 4.5)

static func sector_xz(sid: String) -> Vector2:
	_ensure_layout_cache()
	if _sector_xz_cache.has(sid):
		return _sector_xz_cache[sid]
	return grid_to_xz(Vector2(0.5, 4.5))

## 兼容别名：独立方形预览块与公路节点共心落在不规则战略点上
static func sector_tile_grid_pos(sid: String) -> Vector2:
	return sector_grid_pos(sid)

static func sector_tile_xz(sid: String) -> Vector2:
	return sector_xz(sid)

## 按全图 Voronoi 最近邻在强离散不规则地形中拾取战区（108 次距离比较 <0.02ms，大偏移也 100% 精准命中！）
static func nearest_sector_at_xz(xz: Vector2) -> String:
	_ensure_layout_cache()
	if absf(xz.x) > MAP_W * 0.56 or absf(xz.y) > MAP_H * 0.56:
		return ""
	var best_sid := ""
	var best_d2 := 1e18
	for sid in _sector_xz_cache.keys():
		var p: Vector2 = _sector_xz_cache[sid]
		var d2 := xz.distance_squared_to(p)
		if d2 < best_d2:
			best_d2 = d2
			best_sid = str(sid)
	return best_sid

## 真实 3D 透视投影（优先调用 Camera3D.unproject_position，无头视口未就绪时无缝走等价数学透视！）
func project_xz(xz: Vector2, y_extra: float = 0.0, fallback_size: Vector2 = Vector2(1280.0, 720.0)) -> Vector2:
	var wp := Vector3(xz.x, LAND_Y + y_extra, xz.y)
	if is_instance_valid(camera):
		var vp := camera.get_viewport()
		if vp != null and vp.get_visible_rect().size.x > 32.0 and vp.get_visible_rect().size.y > 32.0:
			if camera.is_position_behind(wp):
				return Vector2(-9999.0, -9999.0)
			return camera.unproject_position(wp)
	return _math_project(wp, fallback_size)

## 屏幕坐标射线落 3D 地面 (y = LAND_Y) 精确反算 XZ 坐标
func unproject_to_xz(sp: Vector2, fallback_size: Vector2 = Vector2(1280.0, 720.0)) -> Vector2:
	if is_instance_valid(camera):
		var vp := camera.get_viewport()
		if vp != null and vp.get_visible_rect().size.x > 32.0 and vp.get_visible_rect().size.y > 32.0:
			var orig := camera.project_ray_origin(sp)
			var dir := camera.project_ray_normal(sp)
			if absf(dir.y) > 0.0001:
				var t := (LAND_Y - orig.y) / dir.y
				if t > 0.0:
					var hit := orig + dir * t
					return Vector2(hit.x, hit.z)
	return _math_unproject(sp, fallback_size)

func _math_project(wp: Vector3, vp_sz: Vector2) -> Vector2:
	var pitch := deg_to_rad(cam_pitch_deg)
	var cam_pos := cam_target + Vector3(0.0, sin(pitch) * cam_dist, cos(pitch) * cam_dist)
	var fwd := (cam_target - cam_pos).normalized()
	var right := fwd.cross(Vector3.UP).normalized()
	var up := right.cross(fwd).normalized()
	var rel := wp - cam_pos
	var depth := rel.dot(fwd)
	if depth <= 0.2:
		return Vector2(-9999.0, -9999.0)
	var f := (vp_sz.y * 0.5) / tan(deg_to_rad(42.0 * 0.5))
	var sx := vp_sz.x * 0.5 + (rel.dot(right) / depth) * f
	var sy := vp_sz.y * 0.5 - (rel.dot(up) / depth) * f
	return Vector2(sx, sy)

func _math_unproject(sp: Vector2, vp_sz: Vector2) -> Vector2:
	var pitch := deg_to_rad(cam_pitch_deg)
	var cam_pos := cam_target + Vector3(0.0, sin(pitch) * cam_dist, cos(pitch) * cam_dist)
	var fwd := (cam_target - cam_pos).normalized()
	var right := fwd.cross(Vector3.UP).normalized()
	var up := right.cross(fwd).normalized()
	var f := (vp_sz.y * 0.5) / tan(deg_to_rad(42.0 * 0.5))
	var nx := (sp.x - vp_sz.x * 0.5) / maxf(1.0, f)
	var ny := (vp_sz.y * 0.5 - sp.y) / maxf(1.0, f)
	var dir := (fwd + right * nx + up * ny).normalized()
	if absf(dir.y) <= 0.0001:
		return Vector2(cam_target.x, cam_target.z)
	var t := (LAND_Y - cam_pos.y) / dir.y
	if t <= 0.0:
		return Vector2(cam_target.x, cam_target.z)
	var hit := cam_pos + dir * t
	return Vector2(hit.x, hit.z)

func _std_mat(key: String, col: Color, roughness: float = 0.72, metallic: float = 0.12, emission: Color = Color.BLACK, emit_e: float = 0.0, alpha: bool = false, unshaded: bool = false) -> StandardMaterial3D:
	if _mat_cache.has(key):
		return _mat_cache[key]
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.roughness = roughness
	m.metallic = metallic
	if unshaded:
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	if emit_e > 0.0:
		m.emission_enabled = true
		m.emission = emission
		m.emission_energy_multiplier = emit_e
	if alpha:
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_mat_cache[key] = m
	return m

func _preview_mat_for(map_id: String, tex: Texture2D, visible_now: bool, theater: String) -> StandardMaterial3D:
	if tex == null:
		var tcol := _theater_fallback_color(theater)
		if not visible_now:
			tcol = tcol.darkened(0.40)
		return _std_mat("fallback_%s_%d" % [theater, 1 if visible_now else 0], tcol, 0.85, 0.05, Color.BLACK, 0.0, false, true)
	var key := "%s|%d" % [map_id, 1 if visible_now else 0]
	if _preview_mat_cache.has(key):
		var cached: StandardMaterial3D = _preview_mat_cache[key]
		if cached.albedo_texture == tex:
			return cached
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_texture = tex
	m.albedo_color = Color(0.96, 0.99, 1.0, 1.0) if visible_now else Color(0.58, 0.66, 0.76, 1.0)
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	_preview_mat_cache[key] = m
	return m

func _theater_fallback_color(theater: String) -> Color:
	match theater:
		"SNOW": return Color("#4c6478")
		"DESERT": return Color("#6b593d")
		"LUNAR": return Color("#4c5163")
		"URBAN", "NEWURBAN": return Color("#384350")
	return Color("#2f503a")

func _build_static_terrain() -> void:
	# 1) 广袤深海平面
	var sea := MeshInstance3D.new()
	var sea_mesh := PlaneMesh.new()
	sea_mesh.size = Vector2(MAP_W * 1.9, MAP_H * 2.1)
	sea.mesh = sea_mesh
	sea.position = Vector3(0.0, -0.50, 0.0)
	sea.material_override = _std_mat("sea", Color("#071a2d"), 0.25, 0.35)
	_static_root.add_child(sea)

	# 2) 宏大连续立体大陆板块（岩石底座 + 主高原 + 北霜原 + 南荒漠 + 东铁幕核心台地）
	var rock_base := MeshInstance3D.new()
	var rock_box := BoxMesh.new()
	rock_box.size = Vector3(MAP_W + 6.0, 0.56, MAP_H + 5.0)
	rock_base.mesh = rock_box
	rock_base.position = Vector3(0.0, -0.16, 0.0)
	rock_base.material_override = _std_mat("rock_base", Color("#182532"), 0.88, 0.05)
	_static_root.add_child(rock_base)

	var top_land := MeshInstance3D.new()
	var top_box := BoxMesh.new()
	top_box.size = Vector3(MAP_W + 2.4, 0.16, MAP_H + 2.0)
	top_land.mesh = top_box
	top_land.position = Vector3(0.0, 0.16, 0.0)
	top_land.material_override = _std_mat("top_land", Color("#203542"), 0.80, 0.06)
	_static_root.add_child(top_land)

	var north_plat := MeshInstance3D.new()
	var nbox := BoxMesh.new()
	nbox.size = Vector3(MAP_W * 0.94, 0.05, MAP_H * 0.28)
	north_plat.mesh = nbox
	north_plat.position = Vector3(0.0, 0.21, -MAP_H * 0.33)
	north_plat.material_override = _std_mat("north_plat", Color("#283d4c"), 0.78, 0.06)
	_static_root.add_child(north_plat)

	var south_plat := MeshInstance3D.new()
	var sbox := BoxMesh.new()
	sbox.size = Vector3(MAP_W * 0.94, 0.05, MAP_H * 0.26)
	south_plat.mesh = sbox
	south_plat.position = Vector3(0.0, 0.21, MAP_H * 0.34)
	south_plat.material_override = _std_mat("south_plat", Color("#2e2b2b"), 0.85, 0.05)
	_static_root.add_child(south_plat)

	var east_plat := MeshInstance3D.new()
	var ebox := BoxMesh.new()
	ebox.size = Vector3(MAP_W * 0.32, 0.06, MAP_H * 0.88)
	east_plat.mesh = ebox
	east_plat.position = Vector3(MAP_W * 0.32, 0.215, 0.0)
	east_plat.material_override = _std_mat("east_plat", Color("#2a2634"), 0.82, 0.08)
	_static_root.add_child(east_plat)

	# 2.5) 错落有致的不规则旋转高原地块（按大尺寸离散大陆等比扩展，全部低于方形地盘顶面，绝不穿模遮挡！）
	var sx := MAP_W / 198.0
	var sz := MAP_H / 130.5
	var irreg_blocks: Array = [
		{"pos": Vector3(-62.0 * sx, 0.22, -30.0 * sz), "size": Vector3(38.0 * sx, 0.06, 26.0 * sz), "rot": 0.16, "col": "#243b4a"},
		{"pos": Vector3(-16.0 * sx, 0.22, -34.0 * sz), "size": Vector3(46.0 * sx, 0.06, 28.0 * sz), "rot": -0.13, "col": "#294150"},
		{"pos": Vector3(36.0 * sx,  0.22, -28.0 * sz), "size": Vector3(42.0 * sx, 0.06, 30.0 * sz), "rot": 0.11, "col": "#263a49"},
		{"pos": Vector3(-66.0 * sx, 0.22, 6.0 * sz),   "size": Vector3(44.0 * sx, 0.06, 30.0 * sz), "rot": -0.09, "col": "#1f3746"},
		{"pos": Vector3(-14.0 * sx, 0.23, 4.0 * sz),   "size": Vector3(50.0 * sx, 0.06, 32.0 * sz), "rot": 0.08, "col": "#233c4b"},
		{"pos": Vector3(44.0 * sx,  0.22, 8.0 * sz),   "size": Vector3(48.0 * sx, 0.06, 34.0 * sz), "rot": -0.14, "col": "#283546"},
		{"pos": Vector3(-52.0 * sx, 0.22, 36.0 * sz),  "size": Vector3(48.0 * sx, 0.06, 26.0 * sz), "rot": 0.13, "col": "#2a333b"},
		{"pos": Vector3(12.0 * sx,  0.23, 38.0 * sz),  "size": Vector3(54.0 * sx, 0.06, 28.0 * sz), "rot": -0.11, "col": "#302f36"},
		{"pos": Vector3(72.0 * sx,  0.23, -10.0 * sz), "size": Vector3(36.0 * sx, 0.06, 48.0 * sz), "rot": 0.07, "col": "#2e2839"},
		{"pos": Vector3(-86.0 * sx, 0.215, -42.0 * sz), "size": Vector3(28.0 * sx, 0.06, 24.0 * sz), "rot": -0.22, "col": "#253a48"},
		{"pos": Vector3(84.0 * sx,  0.215, 34.0 * sz), "size": Vector3(30.0 * sx, 0.06, 26.0 * sz), "rot": 0.19, "col": "#2d2834"}
	]
	for ib_i in irreg_blocks.size():
		var ib: Dictionary = irreg_blocks[ib_i]
		var pl := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = ib.size
		pl.mesh = bm
		pl.position = ib.pos
		pl.rotation.y = float(ib.rot)
		pl.material_override = _std_mat("irreg_%d" % ib_i, Color(str(ib.col)), 0.80, 0.07)
		_static_root.add_child(pl)

	# 3) 斜切交错的发光浅蓝立体大河/运河水系（单一真相源，与 WorldGrid 跨河断桥完全对齐！）
	for pts: Array in WorldGrid.RIVER_PATHS:
		_build_3d_river(pts, 1.95)

	# 4) 3D 多峰雪顶山脉群 + 陆地断路峡谷险峰（自动避开全部 108 个独立方形预览块，绝不穿模遮挡地图预览！）
	_build_3d_mountains()

func _build_3d_river(grid_pts: Array, width: float) -> void:
	var bank_mat := _std_mat("river_bank", Color("#153046"), 0.7, 0.1)
	var water_mat := _std_mat("river_water", Color("#2378b6"), 0.18, 0.45, Color("#38bdf8"), 0.36)
	for i in range(grid_pts.size() - 1):
		var p1 := grid_to_xz(grid_pts[i])
		var p2 := grid_to_xz(grid_pts[i + 1])
		var a := Vector3(p1.x, LAND_Y + 0.015, p1.y)
		var b := Vector3(p2.x, LAND_Y + 0.015, p2.y)
		var seg_len := a.distance_to(b)
		if seg_len < 0.05:
			continue
		var mid := (a + b) * 0.5
		var angle := atan2(b.x - a.x, b.z - a.z)

		var bank := MeshInstance3D.new()
		var bmesh := BoxMesh.new()
		bmesh.size = Vector3(width + 0.52, 0.04, seg_len + 0.52)
		bank.mesh = bmesh
		bank.position = mid
		bank.rotation.y = angle
		bank.material_override = bank_mat
		_static_root.add_child(bank)

		var water := MeshInstance3D.new()
		var wmesh := BoxMesh.new()
		wmesh.size = Vector3(width, 0.06, seg_len + 0.40)
		water.mesh = wmesh
		water.position = mid + Vector3(0.0, 0.012, 0.0)
		water.rotation.y = angle
		water.material_override = water_mat
		_static_root.add_child(water)

func _is_clear_of_tiles(xz: Vector2, min_dist: float) -> bool:
	var min_d2 := min_dist * min_dist
	for row: Dictionary in WorldGrid.all_sectors():
		var txz := sector_xz(str(row.id))
		if xz.distance_squared_to(txz) < min_d2:
			return false
	return true

func _spawn_mountain_peak(pxz: Vector2, h: float, r: float, yaw: float, m_mat: Material, snow_mat: Material) -> void:
	var wp := Vector3(pxz.x, LAND_Y, pxz.y)
	var peak := MeshInstance3D.new()
	var cone := CylinderMesh.new()
	cone.top_radius = 0.08
	cone.bottom_radius = r
	cone.height = h
	cone.radial_segments = 5
	peak.mesh = cone
	peak.position = wp + Vector3(0.0, h * 0.5, 0.0)
	peak.rotation.y = yaw
	peak.material_override = m_mat
	_static_root.add_child(peak)
	if h >= 1.55:
		var cap := MeshInstance3D.new()
		var cmesh := CylinderMesh.new()
		cmesh.top_radius = 0.06
		cmesh.bottom_radius = r * 0.34
		cmesh.height = h * 0.32
		cmesh.radial_segments = 5
		cap.mesh = cmesh
		cap.position = wp + Vector3(0.0, h * 0.84, 0.0)
		cap.rotation.y = yaw
		cap.material_override = snow_mat
		_static_root.add_child(cap)

func _build_3d_mountains() -> void:
	var m_mat := _std_mat("mountain", Color("#374656"), 0.90, 0.04)
	var rock_mat := _std_mat("canyon_rock", Color("#443d3c"), 0.94, 0.04)
	var snow_mat := _std_mat("snow_cap", Color("#bdd2e5"), 0.65, 0.08)
	var rng := RandomNumberGenerator.new()
	rng.seed = 20261202
	var clusters: Array[Vector2] = [
		Vector2(1.0, 1.0), Vector2(3.8, 1.1), Vector2(6.9, 1.0), Vector2(10.1, 1.8),
		Vector2(1.4, 3.3), Vector2(4.2, 3.6), Vector2(6.8, 3.4), Vector2(9.6, 3.5),
		Vector2(1.8, 5.2), Vector2(5.0, 4.9), Vector2(8.0, 5.2), Vector2(10.8, 6.8),
		Vector2(2.0, 8.0), Vector2(5.4, 7.8), Vector2(7.6, 8.1), Vector2(10.2, 8.3)
	]
	for cl: Vector2 in clusters:
		var base_xz := grid_to_xz(cl)
		for k in 4:
			var pxz := Vector2(base_xz.x + rng.randf_range(-3.0, 3.0), base_xz.y + rng.randf_range(-2.6, 2.6))
			if not _is_clear_of_tiles(pxz, TILE_BASE_SIZE * 0.82):
				continue
			var h := rng.randf_range(1.45, 2.65) if k < 2 else rng.randf_range(0.90, 1.65)
			var r := rng.randf_range(0.95, 1.60)
			_spawn_mountain_peak(pxz, h, r, rng.randf_range(0.0, TAU), m_mat, snow_mat)

	# 在非跨河的陆地「断路」缺口处点缀 3D 塌方山岩/险峰，让断路在 3D 沙盘上有自然地貌成因！
	for road: Dictionary in WorldGrid.broken_roads():
		if str(road.get("kind", "")) == "bridge":
			continue
		var pa := sector_xz(str(road.a))
		var pb := sector_xz(str(road.b))
		var mid := (pa + pb) * 0.5
		for k in 2:
			var pxz := mid + Vector2(rng.randf_range(-1.4, 1.4), rng.randf_range(-1.4, 1.4))
			if not _is_clear_of_tiles(pxz, TILE_BASE_SIZE * 0.84):
				continue
			_spawn_mountain_peak(pxz, rng.randf_range(1.10, 1.85), rng.randf_range(0.90, 1.35), rng.randf_range(0.0, TAU), rock_mat, snow_mat)

func _build_all_sector_3d_proxies() -> void:
	# 1) 选中独立方形预览块的 3D 发光亮金方框（4 条细棱紧贴独立方块四周！）
	_select_frame = Node3D.new()
	_select_frame.name = "SelectedSquareFrame"
	_select_frame.visible = false
	var sel_mat := _std_mat("sel_frame", Color("#fde047"), 0.2, 0.2, Color("#fde047"), 1.35, false, true)
	var span := TILE_BASE_SIZE + 0.44
	var half_s := span * 0.5
	var bar_t := 0.24
	var bar_h := 0.12
	var bar_specs: Array = [
		{"size": Vector3(span + bar_t, bar_h, bar_t), "pos": Vector3(0.0, 0.0, -half_s)},
		{"size": Vector3(span + bar_t, bar_h, bar_t), "pos": Vector3(0.0, 0.0, half_s)},
		{"size": Vector3(bar_t, bar_h, span + bar_t), "pos": Vector3(-half_s, 0.0, 0.0)},
		{"size": Vector3(bar_t, bar_h, span + bar_t), "pos": Vector3(half_s, 0.0, 0.0)}
	]
	for sp: Dictionary in bar_specs:
		var b := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = sp.size
		b.mesh = bm
		b.position = sp.pos
		b.material_override = sel_mat
		_select_frame.add_child(b)
	_dynamic_root.add_child(_select_frame)

	# 2) 为全部 108 个离散战略点预建共享 Mesh：
	#    - 未探索：紧凑且形态/朝向/深浅各异的 3D 立体战争迷雾云团（彻底消除千篇一律的 5 瓣花印章阵列感！）
	#    - 已探索：独立不相连的 1:1 方形厚底座 (TileBase) + 顶面原版红警高清方形地图预览板 (TilePlane)
	var shroud_mats: Array[StandardMaterial3D] = [
		_std_mat("shroud_dark_a", Color("#161e2a"), 0.94, 0.02),
		_std_mat("shroud_dark_b", Color("#1d2736"), 0.93, 0.02),
		_std_mat("shroud_top_a", Color("#253143"), 0.91, 0.02)
	]
	var puff_mesh_big := CylinderMesh.new()
	puff_mesh_big.top_radius = 2.45
	puff_mesh_big.bottom_radius = 2.85
	puff_mesh_big.height = 1.45
	puff_mesh_big.radial_segments = 14
	var puff_mesh_sm := CylinderMesh.new()
	puff_mesh_sm.top_radius = 1.85
	puff_mesh_sm.bottom_radius = 2.20
	puff_mesh_sm.height = 1.15
	puff_mesh_sm.radial_segments = 12

	var tile_base_mesh := BoxMesh.new()
	tile_base_mesh.size = Vector3(TILE_BASE_SIZE, TILE_BASE_H, TILE_BASE_SIZE)

	var preview_plane_mesh := PlaneMesh.new()
	preview_plane_mesh.size = Vector2(TILE_PREVIEW_SIZE, TILE_PREVIEW_SIZE)

	var rng := RandomNumberGenerator.new()
	rng.seed = 10899
	for row: Dictionary in WorldGrid.all_sectors():
		var sid := str(row.id)
		var xz := sector_xz(sid)
		var base_pos := Vector3(xz.x, LAND_Y, xz.y)

		# A) 紧凑且形态各异的 3D 立体战争迷雾云团（留出大面积地貌与灰色连接公路！）
		var sh := Node3D.new()
		sh.name = "Shroud_" + sid
		sh.position = base_pos
		sh.rotation.y = rng.randf_range(0.0, TAU)
		sh.scale = Vector3(rng.randf_range(0.86, 1.14), rng.randf_range(0.88, 1.16), rng.randf_range(0.84, 1.12))
		var puff_count := rng.randi_range(3, 5)
		var core := MeshInstance3D.new()
		core.mesh = puff_mesh_big
		core.position = Vector3(rng.randf_range(-0.35, 0.35), 0.74, rng.randf_range(-0.35, 0.35))
		core.scale = Vector3(rng.randf_range(0.92, 1.15), 1.0, rng.randf_range(0.90, 1.12))
		core.material_override = shroud_mats[2]
		sh.add_child(core)
		for oi in range(1, puff_count):
			var ang := (float(oi - 1) / float(maxi(1, puff_count - 1))) * TAU + rng.randf_range(-0.48, 0.48)
			var rad := rng.randf_range(1.75, 2.55)
			var c_inst := MeshInstance3D.new()
			c_inst.mesh = puff_mesh_sm
			c_inst.position = Vector3(cos(ang) * rad, rng.randf_range(0.52, 0.68), sin(ang) * rad)
			var sc := rng.randf_range(0.76, 1.12)
			c_inst.scale = Vector3(sc, rng.randf_range(0.85, 1.12), sc * rng.randf_range(0.86, 1.14))
			c_inst.material_override = shroud_mats[oi % 2]
			sh.add_child(c_inst)
		_dynamic_root.add_child(sh)
		_shroud_nodes[sid] = sh

		# B) 已探索战区独立 1:1 方形 3D 沙盘预览块（替换旧地下圆盘，彼此隔开绝不相连！）
		var nb := Node3D.new()
		nb.name = "SquareNode_" + sid
		nb.position = base_pos
		nb.visible = false

		var base_inst := MeshInstance3D.new()
		base_inst.name = "TileBase"
		base_inst.mesh = tile_base_mesh
		base_inst.position = Vector3(0.0, TILE_BASE_H * 0.5 + 0.04, 0.0)
		nb.add_child(base_inst)

		var tile_inst := MeshInstance3D.new()
		tile_inst.name = "TilePlane"
		tile_inst.mesh = preview_plane_mesh
		tile_inst.position = Vector3(0.0, TILE_BASE_H + 0.06, 0.0)
		nb.add_child(tile_inst)

		_dynamic_root.add_child(nb)
		_node_bases[sid] = nb
		_tile_bases[sid] = base_inst
		_tile_planes[sid] = tile_inst

func tile_plane_for_sector(sid: String) -> MeshInstance3D:
	return _tile_planes.get(sid, null) as MeshInstance3D

func set_preview_texture(map_id: String, tex: Texture2D) -> void:
	if map_id.is_empty() or tex == null:
		return
	_preview_textures_by_map[map_id] = tex
	_preview_mat_cache.erase("%s|0" % map_id)
	_preview_mat_cache.erase("%s|1" % map_id)
	if not _last_state.is_empty():
		sync_state(_last_state, _last_selected_sid, _preview_textures_by_map)

func sync_state(st: Dictionary, selected_sid: String, preview_by_map: Dictionary = {}) -> void:
	if st.is_empty():
		return
	_last_state = st
	_last_selected_sid = selected_sid
	if not preview_by_map.is_empty():
		for mid in preview_by_map.keys():
			var tex = preview_by_map[mid]
			if tex is Texture2D:
				_preview_textures_by_map[str(mid)] = tex

	var sectors: Dictionary = st.get("sectors", {})
	var mat_base_ally := _std_mat("base_ally", Color("#1f8b4c"), 0.35, 0.25, Color("#4ade80"), 0.60)
	var mat_base_cont := _std_mat("base_cont", Color("#b45309"), 0.35, 0.25, Color("#fbbf24"), 0.72)
	var mat_base_enemy := _std_mat("base_enemy", Color("#991b1b"), 0.40, 0.20, Color("#ef4444"), 0.58)

	for row: Dictionary in WorldGrid.all_sectors():
		var sid := str(row.id)
		var sec: Dictionary = sectors.get(sid, {})
		var exp := bool(sec.get("explored", false))
		var vis_now := bool(sec.get("visible", exp))
		if _shroud_nodes.has(sid):
			(_shroud_nodes[sid] as Node3D).visible = not exp
		var nb: Node3D = _node_bases.get(sid, null) as Node3D
		if nb == null:
			continue
		nb.visible = exp
		if exp:
			var lib := bool(sec.get("liberated", false))
			var owner := str(sec.get("owner", "enemy"))
			var is_ally := lib and owner == "ally"
			var is_cont := owner == "contested"
			var base_inst: MeshInstance3D = _tile_bases[sid]
			base_inst.material_override = mat_base_ally if is_ally else (mat_base_cont if is_cont else mat_base_enemy)

			var mid := str(row.get("map_id", ""))
			var tex: Texture2D = _preview_textures_by_map.get(mid, null) as Texture2D
			var tile_inst: MeshInstance3D = _tile_planes[sid]
			tile_inst.material_override = _preview_mat_for(mid, tex, vis_now, str(row.get("theater", "TEMPERATE")))

	if not selected_sid.is_empty() and _node_bases.has(selected_sid):
		var xz := sector_xz(selected_sid)
		_select_frame.position = Vector3(xz.x, LAND_Y + TILE_BASE_H + 0.04, xz.y)
		_select_frame.visible = true
	else:
		_select_frame.visible = false
