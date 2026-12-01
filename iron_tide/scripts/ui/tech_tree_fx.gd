extends RefCounted
## 科技树专用交互质感组件：
## 1) PulseRippleOverlay：悬浮柔光、可研究/选中态呼吸光环、点击扩散双层能量波纹
## 2) SmoothScrollDriver：军工胶囊细轨滑动条皮肤 + 滚轮阻尼惯性平滑滚动（零干扰书签与直接赋值）


class PulseRippleOverlay extends Control:
	var accent: Color = Color("#38bdf8")
	var breathing: bool = false
	var strong_breath: bool = false
	var corner_radius: float = 8.0

	var _hovered: bool = false
	var _hover_t: float = 0.0
	var _phase: float = 0.0
	var _ripples: Array[Dictionary] = [] # {pos: Vector2, age: float, duration: float, col: Color, double_ring: bool}
	var _headless: bool = false

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		clip_contents = true
		set_anchors_preset(Control.PRESET_FULL_RECT)
		_headless = DisplayServer.get_name() == "headless"
		_phase = randf() * TAU
		set_process(not _headless)

	func bind_host(host: Control, ripple_color: Color = Color(0, 0, 0, 0)) -> void:
		if host == null:
			return
		var col := ripple_color if ripple_color.a > 0.01 else accent
		host.mouse_entered.connect(func(): _hovered = true)
		host.mouse_exited.connect(func(): _hovered = false)
		host.gui_input.connect(func(ev: InputEvent):
			if ev is InputEventMouseButton:
				var mb := ev as InputEventMouseButton
				if mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT:
					trigger_ripple(mb.position, col, false))
		if host is BaseButton:
			(host as BaseButton).pressed.connect(func():
				if _ripples.is_empty():
					trigger_ripple(size * 0.5, col, true))

	func trigger_ripple(pos: Vector2, col: Color = Color(0, 0, 0, 0), double_ring: bool = false) -> void:
		if _headless:
			return
		var rcol := col if col.a > 0.01 else accent
		_ripples.append({
			"pos": pos,
			"age": 0.0,
			"duration": 0.56 if double_ring else 0.46,
			"col": rcol,
			"double_ring": double_ring
		})
		if _ripples.size() > 5:
			_ripples.remove_at(0)
		queue_redraw()

	func _process(delta: float) -> void:
		if not is_visible_in_tree():
			return
		var dirty := false
		var target_h := 1.0 if _hovered else 0.0
		if absf(_hover_t - target_h) > 0.004:
			_hover_t = lerpf(_hover_t, target_h, clampf(delta * 11.0, 0.0, 1.0))
			dirty = true
		elif _hover_t != target_h:
			_hover_t = target_h
			dirty = true

		if breathing or strong_breath or _hover_t > 0.01:
			_phase += delta * (3.1 if strong_breath else 2.2)
			dirty = true

		if not _ripples.is_empty():
			for i in range(_ripples.size() - 1, -1, -1):
				_ripples[i].age = float(_ripples[i].age) + delta
				if float(_ripples[i].age) >= float(_ripples[i].duration):
					_ripples.remove_at(i)
			dirty = true

		if dirty:
			queue_redraw()

	func _draw() -> void:
		if size.x <= 2.0 or size.y <= 2.0:
			return
		var rect := Rect2(Vector2.ZERO, size)

		# 1. 持续呼吸柔光内边框 + 顶缘高光线
		if breathing or strong_breath:
			var pulse := 0.5 + 0.5 * sin(_phase)
			var alpha := (0.14 + 0.30 * pulse) if strong_breath else (0.07 + 0.16 * pulse)
			var glow_col := Color(accent.r, accent.g, accent.b, alpha)
			draw_rect(rect.grow(-1.0), glow_col, false, 2.2 if strong_breath else 1.5)
			draw_rect(Rect2(1.0, 1.0, size.x - 2.0, 2.5), Color(accent.r, accent.g, accent.b, alpha * 1.35))
			if strong_breath:
				draw_rect(rect.grow(-3.0), Color(accent.r, accent.g, accent.b, 0.04 + 0.05 * pulse), true)

		# 2. 鼠标悬停柔光面 + 四角微亮括号
		if _hover_t > 0.01:
			var ha := 0.08 * _hover_t
			draw_rect(rect, Color(accent.r, accent.g, accent.b, ha), true)
			var edge_col := Color(accent.r, accent.g, accent.b, 0.45 * _hover_t)
			draw_rect(rect.grow(-1.0), edge_col, false, 1.6)
			var seg := minf(14.0, minf(size.x, size.y) * 0.25)
			var hi := Color(1.0, 1.0, 1.0, 0.42 * _hover_t)
			draw_line(Vector2(2, 2), Vector2(2 + seg, 2), hi, 1.6)
			draw_line(Vector2(2, 2), Vector2(2, 2 + seg), hi, 1.6)
			draw_line(Vector2(size.x - 2, 2), Vector2(size.x - 2 - seg, 2), hi, 1.6)
			draw_line(Vector2(size.x - 2, 2), Vector2(size.x - 2, 2 + seg), hi, 1.6)

		# 3. 点击扩散波纹（ease-out 双层能量环）
		var max_r := Vector2(size.x, size.y).length() * 0.72
		for rp: Dictionary in _ripples:
			var t := clampf(float(rp.age) / maxf(0.05, float(rp.duration)), 0.0, 1.0)
			var ease_t := 1.0 - pow(1.0 - t, 3.0)
			var fade := pow(1.0 - t, 1.7)
			var pos: Vector2 = rp.pos
			var col: Color = rp.col
			var r := 6.0 + max_r * ease_t
			draw_circle(pos, r, Color(col.r, col.g, col.b, 0.14 * fade))
			draw_arc(pos, r, 0.0, TAU, 40, Color(col.r, col.g, col.b, 0.78 * fade), 2.2 * (1.0 - t * 0.5), true)
			if bool(rp.double_ring) and t > 0.12:
				var t2 := clampf((t - 0.12) / 0.88, 0.0, 1.0)
				var e2 := 1.0 - pow(1.0 - t2, 2.6)
				var f2 := pow(1.0 - t2, 1.8)
				var r2 := 4.0 + max_r * 0.82 * e2
				draw_arc(pos, r2, 0.0, TAU, 36, Color(1.0, 1.0, 1.0, 0.55 * f2), 1.6, true)


## 丝滑阻尼滚轮驱动器（仅拦截鼠标滚轮，绝不干扰代码直接写 scroll_vertical 与书签恢复）
class SmoothScrollDriver extends Node:
	var sc: ScrollContainer
	var wheel_step: float = 96.0
	var damping: float = 14.5
	var _active: bool = false
	var _target_y: float = 0.0
	var _smooth_y: float = 0.0
	var _last_applied_y: int = -1
	var _headless: bool = false

	func _ready() -> void:
		_headless = DisplayServer.get_name() == "headless"
		set_process(not _headless)

	func attach(target: ScrollContainer, accent: Color = Color("#38bdf8")) -> void:
		sc = target
		if sc == null:
			return
		_apply_scrollbar_skin(sc, accent)
		_smooth_y = float(sc.scroll_vertical)
		_target_y = _smooth_y
		_last_applied_y = sc.scroll_vertical
		sc.gui_input.connect(_on_scroll_input)

	func _on_scroll_input(ev: InputEvent) -> void:
		if _headless or sc == null:
			return
		if ev is InputEventMouseButton:
			var mb := ev as InputEventMouseButton
			if not mb.pressed:
				return
			var dir := 0.0
			if mb.button_index == MOUSE_BUTTON_WHEEL_DOWN:
				dir = 1.0
			elif mb.button_index == MOUSE_BUTTON_WHEEL_UP:
				dir = -1.0
			else:
				return
			var vbar := sc.get_v_scroll_bar()
			if vbar == null or vbar.max_value <= vbar.page:
				return
			var max_scroll := maxf(0.0, vbar.max_value - vbar.page)
			if not _active or sc.scroll_vertical != _last_applied_y:
				_smooth_y = float(sc.scroll_vertical)
				_target_y = _smooth_y
			var factor := maxf(0.5, mb.factor) if mb.factor > 0.0 else 1.0
			_target_y = clampf(_target_y + dir * wheel_step * factor, 0.0, max_scroll)
			_active = true
			sc.accept_event()

	func _process(delta: float) -> void:
		if not _active or sc == null or not is_instance_valid(sc):
			return
		# 若外部拖拽滑块或书签脚本直接改写了 scroll_vertical，立刻让位停止惯性
		if _last_applied_y >= 0 and abs(sc.scroll_vertical - _last_applied_y) > 2:
			_active = false
			_smooth_y = float(sc.scroll_vertical)
			_target_y = _smooth_y
			return
		var vbar := sc.get_v_scroll_bar()
		var max_scroll := maxf(0.0, vbar.max_value - vbar.page) if vbar != null else 0.0
		_target_y = clampf(_target_y, 0.0, max_scroll)
		var alpha := 1.0 - exp(-damping * delta)
		_smooth_y = lerpf(_smooth_y, _target_y, alpha)
		if absf(_smooth_y - _target_y) < 0.6:
			_smooth_y = _target_y
			_active = false
		var next_i := int(round(_smooth_y))
		sc.scroll_vertical = next_i
		_last_applied_y = sc.scroll_vertical

	static func _apply_scrollbar_skin(target: ScrollContainer, accent: Color) -> void:
		if target == null:
			return
		var empty := StyleBoxEmpty.new()
		for bar: ScrollBar in [target.get_v_scroll_bar(), target.get_h_scroll_bar()]:
			if bar == null:
				continue
			if bar is VScrollBar:
				bar.custom_minimum_size.x = 10.0
			else:
				bar.custom_minimum_size.y = 10.0

			var track := StyleBoxFlat.new()
			track.bg_color = Color(0.03, 0.065, 0.11, 0.78)
			track.border_color = Color(accent.r, accent.g, accent.b, 0.18)
			track.set_border_width_all(1)
			track.set_corner_radius_all(5)
			track.content_margin_left = 2
			track.content_margin_right = 2
			track.content_margin_top = 3
			track.content_margin_bottom = 3

			var grab := StyleBoxFlat.new()
			grab.bg_color = Color(accent.r, accent.g, accent.b, 0.42)
			grab.border_color = Color(accent.r, accent.g, accent.b, 0.72)
			grab.set_border_width_all(1)
			grab.set_corner_radius_all(4)

			var grab_hi := StyleBoxFlat.new()
			grab_hi.bg_color = Color(accent.r, accent.g, accent.b, 0.75)
			grab_hi.border_color = accent.lightened(0.35)
			grab_hi.set_border_width_all(1)
			grab_hi.set_corner_radius_all(4)

			var grab_press := StyleBoxFlat.new()
			grab_press.bg_color = accent.lightened(0.2)
			grab_press.border_color = Color(1, 1, 1, 0.85)
			grab_press.set_border_width_all(1)
			grab_press.set_corner_radius_all(4)

			bar.add_theme_stylebox_override("scroll", track)
			bar.add_theme_stylebox_override("scroll_focus", track)
			bar.add_theme_stylebox_override("grabber", grab)
			bar.add_theme_stylebox_override("grabber_highlight", grab_hi)
			bar.add_theme_stylebox_override("grabber_pressed", grab_press)
			bar.add_theme_stylebox_override("increment", empty)
			bar.add_theme_stylebox_override("increment_highlight", empty)
			bar.add_theme_stylebox_override("increment_pressed", empty)
			bar.add_theme_stylebox_override("decrement", empty)
			bar.add_theme_stylebox_override("decrement_highlight", empty)
			bar.add_theme_stylebox_override("decrement_pressed", empty)


static func attach_fx(host: Control, accent: Color, breathing: bool = false, strong_breath: bool = false) -> PulseRippleOverlay:
	if host == null:
		return null
	var fx := PulseRippleOverlay.new()
	fx.name = "_TechPulseRippleFX"
	fx.accent = accent
	fx.breathing = breathing
	fx.strong_breath = strong_breath
	host.add_child(fx)
	fx.bind_host(host, accent)
	return fx


static func enhance_scroll(sc: ScrollContainer, accent: Color = Color("#38bdf8"), wheel_step: float = 96.0) -> SmoothScrollDriver:
	if sc == null:
		return null
	var existing := sc.get_node_or_null("_SmoothScrollDriver") as SmoothScrollDriver
	if existing != null:
		SmoothScrollDriver._apply_scrollbar_skin(sc, accent)
		return existing
	var drv := SmoothScrollDriver.new()
	drv.name = "_SmoothScrollDriver"
	drv.wheel_step = wheel_step
	sc.add_child(drv)
	drv.attach(sc, accent)
	return drv
