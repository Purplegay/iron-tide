extends Control
## 《铁潮：战区指挥》V2 3D 立体战略沙盘交互画布。
## 底层嵌入 Godot 4.7 原生 SubViewport + Node3D 立体沙盘（含真实红警建筑/单位模型），
## 顶层叠加锐利 2D 中文标牌、AP/血条、悬停战力对比条与拖拽/缩放/平移交互。

const WorldMap = preload("res://scripts/warzone/world_map.gd")
const Rules = preload("res://scripts/warzone/rules.gd")
const Stage3DScript = preload("res://scripts/warzone/map_3d_stage.gd")
const UnitModelViewScript = preload("res://scripts/warzone/unit_model_view.gd")
const RealtimeSim = preload("res://scripts/warzone/realtime_sim.gd")

signal node_clicked(node_id: String, right_button: bool)
signal drag_move_requested(actor_kind: String, actor_id: String, target_node: String)
signal actor_badge_clicked(actor_kind: String, actor_id: String, node_id: String)
signal placement_clicked(node_id: String)
signal placement_cancelled
signal skirmish_takeover_requested(skirmish_id: String)
signal camera_moved

var viewport_container: SubViewportContainer
var sub_viewport: SubViewport
var stage_3d
var hud_overlay: Control

var state: Dictionary = {}
var supply_info: Dictionary = {}
var intel_info: Dictionary = {}
var selected_node: String = "iron_bridge"
var selected_actor_kind: String = "legion"
var selected_actor_id: String = "legion_1"
var hovered_node: String = ""
var locked_overlay: bool = false
var show_tech_overlay: bool = false
var right_sidebar_inset: float = 0.0
var placement_mode: Dictionary = {}

var _dragging: bool = false
var _drag_started: bool = false
var _drag_origin_pos: Vector2 = Vector2.ZERO
var _drag_cur_pos: Vector2 = Vector2.ZERO
var _drag_from_node: String = ""
var _drag_actor_kind: String = ""
var _drag_actor_id: String = ""
var _drag_last_snap: String = ""
var _drag_press_time: float = 0.0
var _hovered_badge: Dictionary = {}
var _hover_pos: Vector2 = Vector2.ZERO
var _move_trails: Array = []

var _panning: bool = false
var _left_panning: bool = false
var _minimap_dragging: bool = false
var _minimap_rect: Rect2 = Rect2()
var _actor_hitboxes: Array = []
var _node_label_rects: Array = []
var _offscreen_hitboxes: Array = []
var _skirmish_btn_hitboxes: Array = []
var _rt_popups: Array = []
var _road_preview: Dictionary = {}
var _pulse_t: float = 0.0

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	size_flags_vertical = Control.SIZE_EXPAND_FILL

	# 1) 真实 3D 渲染视口容器
	viewport_container = SubViewportContainer.new()
	viewport_container.set_anchors_preset(Control.PRESET_FULL_RECT)
	viewport_container.stretch = true
	viewport_container.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(viewport_container)

	sub_viewport = SubViewport.new()
	sub_viewport.own_world_3d = true
	sub_viewport.msaa_3d = Viewport.MSAA_4X
	sub_viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	sub_viewport.handle_input_locally = false
	viewport_container.add_child(sub_viewport)

	stage_3d = Stage3DScript.new()
	sub_viewport.add_child(stage_3d)

	# 2) 顶层 2D 锐利标牌覆盖层（独立节点确保绘制在 SubViewportContainer 之上！）
	hud_overlay = Control.new()
	hud_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	hud_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud_overlay.draw.connect(_draw_overlay)
	add_child(hud_overlay)

func reset_camera() -> void:
	if is_instance_valid(stage_3d):
		stage_3d.reset_camera()
		camera_moved.emit()
		_redraw_overlay()

func overview_camera() -> void:
	if is_instance_valid(stage_3d):
		stage_3d.overview_camera()
		camera_moved.emit()
		_redraw_overlay()

func focus_node(node_id: String) -> void:
	if is_instance_valid(stage_3d) and not node_id.is_empty():
		stage_3d.focus_node(node_id)
		camera_moved.emit()
		_redraw_overlay()

func play_auto_battle_fx(from_node: String, target_node: String) -> void:
	if is_instance_valid(stage_3d):
		stage_3d.play_auto_battle_fx(from_node, target_node)

func play_move_trail(from_node: String, target_node: String, col: Color = Color("#4ade80")) -> void:
	if from_node.is_empty() or target_node.is_empty() or from_node == target_node:
		return
	_move_trails.append({"from": from_node, "to": target_node, "t": 0.0, "dur": 0.58, "col": col})
	_redraw_overlay()

func set_locked(locked: bool) -> void:
	if locked_overlay == locked:
		return
	locked_overlay = locked
	_redraw_overlay()

func set_tech_overlay(on: bool) -> void:
	if show_tech_overlay == on:
		return
	show_tech_overlay = on
	_redraw_overlay()

func set_placement_mode(spec: Dictionary) -> void:
	placement_mode = spec.duplicate(true)
	if placement_mode.is_empty() and is_instance_valid(stage_3d):
		stage_3d.set_placement_preview("", false)
	_redraw_overlay()

func push_realtime_popups(popups: Array) -> void:
	for p: Dictionary in popups:
		_rt_popups.append({
			"node": str(p.get("node", "")),
			"text": str(p.get("text", "")),
			"color": Color(str(p.get("color", "#fde047"))),
			"t": 0.0,
			"dur": 2.1
		})

func update_realtime_frame(p_state: Dictionary, fx_events: Array, dt: float) -> void:
	state = p_state
	if not _rt_popups.is_empty():
		var alive_pop: Array = []
		for pop: Dictionary in _rt_popups:
			pop["t"] = float(pop.get("t", 0.0)) + dt
			if float(pop.t) < float(pop.get("dur", 2.1)):
				alive_pop.append(pop)
		_rt_popups = alive_pop
	if is_instance_valid(stage_3d):
		stage_3d.update_realtime_visuals(state, intel_info, fx_events, dt)
	_redraw_overlay()

func set_data(p_state: Dictionary, p_selected_node: String, p_actor_kind: String, p_actor_id: String) -> void:
	state = p_state
	selected_node = p_selected_node
	selected_actor_kind = p_actor_kind
	selected_actor_id = p_actor_id
	supply_info = Rules.compute_supply(state) if not state.is_empty() else {}
	intel_info = Rules.compute_intel(state) if not state.is_empty() else {}
	_road_preview = _compute_road_preview()
	if is_instance_valid(stage_3d):
		stage_3d.sync_state(state, supply_info, intel_info, selected_node, selected_actor_kind, selected_actor_id, _reachable_targets_for_selected(), _road_preview)
	_redraw_overlay()

func road_preview_info() -> Dictionary:
	return _road_preview

func _refresh_road_preview_3d() -> void:
	_road_preview = _compute_road_preview()
	if is_instance_valid(stage_3d):
		stage_3d.set_road_preview(_road_preview)

func _process(delta: float) -> void:
	_pulse_t = fmod(_pulse_t + delta * 3.2, TAU)
	if _dragging:
		_drag_press_time += delta
	if not _move_trails.is_empty():
		var alive_trails: Array = []
		for tr: Dictionary in _move_trails:
			tr.t = float(tr.t) + delta
			if float(tr.t) < float(tr.dur):
				alive_trails.append(tr)
		_move_trails = alive_trails
	if not locked_overlay and not state.is_empty() and is_instance_valid(stage_3d):
		var move_v := Vector2.ZERO
		if Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT):
			move_v.x -= 1.0
		if Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT):
			move_v.x += 1.0
		if Input.is_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP):
			move_v.y -= 1.0
		if Input.is_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN):
			move_v.y += 1.0
		if move_v.length_squared() > 0.01:
			stage_3d.pan_world(move_v.normalized() * delta * (stage_3d.cam_dist * 0.95))
			camera_moved.emit()
	if not state.is_empty() or locked_overlay:
		_redraw_overlay()

func _redraw_overlay() -> void:
	if is_instance_valid(hud_overlay):
		hud_overlay.queue_redraw()

func node_screen_pos(node_id: String) -> Vector2:
	if is_instance_valid(stage_3d) and is_instance_valid(stage_3d.camera):
		var vp_size := Vector2(sub_viewport.size)
		if vp_size.x > 10.0 and vp_size.y > 10.0:
			var p: Vector2 = stage_3d.project_node(node_id, 0.12)
			if p.is_finite() and p.x > -2000.0:
				return p * (size / vp_size)
	# 兜底（如无头模式首帧视口尚未分配像素）
	var nd := WorldMap.node(node_id)
	var norm: Vector2 = nd.get("pos", Vector2(0.5, 0.5))
	return Vector2(48.0 + norm.x * maxf(240.0, size.x - 96.0), 80.0 + norm.y * maxf(200.0, size.y - 240.0))

func _project_world_to_canvas(world_pos: Vector3) -> Vector2:
	if is_instance_valid(stage_3d) and is_instance_valid(stage_3d.camera):
		var vp_size := Vector2(sub_viewport.size)
		if vp_size.x > 10.0 and vp_size.y > 10.0:
			var p: Vector2 = stage_3d.project_world(world_pos)
			if p.is_finite() and p.x > -2000.0:
				return p * (size / vp_size)
	return size * 0.5

func _node_at(pos: Vector2) -> String:
	var best := ""
	var best_d := 54.0
	for row: Dictionary in WorldMap.all_nodes():
		var p := node_screen_pos(str(row.id))
		var d := pos.distance_to(p)
		if d < best_d:
			best_d = d
			best = str(row.id)
	return best

func _actor_badge_at(pos: Vector2) -> Dictionary:
	for i in range(_actor_hitboxes.size() - 1, -1, -1):
		var row: Dictionary = _actor_hitboxes[i]
		if (row.rect as Rect2).has_point(pos):
			return row
	return {}

func _snap_drag_target(pos: Vector2) -> String:
	# 优先以更宽松的 82px 磁吸半径吸附当前拖动部队的合法可达点（含相邻与跨格单纯行军目标）！
	if not _drag_from_node.is_empty():
		var best_ok := ""
		var best_ok_d := 82.0
		var reachable := Warzone.reachable_move_targets(_drag_actor_kind, _drag_actor_id, state)
		for dst_raw in reachable:
			var dst := str(dst_raw)
			var d := pos.distance_to(node_screen_pos(dst))
			if d < best_ok_d:
				best_ok_d = d
				best_ok = dst
		if not best_ok.is_empty():
			return best_ok
	return _node_at(pos)

func _gui_input(event: InputEvent) -> void:
	if locked_overlay:
		return
	if event is InputEventMouseMotion:
		_drag_cur_pos = event.position
		_hover_pos = event.position
		if _minimap_dragging and _minimap_rect.has_area() and is_instance_valid(stage_3d):
			_jump_camera_from_minimap(event.position)
			return
		if (_panning or _left_panning) and is_instance_valid(stage_3d):
			stage_3d.pan_camera(event.relative)
			camera_moved.emit()
			_redraw_overlay()
			return
		var hit := _node_at(event.position)
		if hit != hovered_node:
			hovered_node = hit
		if not placement_mode.is_empty() and is_instance_valid(stage_3d):
			if not hit.is_empty():
				var pchk := Warzone.can_queue_realtime_build(
					str(placement_mode.get("kind", "")),
					hit,
					str(placement_mode.get("item_id", "")),
					int(placement_mode.get("count", 1)),
					selected_actor_id if selected_actor_kind == "legion" else ""
				)
				stage_3d.set_placement_preview(hit, bool(pchk.get("ok", false)))
			else:
				stage_3d.set_placement_preview("", false)
			mouse_default_cursor_shape = Control.CURSOR_CROSS
			_redraw_overlay()
			return
		var hb := _actor_badge_at(event.position)
		_hovered_badge = hb
		if _dragging and not _drag_started and _drag_origin_pos.distance_to(event.position) > 4.0:
			_drag_started = true
		if _drag_started:
			mouse_default_cursor_shape = Control.CURSOR_MOVE
			_update_3d_drag_arc()
		elif _dragging:
			mouse_default_cursor_shape = Control.CURSOR_DRAG
		elif not hb.is_empty() and _actor_can_move(str(hb.kind), str(hb.id)):
			mouse_default_cursor_shape = Control.CURSOR_DRAG
		elif not hit.is_empty() and not _first_movable_actor_at(hit).is_empty():
			mouse_default_cursor_shape = Control.CURSOR_DRAG
		else:
			mouse_default_cursor_shape = Control.CURSOR_ARROW
		_redraw_overlay()
	elif event is InputEventMouseButton:
		if event.button_index == MOUSE_BUTTON_WHEEL_UP and event.pressed:
			if is_instance_valid(stage_3d):
				var step := maxf(2.4, float(stage_3d.cam_dist) * 0.12)
				stage_3d.zoom_camera(-step)
				camera_moved.emit()
				_redraw_overlay()
			return
		elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN and event.pressed:
			if is_instance_valid(stage_3d):
				var step := maxf(2.4, float(stage_3d.cam_dist) * 0.12)
				stage_3d.zoom_camera(step)
				camera_moved.emit()
				_redraw_overlay()
			return
		elif event.button_index == MOUSE_BUTTON_MIDDLE:
			_panning = event.pressed
			return
		elif event.button_index == MOUSE_BUTTON_LEFT:
			if event.pressed:
				if _minimap_rect.has_area() and _minimap_rect.has_point(event.position):
					_minimap_dragging = true
					_jump_camera_from_minimap(event.position)
					return
				# 优先响应实时交火「⚔ 接管RTS」按钮点击
				for sb: Dictionary in _skirmish_btn_hitboxes:
					if (sb.rect as Rect2).has_point(event.position):
						skirmish_takeover_requested.emit(str(sb.skirmish_id))
						return
				# 现场拍建筑放置模式：左键直接落点施工！
				if not placement_mode.is_empty():
					var phit := _node_at(event.position)
					if not phit.is_empty():
						placement_clicked.emit(phit)
					return
				var off_hit := _offscreen_badge_at(event.position)
				if not off_hit.is_empty():
					focus_node(str(off_hit.node))
					actor_badge_clicked.emit(str(off_hit.kind), str(off_hit.id), str(off_hit.node))
					return
				var badge := _actor_badge_at(event.position)
				if not badge.is_empty():
					_begin_potential_drag(str(badge.kind), str(badge.id), str(badge.node), event.position)
					_redraw_overlay()
					return
				var hit := _node_at(event.position)
				if not hit.is_empty():
					var cur_actor_node := _selected_actor_node()
					if cur_actor_node == hit and _selected_actor_can_move():
						_begin_potential_drag(selected_actor_kind, selected_actor_id, hit, event.position)
						_redraw_overlay()
					else:
						var auto_actor := _first_movable_actor_at(hit)
						if not auto_actor.is_empty():
							_begin_potential_drag(str(auto_actor.kind), str(auto_actor.id), hit, event.position)
							_redraw_overlay()
						else:
							node_clicked.emit(hit, false)
				else:
					# 左键按在空白沙盘上直接平滑平移 3D 地图！
					_left_panning = true
			else:
				_left_panning = false
				_minimap_dragging = false
				mouse_default_cursor_shape = Control.CURSOR_ARROW
				if _dragging:
					var was_drag := _drag_started
					var target := _snap_drag_target(event.position)
					var dk := _drag_actor_kind
					var did := _drag_actor_id
					var from_n := _drag_from_node
					_clear_drag()
					if was_drag and not target.is_empty() and target != from_n:
						drag_move_requested.emit(dk, did, target)
					elif not was_drag:
						if not did.is_empty():
							actor_badge_clicked.emit(dk, did, from_n)
						elif not target.is_empty():
							node_clicked.emit(target, false)
					_redraw_overlay()
		elif event.button_index == MOUSE_BUTTON_RIGHT and event.pressed:
			if not placement_mode.is_empty():
				set_placement_mode({})
				placement_cancelled.emit()
				return
			_clear_drag()
			var hit := _node_at(event.position)
			if not hit.is_empty():
				node_clicked.emit(hit, true)

func _begin_potential_drag(kind: String, id: String, node_id: String, pos: Vector2) -> void:
	_dragging = true
	_drag_started = false
	_drag_origin_pos = pos
	_drag_cur_pos = pos
	_drag_actor_kind = kind
	_drag_actor_id = id
	_drag_from_node = node_id
	_drag_last_snap = ""
	_drag_press_time = 0.0
	mouse_default_cursor_shape = Control.CURSOR_DRAG
	_refresh_road_preview_3d()

func _clear_drag() -> void:
	_dragging = false
	_drag_started = false
	_drag_actor_kind = ""
	_drag_actor_id = ""
	_drag_from_node = ""
	_drag_last_snap = ""
	_drag_press_time = 0.0
	if is_instance_valid(stage_3d):
		stage_3d.set_drag_arc(false)
	_refresh_road_preview_3d()

func _update_3d_drag_arc() -> void:
	if not is_instance_valid(stage_3d):
		return
	var snap := _snap_drag_target(_drag_cur_pos)
	if snap == _drag_last_snap:
		return
	_drag_last_snap = snap
	if snap.is_empty() or snap == _drag_from_node:
		stage_3d.set_drag_arc(false)
		return
	var chk := Warzone.can_move_legion(_drag_actor_id, snap, state) if _drag_actor_kind == "legion" else Warzone.can_move_mcv(_drag_actor_id, snap, state)
	var col := Color("#fbbf24") if bool(chk.get("is_combat", false)) else (Color("#4ade80") if chk.ok else Color("#f87171"))
	stage_3d.set_drag_arc(true, _drag_from_node, snap, col)

## ==================== 顶层 2D 锐利标牌与提示绘制 ====================

func _draw_overlay() -> void:
	_actor_hitboxes.clear()
	_node_label_rects.clear()
	_offscreen_hitboxes.clear()
	_skirmish_btn_hitboxes.clear()
	if locked_overlay:
		_draw_locked_overlay(hud_overlay)
		return
	if state.is_empty():
		return

	if show_tech_overlay:
		_draw_tech_coverage_overlay(hud_overlay)
	_draw_reachable_hints(hud_overlay)
	_draw_move_trails(hud_overlay)
	_draw_realtime_marches(hud_overlay)
	_draw_enemy_intent_arrows(hud_overlay)
	_draw_node_labels(hud_overlay)
	_draw_force_badges(hud_overlay)
	_draw_realtime_builds(hud_overlay)
	_draw_realtime_skirmishes(hud_overlay)
	_draw_realtime_popups(hud_overlay)
	if not placement_mode.is_empty():
		_draw_placement_overlay(hud_overlay)
	_draw_offscreen_ready_indicators(hud_overlay)
	if _dragging:
		_draw_drag_tooltip(hud_overlay)
	elif placement_mode.is_empty():
		_draw_hover_drag_hint(hud_overlay)
	if placement_mode.is_empty():
		_draw_hover_combat_preview(hud_overlay)
	_draw_strategic_minimap(hud_overlay)
	_draw_legend(hud_overlay)

func _jump_camera_from_minimap(pos: Vector2) -> void:
	if not is_instance_valid(stage_3d) or not _minimap_rect.has_area():
		return
	var inner := _minimap_rect.grow(-6.0)
	var nx := clampf((pos.x - inner.position.x) / maxf(1.0, inner.size.x), 0.02, 0.98)
	var ny := clampf((pos.y - inner.position.y) / maxf(1.0, inner.size.y), 0.02, 0.98)
	stage_3d.focus_norm_pos(Vector2(nx, ny))
	camera_moved.emit()
	_redraw_overlay()

func _draw_strategic_minimap(c: Control) -> void:
	if size.x < 520.0 or size.y < 360.0 or state.is_empty():
		_minimap_rect = Rect2()
		return
	var mw := 214.0
	var mh := 126.0
	var rect := Rect2(Vector2(size.x - mw - 18.0 - right_sidebar_inset, 68.0), Vector2(mw, mh))
	_minimap_rect = rect
	var inner := rect.grow(-6.0)
	c.draw_rect(rect, Color(0.02, 0.04, 0.08, 0.94))
	c.draw_rect(rect, Color(0.32, 0.56, 0.78, 0.85), false, 1.5)
	# 纯黑幕雷达底色（未侦察区域彻底一片漆黑，不泄密敌方据点！）
	c.draw_rect(inner, Color(0.01, 0.015, 0.024, 0.99))

	var vis_map: Dictionary = intel_info.get("visibility", {})
	var nodes_state: Dictionary = state.get("nodes", {})
	var strict := bool(state.get("strict_shroud", false))
	for row: Dictionary in WorldMap.all_nodes():
		var nid := str(row.id)
		var p_norm: Vector2 = row.pos
		var mp := Vector2(inner.position.x + p_norm.x * inner.size.x, inner.position.y + p_norm.y * inner.size.y)
		var vis := str(vis_map.get(nid, "unexplored"))
		if vis == "unexplored":
			if not strict:
				c.draw_circle(mp, 1.2, Color(0.18, 0.25, 0.34, 0.55))
			continue
		var owner := str(nodes_state.get(nid, {}).get("owner", "enemy"))
		var is_wild := bool(row.get("wild", false))
		var col := Color("#38bdf8") if owner == "ally" else (Color("#2dd4bf") if (is_wild and owner == "neutral") else Color("#ef4444"))
		if vis == "explored":
			col = col.darkened(0.45)
		c.draw_circle(mp, 2.5 if str(row.kind) in ["hq", "rail_hub", "wild_vault"] else 1.9, col)

	# 实时行军车队光点（敌军仅在实时视野中才显露！）
	for m: Dictionary in state.get("rt_marches", []):
		var side := str(m.get("side", "ally"))
		var pnorm := RealtimeSim.march_norm_pos(m)
		if side != "ally" and is_instance_valid(stage_3d) and not stage_3d.shroud_is_live_at_norm(pnorm):
			continue
		var mp2 := Vector2(inner.position.x + pnorm.x * inner.size.x, inner.position.y + pnorm.y * inner.size.y)
		c.draw_circle(mp2, 2.8, Color("#4ade80") if side == "ally" else Color("#ff5b4a"))

	# 实时交火红闪点
	for sk: Dictionary in state.get("rt_skirmishes", []):
		var nd_sk := WorldMap.node(str(sk.get("node", "")))
		if not nd_sk.is_empty():
			var sp_n: Vector2 = nd_sk.pos
			var smp := Vector2(inner.position.x + sp_n.x * inner.size.x, inner.position.y + sp_n.y * inner.size.y)
			c.draw_circle(smp, 3.8, Color("#fb923c"))

	# 亮白色未来公司军团在小地图上闪亮标注
	for entry: Dictionary in intel_info.get("enemies", []):
		if str(entry.get("faction", "enemy")) == WorldMap.FACTION_FUTURETECH:
			var nd := WorldMap.node(str(entry.get("node", "")))
			if not nd.is_empty():
				var fp: Vector2 = nd.pos
				var fmp := Vector2(inner.position.x + fp.x * inner.size.x, inner.position.y + fp.y * inner.size.y)
				c.draw_circle(fmp, 3.2, Color("#f4f8ff"))

	# 当前 3D 镜头视口范围白框
	if is_instance_valid(stage_3d):
		var cnorm: Vector2 = stage_3d.camera_norm_pos()
		var span_x := clampf(float(stage_3d.cam_dist) / 175.0, 0.09, 0.96)
		var span_y := clampf(float(stage_3d.cam_dist) / 145.0, 0.11, 0.96)
		var vw := inner.size.x * span_x
		var vh := inner.size.y * span_y
		var vx := clampf(inner.position.x + cnorm.x * inner.size.x - vw * 0.5, inner.position.x, inner.end.x - vw)
		var vy := clampf(inner.position.y + cnorm.y * inner.size.y - vh * 0.5, inner.position.y, inner.end.y - vh)
		c.draw_rect(Rect2(Vector2(vx, vy), Vector2(vw, vh)), Color("#fde047"), false, 1.3)

	var font := ThemeDB.fallback_font
	c.draw_string(font, rect.position + Vector2(8.0, 14.0), "9× 大世界雷达（点击跳转）", HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color("#93c5fd"))

func _offscreen_badge_at(pos: Vector2) -> Dictionary:
	for i in range(_offscreen_hitboxes.size() - 1, -1, -1):
		var row: Dictionary = _offscreen_hitboxes[i]
		if (row.rect as Rect2).has_point(pos):
			return row
	return {}

func _draw_reachable_hints(c: Control) -> void:
	if _road_preview.is_empty():
		return
	var origin := str(_road_preview.get("origin", ""))
	if origin.is_empty():
		return
	var walkable: Dictionary = _road_preview.get("walkable", {})
	var blocked: Dictionary = _road_preview.get("blocked", {})
	if walkable.is_empty() and blocked.is_empty():
		return
	var mode := str(_road_preview.get("mode", "none"))
	var pa := node_screen_pos(origin)
	var pulse := 0.5 + 0.5 * sin(_pulse_t * (2.6 if _dragging else 1.5))
	var font := ThemeDB.fallback_font
	var safe_rect := Rect2(Vector2(28.0, 68.0), Vector2(maxf(80.0, size.x - 56.0), maxf(80.0, size.y - 242.0)))

	# 1) 先画阻断邻接路（断桥 / MCV禁入），与可行走道路形成鲜明对比
	for nb_raw in blocked:
		var nb := str(nb_raw)
		var binfo: Dictionary = blocked[nb_raw]
		var pb := node_screen_pos(nb)
		var bcol: Color = binfo.get("color", Color("#ef4444"))
		var dir := pb - pa
		var dist := dir.length()
		if dist > 48.0:
			var ndir := dir / dist
			var p0 := pa + ndir * 26.0
			var p1 := pb - ndir * 28.0
			c.draw_dashed_line(p0, p1, Color(bcol.r, bcol.g, bcol.b, 0.52), 2.2, 6.0)
			if dist >= 76.0:
				var mid := p0.lerp(p1, 0.54)
				if safe_rect.has_point(mid):
					var btxt := "✕ " + str(binfo.get("short_label", "不可行"))
					var btw := font.get_string_size(btxt, HORIZONTAL_ALIGNMENT_LEFT, -1, 10).x
					var bpill := Rect2(mid - Vector2(btw * 0.5 + 5.0, 8.5), Vector2(btw + 10.0, 17.0))
					c.draw_rect(bpill, Color(0.08, 0.04, 0.06, 0.88))
					c.draw_rect(bpill, Color(bcol.r, bcol.g, bcol.b, 0.78), false, 1.1)
					c.draw_string(font, bpill.position + Vector2(5.0, 12.5), btxt, HORIZONTAL_ALIGNMENT_LEFT, -1, 10, bcol)

	# 2) 高亮全部可行走道路：发光道床 + 流动方向箭头 + 路标标签 + 屏外方向引导（支持跨 2+ 格分段路径）
	for nb_raw in walkable:
		var nb := str(nb_raw)
		var info: Dictionary = walkable[nb_raw]
		var base_col: Color = info.get("color", Color("#4ade80"))
		var is_rail := bool(info.get("is_rail", false))
		var is_unexplored := bool(info.get("is_unexplored", false))
		var hops := int(info.get("hops", 1))
		var path_arr: Array = info.get("path", [])
		var pb := node_screen_pos(nb)
		var alpha_boost := 0.22 if _dragging else 0.0
		if hops >= 2 and path_arr.size() >= 3:
			for si in range(path_arr.size() - 1):
				var seg_a := node_screen_pos(str(path_arr[si]))
				var seg_b := node_screen_pos(str(path_arr[si + 1]))
				var seg_rail := bool(WorldMap.edge_between(str(path_arr[si]), str(path_arr[si + 1])).get("rail", false))
				_draw_walkable_road_2d(c, seg_a, seg_b, base_col, seg_rail, _dragging, pulse, alpha_boost * 0.8)
		else:
			_draw_walkable_road_2d(c, pa, pb, base_col, is_rail, _dragging, pulse, alpha_boost)

		var on_screen := safe_rect.has_point(pb)
		if on_screen:
			var r_main := (26.0 if _dragging else 22.0) + 4.5 * pulse
			c.draw_arc(pb, r_main, 0.0, TAU, 28, Color(base_col.r, base_col.g, base_col.b, minf(1.0, 0.66 + alpha_boost + 0.30 * pulse)), 3.0 if _dragging else 2.2, true)
			if _dragging:
				c.draw_arc(pb, r_main + 7.0, 0.0, TAU, 28, Color(base_col.r, base_col.g, base_col.b, 0.36 + 0.30 * pulse), 1.6, true)

		var tag := str(info.get("drag_label" if _dragging else "label", "可通行"))
		var tw := font.get_string_size(tag, HORIZONTAL_ALIGNMENT_LEFT, -1, 10).x
		var road_dist := pa.distance_to(pb)
		if on_screen:
			var anchor := pa.lerp(pb, 0.58) if road_dist >= 96.0 else (pb + Vector2(0.0, -36.0 - 2.0 * pulse))
			var pill := Rect2(anchor - Vector2(tw * 0.5 + 6.0, 8.5), Vector2(tw + 12.0, 17.0))
			c.draw_rect(pill, Color(0.03, 0.07, 0.13, 0.93))
			c.draw_rect(pill, base_col, false, 1.5 if _dragging else 1.2)
			c.draw_string(font, pill.position + Vector2(6.0, 12.5), tag, HORIZONTAL_ALIGNMENT_LEFT, -1, 10, base_col)
		elif safe_rect.has_point(pa):
			var edge_name := "未探索区" if is_unexplored else WorldMap.node_name(nb)
			_draw_offscreen_road_pill(c, pa, pb, safe_rect, "%s · %s" % [edge_name, tag], base_col)

	# 3) 当点击了敌方/中立节点或无行动快捷栏节点时，在节点名称下方补一个紧凑「可行道路数」角标
	if not _dragging and mode != "none" and safe_rect.has_point(pa):
		var ns: Dictionary = state.get("nodes", {}).get(origin, {})
		var has_ally_menu := str(ns.get("owner", "")) == "ally" and str(state.get("phase", "")) == "active"
		if not has_ally_menu or mode == "actor_exhausted":
			var note_txt := "可行道路 %d 条" % walkable.size()
			if not blocked.is_empty():
				note_txt += " · 阻断 %d" % blocked.size()
			if mode == "actor_exhausted":
				note_txt += "（本队AP已耗尽）"
			var ntw := font.get_string_size(note_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 10).x
			var offset_y := 44.0 if not has_ally_menu else -46.0
			var npill := Rect2(pa + Vector2(-ntw * 0.5 - 7.0, offset_y), Vector2(ntw + 14.0, 18.0))
			var n_col := Color("#7dd3fc") if not walkable.is_empty() else Color("#fca5a5")
			c.draw_rect(npill, Color(0.03, 0.08, 0.14, 0.90))
			c.draw_rect(npill, n_col, false, 1.1)
			c.draw_string(font, npill.position + Vector2(7.0, 13.0), note_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 10, n_col)

func _draw_walkable_road_2d(c: Control, a: Vector2, b: Vector2, col: Color, is_rail: bool, boosted: bool, pulse: float, alpha_boost: float) -> void:
	var diff := b - a
	var dist := diff.length()
	if dist < 44.0:
		return
	var dir := diff / dist
	var start := a + dir * 26.0
	var tip := b - dir * 30.0
	var seg_total := start.distance_to(tip)
	if seg_total < 12.0:
		return
	# 外层柔光道路带
	var glow_w := 10.5 if boosted else 7.6
	c.draw_line(start, tip, Color(col.r, col.g, col.b, minf(0.45, 0.18 + alpha_boost * 0.5 + 0.10 * pulse)), glow_w, true)
	# 核心道路线（铁路双轨 / 公路实线）
	var core_a := minf(0.95, 0.56 + alpha_boost + 0.24 * pulse)
	var core_col := Color(col.r, col.g, col.b, core_a)
	if is_rail:
		var perp := Vector2(-dir.y, dir.x) * 2.4
		c.draw_line(start + perp, tip + perp, core_col, 2.0, true)
		c.draw_line(start - perp, tip - perp, core_col, 2.0, true)
	else:
		c.draw_line(start, tip, core_col, 3.2 if boosted else 2.5, true)
	# 沿路线持续流动的 V 形方向箭头，清晰标示可行走方向
	var spacing := 28.0
	var flow_offset := fmod(_pulse_t * 16.0, spacing)
	var d := flow_offset
	var chev_col := Color.WHITE.lerp(col, 0.25)
	chev_col.a = minf(1.0, 0.72 + 0.28 * pulse)
	while d < seg_total - 10.0:
		var cp := start + dir * d
		var cl := cp - dir.rotated(0.55) * 7.5
		var cr := cp - dir.rotated(-0.55) * 7.5
		c.draw_polyline(PackedVector2Array([cl, cp, cr]), chev_col, 2.0 if boosted else 1.7, true)
		d += spacing
	# 终点方向实心箭头
	var left := tip - dir.rotated(0.45) * 13.0
	var right := tip - dir.rotated(-0.45) * 13.0
	c.draw_colored_polygon(PackedVector2Array([tip, left, right]), Color(col.r, col.g, col.b, minf(1.0, 0.80 + 0.20 * pulse)))
	c.draw_polyline(PackedVector2Array([left, tip, right]), Color(1.0, 1.0, 1.0, 0.65), 1.2, true)

func _draw_offscreen_road_pill(c: Control, a: Vector2, b: Vector2, bounds: Rect2, label: String, col: Color) -> void:
	var dir := (b - a).normalized()
	if dir.length_squared() < 0.01:
		return
	var t_min := 99999.0
	if absf(dir.x) > 0.001:
		var tx := ((bounds.end.x if dir.x > 0.0 else bounds.position.x) - a.x) / dir.x
		if tx > 0.0:
			t_min = minf(t_min, tx)
	if absf(dir.y) > 0.001:
		var ty := ((bounds.end.y if dir.y > 0.0 else bounds.position.y) - a.y) / dir.y
		if ty > 0.0:
			t_min = minf(t_min, ty)
	if t_min > 9000.0:
		return
	var edge_p := a + dir * maxf(18.0, t_min - 18.0)
	var prefix := "◀ " if dir.x < -0.35 else ("▲ " if dir.y < -0.35 else ("▼ " if dir.y > 0.35 else ""))
	var suffix := " ▶" if dir.x > 0.35 else ""
	var txt := prefix + label + suffix
	var font := ThemeDB.fallback_font
	var tw := font.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 10).x + 12.0
	var px := clampf(edge_p.x - tw * 0.5, bounds.position.x, bounds.end.x - tw)
	var py := clampf(edge_p.y - 9.0, bounds.position.y, bounds.end.y - 18.0)
	var rect := Rect2(Vector2(px, py), Vector2(tw, 18.0))
	c.draw_rect(rect, Color(0.03, 0.08, 0.14, 0.94))
	c.draw_rect(rect, col, false, 1.3)
	c.draw_string(font, rect.position + Vector2(6.0, 13.0), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 10, col)

func _draw_offscreen_ready_indicators(c: Control) -> void:
	if str(state.get("phase", "")) != "active" or size.x < 300.0 or size.y < 240.0:
		return
	var margin_l := 20.0
	var margin_r := size.x - 20.0
	var margin_t := 72.0
	var margin_b := size.y - 182.0
	var font := ThemeDB.fallback_font
	var pulse := 0.5 + 0.5 * sin(_pulse_t * 1.6)
	var ready_list: Array = []
	for leg: Dictionary in state.get("player_legions", []):
		if not leg.get("units", []).is_empty() and int(leg.get("ap", 0)) > 0:
			ready_list.append({"kind": "legion", "id": str(leg.id), "node": str(leg.node), "label": "%s 可动" % str(leg.get("short", "军")), "col": Color("#4ade80")})
	for mcv: Dictionary in state.get("player_mcvs", []):
		if bool(mcv.get("alive", true)) and not bool(mcv.get("deployed", false)) and int(mcv.get("ap", 0)) > 0:
			ready_list.append({"kind": "mcv", "id": str(mcv.id), "node": str(mcv.node), "label": "%s车 可动" % str(mcv.get("short", "MCV")), "col": Color("#fde047")})
	var center := Vector2((margin_l + margin_r) * 0.5, (margin_t + margin_b) * 0.5)
	for idx in ready_list.size():
		var item: Dictionary = ready_list[idx]
		var sp := node_screen_pos(str(item.node))
		if sp.x >= margin_l and sp.x <= margin_r and sp.y >= margin_t and sp.y <= margin_b:
			continue
		var dir := (sp - center).normalized()
		if dir.length_squared() < 0.01:
			dir = Vector2(-1.0, 0.0)
		var arrow_prefix := "◀ " if dir.x < -0.35 else ("▲ " if dir.y < -0.35 else ("▼ " if dir.y > 0.35 else ""))
		var arrow_suffix := " ▶" if dir.x > 0.35 else ""
		var txt := arrow_prefix + str(item.label) + arrow_suffix
		var tw := font.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 11).x + 16.0
		var px := clampf(sp.x - tw * 0.5, margin_l, margin_r - tw)
		var py := clampf(sp.y - 12.0 + float(idx % 3) * 26.0, margin_t, margin_b - 24.0)
		var rect := Rect2(Vector2(px, py), Vector2(tw, 22.0))
		var col: Color = item.col
		c.draw_rect(rect, Color(0.05, 0.11, 0.18, 0.94))
		c.draw_rect(rect, Color(col.r, col.g, col.b, 0.65 + 0.35 * pulse), false, 1.6)
		c.draw_string(font, rect.position + Vector2(8.0, 15.0), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, col)
		_offscreen_hitboxes.append({"kind": str(item.kind), "id": str(item.id), "node": str(item.node), "rect": rect.grow(4.0)})

func _draw_enemy_intent_arrows(c: Control) -> void:
	for entry: Dictionary in intel_info.get("enemies", []):
		if not bool(entry.get("confirmed", false)):
			continue
		var from_id := str(entry.get("node", ""))
		var to_id := str(entry.get("intent_node", ""))
		if to_id.is_empty() or to_id == from_id:
			continue
		var pa := node_screen_pos(from_id)
		var pb := node_screen_pos(to_id)
		_draw_arrow_2d(c, pa, pb, Color(1.0, 0.36, 0.36, 0.85), true)

func _draw_arrow_2d(c: Control, a: Vector2, b: Vector2, col: Color, dashed: bool) -> void:
	var dir := (b - a).normalized()
	var start := a + dir * 28.0
	var tip := b - dir * 32.0
	if start.distance_to(tip) < 12.0:
		return
	if dashed:
		c.draw_dashed_line(start, tip, col, 3.2, 8.0)
	else:
		c.draw_line(start, tip, col, 3.8, true)
	var left := tip - dir.rotated(0.45) * 13.0
	var right := tip - dir.rotated(-0.45) * 13.0
	c.draw_colored_polygon(PackedVector2Array([tip, left, right]), col)

func _draw_node_labels(c: Control) -> void:
	var nodes_state: Dictionary = state.get("nodes", {})
	var sup_map: Dictionary = supply_info.get("status", {})
	var vis_map: Dictionary = intel_info.get("visibility", {})
	var font := ThemeDB.fallback_font

	for row: Dictionary in WorldMap.all_nodes():
		var nid := str(row.id)
		var vis := str(vis_map.get(nid, "unexplored"))
		var p := node_screen_pos(nid)
		if p.x < -100.0 or p.x > size.x + 100.0 or p.y < 30.0 or p.y > size.y - 140.0:
			continue

		# 未探索区域：仅在紧邻已探索边缘处显示神秘的「??? 未探索」标牌，深处完全隐入黑雾！
		if vis == "unexplored":
			var near_explored := false
			for nb: String in WorldMap.neighbors(nid):
				if str(vis_map.get(nb, "unexplored")) != "unexplored":
					near_explored = true
					break
			if not near_explored:
				continue
			var unk_txt := "??? 未探索"
			var uw := font.get_string_size(unk_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 11).x
			var upill := Rect2(p + Vector2(-uw * 0.5 - 6.0, 14.0), Vector2(uw + 12.0, 18.0))
			c.draw_rect(upill, Color(0.03, 0.06, 0.10, 0.80))
			c.draw_rect(upill, Color(0.32, 0.44, 0.56, 0.55), false, 1.0)
			c.draw_string(font, upill.position + Vector2(6.0, 13.0), unk_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color("#7c96b0"))
			continue

		var ns: Dictionary = nodes_state.get(nid, {})
		var owner := str(ns.get("owner", "enemy"))
		var broken := bool(ns.get("bridge_broken", false))
		var base_kind := str(ns.get("base_kind", ""))
		var facs := Rules.node_facilities(state, nid)
		var is_dim := vis == "explored"
		var is_wild := bool(row.get("wild", false))
		var unlooted_wild := is_wild and not bool(ns.get("wild_looted", false))

		var label := str(row.name)
		var sup_tag := ""
		var tag_col := Color("#93c5fd")
		if is_dim:
			sup_tag = " 暗雾"
			tag_col = Color("#64748b")
		elif broken:
			sup_tag = " 断桥!"
			tag_col = Color("#ff6b6b")
		elif unlooted_wild and owner != "ally":
			var kind_str := str(row.get("kind", ""))
			var bp_tag := " 📜蓝图" if kind_str in ["wild_ruin", "wild_vault"] else ""
			sup_tag = " 宝+$%d%s" % [int(row.get("loot_funds", 360)), bp_tag]
			tag_col = Color("#fde047") if kind_str == "wild_vault" else (Color("#c084fc") if kind_str == "wild_ruin" else Color("#5eead4"))
		elif owner == "enemy":
			var etier := WorldMap.enemy_site_tier(nid)
			var emp_on := int(ns.get("emp_until_turn", 0)) >= int(state.get("turn", 1))
			if etier == "hq":
				sup_tag = " 总司令部"
				tag_col = Color("#ff5b5b")
			elif etier == "forward_base":
				sup_tag = " 副大本营"
				tag_col = Color("#fb923c")
			elif etier == "camp" and not bool(ns.get("camp_razed", false)):
				sup_tag = " 敌军营"
				tag_col = Color("#fca5a5")
			if emp_on:
				sup_tag += " ⚡EMP"
				tag_col = Color("#2dd4bf")
		elif owner == "ally":
			var sup := str(sup_map.get(nid, "cut"))
			var d_cnt := Rules.node_defense_count(state, nid)
			if not base_kind.is_empty():
				sup_tag = " 基地%d/%d" % [facs.size(), WorldMap.MAX_FACILITY_SLOTS]
				tag_col = Color("#fde047")
			elif not facs.is_empty():
				var fac_prefix := "车厂" if "war_factory" in facs else ("兵营" if "barracks" in facs else "设施")
				sup_tag = " %s·%d" % [fac_prefix, facs.size()] if sup != "cut" else " %s(断供)" % fac_prefix
				tag_col = Color("#ff6b6b") if sup == "cut" else Color("#38bdf8")
			elif sup == "rail":
				sup_tag = " 铁"
				tag_col = Color("#5cd2ff")
			elif sup == "road":
				sup_tag = " 通"
				tag_col = Color("#4ee08e")
			else:
				sup_tag = " 断供!"
				tag_col = Color("#ff6b6b")
			var mr_cnt := Rules.node_mine_refineries(state, nid)
			if mr_cnt > 0:
				if sup == "cut":
					sup_tag += " 矿场%d/%d(断供)" % [mr_cnt, WorldMap.MINE_REFINERY_MAX]
				else:
					sup_tag += " 矿场%d/%d(+$%d)" % [mr_cnt, WorldMap.MINE_REFINERY_MAX, Rules.node_mine_refinery_income(state, nid)]
					if base_kind.is_empty():
						tag_col = Color("#fde047")
			elif WorldMap.is_mine_node(nid) and sup != "cut" and Rules.mcv_mine_coverage_check(state, nid).ok:
				sup_tag += " 可建矿场"
			if d_cnt > 0:
				sup_tag += " 防%d" % d_cnt

		var full_txt := label + sup_tag
		var lw := font.get_string_size(full_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x
		var pill := Rect2(p + Vector2(-lw * 0.5 - 7.0, 20.0), Vector2(lw + 14.0, 20.0))
		_node_label_rects.append(pill)
		var border_col := Color("#fde047") if nid == selected_node else (Color("#5db8ff") if owner == "ally" else (Color("#2dd4bf") if owner == "neutral" else Color("#e05a5a")))
		if is_dim:
			border_col = border_col.darkened(0.45)
		c.draw_rect(pill, Color(0.04, 0.08, 0.14, 0.84))
		c.draw_rect(pill, border_col, false, 1.4 if nid == selected_node else 1.0)
		var name_w := font.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x
		c.draw_string(font, pill.position + Vector2(7.0, 14.0), label, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color("#94a3b8") if is_dim else Color("#f1f5f9"))
		if not sup_tag.is_empty():
			c.draw_string(font, pill.position + Vector2(7.0 + name_w, 14.0), sup_tag, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, tag_col)

func _draw_force_badges(c: Control) -> void:
	var sup_map: Dictionary = supply_info.get("status", {})
	var vis_map: Dictionary = intel_info.get("visibility", {})
	var font := ThemeDB.fallback_font
	var slots: Dictionary = Stage3DScript.ally_node_slots(state)
	var badges: Array = []

	# 1) 收集所有己方军团标牌（锚定在宽距 3D 停泊模型正上方）
	for legion: Dictionary in state.get("player_legions", []):
		if legion.get("units", []).is_empty():
			continue
		var nid := str(legion.node)
		var info: Dictionary = slots.get("legion:" + str(legion.id), {"slot": 0, "total": 1})
		var model_w: Vector3 = stage_3d.ally_actor_world_pos(nid, int(info.slot), int(info.total))
		var anchor_sp := _project_world_to_canvas(model_w + Vector3(0.0, 1.05, 0.0))
		var model_sp := _project_world_to_canvas(model_w + Vector3(0.0, 0.40, 0.0))
		badges.append({
			"type": "legion",
			"id": str(legion.id),
			"node": nid,
			"data": legion,
			"anchor": anchor_sp,
			"model_sp": model_sp,
			"rect": Rect2(anchor_sp - Vector2(44.0, 24.0), Vector2(88.0, 22.0))
		})

	# 2) 收集所有己方 MCV 标牌
	for mcv: Dictionary in state.get("player_mcvs", []):
		if not bool(mcv.get("alive", true)):
			continue
		var nid := str(mcv.node)
		var dep := bool(mcv.get("deployed", false))
		var model_w: Vector3
		if dep:
			model_w = stage_3d.node_world_pos(nid, stage_3d.LAND_Y) + Vector3(0.0, 1.75, -0.25)
		else:
			var info: Dictionary = slots.get("mcv:" + str(mcv.id), {"slot": 0, "total": 1})
			model_w = stage_3d.ally_actor_world_pos(nid, int(info.slot), int(info.total)) + Vector3(0.0, 1.15, 0.0)
		var anchor_sp := _project_world_to_canvas(model_w)
		var model_sp := _project_world_to_canvas(model_w - Vector3(0.0, 0.65, 0.0))
		badges.append({
			"type": "mcv",
			"id": str(mcv.id),
			"node": nid,
			"data": mcv,
			"anchor": anchor_sp,
			"model_sp": model_sp,
			"rect": Rect2(anchor_sp - Vector2(42.0, 22.0), Vector2(84.0, 20.0))
		})

	# 3) 收集可见敌军标牌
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
		var model_w: Vector3 = stage_3d.enemy_actor_world_pos(nid, slot, int(enemy_totals.get(nid, 1)))
		var anchor_sp := _project_world_to_canvas(model_w + Vector3(0.0, 1.05, 0.0))
		var model_sp := _project_world_to_canvas(model_w + Vector3(0.0, 0.40, 0.0))
		badges.append({
			"type": "enemy",
			"id": str(entry.id),
			"node": nid,
			"data": entry,
			"anchor": anchor_sp,
			"model_sp": model_sp,
			"rect": Rect2(anchor_sp - Vector2(30.0, 20.0), Vector2(60.0, 18.0))
		})

	# 4) 2D 标牌自动挤开排斥（保证任意缩放下部队标牌互不重叠、且绝不遮挡节点名！）
	_separate_badge_rects(badges, _node_label_rects)

	# 5) 绘制挤开后的清晰标牌、细引线与独立命中盒
	var badge_pulse := 0.5 + 0.5 * sin(_pulse_t * 1.8)
	var is_active_phase := str(state.get("phase", "")) == "active"
	for b_item: Dictionary in badges:
		var box: Rect2 = b_item.rect
		var b_center := box.get_center()
		var m_sp: Vector2 = b_item.model_sp
		if b_center.distance_to(m_sp) > 26.0:
			c.draw_line(b_center, m_sp, Color(0.75, 0.88, 1.0, 0.42), 1.2, true)
		var btype := str(b_item.type)
		var nid := str(b_item.node)
		if btype == "legion":
			var legion: Dictionary = b_item.data
			var is_sel := selected_actor_kind == "legion" and selected_actor_id == str(legion.id)
			var is_being_dragged := _dragging and _drag_actor_kind == "legion" and _drag_actor_id == str(legion.id)
			var cut := str(sup_map.get(nid, "cut")) == "cut"
			var ap := int(legion.get("ap", 0))
			var max_ap := int(legion.get("max_ap", 2))
			var can_act := is_active_phase and ap > 0
			var bg_col := Color(0.07, 0.22, 0.38, 0.94) if not cut else Color(0.42, 0.14, 0.10, 0.94)
			if not can_act:
				bg_col = bg_col.darkened(0.36)
			if is_being_dragged and _drag_started:
				bg_col.a = 0.42
			var border_col := Color("#ffffff") if is_being_dragged else (Color("#fde047") if is_sel else (Color("#ff6e54") if cut else (Color("#4ade80").lerp(Color("#86efac"), badge_pulse) if can_act else Color("#475569"))))
			c.draw_rect(box, bg_col)
			if is_being_dragged and not _drag_started:
				c.draw_rect(box.grow(3.0), Color("#fde047").lerp(Color.WHITE, badge_pulse), false, 2.2)
			c.draw_rect(box, border_col, false, 2.6 if is_being_dragged else (2.3 if is_sel else (1.8 if can_act else 1.0)))
			if is_being_dragged and _drag_started:
				c.draw_string(font, box.position + Vector2(box.size.x - 14.0, 12.0), "起", HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color("#fde047"))
			if can_act:
				c.draw_circle(box.position + Vector2(0.0, 0.0), 4.0 + 1.2 * badge_pulse, Color("#4ade80"))
				c.draw_circle(box.position + Vector2(0.0, 0.0), 2.0, Color.WHITE)
			var txt := "%s ×%d" % [str(legion.get("short", "军")), legion.units.size()]
			c.draw_string(font, box.position + Vector2(6.0, 13.0), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color.WHITE if can_act else Color("#94a3b8"))
			for k in max_ap:
				c.draw_circle(box.position + Vector2(box.size.x - 16.0 + k * 8.5, 9.0), 3.0, Color("#4ade80") if k < ap else Color("#334155"))
			var avg := Rules.average_hp(legion.units)
			var bar := Rect2(box.position + Vector2(4.0, 17.0), Vector2(box.size.x - 8.0, 3.0))
			c.draw_rect(bar, Color(0.06, 0.09, 0.12))
			var hp_col := Color("#4ade80") if avg >= 0.7 else (Color("#fbbf24") if avg >= 0.4 else Color("#f87171"))
			c.draw_rect(Rect2(bar.position, Vector2(bar.size.x * avg, bar.size.y)), hp_col)
			_actor_hitboxes.append({"kind": "legion", "id": str(legion.id), "node": nid, "rect": box.grow(4.0)})
			_actor_hitboxes.append({"kind": "legion", "id": str(legion.id), "node": nid, "rect": Rect2(m_sp - Vector2(28.0, 26.0), Vector2(56.0, 52.0))})
		elif btype == "mcv":
			var mcv: Dictionary = b_item.data
			var dep := bool(mcv.get("deployed", false))
			var is_sel := selected_actor_kind == "mcv" and selected_actor_id == str(mcv.id)
			var is_being_dragged := _dragging and _drag_actor_kind == "mcv" and _drag_actor_id == str(mcv.id)
			var ap := int(mcv.get("ap", 0))
			var max_ap := int(mcv.get("max_ap", 2))
			var can_act := is_active_phase and ap > 0 and not dep
			var bg_col := Color(0.38, 0.23, 0.05, 0.94) if (can_act or dep) else Color(0.22, 0.15, 0.06, 0.88)
			if is_being_dragged and _drag_started:
				bg_col.a = 0.42
			var border_col := Color("#ffffff") if is_being_dragged else (Color("#fde047") if is_sel else (Color("#fbbf24").lerp(Color("#fef08a"), badge_pulse) if can_act else Color("#92400e")))
			c.draw_rect(box, bg_col)
			if is_being_dragged and not _drag_started:
				c.draw_rect(box.grow(3.0), Color("#fde047").lerp(Color.WHITE, badge_pulse), false, 2.2)
			c.draw_rect(box, border_col, false, 2.6 if is_being_dragged else (2.3 if is_sel else (1.8 if can_act else 1.1)))
			if is_being_dragged and _drag_started:
				c.draw_string(font, box.position + Vector2(box.size.x - 14.0, 12.0), "起", HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color("#fde047"))
			if can_act:
				c.draw_circle(box.position + Vector2(0.0, 0.0), 4.0 + 1.2 * badge_pulse, Color("#fde047"))
				c.draw_circle(box.position + Vector2(0.0, 0.0), 2.0, Color.WHITE)
			var txt := "%s%s" % [str(mcv.get("short", "MCV")), "展" if dep else "车"]
			c.draw_string(font, box.position + Vector2(6.0, 14.0), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color("#fef3c7") if (can_act or dep) else Color("#b4a38a"))
			for k in max_ap:
				c.draw_circle(box.position + Vector2(box.size.x - 16.0 + k * 8.5, 10.0), 2.8, Color("#fde047") if k < ap else Color("#475569"))
			_actor_hitboxes.append({"kind": "mcv", "id": str(mcv.id), "node": nid, "rect": box.grow(4.0)})
			_actor_hitboxes.append({"kind": "mcv", "id": str(mcv.id), "node": nid, "rect": Rect2(m_sp - Vector2(28.0, 24.0), Vector2(56.0, 48.0))})
		else:
			var entry: Dictionary = b_item.data
			var confirmed := bool(entry.get("confirmed", false))
			var is_ft := str(entry.get("faction", "enemy")) == WorldMap.FACTION_FUTURETECH
			if is_ft:
				c.draw_rect(box, Color(0.84, 0.90, 0.97, 0.94) if confirmed else Color(0.56, 0.64, 0.74, 0.86))
				c.draw_rect(box, Color("#ffffff") if confirmed else Color("#cbd5e1"), false, 1.8 if confirmed else 1.2)
				var txt := "未来×%d" % int(entry.unit_count) if confirmed else "未来?%d" % int(entry.unit_count)
				c.draw_string(font, box.position + Vector2(5.0, 13.0), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color("#0f172a"))
			else:
				c.draw_rect(box, Color(0.42, 0.11, 0.14, 0.92) if confirmed else Color(0.24, 0.11, 0.13, 0.84))
				c.draw_rect(box, Color("#ff6b6b") if confirmed else Color(0.85, 0.45, 0.45, 0.65), false, 1.3 if confirmed else 1.0)
				var txt := "敌×%d" % int(entry.unit_count) if confirmed else "估?%d" % int(entry.unit_count)
				c.draw_string(font, box.position + Vector2(6.0, 13.0), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color("#ffe3e3") if confirmed else Color("#d9a9a9"))

func _separate_badge_rects(badges: Array, static_obstacles: Array) -> void:
	var pad := 6.0
	for _iter in 7:
		var moved := false
		# 1) 部队标牌彼此之间双向挤开
		for i in badges.size():
			for j in range(i + 1, badges.size()):
				var ra: Rect2 = (badges[i].rect as Rect2).grow(pad * 0.5)
				var rb: Rect2 = (badges[j].rect as Rect2).grow(pad * 0.5)
				if not ra.intersects(rb):
					continue
				var inter := ra.intersection(rb)
				var ca := ra.get_center()
				var cb := rb.get_center()
				var push := Vector2.ZERO
				if inter.size.y <= inter.size.x:
					var dy := (inter.size.y * 0.5 + 1.0) * (-1.0 if ca.y <= cb.y else 1.0)
					push = Vector2(0.0, dy)
				else:
					var dx := (inter.size.x * 0.5 + 1.0) * (-1.0 if ca.x <= cb.x else 1.0)
					push = Vector2(dx, 0.0)
				badges[i].rect = Rect2((badges[i].rect as Rect2).position + push, (badges[i].rect as Rect2).size)
				badges[j].rect = Rect2((badges[j].rect as Rect2).position - push, (badges[j].rect as Rect2).size)
				moved = true
		# 2) 部队标牌避让固定的节点名称胶囊
		for i in badges.size():
			for obs_raw in static_obstacles:
				var obs: Rect2 = (obs_raw as Rect2).grow(pad * 0.5)
				var r: Rect2 = (badges[i].rect as Rect2).grow(pad * 0.5)
				if not r.intersects(obs):
					continue
				var inter := r.intersection(obs)
				var cr := r.get_center()
				var co := obs.get_center()
				var push := Vector2.ZERO
				if inter.size.y <= inter.size.x:
					push = Vector2(0.0, (inter.size.y + 1.5) * (-1.0 if cr.y <= co.y else 1.0))
				else:
					push = Vector2((inter.size.x + 1.5) * (-1.0 if cr.x <= co.x else 1.0), 0.0)
				badges[i].rect = Rect2((badges[i].rect as Rect2).position + push, (badges[i].rect as Rect2).size)
				moved = true
		if not moved:
			break

func _draw_hover_drag_hint(c: Control) -> void:
	if str(state.get("phase", "")) != "active":
		return
	var can_drag := false
	var hint_pos := _hover_pos
	var actor_label := ""
	if not _hovered_badge.is_empty():
		var hk := str(_hovered_badge.get("kind", ""))
		var hid := str(_hovered_badge.get("id", ""))
		if _actor_can_move(hk, hid):
			can_drag = true
			var br: Rect2 = _hovered_badge.rect
			hint_pos = Vector2(br.get_center().x, br.position.y - 10.0)
			actor_label = str(Warzone.get_legion(hid, state).get("name", "军团")) if hk == "legion" else str(Warzone.get_mcv(hid, state).get("name", "MCV"))
	elif not hovered_node.is_empty():
		var mv := _first_movable_actor_at(hovered_node)
		if not mv.is_empty():
			can_drag = true
			hint_pos = node_screen_pos(hovered_node) + Vector2(0.0, -52.0)
			actor_label = str(Warzone.get_legion(str(mv.id), state).get("name", "军团")) if str(mv.kind) == "legion" else str(Warzone.get_mcv(str(mv.id), state).get("name", "MCV"))
	if not can_drag:
		return
	var font := ThemeDB.fallback_font
	var txt := "✋ 按住可拖动「%s」至高亮相邻点行军 (-1 AP)" % actor_label
	var tw := font.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x
	var px := clampf(hint_pos.x - tw * 0.5 - 12.0, 16.0, maxf(16.0, size.x - tw - 40.0))
	var py := clampf(hint_pos.y - 26.0, 68.0, maxf(68.0, size.y - 204.0))
	var pill := Rect2(Vector2(px, py), Vector2(tw + 24.0, 24.0))
	var pulse := 0.5 + 0.5 * sin(_pulse_t * 2.6)
	var bcol := Color("#4ade80").lerp(Color("#fde047"), pulse)
	c.draw_rect(pill.grow(2.0), Color(bcol.r, bcol.g, bcol.b, 0.22))
	c.draw_rect(pill, Color(0.04, 0.12, 0.18, 0.96))
	c.draw_rect(pill, bcol, false, 1.8)
	c.draw_string(font, pill.position + Vector2(12.0, 16.5), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color("#ecfdf5"))

func _drag_actor_visual_info() -> Dictionary:
	var country := str(state.get("country", WorldMap.FACTION_ALLIED))
	if _drag_actor_kind == "mcv":
		var mcv := Warzone.get_mcv(_drag_actor_id, state)
		return {
			"unit_id": WorldMap.mcv_unit_id(country),
			"name": str(mcv.get("name", "MCV 基地车")),
			"short": str(mcv.get("short", "MCV")) + "车",
			"color": Color("#ffd24a")
		}
	var leg := Warzone.get_legion(_drag_actor_id, state)
	var lead_id := "HTNK" if country == WorldMap.FACTION_SOVIET else "MTNK"
	var best_p := -1.0
	for u: Dictionary in leg.get("units", []):
		var p := WorldMap.unit_power(u)
		if p > best_p:
			best_p = p
			lead_id = str(u.id)
	return {
		"unit_id": lead_id,
		"name": str(leg.get("name", "军团")),
		"short": "%s ×%d" % [str(leg.get("short", "军")), leg.get("units", []).size()],
		"color": HouseColor.player_color()
	}

func _quad_bezier(p0: Vector2, p1: Vector2, p2: Vector2, t: float) -> Vector2:
	var inv := 1.0 - t
	return p0 * (inv * inv) + p1 * (2.0 * inv * t) + p2 * (t * t)

func _draw_glowing_drag_arrow(c: Control, a: Vector2, b: Vector2, col: Color, snapped: bool = false) -> void:
	var diff := b - a
	var dist := diff.length()
	if dist < 14.0:
		return
	var dir := diff / dist
	var lift := clampf(dist * 0.22, 24.0, 78.0)
	var ctrl := (a + b) * 0.5 + Vector2(0.0, -lift)
	var pts := PackedVector2Array()
	var steps := 24
	for i in range(steps + 1):
		pts.append(_quad_bezier(a, ctrl, b, float(i) / float(steps)))

	# 1) 三层立体发光弧线
	c.draw_polyline(pts, Color(col.r, col.g, col.b, 0.22 if not snapped else 0.34), 16.0 if snapped else 13.0, true)
	c.draw_polyline(pts, Color(col.r, col.g, col.b, 0.62 if not snapped else 0.80), 6.5 if snapped else 5.2, true)
	c.draw_polyline(pts, Color.WHITE.lerp(col, 0.35), 2.4, true)

	# 2) 沿拱弧高速奔涌的亮白箭头光珠
	var bead_cnt := maxi(3, int(dist / 42.0))
	var flow := fmod(_pulse_t * 0.55, 1.0)
	for bi in bead_cnt:
		var bt := fmod((float(bi) / float(bead_cnt)) + flow, 1.0)
		if bt < 0.08 or bt > 0.90:
			continue
		var bp := _quad_bezier(a, ctrl, b, bt)
		var bp_next := _quad_bezier(a, ctrl, b, minf(0.99, bt + 0.03))
		var bdir := (bp_next - bp).normalized()
		if bdir.length_squared() < 0.01:
			bdir = dir
		var tip_b := bp + bdir * 7.5
		var tail_b := bp - bdir * 5.5
		var perp_b := Vector2(-bdir.y, bdir.x) * 4.5
		c.draw_colored_polygon(PackedVector2Array([tip_b, bp + perp_b, tail_b, bp - perp_b]), Color(1.0, 1.0, 1.0, 0.94))

	# 3) 终点大号带白边实心方向箭头
	var tip_dir := (pts[steps] - pts[maxi(0, steps - 2)]).normalized()
	if tip_dir.length_squared() < 0.01:
		tip_dir = dir
	var tip := b - tip_dir * (10.0 if snapped else 4.0)
	var arrow_sz := 22.0 if snapped else 18.0
	var left := tip - tip_dir.rotated(0.44) * arrow_sz
	var right := tip - tip_dir.rotated(-0.44) * arrow_sz
	c.draw_colored_polygon(PackedVector2Array([tip, left, right]), col)
	c.draw_polyline(PackedVector2Array([left, tip, right, left]), Color.WHITE, 2.0, true)

func _draw_drag_ghost(c: Control, pos: Vector2, col: Color, snapped: bool, pulse: float) -> void:
	var vis := _drag_actor_visual_info()
	var tex: Texture2D = UnitModelViewScript.build_sprite3d_texture(str(vis.unit_id), false, vis.color, 0.375, true)
	var bob := sin(_pulse_t * 3.8) * 3.5
	var center := pos + Vector2(0.0, -14.0 + bob)
	var base_r := (28.0 if snapped else 23.0) + 3.0 * pulse
	# 发光悬浮底座圆环
	c.draw_circle(pos + Vector2(0.0, 2.0), base_r * 0.72, Color(col.r, col.g, col.b, 0.24))
	c.draw_arc(pos + Vector2(0.0, 2.0), base_r, 0.0, TAU, 28, Color(col.r, col.g, col.b, 0.92), 2.4, true)
	if tex != null:
		var tsz := tex.get_size()
		if tsz.x > 1.0 and tsz.y > 1.0:
			var target_h := 56.0 if snapped else 48.0
			var sc := minf(66.0 / tsz.x, target_h / tsz.y)
			var draw_sz := tsz * sc
			var draw_rect := Rect2(center - draw_sz * 0.5, draw_sz)
			c.draw_texture_rect(tex, draw_rect, false, Color(1.0, 1.0, 1.0, 0.92))
	# 紧贴幽灵单位的紧凑部队名牌
	var font := ThemeDB.fallback_font
	var short_txt := str(vis.short)
	var sw := font.get_string_size(short_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 11).x
	var tag_rect := Rect2(Vector2(center.x - sw * 0.5 - 7.0, pos.y + 8.0), Vector2(sw + 14.0, 18.0))
	c.draw_rect(tag_rect, Color(0.04, 0.09, 0.16, 0.95))
	c.draw_rect(tag_rect, col, false, 1.6)
	c.draw_string(font, tag_rect.position + Vector2(7.0, 13.0), short_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color.WHITE)

func _draw_target_brackets(c: Control, center: Vector2, radius: float, col: Color) -> void:
	var arm := 10.0
	for sx in [-1.0, 1.0]:
		for sy in [-1.0, 1.0]:
			var corner := center + Vector2(sx * radius, sy * radius)
			c.draw_line(corner, corner + Vector2(-sx * arm, 0.0), col, 2.8, true)
			c.draw_line(corner, corner + Vector2(0.0, -sy * arm), col, 2.8, true)

func _draw_drag_tooltip(c: Control) -> void:
	if _drag_from_node.is_empty():
		return
	var pa := node_screen_pos(_drag_from_node)
	var pulse := 0.5 + 0.5 * sin(_pulse_t * 3.4)
	var can_move := _actor_can_move(_drag_actor_kind, _drag_actor_id)
	var vis := _drag_actor_visual_info()
	var actor_name := str(vis.name)

	# 1) 起点抓取波纹 + 四向可拖动指示箭头（按下去瞬间立即可见！）
	var origin_col := Color("#fde047") if can_move else Color("#f87171")
	c.draw_arc(pa, 26.0 + 6.0 * pulse, 0.0, TAU, 32, Color(origin_col.r, origin_col.g, origin_col.b, 0.92), 3.4, true)
	var ripple_phase := fmod(_drag_press_time * 1.9, 1.0)
	c.draw_arc(pa, lerpf(24.0, 56.0, ripple_phase), 0.0, TAU, 32, Color(origin_col.r, origin_col.g, origin_col.b, (1.0 - ripple_phase) * 0.72), 2.2, true)
	if can_move and not _drag_started:
		var arrow_r := 34.0 + 5.0 * pulse
		for dir_v: Vector2 in [Vector2.UP, Vector2.DOWN, Vector2.LEFT, Vector2.RIGHT]:
			var tip_d := pa + dir_v * (arrow_r + 8.0)
			var perp_d := Vector2(-dir_v.y, dir_v.x) * 5.0
			var base_d := pa + dir_v * arrow_r
			c.draw_colored_polygon(PackedVector2Array([tip_d, base_d + perp_d, base_d - perp_d]), Color("#fde047").lerp(Color.WHITE, pulse))

	# 2) 解析当前拖动目标与行动类型
	var snap_node := _snap_drag_target(_drag_cur_pos) if _drag_started else ""
	var snapped_valid := false
	var title_line := "✋ 已抓住「%s」· 按住拖动行军" % actor_name
	var sub_line := "拖向任意高亮相邻节点松手即走 (-1 AP) · 原地松手仅选中"
	var col := Color("#fde047")
	var arrow_end := _drag_cur_pos

	if not can_move:
		col = Color("#f87171")
		title_line = "⚠「%s」本回合行动点（AP）已耗尽" % actor_name
		sub_line = "请点击右下角闪烁提醒切换其他可动部队，或结束回合"
	elif not snap_node.is_empty() and snap_node != _drag_from_node:
		var chk := Warzone.can_move_legion(_drag_actor_id, snap_node, state) if _drag_actor_kind == "legion" else Warzone.can_move_mcv(_drag_actor_id, snap_node, state)
		arrow_end = node_screen_pos(snap_node)
		if chk.ok:
			snapped_valid = true
			var snap_vis := str(intel_info.get("visibility", {}).get(snap_node, "unexplored"))
			var is_wild := snap_vis != "unexplored" and WorldMap.is_wild_node(snap_node) and not bool(state.get("nodes", {}).get(snap_node, {}).get("wild_looted", false))
			if snap_vis == "unexplored":
				col = Color("#38bdf8")
				title_line = "★ 松手立即探索未知区域 (-1 AP)"
				sub_line = "「%s」将驱散前沿黑雾并侦察周边敌情" % actor_name
			elif bool(chk.get("is_combat", false)):
				col = Color("#f87171")
				title_line = "⚔ 松手立即开战：%s (-1 AP)" % WorldMap.node_name(snap_node)
				sub_line = "弹出战前指挥简报（可亲自指挥 RTS 或自动战斗）"
			elif is_wild:
				col = Color("#fbbf24")
				title_line = "★ 松手夺占野区：%s (-1 AP)" % WorldMap.node_name(snap_node)
				sub_line = "肃清野区后立刻获取高额军费宝箱奖励"
			else:
				col = Color("#4ade80")
				title_line = "➔ 松手立即进军：%s (-1 AP)" % WorldMap.node_name(snap_node)
				sub_line = "「%s」将沿高亮路线推进至此据点" % actor_name
			# 磁吸锁定双层大靶环 + 四角瞄准括号
			c.draw_arc(arrow_end, 32.0 + 4.5 * pulse, 0.0, TAU, 32, col, 4.0, true)
			c.draw_arc(arrow_end, 42.0 - 3.0 * pulse, 0.0, TAU, 32, Color.WHITE.lerp(col, 0.35), 2.0, true)
			_draw_target_brackets(c, arrow_end, 36.0 + 2.5 * pulse, Color.WHITE.lerp(col, 0.3))
		else:
			col = Color("#f87171")
			title_line = "✕ 无法前往：%s" % WorldMap.node_name(snap_node)
			sub_line = str(chk.reason)
	elif _drag_started:
		col = Color("#7dd3fc")
		title_line = "✋ 正在拖动「%s」行军中..." % actor_name
		sub_line = "移至绿色/蓝色/红色高亮邻点松手即走 (-1 AP)"

	# 3) 拖动中画出立体弧形流光箭头 + 跟随鼠标/吸附落点的真实部队幽灵模型
	if _drag_started and can_move:
		_draw_glowing_drag_arrow(c, pa, arrow_end, col, snapped_valid)
		_draw_drag_ghost(c, arrow_end, col, snapped_valid, pulse)

	# 4) 醒目双行浮动提示卡片（按上去即刻可见，拖出后跟随光标/目标上方）
	var font := ThemeDB.fallback_font
	var tw1 := font.get_string_size(title_line, HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x
	var tw2 := font.get_string_size(sub_line, HORIZONTAL_ALIGNMENT_LEFT, -1, 11).x
	var box_w := maxf(tw1, tw2) + 28.0
	var box_h := 44.0
	var anchor := (arrow_end + Vector2(0.0, -56.0)) if (_drag_started and can_move) else (pa + Vector2(0.0, -52.0))
	var px := clampf(anchor.x - box_w * 0.5, 14.0, maxf(14.0, size.x - box_w - 14.0))
	var py := clampf(anchor.y - box_h, 66.0, maxf(66.0, size.y - box_h - 178.0))
	var pill := Rect2(Vector2(px, py), Vector2(box_w, box_h))
	c.draw_rect(pill.grow(3.0), Color(col.r, col.g, col.b, 0.24 + 0.16 * pulse))
	c.draw_rect(pill, Color(0.04, 0.08, 0.15, 0.97))
	c.draw_rect(pill, col.lerp(Color.WHITE, 0.25 * pulse), false, 2.2)
	c.draw_string(font, pill.position + Vector2(14.0, 18.0), title_line, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, col.lerp(Color.WHITE, 0.35))
	c.draw_string(font, pill.position + Vector2(14.0, 35.0), sub_line, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color("#dbeafe"))

func _draw_tech_coverage_overlay(c: Control) -> void:
	if state.is_empty():
		return
	var vis_map: Dictionary = intel_info.get("visibility", {})
	var nodes_state: Dictionary = state.get("nodes", {})
	var hops_bonus := int(Rules.tech_mods().get("tech_hops_bonus", 0))
	var mcv_def_hops := Rules.mcv_defense_range()
	var wf_hops := Rules.production_range("war_factory")
	var bar_hops := Rules.production_range("barracks")
	var sy_hops := Rules.production_range("shipyard")
	var has_rad := Rules.has_global_tech(state, "radar")
	var has_lab := Rules.has_global_tech(state, "tech_lab")
	var has_spy := Rules.has_global_tech(state, "spy_clone")
	var font := ThemeDB.fallback_font
	var pulse := 0.5 + 0.5 * sin(_pulse_t * 2.0)

	# 顶部醒目「全局科技 + 车厂/兵营/船厂局部建造范围」图例条
	var legend_txt := "全局科技：雷达[%s] · 高科[%s] · 特勤[%s]  ｜  建造范围：车厂%d跳 · 兵营%d跳 · 船厂%d跳 · MCV%d跳" % [
		"✓全图" if has_rad else "未建",
		"✓全图" if has_lab else "未建",
		"✓全图" if has_spy else "未建",
		wf_hops, bar_hops, sy_hops, mcv_def_hops
	]
	var lw := font.get_string_size(legend_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 11).x
	var lpill := Rect2(Vector2(maxf(20.0, (size.x - lw - 24.0) * 0.5), 68.0), Vector2(lw + 24.0, 22.0))
	c.draw_rect(lpill, Color(0.04, 0.08, 0.16, 0.92))
	c.draw_rect(lpill, Color("#38bdf8"), false, 1.3)
	c.draw_string(font, lpill.position + Vector2(12.0, 15.0), legend_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color("#e0f2fe"))

	var safe_rect := Rect2(Vector2(24.0, 96.0), Vector2(maxf(80.0, size.x - 48.0), maxf(80.0, size.y - 256.0)))
	for row: Dictionary in WorldMap.all_nodes():
		var nid := str(row.id)
		if str(vis_map.get(nid, "unexplored")) == "unexplored":
			continue
		var p := node_screen_pos(nid)
		if not safe_rect.has_point(p):
			continue
		var prod_tags: Array[String] = []
		var prod_min_d := 999
		var prod_col := Color("#4ade80")
		var d_wf := Rules.nearest_tech_hops(state, nid, "war_factory", wf_hops)
		if d_wf <= wf_hops:
			prod_tags.append("车")
			prod_min_d = mini(prod_min_d, d_wf)
		var d_bar := Rules.nearest_tech_hops(state, nid, "barracks", bar_hops)
		if d_bar <= bar_hops:
			prod_tags.append("兵")
			prod_min_d = mini(prod_min_d, d_bar)
		var d_sy := Rules.nearest_tech_hops(state, nid, "shipyard", sy_hops)
		if d_sy <= sy_hops:
			prod_tags.append("船")
			prod_min_d = mini(prod_min_d, d_sy)
			prod_col = Color("#38bdf8") if prod_tags.size() == 1 else Color("#2dd4bf")

		var best_tag := ""
		var best_col := Color("#475569")
		if not prod_tags.is_empty():
			var show_max := sy_hops if (prod_tags.size() == 1 and prod_tags[0] == "船") else wf_hops
			best_tag = "%s %d/%d跳" % ["·".join(prod_tags), prod_min_d, show_max]
			best_col = prod_col
		else:
			var d_mcv := Rules.nearest_base_hops(state, nid, mcv_def_hops)
			if d_mcv <= mcv_def_hops:
				best_tag = "MCV %d/%d跳" % [d_mcv, mcv_def_hops]
				best_col = Color("#fde047")
			else:
				var sw_h := 4 + hops_bonus
				var d_sw := Rules.nearest_tech_hops(state, nid, "super_weapon", sw_h)
				if d_sw <= sw_h:
					best_tag = "超武 %d/%d跳" % [d_sw, sw_h]
					best_col = Color("#f472b6")
				else:
					var d_tsw := Rules.nearest_tech_hops(state, nid, "tactical_sw", sw_h)
					if d_tsw <= sw_h:
						best_tag = "战术超武 %d/%d跳" % [d_tsw, sw_h]
						best_col = Color("#fb7185")

		if not best_tag.is_empty():
			var r := 31.0 + 3.5 * pulse
			c.draw_circle(p, r, Color(best_col.r, best_col.g, best_col.b, 0.10))
			c.draw_arc(p, r, 0.0, TAU, 28, Color(best_col.r, best_col.g, best_col.b, 0.72), 2.0, true)
			var tw := font.get_string_size(best_tag, HORIZONTAL_ALIGNMENT_LEFT, -1, 10).x
			var pill := Rect2(p + Vector2(-tw * 0.5 - 5.0, -46.0), Vector2(tw + 10.0, 16.0))
			c.draw_rect(pill, Color(0.04, 0.07, 0.14, 0.90))
			c.draw_rect(pill, best_col, false, 1.1)
			c.draw_string(font, pill.position + Vector2(5.0, 12.0), best_tag, HORIZONTAL_ALIGNMENT_LEFT, -1, 10, best_col)
		elif str(nodes_state.get(nid, {}).get("owner", "")) == "ally":
			c.draw_arc(p, 29.0, 0.0, TAU, 20, Color(0.95, 0.45, 0.35, 0.48), 1.4, true)

func _draw_move_trails(c: Control) -> void:
	if _move_trails.is_empty():
		return
	for tr: Dictionary in _move_trails:
		var pa := node_screen_pos(str(tr.from))
		var pb := node_screen_pos(str(tr.to))
		var p := clampf(float(tr.t) / maxf(0.01, float(tr.dur)), 0.0, 1.0)
		var col: Color = tr.col
		var fade := 1.0 - p
		var lift := clampf(pa.distance_to(pb) * 0.20, 20.0, 64.0)
		var ctrl := (pa + pb) * 0.5 + Vector2(0.0, -lift)
		var pts := PackedVector2Array()
		for i in 19:
			pts.append(_quad_bezier(pa, ctrl, pb, float(i) / 18.0))
		c.draw_polyline(pts, Color(col.r, col.g, col.b, fade * 0.55), 8.0 * fade + 2.0, true)
		c.draw_polyline(pts, Color(1.0, 1.0, 1.0, fade * 0.85), 2.5, true)
		var head := _quad_bezier(pa, ctrl, pb, minf(1.0, p * 1.4))
		c.draw_circle(head, 7.0 * fade + 3.0, Color(1.0, 1.0, 1.0, fade * 0.95))
		c.draw_arc(pb, lerpf(16.0, 52.0, p), 0.0, TAU, 28, Color(col.r, col.g, col.b, fade * 0.9), 3.0 * fade + 1.0, true)

func _draw_hover_combat_preview(c: Control) -> void:
	if hovered_node.is_empty() or str(state.get("phase", "")) != "active" or selected_actor_kind != "legion":
		return
	if str(intel_info.get("visibility", {}).get(hovered_node, "unexplored")) == "unexplored":
		return
	var chk := Warzone.can_move_legion(selected_actor_id, hovered_node, state)
	if not chk.ok or not bool(chk.get("is_combat", false)):
		return
	var enemies: Array = []
	for ef: Dictionary in state.get("enemy_forces", []):
		if str(ef.node) == hovered_node and not ef.units.is_empty():
			enemies.append(str(ef.id))
	if enemies.is_empty():
		return
	var leg := Warzone.get_legion(selected_actor_id, state)
	var fake_eng := {
		"id": "preview",
		"kind": "assault",
		"node": hovered_node,
		"legion_id": selected_actor_id,
		"enemy_ids": enemies,
		"supply_status": str(supply_info.get("status", {}).get(str(leg.node), "road"))
	}
	var prev := Rules.preview_auto_resolve(state, fake_eng)
	var p := node_screen_pos(hovered_node)
	var card_w := 236.0
	var card_h := 66.0
	var cx := clampf(p.x - card_w * 0.5, 18.0, maxf(18.0, size.x - card_w - 18.0))
	var cy := clampf(p.y - 108.0, 68.0, maxf(68.0, size.y - card_h - 170.0))
	var box := Rect2(Vector2(cx, cy), Vector2(card_w, card_h))
	c.draw_rect(box, Color(0.05, 0.09, 0.15, 0.95))
	c.draw_rect(box, Color("#fbbf24"), false, 1.8)
	var font := ThemeDB.fallback_font
	c.draw_string(font, box.position + Vector2(10, 18), "进攻预演 · %s（胜率 %d%%）" % [WorldMap.node_name(hovered_node), int(prev.win_chance)], HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color("#fde047"))
	var bar := Rect2(box.position + Vector2(10, 26), Vector2(card_w - 20, 9))
	c.draw_rect(bar, Color("#7f1d1d"))
	c.draw_rect(Rect2(bar.position, Vector2(bar.size.x * clampf(float(prev.win_chance) / 100.0, 0.05, 0.95), bar.size.y)), Color("#22c55e"))
	c.draw_string(font, box.position + Vector2(10, 52), "拖拽松手或右键即弹出战前拨款开战", HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color("#cbd5e1"))

func _draw_legend(c: Control) -> void:
	var origin := Vector2(18.0, size.y - 172.0)
	if origin.y < 80.0:
		return
	var text := "3D大疆域：点击单位/节点高亮可行道路 · 拖空白处/WASD平移 · 滚轮缩放 · Tab 切可动单位 · 拖拽/右键行军 (-1 AP)"
	var font := ThemeDB.fallback_font
	var tw := minf(size.x - 36.0, font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 11).x + 18.0)
	c.draw_rect(Rect2(origin, Vector2(tw, 22.0)), Color(0.04, 0.07, 0.12, 0.84))
	c.draw_rect(Rect2(origin, Vector2(tw, 22.0)), Color(0.24, 0.42, 0.60, 0.55), false, 1.0)
	c.draw_string(font, origin + Vector2(9.0, 15.0), text, HORIZONTAL_ALIGNMENT_LEFT, tw - 16.0, 11, Color("#cfe2f5"))

func _draw_locked_overlay(c: Control) -> void:
	c.draw_rect(Rect2(Vector2.ZERO, size), Color(0.03, 0.05, 0.08, 0.64))
	var stripe_col := Color(0.95, 0.72, 0.24, 0.08)
	var step := 36.0
	var x := -size.y
	while x < size.x + size.y:
		c.draw_line(Vector2(x, 0.0), Vector2(x + size.y, size.y), stripe_col, 6.0)
		x += step
	var center := size * 0.5
	var pill := Rect2(center - Vector2(138.0, 58.0), Vector2(276.0, 116.0))
	c.draw_rect(pill, Color(0.07, 0.09, 0.13, 0.92))
	c.draw_rect(pill, Color("#f2b64b"), false, 2.0)
	c.draw_arc(center + Vector2(0.0, -24.0), 11.0, PI, TAU, 20, Color("#ffd97a"), 3.2)
	c.draw_rect(Rect2(center + Vector2(-15.0, -24.0), Vector2(30.0, 22.0)), Color("#ffd97a"))
	c.draw_circle(center + Vector2(0.0, -14.0), 3.0, Color("#241707"))
	var font := ThemeDB.fallback_font
	var title := "战区指挥 · 已锁定"
	var tw := font.get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, 17).x
	c.draw_string(font, center + Vector2(-tw * 0.5, 22.0), title, HORIZONTAL_ALIGNMENT_LEFT, -1, 17, Color("#ffe39e"))
	var sub := "该模式仍在制作与调优中，敬请期待"
	var sw := font.get_string_size(sub, HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x
	c.draw_string(font, center + Vector2(-sw * 0.5, 42.0), sub, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color("#cbd8e6"))

func _selected_actor_node() -> String:
	if selected_actor_kind == "legion":
		return str(Warzone.get_legion(selected_actor_id, state).get("node", ""))
	if selected_actor_kind == "mcv":
		return str(Warzone.get_mcv(selected_actor_id, state).get("node", ""))
	return ""

func _actor_can_move(kind: String, id: String) -> bool:
	if str(state.get("phase", "")) != "active" or id.is_empty():
		return false
	if kind == "legion":
		var leg := Warzone.get_legion(id, state)
		return not leg.is_empty() and not leg.units.is_empty() and int(leg.get("ap", 0)) > 0
	if kind == "mcv":
		var mcv := Warzone.get_mcv(id, state)
		return not mcv.is_empty() and bool(mcv.get("alive", true)) and not bool(mcv.get("deployed", false)) and int(mcv.get("ap", 0)) > 0
	return false

func _selected_actor_can_move() -> bool:
	return _actor_can_move(selected_actor_kind, selected_actor_id)

func _first_movable_actor_at(node_id: String) -> Dictionary:
	if str(state.get("phase", "")) != "active":
		return {}
	for leg: Dictionary in state.get("player_legions", []):
		if str(leg.node) == node_id and not leg.units.is_empty() and int(leg.get("ap", 0)) > 0:
			return {"kind": "legion", "id": str(leg.id)}
	for mcv: Dictionary in state.get("player_mcvs", []):
		if str(mcv.node) == node_id and bool(mcv.get("alive", true)) and not bool(mcv.get("deployed", false)) and int(mcv.get("ap", 0)) > 0:
			return {"kind": "mcv", "id": str(mcv.id)}
	return {}

func _reachable_targets_for(kind: String, id: String, from_n: String) -> Dictionary:
	if str(state.get("phase", "")) != "active" or from_n.is_empty() or id.is_empty():
		return {}
	return Warzone.reachable_move_targets(kind, id, state)

func _reachable_targets_for_selected() -> Dictionary:
	return _reachable_targets_for(selected_actor_kind, selected_actor_id, _selected_actor_node())

## 统一计算当前点击/选中/拖拽起点的全部可行走道路与阻断道路，供 3D 沙盘、2D 覆盖层与快捷栏共用
func _compute_road_preview() -> Dictionary:
	if state.is_empty() or locked_overlay:
		return {}
	var origin := ""
	var actor_kind := ""
	var actor_id := ""
	var mode := "none"

	if _dragging and not _drag_from_node.is_empty():
		origin = _drag_from_node
		actor_kind = _drag_actor_kind
		actor_id = _drag_actor_id
		mode = "actor_move" if _actor_can_move(actor_kind, actor_id) else "actor_exhausted"
	else:
		origin = selected_node if not selected_node.is_empty() else _selected_actor_node()
		if origin.is_empty() or WorldMap.node(origin).is_empty():
			return {}
		var vis_origin := str(intel_info.get("visibility", {}).get(origin, "unexplored"))
		if vis_origin == "unexplored":
			return {}
		if _selected_actor_node() == origin and not selected_actor_id.is_empty():
			actor_kind = selected_actor_kind
			actor_id = selected_actor_id
			mode = "actor_move" if _actor_can_move(actor_kind, actor_id) else "actor_exhausted"
		else:
			mode = "inspect_node"

	if origin.is_empty() or WorldMap.node(origin).is_empty():
		return {}

	var vis_map: Dictionary = intel_info.get("visibility", {})
	var nodes_state: Dictionary = state.get("nodes", {})
	var walkable: Dictionary = {}
	var blocked: Dictionary = {}

	for nb: String in WorldMap.neighbors(origin):
		var edge := WorldMap.edge_between(origin, nb)
		var is_rail := bool(edge.get("rail", false))
		var nb_vis := str(vis_map.get(nb, "unexplored"))
		var is_unexplored := nb_vis == "unexplored"
		var nb_state: Dictionary = nodes_state.get(nb, {})
		var nb_broken := bool(nb_state.get("bridge_broken", false))
		var is_wild_loot := not is_unexplored and WorldMap.is_wild_node(nb) and not bool(nb_state.get("wild_looted", false))

		if mode == "actor_move":
			var chk := Warzone.can_move_legion(actor_id, nb, state) if actor_kind == "legion" else Warzone.can_move_mcv(actor_id, nb, state)
			if chk.ok:
				var is_combat := bool(chk.get("is_combat", false))
				var bridge_assault := bool(chk.get("bridge_assault", false))
				var status := "move"
				var col := Color("#4ade80")
				var label := "铁路通行" if is_rail else "可通行"
				var drag_label := "拖至此进军"
				if is_unexplored:
					status = "explore"
					col = Color("#38bdf8")
					label = "可探索"
					drag_label = "拖至此探索"
					is_combat = false
				elif bridge_assault:
					status = "combat"
					col = Color("#f87171")
					label = "强渡夺桥"
					drag_label = "拖至此强渡"
				elif is_combat:
					status = "combat"
					col = Color("#f87171")
					label = "可进攻"
					drag_label = "拖至此开战"
				elif is_wild_loot:
					status = "wild"
					col = Color("#fbbf24")
					label = "可夺野"
					drag_label = "拖至此夺野"
				walkable[nb] = {
					"status": status,
					"label": label,
					"drag_label": drag_label,
					"color": col,
					"is_combat": is_combat,
					"is_wild": is_wild_loot,
					"is_unexplored": is_unexplored,
					"is_rail": is_rail,
					"bridge_assault": bridge_assault
				}
			else:
				var bcol := Color("#ef4444") if nb_broken else (Color("#f59e0b") if actor_kind == "mcv" else Color("#f87171"))
				var short_lbl := "断桥" if nb_broken else ("MCV禁入" if actor_kind == "mcv" else "不可行")
				blocked[nb] = {
					"status": "blocked",
					"short_label": short_lbl,
					"reason": str(chk.get("reason", "不可通行")),
					"color": bcol,
					"is_rail": is_rail,
					"is_unexplored": is_unexplored
				}
		else:
			var is_mobile_mcv := actor_kind == "mcv" and not bool(Warzone.get_mcv(actor_id, state).get("deployed", false))
			if is_mobile_mcv:
				if nb_broken:
					blocked[nb] = {"status": "blocked", "short_label": "断桥", "reason": "断桥阻断", "color": Color("#ef4444"), "is_rail": is_rail, "is_unexplored": is_unexplored}
				elif str(nb_state.get("owner", "")) != "ally":
					blocked[nb] = {"status": "blocked", "short_label": "MCV禁入", "reason": "需先清敌占领", "color": Color("#f59e0b"), "is_rail": is_rail, "is_unexplored": is_unexplored}
				else:
					walkable[nb] = {
						"status": "preview",
						"label": "铁路连通" if is_rail else "可行道路",
						"drag_label": "铁路连通" if is_rail else "可行道路",
						"color": Color("#38bdf8"),
						"is_combat": false,
						"is_wild": false,
						"is_unexplored": is_unexplored,
						"is_rail": is_rail,
						"bridge_assault": false
					}
			else:
				if nb_broken:
					blocked[nb] = {"status": "blocked", "short_label": "断桥", "reason": "断桥阻断", "color": Color("#ef4444"), "is_rail": is_rail, "is_unexplored": is_unexplored}
				else:
					walkable[nb] = {
						"status": "explore" if is_unexplored else "preview",
						"label": "探索道路" if is_unexplored else ("铁路连通" if is_rail else "可行道路"),
						"drag_label": "探索道路" if is_unexplored else ("铁路连通" if is_rail else "可行道路"),
						"color": Color("#38bdf8"),
						"is_combat": false,
						"is_wild": is_wild_loot,
						"is_unexplored": is_unexplored,
						"is_rail": is_rail,
						"bridge_assault": false
					}

	# 追加跨 2..N 格单纯安全行军可达节点（仅 actor_move 态显示）
	if mode == "actor_move":
		var all_reach := Warzone.reachable_move_targets(actor_kind, actor_id, state)
		for dst_raw in all_reach:
			var dst := str(dst_raw)
			if walkable.has(dst):
				continue
			var chk: Dictionary = all_reach[dst_raw]
			var hops := int(chk.get("hops", 1))
			if hops < 2:
				continue
			var dst_state: Dictionary = nodes_state.get(dst, {})
			var dst_vis := str(vis_map.get(dst, "unexplored"))
			var is_wild_loot := dst_vis != "unexplored" and WorldMap.is_wild_node(dst) and not bool(dst_state.get("wild_looted", false))
			walkable[dst] = {
				"status": "wild" if is_wild_loot else "move",
				"label": "跨%d格夺野" % hops if is_wild_loot else "跨%d格行军" % hops,
				"drag_label": "拖至此跨%d格" % hops,
				"color": Color("#fbbf24") if is_wild_loot else Color("#2dd4bf"),
				"is_combat": false,
				"is_wild": is_wild_loot,
				"is_unexplored": false,
				"is_rail": false,
				"bridge_assault": false,
				"hops": hops,
				"path": chk.get("path", [origin, dst])
			}

	return {
		"origin": origin,
		"mode": mode,
		"actor_kind": actor_kind,
		"actor_id": actor_id,
		"walkable": walkable,
		"blocked": blocked
	}

## ==================== V5 实时活沙盘 2D 覆盖层（行军路线 / 施工条 / 实时交火 / 飘字 / 现场放置） ====================

func _draw_realtime_marches(c: Control) -> void:
	var marches: Array = state.get("rt_marches", [])
	if marches.is_empty():
		return
	var font := ThemeDB.fallback_font
	for m: Dictionary in marches:
		var side := str(m.get("side", "ally"))
		var pnorm := RealtimeSim.march_norm_pos(m)
		# 严格黑幕：未进入实时视野的敌军行军完全隐身！
		if side != "ally" and is_instance_valid(stage_3d) and not stage_3d.shroud_is_live_at_norm(pnorm):
			continue
		var path: Array = m.get("path", [])
		var idx := clampi(int(m.get("seg_idx", 0)), 0, maxi(0, path.size() - 1))
		var cur_sp := _project_world_to_canvas(stage_3d.norm_to_world(pnorm, stage_3d.LAND_Y + 0.35)) if is_instance_valid(stage_3d) else size * 0.5
		var col := Color("#fbbf24") if str(m.get("actor_kind", "")) == "mcv" else (Color("#38bdf8") if side == "ally" else Color("#ff5b4a"))
		# 画剩余行军虚线路径
		var prev_p := cur_sp
		for i in range(idx + 1, path.size()):
			var next_sp := node_screen_pos(str(path[i]))
			c.draw_dashed_line(prev_p, next_sp, Color(col.r, col.g, col.b, 0.85), 2.4, 7.0)
			prev_p = next_sp
		# 车队状态小胶囊
		var lbl := "MCV 行军中" if str(m.get("actor_kind", "")) == "mcv" else ("▶ 进军中" if side == "ally" else "⚠ 敌军逼近!")
		var tw := font.get_string_size(lbl, HORIZONTAL_ALIGNMENT_LEFT, -1, 10).x
		var pill := Rect2(cur_sp + Vector2(-tw * 0.5 - 6.0, -30.0), Vector2(tw + 12.0, 17.0))
		c.draw_rect(pill, Color(0.03, 0.06, 0.11, 0.92))
		c.draw_rect(pill, col, false, 1.3)
		c.draw_string(font, pill.position + Vector2(6.0, 12.5), lbl, HORIZONTAL_ALIGNMENT_LEFT, -1, 10, col)

func _draw_realtime_builds(c: Control) -> void:
	var q: Array = state.get("rt_build_queue", [])
	if q.is_empty():
		return
	var font := ThemeDB.fallback_font
	var per_node_idx: Dictionary = {}
	for job: Dictionary in q:
		var nid := str(job.get("node", ""))
		if nid.is_empty():
			continue
		var slot := int(per_node_idx.get(nid, 0))
		per_node_idx[nid] = slot + 1
		var p := node_screen_pos(nid) + Vector2(0.0, 44.0 + float(slot) * 20.0)
		var dur := maxf(0.1, float(job.get("duration", 4.0)))
		var frac := clampf(float(job.get("elapsed", 0.0)) / dur, 0.0, 1.0)
		var w := 116.0
		var box := Rect2(p - Vector2(w * 0.5, 8.0), Vector2(w, 16.0))
		c.draw_rect(box, Color(0.03, 0.08, 0.06, 0.94))
		c.draw_rect(Rect2(box.position + Vector2(1.0, 1.0), Vector2((w - 2.0) * frac, 14.0)), Color(0.16, 0.68, 0.36, 0.85))
		c.draw_rect(box, Color("#4ade80"), false, 1.2)
		var txt := "⚒ %s %d%%" % [str(job.get("label", "施工")), int(round(frac * 100.0))]
		c.draw_string(font, box.position + Vector2(5.0, 12.0), txt, HORIZONTAL_ALIGNMENT_LEFT, w - 8.0, 10, Color("#f0fdf4"))

func _draw_realtime_skirmishes(c: Control) -> void:
	var sks: Array = state.get("rt_skirmishes", [])
	if sks.is_empty():
		return
	var font := ThemeDB.fallback_font
	for sk: Dictionary in sks:
		var nid := str(sk.get("node", ""))
		var p := node_screen_pos(nid) + Vector2(0.0, -56.0)
		var a_cnt := 0
		for lid: String in sk.get("ally_legion_ids", []):
			a_cnt += (Warzone.get_legion(lid, state).get("units", []) as Array).size()
		var e_cnt := 0
		for eid: String in sk.get("enemy_force_ids", []):
			for ef: Dictionary in state.get("enemy_forces", []):
				if str(ef.get("id", "")) == eid:
					e_cnt += (ef.get("units", []) as Array).size()
		var d_cnt := Rules.node_defense_count(state, nid) if str(state.get("nodes", {}).get(nid, {}).get("owner", "")) == "ally" else 0
		var info_txt := "⚔ 激战 我%d%s vs 敌%d" % [a_cnt, ("+塔%d" % d_cnt) if d_cnt > 0 else "", e_cnt]
		var box := Rect2(p - Vector2(96.0, 22.0), Vector2(192.0, 44.0))
		c.draw_rect(box, Color(0.12, 0.04, 0.04, 0.95))
		c.draw_rect(box, Color("#f97316"), false, 1.8)
		c.draw_string(font, box.position + Vector2(8.0, 15.0), info_txt, HORIZONTAL_ALIGNMENT_LEFT, 176.0, 11, Color("#fed7aa"))

		# 一键接管进入真实 RTS 战场按钮！
		var btn_rect := Rect2(box.position + Vector2(8.0, 20.0), Vector2(176.0, 20.0))
		var pulse := 0.5 + 0.5 * sin(_pulse_t * 4.2)
		var btn_bg := Color(0.55, 0.22, 0.04, 0.96).lerp(Color(0.85, 0.36, 0.06, 0.98), pulse)
		c.draw_rect(btn_rect, btn_bg)
		c.draw_rect(btn_rect, Color("#fde047"), false, 1.3)
		var btn_txt := "⚔ 亲自接管 RTS 战场" if bool(sk.get("is_major_base", false)) else "⚔ 切入 RTS 亲自微操"
		var btw := font.get_string_size(btn_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 11).x
		c.draw_string(font, Vector2(btn_rect.position.x + (btn_rect.size.x - btw) * 0.5, btn_rect.position.y + 14.0), btn_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color("#fef9c3"))
		_skirmish_btn_hitboxes.append({"skirmish_id": str(sk.get("id", "")), "rect": btn_rect})

func _draw_realtime_popups(c: Control) -> void:
	if _rt_popups.is_empty():
		return
	var font := ThemeDB.fallback_font
	for pop: Dictionary in _rt_popups:
		var nid := str(pop.get("node", ""))
		if nid.is_empty():
			continue
		var frac := clampf(float(pop.get("t", 0.0)) / maxf(0.1, float(pop.get("dur", 2.0))), 0.0, 1.0)
		var base_p := node_screen_pos(nid) + Vector2(0.0, -34.0 - frac * 38.0)
		var col: Color = pop.get("color", Color("#fde047"))
		col.a = clampf((1.0 - frac) * 1.4, 0.0, 1.0)
		var txt := str(pop.get("text", ""))
		var tw := font.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x
		c.draw_string(font, base_p + Vector2(-tw * 0.5 + 1.0, 1.0), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color(0, 0, 0, col.a * 0.85))
		c.draw_string(font, base_p + Vector2(-tw * 0.5, 0.0), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, col)

func _draw_placement_overlay(c: Control) -> void:
	var font := ThemeDB.fallback_font
	var kind := str(placement_mode.get("kind", ""))
	var item_id := str(placement_mode.get("item_id", ""))
	var lbl := str(placement_mode.get("label", "建筑"))
	var cnt := int(placement_mode.get("count", 1))
	var lid := selected_actor_id if selected_actor_kind == "legion" else ""
	var pulse := 0.5 + 0.5 * sin(_pulse_t * 3.8)
	# 高亮所有合法可现场建造的己方据点！
	for row: Dictionary in WorldMap.all_nodes():
		var nid := str(row.id)
		var chk := Warzone.can_queue_realtime_build(kind, nid, item_id, cnt, lid)
		if bool(chk.get("ok", false)):
			var p := node_screen_pos(nid)
			c.draw_arc(p, 26.0 + 4.0 * pulse, 0.0, TAU, 28, Color(0.28, 0.92, 0.52, 0.72 + 0.25 * pulse), 2.5, true)
	# 跟随鼠标提示条
	var tip := "⚒ 现场建造「%s」：左键点击绿色亮圈据点直接拍下（右键/Esc 取消）" % lbl
	var tip_col := Color("#4ade80")
	if not hovered_node.is_empty():
		var hchk := Warzone.can_queue_realtime_build(kind, hovered_node, item_id, cnt, lid)
		if bool(hchk.get("ok", false)):
			var spd_tag := " · MCV加速!" if bool(hchk.get("fast_bonus", false)) else ""
			tip = "✓ 左键在「%s」建造 %s（$%d · %.1fs%s）" % [WorldMap.node_name(hovered_node), lbl, int(hchk.get("cost", 0)), float(hchk.get("duration", 4.0)), spd_tag]
			tip_col = Color("#4ade80")
		else:
			tip = "✕ %s：%s" % [WorldMap.node_name(hovered_node), str(hchk.get("reason", "不可在此建造"))]
			tip_col = Color("#f87171")
	var tw := font.get_string_size(tip, HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x
	var box := Rect2(_hover_pos + Vector2(18.0, -34.0), Vector2(tw + 18.0, 24.0))
	box.position.x = clampf(box.position.x, 12.0, maxf(12.0, size.x - box.size.x - 12.0))
	box.position.y = clampf(box.position.y, 72.0, maxf(72.0, size.y - box.size.y - 12.0))
	c.draw_rect(box, Color(0.03, 0.06, 0.10, 0.94))
	c.draw_rect(box, tip_col, false, 1.5)
	c.draw_string(font, box.position + Vector2(9.0, 16.5), tip, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, tip_col)
