extends Node

const CursorScript = preload("res://scripts/ui/battle_cursor.gd")
const Ra3Protocols = preload("res://scripts/rules/ra3_soviet_protocols.gd")

var fails := 0
var passes := 0

func verify(cond: bool, msg: String) -> void:
	if cond:
		passes += 1
		print("[PASS] ", msg)
	else:
		fails += 1
		push_error("[FAIL] " + msg)
		print("[FAIL] ", msg)

func _ready() -> void:
	BattleRequest.configure_skirmish("ra2", {
		"country": "GDI (C&C4)",
		"enemy_country": "美国",
		"map_layout": "yr_dryheat",
		"opening": "prebuilt",
		"map_size": 3200,
		"starting_funds": 10000,
		"fog_of_war": false,
		"cnc4_unlock_all_powers": true,
		"auto_w_disabled": true,
	})
	var screen := (load("res://scenes/battle.tscn") as PackedScene).instantiate()
	add_child(screen)
	await get_tree().process_frame
	await get_tree().process_frame
	var sel1 = screen.find_child("Cnc4CrawlerSelector", true, false)
	if sel1 != null:
		sel1.queue_free()
	get_tree().paused = false
	await get_tree().process_frame

	var w = screen.battle
	w.paused = false
	var hud = screen.hud
	verify(w != null and hud != null, "C&C4 战场与 HUD 加载成功")

	# 1. 确保 GDI 爬行者与 T3 科技就绪
	w._place_building("C4GDI_CRAWLER_SUP", "ally", Vector2(1000.0, 1000.0), true, false)
	var launcher = w._place_building("C4GDI_ION_CANNON", "ally", Vector2(1240.0, 1000.0), false, false, true)
	hud._sw_sidebar.refresh()
	verify(launcher.under_construction and not hud._sw_sidebar.buttons.has(Cnc4PlayerPowers.ION_SPEC.id), "离子炮施工期间不可用")
	launcher._process(launcher.build_total / launcher.construction_work_rate() + 0.1)
	verify(not launcher.under_construction, "离子炮完成施工")
	Cnc4Progression.set_tech_tier(w, "ally", 3, false)
	var ally_u = w.spawn_unit("C4GDI_HUNTER", "ally", Vector2(960.0, 1400.0))
	var enemy_u = w.spawn_unit("C4GDI_HUNTER", "enemy", Vector2(1500.0, 1400.0))
	var enemy_b = w._place_building("C4GDI_GUARDIAN", "enemy", Vector2(1560.0, 1450.0), true, false)
	await get_tree().process_frame

	var origin: Vector2 = ally_u.global_position
	var near := origin + Vector2(120, 0)
	var far := origin + Vector2(700, 0)
	for pair in [["dampen", 200.0], ["electrolysis", 100.0], ["stasis_field", 160.0]]:
		var id := "allied_cnc4_" + str(pair[0])
		var area := SupportTargetOverlay.unit_preview(ally_u, id, near, true)
		verify(area.point == near and area.radius == pair[1] and area.valid, "落点及范围 " + id)
		var edge := SupportTargetOverlay.unit_preview(ally_u, id, far, true)
		verify(edge.point == origin + Vector2(320, 0) if pair[0] == "stasis_field" else not edge.valid, "超距处理 " + id)
	var mines := SupportTargetOverlay.unit_preview(ally_u, "allied_cnc4_jugg_mines", far, true)
	verify(mines.parts.size() == 4 and mines.parts[0].pos == origin + Vector2(520,0) and mines.parts[1].radius == 52.0, "四枚地雷按射程截断")
	verify(SupportTargetOverlay.unit_preview(ally_u, "allied_cnc4_lay_mines", near, false).parts.size() == 3, "自身布雷三落点")
	verify(not SupportTargetOverlay.unit_preview(ally_u, "allied_cnc4_satchel", origin, true).valid, "炸药包不能选择自身")
	verify(SupportTargetOverlay.unit_preview(ally_u, "allied_cnc4_jump", origin, true).valid == false, "跃迁过近无效")
	verify(SupportTargetOverlay.unit_preview(ally_u, "allied_cnc4_sprint", near, false).radius == 0.0, "冲刺不显示虚假范围")
	var trooper = w.spawn_unit("C4GDI_TROOPER", "ally", origin + Vector2(40, 80))
	w.select_unit(trooper, false)
	var jump_slot := UnitSkillLayout.find(trooper, "allied_cnc4_jump")
	verify(jump_slot >= 0 and w.request_ability(jump_slot) == -1 and w.cast_slot == jump_slot, "跃迁进入瞄准")
	w.cancel_cast()
	verify(w._range_preview_ability() == null, "取消后清除范围")
	var goal: Vector2 = trooper.global_position + Vector2(140, -30)
	var landing := SupportTargetOverlay.unit_preview(trooper, "allied_cnc4_jump", goal, true)
	verify(landing.valid and w.request_ability(jump_slot) == -1, "重新瞄准可达落点")
	w.confirm_cast(goal)
	verify(trooper.special.has("cnc4_jump") and trooper.special.cnc4_jump.end.is_equal_approx(landing.point) and w.cast_slot < 0, "点击世界坐标、预览和实际跃迁落点一致")
	w.clear_selection()

	# 挂载光标实例用于验证瞄准光标解析
	var cursor = CursorScript.new()
	cursor.battle = w
	add_child(cursor)
	await get_tree().process_frame

	var pbar = hud.find_child("Cnc4PowersBar", true, false)
	verify(pbar != null and pbar.visible, "Cnc4PowersBar 正常显示")
	if pbar != null:
		var btn_rect: Rect2 = pbar.get_global_rect()
		verify(hud.covers_world_pixel(btn_rect.get_center()), "HUD covers_world_pixel 覆盖 Cnc4PowersBar 防止点击穿透")
		verify(pbar.has_meta("ra3_skip"), "Cnc4PowersBar 标记 ra3_skip 避免被 RA3 灰框覆盖")
		var pstyle: StyleBox = pbar.get_theme_stylebox("panel")
		verify(pstyle is StyleBoxTexture and (pstyle as StyleBoxTexture).texture != null, "Cnc4PowersBar 使用正版 C&C4 GDI 原版大框贴图")
		for fname in ["panel_frame.png", "slot_blue.png", "slot_gold.png", "toggle_btn.png", "energy_bolt.png", "energy_bg.png", "energy_fill.png"]:
			verify(ResourceLoader.exists("res://assets/cnc4/gdi/ui/powers_hud/" + fname), "原版 GDI 支援 HUD 贴图存在 " + fname)

	# 2. 全量验证 15 项 C&C4 GDI 支援技能释放时 UI
	for row in Cnc4PlayerPowers.POWERS:
		var pid := str(row.id)
		Cnc4PlayerPowers.side_state(w, "ally")["energy"] = Cnc4PlayerPowers.MAX_ENERGY
		Cnc4PlayerPowers.side_state(w, "ally").get_or_add("cds", {}).erase(pid)
		var pt: Vector2 = ally_u.global_position if str(row.get("target", "")) in ["ally", "ally_unit", "ally_bld"] else enemy_u.global_position
		w.begin_cnc4_power_target(pid)
		await get_tree().process_frame
		verify(w.cnc4_pending_power == pid, "进入瞄准态 " + pid)
		verify(hud.cmd_hint.visible and str(row.name) in hud.cmd_hint_label.text, "HUD 顶部命令横幅显示 " + pid)
		var snap := SupportTargetOverlay.preview_snapshot(w, pt)
		verify(not snap.is_empty() and bool(snap.get("valid", false)) and float(snap.get("radius", 0.0)) > 0.0, "预览快照有效 " + pid)
		var cur_in: String = cursor.resolve(pt)
		var cur_out: String = cursor.resolve(Vector2(-300.0, -300.0))
		verify(cur_in == str(row.get("cursor", "attack")), "合法区域光标匹配 %s -> %s" % [pid, cur_in])
		verify(cur_out == "blocked", "越界区域光标为 blocked " + pid)
		if pid == "SpecialPower_GDI_EMPMineDrop":
			verify((snap.get("sub_points", []) as Array).size() == 5, "EMP 地雷预览含 5 枚落点")
		elif pid == "SpecialPower_GDI_SonicArtillery":
			verify((snap.get("sub_points", []) as Array).size() == 5, "声波火炮预览含 5 个弹着点")
		elif pid == "SpecialPower_GDI_FirehawkStrike":
			verify((snap.get("sub_points", []) as Array).size() == 3, "火鹰空袭预览含 3 个轰炸点")
		elif pid == "SpecialPower_GDI_SupplyDrop":
			verify((snap.get("sub_points", []) as Array).size() == 2, "补给空投预览含 2 个补给箱落点")
		elif pid == "SpecialPower_GDI_RepairZone":
			verify((snap.get("affected_allies", []) as Array).has(ally_u), "维修区域预览高亮友军")
		elif pid == "SpecialPower_GDI_SeismicDisturbance":
			verify((snap.get("affected_enemies", []) as Array).has(enemy_u), "地震冲击波预览高亮敌军")

		# 确认二次点击同一支援按钮可取消瞄准
		if pid == "SpecialPower_GDI_ScoutDrone" and pbar != null:
			var b0: Button = pbar._buttons.get(pid)
			verify(b0 != null and b0.has_theme_stylebox_override("normal"), "瞄准中的支援按钮显示高亮边框")
			b0.pressed.emit()
			verify(w.cnc4_pending_power.is_empty() and not hud.cmd_hint.visible, "二次点击同按钮取消瞄准并隐藏提示条")
			w.begin_cnc4_power_target(pid)

		# 确认释放清空瞄准态
		var ok: bool = w.confirm_cnc4_power_target(pt)
		verify(ok, "经瞄准确认释放成功 " + pid)
		verify(w.cnc4_pending_power.is_empty() and not hud.cmd_hint.visible, "释放后清空瞄准态并隐藏提示条 " + pid)

	verify(Cnc4PlayerPowers.has_active_overlay(w), "释放支援后存在活跃场域/预警 UI")

	# 3. 验证轨道离子炮瞄准 UI 与取消闭环（EA 原版 200 秒满充能，初建不减半）
	var bar = hud._sw_sidebar
	var pid: String = Cnc4PlayerPowers.ION_SPEC.id
	bar.refresh()
	var ion: Button = bar.buttons.get(pid)
	verify(is_instance_valid(ion) and ion.disabled and ion.icon != null and "3:20" in ion.text, "离子炮首次充能 200 秒（3:20）和图标")
	w.select_building(launcher)
	Cnc4PlayerPowers.tick(w, 200.0)
	# 前面的支援打击已结算，给离子炮独立目标。
	enemy_b = w._place_building("C4GDI_GUARDIAN", "enemy", Vector2(2240, 1650), true, false)
	bar.refresh()
	hud._update_sw_live()
	verify(not ion.disabled and "就绪" in ion.text and is_instance_valid(hud._sw_btn) and not hud._sw_btn.disabled, "离子炮侧栏和选中面板同步就绪")
	ion.pressed.emit()
	await get_tree().process_frame
	var ion_snap := SupportTargetOverlay.preview_snapshot(w, enemy_b.global_position)
	verify(not ion_snap.is_empty() and bool(ion_snap.get("valid", false)), "离子炮瞄准预览有效")
	verify((ion_snap.get("affected_enemies", []) as Array).has(enemy_b), "离子炮预览高亮敌方建筑")
	verify(hud.cmd_hint.visible and "轨道离子炮" in hud.cmd_hint_label.text, "离子炮瞄准显示 HUD 顶部横幅")
	verify(cursor.resolve(enemy_b.global_position) == "nuke", "离子炮瞄准光标为 nuke")
	w.cancel_cnc4_power_target()
	verify(w.cnc4_pending_power.is_empty() and not hud.cmd_hint.visible, "离子炮取消瞄准后隐藏横幅")

	hud._sw_btn.pressed.emit()
	verify(w.cnc4_pending_power == pid and w.confirm_cnc4_power_target(enemy_b.global_position), "选中控制中心可发射离子炮")
	bar.refresh()
	hud._update_sw_live()
	verify(ion.disabled and hud._sw_btn.disabled and "3:20" in ion.text and not w.confirm_cnc4_power_target(enemy_b.global_position), "离子炮只发射一次，两入口同步 3:20 冷却")
	Cnc4PlayerPowers.tick(w, 3.0)
	verify(not is_instance_valid(enemy_b) or enemy_b.hp < enemy_b.max_hp, "离子炮锁定后实际命中建筑")
	launcher._die()
	bar.refresh()
	verify(not bar.buttons.has(pid), "控制中心摧毁后移除入口")
	Cnc4PlayerPowers.tick(w, 5.0)
	w._place_building("C4GDI_ION_CANNON", "ally", Vector2(1240, 1000), true, false)
	bar.refresh()
	verify("3:20" in bar.buttons[pid].text, "全部控制中心被毁后重建从 3:20 重新充能")
	Cnc4PlayerPowers.tick(w, 15.0)
	bar.refresh()
	verify("3:05" in bar.buttons[pid].text, "充能 15 秒后剩余 3:05")
	var codec = preload("res://scripts/save/battle_snapshot.gd")
	var saved: Dictionary = bytes_to_var(var_to_bytes(codec.new().capture(w)))
	Cnc4PlayerPowers.tick(w, 10.0)
	codec.new().restore(w, saved)
	if get_tree().paused and w.paused: hud._toggle_pause()
	bar.refresh()
	verify("3:05" in bar.buttons[pid].text, "离子炮存档回读保留充能")

	var extra = w._place_building("C4GDI_ION_CANNON", "ally", Vector2(1750, 1020), true, false)
	var shared: Button = bar.buttons[pid]
	var count_before: int = bar.buttons.size()
	Cnc4PlayerPowers.tick(w, 185.0)
	bar.refresh()
	verify(bar.buttons.size() == count_before and not shared.disabled, "多座控制中心共用一次充能")
	shared.pressed.emit()
	extra._die()
	bar.refresh()
	verify(w.cnc4_pending_power == pid, "尚有控制中心时保留瞄准")
	for source in w.buildings.duplicate():
		if Cnc4PlayerPowers.is_ion_source(source, "ally"):
			source._die()
	bar.refresh()
	verify(w.cnc4_pending_power.is_empty() and not bar.buttons.has(pid), "最后一座控制中心被毁取消瞄准")

	# 4. 验证超武（SpyPlane / ParaDrop）预览快照
	var spy_bld = w._place_building("GAAIRC", "ally", Vector2(700.0, 900.0), true, false)
	if is_instance_valid(spy_bld) and not spy_bld.superweapon.is_empty():
		spy_bld.sw_timer = 0.0
		w.arm_superweapon(spy_bld)
		var sw_snap := SupportTargetOverlay.preview_snapshot(w, Vector2(1400.0, 1400.0))
		verify(not sw_snap.is_empty() and float(sw_snap.get("radius", 0.0)) > 0.0, "空军指挥部战略支援具备有效范围预览快照")
		w.arm_command("")

	# 触发 2D hp_overlay 重绘，确认零脚本报错
	if is_instance_valid(w.hp_overlay):
		w.hp_overlay.queue_redraw()
	await get_tree().process_frame
	await get_tree().process_frame

	# 5. 验证 RA3 机密协议预览快照与光标
	screen.queue_free()
	cursor.queue_free()
	await get_tree().process_frame
	BattleRequest.configure_skirmish("ra2", {
		"country": "苏联 (RA3)",
		"enemy_country": "苏联 (RA3)",
		"map_layout": "yr_dryheat",
		"opening": "prebuilt",
		"map_size": 3200,
		"starting_funds": 10000,
		"fog_of_war": false,
		"auto_w_disabled": true,
	})
	var screen2 := (load("res://scenes/battle.tscn") as PackedScene).instantiate()
	add_child(screen2)
	await get_tree().process_frame
	var w2 = screen2.battle
	var cur2 = CursorScript.new()
	cur2.battle = w2
	add_child(cur2)
	await get_tree().process_frame
	get_tree().paused = false
	w2.paused = false
	verify(Ra3Protocols.unlock(w2, "ally", 2), "解锁 RA3 机密协议节点成功")
	w2.arm_ra3_protocol("kickbacks")
	var psnap := SupportTargetOverlay.preview_snapshot(w2, Vector2(1300.0, 1300.0))
	verify(not psnap.is_empty() and bool(psnap.get("valid", false)) and float(psnap.get("radius", 0.0)) > 0.0, "RA3 机密协议具备有效瞄准预览快照")
	verify(cur2.resolve(Vector2(1300.0, 1300.0)) == "nuke", "RA3 机密协议瞄准光标有效")
	w2.arm_command("")

	# 6. 非无头隔离桌面真机 GPU 下，同步实机验证 Ra3World3DStage 3D 贴地支援瞄准与活跃场域渲染并保留 1 张关键帧
	var out_dir := OS.get_environment("IRON_OUT")
	if DisplayServer.get_name() != "headless" and not out_dir.is_empty():
		screen2.queue_free()
		cur2.queue_free()
		await get_tree().process_frame
		var cfg3 := GameData.skirmish_default_config()
		cfg3.map_layout = "ra3_infinity_isle"
		cfg3.fog_of_war = false
		cfg3.faction = "gdi"
		cfg3["country"] = "GDI (C&C4)"
		cfg3["cnc4_unlock_all_powers"] = true
		cfg3["auto_w_disabled"] = true
		BattleRequest.configure_skirmish(MatchRules.EXTENDED, cfg3)
		var screen3 := (load("res://scenes/battle.tscn") as PackedScene).instantiate()
		add_child(screen3)
		await get_tree().process_frame
		var sel3 = screen3.find_child("Cnc4CrawlerSelector", true, false)
		if sel3 != null:
			sel3.queue_free()
		get_tree().paused = false
		if is_instance_valid(screen3.battle):
			screen3.battle.paused = false
		for _i in 6:
			await get_tree().physics_frame
		var w3 = screen3.battle
		var st3 = w3.stage_3d
		verify(st3 != null and st3.ready_ok, "3D 舞台（Ra3World3DStage）实机就绪")
		if st3 != null and st3.ready_ok:
			var base_pt: Vector2 = preload("res://scripts/world/native_maps.gd").start("ra3_infinity_isle", false)
			var center := base_pt + Vector2(260.0, 180.0)
			st3.set_camera_pose(center, 45.0, 44.0, 62.0)
			Cnc4Progression.set_tech_tier(w3, "ally", 3, false)
			w3._place_building("C4GDI_CRAWLER_SUP", "ally", center + Vector2(-180.0, -80.0), true, false)
			var e1 = w3.spawn_unit("C4GDI_MAMMOTH", "enemy", center + Vector2(40.0, 20.0))
			var e2 = w3.spawn_unit("C4GDI_TITAN", "enemy", center + Vector2(-35.0, 55.0))
			# 先释放一个持续侦察区，再举起声波火炮进入瞄准态，同时验证已释放场域与瞄准预览 UI
			Cnc4PlayerPowers.side_state(w3, "ally")["energy"] = Cnc4PlayerPowers.MAX_ENERGY
			Cnc4PlayerPowers.cast(w3, "ally", "SpecialPower_GDI_ScoutDrone", center + Vector2(-170.0, -40.0))
			Cnc4PlayerPowers.side_state(w3, "ally")["energy"] = Cnc4PlayerPowers.MAX_ENERGY
			w3.begin_cnc4_power_target("SpecialPower_GDI_SonicArtillery")
			var pbar3 = screen3.hud.find_child("Cnc4PowersBar", true, false)
			if pbar3 != null:
				verify(st3._point_over_hud(pbar3.get_global_rect().get_center()), "3D 舞台 _point_over_hud 拦截左上角 Cnc4PowersBar 防止穿透释放")
			for _j in 4:
				await get_tree().process_frame
			var aim_sp: Vector2 = st3.world_2d_to_screen(center + Vector2(15.0, 30.0), 0.1)
			SupportTargetOverlay._test_screen_mouse = aim_sp
			await get_tree().process_frame
			await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_png(out_dir.path_join("support_target_3d_keyframe.png"))
			verify(SupportTargetOverlay.last_3d_aim_drawn, "3D 舞台实际绘制了 C&C4 支援瞄准 UI (skip=%s aim_sp=%s)" % [SupportTargetOverlay.last_3d_skip_reason, str(aim_sp)])
			SupportTargetOverlay._test_screen_mouse = Vector2.INF
			verify(is_instance_valid(e1) and is_instance_valid(e2), "3D 舞台瞄准关键帧渲染完成")

	print("SUMMARY PASS=%d FAIL=%d" % [passes, fails])
	get_tree().quit(0 if fails == 0 else 1)
