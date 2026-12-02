extends "res://tests/logistics_regression.gd"

func _warp_away_nodes() -> Array:
	return battle.effects_root.get_children().filter(func(fx): return fx is Ra2Fx and str(fx.anim.get("image", "")) == "WARPAWAY")

func _clear_warp_away_nodes() -> void:
	for fx in _warp_away_nodes():
		fx.free()

func _prep(u) -> void:
	activate(u)
	u.bonuses = MatchRules.neutral_bonuses()

func _aim_at(attacker, target) -> void:
	var d: Vector2 = (target.global_position - attacker.global_position).normalized()
	attacker.order_target(target, false, false)
	attacker.aim_dir = d
	attacker.hull_angle = d.angle()
	attacker.turret_angle = d.angle()
	attacker._cd_timer = 0.0

func exercise_mode(mode: String) -> void:
	var meta := RA2Art.fx("WARPAWAY")
	check(not meta.is_empty() and meta.get("tex") != null and int(meta.get("count", 0)) == 23 and meta.get("cell") == Vector2(124, 90) and is_equal_approx(float(meta.get("fps", 0.0)), 10.0) and str(meta.get("sound", "")) == "ChronoLegionKill", mode + ": WARPAWAY art metadata loaded")
	var files: Array = GameData.ra2_sound_files("ChronoLegionKill")
	check(GameData.has_ra2_sound("ChronoLegionKill") and files == ["ichrkill.wav"] and ResourceLoader.exists(GameData.ra2_sfx_path(files[0])), mode + ": ChronoLegionKill sound registered and wav exists")

	BattleRequest.configure_skirmish(mode, {"map_size": 3200, "starting_funds": 20000, "country": "美国", "fog_of_war": true})
	screen = load("res://scenes/battle.tscn").instantiate()
	stage.add_child(screen)
	battle = screen.battle
	screen.process_mode = Node.PROCESS_MODE_DISABLED

	# 1. Vehicle erasure (interrupt -> no fx, completion -> WARPAWAY + sound, no blast)
	var origin := Vector2(900, 900)
	var cleg = battle.spawn_unit("CLEG", "ally", origin)
	_prep(cleg)
	var tank = battle.spawn_unit("HTNK", "enemy", origin + Vector2(120, 0))
	_prep(tank)
	battle.fog.rebuild()
	_aim_at(cleg, tank)
	check(cleg._try_fire_ready() and tank.special.get("temporal_by") == cleg, mode + ": CLEG locks onto vehicle")
	AlliedAbilities.channel(cleg, 0.25)
	check(_warp_away_nodes().is_empty(), mode + ": partial vehicle channel spawns no WARPAWAY")
	cleg.order_stop()
	AlliedAbilities.channel(cleg, 0.1)
	check(_warp_away_nodes().is_empty() and not tank._dead, mode + ": interrupted channel spawns no WARPAWAY")

	_aim_at(cleg, tank)
	check(cleg._try_fire_ready(), mode + ": CLEG re-locks vehicle")
	var death_fx_before := get_tree().get_nodes_in_group("yr_death_effects").size()
	var sfx_before := Ra2Sfx.a_plays
	var tank_pos: Vector2 = tank.global_position
	var rate := preload("res://scripts/units/temporal_visual.gd").erase_rate(cleg)
	AlliedAbilities.channel(cleg, tank.max_hp / maxf(rate, 1.0) + 0.1)
	var warps := _warp_away_nodes()
	check(tank._dead and warps.size() == 1, mode + ": vehicle erasure spawns WARPAWAY")
	if warps.size() == 1:
		var fx = warps[0]
		check(fx.visible and fx.position.distance_to(tank_pos) < 0.5 and fx.z_index == DepthLayers.FX + 1 and is_equal_approx(fx.tint.a, 0.85), mode + ": vehicle WARPAWAY positioned and layered visibly")
	check(get_tree().get_nodes_in_group("yr_death_effects").size() == death_fx_before, mode + ": vehicle erasure leaves no ordinary explosion")
	check(Ra2Sfx.a_plays > sfx_before, mode + ": visible vehicle erasure plays ChronoLegionKill sound")

	# Pause freezes WARPAWAY; battle.ended still allows final-blow WARPAWAY to finish.
	if warps.size() == 1:
		var fx = warps[0]
		battle.paused = true
		fx._process(0.5)
		check(fx.frame == 0, mode + ": WARPAWAY pauses when battle is paused")
		battle.paused = false
		battle.ended = true
		fx._process(0.25)
		check(fx.frame >= 2, mode + ": WARPAWAY advances after battle.ended")
		fx._process(3.0)
		await get_tree().process_frame
		check(_warp_away_nodes().is_empty(), mode + ": WARPAWAY finishes and frees cleanly")
		battle.ended = false

	# Heavy vehicle gets scaled WARPAWAY
	_clear_warp_away_nodes()
	var apoc = battle.spawn_unit("APOC", "enemy", origin + Vector2(120, 30))
	_prep(apoc)
	battle.fog.rebuild()
	_aim_at(cleg, apoc)
	check(cleg._try_fire_ready(), mode + ": CLEG locks onto heavy vehicle APOC")
	rate = preload("res://scripts/units/temporal_visual.gd").erase_rate(cleg)
	AlliedAbilities.channel(cleg, apoc.max_hp / maxf(rate, 1.0) + 0.1)
	warps = _warp_away_nodes()
	check(apoc._dead and warps.size() == 1 and warps[0].node_scale >= 1.0, mode + ": APOC erasure spawns scaled WARPAWAY")
	_clear_warp_away_nodes()

	# 2. Building erasure (small power plant + large construction yard)
	var plant = battle._place_building("NAPOWR", "enemy", origin + Vector2(160, 0), true)
	battle.fog.rebuild()
	_aim_at(cleg, plant)
	check(cleg._try_fire_ready(), mode + ": CLEG locks onto building NAPOWR")
	death_fx_before = get_tree().get_nodes_in_group("yr_death_effects").size()
	sfx_before = Ra2Sfx.a_plays
	var plant_pos: Vector2 = plant.global_position
	rate = preload("res://scripts/units/temporal_visual.gd").erase_rate(cleg)
	AlliedAbilities.channel(cleg, plant.max_hp / maxf(rate, 1.0) + 0.1)
	warps = _warp_away_nodes()
	check(plant._dead and warps.size() == 1 and warps[0].visible and warps[0].position.distance_to(plant_pos) < 0.5, mode + ": power plant erasure spawns WARPAWAY at building center")
	check(get_tree().get_nodes_in_group("yr_death_effects").size() == death_fx_before, mode + ": power plant erasure leaves no ordinary explosion")
	check(Ra2Sfx.a_plays > sfx_before, mode + ": power plant erasure plays ChronoLegionKill")
	_clear_warp_away_nodes()

	var yard = battle._place_building("GACNST", "enemy", origin + Vector2(180, 0), true)
	battle.fog.rebuild()
	_aim_at(cleg, yard)
	check(cleg._try_fire_ready(), mode + ": CLEG locks onto large building GACNST")
	rate = preload("res://scripts/units/temporal_visual.gd").erase_rate(cleg)
	AlliedAbilities.channel(cleg, yard.max_hp / maxf(rate, 1.0) + 0.1)
	warps = _warp_away_nodes()
	check(yard._dead and warps.size() == 1 and warps[0].node_scale > 1.2, mode + ": large construction yard erasure scales WARPAWAY to footprint")
	_clear_warp_away_nodes()

	# 3. Infantry erasure
	var soldier = battle.spawn_unit("E2", "enemy", origin + Vector2(110, 0))
	_prep(soldier)
	battle.fog.rebuild()
	_aim_at(cleg, soldier)
	check(cleg._try_fire_ready(), mode + ": CLEG locks onto infantry")
	rate = preload("res://scripts/units/temporal_visual.gd").erase_rate(cleg)
	AlliedAbilities.channel(cleg, soldier.max_hp / maxf(rate, 1.0) + 0.1)
	warps = _warp_away_nodes()
	check(soldier._dead and warps.size() == 1 and is_equal_approx(warps[0].node_scale, 1.0), mode + ": infantry erasure spawns standard-scale WARPAWAY")
	_clear_warp_away_nodes()

	# 4. Chrono IFV (FV + CLEG passenger) erasure
	var ifv = battle.spawn_unit("FV", "ally", origin + Vector2(0, 120))
	_prep(ifv)
	var passenger = battle.spawn_unit("CLEG", "ally", ifv.position + Vector2(24, 0))
	_prep(passenger)
	await get_tree().physics_frame
	passenger.logistics.request_board(ifv)
	for i in 90:
		passenger._physics_process(1.0 / 60.0)
		if passenger.embarked_in == ifv:
			break
	var victim_ifv = battle.spawn_unit("HTNK", "enemy", origin + Vector2(140, 120))
	_prep(victim_ifv)
	battle.fog.rebuild()
	_aim_at(ifv, victim_ifv)
	check(passenger.embarked_in == ifv and ifv._try_fire_ready() and victim_ifv.special.get("temporal_by") == ifv, mode + ": Chrono IFV locks onto vehicle")
	var ifv_rate := preload("res://scripts/units/temporal_visual.gd").erase_rate(ifv)
	AlliedAbilities.channel(ifv, victim_ifv.max_hp / maxf(ifv_rate, 1.0) + 0.1)
	warps = _warp_away_nodes()
	check(victim_ifv._dead and warps.size() == 1, mode + ": Chrono IFV erasure spawns WARPAWAY")
	_clear_warp_away_nodes()

	# 5. Fog of war hides enemy erasure fx and suppresses sound
	var far := Vector2(2800, 2800)
	var enemy_cleg = battle.spawn_unit("CLEG", "enemy", far)
	_prep(enemy_cleg)
	var hidden_target = battle.spawn_unit("HTNK", "enemy", far + Vector2(80, 0))
	_prep(hidden_target)
	battle.fog.visible_cells.ally[battle.fog._index(far)] = 0
	battle.fog.visible_cells.ally[battle.fog._index(hidden_target.global_position)] = 0
	enemy_cleg.order_target(hidden_target, false, false)
	enemy_cleg.special[ForceFire.KEY] = hidden_target
	var d_far: Vector2 = (hidden_target.global_position - enemy_cleg.global_position).normalized()
	enemy_cleg.aim_dir = d_far
	enemy_cleg.hull_angle = d_far.angle()
	enemy_cleg.turret_angle = d_far.angle()
	enemy_cleg._cd_timer = 0.0
	check(enemy_cleg._try_fire_ready(), mode + ": hidden enemy CLEG locks target")
	sfx_before = Ra2Sfx.a_plays
	var enemy_rate := preload("res://scripts/units/temporal_visual.gd").erase_rate(enemy_cleg)
	AlliedAbilities.channel(enemy_cleg, hidden_target.max_hp / maxf(enemy_rate, 1.0) + 0.1)
	warps = _warp_away_nodes()
	check(hidden_target._dead and warps.size() == 1 and not warps[0].visible, mode + ": fog hides unseen WARPAWAY")
	check(Ra2Sfx.a_plays == sfx_before, mode + ": fog suppresses unseen ChronoLegionKill sound")
	_clear_warp_away_nodes()

	# 6. time_fracture cosmetic coexists with WARPAWAY + ChronoLegionKill
	MetaProgress.owned_cosmetics["time_fracture"] = true
	MetaProgress.set_cosmetic("CLEG", "weapon_fx", "time_fracture")
	var skin_target = battle.spawn_unit("HTNK", "enemy", origin + Vector2(125, -40))
	_prep(skin_target)
	battle.fog.rebuild()
	_aim_at(cleg, skin_target)
	check(cleg._try_fire_ready() and cleg.special.get("temporal_skin") == "time_fracture", mode + ": time_fracture CLEG locks onto vehicle")
	sfx_before = Ra2Sfx.a_plays
	rate = preload("res://scripts/units/temporal_visual.gd").erase_rate(cleg)
	AlliedAbilities.channel(cleg, skin_target.max_hp / maxf(rate, 1.0) + 0.1)
	warps = _warp_away_nodes()
	var has_seam: bool = battle.effects_root.get_children().any(func(fx): return fx.get("event") == "chrono_seam")
	check(skin_target._dead and warps.size() == 1 and has_seam and Ra2Sfx.a_plays > sfx_before, mode + ": time_fracture erasure plays both chrono_seam and WARPAWAY + sound")
	MetaProgress.set_cosmetic("CLEG", "weapon_fx", "stock")
	_clear_warp_away_nodes()

	# 7. Non-temporal removals (sale / scripted cleanup) never spawn WARPAWAY
	var sold = battle._place_building("GAPOWR", "ally", origin + Vector2(-160, 0), true)
	var cleanup = battle._place_building("NAPOWR", "enemy", origin + Vector2(-160, 180), true)
	sold.retire_sold()
	cleanup._die(null, true)
	check(_warp_away_nodes().is_empty(), mode + ": sale and scripted cleanup never spawn WARPAWAY")

	screen.free()
	await get_tree().process_frame
