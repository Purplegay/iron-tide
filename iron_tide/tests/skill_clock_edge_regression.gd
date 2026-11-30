extends "res://tests/auto_w_regression.gd"

func _ready() -> void:
	output_dir = OS.get_environment("IRON_TIDE_REPORT_DIR")
	if output_dir.is_empty() or not OS.get_user_data_dir().contains("CodexIronTideValidation"):
		get_tree().quit(2)
		return
	await get_tree().process_frame
	for hz in [15, 30, 60]:
		for speed in [1.0, 3.0]:
			start(MatchRules.EXTENDED)
			battle.production_technology.unlock(Auto.TECH,"ally")
			var actor = make("E2", "ap_smoke")
			var enemy = make("HTNK", "", "enemy", Vector2(1200,1000))
			var ab: Ability = actor.ability_at(UnitSkillLayout.index(actor,1))
			var step: float = speed / hz
			var steps := roundi(0.6 / step)
			ab.cd_left = 0.6
			ab.active_left = 0.6
			for i in range(steps-1): ab.tick(step)
			check(not ab.ready() and ab.is_active(), "not early %sHz %sx" % [hz,speed])
			ab.tick(step)
			check(ab.ready() and not ab.is_active() and ab.cd_left == 0.0 and ab.active_left == 0.0, "exact skill boundary %sHz %sx" % [hz,speed], [ab.cd_left,ab.active_left])
			ab.cd_left = 0.005
			ab.tick(0.004)
			check(not ab.ready(), "real 1ms remains blocked")
			ab.cd_left = 0.6
			for i in steps: ab.tick(step)
			actor.hp = 6000
			Auto.set_group(battle,[actor],true)
			Auto.record_hit(actor,100,enemy)
			# A fresh Auto W decision at the boundary must use the same readiness as manual W.
			check(Auto.evaluate(actor) and not ab.ready(), "Auto W casts and charges fresh cooldown %sHz %sx" % [hz,speed])
			await finish()
	FileAccess.open(output_dir.path_join("result.json"), FileAccess.WRITE).store_string(JSON.stringify({"checks":checks,"failed":failed},"  "))
	get_tree().quit(0 if failed == 0 else 1)
