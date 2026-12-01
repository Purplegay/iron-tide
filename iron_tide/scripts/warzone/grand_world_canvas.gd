extends Control
## 《铁潮：无缝大世界》V9 · 108 战区 2.5D 斜视角全息科技沙盘画布
## 核心特性：
## - 保留 2.5D 等距斜视角全息科技沙盘台底座（三层深空投影台 + 扫描雷达环 + 立体厚度边 + 全息舰桥动态背景 Shader）
## - 回归方案 A 科技感多格走格子：全息科技经纬微网格 + 多步 BFS 可达格发光高亮与步数标牌 + 悬停/拖拽逐格发光科技道路与流动能量光粒 + 方案 A 立体流光弧 + 四角精密光学取景框
## - 适配 12×9 = 108 块原版红警 1v1/多人战区：34 张唯一原版预览图零冗余共享缓存 + 视锥剔除 + 右上角可点击/拖拽跳转的 108 格战略雷达小地图

const WorldGrid = preload("res://scripts/warzone/grand_world_map.gd")
const WorldState = preload("res://scripts/warzone/grand_world_state.gd")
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

const ISO_W := 348.0
const ISO_H := 174.0
const TILE_PAD := 0.055

const MIN_ZOOM := 0.24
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
var _time_sec: float = 0.0
var _panning: bool = false
var _radar_dragging: bool = false
var _radar_hovered: bool = false
var _radar_alpha: float = 0.50
var _radar_rect: Rect2 = Rect2()
var _dragging_army_id: String = ""
var _drag_origin_pos: Vector2 = Vector2.ZERO
var _drag_cur_pos: Vector2 = Vector2.ZERO
var _drag_started: bool = false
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
	cam_center = grid_to_world(WorldGrid.sector_center_grid(WorldGrid.home_sector_id()))
	_ordered_sectors = WorldGrid.all_sectors().duplicate()
	_ordered_sectors.sort_custom(func(a, b): return (int(a.col) + int(a.row)) < (int(b.col) + int(b.row)))
	_install_holo_backdrop()
	_load_preview_textures()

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
	selected_army_id = p_sel_army
	_reachable_cache_key = ""
	queue_redraw()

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
	var g := WorldGrid.sector_center_grid(sector_id)
	cam_center = grid_to_world(g)
	if target_zoom > 0.0:
		cam_zoom = clampf(target_zoom, MIN_ZOOM, MAX_ZOOM)
	_clamp_camera()
	queue_redraw()

func overview_all() -> void:
	var c := Vector2(float(WorldGrid.COLS) * 0.5, float(WorldGrid.ROWS) * 0.5)
	cam_center = grid_to_world(c)
	if size.x > 64.0 and size.y > 64.0:
		var span_w := float(WorldGrid.COLS + WorldGrid.ROWS) * (ISO_W * 0.5) + 220.0
		var span_h := float(WorldGrid.COLS + WorldGrid.ROWS) * (ISO_H * 0.5) + 220.0
		cam_zoom = clampf(minf((size.x - 40.0) / span_w, (size.y - 110.0) / span_h), MIN_ZOOM, 0.85)
	else:
		cam_zoom = 0.34
	_clamp_camera()
	queue_redraw()

## 2.5D 等距斜视角双向精准映射
func grid_to_world(gp: Vector2) -> Vector2:
	return Vector2((gp.x - gp.y) * (ISO_W * 0.5), (gp.x + gp.y) * (ISO_H * 0.5))

func world_to_grid(wp: Vector2) -> Vector2:
	var u := wp.x / (ISO_W * 0.5)
	var v := wp.y / (ISO_H * 0.5)
	return Vector2((u + v) * 0.5, (v - u) * 0.5)

func world_to_screen(wp: Vector2) -> Vector2:
	var shake := Vector2.ZERO
	if _shake_t > 0.0:
		shake = Vector2(sin(_time_sec * 82.0), cos(_time_sec * 97.0)) * (_shake_mag * (_shake_t / 0.32))
	return (wp - cam_center) * cam_zoom + size * 0.5 + shake

func screen_to_world(sp: Vector2) -> Vector2:
	return (sp - size * 0.5) / maxf(0.05, cam_zoom) + cam_center

func sector_at_screen(sp: Vector2) -> String:
	var gp := world_to_grid(screen_to_world(sp))
	if gp.x < 0.0 or gp.y < 0.0 or gp.x >= float(WorldGrid.COLS) or gp.y >= float(WorldGrid.ROWS):
		return ""
	var c := clampi(int(floor(gp.x)), 0, WorldGrid.COLS - 1)
	var r := clampi(int(floor(gp.y)), 0, WorldGrid.ROWS - 1)
	var row := WorldGrid.sector_at(c, r)
	return str(row.get("id", ""))

func _clamp_camera() -> void:
	var min_x := -float(WorldGrid.ROWS) * (ISO_W * 0.5) - 180.0
	var max_x := float(WorldGrid.COLS) * (ISO_W * 0.5) + 180.0
	var min_y := -120.0
	var max_y := float(WorldGrid.COLS + WorldGrid.ROWS) * (ISO_H * 0.5) + 180.0
	cam_center.x = clampf(cam_center.x, min_x, max_x)
	cam_center.y = clampf(cam_center.y, min_y, max_y)

func _jump_camera_from_radar(sp: Vector2) -> void:
	if _radar_rect.size.x <= 10.0 or _radar_rect.size.y <= 10.0:
		return
	var inner := Rect2(_radar_rect.position + Vector2(8.0, 22.0), _radar_rect.size - Vector2(16.0, 28.0))
	var fx := clampf((sp.x - inner.position.x) / maxf(1.0, inner.size.x), 0.0, 1.0)
	var fy := clampf((sp.y - inner.position.y) / maxf(1.0, inner.size.y), 0.0, 1.0)
	cam_center = grid_to_world(Vector2(fx * float(WorldGrid.COLS), fy * float(WorldGrid.ROWS)))
	_clamp_camera()
	queue_redraw()

func _process(delta: float) -> void:
	_poll_preview_textures()
	_time_sec += delta
	_pulse = fmod(_pulse + delta * 3.0, TAU)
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
			cam_center += mv.normalized() * delta * (720.0 / maxf(0.32, cam_zoom))
			_clamp_camera()
		queue_redraw()

func _army_at(sp: Vector2) -> String:
	for i in range(_army_hitboxes.size() - 1, -1, -1):
		var hb: Dictionary = _army_hitboxes[i]
		if (hb.rect as Rect2).has_point(sp):
			return str(hb.id)
	return ""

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
			cam_center -= mm.relative / maxf(0.20, cam_zoom)
			_clamp_camera()
			queue_redraw()
			return
		if _radar_rect.has_point(mm.position):
			_radar_hovered = true
			mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
			return
		_radar_hovered = false
		var hit_sec := sector_at_screen(mm.position)
		if hit_sec != hovered_sector_id:
			hovered_sector_id = hit_sec
			if not hit_sec.is_empty() and _is_sector_enterable(hit_sec):
				preload_sector_requested.emit(hit_sec)
		if not _dragging_army_id.is_empty() and not _drag_started and _drag_origin_pos.distance_to(mm.position) > 6.0:
			_drag_started = true
			mouse_default_cursor_shape = Control.CURSOR_MOVE
		elif scout_mode or split_target_mode or chrono_mode:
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
					if not hit_sec.is_empty():
						split_target_selected.emit(hit_sec)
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
					selected_army_id = hit_army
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
					_dragging_army_id = ""
					_drag_started = false
					if was_drag:
						var dst := sector_at_screen(mb.position)
						if not dst.is_empty():
							army_march_ordered.emit(aid, dst)
					queue_redraw()
		elif mb.button_index == MOUSE_BUTTON_RIGHT and mb.pressed:
			if scout_mode or split_target_mode or chrono_mode:
				var was_split := split_target_mode
				var was_chrono := chrono_mode
				scout_mode = false
				split_target_mode = false
				chrono_mode = false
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
	var target: Vector2 = army.get("world_pos", WorldGrid.sector_center_grid(str(army.get("sector_id", WorldGrid.home_sector_id()))))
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

func _quad_bezier(a: Vector2, ctrl: Vector2, b: Vector2, t: float) -> Vector2:
	var u := 1.0 - t
	return a * (u * u) + ctrl * (2.0 * u * t) + b * (t * t)

func _draw() -> void:
	_army_hitboxes.clear()
	if _backdrop_rect == null:
		draw_rect(Rect2(Vector2.ZERO, size), Color("#030811"))
	if state.is_empty():
		return

	var sectors: Dictionary = state.get("sectors", {})
	var font := ThemeDB.fallback_font
	var pulse := 0.5 + 0.5 * sin(_pulse * 1.4)
	var reachable := _get_cached_reachable()

	# 0) 2.5D 斜视角全息科技沙盘台底座 + 全息科技经纬微网格
	_draw_holo_table_base(pulse)

	# 1) 战区之间的科技发光战略连线与流动能量光粒
	_draw_sector_links(sectors, pulse)

	# 2) 按画家顺序绘制 108 块斜视角菱形科技战区板 + 立体厚度边 + 实景贴图 + 4×3 斜格子小图标
	for row: Dictionary in _ordered_sectors:
		_draw_iso_sector_tile(row, sectors, font, pulse)

	# 2.5) 回归最初带科技感的「多格走格子」高亮：全部可达格发光科技轮廓 + 步数标牌！
	_draw_reachable_sector_glow(sectors, reachable, font, pulse)

	# 2.6) 方案 A 选中战区四角精密光学取景角标（零烟雾直推感！）
	_draw_selected_optical_brackets(sectors, pulse)

	# 2.7) 悬停/拖拽至可达格时的科技多格发光道路 + 流动能量光粒 + 跳点环！
	_draw_tech_walk_path_preview(reachable, font, pulse)

	# 2.8) 超时空战略跃迁瞄准态：全图已探索战区时空准星 + 悬停电青蓝量子连线！
	if chrono_mode:
		_draw_chrono_target_preview(sectors, font, pulse)

	# 3) 黑幕边缘赤红雷达进攻预警与战区激战警报
	_draw_enemy_warnings(sectors, font, pulse)

	# 4) 场外空降 MCV、离子天基激光、卫星扫波与回合矿产金色飘字
	_draw_airdrop_fx(font)
	_draw_cinema_fx(font)

	# 5) 方案 A 多格科技流光行军轨迹（移动/分流瞬间爆发！）
	_draw_move_trails(font)

	# 6) 圆形纯兵种小图标编队章
	_draw_army_icon_badges(font, pulse)

	# 7) 拖动编队或分流瞄准时的方案 A 实时抛物线流光弧
	_draw_drag_flow_arc(reachable, font, pulse)

	# 8) 无烟雾光学直推放大进度框
	_draw_optical_zoom_indicator(font, pulse)

	# 9) 右上角 108 格全图战略雷达小地图（一键跳镜纵览百格大陆）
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

func _draw_iso_sector_tile(row: Dictionary, sectors: Dictionary, font: Font, pulse: float) -> void:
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
	var lift := -8.0 * cam_zoom if (is_sel and explored) else 0.0

	var pts := _sector_diamond_pts(c, r, TILE_PAD, lift)
	var bb := Rect2(pts[0], Vector2.ZERO)
	for p: Vector2 in pts:
		bb = bb.expand(p)
	if not bb.grow(32.0).intersects(Rect2(Vector2.ZERO, size)):
		return

	var thick := clampf(12.0 * cam_zoom, 3.5, 15.0)
	var side_l := PackedVector2Array([pts[3], pts[2], pts[2] + Vector2(0, thick), pts[3] + Vector2(0, thick)])
	var side_r := PackedVector2Array([pts[1], pts[2], pts[2] + Vector2(0, thick), pts[1] + Vector2(0, thick)])
	var closed := PackedVector2Array([pts[0], pts[1], pts[2], pts[3], pts[0]])
	var center := (pts[0] + pts[2]) * 0.5

	if not explored:
		draw_colored_polygon(side_l, Color(0.015, 0.032, 0.06, 0.95))
		draw_colored_polygon(side_r, Color(0.01, 0.022, 0.045, 0.98))
		draw_colored_polygon(pts, Color(0.016, 0.032, 0.060, 0.98))
		# 方案 A 科技盲区十字微准星
		if bb.size.x >= 72.0:
			var m_a := pts[0].lerp(pts[2], 0.30)
			var m_b := pts[0].lerp(pts[2], 0.70)
			var m_c := pts[1].lerp(pts[3], 0.30)
			var m_d := pts[1].lerp(pts[3], 0.70)
			draw_line(m_a, m_b, Color(0.10, 0.24, 0.40, 0.42), 1.0)
			draw_line(m_c, m_d, Color(0.10, 0.24, 0.40, 0.42), 1.0)
		var b_unexp := Color("#fde047") if (is_hov and scout_mode) else (Color("#f87171") if is_hq else Color(0.12, 0.28, 0.44, 0.62))
		draw_polyline(closed, b_unexp, 2.2 if (is_hov or is_hq) else 1.2, true)
		var adj_exp := false
		for nb: String in WorldGrid.neighbors(sid):
			if bool(sectors.get(nb, {}).get("explored", false)):
				adj_exp = true
				break
		if is_hq and bb.size.x >= 70.0:
			var hqt := "★ 铁幕总司令部"
			var hw := font.get_string_size(hqt, HORIZONTAL_ALIGNMENT_LEFT, -1, 10).x
			draw_string(font, center + Vector2(-hw * 0.5, 4.0), hqt, HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color("#fca5a5"))
		elif adj_exp and bb.size.x >= 90.0:
			var unk := "? 黑幕盲区" if not scout_mode else "📡 扫图(%d⚡)" % WorldState.SCOUT_ENERGY_COST
			var uw := font.get_string_size(unk, HORIZONTAL_ALIGNMENT_LEFT, -1, 10).x
			draw_string(font, center + Vector2(-uw * 0.5, 4.0), unk, HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color("#fde047") if scout_mode else Color("#4b6a8a"))
		return

	# 已探索斜视角战区：立体全息厚度边 + 斜贴原版红警高清实景地貌
	var border_col := Color("#fde047") if is_sel else (Color("#38bdf8") if (liberated and owner == "ally") else (Color("#fbbf24") if owner == "contested" else Color("#ef4444")))
	var sl_col := Color(border_col.r * 0.42, border_col.g * 0.42, border_col.b * 0.45, 0.90)
	var sr_col := Color(border_col.r * 0.26, border_col.g * 0.26, border_col.b * 0.30, 0.95)
	draw_colored_polygon(side_l, sl_col)
	draw_colored_polygon(side_r, sr_col)

	var tex: Texture2D = preview_texture_for_sector(sid)
	if tex != null:
		var uvs := PackedVector2Array([Vector2(0.0, 0.0), Vector2(1.0, 0.0), Vector2(1.0, 1.0), Vector2(0.0, 1.0)])
		var tint := Color.WHITE if visible_now else Color(0.58, 0.65, 0.74, 1.0)
		draw_polygon(pts, PackedColorArray([tint, tint, tint, tint]), uvs, tex)
	else:
		draw_colored_polygon(pts, _theater_fallback_color(str(row.theater)))

	if not visible_now:
		draw_colored_polygon(pts, Color(0.02, 0.04, 0.09, 0.36))

	# 发光全息菱形边框
	if is_sel:
		draw_polyline(closed, Color(1.0, 0.88, 0.28, 0.28 + 0.16 * pulse), 7.5, true)
	draw_polyline(closed, border_col, 2.8 if is_sel else (2.2 if is_hov else 1.5), true)

	# 内部 4×3 斜透视大格子网格线 + 悬浮红警真实小图标
	if bb.size.x >= 110.0:
		_draw_iso_4x3_icons(c, r, lift, sec, font, pulse)

	# 顶部状态胶囊
	if bb.size.x >= 120.0:
		var ai_lbl := str(sec.get("ai_behavior_label", ""))
		if not liberated and not ai_lbl.is_empty():
			var is_t := str(sec.get("ai_behavior", "")) == "massing"
			var aw := font.get_string_size(ai_lbl, HORIZONTAL_ALIGNMENT_LEFT, -1, 10).x + 14.0
			var ap := Rect2(pts[0] + Vector2(-aw * 0.5, -12.0), Vector2(aw, 18.0))
			draw_rect(ap, Color(0.32, 0.05, 0.07, 0.94) if is_t else Color(0.04, 0.10, 0.18, 0.90))
			draw_rect(ap, Color("#f87171") if is_t else Color("#38bdf8"), false, 1.1)
			draw_string(font, ap.position + Vector2(7.0, 13.0), ai_lbl, HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color("#fecaca") if is_t else Color("#cbd5e1"))
		elif hot_sector_ids.has(sid):
			var htxt := "🔥 热驻留 · 零重载"
			var hw := font.get_string_size(htxt, HORIZONTAL_ALIGNMENT_LEFT, -1, 10).x + 14.0
			var hp := Rect2(pts[0] + Vector2(-hw * 0.5, -12.0), Vector2(hw, 18.0))
			draw_rect(hp, Color(0.04, 0.18, 0.12, 0.94))
			draw_rect(hp, Color("#4ade80"), false, 1.2)
			draw_string(font, hp.position + Vector2(7.0, 13.0), htxt, HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color("#86efac"))
		elif int(sec.get("pending_airdrop_mcvs", 0)) > 0:
			var mtxt := "✈ 空降MCV×%d" % int(sec.get("pending_airdrop_mcvs", 0))
			var mw := font.get_string_size(mtxt, HORIZONTAL_ALIGNMENT_LEFT, -1, 10).x + 14.0
			var mp := Rect2(pts[0] + Vector2(-mw * 0.5, -12.0), Vector2(mw, 18.0))
			draw_rect(mp, Color(0.28, 0.18, 0.02, 0.94))
			draw_rect(mp, Color("#fde047"), false, 1.2)
			draw_string(font, mp.position + Vector2(7.0, 13.0), mtxt, HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color("#fef08a"))

	# 底部精炼铭牌
	if bb.size.x >= 100.0:
		var mode_suf := "" if str(row.mode) == "1v1" else " · " + WorldGrid.mode_badge(str(row.mode))
		var nm := str(row.name) + mode_suf
		var nw := font.get_string_size(nm, HORIZONTAL_ALIGNMENT_LEFT, -1, 11).x + 16.0
		var nrect := Rect2(pts[2] + Vector2(-nw * 0.5, -20.0), Vector2(nw, 19.0))
		draw_rect(nrect, Color(0.03, 0.07, 0.13, 0.90))
		draw_rect(nrect, border_col, false, 1.1)
		draw_string(font, nrect.position + Vector2(8.0, 13.5), nm, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color("#f8fafc"))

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
		"refinery": return "NAREFN" if sov else "GAREFN"
		"harvester": return "HARV" if sov else "CMIN"
		"defense": return "TESLA" if sov else "ATESLA"
		"factory": return "NAWEAP" if sov else "GAWEAP"
		"mcv": return "SMCV" if sov else "AMCV"
		"infantry": return "E2" if sov else "E1"
	return "HTNK" if sov else "MTNK"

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
	var lift := -8.0 * cam_zoom
	var pts := _sector_diamond_pts(int(sdef.col), int(sdef.row), TILE_PAD * 0.40, lift)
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

## 回归最初带科技感的「多格走格子」高亮：全部可达格发光科技轮廓 + 半透光膜 + 步数标牌！
func _draw_reachable_sector_glow(sectors: Dictionary, reachable: Dictionary, font: Font, pulse: float) -> void:
	if reachable.is_empty():
		return
	for sid in reachable.keys():
		var info: Dictionary = reachable[sid]
		var nrow := WorldGrid.sector(str(sid))
		if nrow.is_empty():
			continue
		var steps := int(info.get("steps", 1))
		var is_atk := bool(info.get("attack", false))
		var is_unexp := bool(info.get("unexplored", false))
		var is_hov := str(sid) == hovered_sector_id
		var gcol := Color("#fde047") if split_target_mode else (Color("#38bdf8") if is_unexp else (Color("#f97316") if is_atk else Color("#4ade80")))
		var dpts := _sector_diamond_pts(int(nrow.col), int(nrow.row), TILE_PAD * 0.72)
		var bb := Rect2(dpts[0], Vector2.ZERO)
		for p: Vector2 in dpts:
			bb = bb.expand(p)
		if not bb.grow(24.0).intersects(Rect2(Vector2.ZERO, size)):
			continue
		var cl := PackedVector2Array([dpts[0], dpts[1], dpts[2], dpts[3], dpts[0]])
		draw_colored_polygon(dpts, Color(gcol.r, gcol.g, gcol.b, 0.16 if is_hov else (0.07 + 0.04 * pulse)))
		draw_polyline(cl, Color(gcol.r, gcol.g, gcol.b, 0.30 + 0.30 * pulse), 6.2 if is_hov else 4.8, true)
		draw_polyline(cl, Color(gcol.r, gcol.g, gcol.b, 0.90), 2.2 if is_hov else 1.7, true)
		# 四顶角科技小光点
		for p: Vector2 in dpts:
			draw_circle(p, 2.6 if is_hov else 2.0, Color("#e0f2fe") if is_hov else gcol)
		# 步数/行动科技微胶囊
		if bb.size.x >= 92.0:
			var center := (dpts[0] + dpts[2]) * 0.5
			var tag := ("⚔ %d格" if (is_atk and not is_unexp) else ("? 探%d格" if is_unexp else "⚡ %d格")) % steps
			var tw := font.get_string_size(tag, HORIZONTAL_ALIGNMENT_LEFT, -1, 10).x + 10.0
			var pill := Rect2(center + Vector2(-tw * 0.5, -24.0), Vector2(tw, 16.0))
			draw_rect(pill, Color(0.025, 0.075, 0.14, 0.90))
			draw_rect(pill, gcol, false, 1.1)
			draw_string(font, pill.position + Vector2(5.0, 12.0), tag, HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color("#f8fafc"))

## 悬停或拖拽至可达格时：绘制早期科技感发光多格道路 + 沿路定向流动能量光粒 + 跳点菱环！
func _draw_tech_walk_path_preview(reachable: Dictionary, font: Font, pulse: float) -> void:
	if reachable.is_empty():
		return
	var target_sid := sector_at_screen(_drag_cur_pos) if (_drag_started or split_target_mode) else hovered_sector_id
	if target_sid.is_empty() or not reachable.has(target_sid):
		return
	var info: Dictionary = reachable[target_sid]
	var path: Array = info.get("path", [])
	if path.size() < 2:
		return
	var col := Color("#fde047") if split_target_mode else (Color("#f97316") if (bool(info.get("attack", false)) and not bool(info.get("unexplored", false))) else Color("#38bdf8"))
	var flow_t := fmod(_time_sec * 1.35, 1.0)

	for i in range(path.size() - 1):
		var pa := world_to_screen(grid_to_world(WorldGrid.sector_center_grid(str(path[i]))))
		var pb := world_to_screen(grid_to_world(WorldGrid.sector_center_grid(str(path[i + 1]))))
		draw_line(pa, pb, Color(col.r, col.g, col.b, 0.28 + 0.12 * pulse), 14.0, true)
		draw_line(pa, pb, Color(col.r, col.g, col.b, 0.92), 4.2, true)
		draw_line(pa, pb, Color(1.0, 1.0, 1.0, 0.90), 1.6, true)
		# 每段 2 颗沿路高速流动的科技发光能量光粒
		for k in 2:
			var t := fmod(flow_t + float(k) * 0.5, 1.0)
			var gp := pa.lerp(pb, t)
			draw_circle(gp, 5.2, Color(col.r, col.g, col.b, 0.85))
			draw_circle(gp, 2.5, Color.WHITE)
		# 途经跳点科技菱环
		if i > 0:
			var rr := 12.0 + 2.5 * pulse
			var rh := PackedVector2Array([pa + Vector2(0, -rr * 0.5), pa + Vector2(rr, 0), pa + Vector2(0, rr * 0.5), pa + Vector2(-rr, 0), pa + Vector2(0, -rr * 0.5)])
			draw_polyline(rh, Color("#e0f2fe"), 2.0, true)

	# 终点科技落点脉冲靶环与路径步数浮标（非拖拽态时也清晰展示右键直走提示！）
	var p_end := world_to_screen(grid_to_world(WorldGrid.sector_center_grid(target_sid)))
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
		var dpts := _sector_diamond_pts(int(row.col), int(row.row), TILE_PAD * 0.65)
		var bb := Rect2(dpts[0], Vector2.ZERO)
		for p: Vector2 in dpts:
			bb = bb.expand(p)
		if not bb.grow(24.0).intersects(view_rect):
			continue
		var is_hov := sid == hovered_sector_id
		var cl := PackedVector2Array([dpts[0], dpts[1], dpts[2], dpts[3], dpts[0]])
		draw_colored_polygon(dpts, Color(0.13, 0.83, 0.93, 0.18 if is_hov else (0.05 + 0.04 * pulse)))
		draw_polyline(cl, Color(0.13, 0.83, 0.93, 0.85 if is_hov else (0.35 + 0.25 * pulse)), 3.0 if is_hov else 1.6, true)

	if not hovered_sector_id.is_empty() and hovered_sector_id != from_sid:
		var hsec: Dictionary = sectors.get(hovered_sector_id, {})
		if bool(hsec.get("explored", false)):
			var p_to := world_to_screen(grid_to_world(WorldGrid.sector_center_grid(hovered_sector_id)))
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
		var sp := world_to_screen(grid_to_world(gpos)) + Vector2(float(idx_in_sec) * 44.0 - (22.0 if idx_in_sec > 0 else 0.0), -18.0)
		var is_sel := aid == selected_army_id
		var mv_left := int(army.get("moves_left", 0))
		var mv_max := maxi(1, int(army.get("moves_max", 2)))
		var rad := 23.0

		var hit_rect := Rect2(sp - Vector2(rad + 4.0, rad + 4.0), Vector2((rad + 4.0) * 2.0, (rad + 8.0) * 2.0))
		_army_hitboxes.append({"id": aid, "rect": hit_rect})

		if is_sel:
			draw_arc(sp, rad + 5.0 + 2.0 * pulse, 0.0, TAU, 28, Color(1.0, 0.88, 0.28, 0.88), 2.2, true)
		draw_circle(sp, rad, Color(0.04, 0.12, 0.22, 0.96) if mv_left > 0 else Color(0.08, 0.10, 0.14, 0.92))

		var lead_uid := WorldState.army_lead_unit_id(army)
		var ctex := cameo_for(lead_uid)
		var irec := Rect2(sp - Vector2(16.0, 12.0), Vector2(32.0, 24.0))
		if ctex != null:
			draw_texture_rect(ctex, irec, false, Color.WHITE if mv_left > 0 else Color(0.55, 0.60, 0.68, 1.0))
		else:
			draw_rect(irec, Color("#0ea5e9") if mv_left > 0 else Color("#475569"))
		draw_arc(sp, rad, 0.0, TAU, 28, Color("#fde047") if is_sel else (ally_col if mv_left > 0 else Color("#64748b")), 2.6 if is_sel else 2.0, true)

		var ntxt := "×%d" % units.size()
		var nw := maxf(24.0, font.get_string_size(ntxt, HORIZONTAL_ALIGNMENT_LEFT, -1, 10).x + 8.0)
		var pill := Rect2(sp + Vector2(6.0, -rad - 4.0), Vector2(nw, 15.0))
		draw_rect(pill, Color("#0284c7") if mv_left > 0 else Color("#334155"))
		draw_rect(pill, Color("#e0f2fe") if is_sel else Color("#7dd3fc"), false, 1.2)
		draw_string(font, pill.position + Vector2(4.0, 11.5), ntxt, HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color("#ffffff"))

		for k in mv_max:
			var dx := (float(k) - float(mv_max - 1) * 0.5) * 10.0
			var dot_p := sp + Vector2(dx, rad + 4.0)
			var lit := k < mv_left
			draw_circle(dot_p, 3.6, Color("#4ade80") if lit else Color("#334155"))
			draw_arc(dot_p, 3.6, 0.0, TAU, 12, Color("#06121f"), 1.0, true)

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
			var sa := world_to_screen(grid_to_world(WorldGrid.sector_center_grid(str(path[s_i]))))
			var sb := world_to_screen(grid_to_world(WorldGrid.sector_center_grid(str(path[s_i + 1]))))
			draw_line(sa, sb, Color(col.r, col.g, col.b, fade * 0.30), 11.0 * fade + 2.0, true)
			draw_line(sa, sb, Color(col.r, col.g, col.b, fade * 0.78), 3.4 * fade + 1.0, true)

		# 2) 方案 A 三层抛物线立体流光弧 + 白色流星光头 + 落点双层扩散冲击环
		var pa := world_to_screen(grid_to_world(WorldGrid.sector_center_grid(str(path[0]))))
		var pb := world_to_screen(grid_to_world(WorldGrid.sector_center_grid(str(path[-1]))))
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

func _draw_drag_flow_arc(reachable: Dictionary, font: Font, pulse: float) -> void:
	var active_aid := _dragging_army_id if _drag_started else (selected_army_id if split_target_mode else "")
	if active_aid.is_empty():
		return
	var army_d := WorldState.find_army(state, active_aid)
	if army_d.is_empty():
		return
	var pa := world_to_screen(grid_to_world(_army_visual_grid_pos(army_d)))
	var dst_sid := sector_at_screen(_drag_cur_pos)
	var pb := world_to_screen(grid_to_world(WorldGrid.sector_center_grid(dst_sid))) if not dst_sid.is_empty() else _drag_cur_pos
	var col := Color("#fde047") if split_target_mode else Color("#38bdf8")
	var lift := clampf(pa.distance_to(pb) * 0.24, 34.0, 96.0)
	var ctrl := (pa + pb) * 0.5 + Vector2(0.0, -lift)
	var pts := PackedVector2Array()
	for i in 21:
		pts.append(_quad_bezier(pa, ctrl, pb, float(i) / 20.0))
	draw_polyline(pts, Color(col.r, col.g, col.b, 0.30), 10.0, true)
	draw_polyline(pts, col, 3.8, true)
	draw_polyline(pts, Color(1.0, 1.0, 1.0, 0.85), 1.6, true)
	var head := _quad_bezier(pa, ctrl, pb, fmod(_pulse * 0.35, 1.0))
	draw_circle(head, 6.0, Color.WHITE)
	var rr := 20.0 + 6.0 * pulse
	var ring := PackedVector2Array()
	for i in 25:
		var a := float(i) * (TAU / 24.0)
		ring.append(pb + Vector2(cos(a) * rr, sin(a) * rr * 0.5))
	draw_polyline(ring, col, 2.4, true)
	var stxt := "✂ 点击目标战区射出分流流光（右键取消）" if split_target_mode else ""
	if stxt.is_empty() and not dst_sid.is_empty() and reachable.has(dst_sid):
		stxt = "⚡ 流光行军 · 消耗 %d 格" % int(reachable[dst_sid].get("steps", 1))
	if not stxt.is_empty():
		var sw := font.get_string_size(stxt, HORIZONTAL_ALIGNMENT_LEFT, -1, 11).x
		var sb := Rect2(ctrl + Vector2(-sw * 0.5 - 8.0, -24.0), Vector2(sw + 16.0, 20.0))
		draw_rect(sb, Color(0.025, 0.085, 0.15, 0.94))
		draw_rect(sb, col, false, 1.3)
		draw_string(font, sb.position + Vector2(8.0, 14.0), stxt, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color("#fef08a") if split_target_mode else Color("#e0f2fe"))

func _draw_optical_zoom_indicator(font: Font, pulse: float) -> void:
	var zoom_target := hovered_sector_id if _is_sector_enterable(hovered_sector_id) else selected_sector_id
	if cam_zoom < PRELOAD_ZOOM or not _is_sector_enterable(zoom_target):
		return
	var frac := clampf((cam_zoom - PRELOAD_ZOOM) / maxf(0.05, ENTER_ZOOM - PRELOAD_ZOOM), 0.0, 1.0)
	var zp := world_to_screen(grid_to_world(WorldGrid.sector_center_grid(zoom_target)))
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

## 右上角 108 格全图战略雷达小地图（柔和渐隐融入全息沙盘 + 悬停丝滑渐显 + 一键跳镜！）
func _draw_world_radar_minimap(sectors: Dictionary, font: Font, pulse: float) -> void:
	if size.x < 460.0 or size.y < 300.0:
		_radar_rect = Rect2()
		return
	var rw := 216.0
	var rh := 152.0
	_radar_rect = Rect2(Vector2(size.x - rw - 14.0, 62.0), Vector2(rw, rh))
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

	var inner := Rect2(_radar_rect.position + Vector2(8.0, 22.0), _radar_rect.size - Vector2(16.0, 28.0))
	draw_rect(inner, Color(0.010, 0.026, 0.052, 0.56 * a))
	var cw := inner.size.x / float(WorldGrid.COLS)
	var ch := inner.size.y / float(WorldGrid.ROWS)
	var hq_sid := WorldGrid.hq_sector_id()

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
				col = Color(0.10, 0.68, 0.96, 0.86 * a)
			elif owner == "contested":
				col = Color(0.98, 0.75, 0.14, 0.90 * a)
			else:
				col = Color(0.86, 0.18, 0.20, 0.82 * a)
		draw_rect(cell, col)
		if sid == selected_sector_id:
			draw_rect(cell, Color(1.0, 0.94, 0.54, 0.95 * a), false, 1.4)

	# 我方编队脉冲绿点
	for ar: Dictionary in state.get("armies", []):
		if (ar.get("units", []) as Array).is_empty():
			continue
		var gp := _army_visual_grid_pos(ar)
		var rp := inner.position + Vector2((gp.x / float(WorldGrid.COLS)) * inner.size.x, (gp.y / float(WorldGrid.ROWS)) * inner.size.y)
		draw_circle(rp, 2.8 + 0.8 * pulse, Color(0.29, 0.87, 0.50, 0.95 * a))

	# 当前视角中心白青准星框
	var cam_g := world_to_grid(cam_center)
	var cp := inner.position + Vector2(clampf(cam_g.x / float(WorldGrid.COLS), 0.0, 1.0) * inner.size.x, clampf(cam_g.y / float(WorldGrid.ROWS), 0.0, 1.0) * inner.size.y)
	var vw := clampf((size.x / maxf(0.2, cam_zoom) / (ISO_W * float(WorldGrid.COLS))) * inner.size.x * 1.4, 18.0, inner.size.x)
	var vh := clampf((size.y / maxf(0.2, cam_zoom) / (ISO_H * float(WorldGrid.ROWS))) * inner.size.y * 1.4, 14.0, inner.size.y)
	var vrect := Rect2(cp - Vector2(vw * 0.5, vh * 0.5), Vector2(vw, vh)).intersection(inner)
	if vrect.size.x > 4.0 and vrect.size.y > 4.0:
		draw_rect(vrect, Color(0.90, 0.97, 1.0, 0.80 * a), false, 1.3)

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

		var p_src := world_to_screen(grid_to_world(WorldGrid.sector_center_grid(src_sid)))
		var p_tgt := world_to_screen(grid_to_world(WorldGrid.sector_center_grid(tgt_sid)))
		var mid := p_src.lerp(p_tgt, 0.54)

		if stage == "engaging":
			var dpts := _sector_diamond_pts(int(tgt_row.col), int(tgt_row.row), TILE_PAD * 0.5)
			var cl := PackedVector2Array([dpts[0], dpts[1], dpts[2], dpts[3], dpts[0]])
			draw_polyline(cl, Color(1.0, 0.22, 0.22, 0.60 + 0.38 * pulse), 4.0, true)
			var etxt := "🔥 敌军突袭中！放大迎击"
			var ew := font.get_string_size(etxt, HORIZONTAL_ALIGNMENT_LEFT, -1, 11).x
			var epill := Rect2(dpts[0] + Vector2(-ew * 0.5 - 8.0, -28.0), Vector2(ew + 16.0, 20.0))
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
		var center := world_to_screen(grid_to_world(WorldGrid.sector_center_grid(sid)))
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

func _draw_sector_links(sectors: Dictionary, pulse: float) -> void:
	var line_w := clampf(3.8 * cam_zoom, 1.8, 5.2)
	var glow_w := clampf(9.5 * cam_zoom, 3.6, 12.5)
	var flow_t := fmod(_pulse * 0.28, 1.0)
	var view_rect := Rect2(Vector2.ZERO, size)
	for row: Dictionary in WorldGrid.all_sectors():
		var sid_a := str(row.id)
		var ca := int(row.col)
		var ra := int(row.row)
		var sec_a: Dictionary = sectors.get(sid_a, {})
		var exp_a := bool(sec_a.get("explored", false))
		var lib_a := bool(sec_a.get("liberated", false))
		for d: Vector2i in [Vector2i(1, 0), Vector2i(0, 1)]:
			var nb := WorldGrid.sector_at(ca + d.x, ra + d.y)
			if nb.is_empty():
				continue
			var sid_b := str(nb.id)
			var sec_b: Dictionary = sectors.get(sid_b, {})
			var exp_b := bool(sec_b.get("explored", false))
			var lib_b := bool(sec_b.get("liberated", false))
			if not exp_a and not exp_b:
				continue
			var pa := world_to_screen(grid_to_world(WorldGrid.sector_center_grid(sid_a)))
			var pb := world_to_screen(grid_to_world(WorldGrid.sector_center_grid(sid_b)))
			if not view_rect.intersects(Rect2(pa, pb - pa).abs().grow(24.0)):
				continue
			if not exp_a or not exp_b:
				draw_dashed_line(pa, pb, Color(0.28, 0.56, 0.78, 0.55 + 0.18 * pulse), maxf(1.6, line_w * 0.7), 8.0)
				continue
			var both_ally := lib_a and lib_b and str(sec_a.get("owner", "")) == "ally" and str(sec_b.get("owner", "")) == "ally"
			var frontline := (lib_a != lib_b) or str(sec_a.get("owner", "")) == "contested" or str(sec_b.get("owner", "")) == "contested"
			var col := Color("#38bdf8") if both_ally else (Color("#f97316") if frontline else Color("#64748b"))
			draw_line(pa, pb, Color(col.r, col.g, col.b, 0.22 + 0.10 * pulse), glow_w, true)
			draw_line(pa, pb, Color(col.r, col.g, col.b, 0.88), line_w, true)
			if both_ally or frontline:
				var dot_p := pa.lerp(pb, flow_t if lib_a else (1.0 - flow_t))
				draw_circle(dot_p, clampf(4.0 * cam_zoom, 2.0, 5.2), Color("#e0f2fe") if both_ally else Color("#fde047"))

func _draw_cinema_fx(font: Font) -> void:
	for fx: Dictionary in _orbital_fxs:
		var sid := str(fx.sector_id)
		var p := clampf(float(fx.t) / maxf(0.1, float(fx.dur)), 0.0, 1.0)
		var fade := 1.0 - p
		var c := world_to_screen(grid_to_world(WorldGrid.sector_center_grid(sid)))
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
		var c := world_to_screen(grid_to_world(WorldGrid.sector_center_grid(sid)))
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
		var pa := world_to_screen(grid_to_world(WorldGrid.sector_center_grid(str(fx.from))))
		var pb := world_to_screen(grid_to_world(WorldGrid.sector_center_grid(str(fx.to))))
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
		var c := world_to_screen(grid_to_world(WorldGrid.sector_center_grid(sid)))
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
		var c := world_to_screen(grid_to_world(WorldGrid.sector_center_grid(sid)))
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
		var c := world_to_screen(grid_to_world(WorldGrid.sector_center_grid(sid)))
		for rk in 2:
			var rp := clampf(p * 1.25 - float(rk) * 0.18, 0.0, 1.0)
			if rp <= 0.0: continue
			var pad_exp := lerpf(TILE_PAD, -0.45, rp)
			var pts := _sector_diamond_pts(int(row.col), int(row.row), pad_exp)
			var cl := PackedVector2Array([pts[0], pts[1], pts[2], pts[3], pts[0]])
			var lcol := Color("#4ade80").lerp(Color("#fde047"), float(rk) * 0.65)
			draw_polyline(cl, Color(lcol.r, lcol.g, lcol.b, (1.0 - rp) * 0.92), 5.2 * (1.0 - rp) + 1.4, true)
		var wtxt := "★ 战区解放！"
		var ww := font.get_string_size(wtxt, HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x
		draw_string(font, c + Vector2(-ww * 0.5, -44.0 - 28.0 * p), wtxt, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color(0.98, 0.94, 0.45, fade))

	for pop: Dictionary in _income_pops:
		var sid := str(pop.sector_id)
		var p := clampf(float(pop.t) / maxf(0.1, float(pop.dur)), 0.0, 1.0)
		var fade := 1.0 - smoothstep(0.55, 1.0, p)
		var c := world_to_screen(grid_to_world(WorldGrid.sector_center_grid(sid)))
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
