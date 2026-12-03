extends Node

var failures := []

func check(ok: bool, label: String) -> void:
	if not ok:
		failures.append(label)
		print("FAIL ", label)

func _ready() -> void:
	if DisplayServer.get_name() == "headless":
		get_tree().quit(2)
		return
	for use_stage in [false, true]:
		await exercise(use_stage)
	print("RA3 SALE failures=", failures)
	get_tree().quit(int(not failures.is_empty()))

func exercise(use_stage: bool) -> void:
	var cfg := GameData.skirmish_default_config()
	cfg.map_layout = "ra3_infinity_isle" if use_stage else "coast"
	cfg.fog_of_war = false
	cfg.faction = "ra3_soviet"
	BattleRequest.configure_skirmish(MatchRules.EXTENDED, cfg)
	var screen = load("res://scenes/battle.tscn").instantiate()
	add_child(screen)
	for i in 5: await get_tree().physics_frame
	var w = screen.battle
	check(Ra3World3DStage.is_active_for(w) == use_stage, "stage mode")
	var center: Vector2 = w._buildings_for_side("ally")[0].global_position + Vector2(220, 140)
	w.center_on(center)
	if use_stage: w.stage_3d.set_camera_pose(center, 45.0, 36.0, 60.0)
	screen.process_mode = Node.PROCESS_MODE_DISABLED
	await exercise_cancel(screen, center, use_stage)
	var count := 0
	for id in GameData.building_index:
		var data: Dictionary = GameData.building_index[id]
		if not data.has("ra3_angle"): continue
		var b = w._place_building(id, "ally", center, true)
		if not w.building_action_reason("sell", b).is_empty():
			print("SKIP ", id, " ", w.building_action_reason("sell", b))
			b.queue_free()
			continue
		var before: float = w.funds
		var expected: float = GameData.ra2_refund(int(b.data.cost)) + b.total_production_paid()
		check(w.apply_building_action("sell", b), id + " sold")
		check(not w.buildings.has(b) and not w.apply_building_action("sell", b), id + " retired")
		check(is_equal_approx(w.funds, before + expected), id + " single refund")
		var fx = null
		for candidate in get_tree().get_nodes_in_group("ra3_sale_visuals"):
			if candidate.building_id == id and candidate.world == w: fx = candidate
		if fx == null:
			check(false, id + " missing visual")
			continue
		count += 1
		print("SALE ", id, " stage=", use_stage, " frames=", fx.clip.get("frames",0), " clips=", fx.model.clips.keys())
		check(fx.building_id == id, id + " own visual")
		var root = fx.proxy.get("root")
		check(is_instance_valid(root) == use_stage, id + " proxy")
		var initial := []
		for i in fx.model.rig.get_bone_count(): initial.append(fx.model.rig.get_bone_pose(i))
		if id == "R3S_CRANE":
			await capture(fx, use_stage, "start")
		w.paused = true
		var previous: float = fx.progress
		fx._process(0.1)
		check(fx.progress == previous, id + " pause")
		w.paused = false
		fx._process(0.72 / BattleClock.native_visual_delta(1.0))
		var moved := false
		for i in initial.size():
			if not initial[i].is_equal_approx(fx.model.rig.get_bone_pose(i)): moved = true
		check(moved, id + " reverse motion")
		if id == "R3S_CRANE":
			await capture(fx, use_stage, "middle")
			fx._process(0.53 / BattleClock.native_visual_delta(1.0))
			await capture(fx, use_stage, "end")
		if id == "R3S_CRANE":
			fx.process_mode = Node.PROCESS_MODE_ALWAYS
			var budget := 0.0
			while is_instance_valid(fx) and budget < 1.0:
				await get_tree().process_frame
				budget += BattleClock.native_visual_delta(get_process_delta_time())
			print("CRANE natural cleanup, animation seconds=", budget)
		else:
			fx._process(4.0)
		await get_tree().process_frame
		await get_tree().process_frame
		check(not is_instance_valid(fx) and not is_instance_valid(root), id + " cleanup")
	check(count >= 17, "tested buildings")
	print("SOLD count=", count)
	screen.queue_free()
	await get_tree().process_frame

func capture(fx, stage: bool, phase: String) -> void:
	for i in 3: await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var img: Image = get_viewport().get_texture().get_image() if stage else fx.model.viewport.get_texture().get_image()
	check(img.get_used_rect().has_area(), "visible " + phase)
	img.save_png(OS.get_environment("IRON_OUT").path_join(str(stage) + phase + ".png"))

const Lines = preload("res://scripts/buildings/ra3_construction.gd")

func exercise_cancel(screen, center: Vector2, use_stage: bool) -> void:
	var w = screen.battle
	var yard = w._place_building("R3S_YARD", "ally", center + Vector2(230, 0), true)
	var ids := [Lines.CRANE] + Lines.PRODUCTS
	var cases := 0
	for id in ids:
		var fractions := [0.0, 0.05, 0.3, 0.8] if id == Lines.CRANE else [0.5]
		for fraction in fractions:
			await cancel_case(screen, yard, center, id, fraction, use_stage)
			cases += 1
	for reason in ["lost", "captured", "sold"]:
		var builder = w._place_building(Lines.CRANE, "ally", center + Vector2(0, 240), true)
		await cancel_case(screen, builder, center, "R3S_BARR", 0.4, use_stage, reason)
		cases += 1
	print("CANCEL stage=", use_stage, " cases=", cases)

func cancel_case(screen, builder, center: Vector2, id: String, fraction: float, stage: bool, reason := "manual") -> void:
	var w = screen.battle
	var label := "%s %.2f %s " % [id, fraction, reason]
	var site = w._place_building(id, "ally", center, false, true, true, 0)
	site.special[Lines.SOURCE] = builder
	var cash: float = w.funds
	var layer = Cnc4GdiFx._layer()
	var dust_start: int = layer.get_child_count()
	site._process(fraction * site.build_total / site.construction_work_rate())
	check(is_equal_approx(site.build_elapsed / site.build_total, fraction), label + "paid progress")
	check(w._path_blockers().has(site), label + "occupied")
	if reason == "manual":
		screen.hud._cancel_build(id)
		check(site.special.get(Lines.PAUSE, false) and not site._dead, label + "pause")
		screen.hud._cancel_build(id)
	else:
		if reason == "sold":
			cash += GameData.ra2_refund(int(builder.data.cost))
			check(w.apply_building_action("sell", builder), label + "builder sale")
		elif reason == "lost": builder.receive_hit(99999, "explosive")
		else: builder.side = "enemy"
		site._process(0.1)
	check(site._dead and not site.special.has(Lines.SOURCE), label + "cancel entry")
	Lines.cancel(site)
	check(not w.actor_alive(site) and not w._path_blockers().has(site), label + "released")
	check(is_equal_approx(cash, w.funds), label + "exact refund")
	var fx = null
	var sale = null
	var group := "ra3_cancel_visuals" if reason == "manual" else "ra3_sale_visuals"
	for visual in get_tree().get_nodes_in_group(group):
		if visual.world != w: continue
		if visual.building_id == id: fx = visual
		elif reason == "sold" and visual.building_id == Lines.CRANE: sale = visual
	if reason == "sold":
		check(sale != null and sale.progress == 1.0, label + "independent builder visual")
		if sale != null: sale._process(4.0)
	if fx == null:
		check(false, label + "missing animation")
		await get_tree().process_frame
		return
	check(fx.building_id == id and is_equal_approx(fx.progress, fraction), label + "start pose")
	var root = fx.proxy.get("root")
	check(is_instance_valid(root) == stage, label + "stage")
	if reason == "manual":
		await check_collapse(fx, layer, dust_start, stage, label, id == Lines.CRANE and fraction == 0.8)
	else:
		fx._process(0.12 / BattleClock.native_visual_delta(1.0))
		check(not fx.collapsing and fx.progress > 0 and fx.progress < fraction, label + "reversing")
	fx._process(4.0)
	await get_tree().process_frame
	await get_tree().process_frame
	check(not is_instance_valid(fx) and not is_instance_valid(root) and not is_instance_valid(sale), label + "cleanup")

func check_collapse(fx, layer, start: int, stage: bool, label: String, save: bool) -> void:
	var pieces := get_tree().get_nodes_in_group("ra3_cancel_debris")
	check(get_tree().get_nodes_in_group("ra3_sale_visuals").is_empty(), label + "no sale replay")
	var dust: Array = layer.get_children().slice(start)
	check(fx.collapsing and not pieces.is_empty() and dust.size() == 8, label + "debris and dust")
	var pose: float = fx.progress
	for step in [0.0, 0.32]:
		var dt: float = step / BattleClock.native_visual_delta(1.0)
		fx._process(dt)
		for wreck in pieces:
			check(not wreck.parts.is_empty(), label + "native pieces")
			if wreck.parts.is_empty(): continue
			var part = wreck.parts[0]
			var before: Vector3 = part.node.position
			wreck._process(dt)
			if step > 0:
				check(not before.is_equal_approx(part.node.position), label + "moving debris")
		for puff in dust: puff._process(dt)
		if step > 0:
			check(fx.progress == pose and fx.model.hull.position.y < -1.0 and fx.model.hull.rotation.x > 0.1, label + "collapse without rewind")
		if save:
			if stage: fx.world.stage_3d._overlay_2d.queue_redraw()
			for i in 3: await get_tree().process_frame
			await RenderingServer.frame_post_draw
			var img := get_viewport().get_texture().get_image()
			var name_part := "start" if step == 0 else "fall"
			img.save_png(OS.get_environment("IRON_OUT").path_join(str(stage) + name_part + "_site.png"))
			img.resize(880, 495, Image.INTERPOLATE_LANCZOS)
			img.save_png(OS.get_environment("IRON_OUT").path_join(str(stage) + name_part + "_small.png"))
	for wreck in pieces: wreck._process(4.0)
	for puff in dust: puff._process(4.0)
	await get_tree().process_frame
	check(get_tree().get_nodes_in_group("ra3_cancel_debris").is_empty(), label + "debris cleanup")
