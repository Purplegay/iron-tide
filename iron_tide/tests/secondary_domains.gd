extends "res://tests/allied_abilities_regression.gd"

func exercise_mode(mode: String) -> void:
	if mode != MatchRules.EXTENDED: return
	setup_logistics_scene(mode,"美国")
	for node in battle.units + battle.buildings: remove_actor(node)
	if battle.fog != null:
		battle.fog.free()
		battle.fog = null
	var pos := Vector2(1100,1000)
	var ground = actor("HTNK","enemy",pos+Vector2(150,0))
	var air = actor("ZEP","enemy",pos+Vector2(120,0))
	var jet = actor("C4GDI_THUNDERHEAD","ally",pos)
	check(not jet.is_air_target() and jet.attack_domain_valid(ground) and not jet.attack_domain_valid(air,true),"雷暴出生只能对地")
	var air_hp: float = air.hp
	Cnc4GdiAbilities.damage_laser_line(jet,ground,ground.global_position,jet.weapon,{})
	check(air.hp == air_hp,"对地激光穿过空中投影不造成伤害")
	var initial_speed: float = jet.base_speed
	jet.attack_target = ground
	jet.attack_ordered = true
	jet.special.cnc4_preattack_ready = true
	check(jet.use_ability(UnitSkillLayout.index(jet,0)),"雷暴 Q 起飞")
	check(jet.attack_target == null and not jet.special.has("cnc4_preattack_ready"),"切换清除目标与蓄力")
	check(jet.collision_layer == 8 and jet.is_in_group("air_units") and not jet.is_in_group("ground_units"),"起飞切换碰撞层")
	check(jet.is_air_target() and jet.attack_domain_valid(air) and not jet.attack_domain_valid(ground,true),"制空只能对空")
	Cnc4GdiAbilities.tick(jet,5.1)
	check(Cnc4GdiAbilities.use(jet,"allied_cnc4_thunder_mode"),"雷暴着陆")
	check(not jet.attack_domain_valid(air) and not jet.attack_domain_valid(ground),"着陆中停火")
	Cnc4GdiAbilities.tick(jet,1.2)
	check(not jet.is_air_target() and jet.attack_domain_valid(ground) and not jet.attack_domain_valid(air),"着陆后只能对地")
	check(is_equal_approx(jet.base_speed,initial_speed),"空地切换不重复换算移动速度")
	check(jet.collision_layer == 1 and jet.is_in_group("ground_units") and not jet.is_in_group("air_units"),"落地恢复碰撞层")
	jet.fire_stance = "free"
	jet._refresh_target()
	check(jet.attack_target==ground,"混合目标中雷暴自动选择地面")
	var pal = actor("C4GDI_PALADIN","ally",pos)
	check(pal.attack_domain_valid(ground) and pal.attack_domain_valid(air),"主激光")
	check(Cnc4GdiAbilities.use(pal,"allied_cnc4_paladin_pd"),"反导开启")
	check(not pal.attack_domain_valid(ground,true) and not pal.attack_domain_valid(air,true),"反导时主激光停火")
	var bomb := Projectile.new()
	var missile := Projectile.new()
	var firehawk: Dictionary = GameData.get_unit("C4GDI_FIREHAWK")
	var hostile = actor("C4GDI_FIREHAWK","enemy",pos+Vector2(180,0))
	bomb.setup(pos,jet,firehawk.weapon,10.0,{},"enemy",hostile)
	missile.setup(pos,pal,firehawk.cnc4_secondary_weapon,10.0,{},"enemy",hostile)
	battle.projectiles_root.add_child(bomb)
	battle.projectiles_root.add_child(missile)
	Cnc4GdiAbilities.tick(pal,0.8)
	check(missile.is_queued_for_deletion() and not bomb.is_queued_for_deletion(),"只拦截可选中导弹，不拦截炸弹")
	bomb.free()
	remove_actor(hostile)
	air.hp=20000
	air.max_hp=20000
	for uid in ["MAMMOTH","MASTODON","FIREHAWK","KODIAK","HAMMERHEAD"]:
		var gun = actor("C4GDI_"+uid,"ally",pos)
		check(not CombatMath.can_hit_air(gun.weapon) or uid=="HAMMERHEAD",uid+" 主炮目标层")
		check(gun.attack_domain_valid(air) and gun.attack_domain_valid(ground),uid+" 整体可兼顾空地")
		check(gun.data.has("cnc4_secondary_weapon"),uid+" 有独立副炮")
		gun.fire_stance = "free"
		gun.attack_target = air
		gun.attack_ordered = true
		if uid == "FIREHAWK": ground.global_position = air.global_position
		var hp_before: float = ground.hp
		var before: float = air.hp
		var ammo := Cnc4GdiAbilities.clip_ammo(gun)
		Cnc4GdiAbilities.tick(gun,0.02)
		var count := 0
		for shot in battle.projectiles_root.get_children():
			if not shot is Projectile or shot.shooter() != gun: continue
			check(shot.target == air and shot.cnc4_visual.get("source") == gun.data.cnc4_secondary_weapon.name,uid+" 副炮实发")
			count += 1
			for frame in 50:
				if shot.is_queued_for_deletion(): break
				shot._physics_process(1.0/60.0)
		check(count == gun.data.cnc4_secondary_weapon.barrels and air.hp < before,uid+" 副炮命中",[count,before,air.hp])
		check(Cnc4GdiAbilities.clip_ammo(gun)==ammo,uid+" 主炮弹药独立")
		if uid != "HAMMERHEAD":
			gun._fire_shot(air,true)
			check(not gun.special.cnc4_ab.has("sweep_queue") and Cnc4GdiAbilities.clip_ammo(gun)==ammo,uid+" 禁止主炮越层")
		if uid == "MAMMOTH":
			gun.special.cnc4_crate_upgrade = true
			Cnc4GdiAbilities.tick(gun,0.11)
			var upgraded := 0
			for p in battle.projectiles_root.get_children():
				if p is Projectile and not p.is_queued_for_deletion() and p.shooter()==gun: upgraded += 1
			check(upgraded==2,"猛犸装备升级增加第二火箭舱",upgraded)
		if uid == "FIREHAWK":
			check(ground.hp == hp_before,"防空导弹爆炸不波及重叠地面目标")
			ground.global_position = pos+Vector2(150,0)
			Cnc4GdiAbilities.tick(gun,0.26)
			check(gun.special.cnc4_ab.get("rocket_rtb",false) and Cnc4GdiAbilities.clip_ammo(gun)==ammo,"火鹰导弹耗尽独立返航补充")
		if uid == "KODIAK":
			gun.special.cnc4_ab.armor_mode = true
			check(not gun.attack_domain_valid(air) and not gun.attack_domain_valid(ground),"科迪亚克机动停火")
		remove_actor(gun)
	_check_mounts(pos,air,ground)
	_check_crawlers(pos,air)
	_check_other_games(pos,air,ground)
	Cnc4GdiAbilities.tick(jet,5.1)
	check(Cnc4GdiAbilities.use(jet,"allied_cnc4_thunder_mode"),"读档前切制空")
	var codec = preload("res://scripts/save/battle_snapshot.gd").new()
	var saved: Dictionary = bytes_to_var(var_to_bytes(codec.capture(battle)))
	codec.restore(battle,saved)
	var seen := 0
	for u in battle.units:
		if u.unit_id=="C4GDI_THUNDERHEAD":
			check(u.is_air_target() and u.weapon.ra2_aa and not u.weapon.ra2_ag,"读档保留制空")
			seen += 1
		if u.unit_id=="C4GDI_PALADIN":
			check(Cnc4GdiAbilities.weapons_locked(u),"读档保留反导")
			seen += 1
	check(seen==2,"读档恢复两种形态")

func _check_other_games(pos,air,ground) -> void:
	for id in ["APOC","FLAKT","HTK","HYD","R3S_FLAK","YURIKO"]:
		var gun = actor(id,"ally",pos)
		for level in [0,2]:
			gun.veteran_level=level
			gun._refresh_veteran_bonuses(false)
			check(gun.attack_domain_valid(air) and CombatMath.can_hit_air(gun._weapon_for_target(air)),id+" 自动对空 "+str(level))
			check(gun._weapon_for_target(ground).name != gun._weapon_for_target(air).name,id+" 空地分武器")
		if id=="R3S_FLAK":
			preload("res://scripts/units/ra3_soviet_t1.gd").set_mode(gun,true)
			check(not gun.attack_domain_valid(air,true) and gun.attack_domain_valid(ground),"磁雷模式禁止对空")
		remove_actor(gun)
	var gat = actor("YTNK","ally",pos)
	for rank in [0,2]:
		gat.veteran_level = rank
		var levels: Array = gat.data.elite_stages if rank==2 else gat.data.stages
		for charge in [0,levels[0],levels[1]]:
			gat.special.gatling_charge=charge
			check(not CombatMath.can_hit_air(gat._weapon_for_target(ground)) and CombatMath.can_hit_air(gat._weapon_for_target(air)),"盖特机炮分层 "+str([rank,charge]))
	var walker = actor("R3REAPER","ally",pos)
	var soviet = preload("res://scripts/units/ra3_soviet.gd")
	for mount in soviet.ReaperFlight.Pose.definitions.grenade_mounts:
		check(not soviet.Split.covers(walker,air,mount),"收割者榴弹不对空")
	var gi = actor("GGI","ally",pos)
	check(not gi.attack_domain_valid(air),"重装大兵未部署不能防空")
	gi.set_deployed(true)
	check(gi.attack_domain_valid(air),"重装大兵部署后防空")
	var plane = actor("R3HARBINGER","ally",pos)
	var mounts = preload("res://scripts/units/ra3_gunship_mounts.gd")
	check(mounts.active(plane)==["side","rear"] and not plane.attack_domain_valid(air),"先锋炮艇默认炮位")
	check(Ra3Expansion.use(plane,Vector2.INF) and mounts.active(plane)==["front"] and not plane.attack_domain_valid(air),"先锋炮艇切换炮位")

func _check_crawlers(pos,air) -> void:
	var mobile = actor("C4GDI_MCV","ally",pos+Vector2(0,55))
	var support = actor("C4GDI_MCV_SUP","ally",pos+Vector2(0,95))
	var base = battle._place_building("C4GDI_CRAWLER","ally",pos+Vector2(0,145),true)
	var defense = battle._place_building("C4GDI_CRAWLER_DEF","ally",pos+Vector2(210,145),true)
	battle._update_power()
	for b in [base,defense]: b._process(4.0*BattleClock.NORMAL_SCALE)
	for tier in [2,3,2]:
		Cnc4Progression.set_tech_tier(battle,"ally",tier,false)
		check(not mobile.weapon.ra2_aa and not base.weapon.ra2_aa and not defense.weapon.ra2_aa,"爬行者主炮仅对地 T"+str(tier))
		check(mobile.attack_domain_valid(air)==(tier==3) and base._valid_weapon_target(air)==(tier==3) and not defense._valid_weapon_target(air),"爬行者副炮科技 T"+str(tier))
		if tier != 3: continue
		support.attack_target = air
		support.attack_ordered = true
		support.fire_stance = "free"
		var before := Cnc4GdiAbilities.clip_ammo(support)
		Cnc4GdiAbilities.tick(support,0.1)
		var hits := 0
		for p in battle.projectiles_root.get_children():
			if p is Projectile and p.shooter() == support and p.target == air: hits += 1
		check(hits == 1 and Cnc4GdiAbilities.clip_ammo(support) == before,"支援爬行者上炮独立防空",hits)
		check(not Cnc4GdiAbilities.prepare_fire(support,air),"支援爬行者下炮禁止对空")
		for gun in [mobile,base]:
			gun.attack_target=air
			if gun is Unit:
				gun.turret_angle = gun.global_position.angle_to_point(air.global_position)
				var slots = preload("res://scripts/units/cnc4_mounts.gd")
				gun.turret_angle += deg_to_rad(6.0)
				check(not slots.inside(gun,air,slots.ROCKET),"火箭舱不能越过父炮塔 5 度")
				gun.turret_angle -= deg_to_rad(6.0)
				check(slots.inside(gun,air,slots.ROCKET),"火箭舱与主炮对正可发射",slots.bearing(gun,air,slots.ROCKET))
				gun.attack_ordered=true
				Cnc4GdiAbilities.tick(gun,0.01)
			else: gun._process(0.02)
			var sources := []
			for p in battle.projectiles_root.get_children():
				if p is Projectile and p.shooter()==gun and p.target==air: sources.append(p.cnc4_visual.get("source",""))
			check(sources.has("GDICrawlerBRocketWeapon") and sources.has("GDICrawlerBMGWeapon") and not sources.has("GDICrawlerBCannonWeapon"),"进攻爬行者双副炮实发",sources)
	for gun in [mobile,base,defense,support]: remove_actor(gun)

func _check_mounts(pos,air,ground) -> void:
	var mounts = preload("res://scripts/units/cnc4_mounts.gd")
	var arch = actor("C4GDI_ARCHANGEL","ally",pos)
	arch.hull_angle = 0.0
	var beams := []
	for quadrant in 4:
		var point = actor("HTNK","ally",pos+Vector2.from_angle(-deg_to_rad(45.0+quadrant*90.0))*100.0)
		check(Cnc4GdiAbilities._beam_slot(arch,point,beams)==quadrant,"大天使独立光束扇区 "+str(quadrant))
		remove_actor(point)
	remove_actor(arch)
	var ship = actor("C4GDI_KODIAK","ally",pos)
	ship.hull_angle = 0
	ship.fire_stance = "free"
	ship.attack_ordered = false
	ship.attack_target = ground
	var left = actor("HTNK","enemy",pos+Vector2(0,-145))
	var right = actor("HTNK","enemy",pos+Vector2(0,150))
	var other = actor("ZEP","enemy",pos+Vector2(0,-160))
	check(mounts.inside(ship,left,mounts.MAIN[1]) and not mounts.inside(ship,right,mounts.MAIN[1]),"科迪亚克左炮非对称转角")
	check(mounts.inside(ship,right,mounts.MAIN[2]) and not mounts.inside(ship,left,mounts.MAIN[2]),"科迪亚克右炮非对称转角")
	Cnc4GdiAbilities.tick(ship,0.1)
	check(is_equal_approx(float(ship.special.mount_yaws.ATTACHGUN02_B_TURRET01),10.0),"主炮每秒转动 100 度",ship.special.mount_yaws)
	ship._fire_shot(ground,true)
	var seen := []
	for p in battle.projectiles_root.get_children():
		if p is Projectile and p.shooter()==ship:
			seen.append(p.target)
			var port := str(p.splinters.get("cnc4_muzzle_bone",""))
			check(port.begins_with("ATTACH") and "FXMUZZLE" in port,"弹体保留独立挂点",port)
	check(seen.has(ground) and seen.has(left) and seen.has(right),"三个主炮位实际分目标",seen.size())
	check(seen.has(air) and seen.has(other),"防空炮位分目标",seen.size())
	for unit in [ship,actor("C4GDI_MAMMOTH","ally",pos),actor("C4GDI_MASTODON","ally",pos),actor("R3S_SICKLE","ally",pos)]:
		var slots: Array = mounts.SICKLE if unit.unit_id == "R3S_SICKLE" else mounts.AUX[unit.unit_id]
		if unit.unit_id == "C4GDI_KODIAK": slots = slots + mounts.MAIN
		if DisplayServer.get_name() != "headless":
			var model = unit._ra3_model
			check(model != null,unit.unit_id+" 已创建原生骨架")
			if model != null:
				for slot in slots:
					if slot[4] != "":
						check(model.bone_indices.has(slot[4]) and model.turret_bones.has(model.bone_indices[slot[4]]),unit.unit_id+" 转轴 "+slot[4])
					for i in maxi(1,slot[6]):
						var key := mounts.port(slot,i)
						check(model.bone_indices.has(key) and model.bone_world(key).is_finite(),unit.unit_id+" 动态挂点 "+key)
		if unit.unit_id == "R3S_SICKLE":
			unit.hull_angle = 0
			unit.attack_target = ground
			unit.attack_ordered = false
			unit.fire_stance = "free"
			var before := [ground.hp,left.hp,right.hp]
			unit._fire_shot(ground,true)
			check(ground.hp < before[0] and left.hp < before[1] and right.hp < before[2],"镰刀前右左三个炮位独立命中",[before,ground.hp,left.hp,right.hp])
		remove_actor(unit)
	for unit in [left,right,other]: remove_actor(unit)
