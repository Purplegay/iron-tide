extends Node

const Ra3SovietT1 = preload("res://scripts/units/ra3_soviet_t1.gd")
const Ra3SovietTech = preload("res://scripts/units/ra3_soviet_tech.gd")
const Ra3SovietModes = preload("res://scripts/units/ra3_soviet_modes.gd")
const TankBeam = preload("res://scripts/units/ra3_tank_beam.gd")
const TankMuzzle = preload("res://scripts/units/ra3_tank_muzzle.gd")

var _checks := 0
var _failed := 0

func _check(ok: bool, label: String) -> void:
	_checks += 1
	if not ok:
		_failed += 1
		print("FAIL ", label)

func _ready() -> void:
	call_deferred("_run")

func _run() -> void:
	# 1. Verify retail asset bank completeness
	var bank := Ra3SovietWeaponFx.bank()
	_check(bank.get("effects", {}).size() >= 60, "retail FXList bank loaded (%d)" % bank.get("effects", {}).size())
	_check(bank.get("particles", {}).size() >= 110, "retail ParticleSystem bank loaded (%d)" % bank.get("particles", {}).size())
	_check(bank.get("lasers", {}).has("R3S_HAMMER") and bank.get("lasers", {}).has("R3S_DRONE") and bank.get("lasers", {}).has("R3S_NAT"), "retail LaserDraw specs loaded")
	_check(bank.get("streams", {}).has("R3S_DESOL"), "retail Desolator StreamDraw loaded")
	for mdl in ["EXSovMortar", "FXDesolatorBlatProjectile", "FX_Bomb", "FX_RPG", "SP_Torpedo", "SUAntiStructureVehicle_Missle", "SUAntiVehicleInfantry_Mine", "SUKirovBomb", "SUMOLOTOV", "SUMirvRocket_Missle"]:
		var pieces := Ra3SovietWeaponFx._load_proj_model(mdl)
		_check(not pieces.is_empty(), "3D projectile mesh loaded: " + mdl)

	# 2. Boot 3D stage skirmish on ra3_infinity_isle
	var cfg := GameData.skirmish_default_config()
	cfg.map_layout = "ra3_infinity_isle"
	cfg.fog_of_war = false
	cfg.faction = "ra3_soviet"
	BattleRequest.configure_skirmish(MatchRules.EXTENDED, cfg)
	var screen = load("res://scenes/battle.tscn").instantiate()
	add_child(screen)
	for _i in 4:
		await get_tree().physics_frame
	var world = screen.battle
	var st = world.stage_3d
	var is_gpu := DisplayServer.get_name() != "headless"
	if is_gpu:
		_check(st != null and st.ready_ok, "3d stage ready")
		if st == null or not st.ready_ok:
			print("RA3_SOVIET_WEAPON_FX_GPU checks=%d failed=%d" % [_checks, _failed])
			get_tree().quit(1)
			return

	var base_pt: Vector2 = preload("res://scripts/world/native_maps.gd").start("ra3_infinity_isle", false)
	var center := base_pt + Vector2(260, 190)
	if st != null and st.ready_ok:
		st.set_camera_pose(center + Vector2(15, 0), 45.0, 36.0, 82.0)
	world.clear_selection()

	# Spawn targets column on right (wide enough that fast V4/Desolator/Mortar 3D projectiles are mid-flight)
	var targets := []
	for ti in 6:
		var t = world.spawn_unit("HTNK", "enemy", center + Vector2(180, -165 + ti * 65))
		t.max_hp = 50000.0; t.hp = 50000.0; t._cd_timer = 99.0
		targets.append(t)

	# Spawn showcase lineup of RA3 Soviet T1 + Tech units & defenses on left
	var coil = world._place_building("R3S_COIL", "ally", center + Vector2(-175, -155), true)
	var sentry = world._place_building("R3S_SENTRY", "ally", center + Vector2(-175, -90), true)
	var troop = world.spawn_unit("R3S_TROOP", "ally", center + Vector2(-115, -155))
	var ray = world.spawn_unit("R3S_RAY", "ally", center + Vector2(-115, -100))
	var hammer_gun = world.spawn_unit("R3S_HAMMER", "ally", center + Vector2(-115, -45))
	var hammer_leech = world.spawn_unit("R3S_HAMMER", "ally", center + Vector2(-115, 10))
	var drone = world.spawn_unit("R3S_DRONE", "ally", center + Vector2(-115, 65))
	var desol_spray = world.spawn_unit("R3S_DESOL", "ally", center + Vector2(-115, 120))
	var desol_blat = world.spawn_unit("R3S_DESOL", "ally", center + Vector2(-155, 165))
	var sickle = world.spawn_unit("R3S_SICKLE", "ally", center + Vector2(-190, -20))
	var v4 = world.spawn_unit("R3S_V4", "ally", center + Vector2(-245, 45))
	var bike_mortar = world.spawn_unit("R3S_BIKE", "ally", center + Vector2(-215, 105))
	var cons_molo = world.spawn_unit("R3S_CONS", "ally", center + Vector2(-50, 155))
	var flak_mine = world.spawn_unit("R3S_FLAK", "ally", center + Vector2(140, 155))
	var nat = world.spawn_unit("R3S_NAT", "ally", center + Vector2(-190, 165))
	var twin = world.spawn_unit("R3S_TWIN", "ally", center + Vector2(-95, -145))
	var kirov = world.spawn_unit("R3S_KIROV", "ally", center + Vector2(-25, -45))
	var dread = world.spawn_unit("R3S_DREAD", "ally", center + Vector2(-260, -110))

	# Switch alt modes
	Ra3SovietTech.apply_mode(hammer_leech, true)
	Ra3SovietT1.set_mode(drone, true)
	Ra3SovietTech.apply_mode(desol_blat, true)
	Ra3SovietTech.apply_mode(bike_mortar, true)
	Ra3SovietT1.set_mode(cons_molo, true)
	Ra3SovietT1.set_mode(flak_mine, true)

	var shooters := [
		[troop, targets[0]], [ray, targets[1]], [hammer_gun, targets[1]], [hammer_leech, targets[2]],
		[drone, targets[3]], [desol_spray, targets[4]], [desol_blat, targets[5]],
		[sickle, targets[2]], [v4, targets[3]], [bike_mortar, targets[4]],
		[cons_molo, targets[5]], [flak_mine, targets[5]], [nat, targets[5]],
		[twin, targets[0]], [kirov, targets[2]], [dread, targets[1]],
	]
	for pair in shooters:
		var u = pair[0]; var tgt = pair[1]
		u.max_hp = 50000.0; u.hp = 50000.0; u._cd_timer = 99.0
		var ang: float = u.global_position.direction_to(tgt.global_position).angle()
		u.hull_angle = ang; u.turret_angle = ang
		u.attack_target = tgt

	for _f in 3:
		await get_tree().physics_frame
		if st != null and st.ready_ok:
			st._sync_entities(0.016)

	# Fire all units & buildings simultaneously!
	if coil != null:
		coil.attack_target = targets[0]
		coil._fire()
	if sentry != null:
		sentry.attack_target = targets[1]
		sentry._fire()
	for pair in shooters:
		var u = pair[0]; var tgt = pair[1]
		if u == drone:
			Ra3SovietModes.hold(drone, tgt)
		elif u == nat:
			u.special.bomb_target = tgt
			u.special.bomb_delay = 3.0
		else:
			u._fire_shot(tgt, true)
	# Also trigger an impact blast sample (V4 & Magnetic Mine)
	Ra3SovietWeaponFx.play_fx(world, targets[3].global_position + Vector2(-20, -10), "FX_SOV_V4Explosion")
	Ra3SovietWeaponFx.play_fx(world, targets[5].global_position + Vector2(-10, 12), "FX_SOV_FlakTrooper_MagneticMineExplosion")

	for _s in 1:
		await get_tree().physics_frame
		if st != null and st.ready_ok:
			st._sync_entities(0.016)

	if is_gpu and st != null and st.ready_ok:
		st._overlay_2d.queue_redraw()
		await RenderingServer.frame_post_draw
		await RenderingServer.frame_post_draw

		var kinds := {}
		for rec in st.projectile_layer._nodes.values():
			var k: String = str(rec.get("kind", ""))
			kinds[k] = int(kinds.get(k, 0)) + 1
		var legacy_spheres := 0
		for sm in st._proj_proxies:
			if is_instance_valid(sm) and sm.visible:
				legacy_spheres += 1
		var beams := 0
		var muzzles := 0
		var streams := 0
		for fx in world.effects_root.get_children():
			if fx is TankBeam: beams += 1
			elif fx is TankMuzzle: muzzles += 1
			elif fx is Ra3SovietWeaponFx.Ra3SovietStreamFx: streams += 1
		print("RA3_SOVIET_WEAPON_FX kinds=", kinds, " legacy_spheres=", legacy_spheres,
			" beams=", beams, " muzzles=", muzzles, " streams=", streams,
			" ra3_fx_visuals=", st.feedback.ra3_fx_visuals)
		_check(legacy_spheres == 0, "zero legacy yellow spheres")
		_check(int(kinds.get("fallback", 0)) == 0, "zero fallback spheres across all R3S weapons")
		_check(beams >= 5, "retail lightning & LaserDraw beams active (coil/troop/ray/hammer/drone)")
		_check(streams >= 1, "retail Desolator StreamDraw active")
		_check(int(kinds.get("ra3_molotov", 0)) >= 1, "retail 3D SUMOLOTOV active")
		_check(int(kinds.get("ra3_sov_suantiStructurevehicle_missle".to_lower(), 0)) >= 1, "retail 3D V4 missile active")
		_check(int(kinds.get("ra3_sov_fxdesolatorblatprojectile", 0)) >= 1, "retail 3D Desolator blat projectile active")
		_check(int(kinds.get("ra3_sov_exsovmortar", 0)) >= 1, "retail 3D Mortarcycle mortar active")
		_check(st.feedback.ra3_fx_visuals >= 15, "all RA3 Soviet FX projected on 3D stage")

		var uargs := OS.get_cmdline_user_args()
		var cap_idx := uargs.find("--capture")
		if cap_idx >= 0 and cap_idx + 1 < uargs.size():
			var img := get_viewport().get_texture().get_image()
			if img != null:
				img.save_png(uargs[cap_idx + 1])
				print("CAPTURED ", uargs[cap_idx + 1])

	print("RA3_SOVIET_WEAPON_FX_GPU checks=%d failed=%d" % [_checks, _failed])
	get_tree().quit(0 if _failed == 0 else 1)
