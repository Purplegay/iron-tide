extends RefCounted
## Skirmish reinforcement delivery for Pair-6 faction-signature heroes:
##   - TNKD (钨锋): Germans -> instant on GAWEAP; other Allied -> GAWEAP + GAAIRC + 3 paid Allied combat vehicles.
##   - TERROR (燃芯): Confederation -> instant on NAHAND; other Soviet -> NAHAND + NARADR + 5 paid Soviet combat infantry.
const KEY := "pair6_reinforcements"
const R := preload("res://scripts/units/expansion_rules.gd")
const ALLIED_COUNTRIES := ["Americans", "British", "French", "Germans", "Alliance"]
const SOVIET_COUNTRIES := ["Russians", "Confederation", "Africans", "Arabs"]
const ALLY_VEH_GOAL := 3
const ALLY_INF_GOAL := 5

static func country_id_for_side(world, side: String) -> String:
	if world == null:
		return ""
	var raw := ""
	if side == "ally":
		var houses: Array = BattleRequest.skirmish_config.get("houses", [])
		if not houses.is_empty():
			raw = str(houses[0].get("country", ""))
		if raw.is_empty():
			raw = str(BattleRequest.skirmish_config.get("country", "美国"))
	else:
		return ""
	for row: Dictionary in GameData.ra2_countries:
		if str(row.get("id", "")) == raw or str(row.get("display", "")) == raw:
			return str(row.get("id", ""))
	return raw

static func hero_side_allowed(hero_id: String, country_id: String) -> bool:
	if hero_id == "TNKD":
		return country_id in ALLIED_COUNTRIES
	if hero_id == "TERROR":
		return country_id in SOVIET_COUNTRIES
	return false

static func is_native_country(hero_id: String, country_id: String) -> bool:
	return (hero_id == "TNKD" and country_id == "Germans") or (hero_id == "TERROR" and country_id == "Confederation")

static func _state(world) -> Dictionary:
	return world.allied_state.get_or_add(KEY, {})

static func _row(world, hero_id: String, side: String) -> Dictionary:
	var key := "%s:%s" % [hero_id, side]
	return _state(world).get_or_add(key, {"count": 0, "pending": false, "deployed": false, "retry": 0.0, "origin": Vector2.INF})

static func _active_building(world, side: String, bid: String):
	for b in world.buildings:
		if AlliedAbilities.alive(b) and b.side == side and b.building_id == bid:
			return b
	return null

static func _is_allied_combat_vehicle(unit) -> bool:
	if not is_instance_valid(unit) or not (unit is Unit) or R.temporary(unit):
		return false
	if unit.is_harvester or unit.is_air_target() or AlliedAbilities.infantry(unit) or unit.is_naval:
		return false
	return str(unit.data.get("faction", "")) == "allied" and not unit.weapon.is_empty()

static func _is_soviet_combat_infantry(unit) -> bool:
	if not is_instance_valid(unit) or not (unit is Unit) or R.temporary(unit):
		return false
	if not AlliedAbilities.infantry(unit) or unit.unit_id == "DOG":
		return false
	return str(unit.data.get("faction", "")) == "soviet" and not unit.weapon.is_empty()

static func building_ready(world, building) -> void:
	if not BattleRequest.extensions_enabled() or world == null or world.gm_unit_lab:
		return
	if not BattleRequest.combat_context.get("expedition", {}).is_empty() or bool(world.grand_sector_mode):
		return
	if not AlliedAbilities.alive(building) or building.side != "ally" or BattleRequest.is_ai_house(building.side):
		return
	if building.building_id in ["GAWEAP", "GAAIRC"]:
		_evaluate(world, "TNKD", "ally", building)
	if building.building_id in ["NAHAND", "NARADR"]:
		_evaluate(world, "TERROR", "ally", building)

static func produced(world, factory, unit) -> void:
	if not BattleRequest.extensions_enabled() or world == null or world.gm_unit_lab:
		return
	if not BattleRequest.combat_context.get("expedition", {}).is_empty() or bool(world.grand_sector_mode):
		return
	if not AlliedAbilities.alive(unit) or unit.side != "ally" or BattleRequest.is_ai_house(unit.side) or R.temporary(unit):
		return
	if unit.special.has("pair6_prod_counted"):
		return
	unit.special.pair6_prod_counted = true
	if _is_allied_combat_vehicle(unit):
		var row := _row(world, "TNKD", "ally")
		if not row.deployed:
			row.count = int(row.count) + 1
			row.origin = unit.position
			_evaluate(world, "TNKD", "ally", factory)
	if _is_soviet_combat_infantry(unit):
		var row := _row(world, "TERROR", "ally")
		if not row.deployed:
			row.count = int(row.count) + 1
			row.origin = unit.position
			_evaluate(world, "TERROR", "ally", factory)

static func _evaluate(world, hero_id: String, side: String, trigger_building = null) -> void:
	if side != "ally" or BattleRequest.is_ai_house(side):
		return
	var row := _row(world, hero_id, side)
	if row.deployed or row.pending:
		return
	if not MetaProgress.Academy.reinforcement_unlocked(hero_id, side):
		return
	var country := country_id_for_side(world, side)
	if not hero_side_allowed(hero_id, country):
		return
	var main_bid := "GAWEAP" if hero_id == "TNKD" else "NAHAND"
	var tech_bid := "GAAIRC" if hero_id == "TNKD" else "NARADR"
	var main_b = _active_building(world, side, main_bid)
	if main_b == null:
		return
	var native := is_native_country(hero_id, country)
	if not native:
		if _active_building(world, side, tech_bid) == null:
			return
		var goal := ALLY_VEH_GOAL if hero_id == "TNKD" else ALLY_INF_GOAL
		if int(row.count) < goal:
			return
	row.pending = true
	row.factory = main_b
	if not (row.origin is Vector2 and row.origin.is_finite()):
		row.origin = main_b.position
	if trigger_building != null and is_instance_valid(trigger_building) and trigger_building.building_id == main_bid:
		row.factory = trigger_building
	tick(world, 0.0)

static func tick(world, dt: float) -> void:
	if not BattleRequest.extensions_enabled() or world == null:
		return
	var state: Dictionary = world.allied_state.get(KEY, {})
	if state.is_empty():
		return
	for key: String in state:
		var row: Dictionary = state[key]
		if not row.get("pending", false) or row.get("deployed", false):
			continue
		var parts := key.split(":")
		if parts.size() != 2:
			continue
		var hero_id := parts[0]
		var side := parts[1]
		if side != "ally" or BattleRequest.is_ai_house(side) or not MetaProgress.Academy.reinforcement_unlocked(hero_id, side):
			row.pending = false
			continue
		if world.house_defeated(side):
			row.pending = false
			continue
		row.retry = maxf(0.0, float(row.get("retry", 0.0)) - dt)
		if float(row.retry) > 0.0:
			continue
		row.retry = 0.25
		var factory = row.get("factory")
		var at := Vector2.INF
		if AlliedAbilities.alive(factory) and factory.side == side:
			at = factory._spawn_point(hero_id)
		if not _clear(world, hero_id, at):
			var origin: Vector2 = row.origin if (row.origin is Vector2 and row.origin.is_finite()) else (factory.position if is_instance_valid(factory) else Vector2(world.map_size * 0.5, world.map_size * 0.5))
			at = _find_point(world, hero_id, origin)
		if not at.is_finite():
			continue
		var hero = world.spawn_unit(hero_id, side, at)
		if hero == null:
			continue
		if hero_id == "TNKD":
			preload("res://scripts/units/tungsten_hero.gd").promote(MetaProgress, world, hero)
		else:
			preload("res://scripts/units/sparkcore_hero.gd").promote(MetaProgress, world, hero)
		row.pending = false
		row.deployed = true
		hero.order_stop()
		if world.has_method("show_banner"):
			var country := country_id_for_side(world, side)
			var tag := "本国专属增援" if is_native_country(hero_id, country) else "同盟跨国增援"
			world.show_banner("%s：英雄「%s」已抵达战场" % [tag, MetaProgress.Academy.HEROES.get(hero_id, hero_id)], Color("#7ceeff") if hero_id == "TNKD" else Color("#ff9a42"))

static func _find_point(world, hero_id: String, origin: Vector2) -> Vector2:
	for ring in range(1, 9):
		for i in 16:
			var at: Vector2 = origin + Vector2.from_angle(TAU * i / 16.0) * (ring * 28.0)
			if _clear(world, hero_id, at):
				return at
	return Vector2.INF

static func _clear(world, hero_id: String, at: Vector2) -> bool:
	if not at.is_finite():
		return false
	var radius: float = float(GameData.get_unit(hero_id).get("radius", 10.0))
	for i in 9:
		var sample: Vector2 = at if i == 0 else at + Vector2.from_angle(TAU * (i - 1) / 8.0) * radius
		if sample.x < 0 or sample.y < 0 or sample.x >= world.map_size or sample.y >= world.map_size:
			return false
		if world.path_service.is_blocked(sample) or world.in_water_world(sample):
			return false
	for other in world.units:
		if AlliedAbilities.alive(other) and other.embarked_in == null and not other.is_air_target():
			if at.distance_to(other.position) < radius + other.radius + 3.0:
				return false
	return true
