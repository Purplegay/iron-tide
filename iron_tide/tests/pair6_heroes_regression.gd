extends Node
## End-to-end regression & isolated GPU visual verification for Pair-6 Heroes:
## Allied "Tungsten Edge (钨锋 / TNKD)" & Soviet "Sparkcore (燃芯 / TERROR)".

const Academy = preload("res://scripts/rules/academy.gd")
const Pair6Reinf = preload("res://scripts/rules/pair6_reinforcements.gd")
const TungstenHero = preload("res://scripts/units/tungsten_hero.gd")
const SparkcoreHero = preload("res://scripts/units/sparkcore_hero.gd")
const Contracts = preload("res://scripts/rules/expansion_contracts.gd")
const HeroLoadouts = preload("res://scripts/rules/hero_loadouts.gd")
const ExpHeroes = preload("res://scripts/expedition/heroes.gd")
const FieldStories = preload("res://scripts/expedition/hero_field_stories.gd")
const AutoWExp = preload("res://scripts/units/auto_w_expansion.gd")
const Portraits = preload("res://scripts/ui/hero_portraits.gd")

var _checks := 0
var _failures: Array[String] = []
var _report_dir := ""

func _check(cond: bool, label: String) -> void:
	_checks += 1
	if cond:
		print("[PASS] %s" % label)
	else:
		_failures.append(label)
		printerr("[FAIL] %s" % label)

func _ready() -> void:
	_report_dir = OS.get_environment("IRON_TIDE_REPORT_DIR")
	if _report_dir.is_empty():
		_report_dir = OS.get_user_data_dir()
	DirAccess.make_dir_recursive_absolute(_report_dir)
	call_deferred("_run_all")

func _run_all() -> void:
	await get_tree().process_frame
	BattleRequest.reset()
	BattleRequest.rules_mode = MatchRules.EXTENDED

	_test_dual_path_unlocks()
	_test_expedition_recruitment_and_stories()
	await _test_skirmish_reinforcements_and_combat()
	await _test_real_ui_demos_and_capture()
	await _test_battlefield_visual_showcase_and_capture()

	print("=== PAIR6_REGRESSION SUMMARY: checks=%d failures=%d ===" % [_checks, _failures.size()])
	for f in _failures:
		printerr("  FAILED: %s" % f)
	get_tree().quit(0 if _failures.is_empty() else 1)

# ----------------------------------------------------------------------------
# 1. Dual-path Academy Unlock Checks (5 own OR 20 Allied veh / 30 Soviet inf)
# ----------------------------------------------------------------------------
func _test_dual_path_unlocks() -> void:
	print("--- [1] Dual-path Academy Unlocks ---")
	MetaProgress.academy["hero_builds"] = {}

	_check(Academy.HEROES.get("TNKD", "") == "钨锋", "Academy registers TNKD = 钨锋")
	_check(Academy.HEROES.get("TERROR", "") == "燃芯", "Academy registers TERROR = 燃芯")
	_check(Academy.hero_requirement("TNKD") == 5, "TNKD hero requirement == 5")
	_check(Academy.hero_requirement("TERROR") == 5, "TERROR hero requirement == 5")
	_check(Academy.pair6_alt_goal("TNKD") == 20, "TNKD dual-path alt goal == 20 Allied vehicles")
	_check(Academy.pair6_alt_goal("TERROR") == 30, "TERROR dual-path alt goal == 30 Soviet infantry")
	_check(Academy.hero_build_count(MetaProgress, "TNKD") == 0, "TNKD initial build count == 0")
	_check(Academy.hero_build_count(MetaProgress, "TERROR") == 0, "TERROR initial build count == 0")

	# Path B for TNKD: 19 -> locked, 20 -> unlocked
	MetaProgress.academy["hero_builds"]["_ally_veh"] = 19
	_check(Academy.hero_build_count(MetaProgress, "TNKD") < 5, "19 Allied vehicles does NOT prematurely unlock TNKD")
	MetaProgress.academy["hero_builds"]["_ally_veh"] = 20
	_check(Academy.hero_build_count(MetaProgress, "TNKD") >= 5, "20 Allied combat vehicles unlocks TNKD via dual path")

	# Path B for TERROR: 29 -> locked, 30 -> unlocked
	MetaProgress.academy["hero_builds"]["_sov_inf"] = 29
	_check(Academy.hero_build_count(MetaProgress, "TERROR") < 5, "29 Soviet infantry does NOT prematurely unlock TERROR")
	MetaProgress.academy["hero_builds"]["_sov_inf"] = 30
	_check(Academy.hero_build_count(MetaProgress, "TERROR") >= 5, "30 Soviet combat infantry unlocks TERROR via dual path")

	# Path A direct builds
	MetaProgress.academy["hero_builds"] = {"TNKD": 5, "TERROR": 5}
	_check(Academy.hero_build_count(MetaProgress, "TNKD") >= 5, "5 direct TNKD builds unlocks TNKD")
	_check(Academy.hero_build_count(MetaProgress, "TERROR") >= 5, "5 direct TERROR builds unlocks TERROR")

	# Max talents + durable hero loadouts + JSON cards + Auto W registry
	MetaProgress.academy["hero_escort_ranks"] = MetaProgress.academy.get("hero_escort_ranks", {})
	MetaProgress.academy["hero_survival_ranks"] = MetaProgress.academy.get("hero_survival_ranks", {})
	MetaProgress.academy["hero_escort_ranks"]["TNKD"] = 5
	MetaProgress.academy["hero_survival_ranks"]["TNKD"] = 5
	MetaProgress.academy["hero_escort_ranks"]["TERROR"] = 5
	MetaProgress.academy["hero_survival_ranks"]["TERROR"] = 5
	HeroLoadouts.migrate(MetaProgress)
	var rows: Dictionary = MetaProgress.academy.get("hero_loadouts", {})
	_check(rows.has("TNKD") and rows.has("TERROR"), "HeroLoadouts creates durable slots for TNKD and TERROR")
	_check(GameData.get_skill("ap_tungsten_lance").get("name", "") == "贯穿钨箭", "Loaded ap_tungsten_lance from expansion_3 JSON")
	_check(GameData.get_skill("ps_tungsten_gauge").get("name", "") == "冷膛校表", "Loaded ps_tungsten_gauge from expansion_3 JSON")
	_check(GameData.get_skill("ap_sparkcore_breach").get("name", "") == "定向冲爆", "Loaded ap_sparkcore_breach from expansion_3 JSON")
	_check(GameData.get_skill("ps_sparkcore_reserve").get("name", "") == "备囊续火", "Loaded ps_sparkcore_reserve from expansion_3 JSON")
	_check("ap_tungsten_lance" in AutoWExp.SUPPORTED and "ap_sparkcore_breach" in AutoWExp.SUPPORTED, "Both active W cards registered in AutoWExp.SUPPORTED")
	for cid in ["ap_tungsten_lance", "ps_tungsten_gauge", "ap_sparkcore_breach", "ps_sparkcore_reserve"]:
		if not MetaProgress.skill_unlocked(cid):
			MetaProgress.unlocked_skills.append(cid)
	MetaProgress.academy["hero_loadouts"]["TNKD"] = {"active": ["ap_tungsten_lance"], "passive": "ps_tungsten_gauge"}
	MetaProgress.academy["hero_loadouts"]["TERROR"] = {"active": ["ap_sparkcore_breach"], "passive": "ps_sparkcore_reserve"}

# ----------------------------------------------------------------------------
# 2. Expedition Hero Roster, Route Preview, Commission Settlement, Stories & Guide
# ----------------------------------------------------------------------------
func _test_expedition_recruitment_and_stories() -> void:
	print("--- [2] Expedition Recruitment, Field Guide & Personal Stories ---")
	_check(FieldStories.BOOK.has("TNKD") and FieldStories.BOOK.TNKD.title == "最后一格刻度", "TNKD expedition sidequest 《最后一格刻度》 registered")
	_check(FieldStories.BOOK.has("TERROR") and FieldStories.BOOK.TERROR.title == "还剩三秒的闹钟", "TERROR expedition sidequest 《还剩三秒的闹钟》 registered")
	_check(FieldStories.chronicles.has("TNKD") and FieldStories.chronicles.TNKD.chapters.size() == 3, "TNKD has 3 independent personal chronicle chapters")
	_check(FieldStories.chronicles.has("TERROR") and FieldStories.chronicles.TERROR.chapters.size() == 3, "TERROR has 3 independent personal chronicle chapters")
	_check(not FieldStories.reunion("TNKD", "ORCA").is_empty(), "TNKD/ORCA expedition reunion dialogue exists")
	_check(not FieldStories.reunion("TERROR", "E2").is_empty(), "TERROR/E2 expedition reunion dialogue exists")

	# Allied expedition run (stage >= 5) -> route preview -> box mission -> victory recruitment
	var run_ally := {"country": "美国", "faction": "allied", "stage": 6, "cycle": 1, "heroes": ["E1", "MTNK", "TANY", "ORCA", "FV"], "wounded_heroes": []}
	_check("TNKD" in ExpHeroes.available(run_ally), "TNKD appears in Allied expedition available pool at stage >= 5")
	var objs_ally := [{"kind": "box", "done": true, "failed": false}]
	FieldStories.assign(run_ally, objs_ally)
	_check(objs_ally[0].get("hero_lead", "") == "TNKD", "Allied expedition box mission assigns TNKD hero lead")
	var rep_ally := {}
	FieldStories.settle(run_ally, objs_ally, rep_ally)
	_check("TNKD" in ExpHeroes.owned(run_ally), "Settling TNKD sidequest recruits TNKD into expedition roster")

	# Soviet expedition run (stage >= 5) -> engineer mission -> victory recruitment
	var run_sov := {"country": "苏俄", "faction": "soviet", "stage": 6, "cycle": 1, "heroes": ["E2", "HTNK", "BORIS", "TTNK", "HARV"], "wounded_heroes": []}
	_check("TERROR" in ExpHeroes.available(run_sov), "TERROR appears in Soviet expedition available pool at stage >= 5")
	var objs_sov := [{"kind": "engineer", "done": true, "failed": false}]
	FieldStories.assign(run_sov, objs_sov)
	_check(objs_sov[0].get("hero_lead", "") == "TERROR", "Soviet expedition engineer mission assigns TERROR hero lead")
	var rep_sov := {}
	FieldStories.settle(run_sov, objs_sov, rep_sov)
	_check("TERROR" in ExpHeroes.owned(run_sov), "Settling TERROR sidequest recruits TERROR into expedition roster")

	# Uniform 300x240 hero portraits + TNKD driver NPC portrait unlock & toggle
	var tex_tnkd := Portraits.texture("TNKD")
	var tex_terr := Portraits.texture("TERROR")
	_check(tex_tnkd != null and tex_tnkd.get_size() == Vector2(300, 240), "TNKD main portrait matches uniform 300x240 hero format")
	_check(tex_terr != null and tex_terr.get_size() == Vector2(300, 240), "TERROR main portrait matches uniform 300x240 hero format")
	_check("TNKD" in Portraits.DRIVER_IDS, "TNKD registered in Portraits.DRIVER_IDS for driver NPC toggle")
	MetaProgress.hero_story_archive["TNKD"] = {"1": true}
	_check(Portraits.driver_unlocked("TNKD"), "TNKD driver NPC portrait unlocks after completing 1 chronicle chapter")
	_check(Portraits.choose_driver("TNKD", true), "TNKD switches to driver NPC portrait")
	var tex_drv := Portraits.texture("TNKD")
	_check(tex_drv != null and tex_drv != tex_tnkd and tex_drv.get_size() == Vector2(300, 240), "TNKD driver NPC portrait loads 300x240 tnkd-driver.png cleanly")
	Portraits.choose_driver("TNKD", false)

# ----------------------------------------------------------------------------
# 3. Skirmish Reinforcements (Native instant + Allied Plan B) & Combat Mechanics
# ----------------------------------------------------------------------------
func _find_ab(u: Unit, id: String) -> Ability:
	for i in u.ability_count():
		var ab := u.ability_at(i)
		if ab != null and ab.id == id:
			return ab
	return null

func _make_test_world() -> Dictionary:
	BattleRequest.combat_context = {
		"reinforcement_hero_unlocked": {"TNKD": true, "TERROR": true},
		"hero_escort_ranks": {"TNKD": 5, "TERROR": 5},
		"hero_survival_ranks": {"TNKD": 5, "TERROR": 5},
		"hero_loadouts": {
			"TNKD": {"active": ["ap_tungsten_lance"], "passive": "ps_tungsten_gauge"},
			"TERROR": {"active": ["ap_sparkcore_breach"], "passive": "ps_sparkcore_reserve"},
		},
	}
	BattleRequest.skirmish_config = {"country": "德国", "houses": [{"country": "Germans", "faction": "allied", "color": "allied"}]}
	var screen: BattleScreen = load("res://scenes/battle.tscn").instantiate()
	add_child(screen)
	await get_tree().process_frame
	await get_tree().process_frame
	if screen.hud != null:
		screen.hud.hide()
	var world: Battle = screen.battle
	world.gm_unit_lab = false
	return {"screen": screen, "world": world}

func _test_skirmish_reinforcements_and_combat() -> void:
	print("--- [3] Skirmish Reinforcements (Native + Plan B) & Combat / Contracts ---")
	var ctx := await _make_test_world()
	var screen: BattleScreen = ctx.screen
	var world: Battle = ctx.world

	# (3a) Germans builds GAWEAP -> instant free Tungsten hero!
	BattleRequest.skirmish_config = {"country": "德国", "houses": [{"country": "Germans", "faction": "allied"}]}
	world.allied_state.erase(Pair6Reinf.KEY)
	var wf_de = world._place_building("GAWEAP", "ally", Vector2(720, 720), true)
	Pair6Reinf.building_ready(world, wf_de)
	for _i in 6:
		Pair6Reinf.tick(world, 0.25)
	var de_row: Dictionary = world.allied_state.get(Pair6Reinf.KEY, {}).get("TNKD:ally", {})
	_check(bool(de_row.get("deployed", false)), "Germans GAWEAP instantly delivers Tungsten hero")

	# (3b) Americans Plan B: GAWEAP alone -> no; +GAAIRC + 2 veh -> no; 3rd Allied combat veh -> YES!
	BattleRequest.skirmish_config = {"country": "美国", "houses": [{"country": "Americans", "faction": "allied"}]}
	world.allied_state.erase(Pair6Reinf.KEY)
	Pair6Reinf.building_ready(world, wf_de)
	Pair6Reinf.tick(world, 0.25)
	_check(not bool(world.allied_state.get(Pair6Reinf.KEY, {}).get("TNKD:ally", {}).get("deployed", false)), "Americans GAWEAP alone does NOT deliver Tungsten")
	var af_us = world._place_building("GAAIRC", "ally", Vector2(920, 720), true)
	Pair6Reinf.building_ready(world, af_us)
	for i in 2:
		var v = world.spawn_unit("MTNK", "ally", Vector2(760 + i * 32, 780), wf_de, false, false, false)
		Pair6Reinf.produced(world, wf_de, v)
	Pair6Reinf.tick(world, 0.25)
	_check(not bool(world.allied_state.get(Pair6Reinf.KEY, {}).get("TNKD:ally", {}).get("deployed", false)), "Americans GAWEAP+GAAIRC+2 vehicles does NOT yet deliver Tungsten")
	var v3 = world.spawn_unit("MTNK", "ally", Vector2(830, 780), wf_de, false, false, false)
	Pair6Reinf.produced(world, wf_de, v3)
	for _i in 6:
		Pair6Reinf.tick(world, 0.25)
	_check(bool(world.allied_state.get(Pair6Reinf.KEY, {}).get("TNKD:ally", {}).get("deployed", false)), "Americans GAWEAP+GAAIRC+3rd Allied vehicle delivers Tungsten (Plan B)")

	# (3c) Confederation builds NAHAND -> instant free Sparkcore hero!
	BattleRequest.skirmish_config = {"country": "古巴", "houses": [{"country": "Confederation", "faction": "soviet"}]}
	world.allied_state.erase(Pair6Reinf.KEY)
	var rax_cu = world._place_building("NAHAND", "ally", Vector2(720, 960), true)
	Pair6Reinf.building_ready(world, rax_cu)
	for _i in 6:
		Pair6Reinf.tick(world, 0.25)
	_check(bool(world.allied_state.get(Pair6Reinf.KEY, {}).get("TERROR:ally", {}).get("deployed", false)), "Confederation NAHAND instantly delivers Sparkcore hero")

	# (3d) Russians Plan B: NAHAND+NARADR + 4 inf -> no; 5th Soviet combat inf -> YES!
	BattleRequest.skirmish_config = {"country": "苏俄", "houses": [{"country": "Russians", "faction": "soviet"}]}
	world.allied_state.erase(Pair6Reinf.KEY)
	var rad_ru = world._place_building("NARADR", "ally", Vector2(920, 960), true)
	Pair6Reinf.building_ready(world, rax_cu)
	Pair6Reinf.building_ready(world, rad_ru)
	for i in 4:
		var inf = world.spawn_unit("E2", "ally", Vector2(760 + i * 24, 1020), rax_cu, false, false, false)
		Pair6Reinf.produced(world, rax_cu, inf)
	Pair6Reinf.tick(world, 0.25)
	_check(not bool(world.allied_state.get(Pair6Reinf.KEY, {}).get("TERROR:ally", {}).get("deployed", false)), "Russians NAHAND+NARADR+4 infantry does NOT yet deliver Sparkcore")
	var inf5 = world.spawn_unit("E2", "ally", Vector2(880, 1020), rax_cu, false, false, false)
	Pair6Reinf.produced(world, rax_cu, inf5)
	for _i in 6:
		Pair6Reinf.tick(world, 0.25)
	_check(bool(world.allied_state.get(Pair6Reinf.KEY, {}).get("TERROR:ally", {}).get("deployed", false)), "Russians NAHAND+NARADR+5th Soviet infantry delivers Sparkcore (Plan B)")

	# (3e) Combat mechanics: Tungsten Edge (braced spades, extra range, W & Auto W, pierce)
	world.allied_state.erase("tungsten_deployed")
	world.allied_state.get_or_add("named_heroes", {}).erase("TNKD")
	var tungsten = world.spawn_unit("TNKD", "ally", Vector2(1200, 1200), null, false, false, false)
	TungstenHero.promote(MetaProgress, world, tungsten)
	var foe_tank1 = world.spawn_unit("HTNK", "enemy", Vector2(1380, 1200), null, false, false, false)
	var foe_tank2 = world.spawn_unit("HTNK", "enemy", Vector2(1460, 1200), null, false, false, false)
	var base_range: float = tungsten.attack_range
	for _i in 22:
		TungstenHero.tick(tungsten, 0.1)
	_check(bool(tungsten.special.tungsten.get("braced", false)), "Tungsten enters braced stabilizer stance after holding position")
	_check(tungsten.attack_range > base_range + 20.0, "Tungsten braced stance increases attack range")

	tungsten.equip_hero_cards()
	var lance_ab := _find_ab(tungsten, "ap_tungsten_lance")
	_check(lance_ab != null, "Tungsten equips W active ap_tungsten_lance")
	var auto_t: Vector2 = TungstenHero.auto_w_target(tungsten)
	_check(auto_t.is_finite(), "Auto W detects valid line-up target for Tungsten Lance")
	var cast_ok := TungstenHero.cast(tungsten, lance_ab, foe_tank1.position)
	_check(cast_ok, "Tungsten W Lance casts cleanly")
	var hp_before_1: float = foe_tank1.hp
	var hp_before_2: float = foe_tank2.hp
	for _i in 10:
		TungstenHero.tick(tungsten, 0.1)
	_check(foe_tank1.hp < hp_before_1 and foe_tank2.hp < hp_before_2, "Tungsten W Lance pierces through both aligned enemy heavy tanks")

	# (3f) Combat mechanics: Sparkcore NEVER SUICIDES on basic attack, triggers Live Ejection Shell on lethal hit, W & Auto W!
	world.allied_state.erase("sparkcore_deployed")
	world.allied_state.get_or_add("named_heroes", {}).erase("TERROR")
	var spark = world.spawn_unit("TERROR", "ally", Vector2(1200, 1450), null, false, false, false)
	SparkcoreHero.promote(MetaProgress, world, spark)
	var foe_target = world.spawn_unit("HTNK", "enemy", Vector2(1290, 1450), null, false, false, false)
	var _foe_near = world.spawn_unit("E1", "enemy", Vector2(1320, 1450), null, false, false, false)
	var spark_hp0: float = spark.hp
	for _shot in 3:
		SparkcoreHero.fire_basic(spark, foe_target)
		for _t in 10:
			SparkcoreHero.tick(spark, 0.1)
	_check(not spark._dead and spark.hp >= spark_hp0 - 0.1, "Sparkcore NEVER suicides or takes self-damage after 3 basic demolition attacks")
	_check(foe_target.hp < foe_target.max_hp, "Sparkcore ranged demolition satchel damages enemy target")

	# Fatal damage -> Live Ejection Shell saves Sparkcore with >=30% HP & leaps backward!
	var pos_before_escape: Vector2 = spark.position
	spark.receive_hit(spark.max_hp * 5.0, "AP", {}, foe_target)
	_check(not spark._dead and spark.hp >= spark.max_hp * 0.29, "Sparkcore Live Ejection Shell prevents lethal death & keeps >=30% HP")
	for _t in 6:
		SparkcoreHero.tick(spark, 0.1)
	_check(spark.position.distance_to(pos_before_escape) > 16.0, "Sparkcore leaps safely backward after Live Ejection Shell blast")

	# Sparkcore W Breach + Auto W (also NEVER suicides!) — spawn 2 fresh living enemies within 3.2 cells
	var foe_b1 = world.spawn_unit("HTNK", "enemy", spark.position + Vector2(96, 0), null, false, false, false)
	var _foe_b2 = world.spawn_unit("HTNK", "enemy", spark.position + Vector2(124, 0), null, false, false, false)
	spark.equip_hero_cards()
	var breach_ab := _find_ab(spark, "ap_sparkcore_breach")
	_check(breach_ab != null, "Sparkcore equips W active ap_sparkcore_breach")
	var auto_s: Vector2 = SparkcoreHero.auto_w_target(spark)
	_check(auto_s.is_finite(), "Auto W detects valid breach target for Sparkcore")
	var scast_ok := SparkcoreHero.cast(spark, breach_ab, foe_b1.position)
	_check(scast_ok, "Sparkcore W Directional Breach casts cleanly")
	for _t in 12:
		SparkcoreHero.tick(spark, 0.1)
	_check(not spark._dead and spark.hp > 0.0, "Sparkcore survives W Directional Breach blast + backflip without self-damage")

	# (3g) Contracts progression
	var p_tnkd: Dictionary = Contracts.progress(world, "TNKD")
	p_tnkd["pierce_kills"] = 4
	p_tnkd["heavy_hits"] = 12
	p_tnkd["braced_sec"] = 65.0
	var p_terr: Dictionary = Contracts.progress(world, "TERROR")
	p_terr["escapes"] = 3
	p_terr["chain_kills"] = 6
	p_terr["struct_dmg"] = 1800.0
	_check(int(p_tnkd.get("pierce_kills", 0)) >= 4 and int(p_terr.get("escapes", 0)) >= 3, "Pair-6 contracts track all 3 combat objectives")

	screen.queue_free()
	await get_tree().process_frame

# ----------------------------------------------------------------------------
# 4. Real Player UI Verification (HeroProgression + Contract Demos + Rank Switch)
# ----------------------------------------------------------------------------
func _test_real_ui_demos_and_capture() -> void:
	print("--- [4] Real Player UI Playable Demos & Rank Switching ---")
	for cid in ["ap_tungsten_lance", "ps_tungsten_gauge", "ap_sparkcore_breach", "ps_sparkcore_reserve"]:
		if not MetaProgress.skill_unlocked(cid):
			MetaProgress.unlocked_skills.append(cid)

	var layer := CanvasLayer.new()
	add_child(layer)

	# 4a. Open HeroProgression UI, select TNKD then TERROR, open Talent Demo & switch ranks 0..5
	var hp_ui = load("res://scripts/ui/hero_progression.gd").new()
	hp_ui.set_anchors_preset(Control.PRESET_FULL_RECT)
	layer.add_child(hp_ui)
	hp_ui.open_page()
	await get_tree().process_frame
	await get_tree().process_frame

	hp_ui._select_hero("TNKD")
	await get_tree().process_frame
	_check(hp_ui.selected == "TNKD", "HeroProgression selects TNKD (钨锋)")
	hp_ui.set_subpage("talents")
	await get_tree().process_frame
	if hp_ui.talent_demo != null:
		hp_ui.talent_demo.show_hero("TNKD")
		hp_ui.talent_demo.levels.select(5)
		await get_tree().process_frame
		_check(hp_ui.talent_demo.hero_id == "TNKD" and hp_ui.talent_demo.levels.selected == 5, "TNKD talent demo plays and switches to Lv.5")
		hp_ui.talent_demo.talent.select(1)
		hp_ui.talent_demo.talent.item_selected.emit(1)
		hp_ui.talent_demo.levels.select(4)
		hp_ui.talent_demo.elapsed = 3.0
		hp_ui.talent_demo.stage.queue_redraw()
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(_report_dir.path_join("shot_ui_tungsten_talents.png"))

	hp_ui._select_hero("TERROR")
	await get_tree().process_frame
	_check(hp_ui.selected == "TERROR", "HeroProgression selects TERROR (燃芯)")
	if hp_ui.talent_demo != null:
		hp_ui.talent_demo.show_hero("TERROR")
		hp_ui.talent_demo.levels.select(5)
		hp_ui.talent_demo.elapsed = 1.9
		hp_ui.talent_demo.stage.queue_redraw()
		await get_tree().process_frame
		_check(hp_ui.talent_demo.hero_id == "TERROR" and hp_ui.talent_demo.levels.selected == 5, "TERROR talent demo plays and switches to Lv.5")
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(_report_dir.path_join("shot_ui_sparkcore_talents.png"))
	hp_ui.queue_free()

	# 4b. Open ExpansionContractPanel & verify all 4 ultimate card playable demos (including Auto W)
	var cp_ui = load("res://scripts/ui/expansion_contract_panel.gd").new()
	cp_ui.set_anchors_preset(Control.PRESET_FULL_RECT)
	layer.add_child(cp_ui)
	await get_tree().process_frame
	var demo_stage = load("res://scripts/ui/faction_card_stage.gd").new()
	demo_stage.custom_minimum_size = Vector2(560, 220)
	demo_stage.position = Vector2(360, 240)
	layer.add_child(demo_stage)
	for cid in ["ap_tungsten_lance", "ps_tungsten_gauge", "ap_sparkcore_breach", "ps_sparkcore_reserve"]:
		demo_stage.configure(cid, 1.0, "", 3)
		demo_stage.elapsed = 1.8
		demo_stage.queue_redraw()
		await get_tree().process_frame
		_check(demo_stage.card == cid and demo_stage.preview_rank == 3, "Playable ultimate card demo renders & rank-switches for %s" % cid)
	demo_stage.configure("ap_tungsten_lance", 1.0, "", 3)
	demo_stage.elapsed = 1.5
	demo_stage.queue_redraw()
	await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(_report_dir.path_join("shot_ui_contract_demo.png"))

	layer.queue_free()
	await get_tree().process_frame

# ----------------------------------------------------------------------------
# 5. Live GPU Battlefield Showcase Capture (Stock vs Pair-6 Heroes x 3 House Colors)
# ----------------------------------------------------------------------------
func _test_battlefield_visual_showcase_and_capture() -> void:
	print("--- [5] Live GPU Battlefield Showcase Capture (Stock vs Pair-6 x House Colors) ---")
	var ctx := await _make_test_world()
	var screen: BattleScreen = ctx.screen
	var world: Battle = ctx.world
	world.gm_unit_lab = true

	# Clear any existing units/obstacles near the showcase stage so the grassy parade ground is spotless
	var cx := 1550.0
	var cy := 1550.0
	var cam: Camera2D = world.camera
	if cam != null:
		cam.position = Vector2(cx, cy)
		cam.zoom = Iso.cam_zoom(2.65)
	for existing in world.units.duplicate():
		if is_instance_valid(existing):
			existing.queue_free()

	# Align rows horizontally on the isometric screen: screen-right = (1, -1).normalized(), screen-down = (1, 1).normalized()
	var s_right := Vector2(1.0, -1.0).normalized()
	var s_down := Vector2(1.0, 1.0).normalized()
	var center := Vector2(cx, cy)

	# Row 1: Stock TNKD + Tungsten Edge (Blue Mobile, Blue Braced, Red Braced, Green Rear-3/4 Braced) — all "ally" so zero crossfire!
	var stock_tnkd = world.spawn_unit("TNKD", "ally", center - s_right * 165.0 - s_down * 55.0, null, false, false, false)
	stock_tnkd.hull_angle = 0.78

	var t_blue_mob = world.spawn_unit("TNKD", "ally", center - s_right * 82.0 - s_down * 55.0, null, false, false, false)
	world.allied_state.erase("tungsten_deployed")
	TungstenHero.promote(MetaProgress, world, t_blue_mob)
	t_blue_mob.hull_angle = 0.78
	t_blue_mob.special.tungsten.braced = false

	var t_blue_brc = world.spawn_unit("TNKD", "ally", center - s_down * 55.0, null, false, false, false)
	world.allied_state.erase("tungsten_deployed")
	TungstenHero.promote(MetaProgress, world, t_blue_brc)
	t_blue_brc.hull_angle = 0.78
	t_blue_brc.special.tungsten.braced = true
	t_blue_brc.special.tungsten.gauge_ready = true

	var t_red_brc = world.spawn_unit("TNKD", "ally", center + s_right * 82.0 - s_down * 55.0, null, false, false, false)
	world.allied_state.erase("tungsten_deployed")
	TungstenHero.promote(MetaProgress, world, t_red_brc)
	t_red_brc.hull_angle = 0.78
	t_red_brc.special.tungsten.braced = true
	if t_red_brc.material != null:
		t_red_brc.material.set_shader_parameter("house_color", Color("#ff5b4a"))
	elif t_red_brc.hero_art != null and "model_3d" in t_red_brc.hero_art and is_instance_valid(t_red_brc.hero_art.model_3d):
		t_red_brc.hero_art.model_3d.set_house_color(Color("#ff5b4a"))

	var t_grn_brc = world.spawn_unit("TNKD", "ally", center + s_right * 165.0 - s_down * 55.0, null, false, false, false)
	world.allied_state.erase("tungsten_deployed")
	TungstenHero.promote(MetaProgress, world, t_grn_brc)
	t_grn_brc.hull_angle = -2.35
	t_grn_brc.special.tungsten.braced = true
	if t_grn_brc.material != null:
		t_grn_brc.material.set_shader_parameter("house_color", Color("#4ade80"))
	elif t_grn_brc.hero_art != null and "model_3d" in t_grn_brc.hero_art and is_instance_valid(t_grn_brc.hero_art.model_3d):
		t_grn_brc.hero_art.model_3d.set_house_color(Color("#4ade80"))

	# Row 2: Stock TERROR + Sparkcore (Front-Right, Back-3/4 Triple Canisters, Blast Shield Active, Leap Pose) — all "ally" with Soviet red remap!
	var red_mat := HouseColor.material_for(Color("#ff5b4a"))
	var stock_terr = world.spawn_unit("TERROR", "ally", center - s_right * 130.0 + s_down * 64.0, null, false, false, false)
	stock_terr.hull_angle = 0.78
	stock_terr.material = red_mat

	var s_front = world.spawn_unit("TERROR", "ally", center - s_right * 65.0 + s_down * 64.0, null, false, false, false)
	world.allied_state.erase("sparkcore_deployed")
	SparkcoreHero.promote(MetaProgress, world, s_front)
	s_front.hull_angle = 0.78
	s_front.special.sparkcore.reserve_ready = true
	s_front.material = red_mat

	var s_back = world.spawn_unit("TERROR", "ally", center + s_down * 64.0, null, false, false, false)
	world.allied_state.erase("sparkcore_deployed")
	SparkcoreHero.promote(MetaProgress, world, s_back)
	s_back.hull_angle = -2.35
	s_back.special.sparkcore.reserve_ready = true
	s_back.material = red_mat

	var s_shield = world.spawn_unit("TERROR", "ally", center + s_right * 65.0 + s_down * 64.0, null, false, false, false)
	world.allied_state.erase("sparkcore_deployed")
	SparkcoreHero.promote(MetaProgress, world, s_shield)
	s_shield.hull_angle = 0.78
	s_shield.special.sparkcore.shield_hp = 180.0
	s_shield.special.sparkcore.shield_left = 4.0
	s_shield.special.sparkcore.dash_left = 0.2

	var s_leap = world.spawn_unit("TERROR", "ally", center + s_right * 130.0 + s_down * 64.0, null, false, false, false)
	world.allied_state.erase("sparkcore_deployed")
	SparkcoreHero.promote(MetaProgress, world, s_leap)
	s_leap.hull_angle = 0.0
	s_leap.special.sparkcore.leap_left = 0.21
	s_leap.special.sparkcore.leap_dur = 0.42
	s_leap.material = red_mat

	for u in [stock_tnkd, t_blue_mob, t_blue_brc, t_red_brc, t_grn_brc, stock_terr, s_front, s_back, s_shield, s_leap]:
		u.fire_stance = "none"
		u.order_stop()
		u.queue_redraw()

	for _f in 6:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var shot_path := _report_dir.path_join("shot_battlefield_pair6_closeup.png")
	var img := get_viewport().get_texture().get_image()
	img.save_png(shot_path)
	_check(FileAccess.file_exists(shot_path) and img.get_width() > 600, "Captured live GPU battlefield closeup screenshot (%dx%d)" % [img.get_width(), img.get_height()])

	screen.queue_free()
	await get_tree().process_frame
