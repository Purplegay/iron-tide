extends Node

var passed := 0
var failed := 0

func expect(ok: bool, label: String) -> void:
	if ok:
		passed += 1
		print("PASS: ", label)
	else:
		failed += 1
		printerr("FAIL: ", label)

func _launch(mission_id: String, country: String, difficulty: int) -> Battle:
	BattleRequest.configure_mission(mission_id, {"campaign_growth": false, "country": country, "difficulty": difficulty})
	get_tree().change_scene_to_file("res://scenes/battle.tscn")
	await get_tree().scene_changed
	await get_tree().process_frame
	var screen = get_tree().current_scene
	var world: Battle = screen.battle
	for _i in 6:
		var film = screen.get_node_or_null("HollywoodFilm")
		if film == null:
			film = world.get_node_or_null("HollywoodFilm")
		if film == null:
			break
		film.finish()
		await get_tree().process_frame
	if world.paused:
		screen.hud._toggle_pause()
	return world

func _ready() -> void:
	call_deferred("run")

func _run_cold_seed() -> void:
	var w := await _launch("yr_allied_finale", "美国", 1)
	w.CampaignEconomy.ensure(w)
	w.spend_side(w.CampaignEconomy.account("YuriCountry"), 1234.0)
	w.allied_state.allied_finale.south_ai_enabled = true
	var yuri_power = null
	var node_target := Vector2(84.5, 146.5) * 55.0 + Vector2(-1, 1) * 27.5
	for b in w.buildings:
		if w.actor_alive(b) and b.side == "enemy" and b.building_id == "YAPOWR" and b.special.get("allied_finale_room") == "YuriCountry" and b.position.distance_to(node_target) < 40.0:
			yuri_power = b; break
	if yuri_power != null:
		yuri_power._die(null, true)
		await get_tree().process_frame
		w.allied_state.campaign_rebuild_wait = 0.0
		w.CampaignEconomy.tick_base_nodes(w, 0.1)
	var saved: Dictionary = BattleSaves.save_slot(w, "slot1")
	expect(saved.ok, "ALL07 存盘供跨进程冷读: " + str(saved.get("message", "")))
	print("SUMMARY: passed=%d failed=%d" % [passed, failed])
	get_tree().quit(0 if failed == 0 else 1)


func _run_cold_load() -> void:
	var loaded: Dictionary = BattleSaves.load_into_scene("slot1")
	expect(loaded.ok, "ALL07 跨进程冷读存档: " + str(loaded.get("message", "")))
	if not loaded.ok:
		print("SUMMARY: passed=%d failed=%d" % [passed, failed])
		get_tree().quit(1)
		return
	await get_tree().scene_changed
	await get_tree().process_frame
	var screen = get_tree().current_scene
	var w: Battle = screen.battle
	if w.paused:
		screen.hud._toggle_pause()
	expect(w.hud.minimap.campaign_radar_offline(), "冷读后 ALL07 FreeRadar=no 保持生效")
	expect(w.funds_for(w.CampaignEconomy.account("YuriCountry")) < 100000.0, "冷读后 YuriCountry 独立资金扣费保留")
	expect(is_equal_approx(w.funds_for(w.CampaignEconomy.account("Yuri2")), 100000.0), "冷读后 Yuri2 独立资金不受 YuriCountry 扣费影响")
	var bears := w.units.filter(func(u): return w.actor_alive(u) and u.side == "neutral" and u.unit_id == "POLARB")
	expect(bears.size() == 4, "冷读后 4 只北极熊保持存活")
	expect(w.get_node_or_null("AlliedFinaleSmudges") != null, "冷读后原图 Smudge 层重建")
	var rebuilding_list := w.buildings.filter(func(b): return w.actor_alive(b) and b.side == "enemy" and b.under_construction and b.special.get("allied_finale_room") == "YuriCountry")
	expect(not rebuilding_list.is_empty(), "冷读后 NodeCount 在建建筑保持在建状态")
	expect(not rebuilding_list.is_empty() and bool(rebuilding_list[0].special.get("campaign_base_node", false)) and rebuilding_list[0].construction_work_rate() < 1.5, "冷读后 NodeCount 在建建筑保留原版重建速率(非 4x)")
	print("SUMMARY: passed=%d failed=%d" % [passed, failed])
	get_tree().quit(0 if failed == 0 else 1)


func run() -> void:
	get_tree().current_scene = null
	var args := OS.get_cmdline_user_args()
	if "--seed-cold" in args:
		await _run_cold_seed()
		return
	if "--cold" in args:
		await _run_cold_load()
		return
	if "--seed-sov01-film" in args:
		BattleRequest.configure_mission("yr_time_shift", {"campaign_growth": false, "country": "苏俄", "difficulty": 1})
		get_tree().change_scene_to_file("res://scenes/battle.tscn")
		await get_tree().scene_changed
		await get_tree().process_frame
		var w0: Battle = get_tree().current_scene.battle
		var film = w0.get_node_or_null("HollywoodFilm")
		expect(film != null and film.clip_id == "S01_F00E", "SOV01 开局正在播放 S01_F00E")
		var saved: Dictionary = BattleSaves.save_slot(w0, "slot2")
		expect(saved.ok, "SOV01 播片中途存盘成功")
		print("SUMMARY: passed=%d failed=%d" % [passed, failed])
		get_tree().quit(0 if failed == 0 else 1)
		return
	if "--cold-sov01-film" in args:
		var loaded: Dictionary = BattleSaves.load_into_scene("slot2")
		expect(loaded.ok, "SOV01 跨进程冷读播片断点")
		if loaded.ok:
			await get_tree().scene_changed
			await get_tree().process_frame
			var screen = get_tree().current_scene
			var w0: Battle = screen.battle
			expect(str(w0.allied_state.get("time_shift", {}).get("resume_film_clip", "")) == "S01_F00E", "冷读恢复待播片头 S01_F00E")
			if w0.paused: screen.hud._toggle_pause()
			w0.TimeShift.tick(w0, 0.1)
			var film = w0.get_node_or_null("HollywoodFilm")
			expect(film != null and film.clip_id == "S01_F00E", "解除暂停后自动续播 S01_F00E")
		print("SUMMARY: passed=%d failed=%d" % [passed, failed])
		get_tree().quit(0 if failed == 0 else 1)
		return
	if "--bridges-deep" in args:
		await _run_bridges_deep()
		return
	await get_tree().process_frame
	# 1. ALL02 Hollywood: funds, Hard delta, YAPOWR=300, house wallets, NodeCount rebuild, slope seam
	var w := await _launch("yr_hollywood", "美国", 1)
	expect(is_equal_approx(w.funds, 15000.0), "ALL02 普通初始资金 15000")
	expect(int(GameData.get_building("YAPOWR").power) == 300, "ALL02 YAPOWR 电力 300")
	w.CampaignEconomy.ensure(w)
	expect(is_equal_approx(w.funds_for(w.CampaignEconomy.account("YuriCountry")), 60000.0), "ALL02 YuriCountry 独立资金 60000")
	expect(is_equal_approx(w.funds_for(w.CampaignEconomy.account("Yuri2")), 100000.0), "ALL02 Yuri2 独立资金 100000")
	# Destroy one YuriCountry YAPOWR at a NodeCount spot and verify rebuild
	var yc_power = null
	for b in w.buildings:
		if w.actor_alive(b) and b.side == "enemy" and b.building_id == "YAPOWR" and b.special.get("hollywood_house") == "YuriCountry":
			yc_power = b
			break
	if yc_power != null:
		var pos: Vector2 = yc_power.position
		yc_power._die(null, true)
		await get_tree().process_frame
		w.allied_state.campaign_rebuild_wait = 0.0
		w.CampaignEconomy.tick_base_nodes(w, 0.1)
		var rebuilt := w.buildings.any(func(b): return w.actor_alive(b) and b.side == "enemy" and b.under_construction and b.special.get("hollywood_house") == "YuriCountry")
		expect(rebuilt, "ALL02 YuriCountry 建筑被毁后按 NodeCount 启动重建")
	# Verify NativeMaps slope_edge_passable on Hollywood hospital ramp & cliff seams
	var hrow: Dictionary = w.NativeMaps.data("yr_all02umd")
	var ramp_ok := false
	var cliff_blocked := false
	for tile in hrow.cells:
		var u := int(tile[0]); var v := int(tile[1]); var kind := int(tile[2]); var z := int(tile[3]); var ramp := int(tile[6])
		if kind in [0, 7, 9, 10, 15]: continue
		if ramp != 0 and not ramp_ok:
			for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
				if w.NativeMaps.slope_edge_passable(hrow, Vector2i(u, v), Vector2i(u, v) + d):
					ramp_ok = true
					break
		if not cliff_blocked:
			for d: Vector2i in [Vector2i(1, 0), Vector2i(0, 1)]:
				var nb: Vector2i = Vector2i(u, v) + d
				if nb.x < int(hrow.side) and nb.y < int(hrow.side):
					var zb := int(hrow.elevation_mask[nb.y * int(hrow.side) + nb.x])
					if zb != 255 and absi(z - zb) >= 2 and hrow.bridge_cell_mask[nb.y * int(hrow.side) + nb.x] == 0 and hrow.bridge_cell_mask[v * int(hrow.side) + u] == 0:
						if not w.NativeMaps.slope_edge_passable(hrow, Vector2i(u, v), nb):
							cliff_blocked = true
	expect(ramp_ok and cliff_blocked, "普通斜坡边通行规则：坡道连通且 2 级高差峭壁阻断")
	# Verify ALL02 CIVA, TotalAITeamCap, vehicle slope_pose on ramp, and cliff_blocks_los
	var civa_def := GameData.get_unit("CIVA")
	expect(int(civa_def.get("hp", 0)) == 500 and str(civa_def.get("weapon", {}).get("name", "")) == "DoublePistols" and not bool(civa_def.get("fraidycat", true)), "ALL02 [CIVA] 500 血、DoublePistols、非胆小平民")
	expect(preload("res://scripts/world/hollywood_bases.gd").TOTAL_AI_TEAM_CAP == 40, "ALL02 TotalAITeamCap=40")
	var ramp_world := Vector2.INF
	for tile in hrow.cells:
		var u := int(tile[0]); var v := int(tile[1]); var kind := int(tile[2]); var ramp := int(tile[6])
		if ramp > 0 and kind not in [0, 7, 9, 10, 15] and hrow.bridge_cell_mask[v * int(hrow.side) + u] == 0:
			ramp_world = Vector2(u + 0.5, v + 0.5) * 55.0
			break
	if ramp_world.is_finite():
		var tank = w.spawn_unit("MTNK", "ally", ramp_world)
		expect(tank != null and tank.has_slope_pose() and tank.slope_pose() != Transform2D.IDENTITY, "普通斜坡上载具激活视觉俯仰变换")
		if tank != null: tank.queue_free()
	var los_blocked := false
	for tile in hrow.cells:
		var u := int(tile[0]); var v := int(tile[1]); var z := int(tile[3])
		if u >= 3 and u + 3 < int(hrow.side) and hrow.bridge_cell_mask[v * int(hrow.side) + u] == 0:
			var zl := int(hrow.elevation_mask[v * int(hrow.side) + (u - 3)])
			var zr := int(hrow.elevation_mask[v * int(hrow.side) + (u + 3)])
			if zl != 255 and zr != 255 and z >= maxi(zl, zr) + 2:
				if w.NativeMaps.cliff_blocks_los("yr_all02umd", Vector2(u - 2.5, v + 0.5) * 55.0, Vector2(u + 3.5, v + 0.5) * 55.0):
					los_blocked = true
					break
	expect(los_blocked, "2 级高差实体台地阻断直射通视")
	# Verify ALL02 bridge decks count & entry reachability
	expect(hrow.bridge_decks.size() >= 6, "ALL02 零售高桥数量完整 (%d 座)" % hrow.bridge_decks.size())

	w = await _launch("yr_hollywood", "美国", 2)
	expect(is_equal_approx(w.funds, 10000.0), "ALL02 困难初始资金 10000 (-5000)")

	# 2. ALL07 Brain Dead: funds Easy/Hard, GTGCAN, TANY/BORIS blocked, YAPOWR=150, FreeRadar=no, 4 POLARB + 2x detail, smudges, subtitles, house wallets, rebuild, AISlaveMinerNumber
	w = await _launch("yr_allied_finale", "美国", 0)
	expect(is_equal_approx(w.funds, 20000.0), "ALL07 简单初始资金 20000 (+5000)")
	w = await _launch("yr_allied_finale", "美国", 2)
	expect(is_equal_approx(w.funds, 10000.0), "ALL07 困难初始资金 10000 (-5000)")
	expect(int(GameData.get_building("YAPOWR").power) == 150, "ALL07 YAPOWR 电力恢复原版 150")
	expect(GameData.ra2_country_block_reason("GTGCAN", "Americans").is_empty() and GameData.production_prerequisites("GTGCAN") == ["RADAR", "GACNST"], "ALL07 美国可建造巨炮")
	expect(not GameData.unit_production_block_reason("TANY").is_empty() and not GameData.unit_production_block_reason("BORIS").is_empty(), "ALL07 禁造谭雅与鲍里斯 (TechLevel=12)")
	expect(w.hud.minimap.campaign_radar_offline(), "ALL07 FreeRadar=no：建成雷达前小地图离线")
	var bears := w.units.filter(func(u): return w.actor_alive(u) and u.side == "neutral" and u.unit_id == "POLARB")
	expect(bears.size() == 4 and not bears[0]._ra2.is_empty() and not bears[0]._ra2.get("detail", {}).is_empty(), "ALL07 生成 4 只北极熊且加载 SHP 与 2x 细节页")
	expect(w.get_node_or_null("AlliedFinaleSmudges") != null, "ALL07 加载原图 Smudge 层")
	const Subs = preload("res://scripts/ui/hollywood_subtitles.gd")
	expect(not Subs.at("A07_F00E", 1.0).is_empty() and not Subs.at("A07_P01E", 1.0).is_empty() and not Subs.at("A08_F00E", 25.0).is_empty(), "ALL07 A07_F00E / A07_P01E / A08_F00E 中文字幕齐全")
	w.CampaignEconomy.ensure(w)
	expect(is_equal_approx(w.funds_for(w.CampaignEconomy.account("YuriCountry")), 100000.0) and is_equal_approx(w.funds_for(w.CampaignEconomy.account("Yuri2")), 100000.0) and is_equal_approx(w.funds_for(w.CampaignEconomy.account("Arabs")), 10000.0), "ALL07 各敌房独立资金正确")
	# Enable south AI and verify YuriCountry NodeCount rebuild + AISlaveMinerNumber=2
	w.allied_state.allied_finale.south_ai_enabled = true
	var yuri_power = null
	var node_target := Vector2(84.5, 146.5) * 55.0 + Vector2(-1, 1) * 27.5
	for b in w.buildings:
		if w.actor_alive(b) and b.side == "enemy" and b.building_id == "YAPOWR" and b.special.get("allied_finale_room") == "YuriCountry" and b.position.distance_to(node_target) < 40.0:
			yuri_power = b; break
	if yuri_power != null:
		yuri_power._die(null, true)
		await get_tree().process_frame
		w.allied_state.campaign_rebuild_wait = 0.0
		w.CampaignEconomy.tick_base_nodes(w, 0.1)
		expect(w.buildings.any(func(b): return w.actor_alive(b) and b.side == "enemy" and b.under_construction and b.special.get("allied_finale_room") == "YuriCountry"), "ALL07 YuriCountry 按 NodeCount 重建被毁建筑")
	for u in w.units.duplicate():
		if w.actor_alive(u) and u.side == "enemy" and u.unit_id == "SMIN" and u.special.get("allied_finale_room") == "YuriCountry":
			u._die(null, true)
	for b in w.buildings.duplicate():
		if w.actor_alive(b) and b.side == "enemy" and b.building_id == "YAREFN" and b.special.get("allied_finale_room") == "YuriCountry":
			b._die(null, true)
	await get_tree().process_frame
	w.allied_state.allied_finale.miner_check_wait = 0.0
	w.CampaignEconomy.tick_all07_slave_miners(w, 0.1)
	expect(w.buildings.any(func(b): return w.actor_alive(b) and b.side == "enemy" and b.building_id == "YAWEAP" and b.special.get("allied_finale_room") == "YuriCountry" and b.production.has("SMIN")), "ALL07 AISlaveMinerNumber=2 自动补造奴隶矿车")
	# Verify ALL07 per-room tech level (Yuri2 TL11 vs YuriCountry/Yuri3 TL10) & third-house [54,0]->[11,11] Area Guard
	expect(not w.AlliedFinale.AI.room_can_supply(w, "YuriCountry", "YURIPR") and not w.AlliedFinale.AI.room_can_supply(w, "Yuri3", "YURIPR"), "ALL07 YuriCountry/Yuri3 TL10 禁产 YURIPR")
	expect(int(w.AlliedFinale.AI.ROOM_TECH_LEVEL.get("Yuri2", 0)) == 11, "ALL07 Yuri2 科技上限为 TL11")
	var third_guard = w.spawn_unit("YTNK", "enemy", Vector2(104.5, 132.5) * 55.0)
	if third_guard != null:
		third_guard.special.allied_finale_room = "Yuri2"
		w.allied_state.allied_finale.phase = 1
		w.allied_state.allied_finale.ai_jobs = {"Yuri2": {"id": "0461114c", "script": [[54, 0], [11, 11]], "remaining": [], "members": [third_guard], "entry": ""}}
		w.allied_state.allied_finale.south_ai_enabled = true
		w.allied_state.allied_finale.africa_hostile = true
		w.AlliedFinale.AI.tick(w, w.allied_state.allied_finale, 0.6)
		expect(third_guard.special.has("campaign_area_guard"), "ALL07 [54,0]->[11,11] 集结后转基地周边区域警戒")
		third_guard.queue_free()

	# 3. SOV07 Head Games: funds 10000, DESO allowed, forbidden units/buildings, Castle concrete, CAPARS04/06 1000, YAGRND no_crew, YAPOWR=150, 4 ORCA, smudges, NodeCount rebuild
	w = await _launch("yr_head_games", "苏俄", 1)
	expect(is_equal_approx(w.funds, 10000.0), "SOV07 初始资金 10000")
	expect(int(GameData.get_building("YAPOWR").power) == 150, "SOV07 YAPOWR 电力恢复原版 150")
	expect(w.country_block_reason("DESO", "ally").is_empty(), "SOV07 玩家允许训练辐射工兵 DESO")
	expect(not GameData.unit_production_block_reason("BORIS", w.allied_state, "ally").is_empty() and not GameData.unit_production_block_reason("TANY", w.allied_state, "ally").is_empty() and not GameData.unit_production_block_reason("YURIPR", w.allied_state, "ally").is_empty(), "SOV07 禁造三英雄")
	expect(not GameData.mission_tech_block_reason("GACSPH").is_empty() and not GameData.mission_tech_block_reason("GAYARD").is_empty(), "SOV07 禁造超时空传送仪与船厂")
	expect(not w.country_block_reason("ENGINEER", "ally").is_empty() and not w.country_block_reason("YENGINEER", "ally").is_empty() and not w.country_block_reason("DOG", "ally").is_empty(), "SOV07 ForbiddenHouses=Player 禁止玩家造盟/尤工程师及盟军警犬")
	var castle = w.buildings.filter(func(b): return w.actor_alive(b) and b.building_id == "CATRAN03")[0]
	expect(is_equal_approx(castle.max_hp, 5000.0) and str(castle.data.get("ra2_armor", "")) == "concrete", "SOV07 尤里城堡 5000 血且为 concrete 护甲")
	var paris := w.buildings.filter(func(b): return is_instance_valid(b) and b.building_id in ["CAPARS04", "CAPARS06"])
	expect(paris.size() == 2 and paris.all(func(b): return is_equal_approx(b.max_hp, 1000.0)), "SOV07 CAPARS04/06 血量 1000")
	var grinders := w.buildings.filter(func(b): return w.actor_alive(b) and b.building_id == "YAGRND")
	expect(not grinders.is_empty() and grinders.all(func(b): return b.special.get("no_crew", false)), "SOV07 YAGRND Crewed=no")
	var orcas := w.units.filter(func(u): return w.actor_alive(u) and u.side == "enemy" and u.unit_id == "ORCA" and int(u.special.get("head_games_wing", -1)) == 1)
	expect(orcas.size() == 4 and orcas.all(func(u): return u.logistics.home != null and u.logistics.home.building_id == "GAAIRC"), "SOV07 预置 4 架 BadGuy3 入侵者战机停靠西翼空指部")
	expect(w.get_node_or_null("HeadGamesSmudges") != null, "SOV07 加载原图 Smudge 层")
	# Verify SOV07 BaseNode rebuild pacing, retail gates, wall ban, prereqs, cooldown, contested suppression & per-wing power
	var s07_sentry = null
	for b in w.buildings:
		if w.actor_alive(b) and b.side == "enemy" and b.building_id == "NALASR" and int(b.special.get("head_games_wing", -1)) == 0:
			s07_sentry = b
			break
	if s07_sentry != null:
		var sentry_pos: Vector2 = s07_sentry.position
		s07_sentry._die(null, false)
		await get_tree().process_frame
		w.allied_state.campaign_rebuild_wait = 0.0
		w.CampaignEconomy.tick_base_nodes(w, 0.1)
		expect(not w.buildings.any(func(b): return w.actor_alive(b) and b.side == "enemy" and b.under_construction and int(b.special.get("head_games_wing", -1)) == 0), "SOV07 未展开建造场(0bed4abc)前敌方不重建节点")
		w.allied_state.head_deployed = 1.0
		w.allied_state.campaign_rebuild_wait = 0.0
		w.CampaignEconomy.tick_base_nodes(w, 5.0)
		expect(not w.buildings.any(func(b): return w.actor_alive(b) and b.side == "enemy" and b.under_construction and b.building_id == "NALASR" and b.position.distance_to(sentry_pos) < 28.0), "SOV07 防御塔真实击毁后处于单点冷却期不原地秒刷")
		# Advance past normal cooldown (16s), place an ally tank next to the site -> contested suppression blocks rebuild
		var blocker = w.spawn_unit("HTNK", "ally", sentry_pos + Vector2(120.0, 0.0))
		w.allied_state.campaign_rebuild_wait = 0.0
		w.CampaignEconomy.tick_base_nodes(w, 12.0)
		expect(not w.buildings.any(func(b): return w.actor_alive(b) and b.side == "enemy" and b.under_construction and b.building_id == "NALASR" and b.position.distance_to(sentry_pos) < 28.0), "SOV07 玩家单位在节点 5 格内压制时不原地刷工地")
		if blocker != null: blocker.queue_free()
		await get_tree().process_frame
		w.allied_state.campaign_rebuild_wait = 0.0
		w.CampaignEconomy.tick_base_nodes(w, 0.1)
		var rebuilt_sentries := w.buildings.filter(func(b): return w.actor_alive(b) and b.side == "enemy" and b.under_construction and b.building_id == "NALASR" and b.position.distance_to(sentry_pos) < 28.0)
		expect(rebuilt_sentries.size() == 1 and bool(rebuilt_sentries[0].special.get("campaign_base_node", false)) and is_equal_approx(rebuilt_sentries[0].construction_work_rate(), 0.67), "SOV07 解除压制后按原版普通难度速率(0.67x，非 4x)重建哨戒炮")
	# AIBuildsWalls=no: destroying BadGuy3 GAWALL must never rebuild walls
	var s07_wall = null
	for b in w.buildings:
		if w.actor_alive(b) and b.side == "enemy" and b.building_id == "GAWALL":
			s07_wall = b
			break
	if s07_wall != null:
		s07_wall._die(null, true)
		await get_tree().process_frame
		w.allied_state.campaign_rebuild_wait = 0.0
		w.CampaignEconomy.tick_base_nodes(w, 0.1)
		expect(not w.buildings.any(func(b): return w.actor_alive(b) and b.side == "enemy" and b.under_construction and b.building_id == "GAWALL"), "SOV07 遵循 AIBuildsWalls=no 不重建盟军围墙")
	# Prereq gate: destroy all BadGuy3 RADAR sites (GAAIRC + GASPYSAT) & one ATESLA, block radar spots -> cannot rebuild ATESLA without radar prereq
	var west_radars: Array = []
	var west_prism = null
	for b in w.buildings:
		if w.actor_alive(b) and b.side == "enemy" and int(b.special.get("head_games_wing", -1)) == 1:
			if b.building_id in ["GAAIRC", "GASPYSAT"]: west_radars.append(b)
			elif b.building_id == "ATESLA" and west_prism == null: west_prism = b
	if not west_radars.is_empty() and west_prism != null:
		var radar_positions: Array[Vector2] = []
		var prism_pos: Vector2 = west_prism.position
		for rb in west_radars:
			radar_positions.append(rb.position)
			rb._die(null, true)
		west_prism._die(null, true)
		await get_tree().process_frame
		var radar_blockers: Array = []
		for rp in radar_positions:
			var bk = w.spawn_unit("HTNK", "ally", rp)
			if bk != null: radar_blockers.append(bk)
		w.allied_state.campaign_rebuild_wait = 0.0
		w.CampaignEconomy.tick_base_nodes(w, 0.1)
		expect(not w.buildings.any(func(b): return w.actor_alive(b) and b.side == "enemy" and b.under_construction and b.building_id == "ATESLA" and b.position.distance_to(prism_pos) < 28.0), "SOV07 失去全部雷达前置(GAAIRC/GASPYSAT)后西翼无法跳前置重建光棱塔")
		for bk in radar_blockers:
			if is_instance_valid(bk): bk.queue_free()
		await get_tree().process_frame
	# Per-wing power isolation: destroying east wing NANRCT cuts east uncharged TESLA power & slows east rebuild without darkening west ATESLA
	var east_nuke = null
	var east_tesla = null
	var west_prism_alive = null
	const TeslaSupport = preload("res://scripts/units/tesla_support.gd")
	for b in w.buildings:
		if not w.actor_alive(b) or b.side != "enemy" or b.under_construction: continue
		var wing := int(b.special.get("head_games_wing", -1))
		if wing == 0 and b.building_id == "NANRCT": east_nuke = b
		elif wing == 0 and b.building_id == "TESLA" and east_tesla == null and TeslaSupport.count(b) < 2: east_tesla = b
		elif wing == 1 and b.building_id == "ATESLA" and west_prism_alive == null: west_prism_alive = b
	if east_nuke != null and east_tesla != null and west_prism_alive != null:
		east_nuke._die(null, true)
		await get_tree().process_frame
		w._update_power()
		var east_rebuilding := w.buildings.filter(func(b): return w.actor_alive(b) and b.side == "enemy" and b.under_construction and int(b.special.get("head_games_wing", -1)) == 0)
		expect(w.actor_power_low(east_tesla) and not east_tesla.is_operational(), "SOV07 摧毁东翼核电站后东翼独立低电、无充能磁暴线圈断电离线")
		expect(not w.actor_power_low(west_prism_alive) and west_prism_alive.is_operational(), "SOV07 东翼断电不影响西翼独立电网与光棱塔运转")
		expect(not east_rebuilding.is_empty() and east_rebuilding[0].construction_work_rate() < 0.67 * 0.85, "SOV07 东翼低电时东翼基地重建速度进一步衰减")

	# 4. SOV01 Time Shift: NAPOWR=250, YAPPET=-675, YTNK AA=100, CBLC speed=3, MinLowPower=1.0, smudges
	w = await _launch("yr_time_shift", "苏俄", 1)
	expect(int(GameData.get_building("NAPOWR").power) == 250, "SOV01 NAPOWR 电力 250")
	expect(int(GameData.get_building("YAPPET").power) == -675, "SOV01 YAPPET 耗电 -675")
	var ytnk := GameData.get_unit("YTNK")
	expect(int(ytnk.secondary_weapon.damage) == 100, "SOV01 AAGattling 伤害 100")
	expect(is_equal_approx(float(GameData.get_unit("CBLC").move.speed_units), 3.0), "SOV01 CBLC 速度 3")
	w.power_low = true
	expect(is_equal_approx(w.power_build_factor("ally"), 1.0), "SOV01 MinLowPowerProductionSpeed=1.0 低电不减速")
	expect(w.get_node_or_null("TimeShiftSmudges") != null, "SOV01 加载原图 Smudge 层")

	# 5. ALL01 Time Lapse: GTGCAN sight=100, CAPOWR01 unsellable+sight=6, YAPPET=-1000, ORCA=175, DRED dmg=20+passive, APOC 50/10, CBLC=4, MinLowPower=1.0, Confederation $60k
	w = await _launch("yr_allied_first", "美国", 1)
	expect(is_equal_approx(float(GameData.get_building("GTGCAN").sight), 5500.0), "ALL01 GTGCAN 视野 100 格")
	var p1 := GameData.get_building("CAPOWR01")
	expect(int(p1.hp) == 800 and is_equal_approx(float(p1.sight), 330.0) and bool(p1.get("unsellable", false)), "ALL01 CAPOWR01 800 血、6 格视野、不可变卖")
	expect(int(GameData.get_building("YAPPET").power) == -1000, "ALL01 YAPPET 耗电 -1000")
	expect(int(GameData.get_unit("ORCA").hp) == 175, "ALL01 ORCA 血量 175")
	var dred_def := GameData.get_unit("DRED")
	expect(int(dred_def.rocket.damage) == 20 and int(dred_def.weapon.damage) == 20, "ALL01 DredLauncher 伤害 20")
	var apoc_def := GameData.get_unit("APOC")
	expect(int(apoc_def.weapon.damage) == 50 and is_equal_approx(float(apoc_def.weapon.range), 550.0), "ALL01 120mmx 伤害 50、射程 10 格")
	expect(is_equal_approx(float(GameData.get_unit("CBLC").move.speed_units), 4.0), "ALL01 CBLC 速度 4")
	w.power_low = true
	expect(is_equal_approx(w.power_build_factor("ally"), 1.0), "ALL01 MinLowPowerProductionSpeed=1.0 低电不减速")
	w.CampaignEconomy.ensure(w)
	expect(is_equal_approx(w.funds_for(w.CampaignEconomy.account("Confederation")), 60000.0), "ALL01 Confederation 独立资金 60000")

	print("SUMMARY: passed=%d failed=%d" % [passed, failed])
	get_tree().quit(0 if failed == 0 else 1)

func _drive_until(units: Array, goal: Vector2, tolerance: float, max_frames: int) -> bool:
	for _f in max_frames:
		await get_tree().physics_frame
		if units.all(func(u): return is_instance_valid(u) and u.position.distance_to(goal) <= tolerance):
			return true
	return false

func _run_bridges_deep() -> void:
	# 1. ALL02: select 3-tank squad and issue real player click orders onto each of all 6 high bridges & back down
	var w := await _launch("yr_hollywood", "美国", 1)
	w.allied_state.hollywood.briefing = false
	for u in w.units.duplicate():
		if w.actor_alive(u) and u.side == "enemy": u._die(null, true)
	for b in w.buildings.duplicate():
		if w.actor_alive(b) and b.side == "enemy" and not b.data.get("weapon", {}).is_empty(): b._die(null, true)
	await get_tree().process_frame
	var hrow: Dictionary = w.NativeMaps.data("yr_all02umd")
	var overpass = w.ground.overpass
	var decks: Array = hrow.bridge_decks
	expect(decks.size() == 6, "ALL02 共 6 座高桥纳入 3 车大编队实车测试")
	var decks_passed := 0
	for idx in decks.size():
		var deck: Rect2 = decks[idx]
		var center: Vector2 = deck.get_center()
		var entries: Array[Vector2] = []
		for ecell: Vector2i in hrow.deck_entries:
			var ep := (Vector2(ecell) + Vector2.ONE * 0.5) * 55.0
			if ep.distance_to(ep.clamp(deck.position, deck.end)) < 165.0:
				entries.append(ep)
		if entries.is_empty():
			expect(false, "ALL02 高桥 #%d 存在桥头入口" % (idx + 1))
			continue
		var start_entry := entries[0]
		var street := w.path_service.nearest_reachable(start_entry + (start_entry - center).normalized() * 140.0, start_entry, false, 6)
		if not street.is_finite(): street = start_entry
		var squad: Array = []
		w.clear_selection()
		for k in 3:
			var sp := w.path_service.nearest_reachable(street + Vector2((k - 1) * 44.0, (k % 2) * 32.0), street, false, 4)
			var t = w.spawn_unit("MTNK", "ally", sp if sp.is_finite() else street)
			if t != null:
				squad.append(t)
				w.select_unit(t, k > 0)
		var deck_goal := center
		# Snap deck_goal to an actual deck_anchors cell inside this deck
		var best_d := INF
		for dcell: Vector2i in hrow.deck_anchors:
			var dp := (Vector2(dcell) + Vector2.ONE * 0.5) * 55.0
			if deck.has_point(dp) and dp.distance_to(center) < best_d:
				best_d = dp.distance_to(center)
				deck_goal = dp
		w._issue_order(deck_goal + overpass.RISE)
		var up_ok := await _drive_until(squad, deck_goal, 180.0, 1500)
		var on_deck_ok := squad.all(func(u): return is_instance_valid(u) and u.special.has("hollywood_on_deck"))
		w._issue_order(street)
		var down_ok := false
		for _f in 1800:
			await get_tree().physics_frame
			if squad.all(func(u): return is_instance_valid(u) and not u.special.has("hollywood_on_deck") and u.position.distance_to(street) <= 220.0):
				down_ok = true
				break
		var off_deck_ok := squad.all(func(u): return is_instance_valid(u) and not u.special.has("hollywood_on_deck"))
		for t in squad:
			if is_instance_valid(t): t.queue_free()
		var ok := up_ok and on_deck_ok and down_ok and off_deck_ok
		expect(ok, "ALL02 高桥 #%d 3 车大编队常规点击上下桥 (up=%s on=%s down=%s off=%s)" % [idx + 1, up_ok, on_deck_ok, down_ok, off_deck_ok])
		if ok: decks_passed += 1
	expect(decks_passed == decks.size(), "ALL02 全部 6 座高桥大编队实车上下桥通过 (%d/6)" % decks_passed)

	# 2. SOV07: drive Rhino tank both ways across every low bridge span & verify under-bridge river continuity
	w = await _launch("yr_head_games", "苏俄", 1)
	w.allied_state.erase("head_brief_stage")
	w.allied_state.head_intro_done = true
	for u in w.units.duplicate():
		if w.actor_alive(u) and u.side == "enemy": u._die(null, true)
	for b in w.buildings.duplicate():
		if w.actor_alive(b) and b.side == "enemy" and not b.data.get("weapon", {}).is_empty(): b._die(null, true)
	await get_tree().process_frame
	var bridge_mod = preload("res://scripts/world/bridge_damage.gd")
	var spans: Array = bridge_mod.spans(w)
	expect(spans.size() >= 1, "SOV07 检测到低桥数量=%d" % spans.size())
	for idx in spans.size():
		var span: Rect2 = spans[idx]
		var horizontal: bool = span.size.x >= span.size.y
		var axis := Vector2.RIGHT if horizontal else Vector2.DOWN
		var half_len := (span.size.x if horizontal else span.size.y) * 0.5 + 110.0
		var mid := span.get_center()
		var bank_a := w.path_service.nearest_reachable(mid - axis * half_len, mid - axis * half_len, false, 6)
		var bank_b := w.path_service.nearest_reachable(mid + axis * half_len, mid + axis * half_len, false, 6)
		var tank = w.spawn_unit("HTNK", "ally", bank_a)
		tank.order_move(bank_b)
		var ab_ok := await _drive_until([tank], bank_b, 95.0, 1000)
		tank.order_move(bank_a)
		var ba_ok := await _drive_until([tank], bank_a, 95.0, 1000)
		if is_instance_valid(tank): tank.queue_free()
		expect(ab_ok and ba_ok, "SOV07 低桥 #%d 犀牛坦克双向完整过桥 (%s/%s)" % [idx + 1, ab_ok, ba_ok])
		var perp := Vector2.DOWN if horizontal else Vector2.RIGHT
		var w1 := w.path_service.nearest_reachable(mid - perp * 110.0, mid, true, 6)
		var w2 := w.path_service.nearest_reachable(mid + perp * 110.0, mid, true, 6)
		var water_ok := w1.is_finite() and w2.is_finite() and w.path_service.same_zone(w1, w2, true)
		expect(water_ok, "SOV07 低桥 #%d 桥下河道水面连通" % (idx + 1))

	print("SUMMARY: passed=%d failed=%d" % [passed, failed])
	get_tree().quit(0 if failed == 0 else 1)
