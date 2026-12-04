extends Node
## Isolated real-GPU acceptance test for Tripo PBR TESLA (Soviet Tesla Coil) & 3D Tesla FX:
## 1. 4-color dynamic faction armor (Red / Blue / Green / Purple) + pure copper & chrome PBR + idle static arcs
## 2. Close-up peak charge-up: 3-ring cascading 3D arcs + coil-to-sphere surges + corona whips + dual spark emitters
## 3. Live ElectricBolt attack anchored to 3D chrome discharge sphere + offline low-power FX shutoff
## 4. <=50% HP battle-damaged tilted TESLA_DAMAGED switch + 2x 3D fire/smoke + tilted ring/sphere arcs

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

	# Place 4 Tesla Coils with 4 distinct house colors
	var specs := [
		{"off": Vector2(-90, -25), "col": Color(0.92, 0.20, 0.20)}, # Soviet Red
		{"off": Vector2(-22, -25), "col": Color(0.22, 0.56, 1.00)}, # Allied Blue
		{"off": Vector2(46,  -25), "col": Color(0.18, 0.84, 0.36)}, # Iraq Green
		{"off": Vector2(114, -25), "col": Color(0.70, 0.28, 0.96)}, # Korea Purple
	]
	var coils: Array = []
	for s in specs:
		var b = world._place_building("TESLA", "enemy", anchor_pos + s.off, true, false)
		b.under_construction = false
		b._buildup_play = -1.0
		b.set_process(false)
		b.set_physics_process(false)
		b._col = s.col
		coils.append(b)

	# Panel 1: 4-color intact powered idle (showing crisp chrome/copper PBR + subtle idle arcs)
	stage.set_camera_pose(anchor_pos + Vector2(12, -25), 0.0, stage.CAM_MIN_HEIGHT * 1.06, 46.0)
	for _f in 8:
		stage._sync_entities(0.05)
		stage._overlay_2d.queue_redraw()
		await RenderingServer.frame_post_draw
	var img1: Image = get_viewport().get_texture().get_image()

	var c0 = coils[0]
	var rec0: Dictionary = stage._building_proxies.get(c0.get_instance_id(), {})
	var h0: Dictionary = rec0.get("ra2_3d", {})
	var pbr_ok: bool = (h0.get("manifest", {}) as Dictionary).has("pbr_albedo_tex")
	var anim_ok: bool = (h0.get("anim_parts", []) as Array).size() > 0
	var trig0: Dictionary = h0.get("tesla_rig", {})
	var rings_ok: bool = (trig0.get("rings", []) as Array).size() == 3

	# Panel 2: Close-up Soviet Red coil at peak charge-up (3-ring cascading arcs + orb corona + sparks)
	c0.special["coil_windup"] = {"left": 0.04}
	c0._cd = 1.4
	stage.set_camera_pose(c0.global_position + Vector2(0, -14), 0.0, stage.CAM_MIN_HEIGHT * 0.72, 42.0)
	for _f in 6:
		stage._sync_entities(0.03)
		stage._overlay_2d.queue_redraw()
		await RenderingServer.frame_post_draw
	var active_arcs_ok: bool = (not trig0.is_empty()) and bool((trig0.node as MeshInstance3D).visible)
	var orb_sparks_ok: bool = (not trig0.is_empty()) and bool((trig0.sparks as CPUParticles3D).emitting)
	var coil_sparks_ok: bool = (not trig0.is_empty()) and trig0.has("coil_sparks") and bool((trig0.coil_sparks as CPUParticles3D).emitting)
	var img2: Image = get_viewport().get_texture().get_image()

	# Panel 3: Live ElectricBolt attack from Red coil -> target Pillbox, while Blue coil is offline (arcs off!)
	var tgt = world._place_building("GAPILL", "ally", anchor_pos + Vector2(85, 55), true, false)
	tgt.under_construction = false
	tgt._buildup_play = -1.0
	tgt.set_process(false)
	tgt.set_physics_process(false)
	tgt._col = Color(0.22, 0.56, 1.00)

	var c1 = coils[1]
	c1._power_warning_visible = true
	var bolt = Effects.spawn_beam(c0.global_position, tgt.global_position, Color(0.45, 0.84, 1.0), "yr_bolt", 3.6, 0.9, Effects.Looks.current(c0, true))
	Effects.bind_stage(bolt, c0, tgt, world)
	if bolt is Effects.ElectricBolt:
		bolt.coil_id = c0.get_instance_id()
		bolt.sight_from = c0.global_position
		bolt.sight_to = tgt.global_position

	stage.set_camera_pose(anchor_pos + Vector2(5, 10), 0.0, stage.CAM_MIN_HEIGHT * 1.10, 46.0)
	for _f in 6:
		stage._sync_entities(0.03)
		stage._overlay_2d.queue_redraw()
		await RenderingServer.frame_post_draw
	var orb_w: Vector3 = Ra2Building3DStage.muzzle_world_pos(h0)
	var orb_scr: Vector2 = preload("res://scripts/world/ra3_stage_feedback.gd").coil_screen_point(stage, c0.get_instance_id())
	var rec1: Dictionary = stage._building_proxies.get(c1.get_instance_id(), {})
	var trig1: Dictionary = (rec1.get("ra2_3d", {}) as Dictionary).get("tesla_rig", {})
	var offline_off_ok: bool = (not trig1.is_empty()) and (not bool((trig1.node as MeshInstance3D).visible)) and (not bool((trig1.sparks as CPUParticles3D).emitting))
	var img3: Image = get_viewport().get_texture().get_image()

	# Panel 4: <=50% HP Battle-Damaged tilted TESLA_DAMAGED with 3D fire/smoke + tilted active arcs!
	c0.hp = c0.max_hp * 0.22
	c0.special["coil_windup"] = {"left": 0.06}
	stage.set_camera_pose(c0.global_position + Vector2(8, -14), 0.0, stage.CAM_MIN_HEIGHT * 0.78, 44.0)
	for _f in 24:
		stage._sync_entities(0.05)
		stage._overlay_2d.queue_redraw()
		await RenderingServer.frame_post_draw
	var drec: Dictionary = stage._building_proxies.get(c0.get_instance_id(), {})
	var dh: Dictionary = drec.get("ra2_3d", {})
	var dmg_ok: bool = str(dh.get("id", "")) == "TESLA_DAMAGED"
	var dmg_fires := 0
	for fn in dh.get("fire_nodes", []):
		if (fn as Node3D).visible:
			dmg_fires += 1
	var dtrig: Dictionary = dh.get("tesla_rig", {})
	var dmg_arcs_ok: bool = (not dtrig.is_empty()) and bool((dtrig.node as MeshInstance3D).visible)
	var img4: Image = get_viewport().get_texture().get_image()

	# Verify selling TESLA plays 3D dismantle, immediately clears Tesla arcs/sparks/fires, and creates zero 2D billboard sale FX!
	var sell_arc_node: MeshInstance3D = dtrig.get("node")
	var sell_orb_sp: CPUParticles3D = dtrig.get("sparks")
	var sell_coil_sp: CPUParticles3D = dtrig.get("coil_sparks")
	c0.retire_sold()
	var sell_meta_ok: bool = c0.has_meta(&"_ra2_3d_sold_anim")
	var sell_arc_cleared: bool = (sell_arc_node != null and not sell_arc_node.visible) and (sell_orb_sp != null and not sell_orb_sp.emitting and not sell_orb_sp.visible) and (sell_coil_sp != null and not sell_coil_sp.emitting and not sell_coil_sp.visible)
	var no2d_sale_ok: bool = get_tree().get_nodes_in_group(&"building_sale_visuals").is_empty()

	# Stitch 4 shots into 1 single crisp 2x2 verification sheet
	var w: int = img1.get_width()
	var h: int = img1.get_height()
	var hw: int = w / 2
	var hh: int = h / 2
	var sheet := Image.create(w, h, false, Image.FORMAT_RGBA8)
	var imgs: Array[Image] = [img1, img2, img3, img4]
	var offsets := [Vector2i(0, 0), Vector2i(hw, 0), Vector2i(0, hh), Vector2i(hw, hh)]
	for i in 4:
		var im: Image = imgs[i]
		im.convert(Image.FORMAT_RGBA8)
		im.resize(hw, hh, Image.INTERPOLATE_LANCZOS)
		sheet.blit_rect(im, Rect2i(0, 0, hw, hh), offsets[i])
	sheet.save_png(out.path_join("tesla_tripo_2x2.png"))

	var ok: bool = pbr_ok and anim_ok and rings_ok and active_arcs_ok and orb_sparks_ok and coil_sparks_ok and orb_w.is_finite() and orb_scr.is_finite() and offline_off_ok and dmg_ok and dmg_fires >= 2 and dmg_arcs_ok and sell_meta_ok and sell_arc_cleared and no2d_sale_ok
	print("TESLA_TRIPO_CHECK ok=%s pbr=%s anim=%s rings=%s arcs=%s orb_sparks=%s coil_sparks=%s offline_off=%s dmg=%s fires=%d dmg_arcs=%s sell=%s sell_clean=%s no2d=%s" % [
		str(ok), str(pbr_ok), str(anim_ok), str(rings_ok), str(active_arcs_ok),
		str(orb_sparks_ok), str(coil_sparks_ok), str(offline_off_ok), str(dmg_ok), dmg_fires, str(dmg_arcs_ok),
		str(sell_meta_ok), str(sell_arc_cleared), str(no2d_sale_ok)
	])
	get_tree().quit(0 if ok else 5)
