extends RefCounted
## Original YR ProtectWithWall AI perimeter builder.
## Uses the normal paid defense queue, faction walls (GAWALL/NAWALL/GAFWLL),
## factory/refinery clearance checks, and safe WallArt-compatible bridging.

const Rules = preload("res://scripts/core/yr_death_rules.gd")
const BaseAccess = preload("res://scripts/world/ai_base_access.gd")
const Economy = preload("res://scripts/world/skirmish_economy.gd")
const Power = preload("res://scripts/world/skirmish_power.gd")
const Tactics = preload("res://scripts/world/skirmish_tactics.gd")

const MIN_DIFFICULTY := 1
const ENEMY_GUARD_RADIUS := 160.0
const CACHE_META := &"ai_wall_builder_cache"

static func wall_id_for_faction(faction: String) -> String:
	match faction:
		"allied": return "GAWALL"
		"soviet": return "NAWALL"
		"yuri": return "GAFWLL"
		_: return ""

static func wall_id(ai) -> String:
	if ai == null or ai.battle == null: return ""
	if ai.enemy_base == "swarm": return ""
	var faction: String = ai.battle.roster_faction(ai.house_id) if ai.battle is Battle else str(ai.enemy_base)
	return wall_id_for_faction(faction)

static func enabled(ai) -> bool:
	if ai == null or ai.battle == null or ai.enemy_base == "swarm": return false
	if ai.difficulty < MIN_DIFFICULTY: return false
	return not wall_id(ai).is_empty()

static func protected_structure(building) -> bool:
	if not is_instance_valid(building) or not building is Building: return false
	return Rules.flag(Rules.type_data(building.building_id), "protectwithwall")

static func priority_rank(building) -> int:
	if building.is_hq: return 2
	var tags = building.data.get("tags", [])
	if tags is Array and (tags as Array).has("superweapon"): return 0
	return 1

## Compute the tightest valid 40px-grid perimeter ring around a building's actual footprint.
static func perimeter_bounds(world, building) -> Rect2i:
	var bounds := Placement.aabb(world.footprint_of(building), building.position)
	var half := WallArt.CELL * 0.5
	var min_x := floori((bounds.position.x - half + 0.01) / WallArt.CELL)
	var max_x := ceili((bounds.end.x + half - 0.01) / WallArt.CELL)
	var min_y := floori((bounds.position.y - half + 0.01) / WallArt.CELL)
	var max_y := ceili((bounds.end.y + half - 0.01) / WallArt.CELL)
	if float(min_x) * WallArt.CELL + half > bounds.position.x + 0.001: min_x -= 1
	if float(max_x) * WallArt.CELL - half < bounds.end.x - 0.001: max_x += 1
	if float(min_y) * WallArt.CELL + half > bounds.position.y + 0.001: min_y -= 1
	if float(max_y) * WallArt.CELL - half < bounds.end.y - 0.001: max_y += 1
	return Rect2i(min_x, min_y, max_x - min_x, max_y - min_y)

static func perimeter_cells(world, building) -> Array[Vector2i]:
	var r := perimeter_bounds(world, building)
	var min_x := r.position.x
	var max_x := r.end.x
	var min_y := r.position.y
	var max_y := r.end.y
	var cells: Array[Vector2i] = []
	for x in range(min_x, max_x + 1):
		cells.append(Vector2i(x, min_y))
		cells.append(Vector2i(x, max_y))
	for y in range(min_y + 1, max_y):
		cells.append(Vector2i(min_x, y))
		cells.append(Vector2i(max_x, y))
	return cells

static func _anchor_cell_set(r: Rect2i) -> Dictionary:
	var min_x := r.position.x
	var max_x := r.end.x
	var min_y := r.position.y
	var max_y := r.end.y
	var anchors := {
		Vector2i(min_x, min_y): true,
		Vector2i(max_x, min_y): true,
		Vector2i(max_x, max_y): true,
		Vector2i(min_x, max_y): true,
	}
	# WallArt.plan bridges spans up to distance 5 (4 inner cells). Subdivide any
	# edge longer than 5 cells so every consecutive anchor pair is within [2, 5].
	var span_x := max_x - min_x
	if span_x > 5:
		var segs_x := ceili(float(span_x) / 5.0)
		for k in range(1, segs_x):
			var mx := min_x + roundi(float(span_x * k) / float(segs_x))
			anchors[Vector2i(mx, min_y)] = true
			anchors[Vector2i(mx, max_y)] = true
	var span_y := max_y - min_y
	if span_y > 5:
		var segs_y := ceili(float(span_y) / 5.0)
		for k in range(1, segs_y):
			var my := min_y + roundi(float(span_y * k) / float(segs_y))
			anchors[Vector2i(min_x, my)] = true
			anchors[Vector2i(max_x, my)] = true
	return anchors

static func enemy_threat_near(world, owner: String, point: Vector2, radius := ENEMY_GUARD_RADIUS) -> bool:
	var r2 := radius * radius
	var nearby: Array = world.neighborhood.nearby(point, radius, true) if world.units.size() >= 96 else world.units
	for unit in nearby:
		if not is_instance_valid(unit) or not unit is Unit or not world.actor_alive(unit): continue
		if unit.is_air or unit.embarked_in != null or BattleRequest.friendly(owner, unit.side): continue
		if not BattleRequest.is_house(unit.side) or unit.weapon.is_empty(): continue
		if unit.global_position.distance_squared_to(point) <= r2 and world.actor_visible_to(owner, unit):
			return true
	return false

static func site_check(world, owner: String, wid: String, point: Vector2, check_threat := true) -> String:
	var data := GameData.get_building(wid)
	if data.is_empty(): return "invalid"
	# Keep factory, barracks, and refinery exit lanes strictly open, without calling
	# Routes.placement_ok which rejects closing a perimeter around a ProtectWithWall structure.
	var footprint := Placement.aabb(Building.placement_poly(data), point).grow(2.0)
	for lane in BaseAccess.lanes(world, owner):
		if footprint.intersects(lane.rect, true): return "lane"
	var spot: Dictionary = world.build_spot_ok(point, data, true, owner)
	if not spot.ok:
		return "unit" if str(spot.get("reason", "")) == "与单位重叠" else "blocked"
	var side_bldgs: Array = world._buildings_for_side(owner) if world is Battle else world.buildings
	for building in side_bldgs:
		if not world.actor_alive(building) or building.side != owner or building.is_hq: continue
		if building.buildable.is_empty() and not building.is_refinery(): continue
		var pad: Rect2 = building.footprint_rect()
		pad.position += building.position
		if pad.grow(65.0).has_point(point): return "pad"
	if check_threat and enemy_threat_near(world, owner, point): return "threat"
	return ""

static func site_ok(world, owner: String, wid: String, point: Vector2, check_threat := true) -> bool:
	return site_check(world, owner, wid, point, check_threat).is_empty()

static func prerequisites_met(ai, owned: Array) -> bool:
	if not enabled(ai): return false
	var world = ai.battle
	var owner: String = ai.house_id
	if world.side_power_low(owner): return false
	# Wait until core economy and vehicle production are online so walls never delay opening tech.
	if not owned.has(world.roster_id("GAREFN", owner)) or not owned.has(world.roster_id("GAWEAP", owner)):
		return false
	var wid := wall_id(ai)
	if wid.is_empty(): return false
	if not world.owns_production_yard(wid, owner): return false
	if not world.country_block_reason(wid, owner).is_empty(): return false
	return GameData.ra2_prereq_ok(wid, owned, world.allied_state, owner)

static func reserve_budget(ai) -> float:
	var cost := float(GameData.get_building(wall_id(ai)).get("cost", 100))
	return maxf(Economy.reserve(ai), Power.reserve(ai)) + maxf(200.0, cost * 2.0)

static func can_afford(ai, wid: String) -> bool:
	var cost := float(GameData.get_building(wid).get("cost", 100))
	var available: float = ai.funds - Tactics.committed(ai.battle, ai.house_id)
	return available >= reserve_budget(ai) + cost

static func protected_buildings(world, owner: String) -> Array:
	var targets: Array = []
	var side_bldgs: Array = world._buildings_for_side(owner) if world is Battle else world.buildings
	for b in side_bldgs:
		if not world.actor_alive(b) or b.side != owner or b.under_construction: continue
		if protected_structure(b): targets.append(b)
	targets.sort_custom(func(a, b):
		var pa := priority_rank(a)
		var pb := priority_rank(b)
		if pa != pb: return pa < pb
		return a.get_instance_id() < b.get_instance_id())
	return targets

static func _cache_key(world, owner: String, targets: Array) -> Array:
	var side_count: int = world._buildings_for_side(owner).size() if world is Battle else world.buildings.size()
	var nav_epoch: int = world.path_service.epoch if world.path_service != null else -1
	return [nav_epoch, world.wall_cells.size(), side_count, targets.size()]

static func _can_bridge_from(world, owner: String, wid: String, cell: Vector2i, perimeter_set: Dictionary) -> bool:
	for dir: Vector2 in WallArt.DIRECTIONS:
		var step := Vector2i(int(dir.x), int(dir.y))
		for dist in range(2, 6):
			var endpoint := cell + step * dist
			var other = world.wall_cells.get(endpoint)
			if is_instance_valid(other) and world.actor_alive(other) and other.side == owner and other.building_id == wid and not other.under_construction:
				var clear := true
				var missing := 0
				for inner in range(1, dist):
					var mid := cell + step * inner
					if not perimeter_set.has(mid):
						clear = false
						break
					if is_instance_valid(world.wall_cells.get(mid)):
						continue
					if not site_ok(world, owner, wid, Vector2(mid) * WallArt.CELL, true):
						clear = false
						break
					missing += 1
				if clear and missing > 0:
					return true
				break
	return false

## Pick the next legal perimeter wall placement point for this AI house.
## Prioritizes superweapons -> tech labs -> construction yard, bridgeable anchors ->
## remaining anchors -> edge fillers, and front-facing (toward objective) points first.
static func next_site(ai, wid: String = "") -> Vector2:
	if not enabled(ai): return Vector2.INF
	var world = ai.battle
	var owner: String = ai.house_id
	if wid.is_empty(): wid = wall_id(ai)
	if wid.is_empty(): return Vector2.INF
	var targets := protected_buildings(world, owner)
	if targets.is_empty(): return Vector2.INF
	var cache: Dictionary = world.get_meta(CACHE_META, {})
	var key := _cache_key(world, owner, targets)
	if cache.get("owner_" + owner) == key:
		return Vector2.INF
	var objective: Vector2 = ai.objective()
	var any_transient_block := false
	for building in targets:
		var r := perimeter_bounds(world, building)
		var anchors := _anchor_cell_set(r)
		var ring_cells := perimeter_cells(world, building)
		var ring_set := {}
		for c in ring_cells: ring_set[c] = true
		var bridge_pts: Array[Vector2] = []
		var anchor_pts: Array[Vector2] = []
		var edge_pts: Array[Vector2] = []
		for cell in ring_cells:
			var existing = world.wall_cells.get(cell)
			if is_instance_valid(existing) and world.actor_alive(existing): continue
			var pt := Vector2(cell) * WallArt.CELL
			if anchors.has(cell):
				if _can_bridge_from(world, owner, wid, cell, ring_set): bridge_pts.append(pt)
				else: anchor_pts.append(pt)
			else:
				edge_pts.append(pt)
		if objective.is_finite():
			bridge_pts.sort_custom(func(a, b): return a.distance_squared_to(objective) < b.distance_squared_to(objective))
			anchor_pts.sort_custom(func(a, b): return a.distance_squared_to(objective) < b.distance_squared_to(objective))
			edge_pts.sort_custom(func(a, b): return a.distance_squared_to(objective) < b.distance_squared_to(objective))
		for bucket in [bridge_pts, anchor_pts, edge_pts]:
			for pt in bucket:
				var reason := site_check(world, owner, wid, pt, true)
				if reason.is_empty():
					return pt
				if reason in ["unit", "threat"]:
					any_transient_block = true
	# Only cache "complete/blocked" when no cell was merely deferred by a moving unit or threat.
	if not any_transient_block:
		cache["owner_" + owner] = key
		world.set_meta(CACHE_META, cache)
	return Vector2.INF

## Request a perimeter wall through single-AI battle.request_structure().
static func request_wall(ai, owned: Array) -> bool:
	var world = ai.battle
	var owner: String = ai.house_id
	if not prerequisites_met(ai, owned): return false
	if not world.structure_jobs("defense", owner).is_empty() or world.structure_ready_count("defense", owner) > 0:
		return false
	var wid := wall_id(ai)
	if not can_afford(ai, wid): return false
	var site := next_site(ai, wid)
	if not site.is_finite(): return false
	var before: int = world.enemy_struct_queue.size()
	world.request_structure(wid, owner)
	if world.enemy_struct_queue.size() > before:
		ai.ai_state.ai_wall_intent = "perimeter"
		return true
	return false

## Pick a paid wall site for HouseAI's defense queue without reserving funds against army/core builds.
static func house_wall_order(ai, owned: Array) -> Dictionary:
	if not prerequisites_met(ai, owned): return {}
	var wid := wall_id(ai)
	if not can_afford(ai, wid): return {}
	var site := next_site(ai, wid)
	if not site.is_finite(): return {}
	return {"id": wid, "site": site}

static func _all_perimeter_cells(world, owner: String) -> Dictionary:
	var allowed := {}
	for building in protected_buildings(world, owner):
		for cell in perimeter_cells(world, building):
			allowed[cell] = true
	return allowed

## Safely bridge straight-line perimeter segments after placing a wall, using the
## same WallArt.plan geometry and per-segment payment as the player while respecting
## AI factory lanes, threat checks, and budget reserves.
static func bridge_perimeter(ai, placed, append_list = null) -> int:
	if ai == null or not is_instance_valid(placed) or not WallArt.is_wall(placed.data): return 0
	var world = ai.battle
	var owner: String = ai.house_id
	var allowed := _all_perimeter_cells(world, owner)
	if not allowed.has(WallArt.cell_at(placed.position)): return 0
	var wid: String = placed.building_id
	var cost := float(placed.data.get("cost", 100))
	var reserve := reserve_budget(ai)
	var proposed := WallArt.plan(world, wid, owner, placed.position)
	var count := 0
	for point in proposed.points:
		var cell := WallArt.cell_at(point)
		if not allowed.has(cell): continue
		if is_instance_valid(world.wall_cells.get(cell)): continue
		if ai.funds - Tactics.committed(world, owner) < reserve + cost: break
		if not site_ok(world, owner, wid, point, true): continue
		if not world.spend_side(owner, cost): break
		var extra = world._place_building(wid, owner, point, true, true)
		if extra == null:
			world.credit_side(owner, cost, true)
			break
		if append_list is Array:
			append_list.append(extra)
		count += 1
	return count
