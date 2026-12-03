extends RefCounted
## Retail SHP bridge edges over the original TMP underlay. Rebuild on damage only.
const Maps = preload("res://scripts/world/native_maps.gd")
const BridgeSections = preload("res://scripts/world/bridge_sections.gd")
const ROOT := "res://assets/maps/yr/"
var patches: Array = []
var map_id := ""
var ground: Image
var frames: Dictionary = {}
var _prefix_key_cache: Dictionary = {}
var _span_bounds: Dictionary = {}
var _span_tiles: Dictionary = {}
var _span_watch_cells: Dictionary = {}
var _span_patch_cache: Dictionary = {}

func prepare(id: String) -> void:
	if map_id == id: return
	map_id = id
	frames.clear()
	_prefix_key_cache.clear()
	_span_bounds.clear()
	_span_tiles.clear()
	_span_watch_cells.clear()
	_span_patch_cache.clear()
	var metadata: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(ROOT + id + "_bridges.json"))
	ground = (load(ROOT + id + "_bridge_ground.png") as Texture2D).get_image()
	var atlas := (load(ROOT + id + "_bridge_atlas.png") as Texture2D).get_image()
	if ground.is_compressed(): ground.decompress()
	if atlas.is_compressed(): atlas.decompress()
	ground.convert(Image.FORMAT_RGBA8)
	atlas.convert(Image.FORMAT_RGBA8)
	var max_w := 0
	var max_h := 0
	for key: String in metadata.frames:
		var rect: Array = metadata.frames[key]
		var img := atlas.get_region(Rect2i(rect[0], rect[1], rect[2], rect[3]))
		frames[key] = img
		max_w = maxi(max_w, img.get_width())
		max_h = maxi(max_h, img.get_height())
		var colon := key.find(":")
		if colon > 0:
			var prefix := key.substr(0, colon)
			if not _prefix_key_cache.has(prefix):
				_prefix_key_cache[prefix] = key
	if Maps.has(id):
		var row := Maps.data(id)
		var scale := 24.0 / Maps.CELL
		var gsize := ground.get_size()
		var max_sz := Vector2i(max_w, max_h)
		for span: Rect2 in row.bridge_decks:
			var bounds := Rect2i((span.position * scale).floor() - Vector2.ONE * 96, (span.size * scale).ceil() + Vector2.ONE * 192)
			bounds = bounds.intersection(Rect2i(Vector2i.ZERO, gsize))
			_span_bounds[span] = bounds
			var tiles: Array = []
			var watch_seen: Dictionary = {}
			var watch_list: Array[Vector2i] = []
			for tile: Array in row.bridges:
				var origin := Vector2i((float(tile[0]) - 3.5) * 24, (float(tile[1]) - 3.5) * 24)
				if not bounds.intersects(Rect2i(origin, max_sz)): continue
				tiles.append(tile)
				var cell := Vector2i(tile[0], tile[1])
				var name := intact_name(str(tile[2]))
				var horizontal := BridgeSections.native_horizontal(name, Rect2())
				var dir := Vector2i.RIGHT if horizontal else Vector2i.DOWN
				for wc: Vector2i in [cell, cell - dir, cell + dir]:
					if not watch_seen.has(wc):
						watch_seen[wc] = true
						watch_list.append(wc)
			_span_tiles[span] = tiles
			_span_watch_cells[span] = watch_list

static func intact_name(name: String) -> String:
	if not name.begins_with("LOBRDG"): return name
	var number := int(name.trim_prefix("LOBRDG"))
	if number in [8, 9, 27]: return "LOBRDG01"
	if number in [17, 18, 28]: return "LOBRDG10"
	if number in [20, 22, 24, 26]: return "LOBRDG%02d" % (number - 1)
	return name

static func damaged_name(name: String, before: bool, after: bool) -> String:
	var number := int(name.trim_prefix("LOBRDG"))
	# Bridge heads face opposite banks; their damaged mates are consecutive SHPs.
	if number == 19 and before or number == 21 and after or number == 23 and before or number == 25 and after:
		return "LOBRDG%02d" % (number + 1)
	if number >= 19 or before == after: return name
	var horizontal := number >= 10
	# Missing preceding piece leaves a leading edge; missing following leaves a trailing edge.
	return "LOBRDG%02d" % ((17 if before else 18) if horizontal else (8 if before else 9))

func overlay_key(tile: Array, broken_cells: Dictionary) -> String:
	var cell := Vector2i(tile[0], tile[1])
	var name := intact_name(str(tile[2]))
	var original := name + ":" + str(int(tile[3]))
	# OverlayData 0/2 are usually invisible footprint placeholders, not extra sprites.
	if broken_cells.has(cell) or not frames.has(original): return ""
	var horizontal := BridgeSections.native_horizontal(name, Rect2())
	var direction := Vector2i.RIGHT if horizontal else Vector2i.DOWN
	if name == "BRIDGE1" or name == "BRIDGE2" or name == "BRIDGEB1" or name == "BRIDGEB2":
		var before:bool=broken_cells.has(cell-direction)
		var after:bool=broken_cells.has(cell+direction)
		if before != after:
			return name + ":" + str(7 if before else 8)
		if int(tile[3]) in [7, 8, 16, 17]:
			return name + ":0"
		return original
	var replacement := damaged_name(name, broken_cells.has(cell - direction), broken_cells.has(cell + direction))
	if replacement == name: return original
	var cached_key = _prefix_key_cache.get(replacement)
	if cached_key != null: return cached_key
	push_error("Missing native bridge damage art: " + replacement)
	return original

static func _span_matches_baked(span: Rect2, broken: Array, prebroken_spans: Dictionary) -> bool:
	var baked: Array = prebroken_spans.get(span, [])
	var current_count := 0
	for section: Rect2 in broken:
		if not span.encloses(section): continue
		if not baked.has(section): return false
		current_count += 1
	return current_count == baked.size()

func rebuild(id: String, broken: Array, draw_low_only := false) -> void:
	patches.clear()
	if not Maps.has(id): return
	var row := Maps.data(id)
	var prebroken_spans: Dictionary = row.prebroken_bridge_spans
	if not draw_low_only and broken.is_empty() and prebroken_spans.is_empty(): return
	var dirty_spans: Array = []
	if draw_low_only:
		var low_decks: Dictionary = row.get("low_bridge_decks", {})
		for span: Rect2 in row.bridge_decks:
			if low_decks.has(span):
				dirty_spans.append(span)
	else:
		for span: Rect2 in row.bridge_decks:
			if not _span_matches_baked(span, broken, prebroken_spans):
				dirty_spans.append(span)
	if dirty_spans.is_empty(): return
	prepare(id)
	var broken_cells := {}
	var by_cell: Dictionary = row.bridge_section_by_cell
	for cell: Vector2i in by_cell:
		if broken.has(by_cell[cell]): broken_cells[cell] = true
	var scale := 24.0 / Maps.CELL
	for span: Rect2 in dirty_spans:
		var watch_list: Array = _span_watch_cells.get(span, [])
		var sig := PackedInt32Array()
		if draw_low_only:
			sig.append(-1)
		for wi in watch_list.size():
			if broken_cells.has(watch_list[wi]):
				sig.append(wi)
		var cached = _span_patch_cache.get(span)
		if cached != null and cached.sig == sig:
			patches.append(cached.patch)
			continue
		var bounds: Rect2i = _span_bounds.get(span, Rect2i((span.position * scale).floor() - Vector2.ONE * 96, (span.size * scale).ceil() + Vector2.ONE * 192).intersection(Rect2i(Vector2i.ZERO, ground.get_size())))
		var patch := ground.get_region(bounds)
		# Same order and projection as native_maps.py. Include nearby bridges if bounds overlap.
		var tiles: Array = _span_tiles.get(span, row.bridges)
		for tile: Array in tiles:
			if draw_low_only and not str(tile[2]).begins_with("LOBRDG"): continue
			var key := overlay_key(tile, broken_cells)
			if key.is_empty(): continue
			var origin := Vector2i((float(tile[0]) - 3.5) * 24, (float(tile[1]) - 3.5) * 24)
			var image: Image = frames[key]
			if not bounds.intersects(Rect2i(origin, image.get_size())): continue
			patch.blend_rect(image, Rect2i(Vector2i.ZERO, image.get_size()), origin - bounds.position)
		var entry := {"texture": ImageTexture.create_from_image(patch), "rect": Rect2(Vector2(bounds.position) / scale, Vector2(bounds.size) / scale)}
		_span_patch_cache[span] = {"sig": sig, "patch": entry}
		patches.append(entry)
