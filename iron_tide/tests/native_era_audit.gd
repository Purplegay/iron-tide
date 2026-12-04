extends "res://tests/allied_abilities_regression.gd"

const Voice = preload("res://scripts/core/native_voice_rules.gd")
const Native = preload("res://scripts/rules/native_combat.gd")
const Commander = preload("res://data/cnc4_commander.json")

func exercise_mode(mode: String) -> void:
	if mode == MatchRules.RA2: return
	setup_logistics_scene(mode, "苏俄")
	battle.water_rects = []
	battle.path_service.set_water([])
	if battle.fog != null:
		battle.fog.free()
		battle.fog = null
	var roster := {}
	for index in [GameData.unit_index, GameData.building_index]:
		for id in index:
			var data: Dictionary = index[id]
			var row := {"era": Voice.era(data), "seconds": GameData.ra2_build_time(data)}
			row.price = battle.production_price(data,"ally")
			row.production_1x = row.seconds / (BattleClock.NORMAL_SCALE * BattleClock.production_scale(data))
			for field in ["hp","cost","build_time","armor","ra2_armor","radius","speed","move","sight","native_vision","native_shroud","power","weapon","anti_air_weapon","elite_weapon","veteran","ability","abilities","skill","skills","tech_level","voice"]:
				if data.has(field): row[field] = data[field]
			roster[id] = row
			var bad := []
			for k in ["hp","cost","speed","radius","build_time","sight","native_vision","native_shroud","seconds","price","production_1x"]:
				if row.has(k) and (not is_finite(float(row[k])) or float(row[k]) < 0): bad.append(k)
			for slot in ["weapon","anti_air_weapon","elite_weapon"]:
				var w: Dictionary = row.get(slot,{})
				for k in ["range","cooldown","burst","burst_delay","aoe","min_range","projectile_speed"]:
					if w.has(k) and (not is_finite(float(w[k])) or float(w[k]) < 0): bad.append(slot+"."+k)
				if w.get("min_range",0) > w.get("range",0): bad.append(slot+".min_range")
			var yr: Dictionary = GameData.yr_baseline.entities.get(id,{})
			for k in ["hp","cost","ra2_armor","build_time_multiplier"]:
				if yr.has(k) and data.get(k) != yr[k]: bad.append([k,data.get(k),yr[k]])
			var ea: Dictionary = Commander.data.units.get(id,{})
			for k in ["hp","speed","build_time","sight"]:
				if ea.has(k) and data.get(k) != ea[k]: bad.append([k,data.get(k),ea[k]])
			var gun: Dictionary = ea.get("weapons",{}).get("primary",{})
			for k in ["damage","range"]:
				if gun.has(k) and data.get("weapon",{}).get(k) != gun[k]: bad.append([k,data.get("weapon",{}).get(k),gun[k]])
			check(bad.is_empty(),id+" 数值",bad)
	var out := FileAccess.open(output_dir.path_join("roster.json"),FileAccess.WRITE)
	out.store_string(JSON.stringify(roster,"  "))
	out.close()
	for id in Native.Rules.data:
		var r: Dictionary = Native.Rules.data[id]
		for key in r.get("expected",{}):
			check(roster[id].get(key) == r.expected[key],id+" "+key,[roster[id].get(key),r.expected[key]])
		if r.has("weapon") and not r.weapon.report.is_empty():
			check(not Ra2Sfx._resolved_spec(roster[id].weapon.report).files.is_empty(),id+" 开火音效")
		check(roster.get(id,{}).get("native_vision") == r.vision and roster[id].native_shroud == r.shroud,id+" 视野")
	# 独立验证全部 GDI 主副武器与表现配置的映射，无须创建 GPU 舞台。
	var profiles: Dictionary = preload("res://scripts/units/cnc4_attack_profiles.gd").WEAPONS
	check(profiles.size() == 53,"GDI 攻击配置总数",profiles.size())
	for key in profiles:
		var profile: Dictionary = profiles[key]
		var id: String = profile.id
		var data: Dictionary = GameData.unit_index.get(id,GameData.building_index.get(id,{}))
		var owner
		if GameData.unit_index.has(id):
			owner = Unit.new()
			owner.unit_id = id
		else:
			owner = Building.new()
			owner.building_id = id
		var w: Dictionary = data.get("weapon",{})
		if key.ends_with("/GDICommandoCannonWeapon"): w = w.get("cnc4_paired_weapon",{})
		elif data.has("cnc4_machine_gun") and key.get_slice("/",1) == data.cnc4_machine_gun.name: w = data.cnc4_machine_gun
		elif data.has("cnc4_secondary_weapon") and key.get_slice("/",1) == data.cnc4_secondary_weapon.name: w = data.get("cnc4_secondary_weapon",{})
		check(Cnc4GdiFx.attack_profile(owner,w) == profile and not profile.Vehicle.is_empty() and not profile.FactionStructure.is_empty() and not profile.Infantry.is_empty(),key,w.get("name"))
		owner.free()
	var catalog: Dictionary = Voice.Catalog.data
	for key in catalog.sounds.entries:
		var clip = Ra2Sfx._stream(catalog.sounds.entries[key].file)
		check(clip != null and clip.get_length() > 0 and clip.resource_path == catalog.sounds.entries[key].file,key)
	for id in catalog.voices:
		var data: Dictionary = GameData.unit_index.get(id,GameData.building_index.get(id,{}))
		for event in catalog.voices[id]:
			check(not Ra2Sfx._resolved_spec(Ra2Sfx.voice_id(data,event)).files.is_empty(),id+" "+event)
	var p := Vector2(1550,1550)
	var tank = actor("R3APOC","ally",p)
	var hunter = actor("C4GDI_HUNTER","ally",p+Vector2(200,0))
	var rhino = actor("HTNK","ally",p+Vector2(400,0))
	tank.special.soviet_mode = true
	check(tank.command_voice_kind("attack") == "attack_special","天启磁力模式口令")
	tank.attack_move = true
	check(tank.command_voice_kind("move") == "move_attack","移动攻击口令")
	tank.receive_hit(1)
	check(tank.command_voice_kind("select") == "select_under_fire","受击口令")
	Ra2Sfx.stop_all()
	var before := Ra2Sfx.a_voice_plays
	check(battle._play_group_voice([tank,hunter,rhino],"select",0) and Ra2Sfx.a_voice_plays == before+1,"混编只响应一次")
	for a in [tank,hunter]:
		for event in ["select","created"]:
			check(Ra2Sfx.play_voice(a.data,event,Vector2.INF,0),a.unit_id+" "+event)
	for lane in ["ra3/command","cnc4/command","ra3/created","cnc4/created"]:
		check(Ra2Sfx._native_channels.has(lane) and Ra2Sfx._native_channels[lane].playing,lane)
	Ra2Sfx.stop_all()
	for c in Ra2Sfx._native_channels.values(): check(not c.playing,"停止语音")
	for side in ["ra3_soviet","gdi"]:
		check(Ra2Sfx.play_eva("EVA_UnitLost",side,0) and Ra2Sfx._eva_player.stream.resource_path.begins_with("res://assets/"+Voice.eva_family(side)+"/"),side+" EVA")
		Ra2Sfx.stop_all()
	var cons: Dictionary = roster.R3S_CONS.weapon
	check(cons.damage == 5 and cons.range == 225 and cons.burst == 3 and is_equal_approx(cons.cooldown,0.7),"动员兵")
	check(is_equal_approx(roster.R3S_HAMMER.weapon.cooldown,0.8),"铁锤")
	check(not roster.R3S_FROG.weapon.ra2_ag and roster.R3S_FROG.weapon.ra2_aa,"牛蛙")
	check(not roster.R3S_MINER.has("weapon"),"矿车")
	var hw: Dictionary = hunter.data.weapon
	check(hw.range == 250 and hw.damage == 39 and hw.cooldown == 3 and hunter.sight == 500 and Native.acquisition(hunter) == 300,"猎手")
	battle.selected_units = [rhino,hunter,tank]
	battle.guard_selected()
	check(Ra2Sfx._native_channels["cnc4/command"].get_meta("voice_id") == Voice.voice_id(hunter.data,"guard"),"混编警戒只选有对应口令的单位")
	battle.selected_units.clear()
	var crawler = actor("C4GDI_MCV","ally",p+Vector2(600,0))
	crawler.hp = crawler.max_hp * 0.4
	check(crawler.command_voice_kind("select") == "select_damaged","爬行者重伤选择")
	crawler.hp = crawler.max_hp
	check(crawler.command_voice_kind("select") == "select","修复后恢复普通选择")
	var miner = actor("R3S_MINER","ally",p+Vector2(500,400))
	Ra2Sfx.stop_all()
	var alerts := Ra2Sfx.a_eva_plays
	miner.receive_hit(1,"radiation",{"protocol_side":"ally"})
	check(Ra2Sfx.a_eva_plays == alerts and miner.native_hurt_voice_left == 0,"友方协议不误报遇袭")
	miner.receive_hit(1,"radiation",{"protocol_side":"enemy"})
	check(Ra2Sfx.a_eva_plays == alerts+1 and miner.native_hurt_voice_left > 0,"敌方协议仍提示矿车遇袭")
	Ra2Sfx.stop_all()
	var drone = actor("R3S_DRONE","ally",p+Vector2(0,250))
	var gi = actor("E1","enemy",drone.position+Vector2(65,0))
	var host = actor("MTNK","enemy",drone.position+Vector2(35,0))
	check(drone._weapon_for_target(gi).range == 75 and drone._weapon_for_target(host).range == 37.5,"机器人分目标判定")
	check(drone._weapon_target_valid(gi) and drone._weapon_target_valid(host),"两种目标都在有效距离")
	drone._fire_shot(gi)
	check(gi.hp <= 0,"机器人对步兵使用独立伤害")
	drone._fire_shot(host)
	check(host.special.get("parasite") == drone,"机器人附着载具")
	preload("res://scripts/units/soviet_advanced.gd").burrow_tick(host,0.01)
	check(host.hp < host.max_hp and host.special.parasite_timer == 2.0,"寄生按独立周期扣血")
	var recruit = actor("R3S_CONS","ally",p+Vector2(0,400))
	recruit.data = recruit.data.duplicate(true)
	recruit.data.erase("native_vision")
	recruit.data.weapon.range = 999
	recruit.weapon = recruit.data.weapon.duplicate(true)
	recruit.hp = 30
	var codec = preload("res://scripts/save/battle_snapshot.gd").new()
	var snapshot = codec.capture(battle)
	codec.restore(battle,snapshot)
	recruit = battle.units.filter(func(a): return a.unit_id == "R3S_CONS")[0]
	check(recruit.weapon.range == 225 and recruit.hp == 30,"旧档只校正规则，保留受损生命")
	screen.free()
	await get_tree().process_frame
