extends "res://tests/selection_regression.gd"

func exercise_mode(mode: String) -> void:
	BattleRequest.configure_skirmish(mode, {"map_size": 3200, "starting_funds": 10000, "country": "美国"})
	screen = load("res://scenes/battle.tscn").instantiate()
	stage.add_child(screen)
	battle = screen.battle
	screen.process_mode = Node.PROCESS_MODE_DISABLED
	GM.infinite_funds = false
	var hud = screen.hud
	var yard = battle._place_building("GAYARD", "ally", Vector2(1600, 1800), true)
	var barracks = battle._place_building("GAPILE", "ally", Vector2(1200, 1400), true)
	for producer in [yard, barracks]: producer._buildup_play = -1.0
	for id in ["GAAIRC", "GATECH"]:
		var b = battle._place_building(id, "ally", Vector2(2100, 1800), true)
		b._buildup_play = -1.0
	var prefix := mode + ": "
	await audit_all_tabs(mode, hud)
	var catalog: Array = hud._unit_catalog()
	check(not catalog.has("CDEST") and not yard.buildable.has("CDEST"), prefix + "scenario boat absent from HUD and shipyard")
	for id in ["CDEST", "HORNET", "ASW", "SUB", "not_a_unit"]:
		var funds: float = battle.funds
		check(not yard.enqueue(id) and not yard.can_queue(id), prefix + "direct player/AI order rejects " + id)
		check(not hud._unit_state(id).ok and not str(hud._unit_state(id).reason).is_empty(), prefix + "same catalog rejection has explanation " + id)
		check(yard.production.is_empty() and battle.funds == funds, prefix + "rejection leaves funds and queue unchanged " + id)
	check(not catalog.has("PTROOP") and not barracks.can_queue("PTROOP"),prefix+"psychic commando fully hidden")
	var secret:="CCOMAND"
	var reason_text:="窃取" if mode==MatchRules.RA2 else "海豹击杀"
	check(catalog.has(secret),prefix+"chrono commando discoverable")
	check(not barracks.enqueue(secret) and not barracks.can_queue(secret),prefix+"ordinary prerequisites cannot bypass special condition")
	check(reason_text in barracks.queue_block_reason(secret),prefix+"exact unlock condition explained")
	hud.select_prod_tab("infantry")
	hud._refresh_production()
	await get_tree().process_frame
	check(not hud._prod_buttons.has("PTROOP"),prefix+"no hidden psychic UI card")
	check(hud._prod_buttons.has(secret) and hud._prod_buttons[secret].disabled and reason_text in hud._prod_buttons[secret].tooltip_text,prefix+"actual locked tooltip")
	var guide:Dictionary=hud._unlock_guide(secret)
	check(reason_text in guide.detail and not "已满足" in guide.detail and guide.get("steps",[]).is_empty(),prefix+"no invented ordinary route")
	hud._show_unlock_panel(secret)
	check(hud._unlock_panel.visible and reason_text in hud._unlock_panel.message.text,prefix+"real unlock panel condition")
	hud._close_unlock_panel()
	# A pre-patch save may contain these paid orders. Pause safely, keep refunds usable.
	for pair in [[yard, "CDEST"], [barracks, "PTROOP"]]:
		var producer = pair[0]
		var id: String = pair[1]
		producer.production = [id]
		producer.progress = 2.0
		producer.production_paid = 100.0
		var funds: float = battle.funds
		producer._process(10.0)
		check(producer.progress == 2.0 and producer.production_paid == 100.0 and battle.funds == funds, prefix + "legacy prohibited queue cannot continue " + id)
		check(not hud._production_status("生产中", 0.0, producer).is_empty() and hud._production_status("生产中", 0.0, producer) != "生产中", prefix + "legacy paused queue explains restriction " + id)
		check(producer.cancel_at(0) and producer.production.is_empty() and battle.funds == funds + 100.0, prefix + "legacy paid queue cancellable with exact refund " + id)
	for id in ["LCRF", "DEST", "AEGIS", "CARRIER", "DLPH"]:
		check(catalog.has(id) and yard.enqueue(id), prefix + "legitimate Allied navy buildable " + id)
		yard.cancel_at(0)
	for id in ["E1", "ENGINEER", "GGI", "JUMPJET", "GHOST", "CLEG", "SPY", "TANY"]:
		check(barracks.enqueue(id), prefix + "legitimate Allied infantry buildable " + id)
		barracks.cancel_at(0)
	check(not barracks.enqueue("SNIPE") and "英国" in barracks.queue_block_reason("SNIPE"), prefix + "American roster cannot produce British sniper")
	battle._countries.ally="British"
	check(barracks.enqueue("SNIPE"),prefix+"British roster can produce sniper")
	barracks.cancel_at(0)
	battle._countries.ally="Americans"
	# Map/GM actors and saves still resolve their models/data, independent of production.
	var coast = battle.spawn_unit("CDEST", "ally", Vector2(1800, 1800))
	check(is_instance_valid(coast) and not coast._ra2.is_empty(), prefix + "existing scenario actors retain data and model")
	screen.free()
	await get_tree().process_frame
	await audit_ra3_soviet_tabs(mode)
	await audit_cnc4_gdi_tabs(mode)
	if mode == MatchRules.EXTENDED:
		await audit_ra2_soviet_extended_order(mode)

func audit_cnc4_gdi_tabs(mode: String) -> void:
	BattleRequest.configure_skirmish(mode, {"map_layout": "coast", "map_size": 3200, "starting_funds": 30000, "country": "GDI (C&C4)", "enemy_country": "苏俄", "opening": "prebuilt", "cnc4_crawler_class": "offense"})
	var gscreen = load("res://scenes/battle.tscn").instantiate()
	stage.add_child(gscreen)
	gscreen.process_mode = Node.PROCESS_MODE_DISABLED
	var ghud = gscreen.hud
	# Follows EA Tiberian Twilight BuildAllGDIStructures / BuildAllGDIUnitsUniversal / BuildAllGDIUnits (T1 -> T2 -> T3).
	var by_class := {
		"offense": {
			"defense": [],
			"infantry": ["C4GDI_ENGINEER", "C4GDI_COMMANDO"],
			"vehicle": ["C4GDI_TALON", "C4GDI_HUNTER", "C4GDI_WOLF", "C4GDI_TITAN", "C4GDI_STRIKER", "C4GDI_BULLDOG", "C4GDI_SHOCKWAVE", "C4GDI_SANDSTORM", "C4GDI_MAMMOTH", "C4GDI_REFRACTOR", "C4GDI_MASTODON"],
			"air": [],
		},
		"defense": {
			"defense": ["C4GDI_BUNKER", "C4GDI_GUARDIAN", "C4GDI_MISSILE", "C4GDI_TUNNEL", "C4GDI_FALCON", "C4GDI_FOCUS", "C4GDI_SKYSTRIKE", "C4GDI_CRYSTAL_SHIELD", "C4GDI_ION_CANNON"],
			"infantry": ["C4GDI_ENGINEER", "C4GDI_DEFENDER", "C4GDI_TROOPER", "C4GDI_ENFORCER", "C4GDI_DOZER", "C4GDI_LANCER", "C4GDI_RAIDER", "C4GDI_CAPTAIN"],
			"vehicle": ["C4GDI_SPARTAN", "C4GDI_ARMADILLO", "C4GDI_RHINO", "C4GDI_JUGGERNAUT"],
			"air": [],
		},
		"support": {
			"defense": [],
			"infantry": ["C4GDI_ENGINEER"],
			"vehicle": ["C4GDI_SHEPPARD", "C4GDI_CONDUCTOR"],
			"air": ["C4GDI_ORCA", "C4GDI_HURRICANE", "C4GDI_SPANNER", "C4GDI_PALADIN", "C4GDI_HAMMERHEAD", "C4GDI_FIREHAWK", "C4GDI_THUNDERHEAD", "C4GDI_ARCHANGEL", "C4GDI_KODIAK"],
		},
	}
	for cls in ["offense", "defense", "support"]:
		gscreen.battle.cnc4_crawler_class = cls
		var expected: Dictionary = by_class[cls]
		for tab in expected:
			ghud.select_prod_tab(tab)
			ghud._refresh_production()
			ghud._update_production_live()
			var actual: Array = ghud._prod_buttons.keys()
			check(actual == expected[tab], "%s/CNC4GDI/%s/%s real card order" % [mode, cls, tab], actual)
			var shuffled: Array = expected[tab].duplicate()
			shuffled.reverse()
			var sort_cat: String = tab if tab in ["building", "defense"] else "unit"
			check(GameData.catalog_sorted(shuffled, sort_cat) == expected[tab], "%s/CNC4GDI/%s/%s independent of input order" % [mode, cls, tab])
	var all_gdi_units: Array = GameData.faction_unit_catalog("gdi")
	var expected_full := [
		"C4GDI_ENGINEER",
		"C4GDI_TALON", "C4GDI_HUNTER", "C4GDI_WOLF", "C4GDI_TITAN", "C4GDI_STRIKER", "C4GDI_BULLDOG",
		"C4GDI_DEFENDER", "C4GDI_TROOPER", "C4GDI_ENFORCER", "C4GDI_DOZER", "C4GDI_LANCER", "C4GDI_SPARTAN",
		"C4GDI_ORCA", "C4GDI_SHEPPARD", "C4GDI_HURRICANE", "C4GDI_SPANNER", "C4GDI_PALADIN",
		"C4GDI_SHOCKWAVE", "C4GDI_SANDSTORM", "C4GDI_COMMANDO",
		"C4GDI_RAIDER", "C4GDI_ARMADILLO",
		"C4GDI_HAMMERHEAD", "C4GDI_FIREHAWK", "C4GDI_CONDUCTOR",
		"C4GDI_MAMMOTH", "C4GDI_REFRACTOR", "C4GDI_MASTODON",
		"C4GDI_CAPTAIN", "C4GDI_RHINO", "C4GDI_JUGGERNAUT",
		"C4GDI_THUNDERHEAD", "C4GDI_ARCHANGEL", "C4GDI_KODIAK",
	]
	check(all_gdi_units == expected_full, "%s/CNC4GDI full faction_unit_catalog matches EA T1->T2->T3 slots" % mode, all_gdi_units)
	gscreen.free()
	await get_tree().process_frame

func audit_ra3_soviet_tabs(mode: String) -> void:
	BattleRequest.configure_skirmish(mode, {"map_layout": "coast", "map_size": 3200, "starting_funds": 30000, "country": "苏联 (RA3)", "enemy_country": "苏俄", "opening": "prebuilt"})
	var rscreen = load("res://scenes/battle.tscn").instantiate()
	stage.add_child(rscreen)
	rscreen.process_mode = Node.PROCESS_MODE_DISABLED
	var rhud = rscreen.hud
	# Follows RA3 Uprising 1.1 retail LogicCommandSet slots for Soviet structures and factories.
	var expected := {
		"building": ["R3S_POWER", "R3S_BARR", "R3S_REF", "R3S_FACT", "R3S_NAV", "R3S_AIR", "R3S_REACTOR", "R3S_LAB", "R3S_CRANE"],
		"defense": ["R3S_WALL", "R3S_SENTRY", "R3S_AA", "R3S_COIL", "R3S_IRON", "R3S_VAC"],
		"infantry": ["R3S_BEAR", "R3S_CONS", "R3S_FLAK", "R3S_ENG", "R3S_BIKE", "R3S_TROOP", "R3S_DESOL", "R3S_NAT"],
		"vehicle": ["R3S_MINER", "R3S_SPUT", "R3S_DRONE", "R3S_SICKLE", "R3S_FROG", "R3REAPER", "R3S_HAMMER", "R3S_GRIND", "R3TESLA", "R3S_V4", "R3APOC", "R3S_MCV"],
		"air": ["R3S_TWIN", "R3S_MIG", "R3S_KIROV"],
		"naval": ["R3S_MINER", "R3S_SPUT", "R3S_RAY", "R3S_FROG", "R3S_AKULA", "R3S_DREAD", "R3S_MCV"],
	}
	for tab in expected:
		rhud.select_prod_tab(tab)
		rhud._refresh_production()
		rhud._update_production_live()
		var actual: Array = rhud._prod_buttons.keys()
		check(actual == expected[tab], "%s/RA3Soviet/%s real card order" % [mode, tab], actual)
		var shuffled: Array = expected[tab].duplicate()
		shuffled.reverse()
		var sort_cat: String = tab if tab in ["building", "defense"] else "unit"
		check(GameData.catalog_sorted(shuffled, sort_cat) == expected[tab], "%s/RA3Soviet/%s independent of input order" % [mode, tab])
	rscreen.free()
	await get_tree().process_frame

func audit_ra2_soviet_extended_order(mode: String) -> void:
	BattleRequest.configure_skirmish(mode, {"map_size": 3200, "starting_funds": 10000, "country": "苏俄", "enemy_country": "美国"})
	var sscreen = load("res://scenes/battle.tscn").instantiate()
	stage.add_child(sscreen)
	sscreen.process_mode = Node.PROCESS_MODE_DISABLED
	var shud = sscreen.hud
	shud.select_prod_tab("vehicle")
	shud._refresh_production()
	shud._update_production_live()
	var actual: Array = shud._prod_buttons.keys()
	var tail: Array = actual.slice(maxi(0, actual.size() - 3))
	check(tail == ["R3REAPER", "R3TESLA", "R3APOC"], "%s/Russians/vehicle RA3 extension tail order" % mode, actual)
	sscreen.free()
	await get_tree().process_frame

func audit_all_tabs(mode: String, hud) -> void:
	# Independent expected user-facing roster, not copied from the sorting function at runtime.
	var expected := {
		"building": ["GAPOWR", "GAPILE", "GAREFN", "GAWEAP", "GAAIRC", "GAYARD", "GADEPT", "GATECH", "GAROBO", "GAOREP"],
		"defense": ["GAWALL", "GAPILL", "NASAM", "ATESLA", "GTGCAN", "GAGAP", "GASPYSAT", "GACSPH", "GAWEAT"],
		"infantry": ["E1", "GGI", "DOG", "ENGINEER", "JUMPJET", "GHOST", "SPY", "CLEG", "TANY", "SNIPE", "CCOMAND"],
		"vehicle": ["CMIN", "MTNK", "FV", "ROBO", "TNKD", "SREF", "MGTK", "BFRT", "AMCV"],
		"air": ["SHAD", "ORCA", "BEAG"],
		"naval": ["LCRF", "DEST", "DLPH", "AEGIS", "CARRIER"],
	}
	if mode == MatchRules.EXTENDED:
		expected.vehicle.append_array(["R3MIRAGE", "R3FUTURE"])
		expected.air.append("R3HARBINGER")
	var report := {}
	var original_country: String = battle._countries.get("ally", "Americans")
	for country in ["美国", "韩国", "法国", "德国", "英国"]:
		battle._countries["ally"] = GameData.ra2_country_id(country)
		var seen := {}
		for tab in expected:
			hud.select_prod_tab(tab)
			hud._refresh_production()
			hud._update_production_live()
			var actual: Array = hud._prod_buttons.keys()
			check(actual == expected[tab], "%s/%s/%s real card order" % [mode, country, tab], actual)
			var shuffled: Array = expected[tab].duplicate()
			shuffled.reverse()
			check(GameData.catalog_sorted(shuffled, tab if tab in ["building", "defense"] else "unit") == expected[tab], "%s/%s/%s independent of input order" % [mode, country, tab])
			var entries: Array = []
			for id in actual:
				check(not seen.has(id), "%s/%s unique tab entry %s" % [mode, country, id])
				seen[id] = tab
				var data: Dictionary = GameData.get_entity(id)
				var category: String = GameData.building_production_category(id) if GameData.is_building(id) else GameData.unit_production_category(data)
				check(category == tab, "%s/%s category and producer agree %s" % [mode, country, id])
				entries.append({"id": id, "name": data.get("name"), "producer": data.get("built_at", "GACNST"), "disabled": hud._prod_buttons[id].disabled})
			if country == "美国": report[tab] = entries
			check(not actual.has("GASAND") and not actual.has("CDEST") and not actual.has("HORNET"), "%s/%s/%s excludes removed and spawned actors" % [mode, country, tab])
		check(seen.size() == (50 if mode == MatchRules.EXTENDED else 47), "%s/%s complete mode-specific roster without duplicates" % [mode, country])
	check(GameData.catalog_sort_id("DOG") == "ADOG", mode + " legacy allied dog gets native allied sort slot")
	var dog: Dictionary = GameData.unit_index.DOG
	var original_faction: String = dog.faction
	dog.faction = "soviet"
	check(GameData.catalog_sort_id("DOG") == "DOG", mode + " Soviet dog identity is never globally aliased")
	dog.faction = original_faction
	battle._countries["ally"] = original_country
	FileAccess.open(output_dir.path_join(mode + "-catalog-audit.json"), FileAccess.WRITE).store_string(JSON.stringify(report, "  "))
	hud.select_prod_tab("infantry")
	hud._refresh_production()
	await get_tree().process_frame
	if DisplayServer.get_name() != "headless":
		await RenderingServer.frame_post_draw
		stage.get_texture().get_image().save_png(output_dir.path_join(mode + "-infantry-order.png"))
