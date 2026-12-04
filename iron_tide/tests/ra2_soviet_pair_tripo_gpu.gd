extends Node
## Isolated real-GPU acceptance test for Tripo PBR NAHAND (Soviet Barracks) & NAWEAP (Soviet War Factory):
## 1. Red & Blue live dynamic team colors + SE orientation + completed War Factory industrial roof & gantry crane
## 2. Live door opening on BOTH NAHAND (double bunker doors) & NAWEAP (slanted twin blast doors + rolling roof crane)
## 3. Universal 3D construction rise-up & reverse sell dismantle animations
## 4. <=50% HP battle-damaged variants (tilted Conscript statue, twisted roof crane, 3D fire/smoke)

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
	cfg.country = "苏俄"
	cfg.enemy_country = "美国"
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
	stage._camera_extent += Vector2(420, 420)

	var anchor: Vector2 = world._buildings_for_side("ally")[0].global_position + Vector2(260, 200)
	for old_b in world.buildings.duplicate():
		if is_instance_valid(old_b):
			world.buildings.erase(old_b)
			old_b.queue_free()
	for old_u in world.units.duplicate():
		if is_instance_valid(old_u):
			world.units.erase(old_u)
			old_u.queue_free()

	# Place Red pair (left) & Blue pair (right)
	var specs := [
		{"id": "NAWEAP", "off": Vector2(-115, -35), "col": Color(0.92, 0.18, 0.16)},
		{"id": "NAHAND", "off": Vector2(-115,  95), "col": Color(0.92, 0.18, 0.16)},
		{"id": "NAWEAP", "off": Vector2(  95, -35), "col": Color(0.20, 0.54, 1.00)},
		{"id": "NAHAND", "off": Vector2(  95,  95), "col": Color(0.20, 0.54, 1.00)},
	]
	var blds: Array = []
	for s in specs:
		var b = world._place_building(s.id, "ally", anchor + s.off, true, false)
		b.under_construction = false
		b._buildup_play = -1.0
		b.set_process(false)
		b.set_physics_process(false)
		b._col = s.col
		blds.append(b)

	# Shot 1: Closed doors, Red vs Blue, SE orientation + completed roof
	stage.set_camera_pose(anchor + Vector2(-10, 20), 0.0, stage.CAM_MIN_HEIGHT * 1.48, 48.0)
	for _f in 8:
		stage._sync_entities(0.05)
		stage._overlay_2d.queue_redraw()
		await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(out.path_join("s1_closed_colors.png"))

	var w_rec: Dictionary = stage._building_proxies.get(blds[0].get_instance_id(), {})
	var h_rec: Dictionary = stage._building_proxies.get(blds[1].get_instance_id(), {})
	var w_gl: Node3D = w_rec.ra2_3d.part_holders.get("gate_l")
	var w_rc: Node3D = w_rec.ra2_3d.part_holders.get("roof_crane")
	var h_dl: Node3D = h_rec.ra2_3d.part_holders.get("door_l")
	var w_gl_closed := w_gl.position.x if w_gl != null else 0.0
	var w_rc_closed := w_rc.position.z if w_rc != null else 0.0
	var h_dl_closed := h_dl.position.x if h_dl != null else 0.0

	# Shot 2: Red NAWEAP opens FRONT blast doors (ground tank exit) + Blue NAWEAP flips open ROOF hatches (aircraft Kirov exit!)
	blds[0]._exit_air = false
	blds[0]._exit_anim_left = 1.6
	blds[1]._exit_air = false
	blds[1]._exit_anim_left = 1.6
	blds[2]._exit_air = true
	blds[2]._exit_anim_left = 1.6
	blds[3]._exit_air = false
	blds[3]._exit_anim_left = 1.6
	stage.set_camera_pose(anchor + Vector2(-5, 24), 0.0, stage.CAM_MIN_HEIGHT * 1.38, 46.0)
	for _f in 20:
		stage._sync_entities(0.08)
		stage._overlay_2d.queue_redraw()
		await RenderingServer.frame_post_draw
	var w_gl_open := w_gl.position.x if w_gl != null else 0.0
	var w_rc_open := w_rc.position.z if w_rc != null else 0.0
	var h_dl_open := h_dl.position.x if h_dl != null else 0.0
	var b2_rl: Node3D = stage._building_proxies[blds[2].get_instance_id()].ra2_3d.part_holders.get("roof_door_l")
	var b2_gl: Node3D = stage._building_proxies[blds[2].get_instance_id()].ra2_3d.part_holders.get("gate_l")
	var roof_open_rad := absf(b2_rl.rotation.z) if b2_rl != null else 0.0
	var air_front_stays_closed := absf(b2_gl.position.x) < 1.0 if b2_gl != null else false
	var doors_ok := (absf(w_gl_open - w_gl_closed) > 12.0) and (absf(w_rc_open - w_rc_closed) > 35.0) and (absf(h_dl_open - h_dl_closed) > 4.5) and (roof_open_rad > 1.45) and air_front_stays_closed
	get_viewport().get_texture().get_image().save_png(out.path_join("s2_doors_open.png"))

	# Shot 3: Construction animation on Blue NAHAND (50% buildup) + Sell animation on Blue NAWEAP!
	for b in blds:
		b._exit_anim_left = 0.0
		b._exit_air = false
	blds[3]._buildup_play = GameData.ra2_buildup_seconds() * 0.48
	stage.set_camera_pose(anchor + Vector2(95, 25), 0.0, stage.CAM_MIN_HEIGHT * 1.15, 46.0)
	for _f in 6:
		stage._sync_entities(0.06)
		await RenderingServer.frame_post_draw
	var h_blue_root: Node3D = stage._building_proxies[blds[3].get_instance_id()].ra2_3d.root
	var build_scale_ok := h_blue_root.scale.y < float(stage._building_proxies[blds[3].get_instance_id()].ra2_3d.scale_factor) * 0.95
	var sold_proxy_rec: Dictionary = stage._building_proxies.get(blds[2].get_instance_id(), {})
	blds[2].retire_sold()
	world.buildings.erase(blds[2])
	var sell_ok := bool(sold_proxy_rec.get("sold_anim", false))
	# Advance ~0.36s so sell reverse dismantle scan-line is clearly visible mid-retract!
	await get_tree().create_timer(0.36).timeout
	stage._sync_entities(0.016)
	stage._overlay_2d.queue_redraw()
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(out.path_join("s3_build_sell.png"))

	# Shot 4: Damaged Red NAWEAP + NAHAND (<=50% HP)
	blds[0].hp = blds[0].max_hp * 0.30
	blds[1].hp = blds[1].max_hp * 0.30
	stage.set_camera_pose(anchor + Vector2(-105, 28), 0.0, stage.CAM_MIN_HEIGHT * 1.15, 46.0)
	for _f in 22:
		stage._sync_entities(0.06)
		stage._overlay_2d.queue_redraw()
		await RenderingServer.frame_post_draw
	var wd_ok := str(stage._building_proxies[blds[0].get_instance_id()].ra2_3d.get("id", "")) == "NAWEAP_DAMAGED"
	var hd_ok := str(stage._building_proxies[blds[1].get_instance_id()].ra2_3d.get("id", "")) == "NAHAND_DAMAGED"
	get_viewport().get_texture().get_image().save_png(out.path_join("s4_damaged.png"))

	var ok := doors_ok and build_scale_ok and sell_ok and wd_ok and hd_ok
	print("SOVIET_PAIR_CHECK ok=%s doors=%s (w_gate=%.1f w_crane=%.1f h_door=%.1f) build=%s sell=%s dmg=(%s,%s)" % [
		str(ok), str(doors_ok), absf(w_gl_open - w_gl_closed), absf(w_rc_open - w_rc_closed), absf(h_dl_open - h_dl_closed),
		str(build_scale_ok), str(sell_ok), str(wd_ok), str(hd_ok)
	])
	get_tree().quit(0 if ok else 4)
