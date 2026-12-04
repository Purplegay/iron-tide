extends Node

const Stage3D = preload("res://scripts/world/ra3_world_3d_stage.gd")

var _checks := 0
var _failed := 0

func _check(ok: bool, label: String) -> void:
	_checks += 1
	if not ok:
		_failed += 1
		print("FAIL ", label)

func _ready() -> void:
	call_deferred("_run")

func _build_headless_stage(world) -> Node:
	var st := Stage3D.new()
	add_child(st)
	st.battle = world
	st.map_id = str(world.map_layout())
	st.map_center_2d = Vector2(float(world.map_size) * 0.5, float(world.map_size) * 0.5)
	st.world_px_per_3d = 11.0
	st.span_x_3d = 589.0
	st.span_z_3d = 439.0
	st.water_y_3d = -1.0
	st._camera_extent = Vector2(300.0, 220.0)
	st.set_process(false)
	st.set_process_unhandled_input(false)

	var vpc := SubViewportContainer.new()
	vpc.position = Vector2.ZERO
	vpc.size = Vector2(1280, 720)
	st.add_child(vpc)
	var vp := SubViewport.new()
	vp.size = Vector2i(1280, 720)
	vpc.add_child(vp)
	var root3d := Node3D.new()
	vp.add_child(root3d)
	var cam := Camera3D.new()
	cam.fov = 35.0
	cam.near = 0.5
	cam.far = 2000.0
	root3d.add_child(cam)

	st._vp_container = vpc
	st._viewport = vp
	st._root_3d = root3d
	st._camera_3d = cam
	st.ready_ok = true
	return st

func _run() -> void:
	var cfg := GameData.skirmish_default_config()
	cfg.map_layout = "ra3_infinity_isle"
	cfg.fog_of_war = false
	cfg.country = "Russia"
	BattleRequest.configure_skirmish("iron_tide", cfg)
	var screen = load("res://scenes/battle.tscn").instantiate()
	add_child(screen)
	for _i in 4:
		await get_tree().physics_frame
	var world = screen.battle
	var st = world.stage_3d if world.stage_3d != null and world.stage_3d.ready_ok else _build_headless_stage(world)
	_check(st != null and st.ready_ok, "3d stage ready")
	if st == null or not st.ready_ok:
		get_tree().quit(1)
		return

	var base_pt: Vector2 = world.player_start()
	var center := base_pt + Vector2(220, 140)
	st.set_camera_pose(center, 45.0, 36.0, 74.0)
	st._update_camera_transform(1.0)

	var turret_ids := ["NALASR", "NAFLAK", "NASAM", "GTGCAN", "YAGGUN", "CAOUTP", "YAREFN"]
	var spawned := {}
	for i in turret_ids.size():
		var bid: String = turret_ids[i]
		var pos := center + Vector2((i - 3) * 70.0, 0.0)
		var b = world._place_building(bid, "ally", pos, true)
		_check(b != null, "spawned " + bid)
		if b != null:
			b._buildup_play = -1.0
			b.under_construction = false
			spawned[bid] = b

	var tesla = world._place_building("TESLA", "ally", center + Vector2(0.0, -90.0), true)
	_check(tesla != null, "spawned TESLA")
	if tesla != null:
		tesla._buildup_play = -1.0
		tesla.under_construction = false

	await get_tree().physics_frame
	for b in world.buildings:
		var bid_key: int = b.get_instance_id()
		if not st._building_proxies.has(bid_key):
			st._spawn_building_proxy(bid_key, b)
		st._update_building_proxy(bid_key, b)

	for bid in turret_ids:
		var b = spawned.get(bid)
		if b == null:
			continue
		var rec: Dictionary = st._building_proxies.get(b.get_instance_id(), {})
		_check(not rec.is_empty(), bid + " has building proxy")
		if rec.is_empty():
			continue
		_check(rec.has("tower") and rec.tower.visible and not rec.tur_quad.visible, bid + " turret visible on 3D stage")
		var socket: Transform3D = st.actor_muzzle_pose_3d(b.get_instance_id())
		_check(socket != Transform3D.IDENTITY and socket.origin.is_finite(), bid + " 3D effect socket")
		var angle: float = b._turret_art.angle
		b._turret_art.angle += 1.2
		st._update_building_proxy(b.get_instance_id(),b)
		var moved: Transform3D = st.actor_muzzle_pose_3d(b.get_instance_id())
		_check(moved.origin.distance_to(socket.origin)>0.05,bid+" moving effect socket")
		b._turret_art.angle = angle
		st._update_building_proxy(b.get_instance_id(),b)
		var tmat: ShaderMaterial = rec.get("tur_mat")
		_check(tmat != null and tmat.get_shader_parameter("sprite_tex") != null, bid + " turret texture bound")
		_check(float(tmat.get_shader_parameter("cam_z_bias")) > 0.0, bid + " turret pushed in front of base")
		_check(int(rec.get("body_frame", -1)) == 0, bid + " full hp body_frame == 0")

	if tesla != null:
		var tid: int = tesla.get_instance_id()
		var trec: Dictionary = st._building_proxies.get(tid, {})
		_check(not trec.is_empty() and not trec.tur_quad.visible, "TESLA has no turret quad visible")
		tesla.hp = tesla.max_hp * 0.45
		st._update_building_proxy(tid, tesla)
		_check(int(trec.get("body_frame", -1)) == 1, "TESLA 45% hp uses damaged body frame 1 (not blue shadow frame 3)")
		tesla.hp = tesla.max_hp * 0.20
		st._update_building_proxy(tid, tesla)
		_check(int(trec.get("body_frame", -1)) == 2, "TESLA 20% hp uses heavy damaged body frame 2 (not shadow frame)")

	# Scorch crater decals must have transparent borders (no beige/white opaque square on snow).
	st._load_uprising_decals(Stage3D.MAPS_3D_ROOT + "ra3_infinity_isle/")
	_check(st._decal_scorch_mats.size() == 2, "both EA scorch decal materials loaded")
	if st._decal_scorch_mats.size() >= 2:
		var m1: StandardMaterial3D = st._decal_scorch_mats[1]
		var s1_img: Image = m1.albedo_texture.get_image()
		var sw := s1_img.get_width()
		var sh := s1_img.get_height()
		var max_corner_a := maxf(
			maxf(s1_img.get_pixel(0, 0).a, s1_img.get_pixel(sw - 1, 0).a),
			maxf(s1_img.get_pixel(0, sh - 1).a, s1_img.get_pixel(sw - 1, sh - 1).a)
		)
		var max_core_a := 0.0
		var darkest_r := 1.0
		for py in range(sh / 2 - 48, sh / 2 + 48, 4):
			for px in range(sw / 2 - 48, sw / 2 + 48, 4):
				var p := s1_img.get_pixel(px, py)
				max_core_a = maxf(max_core_a, p.a)
				if p.a > 0.7:
					darkest_r = minf(darkest_r, p.r)
		_check(max_corner_a <= 0.005, "soviet_heavy_scorch corners are transparent (a=%.4f)" % max_corner_a)
		_check(max_core_a >= 0.85 and darkest_r <= 0.25, "soviet_heavy_scorch core preserves dark scorch (max_a=%.2f dark_r=%.2f)" % [max_core_a, darkest_r])
	# Verify neutral crater sub-atlas avoids grassy cells (4, 5, 10) for snow/urban compatibility.
	for bad_cell in [4, 5, 10]:
		_check(not Array(Stage3D.SCORCH_NEUTRAL_CELLS).has(bad_cell), "neutral scorch pool excludes grassy cell %d" % bad_cell)

	# NALASR damaged states: must stay on body frames 0/1/2 (never shadow frame 3) and keep turret visible.
	var sentry = spawned.get("NALASR")
	if sentry != null:
		var sid: int = sentry.get_instance_id()
		var srec: Dictionary = st._building_proxies[sid]
		sentry.hp = sentry.max_hp * 0.45
		st._update_building_proxy(sid, sentry)
		_check(int(srec.get("body_frame", -1)) == 1, "NALASR 45% hp uses damaged body frame 1 (not shadow frame 3)")
		_check(srec.tower.visible, "NALASR 45% hp keeps turret visible")

		sentry.hp = sentry.max_hp * 0.20
		st._update_building_proxy(sid, sentry)
		_check(int(srec.get("body_frame", -1)) == 2, "NALASR 20% hp uses heavy damaged body frame 2")
		_check(srec.tower.visible, "NALASR 20% hp keeps turret visible")

		# Rotating turret updates projected frame and aligns with 2D facing at default yaw=0.
		st.set_camera_pose(sentry.global_position, 0.0, 36.0, 48.0)
		st._update_camera_transform(1.0)
		sentry._turret_art.angle = 0.0
		st._update_building_proxy(sid, sentry)
		var f0 := int(srec.get("tur_frame", -1))
		var expect0: int = sentry._turret_art.facing()
		var diff0 := mini(posmod(f0 - expect0, 32), posmod(expect0 - f0, 32))
		_check(diff0 <= 1, "NALASR default-yaw facing matches 2D BuildingTurretArt (3d=%d 2d=%d)" % [f0, expect0])
		sentry._turret_art.angle = PI * 0.75
		st._update_building_proxy(sid, sentry)
		var f1 := int(srec.get("tur_frame", -1))
		_check(f0 >= 0 and f1 >= 0 and f0 != f1, "NALASR turret frame tracks angle change (%d -> %d)" % [f0, f1])

		# Pick test on turret screen center must select NALASR.
		st.set_camera_pose(center, 45.0, 36.0, 74.0)
		st._update_camera_transform(1.0)
		st._update_building_proxy(sid, sentry)
		var tower_mesh: MeshInstance3D = srec.tower_parts.base
		var tur_rect := Rect2()
		for i in 8:
			var corner: Vector2 = st.world_3d_to_screen(tower_mesh.to_global(tower_mesh.get_aabb().get_endpoint(i)))
			tur_rect = Rect2(corner,Vector2.ZERO) if i == 0 else tur_rect.expand(corner)
		_check(tur_rect.has_area(), "NALASR turret screen rect valid")
		if tur_rect.has_area():
			var picked = st.pick_actor_at_screen(tur_rect.get_center(), true, false, true, "ally")
			_check(is_same(picked, sentry), "clicking NALASR turret picks NALASR")

		# Buildup state hides separate turret and uses buildup art; completion restores turret.
		sentry._buildup_play = 0.15
		st._update_building_proxy(sid, sentry)
		_check(not srec.tower.visible, "NALASR hides turret during buildup animation")
		_check(is_same(srec.get("body_art"), sentry._buildup_art), "NALASR uses buildup art during buildup")
		sentry._buildup_play = -1.0
		st._update_building_proxy(sid, sentry)
		_check(srec.tower.visible, "NALASR restores turret after buildup completes")

	# GTGCAN recoil pose switches to recoil texture cleanly.
	var gtg = spawned.get("GTGCAN")
	if gtg != null:
		var gid: int = gtg.get_instance_id()
		var grec: Dictionary = st._building_proxies[gid]
		gtg._turret_art.start_recoil()
		gtg._turret_art.advance_recoil(0.05)
		st._update_building_proxy(gid, gtg)
		var gtex = grec.tur_mat.get_shader_parameter("sprite_tex")
		var expected_recoil_tex = gtg._turret_art.recoil_art.get("detail_tex", gtg._turret_art.recoil_art.get("tex"))
		_check(grec.tower.visible and grec.tower_parts.barrel.position.x < 0 and gtex == expected_recoil_tex, "GTGCAN uses recoil texture during recoil pose")

	# YAGGUN spin pose advances into second 32-facing block without bounds error.
	var yag = spawned.get("YAGGUN")
	if yag != null:
		var yid: int = yag.get_instance_id()
		var yrec: Dictionary = st._building_proxies[yid]
		yag._turret_art.spin_pose = 1
		st._update_building_proxy(yid, yag)
		var tfac := int(yag._turret_art.art.get("facings", 32))
		_check(yrec.tower.visible and yrec.tower_parts.alternate.visible and not yrec.tower_parts.base.visible and int(yrec.get("tur_frame", -1)) >= tfac, "YAGGUN spin_pose=1 selects spun frame block")

	# Building selection/hover ring scales with footprint instead of fixed 6.0 * world_px_per_3d floor,
	# and centers on RA2 billboard base centroid (rotating with cam_yaw) while keeping 3D structs centered.
	st.cam_yaw = 0.0
	if sentry != null:
		var sring: Dictionary = st.building_selection_ring(sentry)
		_check(float(sring.radius) >= 18.0 and float(sring.radius) <= 25.0, "NALASR 1x1 ring stays compact (%.1f)" % float(sring.radius))
	var bunker_d: Dictionary = GameData.get_building("NABNKR")
	if not bunker_d.is_empty():
		var bunker = preload("res://scripts/buildings/building.gd").new()
		bunker.setup(bunker_d, "enemy", center + Vector2(200.0, 200.0), world, true)
		var bkey: int = bunker.get_instance_id()
		st._spawn_building_proxy(bkey, bunker)
		st._update_building_proxy(bkey, bunker)
		var bring: Dictionary = st.building_selection_ring(bunker)
		var boff: Vector2 = bring.center - bunker.global_position
		_check(float(bring.radius) >= 36.0 and float(bring.radius) <= 44.0, "NABNKR 2x2 ring matches footprint (%.1f)" % float(bring.radius))
		_check(boff.length() > 10.0, "NABNKR RA2 billboard ring shifts onto base centroid")
		st.cam_yaw = PI * 0.5
		var bring_rot: Dictionary = st.building_selection_ring(bunker)
		_check((bring_rot.center - bunker.global_position).is_equal_approx(boff.rotated(-PI * 0.5)), "NABNKR ring centroid offset rotates with cam_yaw")
		st.cam_yaw = 0.0
		st._building_proxies[bkey].root.free()
		st._building_proxies.erase(bkey)
		bunker.free()
	var r3s_sentry_d: Dictionary = GameData.get_building("R3S_SENTRY")
	var r3s_yard_d: Dictionary = GameData.get_building("R3S_YARD")
	if not r3s_sentry_d.is_empty() and not r3s_yard_d.is_empty():
		var b1 = preload("res://scripts/buildings/building.gd").new()
		b1.setup(r3s_sentry_d, "ally", center + Vector2(260.0, 200.0), world, true)
		var b4 = preload("res://scripts/buildings/building.gd").new()
		b4.setup(r3s_yard_d, "ally", center + Vector2(360.0, 200.0), world, true)
		var r1: Dictionary = st.building_selection_ring(b1)
		var r4: Dictionary = st.building_selection_ring(b4)
		_check(float(r1.radius) >= 18.0 and float(r1.radius) <= 25.0 and r1.center.is_equal_approx(b1.global_position), "R3S_SENTRY 1x1 3D ring compact and centered (%.1f)" % float(r1.radius))
		_check(float(r4.radius) >= 76.0 and float(r4.radius) <= 88.0 and r4.center.is_equal_approx(b4.global_position), "R3S_YARD 4x4 3D ring wraps yard and centered (%.1f)" % float(r4.radius))
		b1.free()
		b4.free()
	# Tall 1x1 towers & walls must not inflate past base footprint.
	for tid in ["GAGAP", "TESLA", "ATESLA", "YAPSYT", "GASAND", "GAWALL"]:
		var td: Dictionary = GameData.get_building(tid)
		if td.is_empty(): continue
		var tb = preload("res://scripts/buildings/building.gd").new()
		tb.setup(td, "enemy", center + Vector2(180.0, 220.0), world, true)
		var tring: Dictionary = st.building_selection_ring(tb)
		_check(float(tring.radius) >= 17.0 and float(tring.radius) <= 24.0, "%s 1x1 ring clamped to base (%.1f)" % [tid, float(tring.radius)])
		tb.free()
	# Infantry & small units must not inherit a tank-sized 17.6 floor.
	for ucase in [["E1", 8.0, 10.0], ["DOG", 8.0, 10.0], ["C4GDI_ENGINEER", 10.0, 12.0], ["MTNK", 17.0, 20.0]]:
		var ud: Dictionary = GameData.get_unit(ucase[0])
		if ud.is_empty(): continue
		var uu = preload("res://scripts/units/unit.gd").new()
		uu.setup(ud, "ally", center + Vector2(140.0, 180.0), "")
		var ur: float = st.unit_selection_ring_radius(uu)
		var aring: Dictionary = st.actor_selection_ring(uu)
		_check(ur >= float(ucase[1]) and ur <= float(ucase[2]) and is_equal_approx(float(aring.radius), ur), "%s unit ring proportional (%.1f)" % [ucase[0], ur])
		uu.free()

	# 2D MCV deploy shift, 2D yard repack reverse-buildup, and 2D building sale 3D billboard house color.
	const Transition = preload("res://scripts/world/construction_transition.gd")
	const SaleFx = preload("res://scripts/buildings/building_sale_fx.gd")
	var yard = world._place_building("NACNST", "enemy", center + Vector2(-240.0, 220.0), true)
	_check(yard != null and not yard._buildup_art.is_empty(), "spawned enemy NACNST for 3D transition tests")
	if yard != null and not yard._buildup_art.is_empty():
		var ykey: int = yard.get_instance_id()
		st._spawn_building_proxy(ykey, yard)
		yard._buildup_play = 0.0
		yard.special.mcv_make_shift = Vector2(24.0, -14.0)
		st._update_building_proxy(ykey, yard)
		var yrec: Dictionary = st._building_proxies[ykey]
		var shifted_base: Vector2 = yrec.body_base_px
		yard.special.erase("mcv_make_shift")
		st._update_building_proxy(ykey, yard)
		var neutral_base: Vector2 = yrec.body_base_px
		_check((shifted_base - neutral_base).is_equal_approx(Vector2(24.0, -14.0)), "3D stage applies MCV deployment_shift during buildup")
		yard.special.mcv_make_shift = Vector2(24.0, -14.0)
		yard._buildup_play = GameData.ra2_buildup_seconds() * 0.999
		st._update_building_proxy(ykey, yard)
		_check((yrec.body_base_px - neutral_base).length() < 0.05, "3D stage MCV deployment_shift settles to zero near completion")

		var smcv = world.spawn_unit("SMCV", "enemy", center + Vector2(-240.0, 220.0))
		_check(smcv != null, "spawned enemy SMCV for repack animation test")
		if smcv != null:
			var ukey: int = smcv.get_instance_id()
			st._spawn_unit_proxy(ukey, smcv)
			Transition.repacking(smcv, yard)
			st._update_unit_proxy(ukey, smcv)
			var urec: Dictionary = st._unit_proxies[ukey]
			var mk_count := int(yard._buildup_art.get("count", 0))
			var start_f := int(urec.get("body_frame", -1))
			_check(is_same(urec.get("body_art"), yard._buildup_art) and start_f == mk_count - 1, "3D stage renders NACNSTMK last frame when SMCV starts repacking")
			_check(bool(urec.mat.get_shader_parameter("apply_house_remap")) and Color(urec.mat.get_shader_parameter("house_color")).is_equal_approx(Color(smcv._col.r, smcv._col.g, smcv._col.b, 1.0)), "3D stage repack billboard preserves faction house color")
			_check(not urec.tur_quad.visible, "3D stage hides unit turret during repack animation")
			Transition.tick(smcv, GameData.ra2_buildup_seconds() * 0.5)
			st._update_unit_proxy(ukey, smcv)
			var mid_f := int(urec.get("body_frame", -1))
			_check(mid_f >= 0 and mid_f < start_f, "3D stage repack frame counts backward (%d -> %d)" % [start_f, mid_f])
			Transition.tick(smcv, GameData.ra2_buildup_seconds() * 2.0)
			st._update_unit_proxy(ukey, smcv)
			_check(urec.has("ordinary") and urec.ordinary.id == "SMCV" and urec.vehicle.visible and not urec.quad.visible, "3D stage restores SMCV mesh after repack completes")
			st._unit_proxies[ukey].root.free()
			st._unit_proxies.erase(ukey)
			world.units.erase(smcv)
			smcv.free()

		var sale_fx = SaleFx.play(yard)
		_check(sale_fx != null and sale_fx.house_color.is_equal_approx(yard._col) and sale_fx.side == "enemy", "BuildingSaleFx records sold building house color and side")
		if sale_fx != null:
			var fx_id: int = sale_fx.get_instance_id()
			st._sync_sale_proxies()
			_check(st._sale_proxies.has(fx_id), "3D stage spawns 3D billboard proxy for 2D BuildingSaleFx")
			if st._sale_proxies.has(fx_id):
				var sfx_rec: Dictionary = st._sale_proxies[fx_id]
				var sfx_mat: ShaderMaterial = sfx_rec.mat
				_check(sfx_rec.root.visible and sfx_mat.get_shader_parameter("sprite_tex") == yard._buildup_art.get("tex"), "3D sale proxy binds buildup sprite texture")
				_check(bool(sfx_mat.get_shader_parameter("apply_house_remap")) and Color(sfx_mat.get_shader_parameter("house_color")).is_equal_approx(Color(yard._col.r, yard._col.g, yard._col.b, 1.0)), "3D sale proxy remaps to sold building house color")
				var f_before := int(sfx_rec.get("frame", -1))
				sale_fx._process(0.4)
				st._sync_sale_proxies()
				var f_after := int(sfx_rec.get("frame", -1))
				_check(f_after < f_before or sale_fx.frame < 0, "3D sale proxy tracks reverse sale frames (%d -> %d)" % [f_before, f_after])
			sale_fx.free()
			st._sync_sale_proxies()
			_check(not st._sale_proxies.has(fx_id), "3D stage cleans up sale proxy after BuildingSaleFx ends")

		st._building_proxies[ykey].root.free()
		st._building_proxies.erase(ykey)
		world.buildings.erase(yard)
		yard.free()

	# 2D RA2 building on 3D stage: art_center() must match 2D draw_center even when battle.visible == false,
	# and billboard root must anchor on footprint centroid depth_anchor() with matching art_shift.
	var air_d: Dictionary = GameData.get_building("GAAIRC")
	if not air_d.is_empty():
		var air := preload("res://scripts/buildings/building.gd").new()
		air.setup(air_d, "enemy", center + Vector2(-120.0, 260.0), world, true)
		air._buildup_play = -1.0
		air.under_construction = false
		air._art_source = {}
		air._art_frame = -1
		var expected_ac: Vector2 = RA2Art.draw_center(air.global_position, air._ra2, air.radius, air.body_anchor_frames(0), 0.0, air.RA2_SPRITE_SCALE)
		_check(air.art_center().is_equal_approx(expected_ac) and air.art_center().distance_to(air.global_position) > 100.0, "3D hidden 2D GAAIRC art_center matches 2D draw_center")
		var akey: int = air.get_instance_id()
		st._spawn_building_proxy(akey, air)
		st._update_building_proxy(akey, air)
		var arec: Dictionary = st._building_proxies[akey]
		var expected_root: Vector3 = st.world_2d_to_3d(air.depth_anchor(), false, 0.0)
		_check(arec.root.position.is_equal_approx(expected_root), "3D RA2 GAAIRC billboard anchors on footprint centroid depth_anchor")
		var fp_rot: Vector2 = (air.depth_anchor() - air.global_position).rotated(-Iso.eff_angle())
		var expected_shift := Vector2(fp_rot.x, fp_rot.y / Building.ART_GROUND_K)
		_check(Vector2(arec.get("art_shift", Vector2.ZERO)).is_equal_approx(expected_shift), "3D RA2 GAAIRC records inverse art_shift matching depth_anchor")
		st._building_proxies[akey].root.free()
		st._building_proxies.erase(akey)
		air.free()

	# 3D tactical range rings: follow interpolated unit visual position and draw dashed rings for min_range.
	var RangeProbe := preload("res://scripts/world/ra3_stage_2d_fx.gd")
	var v3 = world.spawn_unit("V3", "ally", center + Vector2(120.0, -140.0))
	if v3 != null:
		v3.motion_pose.previous_position = v3.global_position - Vector2(40.0, 0.0)
		v3.selected = true
		world.selected_units = [v3]
		var canvas := Control.new()
		var solid_calls: Array = []
		var dashed_calls: Array = []
		var fb_probe := _RangeFeedbackProbe.new(solid_calls, dashed_calls)
		RangeProbe._draw_tactical_ranges(fb_probe, st, canvas, world)
		var expected_vis: Vector2 = st.actor_visual_position(v3) + v3.bridge_contact_offset()
		_check(solid_calls.size() == 1 and Vector2(solid_calls[0].center).is_equal_approx(expected_vis) and is_equal_approx(float(solid_calls[0].radius), v3.attack_range), "3D tactical range ring uses interpolated unit visual position")
		_check(dashed_calls.size() == 1 and is_equal_approx(float(dashed_calls[0].radius), v3.min_range) and Color(dashed_calls[0].color).is_equal_approx(preload("res://scripts/world/attack_range_preview.gd").BLIND), "3D tactical min_range uses dashed blind ring")
		v3.fire_stance = "none"
		solid_calls.clear()
		dashed_calls.clear()
		RangeProbe._draw_tactical_ranges(fb_probe, st, canvas, world)
		_check(dashed_calls.size() == 1 and Color(dashed_calls[0].color).is_equal_approx(preload("res://scripts/world/attack_range_preview.gd").INACTIVE), "3D tactical min_range turns INACTIVE when fire_stance is none")
		world.selected_units.clear()
		canvas.free()
		world.units.erase(v3)
		v3.free()

	print("RESULT checks=%d failed=%d" % [_checks, _failed])
	get_tree().quit(0 if _failed == 0 else 1)

class _RangeFeedbackProbe extends RefCounted:
	var _solid: Array
	var _dashed: Array
	func _init(solid: Array, dashed: Array) -> void:
		_solid = solid
		_dashed = dashed
	func draw_ring(_stage, _canvas, pos: Vector2, radius: float, color: Color) -> void:
		_solid.append({"center": pos, "radius": radius, "color": color})
	func draw_dashed_ring(_stage, _canvas, pos: Vector2, radius: float, color: Color, width: float = 2.0) -> void:
		_dashed.append({"center": pos, "radius": radius, "color": color, "width": width})
