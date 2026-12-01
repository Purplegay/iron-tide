extends "res://tests/bridge_sections_regression.gd"
const Art = preload("res://scripts/world/native_bridge_art.gd")
const CivilianSites = preload("res://scripts/world/civilian_sites.gd")

func exercise(mode: String) -> void:
	for layout in ["yr_isleland", "yr_crctbrd"]:
		BattleRequest.configure_skirmish(mode, {"map_layout": layout, "opening": "mcv", "fog_of_war": false})
		screen = load("res://scenes/battle.tscn").instantiate()
		add_child(screen)
		screen.process_mode = Node.PROCESS_MODE_DISABLED
		battle = screen.battle
		var ground: Ground
		for child in battle.get_children():
			if child is Ground: ground = child
		var original: Texture2D = ground._surface.texture
		check(ground.bridge_art.patches.is_empty(), layout + " intact bridge uses baked terrain")
		var initial_visual = battle.get_node_or_null("CivilianSiteVisual")
		check(initial_visual == null or not initial_visual.visible, layout + " no procedural deck over native terrain")
		for horizontal in [true, false]:
			prefix = mode + "/" + layout + "/horizontal=" + str(horizontal) + ": "
			check(choose_section(horizontal), prefix + " has test bridge")
			Bridges.damage_section(battle, section, Bridges.strength())
			check(ground.broken_bridges == [section], prefix + " only one section destroyed")
			check(ground.bridge_art.patches.size() == 1, prefix + " native damaged bridge patch exists")
			var broken_cells := {}
			var row := Native.data(layout)
			for cell in row.bridge_section_by_cell:
				if row.bridge_section_by_cell[cell] == section: broken_cells[cell] = true
			var edges := []
			for tile: Array in row.bridges:
				var key: String = ground.bridge_art.overlay_key(tile, broken_cells)
				if broken_cells.has(Vector2i(tile[0], tile[1])):
					check(key.is_empty(), prefix + " destroyed deck omitted")
				if key.begins_with("LOBRDG17:") or key.begins_with("LOBRDG18:") or key.begins_with("LOBRDG08:") or key.begins_with("LOBRDG09:"): edges.append(key)
			check(edges.size() == 2 and edges[0] != edges[1], prefix + " opposite native broken edges selected", edges)
			var patch: Dictionary = ground.bridge_art.patches[0]
			var image: Image = patch.texture.get_image()
			var scale := 24.0 / Native.CELL
			var region := Rect2i(patch.rect.position * scale, patch.rect.size * scale)
			check(image.get_data() != ground.bridge_art.ground.get_region(region).get_data(), prefix + " actual patch contains bridge pixels over terrain")
			if mode == MatchRules.RA2 and layout == "yr_isleland":
				image.save_png(output_dir.path_join("composed_bridge_" + str(horizontal) + ".png"))
			var draw_count := [0]
			ground.draw.connect(func(): draw_count[0] += 1, CONNECT_ONE_SHOT)
			ground.queue_redraw()
			await get_tree().process_frame
			await get_tree().process_frame
			check(draw_count[0] > 0, prefix + " real terrain draw executes")
			var codec = BattleSaves.Snapshot.new()
			var saved: Dictionary = codec.capture(battle)
			check(codec.error.is_empty(), prefix + " broken bridge save supported", codec.error)
			codec.restore(battle, bytes_to_var(var_to_bytes(saved)))
			check(ground.bridge_art.patches.size() == 1 and ground.broken_bridges == [section], prefix + " load recreates native damage visual")
			var hut
			for building in battle.buildings:
				if building.special.get("bridge_span") == span: hut = building; break
			check(hut != null, prefix + " repair hut found")
			CivilianSites.repair(hut)
			check(ground.bridge_art.patches.is_empty() and ground.broken_bridges.is_empty() and ground._surface.texture == original, prefix + " repair restores exact original terrain resource")
			check(not battle.get_node("CivilianSiteVisual").visible and battle.path_service.bridge_at(section.get_center()).has_area(), prefix + " repaired native deck remains unobscured and passable")
			Bridges.damage_section(battle, section, Bridges.strength())
			Bridges.damage_section(battle, adjacent[1], Bridges.strength())
			check(ground.broken_bridges.size() == 2 and ground.bridge_art.patches.size() == 1, prefix + " adjacent breaks share one composition")
			CivilianSites.repair(hut)
			check(ground.bridge_art.patches.is_empty(), prefix + " repeated repair removes all visual patches")
		for pair in [["LOBRDG19", true, false, "LOBRDG20"], ["LOBRDG21", false, true, "LOBRDG22"], ["LOBRDG23", true, false, "LOBRDG24"], ["LOBRDG25", false, true, "LOBRDG26"]]:
			check(Art.damaged_name(pair[0], pair[1], pair[2]) == pair[3], layout + " native damaged head " + pair[3])
		await finish()
	await exercise_shrapnel_prebroken(mode)

func exercise_shrapnel_prebroken(mode: String) -> void:
	var layout := "yr_shrapnel"
	BattleRequest.configure_skirmish(mode, {"map_layout": layout, "opening": "mcv", "fog_of_war": false})
	screen = load("res://scenes/battle.tscn").instantiate()
	add_child(screen)
	screen.process_mode = Node.PROCESS_MODE_DISABLED
	battle = screen.battle
	var ground: Ground
	for child in battle.get_children():
		if child is Ground: ground = child
	var row := Native.data(layout)
	var prebroken_spans: Array = row.prebroken_bridge_spans.keys()
	var prebroken_sections: Array = row.prebroken_bridge_sections
	prefix = mode + "/" + layout + "/prebroken: "
	check(prebroken_spans.size() == 2 and prebroken_sections.size() == 2, prefix + "both retail prebroken bridges detected", [prebroken_spans.size(), prebroken_sections.size()])
	check(ground.broken_bridges.size() == 2, prefix + "both prebroken gaps active at match start", ground.broken_bridges.size())
	check(ground.bridge_art.patches.is_empty(), prefix + "initial prebroken state reuses baked terrain without extra patches")
	var prebroken_huts := []
	for s: Rect2 in prebroken_spans:
		var span_huts: Array = battle.buildings.filter(func(b): return b.building_id == "CABHUT" and b.special.get("bridge_span") == s)
		check(span_huts.size() == 2 and span_huts.all(func(h): return not h.special.get("bridge_repaired", true)), prefix + "both bank huts start repairable")
		prebroken_huts.append(span_huts)
	for sec: Rect2 in prebroken_sections:
		var gap_center := sec.get_center()
		check(battle.path_service.is_blocked(gap_center, false) and not battle.path_service.is_blocked(gap_center, true), prefix + "initial gap blocks land and passes ships")
	# Repair first prebroken bridge via repair hut
	var first_span: Rect2 = prebroken_spans[0]
	var first_sec: Rect2 = row.prebroken_bridge_spans[first_span][0]
	var first_huts: Array = prebroken_huts[0]
	var engineer = battle.spawn_unit("ENGINEER", "ally", first_huts[0].position + Vector2(60, 0))
	check(engineer != null and AlliedAbilities.can_order(engineer, first_huts[0], "allied_bridge"), prefix + "engineer can be ordered to repair prebroken hut")
	check(CivilianSites.repair(first_huts[0]), prefix + "first prebroken bridge repairs cleanly")
	check(first_huts.all(func(h): return h.special.get("bridge_repaired", false)), prefix + "both huts mark first bridge repaired")
	check(not battle.path_service.is_blocked(first_sec.get_center(), false) and battle.path_service.is_blocked(first_sec.get_center(), true), prefix + "repaired first gap passes land and blocks ships")
	check(ground.broken_bridges.size() == 1 and ground.bridge_art.patches.size() == 1, prefix + "repaired first bridge draws intact patch while second remains broken")
	# Repair second prebroken bridge so broken_bridges becomes empty
	var second_span: Rect2 = prebroken_spans[1]
	var second_sec: Rect2 = row.prebroken_bridge_spans[second_span][0]
	var second_huts: Array = prebroken_huts[1]
	check(CivilianSites.repair(second_huts[0]), prefix + "second prebroken bridge repairs cleanly")
	check(second_huts.all(func(h): return h.special.get("bridge_repaired", false)), prefix + "both huts mark second bridge repaired")
	check(not battle.path_service.is_blocked(second_sec.get_center(), false) and battle.path_service.is_blocked(second_sec.get_center(), true), prefix + "repaired second gap passes land and blocks ships")
	check(ground.broken_bridges.is_empty() and ground.bridge_art.patches.size() == 2, prefix + "all repaired prebroken bridges stay visually intact when broken list is empty")
	for cell: Vector2i in row.prebroken_bridge_cells:
		for tile: Array in row.bridges:
			if Vector2i(tile[0], tile[1]) == cell and int(tile[3]) == 1:
				var key: String = ground.bridge_art.overlay_key(tile, {})
				check(key == "LOBRDG01:1" or key == "LOBRDG10:1", prefix + "repaired gap cell renders full intact plank", key)
	if mode == MatchRules.RA2:
		for idx in ground.bridge_art.patches.size():
			var img: Image = ground.bridge_art.patches[idx].texture.get_image()
			img.save_png(output_dir.path_join("shrapnel_repaired_%d.png" % idx))
	# Save & reload after repairing both: repaired state must persist
	var codec = BattleSaves.Snapshot.new()
	var saved: Dictionary = codec.capture(battle)
	check(codec.error.is_empty(), prefix + "repaired prebroken save supported", codec.error)
	codec.restore(battle, bytes_to_var(var_to_bytes(saved)))
	first_huts = battle.buildings.filter(func(b): return b.building_id == "CABHUT" and b.special.get("bridge_span") == first_span)
	second_huts = battle.buildings.filter(func(b): return b.building_id == "CABHUT" and b.special.get("bridge_span") == second_span)
	check(ground.broken_bridges.is_empty() and ground.bridge_art.patches.size() == 2, prefix + "reload preserves repaired prebroken bridges and intact visual patches")
	check(first_huts.all(func(h): return h.special.get("bridge_repaired", false)) and second_huts.all(func(h): return h.special.get("bridge_repaired", false)), prefix + "reload preserves repaired hut state")
	# Legacy save migration (no native_prebroken_initialized and empty bridge_section_health)
	battle.allied_state.erase(Bridges.INITIAL_BREAKS_KEY)
	battle.allied_state.erase(Bridges.KEY)
	var legacy_saved: Dictionary = codec.capture(battle)
	codec.restore(battle, bytes_to_var(var_to_bytes(legacy_saved)))
	first_huts = battle.buildings.filter(func(b): return b.building_id == "CABHUT" and b.special.get("bridge_span") == first_span)
	second_huts = battle.buildings.filter(func(b): return b.building_id == "CABHUT" and b.special.get("bridge_span") == second_span)
	check(ground.broken_bridges.size() == 2, prefix + "legacy shrapnel save migrates prebroken gaps into repairable broken state")
	check(first_huts.all(func(h): return not h.special.get("bridge_repaired", true)) and second_huts.all(func(h): return not h.special.get("bridge_repaired", true)), prefix + "legacy shrapnel save exposes both broken bridges to engineers")
	check(CivilianSites.repair(first_huts[0]) and CivilianSites.repair(second_huts[0]), prefix + "migrated legacy save bridges can be repaired immediately")
	# Break a different section on a repaired prebroken bridge: original gap stays intact plank, new gap breaks cleanly
	var parts: Array = Bridges.sections(battle, first_span)
	var other_sec: Rect2 = parts[2] if parts[2] != first_sec else parts[3]
	Bridges.damage_section(battle, other_sec, Bridges.strength())
	check(ground.broken_bridges == [other_sec] and ground.bridge_art.patches.size() == 2, prefix + "breaking another section on repaired prebroken bridge keeps original gap intact")
	await finish()
