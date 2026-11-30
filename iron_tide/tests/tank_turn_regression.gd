extends "res://tests/base_recovery_regression.gd"

const STEP := 1.0 / 60.0
const RATES := {
	"MTNK": 210.9375, "TNKD": 210.9375, "SREF": 210.9375, "MGTK": 210.9375,
	"ROBO": 210.9375, "APOC": 210.9375, "HTNK": 210.9375, "TTNK": 210.9375,
	"LTNK": 210.9375, "YTNK": 421.875, "MIND": 210.9375, "TELE": 210.9375,
	"R3MIRAGE": 360.0, "R3FUTURE": 360.0, "R3TESLA": 180.0, "R3APOC": 120.0,
	"AMCV": 105.47, "FV": 105.47, "DTRUCK": 105.47, "DRON": 843.75, "E1": 0.0,
}

func _ready() -> void:
	output_dir = OS.get_environment("IRON_TIDE_REPORT_DIR")
	if output_dir.is_empty() or not ProjectSettings.get_setting("application/config/use_custom_user_dir", false):
		get_tree().quit(2)
		return
	for mode in [MatchRules.RA2, MatchRules.EXTENDED]:
		start(mode)
		await get_tree().physics_frame
		for id in RATES:
			var tank := Unit.new()
			var definition := GameData.get_unit(id).duplicate(true)
			check(not definition.is_empty(), prefix + id + " registered")
			tank.setup(definition, "ally", Vector2.ZERO)
			# Simulate old snapshot restoring the old cache after setup.
			if id in ["MIND", "TELE"]: tank._mv_cache["rot"] = 0.0
			var rate := rad_to_deg(tank.turn_rate_rad())
			check(absf(rate - RATES[id]) < 0.004, prefix + id + " turn cap in degrees/s", rate)
			tank.free()
		for id in ["MTNK", "HTNK", "YTNK"]:
			var original := check_drive(id, 0.5)
			var updated := check_drive(id, 1.0)
			check(abs(original - 2 * updated) <= 2, prefix + id + " pivot wait approximately halved", [original, updated])
		check_aim("MTNK", true)
		check_aim("TNKD", false)
		await finish()
	var out := FileAccess.open(output_dir.path_join("result.json"), FileAccess.WRITE)
	out.store_string(JSON.stringify({"checks": checks, "failed": failed}, "  "))
	out.close()
	get_tree().quit(0 if failed == 0 else 1)

func actor_at(id: String, side: String, point: Vector2) -> Unit:
	var actor: Unit = battle.spawn_unit(id, side, point)
	actor.process_mode = Node.PROCESS_MODE_ALWAYS
	actor.set_process(false)
	actor.set_physics_process(false)
	actor.set_fire_stance("none")
	return actor

func remove_actor(actor: Unit) -> void:
	battle.units.erase(actor)
	actor.free()

func check_drive(id: String, multiplier: float) -> int:
	var origin := Vector2(1250, 1250)
	var tank := actor_at(id, "ally", origin)
	tank._tank_turn_rate *= multiplier
	var label := prefix + id + (" old pace" if multiplier < 1.0 else " new pace")
	var goal := origin + Vector2(-110, 0) # Close target: keep the tight pivot envelope.
	tank.hull_angle = 0.0
	tank.turret_angle = 0.0
	tank.order_move(goal)
	var first_translation := 0
	var bounded := true
	var no_strafe := true
	for tick in range(1, 241):
		var before := tank.position
		var facing := tank.hull_angle
		tank._physics_process(STEP)
		bounded = bounded and absf(angle_difference(facing, tank.hull_angle)) <= tank.turn_rate_rad() * STEP + 0.0001
		var motion := tank.position - before
		if motion.length_squared() > 0.00001:
			if first_translation == 0: first_translation = tick
			no_strafe = no_strafe and motion.normalized().dot(Vector2.from_angle(tank.hull_angle)) > 0.995
		if not tank.has_move_order: break
	var expected := ceili((180.0 - 35.0) / (float(RATES[id]) * multiplier * STEP))
	check(abs(first_translation - expected) <= 1, label + " U-turn first moving tick", first_translation)
	check(bounded and no_strafe and tank.position.distance_to(goal) < 14.0 and not tank.has_move_order, label + " arrives without snapping or strafing", str(tank.position))
	remove_actor(tank)
	return first_translation

func check_aim(id: String, has_turret: bool) -> void:
	var origin := Vector2(1250, 1250)
	var tank := actor_at(id, "ally", origin)
	var target := actor_at("HTNK", "enemy", origin + Vector2(0, 150))
	tank.hull_angle = 0.0
	tank.turret_angle = 0.0
	tank.order_target(target, false, false)
	var first_shot := 0
	var bounded := true
	for tick in range(1, 61):
		var before := tank.turret_angle
		tank._physics_process(STEP)
		bounded = bounded and absf(angle_difference(before, tank.turret_angle)) <= tank.turn_rate_rad() * STEP + 0.0001
		if tank._muzzle > 0.0:
			first_shot = tick
			break
	check(first_shot >= 24 and first_shot <= 26, prefix + id + " aims before first shot", first_shot)
	check(bounded and tank.position == origin and (absf(tank.hull_angle) < 0.001 if has_turret else absf(angle_difference(tank.hull_angle, tank.turret_angle)) < 0.001), prefix + id + " preserves hull/turret firing mode")
	remove_actor(target)
	remove_actor(tank)
