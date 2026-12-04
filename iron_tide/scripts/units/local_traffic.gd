extends RefCounted
const _COUNTERS = preload("res://scripts/world/battle_call_counters.gd")
const BridgeTraffic = preload("res://scripts/world/bridge_traffic.gd")
const BaseEscape = preload("res://scripts/units/base_escape.gd")
## Physical broad-phase keeps work local instead of scanning the first N allies.
## Idle mobile friends can make a short, collision-checked sidestep. Guarded,
## deployed, fighting, harvesting and explicitly moving units are never displaced.
var shape := CircleShape2D.new()
var query := PhysicsShapeQueryParameters2D.new()
var yield_target := Vector2.INF
var yield_left := 0.0
var yield_origin := Vector2.INF
var nearby: Array = []
var _query_ranks: Dictionary = {}
var query_origin := Vector2.INF
var _query_world: Battle
var _query_radius := 0.0
var _query_mask := 0
var _query_max_radius := 0.0
var _query_region: Dictionary = {}
var _qr_valid := false
var _qr_all := false
var _qr_in_grid := false
var _qr_fx := 0
var _qr_fy := 0
var _qr_lx := 0
var _qr_ly := 0
var _qr_global := 0
var _qr_vvals := PackedInt32Array()
var _qr_vkeys := PackedInt64Array()
# Keep rejected broad-phase members so same-cell arrivals and layer changes
# cannot hide behind a valid bucket revision. These are not steering candidates.
var _query_watch: Array[Unit] = []

const CONGESTION := "friendly_congestion_escape"
const CONGESTION_SECONDS := 2.0
const EMPTY_CONGESTION: Dictionary = {}

static func passing(unit: Unit) -> bool:
	var s: Dictionary = unit.special
	if s.is_empty() or (unit._sk_len == s.size() and (unit._special_flags & Unit._SF_TRAFFIC) == 0):
		return false
	return s.has(CONGESTION) and s[CONGESTION].get("passing", false)

func tick_congestion(unit: Unit, delta: float) -> void:
	if unit.is_air or unit.embarked_in != null or unit._dead: return
	var is_infantry := not unit.is_naval and unit.is_infantry
	var sp: Dictionary = unit.special
	var has_state := not sp.is_empty() and (unit._sk_len != sp.size() or (unit._special_flags & Unit._SF_TRAFFIC) != 0) and sp.has(CONGESTION)
	if is_infantry and not has_state: return
	if not is_infantry and not unit.is_naval and not unit.has_move_order and (Engine.get_physics_frames() + unit.get_instance_id()) % 30 == 0:
		settle_overlapping_vehicle(unit)
	if not has_state:
		if is_infantry or not unit.has_move_order or unit.hold_position or unit._deployed or unit.repairing or unit._stun_timer > 0.0 or AlliedAbilities.frozen(unit):
			return
	var state: Dictionary = unit.special[CONGESTION] if has_state else EMPTY_CONGESTION
	if state.get("passing", false):
		# Never restore a solid body while another friendly hull still overlaps it.
		var world = unit._navigation_world()
		var contacts: Array = world.neighborhood.nearby(unit.position, unit.radius + world.neighborhood.max_unit_radius + 4.0, true) if world != null else nearby
		for other in contacts:
			if not is_instance_valid(other) or not other is Unit: continue
			var lim: float = unit.radius + other.radius + 4.0
			if unit.position.distance_squared_to(other.position) >= lim * lim: continue
			if _congestion_friend(unit, other):
				state.clear_seconds = 0.0
				return
		state.clear_seconds = float(state.get("clear_seconds",0.0)) + delta
		if state.clear_seconds >= 0.35 and (not unit.has_move_order or unit.position.distance_to(state.origin) >= 24.0):
			unit.special.erase(CONGESTION)
		return
	if is_infantry or not unit.has_move_order or unit.hold_position or unit._deployed or unit.repairing or unit._stun_timer > 0.0 or AlliedAbilities.frozen(unit):
		unit.special.erase(CONGESTION)
		return
	var blocked := false
	for i in unit.get_slide_collision_count():
		var other = unit.get_slide_collision(i).get_collider()
		if _congestion_friend(unit, other) and not _friendly_pair_policy(unit, other):
			var lim: float = unit.radius + other.radius + 8.0
			if unit.position.distance_squared_to(other.position) < lim * lim:
				blocked = true
				break
	# Sea and amphibious traffic use actual contacts, not the ground steering query.
	if not blocked and not unit.is_naval:
		blocked = _congestion_blocker_ahead(unit)
	if not blocked:
		if has_state: unit.special.erase(CONGESTION)
		return
	if state.is_empty() or unit.position.distance_to(state.origin) >= 8.0:
		unit.special[CONGESTION] = {"origin":unit.position,"seconds":0.0,"passing":false}
		return
	state.seconds += delta
	if state.seconds + 0.000001 >= CONGESTION_SECONDS:
		state.passing = true
		state.origin = unit.position
		state.clear_seconds = 0.0
		# These transient steering probes must not retain the old solid-body detour.
		invalidate_query()
		unit._dodge_t=0.0

# Only the close forward obstruction matters to the congestion timer. The
# wider steering/watch cache is still validated by every steering consumer.
func _congestion_blocker_ahead(unit: Unit) -> bool:
	var world: Battle = unit._combat_world if unit._combat_world != null else (unit._navigation_world() as Battle)
	var origin := unit.position
	if world != null and world.units.size() >= 96 and origin == unit.global_position and not unit.is_infantry and NativeRuntime.api != null:
		var pf_n := Engine.get_physics_frames()
		if (world._native_spatial_pf == pf_n and world._native_spatial_ucount == world.units.size()) or world.ensure_native_spatial(pf_n):
			var waypoint_n: Vector2 = unit.move_target
			if unit._path_pts.size() >= 2: waypoint_n = unit._path_pts[clampi(unit._path_i, 1, unit._path_pts.size() - 1)]
			var dir_n := origin.direction_to(waypoint_n)
			if BattleRequest._team_by_slot_count != BattleRequest.house_teams.size(): BattleRequest.sync_team_slots()
			var tbs_n := BattleRequest._team_by_slot
			var u_slot_n := unit._side_slot
			var u_team_n := tbs_n[u_slot_n] if u_slot_n < tbs_n.size() else -1
			var hit_idxs: PackedInt32Array = NativeRuntime.api.spatial_query_congestion(
				unit._native_spatial_idx, origin.x, origin.y, dir_n.x, dir_n.y, unit.radius, u_slot_n, u_team_n
			)
			if hit_idxs.is_empty():
				return false
			var sp_units := world._native_spatial_units
			var sp_len := sp_units.size()
			for hi in hit_idxs:
				if hi < 0 or hi >= sp_len: continue
				var raw_o = sp_units[hi]
				if not is_instance_valid(raw_o) or raw_o == unit: continue
				var o: Unit = raw_o
				if o._dead or o.embarked_in != null: continue
				if not _friendly_pair_policy(unit, o): return true
			return false
	var contacts: Array
	if world != null and world.units.size() >= 96 and origin == unit.global_position and not unit.is_infantry:
		contacts = world.neighborhood.nearby_traffic_units(origin, unit.radius + world.neighborhood.max_unit_radius + 8.0)
	else:
		ensure_candidates(unit)
		contacts = nearby
	if contacts.is_empty(): return false
	var waypoint: Vector2 = unit.move_target
	if unit._path_pts.size() >= 2: waypoint=unit._path_pts[clampi(unit._path_i,1,unit._path_pts.size()-1)]
	var direction := origin.direction_to(waypoint)
	var dx_dir := direction.x
	var dy_dir := direction.y
	var ox := origin.x
	var oy := origin.y
	var u_rad := unit.radius
	if BattleRequest._team_by_slot_count != BattleRequest.house_teams.size(): BattleRequest.sync_team_slots()
	var tbs := BattleRequest._team_by_slot
	var tbs_len := tbs.size()
	var u_slot := unit._side_slot
	var u_team := tbs[u_slot] if u_slot < tbs_len else -1
	for other in contacts:
		if not is_instance_valid(other) or not other is Unit or other == unit: continue
		var o: Unit = other
		if (o.collision_layer & 1) == 0 or o._dead or o.embarked_in != null or o.is_air or o.is_naval: continue
		var o_slot := o._side_slot
		if o_slot != u_slot and (u_team < 0 or o_slot >= tbs_len or tbs[o_slot] != u_team): continue
		var op := o.position
		var off_x := op.x - ox
		var off_y := op.y - oy
		var lim: float = u_rad + o.radius + 8.0
		if off_x * dx_dir + off_y * dy_dir <= 0.0 or off_x * off_x + off_y * off_y >= lim * lim: continue
		if not _friendly_pair_policy(unit, o): return true
	return false

# Resolve a parked hull intersection locally, preserving the unit's current orders.
func settle_overlapping_vehicle(unit: Unit) -> void:
	if unit._deployed or unit.is_harvester or unit.repairing or unit.is_infantry or (not unit.special.is_empty() and unit.special.get("expedition_convoy_paused", false)): return
	var world := unit._navigation_world()
	if world == null or world.path_service == null: return
	var reach: float = unit.radius + world.neighborhood.max_unit_radius
	var start := unit.global_position
	var blocking: Array[Unit] = []
	var distance := 0.0
	for other in world.neighborhood.nearby(start, reach, true):
		if not _ground_friend(unit, other) or other.has_move_order or other.is_infantry: continue
		var clearance: float = unit.radius + other.radius
		var lim := clearance - 1.0
		if start.distance_squared_to(other.global_position) >= lim * lim: continue
		blocking.append(other)
		distance = maxf(distance, clearance + 4.0)
	if blocking.is_empty(): return
	var existing := unit.get_collision_exceptions()
	for other in blocking:
		if other not in existing: unit.add_collision_exception_with(other)
	for i in 12:
		var step := Vector2.RIGHT.rotated(i * TAU / 12.0) * distance
		var goal := start + step
		if not Rect2(Vector2.ZERO, Vector2.ONE * world.path_service.map_size).has_point(goal): continue
		if not unit._domain_ok(goal) or not world.path_service.line_walkable(start, goal, world.path_service.cost): continue
		var free := true
		for other in blocking:
			if goal.distance_to(other.global_position) < unit.radius + other.radius + 1.0:
				free = false
				break
		if free and not unit.test_move(unit.global_transform, step):
			unit.move_and_collide(step)
			world.neighborhood.relocate(unit)
			break
	for other in blocking:
		if other not in existing: unit.remove_collision_exception_with(other)

static func _ground_friend(unit: Unit, other) -> bool:
	return is_instance_valid(other) and other is Unit and other != unit and not other._dead and other.embarked_in == null and not other.is_air and not other.is_naval and BattleRequest.friendly(unit.side,other.side)


static func friendly_unit_pair(unit: Unit, other: Unit) -> bool:
	if not BattleRequest.friendly(unit.side,other.side): return false
	return _friendly_pair_policy(unit,other)

# Traffic may share space after a real jam, but a ship must not gain a new
# exception against a land unit unless it is an amphibious hull at land contact.
static func _congestion_domain(unit: Unit, other: Unit) -> bool:
	if unit.is_air or other.is_air: return false
	if unit.special.has("hollywood_on_deck") != other.special.has("hollywood_on_deck"): return false
	if unit.is_naval == other.is_naval: return true
	var hull := unit if unit.is_naval else other
	var ground := other if unit.is_naval else unit
	if not hull.is_amphibious: return false
	var world := hull._navigation_world()
	if world == null or world.path_service == null: return false
	var path := world.path_service
	var point := ground.global_position
	if path.near_deck(point, ground.radius): return false
	if path.native_map_id == "yr_sov01": return (path.native_flags(point) & 1) != 0
	return not path.in_water(point)

static func _congestion_friend(unit: Unit, other) -> bool:
	return is_instance_valid(other) and other is Unit and other != unit and not other._dead \
		and other.embarked_in == null and BattleRequest.friendly(unit.side, other.side) and _congestion_domain(unit, other)

static func _friendly_pair_policy(unit: Unit, other: Unit) -> bool:
	if unit.is_air and other.is_air: return true
	var us: Dictionary = unit.special
	var os: Dictionary = other.special
	var u_tr: bool = not us.is_empty() and (unit._sk_len != us.size() or (unit._special_flags & Unit._SF_TRAFFIC) != 0)
	var o_tr: bool = not os.is_empty() and (other._sk_len != os.size() or (other._special_flags & Unit._SF_TRAFFIC) != 0)
	if u_tr or o_tr:
		var u_pass: bool = u_tr and us.has(CONGESTION) and bool(us[CONGESTION].get("passing", false))
		var o_pass: bool = o_tr and os.has(CONGESTION) and bool(os[CONGESTION].get("passing", false))
		if (u_pass or o_pass) and _congestion_domain(unit, other): return true
	var both_ground := not unit.is_air and not other.is_air and not unit.is_naval and not other.is_naval
	var u_ally := unit._is_ally
	var o_ally := other._is_ally
	if both_ground and (u_tr or o_tr):
		if (u_ally and u_tr and BaseEscape.active(unit)) \
			or (o_ally and o_tr and BaseEscape.active(other)):
			return true
	if u_ally != o_ally:
		if BattleRequest._team_by_slot_count != BattleRequest.house_teams.size(): BattleRequest.sync_team_slots()
		var ai_u := other if u_ally else unit
		var sl := ai_u._side_slot
		var tbs := BattleRequest._team_by_slot
		if sl == BattleRequest.SLOT_ENEMY or (sl < tbs.size() and tbs[sl] >= 0):
			return true
	return both_ground and (unit.is_infantry or other.is_infantry)

func bridge_direction(unit: Unit, direction: Vector2) -> Vector2:
	if unit.is_air or unit.is_naval or direction.is_zero_approx(): return direction
	var waypoint: Vector2 = unit.move_target
	if unit._path_pts.size()>=2:
		waypoint = unit._path_pts[clampi(unit._path_i,1,unit._path_pts.size()-1)]
	# Hand back to exact route/arrival steering near a corner or destination.
	var pos := unit.global_position
	if pos.distance_squared_to(waypoint)<6400.0: return direction
	var world = unit._combat_world if unit._combat_world != null else unit._navigation_world()
	if world == null or world.path_service == null: return direction
	var ps = world.path_service
	if _COUNTERS.owner == 0 and not ps.native_map_id.is_empty() and ps._deck_map_id == ps.native_map_id:
		if ps._native_decks.is_empty(): return direction
		var margin: float = unit.radius + 40.0
		if margin <= ps.MAX_DECK_MARGIN and pos.is_finite():
			var cols: int = ps._deck_columns
			var cx := floori(pos.x * ps._INV_DECK_CELL) + 1
			var cy := floori(pos.y * ps._INV_DECK_CELL) + 1
			if cx >= 0 and cy >= 0 and cx < cols and cy < cols and ps._deck_cells[cy * cols + cx] == 0:
				return direction
	if not ps.has_any_decks(): return direction
	var deck: Rect2 = ps.bridge_at(pos,unit.radius+40.0)
	if not deck.has_area(): return direction
	var axis := Vector2.RIGHT if deck.size.x>deck.size.y else Vector2.DOWN
	if absf(direction.dot(axis))<0.4: return direction
	if axis.dot(direction)<0: axis=-axis
	var right := Vector2(-axis.y,axis.x)
	var width := minf(deck.size.x,deck.size.y)
	var lane := minf(width*0.25,maxf(0.0,width*0.5-unit.radius-5.0))
	var lateral: float = (pos-deck.get_center()).dot(right)
	# Opposing columns keep their own right-hand lane instead of both targeting
	# the same A* cell centre. The original path still owns entry, exit and orders.
	return (axis*80.0+right*clampf(lane-lateral,-50.0,50.0)).normalized()

func invalidate_query() -> void:
	query_origin = Vector2.INF
	_qr_valid = false
	_query_region.clear()
	_query_watch.clear()
	nearby.clear()
	_query_ranks.clear()

func reset() -> void:
	invalidate_query()
	yield_origin = Vector2.INF
	yield_target = Vector2.INF
	yield_left = 0.0

func tick_idle(unit: Unit, delta: float) -> bool:
	yield_left = maxf(0.0, yield_left - delta)
	if yield_target == Vector2.INF:
		return false
	if yield_left <= 0.0 or unit.global_position.distance_to(yield_target) <= 6.0:
		yield_target = Vector2.INF
		unit.move_target = unit.global_position
		unit.velocity = Vector2.ZERO
		return true
	unit._move_toward(yield_target, delta, false)
	unit._face_if_moving()
	return true

# Candidate membership lives for the battle until its dependencies change.
# Every consumer validates coverage and live membership before reuse.
func ensure_candidates(unit: Unit, force := false) -> void:
	if not unit.is_air and not unit.is_naval and unit.is_infantry:
		if _qr_valid or not nearby.is_empty(): invalidate_query()
		return
	var world: Battle = unit._combat_world if unit._combat_world != null else (unit._navigation_world() as Battle)
	var radius := unit.radius + 60.0 + maxf(60.0, unit.move_speed * 0.8) + 64.0
	var mask := 8 if unit.is_air else 1
	if not force and _can_reuse_candidates(unit, world, radius, mask):
		return
	_rebuild_candidates(unit, world, radius, mask)

func _can_reuse_candidates(unit: Unit, world: Battle, radius: float, mask: int) -> bool:
	# Physics-only bodies have no complete membership change journal. Preserve
	# the original physical query rather than claiming an unsafe sparse hit.
	if world == null or world.units.size() < 96 or world != _query_world:
		return false
	if mask != _query_mask or radius > _query_radius:
		return false
	var position := unit.global_position
	var px := position.x; var py := position.y
	var qdx := query_origin.x - px; var qdy := query_origin.y - py
	if qdx * qdx + qdy * qdy > 576.0:
		return false
	var index = world.neighborhood
	var max_r: float = index.max_unit_radius
	if max_r > _query_max_radius:
		return false
	if not index.unit_region_unchanged_lt(self, position, radius + max_r):
		return false
	for actor: Unit in _query_watch:
		if not is_instance_valid(actor):
			continue
		if (actor.collision_layer & mask) != 0:
			var ap := actor.global_position
			var dx := px - ap.x; var dy := py - ap.y
			var lim: float = radius + actor.radius
			if dx * dx + dy * dy <= lim * lim:
				return false
	return true

func _rebuild_candidates(unit: Unit, world: Battle, radius: float, mask: int) -> void:
	nearby.clear()
	_query_ranks.clear()
	_query_watch.clear()
	_qr_valid = false
	var query_position := unit.global_position
	if world != null and world.units.size() >= 96:
		var index = world.neighborhood
		var max_r: float = index.max_unit_radius
		var reach: float = radius + max_r
		var px := query_position.x; var py := query_position.y
		var n_near := 0
		for candidate in index.traffic_region_lt(query_position, reach, self):
			if not is_instance_valid(candidate) or not candidate is Unit or candidate == unit:
				continue
			var actor: Unit = candidate
			if (actor.collision_layer & mask) != 0:
				var ap := actor.global_position
				var dx := px - ap.x; var dy := py - ap.y
				var distance: float = radius + actor.radius
				if dx * dx + dy * dy <= distance * distance:
					_query_ranks[actor] = n_near
					n_near += 1
					nearby.append(actor)
					continue
			_query_watch.append(actor)
		_query_max_radius = max_r
	else:
		shape.radius = radius
		query.shape = shape
		query.transform = Transform2D(0.0, query_position)
		query.collision_mask = mask
		query.exclude = [unit.get_rid()]
		for hit in unit.get_world_2d().direct_space_state.intersect_shape(query, 256):
			nearby.append(hit.collider)
	_query_world = world
	_query_radius = radius
	_query_mask = mask
	query_origin = query_position

func apply(unit:Unit, _delta: float) -> void:
	var _call_log_scope = _COUNTERS.enter(26) if _COUNTERS.owner != 0 else null
	if not unit.is_air and not unit.is_naval and unit.is_infantry:
		if _query_world != null or not nearby.is_empty(): invalidate_query()
		return
	var _fast_world: Battle = unit._combat_world if unit._combat_world != null else (unit._navigation_world() as Battle)
	if _fast_world != null and _fast_world.units.size() >= 96 and NativeRuntime.api != null:
		if not unit.is_air and not unit.is_naval and passing(unit):
			return
		var pf_f := Engine.get_physics_frames()
		if (_fast_world._native_spatial_pf == pf_f and _fast_world._native_spatial_ucount == _fast_world.units.size()) or _fast_world.ensure_native_spatial(pf_f):
			var speed_f: float = unit.velocity.length()
			var forward_f: Vector2 = unit.velocity.normalized()
			var pos_f: Vector2 = unit.global_position
			var remaining_f: float = pos_f.distance_to(unit.move_target)
			var look_f := minf(maxf(60.0, speed_f * 0.8), remaining_f)
			var check_lane_f: bool = not unit.is_air and not unit.is_naval and speed_f > 1.0 and remaining_f > 30.0
			var actor_rad_f: float = unit.radius
			var qmask_f := 8 if unit.is_air else 1
			var dom_f := (1 if unit.is_air else 0) | (2 if unit.is_naval else 0)
			if BattleRequest._team_by_slot_count != BattleRequest.house_teams.size(): BattleRequest.sync_team_slots()
			var tbs_f := BattleRequest._team_by_slot
			var tbs_f_len := tbs_f.size()
			var u_slot_f := unit._side_slot
			var u_team_f := tbs_f[u_slot_f] if u_slot_f < tbs_f_len else -1
			var hit_idxs_f: PackedInt32Array = NativeRuntime.api.spatial_query_avoidance(
				unit._native_spatial_idx, pos_f.x, pos_f.y, forward_f.x, forward_f.y,
				actor_rad_f, look_f, check_lane_f, qmask_f, u_slot_f, u_team_f, dom_f
			)
			if _COUNTERS.owner != 0: _COUNTERS.iterations(26, hit_idxs_f.size())
			if hit_idxs_f.is_empty():
				return
			var push_f := Vector2.ZERO
			var head_on_f := 0.0
			var wait_factor_f := 1.0
			var sp_u := _fast_world._native_spatial_units
			var sp_n := sp_u.size()
			var px_f := pos_f.x; var py_f := pos_f.y
			var dir_x_f := forward_f.x; var dir_y_f := forward_f.y
			for hi in hit_idxs_f:
				if hi < 0 or hi >= sp_n: continue
				var raw_f = sp_u[hi]
				if not is_instance_valid(raw_f) or raw_f == unit:
					continue
				var other_f: Unit = raw_f
				if other_f._dead or other_f.hp <= 0.0 or other_f.embarked_in != null:
					continue
				if (other_f.collision_layer & qmask_f) == 0: continue
				var o_slot_f := other_f._side_slot
				var o_has_team_f := o_slot_f < tbs_f_len and tbs_f[o_slot_f] >= 0
				if (u_slot_f == o_slot_f or o_has_team_f) and _friendly_pair_policy(unit, other_f): continue
				if u_slot_f != o_slot_f and not o_has_team_f and friendly_unit_pair(unit, other_f): continue
				var op_f := other_f.global_position
				var off_x_f := op_f.x - px_f
				var off_y_f := op_f.y - py_f
				var clearance_f := actor_rad_f + other_f.radius + 4.0
				var dist2_f := off_x_f * off_x_f + off_y_f * off_y_f
				if dist2_f < clearance_f * clearance_f:
					var dist_f := sqrt(dist2_f)
					if dist_f > 0.01 and dist_f < clearance_f:
						push_f -= Vector2(off_x_f, off_y_f) / dist_f * (clearance_f - dist_f) * 0.6
				if check_lane_f:
					var along_f := off_x_f * dir_x_f + off_y_f * dir_y_f
					if along_f > 0.0 and along_f < look_f:
						var lateral_f := absf(off_x_f * dir_y_f - off_y_f * dir_x_f)
						if lateral_f < clearance_f:
							if yield_target == Vector2.INF and (unit.has_move_order or unit.is_harvester):
								var combined_rad_f: float = actor_rad_f + other_f.radius
								if lateral_f < combined_rad_f and _request_yield_after_pair_check(unit, other_f, forward_f):
									var contact_f := sqrt(maxf(0.0, combined_rad_f * combined_rad_f - lateral_f * lateral_f))
									wait_factor_f = minf(wait_factor_f, clampf((along_f - contact_f - 4.0) / look_f, 0.0, 1.0))
							if (other_f.has_move_order or other_f.is_harvester) and other_f.velocity.normalized().dot(forward_f) < -0.5:
								head_on_f = maxf(head_on_f, 1.0 - along_f / look_f)
								BridgeTraffic.record(unit, "head_on", other_f)
			if head_on_f > 0.0:
				var right_f := Vector2(-forward_f.y, forward_f.x)
				if _fast_world.path_service != null:
					var service_f = _fast_world.path_service
					if service_f.line_walkable(pos_f, pos_f + right_f * 40.0, service_f.cost):
						unit.velocity = (forward_f + right_f * head_on_f).normalized() * speed_f
			if wait_factor_f < 1.0: BridgeTraffic.record(unit, "yield_slowdown")
			unit.velocity = unit.velocity * wait_factor_f + push_f
			return
	ensure_candidates(unit)
	# Passing ground units never steer away from friendly hulls. Keep the
	# refreshed query for turn planning and the tick that restores collision.
	if nearby.is_empty() or (not unit.is_air and not unit.is_naval and passing(unit)): return
	var speed: float = unit.velocity.length()
	var forward: Vector2 = unit.velocity.normalized()
	var remaining: float = unit.global_position.distance_to(unit.move_target)
	var look := minf(maxf(60.0, speed * 0.8), remaining)
	var check_lane: bool = not unit.is_air and not unit.is_naval and speed > 1.0 and remaining > 30.0
	var position: Vector2 = unit.global_position
	var actor_radius: float = unit.radius
	var owner: String = unit.side
	var air: bool = unit.is_air
	var naval: bool = unit.is_naval
	var push := Vector2.ZERO
	var head_on := 0.0
	var wait_factor := 1.0
	var contacts := _exact_avoidance_contacts(unit, position, forward, look, check_lane, owner, air, naval)
	if _COUNTERS.owner != 0: _COUNTERS.iterations(26,contacts.size())
	if BattleRequest._team_by_slot_count != BattleRequest.house_teams.size(): BattleRequest.sync_team_slots()
	var tbs_a := BattleRequest._team_by_slot
	var tbs_a_len := tbs_a.size()
	var u_slot_a := unit._side_slot
	for entry in contacts:
		var other: Unit = entry[0]
		var offset: Vector2 = entry[1]
		var clearance: float = entry[2]
		var distance_squared: float = entry[3]
		var along: float = entry[4]
		var lateral: float = entry[5]
		var in_lane: bool = entry[6]
		var o_slot_a := other._side_slot
		var o_has_team := o_slot_a < tbs_a_len and tbs_a[o_slot_a] >= 0
		if (u_slot_a == o_slot_a or o_has_team) and _friendly_pair_policy(unit, other): continue
		if u_slot_a != o_slot_a and not o_has_team and friendly_unit_pair(unit, other): continue
		if distance_squared < clearance * clearance:
			var distance := sqrt(distance_squared)
			if distance > 0.01 and distance < clearance:
				push -= offset / distance * (clearance - distance) * 0.6
		if in_lane:
			if yield_target == Vector2.INF and (unit.has_move_order or unit.is_harvester):
				var combined_radius: float = actor_radius + other.radius
				if lateral < combined_radius and _request_yield_after_pair_check(unit, other, forward):
					# Use the actual front of the swept circle at this offset.
					var contact := sqrt(maxf(0.0, combined_radius * combined_radius - lateral * lateral))
					wait_factor = minf(wait_factor, clampf((along - contact - 4.0) / look, 0.0, 1.0))
			if (other.has_move_order or other.is_harvester) and other.velocity.normalized().dot(forward) < -0.5:
				head_on = maxf(head_on, 1.0 - along / look)
				BridgeTraffic.record(unit,"head_on",other)
	if head_on > 0.0:
		var right := Vector2(-forward.y, forward.x)
		var world = unit._navigation_world()
		if world != null and world.path_service != null:
			var service = world.path_service
			if service.line_walkable(unit.global_position, unit.global_position + right * 40.0, service.cost):
				unit.velocity = (forward + right * head_on).normalized() * speed
	if wait_factor < 1.0: BridgeTraffic.record(unit,"yield_slowdown")
	unit.velocity = unit.velocity * wait_factor + push

# Exact geometry is evaluated once, before sorting and before any yield policy.
# The legacy cache remains authoritative for order and for other consumers.
func _exact_avoidance_contacts(unit: Unit, point: Vector2, direction: Vector2, look: float, check_lane: bool, owner: String, air: bool, naval: bool) -> Array:
	var buckets: Array
	var rank_candidates := false
	if _query_world != null and _query_world.units.size() >= 96 and nearby.size() > 2:
		var tree_parent := unit.get_parent() as Node2D
		if tree_parent != null and tree_parent.global_transform == Transform2D.IDENTITY:
			var index = _query_world.neighborhood
			var reach: float = unit.radius + index.max_unit_radius + 4.0
			var lane_look := look if check_lane else 0.0
			if point.is_finite() and direction.is_finite() and is_finite(lane_look) and is_finite(reach) and reach >= 0.0 and reach + lane_look <= 512.0:
				buckets = index.traffic_contact_buckets(point, direction, lane_look, reach)
				rank_candidates = true
	if not rank_candidates:
		buckets = [nearby]
	var selected: Array = []
	var ranked = null
	var by_rank = null
	var first_rank := -1
	var actor_radius := unit.radius
	var qmask := _query_mask
	var px := point.x; var py := point.y
	var dir_x := direction.x; var dir_y := direction.y
	if BattleRequest._team_by_slot_count != BattleRequest.house_teams.size(): BattleRequest.sync_team_slots()
	var tbs := BattleRequest._team_by_slot
	var tbs_len := tbs.size()
	var owner_slot := unit._side_slot
	var owner_team := tbs[owner_slot] if owner_slot < tbs_len else -1
	var qranks := _query_ranks
	for bucket: Array in buckets:
		for candidate in bucket:
			var rank := -1
			if rank_candidates:
				rank = qranks.get(candidate, -1)
				if rank < 0: continue
			if not is_instance_valid(candidate) or not candidate is Unit: continue
			var other: Unit = candidate
			if (other.collision_layer & qmask) == 0: continue
			if other.hp <= 0.0 or other.embarked_in != null or other.is_air != air or other.is_naval != naval: continue
			var o_slot := other._side_slot
			if o_slot != owner_slot and (owner_team < 0 or o_slot >= tbs_len or tbs[o_slot] != owner_team): continue
			var op := other.global_position
			var off_x := op.x - px
			var off_y := op.y - py
			var clearance := actor_radius + other.radius + 4.0
			var distance_squared := off_x * off_x + off_y * off_y
			var clear_hit := distance_squared < clearance * clearance
			var along := 0.0
			var lateral := 0.0
			var in_lane := false
			if check_lane:
				along = off_x * dir_x + off_y * dir_y
				if along > 0.0 and along < look:
					lateral = absf(off_x * dir_y - off_y * dir_x)
					in_lane = lateral < clearance
				if not clear_hit and not in_lane: continue
			else:
				if not clear_hit: continue
				along = off_x * dir_x + off_y * dir_y
			var entry := [other, Vector2(off_x, off_y), clearance, distance_squared, along, lateral, in_lane]
			if not rank_candidates:
				selected.append(entry)
			elif first_rank < 0:
				first_rank = rank
				selected.append(entry)
			else:
				if ranked == null:
					ranked = PackedInt32Array([first_rank])
					by_rank = {first_rank: selected[0]}
					selected.clear()
				ranked.append(rank)
				by_rank[rank] = entry
	if ranked != null:
		ranked.sort()
		for rank in ranked:
			selected.append(by_rank[rank])
	return selected

# Neutral actors are solid without being eligible for friendly yielding. Use a
# short live corridor, not a map-wide occupancy grid or remembered unit list.
static func campaign_neutral_blockers(unit: Unit, world: Battle, waypoint: Vector2, stalled := false) -> Array:
	if world == null or world.skirmish or world.endless or not world.uses_ground_passages(unit):
		return []
	if preload("res://scripts/expedition/rules.gd").active(): return []
	if unit.special.has("hollywood_on_deck") or unit.special.get("hollywood_deck_goal", Vector2.INF) == unit.move_target:
		return [] # The elevated lane cannot use the street planner's circles.
	var start := unit.global_position
	var leg := (waypoint - start).limit_length(240.0)
	if leg.is_zero_approx(): return []
	var end := start + leg
	var corridor_margin := 48.0
	var reach: float = leg.length() * 0.5 + unit.radius + world.neighborhood.max_unit_radius + 8.0 + corridor_margin
	var blockers := []
	var blocked := false
	for other in world.neighborhood.nearby(start + leg * 0.5, reach, true):
		if not is_instance_valid(other) or not other is Unit or other == unit or other.side != "neutral": continue
		if other._dead or other.hp <= 0.0 or other.is_queued_for_deletion() or other.embarked_in != null or other.is_air or other.is_naval: continue
		if (other.collision_layer & unit.collision_mask) == 0 or other.special.has("hollywood_on_deck") or friendly_unit_pair(unit, other): continue
		if other.velocity.length_squared() > 64.0 or (not stalled and other.has_move_order): continue
		var clearance: float = unit.radius + other.radius + 8.0
		var closest := Geometry2D.get_closest_point_to_segment(other.global_position, start, end)
		var distance_sq := closest.distance_squared_to(other.global_position)
		if distance_sq > pow(clearance + corridor_margin, 2) or not world.actor_visible_to(unit.side, other, unit): continue
		if distance_sq <= clearance * clearance: blocked = true
		blockers.append({"position": other.global_position, "radius": clearance})
	return blockers if blocked else []

# Only detour when a stopped ally or neutral actor obstructs the current leg.
# These circles belong to one request; they never change shared terrain.
func stalled_blockers(unit: Unit, waypoint: Vector2) -> Array:
	var neutrals := campaign_neutral_blockers(unit, unit._navigation_world(), waypoint, true)
	ensure_candidates(unit, true)
	var blockers := []
	var blocked := false
	for other in nearby:
		if not is_instance_valid(other) or not other is Unit or other._dead or other.embarked_in != null:
			continue
		if (other.collision_layer & _query_mask) == 0: continue
		if not BattleRequest.friendly(other.side,unit.side) or other.is_air or other.is_naval != unit.is_naval or other._deployed:
			continue
		if _friendly_pair_policy(unit,other): continue
		if other.has_move_order or other._local_traffic.yield_target.is_finite() or other.velocity.length_squared() > 64.0:
			continue
		var clearance: float = unit.radius + other.radius + 8.0
		var point: Vector2 = other.global_position
		var closest := Geometry2D.get_closest_point_to_segment(point, unit.global_position, waypoint)
		if closest.distance_squared_to(point) <= clearance * clearance: blocked = true
		blockers.append({"position":point, "radius":clearance})
	if blocked:
		blockers.append_array(neutrals)
		return blockers
	return neutrals

func request_yield(requester: Unit, other: Unit, forward: Vector2) -> bool:
	if friendly_unit_pair(requester,other): return false
	return _request_yield_after_pair_check(requester, other, forward)

func _request_yield_after_pair_check(requester: Unit, other: Unit, forward: Vector2) -> bool:
	var _call_log_scope = _COUNTERS.enter(72) if _COUNTERS.owner != 0 else null
	BridgeTraffic.record(requester,"yield_requested",other)
	if other.has_move_order or (other.hold_position and not mobile_ai_guard(other)) or other._deployed or other.is_harvester or other.repairing \
			or other.is_air or other.is_naval or other.attack_target != null or other._stun_timer > 0.0:
		BridgeTraffic.record(requester,"yield_rejected_busy",other)
		return false
	var traffic = other._local_traffic
	if traffic.yield_target != Vector2.INF:
		BridgeTraffic.record(requester,"yield_reused",other)
		return true
	if traffic.yield_left > 0.0:
		BridgeTraffic.record(requester,"yield_rejected_cooldown",other)
		return false
	var right := Vector2(-forward.y, forward.x)
	# Step away from the travel line, preferring the already nearer side.
	if (other.global_position - requester.global_position).dot(right) < 0.0:
		right = -right
	var world = other._navigation_world()
	var deck := Rect2()
	if world != null and world.path_service != null and world.path_service.has_any_decks():
		deck = world.path_service.bridge_at(other.global_position, other.radius)
	var directions := [right, -right]
	if deck.has_area():
		var axis := Vector2.RIGHT if deck.size.x > deck.size.y else Vector2.DOWN
		if axis.dot(forward)<0.0: axis=-axis
		# A parked hull cannot sidestep into the river. Advance along the deck
		# instead, retaining its original stop/guard policy and all collision checks.
		directions.push_front(axis)
	elif BattleRequest.is_ai_house(other.side):
		# At a crowded bridge mouth both side sweeps can be occupied even when
		# the road ahead is clear. Try a local forward step only after both sides;
		# retain the same body, shore, path and maximum-displacement checks.
		directions.append(forward)
	for lateral: Vector2 in directions:
		if _COUNTERS.owner != 0: _COUNTERS.iterations(72,1)
		var step_length: float = requester.radius + other.radius + 24.0
		if absf(lateral.dot(forward)) < 0.6 and world != null and world.uses_ground_passages(requester) and world.uses_ground_passages(other):
			# Clear the moving hull plus separation (4) and stopping tolerance (6).
			var already_clear: float = (other.global_position - requester.global_position).dot(lateral)
			step_length = maxf(0.0, requester.radius + other.radius + 11.0 - already_clear)
		var offset := lateral * step_length
		var goal: Vector2 = other.global_position + offset
		var anchor: Vector2 = other.global_position if traffic.yield_origin == Vector2.INF else traffic.yield_origin
		var max_yield := maxf(deck.size.x,deck.size.y)+128.0 if deck.has_area() else 64.0
		if anchor.distance_to(goal) > max_yield:
			BridgeTraffic.record(requester,"yield_rejected_leash",other)
			continue
		if not other._domain_ok(goal):
			BridgeTraffic.record(requester,"yield_rejected_terrain",other)
			continue
		if other.test_move(other.global_transform, offset):
			BridgeTraffic.record(requester,"yield_rejected_collision",other)
			continue
		if world != null and world.path_service != null:
			var service = world.path_service
			if not service.line_walkable(other.global_position, goal, service.cost):
				if not world.uses_ground_passages(other) or not service.passages.clear(service,other.global_position,goal,other.radius+1.0,[]):
					BridgeTraffic.record(requester,"yield_rejected_path",other)
					continue
		traffic.yield_origin = anchor
		traffic.yield_target = goal
		traffic.yield_left = 3.0
		if not deck.has_area() and lateral == forward: BridgeTraffic.record(requester,"yield_forward",other)
		BridgeTraffic.record(requester,"yield_new",other)
		return true
	BridgeTraffic.record(requester,"yield_rejected_space",other)
	return false

static func mobile_ai_guard(unit: Unit) -> bool:
	# Computer guard is an assignment, not a player's explicit hold command.
	# Keep its role/stance after a short collision-checked yield.
	return BattleRequest.is_ai_house(unit.side) and unit.special.get("ai_campaign_role")=="guard" and not unit.special.has("action")

func can_settle(unit: Unit, distance_limit := 40.0) -> bool:
	# A finished friend may have yielded into the exact slot. Accept a free
	# nearby landing within one grid cell instead of circling that occupied slot.
	if unit.is_air or unit.is_naval or unit.is_harvester:
		return false
	var pos := unit.global_position
	var mt := unit.move_target
	if pos.distance_squared_to(mt) > distance_limit * distance_limit:
		return false
	shape.radius = maxf(100.0, distance_limit + unit.radius + 4.0)
	query.shape = shape
	query.transform = Transform2D(0.0, pos)
	query.collision_mask = 1
	query.exclude = [unit.get_rid()]
	var occupied := false
	var world = unit._combat_world if unit._combat_world != null else unit._navigation_world()
	var has_decks: bool = world != null and world.path_service != null and world.path_service.has_any_decks()
	if BattleRequest._team_by_slot_count != BattleRequest.house_teams.size(): BattleRequest.sync_team_slots()
	var tbs := BattleRequest._team_by_slot
	var tbs_len := tbs.size()
	var u_slot := unit._side_slot
	var u_team := tbs[u_slot] if u_slot < tbs_len else -1
	var u_rad := unit.radius
	for hit in unit.get_world_2d().direct_space_state.intersect_shape(query, 256):
		var other = hit.collider
		if not is_instance_valid(other): continue
		var o_is_u := other is Unit
		if (not o_is_u and not other.has_method("order_move")) or other.hp <= 0 or other.embarked_in != null:
			continue
		if o_is_u:
			var ou: Unit = other
			var o_slot := ou._side_slot
			var same_team := o_slot == u_slot or (u_team >= 0 and o_slot < tbs_len and tbs[o_slot] == u_team)
			if same_team and _friendly_pair_policy(unit, ou): continue
			if ou.is_naval and has_decks and world.path_service.near_deck(pos, u_rad): continue
			var clearance: float = u_rad + ou.radius
			var op := ou.global_position
			var c_min := clearance - 0.1
			if pos.distance_squared_to(op) < c_min * c_min:
				return false
			if same_team and not ou.has_move_order and ou._local_traffic.yield_target == Vector2.INF:
				var c_max := clearance + 4.0
				if mt.distance_squared_to(op) < c_max * c_max:
					occupied = true
		else:
			if other.is_naval and has_decks and world.path_service.near_deck(pos, u_rad): continue
			var clearance: float = u_rad + other.radius
			if pos.distance_to(other.global_position) < clearance - 0.1:
				return false
			if BattleRequest.friendly(other.side, unit.side) and not other.has_move_order and other._local_traffic.yield_target == Vector2.INF \
					and mt.distance_to(other.global_position) < clearance + 4.0:
				occupied = true
	return occupied
