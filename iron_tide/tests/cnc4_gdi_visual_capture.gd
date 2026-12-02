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
		"map_layout": "coast",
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
	var b_drop = w._place_building("C4GDI_CRAWLER", "ally", stage_center + Vector2(-190, -40), true)
	var b_unpack = w._place_building("C4GDI_CRAWLER_DEF", "ally", stage_center + Vector2(0, 20), true)
	var b_shield = w._place_building("C4GDI_CRAWLER_DEF", "ally", stage_center + Vector2(-210, 125), true)
	var b_prod = w._place_building("C4GDI_CRAWLER_SUP", "ally", stage_center + Vector2(210, -30), true)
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
