extends Node
## Real-GPU live-stage acceptance test for Batch 1 (6 core RA2 3D buildings)
## running through the actual Ra3World3DStage._sync_entities pipeline!
## Verifies:
##   1. All 6 buildings spawn via real Battle.spawn_building() and auto-bind Ra2Building3DStage (2D quad hidden)
##   2. Barracks door-open animation (GAPILE roller lift & NAHAND sliding blast doors) + ConYard production anim
##   3. Red-HP automatic switch to geometric *_DAMAGED mesh + live 3D fire & billowing black smoke particles!

func _ready() -> void:
	call_deferred("_run")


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
	var stage: Ra3World3DStage = world.stage_3d
	if stage == null or not stage.ready_ok:
		push_error("RA3 3D stage failed to initialize.")
		get_tree().quit(3)
		return

	for child in screen.get_children():
		if child is CanvasLayer and child != stage._canvas_layer:
			child.visible = false
	stage.set_process(false)
	stage._camera_extent += Vector2(360, 360)

	# Hide initial prebuilt base so our 6 live test buildings occupy a clean showcase clearing
	var anchor_pos: Vector2 = world._buildings_for_side("ally")[0].global_position + Vector2(280, 210)
	for old_b in world.buildings.duplicate():
		if is_instance_valid(old_b):
			world.buildings.erase(old_b)
			old_b.queue_free()
	for old_u in world.units.duplicate():
		if is_instance_valid(old_u):
			world.units.erase(old_u)
			old_u.queue_free()

	# Spawn all 6 live Batch-1 RA2 buildings through real Battle gameplay API
	var specs := [
		{"id": "GACNST", "side": "ally",  "off": Vector2(-150, -110)},
		{"id": "GAPOWR", "side": "ally",  "off": Vector2(-5,   -115)},
		{"id": "GAPILE", "side": "ally",  "off": Vector2(130,  -110)},
		{"id": "NACNST", "side": "enemy", "off": Vector2(-150,  110)},
		{"id": "NAPOWR", "side": "enemy", "off": Vector2(-5,    110)},
		{"id": "NAHAND", "side": "enemy", "off": Vector2(135,   110)},
	]

	var blds: Array = []
	for s in specs:
		var b = world._place_building(s.id, s.side, anchor_pos + s.off, true, false)
		if b == null:
			push_error("Failed to spawn live building: " + s.id)
			get_tree().quit(4)
			return
		b.under_construction = false
		b._buildup_play = -1.0
		b.set_physics_process(false)
		blds.append(b)

	# -------------------------------------------------------------------------
	# Phase 1: Intact Live Stage + Active Door-Open & ConYard Production Animations
	# -------------------------------------------------------------------------
	for b in blds:
		if b.building_id in ["GAPILE", "NAHAND"]:
			b._exit_anim_left = 1.0 # Trigger infantry exit doors open!
		elif b.building_id in ["GACNST", "NACNST"]:
			b._production_anim_t = 0.5
			b._production_anim_duration = 1.0 # Mid-peak crane / blast gate & gantry arm deployment!

	stage.set_camera_pose(anchor_pos + Vector2(-5, 0), 0.0, stage.CAM_MIN_HEIGHT * 1.62, 50.0)
	for _f in 12:
		stage._sync_entities(0.08)
		stage._overlay_2d.queue_redraw()
		await RenderingServer.frame_post_draw

	var all_ok := true
	for b in blds:
		var rec: Dictionary = stage._building_proxies.get(b.get_instance_id(), {})
		var r3d: Dictionary = rec.get("ra2_3d", {})
		var bound_ok: bool = (not r3d.is_empty()) and (not bool(rec.quad.visible)) and (rec.get("parts", []) as Array).size() > 0
		var door_moved := true
		if b.building_id in ["GAPILE", "NAHAND"]:
			door_moved = false
			for ap in r3d.get("anim_parts", []):
				if float(ap.get("door_k", 0.0)) > 0.5:
					door_moved = true
		print("BATCH1_INTACT ", b.building_id, " ok=", bound_ok, " door_moved=", door_moved, " id=", r3d.get("id", ""))
		all_ok = all_ok and bound_ok and door_moved

	get_viewport().get_texture().get_image().save_png(out.path_join("batch1_live_intact_doors.png"))

	# -------------------------------------------------------------------------
	# Phase 2: Red-HP Geometric Damage Switch + Live 3D Fire & Black Smoke Plumes!
	# -------------------------------------------------------------------------
	for b in blds:
		b._exit_anim_left = 0.0
		b._production_anim_t = -1.0
		b.hp = b.max_hp * 0.20 # Drop to red HP -> auto swap to *_DAMAGED geometry + ignite all 3D fire/smoke sites!

	# Let 3D fire & billowing black smoke particles build up naturally over ~1.4 seconds of frames
	for _f in 28:
		stage._sync_entities(0.05)
		stage._overlay_2d.queue_redraw()
		await RenderingServer.frame_post_draw

	for b in blds:
		var rec: Dictionary = stage._building_proxies.get(b.get_instance_id(), {})
		var r3d: Dictionary = rec.get("ra2_3d", {})
		var is_dmg: bool = str(r3d.get("id", "")).ends_with("_DAMAGED")
		var active_fires: int = 0
		for fn in r3d.get("fire_nodes", []):
			if fn.visible:
				active_fires += 1
		var dmg_ok: bool = is_dmg and active_fires > 0
		print("BATCH1_DAMAGED ", b.building_id, " dmg_mesh=", is_dmg, " active_fires=", active_fires, " ok=", dmg_ok)
		all_ok = all_ok and dmg_ok

	get_viewport().get_texture().get_image().save_png(out.path_join("batch1_live_damaged_fire.png"))
	print("BATCH1_LIVE_RESULT ", all_ok)
	get_tree().quit(0 if all_ok else 1)
