extends RefCounted
## Candidates only. Ownership, visibility and weapon eligibility are live checks.
const _COUNTERS = preload("res://scripts/world/battle_call_counters.gd")
const CELL := 256.0
const INV_CELL := 1.0 / CELL
const TRAFFIC_CELL := 64.0
const INV_TRAFFIC_CELL := 1.0 / TRAFFIC_CELL
const _KEY_BIAS := 524288
const _KEY_SHIFT := 20
const _GRID_SHIFT := 6
const _GRID_SIDE := 64
const _GRID_SIZE := 4096
const _TGRID_SHIFT := 7
const _TGRID_SIDE := 128
const _TGRID_SIZE := 16384
var _traffic_buckets: Dictionary = {}
var _traffic_membership: Dictionary = {}
var _tgrid: Array = []
var buckets := {}
var membership := {}
var _grid_all: Array = []
var _grid_units: Array = []
var _grid_structs: Array = []
var _rev_grid := PackedInt32Array()
# Same relocation order, with structures omitted for unit-only movement queries.
var unit_buckets := {}
var unit_membership := {}
var unit_membership_revision := 0
var _unit_cell_revisions := {}
var structure_buckets := {}
var team_buckets: Dictionary = {}
var team_unit_buckets: Dictionary = {}
var team_structure_buckets: Dictionary = {}
var _team_grid_all: Dictionary = {}
var _team_grid_units: Dictionary = {}
var _team_grid_structs: Dictionary = {}
var _opp_all_cache: Dictionary = {}
var _opp_unit_cache: Dictionary = {}
var _opp_all_grid_cache: Dictionary = {}
var _opp_unit_grid_cache: Dictionary = {}
var _opp_struct_grid_cache: Dictionary = {}
var _opp_tks_cache: Dictionary = {}
var _opp_cache_dirty := true
var actor_team: Dictionary = {}
var _team_sig: Dictionary = {}
var _team_synced: bool = false
var max_footprint := 0.0
var max_unit_radius := 0.0

func _init() -> void:
	_grid_all.resize(_GRID_SIZE)
	_grid_units.resize(_GRID_SIZE)
	_grid_structs.resize(_GRID_SIZE)
	_rev_grid.resize(_GRID_SIZE)
	_tgrid.resize(_TGRID_SIZE)

static func _new_grid() -> Array:
	var g: Array = []
	g.resize(_GRID_SIZE)
	return g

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

func _add_to_team_buckets(actor: Node2D, cell: int, gidx: int, tk: Variant) -> void:
	if tk == null:
		return
	actor_team[actor] = tk
	var tb = team_buckets.get(tk)
	var tg: Array
	if tb == null:
		tb = {}
		team_buckets[tk] = tb
		tg = _new_grid()
		_team_grid_all[tk] = tg
		_opp_cache_dirty = true
	else:
		tg = _team_grid_all[tk]
	var arr = (tb as Dictionary).get(cell)
	if arr == null:
		arr = [actor]
		(tb as Dictionary)[cell] = arr
		if gidx >= 0: tg[gidx] = arr
	else:
		(arr as Array).append(actor)
	if actor is Unit:
		var tub = team_unit_buckets.get(tk)
		var tug: Array
		if tub == null:
			tub = {}
			team_unit_buckets[tk] = tub
			tug = _new_grid()
			_team_grid_units[tk] = tug
			_opp_cache_dirty = true
		else:
			tug = _team_grid_units[tk]
		var uarr = (tub as Dictionary).get(cell)
		if uarr == null:
			uarr = [actor]
			(tub as Dictionary)[cell] = uarr
			if gidx >= 0: tug[gidx] = uarr
		else:
			(uarr as Array).append(actor)
	else:
		var tsb = team_structure_buckets.get(tk)
		var tsg: Array
		if tsb == null:
			tsb = {}
			team_structure_buckets[tk] = tsb
			tsg = _new_grid()
			_team_grid_structs[tk] = tsg
			_opp_cache_dirty = true
		else:
			tsg = _team_grid_structs[tk]
		var sarr = (tsb as Dictionary).get(cell)
		if sarr == null:
			sarr = [actor]
			(tsb as Dictionary)[cell] = sarr
			if gidx >= 0: tsg[gidx] = sarr
		else:
			(sarr as Array).append(actor)

func _remove_from_team_buckets(actor: Node2D, cell: int, gidx: int) -> void:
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
				if gidx >= 0: (_team_grid_all[tk] as Array)[gidx] = null
				if (tb as Dictionary).is_empty():
					team_buckets.erase(tk)
					_team_grid_all.erase(tk)
					_opp_cache_dirty = true
	var sub_map: Dictionary = team_unit_buckets if actor is Unit else team_structure_buckets
	var sub_grids: Dictionary = _team_grid_units if actor is Unit else _team_grid_structs
	var sub = sub_map.get(tk)
	if sub != null:
		var sbucket = (sub as Dictionary).get(cell)
		if sbucket != null:
			(sbucket as Array).erase(actor)
			if (sbucket as Array).is_empty():
				(sub as Dictionary).erase(cell)
				if gidx >= 0: (sub_grids[tk] as Array)[gidx] = null
				if (sub as Dictionary).is_empty():
					sub_map.erase(tk)
					sub_grids.erase(tk)
					_opp_cache_dirty = true

func _rebuild_opp_caches() -> void:
	_opp_cache_dirty = false
	_opp_all_cache.clear()
	_opp_unit_cache.clear()
	_opp_all_grid_cache.clear()
	_opp_unit_grid_cache.clear()
	_opp_struct_grid_cache.clear()
	_opp_tks_cache.clear()

static func _gidx_from_key(cell: int) -> int:
	var cy := cell >> _KEY_SHIFT
	var cx := (cell - (cy << _KEY_SHIFT)) - _KEY_BIAS
	if cx >= 0 and cy >= 0 and cx < _GRID_SIDE and cy < _GRID_SIDE:
		return (cy << _GRID_SHIFT) + cx
	return -1

func _ensure_team_sync() -> void:
	if _team_synced and _team_sig == BattleRequest.house_teams:
		return
	_team_sig = BattleRequest.house_teams.duplicate()
	_team_synced = true
	team_buckets.clear()
	team_unit_buckets.clear()
	team_structure_buckets.clear()
	_team_grid_all.clear()
	_team_grid_units.clear()
	_team_grid_structs.clear()
	actor_team.clear()
	_opp_cache_dirty = true
	for actor in membership:
		if not is_instance_valid(actor):
			continue
		var tk = _team_key(_actor_side(actor))
		if tk != null:
			var cell: int = membership[actor]
			_add_to_team_buckets(actor, cell, _gidx_from_key(cell), tk)

func relocate_team(actor: Node2D) -> void:
	if not membership.has(actor):
		return
	var tk = _team_key(_actor_side(actor))
	var old_tk = actor_team.get(actor)
	if typeof(old_tk) == typeof(tk) and old_tk == tk:
		return
	var cell: int = membership[actor]
	var gidx := _gidx_from_key(cell)
	_remove_from_team_buckets(actor, cell, gidx)
	_add_to_team_buckets(actor, cell, gidx, tk)

func register(actor: Node2D, extent: float, structure: bool) -> void:
	if structure:
		max_footprint = maxf(max_footprint, extent)
	else:
		max_unit_radius = maxf(max_unit_radius, extent)
	relocate(actor)

func relocate(actor: Node2D) -> void:
	var p := actor.global_position
	var cx := floori(p.x * INV_CELL)
	var cy := floori(p.y * INV_CELL)
	var cell: int = (cy << _KEY_SHIFT) + (cx + _KEY_BIAS)
	var prev = membership.get(actor)
	if prev != null and int(prev) == cell:
		if actor is Unit: _relocate_traffic_at(actor, p)
		return
	if prev != null:
		remove(actor)
	var gidx := (cy << _GRID_SHIFT) + cx if (cx >= 0 and cy >= 0 and cx < _GRID_SIDE and cy < _GRID_SIDE) else -1
	membership[actor] = cell
	var arr = buckets.get(cell)
	if arr == null:
		arr = [actor]
		buckets[cell] = arr
		if gidx >= 0: _grid_all[gidx] = arr
	else:
		(arr as Array).append(actor)
	if actor is Unit:
		unit_membership[actor] = cell
		var uarr = unit_buckets.get(cell)
		if uarr == null:
			uarr = [actor]
			unit_buckets[cell] = uarr
			if gidx >= 0: _grid_units[gidx] = uarr
		else:
			(uarr as Array).append(actor)
		_touch_unit_cell(cell, gidx)
		_relocate_traffic_at(actor, p)
	else:
		var sarr = structure_buckets.get(cell)
		if sarr == null:
			sarr = [actor]
			structure_buckets[cell] = sarr
			if gidx >= 0: _grid_structs[gidx] = sarr
		else:
			(sarr as Array).append(actor)
	if _team_synced:
		_add_to_team_buckets(actor, cell, gidx, _team_key(_actor_side(actor)))

func remove(actor: Node2D) -> void:
	var raw = membership.get(actor)
	if raw == null:
		return
	var cell: int = raw
	var gidx := _gidx_from_key(cell)
	var bucket: Array = buckets[cell]
	bucket.erase(actor)
	if bucket.is_empty():
		buckets.erase(cell)
		if gidx >= 0: _grid_all[gidx] = null
	membership.erase(actor)
	_remove_from_team_buckets(actor, cell, gidx)
	if unit_membership.erase(actor):
		_remove_traffic(actor)
		var units: Array = unit_buckets[cell]
		units.erase(actor)
		if units.is_empty():
			unit_buckets.erase(cell)
			if gidx >= 0: _grid_units[gidx] = null
		_touch_unit_cell(cell, gidx)
	else:
		var structures: Array = structure_buckets[cell]
		structures.erase(actor)
		if structures.is_empty():
			structure_buckets.erase(cell)
			if gidx >= 0: _grid_structs[gidx] = null

# Membership changes only: same-cell movement is checked by the caller's watch.
func _touch_unit_cell(cell: int, gidx: int) -> void:
	unit_membership_revision += 1
	if unit_buckets.has(cell):
		_unit_cell_revisions[cell] = unit_membership_revision
		if gidx >= 0: _rev_grid[gidx] = unit_membership_revision
	else:
		_unit_cell_revisions.erase(cell)
		if gidx >= 0: _rev_grid[gidx] = 0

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
	stamp["fx"] = fx
	stamp["fy"] = fy
	stamp["lx"] = lx
	stamp["ly"] = ly
	stamp["global"] = unit_membership_revision
	stamp["all"] = all_units
	if all_units:
		stamp["in_grid"] = false
		stamp["vkeys"] = PackedInt64Array()
		stamp["vvals"] = PackedInt32Array()
		return unit_membership.keys()
	var result: Array = []
	if _COUNTERS.owner != 0:
		_COUNTERS.iterations(40, count)
	if fx >= 0 and fy >= 0 and lx < _GRID_SIDE and ly < _GRID_SIDE:
		var vvals := PackedInt32Array()
		vvals.resize(count)
		var vi := 0
		var rgrid := _rev_grid
		var ugrid := _grid_units
		for y in range(fy, ly + 1):
			var row := y << _GRID_SHIFT
			for x in range(fx, lx + 1):
				var gi := row + x
				vvals[vi] = rgrid[gi]
				vi += 1
				var bucket = ugrid[gi]
				if bucket != null: result.append_array(bucket)
		stamp["in_grid"] = true
		stamp["vvals"] = vvals
		return result
	var vkeys := PackedInt64Array()
	var vvals := PackedInt32Array()
	vkeys.resize(count)
	vvals.resize(count)
	var vi := 0
	var revs := _unit_cell_revisions
	var ub := unit_buckets
	for y in range(fy, ly + 1):
		var row_key: int = (y << _KEY_SHIFT) + _KEY_BIAS
		for x in range(fx, lx + 1):
			var cell := row_key + x
			vkeys[vi] = cell
			var rv = revs.get(cell)
			vvals[vi] = int(rv) if rv != null else 0
			vi += 1
			var bucket = ub.get(cell)
			if bucket != null: result.append_array(bucket)
	stamp["in_grid"] = false
	stamp["vkeys"] = vkeys
	stamp["vvals"] = vvals
	return result

func unit_region_unchanged(stamp: Dictionary, point: Vector2, reach: float) -> bool:
	if stamp.is_empty(): return false
	# A full-query snapshot already includes every registered unit.
	if stamp["all"]:
		return int(stamp["global"]) == unit_membership_revision
	if not is_finite(reach): return false
	var fx := floori((point.x - reach) * INV_CELL)
	var fy := floori((point.y - reach) * INV_CELL)
	var lx := floori((point.x + reach) * INV_CELL)
	var ly := floori((point.y + reach) * INV_CELL)
	var sfx: int = stamp["fx"]
	var sfy: int = stamp["fy"]
	var slx: int = stamp["lx"]
	var sly: int = stamp["ly"]
	if fx < sfx or fy < sfy or lx > slx or ly > sly:
		return false
	if int(stamp["global"]) == unit_membership_revision: return true
	var vvals: PackedInt32Array = stamp["vvals"]
	if stamp["in_grid"]:
		var rgrid := _rev_grid
		var vi := 0
		for y in range(sfy, sly + 1):
			var row := y << _GRID_SHIFT
			for x in range(sfx, slx + 1):
				if vvals[vi] != rgrid[row + x]:
					return false
				vi += 1
	else:
		var vkeys: PackedInt64Array = stamp["vkeys"]
		var revs := _unit_cell_revisions
		for i in vkeys.size():
			var rv = revs.get(vkeys[i])
			var cur := int(rv) if rv != null else 0
			if vvals[i] != cur:
				return false
	# Unrelated distant changes need not be rechecked by the next consumer.
	stamp["global"] = unit_membership_revision
	return true

func traffic_region_lt(point: Vector2, reach: float, lt) -> Array:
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
	lt._qr_valid = true
	lt._qr_fx = fx
	lt._qr_fy = fy
	lt._qr_lx = lx
	lt._qr_ly = ly
	lt._qr_global = unit_membership_revision
	lt._qr_all = all_units
	if all_units:
		lt._qr_in_grid = false
		lt._qr_vkeys.clear()
		lt._qr_vvals.clear()
		return unit_membership.keys()
	var result: Array = []
	if _COUNTERS.owner != 0:
		_COUNTERS.iterations(40, count)
	if fx >= 0 and fy >= 0 and lx < _GRID_SIDE and ly < _GRID_SIDE:
		var vvals: PackedInt32Array = lt._qr_vvals
		if vvals.size() != count:
			vvals.resize(count)
		var vi := 0
		var rgrid := _rev_grid
		var ugrid := _grid_units
		for y in range(fy, ly + 1):
			var row := y << _GRID_SHIFT
			for x in range(fx, lx + 1):
				var gi := row + x
				vvals[vi] = rgrid[gi]
				vi += 1
				var bucket = ugrid[gi]
				if bucket != null: result.append_array(bucket)
		lt._qr_in_grid = true
		lt._qr_vvals = vvals
		return result
	var vkeys: PackedInt64Array = lt._qr_vkeys
	var vvals2: PackedInt32Array = lt._qr_vvals
	if vkeys.size() != count: vkeys.resize(count)
	if vvals2.size() != count: vvals2.resize(count)
	var vi2 := 0
	var revs := _unit_cell_revisions
	var ub := unit_buckets
	for y in range(fy, ly + 1):
		var row_key: int = (y << _KEY_SHIFT) + _KEY_BIAS
		for x in range(fx, lx + 1):
			var cell := row_key + x
			vkeys[vi2] = cell
			var rv = revs.get(cell)
			vvals2[vi2] = int(rv) if rv != null else 0
			vi2 += 1
			var bucket = ub.get(cell)
			if bucket != null: result.append_array(bucket)
	lt._qr_in_grid = false
	lt._qr_vkeys = vkeys
	lt._qr_vvals = vvals2
	return result

func unit_region_unchanged_lt(lt, point: Vector2, reach: float) -> bool:
	if not lt._qr_valid: return false
	if lt._qr_all:
		return lt._qr_global == unit_membership_revision
	if not is_finite(reach): return false
	var fx := floori((point.x - reach) * INV_CELL)
	var fy := floori((point.y - reach) * INV_CELL)
	var lx := floori((point.x + reach) * INV_CELL)
	var ly := floori((point.y + reach) * INV_CELL)
	var sfx: int = lt._qr_fx
	var sfy: int = lt._qr_fy
	var slx: int = lt._qr_lx
	var sly: int = lt._qr_ly
	if fx < sfx or fy < sfy or lx > slx or ly > sly:
		return false
	if lt._qr_global == unit_membership_revision: return true
	var vvals: PackedInt32Array = lt._qr_vvals
	if lt._qr_in_grid:
		var rgrid := _rev_grid
		var vi := 0
		for y in range(sfy, sly + 1):
			var row := y << _GRID_SHIFT
			for x in range(sfx, slx + 1):
				if vvals[vi] != rgrid[row + x]:
					return false
				vi += 1
	else:
		var vkeys: PackedInt64Array = lt._qr_vkeys
		var revs := _unit_cell_revisions
		for i in vkeys.size():
			var rv = revs.get(vkeys[i])
			var cur := int(rv) if rv != null else 0
			if vvals[i] != cur:
				return false
	lt._qr_global = unit_membership_revision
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
	if fx >= 0 and fy >= 0 and lx < _GRID_SIDE and ly < _GRID_SIDE:
		var sgrid := _grid_structs
		for y in range(fy, ly + 1):
			var row := y << _GRID_SHIFT
			for x in range(fx, lx + 1):
				var bucket = sgrid[row + x]
				if bucket != null:
					result.append_array(bucket)
		return result
	var sb := structure_buckets
	for y in range(fy, ly + 1):
		var row_key: int = (y << _KEY_SHIFT) + _KEY_BIAS
		for x in range(fx, lx + 1):
			var bucket = sb.get(row_key + x)
			if bucket != null:
				result.append_array(bucket)
	return result

func nearby(point: Vector2, reach: float, units_only := false) -> Array:
	var _call_log_scope = _COUNTERS.enter(40) if _COUNTERS.owner != 0 else null
	var occupants: Dictionary = unit_membership if units_only else membership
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
	if fx >= 0 and fy >= 0 and lx < _GRID_SIDE and ly < _GRID_SIDE:
		var grid: Array = _grid_units if units_only else _grid_all
		for y in range(fy, ly + 1):
			var row := y << _GRID_SHIFT
			for x in range(fx, lx + 1):
				var bucket = grid[row + x]
				if bucket != null:
					result.append_array(bucket)
		return result
	var cells: Dictionary = unit_buckets if units_only else buckets
	for y in range(fy, ly + 1):
		var row_key: int = (y << _KEY_SHIFT) + _KEY_BIAS
		for x in range(fx, lx + 1):
			var bucket = cells.get(row_key + x)
			if bucket != null:
				result.append_array(bucket)
	return result

# Intersect each row of the existing grid with the two conservative range circles.
# In the shared columns the original mixed bucket preserves relocation order.
func target_contacts(point: Vector2, unit_reach: float, structure_reach: float) -> Array:
	var _call_log_scope = _COUNTERS.enter(40) if _COUNTERS.owner != 0 else null
	var outer := maxf(unit_reach, structure_reach)
	var px := point.x
	var py := point.y
	var fx := floori((px - outer) * INV_CELL)
	var fy := floori((py - outer) * INV_CELL)
	var lx := floori((px + outer) * INV_CELL)
	var ly := floori((py + outer) * INV_CELL)
	if (lx - fx + 1) * (ly - fy + 1) > membership.size():
		return membership.keys()
	var result: Array = []
	var visited := 0
	var units_inside := unit_reach <= structure_reach
	# One pixel of slack keeps float32 position rounding conservative at a tangent.
	var r_in := minf(unit_reach, structure_reach) + 1.0
	var r_out := outer + 1.0
	var inner_sq := r_in * r_in
	var outer_sq := r_out * r_out
	if fx >= 0 and fy >= 0 and lx < _GRID_SIDE and ly < _GRID_SIDE:
		var gall := _grid_all
		var gfringe: Array = _grid_structs if units_inside else _grid_units
		for y in range(fy, ly + 1):
			var dy := maxf(0.0, maxf(y * CELL - py, py - (y + 1) * CELL))
			var dy_sq := dy * dy
			if dy_sq > outer_sq: continue
			var dx := sqrt(outer_sq - dy_sq)
			var left := maxi(fx, floori((px - dx) * INV_CELL))
			var right := mini(lx, floori((px + dx) * INV_CELL))
			var shared_left := right + 1
			var shared_right := left - 1
			if dy_sq <= inner_sq:
				dx = sqrt(inner_sq - dy_sq)
				shared_left = floori((px - dx) * INV_CELL)
				shared_right = floori((px + dx) * INV_CELL)
			visited += right - left + 1
			var row := y << _GRID_SHIFT
			for x in range(left, right + 1):
				var bucket = gall[row + x] if (x >= shared_left and x <= shared_right) else gfringe[row + x]
				if bucket != null: result.append_array(bucket)
	else:
		var fringe := structure_buckets if units_inside else unit_buckets
		for y in range(fy, ly + 1):
			var dy := maxf(0.0, maxf(y * CELL - py, py - (y + 1) * CELL))
			var dy_sq := dy * dy
			if dy_sq > outer_sq: continue
			var dx := sqrt(outer_sq - dy_sq)
			var left := maxi(fx, floori((px - dx) * INV_CELL))
			var right := mini(lx, floori((px + dx) * INV_CELL))
			var shared_left := right + 1
			var shared_right := left - 1
			if dy_sq <= inner_sq:
				dx = sqrt(inner_sq - dy_sq)
				shared_left = floori((px - dx) * INV_CELL)
				shared_right = floori((px + dx) * INV_CELL)
			visited += right - left + 1
			var row_key: int = (y << _KEY_SHIFT) + _KEY_BIAS
			for x in range(left, right + 1):
				var cells := buckets if x >= shared_left and x <= shared_right else fringe
				var bucket = cells.get(row_key + x)
				if bucket != null: result.append_array(bucket)
	if _COUNTERS.owner != 0:
		_COUNTERS.iterations(40, visited)
	return result

func nearby_opponents(point: Vector2, reach: float, observer: String, units_only := false) -> Array:
	var _call_log_scope = _COUNTERS.enter(40) if _COUNTERS.owner != 0 else null
	_ensure_team_sync()
	if _opp_cache_dirty:
		_rebuild_opp_caches()
	var obs_tk = _team_key(observer)
	var gcache: Dictionary = _opp_unit_grid_cache if units_only else _opp_all_grid_cache
	var opp_grids_raw = gcache.get(obs_tk)
	if opp_grids_raw == null:
		var src: Dictionary = team_unit_buckets if units_only else team_buckets
		var gsrc: Dictionary = _team_grid_units if units_only else _team_grid_all
		var dlist: Array[Dictionary] = []
		var glist: Array[Array] = []
		for tk in src:
			if tk != obs_tk:
				dlist.append(src[tk])
				glist.append(gsrc[tk])
		if units_only: _opp_unit_cache[obs_tk] = dlist
		else: _opp_all_cache[obs_tk] = dlist
		gcache[obs_tk] = glist
		opp_grids_raw = glist
	var opp_grids: Array[Array] = opp_grids_raw
	var opp_count := opp_grids.size()
	if opp_count == 0:
		return []
	var result: Array = []
	if not is_finite(reach):
		var opp_dicts: Array[Dictionary] = _opp_unit_cache[obs_tk] if units_only else _opp_all_cache[obs_tk]
		for d: Dictionary in opp_dicts:
			for b in d.values(): result.append_array(b)
		return result
	var first_x := floori((point.x - reach) * INV_CELL)
	var first_y := floori((point.y - reach) * INV_CELL)
	var last_x := floori((point.x + reach) * INV_CELL)
	var last_y := floori((point.y + reach) * INV_CELL)
	var count := (last_x - first_x + 1) * (last_y - first_y + 1)
	if count > membership.size():
		var opp_dicts: Array[Dictionary] = _opp_unit_cache[obs_tk] if units_only else _opp_all_cache[obs_tk]
		for d: Dictionary in opp_dicts:
			for b in d.values(): result.append_array(b)
		return result
	if _COUNTERS.owner != 0:
		_COUNTERS.iterations(40, count)
	if first_x >= 0 and first_y >= 0 and last_x < _GRID_SIDE and last_y < _GRID_SIDE:
		if opp_count == 1:
			var only_grid: Array = opp_grids[0]
			for y in range(first_y, last_y + 1):
				var row := y << _GRID_SHIFT
				for x in range(first_x, last_x + 1):
					var bucket = only_grid[row + x]
					if bucket != null:
						result.append_array(bucket)
		else:
			for g: Array in opp_grids:
				for y in range(first_y, last_y + 1):
					var row := y << _GRID_SHIFT
					for x in range(first_x, last_x + 1):
						var bucket = g[row + x]
						if bucket != null:
							result.append_array(bucket)
		return result
	var opp_dicts: Array[Dictionary] = _opp_unit_cache[obs_tk] if units_only else _opp_all_cache[obs_tk]
	if opp_count == 1:
		var only_cells: Dictionary = opp_dicts[0]
		for y in range(first_y, last_y + 1):
			var row_key: int = (y << _KEY_SHIFT) + _KEY_BIAS
			for x in range(first_x, last_x + 1):
				var bucket = only_cells.get(row_key + x)
				if bucket != null:
					result.append_array(bucket)
	else:
		for d: Dictionary in opp_dicts:
			for y in range(first_y, last_y + 1):
				var row_key: int = (y << _KEY_SHIFT) + _KEY_BIAS
				for x in range(first_x, last_x + 1):
					var bucket = d.get(row_key + x)
					if bucket != null:
						result.append_array(bucket)
	return result

func nearby_allies(point: Vector2, reach: float, observer: String) -> Array:
	_ensure_team_sync()
	var obs_tk = _team_key(observer)
	if obs_tk == null:
		return nearby(point, reach)
	var team_dict = team_buckets.get(obs_tk)
	if team_dict == null:
		return []
	var result: Array = []
	if not is_finite(reach):
		for b in (team_dict as Dictionary).values():
			result.append_array(b)
		return result
	var first_x := floori((point.x - reach) * INV_CELL)
	var first_y := floori((point.y - reach) * INV_CELL)
	var last_x := floori((point.x + reach) * INV_CELL)
	var last_y := floori((point.y + reach) * INV_CELL)
	var count := (last_x - first_x + 1) * (last_y - first_y + 1)
	if count > membership.size():
		for b in (team_dict as Dictionary).values():
			result.append_array(b)
		return result
	if first_x >= 0 and first_y >= 0 and last_x < _GRID_SIDE and last_y < _GRID_SIDE:
		var g: Array = _team_grid_all[obs_tk]
		for y in range(first_y, last_y + 1):
			var row := y << _GRID_SHIFT
			for x in range(first_x, last_x + 1):
				var bucket = g[row + x]
				if bucket != null:
					result.append_array(bucket)
		return result
	var d: Dictionary = team_dict
	for y in range(first_y, last_y + 1):
		var row_key: int = (y << _KEY_SHIFT) + _KEY_BIAS
		for x in range(first_x, last_x + 1):
			var bucket = d.get(row_key + x)
			if bucket != null:
				result.append_array(bucket)
	return result

func target_contacts_opponents(point: Vector2, unit_reach: float, structure_reach: float, observer: String) -> Array:
	var _call_log_scope = _COUNTERS.enter(40) if _COUNTERS.owner != 0 else null
	_ensure_team_sync()
	if _opp_cache_dirty:
		_rebuild_opp_caches()
	var obs_tk = _team_key(observer)
	var opp_tks_raw = _opp_tks_cache.get(obs_tk)
	if opp_tks_raw == null:
		var tks: Array = []
		for tk in team_buckets:
			if tk != obs_tk:
				tks.append(tk)
		opp_tks_raw = tks
		_opp_tks_cache[obs_tk] = tks
	var opp_tks: Array = opp_tks_raw
	var opp_count := opp_tks.size()
	if opp_count == 0:
		return []
	var outer := maxf(unit_reach, structure_reach)
	var px := point.x
	var py := point.y
	var first_x := floori((px - outer) * INV_CELL)
	var first_y := floori((py - outer) * INV_CELL)
	var last_x := floori((px + outer) * INV_CELL)
	var last_y := floori((py + outer) * INV_CELL)
	var result: Array = []
	if not is_finite(outer) or (last_x - first_x + 1) * (last_y - first_y + 1) > membership.size():
		for tk in opp_tks:
			for b in (team_buckets[tk] as Dictionary).values(): result.append_array(b)
		return result
	var visited := 0
	var units_inside := unit_reach <= structure_reach
	var r_in := minf(unit_reach, structure_reach) + 1.0
	var r_out := outer + 1.0
	var inner_sq := r_in * r_in
	var outer_sq := r_out * r_out
	var in_grid := first_x >= 0 and first_y >= 0 and last_x < _GRID_SIDE and last_y < _GRID_SIDE
	if opp_count == 1:
		var only_tk = opp_tks[0]
		if in_grid:
			var g_all: Array = _team_grid_all[only_tk]
			var g_fringe_map: Dictionary = _team_grid_structs if units_inside else _team_grid_units
			var g_fringe = g_fringe_map.get(only_tk)
			for y in range(first_y, last_y + 1):
				var dy := maxf(0.0, maxf(y * CELL - py, py - (y + 1) * CELL))
				var dy_sq := dy * dy
				if dy_sq > outer_sq: continue
				var dx := sqrt(outer_sq - dy_sq)
				var left := maxi(first_x, floori((px - dx) * INV_CELL))
				var right := mini(last_x, floori((px + dx) * INV_CELL))
				var shared_left := right + 1
				var shared_right := left - 1
				if dy_sq <= inner_sq:
					dx = sqrt(inner_sq - dy_sq)
					shared_left = floori((px - dx) * INV_CELL)
					shared_right = floori((px + dx) * INV_CELL)
				visited += right - left + 1
				var row := y << _GRID_SHIFT
				if g_fringe != null:
					var gf: Array = g_fringe
					for x in range(left, right + 1):
						var bucket = g_all[row + x] if (x >= shared_left and x <= shared_right) else gf[row + x]
						if bucket != null: result.append_array(bucket)
				else:
					var s0 := maxi(left, shared_left)
					var s1 := mini(right, shared_right)
					for x in range(s0, s1 + 1):
						var bucket = g_all[row + x]
						if bucket != null: result.append_array(bucket)
		else:
			var fringe_map: Dictionary = team_structure_buckets if units_inside else team_unit_buckets
			var t_all: Dictionary = team_buckets[only_tk]
			var t_fringe: Dictionary = fringe_map.get(only_tk, {})
			for y in range(first_y, last_y + 1):
				var dy := maxf(0.0, maxf(y * CELL - py, py - (y + 1) * CELL))
				var dy_sq := dy * dy
				if dy_sq > outer_sq: continue
				var dx := sqrt(outer_sq - dy_sq)
				var left := maxi(first_x, floori((px - dx) * INV_CELL))
				var right := mini(last_x, floori((px + dx) * INV_CELL))
				var shared_left := right + 1
				var shared_right := left - 1
				if dy_sq <= inner_sq:
					dx = sqrt(inner_sq - dy_sq)
					shared_left = floori((px - dx) * INV_CELL)
					shared_right = floori((px + dx) * INV_CELL)
				visited += right - left + 1
				var row_key: int = (y << _KEY_SHIFT) + _KEY_BIAS
				for x in range(left, right + 1):
					var cells := t_all if x >= shared_left and x <= shared_right else t_fringe
					var bucket = cells.get(row_key + x)
					if bucket != null: result.append_array(bucket)
	else:
		var fringe_map: Dictionary = team_structure_buckets if units_inside else team_unit_buckets
		var t_alls: Array[Dictionary] = []
		var t_fringes: Array[Dictionary] = []
		for tk in opp_tks:
			t_alls.append(team_buckets[tk])
			t_fringes.append(fringe_map.get(tk, {}))
		var n_opp := t_alls.size()
		for y in range(first_y, last_y + 1):
			var dy := maxf(0.0, maxf(y * CELL - py, py - (y + 1) * CELL))
			var dy_sq := dy * dy
			if dy_sq > outer_sq: continue
			var dx := sqrt(outer_sq - dy_sq)
			var left := maxi(first_x, floori((px - dx) * INV_CELL))
			var right := mini(last_x, floori((px + dx) * INV_CELL))
			var shared_left := right + 1
			var shared_right := left - 1
			if dy_sq <= inner_sq:
				dx = sqrt(inner_sq - dy_sq)
				shared_left = floori((px - dx) * INV_CELL)
				shared_right = floori((px + dx) * INV_CELL)
			visited += right - left + 1
			var row_key: int = (y << _KEY_SHIFT) + _KEY_BIAS
			for x in range(left, right + 1):
				var in_shared := x >= shared_left and x <= shared_right
				var c := row_key + x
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
	var cx := floori(p.x * INV_TRAFFIC_CELL)
	var cy := floori(p.y * INV_TRAFFIC_CELL)
	var cell: int = (cy << _KEY_SHIFT) + (cx + _KEY_BIAS)
	var prev = _traffic_membership.get(actor)
	if prev != null and int(prev) == cell:
		actor._nb_traffic_cx = cx
		actor._nb_traffic_cy = cy
		return
	if prev != null:
		_remove_traffic(actor)
	_traffic_membership[actor] = cell
	actor._nb_traffic_cx = cx
	actor._nb_traffic_cy = cy
	var arr = _traffic_buckets.get(cell)
	if arr == null:
		arr = [actor]
		_traffic_buckets[cell] = arr
		if cx >= 0 and cy >= 0 and cx < _TGRID_SIDE and cy < _TGRID_SIDE:
			_tgrid[(cy << _TGRID_SHIFT) + cx] = arr
	else:
		(arr as Array).append(actor)

func _remove_traffic(actor: Node2D) -> void:
	if actor is Unit:
		(actor as Unit)._nb_traffic_cx = -2147483648
		(actor as Unit)._nb_traffic_cy = -2147483648
	var raw = _traffic_membership.get(actor)
	if raw == null: return
	var cell: int = raw
	var items: Array = _traffic_buckets[cell]
	items.erase(actor)
	if items.is_empty():
		_traffic_buckets.erase(cell)
		var cy := cell >> _KEY_SHIFT
		var cx := (cell - (cy << _KEY_SHIFT)) - _KEY_BIAS
		if cx >= 0 and cy >= 0 and cx < _TGRID_SIDE and cy < _TGRID_SIDE:
			_tgrid[(cy << _TGRID_SHIFT) + cx] = null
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
	if fx >= 0 and fy >= 0 and lx < _TGRID_SIDE and ly < _TGRID_SIDE:
		var tg := _tgrid
		for y in range(fy, ly + 1):
			var row := y << _TGRID_SHIFT
			for x in range(fx, lx + 1):
				var bucket = tg[row + x]
				if bucket != null:
					result.append_array(bucket)
		return result
	var tb := _traffic_buckets
	for y in range(fy, ly + 1):
		var row_key: int = (y << _KEY_SHIFT) + _KEY_BIAS
		for x in range(fx, lx + 1):
			var bucket = tb.get(row_key + x)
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
	if fx >= 0 and fy >= 0 and lx < _TGRID_SIDE and ly < _TGRID_SIDE:
		var tg := _tgrid
		for y in range(fy, ly + 1):
			var mid_y := y * TRAFFIC_CELL + half - oy
			var ny := maxf(absf(mid_y) - half, 0.0)
			var ny_sq := ny * ny
			var row := y << _TGRID_SHIFT
			for x in range(fx, lx + 1):
				var bucket = tg[row + x]
				if bucket == null: continue
				var mid_x := x * TRAFFIC_CELL + half - ox
				var nx := maxf(absf(mid_x) - half, 0.0)
				if nx * nx + ny_sq > pad_sq:
					if look <= 0.0: continue
					var along := mid_x * fwd_x + mid_y * fwd_y
					if along < -allowance or along > look_allow or absf(mid_x * fwd_y - mid_y * fwd_x) > pad_allow: continue
				result.append(bucket)
		return result
	var tb := _traffic_buckets
	for y in range(fy, ly + 1):
		var mid_y := y * TRAFFIC_CELL + half - oy
		var ny := maxf(absf(mid_y) - half, 0.0)
		var ny_sq := ny * ny
		var row_key: int = (y << _KEY_SHIFT) + _KEY_BIAS
		for x in range(fx, lx + 1):
			var bucket = tb.get(row_key + x)
			if bucket == null: continue
			var mid_x := x * TRAFFIC_CELL + half - ox
			var nx := maxf(absf(mid_x) - half, 0.0)
			if nx * nx + ny_sq > pad_sq:
				if look <= 0.0: continue
				var along := mid_x * fwd_x + mid_y * fwd_y
				if along < -allowance or along > look_allow or absf(mid_x * fwd_y - mid_y * fwd_x) > pad_allow: continue
			result.append(bucket)
	return result
