extends Node

var checks := 0
var failures: Array[String] = []

func _check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures.append(label)
		print("FAIL ", label)

func _ready() -> void:
	call_deferred("_run")

func _attach_headless_model(b: Building) -> Cnc4BuildingModel:
	var model := Cnc4BuildingModel.new_for_data(b.data)
	model.actor = b
	b.add_child(model)
	model._build(false)
	b._cnc4_model = model
	return model

func _run() -> void:
	var cfg := GameData.skirmish_default_config()
	cfg.fog_of_war = true
	cfg.faction = "gdi"
	BattleRequest.configure_skirmish(MatchRules.EXTENDED, cfg)
	var screen = load("res://scenes/battle.tscn").instantiate()
	add_child(screen)
	for i in 5:
		await get_tree().physics_frame
	var w = screen.battle
	var base_pos: Vector2 = w.player_start() + Vector2(180, 100)
	_check(w.position_visible_to("ally", base_pos), "base_pos visible to ally under fog")
	var stage := Ra3World3DStage.new()
	stage.ready_ok = true
	stage.battle = w
	stage._root_3d = Node3D.new()
	stage.add_child(stage._root_3d)
	add_child(stage)
	stage.set_process(false)

	var cnc4_ids: Array[String] = []
	for id in GameData.building_index:
		var d: Dictionary = GameData.building_index[id]
		if d.has("cnc4_model") and not d.has("ra3_angle"):
			cnc4_ids.append(str(id))
	cnc4_ids.sort()
	_check(cnc4_ids.size() >= 13, "all cnc4 buildings discovered count=%d" % cnc4_ids.size())

	for use_stage in [false, true]:
		w.stage_3d = stage if use_stage else null
		w.visible = not use_stage
		var tested_sellable := 0
		var tested_crawler := 0
		for id in cnc4_ids:
			var b: Building = w._place_building(id, "ally", base_pos, true)
			var m := _attach_headless_model(b)
			if is_instance_valid(m.shield_mesh_node):
				m.shield_mesh_node.visible = true
			if is_instance_valid(m.fire_light):
				m.fire_light.visible = true
			var reason: String = w.building_action_reason("sell", b)
			var is_hq_crawler := id in GameData.CNC4_CRAWLER_BUILDINGS
			if is_hq_crawler:
				_check(not reason.is_empty(), id + " hq not player-sellable")
				# Still verify retire_sold() cleanly plays reverse deploy if retired by script/system.
				b.retire_sold()
				w.buildings.erase(b)
				tested_crawler += 1
			else:
				_check(reason.is_empty(), id + " sellable reason=" + reason)
				var before_funds: float = w.funds
				var expected_refund: float = float(GameData.ra2_refund(int(b.data.get("cost", 0)))) + b.total_production_paid()
				_check(w.apply_building_action("sell", b), id + " apply sell")
				_check(not w.buildings.has(b) and not w.apply_building_action("sell", b), id + " single sell")
				_check(is_equal_approx(w.funds, before_funds + expected_refund), id + " exact refund")
				tested_sellable += 1

			var fx = null
			for candidate in get_tree().get_nodes_in_group("cnc4_sale_visuals"):
				if candidate.building_id == id and candidate.world == w:
					fx = candidate
					break
			_check(fx != null, "%s stage=%s spawned sale visual" % [id, use_stage])
			if fx == null:
				continue
			_check(b._cnc4_model == null and fx.model == m and m.actor == null and m._detached, id + " detached ownership")
			_check(not fx.clip.is_empty(), id + " has deploy clip")
			_check(is_equal_approx(m._ground_clip_val, -0.5), id + " ground_clip_y=-0.5")
			if is_instance_valid(m.shield_mesh_node):
				_check(not m.shield_mesh_node.visible, id + " shield hidden during sale")
			if is_instance_valid(m.fire_light):
				_check(not m.fire_light.visible, id + " fire light hidden during sale")
			if m.source.get("has_build_layer", false):
				var build_vis := 0
				var main_vis := 0
				for entry in m._mesh_entries:
					if entry.node.visible:
						if str(entry.name).begins_with("BUILD."):
							build_vis += 1
						else:
							main_vis += 1
				_check(build_vis > 0 and main_vis == 0, id + " switched to BUILD layer for reverse BLDA")

			var root = fx.proxy.get("root")
			_check(is_instance_valid(root) == use_stage, "%s stage=%s proxy split" % [id, use_stage])
			var expected_vp_mode := SubViewport.UPDATE_DISABLED if use_stage else SubViewport.UPDATE_ONCE
			_check(m.viewport.render_target_update_mode == expected_vp_mode, "%s stage=%s viewport capture policy" % [id, use_stage])

			var initial_poses: Array[Transform3D] = []
			for bi in m.rig.get_bone_count():
				initial_poses.append(m.rig.get_bone_pose(bi))

			# Pause guard
			w.paused = true
			var p_before: float = fx.progress
			fx._process(0.15)
			_check(is_equal_approx(fx.progress, p_before), id + " pause freezes sale progress")
			w.paused = false

			# Advance halfway and verify real reverse bone motion (and root sink for mining station)
			fx._process(0.55 / maxf(0.001, BattleClock.native_visual_delta(1.0)))
			_check(fx.progress < p_before and fx.progress > 0.0, id + " progress decreases")
			var moved := false
			for bi in initial_poses.size():
				if not initial_poses[bi].is_equal_approx(m.rig.get_bone_pose(bi)):
					moved = true
					break
			_check(moved, "%s stage=%s reverse bone motion" % [id, use_stage])
			if id == "C4GDI_MINING_STATION":
				_check(fx.sink_depth > 90.0 and not fx.sink_root_bones.is_empty(), id + " root sink enabled")
				var root_bi: int = fx.sink_root_bones[0]
				_check(m.rig.get_bone_pose_position(root_bi).y < initial_poses[root_bi].origin.y - 10.0, id + " root sinks underground")

			# Finish & cleanup
			fx._process(4.0 / maxf(0.001, BattleClock.native_visual_delta(1.0)))
			await get_tree().process_frame
			await get_tree().process_frame
			_check(not is_instance_valid(fx) and not is_instance_valid(root), "%s stage=%s cleanup" % [id, use_stage])

		_check(tested_sellable == 10 and tested_crawler == 3, "stage=%s covered all 13 cnc4 buildings (%d+%d)" % [use_stage, tested_sellable, tested_crawler])

	# Verify mid-unpack sell starts seamlessly from current unpack progress (no jump to 1.0)
	w.stage_3d = null
	w.visible = true
	var mid_b: Building = w._place_building("C4GDI_GUARDIAN", "ally", base_pos, true)
	var mid_m := _attach_headless_model(mid_b)
	mid_b.start_cnc4_unpack(false)
	mid_m._buildup_duration = 1.5
	mid_m._buildup_left = 0.9 # 40% unpacked
	_check(w.apply_building_action("sell", mid_b), "mid-unpack guardian sold")
	var mid_fx = null
	for c in get_tree().get_nodes_in_group("cnc4_sale_visuals"):
		if c.building_id == "C4GDI_GUARDIAN" and c.world == w:
			mid_fx = c
			break
	_check(mid_fx != null and is_equal_approx(mid_fx.progress, 0.4), "mid-unpack reverse starts at 0.4 not 1.0")
	if mid_fx != null:
		mid_fx._process(4.0 / maxf(0.001, BattleClock.native_visual_delta(1.0)))
		await get_tree().process_frame
		await get_tree().process_frame
		_check(not is_instance_valid(mid_fx), "mid-unpack cleanup")

	# Verify RA2/RA3 map fog visibility hiding during sale
	var ms: float = float(w.map_size)
	var hidden_pos: Vector2 = Vector2(ms - 240.0, 240.0)
	for cand in [Vector2(ms - 240.0, 240.0), Vector2(240.0, 240.0), Vector2(ms - 240.0, ms - 240.0), Vector2(240.0, ms - 240.0)]:
		if not w.position_visible_to("ally", cand):
			hidden_pos = cand
			break
	_check(not w.position_visible_to("ally", hidden_pos), "hidden_pos concealed by fog")
	for use_stage in [false, true]:
		w.stage_3d = stage if use_stage else null
		w.visible = not use_stage
		var eb: Building = w._place_building("C4GDI_BUNKER", "enemy", hidden_pos, true)
		_attach_headless_model(eb)
		eb.retire_sold()
		w.buildings.erase(eb)
		var efx = null
		for c in get_tree().get_nodes_in_group("cnc4_sale_visuals"):
			if c.building_id == "C4GDI_BUNKER" and c.world == w:
				efx = c
				break
		_check(efx != null, "fog stage=%s enemy bunker sale visual created" % use_stage)
		if efx != null:
			var vis_now: bool = w.position_visible_to("ally", hidden_pos)
			if not vis_now:
				if use_stage:
					_check(not efx.proxy.root.visible, "fog stage=true hides 3D proxy")
				else:
					_check(not efx.visible and efx.model.viewport.render_target_update_mode == SubViewport.UPDATE_DISABLED, "fog stage=false hides 2D sale & disables viewport")
			efx._process(4.0 / maxf(0.001, BattleClock.native_visual_delta(1.0)))
			await get_tree().process_frame
			await get_tree().process_frame

	w.stage_3d = null
	stage.free()
	screen.queue_free()
	await get_tree().process_frame
	print("CNC4_SALE_REGRESSION checks=%d failed=%d" % [checks, failures.size()])
	if not failures.is_empty():
		print("FAILURES=", failures)
	get_tree().quit(0 if failures.is_empty() else 1)
