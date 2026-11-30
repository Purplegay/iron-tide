extends "res://tests/logistics_regression.gd"

func silence() -> void:
	Ra2Sfx.stop_all()

func expect_eva(event: String, label: String) -> void:
	var id := GameData.ra2_eva_sound_id(event, battle.roster_faction())
	var clip := Ra2Sfx._stream_eva(str(GameData.ra2_eva_file(id).get("file", "")))
	check(clip != null and Ra2Sfx._eva_player.playing and Ra2Sfx._eva_player.stream == clip, label, id)

func silent(label: String) -> void:
	check(not Ra2Sfx._eva_player.playing and Ra2Sfx._eva_queue.is_empty(), label)

func unit(id: String, side: String, point := Vector2(1200, 1500)) -> Unit:
	var actor: Unit = battle.spawn_unit(id, side, point)
	activate(actor)
	return actor

func enter_building(actor: Unit, order: String, target: Building) -> void:
	check(target != null, order + " has a real building")
	if target == null: return
	actor.position = AlliedAbilities.approach(actor, target)
	check(AlliedAbilities.use(actor, order, target), "%s accepts %s" % [order, target.building_id])
	for i in 180:
		actor._physics_process(1.0 / 60.0)
		if actor._dead: break
	check(actor._dead, "%s completes at %s" % [order, target.building_id])

func exercise_mode(mode: String) -> void:
	setup_logistics_scene(mode, "Americans" if mode == MatchRules.RA2 else "Russians")
	check(battle.roster_faction() == ("allied" if mode == MatchRules.RA2 else "soviet"), mode + " correct advisor faction")
	battle.water_rects = []
	battle.path_service.set_water([])
	battle._refresh_pathing()
	var tag := mode + " / "
	var infantry := unit("E1", "ally")
	var hostile := unit("E1", "enemy")
	silence()
	hostile._grant_veteran(1, true)
	silent(tag + "enemy promotion is silent")
	infantry._grant_veteran(1, false)
	silent(tag + "preassigned rank is silent")
	infantry.credit_kill(100000.0, "enemy")
	check(infantry.veteran_level == 2, tag + "kill credit reaches elite")
	expect_eva("EVA_UnitPromoted", tag + "promotion uses local faction EVA sample")
	var cue := Ra2Sfx._stream("gupgrad1.wav")
	check(cue != null and Ra2Sfx._global_pool.any(func(p): return p.playing and p.stream == cue), tag + "retail promotion chime")
	silence()
	var voices: int = Ra2Sfx.a_voice_plays
	infantry._die()
	expect_eva("EVA_UnitLost", tag + "real friendly infantry death")
	check(Ra2Sfx.a_voice_plays == voices + 1, tag + "infantry death plays positional voice")
	var loss_plays: int = Ra2Sfx.a_eva_plays
	unit("E1", "ally")._die()
	check(Ra2Sfx.a_eva_plays == loss_plays and Ra2Sfx._eva_queue.is_empty(), tag + "near-simultaneous losses coalesced")
	silence()
	unit("CMIN", "ally")._die()
	expect_eva("EVA_UnitLost", tag + "miner destruction is a real loss")
	silence()
	hostile._die()
	silent(tag + "enemy death has no player EVA")
	unit("HORNET", "ally")._die()
	silent(tag + "spawned Hornet has no player EVA")
	var eliminated := unit("E1", "ally")
	eliminated.special.house_eliminated = true
	eliminated._die()
	silent(tag + "house cleanup has no player EVA")

	var refinery: Building = battle._place_building("GAREFN", "enemy", Vector2(2300, 2150), true)
	battle.enemy_funds = 5000.0
	silence()
	enter_building(unit("SPY", "ally"), "allied_infiltrate", refinery)
	expect_eva("EVA_BuildingInfCashStolen", tag + "successful refinery theft")
	battle.enemy_funds = 0.0
	silence()
	enter_building(unit("SPY", "ally"), "allied_infiltrate", refinery)
	expect_eva("EVA_BuildingInfiltrated", tag + "empty refinery does not claim stolen money")
	var power: Building = battle._place_building("GAPOWR", "ally", Vector2(2450, 1850), true)
	silence()
	enter_building(unit("SPY", "enemy"), "allied_infiltrate", power)
	expect_eva("EVA_PowerSabotaged", tag + "player receives victim-side warning")
	var enemy_plant: Building = battle._place_building("NAPOWR", "enemy", Vector2(2450, 2050), true)
	silence()
	enter_building(unit("SPY", "ally"), "allied_infiltrate", enemy_plant)
	expect_eva("EVA_BuildingInfiltratedPowerSabotaged", tag + "outgoing power sabotage")
	var enemy_barracks: Building = battle._place_building("NAHAND", "enemy", Vector2(2050, 2000), true)
	silence()
	enter_building(unit("SPY", "ally"), "allied_infiltrate", enemy_barracks)
	expect_eva("EVA_NewTechnologyAcquired", tag + "infiltration unlocks new recruit training")
	var lab: Building = battle._place_building("NATECH", "enemy", Vector2(1850, 2300), true)
	silence()
	enter_building(unit("SPY", "ally"), "allied_infiltrate", lab)
	expect_eva("EVA_BuildingInfTechStolen", tag + "lab technology theft")
	var radar: Building = battle._place_building("NARADR", "enemy", Vector2(1750, 1900), true)
	silence()
	enter_building(unit("SPY", "ally"), "allied_infiltrate", radar)
	expect_eva("EVA_BuildingInfiltrated", tag + "no radar damage claimed when fog is disabled")
	battle.fog = preload("res://scripts/world/fog_of_war.gd").new()
	battle.add_child(battle.fog)
	battle.fog.setup(battle)
	silence()
	enter_building(unit("SPY", "ally"), "allied_infiltrate", radar)
	expect_eva("EVA_BuildingInfRadarSabotaged", tag + "radar sabotage with actual fog")
	battle.fog.free()
	battle.fog = null
	var silo: Building = battle._place_building("NAMISL", "enemy", Vector2(2600, 1600), true)
	silo._sw_charge = 0.5
	silence()
	enter_building(unit("SPY", "ally"), "allied_infiltrate", silo)
	expect_eva("EVA_BuildingInfiltrated", tag + "superweapon reset uses generic line")
	check(silo._sw_charge == 0.0 and Ra2Sfx._eva_queue.is_empty(), tag + "reset and no separate spy death announcement")
	battle.allied_state.erase("blackout_ally")
	var other_power: Building = battle._place_building("NAPOWR", "enemy", Vector2(2100, 1600), true)
	silence()
	enter_building(unit("ENGINEER", "ally"), "allied_engineer", other_power)
	expect_eva("EVA_BuildingCaptured", tag + "engineer captures enemy building")
	var oil: Building = battle._place_building("CAOILD", "neutral", Vector2(1650, 1600), true)
	silence()
	enter_building(unit("ENGINEER", "ally"), "allied_engineer", oil)
	expect_eva("EVA_TechBuildingCaptured", tag + "engineer captures neutral oil derrick")
	check(Ra2Sfx._eva_queue.is_empty(), tag + "oil capture announces once")
	var hut: Building = preload("res://scripts/world/civilian_sites.gd").create(battle, "CABHUT", Vector2(2500, 1300))
	hut.special.bridge_span = Rect2(2550, 1300, 200, 80)
	silence()
	enter_building(unit("ENGINEER", "ally"), "allied_bridge", hut)
	expect_eva("EVA_BridgeRepaired", tag + "engineer restores bridge")
	check(hut.special.get("bridge_repaired", false), tag + "bridge state restored")
	screen.free()
	await get_tree().process_frame
