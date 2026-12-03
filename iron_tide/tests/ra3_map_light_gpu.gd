extends Node

func _ready() -> void:
	call_deferred("_run")

func _run() -> void:
	var out := OS.get_environment("IRON_OUT")
	if out.is_empty() or DisplayServer.get_name() == "headless":
		get_tree().quit(2)
		return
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
	stage.set_camera_pose(base.global_position, 45.0, stage.CAM_MIN_HEIGHT * 1.5, 60.0)
	stage._sync_entities(0.0)
	for frame in 4: await RenderingServer.frame_post_draw
	var image := get_viewport().get_texture().get_image()
	var center: Vector2 = stage.world_2d_to_screen(base.global_position)
	var pixel := Vector2i(center * Vector2(image.get_size()) / get_viewport().get_visible_rect().size)
	print("CENTER ", pixel, " ", image.get_size())
	if image.get_size() != Vector2i(2332, 1312):
		image.resize(2332, 1312, Image.INTERPOLATE_BILINEAR)
		pixel = Vector2i(center * Vector2(image.get_size()) / get_viewport().get_visible_rect().size)
	var crop := image.get_region(Rect2i(pixel - Vector2i(320, 320), Vector2i(640, 480)))
	crop.save_png(out.path_join("base.png"))
	var result := stats(crop)
	print("LIGHT_RESULT ", result)
	var grade: ShaderMaterial = stage.map_color_grade()
	var expected: float = stage.meta.get("color_grade", {}).get("blend", 0.0)
	var ok: bool = world.map_layout() == cfg.map_layout and base.building_id == "R3S_YARD"
	ok = ok and grade != null and is_equal_approx(float(grade.get_shader_parameter("blend_factor")), expected)
	ok = ok and world._post_layer.grade == grade and not world._post_layer.visible
	ok = ok and result.white < 0.01 and result.clipped < 0.05 and result.mean > 0.16
	if not ok: push_error("RA3 map lighting or grade regression: " + str(cfg.map_layout))
	get_tree().quit(0 if ok else 1)

func stats(image: Image) -> Dictionary:
	var white := 0
	var clipped := 0
	var total := 0
	var lum := 0.0
	for x in range(100, 540):
		for y in range(65, 390):
			var c := image.get_pixel(x, y)
			if minf(c.r, minf(c.g, c.b)) >= 0.97: white += 1
			if maxf(c.r, maxf(c.g, c.b)) >= 0.995: clipped += 1
			lum += c.get_luminance()
			total += 1
	return {"white": float(white)/total, "clipped": float(clipped)/total, "mean": lum/total}
