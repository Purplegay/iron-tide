extends Control
## 通用锁定标记：在已锁定入口上绘制封锁暗纹与右上角「已锁定」挂锁角标。

const OVERLAY_NAME := "LockOverlay"
const BADGE_NAME := "LockBadge"

var _mode: String = "badge" # "overlay" | "badge" | "pill"
var _text: String = "已锁定"

static func mark(control: Control, locked: bool, label_text: String = "已锁定", reason: String = "") -> void:
	control.set_meta("locked_badge", locked)
	control.set_meta("locked_reason", reason if locked else "")
	for node_name in [OVERLAY_NAME, BADGE_NAME]:
		var old := control.get_node_or_null(node_name)
		if old != null:
			control.remove_child(old)
			old.queue_free()
	if not locked:
		return

	if control is Button:
		var btn := control as Button
		btn.add_theme_color_override("icon_disabled_color", Color(1.0, 0.84, 0.44, 0.96))
		btn.add_theme_color_override("font_disabled_color", Color(0.62, 0.66, 0.72))
		btn.add_theme_stylebox_override(
			"disabled",
			UiKit.panel_style(Color(0.085, 0.095, 0.128), Color(0.62, 0.48, 0.22, 0.90), 4, 1, 8)
		)

	var script_res: Script = load("res://scripts/ui/lock_badge.gd")

	var overlay: Control = script_res.new()
	overlay.name = OVERLAY_NAME
	overlay._mode = "overlay"
	overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	overlay.clip_contents = true
	control.add_child(overlay)
	overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var badge: Control = script_res.new()
	badge.name = BADGE_NAME
	badge._mode = "badge"
	badge._text = label_text
	badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	badge.z_index = 2
	control.add_child(badge)
	var badge_w := _measure_badge_width(label_text)
	badge.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	# 骑在按钮右上角边线上，底部仅下探 11px，避免遮挡 46px 按钮内垂直居中的主标题文字。
	badge.offset_left = -badge_w - 4.0
	badge.offset_right = -4.0
	badge.offset_top = -9.0
	badge.offset_bottom = 11.0

	if not reason.is_empty() and not control.tooltip_text.contains(reason):
		control.tooltip_text += ("\n" if not control.tooltip_text.is_empty() else "") + reason

static func make_pill(label_text: String = "已锁定") -> Control:
	var pill: Control = load("res://scripts/ui/lock_badge.gd").new()
	pill._mode = "pill"
	pill._text = label_text
	pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pill.custom_minimum_size = Vector2(_measure_badge_width(label_text) + 4.0, 22.0)
	pill.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	return pill

static func _measure_badge_width(label_text: String) -> float:
	var text_w := ThemeDB.fallback_font.get_string_size(label_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 11).x
	return maxf(56.0, ceilf(text_w) + 24.0)

func _draw() -> void:
	if _mode == "overlay":
		_draw_stripe_overlay()
	else:
		_draw_badge()

func _draw_stripe_overlay() -> void:
	if size.x <= 2.0 or size.y <= 2.0:
		return
	var stripe_col := Color(0.92, 0.72, 0.28, 0.075)
	var step := 14.0
	var x := -size.y
	while x < size.x + size.y:
		draw_line(Vector2(x, size.y), Vector2(x + size.y, 0.0), stripe_col, 4.0, true)
		x += step

func _draw_badge() -> void:
	var rect := Rect2(Vector2.ZERO, size)
	if rect.size.x <= 4.0 or rect.size.y <= 4.0:
		return
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.22, 0.14, 0.05, 0.98)
	sb.border_color = Color(0.98, 0.78, 0.34, 0.98)
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(4)
	draw_style_box(sb, rect)

	var lock_col := Color(1.0, 0.86, 0.48)
	var cx := 10.0
	var cy := rect.size.y * 0.5
	# 矢量挂锁：锁梁 + 锁身 + 锁孔
	draw_arc(Vector2(cx, cy - 1.5), 3.0, PI, TAU, 10, lock_col, 1.5, true)
	draw_rect(Rect2(cx - 4.0, cy - 1.5, 8.0, 6.5), lock_col, true)
	draw_circle(Vector2(cx, cy + 1.5), 1.1, Color(0.22, 0.14, 0.05))

	var font := ThemeDB.fallback_font
	var font_size := 11
	var baseline := cy + font.get_ascent(font_size) * 0.36
	draw_string(font, Vector2(18.0, baseline), _text, HORIZONTAL_ALIGNMENT_LEFT, rect.size.x - 21.0, font_size, Color(1.0, 0.90, 0.60))
