extends RefCounted
## Candidates only. Ownership, visibility and weapon eligibility are live checks.
const _COUNTERS = preload("res://scripts/world/battle_call_counters.gd")
const CELL := 256.0
const INV_CELL := 1.0 / CELL
const TRAFFIC_CELL := 64.0
const INV_TRAFFIC_CELL := 1.0 / TRAFFIC_CELL
var _traffic_buckets: Dictionary = {}
var _traffic_membership: Dictionary = {}
var buckets := {}
var membership := {}
# Same relocation order, with structures omitted for unit-only movement queries.
var unit_buckets := {}
var unit_membership := {}
var unit_membership_revision := 0
var _unit_cell_revisions := {}
var structure_buckets := {}
var team_buckets: Dictionary = {}
var team_unit_buckets: Dictionary = {}
var team_structure_buckets: Dictionary = {}
var actor_team: Dictionary = {}
var _team_sig: Dictionary = {}
var _team_synced: bool = false
var max_footprint := 0.0
var max_unit_radius := 0.0

func _actor_side(actor: Node2D) -> String:
	if actor is Unit: return (actor as Unit).side
	if actor is Building: return (actor as Building).side
	return str(actor.get("side"))

func _team_key(s: String) -> Variant:
	if not BattleRequest.house_teams.is_empty():
		return BattleRequest.house_teams.get(s)
	if s == "ally" or s == "enemy":
		return s
	return null

func _add_to_team_buckets(actor: Node2D, cell: Vector2i, tk: Variant) -> void:
	if tk == null:
		return
	actor_team[actor] = tk
	var tb: Dictionary = team_buckets.get_or_add(tk, {})
	tb.get_or_add(cell, []).append(actor)
	if actor is Unit:
		var tub: Dictionary = team_unit_buckets.get_or_add(tk, {})
		tub.get_or_add(cell, []).append(actor)
	else:
		var tsb: Dictionary = team_structure_buckets.get_or_add(tk, {})
		tsb.get_or_add(cell, []).append(actor)

func _remove_from_team_buckets(actor: Node2D, cell: Vector2i) -> void:
	if not actor_team.has(actor):
		return
	var tk = actor_team[actor]
	actor_team.erase(actor)
	var tb = team_buckets.get(tk)
	if tb != null:
		var bucket = (tb as Dictionary).get(cell)
		if bucket != null:
			(bucket as Array).erase(actor)
			if (bucket as Array).is_empty():
				(tb as Dictionary).erase(cell)
				if (tb as Dictionary).is_empty():
					team_buckets.erase(tk)
	var sub_map: Dictionary = team_unit_buckets if actor is Unit else team_structure_buckets
	var sub = sub_map.get(tk)
	if sub != null:
		var sbucket = (sub as Dictionary).get(cell)
		if sbucket != null:
			(sbucket as Array).erase(actor)
			if (sbucket as Array).is_empty():
				(sub as Dictionary).erase(cell)
				if (sub as Dictionary).is_empty():
					sub_map.erase(tk)

func _ensure_team_sync() -> void:
	if _team_synced and _team_sig == BattleRequest.house_teams:
		return
	_team_sig = BattleRequest.house_teams.duplicate()
	_team_synced = true
	team_buckets.clear()
	team_unit_buckets.clear()
	team_structure_buckets.clear()
	actor_team.clear()
	for actor in membership:
		if not is_instance_valid(actor):
			continue
		var tk = _team_key(_actor_side(actor))
		if tk != null:
			_add_to_team_buckets(actor, membership[actor], tk)

func relocate_team(actor: Node2D) -> void:
	if not membership.has(actor):
		return
	var tk = _team_key(_actor_side(actor))
	var old_tk = actor_team.get(actor)
	if typeof(old_tk) == typeof(tk) and old_tk == tk:
		return
	var cell: Vector2i = membership[actor]
	_remove_from_team_buckets(actor, cell)
	_add_to_team_buckets(actor, cell, tk)

func register(actor: Node2D, extent: float, structure: bool) -> void:
	if structure:
		max_footprint = maxf(max_footprint, extent)
	else:
		max_unit_radius = maxf(max_unit_radius, extent)
	relocate(actor)

func relocate(actor: Node2D) -> void:
	var p := actor.global_position
	var cell := Vector2i(floori(p.x * INV_CELL), floori(p.y * INV_CELL))
	if membership.get(actor) == cell:
		if actor is Unit: _relocate_traffic_at(actor, p)
		return
	remove(actor)
	membership[actor] = cell
	buckets.get_or_add(cell, []).append(actor)
	if actor is Unit:
		unit_membership[actor] = cell
		unit_buckets.get_or_add(cell, []).append(actor)
		_touch_unit_cell(cell)
		_relocate_traffic_at(actor, p)
	else:
		structure_buckets.get_or_add(cell, []).append(actor)
	if _team_synced:
		_add_to_team_buckets(actor, cell, _team_key(_actor_side(actor)))

func remove(actor: Node2D) -> void:
	if not membership.has(actor):
		return
	var cell: Vector2i = membership[actor]
	var bucket: Array = buckets[cell]
	bucket.erase(actor)
	if bucket.is_empty():
		buckets.erase(cell)
	membership.erase(actor)
	_remove_from_team_buckets(actor, cell)
	if unit_membership.erase(actor):
		_remove_traffic(actor)
		var units: Array = unit_buckets[cell]
		units.erase(actor)
		if units.is_empty(): unit_buckets.erase(cell)
		_touch_unit_cell(cell)
	else:
		var structures: Array = structure_buckets[cell]
		structures.erase(actor)
		if structures.is_empty(): structure_buckets.erase(cell)

# Membership changes only: same-cell movement is checked by the caller's watch.
func _touch_unit_cell(cell: Vector2i) -> void:
	unit_membership_revision += 1
	if unit_buckets.has(cell):
		_unit_cell_revisions[cell] = unit_membership_revision
	else:
		_unit_cell_revisions.erase(cell)

# Query and journal the very same cells in one synchronous pass. Empty cells
# still need their revision: a new occupant there invalidates the snapshot.
func traffic_region(point: Vector2, reach: float, stamp: Dictionary) -> Array:
	var _call_log_scope = _COUNTERS.enter(40) if _COUNTERS.owner != 0 else null
	var fx := 0
	var fy := 0
	var lx := 0
	var ly := 0
	var all_units := not is_finite(reach)
	var count := 0
	if not all_units:
		fx = floori((point.x - reach) * INV_CELL)
		fy = floori((point.y - reach) * INV_CELL)
		lx = floori((point.x + reach) * INV_CELL)
		ly = floori((point.y + reach) * INV_CELL)
		count = (lx - fx + 1) * (ly - fy + 1)
		all_units = count > membership.size()
	var versions := {}
	stamp["first"] = Vector2i(fx, fy)
	stamp["last"] = Vector2i(lx, ly)
	stamp["versions"] = versions
	stamp["global"] = unit_membership_revision
	stamp["all"] = all_units
	if all_units:
		return unit_membership.keys()
	var result: Array = []
	if _COUNTERS.owner != 0:
		_COUNTERS.iterations(40, count)
	for y in range(fy, ly + 1):
		for x in range(fx, lx + 1):
			var cell := Vector2i(x, y)
			versions[cell] = _unit_cell_revisions.get(cell, 0)
			var bucket = unit_buckets.get(cell)
			if bucket != null: result.append_array(bucket)
	return result

func unit_region_unchanged(stamp: Dictionary, point: Vector2, reach: float) -> bool:
	if stamp.is_empty(): return false
	# A full-query snapshot already includes every registered unit.
	if stamp.all:
		return int(stamp["global"]) == unit_membership_revision
	if not is_finite(reach): return false
	var fx := floori((point.x - reach) * INV_CELL)
	var fy := floori((point.y - reach) * INV_CELL)
	var lx := floori((point.x + reach) * INV_CELL)
	var ly := floori((point.y + reach) * INV_CELL)
	var old_first: Vector2i = stamp.first
	var old_last: Vector2i = stamp.last
	if fx < old_first.x or fy < old_first.y or lx > old_last.x or ly > old_last.y:
		return false
	if int(stamp["global"]) == unit_membership_revision: return true
	var versions: Dictionary = stamp.versions
	for cell: Vector2i in versions:
		if int(versions[cell]) != int(_unit_cell_revisions.get(cell, 0)):
			return false
	# Unrelated distant changes need not be rechecked by the next consumer.
	stamp["global"] = unit_membership_revision
	return true

func nearby_structures(point: Vector2, reach: float) -> Array:
	var _call_log_scope = _COUNTERS.enter(40) if _COUNTERS.owner != 0 else null
	if not is_finite(reach):
		var all: Array = []
		for bucket in structure_buckets.values(): all.append_array(bucket)
		return all
	var fx := floori((point.x - reach) * INV_CELL)
	var fy := floori((point.y - reach) * INV_CELL)
	var lx := floori((point.x + reach) * INV_CELL)
	var ly := floori((point.y + reach) * INV_CELL)
	var count := (lx - fx + 1) * (ly - fy + 1)
	if count > structure_buckets.size() * 2 + 16:
		var all: Array = []
		for bucket in structure_buckets.values(): all.append_array(bucket)
		return all
	var result: Array = []
	if _COUNTERS.owner != 0:
		_COUNTERS.iterations(40, count)
	for y in range(fy, ly + 1):
		for x in range(fx, lx + 1):
			var bucket = structure_buckets.get(Vector2i(x, y))
			if bucket != null:
				result.append_array(bucket)
	return result

func nearby(point: Vector2, reach: float, units_only := false) -> Array:
	var _call_log_scope = _COUNTERS.enter(40) if _COUNTERS.owner != 0 else null
	var occupants: Dictionary = unit_membership if units_only else membership
	var cells: Dictionary = unit_buckets if units_only else buckets
	if not is_finite(reach):
		return occupants.keys()
	var fx := floori((point.x - reach) * INV_CELL)
	var fy := floori((point.y - reach) * INV_CELL)
	var lx := floori((point.x + reach) * INV_CELL)
	var ly := floori((point.y + reach) * INV_CELL)
	var count := (lx - fx + 1) * (ly - fy + 1)
	if count > membership.size():
		return occupants.keys()
	var result: Array = []
	if _COUNTERS.owner != 0:
		_COUNTERS.iterations(40, count)
	for y in range(fy, ly + 1):
		for x in range(fx, lx + 1):
			var bucket = cells.get(Vector2i(x, y))
			if bucket != null:
				result.append_array(bucket)
	return result

# Intersect each row of the existing grid with the two conservative range circles.
# In the shared columns the original mixed bucket preserves relocation order.
func target_contacts(point: Vector2, unit_reach: float, structure_reach: float) -> Array:
	var _call_log_scope = _COUNTERS.enter(40) if _COUNTERS.owner != 0 else null
	var outer := maxf(unit_reach, structure_reach)
	var fx := floori((point.x - outer) * INV_CELL)
	var fy := floori((point.y - outer) * INV_CELL)
	var lx := floori((point.x + outer) * INV_CELL)
	var ly := floori((point.y + outer) * INV_CELL)
	if (lx - fx + 1) * (ly - fy + 1) > membership.size():
		return membership.keys()
	var result: Array = []
	var visited := 0
	var units_inside := unit_reach <= structure_reach
	var fringe := structure_buckets if units_inside else unit_buckets
	# One pixel of slack keeps float32 position rounding conservative at a tangent.
	var r_in := minf(unit_reach, structure_reach) + 1.0
	var r_out := outer + 1.0
	var inner_sq := r_in * r_in
	var outer_sq := r_out * r_out
	for y in range(fy, ly + 1):
		var dy := maxf(0.0, maxf(y * CELL - point.y, point.y - (y + 1) * CELL))
		var dy_sq := dy * dy
		if dy_sq > outer_sq: continue
		var dx := sqrt(outer_sq - dy_sq)
		var left := maxi(fx, floori((point.x - dx) * INV_CELL))
		var right := mini(lx, floori((point.x + dx) * INV_CELL))
		var shared_left := right + 1
		var shared_right := left - 1
		if dy_sq <= inner_sq:
			dx = sqrt(inner_sq - dy_sq)
			shared_left = floori((point.x - dx) * INV_CELL)
			shared_right = floori((point.x + dx) * INV_CELL)
		visited += right - left + 1
		for x in range(left, right + 1):
			var cells := buckets if x >= shared_left and x <= shared_right else fringe
			var bucket = cells.get(Vector2i(x, y))
			if bucket != null: result.append_array(bucket)
	if _COUNTERS.owner != 0:
		_COUNTERS.iterations(40, visited)
	return result

func nearby_opponents(point: Vector2, reach: float, observer: String, units_only := false) -> Array:
	var _call_log_scope = _COUNTERS.enter(40) if _COUNTERS.owner != 0 else null
	_ensure_team_sync()
	var obs_tk = _team_key(observer)
	var src: Dictionary = team_unit_buckets if units_only else team_buckets
	var only_cells: Dictionary
	var opp_dicts: Array = []
	var opp_count := 0
	for tk in src:
		if tk != obs_tk:
			var d: Dictionary = src[tk]
			opp_count += 1
			if opp_count == 1:
				only_cells = d
			else:
				if opp_count == 2:
					opp_dicts.append(only_cells)
				opp_dicts.append(d)
	if opp_count == 0:
		return []
	var result: Array = []
	if not is_finite(reach):
		if opp_count == 1:
			for b in only_cells.values(): result.append_array(b)
		else:
			for d: Dictionary in opp_dicts:
				for b in d.values(): result.append_array(b)
		return result
	var first_x := floori((point.x - reach) * INV_CELL)
	var first_y := floori((point.y - reach) * INV_CELL)
	var last_x := floori((point.x + reach) * INV_CELL)
	var last_y := floori((point.y + reach) * INV_CELL)
	var count := (last_x - first_x + 1) * (last_y - first_y + 1)
	if count > membership.size():
		if opp_count == 1:
			for b in only_cells.values(): result.append_array(b)
		else:
			for d: Dictionary in opp_dicts:
				for b in d.values(): result.append_array(b)
		return result
	if _COUNTERS.owner != 0:
		_COUNTERS.iterations(40, count)
	if opp_count == 1:
		for y in range(first_y, last_y + 1):
			for x in range(first_x, last_x + 1):
				var bucket = only_cells.get(Vector2i(x, y))
				if bucket != null:
					result.append_array(bucket)
	else:
		for d: Dictionary in opp_dicts:
			for y in range(first_y, last_y + 1):
				for x in range(first_x, last_x + 1):
					var bucket = d.get(Vector2i(x, y))
					if bucket != null:
						result.append_array(bucket)
	return result

func target_contacts_opponents(point: Vector2, unit_reach: float, structure_reach: float, observer: String) -> Array:
	var _call_log_scope = _COUNTERS.enter(40) if _COUNTERS.owner != 0 else null
	_ensure_team_sync()
	var obs_tk = _team_key(observer)
	var only_tk: Variant = null
	var opp_tks: Array = []
	var opp_count := 0
	for tk in team_buckets:
		if tk != obs_tk:
			opp_count += 1
			if opp_count == 1:
				only_tk = tk
			else:
				if opp_count == 2:
					opp_tks.append(only_tk)
				opp_tks.append(tk)
	if opp_count == 0:
		return []
	var outer := maxf(unit_reach, structure_reach)
	var first_x := floori((point.x - outer) * INV_CELL)
	var first_y := floori((point.y - outer) * INV_CELL)
	var last_x := floori((point.x + outer) * INV_CELL)
	var last_y := floori((point.y + outer) * INV_CELL)
	var result: Array = []
	if not is_finite(outer) or (last_x - first_x + 1) * (last_y - first_y + 1) > membership.size():
		if opp_count == 1:
			for b in (team_buckets[only_tk] as Dictionary).values(): result.append_array(b)
		else:
			for tk in opp_tks:
				for b in (team_buckets[tk] as Dictionary).values(): result.append_array(b)
		return result
	var visited := 0
	var units_inside := unit_reach <= structure_reach
	var fringe_map: Dictionary = team_structure_buckets if units_inside else team_unit_buckets
	var r_in := minf(unit_reach, structure_reach) + 1.0
	var r_out := outer + 1.0
	var inner_sq := r_in * r_in
	var outer_sq := r_out * r_out
	if opp_count == 1:
		var t_all: Dictionary = team_buckets[only_tk]
		var t_fringe: Dictionary = fringe_map.get(only_tk, {})
		for y in range(first_y, last_y + 1):
			var dy := maxf(0.0, maxf(y * CELL - point.y, point.y - (y + 1) * CELL))
			var dy_sq := dy * dy
			if dy_sq > outer_sq: continue
			var dx := sqrt(outer_sq - dy_sq)
			var left := maxi(first_x, floori((point.x - dx) * INV_CELL))
			var right := mini(last_x, floori((point.x + dx) * INV_CELL))
			var shared_left := right + 1
			var shared_right := left - 1
			if dy_sq <= inner_sq:
				dx = sqrt(inner_sq - dy_sq)
				shared_left = floori((point.x - dx) * INV_CELL)
				shared_right = floori((point.x + dx) * INV_CELL)
			visited += right - left + 1
			for x in range(left, right + 1):
				var cells := t_all if x >= shared_left and x <= shared_right else t_fringe
				var bucket = cells.get(Vector2i(x, y))
				if bucket != null: result.append_array(bucket)
	else:
		var t_alls: Array[Dictionary] = []
		var t_fringes: Array[Dictionary] = []
		for tk in opp_tks:
			t_alls.append(team_buckets[tk])
			t_fringes.append(fringe_map.get(tk, {}))
		var n_opp := t_alls.size()
		for y in range(first_y, last_y + 1):
			var dy := maxf(0.0, maxf(y * CELL - point.y, point.y - (y + 1) * CELL))
			var dy_sq := dy * dy
			if dy_sq > outer_sq: continue
			var dx := sqrt(outer_sq - dy_sq)
			var left := maxi(first_x, floori((point.x - dx) * INV_CELL))
			var right := mini(last_x, floori((point.x + dx) * INV_CELL))
			var shared_left := right + 1
			var shared_right := left - 1
			if dy_sq <= inner_sq:
				dx = sqrt(inner_sq - dy_sq)
				shared_left = floori((point.x - dx) * INV_CELL)
				shared_right = floori((point.x + dx) * INV_CELL)
			visited += right - left + 1
			for x in range(left, right + 1):
				var in_shared := x >= shared_left and x <= shared_right
				var c := Vector2i(x, y)
				for i in n_opp:
					var cells := t_alls[i] if in_shared else t_fringes[i]
					var bucket = cells.get(c)
					if bucket != null: result.append_array(bucket)
	if _COUNTERS.owner != 0:
		_COUNTERS.iterations(40, visited)
	return result

func _relocate_traffic(actor: Unit) -> void:
	_relocate_traffic_at(actor, actor.global_position)

func _relocate_traffic_at(actor: Unit, p: Vector2) -> void:
	var cell := Vector2i(floori(p.x * INV_TRAFFIC_CELL), floori(p.y * INV_TRAFFIC_CELL))
	if _traffic_membership.get(actor) == cell:
		actor._nb_traffic_cx = cell.x
		actor._nb_traffic_cy = cell.y
		return
	_remove_traffic(actor)
	_traffic_membership[actor] = cell
	actor._nb_traffic_cx = cell.x
	actor._nb_traffic_cy = cell.y
	_traffic_buckets.get_or_add(cell, []).append(actor)

func _remove_traffic(actor: Node2D) -> void:
	if actor is Unit:
		(actor as Unit)._nb_traffic_cx = -2147483648
		(actor as Unit)._nb_traffic_cy = -2147483648
	if not _traffic_membership.has(actor): return
	var cell: Vector2i = _traffic_membership[actor]
	var items: Array = _traffic_buckets[cell]
	items.erase(actor)
	if items.is_empty(): _traffic_buckets.erase(cell)
	_traffic_membership.erase(actor)

# Borrow bucket arrays only for synchronous read-only geometry selection.
# Never retain or mutate the returned arrays, or move actors during traversal.
func nearby_traffic_units(origin: Vector2, reach: float) -> Array:
	if not is_finite(reach):
		return unit_membership.keys()
	var fx := floori((origin.x - reach) * INV_TRAFFIC_CELL)
	var fy := floori((origin.y - reach) * INV_TRAFFIC_CELL)
	var lx := floori((origin.x + reach) * INV_TRAFFIC_CELL)
	var ly := floori((origin.y + reach) * INV_TRAFFIC_CELL)
	if (lx - fx + 1) * (ly - fy + 1) > _traffic_membership.size():
		return _traffic_membership.keys()
	var result: Array = []
	for y in range(fy, ly + 1):
		for x in range(fx, lx + 1):
			var bucket = _traffic_buckets.get(Vector2i(x, y))
			if bucket != null:
				result.append_array(bucket)
	return result

func traffic_contact_buckets(origin: Vector2, forward: Vector2, look: float, clearance: float) -> Array:
	# Slack covers float32 projection/quantization at the cell boundary.
	var pad := clearance + 1.0
	var pad_sq := pad * pad
	var ox := origin.x
	var oy := origin.y
	var fwd_x := forward.x
	var fwd_y := forward.y
	var end_x := ox + fwd_x * look
	var end_y := oy + fwd_y * look
	var fx := floori((minf(ox, end_x) - pad) * INV_TRAFFIC_CELL)
	var fy := floori((minf(oy, end_y) - pad) * INV_TRAFFIC_CELL)
	var lx := floori((maxf(ox, end_x) + pad) * INV_TRAFFIC_CELL)
	var ly := floori((maxf(oy, end_y) + pad) * INV_TRAFFIC_CELL)
	var result: Array = []
	var half := TRAFFIC_CELL * 0.5
	var allowance := half * (absf(fwd_x) + absf(fwd_y)) + 1.0
	var look_allow := look + allowance
	var pad_allow := pad + allowance
	for y in range(fy, ly + 1):
		var mid_y := y * TRAFFIC_CELL + half - oy
		var ny := maxf(absf(mid_y) - half, 0.0)
		var ny_sq := ny * ny
		for x in range(fx, lx + 1):
			var bucket = _traffic_buckets.get(Vector2i(x, y))
			if bucket == null: continue
			var mid_x := x * TRAFFIC_CELL + half - ox
			var nx := maxf(absf(mid_x) - half, 0.0)
			if nx * nx + ny_sq > pad_sq:
				if look <= 0.0: continue
				var along := mid_x * fwd_x + mid_y * fwd_y
				if along < -allowance or along > look_allow or absf(mid_x * fwd_y - mid_y * fwd_x) > pad_allow: continue
			result.append(bucket)
	return result
