extends Node

const CP = preload("res://scripts/rules/cnc4_command_points.gd")
const ENG := "C4GDI_ENGINEER"
const AIR := "C4GDI_ORCA"
var failed := 0

func check(ok: bool, label: String) -> void:
	print("CP ", ok, " ", label)
	if not ok: failed += 1

func _ready() -> void:
	await get_tree().process_frame
	MetaProgress.cnc4_commander = {"GDI":{"xp":1000000,"grants":{}}}
	BattleRequest.configure_skirmish(MatchRules.RA2, {
		"country":"GDI (C&C4)", "enemy_country":"GDI (C&C4)", "map_layout":"coast",
		"map_size":3200, "starting_funds":50000, "opening":"prebuilt",
		"fog_of_war":false, "cnc4_crawler_class":"support"})
	var screen = load("res://scenes/battle.tscn").instantiate()
	add_child(screen)
	await get_tree().process_frame
	var w = screen.battle
	w.paused = false
	var b = Cnc4Progression.find_crawler(w, "ally")
	for _i in 30:
		if b != null and not b.is_cnc4_unpacking(): break
		if b != null: b._process(0.25)
	check(CP.limit("ally") == 90 and CP.COST.size() == 35, "solo and roster")
	var original := BattleRequest.house_teams.duplicate()
	BattleRequest.house_teams.assign({"ally":1,"enemy":2,"a":1,"b":1,"c":1,"d":1})
	check(CP.limit("ally") == 50 and CP.limit("enemy") == 90, "independent teams")
	BattleRequest.house_teams.assign(original)
	for side in ["ally", "enemy"]:
		var start := CP.usage(w, side)
		print("CP opening ", side, " ", start)
		for i in range((81 - start.x - start.y) / 3):
			w.spawn_unit(ENG, side, Vector2(700 + i * 25, 900))
		check(CP.usage(w, side).x + CP.usage(w, side).y == 81, "fixture " + side)
		if side == "enemy":
			var ai = Cnc4Progression.find_crawler(w, side)
			check(ai != null and ai.enqueue_many(ENG, 5) == 3 and not ai.can_queue(ENG), "AI batch limit")
	check(b.enqueue(AIR) and b.enqueue_many(ENG, 5) == 1, "parallel reservation")
	check(CP.usage(w,"ally") == Vector2i(81,9) and not b.can_queue(ENG) and b.queue_block_reason(ENG).contains("指挥点"), "exact cap")
	check(Cnc4PlayerPowers.cast_reason(w,"ally","SpecialPower_GDI_EngineerElite").contains("指挥点"), "drop blocked")
	var bar = screen.hud._cnc4_powers_bar
	bar._process(0.3)
	screen.hud._refresh_top()
	check(bar._points.text.contains("90/90") and bar._points.text.contains("在训 9"), "HUD powers bar CP")
	check(bar._points_bar.living == 81 and bar._points_bar.queued == 9 and bar._points_bar.limit == 90, "HUD powers CP bar")
	bar._toggle_btn.pressed.emit()
	check(bar._cp_box.visible and not bar._grid.visible, "HUD powers CP stays visible when collapsed")
	bar._toggle_btn.pressed.emit()
	check(screen.hud._cnc4_cp_plate.visible and screen.hud._cnc4_cp_label.text.contains("90 / 90") and screen.hud._cnc4_cp_label.text.contains("+9在训") and screen.hud._cnc4_cp_remain.text == "已满", "HUD minimap CP plate")
	check(screen.hud._cnc4_cp_bar.living == 81 and screen.hud._cnc4_cp_bar.queued == 9 and screen.hud._cnc4_cp_bar.limit == 90, "HUD minimap CP bar")
	screen.hud.select_prod_tab("air")
	screen.hud._update_production_live()
	check(screen.hud._prod_buttons[AIR].introduction_tooltip.contains("6 指挥点"), "unit tooltip")
	var air_badge: Label = screen.hud._prod_cp_badges.get(AIR)
	check(is_instance_valid(air_badge) and air_badge.text == "6点" and air_badge.get_theme_color(&"font_color") == Color("#ff6b5e"), "cameo CP badge full warning")
	var out_dir := OS.get_environment("IRON_OUT")
	if not out_dir.is_empty() and DisplayServer.get_name() != "headless":
		await get_tree().process_frame
		await get_tree().process_frame
		var img := get_viewport().get_texture().get_image()
		if img != null:
			img.save_png(out_dir.path_join("cp_hud.png"))
	check(not b.enqueue("C4GDI_SHEPPARD"), "third lane shares limit")
	var snapshot = preload("res://scripts/save/battle_snapshot.gd").new().capture(w)
	b.cancel_at(0)
	check(CP.usage(w,"ally").y == 3 and b.can_queue(AIR), "cancel returns six")
	screen.hud._refresh_top()
	screen.hud._update_production_live()
	check(screen.hud._cnc4_cp_remain.text == "余 6" and air_badge.get_theme_color(&"font_color") == Color("#9ce6ff"), "cancel updates HUD and cameo badge")
	preload("res://scripts/save/battle_snapshot.gd").new().restore(w, bytes_to_var(var_to_bytes(snapshot)))
	b = Cnc4Progression.find_crawler(w,"ally")
	check(CP.usage(w,"ally") == Vector2i(81,9) and not b.enqueue(ENG), "snapshot restore")
	for u in w.units:
		if u.side == "ally" and u.unit_id == ENG:
			u._die()
			break
	check(CP.usage(w,"ally") == Vector2i(78,9) and b.enqueue(ENG) and not b.enqueue(ENG), "death releases once")
	w.paused = false
	for i in 150:
		b._process(0.5)
		for u in w.units:
			if is_instance_valid(u) and u.special.has("production_exit_point"):
				ProductionExit.tick_rollout(u, 0.1)
		if b.production.is_empty(): break
	print("CP rollout ", b.production, " ", CP.usage(w,"ally"), " ", w.paused, " ", w.funds)
	check(b.production.is_empty() and CP.usage(w,"ally") == Vector2i(90,0), "orders become living without double charge")
	check(CP.reason(w,"ally","E1").is_empty() and CP.reason(w,"ally","C4GDI_MCV").is_empty(), "non-GDI and crawler exempt")
	print("CP_DONE failed=", failed)
	get_tree().quit(int(failed > 0))

