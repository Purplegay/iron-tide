extends Node

var camera = null
var hud = self
var _cnc4_powers_bar := Cnc4PowersBar.new()
var errors := 0
var rays := 0

func _ready() -> void:
	call_deferred("_run")

func _run() -> void:
	var st := Ra3World3DStage.new()
	add_child(st)
	st.set_process(false)
	st.battle = self
	add_child(_cnc4_powers_bar)
	_cnc4_powers_bar.set_process(false)
	_cnc4_powers_bar.position = Vector2(12,275)
	_cnc4_powers_bar.size = Vector2(352, 320)
	st._vp_container = SubViewportContainer.new()
	add_child(st._vp_container)
	st._viewport = SubViewport.new()
	st._vp_container.add_child(st._viewport)
	st._camera_3d = Camera3D.new()
	st._viewport.add_child(st._camera_3d)
	st._camera_3d.fov = st.CAM_FOV_DEG
	for id in ["ra3_cold_showdown", "ra3_infinity_isle"]:
		var path: String = st.MAPS_3D_ROOT + id + "/"
		st.meta = JSON.parse_string(FileAccess.get_file_as_string(path + "map_meta.json"))
		st.span_x_3d = st.meta.span_x_3d
		st.span_z_3d = st.meta.span_z_3d
		st.water_y_3d = st.meta.water_y_3d
		if not st._load_heightmap(path):
			get_tree().quit(2)
			return
		st._init_camera_bounds()
		st._water_surface(PlaneMesh.new())
		for size in [Vector2i(1736,1196), Vector2i(1920,1080)]:
			st._viewport.size = size
			st._vp_container.size = size
			var edge := Vector2(-st.meta.play_tiles_x * 0.5 + 6, 0)
			var target := st.xz_3d_to_world_2d(edge)
			for collapsed in [true, false]:
				_cnc4_powers_bar._collapsed = collapsed
				st.set_camera_pose(target, 0, 44, 52.5)
				var pixel := st.world_2d_to_screen(target)
				print(id, size, collapsed, " edge=", pixel, " height=", st.cam_height)
				if pixel.x < (80 if collapsed else 390) or st.screen_to_world_2d(pixel).distance_to(target) > 3:
					errors += 1
			for i in 60:
				st._update_camera_transform(0.15)
			if st.world_2d_to_screen(target).x < 390:
				errors += 1
			st._manual_zoom_out = true
			st._update_camera_transform(1.0)
			if not is_equal_approx(st.cam_height, 44):
				errors += 1
			for yaw in range(0, 360, 45):
				for side in [Vector2.LEFT, Vector2.RIGHT, Vector2.UP, Vector2.DOWN, Vector2.ONE, -Vector2.ONE, Vector2(1,-1), Vector2(-1,1)]:
					var sample := st.xz_3d_to_world_2d(side * (Vector2(st.meta.play_tiles_x, st.meta.play_tiles_z) * 0.5 - Vector2.ONE * 9))
					st.set_camera_pose(sample, yaw, 44, 52.5)
					var screen := st.world_2d_to_screen(sample)
					if not Rect2(Vector2(0,72), Vector2(size) - Vector2(0,72)).has_point(screen) or Rect2(0,275,365,320).has_point(screen) or st.screen_to_world_2d(screen).distance_to(sample) > 3:
						print("MISS ", id, size, yaw, side, screen, " pick ", st.screen_to_world_2d(screen).distance_to(sample))
						errors += 1
				for pose in [Vector2(20,40), Vector2(44,52.5), Vector2(120,72)]:
					for dir in [Vector2.LEFT, Vector2.RIGHT, Vector2.UP, Vector2.DOWN, Vector2.ONE, -Vector2.ONE, Vector2(1,-1), Vector2(-1,1)]:
						st.set_camera_pose(st.xz_3d_to_world_2d(dir * 500), yaw, pose.x, pose.y)
						for corner in [Vector2.ZERO, Vector2(size.x,0), Vector2(size), Vector2(0,size.y)]:
							var origin := st._camera_3d.project_ray_origin(corner)
							var ray := st._camera_3d.project_ray_normal(corner)
							var hit := origin + ray * ((st.water_y_3d - origin.y) / ray.y)
							rays += 1
							if absf(hit.x) > st._camera_extent.x + 0.01 or absf(hit.z) > st._camera_extent.y + 0.01:
								errors += 1
			st.set_camera_pose(st.xz_3d_to_world_2d(Vector2.ONE * 500), 0, 44)
			st.focus_world_2d(st.xz_3d_to_world_2d(Vector2.ZERO))
			for i in 120:
				st._update_camera_transform(0.15)
			if not is_equal_approx(st.cam_pitch_deg, 52.5):
				errors += 1
			if not is_equal_approx(st.cam_height, 44):
				errors += 1
	print("EDGE rays=", rays, " errors=", errors)
	get_tree().quit(int(errors > 0))
