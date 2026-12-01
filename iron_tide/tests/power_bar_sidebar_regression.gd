extends Node
## 验证电量条位于建造单位侧栏左侧（对齐 RA2 / 尤里的复仇侧栏布局），且多分辨率下无重叠或挤压。

var checks: Array = []
var failed := 0

func check(ok: bool, label: String, details = "") -> void:
	checks.append({"name": label, "passed": ok, "details": str(details)})
	if not ok:
		failed += 1
		print("FAIL ", label, " ", details)

func _settle() -> void:
	for _i in range(6):
		await get_tree().process_frame
	if DisplayServer.get_name() != "headless":
		await RenderingServer.frame_post_draw

func _ready() -> void:
	if not OS.get_user_data_dir().contains("CodexIronTideValidation"):
		get_tree().quit(2)
		return
	var stage := SubViewport.new()
	stage.size = Vector2i(1600, 900)
	stage.world_2d = World2D.new()
	stage.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(stage)

	for entry in [
		{"mode": MatchRules.RA2, "country": "美国"},
		{"mode": MatchRules.EXTENDED, "country": "苏俄"},
	]:
		var mode: String = entry.mode
		var country: String = entry.country
		BattleRequest.configure_skirmish(mode, {"country": country, "map_size": 3200, "starting_funds": 8000})
		var screen = load("res://scenes/battle.tscn").instantiate()
		stage.add_child(screen)
		var hud = screen.hud
		for b in screen.battle.buildings:
			b._buildup_play = -1.0
		var infantry = screen.battle.spawn_unit("E1", "ally", screen.battle.camera.position)
		screen.process_mode = Node.PROCESS_MODE_DISABLED
		hud.process_mode = Node.PROCESS_MODE_ALWAYS
		hud.set_process(false)
		hud._refresh_production()
		hud._refresh_top()
		Ra3Skin.upgrade_tree(hud.get_child(0), hud._faction_accent())

		var prefix := "%s/%s: " % [mode, country]
		check(hud.prod_panel.is_ancestor_of(hud.power_bar), prefix + "power_bar mounted inside prod_panel")
		check(not hud._minimap_frame.is_ancestor_of(hud.power_bar), prefix + "power_bar removed from minimap frame")
		check(hud.power_bar.vertical, prefix + "power_bar is vertical")
		check(hud.power_bar.mouse_filter == Control.MOUSE_FILTER_PASS, prefix + "power_bar accepts hover tooltip")
		check("耗电 / 供电" in hud.power_bar.tooltip_text, prefix + "power_bar tooltip populated", hud.power_bar.tooltip_text)

		for dims in [Vector2i(1280, 720), Vector2i(1600, 900), Vector2i(1920, 1080), Vector2i(2560, 1440)]:
			stage.size = dims
			hud._layout_hud()
			await _settle()
			var tag := "%s%dx%d: " % [prefix, dims.x, dims.y]
			var bounds := Rect2(Vector2.ZERO, Vector2(dims))
			var prod_rect: Rect2 = hud.prod_panel.get_global_rect()
			var bar_rect: Rect2 = hud.power_bar.get_global_rect()
			var scroll_rect: Rect2 = hud._prod_scroll.get_global_rect()
			var map_frame_rect: Rect2 = hud._minimap_frame.get_global_rect()
			var map_rect: Rect2 = hud.minimap.get_global_rect()

			check(bounds.encloses(prod_rect), tag + "prod_panel fits viewport", prod_rect)
			check(prod_rect.encloses(bar_rect), tag + "power_bar fits inside prod_panel", [prod_rect, bar_rect])
			check(bar_rect.size.x >= 10.0 and bar_rect.size.y >= scroll_rect.size.y - 1.0,
				tag + "power_bar spans build area height", [bar_rect.size, scroll_rect.size])
			check(bar_rect.end.x <= scroll_rect.position.x + 0.5,
				tag + "power_bar is strictly left of build catalog", [bar_rect, scroll_rect])
			check(not bar_rect.intersects(scroll_rect),
				tag + "power_bar does not overlap build scroll", [bar_rect, scroll_rect])
			check(not map_frame_rect.intersects(bar_rect),
				tag + "power_bar is separated from minimap frame", [map_frame_rect, bar_rect])
			var left_pad := map_rect.position.x - map_frame_rect.position.x
			var right_pad := map_frame_rect.end.x - map_rect.end.x
			check(absf(left_pad - right_pad) <= 2.0,
				tag + "minimap is horizontally symmetric without power_bar", [left_pad, right_pad])
			for id in hud._prod_buttons:
				var btn: Button = hud._prod_buttons[id]
				var br := btn.get_global_rect()
				var cap: Label = hud._prod_status_labels[id]
				check(br.position.x >= bar_rect.end.x - 0.5 and br.end.x <= prod_rect.end.x + 0.5,
					tag + "cameo card clears power_bar and stays inside prod_panel: " + id, [bar_rect.end.x, br, prod_rect.end.x])
				check(cap.size.x >= 70.0 and cap.size.y >= 20.0 and br.encloses(cap.get_global_rect()),
					tag + "cameo caption readable: " + id, [cap.size, br])

			screen.battle.select_unit(infantry, false)
			screen.battle._emit_selection()
			hud.set_production_collapsed(true, false)
			await _settle()
			var collapsed_bar: Rect2 = hud.power_bar.get_global_rect()
			var strip_rect: Rect2 = hud.sel_strip.get_global_rect()
			check(hud.power_bar.is_visible_in_tree(), tag + "power_bar stays visible when deck collapsed with selection")
			check(collapsed_bar.end.x <= strip_rect.position.x + 0.5 and not collapsed_bar.intersects(strip_rect),
				tag + "power_bar clears selection strip when collapsed", [collapsed_bar, strip_rect])
			hud.set_production_collapsed(false, false)
			screen.battle.clear_selection()
			screen.battle._emit_selection()
			await _settle()

		hud.power_bar.set_power(300.0, 120.0)
		check(not hud.power_bar.is_low_power() and is_equal_approx(hud.power_bar.produced, 300.0) and is_equal_approx(hud.power_bar.drain, 120.0),
			prefix + "power_bar normal state")
		hud.power_bar.set_power(100.0, 240.0)
		check(hud.power_bar.is_low_power(), prefix + "power_bar low-power state")

		screen.free()
		await get_tree().process_frame

	var out_dir := OS.get_environment("IRON_TIDE_REPORT_DIR")
	if not out_dir.is_empty():
		var f := FileAccess.open(out_dir.path_join("result.json"), FileAccess.WRITE)
		f.store_string(JSON.stringify({"checks": checks, "failed": failed}, "  "))
		f.close()
	print("POWER_BAR_SIDEBAR checks=", checks.size(), " failed=", failed)
	get_tree().quit(0 if failed == 0 else 1)
