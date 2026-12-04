extends "res://tests/ra3_damage_adapter_regression.gd"

const GROUPS := [["HTNK","R3S_HAMMER","C4GDI_HUNTER"],["APOC","R3APOC","C4GDI_MAMMOTH"],["E1","R3S_CONS","C4GDI_ENFORCER"]]
var report := {}

func exercise_mode(mode: String) -> void:
	if mode == MatchRules.RA2: return
	setup_logistics_scene(mode,"美国")
	for node in battle.units + battle.buildings: node.free()
	battle.units.clear()
	battle.buildings.clear()
	if battle.fog != null: battle.fog.free(); battle.fog = null
	GM.god_mode = false
	GM.one_shot_kill = false
	seed(18437)
	for group in GROUPS:
		for shooter in group:
			for victim in group:
				sample_lane(shooter,victim)
	for shooter in ["FV","R3S_SICKLE","C4GDI_WOLF"]:
		for victim in GROUPS[2]: sample_lane(shooter,victim)
	for shooter in ["V3","R3S_V4","C4GDI_JUGGERNAUT"]:
		for victim in ["GAWEAP","R3S_FACT","C4GDI_CRAWLER"]: sample_lane(shooter,victim)
	for shooter in ["FV","R3S_SICKLE","C4GDI_BULLDOG"]:
		for victim in ["FV","R3S_SICKLE","C4GDI_BULLDOG"]: sample_lane(shooter,victim)
	for shooter in ["FV","R3S_FROG","C4GDI_SANDSTORM"]:
		for victim in ["ZEP","R3S_TWIN","C4GDI_ORCA","BEAG"]: sample_lane(shooter,victim)
	for shooter in ["DEST","R3S_RAY","C4GDI_HUNTER"]:
		for victim in ["DEST","R3S_RAY"]: sample_lane(shooter,victim)
	for shooter in ["HTNK","R3S_HAMMER","C4GDI_HUNTER"]:
		for victim in ["GAPILL","R3S_SENTRY","C4GDI_GUARDIAN"]: sample_lane(shooter,victim)
	# 独立检查主战打轻车，防止仅按轻车内战校准导致跨类一击击杀。
	for shooter in GROUPS[0]:
		for victim in ["FV","R3S_SICKLE","C4GDI_BULLDOG"]: sample_lane(shooter,victim)
	# 对照旧版含专项倍率的样本，另测两作的对空和对地承伤。
	for shooter in ["C4GDI_TALON","C4GDI_SANDSTORM"]:
		sample_lane(shooter,"ORCA")
	sample_lane("C4GDI_TALON","R3S_TWIN")
	for shooter in ["C4GDI_TITAN","C4GDI_REFRACTOR","C4GDI_ORCA"]:
		for victim in ["HTNK","R3S_HAMMER","APOC","R3APOC"]: sample_lane(shooter,victim)
	for victim in ["C4GDI_HUNTER","C4GDI_MAMMOTH","C4GDI_BULLDOG"]:
		sample_lane("R3MIRAGE",victim)
	var file := FileAccess.open(output_dir.path_join("lanes.json"),FileAccess.WRITE)
	file.store_string(JSON.stringify(report,"  "))
	file.close()
	screen.free()
	Music.stop()
	Ra2Sfx.stop_all()
	await get_tree().process_frame

func sample_lane(id: String, other: String) -> void:
	var gun = actor(id,"ally",Vector2(1800,1800))
	gun._grant_veteran(0,false)
	gun.bonuses = {}
	var site := not GameData.unit_index.has(other)
	var target
	if site:
		target = battle._place_building(other,"enemy",Vector2(2200 if id in ["V3","R3S_V4","C4GDI_JUGGERNAUT"] else 1950,1800),true)
		target._buildup_play = -1.0
		target.set_process(false)
	else:
		target = make_target(other)
		target.hull_angle = PI
		if target.is_air: target.logistics.air_lift = 1.0
	var base_hp: float = target.data.hp
	target.hp = 1000000.0
	target.max_hp = target.hp
	gun.attack_target = target
	gun.attack_ordered = true
	gun.hull_angle = 0.0
	gun.turret_angle = 0.0
	gun._cd_timer = 0.0
	var dt := BattleClock.NORMAL_SCALE/60.0
	var native := BattleClock.native_seconds_clock(gun.data)
	var events := []
	var ttk := -1.0
	for frame in 60*36:
		var old: float = gun._cd_timer
		var hp: float = target.hp
		if native: Cnc4GdiAbilities.tick(gun,1.0/60.0)
		if gun.data.has("soviet_ra3"): preload("res://scripts/units/ra3_soviet.gd").tick(gun,1.0/60.0)
		if id == "V3" and gun.special.has("missile_racks"):
			Unit.SovietWeapons.tick_racks(gun,dt)
		else: gun._cd_timer = maxf(0.0,old-(1.0/60.0 if native else dt))
		gun._advance_firing(dt,old,target,1.0/BattleClock.NORMAL_SCALE if native else 1.0)
		if id == "V3":
			for missile in battle.units.duplicate():
				if not missile._dead and missile.special.has("flight"): Unit.SovietWeapons.fly(missile,dt)
		for p in battle.projectiles_root.get_children():
			if p is Projectile and not p.is_queued_for_deletion(): p._physics_process(dt)
		if target.hp < hp:
			events.append([frame+1,hp-target.hp])
			if ttk < 0 and 1000000.0-target.hp >= base_hp-0.00001: ttk = (frame+1)/60.0
	var key := id+"/"+other
	print("LANE ",key," hp ",base_hp," cost ",gun.data.cost," ttk ",ttk," damage ",1000000.0-target.hp," first ",events.slice(0,3))
	report[key] = {"events":events,"hp":base_hp,"cost":gun.data.cost,"ttk":ttk,"build":BattleClock.production_real_seconds(GameData.ra2_build_time(gun.data),gun.data)*GM.fast_forward}
	check(not events.is_empty(),"实发 "+key)
	for p in battle.projectiles_root.get_children(): p.free()
	for missile in battle.units.duplicate():
		if missile.special.has("flight"): remove_actor(missile)
	remove_actor(gun)
	remove_actor(target)

