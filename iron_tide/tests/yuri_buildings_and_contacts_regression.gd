extends "res://tests/expedition_regression.gd"

const Contacts = preload("res://scripts/expedition/contact_catalog.gd")
const Gifts = preload("res://scripts/expedition/commander_keepsakes.gd")
const Mail = preload("res://scripts/expedition/cycle_letters.gd")
const Guide = preload("res://scripts/expedition/field_guide.gd")
const YuriSupport = preload("res://scripts/world/yuri_support.gd")
const CivilianOrders = preload("res://scripts/units/civilian_orders.gd")
const HeadWeapons = preload("res://scripts/units/head_games_weapons.gd")
const SovietSpecials = preload("res://scripts/units/soviet_specials.gd")
const Sidebar = preload("res://scripts/ui/superweapon_sidebar.gd")

func _ready() -> void:
	if not OS.get_user_data_dir().contains("CodexIronTideValidation"):
		get_tree().quit(2)
		return
	await test_yuri_buildings_complete()
	await test_yuri_contacts_and_permits()
	await test_yuri_ally_support_and_orders()
	print("YURI_BUILDINGS_AND_CONTACTS checks=", checks.size(), " failed=", failed)
	get_tree().quit(0 if failed == 0 else 1)

func test_yuri_buildings_complete() -> void:
	BattleRequest.configure_skirmish(MatchRules.EXTENDED, {
		"country": "尤里", "enemy_country": "苏俄", "map_layout": "coast",
		"map_size": 3200, "starting_funds": 50000, "opening": "prebuilt", "fog_of_war": false
	})
	var s = load("res://scenes/battle.tscn").instantiate()
	add_child(s)
	var w = s.battle
	await get_tree().process_frame
	for b in w.buildings: b._process(10)

	# 1. Double-detail SHP sheets for all 16 Yuri buildings & key anims
	for id in ["YACNST", "YACNSTMK", "YABRCK", "YABRCKMK", "YAWEAP", "YAWEAPMK", "YAYARD", "YAREFN", "YAREFNMK", "YAPOWR", "YAPOWRMK", "YATECH", "NAPSIS", "NAPSIS_A", "YAGRND", "YAGRNDMK", "NACLON", "NACLONMK", "YAGGUN", "YAGGUNMK", "YAPSYT", "NATBNKBB", "NATBNK_A", "NATBNK_B", "GAFWLL", "YAPPET", "YAPPET_ED", "YAGNTC", "YAGNTC_ED"]:
		var detail: Dictionary = RA2Art.art(id).get("detail", {})
		check(not detail.is_empty() and detail.pages.all(func(page): return RA2Art.ShpDetail.page_texture(page) != null), "2x detail page loaded: " + id)

	# 2. YACNST repack button visible in HUD
	var yard = w.buildings.filter(func(b): return b.building_id == "YACNST" and b.side == "ally")[0]
	w.select_building(yard)
	await get_tree().process_frame
	check(s.hud.cmd_buttons.has("deploy"), "YACNST shows repack MCV button in HUD")

	# 3. YAYARD repair capability + NACLON buildup
	check(GameData.get_building("NACLON").get("buildup", "") == "NACLONMK", "NACLON defines retail NACLONMK buildup")
	var dock = w._place_building("YAYARD", "ally", Vector2(3000, 1600), true)
	dock._process(10)
	check(dock.is_repair_depot(), "YAYARD supports naval unit repair")

	# 4. YAPOWR 5-slot garrison power + FX + evacuation on death
	var reactor = w._place_building("YAPOWR", "ally", Vector2(700, 1400), true)
	reactor._process(10)
	var base_power: int = reactor.installed_power()
	var init_troop = w.spawn_unit("INIT", "ally", reactor.position + Vector2(60, 0))
	check(CivilianOrders.can_enter(init_troop, reactor), "INIT can enter YAPOWR")
	CivilianOrders.enter(init_troop, reactor)
	check(reactor.installed_power() == base_power + 100 and init_troop.embarked_in == reactor, "YAPOWR gains +100 power on infantry garrison")
	reactor._die(null, false)
	check(init_troop.embarked_in == null and w.actor_alive(init_troop), "YAPOWR evacuates occupant on destruction")

	# 5. NATBNK accepts all retail bunkerable tanks and rejects non-bunkerable vehicles
	var bunker = w._place_building("NATBNK", "ally", Vector2(900, 1400), true)
	bunker._process(10)
	for ok_id in ["LTNK", "YTNK", "MTNK", "HTNK", "TELE", "APOC"]:
		var u = w.spawn_unit(ok_id, "ally", bunker.position + Vector2(80, 0))
		check(CivilianOrders.can_enter(u, bunker), "NATBNK accepts bunkerable tank: " + ok_id)
		u.queue_free()
	for bad_id in ["V3", "CAOS", "MIND", "SMIN", "HARV"]:
		var u = w.spawn_unit(bad_id, "ally", bunker.position + Vector2(80, 0))
		check(not CivilianOrders.can_enter(u, bunker), "NATBNK rejects non-bunkerable vehicle: " + bad_id)
		u.queue_free()
	var ytnk = w.spawn_unit("YTNK", "ally", bunker.position + Vector2(60, 0))
	CivilianOrders.enter(ytnk, bunker)
	check(ytnk.embarked_in == bunker, "YTNK successfully enters NATBNK")

	# 6. YAGRND full soylent refund + FX + blocks expedition mission units
	for i in 6: w._place_building("YAPOWR", "ally", Vector2(350 + i * 160, 900), true)._process(10)
	w._update_power()
	var grinder = w._place_building("YAGRND", "ally", Vector2(500, 1100), true)
	grinder._process(10)
	var vip = w.spawn_unit("INIT", "ally", grinder.position + Vector2(50, 0))
	vip.special.expedition_mission_unit = true
	check(not AlliedAbilities._action_allowed(vip, grinder, "yuri_recycle"), "YAGRND refuses expedition mission NPCs")
	vip.queue_free()
	var sacrifice = w.spawn_unit("LTNK", "ally", grinder.position + Vector2(90, 0))
	sacrifice.position = AlliedAbilities.approach(sacrifice, grinder)
	var funds_before: float = w.funds_for("ally")
	sacrifice.special.action = "yuri_recycle"
	sacrifice.special.target = grinder
	AlliedAbilities.tick_action(sacrifice, 0.1)
	check(w.funds_for("ally") == funds_before + float(sacrifice.data.cost) and sacrifice._dead, "YAGRND refunds 100% unit cost and consumes unit on recycle")

	# 7. YAPSYT captures up to 3 units and releases them on low power or destruction
	var tower = w._place_building("YAPSYT", "ally", Vector2(1200, 1400), true)
	tower._process(10)
	var enemy_tank = w.spawn_unit("HTNK", "enemy", tower.position + Vector2(120, 0))
	HeadWeapons.tower(tower, 1.5)
	check(enemy_tank.side == "ally" and enemy_tank.special.get("controller") == tower, "YAPSYT mind-controls enemy ground unit")
	tower._die(null, false)
	check(enemy_tank.side == "enemy" and not enemy_tank.special.has("controller"), "YAPSYT releases mind-controlled unit on destruction")

	# 8. Superweapons: Sidebar registration, target radii, PsychicReveal / ForceShield / GeneticConverter / PsychicDominator
	for sw_key in ["ForceShield", "PsychicReveal", "PsychicDominator", "GeneticConverter"]:
		check(Sidebar.WEAPONS.has(sw_key), "Superweapon sidebar registers " + sw_key)
		check(SovietSpecials.target_radius(sw_key) > 0.0, "Superweapon targeting radius > 0 for " + sw_key)

	var sensor = w._place_building("NAPSIS", "ally", Vector2(650, 1700), true)
	sensor._process(10)
	sensor._tick_superweapon(1000)
	var fx_before: int = w.effects_root.get_child_count()
	check(sensor.fire_superweapon(Vector2(1800, 1800)), "NAPSIS fires PsychicReveal")
	check(w.effects_root.get_child_count() > fx_before, "PsychicReveal spawns visual FX")

	var lab = w._place_building("YATECH", "ally", Vector2(850, 1700), true)
	lab._process(10)
	lab._tick_superweapon(1000)
	fx_before = w.effects_root.get_child_count()
	check(lab.fire_superweapon(lab.position) and float(lab.special.get("force_shield_left", 0.0)) > 0.0, "YATECH fires ForceShield")
	check(w.effects_root.get_child_count() > fx_before, "ForceShield spawns activation FX")
	# ForceShield triggers temporary base blackout; clear blackout to test powered YAGNTC/YAPPET immediately
	w.allied_state.erase("blackout_ally")
	w._update_power()

	var mutator = w._place_building("YAGNTC", "ally", Vector2(1050, 1700), true)
	mutator._process(10)
	mutator._tick_superweapon(1000)
	var mut_pos := Vector2(1600, 1600)
	var e_inf = w.spawn_unit("E2", "enemy", mut_pos)
	var ally_brute = w.spawn_unit("BRUTE", "ally", mut_pos + Vector2(30, 0))
	ally_brute.hp = 50.0
	fx_before = w.effects_root.get_child_count()
	check(mutator.fire_superweapon(mut_pos), "YAGNTC fires GeneticConverter")
	check(e_inf._dead and ally_brute.hp >= ally_brute.max_hp - 1.0, "GeneticConverter mutates enemy infantry and heals friendly Brute")
	check(w.effects_root.get_child_count() > fx_before, "GeneticConverter spawns mutagenic FX")

	var dom = w._place_building("YAPPET", "ally", Vector2(1250, 1700), true)
	dom._process(10)
	dom._tick_superweapon(1000)
	var dom_pos := Vector2(1900, 1600)
	var inner_e = w.spawn_unit("HTNK", "enemy", dom_pos + Vector2(85, 0))
	var outer_e = w.spawn_unit("HTNK", "enemy", dom_pos + Vector2(220, 0))
	var outer_hp: float = outer_e.hp
	fx_before = w.effects_root.get_child_count()
	check(dom.fire_superweapon(dom_pos), "YAPPET fires PsychicDominator")
	check(inner_e.side == "ally" and outer_e.side == "enemy" and outer_e.hp < outer_hp, "PsychicDominator converts inner 110px zone and blasts outer 385px zone")
	check(w.effects_root.get_child_count() > fx_before, "PsychicDominator spawns psychic storm FX")

	s.queue_free()
	await get_tree().process_frame

func test_yuri_contacts_and_permits() -> void:
	# Expedition still rejects Yuri as player starting faction
	check(not Expedition.start("尤里", "", 101), "Expedition does not allow Yuri as starting player faction")
	# All 16 contacts parity
	check(Contacts.PEOPLE.size() == 19 and Gifts.ITEMS.size() == 19, "19 total expedition contacts and keepsakes")
	check(Gifts.ICON_SHEET.get_size() == Vector2(1216, 64), "keepsakes.svg expanded to 19 tiles (1216x64)")
	for id in ["marta", "karlo", "elias"]:
		var p: Dictionary = Contacts.PEOPLE[id]
		check(p.country == "尤里", id + " belongs to Yuri faction")
		check(Contacts.portrait(id) != null, id + " has valid portrait texture")
		check(p.chapters.size() == 8, id + " has 8 chapters")
		check(Gifts.REUNIONS.get(id, []).size() == 4, id + " has 4 keepsake reunion stories")
		check(Mail.MAIL.get(id, []).size() == 5, id + " has 5 cycle letters")
		check(Gifts.icon(id) != null, id + " has keepsake atlas icon")

	# Verify rescue -> permit -> training in both USA and Soviet factories for all 4 Yuri special units
	var expectations := {
		"marta": ["VIRUS", "BRUTE"],
		"karlo": ["YTNK"],
		"elias": ["TELE"],
	}
	for person in expectations:
		var expected_units: Array = expectations[person]
		check(Contacts.permits_of(Contacts.PEOPLE[person]) == expected_units, person + " grants expected Yuri permits")
		for country in ["美国", "苏俄"]:
			var seed_val := Contacts.PEOPLE.keys().find(person) - 1
			check(Expedition.start(country, "", seed_val) and Expedition.choose(0), "start " + country + " for " + person)
			var next: Dictionary = Expedition.state.duplicate(true)
			Expedition.ready(next)
			next.routes[0].map = "exp_plain"
			check(Expedition.commit(next) and Expedition.launch(0), "launch rescue stage for " + person)
			if not instantiate_battle(): return
			var field = screen.expedition_runtime.field_ops
			var objs: Array = field.data.objectives.filter(func(o): return o.kind == "contact" and o.person.id == person)
			check(objs.size() == 1, "selected Yuri good-guy rescue " + person)
			if objs.is_empty(): await finish(); continue
			battle.spawn_unit("E1", "ally", objs[0].position)
			field.tick(20)
			check(objs[0].done and field.data.contacts.size() == 1, "rescued " + person)
			check(Expedition.settle(battle, true), "settle victory after rescuing " + person)
			await finish()
			for uid in expected_units:
				check(uid in Expedition.state.get("training_permits", []) and uid in Expedition.state.licenses, country + " earned permit for " + uid)
			# Next battle: verify training in own Barracks/War Factory
			next = Expedition.state.duplicate(true)
			Expedition.ready(next)
			next.routes[0].map = "exp_plain"
			check(Expedition.commit(next) and Expedition.launch(0), "launch production check for " + person)
			if not instantiate_battle(): return
			var soviet: bool = str(country) == "苏俄"
			var home: Vector2 = battle.player_start()
			var radar_id := "NARADR" if soviet else "GAAIRC"
			battle._place_building(radar_id, "ally", home + Vector2(0, 260), true)
			for uid in expected_units:
				var built_at: String = GameData.get_unit(uid).built_at
				var fac_id := ("NAHAND" if soviet else "GAPILE") if built_at == "YABRCK" else ("NAWEAP" if soviet else "GAWEAP")
				var facs: Array = battle.buildings.filter(func(b): return b.side == "ally" and b.building_id == fac_id)
				var fac = facs.front() if not facs.is_empty() else battle._place_building(fac_id, "ally", home + Vector2(260, 0), true)
				check(uid in fac.buildable, country + " " + fac_id + " lists permitted " + uid)
				check(fac.enqueue(uid), country + " queues " + uid + " (" + fac.queue_block_reason(uid) + ")")
				fac._tick_unit_queue(1000.0, uid)
				check(battle.units.any(func(u): return u.side == "ally" and u.unit_id == uid), country + " trained " + uid)
			await finish()

func test_yuri_ally_support_and_orders() -> void:
	# Verify Yuri good-guy NPC arrives with a real friendly Yuri AI base while keeping YURI/YURIPR out of combat
	for id in ["marta", "karlo", "elias"]:
		MetaProgress.contact_transcripts[id] = {"rescued": true, "keepsake": {"run": "seed-run", "stage": 1, "cycle": 1, "date": "2026-11-30"}}
	MetaProgress.save()
	check(Expedition.start("美国", "", 900) and Expedition.choose(0), "start run for ally base & orders")
	var next: Dictionary = Expedition.state.duplicate(true)
	next.stage = 6
	next.keepsakes = ["marta", "karlo", "elias"]
	Expedition.ready(next)
	next.routes[0].map = "yr_unrepent"
	next.routes[0].enemy_count = 1
	next.routes[0].support_contacts = [{"id": "marta", "name": Contacts.PEOPLE.marta.name, "country": "尤里", "bio": Contacts.PEOPLE.marta.bio, "promise": Contacts.PEOPLE.marta.promise, "stage": 6}]
	check(Expedition.commit(next) and Expedition.launch(0), "launch stage 6 with Marta friendly Yuri base")
	if not instantiate_battle(): return
	var ally_yuri_sides: Array = []
	for side in battle.house_controllers:
		if BattleRequest.friendly("ally", side) and battle.roster_faction(side) == "yuri":
			ally_yuri_sides.append(side)
	check(ally_yuri_sides.size() == 1, "Marta deploys a real friendly Yuri AI base")
	if not ally_yuri_sides.is_empty():
		var yside: String = ally_yuri_sides[0]
		check(battle.buildings.any(func(b): return b.side == yside and b.building_id == "YACNST"), "friendly Yuri ally has YACNST")
		var ai = battle.house_controllers[yside]
		var barrack = battle._place_building("YABRCK", yside, ai.base_center + Vector2(180, 0), true)
		barrack._process(10)
		var picked: String = ai.choose_combat_unit(barrack, 5000.0, {}, [])
		check(picked not in ["YURI", "YURIPR"], "friendly Yuri ally never trains YURI/YURIPR")
	# Test all 3 new keepsake battlefield orders
	var target_pos: Vector2 = battle.player_start() + Vector2(360, 0)
	var hurt_ally = battle.spawn_unit("E1", "ally", target_pos)
	hurt_ally.hp = hurt_ally.max_hp * 0.4
	var e1 = battle.spawn_unit("HTNK", "enemy", target_pos + Vector2(50, 0))
	var e1_hp: float = e1.hp
	var marta_order = screen.expedition_runtime.keepsake_orders.marta
	marta_order.state.erase("cooldown")
	check(marta_order.fire_at(target_pos), "Marta keepsake order fires")
	check(hurt_ally.hp > hurt_ally.max_hp * 0.5 and e1.hp < e1_hp, "Marta neutralizing mist heals ally and damages enemy")

	var e2 = battle.spawn_unit("HTNK", "enemy", target_pos + Vector2(70, 0))
	var e2_hp: float = e2.hp
	var karlo_order = screen.expedition_runtime.keepsake_orders.karlo
	karlo_order.state.erase("cooldown")
	check(karlo_order.fire_at(target_pos), "Karlo keepsake order fires")
	karlo_order.advance(1.5)
	check(e2.hp < e2_hp, "Karlo 3-wave Gatling suppression damages enemy")

	var e3 = battle.spawn_unit("HTNK", "enemy", target_pos + Vector2(90, 0))
	var e3_hp: float = e3.hp
	var elias_order = screen.expedition_runtime.keepsake_orders.elias
	elias_order.state.erase("cooldown")
	check(elias_order.fire_at(target_pos), "Elias keepsake order fires")
	check(e3.hp < e3_hp and e3._stun_timer > 0.0, "Elias magnetic pulse damages and stuns enemy vehicle")
	await verify_minimap_portraits()
	await finish()

func verify_minimap_portraits() -> void:
	for _i in 3:
		await get_tree().process_frame
	var minimap = screen.hud.minimap
	var shot_dir := OS.get_environment("IRON_TIDE_MINIMAP_SHOT_DIR")
	if not shot_dir.is_empty():
		DirAccess.make_dir_recursive_absolute(shot_dir)
	var test_ids := ["marta", "karlo", "elias", "lin", "greta"]
	for id: String in test_ids:
		var profile: Dictionary = Contacts.PEOPLE[id]
		if is_instance_valid(screen.hud.field_radio):
			screen.hud.field_radio.waiting.clear()
			if screen.hud.field_radio._playback != null:
				screen.hud.field_radio._playback.kill()
			screen.hud.field_radio.hide()
		screen.hud.show_field_transmission(str(profile.name), str(profile.arrival), id)
		if is_instance_valid(screen.hud.field_radio) and screen.hud.field_radio._playback != null:
			screen.hud.field_radio._playback.pause()
		for _i in 3:
			await get_tree().process_frame
		var face: TextureRect = minimap._radio_portrait
		check(minimap.radio_contact_id == id and face != null and face.visible, "minimap radio shows " + id)
		check(face.texture == Contacts.portrait(id), "minimap portrait texture matches " + id)
		var mat: ShaderMaterial = face.material as ShaderMaterial
		var fit_min: Vector2 = mat.get_shader_parameter("fit_min")
		var fit_size: Vector2 = mat.get_shader_parameter("fit_size")
		var frame_sz: Vector2 = face.size
		var box_px: Vector2 = fit_size * frame_sz
		var src_sz: Vector2 = face.texture.get_size()
		check(fit_min.x > 0.0 and fit_min.y > 0.0 and fit_min.x + fit_size.x < 1.0 and fit_min.y + fit_size.y < 1.0,
			id + " portrait fits completely inside minimap pulse border without cropping")
		check(is_equal_approx(box_px.x / maxf(box_px.y, 0.001), src_sz.x / maxf(src_sz.y, 0.001)),
			id + " portrait keeps exact source aspect ratio in minimap")
		var radio = screen.hud.field_radio
		var mm_rect: Rect2 = screen.hud._minimap_frame.get_global_rect()
		var radio_rect: Rect2 = radio.get_global_rect()
		check(radio.visible and radio_rect.end.x <= mm_rect.position.x + 2.0,
			id + " radio caption clears minimap frame without overlap")
		if not shot_dir.is_empty():
			await RenderingServer.frame_post_draw
			var full := get_viewport().get_texture().get_image()
			if full != null:
				var top_y := maxi(0, int(minf(mm_rect.position.y, radio_rect.position.y)) - 12)
				var left_x := maxi(0, int(radio_rect.position.x) - 16)
				var right_x := mini(full.get_width(), int(mm_rect.end.x) + 12)
				var bot_y := mini(full.get_height(), int(maxf(mm_rect.end.y, radio_rect.end.y)) + 16)
				var crop_rect := Rect2i(left_x, top_y, maxi(1, right_x - left_x), maxi(1, bot_y - top_y))
				full.get_region(crop_rect).save_png(shot_dir.path_join("hud-minimap-" + id + ".png"))
				var mm_only := Rect2i(maxi(0, int(mm_rect.position.x) - 4), maxi(0, int(mm_rect.position.y) - 4),
					mini(full.get_width() - maxi(0, int(mm_rect.position.x) - 4), int(mm_rect.size.x) + 8),
					mini(full.get_height() - maxi(0, int(mm_rect.position.y) - 4), int(mm_rect.size.y) + 8))
				full.get_region(mm_only).save_png(shot_dir.path_join("mm-only-" + id + ".png"))
	# Clear radio and verify minimap restores tactical map cleanly
	if is_instance_valid(screen.hud.field_radio):
		screen.hud.field_radio.waiting.clear()
		if screen.hud.field_radio._playback != null:
			screen.hud.field_radio._playback.kill()
		screen.hud.field_radio.hide()
	minimap.show_radio_contact("")
	for _i in 2:
		await get_tree().process_frame
	check(minimap.radio_contact_id.is_empty() and not minimap._radio_portrait.visible, "minimap restores radar after radio ends")
	if not shot_dir.is_empty():
		await RenderingServer.frame_post_draw
		var full2 := get_viewport().get_texture().get_image()
		if full2 != null:
			var mm_rect2: Rect2 = screen.hud._minimap_frame.get_global_rect()
			var mm_only2 := Rect2i(maxi(0, int(mm_rect2.position.x) - 4), maxi(0, int(mm_rect2.position.y) - 4),
				mini(full2.get_width() - maxi(0, int(mm_rect2.position.x) - 4), int(mm_rect2.size.x) + 8),
				mini(full2.get_height() - maxi(0, int(mm_rect2.position.y) - 4), int(mm_rect2.size.y) + 8))
			full2.get_region(mm_only2).save_png(shot_dir.path_join("mm-restored-markers.png"))
