extends RefCounted
## 起义 1.1 VacuumBombSeed / MISSLE_ATKA，帧 104–119 匀速下降。
## 以事件剩余时间采样，读档、暂停与快进无需额外的弹体状态。
const ROOT := "res://assets/ra3/t1_soviet/R3S_VAC/"
const SKIN := preload("res://assets/ra3/t1_soviet/R3S_VAC/SBSuperweaponAdvanced.png")
const SMOKE := preload("res://assets/ra3/t1_soviet/support/FXFactorySmoke01.png")
const FLAME := preload("res://assets/ra3/t1_soviet/support/FXLenzFlare01.png")
const FALL := 15.0 / 30.0
static var body: ArrayMesh

static func height(ev: Dictionary) -> float:
	var left := float(ev.get("delay", 3.0)) - float(ev.age)
	if left <= 0.0 or left > FALL:
		return -1.0
	return left / FALL * 598.1393

# 取原版建筑中同名独立网格的正面投影。局部原点在弹头，尾部朝上。
static func mesh() -> ArrayMesh:
	if body != null:
		return body
	var cached: Dictionary = Cnc4BuildingModel.resources.get(ROOT, {})
	var skin: Dictionary = cached.skin if cached.has("skin") else AssetIO.load_json(ROOT + "skin.json", {})
	for part in skin.get("meshes", []):
		if part.get("layer", "") != "SBSUPERWEAPONADVANCED_MISSLE_SKN":
			continue
		var points := PackedVector2Array()
		var uv := PackedVector2Array()
		var colors := PackedColorArray()
		var indices := PackedInt32Array()
		for i in range(0, part.vertices.size(), 3):
			points.append(Vector2(float(part.vertices[i]) + 16.6851, float(part.vertices[i+1]) - 75.4665))
			var j := int(i / 3) * 2
			uv.append(Vector2(part.uv[j], part.uv[j+1]))
			var light := clampf(0.88 - 0.32 * float(part.normals[i]) + 0.14 * float(part.normals[i+1]), 0.5, 1.2)
			colors.append(Color(light, light, light))
		for i in range(0, part.indices.size(), 3):
			var a := int(part.indices[i])
			var b := int(part.indices[i+1])
			var c := int(part.indices[i+2])
			if (points[b] - points[a]).cross(points[c] - points[a]) > 0.0001:
				indices.append_array(PackedInt32Array([a,b,c]))
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = points
		arrays[Mesh.ARRAY_TEX_UV] = uv
		arrays[Mesh.ARRAY_COLOR] = colors
		arrays[Mesh.ARRAY_INDEX] = indices
		body = ArrayMesh.new()
		body.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		return body
	return null

static func draw_iso(canvas: CanvasItem, ev: Dictionary) -> void:
	var h := height(ev)
	if h < 0.0: return
	var tip: Vector2 = ev.pos + Iso.lift_world_offset(h)
	draw_body(canvas, Transform2D(Iso.eff_angle(), Iso.up(), 0.0, tip), float(ev.age))

static func draw_stage(canvas: CanvasItem, stage, fb, ev: Dictionary) -> void:
	var h := height(ev)
	if h < 0.0 or canvas == null: return
	var tip: Vector2 = fb.surface(stage, ev.pos, 0.8 + h / stage.world_px_per_3d)
	if tip.x < -9000.0: return
	var sc: float = fb.pixel_scale(stage, ev.pos)
	draw_body(canvas, Transform2D(0.0, Vector2.ONE * sc, 0.0, tip), float(ev.age))

static func draw_body(canvas: CanvasItem, pose: Transform2D, age: float) -> void:
	var model := mesh()
	if model == null: return
	canvas.draw_set_transform_matrix(pose)
	for i in 9:
		var p := fposmod(age * 3.5 + i / 9.0, 1.0)
		var width := 15.0 + 32.0 * p
		var center := Vector2(sin(13.0 * p + age * 4.0) * 4.0 * p, -69.0 - 130.0 * p)
		canvas.draw_texture_rect(SMOKE, Rect2(center - Vector2.ONE * width * 0.5, Vector2.ONE * width), false, Color(0.8,0.76,0.7,0.68 * (1.0-p)))
	var length := 52.0 + 7.0 * sin(age * 83.0)
	canvas.draw_texture_rect(FLAME, Rect2(-14.0,-55.0-length,28.0,length), false, Color(1.0,0.52,0.12))
	canvas.draw_texture_rect(FLAME, Rect2(-8.0,-84.0,16.0,30.0), false, Color(1.0,0.95,0.72))
	canvas.draw_mesh(model, SKIN)
	canvas.draw_set_transform_matrix(Transform2D.IDENTITY)
