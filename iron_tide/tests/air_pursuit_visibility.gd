extends "res://tests/automatic_defense_regression.gd"

func _ready() -> void:
	output_dir = OS.get_environment("IRON_TIDE_REPORT_DIR")
	if output_dir.is_empty() or not OS.get_user_data_dir().contains("CodexIronTideValidation"):
		get_tree().quit(2); return
	await get_tree().process_frame
	for mode in [MatchRules.RA2, MatchRules.EXTENDED]:
		open_arena(mode)
		var origin := Vector2(1200, 1200)
		var flyer: Unit = battle.spawn_unit("JUMPJET", "enemy", origin)
		var victim: Unit = battle.spawn_unit("MTNK", "ally", origin + Vector2(180, 0))
		var host: Unit = battle.spawn_unit("DEST", "enemy", origin + Vector2(0, 160))
		for actor: Unit in [flyer, victim, host]:
			actor.disable_mode = CollisionObject2D.DISABLE_MODE_KEEP_ACTIVE
			actor.set_physics_process(false); actor.set_process(false); actor.order_stop()
		await get_tree().physics_frame
		flyer.fire_stance = "free"
		flyer.attack_range = 100.0
		flyer.sight = 400.0
		flyer.logistics.air_lift = 1.0
		flyer.logistics.carrier_owner = host
		host.special.progression_v1 = {"tracking":{"left":1.0,"target":victim}}
		flyer.attack_target = victim
		var fog = preload("res://scripts/world/fog_of_war.gd").new()
		fog.battle = battle; fog.width = ceili(battle.map_size / float(fog.CELL))
		var mask := PackedByteArray(); mask.resize(fog.width * fog.width)
		fog.visible_cells["enemy"] = mask
		battle.fog = fog
		check(flyer._weapon_domain_valid(victim) and not battle.actor_visible_to("enemy",victim), mode + " tracked shot sees target, house cannot")
		flyer.flight.process_combat(1.0 / 60.0)
		check(flyer.position.is_equal_approx(origin) and flyer.velocity.is_zero_approx(), mode + " tracked-only contact cannot start pursuit")
		mask.fill(1); fog.visible_cells["enemy"] = mask
		flyer.flight.process_combat(1.0 / 60.0)
		check(flyer.velocity.x > 0.0, mode + " real house visibility enables pursuit")
		battle.fog = null; fog.free()
	FileAccess.open(output_dir.path_join("result.json"), FileAccess.WRITE).store_string(JSON.stringify({"checks":checks,"failed":failed}, "  "))
	get_tree().quit(0 if failed==0 else 1)
