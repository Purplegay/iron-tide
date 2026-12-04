extends "res://tests/allied_abilities_regression.gd"

const Soviet = preload("res://scripts/units/ra3_soviet.gd")

func exercise_mode(mode: String) -> void:
	if mode == MatchRules.RA2: return
	setup_logistics_scene(mode, "苏俄")
	battle.water_rects = []
	battle.path_service.set_water([])
	if battle.fog != null:
		battle.fog.free()
		battle.fog = null
	var context: Dictionary = BattleRequest.combat_context.duplicate(true)
	BattleRequest.combat_context.native_training_version = 4
	BattleRequest.combat_context.unit_talents = {}
	var origin := Vector2(1450, 1550)
	var tank = actor("R3APOC", "ally", origin)
	var victim = actor("MTNK", "enemy", origin + Vector2(225, 0))
	check(tank.sight == 300 and tank.attack_range == 225, "主炮视野与射程")
	check(tank._weapon_target_valid(victim), "主炮射程边界")
	victim.position.x += 1
	check(not tank._weapon_target_valid(victim), "主炮边界外")
	victim.position.x = origin.x + 350
	tank._refresh_target()
	check(tank.attack_target != victim, "主炮不自动追击视野外车辆")
	for id in ["R3TESLA", "R3REAPER"]:
		var other = actor(id, "ally", origin + Vector2(0, 300))
		check(other.sight == (300 if id == "R3TESLA" else 375), id + " 原版视野")
		remove_actor(other)
	Soviet.use(tank, origin)
	check(tank.data.weapon.range == 225, "切换不改写主炮定义")
	for cycle in 4:
		Soviet.use(tank, origin)
		check(tank.attack_range == 225, "反复切回主炮 " + str(cycle))
		Soviet.use(tank, origin)
		check(tank.attack_range == 450, "反复切回鱼叉 " + str(cycle))
	check(is_equal_approx(tank.sight, 495) and tank.attack_range == 450, "鱼叉视野与射程")
	victim.position.x = origin.x + 520
	tank._refresh_target()
	check(tank.attack_target != victim, "鱼叉不自动追击视野外车辆")
	victim.position.x = origin.x + 450
	check(tank._weapon_target_valid(victim), "鱼叉射程边界")
	victim.position.x += 1
	check(not tank._weapon_target_valid(victim), "鱼叉边界外")
	remove_actor(victim)
	var yard = battle._place_building("GACNST", "enemy", origin + Vector2(480, 0), true)
	tank.attack_ordered = true
	tank.position = yard.position - Vector2(451, 0)
	check(not tank._weapon_target_valid(yard), "鱼叉不靠建筑边缘延长射程")
	tank.position.x += 1
	check(tank._weapon_target_valid(yard), "鱼叉建筑中心边界")
	remove_actor(yard)
	tank.position = origin
	tank._grant_veteran(3, false)
	check(is_equal_approx(tank.sight, 618.75) and tank.attack_range == 562.5, "英雄鱼叉")
	Soviet.use(tank, origin)
	check(tank.sight == 375 and tank.attack_range == 281.25, "英雄切回主炮")
	tank._grant_veteran(0, false)
	Soviet.use(tank, origin)
	for id in ["MTNK", "HTNK", "APOC", "R3APOC"]:
		for speed in [1.0, 1.5, 2.0]:
			measure_pull(tank, id, speed, 60.0)
	BattleRequest.combat_context.unit_talents = {"R3APOC":{"native_drag":0}}
	measure_pull(tank, "HTNK", 1.0, 60.0 * Unit.Training.power_at("R3APOC", 0))
	tank.data = tank.data.duplicate(true)
	tank.data.weapon.range = 900.0
	tank.weapon.range = 900.0
	tank.data.sight = 750.0
	tank.sight = 1237.5
	var codec = preload("res://scripts/save/battle_snapshot.gd").new()
	var state = codec.capture(battle)
	codec.restore(battle, state)
	tank = battle.units.filter(func(a): return a.unit_id == "R3APOC" and a.side == "ally")[0]
	check(tank.data.weapon.range == 225 and tank.attack_range == 450 and is_equal_approx(tank.sight, 495), "修正旧档累计倍率和旧视野")
	BattleRequest.combat_context = context
	BattleClock.set_speed(1.0)
	screen.free()
	await get_tree().process_frame

func measure_pull(tank, id: String, speed: float, rate: float) -> void:
	BattleClock.set_speed(speed)
	var start: Vector2 = tank.position + Vector2(300, 0)
	var target = actor(id, "enemy", start)
	target.velocity = Vector2(80, 0)
	tank.hull_angle = 0
	tank.attack_target = target
	tank.attack_ordered = true
	check(Soviet.fire(tank), id + " 挂钩")
	for frame in 15:
		var dt := Engine.time_scale / 15.0
		tank._physics_process(dt)
		target._physics_process(dt)
	var moved: float = start.x - target.position.x
	check(absf(moved - rate * speed) < 0.05 and is_zero_approx(target.velocity.length()), id + " 牵引 " + str(speed), moved)
	tank.special.erase("harpoon_target")
	tank.attack_target = null
	remove_actor(target)

