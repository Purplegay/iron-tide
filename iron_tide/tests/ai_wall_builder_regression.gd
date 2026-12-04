extends "res://tests/ground_control_regression.gd"
const WallBuilder = preload("res://scripts/world/ai_wall_builder.gd")
const Brutal = preload("res://scripts/world/brutal_three.gd")
const BaseAccess = preload("res://scripts/world/ai_base_access.gd")

func _ready() -> void:
	output_dir = OS.get_environment("IRON_TIDE_REPORT_DIR")
	if output_dir.is_empty() or not OS.get_user_data_dir().contains("CodexIronTideValidation"):
		get_tree().quit(2)
		return
	await run_all()
	FileAccess.open(output_dir.path_join("result.json"), FileAccess.WRITE).store_string(JSON.stringify({"checks": checks, "failed": failed}, "  "))
	print("AI WALL BUILDER checks=", checks.size(), " failed=", failed)
	get_tree().quit(0 if failed == 0 else 1)

func run_all() -> void:
	await verify_single_ai_factions()
	await verify_easy_disabled_and_prereq_gate()
	await verify_superweapon_priority_and_repair()
	await verify_factory_lane_and_threat_guard()
	await verify_house_ai_multi_faction_and_save()
	await verify_brutal_yuri_wall_id()
	await verify_soviet_connections()
	await verify_soviet_opening()

func verify_soviet_opening() -> void:
	_spawn_skirmish("苏联 (RA3)", 6, MatchRules.EXTENDED)
	var walls: Array = battle.buildings.filter(func(b): return b.side == "enemy" and b.building_id == "R3S_WALL")
	var axes := 0
	var isolated := 0
	for wall in walls:
		if wall.soviet_wall_mask == 0: isolated += 1
		if wall.soviet_wall_mask == 5: axes |= 1
		if wall.soviet_wall_mask == 10: axes |= 2
	check(walls.size() >= 4 and axes == 3 and isolated == 0, "Soviet AI builds connected walls along both axes", [walls.size(), axes, isolated])
	var x := 800.0
	for id in ["R3S_BARR", "R3S_FACT", "R3S_REF"]:
		var line: Building = battle._place_building(id, "enemy", Vector2(x, 1600), true)
		x += 400.0
		for facing in 4:
			line.set_cnc4_facing(facing)
			var direction := Vector2.from_angle(facing * PI / 2)
			var front := line.position + direction * (line.footprint_clearance(direction) + 120.0)
			check(Brutal.in_soviet_exit(line, front) and not Brutal.in_soviet_exit(line, front + direction.orthogonal() * 100.0), "%s reserved exit facing %d" % [id, facing])
	var model := {"hull": Node3D.new(), "model_scale": 0.64, "source": {"meshes": []}, "_mesh_entries": []}
	for layer in ["", "SBWALLHUB", "SBWALLHUB", "SBWALLHUB_BLD"]:
		model.source.meshes.append({"layer": layer})
		var mesh := Node3D.new()
		model.hull.add_child(mesh)
		model._mesh_entries.append({"node": mesh})
	for mask in 16:
		Cnc4BuildingModel.T1Layers.wall_pose(model, mask)
		var hub := mask not in [1, 2, 4, 5, 8, 10]
		check(model.hull.get_child(0).visible != hub and model.hull.get_child(1).visible == hub and model.hull.get_child(2).visible == hub and not model.hull.get_child(3).visible, "wall layers mask %d" % mask)
	model.hull.free()
	await finish()

func verify_soviet_connections() -> void:
	_spawn_skirmish("尤里", 1)
	var p := Vector2(1600, 1600)
	var center = battle._place_building("R3S_WALL", "ally", p, true)
	check(WallArt.soviet_hub(center.soviet_wall_mask), "isolated Soviet hub")
	battle._place_building("R3S_WALL", "ally", p + Vector2.DOWN * 40, true)
	check(center.soviet_wall_mask == 2 and is_equal_approx(center.cnc4_world_angle(), PI / 2), "vertical Soviet segment")
	var right = battle._place_building("R3S_WALL", "ally", p + Vector2.RIGHT * 40, true)
	check(center.soviet_wall_mask == 3 and WallArt.soviet_hub(3) and right.cnc4_world_angle() == 0.0, "corner hub and horizontal arm")
	battle._place_building("R3S_WALL", "enemy", p + Vector2.UP * 40, true)
	check(center.soviet_wall_mask == 3, "enemy wall excluded")
	right.queue_free()
	await get_tree().process_frame
	check(center.soviet_wall_mask == 2 and not WallArt.soviet_hub(2), "removing arm restores straight wall")
	await finish()

func _spawn_skirmish(country: String, difficulty: int, mode := MatchRules.RA2) -> void:
	BattleRequest.configure_skirmish(mode, {"difficulty": difficulty, "enemy_country": country, "map_size": 3200, "starting_funds": 20000, "fog_of_war": false})
	screen = load("res://scenes/battle.tscn").instantiate()
	add_child(screen)
	screen.process_mode = Node.PROCESS_MODE_DISABLED
	battle = screen.battle
	battle.paused = false
	get_tree().paused = false
	if battle.fog != null: battle.fog._process(1.0)

func _place_open(id: String, side: String, near: Vector2, min_ring := 7) -> Building:
	var data := GameData.get_building(id)
	for ring in range(min_ring, 20):
		for step in 24:
			var p: Vector2 = battle.snap_build_pos(near + Vector2.RIGHT.rotated(TAU * step / 24.0) * 40.0 * ring)
			if battle.build_spot_ok(p, data, true, side).ok and BaseAccess.placement_ok(battle, side, data, p):
				var b = battle._place_building(id, side, p, true)
				if b != null:
					b._buildup_play = -1.0
					return b
	return null

func _setup_full_base(owner: String, faction: String, extra_power := 0) -> Dictionary:
	var yard = battle.buildings.filter(func(b): return b.side == owner and b.is_hq)[0]
	var power_id: String = {"allied": "GAPOWR", "soviet": "NAPOWR", "yuri": "YAPOWR"}[faction]
	var ids: Array = {
		"allied": ["GAPILE", "GAREFN", "GAWEAP"],
		"soviet": ["NAHAND", "NAREFN", "NAWEAP"],
		"yuri": ["YABRCK", "YAREFN", "YAWEAP"],
	}[faction]
	var placed := {"yard": yard}
	var owned_now: Array = battle.owned_building_ids(owner)
	for i in (10 + extra_power):
		_place_open(power_id, owner, yard.position)
	for id in ids:
		if not owned_now.has(id):
			var b := _place_open(id, owner, yard.position)
			if b != null:
				placed[id] = b
				owned_now.append(id)
	# Satisfy air + ground defense quotas so the defense lane naturally reaches wall planning.
	var aa_id: String = {"allied": "NASAM", "soviet": "NAFLAK", "yuri": "YAGGUN"}[faction]
	var def_id: String = {"allied": "GAPILL", "soviet": "NALASR", "yuri": "YAGGUN"}[faction]
	for i in 5:
		_place_open(aa_id, owner, yard.position)
	for i in 8:
		_place_open(def_id, owner, yard.position)
	battle._update_power()
	battle._refresh_pathing()
	return placed

func verify_single_ai_factions() -> void:
	for row in [
		{"country": "美国", "faction": "allied", "wall": "GAWALL", "sw": "GAWEAT"},
		{"country": "苏俄", "faction": "soviet", "wall": "NAWALL", "sw": "NAMISL"},
		{"country": "尤里", "faction": "yuri", "wall": "GAFWLL", "sw": "YAPPET"},
	]:
		_spawn_skirmish(row.country, 1)
		var ai = battle.skirmish_ai
		var tag: String = "single_" + row.faction + " "
		check(WallBuilder.wall_id(ai) == row.wall, tag + "maps faction to expected wall id " + row.wall)
		check(WallBuilder.protected_structure(battle.buildings.filter(func(b): return b.side == "enemy" and b.is_hq)[0]), tag + "construction yard is ProtectWithWall")
		_setup_full_base("enemy", row.faction)
		battle.enemy_funds = 15000.0
		var walls_before: int = battle.wall_cells.size()
		# Run full paid defense build + deliver cycles so corners bridge automatically.
		var queued := 0
		var non_wall_spent := 0.0
		for cycle in 3:
			ai._try_build()
			# Keep only the defense queue active for exact wall-spend accounting.
			for j in battle.enemy_struct_queue.duplicate():
				if j.id != row.wall:
					battle.enemy_struct_queue.erase(j)
			if battle.enemy_struct_queue.any(func(j): return j.id == row.wall):
				queued += 1
				var pre: float = battle.enemy_funds
				battle._tick_structure_queue(60.0)
				ai._try_build()
				non_wall_spent += pre - battle.enemy_funds
				for j in battle.enemy_struct_queue.duplicate():
					if j.id != row.wall: battle.enemy_struct_queue.erase(j)
		var enemy_walls: Array = battle.buildings.filter(func(b): return battle.actor_alive(b) and b.side == "enemy" and b.building_id == row.wall)
		var added: int = battle.wall_cells.size() - walls_before
		var spent: float = non_wall_spent
		var unit_cost: float = float(GameData.get_building(row.wall).cost)
		check(queued >= 2, tag + "walls enter paid defense queue across cycles")
		check(enemy_walls.size() == added and added >= 4, tag + "anchored placement + bridging builds connected perimeter segments", [enemy_walls.size(), added])
		check(is_equal_approx(spent, float(added) * unit_cost), tag + "exact per-segment payment matches wall count", [spent, float(added) * unit_cost])
		check(battle.enemy_struct_ready.is_empty(), tag + "no ready wall left stuck")
		var non_wall_count: int = ai.Retail.structure_count(battle.owned_building_ids("enemy"))
		check(non_wall_count == battle.owned_building_ids("enemy").size() - enemy_walls.size(), tag + "walls are excluded from Retail structure_count quotas")
		await finish()

func verify_easy_disabled_and_prereq_gate() -> void:
	# Easy difficulty (0) must not build walls.
	_spawn_skirmish("尤里", 0)
	var ai = battle.skirmish_ai
	_setup_full_base("enemy", "yuri")
	battle.enemy_funds = 15000.0
	check(not WallBuilder.enabled(ai), "easy difficulty disables AI wall builder")
	ai._try_build()
	check(not battle.enemy_struct_queue.any(func(j): return j.id == "GAFWLL"), "easy AI never queues walls")
	await finish()

	# Normal difficulty without war factory yet must not queue walls.
	_spawn_skirmish("美国", 1)
	ai = battle.skirmish_ai
	for b in battle.buildings.duplicate():
		if b.side == "enemy" and not b.is_hq:
			battle.buildings.erase(b)
			b.free()
	var yard = battle.buildings.filter(func(b): return b.side == "enemy" and b.is_hq)[0]
	_place_open("GAPOWR", "enemy", yard.position)
	_place_open("GAPILE", "enemy", yard.position)
	battle._update_power()
	battle._refresh_pathing()
	battle.enemy_funds = 15000.0
	check(not WallBuilder.request_wall(ai, battle.owned_building_ids("enemy")), "missing refinery/factory blocks wall request")
	# Once refinery + factory exist but defenses are missing, AA/turrets take priority over walls.
	_place_open("GAREFN", "enemy", yard.position)
	_place_open("GAWEAP", "enemy", yard.position)
	battle._update_power()
	battle._refresh_pathing()
	ai._try_build()
	check(not battle.enemy_struct_queue.any(func(j): return j.id == "GAWALL"), "AA and ground defenses take priority over walls when defense quota is unmet")
	await finish()

func verify_superweapon_priority_and_repair() -> void:
	_spawn_skirmish("尤里", 2)
	var ai = battle.skirmish_ai
	var placed := _setup_full_base("enemy", "yuri", 4)
	var yard: Building = placed.yard
	var tech := _place_open("YATECH", "enemy", yard.position)
	var sw := _place_open("YAPPET", "enemy", yard.position)
	battle._update_power()
	battle._refresh_pathing()
	check(tech != null and sw != null and not battle.side_power_low("enemy"), "placed Yuri tech lab and Psychic Dominator with positive power")
	check(WallBuilder.protected_structure(tech) and WallBuilder.protected_structure(sw), "Yuri tech and superweapon flagged ProtectWithWall")
	battle.enemy_funds = 20000.0
	var first_site := WallBuilder.next_site(ai, "GAFWLL")
	var sw_cells := WallBuilder.perimeter_cells(battle, sw)
	check(sw_cells.has(WallArt.cell_at(first_site)), "superweapon perimeter prioritized before tech lab and construction yard")
	# Build around superweapon until at least 6 walls exist around it, then destroy one and verify repair.
	for cycle in 5:
		ai._try_build()
		for j in battle.enemy_struct_queue.duplicate():
			if j.id != "GAFWLL": battle.enemy_struct_queue.erase(j)
		if battle.enemy_struct_queue.any(func(j): return j.id == "GAFWLL"):
			battle._tick_structure_queue(60.0)
			ai._try_build()
			for j in battle.enemy_struct_queue.duplicate():
				if j.id != "GAFWLL": battle.enemy_struct_queue.erase(j)
	var sw_walls: Array = battle.buildings.filter(func(b): return battle.actor_alive(b) and b.side == "enemy" and b.building_id == "GAFWLL" and sw_cells.has(WallArt.cell_at(b.position)))
	check(sw_walls.size() >= 6, "Psychic Dominator gets multi-segment GAFWLL enclosure", [sw_walls.size()])
	var victim: Building = sw_walls[0]
	var victim_cell := WallArt.cell_at(victim.position)
	victim.receive_hit(100000.0, "explosion", {}, null, "AP")
	await get_tree().process_frame
	await get_tree().process_frame
	check(not battle.wall_cells.has(victim_cell), "destroyed wall removed from wall_cells")
	var repaired := false
	for cycle in 6:
		ai._try_build()
		for j in battle.enemy_struct_queue.duplicate():
			if j.id != "GAFWLL": battle.enemy_struct_queue.erase(j)
		if battle.enemy_struct_queue.any(func(j): return j.id == "GAFWLL"):
			battle._tick_structure_queue(60.0)
			ai._try_build()
			for j in battle.enemy_struct_queue.duplicate():
				if j.id != "GAFWLL": battle.enemy_struct_queue.erase(j)
		if battle.wall_cells.has(victim_cell):
			repaired = true
			break
	check(repaired, "battle-damaged perimeter gap is repaired through normal paid queue")
	await finish()

func verify_factory_lane_and_threat_guard() -> void:
	_spawn_skirmish("苏俄", 2)
	var ai = battle.skirmish_ai
	var placed := _setup_full_base("enemy", "soviet")
	var yard: Building = placed.yard
	battle.enemy_funds = 20000.0
	var lanes := BaseAccess.lanes(battle, "enemy")
	var target_site := WallBuilder.next_site(ai, "NAWALL")
	check(target_site.is_finite(), "soviet base has valid wall site")
	# Enemy combat unit adjacent to site defers placing on that threatened cell.
	var raider = battle.spawn_unit("MTNK", "ally", target_site + Vector2(60.0, 0.0))
	check(not WallBuilder.site_ok(battle, "enemy", "NAWALL", target_site, true), "nearby enemy combat unit defers wall on threatened cell")
	raider.free()
	battle.units.erase(raider)
	# Build several cycles and assert no placed wall invades any production exit lane.
	for cycle in 6:
		ai._try_build()
		if battle.enemy_struct_queue.any(func(j): return j.id == "NAWALL"):
			battle._tick_structure_queue(60.0)
			ai._try_build()
	var lane_violation := false
	for b in battle.buildings:
		if not battle.actor_alive(b) or b.side != "enemy" or not b.is_wall_type: continue
		var fp := Placement.aabb(b.footprint_poly(), b.position)
		for lane in lanes:
			if fp.intersects(lane.rect, true):
				lane_violation = true
				break
	check(not lane_violation, "no AI wall or bridged segment invades factory/refinery exit lanes")
	await finish()

func verify_house_ai_multi_faction_and_save() -> void:
	BattleRequest.configure_skirmish(MatchRules.RA2, {
		"map_layout": "yr_crctbrd",
		"opening": "prebuilt",
		"difficulty": 2,
		"starting_funds": 20000,
		"fog_of_war": false,
		"houses": [
			{"country": "美国", "team": 1},
			{"country": "尤里", "team": 2, "difficulty": 2},
			{"country": "苏俄", "team": 3, "difficulty": 1},
		]
	})
	screen = load("res://scenes/battle.tscn").instantiate()
	add_child(screen)
	screen.process_mode = Node.PROCESS_MODE_DISABLED
	battle = screen.battle
	battle.paused = false
	get_tree().paused = false
	var ais: Dictionary = battle.house_controllers
	check(ais.has("enemy") and ais.has("ai2"), "multi-house skirmish creates HouseAI for both Yuri and Soviet houses")
	_setup_full_base("enemy", "yuri")
	_setup_full_base("ai2", "soviet")
	battle.enemy_funds = 20000.0
	battle.allied_state.house_ai.ai2.funds = 20000.0
	var yuri_ai = ais.enemy
	var sov_ai = ais.ai2
	var yuri_bldgs: Array = battle.buildings.filter(func(b): return battle.actor_alive(b) and b.side == "enemy")
	var sov_bldgs: Array = battle.buildings.filter(func(b): return battle.actor_alive(b) and b.side == "ai2")
	var yuri_reserve: float = yuri_ai.prepare_air_defense(yuri_bldgs, yuri_ai.difficulty)
	var sov_reserve: float = sov_ai.prepare_air_defense(sov_bldgs, sov_ai.difficulty)
	check(yuri_reserve == 0.0 and sov_reserve == 0.0, "HouseAI wall scheduling never locks defense_reserve against army/tech")
	var yuri_jobs: Array = yuri_ai.ai_state.get("construction_jobs", [])
	var sov_jobs: Array = sov_ai.ai_state.get("construction_jobs", [])
	check(yuri_jobs.any(func(j): return j.id == "GAFWLL" and j.get("wall_perimeter", false)), "HouseAI Yuri queues GAFWLL perimeter job")
	check(sov_jobs.any(func(j): return j.id == "NAWALL" and j.get("wall_perimeter", false)), "HouseAI Soviet queues NAWALL perimeter job")
	# Save mid-construction, restore snapshot, finish construction and place.
	var snapshotter = BattleSaves.Snapshot.new()
	var saved: Dictionary = snapshotter.capture(battle)
	snapshotter.restore(battle, saved)
	ais = battle.house_controllers
	yuri_ai = ais.enemy
	sov_ai = ais.ai2
	for cycle in 3:
		yuri_bldgs = battle.buildings.filter(func(b): return battle.actor_alive(b) and b.side == "enemy")
		sov_bldgs = battle.buildings.filter(func(b): return battle.actor_alive(b) and b.side == "ai2")
		yuri_ai.advance_construction(60.0)
		sov_ai.advance_construction(60.0)
		yuri_ai.place_ready_construction(yuri_bldgs)
		sov_ai.place_ready_construction(sov_bldgs)
		yuri_ai.prepare_air_defense(yuri_bldgs, yuri_ai.difficulty)
		sov_ai.prepare_air_defense(sov_bldgs, sov_ai.difficulty)
	var yuri_walls: Array = battle.buildings.filter(func(b): return battle.actor_alive(b) and b.side == "enemy" and b.building_id == "GAFWLL")
	var sov_walls: Array = battle.buildings.filter(func(b): return battle.actor_alive(b) and b.side == "ai2" and b.building_id == "NAWALL")
	check(yuri_walls.size() >= 4 and sov_walls.size() >= 4, "multi-house Yuri and Soviet build their faction walls across save/restore", [yuri_walls.size(), sov_walls.size()])
	await finish()

func verify_brutal_yuri_wall_id() -> void:
	_spawn_skirmish("尤里", 6)
	var ai = battle.skirmish_ai
	check(Brutal.wall_id(ai) == "GAFWLL", "Brutal 3 Yuri uses GAFWLL instead of Allied GAWALL")
	Brutal.opening(ai)
	var yuri_walls: Array = battle.buildings.filter(func(b): return battle.actor_alive(b) and b.side == "enemy" and b.building_id == "GAFWLL")
	var wrong_walls: Array = battle.buildings.filter(func(b): return battle.actor_alive(b) and b.side == "enemy" and b.building_id == "GAWALL")
	check(yuri_walls.size() > 0 and wrong_walls.is_empty(), "Brutal 3 Yuri opening perimeter places GAFWLL with zero GAWALL", [yuri_walls.size(), wrong_walls.size()])
	await finish()
