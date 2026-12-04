extends Node
## Isolated real-GPU acceptance test for Tripo PBR GAYARD (Allied Naval Shipyard):
## 1. Real RA3 3D ocean water placement + Blue & Red dynamic team colors
## 2. Live idle crane sway vs ship production crane swing + steel cable stretching + grabber claw hoisting
## 3. <=50% HP battle-damaged variant switch with drooping jib + attached cable/claw + 3D fire/smoke

func _ready() -> void:
	call_deferred("_run")


func _run() -> void:
	var out := OS.get_environment("IRON_OUT")
	if not OS.get_user_data_dir().contains("CodexIronTideValidation") or out.is_empty() or DisplayServer.get_name() == "headless":
		push_error("Must run under isolated GPU validation with IRON_OUT set.")
		get_tree().quit(2)
		return

	var cfg := GameData.skirmish_default_config()
	cfg.map_layout = "ra3_infinity_isle"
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
	stage._camera_extent += Vector2(420, 420)

	# Find a clear open water spot on ra3_infinity_isle using Battle.on_water(Vector2)
	var water_anchor: Vector2 = world._buildings_for_side("ally")[0].global_position + Vector2(220, 180)
	var found_water := false
	var base_p: Vector2 = world._buildings_for_side("ally")[0].global_position
	for r in range(180, 1400, 90):
		for a_i in 16:
			var ang := float(a_i) * TAU / 16.0
			var cand := base_p + Vector2(cos(ang), sin(ang)) * float(r)
			if world.on_water(cand) and world.on_water(cand + Vector2(-120, 0)) and world.on_water(cand + Vector2(120, 0)) and world.on_water(cand + Vector2(0, -100)) and world.on_water(cand + Vector2(0, 100)):
				water_anchor = cand
				found_water = true
				break
		if found_water:
			break

	for old_b in world.buildings.duplicate():
		if is_instance_valid(old_b):
			world.buildings.erase(old_b)
			old_b.queue_free()
	for old_u in world.units.duplicate():
		if is_instance_valid(old_u):
			world.units.erase(old_u)
			old_u.queue_free()

	# Place Blue (left) & Red (right) Allied Naval Shipyards on real 3D water
	var b_blue = world._place_building("GAYARD", "ally", water_anchor + Vector2(-95, 10), true, false)
	var b_red  = world._place_building("GAYARD", "ally", water_anchor + Vector2(105, -20), true, false)
	for pair in [[b_blue, Color(0.20, 0.54, 1.00)], [b_red, Color(0.92, 0.18, 0.16)]]:
		var b = pair[0]
		b.under_construction = false
		b._buildup_play = -1.0
		b.set_process(false)
		b.set_physics_process(false)
		b._col = pair[1]

	# Shot 1: Idle state on ocean water (Blue + Red)
	stage.set_camera_pose(water_anchor + Vector2(5, 0), 0.0, stage.CAM_MIN_HEIGHT * 1.18, 46.0)
	for _f in 8:
		stage._sync_entities(0.05)
		stage._overlay_2d.queue_redraw()
		await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(out.path_join("s1_idle_colors.png"))

	var rec: Dictionary = stage._building_proxies.get(b_blue.get_instance_id(), {})
	var h: Dictionary = rec.get("ra2_3d", {})
	var holders: Dictionary = h.get("part_holders", {})
	var boom_h: Node3D = holders.get("crane_boom")
	var cable_h: Node3D = holders.get("crane_cable")
	var claw_h: Node3D = holders.get("crane_claw")
	var nested_ok := (boom_h != null and cable_h != null and claw_h != null and cable_h.get_parent() == boom_h and claw_h.get_parent() == boom_h)
	var idle_yaw := boom_h.rotation.y if boom_h != null else 0.0
	var idle_cable_sy := cable_h.scale.y if cable_h != null else 1.0
	var claw_mi: MeshInstance3D = null
	for ap in h.get("anim_parts", []):
		if str(ap.get("name", "")) == "crane_claw":
			claw_mi = ap.mesh
	var idle_claw_y := claw_mi.position.y if claw_mi != null else 0.0

	# Shot 2: Close-up Blue shipyard idle (showing crisp braided steel cable + pulley + yellow claw + metallic steel)
	stage.set_camera_pose(b_blue.global_position + Vector2(20, 0), 0.0, stage.CAM_MIN_HEIGHT, 46.0)
	for _f in 4:
		stage._sync_entities(0.02)
		await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(out.path_join("s2_closeup_idle.png"))

	# Shot 3: Ship production active (prod_progress = 0.5 -> max boom swing + steel cable stretched + claw lowered!)
	b_blue._production_anim_duration = 4.0
	b_blue._production_anim_t = 2.0
	b_red._production_anim_duration = 4.0
	b_red._production_anim_t = 2.0
	for _f in 4:
		stage._sync_entities(0.016)
		stage._overlay_2d.queue_redraw()
		await RenderingServer.frame_post_draw
	var prod_yaw := boom_h.rotation.y if boom_h != null else 0.0
	var prod_cable_sy := cable_h.scale.y if cable_h != null else 1.0
	var prod_claw_y := claw_mi.position.y if claw_mi != null else 0.0
	var yaw_delta := absf(prod_yaw - idle_yaw)
	var claw_drop := idle_claw_y - prod_claw_y
	get_viewport().get_texture().get_image().save_png(out.path_join("s3_prod_hoist.png"))

	# Shot 4: Battle-damaged <=50% HP on Blue shipyard
	b_blue._production_anim_t = -1.0
	b_blue.hp = b_blue.max_hp * 0.30
	for _f in 22:
		stage._sync_entities(0.06)
		stage._overlay_2d.queue_redraw()
		await RenderingServer.frame_post_draw
	var dmg_rec: Dictionary = stage._building_proxies.get(b_blue.get_instance_id(), {})
	var dmg_h: Dictionary = dmg_rec.get("ra2_3d", {})
	var dmg_ok := str(dmg_h.get("id", "")) == "GAYARD_DAMAGED"
	get_viewport().get_texture().get_image().save_png(out.path_join("s4_damaged.png"))

	var ok := nested_ok and yaw_delta > 0.55 and prod_cable_sy > 1.55 and claw_drop > 16.0 and dmg_ok
	print("GAYARD_TRIPO_CHECK ok=%s nested=%s yaw_d=%.2f cable_sy=%.2f->%.2f claw_drop=%.2f dmg=%s water=%s" % [
		str(ok), str(nested_ok), yaw_delta, idle_cable_sy, prod_cable_sy, claw_drop, str(dmg_ok), str(found_water)
	])
	get_tree().quit(0 if ok else 4)
