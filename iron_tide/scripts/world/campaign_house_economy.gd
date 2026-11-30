extends RefCounted
## Per-house enemy treasuries, retail BaseNodes (NodeCount) rebuilding,
## and ALL07 AISlaveMinerNumber auto-replacement for YR campaign missions.

const DATA = preload("res://data/maps/campaign_base_nodes.json")
const ACCOUNT_PREFIX := "camp_house/"
const REBUILD_INTERVAL := 3.0
const MINER_CHECK_INTERVAL := 8.0
const ALL07_MINER_QUOTA := 2

static func uses_house_accounts(world) -> bool:
	if world.skirmish: return false
	return str(world.mission.get("id", "")) in ["yr_allied_first", "yr_hollywood", "yr_allied_finale"]

static func account(house: String) -> String:
	return ACCOUNT_PREFIX + house

static func ensure(world) -> Dictionary:
	var accounts: Dictionary = world.allied_state.get_or_add("campaign_house_accounts", {})
	if not accounts.is_empty(): return accounts
	var mid := str(world.mission.get("id", ""))
	var spec: Dictionary = DATA.data.get(mid, {})
	for house in spec.get("credits", {}):
		if mid == "yr_allied_finale" and house == "Yuri3": continue
		accounts[ACCOUNT_PREFIX + str(house)] = float(spec.credits[house])
	sync_enemy_funds(world)
	return accounts

static func sync_enemy_funds(world) -> void:
	var accounts: Dictionary = world.allied_state.get("campaign_house_accounts", {})
	if accounts.is_empty(): return
	var total := 0.0
	for amount in accounts.values():
		total += float(amount)
	world.enemy_funds = total

static func house_of_actor(world, actor) -> String:
	var mid := str(world.mission.get("id", ""))
	if mid == "yr_allied_first":
		return str(actor.special.get("allied_first_room", "Confederation"))
	if mid == "yr_hollywood":
		return str(actor.special.get("hollywood_house", "YuriCountry"))
	if mid == "yr_allied_finale":
		return str(actor.special.get("allied_finale_room", "YuriCountry"))
	return ""

static func economy_owner(world, actor) -> String:
	if actor.side != "enemy" or not uses_house_accounts(world): return actor.side
	var house := house_of_actor(world, actor)
	if str(world.mission.get("id", "")) == "yr_allied_finale" and house == "Yuri3" and world.allied_state.has("allied_finale"):
		return world.AlliedFinale.Branches.THIRD_ACCOUNT
	var accounts := ensure(world)
	var key := ACCOUNT_PREFIX + house
	if not accounts.has(key):
		var fallback := "Confederation" if str(world.mission.get("id", "")) == "yr_allied_first" else "YuriCountry"
		key = ACCOUNT_PREFIX + fallback
		if not accounts.has(key): accounts[key] = 0.0
	return key

static func has_account(world, owner_side: String) -> bool:
	return owner_side.begins_with(ACCOUNT_PREFIX) and ensure(world).has(owner_side)

static func funds(world, owner_side: String) -> float:
	return float(ensure(world).get(owner_side, 0.0))

static func credit(world, owner_side: String, amount: float) -> void:
	var accounts := ensure(world)
	if not accounts.has(owner_side): accounts[owner_side] = 0.0
	accounts[owner_side] = float(accounts[owner_side]) + amount
	sync_enemy_funds(world)

static func spend(world, owner_side: String, amount: float) -> bool:
	var accounts := ensure(world)
	if not accounts.has(owner_side) or amount < 0.0 or float(accounts[owner_side]) + 0.000001 < amount:
		return false
	accounts[owner_side] = maxf(0.0, float(accounts[owner_side]) - amount)
	sync_enemy_funds(world)
	return true

static func _node_center(node: Dictionary, def: Dictionary) -> Vector2:
	var at := Vector2(float(node.uv[0]), float(node.uv[1])) * 55.0
	var dims := str(def.get("foundation", "1x1")).to_lower().split("x")
	if dims.size() == 2:
		at += Vector2(1 - int(dims[1]), int(dims[0]) - 1) * 27.5
	return at

static func _belongs(world, b, mid: String, house: String) -> bool:
	if not world.actor_alive(b) or b.side != "enemy": return false
	if mid == "yr_hollywood":
		return str(b.special.get("hollywood_house", "")) == house
	if mid == "yr_head_games":
		var wing := -1 if house == "BadGuy1 House" else (0 if house == "BadGuy2 House" else 1)
		return int(b.special.get("head_games_wing", -1)) == wing
	if mid == "yr_allied_finale":
		return str(b.special.get("allied_finale_room", "")) == house
	return false

static func _tag_rebuilt(world, b, mid: String, house: String) -> void:
	if mid == "yr_hollywood":
		b.special.hollywood_house = house
	elif mid == "yr_head_games":
		var wing := -1 if house == "BadGuy1 House" else (0 if house == "BadGuy2 House" else 1)
		world.HeadGames.assign_wing(b, wing)
	elif mid == "yr_allied_finale":
		b.special.allied_finale_room = house
	b.refresh_house_color()

static func _house_can_rebuild(world, mid: String, house: String) -> bool:
	if mid == "yr_hollywood":
		var hs: Dictionary = world.allied_state.get("hollywood", {})
		if hs.get("withdrawals", {}).has(house): return false
		return world.buildings.any(func(b): return _belongs(world, b, mid, house) and b.building_id == "YACNST" and b.is_operational())
	if mid == "yr_head_games":
		var wing := -1 if house == "BadGuy1 House" else (0 if house == "BadGuy2 House" else 1)
		if wing >= 0 and world.allied_state.has("head_games_freed_%d" % wing): return false
		if world.allied_state.has("s07_no_yard_%d" % wing): return false
		var yard_id := "YACNST" if wing == -1 else ("NACNST" if wing == 0 else "GACNST")
		return world.buildings.any(func(b): return _belongs(world, b, mid, house) and b.building_id == yard_id and b.is_operational())
	if mid == "yr_allied_finale":
		var af: Dictionary = world.allied_state.get("allied_finale", {})
		if not af.get("south_ai_enabled", false): return false
		if house == "Yuri2" and af.get("base_defense_driver", false) and not af.get("africa_hostile", false): return false
		return world.buildings.any(func(b): return _belongs(world, b, mid, house) and b.building_id == "YACNST" and b.is_operational())
	return false

static func _account_for_rebuild(world, mid: String, house: String) -> String:
	if mid == "yr_head_games":
		var wing := -1 if house == "BadGuy1 House" else (0 if house == "BadGuy2 House" else 1)
		return world.HeadEconomy.account(wing)
	return ACCOUNT_PREFIX + house

static func tick_base_nodes(world, elapsed: float) -> void:
	if world.skirmish or world.ended or elapsed <= 0.0: return
	var mid := str(world.mission.get("id", ""))
	var spec: Dictionary = DATA.data.get(mid, {})
	var house_nodes: Dictionary = spec.get("nodes", {})
	if house_nodes.is_empty(): return
	var left := float(world.allied_state.get("campaign_rebuild_wait", REBUILD_INTERVAL)) - elapsed
	if left > 0.0:
		world.allied_state.campaign_rebuild_wait = left
		return
	world.allied_state.campaign_rebuild_wait = REBUILD_INTERVAL
	if uses_house_accounts(world): ensure(world)
	for house in house_nodes:
		if not _house_can_rebuild(world, mid, str(house)): continue
		if world.buildings.any(func(b): return _belongs(world, b, mid, str(house)) and b.under_construction):
			continue
		var acct := _account_for_rebuild(world, mid, str(house))
		for node in house_nodes[house]:
			if not bool(node.get("inside", false)): continue
			var nid := str(node.id)
			var def: Dictionary = GameData.get_building(nid)
			if def.is_empty(): continue
			var at := _node_center(node, def)
			if world.buildings.any(func(b): return world.actor_alive(b) and b.building_id == nid and b.position.distance_to(at) < 28.0):
				continue
			var cost := float(def.get("cost", 0))
			if cost > 0.0 and world.funds_for(acct) < cost: continue
			if not world.build_spot_ok(at, def, true, "enemy", null, true).ok: continue
			var b = world._place_building(nid, "enemy", at, false, false, true)
			if b == null: break
			_tag_rebuilt(world, b, mid, str(house))
			if mid == "yr_head_games" and nid == "GAWALL":
				b.special.native_wall_pitch = 55
			break

static func tick_all07_slave_miners(world, elapsed: float) -> void:
	if world.skirmish or world.ended or elapsed <= 0.0 or str(world.mission.get("id", "")) != "yr_allied_finale":
		return
	var af: Dictionary = world.allied_state.get("allied_finale", {})
	if not af.get("south_ai_enabled", false): return
	var left := float(af.get("miner_check_wait", MINER_CHECK_INTERVAL)) - elapsed
	if left > 0.0:
		af.miner_check_wait = left
		return
	af.miner_check_wait = MINER_CHECK_INTERVAL
	ensure(world)
	for room in ["YuriCountry", "Yuri2"]:
		if room == "Yuri2" and af.get("base_defense_driver", false) and not af.get("africa_hostile", false):
			continue
		var miners := 0
		for u in world.units:
			if world.actor_alive(u) and u.side == "enemy" and u.unit_id == "SMIN" and str(u.special.get("allied_finale_room", "")) == room:
				miners += 1
		var factory = null
		for b in world.buildings:
			if not world.actor_alive(b) or b.side != "enemy" or str(b.special.get("allied_finale_room", "")) != room:
				continue
			if b.building_id == "YAREFN": miners += 1
			elif b.building_id == "YAWEAP":
				for q in b.production:
					if str(q) == "SMIN": miners += 1
				if factory == null and b.is_operational() and b.production.is_empty():
					factory = b
		if miners < ALL07_MINER_QUOTA and factory != null and factory.buildable.has("SMIN"):
			factory.enqueue("SMIN")
