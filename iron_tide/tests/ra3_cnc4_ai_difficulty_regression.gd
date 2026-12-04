extends Node

const Ra3Ai = preload("res://scripts/world/ra3_skirmish_ai.gd")
const Cnc4Ai = preload("res://scripts/world/cnc4_skirmish_ai.gd")
const GdiSwitch = preload("res://scripts/world/gdi_ai_class.gd")
const Cnc4Powers = preload("res://scripts/rules/cnc4_player_powers.gd")
const Operations = preload("res://scripts/world/skirmish_operations.gd")
const Support = preload("res://scripts/world/skirmish_support.gd")
const Snapshot = preload("res://scripts/save/battle_snapshot.gd")

var errors := 0

func check(ok: bool, label: String, extra := "") -> void:
	print("AI_DIFF ", ok, " ", label, (" :: " + extra if not extra.is_empty() else ""))
	if not ok:
		errors += 1

func _spawn_match(cfg: Dictionary):
	get_tree().paused = false
	BattleRequest.configure_skirmish("iron_tide", cfg)
	var screen = load("res://scenes/battle.tscn").instantiate()
	add_child(screen)
	for _i in 3:
		await get_tree().process_frame
	screen.battle.paused = false
	get_tree().paused = false
	return screen

func _test_ra3_separation_and_difficulty() -> void:
	# 1) Multi-house RA3 match with 3 distinct commanders and 3 difficulties
	var houses := [
		{"country": "美国", "team": 1},
		{"country": "苏联 (RA3)", "team": 2, "difficulty": 0, "commander": "欧列格"},
		{"country": "苏联 (RA3)", "team": 2, "difficulty": 1, "commander": "夏娜"},
		{"country": "苏联 (RA3)", "team": 2, "difficulty": 3, "commander": "莫斯克文"},
	]
	var screen = await _spawn_match({
		"houses": houses,
		"country": "美国",
		"enemy_country": "苏联 (RA3)",
		"map_layout": "yr_crctbrd",
		"starting_funds": 10000,
		"opening": "prebuilt",
		"fog_of_war": false
	})
	var w = screen.battle
	var ai_easy = w.house_controllers.get("enemy")
	var ai_med = w.house_controllers.get("ai2")
	var ai_brutal = w.house_controllers.get("ai3")
	check(ai_easy != null and ai_easy.get_script() == Ra3Ai, "RA3 easy uses independent Ra3SkirmishAi")
	check(ai_med != null and ai_med.get_script() == Ra3Ai, "RA3 medium uses independent Ra3SkirmishAi")
	check(ai_brutal != null and ai_brutal.get_script() == Ra3Ai, "RA3 brutal uses independent Ra3SkirmishAi")
	check(ai_easy.ai_state.get("ra3_personality") == "oleg", "Oleg personality bound")
	check(ai_med.ai_state.get("ra3_personality") == "zhana", "Zhana personality bound")
	check(ai_brutal.ai_state.get("ra3_personality") == "moskvin", "Moskvin personality bound")

	# Economy multipliers: EASY=1.0, MEDIUM=1.0, HARD=1.0, BRUTAL=2.0 (original ResourceMultiplierCheat)
	check(is_equal_approx(Ra3Ai.income_multiplier(0, true), 1.0), "RA3 Easy resource_mult=1.0")
	check(is_equal_approx(Ra3Ai.income_multiplier(1, true), 1.0), "RA3 Medium resource_mult=1.0")
	check(is_equal_approx(Ra3Ai.income_multiplier(2, true), 1.0), "RA3 Hard resource_mult=1.0")
	check(is_equal_approx(Ra3Ai.income_multiplier(3, true), 2.0), "RA3 Brutal resource_mult=2.0")
	check(is_equal_approx(w.house_starting_funds("enemy"), 10000.0), "RA3 Easy starting funds 1x")
	check(is_equal_approx(w.house_starting_funds("ai2"), 10000.0), "RA3 Medium starting funds 1x")
	check(is_equal_approx(w.house_starting_funds("ai3"), 15000.0), "RA3 Brutal starting funds 1.5x")

	# Tech min-time gate (SovietTechBuildState vs SovietTechBuildState_EASY)
	var base_owned := ["R3S_YARD", "R3S_POWER", "R3S_REF", "R3S_BARR", "R3S_FACT"]
	var easy_next_200: String = ai_easy.ra3_next_structure(base_owned, 200.0, 0.0, Ra3Ai.profile(0))
	check(easy_next_200 not in ["R3S_REACTOR", "R3S_LAB", "R3S_IRON", "R3S_VAC"], "RA3 Easy blocks tech at 200s", easy_next_200)
	var med_next_200: String = ai_med.ra3_next_structure(base_owned, 200.0, 0.0, Ra3Ai.profile(1))
	check(med_next_200 == "R3S_REACTOR" or med_next_200 == "R3S_POWER", "RA3 Medium unlocks Super Reactor at 200s", med_next_200)
	var med_under_attack: String = ai_med.ra3_next_structure(base_owned, 400.0, 1500.0, Ra3Ai.profile(1))
	check(med_under_attack not in ["R3S_REACTOR", "R3S_LAB", "R3S_IRON", "R3S_VAC"], "RA3 Medium pauses tech when enemies nearby", med_under_attack)

	# Building auto-repair: EASY false, MEDIUM true
	var easy_yard = w._buildings_for_side("enemy")[0]
	easy_yard.hp = easy_yard.max_hp * 0.5
	ai_easy._manage_base(ai_easy.ai_state, w._buildings_for_side("enemy"), [])
	check(not easy_yard.repairing, "RA3 Easy does not auto-repair damaged buildings")
	var med_yard = w._buildings_for_side("ai2")[0]
	med_yard.hp = med_yard.max_hp * 0.5
	ai_med._manage_base(ai_med.ai_state, w._buildings_for_side("ai2"), [])
	check(med_yard.repairing, "RA3 Medium auto-repairs damaged buildings")

	# Unit caps & protocol gate
	check(int(Ra3Ai.profile(0).unit_caps.get("R3S_MIG", -1)) == 0, "RA3 Easy caps MiG at 0")
	check(not bool(Ra3Ai.profile(0).micro.use_protocols), "RA3 Easy disables protocol casting")
	check(bool(Ra3Ai.profile(2).micro.use_protocols), "RA3 Hard enables protocol casting")

	screen.queue_free()
	await get_tree().process_frame

	# 2) Single-AI RA3 + Snapshot round-trip
	var s2 = await _spawn_match({
		"country": "美国",
		"enemy_country": "苏联 (RA3)",
		"enemy_base": "ra3_soviet",
		"difficulty": 0,
		"map_layout": "coast",
		"starting_funds": 10000,
		"opening": "prebuilt",
		"fog_of_war": false
	})
	var w2 = s2.battle
	check(w2.skirmish_ai != null and w2.skirmish_ai.get_script() == Ra3Ai, "Single-AI RA3 uses Ra3SkirmishAi")
	var codec := Snapshot.new()
	var snap := codec.capture(w2)
	check(codec.error.is_empty(), "RA3 single-AI snapshot capture error-free", codec.error)
	codec.restore(w2, snap)
	check(w2.skirmish_ai != null and w2.skirmish_ai.difficulty == 0, "RA3 single-AI snapshot restore preserves difficulty")
	s2.queue_free()
	await get_tree().process_frame

func _test_cnc4_separation_and_difficulty() -> void:
	# Multi-house C&C4 match on 4-player yr_crctbrd (player + EASY / MEDIUM / HARD)
	var houses := [
		{"country": "GDI (C&C4)", "team": 1},
		{"country": "GDI (C&C4)", "team": 2, "difficulty": 0},
		{"country": "GDI (C&C4)", "team": 2, "difficulty": 1},
		{"country": "GDI (C&C4)", "team": 2, "difficulty": 2},
	]
	var screen = await _spawn_match({
		"houses": houses,
		"country": "GDI (C&C4)",
		"enemy_country": "GDI (C&C4)",
		"map_layout": "yr_crctbrd",
		"starting_funds": 10000,
		"opening": "prebuilt",
		"fog_of_war": false,
		"cnc4_crawler_class": "offense"
	})
	var w = screen.battle
	var ai_e = w.house_controllers.get("enemy")
	var ai_m = w.house_controllers.get("ai2")
	var ai_h = w.house_controllers.get("ai3")
	check(ai_e != null and ai_e.get_script() == Cnc4Ai, "C&C4 easy uses independent Cnc4SkirmishAi")
	check(ai_m != null and ai_m.get_script() == Cnc4Ai, "C&C4 medium uses independent Cnc4SkirmishAi")
	check(ai_h != null and ai_h.get_script() == Cnc4Ai, "C&C4 hard uses independent Cnc4SkirmishAi")

	# Original Tiberian Twilight CheatState multipliers
	check(is_equal_approx(Cnc4Ai.income_multiplier(0, 1), 0.90), "C&C4 Easy resource_mult=0.90")
	check(is_equal_approx(Cnc4Ai.income_multiplier(1, 1), 1.00), "C&C4 Medium resource_mult=1.00")
	check(is_equal_approx(Cnc4Ai.income_multiplier(2, 1), 1.20), "C&C4 Hard T1 resource_mult=1.20")
	check(is_equal_approx(Cnc4Ai.income_multiplier(2, 2), 1.00), "C&C4 Hard T2 resource_mult=1.00")
	check(is_equal_approx(Cnc4Ai.income_multiplier(3, 1), 1.50), "C&C4 Brutal resource_mult=1.50")
	check(Cnc4Ai.build_speed_multiplier(3, 1) > Cnc4Ai.build_speed_multiplier(2, 1) and Cnc4Ai.build_speed_multiplier(2, 1) > Cnc4Ai.build_speed_multiplier(0, 1), "C&C4 build speed strictly rises Brutal > Hard > Easy")

	# Tech timing gates (T2TechBuildState* / T3TechBuildState*)
	ai_e.ai_state["cnc4_elapsed"] = 200.0
	ai_m.ai_state["cnc4_elapsed"] = 200.0
	ai_h.ai_state["cnc4_elapsed"] = 10.0
	check(not Cnc4Ai.can_research_tier(ai_e, 2), "C&C4 Easy blocks T2 at 200s (requires 360s)")
	check(Cnc4Ai.can_research_tier(ai_m, 2) and not Cnc4Ai.can_research_tier(ai_m, 3), "C&C4 Medium allows T2 at 200s and blocks T3 (requires 360s)")
	check(Cnc4Ai.can_research_tier(ai_h, 2) and Cnc4Ai.can_research_tier(ai_h, 3), "C&C4 Hard has no tech time gate")

	# Class switch gate: Easy/Medium locked, Hard/Brutal enabled
	check(not Cnc4Ai.can_switch_class(0) and not Cnc4Ai.can_switch_class(1), "C&C4 Easy/Medium do not auto-switch crawler class")
	check(Cnc4Ai.can_switch_class(2) and Cnc4Ai.can_switch_class(3), "C&C4 Hard/Brutal allow dynamic crawler class switch")

	# Micro ability & support power gates
	check(Cnc4Ai.unit_ability_delay_range(w, "enemy").x < 0.0, "C&C4 Easy disables unit Q/E auto-cast")
	var med_delay := Cnc4Ai.unit_ability_delay_range(w, "ai2")
	var hard_delay := Cnc4Ai.unit_ability_delay_range(w, "ai3")
	check(med_delay.x >= 2.0 and hard_delay.x > 0.0 and hard_delay.x < med_delay.x, "C&C4 Medium ability delay slower than Hard", str(med_delay) + " vs " + str(hard_delay))
	check(not Cnc4Ai.support_power_allowed(w, "enemy", "SpecialPower_GDI_IonCannon"), "C&C4 Easy forbids Ion Cannon")
	check(not Cnc4Ai.support_power_allowed(w, "enemy", "SpecialPower_GDI_RepairZone"), "C&C4 Easy forbids support powers")
	check(Cnc4Ai.support_power_allowed(w, "ai2", "SpecialPower_GDI_RepairZone") and not Cnc4Ai.support_power_allowed(w, "ai2", "SpecialPower_GDI_SeismicDisturbance"), "C&C4 Medium allows defensive powers only")
	check(Cnc4Ai.support_power_allowed(w, "ai3", "SpecialPower_GDI_SeismicDisturbance"), "C&C4 Hard allows offensive support powers")

	# T3 defense prohibition on Easy even when Tier 3 is unlocked
	var def_side := "ai2"
	var def_ai = w.house_controllers[def_side]
	var cur_c = Cnc4Progression.find_crawler(w, def_side)
	if is_instance_valid(cur_c) and cur_c.building_id != "C4GDI_CRAWLER_DEF":
		cur_c.building_id = "C4GDI_CRAWLER_DEF"
		w.invalidate_building_membership()
	Cnc4Progression.set_tech_tier(w, def_side, 3)
	var fake_existing := []
	for b in w._buildings_for_side(def_side):
		fake_existing.append(b)
	# Fill all T1/T2 defense limits so only T3 defenses remain eligible
	for bid in ["C4GDI_GUARDIAN", "C4GDI_GUARDIAN", "C4GDI_MISSILE", "C4GDI_MISSILE", "C4GDI_BUNKER", "C4GDI_FALCON", "C4GDI_FALCON", "C4GDI_FOCUS", "C4GDI_FOCUS"]:
		var dummy := {"building_id": bid}
		fake_existing.append(dummy)
	def_ai.difficulty = 0
	var easy_def: Dictionary = def_ai.next_defense_structure(fake_existing, Cnc4Ai.profile(0))
	check(easy_def.is_empty(), "C&C4 Easy forbids T3 base defenses & Ion Cannon", str(easy_def.get("id", "")))
	def_ai.difficulty = 2
	var hard_def: Dictionary = def_ai.next_defense_structure(fake_existing, Cnc4Ai.profile(2))
	check(str(hard_def.get("id", "")) in ["C4GDI_SKYSTRIKE", "C4GDI_CRYSTAL_SHIELD", "C4GDI_ION_CANNON"], "C&C4 Hard builds T3 defenses", str(hard_def.get("id", "")))

	# BuildDelayRange on Easy
	ai_e.ai_state["cnc4_elapsed"] = 30.0
	ai_e.ai_state["cnc4_build_delay"] = 0.0
	ai_e.train_army(w._buildings_for_side("enemy"), w._units_for_side("enemy"), {}, 0.0)
	check(float(ai_e.ai_state.get("cnc4_build_delay", 0.0)) >= 2.0, "C&C4 Easy applies BuildDelayRange (2~4s)", str(ai_e.ai_state.get("cnc4_build_delay", 0.0)))

	screen.queue_free()
	await get_tree().process_frame

	# Single-AI C&C4 + Snapshot round-trip
	var s2 = await _spawn_match({
		"country": "GDI (C&C4)",
		"enemy_country": "GDI (C&C4)",
		"enemy_base": "gdi",
		"difficulty": 0,
		"map_layout": "coast",
		"starting_funds": 10000,
		"opening": "prebuilt",
		"fog_of_war": false,
		"cnc4_crawler_class": "offense"
	})
	var w2 = s2.battle
	check(w2.skirmish_ai != null and w2.skirmish_ai.get_script() == Cnc4Ai, "Single-AI C&C4 uses Cnc4SkirmishAi")
	var codec := Snapshot.new()
	var snap := codec.capture(w2)
	check(codec.error.is_empty(), "C&C4 single-AI snapshot capture error-free", codec.error)
	codec.restore(w2, snap)
	check(w2.skirmish_ai != null and w2.skirmish_ai.difficulty == 0, "C&C4 single-AI snapshot restore preserves difficulty")
	s2.queue_free()
	await get_tree().process_frame

func _test_ra2_untouched() -> void:
	var s = await _spawn_match({
		"country": "美国",
		"enemy_country": "苏俄",
		"enemy_base": "soviet",
		"difficulty": 1,
		"map_layout": "coast",
		"starting_funds": 10000,
		"opening": "prebuilt",
		"fog_of_war": false
	})
	var w = s.battle
	check(w.skirmish_ai != null and w.skirmish_ai.get_script().resource_path == "res://scripts/world/skirmish_ai.gd", "RA2 single-AI remains on skirmish_ai.gd")
	check(w.uses_yr_strategy("enemy"), "RA2 Soviet still uses YR strategy")
	s.queue_free()
	await get_tree().process_frame

func _test_ra3_vacuum_bomb_ai_launch() -> void:
	# 1) Single-AI Medium with fog: no blind fire, threshold/immunity/friendly-fire guard, then real launch + EVA/alert
	var s = await _spawn_match({
		"country": "苏联 (RA3)",
		"enemy_country": "苏联 (RA3)",
		"enemy_base": "ra3_soviet",
		"difficulty": 1,
		"map_layout": "coast",
		"starting_funds": 10000,
		"opening": "prebuilt",
		"fog_of_war": true
	})
	var w = s.battle
	var ai = w.skirmish_ai
	var launched_labels: Array[String] = []
	var alert_pings: Array[Vector2] = []
	w.enemy_superweapon_launched.connect(func(label): launched_labels.append(str(label)))
	var on_ping := func(at: Vector2, kind: String):
		if kind == "alert":
			alert_pings.append(at)
	Events.radar_ping.connect(on_ping)

	var vac_pos: Vector2 = ai.base_center + Vector2(-180, 120)
	var vac = w._place_building("R3S_VAC", "enemy", vac_pos, true)
	check(is_instance_valid(vac) and vac.sw_type() == "VacuumBomb", "Vacuum AI test placed R3S_VAC")
	w.enemy_power.low = false
	vac._sw_charge = vac.sw_recharge()
	check(vac.sw_ready(), "R3S_VAC charged and ready")

	# Clear enemy fog visibility over player base first -> AI must not blind-fire
	w.fog.sight_until.enemy.clear()
	w.fog.rebuild()
	Operations.tick(ai)
	check(vac.sw_ready(), "RA3 AI does not blind-fire VacuumBomb without visible targets")

	# Lone cheap infantry in sight (<600 threshold) -> hold fire
	var scout_pt := Vector2(w.map_size * 0.5, w.map_size * 0.5)
	var lone = w.spawn_unit("R3S_CONS", "ally", scout_pt)
	w.fog._reveal("enemy", scout_pt, 260.0, 10.0)
	w.fog.rebuild()
	Operations.tick(ai)
	check(vac.sw_ready(), "RA3 AI holds VacuumBomb on lone low-value unit")
	if is_instance_valid(lone):
		lone._die(null, true)

	# High-value enemy tanks right next to AI's own base/R3S_VAC -> friendly fire guard prevents self-nuke
	var intruder_pt: Vector2 = vac.global_position + Vector2(90, 0)
	var intruders: Array = []
	for i in 3:
		intruders.append(w.spawn_unit("R3S_HAMMER", "ally", intruder_pt + Vector2(i * 20, 0)))
	w.fog._reveal("enemy", intruder_pt, 260.0, 10.0)
	w.fog.rebuild()
	Operations.tick(ai)
	check(vac.sw_ready(), "RA3 AI refuses to fire VacuumBomb onto own base/launcher")
	for u in intruders:
		if is_instance_valid(u):
			u._die(null, true)

	# Iron-curtained enemy base (buildings + starter harvester/units) -> immune targets do not waste VacuumBomb
	var ally_bldgs: Array = w._buildings_for_side("ally")
	var ally_units: Array = w._units_for_side("ally")
	var target_bldg = ally_bldgs[0]
	for b in ally_bldgs:
		b.special["iron_left"] = 20.0
	for u in ally_units:
		u.special["iron_left"] = 20.0
	w.fog._reveal("enemy", target_bldg.global_position, 520.0, 10.0)
	w.fog.rebuild()
	Operations.tick(ai)
	check(vac.sw_ready(), "RA3 AI skips iron-curtained targets for VacuumBomb")
	for b in ally_bldgs:
		b.special.erase("iron_left")
	for u in ally_units:
		u.special.erase("iron_left")

	# Clear immunity -> AI launches VacuumBomb through standard _manage_base -> Operations.tick
	Ra2Sfx.stop_eva()
	launched_labels.clear()
	alert_pings.clear()
	var ev_before: int = w.allied_state.get("ra3_protocol_events", []).size()
	ai._manage_base(ai.ai_state, ai._own_buildings(), ai._own_units())
	var events_after: Array = w.allied_state.get("ra3_protocol_events", [])
	check(not vac.sw_ready() and is_equal_approx(vac._sw_charge, 0.0), "RA3 Medium AI actively fires ready VacuumBomb")
	check(events_after.size() == ev_before + 1 and bool(events_after.back().get("vacuum", false)), "VacuumBomb protocol event created on AI launch")
	if events_after.size() > ev_before:
		var strike_pos: Vector2 = events_after.back().get("pos", Vector2.INF)
		check(strike_pos.distance_to(target_bldg.global_position) <= 520.0, "VacuumBomb AI aims at exposed player base cluster", str(strike_pos))
	check(launched_labels.size() == 1 and launched_labels[0] == vac.sw_label(), "VacuumBomb AI launch triggers enemy_superweapon_launched alert")
	check(alert_pings.size() >= 2, "VacuumBomb AI launch emits radar pings for target and silo", str(alert_pings.size()))
	check(Ra2Sfx._eva_player.playing and Ra2Sfx._eva_player.stream.resource_path.ends_with("Seva_WarnVacuumImploderLaunch.wav"), "VacuumBomb AI launch plays retail EVA warning")
	Events.radar_ping.disconnect(on_ping)
	Ra2Sfx.stop_eva()
	s.queue_free()
	await get_tree().process_frame

	# 2) Multi-house: Easy holds fire even with ready R3S_VAC; two Hard allied AIs do not stack both bombs on same spot
	var houses := [
		{"country": "美国", "team": 1},
		{"country": "苏联 (RA3)", "team": 2, "difficulty": 0, "commander": "欧列格"},
		{"country": "苏联 (RA3)", "team": 2, "difficulty": 2, "commander": "夏娜"},
		{"country": "苏联 (RA3)", "team": 2, "difficulty": 3, "commander": "莫斯克文"},
	]
	var s2 = await _spawn_match({
		"houses": houses,
		"country": "美国",
		"enemy_country": "苏联 (RA3)",
		"map_layout": "yr_crctbrd",
		"starting_funds": 10000,
		"opening": "prebuilt",
		"fog_of_war": false
	})
	var w2 = s2.battle
	var ai_easy = w2.house_controllers.get("enemy")
	var ai_hard = w2.house_controllers.get("ai2")
	var ai_brutal = w2.house_controllers.get("ai3")
	var v_easy = w2._place_building("R3S_VAC", "enemy", ai_easy.base_center + Vector2(-140, 120), true)
	var v_hard = w2._place_building("R3S_VAC", "ai2", ai_hard.base_center + Vector2(-140, 120), true)
	var v_brutal = w2._place_building("R3S_VAC", "ai3", ai_brutal.base_center + Vector2(-140, 120), true)
	for side_key in ["enemy", "ai2", "ai3"]:
		w2._side_power(side_key).low = false
	v_easy._sw_charge = v_easy.sw_recharge()
	v_hard._sw_charge = v_hard.sw_recharge()
	v_brutal._sw_charge = v_brutal.sw_recharge()

	Operations.tick(ai_easy)
	check(v_easy.sw_ready(), "RA3 Easy AI does not fire VacuumBomb (use_superweapons=false)")
	Operations.tick(ai_hard)
	check(not v_hard.sw_ready(), "RA3 Hard AI fires VacuumBomb in multi-house skirmish")
	# Second allied AI sees active vacuum already covering the same single player base -> avoids duplicate overlap
	var ev_list2: Array = w2.allied_state.get("ra3_protocol_events", [])
	var active_pt: Vector2 = ev_list2.back().get("pos", Vector2.INF) if not ev_list2.is_empty() else Vector2.INF
	var all_in_overlap := true
	for b in w2._buildings_for_side("ally"):
		if b.global_position.distance_to(active_pt) >= 300.0:
			all_in_overlap = false
			break
	if all_in_overlap:
		Operations.tick(ai_brutal)
		check(v_brutal.sw_ready(), "Second allied RA3 AI avoids stacking VacuumBomb on active impact")
	else:
		# Move player buildings into active_pt radius to verify overlap prevention deterministically
		var fake_vis: Array = [w2._buildings_for_side("ally")[0]]
		fake_vis[0].global_position = active_pt
		check(not Support.choose_vacuum_target(ai_brutal, v_brutal, fake_vis).is_finite(), "Second allied RA3 AI skips targets already inside active VacuumBomb")

	Ra2Sfx.stop_eva()
	s2.queue_free()
	await get_tree().process_frame

func _ready() -> void:
	await get_tree().process_frame
	await _test_ra3_separation_and_difficulty()
	await _test_ra3_vacuum_bomb_ai_launch()
	await _test_cnc4_separation_and_difficulty()
	await _test_ra2_untouched()
	print("AI_DIFF_DONE ", errors)
	get_tree().quit(int(errors > 0))
