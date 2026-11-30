extends "res://tests/base_recovery_regression.gd"
const Snapshot = preload("res://scripts/save/battle_snapshot.gd")

func _ready() -> void:
	output_dir = OS.get_environment("IRON_TIDE_REPORT_DIR")
	if output_dir.is_empty() or not ProjectSettings.get_setting("application/config/use_custom_user_dir", false):
		get_tree().quit(2)
		return
	await get_tree().process_frame
	for mode in [MatchRules.RA2, MatchRules.EXTENDED]:
		await exercise_mode(mode)
	var report := FileAccess.open(output_dir.path_join("result.json"), FileAccess.WRITE)
	report.store_string(JSON.stringify({"checks": checks, "failed": failed}, "  "))
	report.close()
	Ra2Sfx.stop_all()
	Music.stop()
	Music.player.stream = null
	get_tree().quit(int(failed != 0))

func _setup_fog_arena(mode: String) -> void:
	prefix = mode + ": "
	BattleRequest.configure_skirmish(mode, {"map_size": 2400, "starting_funds": 8000, "enemy_base": "allied", "fog_of_war": true})
	screen = load("res://scenes/battle.tscn").instantiate()
	add_child(screen)
	screen.process_mode = Node.PROCESS_MODE_DISABLED
	battle = screen.battle
	for b in battle.buildings.duplicate():
		b.free()
	battle.buildings.clear()
	for u in battle.units.duplicate():
		u.free()
	battle.units.clear()
	battle._refresh_pathing()
	battle.paused = false
	battle.ended = false
	get_tree().paused = false
	battle.fog.visible_cells.ally.fill(0)
	battle.fog.explored_cells.ally.fill(0)
	battle.fog.building_memory.restore({})
	battle.fog._scouts.clear()
	battle.fog.sight_until.ally.clear()
	battle.fog._publish_combat_sight()

func _seed_memory(building: Building) -> void:
	var fog = battle.fog
	var cell: int = fog._index(building.global_position)
	fog.visible_cells.ally[cell] = 1
	fog.explored_cells.ally[cell] = 1
	fog._publish_combat_sight()
	fog.visible_cells.ally[cell] = 0
	fog._publish_combat_sight()

func _walk_engineer(engineer, max_frames: int = 900) -> void:
	engineer.process_mode = Node.PROCESS_MODE_ALWAYS
	engineer.set_physics_process(false)
	for b in battle.buildings:
		if is_instance_valid(b):
			b.disable_mode = CollisionObject2D.DISABLE_MODE_KEEP_ACTIVE
	await get_tree().physics_frame
	for frame in max_frames:
		if not battle.actor_alive(engineer): break
		engineer._physics_process(1.0 / 60.0)
		if frame % 4 == 0:
			battle.fog.rebuild()
		if engineer.special.get("action", "").is_empty() and not engineer.has_move_order and engineer.order_queue.is_empty():
			break

func exercise_mode(mode: String) -> void:
	await _setup_fog_arena(mode)
	var fog = battle.fog
	var target_pos := Vector2(1400, 1200)
	var eng_pos := Vector2(980, 1200)
	var power = battle._place_building("GAPOWR", "enemy", target_pos, true)
	power._buildup_play = -1.0
	battle._refresh_pathing()
	fog.visible_cells.ally.fill(0)
	fog.explored_cells.ally.fill(0)
	fog.building_memory.restore({})
	fog._publish_combat_sight()

	# 1. Unexplored shroud rejects fog engineer cursor and capture.
	var eng = battle.spawn_unit("ENGINEER", "ally", eng_pos)
	var tank = battle.spawn_unit("MTNK", "ally", eng_pos + Vector2(0, 80))
	battle.select_unit(eng, false)
	check(battle.fog_engineer_target(target_pos).is_empty(), prefix + "unexplored building has no fog engineer target")
	check(battle.command_cursor.resolve(target_pos, true) == "move", prefix + "unexplored shroud shows move cursor for engineer")

	# 2. Explored fog memory exposes enter cursor to engineer only, never to tank.
	_seed_memory(power)
	check(not power.visible and fog.building_memory.shown.has(target_pos), prefix + "power plant remembered in explored fog")
	battle.select_unit(tank, false)
	check(battle.command_cursor.resolve(target_pos, true) == "move", prefix + "tank cannot target fog memory")
	battle.select_unit(eng, false)
	check(battle.command_cursor.resolve(target_pos, true) == "enter", prefix + "engineer sees enter cursor on fog memory")
	battle._issue_order(target_pos)
	check(eng.special.get("action") == "allied_engineer" and not eng.special.has("target") and eng.special.get("fog_target_point") == target_pos,
		prefix + "right-click fog memory queues memory-based capture without peeking live actor")
	await _walk_engineer(eng)
	check(power.side == "ally" and not battle.actor_alive(eng), prefix + "engineer walks into fog, regains sight and captures enemy power plant")

	# 3. Engineer W skill targeting on fog memory.
	await finish()
	await _setup_fog_arena(mode)
	fog = battle.fog
	var oil = preload("res://scripts/world/civilian_sites.gd").create(battle, "CAOILD", target_pos)
	battle._refresh_pathing()
	_seed_memory(oil)
	var seng = battle.spawn_unit("SENGINEER", "ally", eng_pos)
	battle.select_unit(seng, false)
	var slot := UnitSkillLayout.find(seng, "allied_engineer")
	battle.cast_slot = slot
	check(battle.command_cursor.resolve(target_pos, true) == "enter", prefix + "W skill shows enter cursor on remembered neutral oil")
	check(AlliedAbilities.use_fog_engineer(seng, battle.fog_engineer_target(target_pos)), prefix + "W skill dispatches fog engineer capture")
	battle.cast_slot = -1
	await _walk_engineer(seng)
	check(oil.side == "ally" and not battle.actor_alive(seng), prefix + "Soviet engineer captures remembered neutral oil after regaining sight")

	# 4. Mid-march sight loss preserves order and completes capture once engineer approaches.
	await finish()
	await _setup_fog_arena(mode)
	fog = battle.fog
	var plant = battle._place_building("GAPOWR", "enemy", target_pos, true)
	plant._buildup_play = -1.0
	battle._refresh_pathing()
	var scout = battle.spawn_unit("E1", "ally", target_pos + Vector2(0, -100))
	var walker = battle.spawn_unit("ENGINEER", "ally", eng_pos)
	fog.rebuild()
	check(battle.actor_visible_to("ally", plant), prefix + "scout initially reveals enemy plant")
	check(AlliedAbilities.use(walker, "allied_engineer", plant), prefix + "visible capture accepted")
	scout.global_position = Vector2(200, 200)
	fog.sight_until.ally.clear()
	fog._scouts.clear()
	fog.rebuild()
	check(not battle.actor_visible_to("ally", plant) and fog.is_explored_at("ally", target_pos), prefix + "scout retreat returns plant to explored fog")
	walker.process_mode = Node.PROCESS_MODE_ALWAYS
	walker.set_physics_process(false)
	await get_tree().physics_frame
	walker._physics_process(1.0 / 60.0)
	check(walker.special.get("action") == "allied_engineer", prefix + "losing live sight mid-march does not cancel capture")
	await _walk_engineer(walker)
	check(plant.side == "ally" and not battle.actor_alive(walker), prefix + "engineer finishes capture after re-illuminating lost-sight target")

	# 5. Hidden sale in fog does not leak early; engineer marches and cancels upon seeing empty ground.
	await finish()
	await _setup_fog_arena(mode)
	fog = battle.fog
	var sold = battle._place_building("GAPOWR", "enemy", target_pos, true)
	sold._buildup_play = -1.0
	battle._refresh_pathing()
	_seed_memory(sold)
	sold.retire_sold()
	await get_tree().process_frame
	fog._publish_combat_sight()
	var seeker = battle.spawn_unit("ENGINEER", "ally", eng_pos)
	battle.select_unit(seeker, false)
	check(battle.command_cursor.resolve(target_pos, true) == "enter", prefix + "sold hidden building keeps enter cursor without leaking sale")
	battle._issue_order(target_pos)
	check(seeker.special.get("action") == "allied_engineer", prefix + "engineer departs toward remembered ghost of sold building")
	await _walk_engineer(seeker)
	check(battle.actor_alive(seeker) and seeker.special.get("action", "").is_empty(), prefix + "engineer cancels cleanly and survives after seeing empty site")

	# 6. Preemptively captured damaged building does not waste second engineer on unintended repair.
	await finish()
	await _setup_fog_arena(mode)
	fog = battle.fog
	var contested = battle._place_building("GAPOWR", "enemy", target_pos, true)
	contested._buildup_play = -1.0
	contested.hp = contested.max_hp * 0.4
	battle._refresh_pathing()
	_seed_memory(contested)
	var second = battle.spawn_unit("ENGINEER", "ally", eng_pos)
	battle.select_unit(second, false)
	battle._issue_order(target_pos)
	AlliedAbilities.change_side(contested, "ally")
	fog.rebuild()
	second.process_mode = Node.PROCESS_MODE_ALWAYS
	second.set_physics_process(false)
	await get_tree().physics_frame
	second._physics_process(1.0 / 60.0)
	check(battle.actor_alive(second) and second.special.get("action", "").is_empty() and contested.hp < contested.max_hp,
		prefix + "second engineer cancels instead of consuming itself to repair already-captured building")

	# 7. Reshrouding (e.g. gap generator / spy) cancels and forbids blind capture.
	await finish()
	await _setup_fog_arena(mode)
	fog = battle.fog
	var shrouded = battle._place_building("GAPOWR", "enemy", target_pos, true)
	shrouded._buildup_play = -1.0
	battle._refresh_pathing()
	_seed_memory(shrouded)
	var blocked = battle.spawn_unit("ENGINEER", "ally", eng_pos)
	battle.select_unit(blocked, false)
	battle._issue_order(target_pos)
	fog.reshroud_at("ally", target_pos, 160.0)
	blocked.process_mode = Node.PROCESS_MODE_ALWAYS
	blocked.set_physics_process(false)
	await get_tree().physics_frame
	blocked._physics_process(1.0 / 60.0)
	check(battle.actor_alive(blocked) and blocked.special.get("action", "").is_empty() and shrouded.side == "enemy",
		prefix + "reshrouded site cancels fog capture order")

	# 8. Shift-queued fog capture survives save/load and completes capture.
	await finish()
	await _setup_fog_arena(mode)
	fog = battle.fog
	var queued_site = battle._place_building("GAPOWR", "enemy", target_pos, true)
	queued_site._buildup_play = -1.0
	battle._refresh_pathing()
	_seed_memory(queued_site)
	var qeng = battle.spawn_unit("ENGINEER", "ally", eng_pos)
	battle.select_unit(qeng, false)
	battle._issue_order(eng_pos + Vector2(80, 0), false)
	battle._issue_order(target_pos, true)
	check(qeng.order_queue.size() == 1 and qeng.order_queue[0].has("fog_engineer"), prefix + "Shift right-click queues fog engineer order")
	var saved := BattleSaves.save_slot(battle, "quick")
	var slot_data := BattleSaves.read_slot("quick")
	check(saved.get("ok", false) and slot_data.has("snapshot"), prefix + "fog engineer queue and memory save cleanly", [saved, slot_data.get("error", "")])
	if slot_data.has("snapshot"):
		await finish()
		await _setup_fog_arena(mode)
		Snapshot.new().restore(battle, slot_data.snapshot)
		battle.paused = false
		get_tree().paused = false
		var restored_eng = battle.units.filter(func(u): return u.unit_id == "ENGINEER" and u.side == "ally")[0]
		var restored_site = battle.buildings.filter(func(b): return b.building_id == "GAPOWR")[0]
		await _walk_engineer(restored_eng, 1200)
		check(restored_site.side == "ally" and not battle.actor_alive(restored_eng), prefix + "restored Shift-queued engineer completes fog capture")
	await finish()
