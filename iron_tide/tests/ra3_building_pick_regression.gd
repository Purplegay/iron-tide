extends "res://tests/ra3_stage_building_turret_regression.gd"

func _run() -> void:
	var cfg := GameData.skirmish_default_config()
	cfg.map_layout = "ra3_infinity_isle"
	cfg.fog_of_war = false
	cfg.country = "Russia"
	BattleRequest.configure_skirmish("iron_tide", cfg)
	var screen = load("res://scenes/battle.tscn").instantiate()
	add_child(screen)
	for i in 4: await get_tree().physics_frame
	var w = screen.battle
	var st = _build_headless_stage(w)
	w.stage_3d = st
	var center: Vector2 = w.player_start() + Vector2(410, 310)
	st.set_camera_pose(center, 45.0, 36.0, 74.0)
	st._update_camera_transform(1.0)
	var b = w._place_building("R3S_AIR", "ally", center, true)
	var key: int = b.get_instance_id()
	st._spawn_building_proxy(key,b)
	var rec: Dictionary = st._building_proxies[key]
	rec.quad.hide()
	rec.root.global_position = st.world_2d_to_3d(center, true, 0.0)
	# 两片相隔的围栏，中间留出可点击的地面。
	var pieces := []
	for x in [-14.0,14.0]:
		var m := MeshInstance3D.new()
		m.mesh = BoxMesh.new()
		m.mesh.size = Vector3(2,4,2)
		rec.root.add_child(m)
		m.position = Vector3(x,2,0)
		pieces.append(m)
	rec.parts = pieces
	var gap: Vector2 = st.world_3d_to_screen(rec.root.global_position + Vector3(0,2,0))
	var wall: Vector2 = st.world_3d_to_screen(pieces[0].global_position)
	for building in [true,false]:
		b.under_construction = building
		_check(st.pick_actor_at_screen(wall,false,false,true) == b,"wall")
		_check(st.pick_actor_at_screen(gap,false,false,true) == null,"empty rectangle")
		_check(st.pick_actor_at_screen(gap,false,false) == null,"hover")
	var tri := ArrayMesh.new()
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = PackedVector3Array([Vector3(-6,0,0),Vector3(6,0,0),Vector3(-6,10,0)])
	tri.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arr)
	pieces[0].mesh = tri
	var hole: Vector2 = st.world_3d_to_screen(pieces[0].to_global(Vector3(4,8,0)))
	var body: Vector2 = st.world_3d_to_screen(pieces[0].to_global(Vector3(-4,2,0)))
	_check(st.pick_actor_at_screen(hole,false,false,true) == null,"empty triangle corner")
	_check(st.pick_actor_at_screen(body,false,false,true) == b,"triangle body")
	var u = w.spawn_unit("E1","ally",center + Vector2(-300,0))
	w.selected_units = [u]
	var ground: Vector2 = st.screen_to_world_2d(gap)
	var before: Vector2 = u.move_target
	w._issue_order(ground)
	_check(u.move_target != before and u.move_target.distance_to(ground) < before.distance_to(ground),"ground move")
	print("BUILDING_PICK checks=",_checks," failed=",_failed)
	get_tree().quit(int(_failed > 0))
