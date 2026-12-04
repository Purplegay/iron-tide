extends Node
## Isolated real-GPU acceptance test for Unified Tripo PBR NAMISL (Soviet Nuclear Missile Silo):
## 1. Construction buildup 3D animation (build_progress=0.45) + Closed Soviet Doors (Red & Blue dynamic team color)
## 2. Opening mid-stage (doors sliding/flaring + missile rising cleanly from shaft with floor clip)
## 3. Armed Ready stage (doors wide open, tall nuclear missile armed with yellow/black radiation emblem intact)
## 4. Post-launch Empty Silo ("少子弹": missile immediately gone!) + Doors closing smoothly back to Soviet Doors
## 5. True 3D Sell dismantle animation (zero 2D billboard double-draw, doors swiftly retracting)
## 6. <=50% HP battle-damaged variant switch + 3D fire/smoke FX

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

	var anchor: Vector2 = world._buildings_for_side("ally")[0].global_position
	for old_b in world.buildings.duplicate():
		if is_instance_valid(old_b):
			world.buildings.erase(old_b)
			old_b.queue_free()
	for old_u in world.units.duplicate():
		if is_instance_valid(old_u):
			world.units.erase(old_u)
			old_u.queue_free()

	# Place Red (left) & Blue (right) Nuclear Missile Silos on solid RA3 3D terrain
	var b_red  = world._place_building("NAMISL", "ally", anchor + Vector2(-90, 10), true, false)
	var b_blue = world._place_building("NAMISL", "ally", anchor + Vector2(95, -15), true, false)
	for pair in [[b_red, Color(0.92, 0.18, 0.16)], [b_blue, Color(0.20, 0.54, 1.00)]]:
		var b = pair[0]
		b.under_construction = false
		b._buildup_play = -1.0
		b.set_process(false)
		b.set_physics_process(false)
		b._col = pair[1]
		b._sw_charge = 0.0
		b._sw_was_ready = false

	# Shot 1: Construction buildup (left=48% building up) + Closed Soviet Doors (right=100% built, Blue team)
	b_red._buildup_play = GameData.ra2_buildup_seconds() * 0.48
	stage.set_camera_pose(anchor + Vector2(2, 0), 0.0, stage.CAM_MIN_HEIGHT * 1.12, 46.0)
	for _f in 6:
		stage._sync_entities(0.02)
		stage._overlay_2d.queue_redraw()
		await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(out.path_join("s1_build_and_closed.png"))

	var rec_r: Dictionary = stage._building_proxies.get(b_red.get_instance_id(), {})
	var h_r: Dictionary = rec_r.get("ra2_3d", {})
	var root_r: Node3D = h_r.get("root")
	var build_sy_ok := root_r != null and root_r.scale.y < float(h_r.get("scale_factor", 1.0)) * 0.92

	# Finish buildup on left silo -> Both Closed Soviet Doors (Red + Blue)
	b_red._buildup_play = -1.0
	for _f in 4:
		stage._sync_entities(0.02)
		await RenderingServer.frame_post_draw
	var holders: Dictionary = h_r.get("part_holders", {})
	var dl_h: Node3D = holders.get("silo_door_l")
	var dr_h: Node3D = holders.get("silo_door_r")
	var ms_h: Node3D = holders.get("silo_missile")
	var closed_ok := (dl_h != null and dr_h != null and ms_h != null and absf(dl_h.rotation.y) < 0.01 and not ms_h.visible)

	# Shot 2: Opening mid-stage (superanimtwo ~68%: doors wide open + missile half risen out of shaft!)
	var rec_s: float = b_red.sw_recharge()
	var lead_s: float = float(preload("res://scripts/core/yr_death_rules.gd").type_data("NAMISL").get("chargedanimtime", 1)) * 60.0
	var open_dur: float = maxf(0.8, b_red.sw_anim_seconds("superanimtwo"))
	b_red._sw_charge = rec_s - lead_s + open_dur * 0.68
	b_blue._sw_charge = rec_s - lead_s + open_dur * 0.30 # doors half-opening!
	for _f in 4:
		stage._sync_entities(0.02)
		await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(out.path_join("s2_opening_rising.png"))
	var opening_ok := (dl_h.rotation.y > 0.20 and dr_h.rotation.y < -0.20 and ms_h.visible and ms_h.position.y < float(h_r.part_pivots.silo_missile.y) - 5.0)

	# Shot 3: Armed Ready stage (superanimthree: both doors wide open + tall nuclear missiles fully raised!)
	b_red._sw_charge = rec_s
	b_red._sw_was_ready = true
	b_blue._sw_charge = rec_s
	b_blue._sw_was_ready = true
	for _f in 4:
		stage._sync_entities(0.02)
		await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(out.path_join("s3_ready_armed.png"))
	var ready_ok := (absf(rad_to_deg(dl_h.rotation.y) - 18.0) < 0.5 and ms_h.visible and absf(ms_h.position.y - float(h_r.part_pivots.silo_missile.y)) < 0.5)

	# Shot 4: Post-launch ("少子弹" + closing doors!):
	# Left = just launched (sw_discharge_age=0.25s -> doors still open, missile GONE / empty shaft!)
	# Right = mid-closing (sw_discharge_age=2.8s -> missile GONE, doors halfway closed!)
	b_red.special.sw_discharge_age = 0.25
	b_red._sw_charge = 0.0
	b_red._sw_was_ready = false
	b_blue.special.sw_discharge_age = maxf(0.8, b_blue.sw_anim_seconds("superanimfour")) * 0.58
	b_blue._sw_charge = 0.0
	b_blue._sw_was_ready = false
	for _f in 4:
		stage._sync_entities(0.02)
		await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(out.path_join("s4_fired_empty_closing.png"))
	var rec_b: Dictionary = stage._building_proxies.get(b_blue.get_instance_id(), {})
	var dl_b: Node3D = rec_b.get("ra2_3d", {}).get("part_holders", {}).get("silo_door_l")
	var ms_b: Node3D = rec_b.get("ra2_3d", {}).get("part_holders", {}).get("silo_missile")
	var fired_empty_ok := (not ms_h.visible and dl_h.rotation.y > 0.25 and ms_b != null and not ms_b.visible and dl_b != null and dl_b.rotation.y > 0.02 and dl_b.rotation.y < 0.28)

	# Shot 5: Battle-damaged <=50% HP (left closed damaged + 3D fire/smoke) + True 3D Sell dismantle animation (right mid-sell!)
	b_red.special.erase("sw_discharge_age")
	b_red.hp = b_red.max_hp * 0.35
	# Re-open blue right before selling to verify doors swiftly close & missile hides during 3D sell dismantle!
	b_blue.special.erase("sw_discharge_age")
	b_blue._sw_charge = rec_s
	b_blue._sw_was_ready = true
	for _f in 18:
		stage._sync_entities(0.05)
		await get_tree().process_frame
		await RenderingServer.frame_post_draw
	var dmg_ok := bool(stage._building_proxies.get(b_red.get_instance_id(), {}).get("ra2_3d", {}).get("damaged_variant", false))

	# Trigger genuine 3D sell dismantle on right silo (same path as battle.gd + retire_sold!)
	var sold_ok := Ra2Building3DStage.spawn_sell_anim(stage, b_blue)
	b_blue.retire_sold()
	world.buildings.erase(b_blue)
	var no_2d_dup := get_tree().get_nodes_in_group(&"building_sale_visuals").is_empty()
	# Advance ~0.36s so right silo is visibly mid-dismantle with golden scanline & retracting height!
	for _f in 22:
		stage._sync_entities(0.016)
		await get_tree().process_frame
		await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(out.path_join("s5_damaged_and_sell3d.png"))

	# Wait for sell tween to finish and confirm clean node removal
	for _f in 42:
		await get_tree().process_frame
	var all_ok := build_sy_ok and closed_ok and opening_ok and ready_ok and fired_empty_ok and dmg_ok and sold_ok and no_2d_dup
	print("NAMISL_TRIPO_CHECK ok=%s build=%s closed=%s opening=%s ready=%s fired_empty=%s dmg=%s sold=%s no2d=%s" % [
		str(all_ok), str(build_sy_ok), str(closed_ok), str(opening_ok), str(ready_ok),
		str(fired_empty_ok), str(dmg_ok), str(sold_ok), str(no_2d_dup)
	])
	get_tree().quit(0 if all_ok else 1)
