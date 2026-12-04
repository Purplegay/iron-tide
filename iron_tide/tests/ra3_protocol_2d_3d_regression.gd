extends Node
## RA2 2D 地图与 RA3 3D 地图双端苏军协议伤害、特效、迷雾显形与调用分离专项回归。
## - 无头模式：校验 RA2 2D（yr_dryheat，开迷雾）与 RA3 地图数据层（ra3_infinity_isle，开迷雾）全协议伤害、驻军伤害、迷雾显形、单位名单与 2D 呈现。
## - 隔离 GPU 模式：额外校验 Ra3World3DStage 真实 3D 舞台下（且地图 (0,0) 处于迷雾时！）协议独立 3D 调用、3D 屏幕拾取、全协议真实伤害与 3D 协议特效真实绘制。

const Protos := preload("res://scripts/rules/ra3_soviet_protocols.gd")
const MapBridge := preload("res://scripts/rules/ra3_protocol_map_bridge.gd")
const Ra3StageFx := preload("res://scripts/world/ra3_stage_ra3_fx.gd")
const ProtocolFx := preload("res://scripts/units/ra3_protocol_fx.gd")

var checks := 0
var failed := 0
var out_dir := OS.get_environment("IRON_OUT")

func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failed += 1
		print("FAIL: ", label)

func _advance(w, seconds: float, step_3d := false) -> void:
	var steps := maxi(1, roundi(seconds * 20.0))
	for _i in steps:
		Protos.tick(w, 0.05 * BattleClock.NORMAL_SCALE)
		if step_3d and is_instance_valid(w.stage_3d) and w.stage_3d.ready_ok:
			w.stage_3d.protocol_fx_clock += 0.05

func _unlock_all_for_test(w) -> void:
	var s := Protos.side_state(w, "ally", true)
	s["rank"] = 10
	s["points"] = 20
	s["unlocked"] = []
	s["cooldowns"] = {}
	for i in Protos.nodes().size():
		Protos.unlock(w, "ally", i)
	# 释放各槽冷却便于逐项验证
	for slot in Protos.ACTIVE_SLOTS:
		s["cooldowns"][slot] = 0.0

func _run_map_suite(map_id: String, expect_3d_stage: bool) -> void:
	var tag := ("3D_" if expect_3d_stage else "2D_") + map_id
	BattleRequest.configure_skirmish("ra2", {
		"country": "苏联 (RA3)",
		"enemy_country": "苏联 (RA3)",
		"map_layout": map_id,
		"opening": "prebuilt",
		"map_size": 3200,
		"starting_funds": 10000,
		"fog_of_war": true,
	})
	var screen = load("res://scenes/battle.tscn").instantiate()
	add_child(screen)
	await get_tree().process_frame
	await get_tree().process_frame
	var w = screen.battle
	var has_stage := Ra3World3DStage.is_active_for(w)
	check(has_stage == expect_3d_stage, "%s: 地图管线匹配 (expect_3d=%s got=%s)" % [tag, str(expect_3d_stage), str(has_stage)])
	check(MapBridge.pipeline_kind(w) == ("ra3_3d" if expect_3d_stage else "ra2_2d"), "%s: MapBridge 管线标签正确" % tag)
	# 确认地图 (0,0) 处于战争迷雾（复现曾导致 3D 协议特效全部消失的根因场景）
	check(w.fog != null and not w.position_visible_to("ally", Vector2(20.0, 20.0)), "%s: 左上角(0,0)处于迷雾中" % tag)
	_unlock_all_for_test(w)

	# 找一个远离我方基地、初始处于战争迷雾中的空旷测试点
	var center := Vector2(w.map_size * 0.5, w.map_size * 0.5)
	if w.position_visible_to("ally", center):
		center = Vector2(w.map_size * 0.72, w.map_size * 0.28)
	var was_fogged: bool = not w.position_visible_to("ally", center)
	check(was_fogged, "%s: 测试打击点初始处于迷雾中" % tag)

	# 1. 轨道垃圾投放 III：对敌军单位与建筑的真实伤害 + 迷雾显形 + 特效绘制
	var orb_b = w._place_building("R3S_POWER", "enemy", center, true)
	var orb_u = w.spawn_unit("R3S_HAMMER", "enemy", center + Vector2(36.0, 0.0))
	var orb_b_hp0: float = orb_b.hp
	var orb_u_hp0: float = orb_u.hp
	if expect_3d_stage:
		w.stage_3d.focus_world_2d(center, true)
		w.stage_3d._update_camera_transform(1.0)
		var sp_orb: Vector2 = w.stage_3d.world_2d_to_screen(center, 0.0)
		check(MapBridge.ra3_cast_at_screen(w, "ally", "orbital", sp_orb), "%s: 3D 独立入口施放轨道垃圾投放" % tag)
	else:
		check(MapBridge.ra2_cast_at(w, "ally", "orbital", center), "%s: 2D 独立入口施放轨道垃圾投放" % tag)
	check(w.position_visible_to("ally", center), "%s: 轨道垃圾施放后自动揭开目标区迷雾" % tag)
	if expect_3d_stage:
		var legacy_fx = w.effects_root.get_node_or_null("Ra3ProtocolFx")
		check(legacy_fx == null or not legacy_fx.visible, "%s: 3D 地图不启用 2D Ra3ProtocolFx 节点" % tag)
		await get_tree().process_frame
		check(w.stage_3d.feedback.ra3_fx_visuals > 0, "%s: 3D 地图(0,0)有迷雾时轨道预警特效真实绘制 (visuals=%d)" % [tag, w.stage_3d.feedback.ra3_fx_visuals])
	else:
		var fx2d = w.effects_root.get_node_or_null("Ra3ProtocolFx")
		check(fx2d != null and fx2d is ProtocolFx and fx2d.visible and fx2d._has_visible_content(), "%s: 2D 地图挂载并激活 Ra3ProtocolFx" % tag)
	# 推进至轨道垃圾 III 落地（delay=9.0s -> 推进 9.2s，捕捉爆炸瞬态）
	_advance(w, 9.2, expect_3d_stage)
	check(not w.actor_alive(orb_b) or orb_b.hp < orb_b_hp0, "%s: 轨道垃圾对敌军建筑造成真实伤害 (%.1f -> %.1f)" % [tag, orb_b_hp0, orb_b.hp if is_instance_valid(orb_b) else 0.0])
	check(not w.actor_alive(orb_u) or orb_u.hp < orb_u_hp0, "%s: 轨道垃圾对敌军载具造成真实伤害 (%.1f -> %.1f)" % [tag, orb_u_hp0, orb_u.hp if is_instance_valid(orb_u) else 0.0])
	if expect_3d_stage:
		await get_tree().process_frame
		check(w.stage_3d.feedback.ra3_fx_visuals > 0, "%s: 3D 轨道爆炸瞬间特效真实绘制" % tag)
	_advance(w, 4.0, expect_3d_stage)

	# 2. 辐射空袭 III：对敌军步兵、载具与建筑内驻军步兵的真实伤害 + 特效
	var des_pos := center + Vector2(-240.0, 120.0)
	var des_inf = w.spawn_unit("R3S_CONS", "enemy", des_pos)
	var des_veh = w.spawn_unit("R3S_SICKLE", "enemy", des_pos + Vector2(40.0, 0.0))
	var des_b = w._place_building("R3S_POST", "enemy", des_pos + Vector2(-45.0, 0.0), true)
	var des_occ = w.spawn_unit("R3S_CONS", "enemy", des_b.global_position)
	des_occ.embarked_in = des_b
	des_b.special["occupants"] = [des_occ]
	var veh_hp0: float = des_veh.hp
	var occ_hp0: float = des_occ.hp
	if expect_3d_stage:
		w.stage_3d.focus_world_2d(des_pos, true)
		w.stage_3d._update_camera_transform(1.0)
		check(MapBridge.ra3_cast_at(w, "ally", "desolator", des_pos), "%s: 3D 施放辐射空袭" % tag)
	else:
		check(MapBridge.ra2_cast_at(w, "ally", "desolator", des_pos), "%s: 2D 施放辐射空袭" % tag)
	_advance(w, 6.2, expect_3d_stage)
	check(not w.actor_alive(des_inf), "%s: 辐射空袭击杀敌军步兵" % tag)
	check(not w.actor_alive(des_veh) or des_veh.hp < veh_hp0, "%s: 辐射空袭对敌军载具造成辐射伤害 (%.1f -> %.1f)" % [tag, veh_hp0, des_veh.hp if is_instance_valid(des_veh) else 0.0])
	check(not w.actor_alive(des_occ) or des_occ.hp < occ_hp0, "%s: 辐射空袭对建筑驻军步兵造成真实伤害 (%.1f -> %.1f)" % [tag, occ_hp0, des_occ.hp if is_instance_valid(des_occ) else 0.0])
	if expect_3d_stage:
		await get_tree().process_frame
		check(w.stage_3d.feedback.ra3_fx_visuals > 0, "%s: 3D 辐射毒区特效真实绘制" % tag)

	# 3. 磁力卫星 III：吸取敌军载具 + 原版白名单磁暴步兵 R3S_TROOP + 3D/2D 光柱特效
	var mag_pos := center + Vector2(240.0, 120.0)
	var mag_tank = w.spawn_unit("R3S_HAMMER", "enemy", mag_pos)
	var mag_troop = w.spawn_unit("R3S_TROOP", "enemy", mag_pos + Vector2(18.0, 0.0))
	if expect_3d_stage:
		w.stage_3d.focus_world_2d(mag_pos, true)
		w.stage_3d._update_camera_transform(1.0)
		check(MapBridge.ra3_cast_at(w, "ally", "magsat", mag_pos), "%s: 3D 施放磁力卫星" % tag)
	else:
		check(MapBridge.ra2_cast_at(w, "ally", "magsat", mag_pos), "%s: 2D 施放磁力卫星" % tag)
	_advance(w, 8.2, expect_3d_stage)
	check(not w.actor_alive(mag_tank), "%s: 磁力卫星吸顶摧毁重型载具" % tag)
	check(not w.actor_alive(mag_troop), "%s: 磁力卫星按原版白名单吸取磁暴步兵" % tag)
	if expect_3d_stage:
		await get_tree().process_frame
		check(w.stage_3d.feedback.ra3_fx_visuals > 0, "%s: 3D 磁力卫星光柱特效真实绘制" % tag)

	# 4. 磁力奇点：牵引 + 建筑/载具/步兵伤害 + 特效
	var sing_pos := center + Vector2(0.0, -220.0)
	var sing_inf = w.spawn_unit("R3S_CONS", "enemy", sing_pos + Vector2(95.0, 0.0))
	var sing_veh = w.spawn_unit("R3S_HAMMER", "enemy", sing_pos + Vector2(120.0, 0.0))
	var sing_b = w._place_building("R3S_POWER", "enemy", sing_pos + Vector2(-80.0, 0.0), true)
	var sv_hp0: float = sing_veh.hp
	var sb_hp0: float = sing_b.hp
	if expect_3d_stage:
		w.stage_3d.focus_world_2d(sing_pos, true)
		w.stage_3d._update_camera_transform(1.0)
		check(MapBridge.ra3_cast_at(w, "ally", "singularity", sing_pos), "%s: 3D 施放磁力奇点" % tag)
	else:
		check(MapBridge.ra2_cast_at(w, "ally", "singularity", sing_pos), "%s: 2D 施放磁力奇点" % tag)
	_advance(w, 7.0, expect_3d_stage)
	check(not w.actor_alive(sing_inf), "%s: 磁力奇点击杀步兵" % tag)
	check(not w.actor_alive(sing_veh) or (sing_veh.hp < sv_hp0 and sing_veh.global_position.distance_to(sing_pos) < 115.0), "%s: 磁力奇点牵引并伤害载具" % tag)
	check(not w.actor_alive(sing_b) or sing_b.hp < sb_hp0, "%s: 磁力奇点对建筑造成伤害 (%.1f -> %.1f)" % [tag, sb_hp0, sing_b.hp if is_instance_valid(sing_b) else 0.0])

	# 5. 毒素腐蚀（OBJECT 目标拾取，验证 3D 屏幕抬高点选 vs 2D 平面点选）+ 现金悬赏 + 恐怖机器人奇袭（含 T2/T3 载具 R3S_HAMMER）
	var irr_unit = w.spawn_unit("R3S_HAMMER", "ally", center + Vector2(-120.0, -120.0))
	var irr_hp0: float = irr_unit.hp
	if expect_3d_stage:
		w.stage_3d.focus_world_2d(irr_unit.global_position, true)
		w.stage_3d._update_camera_transform(1.0)
		w.stage_3d._sync_entities(0.016)
		# 模拟玩家点击 3D 车身顶部（地面投影偏移），验证 3D 屏幕实体拾取稳定命中
		var body_sp: Vector2 = w.stage_3d.world_2d_to_screen(irr_unit.global_position, 1.4)
		check(MapBridge.ra3_cast_at_screen(w, "ally", "irradiate", body_sp), "%s: 3D 屏幕拾取对友军载具施放毒素腐蚀" % tag)
	else:
		check(MapBridge.ra2_cast_at(w, "ally", "irradiate", irr_unit.global_position), "%s: 2D 平面拾取对友军载具施放毒素腐蚀" % tag)
	check(irr_unit.special.has("r3p_irradiated"), "%s: 毒素腐蚀状态挂载成功" % tag)
	_advance(w, 0.5, expect_3d_stage)
	check(irr_unit.hp < irr_hp0, "%s: 毒素腐蚀持续扣血 (%.1f -> %.1f)" % [tag, irr_hp0, irr_unit.hp])

	var bounty_enemy = w.spawn_unit("R3S_HAMMER", "enemy", irr_unit.global_position + Vector2(60.0, 0.0))
	if expect_3d_stage:
		check(MapBridge.ra3_cast_at(w, "ally", "kickbacks", bounty_enemy.global_position), "%s: 3D 施放现金悬赏" % tag)
	else:
		check(MapBridge.ra2_cast_at(w, "ally", "kickbacks", bounty_enemy.global_position), "%s: 2D 施放现金悬赏" % tag)
	check(bounty_enemy.special.has("r3p_bounty"), "%s: 现金悬赏标记成功" % tag)
	var funds0: float = w.funds
	bounty_enemy.receive_hit(99999.0, "explosive", {})
	check(w.funds > funds0, "%s: 现金悬赏击杀返现到账" % tag)

	# 毒素腐蚀死亡瞬间原版 Weapon_IrradiatedTargetDieOneShot (5000 辐射伤) + 恐怖机器人奇袭支持 R3S_HAMMER
	var irr_bystander = w.spawn_unit("R3S_CONS", "enemy", irr_unit.global_position + Vector2(40.0, 0.0))
	var irr_veh_near = w.spawn_unit("R3S_HAMMER", "enemy", irr_unit.global_position + Vector2(-45.0, 0.0))
	var irr_veh_hp0: float = irr_veh_near.hp
	Protos.test_force_drone_roll = 0.1
	var drones_before: int = w.units.filter(func(u): return is_instance_valid(u) and u.special.has("r3p_egg_spawn")).size()
	irr_unit.receive_hit(99999.0, "explosive", {})
	Protos.test_force_drone_roll = -1.0
	var drones_after: int = w.units.filter(func(u): return is_instance_valid(u) and u.special.has("r3p_egg_spawn")).size()
	check(drones_after > drones_before, "%s: 恐怖机器人奇袭支持 R3S_HAMMER 阵亡生成机蛛" % tag)
	check(not w.actor_alive(irr_bystander), "%s: 毒素腐蚀死亡瞬间 5000 辐射爆发秒杀周边步兵" % tag)
	check(not w.actor_alive(irr_veh_near) or irr_veh_near.hp < irr_veh_hp0, "%s: 毒素腐蚀死亡爆发按辐射护甲伤害载具" % tag)

	# 6. 验证原版轨道垃圾投放 falling_bodies 队列结构（含流星前奏、主卫星 SUSATELITEC 与轨道库载具）
	var st_orb := Protos.side_state(w, "ally", true)
	st_orb["cooldowns"]["orbital"] = 0.0
	st_orb["orbit_store"] = ["R3S_HAMMER"]
	var orb_pos := center + Vector2(-180.0, -180.0)
	check(Protos.cast_slot(w, "ally", "orbital", orb_pos), "%s: 携带轨道库载具施放轨道垃圾 III" % tag)
	var orb_ev: Dictionary = (w.allied_state.get(Protos.EVENTS_KEY, []) as Array).back()
	var bodies: Array = orb_ev.get("falling_bodies", [])
	check(bodies.filter(func(b): return b.kind == "meteor").size() == 12, "%s: 轨道垃圾 III 生成 12 枚原版流星前奏" % tag)
	check(bodies.filter(func(b): return b.kind == "sat3").size() == 1, "%s: 轨道垃圾 III 生成 1 枚巨型空间站 SUSATELITEC" % tag)
	check(bodies.any(func(b): return b.kind == "stored_unit" and b.unit_id == "R3S_HAMMER"), "%s: 轨道垃圾投放按原版消费磁力卫星载具模型下坠" % tag)

	# 若指定 IRON_OUT 且为 3D 地图，布设集中展示场景拍 1 张关键验收图
	if expect_3d_stage and not out_dir.is_empty():
		var showcase := center
		var s := Protos.side_state(w, "ally", true)
		for slot in Protos.ACTIVE_SLOTS:
			s["cooldowns"][slot] = 0.0
		w.stage_3d.focus_world_2d(showcase, true)
		w.stage_3d._update_camera_transform(1.0)
		MapBridge.ra3_cast_at(w, "ally", "desolator", showcase + Vector2(-130.0, 60.0))
		MapBridge.ra3_cast_at(w, "ally", "magsat", showcase + Vector2(130.0, 50.0))
		MapBridge.ra3_cast_at(w, "ally", "singularity", showcase + Vector2(0.0, -110.0))
		MapBridge.ra3_cast_at(w, "ally", "orbital", showcase)
		_advance(w, 9.15, true)
		await get_tree().process_frame
		await RenderingServer.frame_post_draw
		DirAccess.make_dir_recursive_absolute(out_dir)
		get_viewport().get_texture().get_image().save_png(out_dir + "/ra3_3d_protocols_fx.png")

	screen.queue_free()
	await get_tree().process_frame
	await get_tree().process_frame

func _check_native_assets() -> void:
	var bank: Dictionary = Ra3ProtocolNativeFx.bank()
	check(bank.get("effects", {}).size() == 8, "原版协议 FXList 数量为 8")
	check(bank.get("particles", {}).size() == 76, "原版协议 ParticleSystem 数量为 76")
	check(bank.get("textures", []).size() == 20, "原版协议粒子贴图数量为 20")
	for tname in bank.get("textures", []):
		check(Ra3ProtocolNativeFx.fx_tex(str(tname)) != null, "原版粒子贴图可加载: " + str(tname))
	for slot in Protos.ACTIVE_SLOTS:
		check(Ra3ProtocolNativeFx.slot_decal(slot) != null, "原版瞄准贴花可加载: " + slot)
	for dname in ["EXToxicDecal", "FXToxicDecal"]:
		check(Ra3ProtocolNativeFx.decal_texture(dname) != null, "原版毒液贴花可加载: " + dname)
	for mid in ["SUSATELITEA", "SUSATELITEB", "SUSATELITEC", "FXPRODUCTIONKICKBACK", "SUTOXICCORROSIONSATELLITE", "FXMAGNETICSATELLITECURSOR", "FXMAGNETICSATELLITE", "FXMAGNETICSATELLITEDISTORT", "FXTESLASINGULARITY_SKN", "FXTESLASINGULARITYCORE", "GPFLAREGEO", "SUSUPPORTBOMBER", "SUSUPPORTBOMBERBOMB"]:
		var pack := Ra3ProtocolNativeFx.load_model_pack(mid)
		check(not pack.is_empty() and not (pack.get("meshes", []) as Array).is_empty(), "原版 3D 模型可加载: " + mid)
	for clip_k in ["A", "B", "C"]:
		var pts := Ra3ProtocolNativeFx.sample_singularity_arm_points(clip_k, 0.4, 1.0)
		check(pts.size() == 6, "原版磁力奇点骨骼动画采样 6 节点: " + clip_k)
	var expected_col := {"SUSATELITEA": 9, "SUSATELITEB": 14, "SUSATELITEC": 17}
	for cstem: String in expected_col:
		var wpath: String = Ra3ProtocolNativeFx.COLLAPSE_DIR + cstem + "/wreck.json"
		var bpath: String = Ra3ProtocolNativeFx.COLLAPSE_DIR + cstem + "/burnt.png"
		var doc: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(wpath)) if FileAccess.file_exists(wpath) else {}
		check(doc.get("pieces", []).size() == int(expected_col[cstem]) and ResourceLoader.exists(bpath), "原版卫星残骸 _COL 完整: " + cstem)
	var audio_doc: Dictionary = GameData.raw_docs.get("ra3_protocol_fx_audio.json", {})
	var asounds: Dictionary = audio_doc.get("sounds", {})
	check(asounds.get("specs", {}).size() == 16 and asounds.get("entries", {}).size() == 79, "原版协议补充音频 16 组 79 条完整")
	for sid in asounds.get("specs", {}):
		check(GameData.ra2_sound_specs.has(sid), "补充音效已注册: " + str(sid))

func _ready() -> void:
	seed(20261204)
	_check_native_assets()
	var is_headless := DisplayServer.get_name() == "headless"
	await _run_map_suite("yr_dryheat", false)
	await _run_map_suite("ra3_infinity_isle", not is_headless)
	print("RA3_PROTOCOL_2D_3D checks=", checks, " failed=", failed, " headless=", is_headless)
	get_tree().quit(1 if failed > 0 else 0)
