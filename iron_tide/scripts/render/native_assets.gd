extends RefCounted
## Model format and texture caches are independent of the unit's game.
const ADD_SHADER = preload("res://shaders/cnc4_fx_additive.gdshader")
static var _mip_textures: Dictionary = {}
static var _add_mat_cache: Dictionary = {}

static func vector(v: Array) -> Vector3:
	return Vector3(v[0], v[1], v[2])

static func quaternion(v: Array) -> Quaternion:
	return Quaternion(v[0], v[1], v[2], v[3]).normalized()

static func ctex_has_mipmaps(tex: Texture2D) -> bool:
	if tex == null:
		return false
	if tex is CompressedTexture2D:
		var lp: String = (tex as CompressedTexture2D).load_path
		if not lp.is_empty():
			var fa := FileAccess.open(lp, FileAccess.READ)
			if fa != null and fa.get_length() >= 20:
				var magic := fa.get_buffer(4)
				if magic.size() == 4 and magic[0] == 71 and magic[1] == 83 and magic[2] == 84 and magic[3] == 50:
					fa.seek(16)
					var df := fa.get_32()
					return (df & 0x00800000) != 0
	return tex.has_method("has_mipmaps") and tex.has_mipmaps()

static func load_mip_texture(path: String) -> Texture2D:
	if _mip_textures.has(path):
		return _mip_textures[path]
	var resolved := AssetIO.resolve_texture_path(path)
	var tex: Texture2D = load(resolved)
	if tex != null:
		if not ctex_has_mipmaps(tex):
			var img := tex.get_image()
			if img != null and not img.is_empty():
				if img.is_compressed():
					img.decompress()
				if not img.has_mipmaps():
					img.generate_mipmaps()
				tex = ImageTexture.create_from_image(img)
		# Keep the source path for skin matching even when mipmaps are rebuilt.
		tex.set_meta("native_source_path", path)
	_mip_textures[path] = tex
	return tex

static func additive(tint: Color, boost := 1.25) -> ShaderMaterial:
	var key := "%s:%.2f" % [tint.to_html(true), boost]
	if _add_mat_cache.has(key):
		return _add_mat_cache[key]
	var m := ShaderMaterial.new()
	m.shader = ADD_SHADER
	m.set_shader_parameter("tint", tint)
	m.set_shader_parameter("boost", boost)
	_add_mat_cache[key] = m
	return m

static func is_ra3(data: Dictionary) -> bool:
	return data.has("ra3_source") or data.has("soviet_ra3") or data.has("ra3_angle")

static func is_gdi(data: Dictionary) -> bool:
	return data.has("cnc4_model") and not is_ra3(data)

static func mesh_pack(key: String) -> Dictionary:
	return {"skin": AssetIO.load_json(key + "skin.json", {}),
		"clips": AssetIO.load_json(key + "animations.json", {}), "meshes": []}
