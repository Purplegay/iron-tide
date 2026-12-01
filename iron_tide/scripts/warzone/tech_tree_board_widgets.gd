extends RefCounted
## 战区战略科技树（方案 B · 高密度指挥官看板）纯矢量绘制组件


## 4 大战略分支纯矢量徽标
class BranchBadgeIcon extends Control:
	var branch_id: String = "mobility"
	var accent: Color = Color("#38bdf8")

	func _draw() -> void:
		var s := minf(size.x, size.y)
		if s <= 4.0:
			return
		var k := s / 28.0
		var ox := (size.x - s) * 0.5
		var oy := (size.y - s) * 0.5
		var p := func(vx: float, vy: float) -> Vector2:
			return Vector2(ox + vx * k, oy + vy * k)
		var fill_soft := Color(accent.r, accent.g, accent.b, 0.30)

		match branch_id:
			"mobility":
				var chev := PackedVector2Array([
					p.call(4, 18), p.call(14, 6), p.call(24, 18),
					p.call(18, 18), p.call(14, 13), p.call(10, 18)
				])
				draw_colored_polygon(chev, fill_soft)
				draw_polyline(chev + PackedVector2Array([p.call(4, 18)]), accent, 1.8 * k, true)
				draw_polyline(PackedVector2Array([p.call(7, 23), p.call(14, 16), p.call(21, 23)]), Color("#bae6fd"), 2.0 * k, true)
			"economy":
				draw_rect(Rect2(p.call(4, 15), Vector2(5 * k, 9 * k)), Color(accent.r, accent.g, accent.b, 0.4))
				draw_rect(Rect2(p.call(4, 15), Vector2(5 * k, 9 * k)), accent, false, 1.4 * k)
				draw_rect(Rect2(p.call(11.5, 10), Vector2(5 * k, 14 * k)), Color(accent.r, accent.g, accent.b, 0.6))
				draw_rect(Rect2(p.call(11.5, 10), Vector2(5 * k, 14 * k)), accent, false, 1.4 * k)
				draw_rect(Rect2(p.call(19, 5), Vector2(5 * k, 19 * k)), Color(accent.r, accent.g, accent.b, 0.85))
				draw_rect(Rect2(p.call(19, 5), Vector2(5 * k, 19 * k)), Color("#bbf7d0"), false, 1.4 * k)
			"industry":
				var hex := PackedVector2Array([
					p.call(14, 3), p.call(24, 9), p.call(24, 20),
					p.call(14, 25), p.call(4, 20), p.call(4, 9)
				])
				draw_colored_polygon(hex, Color(accent.r, accent.g, accent.b, 0.22))
				draw_polyline(hex + PackedVector2Array([p.call(14, 3)]), accent, 1.8 * k, true)
				var fac := PackedVector2Array([
					p.call(9, 19), p.call(9, 12), p.call(14, 9), p.call(19, 12), p.call(19, 19)
				])
				draw_colored_polygon(fac, Color(accent.r, accent.g, accent.b, 0.55))
				draw_polyline(fac + PackedVector2Array([p.call(9, 19)]), Color("#fef08a"), 1.3 * k, true)
			_:
				draw_circle(p.call(14, 14), 9.2 * k, Color(accent.r, accent.g, accent.b, 0.18))
				draw_arc(p.call(14, 14), 9.2 * k, 0.0, TAU, 24, accent, 1.8 * k, true)
				draw_circle(p.call(14, 14), 3.3 * k, accent)
				draw_line(p.call(14, 2), p.call(14, 7), Color("#fecaca"), 1.7 * k, true)
				draw_line(p.call(14, 21), p.call(14, 26), Color("#fecaca"), 1.7 * k, true)
				draw_line(p.call(2, 14), p.call(7, 14), Color("#fecaca"), 1.7 * k, true)
				draw_line(p.call(21, 14), p.call(26, 14), Color("#fecaca"), 1.7 * k, true)


## 阶梯间双轨垂直发光前置导管（T1→T2→T3→T4→T5，带轻柔能量脉冲流光）
class TierConnectorStrip extends Control:
	var left_state: String = "locked" # owned / can_buy / locked
	var right_state: String = "locked"
	var tier_label_width: float = 54.0
	var col_gap: float = 10.0
	var _flow: float = 0.0

	func _ready() -> void:
		set_process(DisplayServer.get_name() != "headless")

	func _process(delta: float) -> void:
		if not is_visible_in_tree():
			return
		if left_state != "locked" or right_state != "locked":
			_flow = fmod(_flow + delta * 1.15, 1.0)
			queue_redraw()

	func _state_color(st: String) -> Color:
		if st == "owned":
			return Color("#4ade80")
		if st == "can_buy":
			return Color("#fde047")
		return Color("#334155")

	func _draw_pipe(cx: float, st: String, shift: float) -> void:
		var col := _state_color(st)
		var y1 := 0.0
		var y2 := size.y
		if st == "locked":
			draw_dashed_line(Vector2(cx, y1), Vector2(cx, maxf(y1, y2 - 6.0)), col, 2.0, 4.0)
		else:
			var pulse := 0.24 + 0.16 * (0.5 + 0.5 * sin((_flow + shift) * TAU))
			draw_line(Vector2(cx, y1), Vector2(cx, maxf(y1, y2 - 5.0)), Color(col.r, col.g, col.b, pulse), 6.5, true)
			draw_line(Vector2(cx, y1), Vector2(cx, maxf(y1, y2 - 5.0)), col, 2.6, true)
			var py := lerpf(y1 + 2.0, maxf(y1 + 2.0, y2 - 7.0), fmod(_flow + shift, 1.0))
			draw_circle(Vector2(cx, py), 4.0, Color(col.r, col.g, col.b, 0.35))
			draw_circle(Vector2(cx, py), 2.0, Color(1, 1, 1, 0.9))
		var tip := PackedVector2Array([
			Vector2(cx - 5.5, maxf(0.0, y2 - 7.0)),
			Vector2(cx + 5.5, maxf(0.0, y2 - 7.0)),
			Vector2(cx, y2)
		])
		draw_colored_polygon(tip, col)

	func _draw() -> void:
		var usable := maxf(20.0, size.x - tier_label_width - col_gap * 2.0)
		var card_w := usable * 0.5
		var left_cx := tier_label_width + col_gap + card_w * 0.5
		var right_cx := tier_label_width + col_gap * 2.0 + card_w * 1.5
		_draw_pipe(left_cx, left_state, 0.0)
		_draw_pipe(right_cx, right_state, 0.5)
