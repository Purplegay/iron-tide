extends Node
## 无头专项回归测试：英雄列传 FPS/TPS 战地炮台 3D 选点放置系统
## 覆盖：按键进入预览、真 3D 全息虚影与射程圈、HUD 横幅与武器输入抑制、
## 沙袋/电台/斜坡/距离/高地边缘/重叠阻挡校验、滚轮旋转、左键精确放置、高地 1.7m 贴合放置、
## 切换炮台预览以及右键/Esc 取消不暂停且不扣补给。

var checks := 0
var failed := 0

func check(ok: bool, label: String, detail = null) -> void:
	checks += 1
	if not ok:
		failed += 1
		if detail != null:
			push_error("[FAIL] " + label + " -> " + str(detail))
		else:
			push_error("[FAIL] " + label)
	else:
		print("[PASS] " + label)

func _ready() -> void:
	if not OS.get_user_data_dir().contains("CodexIronTideValidation"):
		push_error("必须使用隔离存档目录运行测试")
		get_tree().quit(2)
		return
	run.call_deferred()

func _make_key_event(kc: Key) -> InputEventKey:
	var ev := InputEventKey.new()
	ev.keycode = kc
	ev.pressed = true
	ev.echo = false
	return ev

func _make_mouse_btn(btn: MouseButton) -> InputEventMouseButton:
	var ev := InputEventMouseButton.new()
	ev.button_index = btn
	ev.pressed = true
	return ev

func run() -> void:
	print("=== 开始验证 FPS 炮台 3D 选点放置系统 ===")
	ChroniclesProgress.invalidate_cache()
	ChroniclesProgress.active_hero_id = "E2"
	ChroniclesProgress.active_chapter_id = "furnace_ch1_hearth_echo"
	ChroniclesProgress.active_difficulty_id = "standard"

	var stage: ChroniclesTpsStage = (load("res://scenes/chronicles_tps_stage.tscn") as PackedScene).instantiate()
	add_child(stage)
	await get_tree().process_frame
	await get_tree().physics_frame

	stage.field_scrap = 1800
	stage.player.global_position = Vector3(0.0, 0.1, -8.0)
	stage.player.yaw = 0.0
	stage.player.pitch = -0.26
	stage.player._update_visual_and_camera(0.016)

	# 1. 按键盘 [1] 进入哨戒炮放置预览模式（不直接扣费生成）
	var scrap0 := stage.field_scrap
	stage._unhandled_input(_make_key_event(KEY_1))
	stage.step_simulation(0.02)
	check(
		stage.is_placing_tower() and stage.placement_build_id == "SENTRY"
		and stage.player_defenses.is_empty() and stage.field_scrap == scrap0,
		"按 [1] 进入哨戒炮选点放置模式，不直接扣补给也不原地盲生炮台",
		[stage.is_placing_tower(), stage.placement_build_id, stage.player_defenses.size(), stage.field_scrap]
	)
	check(
		is_instance_valid(stage.placement_preview)
		and stage.placement_preview.find_child("Preview3DModel", true, false) is ChroniclesRa2Structures3D
		and stage.placement_preview.find_child("PreviewRangeRing", true, false) != null
		and stage.placement_preview.find_child("PreviewDirectionArrow", true, false) != null,
		"3D 放置预览包含纯正 RA2 真 3D 炮台全息模型、实际射程圆环与初始朝向指示箭头"
	)
	check(
		stage.player.weapon_input_suppressed
		and stage.hud.placement_panel != null and stage.hud.placement_panel.visible
		and stage.hud.placement_active,
		"进入放置模式后抑制武器开火/精瞄输入并展示 HUD 放置指引横幅"
	)

	# 2. 非法位置校验：沙袋阻挡 / 电台净空 / 斜坡 / 距离过近 / 距离过远 / 高地边缘悬空
	var bad_sandbag := stage.evaluate_tower_placement("SENTRY", Vector3(0.0, 0.0, -4.8), Vector3.UP)
	var bad_radio := stage.evaluate_tower_placement("SENTRY", stage.arena.radio_pos + Vector3(0.5, 0.0, 0.5), Vector3.UP)
	var bad_slope := stage.evaluate_tower_placement("SENTRY", Vector3(-8.0, 0.0, -10.5), Vector3(0.0, 0.86, 0.50).normalized())
	var bad_too_close := stage.evaluate_tower_placement("SENTRY", stage.player.global_position + Vector3(0.0, 0.0, -1.0), Vector3.UP)
	var bad_too_far := stage.evaluate_tower_placement("SENTRY", stage.player.global_position + Vector3(0.0, 0.0, -28.0), Vector3.UP)
	var confirm_blocked := stage.confirm_tower_placement(Vector3(0.0, 0.0, -4.8), Vector3.UP)
	check(
		not bool(bad_sandbag.valid) and not bool(bad_radio.valid) and not bool(bad_slope.valid)
		and not bool(bad_too_close.valid) and not bool(bad_too_far.valid)
		and not confirm_blocked and stage.field_scrap == scrap0 and stage.is_placing_tower(),
		"沙袋掩体、野战电台、过陡斜坡、过近/超距均判为非法并拒绝放置，保持预览不扣补给",
		[bad_sandbag, bad_radio, bad_slope, bad_too_close, bad_too_far]
	)

	# 3. 滚轮旋转 + 空地确认放置哨戒炮
	stage._unhandled_input(_make_mouse_btn(MOUSE_BUTTON_WHEEL_DOWN))
	stage._unhandled_input(_make_mouse_btn(MOUSE_BUTTON_WHEEL_DOWN))
	stage._unhandled_input(_make_mouse_btn(MOUSE_BUTTON_WHEEL_DOWN)) # +45°
	var sentry_spot := Vector3(-8.0, 0.0, -10.5)
	var ok_sentry := stage.confirm_tower_placement(sentry_spot, Vector3.UP)
	check(
		ok_sentry and not stage.is_placing_tower() and not stage.player.weapon_input_suppressed
		and stage.player_defenses.size() == 1
		and stage.field_scrap == scrap0 - 120
		and stage.player_defenses[0].global_position.distance_to(sentry_spot) < 0.05
		and absf(stage.player_defenses[0].turret_dir.x) > 0.5,
		"滚轮旋转后在空地确认放置哨戒炮：精准落位、保持初始朝向、扣除 120 补给并恢复射击",
		[ok_sentry, stage.field_scrap, stage.player_defenses.size()]
	)

	# 4. 与已有防御塔过近禁止叠放
	var dup_check := stage.evaluate_tower_placement("FLAK_TOWER", sentry_spot + Vector3(1.2, 0.0, 0.0), Vector3.UP)
	check(not bool(dup_check.valid), "与已有哨戒炮间距过近时正确拒绝叠放", dup_check)

	# 5. 西北高地平台顶面（y=1.7m）放置防空炮 + 边缘悬空拦截
	stage.player.global_position = Vector3(-24.0, 1.8, -15.2)
	stage.player.yaw = 0.0
	stage.player._update_visual_and_camera(0.016)
	stage._unhandled_input(_make_key_event(KEY_2))
	stage.step_simulation(0.02)
	var edge_hang := stage.evaluate_tower_placement("FLAK_TOWER", Vector3(-19.5, 1.7, -18.5), Vector3.UP)
	check(not bool(edge_hang.valid), "高地平台边缘悬空点位正确判为非法", edge_hang)

	var ridge_spot := Vector3(-24.0, 1.7, -18.5)
	var ok_flak := stage.confirm_tower_placement(ridge_spot, Vector3.UP)
	check(
		ok_flak and stage.player_defenses.size() == 2
		and absf(stage.player_defenses[1].global_position.y - 1.7) < 0.05,
		"在西北高地平台顶面放置防空炮成功贴合 y=1.7m 表面而非沉入地面",
		stage.player_defenses[1].global_position if stage.player_defenses.size() >= 2 else Vector3.ZERO
	)

	# 6. 热切换预览 [3] -> [1]，按 Esc 优先取消放置而不触发暂停菜单，再按 [3] 并用右键取消
	stage.player.global_position = Vector3(0.0, 0.1, -8.0)
	stage.player.yaw = 0.0
	stage.player.pitch = -0.32
	stage.player._update_visual_and_camera(0.016)
	var scrap_pre_cancel := stage.field_scrap
	stage._unhandled_input(_make_key_event(KEY_3))
	check(stage.is_placing_tower() and stage.placement_build_id == "TESLA_COIL", "按 [3] 进入磁暴线圈放置预览")
	stage._unhandled_input(_make_key_event(KEY_1))
	check(stage.is_placing_tower() and stage.placement_build_id == "SENTRY", "放置模式下按 [1] 直接热切换为哨戒炮预览")
	stage._unhandled_input(_make_key_event(KEY_ESCAPE))
	check(
		not stage.is_placing_tower() and not stage.paused and stage.field_scrap == scrap_pre_cancel,
		"放置模式下按 Esc 优先取消放置预览、不弹出暂停菜单且不扣补给"
	)

	stage._unhandled_input(_make_key_event(KEY_3))
	stage._unhandled_input(_make_mouse_btn(MOUSE_BUTTON_RIGHT))
	check(
		not stage.is_placing_tower() and stage.placement_preview == null
		and not stage.player.weapon_input_suppressed and stage.field_scrap == scrap_pre_cancel,
		"放置模式下右键立即取消放置、销毁 3D 虚影并恢复正常输入"
	)

	# 7. 通过真实准星射线采样 + 鼠标左键事件完成磁暴线圈放置
	stage.player.global_position = Vector3(8.5, 0.1, -6.0)
	stage.player.yaw = 0.0
	stage.player.pitch = -0.34
	stage.player._update_visual_and_camera(0.016)
	stage._unhandled_input(_make_key_event(KEY_3))
	stage.step_simulation(0.02)
	var sampled_ok := stage.placement_valid
	var sampled_pos := stage.placement_pos
	stage._unhandled_input(_make_mouse_btn(MOUSE_BUTTON_LEFT))
	stage.step_simulation(0.02)
	check(
		sampled_ok and not stage.is_placing_tower() and stage.player_defenses.size() == 3
		and stage.player_defenses[2].global_position.distance_to(sampled_pos) < 0.05,
		"准星投射到前方空地并通过左键事件直接放置磁暴线圈成功落位",
		[sampled_ok, sampled_pos, stage.placement_reason, stage.player_defenses.size()]
	)

	stage.queue_free()
	await get_tree().process_frame

	print("=== FPS 炮台选点放置专项回归完成：%d / %d 通过（失败 %d） ===" % [checks - failed, checks, failed])
	get_tree().quit(0 if failed == 0 else 1)
