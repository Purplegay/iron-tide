extends Node
## Real-GPU live-stage acceptance test for Batch 2 (6 core Allied & Soviet RA2 defenses):
##   Allied: ATESLA (Prism Tower), GAPILL (Pillbox), NASAM (Patriot Missile)
##   Soviet: TESLA (Tesla Coil), NALASR (Sentry Gun), NAFLAK (Flak Cannon)
## Verifies:
##   1. Live Battle placement + Ra2Building3DStage binding (2D quad & 2D turret quad hidden)
##   2. Real-time defense animations: turret tracking yaw, firing recoil + muzzle flash,
##      Tesla Coil coil_windup arc spin + charge glow, Prism Tower prism spin + charge pulse
##   3. Red-HP automatic switch to geometric *_DAMAGED mesh + 3D fire & black smoke plumes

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
	world.set_process(false)
	world.set_physics_process(false)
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

	var anchor_pos: Vector2 = world._buildings_for_side("ally")[0].global_position + Vector2(280, 210)
	for old_b in world.buildings.duplicate():
		if is_instance_valid(old_b):
			world.buildings.erase(old_b)
			old_b.queue_free()
	for old_u in world.units.duplicate():
		if is_instance_valid(old_u):
			world.units.erase(old_u)
			old_u.queue_free()

	# Spawn all 6 live Batch-2 RA2 defenses in two crisp rows (Allied back row, Soviet front row)
	var specs := [
		{"id": "ATESLA", "side": "ally",  "off": Vector2(-95, -68), "yaw": 0.0},
		{"id": "NASAM",  "side": "ally",  "off": Vector2(0,   -68), "yaw": 1.25},
		{"id": "GAPILL", "side": "ally",  "off": Vector2(95,  -68), "yaw": 2.1},
		{"id": "TESLA",  "side": "enemy", "off": Vector2(-95,  68), "yaw": 0.0},
		{"id": "NALASR", "side": "enemy", "off": Vector2(0,    68), "yaw": 0.85},
		{"id": "NAFLAK", "side": "enemy", "off": Vector2(95,   68), "yaw": 2.35},
	]

	var blds: Array = []
	for s in specs:
		var b = world._place_building(s.id, s.side, anchor_pos + s.off, true, false)
		if b == null:
			push_error("Failed to spawn defense: " + s.id)
			get_tree().quit(4)
			return
		b.under_construction = false
		b._buildup_play = -1.0
		b.set_process(false)
		b.set_physics_process(false)
		blds.append(b)

	# -------------------------------------------------------------------------
	# Phase 1: Intact Defenses with Active Turret Tracking, Recoil & Charge FX
	# -------------------------------------------------------------------------
	stage.set_camera_pose(anchor_pos, 0.0, stage.CAM_MIN_HEIGHT * 1.12, 48.0)
	for i in blds.size():
		var b = blds[i]
		var yaw_target: float = float(specs[i].yaw)
		if b._turret_art != null and not b._turret_art.art.is_empty():
			b._turret_art.angle = yaw_target
		b._cd = 0.0
	# Warm up bindings for a few frames
	for _f in 6:
		stage._sync_entities(0.05)
		await RenderingServer.frame_post_draw

	# Trigger active combat states: charge windup, prism special pulse, and simultaneous fire recoil!
	for i in blds.size():
		var b = blds[i]
		if not is_instance_valid(b):
			push_error("Defense freed before Phase 1: " + str(specs[i].id))
			get_tree().quit(6)
			return
		if b.building_id == "TESLA":
			b.special["coil_windup"] = {"left": 0.08}
		elif b.building_id == "ATESLA":
			b._anim_state = "special"
		elif b.building_id == "GAPILL":
			b.attack_target = blds[3] # Aim directly at Soviet Tesla Coil
		b._cd = 1.2 # Triggers fire_kick recoil + muzzle flash burst!

	for _f in 4:
		stage._sync_entities(0.03)
		stage._overlay_2d.queue_redraw()
		await RenderingServer.frame_post_draw

	var all_ok := true
	for b in blds:
		var rec: Dictionary = stage._building_proxies.get(b.get_instance_id(), {})
		var r3d: Dictionary = rec.get("ra2_3d", {})
		var bound_ok: bool = (not r3d.is_empty()) and (not bool(rec.quad.visible)) and (not bool(rec.tur_quad.visible))
		var anim_ok: bool = (r3d.get("anim_parts", []) as Array).size() > 0
		var kick_val: float = float(r3d.get("fire_kick", 0.0))
		print("BATCH2_INTACT ", b.building_id, " bound=", bound_ok, " anim_parts=", anim_ok, " fire_kick=", snappedf(kick_val, 0.01))
		all_ok = all_ok and bound_ok and anim_ok and (kick_val > 0.3)

	get_viewport().get_texture().get_image().save_png(out.path_join("batch2_defenses_intact_fx.png"))

	# -------------------------------------------------------------------------
	# Phase 2: Red-HP Geometric Damage Switch + 3D Fire & Black Smoke Plumes!
	# -------------------------------------------------------------------------
	for b in blds:
		b.special.erase("coil_windup")
		b._anim_state = "active"
		b.hp = b.max_hp * 0.20

	for _f in 26:
		stage._sync_entities(0.05)
		stage._overlay_2d.queue_redraw()
		await RenderingServer.frame_post_draw

	for b in blds:
		var rec: Dictionary = stage._building_proxies.get(b.get_instance_id(), {})
		var r3d: Dictionary = rec.get("ra2_3d", {})
		var is_dmg: bool = str(r3d.get("id", "")).ends_with("_DAMAGED")
		var active_fires := 0
		for fn in r3d.get("fire_nodes", []):
			if (fn as Node3D).visible:
				active_fires += 1
		print("BATCH2_DAMAGED ", b.building_id, " is_dmg=", is_dmg, " active_fires=", active_fires)
		all_ok = all_ok and is_dmg and active_fires >= 2

	get_viewport().get_texture().get_image().save_png(out.path_join("batch2_defenses_damaged_fire.png"))
	print("BATCH2_LIVE_RESULT ", all_ok)
	get_tree().quit(0 if all_ok else 5)
