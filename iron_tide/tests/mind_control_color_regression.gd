extends Node

const Snapshot = preload("res://scripts/save/battle_snapshot.gd")
const Psychic = preload("res://scripts/world/yuri_support.gd")
const Yuriko = preload("res://scripts/units/yuriko.gd")
const Sites = preload("res://scripts/world/civilian_sites.gd")

var checks := 0
var failed := 0
var _saved_player_color := "allied"

func check(ok: bool, label: String, detail = null) -> void:
	checks += 1
	if not ok:
		failed += 1
		if detail != null:
			print("失败：%s | %s" % [label, str(detail)])
		else:
			print("失败：" + label)
	else:
		print("通过：" + label)

func _ready() -> void:
	_saved_player_color = HouseColor.player_id
	run.call_deferred()

func _load_battle_scene() -> Battle:
	var scene := (load("res://scenes/battle.tscn") as PackedScene).instantiate()
	get_tree().root.add_child(scene)
	await get_tree().process_frame
	var world: Battle = scene.battle
	world.paused = true
	return world

func _close_world(world: Battle) -> void:
	if is_instance_valid(world):
		var screen := world.get_parent()
		if is_instance_valid(screen):
			screen.queue_free()
		else:
			world.queue_free()
	await get_tree().process_frame
	await get_tree().process_frame

func _mind_control(controller, target) -> void:
	if controller is Unit:
		if controller.unit_id == "MIND":
			controller.special.get_or_add("mind_links", []).append(target)
		controller.special.controlled = target
	elif controller is Building:
		controller.special.get_or_add("tower_links", []).append(target)
	AlliedAbilities.apply_mind_control(controller, target)

func _matches_color(actor, expected: Color) -> bool:
	if not is_instance_valid(actor) or not actor._col.is_equal_approx(expected):
		return false
	var hex := "#" + expected.to_html(false)
	if hex == HouseColor.BASE_HEX and actor.material == null:
		return true
	if actor.material is ShaderMaterial and actor.material.shader == HouseColor.shader_res():
		return (actor.material.get_shader_parameter("target_color") as Color).is_equal_approx(expected)
	return true

func test_1v1_no_houses_and_player_colors() -> void:
	for player_color_id: String in ["allied", "red"]:
		HouseColor.set_player_id(player_color_id)
		BattleRequest.configure_skirmish(MatchRules.EXTENDED, {
			"country": "美国",
			"enemy_country": "尤里",
			"difficulty": 1,
			"map_layout": "coast",
			"map_size": 2400,
			"starting_funds": 10000,
			"fog_of_war": false
		})
		BattleRequest.freeze_combat_context()
		var world := await _load_battle_scene()
		var expected_yuri := HouseColor.enemy_color_for(str(GameData.get_faction("yuri").color))
		var expected_ally := HouseColor.player_color()
		var p := Vector2(1100, 1100)

		var enemy_yuri: Unit = world.spawn_unit("YURI", "enemy", p)
		var enemy_prime: Unit = world.spawn_unit("YURIPR", "enemy", p + Vector2(0, 120))
		var enemy_mind: Unit = world.spawn_unit("MIND", "enemy", p + Vector2(0, 240))
		var enemy_tower: Building = world._place_building("YAPSYT", "enemy", p + Vector2(0, 360), true)
		var enemy_dom: Building = world._place_building("YAPPET", "enemy", p + Vector2(0, 520), true)
		var ally_mtnk: Unit = world.spawn_unit("MTNK", "ally", p + Vector2(120, 0))
		var ally_htnk: Unit = world.spawn_unit("HTNK", "ally", p + Vector2(120, 240))
		var ally_sref: Unit = world.spawn_unit("SREF", "ally", p + Vector2(120, 360))
		var ally_powr: Building = world._place_building("GAPOWR", "ally", p + Vector2(140, 120), true)
		var ally_fv: Unit = world.spawn_unit("FV", "ally", p + Vector2(260, 0))
		var ally_gi: Unit = world.spawn_unit("E1", "ally", p + Vector2(260, 20))
		ally_fv.logistics.passengers.append(ally_gi)
		ally_gi.set_stowed(ally_fv)

		check(_matches_color(enemy_yuri, expected_yuri), "[%s] 1v1 敌方尤里本体使用尤里房色" % player_color_id, [enemy_yuri._col, expected_yuri])

		# 1. Yuri Clone mind-controls Allied MTNK
		_mind_control(enemy_yuri, ally_mtnk)
		check(ally_mtnk.side == "enemy" and _matches_color(ally_mtnk, expected_yuri),
			"[%s] 敌方尤里心控盟军灰熊坦克变为尤里房色" % player_color_id, [ally_mtnk._col, expected_yuri])

		# 2. Mastermind mind-controls Soviet HTNK and IFV with passenger
		_mind_control(enemy_mind, ally_htnk)
		_mind_control(enemy_mind, ally_fv)
		check(_matches_color(ally_htnk, expected_yuri) and _matches_color(ally_fv, expected_yuri) and _matches_color(ally_gi, expected_yuri),
			"[%s] 敌方控制车心控苏军坦克与乘员均变为尤里房色" % player_color_id, [ally_htnk._col, ally_fv._col, ally_gi._col, expected_yuri])

		# 3. Psychic Tower mind-controls Allied Prism Tank
		_mind_control(enemy_tower, ally_sref)
		check(_matches_color(ally_sref, expected_yuri),
			"[%s] 敌方心灵控制塔心控光棱坦克变为尤里房色" % player_color_id, [ally_sref._col, expected_yuri])

		# 4. Yuri Prime mind-controls Allied Building & Deployed Reaper
		_mind_control(enemy_prime, ally_powr)
		check(ally_powr.side == "enemy" and _matches_color(ally_powr, expected_yuri),
			"[%s] 敌方尤里改心控盟军建筑变为尤里房色" % player_color_id, [ally_powr._col, expected_yuri])

		var reaper_turret: Building = world._place_building("R3REAPERTURRET", "ally", p + Vector2(260, 180), true)
		var reaper_mount = preload("res://scripts/buildings/ra3_reaper_emplacement.gd").mount(reaper_turret)
		_mind_control(enemy_prime, reaper_turret)
		check(reaper_turret.side == "enemy" and reaper_mount.side == "enemy" and _matches_color(reaper_turret, expected_yuri) and _matches_color(reaper_mount, expected_yuri),
			"[%s] 敌方心控部署收割机炮台同步刷新炮台与挂载体房色" % player_color_id, [reaper_turret._col, reaper_mount._col, expected_yuri])

		# 5. Psychic Dominator permanent mind control + snapshot round-trip
		var ally_dom_victim: Unit = world.spawn_unit("MTNK", "ally", p + Vector2(360, 520))
		Psychic.launch(enemy_dom, ally_dom_victim.position)
		check(ally_dom_victim.side == "enemy" and _matches_color(ally_dom_victim, expected_yuri),
			"[%s] 敌方心灵支配仪永久控制灰熊坦克变为尤里房色" % player_color_id, [ally_dom_victim._col, expected_yuri])

		# Snapshot save/load preserves controlled colors
		var snap := Snapshot.new().capture(world)
		check(BattleSaves.validate(snap).is_empty(), "[%s] 受控快照校验通过" % player_color_id)
		Snapshot.new().restore(world, snap)
		world.paused = true
		var restored_dom := world.units.filter(func(u): return u.unit_id == "MTNK" and u.side == "enemy" and u.special.has("dominator_original_side"))
		check(not restored_dom.is_empty() and _matches_color(restored_dom[0], expected_yuri),
			"[%s] 读档后心灵支配受控单位保持尤里房色" % player_color_id)

		# 6. Release mind control restores player color
		var restored_yuri: Unit = world.units.filter(func(u): return u.unit_id == "YURI" and u.side == "enemy")[0]
		var restored_mtnk: Unit = world.units.filter(func(u): return u.unit_id == "MTNK" and u.special.get("controller") == restored_yuri)[0]
		AlliedAbilities.release_control(restored_yuri)
		check(restored_mtnk.side == "ally" and _matches_color(restored_mtnk, expected_ally),
			"[%s] 解除心控后恢复玩家阵营色" % player_color_id, [restored_mtnk._col, expected_ally])

		# 7. Player Yuri & Yuriko control enemy unit, then release
		var ally_yuri: Unit = world.spawn_unit("YURI", "ally", p + Vector2(450, 0))
		var enemy_ltnk: Unit = world.spawn_unit("LTNK", "enemy", p + Vector2(520, 0))
		_mind_control(ally_yuri, enemy_ltnk)
		check(enemy_ltnk.side == "ally" and _matches_color(enemy_ltnk, expected_ally),
			"[%s] 玩家心控敌方单位变为玩家房色" % player_color_id, [enemy_ltnk._col, expected_ally])
		AlliedAbilities.release_control(ally_yuri)
		check(enemy_ltnk.side == "enemy" and _matches_color(enemy_ltnk, expected_yuri),
			"[%s] 玩家解控后敌方单位恢复尤里房色" % player_color_id, [enemy_ltnk._col, expected_yuri])

		var yuriko: Unit = world.spawn_unit("YURIKO", "ally", p + Vector2(450, 140))
		var enemy_init: Unit = world.spawn_unit("INIT", "enemy", p + Vector2(480, 140))
		enemy_init.special.psi_original_side = enemy_init.side
		enemy_init.special.psi_controller = yuriko
		AlliedAbilities.change_side(enemy_init, yuriko.side, true, false, yuriko)
		check(enemy_init.side == "ally" and _matches_color(enemy_init, expected_ally),
			"[%s] 百合子魅惑敌方步兵变为玩家房色" % player_color_id, [enemy_init._col, expected_ally])
		Yuriko.release_guard(enemy_init)
		check(enemy_init.side == "enemy" and _matches_color(enemy_init, expected_yuri),
			"[%s] 百合子魅惑结束后恢复尤里房色" % player_color_id, [enemy_init._col, expected_yuri])

		# 8. Enemy engineer captures neutral oil derrick & neutral house abandoned back to neutral
		var oil = Sites.create(world, "CAOILD", p + Vector2(640, 260))
		var eng: Unit = world.spawn_unit("YENGINEER", "enemy", oil.position + Vector2(100, 0))
		AlliedAbilities.change_side(oil, eng.side, true, false, eng)
		check(oil.side == "enemy" and _matches_color(oil, expected_yuri),
			"[%s] 敌方工程师占领油井变为尤里房色" % player_color_id, [oil._col, expected_yuri])

		var house = Sites.create(world, "CAHSE01", p + Vector2(640, 420))
		AlliedAbilities.change_side(house, "enemy", true, false, enemy_init)
		check(house.side == "enemy" and _matches_color(house, expected_yuri),
			"[%s] 敌方驻守民房变为尤里房色" % player_color_id, [house._col, expected_yuri])
		AlliedAbilities.change_side(house, "neutral")
		check(house.side == "neutral" and _matches_color(house, Color.from_hsv(0.0, 0.0, 131.0 / 255.0)),
			"[%s] 撤出民房恢复中立灰而非敌方避让色" % player_color_id, [house._col])

		await _close_world(world)

func test_gm_unit_lab_and_multi_house() -> void:
	HouseColor.set_player_id("allied")
	BattleRequest.configure_skirmish(MatchRules.EXTENDED, {
		"map_size": 2400,
		"starting_funds": 50000,
		"country": "美国",
		"enemy_base": "allied",
		"difficulty": 0,
		"fog_of_war": false,
		"gm_unit_lab": true
	})
	BattleRequest.freeze_combat_context()
	var lab := await _load_battle_scene()
	var enemy_yuri: Unit = lab.spawn_unit("YURI", "enemy", Vector2(1000, 1000))
	var ally_mtnk: Unit = lab.spawn_unit("MTNK", "ally", Vector2(1100, 1000))
	_mind_control(enemy_yuri, ally_mtnk)
	check(ally_mtnk._col.is_equal_approx(enemy_yuri._col) and _matches_color(ally_mtnk, enemy_yuri._col),
		"单位测试场中敌方尤里与其心控单位阵营色完全一致", [enemy_yuri._col, ally_mtnk._col])
	await _close_world(lab)

	# 3-house skirmish with explicit colors + expedition reinforcement paint
	BattleRequest.configure_skirmish(MatchRules.EXTENDED, {
		"map_layout": "yr_fourcorners",
		"map_size": 3200,
		"starting_funds": 10000,
		"fog_of_war": false,
		"country": "美国",
		"enemy_country": "苏俄",
		"houses": [
			{"country": "美国", "team": 1, "color": "allied", "seat": 0, "spawn": 0},
			{"country": "苏俄", "team": 2, "color": "red", "seat": 1, "spawn": 1, "difficulty": 1},
			{"country": "尤里", "team": 3, "color": "green", "seat": 2, "spawn": 2, "difficulty": 1}
		]
	})
	BattleRequest.freeze_combat_context()
	var multi := await _load_battle_scene()
	var red_col := Color(HouseColor.hex_of("red"))
	var green_col := Color(HouseColor.hex_of("green"))
	var white_col := Color(HouseColor.EXPEDITION_REINFORCEMENT_HEX)
	var ai2_yuri: Unit = multi.spawn_unit("YURI", "ai2", Vector2(1200, 1200))
	var ally_tank: Unit = multi.spawn_unit("MTNK", "ally", Vector2(1300, 1200))
	var reinf_tank: Unit = multi.spawn_unit("HTNK", "enemy", Vector2(1350, 1200))
	reinf_tank.special["expedition_reinforcement_paint"] = true
	reinf_tank.refresh_house_color()
	check(_matches_color(reinf_tank, white_col), "远征增援初始为亮白涂装")
	_mind_control(ai2_yuri, ally_tank)
	check(ally_tank.side == "ai2" and _matches_color(ally_tank, green_col), "多方遭遇战 ai2 心控玩家单位变为 ai2 绿色", [ally_tank._col, green_col])
	AlliedAbilities.release_control(ai2_yuri)
	_mind_control(ai2_yuri, reinf_tank)
	check(reinf_tank.side == "ai2" and _matches_color(reinf_tank, green_col), "多方遭遇战 ai2 心控亮白增援单位变为 ai2 绿色而非卡在白色", [reinf_tank._col, green_col])
	AlliedAbilities.release_control(ai2_yuri)
	check(reinf_tank.side == "enemy" and _matches_color(reinf_tank, white_col), "解控后远征增援恢复亮白涂装", [reinf_tank._col, white_col])
	var reinf_yuri: Unit = multi.spawn_unit("YURI", "enemy", Vector2(1400, 1200))
	reinf_yuri.special["expedition_reinforcement_paint"] = true
	reinf_yuri.refresh_house_color()
	_mind_control(reinf_yuri, ally_tank)
	check(ally_tank.side == "enemy" and _matches_color(ally_tank, white_col), "亮白增援尤里心控玩家单位同步变为亮白涂装", [ally_tank._col, white_col])
	AlliedAbilities.release_control(reinf_yuri)
	check(ally_tank.side == "ally" and _matches_color(ally_tank, HouseColor.player_color()), "解控后恢复玩家蓝", [ally_tank._col])
	var ai1_yuri: Unit = multi.spawn_unit("YURI", "enemy", Vector2(1450, 1200))
	_mind_control(ai1_yuri, ai2_yuri)
	check(ai2_yuri.side == "enemy" and _matches_color(ai2_yuri, red_col), "ai1 心控 ai2 单位变为 ai1 红色", [ai2_yuri._col, red_col])
	await _close_world(multi)

func test_yr_campaigns() -> void:
	HouseColor.set_player_id("allied")
	# 1. yr_time_shift: enemy Allied is Blue, enemy Yuri is Purple, player Soviet is Red
	BattleRequest.configure_mission("yr_time_shift", {"campaign_growth": false})
	BattleRequest.freeze_combat_context()
	var ts := await _load_battle_scene()
	var ts_yuri_col := HouseColor.mission_color("enemy")
	var ts_ally_col := HouseColor.mission_color("ally")
	var ts_yuri: Unit = ts.spawn_unit("YURI", "enemy", Vector2(1200, 1200))
	var ts_htnk: Unit = ts.spawn_unit("HTNK", "ally", Vector2(1300, 1200))
	_mind_control(ts_yuri, ts_htnk)
	check(ts_htnk.side == "enemy" and _matches_color(ts_htnk, ts_yuri_col),
		"时空转移：敌方尤里心控玩家苏军坦克变为尤里紫而非盟军蓝", [ts_htnk._col, ts_yuri_col])
	var ts_snap := Snapshot.new().capture(ts)
	Snapshot.new().restore(ts, ts_snap)
	ts.paused = true
	var ts_restored := ts.units.filter(func(u): return u.unit_id == "HTNK" and u.side == "enemy" and u.special.has("controller"))
	check(not ts_restored.is_empty() and _matches_color(ts_restored[0], ts_yuri_col),
		"时空转移：读档后受控苏军坦克保持尤里紫")
	AlliedAbilities.release_control(ts_restored[0].special.controller)
	check(ts_restored[0].side == "ally" and _matches_color(ts_restored[0], ts_ally_col),
		"时空转移：解控后恢复苏军红", [ts_restored[0]._col, ts_ally_col])
	await _close_world(ts)

	# 2. yr_allied_first: player-built tank (no room) & Soviet2House controlled by YuriCountry -> Purple
	BattleRequest.configure_mission("yr_allied_first", {"campaign_growth": false})
	BattleRequest.freeze_combat_context()
	var af := await _load_battle_scene()
	var af_yuri_col := HouseColor.first_room_color("YuriCountry")
	var af_sov_col := HouseColor.first_room_color("Soviet2House")
	var af_yuri: Unit = af.spawn_unit("YURI", "enemy", Vector2(1200, 1200))
	af_yuri.special["allied_first_room"] = "YuriCountry"
	af_yuri.refresh_house_color()
	var af_mtnk: Unit = af.spawn_unit("MTNK", "ally", Vector2(1300, 1200))
	_mind_control(af_yuri, af_mtnk)
	check(af_mtnk.side == "enemy" and _matches_color(af_mtnk, af_yuri_col),
		"时光倒流：敌方尤里心控玩家新造灰熊坦克变为尤里紫而非红色", [af_mtnk._col, af_yuri_col])
	AlliedAbilities.release_control(af_yuri)
	check(af_mtnk.side == "ally" and _matches_color(af_mtnk, HouseColor.player_color()),
		"时光倒流：解控后恢复玩家房色", [af_mtnk._col])
	var af_sov: Unit = af.spawn_unit("HTNK", "ally", Vector2(1350, 1200))
	af_sov.special["allied_first_room"] = "Soviet2House"
	_mind_control(af_yuri, af_sov)
	check(_matches_color(af_sov, af_yuri_col), "时光倒流：敌方尤里心控 Soviet2House 单位变为尤里紫", [af_sov._col, af_yuri_col])
	af_sov.special.original_side = "enemy"
	AlliedAbilities.release_control(af_yuri)
	af_sov.special.erase("control_paint")
	af_sov.refresh_house_color()
	check(_matches_color(af_sov, af_sov_col), "时光倒流：原 Soviet2House 单位恢复苏军深红", [af_sov._col, af_sov_col])
	await _close_world(af)

	# 3. yr_allied_finale: YuriCountry(211) vs Yuri2(191) vs player Allied(Blue) vs Soviet Special(Red)
	BattleRequest.configure_mission("yr_allied_finale", {"campaign_growth": false})
	BattleRequest.freeze_combat_context()
	var fin := await _load_battle_scene()
	var y1_col := HouseColor.finale_color("enemy", "YuriCountry", "yuri")
	var y2_col := HouseColor.finale_color("enemy", "Yuri2", "yuri")
	var ally_blue := HouseColor.finale_color("ally", "Americans", "allied")
	var ally_red := HouseColor.finale_color("ally", "Special", "soviet")
	var fin_y1: Unit = fin.spawn_unit("YURI", "enemy", Vector2(1200, 1200))
	fin_y1.special["allied_finale_room"] = "YuriCountry"
	fin_y1.refresh_house_color()
	var fin_y2: Unit = fin.spawn_unit("YURI", "enemy", Vector2(1200, 1300))
	fin_y2.special["allied_finale_room"] = "Yuri2"
	fin_y2.refresh_house_color()
	var fin_mtnk: Unit = fin.spawn_unit("MTNK", "ally", Vector2(1300, 1200))
	var fin_htnk: Unit = fin.spawn_unit("HTNK", "ally", Vector2(1300, 1300))
	fin_htnk.special["allied_finale_room"] = "Special"
	fin_htnk.refresh_house_color()
	_mind_control(fin_y1, fin_mtnk)
	_mind_control(fin_y2, fin_htnk)
	check(_matches_color(fin_mtnk, y1_col) and _matches_color(fin_htnk, y2_col) and not y1_col.is_equal_approx(y2_col),
		"智力游戏：不同尤里分房心控各自使用对应紫阶", [fin_mtnk._col, y1_col, fin_htnk._col, y2_col])
	AlliedAbilities.release_control(fin_y1)
	AlliedAbilities.release_control(fin_y2)
	check(_matches_color(fin_mtnk, ally_blue) and _matches_color(fin_htnk, ally_red),
		"智力游戏：解控后各自恢复盟军蓝与苏军红", [fin_mtnk._col, fin_htnk._col])
	var fin_yuriko: Unit = fin.spawn_unit("YURIKO", "ally", Vector2(1400, 1200))
	var fin_enemy_e2: Unit = fin.spawn_unit("E2", "enemy", Vector2(1450, 1200))
	fin_enemy_e2.special.psi_original_side = "enemy"
	fin_enemy_e2.special.psi_controller = fin_yuriko
	AlliedAbilities.change_side(fin_enemy_e2, fin_yuriko.side, true, false, fin_yuriko)
	check(_matches_color(fin_enemy_e2, ally_blue),
		"智力游戏：盟军百合子魅惑敌方苏军步兵变为盟军蓝而非苏军红", [fin_enemy_e2._col, ally_blue])
	await _close_world(fin)

	# 4. yr_head_games: Wing 0 (hue 211) & Wing 1 (hue 191) without mutating head_games_wing
	BattleRequest.configure_mission("yr_head_games", {"campaign_growth": false})
	BattleRequest.freeze_combat_context()
	var hg := await _load_battle_scene()
	var w0_col := HouseColor.mission_color("enemy", 0)
	var w1_col := HouseColor.mission_color("enemy", 1)
	var hg_red := HouseColor.mission_color("ally")
	var hg_y0: Unit = hg.spawn_unit("YURI", "enemy", Vector2(1200, 1200))
	hg_y0.special["head_games_wing"] = 0
	hg_y0.refresh_house_color()
	var hg_y1: Unit = hg.spawn_unit("YURI", "enemy", Vector2(1200, 1300))
	hg_y1.special["head_games_wing"] = 1
	hg_y1.refresh_house_color()
	var hg_t0: Unit = hg.spawn_unit("HTNK", "ally", Vector2(1300, 1200))
	var hg_t1: Unit = hg.spawn_unit("HTNK", "ally", Vector2(1300, 1300))
	_mind_control(hg_y0, hg_t0)
	_mind_control(hg_y1, hg_t1)
	check(_matches_color(hg_t0, w0_col) and _matches_color(hg_t1, w1_col) and not hg_t0.special.has("head_games_wing") and not hg_t1.special.has("head_games_wing"),
		"首脑游戏：左右分翼心控各自使用分翼紫阶且不污染 head_games_wing", [hg_t0._col, w0_col, hg_t1._col, w1_col])
	AlliedAbilities.release_control(hg_y0)
	AlliedAbilities.release_control(hg_y1)
	check(_matches_color(hg_t0, hg_red) and _matches_color(hg_t1, hg_red),
		"首脑游戏：解控后恢复苏军红", [hg_t0._col, hg_t1._col])
	await _close_world(hg)

func run() -> void:
	await test_1v1_no_houses_and_player_colors()
	await test_gm_unit_lab_and_multi_house()
	await test_yr_campaigns()
	HouseColor.set_player_id(_saved_player_color)
	print("控制阵营色回归：%d/%d 通过" % [checks - failed, checks])
	get_tree().quit(int(failed > 0 or checks == 0))
