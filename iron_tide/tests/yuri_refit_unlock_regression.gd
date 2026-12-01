extends "res://tests/expedition_regression.gd"
const Auto = preload("res://scripts/rules/auto_skill_loadout.gd")
const Scope = preload("res://scripts/rules/skill_scope.gd")
const Insights = preload("res://scripts/expedition/insights.gd")

const EXPECTED_YURI_UNITS := [
	"INIT", "YENGINEER", "BRUTE", "VIRUS", "YURI", "YURIPR",
	"LTNK", "YTNK", "SMIN", "PCV", "MIND", "TELE", "CAOS", "DISK",
	"YHVR", "BSUB",
]

func _ready() -> void:
	output_dir = OS.get_environment("IRON_TIDE_REPORT_DIR")
	if not OS.get_user_data_dir().contains("CodexIronTideValidation"):
		get_tree().quit(2)
		return
	MetaProgress.reset_save()
	check_locked_state_and_gating()
	await check_non_yuri_expedition_stays_locked()
	await check_yuri_opponent_expedition_unlocks()
	await check_yuri_contact_rescue_unlocks()
	check_legacy_contact_migration()
	await check_unlocked_refit_ui_and_battle_effect()
	print("YURI_REFIT_UNLOCK checks=", checks.size(), " failed=", failed)
	if not output_dir.is_empty():
		var f := FileAccess.open(output_dir.path_join("yuri_refit_unlock.json"), FileAccess.WRITE)
		if f != null:
			f.store_string(JSON.stringify({"checks": checks, "failed": failed}, "  "))
	get_tree().quit(0 if failed == 0 else 1)

func check_locked_state_and_gating() -> void:
	MetaProgress.reset_save()
	MetaProgress.currency.credits = 50000.0
	MetaProgress.currency.cores = 5000.0
	MetaProgress.unlock_skill("ap_overdrive")
	MetaProgress.unlock_skill("ps_armor_plating")
	MetaProgress.unlock_skill("ap_focus_fire")
	MetaProgress.save()

	check(not MetaProgress.is_yuri_refit_unlocked(), "fresh profile keeps Yuri refit locked")
	check(Auto.refit_factions() == ["allied", "soviet"], "locked refit_factions excludes yuri", Auto.refit_factions())
	var locked_roster := Auto.roster()
	var leaked_yuri := locked_roster.filter(func(id): return str(GameData.get_entity(id).get("faction", "")) == "yuri")
	check(leaked_yuri.is_empty(), "locked roster excludes all Yuri units and defenses (including YAGGUN)", leaked_yuri)
	check(not MetaProgress.entity_refit_unlocked("LTNK") and not MetaProgress.entity_refit_unlocked("YAGGUN"), "entity_refit_unlocked rejects Yuri entities when locked")
	check(MetaProgress.entity_refit_unlocked("MTNK") and MetaProgress.entity_refit_unlocked("TESLA"), "entity_refit_unlocked allows Allied/Soviet entities")

	# Direct API gating.
	var credits_before := MetaProgress.balance("credits")
	check(not MetaProgress.can_buy_unit_upgrade("LTNK", "atk"), "cannot upgrade locked Yuri unit")
	check(not MetaProgress.buy_unit_upgrade("LTNK", "atk"), "buy_unit_upgrade rejects locked Yuri unit")
	check(is_equal_approx(MetaProgress.balance("credits"), credits_before), "rejected Yuri upgrade charges nothing")
	check(not MetaProgress.set_unit_skill("LTNK", "active", 0, "ap_overdrive"), "set_unit_skill rejects locked Yuri unit")
	check(not MetaProgress.set_unit_skill("YAGGUN", "active", 0, "ap_focus_fire"), "set_unit_skill rejects locked Yuri defense")
	check(not MetaProgress.auto_configure_unit_skills(["LTNK"]).ok, "auto_configure rejects locked Yuri unit")

	# UI locked state.
	var meta = load("res://scenes/meta.tscn").instantiate()
	meta.initial_page = "units"
	add_child(meta)
	meta.set_process(false)
	check(meta._faction_ids == ["", "allied", "soviet"], "locked UI faction filter only lists all/allied/soviet", meta._faction_ids)
	var lock_hint: Control = meta.yuri_lock_hint
	check(lock_hint != null and lock_hint.visible, "locked UI shows Yuri lock hint")
	check(not meta.refit_roster.has("LTNK") and not meta.refit_roster.has("YAGGUN"), "locked UI refit_roster excludes Yuri")
	meta.free()

func check_non_yuri_expedition_stays_locked() -> void:
	MetaProgress.reset_save()
	new_ready("美国", 1, "exp_plain")
	var run: Dictionary = Expedition.state.duplicate(true)
	run.routes[0].enemy = "苏俄"
	run.routes[0].enemy_count = 1
	Expedition.commit(run)
	check(Expedition.launch(0), "launch non-Yuri stage 1")
	if instantiate_battle():
		check(battle.roster_faction("enemy") == "soviet", "stage 1 enemy is Soviet")
		check(not MetaProgress.is_yuri_refit_unlocked(), "non-Yuri expedition battle does not unlock Yuri refit")
		await finish()

func check_yuri_opponent_expedition_unlocks() -> void:
	MetaProgress.reset_save()
	new_ready("美国", 3, "exp_plain")
	check(Expedition.state.routes[0].enemy == "尤里", "stage 3 route 0 opposes Yuri")
	check(Expedition.launch(0), "launch stage 3 vs Yuri")
	if instantiate_battle():
		check(battle.roster_faction("enemy") == "yuri", "stage 3 enemy is Yuri")
		check(MetaProgress.is_yuri_refit_unlocked(), "entering expedition battle against Yuri immediately unlocks Yuri refit")
		check(battle.allied_state.get("expedition_yuri_just_unlocked", false) == true, "battle state records first-time unlock")
		check(Expedition.settle(battle, true), "settle stage 3 victory")
		var reports: Array = Expedition.state.get("battle_reports", [])
		check(not reports.is_empty() and reports.back().get("yuri_refit_unlocked", false) == true, "battle report records Yuri refit unlock")
		check(Insights.review_text(reports.back()).contains("尤里阵营"), "report review text mentions Yuri refit unlock")
		await finish()
	# Persistence check across reload.
	MetaProgress.yuri_refit_unlocked = false
	MetaProgress.load_save()
	check(MetaProgress.is_yuri_refit_unlocked(), "Yuri refit unlock persists across MetaProgress.load_save()")

func check_yuri_contact_rescue_unlocks() -> void:
	MetaProgress.reset_save()
	new_ready("美国", 1, "exp_plain")
	var run: Dictionary = Expedition.state.duplicate(true)
	run.routes[0].enemy = "美国"
	run.routes[0].enemy_count = 1
	Expedition.commit(run)
	check(Expedition.launch(0), "launch stage 1 for Yuri contact rescue check")
	if instantiate_battle():
		check(not MetaProgress.is_yuri_refit_unlocked(), "still locked before rescuing Yuri contact")
		var field = screen.expedition_runtime.field_ops
		var marta_profile: Dictionary = preload("res://scripts/expedition/contact_catalog.gd").PEOPLE["marta"]
		var obj := {
			"id": "test_yuri_contact",
			"kind": "contact",
			"position": battle.player_start() + Vector2(300, 0),
			"progress": 20.0,
			"done": false,
			"failed": false,
			"reward": 35,
			"person": {
				"id": "marta",
				"name": marta_profile.name,
				"country": marta_profile.country,
				"bio": marta_profile.bio,
				"promise": marta_profile.promise,
				"stage": 6,
			},
		}
		field.data.objectives.append(obj)
		field.complete(obj)
		check(MetaProgress.is_yuri_refit_unlocked(), "rescuing Yuri contact Marta unlocks Yuri refit")
		await finish()

func check_legacy_contact_migration() -> void:
	MetaProgress.reset_save()
	var data := MetaProgress.to_dict()
	data.erase("yuri_refit_unlocked")
	data["contact_transcripts"] = {"karlo": {"rescued": true}}
	var f := FileAccess.open(MetaProgress.SAVE_PATH, FileAccess.WRITE)
	f.store_string(JSON.stringify(data, "  "))
	f.close()
	MetaProgress.yuri_refit_unlocked = false
	MetaProgress.contact_transcripts.clear()
	MetaProgress.load_save()
	check(MetaProgress.is_yuri_refit_unlocked(), "legacy save with rescued Yuri contact auto-unlocks Yuri refit")

func check_unlocked_refit_ui_and_battle_effect() -> void:
	MetaProgress.reset_save()
	check(GM.cmd_unlock_yuri_refit().contains("已解锁"), "GM command unlocks Yuri refit")
	check(MetaProgress.is_yuri_refit_unlocked(), "GM command persists unlock")
	MetaProgress.currency.credits = 50000.0
	MetaProgress.currency.cores = 5000.0
	MetaProgress.unlock_skill("ap_overdrive")
	MetaProgress.unlock_skill("ps_armor_plating")
	MetaProgress.unlock_skill("ap_focus_fire")
	MetaProgress.save()

	check(Auto.refit_factions() == ["allied", "soviet", "yuri"], "unlocked refit_factions includes yuri", Auto.refit_factions())
	var roster := Auto.roster()
	for uid: String in EXPECTED_YURI_UNITS:
		check(roster.has(uid), "unlocked roster includes Yuri unit " + uid)
	check(roster.has("YAGGUN"), "unlocked roster includes Yuri Gatling Cannon YAGGUN")

	# Open MetaScreen units page and inspect every Yuri entry.
	var meta = load("res://scenes/meta.tscn").instantiate()
	meta.initial_page = "units"
	add_child(meta)
	meta.set_process(false)
	check(meta._faction_ids == ["", "allied", "soviet", "yuri"], "unlocked UI faction filter includes yuri", meta._faction_ids)
	check(not meta.yuri_lock_hint.visible, "unlocked UI hides Yuri lock hint")
	var yuri_idx: int = meta._faction_ids.find("yuri")
	meta.unit_filter_opt.select(yuri_idx)
	meta.unit_filter_opt.item_selected.emit(yuri_idx)
	var expected_yuri_entries: Array = EXPECTED_YURI_UNITS + ["YAGGUN"]
	check(meta.unit_list.get_child_count() == expected_yuri_entries.size(), "Yuri filter shows all 16 units + YAGGUN", [meta.unit_list.get_child_count(), expected_yuri_entries.size()])

	for uid: String in expected_yuri_entries:
		meta._unit_sel = uid
		meta._rebuild_unit_detail()
		check(meta.unit_detail.get_child_count() >= 3, "unit detail renders cleanly for " + uid)
		if uid == "YENGINEER":
			var labels: Array = meta.unit_detail.find_children("*", "Label", true, false)
			check(labels.any(func(l): return l.text.contains("Q 固有主动：工程作业")), "YENGINEER displays innate Q engineering ability")

	# Upgrade LTNK stats and equip W + passive, plus equip YAGGUN defense cards.
	check(MetaProgress.buy_unit_upgrade("LTNK", "atk"), "buy LTNK atk upgrade")
	check(MetaProgress.buy_unit_upgrade("LTNK", "def"), "buy LTNK def upgrade")
	check(MetaProgress.set_unit_skill("LTNK", "active", 0, "ap_overdrive"), "equip W ap_overdrive on LTNK")
	check(MetaProgress.set_unit_skill("LTNK", "passive", 0, "ps_armor_plating"), "equip passive ps_armor_plating on LTNK")
	check(MetaProgress.set_unit_skill("YAGGUN", "active", 0, "ap_focus_fire"), "equip W ap_focus_fire on YAGGUN")
	check(MetaProgress.set_unit_skill("YAGGUN", "passive", 0, "ps_armor_plating"), "equip passive ps_armor_plating on YAGGUN")

	# Auto-equip works for Yuri units too.
	var auto_res := MetaProgress.auto_configure_unit_skills(["YTNK", "YAGGUN"])
	check(auto_res.ok and MetaProgress.unit_effective_loadout("YTNK").passive == "ps_armor_plating", "auto_configure supports unlocked Yuri units")
	meta.free()

	# Verify upgrades and loadouts actually apply in a new Extended skirmish as Yuri.
	BattleRequest.configure_skirmish(MatchRules.EXTENDED, {"country": "尤里", "enemy_country": "美国", "map_layout": "exp_plain", "map_size": 3200, "starting_funds": 10000})
	BattleRequest.freeze_combat_context()
	screen = load("res://scenes/battle.tscn").instantiate()
	add_child(screen)
	battle = screen.battle
	battle.paused = true
	await get_tree().process_frame
	var ltnk = battle.spawn_unit("LTNK", "ally", battle.player_start() + Vector2(180, 0))
	check(ltnk != null, "spawn ally LTNK in Extended battle")
	if ltnk != null:
		check(float(ltnk.bonuses.get("attack_bonus", 1.0)) > 1.0, "LTNK receives upgraded attack bonus in battle", ltnk.bonuses)
		check(float(ltnk.bonuses.get("defense_bonus", 1.0)) > 1.121, "LTNK receives upgraded defense bonus + passive in battle", ltnk.bonuses)
		var w_idx := UnitSkillLayout.index(ltnk, 1)
		check(w_idx >= 0 and ltnk.skills[w_idx].id == "ap_overdrive", "LTNK equips W ap_overdrive in battle")
		check(ltnk.passive != null and ltnk.passive.id == "ps_armor_plating", "LTNK equips passive ps_armor_plating in battle")
	var gun = battle._place_building("YAGGUN", "ally", battle.player_start() + Vector2(260, 0), true)
	check(gun != null, "place ally YAGGUN in Extended battle")
	if gun != null:
		const BuildingCard = preload("res://scripts/buildings/tesla_pulse.gd")
		check(BuildingCard.card_id(gun) == "ap_focus_fire" and float(gun.special.get("card_armor", 0.0)) > 0.0, "YAGGUN receives defense W and passive cards in battle")
	await finish()
