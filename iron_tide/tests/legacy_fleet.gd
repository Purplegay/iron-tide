extends Node

func _ready() -> void:
	call_deferred("_run")

func _run() -> void:
	var out := OS.get_environment("IRON_OUT")
	if not OS.get_user_data_dir().contains("CodexIronTideValidation") or out.is_empty() or not preload("res://scripts/units/auto_w.gd").benchmark_suppressed():
		get_tree().quit(2)
		return
	var cfg := GameData.skirmish_default_config()
	cfg.map_layout = OS.get_environment("IRON_LIGHT_MAP")
	if cfg.map_layout.is_empty(): cfg.map_layout = "ra3_grinder_gulch"
	cfg.country = "美国"
	cfg.enemy_country = "苏俄"
	cfg.opening = "prebuilt"
	cfg.fog_of_war = false
	BattleRequest.configure_skirmish(MatchRules.EXTENDED, cfg)
	var screen = load("res://scenes/battle.tscn").instantiate()
	add_child(screen)
	for frame in 5: await get_tree().physics_frame
	var world = screen.battle
	world.paused = true
	var stage = world.stage_3d
	var base = world._buildings_for_side("ally")[0]
	screen.process_mode = Node.PROCESS_MODE_DISABLED
	var ids := []
	var unspawned := []
	for id in stage_roster():
		if GameData.get_unit(id).is_empty():
			unspawned.append(id)
			print("NO_UNIT ", id)
		else:
			ids.append(id)
	var actors := []
	print("TYPES ", ids.size(), " auto_w_disabled=", preload("res://scripts/units/auto_w.gd").benchmark_suppressed(), " simulation_disabled=", not screen.can_process())
	var center: Vector2 = base.global_position + Vector2(360, 290)
	if stage == null:
		stage = preload("res://scripts/world/ra3_world_3d_stage.gd").new()
		add_child(stage)
		stage.set_process(false)
		stage.battle = world
		stage._root_3d = Node3D.new()
		stage.add_child(stage._root_3d)
		stage._camera_3d = Camera3D.new()
		stage._root_3d.add_child(stage._camera_3d)
		stage._camera_3d.position = Vector3(0, 80, 80)
		stage._camera_3d.look_at(Vector3.ZERO)
		stage.vw = 2
		stage.vh = 2
		stage.span_x_3d = 100.0
		stage.span_z_3d = 100.0
		stage.heights = PackedFloat32Array([0, 10, 0, 10])
		stage.map_center_2d = center
		stage._sun_direction = Vector3(1, 2, 3).normalized()
	else:
		stage.set_camera_pose(center, 45.0, stage.CAM_MIN_HEIGHT * 3.0, 60.0)
	var ok := ids.size() >= 65
	for id: String in unspawned:
		var asset: Dictionary = stage._ordinary._asset(id)
		ok = ok and not asset.is_empty() and asset.meshes.body.get_surface_count() > 0
		print("ASSET_ONLY ", id, " mesh=", not asset.is_empty())
	for i in 100:
		var uid: String = ids[i % ids.size()]
		var u = world.spawn_unit(uid, "ally", center + Vector2(i % 10 - 4.5, floori(i / 10.0) - 4.5) * 52.0)
		if uid == "MGTK":
			u.special.reveal = 5.0
		actors.append(u)
		u.selected = i < ids.size()
		var k: int = u.get_instance_id()
		if not stage._unit_proxies.has(k):
			stage._spawn_unit_proxy(k, u)
		stage._update_unit_proxy(k, u)
		var rec: Dictionary = stage._unit_proxies[k]
		var valid: bool = rec.has("ordinary") and not rec.quad.visible and not rec.tur_quad.visible and not rec.has("neon") and HeroVehicle3DModel.current(u) == null
		if i < ids.size() or not valid:
			print("FLEET ", uid, " valid=", valid, " pos=", rec.root.position)
		ok = ok and valid
		if valid:
			var data: Dictionary = rec.ordinary
			ok = ok and rec.vehicle.is_visible_in_tree() and rec.vehicle.transform.is_finite()
			if u.is_air:
				var ground: Vector3 = stage.world_2d_to_3d(stage.actor_visual_position(u), stage._actor_uses_water_surface(u))
				ok = ok and absf(rec.root.position.y - ground.y - stage._unit_extra_y(u)) < 0.001
			if uid in ["SHAD", "SCHP"]:
				ok = _check_air_idle(stage, u, rec) and ok
			var original: Transform3D = rec.vehicle.transform
			if uid == "YTNK":
				u.special.barrel_phase = 1
				stage._update_unit_proxy(k,u)
				ok = ok and data.parts.turret_alt.visible and not data.parts.turret.visible
				u.special.barrel_phase = 0
			if uid == "SCHP":
				var art := preload("res://scripts/units/siege_chopper.gd")
				art.appearance(u,"SCHD")
				stage._update_unit_proxy(k,u)
				ok = ok and rec.ordinary.id=="SCHD" and rec.ordinary.parts.has("turret")
				ok = _check_pose(rec, original, "SCHD") and ok
				art.appearance(u,"SCHP")
				stage._update_unit_proxy(k,u)
				ok = ok and rec.ordinary.id=="SCHP" and rec.ordinary.parts.has("body_alt")
				ok = _check_pose(rec, original, "SCHP") and ok
			if uid == "V3":
				var loaded: Dictionary = u._ra2
				u._ra2 = RA2Art.art("V3WO")
				stage._update_unit_proxy(k,u)
				ok = ok and data.parts.vacant.visible and not data.parts.body.visible
				u._ra2 = loaded
			if uid in ["DMISL","V3ROCKET","CMISL"]:
				u.special.flight={"pitch":0.55,"phase":"cruise"}
				stage._update_unit_proxy(k,u)
				stage._update_unit_proxy(k,u)
				var up: float = data.hull.global_basis.x.normalized().y
				ok = ok and is_equal_approx(up,sin(0.55))
				u.special.erase("flight")
			if uid == "HARV":
				u.cargo = 10.0
				stage._update_unit_proxy(k, u)
				ok = ok and data.parts.body.visible and data.parts.turret.visible
				u.harvest_state = "unloading"
				stage._update_unit_proxy(k,u)
				ok = ok and rec.ordinary.id == "HORV" and rec.ordinary.parts.body.visible
				ok = _check_pose(rec, original, "HORV") and ok
				u.harvest_state = "to_node"
				stage._update_unit_proxy(k,u)
				ok = ok and rec.ordinary.id == "HARV" and rec.ordinary.parts.turret.visible
				ok = _check_pose(rec, original, "HARV") and ok
			if uid == "MTNK":
				u.special.hero_skin = true
				stage._update_unit_proxy(k, u)
				ok = ok and not rec.has("ordinary") and rec.quad.visible
				u.special.erase("hero_skin")
				stage._update_unit_proxy(k, u)
				ok = ok and rec.has("ordinary")
			# Rebuild at unchanged pose, then move without turning.
			for cycle in 2:
				stage._clear_vehicle(rec)
				stage._update_unit_proxy(k, u)
				ok = _check_pose(rec, original, uid + " rebuild") and ok
			var before: Vector3 = rec.root.position
			u.global_position += Vector2(15, 0)
			stage._update_unit_proxy(k, u)
			ok = _check_pose(rec, original, uid + " move") and ok
			ok = not rec.root.position.is_equal_approx(before) and ok
	var infantry = world.spawn_unit("E1", "ally", center)
	var ik: int = infantry.get_instance_id()
	if not stage._unit_proxies.has(ik):
		stage._spawn_unit_proxy(ik, infantry)
	stage._update_unit_proxy(ik, infantry)
	ok = ok and not stage._unit_proxies[ik].has("ordinary") and stage._unit_proxies[ik].quad.visible
	var times := []
	var gpu := DisplayServer.get_name() != "headless"
	for f in range(45 if gpu else 4):
		var start := Time.get_ticks_usec()
		for u in actors:
			u.hull_angle += 0.03
			u.turret_angle -= 0.02
			stage._update_unit_proxy(u.get_instance_id(), u)
		if gpu:
			await RenderingServer.frame_post_draw
		if f >= 5:
			times.append((Time.get_ticks_usec() - start) * 0.001)
	for u in actors:
		var rec: Dictionary = stage._unit_proxies[u.get_instance_id()]
		if not rec.has("ordinary"):
			ok = false
			continue
		var expected: float = stage.unit_visual_hull(u) - stage.unit_visual_turret(u)
		ok = ok and absf(angle_difference(rec.ordinary.pivot.rotation.y, expected)) < 0.001
		if not gpu and not u.is_air and not u.is_naval and not u._is_missile_unit:
			ok = ok and rec.vehicle.transform.basis.y.normalized().x < -0.01
	if gpu:
		times.sort()
		print("FRAME 100 median_ms=", times[20], " p95_ms=", times[37])
		get_viewport().get_texture().get_image().save_png(out.path_join("fleet.png"))
	print("FLEET_RESULT ok=", ok, " count=", actors.size(), " materials=", stage._ordinary.materials.size())
	get_tree().quit(0 if ok else 1)

func stage_roster() -> Array:
	return preload("res://assets/ra3/legacy_fleet/roster.json").data.keys()

func _check_pose(rec: Dictionary, expected: Transform3D, label: String) -> bool:
	if rec.has("vehicle") and rec.vehicle.transform.is_equal_approx(expected):
		return true
	print("FORM_FAIL ", label, " expected=", expected, " actual=", rec.vehicle.transform if rec.has("vehicle") else null)
	return false

func _check_air_idle(stage, u: Unit, rec: Dictionary) -> bool:
	var saved := u.logistics.air_lift
	var saved_anim := u._anim
	var origin := u.position
	if u.unit_id == "SHAD":
		for i in 225:
			var candidate := origin + Vector2(i % 15 - 7, floori(i / 15.0) - 7) * 55.0
			if u.flight.can_land_at(candidate):
				u.position = candidate
				break
	var ground: Vector3 = stage.world_2d_to_3d(stage.actor_visual_position(u), true)
	var peak_error := 0.0
	var last_height := INF
	var rebounds := 0
	var grounded := 0
	for frame in 360:
		u._anim += 1.0 / 15.0
		if u.unit_id == "SHAD" and frame >= 120 and frame < 270:
			u.logistics.tick(1.0 / 15.0)
		elif frame >= 120:
			u.flight.altitude(0.0 if frame < 270 else 1.0, 1.0 / 15.0)
		stage._update_unit_proxy(u.get_instance_id(), u)
		var height: float = rec.root.position.y - ground.y
		var expected: float = u._visual_lift() / stage.world_px_per_3d
		peak_error = maxf(peak_error, absf(height - expected))
		if frame >= 120 and frame < 270:
			if height > last_height + 0.001:
				rebounds += 1
			if u.logistics.air_lift == 0.0:
				grounded += 1
		last_height = height
	var took_off := u.logistics.air_lift == 1.0
	u.logistics.air_lift = saved
	u._anim = saved_anim
	u.position = origin
	stage._update_unit_proxy(u.get_instance_id(), u)
	print("AIR_IDLE ", u.unit_id, " peak_error=", peak_error, " rebounds=", rebounds, " grounded=", grounded, " took_off=", took_off)
	return peak_error < 0.001 and rebounds == 0 and grounded >= 90 and took_off
