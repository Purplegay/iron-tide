extends Control
## 《铁潮：无缝大世界》V9 · 108 战区 2.5D 斜视角全息科技沙盘画布
## 核心特性：
## - 保留 2.5D 等距斜视角全息科技沙盘台底座（三层深空投影台 + 扫描雷达环 + 立体厚度边 + 全息舰桥动态背景 Shader）
## - 回归方案 A 科技感多格走格子：全息科技经纬微网格 + 多步 BFS 可达格发光高亮与步数标牌 + 悬停/拖拽逐格发光科技道路与流动能量光粒 + 方案 A 立体流光弧 + 四角精密光学取景框
## - 适配 12×9 = 108 块原版红警 1v1/多人战区：34 张唯一原版预览图零冗余共享缓存 + 视锥剔除 + 右上角可点击/拖拽跳转的 108 格战略雷达小地图

const WorldGrid = preload("res://scripts/warzone/grand_world_map.gd")
const WorldState = preload("res://scripts/warzone/grand_world_state.gd")
const Stage3DScript = preload("res://scripts/warzone/grand_world_3d_stage.gd")
const BACKDROP_SHADER_PATH := "res://shaders/warzone_holo_backdrop.gdshader"

signal sector_selected(sector_id: String)
signal army_selected(army_id: String)
signal army_march_ordered(army_id: String, target_sector_id: String)
signal split_target_selected(target_sector_id: String)
signal split_cancelled
signal chrono_target_selected(target_sector_id: String)
signal chrono_cancelled
signal preload_sector_requested(sector_id: String)
signal enter_sector_requested(sector_id: String)
signal scout_sector_clicked(sector_id: String)
signal camera_moved

const ISO_W := 348.0
const ISO_H := 174.0
const TILE_PAD := 0.004

const MIN_ZOOM := 0.20
const MAX_ZOOM := 2.25
const PRELOAD_ZOOM := 1.26
const ENTER_ZOOM := 1.88

var state: Dictionary = {}
var selected_sector_id: String = WorldGrid.home_sector_id()
var selected_army_id: String = "army_1"
var hovered_sector_id: String = ""
var preloaded_sector_id: String = ""
var preloaded_sector_ids: Dictionary = {}
var hot_sector_ids: Dictionary = {}
var covered_sector_ids: Dictionary = {}
var coverage_overlay: Dictionary = {}
var scout_mode: bool = false
var split_target_mode: bool = false
var chrono_mode: bool = false
var input_locked: bool = false

var cam_center: Vector2 = Vector2.ZERO
var cam_zoom: float = 0.86

var _preview_textures: Dictionary = {}          # 兼容查询：sector_id -> Texture2D（按需回落至 _preview_textures_by_map）
var _preview_textures_by_map: Dictionary = {}   # 共享缓存：map_id -> Texture2D（34 张复用覆盖 108 格）
var _preview_pending: Dictionary = {}           # path -> map_id
var _cameo_cache: Dictionary = {}
var _ordered_sectors: Array = []
var _move_trails: Array = []                    # 方案 A 科技多格流光拖尾队列
var _orbital_fxs: Array = []
var _sat_fxs: Array = []
var _chrono_fxs: Array = []
var _superweapon_fxs: Array = []
var _blitz_fxs: Array = []
var _liberation_fxs: Array = []
var _income_pops: Array = []
var _shake_t: float = 0.0
var _shake_mag: float = 0.0
var _backdrop_mat: ShaderMaterial = null
var _backdrop_rect: ColorRect = null
var viewport_container: SubViewportContainer = null
var sub_viewport: SubViewport = null
var stage_3d = null
var _time_sec: float = 0.0
var _panning: bool = false
var _radar_dragging: bool = false
var _radar_hovered: bool = false
var _radar_hovered_sector_id: String = ""
var _radar_alpha: float = 0.50
var _radar_rect: Rect2 = Rect2()
var _sector_asset_markers: Dictionary = {}
var _radar_asset_cells: Dictionary = {}
var _dragging_army_id: String = ""
var _drag_origin_pos: Vector2 = Vector2.ZERO
var _drag_cur_pos: Vector2 = Vector2.ZERO
var _drag_started: bool = false
var _drag_path: Array[String] = []
var _drag_over_limit: bool = false
var _drag_blocked_reason: String = ""
var _drag_line_length_px: float = 0.0
var _sel_float_t: float = 1.0
var _sel_float_army_id: String = ""
var _selected_unit_float_rect: Rect2 = Rect2()
var _selected_dir_handles: Array = []
var _last_click_time_ms: int = 0
var _last_click_sector: String = ""
var _army_hitboxes: Array = []
var _pulse: float = 0.0
var _zoom_lock_cooldown: float = 0.0
var _reachable_cache: Dictionary = {}
var _reachable_cache_key: String = ""

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	size_flags_vertical = Control.SIZE_EXPAND_FILL
	_ordered_sectors = WorldGrid.all_sectors().duplicate()
	_ordered_sectors.sort_custom(func(a, b): return (int(a.row) * 100 + int(a.col)) < (int(b.row) * 100 + int(b.col)))
	_install_holo_backdrop()
	_install_3d_stage()
	cam_center = Stage3DScript.sector_tile_xz(WorldGrid.home_sector_id())
	_clamp_camera()
	_load_preview_textures()

func _install_3d_stage() -> void:
	viewport_container = SubViewportContainer.new()
	viewport_container.name = "Grand3DViewportContainer"
	viewport_container.set_anchors_preset(Control.PRESET_FULL_RECT)
	viewport_container.stretch = true
	viewport_container.mouse_filter = Control.MOUSE_FILTER_IGNORE
	viewport_container.show_behind_parent = true
	add_child(viewport_container)

	sub_viewport = SubViewport.new()
	sub_viewport.name = "Grand3DSubViewport"
	sub_viewport.own_world_3d = true
	sub_viewport.msaa_3d = Viewport.MSAA_4X
	sub_viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	sub_viewport.handle_input_locally = false
	viewport_container.add_child(sub_viewport)

	stage_3d = Stage3DScript.new()
	stage_3d.name = "GrandWorld3DStage"
	sub_viewport.add_child(stage_3d)

func _install_holo_backdrop() -> void:
	if not ResourceLoader.exists(BACKDROP_SHADER_PATH):
		return
	var sh := load(BACKDROP_SHADER_PATH)
	if not (sh is Shader):
		return
	_backdrop_rect = ColorRect.new()
	_backdrop_rect.name = "HoloBackdrop"
	_backdrop_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	_backdrop_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_backdrop_rect.show_behind_parent = true
	_backdrop_mat = ShaderMaterial.new()
	_backdrop_mat.shader = sh
	_backdrop_rect.material = _backdrop_mat
	add_child(_backdrop_rect)

func set_map_preview_texture(map_id: String, tex: Texture2D) -> void:
	if map_id.is_empty() or tex == null:
		return
	_preview_textures_by_map[map_id] = tex
	if is_instance_valid(stage_3d):
		stage_3d.set_preview_texture(map_id, tex)
	queue_redraw()

func preview_texture_for_sector(sid: String) -> Texture2D:
	if _preview_textures.has(sid):
		return _preview_textures[sid]
	var sdef := WorldGrid.sector(sid)
	var mid := str(sdef.get("map_id", ""))
	if not mid.is_empty() and _preview_textures_by_map.has(mid):
		return _preview_textures_by_map[mid]
	return null

func play_orbital_strike_fx(sector_id: String) -> void:
	if sector_id.is_empty():
		return
	_orbital_fxs.append({"sector_id": sector_id, "t": 0.0, "dur": 1.15})
	_shake_t = 0.32
	_shake_mag = 7.5
	queue_redraw()

func play_sat_scan_fx(sector_id: String) -> void:
	if sector_id.is_empty():
		return
	_sat_fxs.append({"sector_id": sector_id, "t": 0.0, "dur": 1.05})
	queue_redraw()

## 超时空战略跃迁：电青蓝双旋涡 + 量子折线雷弧 + 轻震动！
func play_chrono_warp_fx(from_sid: String, to_sid: String) -> void:
	if from_sid.is_empty() or to_sid.is_empty():
		return
	_chrono_fxs.append({"from": from_sid, "to": to_sid, "t": 0.0, "dur": 1.05})
	_shake_t = 0.24
	_shake_mag = 5.5
	queue_redraw()

## 阵营终极超武电影特效：盟军 ⚡ 闪电风暴 / 苏军 ☢ 战术核弹！
func play_superweapon_fx(sector_id: String, kind: String = "lightning") -> void:
	if sector_id.is_empty():
		return
	_superweapon_fxs.append({"sector_id": sector_id, "kind": kind, "t": 0.0, "dur": 1.55})
	_shake_t = 0.48
	_shake_mag = 13.5 if kind == "nuke" else 10.5
	queue_redraw()

## ⚔ 闪电突袭大地图炮火交锋 + 爆炸火球 + 战果大飘字！
func play_blitz_raid_fx(sector_id: String, victory: bool) -> void:
	if sector_id.is_empty():
		return
	_blitz_fxs.append({"sector_id": sector_id, "victory": victory, "t": 0.0, "dur": 1.35})
	_shake_t = 0.30
	_shake_mag = 6.5
	if victory:
		play_liberation_wave_fx(sector_id)
	queue_redraw()

## ★ 战区解放全息翠绿/金黄接管脉冲波！
func play_liberation_wave_fx(sector_id: String) -> void:
	if sector_id.is_empty():
		return
	_liberation_fxs.append({"sector_id": sector_id, "t": 0.0, "dur": 1.25})
	queue_redraw()

func play_income_popups(sector_incomes: Dictionary) -> void:
	for sid in sector_incomes.keys():
		var amt := int(sector_incomes[sid])
		if amt > 0:
			_income_pops.append({"sector_id": str(sid), "text": "+$%d" % amt, "t": 0.0, "dur": 1.7})
	queue_redraw()

func _load_preview_textures() -> void:
	var home_id := WorldGrid.home_sector_id()
	var home_mid := str(WorldGrid.sector(home_id).get("map_id", "yr_newhghts"))
	var home_path := WorldGrid.preview_path_for_map(home_mid)
	if not _preview_textures_by_map.has(home_mid) and ResourceLoader.exists(home_path):
		var htex = load(home_path)
		if htex is Texture2D:
			_preview_textures_by_map[home_mid] = htex
			_preview_textures[home_id] = htex
			if is_instance_valid(stage_3d):
				stage_3d.set_preview_texture(home_mid, htex)
	for mid: String in WorldGrid.unique_map_ids():
		if _preview_textures_by_map.has(mid):
			continue
		var path := WorldGrid.preview_path_for_map(mid)
		if ResourceLoader.exists(path) and not _preview_pending.has(path):
			if ResourceLoader.load_threaded_request(path) == OK:
				_preview_pending[path] = mid

func _poll_preview_textures() -> void:
	if _preview_pending.is_empty():
		return
	var done: Array[String] = []
	for p: String in _preview_pending.keys():
		var st_p := ResourceLoader.load_threaded_get_status(p)
		if st_p == ResourceLoader.THREAD_LOAD_LOADED:
			var res = ResourceLoader.load_threaded_get(p)
			if res is Texture2D:
				_preview_textures_by_map[str(_preview_pending[p])] = res
			done.append(p)
		elif st_p == ResourceLoader.THREAD_LOAD_FAILED or st_p == ResourceLoader.THREAD_LOAD_INVALID_RESOURCE:
			done.append(p)
	for dp: String in done:
		_preview_pending.erase(dp)
	if not done.is_empty():
		if is_instance_valid(stage_3d) and not state.is_empty():
			stage_3d.sync_state(state, selected_sector_id, _preview_textures_by_map)
		queue_redraw()

func cameo_for(id: String) -> Texture2D:
	if id.is_empty():
		return null
	if _cameo_cache.has(id):
		return _cameo_cache[id]
	var tex: Texture2D = null
	var p := GameData.ra2_cameo_path(id)
	if not p.is_empty() and ResourceLoader.exists(p):
		var res = load(p)
		if res is Texture2D:
			tex = res
	_cameo_cache[id] = tex
	return tex

## 方案 A 单段/多格科技流光行军拖尾入口
func play_move_trail(from_sid: String, to_sid: String, col: Color = Color("#38bdf8"), is_split: bool = false) -> void:
	if from_sid.is_empty() or to_sid.is_empty() or from_sid == to_sid:
		return
	play_move_trail_path([from_sid, to_sid], col, is_split)

func play_move_trail_path(path: Array, col: Color = Color("#38bdf8"), is_split: bool = false) -> void:
	if path.size() < 2:
		return
	var clean: Array[String] = []
	for s in path:
		clean.append(str(s))
	_move_trails.append({
		"from": clean[0],
		"to": clean[-1],
		"path": clean,
		"t": 0.0,
		"dur": 0.88,
		"col": Color("#fde047") if is_split else col,
		"label": "✂ 分流流光出击 · %d格" % (clean.size() - 1) if is_split else "⚡ 科技流光行军 · 消耗 %d 格" % (clean.size() - 1)
	})
	queue_redraw()

func set_state(p_state: Dictionary, p_sel_sector: String, p_sel_army: String) -> void:
	state = p_state
	selected_sector_id = p_sel_sector
	if p_sel_army != _sel_float_army_id:
		_sel_float_army_id = p_sel_army
		_sel_float_t = 0.0 if not p_sel_army.is_empty() else 1.0
	selected_army_id = p_sel_army
	_reachable_cache_key = ""
	if is_instance_valid(stage_3d):
		stage_3d.sync_state(state, selected_sector_id, _preview_textures_by_map)
	queue_redraw()

func selected_unit_float_rect() -> Rect2:
	return _selected_unit_float_rect

func selected_dir_handles() -> Array:
	return _selected_dir_handles.duplicate(true)

func drag_path() -> Array[String]:
	return _drag_path.duplicate()

func drag_line_length_px() -> float:
	return _drag_line_length_px

func is_drag_over_limit() -> bool:
	return _drag_over_limit

func sector_asset_markers() -> Dictionary:
	return _sector_asset_markers.duplicate(true)

func radar_asset_cells() -> Dictionary:
	return _radar_asset_cells.duplicate(true)

func radar_hovered_sector_id() -> String:
	return _radar_hovered_sector_id

func set_coverage_overlay(ov: Dictionary) -> void:
	coverage_overlay = ov.duplicate(true)
	queue_redraw()

func active_coverage_overlay() -> Dictionary:
	return coverage_overlay.duplicate(true)

func _get_cached_reachable() -> Dictionary:
	if state.is_empty() or selected_army_id.is_empty():
		return {}
	var army := WorldState.find_army(state, selected_army_id)
	if army.is_empty():
		return {}
	var key := "%d|%s|%s|%d|%d" % [
		int(state.get("turn", 1)),
		selected_army_id,
		str(army.get("sector_id", "")),
		int(army.get("moves_left", 0)),
		WorldState.explored_count(state)
	]
	if key != _reachable_cache_key:
		_reachable_cache_key = key
		_reachable_cache = WorldState.reachable_sectors_for_army(state, selected_army_id)
	return _reachable_cache

func focus_sector(sector_id: String, target_zoom: float = -1.0) -> void:
	cam_center = Stage3DScript.sector_tile_xz(sector_id)
	if target_zoom > 0.0:
		cam_zoom = clampf(target_zoom, MIN_ZOOM, MAX_ZOOM)
	_clamp_camera()
	queue_redraw()

func overview_all() -> void:
	cam_center = Vector2.ZERO
	cam_zoom = 0.23
	_clamp_camera()
	queue_redraw()

## 真 3D 透视接斜双向映射（Camera3D fov=42° / pitch=50°，带确定性有机不规则节点坐标！）
func _vp_size() -> Vector2:
	return size if (size.x > 32.0 and size.y > 32.0) else Vector2(1280.0, 720.0)

func grid_to_world(gp: Vector2) -> Vector2:
	return Stage3DScript.grid_to_xz(gp)

func world_to_grid(wp: Vector2) -> Vector2:
	return Stage3DScript.xz_to_grid(wp)

func world_to_screen(wp: Vector2) -> Vector2:
	var shake := Vector2.ZERO
	if _shake_t > 0.0:
		shake = Vector2(sin(_time_sec * 82.0), cos(_time_sec * 97.0)) * (_shake_mag * (_shake_t / 0.32))
	if is_instance_valid(stage_3d):
		return stage_3d.project_xz(wp, 0.0, _vp_size()) + shake
	return (wp - cam_center) * (cam_zoom * 14.0) + _vp_size() * 0.5 + shake

func screen_to_world(sp: Vector2) -> Vector2:
	if is_instance_valid(stage_3d):
		return stage_3d.unproject_to_xz(sp, _vp_size())
	return (sp - _vp_size() * 0.5) / maxf(0.5, cam_zoom * 14.0) + cam_center

func sector_at_screen(sp: Vector2) -> String:
	return Stage3DScript.nearest_sector_at_xz(screen_to_world(sp))

func _clamp_camera() -> void:
	var half_w := Stage3DScript.MAP_W * 0.52
	var half_h := Stage3DScript.MAP_H * 0.52
	cam_center.x = clampf(cam_center.x, -half_w, half_w)
	cam_center.y = clampf(cam_center.y, -half_h, half_h)
	if is_instance_valid(stage_3d):
		stage_3d.set_camera_2d(cam_center, cam_zoom)
	camera_moved.emit()

func sector_tile_screen_pos(sector_id: String, y_extra: float = 0.0) -> Vector2:
	if sector_id.is_empty():
		return _vp_size() * 0.5
	var xz := Stage3DScript.sector_tile_xz(sector_id)
	var shake := Vector2.ZERO
	if _shake_t > 0.0:
		shake = Vector2(sin(_time_sec * 82.0), cos(_time_sec * 97.0)) * (_shake_mag * (_shake_t / 0.32))
	if is_instance_valid(stage_3d):
		return stage_3d.project_xz(xz, y_extra, _vp_size()) + shake
	return world_to_screen(xz)

func sector_screen_pos(sector_id: String, y_extra: float = 0.0) -> Vector2:
	if sector_id.is_empty():
		return _vp_size() * 0.5
	var xz := Stage3DScript.sector_xz(sector_id)
	var shake := Vector2.ZERO
	if _shake_t > 0.0:
		shake = Vector2(sin(_time_sec * 82.0), cos(_time_sec * 97.0)) * (_shake_mag * (_shake_t / 0.32))
	if is_instance_valid(stage_3d):
		return stage_3d.project_xz(xz, y_extra, _vp_size()) + shake
	return world_to_screen(xz)

func _radar_inner_rect() -> Rect2:
	if _radar_rect.size.x <= 16.0 or _radar_rect.size.y <= 44.0:
		return Rect2()
	return Rect2(_radar_rect.position + Vector2(8.0, 22.0), _radar_rect.size - Vector2(16.0, 44.0))

func _radar_sector_at(sp: Vector2) -> String:
	var inner := _radar_inner_rect()
	if inner.size.x <= 4.0 or inner.size.y <= 4.0 or not inner.has_point(sp):
		return ""
	var c := clampi(int(floor(((sp.x - inner.position.x) / inner.size.x) * float(WorldGrid.COLS))), 0, WorldGrid.COLS - 1)
	var r := clampi(int(floor(((sp.y - inner.position.y) / inner.size.y) * float(WorldGrid.ROWS))), 0, WorldGrid.ROWS - 1)
	var row := WorldGrid.sector_at(c, r)
	return str(row.get("id", ""))

func _jump_camera_from_radar(sp: Vector2) -> void:
	var inner := _radar_inner_rect()
	if inner.size.x <= 10.0 or inner.size.y <= 10.0:
		return
	var fx := clampf((sp.x - inner.position.x) / maxf(1.0, inner.size.x), 0.0, 1.0)
	var fy := clampf((sp.y - inner.position.y) / maxf(1.0, inner.size.y), 0.0, 1.0)
	cam_center = grid_to_world(Vector2(fx * float(WorldGrid.COLS), fy * float(WorldGrid.ROWS)))
	_clamp_camera()
	queue_redraw()

func _process(delta: float) -> void:
	_poll_preview_textures()
	_time_sec += delta
	_pulse = fmod(_pulse + delta * 3.0, TAU)
	if _sel_float_t < 1.0:
		_sel_float_t = minf(1.0, _sel_float_t + delta * 4.2)
	if _backdrop_mat != null:
		_backdrop_mat.set_shader_parameter("time_sec", _time_sec)
	if _shake_t > 0.0:
		_shake_t = maxf(0.0, _shake_t - delta)
	if _zoom_lock_cooldown > 0.0:
		_zoom_lock_cooldown = maxf(0.0, _zoom_lock_cooldown - delta)
	var target_ra := 0.98 if (_radar_hovered or _radar_dragging) else 0.50
	_radar_alpha = lerpf(_radar_alpha, target_ra, minf(1.0, delta * 7.5))
	if not _move_trails.is_empty():
		var keep: Array = []
		for tr: Dictionary in _move_trails:
			tr["t"] = float(tr.t) + delta
			if float(tr.t) < float(tr.dur):
				keep.append(tr)
		_move_trails = keep
	if not _orbital_fxs.is_empty():
		var ko: Array = []
		for fx: Dictionary in _orbital_fxs:
			fx["t"] = float(fx.t) + delta
			if float(fx.t) < float(fx.dur): ko.append(fx)
		_orbital_fxs = ko
	if not _sat_fxs.is_empty():
		var ks: Array = []
		for fx: Dictionary in _sat_fxs:
			fx["t"] = float(fx.t) + delta
			if float(fx.t) < float(fx.dur): ks.append(fx)
		_sat_fxs = ks
	if not _chrono_fxs.is_empty():
		var kc: Array = []
		for fx: Dictionary in _chrono_fxs:
			fx["t"] = float(fx.t) + delta
			if float(fx.t) < float(fx.dur): kc.append(fx)
		_chrono_fxs = kc
	if not _superweapon_fxs.is_empty():
		var ksw: Array = []
		for fx: Dictionary in _superweapon_fxs:
			fx["t"] = float(fx.t) + delta
			if float(fx.t) < float(fx.dur): ksw.append(fx)
		_superweapon_fxs = ksw
	if not _blitz_fxs.is_empty():
		var kb: Array = []
		for fx: Dictionary in _blitz_fxs:
			fx["t"] = float(fx.t) + delta
			if float(fx.t) < float(fx.dur): kb.append(fx)
		_blitz_fxs = kb
	if not _liberation_fxs.is_empty():
		var kl: Array = []
		for fx: Dictionary in _liberation_fxs:
			fx["t"] = float(fx.t) + delta
			if float(fx.t) < float(fx.dur): kl.append(fx)
		_liberation_fxs = kl
	if not _income_pops.is_empty():
		var kp: Array = []
		for pop: Dictionary in _income_pops:
			pop["t"] = float(pop.t) + delta
			if float(pop.t) < float(pop.dur): kp.append(pop)
		_income_pops = kp
	if visible and not state.is_empty():
		var mv := Vector2.ZERO
		if Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT): mv.x -= 1.0
		if Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT): mv.x += 1.0
		if Input.is_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP): mv.y -= 1.0
		if Input.is_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN): mv.y += 1.0
		if mv.length_squared() > 0.01:
			var dist_sc: float = float(stage_3d.cam_dist) if is_instance_valid(stage_3d) else 44.0
			cam_center += mv.normalized() * delta * (dist_sc * 0.85)
			_clamp_camera()
		queue_redraw()

func _trigger_selected_army_float(aid: String) -> void:
	if aid != _sel_float_army_id:
		_sel_float_army_id = aid
		_sel_float_t = 0.0 if not aid.is_empty() else 1.0

func _army_at(sp: Vector2) -> String:
	# 优先命中当前选中分队的悬浮 Unit 图标外框与四个方位拉线提示手柄
	if not selected_army_id.is_empty() and _selected_unit_float_rect.size.x > 0.0:
		if _selected_unit_float_rect.grow(5.0).has_point(sp):
			return selected_army_id
		for h: Dictionary in _selected_dir_handles:
			if bool(h.get("enabled", false)) and (h.rect as Rect2).has_point(sp):
				return selected_army_id
	for i in range(_army_hitboxes.size() - 1, -1, -1):
		var hb: Dictionary = _army_hitboxes[i]
		if (hb.rect as Rect2).has_point(sp):
			return str(hb.id)
	return ""

func _float_edge_anchor(rect: Rect2, target_pos: Vector2) -> Vector2:
	if rect.size.x <= 1.0 or rect.size.y <= 1.0:
		return target_pos
	var c := rect.get_center()
	var d := target_pos - c
	if d.length() < 1.0:
		return c
	var hx := rect.size.x * 0.5 + 3.0
	var hy := rect.size.y * 0.5 + 3.0
	var tx := (hx / absf(d.x)) if absf(d.x) > 0.001 else 1e9
	var ty := (hy / absf(d.y)) if absf(d.y) > 0.001 else 1e9
	return c + d * minf(tx, ty)

func _update_drag_path_to_pos(sp: Vector2, aid: String) -> void:
	_drag_cur_pos = sp
	_drag_over_limit = false
	_drag_blocked_reason = ""
	_drag_line_length_px = 0.0
	if state.is_empty() or aid.is_empty():
		_drag_path.clear()
		return
	var army := WorldState.find_army(state, aid)
	if army.is_empty():
		_drag_path.clear()
		return
	var start_sid := str(army.get("sector_id", ""))
	if start_sid.is_empty():
		_drag_path.clear()
		return
	if _drag_path.is_empty() or _drag_path[0] != start_sid:
		_drag_path.clear()
		_drag_path.append(start_sid)

	var mv_left := int(army.get("moves_left", 0))
	var reachable := WorldState.reachable_sectors_for_army(state, aid)
	var start_anchor := _float_edge_anchor(_selected_unit_float_rect, sp) if _selected_unit_float_rect.size.x > 1.0 else sector_screen_pos(start_sid)

	# 缩回悬浮 Unit 图标外框内：平滑缩回起点，松手取消不误走
	if _selected_unit_float_rect.size.x > 1.0 and _selected_unit_float_rect.grow(8.0).has_point(sp):
		_drag_path.clear()
		_drag_path.append(start_sid)
		_drag_over_limit = false
		_drag_line_length_px = 0.0
		return

	var dst_sid := sector_at_screen(sp)
	if dst_sid.is_empty() or dst_sid == start_sid:
		_drag_path.clear()
		_drag_path.append(start_sid)
		_drag_over_limit = false
	else:
		var existing_idx := _drag_path.find(dst_sid)
		if existing_idx >= 0:
			# 往回拉短：逐格回退截断路径
			var trimmed: Array[String] = []
			for ti in range(existing_idx + 1):
				trimmed.append(_drag_path[ti])
			_drag_path = trimmed
			_drag_over_limit = false
		else:
			var last_sid := _drag_path[-1]
			var last_sec: Dictionary = state.get("sectors", {}).get(last_sid, {})
			var can_continue_from_last := (last_sid == start_sid) or bool(last_sec.get("liberated", false))
			var step_used := _drag_path.size() - 1
			if can_continue_from_last and step_used < mv_left and (dst_sid in WorldGrid.neighbors(last_sid)):
				# 往前一格一格拉长：追加至当前拉线路径（仅允许通过完好连接路！）
				_drag_path.append(dst_sid)
				_drag_over_limit = false
			elif reachable.has(dst_sid):
				# 快速跨格拖拽至任意可达格（若直连是断路但可绕行抵达，自动沿完好绕行路径显示！）
				var rpath: Array = reachable[dst_sid].get("path", [])
				var clean: Array[String] = []
				for s in rpath:
					clean.append(str(s))
				if not clean.is_empty():
					_drag_path = clean
				else:
					_drag_path.clear()
					_drag_path.append(start_sid)
				_drag_over_limit = false
			else:
				# 拉过头超出最大行动力、遭遇断路/断桥或越过敌占阻挡：标红警示并保留已有合法段，往回拉短即可恢复
				_drag_over_limit = true
				if WorldGrid.is_road_broken(last_sid, dst_sid):
					var rinfo := WorldGrid.road_info(last_sid, dst_sid)
					_drag_blocked_reason = "%s受阻 · 需绕行" % str(rinfo.get("reason", "断路"))

	# 计算实时拉线总长度（连续随鼠标拉长/拉短变化）
	var prev_p := start_anchor
	var total_len := 0.0
	for i in range(1, _drag_path.size()):
		var np := sector_screen_pos(_drag_path[i])
		total_len += prev_p.distance_to(np)
		prev_p = np
	total_len += prev_p.distance_to(sp)
	_drag_line_length_px = total_len

func _is_sector_enterable(sid: String) -> bool:
	if sid.is_empty() or state.is_empty():
		return false
	var sec: Dictionary = state.get("sectors", {}).get(sid, {})
	return bool(sec.get("explored", false)) or bool(sec.get("visible", false))

func _is_sector_preloaded(sid: String) -> bool:
	return hot_sector_ids.has(sid) or sid == preloaded_sector_id or preloaded_sector_ids.has(sid)

func arm_zoom_cooldown(sec: float = 0.65) -> void:
	_zoom_lock_cooldown = maxf(_zoom_lock_cooldown, sec)
	_panning = false
	_radar_dragging = false
	_dragging_army_id = ""
	_drag_started = false
	_drag_path.clear()
	_drag_over_limit = false
	_drag_line_length_px = 0.0

func _gui_input(event: InputEvent) -> void:
	if state.is_empty() or input_locked:
		return
	if event is InputEventMouseMotion:
		var mm := event as InputEventMouseMotion
		_drag_cur_pos = mm.position
		if _radar_dragging:
			_jump_camera_from_radar(mm.position)
			return
		if _panning:
			var pan_sc: float = (float(stage_3d.cam_dist) * 0.00175) if is_instance_valid(stage_3d) else (1.0 / maxf(0.20, cam_zoom))
			cam_center -= mm.relative * pan_sc
			_clamp_camera()
			queue_redraw()
			return
		if _radar_rect.has_point(mm.position):
			_radar_hovered = true
			var rsid := _radar_sector_at(mm.position)
			if rsid != _radar_hovered_sector_id:
				_radar_hovered_sector_id = rsid
				queue_redraw()
			mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
			return
		if _radar_hovered or not _radar_hovered_sector_id.is_empty():
			_radar_hovered = false
			_radar_hovered_sector_id = ""
			queue_redraw()
		var hit_sec := sector_at_screen(mm.position)
		if hit_sec != hovered_sector_id:
			hovered_sector_id = hit_sec
			if not hit_sec.is_empty() and _is_sector_enterable(hit_sec):
				preload_sector_requested.emit(hit_sec)
		if not _dragging_army_id.is_empty():
			if not _drag_started and _drag_origin_pos.distance_to(mm.position) > 5.0:
				_drag_started = true
			if _drag_started:
				_update_drag_path_to_pos(mm.position, _dragging_army_id)
				mouse_default_cursor_shape = Control.CURSOR_MOVE
		elif split_target_mode:
			_update_drag_path_to_pos(mm.position, selected_army_id)
			mouse_default_cursor_shape = Control.CURSOR_CROSS
		elif scout_mode or chrono_mode:
			mouse_default_cursor_shape = Control.CURSOR_CROSS
		elif not _army_at(mm.position).is_empty():
			mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		else:
			mouse_default_cursor_shape = Control.CURSOR_ARROW
		queue_redraw()

	elif event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_WHEEL_UP and mb.pressed:
			if _zoom_lock_cooldown > 0.0:
				return
			var before_w := screen_to_world(mb.position)
			cam_zoom = clampf(cam_zoom * 1.14, MIN_ZOOM, MAX_ZOOM)
			if is_instance_valid(stage_3d):
				stage_3d.set_camera_2d(cam_center, cam_zoom)
			var after_w := screen_to_world(mb.position)
			cam_center += (before_w - after_w)
			_clamp_camera()
			var focus_sid := sector_at_screen(mb.position)
			if focus_sid.is_empty():
				focus_sid = selected_sector_id
			if _is_sector_enterable(focus_sid):
				if cam_zoom >= PRELOAD_ZOOM and not _is_sector_preloaded(focus_sid):
					preload_sector_requested.emit(focus_sid)
				if cam_zoom >= ENTER_ZOOM:
					_zoom_lock_cooldown = 1.0
					selected_sector_id = focus_sid
					enter_sector_requested.emit(focus_sid)
			queue_redraw()
			return
		elif mb.button_index == MOUSE_BUTTON_WHEEL_DOWN and mb.pressed:
			if _zoom_lock_cooldown > 0.0:
				return
			var before_w := screen_to_world(mb.position)
			cam_zoom = clampf(cam_zoom / 1.14, MIN_ZOOM, MAX_ZOOM)
			if is_instance_valid(stage_3d):
				stage_3d.set_camera_2d(cam_center, cam_zoom)
			var after_w := screen_to_world(mb.position)
			cam_center += (before_w - after_w)
			_clamp_camera()
			queue_redraw()
			return
		elif mb.button_index == MOUSE_BUTTON_MIDDLE:
			_panning = mb.pressed
			return
		elif mb.button_index == MOUSE_BUTTON_LEFT:
			if mb.pressed:
				if _radar_rect.has_point(mb.position):
					_radar_dragging = true
					_jump_camera_from_radar(mb.position)
					return
				var hit_sec := sector_at_screen(mb.position)
				if scout_mode:
					if not hit_sec.is_empty():
						scout_sector_clicked.emit(hit_sec)
					return
				if split_target_mode:
					_update_drag_path_to_pos(mb.position, selected_army_id)
					var target_s := _drag_path[-1] if (not _drag_over_limit and _drag_path.size() >= 2) else hit_sec
					if not target_s.is_empty():
						_drag_path.clear()
						_drag_over_limit = false
						_drag_line_length_px = 0.0
						split_target_selected.emit(target_s)
					return
				if chrono_mode:
					if not hit_sec.is_empty():
						chrono_target_selected.emit(hit_sec)
					return
				var hit_army := _army_at(mb.position)
				if not hit_army.is_empty():
					_dragging_army_id = hit_army
					_drag_origin_pos = mb.position
					_drag_cur_pos = mb.position
					_drag_started = false
					var ha := WorldState.find_army(state, hit_army)
					var ha_sid := str(ha.get("sector_id", ""))
					_drag_path.clear()
					if not ha_sid.is_empty():
						_drag_path.append(ha_sid)
					_drag_over_limit = false
					_drag_line_length_px = 0.0
					selected_army_id = hit_army
					_trigger_selected_army_float(hit_army)
					army_selected.emit(hit_army)
					queue_redraw()
					return
				if not hit_sec.is_empty():
					var now_ms := Time.get_ticks_msec()
					var is_double := hit_sec == _last_click_sector and (now_ms - _last_click_time_ms) <= 360
					_last_click_time_ms = now_ms
					_last_click_sector = hit_sec
					selected_sector_id = hit_sec
					sector_selected.emit(hit_sec)
					if _is_sector_enterable(hit_sec):
						preload_sector_requested.emit(hit_sec)
						if is_double:
							enter_sector_requested.emit(hit_sec)
							return
					var local_armies := WorldState.armies_in_sector(state, hit_sec)
					if not local_armies.is_empty():
						selected_army_id = str(local_armies[0].id)
						_trigger_selected_army_float(selected_army_id)
						army_selected.emit(selected_army_id)
					_panning = true
				else:
					_panning = true
				queue_redraw()
			else:
				_panning = false
				_radar_dragging = false
				mouse_default_cursor_shape = Control.CURSOR_ARROW
				if not _dragging_army_id.is_empty():
					var aid := _dragging_army_id
					var was_drag := _drag_started
					if was_drag:
						_update_drag_path_to_pos(mb.position, aid)
					var final_path := _drag_path.duplicate()
					var over_lim := _drag_over_limit
					_dragging_army_id = ""
					_drag_started = false
					_drag_path.clear()
					_drag_over_limit = false
					_drag_line_length_px = 0.0
					if was_drag:
						if not over_lim and final_path.size() >= 2:
							army_march_ordered.emit(aid, final_path[-1])
						elif over_lim:
							var dst := sector_at_screen(mb.position)
							if not dst.is_empty() and dst != (final_path[0] if not final_path.is_empty() else ""):
								army_march_ordered.emit(aid, dst)
					queue_redraw()
		elif mb.button_index == MOUSE_BUTTON_RIGHT and mb.pressed:
			if scout_mode or split_target_mode or chrono_mode:
				var was_split := split_target_mode
				var was_chrono := chrono_mode
				scout_mode = false
				split_target_mode = false
				chrono_mode = false
				_drag_path.clear()
				_drag_over_limit = false
				_drag_line_length_px = 0.0
				if was_split:
					split_cancelled.emit()
				if was_chrono:
					chrono_cancelled.emit()
				queue_redraw()
				return
			var dst_sec := sector_at_screen(mb.position)
			if not dst_sec.is_empty() and not selected_army_id.is_empty():
				army_march_ordered.emit(selected_army_id, dst_sec)
				queue_redraw()

func _army_visual_grid_pos(army: Dictionary) -> Vector2:
	var sid := str(army.get("sector_id", WorldGrid.home_sector_id()))
	var target := Stage3DScript.sector_grid_pos(sid)
	var vt := clampf(float(army.get("visual_t", 1.0)), 0.0, 1.0)
	if vt >= 0.999:
		return target
	var from_p: Vector2 = army.get("visual_from", target)
	var eased := 1.0 - pow(1.0 - vt, 3.0)
	return from_p.lerp(target, eased)

func _sector_diamond_pts(c: int, r: int, pad: float = TILE_PAD, lift_y: float = 0.0) -> PackedVector2Array:
	var off := Vector2(0.0, lift_y)
	return PackedVector2Array([
		world_to_screen(grid_to_world(Vector2(float(c) + pad, float(r) + pad))) + off,
		world_to_screen(grid_to_world(Vector2(float(c + 1) - pad, float(r) + pad))) + off,
		world_to_screen(grid_to_world(Vector2(float(c + 1) - pad, float(r + 1) - pad))) + off,
		world_to_screen(grid_to_world(Vector2(float(c) + pad, float(r + 1) - pad))) + off
	])

func _project_xz_elev(xz: Vector2, y_extra: float = 0.0) -> Vector2:
	var shake := Vector2.ZERO
	if _shake_t > 0.0:
		shake = Vector2(sin(_time_sec * 82.0), cos(_time_sec * 97.0)) * (_shake_mag * (_shake_t / 0.32))
	if is_instance_valid(stage_3d):
		return stage_3d.project_xz(xz, y_extra, _vp_size()) + shake
	return world_to_screen(xz)

## 精确投影独立不相连 3D 方形地图预览块顶面四个角（随 50° 俯仰透视自动近大远小，绝不铺满整格！）
func _sector_square_pts(sid: String, margin_world: float = 0.0) -> PackedVector2Array:
	if sid.is_empty():
		return PackedVector2Array()
	var c_xz := Stage3DScript.sector_xz(sid)
	var h := Stage3DScript.TILE_BASE_SIZE * 0.5 + margin_world
	var y_top := Stage3DScript.TILE_BASE_H + 0.06
	return PackedVector2Array([
		_project_xz_elev(c_xz + Vector2(-h, -h), y_top),
		_project_xz_elev(c_xz + Vector2(h, -h), y_top),
		_project_xz_elev(c_xz + Vector2(h, h), y_top),
		_project_xz_elev(c_xz + Vector2(-h, h), y_top)
	])

## 计算两战区之间精确起止于独立方形块/迷雾云团外缘的弯曲公路 XZ 控制点（不横穿方块预览也不压在迷雾云团顶上！）
func _road_curve_xz_spec(sid_a: String, sid_b: String, exp_a: bool, exp_b: bool) -> Array[Vector2]:
	var xa := Stage3DScript.sector_xz(sid_a)
	var xb := Stage3DScript.sector_xz(sid_b)
	var diff := xb - xa
	var dist := diff.length()
	if dist < 0.01:
		return [xa, xa, xa]
	var dir := diff / dist
	var linf := maxf(absf(dir.x), absf(dir.y))
	var sq_exit := (Stage3DScript.TILE_BASE_SIZE * 0.5 + 0.20) / maxf(0.01, linf)
	var cloud_exit := Stage3DScript.SHROUD_EDGE_RADIUS
	var clip_a := minf(sq_exit if exp_a else cloud_exit, dist * 0.42)
	var clip_b := minf(sq_exit if exp_b else cloud_exit, dist * 0.42)
	var p0 := xa + dir * clip_a
	var p1 := xb - dir * clip_b
	# 确定性柔和侧向微弧（让每条战略公路顺地形微弯，彻底告别呆板直线网格！）
	var rk := WorldGrid.road_key(sid_a, sid_b)
	var h := float(absi(hash(rk)) % 1000) / 1000.0
	var sign_v := 1.0 if ((absi(hash(rk + "_s")) % 2) == 0) else -1.0
	var bow := sign_v * lerpf(1.0, 2.6, h) * minf(1.0, p0.distance_to(p1) / 14.0)
	var perp := Vector2(-dir.y, dir.x)
	var ctrl := (p0 + p1) * 0.5 + perp * bow
	return [p0, ctrl, p1]

func _road_curve_screen_pts(sid_a: String, sid_b: String, exp_a: bool, exp_b: bool, t0: float = 0.0, t1: float = 1.0, segs: int = 8) -> PackedVector2Array:
	var spec := _road_curve_xz_spec(sid_a, sid_b, exp_a, exp_b)
	var p0 := spec[0]
	var ctrl := spec[1]
	var p1 := spec[2]
	var pts := PackedVector2Array()
	var n := maxi(2, segs)
	for i in range(n + 1):
		var t := lerpf(t0, t1, float(i) / float(n))
		var xz := _quad_bezier(p0, ctrl, p1, t)
		pts.append(_project_xz_elev(xz, 0.07))
	return pts

func _road_point_screen(sid_a: String, sid_b: String, exp_a: bool, exp_b: bool, t: float) -> Vector2:
	var spec := _road_curve_xz_spec(sid_a, sid_b, exp_a, exp_b)
	return _project_xz_elev(_quad_bezier(spec[0], spec[1], spec[2], t), 0.08)

## 计算两战区之间精确起止于独立方形块/迷雾外缘的公路端点
func _road_edge_screen_pair(sid_a: String, sid_b: String, clip_a: bool, clip_b: bool) -> Array[Vector2]:
	var spec := _road_curve_xz_spec(sid_a, sid_b, clip_a, clip_b)
	return [_project_xz_elev(spec[0], 0.08), _project_xz_elev(spec[2], 0.08)]

func _draw_square_corner_brackets(pts: PackedVector2Array, col: Color, arm: float = 0.22, width: float = 2.0, glow_width: float = 5.0) -> void:
	if pts.size() < 4:
		return
	for i in 4:
		var prev_p := pts[(i + 3) % 4]
		var cur_p := pts[i]
		var next_p := pts[(i + 1) % 4]
		var a := cur_p.lerp(prev_p, arm)
		var b := cur_p.lerp(next_p, arm)
		if glow_width > 0.0:
			draw_polyline(PackedVector2Array([a, cur_p, b]), Color(col.r, col.g, col.b, col.a * 0.34), glow_width, true)
		draw_polyline(PackedVector2Array([a, cur_p, b]), col, width, true)

func _quad_bezier(a: Vector2, ctrl: Vector2, b: Vector2, t: float) -> Vector2:
	var u := 1.0 - t
	return a * (u * u) + ctrl * (2.0 * u * t) + b * (t * t)

func _draw() -> void:
	_army_hitboxes.clear()
	_selected_unit_float_rect = Rect2()
	_selected_dir_handles.clear()
	_sector_asset_markers.clear()
	_radar_asset_cells.clear()
	if state.is_empty():
		return

	var sectors: Dictionary = state.get("sectors", {})
	var font := ThemeDB.fallback_font
	var pulse := 0.5 + 0.5 * sin(_pulse * 1.4)
	var reachable := _get_cached_reachable()

	# 底层由真 3D 透视接斜沙盘（GrandWorld3DStage）渲染：不规则高原地块 + 斜切发光大河 + 3D 多峰山脉 + 3D 立体黑雾云团 + 3D 发光圆台
	# 顶层仅叠加锐利清爽的 2D 战略公路网、零重叠节点铭牌与兵牌、悬浮 Unit 图标与四方位闪烁拉线框、可伸缩战术拉线与电影超武特效

	# 1) 不规则有机战略公路网（翠绿安全补给道 / 赤红带箭头可进攻线 / 黑幕探索虚线）
	_draw_sector_links(sectors, font, pulse)

	# 2) 可达目标节点的清爽呼吸靶环与公路中点「跨N格行军 / 可进攻」小标签（零大框！）
	_draw_reachable_sector_glow(sectors, reachable, font, pulse)

	# 3) 已探索战区节点铭牌、微缩红警图标、生产覆盖微光环、敌占红牌与未探索黑雾标牌
	_draw_sector_nodes_and_labels(sectors, font, pulse)

	# 3.5) 点击基地/兵营/车厂覆盖按钮后的全图白框覆盖范围高亮
	if not coverage_overlay.is_empty():
		_draw_coverage_range_overlay(sectors, font, pulse)

	# 4) 非拖拽悬停至可达格时的科技多格发光道路 + 流动能量光粒 + 跳点光环
	_draw_tech_walk_path_preview(reachable, font, pulse)

	# 5) 超时空战略跃迁瞄准态：已探索战区电青蓝时空靶环 + 悬停高频量子连线
	if chrono_mode:
		_draw_chrono_target_preview(sectors, font, pulse)

	# 6) 黑幕边缘赤红雷达进攻预警与战区激战警报
	_draw_enemy_warnings(sectors, font, pulse)

	# 7) 场外空降 MCV、离子天基激光、卫星扫波、阵营超武、闪电突袭与解放脉冲波
	_draw_airdrop_fx(font)
	_draw_cinema_fx(font)

	# 8) 方案 A 多格科技流光行军轨迹（移动/分流瞬间爆发！）
	_draw_move_trails(font)

	# 9) 未选中分队的精致横向兵牌胶囊
	_draw_army_icon_badges(font, pulse)

	# 10) 选中分队时弹性浮起的悬浮 Unit 图标卡片 + 四方位闪烁可拉线外框
	_draw_selected_army_floating_unit(sectors, reachable, font, pulse)

	# 11) 拖动编队或分流瞄准时的可自由拉长拉短战术拉线 + 逐格动态路径
	_draw_drag_flow_arc(reachable, font, pulse)

	# 12) 无烟雾光学直推放大进度框
	_draw_optical_zoom_indicator(font, pulse)

	# 13) 右上角 108 格全图战略雷达小地图（一键跳镜纵览百格大陆）
	_draw_world_radar_minimap(sectors, font, pulse)

func _draw_holo_table_base(pulse: float) -> void:
	var pad := 0.48
	var base_pts := PackedVector2Array([
		world_to_screen(grid_to_world(Vector2(-pad, -pad))),
		world_to_screen(grid_to_world(Vector2(float(WorldGrid.COLS) + pad, -pad))),
		world_to_screen(grid_to_world(Vector2(float(WorldGrid.COLS) + pad, float(WorldGrid.ROWS) + pad))),
		world_to_screen(grid_to_world(Vector2(-pad, float(WorldGrid.ROWS) + pad)))
	])
	var thick := clampf(26.0 * cam_zoom, 9.0, 32.0)
	var drop_l := PackedVector2Array([base_pts[3], base_pts[2], base_pts[2] + Vector2(0, thick), base_pts[3] + Vector2(0, thick)])
	var drop_r := PackedVector2Array([base_pts[1], base_pts[2], base_pts[2] + Vector2(0, thick), base_pts[1] + Vector2(0, thick)])
	draw_colored_polygon(drop_l, Color(0.02, 0.08, 0.16, 0.94))
	draw_colored_polygon(drop_r, Color(0.015, 0.055, 0.12, 0.96))
	draw_colored_polygon(base_pts, Color(0.032, 0.090, 0.170, 0.90))

	# 方案 A 科技全息经纬微网格（铺满斜视角台面，清晰凸显走格子科技纵深！）
	var grid_col := Color(0.22, 0.74, 0.98, 0.13)
	for c in range(0, WorldGrid.COLS + 1):
		var a := world_to_screen(grid_to_world(Vector2(float(c), 0.0)))
		var b := world_to_screen(grid_to_world(Vector2(float(c), float(WorldGrid.ROWS))))
		draw_line(a, b, grid_col, 1.1)
	for r in range(0, WorldGrid.ROWS + 1):
		var a := world_to_screen(grid_to_world(Vector2(0.0, float(r))))
		var b := world_to_screen(grid_to_world(Vector2(float(WorldGrid.COLS), float(r))))
		draw_line(a, b, grid_col, 1.1)

	var outline := PackedVector2Array([base_pts[0], base_pts[1], base_pts[2], base_pts[3], base_pts[0]])
	draw_polyline(outline, Color(0.22, 0.74, 0.98, 0.24 + 0.12 * pulse), 8.5, true)
	draw_polyline(outline, Color(0.22, 0.74, 0.98, 0.85), 2.4, true)

	# 底座科技经纬扫描椭圆环
	var mid := world_to_screen(grid_to_world(Vector2(float(WorldGrid.COLS) * 0.5, float(WorldGrid.ROWS) * 0.5)))
	for mult: float in [1.45, 2.05]:
		var rx := (ISO_W * 2.2 * mult) * cam_zoom
		var ry := (ISO_H * 2.2 * mult) * cam_zoom
		var ring := PackedVector2Array()
		for i in 49:
			var a := float(i) * (TAU / 48.0)
			ring.append(mid + Vector2(cos(a) * rx, sin(a) * ry))
		draw_polyline(ring, Color(0.22, 0.74, 0.98, 0.11), 1.2, true)

func _draw_iso_sector_tile(row: Dictionary, sectors: Dictionary, font: Font, _pulse: float) -> void:
	var sid := str(row.id)
	var sec: Dictionary = sectors.get(sid, {})
	var c := int(row.col)
	var r := int(row.row)
	var explored := bool(sec.get("explored", false))
	var visible_now := bool(sec.get("visible", false))
	var liberated := bool(sec.get("liberated", false))
	var owner := str(sec.get("owner", "enemy"))
	var is_sel := sid == selected_sector_id
	var is_hov := sid == hovered_sector_id
	var is_hq := sid == WorldGrid.hq_sector_id()

	# 无缝连续拼接：去掉单格浮空脱节与厚切糕砖边，108 格合体成一整片宏伟斜视角大陆！
	var pts := _sector_diamond_pts(c, r, TILE_PAD, 0.0)
	var bb := Rect2(pts[0], Vector2.ZERO)
	for p: Vector2 in pts:
		bb = bb.expand(p)
	if not bb.grow(48.0).intersects(Rect2(Vector2.ZERO, size)):
		return

	var closed := PackedVector2Array([pts[0], pts[1], pts[2], pts[3], pts[0]])
	var center := (pts[0] + pts[2]) * 0.5

	if not explored:
		# 连续深海蓝灰战略底板 + 层叠 2.5D 立体黑雾暗影云团（复刻最初接斜大地图的柔和战争迷雾！）
		draw_colored_polygon(pts, Color(0.062, 0.125, 0.215, 0.96))
		var grid_edge := Color("#fde047") if (is_hov and scout_mode) else (Color("#f87171") if is_hq else Color(0.14, 0.34, 0.56, 0.38))
		draw_polyline(closed, grid_edge, 2.2 if (is_hov and scout_mode) or is_hq else 1.0, true)

		# 确定性伪随机多圆叠影黑雾云团（视觉上自然连片起伏，绝非生硬黑砖块！）
		var seed_v := float(c * 19 + r * 37)
		var base_r := clampf(bb.size.x * 0.22, 10.0, 56.0)
		var puffs: Array[Vector2] = [
			Vector2(0.0, -base_r * 0.16),
			Vector2(-base_r * 0.65, base_r * 0.08),
			Vector2(base_r * 0.68, base_r * 0.05),
			Vector2(-base_r * 0.28, -base_r * 0.34),
			Vector2(base_r * 0.32, -base_r * 0.30)
		]
		for pi in puffs.size():
			var jx := sin(seed_v + float(pi) * 1.9) * base_r * 0.14
			var jy := cos(seed_v * 0.7 + float(pi) * 2.3) * base_r * 0.08
			var pc := center + puffs[pi] + Vector2(jx, jy)
			var rx := base_r * (0.92 if pi == 0 else 0.72)
			var ry := rx * 0.52
			var cloud := PackedVector2Array()
			for k in 16:
				var ang := float(k) * (TAU / 16.0)
				cloud.append(pc + Vector2(cos(ang) * rx, sin(ang) * ry))
			draw_colored_polygon(cloud, Color(0.08, 0.11, 0.16, 0.90))
			# 顶部微弱体积高光弧，增强 2.5D 立体云团厚度感
			var top_cloud := PackedVector2Array()
			for k in 14:
				var ang := float(k) * (TAU / 14.0)
				top_cloud.append(pc + Vector2(cos(ang) * rx * 0.82, sin(ang) * ry * 0.72 - ry * 0.22))
			draw_colored_polygon(top_cloud, Color(0.13, 0.17, 0.23, 0.86))

		var adj_exp := false
		for nb: String in WorldGrid.neighbors(sid):
			if bool(sectors.get(nb, {}).get("explored", false)):
				adj_exp = true
				break
		if is_hq and bb.size.x >= 68.0:
			var hqt := "★ 铁幕总司令部"
			var hw := font.get_string_size(hqt, HORIZONTAL_ALIGNMENT_LEFT, -1, 10).x + 12.0
			var hbox := Rect2(center + Vector2(-hw * 0.5, -8.0), Vector2(hw, 17.0))
			draw_rect(hbox, Color(0.26, 0.04, 0.07, 0.92))
			draw_rect(hbox, Color("#f87171"), false, 1.2)
			draw_string(font, hbox.position + Vector2(6.0, 12.5), hqt, HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color("#fecaca"))
		elif adj_exp and bb.size.x >= 84.0:
			var unk := "??? 未探索" if not scout_mode else "📡 扫图(%d⚡)" % WorldState.SCOUT_ENERGY_COST
			var uw := font.get_string_size(unk, HORIZONTAL_ALIGNMENT_LEFT, -1, 10).x + 10.0
			var ubox := Rect2(center + Vector2(-uw * 0.5, -8.0), Vector2(uw, 16.0))
			draw_rect(ubox, Color(0.04, 0.08, 0.14, 0.86))
			draw_rect(ubox, Color("#fde047") if scout_mode else Color(0.24, 0.42, 0.60, 0.65), false, 1.0)
			draw_string(font, ubox.position + Vector2(5.0, 12.0), unk, HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color("#fde047") if scout_mode else Color("#94a3b8"))
		return

	# 已探索斜视角战区：无缝紧密平铺原版红警高清实景地貌，仅以柔和科技细线区隔！
	var tex: Texture2D = preview_texture_for_sector(sid)
	if tex != null:
		var uvs := PackedVector2Array([Vector2(0.0, 0.0), Vector2(1.0, 0.0), Vector2(1.0, 1.0), Vector2(0.0, 1.0)])
		var tint := Color(0.95, 0.98, 1.0, 1.0) if visible_now else Color(0.62, 0.70, 0.80, 1.0)
		draw_polygon(pts, PackedColorArray([tint, tint, tint, tint]), uvs, tex)
	else:
		draw_colored_polygon(pts, _theater_fallback_color(str(row.theater)))

	# 轻微的战术深蓝气氛统一滤镜，让 108 块实景地貌浑然一体、线条和兵牌更加锐利突出！
	var tint_overlay := Color(0.04, 0.14, 0.24, 0.22) if (liberated and owner == "ally") else (Color(0.22, 0.05, 0.07, 0.18) if owner != "contested" else Color(0.20, 0.14, 0.04, 0.18))
	draw_colored_polygon(pts, tint_overlay)
	if not visible_now:
		draw_colored_polygon(pts, Color(0.02, 0.04, 0.09, 0.30))

	# 细锐无缝分区经纬线（选中/悬停轻亮，不破坏连续地图美感）
	var border_col := Color("#fde047") if is_sel else (Color(0.22, 0.74, 0.98, 0.45) if (liberated and owner == "ally") else (Color(0.98, 0.75, 0.14, 0.55) if owner == "contested" else Color(0.94, 0.30, 0.30, 0.48)))
	draw_polyline(closed, border_col, 2.4 if is_sel else (1.8 if is_hov else 1.0), true)
	# 生产覆盖圈可视化：位于己方基地/兵营/车厂覆盖范围内的战区在菱形内缘点亮淡青补给内框
	if covered_sector_ids.has(sid):
		var cpts := _sector_diamond_pts(c, r, TILE_PAD + 0.04, 0.0)
		var cclosed := PackedVector2Array([cpts[0], cpts[1], cpts[2], cpts[3], cpts[0]])
		var cpulse := 0.5 + 0.5 * sin(_time_sec * 3.0)
		draw_polyline(cclosed, Color(0.22, 0.85, 0.98, 0.42 + 0.16 * cpulse), 1.4, true)

## 在真 3D 不规则斜地图与公路网之上绘制精致战术节点铭牌、微缩红警图标、敌占红牌与未探索黑雾标牌（绝对零重叠！）
func _draw_sector_nodes_and_labels(sectors: Dictionary, font: Font, pulse: float) -> void:
	var view_rect := Rect2(Vector2.ZERO, size).grow(64.0)
	var hq_sid := WorldGrid.hq_sector_id()
	for row: Dictionary in _ordered_sectors:
		var sid := str(row.id)
		var sec: Dictionary = sectors.get(sid, {})
		var explored := bool(sec.get("explored", false))
		var center := sector_screen_pos(sid)
		var tile_center := sector_tile_screen_pos(sid)
		if not view_rect.has_point(center) and not view_rect.has_point(tile_center):
			continue

		if not explored:
			var is_hq := sid == hq_sid
			var adj_exp := false
			for nb: String in WorldGrid.neighbors(sid):
				if bool(sectors.get(nb, {}).get("explored", false)):
					adj_exp = true
					break
			if is_hq:
				var hqt := "★ 铁幕总司令部"
				var hw := font.get_string_size(hqt, HORIZONTAL_ALIGNMENT_LEFT, -1, 10).x + 12.0
				var hbox := Rect2(tile_center + Vector2(-hw * 0.5, 10.0), Vector2(hw, 17.0))
				draw_rect(hbox, Color(0.28, 0.05, 0.08, 0.92))
				draw_rect(hbox, Color("#f87171"), false, 1.2)
				draw_string(font, hbox.position + Vector2(6.0, 12.5), hqt, HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color("#fecaca"))
			elif adj_exp and cam_zoom >= 0.36:
				var is_hov := sid == hovered_sector_id
				var mc_unexp := WorldState.map_card_at(state, sid)
				var unk := "📡 扫图(%d⚡)" % WorldState.SCOUT_ENERGY_COST if scout_mode else "??? 未探索"
				if not scout_mode and not mc_unexp.is_empty():
					var mk := str(mc_unexp.get("kind", ""))
					unk = "⭐ 英雄信号" if mk == "hero_recruit" else ("✨ Buff牌" if mk == "buff_card" else "🃏 地图事件")
				var uw := font.get_string_size(unk, HORIZONTAL_ALIGNMENT_LEFT, -1, 10).x + 10.0
				var ubox := Rect2(tile_center + Vector2(-uw * 0.5, 8.0), Vector2(uw, 16.0))
				var ucol := Color("#fde047") if (scout_mode or str(mc_unexp.get("kind", "")) == "hero_recruit") else (Color("#c084fc") if str(mc_unexp.get("kind", "")) == "buff_card" else (Color("#38bdf8") if str(mc_unexp.get("kind", "")) == "event_card" else Color("#94a3b8")))
				draw_rect(ubox, Color(0.05, 0.09, 0.15, 0.90))
				draw_rect(ubox, ucol if (not mc_unexp.is_empty() or scout_mode or is_hov) else Color(0.24, 0.42, 0.60, 0.60), false, 1.3 if (not mc_unexp.is_empty() or (scout_mode and is_hov)) else 1.0)
				draw_string(font, ubox.position + Vector2(5.0, 12.0), unk, HORIZONTAL_ALIGNMENT_LEFT, -1, 10, ucol)
			continue

		var liberated := bool(sec.get("liberated", false))
		var owner := str(sec.get("owner", "enemy"))
		var is_sel := sid == selected_sector_id
		var is_hov := sid == hovered_sector_id
		var is_ally := liberated and owner == "ally"
		var is_cont := owner == "contested"
		var ncol := Color("#4ade80") if is_ally else (Color("#fbbf24") if is_cont else Color("#ef4444"))
		var sq_pts := _sector_square_pts(sid, 0.0)

		# 1) 紧贴独立 3D 方形地图预览块外缘的生产覆盖圈淡青微光框 & 悬停/选中精密四角取景标（100% 露出中央原版方形地图预览！）
		if covered_sector_ids.has(sid):
			var cpts := _sector_square_pts(sid, 0.34)
			if cpts.size() == 4:
				var cclosed := PackedVector2Array([cpts[0], cpts[1], cpts[2], cpts[3], cpts[0]])
				draw_polyline(cclosed, Color(0.22, 0.85, 0.98, 0.46 + 0.18 * pulse), 1.5, true)
		if is_sel or is_hov:
			var bpts := _sector_square_pts(sid, 0.36 if is_sel else 0.24)
			var bcol := Color("#fde047") if is_sel else Color(ncol.r, ncol.g, ncol.b, 0.88)
			_draw_square_corner_brackets(bpts, bcol, 0.22, 2.2 if is_sel else 1.5, 5.2 if is_sel else 0.0)

		# 1.5) 独立方形小地图格子内嵌己方核心资产标牌（MCV / 建造厂 / 兵营 / 战车厂 / 矿场 / 采矿车，远景退化为彩色微点！）
		_draw_sector_asset_badges(sid, sq_pts, font, pulse)

		if cam_zoom < 0.34 and not is_sel:
			continue

		# 2) 独立方形块底边外侧精炼单行铭牌（紧挂在独立方形预览块下方，绝不压盖地图预览！）
		var bot_mid := (sq_pts[2] + sq_pts[3]) * 0.5 if sq_pts.size() == 4 else (center + Vector2(0.0, 26.0))
		var top_mid := (sq_pts[0] + sq_pts[1]) * 0.5 if sq_pts.size() == 4 else (center + Vector2(0.0, -26.0))
		var tag := ""
		if is_ally:
			var syn := WorldState.sector_synergy_links(state, sid)
			tag = " 链+%d%%" % (syn * 10) if syn > 0 else (" 基地" if hot_sector_ids.has(sid) else " 通")
		elif is_cont:
			tag = " 激战"
		else:
			tag = " 敌军营" if str(row.mode) == "1v1" else " %s" % WorldGrid.mode_badge(str(row.mode))
		var nm := str(row.name) + tag
		var nw := font.get_string_size(nm, HORIZONTAL_ALIGNMENT_LEFT, -1, 11).x + 12.0
		var nrect := Rect2(Vector2(bot_mid.x - nw * 0.5, bot_mid.y + 5.0), Vector2(nw, 18.0))
		draw_rect(nrect, Color(0.04, 0.08, 0.14, 0.92))
		draw_rect(nrect, Color("#fde047") if is_sel else Color(ncol.r, ncol.g, ncol.b, 0.85), false, 1.4 if is_sel else 1.0)
		draw_string(font, nrect.position + Vector2(6.0, 13.0), nm, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color("#f8fafc") if is_ally or is_sel else Color("#fecaca"))

		# 2.5) 战区未领取地图卡牌角标（⭐英雄招募 / ✨战术Buff牌 / 🃏地图事件牌，挂底铭牌下方防遮挡地图预览！）
		var mc := WorldState.map_card_at(state, sid)
		if not mc.is_empty():
			var mk := str(mc.get("kind", ""))
			var mtxt := str(mc.get("title", "🃏 事件"))
			var mcol := Color("#fde047") if mk == "hero_recruit" else (Color("#c084fc") if mk == "buff_card" else Color("#38bdf8"))
			var mw := font.get_string_size(mtxt, HORIZONTAL_ALIGNMENT_LEFT, -1, 10).x + 12.0
			var mbox := Rect2(Vector2(bot_mid.x - mw * 0.5, nrect.end.y + 3.0), Vector2(mw, 16.0))
			draw_rect(mbox.grow(1.5), Color(mcol.r, mcol.g, mcol.b, 0.18 + 0.16 * pulse))
			draw_rect(mbox, Color(0.06, 0.05, 0.14, 0.95) if mk != "hero_recruit" else Color(0.20, 0.14, 0.02, 0.96))
			draw_rect(mbox, mcol, false, 1.3)
			draw_string(font, mbox.position + Vector2(6.0, 12.0), mtxt, HORIZONTAL_ALIGNMENT_LEFT, -1, 10, mcol)

		# 3) 敌占区紧凑赤红兵牌（置放于独立方形块顶边外侧；同格有我军编队时自动右移错开，绝不遮挡地图预览与我方兵牌！）
		if not liberated:
			var ep := maxi(1, int(sec.get("enemy_power_est", 10)))
			var is_mass := str(sec.get("ai_behavior", "")) == "massing"
			var etxt := ("🚨 敌×%d 集结" if is_mass else "敌×%d") % ep
			var ew := font.get_string_size(etxt, HORIZONTAL_ALIGNMENT_LEFT, -1, 10).x + 12.0
			var has_ally_here := not WorldState.armies_in_sector(state, sid).is_empty()
			var e_x := (top_mid.x + 22.0) if has_ally_here else (top_mid.x - ew * 0.5)
			var e_y := top_mid.y - 22.0
			var er := Rect2(Vector2(e_x, e_y), Vector2(ew, 17.0))
			draw_rect(er, Color(0.42, 0.06, 0.08, 0.94))
			draw_rect(er, Color("#fca5a5") if is_mass else Color("#ef4444"), false, 1.5 if is_mass else 1.1)
			draw_string(font, er.position + Vector2(6.0, 12.5), etxt, HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color("#fff1f2"))
		elif int(sec.get("pending_airdrop_mcvs", 0)) > 0:
			var mtxt := "✈ MCV×%d" % int(sec.get("pending_airdrop_mcvs", 0))
			var mw := font.get_string_size(mtxt, HORIZONTAL_ALIGNMENT_LEFT, -1, 10).x + 10.0
			var mr := Rect2(Vector2(top_mid.x - mw * 0.5, top_mid.y - 22.0), Vector2(mw, 16.0))
			draw_rect(mr, Color(0.28, 0.18, 0.02, 0.94))
			draw_rect(mr, Color("#fde047"), false, 1.2)
			draw_string(font, mr.position + Vector2(5.0, 12.0), mtxt, HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color("#fef08a"))

func _draw_iso_4x3_icons(c: int, r: int, lift: float, sec: Dictionary, font: Font, pulse: float) -> void:
	var span := 1.0 - 2.0 * TILE_PAD
	var off := Vector2(0.0, lift)
	var gcol := Color(0.75, 0.92, 1.0, 0.15)
	for i in range(1, WorldState.GRID_COLS):
		var fx := TILE_PAD + span * (float(i) / float(WorldState.GRID_COLS))
		var a := world_to_screen(grid_to_world(Vector2(float(c) + fx, float(r) + TILE_PAD))) + off
		var b := world_to_screen(grid_to_world(Vector2(float(c) + fx, float(r + 1) - TILE_PAD))) + off
		draw_line(a, b, gcol, 1.0)
	for j in range(1, WorldState.GRID_ROWS):
		var fy := TILE_PAD + span * (float(j) / float(WorldState.GRID_ROWS))
		var a := world_to_screen(grid_to_world(Vector2(float(c) + TILE_PAD, float(r) + fy))) + off
		var b := world_to_screen(grid_to_world(Vector2(float(c + 1) - TILE_PAD, float(r) + fy))) + off
		draw_line(a, b, gcol, 1.0)

	var is_sov := str(state.get("country", "")) == WorldGrid.FACTION_SOVIET
	var icons: Array = sec.get("macro_icons", [])
	var cell_seen: Dictionary = {}
	var sz := clampf(21.0 * cam_zoom, 14.0, 27.0)

	for ic: Dictionary in icons:
		var gx := clampi(int(ic.get("gx", 1)), 0, WorldState.GRID_COLS - 1)
		var gy := clampi(int(ic.get("gy", 1)), 0, WorldState.GRID_ROWS - 1)
		var ckey := "%d:%d" % [gx, gy]
		var slot := int(cell_seen.get(ckey, 0))
		cell_seen[ckey] = slot + 1
		var u := TILE_PAD + span * ((float(gx) + 0.5) / float(WorldState.GRID_COLS))
		var v := TILE_PAD + span * ((float(gy) + 0.5) / float(WorldState.GRID_ROWS))
		var foot := world_to_screen(grid_to_world(Vector2(float(c) + u, float(r) + v))) + off
		if slot == 1: foot += Vector2(10.0, -5.0)
		elif slot >= 2: foot += Vector2(-10.0, 5.0)

		var is_ally := str(ic.get("side", "ally")) == "ally"
		var kind := str(ic.get("kind", "tank"))
		var cnt := int(ic.get("count", 1))
		var is_mass := bool(ic.get("massing", false))
		var col := Color("#fde047") if kind == "mcv" else (Color("#38bdf8") if is_ally else Color("#ef4444"))

		draw_circle(foot, 3.0, Color(col.r, col.g, col.b, 0.55))
		if is_mass:
			draw_arc(foot, 11.0 + 4.0 * pulse, 0.0, TAU, 18, Color(1.0, 0.25, 0.25, 0.85), 1.8, true)
		var icon_center := foot + Vector2(0.0, -sz * 0.52)
		draw_line(foot, icon_center + Vector2(0.0, sz * 0.35), Color(col.r, col.g, col.b, 0.65), 1.4)

		var cid := _icon_cameo_id(kind, is_ally, is_sov)
		var tex := cameo_for(cid)
		var rect := Rect2(icon_center - Vector2(sz * 0.62, sz * 0.48), Vector2(sz * 1.24, sz * 0.96))
		draw_rect(rect.grow(1.5), Color(0.03, 0.08, 0.15, 0.92))
		if tex != null:
			draw_texture_rect(tex, rect, false)
		else:
			draw_rect(rect, Color(0.06, 0.16, 0.28, 0.94) if is_ally else Color(0.32, 0.06, 0.08, 0.94))
			var fallback_ch := "MCV" if kind == "mcv" else ("★" if kind == "base" else ("矿" if kind == "refinery" else "坦"))
			draw_string(font, rect.position + Vector2(3.0, rect.size.y - 3.0), fallback_ch, HORIZONTAL_ALIGNMENT_LEFT, -1, 9, Color("#fef08a"))
		draw_rect(rect, col, false, 2.0 if (kind == "mcv" or is_mass) else 1.5)

		if cnt > 1 or kind in ["tank", "infantry"]:
			var ctxt := str(mini(99, cnt))
			var badge := Rect2(Vector2(rect.end.x - 10.0, rect.position.y - 6.0), Vector2(16.0, 12.0))
			draw_rect(badge, Color(0.03, 0.07, 0.13, 0.96))
			draw_rect(badge, col, false, 1.0)
			draw_string(font, badge.position + Vector2(2.5, 9.5), ctxt, HORIZONTAL_ALIGNMENT_LEFT, -1, 9, Color("#ffffff"))

func _icon_cameo_id(kind: String, is_ally: bool, player_is_sov: bool) -> String:
	var sov := player_is_sov if is_ally else (not player_is_sov)
	match kind:
		"base": return "NACNST" if sov else "GACNST"
		"barracks": return "NAHAND" if sov else "GAPILE"
		"refinery": return "NAREFN" if sov else "GAREFN"
		"harvester": return "HARV" if sov else "CMIN"
		"defense": return "TESLA" if sov else "ATESLA"
		"factory": return "NAWEAP" if sov else "GAWEAP"
		"mcv": return "SMCV" if sov else "AMCV"
		"infantry": return "E2" if sov else "E1"
	return "HTNK" if sov else "MTNK"

## 在每个已探索独立方形小地图格子底缘内侧绘制己方资产微缩 Cameo 标牌（MCV / 建造 / 兵营 / 车厂 / 矿场 / 矿车）
func _draw_sector_asset_badges(sid: String, sq_pts: PackedVector2Array, font: Font, pulse: float) -> void:
	if sq_pts.size() != 4:
		return
	var assets := WorldState.sector_ally_assets(state, sid)
	if not bool(assets.get("has_any", false)):
		return

	var entries: Array[Dictionary] = []
	if int(assets.mcvs) > 0:
		entries.append({"kind": "mcv", "count": int(assets.mcvs), "tag": "MCV", "col": Color("#fde047")})
	if int(assets.const_yards) > 0:
		entries.append({"kind": "base", "count": int(assets.const_yards), "tag": "基", "col": Color("#fbbf24")})
	if int(assets.barracks) > 0:
		entries.append({"kind": "barracks", "count": int(assets.barracks), "tag": "兵", "col": Color("#38bdf8")})
	if int(assets.war_factories) > 0:
		entries.append({"kind": "factory", "count": int(assets.war_factories), "tag": "厂", "col": Color("#60a5fa")})
	if int(assets.refineries) > 0:
		entries.append({"kind": "refinery", "count": int(assets.refineries), "tag": "矿", "col": Color("#a3e635")})
	if int(assets.harvesters) > 0:
		entries.append({"kind": "harvester", "count": int(assets.harvesters), "tag": "车", "col": Color("#4ade80")})
	if entries.is_empty():
		return

	var bot_mid := (sq_pts[2] + sq_pts[3]) * 0.5
	var bot_edge_w := sq_pts[3].distance_to(sq_pts[2])
	var is_sov := str(state.get("country", "")) == WorldGrid.FACTION_SOVIET
	var marker_records: Array = []

	if bot_edge_w < 46.0:
		# 远景全景缩放：以紧凑高对比色块点亮格内资产（金=MCV / 琥珀=建造 / 青蓝=兵营车厂 / 翠绿=矿场矿车）
		var dot_sz := clampf(bot_edge_w * 0.14, 4.5, 6.5)
		var gap_d := 2.0
		var tot_w := float(entries.size()) * dot_sz + float(entries.size() - 1) * gap_d
		var dx0 := bot_mid.x - tot_w * 0.5
		var dy0 := bot_mid.y - dot_sz - 2.5
		for i in entries.size():
			var e: Dictionary = entries[i]
			var drect := Rect2(Vector2(dx0 + float(i) * (dot_sz + gap_d), dy0), Vector2(dot_sz, dot_sz))
			draw_rect(drect.grow(1.0), Color(0.02, 0.05, 0.10, 0.90))
			draw_rect(drect, e.col)
			marker_records.append({"kind": str(e.kind), "count": int(e.count), "tag": str(e.tag), "rect": drect})
		_sector_asset_markers[sid] = marker_records
		return

	var n := entries.size()
	var gap := 2.5
	var max_tray_w := maxf(40.0, bot_edge_w - 6.0)
	var icon_w := clampf((max_tray_w - gap * float(n - 1)) / float(n), 16.0, 26.0)
	var icon_h := clampf(icon_w * 0.80, 13.0, 21.0)
	var total_w := float(n) * icon_w + float(n - 1) * gap
	var x0 := bot_mid.x - total_w * 0.5
	var y0 := bot_mid.y - icon_h - 3.5

	var tray := Rect2(Vector2(x0 - 3.0, y0 - 2.5), Vector2(total_w + 6.0, icon_h + 5.0))
	draw_rect(tray, Color(0.02, 0.06, 0.12, 0.84))
	draw_rect(tray, Color(0.22, 0.74, 0.98, 0.42), false, 1.0)

	var label_fs := 8 if icon_w < 21.0 else 9
	for i in n:
		var e: Dictionary = entries[i]
		var kind := str(e.kind)
		var cnt := int(e.count)
		var tag := str(e.tag)
		var col: Color = e.col
		var irect := Rect2(Vector2(x0 + float(i) * (icon_w + gap), y0), Vector2(icon_w, icon_h))
		var cid := _icon_cameo_id(kind, true, is_sov)
		var tex := cameo_for(cid)

		if kind == "mcv":
			draw_rect(irect.grow(1.6), Color(col.r, col.g, col.b, 0.25 + 0.25 * pulse))
		if tex != null:
			draw_texture_rect(tex, irect, false)
		else:
			draw_rect(irect, Color(0.06, 0.14, 0.24, 0.96))
		draw_rect(irect, col, false, 1.6 if kind == "mcv" else 1.2)

		var badge_txt := tag
		if kind == "mcv":
			badge_txt = "MCV" if cnt == 1 else "M%d" % mini(9, cnt)
		elif cnt > 1 or kind in ["refinery", "harvester"]:
			badge_txt = "%s%d" % [tag, mini(99, cnt)]
		var bw := font.get_string_size(badge_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, label_fs).x
		var strip_h := float(label_fs) + 2.5
		var strip := Rect2(Vector2(irect.position.x, irect.end.y - strip_h), Vector2(irect.size.x, strip_h))
		draw_rect(strip, Color(0.02, 0.05, 0.10, 0.88))
		var tx := strip.position.x + maxf(1.0, (strip.size.x - bw) * 0.5)
		draw_string(font, Vector2(tx, strip.end.y - 1.5), badge_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, label_fs, col)
		marker_records.append({"kind": kind, "count": cnt, "tag": badge_txt, "rect": irect})

	_sector_asset_markers[sid] = marker_records

## 点击「基地/兵营/车厂覆盖范围」按钮后，在大地图上用清晰高亮白框标出全部覆盖战区、传导连线与跳数
func _draw_coverage_range_overlay(_sectors: Dictionary, font: Font, pulse: float) -> void:
	var ov_secs: Dictionary = coverage_overlay.get("sectors", {})
	if ov_secs.is_empty():
		return
	var view_rect := Rect2(Vector2.ZERO, size).grow(80.0)
	var max_hops := int(coverage_overlay.get("max_hops", 1))
	var label := str(coverage_overlay.get("label", "生产设施"))

	# 1) 覆盖范围内连通公路的淡白导引光带
	var drawn_edges: Dictionary = {}
	for sid_k in ov_secs.keys():
		var sid := str(sid_k)
		var d_a := int(ov_secs[sid])
		for nb: String in WorldGrid.neighbors(sid):
			if not ov_secs.has(nb):
				continue
			var d_b := int(ov_secs[nb])
			if absi(d_a - d_b) > 1:
				continue
			var ek := WorldGrid.road_key(sid, nb)
			if drawn_edges.has(ek):
				continue
			drawn_edges[ek] = true
			var pair := _road_edge_screen_pair(sid, nb, true, true)
			draw_line(pair[0], pair[1], Color(1.0, 1.0, 1.0, 0.22 + 0.10 * pulse), 7.0, true)
			draw_line(pair[0], pair[1], Color(1.0, 1.0, 1.0, 0.85), 2.2, true)

	# 2) 每个覆盖战区独立方形预览块外缘绘制清晰高亮白框 + 源/距N格徽标
	for sid_k in ov_secs.keys():
		var sid := str(sid_k)
		var hops := int(ov_secs[sid])
		var is_src := hops == 0
		var center := sector_tile_screen_pos(sid)
		if not view_rect.has_point(center):
			continue
		var wpts := _sector_square_pts(sid, 0.44 if is_src else 0.36)
		if wpts.size() != 4:
			continue
		var closed := PackedVector2Array([wpts[0], wpts[1], wpts[2], wpts[3], wpts[0]])
		# 半透明柔白内晕 + 外层发光白框 + 锐利纯白实线框
		draw_colored_polygon(wpts, Color(1.0, 1.0, 1.0, (0.14 if is_src else 0.08) + 0.04 * pulse))
		draw_polyline(closed, Color(1.0, 1.0, 1.0, 0.30 + 0.16 * pulse), 7.0 if is_src else 5.5, true)
		draw_polyline(closed, Color(1.0, 1.0, 1.0, 0.98 if is_src else 0.92), 2.6 if is_src else 2.1, true)
		if is_src:
			var inner_pts := _sector_square_pts(sid, 0.12)
			if inner_pts.size() == 4:
				_draw_square_corner_brackets(inner_pts, Color(1.0, 1.0, 1.0, 0.98), 0.24, 2.2, 4.5)

		if cam_zoom >= 0.38:
			var tag := "⬜ 源 · 覆%d格" % max_hops if is_src else "⬜ 距%d格" % hops
			var tw := font.get_string_size(tag, HORIZONTAL_ALIGNMENT_LEFT, -1, 10).x + 10.0
			var tl := wpts[0]
			var box := Rect2(tl + Vector2(2.0, 2.0), Vector2(tw, 16.0))
			draw_rect(box, Color(0.04, 0.08, 0.14, 0.92))
			draw_rect(box, Color(1.0, 1.0, 1.0, 0.96), false, 1.4)
			draw_string(font, box.position + Vector2(5.0, 12.0), tag, HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color("#ffffff"))

	# 3) 顶中轻量白框状态提示条
	var banner := "⬜ 正在显示「%s」覆盖范围（上限 %d 格 · 当前覆盖 %d 块已探战区 · 再点按钮或按 Esc 关闭）" % [label, max_hops, ov_secs.size()]
	var bw := font.get_string_size(banner, HORIZONTAL_ALIGNMENT_LEFT, -1, 11).x + 20.0
	var brect := Rect2(Vector2((size.x - bw) * 0.5, 58.0), Vector2(bw, 22.0))
	draw_rect(brect.grow(2.0), Color(1.0, 1.0, 1.0, 0.18 + 0.08 * pulse))
	draw_rect(brect, Color(0.03, 0.08, 0.15, 0.94))
	draw_rect(brect, Color(1.0, 1.0, 1.0, 0.96), false, 1.6)
	draw_string(font, brect.position + Vector2(10.0, 15.0), banner, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color("#ffffff"))

## 方案 A 四角精密光学取景框（贴合斜菱形四顶角，呈现纯粹科技指挥台气质！）
func _draw_selected_optical_brackets(sectors: Dictionary, pulse: float) -> void:
	if selected_sector_id.is_empty():
		return
	var sec: Dictionary = sectors.get(selected_sector_id, {})
	if not bool(sec.get("explored", false)):
		return
	var sdef := WorldGrid.sector(selected_sector_id)
	if sdef.is_empty():
		return
	var pts := _sector_diamond_pts(int(sdef.col), int(sdef.row), TILE_PAD * 0.40, 0.0)
	var bcol := Color("#4ade80").lerp(Color("#38bdf8"), 0.35 + 0.25 * pulse)
	var arm := 0.22
	for i in 4:
		var prev_p := pts[(i + 3) % 4]
		var cur_p := pts[i]
		var next_p := pts[(i + 1) % 4]
		var a := cur_p.lerp(prev_p, arm)
		var b := cur_p.lerp(next_p, arm)
		draw_polyline(PackedVector2Array([a, cur_p, b]), Color(bcol.r, bcol.g, bcol.b, 0.35), 6.0, true)
		draw_polyline(PackedVector2Array([a, cur_p, b]), bcol, 2.4, true)

## 复刻原版接斜地图的可达公路与呼吸靶环（彻底取消粗大橙/蓝菱形大框！清晰高亮公路 + 公路中点「跨N格行军 / 可进攻」小标牌！）
func _draw_reachable_sector_glow(_sectors: Dictionary, reachable: Dictionary, font: Font, pulse: float) -> void:
	if reachable.is_empty():
		return
	var view_rect := Rect2(Vector2.ZERO, size).grow(64.0)
	for sid in reachable.keys():
		var info: Dictionary = reachable[sid]
		var steps := int(info.get("steps", 1))
		var is_atk := bool(info.get("attack", false))
		var is_unexp := bool(info.get("unexplored", false))
		var is_hov := str(sid) == hovered_sector_id
		var gcol := Color("#fde047") if split_target_mode else (Color("#38bdf8") if is_unexp else (Color("#f87171") if is_atk else Color("#4ade80")))
		var p_dst := sector_screen_pos(str(sid))
		if not view_rect.has_point(p_dst):
			continue

		# 1) 独立方形预览块外缘精致四角 L 形科技发光角标（精准紧贴独立方形块，绝不铺满整格、绝不遮挡原版地图预览！）
		var sq_pts := _sector_square_pts(str(sid), 0.50 if is_hov else 0.36)
		if sq_pts.size() == 4:
			var bcol := Color(gcol.r, gcol.g, gcol.b, 0.94 if is_hov else (0.62 + 0.28 * pulse))
			_draw_square_corner_brackets(sq_pts, bcol, 0.26 if is_hov else 0.22, 2.3 if is_hov else 1.7, 5.4 if is_hov else 3.4)

		# 2) 沿可达路径画边到边弯曲高亮公路与公路中点迷你标签（起止于独立方块/迷雾外缘，不划破地图预览！）
		var path: Array = info.get("path", [])
		if path.size() >= 2:
			var prev_sid := str(path[-2])
			var prev_exp := bool(_sectors.get(prev_sid, {}).get("explored", true))
			var cpts := _road_curve_screen_pts(prev_sid, str(sid), prev_exp, not is_unexp, 0.0, 1.0, 8)
			if cpts.size() >= 2:
				draw_polyline(cpts, Color(gcol.r, gcol.g, gcol.b, 0.25 + 0.14 * pulse), 7.5, true)
				draw_polyline(cpts, gcol, 2.5, true)
				var mid := _road_point_screen(prev_sid, str(sid), prev_exp, not is_unexp, 0.54)
				var mid_next := _road_point_screen(prev_sid, str(sid), prev_exp, not is_unexp, 0.64)
				var dir := (mid_next - mid).normalized()
				if dir.length_squared() < 0.01:
					dir = (cpts[-1] - cpts[0]).normalized()
				var perp := Vector2(-dir.y, dir.x)
				var tip := mid + dir * 7.5
				draw_colored_polygon(PackedVector2Array([tip, mid - dir * 3.5 + perp * 4.5, mid - dir * 3.5 - perp * 4.5]), gcol)
				if cam_zoom >= 0.55 and (is_hov or steps == 1 or (steps == 2 and not is_unexp)):
					var tag := "可进攻" if (is_atk and not is_unexp) else ("跨%d格探索" % steps if is_unexp else ("跨%d格行军" % steps if steps >= 2 else "可行军"))
					var tw := font.get_string_size(tag, HORIZONTAL_ALIGNMENT_LEFT, -1, 10).x + 10.0
					var pill := Rect2(mid + Vector2(-tw * 0.5, -17.0), Vector2(tw, 15.0))
					draw_rect(pill, Color(0.28, 0.06, 0.08, 0.90) if (is_atk and not is_unexp) else Color(0.03, 0.09, 0.16, 0.90))
					draw_rect(pill, gcol, false, 1.0)
					draw_string(font, pill.position + Vector2(5.0, 11.5), tag, HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color("#fee2e2") if (is_atk and not is_unexp) else Color("#dcfce7"))

## 悬停至可达格时：绘制科技感发光多格道路 + 沿路定向流动能量光粒 + 跳点菱环（拖拽拉线与分流态交由可伸缩拉线统一渲染）
func _draw_tech_walk_path_preview(reachable: Dictionary, font: Font, pulse: float) -> void:
	if reachable.is_empty() or _drag_started or split_target_mode:
		return
	var target_sid := hovered_sector_id
	if target_sid.is_empty() or not reachable.has(target_sid):
		return
	var info: Dictionary = reachable[target_sid]
	var path: Array = info.get("path", [])
	if path.size() < 2:
		return
	var col := Color("#fde047") if split_target_mode else (Color("#f97316") if (bool(info.get("attack", false)) and not bool(info.get("unexplored", false))) else Color("#38bdf8"))
	var flow_t := fmod(_time_sec * 1.35, 1.0)

	var sectors: Dictionary = state.get("sectors", {})
	for i in range(path.size() - 1):
		var sa_id := str(path[i])
		var sb_id := str(path[i + 1])
		var ea := bool(sectors.get(sa_id, {}).get("explored", false))
		var eb := bool(sectors.get(sb_id, {}).get("explored", false))
		var cpts := _road_curve_screen_pts(sa_id, sb_id, ea, eb, 0.0, 1.0, 10)
		var pa := sector_screen_pos(sa_id)
		if cpts.size() >= 2:
			draw_polyline(cpts, Color(col.r, col.g, col.b, 0.28 + 0.12 * pulse), 12.0, true)
			draw_polyline(cpts, Color(col.r, col.g, col.b, 0.92), 4.0, true)
			draw_polyline(cpts, Color(1.0, 1.0, 1.0, 0.90), 1.5, true)
		# 每段 2 颗沿弯曲公路高速流动的科技发光能量光粒
		for k in 2:
			var t := fmod(flow_t + float(k) * 0.5, 1.0)
			var gp := _road_point_screen(sa_id, sb_id, ea, eb, t)
			draw_circle(gp, 5.2, Color(col.r, col.g, col.b, 0.85))
			draw_circle(gp, 2.5, Color.WHITE)
		# 途经跳点科技菱环
		if i > 0:
			var rr := 12.0 + 2.5 * pulse
			var rh := PackedVector2Array([pa + Vector2(0, -rr * 0.5), pa + Vector2(rr, 0), pa + Vector2(0, rr * 0.5), pa + Vector2(-rr, 0), pa + Vector2(0, -rr * 0.5)])
			draw_polyline(rh, Color("#e0f2fe"), 2.0, true)

	# 终点科技落点脉冲靶环与路径步数浮标（非拖拽态时也清晰展示右键直走提示！）
	var p_end := sector_screen_pos(target_sid)
	var rr2 := 20.0 + 6.0 * pulse
	var ring := PackedVector2Array()
	for i in 25:
		var a := float(i) * (TAU / 24.0)
		ring.append(p_end + Vector2(cos(a) * rr2, sin(a) * rr2 * 0.5))
	draw_polyline(ring, col, 2.5, true)
	if not _drag_started and not split_target_mode:
		var steps := int(info.get("steps", 1))
		var tip := "右键行军 · 消耗 %d 格" % steps
		var tw := font.get_string_size(tip, HORIZONTAL_ALIGNMENT_LEFT, -1, 11).x + 14.0
		var box := Rect2(p_end + Vector2(-tw * 0.5, 16.0), Vector2(tw, 20.0))
		draw_rect(box, Color(0.03, 0.08, 0.15, 0.94))
		draw_rect(box, col, false, 1.2)
		draw_string(font, box.position + Vector2(7.0, 14.0), tip, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color("#e0f2fe"))

## 超时空跃迁全图瞄准预览：高亮任意已探索战区时空坐标 + 电青蓝高频量子折射连线！
func _draw_chrono_target_preview(sectors: Dictionary, font: Font, pulse: float) -> void:
	var army := WorldState.find_army(state, selected_army_id)
	if army.is_empty():
		return
	var from_sid := str(army.get("sector_id", ""))
	var p_from := world_to_screen(grid_to_world(_army_visual_grid_pos(army)))
	var ccol := Color("#22d3ee")
	var view_rect := Rect2(Vector2.ZERO, size)

	for row: Dictionary in _ordered_sectors:
		var sid := str(row.id)
		if sid == from_sid:
			continue
		var sec: Dictionary = sectors.get(sid, {})
		if not bool(sec.get("explored", false)):
			continue
		var p_node := sector_screen_pos(sid)
		if not view_rect.has_point(p_node):
			continue
		var is_hov := sid == hovered_sector_id
		var csq := _sector_square_pts(sid, 0.52 if is_hov else 0.36)
		if csq.size() == 4:
			var col_c := Color(0.13, 0.83, 0.93, 0.95 if is_hov else (0.46 + 0.26 * pulse))
			_draw_square_corner_brackets(csq, col_c, 0.26 if is_hov else 0.22, 2.4 if is_hov else 1.7, 5.6 if is_hov else 3.4)

	if not hovered_sector_id.is_empty() and hovered_sector_id != from_sid:
		var hsec: Dictionary = sectors.get(hovered_sector_id, {})
		if bool(hsec.get("explored", false)):
			var p_to := sector_screen_pos(hovered_sector_id)
			var segs := 14
			var dir := p_to - p_from
			var perp := Vector2(-dir.y, dir.x).normalized() if dir.length() > 1.0 else Vector2.UP
			var bolt := PackedVector2Array()
			for i in range(segs + 1):
				var frac := float(i) / float(segs)
				var base_p := p_from.lerp(p_to, frac)
				var amp := sin(frac * PI) * 14.0
				var jit := sin(_time_sec * 34.0 + float(i) * 2.1) * amp
				bolt.append(base_p + perp * jit)
			draw_polyline(bolt, Color(0.13, 0.83, 0.93, 0.34), 11.0, true)
			draw_polyline(bolt, ccol, 3.2, true)
			draw_polyline(bolt, Color.WHITE, 1.4, true)
			for ring_c: Vector2 in [p_from, p_to]:
				var rr := 22.0 + 7.0 * pulse
				var ring := PackedVector2Array()
				for i in 25:
					var a := float(i) * (TAU / 24.0)
					ring.append(ring_c + Vector2(cos(a) * rr, sin(a) * rr * 0.5))
				draw_polyline(ring, ccol, 2.4, true)
			var tip := "🌀 点击超时空跃迁至「%s」(%d⚡ · 右键取消)" % [WorldGrid.sector_name(hovered_sector_id), WorldState.CHRONO_ENERGY_COST]
			var tw := font.get_string_size(tip, HORIZONTAL_ALIGNMENT_LEFT, -1, 11).x + 16.0
			var box := Rect2(p_to + Vector2(-tw * 0.5, -36.0), Vector2(tw, 22.0))
			draw_rect(box, Color(0.02, 0.10, 0.16, 0.95))
			draw_rect(box, ccol, false, 1.5)
			draw_string(font, box.position + Vector2(8.0, 15.0), tip, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color("#cffafe"))

func _draw_army_icon_badges(font: Font, pulse: float) -> void:
	var ally_col := HouseColor.player_color()
	var sec_slot: Dictionary = {}
	for army: Dictionary in state.get("armies", []):
		var units: Array = army.get("units", [])
		if units.is_empty():
			continue
		var aid := str(army.id)
		var asid := str(army.get("sector_id", WorldGrid.home_sector_id()))
		var idx_in_sec := int(sec_slot.get(asid, 0))
		sec_slot[asid] = idx_in_sec + 1

		var gpos := _army_visual_grid_pos(army)
		var sec_here: Dictionary = state.get("sectors", {}).get(asid, {})
		var has_enemy_here := not bool(sec_here.get("liberated", true))
		var base_shift_x := (-36.0 if (has_enemy_here and idx_in_sec == 0) else (float(idx_in_sec) * 82.0 - (41.0 if idx_in_sec > 0 else 0.0)))
		var vt := clampf(float(army.get("visual_t", 1.0)), 0.0, 1.0)
		var sp := world_to_screen(grid_to_world(gpos)) + Vector2(base_shift_x, -28.0)
		if vt >= 0.999 and bool(sec_here.get("explored", false)):
			var sq := _sector_square_pts(asid, 0.0)
			if sq.size() == 4:
				var top_mid := (sq[0] + sq[1]) * 0.5
				sp = Vector2(top_mid.x + base_shift_x, top_mid.y - 14.0)
		var is_sel := aid == selected_army_id
		if is_sel and not scout_mode and not chrono_mode:
			# 选中分队时改由正上方弹浮而起的「悬浮 Unit 图标 + 四方位闪烁拉线外框」接管主展示，避免重影
			continue
		var mv_left := int(army.get("moves_left", 0))
		var mv_max := maxi(1, int(army.get("moves_max", 2)))

		# 复刻原版精致青蓝/金边横向兵牌胶囊：[Cameo] 一装×10 ●●
		var lead_uid := WorldState.army_lead_unit_id(army)
		var ctex := cameo_for(lead_uid)
		var tag := "%s×%d" % [str(army.get("short", "主力")), units.size()]
		var tw := font.get_string_size(tag, HORIZONTAL_ALIGNMENT_LEFT, -1, 11).x
		var dots_w := float(mv_max) * 8.0 + 6.0
		var bw := 26.0 + tw + dots_w + 10.0
		var bh := 22.0
		var box := Rect2(sp - Vector2(bw * 0.5, bh * 0.5), Vector2(bw, bh))
		_army_hitboxes.append({"id": aid, "rect": box.grow(4.0)})

		if is_sel:
			draw_rect(box.grow(2.5), Color(1.0, 0.88, 0.28, 0.35 + 0.22 * pulse))
		draw_rect(box, Color(0.05, 0.22, 0.36, 0.95) if mv_left > 0 else Color(0.09, 0.13, 0.18, 0.92))
		draw_rect(box, Color("#fde047") if is_sel else (ally_col if mv_left > 0 else Color("#64748b")), false, 2.0 if is_sel else 1.4)

		var irec := Rect2(box.position + Vector2(3.0, 3.0), Vector2(20.0, 16.0))
		if ctex != null:
			draw_texture_rect(ctex, irec, false, Color.WHITE if mv_left > 0 else Color(0.60, 0.65, 0.72, 1.0))
		else:
			draw_rect(irec, Color("#0ea5e9") if mv_left > 0 else Color("#475569"))
		draw_string(font, box.position + Vector2(27.0, 15.0), tag, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color("#ffffff") if mv_left > 0 else Color("#94a3b8"))

		var dot_x0 := box.position.x + 27.0 + tw + 7.0
		for k in mv_max:
			var dot_p := Vector2(dot_x0 + float(k) * 8.0, box.position.y + bh * 0.5)
			var lit := k < mv_left
			draw_circle(dot_p, 2.8, Color("#4ade80") if lit else Color("#334155"))

## 方案 A 科技多格抛物线流光移动轨迹（移动 & 分流瞬间爆发！）
func _draw_move_trails(font: Font) -> void:
	for tr: Dictionary in _move_trails:
		var path: Array = tr.get("path", [str(tr.from), str(tr.to)])
		if path.size() < 2:
			continue
		var p := clampf(float(tr.t) / maxf(0.01, float(tr.dur)), 0.0, 1.0)
		var col: Color = tr.col
		var fade := 1.0 - p

		# 1) 沿真实走格路线的科技发光地面道床残影
		for s_i in range(path.size() - 1):
			var sa := sector_screen_pos(str(path[s_i]))
			var sb := sector_screen_pos(str(path[s_i + 1]))
			draw_line(sa, sb, Color(col.r, col.g, col.b, fade * 0.30), 11.0 * fade + 2.0, true)
			draw_line(sa, sb, Color(col.r, col.g, col.b, fade * 0.78), 3.4 * fade + 1.0, true)

		# 2) 方案 A 三层抛物线立体流光弧 + 白色流星光头 + 落点双层扩散冲击环
		var pa := sector_screen_pos(str(path[0]))
		var pb := sector_screen_pos(str(path[-1]))
		var lift := clampf(pa.distance_to(pb) * 0.25, 36.0, 110.0)
		var ctrl := (pa + pb) * 0.5 + Vector2(0.0, -lift)
		var pts := PackedVector2Array()
		for i in 23:
			pts.append(_quad_bezier(pa, ctrl, pb, float(i) / 22.0))
		draw_polyline(pts, Color(col.r, col.g, col.b, fade * 0.36), 12.0 * fade + 3.0, true)
		draw_polyline(pts, Color(col.r, col.g, col.b, fade * 0.90), 4.6 * fade + 1.5, true)
		draw_polyline(pts, Color(1.0, 1.0, 1.0, fade * 0.95), 2.0, true)
		var head := _quad_bezier(pa, ctrl, pb, minf(1.0, p * 1.35))
		draw_circle(head, 9.5 * fade + 3.0, Color(col.r, col.g, col.b, fade * 0.85))
		draw_circle(head, 4.5 * fade + 1.5, Color(1.0, 1.0, 1.0, fade * 0.98))
		for rk in 2:
			var r_p := clampf(p * 1.3 - float(rk) * 0.16, 0.0, 1.0)
			if r_p <= 0.0: continue
			var rr := lerpf(16.0, 62.0, r_p)
			var ring := PackedVector2Array()
			for i in 29:
				var a := float(i) * (TAU / 28.0)
				ring.append(pb + Vector2(cos(a) * rr, sin(a) * rr * 0.5))
			draw_polyline(ring, Color(col.r, col.g, col.b, (1.0 - r_p) * 0.92), 3.0 * (1.0 - r_p) + 1.0, true)
		var lbl := str(tr.get("label", ""))
		if not lbl.is_empty() and fade > 0.25:
			var lw := font.get_string_size(lbl, HORIZONTAL_ALIGNMENT_LEFT, -1, 11).x
			var lbox := Rect2(ctrl + Vector2(-lw * 0.5 - 8.0, -24.0), Vector2(lw + 16.0, 20.0))
			draw_rect(lbox, Color(0.025, 0.085, 0.15, fade * 0.92))
			draw_rect(lbox, Color(col.r, col.g, col.b, fade), false, 1.2)
			draw_string(font, lbox.position + Vector2(8.0, 14.0), lbl, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color(1.0, 1.0, 1.0, fade))

## 选中分队时弹性浮起的悬浮 Unit 图标卡片 + 外框四方位闪烁可拉线提示（北/南/西/东）
func _draw_selected_army_floating_unit(sectors: Dictionary, _reachable: Dictionary, font: Font, pulse: float) -> void:
	if selected_army_id.is_empty() or scout_mode or chrono_mode:
		return
	var army := WorldState.find_army(state, selected_army_id)
	if army.is_empty():
		return
	var units: Array = army.get("units", [])
	if units.is_empty():
		return

	var asid := str(army.get("sector_id", WorldGrid.home_sector_id()))
	var sdef := WorldGrid.sector(asid)
	var vt := clampf(float(army.get("visual_t", 1.0)), 0.0, 1.0)
	var ground_pos := sector_screen_pos(asid) if (vt >= 0.999 and not sdef.is_empty()) else world_to_screen(grid_to_world(_army_visual_grid_pos(army)))
	var mv_left := int(army.get("moves_left", 0))
	var mv_max := maxi(1, int(army.get("moves_max", 2)))
	var can_drag := mv_left > 0
	var is_dragging := (_drag_started and _dragging_army_id == selected_army_id) or split_target_mode

	# 1) 弹性上浮动画（切换选队时从地面弹浮升起 + 柔和悬停呼吸）
	var t := clampf(_sel_float_t, 0.0, 1.0)
	var c1 := 1.70158
	var c3 := c1 + 1.0
	var eased := 1.0 + c3 * pow(t - 1.0, 3.0) + c1 * pow(t - 1.0, 2.0)
	var bob := sin(_time_sec * 3.4) * 3.2
	var lift_px := lerpf(6.0, 44.0, eased) + bob
	var scale_f := lerpf(0.76, 1.04 if is_dragging else 1.0, clampf(eased, 0.0, 1.12))

	var lean := Vector2.ZERO
	if is_dragging:
		var dvec := _drag_cur_pos - (ground_pos - Vector2(0.0, lift_px))
		if dvec.length() > 8.0:
			lean = dvec.normalized() * minf(5.5, dvec.length() * 0.035)

	var float_center := ground_pos + Vector2(0.0, -lift_px) + lean
	var card_w := 70.0 * scale_f
	var card_h := 56.0 * scale_f
	var card_rect := Rect2(float_center - Vector2(card_w * 0.5, card_h * 0.5), Vector2(card_w, card_h))
	_selected_unit_float_rect = card_rect
	_army_hitboxes.append({"id": selected_army_id, "rect": card_rect.grow(5.0)})

	var blink := 0.45 + 0.55 * (0.5 + 0.5 * sin(_time_sec * 6.8))
	var theme_col := Color("#fde047") if split_target_mode else (Color("#38bdf8").lerp(Color("#fde047"), 0.45 * blink) if can_drag else Color("#64748b"))

	# 2) 地面投影全息底座环 + 梯形垂直悬浮光柱（清晰表现“从战区浮上来”）
	var base_r := 18.0 + 3.0 * pulse
	var base_ring := PackedVector2Array()
	for i in 25:
		var ang := float(i) * (TAU / 24.0)
		base_ring.append(ground_pos + Vector2(cos(ang) * base_r, sin(ang) * base_r * 0.46))
	draw_colored_polygon(base_ring, Color(theme_col.r, theme_col.g, theme_col.b, 0.14 + 0.08 * pulse))
	draw_polyline(base_ring, Color(theme_col.r, theme_col.g, theme_col.b, 0.70), 1.8, true)
	var beam := PackedVector2Array([
		Vector2(card_rect.position.x + 8.0, card_rect.end.y),
		Vector2(card_rect.end.x - 8.0, card_rect.end.y),
		ground_pos + Vector2(base_r * 0.55, 0.0),
		ground_pos + Vector2(-base_r * 0.55, 0.0)
	])
	draw_colored_polygon(beam, Color(theme_col.r, theme_col.g, theme_col.b, 0.14 + 0.08 * blink))

	# 3) 悬浮 Unit 卡片主体：深空投影背板 + 双层闪烁发光外框 + 四角光学取景角标
	draw_rect(card_rect.grow(4.5), Color(theme_col.r, theme_col.g, theme_col.b, (0.20 + 0.22 * blink) if can_drag else 0.12))
	draw_rect(card_rect, Color(0.032, 0.092, 0.172, 0.96))
	draw_rect(card_rect, Color(theme_col.r, theme_col.g, theme_col.b, 0.85 + 0.15 * blink), false, 2.2)

	var arm := 9.0 * scale_f
	var ccol := Color("#fef08a") if (split_target_mode or can_drag) else Color("#94a3b8")
	var p0 := card_rect.position
	var p1 := card_rect.end
	draw_polyline(PackedVector2Array([Vector2(p0.x, p0.y + arm), p0, Vector2(p0.x + arm, p0.y)]), ccol, 2.2, true)
	draw_polyline(PackedVector2Array([Vector2(p1.x - arm, p0.y), Vector2(p1.x, p0.y), Vector2(p1.x, p0.y + arm)]), ccol, 2.2, true)
	draw_polyline(PackedVector2Array([Vector2(p0.x, p1.y - arm), Vector2(p0.x, p1.y), Vector2(p0.x + arm, p1.y)]), ccol, 2.2, true)
	draw_polyline(PackedVector2Array([Vector2(p1.x - arm, p1.y), p1, Vector2(p1.x, p1.y - arm)]), ccol, 2.2, true)

	# 4) 正版红警主力 Unit Cameo 大图 + 右上角兵力数量标 + 底栏行动力光珠
	var lead_uid := WorldState.army_lead_unit_id(army)
	var ctex := cameo_for(lead_uid)
	var icon_rect := Rect2(card_rect.position + Vector2(4.0, 4.0), Vector2(card_rect.size.x - 8.0, card_rect.size.y - 19.0))
	if ctex != null:
		draw_texture_rect(ctex, icon_rect, false, Color.WHITE if can_drag else Color(0.62, 0.68, 0.75, 1.0))
	else:
		draw_rect(icon_rect, Color("#0ea5e9") if can_drag else Color("#475569"))
		draw_string(font, icon_rect.position + Vector2(8.0, icon_rect.size.y * 0.62), lead_uid, HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color.WHITE)
	draw_rect(icon_rect, Color(0.22, 0.74, 0.98, 0.45), false, 1.0)

	# 右上角兵力数量金标
	var cnt_txt := "×%d" % units.size()
	var cnt_w := font.get_string_size(cnt_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 10).x + 8.0
	var cnt_box := Rect2(Vector2(card_rect.end.x - cnt_w + 3.0, card_rect.position.y - 5.0), Vector2(cnt_w, 15.0))
	draw_rect(cnt_box, Color(0.04, 0.10, 0.18, 0.96))
	draw_rect(cnt_box, Color("#fde047") if can_drag else Color("#64748b"), false, 1.2)
	draw_string(font, cnt_box.position + Vector2(4.0, 11.0), cnt_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color("#fef08a") if can_drag else Color("#cbd5e1"))

	# 底条：分队简称 + 行动力光珠
	var short_nm := str(army.get("short", "主力"))
	draw_string(font, Vector2(card_rect.position.x + 5.0, card_rect.end.y - 4.0), short_nm, HORIZONTAL_ALIGNMENT_LEFT, -1, 9, Color("#e0f2fe") if can_drag else Color("#94a3b8"))
	var dots_span := float(mv_max - 1) * 7.0
	var dot_x0 := card_rect.end.x - 8.0 - dots_span
	var dot_y := card_rect.end.y - 7.5
	for k in mv_max:
		var lit := k < mv_left
		draw_circle(Vector2(dot_x0 + float(k) * 7.0, dot_y), 2.6, Color("#4ade80") if lit else Color("#334155"))

	# 5) 外框四方位（北/南/西/东）闪烁箭头与拉线手柄：直观提示“按住往四个方位拉线！”
	var c_col := int(sdef.get("col", -1))
	var c_row := int(sdef.get("row", -1))
	var drag_dir := (_drag_cur_pos - float_center).normalized() if (is_dragging and _drag_cur_pos.distance_to(float_center) > 6.0) else Vector2.ZERO
	var dirs := [
		{"dir": "N", "delta": Vector2i(0, -1), "vec": Vector2(0.0, -1.0)},
		{"dir": "S", "delta": Vector2i(0, 1),  "vec": Vector2(0.0, 1.0)},
		{"dir": "W", "delta": Vector2i(-1, 0), "vec": Vector2(-1.0, 0.0)},
		{"dir": "E", "delta": Vector2i(1, 0),  "vec": Vector2(1.0, 0.0)}
	]
	var best_dir := ""
	var best_dot := -2.0
	if is_dragging and drag_dir.length_squared() > 0.1:
		for d0: Dictionary in dirs:
			var dv: Vector2 = d0.vec
			var dp := drag_dir.dot(dv)
			if dp > best_dot:
				best_dot = dp
				best_dir = str(d0.dir)

	var push_anim := 5.0 + 4.5 * (0.5 + 0.5 * sin(_time_sec * 5.6))
	for di in dirs.size():
		var dinfo: Dictionary = dirs[di]
		var dname := str(dinfo.dir)
		var dgrid: Vector2i = dinfo.delta
		var dvec: Vector2 = dinfo.vec
		var perp := Vector2(-dvec.y, dvec.x)
		var nb := WorldGrid.sector_at(c_col + dgrid.x, c_row + dgrid.y) if c_col >= 0 else {}
		var nb_sid := str(nb.get("id", ""))
		var has_nb := not nb_sid.is_empty()
		var road_broken := has_nb and WorldGrid.is_road_broken(asid, nb_sid)
		var enabled := can_drag and has_nb and (not road_broken)
		var nb_sec: Dictionary = sectors.get(nb_sid, {}) if has_nb else {}
		var nb_exp := bool(nb_sec.get("explored", false))
		var nb_lib := bool(nb_sec.get("liberated", false))

		var hcol := Color("#ef4444") if road_broken else Color("#475569")
		if enabled:
			if split_target_mode:
				hcol = Color("#fde047")
			elif not nb_exp:
				hcol = Color("#38bdf8")
			elif not nb_lib:
				hcol = Color("#f87171")
			else:
				hcol = Color("#4ade80")

		var is_primary_drag_dir := is_dragging and dname == best_dir
		var dir_blink := 0.48 + 0.52 * (0.5 + 0.5 * sin(_time_sec * 6.8 + float(di) * 0.45))
		var edge_mid := float_center + Vector2(dvec.x * (card_w * 0.5 + 2.0), dvec.y * (card_h * 0.5 + 2.0))
		var out_shift := (push_anim + 3.5) if is_primary_drag_dir else (push_anim if enabled else 4.0)
		var tip := edge_mid + dvec * (out_shift + (11.5 if is_primary_drag_dir else 9.0))
		var base_c := edge_mid + dvec * out_shift
		var wing := 8.5 if is_primary_drag_dir else 6.8

		var alpha_m := 1.0 if is_primary_drag_dir else ((0.30 if is_dragging else (0.52 + 0.48 * dir_blink)) if enabled else (0.68 if road_broken else 0.24))
		# 外框边中点闪烁拉线锚点槽
		if enabled:
			var slot_a := edge_mid - perp * 7.5
			var slot_b := edge_mid + perp * 7.5
			draw_line(slot_a, slot_b, Color(hcol.r, hcol.g, hcol.b, 0.38 * alpha_m), 5.0, true)
			draw_line(slot_a, slot_b, Color(hcol.r, hcol.g, hcol.b, 0.92 * alpha_m), 2.0, true)

		var h_center := edge_mid + dvec * (out_shift + 4.5)
		if road_broken:
			# 断路/断桥方向显示醒目灰红「✕」截断提示，绝不误导玩家往断路直拉！
			draw_circle(h_center, 6.5, Color(0.16, 0.06, 0.07, 0.85))
			draw_arc(h_center, 6.5, 0.0, TAU, 16, Color(0.94, 0.38, 0.32, 0.80), 1.3, true)
			draw_line(h_center + Vector2(-3.2, -3.2), h_center + Vector2(3.2, 3.2), Color("#fca5a5"), 1.8, true)
			draw_line(h_center + Vector2(-3.2, 3.2), h_center + Vector2(3.2, -3.2), Color("#fca5a5"), 1.8, true)
		else:
			# 方向拉线外扩闪烁三角箭头（外柔光 + 实心亮色 + 白芯）
			var glow_tri := PackedVector2Array([
				tip + dvec * 2.8,
				base_c - dvec * 1.5 + perp * (wing + 2.8),
				base_c - dvec * 1.5 - perp * (wing + 2.8)
			])
			var main_tri := PackedVector2Array([tip, base_c + perp * wing, base_c - perp * wing])
			var core_tri := PackedVector2Array([
				base_c.lerp(tip, 0.80),
				base_c.lerp(tip, 0.18) + perp * (wing * 0.44),
				base_c.lerp(tip, 0.18) - perp * (wing * 0.44)
			])
			if enabled:
				draw_colored_polygon(glow_tri, Color(hcol.r, hcol.g, hcol.b, 0.34 * alpha_m))
			draw_colored_polygon(main_tri, Color(hcol.r, hcol.g, hcol.b, 0.94 * alpha_m))
			if enabled:
				draw_colored_polygon(core_tri, Color(1.0, 1.0, 1.0, 0.85 * alpha_m))

		var h_rect := Rect2(h_center - Vector2(13.0, 13.0), Vector2(26.0, 26.0))
		_selected_dir_handles.append({
			"dir": dname,
			"neighbor_sid": nb_sid,
			"broken": road_broken,
			"enabled": enabled,
			"rect": h_rect,
			"tip": tip,
			"color": hcol
		})
		if enabled:
			_army_hitboxes.append({"id": selected_army_id, "rect": h_rect})

	# 非拖拽态紧凑操作提示微标
	if not is_dragging and cam_zoom >= 0.48:
		var hint_t := "按住拖线 · %d格" % mv_left if can_drag else "本轮已行动完"
		var hw := font.get_string_size(hint_t, HORIZONTAL_ALIGNMENT_LEFT, -1, 9).x + 10.0
		var hbox := Rect2(Vector2(float_center.x - hw * 0.5, card_rect.position.y - 31.0), Vector2(hw, 15.0))
		draw_rect(hbox, Color(0.03, 0.08, 0.15, 0.88))
		draw_rect(hbox, Color(theme_col.r, theme_col.g, theme_col.b, 0.65 + 0.30 * blink), false, 1.0)
		draw_string(font, hbox.position + Vector2(5.0, 11.0), hint_t, HORIZONTAL_ALIGNMENT_LEFT, -1, 9, Color("#fef08a") if can_drag else Color("#94a3b8"))

## 可自由拉长/拉短的实时战术拉线（逐格动态增减路径 + 连续伸缩测距光点 + 超距红橙虚线警示 + 缩回起点取消）
func _draw_drag_flow_arc(reachable: Dictionary, font: Font, pulse: float) -> void:
	var active_aid := _dragging_army_id if _drag_started else (selected_army_id if split_target_mode else "")
	if active_aid.is_empty():
		return
	var army_d := WorldState.find_army(state, active_aid)
	if army_d.is_empty():
		return
	var start_sid := str(army_d.get("sector_id", ""))
	if split_target_mode and _drag_cur_pos == Vector2.ZERO:
		_drag_cur_pos = get_local_mouse_position()
	if _drag_path.is_empty() or _drag_path[0] != start_sid:
		_update_drag_path_to_pos(_drag_cur_pos, active_aid)

	var mv_left := int(army_d.get("moves_left", 0))
	var cur_p := _drag_cur_pos
	var first_aim := sector_screen_pos(_drag_path[1]) if _drag_path.size() >= 2 else cur_p
	var p_anchor := _float_edge_anchor(_selected_unit_float_rect, first_aim) if _selected_unit_float_rect.size.x > 1.0 else world_to_screen(grid_to_world(_army_visual_grid_pos(army_d)))

	# 缩回悬浮 Unit 图标外框内：显示柔和“缩回取消”提示，线完全缩回
	if _drag_path.size() <= 1 and not _drag_over_limit and _selected_unit_float_rect.size.x > 1.0 and _selected_unit_float_rect.grow(8.0).has_point(cur_p):
		var ctxt := "↩ 缩回起点取消"
		var cw := font.get_string_size(ctxt, HORIZONTAL_ALIGNMENT_LEFT, -1, 11).x + 14.0
		var cbox := Rect2(cur_p + Vector2(-cw * 0.5, -30.0), Vector2(cw, 20.0))
		draw_rect(cbox, Color(0.04, 0.09, 0.16, 0.94))
		draw_rect(cbox, Color("#94a3b8"), false, 1.2)
		draw_string(font, cbox.position + Vector2(7.0, 14.0), ctxt, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color("#e2e8f0"))
		return

	var target_sid := _drag_path[-1] if _drag_path.size() >= 2 else ""
	var target_info: Dictionary = reachable.get(target_sid, {}) if not target_sid.is_empty() else {}
	var is_atk := bool(target_info.get("attack", false)) and not bool(target_info.get("unexplored", false))
	var col := Color("#fde047") if split_target_mode else (Color("#f97316") if is_atk else Color("#38bdf8"))
	var flow_t := fmod(_time_sec * 1.65, 1.0)

	# 起点外框发光发射端口
	draw_circle(p_anchor, 6.5 + 1.5 * pulse, Color(col.r, col.g, col.b, 0.45))
	draw_circle(p_anchor, 3.2, Color.WHITE)

	# 1) 绘制已锁定的逐格走格能量导线（随拉长增加节点、随拉短回退缩短！）
	var tail_anchor := p_anchor
	for i in range(1, _drag_path.size()):
		var seg_a := tail_anchor
		var seg_b := sector_screen_pos(_drag_path[i])
		var seg_dir := seg_b - seg_a
		var seg_len := seg_dir.length()
		var seg_lift := clampf(seg_len * 0.14, 10.0, 42.0)
		var seg_ctrl := (seg_a + seg_b) * 0.5 + Vector2(0.0, -seg_lift)
		var seg_pts := PackedVector2Array()
		for k in 17:
			seg_pts.append(_quad_bezier(seg_a, seg_ctrl, seg_b, float(k) / 16.0))
		draw_polyline(seg_pts, Color(col.r, col.g, col.b, 0.30 + 0.10 * pulse), 11.5, true)
		draw_polyline(seg_pts, Color(col.r, col.g, col.b, 0.94), 4.0, true)
		draw_polyline(seg_pts, Color(1.0, 1.0, 1.0, 0.90), 1.6, true)

		# 沿线高速流动光粒
		for g_i in 2:
			var gt := fmod(flow_t + float(g_i) * 0.5, 1.0)
			var gp := _quad_bezier(seg_a, seg_ctrl, seg_b, gt)
			draw_circle(gp, 5.0, Color(col.r, col.g, col.b, 0.88))
			draw_circle(gp, 2.3, Color.WHITE)

		# 途经/落点步数节点圆标（1 / 2 / 3...）
		var is_last_node := (i == _drag_path.size() - 1)
		var nr := 13.0 if is_last_node else 10.5
		draw_circle(seg_b, nr + 3.0, Color(col.r, col.g, col.b, 0.28 + 0.14 * pulse))
		draw_circle(seg_b, nr, Color(0.03, 0.09, 0.16, 0.95))
		draw_arc(seg_b, nr, 0.0, TAU, 24, col, 2.2, true)
		var snum := str(i)
		var nw := font.get_string_size(snum, HORIZONTAL_ALIGNMENT_LEFT, -1, 11).x
		draw_string(font, seg_b + Vector2(-nw * 0.5, 4.0), snum, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color.WHITE)
		tail_anchor = seg_b

	# 2) 从当前末端连续延伸至实时光标的「可自由拉长拉短橡皮筋光束」
	var free_vec := cur_p - tail_anchor
	var free_len := free_vec.length()
	if free_len > 6.0:
		var free_dir := free_vec / free_len
		var free_perp := Vector2(-free_dir.y, free_dir.x)
		if _drag_over_limit:
			# 超出行动力上限：红橙闪烁警示虚线，提示往回拉短！
			var warn_col := Color("#ef4444").lerp(Color("#fb923c"), pulse)
			draw_dashed_line(tail_anchor, cur_p, Color(warn_col.r, warn_col.g, warn_col.b, 0.35), 9.0, 12.0)
			draw_dashed_line(tail_anchor, cur_p, warn_col, 3.0, 12.0)
			var rr_w := 14.0 + 4.0 * pulse
			draw_arc(cur_p, rr_w, 0.0, TAU, 24, warn_col, 2.2, true)
			draw_line(cur_p + Vector2(-5.5, -5.5), cur_p + Vector2(5.5, 5.5), warn_col, 2.2, true)
			draw_line(cur_p + Vector2(-5.5, 5.5), cur_p + Vector2(5.5, -5.5), warn_col, 2.2, true)
		else:
			var free_col := col if _drag_path.size() >= 2 else Color("#7dd3fc")
			var lift_f := clampf(free_len * 0.12, 4.0, 32.0)
			var ctrl_f := (tail_anchor + cur_p) * 0.5 + Vector2(0.0, -lift_f)
			var fpts := PackedVector2Array()
			for k in 17:
				fpts.append(_quad_bezier(tail_anchor, ctrl_f, cur_p, float(k) / 16.0))
			draw_polyline(fpts, Color(free_col.r, free_col.g, free_col.b, 0.28 + 0.12 * pulse), 9.5, true)
			draw_polyline(fpts, Color(free_col.r, free_col.g, free_col.b, 0.92), 3.4, true)
			draw_polyline(fpts, Color(1.0, 1.0, 1.0, 0.86), 1.4, true)

			# 动态测距刻度光点：随线条拉长自动增多、随拉短自动减少，直观强化可伸缩手感！
			var tick_cnt := clampi(int(floor(free_len / 26.0)), 1, 14)
			for tk in range(1, tick_cnt + 1):
				var tf := float(tk) / float(tick_cnt + 1)
				var tp := _quad_bezier(tail_anchor, ctrl_f, cur_p, tf)
				draw_circle(tp, 3.0, Color(free_col.r, free_col.g, free_col.b, 0.90))
				draw_circle(tp, 1.4, Color.WHITE)

			# 末端锐利方向箭头 + 呼吸准星环
			var end_tan := (cur_p - _quad_bezier(tail_anchor, ctrl_f, cur_p, 0.88)).normalized()
			if end_tan.length_squared() < 0.01:
				end_tan = free_dir
			var end_perp := Vector2(-end_tan.y, end_tan.x)
			var arr_tip := cur_p + end_tan * 4.0
			draw_colored_polygon(PackedVector2Array([
				arr_tip,
				arr_tip - end_tan * 13.0 + end_perp * 6.5,
				arr_tip - end_tan * 13.0 - end_perp * 6.5
			]), free_col)
			draw_arc(cur_p, 12.0 + 3.5 * pulse, 0.0, TAU, 24, Color(free_col.r, free_col.g, free_col.b, 0.85), 1.8, true)

	# 3) 光标旁实时状态浮标（步数 / 目标地名 / 拉短超距提示 / 缩回取消提示）
	var stxt := ""
	var scol := col
	if _drag_over_limit:
		stxt = "⚠ %s" % _drag_blocked_reason if not _drag_blocked_reason.is_empty() else "⚠ 超出行动力（上限 %d 格）· 往回拉短" % mv_left
		scol = Color("#f87171")
	elif _drag_path.size() >= 2:
		var steps := _drag_path.size() - 1
		var tname := WorldGrid.sector_name(target_sid)
		if split_target_mode:
			stxt = "✂ 分流出击「%s」· %d格（点击发射/右键取消）" % [tname, steps]
		elif is_atk:
			stxt = "⚔ 进攻「%s」· 消耗 %d/%d 格（可拉长/拉短）" % [tname, steps, mv_left]
		else:
			stxt = "⚡ 行军「%s」· 消耗 %d/%d 格（可拉长/拉短）" % [tname, steps, mv_left]
	else:
		stxt = "✂ 拖动选择分流目标格（右键取消）" if split_target_mode else "↔ 向四方位拉长至目标格 · 缩回起点取消"
		scol = Color("#fde047") if split_target_mode else Color("#7dd3fc")

	if not stxt.is_empty():
		var sw := font.get_string_size(stxt, HORIZONTAL_ALIGNMENT_LEFT, -1, 11).x
		var sb := Rect2(cur_p + Vector2(-sw * 0.5 - 8.0, -36.0), Vector2(sw + 16.0, 20.0))
		sb.position.x = clampf(sb.position.x, 8.0, maxf(8.0, size.x - sb.size.x - 8.0))
		sb.position.y = clampf(sb.position.y, 52.0, maxf(52.0, size.y - sb.size.y - 8.0))
		draw_rect(sb, Color(0.025, 0.085, 0.15, 0.95))
		draw_rect(sb, scol, false, 1.4)
		draw_string(font, sb.position + Vector2(8.0, 14.0), stxt, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color("#fecaca") if _drag_over_limit else (Color("#fef08a") if split_target_mode else Color("#e0f2fe")))

func _draw_optical_zoom_indicator(font: Font, pulse: float) -> void:
	var zoom_target := hovered_sector_id if _is_sector_enterable(hovered_sector_id) else selected_sector_id
	if cam_zoom < PRELOAD_ZOOM or not _is_sector_enterable(zoom_target):
		return
	var frac := clampf((cam_zoom - PRELOAD_ZOOM) / maxf(0.05, ENTER_ZOOM - PRELOAD_ZOOM), 0.0, 1.0)
	var zp := sector_screen_pos(zoom_target)
	var rad := lerpf(58.0, 42.0, frac)
	draw_arc(zp, rad, 0.0, TAU, 36, Color(0.22, 0.74, 0.98, 0.45), 3.0, true)
	draw_arc(zp, rad, -PI * 0.5, -PI * 0.5 + TAU * frac, 36, Color("#38bdf8").lerp(Color("#4ade80"), frac), 4.8, true)
	var pre_tag := " · 🔥热驻留零重载秒入" if hot_sector_ids.has(zoom_target) else (" · ⚡已预载" if _is_sector_preloaded(zoom_target) else " · 预载中...")
	var ztxt := "🔍 滚轮光学直推原图「%s」(%d%%)%s" % [WorldGrid.sector_name(zoom_target), int(round(frac * 100.0)), pre_tag]
	var zw := font.get_string_size(ztxt, HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x
	var zpill := Rect2(zp + Vector2(-zw * 0.5 - 12.0, -rad - 34.0), Vector2(zw + 24.0, 24.0))
	draw_rect(zpill, Color(0.03, 0.09, 0.15, 0.95))
	draw_rect(zpill, Color("#4ade80").lerp(Color("#fde047"), pulse * 0.3), false, 1.6)
	draw_string(font, zpill.position + Vector2(12.0, 16.5), ztxt, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color("#dcfce7"))

## 右上角 108 格全图战略雷达小地图（柔和渐隐融入全息沙盘 + 悬停丝滑渐显 + 资产微标 + 悬停格详情 + 一键跳镜！）
func _draw_world_radar_minimap(sectors: Dictionary, font: Font, pulse: float) -> void:
	if size.x < 460.0 or size.y < 300.0:
		_radar_rect = Rect2()
		return
	var rw := 224.0
	var rh := 154.0
	_radar_rect = Rect2(Vector2(size.x - rw - 12.0, 56.0), Vector2(rw, rh))
	var a := clampf(_radar_alpha, 0.35, 1.0)

	# 1) 多层边缘渐隐柔和外光晕（告别生硬贴块感！）
	for g_i in 4:
		var grow_px := float(4 - g_i) * 3.5
		var ga := (0.04 + float(g_i) * 0.03) * a
		draw_rect(_radar_rect.grow(grow_px), Color(0.08, 0.36, 0.62, ga))

	# 2) 14 段顶部青蓝微光 → 底部半透深空垂直平滑渐变底板
	var bands := 14
	var bh := _radar_rect.size.y / float(bands)
	for bi in bands:
		var frac := float(bi) / float(bands - 1)
		var b_top := Color(0.045, 0.145, 0.245, 0.78 * a)
		var b_bot := Color(0.012, 0.035, 0.072, 0.42 * a)
		var bcol := b_top.lerp(b_bot, frac)
		draw_rect(Rect2(Vector2(_radar_rect.position.x, _radar_rect.position.y + float(bi) * bh), Vector2(_radar_rect.size.x, bh + 0.6)), bcol)

	# 柔和淡框 + 科技四角 L 形微光角标
	draw_rect(_radar_rect, Color(0.22, 0.74, 0.98, 0.28 * a), false, 1.0)
	var arm := 12.0
	var corner_col := Color(0.35, 0.85, 1.0, (0.62 + 0.22 * pulse) * a)
	var r0 := _radar_rect.position
	var r1 := _radar_rect.end
	draw_polyline(PackedVector2Array([Vector2(r0.x, r0.y + arm), r0, Vector2(r0.x + arm, r0.y)]), corner_col, 1.8, true)
	draw_polyline(PackedVector2Array([Vector2(r1.x - arm, r0.y), Vector2(r1.x, r0.y), Vector2(r1.x, r0.y + arm)]), corner_col, 1.8, true)
	draw_polyline(PackedVector2Array([Vector2(r0.x, r1.y - arm), Vector2(r0.x, r1.y), Vector2(r0.x + arm, r1.y)]), corner_col, 1.8, true)
	draw_polyline(PackedVector2Array([Vector2(r1.x - arm, r1.y), r1, Vector2(r1.x, r1.y - arm)]), corner_col, 1.8, true)

	var title := "📡 108战区雷达 (%d/%d)" % [WorldState.explored_count(state), WorldGrid.TOTAL_SECTORS]
	draw_string(font, _radar_rect.position + Vector2(9.0, 15.0), title, HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color(0.56, 0.85, 1.0, 0.92 * a))

	var inner := _radar_inner_rect()
	draw_rect(inner, Color(0.010, 0.026, 0.052, 0.56 * a))
	var cw := inner.size.x / float(WorldGrid.COLS)
	var ch := inner.size.y / float(WorldGrid.ROWS)
	var hq_sid := WorldGrid.hq_sector_id()

	# 雷达底层淡灰连接路网（仅绘完好通路，断路自然留空）
	for road: Dictionary in WorldGrid.all_roads():
		if bool(road.get("broken", false)):
			continue
		var ra_s := WorldGrid.sector(str(road.a))
		var rb_s := WorldGrid.sector(str(road.b))
		if ra_s.is_empty() or rb_s.is_empty():
			continue
		var pa_r := inner.position + Vector2((float(int(ra_s.col)) + 0.5) * cw, (float(int(ra_s.row)) + 0.5) * ch)
		var pb_r := inner.position + Vector2((float(int(rb_s.col)) + 0.5) * cw, (float(int(rb_s.row)) + 0.5) * ch)
		draw_line(pa_r, pb_r, Color(0.42, 0.50, 0.60, 0.30 * a), 1.0)

	for row: Dictionary in WorldGrid.all_sectors():
		var sid := str(row.id)
		var sec: Dictionary = sectors.get(sid, {})
		var c := int(row.col)
		var r := int(row.row)
		var cell := Rect2(inner.position + Vector2(float(c) * cw + 1.0, float(r) * ch + 1.0), Vector2(maxf(2.0, cw - 2.0), maxf(2.0, ch - 2.0)))
		var exp := bool(sec.get("explored", false))
		var lib := bool(sec.get("liberated", false))
		var owner := str(sec.get("owner", "enemy"))
		var col := Color(0.06, 0.14, 0.24, 0.30 * a)
		if sid == hq_sid:
			col = Color(0.96, 0.62, 0.05, 0.90 * a) if not lib else Color(0.29, 0.87, 0.50, 0.90 * a)
		elif exp:
			if lib and owner == "ally":
				col = Color(0.10, 0.48, 0.72, 0.82 * a)
			elif owner == "contested":
				col = Color(0.98, 0.75, 0.14, 0.86 * a)
			else:
				col = Color(0.86, 0.18, 0.20, 0.82 * a)
		draw_rect(cell, col)

		# 格内己方资产定位微标（左上金菱=MCV · 右上琥珀/青块=建造/兵营/车厂 · 左下翠绿块=矿车/矿场）
		if exp:
			var assets := WorldState.sector_ally_assets(state, sid)
			if bool(assets.get("has_any", false)):
				var has_mcv := int(assets.mcvs) > 0
				var has_cy := int(assets.const_yards) > 0
				var has_build := has_cy or int(assets.barracks) > 0 or int(assets.war_factories) > 0
				var has_mining := int(assets.harvesters) > 0 or int(assets.refineries) > 0
				_radar_asset_cells[sid] = {
					"has_mcv": has_mcv,
					"has_build": has_build,
					"has_mining": has_mining,
					"assets": assets
				}
				if has_build:
					var bcol := Color(0.98, 0.57, 0.24, 0.98 * a) if has_cy else Color(0.22, 0.74, 0.98, 0.98 * a)
					var br := Rect2(Vector2(cell.end.x - 4.5, cell.position.y + 0.5), Vector2(4.0, 4.0))
					draw_rect(br.grow(0.6), Color(0.02, 0.05, 0.10, 0.85 * a))
					draw_rect(br, bcol)
				if has_mining:
					var mr := Rect2(Vector2(cell.position.x + 0.5, cell.end.y - 4.5), Vector2(4.0, 4.0))
					draw_rect(mr.grow(0.6), Color(0.02, 0.05, 0.10, 0.85 * a))
					draw_rect(mr, Color(0.29, 0.87, 0.50, 0.98 * a))
				if has_mcv:
					var mc := Vector2(cell.position.x + 3.2, cell.position.y + 3.2)
					var rad := 2.7 + 0.6 * pulse
					var dia := PackedVector2Array([
						mc + Vector2(0.0, -rad), mc + Vector2(rad, 0.0),
						mc + Vector2(0.0, rad), mc + Vector2(-rad, 0.0)
					])
					draw_colored_polygon(dia, Color(0.99, 0.88, 0.28, 0.98 * a))
					draw_polyline(PackedVector2Array([dia[0], dia[1], dia[2], dia[3], dia[0]]), Color(0.05, 0.05, 0.08, 0.90 * a), 0.9, true)

		if sid == selected_sector_id:
			draw_rect(cell, Color(1.0, 0.94, 0.54, 0.95 * a), false, 1.4)
		elif _radar_hovered and sid == _radar_hovered_sector_id:
			draw_rect(cell, Color(0.92, 0.98, 1.0, 0.95 * a), false, 1.3)
		var ov_secs: Dictionary = coverage_overlay.get("sectors", {})
		if not ov_secs.is_empty() and ov_secs.has(sid):
			var is_src := int(ov_secs[sid]) == 0
			draw_rect(cell.grow(0.4), Color(1.0, 1.0, 1.0, (0.98 if is_src else 0.88) * a), false, 1.8 if is_src else 1.3)

	# 我方编队脉冲白芯青点（偏右下/格心，避免遮挡左上 MCV / 右上建造 / 左下矿车微标）
	for ar: Dictionary in state.get("armies", []):
		if (ar.get("units", []) as Array).is_empty():
			continue
		var gp := _army_visual_grid_pos(ar)
		var rp := inner.position + Vector2((gp.x / float(WorldGrid.COLS)) * inner.size.x, (gp.y / float(WorldGrid.ROWS)) * inner.size.y)
		draw_circle(rp, 2.5 + 0.6 * pulse, Color(0.38, 0.92, 1.0, 0.95 * a))
		draw_circle(rp, 1.1, Color(1.0, 1.0, 1.0, 0.95 * a))

	# 当前 3D 透视视角中心白青准星框
	var cam_g := world_to_grid(cam_center)
	var cp := inner.position + Vector2(clampf(cam_g.x / float(WorldGrid.COLS), 0.0, 1.0) * inner.size.x, clampf(cam_g.y / float(WorldGrid.ROWS), 0.0, 1.0) * inner.size.y)
	var dist_ratio: float = clampf((float(stage_3d.cam_dist) if is_instance_valid(stage_3d) else 44.0) / Stage3DScript.MAX_CAM_DIST, 0.14, 1.0)
	var vw := clampf(inner.size.x * dist_ratio * 0.95, 20.0, inner.size.x)
	var vh := clampf(inner.size.y * dist_ratio * 0.90, 14.0, inner.size.y)
	var vrect := Rect2(cp - Vector2(vw * 0.5, vh * 0.5), Vector2(vw, vh)).intersection(inner)
	if vrect.size.x > 4.0 and vrect.size.y > 4.0:
		draw_rect(vrect, Color(0.90, 0.97, 1.0, 0.80 * a), false, 1.3)

	# 雷达底栏图例：一眼看懂 MCV / 建造兵营 / 矿车矿场 / 编队
	var ly := inner.end.y + 11.5
	var lx := inner.position.x + 2.0
	var mc_l := Vector2(lx + 3.0, ly - 3.0)
	draw_colored_polygon(PackedVector2Array([mc_l + Vector2(0, -3.2), mc_l + Vector2(3.2, 0), mc_l + Vector2(0, 3.2), mc_l + Vector2(-3.2, 0)]), Color(0.99, 0.88, 0.28, 0.95 * a))
	draw_string(font, Vector2(lx + 8.5, ly), "MCV", HORIZONTAL_ALIGNMENT_LEFT, -1, 9, Color(0.99, 0.94, 0.55, 0.92 * a))
	lx += 38.0
	draw_rect(Rect2(Vector2(lx, ly - 5.5), Vector2(5.0, 5.0)), Color(0.98, 0.57, 0.24, 0.95 * a))
	draw_string(font, Vector2(lx + 7.5, ly), "基/兵", HORIZONTAL_ALIGNMENT_LEFT, -1, 9, Color(0.98, 0.82, 0.60, 0.92 * a))
	lx += 42.0
	draw_rect(Rect2(Vector2(lx, ly - 5.5), Vector2(5.0, 5.0)), Color(0.29, 0.87, 0.50, 0.95 * a))
	draw_string(font, Vector2(lx + 7.5, ly), "矿/车", HORIZONTAL_ALIGNMENT_LEFT, -1, 9, Color(0.65, 0.96, 0.76, 0.92 * a))
	lx += 42.0
	draw_circle(Vector2(lx + 2.5, ly - 3.0), 2.5, Color(0.38, 0.92, 1.0, 0.95 * a))
	draw_string(font, Vector2(lx + 7.5, ly), "编队", HORIZONTAL_ALIGNMENT_LEFT, -1, 9, Color(0.75, 0.93, 1.0, 0.92 * a))

	# 悬停雷达某格时：在雷达下方浮出精确战区名与己方 MCV/建造/兵营/矿场/矿车 明细
	if _radar_hovered and not _radar_hovered_sector_id.is_empty():
		var hsec: Dictionary = sectors.get(_radar_hovered_sector_id, {})
		var hexp := bool(hsec.get("explored", false))
		var line1 := "未知黑幕战区"
		var line2 := ""
		if hexp:
			var hlib := bool(hsec.get("liberated", false))
			var hown := str(hsec.get("owner", "enemy"))
			var hst := "★已解放" if (hlib and hown == "ally") else ("⚔激战" if hown == "contested" else "敌占")
			line1 = "%s · %s" % [WorldGrid.sector_name(_radar_hovered_sector_id), hst]
			var atxt := WorldState.sector_assets_compact_text(state, _radar_hovered_sector_id)
			line2 = atxt if not atxt.is_empty() else "（暂无己方矿车/建筑/MCV）"
		var tw1 := font.get_string_size(line1, HORIZONTAL_ALIGNMENT_LEFT, -1, 10).x
		var tw2 := font.get_string_size(line2, HORIZONTAL_ALIGNMENT_LEFT, -1, 10).x if not line2.is_empty() else 0.0
		var bw := clampf(maxf(tw1, tw2) + 16.0, rw, 300.0)
		var bh_tip := 36.0 if not line2.is_empty() else 20.0
		var tx := clampf(_radar_rect.end.x - bw, 8.0, maxf(8.0, size.x - bw - 8.0))
		var tip_rect := Rect2(Vector2(tx, _radar_rect.end.y + 4.0), Vector2(bw, bh_tip))
		draw_rect(tip_rect, Color(0.025, 0.075, 0.14, 0.95))
		draw_rect(tip_rect, Color("#38bdf8"), false, 1.2)
		draw_string(font, tip_rect.position + Vector2(8.0, 13.5), line1, HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color("#e0f2fe"))
		if not line2.is_empty():
			draw_string(font, tip_rect.position + Vector2(8.0, 29.0), line2, HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color("#fde047") if "MCV" in line2 else Color("#86efac"))

func _draw_enemy_warnings(_sectors: Dictionary, font: Font, pulse: float) -> void:
	for w: Dictionary in state.get("enemy_warnings", []):
		var src_sid := str(w.get("from_sector", ""))
		var tgt_sid := str(w.get("target_sector", ""))
		var stage := str(w.get("stage", "preparing"))
		var from_shroud := bool(w.get("from_shroud", false))
		var src_row := WorldGrid.sector(src_sid)
		var tgt_row := WorldGrid.sector(tgt_sid)
		if src_row.is_empty() or tgt_row.is_empty():
			continue

		var p_src := sector_screen_pos(src_sid)
		var p_tgt := sector_screen_pos(tgt_sid)
		var mid := p_src.lerp(p_tgt, 0.54)

		if stage == "engaging":
			var er := clampf(28.0 * cam_zoom, 16.0, 34.0) + 6.0 * pulse
			var ering := PackedVector2Array()
			for i in 25:
				var a := float(i) * (TAU / 24.0)
				ering.append(p_tgt + Vector2(cos(a) * er, sin(a) * er * 0.56))
			draw_polyline(ering, Color(1.0, 0.22, 0.22, 0.65 + 0.35 * pulse), 3.8, true)
			var etxt := "🔥 敌军突袭中！放大迎击"
			var ew := font.get_string_size(etxt, HORIZONTAL_ALIGNMENT_LEFT, -1, 11).x
			var epill := Rect2(p_tgt + Vector2(-ew * 0.5 - 8.0, -48.0), Vector2(ew + 16.0, 20.0))
			draw_rect(epill, Color(0.55, 0.06, 0.08, 0.96))
			draw_rect(epill, Color("#fca5a5"), false, 1.5)
			draw_string(font, epill.position + Vector2(8.0, 14.0), etxt, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color("#fff1f2"))
			continue

		var dir := (p_tgt - p_src).normalized()
		var arr_start := mid - dir * (22.0 * cam_zoom)
		var arr_end := mid + dir * (30.0 * cam_zoom)
		draw_line(arr_start, arr_end, Color(1.0, 0.26, 0.26, 0.80 + 0.20 * pulse), 3.4, true)
		var perp := Vector2(-dir.y, dir.x)
		draw_colored_polygon(PackedVector2Array([arr_end, arr_end - dir * 11.0 + perp * 6.5, arr_end - dir * 11.0 - perp * 6.5]), Color("#ff4d4d"))

		var rr := 14.0 + 18.0 * pulse
		var ring := PackedVector2Array()
		for i in 25:
			var a := float(i) * (TAU / 24.0)
			ring.append(mid + Vector2(cos(a) * rr, sin(a) * rr * 0.5))
		draw_polyline(ring, Color(1.0, 0.25, 0.25, 0.88 * (1.0 - pulse * 0.55)), 2.2, true)
		var wtxt := "🚨 黑幕敌袭(下回合)" if from_shroud else "⚠ 敌军下回合突袭"
		var ww := font.get_string_size(wtxt, HORIZONTAL_ALIGNMENT_LEFT, -1, 11).x
		var wp := Rect2(mid + Vector2(-ww * 0.5 - 8.0, -30.0), Vector2(ww + 16.0, 20.0))
		draw_rect(wp, Color(0.38, 0.05, 0.07, 0.94))
		draw_rect(wp, Color("#f87171"), false, 1.4)
		draw_string(font, wp.position + Vector2(8.0, 14.0), wtxt, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color("#fee2e2"))

func _draw_airdrop_fx(font: Font) -> void:
	for fx: Dictionary in state.get("airdrop_fx", []):
		var sid := str(fx.get("sector_id", ""))
		var row := WorldGrid.sector(sid)
		if row.is_empty():
			continue
		var dur := maxf(0.1, float(fx.get("dur", 2.2)))
		var frac := clampf(float(fx.get("t", 0.0)) / dur, 0.0, 1.0)
		var center := sector_screen_pos(sid)
		var rr := 14.0 + 52.0 * frac
		var ring := PackedVector2Array()
		for i in 29:
			var a := float(i) * (TAU / 28.0)
			ring.append(center + Vector2(cos(a) * rr, sin(a) * rr * 0.5))
		draw_polyline(ring, Color(1.0, 0.86, 0.25, 1.0 - frac), 3.0, true)
		var plane_p := center + Vector2(lerpf(-120.0, 120.0, frac), lerpf(-70.0, 45.0, frac))
		draw_string(font, plane_p, "✈", HORIZONTAL_ALIGNMENT_LEFT, -1, 18, Color("#fef08a"))
		var lbl := str(fx.get("label", "✈ 空降 MCV!"))
		var lw := font.get_string_size(lbl, HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x
		draw_string(font, center + Vector2(-lw * 0.5, -18.0 - 26.0 * frac), lbl, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color(1.0, 0.94, 0.55, 1.0 - frac * 0.6))

func _draw_dashed_curve(pts: PackedVector2Array, col: Color, width: float, dash_len: float = 7.0) -> void:
	for i in range(pts.size() - 1):
		draw_dashed_line(pts[i], pts[i + 1], col, width, dash_len)

func _draw_broken_stub_cap(tip: Vector2, prev: Vector2, cap_col: Color, half_w: float) -> void:
	var dir := (tip - prev).normalized()
	if dir.length_squared() < 0.01:
		return
	var perp := Vector2(-dir.y, dir.x)
	# 锯齿状断口折线（模拟桥梁/路面断裂塌方茬口）
	var jag := PackedVector2Array([
		tip + perp * half_w - dir * 1.4,
		tip + perp * (half_w * 0.35) + dir * 2.2,
		tip - perp * (half_w * 0.25) - dir * 1.6,
		tip - perp * half_w + dir * 1.4
	])
	draw_polyline(jag, cap_col, 2.0, true)

func _draw_sector_links(sectors: Dictionary, font: Font, pulse: float) -> void:
	var line_w := clampf(3.2 * cam_zoom, 1.8, 4.4)
	var glow_w := clampf(8.5 * cam_zoom, 3.4, 11.0)
	var flow_t := fmod(_pulse * 0.30, 1.0)
	var view_rect := Rect2(Vector2.ZERO, size).grow(36.0)

	for road: Dictionary in WorldGrid.all_roads():
		var sid_a := str(road.a)
		var sid_b := str(road.b)
		var sec_a: Dictionary = sectors.get(sid_a, {})
		var sec_b: Dictionary = sectors.get(sid_b, {})
		var exp_a := bool(sec_a.get("explored", false))
		var exp_b := bool(sec_b.get("explored", false))
		var lib_a := bool(sec_a.get("liberated", false))
		var lib_b := bool(sec_b.get("liberated", false))
		var is_broken := bool(road.get("broken", false))
		var is_bridge := str(road.get("kind", "road")) == "bridge"

		var pa_end := _road_point_screen(sid_a, sid_b, exp_a, exp_b, 0.0)
		var pb_end := _road_point_screen(sid_a, sid_b, exp_a, exp_b, 1.0)
		if pa_end.x < -5000.0 or pb_end.x < -5000.0:
			continue
		if not view_rect.intersects(Rect2(pa_end, pb_end - pa_end).abs().grow(32.0)):
			continue

		var any_exp := exp_a or exp_b
		var touches_focus := (sid_a == selected_sector_id or sid_b == selected_sector_id or sid_a == hovered_sector_id or sid_b == hovered_sector_id)

		# 1) 断路 / 断桥：两侧仅绘制截断残路，中段明显留空并标锯齿断口与「✕」提示（未探索呈灰色断路，已探临近高亮红橙断口！）
		if is_broken:
			var stub_a := _road_curve_screen_pts(sid_a, sid_b, exp_a, exp_b, 0.0, 0.30, 4)
			var stub_b := _road_curve_screen_pts(sid_a, sid_b, exp_a, exp_b, 0.70, 1.0, 4)
			var bed_col := Color(0.04, 0.07, 0.12, 0.56)
			var stub_col := Color(0.50, 0.54, 0.60, 0.80) if any_exp else Color(0.46, 0.50, 0.56, 0.62)
			var cap_col := Color("#f97316") if (any_exp or touches_focus) else Color(0.64, 0.68, 0.74, 0.70)
			var stub_w := maxf(1.8, line_w * 0.84)
			if stub_a.size() >= 2:
				draw_polyline(stub_a, bed_col, stub_w + 2.4, true)
				draw_polyline(stub_a, stub_col, stub_w, true)
				_draw_broken_stub_cap(stub_a[-1], stub_a[-2], cap_col, clampf(5.5 * cam_zoom, 3.2, 6.5))
			if stub_b.size() >= 2:
				draw_polyline(stub_b, bed_col, stub_w + 2.4, true)
				draw_polyline(stub_b, stub_col, stub_w, true)
				_draw_broken_stub_cap(stub_b[0], stub_b[1], cap_col, clampf(5.5 * cam_zoom, 3.2, 6.5))

			var gap_mid := _road_point_screen(sid_a, sid_b, exp_a, exp_b, 0.50)
			var xr := clampf(4.6 * cam_zoom, 2.8, 5.8)
			if any_exp or touches_focus:
				draw_circle(gap_mid, xr + 2.6, Color(0.24, 0.06, 0.05, 0.82))
				draw_line(gap_mid + Vector2(-xr, -xr), gap_mid + Vector2(xr, xr), Color("#fb923c"), 2.0, true)
				draw_line(gap_mid + Vector2(-xr, xr), gap_mid + Vector2(xr, -xr), Color("#fb923c"), 2.0, true)
				if cam_zoom >= 0.44 or touches_focus:
					var btxt := "✕ 断桥" if is_bridge else "✕ 断路"
					var bw := font.get_string_size(btxt, HORIZONTAL_ALIGNMENT_LEFT, -1, 9).x + 8.0
					var bbox := Rect2(gap_mid + Vector2(-bw * 0.5, -xr - 15.0), Vector2(bw, 14.0))
					draw_rect(bbox, Color(0.24, 0.06, 0.06, 0.90))
					draw_rect(bbox, Color("#f97316"), false, 1.0)
					draw_string(font, bbox.position + Vector2(4.0, 10.5), btxt, HORIZONTAL_ALIGNMENT_LEFT, -1, 9, Color("#fed7aa"))
			else:
				# 未探索断路：低调灰色断口 × 提示，一眼看出路可能不通/是断的！
				draw_line(gap_mid + Vector2(-xr, -xr), gap_mid + Vector2(xr, xr), Color(0.64, 0.69, 0.76, 0.60), 1.5, true)
				draw_line(gap_mid + Vector2(-xr, xr), gap_mid + Vector2(xr, -xr), Color(0.64, 0.69, 0.76, 0.60), 1.5, true)
			continue

		# 2) 全未探索完好连接路：清晰灰色连接路提示（双端迷雾云团边缘自然衔接！）
		var curve_pts := _road_curve_screen_pts(sid_a, sid_b, exp_a, exp_b, 0.0, 1.0, 8)
		if curve_pts.size() < 2:
			continue

		if not exp_a and not exp_b:
			var gray_w := maxf(1.8, line_w * 0.85)
			draw_polyline(curve_pts, Color(0.04, 0.08, 0.13, 0.62), gray_w + 2.6, true)
			draw_polyline(curve_pts, Color(0.54, 0.60, 0.68, 0.76), gray_w, true)
			_draw_dashed_curve(curve_pts, Color(0.76, 0.81, 0.87, 0.42), maxf(1.0, gray_w * 0.42), 7.0)
			if is_bridge:
				var bm0 := _road_point_screen(sid_a, sid_b, exp_a, exp_b, 0.40)
				var bm1 := _road_point_screen(sid_a, sid_b, exp_a, exp_b, 0.60)
				var bdir := (bm1 - bm0).normalized()
				var bperp := Vector2(-bdir.y, bdir.x) * clampf(4.2 * cam_zoom, 2.4, 5.2)
				draw_line(bm0 + bperp, bm1 + bperp, Color(0.72, 0.77, 0.84, 0.72), 1.3, true)
				draw_line(bm0 - bperp, bm1 - bperp, Color(0.72, 0.77, 0.84, 0.72), 1.3, true)
			continue

		# 3) 前沿半探索连接路（一端已探索、一端未探索）：已探侧微蓝青，渐入未探索侧的灰色虚线！
		if not exp_a or not exp_b:
			var fw := maxf(2.0, line_w * 0.90)
			draw_polyline(curve_pts, Color(0.04, 0.08, 0.14, 0.64), fw + 2.6, true)
			var half_a := _road_curve_screen_pts(sid_a, sid_b, exp_a, exp_b, 0.0, 0.50, 4)
			var half_b := _road_curve_screen_pts(sid_a, sid_b, exp_a, exp_b, 0.50, 1.0, 4)
			var col_exp := Color(0.40, 0.74, 0.92, 0.84 + 0.10 * pulse)
			var col_unexp := Color(0.58, 0.64, 0.72, 0.78)
			draw_polyline(half_a, col_exp if exp_a else col_unexp, fw, true)
			draw_polyline(half_b, col_exp if exp_b else col_unexp, fw, true)
			_draw_dashed_curve(half_b if exp_a else half_a, Color(0.80, 0.86, 0.92, 0.55), maxf(1.1, fw * 0.45), 6.5)
			continue

		# 4) 双端已探索完好连接路：翠绿己方补给线 / 赤红前线进攻道 / 暗红敌后补给线
		var both_ally := lib_a and lib_b and str(sec_a.get("owner", "")) == "ally" and str(sec_b.get("owner", "")) == "ally"
		var frontline := (lib_a != lib_b) or str(sec_a.get("owner", "")) == "contested" or str(sec_b.get("owner", "")) == "contested"
		var col := Color("#4ade80") if both_ally else (Color("#f87171") if frontline else Color("#9e525c"))
		draw_polyline(curve_pts, Color(col.r, col.g, col.b, 0.24 + 0.10 * pulse), glow_w, true)
		draw_polyline(curve_pts, Color(col.r, col.g, col.b, 0.92), line_w, true)
		if is_bridge:
			var bm0 := _road_point_screen(sid_a, sid_b, exp_a, exp_b, 0.40)
			var bm1 := _road_point_screen(sid_a, sid_b, exp_a, exp_b, 0.60)
			var bdir := (bm1 - bm0).normalized()
			var bperp := Vector2(-bdir.y, bdir.x) * clampf(4.6 * cam_zoom, 2.8, 5.8)
			draw_line(bm0 + bperp, bm1 + bperp, Color(col.r, col.g, col.b, 0.85), 1.6, true)
			draw_line(bm0 - bperp, bm1 - bperp, Color(col.r, col.g, col.b, 0.85), 1.6, true)
		if both_ally:
			var dot_p := _road_point_screen(sid_a, sid_b, exp_a, exp_b, flow_t)
			draw_circle(dot_p, clampf(3.6 * cam_zoom, 2.0, 4.6), Color("#bbf7d0"))
		elif frontline:
			var t_mid := 0.52 if lib_a else 0.48
			var t_nxt := 0.62 if lib_a else 0.38
			var mid := _road_point_screen(sid_a, sid_b, exp_a, exp_b, t_mid)
			var nxt := _road_point_screen(sid_a, sid_b, exp_a, exp_b, t_nxt)
			var dir := (nxt - mid).normalized()
			if dir.length_squared() < 0.01:
				dir = (pb_end - pa_end).normalized() if lib_a else (pa_end - pb_end).normalized()
			var perp := Vector2(-dir.y, dir.x)
			var tip := mid + dir * clampf(8.5 * cam_zoom, 5.0, 10.0)
			draw_colored_polygon(PackedVector2Array([tip, mid - dir * 4.0 + perp * 5.0, mid - dir * 4.0 - perp * 5.0]), Color("#fca5a5"))
			if cam_zoom >= 0.72 and (sid_a == selected_sector_id or sid_b == selected_sector_id):
				var atxt := "可进攻"
				var aw := font.get_string_size(atxt, HORIZONTAL_ALIGNMENT_LEFT, -1, 10).x + 8.0
				var abox := Rect2(mid + Vector2(-aw * 0.5, -18.0), Vector2(aw, 15.0))
				draw_rect(abox, Color(0.40, 0.06, 0.08, 0.92))
				draw_rect(abox, Color("#f87171"), false, 1.0)
				draw_string(font, abox.position + Vector2(4.0, 11.5), atxt, HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color("#fee2e2"))

func _draw_cinema_fx(font: Font) -> void:
	for fx: Dictionary in _orbital_fxs:
		var sid := str(fx.sector_id)
		var p := clampf(float(fx.t) / maxf(0.1, float(fx.dur)), 0.0, 1.0)
		var fade := 1.0 - p
		var c := sector_screen_pos(sid)
		var top := Vector2(c.x, -40.0)
		var w_mult := 1.0 - smoothstep(0.15, 0.92, p)
		if w_mult > 0.02:
			draw_line(top, c, Color(1.0, 0.32, 0.12, 0.36 * w_mult), 54.0 * w_mult, true)
			draw_line(top, c, Color(1.0, 0.80, 0.28, 0.85 * w_mult), 22.0 * w_mult, true)
			draw_line(top, c, Color(1.0, 1.0, 1.0, 0.98 * w_mult), 8.0 * w_mult, true)
			draw_circle(c, 28.0 * w_mult, Color(1.0, 0.96, 0.82, 0.90 * w_mult))
		for k in 2:
			var r_frac := clampf(p * 1.4 - float(k) * 0.18, 0.0, 1.0)
			if r_frac <= 0.0: continue
			var rr := lerpf(16.0, 118.0, r_frac)
			var ring := PackedVector2Array()
			for i in 33:
				var a := float(i) * (TAU / 32.0)
				ring.append(c + Vector2(cos(a) * rr, sin(a) * rr * 0.5))
			draw_polyline(ring, Color(1.0, 0.45, 0.18, (1.0 - r_frac) * 0.95), 4.2 * (1.0 - r_frac) + 1.0, true)
		var otxt := "☄ 轨道离子轰炸命中！敌防削弱至 55%"
		var ow := font.get_string_size(otxt, HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x
		draw_string(font, c + Vector2(-ow * 0.5, -24.0 - 34.0 * p), otxt, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color(1.0, 0.85, 0.55, fade))

	for fx: Dictionary in _sat_fxs:
		var sid := str(fx.sector_id)
		var p := clampf(float(fx.t) / maxf(0.1, float(fx.dur)), 0.0, 1.0)
		var fade := 1.0 - p
		var c := sector_screen_pos(sid)
		for k in 2:
			var r_frac := clampf(p * 1.3 - float(k) * 0.22, 0.0, 1.0)
			if r_frac <= 0.0: continue
			var rr := lerpf(12.0, 128.0, r_frac)
			var ring := PackedVector2Array()
			for i in 33:
				var a := float(i) * (TAU / 32.0)
				ring.append(c + Vector2(cos(a) * rr, sin(a) * rr * 0.5))
			draw_polyline(ring, Color(0.22, 0.82, 1.0, (1.0 - r_frac) * 0.92), 3.4 * (1.0 - r_frac) + 1.0, true)
		draw_line(c + Vector2(-24, 0), c + Vector2(24, 0), Color(0.45, 0.92, 1.0, fade), 1.6)
		draw_line(c + Vector2(0, -14), c + Vector2(0, 14), Color(0.45, 0.92, 1.0, fade), 1.6)

	# 1) 超时空战略跃迁：起点/终点双层电青蓝时空旋涡 + 高频量子折线雷弧 + 跃迁飘字！
	for fx: Dictionary in _chrono_fxs:
		var pa := sector_screen_pos(str(fx.from))
		var pb := sector_screen_pos(str(fx.to))
		var p := clampf(float(fx.t) / maxf(0.1, float(fx.dur)), 0.0, 1.0)
		var fade := 1.0 - p
		var ccol := Color("#22d3ee")
		for end_pt: Vector2 in [pa, pb]:
			draw_circle(end_pt, lerpf(38.0, 6.0, p), Color(0.55, 0.96, 1.0, fade * 0.55))
			for rk in 2:
				var rp := clampf(p * 1.35 - float(rk) * 0.18, 0.0, 1.0)
				if rp <= 0.0: continue
				var rr := lerpf(10.0, 76.0, rp)
				var ring := PackedVector2Array()
				for i in 29:
					var a := float(i) * (TAU / 28.0) + p * 4.0 * (1.0 if rk == 0 else -1.0)
					ring.append(end_pt + Vector2(cos(a) * rr, sin(a) * rr * 0.5))
				draw_polyline(ring, Color(0.13, 0.83, 0.93, (1.0 - rp) * 0.95), 3.8 * (1.0 - rp) + 1.2, true)
		var dir := pb - pa
		var perp := Vector2(-dir.y, dir.x).normalized() if dir.length() > 1.0 else Vector2.UP
		var bolt := PackedVector2Array()
		for i in 17:
			var f := float(i) / 16.0
			var amp := sin(f * PI) * 20.0 * fade
			var jit := sin(_time_sec * 65.0 + float(i) * 2.7) * amp
			bolt.append(pa.lerp(pb, f) + perp * jit)
		draw_polyline(bolt, Color(0.13, 0.83, 0.93, fade * 0.42), 14.0 * fade + 2.0, true)
		draw_polyline(bolt, Color(0.40, 0.93, 1.0, fade * 0.95), 4.0 * fade + 1.2, true)
		draw_polyline(bolt, Color(1.0, 1.0, 1.0, fade), 1.8, true)
		var ctxt := "🌀 超时空跃迁完成！"
		var cw := font.get_string_size(ctxt, HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x
		draw_string(font, pb + Vector2(-cw * 0.5, -24.0 - 30.0 * p), ctxt, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color(0.65, 0.98, 1.0, fade))

	# 2) 阵营终极超武电影特效：盟军 ⚡ 闪电风暴 / 苏军 ☢ 战术核弹！
	for fx: Dictionary in _superweapon_fxs:
		var sid := str(fx.sector_id)
		var kind := str(fx.get("kind", "lightning"))
		var p := clampf(float(fx.t) / maxf(0.1, float(fx.dur)), 0.0, 1.0)
		var fade := 1.0 - p
		var c := sector_screen_pos(sid)
		if kind == "nuke":
			if p < 0.30:
				var fall := p / 0.30
				var m_pos := Vector2(c.x + lerpf(85.0, 0.0, fall), lerpf(-70.0, c.y, fall))
				var tail := m_pos + Vector2(28.0, -56.0)
				draw_line(tail, m_pos, Color(1.0, 0.42, 0.12, 0.72), 11.0, true)
				draw_line(tail, m_pos, Color(1.0, 0.92, 0.58, 0.95), 4.0, true)
				draw_circle(m_pos, 7.0, Color.WHITE)
			else:
				var bp := (p - 0.30) / 0.70
				var bf := 1.0 - bp
				# 核心白金核闪光球 + 上升赤橙蘑菇云柱
				var core_r := lerpf(46.0, 14.0, bp)
				draw_circle(c, core_r * 1.45, Color(1.0, 0.45, 0.08, bf * 0.48))
				draw_circle(c, core_r, Color(1.0, 0.96, 0.84, bf * 0.92))
				var stem_top := c + Vector2(0.0, -lerpf(12.0, 88.0, sqrt(bp)))
				draw_line(c, stem_top, Color(1.0, 0.48, 0.14, bf * 0.75), lerpf(26.0, 14.0, bp), true)
				draw_circle(stem_top, lerpf(18.0, 44.0, sqrt(bp)), Color(0.98, 0.32, 0.10, bf * 0.68))
				draw_circle(stem_top + Vector2(0.0, -8.0), lerpf(12.0, 30.0, sqrt(bp)), Color(1.0, 0.78, 0.28, bf * 0.80))
				# 3 层赤红 / 亮橙 / 暖黄扩散热浪冲击波
				var rcols: Array[Color] = [Color(1.0, 0.22, 0.10, 1.0), Color(1.0, 0.56, 0.14, 1.0), Color(1.0, 0.88, 0.38, 1.0)]
				for rk in 3:
					var rp := clampf(bp * 1.35 - float(rk) * 0.15, 0.0, 1.0)
					if rp <= 0.0: continue
					var rr := lerpf(18.0, 168.0, rp)
					var ring := PackedVector2Array()
					for i in 37:
						var a := float(i) * (TAU / 36.0)
						ring.append(c + Vector2(cos(a) * rr, sin(a) * rr * 0.5))
					var rc := rcols[rk]
					draw_polyline(ring, Color(rc.r, rc.g, rc.b, (1.0 - rp) * 0.96), 5.6 * (1.0 - rp) + 1.4, true)
				var ntxt := "☢ 战术核弹命中！敌防直削至 35%"
				var nw := font.get_string_size(ntxt, HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x
				draw_string(font, c + Vector2(-nw * 0.5, -52.0 - 38.0 * bp), ntxt, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color(1.0, 0.90, 0.58, bf))
		else:
			# 盟军 ⚡ 闪电风暴：暗紫积雨电云 + 6 道动态锯齿高压白紫落雷 + 电弧冲击环！
			var cloud_c := c + Vector2(0.0, -105.0)
			for ci in 5:
				var off_x := (float(ci) - 2.0) * 28.0
				var off_y := -10.0 if (ci % 2 == 0) else 6.0
				draw_circle(cloud_c + Vector2(off_x, off_y), 30.0, Color(0.14, 0.10, 0.30, fade * 0.72))
			for bi in 6:
				var phase := fmod(p * 3.2 + float(bi) * 0.37, 1.0)
				if phase > 0.65: continue
				var b_alpha := (1.0 - phase / 0.65) * fade
				var start_p := cloud_c + Vector2((float(bi) - 2.5) * 22.0, 8.0)
				var end_p := c + Vector2(sin(float(bi) * 2.4 + p * 8.0) * 44.0, cos(float(bi) * 1.9) * 18.0)
				var bolt := PackedVector2Array()
				for s in 9:
					var sf := float(s) / 8.0
					var jx := sin(_time_sec * 95.0 + float(bi * 7 + s * 3)) * 14.0 * sin(sf * PI)
					bolt.append(start_p.lerp(end_p, sf) + Vector2(jx, 0.0))
				draw_polyline(bolt, Color(0.54, 0.36, 0.98, b_alpha * 0.45), 11.0, true)
				draw_polyline(bolt, Color(0.74, 0.85, 1.0, b_alpha * 0.95), 3.6, true)
				draw_polyline(bolt, Color(1.0, 1.0, 1.0, b_alpha), 1.6, true)
				draw_circle(end_p, 10.0 * b_alpha + 2.0, Color(0.85, 0.92, 1.0, b_alpha))
			for rk in 2:
				var rp := clampf(p * 1.35 - float(rk) * 0.22, 0.0, 1.0)
				if rp <= 0.0: continue
				var rr := lerpf(16.0, 146.0, rp)
				var ring := PackedVector2Array()
				for i in 33:
					var a := float(i) * (TAU / 32.0)
					ring.append(c + Vector2(cos(a) * rr, sin(a) * rr * 0.5))
				draw_polyline(ring, Color(0.58, 0.72, 1.0, (1.0 - rp) * 0.95), 4.4 * (1.0 - rp) + 1.2, true)
			var ltxt := "⚡ 闪电风暴肆虐！敌防直削至 35%"
			var lw := font.get_string_size(ltxt, HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x
			draw_string(font, c + Vector2(-lw * 0.5, -30.0 - 34.0 * p), ltxt, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color(0.80, 0.90, 1.0, fade))

	# 3) ⚔ 闪电突袭大地图快攻：8 发双向高速抛物线曳光炮弹 + 连续橘红爆炸火球 + 战果大飘字！
	for fx: Dictionary in _blitz_fxs:
		var sid := str(fx.sector_id)
		var vic := bool(fx.get("victory", false))
		var p := clampf(float(fx.t) / maxf(0.1, float(fx.dur)), 0.0, 1.0)
		var fade := 1.0 - p
		var c := sector_screen_pos(sid)
		for si in 8:
			var sp := clampf(p * 1.8 - float(si) * 0.09, 0.0, 1.0)
			if sp <= 0.0 or sp >= 1.0:
				continue
			var from_left := (si % 2) == 0
			var pa := c + Vector2(-72.0 if from_left else 72.0, float(si - 4) * 5.0 + 10.0)
			var pb := c + Vector2(36.0 if from_left else -36.0, float((si * 3) % 5 - 2) * 8.0)
			var ctrl := (pa + pb) * 0.5 + Vector2(0.0, -34.0)
			var cur := _quad_bezier(pa, ctrl, pb, sp)
			var prev := _quad_bezier(pa, ctrl, pb, maxf(0.0, sp - 0.14))
			var scol := Color("#38bdf8") if from_left else Color("#f97316")
			draw_line(prev, cur, Color(scol.r, scol.g, scol.b, 0.92), 3.6, true)
			draw_circle(cur, 3.2, Color.WHITE)
			if sp > 0.78:
				var ef := 1.0 - (sp - 0.78) / 0.22
				draw_circle(pb, lerpf(6.0, 22.0, 1.0 - ef), Color(1.0, 0.45, 0.12, ef * 0.75))
				draw_circle(pb, lerpf(3.0, 11.0, 1.0 - ef), Color(1.0, 0.95, 0.72, ef * 0.92))
		var btxt := "★ 闪电突袭大捷！战区解放！" if vic else "⚔ 激战重创敌军 35%！"
		var bw := font.get_string_size(btxt, HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x
		var bcol := Color(0.52, 0.98, 0.65, fade) if vic else Color(1.0, 0.82, 0.36, fade)
		draw_string(font, c + Vector2(-bw * 0.5, -26.0 - 38.0 * p), btxt, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, bcol)

	# 4) ★ 战区解放全息翠绿/金黄接管脉冲波！
	for fx: Dictionary in _liberation_fxs:
		var sid := str(fx.sector_id)
		var row := WorldGrid.sector(sid)
		if row.is_empty():
			continue
		var p := clampf(float(fx.t) / maxf(0.1, float(fx.dur)), 0.0, 1.0)
		var fade := 1.0 - p
		var c := sector_screen_pos(sid)
		for rk in 2:
			var rp := clampf(p * 1.25 - float(rk) * 0.18, 0.0, 1.0)
			if rp <= 0.0: continue
			var lr := lerpf(18.0, 118.0, rp)
			var lring := PackedVector2Array()
			for i in 33:
				var a := float(i) * (TAU / 32.0)
				lring.append(c + Vector2(cos(a) * lr, sin(a) * lr * 0.56))
			var lcol := Color("#4ade80").lerp(Color("#fde047"), float(rk) * 0.65)
			draw_polyline(lring, Color(lcol.r, lcol.g, lcol.b, (1.0 - rp) * 0.92), 5.2 * (1.0 - rp) + 1.4, true)
		var wtxt := "★ 战区解放！"
		var ww := font.get_string_size(wtxt, HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x
		draw_string(font, c + Vector2(-ww * 0.5, -44.0 - 28.0 * p), wtxt, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color(0.98, 0.94, 0.45, fade))

	for pop: Dictionary in _income_pops:
		var sid := str(pop.sector_id)
		var p := clampf(float(pop.t) / maxf(0.1, float(pop.dur)), 0.0, 1.0)
		var fade := 1.0 - smoothstep(0.55, 1.0, p)
		var c := sector_screen_pos(sid)
		var txt := str(pop.text)
		var tw := font.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 15).x
		var pos := c + Vector2(-tw * 0.5, -18.0 - 44.0 * p)
		draw_string(font, pos + Vector2(1.5, 1.5), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 15, Color(0.0, 0.0, 0.0, fade * 0.85))
		draw_string(font, pos, txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 15, Color(1.0, 0.90, 0.28, fade))

func _theater_fallback_color(theater: String) -> Color:
	match theater:
		"SNOW": return Color("#4c6478")
		"DESERT": return Color("#6b593d")
		"LUNAR": return Color("#4c5163")
		"URBAN", "NEWURBAN": return Color("#384350")
	return Color("#2f503a")
