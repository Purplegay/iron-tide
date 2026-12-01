extends Node
## 英雄列传 FPS 战术简报加载 SVG（大厅出击 / 局内重开 / 幕间切图）与炉火双货币武器养成体系专项无头回归。

var checks: int = 0
var failures: int = 0

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_run.call_deferred()

func check(ok: bool, desc: String) -> void:
	checks += 1
	if ok:
		return
	failures += 1
	printerr("FAIL: ", desc)

func _run() -> void:
	var tree := get_tree()
	# 保活测试节点，跨过 change_scene_to_packed
	if get_parent() != tree.root:
		reparent(tree.root, false)

	ChroniclesProgress.invalidate_cache()
	if FileAccess.file_exists(ChroniclesProgress.SAVE_PATH):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(ChroniclesProgress.SAVE_PATH))
	ChroniclesProgress.invalidate_cache()
	ChroniclesProgress.active_hero_id = "E2"
	ChroniclesProgress.active_chapter_id = "furnace_ch1_hearth_echo"
	ChroniclesProgress.active_difficulty_id = "standard"
	ChroniclesProgress.active_start_zone_index = 0

	# 1. 验证运行时 SVG 底图已正确导入为 1920x1080 纹理
	var tex := load("res://assets/ui/chronicles_fps_loading.svg") as Texture2D
	check(tex != null and tex.get_width() == 1920 and tex.get_height() == 1080, "FPS 加载底图 SVG 导入正常且为 1920x1080")

	# 2. 准备隔离货币并解锁炉火列传
	MetaProgress.currency["diamonds"] = 20000.0
	MetaProgress.currency["credits"] = 20000.0
	MetaProgress.currency["cores"] = 500.0
	MetaProgress.save()
	check(ChroniclesProgress.unlock_hero("E2"), "成功解锁炉火英雄列传")

	# 3. 验证默认武器零偏差基线
	var def_prof := ChroniclesProgress.equipped_weapon_profile("E2")
	var base_wep: Dictionary = ChroniclesCatalog.hero("E2").get("weapon", {})
	check(
		str(def_prof.get("id", "")) == "ppsh_veteran"
		and int(def_prof.get("mag_size", 0)) == int(base_wep.get("mag_size", 36))
		and is_equal_approx(float(def_prof.get("effective_damage", 0.0)), float(base_wep.get("damage", 24.0)))
		and is_equal_approx(float(def_prof.get("fire_interval", 0.0)), float(base_wep.get("fire_interval", 0.105)))
		and is_equal_approx(float(def_prof.get("headshot_mult", 0.0)), 1.45)
		and is_equal_approx(float(def_prof.get("armor_bonus", -1.0)), 0.0),
		"默认未强化状态武器数值与原版 100% 一致"
	)

	# 4. 打开列传大厅并验证独立「武器养成」页签、双货币按钮与免费切换
	var hub: Control = (load("res://scenes/chronicles_tps.tscn") as PackedScene).instantiate()
	tree.root.add_child(hub)
	await tree.process_frame
	var tab_wep: Button = hub.find_child("HubTab_weapon", true, false)
	var left_wep: Button = hub.find_child("LeftSubTab_E2_weapon", true, false)
	check(tab_wep != null and left_wep != null, "大厅顶栏与左侧英雄子菜单均存在独立「武器养成」入口")
	tab_wep.pressed.emit()
	await tree.process_frame
	check(hub.find_child("HubTabPage_weapon", true, false) != null, "成功切换至独立「武器养成」页签")

	# 4a. 锻造炉心重机枪（1200 军需券 + 35 战略核心）
	var lmg_btn: Button = hub.find_child("WeaponSelect_E2_hearth_lmg", true, false)
	check(lmg_btn != null and lmg_btn.icon != null and not lmg_btn.disabled and lmg_btn.text.contains("军需券 1200") and lmg_btn.text.contains("战略核心 35"), "炉心重机枪锻造按钮带双币图标与精确消耗标注")
	var cr0 := MetaProgress.balance("credits")
	var co0 := MetaProgress.balance("cores")
	lmg_btn.pressed.emit()
	await tree.process_frame
	check(ChroniclesProgress.is_weapon_unlocked("E2", "hearth_lmg") and ChroniclesProgress.equipped_weapon_id("E2") == "hearth_lmg", "锻造炉心重机枪成功并自动装备")
	check(is_equal_approx(cr0 - MetaProgress.balance("credits"), 1200.0) and is_equal_approx(co0 - MetaProgress.balance("cores"), 35.0), "锻造炉心重机枪精确扣除 1200 军需券与 35 战略核心")

	# 4b. 验证切回老兵冲锋步枪标注免费
	var ppsh_btn: Button = hub.find_child("WeaponSelect_E2_ppsh_veteran", true, false)
	check(ppsh_btn != null and ppsh_btn.text.contains("免费") and not ppsh_btn.disabled, "已解锁武器切换按钮明确标注免费")

	# 4c. 锻造龙息穿甲步枪（2200 军需券 + 68 战略核心）
	var therm_btn: Button = hub.find_child("WeaponSelect_E2_dragon_thermite", true, false)
	check(therm_btn != null and therm_btn.icon != null and not therm_btn.disabled and therm_btn.text.contains("军需券 2200") and therm_btn.text.contains("战略核心 68"), "龙息穿甲步枪锻造按钮带双币图标与精确消耗标注")
	var cr1 := MetaProgress.balance("credits")
	var co1 := MetaProgress.balance("cores")
	therm_btn.pressed.emit()
	await tree.process_frame
	check(ChroniclesProgress.is_weapon_unlocked("E2", "dragon_thermite") and ChroniclesProgress.equipped_weapon_id("E2") == "dragon_thermite", "锻造龙息穿甲步枪成功并自动装备")
	check(is_equal_approx(cr1 - MetaProgress.balance("credits"), 2200.0) and is_equal_approx(co1 - MetaProgress.balance("cores"), 68.0), "锻造龙息穿甲步枪精确扣除 2200 军需券与 68 战略核心")

	# 4d. 升级 4 大武器改造部件各 1 级（消耗军需券 + 战略核心）
	var mod_expect := {
		"barrel": [360, 10],
		"receiver": [340, 10],
		"drum": [320, 9],
		"ammo": [420, 12],
	}
	for mid in mod_expect.keys():
		var mbtn: Button = hub.find_child("WeaponMod_E2_" + mid, true, false)
		var exp_arr: Array = mod_expect[mid]
		check(mbtn != null and mbtn.icon != null and not mbtn.disabled, "武器部件按钮 %s 带双货币图标且可升级" % mid)
		var cr_b := MetaProgress.balance("credits")
		var co_b := MetaProgress.balance("cores")
		mbtn.pressed.emit()
		await tree.process_frame
		check(ChroniclesProgress.weapon_mod_level("E2", mid) == 1, "武器部件 %s 成功升至 Lv.1" % mid)
		check(is_equal_approx(cr_b - MetaProgress.balance("credits"), float(exp_arr[0])) and is_equal_approx(co_b - MetaProgress.balance("cores"), float(exp_arr[1])), "武器部件 %s 精确扣除 %d 军需券与 %d 战略核心" % [mid, exp_arr[0], exp_arr[1]])

	# 4e. 清空缓存重读持久化存档，确认武器与 4 项部件零丢失
	ChroniclesProgress.invalidate_cache()
	check(
		ChroniclesProgress.equipped_weapon_id("E2") == "dragon_thermite"
		and ChroniclesProgress.total_weapon_mod_levels("E2") == 4
		and ChroniclesProgress.is_weapon_unlocked("E2", "hearth_lmg"),
		"武器解锁、当前装备与 4 项部件改造等级持久写盘重读一致"
	)

	# 5. 从大厅切回战役页并点击「出击」，验证 FPS 战术简报加载层全流程接入
	var tab_camp: Button = hub.find_child("HubTab_campaign", true, false)
	tab_camp.pressed.emit()
	await tree.process_frame
	var launch_btn: Button = hub.find_child("LaunchChapter_furnace_ch1_hearth_echo", true, false)
	check(launch_btn != null and not launch_btn.disabled, "解锁后大厅出击按钮可用")
	launch_btn.pressed.emit()
	await tree.process_frame

	var overlay := tree.root.get_node_or_null(ChroniclesFpsLoading.NODE_NAME) as ChroniclesFpsLoading
	check(overlay != null and overlay.mode == "stage" and overlay.shown_weapon_id == "dragon_thermite", "点击出击成功弹出 FPS 战术简报加载层并实时展示已装备的龙息穿甲步枪")
	check(overlay != null and overlay.shown_roster.size() >= 8 and not overlay.shown_unit_id.is_empty(), "FPS 加载层已载入本幕真实上场单位花名册并默认展示一个上场单位")
	# 验证 4 幕花名册完整性 + 按钮点击切换 + 4 类模型（hero / vxl / structure / infantry）全部零报错展示
	for z_i in 4:
		var z_ros := ChroniclesFpsLoading.featured_roster(z_i)
		check(z_ros.size() >= 8, "第 %d 幕上场单位展示池包含 >=8 个真实单位（实际 %d）" % [z_i + 1, z_ros.size()])
	check(str((ChroniclesFpsLoading.featured_roster(3)[0] as Dictionary).get("id", "")) == "PRISM_TITAN", "第四幕首推展示单位为巨型真 3D 光棱泰坦 Boss 极昼审裁者")
	if overlay != null:
		var first_uid := overlay.shown_unit_id
		var next_btn: Button = overlay.find_child("ShowcaseNextButton", true, false)
		var prev_btn: Button = overlay.find_child("ShowcasePrevButton", true, false)
		check(next_btn != null and prev_btn != null, "加载界面包含 ◀ / ▶ 上场单位手动切换按钮")
		next_btn.pressed.emit()
		var second_uid := overlay.shown_unit_id
		check(second_uid != first_uid and is_instance_valid(overlay._showcase_actor), "点击 ▶ 成功切换至下一个上场单位并实例化 3D/2x 模型")
		prev_btn.pressed.emit()
		check(overlay.shown_unit_id == first_uid, "点击 ◀ 准确切回原上场单位")
		# 逐类抽查 hero / vxl / structure / infantry 四种模型管线零报错构建
		var seen_kinds := {}
		for _step in overlay.shown_roster.size():
			seen_kinds[overlay._showcase_kind] = is_instance_valid(overlay._showcase_actor)
			overlay.switch_showcase_unit(1)
		check(
			bool(seen_kinds.get("hero", false))
			and bool(seen_kinds.get("vxl", false))
			and bool(seen_kinds.get("structure", false))
			and bool(seen_kinds.get("infantry", false)),
			"本幕上场单位轮播完整覆盖 hero / vxl 3D载具 / structure 3D建筑 / infantry 2x步兵 4 类模型且全部有效构建"
		)
	check(ChroniclesFpsLoading.open_stage(tree) == ERR_BUSY, "加载中重复触发 open_stage 返回 ERR_BUSY 防重入")
	check(tree.paused, "场景加载期间旧界面被安全暂停")

	hub.queue_free()
	for _i in 600:
		if not tree.root.has_node(ChroniclesFpsLoading.NODE_NAME):
			break
		await tree.process_frame

	var stage := tree.current_scene as ChroniclesTpsStage
	check(stage != null and is_instance_valid(stage.player), "异步加载完成并顺利进入真实 ChroniclesTpsStage")
	check(not tree.root.has_node(ChroniclesFpsLoading.NODE_NAME) and not tree.paused, "进入关卡后 FPS 加载层自动清理且解除暂停")

	# 6. 验证龙息穿甲步枪 + 4 项改造真实生效于战斗、铝热灼烧与 HUD 显示
	if stage != null and stage.player != null:
		check(
			stage.player.weapon_id == "dragon_thermite"
			and stage.player.weapon_name == "龙息穿甲步枪"
			and stage.player.weapon_mod_total == 4
			and stage.player.mag_capacity == 28
			and stage.player.effective_damage > 44.0
			and stage.player.weapon_armor_bonus > 0.37
			and stage.player.weapon_headshot_mult > 1.69
			and stage.player.weapon_burn_dps > 0.0,
			"龙息穿甲步枪与 4 项改造参数（弹容 24->28、单发 42×1.07=44.94、穿甲 38%、爆头 1.70×、铝热灼烧）全部真实作用于 TPS 主角"
		)
		stage.step_simulation(0.05)
		check(stage.hud != null and stage.hud.lbl_weapon_name != null and stage.hud.lbl_weapon_name.text == "龙息穿甲步枪 +4", "战斗 HUD 右下角同步显示当前装备武器名与 +4 强化等级")

		# 实射命中敌军验证铝热灼烧挂载与持续扣血（刷在主角身旁无遮挡近距空地）
		var test_enemy := stage.spawn_enemy("MTNK", stage.player.global_position + Vector3(3.2, 0.0, 2.2))
		await tree.physics_frame
		var hp_before := test_enemy.hp
		stage.player.try_fire(test_enemy.get_center_pos())
		var hp_after_shot := test_enemy.hp
		check(hp_after_shot < hp_before and stage.weapon_burns.size() >= 1, "龙息穿甲步枪命中灰熊坦克造成高额穿甲伤害并挂载铝热灼烧")
		for _b in 25:
			stage.step_simulation(0.05)
		check(test_enemy.hp < hp_after_shot, "铝热灼烧随模拟步进持续造成额外灼烧伤害")

		# 7. 验证第一幕 -> 第二幕切图转场自动展示 FPS 战术简报加载层并推进至 100% 后自动关闭
		stage.phase = "zone_extract"
		var ok_tr := stage.trigger_zone_transition()
		var sw_overlay := tree.root.get_node_or_null(ChroniclesFpsLoading.NODE_NAME) as ChroniclesFpsLoading
		check(ok_tr and sw_overlay != null and sw_overlay.mode == "zone_switch" and sw_overlay.target_zone_index == 1, "一→二幕切图自动打开 FPS 战术简报加载层并定位第二幕")
		for _t in 35:
			stage.step_simulation(0.05)
		await tree.process_frame
		check(stage.zone_index == 1 and stage.zone_transitions_done == 1 and not tree.root.has_node(ChroniclesFpsLoading.NODE_NAME), "幕间切图完成后无缝切入第二幕并自动清理加载层")

		# 8. 验证局内重开 _restart_stage() 同样走 FPS 加载层
		stage._restart_stage()
		await tree.process_frame
		var rs_overlay := tree.root.get_node_or_null(ChroniclesFpsLoading.NODE_NAME) as ChroniclesFpsLoading
		check(rs_overlay != null and rs_overlay.mode == "stage", "局内重新挑战成功走 FPS 战术简报加载层")
		for _r in 600:
			if not tree.root.has_node(ChroniclesFpsLoading.NODE_NAME):
				break
			await tree.process_frame
		var stage2 := tree.current_scene as ChroniclesTpsStage
		check(stage2 != null and stage2 != stage and not tree.paused, "局内重开经加载层顺利重建新关卡且无残留")

	print("FPS_LOADING_AND_WEAPON checks=%d failures=%d" % [checks, failures])
	tree.quit(1 if failures > 0 else 0)
