extends "res://tests/expedition_regression.gd"

const Contacts = preload("res://scripts/expedition/contact_catalog.gd")
const Gifts = preload("res://scripts/expedition/commander_keepsakes.gd")
const Mail = preload("res://scripts/expedition/cycle_letters.gd")
const Guide = preload("res://scripts/expedition/field_guide.gd")
const Insights = preload("res://scripts/expedition/insights.gd")
const RA3_IDS := ["dmitri", "svetlana", "fyodor"]

func _ready() -> void:
	if not OS.get_user_data_dir().contains("CodexIronTideValidation"):
		get_tree().quit(2)
		return
	MetaProgress.reset_save()
	get_tree().paused = false
	test_cross_game_rules_matrix()
	test_ra3_contacts_catalog_and_portraits()
	await test_cross_game_rescue_no_build_rights_but_reinforcement()
	await test_same_game_rescue_grants_build_rights()
	await test_ra3_soviet_ally_deployment_and_production("yr_unrepent", "dmitri")
	await test_ra3_soviet_ally_deployment_and_production("ra3_hostile_hostel", "svetlana")
	await test_ra3_soviet_ally_deployment_and_production("ra3_repair_bay", "fyodor")
	await test_ra3_soviet_keepsake_orders()
	test_ra2_only_entry_and_ra3_map_pool()
	print("EXPEDITION RA3 SOVIET CONTACTS checks=", checks.size(), " failed=", failed)
	get_tree().quit(0 if failed == 0 else 1)

func test_cross_game_rules_matrix() -> void:
	check(Rules.game_of_country("美国") == "ra2", "USA belongs to ra2")
	check(Rules.game_of_country("苏俄") == "ra2", "Soviet belongs to ra2")
	check(Rules.game_of_country("尤里") == "ra2", "Yuri belongs to ra2")
	check(Rules.game_of_country("苏联 (RA3)") == "ra3", "RA3 Soviet belongs to ra3")
	check(Rules.game_of_country("GDI (C&C4)") == "cnc4", "C&C4 GDI belongs to cnc4")
	check(Rules.contact_grants_build_rights("美国", "英国"), "same game RA2 USA + UK allows build rights")
	check(Rules.contact_grants_build_rights("美国", "尤里"), "same game RA2 USA + Yuri allows build rights")
	check(Rules.contact_grants_build_rights("苏俄", "美国"), "same game RA2 Soviet + USA allows build rights")
	check(not Rules.contact_grants_build_rights("美国", "苏联 (RA3)"), "cross game RA2 USA + RA3 Soviet denies build rights")
	check(not Rules.contact_grants_build_rights("苏俄", "苏联 (RA3)"), "cross game RA2 Soviet + RA3 Soviet denies build rights")
	check(not Rules.contact_grants_build_rights("美国", "GDI (C&C4)"), "cross game RA2 USA + C&C4 GDI denies build rights")
	check(Rules.contact_grants_build_rights("苏联 (RA3)", "苏联 (RA3)"), "same game RA3 + RA3 allows build rights")
	check(not Rules.contact_grants_build_rights("苏联 (RA3)", "美国"), "cross game RA3 + RA2 denies build rights")
	check(Rules.same_game_unit("美国", "TNKD"), "RA2 player same game as RA2 unit")
	check(not Rules.same_game_unit("美国", "R3S_HAMMER"), "RA2 player cross game with RA3 unit")
	check(not Rules.same_game_unit("苏俄", "C4GDI_TITAN"), "RA2 player cross game with C&C4 unit")
	check(Rules.same_game_unit("苏联 (RA3)", "R3S_HAMMER"), "RA3 player same game as RA3 unit")

func test_ra3_contacts_catalog_and_portraits() -> void:
	check(Contacts.PEOPLE.size() == 19 and Gifts.ITEMS.size() == 19, "19 total expedition contacts and keepsakes")
	check(Gifts.ICON_SHEET.get_size() == Vector2(1216, 64), "keepsakes atlas expanded to 19 cells (1216x64)")
	var textures: Array = []
	for id in RA3_IDS:
		check(Contacts.PEOPLE.has(id), "RA3 Soviet contact registered: " + id)
		var p: Dictionary = Contacts.PEOPLE[id]
		check(p.country == "苏联 (RA3)", id + " belongs to RA3 Soviet")
		var tex := Contacts.portrait(id)
		check(tex != null and tex.get_width() == 256 and tex.get_height() == 256, id + " has 256x256 portrait texture")
		check(tex not in textures, id + " has distinct portrait")
		textures.append(tex)
		check(p.chapters.size() == 8, id + " has 8 chapters")
		check(Gifts.ITEMS.has(id) and Gifts.icon(id) != null, id + " has keepsake and atlas icon")
		check(Gifts.REUNIONS.get(id, []).size() == 4, id + " has 4 keepsake reunion stories")
		check(Mail.MAIL.get(id, []).size() == 5, id + " has 5 cycle letters")
		for uid in p.opening_squad:
			check(GameData.unit_index.has(uid), id + " opening squad unit exists: " + uid)

func test_cross_game_rescue_no_build_rights_but_reinforcement() -> void:
	for person in RA3_IDS:
		var profile: Dictionary = Contacts.PEOPLE[person]
		var uid: String = profile.permit
		var seed_val := Contacts.PEOPLE.keys().find(person) - 1
		check(Expedition.start("美国", "", seed_val) and Expedition.choose(0), "start RA2 USA for cross-game contact " + person)
		var next: Dictionary = Expedition.state.duplicate(true)
		Expedition.ready(next)
		next.routes[0].map = "exp_plain"
		check(Expedition.commit(next) and Expedition.launch(0), "launch rescue stage for " + person)
		if not instantiate_battle(): return
		var field = screen.expedition_runtime.field_ops
		var objs: Array = field.data.objectives.filter(func(o): return o.kind == "contact" and o.person.id == person)
		check(objs.size() == 1, "naturally selected RA3 Soviet contact " + person)
		if objs.is_empty(): await finish(); continue
		check(field.summary().contains("仅增援权"), "side mission summary states cross-game reinforcement-only for " + person)
		battle.spawn_unit("E1", "ally", objs[0].position)
		field.tick(20)
		check(objs[0].done and field.data.contacts.size() == 1, "rescued RA3 Soviet contact " + person)
		check(screen.hud.minimap._radio_portrait.texture == Contacts.portrait(person), "HUD radar shows portrait for " + person)
		check(Expedition.settle(battle, true), "settle victory after rescuing " + person)
		await finish()
		check(Expedition.load_run(), "reload campaign after cross-game rescue " + person)
		var report: Dictionary = Expedition.state.battle_reports.back()
		check(uid not in Expedition.state.get("training_permits", []), person + " does NOT grant training permit to RA2 player")
		check(uid not in Expedition.state.licenses, person + " does NOT grant build license to RA2 player")
		check(uid not in Expedition.state.catalog, person + " does NOT add RA3 unit to RA2 catalog")
		check(report.get("training_permits", []).is_empty(), person + " report lists no training permits")
		check(report.get("cross_game_contacts", []).any(func(c): return c.id == person), person + " report logs cross-game contact")
		check(Insights.review_text(report).contains("仅增援权"), person + " review text explains reinforcement-only rule")
		check(Expedition.state.get("field_contacts", []).any(func(c): return c.id == person and int(c.stage) >= 6), person + " grants scheduled reinforcement right")
		check(not Expedition.item_problem(Expedition.state, {"kind": "unit", "id": uid}).is_empty(), "shop/reward rejects cross-game RA3 unit " + uid)

func test_same_game_rescue_grants_build_rights() -> void:
	var person := "edith"
	var uid := "SNIPE"
	var seed_val := Contacts.PEOPLE.keys().find(person) - 1
	check(Expedition.start("苏俄", "", seed_val) and Expedition.choose(0), "start RA2 Soviet for same-game contact edith")
	var next: Dictionary = Expedition.state.duplicate(true)
	Expedition.ready(next)
	next.routes[0].map = "exp_plain"
	check(Expedition.commit(next) and Expedition.launch(0), "launch rescue stage for edith")
	if not instantiate_battle(): return
	var field = screen.expedition_runtime.field_ops
	var objs: Array = field.data.objectives.filter(func(o): return o.kind == "contact" and o.person.id == person)
	check(objs.size() == 1, "selected same-game RA2 contact edith")
	if not objs.is_empty():
		check(field.summary().contains("增援权 + 建造权"), "side mission summary states same-game build+reinforce")
		battle.spawn_unit("E2", "ally", objs[0].position)
		field.tick(20)
		check(Expedition.settle(battle, true), "settle victory for same-game edith")
	await finish()
	check(uid in Expedition.state.get("training_permits", []) and uid in Expedition.state.licenses, "same-game RA2 rescue still grants build rights for " + uid)
	check(Expedition.state.get("field_contacts", []).any(func(c): return c.id == person), "same-game RA2 rescue also grants reinforcement rights")

func test_ra3_soviet_ally_deployment_and_production(map_id: String, person_id: String) -> void:
	var profile: Dictionary = Contacts.PEOPLE[person_id]
	check(Expedition.start("美国", "", 910) and Expedition.choose(0), "start expedition for " + person_id + " on " + map_id)
	var next: Dictionary = Expedition.state.duplicate(true)
	next.stage = 8
	Expedition.ready(next)
	next.routes[0].map = map_id
	next.routes[0].enemy_count = 1
	next.routes[0].support_contacts = [{"id": person_id, "name": profile.name, "country": profile.country, "bio": profile.bio, "promise": profile.promise, "stage": 8}]
	check(Expedition.commit(next) and Expedition.launch(0), "launch stage 8 with RA3 Soviet ally " + person_id + " on " + map_id)
	if not instantiate_battle(): return
	var ally_ra3_sides: Array = []
	for side in battle.house_controllers:
		if BattleRequest.friendly("ally", side) and battle.roster_faction(side) == "ra3_soviet":
			ally_ra3_sides.append(side)
	check(ally_ra3_sides.size() == 1, person_id + " deploys a real friendly RA3 Soviet AI house on " + map_id)
	if not ally_ra3_sides.is_empty():
		var rside: String = ally_ra3_sides[0]
		check(battle.buildings.any(func(b): return b.side == rside and b.building_id == "R3S_YARD"), person_id + " has R3S_YARD on " + map_id)
		check(Rules.block_reason("R3S_HAMMER", rside).is_empty(), "Rules.block_reason allows friendly RA3 AI to train R3S units")
		check(not Rules.block_reason("R3S_HAMMER", "ally").is_empty(), "Rules.block_reason still blocks RA2 player from training R3S units")
		var opened: Array = battle.units.filter(func(u): return battle.actor_alive(u) and u.side == rside and u.unit_id in profile.opening_squad)
		check(opened.size() >= 2, person_id + " opening squad deployed on " + map_id, {"count": opened.size()})
		var ai = battle.house_controllers[rside]
		check(battle.ai_decisions(rside).get("preferred_recruit") == profile.unit, person_id + " sets preferred_recruit=" + profile.unit)
		var barrack = null
		for b in battle.buildings:
			if battle.actor_alive(b) and b.side == rside and b.building_id == "R3S_BARR":
				barrack = b
				break
		if barrack == null:
			barrack = battle._place_building("R3S_BARR", rside, ai.base_center + Vector2(180, 0), true)
		if barrack != null:
			barrack._process(10.0)
			check(barrack.can_queue("R3S_CONS"), person_id + " R3S_BARR can_queue R3S_CONS: " + barrack.queue_block_reason("R3S_CONS"))
			var before_cnt: int = battle.units.filter(func(u): return battle.actor_alive(u) and u.side == rside and u.unit_id == "R3S_CONS").size()
			check(barrack.enqueue("R3S_CONS"), person_id + " R3S_BARR enqueues R3S_CONS")
			barrack._tick_unit_queue(1000.0, "R3S_CONS")
			var after_cnt: int = battle.units.filter(func(u): return battle.actor_alive(u) and u.side == rside and u.unit_id == "R3S_CONS").size()
			check(after_cnt == before_cnt + 1, person_id + " R3S_BARR actually produces R3S_CONS")
		var ops = screen.expedition_runtime.field_ops
		var bases: Array = ops.support_bases()
		check(bases.size() == 1 and bases[0].contact_id == person_id and bases[0].title.contains(profile.base), person_id + " has named support base marker")
		check(Expedition.checkpoint(battle), "checkpoint succeeds with RA3 Soviet ally " + person_id + " on " + map_id)
	await finish()
	check(Expedition.load_run() and Expedition.prepare_battle() and instantiate_battle(), "restore checkpoint with RA3 Soviet ally " + person_id + " on " + map_id)
	check(battle.buildings.any(func(b): return b.building_id == "R3S_YARD" and BattleRequest.friendly("ally", b.side)), "restored checkpoint retains friendly R3S_YARD on " + map_id)
	await finish()

func test_ra3_soviet_keepsake_orders() -> void:
	for id in RA3_IDS:
		MetaProgress.contact_transcripts[id] = {"rescued": true, "keepsake": {"run": "ra3-seed", "stage": 1, "cycle": 1, "date": "2026-12-03"}}
	MetaProgress.save()
	check(Expedition.start("苏俄", "", 920) and Expedition.choose(0), "start run for RA3 keepsake orders")
	var next: Dictionary = Expedition.state.duplicate(true)
	next.stage = 6
	next.keepsakes = RA3_IDS.duplicate()
	Expedition.ready(next)
	next.routes[0].map = "exp_plain"
	check(Expedition.commit(next) and Expedition.launch(0), "launch battle with all 3 RA3 Soviet keepsakes")
	if not instantiate_battle(): return
	get_tree().paused = false
	var target_pos: Vector2 = battle.player_start() + Vector2(360, 0)
	var hurt_ally = battle.spawn_unit("HTNK", "ally", target_pos)
	hurt_ally.hp = hurt_ally.max_hp * 0.4
	var e1 = battle.spawn_unit("MTNK", "enemy", target_pos + Vector2(55, 0))
	var e1_hp: float = e1.hp
	var d_order = screen.expedition_runtime.keepsake_orders.dmitri
	d_order.state.erase("cooldown")
	check(d_order.fire_at(target_pos), "dmitri keepsake order fires")
	check(e1.hp < e1_hp and hurt_ally.hp > hurt_ally.max_hp * 0.4, "dmitri leech pulse damages enemy and heals ally")

	var e2 = battle.spawn_unit("MTNK", "enemy", target_pos + Vector2(70, 0))
	var e2_hp: float = e2.hp
	var s_order = screen.expedition_runtime.keepsake_orders.svetlana
	s_order.state.erase("cooldown")
	check(s_order.fire_at(target_pos), "svetlana keepsake order fires")
	s_order.advance(1.5)
	check(e2.hp < e2_hp, "svetlana twinblade salvo damages enemy")

	var e3 = battle.spawn_unit("MTNK", "enemy", target_pos + Vector2(85, 0))
	var e3_hp: float = e3.hp
	var f_order = screen.expedition_runtime.keepsake_orders.fyodor
	f_order.state.erase("cooldown")
	check(f_order.fire_at(target_pos), "fyodor keepsake order fires")
	check(e3.hp < e3_hp and e3._stun_timer > 0.0, "fyodor tesla overload damages and stuns enemy vehicle")
	await finish()

func test_ra2_only_entry_and_ra3_map_pool() -> void:
	check(not Expedition.start("苏联 (RA3)", "", 1), "expedition player start stays RA2-only (rejects RA3 Soviet)")
	check(Campaign.MAPS_3D.size() == 39, "all 39 land-connected RA3 3D maps registered in Campaign.MAPS_3D", {"size": Campaign.MAPS_3D.size()})
	for map_id in Campaign.MAPS_3D:
		check(Campaign.TERRAIN.has(map_id) and Campaign.STARTS.has(map_id), "RA3 map has terrain & starts: " + map_id)
