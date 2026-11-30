extends Control
## 《铁潮：战区指挥》虚构世界战略大地图交互画布（卡斯蒂尔走廊）。

const WorldMap = preload("res://scripts/warzone/world_map.gd")
const Rules = preload("res://scripts/warzone/rules.gd")

signal node_clicked(node_id: String, right_button: bool)

var state: Dictionary = {}
var supply_info: Dictionary = {}
var intel_info: Dictionary = {}
var selected_node: String = "iron_bridge"
var selected_legion_id: String = "legion_1"
var hovered_node: String = ""
var locked_overlay: bool = false
var _pulse: float = 0.0

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	size_flags_vertical = Control.SIZE_EXPAND_FILL

func set_locked(locked: bool) -> void:
	if locked_overlay == locked:
		return
	locked_overlay = locked
	queue_redraw()

func set_data(p_state: Dictionary, p_selected_node: String, p_selected_legion: String) -> void:
	state = p_state
	selected_node = p_selected_node
	selected_legion_id = p_selected_legion
	supply_info = Rules.compute_supply(state) if not state.is_empty() else {}
	intel_info = Rules.compute_intel(state) if not state.is_empty() else {}
	queue_redraw()

func _process(delta: float) -> void:
	_pulse = fmod(_pulse + delta * 3.0, TAU)
	if not state.is_empty():
		queue_redraw()

func _map_rect() -> Rect2:
	var pad := 26.0
	return Rect2(Vector2(pad, pad), (size - Vector2(pad * 2.0, pad * 2.0)).max(Vector2(200.0, 200.0)))

func _to_screen(norm: Vector2) -> Vector2:
	var r := _map_rect()
	return r.position + Vector2(norm.x * r.size.x, norm.y * r.size.y)

func _node_at(pos: Vector2) -> String:
	var best := ""
	var best_d := 34.0
	for row: Dictionary in WorldMap.NODES:
		var p := _to_screen(row.pos)
		var d := pos.distance_to(p)
		if d < best_d:
			best_d = d
			best = str(row.id)
	return best

func _gui_input(event: InputEvent) -> void:
	if locked_overlay:
		return
	if event is InputEventMouseMotion:
		var hit := _node_at(event.position)
		if hit != hovered_node:
			hovered_node = hit
			queue_redraw()
	elif event is InputEventMouseButton and event.pressed:
		if event.button_index in [MOUSE_BUTTON_LEFT, MOUSE_BUTTON_RIGHT]:
			var hit := _node_at(event.position)
			if not hit.is_empty():
				node_clicked.emit(hit, event.button_index == MOUSE_BUTTON_RIGHT)

func _draw() -> void:
	var rect := Rect2(Vector2.ZERO, size)
	# 1) 战略沙盘海图底色与经纬网格
	draw_rect(rect, Color("#0a1420"))
	var grid_col := Color(0.22, 0.36, 0.52, 0.14)
	var step := 56.0
	var x := step
	while x < size.x:
		draw_line(Vector2(x, 0), Vector2(x, size.y), grid_col, 1.0)
		x += step
	var y := step
	while y < size.y:
		draw_line(Vector2(0, y), Vector2(size.x, y), grid_col, 1.0)
		y += step

	# 2) 虚构大陆陆块、山脉与卡斯蒂尔河水系
	var land_pts := PackedVector2Array()
	for p: Vector2 in WorldMap.TERRAIN_LANDMASS:
		land_pts.append(_to_screen(p))
	draw_colored_polygon(land_pts, Color("#16232e"))
	land_pts.append(land_pts[0])
	draw_polyline(land_pts, Color("#2c4a62"), 2.5, true)

	for poly_src: Array in WorldMap.TERRAIN_MOUNTAINS:
		var pts := PackedVector2Array()
		for p: Vector2 in poly_src:
			pts.append(_to_screen(p))
		draw_colored_polygon(pts, Color(0.16, 0.21, 0.27, 0.92))
		pts.append(pts[0])
		draw_polyline(pts, Color(0.32, 0.40, 0.48, 0.65), 1.5, true)

	_draw_river(WorldMap.TERRAIN_RIVER_MAIN, 18.0)
	_draw_river(WorldMap.TERRAIN_RIVER_BRANCH, 10.0)

	# 地理区划名称水印
	for lbl: Dictionary in WorldMap.REGION_LABELS:
		var p := _to_screen(lbl.pos)
		draw_string(ThemeDB.fallback_font, p - Vector2(40, 0), str(lbl.text), HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color(0.62, 0.76, 0.90, 0.34))

	if locked_overlay:
		_draw_locked_overlay()
		return

	if state.is_empty():
		return

	# 3) 道路、铁路与补给动脉连线
	_draw_edges()

	# 4) 敌方预警箭头与我方计划命令箭头
	_draw_arrows()

	# 5) 12 个战略节点、断桥标记与归属
	_draw_nodes()

	# 6) 军团棋子与敌军情报棋子
	_draw_forces()

	# 7) 沙盘图例
	_draw_legend()

func _draw_river(points: Array, width: float) -> void:
	var pts := PackedVector2Array()
	for p: Vector2 in points:
		pts.append(_to_screen(p))
	draw_polyline(pts, Color("#1a4d78"), width + 5.0, true)
	draw_polyline(pts, Color("#2870a6"), width, true)
	draw_polyline(pts, Color(0.55, 0.82, 0.98, 0.28), width * 0.25, true)

func _draw_edges() -> void:
	var nodes_state: Dictionary = state.get("nodes", {})
	var sup_map: Dictionary = supply_info.get("status", {})
	for edge: Dictionary in WorldMap.EDGES:
		var a_id := str(edge.a)
		var b_id := str(edge.b)
		var pa := _to_screen(WorldMap.node(a_id).pos)
		var pb := _to_screen(WorldMap.node(b_id).pos)
		var is_rail := bool(edge.get("rail", false))
		var broken := bool(nodes_state.get(a_id, {}).get("bridge_broken", false)) or bool(nodes_state.get(b_id, {}).get("bridge_broken", false))
		var both_ally := str(nodes_state.get(a_id, {}).get("owner", "")) == "ally" and str(nodes_state.get(b_id, {}).get("owner", "")) == "ally"
		var rail_live := is_rail and not broken and str(sup_map.get(a_id, "cut")) == "rail" and str(sup_map.get(b_id, "cut")) == "rail"
		var road_live := not broken and both_ally and str(sup_map.get(a_id, "cut")) != "cut" and str(sup_map.get(b_id, "cut")) != "cut"

		if broken:
			draw_dashed_line(pa, pb, Color(0.95, 0.30, 0.30, 0.78), 2.5, 8.0)
			continue

		if is_rail:
			var base_col := Color("#5cd2ff") if rail_live else (Color("#70a0b8") if both_ally else Color("#4a5360"))
			var dir := (pb - pa).normalized()
			var perp := Vector2(-dir.y, dir.x) * 2.5
			draw_line(pa + perp, pb + perp, base_col, 2.2 if rail_live else 1.5, true)
			draw_line(pa - perp, pb - perp, base_col, 2.2 if rail_live else 1.5, true)
			# 枕木刻度
			var dist := pa.distance_to(pb)
			var t := 16.0
			while t < dist - 14.0:
				var c := pa + dir * t
				draw_line(c + perp * 1.9, c - perp * 1.9, Color(base_col, 0.55), 1.2)
				t += 14.0
		else:
			var col := Color("#52d88f") if road_live else (Color("#48697f") if both_ally else Color("#3c4654"))
			draw_line(pa, pb, col, 3.0 if road_live else 2.0, true)

func _draw_arrows() -> void:
	# 敌军确认预警箭头（让玩家清楚读懂 AI 切补给/反击动向）
	for entry: Dictionary in intel_info.get("enemies", []):
		if not bool(entry.get("confirmed", false)):
			continue
		var from_id := str(entry.get("node", ""))
		var to_id := str(entry.get("intent_node", ""))
		if to_id.is_empty() or to_id == from_id:
			continue
		var pa := _to_screen(WorldMap.node(from_id).pos)
		var pb := _to_screen(WorldMap.node(to_id).pos)
		_draw_arrow(pa, pb, Color(1.0, 0.34, 0.34, 0.85), true)

	# 我方军团计划箭头
	for legion: Dictionary in state.get("player_legions", []):
		if legion.get("units", []).is_empty():
			continue
		var order: Dictionary = legion.get("order", {})
		var kind := str(order.get("kind", ""))
		var from_id := str(legion.get("node", ""))
		var to_id := str(order.get("target", ""))
		if to_id.is_empty() or to_id == from_id:
			continue
		var pa := _to_screen(WorldMap.node(from_id).pos)
		var pb := _to_screen(WorldMap.node(to_id).pos)
		var col := Color("#5ef09b")
		if kind == "evacuate":
			col = Color("#ffaa48")
		elif kind == "repair_bridge":
			col = Color("#6be6ff")
		elif bool(order.get("bridge_assault", false)):
			col = Color("#ffd45a")
		_draw_arrow(pa, pb, col, kind == "evacuate")

func _draw_arrow(a: Vector2, b: Vector2, col: Color, dashed: bool) -> void:
	var dir := (b - a).normalized()
	var start := a + dir * 24.0
	var tip := b - dir * 26.0
	if start.distance_to(tip) < 10.0:
		return
	if dashed:
		draw_dashed_line(start, tip, col, 3.5, 9.0)
	else:
		draw_line(start, tip, col, 4.0, true)
	var left := tip - dir.rotated(0.45) * 14.0
	var right := tip - dir.rotated(-0.45) * 14.0
	draw_colored_polygon(PackedVector2Array([tip, left, right]), col)

func _draw_nodes() -> void:
	var nodes_state: Dictionary = state.get("nodes", {})
	var sup_map: Dictionary = supply_info.get("status", {})
	var selected_legion := _selected_legion()
	var reachable_targets: Dictionary = {}
	if not selected_legion.is_empty() and str(state.get("phase", "")) in ["orders", "briefing"]:
		for nb: String in WorldMap.neighbors(str(selected_legion.node)):
			var check := Warzone.can_order_advance(selected_legion_id, nb)
			if check.ok:
				reachable_targets[nb] = true

	for row: Dictionary in WorldMap.NODES:
		var nid := str(row.id)
		var ns: Dictionary = nodes_state.get(nid, {})
		var owner := str(ns.get("owner", "enemy"))
		var broken := bool(ns.get("bridge_broken", false))
		var fortified := bool(ns.get("fortified", false))
		var p := _to_screen(row.pos)
		var r := 21.0 if str(row.kind) in ["hq", "rail_hub", "fortress"] else 17.0

		var fill := Color("#173a5e") if owner == "ally" else Color("#521f26")
		var border := Color("#5db8ff") if owner == "ally" else Color("#f06868")
		if broken:
			fill = Color("#3a1b1b")
			border = Color("#ff4747")

		if reachable_targets.has(nid):
			var glow := 0.45 + 0.35 * sin(_pulse)
			draw_arc(p, r + 9.0, 0.0, TAU, 32, Color(0.38, 0.95, 0.62, glow), 2.5)

		if nid == selected_node:
			draw_arc(p, r + 6.0, 0.0, TAU, 32, Color("#ffd86b"), 3.0)
		elif nid == hovered_node:
			draw_arc(p, r + 5.0, 0.0, TAU, 32, Color(1, 1, 1, 0.65), 2.0)

		draw_circle(p, r, fill)
		draw_arc(p, r, 0.0, TAU, 32, border, 2.8)
		if fortified:
			draw_arc(p, r - 4.0, 0.0, TAU, 24, Color(border, 0.55), 1.4)

		# 节点种类简标
		var glyph := _kind_glyph(str(row.kind))
		var g_w := ThemeDB.fallback_font.get_string_size(glyph, HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x
		draw_string(ThemeDB.fallback_font, p + Vector2(-g_w * 0.5, 5.0), glyph, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color.WHITE)

		# 断桥警示标
		if broken:
			var warn := "✕ 断桥"
			var w_sz := ThemeDB.fallback_font.get_string_size(warn, HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x
			var badge_rect := Rect2(p + Vector2(-w_sz * 0.5 - 5.0, -r - 22.0), Vector2(w_sz + 10.0, 18.0))
			draw_rect(badge_rect, Color("#991c1c"))
			draw_string(ThemeDB.fallback_font, badge_rect.position + Vector2(5.0, 13.0), warn, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color("#fff2b2"))

		# 己方节点补给角标
		if owner == "ally" and not broken:
			var sup := str(sup_map.get(nid, "cut"))
			var tag := "铁" if sup == "rail" else ("通" if sup == "road" else "断供!")
			var bg := Color("#165878") if sup == "rail" else (Color("#1d5e3a") if sup == "road" else Color("#a81e24"))
			var tc := Color("#88e5ff") if sup == "rail" else (Color("#8effb8") if sup == "road" else Color("#fff0a8"))
			var tw := ThemeDB.fallback_font.get_string_size(tag, HORIZONTAL_ALIGNMENT_LEFT, -1, 11).x
			var rect := Rect2(p + Vector2(r - 4.0, -r - 4.0), Vector2(tw + 8.0, 16.0))
			draw_rect(rect, bg)
			draw_rect(rect, tc, false, 1.0)
			draw_string(ThemeDB.fallback_font, rect.position + Vector2(4.0, 12.0), tag, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, tc)

		# 节点名称
		var label := str(row.name)
		var lw := ThemeDB.fallback_font.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x
		var lp := p + Vector2(-lw * 0.5, r + 17.0)
		draw_string_outline(ThemeDB.fallback_font, lp, label, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, 3, Color(0.03, 0.05, 0.08, 0.95))
		draw_string(ThemeDB.fallback_font, lp, label, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color("#e8f1fa"))

func _draw_forces() -> void:
	var sup_map: Dictionary = supply_info.get("status", {})
	# 我方 2 支军团棋子
	var ally_slot_by_node: Dictionary = {}
	for legion: Dictionary in state.get("player_legions", []):
		if legion.get("units", []).is_empty():
			continue
		var nid := str(legion.node)
		var idx := int(ally_slot_by_node.get(nid, 0))
		ally_slot_by_node[nid] = idx + 1
		var p := _to_screen(WorldMap.node(nid).pos) + Vector2(-56.0, -28.0 - idx * 24.0)
		var is_sel := str(legion.id) == selected_legion_id
		var cut := str(sup_map.get(nid, "cut")) == "cut"
		var box := Rect2(p, Vector2(74.0, 22.0))
		draw_rect(box, Color("#154b7e") if not cut else Color("#6e2a1a"))
		draw_rect(box, Color("#ffd86b") if is_sel else (Color("#ff6e54") if cut else Color("#79cbff")), false, 2.2 if is_sel else 1.4)
		var short_name := "一装" if str(legion.id) == "legion_1" else "二机"
		var txt := "%s ×%d" % [short_name, legion.units.size()]
		draw_string(ThemeDB.fallback_font, box.position + Vector2(5.0, 14.0), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color.WHITE)
		# 军团真实平均血条
		var avg := Rules.average_hp(legion.units)
		var bar := Rect2(box.position + Vector2(4.0, 17.0), Vector2(box.size.x - 8.0, 3.0))
		draw_rect(bar, Color(0.08, 0.1, 0.12))
		var hp_col := Color("#52eb8e") if avg >= 0.7 else (Color("#ffd257") if avg >= 0.4 else Color("#ff5b5b"))
		draw_rect(Rect2(bar.position, Vector2(bar.size.x * avg, bar.size.y)), hp_col)

	# 敌军棋子（严格区分确认情报与估计情报）
	var enemy_slot_by_node: Dictionary = {}
	for entry: Dictionary in intel_info.get("enemies", []):
		var nid := str(entry.get("node", ""))
		if WorldMap.node(nid).is_empty():
			continue
		var idx := int(enemy_slot_by_node.get(nid, 0))
		enemy_slot_by_node[nid] = idx + 1
		var confirmed := bool(entry.get("confirmed", false))
		var p := _to_screen(WorldMap.node(nid).pos) + Vector2(18.0, 2.0 + idx * 23.0)
		var box := Rect2(p, Vector2(68.0, 20.0))
		draw_rect(box, Color("#6b1f27") if confirmed else Color(0.28, 0.14, 0.17, 0.85))
		draw_rect(box, Color("#ff6b6b") if confirmed else Color(0.85, 0.45, 0.45, 0.65), false, 1.5 if confirmed else 1.0)
		var txt := "敌 ×%d" % int(entry.unit_count) if confirmed else "估 ?%d" % int(entry.unit_count)
		draw_string(ThemeDB.fallback_font, box.position + Vector2(5.0, 14.0), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color("#ffe3e3") if confirmed else Color("#d9a9a9"))

func _draw_legend() -> void:
	var origin := Vector2(14.0, size.y - 34.0)
	draw_rect(Rect2(origin - Vector2(6, 6), Vector2(565, 28)), Color(0.04, 0.07, 0.11, 0.86))
	var items := [
		[Color("#5cd2ff"), "铁路补给(满血整补)"],
		[Color("#52d88f"), "公路补给"],
		[Color("#ff4747"), "断供 / 断桥"],
		[Color("#ffd86b"), "选中 / 可推进"],
		[Color("#ff6b6b"), "确认敌情 / 估?估计敌情"]
	]
	var x := origin.x
	for pair: Array in items:
		draw_rect(Rect2(Vector2(x, origin.y + 3.0), Vector2(10, 10)), pair[0])
		draw_string(ThemeDB.fallback_font, Vector2(x + 14.0, origin.y + 12.0), str(pair[1]), HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color("#d4e2f0"))
		x += ThemeDB.fallback_font.get_string_size(str(pair[1]), HORIZONTAL_ALIGNMENT_LEFT, -1, 11).x + 28.0

func _kind_glyph(kind: String) -> String:
	match kind:
		"hq": return "★"
		"mine": return "矿"
		"depot": return "站"
		"bridge": return "桥"
		"rail_hub": return "铁"
		"airfield": return "机"
		"pass": return "隘"
		"fortress": return "堡"
	return "点"

func _selected_legion() -> Dictionary:
	for leg: Dictionary in state.get("player_legions", []):
		if str(leg.id) == selected_legion_id:
			return leg
	return {}

func _draw_locked_overlay() -> void:
	var rect := Rect2(Vector2.ZERO, size)
	draw_rect(rect, Color(0.03, 0.045, 0.07, 0.56))
	var stripe_col := Color(0.92, 0.72, 0.28, 0.055)
	var step := 28.0
	var x := -size.y
	while x < size.x + size.y:
		draw_line(Vector2(x, size.y), Vector2(x + size.y, 0.0), stripe_col, 8.0, true)
		x += step

	var center := size * 0.5
	var box_size := Vector2(300.0, 126.0)
	var box_rect := Rect2(center - box_size * 0.5, box_size)
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.11, 0.085, 0.045, 0.94)
	sb.border_color = Color(0.95, 0.76, 0.34, 0.95)
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(8)
	draw_style_box(sb, box_rect)

	var lock_col := Color(1.0, 0.85, 0.45)
	var lc := Vector2(center.x, box_rect.position.y + 38.0)
	draw_arc(lc + Vector2(0.0, -6.0), 10.0, PI, TAU, 16, lock_col, 3.0, true)
	draw_rect(Rect2(lc.x - 13.0, lc.y - 6.0, 26.0, 21.0), lock_col, true)
	draw_circle(lc + Vector2(0.0, 3.0), 2.8, Color(0.11, 0.085, 0.045))
	draw_rect(Rect2(lc.x - 1.3, lc.y + 4.5, 2.6, 5.5), Color(0.11, 0.085, 0.045), true)

	var font := ThemeDB.fallback_font
	draw_string(font, Vector2(box_rect.position.x, box_rect.position.y + 82.0), "战区指挥 · 已锁定", HORIZONTAL_ALIGNMENT_CENTER, box_rect.size.x, 18, Color(1.0, 0.88, 0.56))
	draw_string(font, Vector2(box_rect.position.x, box_rect.position.y + 106.0), "暂未开放 · 敬请期待", HORIZONTAL_ALIGNMENT_CENTER, box_rect.size.x, 12, Color(0.84, 0.80, 0.70))
