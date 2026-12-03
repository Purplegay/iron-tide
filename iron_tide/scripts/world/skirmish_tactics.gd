extends RefCounted
## Independent Godot policy inspired by aimd.ini's task forces, base guards and
## conditional teams. It reads current visible evidence, never grants resources.
const BASE_DEFENSE_RADIUS := 450.0
const MIX := {
	"E1": 1.0, "GGI": 1.1, "MTNK": 2.2, "FV": 1.3, "SREF": 1.5, "MGTK": 1.5, "TNKD": 1.2, "JUMPJET": 0.9,
	"INIT": 1.0, "BRUTE": 1.1, "VIRUS": 1.0, "YURI": 0.9, "YURIPR": 1.2,
	"LTNK": 2.0, "YTNK": 1.8, "TELE": 1.2, "MIND": 1.1, "CAOS": 0.8, "DISK": 1.5
}

# Applied after technology and counters, before comparing eligible products.
const PROCUREMENT := {
	"GHOST":0.0875, "IVAN":0.0875, "SREF":1.95, "MGTK":1.5, "JUMPJET":1.5, "FV":1.5,
	"APOC":1.95, "HTK":1.5, "TTNK":1.5, "ZEP":1.5,
	"LTNK":1.3, "YTNK":1.4, "TELE":1.3, "MIND":1.2, "DISK":1.5, "YURI":1.1, "YURIPR":1.4
}
const _SKIRMISH_RULES = preload("res://data/ra2/retail_skirmish.json")
const _EMERGENCY_AA_PRODUCT := {"GAWEAP":"FV", "NAWEAP":"HTK", "NAHAND":"FLAKT", "GAPILE":"JUMPJET", "YAWEAP":"YTNK", "R3S_FACT":"R3S_FROG", "R3S_BARR":"R3S_FLAK"}
const _AIR_DEF_BUILDING := {"soviet":"NAFLAK", "allied":"NASAM", "yuri":"YAGGUN", "ra3_soviet":"R3S_AA"}
const _BASE_ACCESS = preload("res://scripts/world/ai_base_access.gd")
const _BUILD_RANGE = preload("res://scripts/world/build_range_preview.gd")

static func fighter(world, unit, owner := "enemy") -> bool:
	if not is_instance_valid(unit) or not unit is Unit: return false
	var u: Unit = unit
	if u.side != owner or u._dead or u.hp <= 0.0 or u.embarked_in != null or u.is_harvester or u.is_naval or u.unit_id == "SHAD" or u.logistics.ammo_max != 0 or u.is_queued_for_deletion(): return false
	if u._has_deploy_building: return false
	var s: Dictionary = u.special
	var has_wmod := false
	if not s.is_empty():
		var s_sync := u._sk_len == s.size()
		var sf := u._special_flags
		has_wmod = (not s_sync) or (sf & Unit._SF_WEAPON_MOD) != 0
		if (not s_sync) or (sf & Unit._SF_AI_NON_FIGHTER) != 0:
			if s.has("expedition_objective") or s.has("yr_skirmish_team") or s.has("ai_oil_post") or s.has("field_convoy"): return false
			if s.get("ai_transport_reserved", false): return false
			var act = s.get("action")
			if act == "tesla_charge" or act == "allied_garrison": return false
			if u.unit_id == "BFRT" and u._anim < float(s.get("ai_crew_wait", -1.0)):
				if u.logistics.used_capacity() < u.logistics.capacity: return false
	if not has_wmod and not u._deployed and u.veteran_level < 2 and not u._has_anti_air_weapon and u.logistics.passengers.is_empty() \
		and (u._uid_flags & (Unit._UF_VARIABLE_PLATFORM | Unit._UF_NO_SHARE_OR_NATIVE)) == 0:
		return not u.weapon.is_empty() and float(u.weapon.get("damage", 0)) > 0.0
	return float(u._active_weapon().get("damage", 0)) > 0.0

static func visible_opponents(world, owner := "enemy") -> Array:
	if world is Battle and world.ai_prerequisite_scan:
		var cached_opps = world.ai_scan_opponents.get(owner)
		if cached_opps != null:
			return cached_opps
		var cached_contacts = world.ai_scan_contacts.get(owner)
		if cached_contacts != null:
			var from_contacts: Array = []
			for actor in cached_contacts:
				if actor is Unit:
					from_contacts.append(actor)
			world.ai_scan_opponents[owner] = from_contacts
			return from_contacts
	var result: Array = []
	var teams: Dictionary = BattleRequest.house_teams
	if world is Battle and not teams.is_empty():
		var w: Battle = world
		var obs_slot := BattleRequest.slot_for_side(owner)
		var vis_cells: PackedByteArray = w.fog.visible_cells.get(owner, w._empty_bytes) if w.fog != null else w._empty_bytes
		for side_name: String in teams:
			if BattleRequest.friendly(owner, side_name): continue
			for u in w._units_for_side(side_name):
				if is_instance_valid(u) and not u._dead and u.hp > 0.0 and not u.is_queued_for_deletion() and u.side == side_name and w.actor_visible_to_slot(obs_slot, owner, u, null, false, null, vis_cells):
					result.append(u)
	else:
		for u in world.units:
			if is_instance_valid(u) and not u._dead and u.hp > 0.0 and not u.is_queued_for_deletion() and BattleRequest.is_house(u.side) and not BattleRequest.friendly(owner, u.side) and world.actor_visible_to(owner, u):
				result.append(u)
	if world is Battle and world.ai_prerequisite_scan:
		world.ai_scan_opponents[owner] = result
	return result

# Land and naval orders share visibility for one synchronous house decision.
static func production_contacts(world, owner: String, contacts: Dictionary) -> Array:
	if not contacts.has("opponents"):
		contacts.opponents = visible_opponents(world, owner)
	return contacts.opponents

# Count spotted hostile airships separately from ordinary air contacts.
static func visible_kirovs(world, owner: String) -> int:
	var count := 0
	if world is Battle and world.ai_prerequisite_scan and world.ai_scan_opponents.has(owner):
		for unit in world.ai_scan_opponents[owner]:
			if unit.unit_id == "ZEP" and unit.is_air_target():
				count += 1
		return count
	var teams: Dictionary = BattleRequest.house_teams
	if world is Battle and not teams.is_empty():
		var w: Battle = world
		var obs_slot := BattleRequest.slot_for_side(owner)
		var vis_cells: PackedByteArray = w.fog.visible_cells.get(owner, w._empty_bytes) if w.fog != null else w._empty_bytes
		for side_name: String in teams:
			if BattleRequest.friendly(owner, side_name): continue
			for unit in w._units_for_side(side_name):
				if is_instance_valid(unit) and unit.unit_id == "ZEP" and not unit._dead and unit.hp > 0.0 and not unit.is_queued_for_deletion() and unit.side == side_name and unit.is_air_target() and w.actor_visible_to_slot(obs_slot, owner, unit, null, false, null, vis_cells):
					count += 1
	else:
		for unit in world.units:
			if is_instance_valid(unit) and unit.unit_id == "ZEP" and world.actor_alive(unit) and not BattleRequest.friendly(owner, unit.side) and BattleRequest.is_house(unit.side) and unit.is_air_target() and world.actor_visible_to(owner, unit):
				count += 1
	return count

static func mobile_aa_quota(kirovs: int) -> int:
	return mini(12, 2+2*kirovs) if kirovs>0 else 0

static func emergency_aa_product(world, owner: String, line, kirovs: int, counts: Dictionary, budget: float) -> String:
	if kirovs == 0: return ""
	var product: String = _EMERGENCY_AA_PRODUCT.get(line.building_id, "")
	if product.is_empty() or int(counts.get(product,0)) >= mobile_aa_quota(kirovs): return ""
	if not line.can_queue(product) or world.production_price(GameData.get_unit(product),owner) > budget: return ""
	return product

static func air_defense_order(world, owner:String, difficulty:int, owned:Array) -> String:
	var id: String = _AIR_DEF_BUILDING.get(world.roster_faction(owner), "")
	if id.is_empty(): return ""
	var count := owned.count(id)
	if not GameData.ra2_prereq_ok(id, owned, world.allied_state, owner): return ""
	var rules: Dictionary = _SKIRMISH_RULES.data
	var kirovs := visible_kirovs(world,owner)
	if kirovs > 0: return id if count < mini(int(rules.aa_limit), 2+2*kirovs) else ""
	var base_count := 0
	for oid in owned:
		if not WallArt.is_wall(GameData.get_building(str(oid))): base_count += 1
	var quota := clampi(ceili(base_count*float(rules.aa_ratio)),1,int(rules.aa_limit))
	if count >= quota or (difficulty==0 and count>=1): return ""
	var factory_id: String = world.roster_id("GAWEAP", owner)
	if quota > 2 and owned.has(factory_id): return id
	if count==0 and owned.has(factory_id) and owned.has(world.roster_id("GAREFN",owner)): return id
	if world is Battle and world.ai_prerequisite_scan and world.ai_scan_opponents.has(owner):
		for u in world.ai_scan_opponents[owner]:
			if u.is_air_target(): return id
		return ""
	var teams: Dictionary = BattleRequest.house_teams
	if world is Battle and not teams.is_empty():
		var w: Battle = world
		var obs_slot := BattleRequest.slot_for_side(owner)
		var vis_cells: PackedByteArray = w.fog.visible_cells.get(owner, w._empty_bytes) if w.fog != null else w._empty_bytes
		for side_name: String in teams:
			if BattleRequest.friendly(owner, side_name): continue
			for u in w._units_for_side(side_name):
				if is_instance_valid(u) and not u._dead and u.hp > 0.0 and not u.is_queued_for_deletion() and u.side == side_name and u.is_air_target() and w.actor_visible_to_slot(obs_slot, owner, u, null, false, null, vis_cells):
					return id
	else:
		for u in world.units:
			if is_instance_valid(u) and u.is_air_target() and world.actor_alive(u) and BattleRequest.is_house(u.side) and not BattleRequest.friendly(owner,u.side) and world.actor_visible_to(owner,u): return id
	return ""

static func committed(world, owner := "enemy") -> float:
	var total := 0.0
	var house_ai_map = world.allied_state.get("house_ai")
	if house_ai_map is Dictionary:
		var owner_state = (house_ai_map as Dictionary).get(owner)
		if owner_state is Dictionary:
			var jobs = (owner_state as Dictionary).get("construction_jobs")
			if jobs is Array:
				for job in jobs:
					total += maxf(0.0, float(job.cost) - float(job.paid))
	var bldgs: Array = world._buildings_for_side(owner) if world is Battle else world.buildings
	for b in bldgs:
		if not is_instance_valid(b) or b._dead or b.hp <= 0.0 or b.side != owner or b.is_queued_for_deletion(): continue
		if b.under_construction:
			total += b.build_cost * (1.0 - b.build_elapsed / maxf(b.build_total,0.01))
		var prod: Array = b.production
		if not prod.is_empty():
			var seen_lanes := {}
			for i in prod.size():
				var uid := str(prod[i])
				var price: float = world.production_price(GameData.get_unit(uid), owner)
				if b.Parallel.enabled(b):
					var lane_name: String = b.Parallel.lane(uid)
					if not seen_lanes.has(lane_name):
						seen_lanes[lane_name] = true
						var st: Dictionary = b.Parallel.state(b, uid)
						price = float(st.get("price", price)) - float(st.paid)
				elif i == 0:
					price = float(b.special.get("unit_price",price)) - b.production_paid
				total += maxf(0.0, price)
	if owner == "enemy":
		for job in world.enemy_struct_queue:
			total += maxf(0.0, float(job.cost) - float(job.get("paid", 0.0)))
	return total

# Expand only after the normal tech chain. Price both the building and its first
# batch against the owner's treasury, net of orders and replacement miner cash.
static func additional_factory(world, owner: String, difficulty: int, owned: Array, reserve := 0.0) -> String:
	var faction: String = world.roster_faction(owner)
	var soviet: bool = faction == "soviet"
	if not owned.has("NATECH" if soviet else world.roster_id("GATECH",owner)) or world.side_power_low(owner): return ""
	if not owned.has(world.roster_id("GAREFN",owner)): return ""
	var has_mining := faction == "yuri"
	if not has_mining:
		var pool: Array = world._units_for_side(owner) if world is Battle else world.units
		for u in pool:
			if is_instance_valid(u) and not u._dead and u.hp > 0.0 and u.side == owner and (u.is_harvester or u.unit_id == "SMIN") and not u.is_queued_for_deletion():
				has_mining = true
				break
	if not has_mining: return ""
	var available: float = world.funds_for(owner) - committed(world,owner) - reserve
	var cap := 3 if difficulty>=3 else 2
	var factory: String = world.roster_id("GAWEAP",owner)
	var barracks: String = world.roster_id("GAPILE",owner)
	if not owned.has(factory) or not owned.has(barracks): return ""
	var preferred := ""
	var smallest := cap
	var power: Dictionary = world._side_power(owner)
	var quotas: Dictionary = _SKIRMISH_RULES.data.quotas
	for idx in 2:
		var is_fac := idx == 0
		var id: String = factory if is_fac else barracks
		var count := owned.count(id)
		var q: Dictionary = quotas["factory" if is_fac else "barracks"]
		var wanted:=clampi(ceili(owned.size()*float(q.ratio)),1,int(q.limit)) if difficulty<3 else cap
		if count>=wanted or count==0 or count>=smallest or not GameData.ra2_prereq_ok(id, owned, world.allied_state, owner): continue
		var data := GameData.get_building(id)
		var product:String=world.roster_id(("HTNK" if soviet else "MTNK") if id==factory else ("E2" if soviet else "E1"),owner)
		var batch:float = world.production_price(GameData.get_unit(product),owner) * (count+1)
		var budget := float(data.cost) + batch
		var needs_power:bool = power.produced-power.drain+float(data.get("power",0))<0
		var power_id:String=world.roster_id("GAPOWR",owner)
		if needs_power: budget+=float(GameData.get_building(power_id).cost)
		if available<budget: continue
		var working := 0
		var busy := 0
		var fac_bldgs: Array = world._buildings_for_side(owner) if world is Battle else world.buildings
		for entry in fac_bldgs:
			if not is_instance_valid(entry): continue
			var line: Building = entry
			if line._dead or line.hp <= 0.0 or line.is_queued_for_deletion() or line.side != owner or line.building_id != id: continue
			if line.is_operational() and not line.production_paused() and not line.exit_blocked:
				working+=1
				if not line.production.is_empty(): busy+=1
		if working!=count or (busy<count and available<budget+float(data.cost)): continue
		preferred = power_id if needs_power else id
		smallest = count
	return preferred

# Test a duplicate factory against the existing type's actual doors. Keep its
# siblings' main exits outside the new navigation footprint as well.
static func expansion_site_ok(world, owner:String, data:Dictionary, point:Vector2, proven_limit: Variant = null, proven_zones_ok := false) -> bool:
	var zones_ok := proven_zones_ok
	if not zones_ok and world is Battle:
		var w: Battle = world
		var local := w.cached_placement_aabb(data)
		var rect := Rect2(local.position + point, local.size)
		if rect.position.x < 0.0 or rect.position.y < 0.0 or rect.end.x > w.map_size or rect.end.y > w.map_size:
			return false
		var zones := w.cached_placement_zones(data, owner)
		if not _BUILD_RANGE.zones_allow(rect, zones):
			return false
		zones_ok = true
	if not world.build_spot_ok(point,data,true,owner,null,false,proven_limit,zones_ok).ok: return false
	if not _BASE_ACCESS.placement_ok(world,owner,data,point): return false
	var did: String = data.id
	if did != "GAWEAP" and did != "NAWEAP" and did != "YAWEAP" and did != "GAPILE" and did != "NAHAND" and did != "YABRCK": return true
	var template = null
	var footprint := Placement.aabb(Building.placement_poly(data),point)
	var side_bldgs: Array = world._buildings_for_side(owner) if world is Battle else world.buildings
	for entry in side_bldgs:
		if not is_instance_valid(entry): continue
		var line: Building = entry
		if line._dead or line.hp <= 0.0 or line.is_queued_for_deletion() or line.side != owner: continue
		var bid := line.building_id
		if bid == did: template = line
		if bid != "GAWEAP" and bid != "NAWEAP" and bid != "YAWEAP" and bid != "GAPILE" and bid != "NAHAND" and bid != "YABRCK": continue
		if ProductionExit.supported(line):
			var unit_data := GameData.get_unit("BFRT" if line.building_id=="GAWEAP" else ("TELE" if line.building_id=="YAWEAP" else "GGI"))
			var port := ProductionExit.origin(line,unit_data)
			if footprint.grow(float(unit_data.radius)+PathService.CELL).has_point(port): return false
	if template==null: return true
	var product := GameData.get_unit({"GAWEAP":"BFRT","NAWEAP":"APOC","YAWEAP":"TELE","GAPILE":"GGI","NAHAND":"SHK","YABRCK":"BRUTE"}[data.id])
	var radius := float(product.radius)
	if ProductionExit.supported(template):
		var origin:Vector2 = point + (ProductionExit.origin(template,product)-template.global_position)
		var forward := ProductionExit.direction(template)
		return template._exit_position_clear(origin,radius,false,false) and template._exit_position_clear(origin+forward*PathService.CELL,radius,false,false)
	for i in 8:
		var dir:=Vector2.DOWN.rotated(i*TAU/8)
		var exit:Vector2=point+dir*(template.footprint_clearance(dir)+66.0+radius)
		if template._exit_position_clear(exit,radius,false,false) and template._exit_position_clear(exit+dir*PathService.CELL,radius,false,false): return true
	return false

static func saving_for_armour(ai, factory_id: String, reserve: float) -> bool:
	var tank := "HTNK" if ai.enemy_base == "soviet" else ("LTNK" if ai.enemy_base == "yuri" else "MTNK")
	if not ai._unit_pool.has(tank) or ai.funds - committed(ai.battle,ai.house_id) - reserve >= float(GameData.get_unit(tank).cost): return false
	var world = ai.battle
	var owner: String = ai.house_id
	var infantry := 0
	var side_units: Array = world._units_for_side(owner) if world is Battle else world.units
	for u in side_units:
		if not fighter(world, u, owner): continue
		if u.data.get("built_at") == factory_id: return false
		if AlliedAbilities.infantry(u): infantry += 1
	if infantry < 3: return false
	var side_bldgs: Array = world._buildings_for_side(owner) if world is Battle else world.buildings
	for b in side_bldgs:
		if is_instance_valid(b) and not b._dead and b.hp > 0.0 and not b.is_queued_for_deletion() and b.side == owner and b.building_id == factory_id and b.is_operational() and b.production.is_empty() and b.can_queue(tank):
			return true
	return false

static func tech_tier(uid: String) -> int:
	var tier := 1
	for requirement in GameData.ra2_prereq.get(uid, []):
		if requirement in ["TECH", "GATECH", "NATECH", "YATECH"]: return 3
		if requirement in ["RADAR", "GAAIRC", "AMRADR", "NARADR", "NAPSIS", "GADEPT", "NADEPT"]: tier = 2
	return tier

# A procurement score reads a fixed product row. Prepare only the domains
# present in this synchronous contact list; keep damage and target order live.
static func _counter_guns(data: Dictionary, airborne: bool) -> Array[Dictionary]:
	var guns: Array[Dictionary] = []
	for key in ["weapon", "anti_air_weapon", "deployed_weapon"]:
		var gun: Dictionary = data.get(key, {})
		if gun.is_empty() or (airborne and not CombatMath.can_hit_air(gun)) or (not airborne and not bool(gun.get("ra2_ag", true))): continue
		guns.append(gun)
	return guns

static func counter_score(data: Dictionary, opponents: Array) -> float:
	var n := opponents.size()
	if n == 0: return 0.0
	var sum := 0.0
	var ground: Array[Dictionary]
	var air: Array[Dictionary]
	var ground_scales := PackedFloat32Array()
	var air_scales := PackedFloat32Array()
	var ground_prism := false
	var air_prism := false
	var ground_ready := false
	var air_ready := false
	var g_cache: Dictionary = {}
	var a_cache: Dictionary = {}
	var uid := str(data.get("id", ""))
	var is_psi := uid in ["YURI", "YURIPR", "MIND"]
	var is_control := uid in ["TELE", "CAOS"]
	var control_cap := 32.0 if uid == "TELE" else 24.0
	for target in opponents:
		var airborne: bool = target.is_air_target()
		if is_psi:
			if not airborne and not AlliedAbilities.flag(target, "ImmuneToPsionics"):
				sum += 35.0 if uid == "MIND" else (28.0 if uid == "YURIPR" else 22.0)
			continue
		var guns: Array[Dictionary]
		var scales: PackedFloat32Array
		var has_prism: bool
		if airborne:
			if not air_ready:
				air = _counter_guns(data, true)
				for gun: Dictionary in air:
					air_scales.append(float(maxi(1, int(gun.get("burst", 1)))) / maxf(0.1, float(gun.get("cooldown", 1.0))))
					if str(gun.get("ra2_warhead", "")) == "RA3_PRISM": air_prism = true
				air_ready = true
			guns = air
			scales = air_scales
			has_prism = air_prism
		else:
			if not ground_ready:
				ground = _counter_guns(data, false)
				for gun: Dictionary in ground:
					ground_scales.append(float(maxi(1, int(gun.get("burst", 1)))) / maxf(0.1, float(gun.get("cooldown", 1.0))))
					if str(gun.get("ra2_warhead", "")) == "RA3_PRISM": ground_prism = true
				ground_ready = true
			guns = ground
			scales = ground_scales
			has_prism = ground_prism
		var g_cnt := guns.size()
		if g_cnt == 0: continue
		if has_prism:
			var best := 0.0
			var inv_hp := 100.0 / maxf(1.0, target.max_hp)
			for gi in range(g_cnt):
				var damage := CombatMath.full_damage(guns[gi], target.armor, {}, target.bonuses, target.ra2_armor, 0.0, target)
				var val := damage * scales[gi] * inv_hp
				if is_control: val = minf(val, control_cap)
				best = maxf(best, val)
			sum += best
		else:
			var prone := Ra2Damage.is_prone(target)
			var cache := a_cache if airborne else g_cache
			var key: String = target.ra2_armor if not target.ra2_armor.is_empty() else ("_" + target.armor)
			if prone: key = "P|" + key
			var base_dps: float
			if cache.has(key):
				base_dps = float(cache[key])
			else:
				base_dps = 0.0
				for gi in range(g_cnt):
					var d := CombatMath.full_damage(guns[gi], target.armor, {}, {}, target.ra2_armor, 0.0, target)
					var dps := d * scales[gi]
					if dps > base_dps: base_dps = dps
				cache[key] = base_dps
			var tb: Dictionary = target.bonuses
			var def_div := maxf(0.05, float(tb.get("defense_bonus", 1.0))) * maxf(0.05, float(tb.get("veteran_defense", 1.0)))
			var val := (base_dps / def_div) / maxf(1.0, target.max_hp) * 100.0
			if is_control: val = minf(val, control_cap)
			sum += val
	return sum / float(n)

static func combat_product(data: Dictionary) -> bool:
	if data.get("role") == "economy": return false
	var raw: Dictionary = GameData.ra2_source_units.get(str(data.id), {}).get("extra", {})
	if not str(raw.get("DeploysInto", "")).is_empty(): return false
	if str(data.id) in ["ENGINEER", "SENGINEER", "YENGINEER", "SPY"]: return false
	for key in ["weapon", "anti_air_weapon", "deployed_weapon"]:
		if float(data.get(key, {}).get("damage", 0)) > 0: return true
	return false

static func production_score(uid: String, data: Dictionary, opponents: Array, count: int, scores: Dictionary = {}) -> float:
	if not scores.has(uid): scores[uid] = counter_score(data, opponents)
	var matchup: float = scores[uid]
	var weight := float(MIX.get(uid, 1.0)) + 0.5 * (tech_tier(uid) - 1)
	if data.get("role") == "air" and count == 0: weight += 2.0
	return (weight + 1.5 * matchup) * float(PROCUREMENT.get(uid, 1.0)) / (1.0 + count * 0.65)

static func production(ai, factory_id := "", reserve := 0.0, line = null, kirovs := 0, batch: Dictionary = {}) -> Dictionary:
	var world = ai.battle
	var available := maxf(0.0, ai.funds - committed(world,ai.house_id) - reserve)
	# One synchronous shopping pass can visit the same line twice. Visibility
	# and matchup scores are stable during the pass; the caller advances counts
	# only after a successful enqueue. Funds and queue eligibility are read live.
	if batch.is_empty():
		batch.opponents = visible_opponents(world,ai.house_id)
		batch.scores = {}
		var initial := {}
		var owner_h: String = ai.house_id
		var own_units: Array = world._units_for_side(owner_h) if world is Battle else world.units
		for entry in own_units:
			if not is_instance_valid(entry): continue
			var u: Unit = entry
			if not u._dead and u.hp > 0.0 and not u.is_queued_for_deletion() and u.side == owner_h:
				initial[u.unit_id] = int(initial.get(u.unit_id, 0)) + 1
		var own_bldgs: Array = world._buildings_for_side(owner_h) if world is Battle else world.buildings
		for entry in own_bldgs:
			if not is_instance_valid(entry): continue
			var b: Building = entry
			if b._dead or b.hp <= 0.0 or b.is_queued_for_deletion() or b.side != owner_h: continue
			for uid in b.production: initial[uid] = int(initial.get(uid, 0)) + 1
		batch.counts = initial
	var counts: Dictionary = batch.counts
	if line != null:
		var urgent := emergency_aa_product(world,ai.house_id,line,kirovs,counts,available)
		if urgent in ai._unit_pool: return {"uid":urgent, "producer":line}
		if counts.has("BFRT") and line.building_id == "GAPILE" and "E1" in ai._unit_pool and line.can_queue("E1") and available >= world.production_price(GameData.get_unit("E1"), ai.house_id):
			if preload("res://scripts/world/skirmish_fortress_crew.gd").needs_riflemen(world, ai.house_id):
				return {"uid":"E1", "producer":line}
	var best := {}
	var best_score := -INF
	var preferred:String=ai.ai_state.get("preferred_recruit","")
	var products: Array = line.buildable if line != null else ai._unit_pool
	for uid: String in products:
		if not ai._unit_pool.has(uid): continue
		var data := GameData.get_unit(uid)
		# Harvesters and MCVs have dedicated procurement orders and caps.
		if not combat_product(data): continue
		if world.production_price(data, ai.house_id) > available: continue
		var producer = null
		var cand_bldgs: Array = [line] if line != null else (world._buildings_for_side(ai.house_id) if world is Battle else world.buildings)
		for entry in cand_bldgs:
			if not is_instance_valid(entry): continue
			var b: Building = entry
			if b._dead or b.hp <= 0.0 or b.is_queued_for_deletion() or b.side != ai.house_id: continue
			if not factory_id.is_empty() and b.building_id != factory_id: continue
			if not b.is_operational() or not b.can_queue(uid): continue
			if b.production.size() < 2 and (producer == null or b.production.size() < producer.production.size()): producer = b
		if producer == null: continue
		var score := production_score(uid, data, batch.opponents, int(counts.get(uid, 0)), batch.scores)
		if uid==preferred:score*=1.25
		score /= 1.0 + producer.production.size() * 0.5
		if score > best_score:
			best_score = score
			best = {"uid": uid, "producer": producer}
	return best

## Check the actual blast origin against current ownership, including remote bases.
static func unsafe_demo_site(world, side: String, point: Vector2) -> bool:
	var warhead := str(preload("res://scripts/core/yr_death_rules.gd").data().weapons.DEMOBOMB.warhead)
	for b in world.buildings:
		if not world.actor_alive(b) or not BattleRequest.friendly(b.side,side): continue
		var distance: float = point.distance_to(b.global_position)
		if distance <= BASE_DEFENSE_RADIUS: return true
		var clearance: float = b.footprint_clearance(b.global_position.direction_to(point))
		if Ra2Damage.in_spread(distance - clearance, warhead): return true
	return false

static func base_threat(ai):
	var best = null
	var opponents := visible_opponents(ai.battle,ai.house_id)
	if opponents.is_empty(): return null
	var positions := PackedVector2Array()
	var side_bldgs: Array = ai.battle._buildings_for_side(ai.house_id) if ai.battle is Battle else ai.battle.buildings
	for building in side_bldgs:
		if is_instance_valid(building) and not building._dead and building.hp > 0.0 and not building.is_queued_for_deletion() and building.side == ai.house_id:
			positions.append(building.global_position)
	var nearest := BASE_DEFENSE_RADIUS * BASE_DEFENSE_RADIUS
	for opponent in opponents:
		var origin: Vector2 = opponent.global_position
		for point in positions:
			var distance := origin.distance_squared_to(point)
			if distance < nearest:
				nearest = distance
				best = opponent
	return best

static func attack_position(ai, army: Array) -> Vector2:
	var objective_state:Dictionary=ai.battle.allied_state.get("expedition_task",{})
	if objective_state.has("counter_point") and not BattleRequest.friendly("ally",ai.house_id):
		return objective_state.counter_point
	var best := -INF
	# This fallback is the known opposing starting region, not hidden actor data.
	var result: Vector2 = ai.objective()
	var center: Vector2 = ai.rally
	if not army.is_empty():
		center=Vector2.ZERO
		for unit in army: center+=unit.global_position
		center/=army.size()
	var fighters: Array = []
	for u in army:
		if fighter(ai.battle, u, ai.house_id): fighters.append(u)
	var world = ai.battle
	if world is Battle:
		var visible_targets: Array = ai.Operations.targets(ai)
		for target in visible_targets:
			var is_bldg := target is Building
			var priority := 30.0
			if is_bldg:
				priority = 90.0
				if target.is_refinery(): priority = 120.0
				elif target.building_id in ["GAWEAP", "NAWEAP", "YAWEAP"]: priority = 130.0
				elif target.building_id in ["GAWEAT", "GACSPH", "NAMISL", "NAIRON", "YAGNTC", "YAPPET"]: priority = 180.0
			elif target.is_harvester: priority = 110.0
			priority += 15.0 * (1.0 - target.hp / maxf(1.0, target.max_hp))
			var distance: float = center.distance_to(target.global_position)
			priority -= distance / 30.0
			if is_bldg and distance <= 12.0 * Ra2Damage.PX_PER_CELL: priority += 100.0
			if priority > best:
				var can_hit := false
				for u in fighters:
					if u.attack_domain_valid(target):
						can_hit = true
						break
				if not can_hit: continue
				best = priority
				result = target.global_position
		return result
	var owner: String = ai.house_id
	var groups: Array[Array] = [world.units, world.buildings]
	for actors in groups:
		for target in actors:
			if not is_instance_valid(target): continue
			var is_bldg := target is Building
			if is_bldg and (target as Building).is_wall_type: continue
			if target._dead or target.hp <= 0.0 or target.is_queued_for_deletion(): continue
			if not BattleRequest.is_house(target.side) or BattleRequest.friendly(owner, target.side) or not world.actor_visible_to(owner, target): continue
			var priority := 30.0
			if is_bldg:
				priority = 90.0
				if target.is_refinery(): priority = 120.0
				elif target.building_id in ["GAWEAP", "NAWEAP", "YAWEAP"]: priority = 130.0
				elif target.building_id in ["GAWEAT", "GACSPH", "NAMISL", "NAIRON", "YAGNTC", "YAPPET"]: priority = 180.0
			elif target.is_harvester: priority = 110.0
			priority += 15.0 * (1.0 - target.hp / maxf(1.0, target.max_hp))
			var distance: float = center.distance_to(target.global_position)
			priority -= distance / 30.0
			if is_bldg and distance <= 12.0 * Ra2Damage.PX_PER_CELL: priority += 100.0
			if priority > best:
				# Scores cannot improve after this point. Resolve expensive weapon,
				# disguise and visibility eligibility only for a potential new winner.
				var can_hit := false
				for u in fighters:
					if u.attack_domain_valid(target):
						can_hit = true
						break
				if not can_hit: continue
				best = priority
				result = target.global_position
	return result
