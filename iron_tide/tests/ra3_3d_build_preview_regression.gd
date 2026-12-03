extends Node

var _passed := 0
var _failed := 0

func _check(cond: bool, msg: String) -> void:
	if cond:
		_passed += 1
	else:
		_failed += 1
		printerr("FAIL: ", msg)

func _wait_frames(n: int) -> void:
	for _i in n:
		await get_tree().process_frame

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	await _wait_frames(2)

	var out_dir := OS.get_environment("IRON_OUT")
	if not out_dir.is_empty():
		DirAccess.make_dir_recursive_absolute(out_dir)

	HouseColor.set_player("yellow")
	BattleRequest.configure_skirmish("iron_tide", {
		"country": "GDI (C&C4)",
		"enemy_country": "GDI (C&C4)",
		"map_layout": "ra3_infinity_isle",
		"map_size": 3200,
		"starting_funds": 25000,
		"opening": "prebuilt",
		"fog_of_war": false,
	})
	var screen = load("res://scenes/battle.tscn").instantiate()
	add_child(screen)
	await _wait_frames(4)

	var w = screen.battle
	var hud = screen.hud
	var selector = screen.overlay_layer.get_node_or_null("Cnc4CrawlerSelector")
	if selector != null:
		selector._choose("offense")
	elif w.needs_cnc4_crawler_selection():
		w.choose_cnc4_crawler_class("offense")
	await _wait_frames(4)

	var is_gpu := DisplayServer.get_name() != "headless"
	var stage = w.stage_3d
	if is_gpu:
		_check(stage != null and stage.ready_ok, "3D stage active on ra3_infinity_isle")
	else:
		_check(stage == null, "Headless mode keeps 3D stage inactive")

	# 1. Valid C4GDI_MINING_STATION site near ore
	var mining = Cnc4Progression.Mining
	var valid_site: Vector2 = mining.expansion_site({"battle": w, "house_id": "ally", "base_center": w.player_start()})
	_check(valid_site.is_finite(), "Found valid mining station site on ra3_infinity_isle")
	w.struct_ready[mining.STATION] = 1
	w.set_build_mode(mining.STATION)
	w.preview_override = valid_site
	if is_gpu and stage != null:
		stage.focus_world_2d(valid_site, true)
	hud.select_prod_tab("building")
	await _wait_frames(6)

	var tiles: Array[Image] = []
	if is_gpu and stage != null:
		var bp = stage.build_preview
		_check(not bp._last_req.is_empty(), "Valid mining preview request resolved")
		_check(bool(bp._last_req.chk.get("ok", false)), "Valid mining site reports ok=true")
		_check(not bp._active_cnc4_key.is_empty(), "Valid mining preview created 3D C&C4 ghost")
		var active_root: Node3D = bp._cnc4_cache[bp._active_cnc4_key].root
		_check(is_instance_valid(active_root) and active_root.visible, "Valid mining 3D ghost is visible")
		_check(stage._build_ghost_mesh == null or not stage._build_ghost_mesh.visible, "Legacy flat PlaneMesh ghost stays hidden")
		_check(bp._last_screen_poly.size() >= 4, "Projected footprint polygon drawn on screen overlay")
		tiles.append(get_viewport().get_texture().get_image())

		# 2. Hold-LMB drag rotation (RA3 Uprising style) & verify KEY_R no longer rotates preview
		w.preview_override = Vector2.INF
		var before_key_r: int = w._build_facing
		var ev_r := InputEventKey.new()
		ev_r.keycode = KEY_R
		ev_r.pressed = true
		hud._unhandled_input(ev_r)
		_check(w._build_facing == before_key_r, "KEY_R no longer rotates build preview")

		var before_rot: float = active_root.rotation.y
		var start_sp: Vector2 = stage.world_2d_to_screen(valid_site, 0.0)
		_check(w.begin_build_rotate(valid_site, start_sp), "begin_build_rotate locks anchor on LMB press")
		_check(w.is_build_rotating(), "is_build_rotating is true while holding LMB")
		var drag_target := valid_site + Vector2(-180.0, 0.0) # -X -> facing 2 (SW)
		var drag_sp: Vector2 = stage.world_2d_to_screen(drag_target, 0.0)
		if drag_sp.distance_to(start_sp) < 30.0:
			drag_sp = start_sp + Vector2(-80.0, 40.0)
		w.update_build_rotate(drag_target, drag_sp)
		await _wait_frames(4)
		_check(w._build_facing == 2, "Hold-LMB drag toward -X sets facing=2 (SW)")
		_check(w.build_preview_world_pos(drag_target) == w.snap_build_pos(valid_site), "Anchor stays locked during drag rotation")
		_check(not is_equal_approx(before_rot, active_root.rotation.y), "3D ghost rotated to match mouse drag direction")
		tiles.append(get_viewport().get_texture().get_image()) # Q2: live hold-LMB rotation guide ring & ray!

		# Test cancel during hold-LMB rotation does not place building
		var count_before_cancel: int = w.buildings.size()
		w.cancel_build_rotate()
		_check(not w.is_build_rotating() and w.buildings.size() == count_before_cancel, "Cancelling drag rotation does not place building")

		# Test full hold-LMB drag -> release places building with rotated facing
		w.begin_build_rotate(valid_site, start_sp)
		var drag_nw := valid_site + Vector2(0.0, -180.0) # -Y -> facing 3 (NW)
		w.update_build_rotate(drag_nw, start_sp + Vector2(60.0, -60.0))
		_check(w._build_facing == 3, "Hold-LMB drag toward -Y sets facing=3 (NW)")
		_check(w.finish_build_rotate(false), "Releasing LMB finishes placement")
		await _wait_frames(3)
		var placed_stations: Array = w.buildings.filter(func(b): return is_instance_valid(b) and b.side == "ally" and b.building_id == mining.STATION)
		_check(placed_stations.size() == 1 and int(placed_stations[0].cnc4_facing) == 3, "Placed mining station kept dragged NW facing=3")
		if not placed_stations.is_empty():
			placed_stations[0].queue_free()
			await _wait_frames(2)

		# 3. MCV / Crawler deploy preview (mcv_site) with hold-LMB rotation
		w.armed_build = ""
		var mcv = w.spawn_unit("C4GDI_MCV", "ally", valid_site + Vector2(-120.0, 0.0))
		await _wait_frames(2)
		w.clear_selection()
		w.select_unit(mcv, false)
		w.arm_command("mcv_site")
		w.preview_override = valid_site
		stage.focus_world_2d(valid_site, true)
		await _wait_frames(6)
		_check(not bp._last_req.is_empty() and str(bp._last_req.mode) == "mcv_site", "mcv_site preview resolved on 3D stage")
		_check(not bp._active_cnc4_key.is_empty(), "mcv_site renders 3D Crawler ghost")
		tiles.append(get_viewport().get_texture().get_image())

		# 5. Classic 2D RA2 building preview (billboard ghost + build range preview)
		w.arm_command("")
		var yard = w._place_building("GACNST", "ally", valid_site + Vector2(140.0, 0.0), true)
		await _wait_frames(2)
		w.struct_ready["GAPOWR"] = 1
		w.set_build_mode("GAPOWR")
		var powr_site: Vector2 = w.snap_build_pos(yard.global_position + Vector2(-180.0, 40.0))
		w.preview_override = powr_site
		stage.focus_world_2d(powr_site, true)
		await _wait_frames(6)
		_check(not bp._last_req.is_empty() and str(bp._last_req.bid) == "GAPOWR", "RA2 building preview resolved on 3D stage")
		_check(is_instance_valid(bp._bb_mesh) and bp._bb_mesh.visible, "RA2 2D building renders translucent billboard ghost in 3D")
		_check(not w.build_range_preview.edges.is_empty(), "BuildRangePreview edges updated on 3D stage")
		tiles.append(get_viewport().get_texture().get_image())

		# Cancel placement hides all ghosts
		w.armed_build = ""
		w.preview_override = Vector2.INF
		await _wait_frames(3)
		_check(bp._last_req.is_empty(), "Clearing armed_build clears preview request")
		_check(not is_instance_valid(bp._bb_mesh) or not bp._bb_mesh.visible, "Clearing armed_build hides billboard ghost")

		if not out_dir.is_empty() and tiles.size() == 4:
			var tw := 640
			var th := 360
			var grid := Image.create(tw * 2, th * 2, false, Image.FORMAT_RGBA8)
			for idx in 4:
				var im: Image = tiles[idx].duplicate()
				im.convert(Image.FORMAT_RGBA8)
				im.resize(tw, th, Image.INTERPOLATE_BILINEAR)
				grid.blit_rect(im, Rect2i(0, 0, tw, th), Vector2i((idx % 2) * tw, (idx / 2) * th))
			grid.save_png(out_dir + "/build_preview_3d_verify.png")
	else:
		# Headless sanity: hold-LMB drag rotation + build_range_preview work without errors
		var bd := GameData.get_building(mining.STATION)
		var chk: Dictionary = w.build_spot_ok(valid_site, bd, true, "ally", null, false, null, false, w._build_facing)
		_check(bool(chk.get("ok", false)), "Headless build_spot_ok valid for mining station")
		w.preview_override = Vector2.INF
		_check(w.begin_build_rotate(valid_site, Vector2(400.0, 300.0)), "Headless begin_build_rotate works")
		w.update_build_rotate(valid_site + Vector2(-150.0, 0.0), Vector2(320.0, 320.0))
		_check(w._build_facing == 2, "Headless drag toward -X selects facing=2 (SW)")
		_check(w.build_preview_world_pos(valid_site + Vector2(-150.0, 0.0)) == w.snap_build_pos(valid_site), "Headless anchor stays locked while rotating")
		w.cancel_build_rotate()
		var brp = w.build_range_preview
		w.armed_build = mining.STATION
		w.preview_override = valid_site
		brp.update(w)
		_check(brp != null and not brp.edges.is_empty() and brp.expansion_edges.is_empty(), "Headless BuildRangePreview shows own range for mining station without expansion")
		w.armed_build = "GAPOWR"
		w.preview_override = valid_site
		brp.update(w)
		_check(brp != null, "Headless BuildRangePreview.update runs cleanly with world_mouse_pos")

	print("RA3_3D_BUILD_PREVIEW_RESULT PASS=%d FAIL=%d GPU=%s" % [_passed, _failed, str(is_gpu)])
	get_tree().quit(0 if _failed == 0 else 1)
