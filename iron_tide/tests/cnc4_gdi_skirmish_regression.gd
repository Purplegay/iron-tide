extends Node

const ConstructionRepack = preload("res://scripts/world/construction_repack.gd")

var errors := 0

func verify(ok: bool, label: String) -> void:
	print("CNC4_GDI ", ok, " ", label)
	if not ok:
		errors += 1

func _ready() -> void:
	await get_tree().process_frame

	var original_commander := MetaProgress.cnc4_commander.duplicate(true)
	var commander = Cnc4Progression.Commander
	var grants := {}
	var entitlements: Dictionary = commander.rules().entitlements
	var level_two := ""
	for eid in entitlements:
		if entitlements[eid].faction == "GDI":
			grants[eid] = true
			if int(entitlements[eid].level) == 2: level_two = eid
	MetaProgress.cnc4_commander = {"GDI":{"xp":999,"grants":{}}}
	verify(commander.level() == 1 and not commander.owned(level_two),"等级阈值前二级授权未激活")
	MetaProgress.cnc4_commander.GDI.xp = 1000
	verify(commander.level() == 2 and commander.owned(level_two),"达到等级阈值后二级授权自动激活，无需手动领取")
	MetaProgress.save()
	MetaProgress.cnc4_commander.clear()
	MetaProgress.load_save()
	verify(commander.level()==2 and commander.owned(level_two),"隔离存档重新加载后按经验自动恢复激活状态")
	MetaProgress.cnc4_commander = {"GDI":{"xp":1000000,"grants":grants}}
	# 1. 大厅可选 GDI (C&C4)
	var lobby = load("res://scenes/lobby.tscn").instantiate()
	add_child(lobby)
	verify(lobby._cnc4_cmd.selected==0,"遭遇战默认使用 C&C4 原版指令")
	for control in [lobby._country_opt, lobby._enemy_opt]:
		verify(range(control.item_count).any(func(i): return control.get_item_text(i) == "GDI (C&C4)"), "大厅可选 GDI (C&C4)")
	lobby.queue_free()
	await get_tree().process_frame

	# 2. GDI 遭遇战预建开局（默认进攻系 offense）
	BattleRequest.configure_skirmish("iron_tide", {
		"cnc4_legacy_commands":true,
		"country": "GDI (C&C4)",
		"enemy_country": "GDI (C&C4)",
		"map_layout": "coast",
		"map_size": 3200,
		"starting_funds": 25000,
		"opening": "prebuilt",
		"fog_of_war": false,
		"cnc4_crawler_class": "offense",
	})
	var screen = load("res://scenes/battle.tscn").instantiate()
	add_child(screen)
	await get_tree().process_frame
	var w = screen.battle
	var hud = screen.hud

	verify(w.roster_faction("ally") == "gdi" and w.roster_faction("enemy") == "gdi", "双方阵营为 gdi")
	verify(w.cnc4_crawler_class == "offense", "进攻系开局职业标记正确")
	verify("C4GDI_CRAWLER" in w.owned_building_ids("ally"), "玩家进攻系开局拥有进攻爬行者基地")
	verify(w.has_gdi_crawler("enemy"), "敌方 AI 开局拥有爬行者基地")
	verify(w.units.filter(func(u): return u.side == "ally" and u.unit_id == "C4GDI_TROOPER").size() >= 2, "进攻系开局拥有 2 名区域装甲兵")

	# 3. 全部 12 个对象资产、图标、动画剪辑（含过渡动画 BATA/ABTA/ACLA/DCLA）与音频真实加载核验
	var expected_clips := {
		"C4GDI_CRAWLER": ["BLDA", "UT1", "IDLA", "UT1_DOPN"],
		"C4GDI_MCV": ["DPLY", "IDLA", "MOVA", "MOVD", "TRNL", "TRNR", "DIEA", "DIEB"],
		"C4GDI_CRAWLER_DEF": ["BLDA", "UT1", "IDLA", "UT1_DOPN"],
		"C4GDI_MCV_DEF": ["DPLY", "IDLA", "MOVA", "TRNL", "TRNR"],
		"C4GDI_CRAWLER_SUP": ["BLDA", "UT1", "IDLA", "UT1_DOPN"],
		"C4GDI_MCV_SUP": ["AIDA", "AIDD", "DPLY"],
		"C4GDI_GUARDIAN": ["BLDA", "ATKA"],
		"C4GDI_MISSILE": ["BLDA", "AIDA"],
		"C4GDI_TROOPER": ["BIDA", "AIDA", "BATA", "ABTA", "AIFA", "AIFB", "BIFA", "BIFB", "RUNA", "ATKA", "JMP1", "JMP2", "JMP3", "DIEA", "DIEB", "DIEC"],
		"C4GDI_HUNTER": ["IDLA", "MOVA"],
		"C4GDI_TITAN": ["BIDA", "AIDA", "AIDB", "BATA", "BATB", "DSEL", "DSELB", "ABTA", "AIFA", "AIFB", "AIFC", "BIFA", "BIFB", "BLDA", "RUNA", "RUNB", "RUNC", "RUND", "ATKA", "EMPA", "TRNL", "TRNR", "DIEA", "DIEB", "DIEC"],
		"C4GDI_ORCA": ["AIDA", "AIDD", "ATKA", "MOVA", "MOVD", "ACLA", "DCLA", "TKFA", "LNDA", "TRNL", "TRNR"],
	}
	for id in expected_clips.keys():
		var cameo := GameData.ra2_cameo_path(id)
		verify(ResourceLoader.exists(cameo), "图标资源存在 " + id)
		var def: Dictionary = GameData.get_building(id) if GameData.is_building(id) else GameData.get_unit(id)
		var folder := str(def.get("cnc4_model", ""))
		verify(AssetIO.has_json(folder + "skin.json") and AssetIO.has_json(folder + "animations.json"), "3D 模型与动画存在 " + id)
		var anim_doc: Dictionary = AssetIO.load_json(folder + "animations.json", {})
		for ck in expected_clips[id]:
			verify(anim_doc.has(ck) and not anim_doc[ck].channels.is_empty(), "骨骼动画剪辑完整 %s:%s" % [id, ck])
		var voice_map: Dictionary = def.get("voice", {})
		verify(not voice_map.is_empty(), "音频映射非空 " + id)
		for vk in voice_map:
			var spec_id := str(voice_map[vk])
			var sfiles: Array = GameData.ra2_sound_files(spec_id)
			verify(not sfiles.is_empty(), "音频规格有文件 %s.%s=%s" % [id, vk, spec_id])
			if not sfiles.is_empty():
				var spath := GameData.ra2_sfx_path(str(sfiles[0]))
				verify(ResourceLoader.exists(spath), "WAV 路径可加载 %s -> %s" % [spec_id, spath])
		var wpn: Dictionary = def.get("weapon", {})
		if not wpn.is_empty():
			var rep := str(wpn.get("report", ""))
			verify(not GameData.ra2_sound_files(rep).is_empty(), "武器开火音效可解析 %s:%s" % [id, rep])
			verify(not str(wpn.get("cnc4_fx", "")).is_empty(), "专属攻击特效已配置 " + id)
	var plays0: int = Ra2Sfx.a_plays
	var ok_v1 := Ra2Sfx.play_voice(GameData.get_unit("C4GDI_TITAN"), "select", Vector2.INF, 0)
	var ok_w1 := Ra2Sfx.play_weapon(GameData.get_unit("C4GDI_TITAN").weapon, Vector2.INF)
	var ok_b1 := Ra2Sfx.play_voice(GameData.get_building("C4GDI_CRAWLER"), "door_open", Vector2.INF, 0)
	verify(ok_v1 and ok_w1 and ok_b1 and Ra2Sfx.a_plays >= plays0 + 3, "Ra2Sfx 实际播放语音/激光/开门音成功 (plays %d -> %d)" % [plays0, Ra2Sfx.a_plays])
	verify(VehicleTracks.TRACKED_SET.has("C4GDI_HUNTER") and VehicleTracks.TRACKED_SET.has("C4GDI_TITAN") and VehicleTracks.TRACKED_SET.has("C4GDI_MCV") and VehicleTracks.TRACKED_SET.has("C4GDI_MCV_DEF"), "履带与车辙注册完整（含防御爬行者）")
	for fx_tex in ["FXGDILaser", "FXEnergyBeam", "FXGDILaser_Secondary", "FXGDILaser_Veteran", "FXGDILaser_Veteran_Secondary", "FXRailDistort02", "FXObeliskLaser", "FXLaserOverlay", "FXGDICannon", "FXGDICannon_Veteran", "FXGDICannonFlash", "FXGDICannonFlash_5x5", "FXMissileStreak", "FXPropaneBlast_6x6_02", "FXFlamesOrange_6x6", "FXFlamesBlue_6x6", "FXArtilleryBlast02_6x6", "FXLenzFlare01", "FXLenzFlare04", "FXEmbersLight_Blue", "FXSonicShockwave", "FXRing01", "FXTracerGDI", "FXTracerGDIAPAmmoHeroic"]:
		verify(ResourceLoader.exists("res://assets/cnc4/gdi/fx/" + fx_tex + ".png"), "原版 FX 贴图可加载 " + fx_tex)
	for dmg_pair in [["C4GDI_CRAWLER", "GUX_CrawlerB_DMG.png"], ["C4GDI_MCV", "GUX_CrawlerB_DMG.png"], ["C4GDI_GUARDIAN", "GSL_StructureC_DMG.png"], ["C4GDI_MISSILE", "GSL_StructureD_DMG.png"], ["C4GDI_HUNTER", "GUVehicleV_D.png"], ["C4GDI_TITAN", "GUVehicleAE_DMG.png"], ["C4GDI_ORCA", "GUM_AircraftA_DMG.png"]]:
		verify(ResourceLoader.exists("res://assets/cnc4/gdi/" + dmg_pair[0] + "/" + dmg_pair[1]), "原版破损贴图可加载 " + dmg_pair[0] + "/" + dmg_pair[1])
	for fx3d_spec in [["crawler_b_col", 11], ["debris_large_col", 16], ["debris_medium_col", 10], ["debris_small_col", 8], ["rocket_medium", 2], ["rocket_medium_vet", 2], ["cannon_bolt", 1], ["cannon_bolt_vet", 1], ["sonic_projectile", 1]]:
		var fpath := "res://assets/cnc4/gdi/fx3d/" + str(fx3d_spec[0]) + ".json"
		var ok_fx3d := FileAccess.file_exists(fpath)
		var chunks := 0
		if ok_fx3d:
			var jdoc: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(fpath))
			chunks = (jdoc.get("pieces", []) as Array).size()
		verify(ok_fx3d and chunks >= int(fx3d_spec[1]), "原生 3D 特效/残骸网格就绪 %s (chunks=%d)" % [str(fx3d_spec[0]), chunks])

	# 4. 进攻系产线与权限隔离验证
	var crawler = w.buildings.filter(func(b): return b.side == "ally" and b.building_id == "C4GDI_CRAWLER")[0]
	_verify_class_deck(hud, 13, "C4GDI_MASTODON")
	var funds_before: float = w.funds
	crawler._process(2.8 * BattleClock.NORMAL_SCALE)
	verify(w.funds > funds_before, "进攻爬行者被动泰伯利亚补给生效: %.0f -> %.0f" % [funds_before, w.funds])

	verify(not crawler.can_queue("C4GDI_TROOPER"), "区域装甲兵受防御职业授权限制")
	for uid in ["C4GDI_HUNTER", "C4GDI_TITAN"]:
		verify(crawler.buildable.has(uid), "进攻爬行者可生产 " + uid)
		verify(crawler.enqueue(uid), "进攻爬行者下单 " + uid + " (" + crawler.queue_block_reason(uid) + ")")
		crawler._tick_unit_queue(200.0, uid)
		var spawned_list: Array = w.units.filter(func(u): return u.side == "ally" and u.unit_id == uid)
		verify(not spawned_list.is_empty(), "进攻爬行者成功出厂 " + uid)
		# 让刚出厂的单位完成机库大门驶出（rollout）以腾空门洞供下一单位出厂
		for su in spawned_list:
			if su.special.has("production_exit_point"):
				for _rstep in 45:
					if not ProductionExit.tick_rollout(su, 1.0 / 15.0):
						break
	verify(not crawler.buildable.has("C4GDI_ORCA"), "进攻爬行者不可生产支援专属奥卡战机")
	verify(not w.production_prereqs_ok("C4GDI_GUARDIAN", "ally"), "进攻爬行者不可建造防御专属守护者火炮")

	# 战斗命中验证（泰坦激光 + 猎手弹体首帧朝向与原点记录）
	var titans: Array = w.units.filter(func(u): return u.side == "ally" and u.unit_id == "C4GDI_TITAN")
	var enemy_b = w.buildings.filter(func(b): return b.side == "enemy")
	if not titans.is_empty() and not enemy_b.is_empty():
		var titan = titans[0]
		var target_b = enemy_b[0]
		titan.global_position = target_b.global_position + Vector2(0, 220)
		var hp0: float = target_b.hp
		titan.attack_target = target_b
		titan._fire_shot(target_b)
		verify(target_b.hp < hp0, "泰坦 Mk.II 激光主炮命中敌方建筑: %.0f -> %.0f" % [hp0, target_b.hp])

	var hunters: Array = w.units.filter(func(u): return u.side == "ally" and u.unit_id == "C4GDI_HUNTER")
	if not hunters.is_empty() and not enemy_b.is_empty():
		var hunter = hunters[0]
		var target_b2 = enemy_b[0]
		# 放在目标左上方（屏幕方向指向右下，与默认 Vector2.RIGHT 垂直），验证弹丸首帧不会错指向 Vector2.RIGHT
		hunter.global_position = target_b2.global_position + Vector2(0, -200)
		hunter.turret_angle = hunter.global_position.direction_to(target_b2.global_position).angle()
		var pcount0: int = w.projectiles_root.get_child_count()
		hunter.attack_target = target_b2
		hunter._fire_shot(target_b2)
		var pcount1: int = w.projectiles_root.get_child_count()
		verify(pcount1 == pcount0 + 1, "猎手坦克单发开火仅生成 1 枚弹体 (%d -> %d)" % [pcount0, pcount1])
		if pcount1 > pcount0:
			var proj = w.projectiles_root.get_child(pcount1 - 1)
			var exp_dir: Vector2 = proj.global_position.direction_to(target_b2.global_position)
			verify(proj._heading.dot(exp_dir) > 0.98, "猎手弹体首帧 _heading 即对准目标（防斜穿车身假激光）: dot=%.3f" % proj._heading.dot(exp_dir))
			verify(proj.splinters.get("cnc4_origin", Vector2.INF) is Vector2 and (proj.splinters["cnc4_origin"] as Vector2).is_equal_approx(proj.global_position), "猎手弹体已记录发射原点供弹尾钳位")

	# 进攻爬行者收起/展开
	verify(ConstructionRepack.execute(w, crawler), "进攻爬行者可收起为 C4GDI_MCV")
	var mcvs: Array = w.units.filter(func(u): return u.side == "ally" and u.unit_id == "C4GDI_MCV")
	verify(mcvs.size() == 1 and mcvs[0].special.get("cnc4_repack_anim", false) == true, "进攻爬行者收起生成 MCV 且标记倒放过渡动画")
	if mcvs.size() == 1:
		verify(w.deploy_construction_vehicle(mcvs[0]) and "C4GDI_CRAWLER" in w.owned_building_ids("ally"), "进攻 MCV 可重新展开")

	screen.queue_free()
	await get_tree().process_frame

	# 5. 防御系开局验证（防御塔专属 + 维修光环 + 收放）
	BattleRequest.configure_skirmish("iron_tide", {
		"cnc4_legacy_commands":true,
		"country": "GDI (C&C4)",
		"enemy_country": "GDI (C&C4)",
		"map_layout": "coast",
		"map_size": 3200,
		"starting_funds": 25000,
		"opening": "prebuilt",
		"fog_of_war": false,
		"cnc4_crawler_class": "defense",
	})
	var scr_def = load("res://scenes/battle.tscn").instantiate()
	add_child(scr_def)
	await get_tree().process_frame
	var wd = scr_def.battle
	var hudd = scr_def.hud
	verify("C4GDI_CRAWLER_DEF" in wd.owned_building_ids("ally"), "防御系开局部署防御爬行者 C4GDI_CRAWLER_DEF")
	verify("C4GDI_GUARDIAN" in wd.owned_building_ids("ally"), "防御系开局附赠守护者火炮")
	verify(wd.production_prereqs_ok("C4GDI_GUARDIAN", "ally") and wd.production_prereqs_ok("C4GDI_MISSILE", "ally"), "防御系解锁守护者与导弹防御塔")
	hudd.select_prod_tab("defense")
	var def_cat: Array = hudd._building_catalog()
	verify("C4GDI_GUARDIAN" in def_cat and "C4GDI_MISSILE" in def_cat, "防御系侧栏显示防御塔: " + str(def_cat))
	var c_def = wd.buildings.filter(func(b): return b.side == "ally" and b.building_id == "C4GDI_CRAWLER_DEF")[0]
	verify(c_def.buildable.has("C4GDI_TROOPER") and c_def.buildable.has("C4GDI_HUNTER") and not c_def.buildable.has("C4GDI_TITAN"), "防御爬行者产线隔离正确")
	var injured = wd.units.filter(func(u): return u.side == "ally" and u.unit_id == "C4GDI_TROOPER")[0]
	injured.global_position = c_def.global_position + Vector2(90, 0)
	injured.hp = injured.max_hp * 0.5
	var hp_pre: float = injured.hp
	c_def._process(1.2 * BattleClock.NORMAL_SCALE)
	verify(injured.hp > hp_pre, "防御爬行者 250px 战地维修光环生效: %.1f -> %.1f" % [hp_pre, injured.hp])
	var defense_state := commander.side_state(wd,"ally")
	defense_state.points = 6
	verify(not commander.research(wd,"ally","Upgrade_GDIDefenseInfantryMedkit") and defense_state.points==6,"医疗包在 T1 被前置条件拦截且不扣点")
	verify(commander.research(wd,"ally","Upgrade_Tech_Up_Rank1"),"先研发 T2")
	commander.tick_jobs(wd,0.1)
	var med_start: float = injured.hp
	var med_max: float = injured.max_hp
	verify(commander.research(wd,"ally","Upgrade_GDIDefenseInfantryMedkit") and defense_state.points==0,"防御系医疗包从研发入口扣点")
	commander.tick_jobs(wd,0.1)
	Cnc4Progression.apply_to_unit(injured)
	verify(is_equal_approx(injured.max_hp,med_max+75.0) and is_equal_approx(injured.hp,med_start+75.0),"医疗包最大和当前生命各增加 75 且重复同步不叠加")
	injured.hp = 50.0
	commander.tick_medkit(injured,2.0)
	verify(injured.hp==50.0,"野外无驻楼治疗")
	injured.embarked_in = c_def
	commander.tick_medkit(injured,0.9)
	verify(injured.hp==50.0,"驻楼不足一秒不治疗")
	commander.tick_medkit(injured,0.11)
	verify(injured.hp==150.0,"驻楼一秒恢复 100")
	injured.embarked_in = null
	verify(ConstructionRepack.execute(wd, c_def), "防御爬行者可收起为 C4GDI_MCV_DEF")
	var mcv_d: Array = wd.units.filter(func(u): return u.side == "ally" and u.unit_id == "C4GDI_MCV_DEF")
	verify(mcv_d.size() == 1 and wd.deploy_construction_vehicle(mcv_d[0]) and "C4GDI_CRAWLER_DEF" in wd.owned_building_ids("ally"), "防御 MCV 可重新展开为 C4GDI_CRAWLER_DEF")
	scr_def.queue_free()
	await get_tree().process_frame

	# 6. 支援系开局验证（奥卡专属 + 悬浮飞行母舰收放 + 空中维修光环）
	BattleRequest.configure_skirmish("iron_tide", {
		"cnc4_legacy_commands":true,
		"country": "GDI (C&C4)",
		"enemy_country": "GDI (C&C4)",
		"map_layout": "coast",
		"map_size": 3200,
		"starting_funds": 25000,
		"opening": "prebuilt",
		"fog_of_war": false,
		"cnc4_crawler_class": "support",
	})
	var scr_sup = load("res://scenes/battle.tscn").instantiate()
	add_child(scr_sup)
	await get_tree().process_frame
	var ws = scr_sup.battle
	verify("C4GDI_CRAWLER_SUP" in ws.owned_building_ids("ally"), "支援系开局部署支援爬行者 C4GDI_CRAWLER_SUP")
	verify(ws.units.filter(func(u): return u.side == "ally" and u.unit_id == "C4GDI_ORCA").size() >= 1, "支援系开局附赠奥卡战机")
	var c_sup = ws.buildings.filter(func(b): return b.side == "ally" and b.building_id == "C4GDI_CRAWLER_SUP")[0]
	verify(c_sup.buildable.has("C4GDI_ORCA") and c_sup.buildable.has("C4GDI_TROOPER") and not c_sup.buildable.has("C4GDI_TITAN"), "支援爬行者产线隔离正确")
	_verify_class_deck(scr_sup.hud, 12, "C4GDI_KODIAK")
	var enemy_sup_targets = ws.units.filter(func(u): return u.side == "enemy")
	if not enemy_sup_targets.is_empty():
		var et = enemy_sup_targets[0]
		et.global_position = c_sup.global_position + Vector2(180, 0)
		c_sup._process(2.3 * BattleClock.NORMAL_SCALE) # 等待支援爬行者完成轨道空降与 1.5s UT1 展开
		c_sup.attack_target = et
		verify(c_sup.weapon.is_empty() and not c_sup._fire(), "支援爬行者 T1 严格遵循 EA WEAPON_UPGRADED_01 门控无武器不开火")
		Cnc4Progression.set_tech_tier(ws, "ally", 2, false)
		var proj_s0: int = ws.projectiles_root.get_child_count()
		c_sup.attack_target = et
		var fired_sup: bool = c_sup._fire()
		var proj_s1: int = ws.projectiles_root.get_child_count()
		verify(fired_sup and proj_s1 > proj_s0, "支援爬行者升至 T2 展开炮塔后按 EA 源码发射双联 3D 导弹 (%d -> %d)" % [proj_s0, proj_s1])
		Cnc4Progression.set_tech_tier(ws, "ally", 1, false)
	# 6.5 全套 EA 原版主动/被动技能与武器特性验证（战术冲刺、喷气跃迁、超载穿甲、双联过载激光+直线穿透减速、紧急装填、守护者震荡减速）
	var trp_ab = ws.spawn_unit("C4GDI_TROOPER", "ally", c_sup.global_position + Vector2(-90, 90))
	var hnt_ab = ws.spawn_unit("C4GDI_HUNTER", "ally", c_sup.global_position + Vector2(-30, 90))
	var tit_ab = ws.spawn_unit("C4GDI_TITAN", "ally", c_sup.global_position + Vector2(30, 90))
	var orc_ab = ws.spawn_unit("C4GDI_ORCA", "ally", c_sup.global_position + Vector2(90, 90))
	verify(UnitSkillLayout.primary_id("C4GDI_TROOPER") == "allied_cnc4_sprint" and UnitSkillLayout.special_id(trp_ab) == "allied_cnc4_jump", "区域装甲兵 Q 战术冲刺 / E 喷气跃迁槽位注册完整")
	verify(UnitSkillLayout.primary_id("C4GDI_HUNTER") == "allied_cnc4_overcharge" and UnitSkillLayout.primary_id("C4GDI_TITAN") == "allied_cnc4_twin_laser" and UnitSkillLayout.primary_id("C4GDI_ORCA") == "allied_cnc4_reload", "猎手/泰坦/奥卡 Q 槽固有技能注册完整")
	var spd_trp0: float = trp_ab.move_speed
	verify(Cnc4GdiAbilities.use(trp_ab, "allied_cnc4_sprint") and trp_ab.move_speed > spd_trp0 * 1.35, "区域装甲兵战术冲刺生效: 移速 %.1f -> %.1f" % [spd_trp0, trp_ab.move_speed])
	var jump_start: Vector2 = trp_ab.global_position
	var jump_goal := jump_start + Vector2(180, 0)
	verify(Cnc4GdiAbilities.use(trp_ab, "allied_cnc4_jump", jump_goal) and trp_ab.special.has("cnc4_jump"), "区域装甲兵喷气跃迁启动")
	for _ji in range(24):
		Cnc4GdiAbilities.tick(trp_ab, 0.08)
	verify(not trp_ab.special.has("cnc4_jump") and trp_ab.global_position.distance_to(jump_start) > 100.0, "区域装甲兵喷气跃迁着陆位移生效 (%.0fpx)" % trp_ab.global_position.distance_to(jump_start))
	var atk_hnt0: float = float(hnt_ab.bonuses.get("attack_bonus", 1.0))
	verify(Cnc4GdiAbilities.use(hnt_ab, "allied_cnc4_overcharge") and float(hnt_ab.bonuses.get("attack_bonus", 1.0)) > atk_hnt0 * 1.2, "猎手坦克超载穿甲生效")
	var pierce_mid = ws.spawn_unit("C4GDI_HUNTER", "enemy", tit_ab.global_position + Vector2(120, 0))
	var pierce_end = ws.spawn_unit("C4GDI_HUNTER", "enemy", tit_ab.global_position + Vector2(240, 0))
	var mid_hp0: float = pierce_mid.hp
	var end_spd0: float = pierce_end.move_speed
	verify(Cnc4GdiAbilities.use(tit_ab, "allied_cnc4_twin_laser") and Cnc4GdiAbilities.is_active(tit_ab, "allied_cnc4_twin_laser"), "泰坦 Mk.II 双联过载激光启动")
	tit_ab.special["cnc4_crate_upgrade"] = true
	tit_ab._fire_shot(pierce_end)
	verify(pierce_mid.hp < mid_hp0 and pierce_end.move_speed < end_spd0 * 0.85, "泰坦直线穿透激光伤及路径敌军 (%.0f->%.0f) 并减速目标 (%.1f->%.1f)" % [mid_hp0, pierce_mid.hp, end_spd0, pierce_end.move_speed])
	Cnc4GdiAbilities.on_guardian_hit(pierce_mid.global_position, "ally")
	verify(pierce_mid.move_speed < end_spd0 * 0.65, "守护者火炮 50%% 震荡减速生效: %.1f" % pierce_mid.move_speed)
	orc_ab._cd_timer = 2.5
	verify(Cnc4GdiAbilities.use(orc_ab, "allied_cnc4_reload") and orc_ab._cd_timer <= 0.05 and Cnc4GdiAbilities.clip_max(orc_ab) == 5, "奥卡 5 发弹匣与紧急装填冷却重置生效")
	# 6.6 EA 原版占地面积、MISS/闪避/过射、泰坦蓄力前摇、奥卡逐发装弹与人声防串音专项验证
	var bd_off: Dictionary = GameData.get_building("C4GDI_CRAWLER")
	var bd_def: Dictionary = GameData.get_building("C4GDI_CRAWLER_DEF")
	var bd_sup: Dictionary = GameData.get_building("C4GDI_CRAWLER_SUP")
	var bd_grd: Dictionary = GameData.get_building("C4GDI_GUARDIAN")
	var bd_msl: Dictionary = GameData.get_building("C4GDI_MISSILE")
	verify(str(bd_off.get("foundation", "")) == "4x3" and str(bd_def.get("foundation", "")) == "4x3" and str(bd_sup.get("foundation", "")) == "4x3", "三系爬行者基地配置 EA 原版 4x3 占地")
	verify(str(bd_grd.get("foundation", "")) == "2x2" and str(bd_msl.get("foundation", "")) == "2x2", "守护者火炮与导弹防御塔配置 EA 原版 2x2 占地")
	var off_half: Vector2 = Building.foundation_half_for_data(bd_off)
	verify(is_equal_approx(maxf(off_half.x, off_half.y), 80.0) and is_equal_approx(minf(off_half.x, off_half.y), 60.0), "爬行者真实占地与 EA MajorRadius=80 MinorRadius=60 (160x120 / 120x160) 严格对齐 (%.1fx%.1f)" % [off_half.x * 2.0, off_half.y * 2.0])
	# C&C4 MISS / Dodge / Overshoot / Scatter
	var miss_shooter = ws.spawn_unit("C4GDI_HUNTER", "ally", c_sup.global_position + Vector2(-140, 140))
	var miss_victim = ws.spawn_unit("C4GDI_TROOPER", "enemy", c_sup.global_position + Vector2(20, 140))
	miss_shooter.velocity = Vector2.ZERO
	miss_victim.velocity = Vector2.ZERO
	var r_still: Dictionary = Cnc4GdiAbilities.roll_hit(miss_shooter, miss_victim, miss_shooter.weapon, 0.25)
	verify(bool(r_still.hit) and is_equal_approx(float(r_still.chance), 1.0), "静止加农打静止目标命中率 100%%")
	miss_shooter.velocity = Vector2(90, 0)
	var r_move_miss: Dictionary = Cnc4GdiAbilities.roll_hit(miss_shooter, miss_victim, miss_shooter.weapon, 0.75)
	verify(not bool(r_move_miss.hit) and is_equal_approx(float(r_move_miss.chance), 0.5) and str(r_move_miss.miss_type) == "overshoot" and (r_move_miss.miss_point as Vector2).distance_to(miss_victim.global_position) > 55.0, "加农移动射击 -50%% 命中并触发 OVERSHOOT 过射脱靶")
	miss_shooter.velocity = Vector2.ZERO
	Cnc4GdiAbilities.use(miss_victim, "allied_cnc4_sprint")
	verify(Cnc4GdiAbilities.dodge_chance(miss_victim) >= 0.49, "区域装甲兵战术冲刺提供 +50%% EA 原版闪避率")
	var r_dodge_miss: Dictionary = Cnc4GdiAbilities.roll_hit(tit_ab, miss_victim, tit_ab.weapon, 0.75)
	verify(not bool(r_dodge_miss.hit) and str(r_dodge_miss.miss_type) == "laser_miss", "泰坦激光攻击高闪避冲刺目标可触发 laser_miss")
	miss_victim.velocity = Vector2(70, 0)
	var r_rocket_move: Dictionary = Cnc4GdiAbilities.roll_hit(orc_ab, miss_victim, orc_ab.weapon, 0.90)
	verify(not bool(r_rocket_move.hit) and float(r_rocket_move.chance) <= 0.15 and str(r_rocket_move.miss_type) == "scatter", "导弹打移动+闪避目标叠加惩罚触发 scatter 偏飞 MISS")
	verify(float(pierce_end.special.get("cnc4_dodge_debuff_v", 0.0)) <= -0.49 and float(pierce_mid.special.get("cnc4_dodge_debuff_v", 0.0)) <= -0.49, "泰坦双联激光与守护者火炮破闪避减益生效")
	# Titan PreAttackDelay EA 1.0s charge-up & anti-air laser
	var tit_pre = ws.spawn_unit("C4GDI_TITAN", "ally", c_sup.global_position + Vector2(-80, 180))
	verify(bool(tit_pre.weapon.get("ra2_aa", false)), "泰坦 Mk.II 对齐 EA BaseLaserWeapon 支持对空激光 (ra2_aa=true)")
	tit_pre.attack_target = pierce_end
	verify(not Cnc4GdiAbilities.prepare_fire(tit_pre, pierce_end) and tit_pre.special.has("cnc4_preattack"), "泰坦首次开火进入 EA 1.0s PreAttackDelay 蓄力前摇")
	for _pi in range(8):
		Cnc4GdiAbilities.tick(tit_pre, 0.08)
	verify(not Cnc4GdiAbilities.prepare_fire(tit_pre, pierce_end), "泰坦蓄力 0.64s 时仍未达 1.0s 阈值不提前发射")
	for _pi2 in range(6):
		Cnc4GdiAbilities.tick(tit_pre, 0.08)
	verify(Cnc4GdiAbilities.prepare_fire(tit_pre, pierce_end), "泰坦 1.0s 蓄力完成准许发射激光")
	# Orca 5-missile ONE_AT_A_TIME reload (EA ClipReloadTime=10.0s -> 2.0s/shot)
	for _oi in range(5):
		Cnc4GdiAbilities.on_unit_shot(orc_ab)
	verify(Cnc4GdiAbilities.orca_ammo(orc_ab) == 0 and not Cnc4GdiAbilities.prepare_fire(orc_ab, pierce_end), "奥卡 5 发耗尽后暂停开火进入单发装填")
	for _ri in range(25):
		Cnc4GdiAbilities.tick(orc_ab, 0.1)
	verify(Cnc4GdiAbilities.orca_ammo(orc_ab) >= 1, "奥卡停火后按 EA 2.0s/发 ONE_AT_A_TIME 自动逐发装填 (%d/5)" % Cnc4GdiAbilities.orca_ammo(orc_ab))
	# EA native human voices & zero Nod leak check + deploy/ammo_load audio fix
	for vid in ["CNC4_C4GDI_TROOPER_select", "CNC4_C4GDI_HUNTER_select", "CNC4_C4GDI_TITAN_select", "CNC4_C4GDI_ORCA_select", "CNC4_C4GDI_CRAWLER_select"]:
		var slist: Array = GameData.ra2_sound_files(vid)
		verify(not slist.is_empty() and "voi" in str(slist[0]).to_lower(), "EA 原版真声选中语音核验 %s=%s" % [vid, str(slist)])
	var grd_sel: String = str(GameData.ra2_sound_files("CNC4_C4GDI_GUARDIAN_select")).to_lower()
	var msl_sel: String = str(GameData.ra2_sound_files("CNC4_C4GDI_MISSILE_select")).to_lower()
	var sup_fire: String = str(GameData.ra2_sound_files("CNC4_C4GDI_CRAWLER_SUP_fire")).to_lower()
	var off_dep: String = str(GameData.ra2_sound_files("CNC4_C4GDI_CRAWLER_deploy")).to_lower()
	verify(not ("nuenlig" in grd_sel) and not ("nudevou" in msl_sel), "守护者与导弹塔选中音彻底清除 Nod 杂音")
	verify(not ("dieexplo" in off_dep) and not ("nblarge" in off_dep) and "upak" in off_dep, "进攻爬行者 deploy 音已彻底清除 NBLarge 爆炸错音: " + off_dep)
	verify(not str(GameData.get_unit("C4GDI_ORCA").get("voice", {}).get("ammo_load", "")).is_empty(), "奥卡已补齐单发装弹音槽位 ammo_load")
	verify("rocket" in sup_fire, "支援爬行者开火音为 EA 原版导弹发射音: " + sup_fire)
	verify(ConstructionRepack.execute(ws, c_sup), "支援爬行者可收起为悬浮母舰 C4GDI_MCV_SUP")
	var mcv_s: Array = ws.units.filter(func(u): return u.side == "ally" and u.unit_id == "C4GDI_MCV_SUP")
	verify(mcv_s.size() == 1 and mcv_s[0].is_air == true, "支援爬行者收起为空中悬浮飞行母舰 (is_air=true)")
	if mcv_s.size() == 1:
		var sup_ship = mcv_s[0]
		var hurt_orca = ws.units.filter(func(u): return u.side == "ally" and u.unit_id == "C4GDI_ORCA")[0]
		hurt_orca.global_position = sup_ship.global_position + Vector2(100, 0)
		hurt_orca.hp = hurt_orca.max_hp * 0.5
		var ohp0: float = hurt_orca.hp
		sup_ship._physics_process(1.2 * BattleClock.NORMAL_SCALE)
		verify(hurt_orca.hp > ohp0, "悬浮母舰飞行中 320px 强力维修光环生效: %.1f -> %.1f" % [ohp0, hurt_orca.hp])
		verify(ws.deploy_construction_vehicle(sup_ship) and "C4GDI_CRAWLER_SUP" in ws.owned_building_ids("ally"), "悬浮飞行母舰可直接降落展开为 C4GDI_CRAWLER_SUP")
	scr_sup.queue_free()
	await get_tree().process_frame

	# 7. 开启战争迷雾（真实对局默认条件）下泰坦激光与 C&C4 原生特效层可见性验证
	Cnc4GdiFx._allow_headless_layer = true
	BattleRequest.configure_skirmish("iron_tide", {
		"cnc4_legacy_commands":true,
		"country": "GDI (C&C4)",
		"enemy_country": "GDI (C&C4)",
		"map_layout": "coast",
		"map_size": 3200,
		"starting_funds": 25000,
		"opening": "prebuilt",
		"fog_of_war": true,
		"cnc4_crawler_class": "offense",
	})
	var scr_fog = load("res://scenes/battle.tscn").instantiate()
	add_child(scr_fog)
	await get_tree().process_frame
	var wf = scr_fog.battle
	var ally_c = wf.buildings.filter(func(b): return b.side == "ally" and b.building_id == "C4GDI_CRAWLER")[0]
	# 确认地图角落 (0,0) 处于迷雾中，复现真实遭遇战条件；若基地恰在左上则测右下角作为黑幕点
	var fog_probe := Vector2(16, 16)
	if wf.position_visible_to("ally", fog_probe):
		fog_probe = Vector2(wf.map_size - 32.0, wf.map_size - 32.0)
	var titan_fog = wf.spawn_unit("C4GDI_TITAN", "ally", ally_c.global_position + Vector2(60, 0))
	var dummy_enemy = wf.spawn_unit("C4GDI_HUNTER", "enemy", ally_c.global_position + Vector2(220, 0))
	titan_fog.attack_target = dummy_enemy
	titan_fog._fire_shot(dummy_enemy)
	await get_tree().process_frame
	if wf.fog != null:
		wf.fog._process(0.1)
	var fx_layer = wf.effects_root.get_node_or_null("Cnc4NativeFxLayer")
	verify(fx_layer != null and fx_layer.is_in_group("per_piece_fog_visibility") and fx_layer.visible, "战争迷雾开启时 Cnc4NativeFxLayer 保持可见不被 (0,0) 迷雾误杀")
	if fx_layer != null:
		var visible_lasers: Array = fx_layer.get_children().filter(func(n): return n is Cnc4GdiFx.Cnc4LaserNode and n.visible)
		verify(visible_lasers.size() >= 2, "战争迷雾开启时泰坦激光束可见生成 (%d)" % visible_lasers.size())
		fx_layer.spawn_laser("FXGDILaser", "FXEnergyBeam", fog_probe, fog_probe + Vector2(40, 0), 20.0, 0.3, Color.WHITE)
		var hidden_node = fx_layer.get_child(fx_layer.get_child_count() - 1)
		verify(not wf.position_visible_to("ally", fog_probe) and not hidden_node.visible, "战争迷雾深处的敌方激光自动隐藏不泄密")
	Cnc4GdiFx._allow_headless_layer = false
	scr_fog.queue_free()
	await get_tree().process_frame

	# 7.5 基地轨道空降、防御塔建造展开与基地生产状态回归
	BattleRequest.configure_skirmish("iron_tide", {
		"cnc4_legacy_commands":true,
		"country": "GDI (C&C4)",
		"enemy_country": "GDI (C&C4)",
		"map_layout": "coast",
		"map_size": 3200,
		"starting_funds": 25000,
		"opening": "prebuilt",
		"fog_of_war": false,
		"cnc4_crawler_class": "defense",
	})
	var scr_bld = load("res://scenes/battle.tscn").instantiate()
	add_child(scr_bld)
	await get_tree().process_frame
	var wb = scr_bld.battle
	var b_crawler = wb.buildings.filter(func(b): return b.side == "ally" and b.building_id == "C4GDI_CRAWLER_DEF")[0]
	var b_guard = wb.buildings.filter(func(b): return b.side == "ally" and b.building_id == "C4GDI_GUARDIAN")[0]
	verify(b_crawler.is_cnc4_unpacking() and b_crawler._cnc4_unpack_total >= 2.4, "开局爬行者触发轨道空降+EA 2.0s UT1 展开计时 (total=%.2f)" % b_crawler._cnc4_unpack_total)
	verify(b_guard.is_cnc4_unpacking() and is_equal_approx(b_guard._cnc4_unpack_total, 1.5), "开局附赠守护者火炮触发 EA 1.5s BLDA 建造展开 (total=%.2f)" % b_guard._cnc4_unpack_total)
	var b_dummy = wb.spawn_unit("C4GDI_HUNTER", "enemy", b_guard.global_position + Vector2(180, 0))
	b_guard.attack_target = b_dummy
	verify(not b_guard._fire(), "防御塔在 BLDA 地下升起期间不会提前偷跑开火")
	b_guard._process(1.6 * BattleClock.NORMAL_SCALE)
	b_crawler._process(2.8 * BattleClock.NORMAL_SCALE)
	verify(not b_guard.is_cnc4_unpacking() and not b_crawler.is_cnc4_unpacking(), "推进 UnpackTime 后爬行者与防御塔均自动结束展开态")
	wb.struct_ready["C4GDI_MISSILE"] = 1
	var placed_msl = wb.deliver_ready_structure("C4GDI_MISSILE", "ally", b_crawler.global_position + Vector2(-130, 120))
	verify(placed_msl != null and placed_msl.is_cnc4_unpacking() and is_equal_approx(placed_msl._cnc4_unpack_total, 1.0), "侧栏拍下导弹防御塔触发 EA 1.0s BLDA 拔地建造动画")
	verify(not b_crawler.is_cnc4_producing(), "防御爬行者空闲时 is_cnc4_producing == false")
	wb.request_structure("C4GDI_GUARDIAN", "ally")
	verify(b_crawler.is_cnc4_producing(), "防御爬行者建造防御塔期间 is_cnc4_producing == true（驱动工坊蓝光与建造焊花）")

	# 7.6 全面对齐回归：全员弹匣体系、战斗克制链、移动射击、三系 MCV 武装、防御爬行者 600 能量护盾与 3D 空降舱/护盾资产
	verify(AssetIO.has_json("res://assets/cnc4/gdi/C4GDI_DROPPOD/skin.json") and AssetIO.has_json("res://assets/cnc4/gdi/C4GDI_DROPPOD/animations.json"), "EA 原版 3D 轨道空降舱模型与 MOVC 动画资产完整")
	verify(FileAccess.file_exists("res://assets/cnc4/gdi/fx3d/crawler_def_shield.json") and FileAccess.file_exists("res://assets/cnc4/gdi/fx3d/FXShieldBlue.png"), "EA 原版 3D 防御爬行者护盾 FXSHIELDLARGEB 与双层滚动贴图完整")
	# 导弹防御塔 ClipSize=2 / 4.8s 自动整匣装填
	placed_msl._process(1.2 * BattleClock.NORMAL_SCALE) # 结束 1.0s BLDA 展开
	b_dummy.max_hp = 5000.0
	b_dummy.hp = 5000.0
	b_dummy.global_position = placed_msl.global_position + Vector2(200, 0)
	placed_msl.attack_target = b_dummy
	verify(Cnc4GdiAbilities.clip_max(placed_msl) == 2 and Cnc4GdiAbilities.clip_ammo(placed_msl) == 2, "导弹防御塔配置 EA 2 发弹匣")
	verify(placed_msl._fire() and placed_msl._fire(), "导弹防御塔连续发射 2 发导弹清空弹匣")
	verify(Cnc4GdiAbilities.clip_ammo(placed_msl) == 0 and not placed_msl._fire(), "导弹防御塔弹匣清空后暂停开火进入 4.8s 装填")
	placed_msl.attack_target = null
	b_dummy.global_position = placed_msl.global_position + Vector2(900, 0)
	placed_msl._process(4.9 * BattleClock.NORMAL_SCALE)
	b_dummy.global_position = placed_msl.global_position + Vector2(200, 0)
	placed_msl.attack_target = b_dummy
	verify(Cnc4GdiAbilities.clip_ammo(placed_msl) == 2 and placed_msl._fire(), "导弹防御塔 4.8s 装填完毕恢复满弹开火")
	# 防御爬行者 3000 HP + 600 能量护盾（吸收伤害 + 脱战回充）& T1 无武器 -> T2 解锁 ANTI_GROUND 爆破重炮
	var def_tpl_weapon: Dictionary = GameData.get_building("C4GDI_CRAWLER_DEF").get("weapon", {})
	verify(is_equal_approx(b_crawler.max_hp, 3000.0) and b_crawler.weapon.is_empty() and not bool(def_tpl_weapon.get("ra2_aa", true)), "防御爬行者对齐 EA 3000 HP、T1 无武器与 T2 解锁 ANTI_GROUND 爆破重炮")
	var c_hp0: float = b_crawler.hp
	verify(is_equal_approx(Cnc4GdiAbilities.shield_current(b_crawler), 600.0), "防御爬行者自带 600 点 EA 能量护盾")
	b_crawler.receive_hit(250.0, "cannon", {}, b_dummy, "AP")
	verify(is_equal_approx(b_crawler.hp, c_hp0) and Cnc4GdiAbilities.shield_current(b_crawler) < 599.0, "防御爬行者能量护盾优先吸收伤害保护本体满血 (shield=%.0f)" % Cnc4GdiAbilities.shield_current(b_crawler))
	var sh_low: float = Cnc4GdiAbilities.shield_current(b_crawler)
	for _si in range(60):
		b_crawler._process(0.1 * BattleClock.NORMAL_SCALE)
	verify(Cnc4GdiAbilities.shield_current(b_crawler) > sh_low, "防御爬行者脱战 4 秒后能量护盾自动充能回升 (%.0f -> %.0f)" % [sh_low, Cnc4GdiAbilities.shield_current(b_crawler)])
	# 三系 MCV 均登记原版模板武器；实战按 EA WEAPON_UPGRADED_01 门控在 T2 解锁（防御 MCV 为 POTENTIAL_WEAPON 移动态不开火）
	for mcv_id in ["C4GDI_MCV", "C4GDI_MCV_DEF", "C4GDI_MCV_SUP"]:
		var md: Dictionary = GameData.get_unit(mcv_id)
		verify(not md.get("weapon", {}).is_empty() and bool(md.get("weapon", {}).get("can_fire_while_moving", false)), "移动爬行者 %s 补齐 EA 原版自卫武器与移动射击模板" % mcv_id)
	# 区域装甲兵 & 猎手移动射击放行 + 战斗克制链 CombatChain
	var trp_m = wb.spawn_unit("C4GDI_TROOPER", "ally", b_crawler.global_position + Vector2(-60, -90))
	var hnt_m = wb.spawn_unit("C4GDI_HUNTER", "ally", b_crawler.global_position + Vector2(60, -90))
	var orc_e = wb.spawn_unit("C4GDI_ORCA", "enemy", b_crawler.global_position + Vector2(180, -90))
	trp_m.velocity = Vector2(0, 60)
	trp_m.hull_angle = PI * 0.5
	verify(trp_m._weapon_aligned(b_dummy), "区域装甲兵 CanFireWhileMoving 移动中允许边跑边开火")
	verify(Cnc4GdiAbilities.combat_chain(hnt_m.weapon, b_dummy) == "STRONG" and is_equal_approx(Cnc4GdiAbilities.combat_chain_mult(hnt_m.weapon, b_dummy), 2.0), "C&C4 克制链：加农强克中甲载具 (MediumGroundArmor STRONG 2.0x)")
	verify(Cnc4GdiAbilities.combat_chain(hnt_m.weapon, trp_m) == "EQUAL" and is_equal_approx(Cnc4GdiAbilities.combat_chain_mult(hnt_m.weapon, trp_m), 1.0), "C&C4 克制链：加农对轻甲步兵等效 (BaseLightArmor EQUAL 1.0x)")
	verify(Cnc4GdiAbilities.combat_chain(hnt_m.weapon, b_crawler) == "WEAK" and is_equal_approx(Cnc4GdiAbilities.combat_chain_mult(hnt_m.weapon, b_crawler), 0.75), "C&C4 克制链：加农对爬行者装甲受阻 (AssaultArmor WEAK 0.75x)")
	verify(Cnc4GdiAbilities.combat_chain(placed_msl.weapon, orc_e) == "STRONG" and is_equal_approx(Cnc4GdiAbilities.combat_chain_mult(placed_msl.weapon, orc_e), 2.0), "C&C4 克制链：导弹强克中甲空军 (MediumAirArmor STRONG 2.0x)")
	verify(Cnc4GdiAbilities.combat_chain(def_tpl_weapon, b_guard) == "EQUAL", "普通重甲建筑按 BaseHeavyArmor 承受 100% 爆破伤害")
	var tit_c = wb.spawn_unit("C4GDI_TITAN", "ally", b_crawler.global_position + Vector2(-90, -110))
	verify(Cnc4GdiAbilities.combat_chain(tit_c.weapon, b_guard) == "STRONG" and is_equal_approx(Cnc4GdiAbilities.combat_chain_mult(tit_c.weapon, b_guard), 2.0), "C&C4 克制链：泰坦激光强克重甲建筑 (HeavyStructureArmor STRONG 2.0x)")
	verify(Cnc4GdiAbilities.combat_chain(tit_c.weapon, trp_m) == "WEAK" and is_equal_approx(Cnc4GdiAbilities.combat_chain_mult(tit_c.weapon, trp_m), 0.50), "C&C4 克制链：激光对轻甲步兵 50% (BaseLightArmor WEAK 0.50x)")

	# 7.8 EA 1:1 方向性护甲 (侧125%/背150%)、溅射/移速、奥卡残弹风筝与泰坦防空穿透回归
	hnt_m.hull_angle = 0.0 # 面朝 +X
	var hit_front := Cnc4GdiAbilities.directional_armor_zone(hnt_m, null, hnt_m.global_position + Vector2(120, 0))
	var hit_side := Cnc4GdiAbilities.directional_armor_zone(hnt_m, null, hnt_m.global_position + Vector2(0, 120))
	var hit_rear := Cnc4GdiAbilities.directional_armor_zone(hnt_m, null, hnt_m.global_position + Vector2(-120, 0))
	verify(hit_front.zone == "front" and is_equal_approx(float(hit_front.mult), 1.0), "方向性护甲：猎手正面受击 1.00x")
	verify(hit_side.zone == "side" and is_equal_approx(float(hit_side.mult), 1.25), "方向性护甲：猎手侧面受击 1.25x (SideDamageScalar=125)")
	verify(hit_rear.zone == "rear" and is_equal_approx(float(hit_rear.mult), 1.50), "方向性护甲：猎手背面受击 1.50x (RearDamageScalar=150)")
	var trp_rear := Cnc4GdiAbilities.directional_armor_zone(trp_m, null, trp_m.global_position + Vector2(-100, 0))
	verify(is_equal_approx(float(trp_rear.mult), 1.0), "方向性护甲：区域装甲兵 LightArmor_NonDirectional 无背击加成 (1.00x)")
	# 实战 receive_hit 背面伤害确实高于正面
	var hp_before_f: float = hnt_m.hp
	hnt_m.receive_hit(100.0, "cannon", {}, null, "", hnt_m.global_position + Vector2(120, 0))
	var dmg_front: float = hp_before_f - hnt_m.hp
	var hp_before_r: float = hnt_m.hp
	hnt_m.receive_hit(100.0, "cannon", {}, null, "", hnt_m.global_position + Vector2(-120, 0))
	var dmg_rear: float = hp_before_r - hnt_m.hp
	verify(dmg_rear > dmg_front * 1.4, "猎手实机 receive_hit 背面受击伤害约正面 1.5 倍 (front=%.1f, rear=%.1f)" % [dmg_front, dmg_rear])
	# MCV 顶层精确移速 + 防御爬行者 BLAST 100 溅射 + 导弹塔溅射
	verify(int(GameData.get_unit("C4GDI_MCV").get("speed", 0)) == 70 and int(GameData.get_unit("C4GDI_MCV_DEF").get("speed", 0)) == 60 and int(GameData.get_unit("C4GDI_MCV_SUP").get("speed", 0)) == 80,
		"三系 MCV 顶层移速 1:1 对齐 EA (70/60/80)")
	verify(float(GameData.get_building("C4GDI_CRAWLER_DEF").get("weapon", {}).get("splash", 0.0)) >= 100.0 and float(GameData.get_unit("C4GDI_MCV_DEF").get("weapon", {}).get("splash", 0.0)) >= 100.0,
		"防御爬行者基地/MCV 补齐 EA BLAST 100px 范围溅射")
	verify(float(GameData.get_building("C4GDI_MISSILE").get("weapon", {}).get("splash", 0.0)) >= 20.0, "导弹防御塔补齐 EA 轻度溅射")
	# 奥卡 EA UseKitingBehavior (<=10% 入风筝停火 -> >=50% 解除风筝可开火)
	var orc_ai = wb.spawn_unit("C4GDI_ORCA", "enemy", b_crawler.global_position + Vector2(220, -140))
	var orc_st := Cnc4GdiAbilities._state(orc_ai)
	orc_st["clip_ammo"] = 0
	orc_st["orca_ammo"] = 0
	orc_st["cd_allied_cnc4_reload"] = 10.0
	orc_ai.attack_target = hnt_m
	orc_st["auto_acc"] = 1.0
	Cnc4GdiAbilities._tick_auto(orc_ai, 0.1)
	verify(bool(orc_st.get("kiting", false)), "AI 奥卡残弹 <=10% 自动进入 EA UseKitingBehavior 风筝态")
	orc_st["clip_ammo"] = 2
	orc_st["orca_ammo"] = 2
	verify(not Cnc4GdiAbilities.prepare_fire(orc_ai, hnt_m), "奥卡风筝态回弹至 40% (<50%) 时 HoldFireWhileKiting 保持停火")
	orc_st["clip_ammo"] = 3
	orc_st["orca_ammo"] = 3
	verify(Cnc4GdiAbilities.prepare_fire(orc_ai, hnt_m) and not bool(orc_st.get("kiting", false)), "奥卡回弹至 >=50% (3/5) 自动解除风筝恢复接战")
	# 泰坦升级态激光 3.0s 破闪避 + 防空直线穿透
	var orc_e2 = wb.spawn_unit("C4GDI_ORCA", "enemy", tit_c.global_position + Vector2(120, 0))
	var orc_e3 = wb.spawn_unit("C4GDI_ORCA", "enemy", tit_c.global_position + Vector2(240, 0))
	var hp_e2_0: float = orc_e2.hp
	tit_c.special["cnc4_crate_upgrade"] = true
	tit_c._fire_shot(orc_e3)
	verify(orc_e2.hp < hp_e2_0 and float(orc_e3.special.get("cnc4_dodge_debuff_t", 0.0)) >= 2.9, "泰坦双联激光对齐 EA 3.0s 减速/破闪避且对空直线穿透 (%.1f -> %.1f)" % [hp_e2_0, orc_e2.hp])

	# 7.9 第二轮 EA 1:1 机制回归：Locomotor 转向率、三系爬行者 300px 维修光环、残血逃生提速、5s 跃迁、防御塔老兵强化甲与 AIDU
	verify(int(GameData.get_unit("C4GDI_HUNTER").get("move", {}).get("rot", 0)) == 257 and int(GameData.get_unit("C4GDI_TITAN").get("move", {}).get("rot", 0)) == 180 and int(GameData.get_unit("C4GDI_ORCA").get("move", {}).get("rot", 0)) == 225,
		"猎手/泰坦/奥卡转向速率 1:1 对齐 EA Locomotor TurnTimeSeconds (257/180/225)")
	verify(int(GameData.get_unit("C4GDI_MCV").get("move", {}).get("rot", 0)) == 72 and int(GameData.get_unit("C4GDI_MCV_DEF").get("move", {}).get("rot", 0)) == 72 and int(GameData.get_unit("C4GDI_MCV_SUP").get("move", {}).get("rot", 0)) == 90,
		"三系移动爬行者转向速率 1:1 对齐 EA (72/72/90)")
	verify(float(GameData.get_building("C4GDI_CRAWLER").get("repair_aura", {}).get("range", 0.0)) >= 300.0 and float(GameData.get_building("C4GDI_CRAWLER_DEF").get("repair_aura", {}).get("range", 0.0)) >= 300.0,
		"三系爬行者基地统一具备 EA BaseCrawlerStructure 300px 友军维修光环")
	verify(is_equal_approx(float(Cnc4GdiAbilities.SPECS["allied_cnc4_jump"].cooldown), 5.0),
		"区域装甲兵 E 喷气跃迁冷却 1:1 对齐 EA ReloadTime=5s")
	var mcv_dmg = wb.spawn_unit("C4GDI_MCV", "ally", b_crawler.global_position + Vector2(-180, -140))
	mcv_dmg.hp = mcv_dmg.max_hp * 0.45
	Cnc4GdiAbilities.tick(mcv_dmg, 0.2)
	verify(bool(Cnc4GdiAbilities._state(mcv_dmg).get("damaged_boost", false)) and mcv_dmg.has_buff("speed"),
		"移动爬行者 HP <= 50% 触发 EA MaxSpeedDamaged=120% 残血撤退加速")
	b_guard.special["cnc4_reinforced"] = true
	verify(Cnc4GdiAbilities.armor_class(b_guard) == "reinforced" and is_equal_approx(Cnc4GdiAbilities.combat_chain_mult(tit_c.weapon, b_guard), 0.50),
		"守护者火炮升级态切换 EA ReinforcedArmor（对激光 50% 减伤）")
	b_guard.special.erase("cnc4_reinforced")
	var bm_msl := Cnc4BuildingModel.new_for_data({"cnc4_model":true})
	bm_msl.clips = AssetIO.load_json("res://assets/cnc4/gdi/C4GDI_MISSILE/animations.json", {})
	bm_msl.actor = placed_msl
	placed_msl.special["cnc4_reinforced"] = true
	verify(bm_msl._pick_clip() == "AIDU", "导弹防御塔升级态自动切换已提取 EA AIDU 待机动画")
	placed_msl.special.erase("cnc4_reinforced")
	bm_msl.free()

	# 7.7 骨骼动画防抽搐与 15Hz 物理交替平滑性回归（覆盖全部 7 个单位 + 3 个炮塔建筑）
	var m_script = load("res://scripts/units/cnc4_unit_model.gd")
	for uid_s: String in ["C4GDI_TITAN", "C4GDI_TROOPER", "C4GDI_HUNTER", "C4GDI_ORCA", "C4GDI_MCV", "C4GDI_MCV_DEF", "C4GDI_MCV_SUP"]:
		var folder_s: String = "res://assets/cnc4/gdi/%s/" % uid_s
		var skin_s: Dictionary = AssetIO.load_json(folder_s + "skin.json", {})
		var clips_s: Dictionary = AssetIO.load_json(folder_s + "animations.json", {})
		var m_s = m_script.new()
		m_s._is_cnc4 = true
		m_s.source = skin_s
		m_s.clips = clips_s
		m_s.rig = Skeleton3D.new()
		for i in skin_s.bones.size():
			var b_s: Dictionary = skin_s.bones[i]
			var rest_s := Transform3D(Basis(Ra3BoneAnimation.quaternion(b_s.rotation)), Ra3BoneAnimation.vector(b_s.position))
			m_s.rests.append(rest_s)
			m_s.rig.add_bone(str(b_s.name))
			m_s.rig.set_bone_parent(i, int(b_s.parent))
			m_s.rig.set_bone_rest(i, rest_s)
			var u_s := str(b_s.name).to_upper()
			if u_s in ["TURRET", "B_TURRET", "GH_TURRET", "T2_TURRET", "T2_TURRET02", "T3_CANNONBULK", "TURRET01", "TURRET02"]:
				m_s.turret_bones.append(i)
		if m_s.turret_bones.size() > 1:
			var filt_t: Array[int] = []
			for tb_i: int in m_s.turret_bones:
				var pi: int = m_s.rig.get_bone_parent(tb_i)
				var nested := false
				while pi >= 0:
					if pi in m_s.turret_bones:
						nested = true
						break
					pi = m_s.rig.get_bone_parent(pi)
				if not nested:
					filt_t.append(tb_i)
			m_s.turret_bones = filt_t
		m_s.rig.reset_bone_poses()
		var u_act = wb.spawn_unit(uid_s, "ally", b_crawler.global_position + Vector2(-140, 140))
		u_act.velocity = Vector2(85.0, 0.0)
		u_act.hull_angle = 0.0
		u_act.turret_angle = 1.2
		m_s.actor = u_act
		m_s._cnc4_moved = true
		m_s._cnc4_last_angle = 0.0
		var switches := 0
		var prev_c := ""
		var max_turret_jump := 0.0
		var move_fire_interrupted := false
		var prev_t_rot: Dictionary = {}
		var prev_clip_t := -1.0
		var clip_time_backward := false
		for fi in 120:
			var dt := 1.0 / 30.0
			if fi < 90:
				u_act.velocity = Vector2(85.0, 0.0)
				if fi % 2 == 0:
					u_act.global_position += u_act.velocity * (2.0 * dt)
					if fi >= 20 and fi < 50:
						u_act.hull_angle += 0.06
			else:
				u_act.velocity = Vector2.ZERO
			if fi == 60 or fi == 98 or fi == 106:
				u_act.special["cnc4_fire_seq"] = int(u_act.special.get("cnc4_fire_seq", 0)) + 1
			var vl: float = u_act.velocity.length()
			if vl > 2.5:
				m_s._cnc4_moved = true
				m_s._cnc4_stop_hold = 0.0
			elif vl < 0.8:
				m_s._cnc4_stop_hold += dt
				if m_s._cnc4_stop_hold >= 0.14:
					m_s._cnc4_moved = false
			m_s._cnc4_ang_dt += dt
			var da_s: float = angle_difference(m_s._cnc4_last_angle, u_act.hull_angle)
			if absf(da_s) > 0.0005:
				m_s._cnc4_ang_vel = lerpf(m_s._cnc4_ang_vel, clampf(da_s / maxf(0.03, m_s._cnc4_ang_dt), -6.0, 6.0), minf(1.0, m_s._cnc4_ang_dt * 12.0))
				m_s._cnc4_ang_dt = 0.0
				m_s._cnc4_last_angle = u_act.hull_angle
			elif m_s._cnc4_ang_dt >= 0.10:
				m_s._cnc4_ang_vel = lerpf(m_s._cnc4_ang_vel, 0.0, minf(1.0, dt * 14.0))
			if m_s._cnc4_turn_hold > 0.0:
				m_s._cnc4_turn_hold = maxf(0.0, m_s._cnc4_turn_hold - dt)
			var enter_w_s := 1.65 if uid_s == "C4GDI_ORCA" else 1.35
			if absf(m_s._cnc4_ang_vel) >= enter_w_s:
				var wd_s := 1 if m_s._cnc4_ang_vel > 0.0 else -1
				if wd_s != m_s._cnc4_turn_dir:
					m_s._cnc4_turn_dir = wd_s
					m_s._cnc4_turn_hold = 0.22
			elif absf(m_s._cnc4_ang_vel) <= 0.55 and m_s._cnc4_turn_hold <= 0.0:
				m_s._cnc4_turn_dir = 0
			m_s._sample(dt)
			if fi == 60 and m_s.clip_name == "ATKA":
				move_fire_interrupted = true
			if m_s.clip_name != prev_c:
				if not prev_c.is_empty():
					switches += 1
				prev_c = m_s.clip_name
				prev_clip_t = m_s.clip_time
			else:
				if prev_clip_t >= 0.0 and m_s.clip_time < prev_clip_t - 0.001 and not (fi in [98, 106]):
					clip_time_backward = true
				prev_clip_t = m_s.clip_time
			for tb_i: int in m_s.turret_bones:
				var r_q: Quaternion = m_s.rig.get_bone_pose_rotation(tb_i)
				if prev_t_rot.has(tb_i):
					max_turret_jump = maxf(max_turret_jump, rad_to_deg((prev_t_rot[tb_i] as Quaternion).angle_to(r_q)))
				prev_t_rot[tb_i] = r_q
		verify(switches <= 5 and not clip_time_backward and not move_fire_interrupted and max_turret_jump <= 15.0,
			"单位 %s 15Hz物理交替动画平滑无抽搐 (switches=%d, maxTurretJump=%.1fdeg)" % [uid_s, switches, max_turret_jump])
		m_s.rig.free()
		m_s.free()
	for bid_s: String in ["C4GDI_GUARDIAN", "C4GDI_CRAWLER", "C4GDI_CRAWLER_DEF"]:
		var folder_b: String = "res://assets/cnc4/gdi/%s/" % bid_s
		var skin_b: Dictionary = AssetIO.load_json(folder_b + "skin.json", {})
		var clips_b: Dictionary = AssetIO.load_json(folder_b + "animations.json", {})
		var bm := Cnc4BuildingModel.new_for_data({"cnc4_model":true})
		bm.source = skin_b
		bm.clips = clips_b
		bm.rig = Skeleton3D.new()
		for i in skin_b.bones.size():
			var b_b: Dictionary = skin_b.bones[i]
			var rest_b := Transform3D(Basis(Ra3BoneAnimation.quaternion(b_b.rotation)), Ra3BoneAnimation.vector(b_b.position))
			bm.rests.append(rest_b)
			bm.rig.add_bone(str(b_b.name))
			bm.rig.set_bone_parent(i, int(b_b.parent))
			bm.rig.set_bone_rest(i, rest_b)
			var u_b := str(b_b.name).to_upper()
			if u_b in ["TURRET", "B_TURRET", "BONE_TURRET", "T2_TURRET", "T2_TURRET02", "T3_CANNONBULK", "TURRET01", "TURRET02"]:
				bm.turret_bones.append(i)
		if bm.turret_bones.size() > 1:
			var filt_b: Array[int] = []
			for tb_i: int in bm.turret_bones:
				var pi: int = bm.rig.get_bone_parent(tb_i)
				var nested := false
				while pi >= 0:
					if pi in bm.turret_bones:
						nested = true
						break
					pi = bm.rig.get_bone_parent(pi)
				if not nested:
					filt_b.append(tb_i)
			bm.turret_bones = filt_b
		bm.rig.reset_bone_poses()
		bm.actor = b_guard if bid_s == "C4GDI_GUARDIAN" else b_crawler
		bm._turret_angle = 1.4
		bm._has_aimed = true
		var prev_bt: Dictionary = {}
		var max_bt_jump := 0.0
		for fi in 60:
			var dt := 1.0 / 30.0
			bm._clip_time += dt
			if bm._attack_left > 0.0:
				bm._attack_left = maxf(0.0, bm._attack_left - dt)
			if fi == 15 or fi == 30:
				bm.trigger_fire()
			else:
				bm._sample(dt)
			for tb_i: int in bm.turret_bones:
				var r_q: Quaternion = bm.rig.get_bone_pose_rotation(tb_i)
				if prev_bt.has(tb_i):
					max_bt_jump = maxf(max_bt_jump, rad_to_deg((prev_bt[tb_i] as Quaternion).angle_to(r_q)))
				prev_bt[tb_i] = r_q
		verify(max_bt_jump <= 15.0, "建筑 %s 开火切换炮塔无双倍甩头 (maxTurretJump=%.1fdeg)" % [bid_s, max_bt_jump])
		bm.rig.free()
		bm.free()
	# 7.7 特效统一缩放体系 & C&C4 基地/防御塔 4 朝向格子对齐摆放回归
	verify(Cnc4GdiFx.FX_SCALE > 0.5 and Cnc4GdiFx.FX_SCALE < 0.85, "C&C4 2D 特效已接入统一缩紧缩放系数 (FX_SCALE=%.2f)" % Cnc4GdiFx.FX_SCALE)
	verify(Cnc4GdiFx.LASER_WIDTH_SCALE > 0.5 and Cnc4GdiFx.LASER_WIDTH_SCALE < 0.85, "C&C4 激光宽度已接入统一缩紧系数")
	verify(Cnc4Projectile3D.ROCKET_SCALE > 0.5 and Cnc4Projectile3D.ROCKET_SCALE < 1.0 and Cnc4Projectile3D.ROCKET_CENTER_OFFSET.x >= 9.0, "3D 导弹已居中且收敛缩放防截断")
	verify(Cnc4Projectile3D.CANNON_SCALE_LIGHT < Cnc4Projectile3D.CANNON_SCALE_MEDIUM and Cnc4Projectile3D.CANNON_SCALE_MEDIUM < Cnc4Projectile3D.CANNON_SCALE_HEAVY and Cnc4Projectile3D.CANNON_SCALE_HEAVY < 0.85, "3D 加农弹体三档缩放递增且收敛不盖车")
	verify(Cnc4Wreck3D.WRECK_SCALE < 0.85 and Cnc4DropPod3D.POD_SCALE < 0.85, "3D 残骸与空降舱已接入收敛缩放系数")
	var crawler_bd := GameData.get_building("C4GDI_CRAWLER")
	var gacnst_bd := GameData.get_building("GACNST")
	verify(Building.foundation_cells_for_data(crawler_bd, 0) == Vector2i(4, 3) and Building.foundation_cells_for_data(crawler_bd, 2) == Vector2i(4, 3), "爬行者 0/2 朝向为 4x3 格")
	verify(Building.foundation_cells_for_data(crawler_bd, 1) == Vector2i(3, 4) and Building.foundation_cells_for_data(crawler_bd, 3) == Vector2i(3, 4), "爬行者 1/3 朝向旋转为 3x4 格")
	var box0 := Placement.aabb(Building.placement_poly(crawler_bd, 0))
	var box1 := Placement.aabb(Building.placement_poly(crawler_bd, 1))
	verify(box0.size.x > box0.size.y and box1.size.y > box1.size.x and is_equal_approx(box0.size.x, box1.size.y), "爬行者 0/1 朝向占地多边形严格 90° 互换")
	verify(Building.foundation_cells_for_data(gacnst_bd, 0) == Building.foundation_cells_for_data(gacnst_bd, 1), "传统 RA2 建筑占地不受 C&C4 旋转影响（100% 兼容）")
	# 实战验证：MCV 按指定朝向展开 -> 占地 4x3/3x4 + 正面出兵口 + 收起保留朝向 + R 键旋转预览
	var rot_pos: Vector2 = b_crawler.global_position + Vector2(-240, -160)
	var mcv_rot = wb.spawn_unit("C4GDI_MCV", "ally", rot_pos)
	verify(mcv_rot != null, "4 向展开测试：成功生成移动爬行者")
	if mcv_rot != null:
		mcv_rot.hull_angle = PI
		for cand in [Vector2(-240, -160), Vector2(240, -160), Vector2(-240, 160), Vector2(240, 160), Vector2(-280, 0), Vector2(0, -240)]:
			var try_p: Vector2 = wb.snap_build_pos(b_crawler.global_position + cand)
			if wb.construction_deploy_check(mcv_rot, try_p, 2).ok:
				rot_pos = try_p
				mcv_rot.global_position = try_p
				break
		wb.select_unit(mcv_rot, false)
		wb.arm_command("mcv_site")
		verify(wb.can_rotate_build_preview(), "MCV 选址模式允许旋转 C&C4 基地预览")
		var f_init: int = wb._build_facing
		verify(f_init == 2, "进入 mcv_site 自动吸附 MCV 当前车头朝向 (expected=2 got=%d)" % f_init)
		verify(wb.rotate_build_facing(1) and wb._build_facing == 3, "按 R 顺时针旋转朝向 2 -> 3 (西北 3x4)")
		verify(wb.rotate_build_facing(-1) and wb._build_facing == 2, "按 Shift+R 逆时针旋转回朝向 2 (西南 4x3)")
		wb.arm_command("")
		var dep_ok: bool = wb.deploy_construction_vehicle(mcv_rot, true)
		verify(dep_ok, "MCV 朝西南(PI)原地展开成功")
		var deployed_base = null
		for bb in wb.buildings:
			if is_instance_valid(bb) and bb.building_id == "C4GDI_CRAWLER" and bb.global_position.distance_to(wb.snap_build_pos(rot_pos)) < 48.0:
				deployed_base = bb
				break
		verify(deployed_base != null, "已找到刚展开的西南朝向爬行者基地")
		if deployed_base != null:
			verify(deployed_base.cnc4_facing == 2 and int(deployed_base.special.get("cnc4_facing", -1)) == 2, "展开基地继承 MCV 朝向 facing=2 并写入 special 供存档")
			var fext: Vector2 = deployed_base.foundation_half()
			verify(fext.x > fext.y, "朝向 2 展开基地占地为 4x3 (hx=%.1f > hy=%.1f)" % [fext.x, fext.y])
			var exit_pt: Vector2 = deployed_base._spawn_point("C4GDI_HUNTER")
			verify(exit_pt.is_finite() and (exit_pt - deployed_base.global_position).normalized().dot(Vector2.LEFT) > 0.7, "朝向 2(西南/-X) 基地造兵优先从正面大门(-X)驶出")
			deployed_base.set_cnc4_facing(3)
			var fext3: Vector2 = deployed_base.foundation_half()
			var cp_node = deployed_base.get_node_or_null("FootprintPoly")
			verify(deployed_base.cnc4_facing == 3 and fext3.y > fext3.x and cp_node != null and Placement.aabb(cp_node.polygon).size.y > Placement.aabb(cp_node.polygon).size.x, "set_cnc4_facing(3) 同步切换 3x4 占地与碰撞多边形")
			var rep_ok: bool = preload("res://scripts/world/construction_repack.gd").execute(wb, deployed_base, true)
			verify(rep_ok, "朝向 3 爬行者基地收起成功")
			var repacked_mcv = null
			for uu in wb.units:
				if is_instance_valid(uu) and uu.unit_id == "C4GDI_MCV" and uu.global_position.distance_to(wb.snap_build_pos(rot_pos)) < 64.0:
					repacked_mcv = uu
					break
			verify(repacked_mcv != null and Cnc4BuildingModel.facing_from_angle(repacked_mcv.hull_angle) == 3, "收起后新 MCV 保留基地朝向 facing=3")
	wb.armed_build = "C4GDI_GUARDIAN"
	verify(wb.can_rotate_build_preview(), "C&C4 防御塔放置预览支持按 R 旋转")
	wb.armed_build = ""

	# 7.9 C&C4 爬行者机库大门驶出（ProductionExit rollout）、出厂朝向对齐与门前自动疏散
	verify(ProductionExit.supported(b_crawler), "C4GDI_CRAWLER 已接入 ProductionExit 管线")
	verify(ProductionExit.has_door_rollout(b_crawler, GameData.get_unit("C4GDI_HUNTER")), "C4GDI_CRAWLER 地面车辆启用大门驶出 rollout")
	verify(not ProductionExit.has_door_overlay(b_crawler), "C4GDI_CRAWLER 不误入 RA2 SHP door_overlay 切层")
	var hunter_exit_info: Dictionary = b_crawler._resolve_spawn_exit("C4GDI_HUNTER")
	verify(bool(hunter_exit_info.get("rollout", false)) and (hunter_exit_info.get("point", Vector2.INF) as Vector2).is_finite(), "猎手坦克出厂解析返回有效 rollout 路径")
	var hunter_out = wb.spawn_unit("C4GDI_HUNTER", "ally", hunter_exit_info.point, b_crawler, true, true, true)
	verify(hunter_out != null, "成功从进攻爬行者队列出厂猎手坦克")
	if hunter_out != null:
		var exit_dir: Vector2 = b_crawler.cnc4_exit_dir()
		verify(str(hunter_out.special.get("production_exit_stage", "")) == "ramp", "出厂瞬间进入机库大门 ramp 驶出阶段")
		verify(hunter_out.global_position.distance_to(ProductionExit.door_origin(b_crawler)) < 4.0, "出厂瞬间位于爬行者机库门洞内而非外部空地瞬移")
		verify(absf(angle_difference(hunter_out.hull_angle, exit_dir.angle())) < 0.05 and absf(angle_difference(hunter_out._hull_prev, exit_dir.angle())) < 0.05, "出厂瞬间车头与 _hull_prev 严格对齐爬行者大门朝向")
		verify(hunter_out.has_move_order and (hunter_out.move_target - b_crawler.global_position).dot(exit_dir) > 80.0, "无手动集结点时自动派发大门前方疏散集结位，不原地堵门")
		var start_proj: float = (hunter_out.global_position - b_crawler.global_position).dot(exit_dir)
		for _step in 40:
			ProductionExit.tick_rollout(hunter_out, 1.0 / 15.0)
			if not hunter_out.special.has("production_exit_point"):
				break
		var end_proj: float = (hunter_out.global_position - b_crawler.global_position).dot(exit_dir)
		verify(not hunter_out.special.has("production_exit_point") and end_proj > start_proj + 60.0, "猎手沿大门正方向顺滑开出并正常结束 rollout")
		hunter_out.queue_free()
	# 验证旋转后出厂朝向同步更新（facing=2 西南/-X）
	b_crawler.set_cnc4_facing(2)
	var titan_exit_info: Dictionary = b_crawler._resolve_spawn_exit("C4GDI_TITAN")
	verify(bool(titan_exit_info.get("rollout", false)) and ((titan_exit_info.point as Vector2) - b_crawler.global_position).normalized().dot(Vector2.LEFT) > 0.7, "切换朝向 facing=2 后缓存即时刷新，泰坦出厂指向西南大门(-X)")
	var titan_out = wb.spawn_unit("C4GDI_TITAN", "ally", titan_exit_info.point, b_crawler, true, true, true)
	if titan_out != null:
		verify(absf(angle_difference(titan_out.hull_angle, PI)) < 0.05, "facing=2 泰坦出厂车头严格朝西(PI)")
		titan_out.queue_free()
	b_crawler.set_cnc4_facing(Cnc4BuildingModel.DEFAULT_FACING)
	# 验证支援爬行者奥卡空军从机库上方起飞、朝向对齐且不误触发地面 ramp rollout
	var sup_pos: Vector2 = wb.snap_build_pos(b_crawler.global_position + Vector2(260, 0))
	var b_sup_exit = wb._place_building("C4GDI_CRAWLER_SUP", "ally", sup_pos, true)
	verify(b_sup_exit != null, "已放置支援爬行者用于奥卡起飞验证")
	if b_sup_exit != null:
		verify(ProductionExit.supported(b_sup_exit) and not ProductionExit.has_door_rollout(b_sup_exit, GameData.get_unit("C4GDI_ORCA")), "支援爬行者支持 ProductionExit 且奥卡不走地面门 rollout")
		var orca_exit: Dictionary = b_sup_exit._resolve_spawn_exit("C4GDI_ORCA")
		verify((orca_exit.point as Vector2).distance_to(b_sup_exit.global_position) < 40.0, "奥卡直接在支援爬行者机库上方垂直起飞而非外部 130px 刷出")
		var orca_out = wb.spawn_unit("C4GDI_ORCA", "ally", orca_exit.point, b_sup_exit, true, true, false)
		if orca_out != null:
			verify(absf(angle_difference(orca_out.hull_angle, b_sup_exit.cnc4_exit_dir().angle())) < 0.05 and orca_out.has_move_order, "奥卡起飞朝向对齐支援母舰正面并自动飞往集结位")
			orca_out.queue_free()
		b_sup_exit.queue_free()

	# 7.10 C&C4 T1->T2->T3 科技升级体系与局内自由换系（进攻 <-> 防御 <-> 支援）及损毁重构全流程断言
	for ui_icon in ["res://assets/cnc4/gdi/ui/tech_t1.png", "res://assets/cnc4/gdi/ui/tech_t2.png", "res://assets/cnc4/gdi/ui/tech_t3.png"]:
		verify(ResourceLoader.exists(ui_icon), "EA 原版 GDI 科技图标已提取: " + ui_icon)
	verify(GameData.has_ra2_sound("CNC4_TECH_UPGRADE"), "EA 原版 GDI 科技升级音效 CNC4_TECH_UPGRADE 已注册")
	for cid_t in ["C4GDI_CRAWLER", "C4GDI_CRAWLER_DEF", "C4GDI_CRAWLER_SUP"]:
		var sdoc_t: Dictionary = AssetIO.load_json("res://assets/cnc4/gdi/%s/skin.json" % cid_t, {})
		var adoc_t: Dictionary = AssetIO.load_json("res://assets/cnc4/gdi/%s/animations.json" % cid_t, {})
		var has_m2: bool = (sdoc_t.get("meshes", []) as Array).any(func(m): return int(m.get("tech_tier", 1)) == 2)
		var has_m3: bool = (sdoc_t.get("meshes", []) as Array).any(func(m): return int(m.get("tech_tier", 1)) == 3)
		verify(has_m2 and has_m3, "%s 已包含原版 TECH2 与 TECH3 独立 3D 子网格" % cid_t)
		verify(adoc_t.has("UT1-UT2") and adoc_t.has("UT2-UT3") and adoc_t.has("UT2") and adoc_t.has("UT3") and adoc_t.has("UT2_IDLA") and adoc_t.has("UT3_IDLA") and adoc_t.has("T2_BLDA") and adoc_t.has("T3_BLDA"), "%s 已包含全套 T2/T3 变形、待机与开门骨骼动画" % cid_t)
	var titan_skin: Dictionary = AssetIO.load_json("res://assets/cnc4/gdi/C4GDI_TITAN/skin.json", {})
	verify((titan_skin.get("meshes", []) as Array).any(func(m): return int(m.get("tech_tier", 1)) == 2), "C4GDI_TITAN 已包含原版 T2 双联激光炮子网格 GUVEHICLEAE_UPG")

	# HUD 面板挂接验证（展开爬行者基地 + 建筑页签常驻入口）
	wb.funds = 20000.0
	var cmd_state: Dictionary = commander.side_state(wb,"ally")
	verify(not commander.has_upgrade(wb,"ally","Upgrade_GDIDefenseInfantryMedkit") and not cmd_state.has("job"),"新战局重置上局研发和队列")
	var supply_root := Cnc4Progression._root(wb)
	var supply_rules = preload("res://scripts/rules/cnc4_supplies.gd")
	supply_rules.tick(wb,supply_root,30.0)
	var ground: Dictionary = supply_root.get("supply_ground",{})
	verify(not ground.is_empty() and not ground.sites.is_empty(),"实战矿区已绑定水晶投放点")
	if not ground.is_empty():
		var site: Dictionary = ground.sites.filter(func(p): return p.kind == "green")[0]
		var carrier = wb.spawn_unit("C4GDI_HUNTER","ally",site.pos)
		carrier.global_position = site.pos + Vector2(100, 0)
		wb.select_unit(carrier, false)
		verify(wb.command_cursor.resolve(site.pos) == "harvest", "水晶悬停显示采集")
		wb._issue_order(site.pos)
		verify(carrier.has_move_order and carrier.move_target.distance_to(site.pos) < 1.0, "右键水晶精确派遣")
		carrier.global_position = site.pos
		supply_rules.tick(wb,supply_root,0.25)
		verify(carrier.special.get("cnc4_crystal") == "green","猎手可在地图矿区实际拾取绿晶")
		carrier._recompute_bonuses()
		verify(is_equal_approx(carrier.move_speed, carrier._base_speed*0.5),"携带绿晶后真实移动速度减半")
		var prior_points := int(cmd_state.get("points",0))
		var delivery: Vector2 = ground.homes.ally + Vector2(90, 0)
		verify(wb.supply_pointer(delivery).get("kind") == "return", "携晶识别交付区")
		wb._issue_order(delivery)
		verify(carrier.move_target.distance_to(delivery) < 1.0, "右键进入交付区")
		var crate_point: Vector2 = site.pos + Vector2(130, 0)
		ground.drops.push_front({"kind":"veterancy", "pos":crate_point})
		verify(wb.command_cursor.resolve(crate_point) == "harvest", "携晶单位可指定经验箱")
		wb._issue_order(crate_point)
		verify(carrier.move_target.distance_to(crate_point) < 1.0, "右键经验箱派遣")
		ground.drops.pop_front()
		wb.clear_selection()
		carrier.global_position = ground.homes.ally
		supply_rules.tick(wb,supply_root,0.05)
		verify(not carrier.special.has("cnc4_crystal") and cmd_state.points == prior_points+1,"返回出生区当步即时结算升级点（不等待 0.2s 时钟）")
		supply_rules.tick(wb,supply_root,0.25)
		verify(not carrier.special.has("cnc4_crystal") and cmd_state.points == prior_points+1,"返回出生区只结算一次升级点")
	cmd_state.points = 15
	wb.select_building(null)
	scr_bld.hud.select_prod_tab("building")
	var deck_cpanel = scr_bld.hud.prod_box.get_node_or_null("Cnc4CrawlerPanel")
	verify(deck_cpanel != null and deck_cpanel.get_node_or_null("Cnc4TechUpgradeBtn") != null and deck_cpanel.get_node_or_null("Cnc4ClassSwitchBtn") != null and deck_cpanel.get_node_or_null("Cnc4TechUnlockHint") != null, "未选中爬行者时，指令甲板「建筑」页签直接挂载 GDI 科技升级与免费换系面板")
	if deck_cpanel != null:
		var dtbtn: Button = deck_cpanel.get_node("Cnc4TechUpgradeBtn")
		var dsbtn: Button = deck_cpanel.get_node("Cnc4ClassSwitchBtn")
		verify("5 升级点" in dtbtn.text and "免费" in dsbtn.text and not dtbtn.disabled, "建筑页签科技升级按钮明码标示5 升级点、可点击，换系按钮明确标注免费")
		var before_points := int(cmd_state.points)
		dtbtn.pressed.emit()
		verify(cmd_state.get("job",{}).get("asset") == "Upgrade_Tech_Up_Rank1" and cmd_state.points == before_points-5,"点击研发只扣一次 5 个升级点")
		verify(not commander.research(wb,"ally","Upgrade_Tech_Up_Rank1"),"队列内阻止重复下单")
		var codec = preload("res://scripts/save/battle_snapshot.gd").new()
		var saved := var_to_bytes(codec.encode(wb.allied_state))
		wb.allied_state = codec.decode(bytes_to_var(saved))
		cmd_state = commander.side_state(wb,"ally")
		verify(cmd_state.job.asset == "Upgrade_Tech_Up_Rank1" and cmd_state.points == before_points-5,"快照编解码保留研发队列及已扣升级点")
		dsbtn.pressed.emit()
		verify(wb._cnc4_switch_source == b_crawler and wb._cnc4_redeploy_mode, "未选中爬行者时点击建筑页签换系按钮可直接发起自由切换职业")
		wb.cancel_cnc4_class_switch()
		verify(wb._cnc4_switch_source == null and not wb._cnc4_redeploy_mode, "取消自由切换职业后状态完整复原")
	scr_bld.hud.select_prod_tab("defense")
	verify(scr_bld.hud.prod_box.get_node_or_null("Cnc4CrawlerPanel") == null, "切到「防御」页签时不重复挂载科技升级面板")
	scr_bld.hud.select_prod_tab("building")

	wb.select_building(b_crawler)
	scr_bld.hud._refresh_selection()
	var cpanel = scr_bld.hud._command_box.get_node_or_null("Cnc4CrawlerPanel")
	verify(cpanel != null and cpanel.get_node_or_null("Cnc4TechUpgradeBtn") != null and cpanel.get_node_or_null("Cnc4ClassSwitchBtn") != null, "选中 GDI 爬行者时 HUD 挂载科技升级与自由换系面板")
	if cpanel != null:
		var tbtn: Button = cpanel.get_node("Cnc4TechUpgradeBtn")
		var sbtn: Button = cpanel.get_node("Cnc4ClassSwitchBtn")
		verify("5 升级点" in tbtn.text and "免费" in sbtn.text, "科技升级按钮明码标示5 升级点，换系按钮明确标注免费")

	var funds_before_research: float = wb.funds
	# 完整升至 T2 验证：爬行者补给/血量/伤害、泰坦 T2 双联激光、全军增伤与装填提速
	var titan_t = wb.spawn_unit("C4GDI_TITAN", "ally", b_crawler.global_position + Vector2(180, 120))
	verify(titan_t != null and not Cnc4Progression.titan_dual_laser_unlocked(titan_t), "T1 时普通泰坦为单激光")
	BattleRequest.skirmish_config["cnc4_legacy_commands"] = false
	AlliedAbilities.install(titan_t)
	verify(not titan_t.skills.any(func(skill): return skill.id=="allied_cnc4_twin_laser"),"原版模式读入旧技能数组时清理旧 Q")
	verify(Cnc4GdiAbilities.primary_for("C4GDI_TITAN").is_empty() and not Cnc4GdiAbilities.use(titan_t,"allied_cnc4_twin_laser"),"原版泰坦无主动双联指令且拒绝旧快捷键")
	verify(Cnc4GdiAbilities.primary_for("C4GDI_HUNTER").is_empty() and Cnc4GdiAbilities.special_for("C4GDI_COMMANDO") == "allied_cnc4_satchel","猎手和突击队按 EA 指令集分配技能")
	var native_wolf = wb.spawn_unit("C4GDI_WOLF","ally",Vector2(2230,2230))
	var native_state := Cnc4GdiAbilities._state(native_wolf)
	native_state["clip_ammo"] = 1
	verify(Cnc4GdiAbilities.clip_max(native_wolf)>1 and Cnc4GdiAbilities.use(native_wolf,"allied_cnc4_manual"),"狼式部分弹匣可以开始手动装填")
	Cnc4GdiAbilities.tick(native_wolf,0.9)
	verify(not Cnc4GdiAbilities.prepare_fire(native_wolf,null) and Cnc4GdiAbilities.clip_ammo(native_wolf)==1,"手动装填期间禁止攻击")
	Cnc4GdiAbilities.tick(native_wolf,0.11)
	verify(Cnc4GdiAbilities.clip_ammo(native_wolf)==Cnc4GdiAbilities.clip_max(native_wolf) and not native_state.has("manual_remaining"),"手动装填一秒后补满")
	verify(Cnc4GdiAbilities.clip_max(native_wolf)==57 and is_equal_approx(native_wolf.weapon.damage,0.88),"狼式读取 XML 的 57 发弹匣与单发 0.88")
	var native_target = wb.spawn_unit("C4GDI_HUNTER","enemy",Vector2(2330,2230))
	native_target.hull_angle = native_target.global_position.angle_to_point(native_wolf.global_position)
	var before_hit: float = native_target.hp
	var wolf_shot := Projectile.new()
	wolf_shot.setup(native_wolf.global_position,native_target,native_wolf.weapon,0.88,{},"ally",native_wolf)
	wb.projectiles_root.add_child(wolf_shot)
	wolf_shot._explode()
	var expected_hit := CombatMath.with_defense(0.88*Cnc4GdiAbilities.combat_chain_mult(native_wolf.weapon,native_target),native_target.bonuses)
	verify(absf(before_hit-native_target.hp-expected_hit)<0.001,"狼式实际扣血保留小数，期望 %.3f 实际 %.3f" % [expected_hit,before_hit-native_target.hp])
	var sonic = wb.spawn_unit("C4GDI_SHOCKWAVE","ally",Vector2(2230,2260))
	var pulse := Projectile.new()
	pulse.setup(sonic.global_position,native_target,sonic.weapon,0.1,{},"ally",sonic)
	wb.projectiles_root.add_child(pulse)
	pulse._explode()
	var charges_root := Cnc4Progression._root(wb)
	var pulse_hp: float = native_target.hp
	Cnc4GdiAbilities.Native.tick_charges(wb,charges_root,0.49)
	verify(native_target.hp==pulse_hp,"冲击波首次脉冲前不提前扣血")
	Cnc4GdiAbilities.Native.tick_charges(wb,charges_root,1.52)
	var pulse_end: float = native_target.hp
	verify(absf(pulse_hp-pulse_end-CombatMath.with_defense(20.0,native_target.bonuses))<0.001,"冲击波跨帧补齐四次脉冲")
	Cnc4GdiAbilities.Native.tick_charges(wb,charges_root,0.10)
	verify(native_target.hp<pulse_end and charges_root.get("charges",[]).is_empty(),"冲击波延时爆炸一次并清理")
	var native_mastodon = wb.spawn_unit("C4GDI_MASTODON","ally",Vector2(2300,2520))
	verify(not Cnc4GdiAbilities.use(native_mastodon,"allied_cnc4_depth_salvo"),"深水炸弹需要研发")
	var active_upgrades: Dictionary = cmd_state.get_or_add("upgrades",{})
	active_upgrades["Upgrade_GDIVehicleLDepthCharges"] = true
	verify(Cnc4GdiAbilities.use(native_mastodon,"allied_cnc4_depth_salvo") and charges_root.get("charges",[]).size()==10,"研发后按 XML 十个偏移发射深水炸弹")
	Cnc4GdiAbilities.Native.tick_charges(wb,charges_root,10.0)
	verify(charges_root.get("charges",[]).is_empty(),"深水炸弹全部到期")
	active_upgrades.erase("Upgrade_GDIVehicleLDepthCharges")
	BattleRequest.skirmish_config["cnc4_legacy_commands"] = true
	AlliedAbilities.install(titan_t)
	verify(titan_t.skills.filter(func(skill): return skill.id=="allied_cnc4_twin_laser").size()==1,"IronTide 模式恢复一个双联指令")
	var hp_crawler_t1: float = b_crawler.max_hp
	var inc_crawler_t1: float = b_crawler._crawler_income
	verify(not Cnc4Progression.start_research(wb,"ally"), "读档后同一研发不可重复启动")
	Cnc4Progression.tick(wb, 15.0 * BattleClock.NORMAL_SCALE)
	verify(wb.cnc4_tech_tier("ally") == 2 and cmd_state.points == 10 and not cmd_state.has("job") and wb.funds == funds_before_research, "读档后完成 T2 一次，升级点与资金正确")
	var deck_cpanel_t2 = scr_bld.hud.prod_box.get_node_or_null("Cnc4CrawlerPanel")
	if deck_cpanel_t2 != null:
		deck_cpanel_t2._process(0.0)
		verify("9 升级点" in (deck_cpanel_t2.get_node("Cnc4TechUpgradeBtn") as Button).text, "升至 T2 后建筑页签升级按钮自动切换为 T3（9 升级点）")
	verify(b_crawler.max_hp > hp_crawler_t1 + 300.0 and inc_crawler_t1 == 60.0 and b_crawler._crawler_income == 80.0, "T2 进攻爬行者最大生命 +350 且被动补给提升")
	verify(not Cnc4Progression.titan_dual_laser_unlocked(titan_t) and Cnc4Progression.unit_visual_tier(titan_t)==1,"单独升 T2 保持单炮管")
	var guard_max: float = b_guard.max_hp
	var missile_max: float = placed_msl.max_hp
	var missile_range: float = placed_msl.attack_range
	verify(not Cnc4GdiAbilities.is_structure_upgraded(b_guard) and not Cnc4GdiAbilities.is_structure_upgraded(placed_msl),"T2 只解锁防御塔强化指令")
	verify(Cnc4Progression.start_reinforcement(b_guard) and not Cnc4Progression.start_reinforcement(b_guard),"单塔强化不可重复启动")
	verify(Cnc4Progression.start_reinforcement(placed_msl),"另一座塔可以独立开始强化")
	b_guard._process(9.9*BattleClock.NORMAL_SCALE)
	verify(not Cnc4GdiAbilities.is_structure_upgraded(b_guard),"十秒前保持普通护甲")
	b_guard._process(0.11*BattleClock.NORMAL_SCALE)
	verify(b_guard.max_hp==guard_max+150.0 and b_guard.weapon.damage==50 and b_guard.weapon.get("slow_radius",0)==50 and not Cnc4GdiAbilities.is_structure_upgraded(placed_msl),"守护者完成时增加生命和范围减速，导弹塔继续计时")
	placed_msl._process(10.01*BattleClock.NORMAL_SCALE)
	verify(placed_msl.max_hp==missile_max+100.0 and is_equal_approx(placed_msl.attack_range,missile_range*1.25),"导弹塔强化后生命加 100 且射程提高四分之一")
	supply_root = Cnc4Progression._root(wb)
	titan_t.global_position = Vector2(2540,2340)
	if titan_t.special.has("cnc4_crystal"):
		titan_t.global_position = supply_root.supply_ground.homes.ally
		supply_rules.tick(wb,supply_root,0.25)
		titan_t.global_position = Vector2(2540,2340)
	var equipment: Dictionary = supply_root["supply_ground"]
	equipment.drops.push_front({"kind":"equipment","pos":titan_t.global_position})
	supply_rules.tick(wb,supply_root,0.25)
	verify(not titan_t.special.has("cnc4_crate_upgrade") and equipment.drops.front().kind=="equipment","防御职业保留进攻装备箱")
	# This test world starts as defense and creates an offense crawler directly.
	wb.cnc4_crawler_class = "offense"
	supply_rules.tick(wb,supply_root,0.25)
	verify(Cnc4Progression.titan_dual_laser_unlocked(titan_t) and Cnc4Progression.unit_visual_tier(titan_t)==2 and is_equal_approx(Cnc4Progression.unit_damage_mult(titan_t),1.15),"泰坦拾取装备箱后显示双炮管，攻击乘数为 115%%，实际 %s / %.3f / %s" % [titan_t.special.get("cnc4_crate_upgrade",false),Cnc4Progression.unit_damage_mult(titan_t),commander.class_key(wb)])

	# 局内自由换系验证（进攻 -> 防御）：退还旧队列、保留部队与 T2 科技、不重复送兵、防残血白嫖满血、20s 冷却
	b_crawler.enqueue("C4GDI_HUNTER")
	b_crawler._tick_unit_queue(2.0, "C4GDI_HUNTER")
	var paid_before_sw: float = b_crawler.total_production_paid()
	var funds_before_sw: float = wb.funds
	b_crawler.hp = b_crawler.max_hp * 0.65
	var ally_units_before_sw: int = wb.units.filter(func(u): return is_instance_valid(u) and not u._dead and u.side == "ally").size()
	verify(wb.request_cnc4_class_switch(b_crawler), "进攻爬行者发起局内自由换系请求成功")
	var switched_def = wb.choose_cnc4_crawler_class("defense", true)
	verify(switched_def != null and switched_def is Building and switched_def.building_id == "C4GDI_CRAWLER_DEF", "局内免费切换为防御爬行者基地")
	if switched_def != null:
		_verify_class_deck(scr_bld.hud, 12, "C4GDI_JUGGERNAUT")
		verify(wb.funds >= funds_before_sw + paid_before_sw - 1.0, "换系全额退还旧爬行者生产队列已付资金")
		verify(wb.cnc4_tech_tier("ally") == 2 and float(switched_def.data.get("cnc4_shield_max", 0.0)) == 1000.0, "换系后 T2 科技全局继承，新防御爬行者直接拥有 1000 点 T2 能量护盾")
		verify(switched_def.hp / switched_def.max_hp < 0.72 and switched_def.hp / switched_def.max_hp > 0.58, "换系继承残血比例（防残血瞬切回满白嫖）")
		var ally_units_after_sw: int = wb.units.filter(func(u): return is_instance_valid(u) and not u._dead and u.side == "ally").size()
		verify(ally_units_after_sw == ally_units_before_sw, "局内换系保留现有部队且不重复赠送开局附赠单位 (%d == %d)" % [ally_units_after_sw, ally_units_before_sw])
		verify(Cnc4Progression.switch_cooldown_left(wb, "ally") > 15.0 and not Cnc4Progression.switch_reason(wb, switched_def).is_empty(), "换系后进入 20s 冷却防连刷")
		verify(wb.production_prereqs_ok("C4GDI_GUARDIAN", "ally") and wb.production_prereqs_ok("C4GDI_MISSILE", "ally"), "切防御系后立即解锁守护者与导弹防御塔")

		# 继续升至 T3 验证：防御爬行者护盾 1000 -> 1400、解锁防空 ra2_aa、技能 CD -20%
		verify(Cnc4Progression.start_research(wb, "ally"), "在防御爬行者上启动 T3 三级科技研发")
		Cnc4Progression.tick(wb, 22.0 * BattleClock.NORMAL_SCALE)
		verify(wb.cnc4_tech_tier("ally") == 3, "T3 三级科技研发完成")
		var deck_cpanel_t3 = scr_bld.hud.prod_box.get_node_or_null("Cnc4CrawlerPanel")
		if deck_cpanel_t3 != null:
			deck_cpanel_t3._process(0.0)
			var dt3_btn: Button = deck_cpanel_t3.get_node("Cnc4TechUpgradeBtn")
			verify("已满级" in dt3_btn.text and dt3_btn.disabled, "升至 T3 后建筑页签升级按钮显示已满级并禁用")
		verify(float(switched_def.data.get("cnc4_shield_max", 0.0)) == 1400.0 and not switched_def.weapon.ra2_aa and not switched_def.weapon.get("crawler_aux",false), "T3 防御爬行者护盾升至 1400，双炮仍只对地")
		verify(is_equal_approx(Cnc4Progression.ability_cd_mult(titan_t),1.0) and is_equal_approx(Cnc4Progression.unit_damage_mult(titan_t),1.15), "T3 保留装备效果且不额外修改技能冷却")

		# 爬行者损毁后有存活部队触发 15s 轨道重构倒计时并自动重降，不误判败北
		for extra_u in wb.units.duplicate():
			if is_instance_valid(extra_u) and extra_u.side == "ally" and extra_u.unit_id in Cnc4Progression.CRAWLER_MCVS:
				extra_u._dead = true
				wb.units.erase(extra_u)
				extra_u.queue_free()
		switched_def._die(false)
		verify(not wb.ended and Cnc4Progression.respawn_left(wb, "ally") > 10.0, "爬行者损毁且仍有友军存活时启动 15s 轨道重构倒计时，不直接判负")
		Cnc4Progression.tick(wb, 16.0 * BattleClock.NORMAL_SCALE)
		verify(wb.has_gdi_crawler("ally") and wb.cnc4_tech_tier("ally") == 3, "轨道重构倒计时结束后自动重降爬行者且保留 T3 科技")

		# 7.11 进攻系补全全员 10 个新增单位：3D/语音资源、T1/T2/T3 科技门控、折射链式攻击与新主动技能实测
		var new_offense_ids: Array[String] = [
			"C4GDI_BULLDOG", "C4GDI_TALON", "C4GDI_STRIKER", "C4GDI_WOLF",
			"C4GDI_COMMANDO", "C4GDI_SHOCKWAVE", "C4GDI_SANDSTORM",
			"C4GDI_MAMMOTH", "C4GDI_MASTODON", "C4GDI_REFRACTOR"
		]
		var t1_new: Array[String] = ["C4GDI_BULLDOG", "C4GDI_TALON", "C4GDI_STRIKER", "C4GDI_WOLF"]
		var t2_new: Array[String] = ["C4GDI_COMMANDO", "C4GDI_SHOCKWAVE", "C4GDI_SANDSTORM"]
		var t3_new: Array[String] = ["C4GDI_MAMMOTH", "C4GDI_MASTODON", "C4GDI_REFRACTOR"]
		for nuid in new_offense_ids:
			var nud: Dictionary = GameData.get_unit(nuid)
			verify(not nud.is_empty() and str(nud.get("faction", "")) == "gdi", "%s 已登记为 GDI 单位" % nuid)
			var mdir: String = str(nud.get("cnc4_model", ""))
			verify(AssetIO.has_json(mdir + "skin.json") and AssetIO.has_json(mdir + "animations.json") and FileAccess.file_exists(mdir + "button.png"), "%s 3D 模型/动画/图标文件完整" % nuid)
			verify(not Cnc4GdiAbilities.primary_for(nuid).is_empty(), "%s 已绑定原生 Q 技能" % nuid)
			var nvoice: Dictionary = nud.get("voice", {})
			verify(GameData.has_ra2_sound(str(nvoice.get("select", ""))) and GameData.has_ra2_sound(str(nvoice.get("attack", ""))), "%s 已注册真声 select/attack 语音" % nuid)
			if nuid != "C4GDI_COMMANDO":
				var sk_json: Variant = AssetIO.load_json(mdir + "skin.json", {})
				var dmg_f: String = str((sk_json as Dictionary).get("damage_texture", "")) if sk_json is Dictionary else ""
				verify(not dmg_f.is_empty() and FileAccess.file_exists(mdir + dmg_f), "%s 受损贴图 %s 存在" % [nuid, dmg_f])
		# 切换回进攻爬行者校验 T1/T2/T3 科技门控
		Cnc4Progression.tick(wb, 25.0 * BattleClock.NORMAL_SCALE)
		var cur_craw: Building = null
		for b_cand in wb.buildings:
			if is_instance_valid(b_cand) and not b_cand._dead and b_cand.side == "ally" and not b_cand.is_queued_for_deletion() and b_cand.building_id in Battle.GDI_CRAWLER_BUILDINGS and Cnc4Progression.crawler_class_of(b_cand) == wb.cnc4_crawler_class:
				cur_craw = b_cand
				break
		if cur_craw != null and cur_craw.building_id != "C4GDI_CRAWLER":
			cur_craw._process(3.5 * BattleClock.NORMAL_SCALE)
			verify(wb.request_cnc4_class_switch(cur_craw), "重构后爬行者展开完成可再次切换回进攻系")
			cur_craw = wb.choose_cnc4_crawler_class("offense", true)
		var off_craw: Building = cur_craw
		verify(off_craw != null and off_craw.building_id == "C4GDI_CRAWLER" and off_craw.buildable.size() >= 14, "进攻爬行者具备完整 14 项产线")
		Cnc4Progression.set_tech_tier(wb, "ally", 1, false)
		for uid1 in t1_new:
			verify(off_craw.can_queue(uid1), "T1 科技下可生产 %s" % uid1)
		for uid2 in t2_new:
			verify(not off_craw.can_queue(uid2) and ("T2" in off_craw.queue_block_reason(uid2)), "T1 科技下 %s 被 T2 门控锁定" % uid2)
		for uid3 in t3_new:
			verify(not off_craw.can_queue(uid3) and ("T3" in off_craw.queue_block_reason(uid3)), "T1 科技下 %s 被 T3 门控锁定" % uid3)
		Cnc4Progression.set_tech_tier(wb, "ally", 2, false)
		for uid2b in t2_new:
			verify(off_craw.can_queue(uid2b), "升至 T2 后解锁 %s" % uid2b)
		for uid3b in t3_new:
			verify(not off_craw.can_queue(uid3b), "T2 科技下 %s 仍需 T3 科技" % uid3b)
		Cnc4Progression.set_tech_tier(wb, "ally", 3, false)
		for uid3c in t3_new:
			verify(off_craw.can_queue(uid3c), "升至 T3 后解锁 %s" % uid3c)
		# 全员生成 + 折射链式激光 + 4 个新主动 Q 技能 + 利爪喷气跃迁 E 技能实测
		var spawned_new: Dictionary = {}
		for idx_n in new_offense_ids.size():
			var nuid2: String = new_offense_ids[idx_n]
			var sp_u = wb.spawn_unit(nuid2, "ally", Vector2(1650.0 + float(idx_n % 5) * 65.0, 1420.0 + float(idx_n / 5) * 65.0))
			verify(sp_u != null and is_instance_valid(sp_u) and sp_u.hp > 0.0, "%s 可正常生成于战场" % nuid2)
			spawned_new[nuid2] = sp_u
		var dummy_a = wb.spawn_unit("C4GDI_MAMMOTH", "enemy", Vector2(2100.0, 1420.0))
		var dummy_b = wb.spawn_unit("C4GDI_MAMMOTH", "enemy", Vector2(2180.0, 1450.0))
		var ref_u = spawned_new["C4GDI_REFRACTOR"]
		ref_u.global_position = Vector2(1950.0, 1420.0)
		var line_unit = wb.spawn_unit("C4GDI_HUNTER", "enemy", Vector2(2025, 1420))
		var friendly_line = wb.spawn_unit("C4GDI_HUNTER", "ally", Vector2(2055, 1420))
		var db_hp0: float = dummy_b.hp
		var primary_hp: float = dummy_a.hp
		var line_hp: float = line_unit.hp
		var friendly_hp: float = friendly_line.hp
		ref_u._fire_shot(dummy_a)
		verify(dummy_a.hp < primary_hp and line_unit.hp < line_hp, "折射主炮同时命中主目标和射线上的敌军")
		verify(dummy_b.hp == db_hp0 and friendly_line.hp == friendly_hp, "折射主炮排除射线外目标和线上友军")
		var ref_hp_before: float = dummy_a.hp
		verify(not Cnc4GdiAbilities.use(ref_u,"allied_cnc4_refract_shield"), "未研发折射装甲不能激活")
		verify(commander.research(wb,"ally","Upgrade_RefractionArmor"), "折射装甲通过真实研发入口下单")
		commander.tick_jobs(wb,1.0)
		ref_u._cd_timer = 0.0
		ref_u.hull_angle = 0.0
		verify(Cnc4GdiAbilities.use(ref_u, "allied_cnc4_refract_shield"), "折射棱镜 Q 棱镜折射护盾可激活")
		verify(dummy_a.hp == ref_hp_before, "激活护盾不会对周围目标造成伤害")
		verify(float(ref_u.special.get("cnc4_ab", {}).get("shield_flash", 0.0)) > 0.30, "棱镜折射护盾开启瞬间触发 3D 护盾充能闪光")
		verify(Cnc4BuildingModel.shared_shield_mesh() != null, "共享 3D 护盾穹顶网格可正常加载")
		Cnc4GdiAbilities.tick(ref_u, 0.60)
		var ref_retaliate_before: float = dummy_a.hp
		ref_u.receive_hit(120.0, "cannon", {}, dummy_a, "AP")
		verify(dummy_a.hp < ref_retaliate_before and float(ref_u.special.get("cnc4_ab", {}).get("shield_flash", 0.0)) > 0.20, "棱镜折射护盾持续期受击可触发护盾波纹并自动反弹棱镜激光伤害")
		var hp_before_rear: float = ref_u.hp
		var source_before: float = dummy_a.hp
		ref_u.hull_angle = PI
		ref_u.receive_hit(60.0,"cannon",{},dummy_a)
		verify(ref_u.hp < hp_before_rear and dummy_a.hp == source_before,"后方炮击不触发反射")
		ref_u.hull_angle = 0.0
		var before_rocket: float = ref_u.hp
		ref_u.receive_hit(60.0,"rocket",{},dummy_a)
		verify(ref_u.hp < before_rocket and dummy_a.hp == source_before,"正面火箭穿过反射盾")
		var cmd_u = spawned_new["C4GDI_COMMANDO"]
		# EA GDICommandoA.xml 双武器分离断言：主武器 FXWEAPON01 发射导弹(对地/对空)，对地同步由 FXWEAPON02 发射加农步枪，对空仅射导弹
		verify(str(cmd_u.weapon.get("cnc4_fx", "")) == "commando_rocket" and bool(cmd_u.weapon.get("ra2_aa", false)), "GDI 突击队员主武器为对地/对空导弹发射器 (commando_rocket)")
		var cmd_paired: Dictionary = cmd_u.weapon.get("cnc4_paired_weapon", {})
		verify(str(cmd_paired.get("cnc4_fx", "")) == "commando_cannon" and not bool(cmd_paired.get("ra2_aa", true)) and str(cmd_paired.get("muzzle_bone", "")) == "FXWEAPON02", "GDI 突击队员联动副武器为仅对地加农步枪 (commando_cannon @ FXWEAPON02)")
		verify(GameData.has_ra2_sound("CNC4_C4GDI_COMMANDO_rocket_fire") and GameData.has_ra2_sound("CNC4_C4GDI_COMMANDO_fire"), "GDI 突击队员导弹与加农开火音效均已独立注册")
		var proj_root: Node = wb.projectiles_root
		var before_cnt: int = proj_root.get_child_count()
		cmd_u.global_position = dummy_a.global_position + Vector2(-140.0, 0.0)
		cmd_u._fire_shot(dummy_a, true)
		var g_fxs: Array[String] = []
		for pi in range(before_cnt, proj_root.get_child_count()):
			var pr = proj_root.get_child(pi)
			if pr is Projectile:
				g_fxs.append(str(pr.cnc4_fx))
		verify(g_fxs.has("commando_rocket") and g_fxs.has("commando_cannon") and g_fxs.size() == 2, "GDI 突击队员对地开火同步发射 1 枚导弹 + 1 枚加农弹 (actual=%s)" % str(g_fxs))
		var enemy_air = wb.spawn_unit("C4GDI_ORCA", "enemy", cmd_u.global_position + Vector2(150.0, 0.0))
		var before_air_cnt: int = proj_root.get_child_count()
		cmd_u._fire_shot(enemy_air, true)
		var a_fxs: Array[String] = []
		for pi2 in range(before_air_cnt, proj_root.get_child_count()):
			var pr2 = proj_root.get_child(pi2)
			if pr2 is Projectile:
				a_fxs.append(str(pr2.cnc4_fx))
		verify(a_fxs.size() == 1 and a_fxs[0] == "commando_rocket", "GDI 突击队员对空开火仅发射导弹、不触发对地加农 (actual=%s)" % str(a_fxs))
		enemy_air.queue_free()
		cmd_u.global_position = dummy_a.global_position + Vector2(-70.0, 0.0)
		var c4_hp0: float = dummy_a.hp
		verify(Cnc4GdiAbilities.use(cmd_u, "allied_cnc4_c4_blast"), "GDI 突击队员 Q C4 震荡炸药可激活")
		verify(dummy_a.hp < c4_hp0 - 150.0, "C4 震荡炸药对 130px 内敌军造成重创")
		var mam_u = spawned_new["C4GDI_MAMMOTH"]
		mam_u.global_position = dummy_b.global_position + Vector2(-110.0, 0.0)
		verify(Cnc4GdiAbilities.use(mam_u, "allied_cnc4_taunt_shield"), "猛犸坦克 Q 激光嘲讽护盾可激活")
		verify(dummy_b.attack_target == mam_u, "激光嘲讽护盾强迫 280px 内敌军转火攻击猛犸")
		verify(float(mam_u.special.get("cnc4_ab", {}).get("shield_flash", 0.0)) > 0.30, "猛犸坦克 Q 护盾开启触发 3D 护盾充能闪光")
		var mas_u = spawned_new["C4GDI_MASTODON"]
		mas_u.global_position = dummy_b.global_position + Vector2(-95.0, 0.0)
		var dc_hp0: float = dummy_b.hp
		verify(Cnc4GdiAbilities.use(mas_u, "allied_cnc4_depth_charge"), "乳齿象 Q 深水震荡炸弹可激活")
		verify(dummy_b.hp < dc_hp0 - 150.0, "深水震荡炸弹对 180px 内敌军造成爆破重创")
		var tal_u = spawned_new["C4GDI_TALON"]
		verify(not bool(GameData.get_unit("C4GDI_TALON").get("move", {}).get("turret", true)) and not tal_u._has_turret and tal_u._weapon_uses_hull(), "利爪导弹机甲对齐 EA WeaponSlotHardpoint 无炮塔模式（机身转向瞄准）")
		# 验证背对目标时不会背身偷射，且静止开火会真实把机身转正到 EA AcceptableAimDelta(22.5°) 内
		var tal_target = wb.spawn_unit("C4GDI_TROOPER", "enemy", tal_u.global_position + Vector2(0.0, -180.0))
		tal_u.hull_angle = PI * 0.5
		tal_u.turret_angle = PI * 0.5
		tal_u.velocity = Vector2.ZERO
		tal_u.has_move_order = false
		tal_u.order_target(tal_target, false, false)
		verify(not tal_u._weapon_aligned(tal_target), "利爪导弹机甲背对目标 180° 时拒绝背身开火")
		var tal_aim_ang: float = (tal_target.global_position - tal_u.global_position).angle()
		for _ti in 45:
			tal_u._physics_process(1.0 / 30.0)
		verify(absf(angle_difference(tal_u.hull_angle, tal_aim_ang)) <= deg_to_rad(22.5) and tal_u._weapon_aligned(tal_target), "利爪导弹机甲开火前已将机身平滑转向目标至 ±22.5° 内 (err=%.1f°)" % rad_to_deg(absf(angle_difference(tal_u.hull_angle, tal_aim_ang))))
		tal_target.queue_free()
		var tal_dest: Vector2 = tal_u.global_position + Vector2(180.0, 0.0)
		verify(Cnc4GdiAbilities.use(tal_u, "allied_cnc4_jump", tal_dest) and tal_u.special.has("cnc4_jump"), "利爪导弹机甲 E 喷气跃迁可启动")

		# 7.12 爬行者炮台 T1/T2/T3 科技门控、补提动画、冲击波四轮、折射棱镜无穿模炮塔与 MetaProgress 血量倍率叠加回归
		var mcv_off_g = wb.spawn_unit("C4GDI_MCV", "ally", off_craw.global_position + Vector2(-180.0, 140.0))
		var mcv_def_g = wb.spawn_unit("C4GDI_MCV_DEF", "ally", off_craw.global_position + Vector2(-110.0, 140.0))
		var mcv_sup_g = wb.spawn_unit("C4GDI_MCV_SUP", "ally", off_craw.global_position + Vector2(-40.0, 140.0))
		var def_craw_g = wb._place_building("C4GDI_CRAWLER_DEF", "ally", off_craw.global_position + Vector2(210.0, 140.0), true)
		# 模拟局外 MetaProgress hp_bonus（1.2875x，T1 3000 -> 3862.5）校验升级 T2/T3 血量增量不被吞
		Cnc4Progression.set_tech_tier(wb, "ally", 1, false)
		var meta_mult := 1.2875
		off_craw.max_hp = 3000.0 * meta_mult
		off_craw.hp = off_craw.max_hp
		off_craw.special.erase("cnc4_hp_mult")
		Cnc4Progression.apply_to_building(off_craw, 1, false)
		verify(off_craw.weapon.is_empty() and def_craw_g.weapon.is_empty() and mcv_off_g.weapon.is_empty() and mcv_def_g.weapon.is_empty() and mcv_sup_g.weapon.is_empty(),
			"T1 科技下三系爬行者基地与移动 MCV 均严格清空武器、杜绝封闭平顶幽灵开火")
		verify(not Cnc4GdiAbilities.prepare_fire(off_craw, dummy_a) and not Cnc4GdiAbilities.prepare_fire(mcv_off_g, dummy_a),
			"T1 科技下 prepare_fire 兜底拒绝爬行者开火")
		Cnc4Progression.set_tech_tier(wb, "ally", 2, false)
		verify(not off_craw.weapon.is_empty() and not bool(off_craw.weapon.get("ra2_aa", true)) and is_equal_approx(off_craw.max_hp, (3000.0 + 350.0) * meta_mult),
			"升至 T2 后进攻爬行者解锁双联主炮（非防空）且正确叠加 MetaProgress 血量倍率 (max_hp=%.1f)" % off_craw.max_hp)
		verify(not mcv_off_g.weapon.is_empty() and not mcv_sup_g.weapon.is_empty() and mcv_def_g.weapon.is_empty(),
			"升至 T2 后进攻/支援 MCV 解锁移动自卫炮，防御 MCV 严格按 EA POTENTIAL_WEAPON 保持移动态不开火")
		verify(not def_craw_g.weapon.is_empty() and Cnc4GdiAbilities.clip_max(def_craw_g) == 2,
			"升至 T2 后防御爬行者基地解锁前炮塔双联重炮（2 发弹匣）")
		Cnc4Progression.set_tech_tier(wb, "ally", 3, false)
		verify(not off_craw.weapon.ra2_aa and not mcv_off_g.weapon.ra2_aa and off_craw.weapon.crawler_aux and mcv_off_g.weapon.crawler_aux and mcv_off_g._has_anti_air_weapon and not def_craw_g.weapon.ra2_aa and is_equal_approx(off_craw.max_hp, (3000.0 + 800.0) * meta_mult),
			"升至 T3 后进攻爬行者基地/MCV 解锁防空副炮且正确叠加 T3 血量增量与 MetaProgress 倍率 (max_hp=%.1f)" % off_craw.max_hp)
		verify(Cnc4GdiAbilities.clip_max(def_craw_g) == 4, "升至 T3 后防御爬行者基地升出后双联塔楼并扩容至 EA 原版 4 发弹匣")
		# 校验补提动画与骨骼名表
		var a_mcv: Dictionary = AssetIO.load_json("res://assets/cnc4/gdi/C4GDI_MCV/animations.json", {})
		var a_mcv_def: Dictionary = AssetIO.load_json("res://assets/cnc4/gdi/C4GDI_MCV_DEF/animations.json", {})
		var a_tit: Dictionary = AssetIO.load_json("res://assets/cnc4/gdi/C4GDI_TITAN/animations.json", {})
		var a_str: Dictionary = AssetIO.load_json("res://assets/cnc4/gdi/C4GDI_STRIKER/animations.json", {})
		var a_cmd: Dictionary = AssetIO.load_json("res://assets/cnc4/gdi/C4GDI_COMMANDO/animations.json", {})
		var s_shk: Dictionary = AssetIO.load_json("res://assets/cnc4/gdi/C4GDI_SHOCKWAVE/skin.json", {})
		verify(a_mcv.has("IDLA_T2") and a_mcv.has("IDLA_T3") and a_mcv.has("MOVA_T2") and a_mcv.has("MOVA_T3") and a_mcv.has("MOVD_T2") and a_mcv.has("MOVD_T3"),
			"C4GDI_MCV 补提完整 T2/T3 升炮台与移动动画 (IDLA/MOVA/MOVD_T2/T3)")
		verify(a_mcv_def.has("IDLA_T2") and a_mcv_def.has("MOVA_T2") and a_mcv_def.has("TRNL_T2") and a_mcv_def.has("TRNR_T2"),
			"C4GDI_MCV_DEF 补提完整 T2 待机/移动/转向动画")
		verify(a_tit.has("ATKB") and a_tit.has("ATKC") and a_str.has("EMPA") and a_cmd.has("ATKA") and a_cmd.has("ATKB") and a_cmd.has("ATKC") and a_cmd.has("DIED"),
			"泰坦 ATKB/C、强袭者 EMPA、突击队员 ATKA/B/C/DIED 补提完整")
		var shk_bnames: Array[String] = []
		for sb in s_shk.get("bones", []):
			shk_bnames.append(str(sb.get("name", "")).to_upper())
		verify(shk_bnames.has("GP_TYRE_01") and shk_bnames.has("GP_TYRE_02") and shk_bnames.has("GP_TYRE_03") and shk_bnames.has("GP_TYRE_04"),
			"冲击波炮兵车 4 轮骨骼 GP_TYRE_01..04 解码完整")
		verify(not bool(GameData.get_unit("C4GDI_REFRACTOR").get("move", {}).get("turret", true)) and not ref_u._has_turret,
			"折射棱镜坦克对齐 EA WeaponSlotHardpoint 关闭穿模独立转塔")
		verify(not bool(GameData.get_unit("C4GDI_MCV_DEF").get("move", {}).get("turret", true)) and not mcv_def_g._has_turret,
			"防御移动爬行者对齐 EA POTENTIAL_WEAPON 关闭炮塔旋转")
		verify(Cnc4Wreck3D.profile_for("C4GDI_MAMMOTH") == "debris_large_col" and Cnc4Wreck3D.profile_for("C4GDI_MASTODON") == "debris_large_col" and Cnc4Wreck3D.profile_for("C4GDI_REFRACTOR") == "debris_large_col",
			"T3 重型单位 (猛犸/乳齿象/折射棱镜) 3D 残骸分级为 debris_large_col")
		verify(Cnc4Wreck3D.profile_for("C4GDI_BULLDOG") == "debris_small_col" and Cnc4Wreck3D.profile_for("C4GDI_TALON") == "debris_small_col" and Cnc4Wreck3D.profile_for("C4GDI_STRIKER") == "debris_small_col",
			"轻型单位 (斗牛犬/利爪/强袭者) 3D 残骸分级为 debris_small_col")
		# 7.13 C&C4 导弹/加农齐射目标中途被击杀释放后，后续在途弹体正常引爆销毁、不滞留地面
		var volley_src = wb.spawn_unit("C4GDI_SANDSTORM", "ally", off_craw.global_position + Vector2(-120.0, 220.0))
		var volley_grd = wb._place_building("C4GDI_GUARDIAN", "ally", off_craw.global_position + Vector2(-40.0, 240.0), true)
		var volley_tgt = wb.spawn_unit("C4GDI_HUNTER", "enemy", off_craw.global_position + Vector2(180.0, 220.0))
		if volley_src != null and volley_grd != null and volley_tgt != null:
			volley_tgt.hp = 500.0
			volley_tgt._cd_timer = 999.0
			var p_freed_r := Projectile.new()
			p_freed_r.setup(volley_src.global_position, volley_tgt, volley_src.weapon, 25.0, {}, "ally", volley_src)
			wb.projectiles_root.add_child(p_freed_r)
			var p_freed_g := Projectile.new()
			p_freed_g.setup(volley_grd.global_position, volley_tgt, volley_grd.weapon, 40.0, {}, "ally", volley_grd)
			wb.projectiles_root.add_child(p_freed_g)
			# 模拟前一发先击杀并彻底释放目标，后续在途弹体到达后引爆
			volley_tgt.free()
			p_freed_r._explode()
			p_freed_g._explode()
			verify(p_freed_r.is_queued_for_deletion() and p_freed_g.is_queued_for_deletion(),
				"目标中途阵亡释放后，在途 C&C4 导弹与守护者炮弹均正常引爆并销毁、不滞留地面")
			volley_src.queue_free()
			volley_grd.queue_free()

		mcv_off_g.queue_free()
		mcv_def_g.queue_free()
		mcv_sup_g.queue_free()
		def_craw_g.queue_free()

	# 7.14 单爬行者硬限制与空降未落地隐藏回归（禁止多造基地 / 禁止非换系重入双基地 / 降落前禁产并延迟触地生成护航）
	var gdi_cat: Array = GameData.faction_unit_catalog("gdi")
	for cid_mcv in Cnc4Progression.CRAWLER_MCVS:
		verify(not (cid_mcv in gdi_cat), "GDI 生产目录不包含 %s（禁止造额外爬行者）" % cid_mcv)
		verify(not GameData.unit_in_production_catalog(cid_mcv), "%s 不在可生产单位目录内" % cid_mcv)
		verify(not GameData.unit_production_block_reason(cid_mcv).is_empty(), "%s 被 unit_production_block_reason 拦截" % cid_mcv)
		verify(not wb.limit_reason(cid_mcv, "ally").is_empty(), "已有爬行者时 limit_reason 拦截 %s" % cid_mcv)
	for cid_bld in Cnc4Progression.CRAWLER_BUILDINGS:
		verify(not GameData.building_production_block_reason(cid_bld).is_empty(), "%s 被 building_production_block_reason 拦截" % cid_bld)
		verify(not wb.limit_reason(cid_bld, "ally").is_empty(), "已有爬行者时 limit_reason 拦截 %s" % cid_bld)
	var live_craw := Cnc4Progression.find_crawler(wb, "ally")
	if live_craw is Building:
		for cid_mcv in Cnc4Progression.CRAWLER_MCVS:
			verify(not live_craw.buildable.has(cid_mcv) and not live_craw.can_queue(cid_mcv) and not live_craw.enqueue(cid_mcv),
				"爬行者基地产线不包含且拒绝下单 %s" % cid_mcv)
		var craw_cnt_before: int = wb.buildings.filter(func(b): return is_instance_valid(b) and not b._dead and b.side == "ally" and b.building_id in Battle.GDI_CRAWLER_BUILDINGS).size()
		wb.choose_cnc4_crawler_class("defense", true)
		var craw_cnt_after: int = wb.buildings.filter(func(b): return is_instance_valid(b) and not b._dead and b.side == "ally" and b.building_id in Battle.GDI_CRAWLER_BUILDINGS).size()
		verify(craw_cnt_after == craw_cnt_before, "已有爬行者时非换系调用 choose_cnc4_crawler_class 不生成第二个基地 (%d -> %d)" % [craw_cnt_before, craw_cnt_after])
		# 模拟有头降落中状态：降落未触地前禁止排产；触地回调触发后恢复并释放延迟护航
		live_craw.special["cnc4_drop_left"] = Cnc4DropPod3D.DROP_SECONDS
		live_craw.special["cnc4_opening_escort"] = "offense"
		verify(live_craw.is_cnc4_orbital_dropping(), "空降未落地前 is_cnc4_orbital_dropping() 为 true")
		verify(not live_craw.queue_block_reason("C4GDI_HUNTER").is_empty(), "空降未落地前禁止爬行者提前排产")
		var trp_before: int = wb.units.filter(func(u): return is_instance_valid(u) and not u._dead and u.side == "ally" and u.unit_id == "C4GDI_TROOPER").size()
		live_craw.on_cnc4_orbital_touchdown()
		var trp_after: int = wb.units.filter(func(u): return is_instance_valid(u) and not u._dead and u.side == "ally" and u.unit_id == "C4GDI_TROOPER").size()
		verify(not live_craw.is_cnc4_orbital_dropping() and trp_after == trp_before + 2, "触地回调解除空降隐藏并补齐开局附赠单位 (%d -> %d)" % [trp_before, trp_after])
	# MCV 形态轨道空降隐藏与触地解禁验证
	var mcv_drop_u = wb.spawn_unit("C4GDI_MCV", "ally", wb.player_start() + Vector2(-240.0, 120.0))
	if mcv_drop_u != null:
		mcv_drop_u.special["cnc4_drop_left"] = Cnc4DropPod3D.DROP_SECONDS
		mcv_drop_u.special["cnc4_drop_class"] = "offense"
		verify(mcv_drop_u.is_cnc4_orbital_dropping(), "MCV 空降未触地前 is_cnc4_orbital_dropping() 为 true")
		mcv_drop_u._physics_process((Cnc4DropPod3D.DROP_SECONDS + 0.1) * BattleClock.NORMAL_SCALE)
		verify(not mcv_drop_u.is_cnc4_orbital_dropping(), "MCV 空降倒计时结束后触地显形")
		mcv_drop_u.queue_free()

	scr_bld.queue_free()
	await get_tree().process_frame

	# 7.15 C&C4 爬行者步兵 / 载具 / 空军三轨并行建造回归（不依赖 RA2 局外科技）
	BattleRequest.configure_skirmish(MatchRules.RA2, {
		"country": "GDI (C&C4)",
		"enemy_country": "苏俄",
		"map_layout": "coast",
		"map_size": 3200,
		"starting_funds": 50000,
		"opening": "prebuilt",
		"fog_of_war": false,
		"cnc4_crawler_class": "support",
	})
	var scr_par = load("res://scenes/battle.tscn").instantiate()
	add_child(scr_par)
	await get_tree().process_frame
	var wp = scr_par.battle
	var hud_p = scr_par.hud
	wp.paused = false
	wp.funds = 50000.0
	var sup_craw = Cnc4Progression.find_crawler(wp, "ally")
	verify(sup_craw is Building and sup_craw.building_id == "C4GDI_CRAWLER_SUP", "并行回归开局拥有支援爬行者")
	if sup_craw is Building:
		var Parallel = sup_craw.Parallel
		verify(Parallel.enabled(sup_craw), "C&C4 爬行者无需 RA2 局外科技默认开启并行队列")
		var inf_id := "C4GDI_ENGINEER"
		var veh_id := "C4GDI_SHEPPARD"
		var air_id := "C4GDI_ORCA"
		hud_p.select_prod_tab("infantry")
		verify(hud_p._prod_buttons.has(inf_id), "支援系步兵页签展示 %s" % inf_id)
		hud_p._prod_buttons[inf_id].pressed.emit()
		hud_p.select_prod_tab("vehicle")
		verify(hud_p._prod_buttons.has(veh_id), "支援系载具页签展示 %s" % veh_id)
		hud_p._prod_buttons[veh_id].pressed.emit()
		hud_p.select_prod_tab("air")
		verify(hud_p._prod_buttons.has(air_id), "支援系空军页签展示 %s" % air_id)
		hud_p._prod_buttons[air_id].pressed.emit()
		verify(sup_craw.production.has(inf_id) and sup_craw.production.has(veh_id) and sup_craw.production.has(air_id),
			"经真实 HUD 侧栏步兵/载具/空军三页签同时入队成功: " + str(sup_craw.production))
		var funds_p0: float = wp.funds
		sup_craw._process(1.0)
		verify(sup_craw.queue_elapsed(inf_id) > 0.0 and sup_craw.queue_elapsed(veh_id) > 0.0 and sup_craw.queue_elapsed(air_id) > 0.0,
			"单帧推进同步增长步兵(%.2f)/载具(%.2f)/空军(%.2f)三条产线进度" % [sup_craw.queue_elapsed(inf_id), sup_craw.queue_elapsed(veh_id), sup_craw.queue_elapsed(air_id)])
		verify(is_equal_approx(funds_p0 - wp.funds, sup_craw.total_production_paid()),
			"三轨同时扣费精确等于 total_production_paid")
		hud_p.select_prod_tab("infantry")
		verify(hud_p._queue_uid(sup_craw) == inf_id and hud_p._queue_runs(sup_craw).size() == 1, "步兵页签独立展示步兵队列")
		hud_p.select_prod_tab("vehicle")
		verify(hud_p._queue_uid(sup_craw) == veh_id and hud_p._queue_runs(sup_craw).size() == 1, "载具页签独立展示载具队列")
		hud_p.select_prod_tab("air")
		verify(hud_p._queue_uid(sup_craw) == air_id and hud_p._queue_runs(sup_craw).size() == 1, "空军页签独立展示空军队列")
		# 单独暂停空军不影响步兵和载具，is_cnc4_producing 仍为 true
		var inf_e0: float = sup_craw.queue_elapsed(inf_id)
		var veh_e0: float = sup_craw.queue_elapsed(veh_id)
		var air_e0: float = sup_craw.queue_elapsed(air_id)
		sup_craw.production_right_click(air_id)
		sup_craw._process(1.0)
		verify(sup_craw.queue_elapsed(air_id) == air_e0 and sup_craw.queue_elapsed(inf_id) > inf_e0 and sup_craw.queue_elapsed(veh_id) > veh_e0,
			"单独暂停空军轨道时，步兵与载具继续并行推进")
		verify(sup_craw.is_cnc4_producing(), "仅暂停单轨时 is_cnc4_producing 仍保持活跃")
		sup_craw.production_right_click(inf_id)
		sup_craw.production_right_click(veh_id)
		verify(not sup_craw.is_cnc4_producing(), "全部轨道暂停时 is_cnc4_producing 转为 false")
		sup_craw.resume_production(inf_id)
		sup_craw.resume_production(veh_id)
		sup_craw.resume_production(air_id)
		# 单独取消载具仅退还载具已付金额，不干扰步兵和空军
		var veh_paid: float = Parallel.state(sup_craw, veh_id).paid
		var bal_before_cancel: float = wp.funds
		var inf_e1: float = sup_craw.queue_elapsed(inf_id)
		var air_e1: float = sup_craw.queue_elapsed(air_id)
		sup_craw.cancel_at(sup_craw.production.find(veh_id))
		verify(is_equal_approx(wp.funds - bal_before_cancel, veh_paid) and sup_craw.queue_elapsed(inf_id) == inf_e1 and sup_craw.queue_elapsed(air_id) == air_e1,
			"取消载具仅退还载具已付费用且不影响步兵/空军进度")
		verify(sup_craw.enqueue(veh_id), "重新排入载具")
		# 三轨完工出厂（含步兵/载具共用门洞依序 rollout 不卡死 + 空军直接升空）
		var count_inf0: int = wp.units.filter(func(u): return is_instance_valid(u) and u.side == "ally" and u.unit_id == inf_id).size()
		var count_veh0: int = wp.units.filter(func(u): return is_instance_valid(u) and u.side == "ally" and u.unit_id == veh_id).size()
		var count_air0: int = wp.units.filter(func(u): return is_instance_valid(u) and u.side == "ally" and u.unit_id == air_id).size()
		for _step_par in 120:
			sup_craw._process(1.0)
			for ru in wp.units:
				if is_instance_valid(ru) and ru.special.has("production_exit_point"):
					ProductionExit.tick_rollout(ru, 0.1)
			if sup_craw.production.is_empty():
				break
		var count_inf1: int = wp.units.filter(func(u): return is_instance_valid(u) and u.side == "ally" and u.unit_id == inf_id).size()
		var count_veh1: int = wp.units.filter(func(u): return is_instance_valid(u) and u.side == "ally" and u.unit_id == veh_id).size()
		var count_air1: int = wp.units.filter(func(u): return is_instance_valid(u) and u.side == "ally" and u.unit_id == air_id).size()
		verify(sup_craw.production.is_empty() and count_inf1 == count_inf0 + 1 and count_veh1 == count_veh0 + 1 and count_air1 == count_air0 + 1,
			"步兵/载具/空军三轨全部顺利出厂且门洞不卡死 (%d/%d/%d)" % [count_inf1 - count_inf0, count_veh1 - count_veh0, count_air1 - count_air0])
		# 单轨排满不影响另两条轨道排单
		var cap: int = sup_craw.queue_capacity()
		for _qi in cap:
			verify(sup_craw.enqueue(inf_id), "步兵轨道排满第 %d 项" % (_qi + 1))
		verify(not sup_craw.enqueue(inf_id) and sup_craw.enqueue(veh_id) and sup_craw.enqueue(air_id),
			"步兵轨道满 %d 项时，载具与空军轨道仍可正常排单" % cap)
		# 收起爬行者退还所有未完成轨道已付资金
		sup_craw._process(1.0)
		for nu in wp.units:
			if is_instance_valid(nu) and nu.global_position.distance_to(sup_craw.global_position) < 200.0:
				nu.global_position = sup_craw.global_position + Vector2(260.0, 0.0)
		var paid_all_lanes: float = sup_craw.total_production_paid()
		var funds_before_repack: float = wp.funds
		var repack_chk: Dictionary = ConstructionRepack.check(wp, sup_craw)
		verify(paid_all_lanes > 0.0 and ConstructionRepack.execute(wp, sup_craw), "三轨生产中可正常收起爬行者 (%s)" % str(repack_chk))
		verify(is_equal_approx(wp.funds - funds_before_repack, paid_all_lanes),
			"收起爬行者全额退还三轨在造已付费用 (%.1f)" % paid_all_lanes)
	scr_par.queue_free()
	await get_tree().process_frame

	# 8. 非 GDI 阵营无污染验证
	BattleRequest.configure_skirmish(MatchRules.RA2, {
		"country": "美国",
		"enemy_country": "苏俄",
		"map_layout": "coast",
		"map_size": 3200,
		"starting_funds": 10000,
		"opening": "prebuilt",
		"fog_of_war": false,
	})
	var screen2 = load("res://scenes/battle.tscn").instantiate()
	add_child(screen2)
	await get_tree().process_frame
	screen2.hud.select_prod_tab("building")
	verify(screen2.hud.prod_box.get_node_or_null("Cnc4CrawlerPanel") == null, "盟军建筑栏未被 C&C4 GDI 科技面板污染")
	screen2.hud.select_prod_tab("defense")
	var allied_def: Array = screen2.hud._building_catalog()
	verify(not ("C4GDI_GUARDIAN" in allied_def) and not ("C4GDI_MISSILE" in allied_def), "盟军防御栏未被 GDI 建筑污染")
	screen2.queue_free()

	print("CNC4_GDI_DONE errors=", errors)
	MetaProgress.cnc4_commander = original_commander
	MetaProgress.save()
	get_tree().quit(1 if errors > 0 else 0)

func _verify_class_deck(deck, count: int, high_tier: String) -> void:
	var ids: Array = deck._unit_catalog()
	var defense := high_tier == "C4GDI_JUGGERNAUT"
	var previous = deck.prod_tab
	deck.prod_tab = "defense"
	var towers: Array = deck._building_catalog()
	deck.prod_tab = previous
	verify(ids.size() == count and high_tier in ids and "C4GDI_ENGINEER" in ids
		and ("C4GDI_TROOPER" in ids) == defense
		and ("C4GDI_HUNTER" in ids) == (high_tier == "C4GDI_MASTODON")
		and ("C4GDI_GUARDIAN" in towers) == defense,
		"甲板筛选 %s 共用、职业专属与高阶条目 %s / %s" % [high_tier, ids, towers])
