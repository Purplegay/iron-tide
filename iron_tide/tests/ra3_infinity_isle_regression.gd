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

var _new_miner: Unit
var passed := 0
var failed := 0

func expect(ok: bool, label: String) -> void:
	if ok:
		passed += 1
	else:
		failed += 1
		print("FAIL: ", label)

func _ready() -> void:
	# A Window queries the physical desktop pointer even after push_input.
	# Keep the actual battle and its HUD together in an input-owning viewport.
	if get_viewport() is Window and DisplayServer.get_name() != "headless" and Array(OS.get_cmdline_user_args()).any(func(arg): return arg.begins_with("--capture-dir=")):
		var vp := SubViewport.new()
		vp.size = Vector2i(get_viewport().get_visible_rect().size)
		vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
		add_child(vp)
		var runner = get_script().new()
		vp.add_child(runner)
		var center := InputEventMouseMotion.new()
		center.position = Vector2(vp.size) * 0.5
		vp.push_input(center, true)
		return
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
	expect(row.resources.size() >= 48, "Map has rear ore/gem tiles (%d)" % row.resources.size())
	expect(row.ore_rules.drills.size() == 6, "Map has 6 regenerative ore drills")

	# 1b. Verify real-time 3D RA3 map pack loads cleanly (heightmap, 36-slot atlas, ocean shader, 3D roads, 989 3D props)
	expect(Backdrop3D.has_3d_map(MAP_ID), "Real 3D RA3 map pack exists for ra3_infinity_isle")
	var b3d := Backdrop3D.new()
	add_child(b3d)
	var b3d_ok := b3d.setup(MAP_ID, Native.size_for(MAP_ID))
	expect(b3d_ok and b3d.ready_ok, "Ra3SkirmishBackdrop3D initialized cleanly")
	expect(b3d.vw == 590 and b3d.vh == 440, "3D terrain mesh grid is full native 590x440 (%dx%d)" % [b3d.vw, b3d.vh])
	expect(b3d.road_segment_count == 33, "3D spline roads loaded 33 segments (got %d)" % b3d.road_segment_count)
	expect(b3d.prop_instance_count >= 1750 and b3d.prop_mesh_groups >= 48, "3D MultiMesh props + grass tufts loaded (%d instances across %d groups)" % [b3d.prop_instance_count, b3d.prop_mesh_groups])
	expect(b3d.get_vis_height_at(0.0, 0.0) > 6.5, "Central highland 1:1 uncompressed RA3 relief > 6.5m (got %.2f)" % b3d.get_vis_height_at(0.0, 0.0))
	expect(b3d.get_vis_height_at(-240.0, -180.0) < -5.0, "Deep ocean 3D seabed < -5.0m (got %.2f)" % b3d.get_vis_height_at(-240.0, -180.0))
	expect(b3d.meta.get("atlas_slots", []).size() == 40, "All 40/40 authentic RA3 Uprising terrain textures exported (got %d)" % b3d.meta.get("atlas_slots", []).size())
	expect(AssetIO.resolve_texture_path("res://assets/ra3/skirmish_3d/ra3_infinity_isle/terrain_splat_extra.png") != "" and (FileAccess.file_exists("res://assets/ra3/skirmish_3d/ra3_infinity_isle/terrain_splat_extra.png") or FileAccess.file_exists("res://assets/ra3/skirmish_3d/ra3_infinity_isle/terrain_splat_extra.webp")), "3rd-layer EA extra_blends splat map exists")
	var road_nrm := Ra3World3DStage._resolve_asset("res://assets/ra3/skirmish_3d/ra3_infinity_isle/", "textures/road_yucatandirtroad01_nrm.png")
	expect(FileAccess.file_exists(AssetIO.resolve_texture_path(road_nrm, PackedStringArray(["res://assets/ra3/skirmish_3d/_shared/textures/"]))), "Authentic RA3 Uprising road normal map exists")
	var dec1 := Ra3World3DStage._resolve_asset("res://assets/ra3/skirmish_3d/ra3_infinity_isle/", "ea_decals/ex_scorch01.png")
	var dec2 := Ra3World3DStage._resolve_asset("res://assets/ra3/skirmish_3d/ra3_infinity_isle/", "ea_decals/decal_build_valid.png")
	expect(FileAccess.file_exists(AssetIO.resolve_texture_path(dec1)) and FileAccess.file_exists(AssetIO.resolve_texture_path(dec2)), "Authentic RA3 Uprising ground decals (EXScorch01 + DecalBuildValidSegment) exported")
	var preview_grass := b3d._root_3d.find_child("Prop_cc_grass07_*", false, false) as MultiMeshInstance3D
	expect(preview_grass != null and preview_grass.material_override is ShaderMaterial
		and preview_grass.material_override.shader == preload("res://shaders/ra3_foliage_wind_3d.gdshader")
		and preview_grass.material_override.get_shader_parameter("albedo_tex").get_image().get_mipmap_count() == 7, "Preview uses retail TreeSway and DDS mips")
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
	expect(res_nodes.size() >= 48, "Rear resource nodes spawned (%d)" % res_nodes.size())

	if "--mine-only" in OS.get_cmdline_user_args():
		await _verify_mines(world, screen)
		screen.queue_free()
		await get_tree().process_frame
		await _verify_opening_variant(MAP_ID, "RA3Soviet", 1)
		await _verify_opening_variant("ra3_fire_island", "RA3Soviet", 1)
		await _verify_opening_variant("yr_isleland", "Americans", 2)
		print("ISLE_MINES passed=", passed, " failed=", failed)
		get_tree().quit(int(failed > 0))
		return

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

	if "--compat-only" in OS.get_cmdline_user_args():
		await _verify_compatibility(world, ally_conyard.position)
		screen.queue_free()
		await get_tree().process_frame
		print("ISLE_COMPAT passed=", passed, " failed=", failed)
		get_tree().quit(int(failed > 0))
		return

	if DisplayServer.get_name() == "headless":
		_check_stage_models(world, ally_conyard.position)
		await _check_stage_interpolation(world, ally_conyard.position)

	# Optional real-GPU screenshot inspection on private isolated desktop (--capture-dir=<path>)
	var capture_dir := ""
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--capture-dir="):
			capture_dir = arg.substr("--capture-dir=".length())
	if not capture_dir.is_empty() and DisplayServer.get_name() != "headless":
		DirAccess.make_dir_recursive_absolute(capture_dir)
		var st = world.stage_3d
		expect(st != null and st.ready_ok, "Real GPU battle activated perspective Ra3World3DStage (Option B)")
		expect(st != null and st._camera_3d != null and st._camera_3d.projection == Camera3D.PROJECTION_PERSPECTIVE, "Ra3World3DStage camera is PROJECTION_PERSPECTIVE")
		expect(not world.visible, "Legacy flat 2D battle canvas hidden while unified 3D World3D renders")
		expect(world.ground.backdrop_3d == null, "Legacy orthographic Backdrop3D skipped when perspective stage is active")
		expect(st != null and st.native_3d_struct_count == 13, "All 13 map structures (4 Tiki + 1 Obs + 2 Oil + 6 OreNodes) live natively in World3D (got %d)" % (st.native_3d_struct_count if st != null else -1))
		expect(not tikis.is_empty() and tikis[0]._ra3_map_model == null, "No legacy offscreen SubViewport spawned on Tiki Hut")
		# Spawn 2 classic RA2 Grizzly tanks & 2 GIs near West Island base + stamp 2 authentic RA3 Uprising scorch decals!
		if ally_conyard != null:
			world.spawn_unit("MTNK", "ally", ally_conyard.position + Vector2(-120, 95))
			world.spawn_unit("MTNK", "ally", ally_conyard.position + Vector2(-50, 140))
			world.spawn_unit("E1", "ally", ally_conyard.position + Vector2(110, 85))
			world.spawn_unit("E1", "ally", ally_conyard.position + Vector2(140, 115))
			var Craters := preload("res://scripts/world/building_craters.gd")
			Craters.stamp(world, ally_conyard.position + Vector2(-210, -40), 0)
			Craters.stamp(world, ally_conyard.position + Vector2(160, -90), 1)
		for _f in 4:
			await RenderingServer.frame_post_draw
		expect(st != null and st.crater_decal_count >= 2, "Authentic RA3 Uprising 3D scorch decals spawned on terrain (got %d)" % (st.crater_decal_count if st != null else -1))
		# Verify 3D perspective raycast picking round-trip precision
		if st != null and not obsposts.is_empty():
			st.set_camera_pose(obsposts[0].position, 0.0, 56.0, 46.0)
			for _k in 4:
				await RenderingServer.frame_post_draw
			var obs_scr: Vector2 = st.world_2d_to_screen(obsposts[0].position, 0.0)
			var picked_w2: Vector2 = st.screen_to_world_2d(obs_scr)
			var err_px: float = picked_w2.distance_to(obsposts[0].position)
			expect(err_px < 120.0, "3D perspective raycast round-trip error < 120px (got %.1fpx)" % err_px)
			var frust: PackedVector2Array = st.camera_frustum_polygon_2d(world.camera_play_rect())
			var top_w: float = frust[0].distance_to(frust[1]) if frust.size() == 4 else 0.0
			var bot_w: float = frust[3].distance_to(frust[2]) if frust.size() == 4 else 0.0
			expect(frust.size() == 4 and top_w > bot_w * 1.15, "Minimap 3D camera frustum is a real perspective trapezoid (top=%.0f > bot=%.0f)" % [top_w, bot_w])
		if st != null and ally_conyard != null:
			await _verify_west_island(st, world, ally_conyard.position, capture_dir)
		# Shot 1: Default EA Uprising perspective view over Central Highland (7m cliffs + spinning radar + Tiki + Oil + Ocean.fx)
		if not OS.get_cmdline_user_args().has("--west-only") and st != null and not obsposts.is_empty():
			st.set_camera_pose(obsposts[0].position, 0.0, 44.0, 38.0)
			for _k in 8:
				await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_png(capture_dir.path_join("highland_persp_default.png"))
		# Shot 2: Free 360-deg rotated + low-angle vista (yaw=135 deg, pitch=26 deg) proving true 3D perspective, sky dome, cliff backsides & refracted sea!
		if not OS.get_cmdline_user_args().has("--west-only") and st != null and not obsposts.is_empty():
			st.set_camera_pose(obsposts[0].position, 135.0, 40.0, 26.0)
			for _k in 8:
				await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_png(capture_dir.path_join("highland_persp_rotated.png"))
		# Shot 3: West Island ally base + 2D RA2 units/turrets bridged into 3D + glowing 3D OreNodes + Ocean.fx seabed refraction
		if not OS.get_cmdline_user_args().has("--west-only") and st != null and ally_conyard != null:
			st.set_camera_pose(ally_conyard.position + Vector2(-70, 55), -20.0, 44.0, 38.0)
			for _k in 8:
				await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_png(capture_dir.path_join("west_island_persp.png"))

	screen.queue_free()
	await get_tree().process_frame
	print("RA3_INFINITY_ISLE_REGRESSION passed=", passed, " failed=", failed)
	get_tree().quit(int(failed > 0))

func _verify_west_island(st, world, west: Vector2, capture_dir: String) -> void:
	var hunter = world.spawn_unit("C4GDI_HUNTER", "ally", west + Vector2(-120, 180))
	var titan = world.spawn_unit("C4GDI_TITAN", "ally", west + Vector2(-35, 210))
	var mcv = world.spawn_unit("C4GDI_MCV", "ally", west + Vector2(-160, 210))
	var site := Vector2.INF
	for distance in [280.0, 360.0, 440.0]:
		for index in 16:
			var p: Vector2 = world.snap_build_pos(west + Vector2.LEFT.rotated(TAU * float(index) / 16.0) * distance)
			if world.construction_deploy_check(mcv, p).ok:
				site = p
				break
		if site.is_finite():
			break
	expect(site.is_finite(), "West island has a legal C&C4 crawler deployment site")
	if not site.is_finite():
		return
	mcv.position = site
	var before: Vector3 = st.world_2d_to_3d(site)
	expect(world.deploy_construction_vehicle(mcv), "Player deploy command starts mobile crawler animation")
	var crawler: Building
	var deadline := Time.get_ticks_msec() + 10000
	while not is_instance_valid(crawler) and Time.get_ticks_msec() < deadline:
		await get_tree().physics_frame
		for candidate in world.buildings:
			if is_instance_valid(candidate) and candidate.building_id == "C4GDI_CRAWLER" and candidate.global_position.distance_to(site) < 1.0:
				crawler = candidate
				break
	expect(is_instance_valid(crawler), "Crawler deploy completes through the normal simulation")
	if not is_instance_valid(crawler):
		return
	expect(before.is_equal_approx(st.world_2d_to_3d(crawler.position)), "Mobile and deployed ground anchors agree")
	var focus := west + Vector2(-70, 95)
	st.set_camera_pose(focus, 90.0, 44.0, 41.0)
	for frame in 3:
		await RenderingServer.frame_post_draw
	expect(is_equal_approx(st.cam_pitch_deg, 41.0), "Explicit west-island pitch survives updates")
	var mid := InputEventMouseButton.new()
	mid.button_index = MOUSE_BUTTON_MIDDLE
	mid.position = Vector2(400, 260)
	mid.pressed = true
	get_viewport().push_input(mid, true)
	mid.pressed = false
	get_viewport().push_input(mid, true)
	st._update_camera_transform(1.0)
	expect(is_zero_approx(st.cam_yaw) and is_equal_approx(st.cam_pitch_deg, 52.5), "Middle click resets orientation")
	mid.pressed = true
	get_viewport().push_input(mid, true)
	var drag := InputEventMouseMotion.new()
	drag.position = mid.position + Vector2(40, 10)
	get_viewport().push_input(drag, true)
	mid.pressed = false
	mid.position = drag.position
	get_viewport().push_input(mid, true)
	expect(absf(st.cam_goal_yaw) > 0.1, "Releasing a middle drag preserves orbit")
	st.set_camera_pose(focus, 0.0)
	for frame in 4:
		await RenderingServer.frame_post_draw
	if not is_instance_valid(crawler) or not st._building_proxies.has(crawler.get_instance_id()):
		expect(false, "West island C&C4 building present")
		return
	var building: Dictionary = st._building_proxies[crawler.get_instance_id()]
	if not building.has("native"):
		expect(false, "West island crawler uses world geometry")
		return
	_check_structures(st)
	for item in st._struct_nodes.values():
		if item.sid != "nu_obspost": continue
		st.set_camera_pose(st.xz_3d_to_world_2d(Vector2(item.node.position.x, item.node.position.z)), 0.0, 26.0, 40.0)
		for i in 3: await RenderingServer.frame_post_draw
		var mesh: MeshInstance3D = item.rigs[0].skeleton.get_child(0)
		var orig := mesh.material_override
		var diagnostic := ShaderMaterial.new()
		diagnostic.shader = Shader.new()
		diagnostic.shader.code = "shader_type spatial; render_mode unshaded,cull_disabled; varying float h;void vertex(){h=(MODEL_MATRIX*vec4(VERTEX,1.)).y;} void fragment(){ALBEDO=h<6.85?vec3(1.,0.,1.):(h<12.?vec3(0.,1.,1.):vec3(0.,1.,0.));}"
		mesh.material_override = diagnostic
		var old_mask: int = st._camera_3d.cull_mask
		var old_layer := mesh.layers
		mesh.layers = 1 << 16
		print("DIAG camera=",st._camera_3d.position," focus=",item.node.position," tower top=",st.world_3d_to_screen(item.node.position+Vector3.UP*17.36)," base=",st.world_3d_to_screen(item.node.position))
		for mask in [old_mask | mesh.layers,mesh.layers]:
			st._camera_3d.cull_mask = mask
			for frame in 3: await RenderingServer.frame_post_draw
			var img: Image = st._viewport.get_texture().get_image()
			var hist := [0,0,0]
			for y in range(0,img.get_height(),2):
				for x in range(0,img.get_width(),2):
					var c := img.get_pixel(x,y)
					if c.r>0.8 and c.b>0.8 and c.g<0.3: hist[0]+=1
					if c.r<0.3 and c.b>0.8 and c.g>0.8: hist[1]+=1
					if c.r<0.3 and c.b<0.3 and c.g>0.8: hist[2]+=1
			print("OBS_GPU ", mask, " ", hist)
			expect(hist[0] < 10 and hist[1] > 1000 and hist[2] > 1000, "GPU observation base and roof above terrain")
		st._camera_3d.cull_mask = old_mask
		mesh.layers = old_layer
		mesh.material_override = orig
	st.set_camera_pose(focus, 0.0)
	var initial: Transform3D = building.native.global_transform
	for unit in [hunter, titan]:
		var proxy: Dictionary = st._unit_proxies.get(unit.get_instance_id(), {})
		expect(proxy.has("native") and not proxy.quad.visible, unit.unit_id + " world mesh visible")
		if not proxy.has("native"):
			continue
		var mesh: MeshInstance3D
		for pair in proxy.parts:
			if pair[1] is MeshInstance3D and pair[1].skin != null and pair[1].visible:
				mesh = pair[1]
				break
		expect(mesh != null and mesh.get_node_or_null(mesh.skeleton) == unit._ra3_model.rig, unit.unit_id + " world mesh bound to live skeleton")
		if mesh != null:
			_measure_clearance(st, mesh, unit.unit_id, "flat")
			var origin: Vector2 = unit.position
			var best := INF
			var ramp := Vector2.INF
			for tile: Array in Native.data(MAP_ID).cells:
				if int(tile[6]) <= 0:
					continue
				var loc := (Vector2(tile[0], tile[1]) + Vector2(0.5, 0.5)) * CELL
				var xz: Vector2 = st.world_2d_to_3d_xz(loc)
				var n: Vector3 = st.get_normal_at(xz.x, xz.y)
				if n.y < 0.995 and n.y > 0.94 and loc.distance_squared_to(west) < best:
					best = loc.distance_squared_to(west)
					ramp = loc
			expect(ramp.is_finite(), "Reachable western ramp sample exists")
			if ramp.is_finite():
				unit.position = ramp
				st._update_unit_proxy(unit.get_instance_id(), unit)
				_measure_clearance(st, mesh, unit.unit_id, "ramp")
				unit.position = origin
				st._update_unit_proxy(unit.get_instance_id(), unit)
	for yaw in [90.0,180.0,270.0,0.0]:
		st.set_camera_pose(focus, yaw)
		await RenderingServer.frame_post_draw
		expect(initial.is_equal_approx(building.native.global_transform), "Crawler world transform fixed at yaw " + str(yaw))
	expect(st._water_cameras.size() == 2 and st._water_cameras[0].get_viewport().world_3d == st._viewport.world_3d, "Refraction and reflection sample the battle world")
	# A deployment can asynchronously focus the 2D battle camera. Freeze the tested
	# view during optical A/B readbacks while leaving the renderer and waves running.
	st.set_process(false)
	_verify_water_boundary(st)
	await _verify_retail_grade(st)
	await _verify_cast_shadow(st, west)
	var shore := Vector2.INF
	var distance_sq := INF
	for entry: Array in Native.data(MAP_ID).cells:
		var loc := (Vector2(entry[0], entry[1]) + Vector2(0.5, 0.5)) * CELL
		var xz: Vector2 = st.world_2d_to_3d_xz(loc)
		var h: float = st.get_height_at(xz.x, xz.y)
		if h < st.water_y_3d - 2.0 and h > st.water_y_3d - 4.0 and loc.distance_squared_to(west) < distance_sq:
			distance_sq = loc.distance_squared_to(west)
			shore = loc
	expect(shore.is_finite(), "West coast contains submerged sample")
	if shore.is_finite():
		await _verify_water_pixels(st, shore)
		st.set_camera_pose(shore.lerp(west, 0.5), 0.0, 62.0, 52.5)
		for i in 4:
			await RenderingServer.frame_post_draw
	if not OS.get_cmdline_user_args().has("--no-save-frame"):
		get_viewport().get_texture().get_image().save_png(capture_dir.path_join("west_cnc4.png"))
	if OS.get_cmdline_user_args().has("--water-timing"):
		await _water_timing(st)
	await _verify_camera_input(st, world, hunter, focus)
	st.set_process(true)

func _order_click(sp: Vector2, button: MouseButton, ctrl: bool, shift: bool, release_keys := true, cursor = null) -> void:
	for down in [true, false]:
		var event := InputEventMouseButton.new()
		event.position = sp
		event.global_position = sp
		event.button_index = button
		event.pressed = down
		event.ctrl_pressed = ctrl and (down or not release_keys)
		event.shift_pressed = shift and (down or not release_keys)
		get_viewport().push_input(event, true)
		if cursor != null:
			cursor.refresh(0.0)
			expect((cursor.state == "attack_move") == down, "Attack move cursor tracks right button down=" + str(down))

func _verify_order_modifiers(st, world, hunter, sp: Vector2) -> void:
	var first: Vector2 = hunter.move_target
	var next: Vector2 = st.world_2d_to_screen(hunter.position + Vector2(190, 55))
	_order_click(next, MOUSE_BUTTON_RIGHT, false, true)
	var routes := preload("res://scripts/world/movement_order_preview.gd").routes(world)
	expect(hunter.move_target == first and hunter.order_queue.size() == 1 and routes.size() == 1 and routes[0].points.size() == 3, "Shift-right appends a visible waypoint when Shift is released first")
	_order_click(sp, MOUSE_BUTTON_RIGHT, true, true, false)
	expect(hunter.order_queue.size() == 2 and hunter.order_queue[1] is Dictionary and hunter.order_queue[1].attack_move, "Ctrl-Shift-right queues attack move after waypoint")
	if hunter.order_queue.size() == 2:
		var accepted: Vector2 = hunter.order_queue[0]
		expect(accepted == routes[0].points[2] and not accepted.is_equal_approx(first), "Preview shows the distinct accepted waypoint")
		print("WEST_QUEUE requested=", st.screen_to_world_2d(next), " accepted=", hunter.order_queue)
		hunter._advance_queue()
		print("WEST_QUEUE active=",hunter.move_target," attack_move=",hunter.attack_move)
		expect(not hunter.attack_move and hunter.move_target == accepted and hunter.move_target.distance_to(st.screen_to_world_2d(next)) < CELL, "First waypoint executes as ordinary movement")
		hunter._advance_queue()
		expect(hunter.attack_move and hunter.order_queue.is_empty(), "Second waypoint executes as attack move")
	_order_click(sp, MOUSE_BUTTON_LEFT, true, false)
	expect(hunter.attack_target is ForceFirePoint and ForceFire.active(hunter, hunter.attack_target) and world.selected_units.has(hunter), "Ctrl-left force fires on ground and preserves selection")
	_order_click(sp, MOUSE_BUTTON_RIGHT, true, false, true, world.command_cursor)
	expect(hunter.attack_move and hunter.has_move_order and not hunter.special.has(ForceFire.KEY), "Ctrl-right replaces forced target even when Ctrl is released first")
	_order_click(sp, MOUSE_BUTTON_LEFT, true, true)
	expect(hunter.attack_move and hunter.order_queue.size() == 1 and hunter.order_queue[0] is Dictionary and hunter.order_queue[0].get("forced", false), "Ctrl-Shift-left queues force fire behind attack move")
	_order_click(sp, MOUSE_BUTTON_RIGHT, false, false)
	expect(not hunter.attack_move and hunter.has_move_order and hunter.order_queue.is_empty(), "Plain right click resets modifiers and queue")

func _verify_camera_input(st, world, hunter, focus: Vector2) -> void:
	var size := Vector2(st._viewport.size)
	var worst := Vector2.ZERO
	var count := 0
	var valid := true
	for yaw in range(0, 360, 45):
		for pose in [Vector2(20, 18), Vector2(44, 52.5), Vector2(120, 18), Vector2(120, 85)]:
			for direction in [Vector2.LEFT, Vector2.RIGHT, Vector2.UP, Vector2.DOWN, Vector2.ONE, -Vector2.ONE, Vector2(1,-1), Vector2(-1,1)]:
				st.set_camera_pose(st.xz_3d_to_world_2d(direction * 500.0), yaw, pose.x, pose.y)
				valid = valid and st.cam_pitch_deg >= 40.0 and st.cam_pitch_deg <= 72.0
				for pixel in [Vector2.ZERO, Vector2(size.x, 0), size, Vector2(0, size.y)]:
					var origin: Vector3 = st._camera_3d.project_ray_origin(pixel)
					var ray: Vector3 = st._camera_3d.project_ray_normal(pixel)
					if ray.y >= 0.0:
						valid = false
						continue
					var hit: Vector3 = origin + ray * ((st.water_y_3d - origin.y) / ray.y)
					worst = worst.max(Vector2(hit.x, hit.z).abs())
					count += 1
	print("West viewport rays ", count, " max |xz| ", worst)
	expect(valid and count == 1024 and worst.x < 288.2 and worst.y < 212.3, "All edge and diagonal corner rays stay inside standing water")
	st.set_camera_pose(focus, 45.0)
	var edge := InputEventMouseMotion.new()
	edge.position = Vector2(1, get_viewport().get_visible_rect().size.y * 0.5)
	get_viewport().push_input(edge, true)
	var start: Vector2 = st.cam_goal_xz
	st._process(0.05)
	var travel: Vector2 = st.cam_goal_xz - start
	expect(world.edge_panning and travel.x < 0 and travel.y > 0, "Left edge pans screen-left at 45 degrees")
	st.set_camera_pose(focus, 45.0)
	world.select_unit(hunter, false)
	world.edge_panning = false
	var target: Vector2 = hunter.position + Vector2(145, 55)
	var sp: Vector2 = st.world_2d_to_screen(target)
	var point: Vector2 = st.screen_to_world_2d(sp)
	expect(point.distance_to(target) < 2.0, "Rotated terrain pick matches move destination")
	var motion := InputEventMouseMotion.new()
	motion.position = sp
	motion.global_position = sp
	get_viewport().push_input(motion, true)
	world.command_cursor.refresh(0.0)
	var cursor = world.command_cursor
	print("West pointer ", sp, " actual ", get_viewport().get_mouse_position(), " state ", cursor.state, " active ", world.world_input_enabled(), " UI ", world._pointer_over_ui())
	var hunter_frame := preload("res://scripts/ui/cnc4_targeting.gd").sample("MoveTo", cursor.elapsed)
	expect(cursor.state == "move" and cursor.sprite.is_visible_in_tree() and cursor.cursor_era == "cnc4"
		and cursor.retail_key == "MoveTo" and not hunter_frame.is_empty() and cursor.sprite.texture == hunter_frame.texture
		and cursor.frame == hunter_frame.index, "Selected Hunter shows CNC4 MoveTo frame over terrain")
	for pressed in [true, false]:
		var click := InputEventMouseButton.new()
		click.button_index = MOUSE_BUTTON_RIGHT
		click.position = sp
		click.global_position = sp
		click.pressed = pressed
		get_viewport().push_input(click, true)
	print("West move ", hunter.has_move_order, " target ", hunter.move_target, " requested ", point)
	expect(hunter.has_move_order and hunter.move_target.distance_to(point) < CELL, "Right click orders Hunter to the pointed terrain")
	_verify_order_modifiers(st, world, hunter, sp)
	var shot := Projectile.new()
	shot.set_process(false)
	shot.set_physics_process(false)
	world.projectiles_root.add_child(shot)
	shot.global_position = point
	st._sync_projectiles()
	var visual: Dictionary = st.projectile_layer._nodes.get(shot.get_instance_id(), {})
	expect(not visual.is_empty() and visual.root.is_visible_in_tree() and visual.root.position.distance_to(st.world_2d_to_3d(point, true, 1.6)) < 0.02, "Live projectile projected at terrain height")
	shot.hide()
	st._sync_projectiles()
	expect(not st.projectile_layer._nodes.has(shot.get_instance_id()), "Hidden projectile not projected")
	shot.queue_free()
	Effects.spawn_beam(hunter.global_position, point, Color.CYAN, "laser", 2.0, 1.0, "", world.effects_root)
	var flash := Effects.Flash.new()
	flash.position = point
	flash.duration = 0.25
	world.effects_root.add_child(flash)
	st._overlay_2d.queue_redraw()
	await RenderingServer.frame_post_draw
	expect(st.feedback.rings > 0 and st.feedback.paths > 0, "Visible ground selection and actual movement path")
	expect(st.feedback.visuals >= 2, "Live beam and impact visible in perspective")
	st.set_camera_pose(focus, 0.0)
	st.set_process(true)
	for fx in world.effects_root.get_children():
		if fx == flash or fx is Effects.Beam: fx.queue_free()
	await get_tree().process_frame
	var opponent = world.spawn_unit("C4GDI_HUNTER", "enemy", hunter.position + Vector2(185, 15))
	var hp_before: float = opponent.hp
	hunter.attack_target = opponent
	hunter._fire_shot(opponent)
	var shot_seen := false
	var impact_seen := false
	for i in 90:
		await RenderingServer.frame_post_draw
		for pr in world.projectiles_root.get_children():
			if not (pr is Projectile) or not pr.splinters.has("cnc4_origin"): continue
			var record: Dictionary = st.projectile_layer._nodes.get(pr.get_instance_id(), {})
			if not record.is_empty() and record.root.is_visible_in_tree(): shot_seen = true
		if opponent.hp < hp_before and st.feedback.visuals > 0:
			impact_seen = true
			if shot_seen: break
	print("WEST_ATTACK projectile=", shot_seen, " impact=", impact_seen, " hp_delta=", hp_before - opponent.hp)
	expect(shot_seen and impact_seen, "CNC4 live shot renders projectile and hit response")
	await _verify_attack_move_contact(st, world, hunter, opponent)

func _verify_attack_move_contact(st, world, hunter, opponent) -> void:
	world.select_unit(hunter, false)
	var target_sp: Vector2 = st.world_2d_to_screen(opponent.position, 1.4)
	_order_click(target_sp, MOUSE_BUTTON_LEFT, true, false, false)
	expect(hunter.attack_target == opponent and ForceFire.active(hunter, opponent), "Ctrl-left picks visible enemy under perspective cursor")
	var goal_sp: Vector2 = st.world_2d_to_screen(hunter.position + Vector2(145,55))
	_order_click(goal_sp, MOUSE_BUTTON_RIGHT, true, false, false)
	var goal: Vector2 = hunter.move_target
	var contact := false
	var before: float = opponent.hp
	for tick in 150:
		await get_tree().physics_frame
		if not is_instance_valid(opponent) or opponent._dead: break
		if hunter.attack_target == opponent and hunter.attack_move and not hunter.attack_ordered:
			contact = true
			if opponent.hp < before: break
	expect(contact and (not is_instance_valid(opponent) or opponent.hp < before), "Ctrl-right acquires a live enemy and combat causes damage")
	var distance: float = hunter.position.distance_to(goal)
	if is_instance_valid(opponent) and not opponent._dead: opponent._die()
	for tick in 120:
		await get_tree().physics_frame
		if hunter.position.distance_to(goal) < distance - 10.0: break
	print("WEST_RESUME distance=",distance," now=",hunter.position.distance_to(goal)," goal=",goal," current=",hunter.move_target)
	expect(hunter.position.distance_to(goal) < distance - 10.0 and hunter.move_target.is_equal_approx(goal), "Attack move resumes toward the original destination after contact ends")

func _water_timing(st) -> void:
	for vp in [st._viewport, st._water_cameras[0].get_viewport(), st._water_cameras[1].get_viewport()]:
		RenderingServer.viewport_set_measure_render_time(vp.get_viewport_rid(), true)
	for mode in [SubViewport.UPDATE_DISABLED, SubViewport.UPDATE_ALWAYS]:
		for cam in st._water_cameras:
			cam.get_viewport().render_target_update_mode = mode
		var times := PackedFloat64Array()
		var prev := Time.get_ticks_usec()
		for i in 48:
			await RenderingServer.frame_post_draw
			var now := Time.get_ticks_usec()
			if i >= 12:
				times.append(float(now - prev) * 0.001)
			prev = now
		times.sort()
		print("WEST_TIMING water_updates=", mode == SubViewport.UPDATE_ALWAYS, " median_ms=", times[18], " p95_ms=", times[34])
	for vp in [st._viewport, st._water_cameras[0].get_viewport(), st._water_cameras[1].get_viewport()]:
		print("WEST_VIEW_GPU_MS ", RenderingServer.viewport_get_measured_render_time_gpu(vp.get_viewport_rid()))

func _verify_water_boundary(st) -> void:
	var arrays: Array = st._ocean_mesh.mesh.surface_get_arrays(0)
	var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var uv: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV]
	var corners := [Vector2(-288.4,-213.4), Vector2(288.2,-212.9), Vector2(289.2,215.8), Vector2(-288.9,212.3)]
	var max_error := 0.0
	for i in points.size():
		var pos := Vector2(points[i].x, points[i].z)
		var projected := (uv[i] - Vector2(0.5,0.5)) * Vector2(589,439)
		max_error = maxf(max_error, pos.distance_to(projected))
		for j in range(corners.size()-1,-1,-1):
			if pos.distance_to(corners[j]) < 0.001:
				corners.remove_at(j)
	print("WEST_WATER_GRID vertices=", points.size(), " missing_corners=", corners.size(), " uv_error=", max_error)
	expect(corners.is_empty(), "All four original west map water boundaries are mesh vertices")
	expect(max_error < 0.001, "Depth and fog UVs remain registered to terrain across the water mesh")

func _verify_retail_grade(st) -> void:
	var mat := st._vp_container.material as ShaderMaterial
	if mat == null:
		expect(false, "Retail color grading bound to the battle viewport")
		return
	expect(is_equal_approx(float(mat.get_shader_parameter("blend_factor")), 0.272), "Retail lookup blend = 0.272")
	var colors := [Color8(44,84,179), Color8(187,163,108), Color8(60,187,100)]
	# Independent texels read from the retail BGRX DDS (R,G,B axis centers).
	var mapped := [Color8(0,64,220), Color8(244,184,50), Color8(0,245,76)]
	var patches: Array[ColorRect] = []
	for i in colors.size():
		var patch := ColorRect.new()
		patch.mouse_filter = Control.MOUSE_FILTER_IGNORE
		patch.color = colors[i]
		patch.size = Vector2(44,44)
		patch.position = Vector2(st._viewport.size) * 0.34 + Vector2(i * 60, 0)
		st._viewport.add_child(patch)
		patches.append(patch)
	for frame in 4:
		await get_tree().process_frame
		await RenderingServer.frame_post_draw
	var bloom: float = mat.get_shader_parameter("bloom_intensity")
	expect(is_equal_approx(bloom,0.22), "Infinite Isle retail bloom intensity")
	var composite := get_viewport().get_texture().get_image()
	mat.set_shader_parameter("bloom_intensity",0.0)
	for frame in 3: await RenderingServer.frame_post_draw
	var output := get_viewport().get_texture().get_image()
	mat.set_shader_parameter("bloom_intensity",bloom)
	var scale_to_pixel := Vector2(output.get_size()) / get_viewport().get_visible_rect().size
	for i in colors.size():
		var uv := (patches[i].position + patches[i].size * 0.5) / Vector2(st._viewport.size)
		var pos: Vector2 = st._vp_container.get_global_transform_with_canvas() * (uv * st._vp_container.size)
		var actual := output.get_pixelv(Vector2i(pos * scale_to_pixel))
		var with_bloom := composite.get_pixelv(Vector2i(pos * scale_to_pixel))
		expect(with_bloom.get_luminance() > actual.get_luminance(), "Bloom lifts patch "+str(i))
		var expected: Color = colors[i].lerp(mapped[i], 0.272)
		var error := Vector3(actual.r-expected.r, actual.g-expected.g, actual.b-expected.b).abs()
		print("WEST_GRADE patch=", i, " actual=", actual, " expected=", expected)
		expect(error[error.max_axis_index()] < 3.0 / 255.0, "Final viewport matches retail LUT sample " + str(i))
		patches[i].queue_free()

func _verify_cast_shadow(st, west: Vector2) -> void:
	var target: Vector3 = st.world_2d_to_3d(west)
	target.x -= 9.0
	target.y = st.get_height_at(target.x, target.z)
	var sun: Vector3 = st._sun_direction
	# Isolate the production terrain and light from moving units and props.
	var terrain: MeshInstance3D = st._root_3d.get_node("Ra3Terrain3D")
	var sunlight: DirectionalLight3D = st._root_3d.get_node("TropicalSun")
	var hidden: Array[Node3D] = []
	for child in st._root_3d.get_children():
		if child is Node3D and child.visible and child != terrain and child != sunlight and not child is Camera3D:
			hidden.append(child)
			child.hide()
	var focus: Vector2 = st.xz_3d_to_world_2d(Vector2(target.x, target.z))
	st.set_camera_pose(focus, 0.0, 44.0, 52.5)
	var caster := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = Vector3(5.0, 5.0, 5.0)
	caster.mesh = box
	caster.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	caster.position = target + sun * (4.0 / sun.y)
	st._root_3d.add_child(caster)
	var light_values := PackedFloat32Array()
	for enabled in [false, true, false]:
		caster.visible = enabled
		for frame in 6:
			await get_tree().process_frame
			await RenderingServer.frame_post_draw
		var point := Vector2i(st._camera_3d.unproject_position(target))
		var img: Image = st._viewport.get_texture().get_image()
		if not Rect2i(Vector2i(4,4), img.get_size()-Vector2i(8,8)).has_point(point):
			expect(false, "Shadow receiver is outside the locked validation camera")
			break
		var value := 0.0
		for y in range(-4,5):
			for x in range(-4,5):
				value += img.get_pixelv(point + Vector2i(x,y)).get_luminance()
		light_values.append(value / 81.0)
	for child in hidden:
		child.show()
	if light_values.size() == 3:
		print("WEST_CAST before=", light_values[0], " caster=", light_values[1], " after=", light_values[2])
		expect(minf(light_values[0], light_values[2]) > light_values[1] + 0.01, "Geometry casts a measurable shadow on west terrain")
	caster.queue_free()

func _check_structures(st) -> void:
	var checked := 0
	for rec in st._struct_nodes.values():
		var low := INF
		var high := -INF
		var buried := 0
		var total := 0
		for mesh in rec.rigs[0].skeleton.get_children():
			if not mesh is MeshInstance3D or mesh.material_override is StandardMaterial3D: continue
			var baked: ArrayMesh = mesh.bake_mesh_from_current_skeleton_pose()
			for vertex in baked.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]:
				var p: Vector3 = mesh.global_transform * vertex
				var gap: float = p.y - st.get_height_at(p.x, p.z)
				low = minf(low, gap)
				high = maxf(high, gap)
				if gap < -0.1: buried += 1
				total += 1
		print("NATIVE_FOOT ", rec.sid, " pos=", rec.node.position, " gap=", Vector2(low,high), " buried=", buried, "/",total)
		expect(total > 0 and low >= -0.10 and low < 0.25, "Structure body contacts terrain " + rec.sid)
		checked += 1
	expect(checked == 13, "Check all land structure bodies")

func _measure_clearance(st, mesh: MeshInstance3D, kind: String, site: String) -> void:
	var baked := mesh.bake_mesh_from_current_skeleton_pose()
	if baked == null:
		expect(false, "Cannot bake live skin")
		return
	var lowest := INF
	for v in baked.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]:
		var wp: Vector3 = mesh.global_transform * v
		lowest = minf(lowest, wp.y - st.get_height_at(wp.x, wp.z))
	print("WEST_FOOT ", kind, " site=", site, " clearance=", lowest)
	expect(lowest > -0.08 and lowest < 0.25, kind + " skinned foot clearance on " + site + ": " + str(lowest))

func _verify_water_pixels(st, shore: Vector2) -> void:
	st.set_camera_pose(shore, 0.0, 40.0, 52.5)
	var pos: Vector3 = st.world_2d_to_3d(shore)
	var marker := MeshInstance3D.new()
	var sphere := SphereMesh.new()
	sphere.radius = 1.4
	sphere.height = 2.8
	marker.mesh = sphere
	var color := StandardMaterial3D.new()
	color.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	color.albedo_color = Color(1, 0, 1)
	marker.material_override = color
	marker.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	st._root_3d.add_child(marker)
	for i in 2:
		var cam: Camera3D = st._water_cameras[i]
		marker.scale = Vector3(2.5, 0.35, 2.5)
		marker.position = Vector3(pos.x, st.water_y_3d + (5.0 if i == 1 else -0.8), pos.z)
		for frame in 6:
			await RenderingServer.frame_post_draw
		var img := cam.get_viewport().get_texture().get_image()
		var uv := Vector2i(cam.unproject_position(marker.position))
		var pixel := img.get_pixelv(uv.clamp(Vector2i.ZERO, img.get_size() - Vector2i.ONE))
		if pixel.r <= pixel.g + 0.35 or pixel.b <= pixel.g + 0.35:
			var colored := Rect2i()
			var found := false
			for y in range(0, img.get_height(), 2):
				for x in range(0, img.get_width(), 2):
					var candidate := img.get_pixel(x, y)
					if candidate.r > 0.95 and candidate.b > 0.95 and candidate.g < 0.05:
						colored = colored.expand(Vector2i(x, y)) if found else Rect2i(x,y,1,1)
						found = true
			print("WEST_WATER mismatch expected=", uv, " bounds=", colored, " camera=", cam.position, " sample=", marker.position)
		print("WEST_WATER pass=", i, " marker=", pixel)
		expect(pixel.r > pixel.g + 0.35 and pixel.b > pixel.g + 0.35, "Water pass sees actual geometry " + str(i))
		var marker_uv := Vector2(uv) / Vector2(img.get_size())
		if i == 1:
			marker_uv.y = 1.0 - marker_uv.y
		var meter := Vector2i(marker_uv * Vector2(st._viewport.size))
		var signals := PackedFloat32Array()
		var flipped := PackedFloat32Array()
		for show_marker in [true, false]:
			marker.visible = show_marker
			for frame in 4:
				await RenderingServer.frame_post_draw
			var mixed: Image = st._viewport.get_texture().get_image()
			var strongest := -2.0
			for y in range(-12, 13, 2):
				for x in range(-12, 13, 2):
					var sample := mixed.get_pixelv((meter + Vector2i(x,y)).clamp(Vector2i.ZERO, mixed.get_size()-Vector2i.ONE))
					strongest = maxf(strongest, minf(sample.r,sample.b) - sample.g)
			signals.append(strongest)
			var inverted := Vector2i(meter.x, mixed.get_height() - 1 - meter.y)
			var alt := mixed.get_pixelv(inverted.clamp(Vector2i.ZERO, mixed.get_size()-Vector2i.ONE))
			flipped.append(minf(alt.r,alt.b) - alt.g)
		marker.show()
		print("WEST_WATER_COMPOSITE pass=", i, " signal_on=", signals[0], " signal_off=", signals[1], " inverse=", flipped, " meter=", meter, " size=", st._viewport.size)
		expect(signals[0] > signals[1] + 0.01, "Final ocean pixels respond to scene geometry in pass " + str(i))
	marker.queue_free()

func _verify_compatibility(world, site: Vector2) -> void:
	var st: Ra3World3DStage = world.stage_3d
	var gi: Unit = world.spawn_unit("E1", "ally", site + Vector2(110, 85))
	var tank: Unit = world.spawn_unit("MTNK", "ally", site + Vector2(225, 125))
	var future: Unit = world.spawn_unit("R3FUTURE", "ally", site + Vector2(200, 290))
	var hero := HeroVehicle3DModel.attach(tank, "mtnk")
	st.set_camera_pose(site, 0, 65, 45)
	for i in 4:
		await RenderingServer.frame_post_draw
	expect(hero != null and future._ra3_model != null, "Both original models loaded")
	st._sync_ore_piles(0.0)
	expect(st._ore_piles.size() == 54, "54 GPU ore piles")
	await _check_retail_ore(st, world)
	await _check_ore_mechanism(st, world)
	var field: Array = Native.data(MAP_ID).ore_rules.rear_fields[0]
	var node = world.native_movement_ore[field[0]]
	var pile: MultiMeshInstance3D = st._ore_piles[field[0]]
	var amount: float = node.amount
	node.extract(amount)
	st._sync_ore_piles(0.0)
	expect(not pile.visible and pile.multimesh.visible_instance_count == 0, "Empty pile hidden")
	node.amount = amount
	node.depleted = false
	st._sync_ore_piles(0.0)
	expect(pile.visible and pile.multimesh.visible_instance_count == int(amount) * 3, "Pile restored")
	st.set_camera_pose(node.position, 0, 55, 48)
	for i in 12: await RenderingServer.frame_post_draw
	for cell in field:
		var resource = world.native_movement_ore[cell]
		var pixel := st.world_2d_to_screen(resource.position, 0.6)
		var picked = world._pick_node_at(st.screen_to_world_2d(pixel), "resource_nodes")
		expect(picked == resource, "Projected ore click " + str(cell))
	if not OS.get_environment("IRON_OUT").is_empty():
		get_viewport().get_texture().get_image().save_png(OS.get_environment("IRON_OUT").path_join("ore.png"))
	var chosen := false
	for plant in st._plants:
		if plant.count != 0 or plant.margin_sq < 100.0:
			continue
		chosen = true
		var a := Building.new()
		var b := Building.new()
		a.position = plant.point
		b.position = plant.point
		st._cover_plants(a)
		st._cover_plants(b)
		st._restore_plants(a.get_instance_id())
		expect(plant.count == 1, "Second foundation retains cover")
		for mesh: MultiMesh in plant.parts:
			expect(mesh.get_instance_transform(plant.slot).basis.x.is_zero_approx(), "Plant hidden")
		st._restore_plants(b.get_instance_id())
		for mesh: MultiMesh in plant.parts:
			expect(mesh.get_instance_transform(plant.slot).is_equal_approx(plant.pose), "Plant restored")
		a.free()
		b.free()
		break
	expect(chosen, "Tree sample")
	var vehicle: Dictionary = st._unit_proxies[future.get_instance_id()]
	var only_world_meshes := true
	for pair in vehicle.vehicle_parts:
		if pair[0] is MeshInstance3D and (pair[0].layers & 1) == 0:
			only_world_meshes = false
	expect(only_world_meshes, "Exclude white shadow capture meshes from stage")
	var truck: Unit = world.spawn_unit("CMIN", "ally", site + Vector2(325, 110))
	st._sync_entities(0.0)
	var initial := {}
	for yaw in [0, 90, 180, 270]:
		st.set_camera_pose(site, yaw, 65 if yaw < 180 else 95, 35 if yaw < 180 else 55)
		for actor: Unit in [tank, future]:
			st._update_unit_proxy(actor.get_instance_id(), actor)
			var rec: Dictionary = st._unit_proxies[actor.get_instance_id()]
			expect(rec.has("vehicle") and not rec.quad.visible, "Native model " + actor.unit_id)
			if rec.has("vehicle"):
				expect(not rec.vehicle.find_children("*", "MeshInstance3D", true, false).is_empty(), "World meshes")
				if yaw == 0:
					initial[actor] = rec.vehicle.global_transform
				expect(rec.vehicle.global_transform.is_equal_approx(initial[actor]), "World pose independent of camera")
		var gi_rec: Dictionary = st._unit_proxies[gi.get_instance_id()]
		var up := st._camera_3d.global_basis.y
		var gi_bounds := st._proxy_billboard_rect(gi_rec, false)
		var gi_vis := st._sprite_visible_screen_rect(gi_bounds, gi._ra2, int(gi_rec.get("body_frame", 0)))
		var body_center := gi_vis.get_center()
		var radius := Vector2(10, 10)
		st._finish_box_select(body_center + radius, body_center - radius, false)
		expect(gi in world.selected_units, "Reverse GI body box " + str(yaw))
		var foot_screen := st.world_2d_to_screen(gi.global_position, 0.0)
		expect(absf(gi_vis.end.y - foot_screen.y) <= 12.0, "GI feet anchored near ground ring " + str(yaw) + " (dy=" + str(snappedf(gi_vis.end.y - foot_screen.y, 0.1)) + ")")
		expect(st.pick_actor_at_screen(body_center, true, false) == gi, "GI body screen pick " + str(yaw))
		var far_below := foot_screen + Vector2(0.0, 28.0)
		expect(st.pick_actor_at_screen(far_below, false, false) != gi, "Empty ground far below GI does not trigger pick " + str(yaw))
		var tank_center := st.world_3d_to_screen(st._unit_proxies[tank.get_instance_id()].root.global_position + up * 0.9)
		st._finish_box_select(tank_center - radius, tank_center + radius, true)
		expect(gi in world.selected_units and tank in world.selected_units, "Shift adds native tank " + str(yaw))
		var truck_center := st.world_3d_to_screen(st._unit_proxies[truck.get_instance_id()].root.global_position + up * 0.9)
		st._finish_box_select(truck_center - radius, truck_center + radius, false)
		expect(truck in world.selected_units, "Miner only " + str(yaw))
		var both := Rect2(body_center, Vector2.ZERO).expand(truck_center).grow(12)
		st._finish_box_select(both.position, both.end, false)
		expect(gi in world.selected_units and truck not in world.selected_units, "Mixed box excludes miner " + str(yaw))
		var origin := st.world_2d_to_3d(gi.global_position)
		for axis in [Vector3.RIGHT, Vector3.FORWARD, Vector3.LEFT, Vector3.BACK]:
			var heading := Vector2(axis.x, axis.z).angle() + Iso.ANGLE
			var dir := st._camera_3d.unproject_position(origin + axis) - st._camera_3d.unproject_position(origin)
			var index := st._projected_facing(origin, heading, gi._ra2, 8)
			var az := PI * 0.25 - index * TAU / 8
			expect(dir.normalized().dot(Vector2(sin(az), -0.5 * cos(az)).normalized()) > 0.87, "GI projected direction")
	gi.special.prone_left = 1.0
	gi.special.prone_transition = 0.0
	gi._fire_anim_time = -1.0
	gi.velocity = Vector2.ZERO
	expect(gi.resolve_sprite_frame(2) == RA2Art.seq_frame(gi._seq, "Prone", 2, 0), "GI prone")
	gi._fire_anim_time = 0.0
	expect(gi.resolve_sprite_frame(2) == RA2Art.seq_frame(gi._seq, "FireProne", 2, 0), "GI prone fire")
	st.set_camera_pose(site + Vector2(160, 160), 25, 50, 40)
	gi.hull_angle = 0.0
	gi.turret_angle = PI
	st._update_unit_proxy(gi.get_instance_id(), gi)
	var proxy: Dictionary = st._unit_proxies[gi.get_instance_id()]
	var direction := st._projected_facing(proxy.root.position, PI, gi._ra2, gi._ra2_facings)
	var firing := RA2Art.seq_frame(gi._seq, "FireProne", direction, 0)
	var rect := RA2Art.src_rect(gi._ra2, firing)
	var tex: Texture2D = proxy.mat.get_shader_parameter("sprite_tex")
	var factor := float(gi._ra2.get("detail_scale", 2.0 if gi._ra2.get("detail_tex") != null else 1.0))
	var uv: Vector4 = proxy.mat.get_shader_parameter("region_uv")
	expect(Vector2(uv.x, uv.y).is_equal_approx(rect.position * factor / tex.get_size()), "GI rendered prone attack follows aim")
	var bounds := st._proxy_billboard_rect(proxy, false)
	var corner := bounds.position
	expect(not st._sprite_in_box(proxy, gi, Rect2(corner, Vector2(2, 2))), "Transparent sprite corner ignored")
	expect(st._sprite_in_box(proxy, gi, bounds), "Prone sprite selectable")
	var enemy_ggi: Unit = world.spawn_unit("GGI", "enemy", site + Vector2(215, 220))
	st._sync_entities(0.0)
	var ggi_rec: Dictionary = st._unit_proxies[enemy_ggi.get_instance_id()]
	var ggi_bounds := st._proxy_billboard_rect(ggi_rec, false)
	var ggi_vis := st._sprite_visible_screen_rect(ggi_bounds, enemy_ggi._ra2, int(ggi_rec.get("body_frame", 0)))
	var ggi_foot := st.world_2d_to_screen(enemy_ggi.global_position, 0.0)
	expect(absf(ggi_vis.end.y - ggi_foot.y) <= 12.0, "Enemy GGI feet anchored on ground ring (dy=" + str(snappedf(ggi_vis.end.y - ggi_foot.y, 0.1)) + ")")
	var ggi_body_w2 := st.screen_to_world_2d(ggi_vis.get_center())
	expect(world._pick_at(ggi_body_w2, false) == enemy_ggi, "Hover/pick on enemy GGI body hits GGI")
	expect(world._pick_enemy_at(ggi_body_w2) == enemy_ggi, "Attack pick on enemy GGI body hits GGI")
	var ggi_below_w2 := st.screen_to_world_2d(ggi_foot + Vector2(0.0, 28.0))
	expect(world._pick_at(ggi_below_w2, false) != enemy_ggi, "Hover far below enemy GGI ground ring misses GGI")
	var OutlineRef = preload("res://scripts/ui/unit_selection_outline.gd")
	world.attack_target_outlines.refresh(world)
	st._sync_entities(0.0)
	expect(proxy.mat.next_pass != null and proxy.mat.next_pass.get_shader_parameter("outline_color") == OutlineRef.OWN_COLOR, "3D stage ally 2D infantry has yellow outline")
	var tank_rec: Dictionary = st._unit_proxies[tank.get_instance_id()]
	expect(tank_rec.get("outline_color", Color.TRANSPARENT) == OutlineRef.OWN_COLOR, "3D stage ally 3D vehicle has yellow outline")
	expect(ggi_rec.mat.next_pass == null, "Unengaged enemy GGI has no outline")
	gi.attack_target = enemy_ggi
	world.attack_target_outlines.refresh(world)
	st._sync_entities(0.0)
	expect(ggi_rec.mat.next_pass != null and ggi_rec.mat.next_pass.get_shader_parameter("outline_color") == OutlineRef.ATTACK_COLOR, "Targeted enemy GGI has red attack outline")
	gi.attack_target = null
	enemy_ggi.queue_free()
	await RenderingServer.frame_post_draw
	if not OS.get_environment("IRON_OUT").is_empty():
		get_viewport().get_texture().get_image().save_png(OS.get_environment("IRON_OUT").path_join("compat.png"))
	await RenderingServer.frame_post_draw

# Headless launch skips renderers. Build the actual model and exercise the stage against a known ramp.
func _check_stage_models(world, center: Vector2) -> void:
	var stage := preload("res://scripts/world/ra3_world_3d_stage.gd").new()
	add_child(stage)
	stage.set_process(false)
	stage.battle = world
	stage._root_3d = Node3D.new()
	stage.add_child(stage._root_3d)
	stage.vw = 2
	stage.vh = 2
	stage.span_x_3d = 100.0
	stage.span_z_3d = 100.0
	stage.heights = PackedFloat32Array([0, 10, 0, 10])
	stage.map_center_2d = center
	stage._sun_direction = Vector3(1, 2, 3).normalized()
	for id in ["R3FUTURE", "R3MIRAGE", "R3APOC", "R3HARBINGER", "C4GDI_HUNTER"]:
		var u: Unit = world.spawn_unit(id, "ally", center + Vector2(90, 0))
		var model: Ra3UnitModel = Ra3UnitModel.new() if id == "R3MIRAGE" else load("res://scripts/units/ra3_expansion_model.gd").new()
		model.actor = u
		u.add_child(model)
		model._build()
		u._ra3_model = model
		var key := u.get_instance_id()
		stage._spawn_unit_proxy(key, u)
		stage._update_unit_proxy(key, u)
		var rec: Dictionary = stage._unit_proxies[key]
		var cnc: bool = id == "C4GDI_HUNTER"
		var body: Node3D = rec.native if cnc else rec.vehicle
		expect(not rec.quad.visible and not rec.tur_quad.visible, id + " native geometry only")
		var bound := false
		var lit := false
		for pair in (rec.parts if cnc else rec.vehicle_parts):
			if pair[1] is MeshInstance3D and pair[1].skin != null:
				bound = bound or pair[1].get_node(pair[1].skeleton) == model.cosmetic_skeleton()
				var mat := pair[1].material_override as ShaderMaterial
				if mat != null and mat.shader == Ra3UnitModel.OBJECT_SHADER:
					lit = mat.get_shader_parameter("stage_sun") == stage._sun_direction
		expect(bound, id + " live skeleton")
		if id in ["R3MIRAGE", "R3APOC"]:
			expect(lit, id + " map sunlight")
		if u.is_air:
			expect(is_equal_approx(rec.root.position.y, stage.world_2d_to_3d(u.global_position).y + maxf(0, u._visual_lift() / stage.world_px_per_3d)), id + " lift")
		else:
			expect(body.transform.basis.y.normalized().is_equal_approx(Vector3(-0.1, 1, 0).normalized()), id + " ramp normal")
		var before := body.transform
		u.hull_angle += 0.6
		stage._update_unit_proxy(key, u)
		expect(body == (rec.native if cnc else rec.vehicle) and not before.is_equal_approx(body.transform), id + " turn without rebuild")
		print("STAGE_MODEL ", id, " bound=", bound, " lit=", lit)
		u.queue_free()
	# Deep-water elevation check: seabed is far below water_y_3d; aircraft, elevated and
	# amphibious units must reference water_y_3d rather than diving to the seabed.
	var test_cam := Camera3D.new()
	stage._root_3d.add_child(test_cam)
	test_cam.look_at_from_position(Vector3(0.0, 44.0, 34.0), Vector3.ZERO, Vector3.UP)
	stage._camera_3d = test_cam
	stage.water_y_3d = -1.0
	stage.heights = PackedFloat32Array([-16.0, -10.0, -16.0, -10.0])
	for id in ["C4GDI_ORCA", "C4GDI_KODIAK", "R3HARBINGER", "ORCA", "R3S_BEAR"]:
		var u: Unit = world.spawn_unit(id, "ally", center)
		if u.data.has("cnc4_model") or id == "R3HARBINGER":
			var model = load("res://scripts/units/ra3_expansion_model.gd").new()
			model.actor = u
			u.add_child(model)
			model._build()
			u._ra3_model = model
		var key := u.get_instance_id()
		stage._spawn_unit_proxy(key, u)
		stage._update_unit_proxy(key, u)
		var rec: Dictionary = stage._unit_proxies[key]
		if u.is_air:
			# RA2 普通战机在舞台上直接持有网格，不会设置英雄或原生模型字段。
			if id == "ORCA":
				expect(rec.has("ordinary") and not rec.quad.visible, "ORCA uses ordinary 3D geometry over water")
			var modeled := u._ra3_model != null or rec.has("ordinary")
			var expected_y := stage.water_y_3d + (maxf(0.0, u._visual_lift() / stage.world_px_per_3d) if modeled else 7.0)
			expect(is_equal_approx(rec.root.position.y, expected_y) and rec.root.position.y > stage.water_y_3d + 1.0, id + " stays above water surface over deep seabed")
		else:
			expect(is_equal_approx(rec.root.position.y, stage.water_y_3d), id + " amphibious floats at water_y_3d over deep seabed")
			if rec.has("native"):
				expect(rec.native.transform.basis.y.normalized().is_equal_approx(Vector3.UP), id + " amphibious stays level on water")
		stage._unit_proxies.erase(key)
		rec.root.free()
		u.queue_free()
	var jumper: Unit = world.spawn_unit("C4GDI_HUNTER", "ally", center)
	var jmodel = load("res://scripts/units/ra3_expansion_model.gd").new()
	jmodel.actor = jumper
	jumper.add_child(jmodel)
	jmodel._build()
	jumper._ra3_model = jmodel
	jumper.special["t1_jump"] = {"from": center, "to": center + Vector2(100, 0), "time": 0.9, "flight": 0.8}
	var jkey := jumper.get_instance_id()
	stage._spawn_unit_proxy(jkey, jumper)
	stage._update_unit_proxy(jkey, jumper)
	var jrec: Dictionary = stage._unit_proxies[jkey]
	expect(jrec.root.position.y > stage.water_y_3d + 1.0, "elevated jumping unit stays above water surface")
	stage._unit_proxies.erase(jkey)
	jrec.root.free()
	jumper.queue_free()
	stage.free()

class _FixedFractionPose extends "res://scripts/units/unit_motion_pose.gd":
	var forced_fraction := 0.5
	func fraction(_unit: Unit) -> float:
		return forced_fraction

func _check_stage_interpolation(world, center: Vector2) -> void:
	const Preview := preload("res://scripts/world/movement_order_preview.gd")
	var stage: Ra3World3DStage = preload("res://scripts/world/ra3_world_3d_stage.gd").new()
	add_child(stage)
	stage.set_process(false)
	stage.battle = world
	stage.map_center_2d = center
	stage.world_px_per_3d = 11.0
	stage.vw = 2
	stage.vh = 2
	stage.span_x_3d = 400.0
	stage.span_z_3d = 400.0
	stage.water_y_3d = -1.0
	stage.heights = PackedFloat32Array([0.0, 0.0, 0.0, 0.0])

	var vp_container := SubViewportContainer.new()
	vp_container.position = Vector2.ZERO
	vp_container.size = Vector2(1280, 720)
	stage.add_child(vp_container)
	var vp := SubViewport.new()
	vp.size = Vector2i(1280, 720)
	vp_container.add_child(vp)
	var root_3d := Node3D.new()
	vp.add_child(root_3d)
	var cam := Camera3D.new()
	cam.fov = 45.0
	cam.look_at_from_position(Vector3(0.0, 44.0, 34.0), Vector3.ZERO, Vector3.UP)
	root_3d.add_child(cam)
	var overlay := Control.new()
	overlay.size = Vector2(1280, 720)
	stage.add_child(overlay)

	stage._vp_container = vp_container
	stage._viewport = vp
	stage._root_3d = root_3d
	stage._camera_3d = cam
	stage._overlay_2d = overlay
	stage.ready_ok = true

	var saved_sel: Array = world.selected_units.duplicate()
	var u: Unit = world.spawn_unit("C4GDI_ORCA", "ally", center + Vector2(60.0, 20.0))
	u.hull_angle = 1.0
	u.turret_angle = 1.4
	u.selected = true
	u.has_move_order = true
	u.move_target = center + Vector2(300.0, 200.0)
	world.selected_units = [u]

	stage.cam_yaw = 0
	var marker_anchor := stage.unit_marker_anchor(u, center)
	expect(absf(marker_anchor.x - 640.0) <= 1.0 and marker_anchor.y > 360.0, "3D markers sit below the projected selection center")
	cam.look_at_from_position(Vector3(34, 44, 0), Vector3.ZERO, Vector3.UP)
	stage.cam_yaw = PI / 2
	var rotated_marker := stage.unit_marker_anchor(u, center)
	expect(rotated_marker.distance_to(marker_anchor) <= 1.0, "3D marker follows the camera-facing ring edge after orbit")
	cam.look_at_from_position(Vector3(0, 44, 34), Vector3.ZERO, Vector3.UP)
	stage.cam_yaw = 0
	var probe := _FixedFractionPose.new()
	probe.previous_position = center
	probe.previous_hull = 0.2
	probe.previous_turret = 0.6
	u.motion_pose = probe

	var key := u.get_instance_id()
	stage._spawn_unit_proxy(key, u)

	var all_pos_ok := true
	var all_proxy_ok := true
	var all_route_ok := true
	var all_angle_ok := true
	for f in [0.0, 0.25, 0.5, 0.75, 1.0]:
		probe.forced_fraction = f
		var expected_pos := probe.previous_position.lerp(u.global_position, f)
		if not stage.actor_visual_position(u).is_equal_approx(expected_pos):
			all_pos_ok = false
		if not is_equal_approx(stage.unit_visual_hull(u), lerp_angle(probe.previous_hull, u.hull_angle, f)):
			all_angle_ok = false
		if not is_equal_approx(stage.unit_visual_turret(u), lerp_angle(probe.previous_turret, u.turret_angle, f)):
			all_angle_ok = false
		stage._update_unit_proxy(key, u)
		var proxy_pos: Vector3 = stage._unit_proxies[key].root.position
		var expected_xz := stage.world_2d_to_3d_xz(expected_pos)
		if Vector2(proxy_pos.x, proxy_pos.z).distance_to(expected_xz) > 0.001:
			all_proxy_ok = false
		var routes_interp := Preview.routes(world, true)
		var routes_logic := Preview.routes(world, false)
		if routes_interp.is_empty() or not routes_interp[0].points[0].is_equal_approx(expected_pos):
			all_route_ok = false
		if routes_logic.is_empty() or not routes_logic[0].points[0].is_equal_approx(u.global_position):
			all_route_ok = false
	expect(all_pos_ok, "RA3 3D stage selection ring/unit position interpolates smoothly across sub-steps")
	expect(all_angle_ok, "RA3 3D stage hull/turret angles interpolate smoothly across sub-steps")
	expect(all_proxy_ok, "RA3 3D UnitProxy XZ stays locked to interpolated selection ring center")
	expect(all_route_ok, "RA3 3D route origin interpolates with ring while default routes stay logical")

	probe.forced_fraction = 0.25
	world.paused = true
	expect(stage.actor_visual_position(u).is_equal_approx(u.global_position) and is_equal_approx(stage.unit_visual_hull(u), u.hull_angle), "RA3 3D stage freezes interpolation cleanly while battle is paused")
	world.paused = false

	var original_pose := cam.global_transform
	for yaw in [0.0, 1.3, 3.14]:
		cam.global_transform = original_pose.rotated(Vector3.UP, yaw)
		var pose := cam.get_camera_transform()
		var front := pose * Vector3(0, 0, -20)
		var behind := pose * Vector3(5, 0, 10)
		var next := pose * Vector3(-2, 1, -20)
		var outgoing: Dictionary = stage.feedback.project_segment(stage, front, behind)
		var incoming: Dictionary = stage.feedback.project_segment(stage, behind, next)
		expect(not outgoing.is_empty() and not outgoing.mark_target and outgoing.b.x > 1279 and outgoing.b.x < 1288 and absf(outgoing.b.y - 360) < 1, "跨近面走线向右出屏且无假目标")
		expect(not incoming.is_empty() and incoming.mark_target and incoming.b.is_equal_approx(stage.world_3d_to_screen(next)) and incoming.a.x > 1279, "队列从背后返回，独立保留下一段目标")
		expect(stage.feedback.project_segment(stage, behind, pose * Vector3(0, 0, -cam.near * 0.5)).is_empty(), "近面外整段不画")
		var across: Dictionary = stage.feedback.project_segment(stage, pose * Vector3(-50, 0, -20), pose * Vector3(50, 0, -20))
		expect(not across.is_empty() and across.a.x < 0 and across.b.x > 1280 and not across.mark_target, "两端出屏仍保留穿过视口的部分")
	cam.global_transform = original_pose
	var ring_check := {"ok": false}
	overlay.draw.connect(func():
		stage.feedback.rings = 0
		stage.feedback.draw_ring(stage, overlay, center + Vector2(30.0, 10.0), 24.0, stage.feedback.GREEN)
		var after_visible: int = stage.feedback.rings
		stage.feedback.draw_ring(stage, overlay, center + Vector2(0.0, 4000.0).rotated(Iso.ANGLE), 24.0, stage.feedback.GREEN)
		ring_check.ok = (after_visible == 1 and stage.feedback.rings == 1)
	, CONNECT_ONE_SHOT)
	overlay.queue_redraw()
	await get_tree().process_frame
	await get_tree().process_frame
	expect(ring_check.ok, "draw_ring renders visible 3D ground ring and safely skips behind-camera ring")

	# 3D 攻击路线目标点必须落在空中单位真实 3D 机体位置，而非把 2D 等距 art_center() 偏移误投影到地面。
	var saved_fog = world.fog
	world.fog = null
	var aa_shooter: Unit = world.spawn_unit("C4GDI_HUNTER", "ally", center + Vector2(-80.0, 40.0))
	var air_foe: Unit = world.spawn_unit("C4GDI_ORCA", "enemy", center + Vector2(40.0, -20.0))
	air_foe.logistics.air_lift = 1.0
	var foe_key := air_foe.get_instance_id()
	var shooter_key := aa_shooter.get_instance_id()
	stage._spawn_unit_proxy(shooter_key, aa_shooter)
	stage._spawn_unit_proxy(foe_key, air_foe)
	stage._update_unit_proxy(shooter_key, aa_shooter, 0.0, true)
	stage._update_unit_proxy(foe_key, air_foe, 0.0, true)
	aa_shooter.selected = true
	aa_shooter.attack_ordered = true
	aa_shooter.attack_target = air_foe
	world.selected_units = [aa_shooter]
	var air_routes := Preview.routes(world, true, false)
	var foe_lift_3d := stage._unit_extra_y(air_foe)
	var foe_xz := stage.world_2d_to_3d_xz(air_foe.global_position)
	expect(air_routes.size() == 1 and air_routes[0].actors.size() == 2 and air_routes[0].actors[1] == air_foe, "3D attack route carries live target actor reference")
	var foe_anchor_3d: Vector3 = stage.actor_order_point_3d(air_foe, air_foe.global_position + RA2Art.art_dir(Vector2(0.0, -air_foe._visual_lift())), false)
	var old_buggy_3d: Vector3 = stage.world_2d_to_3d(air_foe.global_position + RA2Art.art_dir(Vector2(0.0, -air_foe._visual_lift())), true, 0.12)
	var foe_root_3d: Vector3 = stage._unit_proxies[foe_key].root.global_position
	expect(foe_lift_3d > 1.5 and Vector2(foe_anchor_3d.x, foe_anchor_3d.z).distance_to(foe_xz) < 2.5 and foe_anchor_3d.y >= foe_lift_3d - 0.5, "3D attack target anchor stays on airborne Orca 3D body instead of ground")
	expect(Vector2(old_buggy_3d.x, old_buggy_3d.z).distance_to(foe_xz) > 5.0 and foe_anchor_3d.distance_to(foe_root_3d) < 4.0, "3D attack target eliminates isometric art_center ground drift")
	# 挂接真实 3D 网格后，验证 actor_order_point_3d 直接命中 3D 包围盒几何中心。
	var src_mesh := MeshInstance3D.new()
	var copy_mesh := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = Vector3(2.0, 2.0, 2.0)
	src_mesh.mesh = box
	copy_mesh.mesh = box
	copy_mesh.position = Vector3(0.0, 1.5, 0.0)
	stage._unit_proxies[foe_key].root.add_child(copy_mesh)
	stage._unit_proxies[foe_key].quad.hide()
	stage._unit_proxies[foe_key].parts = [[src_mesh, copy_mesh, false]]
	var mesh_anchor_3d: Vector3 = stage.actor_order_point_3d(air_foe, air_routes[0].points[1], false)
	expect(mesh_anchor_3d.distance_to(foe_root_3d + Vector3(0.0, 1.5, 0.0)) < 0.05, "3D attack target locks to live 3D mesh bounding center")
	src_mesh.free()
	var rot_pose := cam.global_transform
	cam.global_transform = rot_pose.rotated(Vector3.UP, PI * 0.5)
	var foe_screen_rot := stage.world_3d_to_screen(foe_anchor_3d)
	var root_screen_rot := stage.world_3d_to_screen(foe_root_3d)
	expect(foe_screen_rot.distance_to(root_screen_rot) < 48.0, "3D airborne attack point remains aligned with aircraft under rotated camera")
	cam.global_transform = rot_pose
	var ff_pt := ForceFirePoint.new()
	ff_pt.position = center + Vector2(120.0, -40.0)
	aa_shooter.attack_target = ff_pt
	var ff_routes := Preview.routes(world, true, false)
	var ff_anchor_3d: Vector3 = stage.actor_order_point_3d(ff_routes[0].actors[1], ff_routes[0].points[1], false)
	expect(ff_routes[0].actors[1] == null and absf(ff_anchor_3d.y - 0.12) < 0.01, "ForceFirePoint attack route stays anchored on ground")
	var orca_origin_3d: Vector3 = stage.actor_order_point_3d(air_foe, air_foe.global_position, true)
	expect(orca_origin_3d.y >= foe_lift_3d - 0.5, "Airborne unit move route origin starts from aircraft 3D altitude")
	world.fog = saved_fog
	world.units.erase(aa_shooter)
	world.units.erase(air_foe)
	aa_shooter.free()
	air_foe.free()
	world.selected_units = [u]

	u.global_position = center + Vector2(95.0, 45.0)
	u.special["cnc4_deploying_left"] = 2.0
	u._physics_process(1.0 / 15.0)
	expect(u.motion_pose.previous_position.is_equal_approx(u.global_position), "Unit deploying early return refreshes motion_pose without oscillation")

	world.selected_units = saved_sel
	world.units.erase(u)
	u.free()
	stage.free()

func _verify_mines(world, screen) -> void:
	const Fields = preload("res://scripts/world/isle_ore.gd")
	const Ore = preload("res://scripts/world/native_ore.gd")
	screen.process_mode = Node.PROCESS_MODE_DISABLED
	var rules := Ore.rules(MAP_ID)
	var fields: Array = rules.get("rear_fields", [])
	expect(fields.size() == 6 and world.native_movement_ore.size() == 54, "Six fields with 54 cells")
	if fields.size() != 6: return
	var old_cells := {}
	for field in rules.previous_rear_fields:
		for cell in field: old_cells[cell] = true
	expect(old_cells.size() == 54 and Fields.active_fields(rules, old_cells) == rules.previous_rear_fields, "Previous field coordinates retained")
	expect(Fields.active_fields(rules, world.native_movement_ore) == fields, "Current field coordinates")
	expect(Fields.active_fields(rules, {}).is_empty(), "No invented fields")
	var unique := {}
	var gems := 0
	for i in fields.size():
		var drill := Vector2i(rules.drills[i][0], rules.drills[i][1])
		for cell: Vector2i in fields[i]:
			var node = world.native_movement_ore.get(cell)
			expect(node != null and not unique.has(cell) and cell.distance_to(drill) >= 2.0, "Distinct rear cell " + str(cell))
			if node == null: continue
			unique[cell] = true
			if node.resource_kind == "gems": gems += 1
			expect(not world._ore_tile_blocked(node.position, 16.0), "Clear ore " + str(cell))
	expect(gems == 10 and unique.size() == 54, "Preserve gems and ore")
	var mines: Array = world.units.filter(func(u): return u.is_harvester and u.side == "ally")
	expect(mines.size() == 1, "One starting miner")
	if mines.is_empty(): return
	var miner = mines[0]
	for field in fields:
		for cell in field:
			expect(miner._ore_reachable(world.native_movement_ore[cell]), "Miner reaches " + str(cell))
	var target = world.native_movement_ore[fields[5][0]]
	world.clear_selection()
	world.select_unit(miner, true)
	expect(world._try_harvest_at(target.position) and miner.resource_node == target, "Direct harvest order")
	var far = world.native_movement_ore[fields[2][0]]
	var before: float = far.amount
	var receipt := Fields.take_at_drill(world, 2, 2)
	expect(receipt.ore == 2 and far.amount == before - 2, "Fixed pad uses same inventory")
	far.extract(1)
	expect(far.amount == before - 3, "RA2 debit on same cell")
	var snap := Snapshot.new().capture(world)
	far.extract(100)
	Ore.tick(world, rules.drill_seconds + 0.1)
	expect(far.amount > 0 and not far.depleted and world.native_movement_ore.size() == 54, "Bounded regrowth")
	Snapshot.new().restore(world, snap)
	expect(world.native_movement_ore[fields[2][0]].amount == before - 3, "Restore shared amount")
	var restored: Array = world.units.filter(func(u): return u.is_harvester and u.side == "ally")
	miner = restored[0]
	for b in world.buildings: b._buildup_play = -1
	var funds: float = world.funds
	var peak := 0.0
	world.paused = false
	get_tree().paused = false
	for vehicle in restored: vehicle.process_mode = Node.PROCESS_MODE_ALWAYS
	for tick in 10800:
		await get_tree().physics_frame
		peak = maxf(peak, miner.cargo)
		if world.funds > funds and peak >= miner.cargo_cap and miner.cargo == 0.0: break
	print("MINE_CYCLE peak=", peak, " income=", world.funds - funds, " state=", miner.harvest_state)
	expect(peak >= miner.cargo_cap and world.funds > funds and miner.cargo == 0.0, "Gather across cells and unload")

	expect(restored.size() == 1, "One miner after restore")
	await _verify_pad_placement(world, rules)
	await preload("res://tests/ore_docking_regression.gd").verify(self, world, miner, fields)

func _check_miner_birth(unit) -> void:
	if unit.unit_id != "R3S_MINER" or unit.side != "ally": return
	_new_miner = unit
	var home = unit.home_base
	if not is_instance_valid(home) or home.building_id != "R3S_REF":
		expect(false, "Free miner assigned to its refinery at birth")
		return
	var axis: Vector2 = home.cnc4_exit_dir()
	var local: Vector2 = (unit.global_position - home.global_position).rotated(-axis.angle()) / (1.5 * home.data.cnc4_scale)
	print("ORE_BIRTH facing=", home.cnc4_facing, " local=", local, " heading=", unit.aim_dir.dot(axis))
	expect(local.distance_to(Vector2(37.5, 0)) < 0.01, "Soviet refinery UnitCreatePoint")
	expect(unit.aim_dir.dot(axis) > 0.999 and absf(angle_difference(unit.hull_angle, axis.angle())) < 0.01, "Miner faces exit at birth")

func _verify_opening_variant(layout: String, country: String, expected_miners: int) -> void:
	var cfg := GameData.skirmish_default_config()
	cfg.merge({"map_layout": layout, "country": country, "fog_of_war": false}, true)
	BattleRequest.configure_skirmish(MatchRules.EXTENDED if country == "RA3Soviet" else MatchRules.RA2, cfg)
	_new_miner = null
	Events.unit_spawned.connect(_check_miner_birth)
	var screen = load("res://scenes/battle.tscn").instantiate()
	add_child(screen)
	await get_tree().physics_frame
	await get_tree().physics_frame
	Events.unit_spawned.disconnect(_check_miner_birth)
	var world = screen.battle
	expect(world.map_layout() == layout, "Opening map " + layout)
	var refs: Array = world.buildings.filter(func(b): return b.side == "ally" and b.is_refinery())
	var miners: Array = world.units.filter(func(u): return u.is_harvester and u.side == "ally")
	expect(refs.size() == 1 and miners.size() == expected_miners, "Opening count " + layout + str(miners.size()))
	if refs.size() == 1:
		var b = refs[0]
		var pad: Dictionary = world.refinery_pad(b.building_id, b.position)
		print("PAD_CHECK ", layout, " ", b.building_id, " ", b.position, " ", pad, " miners=", miners.size())
		if country == "RA3Soviet":
			expect(b.building_id == "R3S_REF" and not pad.is_empty() and b.position.is_equal_approx(pad.pos) and b.cnc4_facing == pad.facing, "Soviet opening aligned " + layout)
			expect(miners.size() == 1 and miners[0].unit_id == "R3S_MINER", "Soviet miner")
			if miners.size() == 1:
				screen.process_mode = Node.PROCESS_MODE_DISABLED
				b._buildup_play = -1
				world.paused = false
				get_tree().paused = false
				var miner = miners[0]
				expect(_new_miner == miner, "Observed opening miner at creation")
				miner.process_mode = Node.PROCESS_MODE_ALWAYS
				await preload("res://tests/ore_docking_regression.gd").cycles(self, world, miner, layout, false)
				await preload("res://tests/ore_docking_regression.gd").soviet(self, world, miner, b, layout)
		else:
			world.armed_build = "GAREFN"
			expect(pad.is_empty() and world.build_preview_world_pos(b.position) == world.snap_build_pos(b.position), "RA2 ordinary grid")
	screen.queue_free()
	await get_tree().process_frame

func _verify_pad_placement(world, rules: Dictionary) -> void:
	const Sites = preload("res://scripts/world/isle_ore.gd")
	var pads: Array[Vector2] = []
	var placed := false
	var bd := GameData.get_building("R3S_REF")
	for drill in rules.drills:
		var key := Vector2i(drill[0], drill[1])
		var front := Vector2.from_angle(deg_to_rad(45.0 - Sites.SITES[key].z))
		var origin := Sites.site_position(key)
		var pad := origin + front * 198.0
		pads.append(pad)
		world.armed_build = "R3S_REF"
		var cursor := origin + front * 90.0
		expect(world.build_preview_world_pos(cursor).is_equal_approx(pad), "Snap at " + str(key))
		var facing: int = world._build_facing
		var direction := Vector2.from_angle(preload("res://scripts/buildings/cnc4_building_model.gd").world_angle_for_building(bd, facing))
		expect(direction.dot(-front) > 0.99, "Exit faces mine " + str(key))
		var chk: Dictionary = world.build_spot_ok(pad, bd, true, "ally", null, false, null, false, facing)
		if placed or not chk.ok: continue
		world.struct_ready["R3S_REF"] = 1
		var count: int = world.buildings.size()
		world.begin_build_rotate(cursor, Vector2.ZERO)
		world.update_build_rotate(pad + front * 80.0, Vector2(100, 0))
		world.finish_build_rotate()
		placed = world.buildings.size() == count + 1
		if placed:
			var b = world.buildings.back()
			expect(b.position.is_equal_approx(pad) and b.cnc4_facing == facing, "Preview matches release")
			_new_miner = null
			Events.unit_spawned.connect(_check_miner_birth)
			for tick in 120: b._process(0.1)
			Events.unit_spawned.disconnect(_check_miner_birth)
			expect(is_instance_valid(_new_miner) and _new_miner.home_base == b, "Observed construction miner at creation")
			if is_instance_valid(_new_miner):
				var start := _new_miner.global_position
				var axis: Vector2 = b.dock_outward()
				var end := preload("res://scripts/world/ra3_ore_route.gd").point(b, 2)
				expect(b._spawn_point("R3S_MINER") == Vector2.INF, "Occupied refinery platform holds next spawn")
				_new_miner.process_mode = Node.PROCESS_MODE_ALWAYS
				for frame in 120:
					var before := _new_miner.global_position
					await get_tree().physics_frame
					var step := _new_miner.global_position - before
					var limit := _new_miner.move_speed * _new_miner.terrain_move_factor() * _new_miner.get_physics_process_delta_time()
					expect(step.dot(axis) >= -0.01 and step.length() <= limit + 0.1 and Vector2.from_angle(_new_miner.hull_angle).dot(axis) > 0.98, "New refinery departure stays forward and within speed")
					if (_new_miner.global_position - end).dot(axis) >= -0.5: break
				print("ORE_DEPART travel=", (_new_miner.global_position - start).dot(axis), " expected=", (end - start).dot(axis))
				expect((_new_miner.global_position - end).dot(axis) >= -0.5, "Construction miner clears DockEnd")
				# The next test sends a different miner to this same rig. Finish the
				# first delivery before returning the new truck to the paused scene.
				var loaded := false
				for frame in 1200:
					await get_tree().physics_frame
					preload("res://scripts/world/ra3_ore_reserve.gd").advance(world, _new_miner.get_physics_process_delta_time())
					loaded = loaded or _new_miner.cargo > 0
					if loaded and _new_miner.cargo == 0: break
				expect(loaded and _new_miner.cargo == 0, "Construction miner completes first delivery")
				_new_miner.order_stop()
				expect(not _new_miner.special.has("ore_docking"), "Stop releases the construction miner route before single-owner snapshot")
				_new_miner.process_mode = Node.PROCESS_MODE_INHERIT
			expect(world.units.filter(func(u): return u.is_harvester and u.side == "ally").size() == 2, "Exactly one extra construction miner")
			expect(not world.build_spot_ok(pad, bd, true, "ally", null, false, null, false, facing).ok, "Occupied pad rejected")
	expect(placed, "Manual refinery placed on a free pad")
	world.armed_build = ""
	for owner in ["ally", "enemy"]:
		var refs: Array = world.buildings.filter(func(b): return b.side == owner and b.is_refinery())
		expect(refs.size() == (2 if owner == "ally" and placed else 1), "Opening refinery count " + owner)
		for b in refs:
			expect(pads.any(func(p): return p.is_equal_approx(b.position)), "On pad " + owner + str(b.position))

func _check_retail_ore(st: Ra3World3DStage, world) -> void:
	# 独立对照 map_mp_2_rao1 中心化坐标及 OreNode.xml 本地 +X 的精炼厂推荐点。
	var expected := [Vector3(74.2694, 96.5201, 45), Vector3(-78.4656, -98.6414, -135),
		Vector3(150.6369, 26.5165, 135), Vector3(76.3907, -51.9723, -45),
		Vector3(-76.3443, 54.0937, 135), Vector3(-154.8332, -20.1525, -45)]
	var fields: Array = Native.data(MAP_ID).ore_rules.rear_fields
	var drills: Node = world.get_node("NativeOreDrills")
	var sheet := Image.create(1440, 720, false, Image.FORMAT_RGB8)
	for i in expected.size():
		var drill := drills.get_child(i) as Node2D
		var model: Node3D = st._struct_nodes[drill.get_instance_id()].node
		var dock: Dictionary = st._struct_nodes[drill.get_instance_id()].dock
		expect(dock.has("arm") and dock.table >= 0 and dock.phase == &"idle", "Ore crane idle " + str(i))
		if not dock.has("arm"): continue
		var sk: Skeleton3D = dock.arm.skeleton
		expect(sk.get_child_count() > 0 and sk.get_child(0).is_visible_in_tree(), "Crane rendered " + str(i))
		var table := st.ore_table_transform(drill)
		var pivot := model.to_local(table.origin)
		expect(pivot.distance_to(Vector3(30.56884, 4.70919, 0.06473) * st.STRUCT_WORLD_SCALE) < 0.001, "Turntable at dock " + str(i))
		var raw: Vector3 = expected[i]
		var center := Vector2(model.position.x, model.position.z)
		var facing := Vector2(model.basis.x.x, model.basis.x.z).normalized()
		expect(center.distance_to(Vector2(raw.x, raw.y)) < 0.002, "Retail ore location " + str(i))
		expect(facing.dot(Vector2.from_angle(-deg_to_rad(raw.z))) > 0.99999, "Retail ore yaw " + str(i))
		var pad := center + facing * 18.0
		for cell in fields[i]:
			var pos := st.world_2d_to_3d_xz(world.native_movement_ore[cell].position)
			expect((pos - center).dot(facing) < -5.0 and pos.distance_to(pad) > 18.0, "Behind pad " + str(cell))
		print("ORE_POSE ", i, " center=", center, " yaw=", rad_to_deg(model.rotation.y), " refinery=", pad)
		st.set_camera_pose(drill.position, 0, 57, 60)
		for frame in 3: await RenderingServer.frame_post_draw
		var shot := st._viewport.get_texture().get_image()
		var size := Vector2i(int(shot.get_height() * 0.96), int(shot.get_height() * 0.72))
		var tile := shot.get_region(Rect2i((shot.get_size() - size) / 2, size))
		tile.resize(480, 360, Image.INTERPOLATE_LANCZOS)
		tile.convert(Image.FORMAT_RGB8)
		sheet.blit_rect(tile, Rect2i(0, 0, 480, 360), Vector2i(i % 3, i / 3) * Vector2i(480, 360))
	if not OS.get_environment("IRON_OUT").is_empty():
		sheet.save_png(OS.get_environment("IRON_OUT").path_join("ore_sites.png"))

func _check_ore_mechanism(st: Ra3World3DStage, world) -> void:
	var drills: Node = world.get_node("NativeOreDrills")
	var drill := drills.get_child(0) as Node2D
	var key := drill.get_instance_id()
	var rec: Dictionary = st._struct_nodes[key]
	var dock: Dictionary = rec.dock
	if not dock.has("arm"): return
	var sk: Skeleton3D = dock.arm.skeleton
	var home := st.ore_table_transform(drill)
	var other := st.ore_table_transform(drills.get_child(1))
	var grab := sk.get_bone_pose(5)
	var carriage := sk.get_bone_pose(2)
	var gold: Skeleton3D = dock.gold.skeleton
	var gold_home := gold.get_bone_pose(1)
	var ore_cell: Vector2i = Native.data(MAP_ID).ore_rules.rear_fields[0][0]
	var ore = world.native_movement_ore[ore_cell]
	var amount: float = ore.amount
	ore.extract(1)
	st._update_native_3d_structure(key, drill, 1.0)
	expect(dock.phase == &"idle" and home.is_equal_approx(st.ore_table_transform(drill)), "RA2 extraction leaves table idle")
	ore.amount = amount
	st.set_camera_pose(drill.position, 0, 31, 53)
	var strip := Image.create(1280, 280, false, Image.FORMAT_RGB8)
	var phases := [&"idle", &"DOCKING_ACTIVE", &"DOCKING_RETURN", &"DOCKING_EXTRACT", &"DOCKING_MOVEBACK", &"idle"]
	var steps := [0.0, 0.8, 0.5, 1.0, 1.0, 0.0]
	var turns := [0.0, PI / 2, PI, PI, PI, 0.0]
	for i in phases.size():
		expect(st.set_ore_docking(drill, phases[i], steps[i], turns[i]), "Dock phase " + str(i))
		var pose := st.ore_table_transform(drill)
		expect(home.origin.distance_to(pose.origin) < 0.001, "Stationary pivot " + str(i))
		expect(st.ore_table_transform(drills.get_child(1)).is_equal_approx(other), "Other mine remains idle")
		if i == 1:
			expect(absf(home.basis.x.dot(pose.basis.x)) < 0.001, "Quarter turn")
			expect(not grab.is_equal_approx(sk.get_bone_pose(5)), "Grab opens")
			expect(not gold_home.is_equal_approx(gold.get_bone_pose(1)), "Ore drops")
		if i == 3:
			expect(home.basis.x.dot(pose.basis.x) < -0.999, "Half turn")
			expect(sk.get_bone_pose(2).origin.x < carriage.origin.x - 3.0, "Crane travels toward ore")
		if i == 4: expect(carriage.is_equal_approx(sk.get_bone_pose(2)), "Carriage moves back")
		if i < 4:
			for frame in 3: await RenderingServer.frame_post_draw
			var shot := st._viewport.get_texture().get_image()
			var size := Vector2i(int(shot.get_height() * 0.8), int(shot.get_height() * 0.7))
			var tile := shot.get_region(Rect2i((shot.get_size() - size) / 2, size))
			tile.resize(320, 280, Image.INTERPOLATE_LANCZOS)
			tile.convert(Image.FORMAT_RGB8)
			strip.blit_rect(tile, Rect2i(0, 0, 320, 280), Vector2i(320 * i, 0))
	expect(home.is_equal_approx(st.ore_table_transform(drill)) and grab.is_equal_approx(sk.get_bone_pose(5)) and gold_home.is_equal_approx(gold.get_bone_pose(1)), "Return to original idle pose")
	expect(ore.amount == amount, "Animation alone does not debit inventory")
	if not OS.get_environment("IRON_OUT").is_empty():
		strip.save_png(OS.get_environment("IRON_OUT").path_join("ore_docking.png"))
