extends RefCounted

const ROOT := "res://assets/ra3/skirmish_3d/_shared/tree_sway"
const SHADER := preload("res://shaders/ra3_foliage_wind_3d.gdshader")
const ALPHA := preload("res://shaders/ra3_plant_alpha.gdshader")
const ADD := preload("res://shaders/ra3_plant_add.gdshader")
const GLOW := preload("res://shaders/ra3_plant_glow.gdshader")
const OBJECT := preload("res://shaders/ra3_plant_object.gdshader")
static var catalog: Dictionary = {}
static var textures: Dictionary = {}

static func binding(pid: String, index: int) -> Dictionary:
	if catalog.is_empty():
		catalog = JSON.parse_string(FileAccess.get_file_as_string(ROOT + ".json"))
	return catalog.parts.get(pid + "/" + str(index), {})

static func texture(key: String) -> Texture2D:
	if textures.has(key):
		return textures[key]
	var entry: Array = catalog.textures[key]
	var file := FileAccess.open(ROOT + ".bin", FileAccess.READ)
	if file == null:
		push_error("Missing Uprising TreeSway mip data: " + key)
		return null
	file.seek(int(entry[2]))
	var bytes := file.get_buffer(int(entry[3]))
	file.close()
	var formats := {"DXT1":Image.FORMAT_DXT1, "DXT3":Image.FORMAT_DXT3, "DXT5":Image.FORMAT_DXT5}
	var img := Image.create_from_data(int(entry[0]), int(entry[1]), true, formats[entry[4]], bytes)
	if img == null or img.is_empty():
		push_error("Invalid Uprising TreeSway mip data: " + key)
		return null
	if OS.has_feature("mobile") and not OS.has_feature("s3tc"):
		if img.decompress() != OK:
			push_error("Cannot decode Uprising TreeSway texture: " + key)
			return null
	textures[key] = ImageTexture.create_from_image(img)
	return textures[key]

static func vector(values: Array) -> Vector3:
	return Vector3(values[0], values[1], values[2])

static func shader_for(data: Dictionary) -> Shader:
	if data.shader == "objectsterrain.fx": return preload("res://shaders/ra3_cliff_3d.gdshader")
	if data.shader == "objectsgeneric.fx": return OBJECT
	if data.blend == 1: return ALPHA
	if data.blend == 2: return ADD if data.depth_write else GLOW
	return SHADER

static func material(data: Dictionary, scene: Dictionary, meta: Dictionary, cloud: Texture2D, macro: Texture2D) -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = shader_for(data)
	if data.shader == "objectsterrain.fx":
		preload("res://scripts/world/ra3_retail_scene.gd").bind_ground(meta, mat, scene)
		mat.set_shader_parameter("cliff_color", texture(data.texture))
		mat.set_shader_parameter("cliff_normal", texture(data.normal))
		mat.set_shader_parameter("cliff_spec", texture(data.spec))
		mat.set_shader_parameter("macro_tex", macro)
		mat.set_shader_parameter("cloud_tex", cloud)
		return mat
	mat.set_shader_parameter("emissive", vector(data.emissive))
	mat.set_shader_parameter("alpha_test", data.alpha_test)
	if data.has("normal"):
		mat.set_shader_parameter("normal_tex", texture(data.normal))
		mat.set_shader_parameter("spec_tex", texture(data.spec))
		mat.set_shader_parameter("bump", data.bump)
		mat.set_shader_parameter("env_tex", preload("res://assets/ra3/EVDefault.dds"))
	mat.set_shader_parameter("cut_back_faces", data.cull)
	mat.set_shader_parameter("use_vertex_color", data.has("colors"))
	if cloud != null:
		mat.set_shader_parameter("use_cloud", true)
		mat.set_shader_parameter("stage_cloud", cloud)
		preload("res://scripts/world/ra3_retail_scene.gd").bind_cloud(meta, mat)
	mat.set_shader_parameter("albedo_tex", texture(data.texture))
	mat.set_shader_parameter("sway", vector(data.sway))
	mat.set_shader_parameter("sage_origin", preload("res://scripts/world/ra3_retail_scene.gd").sage_origin(meta))
	mat.set_shader_parameter("scale_3d", float(meta.scale_3d_per_sage))
	mat.set_shader_parameter("ambient", vector(meta.lighting.ambient) * vector(data.ambient))
	var start := (int(scene.light_index) - 1) * 3
	for i in 3:
		var row: Array = scene.lights[start + i]
		var ray := Vector3(row[6], row[8], -float(row[7]))
		mat.set_shader_parameter("dir" + str(i), -ray.normalized())
		mat.set_shader_parameter("rgb" + str(i), vector(row.slice(3, 6)) * vector(data.diffuse))
	return mat

static func vertex_colors(data: Dictionary, count: int) -> PackedColorArray:
	var weights := str(data.weights).hex_decode()
	assert(weights.size() == count)
	var colors := PackedColorArray()
	colors.resize(count)
	if data.has("colors"):
		var rgba := str(data.colors).hex_decode()
		for i in count:
			colors[i] = Color8(rgba[4*i], rgba[4*i+1], rgba[4*i+2], rgba[4*i+3])
		return colors
	for i in count:
		colors[i] = Color(1.0, 1.0, 1.0, weights[i] / 255.0)
	return colors
