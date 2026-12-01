extends "res://tests/expedition_regression.gd"
const Snapshot = preload("res://scripts/save/battle_snapshot.gd")

func _factions_in(ids: Array[String]) -> Dictionary:
	var seen := {}
	for id: String in ids:
		var ud := GameData.get_unit(id)
		if not ud.is_empty():
			seen[str(ud.get("faction", ""))] = true
	return seen

func _near_edge(pos: Vector2, map_size: float) -> bool:
	return pos.x <= 48.0 or pos.y <= 48.0 or pos.x >= map_size - 48.0 or pos.y >= map_size - 48.0

func _ready() -> void:
	output_dir = OS.get_environment("IRON_TIDE_REPORT_DIR")
	if not OS.get_user_data_dir().contains("CodexIronTideValidation"):
		get_tree().quit(2)
		return
	# 1. Roster coverage across all 30 stages: always 3-faction mixed.
	var all_mixed := true
	var naval_present := true
	for stage in range(1, Campaign.TOTAL + 1):
		for wave in [1, 2, 3]:
			var land := Campaign.wave_units(stage, false, "", false, wave, false)
			var f := _factions_in(land)
			if not (f.has("allied") and f.has("soviet") and f.has("yuri")):
				all_mixed = false
			var sea := Campaign.wave_units(stage, false, "", false, wave, true)
			if not sea.any(func(id): return GameData.unit_production_category(GameData.get_unit(id)) == "naval"):
				naval_present = false
			var raid := Campaign.wave_units(stage, false, "", true, wave, false)
			var rf := _factions_in(raid)
			if not (rf.has("allied") and rf.has("soviet") and rf.has("yuri")):
				all_mixed = false
		var def_wave := Campaign.defense_wave(stage, 1, false, "", true)
		var df := _factions_in(def_wave)
		if not (df.has("allied") and df.has("soviet") and df.has("yuri")):
			all_mixed = false
	check(all_mixed, "all 30 stages wave/defend/raid rosters mix allied+soviet+yuri")
	check(naval_present, "naval maps include naval reinforcements across all 30 stages")

	# 2. Naval map live test: ground paradrop + edge air + chrono naval + mid-drop save/load.
	new_ready("美国", 21)
	var run: Dictionary = Expedition.state.duplicate(true)
	run.routes[0].map = "exp_fortress"
	run.routes[0].size = 4800
	run.routes[0].task = "capture"
	run.routes[0].elite = true
	run.routes[0].elite_tactic = "armor_column"
	Expedition.commit(run)
	check(Expedition.launch(0), "launch naval fortress stage")
	if instantiate_battle():
		var tasks = screen.expedition_runtime.tasks
		var before_units: int = battle.units.size()
		var before_fx: int = battle.effects_root.get_child_count()
		tasks.wave()
		var immediate: Array = battle.units.slice(before_units)
		var planes: Array = immediate.filter(func(u): return u.unit_id == "PDPLANE")
		var air_spawned: Array = immediate.filter(func(u): return u.is_air and u.unit_id != "PDPLANE")
		var naval_spawned: Array = immediate.filter(func(u): return u.is_naval)
		var direct_ground: Array = immediate.filter(func(u): return not u.is_air and not u.is_naval)
		var white := Color(HouseColor.EXPEDITION_REINFORCEMENT_HEX)
		check(direct_ground.is_empty(), "no ground wave units spawn directly on ground")
		check(planes.size() >= 1, "ground wave launches paradrop cargo plane(s)")
		check(planes.all(func(p): return p._col.is_equal_approx(white)), "paradrop cargo plane uses bright white FutureTech reinforcement paint")
		check(air_spawned.size() >= 2, "stage 21 spawns air reinforcements")
		check(air_spawned.all(func(u): return _near_edge(u.position, battle.map_size) and u.logistics.air_lift >= 0.99 and u.has_move_order and u.special.get("expedition_wave_arrival", "") == "edge" and u._col.is_equal_approx(white)), "air reinforcements enter from map edge in bright white with attack-move")
		check(naval_spawned.size() >= 2, "stage 21 naval map spawns naval reinforcements")
		check(naval_spawned.all(func(u): return battle.path_service.in_naval_water(u.position) and u.has_move_order and u.special.get("expedition_wave_arrival", "") == "chrono" and u._col.is_equal_approx(white)), "naval reinforcements chrono-warp into navigable water in bright white with attack-move")
		var ordinary_enemy = battle.spawn_unit("HTNK", "enemy", battle.enemy_base_center)
		if ordinary_enemy != null:
			check(not ordinary_enemy._col.is_equal_approx(white), "ordinary enemy units keep normal house color rather than reinforcement white")
			ordinary_enemy.queue_free()
		check(battle.effects_root.get_child_count() > before_fx, "chrono-warp spawns arrival visual effects")
		# Advance planes until at least one unit is mid-parachute, then save & restore.
		for step in 400:
			for p in planes:
				if is_instance_valid(p) and not p._dead:
					p._physics_process(0.05)
			if battle.units.any(func(u): return u.special.has("para_height") and u.special.get("expedition_wave_arrival", "") == "paradrop"):
				break
		var mid_para: Array = battle.units.filter(func(u): return u.special.has("para_height") and u.special.get("expedition_wave_arrival", "") == "paradrop")
		check(not mid_para.is_empty() and mid_para.all(func(u): return u.is_air_target()), "dropped units descend under parachute as air targets")
		# Verify MGTK never disguises as a tree while under parachute.
		var mgtk = battle.spawn_unit("MGTK", "enemy", battle.enemy_base_center)
		if mgtk != null:
			mgtk.special.para_height = 120.0
			check(AlliedAbilities.disguise_visual(mgtk).is_empty(), "parachuting Mirage Tank does not disguise as tree")
			mgtk.queue_free()
		var codec := Snapshot.new()
		var snap := codec.capture(battle)
		check(BattleSaves.validate(snap).is_empty(), "mid-paradrop mixed wave checkpoint validates", BattleSaves.validate(snap))
		codec.restore(battle, snap)
		get_tree().paused = false
		battle.paused = false
		# Finish all cargo planes and parachute descents after restore.
		for step in 800:
			var active_planes: Array = battle.units.filter(func(u): return battle.actor_alive(u) and u.unit_id == "PDPLANE")
			var active_chutes: Array = battle.units.filter(func(u): return battle.actor_alive(u) and u.special.has("para_height"))
			if active_planes.is_empty() and active_chutes.is_empty():
				break
			for p in active_planes: p._physics_process(0.1)
			for c in active_chutes: c._physics_process(0.1)
		var landed: Array = battle.units.filter(func(u): return battle.actor_alive(u) and u.special.get("expedition_wave_arrival", "") == "paradrop")
		var expected_all := Campaign.wave_units(21, true, "armor_column", false, 1, true)
		var expected_ground := expected_all.filter(func(id): return GameData.unit_production_category(GameData.get_unit(id)) not in ["air", "naval"])
		check(landed.size() == expected_ground.size(), "all paradropped mixed ground units survive landing after restore", {"landed": landed.size(), "expected": expected_ground.size()})
		check(landed.all(func(u): return not u.special.has("para_height") and not u.is_air_target() and u.is_in_group("ground_units") and u.has_move_order and u._col.is_equal_approx(white)), "landed ground units restore ground state, bright white paint after checkpoint, and attack-move")
		if not landed.is_empty():
			var sample = landed[0]
			AlliedAbilities.change_side(sample, "ally")
			check(sample._col.is_equal_approx(HouseColor.player_color()), "mind-controlled reinforcement switches to player house color")
			AlliedAbilities.change_side(sample, "enemy")
			check(sample._col.is_equal_approx(white), "released reinforcement returns to bright white paint")
		var landed_factions := {}
		var landed_vehicles := 0
		for u in landed:
			landed_factions[str(GameData.get_unit(u.unit_id).get("faction", ""))] = true
			if GameData.unit_production_category(u.data) == "vehicle":
				landed_vehicles += 1
				check(u.special.get("expedition_elite_tactic", "") == "armor_column", "paradropped vehicle keeps elite tactic buff " + u.unit_id)
		check(landed_factions.has("allied") and landed_factions.has("soviet") and landed_factions.has("yuri"), "landed paradrop wave mixes all three factions")
		check(landed_vehicles >= 3, "paradropped wave includes multiple armored vehicles")
		await finish()

	# 3. Landlocked map live test: no naval spawns, ground paradrop + edge air work cleanly.
	new_ready("苏俄", 8)
	var land_run: Dictionary = Expedition.state.duplicate(true)
	land_run.routes[0].map = "ore_frontier"
	land_run.routes[0].size = 3200
	land_run.routes[0].task = "radar"
	land_run.routes[0].elite = false
	land_run.routes[0].elite_tactic = ""
	Expedition.commit(land_run)
	check(Expedition.launch(0), "launch landlocked radar stage")
	if instantiate_battle():
		var tasks = screen.expedition_runtime.tasks
		var before_units: int = battle.units.size()
		tasks.wave()
		var spawned: Array = battle.units.slice(before_units)
		check(spawned.filter(func(u): return u.is_naval).is_empty(), "landlocked map spawns no naval units")
		check(spawned.filter(func(u): return u.unit_id == "PDPLANE").size() == 1, "landlocked map launches paradrop plane")
		check(spawned.filter(func(u): return u.is_air and u.unit_id != "PDPLANE" and _near_edge(u.position, battle.map_size)).size() == 1, "landlocked stage 8 spawns edge air unit")
		await finish()

	print("MIXED WAVE checks=", checks.size(), " failed=", failed)
	get_tree().quit(0 if failed == 0 else 1)
