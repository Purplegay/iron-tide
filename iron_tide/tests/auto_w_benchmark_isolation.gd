extends "res://tests/auto_w_regression.gd"

func exercise(mode: String) -> void:
	if mode != MatchRules.EXTENDED: return
	start(mode)
	var suppress := OS.get_environment("IRON_DISABLE_AUTO_W") == "1"
	check(Auto.benchmark_suppressed() == suppress, "benchmark process switch")
	battle.production_technology.unlock(Auto.TECH, "ally")
	var unit = make("E2", "ap_smoke")
	var enemy = make("HTNK", "", "enemy", Vector2(1120, 1000))
	var index := UnitSkillLayout.index(unit, 1)
	unit.hp = 5000
	check(Auto.enabled(unit), "suppression leaves preferences and research enabled")
	Auto.record_hit(unit, 100, enemy)
	check(unit.special.has("auto_w_hit_left") != suppress, "hit bookkeeping respects the switch")
	unit.special.auto_w_hit_left = 3.0
	unit.set_meta("auto_w_think", 0.0)
	Auto.tick(unit, 0.25)
	check((unit.ability_at(index).cd_left > 0.0) != suppress, "live tick only auto casts in control group")
	if suppress:
		check(not Auto.evaluate(unit) and unit.ability_at(index).cd_left == 0.0, "direct evaluation cannot auto cast")
		check(unit.use_ability(index), "manual W still works with Auto W disabled")
	await finish()
