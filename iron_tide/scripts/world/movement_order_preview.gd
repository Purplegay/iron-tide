extends RefCounted
## Own selected orders only: intention lines, not a disclosure of hidden navigation cells.
const MOVE := Color(0.65, 0.81, 0.25, 0.9)
const ATTACK_MOVE := Color(1.0, 0.65, 0.25, 0.9)
const ATTACK := Color(1.0, 0.27, 0.17, 0.95)

static func _visual_origin(unit: Unit, interpolated: bool) -> Vector2:
	return unit.presentation_position() if (interpolated and unit.can_process()) else unit.global_position

static func _visual_target_point(target, interpolated: bool, use_art_center := true) -> Vector2:
	if target is ForceFirePoint:
		return target.global_position
	if not use_art_center:
		return _visual_origin(target, interpolated) if target is Unit else target.global_position
	var pt: Vector2 = target.art_center()
	if interpolated and target is Unit and (target as Unit).can_process():
		pt += (target as Unit).presentation_position() - (target as Unit).global_position
	return pt

static func routes(world, interpolated := false, use_art_center := true) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	if world.ended: return result
	# All lines in this synchronous pass use the same observer, without a
	# viewer bonus. Many selected units can focus the same live contact.
	var visible_targets := {}
	for unit in world.selected_units:
		if not is_instance_valid(unit) or unit.is_queued_for_deletion() or unit._dead or unit.hp <= 0.0:
			continue
		if unit.side != "ally" or unit.embarked_in != null:
			continue
		var origin := _visual_origin(unit, interpolated)
		var points := PackedVector2Array([origin])
		var actors: Array = [unit]
		var target = unit.attack_target
		var show_target: bool = AlliedAbilities.alive(target) and ((target is ForceFirePoint and unit.attack_ordered) or ((target is Unit or target is Building) and _visible(world, target, visible_targets)))
		if unit.attack_ordered:
			if not show_target: continue
			points.append(_visual_target_point(target, interpolated, use_art_center))
			actors.append(target if (target is Unit or target is Building) else null)
		else:
			# Automatic contacts are separate from the player's move/attack-move route.
			if show_target and unit.fire_stance != "none" and not BattleRequest.friendly(unit.side, target.side):
				result.append({
					"points": PackedVector2Array([origin, _visual_target_point(target, interpolated, use_art_center)]),
					"actors": [unit, target if (target is Unit or target is Building) else null],
					"attack": true,
					"attack_move": false,
				})
			if not unit.has_move_order: continue
			points.append(unit.move_target)
			actors.append(null)
		for order in unit.order_queue:
			if order is Vector2:
				points.append(order)
				actors.append(null)
			elif order is Dictionary:
				if order.has("position"):
					points.append(order.position)
					actors.append(null)
				else:
					var queued_target = order.get("target")
					if AlliedAbilities.alive(queued_target) and (queued_target is ForceFirePoint or _visible(world, queued_target, visible_targets)):
						points.append(_visual_target_point(queued_target, interpolated, use_art_center))
						actors.append(queued_target if (queued_target is Unit or queued_target is Building) else null)
		result.append({"points": points, "actors": actors, "attack": unit.attack_ordered, "attack_move": unit.attack_move or unit.attack_ordered})
	return result

static func _visible(world, target, checked: Dictionary) -> bool:
	if not checked.has(target): checked[target] = world.actor_visible_to("ally", target)
	return checked[target]

# Seven screen pixels of ink and seven of space. One textured quad represents
# the entire segment regardless of its length or the number of dashes.
static var _dash_tiles: Dictionary = {}
static func _dash_tile(color: Color) -> Texture2D:
	if not _dash_tiles.has(color):
		var image := Image.create_empty(14, 4, false, Image.FORMAT_RGBA8)
		for y in 4:
			var edge := Color(0.02, 0.04, 0.01, color.a * (0.4 if y in [0,3] else 0.8))
			if y in [1,2]: edge = edge.blend(Color(color, color.a * 0.75))
			image.fill_rect(Rect2i(0, y, 7, 1), edge)
		_dash_tiles[color] = ImageTexture.create_from_image(image)
	return _dash_tiles[color]

static func paint(canvas: Node2D, items: Array[Dictionary]) -> void:
	if items.is_empty(): return
	var projection := canvas.get_global_transform_with_canvas() * canvas.global_transform.affine_inverse()
	canvas.draw_set_transform_matrix(canvas.get_global_transform_with_canvas().affine_inverse())
	paint_routes(canvas, items, projection)
	canvas.draw_set_transform_matrix(Transform2D.IDENTITY)

static func paint_routes(canvas: CanvasItem, items: Array[Dictionary], projection := Transform2D.IDENTITY) -> void:
	for item in items:
		var color := ATTACK_MOVE if bool(item.attack_move) else MOVE
		if items.size() > 8: color.a *= 0.65
		var points: PackedVector2Array = item.points
		for i in range(1, points.size()):
			# Only the current target is red; later queued waypoints keep the route color.
			var ink := color
			if i == 1 and item.get("attack", false):
				ink = Color(ATTACK, ATTACK.a * (0.65 if items.size() > 8 else 1.0))
			var from := projection * points[i - 1]
			var to := projection * points[i]
			paint_segment(canvas, from, to, ink, true)

static func paint_segment(canvas: CanvasItem, from: Vector2, to: Vector2, ink: Color, mark_target: bool) -> void:
	if from.distance_squared_to(to) < 1.0: return
	var normal := from.direction_to(to).orthogonal() * 2.0
	var uv_end := from.distance_to(to) / 14.0
	canvas.draw_primitive(PackedVector2Array([from-normal,to-normal,to+normal,from+normal]),
		PackedColorArray([Color.WHITE]), PackedVector2Array([Vector2.ZERO,Vector2(uv_end,0),Vector2(uv_end,1),Vector2.DOWN]), _dash_tile(ink))
	if not mark_target: return
	var diamond := PackedVector2Array([to + Vector2(0, -5), to + Vector2(5, 0), to + Vector2(0, 5), to + Vector2(-5, 0), to + Vector2(0, -5)])
	canvas.draw_polyline(diamond, Color(0.02, 0.04, 0.01, ink.a * 0.8), 3.0, true)
	canvas.draw_polyline(diamond, ink, 1.5, true)
