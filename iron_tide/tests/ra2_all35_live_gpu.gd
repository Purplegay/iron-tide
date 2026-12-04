extends Node
## Real-GPU full-roster showcase & acceptance test for Batches 3, 4 & 5 (23 newly ported RA2 3D buildings),
## completing all 35 core Allied + Soviet RA2 structures inside Ra3World3DStage!

func _ready() -> void:
	call_deferred("_run")


func _spawn_group(world, anchor: Vector2, specs: Array) -> Array:
	var out: Array = []
	for s in specs:
		var b = world._place_building(s.id, s.side, anchor + s.off, true, false)
		if b == null:
			push_error("Failed to spawn building: " + str(s.id))
			return []
		b.under_construction = false
		b._buildup_play = -1.0
		b.set_process(false)
		b.set_physics_process(false)
		out.append(b)
	return out


func _clear_group(world, blds: Array) -> void:
	for b in blds:
		if is_instance_valid(b):
			world.buildings.erase(b)
			b.queue_free()


func _run() -> void:
	var out := OS.get_environment("IRON_OUT")
	if not OS.get_user_data_dir().contains("CodexIronTideValidation") or out.is_empty() or DisplayServer.get_name() == "headless":
		push_error("Must run under isolated GPU validation with IRON_OUT set.")
		get_tree().quit(2)
		return

	var cfg := GameData.skirmish_default_config()
	cfg.map_layout = "ra3_grinder_gulch"
	cfg.country = "美国"
	cfg.enemy_country = "苏俄"
	cfg.opening = "prebuilt"
	cfg.fog_of_war = false
	BattleRequest.configure_skirmish(MatchRules.EXTENDED, cfg)
	var screen = load("res://scenes/battle.tscn").instantiate()
	add_child(screen)
	for _i in 6:
		await get_tree().physics_frame

	var world = screen.battle
	world.paused = true
	world.set_process(false)
	world.set_physics_process(false)
	var stage: Ra3World3DStage = world.stage_3d
	if stage == null or not stage.ready_ok:
		push_error("RA3 3D stage failed.")
		get_tree().quit(3)
		return

	for child in screen.get_children():
		if child is CanvasLayer and child != stage._canvas_layer:
			child.visible = false
	stage.set_process(false)
	stage._camera_extent += Vector2(460, 460)

	var anchor: Vector2 = world._buildings_for_side("ally")[0].global_position + Vector2(280, 210)
	for old_b in world.buildings.duplicate():
		if is_instance_valid(old_b):
			world.buildings.erase(old_b)
			old_b.queue_free()
	for old_u in world.units.duplicate():
		if is_instance_valid(old_u):
			world.units.erase(old_u)
			old_u.queue_free()

	var all_ok := true

	# Shot 1: Batch 3 (8 Economy / Factory / Radar / Naval)
	var specs_b3 := [
		{"id": "GAREFN", "side": "ally",  "off": Vector2(-240, -120)},
		{"id": "GAWEAP", "side": "ally",  "off": Vector2(-75,  -120)},
		{"id": "GAAIRC", "side": "ally",  "off": Vector2(85,   -120)},
		{"id": "GAYARD", "side": "ally",  "off": Vector2(235,  -120)},
		{"id": "NAREFN", "side": "enemy", "off": Vector2(-240,  125)},
		{"id": "NAWEAP", "side": "enemy", "off": Vector2(-75,   125)},
		{"id": "NARADR", "side": "enemy", "off": Vector2(85,    125)},
		{"id": "NAYARD", "side": "enemy", "off": Vector2(235,   125)},
	]
	var g3 := _spawn_group(world, anchor, specs_b3)
	if g3.size() != specs_b3.size():
		get_tree().quit(4)
		return
	stage.set_camera_pose(anchor, 0.0, stage.CAM_MIN_HEIGHT * 2.15, 50.0)
	for _f in 10:
		stage._sync_entities(0.06)
		stage._overlay_2d.queue_redraw()
		await RenderingServer.frame_post_draw
	for b in g3:
		var rec: Dictionary = stage._building_proxies.get(b.get_instance_id(), {})
		var ok: bool = rec.has("ra2_3d") and (not bool(rec.quad.visible))
		print("ALL35_B3 ", b.building_id, " ok=", ok)
		all_ok = all_ok and ok
	get_viewport().get_texture().get_image().save_png(out.path_join("batch3_economy_factories.png"))
	_clear_group(world, g3)
	for _f in 2:
		stage._sync_entities(0.03)
		await RenderingServer.frame_post_draw

	# Shot 2: Batch 4 & 5 (15 Tech, Support, Grand Cannon & Superweapons)
	var specs_b45 := [
		# Row 1: Allied Tech & Support
		{"id": "GADEPT",   "side": "ally",  "off": Vector2(-250, -185)},
		{"id": "GATECH",   "side": "ally",  "off": Vector2(-120, -185)},
		{"id": "GAGAP",    "side": "ally",  "off": Vector2(0,    -185)},
		{"id": "GASPYSAT", "side": "ally",  "off": Vector2(115,  -185)},
		{"id": "GAOREP",   "side": "ally",  "off": Vector2(245,  -185)},
		# Row 2: Superweapons & Grand Cannon
		{"id": "GTGCAN",   "side": "ally",  "off": Vector2(-250,  0)},
		{"id": "GACSPH",   "side": "ally",  "off": Vector2(-115,  0)},
		{"id": "GAWEAT",   "side": "ally",  "off": Vector2(20,    0)},
		{"id": "NAIRON",   "side": "enemy", "off": Vector2(145,   0)},
		{"id": "NAMISL",   "side": "enemy", "off": Vector2(265,   0)},
		# Row 3: Soviet Tech, Support & Nuclear Reactor
		{"id": "NADEPT",   "side": "enemy", "off": Vector2(-240,  185)},
		{"id": "NATECH",   "side": "enemy", "off": Vector2(-105,  185)},
		{"id": "NACLON",   "side": "enemy", "off": Vector2(20,    185)},
		{"id": "NAPSIS",   "side": "enemy", "off": Vector2(130,   185)},
		{"id": "NANRCT",   "side": "enemy", "off": Vector2(260,   185)},
	]
	var g45 := _spawn_group(world, anchor, specs_b45)
	if g45.size() != specs_b45.size():
		get_tree().quit(5)
		return
	for b in g45:
		if b.building_id == "GTGCAN" and b._turret_art != null and not b._turret_art.art.is_empty():
			b._turret_art.angle = 0.85
			b._cd = 1.4
	stage.set_camera_pose(anchor + Vector2(5, 0), 0.0, stage.CAM_MIN_HEIGHT * 2.55, 50.0)
	for _f in 10:
		stage._sync_entities(0.06)
		stage._overlay_2d.queue_redraw()
		await RenderingServer.frame_post_draw
	for b in g45:
		var rec: Dictionary = stage._building_proxies.get(b.get_instance_id(), {})
		var ok: bool = rec.has("ra2_3d") and (not bool(rec.quad.visible))
		print("ALL35_B45 ", b.building_id, " ok=", ok)
		all_ok = all_ok and ok
	get_viewport().get_texture().get_image().save_png(out.path_join("batch45_tech_superweapons.png"))

	# Verify red-HP damaged variant switch across all 15 in g45
	for b in g45:
		b.hp = b.max_hp * 0.20
	for _f in 6:
		stage._sync_entities(0.05)
		await RenderingServer.frame_post_draw
	for b in g45:
		var rec: Dictionary = stage._building_proxies.get(b.get_instance_id(), {})
		var r3d: Dictionary = rec.get("ra2_3d", {})
		var dmg_ok: bool = str(r3d.get("id", "")).ends_with("_DAMAGED")
		all_ok = all_ok and dmg_ok
	print("ALL35_RESULT ", all_ok)
	get_tree().quit(0 if all_ok else 6)
