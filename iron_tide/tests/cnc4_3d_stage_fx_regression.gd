extends Node

const Rings = preload("res://scripts/ui/attack_cooldown_indicator.gd")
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
	Cnc4GdiFx._allow_headless_layer = true
	var cfg := GameData.skirmish_default_config()
	cfg.map_layout = "ra3_infinity_isle"
	cfg.fog_of_war = false
	cfg.faction = "gdi"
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
	var center := base_pt + Vector2(210, 150)
	st.set_camera_pose(center + Vector2(55, 0), 45.0, 44.0, 52.0)
	Cnc4Progression.set_tech_tier(world, "ally", 3, false)
	world.clear_selection()

	# Spawn representative C&C4 GDI arsenal (spaced cleanly) + enemy targets 320px away
	var mammoth = world.spawn_unit("C4GDI_MAMMOTH", "ally", center + Vector2(-70, -110))
	var hunter = world.spawn_unit("C4GDI_HUNTER", "ally", center + Vector2(-70, -45))
	var titan = world.spawn_unit("C4GDI_TITAN", "ally", center + Vector2(-70, 20))
	var shockwave = world.spawn_unit("C4GDI_SHOCKWAVE", "ally", center + Vector2(-70, 85))
	var sandstorm = world.spawn_unit("C4GDI_SANDSTORM", "ally", center + Vector2(-145, -70))
	var wolf = world.spawn_unit("C4GDI_WOLF", "ally", center + Vector2(-145, 55))

	world.select_unit(wolf, false)
	wolf.veteran_level = 1
	var targets := []
	for ti in 4:
		var t = world.spawn_unit("FV", "enemy", center + Vector2(245, -90 + ti * 60))
		t.max_hp = 8000.0
		t.hp = 8000.0
		t._cd_timer = 99.0
		targets.append(t)

	for u in [mammoth, hunter, titan, shockwave, sandstorm, wolf]:
		u.max_hp = 8000.0
		u.hp = 8000.0
		u.hull_angle = 0.0
		u.turret_angle = 0.0
		u._cd_timer = 99.0

	for _f in 3:
		await get_tree().physics_frame
		st._sync_entities(0.016)

	var taunt_pose: Transform3D = st.actor_muzzle_pose_3d(mammoth.get_instance_id(), "FXTAUNTWEAPON01", 0)
	var gun_pose: Transform3D = st.actor_muzzle_pose_3d(mammoth.get_instance_id(), "FXWEAPON01", 0)
	_check(taunt_pose != Transform3D.IDENTITY and not taunt_pose.origin.is_equal_approx(gun_pose.origin), "Mammoth taunt emitter is separate from main barrel")
	# Trigger shots across every C&C4 weapon family + RA2 IFV DRAGON missile simultaneously
	mammoth._fire_shot(targets[0], 0)
	hunter._fire_shot(targets[1], 0)
	shockwave._fire_shot(targets[2], 0)
	sandstorm._fire_shot(targets[0], 0)
	wolf._fire_shot(targets[3], 0)
	titan.special["cnc4_preattack_ready"] = true
	titan._fire_shot(targets[2], 0)
	targets[1]._fire_shot(hunter, 0)

	# Advance 1 physics step so all projectiles fly mid-air while lasers & muzzle flashes are at peak brightness
	await get_tree().physics_frame
	st._sync_entities(0.016)
	wolf.hp = wolf.max_hp * 0.55
	hunter.hp = hunter.max_hp * 0.3
	mammoth.hp = mammoth.max_hp * 0.8
	st._overlay_2d.queue_redraw()
	if DisplayServer.get_name() != "headless":
		await RenderingServer.frame_post_draw

	var kinds := {}
	for rec in st.projectile_layer._nodes.values():
		var k: String = str(rec.get("kind", ""))
		kinds[k] = int(kinds.get(k, 0)) + 1
	var legacy_spheres := 0
	for sm in st._proj_proxies:
		if is_instance_valid(sm) and sm.visible:
			legacy_spheres += 1
	print("STAGE_3D_FX kinds=", kinds, " legacy_spheres=", legacy_spheres, " laser_visuals=", st.feedback.laser_visuals, " proj_visuals=", st.feedback.projectile_visuals, " glow_layers=", st.feedback._glow_layers.size(), " transient_layers=", st.feedback._transient_layers.size())

	_check(legacy_spheres == 0, "zero legacy yellow spheres")
	_check(int(kinds.get("cnc4_cannon", 0)) >= 2, "mammoth+hunter 3d cannon bolts")
	_check(int(kinds.get("cnc4_sonic", 0)) >= 1, "shockwave 3d sonic wave")
	_check(int(kinds.get("cnc4_rocket", 0)) >= 1, "sandstorm 3d rocket")
	_check(int(kinds.get("cnc4_mg", 0)) >= 1, "wolf 3d mg tracer")
	_check(int(kinds.get("fallback", 0)) == 0, "zero fallback spheres for C&C4/IFV")
	if DisplayServer.get_name() != "headless":
		_check(st.feedback.laser_visuals >= 2, "titan dual-layer laser uses native shader")
		_check(st.feedback.projectile_visuals >= 1, "enemy IFV DRAGON uses RA2 SHP+trail")
		_check(st.feedback._glow_layers.size() >= 1, "additive glow layers active")
		_check(st.actor_muzzle_pose_3d(mammoth.get_instance_id(), "", 0) != Transform3D.IDENTITY, "mammoth 3d muzzle pose resolved")
		_check(st.actor_muzzle_pose_3d(titan.get_instance_id(), "FXWEAPON01", 0) != Transform3D.IDENTITY, "titan 3d muzzle pose resolved")

	var captured: Image
	if "--capture" in OS.get_cmdline_user_args() and DisplayServer.get_name() != "headless":
		captured = get_viewport().get_texture().get_image()
	_check(st._hud_rings.multimesh.visible_instance_count >= 2, "projected rings submitted")
	_check(st._hud_bars.used > 0, "projected segmented health bars submitted")
	_check(Rings.state(wolf).is_empty() and not world.visible, "legacy tree stays hidden")
	var ready := Rings.state(wolf, true)
	_check(ready.get("mounts", []).size() == 2, "selected Wolf has attack and magazine rings")
	_check(Rings.state(targets[0], true).is_empty(), "enemy timers remain private")
	wolf.selected = false
	wolf._cd_timer = 0.0
	var ammo := Cnc4GdiAbilities._state(wolf)
	ammo.clip_ammo = 0
	ammo.clip_reloading = true
	ammo.clip_reload_acc = float(Cnc4GdiAbilities.clip_spec(wolf).clip_reload_time) * 0.5
	var pair: Array = Rings.state(wolf, true).get("mounts", [])
	_check(pair.size() == 2 and pair[0].left == 0 and is_equal_approx(pair[1].fraction, 0.5), "idle attack and half clip retain both circles")
	ammo.manual_remaining = 0.25
	_check(is_equal_approx(Rings.clip_slot(wolf).fraction, 0.25), "manual reload uses its own timer")
	ammo.erase("manual_remaining")
	Cnc4GdiAbilities.tick_clip(wolf, 10.0)
	_check(Rings.state(wolf, true).is_empty(), "unselected full magazine clears clocks")
	var orca = world.spawn_unit("C4GDI_ORCA", "ally", center)
	Cnc4GdiAbilities.on_actor_shot(orca)
	var partial := Cnc4GdiAbilities._state(orca)
	partial.clip_reload_acc = 1.0
	_check(is_equal_approx(Rings.clip_slot(orca).fraction, 0.5), "Orca reload uses one round duration")
	_check(HpBar.world_fill("ally", 0.7) == HpBar.TIER_HI and HpBar.world_fill("enemy", 2.0 / 3.0) == HpBar.TIER_MID and HpBar.world_fill("ally", 1.0 / 3.0) == HpBar.TIER_LOW, "shared HP thresholds")
	var uargs := OS.get_cmdline_user_args()
	var cap_idx := uargs.find("--capture")
	if cap_idx >= 0 and cap_idx + 1 < uargs.size() and DisplayServer.get_name() != "headless":
		var img := captured
		if img != null:
			var out_p := uargs[cap_idx + 1]
			img.save_png(out_p)
			print("CAPTURED ", out_p, " size=", img.get_size())

	var apoc = world.spawn_unit("R3APOC", "ally", center + Vector2(10, 50))
	st._sync_entities(0.016)
	_check_drone_roll(world, st, hunter, "native")
	_check_drone_roll(world, st, apoc, "vehicle")
	var trooper = world.spawn_unit("C4GDI_TROOPER", "ally", center)
	world.select_unit(trooper, false)
	var jump := UnitSkillLayout.find(trooper, "allied_cnc4_jump")
	var click: Vector2 = st.screen_to_world_2d(st.world_2d_to_screen(center + Vector2(150, 0), 0.1))
	var snap := SupportTargetOverlay.unit_preview(trooper, "allied_cnc4_jump", click, true)
	_check(jump >= 0 and world.request_ability(jump) == -1 and snap.valid, "3D jump aiming")
	_check(SupportTargetOverlay._project_surface(st, snap.point).is_finite(), "3D landing projection")
	SupportTargetOverlay._test_screen_mouse = st.world_2d_to_screen(click, 0.1)
	st._overlay_2d.queue_redraw()
	await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var frame := get_viewport().get_texture().get_image()
	var marker := Vector2i(SupportTargetOverlay._project_surface(st, snap.point) * Vector2(frame.get_size()) / get_viewport().get_visible_rect().size)
	print("UNIT_AIM marker=",marker," mouse=",SupportTargetOverlay._test_screen_mouse," frame=",frame.get_size()," vp=",get_viewport().get_visible_rect()," skip=",SupportTargetOverlay.last_3d_skip_reason," slot=",world.cast_slot," paused=",world.paused)
	if not OS.get_environment("IRON_OUT").is_empty(): frame.save_png(OS.get_environment("IRON_OUT").path_join("unit_aim.png"))
	var cyan := 0
	for y in range(marker.y - 10, marker.y + 11):
		for x in range(marker.x - 10, marker.x + 11):
			if Rect2i(Vector2i.ZERO, frame.get_size()).has_point(Vector2i(x,y)):
				var pixel := frame.get_pixel(x,y)
				if pixel.b > 0.85 and pixel.g > 0.75 and pixel.r < 0.5: cyan += 1
	_check(cyan >= 12, "3D landing crosshair pixels " + str(cyan))
	SupportTargetOverlay._test_screen_mouse = Vector2.INF
	world.confirm_cast(click)
	_check(trooper.special.has("cnc4_jump") and trooper.special.cnc4_jump.end.is_equal_approx(snap.point) and world.cast_slot < 0, "3D preview matches actual landing")
	print("CNC4_3D_FX_REGRESSION checks=", _checks, " failed=", _failed)
	screen.queue_free()
	await get_tree().process_frame
	get_tree().quit(1 if _failed > 0 else 0)

func _check_drone_roll(world, st, host: Unit, key: String) -> void:
	var drone = world.spawn_unit("DRON", "enemy", host.position + Vector2(35, 0))
	var id := host.get_instance_id()
	st._update_unit_proxy(id, host)
	var rec: Dictionary = st._unit_proxies[id]
	_check(rec.has(key), host.unit_id + " has 3D body")
	if not rec.has(key): return
	var body: Node3D = rec[key]
	var rest := body.transform
	var pos := host.position
	var base: Vector3 = rec.root.position
	var hp := host.hp
	var weapons = preload("res://scripts/units/soviet_advanced.gd")
	weapons.contact(drone, host)
	_check(host.special.get("parasite") == drone, host.unit_id + " drone attached")
	if host.special.get("parasite") != drone: return
	weapons.burrow_tick(host, 0.01)
	_check(host.hp < hp and host._rock_t > 0.0, host.unit_id + " bite triggers rock")
	host._rock_update(Ra2Damage.rocking_seconds() * 0.5)
	st._update_unit_proxy(id, host)
	_check(not body.basis.is_equal_approx(rest.basis) and body.position.y > rest.origin.y, host.unit_id + " 3D hull rolls and lifts")
	_check(host.position == pos and rec.root.position.is_equal_approx(base), host.unit_id + " ground anchor fixed")
	host._rock_update(Ra2Damage.rocking_seconds())
	st._update_unit_proxy(id, host)
	_check(body.transform.is_equal_approx(rest), host.unit_id + " 3D hull settles")
	weapons.cleanse(host)
