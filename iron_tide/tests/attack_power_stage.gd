extends Node

var failed := 0

func _ready() -> void:
	if DisplayServer.get_name() == "headless" or not OS.get_user_data_dir().contains("CodexIronTideValidation"):
		push_error("Run with the isolated GPU validation runner.")
		get_tree().quit(2)
		return
	call_deferred("_run")

func check(ok: bool, label: String) -> void:
	if not ok:
		failed += 1
		print("FAIL ", label)

## Count saturated red after the map lighting and post-processing pass.
func red_pixels(im: Image) -> int:
	var count := 0
	var center := im.get_size() / 2
	for y in range(center.y-145, center.y+50):
		for x in range(center.x-150, center.x+150):
			var c := im.get_pixel(x,y)
			if c.r > 0.65 and c.r > 3.0*c.g and c.r > 4.0*c.b: count += 1
	return count

func _run() -> void:
	var cfg := GameData.skirmish_default_config()
	var perspective := not OS.get_cmdline_user_args().has("--classic")
	cfg.map_layout = "ra3_infinity_isle" if perspective else "yr_crctbrd"
	cfg.fog_of_war = false
	cfg.country = "Russia"
	BattleRequest.configure_skirmish("iron_tide", cfg)
	var screen = load("res://scenes/battle.tscn").instantiate()
	add_child(screen)
	for i in 5: await get_tree().physics_frame
	var w = screen.battle
	var st = w.stage_3d
	if perspective and (st == null or not st.ready_ok):
		get_tree().quit(2)
		return
	var pt: Vector2 = w.player_start() + Vector2(360, 240)
	if perspective:
		st.set_camera_pose(pt, 45.0, 36.0, 74.0)
		st._update_camera_transform(1.0)
	else:
		w.camera.position = pt
		w.camera.reset_smoothing()
		w.camera.force_update_scroll()
	var a = w.spawn_unit("MTNK","ally",pt-Vector2(140,0))
	var t = w.spawn_unit("HTNK","enemy",pt)
	var b = w._place_building("NASAM","ally",pt+Vector2(0,170),true)
	var n = w._place_building("R3S_SENTRY","ally",pt+Vector2(170,0),true)
	for obj in [b,n]:
		obj.under_construction=false
		obj._buildup_play=-1
	for obj in w.units + w.buildings:
		obj.set_physics_process(false)
		obj.set_process(false)
		obj.attack_target = null
	w.set_physics_process(false)
	n._cnc4_model._buildup_left = 0.0
	for i in 5: await get_tree().process_frame
	var red := []
	for on in [true, false]:
		if on: a.order_target(t,false,false)
		else: a.order_stop()
		w.attack_target_outlines.refresh(w)
		w.allied_state["blackout_ally"] = 120.0 if on else 0.0
		w.power_low = on
		for obj in [b,n]: obj._refresh_power_warning()
		var before: float = n._cnc4_model._clip_time
		await get_tree().create_timer(0.35).timeout
		for i in 3: await get_tree().process_frame
		print("POSE ",on," ",n.is_visible_in_tree()," ",n._power_warning_visible," ",n._cnc4_model._power_dimmed," ",before," ",n._cnc4_model._clip_time," ",n._cnc4_model._anim_accum)
		if perspective:
			var rec: Dictionary = st._unit_proxies[t.get_instance_id()]
			check((rec.mat.next_pass != null) == on, "target pass follows order")
		else:
			var outline = t.get_node_or_null("SelectionOutline")
			check((outline != null and outline.visible) == on, "classic outline follows order")
		check(b._power_warning_visible == on and n._power_warning_visible == on, "both outage warnings")
		var brightness: float = st._building_proxies[b.get_instance_id()].mat.get_shader_parameter("dim_factor") if perspective else b.power_tint().r
		check(is_equal_approx(brightness, 0.48 if on else 1.0), "RA2 body brightness")
		check(n._cnc4_model._power_dimmed == on, "RA3 power material state")
		var materials_checked := 0
		for mat in n._cnc4_model.materials:
			if mat.shader in [preload("res://scripts/units/ra3_unit_model.gd").OBJECT_SHADER, preload("res://scripts/buildings/cnc4_building_model.gd").CNC4_SHADER]:
				check(mat.get_shader_parameter("power_offline") == on, "RA3 shader offline state")
				materials_checked += 1
		check(materials_checked > 0, "RA3 shader bound")
		check(is_equal_approx(before, n._cnc4_model._clip_time) == on, "RA3 animation freeze and resume")
		await RenderingServer.frame_post_draw
		if not perspective: continue
		var im := get_viewport().get_texture().get_image()
		red.append(red_pixels(im))
	if perspective: check(red[0] > red[1]+60, "visible red silhouette clears on stop")
	print("ATTACK_POWER ",cfg.map_layout," red_pixels=",red," failed=",failed)
	get_tree().quit(failed)

