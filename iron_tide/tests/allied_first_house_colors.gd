extends RefCounted
## Full house-color regression audit for ALL01UMD (yr_allied_first).

static func run(t, world) -> void:
	var ai: Dictionary = preload("res://data/ra2/allied_first_ai.json").data
	var c_blue: Color = HouseColor.first_room_color("Americans")
	var c_red: Color = HouseColor.first_room_color("French")
	var c_purple: Color = HouseColor.first_room_color("YuriCountry")
	var c_grey: Color = HouseColor.first_room_color("Neutral")

	# 1. All 17 retail rooms + 3 map house aliases
	var bad_rooms: Array[String] = []
	for room in ai.rooms.keys():
		var want_name: String = ai.rooms[room].color
		var hsv: Array = ai.colors[want_name]
		var want := Color.from_hsv(float(hsv[0]) / 255.0, float(hsv[1]) / 255.0, float(hsv[2]) / 255.0)
		if not HouseColor.first_room_color(room).is_equal_approx(want):
			bad_rooms.append(room)
	t.expect(bad_rooms.is_empty(), "原图全部 17 房色表解析精确匹配 (%d 异常)" % bad_rooms.size())
	t.expect(HouseColor.first_room_color("Soviet2 Country").is_equal_approx(c_red)
		and HouseColor.first_room_color("PowerHouse Country").is_equal_approx(c_grey)
		and HouseColor.first_room_color("Bridge Country").is_equal_approx(c_grey),
		"原图三处房名别名（Soviet2/PowerHouse/Bridge Country）精确归一化")

	# 2. Loaded PARACH texture & 2x detail page
	var parach_art: Dictionary = RA2Art.art("PARACH")
	t.expect(not parach_art.is_empty() and parach_art.has("tex"), "战场实际加载 PARACH 主贴图")
	t.expect(not parach_art.get("detail", {}).is_empty(), "战场实际加载 PARACH 双倍细节页 manifest")
	var parach_img: Image = (parach_art.tex as Texture2D).get_image()
	var base_blue_hits := 0
	var pure_red_hits := 0
	var base_col := Color(HouseColor.BASE_HEX)
	for y in parach_img.get_height():
		for x in parach_img.get_width():
			var px := parach_img.get_pixel(x, y)
			if px.a < 0.5: continue
			if px.is_equal_approx(base_col): base_blue_hits += 1
			if px.r > 0.7 and px.g < 0.08 and px.b < 0.08: pure_red_hits += 1
	t.expect(base_blue_hits > 0 and pure_red_hits == 0,
		"PARACH 主图房色阶已重映射为基准蓝且无纯红残留 (blue=%d red=%d)" % [base_blue_hits, pure_red_hits])
	if not parach_art.get("detail", {}).is_empty():
		var page0: Dictionary = parach_art.detail.pages[0]
		var page_tex: Texture2D = preload("res://scripts/core/shp_detail.gd").page_texture(page0)
		t.expect(page_tex != null, "PARACH 2x 细节页纹理实际加载成功")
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
			t.expect(dblue > 0 and dred == 0,
				"PARACH 2x 细节页使用基准蓝且无纯红残留 (blue=%d red=%d)" % [dblue, dred])

	# 3. Every preplaced building, overlay wall, unit & infantry on map
	var bad_buildings: Array[String] = []
	var bad_units: Array[String] = []
	var overlay_wall_count := 0
	for b in world.buildings:
		if not world.actor_alive(b): continue
		var room: String = str(b.special.get("allied_first_room", ""))
		if b.special.get("allied_first_overlay", false): overlay_wall_count += 1
		if room.is_empty():
			bad_buildings.append("%s(empty,side=%s,col=%s)" % [b.building_id, b.side, b._col.to_html(false)])
			continue
		var want: Color = HouseColor.first_room_color(room)
		if not b._col.is_equal_approx(want):
			bad_buildings.append("%s(room=%s,got=%s,want=%s)" % [b.building_id, room, b._col.to_html(false), want.to_html(false)])
	for u in world.units:
		if not world.actor_alive(u): continue
		var room: String = str(u.special.get("allied_first_room", ""))
		if room.is_empty():
			bad_units.append("%s(empty,side=%s,col=%s)" % [u.unit_id, u.side, u._col.to_html(false)])
			continue
		var want: Color = HouseColor.first_room_color(room)
		if not u._col.is_equal_approx(want):
			bad_units.append("%s(room=%s,got=%s,want=%s)" % [u.unit_id, room, u._col.to_html(false), want.to_html(false)])
	t.expect(bad_buildings.is_empty() and overlay_wall_count == 191,
		"全部预置建筑与 191 段覆盖围墙房色 100%% 匹配原图 (walls=%d bad=%d/%d %s)" % [overlay_wall_count, bad_buildings.size(), world.buildings.size(), str(bad_buildings.slice(0, 4))])
	t.expect(bad_units.is_empty(),
		"全部预置载具与步兵房色 100%% 匹配原图 (bad=%d/%d %s)" % [bad_units.size(), world.units.size(), str(bad_units.slice(0, 4))])

	# 4. Enemy AP_Paradrop (Africans -> Purple): PDPLANE + 5x INIT + chute material
	var prev_tree_paused: bool = world.get_tree().paused
	world.get_tree().paused = false
	var Para = preload("res://scripts/world/american_paradrop.gd")
	var drop_pt: Vector2 = world.AlliedFirst.wp(41)
	var entry_pt: Vector2 = world.AlliedFirst.wp(42)
	var tags := {"allied_first_room": "Africans", "allied_first_team": "0D2AF91C"}
	t.expect(Para.launch_story(world, drop_pt, "INIT", 5, entry_pt, tags, "enemy"), "敌方 AP_Paradrop (Africans) 成功起飞")
	var enemy_plane = world.units.back()
	t.expect(enemy_plane.unit_id == "PDPLANE"
		and enemy_plane.special.get("allied_first_room") == "Africans"
		and enemy_plane._col.is_equal_approx(c_purple)
		and enemy_plane.material is ShaderMaterial
		and (enemy_plane.material.get_shader_parameter("target_color") as Color).is_equal_approx(c_purple),
		"敌方空降运输机 PDPLANE 涂装与着色器均为原图尤里紫 (got=%s want=%s)" % [enemy_plane._col.to_html(false), c_purple.to_html(false)])
	var ticks := 0
	while world.actor_alive(enemy_plane) and int(enemy_plane.special.get("para_left", 0)) > 0 and ticks < 600:
		Para.fly(enemy_plane, 0.1)
		ticks += 1
	var para_inits: Array = world.units.filter(func(u): return world.actor_alive(u) and u.unit_id == "INIT" and u.special.get("allied_first_team") == "0D2AF91C")
	var bad_para_inits: Array = para_inits.filter(func(u): return (u.special.get("allied_first_room") != "Africans"
		or not u._col.is_equal_approx(c_purple)
		or not (u.material is ShaderMaterial)
		or not (u.material.get_shader_parameter("target_color") as Color).is_equal_approx(c_purple)))
	t.expect(para_inits.size() == 5 and bad_para_inits.is_empty(),
		"5 名敌方空降 INIT 与挂载降落伞材质均为原图尤里紫 (count=%d bad=%d)" % [para_inits.size(), bad_para_inits.size()])

	# 5. Allied Engineer Paradrop (Americans -> DarkBlue): PDPLANE + 4x ENGINEER
	t.expect(Para.launch_story(world, world.AlliedFirst.wp(142), "ENGINEER", 4, Vector2.INF, {"allied_first_room": "Americans", "allied_first_team": "0908B07C"}, "ally"),
		"我方空降工程师 (Americans) 成功起飞")
	var ally_plane = world.units.back()
	t.expect(ally_plane._col.is_equal_approx(c_blue)
		and ally_plane.material is ShaderMaterial
		and (ally_plane.material.get_shader_parameter("target_color") as Color).is_equal_approx(c_blue),
		"我方空降运输机 PDPLANE 涂装与着色器为盟军深蓝 DarkBlue (got=%s want=%s)" % [ally_plane._col.to_html(false), c_blue.to_html(false)])
	ticks = 0
	while world.actor_alive(ally_plane) and int(ally_plane.special.get("para_left", 0)) > 0 and ticks < 600:
		Para.fly(ally_plane, 0.1)
		ticks += 1
	var para_engs: Array = world.units.filter(func(u): return world.actor_alive(u) and u.unit_id == "ENGINEER" and u.special.get("allied_first_team") == "0908B07C")
	var bad_para_engs: Array = para_engs.filter(func(u): return (not u._col.is_equal_approx(c_blue)
		or not (u.material is ShaderMaterial)
		or not (u.material.get_shader_parameter("target_color") as Color).is_equal_approx(c_blue)))
	t.expect(para_engs.size() == 4 and bad_para_engs.is_empty(),
		"4 名我方空降工程师与挂载降落伞材质均为盟军深蓝 DarkBlue (count=%d bad=%d)" % [para_engs.size(), bad_para_engs.size()])

	# 6. Enemy retake engineer (contest_plants -> YuriCountry Purple)
	var p1 = world.AlliedFirst.site(world, "CAPOWR01")
	world.AlliedFirst.Orders.change_side(p1, "ally")
	var s: Dictionary = world.allied_state.allied_first
	s.plant_contests = {"CAPOWR01": 0.01}
	world.AlliedFirst.contest_plants(world, s, 0.1)
	var retakers: Array = world.units.filter(func(u): return world.actor_alive(u) and u.unit_id == "ENGINEER" and u.special.get("allied_first_retake") == "CAPOWR01")
	t.expect(retakers.size() == 1 and retakers[0]._col.is_equal_approx(c_purple),
		"敌方夺厂工程师涂装为尤里紫而非红色 (count=%d col=%s)" % [retakers.size(), retakers[0]._col.to_html(false) if retakers.size() > 0 else "none"])

	# 7. Opening fallback attack + Tanya + Carriers fallback paths
	world.AlliedFirst.send_opening_attack(world, s)
	var opening_inits: Array = world.units.filter(func(u): return world.actor_alive(u) and u.special.get("allied_first_team") == "09F3BC1C")
	t.expect(opening_inits.size() == 5 and opening_inits.all(func(u): return u._col.is_equal_approx(c_purple)),
		"开局旧路径 5 名尤里新兵全部为原图尤里紫 (count=%d)" % opening_inits.size())
	world.AlliedFirst.release_tanya(world, s, null)
	var tanyas: Array = world.units.filter(func(u): return world.actor_alive(u) and u.special.get("allied_first_tanya", false))
	t.expect(tanyas.size() == 1 and tanyas[0]._col.is_equal_approx(c_blue),
		"旧路径谭雅房色为 Americans 深蓝 (count=%d)" % tanyas.size())

	# 8. Civilian garrison sync & neutral restoration
	var Civil = preload("res://scripts/units/civilian_orders.gd")
	var civ_b = null
	var probe_e2 = world.spawn_unit("E2", "enemy", world.AlliedFirst.wp(41))
	probe_e2.special.allied_first_room = "Soviet2 Country"
	probe_e2.refresh_house_color()
	t.expect(probe_e2._col.is_equal_approx(c_red), "Soviet2 Country 别名步兵涂装为苏军深红")
	for b in world.buildings:
		if world.actor_alive(b) and b.side == "neutral" and Civil.civilian_garrison(b) and Civil.can_enter(probe_e2, b):
			civ_b = b
			break
	t.expect(civ_b != null, "找到可驻军完好中立民房：" + (civ_b.building_id if civ_b != null else "无"))
	if civ_b != null:
		probe_e2.position = civ_b.position + Vector2(60, 0)
		Civil.enter(probe_e2, civ_b)
		t.expect(civ_b.side == "enemy" and civ_b._col.is_equal_approx(c_red),
			"苏军步兵驻入中立民房后民房变为苏军深红 (side=%s room=%s got=%s)" % [civ_b.side, str(civ_b.special.get("allied_first_room")), civ_b._col.to_html(false)])
		Civil.evacuate(civ_b)
		t.expect(civ_b.side == "neutral" and civ_b.special.get("allied_first_room") == "Neutral" and civ_b._col.is_equal_approx(c_grey),
			"驻军撤出后民房恢复 Neutral 灰 (room=%s col=%s)" % [str(civ_b.special.get("allied_first_room")), civ_b._col.to_html(false)])

	# 9. CARRIER -> HORNET & DRED -> DMISL room inheritance
	var carrier = world.spawn_unit("CARRIER", "ally", world.AlliedFirst.wp(68))
	carrier.special.allied_first_room = "Americans"
	carrier.refresh_house_color()
	var dred = world.spawn_unit("DRED", "enemy", world.AlliedFirst.wp(68) + Vector2(220, 0))
	dred.special.allied_first_room = "French"
	dred.refresh_house_color()
	carrier.attack_target = dred
	carrier.attack_ordered = true
	carrier.logistics.tick_squadron(0.05)
	var hornets: Array = world.units.filter(func(u): return world.actor_alive(u) and u.unit_id == "HORNET" and u.logistics.carrier_owner == carrier)
	t.expect(not hornets.is_empty() and hornets[0]._col.is_equal_approx(c_blue),
		"航母舰载机 HORNET 继承 Americans 深蓝 (count=%d)" % hornets.size())
	var dmisl = preload("res://scripts/units/soviet_advanced.gd")._launch_missile(dred, carrier, dred.data.rocket, true, dred.position, 0.0)
	t.expect(dmisl != null and dmisl._col.is_equal_approx(c_red),
		"无畏舰导弹 DMISL 继承 French 深红 (got=%s)" % (dmisl._col.to_html(false) if dmisl != null else "null"))
	world.get_tree().paused = prev_tree_paused
