extends Node

var failures := 0
var checks := 0
var folder := ""

func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		print("FAIL ", message)

func frames(n: int) -> void:
	for _i in n:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw

func pick(picker: OptionButton, id: String) -> void:
	for i in picker.item_count:
		if str(picker.get_item_metadata(i)) == id:
			picker.select(i)
			picker.item_selected.emit(i)
			return
	check(false, "missing option " + id)

func _ready() -> void:
	folder = OS.get_environment("IRON_TIDE_REPORT_DIR")
	if folder.is_empty() or not ProjectSettings.get_setting("application/config/use_custom_user_dir", false):
		print("FAIL missing IRON_TIDE_REPORT_DIR or isolated user dir")
		get_tree().quit(2)
		return
	DirAccess.make_dir_recursive_absolute(folder)
	MetaProgress.reset_save()
	MetaProgress.owned_cosmetics["casemate_frame"] = true
	MetaProgress.house_color = "red"
	HouseColor.set_player("red")

	var shop = load("res://scenes/paint.tscn").instantiate()
	add_child(shop)
	await frames(3)
	await check_casemate_frame(shop)
	await check_house_colors(shop)
	shop.free()

	print("TNKD_EXOFRAME_REGRESSION checks=%d failures=%d" % [checks, failures])
	get_tree().quit(0 if failures == 0 else 1)

func check_casemate_frame(shop) -> void:
	pick(shop.units, "TNKD")
	await frames(2)
	var display = shop.preview
	var actor = display.actor
	var picker = shop.slots.find_child("skin", true, false)
	check(picker != null, "TNKD exposes skin picker")
	pick(picker, "casemate_frame")
	display._inspect()
	display.set_process(false)

	# 1. All 32 facings differ from stock and preserve exact native muzzle
	var facings: Dictionary = {}
	for i in 32:
		display.view_heading = Iso.eff_angle() + TAU * i / 32.0
		display._display_heading()
		display.try_outfit("skin", "stock")
		await frames(1)
		var original: Image = display.viewport.get_texture().get_image()
		var muzzle: Vector2 = actor._weapon_muzzle()
		display.try_outfit("skin", "casemate_frame")
		await frames(1)
		var fitted: Image = display.viewport.get_texture().get_image()
		check(fitted.get_data() != original.get_data() and actor._weapon_muzzle().is_equal_approx(muzzle),
			"visible exoframe, identical native muzzle at facing " + str(i))
		facings[actor._art_frame] = true
		if i in [0, 4, 12, 22, 28]:
			fitted.save_png(folder.path_join("tnkd-red-%02d.png" % i))
		if i == 0:
			original.save_png(folder.path_join("tnkd-stock-00.png"))
	check(facings.size() == 32 and actor._ra2_tur.is_empty(), "all 32 native casemate facings covered")

	# 2. Fixed casemate ignores independent turret aim
	var before: Image = display.viewport.get_texture().get_image()
	actor.turret_angle += PI / 2
	actor.queue_redraw()
	await frames(1)
	check(before.get_data() == display.viewport.get_texture().get_image().get_data(),
		"fixed casemate fittings ignore independent turret aim")

	# 3. Long hold hue swap & pulse while holding
	var half_cycles: Array[Image] = []
	display.view_heading = Iso.eff_angle() + 0.38
	display._display_heading()
	actor.velocity = Vector2.ZERO
	for second in [0.0, 4.0, 8.0, 2.0, 6.0, 3.5]:
		actor.casemate_thruster.light_time = second
		actor.queue_redraw()
		await frames(2)
		half_cycles.append(display.viewport.get_texture().get_image())
	var swaps := 0
	for y in half_cycles[0].get_height():
		for x in half_cycles[0].get_width():
			var a := half_cycles[0].get_pixel(x, y)
			var b := half_cycles[1].get_pixel(x, y)
			if (a.r - a.b) * (b.r - b.b) < -0.12:
				swaps += 1
	check(swaps > 6, "lamps exchange hues after a long hold (%d)" % swaps)
	check(half_cycles[0].get_data() != half_cycles[3].get_data(), "lamps pulse while colour holds")

	# 4. Both flanks: independent cannon heartbeat, gradual side breathing, mirrored top/bottom order
	var ordering: Array[float] = []
	for flank in 2:
		display.view_heading = Iso.eff_angle() + flank * PI
		display._display_heading()
		var previous: Image = null
		var opposed := false
		var side_peak_step := 0.0
		var last_sec := 0.0
		for sec in [0.0, 0.1, 0.27, 0.38, 0.6, 0.85, 1.0, 1.25]:
			actor.casemate_thruster.light_time = sec
			actor.queue_redraw()
			await frames(1)
			var shot: Image = display.viewport.get_texture().get_image()
			if previous != null:
				var red_up := 0
				var blue_up := 0
				var red_down := 0
				var blue_down := 0
				for y in range(0, shot.get_height(), 2):
					for x in range(0, shot.get_width(), 2):
						var a := previous.get_pixel(x, y)
						var b := shot.get_pixel(x, y)
						if y >= int(shot.get_height() * 0.62):
							if sec - last_sec < 0.15:
								side_peak_step = maxf(side_peak_step, maxf(absf(a.r - b.r), absf(a.b - b.b)))
							continue
						if y > shot.get_height() * 0.58:
							continue
						if b.r > b.b + 0.10:
							if b.r > a.r + 0.06: red_up += 1
							if b.r < a.r - 0.06: red_down += 1
						if b.b > b.r + 0.10:
							if b.b > a.b + 0.06: blue_up += 1
							if b.b < a.b - 0.06: blue_down += 1
				opposed = opposed or mini(red_up, blue_down) > 5 or mini(red_down, blue_up) > 5
			previous = shot
			last_sec = sec
		check(opposed, "cannon feeds heartbeat independently on flank " + str(flank))
		check(side_peak_step > 0.01 and side_peak_step < 0.10,
			"side tubes breathe gradually without heartbeat spike: %.4f" % side_peak_step)
		var endpoints: Array[Image] = []
		for sec in [0, 4]:
			actor.casemate_thruster.light_time = sec
			actor.queue_redraw()
			await frames(2)
			var image: Image = display.viewport.get_texture().get_image()
			endpoints.append(image)
			image.save_png(folder.path_join("tubes-%d-%d.png" % [flank, sec]))
		var warm_y := 0.0
		var cold_y := 0.0
		var warm := 0
		var cold := 0
		for y in range(roundi(endpoints[0].get_height() * 0.62), endpoints[0].get_height()):
			for x in endpoints[0].get_width():
				var a := endpoints[0].get_pixel(x, y)
				var b := endpoints[1].get_pixel(x, y)
				if a.r - a.b > 0.16 and b.b - b.r > 0.16:
					warm += 1
					warm_y += y
				if a.b - a.r > 0.16 and b.r - b.b > 0.16:
					cold += 1
					cold_y += y
		check(warm > 30 and cold > 30, "both bright red and bright blue tubes swap on flank %d (%d, %d)" % [flank, warm, cold])
		ordering.append(warm_y / maxi(warm, 1) - cold_y / maxi(cold, 1))
	check(ordering[0] * ordering[1] < -4, "top and bottom tube order mirrored across flanks (%.1f, %.1f)" % [ordering[0], ordering[1]])

	# 5. Rear turbine: blue exhaust on red armor, spinning rotor, compact full jet
	display.view_heading = Iso.eff_angle() + TAU * 22 / 32
	display._display_heading()
	actor.casemate_thruster.light_time = 8.0
	actor.queue_redraw()
	await frames(2)
	var parked: Image = display.viewport.get_texture().get_image()
	parked.save_png(folder.path_join("turbine-parked.png"))
	actor.velocity = Vector2.from_angle(actor.hull_angle) * actor.move_speed
	actor.casemate_thruster.tick(actor, 0.25)
	actor.queue_redraw()
	await frames(2)
	var driving: Image = display.viewport.get_texture().get_image()
	driving.save_png(folder.path_join("turbine-ignition.png"))
	var blue_flame := 0
	var red_flame := 0
	for y in driving.get_height():
		for x in driving.get_width():
			var on := driving.get_pixel(x, y)
			var off := parked.get_pixel(x, y)
			if on.b * on.a - off.b * off.a > 0.13 and on.b > on.r + 0.08: blue_flame += 1
			if on.r * on.a - off.r * off.a > 0.20 and on.r > on.b + 0.14: red_flame += 1
	check(blue_flame > 8 and red_flame == 0, "turbine exhaust stays blue on red armor (%d blue, %d red)" % [blue_flame, red_flame])
	check(actor.casemate_thruster.rotor_angle > 0.5 and actor.casemate_thruster.powered_time < actor.CasemateFrame.WINDUP,
		"rotor spins during ignition before jet expansion")
	var base_phase: Image = driving
	actor.casemate_thruster.tick(actor, 0.3)
	actor.queue_redraw()
	await frames(2)
	check(base_phase.get_data() != display.viewport.get_texture().get_image().get_data(),
		"quarter-turn advances visible flame around rim while neon holds")
	for _i in 100:
		actor.casemate_thruster.tick(actor, 1.0 / 60.0)
	actor.queue_redraw()
	await frames(2)
	var burning: Image = display.viewport.get_texture().get_image()
	burning.save_png(folder.path_join("turbine-afterburn.png"))
	var expanded := 0
	for y in burning.get_height():
		for x in burning.get_width():
			var on := burning.get_pixel(x, y)
			var off := base_phase.get_pixel(x, y)
			if on.b * on.a - off.b * off.a > 0.20 and on.b - on.r > 0.15:
				expanded += 1
	check(expanded > 100, "compact full jet visible beyond ignition (%d pixels)" % expanded)
	actor.velocity = Vector2.ZERO
	actor.casemate_thruster.tick(actor, 2.0)

func check_house_colors(shop) -> void:
	var display = shop.preview
	var actor = display.actor
	display.view_heading = Iso.eff_angle() + TAU * 4 / 32.0
	display._display_heading()
	actor.casemate_thruster.light_time = 0.0
	var shots: Dictionary = {}
	for color_id in ["blue", "red", "gold", "green"]:
		HouseColor.set_player(color_id)
		HouseColor.apply_to(actor, "ally", "#57a8ff")
		actor.queue_redraw()
		await frames(2)
		var img: Image = display.viewport.get_texture().get_image()
		shots[color_id] = img
		img.save_png(folder.path_join("tnkd-house-%s.png" % color_id))
	# Verify house color panels actually remap visibly between blue, red, gold, and green
	var img_b: Image = shots["blue"]
	var img_r: Image = shots["red"]
	var img_g: Image = shots["green"]
	var diff_rb := 0
	var diff_bg := 0
	for y in img_b.get_height():
		for x in img_b.get_width():
			var b: Color = img_b.get_pixel(x, y)
			var r: Color = img_r.get_pixel(x, y)
			var g: Color = img_g.get_pixel(x, y)
			if absf(b.r - r.r) + absf(b.b - r.b) > 0.35:
				diff_rb += 1
			if absf(b.g - g.g) + absf(b.b - g.b) > 0.35:
				diff_bg += 1
	check(diff_rb > 200 and diff_bg > 200, "house color remaps armor panels cleanly (rb=%d, bg=%d)" % [diff_rb, diff_bg])
