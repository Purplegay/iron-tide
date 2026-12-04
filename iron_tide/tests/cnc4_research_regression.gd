extends Node
const C = preload("res://scripts/rules/cnc4_commander.gd")
const Catalog = preload("res://scripts/rules/cnc4_commander_catalog.gd")
const A = preload("res://scripts/units/cnc4_gdi_abilities.gd")
const P = preload("res://scripts/rules/cnc4_player_powers.gd")
var failed := 0
var checks := 0
var count := 0

func check(ok: bool,label: String) -> void:
	checks += 1
	if not ok:
		failed += 1
		push_error(label)

func _ready() -> void:
	if not OS.get_user_data_dir().contains("CodexIronTideValidation"):
		get_tree().quit(2)
		return
	await get_tree().process_frame
	MetaProgress.cnc4_commander = {"GDI":{"xp":3160}}
	var stats := Catalog.stats()
	check(stats.playable_total == 106 and stats.total == 106 and stats.active == 36 and stats.playable_active == 36,"4 级授权进度")
	for role in ["offense","defense","support"]:
		BattleRequest.configure_skirmish("iron_tide",{"country":"GDI (C&C4)","enemy_country":"苏俄","map_layout":"coast","map_size":3200,"opening":"prebuilt","starting_funds":25000,"cnc4_crawler_class":role})
		var screen = load("res://scenes/battle.tscn").instantiate()
		add_child(screen)
		screen.process_mode = Node.PROCESS_MODE_DISABLED
		run_role(screen.battle,role)
		screen.queue_free()
		await get_tree().process_frame
	check(count == 15,"新增研发数量")
	print("GDI15 checks=",checks," failed=",failed," researched=",count)
	get_tree().quit(0 if failed == 0 else 1)

func run_role(w,role: String) -> void:
	w.paused = false
	var crawler = Cnc4Progression.find_crawler(w)
	var pos: Vector2 = crawler.global_position + Vector2(100,0)
	var enemy = w.spawn_unit("HTK","enemy",pos + Vector2(60,0))
	var actors := {}
	var jobs := []
	for row in C.rules().entitlements.values():
		if row.faction != "GDI" or row["class"] != C.class_key(w): continue
		var asset: String = row.asset
		if asset in C.PASSIVE_RESEARCH: jobs.append(asset)
		for id in ["jugg_mines","overcharge","dampen","electrolysis","mass_repair","armor_up"]:
			var key: String = "allied_cnc4_"+id
			if A.Native.REQUIRED[key] != asset: continue
			jobs.append(asset)
			var uid: String = {"jugg_mines":"JUGGERNAUT","overcharge":"HAMMERHEAD","dampen":"SPANNER","electrolysis":"CONDUCTOR","mass_repair":"ARCHANGEL","armor_up":"KODIAK"}[id]
			var u = w.spawn_unit("C4GDI_"+uid,"ally",pos)
			actors[key] = u
			var found := false
			for skill in u.skills:
				if skill.id == key: found = not A.info(u,skill).ready
			check(found,"技能栏研发前置 "+key)
			check(key in A.Native.slots(u.unit_id) and not A.use(u,key,pos),"研发前禁止 "+key)
	MetaProgress.cnc4_commander.GDI.xp = 3160
	C.side_state(w,"ally").points = 30
	check(C.upgrade_reason(w,"ally",jobs[0]).contains("Lv."),"等级限制 "+role)
	MetaProgress.cnc4_commander.GDI.xp = 1000000
	check(C.upgrade_reason(w,"ally",jobs[0]).contains("前置"),"前置限制 "+role)
	Cnc4Progression.set_tech_tier(w,"ally",3)
	var hp: float = crawler.max_hp
	var capacity := A.shield_max(crawler)
	for asset in jobs:
		var before: int = C.side_state(w,"ally").points
		check(C.research(w,"ally",asset),"研发 "+asset)
		w.allied_state = bytes_to_var(var_to_bytes(w.allied_state))
		C.tick_jobs(w,1.0)
		check(C.has_upgrade(w,"ally",asset) and not C.has_upgrade(w,"enemy",asset) and not C.research(w,"ally",asset) and C.side_state(w,"ally").points == before-1,"恢复、扣点及去重 "+asset)
		count += 1
	w.allied_state = bytes_to_var(var_to_bytes(w.allied_state))
	Cnc4Progression.sync_side_actors(w,"ally")
	for key in actors:
		var actor = actors[key]
		var ready := false
		for skill in actor.skills:
			if skill.id == key: ready = A.info(actor,skill).ready
		check(ready,"研发后技能栏可用 "+key)
		var old_hp: float = enemy.hp
		var slot: int = actor.skills.map(func(skill): return skill.id).find(key)
		check(slot >= 0 and actor.use_ability(slot,enemy.global_position) and not actor.use_ability(slot,enemy.global_position),"施放及冷却 "+key)
		match key:
			"allied_cnc4_jugg_mines": check(P._state(w).mines.size() == 4,"布雷")
			"allied_cnc4_overcharge": check(actor.special.get("cnc4_fire_rate",1.0) == 4.0,"狂暴")
			"allied_cnc4_dampen": check(enemy.special.get("cnc4_fire_rate",1.0) == 0.5 and actor.buff_value("cnc4_dampen") == 0,"抑制敌军")
			"allied_cnc4_electrolysis": check(enemy.hp < old_hp,"电解伤害")
			"allied_cnc4_mass_repair":
				actor.hp -= 150.0
				var damaged: float = actor.hp
				A.tick_research(actor,A._state(actor),2.0)
				check(actor.hp > damaged and actor.move_speed == 0,"固定重构")
			"allied_cnc4_armor_up":
				A.tick_research(actor,A._state(actor),0.1)
				check(not A.prepare_fire(actor,enemy) and actors.allied_cnc4_mass_repair.buff_value("cnc4_escort") > 0,"停火护航")
	match role:
		"offense":
			check(is_equal_approx(crawler.max_hp,hp+400.0),"复合装甲两级")
			var mcv = w.spawn_unit("C4GDI_MCV","ally",pos)
			Cnc4Progression.apply_to_unit(mcv)
			var speed: float = mcv._base_speed
			Cnc4Progression.apply_to_unit(mcv)
			check(is_equal_approx(mcv.special.cnc4_modifiers.SPEED,1.32) and is_equal_approx(speed,mcv._base_speed),"移动复合装甲速度不重复叠加")
			var tank = w.spawn_unit("C4GDI_MAMMOTH","ally",pos)
			P.on_unit_killed(w,tank)
			var n: int = w.units.size()
			P.tick(w,4.0)
			check(P.husks_of(w).size() == 1 and w.units.size() == n,"残骸脱战等待")
			P.tick(w,11.1)
			check(P.husks_of(w).is_empty() and w.units.size() == n+1,"残骸重启")
		"defense":
			check(A.shield_max(crawler) == capacity+1000.0,"增强护盾")
			var tower = w._place_building("C4GDI_CRYSTAL_SHIELD","ally",pos + Vector2(250,0),true)
			Cnc4Progression.apply_to_building(tower)
			check(A.shield_max(tower) == 1650.0,"后造水晶护盾塔")
			var ram = w.spawn_unit("C4GDI_ARMADILLO","ally",pos)
			ram.hull_angle = ram.global_position.angle_to_point(enemy.global_position)
			check(A.Native.reflect(ram,enemy,"cannon",10.0,0.1) and not A.Native.reflect(ram,enemy,"rocket",10.0,0.1),"反射护铲")
			check(A.Native.protect(ram,30.0,w) == 0.0,"部署防护矩阵")
			crawler.queue_free()
			w.spawn_unit("C4GDI_MCV_DEF","ally",pos)
			check(A.Native.protect(ram,30.0,w) == 0.0,"机动防护矩阵")
		"support":
			var jet = w.spawn_unit("C4GDI_THUNDERHEAD","ally",pos)
			# 前一轮电解已对共享目标造成伤害。用独立、满血的对地目标验证实际开火。
			var gravity_target = w.spawn_unit("C4GDI_HUNTER","enemy",pos+Vector2(180,0))
			var initial_hp: float = gravity_target.hp
			jet.attack_target = gravity_target
			jet._fire_shot(gravity_target,true)
			check(gravity_target.hp < initial_hp and gravity_target.buff_value("cnc4_lock") > 0.0,"重力锁定")
			P.side_state(w).energy = 0.0
			P.tick(w,30.0)
			check(is_equal_approx(P.side_state(w).energy,10.0),"充能电容器（30 秒 1 档 = 10 点）")
			var codec = preload("res://scripts/save/battle_snapshot.gd")
			var snapshot: Dictionary = bytes_to_var(var_to_bytes(codec.new().capture(w)))
			codec.new().restore(w,snapshot)
			var restored := false
			for unit in w.units:
				if unit.unit_id == "C4GDI_KODIAK":
					restored = A._state(unit).get("armor_mode",false) and A._cd_left(unit,"allied_cnc4_armor_up") > 0.0
			check(restored and C.has_upgrade(w,"ally","Upgrade_GDIAircraftFArmorUp"),"完整对局快照恢复姿态、冷却和研发")
