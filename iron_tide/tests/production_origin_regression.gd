extends "res://tests/selection_regression.gd"

const Airport = preload("res://scripts/buildings/airport_dock.gd")

func make_building(id: String, point: Vector2):
	var b = battle._place_building(id, "ally", point, true)
	b.process_mode = Node.PROCESS_MODE_DISABLED
	b._buildup_play = -1.0
	return b

func produce(b, id: String):
	# Start from a paid-for-production order, exercising the actual timed queue,
	# money, completion, spawn and producer/rally paths rather than direct spawn.
	var before: int = battle.units.size()
	b.production.assign([id]); b.progress = 0.0; b.production_paid = 0.0
	b._process(10000.0)
	if not b.production.is_empty(): return null
	var produced = null
	for i in range(before, battle.units.size()):
		var candidate = battle.units[i]
		if is_instance_valid(candidate) and candidate.unit_id == id and produced == null:
			produced = candidate
	# Remove any bonus reinforcement units spawned as a side effect of production milestones.
	for i in range(battle.units.size() - 1, before - 1, -1):
		var extra = battle.units[i]
		if extra != produced:
			remove_unit(extra)
	return produced

func remove_unit(u) -> void:
	if is_instance_valid(u): battle.units.erase(u); u.free()

func photo(label: String, producer) -> void:
	if DisplayServer.get_name() == "headless": return
	battle._update_depth_order()
	battle.camera.position = producer.position
	battle.camera.zoom = Vector2(3, 1.5)
	battle.camera.reset_smoothing(); battle.camera.force_update_scroll()
	await get_tree().process_frame
	await RenderingServer.frame_post_draw
	stage.get_texture().get_image().save_png(output_dir.path_join(label + ".png"))

func exercise_mode(mode: String) -> void:
	BattleRequest.configure_skirmish(mode, {"map_size": 5000, "starting_funds": 100000, "fog_of_war": false})
	screen = load("res://scenes/battle.tscn").instantiate()
	stage.add_child(screen); battle = screen.battle
	screen.process_mode = Node.PROCESS_MODE_DISABLED
	check(battle.units.filter(func(u): return u.side == "ally" and u.unit_id == "CMIN").size() == 2, mode + ": opening retains both miners")
	for initial in battle.buildings:
		if initial.side == "ally" and initial.building_id == "GAPILE":
			check(initial._spawn_point("E1") != Vector2.INF, mode + ": starting barracks has a usable physical exit", str(ProductionExit.origin(initial, GameData.get_unit("E1"))))
	for actor in battle.units + battle.buildings: actor.free()
	battle.units.clear(); battle.buildings.clear()
	for group in ["obstacles", "resource_nodes"]:
		for actor in get_tree().get_nodes_in_group(group): actor.free()
	battle.water_rects.clear(); battle.path_service.set_water([])
	battle._refresh_pathing()
	battle.power_low = false; battle.funds = 1000000
	GM.god_mode = false; GM.no_build_time = false; GM.infinite_funds = false
	var prerequisites := ["GACNST", "GAPOWR", "GAPILE", "GAREFN", "GAWEAP", "GAAIRC", "GATECH", "GADEPT", "GAROBO",
		"NACNST", "NAPOWR", "NAHAND", "NAREFN", "NARADR", "NATECH", "YACNST", "YAPOWR", "YABRCK", "YAREFN"]
	for i in prerequisites.size(): make_building(prerequisites[i], Vector2(400 + (i % 5) * 260, 400 + (i / 5) * 240))
	if mode == MatchRules.EXTENDED:
		var base = make_building("GACNST", Vector2(1520, 1550))
		base.special[Ra3Clearance.KEY] = {"tier":3, "target":0, "paused":false, "elapsed":0.0, "paid":0.0}
	battle.power_low = false
	var prefix := mode + ": "
	for spec in [
		["GAPILE", ["E1", "GGI", "ENGINEER", "DOG", "JUMPJET"]],
		["GAWEAP", ["MTNK", "FV", "BFRT", "CMIN", "AMCV", "SHAD", "R3MIRAGE"]],
		["NAWEAP", ["HTNK", "HARV", "APOC", "ZEP"]],
		["YAWEAP", ["LTNK", "YTNK"]],
		["GAREFN", ["CMIN"]],
	]:
		var b = make_building(spec[0], Vector2(1800, 1800))
		battle._refresh_pathing()
		if spec[0] in ["GAWEAP", "NAWEAP", "YAWEAP"]:
			check(ProductionExit.supported(b) and ProductionExit.has_door_overlay(b), prefix + spec[0] + " uses calibrated front door and roof port")
		if spec[0] == "YAWEAP":
			var disk_pt: Vector2 = b._spawn_point("DISK")
			check(disk_pt.is_finite(), prefix + "YAWEAP roof hatch produces DISK")
		for id in spec[1]:
			if id == "R3MIRAGE" and mode == MatchRules.RA2: continue
			var ud := GameData.get_unit(id)
			var uses_rollout := ProductionExit.has_door_rollout(b, ud)
			var expected: Vector2 = b._spawn_point(id)
			check(expected != Vector2.INF, prefix + spec[0] + " has legal port for " + id)
			var money: float = battle.funds
			var u = produce(b, id)
			check(is_instance_valid(u), prefix + id + " completes real production")
			if not is_instance_valid(u): continue
			u.process_mode = Node.PROCESS_MODE_DISABLED
			if uses_rollout:
				check(u.position.is_equal_approx(ProductionExit.door_origin(b)), prefix + spec[0] + " " + id + " starts inside the front doorway")
				check(str(u.special.get("production_exit_stage", "")) == "ramp" and u.special.get("production_exit_point", Vector2.INF).is_equal_approx(expected), prefix + spec[0] + " " + id + " rolls out toward declared exit")
				check(u.z_index == b.z_index + 1, prefix + spec[0] + " " + id + " sorts between doorway floor and roof frame")
			else:
				check(u.position.is_equal_approx(expected), prefix + id + " appears at declared port without relocation")
			check(is_equal_approx(u.hull_angle, ProductionExit.direction(b).angle()), prefix + id + " faces away from its actual exit")
			check(is_equal_approx(money - battle.funds, float(ud.cost)), prefix + id + " charges exactly once")
			if id == "SHAD":
				await photo(mode + "-roof-calibration", b)
				if DisplayServer.get_name() != "headless":
					check(u.art_center().distance_to(ProductionExit.art_point(b, Vector2(155, 145))) < 1.0, prefix + "rendered helicopter body aligns with roof hatch")
			elif not u.is_air:
				check(not ProductionExit.near_footprint(b, expected, u.radius), prefix + id + " clears physical producer footprint")
			if id in ["MTNK", "HTNK", "LTNK", "E1", "CMIN", "SHAD"]: await photo(mode + "-" + spec[0] + "-" + id, b)
			if id in ["MTNK", "HTNK", "LTNK"]:
				check(u.has_move_order, prefix + spec[0] + " default departure clears fixed vehicle port")
				# Busy doorway holds the next unit in queue without double-charging until the doorway clears.
				check(ProductionExit.door_busy(b), prefix + spec[0] + " doorway reports busy while unit is still inside")
				# Actual movement drives the vehicle straight out of the doorway to its exterior clearance point.
				u.process_mode = Node.PROCESS_MODE_ALWAYS
				u.set_physics_process(false)
				await get_tree().physics_frame
				var cleared_door := false
				for tick in 90:
					u._physics_process(1.0 / 60.0)
					await get_tree().physics_frame
					if not ProductionExit.door_busy(b) and str(u.special.get("production_exit_stage", "")) != "ramp":
						cleared_door = true
						break
				check(cleared_door, prefix + spec[0] + " vehicle drives out of the doorway under physics")
				u.process_mode = Node.PROCESS_MODE_DISABLED
				if id == "MTNK":
					# Park the first tank at the exterior port to verify occupied-port offset while the doorway is free.
					ProductionExit.clear_rollout(u)
					u.position = expected
					var shifted: Vector2 = b._spawn_point(id)
					check(shifted != Vector2.INF and shifted != expected and shifted.distance_to(expected) <= 160.01, prefix + "occupied door shifts to a nearby free position")
					check((shifted - expected).dot(ProductionExit.direction(b)) >= -0.01, prefix + "offset never goes behind the exit")
					check(b._spawn_point(id) == shifted and shifted.distance_to(u.position) >= u.radius * 2.0 + 2.0, prefix + "offset is deterministic and clears the existing unit")
					var saved_cost: PackedFloat32Array = battle.path_service.cost.duplicate()
					battle.path_service.cost.fill(-1.0)
					b.production.assign([id]); b.progress = GameData.ra2_build_time(ud) / b.build_speed
					b.production_paid = float(ud.cost)
					var count: int = battle.units.size()
					money = battle.funds
					b._process(10.0)
					check(b.exit_blocked and battle.units.size() == count and battle.funds == money, prefix + "blocked ready unit keeps payment and queue")
					battle.path_service.cost = saved_cost
					b._process(0.0)
					check(b.production.is_empty() and battle.units.size() == count + 1 and battle.funds == money and battle.units[-1].position.is_equal_approx(ProductionExit.door_origin(b)) and battle.units[-1].special.get("production_exit_point", Vector2.INF).is_equal_approx(shifted), prefix + "clearing nearby space releases paid unit through doorway targeting offset")
					remove_unit(battle.units[-1])
					# Real departure from the exterior port reopens the original exit.
					u.process_mode = Node.PROCESS_MODE_ALWAYS
					u.set_physics_process(false)
					await get_tree().physics_frame
					for tick in 180:
						u._physics_process(1.0 / 60.0)
						await get_tree().physics_frame
					check(u.position.distance_to(expected) > u.radius * 2.0 + 2.0 and b._spawn_point(id) == expected, prefix + "real default departure reopens original exit")
					u.process_mode = Node.PROCESS_MODE_DISABLED
			remove_unit(u)
		if b.building_id in ["GAWEAP", "NAWEAP", "YAWEAP"]:
			var sample_uid: String = {"GAWEAP": "MTNK", "NAWEAP": "HTNK", "YAWEAP": "LTNK"}[b.building_id]
			var blocker_bid: String = {"GAWEAP": "GACNST", "NAWEAP": "NACNST", "YAWEAP": "YACNST"}[b.building_id]
			var door_dir: Vector2 = ProductionExit.direction(b)
			var ramp_pos: Vector2 = ProductionExit.ramp_exit(b, GameData.get_unit(sample_uid))
			var blocker = make_building(blocker_bid, ramp_pos + door_dir * 45.0)
			battle._refresh_pathing()
			var blocked_info := ProductionExit.resolve(b, sample_uid)
			check(blocked_info.point != Vector2.INF and not bool(blocked_info.rollout) and not bool(blocked_info.wait_door),
				prefix + b.building_id + " blocked doorway switches to random exterior fallback")
			var distinct_pts: Dictionary = {}
			var all_clear := true
			var unit_radius := float(GameData.get_unit(sample_uid).get("radius", 8.0))
			for _k in 24:
				var info := ProductionExit.resolve(b, sample_uid)
				var pt: Vector2 = info.point
				if pt == Vector2.INF or bool(info.rollout) or battle.path_service.is_blocked(pt) \
						or ProductionExit.near_footprint(b, pt, unit_radius) \
						or ProductionExit.near_footprint(blocker, pt, unit_radius):
					all_clear = false
					break
				distinct_pts[Vector2i(roundi(pt.x), roundi(pt.y))] = true
			check(all_clear and distinct_pts.size() >= 2,
				prefix + b.building_id + " blocked doorway randomizes across multiple valid perimeter spots", distinct_pts.size())
			var spawned_batch: Array = []
			for _n in 3:
				var v = produce(b, sample_uid)
				check(is_instance_valid(v), prefix + b.building_id + " blocked doorway completes vehicle production")
				if not is_instance_valid(v): break
				v.process_mode = Node.PROCESS_MODE_DISABLED
				check(not v.special.has("production_exit_point") and not v.position.is_equal_approx(ProductionExit.door_origin(b)),
					prefix + b.building_id + " fallback spawn skips blocked doorway rollout")
				check(not battle.path_service.is_blocked(v.position) and not ProductionExit.near_footprint(b, v.position, v.radius) \
						and not ProductionExit.near_footprint(blocker, v.position, v.radius),
					prefix + b.building_id + " fallback spawn avoids factory and doorway blocker")
				var outward: Vector2 = b.global_position.direction_to(v.position)
				check(v.aim_dir.dot(outward) > 0.98, prefix + b.building_id + " fallback vehicle faces outward from factory")
				check(spawned_batch.all(func(other): return other.position.distance_to(v.position) >= other.radius + v.radius),
					prefix + b.building_id + " consecutive fallback vehicles do not overlap")
				spawned_batch.append(v)
			for v in spawned_batch: remove_unit(v)
			battle.buildings.erase(blocker); blocker.free()
			battle._refresh_pathing()
			var restored_info := ProductionExit.resolve(b, sample_uid)
			check(restored_info.point != Vector2.INF and bool(restored_info.rollout) and not bool(restored_info.wait_door),
				prefix + b.building_id + " removing doorway blocker restores front-door rollout")
			var squat = battle.spawn_unit("E1", "ally", ProductionExit.door_origin(b))
			squat.process_mode = Node.PROCESS_MODE_DISABLED
			var unit_blocked := ProductionExit.resolve(b, sample_uid)
			check(unit_blocked.point != Vector2.INF and not bool(unit_blocked.rollout) and not bool(unit_blocked.wait_door),
				prefix + b.building_id + " external unit squatting in doorway triggers random fallback")
			remove_unit(squat)
		if b.building_id == "GAPILE":
			var squad: Array = []
			for uid in ["E1", "GGI", "GGI", "E1"]:
				var recruit = produce(b, uid)
				if not is_instance_valid(recruit): break
				check(squad.all(func(other): return other.position.distance_to(recruit.position) >= other.radius + recruit.radius), prefix + "successive recruits clear occupied exit")
				squad.append(recruit)
			check(squad.size() == 4, prefix + "four consecutive recruits leave the barracks")
			for recruit in squad: remove_unit(recruit)
		battle.buildings.erase(b); b.free()
	# Each production airport must use its own four real pads, even with another
	# empty airport nearby. En-route aircraft keep their reservations.
	var airport = make_building("GAAIRC", Vector2(2000, 2000))
	var spare = make_building("GAAIRC", Vector2(2700, 2000))
	for slot in 4:
		var expected := Airport.production_point(airport, "ORCA")
		var plane = produce(airport, "ORCA")
		check(is_instance_valid(plane), prefix + "airport produces slot " + str(slot))
		if not is_instance_valid(plane): continue
		plane.process_mode = Node.PROCESS_MODE_DISABLED
		check(plane.position.is_equal_approx(expected) and plane.logistics.home == airport and plane.logistics.dock_slot == slot and plane.logistics.air_state == "parked", prefix + "exact reserved pad and producer retained " + str(slot))
	check(airport._spawn_point("ORCA") == Vector2.INF and spare._spawn_point("ORCA") != Vector2.INF, prefix + "full airport cannot spawn aircraft at another factory")
	var funds: float = battle.funds
	var count: int = battle.units.size()
	produce(airport, "ORCA")
	check(airport.exit_blocked and battle.units.size() == count and airport.production == ["ORCA"], prefix + "full local pads retain completed production")
	check(is_equal_approx(funds - battle.funds, float(GameData.get_unit("ORCA").cost)), prefix + "blocked aircraft paid once")
	await photo(mode + "-airport-pads", airport)
	for u in battle.units.duplicate(): remove_unit(u)
	var yard = make_building("GAYARD", Vector2(3500, 3500))
	battle.water_rects.assign([Rect2(Vector2.ZERO, Vector2(5000, 5000))])
	battle.path_service.set_water(battle.water_rects); battle._refresh_pathing()
	for id in ["DEST", "AEGIS", "CARRIER", "LCRF", "DLPH"]:
		var p: Vector2 = yard._spawn_point(id)
		var u = produce(yard, id)
		check(p != Vector2.INF and is_instance_valid(u), prefix + "shipyard port produces " + id)
		if not is_instance_valid(u): continue
		u.process_mode = Node.PROCESS_MODE_DISABLED
		check(u.position.is_equal_approx(p) and battle.in_water_world(p), prefix + id + " stays at water exit")
		if id == "DEST": await photo(mode + "-shipyard", yard)
		remove_unit(u)
	screen.free()
	Ra2Sfx.stop_all(); Music.stop(); Music.player.stream = null
	await get_tree().process_frame
	OS.delay_msec(150)
