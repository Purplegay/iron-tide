extends Node
## 无头专项回归：验证英雄列传 FPS 模式 RA3 防御建筑独立炮塔/炮管/炮口拆件、
## 底座静止+炮塔360°追踪+真实抬头仰射+后坐回弹、防御塔自动攻击敌军/敌建筑与飘字反馈、
## 以及敌方火箭/坦克炮弹防首帧自爆并命中防御塔。

var checks := 0
var failed := 0

func check(ok: bool, label: String, detail = null) -> void:
	checks += 1
	if not ok:
		failed += 1
		push_error("[FAIL] %s -> %s" % [label, str(detail)])
	else:
		print("[PASS] " + label)

func _ready() -> void:
	if not OS.get_user_data_dir().contains("CodexIronTideValidation"):
		push_error("必须使用隔离存档目录运行测试")
		get_tree().quit(2)
		return
	run.call_deferred()

func _make_key(kc: Key) -> InputEventKey:
	var ev := InputEventKey.new()
	ev.keycode = kc
	ev.pressed = true
	ev.echo = false
	return ev

func run() -> void:
	print("=== 开始验证 FPS RA3 防御建筑炮塔拆件与攻击全链路 ===")
	ChroniclesProgress.invalidate_cache()
	ChroniclesProgress.active_hero_id = "E2"
	ChroniclesProgress.active_chapter_id = "furnace_ch1_hearth_echo"
	ChroniclesProgress.active_difficulty_id = "standard"

	# 1. 验证 5 座 RA3 防御建筑的独立刚体拆件结构、底座静止、旋转/俯仰方向、后坐力与真实炮口
	for kind_id in ["SENTRY", "FLAK_TOWER", "ENEMY_PILLBOX", "ENEMY_PRISM", "TESLA_COIL"]:
		var s := ChroniclesRa2Structures3D.new()
		add_child(s)
		s.setup(kind_id, "#ff5b4a", false)
		if kind_id in ["SENTRY", "FLAK_TOWER", "ENEMY_PILLBOX"]:
			s.update_pose(1.0, Vector3(0.0, 0.0, -1.0), 0.55)
			s.trigger_recoil(0.4)
			s.update_pose(0.016, Vector3(0.0, 0.0, -1.0), 0.55)
			var m0 := s.get_muzzle_world_pos()
			var m1 := s.get_muzzle_world_pos()
			var base_static := absf(s.rotation.y) < 0.001 and absf(s.rig_holder.rotation.y) < 0.001
			var tur_ok := s.has_split_turret() and absf(s.turret_pivot.rotation.y - PI * 0.5) < 0.08
			var pit_ok := s.has_split_pitch() and s.pitch_pivot.rotation.z > 0.40
			var recoil_ok := s.recoil_holder != null and s.recoil_holder.position.x < -0.5
			var muzzle_forward := m0.z < -0.35 and m0.y > 0.8 and m0.distance_to(m1) > 0.05
			check(
				base_static and tur_ok and pit_ok and recoil_ok and muzzle_forward,
				"%s 已拆分独立底座/炮塔/俯仰炮管与多炮口：底座静止、炮塔朝北旋转、炮管向上抬头并带真实后坐" % kind_id,
				[base_static, tur_ok, pit_ok, recoil_ok, muzzle_forward, m0, m1]
			)
			if kind_id == "SENTRY":
				var op_mi := s.get_operator_mesh()
				var op_mat := op_mi.material_override as ShaderMaterial if op_mi != null else null
				var op_has_tex := op_mat != null and op_mat.get_shader_parameter("diffuse_map") != null and bool(op_mat.get_shader_parameter("use_alpha_house_mask"))
				var pelvis_bi := s.skeleton.find_bone("bone_5695c267") if s.skeleton != null else -1
				var head_bi := s.skeleton.find_bone("HEAD") if s.skeleton != null else -1
				var pelvis_gp := s.skeleton.get_bone_global_pose(pelvis_bi).origin if pelvis_bi >= 0 else Vector3.ZERO
				var head_gp := s.skeleton.get_bone_global_pose(head_bi).origin if head_bi >= 0 else Vector3.ZERO
				# 炮塔朝北(-Z)时，操炮手坐在枪后(+Z方向约 +3.76)，高度 y 处于座椅(约6.27)与头顶(约11.41)
				var op_seated := pelvis_bi >= 0 and head_bi >= 0 and pelvis_gp.z > 2.5 and absf(pelvis_gp.x) < 1.0 and pelvis_gp.y > 5.0 and pelvis_gp.y < 7.5 and head_gp.y > 10.0 and head_gp.y < 12.8
				var op_in_attack := s._operator_clip_name == "attack"
				check(
					s.has_operator_mesh() and op_mi.skin != null and op_has_tex and op_seated and op_in_attack,
					"SENTRY 补齐原版苏联蒙皮操炮手：带 Infantry.fx 阵营色贴图、端坐炮位随炮塔转向并触发开火压枪动画",
					[s.has_operator_mesh(), op_has_tex, pelvis_gp, head_gp, s._operator_clip_name]
				)
				var s_holo := ChroniclesRa2Structures3D.new()
				add_child(s_holo)
				s_holo.setup("SENTRY", "#ff5b4a", true)
				var holo_p_bi := s_holo.skeleton.find_bone("bone_5695c267") if s_holo.skeleton != null else -1
				var holo_p_gp := s_holo.skeleton.get_bone_global_pose(holo_p_bi).origin if holo_p_bi >= 0 else Vector3.ZERO
				check(
					s_holo.has_operator_mesh() and holo_p_gp.x < -2.5 and holo_p_gp.y > 5.0 and holo_p_gp.y < 7.5,
					"SENTRY 放置全息预览同步显示端坐操炮手且首帧无 T-pose",
					[s_holo.has_operator_mesh(), holo_p_gp]
				)
				s_holo.queue_free()
		elif kind_id == "ENEMY_PRISM":
			s.update_pose(1.0, Vector3(0.0, 0.0, 1.0), 0.0)
			var m_prism := s.get_muzzle_world_pos()
			check(
				s.has_split_turret() and absf(s.rig_holder.rotation.y) < 0.001
				and absf(s.turret_pivot.rotation.y + PI * 0.5) < 0.08
				and m_prism.y > s.model_height * 0.70,
				"ENEMY_PRISM 拆出顶部独立旋转光棱炮头并从塔顶 FX_WeaponA 发射",
				[s.has_split_turret(), s.turret_pivot.rotation.y if s.turret_pivot != null else 0.0, m_prism, s.model_height]
			)
		elif kind_id == "TESLA_COIL":
			var m_tesla := s.get_muzzle_world_pos()
			check(
				m_tesla.y > s.model_height * 0.72 and s.charge_orb != null,
				"TESLA_COIL 从顶端 BONE_CONTACT_POINT_04 发射高压电弧并挂载脉冲球",
				[m_tesla, s.model_height]
			)
		s.queue_free()

	# 2. 进入真实关卡验证哨戒炮/防空炮/磁暴塔自动攻击敌军、敌方建筑、高空抬头与伤害飘字
	var stage := (load("res://scenes/chronicles_tps_stage.tscn") as PackedScene).instantiate() as ChroniclesTpsStage
	add_child(stage)
	await get_tree().process_frame
	await get_tree().physics_frame

	stage.field_scrap = 3000
	for a in stage.allies:
		if is_instance_valid(a):
			a.alive = false
			a.queue_free()
	stage.allies.clear()

	stage.player.global_position = Vector3(0.0, 0.1, -4.0)
	stage.player.yaw = 0.0
	stage.player.pitch = -0.25
	stage.player._update_visual_and_camera(0.016)

	stage._unhandled_input(_make_key(KEY_1))
	var ok_s := stage.confirm_tower_placement(Vector3(-8.0, 0.0, -10.5), Vector3.UP)
	stage._unhandled_input(_make_key(KEY_2))
	var ok_f := stage.confirm_tower_placement(Vector3(0.0, 0.0, -10.5), Vector3.UP)
	stage._unhandled_input(_make_key(KEY_3))
	var ok_t := stage.confirm_tower_placement(Vector3(8.5, 0.0, -10.5), Vector3.UP)
	check(ok_s and ok_f and ok_t and stage.player_defenses.size() == 3, "真实键鼠流程部署哨戒炮/防空炮/磁暴塔成功")

	var sentry: ChroniclesPlayerDefense = stage.player_defenses[0]
	var flak: ChroniclesPlayerDefense = stage.player_defenses[1]
	var tesla: ChroniclesPlayerDefense = stage.player_defenses[2]

	var s_st := [0]; var f_st := [0]; var t_st := [0]
	var s_e := [0]; var f_air_e := [0]; var f_ground_e := [0]; var t_e := [0]
	sentry.fired_at_structure.connect(func(_t,_f,_st,_d,_s,_w): s_st[0] += 1)
	flak.fired_at_structure.connect(func(_t,_f,_st,_d,_s,_w): f_st[0] += 1)
	tesla.fired_at_structure.connect(func(_t,_f,_st,_d,_s,_w): t_st[0] += 1)
	sentry.fired_at_enemy.connect(func(_t,_f,_e,_d,_s,_w): s_e[0] += 1)
	flak.fired_at_enemy.connect(func(_t,_f,e,_d,_s,_w):
		if e is ChroniclesEnemyActor and (e as ChroniclesEnemyActor).airborne:
			f_air_e[0] += 1
		else:
			f_ground_e[0] += 1
	)
	tesla.fired_at_enemy.connect(func(_t,_f,_e,_d,_s,_w): t_e[0] += 1)

	var pb_west: ChroniclesEnemyStructure = stage.enemy_structures[0]
	var pb_east: ChroniclesEnemyStructure = stage.enemy_structures[1]
	var pb_w0 := pb_west.hp
	var pb_e0 := pb_east.hp
	for _i in 35:
		stage.step_simulation(0.05)
	check(
		s_st[0] > 0 and t_st[0] > 0 and f_st[0] == 0
		and pb_west.hp < pb_w0 and pb_east.hp < pb_e0,
		"哨戒炮/磁暴塔自动攻击射程内敌方防御建筑，且苏联防空炮（FLAK_TOWER）严格 0 次攻击地面建筑",
		[s_st[0], f_st[0], t_st[0], pb_w0 - pb_west.hp, pb_e0 - pb_east.hp]
	)

	# 仅生成地面单位（E1 + MTNK），验证防空炮绝不开火打地面单位
	stage.player.global_position = Vector3(0.0, 0.1, 14.0)
	stage.player.hp = stage.player.max_hp
	var e1 := stage.spawn_enemy("E1", Vector3(-8.0, 0.0, -20.0))
	var mtnk := stage.spawn_enemy("MTNK", Vector3(8.5, 0.0, -20.0))
	var e1_hp0 := e1.hp
	var mtnk_hp0 := mtnk.hp
	for _i in 25:
		stage.player.hp = stage.player.max_hp
		stage.step_simulation(0.05)
	check(
		s_e[0] > 0 and t_e[0] > 0 and f_ground_e[0] == 0 and f_st[0] == 0
		and (not is_instance_valid(e1) or e1.hp < e1_hp0)
		and (not is_instance_valid(mtnk) or mtnk.hp < mtnk_hp0),
		"仅存在地面步兵/重坦时，哨戒炮与磁暴塔正常开火消灭，防空炮严格禁止攻击地面目标",
		[s_e[0], f_ground_e[0], f_st[0], t_e[0]]
	)

	# 生成空中目标（JUMPJET），验证防空炮立即抬头仰射空军
	var jj := stage.spawn_enemy("JUMPJET", Vector3(0.0, 5.4, -22.0))
	var jj_hp0 := jj.hp
	var flak_max_pitch := 0.0
	for _i in 35:
		stage.player.hp = stage.player.max_hp
		stage.step_simulation(0.05)
		if is_instance_valid(flak) and flak.struct_3d != null and flak.struct_3d.pitch_pivot != null:
			flak_max_pitch = maxf(flak_max_pitch, flak.struct_3d.pitch_pivot.rotation.z)
	check(
		f_air_e[0] > 0 and f_ground_e[0] == 0 and f_st[0] == 0
		and (not is_instance_valid(jj) or jj.hp < jj_hp0)
		and flak_max_pitch > 0.12
		and absf(flak.struct_3d.rotation.y) < 0.001,
		"空军火箭飞行兵出现后，防空炮底座不动、双联炮管真实抬头仰射并击伤/击落空敌",
		[f_air_e[0], f_ground_e[0], f_st[0], flak_max_pitch]
	)

	# 3. 验证敌方 GGI 发射火箭弹不会第 1 帧自爆在自己脸上，能够真正飞出并命中我方防御塔
	for e_raw in stage.enemies.duplicate():
		if is_instance_valid(e_raw):
			(e_raw as ChroniclesEnemyActor).alive = false
			(e_raw as Node).queue_free()
	stage.enemies.clear()
	stage.player.global_position = Vector3(0.0, 0.1, 20.0)
	var ggi := stage.spawn_enemy("GGI", Vector3(0.0, 0.0, -17.5))
	ggi.fire_cooldown = 0.05
	var flak_hp_pre := flak.hp
	var rocket_dists_from_ggi: Array = []
	stage.fx_pool.rocket_impacted.connect(func(pos, _r, _d, _w):
		if is_instance_valid(ggi):
			rocket_dists_from_ggi.append(pos.distance_to(ggi.global_position))
	)
	for _i in 45:
		stage.step_simulation(0.05)
	var max_rocket_fly := 0.0
	for d in rocket_dists_from_ggi:
		max_rocket_fly = maxf(max_rocket_fly, float(d))
	check(
		not rocket_dists_from_ggi.is_empty() and max_rocket_fly > 4.5 and flak.hp < flak_hp_pre,
		"敌方重装大兵火箭弹不再在发射者原地首帧自爆，能够正常飞出并命中玩家防御塔",
		[rocket_dists_from_ggi, flak_hp_pre, flak.hp]
	)

	# 4. 验证敌方防御建筑与敌军直算弹道的 3D 物理掩体遮挡（开阔地命中 / 实心掩体挡弹 / 卧倒沙袋挡弹 / 不误挡电台）
	for df_raw in stage.player_defenses.duplicate():
		if is_instance_valid(df_raw):
			(df_raw as ChroniclesPlayerDefense).alive = false
			(df_raw as Node).queue_free()
	stage.player_defenses.clear()
	for e_raw in stage.enemies.duplicate():
		if is_instance_valid(e_raw):
			(e_raw as ChroniclesEnemyActor).alive = false
			(e_raw as Node).queue_free()
	stage.enemies.clear()
	await get_tree().physics_frame

	# 4a. 敌方机枪碉堡对开阔地站立主角射击 -> 未被遮挡且真实扣血
	var pb_test: ChroniclesEnemyStructure = pb_west if (is_instance_valid(pb_west) and pb_west.alive) else null
	if pb_test == null:
		pb_test = ChroniclesEnemyStructure.new()
		stage.add_child(pb_test)
		pb_test.setup({"kind": "ENEMY_PILLBOX", "pos": Vector3(-16.0, 0.0, -24.0), "activate_wave": 0}, 1.0)
	pb_test.hp = pb_test.max_hp
	pb_test.active = true
	pb_test.powered = true
	var open_player_pos := pb_test.global_position + Vector3(0.0, 0.0, 6.5)
	stage.player.global_position = open_player_pos
	stage.player.is_prone = false
	stage.player.slide_timer = 0.0
	stage.player.roll_timer = 0.0
	stage.player.hp = stage.player.max_hp
	stage.player.shield_hp = 0.0
	await get_tree().physics_frame
	var muzzle_pb := pb_test.struct_3d.get_muzzle_world_pos()
	var los_open := stage._resolve_enemy_shot_los(pb_test, muzzle_pb, stage.player.global_position + Vector3(0.0, 1.32, 0.0), "player", "mg")
	var hp_before_open := stage.player.hp
	for _k in 12:
		stage._on_structure_fired(pb_test, muzzle_pb, stage.player.global_position + Vector3(0.0, 1.32, 0.0), 12.0, "player", "mg", stage.player, "SA")
	check(
		not bool(los_open.blocked) and stage.player.hp < hp_before_open,
		"敌方机枪碉堡对开阔地站立主角直算射击正常通过视线检测并造成伤害",
		[los_open, hp_before_open, stage.player.hp]
	)

	# 4b. 实心高掩体（场景东侧碉堡 EastSovietBunkerCol）隔开敌军与敌方机枪碉堡 -> 两者直算弹道均被截断且主角 0 掉血
	var bunker_e1 := stage.spawn_enemy("E1", Vector3(17.5, 0.0, -14.5))
	var bunker_pb := ChroniclesEnemyStructure.new()
	stage.add_child(bunker_pb)
	bunker_pb.setup({"kind": "ENEMY_PILLBOX", "pos": Vector3(17.5, 0.0, -15.5), "activate_wave": 0}, 1.0)
	stage.player.global_position = Vector3(17.5, 0.0, -4.5)
	stage.player.is_prone = false
	stage.player.roll_timer = 0.0
	stage.player.hp = stage.player.max_hp
	stage.player.shield_hp = 0.0
	await get_tree().physics_frame
	var from_bunker_e1 := bunker_e1.global_position + Vector3(0.0, 1.35, 0.0)
	var from_bunker_pb := bunker_pb.struct_3d.get_muzzle_world_pos()
	var los_bunker_e1 := stage._resolve_enemy_shot_los(bunker_e1, from_bunker_e1, stage.player.global_position + Vector3(0.0, 1.32, 0.0), "player", "mg")
	var los_bunker_pb := stage._resolve_enemy_shot_los(bunker_pb, from_bunker_pb, stage.player.global_position + Vector3(0.0, 1.32, 0.0), "player", "mg")
	var hp_before_bunker := stage.player.hp
	for _k in 15:
		stage._on_enemy_hitscan(bunker_e1, from_bunker_e1, stage.player.global_position + Vector3(0.0, 1.32, 0.0), 18.0, "player", "mg", stage.player, "SA")
		stage._on_structure_fired(bunker_pb, from_bunker_pb, stage.player.global_position + Vector3(0.0, 1.32, 0.0), 18.0, "player", "mg", stage.player, "SA")
	bunker_pb.queue_free()
	check(
		bool(los_bunker_e1.blocked) and bool(los_bunker_pb.blocked) and is_equal_approx(stage.player.hp, hp_before_bunker),
		"隔着场景实心碉堡掩体（EastSovietBunkerCol）时敌军与敌方机枪碉堡直算弹道均被挡下且主角 0 掉血",
		[los_bunker_e1, los_bunker_pb, hp_before_bunker, stage.player.hp]
	)

	# 4c. 内圈半高沙袋（InnerSandbag_0 位于 z=-4.8, 高 1.05m）：主角卧倒被完全遮挡、站立可越过沙袋交火
	var sb_e1 := stage.spawn_enemy("E1", Vector3(0.0, 0.0, -9.0))
	var from_sb_e1 := sb_e1.global_position + Vector3(0.0, 1.35, 0.0)
	stage.player.global_position = Vector3(0.0, 0.0, -3.4)
	stage.player.is_prone = true
	stage.player.roll_timer = 0.0
	stage.player.hp = stage.player.max_hp
	stage.player.shield_hp = 0.0
	await get_tree().physics_frame
	var los_prone := stage._resolve_enemy_shot_los(sb_e1, from_sb_e1, stage.player.global_position + Vector3(0.0, 0.52, 0.0), "player", "mg")
	var hp_before_prone := stage.player.hp
	for _k in 15:
		stage._on_enemy_hitscan(sb_e1, from_sb_e1, stage.player.global_position + Vector3(0.0, 0.52, 0.0), 18.0, "player", "mg", stage.player, "SA")
	var hp_after_prone := stage.player.hp
	stage.player.is_prone = false
	var los_stand := stage._resolve_enemy_shot_los(sb_e1, from_sb_e1, stage.player.global_position + Vector3(0.0, 1.32, 0.0), "player", "mg")
	for _k in 15:
		stage._on_enemy_hitscan(sb_e1, from_sb_e1, stage.player.global_position + Vector3(0.0, 1.32, 0.0), 18.0, "player", "mg", stage.player, "SA")
	check(
		bool(los_prone.blocked) and is_equal_approx(hp_after_prone, hp_before_prone)
		and not bool(los_stand.blocked) and stage.player.hp < hp_after_prone,
		"内圈沙袋防线卧倒时挡住敌方直算火力（0 掉血），起身站立后可越过沙袋交火受击",
		[los_prone, los_stand, hp_before_prone, hp_after_prone, stage.player.hp]
	)

	# 4d. 敌军从开阔地射击电台（target_kind='radio'）时，射线命中 RadioBase 自身碰撞体不误挡
	var radio_pos: Vector3 = stage.arena.get("radio_pos", Vector3(0.0, 0.0, 2.6))
	var radio_e1 := stage.spawn_enemy("E1", radio_pos + Vector3(0.0, 0.0, -4.2))
	var from_radio_e1 := radio_e1.global_position + Vector3(0.0, 1.35, 0.0)
	var radio_hp0 := stage.radio_hp
	var los_radio := stage._resolve_enemy_shot_los(radio_e1, from_radio_e1, radio_pos + Vector3(0.0, 1.0, 0.0), "radio", "mg")
	stage._on_enemy_hitscan(radio_e1, from_radio_e1, radio_pos + Vector3(0.0, 1.0, 0.0), 30.0, "radio", "mg", null, "SA")
	check(
		not bool(los_radio.blocked) and stage.radio_hp < radio_hp0,
		"敌军开阔地攻击野战电台不被 RadioBase 自身碰撞体误挡，电台正常受击掉血",
		[los_radio, radio_hp0, stage.radio_hp]
	)

	# 5. 验证全部 FPS 武器特效严格对齐原版 RA2/YR（GUNFIRE/MGUN/PIFF/PIFFPIFF/SMKPUFF/HTRKPUFF/EBolt/TSTIMPCT/Comet/IRONFX/RadBeam/120MM/DRAGON）
	var pool := ChroniclesFxPool.new()
	add_child(pool)

	# 5a. 防空对空（FlakProj）：原版 GUNFIRE + SMKPUFF 浓黑空爆，无科幻激光条、无方块弹丸
	pool.spawn_weapon_fx("flak", Vector3(0, 2, 0), Vector3(0, 8, -14), true, false)
	check(
		int(pool.ra2_anim_counts.get("GUNFIRE", 0)) >= 1
		and int(pool.ra2_anim_counts.get("SMKPUFF", 0)) >= 1
		and pool._tracers.is_empty() and pool._bolts.is_empty(),
		"防空对空（flak）对齐原版 GUNFIRE + SMKPUFF 浓黑空爆，无激光长条/方块弹",
		[pool.ra2_anim_counts, pool._tracers.size(), pool._bolts.size()]
	)

	# 5b. 防空对地（FlakTProj）：原版 GUNFIRE + 120MM 抛物线小炮弹，落地炸开原版 HTRKPUFF
	pool.clear_all()
	pool.ra2_anim_counts.clear()
	pool.spawn_weapon_fx("flak_ground", Vector3(0, 1.5, 0), Vector3(0, 0.5, -10), true, false)
	var fg_has_120 := int(pool.ra2_anim_counts.get("120MM", 0)) >= 1 and int(pool.ra2_anim_counts.get("GUNFIRE", 0)) >= 1
	for _k in 25:
		pool.step_fx(0.05, Vector3(0, 0, 50), Vector3(0, 0, 50), false)
	check(
		fg_has_120 and int(pool.ra2_anim_counts.get("HTRKPUFF", 0)) >= 1,
		"防空兵/防空车对地（flak_ground）对齐原版 GUNFIRE + 120MM 弧线弹 + HTRKPUFF 灰黑爆烟",
		[fg_has_120, pool.ra2_anim_counts]
	)

	# 5c. 磁暴电弧（EBolt）：3 股 × 8 段 15Hz 抖动电弧 + TSTIMPCT
	pool.clear_all()
	pool.ra2_anim_counts.clear()
	pool.spawn_weapon_fx("tesla", Vector3(0, 2.5, 0), Vector3(0, 1.2, -14), true, false)
	var eb_ok := pool._electric_bolts.size() == 1 and (pool._electric_bolts[0].strands as Array).size() == 3
	pool.step_fx(0.08, Vector3(0, 0, 50), Vector3(0, 0, 50), false)
	check(
		eb_ok and int(pool.ra2_anim_counts.get("TSTIMPCT", 0)) >= 1,
		"磁暴武器（tesla）对齐原版 3 股 15Hz 动态 EBolt 电弧 + TSTIMPCT 电击命中",
		[eb_ok, pool.ra2_anim_counts]
	)

	# 5d. 幻影坦克（MirageGun）：原版 VTMUZZLE + IRONFX 赤红热爆，无激光长条
	pool.clear_all()
	pool.ra2_anim_counts.clear()
	pool.spawn_weapon_fx("mirage", Vector3(0, 1.6, 0), Vector3(0, 1.0, -15), false, false)
	check(
		int(pool.ra2_anim_counts.get("VTMUZZLE", 0)) >= 1
		and int(pool.ra2_anim_counts.get("IRONFX", 0)) >= 1
		and pool._tracers.is_empty(),
		"幻影坦克（mirage）对齐原版 VTMUZZLE + IRONFX 赤红热爆，无违和激光线",
		[pool.ra2_anim_counts, pool._tracers.size()]
	)

	# 5e. 光棱坦克（Comet + CometFragment 折射）与光谱塔（PrismShot）
	pool.clear_all()
	pool.ra2_anim_counts.clear()
	pool.spawn_weapon_fx("prism", Vector3(0, 1.8, 0), Vector3(0, 1.0, -16), false, false)
	var prism_tracers := pool._tracers.size()
	var prism_ok := prism_tracers >= 10 and int(pool.ra2_anim_counts.get("RING1", 0)) >= 1 and int(pool.ra2_anim_counts.get("EXPLOSML", 0)) >= 2
	pool.clear_all()
	pool.ra2_anim_counts.clear()
	pool.spawn_weapon_fx("prism_tower", Vector3(0, 4.8, 0), Vector3(0, 1.0, -18), false, false)
	var ptower_ok := pool._tracers.size() == 2 and int(pool.ra2_anim_counts.get("RING1", 0)) >= 1 and int(pool.ra2_anim_counts.get("EXPLOSML", 0)) >= 1
	check(
		prism_ok and ptower_ok,
		"光棱坦克（白芯+房色外晕+4道CometFragment折射）与光谱塔（PrismShot双层光束）对齐原版",
		[prism_tracers, prism_ok, ptower_ok, pool.ra2_anim_counts]
	)

	# 5f. 超时空军团兵（NeutronRifle）：原版 RadBeam 脉冲波环串 + CHRONOTG
	pool.clear_all()
	pool.ra2_anim_counts.clear()
	pool.spawn_weapon_fx("chrono", Vector3(0, 1.4, 0), Vector3(0, 1.0, -14), false, false)
	check(
		pool._rad_beams.size() == 1 and int(pool.ra2_anim_counts.get("CHRONOTG", 0)) >= 1,
		"超时空军团兵（chrono）对齐原版 RadBeam 脉冲波环串 + CHRONOTG",
		[pool._rad_beams.size(), pool.ra2_anim_counts]
	)

	# 5g. 实弹武器全系（bullet / mg_turret / laser_air 20mm / seal_smg MP5 / sniper AWP）：原版 MGUN + PIFF/PIFFPIFF，无粗激光条
	pool.clear_all()
	pool.ra2_anim_counts.clear()
	pool.spawn_weapon_fx("bullet", Vector3(0, 1.2, 0), Vector3(0, 1.2, -12), true, false)
	pool.spawn_weapon_fx("mg_turret", Vector3(0, 1.6, 0), Vector3(0, 1.2, -12), true, false)
	pool.spawn_weapon_fx("laser_air", Vector3(0, 5.4, 0), Vector3(0, 1.2, -12), false, false)
	pool.spawn_weapon_fx("seal_smg", Vector3(0, 1.2, 0), Vector3(0, 1.2, -12), false, false)
	var live_tracers_no_sniper := pool._tracers.size()
	pool.spawn_weapon_fx("sniper", Vector3(0, 1.2, 0), Vector3(0, 1.2, -20), false, false)
	var has_mgun := false
	for k in pool.ra2_anim_counts.keys():
		if str(k).begins_with("MGUN-"):
			has_mgun = true
			break
	check(
		live_tracers_no_sniper == 0 and has_mgun
		and int(pool.ra2_anim_counts.get("PIFFPIFF", 0)) >= 3
		and int(pool.ra2_anim_counts.get("PIFF", 0)) >= 2
		and pool._tracers.size() == 1,
		"全系实弹（步枪/机枪塔/20mm飞行兵/MP5海豹/AWP狙击）对齐原版 MGUN + PIFF/PIFFPIFF，彻底告别红/蓝/紫粗激光",
		[live_tracers_no_sniper, has_mgun, pool._tracers.size(), pool.ra2_anim_counts]
	)

	# 5h. 坦克炮弹（120MM + AP S_CLSN）与导弹（DRAGON 32向 + 淡蓝白拉丝尾迹 + HE EXPLOMED/EXPLOSML）
	pool.clear_all()
	pool.ra2_anim_counts.clear()
	pool.fx_spawn_counts.clear()
	pool.spawn_tank_shell(Vector3(0, 1.8, 0), Vector3(0, -0.35, -1).normalized(), 80.0, true, "AP")
	pool.spawn_enemy_rocket(Vector3(0, 1.6, -5), Vector3(0, -0.25, -1).normalized(), 25.0, "HE")
	var proj_sprites_ok := int(pool.ra2_anim_counts.get("120MM", 0)) >= 1 and int(pool.ra2_anim_counts.get("DRAGON", 0)) >= 1
	var dragon_trail_seen := false
	for _k in 60:
		pool.step_fx(0.05, Vector3(0, 0, 50), Vector3(0, 0, 50), false)
		if pool._tracers.size() >= 1:
			dragon_trail_seen = true
	check(
		proj_sprites_ok and dragon_trail_seen
		and int(pool.fx_spawn_counts.get("explosion_ap_shell", 0)) >= 1
		and int(pool.fx_spawn_counts.get("explosion_he_missile", 0)) >= 1,
		"坦克炮弹（120MM+AP穿甲爆）与导弹（DRAGON 32向+淡蓝白拉丝尾迹+HE爆）对齐原版",
		[proj_sprites_ok, dragon_trail_seen, pool.fx_spawn_counts, pool.ra2_anim_counts]
	)

	pool.queue_free()
	stage.queue_free()
	await get_tree().process_frame
	print("=== FPS RA3 防御建筑炮塔拆件与攻击回归完成：%d / %d 通过（失败 %d） ===" % [checks - failed, checks, failed])
	get_tree().quit(0 if failed == 0 else 1)
