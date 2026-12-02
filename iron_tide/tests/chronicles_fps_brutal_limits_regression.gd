extends Node
## 无头专项回归测试：FPS 最高难度（绝境 brutal）禁止建造防御塔 + 召唤单位上限削减 70%。

var checks := 0
var failed := 0

func check(ok: bool, label: String, detail = null) -> void:
	checks += 1
	if not ok:
		failed += 1
		if detail != null:
			push_error("[FAIL] %s | %s" % [label, str(detail)])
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

func run() -> void:
	print("=== 开始验证 FPS 最高难度禁建防御塔与召唤单位上限削减 70% ===")
	ChroniclesProgress.invalidate_cache()
	var prev_diff := ChroniclesProgress.active_difficulty_id
	var prev_zone := ChroniclesProgress.active_start_zone_index

	# 1. 目录单一事实源校验（standard / veteran / brutal）
	var d_std := ChroniclesCatalog.difficulty("standard")
	var d_vet := ChroniclesCatalog.difficulty("veteran")
	var d_bru := ChroniclesCatalog.difficulty("brutal")
	var b_sentry := ChroniclesCatalog.buildable_by_id("SENTRY")
	var b_flak := ChroniclesCatalog.buildable_by_id("FLAK_TOWER")
	var b_tesla := ChroniclesCatalog.buildable_by_id("TESLA_COIL")
	var b_pwr := ChroniclesCatalog.buildable_by_id("POWER_PLANT")
	var b_e2 := ChroniclesCatalog.buildable_by_id("ALLY_E2")
	var b_flakt := ChroniclesCatalog.buildable_by_id("ALLY_FLAKT")
	var b_shk := ChroniclesCatalog.buildable_by_id("ALLY_SHK")
	var b_htnk := ChroniclesCatalog.buildable_by_id("ALLY_HTNK")
	var b_ttnk := ChroniclesCatalog.buildable_by_id("ALLY_TTNK")
	var zones: Array = ChroniclesCatalog.chapter("furnace_ch1_hearth_echo").get("zones", [])
	var z_act1: Dictionary = zones[0]
	var z_act3: Dictionary = zones[2]
	var z_act4: Dictionary = zones[3]

	check(
		not bool(d_std.get("disable_defense_towers", true))
		and not bool(d_vet.get("disable_defense_towers", true))
		and bool(d_bru.get("disable_defense_towers", false))
		and absf(float(d_std.get("summon_cap_mult", 0.0)) - 1.0) < 0.001
		and absf(float(d_vet.get("summon_cap_mult", 0.0)) - 1.0) < 0.001
		and absf(float(d_bru.get("summon_cap_mult", 0.0)) - 0.30) < 0.001
		and "禁建防御塔" in str(d_bru.get("desc", ""))
		and "-70%" in str(d_bru.get("desc", "")),
		"目录三档难度配置与绝境说明文案准确登记 disable_defense_towers 与 summon_cap_mult=0.30"
	)

	check(
		ChroniclesCatalog.is_buildable_disabled_in_difficulty(b_sentry, d_bru)
		and ChroniclesCatalog.is_buildable_disabled_in_difficulty(b_flak, d_bru)
		and ChroniclesCatalog.is_buildable_disabled_in_difficulty(b_tesla, d_bru)
		and not ChroniclesCatalog.is_buildable_disabled_in_difficulty(b_pwr, d_bru)
		and not ChroniclesCatalog.is_buildable_disabled_in_difficulty(b_e2, d_bru)
		and not ChroniclesCatalog.is_buildable_disabled_in_difficulty(b_sentry, d_std)
		and not ChroniclesCatalog.is_buildable_disabled_in_difficulty(b_sentry, d_vet),
		"仅最高难度 brutal 禁用三类防御塔（SENTRY/FLAK_TOWER/TESLA_COIL），电厂与召唤单位及低难度不受禁用"
	)

	var sum_std_act1 := (
		ChroniclesCatalog.effective_buildable_max(b_e2, d_std, z_act1)
		+ ChroniclesCatalog.effective_buildable_max(b_flakt, d_std, z_act1)
		+ ChroniclesCatalog.effective_buildable_max(b_shk, d_std, z_act1)
		+ ChroniclesCatalog.effective_buildable_max(b_htnk, d_std, z_act1)
		+ ChroniclesCatalog.effective_buildable_max(b_ttnk, d_std, z_act1)
	)
	var sum_bru_act1 := (
		ChroniclesCatalog.effective_buildable_max(b_e2, d_bru, z_act1)
		+ ChroniclesCatalog.effective_buildable_max(b_flakt, d_bru, z_act1)
		+ ChroniclesCatalog.effective_buildable_max(b_shk, d_bru, z_act1)
		+ ChroniclesCatalog.effective_buildable_max(b_htnk, d_bru, z_act1)
		+ ChroniclesCatalog.effective_buildable_max(b_ttnk, d_bru, z_act1)
	)
	var sum_std_act3 := (
		ChroniclesCatalog.effective_buildable_max(b_e2, d_std, z_act3)
		+ ChroniclesCatalog.effective_buildable_max(b_flakt, d_std, z_act3)
		+ ChroniclesCatalog.effective_buildable_max(b_shk, d_std, z_act3)
		+ ChroniclesCatalog.effective_buildable_max(b_htnk, d_std, z_act3)
		+ ChroniclesCatalog.effective_buildable_max(b_ttnk, d_std, z_act3)
	)
	var sum_bru_act3 := (
		ChroniclesCatalog.effective_buildable_max(b_e2, d_bru, z_act3)
		+ ChroniclesCatalog.effective_buildable_max(b_flakt, d_bru, z_act3)
		+ ChroniclesCatalog.effective_buildable_max(b_shk, d_bru, z_act3)
		+ ChroniclesCatalog.effective_buildable_max(b_htnk, d_bru, z_act3)
		+ ChroniclesCatalog.effective_buildable_max(b_ttnk, d_bru, z_act3)
	)
	check(
		ChroniclesCatalog.effective_buildable_max(b_sentry, d_bru, z_act1) == 0
		and ChroniclesCatalog.effective_buildable_max(b_flak, d_bru, z_act1) == 0
		and ChroniclesCatalog.effective_buildable_max(b_tesla, d_bru, z_act1) == 0
		and ChroniclesCatalog.effective_buildable_max(b_e2, d_bru, z_act1) == 2
		and ChroniclesCatalog.effective_buildable_max(b_flakt, d_bru, z_act1) == 2
		and ChroniclesCatalog.effective_buildable_max(b_shk, d_bru, z_act1) == 1
		and ChroniclesCatalog.effective_buildable_max(b_htnk, d_bru, z_act1) == 1
		and ChroniclesCatalog.effective_buildable_max(b_ttnk, d_bru, z_act1) == 1
		and ChroniclesCatalog.effective_buildable_max(b_htnk, d_bru, z_act4) == 1
		and ChroniclesCatalog.effective_buildable_max(b_ttnk, d_bru, z_act4) == 1
		and sum_std_act1 == 22 and sum_bru_act1 == 7
		and sum_std_act3 == 25 and sum_bru_act3 == 7,
		"brutal 召唤单位总上限按 -70%% 削减（一/二幕 22→7，三/四幕 25→7，单兵种 2/2/1/1/1）",
		[sum_std_act1, sum_bru_act1, sum_std_act3, sum_bru_act3]
	)

	# 2. 第一幕 brutal 实战：全路径禁建防御塔 + 5 类召唤单位招满即拦截 + HUD 禁建状态验证
	ChroniclesProgress.active_difficulty_id = "brutal"
	ChroniclesProgress.active_start_zone_index = 0
	var stage_bru: ChroniclesTpsStage = (load("res://scenes/chronicles_tps_stage.tscn") as PackedScene).instantiate()
	add_child(stage_bru)
	await get_tree().process_frame
	stage_bru.field_scrap = 5000
	var scrap0 := stage_bru.field_scrap

	var p1 := stage_bru.begin_tower_placement_by_key(1)
	var p2 := stage_bru.begin_tower_placement_by_key(2)
	var p3 := stage_bru.begin_tower_placement_by_key(3)
	var ev1 := stage_bru.evaluate_tower_placement("SENTRY", Vector3(-6.0, 0.0, -8.0), Vector3.UP)
	var ev2 := stage_bru.evaluate_tower_placement("FLAK_TOWER", Vector3(6.0, 0.0, -8.0), Vector3.UP)
	var ev3 := stage_bru.evaluate_tower_placement("TESLA_COIL", Vector3(0.0, 0.0, -10.0), Vector3.UP)
	var tb1 := stage_bru.try_build("SENTRY", Vector3(-6.0, 0.0, -8.0))
	var tb2 := stage_bru.try_build_by_key(2, Vector3(6.0, 0.0, -8.0))
	var tb3 := stage_bru.try_build("TESLA_COIL", Vector3(0.0, 0.0, -10.0))
	stage_bru._handle_build_hotkey(1)
	var hotkey_blocked := not stage_bru.is_placing_tower()
	stage_bru.open_build_wheel(false, "tab")
	stage_bru.build_wheel_selected_index = 0 # SENTRY
	var wheel_tower_ok := stage_bru.confirm_build_wheel_selection()
	check(
		not p1 and not p2 and not p3
		and not bool(ev1.get("valid", true)) and "禁止建造防御塔" in str(ev1.get("reason", ""))
		and not bool(ev2.get("valid", true))
		and not bool(ev3.get("valid", true))
		and not tb1 and not tb2 and not tb3
		and hotkey_blocked
		and not wheel_tower_ok
		and not stage_bru.is_placing_tower()
		and stage_bru.player_defenses.is_empty()
		and stage_bru.field_scrap == scrap0,
		"brutal 战场下全路径（快捷键/选点预览/坐标校验/直建/建造轮盘）均彻底禁止建造三类防御塔且不扣补给"
	)

	# 5 类召唤单位依次招满，核对上限（2 / 2 / 1 / 1 / 1）与超编拦截
	var e2_ok1 := stage_bru.try_build("ALLY_E2", Vector3(-6.0, 0.0, 4.0))
	var e2_ok2 := stage_bru.try_build("ALLY_E2", Vector3(-4.0, 0.0, 4.0))
	var e2_blk3 := stage_bru.try_build("ALLY_E2", Vector3(-2.0, 0.0, 4.0))
	var flk_ok1 := stage_bru.try_build("ALLY_FLAKT", Vector3(2.0, 0.0, 4.0))
	var flk_ok2 := stage_bru.try_build("ALLY_FLAKT", Vector3(4.0, 0.0, 4.0))
	var flk_blk3 := stage_bru.try_build("ALLY_FLAKT", Vector3(6.0, 0.0, 4.0))
	var shk_ok1 := stage_bru.try_build("ALLY_SHK", Vector3(-5.0, 0.0, 1.0))
	var shk_blk2 := stage_bru.try_build("ALLY_SHK", Vector3(-3.0, 0.0, 1.0))
	var htk_ok1 := stage_bru.try_build("ALLY_HTNK", Vector3(0.0, 0.0, 0.0))
	var htk_blk2 := stage_bru.try_build("ALLY_HTNK", Vector3(3.0, 0.0, 0.0))
	var ttk_ok1 := stage_bru.try_build("ALLY_TTNK", Vector3(-6.0, 0.0, -2.0))
	var ttk_blk2 := stage_bru.try_build("ALLY_TTNK", Vector3(6.0, 0.0, -2.0))
	check(
		e2_ok1 and e2_ok2 and not e2_blk3
		and flk_ok1 and flk_ok2 and not flk_blk3
		and shk_ok1 and not shk_blk2
		and htk_ok1 and not htk_blk2
		and ttk_ok1 and not ttk_blk2,
		"brutal 第一幕召唤单位实机上限严格生效（动员兵2、防空兵2、磁暴兵1、犀牛1、磁暴坦克1）"
	)

	# 刷新 HUD 并验证右侧建造卡片与建造盘数据源
	stage_bru._update_hud_state(0.05)
	var hud_towers_ok := true
	var hud_unit_caps := {}
	for sc_raw in stage_bru.hud._build_slot_cards:
		var sc: Dictionary = sc_raw
		var sid := str(sc.get("id", ""))
		if sid in ["SENTRY", "FLAK_TOWER", "TESLA_COIL"]:
			var ok_t := bool(sc.get("disabled", false)) and int(sc.get("max", -1)) == 0 and (sc.count_lbl as Label).text == "禁建" and "禁建" in (sc.cost_lbl as Label).text
			var badge_lbl := sc.get("icon_status_lbl", null) as Label
			if not ok_t or badge_lbl == null or not badge_lbl.visible or not ("禁建" in badge_lbl.text):
				hud_towers_ok = false
		elif sid.begins_with("ALLY_"):
			hud_unit_caps[sid] = int(sc.get("max", -1))
	check(
		hud_towers_ok
		and int(hud_unit_caps.get("ALLY_E2", -1)) == 2
		and int(hud_unit_caps.get("ALLY_FLAKT", -1)) == 2
		and int(hud_unit_caps.get("ALLY_SHK", -1)) == 1
		and int(hud_unit_caps.get("ALLY_HTNK", -1)) == 1
		and int(hud_unit_caps.get("ALLY_TTNK", -1)) == 1,
		"brutal 战场 HUD 建造栏正确显示三座防御塔「禁建」角标与文案，且 5 类召唤单位上限实时同步为 2/2/1/1/1",
		[hud_towers_ok, hud_unit_caps]
	)

	# 切到第四幕（boss_arena）验证 tank_cap_override/ttnk_cap_override 同样受 -70% 削减
	stage_bru._load_zone(3, true)
	await get_tree().process_frame
	stage_bru.field_scrap = 5000
	var act4_htnk_max := stage_bru._effective_build_max(b_htnk)
	var act4_ttnk_max := stage_bru._effective_build_max(b_ttnk)
	var act4_sentry_max := stage_bru._effective_build_max(b_sentry)
	var act4_tower_blk := stage_bru.try_build("TESLA_COIL", Vector3(0.0, 0.0, 12.0))
	check(
		act4_htnk_max == 1 and act4_ttnk_max == 1 and act4_sentry_max == 0 and not act4_tower_blk,
		"brutal 第四幕 Boss 战同样禁建防御塔，且犀牛/磁暴坦克覆盖上限也被削减至 1/1",
		[act4_htnk_max, act4_ttnk_max, act4_sentry_max, act4_tower_blk]
	)
	stage_bru.queue_free()
	await get_tree().process_frame

	# 3. 对照组：二档精锐（veteran）仍可正常建造防御塔且召唤单位维持原上限
	ChroniclesProgress.active_difficulty_id = "veteran"
	ChroniclesProgress.active_start_zone_index = 0
	var stage_vet: ChroniclesTpsStage = (load("res://scenes/chronicles_tps_stage.tscn") as PackedScene).instantiate()
	add_child(stage_vet)
	await get_tree().process_frame
	stage_vet.field_scrap = 5000
	var vet_tower_ok := stage_vet.try_build("SENTRY", Vector3(-8.5, 0.0, -10.5))
	var vet_e2_max := stage_vet._effective_build_max(b_e2)
	var vet_htnk_max := stage_vet._effective_build_max(b_htnk)
	check(
		vet_tower_ok and stage_vet.player_defenses.size() == 1 and vet_e2_max == 8 and vet_htnk_max == 2,
		"二档精锐（veteran）不受绝境限制：可正常建造哨戒炮且召唤上限保持 8 / 2"
	)
	stage_vet.queue_free()
	await get_tree().process_frame

	ChroniclesProgress.active_difficulty_id = prev_diff
	ChroniclesProgress.active_start_zone_index = prev_zone
	print("=== FPS 最高难度限制专项回归完成：%d / %d 通过（失败 %d） ===" % [checks - failed, checks, failed])
	get_tree().quit(0 if failed == 0 else 1)
