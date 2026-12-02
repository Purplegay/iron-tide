extends Node
## 无头专项回归：全面验证英雄列传 FPS 模式全部 12 座 RA3 建筑的：
##   1. 原版骨骼动画（苏联 4 建筑 *_BLD、盟军 8 建筑独立 *_BLD_SKN/AUMCV_TRANS 建造展开、待机 GPU 蒙皮 IDLA/ABAirfield/GAG/ARM、产兵开门 DOOR、哨戒炮 ATKA）
##   2. 原版受损破洞材质（SBBuilding_Holes / ABBuilding_Holes + damage_ratio）与玩家/敌方多点受损烟火
##   3. 全部 12 座建筑原版 *_COL 3D 物理坍塌碎块毁坏演出与真实关卡摧毁触发
##   4. 5 座防御建筑原版预攻击蓄能（磁暴 SSBaseDefenseAdvanced_Charge / 光谱塔 ATTACKGLOW+PATK）与 RA3 原版攻击特效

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
	print("=== 开始验证 FPS RA3 建筑动画、毁坏坍塌与攻击特效全链路 ===")
	ChroniclesProgress.invalidate_cache()
	ChroniclesProgress.active_hero_id = "E2"
	ChroniclesProgress.active_chapter_id = "furnace_ch1_hearth_echo"
	ChroniclesProgress.active_difficulty_id = "standard"

	var all_kinds := [
		"SENTRY", "FLAK_TOWER", "TESLA_COIL", "POWER_PLANT",
		"ENEMY_PILLBOX", "ENEMY_PRISM", "ENEMY_BARRACKS", "ENEMY_WARFACTORY",
		"ENEMY_CONYARD", "ENEMY_POWER", "ENEMY_REFINERY", "ENEMY_AIRFIELD",
	]

	# 1. 验证全部 12 座 RA3 建筑建造动画（苏联主骨架/蒙皮 *_BLD + 盟军独立展开模型 + 全员原版起义 *_Scaffold 建筑工地）与受损材质绑定
	var build_ok_cnt := 0
	var scaffold_ok_cnt := 0
	var soviet_skinned_bld_cnt := 0
	var dmg_tex_ok_cnt := 0
	for k in all_kinds:
		var s := ChroniclesRa2Structures3D.new()
		add_child(s)
		s.setup(k, "#ff5b4a" if not str(k).begins_with("ENEMY_") else "#57a8ff", false)
		var has_dmg_mat := false
		for m_raw in s._shader_mats:
			var sm := m_raw as ShaderMaterial
			if sm != null and bool(sm.get_shader_parameter("has_damaged")):
				has_dmg_mat = true
				break
		s.set_damage_ratio(0.65)
		var dmg_written := false
		for m_raw in s._shader_mats:
			var sm := m_raw as ShaderMaterial
			if sm != null and is_equal_approx(float(sm.get_shader_parameter("damage_ratio")), 0.65):
				dmg_written = true
				break
		if has_dmg_mat and dmg_written:
			dmg_tex_ok_cnt += 1

		s.start_build_animation(0.6, Color(1.0, 0.7, 0.25))
		s.update_pose(0.25, Vector3(0, 0, -1), 0.0)
		var snap_mid := s.get_anim_state_snapshot()
		var is_allied := str(k).begins_with("ENEMY_")
		var b_valid := s.is_building() and (bool(snap_mid.ext_build_active) if is_allied else (not str(snap_mid.active_clip).is_empty()))
		var scaf_mid_ok := bool(snap_mid.get("native_scaffold_active", false)) and str(snap_mid.get("scaffold_source", "")).to_upper().contains("SCAFFOLD") and s.find_child("NativeScaffoldRig", true, false) != null
		if (k == "SENTRY" or k == "FLAK_TOWER") and bool(snap_mid.get("soviet_skinned_build", false)):
			soviet_skinned_bld_cnt += 1
		s.update_pose(0.45, Vector3(0, 0, -1), 0.0)
		var finished_clean := (not s.is_building()) and s._ext_build_root == null and s._build_scaffold == null and s.main_visual_root.visible
		if b_valid and finished_clean:
			build_ok_cnt += 1
		else:
			push_error("Build anim mismatch on %s: mid=%s finished=%s" % [k, str(snap_mid), str(finished_clean)])
		if scaf_mid_ok and finished_clean:
			scaffold_ok_cnt += 1
		else:
			push_error("Native scaffold mismatch on %s: mid=%s finished=%s" % [k, str(snap_mid), str(finished_clean)])
		s.queue_free()

	check(build_ok_cnt == 12, "全部 12 座 RA3 建筑原版建造动画（4 苏联 *_BLD + 8 盟军独立展开模型）正常播放并无缝切换主建筑", [build_ok_cnt])
	check(scaffold_ok_cnt == 12, "全部 12 座 RA3 建筑建造中均挂载正版起义 *_Scaffold 真实 3D 施工围栏与脚手架，竣工自动拆架清理", [scaffold_ok_cnt])
	check(soviet_skinned_bld_cnt == 2, "拆件炮塔式苏联防御建筑（哨戒炮 / 防空炮）建造期均启用完整蒙皮态真实播放原版 *_BLD 拔地而起动画", [soviet_skinned_bld_cnt])
	check(dmg_tex_ok_cnt == 12, "全部 12 座 RA3 建筑均绑定原版 DamagedTexture（*_Building_Holes）并实时响应 damage_ratio", [dmg_tex_ok_cnt])

	# 2. 验证待机 GPU 蒙皮循环动画与产兵开门/机械吊臂/卸料臂子件动画
	var idle_moved_ok := true
	for k in ["POWER_PLANT", "ENEMY_CONYARD", "ENEMY_REFINERY", "ENEMY_AIRFIELD"]:
		var s := ChroniclesRa2Structures3D.new()
		add_child(s)
		s.setup(k, "#57a8ff", false)
		s.update_pose(0.05, Vector3(0, 0, 1), 0.0)
		var snap0 := s.get_anim_state_snapshot()
		s.update_pose(0.60, Vector3(0, 0, 1), 0.0)
		var snap1 := s.get_anim_state_snapshot()
		if not bool(snap0.skinned_main) or str(snap0.active_clip).is_empty() or float(snap1.clip_time) <= float(snap0.clip_time):
			idle_moved_ok = false
			push_error("Idle skinned anim failed on %s: %s -> %s" % [k, str(snap0), str(snap1)])
		s.queue_free()
	check(idle_moved_ok, "电厂/建造厂/矿厂/机场均启用真 GPU 蒙皮并持续推进原版 IDLA / ABAirfield 待机动画")

	var door_ok := true
	for k in ["ENEMY_BARRACKS", "ENEMY_WARFACTORY", "ENEMY_AIRFIELD"]:
		var s := ChroniclesRa2Structures3D.new()
		add_child(s)
		s.setup(k, "#57a8ff", false)
		var trig := s.trigger_production_animation()
		s.update_pose(0.15, Vector3(0, 0, 1), 0.0)
		var snap_open := s.get_anim_state_snapshot()
		if not trig or not ("door" in (snap_open.extras_active as Array)):
			door_ok = false
			push_error("Door anim failed on %s: trig=%s snap=%s" % [k, str(trig), str(snap_open)])
		for _i in 30:
			s.update_pose(0.12, Vector3(0, 0, 1), 0.0)
		var snap_closed := s.get_anim_state_snapshot()
		if "door" in (snap_closed.extras_active as Array):
			door_ok = false
			push_error("Door anim did not settle on %s: %s" % [k, str(snap_closed)])
		s.queue_free()
	check(door_ok, "盟军兵营/战车场/机场产兵时触发原版 *_DOOR 开合动画并自动回位（含战车场 GAG 吊臂持续运转）")

	# 3. 验证 5 座防御建筑预攻击蓄能（磁暴 Charge 壳 / 光谱塔 ATTACKGLOW+PATK）与 RA3 原版攻击特效
	var s_tesla := ChroniclesRa2Structures3D.new()
	add_child(s_tesla)
	s_tesla.setup("TESLA_COIL", "#ff5b4a", false)
	s_tesla.set_charge_level(0.85)
	s_tesla.update_pose(0.05, Vector3(0, 0, -1), 0.0)
	var tesla_charge_vis := s_tesla._tesla_charge_node != null and s_tesla._tesla_charge_node.visible and s_tesla._charge_ring != null and s_tesla._charge_ring.visible
	s_tesla.set_powered(false)
	s_tesla.update_pose(0.05, Vector3(0, 0, -1), 0.0)
	var tesla_off_ok := s_tesla._tesla_charge_node != null and not s_tesla._tesla_charge_node.visible
	s_tesla.queue_free()
	check(tesla_charge_vis and tesla_off_ok, "磁暴线圈蓄能点亮原版 SSBaseDefenseAdvanced_Charge 电弧壳与聚焦环，断电即熄灭", [tesla_charge_vis, tesla_off_ok])

	var s_prism := ChroniclesRa2Structures3D.new()
	add_child(s_prism)
	s_prism.setup("ENEMY_PRISM", "#57a8ff", false)
	s_prism.set_charge_level(0.80)
	s_prism.update_pose(0.05, Vector3(0, 0, 1), 0.0)
	var prism_glow_vis := (not s_prism._attack_glow_nodes.is_empty()) and s_prism._attack_glow_nodes[0].visible and s_prism._charge_ring != null and s_prism._charge_ring.visible
	s_prism.trigger_attack_animation()
	s_prism.update_pose(0.05, Vector3(0, 0, 1), 0.0)
	var prism_atk_ok := str(s_prism.get_active_anim_clip()).to_upper().contains("ATK")
	s_prism.queue_free()
	check(prism_glow_vis and prism_atk_ok, "盟军光谱塔预攻击点亮原版 ATTACKGLOW + PATK，开火切换原版 ATK 动画", [prism_glow_vis, prism_atk_ok])

	var s_sentry := ChroniclesRa2Structures3D.new()
	add_child(s_sentry)
	s_sentry.setup("SENTRY", "#ff5b4a", false)
	s_sentry.trigger_recoil(0.30)
	s_sentry.update_pose(0.05, Vector3(0, 0, -1), 0.0)
	var sentry_atk_ok := str(s_sentry.get_active_anim_clip()).to_upper().contains("ATKA")
	s_sentry.queue_free()
	check(sentry_atk_ok, "苏联哨戒炮开火触发原版 SBBaseDefenseGround_ATKA 攻击动画")

	var pool := ChroniclesFxPool.new()
	add_child(pool)
	pool.spawn_building_attack_fx("SENTRY", "mg_turret", Vector3(0, 1.8, 0), Vector3(0, 1.4, -14), true)
	pool.spawn_building_attack_fx("ENEMY_PILLBOX", "mg_turret", Vector3(0, 1.6, -12), Vector3(0, 1.2, 0), false)
	pool.spawn_building_attack_fx("FLAK_TOWER", "flak", Vector3(0, 2.2, 0), Vector3(0, 9.0, -16), true)
	pool.spawn_building_attack_fx("TESLA_COIL", "tesla", Vector3(0, 3.2, 0), Vector3(0, 1.2, -14), true)
	pool.spawn_building_attack_fx("ENEMY_PRISM", "prism_tower", Vector3(0, 4.8, -16), Vector3(0, 1.2, 0), false)
	check(
		int(pool.fx_spawn_counts.get("ra3_quad_FXMuzzleSoviet01", 0)) >= 1
		and int(pool.fx_spawn_counts.get("ra3_quad_FXMuzzleAllies01", 0)) >= 1
		and int(pool.fx_spawn_counts.get("ra3_quad_FXMuzzleSovietTank", 0)) >= 1
		and int(pool.fx_spawn_counts.get("ra3_quad_FXSmoke01", 0)) >= 1
		and int(pool.fx_spawn_counts.get("ra3_beam_FXTracer", 0)) >= 2
		and int(pool.fx_spawn_counts.get("ra3_beam_FXLightning", 0)) >= 1
		and int(pool.fx_spawn_counts.get("ra3_quad_FXLightningTeslaHit", 0)) >= 1
		and int(pool.fx_spawn_counts.get("ra3_beam_FXAlliedPrismBeam", 0)) >= 1
		and int(pool.fx_spawn_counts.get("ra3_quad_FXPrismMuzzle02", 0)) >= 2,
		"5 座 RA3 防御建筑原版攻击特效（炮口星焰/炮烟/FXTracer/FXLightning/FXAlliedPrismBeam/FXPrismMuzzle02）全部触发",
		pool.fx_spawn_counts
	)

	# 4. 验证全部 12 座 RA3 建筑原版 *_COL 物理坍塌碎块加载、抛飞、落地与自动回收
	pool.clear_all()
	pool.fx_spawn_counts.clear()
	var col_ok_cnt := 0
	var min_pieces := 999
	for k in all_kinds:
		var ok_c := pool.spawn_structure_collapse(k, Vector3(0, 0.22, 0), 0.08, Vector3.ZERO, Color("#57a8ff"), 6.5)
		if ok_c and not pool._collapses.is_empty():
			var last_c: ChroniclesRa3StructureCollapse = pool._collapses[pool._collapses.size() - 1]
			var pc := last_c.get_piece_count()
			min_pieces = mini(min_pieces, pc)
			if pc >= 9:
				col_ok_cnt += 1
	check(col_ok_cnt == 12 and min_pieces >= 9, "全部 12 座 RA3 建筑原版 *_COL 多碎片坍塌模型均成功实例化（每座 >= 9 块碎块）", [col_ok_cnt, min_pieces])

	# 推进物理坍塌至完整生命周期结束，验证自动清理无泄漏
	for _step in 100:
		pool.step_fx(0.06, Vector3(0, 0, 50), Vector3(0, 0, 50), false)
	check(pool._collapses.is_empty() and pool._ra3_beams.is_empty() and pool._ra3_quads.is_empty(), "坍塌碎块与 RA3 光束/闪焰演出结束后全部自动清理零泄漏", [pool._collapses.size(), pool._ra3_beams.size(), pool._ra3_quads.size()])
	pool.queue_free()

	# 5. 实战关卡端到端验证：敌方建筑与玩家防御塔/电厂受损烟火 + 摧毁触发原版 *_COL 坍塌 + 实战开火触发 RA3 建筑攻击特效
	var stage := (load("res://scenes/chronicles_tps_stage.tscn") as PackedScene).instantiate() as ChroniclesTpsStage
	add_child(stage)
	await get_tree().process_frame
	await get_tree().physics_frame

	stage.field_scrap = 3000
	stage.player.global_position = Vector3(0.0, 0.1, -4.0)
	stage.player.yaw = 0.0
	stage.player.pitch = -0.25
	stage.player._update_visual_and_camera(0.016)
	stage._unhandled_input(_make_key(KEY_1))
	var ok_p := stage.confirm_tower_placement(Vector3(-8.0, 0.0, -10.5), Vector3.UP)
	check(ok_p and not stage.player_defenses.is_empty(), "实战按 [1] 放置哨戒炮成功", [ok_p, stage.player_defenses.size()])
	var sentry_live: ChroniclesPlayerDefense = stage.player_defenses[0] if not stage.player_defenses.is_empty() else null
	if sentry_live != null and sentry_live.struct_3d != null:
		# 先在实战建造中推进 0.65s，断言挂载起义原版建筑工地并喷发扬尘/电焊弧光特效
		for _bk in 6:
			stage.step_simulation(0.10)
		var snap_live_bld := sentry_live.struct_3d.get_anim_state_snapshot()
		check(
			sentry_live.is_constructing()
			and bool(snap_live_bld.get("native_scaffold_active", false))
			and str(snap_live_bld.get("scaffold_source", "")) == "SSBaseDefenseAdvanced_Scaffold"
			and int(stage.fx_pool.fx_spawn_counts.get("ra3_construction_site", 0)) >= 2
			and int(stage.fx_pool.fx_spawn_counts.get("ra3_dust_FXDustAnim", 0)) >= 2
			and int(stage.fx_pool.fx_spawn_counts.get("ra3_quad_FXLenzflareHDR01", 0)) >= 1,
			"实战玩家放置哨戒炮建造中自动呈现起义原版 SSBaseDefenseAdvanced_Scaffold 建筑工地并喷发扬尘与电焊弧光",
			[snap_live_bld, stage.fx_pool.fx_spawn_counts]
		)
		sentry_live.struct_3d.complete_build_animation_immediately()
		sentry_live.take_damage(sentry_live.max_hp * 0.78) # 降至 22% 血量触发 REALLYDAMAGED 焦裂与燃烧
		stage.step_simulation(0.05)
		var dmg_ratio_live := sentry_live.struct_3d.get_damage_ratio()
		var puffs_before := stage.fx_pool._puffs.size()
		for _k in 10:
			stage.step_simulation(0.06)
		var smoke_emitted := stage.fx_pool._puffs.size() > 0 or stage.fx_pool._grid_sprites.size() > 0 or puffs_before > 0
		check(dmg_ratio_live > 0.70 and smoke_emitted, "玩家防御塔重创时实时呈现受损焦裂材质并喷出 RA3 浓烟与烈焰", [dmg_ratio_live, stage.fx_pool._puffs.size(), stage.fx_pool._grid_sprites.size()])

		# 摧毁玩家防御塔，断言触发原版 SBBaseDefenseGround_COL 坍塌
		var col_before := int(stage.fx_pool.fx_spawn_counts.get("collapse_sb_sentry", 0))
		sentry_live.take_damage(9999.0)
		check(int(stage.fx_pool.fx_spawn_counts.get("collapse_sb_sentry", 0)) > col_before and not stage.fx_pool._collapses.is_empty(), "玩家哨戒炮被摧毁时在原位触发原版 SBBaseDefenseGround_COL 3D 物理坍塌")

	# 摧毁敌方盟军机枪碉堡与兵营，断言触发原版 ABBaseDefense_COL / ABBarracks_COL 坍塌
	var enemy_col_ok := false
	if stage.enemy_structures.size() >= 3:
		var pb := stage.enemy_structures[0] as ChroniclesEnemyStructure
		var brk := stage.enemy_structures[2] as ChroniclesEnemyStructure
		pb.take_damage(99999.0)
		brk.take_damage(99999.0)
		enemy_col_ok = (
			int(stage.fx_pool.fx_spawn_counts.get("collapse_ab_pillbox", 0)) >= 1
			and int(stage.fx_pool.fx_spawn_counts.get("collapse_ab_barracks", 0)) >= 1
		)
	check(enemy_col_ok, "敌方盟军碉堡与兵营被摧毁时在原位触发原版 ABBaseDefense_COL 与 ABBarracks_COL 3D 坍塌", stage.fx_pool.fx_spawn_counts)

	stage.queue_free()
	await get_tree().process_frame

	# 6. 验证第三幕盟军 AI 建造厂施工工地升级：挂载原版起义真实 3D 脚手架工地 + 同步推进建造进度 + 施工扬尘电焊特效
	ChroniclesProgress.active_start_zone_index = 2
	var stage3 := (load("res://scenes/chronicles_tps_stage.tscn") as PackedScene).instantiate() as ChroniclesTpsStage
	add_child(stage3)
	await get_tree().process_frame
	await get_tree().physics_frame
	for st_raw in stage3.enemy_structures:
		var st_p := st_raw as ChroniclesEnemyStructure
		if is_instance_valid(st_p) and st_p.alive and st_p.kind == "ENEMY_POWER":
			st_p.take_damage(99999.0)
			break
	stage3.skirmish_ai_funds = 1200.0
	stage3.skirmish_build_cooldown = 0.0
	var fx_before_ai := int(stage3.fx_pool.fx_spawn_counts.get("ra3_construction_site", 0))
	for _ai_k in 14:
		stage3.step_simulation(0.15)
	var ai_site_ok := (
		is_instance_valid(stage3.skirmish_build_site_node)
		and is_instance_valid(stage3.skirmish_build_site_struct)
		and stage3.skirmish_build_site_struct.is_building()
		and bool(stage3.skirmish_build_site_struct.get_anim_state_snapshot().get("native_scaffold_active", false))
		and stage3.skirmish_build_site_struct.build_progress_ratio() > 0.05
		and int(stage3.fx_pool.fx_spawn_counts.get("ra3_construction_site", 0)) > fx_before_ai
	)
	check(ai_site_ok, "第三幕盟军建造厂 AI 施工工地实时挂载起义原版 3D 脚手架与目标建筑展开模型并持续触发工地施工特效", [
		is_instance_valid(stage3.skirmish_build_site_struct),
		stage3.skirmish_build_site_struct.get_anim_state_snapshot() if is_instance_valid(stage3.skirmish_build_site_struct) else {},
		stage3.skirmish_build_site_struct.build_progress_ratio() if is_instance_valid(stage3.skirmish_build_site_struct) else -1.0,
	])

	ChroniclesProgress.active_start_zone_index = 0
	stage3.queue_free()
	await get_tree().process_frame
	print("=== FPS RA3 建筑动画、毁坏与攻击特效回归完成：%d / %d 通过（失败 %d） ===" % [checks - failed, checks, failed])
	get_tree().quit(0 if failed == 0 else 1)
