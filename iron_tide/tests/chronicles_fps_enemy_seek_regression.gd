extends Node
## 无头专项回归：英雄列传 FPS 玩家寻敌指引（地面流动箭带 + 视野外敌军方向标 + [Tab/T] 一键战术扫描）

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

func run() -> void:
	print("=== 开始验证英雄列传 FPS 玩家寻敌指引系统 ===")
	ChroniclesProgress.invalidate_cache()
	ChroniclesProgress.active_hero_id = "E2"
	ChroniclesProgress.active_chapter_id = "furnace_ch1_hearth_echo"
	ChroniclesProgress.active_difficulty_id = "standard"

	var stage := (load("res://scenes/chronicles_tps_stage.tscn") as PackedScene).instantiate() as ChroniclesTpsStage
	add_child(stage)
	await get_tree().process_frame
	await get_tree().physics_frame

	# 1. HUD 节点与基础状态检查
	check(
		stage.hud.find_child("EnemySeekCard", true, false) != null
		and stage.find_child("GroundNavTrail", true, false) != null,
		"HUD 已挂载右上寻敌态势卡 EnemySeekCard 与 3D 地面流动指引池 GroundNavTrail"
	)

	# 2. 开战后清空多余敌军，只留 2 名残敌（残敌 <= 4 名自动激活地面流动箭带锁定最近残敌）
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
	var e_front := stage.spawn_enemy("E1", Vector3(0.0, 0.0, -10.0))
	var e_back := stage.spawn_enemy("GGI", Vector3(2.0, 0.0, 28.0))
	await get_tree().process_frame
	stage.step_simulation(0.05)

	check(
		stage.nav_mode == "enemy"
		and stage.nav_target_is_enemy
		and stage.nav_target_id == "e_%d" % e_front.get_instance_id()
		and stage.nav_active_chevrons >= 3
		and stage._nav_foot_pointer.visible,
		"残敌收尾（<=4 名）自动激活 3D 地面流动箭带与脚底尖角锁定最近残敌",
		[stage.nav_mode, stage.nav_target_id, stage.nav_active_chevrons]
	)

	# 3. 视野外敌军方向标：背后的 GGI 必须产出视野外方向标（且不与主导航重复）
	check(
		stage.hud.enemy_offscreen_markers_drawn >= 1
		and stage.hud.enemy_scan_brackets_drawn == 0,
		"视野外敌军自动生成边缘方向标，未扫描前不画透视扫描框",
		[stage.hud.enemy_offscreen_markers_drawn, stage.hud.enemy_scan_brackets_drawn]
	)

	# 4. 贴脸近距（<5.2m）自动收起地面寻敌箭带，避免混战遮挡脚下视线
	e_front.global_position = stage.player.global_position + Vector3(0.0, 0.0, -3.5)
	stage.step_simulation(0.05)
	check(
		stage.nav_mode == "enemy" and stage.nav_active_chevrons == 0 and not stage._nav_foot_pointer.visible,
		"贴近锁定残敌（<5.2m）时地面流动箭带自动收起不挡近战视线",
		[stage.nav_active_chevrons, stage._nav_foot_pointer.visible]
	)

	# 5. 大波次（>4 名）正面接敌时不弹地面红箭，全部转至背后脱敌 >=2.6s 后自动启动寻敌箭带
	e_front.global_position = stage.player.global_position + Vector3(0.0, 0.0, -12.0)
	for i in 5:
		stage.spawn_enemy("E1", Vector3(-6.0 + float(i) * 3.0, 0.0, -14.0))
	stage.step_simulation(0.05)
	check(
		stage.nav_mode == "" and not stage.nav_target_is_enemy and stage.nav_active_chevrons == 0,
		"大波次正面近距交火时自动收起地面寻敌箭带保持视野清爽",
		[stage.nav_mode, stage.nav_active_chevrons]
	)

	# 将全部敌人移至主角背后 18m 处并模拟脱敌 2.8s -> 自动开启地面寻敌
	for e_raw in stage.enemies:
		var e := e_raw as ChroniclesEnemyActor
		if is_instance_valid(e) and e.alive:
			e.global_position = stage.player.global_position + Vector3(0.0, 0.0, 18.0)
	for _s in 30:
		stage.step_simulation(0.1)
	check(
		stage.nav_mode == "enemy" and stage.nav_target_is_enemy and stage.nav_active_chevrons >= 3,
		"大波次连续 2.6s 视野内无敌军时自动启动地面流动寻敌箭带",
		[stage.nav_mode, stage.nav_active_chevrons, stage._no_visible_enemy_timer]
	)

	# 6. 一键战术寻敌扫描（模拟 [Tab] 键）：声呐脉冲 + 6s 透视标敌框 + 冷却拦截 + 方位字幕
	# 把 1 名敌军放回正前方 16m，其余仍在背后，确保同时测到扫描框和视野外方向标
	e_front.global_position = stage.player.global_position + Vector3(0.0, 0.0, -16.0)
	stage.step_simulation(0.05)
	var tab_ev := InputEventKey.new()
	tab_ev.keycode = KEY_TAB
	tab_ev.pressed = true
	stage._unhandled_input(tab_ev)
	stage.step_simulation(0.05)
	var scan_sub := stage.hud.lbl_subtitle.text if stage.hud.lbl_subtitle != null else ""
	var blocked_rescan := stage.trigger_enemy_scan()
	check(
		stage.enemy_scan_count == 1
		and stage.enemy_scan_timer > 5.0
		and stage.enemy_scan_cooldown > 4.0
		and stage.enemy_scan_pulse_age < 0.5
		and not blocked_rescan
		and scan_sub.contains("战术寻敌扫描")
		and stage.hud.enemy_scan_brackets_drawn >= 1
		and stage.hud.enemy_offscreen_markers_drawn >= 1,
		"按 [Tab] 触发战术寻敌扫描：6s 透视标敌框 + 视野外方向标 + 方位播报 + 冷却期防连点拦截",
		[stage.enemy_scan_count, stage.enemy_scan_timer, blocked_rescan, stage.hud.enemy_scan_brackets_drawn, stage.hud.enemy_offscreen_markers_drawn, scan_sub]
	)

	# 7. Boss 最高优先级寻敌锁定
	var boss := stage.spawn_enemy("GHOST_BOSS", stage.player.global_position + Vector3(12.0, 0.0, -24.0))
	stage.step_simulation(0.05)
	check(
		stage.nav_mode == "enemy_boss"
		and stage.nav_target_id == "e_%d" % boss.get_instance_id()
		and bool(stage.hud._enemy_seek.get("nearest_is_boss", false)),
		"Boss 在场时寻敌导航与寻敌态势卡最高优先级锁定 Boss",
		[stage.nav_mode, stage.nav_target_id, stage.hud._enemy_seek]
	)

	# 8. 最后一波敌军清零但存在活跃敌方刷兵建筑 -> 自动锁定残余敌营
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
	stage.enemy_scan_timer = 0.0
	stage.step_simulation(0.05)
	check(
		active_spawner != null
		and stage.nav_mode == "spawner"
		and stage.nav_target_id == "st_%d" % active_spawner.get_instance_id()
		and stage.nav_active_chevrons >= 3,
		"场上敌军清空但仍有活跃敌营时，寻敌指引自动锁定最近残余敌营",
		[stage.nav_mode, stage.nav_target_id, stage.nav_active_chevrons]
	)

	# 9. 撤离阶段优先级高于寻敌，且切幕后扫描状态干净重置
	stage._open_zone_extraction()
	stage.player.global_position = stage.arena.extraction_pos + Vector3(0.0, 0.0, 14.0)
	stage.step_simulation(0.05)
	var extract_ok := stage.nav_mode == "extract" and not stage.nav_target_is_enemy and stage.nav_active_chevrons >= 3
	stage._load_zone(1, true)
	stage.step_simulation(0.05)
	check(
		extract_ok and is_zero_approx(stage.enemy_scan_timer) and is_zero_approx(stage.enemy_scan_cooldown),
		"撤离阶段保持优先指引撤离光柱，切幕后扫描与冷却计时器干净重置",
		[extract_ok, stage.enemy_scan_timer, stage.enemy_scan_cooldown]
	)

	stage.queue_free()
	print("=== 英雄列传 FPS 玩家寻敌指引验证完成：%d / %d 通过，%d 失败 ===" % [checks - failed, checks, failed])
	get_tree().quit(0 if failed == 0 else 1)
