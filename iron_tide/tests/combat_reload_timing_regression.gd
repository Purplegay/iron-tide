extends "res://tests/base_recovery_regression.gd"

var rows: Array = []

func _ready() -> void:
	output_dir = OS.get_environment("IRON_TIDE_REPORT_DIR")
	if output_dir.is_empty() or not OS.get_user_data_dir().contains("CodexIronTideValidation"):
		get_tree().quit(2)
		return
	await get_tree().process_frame
	for mode in [MatchRules.RA2, MatchRules.EXTENDED]:
		for id in ["E1", "MTNK", "HTNK"]:
			for scenario in ["manual", "auto", "turned", "hold_fire", "new_guard", "guard_reload"]:
				await probe(mode, id, scenario)
	FileAccess.open(output_dir.path_join("result.json"), FileAccess.WRITE).store_string(JSON.stringify({"rows":rows,"checks":checks,"failed":failed},"  "))
	get_tree().quit(0 if failed == 0 else 1)

func probe(mode: String, id: String, scenario: String) -> void:
	start(mode)
	BattleClock.set_speed(1.0)
	var unit: Unit = battle.spawn_unit(id,"ally",Vector2(1200,1200))
	unit.order_guard()
	unit.hull_angle = PI if scenario == "turned" else 0.0
	unit.turret_angle = unit.hull_angle
	if scenario == "hold_fire": unit.set_fire_stance("none")
	var step := 1.0 / Engine.physics_ticks_per_second
	# One actual no-contact scan primes the normal recheck interval.
	unit._think_timer = 0.0
	unit._physics_process(step)
	var interval_at_entry := unit._think_timer
	var target: Unit = battle.spawn_unit("HTNK","enemy",Vector2(1340,1200))
	target.hp = 100000.0
	target.max_hp = 100000.0
	if battle.fog != null:
		battle.fog.call("_stamp_sight", "ally", target.position, 240.0, 10.0, false)
	if scenario == "manual": unit.order_target(target,false,false)
	if scenario in ["new_guard", "guard_reload"]:
		if scenario == "guard_reload": unit._cd_timer = 0.6
		unit.hold_position = false
		battle.selected_units.append(unit)
		battle.guard_selected()
	var acquired := 0 if unit.attack_target == target else -1
	var shots: Array = []
	for i in range(1, 151):
		var old := unit._cd_timer
		unit._physics_process(step)
		if acquired < 0 and unit.attack_target == target: acquired = i
		if unit._cd_timer > old + .1: shots.append(i)
		if shots.size() == 3: break
	var row := {"mode":mode,"unit":id,"scenario":scenario,"hz":Engine.physics_ticks_per_second,"poll_interval":interval_at_entry,"acquired_step":acquired,"shots":shots,"rof_seconds":unit.cooldown}
	rows.append(row)
	if not shots.is_empty() and shots.size() == 3:
		var expected := roundi(unit.cooldown / step)
		check(shots[1] - shots[0] == expected and shots[2] - shots[1] == expected, prefix + id + " exact sustained cadence " + scenario, row)
	if scenario == "new_guard": check(acquired == 1 and not shots.is_empty() and shots[0] == 1, prefix + id + " commanded guard checks next step", row)
	if scenario == "guard_reload": check(acquired == 1 and not shots.is_empty() and shots[0] == 9, prefix + id + " commanded guard does not bypass reload", row)
	if scenario == "auto": check(acquired == 5, prefix + id + " existing guard keeps ordinary polling", row)
	check((acquired < 0 and shots.is_empty()) if scenario == "hold_fire" else (acquired >= 0 and shots.size() == 3), prefix + id + " " + scenario, row)
	await finish()
