extends Node
## Isolated real-GPU acceptance test for Tripo PBR GTGCAN (French Grand Cannon):
## 1. 4 live dynamic house colors (Blue / Red / Yellow / Purple) at distinct 360-deg turret angles
## 2. Close-up before vs mid-firing barrel linear recoil (verifying stationary base, rotating turret, recoiling barrel + muzzle flash)
## 3. <=50% HP battle-damaged variant switch + 3D fire/smoke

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
	cfg.country = "法国"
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

	# Shot 1: 4 live house colors + 4 distinct turret angles
	var specs := [
		{"off": Vector2(-120, -65), "col": Color(0.20, 0.54, 1.00), "ang": 0.45},  # Allied Blue
		{"off": Vector2(  65, -65), "col": Color(0.92, 0.18, 0.16), "ang": 1.40},  # Soviet Red
		{"off": Vector2(-120,  85), "col": Color(0.96, 0.78, 0.16), "ang": -0.55}, # Golden Yellow
		{"off": Vector2(  65,  85), "col": Color(0.66, 0.24, 0.94), "ang": 2.45},  # Yuri Purple
	]
	var cannons: Array = []
	for s in specs:
		var b = world._place_building("GTGCAN", "ally", anchor_pos + s.off, true, false)
		b.under_construction = false
		b._buildup_play = -1.0
		b.set_process(false)
		b.set_physics_process(false)
		b._col = s.col
		if b._turret_art != null:
			b._turret_art.angle = float(s.ang)
		cannons.append(b)

	stage.set_camera_pose(anchor_pos + Vector2(-25, 10), 0.0, stage.CAM_MIN_HEIGHT * 1.15, 48.0)
	for _f in 10:
		stage._sync_entities(0.05)
		stage._overlay_2d.queue_redraw()
		await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(out.path_join("s1_4colors.png"))

	# Inspect rig assertions on cannons[1] (Red Grand Cannon)
	var hero = cannons[1]
	var rec: Dictionary = stage._building_proxies.get(hero.get_instance_id(), {})
	var h: Dictionary = rec.get("ra2_3d", {})
	var holders: Dictionary = h.get("part_holders", {})
	var has_turret := holders.has("turret_gcannon")
	var has_barrel := holders.has("barrel_gcannon")
	var barrel_holder: Node3D = holders.get("barrel_gcannon")
	var turret_holder: Node3D = holders.get("turret_gcannon")
	var barrel_nested := (barrel_holder != null and turret_holder != null and barrel_holder.get_parent() == turret_holder)

	# Shot 2: Tight hero close-up on Blue & Red Grand Cannons matching Tripo inspection scale!
	hero._turret_art.angle = 0.25
	for _f in 10:
		stage._sync_entities(0.08)
		stage._overlay_2d.queue_redraw()
		await RenderingServer.frame_post_draw
	var rest_barrel_x := barrel_holder.position.x if barrel_holder != null else 0.0
	var rest_muzzle := Ra2Building3DStage.muzzle_world_pos(h)
	stage.set_camera_pose(cannons[0].global_position + Vector2(8, 2), 0.0, stage.CAM_MIN_HEIGHT * 0.34, 48.0)
	for _f in 4:
		stage._sync_entities(0.01)
		await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(out.path_join("s2_rest.png"))

	# Shot 3: Trigger live firing recoil on Red Grand Cannon at tight close-up!
	stage.set_camera_pose(hero.global_position + Vector2(12, 4), 0.0, stage.CAM_MIN_HEIGHT * 0.38, 46.0)
	hero._cd = 4.2
	stage._sync_entities(0.016)
	stage._overlay_2d.queue_redraw()
	await RenderingServer.frame_post_draw
	var recoil_barrel_x := barrel_holder.position.x if barrel_holder != null else 0.0
	var recoil_muzzle := Ra2Building3DStage.muzzle_world_pos(h)
	var barrel_delta_x := rest_barrel_x - recoil_barrel_x
	var muzzle_shift := rest_muzzle.distance_to(recoil_muzzle)
	get_viewport().get_texture().get_image().save_png(out.path_join("s3_recoil.png"))

	# Shot 4: Battle-damaged <=50% HP switch on Red Grand Cannon
	hero._cd = 0.0
	hero.hp = hero.max_hp * 0.30
	for _f in 22:
		stage._sync_entities(0.06)
		stage._overlay_2d.queue_redraw()
		await RenderingServer.frame_post_draw
	var dmg_rec: Dictionary = stage._building_proxies.get(hero.get_instance_id(), {})
	var dmg_h: Dictionary = dmg_rec.get("ra2_3d", {})
	var dmg_ok := str(dmg_h.get("id", "")) == "GTGCAN_DAMAGED"
	get_viewport().get_texture().get_image().save_png(out.path_join("s4_damaged.png"))

	var ok := has_turret and has_barrel and barrel_nested and barrel_delta_x > 10.0 and muzzle_shift > 0.5 and dmg_ok
	print("GTGCAN_TRIPO_CHECK ok=%s turret=%s barrel=%s nested=%s recoil_dx=%.2f muzzle_shift=%.2f dmg=%s" % [
		str(ok), str(has_turret), str(has_barrel), str(barrel_nested), barrel_delta_x, muzzle_shift, str(dmg_ok)
	])
	get_tree().quit(0 if ok else 4)
