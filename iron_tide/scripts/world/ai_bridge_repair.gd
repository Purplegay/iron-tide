extends RefCounted
const Tactics = preload("res://scripts/world/skirmish_tactics.gd")
const Operations = preload("res://scripts/world/skirmish_operations.gd")
const _REACH_CACHE_META := &"ai_bridge_reach_cache"

static func reachable(world, from: Vector2, hut) -> bool:
	var nav = world.path_service
	var cache: Dictionary = world.get_meta(_REACH_CACHE_META, {})
	if cache.get("epoch", -1) != nav.epoch or cache.get("nav", 0) != nav.get_instance_id():
		cache = {"epoch": nav.epoch, "nav": nav.get_instance_id(), "res": {}}
		world.set_meta(_REACH_CACHE_META, cache)
	var key := "%d:%d:%d" % [hut.get_instance_id(), roundi(from.x * 4.0), roundi(from.y * 4.0)]
	var res_map: Dictionary = cache["res"]
	if res_map.has(key):
		return bool(res_map[key])
	var ans := _compute_reachable(nav, from, hut)
	if res_map.size() >= 256:
		res_map.clear()
	res_map[key] = ans
	return ans

static func _compute_reachable(nav, from: Vector2, hut) -> bool:
	var start:Vector2=nav.nearest_reachable(from,from,false,4)
	if not nav.line_walkable(from,start,nav.passages.terrain):return false
	var edges:Array[Vector2]=[]
	# Test the bank around the hut, not its blocked foundation or the far bank.
	for index in 8:
		var direction := Vector2.from_angle(index * TAU / 8.0)
		var edge: Vector2 = hut.position + direction * (hut.footprint_clearance(direction)+22.0)
		edges.append(edge)
		if nav.same_zone(start,edge): return true
	# Infantry can traverse physical gaps which disappear on the foundation grid.
	for edge in edges:
		var route:PackedVector2Array=nav.passages.route(nav,from,edge,8.0,[])
		if route.size()>=2 and route[-1].distance_to(edge)<1.0:return true
	return false

static func tick(ai, damaged_only := false) -> void:
	var world = ai.battle
	if world.paused or world.ended or world.get_tree().paused or ai.enemy_base == "swarm": return
	preload("res://scripts/world/ai_emergency_engineer.gd").clean(world,ai.house_id)
	var damage: Dictionary = world.allied_state.get("bridge_section_health", {}) if damaged_only else {}
	var huts := []
	for hut in world.buildings:
		if not is_instance_valid(hut) or hut.building_id != "CABHUT" or hut._dead or hut.hp <= 0.0 or hut.is_queued_for_deletion(): continue
		var hs: Dictionary = hut.special
		if not hs.has("bridge_span") or hs.get("bridge_repaired", false): continue
		if damaged_only:
			var collapsed := false
			for section: Rect2 in damage:
				if hs.bridge_span.encloses(section) and float(damage[section]) <= 0.0: collapsed = true; break
			if not collapsed: continue
		if not world.actor_visible_to(ai.house_id, hut): continue
		huts.append(hut)
	if huts.is_empty(): return
	var waiting: Dictionary = world.allied_state.get("ai_dispatch_waiting", {})
	var assigned := []
	if world is Battle and not BattleRequest.house_teams.is_empty():
		for side_name in BattleRequest.house_teams:
			if not BattleRequest.friendly(side_name, ai.house_id): continue
			for unit in world._units_for_side(str(side_name)):
				if not is_instance_valid(unit) or unit._dead or unit.hp <= 0.0 or unit.is_queued_for_deletion() or unit.side != side_name: continue
				var w_entry = waiting.get(unit)
				var job: Dictionary = w_entry.get("jobs", {}).get("interaction", {}) if w_entry != null else {}
				var action: String = unit.special.get("action", job.get("action", ""))
				if action == "allied_bridge":
					var target = unit.special.get("target", job.get("target"))
					if world.actor_alive(target): assigned.append(target.special.get("bridge_span"))
	else:
		for unit in world.units:
			if not world.actor_alive(unit) or not BattleRequest.friendly(unit.side, ai.house_id): continue
			var w_entry = waiting.get(unit)
			var job: Dictionary = w_entry.get("jobs", {}).get("interaction", {}) if w_entry != null else {}
			var action: String = unit.special.get("action", job.get("action", ""))
			if action == "allied_bridge":
				var target = unit.special.get("target", job.get("target"))
				if world.actor_alive(target): assigned.append(target.special.get("bridge_span"))
	var candidates := []
	for hut in huts:
		if not assigned.has(hut.special.bridge_span):
			candidates.append(hut)
	if candidates.is_empty(): return
	var sites := []
	var threats: Array = Operations.targets(ai)
	for hut in candidates:
		var safe := true
		for threat in threats:
			if not threat.weapon.is_empty() and threat.position.distance_to(hut.position) < maxf(330.0, threat.attack_range + 110.0): safe = false; break
		if safe: sites.append(hut)
	if sites.is_empty(): return
	var nearest = null
	var worker = null
	var distance := INF
	var side_units: Array = world._units_for_side(ai.house_id) if world is Battle else world.units
	for unit in side_units:
		if not is_instance_valid(unit) or unit._dead or unit.hp <= 0.0 or unit.is_queued_for_deletion() or unit.side != ai.house_id or unit.embarked_in != null or (unit.unit_id != "ENGINEER" and unit.unit_id != "SENGINEER" and unit.unit_id != "YENGINEER"): continue
		var w_entry = waiting.get(unit)
		if unit.special.has("action") or (w_entry != null and w_entry.get("jobs", {}).has("interaction")): continue
		for hut in sites:
			var reach: float = unit.position.distance_squared_to(hut.position)
			if reach >= distance or not reachable(world, unit.position, hut) or not AlliedAbilities.can_order(unit, hut, "allied_bridge"): continue
			distance = reach; nearest = hut; worker = unit
	if worker != null:
		worker.special.erase("ai_mid_engineer")
		if world.ai_dispatch.defer_job(world,worker,"interaction",{"action":"allied_bridge","target":nearest}): return
		if AlliedAbilities.use(worker,"allied_bridge",nearest): ai._army.erase(worker)
		return
	# One paid replacement at a time; engineers busy with oil are not stolen.
	if ai.ai_state.has(preload("res://scripts/world/ai_emergency_engineer.gd").KEY): return
	var id := "SENGINEER" if ai.enemy_base == "soviet" else ("YENGINEER" if ai.enemy_base == "yuri" else "ENGINEER")
	var side_bldgs: Array = world._buildings_for_side(ai.house_id) if world is Battle else world.buildings
	for line in side_bldgs:
		if is_instance_valid(line) and not line._dead and line.hp > 0.0 and not line.is_queued_for_deletion() and line.side == ai.house_id and line.production.has(id): return
	var reserve: float = preload("res://scripts/world/skirmish_economy.gd").reserve(ai) + float(ai.ai_state.get("reserve",0))
	if ai.funds-Tactics.committed(world,ai.house_id)-reserve < world.production_price(GameData.get_unit(id),ai.house_id): return
	for line in side_bldgs:
		if not is_instance_valid(line) or line._dead or line.hp <= 0.0 or line.is_queued_for_deletion() or line.side != ai.house_id or not line.is_operational() or line.production_paused() or not line.production.is_empty() or id not in line.buildable: continue
		var exit_point: Vector2 = ProductionExit.origin(line,GameData.get_unit(id))
		for hut in sites:
			if exit_point.is_finite() and reachable(world,exit_point,hut):
				if preload("res://scripts/world/ai_emergency_engineer.gd").enqueue(world,line,id,hut): return
