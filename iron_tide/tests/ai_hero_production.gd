extends Node

const Academy = preload("res://scripts/rules/academy.gd")
const HeroReinf = preload("res://scripts/rules/hero_reinforcements.gd")
const LeizhuReinf = preload("res://scripts/rules/leizhu_reinforcements.gd")
const Pair6Reinf = preload("res://scripts/rules/pair6_reinforcements.gd")
const Convoy = preload("res://scripts/units/convoy_heroes.gd")
const Leizhu = preload("res://scripts/units/leizhu.gd")
const Peregrine = preload("res://scripts/units/peregrine.gd")
const Tungsten = preload("res://scripts/units/tungsten_hero.gd")
const Sparkcore = preload("res://scripts/units/sparkcore_hero.gd")
const Stars = preload("res://scripts/rules/hollywood_heroes.gd")

var checks := 0
var failures := 0

func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok: failures += 1
	print(("通过：" if ok else "失败：") + label)

func _ready() -> void:
	run.call_deferred()

func run() -> void:
	BattleRequest.configure_skirmish(MatchRules.RA2, {"map_size": 3200, "starting_funds": 8000, "enemy_base": "allied"})
	var screen := preload("res://scenes/battle.tscn").instantiate()
	add_child(screen)
	var world: Battle = screen.battle
	world.paused = true
	for id in GameData.UNIQUE_HERO_TYPES:
		check(not GameData.ai_product_allowed(id), id + " 不进入 AI 候选池")
	for id in ["E1", "E2", "MTNK", "HTNK", "ORCA", "TTNK", "FV", "HARV"]:
		check(GameData.ai_product_allowed(id), id + " 普通兵种不受英雄禁令影响")
	var ai = world.skirmish_ai
	check(ai != null and "E1" in ai._unit_pool and not "TANY" in ai._unit_pool, "正式遭遇战 AI 候选池保留美国大兵而排除谭雅")
	var factory: Building = world._place_building("GAPILE", "enemy", Vector2(1500, 1400), true)
	factory.buildable.assign(["TANY", "E1"])
	factory._buildup_play = -1.0
	factory.powered = false
	check(not factory.can_queue("TANY") and not factory.enqueue("TANY"), "敌方兵营不能排队制造谭雅")
	check(factory.enqueue("E1"), "同一兵营仍能排普通步兵")
	factory.cancel_queue()
	factory.production.assign(["TANY", "E1"])
	var funds := world.funds_for("enemy")
	factory.progress = 3.0
	factory.production_paid = 20.0
	factory._tick_unit_queues(1.0)
	check(factory.production == ["E1"] and is_equal_approx(world.funds_for("enemy"), funds + 20.0), "既有非法订单取消退款，不堵合法订单")
	var player_factory: Building = world._place_building("GAPILE", "ally", Vector2(1300, 1400), true)
	world._place_building("GATECH", "ally", Vector2(1050, 1400), true)
	player_factory.buildable.assign(["TANY"])
	var player_block := player_factory.queue_block_reason("TANY")
	check(player_factory.enqueue("TANY"), "玩家满足前置时仍可制造谭雅" + player_block)
	BattleRequest.house_teams["house2"] = 0
	factory.side = "house2"
	check(not factory.can_queue("TANY") and not factory.enqueue("TANY"), "其他电脑房同样不能排英雄")
	var story_actor = world.spawn_unit("YURIPR", "enemy", Vector2(1520, 1600))
	check(story_actor != null, "指定阵营的场景脚本仍可直接放置英雄")
	BattleRequest.house_teams.clear()
	screen.queue_free()
	await get_tree().process_frame
	await _verify_ai_hero_triggers_blocked()
	print("AI_HERO_PRODUCTION %d/%d" % [checks - failures, checks])
	get_tree().quit(1 if failures else 0)

func _verify_ai_hero_triggers_blocked() -> void:
	BattleRequest.configure_skirmish(MatchRules.EXTENDED, {"map_size": 3200, "starting_funds": 50000, "enemy_base": "allied", "country": "美国"})
	var screen := preload("res://scenes/battle.tscn").instantiate()
	add_child(screen)
	var world: Battle = screen.battle
	world.paused = true
	BattleRequest.combat_context = {
		"reinforcement_hero_unlocked": {"ORCA": true, "TTNK": true, "HARV": true, "TNKD": true, "TERROR": true},
		"commando_hero_unlocked": {"TANY": true, "BORIS": true},
		"hollywood_roster": ["CLNT", "ARND", "STLN"],
	}
	BattleRequest.house_teams = {"ally": 1, "enemy": 2, "house2": 1, "house3": 2}

	var ai_sides := ["enemy", "house2", "house3"]
	for side in ai_sides:
		for hid in ["ORCA", "TTNK", "HARV", "TNKD", "TERROR"]:
			check(not Academy.reinforcement_unlocked(hid, side), "%s 无法解锁 %s 增援英雄" % [side, hid])

	# 1. AI cannot queue or build NEUTRALSTUDIO, and Stars.promote rejects AI
	world._place_building("GACNST", "enemy", Vector2(1800, 1800), true)
	world.request_structure("NEUTRALSTUDIO", "enemy")
	check(not world.enemy_struct_queue.any(func(j): return str(j.get("id", "")) == "NEUTRALSTUDIO"), "AI 不能建造中立英雄制造所")
	var ai_studio: Building = world._place_building("NEUTRALSTUDIO", "enemy", Vector2(1950, 1800), true)
	var ai_star = world.spawn_unit("CLNT", "enemy", Vector2(1960, 1850), ai_studio)
	Stars.promote(ai_star)
	check(not ai_star.special.has("academy_hero") and not ai_star.special.has("studio"), "AI 中立英雄不会被晋升")

	# 2. AI IFV boarding never triggers Convoy FV hero; HARV paid production never triggers HARV hero
	for side in ai_sides:
		var fv = world.spawn_unit("FV", side, Vector2(1200, 1200))
		var e1 = world.spawn_unit("E1", side, fv.position)
		e1.logistics.request_board(fv)
		e1.logistics.tick(0.1)
		check(e1.embarked_in == fv and not fv.special.has("academy_hero") and not fv.special.has("convoy"), "%s AI 多功能步兵车上车不触发引片英雄" % side)
		check(not Convoy.promote(fv, world, MetaProgress), "%s AI 直接晋升引片被拒" % side)

		var weap: Building = world._place_building("NAWEAP", side, Vector2(1300, 1300), true)
		weap._buildup_play = -1.0
		var harv = world.spawn_unit("HARV", side, Vector2(1350, 1350), weap)
		HeroReinf.produced(world, weap, harv)
		check(not harv.special.has("academy_hero") and not harv.special.has("convoy"), "%s AI 生产采矿车不触发老秤英雄" % side)
		check(not Convoy.promote(harv, world, MetaProgress), "%s AI 直接晋升老秤被拒" % side)

		# 3. AI 3x TTNK paid production never triggers Leizhu hero
		for i in 3:
			var ttnk = world.spawn_unit("TTNK", side, Vector2(1400 + i * 30, 1400), weap)
			HeroReinf.produced(world, weap, ttnk)
			Leizhu.promote(MetaProgress, world, ttnk)
		LeizhuReinf.tick(world, 0.5)
		check(not world.units.any(func(u): return world.actor_alive(u) and u.side == side and Leizhu.active(u)), "%s AI 生产磁能坦克不触发雷铸英雄" % side)

		# 4. AI aircraft production never triggers Peregrine hero
		var air: Building = world._place_building("GAAIRC", side, Vector2(1500, 1500), true)
		air._buildup_play = -1.0
		var orca = world.spawn_unit("ORCA", side, Vector2(1520, 1520), air)
		HeroReinf.produced(world, air, orca)
		Peregrine.promote(MetaProgress, world, orca)
		HeroReinf.tick(world, 0.5)
		check(not world.units.any(func(u): return world.actor_alive(u) and u.side == side and Peregrine.active(u)), "%s AI 生产飞机不触发游隼英雄" % side)

		# 5. AI Pair-6 (TNKD / TERROR) building_ready, produced and direct promote all blocked
		var gaweap: Building = world._place_building("GAWEAP", side, Vector2(1600, 1600), true)
		var nahand: Building = world._place_building("NAHAND", side, Vector2(1700, 1600), true)
		var naradr: Building = world._place_building("NARADR", side, Vector2(1800, 1600), true)
		Pair6Reinf.building_ready(world, gaweap)
		Pair6Reinf.building_ready(world, air)
		Pair6Reinf.building_ready(world, nahand)
		Pair6Reinf.building_ready(world, naradr)
		for i in 5:
			var veh = world.spawn_unit("MTNK", side, Vector2(1620 + i * 25, 1660), gaweap)
			var inf = world.spawn_unit("E2", side, Vector2(1720 + i * 20, 1660), nahand)
			Pair6Reinf.produced(world, gaweap, veh)
			Pair6Reinf.produced(world, nahand, inf)
		var tnkd = world.spawn_unit("TNKD", side, Vector2(1650, 1720), gaweap)
		var terror = world.spawn_unit("TERROR", side, Vector2(1750, 1720), nahand)
		Tungsten.promote(MetaProgress, world, tnkd)
		Sparkcore.promote(MetaProgress, world, terror)
		Pair6Reinf.tick(world, 0.5)
		check(not Tungsten.active(tnkd) and not Sparkcore.active(terror), "%s AI 不触发钨锋与燃芯英雄" % side)

		# 6. Academy.promote and built reject all AI heroes
		for hid in Academy.HEROES.keys():
			var u = world.spawn_unit(hid, side, Vector2(1000, 1000))
			Academy.built(MetaProgress, world, hid, u, nahand)
			Academy.promote(MetaProgress, world, hid, u, nahand, true)
			check(not u.special.has("academy_hero"), "%s AI 单位 %s 无法经 Academy 晋升英雄" % [side, hid])

	# 7. Stale saved pending rows for AI are retired on tick without spawning heroes
	var before_units := world.units.size()
	world.allied_state[HeroReinf.KEY] = {"enemy": {"origin": Vector2(1100, 1100), "pending": true, "retry": 0.0}}
	world.allied_state[LeizhuReinf.KEY] = {"enemy": {"count": 3, "origin": Vector2(1100, 1100), "pending": true, "retry": 0.0}}
	world.allied_state[Pair6Reinf.KEY] = {
		"TNKD:enemy": {"count": 3, "origin": Vector2(1100, 1100), "pending": true, "deployed": false, "retry": 0.0},
		"TERROR:house2": {"count": 5, "origin": Vector2(1100, 1100), "pending": true, "deployed": false, "retry": 0.0},
	}
	HeroReinf.tick(world, 0.5)
	LeizhuReinf.tick(world, 0.5)
	Pair6Reinf.tick(world, 0.5)
	check(world.units.size() == before_units, "旧存档残留的 AI 待增援记录不会刷出英雄")
	check(not world.allied_state[HeroReinf.KEY]["enemy"].pending and not world.allied_state[LeizhuReinf.KEY]["enemy"].pending and not world.allied_state[Pair6Reinf.KEY]["TNKD:enemy"].pending and not world.allied_state[Pair6Reinf.KEY]["TERROR:house2"].pending, "旧存档残留的 AI 待增援记录在 tick 时全部退役")

	# 8. Player ("ally") eligibility remains intact
	check(Academy.reinforcement_unlocked("TTNK", "ally") and Academy.reinforcement_unlocked("HARV", "ally"), "玩家自身增援英雄资格不受影响")
	BattleRequest.house_teams.clear()
	screen.queue_free()
	await get_tree().process_frame
