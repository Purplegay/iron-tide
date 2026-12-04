extends Node

const Native := preload("res://scripts/world/native_maps.gd")

func _ready() -> void:
	call_deferred("run")

func capture(stage) -> Image:
	stage._overlay_2d.queue_redraw()
	for frame in 2: await RenderingServer.frame_post_draw
	return get_viewport().get_texture().get_image()

func run() -> void:
	var cfg := GameData.skirmish_default_config()
	cfg.map_layout = "ra3_infinity_isle"
	cfg.fog_of_war = false
	BattleRequest.configure_skirmish(MatchRules.EXTENDED, cfg)
	var screen = load("res://scenes/battle.tscn").instantiate()
	add_child(screen)
	for frame in 4: await get_tree().physics_frame
	var world = screen.battle
	var st = world.stage_3d
	var center := Native.start(cfg.map_layout, false) + Vector2(510, 90)
	st.set_camera_pose(center, 45.0, st.CAM_MIN_HEIGHT * 1.45, 65.0)
	var axis := Vector2.RIGHT.rotated(Iso.ANGLE)
	var start := center - axis * 42.0
	var end := center + axis * 42.0
	var hunter = world.spawn_unit("C4GDI_HUNTER", "ally", start - axis * 42.0)
	world.select_unit(hunter, false)
	for frame in 6: await RenderingServer.frame_post_draw
	screen.process_mode = Node.PROCESS_MODE_DISABLED
	var base := await capture(st)
	var failed := false
	for shot in 3:
		Cnc4GdiFx._emit_fire("heavy_cannon", start, end, null, {}, start, false)
		Cnc4GdiFx.impact_at("heavy_cannon", end)
		var layer := Cnc4GdiFx._layer()
		for fx in layer.get_children():
			if fx is Cnc4GdiFx.Cnc4FlipSprite:
				fx._age = shot * 0.04
		var image := await capture(st)
		if OS.get_environment("IRON_OUT") != "":
			image.save_png(OS.get_environment("IRON_OUT").path_join("shot%d.png" % shot))
		for point: Vector2 in [start, end]:
			var pos := Vector2i(st.feedback.surface(st, point, 1.0) * Vector2(image.get_size()) / get_viewport().get_visible_rect().size)
			var dark := 0
			var light := 0
			for x in range(pos.x - 60, pos.x + 60):
				for y in range(pos.y - 60, pos.y + 60):
					var old := base.get_pixel(x,y).get_luminance()
					var value := image.get_pixel(x,y).get_luminance()
					if old > 0.10 and value < 0.035: dark += 1
					if value > old + 0.08: light += 1
			print("FX shot=", shot, " pos=", pos, " dark=", dark, " light=", light)
			if dark > 12 or light < 10: failed = true
		for fx in layer.get_children(): fx.queue_free()
		var cleared := await capture(st)
		var residual := 0
		for point: Vector2 in [start, end]:
			var pos := Vector2i(st.feedback.surface(st, point, 1.0) * Vector2(base.get_size()) / get_viewport().get_visible_rect().size)
			for x in range(pos.x - 60, pos.x + 60):
				for y in range(pos.y - 60, pos.y + 60):
					if cleared.get_pixel(x,y).get_luminance() > base.get_pixel(x,y).get_luminance() + 0.08:
						residual += 1
		print("FX cleared residual=", residual)
		if residual > 12: failed = true
	var target = world.spawn_unit("E1", "enemy", end)
	var shell := Projectile.new()
	shell.setup(start, target, hunter.weapon, 1, {}, "ally", hunter)
	world.projectiles_root.add_child(shell)
	for tick in 3:
		shell._physics_process(0.01)
		st._sync_projectiles()
		await capture(st)
		var traveled := shell.global_position.distance_to(start)
		var rec: Dictionary = st.projectile_layer._nodes.get(shell.get_instance_id(), {})
		var shown: bool = not rec.is_empty() and rec.root.is_visible_in_tree() and rec.root.get_child_count() > 0 and rec.kind == "cnc4_cannon"
		print("FX flight=", traveled, " visible=", shown)
		if not shown or traveled <= 0.0 or traveled >= start.distance_to(end): failed = true
	shell.queue_free()
	st._sync_projectiles()
	if st.projectile_layer._nodes.has(shell.get_instance_id()): failed = true
	print("RA3_PROJECTED_FX failed=", failed)
	get_tree().quit(1 if failed else 0)


