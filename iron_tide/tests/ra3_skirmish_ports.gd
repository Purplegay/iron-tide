extends Node

const Native := preload("res://scripts/world/native_maps.gd")
const Skirmish := preload("res://scripts/world/skirmish_maps.gd")
const MapPreview := preload("res://scripts/ui/map_preview.gd")
const MAPS := {
	"ra3_infinity_isle": ["map_mp_2_rao1", 6, 7, 2, true],
	"ra3_fire_island": ["map_mp_2_feasel8", 8, 4, 2, true],
	"ra3_industrial_strength": ["map_mp_2_feasel6", 6, 19, 2, true],
	"ra3_au_revoir_reservoir": ["map_mp_2_feasel1_ep1", 8, 34, 2, true],
	"ra3_grinder_gulch": ["map_mp_2_feasel6_ep1", 10, 50, 2, true],
	"ra3_canals_of_carnage": ["map_mp_2_feasel2", 8, 30, 2, true],
	"ra3_snow_plow": ["map_mp_2_feasel5", 2, 44, 2, true],
	"ra3_island_arena": ["map_mp_2_feasel2_ep1", 18, 12, 2, true],
	"ra3_hard_lesson": ["map_mp_2_feasel3_ep1", 6, 50, 2, true],
	"ra3_soundless_hill": ["map_mp_2_feasel4_ep1_sk", 8, 14, 2, true],
	"ra3_pure_oniage": ["map_mp_2_feasel5_ep1", 8, 34, 2, true],
	"ra3_kodiak_lake": ["map_mp_2_feasel7_ep1", 6, 36, 2, true],
	"ra3_twisted_terrace": ["map_mp_2_feasel8_ep1", 6, 30, 2, true],
	"ra3_killington_cove": ["map_mp_2_feasel9_ep1", 6, 75, 2, true],
	"ra3_rival_schools": ["map_mp_2_feasel10_ep1", 6, 42, 2, false],
	"ra3_spring_fever": ["map_mp_2_feasel11_ep1", 6, 34, 2, true],
	"ra3_mirs_landing": ["map_mp_2_feasel12_ep1", 6, 6, 2, true],
	"ra3_wrong_steppe": ["map_mp_promo_feasel1", 6, 93, 2, true],
	"ra3_repair_bay": ["map_mp_3_feasel1", 14, 27, 3, true],
	"ra3_caldera_of_chaos": ["map_mp_3_feasel2", 15, 15, 3, true],
	"ra3_pyroclasm": ["map_mp_3_feasel4", 12, 3, 3, true],
	"ra3_islandgrad": ["map_mp_3_feasel1_ep1", 10, 40, 3, true],
	"ra3_fried_river": ["map_mp_3_feasel2_ep1", 11, 47, 3, false],
	"ra3_hostile_hostel": ["map_mp_4_black_xslice", 16, 18, 4, true],
	"ra3_reef_madness": ["map_mp_4_feasel3", 10, 36, 4, false],
	"ra3_last_resort": ["map_mp_4_feasel4", 12, 85, 4, false],
	"ra3_battlebase_octopon": ["map_mp_4_feasel5", 20, 32, 4, true],
	"ra3_pool_party": ["map_mp_4_feasel6", 12, 32, 4, true],
	"ra3_ring_of_fire": ["map_mp_4_feasel7_sk", 12, 36, 4, false],
	"ra3_death_aquatic": ["map_mp_4_ssmith2-remix", 20, 26, 4, true],
	"ra3_cold_showdown": ["map_mp_4_stewart_1", 20, 31, 4, true],
	"ra3_blitzens_back": ["map_mp_4_feasel1_ep1", 14, 49, 4, true],
	"ra3_oil_slick": ["map_mp_4_feasel2_ep1", 4, 4, 4, false],
	"ra3_florazon_basin": ["map_mp_4_feasel3_ep1", 12, 35, 4, true],
	"ra3_battlebase_quartus": ["map_mp_4_feasel4_ep1", 12, 36, 4, true],
	"ra3_honor_bound": ["map_mp_4_feasel5_ep1_sk", 14, 18, 4, true],
	"ra3_trench_warfare": ["map_mp_4_feasel6_ep1", 8, 0, 4, false],
	"ra3_jungle_stalkers": ["map_mp_4_feasel7_ep1", 12, 36, 4, true],
	"ra3_isla_nooblar": ["map_mp_4_feasel8_ep1", 14, 46, 4, true],
	"ra3_corporate_warfare": ["map_mp_4_feasel9_ep1", 16, 37, 4, true],
	"ra3_shoguns_alley": ["map_mp_4_feasel10_ep1", 19, 71, 4, false],
	"ra3_bear_zamok": ["map_mp_4_feasel11_ep1", 16, 8, 4, true],
	"ra3_assassins_road": ["map_mp_4_feasel12_ep1", 16, 8, 4, false],
	"ra3_desolation": ["map_mp_4_feasel13_ep1", 16, 71, 4, true],
	"ra3_loch_mess": ["map_mp_5_feasel1", 22, 57, 5, true],
	"ra3_swimming_hazard": ["map_mp_6_feasel2", 29, 57, 6, true],
	"ra3_sub_zero_hour": ["map_mp_6_feasel3", 22, 63, 6, true],
	"ra3_apocalypse_mountain": ["map_mp_6_feasel1_ep1", 23, 5, 6, true],
	"ra3_battlebase_hexis": ["map_mp_6_feasel2_ep1", 16, 10, 6, true],
	"ra3_holdout_keep": ["map_mp_6_feasel3_ep1", 22, 54, 6, false],
}
var failed := 0
var checks := 0

func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failed += 1
		print("FAIL ", label)

func _ready() -> void:
	call_deferred("run")


func sample_light(st, point: Vector2) -> float:
	for frame in 2: await RenderingServer.frame_post_draw
	var image: Image = st._viewport.get_texture().get_image()
	var center := Vector2i(st._camera_3d.unproject_position(st.world_2d_to_3d(point, true)))
	check(Rect2i(Vector2i.ZERO, image.get_size()).grow(-64).has_point(center), "sample in view " + str(center))
	center = center.clamp(Vector2i(64,64), image.get_size() - Vector2i(65,65))
	var sum := 0.0
	for x in range(-64, 64, 4):
		for y in range(-64, 64, 4):
			sum += image.get_pixelv(center + Vector2i(x,y)).get_luminance()
	return sum / 1024.0

func verify_fog(id: String, world, st, home: Vector2) -> void:
	var fog = world.fog
	check(fog != null and fog.texture != null, id + " fog initialized")
	if fog == null: return
	var base = world.buildings.filter(func(site): return site.side == "enemy")[0]
	var point: Vector2 = base.global_position
	var key: int = base.get_instance_id()
	var enemy = world.spawn_unit("E1", "enemy", point + Vector2(60,0))
	var scout = world.spawn_unit("E1", "ally", home)
	st.set_camera_pose(point, 45.0, st.CAM_MIN_HEIGHT, 65.0)
	for frame in 4: await RenderingServer.frame_post_draw
	var levels := []
	for phase in 4:
		scout.global_position = point + Vector2(80,40) if phase % 2 else home
		if phase == 2: fog._process(fog.SCOUT_SIGHT_SECONDS + 0.1)
		fog.rebuild()
		if phase == 2:
			fog._advance_visual(fog.FOG_RETURN_FADE * 0.5)
			var cell := Vector2i(point / fog.CELL)
			var opacity: float = fog.mask_image.get_pixelv(cell).a
			check(opacity > 0.1 and opacity < 0.35, id + " partial fog return")
		fog._advance_visual(2.0)
		st._sync_entities(0.0)
		st._sync_shroud(0.0)
		var visible := phase % 2 == 1
		check(fog.is_visible_at("ally", point) == visible and fog.is_explored_at("ally", point) == (phase > 0), id + " sight " + str(phase))
		check(st._unit_proxies[enemy.get_instance_id()].root.visible == visible, id + " enemy " + str(phase))
		check(fog.building_memory.shown.has(point) == (phase == 2), id + " memory " + str(phase))
		check(st._building_proxies.has(key) and st._building_proxies[key].root.visible == (phase > 0), id + " building " + str(phase))
		var probe := Control.new()
		add_child(probe)
		var fx = preload("res://scripts/world/ra3_stage_feedback.gd").new()
		probe.draw.connect(func(): fx.beam(st, probe, point, point + Vector2(30,0), Color.WHITE, 2.0), CONNECT_ONE_SHOT)
		probe.queue_redraw()
		levels.append(await sample_light(st, point))
		check((fx.visuals > 0) == visible, id + " beam " + str(phase))
		probe.queue_free()
		if phase == 2:
			base._dead = true
			st._sync_entities(0.0)
			check(st._building_proxies.has(key) and st._building_proxies[key].root.visible, id + " unseen removal")
			base._dead = false
	print("RA3_FOG ", id, " light=", levels)
	check(levels[0] < levels[2] and levels[2] < levels[1] * 0.92 and levels[3] > levels[2], id + " rendered fog")

	await verify_water(id, st, fog)

func verify_water(id: String, st, fog) -> void:
	for rect: Rect2 in Native.water(id):
		var p := rect.get_center()
		var xz: Vector2 = st.world_2d_to_3d_xz(p)
		if fog.is_explored_at("ally", p) or st.get_height_at(xz.x, xz.y) >= st.water_y_3d - 0.1: continue
		if absf(xz.x) > st.span_x_3d * 0.36 or absf(xz.y) > st.span_z_3d * 0.36: continue
		st.set_camera_pose(p, 135.0, st.CAM_MIN_HEIGHT, 65.0)
		var dark := await sample_light(st, p)
		st._fog_quad.hide()
		var clear := await sample_light(st, p)
		st._fog_quad.show()
		print("RA3_WATER ", id, " light=", [dark, clear])
		check(clear > dark + 0.03, id + " fog over water")
		return
	print("RA3_WATER ", id, " no interior unexplored water")
	check(id == "ra3_grinder_gulch" and Native.water(id).is_empty(), id + " dry map")

func _selected_ids() -> Array:
	var args := OS.get_cmdline_user_args()
	for arg in args:
		if arg.begins_with("--only="):
			var ids: Array = []
			for part in arg.substr(7).split(","):
				var cleaned := part.strip_edges()
				if not cleaned.is_empty() and MAPS.has(cleaned):
					ids.append(cleaned)
			return ids
	return MAPS.keys()

func verify_sea_ore() -> void:
	var total := 0
	var shown := 0
	for id: String in MAPS:
		var base := Ra3World3DStage.MAPS_3D_ROOT + id + "/"
		var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(base + "map_meta.json"))
		var entries: Array = JSON.parse_string(FileAccess.get_file_as_string(base + "placements.json"))
		var sea := entries.filter(func(e): return e.prop_id == "orenode")
		total += sea.size()
		var st := Ra3World3DStage.new()
		st.map_id = id
		st.water_y_3d = data.water_y_3d
		st.world_px_per_3d = data.world_px_per_3d_unit
		st.map_center_2d = Vector2.ONE * float(data.side) * float(data.cell_px) * 0.5
		st._root_3d = Node3D.new()
		st.add_child(st._root_3d)
		st._build_prop_instances(base, sea)
		var expected := sea.size() - (8 if id == "ra3_trench_warfare" else 0)
		check(st.prop_instance_count == expected, id + " unique sea sites")
		check(st.prop_mesh_groups == (5 if expected else 0), id + " water model parts")
		if id == "ra3_blitzens_back": check(expected == 4, "Blitzen sea sites")
		shown += st.prop_instance_count
		for child in st._root_3d.get_children():
			check(child.layers == 1 and child.multimesh.instance_count == expected, id + " surface layer")
			check(child.material_override.albedo_texture != null, id + " texture")
			for i in child.multimesh.instance_count:
				var pose: Transform3D = child.multimesh.get_instance_transform(i)
				check(is_equal_approx(pose.origin.y, st.water_y_3d), id + " waterline")
				var match_source := false
				for e in sea:
					if Vector2(pose.origin.x, pose.origin.z).distance_to(Vector2(e.pos[0], e.pos[2])) < 0.001 and pose.basis.is_equal_approx(Basis(Vector3.UP, e.yaw)):
						match_source = true
						break
				check(match_source, id + " XZ and yaw")
		st.free()
	check(total == 213 and shown == 205, "sea totals")
	print("SEA_ORE maps=", MAPS.size(), " sites=", total, " props=", shown, " checks=", checks, " failed=", failed)
	get_tree().quit(1 if failed else 0)

func run() -> void:
	if OS.get_cmdline_user_args().has("--sea-ore"):
		verify_sea_ore()
		return
	for id: String in _selected_ids():
		await verify(id, MAPS[id])
	print("RA3_PORTS checks=", checks, " failed=", failed)
	get_tree().quit(1 if failed > 0 else 0)

func _snap_path() -> String:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--snap="):
			return arg.substr(7).strip_edges()
	return ""

func verify_ore_and_turntable(id: String, spec: Array, row: Dictionary, world, st) -> void:
	var Isle := preload("res://scripts/world/isle_ore.gd")
	var fields: Array = row.ore_rules.get("rear_fields", [])
	check(fields.size() == spec[1], id + " rear_fields count=" + str(fields.size()) + " exp=" + str(spec[1]))
	var seen := {}
	var total_ore_cells := 0
	for fi in fields.size():
		var field: Array = fields[fi]
		check(field.size() == 9, id + " rear_field[" + str(fi) + "] size=" + str(field.size()))
		for cell: Vector2i in field:
			check(not seen.has(cell), id + " rear_field overlap " + str(cell))
			seen[cell] = true
			check(world.native_movement_ore.has(cell), id + " rear_field spawned " + str(cell))
			total_ore_cells += 1
	var drills_layer = world.get_node_or_null("NativeOreDrills")
	var drills: Array = drills_layer.get_children() if drills_layer != null else []
	check(drills.size() == spec[1], id + " drills spawned=" + str(drills.size()))
	for d in drills:
		check(d.has_meta(&"ore_yaw_deg"), id + " drill yaw meta")
	var taken: Dictionary = Isle.take_at_drill(world, 0, 2)
	check(int(taken.get("ore", 0)) + int(taken.get("gems", 0)) == 2, id + " take_at_drill=" + str(taken))
	if st == null or not st.ready_ok:
		return
	st._sync_ore_piles(1.0)
	check(st._ore_piles.size() == world.native_movement_ore.size() and st._ore_piles.size() >= total_ore_cells, id + " 3d ore_piles=" + str(st._ore_piles.size()) + " expected=" + str(world.native_movement_ore.size()))
	for cell in st._ore_piles:
		var pile: MultiMeshInstance3D = st._ore_piles[cell]
		check(is_instance_valid(pile) and pile.position.y >= st.water_y_3d - 0.1, id + " ore_pile elevation " + str(cell))
	for d in drills:
		var rec: Dictionary = st._struct_nodes.get(d.get_instance_id(), {})
		var dock: Dictionary = rec.get("dock", {})
		check(not rec.is_empty() and dock.has("arm") and dock.has("gold") and int(dock.get("table", -1)) >= 0, id + " ore turntable rig")
		check(rec.has("node") and rec.node.get_node_or_null("OreTurntableAndCrane") != null, id + " OreTurntableAndCrane node")
	if not drills.is_empty():
		var d0 = drills[0]
		var t_idle: Transform3D = st.ore_table_transform(d0)
		check(st.set_ore_docking(d0, &"DOCKING_ACTIVE", 0.5, PI * 0.5), id + " set_ore_docking active")
		var t_turn: Transform3D = st.ore_table_transform(d0)
		check(t_idle.origin.distance_to(t_turn.origin) < 0.01 and t_idle.basis.x.dot(t_turn.basis.x) < 0.2, id + " turntable pivot rotate")
		st.set_ore_docking(d0, &"idle", 0.0, 0.0)
		var snap := _snap_path()
		if not snap.is_empty():
			st.set_camera_pose(d0.global_position, 45.0, st.CAM_MIN_HEIGHT + 10.0, 50.0)
			for frame in 6: await RenderingServer.frame_post_draw
			var img: Image = st._viewport.get_texture().get_image()
			img.save_png(snap)
			print("RA3_ORE_SNAP ", id, " -> ", snap)

func verify(id: String, spec: Array) -> void:
	var before := failed
	var expected_starts: int = int(spec[3]) if spec.size() > 3 else 2
	var expect_land_path: bool = bool(spec[4]) if spec.size() > 4 else true
	var headless := DisplayServer.get_name() == "headless"
	var row := Native.data(id)
	check(Native.has(id) and Skirmish.IDS.count(id) == 1 and Skirmish.NAMES.size() == Skirmish.IDS.size(), id + " catalog")
	check(row.archive == "MapsMultiplayer.big:" + spec[0] + ".map" and row.starts.size() == expected_starts, id + " source")
	check(row.structures.size() == spec[2] and row.ore_rules.drills.size() == spec[1], id + " sites")
	var preview := MapPreview.new()
	preview.size = Vector2(360,200)
	add_child(preview)
	preview.show_map(id, Native.size_for(id))
	check(preview.preview != null and preview.pin_positions.size() == expected_starts, id + " preview")
	preview.queue_free()
	var cfg := GameData.skirmish_default_config()
	cfg.map_layout = id
	cfg.fog_of_war = OS.get_cmdline_user_args().has("--fog-only")
	BattleRequest.configure_skirmish(MatchRules.EXTENDED, cfg)
	var screen = load("res://scenes/battle.tscn").instantiate()
	add_child(screen)
	for frame in 3: await get_tree().physics_frame
	var world = screen.battle
	var st = world.stage_3d
	var a := Native.start(id, false)
	var b := Native.start(id, true)
	check(world.map_layout() == id and world.ground._surface.texture != null, id + " live battle")
	for side in ["ally", "enemy"]:
		check(world.buildings.any(func(site): return site.side == side and world.actor_alive(site)), id + " base " + side)
	if expect_land_path:
		var path: PackedVector2Array = world.path_service.find_path(a, b, false)
		check(path.size() >= 2, id + " land path")
	if not headless:
		check(st != null and st.ready_ok and st.meta.source_map == spec[0] and int(st.meta.side) == int(row.side), id + " perspective")
	if cfg.fog_of_war and st != null and st.ready_ok:
		screen.process_mode = Node.PROCESS_MODE_DISABLED
		await verify_fog(id, world, st, a)
		screen.queue_free()
		for frame in 3: await get_tree().process_frame
		return
	if headless:
		await verify_ore_and_turntable(id, spec, row, world, null)
		var hunter = world.spawn_unit("C4GDI_HUNTER","ally",a + Vector2(90, 90))
		await verify_tech(world, null, id, hunter)
		check(not preload("res://scripts/save/battle_snapshot.gd").new().capture(world).is_empty(), id + " snapshot")
		print("PORT_HEADLESS ", id, " P=", expected_starts, " drills=", spec[1], " sites=", spec[2], " failures=", failed - before)
	elif st != null and st.ready_ok:
		check(st.native_3d_struct_count == spec[1] + spec[2], id + " live sites " + str(st.native_3d_struct_count) + " expected=" + str(spec[1] + spec[2]))
		await verify_ore_and_turntable(id, spec, row, world, st)
		var hunter = world.spawn_unit("C4GDI_HUNTER","ally",a + Vector2(90, 90))
		world.select_unit(hunter, false)
		for frame in 4: await RenderingServer.frame_post_draw
		var rec: Dictionary = st._unit_proxies.get(hunter.get_instance_id(), {})
		check(rec.has("native") and not rec.quad.visible, id + " native Hunter")
		if rec.has("native"):
			var lowest := INF
			for pair in rec.parts:
				var mi = pair[1]
				if not mi is MeshInstance3D or mi.skin == null or not mi.visible: continue
				var mesh: ArrayMesh = mi.bake_mesh_from_current_skeleton_pose()
				for v in mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]:
					var p: Vector3 = mi.global_transform * v
					lowest = minf(lowest, p.y - st.get_height_at(p.x,p.z))
				break
			check(lowest > -0.10 and lowest < 0.25, id + " contact " + str(lowest))
		for yaw in [0.0, 45.0, 135.0, 270.0]:
			st.set_camera_pose(a, yaw)
			var point: Vector2 = st.screen_to_world_2d(st.world_2d_to_screen(a))
			check(point.distance_to(a) < 2.0, id + " rotated pick " + str(yaw))
		world._issue_order(a + Vector2(-120, 100), false, false)
		check(hunter.has_move_order, id + " move")
		await verify_tech(world, st, id, hunter)
		check(not preload("res://scripts/save/battle_snapshot.gd").new().capture(world).is_empty(), id + " snapshot")
		print("PORT ", id, " P=", expected_starts, " native=", st.native_3d_struct_count, " props=", st.meta.prop_instance_count, " failures=", failed - before)
	screen.queue_free()
	for frame in 3: await get_tree().process_frame

func verify_tech(world, st, id: String, hunter) -> void:
	var orders := preload("res://scripts/units/allied_abilities.gd")
	var sites := []
	var civil := []
	for site in world.buildings:
		if site.building_id.begins_with("RA3_CIV_"):
			civil.append(site)
			check(site.data.garrison_slots == int(Native.data(id).site_types[site.building_id].maxnumberoccupants), id + " garrison capacity")
		if not Native.RA3_TECH.has(site.building_id): continue
		sites.append(site)
		if st != null:
			check(st._struct_nodes.has(site.get_instance_id()), id + " tech model " + site.building_id)
		check(orders.building_capturable(site), id + " tech capture " + site.building_id)
		var engineer = world.spawn_unit("ENGINEER", "ally", site.position + Vector2(48,0))
		var order: String = orders.default_order(engineer, site)
		check(order == "allied_engineer" and orders.use(engineer, order, site), id + " engineer order " + site.building_id)
	if not civil.is_empty():
		var house = civil[0]
		var gi = world.spawn_unit("E1", "ally", house.position + Vector2(60,0))
		var orders_civ := preload("res://scripts/units/civilian_orders.gd")
		orders_civ.enter(gi, house)
		check(house.side == "ally" and house.special.occupants.size() == 1, id + " garrison")
	if sites.is_empty(): return
	for tick in 120:
		await get_tree().physics_frame
		if sites.all(func(site): return site.side == "ally"): break
	var infantry = world.spawn_unit("E1", "ally", hunter.position + Vector2(35,0))
	var ship = world.spawn_unit("DEST", "ally", hunter.position + Vector2(60,0))
	var aircraft = world.spawn_unit("BEAG", "ally", hunter.position + Vector2(85,0))
	var checked_vet := false
	for site in sites:
		check(site.side == "ally", id + " engineer arrival " + site.building_id)
		if site.building_id == "RA3_VETERANCY":
			if not checked_vet:
				checked_vet = true
				var ally_base = world.buildings.filter(func(b): return b.side == "ally" and world.actor_alive(b))[0]
				var recruit = world.spawn_unit("MTNK", "ally", ally_base.position + Vector2(80, 80), ally_base)
				check(recruit != null and recruit.veteran_level >= 1, id + " veterancy promotion lvl=" + str(recruit.veteran_level if recruit != null else -1))
			continue
		for actor in [hunter, infantry, ship, aircraft]:
			actor.hp = actor.max_hp * 0.5
		site.special.ra3_restore_elapsed = 0.0
		preload("res://scripts/world/civilian_sites.gd").restore_ra3_units(site, 1.0)
		var recipient = {"RA3_HOSPITAL":infantry, "RA3_GARAGE":hunter, "RA3_SHIPYARD":ship, "RA3_AIRPORT":aircraft}[site.building_id]
		for actor in [hunter, infantry, ship, aircraft]:
			check(is_equal_approx(actor.hp / actor.max_hp, 0.52 if actor == recipient else 0.5), id + " heal " + site.building_id + " " + actor.unit_id)

