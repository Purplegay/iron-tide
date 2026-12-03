extends Node

var failed := 0
var checks := 0

func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failed += 1
		push_error("FAIL " + label)

func _ready() -> void:
	await get_tree().process_frame
	BattleRequest.configure_skirmish("iron_tide", {"country":"GDI (C&C4)", "enemy_country":"GDI (C&C4)", "map_layout":"coast", "map_size":3200, "opening":"prebuilt", "fog_of_war":true})
	var screen = load("res://scenes/battle.tscn").instantiate()
	add_child(screen)
	await get_tree().process_frame
	await get_tree().process_frame
	var w = screen.battle
	Cnc4GdiFx._allow_headless_layer = true
	for id in ["C4GDI_ENGINEER","C4GDI_DOZER","C4GDI_SPANNER","C4GDI_ARCHANGEL"]:
		var pos := Vector2(1550, 1500)
		var u = w.spawn_unit(id, "ally", pos)
		var t = w.spawn_unit("C4GDI_HUNTER", "ally", pos + Vector2(65, 0))
		t.hp = t.max_hp - 100
		var before := float(t.hp)
		var action := AlliedAbilities.default_order(u, t)
		check(action == "allied_repair", id + " 指定维修")
		var aircraft = w.spawn_unit("C4GDI_ORCA", "ally", pos + Vector2(0, -60))
		aircraft.hp -= 20
		check(AlliedAbilities.can_order(u, aircraft, "allied_repair") == bool(u.weapon.ra2_aa), id + " 空中目标限制")
		aircraft.hp = aircraft.max_hp
		aircraft.queue_free()
		u._physics_process(1.0/60.0)
		print("REPAIR_CHECK ", id, " hp=", before, " -> ", t.hp, " action=", action)
		check(t.hp > before, id + " 自动回血")
		check(int(u.special.get("cnc4_fire_seq", 0)) > 0, id + " 专用光束")
		check(t.hp == before + u.weapon.damage, id + " 首次维修量")
		var found := false
		var native_hit := false
		var initial_hit := Effects.hit_position(t)
		for beam in Cnc4GdiFx._layer().get_children():
			if beam is Cnc4GdiFx.Cnc4FlipSprite and beam.curves == Cnc4GdiFx.Attack.PARTICLES.HealingBeamHit and beam.position.is_equal_approx(initial_hit):
				native_hit = true
			if beam is Cnc4GdiFx.Cnc4LaserNode and beam.anchor_actor_id == u.get_instance_id() and beam.repair_target_id == t.get_instance_id():
				check(beam._tex1 == Cnc4GdiFx._tex("FXGDIHealingBeam") and beam._mat.get_shader_parameter("tex2") == Cnc4GdiFx._tex("FXLaserOverlay"), id + " 原版双贴图")
				u.position += Vector2(5, 2)
				t.position += Vector2(14, 4)
				beam._process(0.01)
				found = beam._sight_from == u.global_position and beam._sight_to == t.global_position and (beam.global_position + beam._world_delta).is_equal_approx(Effects.hit_position(t))
		check(found, id + " 光束两端跟随")
		check(native_hit, id + " 原版命中粒子")
		var other = w.spawn_unit("C4GDI_HUNTER", "ally", pos + Vector2(0, 75))
		other.hp -= 100
		w.selected_units.clear()
		w.selected_units.append(u)
		w._issue_order(other.global_position)
		check(u.special.get("action") == "allied_repair" and u.special.get("target") == other, id + " 战场右键指令")
		var prior := float(other.hp)
		u._physics_process(0.02)
		check(other.hp == prior, id + " 共享冷却")
		Cnc4GdiAbilities.tick(u, 1.01)
		check(other.hp == prior + u.weapon.damage, id + " 指定优先且只回一次")
		check(t.hp == before + u.weapon.damage * (2 if id == "C4GDI_ARCHANGEL" else 1), id + " 多目标规则")
		t.hp = t.max_hp
		other.hp = other.max_hp - 1
		Cnc4GdiAbilities.tick(u, 1.01)
		u._physics_process(0.02)
		var seq := int(u.special.cnc4_fire_seq)
		Cnc4GdiAbilities.tick(u, 1.01)
		check(other.hp == other.max_hp and not u.special.has("action") and u.special.cnc4_fire_seq == seq, id + " 满血停止")
		other.side = "enemy"
		other.hp -= 10
		check(not AlliedAbilities.can_order(u, other, "allied_repair"), id + " 排除敌军")
		other.side = "ally"
		other.hp = other.max_hp
		if id == "C4GDI_ENGINEER":
			var bld = w._place_building("C4GDI_GUARDIAN", "ally", pos + Vector2(310, 0), true, false)
			bld.hp -= 100
			var hp0 := float(bld.hp)
			check(u.order_interaction("allied_repair", bld, false), "指定友军建筑")
			var dist: float = u.position.distance_to(bld.position)
			for i in 3: await get_tree().physics_frame
			check(bld.hp == hp0 and u.position.distance_to(bld.position) < dist, "超距靠近且不提前回血")
			for i in 180:
				await get_tree().physics_frame
				if bld.hp > hp0: break
			print("REPAIR_CHECK building ", hp0, " -> ", bld.hp, " positions=", u.position, bld.position, " reach=", Cnc4GdiAbilities.repair_range(u,bld), " action=",u.special.get("action"), " speed=",u.velocity)
			check(bld.hp == hp0 + 1.25 * u.weapon.damage, "进入范围后修建筑")
			bld.hp = bld.max_hp
			bld.queue_free()
		u.queue_free()
		t.queue_free()
		other.queue_free()
		await get_tree().process_frame
	_check_attack_variants(w)
	await _check_parasite_cleanse(w)
	Cnc4GdiFx._allow_headless_layer = false
	print("REPAIR_SUMMARY checks=", checks, " failed=", failed)
	get_tree().quit(1 if failed else 0)


func _check_attack_variants(w) -> void:
	var pos := Vector2(1550,1500)
	var sand = w.spawn_unit("C4GDI_SANDSTORM","ally",pos)
	var target = w.spawn_unit("C4GDI_HUNTER","enemy",pos + Vector2(100,0))
	var layer := Cnc4GdiFx._layer()
	sand.weapon = sand.weapon.duplicate(true)
	for on in [false, true, false]:
		sand.weapon.cnc4_storm = on
		var first := layer.get_child_count()
		Cnc4GdiFx.fire_unit(sand, target, sand._weapon_muzzle(), 0)
		var storm := false
		var standard := false
		for i in range(first,layer.get_child_count()):
			var fx = layer.get_child(i)
			if fx is Cnc4GdiFx.Cnc4FlipSprite:
				if fx.curves == Cnc4GdiFx.Attack.PARTICLES.GDIRocketMissileStormFire_Fire: storm = true
				if fx.curves == Cnc4GdiFx.Attack.PARTICLES.GDIRocketMediumFire_FireB: standard = true
		check(storm == on and standard != on, "沙暴模式切换 " + str(on))
	var mast = w.spawn_unit("C4GDI_MASTODON","ally",pos)
	Cnc4GdiAbilities.trigger_mastodon_sweep(mast,target.position)
	Cnc4GdiAbilities._state(mast).sec_rocket_cd = 10.0
	var count: int = w.projectiles_root.get_child_count()
	for i in 3:
		var start := layer.get_child_count()
		Cnc4GdiAbilities._tick_mastodon_combat(mast,0.23)
		check(layer.get_child_count() > start and int(mast.special.get("cnc4_fire_seq",0)) == i+1, "乳齿象后续炮口 " + str(i+1))
		check(w.projectiles_root.get_child_count() == count+i+1, "每段只生成一枚弹体")
	sand.queue_free()
	target.queue_free()
	mast.queue_free()


func _check_parasite_cleanse(w) -> void:
	await get_tree().process_frame
	var SovietWeapons = preload("res://scripts/units/soviet_advanced.gd")
	var base_pos := Vector2(1550, 1500)
	for eng_id in ["C4GDI_ENGINEER", "C4GDI_DOZER"]:
		# 1) 满血但被 YR 恐怖机器人寄生：可显示维修光标、右键指定超距接近并清理、播放销毁特效与死亡语音
		var eng = w.spawn_unit(eng_id, "ally", base_pos)
		var host = w.spawn_unit("C4GDI_HUNTER", "ally", base_pos + Vector2(280, 0))
		var drone = w.spawn_unit("DRON", "enemy", host.position)
		var drone_weapon: Dictionary = drone.weapon.duplicate(true)
		SovietWeapons.contact(drone, host)
		host.special.parasite_timer = 9.0
		check(host.special.get("parasite") == drone and host.hp == host.max_hp, eng_id + " 满血载体已寄生")
		check(AlliedAbilities.default_order(eng, host) == "allied_repair", eng_id + " 满血寄生载体允许维修指令")
		w.selected_units.clear()
		w.selected_units.append(eng)
		check(w.command_cursor.resolve(host.global_position) == "repair", eng_id + " 满血寄生载体显示维修光标")
		var die_sound := Ra2Sfx.voice_id(drone.data, "die")
		Ra2Sfx._voice_lock.erase(die_sound)
		w._issue_order(host.global_position)
		check(eng.special.get("action") == "allied_repair" and eng.special.get("target") == host, eng_id + " 右键下发清理指令")
		for i in 220:
			await get_tree().physics_frame
			if not host.special.has("parasite"):
				break
		var fx_at_host := get_tree().get_nodes_in_group("yr_death_effects").filter(func(f): return not f.retiring and f.global_position.is_equal_approx(host.art_center()))
		check(not host.special.has("parasite") and (not is_instance_valid(drone) or drone.is_queued_for_deletion()), eng_id + " 超距接近后清除寄生恐怖机器人")
		check(fx_at_host.size() >= 1 and Ra2Sfx._voice_lock.has(die_sound), eng_id + " 清除播放恐怖机器人销毁特效与死亡语音")
		eng._physics_process(0.02)
		check(not eng.special.has("action"), eng_id + " 满血清理完毕自动结束维修指令")
		# 2) 自动扫描优先清理被 RA3 恐怖机器人寄生的友军，而非先修普通轻伤友军
		var lightly_hurt = w.spawn_unit("C4GDI_HUNTER", "ally", eng.position + Vector2(-70, 0))
		lightly_hurt.hp = lightly_hurt.max_hp - 50.0
		var r3_host = w.spawn_unit("C4GDI_HUNTER", "ally", eng.position + Vector2(70, 0))
		r3_host.hp = r3_host.max_hp - 40.0
		var r3_drone = w.spawn_unit("R3S_DRONE", "enemy", r3_host.position)
		SovietWeapons.contact(r3_drone, r3_host)
		check(r3_host.special.get("parasite") == r3_drone, eng_id + " RA3 恐怖机器人已寄生")
		var hurt_before := float(lightly_hurt.hp)
		var r3_before := float(r3_host.hp)
		Cnc4GdiAbilities.tick(eng, 1.05)
		check(not r3_host.special.has("parasite") and (not is_instance_valid(r3_drone) or r3_drone.is_queued_for_deletion()), eng_id + " 自动维修优先清除 RA3 寄生")
		check(r3_host.hp > r3_before and lightly_hurt.hp == hurt_before, eng_id + " 优先清理寄生目标同时回血")
		# 3) 满血但带残留撕裂 hunt_tears 也能识别并清理
		host.hp = host.max_hp
		host.position = eng.position + Vector2(80, 0)
		host.special["progression_v2"] = {"hunt_tears": [{"owner": null, "side": "enemy", "weapon": drone_weapon, "bonus": {}, "elapsed": 0.0, "ticks": 0}]}
		check(AlliedAbilities.can_order(eng, host, "allied_repair"), eng_id + " 识别满血残留撕裂")
		Cnc4GdiAbilities.tick(eng, 1.05)
		check(not host.special.get("progression_v2", {}).has("hunt_tears"), eng_id + " 清除残留撕裂")
		for node in [eng, host, lightly_hurt, r3_host]:
			if is_instance_valid(node): node.queue_free()
		await get_tree().process_frame
	# 4) 非工程师 C&C4 治疗单位（扳手、大天使）只修血、不清理恐怖机器人
	for healer_id in ["C4GDI_SPANNER", "C4GDI_ARCHANGEL"]:
		var healer = w.spawn_unit(healer_id, "ally", base_pos)
		var host = w.spawn_unit("C4GDI_HUNTER", "ally", base_pos + Vector2(60, 0))
		var drone = w.spawn_unit("DRON", "enemy", host.position)
		SovietWeapons.contact(drone, host)
		host.special.parasite_timer = 9.0
		check(not AlliedAbilities.can_order(healer, host, "allied_repair"), healer_id + " 不锁定满血寄生载体")
		host.hp = host.max_hp - 60.0
		var before_hp := float(host.hp)
		Cnc4GdiAbilities.tick(healer, 1.05)
		check(host.hp > before_hp and host.special.get("parasite") == drone and not drone.is_queued_for_deletion(), healer_id + " 仅修复生命不清除寄生")
		SovietWeapons.cleanse(host, false)
		healer.queue_free()
		host.queue_free()
		await get_tree().process_frame
