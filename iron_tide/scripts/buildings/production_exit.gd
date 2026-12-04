class_name ProductionExit
extends RefCounted
## Measured ports on the shipped SHP canvases, not building-node origins.
## rules.ini ExitCoord distinguishes the barracks and vehicle factory routes;
## these raster anchors adapt those routes to our bottom-anchored Godot sprites.
const PORTS := {
	"NEUTRALSTUDIO": {"size":Vector2(250,148),"pixel":Vector2(107,109),"out":Vector2(-1,0.5)},
	"GAWEAP": {"size": Vector2(266, 224), "door": Vector2(204, 189), "pixel": Vector2(224, 199), "out": Vector2(1, 0.5), "roof": Vector2(155, 145)},
	"NAWEAP": {"size": Vector2(282, 224), "door": Vector2(206, 189), "pixel": Vector2(234, 203), "out": Vector2(1, 0.5), "roof": Vector2(166, 134)},
	"YAWEAP": {"size": Vector2(272, 242), "door": Vector2(190, 193), "pixel": Vector2(212, 204), "out": Vector2(1, 0.5), "roof": Vector2(148, 164)},
	"GAPILE": {"size": Vector2(250, 148), "pixel": Vector2(137, 130), "out": Vector2(-1, 0.5)},
}
const Airport = preload("res://scripts/buildings/airport_dock.gd")
const ROLLOUT_MAX_SECONDS := 4.0
const DOOR_FREE := 0
const DOOR_ROLLING := 1
const DOOR_BLOCKED := 2
const FALLBACK_EXTRAS: Array[float] = [26.0, 58.0, 94.0, 134.0, 178.0, 224.0]
static var _offsets: Array[Vector2] = []
static var _fallback_dirs: PackedVector2Array = PackedVector2Array()

static func is_cnc4_crawler(building) -> bool:
	return building != null and str(building.building_id) in ["C4GDI_CRAWLER", "C4GDI_CRAWLER_DEF", "C4GDI_CRAWLER_SUP"]

static func supported(building) -> bool:
	return building.is_refinery() or is_cnc4_crawler(building) or building.building_id in ["GAYARD", "NAYARD", "YAYARD"] or \
		(PORTS.has(building.building_id) and RA2Art.frame_size(building._ra2) == PORTS[building.building_id].size)

static func has_door_overlay(building) -> bool:
	return building != null and PORTS.has(building.building_id) and PORTS[building.building_id].has("door")

static func _has_door_port(building) -> bool:
	return has_door_overlay(building) or is_cnc4_crawler(building)

static func has_door_rollout(building, data: Dictionary) -> bool:
	if not supported(building) or not _has_door_port(building): return false
	var tags: Array = data.get("tags", [])
	return not tags.has("air") and not tags.has("naval") and str(data.get("role", "")) != "naval"

static func door_origin(building) -> Vector2:
	if is_cnc4_crawler(building):
		return building.global_position + direction(building) * 18.0
	var port: Dictionary = PORTS.get(building.building_id, {})
	if port.has("door"): return art_point(building, port.door)
	return building.depth_anchor()

static func ramp_exit(building, data: Dictionary) -> Vector2:
	var radius := maxf(1.0, float(data.get("radius", 8.0)))
	var d := direction(building)
	var p := door_origin(building)
	for step in 120:
		if not near_footprint(building, p, radius + 2.0): return p
		p += d * 2.0
	return Vector2.INF

static func _door_status(building) -> int:
	if not is_instance_valid(building) or building.battle == null or not _has_door_port(building):
		return DOOR_FREE
	var door := door_origin(building)
	var candidates: Array = building.battle.units
	if building.battle is Battle and building.battle.units.size() >= 96:
		candidates = building.battle.neighborhood.nearby(door, 140.0)
	var external_blocked := false
	for u in candidates:
		if not is_instance_valid(u) or not u is Unit or u.is_queued_for_deletion() or u.hp <= 0.0 or u.is_air:
			continue
		var is_rolling: bool = u.special.get("production_exit_factory") == building and str(u.special.get("production_exit_stage", "")) == "ramp"
		var at_door: bool = u.global_position.distance_squared_to(door) < pow(u.radius + 20.0, 2)
		if is_rolling and (at_door or near_footprint(building, u.global_position, u.radius + 6.0)):
			return DOOR_ROLLING
		if at_door:
			external_blocked = true
	return DOOR_BLOCKED if external_blocked else DOOR_FREE

static func door_busy(building) -> bool:
	return _door_status(building) != DOOR_FREE

static func door_rolling(building) -> bool:
	return _door_status(building) == DOOR_ROLLING

const LAND_EXITS := ["GAPILE", "NAHAND", "YABRCK", "R3S_BARR", "R3S_FACT"]
const SEA_EXITS := ["GAYARD", "NAYARD", "YAYARD", "R3S_NAV"]

static func departure_busy(building) -> bool:
	if not LAND_EXITS.has(building.building_id) and not SEA_EXITS.has(building.building_id): return false
	for other in building.battle.units:
		if not is_instance_valid(other) or other.hp <= 0 or other.is_queued_for_deletion(): continue
		if other.special.get("production_exit_factory") == building and other.special.get("production_exit_stage") == "ramp":
			if in_departure_lane(other, building): return true
	return false

# A transported or repositioned actor must not reserve the port or return to it.
static func in_departure_lane(unit, building) -> bool:
	var end: Vector2 = unit.special.production_exit_point
	var closest := Geometry2D.get_closest_point_to_segment(unit.position, building.position, end)
	return unit.position.distance_to(closest) <= building.footprint_radius() + unit.radius

# Retain the existing legal spawn point as the end of the departure.
static func departure_start(building, uid: String, end: Vector2) -> Vector2:
	if not end.is_finite(): return Vector2.INF
	var yard := SEA_EXITS.has(building.building_id)
	if not yard and not LAND_EXITS.has(building.building_id): return Vector2.INF
	var data := GameData.get_unit(uid)
	if data.get("tags", []).has("air"): return Vector2.INF
	var radius := float(data.get("radius", 8.0))
	var center: Vector2 = building.global_position
	var facing := center.direction_to(end)
	if building.building_id in ["R3S_FACT", "R3S_BARR"]:
		facing = building.cnc4_exit_dir()
	var start := center + facing * maxf(0.0, building.footprint_clearance(facing) - 32.0)
	var is_ra3_se_pile: bool = building.building_id == "GAPILE" and is_instance_valid(building.battle) and building.battle.has_method("map_layout") and str(building.battle.map_layout()).begins_with("ra3_")
	if building.building_id == "GAPILE" and supported(building) and not is_ra3_se_pile:
		start = art_point(building, PORTS.GAPILE.pixel)
	if yard:
		# Back up only through continuous water, stopping before the pier.
		start = end
		for step in range(4, 85, 4):
			var probe := end - facing * step
			if near_footprint(building, probe, radius + 2.0): break
			if not building.battle.in_water_world(probe): break
			var wet := true
			for offset in building.EXIT_RING_DIRS:
				if not building.battle.in_water_world(probe + offset * radius):
					wet = false
					break
			if not wet: break
			start = probe
	var nav = building.battle.path_service
	var bounds := Placement.aabb(building.footprint_poly(), center)
	if _segment_hits_other_shape(nav, center, bounds, start, end, radius): return Vector2.INF
	if not yard and nav != null and not nav.line_walkable(start, end, nav.passages.terrain): return Vector2.INF
	var steps := ceili(start.distance_to(end) / 6.0)
	for i in steps:
		if not building._exit_units_clear(start.lerp(end, float(i) / steps), radius, false):
			return Vector2.INF
	return start if steps > 0 else Vector2.INF

static func start_rollout(building, unit, exit_pos: Vector2, start := Vector2.INF) -> void:
	if unit == null or not is_instance_valid(unit) or not exit_pos.is_finite(): return
	var ramp := exit_pos
	var d := direction(building)
	if start.is_finite():
		d = start.direction_to(exit_pos)
	else:
		if not has_door_rollout(building, unit.data): return
		start = door_origin(building)
		ramp = ramp_exit(building, unit.data)
		if not ramp.is_finite(): ramp = exit_pos
	unit.global_position = start
	unit.reset_physics_interpolation()
	unit.hull_angle = d.angle()
	unit.turret_angle = unit.hull_angle
	unit._hull_prev = unit.hull_angle
	unit._turret_prev = unit.turret_angle
	unit.aim_dir = d
	unit.special["production_exit_factory"] = building
	unit.special["production_exit_stage"] = "ramp"
	unit.special["production_exit_ramp"] = ramp
	unit.special["production_exit_point"] = exit_pos
	unit.special["production_exit_timer"] = 0.0

static func clear_rollout(unit) -> void:
	var s: Dictionary = unit.special
	s.erase("production_exit_factory")
	s.erase("production_exit_stage")
	s.erase("production_exit_ramp")
	s.erase("production_exit_point")
	s.erase("production_exit_timer")

static func _step_rollout(unit, factory, target: Vector2, delta: float, lock_heading := false) -> bool:
	var offset: Vector2 = target - unit.position
	if offset.length() <= 2.0:
		unit.velocity = Vector2.ZERO
		return true
	if lock_heading and is_instance_valid(factory):
		var d: Vector2 = offset.normalized() if factory.building_id in LAND_EXITS or factory.building_id in SEA_EXITS else direction(factory)
		unit.hull_angle = d.angle()
		unit.turret_angle = unit.hull_angle
		unit.aim_dir = d
	else:
		unit._face(target)
	var motion := offset.limit_length(maxf(40.0, unit.move_speed) * delta)
	unit.velocity = motion / maxf(delta, 0.001)
	if is_instance_valid(factory): unit.add_collision_exception_with(factory)
	var collision = unit.move_and_collide(motion)
	if collision != null:
		var slide: Vector2 = collision.get_remainder().slide(collision.get_normal())
		if slide.length_squared() > 0.01: unit.move_and_collide(slide)
	if is_instance_valid(factory): unit.remove_collision_exception_with(factory)
	unit._limit_turn(delta)
	unit.queue_redraw()
	return unit.position.distance_to(target) <= 3.0

static func _finish_rollout(unit) -> void:
	clear_rollout(unit)
	unit._clear_field()
	if unit.has_move_order:
		if unit.ai_path_allowed(): unit.set_agent_path(unit._path_for(unit.move_target))
		else: unit.special.ai_route_goal = unit.move_target

static func tick_rollout(unit, delta: float) -> bool:
	var s: Dictionary = unit.special
	if not s.has("production_exit_point"): return false
	var factory = s.get("production_exit_factory")
	var timer := float(s.get("production_exit_timer", 0.0)) + delta
	s["production_exit_timer"] = timer
	if not is_instance_valid(factory) or factory.is_dead() or timer >= ROLLOUT_MAX_SECONDS:
		_finish_rollout(unit)
		return false
	if (factory.building_id in LAND_EXITS or factory.building_id in SEA_EXITS) and not in_departure_lane(unit, factory):
		_finish_rollout(unit)
		return false
	var stage: String = str(s.get("production_exit_stage", "clear"))
	var exit_point: Vector2 = s.get("production_exit_point", unit.position)
	if stage == "ramp":
		# Keep the bay door open while the vehicle is still emerging through the doorway.
		factory._exit_anim_left = maxf(factory._exit_anim_left, factory.EXIT_DOOR_HOLD + factory._door_open_seconds())
		if factory.building_id in ["R3S_FACT", "R3S_BARR", "R3S_NAV"] and factory._cnc4_model != null:
			factory._cnc4_model.trigger_door_open(true)
		elif is_cnc4_crawler(factory) and factory._cnc4_model != null:
			factory._cnc4_model.hold_door_open(0.35)
		var ramp: Vector2 = s.get("production_exit_ramp", exit_point)
		var d: Vector2 = unit.position.direction_to(ramp) if factory.building_id in LAND_EXITS or factory.building_id in SEA_EXITS else direction(factory)
		var passed: bool = (unit.position - ramp).dot(d) >= -2.0 and not near_footprint(factory, unit.position, unit.radius + 1.0)
		if passed or _step_rollout(unit, factory, ramp, delta, true):
			s["production_exit_stage"] = "clear"
		return true
	var clear_of_factory: bool = not near_footprint(factory, unit.position, unit.radius + 2.0)
	var nav_open: bool = factory.battle == null or factory.battle.path_service == null or not factory.battle.path_service.is_blocked(unit.position, unit.is_naval)
	if clear_of_factory and nav_open and unit.position.distance_to(exit_point) <= maxf(14.0, unit.radius):
		_finish_rollout(unit)
		return false
	if _step_rollout(unit, factory, exit_point, delta, false):
		_finish_rollout(unit)
		return false
	return true

static func direction(building) -> Vector2:
	if building.is_refinery(): return building.dock_outward()
	if is_cnc4_crawler(building): return building.cnc4_exit_dir()
	var vector: Vector2 = PORTS.get(building.building_id, {}).get("out", Vector2(0, 1))
	return building.art_to_ground(vector).normalized()

static func art_point(building, pixel: Vector2) -> Vector2:
	var anchor := RA2Art.anchor(building._ra2, [building._body_damage_frame()])
	var base: Vector2 = -anchor * building.RA2_SPRITE_SCALE + Vector2(0, building.radius * 0.35)
	return building.global_position + building.art_to_ground(base + pixel * building.RA2_SPRITE_SCALE)

static func near_footprint(building, point: Vector2, margin: float) -> bool:
	var local: Vector2 = point - building.global_position
	var poly: PackedVector2Array = building.footprint_poly()
	if Geometry2D.is_point_in_polygon(local, poly): return true
	for i in poly.size():
		if local.distance_to(Geometry2D.get_closest_point_to_segment(local, poly[i], poly[(i + 1) % poly.size()])) < margin: return true
	return false

static func origin(building, data: Dictionary) -> Vector2:
	var radius := maxf(1.0, float(data.get("radius", 8.0)))
	var port: Dictionary = PORTS.get(building.building_id, {})
	if data.get("tags", []).has("air"):
		if is_cnc4_crawler(building):
			return building.global_position + direction(building) * 24.0
		# Aircraft built by the vehicle factory emerge over its roof hatch.
		if port.has("roof"):
			var art := RA2Art.art(str(data.get("id", "")))
			var facings := int(art.get("facings", 32))
			var frame := posmod(RA2Art.facing_index(direction(building).angle(), facings) + int(art.get("facing_offset", 0)), facings)
			var frames: Array = range(facings * int(art.get("poses", 1)))
			var center := RA2Art.visible_unit_center(Vector2.ZERO, art, radius, frames, frame, 0.0, Unit.RA2_SPRITE_SCALE)
			return art_point(building, port.roof) - center
	var d := direction(building)
	var p: Vector2 = door_origin(building) if is_cnc4_crawler(building) else (art_point(building, port.pixel) if port.has("pixel") else building.depth_anchor())
	if building.is_refinery(): p = building.refinery_dock_point(radius)
	# PathService currently stamps the producer's AABB into 40-unit cells.
	# Clear that navigation envelope as well as the visible polygon; otherwise
	# an apparently open doorway can still lie inside the producer's blocked cell.
	var navigation: Rect2 = building.footprint_rect().grow(radius + building.battle.path_service.cell + 4.0)
	# Clear only this producer's footprint. Never search through a neighbour or
	# around to the rear when the actual exit is occupied.
	for step in 180:
		if not navigation.has_point(p - building.global_position) and not near_footprint(building, p, radius + 4.0): return p
		p += d * 2.0
	return Vector2.INF

const WATER_BERTH_ANGLES: Array[float] = [
	0.0, 1.0 * TAU / 16.0, -1.0 * TAU / 16.0, 2.0 * TAU / 16.0, -2.0 * TAU / 16.0,
	3.0 * TAU / 16.0, -3.0 * TAU / 16.0, 4.0 * TAU / 16.0, -4.0 * TAU / 16.0,
	5.0 * TAU / 16.0, -5.0 * TAU / 16.0, 6.0 * TAU / 16.0, -6.0 * TAU / 16.0,
	7.0 * TAU / 16.0, -7.0 * TAU / 16.0, 8.0 * TAU / 16.0,
]

static func _fallback_directions() -> PackedVector2Array:
	if not _fallback_dirs.is_empty():
		return _fallback_dirs
	var dirs := PackedVector2Array()
	dirs.resize(24)
	for i in 24:
		dirs[i] = Vector2.DOWN.rotated(TAU * float(i) / 24.0)
	_fallback_dirs = dirs
	return _fallback_dirs

static func _exit_cache(building) -> Dictionary:
	var world = building.battle
	var ps = world.path_service if world != null else null
	var epoch: int = ps.epoch if ps != null else -1
	var water_count: int = ps.water_rects.size() if ps != null else 0
	var bpos: Vector2 = building.global_position
	var facing: int = building.cnc4_facing if is_cnc4_crawler(building) else -1
	var cache = building.get_meta("_prod_exit_cache") if building.has_meta("_prod_exit_cache") else null
	if cache == null or cache.epoch != epoch or cache.water_count != water_count or cache.pos != bpos or int(cache.get("facing", -2)) != facing:
		cache = {"epoch": epoch, "water_count": water_count, "pos": bpos, "facing": facing, "points": {}, "points_witness": {}, "fallback_rings": {}, "fallback_witness": {}}
		building.set_meta("_prod_exit_cache", cache)
	return cache

static func _segment_hits_other_shape(nav, own_pos: Vector2, own_bounds: Rect2, a: Vector2, b: Vector2, clearance: float) -> bool:
	if nav == null or nav.passages == null:
		return false
	var seg_rect := Rect2(a, b - a).abs().grow(clearance)
	var clear_sq := clearance * clearance
	for shape in nav.passages.shapes:
		if not seg_rect.intersects(shape.bounds, true):
			continue
		if shape.position == own_pos and shape.bounds == own_bounds:
			continue
		var poly: PackedVector2Array = shape.poly
		var at: Vector2 = shape.position
		if poly.is_empty():
			if at.distance_to(Geometry2D.get_closest_point_to_segment(at, a, b)) <= clearance + float(shape.radius):
				return true
		else:
			if Placement.point_in_poly(poly, a - at) or Placement.point_in_poly(poly, b - at):
				return true
			for i in poly.size():
				var pair := Geometry2D.get_closest_points_between_segments(a, b, at + poly[i], at + poly[(i + 1) % poly.size()])
				if pair[0].distance_squared_to(pair[1]) <= clear_sq:
					return true
	return false

static func _static_exit_points(building, uid: String, data: Dictionary, naval: bool, air: bool, radius: float) -> PackedVector2Array:
	var world = building.battle
	var cache := _exit_cache(building)
	var pts_map: Dictionary = cache.points
	var witness_map: Dictionary = cache.points_witness
	if pts_map.has(uid):
		var cached: PackedVector2Array = pts_map[uid]
		if not cached.is_empty():
			return cached
		var witness: Vector2 = witness_map.get(uid, Vector2.INF)
		if witness == Vector2.INF:
			return cached
		var ps_chk = world.path_service if world != null else null
		if not air and ps_chk != null and (ps_chk.is_blocked(witness, naval) or (naval and not world.in_water_world(witness))):
			return cached
	var pts := PackedVector2Array()
	var p := origin(building, data)
	var witness_pt := Vector2.INF
	if p != Vector2.INF:
		var d := direction(building)
		var ortho := d.orthogonal()
		var check_door_lane := has_door_rollout(building, data)
		var nav = world.path_service if world != null else null
		var door_lane_ok := true
		var ramp := Vector2.INF
		var own_pos: Vector2 = building.global_position
		var own_bounds := Rect2()
		if check_door_lane:
			var door := door_origin(building)
			ramp = ramp_exit(building, data)
			own_bounds = Placement.aabb(building.footprint_poly(), own_pos)
			var map_sz: float = world.map_size if world != null else 0.0
			if not ramp.is_finite() or ramp.x < radius or ramp.y < radius or ramp.x >= map_sz - radius or ramp.y >= map_sz - radius:
				door_lane_ok = false
			elif nav != null:
				if not nav.line_walkable(ramp, ramp, nav.passages.terrain):
					door_lane_ok = false
				elif _segment_hits_other_shape(nav, own_pos, own_bounds, door, ramp, maxf(4.0, radius * 0.7)):
					door_lane_ok = false
		if door_lane_ok:
			for offset in offsets():
				var candidate: Vector2 = p + d * offset.x + ortho * offset.y
				if not building._exit_terrain_ok(candidate, radius, naval, air):
					if witness_pt == Vector2.INF:
						witness_pt = candidate
					continue
				if check_door_lane and nav != null:
					if not nav.line_walkable(ramp, candidate, nav.passages.terrain):
						continue
					if _segment_hits_other_shape(nav, own_pos, own_bounds, ramp, candidate, maxf(4.0, radius * 0.85)):
						continue
				pts.append(candidate)
		if naval and building.data.get("water_bound", false):
			var center: Vector2 = building.depth_anchor()
			var ps = world.path_service
			var pos_local: Vector2 = building.position
			var envelope: Rect2 = building.footprint_rect().grow(radius + ps.cell + 4.0)
			for index in 16:
				var dir := d.rotated(WATER_BERTH_ANGLES[index])
				var step_vec := dir * 10.0
				var probe := center
				for step in 32:
					probe += step_vec
					if not world.in_water_world(probe): break
					if envelope.has_point(probe - pos_local): continue
					if building._exit_terrain_ok(probe, radius, true, false):
						pts.append(probe)
					elif witness_pt == Vector2.INF:
						witness_pt = probe
					break
	pts_map[uid] = pts
	witness_map[uid] = witness_pt if pts.is_empty() else Vector2.INF
	return pts

static func _static_fallback_rings(building, uid: String, radius: float) -> Array:
	var cache := _exit_cache(building)
	var rings_map: Dictionary = cache.fallback_rings
	var witness_map: Dictionary = cache.fallback_witness
	if rings_map.has(uid):
		var cached: Array = rings_map[uid]
		if not cached.is_empty():
			return cached
		var witness: Vector2 = witness_map.get(uid, Vector2.INF)
		var world_chk = building.battle
		var ps_chk = world_chk.path_service if world_chk != null else null
		if witness == Vector2.INF or (ps_chk != null and ps_chk.is_blocked(witness, false)):
			return cached
	var rings: Array = []
	var witness_pt := Vector2.INF
	var dirs := _fallback_directions()
	var origin_pos: Vector2 = building.global_position
	var clearances := PackedFloat64Array()
	clearances.resize(dirs.size())
	for i in dirs.size():
		clearances[i] = building.footprint_clearance(dirs[i])
	for extra in FALLBACK_EXTRAS:
		var ring := PackedVector2Array()
		for i in dirs.size():
			var candidate := origin_pos + dirs[i] * (clearances[i] + extra + radius)
			if near_footprint(building, candidate, radius + 4.0):
				continue
			if building._exit_terrain_ok(candidate, radius, false, false):
				ring.append(candidate)
			elif witness_pt == Vector2.INF:
				witness_pt = candidate
		if not ring.is_empty():
			rings.append(ring)
	rings_map[uid] = rings
	witness_map[uid] = witness_pt if rings.is_empty() else Vector2.INF
	return rings

static func _pick_random_fallback(building, uid: String, radius: float) -> Vector2:
	var rings := _static_fallback_rings(building, uid, radius)
	var world = building.battle
	var ps = world.path_service if world != null else null
	var pool: Array[Vector2] = []
	var collected_rings := 0
	for ring_any in rings:
		var ring: PackedVector2Array = ring_any
		var found_in_ring := false
		for candidate in ring:
			if ps != null and ps.is_blocked(candidate, false):
				continue
			if building._exit_units_clear(candidate, radius, false):
				pool.append(candidate)
				found_in_ring = true
		if found_in_ring:
			collected_rings += 1
			if pool.size() >= 4 or collected_rings >= 2:
				break
	if pool.is_empty():
		return Vector2.INF
	return pool[randi() % pool.size()]

# SovietRefinery.xml / QueueProductionExitUpdate.UnitCreatePoint, in the same
# model space as DockEnd. The navigation grid blocks the platform itself.
static func miner_create_point(building) -> Vector2:
	return building.global_position + building.dock_outward() * (37.5 * 1.5 * building.data.cnc4_scale)

static func resolve(building, uid: String) -> Dictionary:
	var data := GameData.get_unit(uid)
	if Airport.can_produce(building, uid):
		return {"point": Airport.production_point(building, uid), "rollout": false, "wait_door": false}
	var naval: bool = data.get("tags", []).has("naval") or data.get("role", "") == "naval"
	var air: bool = data.get("tags", []).has("air")
	var radius := float(data.get("radius", 8.0))
	if uid == "R3S_MINER" and building.building_id == "R3S_REF" and building.battle.map_layout().begins_with("ra3_"):
		var birth := miner_create_point(building)
		if not building._exit_units_clear(birth, radius, false): birth = Vector2.INF
		return {"point": birth, "rollout": false, "wait_door": false}
	var can_rollout := has_door_rollout(building, data)
	var world = building.battle
	var ps = world.path_service if world != null else null
	var door_state := _door_status(building) if can_rollout else DOOR_FREE
	if door_state != DOOR_BLOCKED:
		var pts := _static_exit_points(building, uid, data, naval, air, radius)
		for candidate in pts:
			if not air and ps != null and ps.is_blocked(candidate, naval):
				continue
			if building._exit_units_clear(candidate, radius, air):
				return {"point": candidate, "rollout": can_rollout, "wait_door": door_state == DOOR_ROLLING}
	if can_rollout:
		var fallback := _pick_random_fallback(building, uid, radius)
		if fallback != Vector2.INF:
			return {"point": fallback, "rollout": false, "wait_door": false}
	return {"point": Vector2.INF, "rollout": false, "wait_door": false}

static func point(building, uid: String) -> Vector2:
	return resolve(building, uid).point

static func water_berth(building, radius: float, preferred: Vector2, for_repair := false) -> Vector2:
	var center: Vector2 = building.depth_anchor()
	var world = building.battle
	var ps = world.path_service
	var bpos: Vector2 = building.position
	var envelope: Rect2 = building.footprint_rect().grow(radius + ps.cell + 4.0)
	for index in 16:
		var dir := preferred.rotated(WATER_BERTH_ANGLES[index])
		var step_vec := dir * 10.0
		var probe := center
		for step in 32:
			probe += step_vec
			if not world.in_water_world(probe): break
			if envelope.has_point(probe - bpos): continue
			if for_repair:
				if not ps.is_blocked(probe, true): return probe
			elif building._exit_position_clear(probe, radius, true, false):
				return probe
			break
	return Vector2.INF

static func offsets() -> Array[Vector2]:
	if not _offsets.is_empty(): return _offsets
	var result: Array[Vector2] = [Vector2.ZERO]
	for forward in range(0, 161, 40):
		for lateral in range(-160, 161, 40):
			var offset := Vector2(forward, lateral)
			if offset != Vector2.ZERO and offset.length_squared() <= 160.0 * 160.0: result.append(offset)
	result.sort_custom(func(a: Vector2, b: Vector2):
		if a.length_squared() != b.length_squared(): return a.length_squared() < b.length_squared()
		if a.x != b.x: return a.x > b.x
		return a.y < b.y)
	_offsets = result
	return _offsets

static func assembly(building, unit, preferred_dir := Vector2.ZERO) -> Vector2:
	var d := preferred_dir.normalized() if not preferred_dir.is_zero_approx() else direction(building)
	var anchor_pos: Vector2 = unit.special.get("production_exit_point", unit.global_position)
	if preferred_dir.is_zero_approx() and unit.is_naval and building.data.get("water_bound", false):
		d = building.depth_anchor().direction_to(anchor_pos)
	# A default short departure clears the fixed port for the next produced unit.
	# Explicit rallies still win, and this does not affect map/GM spawns.
	for forward in [64.0, 112.0, 160.0]:
		for lateral in [0.0, 40.0, -40.0, 80.0, -80.0]:
			var p: Vector2 = anchor_pos + d * forward + d.orthogonal() * lateral
			if building._exit_position_clear(p, unit.radius, unit.is_naval, unit.is_air): return p
	return Vector2.INF
