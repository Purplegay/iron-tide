extends Node
## Consume the inventory produced by tools/audit_native_dependencies.py.
func _ready() -> void:
	var report := OS.get_environment("IRON_NATIVE_REPORT")
	if report.is_empty() or not FileAccess.file_exists(report) or DisplayServer.get_name() == "headless":
		push_error("Run on the isolated GPU desktop with IRON_NATIVE_REPORT.")
		get_tree().quit(2)
		return
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(report))
	var paths := {}
	for file in data.assets.texture_files:
		paths[file] = true
	for row in data.assets.resolved:
		paths[row[3]] = true
	var errors := []
	# A scene may exit with code 0 even if a shared shader include failed.
	var shader_count := 0
	for file in DirAccess.get_files_at("res://shaders"):
		if not file.ends_with(".gdshader") or not (file.begins_with("ra3_") or file.begins_with("cnc4_") or file.begins_with("native_")):
			continue
		var shader := load("res://shaders/" + file) as Shader
		if shader == null:
			errors.append(file)
			continue
		var uniforms := shader.get_shader_uniform_list()
		if uniforms.is_empty() and shader.code.contains("uniform "):
			errors.append(file)
		shader_count += 1
	print("NATIVE_SHADERS checked=", shader_count)
	var checked := 0
	for path: String in paths:
		var res := "res://" + path.trim_prefix("iron_tide/")
		var texture = ResourceLoader.load(res)
		if texture is Texture2D:
			var image: Image = texture.get_image()
			if image == null or image.is_empty() or image.get_size() != Vector2i(texture.get_size()):
				errors.append(res)
		elif texture is Cubemap:
			for face in 6:
				var image: Image = texture.get_layer_data(face)
				if image == null or image.is_empty(): errors.append([res, face])
		else:
			errors.append(res)
		checked += 1
		if checked % 64 == 0: await get_tree().process_frame
	print("NATIVE_TEXTURES files=", checked, " errors=", errors)
	get_tree().quit(0 if shader_count > 0 and checked > 0 and errors.is_empty() else 1)
