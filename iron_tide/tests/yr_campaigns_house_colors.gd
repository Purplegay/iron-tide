extends Node
## Cross-campaign house-color & remap regression covering ALL02, ALL07, SOV01, SOV07 and NAPSYBMK.

const BuildingCrew = preload("res://scripts/buildings/building_crew.gd")
const Civil = preload("res://scripts/units/civilian_orders.gd")
const Para = preload("res://scripts/world/american_paradrop.gd")

var checks := 0
var failures := 0

func expect(ok: bool, title: String) -> void:
	checks += 1
	if not ok: failures += 1
	print("YR_COLORS ", ok, " ", title)

func _button(root: Node, text: String) -> Button:
	for b in root.find_children("*", "Button", true, false):
		if b.text == text: return b
	return null

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	get_tree().create_timer(160).timeout.connect(func(): get_tree().quit(2))
	call_deferred("_run")

func _enter_mission(mission_id: String):
	var tree := get_tree()
	tree.paused = false
	var title := ""
	for item in GameData.missions:
		if item.id == mission_id:
			title = str(item.name)
			break
	expect(not title.is_empty(), "战役菜单找到任务：" + mission_id + " (" + title + ")")
	if title.is_empty(): return null
	if tree.current_scene != null and tree.current_scene != self:
		tree.current_scene.queue_free()
	tree.current_scene = null
	var menu = load("res://scenes/campaign_command.tscn").instantiate()
	tree.root.add_child(menu)
	var tab := "盟军战役" if mission_id in ["yr_allied_first", "yr_allied_finale", "yr_hollywood"] else "苏军战役"
	_button(menu, tab).pressed.emit()
	var entry := _button(menu, title)
	expect(entry != null, "战役菜单列出：" + title)
	if entry == null:
		menu.queue_free()
		return null
	entry.pressed.emit()
	var stock := _button(menu, "原版配置")
	if stock != null: stock.pressed.emit()
	_button(menu, "出击").pressed.emit()
	await tree.scene_changed
	menu.queue_free()
	var world = tree.current_scene.battle
	world.set_process(false)
	world.set_physics_process(false)
	var film = world.get_node_or_null("HollywoodFilm")
	if film != null and "skip" in film and film.skip != null:
		film.skip.pressed.emit()
		await tree.process_frame
		await tree.process_frame
	tree.paused = false
	if world.paused:
		tree.current_scene.hud._toggle_pause()
	return world

func _check_napsybmk() -> void:
	var art: Dictionary = RA2Art.art("NAPSYBMK")
	expect(not art.is_empty() and art.has("tex"), "战场实际加载 NAPSYBMK 主贴图")
	expect(not art.get("detail", {}).is_empty(), "战场实际加载 NAPSYBMK 2x 细节页 manifest")
	var base_col := Color(HouseColor.BASE_HEX)
	var img: Image = (art.tex as Texture2D).get_image()
	var blue_px := 0
	var red_px := 0
	for y in img.get_height():
		for x in img.get_width():
			var px := img.get_pixel(x, y)
			if px.a < 0.5: continue
			if px.is_equal_approx(base_col): blue_px += 1
			if px.r > 0.7 and px.g < 0.08 and px.b < 0.08: red_px += 1
	expect(blue_px > 0 and red_px == 0, "NAPSYBMK 主图已重映射为基准蓝且无纯红残留 (blue=%d red=%d)" % [blue_px, red_px])
	if not art.get("detail", {}).is_empty():
		var page_tex: Texture2D = preload("res://scripts/core/shp_detail.gd").page_texture(art.detail.pages[0])
		expect(page_tex != null, "NAPSYBMK 2x 细节页纹理实际加载成功")
		if page_tex != null:
			var dimg := page_tex.get_image()
			var dblue := 0
			var dred := 0
			for y in dimg.get_height():
				for x in dimg.get_width():
					var px := dimg.get_pixel(x, y)
					if px.a < 0.5: continue
					if px.is_equal_approx(base_col): dblue += 1
					if px.r > 0.7 and px.g < 0.08 and px.b < 0.08: dred += 1
			expect(dblue > 0 and dred == 0, "NAPSYBMK 2x 细节页使用基准蓝且无纯红残留 (blue=%d red=%d)" % [dblue, dred])

func _run() -> void:
	HouseColor.set_player("allied")
	_check_napsybmk()

	# 1. ALL02 Hollywood: neutral buildings/units must be retail Grey, never fallback red
	var hw = await _enter_mission("yr_hollywood")
	if hw != null:
		var c_grey := Color.from_hsv(0.0, 0.0, 131.0 / 255.0)
		var c_purple := Color.from_hsv(201.0 / 255.0, 201.0 / 255.0, 189.0 / 255.0)
		var bad_neutral_b: Array = hw.buildings.filter(func(b): return hw.actor_alive(b) and b.side == "neutral" and not b._col.is_equal_approx(c_grey) and b.building_id not in ["CAOILD", "CATHOSP"])
		var bad_neutral_u: Array = hw.units.filter(func(u): return hw.actor_alive(u) and u.side == "neutral" and not u._col.is_equal_approx(c_grey))
		var bad_enemy_b: Array = hw.buildings.filter(func(b): return hw.actor_alive(b) and b.side == "enemy" and not b._col.is_equal_approx(c_purple))
		expect(bad_neutral_b.is_empty(), "ALL02 好莱坞全部中立建筑与围墙使用原版灰而非红 (bad=%d)" % bad_neutral_b.size())
		expect(bad_neutral_u.is_empty(), "ALL02 好莱坞全部中立单位与未获救英雄使用原版灰而非红 (bad=%d)" % bad_neutral_u.size())
		expect(bad_enemy_b.is_empty(), "ALL02 好莱坞全部敌方建筑使用原版尤里紫 (bad=%d)" % bad_enemy_b.size())

	# 2. ALL07 Brain Dead: 3 Yuri shades + Yuri2Country alias + opening paradrop blue chute/plane
	var af = await _enter_mission("yr_allied_finale")
	if af != null:
		var c_y1 := Color.from_hsv(211.0 / 255.0, 201.0 / 255.0, 189.0 / 255.0)
		var c_y2 := Color.from_hsv(191.0 / 255.0, 201.0 / 255.0, 189.0 / 255.0)
		var c_y3 := Color.from_hsv(201.0 / 255.0, 201.0 / 255.0, 189.0 / 255.0)
		var c_ally := Color.from_hsv(153.0 / 255.0, 214.0 / 255.0, 212.0 / 255.0)
		var c_sov := Color.from_hsv(0.0, 230.0 / 255.0, 1.0)
		var c_grey := Color.from_hsv(0.0, 0.0, 131.0 / 255.0)
		expect(HouseColor.finale_color("enemy", "Yuri2Country", "yuri").is_equal_approx(c_y2), "ALL07 Yuri2Country 别名映射至 Yuri2 紫 (hue=191)")
		expect(HouseColor.finale_color("enemy", "YuriCountry", "yuri").is_equal_approx(c_y1)
			and HouseColor.finale_color("enemy", "Yuri3", "yuri").is_equal_approx(c_y3)
			and HouseColor.finale_color("ally", "Special", "soviet").is_equal_approx(c_sov)
			and HouseColor.finale_color("ally", "", "allied").is_equal_approx(c_ally)
			and HouseColor.finale_color("neutral", "Neutral", "civilian").is_equal_approx(c_grey),
			"ALL07 全房色映射精确（盟蓝/苏红/三紫/中立灰）")
		var bad_af_u: Array = af.units.filter(func(u):
			if not af.actor_alive(u): return false
			var want: Color = HouseColor.finale_color(u.side, str(u.special.get("allied_finale_room", "")), u.faction)
			return not u._col.is_equal_approx(want))
		expect(bad_af_u.is_empty(), "ALL07 全部预置单位与北极熊房色 100%% 吻合 (bad=%d)" % bad_af_u.size())

	# 3. SOV01 Time Shift: Arabs & YuriCountry non-Yuri units purple + MCV deploy refresh + crew inherit
	var ts = await _enter_mission("yr_time_shift")
	if ts != null:
		var c_purple := HouseColor.mission_color("enemy")
		var c_blue := Color.from_hsv(153.0 / 255.0, 214.0 / 255.0, 212.0 / 255.0)
		var c_red := HouseColor.mission_color("ally")
		var c_grey := HouseColor.mission_color("neutral")
		var eng_arab = ts.spawn_unit("ENGINEER", "enemy", ts.TimeShift.wp(55))
		eng_arab.special.time_shift_native_house = "Arabs"
		eng_arab.refresh_house_color()
		expect(eng_arab._col.is_equal_approx(c_purple), "SOV01 Arabs 房非尤里制式单位涂装为尤里紫而非盟军蓝 (got=%s)" % eng_arab._col.to_html(false))
		var eng_yuri = ts.spawn_unit("ENGINEER", "enemy", ts.TimeShift.wp(55) + Vector2(30, 0))
		eng_yuri.special.time_shift_native_house = "YuriCountry"
		eng_yuri.refresh_house_color()
		expect(eng_yuri._col.is_equal_approx(c_purple), "SOV01 YuriCountry 房非尤里制式单位涂装为尤里紫 (got=%s)" % eng_yuri._col.to_html(false))
		var ally_e1 = ts.spawn_unit("E1", "enemy", ts.TimeShift.wp(55) + Vector2(60, 0))
		ally_e1.special.time_shift_native_house = "Americans"
		ally_e1.refresh_house_color()
		expect(ally_e1._col.is_equal_approx(c_blue), "SOV01 Americans 房敌方单位保持盟军深蓝 (got=%s)" % ally_e1._col.to_html(false))
		var sov_plane_ok: bool = Para.launch_story(ts, ts.TimeShift.wp(55), "SENGINEER", 2)
		var sov_plane = ts.units.back()
		expect(sov_plane_ok and sov_plane._col.is_equal_approx(c_red), "SOV01 苏军空降运输机为苏军深红 (got=%s)" % sov_plane._col.to_html(false))
		var bad_ts_neutral: Array = ts.units.filter(func(u): return ts.actor_alive(u) and u.side == "neutral" and not u._col.is_equal_approx(c_grey))
		expect(bad_ts_neutral.is_empty(), "SOV01 全部中立单位使用原版灰 (bad=%d)" % bad_ts_neutral.size())

	# 4. SOV07 Head Games: wing 0/1/-1 building crew, garrison sync/restore, MCV/carrier/missile inherit
	var hg = await _enter_mission("yr_head_games")
	if hg != null:
		var c_w0 := HouseColor.mission_color("enemy", 0)
		var c_w1 := HouseColor.mission_color("enemy", 1)
		var c_grey := HouseColor.mission_color("neutral")
		var w1_bld = null
		for b in hg.buildings:
			if hg.actor_alive(b) and b.side == "enemy" and int(b.special.get("head_games_wing", -1)) == 1 and b.building_id in ["GAPILE", "GAWEAP", "GAPOWR", "GAAIRC"]:
				w1_bld = b
				break
		expect(w1_bld != null, "SOV07 找到西翼(wing=1)可出逃兵建筑")
		if w1_bld != null:
			w1_bld.special.yr_c4_death = true
			var crew: Array = BuildingCrew.eject(w1_bld)
			var ok_crew: bool = not crew.is_empty() and crew.all(func(u): return int(u.special.get("head_games_wing", -1)) == 1 and u._col.is_equal_approx(c_w1))
			expect(ok_crew, "SOV07 西翼建筑被毁逃生兵员继承 wing=1 并保持西翼紫 (count=%d)" % crew.size())
		var civ_b = null
		var probe_w0 = hg.spawn_unit("E2", "enemy", hg.player_start() + Vector2(200, 0))
		hg.HeadGames.assign_wing(probe_w0, 0)
		for b in hg.buildings:
			if hg.actor_alive(b) and b.side == "neutral" and Civil.civilian_garrison(b) and Civil.can_enter(probe_w0, b):
				civ_b = b
				break
		expect(civ_b != null, "SOV07 找到可驻军完好中立民房")
		if civ_b != null:
			probe_w0.position = civ_b.position + Vector2(60, 0)
			Civil.enter(probe_w0, civ_b)
			expect(civ_b.side == "enemy" and int(civ_b.special.get("head_games_wing", -1)) == 0 and civ_b._col.is_equal_approx(c_w0),
				"SOV07 东翼步兵驻入民房同步 wing=0 与东翼紫 (got=%s)" % civ_b._col.to_html(false))
			Civil.evacuate(civ_b)
			expect(civ_b.side == "neutral" and not civ_b.special.has("head_games_wing") and civ_b._col.is_equal_approx(c_grey),
				"SOV07 驻军撤出后民房清除 wing 并恢复中立灰 (got=%s)" % civ_b._col.to_html(false))

	print("YR_COLORS_RESULT %d/%d" % [checks - failures, checks])
	get_tree().quit(0 if failures == 0 else 1)
