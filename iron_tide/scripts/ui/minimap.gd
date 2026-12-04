extends Control
class_name MiniMap
const _COUNTERS = preload("res://scripts/world/battle_call_counters.gd")
## 小地图：绘制战场缩略图，可点击/拖动来移动相机。

var _redraw_left := 0.0
var _camera_layer: Node2D
var battle: Battle
const Contacts=preload("res://scripts/expedition/contact_catalog.gd")
const FutureTechStory=preload("res://scripts/expedition/futuretech_story.gd")
var radio_contact_id:=""
var _radio_portrait: TextureRect
var _radio_frame: ReferenceRect
var _radio_phase := 0.0
const RADIO_PULSE_SECONDS := 1.4
var objectives
var _dragging: bool = false
var _right_press := Vector2.INF
var _radar_history := PackedVector2Array()
var _radar_cursor := -1
var _radar_jump_ms := -1000
const Hotkeys = preload("res://scripts/ui/battle_hotkeys.gd")
const CampaignMarks = preload("res://scripts/ui/campaign_objective_marks.gd")
const PUBLIC_PINGS := ["friendly_support", "campaign_site", "campaign_discovery"]
var _ore_marks: Array = []
var _ore_signature := PackedInt64Array()
var _ore_projection := Transform2D.IDENTITY
var _ore_mask_revision := -1
var _ore_revision := -1
var _ore_sources: Array = []
var _ore_source_points := PackedVector2Array()
var _ore_source_cells := PackedInt32Array()
var _ore_source_empty := PackedByteArray()
var _ore_cell_states := PackedByteArray()
var _ore_source_mark := PackedInt32Array()
var _ore_active_indices := PackedInt32Array()
var _ore_source_mode := ""
var _ore_source_revision := -1
var _ore_source_struct_revision := -1
var _ore_index_by_id: Dictionary = {}
var _ore_source_fog: Object
var _ore_source_width := -1
var _ore_source_map_size := -1.0
var _ore_source_transform := Transform2D.IDENTITY
var _ore_sources_owned := false
var _pings: Array = []   # (B3) 雷达事件闪烁：{pos, kind, t, life}
var _projection_basis := Transform2D.IDENTITY
var _projection_size := Vector2.INF
var _projection_map := -1.0
var _layout := ""
var _world_edge := PackedVector2Array()
var _edge_uv := PackedVector2Array()
const NativeMaps = preload("res://scripts/world/native_maps.gd")
var _projection := Transform2D.IDENTITY
static var _dot_tex: ImageTexture = null
var _cam_last_rev := -1
var _cam_last_size := Vector2.INF
var _cam_last_3d_xform := Transform3D.IDENTITY
var _cam_last_3d_fov := -1.0
var _cam_last_disabled := false
var _cam_outline_drawn := false

static func _get_dot_tex() -> ImageTexture:
	if _dot_tex != null:
		return _dot_tex
	const S := 16
	var img := Image.create(S, S, false, Image.FORMAT_RGBA8)
	var center := (float(S) - 1.0) * 0.5
	var rad := float(S) * 0.5 - 1.0
	for y in S:
		for x in S:
			var d := Vector2(float(x) - center, float(y) - center).length()
			var a := clampf(rad + 0.75 - d, 0.0, 1.0)
			img.set_pixel(x, y, Color(1.0, 1.0, 1.0, a))
	_dot_tex = ImageTexture.create_from_image(img)
	return _dot_tex

func setup(p_battle) -> void:
	clip_contents = true
	battle = p_battle
	objectives = null
	clear_radar_events()
	if _camera_layer == null:
		_camera_layer = Node2D.new()
		add_child(_camera_layer)
		_camera_layer.draw.connect(_draw_camera_outline)
	show_radio_contact("")
	_ore_revision = -1
	_ore_signature.clear()
	_ore_marks.clear()
	_ore_source_revision = -1
	_ore_source_struct_revision = -1
	_ore_index_by_id.clear()
	_ore_sources_owned = false
	mouse_filter = Control.MOUSE_FILTER_STOP
	if not Events.radar_ping.is_connected(_on_radar_ping):
		Events.radar_ping.connect(_on_radar_ping)

## (B3) 收到雷达事件（受袭/建成）：入队并限流，供 _draw 闪烁。
func _on_radar_ping(world_pos: Vector2, kind: String) -> void:
	if not is_instance_valid(battle) or battle.ended or not world_pos.is_finite(): return
	_world_to_minimap()
	if not Geometry2D.is_point_in_polygon(world_pos, _world_edge): return
	if kind not in PUBLIC_PINGS and not battle.position_visible_to("ally", world_pos): return
	var life := 2.2 if kind == "ready" else (5.0 if kind in ["campaign_site", "campaign_discovery"] else 3.0)
	for pg in _pings:
		if pg.kind == kind and (pg.pos as Vector2).distance_squared_to(world_pos) < 55.0 * 55.0:
			return
	# Replace repeat alerts at the same spot rather than filling the history with one fight.
	for i in range(_radar_history.size() - 1, -1, -1):
		if _radar_history[i].distance_squared_to(world_pos) < 55.0 * 55.0:
			_radar_history.remove_at(i)
	_radar_history.append(world_pos)
	if _radar_history.size() > 8: _radar_history.remove_at(0)
	_radar_cursor = _radar_history.size() - 1
	_radar_jump_ms = -1000
	_pings.append({"pos": world_pos, "kind": kind, "t": 0.0, "life": life})
	if _pings.size() > 24:
		_pings = _pings.slice(_pings.size() - 24)
	queue_redraw()

func clear_radar_events() -> void:
	_pings.clear()
	_radar_history.clear()
	_radar_cursor = -1
	_radar_jump_ms = -1000
	queue_redraw()

func jump_to_radar_event() -> bool:
	if not _can_use_radar() or _radar_history.is_empty(): return false
	var now := Time.get_ticks_msec()
	_radar_cursor = _radar_history.size() - 1 if now - _radar_jump_ms > 400 else posmod(_radar_cursor - 1, _radar_history.size())
	_radar_jump_ms = now
	battle.center_on(_radar_history[_radar_cursor])
	return true

func _process(delta: float) -> void:
	if not _pings.is_empty():
		var keep: Array = []
		for pg in _pings:
			pg["t"] = float(pg["t"]) + delta
			if float(pg["t"]) < float(pg["life"]):
				keep.append(pg)
		_pings = keep
	if is_visible_in_tree():
		if not radio_contact_id.is_empty():
			_sync_radio_visibility()
			if _radio_portrait.visible:
				_radio_phase = fposmod(_radio_phase + BattleClock.control_delta(delta), RADIO_PULSE_SECONDS)
				_radio_frame.modulate.a = 0.68 + 0.32 * cos(TAU * _radio_phase / RADIO_PULSE_SECONDS)
				return
		_redraw_left -= BattleClock.control_delta(delta)
		if _redraw_left <= 0.0:
			_redraw_left = 0.20
			queue_redraw()
		if is_instance_valid(_camera_layer) and _camera_outline_dirty():
			_camera_layer.queue_redraw()

func _camera_outline_dirty() -> bool:
	if battle == null:
		return false
	var disabled := campaign_radar_offline() or LightningStorm.radar_jammed(battle, "ally")
	var cam_rev: int = battle._cam_view_rev
	var need := (not _cam_outline_drawn) or disabled != _cam_last_disabled or cam_rev != _cam_last_rev or size != _cam_last_size
	var stage = battle.stage_3d
	if is_instance_valid(stage) and stage.ready_ok and stage._camera_3d != null:
		var xf: Transform3D = stage._camera_3d.global_transform
		var fov: float = stage._camera_3d.fov
		if xf != _cam_last_3d_xform or fov != _cam_last_3d_fov:
			_cam_last_3d_xform = xf
			_cam_last_3d_fov = fov
			need = true
	if need:
		_cam_outline_drawn = true
		_cam_last_disabled = disabled
		_cam_last_rev = cam_rev
		_cam_last_size = size
	return need

func _map_rect() -> Rect2:
	var boundary := _map_boundary()
	if boundary.is_empty(): return Rect2()
	var rect := Rect2(boundary[0], Vector2.ZERO)
	for point in boundary: rect = rect.expand(point)
	return rect

func _update_boundary(layout: String, map: float) -> void:
	_world_edge = PackedVector2Array([Vector2.ZERO, Vector2(map, 0), Vector2(map, map), Vector2(0, map)])
	if NativeMaps.has(layout):
		# Retail map edges run diagonally through the world cell grid.
		var low := Vector2.INF
		var high := -Vector2.INF
		for cell: Array in NativeMaps.data(layout).cells:
			var center := Vector2(cell[0] + cell[1] + 1, cell[1] - cell[0])
			low = low.min(center)
			high = high.max(center)
		low -= Vector2.ONE
		high += Vector2.ONE
		var corners := [low, Vector2(high.x, low.y), high, Vector2(low.x, high.y)]
		for i in corners.size():
			var d: Vector2 = corners[i]
			_world_edge[i] = Vector2(d.x - d.y, d.x + d.y) * (0.5 * NativeMaps.CELL)
	_edge_uv.clear()
	for point in _world_edge: _edge_uv.append(point / map)

func _world_to_minimap() -> Transform2D:
	if battle == null or float(battle.map_size) <= 0.0:
		return Transform2D.IDENTITY
	# Use the same basis as the visible battlefield, without camera translation.
	# Fit its full projected map, preserving rotation and vertical compression.
	var basis: Transform2D = battle.get_viewport().get_canvas_transform()
	basis.origin = Vector2.ZERO
	var map := float(battle.map_size)
	var layout := battle.map_layout()
	if layout != _layout or map != _projection_map:
		_update_boundary(layout, map)
		_layout = layout
	elif basis == _projection_basis and size == _projection_size:
		return _projection
	_projection_basis = basis
	_projection_size = size
	_projection_map = map
	var bounds := Rect2(basis * _world_edge[0], Vector2.ZERO)
	for corner in _world_edge:
		bounds = bounds.expand(basis * corner)
	var fit := maxf(0.000001, minf(size.x / maxf(bounds.size.x, 0.000001), size.y / maxf(bounds.size.y, 0.000001)))
	_projection = Transform2D(basis.x * fit, basis.y * fit, (size - bounds.size * fit) * 0.5 - bounds.position * fit)
	return _projection

func _map_boundary() -> PackedVector2Array:
	var projection := _world_to_minimap()
	return projection * _world_edge

func _to_map(local: Vector2) -> Vector2:
	var rect := _map_rect()
	if battle == null or rect.size.x <= 0.0:
		return Vector2.ZERO
	var map := float(battle.map_size)
	var point := _world_to_minimap().affine_inverse() * local
	if NativeMaps.has(_layout) and not Geometry2D.is_point_in_polygon(point, _world_edge):
		var nearest := _world_edge[0]
		for i in _world_edge.size():
			var candidate := Geometry2D.get_closest_point_to_segment(point, _world_edge[i], _world_edge[(i+1)%_world_edge.size()])
			if point.distance_squared_to(candidate) < point.distance_squared_to(nearest): nearest = candidate
		point = nearest
	return point.clamp(Vector2.ZERO, Vector2.ONE * map)

func _view_outline() -> PackedVector2Array:
	if battle == null or not is_instance_valid(battle.camera) or float(battle.map_size) <= 0.0:
		return PackedVector2Array()
	var rect := _map_rect()
	if rect.size.x <= 0.0:
		return PackedVector2Array()
	var view: Rect2 = battle.camera_play_rect()
	var projection := _world_to_minimap()
	var polygon := _outline_ra3_map(view, projection) if Ra3World3DStage.is_active_for(battle) else _outline_ra2_map(view, projection)
	# At extreme zoom-out the viewport can extend beyond the world; keep its
	# visible footprint inside the map instead of drawing through the letterbox.
	var boundary := _map_boundary()
	var clipped := Geometry2D.intersect_polygons(polygon, boundary)
	return clipped[0] if not clipped.is_empty() else PackedVector2Array()

func _outline_ra3_map(view: Rect2, projection: Transform2D) -> PackedVector2Array:
	return projection * battle.stage_3d.camera_frustum_polygon_2d(view)

func _outline_ra2_map(view: Rect2, projection: Transform2D) -> PackedVector2Array:
	var screen_to_map := projection * battle.get_viewport().get_canvas_transform().affine_inverse()
	return screen_to_map * PackedVector2Array([view.position, Vector2(view.end.x, view.position.y), view.end, Vector2(view.position.x, view.end.y)])

func _can_use_radar() -> bool:
	return is_instance_valid(battle) and battle.world_input_enabled() and not campaign_radar_offline() and not LightningStorm.radar_jammed(battle, "ally")

func _gui_input(event: InputEvent) -> void:
	if not _can_use_radar():
		cancel_drag()
		return
	if event is InputEventMouseButton:
		if event.button_index == MOUSE_BUTTON_LEFT:
			# Start only over the drawn map. An active drag may cross the border.
			_dragging = event.pressed and Geometry2D.is_point_in_polygon(event.position, _map_boundary())
			if _dragging:
				_right_press = Vector2.INF
				battle.center_on(_focus_point(event.position))
			accept_event()
		elif event.button_index == MOUSE_BUTTON_RIGHT:
			var on_map := Geometry2D.is_point_in_polygon(event.position, _map_boundary())
			if event.pressed:
				_right_press = event.position if on_map and not _dragging else Vector2.INF
			else:
				var clicked := _right_press.is_finite() and _right_press.distance_to(event.position) <= 6.0
				_right_press = Vector2.INF
				if clicked and on_map and not battle.radar_ground_order(_to_map(event.position), event.shift_pressed, event.ctrl_pressed):
					battle.center_on(_focus_point(event.position))
			accept_event()
	elif event is InputEventMouseMotion:
		if _right_press.distance_to(event.position) > 6.0: _right_press = Vector2.INF
		if _dragging:
			battle.center_on(_to_map(event.position))
			accept_event()

func _focus_point(local: Vector2) -> Vector2:
	var best := _to_map(local)
	# Mission diamonds and visible event flashes have a few pixels of click tolerance.
	var error := 100.0
	var projection := _world_to_minimap()
	for pg in _pings:
		if pg.kind not in PUBLIC_PINGS and not battle.position_visible_to("ally", pg.pos): continue
		var distance := local.distance_squared_to(projection * (pg.pos as Vector2))
		if distance < error:
			error = distance
			best = pg.pos
	for mark in objective_marks():
		var distance := local.distance_squared_to(mark.local)
		if distance < error:
			error = distance
			best = mark.position
	return best

# Keep event history for manual recall, but stop flashing the previous objective.
func clear_objective_flashes() -> void:
	_pings = _pings.filter(func(pg): return pg.kind != "campaign_site")
	queue_redraw()

func cancel_drag() -> void:
	_dragging = false
	_right_press = Vector2.INF

func objective_marks() -> Array:
	var result:Array=[]
	if not is_instance_valid(battle) or campaign_radar_offline() or LightningStorm.radar_jammed(battle,"ally"):return result
	var campaign_marks: Array = CampaignMarks.marks(battle, true)
	if campaign_marks.is_empty() and not is_instance_valid(objectives): return result
	var projection := _world_to_minimap()
	for marker: Dictionary in campaign_marks:
		marker.local = projection * Vector2(marker.position)
		result.append(marker)
	if not is_instance_valid(objectives): return result
	for marker:Dictionary in objectives.minimap_markers():
		var entry:=marker.duplicate()
		entry.local=projection*Vector2(marker.position)
		if marker.get("optional",false):entry.color=marker.get("color",UiKit.COL_SIDE_MISSION)
		else:
			match marker.status:
				"done": entry.color=Color("#80ef9a")
				"locked": entry.color=Color("#b5bbc7")
				_: entry.color=Color("#ffda59")
		result.append(entry)
	return result

func _get_tooltip(at_position: Vector2) -> String:
	if not is_instance_valid(battle): return ""
	if LightningStorm.radar_jammed(battle, "ally"): return "雷达受风暴干扰，暂时无法操作。"
	if campaign_radar_offline(): return "雷达离线。恢复雷达设施供电后可操作。"
	var help := "左键点击或拖动，移动镜头；右键命令部队移动或设置集结点。\n按 %s 跳到最近的雷达事件，快速连按可回看。" % Hotkeys.label("radar_event")
	if not radio_contact_id.is_empty():
		var speaker_name := str(FutureTechStory.npc_def(radio_contact_id).get("callsign", FutureTechStory.npc_def(radio_contact_id).get("name", ""))) if FutureTechStory.is_npc(radio_contact_id) else str(Contacts.PEOPLE.get(radio_contact_id, {}).get("name", radio_contact_id))
		if radio_contact_id.begins_with("gdi_story_"):speaker_name=preload("res://scripts/expedition/gdi_stories.gd").BOOK[int(radio_contact_id.trim_prefix("gdi_story_"))].name
		return speaker_name + " · 通讯中\n" + help
	var hints:PackedStringArray=[]
	for marker:Dictionary in objective_marks():
		if marker.status=="base":
			if at_position.distance_squared_to(marker.local)<=196:hints.append("友军基地 · "+str(marker.title))
			continue
		if at_position.distance_squared_to(marker.local)<=100:
			var optional:bool=marker.get("optional",false)
			var status:String={"done":"已完成","locked":"已失败" if optional else "受保护，先完成前置目标","active":"进行中"}[marker.status]
			hints.append(("支线 · " if optional else "主线 · ")+str(marker.title)+" · "+status)
	if is_instance_valid(objectives):
		help += "\n菱形标记是公开任务目标：圆点表示进行中，勾表示已完成，横线表示不可用。"
	elif not battle.skirmish:
		help += "\n菱形标记指示任务地点，左键可跳到该位置。"
	return help if hints.is_empty() else "\n".join(hints) + "\n" + help

func _draw_objectives() -> void:
	for marker:Dictionary in objective_marks():
		var point:Vector2=marker.local
		if marker.has("contact_id"):
			var edge:=22.0 if marker.status=="base" else 18.0
			var color:=Color("#9ce8d8") if marker.status=="base" else UiKit.COL_SIDE_MISSION
			draw_portrait(marker.contact_id,Rect2(point-Vector2.ONE*edge/2,Vector2.ONE*edge),color)
			if marker.get("tracked",false):draw_arc(point,edge*0.8,0,TAU,28,color,2,true)
			continue
		var diamond:=PackedVector2Array([point+Vector2(0,-7),point+Vector2(7,0),point+Vector2(0,7),point+Vector2(-7,0),point+Vector2(0,-7)])
		draw_colored_polygon(diamond.slice(0,4),Color(0.04,0.05,0.07,0.95))
		draw_polyline(diamond,marker.color,2.0,true)
		if marker.get("tracked",false):draw_arc(point,10,0,TAU,24,marker.color,2,true)
		if marker.status=="done":draw_polyline(PackedVector2Array([point+Vector2(-3,0),point+Vector2(-1,2),point+Vector2(3,-3)]),marker.color,1.5,true)
		elif marker.status=="locked":draw_line(point+Vector2(-3,0),point+Vector2(3,0),marker.color,2.0)
		else:draw_circle(point,2.0,marker.color)

func show_radio_contact(id:String) -> void:
	var is_ft := FutureTechStory.is_npc(id)
	var texture := FutureTechStory.npc_portrait(id) if is_ft else Contacts.portrait(id)
	radio_contact_id = id if texture != null else ""
	if texture != null and _radio_portrait == null:
		_radio_portrait = TextureRect.new()
		_radio_portrait.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_radio_portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		_radio_portrait.stretch_mode = TextureRect.STRETCH_SCALE
		var shader := Shader.new()
		shader.code = """shader_type canvas_item;
uniform vec2 region_pos = vec2(0.0);
uniform vec2 region_size = vec2(1.0);
uniform vec2 fit_min = vec2(0.0);
uniform vec2 fit_size = vec2(1.0);
uniform vec2 frame_size = vec2(1.0);
varying vec4 v_modulate;

void vertex() {
	v_modulate = COLOR;
}

vec2 portrait_uv(vec2 p) {
	return region_pos + clamp(p, vec2(0.002), vec2(0.998)) * region_size;
}

void fragment() {
	vec2 local_uv = (UV - region_pos) / max(region_size, vec2(0.0001));
	vec2 p_uv = (local_uv - fit_min) / max(fit_size, vec2(0.0001));
	bool inside = p_uv.x >= 0.0 && p_uv.x <= 1.0 && p_uv.y >= 0.0 && p_uv.y <= 1.0;
	if (inside) {
		vec4 col = texture(TEXTURE, portrait_uv(p_uv));
		vec2 box_px = fit_size * frame_size;
		vec2 px = p_uv * box_px;
		float edge = min(min(px.x, box_px.x - px.x), min(px.y, box_px.y - px.y));
		float border = 1.0 - smoothstep(0.5, 1.6, edge);
		col.rgb = mix(col.rgb, vec3(0.56, 0.90, 0.88), border * 0.55);
		COLOR = col * v_modulate;
	} else {
		vec2 bg_uv = vec2(local_uv.x, 0.5 + (local_uv.y - 0.5) * 0.65);
		vec2 o = vec2(0.045, 0.045);
		vec3 blur = (
			texture(TEXTURE, portrait_uv(bg_uv)).rgb +
			texture(TEXTURE, portrait_uv(bg_uv + vec2( o.x, 0.0))).rgb +
			texture(TEXTURE, portrait_uv(bg_uv + vec2(-o.x, 0.0))).rgb +
			texture(TEXTURE, portrait_uv(bg_uv + vec2(0.0,  o.y))).rgb +
			texture(TEXTURE, portrait_uv(bg_uv + vec2(0.0, -o.y))).rgb +
			texture(TEXTURE, portrait_uv(bg_uv + vec2( o.x,  o.y))).rgb +
			texture(TEXTURE, portrait_uv(bg_uv + vec2(-o.x, -o.y))).rgb +
			texture(TEXTURE, portrait_uv(bg_uv + vec2( o.x, -o.y))).rgb +
			texture(TEXTURE, portrait_uv(bg_uv + vec2(-o.x,  o.y))).rgb
		) / 9.0;
		float scan = 0.93 + 0.07 * sin(local_uv.y * frame_size.y * 1.5708);
		float dist_x = abs(local_uv.x - 0.5) * 2.0;
		float vig = 1.0 - 0.35 * smoothstep(0.35, 1.0, dist_x);
		vec3 wing = mix(vec3(0.05, 0.08, 0.11), blur * 0.34, 0.55) * scan * vig;
		COLOR = vec4(wing, 1.0) * v_modulate;
	}
}
"""
		var crop := ShaderMaterial.new()
		crop.shader = shader
		_radio_portrait.material = crop
		_radio_portrait.resized.connect(_frame_radio_portrait)
		add_child(_radio_portrait)
		_radio_portrait.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		_radio_frame = ReferenceRect.new()
		_radio_frame.editor_only = false
		_radio_frame.border_width = 3.0
		_radio_frame.border_color = Color("#98f5ec")
		_radio_frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_radio_portrait.add_child(_radio_frame)
		_radio_frame.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 2)
	if _radio_portrait != null:
		_radio_portrait.texture = texture
		_frame_radio_portrait()
		_radio_phase = 0.0
		_radio_frame.border_color = Color("#dff4ff") if is_ft else Color("#98f5ec")
		_radio_frame.modulate.a = 1.0
		_sync_radio_visibility()
	queue_redraw()

func _frame_radio_portrait() -> void:
	var image := _radio_portrait.texture
	var frame := _radio_portrait.size
	if image == null or frame.x <= 0 or frame.y <= 0: return
	var source := image.get_size()
	if source.x <= 0 or source.y <= 0: return
	# Fit the full portrait intact inside the outer pulse border so hats, heads, and chins are never cropped.
	var pad := 5.0 if minf(frame.x, frame.y) > 40.0 else 0.0
	var inner := Vector2(maxf(frame.x - pad * 2.0, 1.0), maxf(frame.y - pad * 2.0, 1.0))
	var fit_scale := minf(inner.x / source.x, inner.y / source.y)
	var fit_px := source * fit_scale
	var fit_size := Vector2(clampf(fit_px.x / frame.x, 0.0, 1.0), clampf(fit_px.y / frame.y, 0.0, 1.0))
	var fit_min := (Vector2.ONE - fit_size) * 0.5
	var region_pos := Vector2.ZERO
	var region_size := Vector2.ONE
	if image is AtlasTexture:
		var tile := image as AtlasTexture
		var sheet := tile.atlas.get_size()
		if sheet.x > 0 and sheet.y > 0:
			region_pos = tile.region.position / sheet
			region_size = tile.region.size / sheet
	var material_crop := _radio_portrait.material as ShaderMaterial
	material_crop.set_shader_parameter("region_pos", region_pos)
	material_crop.set_shader_parameter("region_size", region_size)
	material_crop.set_shader_parameter("fit_min", fit_min)
	material_crop.set_shader_parameter("fit_size", fit_size)
	material_crop.set_shader_parameter("frame_size", frame)

func _sync_radio_visibility() -> void:
	var active := not radio_contact_id.is_empty() and not LightningStorm.radar_jammed(battle, "ally")
	if active != _radio_portrait.visible:
		_radio_portrait.visible = active
		queue_redraw()
	_camera_layer.visible = not active

func draw_portrait(id:String,rect:Rect2,color:Color) -> void:
	var texture:=Contacts.portrait(id)
	if texture==null:return
	draw_rect(rect.grow(2),Color("#101820"))
	draw_texture_rect(texture,rect,false)
	draw_rect(rect.grow(1),color,false,1)

func _draw() -> void:
	var _call_log_scope = _COUNTERS.enter(35) if _COUNTERS.owner != 0 else null
	if battle == null or (_radio_portrait != null and _radio_portrait.visible):
		return
	var s := size
	var map := float(battle.map_size)
	if map <= 0.0:
		return
	var projection := _world_to_minimap()
	var k := projection.x.length()
	# 背景
	draw_rect(Rect2(Vector2.ZERO, s), Color(0.04, 0.05, 0.07, 0.95))
	if LightningStorm.radar_jammed(battle, "ally"):
		draw_string(ThemeDB.fallback_font, Vector2(12, 24), "雷达受风暴干扰", HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color(0.7, 0.8, 0.9))
		return
	if campaign_radar_offline():
		var tip := "雷达离线 · 需要空指部供电" if battle.allied_state.has("hollywood") else "雷达离线 · 需要雷达设施供电"
		draw_string(ThemeDB.fallback_font,Vector2(12,24),tip,HORIZONTAL_ALIGNMENT_LEFT,-1,14,Color.SILVER)
		return
	draw_set_transform_matrix(projection)
	draw_colored_polygon(_world_edge, Color(0.09, 0.11, 0.14))
	if NativeMaps.has(battle.map_layout()) and battle.ground._surface.texture!=null:
		draw_colored_polygon(_world_edge, Color.WHITE, _edge_uv, battle.ground._surface.texture)
	else:
		for water in battle.water_rects:
			draw_rect(water, Color(0.10, 0.25, 0.36))
	if battle.fog != null and battle.fog.texture != null:
		draw_colored_polygon(_world_edge, Color.WHITE, _edge_uv, battle.fog.texture)
	draw_set_transform_matrix(Transform2D.IDENTITY)
	draw_rect(Rect2(Vector2.ZERO, s), Color(0.3, 0.45, 0.62), false, 2.0)
	# 沿地形和迷雾共用的外缘闭合描边，不把两侧留白算进地图。
	var edge := projection * _world_edge
	edge.append(edge[0])
	draw_polyline(edge, Color("#7897ae"), 2.5, true)
	# 资源点（T11）矿体已散成多枚小矿格：按邻近聚合成「一处一块」显示，避免糊成一片点阵
	var revision: int = battle.fog.minimap_mask_revision if battle.fog != null else - 1
	if _ore_revision != battle.radar_ore_revision or revision != _ore_mask_revision or not projection.is_equal_approx(_ore_projection):
		_refresh_ore_marks(projection)
		_ore_projection = projection
		_ore_mask_revision = revision
		_ore_revision = battle.radar_ore_revision
	var dot_tex := _get_dot_tex()
	for mk in _ore_marks:
		var r_ore: float = 2.5 + 0.7 * minf(int(mk["n"]), 6)
		var mp: Vector2 = mk["p"]
		draw_texture_rect(dot_tex, Rect2(mp.x - r_ore, mp.y - r_ore, r_ore * 2.0, r_ore * 2.0), false, Color(0.4, 0.9, 1.0) if mk["seen"] else Color(0.85, 0.64, 0.3))
	# 灰雾里的建筑只画最后目击位置，不读取当前阵营或存活状态。
	if battle.fog != null:
		var remembered: Dictionary = battle.fog.building_memory.shown
		for point: Vector2 in remembered:
			var row: Dictionary = remembered[point]
			var center := projection * point
			var size := Vector2.ONE * maxf(4.0, float(row.radius) * k * 1.6)
			draw_rect(Rect2(center - size * 0.5, size), (row.radar as Color).darkened(0.45))
	# 建筑与单位绘制共用友方槽位与迷雾快速裁剪
	var ally_friend_slots: PackedByteArray = BattleRequest.ally_friend_slots()
	var af_len := ally_friend_slots.size()
	var use_actor_col: bool = (not BattleRequest.skirmish and BattleRequest.mission_id == "yr_time_shift") or HouseColor.allied_first() or HouseColor.head_games() or HouseColor.allied_finale() or HouseColor.deja_vu()
	var is_hollywood_mission: bool = not BattleRequest.skirmish and BattleRequest.mission_id == "yr_hollywood"
	var fog_ref = battle.fog
	var use_fog_fast: bool = fog_ref != null and fog_ref.visible_cells.has("ally")
	var ally_cells: PackedByteArray = fog_ref.visible_cells.ally if use_fog_fast else PackedByteArray()
	var fog_w: int = fog_ref.width if use_fog_fast else 0
	var has_buoys: bool = battle.get_tree().has_group(Unit.FactionCards.BUOYS)
	var no_mirage: bool = Ra3Mirage._source_ids.is_empty()
	var vis_mask: int = Unit._SF_VISIBLE if AlliedAbilities._dive_cloak_ids.is_empty() else (Unit._SF_VISIBLE | Unit._SF_PROG_V1)
	var col_neutral := Color(0.65, 0.65, 0.6)
	var col_b_ally := Color(0.4, 0.7, 1.0)
	var col_b_enemy := Color(1.0, 0.45, 0.4)
	var col_u_ally := Color(0.55, 0.85, 1.0)
	var col_u_enemy := Color(1.0, 0.55, 0.45)
	var px_x := projection.x.x
	var px_y := projection.x.y
	var py_x := projection.y.x
	var py_y := projection.y.y
	var po_x := projection.origin.x
	var po_y := projection.origin.y
	const INV_FOG := 1.0 / 40.0
	var b_scale := k * 1.6
	# 建筑
	for entry in battle.buildings:
		if not is_instance_valid(entry): continue
		var b: Building = entry
		if b._dead or b.hp <= 0.0 or b.is_queued_for_deletion(): continue
		var b_slot := b._side_slot
		var is_friendly: bool = b_slot < af_len and ally_friend_slots[b_slot] != 0
		var bp := b.global_position
		if not is_friendly:
			if use_fog_fast:
				var cell_vis := bp.x >= 0.0 and bp.y >= 0.0 and bp.x < map and bp.y < map and ally_cells[int(bp.y * INV_FOG) * fog_w + int(bp.x * INV_FOG)] != 0
				var bs: Dictionary = b.special
				var b_sz := bs.size()
				var b_sync := b_sz == 0 or b._b_sk_len == b_sz
				if not cell_vis:
					if b_sz == 0 or (b_sync and (b._b_sflags & Building._BSF_FOG_VIS) == 0) or (not b_sync and not bs.has("reed_watch") and not bs.has("contact_reporters")):
						continue
					if not battle.actor_visible_to_slot(BattleRequest.SLOT_ALLY, "ally", b, null, false, null, ally_cells): continue
				elif not (no_mirage and (b_sz == 0 or (b_sync and b._b_sflags == 0))):
					if not battle.actor_visible_to_slot(BattleRequest.SLOT_ALLY, "ally", b, null, false, null, ally_cells): continue
			elif not battle.actor_visible_to_slot(BattleRequest.SLOT_ALLY, "ally", b): continue
		var p2_x := bp.x * px_x + bp.y * py_x + po_x
		var p2_y := bp.x * px_y + bp.y * py_y + po_y
		var col := b._col if (use_actor_col or (is_hollywood_mission and b_slot == BattleRequest.SLOT_ENEMY)) else (col_neutral if b._is_neutral else (col_b_ally if is_friendly else col_b_enemy))
		var sz: float = maxf(4.0, b.radius * b_scale)
		var half := sz * 0.5
		draw_rect(Rect2(p2_x - half, p2_y - half, sz, sz), col)
	# 单位
	for entry in battle.units:
		if not is_instance_valid(entry): continue
		var u: Unit = entry
		if u._dead or u.hp <= 0.0 or u.embarked_in != null or u.is_queued_for_deletion(): continue
		var u_slot := u._side_slot
		var is_friendly: bool = u_slot < af_len and ally_friend_slots[u_slot] != 0
		var up := u.global_position
		if not is_friendly:
			if use_fog_fast:
				var cell_vis := up.x >= 0.0 and up.y >= 0.0 and up.x < map and up.y < map and ally_cells[int(up.y * INV_FOG) * fog_w + int(up.x * INV_FOG)] != 0
				var us: Dictionary = u.special
				var u_sync := us.is_empty() or u._sk_len == us.size()
				if not cell_vis:
					if (not has_buoys or not u.is_naval) and (us.is_empty() or (u_sync and (u._special_flags & Unit._SF_VISIBLE) == 0) or (not u_sync and not us.has("reed_watch") and not us.has("contact_reporters"))):
						continue
					if not battle.actor_visible_to_slot(BattleRequest.SLOT_ALLY, "ally", u, null, false, null, ally_cells): continue
				elif not (no_mirage and not u._is_underwater_type and (us.is_empty() or (u_sync and (u._special_flags & vis_mask) == 0))):
					if not battle.actor_visible_to_slot(BattleRequest.SLOT_ALLY, "ally", u, null, false, null, ally_cells): continue
			elif not battle.actor_visible_to_slot(BattleRequest.SLOT_ALLY, "ally", u): continue
		var p3_x := up.x * px_x + up.y * py_x + po_x
		var p3_y := up.x * px_y + up.y * py_y + po_y
		var col2 := u._col if (use_actor_col or (is_hollywood_mission and u_slot == BattleRequest.SLOT_ENEMY) or u.special.has("gdi_patrol") or HouseColor.expedition_reinforcement(u, u.side)) else (col_u_ally if is_friendly else col_u_enemy)
		draw_texture_rect(dot_tex, Rect2(p3_x - 1.8, p3_y - 1.8, 3.6, 3.6), false, col2)
	# 雷达事件闪烁（B3）：受袭红环 / 建成黄环，随时间扩散淡出
	for pg in _pings:
		if pg["kind"] not in PUBLIC_PINGS and not battle.position_visible_to("ally", pg["pos"]):
			continue
		var pp: Vector2 = projection * (pg["pos"] as Vector2)
		var f: float = 1.0 - float(pg["t"]) / float(pg["life"])
		var blink: float = 0.35 + 0.65 * absf(sin(float(pg["t"]) * 9.0))
		var base: Color = Color(1.0, 0.9, 0.3, 0.9) if pg["kind"] in ["ready","campaign_site","campaign_discovery"] else Color(1.0, 0.35, 0.3, 0.95)
		if pg["kind"] == "firing_origin": base = Color("#ff982f")
		if pg["kind"] == "friendly_support": base = Color("#81dfff")
		base.a *= blink
		draw_arc(pp, 8.0 + 12.0 * (1.0 - f) if pg["kind"] in ["campaign_site","campaign_discovery"] else 4.0 + 5.0 * (1.0 - f), 0.0, TAU, 16, base, 2.0)
		draw_circle(pp, 2.0, base)
	# Hero reconnaissance uses battle time, including the remaining duration from a save.
	var marks: Dictionary = battle.allied_state.get("hero_scout_marks", {})
	for point: Vector2 in marks:
		var center: Vector2 = projection * point
		var phase := fposmod(float(marks[point]), 1.0)
		var gold := Color(1.0, 0.82, 0.22, 0.5 + 0.5 * phase)
		draw_arc(center, 6.0 + 6.0 * (1.0 - phase), 0.0, TAU, 24, gold, 2.0)
		draw_circle(center, 2.5, gold)
	# Public mission objectives remain readable above fog and ordinary radar dots.
	_draw_objectives()

func campaign_radar_offline() -> bool:
	if not is_instance_valid(battle): return false
	if battle.allied_state.get("allied_first",{}).get("phase") == 3: return true
	if battle.allied_state.has("hollywood"):
		return not battle.Hollywood.radar_online(battle)
	if not battle.skirmish and battle.mission.get("free_radar", true) == false:
		if battle.side_power_low("ally"): return true
		return not battle.buildings.any(func(b):
			return battle.actor_alive(b) and b.side == "ally" and b.building_id in ["NARADR", "GAAIRC", "AMRADR", "GASPYSAT"] and b.is_operational())
	return false

func _draw_camera_outline() -> void:
	if campaign_radar_offline():return
	if battle == null or LightningStorm.radar_jammed(battle, "ally"): return
	var outline := _view_outline()
	if outline.size() >= 3:
		outline.append(outline[0])
		_camera_layer.draw_polyline(outline, Color(0.9, 1.0, 1.0, 0.75), 1.5, true)

var _ore_fog_rev: int = -1

func _refresh_ore_marks(projection: Transform2D) -> void:
	# Fog changes anywhere used to recluster every ore cell. First compare only
	# the inputs that affect radar marks; harvesting a nonempty cell is unchanged.
	var fog = battle.fog
	var sources_changed := _refresh_ore_sources(fog)
	var same_proj := projection.is_equal_approx(_ore_projection)
	var count := _ore_sources.size()
	if not sources_changed and same_proj and _ore_cell_states.size() == count:
		if fog != null and _ore_fog_rev == fog.rebuild_count:
			return
		if fog == null and _ore_fog_rev == -2:
			return
	var explored: PackedByteArray = fog.explored_cells.get("ally",PackedByteArray()) if fog!=null else PackedByteArray()
	var visible_cells: PackedByteArray = fog.visible_cells.get("ally",PackedByteArray()) if fog!=null else PackedByteArray()
	_ore_fog_rev = fog.rebuild_count if fog != null else -2
	var exp_size := explored.size()
	var vis_size := visible_cells.size()
	if not sources_changed and same_proj and _ore_cell_states.size() == count:
		var states_changed := false
		var membership_changed := false
		var cells_arr := _ore_source_cells
		var empty_arr := _ore_source_empty
		var states_arr := _ore_cell_states
		if fog != null:
			for i in count:
				var index := cells_arr[i]
				var st := 0
				if index >= 0 and index < exp_size and explored[index] != 0:
					if index < vis_size and visible_cells[index] != 0:
						if empty_arr[i] == 0:
							st = 2
					else:
						st = 1
				var prev_st := states_arr[i]
				if prev_st != st:
					states_arr[i] = st
					states_changed = true
					if (prev_st == 0) != (st == 0):
						membership_changed = true
		else:
			for i in count:
				var st := 2 if empty_arr[i] == 0 else 0
				var prev_st := states_arr[i]
				if prev_st != st:
					states_arr[i] = st
					states_changed = true
					if (prev_st == 0) != (st == 0):
						membership_changed = true
		if not states_changed: return
		if not membership_changed and _ore_source_mark.size() == count:
			for mk in _ore_marks:
				mk["seen"] = false
			for i in _ore_active_indices:
				if states_arr[i] == 2:
					_ore_marks[_ore_source_mark[i]]["seen"] = true
			return
	else:
		var cell_states := PackedByteArray()
		cell_states.resize(count)
		for i in count:
			var index := _ore_source_cells[i]
			if fog != null and (index < 0 or index >= exp_size or explored[index] == 0): continue
			var seen := fog == null or (index < vis_size and visible_cells[index] != 0)
			if seen and _ore_source_empty[i] != 0: continue
			cell_states[i] = 2 if seen else 1
		if not sources_changed and cell_states == _ore_cell_states and same_proj: return
		_ore_cell_states = cell_states
	var signature := PackedInt64Array()
	var sources: Array = []
	var seen_states: Array[bool] = []
	for source_index in count:
		if _ore_cell_states[source_index] == 0: continue
		var rn: ResourceNode = _ore_sources[source_index]
		if not is_instance_valid(rn): continue
		var seen := _ore_cell_states[source_index] == 2
		signature.append(rn.get_instance_id())
		signature.append(1 if seen else 0)
		sources.append(source_index)
		seen_states.append(seen)
	if signature == _ore_signature and same_proj: return
	_ore_signature = signature
	_ore_projection = projection
	_ore_marks.clear()
	_ore_source_mark.resize(count)
	_ore_source_mark.fill(-1)
	_ore_active_indices.resize(sources.size())
	var bins := {}
	for source_index in sources.size():
		var src_i: int = sources[source_index]
		_ore_active_indices[source_index] = src_i
		var seen: bool = seen_states[source_index]
		var p: Vector2 = projection * _ore_source_points[src_i]
		var cell := Vector2i((p / 5.0).floor())
		var match_index := -1
		# Preserve the original first matching mark, including cross-bin edges.
		# Avoid comparing each ore cell with every distant cluster on the map.
		for y in range(cell.y-1,cell.y+2):
			for x in range(cell.x-1,cell.x+2):
				var bucket = bins.get(Vector2i(x,y))
				if bucket == null: continue
				for i:int in bucket:
					if (match_index < 0 or i < match_index) and p.distance_squared_to(_ore_marks[i]["p"]) < 25.0:
						match_index = i
		if match_index >= 0:
			_ore_marks[match_index]["n"] = int(_ore_marks[match_index]["n"]) + 1
			_ore_marks[match_index]["seen"] = _ore_marks[match_index]["seen"] or seen
			_ore_source_mark[src_i] = match_index
		else:
			var new_id := _ore_marks.size()
			if not bins.has(cell): bins[cell] = []
			bins[cell].append(new_id)
			_ore_marks.append({ "p": p, "n": 1, "seen": seen })
			_ore_source_mark[src_i] = new_id

func _refresh_ore_sources(fog) -> bool:
	var width: int = fog.width if fog != null else -1
	var transform := battle.global_transform
	if _ore_sources_owned and _ore_source_fog == fog and _ore_source_width == width and _ore_source_transform == transform \
			and _ore_source_map_size == battle.map_size and _ore_source_mode == BattleRequest.rules_mode \
			and battle.get_tree().get_node_count_in_group("resource_nodes") == _ore_sources.size():
		if _ore_source_revision == battle.radar_ore_revision:
			return false
		if _ore_source_struct_revision == battle.radar_ore_struct_revision and not battle.radar_ore_dirty_nodes.is_empty():
			var all_ok := true
			for raw in battle.radar_ore_dirty_nodes:
				if not is_instance_valid(raw):
					all_ok = false
					break
				var rn: ResourceNode = raw
				var idx: int = int(_ore_index_by_id.get(rn.get_instance_id(), -1))
				if idx < 0:
					all_ok = false
					break
				_ore_source_empty[idx] = int(rn.is_empty())
			if all_ok:
				battle.radar_ore_dirty_nodes.clear()
				_ore_source_revision = battle.radar_ore_revision
				return false
	var nodes := battle.get_tree().get_nodes_in_group("resource_nodes")
	if _ore_sources_owned and nodes == _ore_sources and _ore_source_revision == battle.radar_ore_revision \
			and _ore_source_fog == fog and _ore_source_width == width and _ore_source_transform == transform and _ore_source_map_size == battle.map_size and _ore_source_mode == BattleRequest.rules_mode:
		return false
	_ore_sources = nodes
	_ore_source_points.resize(nodes.size())
	_ore_source_cells.resize(nodes.size())
	_ore_source_empty.resize(nodes.size())
	_ore_index_by_id.clear()
	_ore_sources_owned = true
	for i in nodes.size():
		var node: ResourceNode = nodes[i]
		var point := node.global_position
		_ore_source_points[i] = point
		_ore_source_cells[i] = fog._index(point) if fog != null else -1
		_ore_source_empty[i] = int(node.is_empty())
		_ore_index_by_id[node.get_instance_id()] = i
		# Only direct battle children publish relocation/depletion revisions.
		# Foreign group members retain the original live-position behavior.
		_ore_sources_owned = _ore_sources_owned and node.get_parent() == battle
	battle.radar_ore_dirty_nodes.clear()
	_ore_source_revision = battle.radar_ore_revision
	_ore_source_struct_revision = battle.radar_ore_struct_revision
	_ore_source_fog = fog
	_ore_source_width = width
	_ore_source_map_size = battle.map_size
	_ore_source_transform = transform
	_ore_source_mode = BattleRequest.rules_mode
	return true
