extends "res://tests/ra3_stage_building_turret_regression.gd"

func _check_bursts(world, st, layer, start: Vector2) -> void:
	var order = preload("res://scripts/expedition/keepsake_orders.gd").new()
	order.world = world
	var center := start + Vector2(120, 0)
	var host := Effects._host()
	for lane in 4:
		var event: Dictionary = order.queue_event("lark", center, 1.1, 120)
		event.merge({"lane":lane, "joint":false, "radius":420.0})
		order.advance(0.2)
		var fx = host.get_child(-1)
		_check(fx is Effects.Impact and fx.position.is_equal_approx(center + Vector2.RIGHT.orthogonal() * (lane - 1.5) * 48), "lark lane " + str(lane))
		_check(event.at == center and event.radius == 420.0, "unchanged lark area")
		fx.free()
	order.free()
	for radius in [24.0, 70.0, 300.0, 420.0]:
		Effects.spawn_impact(center, Color.ORANGE, radius)
		var fx = host.get_child(-1)
		fx.t = fx.duration * 0.5
		layer._burst(st, fx)
		var mesh: MeshInstance3D = layer.nodes[fx.get_instance_id()]
		var extent: float = mesh.mesh.get_aabb().size.x * st.world_px_per_3d / 2.0
		_check(is_equal_approx(extent, minf(radius, 70.0) * 0.7) and fx.max_radius == radius, "3D impact radius " + str(radius))
		fx.free()

func _run() -> void:
	var cfg := GameData.skirmish_default_config()
	cfg.map_layout = "ra3_infinity_isle"
	cfg.fog_of_war = false
	BattleRequest.configure_skirmish("iron_tide", cfg)
	var screen = load("res://scenes/battle.tscn").instantiate()
	add_child(screen)
	for i in 4: await get_tree().physics_frame
	var world = screen.battle
	var st = world.stage_3d if Ra3World3DStage.is_active_for(world) else _build_headless_stage(world)
	world.stage_3d = st
	screen.process_mode = Node.PROCESS_MODE_DISABLED
	var start: Vector2 = world.player_start()
	st.set_camera_pose(start, 45, 36, 65)
	st._update_camera_transform(1.0)
	var layer = st.projectile_layer.legacy
	_check_bursts(world, st, layer, start)
	var victim = world.spawn_unit("MTNK", "enemy", start + Vector2(300, 0))
	for pair in [["FV", "AAHeatSeeker2"], ["GGI", "YR_AAHeatSeeker2"], ["AEGIS","MedusaProjectile"], ["MTNK","Cannon"], ["SUB","Torpedo"]]:
		var actor = world.spawn_unit(pair[0], "ally", start)
		var p := Projectile.new()
		world.projectiles_root.add_child(p)
		p.set_physics_process(false)
		p.setup(start, victim, {"ra2_projectile":pair[1], "projectile_speed":520}, 1, {}, "ally", actor)
		var id := p.get_instance_id()
		var visual = preload("res://scripts/units/projectile_visual.gd")
		visual.record(p)
		st._sync_projectiles()
		_check(layer.nodes.has(id) and not st.projectile_layer._nodes.has(id), pair[0] + " single owner")
		if not layer.nodes.has(id):
			p.queue_free()
			continue
		var body: Node3D = layer.nodes[id]
		var initial := body.position
		p.global_position = start.lerp(victim.global_position, 0.5)
		visual.record(p)
		st._sync_projectiles()
		var mid := body.position
		if pair[0] in ["FV","GGI"] and DisplayServer.get_name() != "headless":
			st.set_camera_pose(p.global_position, 45, 36, 65)
			st._update_camera_transform(1.0)
			await _check_pixels(st, body, pair[0])
		if pair[0] in ["FV","GGI","AEGIS"]:
			_check(mid.y > initial.y and body.basis.y.normalized().y > 0.0, "climbing " + pair[0])
			_check(p.get_meta("stage_path").back().is_equal_approx(mid), "trail touches head")
			_check(layer.nodes[-id].mesh.get_surface_count() == 1, "depth ribbon")
			for yaw in [0,90,180,270]:
				st.set_camera_pose(start, yaw, 55, 45)
				st._update_camera_transform(1.0)
				st._sync_projectiles()
				_check(body.position.is_equal_approx(mid) and p.get_meta("stage_path").back().is_equal_approx(mid), "camera independence")
			p.global_position = start.lerp(victim.global_position, 0.93)
			st._sync_projectiles()
			_check(body.basis.y.normalized().y < 0.0, "descending")
			visual.record(p)
			visual.detach(p)
			var tail = world.projectiles_root.get_child(world.projectiles_root.get_child_count() - 1)
			st._sync_projectiles()
			_check(tail.has_meta("stage_path") and not st.projectile_layer._nodes.has(tail.get_instance_id()), "no fallback sphere")
			if tail != p: tail.queue_free()
		p.free()
		st._sync_projectiles()
		_check(not layer.nodes.has(id) and not layer.nodes.has(-id), "release")
	var table = JSON.parse_string(FileAccess.get_file_as_string("res://data/ra2/projectiles.json"))
	var checked := 0
	for key in GameData.ra2_projectiles:
		var sample := Projectile.new()
		world.projectiles_root.add_child(sample)
		sample.setup(start, victim, {"ra2_projectile":key, "projectile_speed":520, "ra2_weapon_id":"probe"}, 1, {}, "ally")
		st._sync_projectiles()
		var sid := sample.get_instance_id()
		_check(layer.nodes.has(sid) == (not sample.ra2_inviso) and not st.projectile_layer._nodes.has(sid), "route " + str(key))
		sample.queue_free()
		checked += 1
	_check(checked >= int(table.count), "all loaded projectile rows " + str(checked))
	for key in table.projectiles:
		_check(not GameData.ra2_projectile(key).is_empty(), "base row " + key)
	print("PROJECTILE_ROUTES ", checked)
	_check_native_routes(world, st, start)
	var bomb := Projectile.new()
	bomb.target_point = start
	bomb.global_position = start + RA2Art.art_dir(Vector2.UP * 88)
	bomb.splinters.bomb_drop = true
	var top: Vector3 = layer.position_of(st, bomb)
	bomb.global_position = start
	var bottom: Vector3 = layer.position_of(st, bomb)
	_check(is_equal_approx(top.y - bottom.y, 8.0) and top.x == bottom.x and top.z == bottom.z, "vertical bomb")
	bomb.free()
	_check_drop(world, st, start + Vector2(200, 160), false)
	_check_drop(world, st, start + Vector2(400, 160), true)
	var beam := Effects.spawn_beam(start, victim.global_position, Color.BLUE, "laser", 3, 0.5, "", world.effects_root)
	Effects.bind_stage(beam, null, victim, world)
	var flash = Ra2Fx.play(world.effects_root, start, "PIFF", 1.0, true)
	st._sync_projectiles()
	_check(layer.nodes.has(beam.get_instance_id()), "beam")
	_check(flash != null and layer.nodes.get(flash.get_instance_id()) is Sprite3D, "billboard")
	var air_at := start + RA2Art.art_dir(Vector2.UP * 88.0)
	Ra2Fx.play_transient(world.effects_root, air_at, "PIFFPIFF", 1.0, true, 88.0)
	st._sync_projectiles()
	var batch = world.effects_root.get_node("RifleAnimationsBright")
	var sprite: Sprite3D = layer.nodes[batch.entries.back().get_instance_id()]
	_check(sprite.position.is_equal_approx(st.world_2d_to_3d(start, true, 8.0)), "air impact world height")
	_check(not sprite.no_depth_test and sprite.billboard == BaseMaterial3D.BILLBOARD_ENABLED, "depth-tested flash")
	var rocket = world.spawn_unit("DMISL", "ally", start)
	if rocket != null:
		st._sync_entities(0.016)
		var rec: Dictionary = st._unit_proxies.get(rocket.get_instance_id(), {})
		var native: bool = rec.has("ordinary") and rec.vehicle.is_visible_in_tree() and rec.ordinary.parts.size() > 0
		var fallback: bool = rec.has("large_body") and rec.large_body.is_visible_in_tree()
		_check(native != fallback and not rec.quad.visible and not rec.tur_quad.visible, "large missile single owner")
	else: _check(false, "large missile spawn")
	layer.clear()
	_check(layer.nodes.is_empty(), "cleanup")
	if DisplayServer.get_name() == "headless":
		_check_boomer_dive(world, st, start)
	print("LEGACY_ATTACK_3D checks=", _checks, " failed=", _failed)
	screen.queue_free()
	await get_tree().process_frame
	get_tree().quit(1 if _failed else 0)

func _check_boomer_dive(world, st, at: Vector2) -> void:
	# The headless stage has flat terrain at zero and no ocean mesh.
	var old_water: float = st.water_y_3d
	st.water_y_3d = 1.0
	var boat: Unit = world.spawn_unit("BSUB", "ally", at)
	var key := boat.get_instance_id()
	st._spawn_unit_proxy(key, boat)
	st._update_unit_proxy(key, boat, 0.0, true)
	var rec: Dictionary = st._unit_proxies[key]
	_check(rec.has("ordinary") and rec.ordinary.has("hull"), "Boomer 3D hull loaded")
	if rec.has("ordinary") and rec.ordinary.has("hull"):
		var hull: Node3D = rec.ordinary.hull
		var deep := hull.position.y
		boat.receive_hit(20.0, "shell")
		NavalContact.tick(boat, 0.25)
		st._update_unit_proxy(key, boat, 0.0, true)
		var mid := hull.position.y
		NavalContact.tick(boat, 0.25)
		st._update_unit_proxy(key, boat, 0.0, true)
		_check(deep < mid and mid < hull.position.y, "Boomer hull rises progressively")
		boat.order_stop()
		NavalContact.tick(boat, NavalContact.dive_delay())
		st._update_unit_proxy(key, boat, 0.0, true)
		_check(is_equal_approx(deep, hull.position.y), "Boomer hull returns to submerged height")
	st.water_y_3d = old_water

func _check_native_routes(world, st, start: Vector2) -> void:
	var layer = st.projectile_layer
	var models: Dictionary = Ra3SovietWeaponFx.bank().projectile_models
	_check(models.has("SUKirovBomb"), "Uprising Kirov asset")
	for model in models:
		var view := Ra3SovietWeaponFx.projectile_view(model, 0.0)
		_check(view.get("mesh") != null and view.get("texture") != null, "RA2 projection " + model)
		_check_native_body(world, st, start, model, "")
	var families: Array = layer.CANNON_FX + layer.ROCKET_FX + layer.SONIC_FX + ["condor_bomb", "artillery_shell", "mg_gun"]
	for fx in families:
		_check_native_body(world, st, start, "", fx)
	print("NATIVE_ROUTES soviet=", models.size(), " gdi=", families.size())

func _check_native_body(world, st, start: Vector2, model: String, fx: String) -> void:
	var p := Projectile.new()
	world.projectiles_root.add_child(p)
	p.global_position = start
	p.target_point = start + Vector2(100, 0)
	p.cnc4_fx = fx
	if not model.is_empty(): p.splinters.ra3_sov_fx = {"proj_model": model, "proj_scale": 1.0}
	var id := p.get_instance_id()
	st._sync_projectiles()
	var layer = st.projectile_layer
	var rec: Dictionary = layer._nodes.get(id, {})
	_check(not layer.legacy.nodes.has(id) and rec.has("root") and rec.kind != "fallback" and rec.root.get_child_count() > 0, "native body " + model + fx)
	p.free()
	st._sync_projectiles()
	_check(not layer._nodes.has(id), "release " + model + fx)

func _check_drop(world, st, at: Vector2, elite: bool) -> void:
	var zep = world.spawn_unit("ZEP", "ally", at)
	zep.logistics.air_lift = 1.0
	if elite: zep._grant_veteran(2, false)
	var target = world.spawn_unit("HTNK", "enemy", at + Vector2(25, 0))
	zep.order_stop()
	zep.attack_target = target
	zep.attack_ordered = true
	zep.hull_angle = 0.0
	zep.turret_angle = 0.0
	zep._refresh_weapon_derived()
	_check(zep._try_fire_ready(), "ZEP fire")
	var bomb: Projectile
	for p in world.projectiles_root.get_children():
		if p is Projectile and p.splinters.has("bomb_drop") and not p.is_queued_for_deletion(): bomb = p
	_check(bomb != null, "ZEP live bomb")
	if bomb == null: return
	var fog := preload("res://scripts/world/fog_of_war.gd").new()
	fog.battle = world
	fog.width = ceili(world.map_size / fog.CELL)
	var cells := PackedByteArray()
	cells.resize(fog.width * fog.width)
	fog.visible_cells.ally = cells
	var ground := bomb.target_point
	_check(bomb.attacker_bonus.impact_weapon == ("YR_SOV_BlimpBombE" if elite else "YR_SOV_BlimpBomb"), "ZEP weapon " + str(bomb.attacker_bonus.impact_weapon))
	cells[fog._index(ground)] = 1
	fog._filter_transient(bomb)
	_check(bomb.visible, "visible bay with hidden projected air offset")
	var layer = st.projectile_layer.legacy
	var id := bomb.get_instance_id()
	st._sync_projectiles()
	_check(layer.nodes.has(id) and not st.projectile_layer._nodes.has(id), "single live ZEP body")
	cells.fill(1)
	cells[fog._index(ground)] = 0
	fog._filter_transient(bomb)
	_check(not bomb.visible, "hidden bay cannot leak bomb")
	cells.fill(1)
	fog._filter_transient(bomb)
	fog.free()
	st._sync_projectiles()
	var top: Vector3 = layer.position_of(st, bomb)
	target.position += Vector2(450, 0)
	var contact = world.spawn_unit("HTNK", "enemy", ground)
	bomb._physics_process(0.7 * BattleClock.NORMAL_SCALE)
	st._sync_projectiles()
	var mid: Vector3 = layer.position_of(st, bomb)
	_check(mid.y < top.y and is_equal_approx(mid.x, top.x) and is_equal_approx(mid.z, top.z) and layer.nodes.has(id), "bomb descends over fixed bay")
	bomb._physics_process(1.2 * BattleClock.NORMAL_SCALE)
	st._sync_projectiles()
	_check(bomb._detonated, "bomb detonates")
	_check(contact.hp < contact.max_hp and target.hp == target.max_hp, "ground damage and escaped target " + str(contact.hp))
	_check(not layer.nodes.has(id), "release bomb body")

func _check_pixels(st, body: Node3D, name_key: String) -> void:
	body.reset_physics_interpolation()
	st._camera_3d.reset_physics_interpolation()
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	var at: Vector2 = st._camera_3d.unproject_position(body.global_position)
	body.hide()
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	var base: Image = st._viewport.get_texture().get_image()
	body.show()
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	var active: Image = st._viewport.get_texture().get_image()
	var region := Rect2i(Vector2i(at) - Vector2i(28,28), Vector2i(56,56)).intersection(Rect2i(Vector2i.ZERO, active.get_size()))
	var changed := 0
	for y in range(region.position.y, region.end.y):
		for x in range(region.position.x, region.end.x):
			var c := active.get_pixel(x,y) - base.get_pixel(x,y)
			if absf(c.r) + absf(c.g) + absf(c.b) > 0.24: changed += 1
	print("ATTACK_PIXELS ", name_key, " changed=", changed, " at=", at, " size=", active.get_size(), " world=", body.global_position)
	_check(changed >= 4, "GPU visible body " + name_key)
