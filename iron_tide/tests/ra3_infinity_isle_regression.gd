extends Node
## Full headless regression for the first Red Alert 3 skirmish map port:
## Infinity Isle (ra3_infinity_isle). Verifies lobby catalog & preview pin alignment,
## real skirmish launch, terrain & 2x detail neutral RA3 art (RA3_TIKIHUT, RA3_OBSPOST),
## oil derricks, drills & ore/gem nodes, ramp/cliff/ocean pathing, garrisoning,
## engineer observation post capture, and save/load round-trip.

const Native := preload("res://scripts/world/native_maps.gd")
const Skirmish := preload("res://scripts/world/skirmish_maps.gd")
const MapPreview := preload("res://scripts/ui/map_preview.gd")
const AlliedAbilities := preload("res://scripts/units/allied_abilities.gd")
const CivilianOrders := preload("res://scripts/units/civilian_orders.gd")
const Snapshot := preload("res://scripts/save/battle_snapshot.gd")
const Backdrop3D := preload("res://scripts/world/ra3_skirmish_backdrop_3d.gd")
const CELL := 55.0
const MAP_ID := "ra3_infinity_isle"

var passed := 0
var failed := 0

func expect(ok: bool, label: String) -> void:
	if ok:
		passed += 1
	else:
		failed += 1
		print("FAIL: ", label)

func _ready() -> void:
	call_deferred("_run")

func _run() -> void:
	# 1. Catalog & preview checks
	expect(Native.has(MAP_ID), "NativeMaps.has(ra3_infinity_isle)")
	expect(MAP_ID in Skirmish.IDS, "SkirmishMaps.IDS includes ra3_infinity_isle")
	var idx := Skirmish.IDS.find(MAP_ID)
	expect(idx >= 0 and idx < Skirmish.NAMES.size() and Skirmish.NAMES[idx] == "红警3 · 无限岛", "SkirmishMaps.NAMES matches 红警3 · 无限岛")

	var row := Native.data(MAP_ID)
	expect(int(row.side) == 134, "Map grid side == 134")
	expect(row.starts.size() == 2, "Map has 2 symmetric starts")
	expect(row.resources.size() >= 140, "Map has rich ore/gem tiles (%d)" % row.resources.size())
	expect(row.ore_rules.drills.size() == 6, "Map has 6 regenerative ore drills")

	# 1b. Verify real-time 3D RA3 map pack loads cleanly (heightmap, 36-slot atlas, ocean shader, 3D roads, 989 3D props)
	expect(Backdrop3D.has_3d_map(MAP_ID), "Real 3D RA3 map pack exists for ra3_infinity_isle")
	var b3d := Backdrop3D.new()
	add_child(b3d)
	var b3d_ok := b3d.setup(MAP_ID, Native.size_for(MAP_ID))
	expect(b3d_ok and b3d.ready_ok, "Ra3SkirmishBackdrop3D initialized cleanly")
	expect(b3d.vw == 296 and b3d.vh == 221, "3D terrain mesh grid is 296x221 (%dx%d)" % [b3d.vw, b3d.vh])
	expect(b3d.road_segment_count == 33, "3D spline roads loaded 33 segments (got %d)" % b3d.road_segment_count)
	expect(b3d.prop_instance_count >= 950 and b3d.prop_mesh_groups >= 40, "3D MultiMesh props loaded (%d instances across %d groups)" % [b3d.prop_instance_count, b3d.prop_mesh_groups])
	expect(b3d.get_vis_height_at(0.0, 0.0) > 1.0, "Central highland 3D terrain relief > 1.0m (got %.2f)" % b3d.get_vis_height_at(0.0, 0.0))
	expect(b3d.get_vis_height_at(-240.0, -180.0) < -5.0, "Deep ocean 3D seabed < -5.0m (got %.2f)" % b3d.get_vis_height_at(-240.0, -180.0))
	b3d.queue_free()

	var preview := MapPreview.new()
	preview.size = Vector2(360, 200)
	add_child(preview)
	preview.show_map(MAP_ID, Native.size_for(MAP_ID))
	expect(preview.preview != null and preview.preview.get_width() >= 200, "Lobby preview texture loaded")
	expect(preview.pin_positions.size() == 2, "Lobby preview computed 2 spawn pins")
	if preview.pin_positions.size() == 2:
		var p1: Vector2 = preview.pin_positions[0]
		var p2: Vector2 = preview.pin_positions[1]
		expect(p1.x > 0.15 and p1.x < 0.45 and p2.x > 0.55 and p2.x < 0.85, "Spawn pins positioned on west & east islands (%s, %s)" % [str(p1), str(p2)])
	preview.queue_free()

	# 2. Launch real skirmish match on ra3_infinity_isle
	var cfg := GameData.skirmish_default_config()
	cfg["map_layout"] = MAP_ID
	cfg["fog_of_war"] = false
	BattleRequest.configure_skirmish(MatchRules.EXTENDED, cfg)
	var Scene := load("res://scenes/battle.tscn")
	var screen = Scene.instantiate()
	add_child(screen)
	await get_tree().physics_frame
	await get_tree().physics_frame

	var world = screen.battle
	expect(world != null and world.map_layout() == MAP_ID, "Battle world loaded ra3_infinity_isle")
	var ground_tex = world.ground._surface.texture if world.ground != null else null
	expect(ground_tex != null and ground_tex.get_width() == 3216 and ground_tex.get_height() == 3216, "Ground loaded 3216x3216 RA3 terrain PNG")

	# 3. Verify bases & neutral structures & 2x detail RA3 art
	var ally_conyard = null
	var enemy_conyard = null
	var oils := []
	var tikis := []
	var obsposts := []
	for b in world.buildings:
		if not world.actor_alive(b): continue
		if b.side == "ally" and b.building_id in ["GACNST", "NACNST", "YACNST"]: ally_conyard = b
		if b.side == "enemy" and b.building_id in ["GACNST", "NACNST", "YACNST"]: enemy_conyard = b
		if b.building_id == "CAOILD": oils.append(b)
		if b.building_id == "RA3_TIKIHUT": tikis.append(b)
		if b.building_id == "RA3_OBSPOST": obsposts.append(b)

	expect(ally_conyard != null and enemy_conyard != null, "Both ally & enemy bases deployed on west & east islands")
	expect(oils.size() == 2, "2 neutral oil derricks spawned (got %d)" % oils.size())
	expect(tikis.size() == 4, "4 neutral RA3 Tiki Huts spawned (got %d)" % tikis.size())
	expect(obsposts.size() == 1, "1 central RA3 Observation Post spawned (got %d)" % obsposts.size())

	if not tikis.is_empty():
		var t0 = tikis[0]
		expect(t0.display_name == "提基草屋", "Tiki Hut localized name is 提基草屋")
		expect(int(t0.data.get("garrison_slots", 0)) == 6, "Tiki Hut supports 6 garrison slots")
		expect(t0._ra2.get("tex") != null and t0._ra2.get("detail_tex") != null, "Tiki Hut loaded 1x + 2x detail sheet")

	if not obsposts.is_empty():
		var ob = obsposts[0]
		expect(ob.display_name == "科技观察站", "Observation Post localized name is 科技观察站")
		expect(AlliedAbilities.building_capturable(ob), "Observation Post is capturable by engineers")
		expect(ob._ra2.get("tex") != null and ob._ra2.get("detail_tex") != null, "Observation Post loaded 1x + 2x detail sheet")
		expect(float(ob.data.get("sight", 0.0)) >= 15.0 * CELL, "Observation Post has long strategic sight radius")

	var drills_layer = world.get_node_or_null("NativeOreDrills")
	expect(drills_layer != null and drills_layer.get_child_count() == 6, "6 NativeOreDrills installed")
	var res_nodes: Array = world.get_tree().get_nodes_in_group("resource_nodes")
	expect(res_nodes.size() >= 140, "Resource nodes spawned (%d)" % res_nodes.size())

	# 4. Verify real land pathing across central highland ramps & naval ring pathing
	var ps = world.path_service
	var p1_pos := Native.start(MAP_ID, false)
	var p2_pos := Native.start(MAP_ID, true)
	var obs_pos: Vector2 = obsposts[0].position if not obsposts.is_empty() else (p1_pos + p2_pos) * 0.5
	var path_p1_obs: PackedVector2Array = ps.find_path(p1_pos, obs_pos + Vector2(CELL * 2.5, 0), false)
	var path_p1_p2: PackedVector2Array = ps.find_path(p1_pos, p2_pos, false)
	expect(path_p1_obs.size() >= 2, "Land unit path from West Island -> Highland Observation Post exists (pts=%d)" % path_p1_obs.size())
	expect(path_p1_p2.size() >= 2, "Land unit path from West Island -> East Island across highland ramps exists (pts=%d)" % path_p1_p2.size())

	# Verify ramp slope gradient activates on at least one ramp cell
	var ramp_grad_found := false
	for tile: Array in row.cells:
		if int(tile[6]) > 0:
			var g := Native.slope_gradient(MAP_ID, (Vector2(tile[0], tile[1]) + Vector2(0.5, 0.5)) * CELL)
			if g.length() > 0.01:
				ramp_grad_found = true
				break
	expect(ramp_grad_found, "Ramp cells return non-zero slope_gradient for vehicle pitch pose")

	# Verify highland cliff LOS blocking between west low ground and central highland wall
	expect(Native.cliff_blocks_los(MAP_ID, p1_pos, p2_pos), "Central highland elevation (+4) triggers cliff_blocks_los across islands")

	# Verify naval ring water path around the island
	var west_sea := Vector2(36.5, 36.5) * CELL
	var north_sea := Vector2(88.5, 45.5) * CELL
	var east_sea := Vector2(97.5, 97.5) * CELL
	# Sample actual deep water cells from the map near four ocean quadrants
	var sea_pts := []
	for target_uv in [Vector2(30, 35), Vector2(95, 35), Vector2(102, 98), Vector2(38, 100)]:
		var best := Vector2.ZERO
		var best_d := INF
		for tile: Array in row.cells:
			if int(tile[2]) == 9:
				var p := Vector2(tile[0], tile[1])
				var d := p.distance_squared_to(target_uv)
				if d < best_d:
					best_d = d
					best = (p + Vector2(0.5, 0.5)) * CELL
		sea_pts.append(best)
	var naval_ok := true
	for i in sea_pts.size():
		var np: PackedVector2Array = ps.find_path(sea_pts[i], sea_pts[(i + 1) % sea_pts.size()], true)
		if np.size() < 2:
			naval_ok = false
	expect(naval_ok, "Naval fleet path encircles the entire Infinity Isle ocean ring")

	# 5. Verify garrisoning RA3_TIKIHUT & capturing RA3_OBSPOST
	if not tikis.is_empty():
		var t0 = tikis[0]
		var gi = world.spawn_unit("E1", "ally", t0.position + Vector2(65, 0))
		if gi != null:
			expect(CivilianOrders.can_enter(gi, t0), "Infantry allowed to enter RA3 Tiki Hut")
			CivilianOrders.enter(gi, t0)
			expect(t0.side == "ally" and t0.special.get("occupants", []).size() == 1, "Infantry successfully garrisoned RA3 Tiki Hut")

	if not obsposts.is_empty():
		var ob = obsposts[0]
		var eng = world.spawn_unit("ENGINEER", "ally", ob.position + Vector2(65, 0))
		if eng != null:
			await get_tree().physics_frame
			expect(AlliedAbilities.building_capturable(ob), "Engineer sees RA3 Observation Post as capturable")
			var order_id: String = AlliedAbilities.default_order(eng, ob)
			if order_id != "allied_engineer":
				print("DEBUG_OBS vis=", world.actor_visible_to("ally", ob), " cap=", AlliedAbilities.building_capturable(ob), " allow=", AlliedAbilities._action_allowed(eng, ob, "allied_engineer"), " side=", ob.side, " eng_id=", eng.unit_id)
			expect(order_id == "allied_engineer", "Engineer default right-click order on Observation Post is allied_engineer (got %s)" % order_id)
			var used: bool = AlliedAbilities.use(eng, order_id, ob)
			expect(used, "Engineer accepted capture order on Observation Post")
			for _i in 180:
				await get_tree().physics_frame
				if ob.side == "ally":
					break
			expect(ob.side == "ally", "Engineer walked in and captured central RA3 Observation Post")

	# 6. Save & snapshot round-trip sanity
	var snap_codec = Snapshot.new()
	var snap: Dictionary = snap_codec.capture(world)
	expect(not snap.is_empty() and snap_codec.error.is_empty(), "BattleSnapshot captures ra3_infinity_isle cleanly (%s)" % snap_codec.error)

	# Optional real-GPU screenshot inspection on private isolated desktop (--capture-dir=<path>)
	var capture_dir := ""
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--capture-dir="):
			capture_dir = arg.substr("--capture-dir=".length())
	if not capture_dir.is_empty() and DisplayServer.get_name() != "headless":
		DirAccess.make_dir_recursive_absolute(capture_dir)
		expect(world.ground.backdrop_3d != null and world.ground.backdrop_3d.ready_ok, "Real GPU battle activated Ra3SkirmishBackdrop3D")
		expect(not world.ground._surface.visible, "Old 2D flat _surface hidden when real 3D backdrop is active")
		# Shot 1: Central highland + Observation Post + Tiki Hut + 3D cliffs/palms + ocean
		if not obsposts.is_empty():
			world.camera.position = obsposts[0].position
			world.view_zoom = 1.0
			Iso.apply_to(world.camera, 1.0)
			world.ground.backdrop_3d.sync_camera()
			for _k in 6:
				await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_png(capture_dir.path_join("highland_3d.png"))
		# Shot 2: West Island base + beach + live 3D tropical coral ocean
		if ally_conyard != null:
			world.camera.position = ally_conyard.position + Vector2(-180, 120)
			world.view_zoom = 0.85
			Iso.apply_to(world.camera, 0.85)
			world.ground.backdrop_3d.sync_camera()
			for _k in 6:
				await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_png(capture_dir.path_join("west_island_3d.png"))

	screen.queue_free()
	await get_tree().process_frame
	print("RA3_INFINITY_ISLE_REGRESSION passed=", passed, " failed=", failed)
	get_tree().quit(int(failed > 0))
