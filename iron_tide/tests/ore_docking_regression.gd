extends RefCounted
const Dock = preload("res://scripts/world/ore_docking.gd")
const Snapshot = preload("res://scripts/save/battle_snapshot.gd")

static func verify(test, world, miner, fields: Array) -> void:
	var rig = world.get_node("NativeOreDrills").get_child(5)
	var p := Dock.pad(rig)
	world.armed_build = ""
	world.clear_selection()
	world.select_unit(miner, true)
	test.expect(world._cursor_on_ore(p), "Turntable harvest cursor")
	test.expect(world.command_cursor.resolve(p, true) == "harvest", "Harvest cursor on unselectable rig")
	world._issue_order(p)
	test.expect(miner.special.has(Dock.KEY), "Right-click assigns fixed mine")
	if not miner.special.has(Dock.KEY): return
	for i in 2400:
		await world.get_tree().physics_frame
		if miner.special.get(Dock.KEY, {}).get("time", -1) > 0.5: break
	print("RIG_APPROACH ", miner.position, " berth=", p, " order=", miner.special.get(Dock.KEY))
	test.expect(miner.harvest_state == "harvesting", "Reach dock from refinery")
	if miner.harvest_state != "harvesting": return
	var second = world.spawn_unit(miner.unit_id, "ally", p + Dock.front(rig).orthogonal() * 76)
	Dock.assign(second, rig)
	Dock.tick(second, 0.1)
	test.expect(second.special[Dock.KEY].time < 0 and second.cargo == 0, "Second vehicle queues")
	second.order_stop()
	test.expect(not second.special.has(Dock.KEY), "Queue cancellation")
	var before := stock(world, fields[5])
	var funds: float = world.funds
	var snap := Snapshot.new().capture(world)
	Snapshot.new().restore(world, snap)
	for b in world.buildings: b._buildup_play = -1
	var active: Array = world.units.filter(func(u): return u.special.has(Dock.KEY))
	test.expect(active.size() == 1, "One restored dock owner")
	if active.size() != 1: return
	miner = active[0]
	miner.process_mode = Node.PROCESS_MODE_ALWAYS
	world.paused = false
	world.get_tree().paused = false
	var loaded := false
	var returned := false
	for i in 4800:
		await world.get_tree().physics_frame
		if not loaded and miner.cargo > 0:
			loaded = true
			test.expect(world.funds == funds and before - stock(world, fields[5]) == miner.cargo, "One stock debit before income")
		if loaded and miner.cargo == 0 and miner.harvest_state == "harvesting":
			returned = true
			break
	print("RIG_CYCLE loaded=", loaded, " returned=", returned, " income=", world.funds-funds, " pos=", miner.position, " state=", miner.harvest_state)
	test.expect(loaded and returned and world.funds > funds, "Unload then re-enter mine")
	rig = world.get_node("NativeOreDrills").get_child(5)
	second = world.spawn_unit(miner.unit_id, "ally", p + Dock.front(rig).orthogonal() * 76)
	second.process_mode = Node.PROCESS_MODE_ALWAYS
	Dock.assign(second, rig)
	var overlap := false
	for i in 1800:
		await world.get_tree().physics_frame
		if miner.special.get(Dock.KEY, {}).get("time", -1) >= 0 and second.special.get(Dock.KEY, {}).get("time", -1) >= 0: overlap = true
		if second.cargo > 0: break
	test.expect(not overlap and second.cargo > 0, "Second miner loads after first departs")
	second.order_stop()
	miner.order_stop()
	miner.cargo = 0
	miner.cargo_gems = 0
	for cell in fields[5]: world.native_movement_ore[cell].amount = 1
	rig = world.get_node("NativeOreDrills").get_child(5)
	Dock.assign(miner, rig)
	miner.position = p
	Dock.tick(miner, 6.0)
	test.expect(miner.cargo == 0 and not miner.special.has(Dock.KEY), "Depleted field releases miner without cargo")

static func stock(world, field: Array) -> float:
	var total := 0.0
	for cell in field: total += world.native_movement_ore[cell].amount
	return total

static func soviet(test, world, miner, refinery, layout: String) -> void:
	var nearest = null
	var best := INF
	for rig in world.get_node("NativeOreDrills").get_children():
		var distance: float = refinery.position.distance_to(Dock.pad(rig))
		if distance < best:
			best = distance
			nearest = rig
	world.clear_selection()
	world.select_unit(miner, true)
	world._issue_order(Dock.pad(nearest))
	test.expect(miner.special.has(Dock.KEY), "Soviet dock command " + layout)
	await cycles(test, world, miner, layout, true)
	if miner.special.get(Dock.KEY, {}).get("leg") == "ref_out": await resume_delivery(test, world, miner)

static func cycles(test, world, miner, layout: String, fixed: bool) -> void:
	const Route = preload("res://scripts/world/ra3_ore_route.gd")
	var start: float = world.funds
	var deliveries := 0
	var peak := 0.0
	var reached := false
	var unloaded := false
	var last := 0
	var index: int = miner.special.get(Dock.KEY, {}).get("index", -1)
	var previous: Vector2 = miner.position
	var traveled := 0.0
	var backtrack := 0.0
	var axis := Vector2.ZERO
	var seconds := 0.0
	var idle_ticks := 0
	var max_turn := 0.0
	var heading: float = miner.hull_angle
	var last_leg := ""
	var first_exit := not fixed
	var goal := 20 if fixed else 55
	var legs := PackedStringArray()
	for tick in 96000:
		await world.get_tree().physics_frame
		var dt: float = miner.get_physics_process_delta_time()
		seconds += BattleClock.native_delta(dt)
		Route.Reserve.advance(world, dt)
		var order: Dictionary = miner.special.get(Dock.KEY, {})
		var leg: String = order.get("leg", "")
		if index < 0: index = order.get("index", -1)
		var rig = Dock.resolve(world, index)
		if rig == null or not is_instance_valid(miner.home_base):
			test.expect(false, "Missing assigned rig or refinery")
			break
		var home = miner.home_base
		axis = Dock.front(rig)
		if deliveries > 0 and leg in ["mine_lane","ref_lane","mine_out","ref_out","ref_in","mine_in"] and last_leg not in ["unload","load"]:
			if miner.position.distance_to(previous) < 0.01:
				idle_ticks += 1
			max_turn = maxf(max_turn, absf(angle_difference(heading, miner.hull_angle)))
		heading = miner.hull_angle
		if leg != last_leg:
			legs.append(leg)
			last_leg = leg
		var step: Vector2 = miner.position - previous
		if first_exit:
			test.expect(step.dot(home.dock_outward()) >= -0.01 and step.length() <= miner.move_speed * miner.terrain_move_factor() * dt + 0.1 and Vector2.from_angle(heading).dot(home.dock_outward()) > 0.98, "First departure forward, no teleport")
			if leg != "ref_out": first_exit = false
		previous = miner.position
		traveled += step.length()
		if deliveries > 0:
			var toward := 1.0 if peak > 0 else -1.0
			backtrack += maxf(0.0, -toward * step.dot(axis))
		if leg == "load" and not reached:
			reached = order.index == index and miner.position.distance_to(Dock.pad(rig)) < 2.0
			test.expect(reached and absf(angle_difference(miner.hull_angle, (-axis).angle())) < 0.16, "Mine position and heading")
		if leg == "unload" and not unloaded:
			unloaded = miner.position.distance_to(Route.point(home, 1)) < 1.0
			test.expect(unloaded and absf(angle_difference(miner.hull_angle, axis.angle())) < 0.16, "Refinery position and heading")
		peak = maxf(peak, miner.cargo)
		if tick - last >= 1200:
			print("STALL ", layout, " fixed=", fixed, " trips=", deliveries, " pos=", miner.position, " state=", miner.harvest_state, " order=", order, " home=", home.position, " start=", Route.point(home,0), " mine=", Dock.pad(rig), " path=", miner._path_pts, " cargo=", miner.cargo, " legs=", legs)
			break
		if peak <= 0 or miner.cargo > 0: continue
		deliveries += 1
		print("TRIP ", layout, " fixed=", fixed, " n=", deliveries, " length=", traveled, " backward=", backtrack, " ticks=", tick-last, " legs=", legs)
		last = tick
		test.expect(peak == 40 and world.funds - start == deliveries * 1000 and reached and unloaded, "Full load and exact income %s fixed=%s trip=%d" % [layout, fixed, deliveries])
		if deliveries > 1:
			test.expect(idle_ticks == 0 and max_turn < 0.12, "Continuous travel idle=%s turn=%s" % [idle_ticks,max_turn])
			test.expect(backtrack < 2 and traveled <= 2.1 * Dock.pad(rig).distance_to(Route.point(home, 1)), "No extra reversal or detour")
			test.expect(legs.count("load") == 1 and legs.count("unload") == 1 and legs.count("mine_lane") == 1 and legs.count("ref_lane") == 1 and legs.find("load") < legs.find("unload"), "One visit per station")
		traveled = 0
		backtrack = 0
		legs.clear()
		peak = 0
		reached = false
		unloaded = false
		if deliveries == goal: break
	print("ORE_LOOPS ", layout, " fixed=", fixed, " trips=", deliveries, " income=", world.funds-start, " seconds=", seconds, " idle=", idle_ticks, " max_turn=", max_turn)
	test.expect(deliveries == goal and (fixed or seconds >= 600.0), "Continuous natural supply " + layout)

static func resume_delivery(test, world, miner) -> void:
	var index: int = miner.special[Dock.KEY].index
	const Reserve = preload("res://scripts/world/ra3_ore_reserve.gd")
	var entry := Reserve.entry(world,index)
	test.expect(entry.left == 1800, "75 full loads debited once")
	# 完成运输回归后，单独检查矿井边界，不改车内货物或资金。
	var boundary := {"allied_state":{}}
	for i in 120:
		var amount := Reserve.take(boundary, 0, 40)
		test.expect(amount == 40.0, "Full native load %d" % i)
	test.expect(Reserve.take(boundary, 0, 40) == Reserve.LOW_LOAD and Reserve.entry(boundary, 1).left == Reserve.CAPACITY, "Independent deposits and low yield")
	entry.left = 7
	var before: float = world.funds
	for frame in 600:
		await world.get_tree().physics_frame
		Reserve.advance(world, miner.get_physics_process_delta_time())
		if miner.harvest_state == "unloading" and miner._unload_timer < miner.unload_time * 0.7: break
	test.expect(miner.harvest_state == "unloading" and miner.cargo == 7 and world.funds == before, "Partial load pending")
	if miner.harvest_state != "unloading": return
	var remaining: float = miner._unload_timer
	var snap := Snapshot.new().capture(world)
	Snapshot.new().restore(world, snap)
	var restored: Array = world.units.filter(func(u): return u.side == "ally" and u.unit_id == "R3S_MINER" and u.special.has(Dock.KEY))
	test.expect(restored.size() == 1, "Restored Soviet miner")
	if restored.size() != 1: return
	miner = restored[0]
	for b in world.buildings: b._buildup_play = -1
	miner.process_mode = Node.PROCESS_MODE_ALWAYS
	world.paused = false
	world.get_tree().paused = false
	test.expect(is_equal_approx(miner._unload_timer, remaining) and miner.special[Dock.KEY].leg == "unload", "Preserve unload phase")
	for frame in 180:
		await world.get_tree().physics_frame
		Reserve.advance(world, miner.get_physics_process_delta_time())
		if world.funds > before: break
	test.expect(world.funds == before + 175 and miner.cargo == 0 and Reserve.entry(world,index).left == 0, "Partial load paid once after restore")
	for frame in 480:
		await world.get_tree().physics_frame
		Reserve.advance(world, miner.get_physics_process_delta_time())
		if world.funds > before + 175: break
	print("ORE_RESTORE ", world.map_layout(), " income=", world.funds-before, " leg=", miner.special.get(Dock.KEY))
	test.expect(is_equal_approx(world.funds, before + 415), "Depleted mine pays 240")
	miner.order_stop()
	test.expect(not miner.special.has(Dock.KEY) and not miner._dock_locked, "Stop releases ore route")
