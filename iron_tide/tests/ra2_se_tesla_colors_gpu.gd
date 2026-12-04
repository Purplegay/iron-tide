extends Node
## Real-GPU live-stage acceptance test verifying:
##   1. Batch 1 unified SE orientation (aligned with native RA3 structures) + 3x2 footprint poly alignment
##      + 6 distinct live house colors (Blue / Red / Green / Orange / Purple / Cyan)
##   2. Live TESLA Coil 3D crackling arcs + orb spark burst + real ElectricBolt attack lightning
##      anchored directly to the 3D chrome discharge sphere (plus ATESLA prism laser beam!)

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

	# -------------------------------------------------------------------------
	# Shot 1: Batch 1 Unified SE Orientation + 6 Distinct Live House Colors!
	# -------------------------------------------------------------------------
	var b1_specs := [
		{"id": "GACNST", "side": "ally",  "off": Vector2(-165, -110), "col": Color(0.24, 0.56, 1.0)},  # Allied Blue
		{"id": "GAPOWR", "side": "ally",  "off": Vector2(-5,   -115), "col": Color(0.18, 0.84, 0.36)}, # Iraq Green
		{"id": "GAPILE", "side": "ally",  "off": Vector2(140,  -110), "col": Color(0.68, 0.28, 0.96)}, # Korea Purple
		{"id": "NACNST", "side": "enemy", "off": Vector2(-165,  115), "col": Color(0.92, 0.20, 0.20)}, # Soviet Red
		{"id": "NAPOWR", "side": "enemy", "off": Vector2(12,    115), "col": Color(0.98, 0.58, 0.14)}, # Libya Orange
		{"id": "NAHAND", "side": "enemy", "off": Vector2(155,   115), "col": Color(0.14, 0.84, 0.88)}, # France Cyan
	]
	var b1: Array = []
	for s in b1_specs:
		var b = world._place_building(s.id, s.side, anchor_pos + s.off, true, false)
		b.under_construction = false
		b._buildup_play = -1.0
		b.set_process(false)
		b.set_physics_process(false)
		b._col = s.col
		b1.append(b)
	# Highlight GAPILE (3x2 SE-rotated) so logic footprint ring is drawn for visual verification!
	world.selected_building = b1[2]
	stage.set_camera_pose(anchor_pos + Vector2(-5, 0), 0.0, stage.CAM_MIN_HEIGHT * 1.62, 50.0)
	for _f in 10:
		stage._sync_entities(0.06)
		stage._overlay_2d.queue_redraw()
		await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(out.path_join("batch1_se_multicolor.png"))

	# Clear Batch 1 before Shot 2
	world.selected_building = null
	for b in b1:
		world.buildings.erase(b)
		b.queue_free()
	for _f in 2:
		stage._sync_entities(0.03)
		await RenderingServer.frame_post_draw

	# -------------------------------------------------------------------------
	# Shot 2: Live TESLA 3D Crackling Arcs + Real Attack ElectricBolt & ATESLA Laser
	# -------------------------------------------------------------------------
	var tesla = world._place_building("TESLA", "enemy", anchor_pos + Vector2(-88, 35), true, false)
	var atesla = world._place_building("ATESLA", "ally", anchor_pos + Vector2(-88, -62), true, false)
	var tgt_a = world._place_building("GAPILL", "ally", anchor_pos + Vector2(92, 42), true, false)
	var tgt_b = world._place_building("NALASR", "enemy", anchor_pos + Vector2(92, -56), true, false)
	for b in [tesla, atesla, tgt_a, tgt_b]:
		b.under_construction = false
		b._buildup_play = -1.0
		b.set_process(false)
		b.set_physics_process(false)
	tesla._col = Color(0.92, 0.20, 0.20)
	atesla._col = Color(0.24, 0.56, 1.0)
	tgt_a._col = Color(0.18, 0.84, 0.36)
	tgt_b._col = Color(0.98, 0.58, 0.14)

	stage.set_camera_pose(anchor_pos + Vector2(0, -10), 0.0, stage.CAM_MIN_HEIGHT * 1.15, 48.0)
	for _f in 6:
		stage._sync_entities(0.05)
		await RenderingServer.frame_post_draw

	# Activate Tesla Coil windup + fire burst and spawn real ElectricBolt & Prism Laser Beam!
	tesla.special["coil_windup"] = {"left": 0.05}
	tesla._cd = 1.5
	atesla._anim_state = "special"
	atesla._cd = 1.5
	tgt_b._turret_art.angle = (atesla.global_position - tgt_b.global_position).angle()

	var bolt = Effects.spawn_beam(tesla.global_position, tgt_a.global_position, Color(0.45, 0.82, 1.0), "yr_bolt", 3.4, 0.8, Effects.Looks.current(tesla, true))
	Effects.bind_stage(bolt, tesla, tgt_a, world)
	if bolt is Effects.ElectricBolt:
		bolt.coil_id = tesla.get_instance_id()
		bolt.sight_from = tesla.global_position
		bolt.sight_to = tgt_a.global_position

	var prism_beam = Effects.spawn_beam(atesla.global_position, tgt_b.global_position, Color(0.75, 0.94, 1.0), "laser", 4.2, 0.8, Effects.Looks.current(atesla, true))
	Effects.bind_stage(prism_beam, atesla, tgt_b, world)

	for _f in 8:
		stage._sync_entities(0.04)
		stage._overlay_2d.queue_redraw()
		await RenderingServer.frame_post_draw

	var trec: Dictionary = stage._building_proxies.get(tesla.get_instance_id(), {})
	var tr3d: Dictionary = trec.get("ra2_3d", {})
	var orb_w: Vector3 = Ra2Building3DStage.muzzle_world_pos(tr3d)
	var orb_scr: Vector2 = preload("res://scripts/world/ra3_stage_feedback.gd").coil_screen_point(stage, tesla.get_instance_id())
	var trig: Dictionary = tr3d.get("tesla_rig", {})
	var arcs_vis: bool = (not trig.is_empty()) and bool((trig.node as MeshInstance3D).visible)
	var ok: bool = orb_w.is_finite() and orb_scr.is_finite() and arcs_vis
	print("SE_TESLA_CHECK orb_w=", orb_w, " orb_scr=", orb_scr, " arcs_vis=", arcs_vis, " ok=", ok)

	get_viewport().get_texture().get_image().save_png(out.path_join("tesla_prism_live_attack.png"))
	get_tree().quit(0 if ok else 5)
