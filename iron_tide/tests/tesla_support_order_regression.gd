extends "res://tests/base_recovery_regression.gd"
const Support = preload("res://scripts/units/tesla_support.gd")
func _ready() -> void:
	output_dir = OS.get_environment("IRON_TIDE_REPORT_DIR")
	if output_dir.is_empty() or not ProjectSettings.get_setting("application/config/use_custom_user_dir", false):
		get_tree().quit(2)
		return
	start(MatchRules.EXTENDED)
	var origin := Vector2(1300,1300)
	var unit: Unit = battle.spawn_unit("SHK","ally",origin)
	var one: Building = battle._place_building("TESLA","ally",origin+Vector2(60,0),true)
	var two: Building = battle._place_building("TESLA","ally",origin-Vector2(60,0),true)
	var foe: Building = battle._place_building("TESLA","enemy",origin+Vector2(0,20),true)
	for coil in [one,two,foe]: coil._buildup_play = -1.0
	check(Support.nearby(unit) == two,"later coil wins tie")
	two.under_construction = true
	check(Support.nearby(unit) == one,"construction checked live")
	one.position = origin+Vector2(4000,0)
	check(Support.nearby(unit) == null,"range and enemy exclusion")
	two.under_construction = false
	two.side = "enemy"
	check(Support.nearby(unit) == null,"capture checked live")
	two.side = "ally"
	check(Support.nearby(unit) == two,"capture back eligible")
	two.queue_free()
	check(Support.nearby(unit) == null,"queued removal checked live")
	await finish()
	var f := FileAccess.open(output_dir.path_join("result.json"), FileAccess.WRITE)
	f.store_string(JSON.stringify({"checks":checks,"failed":failed}))
	f.close()
	get_tree().quit(0 if failed==0 else 1)