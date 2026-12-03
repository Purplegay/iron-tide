extends Node

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	await get_tree().process_frame
	var out_dir := OS.get_environment("IRON_OUT")
	if out_dir.is_empty():
		out_dir = "C:/Users/admin/IronTide/refs/cnc4-gdi/visual-check-combat"
	DirAccess.make_dir_recursive_absolute(out_dir)

	HouseColor.set_player("yellow")
	BattleRequest.configure_skirmish("iron_tide", {
		"country": "GDI (C&C4)",
		"enemy_country": "GDI (C&C4)",
		"map_layout": "ra3_infinity_isle" if OS.get_environment("IRON_CAPTURE_MODE")=="mining_ra3" else "coast",
		"map_size": 3200,
		"starting_funds": 25000,
		"opening": "prebuilt",
		"fog_of_war": false,
	})
	var screen = load("res://scenes/battle.tscn").instantiate()
	add_child(screen)
	await get_tree().process_frame
	await get_tree().process_frame
	await get_tree().process_frame

	var w = screen.battle
	var hud = screen.hud
	if OS.get_environment("IRON_CAPTURE_MODE") == "materials":
		var chooser = screen.overlay_layer.get_node_or_null("Cnc4CrawlerSelector")
		if chooser != null: chooser._choose("offense")
		elif w.needs_cnc4_crawler_selection(): w.choose_cnc4_crawler_class("offense")
		for frame in 5: await get_tree().process_frame
		var home = w.buildings.filter(func(b): return b.side == "ally" and b.building_id == "C4GDI_CRAWLER")[0]
		var center: Vector2 = home.global_position + Vector2(310, 310)
		var group := []
		for id in ["ARCHANGEL", "KODIAK", "ORCA", "ARMADILLO", "RHINO", "REFRACTOR", "MASTODON", "MCV_DEF", "HAMMERHEAD"]:
			var pos := Vector2(group.size() % 3 - 1, floori(group.size() / 3.0) - 1) * Vector2(155, 130)
			var unit = w.spawn_unit("C4GDI_" + id, "ally", center + pos.rotated(PI / 4.0))
			unit.order_stop()
			group.append(unit)
		w.center_on(center)
		w.camera.zoom = Iso.cam_zoom(1.65)
		for frame in 18: await get_tree().process_frame
		var errors := 0
		for phase in 3:
			var upgrades: Dictionary = Cnc4Progression.Commander.side_state(w, "ally").get_or_add("upgrades", {})
			for key in ["Upgrade_GDIDefenseDozerBlades", "Upgrade_RefractionArmor"]:
				if phase == 1: upgrades[key] = true
				else: upgrades.erase(key)
			for u in group:
				Cnc4Progression.apply_to_unit(u)
				u.hp = u.max_hp * (0.32 if phase == 1 else 1.0)
			for frame in 22: await get_tree().process_frame
			for i in [3, 4, 5]:
				var key := "REFRACTION_ARMOR" if i == 5 else "UPG_SHIELD_FX"
				if group[i]._ra3_model.parts[key].visible != (phase == 1): errors += 1
			for i in [6, 7, 8]:
				if group[i]._ra3_model._cnc4_dmg_active != (phase == 1): errors += 1
			await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_png(out_dir + "/materials%d.png" % phase)
		var kodiak = group[1]._ra3_model
		if kodiak.turret_bones.size() != 6: errors += 1
		var builds := []
		var yard: Vector2 = home.global_position + Vector2(120, -200)
		for bid in ["C4GDI_BUNKER", "C4GDI_TUNNEL", "C4GDI_SKYSTRIKE"]:
			var b = w._place_building(bid, "ally", yard + Vector2(120, 120) * builds.size(), false, false, true)
			b.build_total = 900.0
			b.build_elapsed = 450.0
			builds.append(b)
		w.center_on(yard + Vector2(120, 120))
		for phase in 2:
			for b in builds:
				b.under_construction = phase == 0
				b.build_elapsed = 450.0 if phase == 0 else 900.0
			for frame in 12: await get_tree().process_frame
			for b in builds:
				var model = b._cnc4_model
				if not model.source.has("has_build_layer"): errors += 1
				for part in model._mesh_entries:
					var expected := str(part.name).begins_with("BUILD.") == (phase == 0) and int(part.tier) <= int(model._tech_tier)
					if part.node.visible != expected: errors += 1
			await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_png(out_dir + "/build%d.png" % phase)
		var death = load("res://scripts/units/cnc4_unit_model.gd").new()
		death.actor = group[0]
		death._build("death_")
		if not str(death.source.meshes[0].name).begins_with("GUAIRCRAFTD_R."): errors += 1
		death.free()
		print("MATERIAL_TRANSITIONS FAIL=", errors)
		get_tree().quit(int(errors > 0))
		return

	if OS.get_environment("IRON_CAPTURE_MODE") in ["mining","mining_ra3"]:
		var selector = screen.overlay_layer.get_node_or_null("Cnc4CrawlerSelector")
		if selector != null: selector._choose("offense")
		elif w.needs_cnc4_crawler_selection(): w.choose_cnc4_crawler_class("offense")
		var mining = Cnc4Progression.Mining
		var site: Vector2 = mining.expansion_site({"battle":w,"house_id":"ally","base_center":w.player_start()})
		if not site.is_finite():
			get_tree().quit(1)
			return
		var b = w._place_building(mining.STATION,"ally",site,true,true)
		w.center_on(site.lerp(mining.target(w,site).global_position,0.5))
		w.camera.zoom = Iso.cam_zoom(1.65)
		hud.select_prod_tab("building")
		for frame in 14: await get_tree().process_frame
		b.special.erase("cnc4_mining")
		mining.tick_station(b,2.82)
		b.set_process(false)
		for frame in 8: await get_tree().process_frame
		var drone = b.get_node_or_null("MiningDrone")
		print("MINING_VIEW ",site," ",b.special.cnc4_mining," drone ",drone," visible ",drone.model.visible if drone else false)
		get_viewport().get_texture().get_image().save_png(out_dir+"/"+OS.get_environment("IRON_CAPTURE_MODE")+".png")
		get_tree().quit(0)
		return
	if OS.get_environment("IRON_CAPTURE_MODE") == "supplies_death":
		var selector = screen.overlay_layer.get_node_or_null("Cnc4CrawlerSelector")
		if selector != null: selector._choose("offense")
		elif w.needs_cnc4_crawler_selection(): w.choose_cnc4_crawler_class("offense")
		var origin := Vector2(1580,1580)
		w.center_on(origin)
		w.camera.zoom = Iso.cam_zoom(1.6)
		var mast = w.spawn_unit("C4GDI_MASTODON","ally",origin+Vector2(80,-80))
		var state := Cnc4Progression._root(w)
		var supply = preload("res://scripts/rules/cnc4_supplies.gd")
		supply.tick(w,state,0.25)
		var idx := 0
		for kind in ["green","blue","equipment","veterancy"]:
			state.supply_ground.drops.append({"kind":kind,"pos":origin+Vector2.ONE*(idx*68.0-128.0)+Vector2(-50,50)})
			idx += 1
		supply.tick(w,state,0.25)
		for frame in 8: await get_tree().process_frame
		mast._die()
		for frame in 10: await get_tree().process_frame
		get_viewport().get_texture().get_image().save_png(out_dir+"/supplies_death.png")
		print("CNC4_SUPPLY_VIEWS ",w.get_node("Cnc4SupplyDisplay").views.keys())
		get_tree().quit(0)
		return
	if OS.get_environment("IRON_CAPTURE_MODE") == "talon_rocket":
		await _capture_talon_rocket(screen, w, out_dir)
		get_tree().quit(0)
		return
	if OS.get_environment("IRON_CAPTURE_MODE") == "refract_q_fx":
		await _capture_refract_q_fx(screen, w, out_dir)
		get_tree().quit(0)
		return
	if OS.get_environment("IRON_CAPTURE_MODE") == "commando_dual":
		await _capture_commando_dual(screen, w, out_dir)
		get_tree().quit(0)
		return
	if OS.get_environment("IRON_CAPTURE_MODE") == "sonic_and_muzzles":
		await _capture_sonic_and_muzzles(screen, w, out_dir)
		get_tree().quit(0)
		return
	if OS.get_environment("IRON_CAPTURE_MODE") == "crawler_turrets":
		await _capture_crawler_turrets(screen, w, out_dir)
		get_tree().quit(0)
		return

	# 截屏 1：开局 C&C4 三系爬行者选择覆盖层面板（验证有头自动弹出、图标、中文说明与按钮排版）
	var selector = screen.overlay_layer.get_node_or_null("Cnc4CrawlerSelector")
	print("CNC4_SELECTOR_VISIBLE=", selector != null and selector.visible)
	await get_tree().process_frame
	var img_ui: Image = get_viewport().get_texture().get_image()
	img_ui.save_png(out_dir + "/gdi_crawler_selector_ui.png")

	# 点击选择进攻爬行者（关闭面板并触发轨道空降）
	if selector != null:
		selector._choose("offense")
	elif w.needs_cnc4_crawler_selection():
		w.choose_cnc4_crawler_class("offense")
	await get_tree().process_frame
	await get_tree().process_frame

	var crawler = w.buildings.filter(func(b): return b.side == "ally" and b.building_id == "C4GDI_CRAWLER")[0]
	var origin: Vector2 = crawler.global_position

	# 同屏摆放：进攻爬行者 + 防御爬行者 + 支援爬行者 + 支援悬浮母舰 + 守护者/导弹塔 + 全套战斗单位
	var crawler_def = w._place_building("C4GDI_CRAWLER_DEF", "ally", origin + Vector2(-240, 120), true)
	var crawler_sup = w._place_building("C4GDI_CRAWLER_SUP", "ally", origin + Vector2(-190, -145), true)
	var guardian = w._place_building("C4GDI_GUARDIAN", "ally", origin + Vector2(150, 95), true)
	var missile = w._place_building("C4GDI_MISSILE", "ally", origin + Vector2(-95, 195), true)
	var u_mcv_sup = w.spawn_unit("C4GDI_MCV_SUP", "ally", origin + Vector2(115, -135))
	var u_hunter = w.spawn_unit("C4GDI_HUNTER", "ally", origin + Vector2(-20, 140))
	var u_titan = w.spawn_unit("C4GDI_TITAN", "ally", origin + Vector2(120, 165))
	var u_orca = w.spawn_unit("C4GDI_ORCA", "ally", origin + Vector2(210, -55))
	var target_tank = w.spawn_unit("C4GDI_TITAN", "enemy", origin + Vector2(315, 45))
	target_tank.max_hp = 5000.0
	target_tank.hp = 5000.0
	target_tank.order_stop()
	var enemy_hunter = w.spawn_unit("C4GDI_HUNTER", "enemy", origin + Vector2(305, 130))
	enemy_hunter.max_hp = 5000.0
	enemy_hunter.hp = 5000.0
	enemy_hunter.order_stop()
	var enemy_guardian = w._place_building("C4GDI_GUARDIAN", "enemy", origin + Vector2(335, -45), true)
	enemy_guardian.max_hp = 5000.0
	enemy_guardian.hp = 5000.0

	var outline_cls = preload("res://scripts/ui/unit_selection_outline.gd")
	enemy_guardian.set_meta(outline_cls.ATTACK_META, true)
	guardian.set_meta(outline_cls.FRIEND_META, true)
	u_titan.selected = true
	u_hunter.selected = true

	u_hunter.order_move(origin + Vector2(75, 150))
	u_orca.order_move(origin + Vector2(250, -25))
	guardian.attack_target = target_tank
	missile.attack_target = target_tank
	u_titan.attack_target = target_tank
	crawler_sup.attack_target = enemy_guardian

	w.center_on(origin + Vector2(35, 35))
	hud.select_prod_tab("vehicle")

	for i in range(44):
		await get_tree().process_frame

	# 同步触发：泰坦 Mk.II Q 双联过载激光 + 猎手坦克 Q 超载穿甲 3D FXGDICANNON + 区域装甲兵 3D 磁轨炮弹与 E 喷气跃迁 + 奥卡/支援/导弹塔 3D 导弹！
	Cnc4GdiAbilities.use(u_titan, "allied_cnc4_twin_laser")
	Cnc4GdiAbilities.use(u_hunter, "allied_cnc4_overcharge")
	u_titan.attack_target = target_tank
	u_titan._fire_shot(target_tank)
	u_hunter.attack_target = enemy_hunter
	u_hunter._fire_shot(enemy_hunter)
	guardian.attack_target = target_tank
	guardian._fire()
	missile.attack_target = target_tank
	missile._fire()
	crawler_sup.attack_target = enemy_guardian
	crawler_sup._fire()
	Cnc4GdiFx.spawn_heal_pulse(crawler_def.global_position, 250.0, false)
	Cnc4GdiFx.spawn_heal_pulse(u_mcv_sup.global_position, 260.0, true)
	var troopers = w.units.filter(func(u): return u.side == "ally" and u.unit_id == "C4GDI_TROOPER")
	for ti in troopers.size():
		var tr = troopers[ti]
		tr.attack_target = target_tank
		tr._fire_shot(target_tank)
		if ti == 0:
			Cnc4GdiAbilities.use(tr, "allied_cnc4_jump", tr.global_position + Vector2(130, -30))

	# 推进 3 帧让步兵/猎手飞行弹丸在空中清晰呈现 + 泰坦激光处于最亮峰值
	for j in range(3):
		await get_tree().process_frame

	var vt = w.get_node_or_null("VehicleTracks")
	if vt != null and vt.has_method("_refresh_batches"):
		vt._refresh_batches()
	print("CNC4_TRACK_MARKS=", vt.marks.size() if vt != null else 0)

	var img: Image = get_viewport().get_texture().get_image()
	img.save_png(out_dir + "/gdi_combat_fx_anim.png")

	# 截屏 3：专项验证车轮行走（猎手 + 防御移动爬行者）、爬行者展开中（DPLY -> UT1）与车厂开门（BLDA）
	var mcv_def_move = w.spawn_unit("C4GDI_MCV_DEF", "ally", origin + Vector2(-95, -45))
	var hunter_move = w.spawn_unit("C4GDI_HUNTER", "ally", origin + Vector2(30, -25))
	var mcv_deploying = w.spawn_unit("C4GDI_MCV", "ally", origin + Vector2(150, -35))
	mcv_def_move.order_move(origin + Vector2(-10, -10))
	hunter_move.order_move(origin + Vector2(145, 25))
	w.deploy_construction_vehicle(mcv_deploying) # 触发阶段 1 DPLY 趴下变形
	if crawler._cnc4_model != null:
		crawler._cnc4_model.trigger_door_open(false) # 触发阶段 1 BLDA 机库大门开启
	if crawler_def._cnc4_model != null:
		crawler_def._cnc4_model.trigger_buildup() # 触发 UT1 展墙升塔动画
	w.center_on(origin + Vector2(20, 20))
	for k in range(18):
		await get_tree().process_frame
	print("CNC4_ANIM_STATES mcv_dply=", mcv_deploying._ra3_model.clip_name if is_instance_valid(mcv_deploying) and mcv_deploying._ra3_model != null else "swapped",
		" crawler_door=", crawler._cnc4_model._clip_name if crawler._cnc4_model != null else "",
		" crawler_def_ut1=", crawler_def._cnc4_model._clip_name if crawler_def._cnc4_model != null else "",
		" hunter_wheel=", snappedf(hunter_move._ra3_model._cnc4_wheel_angle, 0.01) if hunter_move._ra3_model != null else 0.0)
	var img_anim: Image = get_viewport().get_texture().get_image()
	img_anim.save_png(out_dir + "/gdi_wheels_door_deploy.png")

	# 继续推进让 mcv_deploying 完成阶段 1 DPLY 自动切换成展开态基地并进入阶段 2 UT1
	for k2 in range(45):
		await get_tree().process_frame
	var deployed_cnt: int = w.buildings.filter(func(b): return b.side == "ally" and b.building_id == "C4GDI_CRAWLER").size()
	print("CNC4_TWO_STAGE_DEPLOY_BUILDINGS=", deployed_cnt)

	# 截屏 4：专项验证受损破损贴图 (*_DMG / GUVehicleV_D + 3D 受损火光 + 烟火)、3D 物理残骸碎片 (Cnc4Wreck3D)、防御塔地下裁切建造 (BLDA) 与死亡动画
	var dmg_titan = w.spawn_unit("C4GDI_TITAN", "ally", origin + Vector2(-45, 110))
	dmg_titan.hp = dmg_titan.max_hp * 0.22
	var dmg_hunter = w.spawn_unit("C4GDI_HUNTER", "ally", origin + Vector2(-105, 115))
	dmg_hunter.hp = dmg_hunter.max_hp * 0.28
	var dying_titan = w.spawn_unit("C4GDI_TITAN", "enemy", origin + Vector2(85, 115))
	var dying_hunter = w.spawn_unit("C4GDI_HUNTER", "enemy", origin + Vector2(140, 145))
	var dying_trooper = w.spawn_unit("C4GDI_TROOPER", "enemy", origin + Vector2(15, 130))
	var dying_orca = w.spawn_unit("C4GDI_ORCA", "enemy", origin + Vector2(145, 45))
	var dying_turret = w._place_building("C4GDI_GUARDIAN", "enemy", origin + Vector2(195, 110), true)
	var building_turret = w._place_building("C4GDI_GUARDIAN", "ally", origin + Vector2(-150, 80), true)
	if building_turret._cnc4_model != null:
		building_turret._cnc4_model.trigger_buildup()
	w.center_on(origin + Vector2(40, 95))
	for d0 in range(6):
		await get_tree().process_frame
	dying_titan._die()
	dying_hunter._die()
	dying_trooper._die()
	dying_orca._die()
	dying_turret._die()
	for d1 in range(18):
		await get_tree().process_frame
	var fx_layer := Cnc4GdiFx._layer()
	var wrecks_3d := get_tree().get_nodes_in_group("cnc4_wrecks_3d").size()
	print("CNC4_DEATH_NODES_ACTIVE=", fx_layer.get_child_count() if fx_layer != null else 0, " WRECKS_3D=", wrecks_3d)
	var img_die: Image = get_viewport().get_texture().get_image()
	img_die.save_png(out_dir + "/gdi_damage_death_fx.png")

	# 截屏 5：MCV 展开 3D 幽灵预览 + 4x3 原版占地网格 + 维修/建造光环预览 + MISS 飘字展示
	var preview_mcv = w.spawn_unit("C4GDI_MCV_SUP", "ally", origin + Vector2(-260, -180))
	var preview_site := origin + Vector2(-180, -180)
	w.selected_units = [preview_mcv]
	preview_mcv.selected = true
	w.preview_override = preview_site
	w.arm_command("mcv_site")
	w.rotate_build_facing(1) # 演示按 R 旋转 90° 后 3D 预览、格网与正面出兵箭头联动
	w.center_on(preview_site)
	Cnc4GdiFx.spawn_miss_popup(preview_site + Vector2(120, -40))
	for p0 in range(10):
		w.queue_redraw()
		await get_tree().process_frame
	var img_prev: Image = get_viewport().get_texture().get_image()
	img_prev.save_png(out_dir + "/gdi_mcv_deploy_preview.png")
	print("CNC4_MCV_PREVIEW_SAVED ok=", w.mcv_site(preview_site).ok)

	# 截屏 6：专项验证基地轨道空降降落、爬行者 UT1 展开中段、基地造兵工坊蓝光/焊花/开门、防御塔 BLDA 拔地而起 + 远程构建光束
	w.arm_command("")
	w.preview_override = Vector2.INF
	var stage_center := origin + Vector2(-560, -180)
	var b_drop = w._place_building("C4GDI_CRAWLER", "ally", stage_center + Vector2(-190, -40), true, false, false, 0)
	var b_unpack = w._place_building("C4GDI_CRAWLER_DEF", "ally", stage_center + Vector2(0, 20), true, false, false, 1)
	var b_shield = w._place_building("C4GDI_CRAWLER_DEF", "ally", stage_center + Vector2(-210, 125), true, false, false, 2)
	var b_prod = w._place_building("C4GDI_CRAWLER_SUP", "ally", stage_center + Vector2(210, -30), true, false, false, 3)
	var t_guard = w._place_building("C4GDI_GUARDIAN", "ally", stage_center + Vector2(-70, 145), true)
	var t_msl = w._place_building("C4GDI_MISSILE", "ally", stage_center + Vector2(115, 140), true)
	b_drop.start_cnc4_orbital_drop("offense")
	Cnc4GdiFx.spawn_crawler_drop_pod(b_drop.global_position, "offense", true)
	b_unpack.start_cnc4_unpack(false)
	b_shield.receive_hit(120.0, "cannon") # 触发 3D FXSHIELDLARGEB 蓝白护盾受击闪光与护盾条
	b_prod.enqueue("C4GDI_ORCA")
	if b_prod._cnc4_model != null:
		b_prod._cnc4_model.trigger_door_open(false)
	t_guard.start_cnc4_unpack(false)
	t_msl.start_cnc4_unpack(false)
	Cnc4GdiFx.spawn_build_beam(b_unpack.global_position, t_guard.global_position)
	Cnc4GdiFx.spawn_build_beam(b_unpack.global_position, t_msl.global_position)
	w.center_on(stage_center + Vector2(0, 35))
	for b0 in range(14):
		await get_tree().process_frame
	var dp_cnt := get_tree().get_nodes_in_group("cnc4_droppods_3d").size()
	print("CNC4_BUILD_ANIM_STATE drop_left=", snappedf(b_drop._cnc4_model._drop_left, 0.01) if b_drop._cnc4_model != null else -1.0,
		" droppod3d=", dp_cnt,
		" shield_vis=", b_shield._cnc4_model.shield_mesh_node.visible if (b_shield._cnc4_model != null and b_shield._cnc4_model.shield_mesh_node != null) else false,
		" unpack_clip=", b_unpack._cnc4_model._clip_name if b_unpack._cnc4_model != null else "",
		" prod_on=", b_prod.is_cnc4_producing(),
		" guard_clip=", t_guard._cnc4_model._clip_name if t_guard._cnc4_model != null else "",
		" msl_clip=", t_msl._cnc4_model._clip_name if t_msl._cnc4_model != null else "")
	var img_build: Image = get_viewport().get_texture().get_image()
	img_build.save_png(out_dir + "/gdi_base_build_anim.png")

	print("CNC4_GDI_COMBAT_SAVED ", out_dir)
	get_tree().quit(0)

func _capture_talon_rocket(screen, w, out_dir: String) -> void:
	var selector = screen.overlay_layer.get_node_or_null("Cnc4CrawlerSelector")
	if selector != null:
		selector._choose("offense")
	elif w.needs_cnc4_crawler_selection():
		w.choose_cnc4_crawler_class("offense")
	for _i in 3:
		await get_tree().process_frame
	var crawler = w.buildings.filter(func(b): return b.side == "ally" and b.building_id == "C4GDI_CRAWLER")[0]
	var base: Vector2 = crawler.global_position + Vector2(-40, 180)
	var up_world := Vector2(1.0, -1.0).normalized()
	var right_world := Vector2(1.0, 1.0).normalized()
	var tal1 = w.spawn_unit("C4GDI_TALON", "ally", base - right_world * 60.0)
	var tal2 = w.spawn_unit("C4GDI_TALON", "ally", base + right_world * 60.0)
	tal2.veteran_level = 2
	var enemy = w.spawn_unit("C4GDI_MAMMOTH", "enemy", base + up_world * 240.0)
	enemy.max_hp = 9999.0
	enemy.hp = 9999.0
	enemy.order_stop()
	var away_ang := (-up_world).angle()
	tal1.hull_angle = away_ang
	tal1.turret_angle = away_ang
	tal2.hull_angle = away_ang
	tal2.turret_angle = away_ang
	tal1.selected = true
	tal2.selected = true
	tal1.order_target(enemy, false, false)
	tal2.order_target(enemy, false, false)
	w.center_on(base + up_world * 105.0)
	if w.get("camera") != null:
		w.camera.zoom = Iso.cam_zoom(2.0)
	var captured := false
	for frame in range(220):
		await get_tree().physics_frame
		await get_tree().process_frame
		var rockets := []
		for p in w.projectiles_root.get_children():
			if is_instance_valid(p) and str(p.get("cnc4_fx")) == "orca_rocket":
				var d: float = minf(p.global_position.distance_to(tal1.global_position), p.global_position.distance_to(tal2.global_position))
				if d >= 60.0 and d <= 175.0:
					rockets.append(p)
		if rockets.size() >= 2:
			var err1 := rad_to_deg(absf(angle_difference(tal1.hull_angle, (enemy.global_position - tal1.global_position).angle())))
			var err2 := rad_to_deg(absf(angle_difference(tal2.hull_angle, (enemy.global_position - tal2.global_position).angle())))
			print("TALON_CAPTURED frame=%d rockets=%d err1=%.1fdeg err2=%.1fdeg" % [frame, rockets.size(), err1, err2])
			for _k in 2:
				await get_tree().process_frame
			var img: Image = get_viewport().get_texture().get_image()
			var rect := Rect2i(int(img.get_width() * 0.24), int(img.get_height() * 0.08), int(img.get_width() * 0.52), int(img.get_height() * 0.78))
			img.get_region(rect).save_png(out_dir + "/talon_missile_closeup.png")
			captured = true
			break
	if not captured:
		var err1 := rad_to_deg(absf(angle_difference(tal1.hull_angle, (enemy.global_position - tal1.global_position).angle())))
		print("TALON_TIMEOUT err1=%.1fdeg" % err1)
		get_viewport().get_texture().get_image().save_png(out_dir + "/talon_missile_closeup.png")

func _capture_refract_q_fx(screen, w, out_dir: String) -> void:
	var selector = screen.overlay_layer.get_node_or_null("Cnc4CrawlerSelector")
	if selector != null:
		selector._choose("offense")
	elif w.needs_cnc4_crawler_selection():
		w.choose_cnc4_crawler_class("offense")
	for _i in 4:
		await get_tree().process_frame
	var crawler = w.buildings.filter(func(b): return b.side == "ally" and b.building_id == "C4GDI_CRAWLER")[0]
	var base: Vector2 = crawler.global_position + Vector2(120, 220)
	var right_w := Vector2(1.0, 1.0).normalized()
	var up_w := Vector2(1.0, -1.0).normalized()
	var ref_u = w.spawn_unit("C4GDI_REFRACTOR", "ally", base - right_w * 95.0)
	var mam_u = w.spawn_unit("C4GDI_MAMMOTH", "ally", base + right_w * 95.0)
	var enemy_u = w.spawn_unit("C4GDI_HUNTER", "enemy", base + up_w * 155.0 - right_w * 40.0)
	enemy_u.max_hp = 5000.0
	enemy_u.hp = 5000.0
	enemy_u.order_stop()
	ref_u.hull_angle = 0.0
	mam_u.hull_angle = 0.0
	ref_u.selected = true
	w.center_on(base + up_w * 35.0)
	if w.get("camera") != null:
		w.camera.zoom = Iso.cam_zoom(2.0)
	for _f in 10:
		await get_tree().process_frame
	BattleRequest.skirmish_config["cnc4_legacy_commands"] = false
	Cnc4Progression.Commander.side_state(w,"ally").get_or_add("upgrades", {})["Upgrade_RefractionArmor"] = true
	ref_u.hull_angle = ref_u.global_position.angle_to_point(enemy_u.global_position)
	Cnc4Progression.apply_to_unit(ref_u)
	if not Cnc4GdiAbilities.use(ref_u, "allied_cnc4_refract_shield"):
		push_error("Native refraction activation failed")
	for _f2 in 24:
		await get_tree().process_frame
	ref_u.hull_angle = ref_u.global_position.angle_to_point(enemy_u.global_position)
	ref_u._cd_timer = 0.0
	ref_u.special.erase("cnc4_preattack")
	ref_u.receive_hit(110.0, "cannon", {}, enemy_u, "AP")
	for _f3 in 3:
		await get_tree().process_frame
	var img: Image = get_viewport().get_texture().get_image()
	var rect := Rect2i(int(img.get_width() * 0.08), int(img.get_height() * 0.10), int(img.get_width() * 0.84), int(img.get_height() * 0.74))
	img.get_region(rect).save_png(out_dir + "/refract_q_shield_closeup.png")
	print("REFRACT_Q_CAPTURED shield_ref=", ref_u._ra3_model._cnc4_shield_mesh.visible if (ref_u._ra3_model != null and ref_u._ra3_model._cnc4_shield_mesh != null) else false,
		" shield_mam=", mam_u._ra3_model._cnc4_shield_mesh.visible if (mam_u._ra3_model != null and mam_u._ra3_model._cnc4_shield_mesh != null) else false)

func _capture_commando_dual(screen, w, out_dir: String) -> void:
	var selector = screen.overlay_layer.get_node_or_null("Cnc4CrawlerSelector")
	if selector != null:
		selector._choose("offense")
	elif w.needs_cnc4_crawler_selection():
		w.choose_cnc4_crawler_class("offense")
	for _i in 4:
		await get_tree().process_frame
	var crawler = w.buildings.filter(func(b): return b.side == "ally" and b.building_id == "C4GDI_CRAWLER")[0]
	var base: Vector2 = crawler.global_position + Vector2(90, 210)
	var right_w := Vector2(1.0, 1.0).normalized()
	var up_w := Vector2(1.0, -1.0).normalized()
	var t1 = w.spawn_unit("C4GDI_TROOPER", "ally", base - right_w * 115.0)
	var t2 = w.spawn_unit("C4GDI_TROOPER", "ally", base - right_w * 45.0)
	var c1 = w.spawn_unit("C4GDI_COMMANDO", "ally", base + right_w * 35.0)
	var c2 = w.spawn_unit("C4GDI_COMMANDO", "ally", base + right_w * 110.0)
	var enemy_t = w.spawn_unit("C4GDI_MAMMOTH", "enemy", base - up_w * 200.0 + right_w * 55.0)
	enemy_t.max_hp = 9999.0
	enemy_t.hp = 9999.0
	enemy_t.order_stop()
	for u in [t1, t2, c1, c2]:
		var ang: float = (enemy_t.global_position - u.global_position).angle()
		u.hull_angle = ang
		u.turret_angle = ang
		u.selected = true
		u.attack_target = enemy_t
	w.center_on(base - up_w * 85.0 + right_w * 15.0)
	if w.get("camera") != null:
		w.camera.zoom = Iso.cam_zoom(2.1)
	for _f in 12:
		await get_tree().process_frame
	# Trigger fire on all 4 units synchronously; advance 3 frames so muzzle flash + 3D rocket + 3D cannon bolts are simultaneously visible in flight
	t1._fire_shot(enemy_t, true)
	t2._fire_shot(enemy_t, true)
	c1._fire_shot(enemy_t, true)
	c2._fire_shot(enemy_t, true)
	for _f2 in 4:
		await get_tree().physics_frame
		await get_tree().process_frame
	var img: Image = get_viewport().get_texture().get_image()
	var rect := Rect2i(int(img.get_width() * 0.16), int(img.get_height() * 0.12), int(img.get_width() * 0.68), int(img.get_height() * 0.72))
	img.get_region(rect).save_png(out_dir + "/commando_dual_weapons_closeup.png")
	print("COMMANDO_DUAL_CAPTURED projs=", w.projectiles_root.get_child_count())

func _capture_sonic_and_muzzles(screen, w, out_dir: String) -> void:
	var selector = screen.overlay_layer.get_node_or_null("Cnc4CrawlerSelector")
	if selector != null:
		selector._choose("offense")
	elif w.needs_cnc4_crawler_selection():
		w.choose_cnc4_crawler_class("offense")
	for _i in 4:
		await get_tree().process_frame
	var crawler = w.buildings.filter(func(b): return b.side == "ally" and b.building_id == "C4GDI_CRAWLER")[0]
	var base: Vector2 = crawler.global_position + Vector2(60, 200)
	var right_w := Vector2(1.0, 1.0).normalized()
	var up_w := Vector2(1.0, -1.0).normalized()
	var u_shock = w.spawn_unit("C4GDI_SHOCKWAVE", "ally", base - right_w * 110.0 + up_w * 35.0)
	var u_mast = w.spawn_unit("C4GDI_MASTODON", "ally", base - right_w * 115.0 - up_w * 65.0)
	var u_wolf = w.spawn_unit("C4GDI_WOLF", "ally", base - right_w * 10.0 + up_w * 85.0)
	var u_mcv_def = w.spawn_unit("C4GDI_MCV_DEF", "ally", base - right_w * 15.0 - up_w * 115.0)
	var enemy_t = w.spawn_unit("C4GDI_MAMMOTH", "enemy", base + right_w * 170.0)
	enemy_t.max_hp = 9999.0
	enemy_t.hp = 9999.0
	enemy_t.order_stop()
	for u in [u_shock, u_mast, u_wolf, u_mcv_def]:
		var ang: float = (enemy_t.global_position - u.global_position).angle()
		u.hull_angle = ang
		u.turret_angle = ang
		u.selected = (u == u_shock)
		u.attack_target = enemy_t
	w.center_on(base + right_w * 35.0)
	if w.get("camera") != null:
		w.camera.zoom = Iso.cam_zoom(1.55)
	for _f in 12:
		await get_tree().process_frame
	for u in [u_shock, u_mast, u_wolf, u_mcv_def]:
		var m0: Vector2 = u._weapon_muzzle(-1)
		print("MUZZLE_CHECK ", u.unit_id, " pos=", u.global_position.round(), " muzzle=", m0.round(), " dist=", snappedf(m0.distance_to(u.global_position), 0.1))
		u._fire_shot(enemy_t, true)
	for _f2 in 4:
		await get_tree().physics_frame
		await get_tree().process_frame
	var img: Image = get_viewport().get_texture().get_image()
	var rect := Rect2i(int(img.get_width() * 0.12), int(img.get_height() * 0.10), int(img.get_width() * 0.76), int(img.get_height() * 0.78))
	img.get_region(rect).save_png(out_dir + "/sonic_and_muzzles_closeup.png")
	print("SONIC_MUZZLES_CAPTURED projs=", w.projectiles_root.get_child_count())

func _capture_crawler_turrets(screen, w, out_dir: String) -> void:
	var selector = screen.overlay_layer.get_node_or_null("Cnc4CrawlerSelector")
	if selector != null:
		selector._choose("offense")
	elif w.needs_cnc4_crawler_selection():
		w.choose_cnc4_crawler_class("offense")
	for _i in 4:
		await get_tree().process_frame
	var crawler = w.buildings.filter(func(b): return b.side == "ally" and b.building_id == "C4GDI_CRAWLER")[0]
	var base: Vector2 = crawler.global_position
	# 跳过开局轨道空降舱与 UT1 展开，确保画面干净无遮挡
	for dp in get_tree().get_nodes_in_group("cnc4_droppods_3d"):
		if is_instance_valid(dp):
			dp.queue_free()
	crawler._process(3.5 * BattleClock.NORMAL_SCALE)
	if crawler._cnc4_model != null:
		crawler._cnc4_model._drop_left = 0.0
		crawler._cnc4_model._clip_name = "IDLA"
		crawler._cnc4_model._clip_time = 0.0
	var right_w := Vector2(1.0, 1.0).normalized()
	var up_w := Vector2(1.0, -1.0).normalized()
	var mcv_off = w.spawn_unit("C4GDI_MCV", "ally", base - right_w * 260.0 - up_w * 180.0)
	var ref_u = w.spawn_unit("C4GDI_REFRACTOR", "ally", base - right_w * 150.0 - up_w * 240.0)
	var crawler_def = w._place_building("C4GDI_CRAWLER_DEF", "ally", base + up_w * 230.0, true)
	crawler_def._process(3.5 * BattleClock.NORMAL_SCALE)
	if crawler_def._cnc4_model != null:
		crawler_def._cnc4_model._drop_left = 0.0
		crawler_def._cnc4_model._clip_name = "IDLA"
	var enemy_t = w.spawn_unit("C4GDI_MAMMOTH", "enemy", base + right_w * 220.0)
	enemy_t.max_hp = 9999.0
	enemy_t.hp = 9999.0
	enemy_t.order_stop()
	var enemy_t2 = w.spawn_unit("C4GDI_MAMMOTH", "enemy", mcv_off.global_position + right_w * 230.0)
	enemy_t2.max_hp = 9999.0
	enemy_t2.hp = 9999.0
	enemy_t2.order_stop()
	if w.get("camera") != null:
		w.camera.zoom = Iso.cam_zoom(1.85)

	var crops: Array[Image] = []
	# 面板 1：T1 进攻爬行者（封闭平顶、无武器绝不开火）
	Cnc4Progression.set_tech_tier(w, "ally", 1, false)
	crawler.attack_target = enemy_t
	var fired_t1: bool = crawler._fire()
	w.center_on(crawler.global_position + Vector2(0, -10))
	for _f1 in 12:
		await get_tree().process_frame
	var i1: Image = get_viewport().get_texture().get_image()
	var cw := int(i1.get_width() * 0.44)
	var ch := int(i1.get_height() * 0.44)
	var cx := int((i1.get_width() - cw) * 0.5)
	var cy := int((i1.get_height() - ch) * 0.5)
	crops.append(i1.get_region(Rect2i(cx, cy, cw, ch)))
	print("TURRET_CHECK T1 fired=", fired_t1, " weapon_empty=", crawler.weapon.is_empty())

	# 面板 2：T2 进攻爬行者（顶盖升出双联重炮塔并从 T3_Cannon01/02 实弹开火）
	Cnc4Progression.set_tech_tier(w, "ally", 2, false)
	if crawler._cnc4_model != null:
		crawler._cnc4_model.set_tech_tier(2, false)
	for _f2a in 12:
		await get_tree().process_frame
	crawler._cd = 0.0
	Cnc4GdiAbilities._state(crawler)["clip_ammo"] = 2
	Cnc4GdiAbilities._state(crawler)["clip_reloading"] = false
	crawler.attack_target = enemy_t
	var fired_t2: bool = crawler._fire()
	var muz_t2: Vector2 = crawler._weapon_muzzle()
	for _f2b in 2:
		await get_tree().physics_frame
		await get_tree().process_frame
	var i2: Image = get_viewport().get_texture().get_image()
	crops.append(i2.get_region(Rect2i(cx, cy, cw, ch)))
	print("TURRET_CHECK T2 fired=", fired_t2, " clip=", crawler._cnc4_model._clip_name if crawler._cnc4_model != null else "", " muz_dist=", snappedf(muz_t2.distance_to(crawler.global_position), 0.1))

	# 面板 3：T3 进攻爬行者（满配主炮+防空副炮塔楼）
	Cnc4Progression.set_tech_tier(w, "ally", 3, false)
	if crawler._cnc4_model != null:
		crawler._cnc4_model.set_tech_tier(3, false)
	for _f3a in 12:
		await get_tree().process_frame
	crawler._cd = 0.0
	Cnc4GdiAbilities._state(crawler)["clip_ammo"] = 2
	Cnc4GdiAbilities._state(crawler)["clip_reloading"] = false
	crawler.attack_target = enemy_t
	var fired_t3: bool = crawler._fire()
	for _f3b in 2:
		await get_tree().physics_frame
		await get_tree().process_frame
	var i3: Image = get_viewport().get_texture().get_image()
	crops.append(i3.get_region(Rect2i(cx, cy, cw, ch)))
	print("TURRET_CHECK T3_OFF fired=", fired_t3, " clip=", crawler._cnc4_model._clip_name if crawler._cnc4_model != null else "", " off_aa=", bool(crawler.weapon.get("ra2_aa", false)))

	# 面板 4：T3 移动进攻爬行者（炮台升起开火）+ 折射棱镜（ATKA1 开镜蓄力不穿模）
	mcv_off.hull_angle = (enemy_t2.global_position - mcv_off.global_position).angle()
	mcv_off.turret_angle = mcv_off.hull_angle
	mcv_off.attack_target = enemy_t2
	if mcv_off._ra3_model != null:
		mcv_off._ra3_model._cnc4_transition_clip = ""
	ref_u.hull_angle = (enemy_t2.global_position - ref_u.global_position).angle()
	ref_u.turret_angle = ref_u.hull_angle
	ref_u.attack_target = enemy_t2
	ref_u.special["cnc4_preattack"] = 0.50
	ref_u.special["cnc4_preattack_total"] = 0.90
	w.center_on((mcv_off.global_position + ref_u.global_position) * 0.5 + right_w * 20.0)
	if w.get("camera") != null:
		w.camera.zoom = Iso.cam_zoom(1.75)
	for _f4a in 16:
		await get_tree().process_frame
	mcv_off._cd_timer = 0.0
	mcv_off._fire_shot(enemy_t2, true)
	for _f4b in 2:
		await get_tree().physics_frame
		await get_tree().process_frame
	var i4: Image = get_viewport().get_texture().get_image()
	crops.append(i4.get_region(Rect2i(cx, cy, cw, ch)))
	print("TURRET_CHECK MCV_CLIP=", mcv_off._ra3_model.clip_name if mcv_off._ra3_model != null else "", " REF_CLIP=", ref_u._ra3_model.clip_name if ref_u._ra3_model != null else "")

	var sheet := Image.create(cw * 2 + 8, ch * 2 + 8, false, Image.FORMAT_RGBA8)
	sheet.fill(Color(0.08, 0.10, 0.14, 1.0))
	sheet.blit_rect(crops[0], Rect2i(0, 0, cw, ch), Vector2i(0, 0))
	sheet.blit_rect(crops[1], Rect2i(0, 0, cw, ch), Vector2i(cw + 8, 0))
	sheet.blit_rect(crops[2], Rect2i(0, 0, cw, ch), Vector2i(0, ch + 8))
	sheet.blit_rect(crops[3], Rect2i(0, 0, cw, ch), Vector2i(cw + 8, ch + 8))
	sheet.save_png(out_dir + "/crawler_turrets_sheet.png")
	print("CRAWLER_TURRETS_SHEET_SAVED ", out_dir + "/crawler_turrets_sheet.png")
