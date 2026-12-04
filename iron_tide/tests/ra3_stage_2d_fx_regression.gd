extends Node

const Native := preload("res://scripts/world/native_maps.gd")
const YrDeathFx := preload("res://scripts/core/yr_death_fx.gd")
const YrVehicleDebris := preload("res://scripts/core/yr_vehicle_debris.gd")
const ShieldBreakWave := preload("res://scripts/core/shield_break_wave.gd")
const ShockPulse := preload("res://scripts/core/shock_pulse.gd")
const YuriSupport := preload("res://scripts/world/yuri_support.gd")
const BuildingSaleFx := preload("res://scripts/buildings/building_sale_fx.gd")

var _checks := 0
var _failed := 0

func _check(ok: bool, label: String) -> void:
	_checks += 1
	if not ok:
		_failed += 1
		print("FAIL ", label)
	else:
		print("PASS ", label)

func _ready() -> void:
	call_deferred("_run")

func _visible_anim_count(rec: Dictionary) -> int:
	var n := 0
	for aentry in rec.get("anim_layers", []):
		var q = aentry.get("quad")
		if q != null and q.visible:
			n += 1
	return n

func _run() -> void:
	var cfg := GameData.skirmish_default_config()
	cfg.map_layout = "ra3_snow_plow" if Ra3World3DStage.has_3d_map("ra3_snow_plow") else "ra3_infinity_isle"
	cfg.fog_of_war = false
	cfg.faction = "soviet"
	BattleRequest.configure_skirmish(MatchRules.EXTENDED, cfg)
	var screen = load("res://scenes/battle.tscn").instantiate()
	add_child(screen)
	for _i in 4:
		await get_tree().physics_frame
	var world = screen.battle
	var st = world.stage_3d

	var base_pt: Vector2 = Native.start(cfg.map_layout, false)
	var center := base_pt + Vector2(120, 120)

	# Spawn classic 2D Soviet buildings covering turrets, anim layers, full-pose superweapon, walls, damage fire & repair.
	var flak = world._place_building("NAFLAK", "enemy", center + Vector2(-180, -30), true)
	var radar = world._place_building("NARADR", "enemy", center + Vector2(20, -90), true)
	var depot = world._place_building("NADEPT", "enemy", center + Vector2(-90, 60), true)
	var tesla = world._place_building("TESLA", "ally", center + Vector2(30, 35), true)
	var powr = world._place_building("NAPOWR", "ally", center + Vector2(140, 15), true)
	var silo = world._place_building("NAMISL", "ally", center + Vector2(140, -100), true)
	var wall1 = world._place_building("NAWALL", "ally", center + Vector2(-30, 140), true)
	var wall2 = world._place_building("NAWALL", "ally", center + Vector2(-30.0 + WallArt.CELL, 140), true)
	for bld in [flak, radar, depot, tesla, powr, silo, wall1, wall2]:
		if bld != null:
			bld._buildup_play = -1.0

	_check(flak != null and not flak._turret_art.art.is_empty(), "NAFLAK turret art loaded")
	_check(radar != null and not radar._ra2_anim.is_empty(), "NARADR bldanim loaded")
	_check(depot != null and not depot._ra2_anim.is_empty(), "NADEPT bldanim loaded")
	_check(tesla != null and not tesla._ra2_anim.is_empty(), "TESLA bldanim loaded")
	_check(silo != null and not silo._ra2_anim.is_empty(), "NAMISL bldanim loaded")
	_check(wall1 != null and wall2 != null and wall1._ra2_is_wall, "NAWALL wall art loaded")

	# Damage Tesla Coil so BuildingDamageFire activates, and enable repair wrench.
	tesla.hp = tesla.max_hp * 0.30
	tesla.repairing = true
	tesla._damage_fire.advance(0.1)
	tesla._repair_indicator.advance(0.1)
	_check(tesla._damage_fire.visible and tesla._damage_fire.active_count() > 0, "TESLA damage fire active at 30% HP")
	_check(tesla._repair_indicator.active(), "TESLA repair wrench active")

	# Spawn diverse 2D effects in effects_root + sale fx.
	var rfx1 = Ra2Fx.play(world.effects_root, center + Vector2(-30, 50), "EXPLOSML", 1.0, false)
	var rfx2 = Ra2Fx.play(world.effects_root, center + Vector2(30, 50), "EXPLOLRG", 1.0, true)
	Ra2Fx.play_transient(world.effects_root, center + Vector2(-10, 60), "PIFFPIFF", 1.0, true)
	var dfx = YrDeathFx.play(world, center + Vector2(60, 60), "S_CLSN58", false, false)
	Effects.spawn_beam(tesla.global_position, flak.global_position, Color(0.49, 0.82, 1.0), "yr_bolt", 3.0, 0.5)
	Effects.spawn_beam(powr.global_position, radar.global_position, Color(0.45, 0.95, 0.45), "rad", 2.5, 0.5)
	Effects.spawn_sparks(center + Vector2(10, 30), 8)
	Effects.spawn_impact(center + Vector2(-20, 20), Color.ORANGE, 22.0)
	Effects.spawn_flash(center + Vector2(20, 20), 26.0)
	ShieldBreakWave.spawn(world, center + Vector2(-50, 10), 90.0)
	ShockPulse.spawn(tesla, 120.0)
	var sale_fx = BuildingSaleFx.play(powr)
	_check(rfx1 != null and rfx2 != null, "Ra2Fx normal + additive spawned")
	_check(dfx != null, "YrDeathFx building blast spawned")
	_check(sale_fx != null, "BuildingSaleFx spawned")

	# Also spawn 2D units exercising disguise, altitude/parachute, grade/cloak, cargo bar, mind control, nuke missile, rally & attack range.
	var mgtk = world.spawn_unit("MGTK", "ally", center + Vector2(-170, 95))
	if mgtk != null:
		mgtk.fire_stance = "none"
		mgtk.special["mirage_tree"] = "TREE01"
		mgtk.special.erase("reveal")
		mgtk.velocity = Vector2.ZERO
		mgtk.attack_target = null
		mgtk._cd_timer = 0.0
	var para = world.spawn_unit("E1", "ally", center + Vector2(-60, -10))
	if para != null:
		para.special["para_height"] = 66.0
		para.special["para_age"] = 0.35
	var miner = world.spawn_unit("CMIN", "ally", center + Vector2(120, 115))
	if miner != null:
		miner.cargo = miner.cargo_cap * 0.75
	var offline_tank = world.spawn_unit("MTNK", "ally", center + Vector2(-150, 155))
	if offline_tank != null:
		offline_tank.fire_stance = "none"
		offline_tank.powered_unit.offline = true
	var yuri = world.spawn_unit("YURI", "enemy", center + Vector2(90, -25))
	var victim = world.spawn_unit("HTNK", "enemy", center + Vector2(60, 115))
	if yuri != null and victim != null:
		victim.special["controller"] = yuri
	if flak != null:
		flak.special["ivan_bomb"] = {"left": 4.2, "owner": null}
	if silo != null:
		world.allied_state["soviet_nukes"] = [{
			"origin": silo.global_position,
			"point": center + Vector2(-95, -90),
			"side": "ally",
			"house": silo._col,
			"height": 2200.0,
			"rise": 2.0,
			"fall": 2.0,
			"left": 0.45,
			"damage_scale": 1.0,
		}]
	if tesla != null:
		world.select_building(tesla)
		world.rally_points[tesla.get_instance_id()] = center + Vector2(75, 85)

	if DisplayServer.get_name() != "headless":
		_check(st != null and st.ready_ok, "3D stage ready on GPU")
		if st != null and st.ready_ok:
			# 固定混合渲染样本，避免测试核爆和交战在 GPU 回读前移除受测对象。
			world.process_mode = Node.PROCESS_MODE_DISABLED
			st.set_camera_pose(center, 0.0, 42.0, 55.0)
			for _f in 4:
				await get_tree().physics_frame
				st._sync_entities(0.016)
			st._overlay_2d.queue_redraw()
			await RenderingServer.frame_post_draw
			await RenderingServer.frame_post_draw

			var flak_rec: Dictionary = st._building_proxies.get(flak.get_instance_id(), {})
			var radar_rec: Dictionary = st._building_proxies.get(radar.get_instance_id(), {})
			var depot_rec: Dictionary = st._building_proxies.get(depot.get_instance_id(), {})
			var tesla_rec: Dictionary = st._building_proxies.get(tesla.get_instance_id(), {})
			var silo_rec: Dictionary = st._building_proxies.get(silo.get_instance_id(), {})
			var wall1_rec: Dictionary = st._building_proxies.get(wall1.get_instance_id(), {})
			var mgtk_rec: Dictionary = st._unit_proxies.get(mgtk.get_instance_id(), {}) if mgtk != null else {}
			var para_rec: Dictionary = st._unit_proxies.get(para.get_instance_id(), {}) if para != null else {}
			var cmin_rec: Dictionary = st._unit_proxies.get(miner.get_instance_id(), {}) if miner != null else {}
			var off_rec: Dictionary = st._unit_proxies.get(offline_tank.get_instance_id(), {}) if offline_tank != null else {}

			var origin: Transform3D = st.actor_muzzle_pose_3d(flak.get_instance_id())
			if flak_rec.has("tower"):
				_check(flak_rec.tower.is_visible_in_tree() and not flak_rec.tur_quad.visible and origin != Transform3D.IDENTITY, "NAFLAK native turret owns muzzle")
			else:
				_check(not flak_rec.is_empty() and flak_rec.tur_quad.visible, "NAFLAK turret quad visible on 3D stage")
			var f0 := int(flak_rec.get("tur_frame", -1))
			flak._turret_art.angle = wrapf(flak._turret_art.angle + PI * 0.5, -PI, PI)
			st._sync_entities(0.016)
			if flak_rec.has("tower"):
				var rotated: Transform3D = st.actor_muzzle_pose_3d(flak.get_instance_id())
				_check(rotated.origin.distance_to(origin.origin) > 0.05, "NAFLAK muzzle follows turret")
			var f1 := int(flak_rec.get("tur_frame", -1))
			_check(f0 >= 0 and f1 >= 0 and f0 != f1, "NAFLAK turret facing updates when rotating")

			_check(_visible_anim_count(radar_rec) >= 1, "NARADR spinning dish anim layer visible on 3D stage")
			_check(_visible_anim_count(depot_rec) >= 1, "NADEPT crane anim layer visible on 3D stage")
			_check(_visible_anim_count(tesla_rec) >= 1, "TESLA active electric coil anim layer visible on 3D stage")
			_check(not silo_rec.quad.visible and _visible_anim_count(silo_rec) >= 1, "NAMISL suppresses base body and shows full-pose anim layer")
			_check(int(wall1_rec.get("body_frame", 0)) > 0, "NAWALL connects to adjacent wall frame > 0")
			_check(not mgtk_rec.is_empty() and str(mgtk_rec.get("body_art", {}).get("key", "")).begins_with("TREE") and not mgtk_rec.tur_quad.visible, "MGTK Mirage Tank disguises as tree on 3D stage")
			_check(not para_rec.is_empty() and st._unit_extra_y(para) > 3.0, "Paratrooper uses real _visual_lift altitude on 3D stage")
			# 普通载具已可走立体模型，单独调原有贴图分支校验同一辆矿车的着色。
			if cmin_rec.has("ordinary"):
				_check(cmin_rec.vehicle.visible and not cmin_rec.quad.visible, "CMIN has one visible 3D body")
				st._sync_ra2_unit_ra3_map(cmin_rec, miner, cmin_rec.root)
			var cmin_tint: Color = cmin_rec.mat.get_shader_parameter("tint_color") if not cmin_rec.is_empty() else Color.BLACK
			var off_tint: Color = off_rec.mat.get_shader_parameter("tint_color") if not off_rec.is_empty() else Color.WHITE
			_check(cmin_tint.is_equal_approx(Color(miner._ra2_grade.r, miner._ra2_grade.g, miner._ra2_grade.b, 1.0)), "CMIN syncs _ra2_grade tint_color on 3D stage")
			_check(off_tint.r < 0.75, "Powered-down 2D unit darkens via tint_color on 3D stage (r=%.2f)" % off_tint.r)
			var tesla_hud_y: float = st._building_hud_anchor(tesla).y
			var legacy_hud_y: float = st.world_2d_to_screen(tesla.global_position, 6.2).y
			_check(tesla_hud_y < legacy_hud_y, "TESLA building HP bar lifts cleanly above roof (%.1f < %.1f)" % [tesla_hud_y, legacy_hud_y])
			_check(st.feedback.ra2_fx_visuals >= 14, "All 2D FX + nuke + mind control + chute + bomb + range projected (count=%d)" % st.feedback.ra2_fx_visuals)
			_check(st.feedback.visuals >= 16, "Combined 2D+beam FX projected (count=%d)" % st.feedback.visuals)

			var out_dir := OS.get_environment("IRON_OUT")
			if not out_dir.is_empty():
				var img := get_viewport().get_texture().get_image()
				img.save_png(out_dir.path_join("stage_2d_fx_verify.png"))
				# Verify enemy Soviet building (flak) remaps to red rather than staying baked Allied Blue.
				var frect: Rect2 = st._proxy_billboard_rect(flak_rec, false)
				var red_px := 0
				var blue_px := 0
				if frect.has_area():
					var sx_scale := float(img.get_width()) / maxf(1.0, get_viewport().get_visible_rect().size.x)
					var sy_scale := float(img.get_height()) / maxf(1.0, get_viewport().get_visible_rect().size.y)
					var x0 := clampi(int(frect.position.x * sx_scale), 0, img.get_width() - 1)
					var y0 := clampi(int(frect.position.y * sy_scale), 0, img.get_height() - 1)
					var x1 := clampi(int(frect.end.x * sx_scale), 0, img.get_width() - 1)
					var y1 := clampi(int(frect.end.y * sy_scale), 0, img.get_height() - 1)
					for y in range(y0, y1):
						for x in range(x0, x1):
							var c := img.get_pixel(x, y)
							if c.r > 0.55 and c.r > c.b * 1.45 and c.r > c.g * 1.35:
								red_px += 1
							elif c.b > 0.55 and c.b > c.r * 1.55 and c.g > c.r * 1.2:
								blue_px += 1
				print("ENEMY_REMAP_CHECK red_px=", red_px, " blue_px=", blue_px)
				_check(red_px >= 10 and red_px > blue_px, "Enemy 2D building house remap turns blue->red in gl_compatibility")

	print("RA3_STAGE_2D_FX_REGRESSION checks=", _checks, " failed=", _failed)
	get_tree().quit(1 if _failed > 0 else 0)
