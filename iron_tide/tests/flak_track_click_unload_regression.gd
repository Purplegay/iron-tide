extends "res://tests/logistics_regression.gd"

func exercise_mode(mode: String) -> void:
	setup_logistics_scene(mode, "苏俄")
	battle.process_mode = Node.PROCESS_MODE_ALWAYS
	battle.set_process(false)
	battle.set_physics_process(false)
	for child in battle.get_children(): child.process_mode = Node.PROCESS_MODE_DISABLED
	for actor in battle.units + battle.buildings: remove_actor(actor)
	for group in ["obstacles", "resource_nodes"]:
		for node in get_tree().get_nodes_in_group(group): node.free()
	battle.water_rects = []
	battle.path_service.set_water([])
	battle._refresh_pathing()
	var truck = battle.spawn_unit("HTK", "ally", Vector2(1600, 1600))
	activate(truck)
	battle.camera.position = truck.position
	battle.camera.reset_smoothing()
	battle.camera.force_update_scroll()
	await get_tree().process_frame
	get_window().focus_entered.emit()
	var at := Vector2(650, 400)
	place_art_at(truck, at)
	truck.reset_physics_interpolation()
	var world: Vector2 = stage.get_canvas_transform().affine_inverse() * at
	check(truck.logistics.capacity == 5 and battle._pick_at(world) == truck, mode + ": five-seat HTK is pickable")
	await gesture(at, at)
	check(battle.selected_units == [truck] and not truck.logistics.unloading, mode + ": first click selects empty HTK")
	battle._last_click_ms = Time.get_ticks_msec() - 351
	check(battle.command_cursor.resolve(world) != "deploy", mode + ": empty HTK does not show deploy cursor")
	await gesture(at, at)
	check(battle.selected_units == [truck] and not truck.logistics.unloading, mode + ": empty HTK click does not unload")
	var passengers: Array = []
	for i in 5:
		var passenger = battle.spawn_unit("E2", "ally", truck.position + Vector2(15, 0))
		activate(passenger)
		check(passenger.logistics.request_board(truck), mode + ": boarding order %d accepted" % i)
		passenger.logistics.tick(0.1)
		passengers.append(passenger)
	check(truck.logistics.passengers == passengers, mode + ": five troops actually boarded")
	battle.clear_selection()
	battle._last_click_unit = null
	await gesture(at, at)
	check(battle.selected_units == [truck] and not truck.logistics.unloading, mode + ": first click only selects occupied HTK")
	battle._last_click_ms = Time.get_ticks_msec()
	check(battle.pointer_deploy_candidate() == null, mode + ": double-click window retains type selection")
	battle._last_click_ms = Time.get_ticks_msec() - 351
	check(battle.command_cursor.resolve(world) == "deploy", mode + ": occupied selected HTK shows deploy cursor")
	await gesture(at, at)
	check(battle.selected_units == [truck] and truck.logistics.unloading, mode + ": plain click on selected HTK starts unloading")
	for i in 30: truck.logistics.tick(1.0 / 15.0)
	check(truck.logistics.passengers.is_empty() and not truck.logistics.unloading and passengers.all(func(p): return p.embarked_in == null and p.visible), mode + ": five passengers are released onto the map")
	check(battle.command_cursor.resolve(world) != "deploy", mode + ": deploy cursor disappears after unloading")
	screen.free()
	await get_tree().process_frame
