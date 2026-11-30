extends RefCounted
## Retail particle artwork; deterministic continuous-world placement and damage pulses.
const DATA = preload("res://data/yr_virus_cloud.json")
const DeathRules = preload("res://scripts/core/yr_death_rules.gd")
const KEY := "yr_virus_clouds"
const VISUAL_GROUP := "yr_virus_fx"
const WARHEAD := "VirusGas"
const TPS := BattleClock.RULE_TICKS_PER_SECOND
const CELL := 55.0

static func start(world, point: Vector2, source) -> void:
	if not is_instance_valid(world) or not is_instance_valid(world.effects_root): return
	var state := {"point":point, "age":0.0, "next_tick":0.0, "source":source}
	world.allied_state.get_or_add(KEY, []).append(state)
	show(world, state)

static func phase_ticks(row: Dictionary) -> float:
	return float(row.endstateai) * float(row.stateaiadvance)

static func death_ticks() -> float:
	var art := RA2Art.fx("VIRUSD")
	return TPS * float(art.get("count", 35)) / float(art.get("fps", 15.0))

static func origins(point: Vector2) -> Array[Vector2]:
	var result: Array[Vector2] = []
	for i in int(DATA.data.death.numparticles):
		result.append(point + Vector2.RIGHT.rotated(TAU * i / int(DATA.data.death.numparticles)) * (CELL * 0.22))
	return result

static func show(world, state: Dictionary) -> void:
	var age := float(state.age)
	if age < death_ticks():
		spawn_art(world, state.point, "VIRUSD", age)
		return
	var cloud_age := age - death_ticks()
	var active := phase_ticks(DATA.data.active)
	if cloud_age >= active + phase_ticks(DATA.data.tail): return
	for point in origins(state.point):
		spawn_art(world, point, "TXGASG", fmod(cloud_age, active))

static func spawn_art(world, point: Vector2, id: String, age: float) -> void:
	var fx := Ra2Fx.play(world.effects_root, point, id) as Ra2Fx
	if fx == null: return
	fx.add_to_group(VISUAL_GROUP)
	fx.start_at_frame(floori(age * fx.fps / TPS))
	fx.visible = world.position_visible_to("ally", point)

static func restore(world) -> void:
	for state in world.allied_state.get(KEY, []): show(world, state)

static func tick(world, delta: float) -> void:
	var states: Array = world.allied_state.get(KEY, [])
	var before := states.size()
	if before == 0: return
	var warmup := death_ticks()
	var active := phase_ticks(DATA.data.active)
	var duration := active + phase_ticks(DATA.data.tail)
	for index in range(before - 1, -1, -1):
		var state: Dictionary = states[index]
		var previous := float(state.age)
		state.age = previous + delta * TPS
		var cloud_age := float(state.age) - warmup
		var entered_cloud := previous < warmup and cloud_age >= 0.0 and cloud_age < active
		var entered_tail := previous < warmup + active and cloud_age >= active and cloud_age < duration
		if entered_cloud or entered_tail:
			show(world, state)
		if cloud_age >= 0.0:
			while float(state.next_tick) <= cloud_age and float(state.next_tick) < duration:
				var use_active := float(state.next_tick) < active
				var row: Dictionary = DATA.data.active if use_active else DATA.data.tail
				state.next_tick = minf(active if use_active else duration, float(state.next_tick) + float(row.maxdc))
				pulse(world, state, float(row.damage))
		if cloud_age >= duration: states.remove_at(index)
	if states.is_empty(): world.allied_state.erase(KEY)

static func pulse(world, state: Dictionary, damage: float) -> void:
	var center: Vector2 = state.point
	var source = state.get("source")
	if not AlliedAbilities.alive(source): source = null
	var reach := CELL * float(DATA.data.warhead.cell_spread)
	var points := origins(center)
	for unit in world.neighborhood.nearby(center, reach + CELL * 0.22, true):
		if not world.actor_alive(unit) or unit.is_air_target() or unit.embarked_in != null: continue
		if unit.data.get("immune_to_poison", false) or DeathRules.flag(DeathRules.type_data(unit.unit_id), "immunetopoison"): continue
		for point in points:
			if not world.actor_alive(unit): break
			var distance: float = unit.global_position.distance_to(point)
			if distance > reach: continue
			var amount := Ra2Damage.target_damage(damage, WARHEAD, unit, distance)
			if amount > 0.0: unit.receive_hit(amount, "bullet", {}, source, WARHEAD)
