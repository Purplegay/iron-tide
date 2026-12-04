extends RefCounted

# 保留地面拓扑，过滤投影后退化的面。
static func append_face(out: PackedInt32Array, p: PackedVector2Array, a: int, b: int, c: int) -> void:
	var area := (p[b] - p[a]).cross(p[c] - p[a])
	if is_finite(area) and absf(area) > 0.0001:
		out.append(a)
		out.append(b)
		out.append(c)

static func grid_indices(points: PackedVector2Array, visible: Array[bool], divisions: int) -> PackedInt32Array:
	var indices := PackedInt32Array()
	var stride := divisions + 1
	for y in divisions:
		for x in divisions:
			var a := y * stride + x
			var d := a + stride
			if visible[a] and visible[a + 1] and visible[d + 1] and visible[d]:
				append_face(indices, points, a, a + 1, d + 1)
				append_face(indices, points, a, d + 1, d)
	return indices

static func draw_grid(item: RID, points: PackedVector2Array, visible: Array[bool], divisions: int, color: Color, texture: Texture2D) -> bool:
	var indices := grid_indices(points, visible, divisions)
	if indices.is_empty():
		return false
	var uv := PackedVector2Array()
	for y in divisions + 1:
		for x in divisions + 1:
			uv.append(Vector2(x, y) / divisions)
	RenderingServer.canvas_item_add_triangle_array(item, indices, points, PackedColorArray([color]), uv, PackedInt32Array(), PackedFloat32Array(), texture.get_rid())
	return true

# 最后一个点是贴地圆心，圆周按原采样顺序闭合。
static func disc_indices(points: PackedVector2Array) -> PackedInt32Array:
	var indices := PackedInt32Array()
	var center := points.size() - 1
	for i in center:
		append_face(indices, points, center, i, (i + 1) % center)
	return indices
