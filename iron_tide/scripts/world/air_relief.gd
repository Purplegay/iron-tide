extends RefCounted
## Bounded, owner-local aircraft distress calls. Policy values are IronTide AI
## decisions; weapon domains, visibility and command admission remain native.
const ALERTS := "ai_air_distress"
const ASSIGNMENT := "ai_air_relief"
const INTERVAL := 0.75
const LIFE := 6.0
const RADIUS := 800.0
const MAX_ALERTS := 8
const MAX_RESPONDERS := 4

static func alert(victim, attacker) -> void:
	if not (victim.is_air or victim.is_air_target()) or not BattleRequest.is_ai_house(victim.side): return
	var world = victim._battle_world()
	if world == null or not world.skirmish or not world.actor_alive(attacker): return
	if BattleRequest.friendly(victim.side,attacker.side) or not world.actor_visible_to(victim.side,attacker): return
	var calls: Dictionary = world.ai_decisions(victim.side).get_or_add(ALERTS,{})
	if not calls.has(victim) and calls.size() >= MAX_ALERTS: return
	calls[victim] = {"target":attacker,"until":victim._anim+LIFE}

static func assignment(world, unit) -> Dictionary:
	var record: Dictionary = unit.special.get(ASSIGNMENT,{})
	if record.is_empty(): return {}
	var victim = record.get("victim")
	var target = record.get("target")
	if not world.actor_alive(victim) or not world.actor_alive(target) or victim.side!=unit.side \
			or not BattleRequest.is_ai_house(unit.side) or unit._anim>=float(record.until) \
			or BattleRequest.friendly(unit.side,target.side) or not world.actor_visible_to(unit.side,target) \
			or not unit.attack_domain_valid(target):
		unit.special.erase(ASSIGNMENT)
		return {}
	return record

static func blocks_order(world, unit, order: Dictionary) -> bool:
	if order.kind not in ["rally","advance","guard","attack"]: return false
	var record := assignment(world,unit)
	return not record.is_empty() and (order.kind!="attack" or order.get("target")!=record.target)

static func eligible(world, unit, victim, target) -> bool:
	if not is_instance_valid(unit) or unit == victim or unit.side != victim.side: return false
	var u: Unit = unit
	if u.is_queued_for_deletion() or u.hp <= 0.0 or u._dead: return false
	if u.position.distance_squared_to(victim.position) > RADIUS * RADIUS: return false
	if u.embarked_in != null or u.is_harvester or u.repairing or u._deployed \
			or u.unit_id == "SHAD" or u.unit_id == "DTRUCK" or u._burst_left > 0 \
			or (u.logistics.carrier_owner != null and is_instance_valid(u.logistics.carrier_owner)): return false
	if u.logistics.ammo_max > 0:
		var astate: String = u.logistics.air_state
		if u.logistics.ammo <= 0 or (astate != "parked" and astate != "flying"): return false
		if astate == "parked" and u.logistics.ammo < u.logistics.ammo_max: return false
	var s: Dictionary = u.special
	if not s.is_empty():
		if s.has("yr_skirmish_team") and world is Battle and world.uses_yr_strategy(u.side): return false
		if s.has("action") or s.has("ai_deploy_mission") or s.has("hero_wreck") or s.get("ai_transport_reserved", false): return false
		if (s.has("chrono_left") or s.has("temporal_by")) and AlliedAbilities.frozen(u): return false
	if not u.deploy_building_id().is_empty(): return false
	if u.attack_target != null and world.actor_alive(u.attack_target) and u.attack_target != target: return false
	if not u.attack_domain_valid(target): return false
	# Do not dispatch ground reinforcements across water or disconnected islands.
	# Building centers are blocked cells: test the reachable firing edge instead.
	if not u.is_air and not u.is_amphibious and world.path_service != null:
		var reach := OpenTopped.command_range(u, target)
		if CommandoCombat.distance_to(u, target) > reach:
			var point: Vector2 = target.position.move_toward(u.position, maxf(16.0, reach * 0.8))
			if not world.path_service.same_zone(u.position, point, u.is_naval): return false
	return true

static func tick(ai, dt: float) -> void:
	var state: Dictionary = ai.ai_state
	var calls: Dictionary = state.get(ALERTS,{})
	if calls.is_empty(): return
	var wait := float(state.get("ai_air_relief_wait",0.0))-dt
	state.ai_air_relief_wait = wait
	if wait>0: return
	state.ai_air_relief_wait = INTERVAL
	var world = ai.battle
	var house: String = ai.house_id
	# One bounded roster pass only while a distress call exists.
	var roster: Array = []
	var assigned := 0
	for entry in world.units:
		if not is_instance_valid(entry): continue
		var u: Unit = entry
		if u.side != house or u.is_queued_for_deletion() or u.hp <= 0.0 or u._dead: continue
		if u.special.has(ASSIGNMENT) and not assignment(world, u).is_empty(): assigned += 1
		else: roster.append(u)
	for victim in calls.keys():
		var call: Dictionary = calls[victim]
		var target = call.get("target")
		if not world.actor_alive(victim) or victim.side!=house or victim._anim>=float(call.until) \
				or not world.actor_alive(target) or BattleRequest.friendly(house,target.side) \
				or not world.actor_visible_to(house,target):
			calls.erase(victim)
			continue
		if assigned>=MAX_RESPONDERS: continue
		var candidates: Array = []
		for u in roster:
			if eligible(world, u, victim, target):
				candidates.append(u)
		candidates.sort_custom(func(a,b): return a.position.distance_squared_to(victim.position)<b.position.distance_squared_to(victim.position))
		for unit in candidates:
			unit.special[ASSIGNMENT] = {"victim":victim,"target":target,"until":unit._anim+LIFE}
			world.ai_dispatch.submit(world,unit,{"kind":"attack","target":target,"air_relief":true})
			roster.erase(unit)
			assigned+=1
			if assigned>=MAX_RESPONDERS: break
	if calls.is_empty(): state.erase(ALERTS)
