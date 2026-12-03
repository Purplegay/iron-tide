extends "res://scripts/world/skirmish_ai.gd"
## Multi-house skirmishes use independent production and construction decisions.
## All persistent AI state is in the battle snapshot's allied_state dictionary.

var _site_candidates: Dictionary = {}
var _decision_elapsed := 0.0
var _decision_wall := 0.0
const LARGE_DECISION_INTERVAL := 0.5
var _decision_phase_set := false
var homes: Dictionary
var swarm: bool:
	get: return enemy_base=="swarm"

func _exit_tree() -> void:
	if is_instance_valid(battle) and battle.ai_strategy_budget != null:
		battle.ai_strategy_budget.forget(house_id)

func objective() -> Vector2:
	var nearest := INF
	var goal := base_center
	for side in homes:
		if BattleRequest.friendly(house_id,side) or not battle.has_surviving_assets(side): continue
		var distance := base_center.distance_squared_to(homes[side])
		if distance < nearest:
			nearest = distance
			goal = homes[side]
	return goal

func unit_produced(unit) -> void:
	_army = ai_state.get_or_add("army",[])
	super.unit_produced(unit)

func _process(delta: float) -> void:
	var _call_log_scope = _COUNTERS.enter(15) if _COUNTERS.owner != 0 else null
	if battle.ended or battle.paused or get_tree().paused: return
	_decision_elapsed += delta
	_decision_wall += BattleClock.control_delta(delta)
	if not _decision_phase_set and battle.units.size() >= 128:
		var keys: Array = BattleRequest.house_teams.keys()
		var ai_total := maxi(1, keys.size() - 1)
		var seat := maxi(0, keys.find(house_id) - 1)
		_decision_wall += LARGE_DECISION_INTERVAL * float(seat % ai_total) / float(ai_total)
		_decision_phase_set = true
	# Strategic polling may wait; accumulated simulation time still advances
	# production/attack clocks in full when this house next makes a decision.
	var interval := LARGE_DECISION_INTERVAL if battle.units.size() >= 128 else 1.0 / 15.0
	if _decision_wall < interval: return
	delta = _decision_elapsed
	_decision_elapsed = 0.0
	_decision_wall = fmod(_decision_wall,interval)
	# Multiple factories and access checks test the same prerequisites during one synchronous decision.
	battle.ai_prerequisite_scan = true
	BaseAccess.tick(self,delta)
	run_decisions(delta)
	battle.ai_prerequisite_scan = false
	battle.clear_ai_decision_cache()

func run_decisions(delta: float, _nbuild: int = 0) -> void:
	var _call_log_scope = _COUNTERS.enter(16) if _COUNTERS.owner != 0 else null
	preload("res://scripts/world/air_relief.gd").tick(self,delta)
	var state := ai_state
	_army = state.get_or_add("army",[])
	var scripted := uses_yr_strategy()
	if scripted: retire_custom_wave()
	elif state.has("brutal_alarm") and not state.get("attack_dispatch",{}).get("full_sortie",false): state.erase("attack_dispatch")
	elif state.has("attack_dispatch"): dispatch_attacker(state)
	if state.has("subsidy_time"):
		state.ai_subsidy_elapsed = state.subsidy_time
		state.erase("subsidy_time")
	Economy.subsidy(self,delta)
	advance_construction(delta)
	if enemy_base=="gdi": _tick_gdi(delta)
	_tick_oil_retry(delta)
	if not swarm:
		Micro.tick(self,delta)
		Economy.relief(self,delta)
	if difficulty == 6: Brutal.tick(self,delta)
	state.think -= delta
	if swarm: state.hive_elapsed=float(state.get("hive_elapsed",0))+delta
	state.attack -= delta
	if state.think > 0:
		if difficulty >= 3 and not swarm:
			_refill_t -= delta
			if _refill_t <= 0:
				_refill_t = 0.25
				if battle.ai_population_full(house_id): return
				for b in battle._buildings_for_side(house_id):
					var line: Building = b
					if is_instance_valid(line) and line.side == house_id and not line.is_queued_for_deletion() and line.hp > 0.0 and not line._dead and not line.is_refinery() and line.is_operational() and not line.buildable.is_empty() and line.production.is_empty() and not line.exit_blocked:
						if line.building_id in ["GAYARD","NAYARD","YAYARD"] and Operations.naval_basin(line).interval > 1: continue
						_try_train(float(state.get("reserve",0)))
						break
		return
	# Keep due houses pending until the next render; do not accumulate heavy
	# two-second strategy passes in one frame after load or a long frame.
	if not battle.ai_strategy_budget.claim(house_id,Engine.get_process_frames()): return
	state.think = 2.0
	state.site_retry=maxf(0.0,float(state.get("site_retry",0))-2.0)
	if not battle.has_surviving_assets(house_id): return
	_army = _army.filter(func(u):return Tactics.fighter(battle,u,house_id))
	state.army = _army
	var buildings: Array = []
	for item in battle._buildings_for_side(house_id):
		var b: Building = item
		if is_instance_valid(b) and not b.is_queued_for_deletion() and b.hp > 0.0 and not b._dead and b.side == house_id: buildings.append(b)
	var units: Array = []
	for item in battle._units_for_side(house_id):
		var u: Unit = item
		if is_instance_valid(u) and not u.is_queued_for_deletion() and u.hp > 0.0 and not u._dead and u.side == house_id and u.embarked_in == null: units.append(u)
	if swarm:
		_hatch(state,buildings)
	else:
		Retail.tick(self,2.0)
		_manage_base(state,buildings,units)
	battle.update_ai_strength(house_id,battle.ai_living_count(house_id))
	if not scripted: _form_wave(state)

func _hatch(state: Dictionary, buildings: Array) -> void:
	if buildings.any(func(b):return b.building_id=="swarm_hive"):
		var elapsed:float=state.hive_elapsed
		battle.credit_income(house_id,elapsed*(float(tuning.get("income",190))+buildings.size()*float(tuning.get("building_income",9))))
		state.hatch_left=float(state.get("hatch_left",0))-elapsed*battle.ai_replenishment_factor(house_id)
		if state.hatch_left<=0:
			if state.has("hatch_rng"): _rng.state=int(state.hatch_rng)
			_try_train()
			state.hatch_left=float(tuning.get("train_interval",6.5))*_rng.randf_range(0.75,1.25)/battle.ai_build_factor(house_id)
			state.hatch_rng=str(_rng.state)
	state.hive_elapsed=0.0

func _manage_base(state: Dictionary, buildings: Array, units: Array) -> void:
	var _call_log_scope = _COUNTERS.enter(17) if _COUNTERS.owner != 0 else null
	place_ready_construction(buildings)
	if difficulty==6 and enemy_base != "gdi":
		Brutal.house_opening(battle,house_id,Brutal.wall_id(self),state)
	var next := {}
	var defense_reserve := 0.0
	if enemy_base=="gdi" and Cnc4Progression.find_crawler(battle,house_id) is Unit:
		_recover_base()
		return
	if enemy_base=="gdi" and not construction_pending("building"):
		var mine := Cnc4Progression.Mining.plan(self)
		if mine.is_finite():
			next = GameData.get_building(Cnc4Progression.Mining.STATION)
			if funds-Tactics.committed(battle,house_id)>=float(next.cost):
				queue_construction(next,mine)
				next = {}
	if enemy_base!="gdi" and not battle.owned_building_ids(house_id).has(battle.roster_id("GACNST",house_id)):
		_recover_base()
	elif next.is_empty():
		if enemy_base not in ["gdi","ra3_soviet"]: defense_reserve = prepare_air_defense(buildings,difficulty)
		state.erase("planned_site")
		next = next_structure(buildings)
		if not next.is_empty() and funds-Tactics.committed(battle,house_id) >= float(next.cost):
			var point:Vector2 = state.get("planned_site",Vector2.INF)
			state.erase("planned_site")
			if not point.is_finite() or not Tactics.expansion_site_ok(battle,house_id,next,point): point=building_site(next)
			if point.is_finite():
				queue_construction(next,point)
				next = {}
	if enemy_base!="gdi": Economy.replace_miners(self)
	state.reserve = next.get("cost",0) + defense_reserve
	if not uses_yr_strategy() or Retail.can_train_reserves(self): train_army(buildings,units,next,defense_reserve)
	# Multiple houses on the same six-second clock can all plan rallies and
	# dispatch support on one frame. Stagger the first cycle once per save.
	if not state.get("ops_staggered",false):
		var keys: Array = BattleRequest.house_teams.keys()
		var ai_total := maxi(1, keys.size() - 1)
		if ai_total >= 2:
			var seat := maxi(0, keys.find(house_id) - 1)
			state.ops_left = maxf(2.0,float(state.get("ops_left",0))) + 6.0 * float(seat % ai_total) / float(ai_total)
			state.ops_staggered = true
	state.ops_left = float(state.get("ops_left",0))-2.0
	if state.ops_left <= 0:
		state.ops_left = 6.0
		if enemy_base!="gdi": Economy.manage(self)
		if enemy_base=="soviet": Operations.staff_soviet_defense(self)
		elif enemy_base=="yuri": Operations.staff_yuri_power(self)
		Operations.tick(self)
		_recruit_idle(6)
		state.defending = _defend_base()
		if state.defending and not state.get("attack_dispatch",{}).get("full_sortie",false):
			state.erase("attack_dispatch")
			state.attack = maxf(state.attack,4.0)

func _form_wave(state: Dictionary) -> void:
	if uses_yr_strategy() or state.has("attack_dispatch"): return
	state.erase("full_sortie_due")
	var wave: Array = Campaign.wave(self)
	if wave.is_empty(): return
	var goal := Tactics.attack_position(self,wave)
	var direction := base_center.direction_to(goal)
	var slots := Formations.layout(wave.size(),goal,direction,"line",battle._formation_spacing(wave))
	wave.reverse()
	slots.reverse()
	state.attack_dispatch={"units":wave,"slots":slots,"goal":goal,"assembled":true,"full_sortie":true}
	state.attack=float(tuning.get("attack_delay",55.0))
	dispatch_attacker(state)

func ready_for_dispatch(unit) -> bool:
	if not is_instance_valid(unit) or unit.is_queued_for_deletion() or unit.hp <= 0.0 or unit._dead or unit.side != house_id or unit.embarked_in != null: return false
	if unit.special.has("mine_pickup") or unit.special.has("cnc4_crystal"): return false
	if unit.has_move_order or is_instance_valid(unit.attack_target) or unit.is_harvester or unit.weapon.is_empty(): return false
	return unit.logistics.ammo_max==0 or (unit.logistics._air_state_id == UnitLogistics.AirStateId.PARKED and unit.logistics.ammo==unit.logistics.ammo_max and not is_instance_valid(unit.logistics.carrier_owner))

# A single long ground route can cross the map. Dispatch the wave in roster
# order over successive frames; pending members survive save/load with the house.
func dispatch_attacker(state: Dictionary) -> void:
	var wave: Dictionary = state.attack_dispatch
	var pending: Array = wave.units
	while not pending.is_empty():
		var u = pending.pop_back()
		var goal:Vector2 = wave.slots.pop_back() if wave.has("slots") and not wave.slots.is_empty() else wave.goal
		if wave.get("assembled",false):
			if not Tactics.fighter(battle,u,house_id) or u.repairing or u.special.has("ai_deploy_mission") or battle.actor_alive(u.attack_target): continue
			_army.erase(u)
			Micro.release(u)
			if difficulty==6 and u.unit_id not in Brutal.TANKS: goal=goal.move_toward(base_center,80.0)
			Assembly.advance(self,[u],goal)
		else:
			if not ready_for_dispatch(u): continue
			var target=Operations.preferred(self,u,Operations.targets(self))
			if target!=null: Operations.order_attack(u,target)
			elif u.logistics.ammo_max==0: u.ai_order("move",goal,true)
		break
	if pending.is_empty(): state.erase("attack_dispatch")

# Reserve a defensive site independently of the normal tech/construction line.
func prepare_air_defense(buildings:Array, difficulty:int) -> float:
	if construction_pending("defense"): return 0.0
	for b in buildings:
		if b.under_construction and battle.structure_category(b.building_id) == "defense": return 0.0
	var owned:Array = battle.owned_building_ids(house_id)
	var id := Tactics.air_defense_order(battle,house_id,difficulty,owned)
	if battle.side_power_low(house_id): return 0.0
	if id.is_empty() and owned.has(battle.roster_id("GAWEAP",house_id)) and owned.has(battle.roster_id("GAREFN",house_id)):
		id=Retail.ground_defense(self,owned)
	var cover := Vector2.INF
	if id.is_empty() and difficulty==6:
		cover=Brutal.cover_point(self)
		if cover.is_finite(): id=Brutal.wall_id(self)
	if id.is_empty():
		var wall_order: Dictionary = WallBuilder.house_wall_order(self, owned)
		if not wall_order.is_empty():
			queue_construction(GameData.get_building(wall_order.id), wall_order.site, true)
		return 0.0
	var data := GameData.get_building(id)
	var cost := float(data.cost)
	if battle.funds_for(house_id)-Tactics.committed(battle,house_id)<cost: return cost
	var pos := cover if cover.is_finite() else building_site(data)
	if pos.is_finite():
		queue_construction(data,pos)
	return 0.0

func queue_construction(data: Dictionary, point: Vector2, wall_perimeter := false) -> void:
	var jobs: Array = ai_state.get_or_add("construction_jobs",[])
	var entry := {"id":data.id,"site":point,"cost":data.cost,"time":GameData.ra2_build_time(data),"paid":0.0,"elapsed":0.0}
	if wall_perimeter: entry.wall_perimeter = true
	jobs.append(entry)

func construction_pending(category: String) -> bool:
	for job in ai_state.get("construction_jobs",[]):
		if battle.structure_category(job.id)==category: return true
	return false

func advance_construction(delta: float) -> void:
	for job in ai_state.get("construction_jobs",[]):
		if job.get("ready",false): continue
		var ready := {}
		battle._tick_structure_jobs(delta,[job],ready,house_id)
		if ready.has(job.id): job.ready=true

func place_ready_construction(buildings: Array) -> void:
	var jobs: Array = ai_state.get("construction_jobs",[])
	if jobs.is_empty(): return
	# A live build limit denies every ready order of this type. Keep the
	# original fallback cursor for each denial, including interleaved types.
	var blocked_site_counts := {}
	for job in jobs.duplicate():
		if not job.get("ready",false): continue
		if blocked_site_counts.has(job.id):
			var count: int = blocked_site_counts[job.id]
			if count > 0:
				var start := int(ai_state.get("site_cursor", 0)) % count
				ai_state.site_cursor = (start + 32) % count
			continue
		var data := GameData.get_building(job.id)
		var point: Vector2 = job.site
		var is_wall_job := WallArt.is_wall(data)
		var perimeter_job := bool(job.get("wall_perimeter", false))
		if job.id==Cnc4Progression.Mining.STATION:
			if not battle.build_spot_ok(point,data,true,house_id).ok: point=Cnc4Progression.Mining.expansion_site(self)
			if not point.is_finite():
				battle.credit_side(house_id,float(job.paid),true)
				jobs.erase(job)
				continue
		elif is_wall_job:
			if perimeter_job:
				if not point.is_finite() or not WallBuilder.site_ok(battle, house_id, job.id, point, true):
					point = WallBuilder.next_site(self, job.id)
			else:
				if not point.is_finite() or not Brutal.wall_site(self, point):
					point = Brutal.cover_point(self) if difficulty == 6 else Vector2.INF
				if not point.is_finite():
					point = WallBuilder.next_site(self, job.id)
					if point.is_finite(): perimeter_job = true
			if not point.is_finite():
				battle.credit_side(house_id, float(job.get("paid", 0.0)), true)
				jobs.erase(job)
				continue
		elif not Tactics.expansion_site_ok(battle,house_id,data,point):
			point=building_site(data, blocked_site_counts)
		if not point.is_finite(): continue
		var site = battle._place_building(job.id,house_id,point,true,true)
		if site!=null:
			buildings.append(site)
			if job.id==Cnc4Progression.Mining.STATION: ai_state.mining_delay=Cnc4Progression.Mining.EXPANSION_DELAY
			if perimeter_job:
				WallBuilder.bridge_perimeter(self, site, buildings)
			jobs.erase(job)
			blocked_site_counts.clear()

func next_structure(buildings: Array) -> Dictionary:
	if battle.roster_faction(house_id) == "ra3_soviet":
		if construction_pending("building"): return {}
		var next_t1 := ra3_t1_structure(battle.owned_building_ids(house_id))
		if next_t1.is_empty() or construction_pending(battle.structure_category(next_t1)): return {}
		return GameData.get_building(next_t1)
	if battle.roster_faction(house_id) == "gdi":
		if construction_pending("defense"): return {}
		var owned_g: Array = battle.owned_building_ids(house_id)
		# Only Defense Crawler (C4GDI_CRAWLER_DEF) unlocks GDI defensive structures
		if not owned_g.has("C4GDI_CRAWLER_DEF"): return {}
		var gdi_tier := Cnc4Progression.tech_tier(battle, house_id)
		var pwr: Dictionary = battle._side_power(house_id)
		var free_p: float = pwr.produced - pwr.drain
		var def_plan: Array = [
			["C4GDI_GUARDIAN", 2, 1, 35.0],
			["C4GDI_MISSILE", 2, 1, 40.0],
			["C4GDI_BUNKER", 1, 1, 30.0],
			["C4GDI_FALCON", 2, 2, 50.0],
			["C4GDI_FOCUS", 2, 2, 55.0],
			["C4GDI_SKYSTRIKE", 1, 3, 75.0],
			["C4GDI_CRYSTAL_SHIELD", 1, 3, 80.0],
			["C4GDI_ION_CANNON", 1, 3, 120.0],
		]
		for row in def_plan:
			var bid := str(row[0])
			var lim := int(row[1])
			var req_t := int(row[2])
			var req_p := float(row[3])
			if gdi_tier < req_t or free_p < req_p:
				continue
			var cnt := buildings.filter(func(b): return b.building_id == bid).size()
			if cnt < lim and GameData.get_building(bid).size() > 0:
				return GameData.get_building(bid)
		return {}
	# A long tech build must not block recovery after a generator is lost.
	if Power.needed(self): return GameData.get_building(battle.roster_id("GAPOWR",house_id))
	if construction_pending("building"): return {}
	for b in buildings:
		if b.under_construction and battle.structure_category(b.building_id) != "defense": return {}
	var owned: Array = battle.owned_building_ids(house_id)
	var power_id: String = battle.roster_id("GAPOWR",house_id)
	var soviet: bool = battle.roster_faction(house_id)=="soviet"
	var plan := []
	for pair in [["BuildPower","GAPOWR"],["BuildRefinery","GAREFN"],["BuildBarracks","GAPILE"],["BuildWeapons","GAWEAP"],["BuildRadar","GAAIRC"],["BuildTech","GATECH"]]:
		plan.append(Retail.construction(self,pair[0],pair[1]))
	var power: Dictionary = battle._side_power(house_id)
	if power.low: return {} # An existing power order must finish before another is started.
	for entry in plan:
		var id: String = battle.roster_id(entry,house_id)
		if owned.has(id) or not GameData.ra2_prereq_ok(id, owned, battle.allied_state, house_id): continue
		var data := GameData.get_building(id)
		if id!=power_id and power.produced-power.drain+float(data.get("power",0))<0:
			return GameData.get_building(power_id)
		return data
	var miner_id: String = battle.roster_id("CMIN",house_id)
	var reserve: float = battle.production_price(GameData.get_unit(miner_id),house_id)
	var extra := Tactics.additional_factory(battle,house_id, BattleRequest.house_difficulty(house_id), owned, reserve)
	if not extra.is_empty(): return GameData.get_building(extra)
	var airport:=Retail.airfield(self,owned)
	if not airport.is_empty(): return GameData.get_building(Power.before_build(self,airport))
	var yard:String=Retail.construction(self,"BuildNavalYard","GAYARD")
	# Failed shoreline/ore scans are expensive on native maps. Other build
	# decisions and interrupted construction stay responsive during the retry.
	if float(ai_state.get("site_retry",0))<=0:
		if yard not in owned and not battle.water_rects.is_empty() and GameData.ra2_prereq_ok(yard, owned, battle.allied_state, house_id):
			var port := Operations.build_spot(self,yard)
			if port.is_finite():
				ai_state.planned_site=port
				return GameData.get_building(yard)
		if Economy.refineries(self).size()<maxi(2,Retail.quota("refinery",Retail.structure_count(owned))) and Economy.miners(self,false)>=2 and funds>Tactics.committed(battle,house_id)+Economy.reserve(self):
			for outpost in [false,true]:
				var point:=Economy.placement(self,outpost)
				if point.is_finite():
					ai_state.planned_site=point
					return GameData.get_building(power_id if outpost else battle.roster_id("GAREFN",house_id))
		ai_state.site_retry=20.0
	var candidates := ["NADEPT"] if soviet else []
	var exp_friendly_yuri: bool = enemy_base == "yuri" and BattleRequest.friendly("ally", house_id) and preload("res://scripts/expedition/rules.gd").active()
	if enemy_base == "yuri":
		candidates.append_array(["YAGRND","NACLON"])
		if difficulty >= 2 and not exp_friendly_yuri: candidates.append_array(["YAGNTC","YAPPET"])
	if soviet and difficulty>=2: candidates.append_array(["NANRCT","NAINDP","NAIRON","NAMISL"])
	var support := Operations.next_building(self,owned)
	if not support.is_empty(): candidates.append(support)
	for id in candidates:
		if id not in owned and GameData.ra2_prereq_ok(id, owned, battle.allied_state, house_id): return GameData.get_building(Power.before_build(self,id))
	return {}

func train_army(buildings: Array, units: Array, next: Dictionary, defense_reserve := 0.0) -> void:
	if battle.ai_population_full(house_id): return
	if battle.roster_faction(house_id) == "gdi":
		var gdi_tier := Cnc4Progression.tech_tier(battle, house_id)
		if ai_state.get("gdi_wait_queue",false): return
		var avail_g: float = funds - Tactics.committed(battle, house_id) - float(next.get("cost", 0))
		for b in buildings:
			if not (b.building_id in Battle.GDI_CRAWLER_BUILDINGS) or not b.is_operational() or b.under_construction or not b.production.is_empty(): continue
			var gdi_pool: Array = []
			if b.building_id == "C4GDI_CRAWLER":
				gdi_pool = ["C4GDI_TROOPER", "C4GDI_ENGINEER", "C4GDI_BULLDOG", "C4GDI_TALON", "C4GDI_STRIKER", "C4GDI_HUNTER", "C4GDI_WOLF", "C4GDI_TITAN"]
				if gdi_tier >= 2:
					gdi_pool.append_array(["C4GDI_COMMANDO", "C4GDI_SHOCKWAVE", "C4GDI_SANDSTORM"])
				if gdi_tier >= 3:
					gdi_pool.append_array(["C4GDI_MAMMOTH", "C4GDI_MASTODON", "C4GDI_REFRACTOR"])
			elif b.building_id == "C4GDI_CRAWLER_SUP":
				gdi_pool = ["C4GDI_ENGINEER", "C4GDI_SHEPPARD", "C4GDI_HURRICANE", "C4GDI_ORCA", "C4GDI_SPANNER", "C4GDI_PALADIN"]
				if gdi_tier >= 2:
					gdi_pool.append_array(["C4GDI_HAMMERHEAD", "C4GDI_FIREHAWK", "C4GDI_CONDUCTOR"])
				if gdi_tier >= 3:
					gdi_pool.append_array(["C4GDI_THUNDERHEAD", "C4GDI_ARCHANGEL", "C4GDI_KODIAK"])
			else:
				gdi_pool = ["C4GDI_ENGINEER", "C4GDI_TROOPER", "C4GDI_DOZER", "C4GDI_SPARTAN", "C4GDI_LANCER"]
				if gdi_tier >= 2:
					gdi_pool.append_array(["C4GDI_ENFORCER", "C4GDI_DEFENDER", "C4GDI_RAIDER", "C4GDI_ARMADILLO"])
				if gdi_tier >= 3:
					gdi_pool.append_array(["C4GDI_CAPTAIN", "C4GDI_RHINO", "C4GDI_JUGGERNAUT"])
			var pick: String = gdi_pool[posmod(units.size() + int(ai_state.get("gdi_pick", 0)), gdi_pool.size())]
			var ud := GameData.get_unit(pick)
			var price := float(ud.get("cost", 0))
			if price > 0.0 and avail_g >= price and b.can_queue(pick) and b.enqueue(pick):
				ai_state["gdi_pick"] = int(ai_state.get("gdi_pick", 0)) + 1
				avail_g -= price
		return
	var counts := {}
	var refinery: String = battle.roster_id("GAREFN",house_id)
	var miner: String = battle.roster_id("CMIN",house_id)
	for u in units: counts[u.unit_id] = int(counts.get(u.unit_id,0))+1
	var refinery_count := 0
	for b in buildings:
		if b.building_id == refinery and not b.under_construction:
			refinery_count += 1
		for uid in b.production:
			counts[uid] = int(counts.get(uid,0))+1
	var contacts := {}
	var kirovs := Tactics.visible_kirovs(battle, house_id)
	var yard:String=battle.roster_id("GAYARD",house_id)
	var naval_turn:int=ai_state.get("naval_turn",0)
	ai_state.naval_turn=(naval_turn+1)%3
	var power_reserve:float=Power.reserve(self)
	var reserve := maxf(Economy.reserve(self),maxf(float(next.get("cost",0))+defense_reserve,power_reserve))
	if naval_turn==0 and kirovs==0: Operations.train_navy(self,reserve,true,contacts)
	var available: float = funds-Tactics.committed(battle,house_id)
	var matchups := {}
	var combat_products := {}
	var miner_deficit := maxi(0, Economy.desired_miners(self) - Economy.miners(self))
	for b in buildings:
		if b.building_id==yard or not b.is_operational() or not b.production.is_empty() or b.production_paused() or b.exit_blocked or b.buildable.is_empty(): continue
		var uid := Tactics.emergency_aa_product(battle,house_id,b,kirovs,counts,available-maxf(defense_reserve,power_reserve))
		if b.building_id==battle.roster_id("GAWEAP",house_id) and miner_deficit > 0 and b.can_queue(miner) and (uid.is_empty() or Economy.miners(self, false) == 0):
			uid=miner
		elif uid.is_empty():
			# Keep cash for the next prerequisite even while waiting for a clear site.
			var budget := available - maxf(float(next.get("cost",0)) + defense_reserve,power_reserve)
			if budget<=0: continue
			var opponents := Tactics.production_contacts(battle,house_id,contacts)
			uid=choose_combat_unit(b,budget,counts,opponents,matchups,combat_products)
		if uid.is_empty(): continue
		var price: float = battle.production_price(GameData.get_unit(uid),house_id)
		if price<=available-power_reserve and b.enqueue(uid):
			available-=price
			counts[uid]=int(counts.get(uid,0))+1
			if uid == miner: miner_deficit = maxi(0, miner_deficit - 1)

	if naval_turn!=0 or kirovs>0: Operations.train_navy(self,reserve,false,contacts)

func choose_combat_unit(line, budget: float, counts: Dictionary, opponents: Array, matchups: Dictionary = {}, combat_products: Dictionary = {}) -> String:
	var best := ""
	var best_score := -INF
	var side_faction := battle.roster_faction(house_id)
	var flagship := "APOC" if side_faction=="soviet" else ("TELE" if side_faction=="yuri" else ("R3S_HAMMER" if side_faction=="ra3_soviet" else "SREF"))
	var preferred := str(ai_state.get("preferred_recruit", ""))
	var exp_friendly_yuri: bool = side_faction == "yuri" and BattleRequest.friendly("ally", house_id) and preload("res://scripts/expedition/rules.gd").active()
	for uid: String in line.buildable:
		if exp_friendly_yuri and uid in ["YURI", "YURIPR"]: continue
		if not combat_products.has(uid):
			var eligible := GameData.ai_product_allowed(uid) and GameData.unit_in_production_catalog(uid)
			var product: Dictionary = GameData.get_unit(uid) if eligible else {}
			combat_products[uid] = product if eligible and Tactics.combat_product(product) else {}
		var data: Dictionary = combat_products[uid]
		if data.is_empty(): continue
		if battle.production_price(data,house_id)>budget or not line.can_queue(uid): continue
		var count := int(counts.get(uid,0))
		if uid==flagship and count==0: return uid
		var score := Tactics.production_score(uid, data, opponents, count, matchups)
		if uid == preferred: score *= 1.35
		if score>best_score:
			best_score=score
			best=uid
	return best

static var _ring_offsets := PackedVector2Array()

static func _get_ring_offsets() -> PackedVector2Array:
	if _ring_offsets.is_empty():
		var arr := PackedVector2Array()
		for ring in range(1, 7):
			for i in 12:
				arr.append(Vector2.RIGHT.rotated(TAU * i / 12.0) * ring * 75.0)
		_ring_offsets = arr
	return _ring_offsets

func building_site(data: Dictionary, blocked_site_counts: Variant = null) -> Vector2:
	var _call_log_scope = _COUNTERS.enter(18) if _COUNTERS.owner != 0 else null
	if data.get("water_bound",false): return Operations.build_spot(self,data.id)
	# The paid build limit applies to every point in this synchronous search.
	var limit_reached: bool = not battle.limit_reason(data.id, house_id, true).is_empty()
	var region = preload("res://scripts/world/build_range_preview.gd")
	var is_battle := battle is Battle
	var zones: Array = battle.cached_placement_zones(data, house_id) if is_battle else region.placement_zones(battle,data,house_id)
	var local: Rect2 = battle.cached_placement_aabb(data) if is_battle else Placement.aabb(Building.placement_poly(data))
	if not limit_reached and not zones.is_empty():
		var offsets := _get_ring_offsets()
		var map_sz: float = battle.map_size
		var lx := local.position.x; var ly := local.position.y
		var lw := local.size.x; var lh := local.size.y
		for oi in range(offsets.size()):
			var point: Vector2 = battle.snap_build_pos(base_center + offsets[oi])
			if is_battle:
				var rx0 := lx + point.x; var ry0 := ly + point.y
				if rx0 < 0.0 or ry0 < 0.0 or rx0 + lw > map_sz or ry0 + lh > map_sz: continue
				if not region.zones_allow(Rect2(rx0, ry0, lw, lh), zones): continue
			if Tactics.expansion_site_ok(battle,house_id,data,point,"",is_battle): return point
	# Packed bases can have legal cells between radial samples or beside a later building.
	var entry: Dictionary = _site_candidates.get(data.id,{})
	if entry.get("zones")!=zones or entry.get("local")!=local or entry.get("size")!=battle.map_size:
		entry={"zones":zones,"local":local,"size":battle.map_size,
			"sites":region.zone_coverage(battle,zones,local).keys()}
		if _site_candidates.size()>=16: _site_candidates.clear()
		_site_candidates[data.id]=entry
	# Cache only potential grid centers. Live fog, units, terrain, exits and
	# building collisions must still pass expansion_site_ok on every attempt.
	var sites: Array = entry.sites
	if limit_reached and blocked_site_counts != null:
		blocked_site_counts[data.id] = sites.size()
	if not sites.is_empty():
		var state: Dictionary = battle.allied_state.house_ai[house_id]
		var start := int(state.get("site_cursor",0)) % sites.size()
		if not limit_reached:
			for offset in mini(32,sites.size()):
				var point: Vector2 = Vector2(sites[(start+offset)%sites.size()])*battle.BUILD_GRID
				if Tactics.expansion_site_ok(battle,house_id,data,point,"",is_battle): return point
		state.site_cursor=(start+32)%sites.size()
	return Vector2.INF
