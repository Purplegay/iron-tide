extends RefCounted
## 远征养成（方案 C · 全息征程路线图）纯矢量绘制组件（零 ProgressBar 节点）


## 5 大远征分支专属纯矢量图标
class BranchIconWidget extends Control:
	var branch_id: String = "army"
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
		var fill_soft := Color(accent.r, accent.g, accent.b, 0.26)

		match branch_id:
			"army":
				var chev := PackedVector2Array([
					p.call(4, 20), p.call(14, 6), p.call(24, 20),
					p.call(18, 20), p.call(14, 14), p.call(10, 20)
				])
				draw_colored_polygon(chev, fill_soft)
				draw_polyline(chev + PackedVector2Array([p.call(4, 20)]), accent, 1.8 * k, true)
				draw_polyline(PackedVector2Array([p.call(7, 24), p.call(14, 17), p.call(21, 24)]), Color("#bae6fd"), 2.0 * k, true)
			"supply":
				draw_rect(Rect2(p.call(4, 8), Vector2(20 * k, 16 * k)), fill_soft)
				draw_rect(Rect2(p.call(4, 8), Vector2(20 * k, 16 * k)), accent, false, 1.8 * k)
				draw_polyline(PackedVector2Array([p.call(9, 8), p.call(9, 5), p.call(19, 5), p.call(19, 8)]), accent, 1.8 * k, true)
				draw_line(p.call(10, 16), p.call(18, 16), Color("#fef08a"), 2.2 * k, true)
				draw_line(p.call(14, 12), p.call(14, 20), Color("#fef08a"), 2.2 * k, true)
			"intel":
				draw_circle(p.call(14, 14), 9.5 * k, Color(accent.r, accent.g, accent.b, 0.16))
				draw_arc(p.call(14, 14), 9.5 * k, 0.0, TAU, 24, accent, 1.8 * k, true)
				draw_circle(p.call(14, 14), 4.0 * k, Color(accent.r, accent.g, accent.b, 0.55))
				draw_circle(p.call(14, 14), 1.8 * k, Color.WHITE)
				draw_line(p.call(2, 14), p.call(6, 14), Color("#e9d5ff"), 1.6 * k, true)
				draw_line(p.call(22, 14), p.call(26, 14), Color("#e9d5ff"), 1.6 * k, true)
			"factory":
				var fac := PackedVector2Array([
					p.call(4, 23), p.call(4, 12), p.call(11, 16),
					p.call(11, 11), p.call(18, 15), p.call(18, 6),
					p.call(24, 6), p.call(24, 23)
				])
				draw_colored_polygon(fac, fill_soft)
				draw_polyline(fac + PackedVector2Array([p.call(4, 23)]), accent, 1.8 * k, true)
				draw_rect(Rect2(p.call(7, 18), Vector2(4 * k, 5 * k)), Color("#fed7aa", 0.65))
				draw_rect(Rect2(p.call(14, 18), Vector2(4 * k, 5 * k)), Color("#fed7aa", 0.65))
			_:
				var tag := PackedVector2Array([
					p.call(5, 14), p.call(14, 5), p.call(23, 5), p.call(23, 14), p.call(14, 23)
				])
				draw_colored_polygon(tag, fill_soft)
				draw_polyline(tag + PackedVector2Array([p.call(5, 14)]), accent, 1.8 * k, true)
				draw_circle(p.call(18.5, 9.5), 2.2 * k, Color("#bbf7d0"))


## 纯矢量圆角渐变进度条（不继承 ProgressBar，严守零可见 ProgressBar 契约）
class VectorGaugeBar extends Control:
	var ratio: float = 0.0
	var accent: Color = Color("#fbbf24")

	func _draw() -> void:
		if size.x <= 4.0 or size.y <= 2.0:
			return
		var bg := Rect2(Vector2.ZERO, size)
		draw_rect(bg, Color("#0a1420"))
		draw_rect(bg, Color("#24425e"), false, 1.0)
		var fill_w := clampf(ratio, 0.0, 1.0) * maxf(0.0, size.x - 2.0)
		if fill_w > 1.0:
			draw_rect(Rect2(1.0, 1.0, fill_w, maxf(1.0, size.y - 2.0)), accent)
			draw_rect(Rect2(1.0, 1.0, fill_w, maxf(1.0, (size.y - 2.0) * 0.45)), Color(1, 1, 1, 0.25))


## 横向征程推进能源管道背景（自动连接轨道内各节点中心，已研究发光 + 前沿脉冲流光）
class RouteEnergyRail extends Control:
	var node_controls: Array[Control] = []
	var completed_count: int = 0
	var accent: Color = Color("#38bdf8")
	var can_buy_next: bool = false
	var _flow: float = 0.0

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		set_process(DisplayServer.get_name() != "headless")

	func _process(delta: float) -> void:
		if not is_visible_in_tree():
			return
		if completed_count > 0 or can_buy_next:
			_flow = fmod(_flow + delta * 0.65, 1.0)
			queue_redraw()

	func _draw() -> void:
		if node_controls.size() < 2:
			return
		var self_pos := global_position
		for i in range(node_controls.size() - 1):
			var a := node_controls[i]
			var b := node_controls[i + 1]
			if not is_instance_valid(a) or not is_instance_valid(b):
				continue
			if not a.is_visible_in_tree() or not b.is_visible_in_tree():
				continue
			var pa := a.get_global_rect().get_center() - self_pos
			var pb := b.get_global_rect().get_center() - self_pos
			# 换行折返（例如 5×2 双排时第 5→6 节点跨行）用轻巧折线连接
			var same_row := absf(pa.y - pb.y) < 16.0
			var seg_done := (i + 1) < completed_count
			var seg_next := (i + 1) == completed_count
			var col := accent if seg_done else (Color("#fde047") if (seg_next and can_buy_next) else Color("#24394f"))
			if same_row:
				if seg_done:
					draw_line(pa, pb, Color(col.r, col.g, col.b, 0.26), 8.0, true)
					draw_line(pa, pb, col, 3.0, true)
				elif seg_next and can_buy_next:
					draw_dashed_line(pa, pb, col, 2.8, 5.0)
					var fp := pa.lerp(pb, _flow)
					draw_circle(fp, 4.5, Color(1.0, 0.92, 0.55, 0.35))
					draw_circle(fp, 2.2, Color.WHITE)
				else:
					draw_line(pa, pb, col, 2.0, true)
			else:
				var mid_y := (pa.y + pb.y) * 0.5
				var pts := PackedVector2Array([
					pa,
					Vector2(pa.x, mid_y),
					Vector2(pb.x, mid_y),
					pb
				])
				if seg_done:
					draw_polyline(pts, Color(col.r, col.g, col.b, 0.22), 6.0, true)
					draw_polyline(pts, col, 2.4, true)
				elif seg_next and can_buy_next:
					draw_polyline(pts, Color("#fde047", 0.78), 2.2, true)
				else:
					draw_polyline(pts, Color("#24394f", 0.75), 1.6, true)

		# 已完成段上的流动脉冲光点
		if completed_count >= 2:
			var max_idx := mini(completed_count - 1, node_controls.size() - 1)
			var seg_f := _flow * float(max_idx)
			var si := mini(max_idx - 1, int(floor(seg_f)))
			var frac := seg_f - float(si)
			var a := node_controls[si]
			var b := node_controls[si + 1]
			if is_instance_valid(a) and is_instance_valid(b) and a.is_visible_in_tree() and b.is_visible_in_tree():
				var pa := a.get_global_rect().get_center() - self_pos
				var pb := b.get_global_rect().get_center() - self_pos
				if absf(pa.y - pb.y) < 16.0:
					var pt := pa.lerp(pb, frac)
					draw_circle(pt, 5.0, Color(accent.r, accent.g, accent.b, 0.35))
					draw_circle(pt, 2.2, Color.WHITE)
