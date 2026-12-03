extends Node
## Isolated GPU verification for Hammer Tank Q glow + Leech Beam + full RA3 3D-stage FX audit.

var checks := 0
var failed := 0

func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failed += 1
		print("FAIL ", label)
	else:
		print("PASS ", label)

func _wait_frames(n: int) -> void:
	for _i in n:
		await RenderingServer.frame_post_draw

func _crop_around(img: Image, center: Vector2, half_w: int, half_h: int) -> Image:
	var x0 := clampi(int(round(center.x)) - half_w, 0, maxi(0, img.get_width() - half_w * 2))
	var y0 := clampi(int(round(center.y)) - half_h, 0, maxi(0, img.get_height() - half_h * 2))
	var w := mini(half_w * 2, img.get_width() - x0)
	var h := mini(half_h * 2, img.get_height() - y0)
	return img.get_region(Rect2i(x0, y0, w, h))

func _screen_px(stage: Ra3World3DStage, img: Image, world_2d: Vector2, h: float = 1.2) -> Vector2:
	var sp: Vector2 = stage.feedback.surface(stage, world_2d, h)
	var vp_sz := get_viewport().get_visible_rect().size
	return Vector2(sp.x * float(img.get_width()) / maxf(1.0, vp_sz.x), sp.y * float(img.get_height()) / maxf(1.0, vp_sz.y))

func _count_green_glow_diff(before: Image, after: Image) -> int:
	var w := mini(before.get_width(), after.get_width())
	var h := mini(before.get_height(), after.get_height())
	var count := 0
	for y in h:
		for x in w:
			var a := before.get_pixel(x, y)
			var b := after.get_pixel(x, y)
			var dg := b.g - a.g
			if dg > 0.10 and b.g > b.r + 0.08 and b.g > 0.30:
				count += 1
	return count

func _count_black_box_and_bright(before: Image, after: Image) -> Dictionary:
	var w := mini(before.get_width(), after.get_width())
	var h := mini(before.get_height(), after.get_height())
	var dark := 0
	var bright := 0
	for y in h:
		for x in w:
			var a := before.get_pixel(x, y)
			var b := after.get_pixel(x, y)
			var la := 0.299 * a.r + 0.587 * a.g + 0.114 * a.b
			var lb := 0.299 * b.r + 0.587 * b.g + 0.114 * b.b
			if la > 0.12 and lb < 0.035:
				dark += 1
			elif lb - la > 0.08:
				bright += 1
	return {"dark": dark, "bright": bright}

func _ready() -> void:
	var out_dir := OS.get_environment("IRON_OUT")
	if out_dir.is_empty():
		out_dir = "C:/Users/admin/IronTide/.validation/ra3-fx-audit-1203/gpu"
	DirAccess.make_dir_recursive_absolute(out_dir)

	var cfg := GameData.skirmish_default_config()
	cfg.country = "苏联 (RA3)"
	cfg.enemy_country = "苏俄"
	cfg.map_layout = "ra3_infinity_isle"
	cfg.fog_of_war = false
	cfg.starting_funds = 50000
	cfg.auto_save = false
	cfg.auto_w_disabled = true
	BattleRequest.configure_skirmish(MatchRules.EXTENDED, cfg)
	var screen = load("res://scenes/battle.tscn").instantiate()
	add_child(screen)
	for _i in 6:
		await get_tree().physics_frame

	var w: Battle = screen.battle
	var stage: Ra3World3DStage = w.stage_3d
	check(stage != null and stage.ready_ok, "3D 舞台初始化成功")
	if stage == null or not stage.ready_ok:
		print("RA3_FX_AUDIT_GPU checks=%d failed=%d" % [checks, failed])
		get_tree().quit(1)
		return

	# Clean existing units for controlled close-up framing
	for u in w.units.duplicate():
		if is_instance_valid(u):
			u.queue_free()
	w.units.clear()
	await _wait_frames(4)

	const Native := preload("res://scripts/world/native_maps.gd")
	var anchor: Vector2 = Native.start(cfg.map_layout, false) + Vector2(460.0, 90.0)
	stage.set_camera_pose(anchor + Vector2(65.0, 15.0), 45.0, stage.CAM_MIN_HEIGHT * 1.45, 65.0)

	# 1. Spawn Hammer Tank + enemy tank
	var hammer: Unit = w.spawn_unit("R3S_HAMMER", "ally", anchor)
	hammer.hull_angle = 0.25
	hammer.turret_angle = 0.25
	hammer.order_stop()
	var victim: Unit = w.spawn_unit("HTNK", "enemy", anchor + Vector2(115.0, 28.0))
	victim.hp = 5000.0
	victim.max_hp = 5000.0
	victim.order_stop()
	hammer.fire_stance = "none"
	victim.fire_stance = "none"

	await _wait_frames(12)
	var img_normal: Image = get_viewport().get_texture().get_image()
	var hammer_sp: Vector2 = _screen_px(stage, img_normal, hammer.global_position, 1.4)
	var crop_normal := _crop_around(img_normal, hammer_sp, 220, 160)

	# Switch Hammer Tank to Q (Leech Beam mode) - idle, NOT firing yet
	var q_idx := UnitSkillLayout.index(hammer, 0)
	check(q_idx >= 0 and hammer.use_ability(q_idx), "铁锤坦克切换 Q 吸取光束模式")
	await _wait_frames(12)
	var img_q_idle: Image = get_viewport().get_texture().get_image()
	var crop_q_idle := _crop_around(img_q_idle, hammer_sp, 220, 160)
	var q_green_px := _count_green_glow_diff(crop_normal, crop_q_idle)
	print("METRICS hammer_q_idle_green_px=", q_green_px)
	check(q_green_px >= 60, "铁锤换 Q 后 FX_BEAM 翠绿常亮光效实机可见 (px=%d)" % q_green_px)

	# Fire Leech Beam at victim
	hammer.attack_target = victim
	hammer._fire_shot(victim)
	await _wait_frames(10)
	var img_beam: Image = get_viewport().get_texture().get_image()
	var mid_sp: Vector2 = _screen_px(stage, img_beam, anchor.lerp(victim.global_position, 0.5), 1.4)
	var crop_beam := _crop_around(img_beam, mid_sp, 220, 160)
	var beam_green_px := _count_green_glow_diff(_crop_around(img_normal, mid_sp, 220, 160), crop_beam)
	print("METRICS hammer_leech_beam_green_px=", beam_green_px)
	check(beam_green_px >= 200, "铁锤吸取光束与目标端光晕实机可见 (px=%d)" % beam_green_px)

	# Verify Hammer leeched weapon uses Ra3SovietWeaponFx instead of yellow fallback sphere
	hammer.T1.Tech.apply_mode(hammer, false)
	hammer.T1.Tech.capture_mount(hammer, victim)
	hammer.special.mount.wait = 0.0
	hammer.fire_stance = "aggressive"
	hammer.attack_target = victim
	hammer.T1.Tech.tick_mount(hammer, 0.1)
	var leech_shots := w.projectiles_root.get_children().filter(func(p): return p is Projectile and p.splinters.has("leeched"))
	check(not leech_shots.is_empty() and leech_shots[0].splinters.has("ra3_sov_fx"), "铁锤副武器接入 Ra3SovietWeaponFx 非小黄球")

	# 2. Verify R3S_TROOP / R3S_GRIND / R3S_KIROV / R3S_DREAD / R3S_MINER Q 3D FX nodes
	for uid in ["R3S_TROOP", "R3S_GRIND", "R3S_KIROV", "R3S_DREAD", "R3S_MINER"]:
		var su: Unit = w.spawn_unit(uid, "ally", anchor + Vector2(30.0, 90.0))
		su.fire_stance = "none"
		if uid == "R3S_GRIND":
			su.special.nitrous = 5.0
		else:
			su.special.t1_mode = true
		await _wait_frames(12)
		var has_vis := false
		if su._ra3_model != null and "_ra3_mode_fx" in su._ra3_model:
			for e in su._ra3_model._ra3_mode_fx:
				if is_instance_valid(e.node) and e.node.visible:
					has_vis = true
		check(has_vis, uid + " Q 模式 3D 光效可见")
		su.queue_free()
		w.units.erase(su)
	await _wait_frames(4)

	# 3. Verify R3TESLA dynamic EMP ring mirrored into 3D stage proxy + Vacuum Imploder zero black-box
	hammer.queue_free()
	victim.queue_free()
	w.units.clear()
	await _wait_frames(4)

	var tesla: Unit = w.spawn_unit("R3TESLA", "ally", anchor - Vector2(100.0, 0.0))
	tesla.fire_stance = "none"
	tesla.order_stop()
	await _wait_frames(8)
	var pre_parts: int = stage._unit_proxies.get(tesla.get_instance_id(), {}).get("vehicle_parts", []).size()
	tesla.special.soviet_mode = true
	await _wait_frames(12)
	var post_parts: int = stage._unit_proxies.get(tesla.get_instance_id(), {}).get("vehicle_parts", []).size()
	print("METRICS r3tesla_parts_before=", pre_parts, " after_emp=", post_parts)
	check(post_parts > pre_parts, "磁暴坦克 Q 动态 3D 闪电环已同步至 3D 舞台代理 (%d -> %d)" % [pre_parts, post_parts])

	# Verify Ra3Wreck unit wreck, FutureTank damage_state, and ReaperHeat in 3D stage (placed clear of vacuum crop)
	var future: Unit = w.spawn_unit("R3FUTURE", "ally", anchor + Vector2(-180.0, 140.0))
	future.fire_stance = "none"
	future.hp = future.max_hp * 0.20
	var wreck := Ra3Wreck.spawn_from(w, "R3APOC", anchor + Vector2(-110.0, 140.0), 0.0, Vector2.ZERO)
	preload("res://scripts/units/ra3_reaper_heat.gd").on_hit(w, future, false, 2)
	await _wait_frames(8)
	check(wreck != null and wreck.get_parent() == w and stage.feedback.ra3_fx_visuals > 0, "3D 舞台渲染单位残骸/重伤烟火/收割者热能标记 (ra3_fx_visuals=%d)" % stage.feedback.ra3_fx_visuals)

	# 4. Vacuum Imploder zero black-box check on 3D stage (clear dynamic actors & freeze simulation)
	for u in w.units.duplicate():
		if is_instance_valid(u):
			u.queue_free()
	w.units.clear()
	if is_instance_valid(wreck):
		wreck.queue_free()
	for n in w.effects_root.get_children():
		n.queue_free()
	await _wait_frames(6)
	screen.process_mode = Node.PROCESS_MODE_DISABLED
	var vac_pt := anchor + Vector2(65.0, 15.0)
	stage._overlay_2d.queue_redraw()
	await _wait_frames(3)
	var img_pre_vac: Image = get_viewport().get_texture().get_image()
	var vac_sp: Vector2 = _screen_px(stage, img_pre_vac, vac_pt, 0.8)
	var crop_pre_vac := _crop_around(img_pre_vac, vac_sp, 220, 160)
	var events: Array = w.allied_state.get_or_add("ra3_protocol_events", [])
	events.append({
		"kind": "magnetic_singularity",
		"vacuum": true,
		"pos": vac_pt,
		"radius": 180.0,
		"age": 8.05,
		"delay": 3.0,
		"duration": 8.0,
	})
	stage._overlay_2d.queue_redraw()
	await _wait_frames(3)
	var img_post_vac: Image = get_viewport().get_texture().get_image()
	var crop_post_vac := _crop_around(img_post_vac, vac_sp, 220, 160)
	var vac_metrics := _count_black_box_and_bright(crop_pre_vac, crop_post_vac)
	print("METRICS vacuum_dark_px=", vac_metrics.dark, " bright_px=", vac_metrics.bright)
	check(vac_metrics.dark == 0, "真空内爆弹 3D 舞台无黑底黑框 (dark=%d)" % vac_metrics.dark)
	check(vac_metrics.bright >= 400, "真空内爆弹加色光效显著增亮 (bright=%d)" % vac_metrics.bright)

	# Compose single 2x2 verification sheet (880x640) for visual inspection
	var sheet := Image.create(880, 640, false, Image.FORMAT_RGBA8)
	sheet.blit_rect(crop_normal, Rect2i(0, 0, crop_normal.get_width(), crop_normal.get_height()), Vector2i(0, 0))
	sheet.blit_rect(crop_q_idle, Rect2i(0, 0, crop_q_idle.get_width(), crop_q_idle.get_height()), Vector2i(440, 0))
	sheet.blit_rect(crop_beam, Rect2i(0, 0, crop_beam.get_width(), crop_beam.get_height()), Vector2i(0, 320))
	sheet.blit_rect(crop_post_vac, Rect2i(0, 0, crop_post_vac.get_width(), crop_post_vac.get_height()), Vector2i(440, 320))
	var out_png := out_dir.path_join("ra3_fx_audit_2x2.png")
	sheet.save_png(out_png)
	print("SAVED_SHEET ", out_png)
	print("RA3_FX_AUDIT_GPU checks=%d failed=%d" % [checks, failed])
	get_tree().quit(1 if failed > 0 else 0)
