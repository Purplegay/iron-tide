extends RefCounted
const EMPTY_STATE:Dictionary={}
## Offline palette-preserving 2x frames. Logical geometry stays in native pixels.
const ROOT := "res://assets/ra2/detail/"
const CACHE_BYTES := 256 * 1024 * 1024
const Outline = preload("res://scripts/ui/unit_selection_outline.gd")
const SignatureFx = preload("res://scripts/core/yr_signature_fx.gd")
const TemporalVisual = preload("res://scripts/units/temporal_visual.gd")
const META_TEX := &"shp_detail_textures"
const META_PREV := &"shp_detail_previous"
const META_FRACTURE := &"time_fracture"
static var _textures: Dictionary = {}
static var _bytes := 0

class FrameInfo:
	var page: int = -1
	var page_file: String = ""
	var crop_pos: Vector2 = Vector2.ZERO
	var crop_size: Vector2 = Vector2.ZERO
	var uv_rect: Rect2 = Rect2()

static func manifest(id: String, native_size: Vector2) -> Dictionary:
	var path := ROOT + id + ".json"
	if not FileAccess.file_exists(path): return {}
	var data = JSON.parse_string(FileAccess.get_file_as_string(path))
	if not data is Dictionary or data.get("method", "") != "palette-edge-2x":
		push_error("Invalid SHP detail manifest: " + id)
		return {}
	var size: Array = data.get("source_size", [])
	if size.size() != 2 or Vector2(size[0], size[1]) != native_size:
		push_error("Stale SHP detail size: " + id)
		return {}
	var lookup := {}
	var lookup_rect := {}
	var lookup_info := {}
	for entry in data.frames:
		var source: Array = entry.source
		var src_rect := Rect2(source[0], source[1], source[2], source[3])
		lookup[Vector4i(source[0], source[1], source[2], source[3])] = entry
		lookup_rect[src_rect] = entry
		# Decode the immutable atlas geometry once; each fog pose still supplies its live destination.
		var page := int(entry.page)
		var fi := FrameInfo.new()
		fi.page = page
		if page >= 0:
			var uv: Array = entry.rect
			var crop: Array = entry.crop
			var uv_rect := Rect2(uv[0], uv[1], uv[2], uv[3])
			var page_file: String = str(data.pages[page].file)
			var c_pos := Vector2(crop[0], crop[1])
			var c_sz := Vector2(crop[2], crop[3])
			entry.page_file = page_file
			entry.fog_region = [ROOT + page_file, Rect2(crop[0], crop[1], crop[2], crop[3]), uv_rect]
			entry.crop_pos = c_pos
			entry.crop_size = c_sz
			entry.uv_rect = uv_rect
			fi.page_file = page_file
			fi.crop_pos = c_pos
			fi.crop_size = c_sz
			fi.uv_rect = uv_rect
		lookup_info[src_rect] = fi
	data["lookup"] = lookup
	data["lookup_rect"] = lookup_rect
	data["lookup_info"] = lookup_info
	return data

static func clear_cache() -> void:
	_textures.clear()
	_bytes = 0

static func page_texture(page: Dictionary, loaded: Texture2D = null) -> Texture2D:
	var path: String = ROOT + str(page.file)
	if _textures.has(path): return _textures[path]
	if not ResourceLoader.exists(path):
		push_error("Missing SHP detail page: " + path)
		return null
	var texture := loaded if loaded != null else load(path) as Texture2D
	if texture == null or texture.get_size() != Vector2(page.width, page.height):
		push_error("Invalid SHP detail page size: " + path)
		return null
	var bytes := texture.get_width() * texture.get_height() * 4
	while not _textures.is_empty() and _bytes + bytes > CACHE_BYTES:
		var key = _textures.keys()[0]
		var old: Texture2D = _textures[key]
		_bytes -= old.get_width() * old.get_height() * 4
		_textures.erase(key)
	_textures[path] = texture
	_bytes += bytes
	return texture

static func draw(canvas: CanvasItem, art: Dictionary, target: Rect2, source: Rect2, tint: Color, waterline := INF, known_detail = null, hide_submerged := false) -> bool:
	var detail_raw = known_detail if known_detail != null else art.get("detail")
	if detail_raw == null: return false
	var detail: Dictionary = detail_raw
	if detail.is_empty(): return false
	var info_map = detail.get("lookup_info")
	var page_idx: int
	var page_file: String
	var destination: Rect2
	var uv_rect: Rect2
	if info_map != null:
		var fi_raw = (info_map as Dictionary).get(source)
		if fi_raw == null: return false
		var fi: FrameInfo = fi_raw
		page_idx = fi.page
		if page_idx < 0: return true
		page_file = fi.page_file
		if target.size == source.size:
			destination = Rect2(target.position + fi.crop_pos, fi.crop_size)
		else:
			var ratio := target.size / source.size
			destination = Rect2(target.position + fi.crop_pos * ratio, fi.crop_size * ratio)
		uv_rect = fi.uv_rect
	else:
		var rmap = detail.get("lookup_rect")
		var entry_raw = (rmap as Dictionary).get(source) if rmap != null else detail.lookup.get(Vector4i(source.position.x, source.position.y, source.size.x, source.size.y))
		if entry_raw == null: return false
		var entry: Dictionary = entry_raw
		page_idx = int(entry["page"])
		if page_idx < 0: return true
		var pf_raw = entry.get("page_file")
		page_file = str(pf_raw) if pf_raw != null else str(detail.pages[page_idx].file)
		var ratio := target.size / source.size
		var uv_cached = entry.get("uv_rect")
		if uv_cached != null:
			destination = Rect2(target.position + (entry["crop_pos"] as Vector2) * ratio, (entry["crop_size"] as Vector2) * ratio)
			uv_rect = uv_cached
		else:
			var crop: Array = entry["crop"]
			var uv: Array = entry["rect"]
			destination = Rect2(target.position + Vector2(crop[0], crop[1]) * ratio, Vector2(crop[2], crop[3]) * ratio)
			uv_rect = Rect2(uv[0], uv[1], uv[2], uv[3])
	var texture: Texture2D = null
	if canvas is Unit:
		var u: Unit = canvas
		var refs: Dictionary = u._shp_detail_refs
		texture = refs.get(page_file)
		if texture == null:
			texture = u._shp_detail_prev.get(page_file)
			if texture == null:
				texture = page_texture(detail.pages[page_idx])
			if texture == null: return false
			var was_empty := refs.is_empty()
			refs[page_file] = texture
			if was_empty and not u.has_meta(META_TEX):
				u.set_meta(META_TEX, refs)
	elif canvas is Building:
		var b: Building = canvas
		var refs: Dictionary = b._shp_detail_refs
		texture = refs.get(page_file)
		if texture == null:
			texture = b._shp_detail_prev.get(page_file)
			if texture == null:
				texture = page_texture(detail.pages[page_idx])
			if texture == null: return false
			var was_empty := refs.is_empty()
			refs[page_file] = texture
			if was_empty and not b.has_meta(META_TEX):
				b.set_meta(META_TEX, refs)
	else:
		var refs_raw = canvas.get_meta(META_TEX, false)
		var refs: Dictionary
		if refs_raw is Dictionary:
			refs = refs_raw
			texture = refs.get(page_file)
		if texture == null:
			var had_refs := refs_raw is Dictionary
			if not had_refs:
				refs = {}
			var prev_raw = canvas.get_meta(META_PREV, false)
			if prev_raw is Dictionary:
				texture = (prev_raw as Dictionary).get(page_file)
			if texture == null:
				texture = page_texture(detail.pages[page_idx])
			if texture == null: return false
			refs[page_file] = texture
			if not had_refs:
				canvas.set_meta(META_TEX, refs)
	if TemporalVisual._active_ids.is_empty() and waterline >= destination.end.y:
		if is_same(Outline._active_actor, canvas) and tint.r + tint.g + tint.b > 0.01:
			Outline.capture_active(texture, destination, uv_rect, tint.a)
		canvas.draw_texture_rect_region(texture, destination, uv_rect, tint)
		return true
	draw_region(canvas, texture, destination, uv_rect, tint, waterline, hide_submerged)
	return true

static func draw_region(canvas:CanvasItem,texture:Texture2D,dest:Rect2,uv:Rect2,tint:Color,waterline:float,hide_submerged := false) -> void:
	if hide_submerged and waterline < dest.end.y:
		var fraction := clampf((waterline-dest.position.y)/dest.size.y,0.0,1.0)
		if fraction <= 0.0: return
		dest.size.y *= fraction
		uv.size.y *= fraction
		waterline = INF
	if not TemporalVisual._active_ids.is_empty() and canvas.has_meta(META_FRACTURE) and tint.r>0.1:
		SignatureFx.ghosts(canvas,texture,dest,uv,canvas.get_meta(META_FRACTURE))
	if is_same(Outline._active_actor, canvas) and tint.r+tint.g+tint.b>0.01:
		Outline.capture_active(texture,dest,uv,tint.a)
	if waterline>=dest.end.y:
		canvas.draw_texture_rect_region(texture,dest,uv,tint)
		return
	# Split the final atlas region, so native and 2x artwork use the same waterline.
	var dry:=clampf((waterline-dest.position.y)/dest.size.y,0.0,1.0)
	var dry_dest:=Vector2(dest.size.x,dest.size.y*dry)
	var dry_uv:=Vector2(uv.size.x,uv.size.y*dry)
	if dry>0:canvas.draw_texture_rect_region(texture,Rect2(dest.position,dry_dest),Rect2(uv.position,dry_uv),tint)
	var wet_dest:=Rect2(dest.position+Vector2.DOWN*dry_dest.y,Vector2(dest.size.x,dest.size.y-dry_dest.y))
	var wet_uv:=Rect2(uv.position+Vector2.DOWN*dry_uv.y,Vector2(uv.size.x,uv.size.y-dry_uv.y))
	canvas.draw_texture_rect_region(texture,wet_dest,wet_uv,tint*Color(0.62,0.86,0.95,0.61))
