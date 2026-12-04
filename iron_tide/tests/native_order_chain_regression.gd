extends "res://tests/allied_abilities_regression.gd"

# Keep normal command dispatch, weapon selection, facing, windup and projectile collision.
func exercise_mode(mode: String) -> void:
	if mode != MatchRules.EXTENDED: return
	setup_logistics_scene(mode, "美国")
	for node in battle.units + battle.buildings: remove_actor(node)
	if battle.fog != null:
		battle.fog.free()
		battle.fog = null
	Cnc4Progression.set_tech_tier(battle, "ally", 3, false)
	_check_akula()
	for scenario in ["C4GDI_ORCA","C4GDI_MCV_DEF","C4GDI_MCV","C4GDI_TALON","C4GDI_SHOCKWAVE","C4GDI_SANDSTORM",
		"C4GDI_SPARTAN","C4GDI_LANCER","C4GDI_ENFORCER","C4GDI_DEFENDER","C4GDI_RAIDER","C4GDI_ARMADILLO",
		"C4GDI_CAPTAIN","C4GDI_RHINO","C4GDI_SHEPPARD","C4GDI_HURRICANE","C4GDI_PALADIN","C4GDI_HAMMERHEAD",
		"C4GDI_FIREHAWK","C4GDI_CONDUCTOR","C4GDI_THUNDERHEAD","C4GDI_KODIAK",
		"R3HARBINGER","R3S_AKULA","R3S_BEAR","R3S_DREAD","R3S_DRONE","R3S_ENG","R3S_FROG","R3S_GRIND",
		"R3S_KIROV","R3S_MIG","R3S_NAT","R3S_RAY","R3S_SICKLE","R3S_TROOP","R3S_TWIN","R3S_V4","YURIKO",
		"R3S_DESOL/alt", "R3S_BIKE/alt", "R3S_CONS/alt", "C4GDI_MCV_SUP/air", "C4GDI_JUGGERNAUT", "C4GDI_MCV_SUP", "R3S_CONS", "R3S_FLAK", "R3S_DESOL", "R3S_HAMMER", "R3S_BIKE", "R3APOC", "R3REAPER", "R3TESLA", "R3MIRAGE", "R3FUTURE",
		"C4GDI_TROOPER", "C4GDI_HUNTER", "C4GDI_TITAN", "C4GDI_BULLDOG", "C4GDI_STRIKER", "C4GDI_WOLF", "C4GDI_COMMANDO", "C4GDI_MAMMOTH", "C4GDI_MASTODON", "C4GDI_REFRACTOR"]:
		var id: String = scenario.get_slice("/", 0)
		var sea: bool = id in ["R3S_AKULA","R3S_DREAD","R3S_RAY"]
		var start := Vector2(1600,1300) if sea else Vector2(1100,1000)
		var gun = actor(id, "ally", start)
		if id == "C4GDI_MCV_DEF":
			# GDICrawlerAVehicle only has POTENTIAL_WEAPON. Its deployed form is exercised below.
			check(gun.weapon.is_empty() and not Cnc4Progression.crawler_weapon_unlocked(gun), "Defense crawler unarmed in transit")
			remove_actor(gun)
			continue
		var alt: bool = scenario.ends_with("/alt")
		if alt:
			check(gun.use_ability(UnitSkillLayout.index(gun, 0)), scenario + " Q order")
			for frame in 150:
				gun._physics_process(1.0 / 60.0)
				if gun.special.get("t1_mode", false): break
			check(gun.special.get("t1_mode",false), scenario + " completes switch")
		var target_id := "ZEP" if scenario.ends_with("/air") or id in ["R3S_FROG","R3S_MIG"] else "HTNK"
		if id in ["R3S_BEAR","R3S_ENG","R3S_NAT","R3S_DRONE","YURIKO"]: target_id = "E1"
		if sea: target_id = "DEST"
		var distance := clampf(150.0, float(gun.weapon.get("min_range",0)) + 65.0, float(gun.weapon.get("range",200)) * 0.85)
		if id == "R3HARBINGER": distance = 450.0
		var victim = actor(target_id, "enemy", start + (Vector2.DOWN if sea else Vector2.RIGHT) * distance)
		battle.select_unit(gun, false)
		battle.force_attack(victim)
		check(gun.attack_target == victim and gun.attack_ordered, id + " accepts battle order")
		var before: float = victim.hp
		var observed := {}
		var launches := []
		var pods := []
		var seen := {}
		var expected: Array = {"C4GDI_JUGGERNAUT":[0,1,2], "C4GDI_MCV_SUP":[2,3,2,3]}.get(id, [])
		if scenario.ends_with("/air"): expected = [0,1,0,1]
		for frame in (2400 if id == "R3HARBINGER" else 600):
			gun._physics_process(1.0 / 60.0)
			for shot in battle.projectiles_root.get_children():
				if shot is Projectile and not shot.is_queued_for_deletion():
					if not seen.has(shot.get_instance_id()):
						seen[shot.get_instance_id()] = true
						if shot.cnc4_visual.get("source") == "GDIVehicleLRocketWeapon": pods.append(shot.splinters.get("cnc4_muzzle_bone", ""))
						launches.append(shot.splinters.get("cnc4_barrel", -1))
					if shot.splinters.has("ra3_sov_fx"):
						observed = shot.splinters.ra3_sov_fx
					shot._physics_process(1.0 / 60.0)
			if not is_instance_valid(victim) or victim.hp < before and launches.size() >= expected.size(): break
		if id == "C4GDI_MASTODON": check(pods.slice(0, 2) == ["AA_L_01", "AA_R_01"], "Mastodon paired missile pods", pods)
		if not expected.is_empty(): check(launches == expected, scenario + " launch sequence", launches)
		var weapon: Dictionary = gun._weapon_for_target(victim)
		var info := [weapon.get("name", ""), before - victim.hp if is_instance_valid(victim) else before, distance]
		print("ORDER ", scenario, " ", info)
		check(not is_instance_valid(victim) or victim.hp < before, scenario + " natural hit", info)
		if id.begins_with("C4GDI_"):
			check(not Cnc4GdiFx.attack_profile(gun, weapon).is_empty(), id + " resolved GDI profile", info)
		elif alt:
			var model: String = {"R3S_DESOL":"FXDesolatorBlatProjectile", "R3S_BIKE":"EXSovMortar", "R3S_CONS":"SUMOLOTOV"}[id]
			check(observed.get("proj_model") == model, scenario + " actual projectile", observed.get("proj_model"))
		elif id in ["R3S_CONS", "R3S_FLAK", "R3S_ENG"]:
			var fx := Ra3SovietWeaponFx.profile_for(gun, weapon)
			var bank := Ra3SovietWeaponFx.bank()
			if id == "R3S_ENG":
				check(fx.fire_fx == "FX_SovietPistolFire" and fx.muzzle_bone == "B_WEAPONA_FX", "Soviet engineer pistol")
			check(launches.is_empty() and weapon.projectile_speed == 0 and bank.effects.has(fx.fire_fx) and not fx.dmg_fx.is_empty(), id + " instant muzzle and impact", fx)
		elif id.begins_with("R3S_") and not launches.is_empty():
			check(observed.get("actor_id") == id, id + " projectile carries native FX", info)
		battle.clear_selection()
		for shot in battle.projectiles_root.get_children(): shot.free()
		remove_actor(gun)
		remove_actor(victim)
	for id in ["R3S_HAMMER", "C4GDI_HUNTER"]:
		var guard = actor(id, "enemy", Vector2(1100, 1000))
		var victim = actor("HTNK", "ally", Vector2(1250, 1000))
		var before: float = victim.hp
		for frame in 480:
			guard._physics_process(1.0 / 60.0)
			_step_shots()
			if victim.hp < before: break
		check(victim.hp < before and not guard.attack_ordered, id + " automatic acquisition and damage")
		for shot in battle.projectiles_root.get_children(): shot.free()
		remove_actor(guard)
		remove_actor(victim)
	battle._place_building("R3S_REACTOR", "ally", Vector2(500,500), true)
	battle._place_building("GAPOWR", "ally", Vector2(500,750), true)
	for id in ["R3REAPERTURRET","R3S_COIL","R3S_SENTRY","R3S_AA","C4GDI_GUARDIAN","C4GDI_MISSILE","C4GDI_FALCON","C4GDI_FOCUS","C4GDI_SKYSTRIKE","C4GDI_CRAWLER","C4GDI_CRAWLER_DEF","C4GDI_CRAWLER_SUP","C4GDI_BUNKER"]:
		var tower = battle._place_building(id, "ally", Vector2(1000, 1000), true)
		battle._update_power()
		tower._process(4.0 * BattleClock.NORMAL_SCALE)
		var air: bool = id in ["R3S_AA","C4GDI_MISSILE","C4GDI_FALCON"]
		var victim = actor("ZEP" if air else "HTNK", "enemy", Vector2(1250, 1000))
		var before: float = victim.hp
		battle.select_building(tower)
		battle.force_attack(victim)
		var reason: String = tower.attack_order_reason(victim)
		for frame in 600:
			tower._process(1.0 / 60.0)
			_step_shots()
			if victim.hp < before: break
		print("TOWER ", id, " ", [reason, tower.is_operational(), before-victim.hp])
		check(reason.is_empty() and victim.hp < before, id + " tower order and damage", [reason,tower.is_operational()])
		battle.clear_selection()
		for shot in battle.projectiles_root.get_children(): shot.free()
		remove_actor(tower)
		remove_actor(victim)
	_check_restore()
	screen.free()
	await get_tree().process_frame

func _check_restore() -> void:
	var origin := Vector2(1100, 1000)
	var caster = actor("C4GDI_SPANNER", "ally", origin)
	var friend = actor("HTNK", "ally", origin + Vector2(340, 0))
	var enemy = actor("HTNK", "enemy", origin + Vector2(200, 0))
	var outside = actor("HTNK", "enemy", origin + Vector2(401, 0))
	var slot := -1
	for i in caster.skills.size():
		if caster.skills[i].id == "allied_cnc4_purge_debuff": slot = i
	check(slot >= 0, "System restore command present")
	if slot >= 0:
		caster.add_buff("cnc4_dampen", 20, 0.5)
		friend.add_buff("cnc4_atk_debuff", 20, 0.3)
		friend.add_buff("cnc4_dampen", 20, 0.5)
		friend.hp -= 30.0
		var hp: float = friend.hp
		enemy.add_buff("attack", 20, 0.4)
		enemy.add_buff("defense", 20, 0.4)
		outside.add_buff("attack", 20, 0.4)
		check(not caster.use_ability(slot, origin + Vector2(201, 0)), "Reject beyond 200 before cooldown")
		check(caster.use_ability(slot, origin + Vector2(200, 0)), "System restore location order")
		check(caster.buffs.is_empty() and friend.buffs.size() == 1 and friend.hp == hp, "Include self, one debuff, no heal")
		check(enemy.buffs.size() == 1 and enemy.buff_value("electric_slow") == 0 and outside.buffs.size() == 1, "One enemy buff, no slow, radius 200")
		check(is_equal_approx(caster.special.cnc4_ab.cd_allied_cnc4_purge_debuff, 30.0), "System restore cooldown")
	for who in [caster, friend, enemy, outside]: remove_actor(who)

func _check_akula() -> void:
	var p := Vector2(1600, 1450)
	var gun = actor("R3S_AKULA", "ally", p - Vector2(0, 150))
	var ship = actor("DEST", "enemy", p)
	var tank = actor("HTNK", "enemy", p + Vector2(8, 0))
	var air = actor("ZEP", "enemy", p)
	air.logistics.air_lift = 1.0
	var sub = actor("SUB", "enemy", p + Vector2(0, 80))
	sub.special.erase("dive_remaining")
	var point := ForceFirePoint.new()
	point.global_position = Vector2(1100, 1000)
	check(not gun.attack_domain_valid(point, true), "阿库拉拒绝陆地强攻")
	point.global_position = p
	point.is_naval = true
	check(gun.attack_domain_valid(point, true), "阿库拉允许水面强攻")
	check(gun.attack_domain_valid(sub), "阿库拉攻击已探测潜艇")
	for rank in [0, 2]:
		gun.veteran_level = rank
		check(not gun._weapon_target_valid(tank) and not gun.attack_domain_valid(tank, true), "阿库拉拒绝陆军")
		check(air.is_air_target() and not gun.attack_domain_valid(air), "阿库拉拒绝空军")
		var hp := [ship.hp, tank.hp, air.hp]
		gun._fire_shot(ship)
		for frame in 90: _step_shots()
		check(ship.hp < hp[0], "阿库拉舰船扣血 等级%d" % rank)
		check(tank.hp == hp[1], "阿库拉陆军无伤 等级%d" % rank)
		check(air.hp == hp[2], "阿库拉空军无伤 等级%d" % rank)
	var yard = battle._place_building("R3S_NAV", "enemy", Vector2(1600, 1740), true)
	var power = battle._place_building("GAPOWR", "enemy", Vector2(1250, 1400), true)
	check(gun.attack_domain_valid(yard) and not gun.attack_domain_valid(power), "阿库拉只接受水上建筑")
	var frog = actor("R3S_FROG", "enemy", Vector2(1510, 1390))
	check(gun.attack_domain_valid(frog), "阿库拉可攻击水中牛蛙")
	var before: float = frog.hp
	gun._fire_shot(frog)
	frog.global_position = Vector2(1400, 1390)
	check(not gun.attack_domain_valid(frog), "阿库拉拒绝上岸牛蛙")
	for frame in 90: _step_shots()
	check(frog.hp == before, "鱼雷在途时目标上岸不再扣血")
	for u in [gun, ship, tank, air, sub, yard, power, frog]: remove_actor(u)
	battle._refresh_pathing()

func _step_shots() -> void:
	for shot in battle.projectiles_root.get_children():
		if shot is Projectile and not shot.is_queued_for_deletion():
			shot._physics_process(1.0 / 60.0)
