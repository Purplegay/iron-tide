extends "res://tests/allied_abilities_regression.gd"
const Flight = preload("res://scripts/units/dread_missile.gd")
const Weapons = preload("res://scripts/units/soviet_advanced.gd")
const SovietSpec = preload("res://scripts/units/soviet_specials.gd")

func exercise_mode(mode: String) -> void:
	if mode != MatchRules.EXTENDED: return
	setup_logistics_scene(mode, "苏俄")
	if battle.fog != null: battle.fog.free(); battle.fog = null
	var start := Vector2(1620, 1320)

	# 1. Verify 3D pitch atlases (1x + 2x detail) and V3TAKOFF asset load cleanly
	for id in ["V3ROCKET", "DMISL", "CMISL"]:
		var pa := Flight.pitch_art(id)
		check(not pa.is_empty() and pa.get("tex") != null and pa.get("detail_tex") != null and int(pa.get("poses", 0)) == 15, id + " 3D pitch atlas + 2x detail loaded")
	var tk := RA2Art.fx("V3TAKOFF")
	check(not tk.is_empty() and tk.get("tex") != null and int(tk.get("count", 0)) == 20, "V3TAKOFF native SHP loaded")
	for hull_id in ["DRED_L", "DRED_R"]:
		var ha := RA2Art.art(hull_id)
		check(not ha.is_empty() and ha.get("tex") != null and ha.get("detail_tex") != null, hull_id + " single-rail hull + 2x detail loaded")

	# 2. V3: 32 facings socket match (V3 == V3WO), 3D pitch progression, V3TAKOFF on release, smooth visual yaw
	var truck = actor("V3", "ally", start)
	var heading := Iso.eff_angle() + PI * 0.75
	truck.hull_angle = heading
	truck.turret_angle = heading
	var target = actor("MTNK", "enemy", start + Vector2.from_angle(heading + 0.5) * 600.0)
	Weapons.launch(truck, target)
	var rocket = battle.units.filter(func(u): return u.unit_id == "V3ROCKET")[0]
	rocket.set_physics_process(false)
	check(truck._ra2.key == "V3WO", "V3 switches to V3WO on launch")
	check(Flight.pose(rocket, rocket.logistics.air_lift) == Transform2D.IDENTITY, "V3ROCKET uses 3D pitch atlas without 2D warp")
	var init_pitch_idx := Flight.pitch_index("V3ROCKET", rocket.special.flight.pitch)
	check(init_pitch_idx == 7, "V3 starts at 18.9 deg pitch slot", init_pitch_idx)
	for yaw in 32:
		truck.hull_angle = Iso.eff_angle() + yaw * TAU / 32.0
		rocket.special.flight.elapsed = 0.0
		Flight.prepare(rocket, truck, 0.0)
		Flight.advance(rocket, rocket.special.flight, 2.0)
		var nozzle := Iso.dir(rocket.position - truck.position) + Flight.exhaust_offset(rocket)
		var v3_sock := Flight.tail_pixel(rocket, RA2Art.art("V3"), truck.radius, truck.hull_angle)
		var v3wo_sock := Flight.tail_pixel(rocket, RA2Art.art("V3WO"), truck.radius, truck.hull_angle)
		check(nozzle.distance_to(v3_sock) < 0.05 and nozzle.distance_to(v3wo_sock) < 0.05, "V3 nozzle locked to both V3 and V3WO rail facing " + str(yaw))
	# Advance to release and verify V3TAKOFF + smooth visual yaw
	truck.hull_angle = heading
	rocket.special.flight.elapsed = 0.0
	Flight.prepare(rocket, truck, 0.0)
	var before_fx: int = battle.effects_root.get_child_count()
	Weapons.fly(rocket, 3.95)
	check(Flight.pitch_index("V3ROCKET", rocket.special.flight.pitch) == 11, "V3 raises to 45 deg pitch slot before release")
	Weapons.fly(rocket, 0.1)
	check(rocket.special.flight.phase == "boost", "V3 enters boost after 4s rack tilt")
	var takeoff_fx: Array = battle.effects_root.get_children().slice(before_fx).filter(func(n): return n is Ra2Fx and str(n.anim.get("image", "")) == "V3TAKOFF")
	check(not takeoff_fx.is_empty(), "V3 spawns V3TAKOFF on release")
	var vis_h := Flight.visual_heading(rocket)
	check(absf(angle_difference(vis_h, float(rocket.special.flight.rail_heading))) < absf(angle_difference(rocket.hull_angle, float(rocket.special.flight.rail_heading))), "V3 visual yaw blends smoothly from rail heading after release")

	# 3. Dreadnought: single-rail hull swap (DRED -> DRED_L -> DREDWO -> DRED_R -> DRED), 3D pitch & V3TAKOFF
	var ship = actor("DRED", "ally", start + Vector2(0, 500))
	ship.hull_angle = heading
	check(ship._ra2.key == "DRED", "DRED starts loaded with both missiles")
	Weapons.launch(ship, target)
	check(ship._ra2.key == "DRED_L", "DRED switches to DRED_L after launching port slot 0", ship._ra2.key)
	var m0 = ship.special.raising_missile_0
	m0.set_physics_process(false)
	var m0_nozzle := Iso.dir(m0.position - ship.position) + Flight.exhaust_offset(m0)
	var m0_sock := Flight.carrier_socket(m0, ship._ra2, ship.radius, ship.hull_angle, 0)
	check(m0_nozzle.distance_to(m0_sock) < 0.05, "DRED port missile nozzle aligns with port rail")
	Weapons.launch(ship, target)
	check(ship._ra2.key == "DREDWO", "DRED switches to DREDWO when both slots busy", ship._ra2.key)
	var m1 = ship.special.raising_missile_1
	m1.set_physics_process(false)
	var m1_nozzle := Iso.dir(m1.position - ship.position) + Flight.exhaust_offset(m1)
	var m1_sock := Flight.carrier_socket(m1, ship._ra2, ship.radius, ship.hull_angle, 1)
	check(m1_nozzle.distance_to(m1_sock) < 0.05, "DRED starboard missile nozzle aligns with starboard rail")
	# Release m0 and confirm V3TAKOFF
	var d_before_fx: int = battle.effects_root.get_child_count()
	Weapons.fly(m0, 5.4)
	check(m0.special.flight.phase != "rack", "DMISL releases after pause + tilt")
	var d_takeoff: Array = battle.effects_root.get_children().slice(d_before_fx).filter(func(n): return n is Ra2Fx and str(n.anim.get("image", "")) == "V3TAKOFF")
	check(not d_takeoff.is_empty(), "DMISL spawns V3TAKOFF on release")
	# Simulate slot 0 reloaded while slot 1 still empty -> DRED_R
	ship.special.missile_racks = [0.0, 2.0]
	Weapons.sync_rack(ship)
	check(ship._ra2.key == "DRED_R", "DRED shows DRED_R when port ready and starboard empty", ship._ra2.key)
	ship.special.missile_racks = [0.0, 0.0]
	Weapons.sync_rack(ship)
	check(ship._ra2.key == "DRED", "DRED returns to DRED when both reloaded", ship._ra2.key)

	# 4. Boomer (BSUB -> CMISL): vertical 90 deg launch, tube clip during windup, V3TAKOFF, V3TRAIL, pitch curve
	var sub = actor("BSUB", "ally", start + Vector2(300, 500))
	sub.hull_angle = 0.0
	var cm_target = actor("MTNK", "enemy", sub.position + Vector2(600, 0))
	sub.attack_target = cm_target
	sub._fire_shot(cm_target)
	var cm0 = battle.units.filter(func(u): return u.unit_id == "CMISL")[0]
	cm0.set_physics_process(false)
	check(cm0.uses_missile_pitch(), "CMISL uses 3D missile pitch renderer")
	check(int(cm0.special.flight.get("tube_slot", -1)) == 0, "First CMISL uses forward tube 0")
	check(Flight.pitch_index("CMISL", Flight.missile_pitch(cm0)) == 14, "CMISL starts vertical 90 deg")
	check(Flight.tube_clip_y(cm0) < INF, "CMISL clips tail below sub deck during windup")
	var cm_before_fx: int = battle.effects_root.get_child_count()
	Weapons.fly(cm0, 1.4)
	var cm_takeoff: Array = battle.effects_root.get_children().slice(cm_before_fx).filter(func(n): return n is Ra2Fx and str(n.anim.get("image", "")) == "V3TAKOFF")
	check(not cm_takeoff.is_empty(), "CMISL spawns V3TAKOFF when clearing tube")
	Weapons.fly(cm0, 0.5)
	var cm_smoke: Array = battle.effects_root.get_children().slice(cm_before_fx).filter(func(n): return n is Ra2Fx and str(n.anim.get("image", "")) == "V3TRAIL")
	check(not cm_smoke.is_empty(), "CMISL emits V3TRAIL smoke in flight")
	check(Flight.missile_pitch(cm0) < deg_to_rad(85.0), "CMISL pitches over smoothly after vertical launch")
	sub._fire_shot(cm_target)
	var cm1 = battle.units.filter(func(u): return u.unit_id == "CMISL" and u != cm0)[0]
	check(int(cm1.special.flight.get("tube_slot", -1)) == 1, "Second CMISL alternates to aft tube 1")

	# 5. Nuclear Silo (NAMISL -> NKMSLUP): aligns with NAMISL_G nose and clips below lip y=106
	var silo = battle._place_building("NAMISL", "ally", start + Vector2(-400, 0), true)
	var lip := SovietSpec.silo_lip_offset()
	var sbase := SovietSpec.silo_base()
	check(is_equal_approx(lip.x, sbase.x + 117.5) and is_equal_approx(lip.y, sbase.y + 106.0), "NAMISL lip matches retail NAMISL_G/H opening")
	var launch_rec := SovietSpec.launch_record(silo, start + Vector2(600, 0))
	var pose0 := SovietSpec.missile_pose(launch_rec)
	check(pose0.image == "NKMSLUP" and pose0.lift < 1.0, "Nuke starts at base of silo ascent")
	# At lift=0, visible_h should be lip_y - top_y = 106 - 3 = 103px (< full 153px height, clipping bottom 50px inside well)
	var art_nuke := RA2Art.fx("SILO_MISSILES")
	check(not art_nuke.is_empty() and float(art_nuke.cell.y) > 103.0, "NKMSLUP bottom 50px clipped by silo lip at lift=0")
	# Also verify live NUKEPUFF stays at or above silo lip while missile emerges from well
	battle.allied_state.soviet_nukes = [launch_rec]
	var nuke_fx_before: int = battle.effects_root.get_child_count()
	SovietSpec.tick_world(battle, 0.4)
	var nuke_puffs: Array = battle.effects_root.get_children().slice(nuke_fx_before).filter(func(n): return n is Ra2Fx and str(n.anim.get("image", "")) == "NUKEPUFF")
	check(not nuke_puffs.is_empty() and nuke_puffs[0].draw_offset.y <= lip.y + 0.01, "NUKEPUFF spawns at silo lip rather than below well")

	screen.free(); await get_tree().process_frame
