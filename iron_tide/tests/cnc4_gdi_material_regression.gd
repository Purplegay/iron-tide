extends Node

const MAPS := {"DiffuseTexture":"diffuse_map", "SpecMap":"surface_map", "NormalMap":"normal_map", "DamagedTexture":"damage_map"}
var failures := 0

func check(ok: bool, label: String) -> void:
	if not ok:
		failures += 1
		push_error(label)

func _ready() -> void:
	var roster: Dictionary = AssetIO.load_json("res://data/cnc4_gdi.json")
	var objects: Array = roster.units + roster.buildings
	var counts := [0, 0, 0, 0, 0, 0]
	var extra := 0
	for obj: Dictionary in objects:
		var folder: String = obj.cnc4_model
		var skin: Dictionary = AssetIO.load_json(folder + "skin.json")
		check(not skin.get("meshes", []).is_empty(), obj.id)
		if not str(skin.get("damage_texture", "")).is_empty():
			counts[5] += 1
			check(Cnc4BuildingModel.load_mip_texture(folder + skin.damage_texture) != null, obj.id)
		for part: Dictionary in skin.meshes:
			var mat := ShaderMaterial.new()
			Cnc4BuildingModel.setup_cnc4_surface(mat, part, folder, Color.RED)
			var maps: Dictionary = part.material
			var native := str(part.native_material.shader).to_lower()
			counts[0] += 1
			check(part.uv2.size() * 3 == part.vertices.size() * 2, part.name)
			if maps.has("Texture_0"):
				counts[1] += 1
				check(mat.shader == preload("res://shaders/cnc4_mesh_fx.gdshader"), part.name)
				check(mat.get_shader_parameter("base_tex") is Texture2D and mat.get_shader_parameter("opacity") == 1.0, part.name)
				if int(part.native_material.constants.NumTextures) == 2:
					check(mat.get_shader_parameter("second_tex") is Texture2D, part.name)
				else:
					check(mat.get_shader_parameter("second_gain") == 0.0, part.name)
				continue
			check(mat.get_shader_parameter("house_color") == Color.RED, part.name)
			for key in MAPS:
				if maps.has(key):
					var param: String = MAPS[key]
					check(mat.get_shader_parameter(param) is Texture2D, part.name + key)
			if native == "cnc4_object_tread_gdi.fx":
				counts[2] += 1
				check(mat.get_shader_parameter("is_tread") == true, part.name)
			if native.contains("mirrorplating"):
				counts[3] += 1
				check(mat.get_shader_parameter("mirror_plating") == true and mat.get_shader_parameter("mirror_noise") is Texture2D, part.name)
			if maps.has("DamagedTexture"):
				counts[4] += 1
				check(mat.get_shader_parameter("has_damage_map") == true, part.name)
		var base_count: int = skin.meshes.size()
		var clips := {}
		var layers = preload("res://scripts/units/cnc4_visual_layers.gd")
		if obj.id == "C4GDI_KODIAK":
			layers.kodiak(folder, skin, clips)
			check(skin.meshes.size() == base_count + 6 and clips.size() == 12, obj.id)
		if obj.id in ["C4GDI_BUNKER", "C4GDI_TUNNEL", "C4GDI_SKYSTRIKE"]:
			layers.construction(folder, skin, clips)
			check(skin.meshes.size() == base_count + 1 and clips.has("BLDA"), obj.id)
		if obj.id == "C4GDI_ARCHANGEL":
			skin = AssetIO.load_json(folder + "dying.json")
			base_count = 0
		for i in range(base_count, skin.meshes.size()):
			extra += 1
			var part: Dictionary = skin.meshes[i]
			check(part.bones.max() < skin.bones.size(), part.name)
			var mat := ShaderMaterial.new()
			Cnc4BuildingModel.setup_cnc4_surface(mat, part, folder, Color.BLUE)
			for key in part.material:
				check(mat.get_shader_parameter(MAPS[key]) is Texture2D, part.name + key)
		for clip: Dictionary in clips.values():
			for channel: Dictionary in clip.channels:
				check(channel.bone < skin.bones.size(), obj.id)
	check(extra == 10, "extra meshes " + str(extra))
	print("additional meshes=", extra)
	check(objects.size() == 50 and counts == [134, 21, 7, 3, 33, 34], str(counts))
	print("objects=", objects.size(), " materials=", counts, " FAIL=", failures)
	get_tree().quit(int(failures > 0))
