extends Button
## Production cards fall back to a short tooltip when the dock cannot show their introduction.

var docked_details := false
var dock_shows_introduction: Callable
var introduction_tooltip := ""
var detail_highlight := false:
	set(value):
		if detail_highlight != value:
			detail_highlight = value
			queue_redraw()

func _get_tooltip(_at_position: Vector2) -> String:
	if not docked_details: return tooltip_text
	if not dock_shows_introduction.is_valid() or dock_shows_introduction.call(): return ""
	return introduction_tooltip

var guide_highlight := false:
	set(value):
		if guide_highlight != value:
			guide_highlight = value
			queue_redraw()

var counter_highlight := false:
	set(value):
		if counter_highlight != value:
			counter_highlight = value
			queue_redraw()

var role_badge_color := Color.TRANSPARENT:
	set(value):
		if role_badge_color != value:
			role_badge_color = value
			queue_redraw()

func _draw() -> void:
	if counter_highlight and not disabled:
		var green := Color(0.18, 0.84, 0.45, 0.95)
		draw_rect(Rect2(Vector2.ONE, size - Vector2(2, 2)), green, false, 2.0)
		var tri := PackedVector2Array([
			Vector2(size.x - 8.0, 4.0),
			Vector2(size.x - 4.0, 11.0),
			Vector2(size.x - 12.0, 11.0),
		])
		draw_colored_polygon(tri, green)
	if detail_highlight:
		var color := Color(1.0, 0.65, 0.35) if disabled else Color(0.35, 0.9, 1.0)
		draw_rect(Rect2(Vector2.ONE, size - Vector2(2, 2)), color, false, 1.0)
	if guide_highlight:
		draw_rect(Rect2(Vector2.ONE, size - Vector2(2, 2)), Color(0.35, 0.9, 1.0), false, 2.0)
	if role_badge_color.a > 0.05:
		var center := Vector2(size.x - 7.5, size.y - 7.5)
		draw_circle(center, 4.5, Color(0.04, 0.07, 0.10, 0.88))
		draw_circle(center, 3.2, role_badge_color)

func _make_custom_tooltip(for_text: String) -> Object:
	# Godot can call this even when _get_tooltip returned an empty string.
	if for_text.strip_edges().is_empty(): return null
	var panel := PanelContainer.new()
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.04, 0.07, 0.10, 0.98)
	style.border_color = Color(0.25, 0.65, 0.80, 0.9)
	for side in [SIDE_LEFT, SIDE_RIGHT, SIDE_TOP, SIDE_BOTTOM]:
		style.set_border_width(side, 1)
		style.set_content_margin(side, 10)
	panel.add_theme_stylebox_override("panel", style)
	var label := Label.new()
	label.custom_minimum_size.x = 300
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.add_theme_font_size_override("font_size", 14)
	label.add_theme_color_override("font_color", Color(0.9, 0.94, 0.96))
	label.text = for_text
	panel.add_child(label)
	return panel
