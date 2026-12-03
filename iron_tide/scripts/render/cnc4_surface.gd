extends RefCounted

const Assets = preload("res://scripts/render/native_assets.gd")
const CNC4_SHADER = preload("res://shaders/cnc4_object_gdi.gdshader")
const GDI_ENV_CUBE = preload("res://assets/cnc4/gdi/GDI_ENV_cube.dds")
const METAL_ENV_CUBE = preload("res://assets/ra3/EVDefault.dds")
const GDI_SCROLL = preload("res://assets/cnc4/gdi/GDI_Scroll.png")

static func setup_mesh_fx(mat: ShaderMaterial, part: Dictionary, folder: String) -> void:
	var c: Dictionary = part.native_material.constants
	mat.shader = preload("res://shaders/cnc4_mesh_fx.gdshader")
	var count := int(c.get("NumTextures", 1))
	for i in mini(count, 2):
		var key := "Texture_%d" % i
		var tex := Assets.load_mip_texture(folder + str(part.material[key]))
		mat.set_shader_parameter("base_tex" if i == 0 else "second_tex", tex)
		var v: Array = c["TexCoordTransform_%d" % i]
		var move := int(c["TexCoordMapper_%d" % i]) == 1
		mat.set_shader_parameter("coord%d" % i, Vector4(v[0], v[1], v[2], v[3]) if move else Vector4(1, 1, 0, 0))
	var diffuse: Array = c.ColorDiffuse
	var emission: Array = c.ColorEmissive
	var tint := Vector3(diffuse[0], diffuse[1], diffuse[2])
	tint += Vector3(emission[0], emission[1], emission[2]) * float(c.EmissiveHDRMultipler[0])
	mat.set_shader_parameter("tint", tint)
	# EA additive uses ONE/ONE even for the Kodiak lights authored with Opacity=0.
	mat.set_shader_parameter("opacity", 1.0 if int(c.BlendMode) == 2 else float(c.Opacity[0]))
	mat.set_shader_parameter("edge_fade", float(c.EdgeFadeOut[0]))
	var gain := 2.0 if int(c.SecondaryTextureBlendMode) == 1 else 1.0
	mat.set_shader_parameter("second_gain", gain if count > 1 else 0.0)

static func setup_cnc4_surface(mat: ShaderMaterial, part: Dictionary, folder: String, house_col: Color, is_small := false) -> void:
	if part.get("material", {}).has("Texture_0") and folder.begins_with("res://assets/cnc4/gdi/C4GDI_"):
		setup_mesh_fx(mat, part, folder)
		return
	mat.shader = CNC4_SHADER
	mat.set_shader_parameter("environment_map", GDI_ENV_CUBE)
	mat.set_shader_parameter("metal_env_map", METAL_ENV_CUBE)
	mat.set_shader_parameter("scroll_map", Assets.load_mip_texture("res://assets/cnc4/gdi/GDI_Scroll.png"))
	mat.set_shader_parameter("occluded_light", preload("res://scripts/units/ra3_lighting.gd").source.occluded_luminance_scale)
	var consts: Dictionary = part.get("native_material", {}).get("constants", {})
	mat.set_shader_parameter("alpha_test", bool(consts.get("AlphaTestEnable", false)) or "SCAFFOLD" in str(part.get("layer","")))
	var em_arr = consts.get("EnvMult", [1.0])
	var em_val := float(em_arr[0]) if (em_arr is Array and not em_arr.is_empty()) else float(em_arr)
	mat.set_shader_parameter("env_mult", maxf(0.5, em_val))
	mat.set_shader_parameter("bloom_intensity", 1.75 if is_small else 1.50)
	var directions := PackedVector3Array()
	var colors := PackedVector3Array()
	var ambient := Vector3.ZERO
	var lighting = preload("res://scripts/units/ra3_lighting.gd").source
	for row: Dictionary in lighting.lights:
		var ray: Array = row.LightPos
		directions.append(-Vector3(float(ray[0]), float(ray[2]), -float(ray[1])).normalized())
		colors.append(Vector3(float(row.Diffuse[0]), float(row.Diffuse[1]), float(row.Diffuse[2])))
		ambient += Vector3(float(row.Ambient[0]), float(row.Ambient[1]), float(row.Ambient[2]))
	mat.set_shader_parameter("light_directions", directions)
	mat.set_shader_parameter("light_colors", colors)
	mat.set_shader_parameter("ambient_light", ambient)
	mat.set_shader_parameter("world_to_map", Basis(Vector3.UP, -Iso.eff_angle()))
	var pmat: Dictionary = part.get("material", {})
	mat.set_shader_parameter("has_normal_map", pmat.has("NormalMap"))
	mat.set_shader_parameter("has_surface_map", pmat.has("SpecMap"))
	for pair in [["DiffuseTexture", "diffuse_map"], ["NormalMap", "normal_map"], ["SpecMap", "surface_map"]]:
		if pmat.has(pair[0]):
			mat.set_shader_parameter(pair[1], Assets.load_mip_texture(folder + str(pmat[pair[0]])))
	mat.set_shader_parameter("house_color", house_col)
	var native := str(part.get("native_material", {}).get("shader", "")).to_lower()
	mat.set_shader_parameter("is_tread", native == "cnc4_object_tread_gdi.fx" or (native.is_empty() and "TREAD" in str(part.get("name", "")).to_upper()))
	if native == "cnc4_object_gdi_mirrorplating.fx":
		mat.set_shader_parameter("mirror_plating", true)
		mat.set_shader_parameter("mirror_noise", Assets.load_mip_texture("res://assets/cnc4/gdi/filtered_noise.png"))
	if pmat.has("DamagedTexture"):
		mat.set_shader_parameter("damage_map", Assets.load_mip_texture(folder + str(pmat.DamagedTexture)))
		mat.set_shader_parameter("has_damage_map", true)
