extends Node

const Native := preload("res://scripts/world/native_maps.gd")

func _ready() -> void:
	call_deferred("run")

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
	st.set_camera_pose(center, 45.0, st.CAM_MIN_HEIGHT * 2.25, 65.0)
	var right: Vector3 = st._camera_3d.global_basis.x
	var axis := Vector2(right.x, right.z).rotated(Iso.ANGLE + deg_to_rad(OS.get_environment("IRON_HUNTER_ANGLE").to_float()))
	var hunter = world.spawn_unit("C4GDI_HUNTER", "ally", center - axis * 115.0)
	var target = world.spawn_unit("HTNK", "enemy", center + axis * 115.0)
	world.select_unit(hunter, false)
	hunter.order_target(target, false, false)
	var hp: float = target.hp
	var prev := 0
	var frames := 0
	var flash_ok := false
	var launch_ok := false
	var output := OS.get_environment("IRON_OUT")
	for tick in 340:
		await RenderingServer.frame_post_draw
		var seq := int(hunter.special.get("cnc4_fire_seq", 0))
		if seq > prev:
			prev = seq
			frames = 5
		if frames > 0:
			var rec = st._unit_proxies[hunter.get_instance_id()]
			var m = hunter._ra3_model
			var tip: Vector3 = rec.native.to_global(m._cnc4_muzzle_local_pos(0))
			var projected: Vector2 = st.world_3d_to_screen(tip)
			var image := get_viewport().get_texture().get_image()
			var pixel := Vector2i(projected * Vector2(image.get_size()) / get_viewport().get_visible_rect().size)
			var bright := 0
			for x in range(pixel.x - 12, pixel.x + 13):
				for y in range(pixel.y - 12, pixel.y + 13):
					var color := image.get_pixel(x, y)
					if color.b > 0.90 and color.g > 0.75: bright += 1
			flash_ok = flash_ok or bright > 40
			for shell in world.projectiles_root.get_children():
				if shell is Projectile and shell.shooter() == hunter and shell.has_meta(&"ra3_visual_launch"):
					var launch: Vector3 = shell.get_meta(&"ra3_visual_launch")
					if launch.is_finite():
						var gap := projected.distance_to(st.world_3d_to_screen(launch))
						print("LIVE launch_gap_px=", gap)
						launch_ok = launch_ok or gap < 2.0
			print("LIVE shot=", seq, " frame=", frames, " tip=", pixel, " flash_pixels=", bright, " hp=", target.hp)
			if not output.is_empty():
				image.save_png(output.path_join("live%d-%d.png" % [seq, frames]))
			frames -= 1
		if prev >= 1 and frames == 0 and target.hp < hp: break
	var passed: bool = prev >= 1 and target.hp < hp and flash_ok and launch_ok
	print("LIVE shots=", prev, " damage=", hp-target.hp, " passed=", passed)
	get_tree().quit(0 if passed else 1)
