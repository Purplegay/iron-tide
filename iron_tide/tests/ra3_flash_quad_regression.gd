extends Node

const FX = preload("res://scripts/world/ra3_stage_ra3_fx.gd")

func _ready() -> void:
	var old_failures := 0
	var item := RenderingServer.canvas_item_create()
	var normal := 0
	var rejected := 0
	var failures := 0
	for origin in [Vector2(640, 360), Vector2(4096, 2160)]:
		for facing in 32:
			var axis := Vector2.from_angle(TAU * facing / 32.0)
			for scale in [0.25, 1.0, 3.0]:
				for phase in [0.01, 0.5, 0.99]:
					var tip: Vector2 = origin + axis * (20.0 * scale * phase)
					for roll in [0.0, PI * 0.25, PI * 0.5, PI]:
						var width: Vector2 = (axis.orthogonal() * cos(roll) + Vector2.UP * sin(roll)) * (4.0 * scale * (1.0 - phase))
						var pts := quad(origin, tip, width)
						var valid := FX._valid_flash_quad(pts)
						if valid:
							normal += 1
							if Geometry2D.triangulate_polygon(pts).size() != 6:
								old_failures += 1
							var local := PackedVector2Array([Vector2.ZERO, pts[1] - pts[0], pts[2] - pts[0], pts[3] - pts[0]])
							if Geometry2D.triangulate_polygon(local).size() != 6:
								failures += 1
							RenderingServer.canvas_item_add_triangle_array(item, FX._flash_indices, pts, PackedColorArray([Color.WHITE]))
						else:
							rejected += 1
						if roll == 0.0 and not valid:
							failures += 1
	var far := Vector2(8192, 8192)
	var thin := Vector2(0, 0.00015)
	var collapsed := quad(far, far + Vector2(100, 0), thin)
	print("old_area=", absf(thin.cross(Vector2(100, 0))), " old_indices=", Geometry2D.triangulate_polygon(collapsed).size())
	for bad in [collapsed, quad(Vector2.ZERO, Vector2.RIGHT, Vector2.RIGHT), quad(Vector2.ZERO, Vector2.ZERO, Vector2.UP), quad(Vector2.ZERO, Vector2.INF, Vector2.UP), PackedVector2Array([Vector2.ZERO, Vector2.ONE, Vector2.UP, Vector2.RIGHT])]:
		if FX._valid_flash_quad(bad):
			failures += 1
	RenderingServer.free_rid(item)
	print("old_failures=", old_failures)
	print("flash accepted=", normal, " rejected=", rejected, " failures=", failures)
	get_tree().quit(1 if failures else 0)

func quad(a: Vector2, b: Vector2, span: Vector2) -> PackedVector2Array:
	return PackedVector2Array([a - span, a + span, b + span, b - span])
