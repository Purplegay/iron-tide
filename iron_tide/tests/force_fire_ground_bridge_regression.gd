extends Node

const Bridges = preload("res://scripts/world/bridge_damage.gd")
const Native = preload("res://scripts/world/native_maps.gd")
const HollywoodOverpass = preload("res://scripts/world/hollywood_overpass.gd")

var checks: Array = []
var failed := 0
var output_dir := ""

func check(ok: bool, label: String, detail = null) -> void:
	checks.append({"ok": ok, "label": label, "detail": str(detail) if detail != null else ""})
	if not ok:
		failed += 1
		push_error("FAIL: " + label + ("" if detail == null else " | " + str(detail)))

func _ready() -> void:
	output_dir = OS.get_environment("IRON_TIDE_REPORT_DIR")
	if output_dir.is_empty() or not ProjectSettings.get_setting("application/config/use_custom_user_dir", false):
		get_tree().quit(2)
		return
	await get_tree().process_frame
	for mode in [MatchRules.RA2, MatchRules.EXTENDED]:
		await test_team_skirmish_force_fire(mode)
	await test_overpass_outer_lanes_and_elevation()
	await test_naval_bridge_vs_land()
	Ra2Sfx.stop_all()
	Music.stop()
	Music.player.stream = null
	await get_tree().process_frame
	var file := FileAccess.open(output_dir.path_join("force_fire_ground_bridge.json"), FileAccess.WRITE)
	file.store_string(JSON.stringify({"checks": checks, "failed": failed}, "  "))
	file.close()
	print("FORCE_FIRE_GROUND_BRIDGE checks=", checks.size(), " failed=", failed)
	get_tree().quit(0 if failed == 0 else 1)

func _step_combat(battle, unit, frames := 90) -> void:
	for _i in frames:
		unit._physics_process(1.0 / 15.0)
		for shot in battle.projectiles_root.get_children():
			if shot is Projectile and not shot.is_queued_for_deletion():
				shot._physics_process(1.0 / 15.0)

func test_team_skirmish_force_fire(mode: String) -> void:
	var prefix := mode + "/2v2: "
	BattleRequest.configure_skirmish(mode, {
		"map_layout": "yr_bayopigs",
		"opening": "mcv",
		"fog_of_war": false,
		"houses": [
			{"country": "美国", "team": 1, "seat": 0, "spawn": 0, "color": "auto"},
			{"country": "苏俄", "team": 1, "seat": 1, "spawn": 1, "difficulty": 1, "color": "auto"},
			{"country": "伊拉克", "team": 2, "seat": 2, "spawn": 2, "difficulty": 1, "color": "auto"},
			{"country": "韩国", "team": 2, "seat": 3, "spawn": 3, "difficulty": 1, "color": "auto"},
		]
	})
	var screen = load("res://scenes/battle.tscn").instantiate()
	add_child(screen)
	await get_tree().process_frame
	var battle = screen.battle
	battle.set_process(false)
	battle.set_physics_process(false)
	check(BattleRequest.friendly("ally", "enemy"), prefix + "fixture puts seat 1 (enemy) on player's team")

	var span: Rect2 = Native.data("yr_bayopigs").bridge_decks[0]
	var section := Bridges.section_at(battle, span.get_center())
	var bridge_pt := section.get_center()
	var ground_pt := Vector2(1400, 1400)
	var tank = battle.spawn_unit("MTNK", "ally", ground_pt + Vector2(-120, 0))
	tank.process_mode = Node.PROCESS_MODE_DISABLED
	battle.select_unit(tank, false)

	var picked_ground = ForceFire.pick(battle, ground_pt)
	check(picked_ground is ForceFirePoint, prefix + "empty ground picks ForceFirePoint")
	check(ForceFire.reason(battle, tank, picked_ground).is_empty(), prefix + "empty ground force-fire allowed when seat 1 is ally", ForceFire.reason(battle, tank, picked_ground))
	battle.command_mode = "attack"
	check(battle.command_cursor.resolve(ground_pt, true) == "attack", prefix + "attack cursor allows empty ground")
	check(ForceFire.issue(battle, ground_pt) == 1 and tank.attack_target is ForceFirePoint, prefix + "ForceFire.issue accepts empty ground")
	var dummy = battle.spawn_unit("MTNK", "enemy", ground_pt)
	dummy.process_mode = Node.PROCESS_MODE_DISABLED
	var dummy_hp: float = dummy.hp
	_step_combat(battle, tank, 60)
	check(dummy.hp < dummy_hp, prefix + "forced ground shot actually damages unit at ground point")
	dummy.queue_free()

	# Warhead with AffectsAllies=no must still be allowed on ForceFirePoint.
	var no_ally_wh := ""
	for wh_id in GameData.ra2_warheads:
		if GameData.warhead_blocks_friendly_damage(wh_id):
			no_ally_wh = wh_id
			break
	if not no_ally_wh.is_empty():
		var w := {"damage": 25.0, "ra2_warhead": no_ally_wh}
		check(ForceFire.weapon_reason("ally", picked_ground, w).is_empty(), prefix + "AffectsAllies=no warhead still allowed on empty ground", no_ally_wh)

	# Bridge force fire in 2v2 with seat 1 allied.
	tank.order_stop()
	tank.position = bridge_pt + Vector2(-120, 0)
	var hp_before := Bridges.health(battle, section)
	check(battle.command_cursor.resolve(bridge_pt, true) == "attack", prefix + "attack cursor allows bridge")
	check(ForceFire.issue(battle, bridge_pt) == 1, prefix + "ForceFire.issue accepts bridge when seat 1 is ally")
	_step_combat(battle, tank, 90)
	check(Bridges.health(battle, section) < hp_before, prefix + "forced bridge shot reduces bridge health in 2v2", [hp_before, Bridges.health(battle, section)])

	# Allied AI teammate: explicit force-fire works, ordinary auto-domain stays blocked.
	var teammate = battle.spawn_unit("MTNK", "enemy", tank.position + Vector2(110, 0))
	teammate.process_mode = Node.PROCESS_MODE_DISABLED
	tank.order_stop()
	check(not tank.attack_domain_valid(teammate, false), prefix + "ordinary domain still protects allied AI teammate")
	check(ForceFire.reason(battle, tank, teammate).is_empty(), prefix + "explicit force-fire can target allied AI teammate", ForceFire.reason(battle, tank, teammate))
	check(ForceFire.issue(battle, teammate.art_center()) == 1 and tank.attack_target == teammate, prefix + "ForceFire.issue targets allied AI teammate")

	# Open-topped carrier with passenger in 2v2.
	var bfrt = battle.spawn_unit("BFRT", "ally", ground_pt + Vector2(-140, 80))
	bfrt.process_mode = Node.PROCESS_MODE_DISABLED
	var gi = battle.spawn_unit("E1", "ally", bfrt.position)
	gi.process_mode = Node.PROCESS_MODE_DISABLED
	bfrt.logistics.passengers.append(gi)
	gi.embarked_in = bfrt
	check(bfrt.attack_domain_valid(picked_ground, true), prefix + "open-topped carrier can force-fire empty ground in 2v2")
	check(bfrt.attack_domain_valid(teammate, true), prefix + "open-topped carrier can force-fire allied teammate in 2v2")

	# Defensive building force-fire ground in 2v2.
	var pill = battle._place_building("GAPILL", "ally", ground_pt + Vector2(-90, 0), true)
	pill._buildup_play = -1.0
	battle.select_building(pill)
	check(ForceFire.reason(battle, pill, picked_ground).is_empty(), prefix + "defense building can force-fire empty ground in 2v2")
	check(ForceFire.issue(battle, ground_pt) == 1 and pill._fire(), prefix + "defense building fires at ground point in 2v2")

	battle.command_mode = ""
	screen.queue_free()
	await get_tree().process_frame

func test_overpass_outer_lanes_and_elevation() -> void:
	# 1. yr_hills elevated overpass: clicking visible elevated deck damages bridge.
	BattleRequest.configure_skirmish(MatchRules.EXTENDED, {"map_layout": "yr_hills", "opening": "mcv", "fog_of_war": false})
	var screen = load("res://scenes/battle.tscn").instantiate()
	add_child(screen)
	await get_tree().process_frame
	var battle = screen.battle
	battle.set_process(false)
	battle.set_physics_process(false)
	var span: Rect2 = Native.data("yr_hills").bridge_decks[0]
	var section := Bridges.section_at(battle, span.get_center())
	var center := section.get_center()
	var vis_click: Vector2 = center + battle.ground.overpass.deck_rise
	var tank = battle.spawn_unit("MTNK", "ally", center + Vector2(-120, 0))
	tank.process_mode = Node.PROCESS_MODE_DISABLED
	battle.select_unit(tank, false)
	var hp_before := Bridges.health(battle, section)
	check(ForceFire.issue(battle, vis_click) == 1, "yr_hills: visible elevated deck click accepted")
	_step_combat(battle, tank, 90)
	check(Bridges.health(battle, section) < hp_before, "yr_hills: visible elevated deck click damages bridge", [hp_before, Bridges.health(battle, section)])
	screen.queue_free()
	await get_tree().process_frame

	# 2. yr_bayopigs flat 3-lane overpass: clicking outer lane (+1 cell laterally) deals full direct hit.
	BattleRequest.configure_skirmish(MatchRules.EXTENDED, {"map_layout": "yr_bayopigs", "opening": "mcv", "fog_of_war": false})
	screen = load("res://scenes/battle.tscn").instantiate()
	add_child(screen)
	await get_tree().process_frame
	battle = screen.battle
	battle.set_process(false)
	battle.set_physics_process(false)
	var row: Dictionary = Native.data("yr_bayopigs")
	span = row.bridge_decks[0]
	section = Bridges.section_at(battle, span.get_center())
	var first := Vector2i((span.position / Native.CELL).round())
	var lateral := Vector2(0.0, Native.CELL) if row.deck_horizontal.has(first) else Vector2(Native.CELL, 0.0)
	var outer_lane_pt := section.get_center() + lateral * 1.35 # outer half of lane +1 (> 0.5 cell from center anchor)
	check(Bridges.section_at(battle, outer_lane_pt) == section, "yr_bayopigs: outer lane point belongs to bridge section")
	tank = battle.spawn_unit("MTNK", "ally", outer_lane_pt + Vector2(-120, 0))
	tank.process_mode = Node.PROCESS_MODE_DISABLED
	battle.select_unit(tank, false)
	hp_before = Bridges.health(battle, section)
	var expected_dmg: float = float(tank._weapon_for_target(ForceFire.pick(battle, outer_lane_pt)).damage)
	check(ForceFire.issue(battle, outer_lane_pt) == 1, "yr_bayopigs: outer lane force-fire accepted")
	var shot := Projectile.new()
	shot.setup(tank.position, tank.attack_target, tank._weapon_for_target(tank.attack_target), expected_dmg, {}, "ally", tank)
	shot.process_mode = Node.PROCESS_MODE_DISABLED
	battle.projectiles_root.add_child(shot)
	shot._explode()
	check(is_equal_approx(hp_before - Bridges.health(battle, section), expected_dmg), "yr_bayopigs: outer lane direct hit deals full unattenuated bridge damage", [hp_before - Bridges.health(battle, section), expected_dmg])
	screen.queue_free()
	await get_tree().process_frame

	# 3. yr_all02umd Hollywood elevated 3-lane overpass: clicking visible outer lane (-2 cells) damages bridge.
	BattleRequest.configure_mission("yr_hollywood", {})
	screen = load("res://scenes/battle.tscn").instantiate()
	add_child(screen)
	await get_tree().process_frame
	battle = screen.battle
	battle.set_process(false)
	battle.set_physics_process(false)
	span = Native.data("yr_all02umd").bridge_decks[0]
	section = Bridges.section_at(battle, span.get_center())
	var outer_hollywood := section.get_center() - Vector2(Native.CELL * 2.0, 0.0)
	var vis_hollywood := outer_hollywood + HollywoodOverpass.RISE
	tank = battle.spawn_unit("MTNK", "ally", outer_hollywood + Vector2(-120, 0))
	tank.process_mode = Node.PROCESS_MODE_DISABLED
	battle.select_unit(tank, false)
	hp_before = Bridges.health(battle, section)
	check(ForceFire.issue(battle, vis_hollywood) == 1, "yr_all02umd: visible elevated outer lane click accepted")
	_step_combat(battle, tank, 90)
	check(Bridges.health(battle, section) < hp_before, "yr_all02umd: visible elevated outer lane click damages bridge", [hp_before, Bridges.health(battle, section)])
	screen.queue_free()
	await get_tree().process_frame

func test_naval_bridge_vs_land() -> void:
	for layout in ["yr_bayopigs", "yr_crctbrd"]:
		BattleRequest.configure_skirmish(MatchRules.EXTENDED, {"map_layout": layout, "opening": "mcv", "fog_of_war": false})
		var screen = load("res://scenes/battle.tscn").instantiate()
		add_child(screen)
		await get_tree().process_frame
		var battle = screen.battle
		battle.set_process(false)
		battle.set_physics_process(false)
		var row: Dictionary = Native.data(layout)
		var water_bridge_pt := Vector2.INF
		for cell: Vector2i in row.bridge_base:
			if (int(row.bridge_base[cell]) & 2) != 0 and row.bridge_section_by_cell.has(cell):
				water_bridge_pt = (Vector2(cell) + Vector2.ONE * 0.5) * Native.CELL
				break
		check(water_bridge_pt.is_finite(), layout + ": found water-spanning bridge cell")
		var land_pt: Vector2 = BattleRequest.Houses.starts(layout, battle.map_size)[0]
		var b_pick = ForceFire.pick(battle, water_bridge_pt)
		var l_pick = ForceFire.pick(battle, land_pt)
		check(b_pick.is_naval, layout + ": water-spanning bridge ForceFirePoint is_naval=true")
		check(not l_pick.is_naval, layout + ": dry land ForceFirePoint is_naval=false")
		for uid in ["SUB", "DLPH"]:
			var u = battle.spawn_unit(uid, "ally", water_bridge_pt)
			u.process_mode = Node.PROCESS_MODE_DISABLED
			check(ForceFire.reason(battle, u, b_pick).is_empty(), layout + "/" + uid + ": can force-fire water-spanning bridge", ForceFire.reason(battle, u, b_pick))
			check(not ForceFire.reason(battle, u, l_pick).is_empty(), layout + "/" + uid + ": still blocked from dry land")
			u.queue_free()
		screen.queue_free()
		await get_tree().process_frame
