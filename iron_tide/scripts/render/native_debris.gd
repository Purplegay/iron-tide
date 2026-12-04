extends Node2D
## Native C&C4 3D physical explosion debris chunks (GUX_CRAWLERB_COL / GDIDEBRIS*_COL),
## following the exact RA3 Ra3Wreck 3D SubViewport + rigid-body ballistic tumble architecture.

const ROOT := "res://assets/cnc4/gdi/fx3d/"
const FX_RES = preload("res://scripts/units/ra3_fx_resolution.gd")
const WRECK_SCALE := 0.78
const MAX_WRECKS := 12
const GRAVITY := 58.0
const GROUND_DRAG := 3.6

static var _cache: Dictionary = {}
var _viewport: SubViewport
var _root: Node3D
var _camera: Camera3D
var _parts: Array[Dictionary] = []
var _age := 0.0
var _life := 4.2
var _rect := Rect2(-128, -128, 256, 256)
var _heading := 0.0
var _eff_scale := 1.0
var _rng := RandomNumberGenerator.new()
var _step_acc := 0.0
var _trail_acc := 0.0

static func spawn_profile(host: Node, profile: String, world_pos: Vector2, heading: float, scale_mul := 1.0, col := Color(0.32, 0.34, 0.36)) -> Node2D:
	if host == null or DisplayServer.get_name() == "headless":
		return null
	var tree := host.get_tree()
	if tree == null:
		return null
	var live := tree.get_nodes_in_group("cnc4_wrecks_3d").filter(func(n): return is_instance_valid(n) and not n.is_queued_for_deletion())
	if live.size() >= MAX_WRECKS:
		live[0].queue_free()
	var w = load("res://scripts/render/native_debris.gd").new()
	w.position = world_pos
	host.add_child(w)
	w.add_to_group("cnc4_wrecks_3d")
	w._build(profile, heading, scale_mul, col)
	return w

static func _load_pack(pack_id: String) -> Dictionary:
	if _cache.has(pack_id):
		return _cache[pack_id]
	var path := ROOT + pack_id + ".json"
	if not FileAccess.file_exists(path):
		return {}
	var doc: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(path))
	var meshes: Array[ArrayMesh] = []
	for p: Dictionary in doc.get("pieces", []):
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		var verts := PackedVector3Array()
		var nrms := PackedVector3Array()
		var uvs := PackedVector2Array()
		var va: Array = p.vertices
		var na: Array = p.normals
		var ua: Array = p.uv
		for i in range(0, va.size(), 3):
			verts.append(Vector3(float(va[i]), float(va[i + 1]), float(va[i + 2])))
			nrms.append(Vector3(float(na[i]), float(na[i + 1]), float(na[i + 2])).normalized())
		for i in range(0, ua.size(), 2):
			uvs.append(Vector2(float(ua[i]), float(ua[i + 1])))
		var idx := PackedInt32Array()
		var ia: Array = p.indices
		for i in range(0, ia.size(), 3):
			idx.append_array([int(ia[i]), int(ia[i + 2]), int(ia[i + 1])])
		arrays[Mesh.ARRAY_VERTEX] = verts
		arrays[Mesh.ARRAY_NORMAL] = nrms
		arrays[Mesh.ARRAY_TEX_UV] = uvs
		arrays[Mesh.ARRAY_INDEX] = idx
		var am := ArrayMesh.new()
		am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		var st := SurfaceTool.new()
		st.create_from(am, 0)
		st.generate_tangents()
		meshes.append(st.commit())
	var entry := {"doc": doc, "meshes": meshes}
	_cache[pack_id] = entry
	return entry

func _build(pack_id: String, heading: float, scale_mul: float, col: Color) -> void:
	_rng.randomize()
	var pack := _load_pack(pack_id)
	if pack.is_empty():
		queue_free()
		return
	_life = _rng.randf_range(3.6, 4.8)
	_heading = heading
	_eff_scale = scale_mul * WRECK_SCALE
	var eff_scale := _eff_scale
	var span := clampf(240.0 * eff_scale, 160.0, 320.0)
	_rect = Rect2(-span * 0.5, -span * 0.5 - 12.0, span, span)

	_viewport = SubViewport.new()
	_viewport.size = Vector2i(384, 384)
	_viewport.transparent_bg = true
	_viewport.own_world_3d = true
	_viewport.msaa_3d = Viewport.MSAA_4X
	_viewport.render_target_update_mode = SubViewport.UPDATE_ONCE
	add_child(_viewport)

	var space := Node3D.new()
	_viewport.add_child(space)
	_root = Node3D.new()
	_root.rotation.y = Iso.eff_angle() - heading
	_root.scale = Vector3.ONE * eff_scale
	space.add_child(_root)

	_camera = Camera3D.new()
	space.add_child(_camera)
	_camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	_camera.size = span / 1.5
	_camera.position = Vector3(0, 74, 112)
	_camera.rotation_degrees.x = -30
	preload("res://scripts/units/ra3_lighting.gd").install(space)

	var pieces: Array = pack.doc.pieces
	var meshes: Array = pack.meshes
	var dark_col := Color(col.r * 0.35, col.g * 0.35, col.b * 0.35, 1.0)
	for i in pieces.size():
		var piece: Dictionary = pieces[i]
		var body := Node3D.new()
		var c: Array = piece.center
		var start := Vector3(float(c[0]), maxf(3.0, float(c[1])), float(c[2]))
		body.position = start
		_root.add_child(body)

		var mi := MeshInstance3D.new()
		mi.mesh = meshes[i]
		var mat := ShaderMaterial.new()
		Cnc4BuildingModel.setup_cnc4_surface(mat, piece, ROOT, dark_col, false)
		mat.set_shader_parameter("bloom_intensity", 0.35)
		mi.material_override = mat
		body.add_child(mi)

		var radial := Vector3(start.x, 0.0, start.z)
		if radial.length_squared() < 1.0:
			var a := _rng.randf() * TAU
			radial = Vector3(cos(a), 0.0, sin(a)) * _rng.randf_range(8.0, 20.0)
		var out_dir := radial.normalized()
		var vel := out_dir * _rng.randf_range(26.0, 62.0) + Vector3(_rng.randf_range(-14.0, 14.0), _rng.randf_range(34.0, 66.0), _rng.randf_range(-14.0, 14.0))
		var spin := Vector3(_rng.randf_range(-6.5, 6.5), _rng.randf_range(-6.5, 6.5), _rng.randf_range(-6.5, 6.5))
		var min_y := maxf(1.5, -meshes[i].get_aabb().position.y * 0.5)
		_parts.append({"node": body, "vel": vel, "spin": spin, "min_y": min_y, "bounces": 0})
	_viewport.render_target_update_mode = SubViewport.UPDATE_ONCE
	queue_redraw()

func _process(delta: float) -> void:
	if get_tree().paused:
		return
	var nd := BattleClock.native_visual_delta(delta)
	_age += nd
	if _age >= _life:
		queue_free()
		return
	_step_acc += nd
	if _step_acc < 1.0 / 30.0:
		return
	var dt := _step_acc
	_step_acc = 0.0
	var sinking := _age > _life * 0.72
	for p: Dictionary in _parts:
		var node: Node3D = p.node
		var vel: Vector3 = p.vel
		var spin: Vector3 = p.spin
		var min_y: float = float(p.min_y)
		if sinking:
			node.position.y -= dt * 14.0
		else:
			vel.y -= GRAVITY * dt
			node.position += vel * dt
			if node.position.y <= min_y:
				node.position.y = min_y
				if int(p.bounces) < 2 and absf(vel.y) > 10.0:
					vel.y = -vel.y * 0.34
					vel.x *= 0.62
					vel.z *= 0.62
					spin *= 0.55
					p.bounces = int(p.bounces) + 1
				else:
					vel.y = 0.0
					var drag := exp(-GROUND_DRAG * dt)
					vel.x *= drag
					vel.z *= drag
					spin *= drag
			node.rotation += spin * dt
		p.vel = vel
		p.spin = spin
	if _age < 1.55 and not sinking and not _parts.is_empty():
		_trail_acc += dt
		if _trail_acc >= 0.12:
			_trail_acc = 0.0
			var layer := preload("res://scripts/render/native_fx.gd")._layer()
			if layer != null:
				var emitted := 0
				for p: Dictionary in _parts:
					var node: Node3D = p.node
					if node.position.y > float(p.min_y) + 3.0:
						var scaled := node.position * _eff_scale
						var off_2d := Vector2(scaled.x, scaled.z).rotated(_heading) * 1.5
						var wp := position + off_2d
						var slift := -maxf(0.0, scaled.y * 1.5)
						layer.spawn_sprite("FXSmoke4x", wp, 12.0, 28.0, 0.52, Color(0.24, 0.23, 0.24, 0.48), false, 1.0, 2, 2, randf() * TAU, Vector2(0, -14.0), slift)
						if _age < 0.75 and emitted == 0:
							layer.spawn_sprite("FXFlamesOrange_6x6", wp, 10.0, 20.0, 0.30, Color(1.0, 0.80, 0.44, 0.85), true, 1.35, 6, 6, 0.0, Vector2.ZERO, slift)
						emitted += 1
						if emitted >= 2:
							break
	if _root != null:
		_root.rotation.y = Iso.eff_angle() - _heading
	if _viewport != null:
		FX_RES.update(self, _viewport, _rect.size.x, 384)
		_viewport.render_target_update_mode = SubViewport.UPDATE_ONCE
	queue_redraw()

func _draw() -> void:
	if _viewport == null:
		return
	Iso.begin(self)
	var fade := 1.0 if _age < _life * 0.75 else clampf(1.0 - (_age - _life * 0.75) / maxf(0.1, _life * 0.25), 0.0, 1.0)
	draw_texture_rect(_viewport.get_texture(), _rect, false, Color(0.68, 0.65, 0.62, fade))
