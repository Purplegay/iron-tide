extends Node

func _ready() -> void:
	call_deferred("_run")

func _run() -> void:
	var out := OS.get_environment("IRON_OUT")
	if out.is_empty() or DisplayServer.get_name() == "headless":
		get_tree().quit(2)
		return
	# DisplayPreferences applies saved window bounds after startup.
	for frame in 4: await get_tree().process_frame
	get_window().mode = Window.MODE_WINDOWED
	get_window().size = Vector2i(1600,900)
	for frame in 3: await RenderingServer.frame_post_draw
	print("SURFACE_SIZE ", get_viewport().get_texture().get_size())
	var cfg := GameData.skirmish_default_config()
	cfg.map_layout = OS.get_environment("IRON_LIGHT_MAP")
	if cfg.map_layout.is_empty(): cfg.map_layout = "ra3_grinder_gulch"
	cfg.country = "苏联 (RA3)"
	cfg.enemy_country = "苏俄"
	cfg.opening = "prebuilt"
	cfg.fog_of_war = false
	BattleRequest.configure_skirmish(MatchRules.EXTENDED, cfg)
	var screen = load("res://scenes/battle.tscn").instantiate()
	add_child(screen)
	for frame in 5: await get_tree().physics_frame
	var world = screen.battle
	var stage = world.stage_3d
	var base = world._buildings_for_side("ally")[0]
	print("LIGHT_MAP ", world.map_layout(), " ", base.building_id)
	for frame in 12: await RenderingServer.frame_post_draw
	stage.set_process(false)
	# Keep the same roof sample even at spawns near the playable boundary.
	stage._camera_extent += Vector2(100, 100)
	stage.set_camera_pose(base.global_position, 100.0, stage.CAM_MIN_HEIGHT * 4.0, 60.0)
	stage._sync_entities(0.0)
	for frame in 4: await RenderingServer.frame_post_draw
	screen.process_mode = Node.PROCESS_MODE_DISABLED
	for group in [stage._building_proxies, stage._unit_proxies]:
		for rec in group.values(): rec.root.hide()
	var ids := GameData.building_index.keys()
	ids.sort()
	var tested := 0
	var failures := []
	if world.map_layout() != cfg.map_layout or get_viewport().get_texture().get_size() != Vector2(1600,900): failures.append("map or resolution")
	for id in ids:
		if not str(id).begins_with("R3S_"): continue
		var b = world._place_building(id, "ally", base.global_position, true)
		b.under_construction = false
		b._cnc4_model._buildup_left = 0.0
		b._cnc4_model._sample(0.1)
		var key: int = b.get_instance_id()
		stage._spawn_building_proxy(key,b)
		stage._update_building_proxy(key,b)
		var proxy: Dictionary = stage._building_proxies[key]
		var rows := []
		for pair in proxy.parts:
			var mesh = pair[1]
			if not mesh is MeshInstance3D or not mesh.visible: continue
			var m = mesh.material_override
			if m is ShaderMaterial and m.shader == Ra3UnitModel.OBJECT_SHADER and m.get_shader_parameter("architecture"):
				if not m.get_shader_parameter("cull_building_interior"): failures.append(id)
				rows.append([mesh,m])
		var detail: bool = id in ["R3S_BARR","R3S_REACTOR"]
		stage.set_camera_pose(base.global_position, -40.0, 48.0 if id == "R3S_REACTOR" else 33.0, 40.0)
		var baseline: Image
		for mode in ["before","after"]:
			for row in rows:
				row[0].material_override = row[1]
				if mode == "before":
					var m: ShaderMaterial = row[1].duplicate()
					m.set_shader_parameter("cull_building_interior", false)
					row[0].material_override = m
			for f in 3: await RenderingServer.frame_post_draw
			var image := get_viewport().get_texture().get_image()
			var crop := image.get_region(Rect2i(image.get_size()/2-Vector2i(400,360),Vector2i(800,680)))
			crop.save_png(out.path_join(id+"_"+mode+".png"))
			if mode == "before":
				baseline = crop
				continue
			var lifted := 0
			# At 1600x900, isolate the star and the roof emblem. Snow grading
			# darkens red paint, so compare its chroma against the covered pixel.
			var emblem := Rect2i(392,372,38,36) if id == "R3S_BARR" else Rect2i(432,337,70,64)
			var red := 0
			var added_red := 0
			for y in range(120,530):
				for x in range(160,640):
					var old := baseline.get_pixel(x,y)
					var pixel := crop.get_pixel(x,y)
					if old.get_luminance() < 0.20 and pixel.get_luminance() > old.get_luminance()+0.08: lifted += 1
					if detail and emblem.has_point(Vector2i(x,y)) and pixel.r > pixel.g*1.65 and pixel.r > pixel.b*1.65:
						red += 1
						if pixel.r - maxf(pixel.g,pixel.b) > old.r - maxf(old.g,old.b) + 0.10: added_red += 1
			print("BODY ",id," mats=",rows.size()," lifted=",lifted," red=",red," added_red=",added_red)
			if detail and (lifted < 500 or added_red < 20): failures.append(id)
		proxy.root.hide()
		if rows.is_empty(): failures.append(id)
		tested += 1
	print("BODY_RESULT ",tested," missing=",failures)
	get_tree().quit(0 if tested==18 and failures.is_empty() else 1)
