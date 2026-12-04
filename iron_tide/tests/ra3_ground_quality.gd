extends "res://tests/ra3_skirmish_ports.gd"

func run() -> void:
	var cfg := GameData.skirmish_default_config()
	cfg.map_layout = "ra3_caldera_of_chaos"
	cfg.fog_of_war = false
	BattleRequest.configure_skirmish(MatchRules.EXTENDED, cfg)
	var screen = load("res://scenes/battle.tscn").instantiate()
	add_child(screen)
	for frame in 5: await get_tree().physics_frame
	var st = screen.battle.stage_3d
	if "--4k" in OS.get_cmdline_user_args():
		get_window().size = Vector2i(3840,2160)
		for frame in 8: await get_tree().process_frame
	print("SIZES ",get_window().size," ",get_viewport().get_visible_rect()," ",st._vp_container.get_global_rect()," ",st._viewport.size)
	var out := OS.get_environment("IRON_OUT")
	var roads = JSON.parse_string(FileAccess.get_file_as_string("res://assets/ra3/skirmish_3d/ra3_caldera_of_chaos/roads.json"))
	if "--4k" in OS.get_cmdline_user_args():
		check(st._viewport.size == Vector2i(3840,2160),"native 4K render target")
	check(st._vp_container.get_global_rect().size.is_equal_approx(get_viewport().get_visible_rect().size),"HUD and world alignment")
	for i in [59,43]:
		var r = roads[i]
		var a := Vector2(r.a[0],r.a[1])
		var b := Vector2(r.b[0],r.b[1])
		for height in [20, 100]:
			st.set_camera_pose(st.xz_3d_to_world_2d((a+b)*0.5),0,height,55)
			for detail in [0,1]:
				st._terrain_mat.set_shader_parameter("near_detail",float(detail))
				for f in 8: await RenderingServer.frame_post_draw
				var samples := PackedFloat64Array()
				for f in 35:
					var start := Time.get_ticks_usec()
					await RenderingServer.frame_post_draw
					samples.append((Time.get_ticks_usec()-start)/1000.0)
				samples.sort()
				var img: Image = st._viewport.get_texture().get_image()
				var label := "%d_%d_%d" % [i,height,detail]
				print("GROUND ",label," ",img.get_size()," median_ms=",samples[17]," p95_ms=",samples[33])
				if not out.is_empty(): check(img.save_png(out.path_join(label+".png")) == OK,label)
				if i == 59 and height == 20:
					var target: Vector2 = st.xz_3d_to_world_2d((a+b)*0.5)
					var pick: Vector2 = st.screen_to_world_2d(st.world_2d_to_screen(target))
					print("PICK ",target.distance_to(pick))
					check(target.distance_to(pick) < 3.0,"road picking")
					var dark := 0
					var scale_px := Vector2(img.get_size()) / Vector2(1600,900)
					for y in range(180,433):
						for x in range(855,1150):
							var c := img.get_pixelv(Vector2i(Vector2(x,y)*scale_px))
							if c.r+c.g+c.b < 1.0: dark += 1
					print("RIM dark=",dark)
					check(dark < 180,"no dark rim")
	await verify_motion(st)
	print("GROUND_CHECKS ",checks," failed=",failed)
	get_tree().quit(1 if failed else 0)

# Sample the same short, slow pan twice. Compare frame differences with and
# without detail so moving vegetation and normal camera motion have a baseline.
func verify_motion(st) -> void:
	var motion := []
	for detail in [0,1]:
		st._terrain_mat.set_shader_parameter("near_detail", float(detail))
		var previous := PackedFloat32Array()
		var changes := PackedFloat64Array()
		for frame in 11:
			var target := Vector2(-156.0 + frame * 0.025, -22.0)
			st.set_camera_pose(st.xz_3d_to_world_2d(target),0,100,55)
			for wait_frame in (8 if frame == 0 else 2): await RenderingServer.frame_post_draw
			var img: Image = st._viewport.get_texture().get_image()
			var values := PackedFloat32Array()
			var change := 0.0
			for y in range(-120,120,4):
				for x in range(-200,200,4):
					var v := img.get_pixelv(img.get_size()/2 + Vector2i(x,y)).get_luminance()
					if not previous.is_empty(): change += absf(previous[values.size()] - v)
					values.append(v)
			if not previous.is_empty(): changes.append(change/values.size())
			previous = values
		changes.sort()
		motion.append(changes[5])
	print("FAR_PAN ",motion)
	check(motion[1] <= motion[0]*1.2 + 0.002,"distant detail stability")
