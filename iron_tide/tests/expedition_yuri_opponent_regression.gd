extends "res://tests/expedition_regression.gd"
const FieldMissions = preload("res://scripts/expedition/field_missions.gd")
const ReinforcementPlan = preload("res://scripts/expedition/reinforcement_plan.gd")

func _ready() -> void:
	output_dir = OS.get_environment("IRON_TIDE_REPORT_DIR")
	if not OS.get_user_data_dir().contains("CodexIronTideValidation"):
		get_tree().quit(2)
		return
	MetaProgress.reset_save()
	check_routes_and_camp_ui()
	await check_escort_and_yuri_opening()
	await check_radar_napsis_and_multi_front()
	await check_stage20_and_late_guards()
	await check_field_missions_and_defense_immunity()
	await check_mind_control_settlement()
	print("EXPEDITION_YURI_OPPONENT checks=", checks.size(), " failed=", failed)
	if not output_dir.is_empty():
		FileAccess.open(output_dir.path_join("expedition_yuri_opponent.json"), FileAccess.WRITE).store_string(
			JSON.stringify({"checks": checks, "failed": failed}, "  ")
		)
	get_tree().quit(0 if failed == 0 else 1)

func check_routes_and_camp_ui() -> void:
	check(Expedition.start("美国", "", 20261130) and Expedition.choose(0), "start isolated run")
	var counts := {"美国": 0, "苏俄": 0, "尤里": 0}
	var distinct_pairs := true
	for stage in range(1, Campaign.TOTAL + 1):
		var probe: Dictionary = Expedition.state.duplicate(true)
		probe.stage = stage
		probe.phase = "ready"
		var r: Array = Campaign.routes(probe)
		for row: Dictionary in r:
			var enemy := str(row.get("enemy", ""))
			counts[enemy] = int(counts.get(enemy, 0)) + 1
		if stage < Campaign.TOTAL and r.size() == 2:
			if r[0].enemy == r[1].enemy:
				distinct_pairs = false
		if stage == 15:
			check(r[0].enemy == "尤里", "chapter 3 psychic boss route 0 is Yuri", r[0].enemy)
		if stage == Campaign.TOTAL:
			check(r.size() == 1 and r[0].enemy == "尤里", "stage 30 finale opposes Yuri", r[0].enemy)
	check(counts["美国"] >= 18 and counts["苏俄"] >= 18 and counts["尤里"] >= 18, "all three enemy factions appear evenly across 30 stages", counts)
	check(distinct_pairs, "paired routes never repeat the same primary enemy faction")
	check(Campaign.enemy_roster("尤里", 1) == ["尤里"], "single Yuri roster")
	check(Campaign.enemy_roster("尤里", 2) == ["尤里", "美国"], "dual roster starting Yuri")
	check(Campaign.enemy_roster("美国", 3) == ["美国", "苏俄", "尤里"], "triple roster mixes all three factions")
	# Camp UI displays Yuri and multi-front combined enemy labels.
	var camp_run: Dictionary = Expedition.state.duplicate(true)
	camp_run.stage = 19
	camp_run.phase = "ready"
	Expedition.ready(camp_run)
	camp_run.routes[0].enemy = "尤里"
	camp_run.routes[0].enemy_count = 1
	camp_run.routes[1].enemy = "美国"
	camp_run.routes[1].enemy_count = 3
	check(Expedition.commit(camp_run), "commit camp for UI check")
	var camp = load("res://scenes/expedition.tscn").instantiate()
	add_child(camp)
	var labels: Array = camp.find_children("*", "Label", true, false)
	check(labels.any(func(l): return l.text.contains("对手 尤里 ·")), "camp route card shows single Yuri opponent")
	check(labels.any(func(l): return l.text.contains("对手 美国、苏俄、尤里 ·")), "camp route card shows all multi-front opponent factions")
	camp.free()

func check_escort_and_yuri_opening() -> void:
	new_ready("美国", 3, "exp_plain")
	check(Expedition.state.routes[0].enemy == "尤里", "stage 3 route 0 naturally assigns Yuri")
	check(Expedition.launch(0), "launch stage 3 vs Yuri")
	if not instantiate_battle():
		await finish()
		return
	check(battle.roster_faction("enemy") == "yuri", "enemy roster faction is Yuri")
	var enemy_ids: Array = battle.owned_building_ids("enemy")
	for bid in ["YACNST", "YAPOWR", "YAREFN", "YABRCK", "YAWEAP"]:
		check(bid in enemy_ids, "Yuri opening base has " + bid, enemy_ids)
	# Mind control units cannot target expedition convoy mission units.
	var tasks = screen.expedition_runtime.tasks
	var convoy = tasks.actor("convoy0")
	check(convoy != null and convoy.special.get("expedition_mission_unit", false), "convoy truck marked as mission unit")
	for uid in ["YURI", "YURIPR", "MIND"]:
		var psi = battle.spawn_unit(uid, "enemy", convoy.position + Vector2(120, 0))
		check(psi != null and not AlliedAbilities.valid_weapon_target(psi, convoy, psi.weapon, true), uid + " cannot mind-control escort convoy")
		if psi != null: psi._die()
	# Chapter 1 (difficulty 1) Yuri AI does not queue superweapons.
	var ai = battle.skirmish_ai
	check(ai != null and ai.difficulty == 1 and ai.enemy_base == "yuri", "chapter 1 Yuri skirmish AI active")
	battle._place_building("NAPSIS", "enemy", battle.enemy_base_center + Vector2(-220, -160), true)
	battle._place_building("YATECH", "enemy", battle.enemy_base_center + Vector2(220, -160), true)
	battle._place_building("YAGRND", "enemy", battle.enemy_base_center + Vector2(-340, 0), true)
	battle._place_building("NACLON", "enemy", battle.enemy_base_center + Vector2(340, 0), true)
	for b in battle.buildings:
		if b.side == "enemy": b._buildup_play = -1; b.under_construction = false
	battle.enemy_funds = 50000.0
	ai._try_build()
	var queued_ids: Array = battle.structure_jobs("building", "enemy").map(func(j): return str(j.get("id", ""))) + battle.structure_jobs("defense", "enemy").map(func(j): return str(j.get("id", "")))
	check("YAGNTC" not in queued_ids and "YAPPET" not in queued_ids, "difficulty 1 Yuri AI does not queue superweapons", queued_ids)
	# Checkpoint save & restore works cleanly against Yuri opponent.
	check(Expedition.checkpoint(battle), "save Yuri battle checkpoint")
	await finish()
	check(Expedition.load_run() and Expedition.prepare_battle(), "reload Yuri battle checkpoint")
	if instantiate_battle():
		check(battle.roster_faction("enemy") == "yuri", "restored Yuri opponent retains faction")
		await finish()

func check_radar_napsis_and_multi_front() -> void:
	# Stage 8 radar raid against Yuri places/marks NAPSIS instead of GAAIRC/NARADR.
	new_ready("苏俄", 8, "ore_frontier")
	var run: Dictionary = Expedition.state.duplicate(true)
	run.routes[0].enemy = "尤里"
	run.routes[0].enemy_count = 1
	Expedition.commit(run)
	check(Expedition.launch(0), "launch stage 8 radar vs Yuri")
	if instantiate_battle():
		var tasks = screen.expedition_runtime.tasks
		var radar = tasks.actor("radar")
		check(radar != null and radar.building_id == "NAPSIS" and radar.side == "enemy", "radar objective vs Yuri uses NAPSIS", radar.building_id if radar != null else "null")
		await finish()
	# Stage 19 multi-front route 1 spawns all three enemy factions with independent HQs.
	new_ready("美国", 19)
	var mf: Dictionary = Expedition.state.duplicate(true)
	mf.routes[1].enemy_count = 3
	mf.routes[1].enemy = "美国"
	Expedition.commit(mf)
	check(Expedition.launch(1), "launch stage 19 triple-front expedition")
	if instantiate_battle():
		var factions := {}
		var hqs := {}
		for side: String in ["enemy", "ai2", "ai3"]:
			factions[battle.roster_faction(side)] = side
			for b in battle.buildings:
				if battle.actor_alive(b) and b.side == side and b.is_hq:
					hqs[b.building_id] = side
		check(factions.has("allied") and factions.has("soviet") and factions.has("yuri"), "triple-front battle has allied, soviet and yuri AI houses", factions)
		check(hqs.has("GACNST") and hqs.has("NACNST") and hqs.has("YACNST"), "all three faction HQs exist on triple-front map", hqs)
		var yuri_side := str(factions.get("yuri", ""))
		check(battle.house_controllers.has(yuri_side) and battle.house_controllers[yuri_side].enemy_base == "yuri", "Yuri multi-front house runs independent HouseAI")
		await finish()

func check_stage20_and_late_guards() -> void:
	# Stage 20 Boss vs Yuri spawns LTNK command vehicle.
	new_ready("美国", 20, "exp_plain")
	var s20: Dictionary = Expedition.state.duplicate(true)
	s20.routes[0].enemy = "尤里"
	Expedition.commit(s20)
	check(Expedition.launch(0), "launch stage 20 Boss vs Yuri")
	if instantiate_battle():
		var command = screen.expedition_runtime.tasks.actor("command")
		check(command != null and command.unit_id == "LTNK" and command.side == "enemy", "stage 20 Yuri command vehicle is LTNK", command.unit_id if command != null else "null")
		await finish()
	# Stage 30 Finale vs Yuri deploys Yuri late guards.
	new_ready("美国", 30, "exp_fortress")
	check(Expedition.state.routes[0].enemy == "尤里", "stage 30 naturally opposes Yuri")
	check(Expedition.launch(0), "launch stage 30 Finale vs Yuri")
	if instantiate_battle():
		var guards: Array = battle.units.filter(func(u): return battle.actor_alive(u) and u.side == "enemy" and not u.is_harvester and u.unit_id != "SLAV")
		check(guards.size() >= 10, "stage 30 spawns Yuri late guards", guards.size())
		check(guards.all(func(u): return u.unit_id in ["LTNK", "INIT", "YTNK", "BRUTE"]), "all Yuri late guards belong to Yuri roster", guards.map(func(u): return u.unit_id))
		await finish()

func check_field_missions_and_defense_immunity() -> void:
	# Stage 29 defend vs Yuri: YURIPR cannot mind-control defense HQ; divert & radio spawn Yuri troops.
	new_ready("美国", 29, "exp_plain")
	var s29: Dictionary = Expedition.state.duplicate(true)
	s29.routes[0].enemy = "尤里"
	Expedition.commit(s29)
	check(Expedition.launch(0), "launch stage 29 defend vs Yuri")
	if instantiate_battle():
		var tasks = screen.expedition_runtime.tasks
		var defense = tasks.actor("defense")
		var prime = battle.spawn_unit("YURIPR", "enemy", defense.position + Vector2(180, 0))
		check(prime != null and not AlliedAbilities.valid_weapon_target(prime, defense, prime.weapon, true), "YURIPR cannot mind-control defense HQ")
		if prime != null: prime._die()
		# Check divert convoy uses Yuri units when enemy is Yuri.
		var fm := FieldMissions.new()
		fm.world = battle
		var field = screen.expedition_runtime.field_ops
		var divert_obj := {"id": "test_divert", "kind": "divert", "position": battle.player_start().lerp(battle.enemy_base_center, 0.5), "progress": 0.0, "done": false, "failed": false}
		var before_convoy: int = battle.units.size()
		var prepared := fm.prepare(field, divert_obj, "divert", 1234)
		check(prepared, "prepare Yuri divert convoy")
		if prepared:
			var convoy_ids: Array = battle.units.slice(before_convoy).map(func(u): return u.unit_id)
			check(convoy_ids == ["YTNK", "INIT", "LTNK"], "divert convoy vs Yuri spawns YTNK/INIT/LTNK", convoy_ids)
		# Check radio false-signal ambush spawns INIT when enemy is Yuri.
		var station: Vector2 = tasks.ground(battle.player_start() + Vector2(360, -180))
		var radio_obj := {"id": "test_radio", "kind": "radio", "position": station + Vector2(300, 0), "stations": [station, station + Vector2(400, 0)], "real": 1, "listened": true, "ambushed": false, "done": false, "failed": false}
		var scout = battle.spawn_unit("E1", "ally", station)
		var before_radio: int = battle.units.size()
		fm.radio(radio_obj)
		var ambush_ids: Array = battle.units.slice(before_radio).map(func(u): return u.unit_id)
		check(not ambush_ids.is_empty() and ambush_ids.all(func(id): return id == "INIT"), "radio ambush vs Yuri spawns INIT", ambush_ids)
		if scout != null: scout._die()
		await finish()

func check_mind_control_settlement() -> void:
	# 1. Temporarily mind-controlled legion unit & hero return safely on victory.
	new_ready("美国", 6, "exp_plain")
	var run: Dictionary = Expedition.state.duplicate(true)
	run.routes[0].enemy = "尤里"
	run.heroes = ["MTNK", "FV"]
	run.hero = "MTNK"
	run.wounded_heroes = []
	run.hero_wounded = false
	Expedition.commit(run)
	check(Expedition.launch(0), "launch stage 6 for mind-control settlement")
	if not instantiate_battle():
		await finish()
		return
	receive_scheduled_army()
	var legion_tank = null
	var hero_tank = null
	var hero_ifv = null
	for u in battle.units:
		if not battle.actor_alive(u) or u.side != "ally": continue
		var hid := str(u.special.get("academy_hero", ""))
		if hid == "MTNK": hero_tank = u
		elif hid == "FV": hero_ifv = u
		elif u.special.get(ReinforcementPlan.MEMBER, false) and u.unit_id == "MTNK" and legion_tank == null: legion_tank = u
	if legion_tank == null:
		legion_tank = battle.spawn_unit("MTNK", "ally", battle.player_start() + Vector2(220, 0))
		legion_tank.special[ReinforcementPlan.MEMBER] = true
	check(hero_tank != null and hero_ifv != null and legion_tank != null, "scheduled heroes and legion unit landed")
	var yuri1 = battle.spawn_unit("YURI", "enemy", legion_tank.position + Vector2(100, 0))
	var yuri2 = battle.spawn_unit("YURI", "enemy", hero_tank.position + Vector2(100, 0))
	var yuri3 = battle.spawn_unit("YURI", "enemy", hero_ifv.position + Vector2(100, 0))
	AlliedAbilities.apply_mind_control(yuri1, legion_tank)
	yuri1.special.controlled = legion_tank
	AlliedAbilities.apply_mind_control(yuri2, hero_tank)
	yuri2.special.controlled = hero_tank
	AlliedAbilities.apply_mind_control(yuri3, hero_ifv)
	yuri3.special.controlled = hero_ifv
	check(legion_tank.side == "enemy" and hero_tank.side == "enemy" and hero_ifv.side == "enemy", "enemy Yuris took temporary control")
	# Kill mind-controlled FV hero during battle: must record hero death & legion loss.
	hero_ifv._die()
	check("FV" in battle.allied_state.get("expedition_hero_deaths", []), "mind-controlled hero killed in battle records hero death")
	check(int(battle.allied_state.get("expedition_legion_deaths", {}).get("FV", 0)) >= 1, "mind-controlled legion unit death records legion loss")
	# Settle victory while legion_tank and hero_tank are still temporarily controlled.
	check(Expedition.settle(battle, true), "settle victory with active hostile mind control")
	check(legion_tank.side == "ally" and hero_tank.side == "ally", "temporary hostile mind controls released on victory")
	var saved_heroes: Array = Expedition.state.survivors.filter(func(r): return str(r.get("hero", "")) == "MTNK")
	check(saved_heroes.size() == 1 and "MTNK" not in Expedition.state.wounded_heroes, "freed hero returns unwounded to camp")
	check("FV" in Expedition.state.wounded_heroes, "hero killed while mind-controlled becomes wounded in camp")
	await finish()

	# 2. Permanent Psychic Dominator (YAPPET) conversion marks hero wounded on victory.
	new_ready("美国", 12, "exp_plain")
	var run2: Dictionary = Expedition.state.duplicate(true)
	run2.routes[0].enemy = "尤里"
	run2.heroes = ["MTNK"]
	run2.hero = "MTNK"
	run2.wounded_heroes = []
	run2.hero_wounded = false
	Expedition.commit(run2)
	check(Expedition.launch(0), "launch stage 12 for dominator settlement")
	if not instantiate_battle():
		await finish()
		return
	receive_scheduled_army()
	var dom_hero = null
	for u in battle.units:
		if battle.actor_alive(u) and u.side == "ally" and str(u.special.get("academy_hero", "")) == "MTNK":
			dom_hero = u
			break
	check(dom_hero != null, "scheduled hero landed for dominator test")
	for i in 4:
		var p = battle._place_building("YAPOWR", "enemy", battle.enemy_base_center + Vector2(-420 + i * 160, -180), true)
		if p != null: p._buildup_play = -1; p.under_construction = false
	var dominator = battle._place_building("YAPPET", "enemy", battle.enemy_base_center + Vector2(-240, 0), true)
	dominator._buildup_play = -1
	dominator.under_construction = false
	battle._update_power()
	dominator._sw_charge = dominator.sw_recharge()
	if is_instance_valid(battle.fog):
		battle.fog._reveal("enemy", dom_hero.position, 400.0, 20.0)
	check(preload("res://scripts/world/yuri_support.gd").launch(dominator, dom_hero.position), "enemy Psychic Dominator fires on hero")
	check(dom_hero.side == "enemy" and str(dom_hero.special.get("dominator_original_side", "")) == "ally", "Psychic Dominator records original side")
	check(Expedition.settle(battle, true), "settle victory with permanently dominated hero")
	check("MTNK" in Expedition.state.wounded_heroes, "permanently dominated hero is marked wounded at camp")
	await finish()
