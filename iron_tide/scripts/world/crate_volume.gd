extends StaticBody2D
## Shared physical volume, isometric ground rendering, and contact pickup helpers
## for pickable battlefield crates (campaign cash crates & expedition black box).

const SCRIPT_PATH := "res://scripts/world/crate_volume.gd"

const ART := preload("res://assets/maps/yr/field_crate.png")
## World upright sprite scale so the wooden crate matches unit/building proportions
## and scales naturally with camera zoom instead of floating at fixed screen pixels.
const WORLD_SCALE := 1.25
## Solid collision core radius (obstacle layer 4). Prevents non-collecting units
## from ghosting through the crate while staying strictly smaller than PICKUP_RADIUS.
const SOLID_RADIUS := 13.0
## Ground contact pickup radius added to unit.radius. Matches the visible crate
## silhouette edge so infantry (~29 px) and tanks (~37-40 px) collect on first touch.
const PICKUP_RADIUS := 22.0
## Half-extent of the isometric ground footprint diamond around the crate base.
const FOOTPRINT_HALF := 15.0
const PULSE_PERIOD := 1.2
const CASH_COLOR := Color("#ffd85c")

var _world
var _accent: Color = CASH_COLOR
var _label: String = "资金箱"
var _pulse: float = 0.0
var _hovered: bool = false
var _shape: CollisionShape2D

static func touches(unit, crate_pos: Vector2, pickup_radius: float = PICKUP_RADIUS) -> bool:
	var reach := pickup_radius + float(unit.radius)
	return unit.position.distance_squared_to(crate_pos) <= reach * reach

static func touches_or_same_cell(unit, crate_pos: Vector2, cell_size: float = 55.0, pickup_radius: float = PICKUP_RADIUS) -> bool:
	if touches(unit, crate_pos, pickup_radius):
		return true
	return Vector2i((unit.position / cell_size).floor()) == Vector2i((crate_pos / cell_size).floor())

static func _footprint_diamond(half: float = FOOTPRINT_HALF) -> PackedVector2Array:
	return PackedVector2Array([
		Iso.dir(Vector2(-half, -half)),
		Iso.dir(Vector2(half, -half)),
		Iso.dir(Vector2(half, half)),
		Iso.dir(Vector2(-half, half)),
	])

static func draw_ground_crate(ci: CanvasItem, accent: Color, pulse: float = 0.0, hovered: bool = false, highlighted: bool = false) -> void:
	Iso.begin(ci)
	var wave := 0.5 + 0.5 * cos(TAU * pulse / PULSE_PERIOD)
	# Soft grounded shadow anchors the wooden crate onto the terrain plane.
	Iso.shadow(ci, Vector2(4.0, 2.5), 18.0, 0.38)
	# Grounded isometric footprint diamond makes the physical volume edge legible.
	var footprint := _footprint_diamond(FOOTPRINT_HALF)
	var fill_alpha := 0.24 if hovered else (0.16 + 0.08 * wave if highlighted else 0.10)
	ci.draw_colored_polygon(footprint, Color(accent.r, accent.g, accent.b, fill_alpha))
	var edge_alpha := 0.95 if hovered else (0.72 + 0.26 * wave if highlighted else 0.45 + 0.15 * wave)
	Iso.outline(ci, footprint, Color(0.05, 0.07, 0.09, 0.72), 2.8)
	Iso.outline(ci, footprint, Color(accent.r, accent.g, accent.b, edge_alpha), 1.6 if (hovered or highlighted) else 1.2)
	var size := ART.get_size() * WORLD_SCALE
	var top_left := Vector2(-size.x * 0.5, -(size.y - 10.0 * WORLD_SCALE))
	var rect := Rect2(top_left, size)
	ci.draw_texture_rect(ART, rect, false)
	if highlighted or hovered:
		var frame := rect.grow(2.5)
		var frame_tint := accent.lerp(Color.WHITE, 0.45 * wave if highlighted else 0.35)
		frame_tint.a = 0.95 if hovered else (0.65 + 0.30 * wave)
		ci.draw_rect(frame.grow(1.0), Color("#10232c"), false, 2.4)
		ci.draw_rect(frame, frame_tint, false, 1.6)

static func draw_cash_label(world, point: Vector2, label: String = "资金箱") -> void:
	if label.is_empty() or not world.position_visible_to("ally", point):
		return
	var pos := Iso.dir(point)
	var size := ART.get_size() * WORLD_SCALE
	var top_y := pos.y - (size.y - 10.0 * WORLD_SCALE)
	var hovered: bool = world.get_global_mouse_position().distance_squared_to(point) <= pow(PICKUP_RADIUS + 10.0, 2)
	var font := ThemeDB.fallback_font
	var text_w := font.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x
	var bg_rect := Rect2(Vector2(pos.x - text_w * 0.5 - 4.0, top_y - 19.0), Vector2(text_w + 8.0, 16.0))
	world.hp_overlay.draw_rect(bg_rect, Color(0.06, 0.08, 0.10, 0.82 if hovered else 0.62))
	var ink := Color("#fff2a6") if hovered else Color("#f2e6c8")
	world.hp_overlay.draw_string(font, Vector2(pos.x - text_w * 0.5, top_y - 7.0), label, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, ink)

static func sync_cash_crates(world, key: String, points: Array, label: String = "资金箱") -> void:
	if world == null or not is_instance_valid(world):
		return
	var host_name := "CashCrates_" + key
	var host: Node = world.get_node_or_null(host_name)
	if points.is_empty():
		if host != null:
			host.queue_free()
		return
	if host == null:
		host = Node2D.new()
		host.name = host_name
		world.add_child(host)
	var remaining: Dictionary = {}
	for p in points:
		remaining[Vector2i(roundi(p.x), roundi(p.y))] = p
	var existing: Dictionary = {}
	var script_res: Resource = load(SCRIPT_PATH)
	for child in host.get_children():
		if child.get_script() != script_res or child.is_queued_for_deletion():
			continue
		var k := Vector2i(roundi(child.position.x), roundi(child.position.y))
		if remaining.has(k) and not existing.has(k):
			existing[k] = child
			child.refresh_state()
		else:
			child.disable_body()
			child.queue_free()
	for k in remaining.keys():
		if existing.has(k):
			continue
		var node = script_res.new()
		node.setup_cash(world, remaining[k], label)
		host.add_child(node)

static func play_pickup_pulse(world, point: Vector2, color: Color = CASH_COLOR) -> void:
	if world == null or not is_instance_valid(world) or world.effects_root == null:
		return
	var fx := _PickupPulse.new()
	fx.setup(point, color)
	world.effects_root.add_child(fx)

func setup_cash(world, at: Vector2, label: String = "资金箱", accent: Color = CASH_COLOR) -> void:
	_world = world
	_label = label
	_accent = accent
	position = at
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	z_as_relative = false
	collision_layer = 4
	collision_mask = 0
	var circle := CircleShape2D.new()
	circle.radius = SOLID_RADIUS
	_shape = CollisionShape2D.new()
	_shape.shape = circle
	add_child(_shape)
	refresh_state()

func disable_body() -> void:
	collision_layer = 0
	collision_mask = 0
	if _shape != null:
		_shape.disabled = true

func refresh_state() -> void:
	if _world == null or not is_instance_valid(_world):
		return
	z_index = DepthLayers.entity_z(position, _world.map_size)
	visible = _world.position_visible_to("ally", position)

func _process(delta: float) -> void:
	if _world == null or not is_instance_valid(_world):
		return
	if not _world.paused:
		_pulse = fposmod(_pulse + BattleClock.control_delta(delta), PULSE_PERIOD)
	refresh_state()
	if visible:
		var mouse: Vector2 = _world.get_global_mouse_position()
		_hovered = mouse.distance_squared_to(position) <= pow(PICKUP_RADIUS + 10.0, 2)
		queue_redraw()
	else:
		_hovered = false

func _draw() -> void:
	if not visible:
		return
	draw_ground_crate(self, _accent, _pulse, _hovered, false)


class _PickupPulse extends Node2D:
	const DURATION := 0.28
	var _elapsed := 0.0
	var _color := Color("#ffd85c")

	func setup(at: Vector2, color: Color) -> void:
		position = at
		_color = color
		z_as_relative = false
		z_index = DepthLayers.FX

	func _process(delta: float) -> void:
		_elapsed += BattleClock.control_delta(delta)
		if _elapsed >= DURATION:
			queue_free()
			return
		queue_redraw()

	func _draw() -> void:
		Iso.begin(self)
		var t := clampf(_elapsed / DURATION, 0.0, 1.0)
		var ease_out := 1.0 - pow(1.0 - t, 2.0)
		var radius := lerpf(14.0, 42.0, ease_out)
		var alpha := 1.0 - t
		var ring := Iso.ell(Vector2.ZERO, radius, radius, 28)
		Iso.outline(self, ring, Color(_color.r, _color.g, _color.b, alpha * 0.9), lerpf(3.2, 1.0, t))
		var inner := Iso.ell(Vector2.ZERO, lerpf(10.0, 26.0, ease_out), lerpf(10.0, 26.0, ease_out), 20)
		draw_colored_polygon(inner, Color(_color.r, _color.g, _color.b, alpha * 0.24))
		# Crisp rising sparks confirm physical contact at pickup moment.
		for i in 6:
			var angle := TAU * float(i) / 6.0 + 0.3
			var radial := lerpf(8.0, 24.0, ease_out)
			var offset := Iso.dir(Vector2(cos(angle) * radial, sin(angle) * radial)) + Vector2(0.0, -lerpf(6.0, 32.0, ease_out))
			draw_circle(offset, lerpf(2.8, 1.0, t), Color(1.0, 0.96, 0.82, alpha))
