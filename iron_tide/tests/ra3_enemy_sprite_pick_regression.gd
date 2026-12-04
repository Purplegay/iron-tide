extends "res://tests/ra3_stage_building_turret_regression.gd"

func _run() -> void:
	var cfg := GameData.skirmish_default_config()
	cfg.map_layout = "ra3_corporate_warfare"
	cfg.fog_of_war = true
	cfg.country = "Russia"
	BattleRequest.configure_skirmish("iron_tide", cfg)
	var screen = load("res://scenes/battle.tscn").instantiate()
	add_child(screen)
	for i in 4: await get_tree().physics_frame
	var w = screen.battle
	var st = _build_headless_stage(w)
	w.stage_3d = st
	var center: Vector2 = w.player_start() + Vector2(410, 310)
	var u = w.spawn_unit("HTNK", "ally", center + Vector2(-300, 0))
	w.selected_units = [u]
	var cursor = preload("res://scripts/ui/battle_cursor.gd").new()
	cursor.battle = w
	for id in ["NAPOWR", "GAPOWR", "YAPOWR", "NAMISL", "NAHAND"]:
		st.set_camera_pose(center, 45.0, 36.0, 74.0)
		st._update_camera_transform(1.0)
		var b = w._place_building(id, "enemy", center, true)
		b._buildup_play = -1.0
		b.under_construction = false
		var key: int = b.get_instance_id()
		st._spawn_building_proxy(key, b)
		if not w.actor_visible_to("ally", b):
			st._update_building_proxy(key, b)
			_check(st.pick_actor_at_screen(Vector2(640, 330), false, true) != b, id + " hidden")
		w.fog.reveal_protocol_area("ally", center, 250.0)
		st._update_building_proxy(key, b)
		var rec: Dictionary = st._building_proxies[key]
		var sp: Vector2 = st.world_3d_to_screen(rec.root.global_position + Vector3.UP * 3.0)
		var p: Vector2 = st.screen_to_world_2d(sp)
		print("PICK ", id, " body=", rec.quad.visible, " bounds=", st._proxy_billboard_rect(rec), " sp=", sp, " visible=", w.actor_visible_to("ally", b))
		_check(w._pick_enemy_at(p) == b, id + " hover")
		_check(cursor.sample_pointer(p) == "attack" and w.hover_entity == b, id + " cursor")
		st._handle_single_left_click(sp, p, false)
		_check(w.health_inspection_target == b, id + " inspect")
		w.selected_units = [u]
		_right_click(st, sp)
		_check(u.attack_target == b, id + " order")
		if id == "NAPOWR":
			var infantry = w.spawn_unit("E1", "enemy", center)
			var uid: int = infantry.get_instance_id()
			st._spawn_unit_proxy(uid, infantry)
			st._update_unit_proxy(uid, infantry)
			var ur: Dictionary = st._unit_proxies[uid]
			var found := false
			var solid := false
			for x in range(-80, 81, 2):
				var pt := sp + Vector2(x, 0)
				var tier: int = st._sprite_hits_screen_point(ur, infantry, pt).get("tier", -1)
				if tier == 0 and not solid:
					solid = true
					_check(st.pick_actor_at_screen(pt, false, true) == infantry, "unit body retains priority")
				if tier == 1 and not found and st._sprite_hits_screen_point(rec, b, pt).get("tier", -1) == 0:
					found = true
					_check(st.pick_actor_at_screen(pt, false, true) == b, "unit padding over solid building")
			_check(found and solid, "overlap samples")
		center += Vector2(280, 0)
	cursor.free()
	var snapshot: Dictionary = BattleSaves.Snapshot.new().capture(w)
	BattleSaves.Snapshot.new().restore(w, snapshot)
	var restored := 0
	for b in w.buildings:
		if b.side != "enemy" or b.building_id not in ["NAHAND", "YAPOWR"]: continue
		var key: int = b.get_instance_id()
		st.set_camera_pose(b.global_position, 45.0, 36.0, 74.0)
		st._update_camera_transform(1.0)
		w.fog.reveal_protocol_area("ally", b.global_position, 250.0)
		st._spawn_building_proxy(key, b)
		st._update_building_proxy(key, b)
		var sp: Vector2 = st.world_3d_to_screen(st._building_proxies[key].root.global_position + Vector3.UP * 3.0)
		_check(w._pick_enemy_at(st.screen_to_world_2d(sp)) == b, b.building_id + " restored")
		restored += 1
	_check(restored >= 2, "restored targets")
	print("ENEMY_PICK checks=", _checks, " failed=", _failed)
	get_tree().quit(int(_failed > 0))

func _right_click(st, sp: Vector2) -> void:
	for down in [true, false]:
		var event := InputEventMouseButton.new()
		event.position = sp
		event.button_index = MOUSE_BUTTON_RIGHT
		event.pressed = down
		st._unhandled_input(event)
