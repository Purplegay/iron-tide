extends Node
## 无头专项回归：英雄列传 FPS/TPS 每关默认磁能反应炉 + 防御塔电量限制 + [8] 扩建电厂 + 断电停火与复电全闭环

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

func run() -> void:
	print("=== 开始验证英雄列传 FPS/TPS 每关默认电厂与防御塔电量限制 ===")
	ChroniclesProgress.invalidate_cache()
	ChroniclesProgress.active_hero_id = "E2"
	ChroniclesProgress.active_chapter_id = "furnace_ch1_hearth_echo"
	ChroniclesProgress.active_difficulty_id = "standard"

	var stage := (load("res://scenes/chronicles_tps_stage.tscn") as PackedScene).instantiate() as ChroniclesTpsStage
	add_child(stage)
	await get_tree().process_frame
	await get_tree().physics_frame

	# 1. 第一幕开局自带 1 座默认磁能反应炉（+150 电），不占防御塔槽位，HUD 实时显示电力
	var pwr0 := stage.get_power_status()
	check(
		stage.player_power_plants.size() == 1
		and stage.player_defenses.is_empty()
		and bool((stage.player_power_plants[0] as ChroniclesPlayerDefense).is_power_plant)
		and bool((stage.player_power_plants[0] as ChroniclesPlayerDefense).is_default_structure)
		and int(pwr0.produced) == 150 and int(pwr0.consumed) == 0 and int(pwr0.available) == 150
		and not bool(pwr0.low_power),
		"第一幕开局自动部署 1 座默认磁能反应炉（+150 电），不占用防御塔计数",
		pwr0
	)
	stage.step_simulation(0.02)
	await get_tree().process_frame
	var rpb := stage.hud.ra2_power_bar
	check(
		stage.hud.lbl_power != null and stage.hud.lbl_power.text.contains("0/150")
		and rpb != null and rpb.vertical
		and is_equal_approx(rpb.produced, 150.0) and is_equal_approx(rpb.drain, 0.0)
		and not rpb.is_low_power()
		and rpb.size.y > 200.0 and rpb.global_position.x < stage.hud.lbl_scrap.global_position.x,
		"HUD 侧栏左侧已挂载 RA2 同款竖直分段电量柱（Ra2PowerBar 贯穿建造栏全高并实时同步 0/150）",
		[stage.hud.lbl_power.text if stage.hud.lbl_power != null else "", rpb.size if rpb != null else Vector2.ZERO, rpb.produced if rpb != null else -1.0]
	)

	# 2. 依次建造哨戒炮(-25)、防空炮(-50)、磁暴线圈(-75) = 150 耗电，精准吃满默认电厂容量
	stage.field_scrap = 2400
	var ok_s1 := stage.try_build("SENTRY", Vector3(-8.5, 0.0, -10.5))
	var pwr1 := stage.get_power_status()
	var ok_f1 := stage.try_build("FLAK_TOWER", Vector3(8.5, 0.0, -10.5))
	var pwr2 := stage.get_power_status()
	var ok_t1 := stage.try_build("TESLA_COIL", Vector3(0.0, 0.0, -12.0))
	var pwr3 := stage.get_power_status()
	check(
		ok_s1 and ok_f1 and ok_t1
		and int(pwr1.consumed) == 25 and int(pwr2.consumed) == 75
		and int(pwr3.consumed) == 150 and int(pwr3.available) == 0 and not bool(pwr3.low_power),
		"哨戒炮(-25) + 防空炮(-50) + 磁暴线圈(-75) 精确消耗 150/150 默认电力并全部正常供电",
		[pwr1, pwr2, pwr3]
	)

	# 3. 电力满载后尝试再建第 2 座哨戒炮：预览入口、合法性校验与直接建造全部按电力不足拦截，不扣补给
	var scrap_full := stage.field_scrap
	var enter_blocked := stage.begin_tower_placement_by_key(1)
	var eval_blocked := stage.evaluate_tower_placement("SENTRY", Vector3(-13.0, 0.0, -10.5), Vector3.UP)
	var build_blocked := stage.try_build("SENTRY", Vector3(-13.0, 0.0, -10.5))
	check(
		not enter_blocked and not stage.is_placing_tower()
		and not bool(eval_blocked.valid) and str(eval_blocked.reason).contains("电力不足")
		and not build_blocked and stage.field_scrap == scrap_full and stage.player_defenses.size() == 3,
		"电量耗尽后禁止超电建造新防御塔（预览/校验/建造三端拦截且不扣补给）",
		[enter_blocked, eval_blocked, build_blocked]
	)

	# 4. 按 [8] 进入磁能反应炉选点放置并扩建第 2 座电厂（+150 -> 总供 300），随后顺利部署第 2 座哨戒炮
	var enter_pp := stage.begin_tower_placement_by_key(8)
	var pp_spot := Vector3(-12.5, 0.0, 5.5)
	var ok_pp := stage.confirm_tower_placement(pp_spot, Vector3.UP)
	var pwr4 := stage.get_power_status()
	var ok_s2 := stage.try_build("SENTRY", Vector3(-13.0, 0.0, -10.5))
	var pwr5 := stage.get_power_status()
	check(
		enter_pp and ok_pp and stage.player_power_plants.size() == 2
		and int(pwr4.produced) == 300 and int(pwr4.available) == 150
		and ok_s2 and stage.player_defenses.size() == 4
		and int(pwr5.consumed) == 175 and int(pwr5.available) == 125,
		"按 [8] 选点扩建磁能反应炉后电网扩容至 300，成功解锁继续部署第 2 座哨戒炮（175/300）",
		[enter_pp, ok_pp, pwr4, ok_s2, pwr5]
	)

	# 5. 摧毁 1 座电厂触发断电（150 < 175）：所有防御塔断电停火、磁暴光球熄灭、HUD 标红断电
	var fired_while_unpowered := [0]
	for df_raw in stage.player_defenses:
		var df := df_raw as ChroniclesPlayerDefense
		df.fired_at_enemy.connect(func(_t, _f, _e, _d, _s, _w): fired_while_unpowered[0] += 1)
	var target_plant := stage.player_power_plants[0] as ChroniclesPlayerDefense
	target_plant.take_damage(9999.0)
	var dummy_enemy := stage.spawn_enemy("E1", Vector3(-8.5, 0.0, -15.0))
	dummy_enemy.max_hp = 600.0
	dummy_enemy.hp = 600.0
	for _i in 25:
		stage.step_simulation(0.05)
	var pwr_low := stage.get_power_status()
	var all_offline := true
	var tesla_orb_off := true
	for df_raw in stage.player_defenses:
		var df := df_raw as ChroniclesPlayerDefense
		if df.powered:
			all_offline = false
		if df.tower_id == "TESLA_COIL" and df.tesla_orb != null and df.tesla_orb.visible:
			tesla_orb_off = false
	check(
		bool(pwr_low.low_power) and int(pwr_low.produced) == 150 and int(pwr_low.consumed) == 175
		and all_offline and tesla_orb_off and fired_while_unpowered[0] == 0
		and stage.hud.lbl_power.text.contains("断电")
		and stage.hud.ra2_power_bar != null and stage.hud.ra2_power_bar.is_low_power()
		and is_equal_approx(stage.hud.ra2_power_bar.produced, 150.0) and is_equal_approx(stage.hud.ra2_power_bar.drain, 175.0),
		"电厂被摧毁导致供电不足时，全部防御塔立即断电停火、磁暴光球熄灭且 RA2 竖直电量柱进入低电闪烁态",
		[pwr_low, all_offline, tesla_orb_off, fired_while_unpowered[0], stage.hud.lbl_power.text]
	)

	# 6. 补建第 2 座电厂恢复供电（300 >= 175）：全塔瞬间复电、磁暴光球重亮并恢复开火
	var ok_recover := stage.try_build("POWER_PLANT", Vector3(11.0, 0.0, 5.5))
	for _i in 20:
		stage.step_simulation(0.05)
	var pwr_ok := stage.get_power_status()
	var all_online := true
	var tesla_orb_on := true
	for df_raw in stage.player_defenses:
		var df := df_raw as ChroniclesPlayerDefense
		if not df.powered:
			all_online = false
		if df.tower_id == "TESLA_COIL" and df.tesla_orb != null and not df.tesla_orb.visible:
			tesla_orb_on = false
	check(
		ok_recover and not bool(pwr_ok.low_power) and int(pwr_ok.produced) == 300
		and all_online and tesla_orb_on and fired_while_unpowered[0] > 0
		and stage.hud.ra2_power_bar != null and not stage.hud.ra2_power_bar.is_low_power()
		and is_equal_approx(stage.hud.ra2_power_bar.produced, 300.0) and is_equal_approx(stage.hud.ra2_power_bar.drain, 175.0),
		"补建磁能反应炉后电网恢复正常，RA2 竖直电量柱同步回绿（175/300），全塔复电开火",
		[ok_recover, pwr_ok, all_online, tesla_orb_on, fired_while_unpowered[0]]
	)
	if is_instance_valid(dummy_enemy):
		dummy_enemy.queue_free()

	# 7. 切入第二幕与第三幕：每一幕都独立自带 1 座默认磁能反应炉（+150 电）
	stage._load_zone(1, true)
	await get_tree().process_frame
	var z1_pwr := stage.get_power_status()
	check(
		stage.zone_id == "frozen_convoy_valley"
		and stage.player_power_plants.size() == 1
		and stage.player_defenses.is_empty()
		and int(z1_pwr.produced) == 150 and int(z1_pwr.consumed) == 0,
		"第二幕《冰封补给谷》自动自带 1 座默认磁能反应炉（+150 电）并清空旧幕电厂",
		[stage.zone_id, stage.player_power_plants.size(), z1_pwr]
	)

	stage._load_zone(2, true)
	await get_tree().process_frame
	var z2_pwr := stage.get_power_status()
	check(
		stage.zone_id == "river_bridgehead"
		and stage.player_power_plants.size() == 1
		and stage.player_defenses.is_empty()
		and int(z2_pwr.produced) == 150 and int(z2_pwr.consumed) == 0,
		"第三幕《冻河桥头堡》自动自带 1 座默认磁能反应炉（+150 电）并清空旧幕电厂",
		[stage.zone_id, stage.player_power_plants.size(), z2_pwr]
	)

	stage.queue_free()
	print("=== 电量限制与默认电厂专项回归完成：%d / %d 通过（失败 %d） ===" % [checks - failed, checks, failed])
	get_tree().quit(0 if failed == 0 else 1)
