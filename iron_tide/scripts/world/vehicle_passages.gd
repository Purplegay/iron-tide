extends RefCounted
## Geometric routes through gaps that disappear when foundations are rasterized.
## Store geometry at the same time the shared service stamps its navigation grid.
const _COUNTERS = preload("res://scripts/world/battle_call_counters.gd")
var geometry_revision := 0
var shapes: Array[Dictionary] = []
var gates: Array[Dictionary] = []
var _horizontal_gates: Array[int] = []
var _vertical_gates: Array[int] = []
var _gates_sorted := true
var shape_bins: Dictionary = {}
const BIN := 240.0
var terrain := PackedFloat32Array()
var _visit_marks := PackedInt32Array()
var _visit_gen := 0

func reset(ground: PackedFloat32Array) -> void:
	geometry_revision += 1
	terrain = ground.duplicate()
	shapes.clear()
	gates.clear()
	_horizontal_gates.clear()
	_vertical_gates.clear()
	_gates_sorted = true
	shape_bins.clear()
	_visit_marks.clear()
	_visit_gen = 0

func add_shape(pos: Vector2, poly: PackedVector2Array, radius: float, grid_size: float) -> void:
	var bounds := Placement.aabb(poly,pos) if not poly.is_empty() else Rect2(pos-Vector2.ONE*radius,Vector2.ONE*radius*2)
	add_shape_with_bounds(pos, poly, bounds, radius, grid_size)

func add_shape_with_bounds(pos: Vector2, poly: PackedVector2Array, bounds: Rect2, radius: float, grid_size: float) -> void:
	# Only neighbouring footprints can form a gate. Long rows of walls should
	# not make each terrain rebuild compare every pair on the map.
	var ax0 := bounds.position.x
	var ay0 := bounds.position.y
	var ax1 := bounds.end.x
	var ay1 := bounds.end.y
	var new_idx := shapes.size()
	if new_idx > 0:
		var pad := 2.5 * grid_size
		var ax0_p := ax0 - pad
		var ay0_p := ay0 - pad
		var ax1_p := ax1 + pad
		var ay1_p := ay1 + pad
		var fx := floori(ax0_p / BIN)
		var fy := floori(ay0_p / BIN)
		var lx := floori(ax1_p / BIN)
		var ly := floori(ay1_p / BIN)
		var cap := _visit_marks.size()
		if cap < new_idx:
			_visit_marks.resize(maxi(new_idx, cap * 2 + 64))
		_visit_gen += 1
		var gen := _visit_gen
		for y in range(fy, ly + 1):
			for x in range(fx, lx + 1):
				var bin = shape_bins.get(Vector2i(x, y))
				if bin == null: continue
				for index: int in bin:
					if _visit_marks[index] == gen: continue
					_visit_marks[index] = gen
					var box: Rect2 = shapes[index].bounds
					var bx0 := box.position.x
					var by0 := box.position.y
					var bx1 := box.end.x
					var by1 := box.end.y
					if not (bx0 < ax1_p and bx1 > ax0_p and by0 < ay1_p and by1 > ay0_p): continue
					var h_low := minf(ay1, by1)
					var h_high := maxf(ay0, by0)
					if h_high > h_low and minf(ax1, bx1) > maxf(ax0, bx0):
						var mid_y := (h_low + h_high) * 0.5
						geometry_revision += 1
						_horizontal_gates.append(gates.size())
						_gates_sorted = false
						gates.append({"a": Vector2(minf(ax0, bx0), mid_y), "b": Vector2(maxf(ax1, bx1), mid_y), "axis": Vector2.RIGHT, "width": h_high - h_low})
					var v_low := minf(ax1, bx1)
					var v_high := maxf(ax0, bx0)
					if v_high > v_low and minf(ay1, by1) > maxf(ay0, by0):
						var mid_x := (v_low + v_high) * 0.5
						geometry_revision += 1
						_vertical_gates.append(gates.size())
						_gates_sorted = false
						gates.append({"a": Vector2(mid_x, minf(ay0, by0)), "b": Vector2(mid_x, maxf(ay1, by1)), "axis": Vector2.DOWN, "width": v_high - v_low})
	var bfx := floori(ax0 / BIN)
	var bfy := floori(ay0 / BIN)
	var blx := floori(ax1 / BIN)
	var bly := floori(ay1 / BIN)
	for y in range(bfy, bly + 1):
		for x in range(bfx, blx + 1):
			var key := Vector2i(x, y)
			var bin = shape_bins.get(key)
			if bin == null:
				shape_bins[key] = [new_idx]
			else:
				bin.append(new_idx)
	geometry_revision += 1
	shapes.append({"bounds":bounds,"position":pos,"poly":poly,"radius":radius})

func record_gap(a: Rect2, b: Rect2, vertical: bool) -> void:
	# Project onto the direction of travel and its perpendicular.
	var axis := Vector2.DOWN if vertical else Vector2.RIGHT
	var normal := Vector2.RIGHT if vertical else Vector2.DOWN
	var low := minf(a.end.dot(normal), b.end.dot(normal))
	var high := maxf(a.position.dot(normal), b.position.dot(normal))
	if high <= low: return
	if minf(a.end.dot(axis), b.end.dot(axis)) <= maxf(a.position.dot(axis), b.position.dot(axis)): return
	var mid := normal * (low+high)*0.5
	geometry_revision += 1
	(_vertical_gates if vertical else _horizontal_gates).append(gates.size())
	_gates_sorted = false
	gates.append({"a":mid+axis*minf(a.position.dot(axis),b.position.dot(axis)),
		"b":mid+axis*maxf(a.end.dot(axis),b.end.dot(axis)), "axis":axis, "width":high-low})

func _shape_blocks_segment(item: Dictionary, a: Vector2, b: Vector2, radius: float, r_sq: float, sw_min_x: float, sw_min_y: float, sw_max_x: float, sw_max_y: float) -> bool:
	var ib: Rect2 = item.bounds
	var ib_pos := ib.position
	var ib_end := ib.end
	if ib_end.x < sw_min_x or ib_pos.x > sw_max_x or ib_end.y < sw_min_y or ib_pos.y > sw_max_y:
		return false
	var off: Vector2 = item.position
	var poly: PackedVector2Array = item.poly
	if poly.is_empty():
		var closest := Geometry2D.get_closest_point_to_segment(off, a, b)
		var rr: float = radius + float(item.radius)
		return off.distance_squared_to(closest) <= rr * rr
	if Placement.point_in_poly(poly, a - off) or Placement.point_in_poly(poly, b - off):
		return true
	var n := poly.size()
	var prev := off + poly[n - 1]
	for i in n:
		var curr := off + poly[i]
		if maxf(prev.x, curr.x) >= sw_min_x and minf(prev.x, curr.x) <= sw_max_x and maxf(prev.y, curr.y) >= sw_min_y and minf(prev.y, curr.y) <= sw_max_y:
			var pair := Geometry2D.get_closest_points_between_segments(a, b, prev, curr)
			if pair[0].distance_squared_to(pair[1]) <= r_sq: return true
		prev = curr
	return false

func clear(service, a: Vector2, b: Vector2, radius: float, stationary: Array) -> bool:
	var limit: float = service.map_size - radius
	if a.x < radius or a.y < radius or a.x >= limit or a.y >= limit or b.x < radius or b.y < radius or b.x >= limit or b.y >= limit:
		return false
	if not service.line_walkable(a, b, terrain) or not service._segment_clear_of_units(a, b, stationary):
		return false
	var sw_min_x := minf(a.x, b.x) - radius
	var sw_min_y := minf(a.y, b.y) - radius
	var sw_max_x := maxf(a.x, b.x) + radius
	var sw_max_y := maxf(a.y, b.y) + radius
	var r_sq := radius * radius
	var fx := floori(sw_min_x / BIN)
	var fy := floori(sw_min_y / BIN)
	var lx := floori(sw_max_x / BIN)
	var ly := floori(sw_max_y / BIN)
	if fx == lx and fy == ly:
		var single_bin = shape_bins.get(Vector2i(fx, fy))
		if single_bin == null: return true
		for idx: int in single_bin:
			if _shape_blocks_segment(shapes[idx], a, b, radius, r_sq, sw_min_x, sw_min_y, sw_max_x, sw_max_y):
				return false
		return true
	var n_shapes := shapes.size()
	if (lx - fx + 1) * (ly - fy + 1) * 4 < n_shapes:
		if _visit_marks.size() < n_shapes:
			_visit_marks.resize(n_shapes)
		_visit_gen += 1
		var gen := _visit_gen
		for y in range(fy, ly + 1):
			for x in range(fx, lx + 1):
				var bin = shape_bins.get(Vector2i(x, y))
				if bin == null: continue
				for idx: int in bin:
					if _visit_marks[idx] == gen: continue
					_visit_marks[idx] = gen
					if _shape_blocks_segment(shapes[idx], a, b, radius, r_sq, sw_min_x, sw_min_y, sw_max_x, sw_max_y):
						return false
		return true
	for item in shapes:
		if _shape_blocks_segment(item, a, b, radius, r_sq, sw_min_x, sw_min_y, sw_max_x, sw_max_y):
			return false
	return true

func route(service, start: Vector2, goal: Vector2, radius: float, stationary: Array) -> PackedVector2Array:
	var _call_log_scope = _COUNTERS.enter(25) if _COUNTERS.owner != 0 else null
	var best := PackedVector2Array()
	if shapes.is_empty() or start.is_equal_approx(goal): return best
	var map := Rect2(Vector2.ZERO,Vector2.ONE*service.map_size)
	if not map.has_point(start) or not map.has_point(goal): return best
	if service.line_walkable(start,goal,service.cost): return best
	if clear(service,start,goal,radius,stationary): return PackedVector2Array([start,goal])
	var travel := start.direction_to(goal)
	var shortest: float = start.distance_to(goal)*1.2 + service.cell
	for index in _gate_candidates(start, goal, travel):
		var gate: Dictionary = gates[index]
		if gate.width <= radius*2: continue
		var axis: Vector2 = gate.axis
		var along := travel.dot(axis)
		if absf(along)<0.6: continue
		if along<0: axis = -axis
		var entry: Vector2 = gate.a if along>0 else gate.b
		var exit_point: Vector2 = gate.b if along>0 else gate.a
		entry -= axis*(radius+20)
		exit_point += axis*(radius+20)
		if (entry-start).dot(axis)<0 or (goal-exit_point).dot(axis)<0: continue
		var length := start.distance_to(entry)+entry.distance_to(exit_point)+exit_point.distance_to(goal)
		if length>=shortest: continue
		if clear(service,start,entry,radius,stationary) and clear(service,entry,exit_point,radius,stationary) and clear(service,exit_point,goal,radius,stationary):
			best=PackedVector2Array([start,entry,exit_point,goal])
			shortest=length
	return best

func _horizontal_before(left: int, right: int) -> bool:
	return gates[left].a.x < gates[right].a.x

func _vertical_before(left: int, right: int) -> bool:
	return gates[left].a.y < gates[right].a.y

func _gate_candidates(start: Vector2, goal: Vector2, travel: Vector2) -> Array[int]:
	var result: Array[int] = []
	if gates.size() < 32:
		result.assign(range(gates.size()))
		return result
	if not _gates_sorted:
		_horizontal_gates.sort_custom(_horizontal_before)
		_vertical_gates.sort_custom(_vertical_before)
		_gates_sorted = true
	# A usable gate lies between the endpoints along its travel axis. Keep a
	# generous rounding margin; the original radius/entry/exit tests still decide.
	if absf(travel.x) >= 0.6:
		_collect_gate_range(_horizontal_gates, 0, minf(start.x, goal.x), maxf(start.x, goal.x), result)
	if absf(travel.y) >= 0.6:
		_collect_gate_range(_vertical_gates, 1, minf(start.y, goal.y), maxf(start.y, goal.y), result)
	result.sort() # Preserve original insertion order and equal-length tie choices.
	return result

func _collect_gate_range(order: Array[int], axis: int, low: float, high: float, result: Array[int]) -> void:
	var margin := maxf(1.0, maxf(absf(low), absf(high)) * 0.000001)
	low -= margin
	high += margin
	var first := 0
	var end := order.size()
	if axis == 0:
		while first < end:
			var middle := (first + end) >> 1
			if gates[order[middle]].a.x < low:
				first = middle + 1
			else:
				end = middle
		var total := order.size()
		while first < total:
			var index := order[first]
			if gates[index].a.x > high: break
			result.append(index)
			first += 1
	else:
		while first < end:
			var middle := (first + end) >> 1
			if gates[order[middle]].a.y < low:
				first = middle + 1
			else:
				end = middle
		var total := order.size()
		while first < total:
			var index := order[first]
			if gates[index].a.y > high: break
			result.append(index)
			first += 1
