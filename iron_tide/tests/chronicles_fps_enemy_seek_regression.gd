extends Node
## 无头专项回归：英雄列传 FPS 隐匿标敌 + 攻击我方直接标出 + 久未见敌自动被动寻敌追踪（无主动扫描按键）

var checks := 0
var failed := 0

func check(ok: bool, label: String, detail = "") -> void:
	checks += 1
	if not ok:
		failed += 1
		push_error("[FAIL] %s %s" % [label, str(detail)])
	else:
		print("[PASS] " + label)

func _ready() -> void:
	if not OS.get_user_data_dir().contains("CodexIronTideValidation"):
		push_error("必须使用隔离存档目录运行测试")
		get_tree().quit(2)
		return
	run.call_deferred()

func _clear_all_enemies(stage: ChroniclesTpsStage) -> void:
	for e_raw in stage.enemies:
		if is_instance_valid(e_raw):
			(e_raw as Node).queue_free()
	stage.enemies.clear()
	stage.boss_enemy = null
	stage._attack_revealed_timers.clear()

func _make_key(kc: Key, pressed: bool = true) -> InputEventKey:
	var ev := InputEventKey.new()
	ev.keycode = kc
	ev.pressed = pressed
	ev.echo = false
	return ev

func run() -> void:
	print("=== 开始验证英雄列传 FPS 被动寻敌与交火暴露系统 ===")
	ChroniclesProgress.invalidate_cache()
	ChroniclesProgress.active_hero_id = "E2"
	ChroniclesProgress.active_chapter_id = "furnace_ch1_hearth_echo"
	ChroniclesProgress.active_difficulty_id = "standard"

	var stage := (load("res://scenes/chronicles_tps_stage.tscn") as PackedScene).instantiate() as ChroniclesTpsStage
	add_child(stage)
	await get_tree().process_frame
	await get_tree().physics_frame

	# 1. HUD 节点与基础状态检查（无主动 trigger_enemy_scan 方法）
	check(
		stage.hud.find_child("EnemySeekCard", true, false) != null
		and stage.find_child("GroundNavTrail", true, false) != null
		and not stage.has_method("trigger_enemy_scan"),
		"HUD 已挂载右上被动寻敌卡 EnemySeekCard 与 3D 地面指引池，且已彻底移除主动扫描入口 trigger_enemy_scan"
	)

	# 2. 开战后场上存在敌军但未触发被动寻敌、未攻击我方：绝不直接标出
	stage.start_radio_defense()
	stage.phase = "wave_active"
	stage.current_wave_index = 0
	stage.pending_reinforce_batches.clear()
	for st_raw in stage.enemy_structures:
		var st := st_raw as ChroniclesEnemyStructure
		if is_instance_valid(st):
			st.active = false
	_clear_all_enemies(stage)

	stage.player.global_position = Vector3(0.0, stage.ground_height_at(0.0, 4.0), 4.0)
	stage.player.yaw = 0.0  # 朝向 -Z
	for a_raw in stage.allies:
		if is_instance_valid(a_raw):
			(a_raw as ChroniclesAllySoldier).fire_cooldown = 999.0
	var e_front := stage.spawn_enemy("E1", Vector3(0.0, 0.0, -14.0))
	var e_back := stage.spawn_enemy("GGI", Vector3(2.0, 0.0, 28.0))
	var e_idle := stage.spawn_enemy("E1", Vector3(-16.0, 0.0, 22.0))
	for e_raw in [e_front, e_back, e_idle]:
		(e_raw as ChroniclesEnemyActor).fire_cooldown = 999.0
	await get_tree().process_frame
	stage.step_simulation(0.05)

	var r_enemies_hidden: Array = stage.hud.radar_data.get("enemies", [])
	var r_structs_hidden: Array = stage.hud.radar_data.get("structures", [])
	check(
		not stage.passive_enemy_seek_active
		and r_enemies_hidden.is_empty()
		and r_structs_hidden.is_empty()
		and stage.hud.enemy_offscreen_markers_drawn == 0
		and stage.hud.enemy_scan_brackets_drawn == 0
		and stage.hud.enemy_attack_dots_drawn == 0
		and stage.nav_mode == ""
		and not stage.nav_target_is_enemy
		and stage.nav_active_chevrons == 0
		and str(stage.hud._enemy_seek.get("nearest_name", "")) == "",
		"未触发被动寻敌且未攻击我方的敌人不会直接标出（雷达/边缘方向标/追踪框/地面指引/寻敌卡均隐匿）",
		[
			stage.passive_enemy_seek_active, r_enemies_hidden.size(), r_structs_hidden.size(),
			stage.hud.enemy_offscreen_markers_drawn, stage.hud.enemy_scan_brackets_drawn,
			stage.hud.enemy_attack_dots_drawn, stage.nav_mode, stage.hud._enemy_seek
		]
	)

	# 验证按 [T] 不触发寻敌，按 [Tab] 调起建造盘而非触发寻敌
	stage._unhandled_input(_make_key(KEY_T, true))
	stage.step_simulation(0.05)
	var t_no_scan := (not stage.passive_enemy_seek_active) and (stage.hud.radar_data.get("enemies", []) as Array).is_empty()
	stage._unhandled_input(_make_key(KEY_TAB, true))
	var tab_opened_build := stage.is_build_wheel_open() and (not stage.passive_enemy_seek_active)
	stage.close_build_wheel(false)
	check(
		t_no_scan and tab_opened_build,
		"按 [T] 不触发任何主动寻敌，按 [Tab] 改为调起建造盘且不触发寻敌",
		[t_no_scan, tab_opened_build]
	)

	# 3. 攻击我方的敌人立即直接标出（视野外方向标 + 视野内红点；未开火敌人保持隐匿）
	stage._on_enemy_hitscan(e_back, e_back.get_center_pos(), stage.player.global_position + Vector3(0.0, 1.0, 0.0), 4.0, "player", "bullet", null, "SA")
	stage._on_enemy_rocket(e_front, e_front.get_center_pos(), Vector3(0.0, 0.0, 1.0), 6.0, "AP")
	stage.step_simulation(0.05)

	var r_enemies_atk: Array = stage.hud.radar_data.get("enemies", [])
	check(
		stage.is_enemy_attack_revealed(stage.enemy_marker_id(e_back))
		and stage.is_enemy_attack_revealed(stage.enemy_marker_id(e_front))
		and not stage.is_enemy_attack_revealed(stage.enemy_marker_id(e_idle))
		and r_enemies_atk.size() == 2
		and stage.hud.enemy_offscreen_markers_drawn == 1
		and stage.hud.enemy_attack_dots_drawn == 1
		and stage.hud.enemy_scan_brackets_drawn == 0
		and bool(stage.hud._enemy_seek.get("nearest_attack_revealed", false)),
		"攻击我方的敌人立即直接标出（雷达红点=2、视野外方向标=1、视野内红点=1），未攻击的 e_idle 保持隐匿",
		[
			r_enemies_atk.size(), stage.hud.enemy_offscreen_markers_drawn,
			stage.hud.enemy_attack_dots_drawn, stage.hud._enemy_seek
		]
	)

	# 敌方攻击性建筑开火后同样直接标出
	var fired_struct: ChroniclesEnemyStructure = null
	for st_raw in stage.enemy_structures:
		var st := st_raw as ChroniclesEnemyStructure
		if is_instance_valid(st) and st.alive:
			st.active = true
			fired_struct = st
			break
	if fired_struct != null:
		stage._on_structure_fired(fired_struct, fired_struct.get_center_pos(), stage.player.global_position, 2.0, "player", "bullet", null, "SA")
		stage.step_simulation(0.05)
	var r_structs_atk: Array = stage.hud.radar_data.get("structures", [])
	check(
		fired_struct != null
		and stage.is_enemy_attack_revealed(stage.enemy_marker_id(fired_struct))
		and r_structs_atk.size() == 1,
		"攻击我方的敌方防御建筑同样立即在雷达与 HUD 直接标出",
		[r_structs_atk.size()]
	)
	if fired_struct != null:
		fired_struct.active = false

	# 停止攻击超过 ATTACK_REVEAL_DURATION (8.0s) 后自动恢复隐匿（视野内有 e_front 所以不触发被动寻敌）
	for _t in 85:
		for a_raw in stage.allies:
			if is_instance_valid(a_raw):
				(a_raw as ChroniclesAllySoldier).fire_cooldown = 999.0
		for e_raw in [e_front, e_back, e_idle]:
			(e_raw as ChroniclesEnemyActor).fire_cooldown = 999.0
		e_front.global_position = Vector3(4.5, stage.ground_height_at(4.5, -8.0), -8.0)
		stage.step_simulation(0.1)
	check(
		stage.get_attack_revealed_count() == 0
		and not stage.passive_enemy_seek_active
		and (stage.hud.radar_data.get("enemies", []) as Array).is_empty()
		and stage.hud.enemy_offscreen_markers_drawn == 0
		and stage.hud.enemy_attack_dots_drawn == 0,
		"敌人停止攻击超过 8s 后自动解除交火暴露并恢复隐匿",
		[stage.get_attack_revealed_count(), stage.passive_enemy_seek_active, (stage.hud.radar_data.get("enemies", []) as Array).size()]
	)

	# 4. 长时间没看到敌人（>=6.0s）：自动被动触发寻敌追踪（无需按键），雷达标出全部敌军 + 方向标 + 3D 地面流动箭带锁定最近目标
	stage._no_visible_enemy_timer = 0.0
	stage.passive_enemy_seek_active = false
	stage._passive_seek_subtitle_cd = 0.0
	for _s in 65:
		for a_raw in stage.allies:
			if is_instance_valid(a_raw):
				(a_raw as ChroniclesAllySoldier).fire_cooldown = 999.0
		e_front.global_position = stage.player.global_position + Vector3(0.0, 0.0, 14.0)
		e_back.global_position = stage.player.global_position + Vector3(2.0, 0.0, 24.0)
		e_idle.global_position = stage.player.global_position + Vector3(-8.0, 0.0, 20.0)
		for e_raw in [e_front, e_back, e_idle]:
			(e_raw as ChroniclesEnemyActor).fire_cooldown = 999.0
		stage.step_simulation(0.1)
	var passive_sub := stage.hud.lbl_subtitle.text if stage.hud.lbl_subtitle != null else ""
	var r_enemies_passive: Array = stage.hud.radar_data.get("enemies", [])
	check(
		stage.passive_enemy_seek_active
		and stage.passive_enemy_seek_count >= 1
		and stage.enemy_scan_pulse_age < 1.0
		and passive_sub.contains("被动寻敌")
		and r_enemies_passive.size() == 3
		and stage.hud.enemy_offscreen_markers_drawn >= 2
		and stage.nav_mode == "enemy"
		and stage.nav_target_is_enemy
		and stage.nav_target_id == stage.enemy_marker_id(e_front)
		and stage.nav_active_chevrons >= 3
		and stage._nav_foot_pointer.visible,
		"长时间（>=6s）未看到敌人时自动被动激活寻敌（雷达=3、视野外方向标>=2、3D 地面箭带锁定最近敌军、弹被动侦测字幕）",
		[
			stage.passive_enemy_seek_active, stage.passive_enemy_seek_count,
			stage.enemy_scan_pulse_age, passive_sub, r_enemies_passive.size(),
			stage.hud.enemy_offscreen_markers_drawn, stage.nav_mode,
			stage.nav_target_id, stage.nav_active_chevrons
		]
	)

	# 5. 敌人位于掩体后被遮挡时保持被动寻敌并画出屏幕追踪红点框；走到开阔无遮挡视野内后自动解除被动寻敌
	e_front.global_position = Vector3(0.0, stage.ground_height_at(0.0, -10.0), -10.0)
	e_front.fire_cooldown = 999.0
	stage.step_simulation(0.05)
	var occluded_keeps_passive := stage.passive_enemy_seek_active and stage.hud.enemy_scan_brackets_drawn >= 1
	e_front.global_position = Vector3(4.5, stage.ground_height_at(4.5, -8.0), -8.0)
	e_front.fire_cooldown = 999.0
	stage.step_simulation(0.05)
	check(
		occluded_keeps_passive
		and not stage.passive_enemy_seek_active
		and is_zero_approx(stage._no_visible_enemy_timer)
		and (stage.hud.radar_data.get("enemies", []) as Array).is_empty()
		and stage.hud.enemy_scan_brackets_drawn == 0
		and not stage.nav_target_is_enemy,
		"敌人被掩体遮挡时保持被动寻敌追踪框，走到无遮挡视野内后被动寻敌自动解除恢复隐匿",
		[occluded_keeps_passive, stage.passive_enemy_seek_active, stage._no_visible_enemy_timer, stage.hud.enemy_scan_brackets_drawn]
	)

	# 6. 被动寻敌激活时贴脸近距（<5.2m）地面流动箭带自动收起不挡近战视线 + Boss 最高优先级锁定
	e_front.global_position = stage.player.global_position + Vector3(0.0, 0.0, 3.5)
	e_back.global_position = stage.player.global_position + Vector3(2.0, 0.0, 24.0)
	e_idle.global_position = stage.player.global_position + Vector3(-8.0, 0.0, 20.0)
	stage._no_visible_enemy_timer = ChroniclesTpsStage.PASSIVE_SEEK_DELAY
	stage.passive_enemy_seek_active = true
	stage.step_simulation(0.05)
	var close_hides_chevrons := stage.nav_mode == "enemy" and stage.nav_active_chevrons == 0 and not stage._nav_foot_pointer.visible

	var boss := stage.spawn_enemy("GHOST_BOSS", stage.player.global_position + Vector3(12.0, 0.0, 24.0))
	boss.fire_cooldown = 99.0
	stage.step_simulation(0.05)
	check(
		close_hides_chevrons
		and stage.nav_mode == "enemy_boss"
		and stage.nav_target_id == "e_%d" % boss.get_instance_id()
		and bool(stage.hud._enemy_seek.get("nearest_is_boss", false)),
		"被动寻敌贴近目标（<5.2m）自动收起地面箭带，且 Boss 享有最高优先级追踪锁定",
		[close_hides_chevrons, stage.nav_mode, stage.nav_target_id, stage.hud._enemy_seek]
	)

	# 7. 敌军清零但存在活跃敌方刷兵建筑 -> 久未见敌自动被动标出并由地面箭带追踪残余敌营
	_clear_all_enemies(stage)
	stage.current_wave_index = maxi(0, stage._current_zone_waves().size() - 1)
	stage.phase = "wave_active"
	var active_spawner: ChroniclesEnemyStructure = null
	for st_raw in stage.enemy_structures:
		var st := st_raw as ChroniclesEnemyStructure
		if is_instance_valid(st) and st.alive and bool(st.spec.get("is_spawner", false)):
			st.activate()
			active_spawner = st
			break
	if active_spawner != null:
		# 冻结刷兵计时以隔离验证“无存活敌军、仅剩残余活跃敌营”时的被动标出追踪，并背对敌营确保不在视野内
		active_spawner.spawn_timer = 99.0
		var to_sp := active_spawner.global_position - stage.player.global_position
		stage.player.yaw = atan2(-to_sp.x, -to_sp.z) + PI
	stage.passive_enemy_seek_active = false
	stage._no_visible_enemy_timer = 0.0
	stage.step_simulation(0.05)
	var spawner_hidden_before := (not stage.nav_target_is_enemy) and (stage.hud.radar_data.get("structures", []) as Array).is_empty()
	for _k in 65:
		stage.step_simulation(0.1)
	check(
		active_spawner != null
		and spawner_hidden_before
		and stage.passive_enemy_seek_active
		and stage.nav_mode == "spawner"
		and stage.nav_target_id == "st_%d" % active_spawner.get_instance_id()
		and stage.nav_active_chevrons >= 3
		and (stage.hud.radar_data.get("structures", []) as Array).size() >= 1,
		"残余活跃敌营初期隐匿，久未见敌后自动被动标出雷达并由地面箭带追踪",
		[spawner_hidden_before, stage.passive_enemy_seek_active, stage.nav_mode, stage.nav_target_id, stage.nav_active_chevrons]
	)

	# 8. 撤离阶段优先指引撤离光柱，切幕后被动寻敌与攻击暴露状态干净重置
	stage._open_zone_extraction()
	stage.player.global_position = stage.arena.extraction_pos + Vector3(0.0, 0.0, 14.0)
	stage.step_simulation(0.05)
	var extract_ok := stage.nav_mode == "extract" and not stage.nav_target_is_enemy and stage.nav_active_chevrons >= 3
	stage._load_zone(1, true)
	stage.step_simulation(0.05)
	check(
		extract_ok
		and not stage.passive_enemy_seek_active
		and is_zero_approx(stage._no_visible_enemy_timer)
		and stage._attack_revealed_timers.is_empty(),
		"撤离阶段优先指引撤离光柱，切幕后被动寻敌与攻击暴露状态全部干净重置",
		[extract_ok, stage.passive_enemy_seek_active, stage._no_visible_enemy_timer, stage._attack_revealed_timers.size()]
	)

	stage.queue_free()
	print("=== 英雄列传 FPS 被动寻敌与交火暴露验证完成：%d / %d 通过，%d 失败 ===" % [checks - failed, checks, failed])
	get_tree().quit(0 if failed == 0 else 1)
