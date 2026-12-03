extends Node

func _ready() -> void:
	call_deferred("run")

func run() -> void:
	seed(20261203)
	var cfg := GameData.skirmish_default_config()
	cfg.merge({"map_layout":"ra3_infinity_isle","country":"RA3Soviet","fog_of_war":false},true)
	BattleRequest.configure_skirmish(MatchRules.EXTENDED,cfg)
	var screen = load("res://scenes/battle.tscn").instantiate()
	add_child(screen)
	var world = screen.battle
	screen.get_node("BattleAutosave").set_process(false)
	if screen.get_node("BattleAutosave").is_processing() or preload("res://scripts/expedition/rules.gd").active() or not preload("res://scripts/units/auto_w.gd").benchmark_suppressed():
		push_error("Benchmark isolation failed")
		get_tree().quit(2)
		return
	await get_tree().physics_frame
	var miner = world.units.filter(func(u): return u.side == "ally" and u.unit_id == "R3S_MINER")[0]
	var home = miner.home_base
	var st = world.stage_3d
	if not is_instance_valid(st) or not st.ready_ok:
		push_error("3D stage not ready")
		get_tree().quit(2)
		return
	st.set_camera_pose(home.position + home.dock_outward()*100, 0.0, 40.0, 29.0)
	world.paused = false
	get_tree().paused = false
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	print("ORE_BENCH isolated autosave=false expedition=false auto_w=false display=",get_viewport().size)
	for speed in [1.0, 1.5]:
		BattleClock.set_speed(speed)
		var frames := PackedFloat64Array()
		var until := Time.get_ticks_msec()+3000
		while Time.get_ticks_msec()<until: await get_tree().process_frame
		var prev := Time.get_ticks_usec()
		var begin := prev
		var seen := {}
		var worst := 0.0
		var worst_phase := ""
		var slow := {}
		var visible := {}
		while prev - begin < 20000000:
			await get_tree().process_frame
			var now := Time.get_ticks_usec()
			frames.append((now-prev)*0.001)
			prev = now
			var leg: String = miner.special.get("ore_docking",{}).get("leg","none")
			seen[leg] = int(seen.get(leg,0))+1
			if frames[-1] > worst:
				worst = frames[-1]
				worst_phase = leg
			if frames[-1] > (16.67 if speed == 1.0 else 33.33):
				slow[leg] = int(slow.get(leg,0))+1
			if is_instance_valid(miner._ra3_model) and miner._ra3_model.parts.has("CARGO") and miner._ra3_model.parts.CARGO.visible:
				visible[leg] = true
		frames.sort()
		print("ORE_FPS speed=",speed," fps=",frames.size()*1000000.0/(prev-begin)," p95=",frames[floori(frames.size()*0.95)]," max=",frames[-1]," worst_phase=",worst_phase," slow=",slow," seen=",seen," cargo=",visible)
	var pics := {}
	var path := OS.get_environment("IRON_OUT").path_join("ore_cycle.png")
	BattleClock.set_speed(1.0)
	var limit := Time.get_ticks_msec() + 35000
	while pics.size() < 4 and Time.get_ticks_msec() < limit:
		await RenderingServer.frame_post_draw
		var order: Dictionary = miner.special.get("ore_docking",{})
		var leg: String = order.get("leg","")
		var slot := -1
		if leg == "load" and order.time > 2.4: slot = 0
		if leg == "mine_out" and miner.position.distance_to(home.position) < 130: slot = 1
		if leg == "unload" and miner._unload_timer < miner.unload_time*0.35: slot = 2
		if leg == "ref_out" and miner.position.distance_to(home.position) > 53: slot = 3
		if slot < 0 or pics.has(slot): continue
		var show: bool = miner._ra3_model.parts.CARGO.visible
		if show != (slot != 3): continue
		var shot: Image = st._viewport.get_texture().get_image()
		var pos: Vector2 = st._camera_3d.unproject_position(st._unit_proxies[miner.get_instance_id()].root.global_position)
		var area := Rect2i(Vector2i(pos)-Vector2i(180,140),Vector2i(360,240))
		pics[slot] = shot.get_region(area)
		print("ORE_VIEW ",slot, " visible=",show," pos=",pos," cargo=",miner.cargo)
	if pics.size() != 4:
		push_error("Incomplete ore visuals")
		get_tree().quit(1)
		return
	var strip := Image.create(720,480,false,pics[0].get_format())
	for slot in 4:
		strip.blit_rect(pics[slot],Rect2i(0,0,360,240),Vector2i(slot%2*360,slot/2*240))
	strip.save_png(path)
	get_tree().quit()
