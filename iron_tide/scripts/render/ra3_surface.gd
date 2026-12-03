extends RefCounted

const Assets = preload("res://scripts/render/native_assets.gd")

static func setup_ra3_surface(mat:ShaderMaterial,part:Dictionary,folder:String,house_col:Color) -> void:
	var fx:=str(part.native_material.shader).to_lower()
	var constants:Dictionary=part.native_material.get("constants",{})
	var maps:Dictionary=part.material
	var infantry:=fx=="infantry.fx"
	Ra3UnitModel.setup_object_surface(mat,not infantry and (bool(constants.get("AlphaTestEnable",false)) or "SCAFFOLD" in str(part.get("layer",""))))
	mat.set_shader_parameter("infantry",infantry)
	mat.set_shader_parameter("recolor_enabled",not "generic" in fx)
	mat.set_shader_parameter("has_normal_map",maps.has("NormalMap"))
	mat.set_shader_parameter("has_surface_map",maps.has("SpecMap"))
	mat.set_shader_parameter("building_surface",maps.has("DamagedTexture"))
	var is_building := fx.begins_with("buildings")
	mat.set_shader_parameter("architecture", is_building)
	mat.set_shader_parameter("cull_building_interior", is_building)
	mat.set_shader_parameter("damage_fill",fx=="buildingsgenericdamagefill.fx")
	mat.set_shader_parameter("house_color",house_col)
	mat.set_shader_parameter("is_tread","TREAD" in str(part.name))
	var env=constants.get("EnvMult",[1.0])
	mat.set_shader_parameter("env_mult",float(env[0]) if env is Array and not env.is_empty() else 1.0)
	for pair in [["DiffuseTexture","diffuse_map"],["NormalMap","normal_map"],["SpecMap","surface_map"],["DamagedTexture","damaged_map"]]:
		if maps.has(pair[0]):mat.set_shader_parameter(pair[1],Assets.load_mip_texture(folder+str(maps[pair[0]])))
