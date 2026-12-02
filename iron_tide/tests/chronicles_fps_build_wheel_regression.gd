extends Node
## 无头专项回归测试：英雄列传 FPS Tab / 鼠标中键双入口旋转建造盘系统
## 覆盖：
##   1. 按住鼠标中键打开旋转建造盘、抑制射击/视角转动、激活局部 0.25x 战术慢动作（不改全局 Engine.time_scale）
##   2. 按住中键拖动选定防御塔并松开中键 -> 无缝进入 3D 选点放置、时间恢复 1.0x
##   3. 从 3D 选点预览直接按住中键拖动换选伞兵援助 -> 取消原预览并立即空投增援
##   4. 按住中键久拖后回到圆心松开 -> 取消关闭不扣补给
##   5. 轻点中键切出保持型 -> 滚轮顺/逆时针旋转选定、右键取消、Esc 优先关闭不暂停、左键确认进入选点
##   6. Tab 键双入口完整等价验证：按住 Tab 拖动松开即建、轻点 Tab 切出保持与再按 Tab 关闭、Tab/中键跨键关闭、久拖回心取消
##   7. Boss 二阶段 1v1 单挑结界封锁时按中键与 Tab 均拒绝呼出建造盘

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

func _make_key_event(kc: Key, pressed: bool = true) -> InputEventKey:
	var ev := InputEventKey.new()
	ev.keycode = kc
	ev.pressed = pressed
	ev.echo = false
	return ev

func _make_mouse_btn(btn: MouseButton, pressed: bool = true) -> InputEventMouseButton:
	var ev := InputEventMouseButton.new()
	ev.button_index = btn
	ev.pressed = pressed
	return ev

func _make_mouse_motion(rel: Vector2) -> InputEventMouseMotion:
	var ev := InputEventMouseMotion.new()
	ev.relative = rel
	return ev

func _step_frames(stage: ChroniclesTpsStage, count: int, dt: float = 0.05) -> void:
	for _i in range(count):
		stage.step_simulation(dt)

func run() -> void:
	print("=== 开始验证 FPS Tab / 鼠标中键双入口旋转建造盘系统 ===")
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
	stage.player.yaw = 0.2
	stage.player.pitch = -0.22
	stage.player._update_visual_and_camera(0.016)
	var yaw0 := stage.player.yaw
	var pitch0 := stage.player.pitch

	# 1. 按住中键打开旋转建造盘 + 慢动作 + 拖动不转视角
	stage._unhandled_input(_make_mouse_btn(MOUSE_BUTTON_MIDDLE, true))
	_step_frames(stage, 12, 0.05) # 0.60s 真实时间，足够插值到 0.25x 并使 HUD 动画展开
	check(
		stage.is_build_wheel_open() and stage.build_wheel_hold_mode
		and stage.player.weapon_input_suppressed
		and stage.hud.build_wheel_ctrl != null and stage.hud.build_wheel_ctrl.visible,
		"按下鼠标中键立即展开旋转建造盘、抑制武器输入并显示 HUD 转盘层",
		[stage.is_build_wheel_open(), stage.build_wheel_hold_mode, stage.player.weapon_input_suppressed]
	)
	check(
		absf(stage.tactical_time_scale - ChroniclesTpsStage.BUILD_WHEEL_SLOW_SCALE) < 0.03
		and absf(stage.player.sim_time_scale - ChroniclesTpsStage.BUILD_WHEEL_SLOW_SCALE) < 0.03
		and absf(Engine.time_scale - 1.0) < 0.001,
		"开启旋转建造盘后激活局部 0.25x 战术慢动作且不污染全局 Engine.time_scale",
		[stage.tactical_time_scale, stage.player.sim_time_scale, Engine.time_scale]
	)

	# 向上拖动指向索引 0（哨戒炮，位于正上方 -PI/2）
	stage._unhandled_input(_make_mouse_motion(Vector2(0.0, -90.0)))
	_step_frames(stage, 2, 0.02)
	check(
		stage.build_wheel_selected_index == 0
		and absf(stage.player.yaw - yaw0) < 0.0001
		and absf(stage.player.pitch - pitch0) < 0.0001,
		"按住中键向上拖动精准锁定 0 号扇区（哨戒炮），同时不转动主角 3D 视角",
		[stage.build_wheel_selected_index, stage.player.yaw, stage.player.pitch]
	)

	# 松开中键 -> 自动确认并无缝进入 3D 选点放置
	stage._unhandled_input(_make_mouse_btn(MOUSE_BUTTON_MIDDLE, false))
	_step_frames(stage, 16, 0.05)
	check(
		not stage.is_build_wheel_open()
		and stage.is_placing_tower() and stage.placement_build_id == "SENTRY"
		and stage.build_wheel_confirm_count == 1
		and absf(stage.tactical_time_scale - 1.0) < 0.02,
		"拖动锁定防御塔后松开中键：关闭转盘、无缝切入哨戒炮 3D 选点放置且时间恢复 1.0x",
		[stage.is_build_wheel_open(), stage.is_placing_tower(), stage.placement_build_id, stage.tactical_time_scale]
	)

	# 2. 在 3D 选点放置中再次按住中键 -> 自动收起原预览，拖向索引 4（动员兵）松开直接空投
	var scrap_before_unit := stage.field_scrap
	var paradrops_before := stage.total_paradrops_called
	stage._unhandled_input(_make_mouse_btn(MOUSE_BUTTON_MIDDLE, true))
	check(
		stage.is_build_wheel_open() and not stage.is_placing_tower(),
		"3D 选点放置中按下中键可直接切回旋转建造盘并收起旧预览"
	)
	var n_items := ChroniclesCatalog.PLAYER_BUILDABLES.size()
	var idx4_ang := -PI * 0.5 + (4.0 / float(n_items)) * TAU
	stage._unhandled_input(_make_mouse_motion(Vector2(cos(idx4_ang), sin(idx4_ang)) * 100.0))
	check(stage.build_wheel_selected_index == 4, "拖动到索引 4 扇区精准选中动员兵", stage.build_wheel_selected_index)
	stage._unhandled_input(_make_mouse_btn(MOUSE_BUTTON_MIDDLE, false))
	_step_frames(stage, 2, 0.02)
	check(
		not stage.is_build_wheel_open()
		and not stage.player.weapon_input_suppressed
		and stage.field_scrap == scrap_before_unit - 80
		and stage.total_paradrops_called == paradrops_before + 1,
		"松开中键确认伞兵援助：扣除 80 补给、立即呼叫动员兵空投并恢复射击输入",
		[stage.field_scrap, stage.total_paradrops_called, stage.player.weapon_input_suppressed]
	)

	# 3. 按住中键久拖后拉回圆心死区松开 -> 取消关闭
	var scrap_before_cancel := stage.field_scrap
	stage._unhandled_input(_make_mouse_btn(MOUSE_BUTTON_MIDDLE, true))
	stage._unhandled_input(_make_mouse_motion(Vector2(0.0, -80.0)))
	_step_frames(stage, 8, 0.05) # 0.40s > 0.30s
	stage._unhandled_input(_make_mouse_motion(Vector2(0.0, 80.0))) # 回到圆心
	check(stage.build_wheel_selected_index == -1, "拖回圆心死区后选中索引归零为 -1（取消区）", stage.build_wheel_selected_index)
	stage._unhandled_input(_make_mouse_btn(MOUSE_BUTTON_MIDDLE, false))
	check(
		not stage.is_build_wheel_open() and not stage.is_placing_tower()
		and stage.field_scrap == scrap_before_cancel and not stage.player.weapon_input_suppressed,
		"久按拖回圆心松开中键：取消建造、不扣补给并恢复武器控制"
	)

	# 4. 轻点中键进入「切出保持型」+ 滚轮旋转 + 右键/Esc取消 + 左键确认
	stage._unhandled_input(_make_mouse_btn(MOUSE_BUTTON_MIDDLE, true))
	_step_frames(stage, 2, 0.04) # 0.08s <= 0.30s，无拖动
	stage._unhandled_input(_make_mouse_btn(MOUSE_BUTTON_MIDDLE, false))
	check(
		stage.is_build_wheel_open() and not stage.build_wheel_hold_mode,
		"轻点鼠标中键松开后保持建造盘开启（切出保持模式）",
		[stage.is_build_wheel_open(), stage.build_wheel_hold_mode]
	)

	# 滚轮顺/逆时针旋转选定
	var spin0 := stage.build_wheel_spin_steps
	stage._unhandled_input(_make_mouse_btn(MOUSE_BUTTON_WHEEL_DOWN, true))
	stage._unhandled_input(_make_mouse_btn(MOUSE_BUTTON_WHEEL_DOWN, true))
	check(
		stage.build_wheel_selected_index == 1 and stage.build_wheel_spin_steps == spin0 + 2.0,
		"保持模式下向下滚动滚轮 2 次顺时针旋至 1 号扇区（防空炮）",
		[stage.build_wheel_selected_index, stage.build_wheel_spin_steps]
	)
	stage._unhandled_input(_make_mouse_btn(MOUSE_BUTTON_WHEEL_UP, true))
	check(
		stage.build_wheel_selected_index == 0 and stage.build_wheel_spin_steps == spin0 + 1.0,
		"向上滚动滚轮 1 次逆时针旋回 0 号扇区（哨戒炮）",
		[stage.build_wheel_selected_index, stage.build_wheel_spin_steps]
	)

	# 右键取消关闭
	stage._unhandled_input(_make_mouse_btn(MOUSE_BUTTON_RIGHT, true))
	check(
		not stage.is_build_wheel_open() and not stage.player.weapon_input_suppressed,
		"保持模式下按右键立即关闭建造盘并恢复正常控制"
	)

	# 再次轻点保持 -> 按 Esc 优先关闭建造盘而非触发暂停菜单
	stage._unhandled_input(_make_mouse_btn(MOUSE_BUTTON_MIDDLE, true))
	_step_frames(stage, 1, 0.04)
	stage._unhandled_input(_make_mouse_btn(MOUSE_BUTTON_MIDDLE, false))
	stage._unhandled_input(_make_key_event(KEY_ESCAPE))
	check(
		not stage.is_build_wheel_open() and not stage.paused,
		"建造盘打开时按 Esc 优先关闭建造盘且不弹出暂停菜单"
	)

	# 再次轻点保持 -> 滚轮旋到 3 号（磁能反应炉）-> 左键确认进入 3D 选点
	stage._unhandled_input(_make_mouse_btn(MOUSE_BUTTON_MIDDLE, true))
	_step_frames(stage, 1, 0.04)
	stage._unhandled_input(_make_mouse_btn(MOUSE_BUTTON_MIDDLE, false))
	for _k in range(4):
		stage._unhandled_input(_make_mouse_btn(MOUSE_BUTTON_WHEEL_DOWN, true)) # -1 -> 0 -> 1 -> 2 -> 3
	check(stage.build_wheel_selected_index == 3, "滚轮旋转 4 格选中 3 号扇区（磁能反应炉）", stage.build_wheel_selected_index)
	stage._unhandled_input(_make_mouse_btn(MOUSE_BUTTON_LEFT, true))
	check(
		not stage.is_build_wheel_open() and stage.is_placing_tower() and stage.placement_build_id == "POWER_PLANT",
		"保持模式下左键确认磁能反应炉并无缝进入 3D 选点放置",
		[stage.is_build_wheel_open(), stage.is_placing_tower(), stage.placement_build_id]
	)
	stage.cancel_tower_placement(false)

	# 5. Tab 键双入口完整等价验证：按住 Tab 拖动松开即建 + 轻点 Tab 切出保持 + 跨键关闭 + 久拖回心取消
	var confirm_before_tab := stage.build_wheel_confirm_count
	stage._unhandled_input(_make_key_event(KEY_TAB, true))
	_step_frames(stage, 12, 0.05)
	check(
		stage.is_build_wheel_open()
		and stage.build_wheel_hold_mode
		and stage.build_wheel_hold_source == "tab"
		and stage.player.weapon_input_suppressed
		and absf(stage.tactical_time_scale - ChroniclesTpsStage.BUILD_WHEEL_SLOW_SCALE) < 0.03
		and not stage.passive_enemy_seek_active,
		"按下 Tab 立即展开旋转建造盘（hold_source=tab）、激活 0.25x 战术慢动作且绝不触发寻敌",
		[stage.is_build_wheel_open(), stage.build_wheel_hold_mode, stage.build_wheel_hold_source, stage.tactical_time_scale]
	)
	stage._unhandled_input(_make_mouse_motion(Vector2(0.0, -90.0)))
	_step_frames(stage, 2, 0.02)
	stage._unhandled_input(_make_key_event(KEY_TAB, false))
	_step_frames(stage, 16, 0.05)
	check(
		not stage.is_build_wheel_open()
		and stage.is_placing_tower() and stage.placement_build_id == "SENTRY"
		and stage.build_wheel_confirm_count == confirm_before_tab + 1
		and absf(stage.tactical_time_scale - 1.0) < 0.02,
		"按住 Tab 拖动选定哨戒炮后松开 Tab：自动进入 3D 选点放置且时间恢复 1.0x",
		[stage.is_build_wheel_open(), stage.is_placing_tower(), stage.placement_build_id, stage.tactical_time_scale]
	)
	stage.cancel_tower_placement(false)

	# 轻点 Tab -> 切出保持模式 -> 滚轮旋转 -> 再按 Tab 关闭
	stage._unhandled_input(_make_key_event(KEY_TAB, true))
	_step_frames(stage, 2, 0.04)
	stage._unhandled_input(_make_key_event(KEY_TAB, false))
	check(
		stage.is_build_wheel_open() and not stage.build_wheel_hold_mode and stage.build_wheel_hold_source == "",
		"轻点 Tab 松开后保持建造盘开启（切出保持模式）",
		[stage.is_build_wheel_open(), stage.build_wheel_hold_mode, stage.build_wheel_hold_source]
	)
	stage._unhandled_input(_make_mouse_btn(MOUSE_BUTTON_WHEEL_DOWN, true))
	stage._unhandled_input(_make_key_event(KEY_TAB, true))
	check(
		not stage.is_build_wheel_open() and not stage.player.weapon_input_suppressed,
		"保持模式下再按 Tab 立即关闭建造盘并恢复武器控制"
	)

	# 跨入口互关：中键轻点打开 -> 按 Tab 关闭；Tab 轻点打开 -> 按中键关闭
	stage._unhandled_input(_make_mouse_btn(MOUSE_BUTTON_MIDDLE, true))
	_step_frames(stage, 1, 0.04)
	stage._unhandled_input(_make_mouse_btn(MOUSE_BUTTON_MIDDLE, false))
	var mid_open_tab_close := stage.is_build_wheel_open()
	stage._unhandled_input(_make_key_event(KEY_TAB, true))
	mid_open_tab_close = mid_open_tab_close and (not stage.is_build_wheel_open())
	stage._unhandled_input(_make_key_event(KEY_TAB, true))
	_step_frames(stage, 1, 0.04)
	stage._unhandled_input(_make_key_event(KEY_TAB, false))
	var tab_open_mid_close := stage.is_build_wheel_open()
	stage._unhandled_input(_make_mouse_btn(MOUSE_BUTTON_MIDDLE, true))
	tab_open_mid_close = tab_open_mid_close and (not stage.is_build_wheel_open())
	check(
		mid_open_tab_close and tab_open_mid_close,
		"Tab 与鼠标中键双入口无缝互通（中键开可 Tab 关，Tab 开可中键关）",
		[mid_open_tab_close, tab_open_mid_close]
	)

	# 按住 Tab 久拖回圆心松开 -> 取消关闭不扣补给
	var scrap_before_tab_cancel := stage.field_scrap
	stage._unhandled_input(_make_key_event(KEY_TAB, true))
	stage._unhandled_input(_make_mouse_motion(Vector2(0.0, -80.0)))
	_step_frames(stage, 8, 0.05)
	stage._unhandled_input(_make_mouse_motion(Vector2(0.0, 80.0)))
	stage._unhandled_input(_make_key_event(KEY_TAB, false))
	check(
		not stage.is_build_wheel_open() and not stage.is_placing_tower()
		and stage.field_scrap == scrap_before_tab_cancel and not stage.player.weapon_input_suppressed,
		"按住 Tab 久拖回圆心松开：取消建造、不扣补给并恢复武器控制"
	)

	# 6. Boss 二阶段 1v1 结界封锁时：按中键与按 Tab 均拒绝呼出建造盘，且已打开状态进入 1v1 自动关闭
	var mock_boss := ChroniclesEnemyActor.new()
	mock_boss.alive = true
	mock_boss.boss_form = 2
	add_child(mock_boss)
	stage.boss_enemy = mock_boss
	stage.phase = "boss_arena"
	stage.boss_duel_1v1_active = true
	check(stage.is_boss_duel_1v1(), "模拟第四幕二阶段 1v1 单挑封锁态生效")
	stage._unhandled_input(_make_mouse_btn(MOUSE_BUTTON_MIDDLE, true))
	var mid_blocked := not stage.is_build_wheel_open()
	stage._unhandled_input(_make_key_event(KEY_TAB, true))
	var tab_blocked := not stage.is_build_wheel_open()
	check(
		mid_blocked and tab_blocked,
		"Boss 二阶段 1v1 荣耀单挑结界封锁时按中键与按 Tab 均拒绝打开建造盘",
		[mid_blocked, tab_blocked]
	)
	stage.boss_duel_1v1_active = false
	stage._unhandled_input(_make_mouse_btn(MOUSE_BUTTON_MIDDLE, true))
	check(stage.is_build_wheel_open(), "非单挑封锁态可正常打开建造盘")
	stage.boss_duel_1v1_active = true
	_step_frames(stage, 10, 0.05)
	check(
		not stage.is_build_wheel_open() and absf(stage.tactical_time_scale - 1.0) < 0.02,
		"打开建造盘中途触发二阶段 1v1 结界时自动关闭转盘并恢复 1.0x 时间倍率",
		[stage.is_build_wheel_open(), stage.tactical_time_scale]
	)
	mock_boss.queue_free()

	# 7. 建造盘扇区配色语义防回归：可建造的苏联单位底色/边框禁用红色，与没钱/禁建的暗红警示底色严格区分
	var unit_idle_pal: Dictionary = stage.hud._build_wheel_sector_palette(false, true, false, false, true, false, 1.0)
	var unit_sel_pal: Dictionary = stage.hud._build_wheel_sector_palette(false, true, false, false, true, true, 1.0)
	var no_money_pal: Dictionary = stage.hud._build_wheel_sector_palette(false, false, false, false, true, false, 1.0)
	var disabled_pal: Dictionary = stage.hud._build_wheel_sector_palette(true, false, true, false, true, false, 1.0)
	var u_fill: Color = unit_idle_pal.fill
	var u_bdr: Color = unit_idle_pal.border
	var u_sfill: Color = unit_sel_pal.fill
	var nm_fill: Color = no_money_pal.fill
	var dis_fill: Color = disabled_pal.fill
	check(
		u_fill.b > u_fill.r and u_fill.g > u_fill.r
		and u_bdr.b > u_bdr.r and u_bdr.g > u_bdr.r
		and u_sfill.b > u_sfill.r and u_sfill.g > u_sfill.r
		and nm_fill.r > nm_fill.g and nm_fill.r > nm_fill.b
		and dis_fill.r > dis_fill.g and dis_fill.r > dis_fill.b,
		"可建造苏联单位扇区使用战术蓝/青冷色底与边框（非红底），与没钱/禁建暗红底色严格区分",
		[u_fill, u_bdr, u_sfill, nm_fill, dis_fill]
	)

	print("=== FPS 旋转建造盘测试完成：%d/%d 通过 ===" % [checks - failed, checks])
	get_tree().quit(0 if failed == 0 else 1)
