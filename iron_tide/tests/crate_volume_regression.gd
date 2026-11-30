extends Node
## Verifies physical collision volume, grounded entity depth, contact-edge pickup,
## and instant tick response for both campaign cash crates and expedition black box.

const CrateVolume = preload("res://scripts/world/crate_volume.gd")
const Hollywood = preload("res://scripts/world/hollywood_mission.gd")
const HeadGames = preload("res://scripts/world/head_games.gd")
const AlliedFinale = preload("res://scripts/world/allied_finale.gd")
const FieldCrate = preload("res://scripts/expedition/field_crate.gd")
const FieldMissions = preload("res://scripts/expedition/field_missions.gd")

var failures := 0
var passed := 0

func check(ok: bool, label: String, detail = "") -> void:
	if ok:
		passed += 1
	else:
		failures += 1
		print("FAIL: ", label, " | ", detail)

func _ready() -> void:
	call_deferred("_run")

func _run() -> void:
	var tree := get_tree()
	BattleRequest.configure_skirmish("ra2", {
		"map_layout": "yr_arena",
		"difficulty": 1,
		"player_country": "美国",
		"enemy_country": "苏俄",
		"starting_funds": 10000,
		"fog_of_war": true,
	})
	var screen = load("res://scenes/battle.tscn").instantiate()
	add_child(screen)
	await tree.process_frame
	await tree.process_frame
	var world = screen.battle
	world.fog.rebuild()

	await _test_cash_crate_volume_and_contact(world, tree)
	await _test_head_games_and_finale_instant_edge_pickup(world, tree)
	await _test_expedition_black_box_volume(world, tree)

	screen.queue_free()
	await tree.process_frame
	print("CRATE_VOLUME_REGRESSION passed=", passed, " failures=", failures)
	tree.quit(failures)

func _test_cash_crate_volume_and_contact(world, tree: SceneTree) -> void:
	# Place a cash crate on open walkable ground near player start.
	var anchor: Vector2 = world.path_service.nearest_reachable(world.player_start() + Vector2(220, 0), world.player_start(), false, 10)
	var tile_center := (Vector2((anchor / 55.0).floor()) + Vector2.ONE * 0.5) * 55.0
	world.allied_state.hollywood = {"briefing": false, "shot": 1, "phase": 1, "remaining": 0, "crates": [tile_center]}
	Hollywood.collect_cash_crates(world, world.allied_state.hollywood)
	await tree.physics_frame

	var host: Node = world.get_node_or_null("CashCrates_hollywood")
	check(host != null and host.get_child_count() == 1, "hollywood cash crate spawns physical node")
	var body = host.get_child(0) if host != null and host.get_child_count() > 0 else null
	check(body is StaticBody2D and body.collision_layer == 4, "cash crate is StaticBody2D on obstacle layer 4")
	check(body.z_as_relative == false and body.z_index == DepthLayers.entity_z(tile_center, world.map_size),
		"visible cash crate uses grounded entity depth instead of WORLD_HUD", [body.z_index, DepthLayers.WORLD_HUD])

	# Non-collecting enemy infantry moving straight across the crate hits solid volume instead of ghosting through center.
	var enemy = world.spawn_unit("E2", "enemy", tile_center - Vector2(36, 0))
	enemy.set_fire_stance("none")
	var min_dist := INF
	for _i in 35:
		enemy.velocity = Vector2(180, 0)
		enemy.move_and_slide()
		min_dist = minf(min_dist, enemy.position.distance_to(tile_center))
		await tree.physics_frame
	check(min_dist >= CrateVolume.SOLID_RADIUS + enemy.radius - 2.5,
		"non-collecting unit is blocked by cash crate solid core instead of walking through center", min_dist)
	enemy.queue_free()

	# Allied tank positioned in adjacent cell (outside tile_center's 55x55 cell!) but touching crate edge collects immediately.
	var tank = world.spawn_unit("MTNK", "ally", tile_center + Vector2(33.0, 0.0))
	tank.set_fire_stance("none")
	check(Vector2i((tank.position / 55.0).floor()) != Vector2i((tile_center / 55.0).floor()),
		"test setup places tank center in adjacent cell outside crate cell")
	check(CrateVolume.touches(tank, tile_center),
		"tank at 33px touches crate volume (22 + radius)", [tank.radius, CrateVolume.PICKUP_RADIUS])
	var funds_before: float = world.funds
	Hollywood.collect_cash_crates(world, world.allied_state.hollywood)
	check(world.allied_state.hollywood.crates.is_empty() and is_equal_approx(world.funds, funds_before + Hollywood.CASH_REWARD),
		"adjacent-cell tank touching crate silhouette immediately collects hollywood cash crate")
	await tree.process_frame
	check(world.get_node_or_null("CashCrates_hollywood") == null, "collected cash crate cleans up its collision node")
	tank.queue_free()
	world.allied_state.erase("hollywood")

func _test_head_games_and_finale_instant_edge_pickup(world, tree: SceneTree) -> void:
	var anchor: Vector2 = world.path_service.nearest_reachable(world.player_start() + Vector2(260, 120), world.player_start(), false, 10)
	var crate_pos := (Vector2((anchor / 55.0).floor()) + Vector2.ONE * 0.5) * 55.0

	# HeadGames: pickup runs before the 0.5s field_events poll gate and accepts edge contact.
	world.allied_state.head_field_poll = 0.45
	world.allied_state.head_grinder_crates = {"sw": crate_pos}
	var tank = world.spawn_unit("HTNK", "ally", crate_pos + Vector2(33.0, 0.0))
	tank.set_fire_stance("none")
	var funds_before: float = world.funds
	HeadGames.field_events(world, 0.016)
	check(world.allied_state.head_grinder_crates.is_empty() and is_equal_approx(world.funds, funds_before + HeadGames.GRINDER_CASH),
		"head_games collects cash crate on edge contact on first physics frame without 0.5s lag")
	tank.queue_free()
	world.allied_state.erase("head_grinder_crates")
	world.allied_state.erase("head_field_poll")

	# AlliedFinale: pickup runs before 0.12s throttle and accepts edge contact across cell edge.
	var tile_key := Vector2i((crate_pos / 55.0).floor())
	world.allied_state.allied_finale = {
		"media_stage": 0,
		"elapsed": 0.0,
		"retail_superweapons_applied": true,
		"cash_crates": {tile_key: crate_pos},
	}
	var tank2 = world.spawn_unit("MTNK", "ally", crate_pos + Vector2(33.0, 0.0))
	tank2.set_fire_stance("none")
	funds_before = world.funds
	AlliedFinale.tick(world, 0.016)
	check(world.allied_state.allied_finale.cash_crates.is_empty() and is_equal_approx(world.funds, funds_before + AlliedFinale.SOLO_CRATE_MONEY),
		"allied_finale collects cash crate on edge contact on first physics frame without 0.12s lag")
	tank2.queue_free()
	world.allied_state.erase("allied_finale")
	await tree.process_frame

func _test_expedition_black_box_volume(world, tree: SceneTree) -> void:
	var anchor: Vector2 = world.path_service.nearest_reachable(world.player_start() + Vector2(200, -140), world.player_start(), false, 10)
	world.allied_state.expedition_task = {"origin": world.player_start()}
	var missions := FieldMissions.new()
	missions.world = world
	var objective := {"id": "test_box", "kind": "box", "phase": "open", "done": false, "failed": false, "position": anchor, "cargo": anchor, "depot": world.player_start(), "pulse": 0.0}
	var crate := FieldCrate.new()
	crate.setup(missions, objective)
	world.add_child(crate)
	await tree.physics_frame

	check(crate is StaticBody2D and crate.collision_layer == 4 and crate.position == anchor,
		"ground black box has active solid collision body at cargo position")
	check(crate.z_as_relative == false and crate.z_index == DepthLayers.entity_z(anchor, world.map_size),
		"visible ground black box sorts in entity depth band", [crate.z_index, DepthLayers.entity_z(anchor, world.map_size)])

	# Far infantry at 95px must NOT pick up the black box.
	var far = world.spawn_unit("E1", "ally", anchor + Vector2(95.0, 0.0))
	far.set_fire_stance("none")
	crate._physics_process(0.016)
	check(objective.phase == "open" and not far.special.has("field_box"), "far infantry at 95px does not pick up black box")
	far.queue_free()

	# Non-collecting enemy infantry cannot walk straight through ground black box center.
	var enemy = world.spawn_unit("E2", "enemy", anchor - Vector2(36.0, 0.0))
	enemy.set_fire_stance("none")
	var min_dist := INF
	for _i in 35:
		enemy.velocity = Vector2(180, 0)
		enemy.move_and_slide()
		min_dist = minf(min_dist, enemy.position.distance_to(anchor))
		await tree.physics_frame
	check(min_dist >= CrateVolume.SOLID_RADIUS + enemy.radius - 2.5,
		"enemy infantry is physically blocked by ground black box solid core", min_dist)
	enemy.queue_free()

	# Allied infantry touching visible edge (22 + radius - 2 = ~27px) collects immediately.
	var collector = world.spawn_unit("E1", "ally", anchor + Vector2(FieldMissions.BOX_HALF_WIDTH + 5.0, 0.0))
	collector.set_fire_stance("none")
	crate._physics_process(0.016)
	check(objective.phase == "carry" and collector.special.get("field_box", "") == "test_box",
		"infantry touching black box outer edge picks it up immediately")
	check(crate.collision_layer == 0 and crate.z_index == DepthLayers.WORLD_HUD,
		"carried black box disables ground collision and renders above holder")

	# Dropping black box re-enables ground solid body (with drop cooldown on former carrier).
	missions.drop_box(objective, collector)
	collector.special.field_box_dropped = true
	crate._physics_process(0.016)
	check(objective.phase == "open" and crate.collision_layer == 4,
		"dropped black box reactivates solid ground collision body")
	collector.queue_free()
	crate.queue_free()
	world.allied_state.erase("expedition_task")
