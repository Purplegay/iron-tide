class_name AssetIO
extends RefCounted
## Unified compact asset loader supporting:
## 1. Gzip-compressed JSON sidecar (`*.json.bin`, magic "ITGZ" + uint32 raw_len + gzip payload),
##    which passes Godot export `include_filter="*.bin"` automatically.
## 2. Transparent `.png` -> `.webp` and `_shared/textures/` texture fallback.
## 3. Transparent `.wav` -> `.ogg` audio fallback.

const MAGIC := "ITGZ"

static func has_json(res_path: String) -> bool:
	return FileAccess.file_exists(res_path) or FileAccess.file_exists(res_path + ".bin")

static func load_json(res_path: String, fallback: Variant = {}):
	var bin_path := res_path + ".bin"
	if FileAccess.file_exists(bin_path):
		var raw := FileAccess.get_file_as_bytes(bin_path)
		if raw.size() > 8 and raw.slice(0, 4).get_string_from_ascii() == MAGIC:
			var out_len := raw.decode_u32(4)
			var payload := raw.slice(8)
			var decompressed := payload.decompress(out_len, FileAccess.COMPRESSION_GZIP)
			if decompressed.size() == out_len:
				var parsed = JSON.parse_string(decompressed.get_string_from_utf8())
				if parsed != null:
					return parsed
	if FileAccess.file_exists(res_path):
		var parsed = JSON.parse_string(FileAccess.get_file_as_string(res_path))
		if parsed != null:
			return parsed
	return fallback

static func _path_exists(p: String) -> bool:
	return ResourceLoader.exists(p) or FileAccess.file_exists(p)

static func resolve_texture_path(res_path: String, shared_dirs: PackedStringArray = PackedStringArray()) -> String:
	if res_path.is_empty():
		return res_path
	if _path_exists(res_path):
		return res_path
	var lower := res_path.to_lower()
	if lower.ends_with(".png"):
		var wp := res_path.substr(0, res_path.length() - 4) + ".webp"
		if _path_exists(wp):
			return wp
	var fname := res_path.get_file()
	if not fname.is_empty():
		var fname_webp := (fname.substr(0, fname.length() - 4) + ".webp") if fname.to_lower().ends_with(".png") else ""
		for sdir in shared_dirs:
			var c1 := sdir + fname
			if _path_exists(c1):
				return c1
			if not fname_webp.is_empty():
				var c2 := sdir + fname_webp
				if _path_exists(c2):
					return c2
	return res_path

static func resolve_audio_path(res_path: String) -> String:
	if res_path.is_empty():
		return res_path
	if _path_exists(res_path):
		return res_path
	if res_path.to_lower().ends_with(".wav"):
		var ogg := res_path.substr(0, res_path.length() - 4) + ".ogg"
		if _path_exists(ogg):
			return ogg
	return res_path
