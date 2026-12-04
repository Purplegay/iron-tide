extends Node

const Ra3Soviet = preload("res://scripts/units/ra3_soviet.gd")
const Ra3SovietT1 = preload("res://scripts/units/ra3_soviet_t1.gd")
const SovietFeedback = preload("res://scripts/units/ra3_soviet_feedback.gd")
const Ra3Riot = preload("res://scripts/units/ra3_riot.gd")
const GunshipTracer = preload("res://scripts/units/ra3_gunship_tracer.gd")
const YurikoFx = preload("res://scripts/units/yuriko_power_fx.gd")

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
	_check(st != null and st.ready_ok, "3d stage ready")
	if st == null or not st.ready_ok:
		get_tree().quit(1)
		return

	var base_pt: Vector2 = preload("res://scripts/world/native_maps.gd").start("ra3_infinity_isle", false)
	var center := base_pt + Vector2(240, 180)
	st.set_camera_pose(center + Vector2(10, 0), 45.0, 36.0, 74.0)
	world.clear_selection()

	# Spawn full RA3 showcase lineup on left, enemy tank targets on right
	var mirage = world.spawn_unit("R3MIRAGE", "ally", center + Vector2(-120, -140))
	var tesla = world.spawn_unit("R3TESLA", "ally", center + Vector2(-120, -70))
	var apoc_gun = world.spawn_unit("R3APOC", "ally", center + Vector2(-120, 10))
	var apoc_harp = world.spawn_unit("R3APOC", "ally", center + Vector2(-120, 90))
	var reaper = world.spawn_unit("R3REAPER", "ally", center + Vector2(-210, -105))
	var future_bolt = world.spawn_unit("R3FUTURE", "ally", center + Vector2(-210, -10))
	var future_riot = world.spawn_unit("R3FUTURE", "ally", center + Vector2(-210, 85))
	var harbinger = world.spawn_unit("R3HARBINGER", "ally", center + Vector2(-20, -155))
	var conscript = world.spawn_unit("R3S_CONS", "ally", center + Vector2(-35, 145))

	var targets := []
	for ti in 5:
		var t = world.spawn_unit("FV", "enemy", center + Vector2(95, -140 + ti * 70))
		t.max_hp = 20000.0
		t.hp = 20000.0
		t._cd_timer = 99.0
		targets.append(t)

	var pairs := [
		[mirage, targets[0]],
		[tesla, targets[1]],
		[apoc_gun, targets[2]],
		[apoc_harp, targets[3]],
		[reaper, targets[1]],
		[future_bolt, targets[2]],
		[future_riot, targets[3]],
		[harbinger, targets[0]],
		[conscript, targets[4]],
	]
	for pair in pairs:
		var u = pair[0]
		var tgt = pair[1]
		u.max_hp = 20000.0
		u.hp = 20000.0
		var ang: float = u.global_position.direction_to(tgt.global_position).angle()
		u.hull_angle = ang
		u.turret_angle = ang
		# Native mounts have independent cooldowns. Suppress automatic volleys during setup.
		u.fire_stance = "none"
		u._cd_timer = 99.0

	# Switch conscript to Molotov mode and apoc_harp to Magnetic Harpoon mode
	Ra3SovietT1.set_mode(conscript, true)
	apoc_harp.special["soviet_mode"] = true

	for _f in 3:
		await get_tree().physics_frame
		st._sync_entities(0.016)

	for pair in pairs:
		pair[0].fire_stance = "free"
	# Trigger attacks across all RA3 unit families simultaneously
	mirage.attack_target = targets[0]
	Ra3Mirage.shoot(mirage, targets[0], mirage.weapon, float(mirage.weapon.get("damage", 100.0)), mirage.bonuses)

	tesla.attack_target = targets[1]
	_check(Ra3Soviet.fire(tesla), "tesla tank fired electric bolts")

	# Re-establish aim after collision resolution, before direct fire without an AI tick.
	apoc_gun.attack_target = targets[2]
	apoc_gun.turret_angle = apoc_gun.global_position.angle_to_point(targets[2].global_position)
	_check(apoc_gun._weapon_target_valid(targets[2]), "apocalypse main cannon target in range")
	_check(apoc_gun._weapon_aligned(targets[2]), "apocalypse main cannon aligned")
	_check(Ra3Soviet.fire(apoc_gun), "apocalypse tank fired main cannons")

	apoc_harp.attack_target = targets[3]
	_check(Ra3Soviet.fire(apoc_harp), "apocalypse tank engaged magnetic harpoon")

	reaper.attack_target = targets[1]
	_check(Ra3Soviet.fire(reaper), "reaper fired 3D rockets")

	Ra3Expansion.shoot(future_bolt, targets[2])
	_check(Ra3Riot.begin(future_riot, targets[3].global_position), "future tank fired riot beams")
	future_riot.special.ra3_riot_unpack = 0.0

	Ra3Expansion.shoot(harbinger, targets[0])
	GunshipTracer.spawn(harbinger, targets[0].global_position)

	conscript._fire_shot(targets[4], 0)
	SovietFeedback.show_at(world, targets[4].global_position + Vector2(-25, 0), "fire")
	SovietFeedback.show_at(world, center + Vector2(20, 140), "ray")
	YurikoFx.show_fx(world, targets[2].global_position + Vector2(0, -25), "FX_JapanPsyonicMind", targets[2])

	# Advance 3 physics steps so beams, particles, harpoon, subviewports & projectiles are live mid-flight
	for _s in 3:
		await get_tree().physics_frame
		st._sync_entities(0.016)
	st._overlay_2d.queue_redraw()
	if DisplayServer.get_name() != "headless":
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
	print("RA3_STAGE_3D_FX kinds=", kinds, " legacy_spheres=", legacy_spheres,
		" ra3_fx_visuals=", st.feedback.ra3_fx_visuals,
		" glow_layers=", st.feedback._glow_layers.size(),
		" transient_layers=", st.feedback._transient_layers.size())

	_check(legacy_spheres == 0, "zero legacy yellow spheres")
	_check(int(kinds.get("fallback", 0)) == 0, "zero fallback spheres for RA3 units")
	_check(int(kinds.get("ra3_molotov", 0)) >= 1, "conscript molotov uses custom glowing 3D orb")
	if DisplayServer.get_name() != "headless":
		_check(st.feedback.ra3_fx_visuals >= 10, "all RA3 VFX families projected on 3D stage")
		_check(st.feedback._glow_layers.size() >= 1, "additive glow layers active")
		_check(st.feedback._transient_layers.size() >= 1, "transient shader layers active (prism/harpoon/riot/particles)")
		_check(st.actor_muzzle_pose_3d(mirage.get_instance_id(), "FX_WEAPON_01", -1) != Transform3D.IDENTITY, "mirage 3d muzzle pose resolved")
		_check(st.actor_muzzle_pose_3d(tesla.get_instance_id(), "FX_WEAPON_01", -1) != Transform3D.IDENTITY, "tesla 3d muzzle pose resolved")
		_check(st.actor_muzzle_pose_3d(apoc_gun.get_instance_id(), "FX_MUZZLEFLASH01", -1) != Transform3D.IDENTITY, "apocalypse 3d muzzle pose resolved")
		_check(st.actor_muzzle_pose_3d(apoc_harp.get_instance_id(), "FX_HARPOON", -1) != Transform3D.IDENTITY, "apocalypse harpoon 3d muzzle pose resolved")
		_check(st.actor_muzzle_pose_3d(future_riot.get_instance_id(), "FX_WEAPON_01", -1) != Transform3D.IDENTITY, "future tank 3d muzzle pose resolved")
		_check(get_tree().get_nodes_in_group(&"ra3_future_beams").size() >= 1, "future tank riot beam spawned and active")

	var uargs := OS.get_cmdline_user_args()
	var cap_idx := uargs.find("--capture")
	if cap_idx >= 0 and cap_idx + 1 < uargs.size() and DisplayServer.get_name() != "headless":
		var img := get_viewport().get_texture().get_image()
		if img != null:
			var out_p := uargs[cap_idx + 1]
			img.save_png(out_p)
			print("CAPTURED ", out_p, " size=", img.get_size())

	print("RA3_3D_FX_REGRESSION checks=", _checks, " failed=", _failed)
	screen.queue_free()
	await get_tree().process_frame
	get_tree().quit(1 if _failed > 0 else 0)
