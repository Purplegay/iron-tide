extends RefCounted

const Tactics = preload("res://scripts/world/skirmish_tactics.gd")
const STATION := "C4GDI_MINING_STATION"
const RANGE := 300.0
const HOSTILE_BUILDING_CLEARANCE := 520.0
const HOSTILE_HOME_CLEARANCE := 720.0
const CYCLE := 4.0
const LOAD_AT := 2.0
const TRIP_VALUE := {"ore":200.0,"gems":300.0}
const EXPANSION_DELAY := 28.0

static func has_mines(world) -> bool:
	# A depleted field is still a mine map, including when its overlays disappear.
	if world.allied_state.get("cnc4_mine_map",false): return true
	if world.get_meta("cnc4_ore_revision",-1)==world.radar_ore_struct_revision: return false
	world.set_meta("cnc4_ore_revision",world.radar_ore_struct_revision)
	for node in world.get_tree().get_nodes_in_group("resource_nodes"):
		if world.is_ancestor_of(node) and not node.is_queued_for_deletion():
			world.allied_state["cnc4_mine_map"] = true
			return true
	return false

static func usable(node) -> bool:
	return is_instance_valid(node) and not node.is_queued_for_deletion() and not node.is_empty() and node.amount > (1.0 if node.native_variant >= 0 else 0.0)

static func target(world, point: Vector2):
	var best = null
	var score := INF
	for node in world.ore_neighborhood.nearby(point,RANGE):
		if not usable(node): continue
		var distance := point.distance_squared_to(node.global_position)
		if distance > RANGE*RANGE: continue
		if node.resource_kind=="gems": distance -= RANGE*RANGE
		if distance < score:
			score = distance
			best = node
	return best

static func selected_station(world):
	var b = world.selected_building
	if is_instance_valid(b) and world.selected_units.is_empty() and b.side == "ally" and b.building_id == STATION and AlliedAbilities.alive(b): return b
	return null

static func pointer(world, point: Vector2) -> Dictionary:
	var b = selected_station(world)
	if b == null or not world.position_visible_to("ally", point): return {}
	var ore = world._pick_node_at(point, "resource_nodes")
	if ore == null: return {}
	if not b.is_operational() or b.under_construction: return {"reason":"采集站尚未就绪"}
	if not usable(ore): return {"reason":"矿点已耗尽"}
	if b.global_position.distance_squared_to(ore.global_position) > RANGE * RANGE:
		return {"reason":"矿点超出采集站范围"}
	return {"reason":"", "pos":ore.global_position}

static func next_ore(world, b, state: Dictionary):
	if state.has("priority"):
		var point: Vector2 = state.priority
		if b.global_position.distance_squared_to(point) <= RANGE * RANGE:
			for ore in world.ore_neighborhood.nearby(point, 1.0):
				if usable(ore) and ore.global_position.is_equal_approx(point): return ore
		state.erase("priority")
	return target(world, b.global_position)

static func site_reason(world, point: Vector2, side: String) -> String:
	if target(world,point)==null: return "300 范围内没有可采矿藏"
	if world.fog != null and not world.position_visible_to(side, point):
		return "该区域处于战争迷雾中，请先侦察取得视野"
	for b in world._buildings_for_side(side):
		if AlliedAbilities.alive(b) and b.building_id == STATION and b.global_position.distance_squared_to(point) < RANGE * RANGE:
			return "与己方采集站距离不足 300"
	return ""

static func load_ore(node, remaining := INF) -> float:
	if not usable(node): return 0.0
	var value := GameData.resource_value(node.resource_kind)
	if value<=0: return 0.0
	var capacity := minf(remaining,float(TRIP_VALUE.get(node.resource_kind,200.0)))/value
	if node.native_variant>=0:
		var stages := minf(floorf(capacity),node.amount-1.0)
		var taken: float = node.extract(stages)
		if node.amount==1.0: node.extract(1.0)
		return taken*value
	return node.extract(capacity)*value

static func tick_station(b, seconds: float) -> void:
	if not AlliedAbilities.alive(b) or not b.is_operational() or b.under_construction: return
	var world = b.battle
	if DisplayServer.get_name()!="headless" and not b.has_node("MiningDrone"):
		var drone = preload("res://scripts/world/cnc4_mining_drone.gd").new()
		drone.name = "MiningDrone"
		b.add_child(drone)
	var state: Dictionary = b.special.get_or_add("cnc4_mining",{})
	if state.get("side",b.side)!=b.side: state.clear()
	state.side = b.side
	while seconds>0.000001:
		if not state.has("destination"):
			var wait := minf(seconds,float(state.get("retry",0.0)))
			seconds -= wait
			state.retry = float(state.get("retry",0.0))-wait
			if seconds<=0.0: break
			var node = next_ore(world, b, state)
			if node==null:
				state.retry = 1.0
				break
			state.destination = node.global_position
			state.kind = node.resource_kind
			state.elapsed = 0.0
			state.cargo = 0.0
		var step := minf(seconds,CYCLE-float(state.elapsed))
		var before := float(state.elapsed)
		state.elapsed = before+step
		seconds -= step
		if before<LOAD_AT and state.elapsed>=LOAD_AT:
			for ore in world.ore_neighborhood.nearby(state.destination,1.0):
				if ore.global_position.is_equal_approx(state.destination) and ore.resource_kind==state.kind:
					state.cargo = load_ore(ore)
					break
			# A single vein can be split into many small adjacent overlay cells.
			var limit := float(TRIP_VALUE.get(state.kind,200.0))
			if state.cargo>0 and state.cargo<limit:
				for ore in world.ore_neighborhood.nearby(state.destination,130.0):
					if ore.resource_kind!=state.kind or ore.global_position.distance_squared_to(state.destination)>130.0*130.0: continue
					if b.global_position.distance_squared_to(ore.global_position)>RANGE*RANGE: continue
					state.cargo += load_ore(ore,limit-state.cargo)
					if state.cargo>=limit-0.00001: break
		if state.elapsed<CYCLE: break
		var payment := float(state.cargo)
		state.erase("destination")
		state.cargo = 0.0
		if payment>0.0:
			state.delivered = float(state.get("delivered",0.0))+payment
			world.credit_income(world.economy_owner(b),payment,false,true)
			if b.side=="ally": Effects.spawn_text(b.global_position,"+%d" % int(payment),Color.GOLD)

static func tick_mobile(u, seconds: float) -> void:
	var world = u._battle_world()
	if not is_instance_valid(world) or not world.skirmish or u.embarked_in!=null or world.paused or world.ended or world.get_tree().paused: return
	var elapsed := float(u.special.get("cnc4_mobile_supply",0.0))+seconds
	var pulses := floori(elapsed/2.0)
	u.special["cnc4_mobile_supply"] = elapsed-2.0*pulses
	if pulses>0: world.credit_income(world.economy_owner(u),30*pulses,true)

static func _hostile_homes(world, side: String) -> Array[Vector2]:
	var out: Array[Vector2] = []
	var starts := BattleRequest.Houses.starts(world.map_layout(), world.map_size)
	var count := maxi(2, BattleRequest.skirmish_config.get("houses", []).size())
	for i in count:
		var other := BattleRequest.Houses.id(i)
		if BattleRequest.friendly(side, other) or world.house_defeated(other): continue
		var slot := BattleRequest.house_spawn(i)
		if slot >= 0 and slot < starts.size():
			out.append(starts[slot])
	return out

static func _has_friendly_presence(world, side: String, point: Vector2, radius: float) -> bool:
	var r2 := radius * radius
	for b in world._buildings_for_side(side):
		if AlliedAbilities.alive(b) and b.global_position.distance_squared_to(point) <= r2:
			return true
	for u in world.units:
		if not AlliedAbilities.alive(u) or u.embarked_in != null or not BattleRequest.friendly(side, u.side): continue
		if world.SUPPORT_FLIGHTS_SET.has(u.unit_id) or u._is_missile_unit: continue
		if u.global_position.distance_squared_to(point) <= r2:
			return true
	return false

static func _near_hostile_building(world, side: String, point: Vector2) -> bool:
	for b in world.buildings:
		if not AlliedAbilities.alive(b) or b.side == "neutral" or BattleRequest.friendly(side, b.side): continue
		var clear := HOSTILE_BUILDING_CLEARANCE + float(b.radius)
		if b.global_position.distance_squared_to(point) < clear * clear:
			return true
	return false

static func _point_near_zones(point: Vector2, zones: Array, extra: float) -> bool:
	for zone in zones:
		var zr: Rect2 = zone["rect"]
		var reach: float = float(zone["distance"]) + extra
		if point.x >= zr.position.x - reach and point.x <= zr.position.x + zr.size.x + reach \
			and point.y >= zr.position.y - reach and point.y <= zr.position.y + zr.size.y + reach:
			return true
	return false

static func _nearest_zone_center(point: Vector2, zones: Array, fallback: Vector2) -> Vector2:
	var best := fallback
	var best_d2 := INF
	for zone in zones:
		var c: Vector2 = (zone["rect"] as Rect2).get_center()
		var d2 := point.distance_squared_to(c)
		if d2 < best_d2:
			best_d2 = d2
			best = c
	return best

static func expansion_site(ai) -> Vector2:
	var world = ai.battle
	var side: String = ai.house_id
	var data := GameData.get_building(STATION)
	var zones: Array = world.cached_placement_zones(data, side)
	if zones.is_empty():
		return Vector2.INF
	var stations := []
	for b in world._buildings_for_side(side):
		if AlliedAbilities.alive(b) and b.building_id==STATION: stations.append(b.global_position)
	var enemy_homes := _hostile_homes(world, side)
	var home: Vector2 = ai.base_center
	var candidates := []
	for node in preload("res://scripts/world/skirmish_economy.gd").known_ore(ai):
		if not usable(node): continue
		var p: Vector2 = node.global_position
		if not _point_near_zones(p, zones, RANGE + 90.0): continue
		if stations.any(func(site): return site.distance_squared_to(p)<=RANGE*RANGE): continue
		var home_d2 := home.distance_squared_to(p)
		var in_enemy_zone := false
		for eh in enemy_homes:
			var eh_d2 := eh.distance_squared_to(p)
			if eh_d2 <= HOSTILE_HOME_CLEARANCE * HOSTILE_HOME_CLEARANCE or eh_d2 < home_d2 * 0.85:
				if not _has_friendly_presence(world, side, p, RANGE + 150.0):
					in_enemy_zone = true
					break
		if in_enemy_zone: continue
		candidates.append(p)
	candidates.sort_custom(func(a,b): return home.distance_squared_to(a)<home.distance_squared_to(b))
	var tried := []
	for p: Vector2 in candidates:
		if tried.any(func(prev): return prev.distance_squared_to(p)<150.0*150.0): continue
		tried.append(p)
		var anchor := _nearest_zone_center(p, zones, home)
		var heading := p.angle_to_point(anchor)
		for radius in [165.0,245.0,285.0]:
			for index in 8:
				var point: Vector2 = world.snap_build_pos(p+Vector2.from_angle(heading+index*PI/4.0)*radius)
				if not _near_hostile_building(world, side, point) and world.build_spot_ok(point,data,true,side).ok: return point
		if tried.size()>=12: break
	return Vector2.INF

static func plan(ai) -> Vector2:
	var world = ai.battle
	if not has_mines(world) or not world.structure_production_block_reason(STATION,ai.house_id).is_empty(): return Vector2.INF
	if ai.ai_state.get("mining_delay",0.0)>0.0: return Vector2.INF
	var site := expansion_site(ai)
	if not site.is_finite(): ai.ai_state.mining_delay = 6.0
	return site

static func ai_tick(ai, delta: float) -> void:
	var state: Dictionary = ai.ai_state
	state.mining_delay = maxf(0.0,float(state.get("mining_delay",0.0))-BattleClock.native_delta(delta))
	state.resource_orders = float(state.get("resource_orders",0.0))-BattleClock.native_delta(delta)
	if state.resource_orders<=0.0:
		state.resource_orders = 2.0
		var cnc4_ai = preload("res://scripts/world/cnc4_skirmish_ai.gd")
		if cnc4_ai.can_collect_crystals(ai):
			secure_resources(ai)
		var cur_tier := Cnc4Progression.tech_tier(ai.battle,ai.house_id)
		if cur_tier < 3 and cnc4_ai.can_research_tier(ai, cur_tier + 1):
			Cnc4Progression.start_research(ai.battle,ai.house_id)

static func single_build(ai) -> void:
	var world = ai.battle
	if world.enemy_struct_ready.has(STATION):
		var site := expansion_site(ai)
		if site.is_finite() and world.deliver_ready_structure(STATION,ai.house_id,site)!=null:
			ai.ai_state.mining_delay = preload("res://scripts/world/cnc4_skirmish_ai.gd").mining_expansion_delay(ai.difficulty)
		elif not site.is_finite():
			world.enemy_struct_ready.erase(STATION)
			world.credit_side(ai.house_id,GameData.get_building(STATION).cost,true)
		return
	if not world.structure_jobs("building",ai.house_id).is_empty(): return
	if ai.funds-Tactics.committed(world,ai.house_id)>=GameData.get_building(STATION).cost and plan(ai).is_finite():
		world.request_structure(STATION,ai.house_id)

static func secure_resources(ai) -> void:
	var world = ai.battle
	var side: String = ai.house_id
	var ground: Dictionary = Cnc4Progression._root(world).get("supply_ground",{})
	var free := []
	var courier = null
	for u in world.units:
		if not AlliedAbilities.alive(u) or u.side!=side or u.embarked_in!=null or u.unit_id in Cnc4Progression.CRAWLER_MCVS: continue
		if u.special.has("cnc4_crystal") and ground.get("homes",{}).has(side):
			ai._army.erase(u)
			if not u.special.has("mine_return") or not u.has_move_order: u.ai_order("move",ground.homes[side],false)
			u.special.mine_return = true
			continue
		u.special.erase("mine_return")
		if u.special.has("mine_pickup"):
			if (u.has_move_order or u.special.has("ai_dispatch_pending")) and ground.get("drops",[]).any(func(d): return d.pos==u.special.mine_pickup and d.kind in ["blue","green"]):
				courier = u
				continue
			u.special.erase("mine_pickup")
		if not u.has_move_order and not u.special.has("ai_dispatch_pending") and not is_instance_valid(u.attack_target) and Tactics.fighter(world,u,side) and not u.repairing and not u.special.has("action"):
			free.append(u)
	if free.is_empty(): return
	for b in world._buildings_for_side(side):
		if not AlliedAbilities.alive(b) or b.building_id!=STATION: continue
		if b.global_position.distance_squared_to(ai.base_center)<RANGE*RANGE: continue
		var guarded := false
		var threat := false
		for other in world.units:
			if not AlliedAbilities.alive(other): continue
			if other.side==side and other.has_move_order and other.attack_move and other.move_target.distance_squared_to(b.global_position)<120.0*120.0:
				guarded=true
				break
			if b.global_position.distance_squared_to(other.global_position)>RANGE*RANGE: continue
			if other.side==side and Tactics.fighter(world,other,side): guarded=true
			elif not BattleRequest.friendly(side,other.side) and world.actor_visible_to(side,other): threat=true
		if threat and not guarded:
			var guard = free.pop_back()
			ai._army.erase(guard)
			guard.ai_order("move",b.global_position,true)
			if free.is_empty(): return
	if courier!=null or not ground.get("homes",{}).has(side): return
	var best := INF
	var point := Vector2.INF
	for drop in ground.drops:
		if not drop.kind in ["blue","green"] or not world.position_explored_by(side,drop.pos): continue
		for u in free:
			var distance: float = u.global_position.distance_squared_to(drop.pos)
			if distance<best:
				point = drop.pos
				courier = u
				best = distance
	if courier!=null:
		ai._army.erase(courier)
		courier.special.mine_pickup = point
		courier.ai_order("move",point,false)


