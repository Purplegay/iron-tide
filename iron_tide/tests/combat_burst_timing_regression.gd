extends "res://tests/base_recovery_regression.gd"

var rows := []

func _ready() -> void:
	output_dir = OS.get_environment("IRON_TIDE_REPORT_DIR")
	if output_dir.is_empty() or not OS.get_user_data_dir().contains("CodexIronTideValidation"):
		get_tree().quit(2)
		return
	await get_tree().process_frame
	for mode in [MatchRules.RA2, MatchRules.EXTENDED]:
		for speed in [1.0, 1.5, 2.0, 3.0]:
			for interval in [-1.0, 0.1, 0.2]:
				await probe(mode, speed, interval)
		await probe(mode, 1.0, 0.1, true)
	FileAccess.open(output_dir.path_join("result.json"),FileAccess.WRITE).store_string(JSON.stringify({"rows":rows,"checks":checks,"failed":failed},"  "))
	get_tree().quit(0 if failed == 0 else 1)

func probe(mode: String, speed: float, override: float, lose_target := false) -> void:
	start(mode)
	BattleClock.set_speed(speed)
	var tank: Unit = battle.spawn_unit("FV","ally",Vector2(1200,1200))
	var target: Unit = battle.spawn_unit("HTNK","enemy",Vector2(1340,1200))
	tank.order_target(target,false,false)
	tank.turret_angle = 0.0
	tank.hull_angle = 0.0
	if override > 0.0:
		tank.weapon = tank.weapon.duplicate(true)
		tank.weapon.burst_delay = override
	var weapon := tank._active_weapon()
	var interval := float(weapon.get("burst_delay",0.1))
	var step := speed / 60.0
	var expected := ceili(interval / step - 1e-10)
	var parent := tank._pick_projectile_parent()
	var frames := []
	var tick := [0]
	var observe := func(node):
		if node is Projectile: frames.append(tick[0])
	parent.child_entered_tree.connect(observe)
	check(tank._try_fire_ready() and tank._burst_left == 1, prefix + "real two-shot volley starts", weapon)
	if lose_target: tank.attack_target = null
	for i in range(1, expected + 3):
		tick[0] = i
		# Drive the production firing dispatcher at its event-step resolution.
		# Movement, projectile travel and subsequent volleys are outside this fixture.
		tank._advance_firing(step,tank._cd_timer,tank.attack_target)
	parent.child_entered_tree.disconnect(observe)
	var row := {"mode":mode,"speed":speed,"interval":interval,"override":override,"expected":expected,"frames":frames,"lost":lose_target}
	rows.append(row)
	check(frames == ([0] if lose_target else [0,expected]), prefix + "exact projectile count and emission steps", row)
	await finish()
