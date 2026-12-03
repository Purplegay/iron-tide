extends "res://tests/selection_regression.gd"

const CASES := {"GAPILE":"E1", "NAHAND":"E2", "YABRCK":"INIT", "R3S_BARR":"R3S_CONS",
	"R3S_FACT":"R3S_SICKLE", "GAYARD":"DEST", "NAYARD":"SUB", "YAYARD":"BSUB", "R3S_NAV":"R3S_RAY"}

func exercise_mode(mode: String) -> void:
	BattleRequest.configure_skirmish(mode, {"map_size":3200, "starting_funds":30000, "opening":"prebuilt"})
	screen = load("res://scenes/battle.tscn").instantiate()
	stage.add_child(screen)
	battle = screen.battle
	screen.process_mode = Node.PROCESS_MODE_PAUSABLE
	for obstacle in get_tree().get_nodes_in_group("obstacles"): obstacle.free()
	battle.water_rects = [Rect2(1900, 300, 1200, 2400)]
	battle.path_service.set_water(battle.water_rects)
	battle._refresh_pathing()
	for id in CASES:
		var uid: String = CASES[id]
		var sea := ProductionExit.SEA_EXITS.has(id)
		var center := Vector2(2450 if sea else 1350, 1600)
		var b = battle._place_building(id, "ally", center, true)
		battle._refresh_pathing()
		var label: String = mode + " " + id
		var rally := center + Vector2(240, 350)
		battle._set_rally(b, rally)
		var end: Vector2 = b._resolve_spawn_exit(uid).point
		var start := ProductionExit.departure_start(b, uid, end)
		check(start.is_finite() and end.is_finite() and start.distance_to(end) > 6, label+" clear lane", [start,end])
		if start.is_finite():
			var u = battle.spawn_unit(uid, "ally", end, b, true, true, false, start)
			u.process_mode = Node.PROCESS_MODE_ALWAYS
			check(u.position.is_equal_approx(start) and u.special.has("production_exit_point"), label+" starts at port")
			check(not ProductionExit.departure_start(b, uid, end).is_finite(), label+" occupied lane rejected")
			var phase: float = u._walk_phase
			u._physics_process(1.0/60)
			u._physics_process(1.0/60)
			check(u.position.distance_to(start)>0 and u.position.distance_to(end)>1 and u._walk_phase!=phase, label+" animated movement", [start,u.position,end,u.velocity])
			if id == "R3S_FACT":
				var codec = BattleSaves.Snapshot.new()
				var snap = bytes_to_var(var_to_bytes(codec.capture(battle)))
				codec.restore(battle, snap)
				for actor in battle.units:
					if actor.unit_id==uid and actor.special.has("production_exit_point"):
						u=actor
						b=u.special.production_exit_factory
						u.process_mode=Node.PROCESS_MODE_ALWAYS
						break
				check(is_instance_valid(u) and is_instance_valid(b) and b.building_id==id,label+" mid-exit restore")
			var wet := true
			var closest: float = u.position.distance_to(end)
			for step in 300:
				if not u.special.has("production_exit_point"): break
				u._physics_process(1.0/60)
				closest = minf(closest, u.position.distance_to(end))
				if sea and not battle.in_water_world(u.position): wet=false
			check(wet and not u.special.has("production_exit_point") and closest<5, label+" reaches exit", [closest,u.position,end])
			check(u.has_move_order and u.move_target.distance_to(rally)<5,label+" rally retained",u.move_target)
			battle.units.erase(u)
			u.free()
		if id=="GAPILE":
			var funds: float = battle.funds
			check(b.enqueue(uid) and b.enqueue(uid),label+" queue two infantry",b.queue_block_reason(uid))
			b._tick_unit_queue(180,uid)
			var first = battle.units.back()
			check(first.special.get("production_exit_factory")==b,label+" real queue starts departure")
			b._tick_unit_queue(180,uid)
			check(b.production.size()==1 and battle.units.back()==first,label+" second waits for doorway")
			for tick in 240:
				if not first.special.has("production_exit_point"): break
				ProductionExit.tick_rollout(first,1.0/60)
			first.position=rally
			b._tick_unit_queue(1,uid)
			var second=battle.units.back()
			check(second!=first and second.special.get("production_exit_factory")==b and b.production.is_empty(),label+" second walks out")
			check(is_equal_approx(funds-battle.funds,2.0*battle.production_price(GameData.get_unit(uid),"ally")),label+" two payments")
			for actor in [first,second]:
				if is_instance_valid(actor) and actor.unit_id==uid:
					battle.units.erase(actor)
					actor.free()
		battle.buildings.erase(b)
		b.free()
	screen.free()
	await get_tree().process_frame
