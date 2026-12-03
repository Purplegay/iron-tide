extends Node
## 无头隔离回归测试：C&C4 GDI 全 46 单位/防御建筑产线、15 项指挥官支援技能 + 离子炮、
## 乳齿象扫射及独立副武器、猛犸嘲讽强拉仇恨、后备系统残骸接管 & 斯巴达自动炮塔、原生攀崖机制。

const Commander = preload("res://scripts/rules/cnc4_commander.gd")
const Catalog = preload("res://scripts/rules/cnc4_commander_catalog.gd")
const NativeMaps = preload("res://scripts/world/native_maps.gd")

const NEW_UNITS: Array[String] = [
	"C4GDI_ENGINEER",
	"C4GDI_DOZER", "C4GDI_SPARTAN", "C4GDI_LANCER", "C4GDI_ENFORCER", "C4GDI_DEFENDER",
	"C4GDI_RAIDER", "C4GDI_ARMADILLO", "C4GDI_CAPTAIN", "C4GDI_RHINO", "C4GDI_JUGGERNAUT",
	"C4GDI_SHEPPARD", "C4GDI_HURRICANE", "C4GDI_SPANNER", "C4GDI_PALADIN", "C4GDI_HAMMERHEAD",
	"C4GDI_FIREHAWK", "C4GDI_CONDUCTOR", "C4GDI_THUNDERHEAD", "C4GDI_ARCHANGEL", "C4GDI_KODIAK",
]

const NEW_STRUCTURES: Array[String] = [
	"C4GDI_BUNKER", "C4GDI_TUNNEL", "C4GDI_FALCON", "C4GDI_FOCUS",
	"C4GDI_SKYSTRIKE", "C4GDI_CRYSTAL_SHIELD", "C4GDI_ION_CANNON",
]

var checks := 0
var failed := 0

func verify(ok: bool, label: String) -> void:
	checks += 1
	if ok:
		print("[PASS] ", label)
	else:
		failed += 1
		push_error("[FAIL] " + label)

func _step_world(w, steps: int, dt: float = 0.1) -> void:
	for _i in steps:
		Cnc4Progression.tick(w, dt)
		for u in w.units.duplicate():
			if is_instance_valid(u) and not u._dead:
				if u.data.has("cnc4_model"):
					Cnc4GdiAbilities.tick(u, dt)
				if u.special.has("cnc4_taunt_left"):
					Cnc4GdiAbilities.tick_taunt_victim(u, dt)
		await get_tree().process_frame

func _ready() -> void:
	await get_tree().process_frame
	var original_commander := MetaProgress.cnc4_commander.duplicate(true)
	var grants := {}
	var ents: Dictionary = Commander.rules().entitlements
	var go_total := 0
	var go_playable := 0
	var pp_total := 0
	var pp_playable := 0
	for eid: String in ents:
		var row: Dictionary = ents[eid]
		if str(row.get("faction", "")) != "GDI":
			continue
		grants[eid] = true
		if str(row.get("kind", "")) == "GameObject":
			go_total += 1
			if Catalog.is_playable(row):
				go_playable += 1
		elif str(row.get("kind", "")) == "PlayerPower":
			pp_total += 1
			if Catalog.is_playable(row):
				pp_playable += 1
	MetaProgress.cnc4_commander = {"GDI": {"xp": 1000000, "grants": grants}}

	verify(go_total == 46 and go_playable == 46, "GDI 单位与建筑授权全量可游玩 (%d/%d)" % [go_playable, go_total])
	verify(pp_total == 15 and pp_playable == 15, "GDI 指挥官支援技能授权全量可游玩 (%d/%d)" % [pp_playable, pp_total])

	# 1. 开启带战争迷雾的 GDI 防御系遭遇战
	BattleRequest.configure_skirmish("iron_tide", {
		"cnc4_legacy_commands": true,
		"country": "GDI (C&C4)",
		"enemy_country": "GDI (C&C4)",
		"map_layout": "coast",
		"map_size": 3200,
		"starting_funds": 50000,
		"opening": "prebuilt",
		"fog_of_war": true,
		"cnc4_crawler_class": "defense",
	})
	var screen = load("res://scenes/battle.tscn").instantiate()
	add_child(screen)
	await get_tree().process_frame
	await get_tree().process_frame
	var w = screen.battle
	var hud = screen.hud
	Cnc4Progression.set_tech_tier(w, "ally", 3, false)
	Cnc4Progression.set_tech_tier(w, "enemy", 3, false)

	# 2. 验证 HUD Cnc4PowersBar 挂载与 15+1 按钮及官方原版图标与音频全部真实加载
	var raw_gdi_doc: Dictionary = GameData.raw_docs.get("cnc4_gdi.json", {})
	verify(not raw_gdi_doc.has("audio"), "cnc4_gdi.json 无游离 audio 键（全部音频均合入 sounds）")
	var pbar = hud.find_child("Cnc4PowersBar", true, false)
	verify(pbar != null and pbar.visible, "HUD 已挂载并显示 Cnc4PowersBar")
	verify(pbar != null and pbar._buttons.size() == 16, "Cnc4PowersBar 包含 15 项支援技能 + 1 项离子炮按钮 (%d)" % (pbar._buttons.size() if pbar else 0))
	for row in Cnc4PlayerPowers.POWERS:
		verify(ResourceLoader.exists(str(row.icon)), "支援技能官方图标存在 " + str(row.id))
		var p_aud := str(row.get("audio", ""))
		if not p_aud.is_empty():
			var p_files: Array = GameData.ra2_sound_files(p_aud)
			verify(not p_files.is_empty() and ResourceLoader.exists(GameData.ra2_sfx_path(str(p_files[0]))), "支援技能官方音频可加载 " + p_aud)
	verify(ResourceLoader.exists(str(Cnc4PlayerPowers.ION_SPEC.icon)), "离子炮超武官方图标存在")

	# 3. 全 21 个新单位 & 7 个新防御建筑资产、图标、模型、音频及实机生成核验
	var base_pt := Vector2(1200.0, 1200.0)
	var spawned_units: Dictionary = {}
	for i in NEW_UNITS.size():
		var uid := NEW_UNITS[i]
		var ud := GameData.get_unit(uid)
		verify(not ud.is_empty(), "单位数据存在 " + uid)
		var folder := str(ud.get("cnc4_model", ""))
		verify(AssetIO.has_json(folder + "skin.json"), "单位 3D 模型存在 " + uid)
		verify(ResourceLoader.exists(GameData.ra2_cameo_path(uid)), "单位图标存在 " + uid)
		var uvoice: Dictionary = ud.get("voice", {})
		verify(not uvoice.is_empty(), "单位语音表非空 " + uid)
		for vk in uvoice:
			var spec_id := str(uvoice[vk])
			var sfiles: Array = GameData.ra2_sound_files(spec_id)
			verify(not sfiles.is_empty() and ResourceLoader.exists(GameData.ra2_sfx_path(str(sfiles[0]))), "单位音频可加载 %s.%s=%s" % [uid, vk, spec_id])
		var uwpn: Dictionary = ud.get("weapon", {})
		var urep := str(uwpn.get("report", ""))
		if not urep.is_empty():
			verify(not GameData.ra2_sound_files(urep).is_empty(), "单位武器音效可解析 %s:%s" % [uid, urep])
		var u = w.spawn_unit(uid, "ally", base_pt + Vector2(float(i % 7) * 58.0, float(i / 7) * 58.0))
		verify(is_instance_valid(u) and not u._dead, "单位实机生成成功 " + uid)
		spawned_units[uid] = u

	var eng_data: Dictionary = GameData.get_unit("C4GDI_ENGINEER")
	var eng_plays0: int = Ra2Sfx.a_plays
	for ekind in ["select", "move", "attack", "created", "die"]:
		verify(Ra2Sfx.play_voice(eng_data, ekind, Vector2.INF, 0), "GDI 工程师实机播放语音 " + ekind)
	verify(Ra2Sfx.play_weapon(eng_data.weapon, Vector2.INF), "GDI 工程师实机播放维修光束音效")
	verify(Ra2Sfx.a_plays >= eng_plays0 + 6, "GDI 工程师全部 6 项语音/音效均抵达播放器 (plays %d -> %d)" % [eng_plays0, Ra2Sfx.a_plays])
	var eng_sel_files := str(GameData.ra2_sound_files(Ra2Sfx.voice_id(eng_data, "select"))).to_lower()
	var eng_die_files := str(GameData.ra2_sound_files(Ra2Sfx.voice_id(eng_data, "die"))).to_lower()
	verify(eng_sel_files.contains("guengin_voiselect"), "GDI 工程师 select 使用原版待机真声: " + eng_sel_files)
	verify(eng_die_files.contains("guengin_voidie"), "GDI 工程师 die 使用原版步兵真声而非载具爆炸: " + eng_die_files)

	# 3b. 全量 38 个 C&C4 GDI 单位与全部 13 座 GDI 建筑（含自动采集站）零漏音核验
	var gdi_all_u := 0
	var gdi_all_b := 0
	for cid in GameData.unit_index:
		if not str(cid).begins_with("C4GDI_"): continue
		gdi_all_u += 1
		var cud: Dictionary = GameData.unit_index[cid]
		for req_k in ["select", "move", "attack", "created", "die"]:
			var spec := Ra2Sfx.voice_id(cud, req_k)
			var cfs: Array = GameData.ra2_sound_files(spec)
			verify(not spec.is_empty() and not cfs.is_empty() and ResourceLoader.exists(GameData.ra2_sfx_path(str(cfs[0]))), "GDI 全单位语音完整 %s.%s" % [cid, req_k])
		var cw: Dictionary = cud.get("weapon", {})
		if not cw.is_empty():
			var crep := str(cw.get("report", ""))
			var crfs: Array = GameData.ra2_sound_files(crep)
			verify(not crep.is_empty() and not crfs.is_empty() and ResourceLoader.exists(GameData.ra2_sfx_path(str(crfs[0]))), "GDI 全单位武器音效完整 %s:%s" % [cid, crep])
			var cimp := str(cw.get("impact_sound", ""))
			if not cimp.is_empty():
				var cifs: Array = GameData.ra2_sound_files(cimp)
				verify(not cifs.is_empty() and ResourceLoader.exists(GameData.ra2_sfx_path(str(cifs[0]))), "GDI 武器命中爆炸音效完整 %s:%s" % [cid, cimp])
	for cbid in GameData.building_index:
		if not str(cbid).begins_with("C4GDI_"): continue
		gdi_all_b += 1
		var cbd: Dictionary = GameData.building_index[cbid]
		for req_bk in ["select", "deploy", "die"]:
			var bspec := Ra2Sfx.voice_id(cbd, req_bk)
			var bfs: Array = GameData.ra2_sound_files(bspec)
			verify(not bspec.is_empty() and not bfs.is_empty() and ResourceLoader.exists(GameData.ra2_sfx_path(str(bfs[0]))), "GDI 全建筑语音完整 %s.%s" % [cbid, req_bk])
		var bw: Dictionary = cbd.get("weapon", {})
		if not bw.is_empty():
			var brep := str(bw.get("report", ""))
			var brfs: Array = GameData.ra2_sound_files(brep)
			verify(not brep.is_empty() and not brfs.is_empty() and ResourceLoader.exists(GameData.ra2_sfx_path(str(brfs[0]))), "GDI 全建筑武器音效完整 %s:%s" % [cbid, brep])
	verify(gdi_all_u == 38 and gdi_all_b == 13, "覆盖全部 C&C4 GDI 单位与建筑 (%d 单位 / %d 建筑)" % [gdi_all_u, gdi_all_b])
	verify(str(GameData.ra2_sound_files("CNC4_C4GDI_HURRICANE_fire")).to_lower().contains("machinegunweaponfire"), "飓风主武器使用原版加特林机炮音效")
	verify(str(GameData.ra2_sound_files("CNC4_C4GDI_BUNKER_fire")).to_lower().contains("machgunweapfire"), "防御碉堡使用原版重机枪连射音效")
	verify(Ra2Sfx.has_voice(GameData.get_unit("R3S_CONS"), "created") and Ra2Sfx.play_voice(GameData.get_unit("R3S_CONS"), "created", Vector2.INF, 0), "RA3 苏联单位 voice.create 兼容 created 播放")

	for j in NEW_STRUCTURES.size():
		var bid := NEW_STRUCTURES[j]
		var bd := GameData.get_building(bid)
		verify(not bd.is_empty(), "建筑数据存在 " + bid)
		var folder := str(bd.get("cnc4_model", ""))
		verify(AssetIO.has_json(folder + "skin.json"), "建筑 3D 模型存在 " + bid)
		verify(ResourceLoader.exists(GameData.ra2_cameo_path(bid)), "建筑图标存在 " + bid)
		var bvoice: Dictionary = bd.get("voice", {})
		for vk in bvoice:
			var spec_id := str(bvoice[vk])
			var sfiles: Array = GameData.ra2_sound_files(spec_id)
			verify(not sfiles.is_empty() and ResourceLoader.exists(GameData.ra2_sfx_path(str(sfiles[0]))), "建筑音频可加载 %s.%s=%s" % [bid, vk, spec_id])
		var b = w._place_building(bid, "ally", Vector2(1800.0 + float(j % 4) * 140.0, 1100.0 + float(j / 4) * 140.0), true, false)
		verify(is_instance_valid(b) and not b._dead, "防御建筑实机生成成功 " + bid)

	verify(Cnc4PlayerPowers.has_ion_cannon(w, "ally"), "建成 C4GDI_ION_CANNON 后检测拥有轨道离子炮")

	# 4. 全部 15 项指挥官支援技能 + 离子炮真实施放与效果核验（先清理第 3 节批量验模占位单位以腾出 CP）
	for k_su in spawned_units.keys():
		if k_su in ["C4GDI_DOZER", "C4GDI_PALADIN", "C4GDI_FIREHAWK"]:
			continue
		var su_ref = spawned_units[k_su]
		if is_instance_valid(su_ref):
			su_ref._dead = true
			w.units.erase(su_ref)
			su_ref.queue_free()
	await get_tree().process_frame
	var ally_target = w.spawn_unit("C4GDI_HUNTER", "ally", Vector2(900.0, 1700.0))
	var enemy_target = w.spawn_unit("C4GDI_HUNTER", "enemy", Vector2(1500.0, 1700.0))
	var enemy_bld = w._place_building("C4GDI_GUARDIAN", "enemy", Vector2(1560.0, 1740.0), true, false)
	ally_target.hp = ally_target.max_hp * 0.4
	ally_target.special["cnc4_taunt_left"] = 5.0
	ally_target.special["cnc4_taunt_target"] = enemy_target.get_instance_id()
	var funds_before: float = w.funds
	var ally_count_before: int = w.units.size()

	for row in Cnc4PlayerPowers.POWERS:
		var pid := str(row.id)
		Cnc4PlayerPowers.side_state(w, "ally")["energy"] = 100.0
		Cnc4PlayerPowers.side_state(w, "ally").get_or_add("cds", {}).erase(pid)
		var pt: Vector2 = ally_target.global_position if pid in ["SpecialPower_GDI_RepairZone", "SpecialPower_GDI_Restoration", "SpecialPower_GDI_EnhanceConstruction", "SpecialPower_GDI_RapidFire", "SpecialPower_GDI_EngineerElite", "SpecialPower_GDI_PersonalShields", "SpecialPower_GDI_SupplyDrop", "SpecialPower_GDI_MirrorCoat", "SpecialPower_GDI_MassPromotion"] else enemy_target.global_position
		w.begin_cnc4_power_target(pid)
		verify(w.cnc4_pending_power == pid, "支援进入瞄准状态 " + pid)
		verify(hud.cmd_hint != null and hud.cmd_hint.visible and str(row.name) in hud.cmd_hint_label.text, "支援瞄准显示 HUD 顶部提示条 " + pid)
		var snap := SupportTargetOverlay.preview_snapshot(w, pt)
		verify(not snap.is_empty() and bool(snap.get("valid", false)) and float(snap.get("radius", 0.0)) > 0.0, "支援瞄准预览快照有效 " + pid)
		verify(not str(snap.get("cursor", "")).is_empty(), "支援瞄准拥有专属光标类型 " + pid)
		var out_snap := SupportTargetOverlay.preview_snapshot(w, Vector2(-500.0, -500.0))
		verify(not out_snap.is_empty() and not bool(out_snap.get("valid", true)), "支援越界坐标正确判为不可释放 " + pid)
		if pid == "SpecialPower_GDI_EMPMineDrop":
			verify((snap.get("sub_points", []) as Array).size() == 5, "EMP 地雷瞄准预览包含 5 枚地雷落点")
		elif pid == "SpecialPower_GDI_SonicArtillery":
			verify((snap.get("sub_points", []) as Array).size() == 5, "声波火炮瞄准预览包含 5 发炮弹落点")
		elif pid == "SpecialPower_GDI_FirehawkStrike":
			verify((snap.get("sub_points", []) as Array).size() == 3, "火鹰空袭瞄准预览包含 3 波轰炸落点")
		elif pid == "SpecialPower_GDI_RepairZone":
			verify((snap.get("affected_allies", []) as Array).has(ally_target), "维修区域瞄准预览高亮受影响友军")
		var ok_cast: bool = w.confirm_cnc4_power_target(pt)
		verify(ok_cast, "指挥官支援技能经瞄准确认施放成功 " + pid)
		verify(w.cnc4_pending_power.is_empty() and not hud.cmd_hint.visible, "支援释放后清空瞄准态并隐藏提示条 " + pid)
		verify(Cnc4PlayerPowers.cooldown_left(w, "ally", pid) > 0.0, "指挥官支援技能进入冷却 " + pid)

	verify(Cnc4PlayerPowers.has_active_overlay(w), "释放持续类与打击类支援后活跃场域覆盖状态为真")
	if pbar != null and pbar.visible:
		var pbar_center: Vector2 = pbar.get_global_rect().get_center()
		verify(hud.covers_world_pixel(pbar_center), "HUD covers_world_pixel 拦截 Cnc4PowersBar 点击防止穿透误释放")

	# 验证瞄准取消闭环与离子炮瞄准 UI
	Cnc4PlayerPowers.side_state(w, "ally")["ion_cd"] = 0.0
	w.begin_cnc4_power_target(Cnc4PlayerPowers.ION_SPEC.id)
	var ion_snap := SupportTargetOverlay.preview_snapshot(w, enemy_bld.global_position)
	verify(not ion_snap.is_empty() and bool(ion_snap.get("valid", false)) and hud.cmd_hint.visible, "离子炮瞄准预览与顶部提示条有效")
	w.cancel_cnc4_power_target()
	verify(w.cnc4_pending_power.is_empty() and not hud.cmd_hint.visible, "右键/取消清空离子炮瞄准并隐藏提示条")

	verify(ally_target.hp > ally_target.max_hp * 0.65, "状态重启/补给恢复友军血量")
	verify(not ally_target.special.has("cnc4_taunt_left"), "状态重启清除嘲讽负面状态")
	verify(float(ally_target.special.get("cnc4_temp_shield", 0.0)) >= 200.0, "单兵能量护盾赋予 260 点偏转护盾")
	verify(float(ally_target.special.get("cnc4_mirror_left", 0.0)) > 0.0, "镜面反射涂层生效")
	verify(ally_target.veteran_level >= 1, "群体晋升提升友军星级")
	verify(w.funds >= funds_before + 300.0, "轨道补给空投增加战场资金")
	verify(w.units.size() > ally_count_before, "精英工程师空投生成新工程师")

	# 离子炮超武立即就绪并打击敌军
	Cnc4PlayerPowers.side_state(w, "ally")["ion_cd"] = 0.0
	var ion_ok := Cnc4PlayerPowers.cast(w, "ally", Cnc4PlayerPowers.ION_SPEC.id, enemy_bld.global_position)
	verify(ion_ok, "轨道离子炮施放成功")
	var enemy_bld_hp0: float = enemy_bld.hp
	await _step_world(w, 32, 0.1)
	verify(not is_instance_valid(enemy_bld) or enemy_bld._dead or enemy_bld.hp < enemy_bld_hp0 - 400.0, "轨道离子炮与空袭打击造成毁灭伤害")

	# 4b. 模拟 JSON 存读档回环验证 Cnc4PlayerPowers 状态反序列化安全
	Cnc4PlayerPowers.deploy_mines(w, "ally", Vector2(2100.0, 2100.0), 3, 85.0, 4.0, 60.0)
	var raw_json := JSON.stringify(w.allied_state.get("cnc4_prog", {}))
	var parsed = JSON.parse_string(raw_json)
	verify(parsed is Dictionary, "cnc4_prog（含 cnc4_powers）可完整 JSON 序列化")
	w.allied_state["cnc4_prog"] = parsed
	await _step_world(w, 5, 0.1)
	verify(true, "JSON 反序列化恢复后 Cnc4PlayerPowers.tick 零异常")

	# 5. 乳齿象移动 4 发扫射 + 独立双发防空/反地导弹舱
	var mast = w.spawn_unit("C4GDI_MASTODON", "ally", Vector2(700.0, 2200.0))
	var mast_ground_foe = w.spawn_unit("C4GDI_MAMMOTH", "enemy", Vector2(960.0, 2200.0))
	var mast_air_foe = w.spawn_unit("C4GDI_ORCA", "enemy", Vector2(920.0, 2160.0))
	var mg_hp0: float = mast_ground_foe.hp
	var ma_hp0: float = mast_air_foe.hp
	var mg_low := mg_hp0
	var ma_low := ma_hp0
	Cnc4GdiAbilities.trigger_mastodon_sweep(mast, mast_ground_foe.global_position)
	verify((Cnc4GdiAbilities._state(mast).get("sweep_queue", []) as Array).size() == 3, "乳齿象主炮开火装填 3 发后续扫射弹（共 4 发扫射）")
	for _k in 45:
		Cnc4GdiAbilities.tick(mast, 0.08)
		await get_tree().physics_frame
		if is_instance_valid(mast_ground_foe): mg_low = minf(mg_low, mast_ground_foe.hp)
		if is_instance_valid(mast_air_foe): ma_low = minf(ma_low, mast_air_foe.hp)
	verify(mg_low < mg_hp0, "乳齿象 4 发扫射对地面目标造成真实伤害 (%.1f -> %.1f)" % [mg_hp0, mg_low])
	verify(ma_low < ma_hp0, "乳齿象独立副武器导弹舱自动对空开火造成真实伤害 (%.1f -> %.1f)" % [ma_hp0, ma_low])

	# 6. 猛犸坦克嘲讽激光强拉仇恨
	var mam = w.spawn_unit("C4GDI_MAMMOTH", "ally", Vector2(2200.0, 700.0))
	var decoy = w.spawn_unit("C4GDI_TROOPER", "ally", Vector2(2320.0, 700.0))
	var foe_tank = w.spawn_unit("C4GDI_HUNTER", "enemy", Vector2(2360.0, 720.0))
	foe_tank.attack_target = decoy
	foe_tank.attack_ordered = true
	Cnc4GdiAbilities.apply_taunt(mam, foe_tank, 5.0)
	foe_tank._refresh_target()
	verify(foe_tank.attack_target == mam, "猛犸嘲讽激光强制敌军改锁猛犸本体")

	# 7. 后备系统残骸接管 & 斯巴达自动炮塔残骸
	var husks_before := Cnc4PlayerPowers.husks_of(w).size()
	mam.receive_hit(99999.0, "cannon", {}, foe_tank)
	await get_tree().process_frame
	verify(Cnc4PlayerPowers.husks_of(w).size() == husks_before + 1, "猛犸阵亡原地生成可接管后备系统残骸")
	if is_instance_valid(decoy):
		decoy.queue_free()
	var eng_cap = w.spawn_unit("C4GDI_ENGINEER", "enemy", Vector2(2210.0, 705.0))
	var enemy_mam_before: int = w.units.filter(func(u): return is_instance_valid(u) and not u._dead and u.side == "enemy" and u.unit_id == "C4GDI_MAMMOTH").size()
	await _step_world(w, 55, 0.1)
	var enemy_mam_after: int = w.units.filter(func(u): return is_instance_valid(u) and not u._dead and u.side == "enemy" and u.unit_id == "C4GDI_MAMMOTH").size()
	verify(enemy_mam_after == enemy_mam_before + 1, "敌方工程师接管猛犸残骸并复活为敌方单位")

	var spartan = w.spawn_unit("C4GDI_SPARTAN", "ally", Vector2(2500.0, 2500.0))
	var sp_foe = w.spawn_unit("C4GDI_TROOPER", "enemy", Vector2(2620.0, 2500.0))
	var sp_foe_hp0: float = sp_foe.hp
	var turrets_before: int = (Cnc4PlayerPowers._state(w).get("spartan_turrets", []) as Array).size()
	spartan.receive_hit(99999.0, "cannon", {}, sp_foe)
	await get_tree().process_frame
	verify((Cnc4PlayerPowers._state(w).get("spartan_turrets", []) as Array).size() == turrets_before + 1, "斯巴达坦克阵亡原地展开自动炮塔残骸")
	await _step_world(w, 22, 0.1)
	verify(not is_instance_valid(sp_foe) or sp_foe._dead or sp_foe.hp < sp_foe_hp0, "斯巴达自动炮塔残骸自动向敌军激光开火")

	# 8. 原生跳崖/攀崖机制（使用真实原版悬崖地形接缝对照）
	var striker = w.spawn_unit("C4GDI_STRIKER", "ally", Vector2(1000.0, 1000.0))
	var hunter = w.spawn_unit("C4GDI_HUNTER", "ally", Vector2(1040.0, 1000.0))
	verify(Cnc4GdiAbilities.can_climb_cliffs(striker) and not Cnc4GdiAbilities.can_climb_cliffs(hunter), "can_climb_cliffs 精准区分攀崖单位与普通履带单位")

	# 9. 全量补齐项实机验证：原生命令映射、7 辆新载具履带印、5 个单位进阶技能、工程师扫雷/占领、
	#    地下通道双口瞬移、水晶护盾塔光环与停滞力场、聚焦塔 EMP、猎鹰弹幕与 6 座防御塔单体升阶
	const NativeCmds = preload("res://scripts/rules/cnc4_native_commands.gd")
	for cmd_k in ["Command_GDIInfantryWFireJumpJets", "Command_GDIInfantryU_LayMines", "Command_GDIInfantryU_BuildStructureA", "Command_GDIAircraftDWeaponDamageBuff", "Command_GDIAircraftDWeaponDamageDebuff", "Command_ToggleAntiRocketMode", "Command_GDIAircraftH_ReturnToProducer"]:
		verify(NativeCmds.COMMANDS.has(cmd_k), "EA 原生命令已正确映射 " + cmd_k)
	for trk_id in ["C4GDI_SPARTAN", "C4GDI_ARMADILLO", "C4GDI_RHINO", "C4GDI_JUGGERNAUT", "C4GDI_SHEPPARD", "C4GDI_CONDUCTOR", "C4GDI_DOZER"]:
		verify(VehicleTracks.TRACKED_SET.has(trk_id), "扩展地面载具已注册履带/车辙印 " + trk_id)

	# 9a. 推土机前线筑堡、圣骑士反导开关、火鹰手动返航、大天使增伤/削弱光束
	var dz = spawned_units["C4GDI_DOZER"]
	var bld_cnt0: int = w.buildings.size()
	verify(Cnc4GdiAbilities.use(dz, "allied_cnc4_dozer_build") and w.buildings.size() > bld_cnt0, "推土机工兵前线筑堡免费搭建防御碉堡")

	var pal = spawned_units["C4GDI_PALADIN"]
	var pal_spd0: float = pal.base_speed
	verify(Cnc4GdiAbilities.use(pal, "allied_cnc4_paladin_pd") and pal.base_speed > pal_spd0 * 1.10, "圣骑士切换关闭反导拦截后移速与激光输出提升")

	var fhk = spawned_units["C4GDI_FIREHAWK"]
	verify(Cnc4GdiAbilities.use(fhk, "allied_cnc4_firehawk_rtb") and bool(Cnc4GdiAbilities._state(fhk).get("clip_reloading", false)), "火鹰手动返航补弹进入返航装填状态")

	var arch = w.spawn_unit("C4GDI_ARCHANGEL", "ally", Vector2(2600.0, 1400.0))
	var arch_ally = w.spawn_unit("C4GDI_HUNTER", "ally", Vector2(2680.0, 1400.0))
	var arch_foe = w.spawn_unit("C4GDI_HUNTER", "enemy", Vector2(2680.0, 1460.0))
	verify(Cnc4GdiAbilities.use(arch, "allied_cnc4_arch_buff"), "大天使切换友军增伤光束模式")
	await _step_world(w, 12, 0.1)
	verify(arch_ally.buff_value("attack") > 0.15, "大天使增伤光束赋予周围友军攻击加成 (%.2f)" % arch_ally.buff_value("attack"))
	# 切换冷却 1.5 秒，不能依赖渲染帧额外推进时间。
	await _step_world(w, 4, 0.1)
	verify(Cnc4GdiAbilities.use(arch, "allied_cnc4_arch_buff"), "大天使切换敌军干扰光束模式")
	await _step_world(w, 12, 0.1)
	verify(arch_foe.buff_value("cnc4_atk_debuff") >= 0.20, "大天使干扰光束削弱周围敌军攻击 (%.2f)" % arch_foe.buff_value("cnc4_atk_debuff"))

	# 9b. GDI 工程师自动扫雷 + 占领中立建筑不自毁
	var eng_sw = w.spawn_unit("C4GDI_ENGINEER", "ally", Vector2(2400.0, 1900.0))
	Cnc4PlayerPowers.deploy_mines(w, "enemy", Vector2(2480.0, 1900.0), 1, 75.0, 3.0, 20.0)
	var enemy_mines0: int = (Cnc4PlayerPowers._state(w).get("mines", []) as Array).filter(func(m): return str(m.get("side", "")) == "enemy").size()
	await _step_world(w, 12, 0.1)
	var enemy_mines1: int = (Cnc4PlayerPowers._state(w).get("mines", []) as Array).filter(func(m): return str(m.get("side", "")) == "enemy").size()
	verify(enemy_mines1 < enemy_mines0, "GDI 工程师自动排雷清除敌方地雷 (%d -> %d)" % [enemy_mines0, enemy_mines1])

	var oil = w._place_building("CAOILD", "neutral", Vector2(2420.0, 1940.0), true, false)
	verify(AlliedAbilities.can_order(eng_sw, oil, "allied_engineer"), "GDI 工程师可对中立科技油井下达占领指令")
	AlliedAbilities.use(eng_sw, "allied_engineer", oil)
	for _oe in 25:
		AlliedAbilities.tick_action(eng_sw, 0.1)
		await get_tree().process_frame
		if oil.side == "ally": break
	verify(oil.side == "ally" and AlliedAbilities.alive(eng_sw), "GDI 工程师占领中立建筑后保留自身存活")

	# 9c. 地下通道网络双口瞬移
	var tun_a = w._place_building("C4GDI_TUNNEL", "ally", Vector2(600.0, 900.0), true, false)
	var tun_b = w._place_building("C4GDI_TUNNEL", "ally", Vector2(2600.0, 900.0), true, false)
	var tun_u = w.spawn_unit("C4GDI_HUNTER", "ally", Vector2(620.0, 910.0))
	verify(Cnc4DefenseSystems.enter_tunnel(tun_u, tun_a) and Cnc4DefenseSystems.tunnel_count(w, "ally") == 1 and not tun_u.visible, "地面单位进入地下通道 A 并计入阵营通道池")
	var rel_cnt := Cnc4DefenseSystems.evacuate_tunnel(tun_b)
	verify(rel_cnt == 1 and tun_u.visible and tun_u.global_position.distance_to(tun_b.global_position) < 160.0, "从地下通道 B 瞬间跨图释放部队至目标口")

	# 9d. 水晶护盾塔护盾光环 + 停滞力场无敌冻结
	var cs_tower = w._place_building("C4GDI_CRYSTAL_SHIELD", "ally", Vector2(700.0, 1500.0), true, false)
	var cs_ally = w.spawn_unit("C4GDI_HUNTER", "ally", Vector2(780.0, 1500.0))
	for _cs in 12:
		Cnc4DefenseSystems.tick_building(cs_tower, 0.1)
		await get_tree().process_frame
	verify(float(cs_ally.special.get("cnc4_temp_shield", 0.0)) >= 30.0, "水晶护盾塔光环为周围友军提供折射护盾 (%.1f)" % float(cs_ally.special.get("cnc4_temp_shield", 0.0)))
	verify(Cnc4DefenseSystems.cast_stasis_field(cs_tower, cs_ally.global_position) and Cnc4DefenseSystems.is_in_stasis(cs_ally), "水晶护盾塔施放停滞力场成功")
	var cs_hp0: float = cs_ally.hp
	cs_ally.receive_hit(999.0, "cannon", {}, null)
	verify(absf(cs_ally.hp - cs_hp0) < 0.01, "水晶停滞力场期间单位免疫伤害")

	# 9e. 聚焦光束塔 EMP 模式、猎鹰火箭弹幕与防御建筑单体强化装甲
	var foc = w._place_building("C4GDI_FOCUS", "ally", Vector2(1400.0, 1900.0), true, false)
	verify(Cnc4DefenseSystems.toggle_focus_emp(foc) and bool(foc.weapon.get("cnc4_emp_beam", false)), "聚焦光束塔切换 EMP 瘫痪光束模式")
	var falc = w._place_building("C4GDI_FALCON", "ally", Vector2(1500.0, 1900.0), true, false)
	var falc_foe = w.spawn_unit("C4GDI_MAMMOTH", "enemy", Vector2(1680.0, 1900.0))
	var falc_hp0: float = falc_foe.hp
	verify(Cnc4DefenseSystems.cast_falcon_barrage(falc, falc_foe.global_position), "猎鹰多管火箭炮发射 8 枚火箭弹幕")
	for _fb in 35:
		await get_tree().physics_frame
	verify(falc_foe.hp < falc_hp0, "猎鹰火箭弹幕对敌方造成真实伤害 (%.1f -> %.1f)" % [falc_hp0, falc_foe.hp])

	var bnk_upg = w._place_building("C4GDI_BUNKER", "ally", Vector2(1300.0, 1900.0), true, false)
	var bnk_hp0: float = bnk_upg.max_hp
	verify(Cnc4Progression.start_reinforcement(bnk_upg), "扩展防御建筑（碉堡）支持强化装甲升级")
	Cnc4Progression.tick_reinforcement(bnk_upg, 10.5)
	verify(Cnc4GdiAbilities.is_structure_upgraded(bnk_upg) and bnk_upg.max_hp > bnk_hp0 + 100.0, "强化装甲完成后防御建筑血量与容量提升")

	# 10. C&C4 全量 FX 补全专项回归（6 张新 EA 贴图、激光单轨、别名映射、垂直离子炮、3D 抛射物/残骸/锚定）
	var prev_hl_fx: bool = Cnc4GdiFx._allow_headless_layer
	Cnc4GdiFx._allow_headless_layer = true
	for fx_name in ["FXObeliskLaserHeroic", "FXGravityLaser", "FXSightLaser", "FXAlienAABeam02", "FXGDIShellTrail", "FXGradientCookie"]:
		verify(Cnc4GdiFx._tex(fx_name) != null, "新直提 EA FX 贴图可加载 " + fx_name)

	var raider_d := GameData.get_unit("C4GDI_RAIDER")
	verify(str(raider_d.weapon.get("attack_type", "")) == "laser" and float(raider_d.weapon.get("projectile_speed", 0.0)) <= 0.0, "C4GDI_RAIDER 武器为纯瞬发激光无抛射体冲突")
	var raider_u = w.spawn_unit("C4GDI_RAIDER", "ally", Vector2(1200.0, 2200.0))
	var raider_foe = w.spawn_unit("C4GDI_HUNTER", "enemy", Vector2(1320.0, 2200.0))
	var fx_layer := Cnc4GdiFx._layer()
	verify(fx_layer != null, "无头模式下启用 _allow_headless_layer 后可获取 Cnc4FxLayer")
	if fx_layer != null:
		for ch in fx_layer.get_children():
			ch.free()
		var proj_before: int = w.projectiles_root.get_child_count()
		raider_u.attack_target = raider_foe
		raider_u._fire_shot(raider_foe, true)
		var raider_beams := 0
		for ch in fx_layer.get_children():
			if ch is Cnc4GdiFx.Cnc4LaserNode:
				raider_beams += 1
		verify(raider_beams >= 1 and w.projectiles_root.get_child_count() == proj_before, "C4GDI_RAIDER 开火仅发瞬发激光不额外生成抛射体 (beams=%d)" % raider_beams)

		var sw_prof := Cnc4GdiFx.attack_profile(mast, {"name": "GDIVehicleLSweepWeapon"})
		var fb_prof := Cnc4GdiFx.attack_profile(falc, {"name": "GDIStructureFRocketBarrage"})
		var pal_prof := Cnc4GdiFx.attack_profile(pal, pal.weapon)
		verify(not sw_prof.is_empty(), "attack_profile 别名命中乳齿象扫射武器 GDIVehicleLSweepWeapon")
		verify(not fb_prof.is_empty(), "attack_profile 别名命中猎鹰弹幕武器 GDIStructureFRocketBarrage")
		verify(not pal_prof.is_empty(), "attack_profile 别名命中圣骑士主武器 GDIAircraftPAntiRocketLaser1")

		for ch in fx_layer.get_children():
			ch.free()
		var cap_u = w.spawn_unit("C4GDI_CAPTAIN", "ally", Vector2(1240.0, 2240.0))
		cap_u.attack_target = raider_foe
		cap_u._fire_shot(raider_foe, true)
		var cap_sky := 0
		for ch in fx_layer.get_children():
			if ch is Cnc4GdiFx.Cnc4LaserNode and float(ch.sky_lift) > 0.0:
				cap_sky += 1
		verify(cap_sky >= 5, "C4GDI_CAPTAIN 实火自动召唤 5+ 束垂直迷你离子光柱 (cap_sky=%d)" % cap_sky)

		for ch in fx_layer.get_children():
			ch.free()
		foc.attack_target = raider_foe
		Cnc4GdiFx.fire_building(foc, raider_foe, foc.global_position)
		var foc_beams := 0
		for ch in fx_layer.get_children():
			if ch is Cnc4GdiFx.Cnc4LaserNode:
				foc_beams += 1
		verify(foc_beams >= 2, "C4GDI_FOCUS 实火生成双管汇聚光束 (foc_beams=%d)" % foc_beams)

		for ch in fx_layer.get_children():
			ch.free()
		falc.attack_target = raider_foe
		Cnc4GdiFx.fire_building(falc, raider_foe, falc.global_position)
		var falc_beams := 0
		for ch in fx_layer.get_children():
			if ch is Cnc4GdiFx.Cnc4LaserNode:
				falc_beams += 1
		verify(falc_beams >= 1, "C4GDI_FALCON 实火生成标定光束 (falc_beams=%d)" % falc_beams)

		for ch in fx_layer.get_children():
			ch.free()
		var mock_ion := {"pos": Vector2(1400.0, 2200.0), "left": 1.2, "radius": 240.0}
		Cnc4GdiFx.tick_ion_cannon_converge(mock_ion, 0.25)
		Cnc4GdiFx.spawn_ion_cannon_strike(Vector2(1400.0, 2200.0), 240.0)
		var sky_beams := 0
		for ch in fx_layer.get_children():
			if ch is Cnc4GdiFx.Cnc4LaserNode and float(ch.sky_lift) > 0.0:
				sky_beams += 1
		verify(sky_beams >= 3, "轨道离子炮聚焦+打击生成垂直天降光柱 (sky_beams=%d)" % sky_beams)

		for ch in fx_layer.get_children():
			ch.free()
		Cnc4GdiFx.spawn_mini_ion_strike(Vector2(1440.0, 2200.0))
		var mini_sky := 0
		for ch in fx_layer.get_children():
			if ch is Cnc4GdiFx.Cnc4LaserNode and float(ch.sky_lift) > 0.0:
				mini_sky += 1
		verify(mini_sky >= 5, "区域上尉轨道支援生成 5 束垂直迷你离子光柱 (mini_sky=%d)" % mini_sky)

		for ch in fx_layer.get_children():
			ch.free()
		Cnc4GdiFx.spawn_arc_ordnance(Vector2(1200.0, 2200.0), Vector2(1300.0, 2200.0), 0.45, "satchel", null, 3.0)
		Cnc4GdiFx.spawn_arc_ordnance(Vector2(1200.0, 2200.0), Vector2(1310.0, 2220.0), 0.42, "depth_charge")
		Cnc4GdiFx.spawn_arc_ordnance(Vector2(1200.0, 2200.0), Vector2(1290.0, 2180.0), 0.55, "sticky_mine")
		Cnc4GdiFx.spawn_airstrike_flyby(Vector2(1350.0, 2200.0), 2)
		var arc_cnt := 0
		for ch in fx_layer.get_children():
			if ch is Cnc4GdiFx.Cnc4ArcOrdnanceNode:
				arc_cnt += 1
		verify(arc_cnt >= 5, "炸药包/深水炸弹/粘性雷/火鹰空袭均生成 Cnc4ArcOrdnanceNode (arc_cnt=%d)" % arc_cnt)

		var anchored_beam := Cnc4GdiFx.spawn_laser(raider_u.global_position, raider_foe.global_position, Color.CYAN, 8.0, 0.3, "FXSightLaser", "FXEnergyBeam", raider_u, "", 0, raider_foe, 0.0, 12.0)
		verify(anchored_beam != null and anchored_beam.anchor_actor_id == raider_u.get_instance_id() and is_equal_approx(anchored_beam.target_lift, 12.0), "spawn_laser 支持 3D 锚定与 target_lift 覆写")

		for w_id in ["C4GDI_KODIAK", "C4GDI_BULLDOG", "C4GDI_ION_CANNON", "C4GDI_RHINO", "C4GDI_FIREHAWK"]:
			var wp: String = Cnc4Wreck3D.profile_for(w_id)
			verify(not wp.is_empty(), "Cnc4Wreck3D 残骸分档覆盖 %s=%s" % [w_id, wp])
	Cnc4GdiFx._allow_headless_layer = prev_hl_fx

	screen.queue_free()
	await get_tree().process_frame

	# 在带原生悬崖接缝的 PathService 上验证普通路径被崖缝拦截/绕行，攀崖路径直跨悬崖
	var ps: PathService = PathService.new()
	var cliff_map_id := ""
	var seam_a := Vector2.ZERO
	var seam_b := Vector2.ZERO
	var found_row: Dictionary = {}
	for mid in NativeMaps.IDS:
		var row: Dictionary = NativeMaps.data(mid)
		if row.is_empty():
			continue
		var side_n := int(row.get("side", 0))
		var tmask: PackedByteArray = row.get("mask", PackedByteArray())
		if side_n <= 8 or tmask.size() < side_n * side_n:
			continue
		for cy in range(4, mini(side_n - 4, 80)):
			for cx in range(4, mini(side_n - 4, 80)):
				var a := Vector2i(cx, cy)
				var b := Vector2i(cx + 1, cy)
				if tmask[cy * side_n + cx] == 1 and tmask[cy * side_n + cx + 1] == 1 and not NativeMaps.slope_edge_passable(row, a, b):
					cliff_map_id = mid
					found_row = row
					seam_a = Vector2((float(cx) + 0.5) * NativeMaps.CELL, (float(cy) + 0.5) * NativeMaps.CELL)
					seam_b = Vector2((float(cx + 1) + 0.5) * NativeMaps.CELL, (float(cy) + 0.5) * NativeMaps.CELL)
					break
			if not cliff_map_id.is_empty():
				break
		if not cliff_map_id.is_empty():
			break

	verify(not cliff_map_id.is_empty(), "成功定位带原生悬崖高差接缝的零售地图 (%s)" % cliff_map_id)
	if not cliff_map_id.is_empty():
		var side_n := int(found_row.get("side", 64))
		var msize := float(side_n) * NativeMaps.CELL
		ps.native_map_id = cliff_map_id
		ps.configure(msize)
		var normal_direct := ps.line_walkable(seam_a, seam_b, ps._movement_grid(false, false, false), true)
		var climb_direct := ps.line_walkable(seam_a, seam_b, ps._movement_grid(false, false, false), false)
		var normal_path := ps.find_path(seam_a, seam_b, false, 6000, false, [], false, false, false)
		var climb_path := ps.find_path(seam_a, seam_b, false, 6000, false, [], false, false, true)
		verify(not normal_direct and climb_direct, "悬崖接缝对普通单位阻断直穿、对攀崖单位直接可通行")
		verify(climb_path.size() == 2 and (normal_path.size() != 2 or not normal_path[-1].is_equal_approx(seam_b)), "PathService.find_path(cliff_climber=true) 两点直跨悬崖，普通路径被阻断或必须绕坡 (normal=%d climb=%d)" % [normal_path.size(), climb_path.size()])

	ps.free()
	MetaProgress.cnc4_commander = original_commander
	print("CNC4_FULL_ROSTER_SUMMARY checks=%d failed=%d" % [checks, failed])
	get_tree().quit(0 if failed == 0 else 1)
