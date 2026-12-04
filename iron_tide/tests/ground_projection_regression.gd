extends SceneTree

const GroundProjection = preload("res://scripts/world/ground_projection.gd")
var failures := 0

func check(ok: bool, label: String) -> void:
	if not ok:
		failures += 1
		push_error(label)

func _initialize() -> void:
	var folded := PackedVector2Array([Vector2.ZERO, Vector2(8, 8), Vector2(0, 8), Vector2(8, 0)])
	check(Geometry2D.triangulate_polygon(folded).is_empty(), "原交叉轮廓应无法剖分")
	var visible: Array[bool] = [true, true, true, true]
	var grid := PackedVector2Array([folded[0], folded[1], folded[3], folded[2]])
	check(GroundProjection.grid_indices(grid, visible, 1).size() == 6, "交叉贴花保留两面")
	visible[0] = false
	check(GroundProjection.grid_indices(grid, visible, 1).is_empty(), "镜头后裁剪")
	visible[0] = true
	grid[1] = grid[0]
	check(GroundProjection.grid_indices(grid, visible, 1).size() == 3, "保留未退化半格")
	grid.fill(Vector2.ZERO)
	check(GroundProjection.grid_indices(grid, visible, 1).is_empty(), "完全退化时不提交")
	folded.append(Vector2(2, 3))
	check(GroundProjection.disc_indices(folded).size() == 12, "交叉轮廓保留四个扇面")
	var item := RenderingServer.canvas_item_create()
	var tex := ImageTexture.create_from_image(Image.create(2, 2, false, Image.FORMAT_RGBA8))
	for mode in 4:
		var points := PackedVector2Array()
		visible.clear()
		for y in 5:
			for x in 5:
				points.append(project(x - 2, y - 2, mode))
				visible.append(true)
		check(GroundProjection.grid_indices(points, visible, 4).size() == 96, "贴花网格 %d" % mode)
		check(GroundProjection.draw_grid(item, points, visible, 4, Color.WHITE, tex), "贴花提交")
		var disc := PackedVector2Array()
		for i in 64:
			var v := Vector2.from_angle(TAU * i / 64.0) * 2.0
			disc.append(project(v.x, v.y, mode))
		disc.append(project(0, 0, mode))
		var indices := GroundProjection.disc_indices(disc)
		check(indices.size() == 192 and indices[-1] == 0, "圆周闭合 %d" % mode)
		RenderingServer.canvas_item_add_triangle_array(item, indices, disc, PackedColorArray([Color.WHITE]))
	RenderingServer.free_rid(item)
	print("ground_projection failures=", failures)
	quit(int(failures > 0))

func project(x: float, y: float, mode: int) -> Vector2:
	var height: float = [0.0, x * 0.3 + y * 0.2, 5.0 if y > 0.5 else 0.0, maxf(0, y + x * 0.3)][mode]
	return Vector2(x * 16, y * 10 - height * 14)
