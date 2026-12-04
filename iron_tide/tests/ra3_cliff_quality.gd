extends "res://tests/ra3_skirmish_ports.gd"

func run() -> void:
	var expected := {"ra3_snow_plow": 272, "ra3_cold_showdown": 37, "ra3_sub_zero_hour": 367, "ra3_infinity_isle": 51}
	for id in ["ra3_snow_plow", "ra3_cold_showdown", "ra3_sub_zero_hour", "ra3_infinity_isle"]:
		var cfg := GameData.skirmish_default_config()
		cfg.map_layout = id
		cfg.fog_of_war = false
		BattleRequest.configure_skirmish(MatchRules.EXTENDED, cfg)
		var screen = load("res://scenes/battle.tscn").instantiate()
		add_child(screen)
		for frame in 5: await get_tree().physics_frame
		var st = screen.battle.stage_3d
		var count := 0
		var target := Vector2(10000,10000)
		for node in st._root_3d.get_children():
			if not (str(node.name).begins_with("Prop_il_seacliffwall") or str(node.name).begins_with("Prop_yu_cliffwall")): continue
			var mat = node.material_override
			check(mat != null, id + " cliff material")
			if mat != null:
				check(mat is ShaderMaterial and mat.shader == st.CLIFF_SHADER, id + " shader")
				if mat is ShaderMaterial:
					for key in ["cliff_color", "cliff_normal", "cliff_spec"]:
						var tex: Texture2D = mat.get_shader_parameter(key)
						check(tex != null and tex.get_size() == Vector2(1024, 1024) and tex.get_image().has_mipmaps(), id + " " + key)
					var source := "il_cliffwall02" if id != "ra3_infinity_isle" else "yu_cliffwall01"
					check(mat.get_shader_parameter("cliff_color") == st.TreeSway.texture(source), id + " retail cliff surface")
					check(mat.get_shader_parameter("macro_basis") == st._terrain_mat.get_shader_parameter("macro_basis"), id + " shared macro coordinates")
			count += node.multimesh.instance_count
			for i in node.multimesh.instance_count:
				var pos = node.multimesh.get_instance_transform(i).origin
				if Vector2(pos.x,pos.z).length() < target.length(): target = Vector2(pos.x,pos.z)
		check(count == expected[id], id + " cliffs")
		print("RIMS ",id," ",count," ",target)
		for pose in [[-48,24,49],[65,32,42],[-80,52,36]]:
			st.set_camera_pose(st.xz_3d_to_world_2d(target),pose[0],pose[1],pose[2])
			for frame in 8: await RenderingServer.frame_post_draw
			if OS.get_environment("IRON_OUT").is_empty(): continue
			var img = st._viewport.get_texture().get_image()
			check(img.save_png(OS.get_environment("IRON_OUT").path_join(id+str(pose[0])+".png")) == OK,id+" capture")
		screen.queue_free()
		await get_tree().process_frame
	print("RIM_CHECKS ",checks," failed=",failed)
	get_tree().quit(1 if failed else 0)
