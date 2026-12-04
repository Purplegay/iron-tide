extends "res://tests/selection_regression.gd"

func exercise_mode(mode: String) -> void:
	var products := {"美国": ["GAWEAP", "GAREFN"], "苏俄": ["NAWEAP", "NAREFN"], "尤里": ["YAWEAP"]}
	var barracks := {"美国": "GAPILE", "苏俄": "NAHAND", "尤里": "YABRCK"}
	for country: String in products:
		for building_id: String in products[country]:
			BattleRequest.configure_skirmish(mode, {"country": country, "starting_funds": 12000, "opening": "prebuilt"})
			screen = load("res://scenes/battle.tscn").instantiate()
			stage.add_child(screen)
			screen.process_mode = Node.PROCESS_MODE_DISABLED
			battle = screen.battle
			var barracks_id: String = barracks[country]
			if not barracks_id in battle.owned_building_ids():
				battle._place_building(barracks_id, "ally", battle.player_start() + Vector2(200, 0), true)
			for building in battle.buildings:
				building._buildup_play = -1.0
			battle.power_low = false
			battle.funds = 12000
			var label: String = mode + " " + building_id
			var data: Dictionary = GameData.get_building(building_id)
			check(is_equal_approx(screen.hud.production_seconds(data), 21.0), label + " 21s on production card")
			battle.request_structure(building_id)
			check(battle.struct_queue.size() == 1, label + " accepted by real queue")
			battle._tick_structure_queue(10.5 * BattleClock.NORMAL_SCALE)
			check(is_equal_approx(battle.funds, 11000.0), label + " half cost at halfway")
			battle._tick_structure_queue(10.4 * BattleClock.NORMAL_SCALE)
			check(battle.struct_queue.size() == 1 and not battle.struct_ready.has(building_id), label + " still building at 20.9s")
			battle._tick_structure_queue(0.1 * BattleClock.NORMAL_SCALE)
			check(battle.struct_queue.is_empty() and battle.struct_ready.get(building_id, 0) == 1, label + " ready at 21s")
			check(is_equal_approx(battle.funds, 10000.0), label + " paid exactly 2000")
			if building_id == "YAWEAP":
				battle.power_low = true
				battle.power_produced = 0.0
				battle.power_drain = 100.0
				check(is_equal_approx(screen.hud.production_seconds(data), 42.0), label + " 42s at minimum power factor")
				var lasher := GameData.get_unit("LTNK")
				check(is_equal_approx(BattleClock.production_real_seconds(GameData.ra2_build_time(lasher), lasher), 11.025), label + " Lasher 700 credits with build multiplier 1.5")
			if building_id == "NAWEAP":
				var producer = battle.buildings.filter(func(b): return b.side == "ally" and b.building_id == "NAHAND").front()
				var conscript := GameData.get_unit("E2")
				check(is_equal_approx(screen.hud.production_seconds(conscript), 1.05), label + " Conscript card 1.05s")
				check(producer.enqueue("E2"), label + " Conscript accepted by real barracks")
				producer._tick_unit_queues(1.0 * BattleClock.NORMAL_SCALE)
				check(producer.production.has("E2"), label + " Conscript still in training at 1.0s")
				producer._tick_unit_queues(0.05 * BattleClock.NORMAL_SCALE)
				check(producer.production.is_empty() and battle.units.any(func(u): return u.side == "ally" and u.unit_id == "E2"), label + " Conscript exits at 1.05s")
				check(is_equal_approx(battle.funds, 9900.0), label + " Conscript costs exactly 100")
			screen.free()
			await get_tree().process_frame
