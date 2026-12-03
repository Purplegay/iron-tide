extends RefCounted
## Paid expansion, timed difficulty subsidies and emergency miner relief.
const Tactics = preload("res://scripts/world/skirmish_tactics.gd")
const _BuildRange = preload("res://scripts/world/build_range_preview.gd")
const _Ops = preload("res://scripts/world/skirmish_operations.gd")
static var _placement_offsets := PackedVector2Array()

static func _get_placement_offsets() -> PackedVector2Array:
	if _placement_offsets.is_empty():
		var arr := PackedVector2Array()
		for distance: float in [220.0, 320.0, 440.0, 560.0]:
			for direction in 16:
				arr.append(Vector2.RIGHT.rotated(TAU * direction / 16.0) * distance)
		_placement_offsets = arr
	return _placement_offsets

static func refineries(ai) -> Array:
	var out: Array = []
	var world = ai.battle
	var owner: String = ai.house_id
	var bldgs: Array = world._buildings_for_side(owner) if world is Battle else world.buildings
	for entry in bldgs:
		if not is_instance_valid(entry): continue
		var b: Building = entry
		if not b._dead and b.hp > 0.0 and not b.is_queued_for_deletion() and b.side == owner and b.is_refinery():
			out.append(b)
	return out

static func miners(ai, queued := true) -> int:
	var n := 0
	if ai.enemy_base == "yuri": n = refineries(ai).size()
	var owner: String = ai.house_id
	var side_units: Array = ai.battle._units_for_side(owner) if ai.battle is Battle else ai.battle.units
	for entry in side_units:
		if not is_instance_valid(entry): continue
		var u: Unit = entry
		if (u.is_harvester or u.unit_id == "SMIN") and u.side == owner and not u._dead and u.hp > 0.0 and not u.is_queued_for_deletion(): n += 1
	if queued:
		var miner_id: String = ai.battle.roster_id("CMIN", owner)
		var bldgs: Array = ai.battle._buildings_for_side(owner) if ai.battle is Battle else ai.battle.buildings
		for entry in bldgs:
			if not is_instance_valid(entry): continue
			var b: Building = entry
			if b.side == owner and not b._dead and b.hp > 0.0 and not b.is_queued_for_deletion():
				n += b.production.count(miner_id)
				if b.special.get("construction_free_unit", "") == miner_id: n += 1
	return n

static func known_ore(ai) -> Array:
	var world = ai.battle
	var owner: String = ai.house_id
	var nodes: Array = world.get_tree().get_nodes_in_group("resource_nodes")
	var out: Array = []
	var fog = world.fog if world is Battle else null
	if fog != null and fog.explored_cells.has(owner):
		var exp_cells: PackedByteArray = fog.explored_cells[owner]
		var w: int = fog.width
		var inv_cell: float = 1.0 / fog.CELL
		var map_sz: float = world.map_size
		for n in nodes:
			if (n.get_parent() != world and not world.is_ancestor_of(n)) or n.is_empty(): continue
			var p: Vector2 = n.global_position
			if p.x >= 0.0 and p.y >= 0.0 and p.x < map_sz and p.y < map_sz and exp_cells[int(p.y * inv_cell) * w + int(p.x * inv_cell)] != 0:
				out.append(n)
		return out
	for n in nodes:
		if (n.get_parent() == world or world.is_ancestor_of(n)) and not n.is_empty() and world.position_explored_by(owner, n.global_position):
			out.append(n)
	return out

static func desired_miners(ai) -> int:
	if ai.enemy_base == "yuri":
		return 1 if ai.difficulty == 0 else 2
	var slots := refineries(ai).size() * 2
	return mini(2, slots) if ai.difficulty == 0 else slots

static func reserve(ai) -> float:
	return float(GameData.get_unit(ai.battle.roster_id("CMIN", ai.house_id)).get("cost", 1400)) if miners(ai) < desired_miners(ai) else 0.0

static func replace_miners(ai) -> void:
	var count := miners(ai)
	var wanted := desired_miners(ai)
	if count >= wanted: return
	var uid: String = ai.battle.roster_id("CMIN", ai.house_id)
	var cost := float(GameData.get_unit(uid).get("cost", INF))
	var bldgs: Array = ai.battle._buildings_for_side(ai.house_id) if ai.battle is Battle else ai.battle.buildings
	for refinery_pass in [true, false]:
		for entry in bldgs:
			if not is_instance_valid(entry): continue
			var b: Building = entry
			if b._dead or b.hp <= 0.0 or b.is_queued_for_deletion() or b.side != ai.house_id or b.is_refinery() != refinery_pass or not b.production.is_empty(): continue
			if not b.buildable.has(uid): continue
			if ai.funds - Tactics.committed(ai.battle, ai.house_id) - preload("res://scripts/world/skirmish_power.gd").reserve(ai) < cost: return
			if b.enqueue(uid):
				count += 1
				if count >= wanted: return

# Use the native point search for the many candidates in one synchronous decision.
# No graph connections or pathfinding are needed to find the nearest position.
static func _point_cloud(actors: Array) -> AStar2D:
	var points := AStar2D.new()
	points.reserve_space(maxi(1, actors.size()))
	for index in actors.size():
		points.add_point(index, actors[index].global_position)
	return points

static func _nearest_distance(points: AStar2D, position: Vector2) -> float:
	var index := points.get_closest_point(position)
	return INF if index < 0 else position.distance_to(points.get_point_position(index))

static func placement(ai, step_towards_ore := false) -> Vector2:
	var world = ai.battle
	var ore := known_ore(ai)
	if ore.is_empty(): return Vector2.INF
	var owner: String = ai.house_id
	var id: String = world.roster_id("GAPOWR" if step_towards_ore else "GAREFN", owner)
	var data: Dictionary = GameData.get_building(id)
	var limit: String = world.limit_reason(id, owner, true)
	if not limit.is_empty(): return Vector2.INF
	var refs := refineries(ai)
	# Prefer an unexploited patch when placing the second refinery.
	var ref_positions := PackedVector2Array()
	for r in refs: ref_positions.append(r.position)
	var ref_cnt := ref_positions.size()
	var distant: Array = []
	for node in ore:
		var np: Vector2 = node.position
		var far := true
		for ri in range(ref_cnt):
			if ref_positions[ri].distance_squared_to(np) <= 302500.0:
				far = false
				break
		if far: distant.append(node)
	if not distant.is_empty(): ore = distant
	if step_towards_ore and (distant.is_empty() or not _BuildRange.provides_range(data)): return Vector2.INF
	var use_zone_filter := world is Battle
	var map_sz := 0.0
	var lx := 0.0
	var ly := 0.0
	var lw := 0.0
	var lh := 0.0
	var zx0 := PackedFloat32Array()
	var zy0 := PackedFloat32Array()
	var zx1 := PackedFloat32Array()
	var zy1 := PackedFloat32Array()
	var z_cnt := 0
	var z_min_x := INF
	var z_min_y := INF
	var z_max_x := -INF
	var z_max_y := -INF
	if use_zone_filter:
		var w_b: Battle = world
		var local: Rect2 = w_b.cached_placement_aabb(data)
		var zones: Array = w_b.cached_placement_zones(data, owner)
		z_cnt = zones.size()
		if z_cnt == 0: return Vector2.INF
		map_sz = w_b.map_size
		lx = local.position.x
		ly = local.position.y
		lw = local.size.x
		lh = local.size.y
		zx0.resize(z_cnt); zy0.resize(z_cnt); zx1.resize(z_cnt); zy1.resize(z_cnt)
		for zi in range(z_cnt):
			var z: Dictionary = zones[zi]
			var zr: Rect2 = z["rect"]
			var zd: float = float(z["distance"])
			var x0 := zr.position.x - zd
			var y0 := zr.position.y - zd
			var x1 := zr.position.x + zr.size.x + zd
			var y1 := zr.position.y + zr.size.y + zd
			zx0[zi] = x0; zy0[zi] = y0; zx1[zi] = x1; zy1[zi] = y1
			if x0 < z_min_x: z_min_x = x0
			if y0 < z_min_y: z_min_y = y0
			if x1 > z_max_x: z_max_x = x1
			if y1 > z_max_y: z_max_y = y1
	var visible: Array = _Ops.targets(ai)
	var deposits := _point_cloud(ore)
	var enemies := _point_cloud(visible)
	var frontier := INF
	var own_bldgs: Array = world._buildings_for_side(owner) if world is Battle else world.buildings
	if step_towards_ore:
		for entry in own_bldgs:
			if not is_instance_valid(entry): continue
			var building: Building = entry
			if not building._dead and building.hp > 0.0 and not building.is_queued_for_deletion() and building.side == owner:
				frontier = minf(frontier, _nearest_distance(deposits, building.position))
	# Rank cheap candidates first, then run the normal expensive footprint checks.
	var offsets := _get_placement_offsets()
	var off_cnt := offsets.size()
	var cand_pts := PackedVector2Array()
	var cand_keys: Array[Vector3] = []
	var visited := {}
	var has_enemies := enemies.get_point_count() > 0
	var frontier_lim: float = frontier - world.BUILD_GRID
	var max_shift: float = 560.0 + float(world.BUILD_GRID) * 1.5
	var ore_anchor_lim: float = (frontier_lim if step_towards_ore else 900.0) + max_shift
	var enemy_safe_lim: float = 450.0 + max_shift
	for entry in own_bldgs:
		if not is_instance_valid(entry): continue
		var anchor: Building = entry
		if anchor._dead or anchor.hp <= 0.0 or anchor.is_queued_for_deletion() or anchor.side != owner or anchor.under_construction: continue
		var ap := anchor.position
		if _nearest_distance(deposits, ap) > ore_anchor_lim: continue
		var check_enemies := has_enemies and _nearest_distance(enemies, ap) < enemy_safe_lim
		for oi in range(off_cnt):
			var point: Vector2 = world.snap_build_pos(ap + offsets[oi])
			if visited.has(point): continue
			visited[point] = true
			if use_zone_filter:
				var rx0 := lx + point.x
				var ry0 := ly + point.y
				var rx1 := rx0 + lw
				var ry1 := ry0 + lh
				if rx0 < 0.0 or ry0 < 0.0 or rx1 > map_sz or ry1 > map_sz: continue
				if rx1 < z_min_x or rx0 > z_max_x or ry1 < z_min_y or ry0 > z_max_y: continue
				var in_zone := false
				for zi in range(z_cnt):
					if rx1 >= zx0[zi] and rx0 <= zx1[zi] and ry1 >= zy0[zi] and ry0 <= zy1[zi]:
						in_zone = true
						break
				if not in_zone: continue
			if check_enemies and _nearest_distance(enemies, point) < 450.0: continue
			var nearest := _nearest_distance(deposits, point)
			if step_towards_ore:
				if nearest >= frontier_lim: continue
			elif nearest > 900.0: continue
			var crowd := 0.0
			for ri in range(ref_cnt):
				var rd2 := point.distance_squared_to(ref_positions[ri])
				if rd2 < 302500.0: crowd += 550.0 - sqrt(rd2)
			var idx := cand_pts.size()
			cand_pts.append(point)
			cand_keys.append(Vector3(nearest + crowd, float(idx), 0.0))
	cand_keys.sort()
	for k: Vector3 in cand_keys:
		var pt := cand_pts[int(k.y)]
		if Tactics.expansion_site_ok(world, owner, data, pt, limit, use_zone_filter): return pt
	return Vector2.INF

static func expand(ai) -> bool:
	var world = ai.battle
	if refineries(ai).size() >= maxi(2,ai.Retail.quota("refinery",world.owned_building_ids(ai.house_id).size())): return false
	if not world.owned_building_ids(ai.house_id).has(ai.battle.roster_id("GAWEAP", ai.house_id)) or miners(ai, false) < 2: return false
	if ai.funds - Tactics.committed(world,ai.house_id) - reserve(ai) <= 0.0: return false
	var id: String = world.roster_id("GAREFN",ai.house_id)
	var point := Vector2.INF
	if placement(ai) == Vector2.INF:
		point = placement(ai,true)
		if not point.is_finite(): return false
		id = world.roster_id("GAPOWR",ai.house_id)
	var before: int = world.enemy_struct_queue.size()
	world.request_structure(id, ai.house_id)
	if point.is_finite() and world.enemy_struct_queue.size() > before: ai.ai_state.ai_ore_outpost = point
	return world.enemy_struct_queue.size() > before

static func manage(ai) -> void:
	var owner: String = ai.house_id
	var side_units: Array = ai.battle._units_for_side(owner) if ai.battle is Battle else ai.battle.units
	for entry in side_units:
		if not is_instance_valid(entry): continue
		var unit: Unit = entry
		if unit._dead or unit.hp <= 0.0 or unit.is_queued_for_deletion() or unit.side != owner or not unit.is_harvester or unit.special.has("yr_skirmish_team") or unit.embarked_in != null or unit.repairing: continue
		unit.auto_harvest_enabled = true
		if unit.harvest_state in ["idle", ""] and not unit.has_move_order:
			unit.cancel_stance()
			# Existing collector prefers reachable, unclaimed ore and a
			# functioning refinery; never reset an active docking/harvest cycle.
			unit._wait_for_auto_harvest(unit.AUTO_HARVEST_IDLE_SECONDS)

static func subsidy(ai, dt: float) -> void:
	if ai.difficulty < 2 or dt <= 0.0: return
	if ai.difficulty == 2 and ai.battle is Battle and ai.battle.uses_yr_strategy(ai.house_id): return
	var world = ai.battle
	var elapsed := float(ai.ai_state.get("ai_subsidy_elapsed",0.0)) + dt
	var periods := floori(elapsed / 10.0)
	ai.ai_state.ai_subsidy_elapsed = fmod(elapsed,10.0)
	if periods > 0 and world.has_surviving_assets(ai.house_id):
		world.credit_income(ai.house_id,500.0 * periods,true)

static func relief(ai, dt: float) -> void:
	var world = ai.battle
	if ai.difficulty == 0 or ai.enemy_base == "swarm" or world.paused or world.ended or world.get_tree().paused: return
	if ai.difficulty < 3 and world is Battle and world.uses_yr_strategy(ai.house_id): return
	var step := float(ai.ai_state.get("ai_economy_elapsed", 0.0)) + maxf(0.0, dt)
	if step < 1.0:
		ai.ai_state.ai_economy_elapsed = step
		return
	ai.ai_state.ai_economy_elapsed = 0.0
	if miners(ai, false) > 0:
		ai.ai_state.ai_relief_elapsed = 0.0
		return
	var operational := refineries(ai).any(func(b): return b.is_operational())
	if refineries(ai).any(func(b): return b.special.get("construction_free_unit", "") == ai.battle.roster_id("CMIN", ai.house_id)):
		ai.ai_state.ai_relief_elapsed = 0.0
		return
	var cost := float(GameData.get_unit(ai.battle.roster_id("CMIN", ai.house_id)).get("cost", 1400))
	var queued := miners(ai) - miners(ai, false)
	var producer: bool = world.buildings.any(func(b): return world.actor_alive(b) and b.side == ai.house_id and b.is_operational() \
		and ((b.production.is_empty() and b.can_queue(ai.battle.roster_id("CMIN", ai.house_id))) or b.production == [ai.battle.roster_id("CMIN", ai.house_id)]))
	if not operational or not producer or miners(ai, false) > 0 or queued > 1 or ai.funds - Tactics.committed(world,ai.house_id) >= cost or known_ore(ai).is_empty():
		ai.ai_state.ai_relief_elapsed = 0.0
		return
	var elapsed := float(ai.ai_state.get("ai_relief_elapsed", 0.0)) + step
	ai.ai_state.ai_relief_elapsed = elapsed
	if elapsed < 45.0: return
	ai.ai_state.ai_relief_elapsed = 0.0
	var used := float(ai.ai_state.get("ai_relief_total", 0.0))
	var cap := cost * (1 if ai.difficulty == 1 else 2)
	# Finish existing commitments plus one replacement, or the already queued
	# replacement. The per-match cap prevents repeated treasury refills.
	var need := maxf(0.0, Tactics.committed(world,ai.house_id) + (cost if queued == 0 else 0.0) - ai.funds)
	var grant := minf(maxf(0.0, cap - used), need)
	if grant <= 0.0: return
	world.credit_side(ai.house_id, grant)
	ai.ai_state.ai_relief_total = used + grant
