extends RefCounted

const SOURCE := "res://assets/ra3/skirmish_3d/_shared/scene.json"
const TEX := {"TSNoiseUrb":"ts_noise_urb", "TSCloudMed":"ts_cloud_med", "FXDepthLut":"fx_depth_lut"}
static var records: Dictionary = {}

static func read(id: String) -> Dictionary:
	if records.is_empty():
		records = JSON.parse_string(FileAccess.get_file_as_string(SOURCE))
	return records.get(id, {})

static func texture(scene: Dictionary, slot: int) -> String:
	var names: Array = scene.get("environment", [])
	var name: String = str(names[slot]) if slot < names.size() else ["TSNoiseUrb","TSCloudMed","EVDefault","FXDepthLut"][slot]
	return "ea_fx/" + str(TEX.get(name, name.to_lower())) + ".png"

static func sage_origin(meta: Dictionary) -> Vector3:
	return Vector3(meta.play_tiles_x * 5.0, meta.play_tiles_z * 5.0, 210.0)

static func bind_ground(meta: Dictionary, mat: ShaderMaterial, scene: Dictionary) -> void:
	mat.set_shader_parameter("retail_cell_uv", meta.has("texture_period_cells"))
	mat.set_shader_parameter("tile_repeat", 1.0 / float(meta.get("texture_period_cells", 4)))
	mat.set_shader_parameter("normal_strength", 0.75)
	var first := (int(scene.light_index) - 1) * 3
	var sun: Array = scene.lights[first]
	mat.set_shader_parameter("ambient", Vector3(sun[0], sun[1], sun[2]))
	for i in 3:
		var row: Array = scene.lights[first + i]
		mat.set_shader_parameter("dir" + str(i), -Vector3(row[6], row[8], -float(row[7])).normalized())
		mat.set_shader_parameter("rgb" + str(i), Vector3(row[3], row[4], row[5]))
	var origin := sage_origin(meta)
	mat.set_shader_parameter("macro_basis", Vector3(origin.x, -origin.y, 1.0 / float(meta.get("scale_3d_per_sage", 0.1))) / 660.0)
	bind_cloud(meta, mat)

static func bind_cloud(meta: Dictionary, mat: ShaderMaterial) -> void:
	var ray: Array = meta.get("lighting", {}).get("sun_dir_sage", [])
	if ray.size() < 3 or is_zero_approx(float(ray[2])): return
	var slope := Vector2(ray[0],ray[1]) / float(ray[2])
	var scale := 0.5 / (660.0 * float(meta.get("scale_3d_per_sage",0.1)))
	var center := Vector2(meta.play_tiles_x,meta.play_tiles_z) * 5.0
	# World origin is the playable center at SAGE altitude 210. Godot Z points south.
	mat.set_shader_parameter("retail_cloud_basis", Vector4(scale,-scale,scale*slope.x,scale*slope.y))
	mat.set_shader_parameter("retail_cloud_origin", (center - slope * 210.0) / 1320.0)

static func has_water(scene: Dictionary, meta: Dictionary) -> bool:
	# Older exports lack the global flag. Local polygons are independent.
	return bool(scene.get("global_water", {}).get("enabled", true)) or not meta.get("standing_water", []).is_empty()

static func bind_water(scene: Dictionary, material: ShaderMaterial) -> void:
	var values: Array = scene.get("environment_values", [3.0, 1.0])
	material.set_shader_parameter("transparent_water_depth", maxf(0.0, float(values[0])))
	material.set_shader_parameter("min_water_opacity", clampf(float(values[1]), 0.0, 1.0))

static func lights(scene: Dictionary, meta: Dictionary) -> void:
	var i := (int(scene.get("light_index", 0)) - 1) * 3
	if i < 0 or i + 2 >= scene.lights.size(): return
	var sun: Array = scene.lights[i]
	meta.lighting = {"ambient":sun.slice(0,3), "sun_color":sun.slice(3,6), "sun_dir_sage":sun.slice(6,9)}

static func add_lights(scene: Dictionary, root: Node3D, first: int) -> void:
	var start := (int(scene.get("light_index", 0)) - 1) * 3
	if start < 0: return
	for slot in range(first,3):
		var values: Array = scene.lights[start+slot]
		var rgb := Vector3(values[3],values[4],values[5])
		var energy := rgb[rgb.max_axis_index()]
		if energy <= 0.0: continue
		var ray := Vector3(values[6],values[8],-float(values[7]))
		var lamp := DirectionalLight3D.new()
		lamp.name = "RetailLight" + str(slot)
		lamp.light_color = Color(rgb.x/energy,rgb.y/energy,rgb.z/energy)
		lamp.light_energy = energy
		lamp.light_specular = 1.0 if slot == 0 else 0.0
		lamp.look_at_from_position(-ray*100.0,Vector3.ZERO,Vector3.UP)
		root.add_child(lamp)

# Uprising Common.fxh declares WW3DFog as static const DEFAULT_FOG_DISABLED.
# The serialized editor flag remains in scene.json for comparison.
static func fog(env: Environment) -> void:
	env.fog_enabled = false

# One batched draw before BlurU. The path is open. Sample by length so
# adding an intermediate control point does not increase the burst count.
static func shoreline(scene: Dictionary, meta: Dictionary, pixels: float, tex: Texture2D) -> MeshInstance2D:
	var verts := PackedVector2Array()
	var uv := PackedVector2Array()
	var colors := PackedColorArray()
	var indices := PackedInt32Array()
	var center := Vector2(float(meta.play_tiles_x), float(meta.play_tiles_z)) * 5.0
	var scale := float(meta.scale_3d_per_sage) * pixels
	var rng := RandomNumberGenerator.new()
	var paths := 0
	for wave in scene.get("waves", []):
		if wave.effect != "FXShorelineDense01" or wave.points.size() < 2: continue
		var curve := Curve2D.new()
		for p in wave.points:
			curve.add_point((Vector2(p[0], p[1]) - center) * Vector2(1,-1))
		var length := curve.get_baked_length()
		if length <= 0.01: continue
		paths += 1
		rng.seed = int(wave.id) + 131 * paths
		var frame := 0
		while frame < 150:
			for particle in 3:
				var dist := rng.randf() * length
				var pos := curve.sample_baked(dist) * scale
				var dir := (curve.sample_baked(minf(dist+1.0,length)) - curve.sample_baked(maxf(dist-1.0,0.0))).normalized()
				var size := rng.randf_range(100.0,250.0) * scale
				var speed := rng.randf_range(0.5,1.5)
				var props := Color(dir.x*0.5+0.5,dir.y*0.5+0.5,float(frame)/150.0,speed-0.5)
				var base := verts.size()
				for corner in [Vector2.ZERO,Vector2.RIGHT,Vector2.ONE,Vector2.DOWN]:
					var offset: Vector2 = corner - Vector2(0.5,0.5)
					verts.append(pos + (dir*offset.x*3.0 + dir.orthogonal()*offset.y)*size)
					uv.append(corner)
					colors.append(props)
				for idx in [0,1,2,0,2,3]: indices.append(base+idx)
			frame += rng.randi_range(5,50)
	if paths == 0: return null
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_TEX_UV] = uv
	arrays[Mesh.ARRAY_COLOR] = colors
	arrays[Mesh.ARRAY_INDEX] = indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	var node := MeshInstance2D.new()
	node.name = "RetailShoreline"
	node.set_meta("paths", paths)
	node.mesh = mesh
	node.texture = tex
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://shaders/ra3_shoreline.gdshader")
	mat.set_shader_parameter("pixel_scale",scale)
	node.material = mat
	return node
