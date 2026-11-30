extends "res://tests/logistics_regression.gd"
const Fx = preload("res://scripts/core/yr_death_fx.gd")
const Marks = preload("res://scripts/world/building_craters.gd")
const Snapshot = preload("res://scripts/save/battle_snapshot.gd")

func exercise_mode(mode: String) -> void:
	BattleRequest.configure_skirmish(mode, {"map_size": 3200, "starting_funds": 20000, "country": "美国", "fog_of_war": true})
	screen = load("res://scenes/battle.tscn").instantiate()
	stage.add_child(screen)
	battle = screen.battle
	screen.process_mode = Node.PROCESS_MODE_DISABLED
	battle.water_rects = [Rect2(1500, 1200, 300, 700)]
	battle.path_service.set_water(battle.water_rects)
	battle._refresh_pathing()
	var p := Vector2(1457.5, 1072.5)
	var fog = battle.fog
	var fog_index: int = fog._index(p)
	fog.visible_cells.ally[fog_index] = 0
	fog.explored_cells.ally[fog_index] = 1
	var before := Snapshot.new().capture(battle)
	Fx.visual_rng.seed = 82
	var yard = battle._place_building("GACNST", "enemy", p, true)
	var cell := Vector2i((p / Marks.CELL).floor())
	yard.receive_hit(100000.0, "explosive")
	var burst := get_tree().get_nodes_in_group("yr_death_effects")
	check(burst.size() > 1 and burst.all(func(fx): return fx.texture != null and fx.playback.size() > 1), mode + ": multi-point retail explosions with decoded textures")
	check(burst.size() > 1 and burst[0].position != burst[1].position, mode + ": distinct blast points")
	var entries: Dictionary = battle.allied_state.get(Marks.KEY, {})
	check(entries.has(cell) and not entries.get(cell, {}).get("seen", true), mode + ": no unseen crater leak through explored fog")
	fog.visible_cells.ally[fog_index] = 1
	fog._sync_mask()
	check(entries.get(cell, {}).get("seen", false), mode + ": revisiting reveals crater")
	var size_before := entries.size()
	Marks.stamp(battle, p, 11)
	check(entries.size() == size_before, mode + ": same cell never stacks")
	var wet := Vector2(1677.5, 1402.5)
	var dock = battle._place_building("GAYARD", "enemy", wet, true)
	dock._die()
	check(entries.size() == size_before, mode + ": shipyard does not scar water")
	var plant = battle._place_building("GAPOWR", "enemy", Vector2(1280, 900), true)
	plant._die()
	check(get_tree().get_nodes_in_group("yr_death_effects").any(func(fx): return fx.texture.resource_path.ends_with("/GTPOWEXP.png")), mode + ": power plant plays its own retail blast")
	size_before = entries.size()
	var sold = battle._place_building("GAPOWR", "ally", Vector2(1200, 900), true)
	var erased = battle._place_building("NAPOWR", "enemy", Vector2(1100, 900), true)
	var fx_count := get_tree().get_nodes_in_group("yr_death_effects").size()
	sold.retire_sold()
	erased._die(null, true)
	check(get_tree().get_nodes_in_group("yr_death_effects").size() == fx_count and entries.size() == size_before, mode + ": sale and true temporal erasure leave no blast or crater")
	battle.ended = true
	for fx in get_tree().get_nodes_in_group("yr_death_effects"): fx._process(5.0)
	check(get_tree().get_nodes_in_group("yr_death_effects").is_empty(), mode + ": explosions finish after final blow")
	battle.ended = false
	await get_tree().process_frame
	var write := BattleSaves.save_slot(battle, "quick")
	var read := BattleSaves.read_slot("quick")
	check(write.ok and read.ok, mode + ": crater data passes real save slot write/read", [write, read.get("message", "")])
	var saved: Dictionary = read.get("snapshot", Snapshot.new().capture(battle))
	Snapshot.new().restore(battle, before)
	check(battle.get_node_or_null(Marks.NODE_NAME) == null, mode + ": pre-destruction save clears decals")
	Snapshot.new().restore(battle, saved)
	var layer = battle.get_node_or_null(Marks.NODE_NAME)
	check(layer != null and layer.atlas != null and layer.stamps.size() == entries.size() and layer.stamps.get(cell) == entries.get(cell) and layer.z_index == DepthLayers.DECAL, mode + ": saved marks restore once at the ground layer", [entries, layer.stamps if layer != null else {}, layer.z_index if layer != null else 0])
	check(not battle.path_service.is_blocked(p), mode + ": crater does not block movement")
	screen.free()
	await get_tree().process_frame
	if mode == MatchRules.RA2: await native_terrain()

func native_terrain() -> void:
	BattleRequest.configure_skirmish(MatchRules.RA2, {"map_layout": "yr_irvineca", "country": "美国"})
	screen = load("res://scenes/battle.tscn").instantiate()
	stage.add_child(screen)
	battle = screen.battle
	screen.process_mode = Node.PROCESS_MODE_DISABLED
	var map := Marks.NativeMaps.data(battle.map_layout())
	var slope := Vector2i.ZERO
	var clear := Vector2i.ZERO
	for tile: Array in map.cells:
		var cell := Vector2i(tile[0], tile[1])
		var index := cell.y * int(map.side) + cell.x
		if map.mask[index] != 1 or map.bridge_section_by_cell.has(cell): continue
		if map.ramp_mask[index] != 0: slope = cell
		else: clear = cell
		if slope != Vector2i.ZERO and clear != Vector2i.ZERO: break
	Marks.stamp(battle, Marks.cell_center(slope), 5)
	Marks.stamp(battle, Marks.cell_center(clear), 5)
	var layer = battle.get_node_or_null(Marks.NODE_NAME)
	check(slope != Vector2i.ZERO and layer != null and layer.stamps.has(clear) and not layer.stamps.has(slope) and layer.atlas.resource_path.ends_with("craters_ubn.png"), "retail map: flat ground loads New Urban crater sheet, slope rejects it")
	screen.free()
	await get_tree().process_frame
