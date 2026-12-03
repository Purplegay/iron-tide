extends Node

func _ready() -> void:
	call_deferred("_run")

func _run() -> void:
	var out := OS.get_environment("IRON_OUT")
	if not OS.get_user_data_dir().contains("CodexIronTideValidation") or out.is_empty() or DisplayServer.get_name() == "headless":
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
	var ids := ["HTNK","MTNK","TTNK","ORCA","HARV","FV","TNKD","E1","E2","TANY","BORIS","TERROR"]
	var actors := []
	var center: Vector2 = base.global_position + Vector2(360, 290)
	for i in ids.size():
		var uid: String = ids[i]
		var u = world.spawn_unit(uid, "ally", center + Vector2(i % 4 - 1.5, floori(i / 4.0) - 1) * 85.0)
		u.set_physics_process(false)
		match uid:
			"HARV", "FV": preload("res://scripts/units/convoy_heroes.gd").promote(u, world, MetaProgress)
			"TTNK": preload("res://scripts/units/leizhu.gd").promote(MetaProgress, world, u)
			"ORCA": preload("res://scripts/units/peregrine.gd").promote(MetaProgress, world, u)
			"TNKD": preload("res://scripts/units/tungsten_art.gd").install_preview(u)
			"TERROR": preload("res://scripts/units/sparkcore_hero.gd").promote(MetaProgress, world, u)
		u.special.academy_hero = uid
		u.special.hero_skin = true
		u.refresh_house_color()
		u.selected = true
		actors.append(u)
	stage.set_process(false)
	stage._camera_extent += Vector2(150, 150)
	var ok: bool = world.map_layout() == cfg.map_layout
	for zoom in [3.0, 1.0]:
		stage.set_camera_pose(center, 45.0, stage.CAM_MIN_HEIGHT * zoom, 60.0)
		for frame in 5:
			stage._sync_entities(0.0)
			stage._overlay_2d.queue_redraw()
			await RenderingServer.frame_post_draw
		for u in actors:
			var rec: Dictionary = stage._unit_proxies.get(u.get_instance_id(), {})
			var lit := 0
			var outlines := 0
			for pair in rec.get("vehicle_parts", []):
				var mesh := pair[1] as MeshInstance3D
				if mesh == null: continue
				var mat := mesh.material_override as ShaderMaterial
				if mat == null or mat.shader not in [HeroVehicle3DModel.VEHICLE_SHADER, Ra3HeroInfantryModel.INFANTRY_SHADER]: continue
				if mat.get_shader_parameter("stage_sun") == stage._sun_direction and mat.get_shader_parameter("stage_ambient") == stage._map_ambient and mat.get_shader_parameter("stage_cloud") == stage._terrain_mat.get_shader_parameter("cloud_tex"):
					lit += 1
				if mesh.has_node("_OutlineSil"): outlines += 1
			var good: bool = lit > 0 and outlines > 0 and not rec.quad.visible and rec.vehicle.visible
			print("HERO ", u.unit_id, " ", zoom, " lit=", lit, " outlines=", outlines, " ok=", good)
			ok = ok and good
		var image := get_viewport().get_texture().get_image()
		image.save_png(out.path_join("heroes_%d.png" % zoom))
		image.resize(960, 540)
		image.save_png(out.path_join("overview_%d.png" % zoom))
	for u in actors:
		# The island spawn overlaps a tall building in the formation's second row.
		if u.unit_id == "HARV" and cfg.map_layout == "ra3_infinity_isle":
			u.global_position = center + Vector2(0, 150)
			stage._update_unit_proxy(u.get_instance_id(), u)
		var moving_ok := await _moving_hero(stage, u, out)
		ok = moving_ok and ok
	var tank = actors[0]
	var rec: Dictionary = stage._unit_proxies[tank.get_instance_id()]
	var tilted := false
	for i in 32:
		for j in 32:
			tank.global_position = center + Vector2(i - 16, j - 16) * 36.0
			stage._update_unit_proxy(tank.get_instance_id(), tank)
			if rec.has("support_axes") and rec.support_axes.y.y < 0.999 and rec.support_axes.y.y > 0.85:
				tilted = true
				break
		if tilted: break
	print("HERO_SLOPE ", tilted)
	ok = ok and tilted
	print("HERO_RESULT ", world.map_layout(), " ", ok)
	get_tree().quit(0 if ok else 1)

func _surface_orbit(stage, u, model, out: String) -> bool:
	var vehicle := model is HeroVehicle3DModel
	var mats: Array = model.part_materials if vehicle else model.gear_materials
	var key := "panel_map" if vehicle else "gear_surface"
	if mats.is_empty(): return false
	for mat in mats:
		var surface := mat.get_shader_parameter(key) as Texture2D
		if surface == null or surface.get_size() != Vector2(512, 512): return false
	var proxy: Dictionary = stage._unit_proxies[u.get_instance_id()]
	if not vehicle:
		var marked := false
		for mat in mats:
			var patch = mat.get_shader_parameter("patch_id")
			if patch is int and patch > 0: marked = true
		if not marked: return false
	var samples := []
	for yaw in [105.0, 215.0]:
		stage.set_camera_pose(u.global_position, yaw, stage.CAM_MIN_HEIGHT * (1.65 if u.is_air else 1.0), 48.0)
		stage._sync_entities(0.0)
		stage._overlay_2d.queue_redraw()
		for f in 2: await RenderingServer.frame_post_draw
		var screen: Vector2 = stage.world_3d_to_screen(proxy.vehicle.global_position)
		if not get_viewport().get_visible_rect().has_point(screen): return false
		var img := get_viewport().get_texture().get_image()
		var center := Vector2i(screen * Vector2(img.get_size()) / get_viewport().get_visible_rect().size)
		var area := Rect2i(center - Vector2i(220, 200), Vector2i(440, 360)).intersection(Rect2i(Vector2i.ZERO, img.get_size()))
		var crop := img.get_region(area)
		crop.save_png(out.path_join("orbit_%s_%d.png" % [u.unit_id, yaw]))
		samples.append(crop.get_data())
	print("ORBIT ", u.unit_id, " surfaces=", mats.size(), " distinct=", samples[0] != samples[1])
	return samples[0] != samples[1]

func _check_neon(rec: Dictionary, u, model, crop: Rect2i, out: String) -> bool:
	if not rec.has("neon"): return false
	var mat: ShaderMaterial = rec.neon
	var convoy_cd := 0.0
	if u.unit_id == "FV":
		if rec.neon_prism.get_shader_parameter("energy") != 1.0: return false
		convoy_cd = u.special.convoy.projection_cd
		u.special.convoy.projection_cd = 12.0
		Ra3World3DStage.HeroNeon.sync(rec, u, model)
		if not is_zero_approx(rec.neon_prism.get_shader_parameter("energy")): return false
	var idle: float = mat.get_shader_parameter("energy")
	var prior: float = u._muzzle
	u._muzzle = 0.08
	Ra3World3DStage.HeroNeon.sync(rec, u, model)
	var peak: float = mat.get_shader_parameter("energy")
	if u.unit_id == "FV": u.special.convoy.projection_cd = convoy_cd
	u._muzzle = prior
	for f in 2: await RenderingServer.frame_post_draw
	var lit := get_viewport().get_texture().get_image().get_region(crop)
	lit.save_png(out.path_join("peak_" + u.unit_id + ".png"))
	mat.set_shader_parameter("energy", 0.0)
	for f in 2: await RenderingServer.frame_post_draw
	var unlit := get_viewport().get_texture().get_image().get_region(crop)
	unlit.save_png(out.path_join("off_" + u.unit_id + ".png"))
	var hits := 0
	for y in range(0, lit.get_height(), 2):
		for x in range(0, lit.get_width(), 2):
			var d := lit.get_pixel(x,y) - unlit.get_pixel(x,y)
			if maxf(d.r, maxf(d.g,d.b)) > 0.10: hits += 1
	Ra3World3DStage.HeroNeon.sync(rec, u, model)
	print("NEON ", u.unit_id, " idle=", idle, " peak=", peak, " hits=", hits)
	var skill_ok := true
	var probe := Ability.new()
	probe.id = "neon_test"
	u.skills.append(probe)
	Ra3World3DStage.HeroNeon.sync(rec, u, model)
	probe.cd_left = 2.0
	Ra3World3DStage.HeroNeon.sync(rec, u, model)
	skill_ok = mat.get_shader_parameter("energy") == 1.0 and probe.cd_left == 2.0
	u.skills.pop_back()
	rec.neon_flash = -1.0
	Ra3World3DStage.HeroNeon.sync(rec, u, model)
	var stopped := true
	if u.unit_id == "TTNK":
		var old = u.special.leizhu.get("shutdown_left")
		u.special.leizhu.shutdown_left = 1.0
		Ra3World3DStage.HeroNeon.sync(rec, u, model)
		stopped = is_zero_approx(mat.get_shader_parameter("energy"))
		if old == null: u.special.leizhu.erase("shutdown_left")
		else: u.special.leizhu.shutdown_left = old
		Ra3World3DStage.HeroNeon.sync(rec, u, model)
	return hits > 4 and peak > idle and idle > 0.0 and stopped and skill_ok

func _moving_hero(stage, u, out: String) -> bool:
	var rec: Dictionary = stage._unit_proxies[u.get_instance_id()]
	var model = HeroVehicle3DModel.current(u)
	if model == null and u.hero_art != null and "model_3d" in u.hero_art:
		model = u.hero_art.model_3d
	if not is_instance_valid(model) or not rec.has("vehicle"):
		return false
	var start: Vector2 = u.global_position
	var before: Vector3 = rec.vehicle.global_position
	var old_clock: float = model._clock
	if u.unit_id == "FV":
		u.special.convoy.projection_cd = 16.0
	u.velocity = Vector2(72, 24)
	var ok := true
	for step in 6:
		u.global_position = start + u.velocity * ((step + 1) / 15.0)
		u.hull_angle = 0.3 + step * 0.12
		u.turret_angle = u.hull_angle
		stage.set_camera_pose(u.global_position, 33.0, stage.CAM_MIN_HEIGHT * (1.65 if u.is_air else 1.0), 48.0)
		model.tick_model(1.0 / 15.0)
		stage._update_unit_proxy(u.get_instance_id(), u)
		stage._overlay_2d.queue_redraw()
		ok = ok and model.viewport.render_target_update_mode == SubViewport.UPDATE_DISABLED
		await RenderingServer.frame_post_draw
	var anchor: Vector2 = stage.world_3d_to_screen(rec.vehicle.global_position)
	ok = ok and get_viewport().get_visible_rect().has_point(anchor) and model._clock > old_clock and rec.vehicle.global_position.distance_to(before) > 0.01
	var detail := ""
	if model is HeroVehicle3DModel:
		var mat: ShaderMaterial = model.part_materials[0]
		var count: int = mat.get_shader_parameter("fx_light_count")
		var lights = mat.get_shader_parameter("stage_fx_pos_rad")
		var preview = mat.get_shader_parameter("fx_light_pos_rad")
		detail = "lights=%d" % count
		ok = ok and count > 0 and lights != null
		if lights != null:
			for i in count:
				var src: Vector4 = preview[i]
				var got: Vector4 = lights[i]
				var local: Vector3 = model.hull.to_local(Vector3(src.x, src.y, src.z))
				var expected: Vector3 = rec.vehicle.to_global(local)
				ok = ok and expected.distance_to(Vector3(got.x, got.y, got.z)) < 0.001
				ok = ok and absf(got.w - src.w * model.frame_size.y / model.camera.size / stage.world_px_per_3d) < 0.001
		if u.unit_id == "FV":
			ok = ok and model.part_nodes.open.visible and not model.part_nodes.cruise.visible
		if u.is_air:
			var ground: Vector3 = stage.world_2d_to_3d(u.global_position, stage._actor_uses_water_surface(u))
			ok = ok and absf(rec.root.position.y - ground.y - stage._unit_extra_y(u)) < 0.001
	else:
		detail = "clip=" + model.clip_name
		ok = ok and model.clip_name == "run" and model.clip_time > 0.0
	var img := get_viewport().get_texture().get_image()
	var pixel := Vector2i(anchor * Vector2(img.get_size()) / get_viewport().get_visible_rect().size)
	var crop := Rect2i(pixel - Vector2i(210, 180), Vector2i(420, 320)).intersection(Rect2i(Vector2i.ZERO, img.get_size()))
	if crop.has_area():
		img.get_region(crop).save_png(out.path_join("moving_" + u.unit_id + ".png"))
		var neon_ok := await _check_neon(rec, u, model, crop, out)
		ok = ok and neon_ok
	else:
		ok = false
	if u.unit_id == "FV":
		u.special.convoy.projection_cd = 12.0
		model.tick_model(1.0 / 15.0)
		stage._update_unit_proxy(u.get_instance_id(), u)
		ok = ok and not model.part_nodes.open.visible and model.part_nodes.cruise.visible and model.part_materials[0].get_shader_parameter("fx_light_count") == 0
	var orbit_ok := await _surface_orbit(stage, u, model, out)
	ok = ok and orbit_ok
	print("MOVING ", u.unit_id, " ", detail, " viewport=", model.viewport.render_target_update_mode, " ok=", ok)
	u.velocity = Vector2.ZERO
	u.global_position = start
	stage._update_unit_proxy(u.get_instance_id(), u)
	return ok
