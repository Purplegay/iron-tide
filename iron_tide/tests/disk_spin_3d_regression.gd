extends "res://tests/ra3_stage_building_turret_regression.gd"

func _run() -> void:
	var cfg := GameData.skirmish_default_config()
	cfg.map_layout = "ra3_infinity_isle"
	cfg.fog_of_war = false
	BattleRequest.configure_skirmish("iron_tide", cfg)
	var screen = load("res://scenes/battle.tscn").instantiate()
	add_child(screen)
	for i in 4: await get_tree().physics_frame
	var world = screen.battle
	screen.process_mode = Node.PROCESS_MODE_DISABLED
	var st = _build_headless_stage(world)
	world.stage_3d = st
	var start: Vector2 = world.player_start()
	st.set_camera_pose(start, 45, 36, 65)
	st._update_camera_transform(1.0)
	var disc: Unit = world.spawn_unit("DISK", "ally", start)
	disc.process_mode = Node.PROCESS_MODE_ALWAYS
	disc.set_process(false)
	disc.set_physics_process(false)
	disc.disable_mode = CollisionObject2D.DISABLE_MODE_KEEP_ACTIVE
	disc.logistics.air_lift = 1.0
	await get_tree().physics_frame
	var key := disc.get_instance_id()
	st._spawn_unit_proxy(key, disc)
	st._update_unit_proxy(key, disc, 0.0, true)
	var rec: Dictionary = st._unit_proxies[key]
	var ring: Node3D = rec.ordinary.parts.turret
	var height := disc._visual_lift()
	for mode in ["hover", "move", "laser", "drain"]:
		if mode == "move":
			disc.order_move(start + Vector2(320, 0))
		if mode == "laser":
			var victim = world.spawn_unit("MTNK", "enemy", disc.position + Vector2(120, 0))
			disc.order_target(victim, false, false)
			disc._fire_shot(victim, true)
		if mode == "drain":
			var plant = world._place_building("NANRCT", "enemy", disc.position, true)
			plant._buildup_play = -1.0
			disc.order_target(plant, false, false)
			disc._fire_shot(plant, true)
		var before := disc.position
		var initial := ring.global_basis.orthonormalized()
		for i in 4:
			disc._physics_process(1.0 / 15.0)
			st._update_unit_proxy(key, disc, 1.0 / 15.0, true)
		_check(ring.global_basis.orthonormalized().is_equal_approx(initial.rotated(Vector3.UP, PI * 4.0 / 15.0)), mode + " spin")
		_check(is_equal_approx(height, disc._visual_lift()), mode + " lift")
		if mode == "move": _check(before.distance_to(disc.position) > 0.0, "movement")
		if mode == "drain": _check(preload("res://scripts/units/disk_drain.gd").is_draining(disc, world), "linked")
		var pose: Transform3D = st._ordinary.socket(rec, "", 0)
		var expected: Vector3 = rec.ordinary.pivot.global_transform * st._ordinary.TIPS.DISK.turret
		_check(pose.origin.is_equal_approx(expected), mode + " socket")
		var frozen := ring.global_basis
		st._update_unit_proxy(key, disc, 0.0, true)
		_check(frozen.is_equal_approx(ring.global_basis), mode + " paused")
	print("SPIN_RESULT checks=", _checks, " failed=", _failed)
	get_tree().quit(int(_failed > 0))
