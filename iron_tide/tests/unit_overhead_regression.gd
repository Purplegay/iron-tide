extends "res://tests/base_recovery_regression.gd"

func _ready() -> void:
	output_dir = OS.get_environment("IRON_TIDE_REPORT_DIR")
	if output_dir.is_empty() or not ProjectSettings.get_setting("application/config/use_custom_user_dir", false):
		get_tree().quit(2)
		return
	start(MatchRules.EXTENDED)
	var point := Vector2(1200, 1200)
	battle.camera.position = point
	battle.camera.reset_smoothing()
	battle.camera.force_update_scroll()
	if DisplayServer.get_name() == "headless":
		check_flight_bars()
		check_deployed_bar()
	var inspected := {}
	for faction in ["allied", "soviet", "other"]:
		var roster := GameData.unit_index.keys() if faction == "other" else GameData.faction_unit_catalog(faction)
		check(not roster.is_empty(), faction + " roster loaded")
		for id in roster:
			if inspected.has(id): continue
			inspected[id] = true
			var u = battle.spawn_unit(id, "ally", point)
			u.selected = true
			u.hp *= 0.6
			u.queue_redraw()
			await get_tree().process_frame
			if DisplayServer.get_name() != "headless":
				await RenderingServer.frame_post_draw
				var bar: Rect2 = u.hp_bar_rect()
				var bounds: Rect2 = u._body_bounds
				check(bar.has_area() and bar.end.y < 0, id + " overhead bar above origin", bar)
				if u._ra3_model != null or not u._ra2.is_empty():
					check(bounds.has_area() and bar.end.y <= bounds.position.y - 4.0, id + " bar clears drawn body", [bar,bounds])
				if u._ra3_model != null and u._ra3_model.body_mask != null:
					var img: Image = u._ra3_model.body_mask.get_texture().get_image()
					var pixels := img.get_used_rect()
					if pixels.has_area():
						var rect: Rect2 = u._ra3_model.draw_rect
						var top := rect.position.y + rect.size.y * pixels.position.y / img.get_height()
						check(bar.end.y < top, id + " bar clears rendered 3D silhouette", [bar.end.y, top])
				elif u._art_frame >= 0 and u._ra2.get("img") != null:
					var src := RA2Art.src_rect(u._ra2, u._art_frame)
					var image: Image = u._ra2.img
					var pixels := image.get_region(Rect2i(src)).get_used_rect()
					var rect := RA2Art.draw_rect(u._ra2,u.radius,u._art_aframes,u._art_lift,u._art_sc)
					check(bar.end.y < rect.position.y + pixels.position.y * u._art_sc, id + " bar clears native frame")
			battle.units.erase(u)
			u.free()
	await finish()
	var report := FileAccess.open(output_dir.path_join("result.json"),FileAccess.WRITE)
	report.store_string(JSON.stringify({"checks":checks,"failed":failed}))
	report.close()
	get_tree().quit(0 if failed == 0 else 1)

func check_flight_bars() -> void:
	for id in ["C4GDI_ORCA","C4GDI_KODIAK","C4GDI_MCV_SUP"]:
		var u: Unit = battle.spawn_unit(id,"ally",Vector2(1200,1200))
		var m = preload("res://scripts/units/cnc4_unit_model.gd").new()
		m.actor = u
		u.add_child(m)
		m._build()
		u._ra3_model = m
		for level in [0.0,0.5,1.0,0.5,0.0]:
			u.logistics.air_lift = level
			m.sync_pose()
			var bounds: Rect2 = m.projected_body_bounds()
			var bar := u.hp_bar_rect()
			check(bounds.has_area() and is_equal_approx(bar.end.y,bounds.position.y-5.0) and is_equal_approx(bar.get_center().x,bounds.get_center().x),id+" current pose "+str(level), [bounds,bar])
			# Simulate HUD drawing before the next body redraw.
			u._body_bounds = bounds
		battle.units.erase(u)
		u.free()

func check_deployed_bar() -> void:
	var b: Building = battle._place_building("C4GDI_CRAWLER_SUP", "ally", Vector2(1050, 1200), true)
	var model := Cnc4BuildingModel.new_for_data({"cnc4_model":true})
	model.actor = b
	b.add_child(model)
	model._build()
	b._cnc4_model = model
	model.sync_pose(true)
	var bounds := model.projected_body_bounds()
	var bar := b.hp_bar_rect()
	check(bounds.has_area() and is_equal_approx(bar.end.y, bounds.position.y - 6.0) and is_equal_approx(bar.get_center().x, bounds.get_center().x), "deployed support crawler bar", [bar, bounds])
