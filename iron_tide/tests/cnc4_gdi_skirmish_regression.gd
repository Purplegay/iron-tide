extends Node

const ConstructionRepack = preload("res://scripts/world/construction_repack.gd")

var errors := 0

func verify(ok: bool, label: String) -> void:
	print("CNC4_GDI ", ok, " ", label)
	if not ok:
		errors += 1

func _ready() -> void:
	await get_tree().process_frame

	# 1. 大厅可选 GDI (C&C4)
	var lobby = load("res://scenes/lobby.tscn").instantiate()
	add_child(lobby)
	for control in [lobby._country_opt, lobby._enemy_opt]:
		verify(range(control.item_count).any(func(i): return control.get_item_text(i) == "GDI (C&C4)"), "大厅可选 GDI (C&C4)")
	lobby.queue_free()
	await get_tree().process_frame

	# 2. GDI 遭遇战预建开局（默认进攻系 offense）
	BattleRequest.configure_skirmish("iron_tide", {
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
		verify(FileAccess.file_exists(folder + "skin.json") and FileAccess.file_exists(folder + "animations.json"), "3D 模型与动画存在 " + id)
		var anim_doc: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(folder + "animations.json"))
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
	for fx_tex in ["FXGDILaser", "FXEnergyBeam", "FXGDILaser_Secondary", "FXGDILaser_Veteran", "FXGDILaser_Veteran_Secondary", "FXRailDistort02", "FXObeliskLaser", "FXLaserOverlay", "FXGDICannon", "FXGDICannon_Veteran", "FXGDICannonFlash", "FXGDICannonFlash_5x5", "FXMissileStreak", "FXPropaneBlast_6x6_02", "FXFlamesOrange_6x6", "FXArtilleryBlast02_6x6", "FXLenzFlare01", "FXLenzFlare04", "FXEmbersLight_Blue"]:
		verify(ResourceLoader.exists("res://assets/cnc4/gdi/fx/" + fx_tex + ".png"), "原版 FX 贴图可加载 " + fx_tex)
	for dmg_pair in [["C4GDI_CRAWLER", "GUX_CrawlerB_DMG.png"], ["C4GDI_MCV", "GUX_CrawlerB_DMG.png"], ["C4GDI_GUARDIAN", "GSL_StructureC_DMG.png"], ["C4GDI_MISSILE", "GSL_StructureD_DMG.png"], ["C4GDI_HUNTER", "GUVehicleV_D.png"], ["C4GDI_TITAN", "GUVehicleAE_DMG.png"], ["C4GDI_ORCA", "GUM_AircraftA_DMG.png"]]:
		verify(ResourceLoader.exists("res://assets/cnc4/gdi/" + dmg_pair[0] + "/" + dmg_pair[1]), "原版破损贴图可加载 " + dmg_pair[0] + "/" + dmg_pair[1])
	for fx3d_spec in [["crawler_b_col", 11], ["debris_large_col", 16], ["debris_medium_col", 10], ["debris_small_col", 8], ["rocket_medium", 2], ["rocket_medium_vet", 2], ["cannon_bolt", 1], ["cannon_bolt_vet", 1]]:
		var fpath := "res://assets/cnc4/gdi/fx3d/" + str(fx3d_spec[0]) + ".json"
		var ok_fx3d := FileAccess.file_exists(fpath)
		var chunks := 0
		if ok_fx3d:
			var jdoc: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(fpath))
			chunks = (jdoc.get("pieces", []) as Array).size()
		verify(ok_fx3d and chunks >= int(fx3d_spec[1]), "原生 3D 特效/残骸网格就绪 %s (chunks=%d)" % [str(fx3d_spec[0]), chunks])

	# 4. 进攻系产线与权限隔离验证
	var crawler = w.buildings.filter(func(b): return b.side == "ally" and b.building_id == "C4GDI_CRAWLER")[0]
	var funds_before: float = w.funds
	crawler._process(2.5)
	verify(w.funds > funds_before, "进攻爬行者被动泰伯利亚补给生效: %.0f -> %.0f" % [funds_before, w.funds])

	for uid in ["C4GDI_TROOPER", "C4GDI_HUNTER", "C4GDI_TITAN"]:
		verify(crawler.buildable.has(uid), "进攻爬行者可生产 " + uid)
		verify(crawler.enqueue(uid), "进攻爬行者下单 " + uid + " (" + crawler.queue_block_reason(uid) + ")")
		crawler._tick_unit_queue(200.0, uid)
		verify(not w.units.filter(func(u): return u.side == "ally" and u.unit_id == uid).is_empty(), "进攻爬行者成功出厂 " + uid)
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
	c_def._process(1.2)
	verify(injured.hp > hp_pre, "防御爬行者 250px 战地维修光环生效: %.1f -> %.1f" % [hp_pre, injured.hp])
	verify(ConstructionRepack.execute(wd, c_def), "防御爬行者可收起为 C4GDI_MCV_DEF")
	var mcv_d: Array = wd.units.filter(func(u): return u.side == "ally" and u.unit_id == "C4GDI_MCV_DEF")
	verify(mcv_d.size() == 1 and wd.deploy_construction_vehicle(mcv_d[0]) and "C4GDI_CRAWLER_DEF" in wd.owned_building_ids("ally"), "防御 MCV 可重新展开为 C4GDI_CRAWLER_DEF")
	scr_def.queue_free()
	await get_tree().process_frame

	# 6. 支援系开局验证（奥卡专属 + 悬浮飞行母舰收放 + 空中维修光环）
	BattleRequest.configure_skirmish("iron_tide", {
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
	var enemy_sup_targets = ws.units.filter(func(u): return u.side == "enemy")
	if not enemy_sup_targets.is_empty():
		var et = enemy_sup_targets[0]
		et.global_position = c_sup.global_position + Vector2(180, 0)
		c_sup._process(2.2) # 等待支援爬行者完成轨道空降与 1.5s UT1 展开
		var proj_s0: int = ws.projectiles_root.get_child_count()
		c_sup.attack_target = et
		var fired_sup: bool = c_sup._fire()
		var proj_s1: int = ws.projectiles_root.get_child_count()
		verify(fired_sup and proj_s1 > proj_s0, "支援爬行者按 EA 源码发射双联 3D 导弹 (%d -> %d)" % [proj_s0, proj_s1])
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
	Cnc4GdiAbilities.on_titan_laser_fire(tit_ab, pierce_end, tit_ab.global_position, pierce_end.global_position, true)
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
	verify(is_equal_approx(off_half.x, 80.0) and is_equal_approx(off_half.y, 60.0), "爬行者真实占地与 EA MajorRadius=80 MinorRadius=60 (160x120) 严格对齐 (%.1fx%.1f)" % [off_half.x * 2.0, off_half.y * 2.0])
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
		sup_ship._physics_process(1.2)
		verify(hurt_orca.hp > ohp0, "悬浮母舰飞行中 320px 强力维修光环生效: %.1f -> %.1f" % [ohp0, hurt_orca.hp])
		verify(ws.deploy_construction_vehicle(sup_ship) and "C4GDI_CRAWLER_SUP" in ws.owned_building_ids("ally"), "悬浮飞行母舰可直接降落展开为 C4GDI_CRAWLER_SUP")
	scr_sup.queue_free()
	await get_tree().process_frame

	# 7. 开启战争迷雾（真实对局默认条件）下泰坦激光与 C&C4 原生特效层可见性验证
	Cnc4GdiFx._allow_headless_layer = true
	BattleRequest.configure_skirmish("iron_tide", {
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
	b_guard._process(1.6)
	b_crawler._process(2.6)
	verify(not b_guard.is_cnc4_unpacking() and not b_crawler.is_cnc4_unpacking(), "推进 UnpackTime 后爬行者与防御塔均自动结束展开态")
	wb.struct_ready["C4GDI_MISSILE"] = 1
	var placed_msl = wb.deliver_ready_structure("C4GDI_MISSILE", "ally", b_crawler.global_position + Vector2(-130, 120))
	verify(placed_msl != null and placed_msl.is_cnc4_unpacking() and is_equal_approx(placed_msl._cnc4_unpack_total, 1.0), "侧栏拍下导弹防御塔触发 EA 1.0s BLDA 拔地建造动画")
	verify(not b_crawler.is_cnc4_producing(), "防御爬行者空闲时 is_cnc4_producing == false")
	wb.request_structure("C4GDI_GUARDIAN", "ally")
	verify(b_crawler.is_cnc4_producing(), "防御爬行者建造防御塔期间 is_cnc4_producing == true（驱动工坊蓝光与建造焊花）")

	# 7.6 全面对齐回归：全员弹匣体系、战斗克制链、移动射击、三系 MCV 武装、防御爬行者 600 能量护盾与 3D 空降舱/护盾资产
	verify(FileAccess.file_exists("res://assets/cnc4/gdi/C4GDI_DROPPOD/skin.json") and FileAccess.file_exists("res://assets/cnc4/gdi/C4GDI_DROPPOD/animations.json"), "EA 原版 3D 轨道空降舱模型与 MOVC 动画资产完整")
	verify(FileAccess.file_exists("res://assets/cnc4/gdi/fx3d/crawler_def_shield.json") and FileAccess.file_exists("res://assets/cnc4/gdi/fx3d/FXShieldBlue.png"), "EA 原版 3D 防御爬行者护盾 FXSHIELDLARGEB 与双层滚动贴图完整")
	# 导弹防御塔 ClipSize=2 / 4.8s 自动整匣装填
	placed_msl._process(1.2) # 结束 1.0s BLDA 展开
	b_dummy.max_hp = 5000.0
	b_dummy.hp = 5000.0
	b_dummy.global_position = placed_msl.global_position + Vector2(200, 0)
	placed_msl.attack_target = b_dummy
	verify(Cnc4GdiAbilities.clip_max(placed_msl) == 2 and Cnc4GdiAbilities.clip_ammo(placed_msl) == 2, "导弹防御塔配置 EA 2 发弹匣")
	verify(placed_msl._fire() and placed_msl._fire(), "导弹防御塔连续发射 2 发导弹清空弹匣")
	verify(Cnc4GdiAbilities.clip_ammo(placed_msl) == 0 and not placed_msl._fire(), "导弹防御塔弹匣清空后暂停开火进入 4.8s 装填")
	placed_msl.attack_target = null
	b_dummy.global_position = placed_msl.global_position + Vector2(900, 0)
	placed_msl._process(4.9)
	b_dummy.global_position = placed_msl.global_position + Vector2(200, 0)
	placed_msl.attack_target = b_dummy
	verify(Cnc4GdiAbilities.clip_ammo(placed_msl) == 2 and placed_msl._fire(), "导弹防御塔 4.8s 装填完毕恢复满弹开火")
	# 防御爬行者 3000 HP + 600 能量护盾（吸收伤害 + 脱战回充）& ANTI_GROUND
	verify(is_equal_approx(b_crawler.max_hp, 3000.0) and not bool(b_crawler.weapon.get("ra2_aa", true)), "防御爬行者对齐 EA 3000 HP 与 ANTI_GROUND 爆破重炮")
	var c_hp0: float = b_crawler.hp
	verify(is_equal_approx(Cnc4GdiAbilities.shield_current(b_crawler), 600.0), "防御爬行者自带 600 点 EA 能量护盾")
	b_crawler.receive_hit(250.0, "cannon", {}, b_dummy, "AP")
	verify(is_equal_approx(b_crawler.hp, c_hp0) and Cnc4GdiAbilities.shield_current(b_crawler) < 599.0, "防御爬行者能量护盾优先吸收伤害保护本体满血 (shield=%.0f)" % Cnc4GdiAbilities.shield_current(b_crawler))
	var sh_low: float = Cnc4GdiAbilities.shield_current(b_crawler)
	for _si in range(60):
		b_crawler._process(0.1)
	verify(Cnc4GdiAbilities.shield_current(b_crawler) > sh_low, "防御爬行者脱战 4 秒后能量护盾自动充能回升 (%.0f -> %.0f)" % [sh_low, Cnc4GdiAbilities.shield_current(b_crawler)])
	# 三系 MCV 均自带原版自卫武器与 CanFireWhileMoving
	for mcv_id in ["C4GDI_MCV", "C4GDI_MCV_DEF", "C4GDI_MCV_SUP"]:
		var md: Dictionary = GameData.get_unit(mcv_id)
		verify(not md.get("weapon", {}).is_empty() and bool(md.get("weapon", {}).get("can_fire_while_moving", false)), "移动爬行者 %s 补齐 EA 原版自卫武器与移动射击" % mcv_id)
	# 区域装甲兵 & 猎手移动射击放行 + 战斗克制链 CombatChain
	var trp_m = wb.spawn_unit("C4GDI_TROOPER", "ally", b_crawler.global_position + Vector2(-60, -90))
	var hnt_m = wb.spawn_unit("C4GDI_HUNTER", "ally", b_crawler.global_position + Vector2(60, -90))
	var orc_e = wb.spawn_unit("C4GDI_ORCA", "enemy", b_crawler.global_position + Vector2(180, -90))
	trp_m.velocity = Vector2(0, 60)
	trp_m.hull_angle = PI * 0.5
	verify(trp_m._weapon_aligned(b_dummy), "区域装甲兵 CanFireWhileMoving 移动中允许边跑边开火")
	verify(Cnc4GdiAbilities.combat_chain(hnt_m.weapon, b_dummy) == "STRONG" and is_equal_approx(Cnc4GdiAbilities.combat_chain_mult(hnt_m.weapon, b_dummy), 1.25), "C&C4 克制链：加农强克重甲载具 (STRONG 1.25x)")
	verify(Cnc4GdiAbilities.combat_chain(hnt_m.weapon, trp_m) == "WEAK" and is_equal_approx(Cnc4GdiAbilities.combat_chain_mult(hnt_m.weapon, trp_m), 0.80), "C&C4 克制链：加农弱于步兵 (WEAK 0.80x)")
	verify(Cnc4GdiAbilities.combat_chain(placed_msl.weapon, orc_e) == "STRONG", "C&C4 克制链：导弹强克空军 (STRONG 1.25x)")
	verify(Cnc4GdiAbilities.combat_chain(b_crawler.weapon, b_guard) == "STRONG", "C&C4 克制链：爆破重炮强克建筑 (STRONG 1.25x)")
	scr_bld.queue_free()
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
	screen2.hud.select_prod_tab("defense")
	var allied_def: Array = screen2.hud._building_catalog()
	verify(not ("C4GDI_GUARDIAN" in allied_def) and not ("C4GDI_MISSILE" in allied_def), "盟军防御栏未被 GDI 建筑污染")
	screen2.queue_free()

	print("CNC4_GDI_DONE errors=", errors)
	get_tree().quit(1 if errors > 0 else 0)
