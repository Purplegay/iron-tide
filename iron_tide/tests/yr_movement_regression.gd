extends Node

const Rules = preload("res://scripts/rules/yr_movement.gd")
const Maps = preload("res://scripts/world/native_maps.gd")
var checks := 0
var failed := 0

func check(condition: bool, label: String) -> void:
	checks += 1
	if not condition:
		failed += 1
		print("FAIL ", label)

func close(actual: float, expected: float, label: String) -> void:
	check(absf(actual - expected) < 0.01, "%s: %f != %f" % [label, actual, expected])

func _ready() -> void:
	if not str(ProjectSettings.get_setting("application/config/custom_user_dir_name", "")).begins_with("CodexIronTideValidation/"):
		get_tree().quit(2)
		return
	print("YR movement fixture: ", OS.get_user_data_dir())
	await get_tree().process_frame
	for mode in [MatchRules.RA2, MatchRules.EXTENDED]:
		await exercise(mode)
	print("YR movement: %d checks, %d failures" % [checks, failed])
	get_tree().quit(1 if failed else 0)

func exercise(mode: String) -> void:
	print("YR movement begin: ", mode)
	BattleRequest.configure_skirmish(mode, {"map_layout":"yr_crctbrd", "starting_funds":8000, "fog_of_war":false})
	var screen = load("res://scenes/battle.tscn").instantiate()
	add_child(screen)
	print("YR movement battle ready: ", mode)
	var world: Battle = screen.battle
	screen.process_mode = Node.PROCESS_MODE_DISABLED
	var map: Dictionary = Maps.data("yr_crctbrd")
	var positions := {}
	for tile: Array in map.cells:
		var cell := Vector2i(tile[0],tile[1])
		var p := (Vector2(cell) + Vector2(0.5,0.5)) * Maps.CELL
		if not positions.has(int(tile[2])) and not world.native_movement_ore.has(cell) and not map.bridge_section_by_cell.has(cell) and not world.path_service.is_blocked(p, int(tile[2]) == 9, int(tile[2]) == 10):
			positions[int(tile[2])] = p
	check(positions.has(13) and positions.has(9) and positions.has(11), mode + " fixture has clear, water, road")
	var p: Vector2 = positions.get(13, Vector2(3000,3000))
	var tanya: Unit = world.spawn_unit("TANY", "ally", p)
	var tank: Unit = world.spawn_unit("MTNK", "ally", p + Vector2(0,110))
	var ship: Unit = world.spawn_unit("DEST", "ally", positions.get(9,p))
	var hover: Unit = world.spawn_unit("LCRF", "ally", p + Vector2(0,220))
	var jet: Unit = world.spawn_unit("ORCA", "ally", p)
	var rocketeer: Unit = world.spawn_unit("JUMPJET", "ally", p)
	var rocket: Unit = world.spawn_unit("CMISL", "ally", p)
	close(tanya.base_speed, 49.5, mode + " Tanya retail base before terrain")
	close(tanya.base_speed * tanya.terrain_move_factor(), 39.6, mode + " Tanya clear cruise")
	close(tank.base_speed, 825.0 * 7 / 65 * Rules.VEHICLE_NAVAL_PACE_SCALE, mode + " harmonized vehicle drive pace")
	close(ship.base_speed, 825.0 * 6 / 65 * Rules.VEHICLE_NAVAL_PACE_SCALE, mode + " harmonized naval pace")
	close(jet.flight.max_speed(), jet.move_speed, mode + " aircraft uses base derived speed")
	close(jet.base_speed, 115.5, mode + " retail aircraft pace")
	var eagle: Unit = world.spawn_unit("BEAG", "ally", p)
	for aircraft: Unit in [jet, eagle, rocketeer]:
		aircraft.process_mode = Node.PROCESS_MODE_ALWAYS
		aircraft.set_physics_process(false)
		await get_tree().physics_frame
		await get_tree().process_frame
		aircraft.logistics.air_lift = 1.0
		aircraft.hull_angle = 0.0
		var goal := aircraft.position + Vector2(-170, 40)
		var arrived := false
		for step in 900:
			if aircraft.flight.travel(goal, 1.0 / 15.0, 8.0):
				arrived = true
				break
		check(arrived, mode + " reverse flight arrives at new speed " + aircraft.unit_id)
		aircraft.process_mode = Node.PROCESS_MODE_DISABLED
	close(rocketeer.base_speed, 30 * 825.0 / 256, mode + " jumpjet uses retail JumpjetSpeed")
	close(rocketeer.flight.max_speed(), rocketeer.move_speed, mode + " jumpjet no double conversion")
	close(rocket.base_speed, 165.0, mode + " CMISL Speed=20")
	var soldier: Unit = world.spawn_unit("E1", "ally", p)
	close(soldier.base_speed, 33.0, mode + " retail infantry pace")
	close(hover.base_speed, 49.5, mode + " retail transport cruise")
	var checked_catalog := 0
	for id in GameData.unit_index:
		var row: Dictionary = GameData.get_unit(id)
		if row.is_empty(): continue
		var profile := Rules.profile(row, "yr_crctbrd")

		check(is_finite(Rules.base_speed(profile, float(row.get("speed", 100.0)))), mode + " finite catalog pace " + id)
		checked_catalog += 1
	check(checked_catalog > 100, mode + " full populated catalog")
	print("Movement catalog ", mode, ": ", checked_catalog)
	close(Rules.base_speed(Rules.profile({"id":"CBLC","ra2":true}, "yr_sov01"), 0), 825.0 * 3 / 65 * Rules.VEHICLE_NAVAL_PACE_SCALE, mode + " mission overrides inherit stock locomotor")
	check(Rules.profile({"id":"MTNK","ra2":false}, "").is_empty(), mode + " extension definitions not overridden")
	close(Rules.terrain_factor({"type":"wheel"}, "railroad"), 0.5, mode + " wheel railroad factor")
	close(tanya.terrain_move_factor(), 0.8, mode + " Tanya clear factor")
	check(tanya.is_amphibious and hover.is_amphibious and not ship.is_amphibious, mode + " terrain scaling does not change unit movement permissions")
	close(Rules.terrain_factor({"type":"hover"}, "clear"), 0.5, mode + " retail hover table preserved")
	for terrain in [13, 11, 9]:
		if not positions.has(terrain): continue
		hover.global_position = positions[terrain]
		close(hover.terrain_move_factor(), 1.0, mode + " hover locomotor ignores land speed penalty " + str(terrain))
		var top := 0.0
		for i in 180:
			hover._move_toward(hover.position + Vector2(240,0), 1.0/15, false)
			top = maxf(top, hover.velocity.length())
		close(top, hover.move_speed, mode + " real hover steering velocity " + str(terrain))
	var robo: Unit = world.spawn_unit("ROBO", "ally", positions[13])
	close(robo.terrain_move_factor(), 1.0, mode + " robot tank hover ignores clear penalty")
	robo.free()
	var straight_from := Vector2.INF
	for tile: Array in map.cells:
		if int(tile[2]) != 13: continue
		var origin := (Vector2(tile[0],tile[1]) + Vector2(0.5,0.5)) * 55.0
		var clear := true
		for i in 9:
			var point := origin + Vector2(55*i,0)
			if world.path_service.is_blocked(point) or world.native_movement_ore.has(Vector2i((point/55.0).floor())):
				clear = false
				break
		if clear: straight_from = origin; break
	check(straight_from.is_finite(), mode + " finds open straight in retail map")
	if straight_from.is_finite():
		tank.process_mode = Node.PROCESS_MODE_ALWAYS
		tank.set_physics_process(false)
		tank.global_position = straight_from
		tank.hull_angle = 0.0
		tank._hull_prev = 0.0
		for i in 15:
			await get_tree().physics_frame
			var dt := tank.get_physics_process_delta_time()
			tank._move_toward(straight_from + Vector2(240,0), dt, false)
			tank._move_water_safe()
			await get_tree().process_frame
		print("YR movement straight tank: ", mode, " ", tank.position.x - straight_from.x, " world units in 15 physics steps")
		close(tank.position.x - straight_from.x, 1650.0 * 7.0 / 65.0 * Rules.VEHICLE_NAVAL_PACE_SCALE, mode + " 30 rule ticks harmonized tank in 15 physics steps")
		tank.global_position = straight_from
		tank.velocity = Vector2.ZERO
		BattleClock.set_speed(2.0)
		for i in 15:
			await get_tree().physics_frame
			tank._move_toward(straight_from + Vector2(420,0), tank.get_physics_process_delta_time(), false)
			tank._move_water_safe()
			await get_tree().process_frame
		close(tank.position.x - straight_from.x, 3300.0 * 7.0 / 65.0 * Rules.VEHICLE_NAVAL_PACE_SCALE, mode + " 2x moves twice the 1x distance")
		BattleClock.set_speed(1.0)
		tank.process_mode = Node.PROCESS_MODE_DISABLED
	var ore = preload("res://scripts/world/native_ore.gd").spawn(world, Vector2i((p/55.0).floor()), "ore", 4)
	close(tanya.terrain_move_factor(), 0.5, mode + " active ore replaces terrain")
	ore.amount = 0.0
	close(tanya.terrain_move_factor(), 0.8, mode + " depleted ore exposes terrain")
	ore.free()
	# Simulate legacy base and live modifiers in the serialized actor, not in setup.
	tanya.base_speed = 75
	tanya._base_speed = 90
	tanya.move_speed = 60
	tanya.velocity = Vector2(45, 0)
	rocketeer.global_position = p
	rocketeer.base_speed = 1.5 * 30.0 * 825.0 / 256.0
	rocketeer._base_speed = rocketeer.base_speed
	rocketeer.move_speed = rocketeer.base_speed
	rocketeer.velocity = Vector2(60.0, 0.0)
	var expected := tanya.position
	var snapshot: Dictionary = BattleSaves.Snapshot.new().capture(world)
	BattleSaves.Snapshot.new().restore(world, snapshot)
	var restored: Unit = null
	for unit in world.units:
		if unit.unit_id == "TANY" and unit.position == expected: restored = unit; break
	var jumpjet_found := false
	for unit in world.units:
		if unit.unit_id == "JUMPJET" and unit.position == p:
			jumpjet_found = true
			close(unit.velocity.x, 40.0, mode + " old jumpjet velocity rebased")
			close(unit.flight.max_speed(), unit.move_speed, mode + " restored jumpjet cruise has no double scaling")
			break
	check(jumpjet_found, mode + " restores Jumpjet via actual snapshot")
	check(restored != null, mode + " restore Tanya via actual snapshot")
	if restored != null:
		close(restored.base_speed, 49.5, mode + " old save base updated")
		close(restored._base_speed, 59.4, mode + " old save base bonus preserved")
		close(restored.velocity.x, 29.7, mode + " old save velocity rebased")
		close(restored.rebase_restored_movement(restored.velocity).x, 29.7, mode + " new save does not rescale")
	screen.free()
	await get_tree().process_frame
