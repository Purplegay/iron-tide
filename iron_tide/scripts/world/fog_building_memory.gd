extends RefCounted
## Player presentation only. Keys are the last observed world positions, not actor IDs.
## This deliberately survives the removal and replacement of an unobserved actor.

class Silhouette extends Node2D:
	var pose: Array = []
	var radius := 0.0
	var tint := Color.WHITE
	var _textures: Dictionary = {}

	func _draw() -> void:
		Iso.begin(self)
		if pose.is_empty():
			var base := Vector2(0, radius * 0.35)
			Iso.box(self, base, radius * 1.5, radius * 1.5, radius * 0.85, tint.darkened(0.35), tint.lightened(0.2))
		for layer: Array in pose:
			var path: String = layer[0]
			if not _textures.has(path):
				_textures[path] = load(path) as Texture2D if ResourceLoader.exists(path, "Texture2D") else null
			var texture: Texture2D = _textures.get(path)
			if texture != null: draw_texture_rect_region(texture, layer[1], layer[2], layer[3])

var records: Dictionary = {}
var shown: Dictionary = {}
var _nodes: Dictionary = {}
var _hit_images: Dictionary = {}
var _view := Vector2.INF
var _observe_meta: Dictionary = {}
var _empty_bytes := PackedByteArray()

static func engineer_cursor_for(building: Building) -> String:
	if building.under_construction or building.special.get("expedition_protected", false): return ""
	var civilian := preload("res://scripts/units/civilian_orders.gd")
	if building.building_id == "CABHUT" and building.special.has("bridge_span") and not building.special.get("bridge_repaired", false):
		return "repair"
	if civilian.civilian_garrison(building) and building.side == "neutral":
		return "repair" if building.hp < building.max_hp else ""
	if not BattleRequest.friendly(building.side, "ally") and AlliedAbilities.building_capturable(building):
		return "enter"
	return ""

func observe(building: Building) -> void:
	var point := building.global_position
	var pose: Array = building.fog_pose()
	var bid: int = building._cached_instance_id if building._cached_instance_id != 0 else building.get_instance_id()
	var mat := building.material
	var bside: String = building.side
	var bcol: Color = building._col
	var brad: float = building.radius
	var bdepth: int = building.z_index
	var ecursor := engineer_cursor_for(building)
	var meta = _observe_meta.get(point)
	if meta != null and records.has(point) and meta[0] == bid and is_same(meta[1], mat) \
		and meta[2] == bside and meta[3] == bcol and meta[4] == brad and meta[5] == bdepth and meta[11] == ecursor:
		if is_same(meta[10], pose):
			return
		meta[10] = pose
		records[point] = {"pose": pose, "radius": brad, "color": bcol,
			"radar": meta[9], "paint": meta[6], "skin": meta[7], "hollywood": meta[8], "depth": bdepth,
			"engineer_cursor": ecursor, "footprint": meta[12]}
		return
	var paint := 0
	var skin := 0
	var hollywood := false
	var shader := mat as ShaderMaterial
	if shader != null:
		paint = int(shader.get_shader_parameter("paint_mode"))
		skin = int(shader.get_shader_parameter("unit_skin"))
		hollywood = bool(shader.get_shader_parameter("hollywood_paint"))
	var radar := Color(0.65, 0.65, 0.6) if bside == "neutral" else Color(1.0, 0.45, 0.4)
	if (not BattleRequest.skirmish and BattleRequest.mission_id == "yr_time_shift") or HouseColor.allied_first() or HouseColor.head_games() or HouseColor.allied_finale() or HouseColor.deja_vu() or HouseColor.hollywood_enemy(bside):
		radar = bcol
	var footprint: PackedVector2Array = building.footprint_poly()
	records[point] = {"pose": pose, "radius": brad, "color": bcol,
		"radar": radar, "paint": paint, "skin": skin, "hollywood": hollywood, "depth": bdepth,
		"engineer_cursor": ecursor, "footprint": footprint}
	_observe_meta[point] = [bid, mat, bside, bcol, brad, bdepth, paint, skin, hollywood, radar, pose, ecursor, footprint]

func forget(point: Vector2) -> void:
	records.erase(point)
	_observe_meta.erase(point)
	_hide(point)

func _hide(point: Vector2) -> void:
	shown.erase(point)
	if _nodes.has(point):
		_nodes[point].hide()
		_nodes[point].queue_free()
		_nodes.erase(point)

func restore(data: Dictionary) -> void:
	for point: Vector2 in _nodes.keys(): _hide(point)
	_observe_meta.clear()
	records = data.duplicate(true)

func publish(fog, observed: Dictionary) -> void:
	var vis_cells: PackedByteArray = fog.visible_cells.get("ally", _empty_bytes)
	var exp_cells: PackedByteArray = fog.explored_cells.get("ally", _empty_bytes)
	var has_vis := not vis_cells.is_empty()
	var has_exp := not exp_cells.is_empty()
	var w: int = fog.width
	var map_sz: float = fog.battle.map_size
	var inv_cell: float = 1.0 / fog.CELL
	var to_forget: Array[Vector2] = []
	for point: Vector2 in records:
		if observed.has(point):
			_hide(point)
			continue
		var in_b := point.x >= 0.0 and point.y >= 0.0 and point.x < map_sz and point.y < map_sz
		var idx := int(point.y * inv_cell) * w + int(point.x * inv_cell) if in_b else -1
		if has_vis and idx >= 0 and vis_cells[idx] != 0:
			to_forget.append(point)
		elif has_exp and idx >= 0 and exp_cells[idx] != 0:
			if not _nodes.has(point): _show(fog, point, records[point])
		else:
			to_forget.append(point)
	for point in to_forget:
		forget(point)
	sync_view()

func _show(fog, point: Vector2, row: Dictionary) -> void:
	var node := Silhouette.new()
	node.pose = row.pose
	node.radius = row.radius
	node.tint = row.color
	node.material = HouseColor.material_for(row.color, row.paint, row.skin, row.hollywood)
	node.z_as_relative = false
	node.z_index = row.depth
	fog.add_child(node)
	node.global_position = point
	_nodes[point] = node
	shown[point] = row

func sync_view() -> void:
	var view := Vector2(Iso.eff_angle(), Iso.K)
	if _view == view: return
	_view = view
	for node in _nodes.values(): node.queue_redraw()

## Pick a fog-remembered structure purely from the player's last observed memory.
func pick_engineer_site(world_p: Vector2) -> Dictionary:
	var best_point := Vector2.INF
	var best_row: Dictionary = {}
	var best_d := INF
	for point: Vector2 in shown:
		var row: Dictionary = shown[point]
		var cursor: String = str(row.get("engineer_cursor", ""))
		if cursor.is_empty(): continue
		if not _row_hits(world_p, point, row): continue
		var d := world_p.distance_squared_to(point)
		if d < best_d:
			best_d = d
			best_point = point
			best_row = row
	if best_row.is_empty(): return {}
	return {"point": best_point, "cursor": str(best_row.engineer_cursor), "radius": float(best_row.radius),
		"footprint": best_row.get("footprint", PackedVector2Array())}

func _row_hits(world_p: Vector2, point: Vector2, row: Dictionary) -> bool:
	var fp: PackedVector2Array = row.get("footprint", PackedVector2Array())
	if fp.size() >= 3 and Geometry2D.is_point_in_polygon(world_p - point, fp):
		return true
	var pose: Array = row.get("pose", [])
	if pose.is_empty():
		return world_p.distance_to(point) <= float(row.get("radius", 0.0)) + 10.0
	var local := Iso.dir(world_p - point)
	for layer: Array in pose:
		var dest: Rect2 = layer[1]
		if not dest.has_point(local) or dest.size.x <= 0.0 or dest.size.y <= 0.0: continue
		var src: Rect2 = layer[2]
		var path: String = layer[0]
		var img: Image = _hit_image(path)
		if img == null: return true
		var px := src.position + Vector2((local.x - dest.position.x) / dest.size.x * src.size.x,
			(local.y - dest.position.y) / dest.size.y * src.size.y)
		var ix := clampi(int(px.x), 0, img.get_width() - 1)
		var iy := clampi(int(px.y), 0, img.get_height() - 1)
		if img.get_pixel(ix, iy).a * 255.0 >= 20.0:
			return true
	return false

func _hit_image(path: String) -> Image:
	if _hit_images.has(path): return _hit_images[path]
	var tex: Texture2D = load(path) as Texture2D if ResourceLoader.exists(path, "Texture2D") else null
	var img: Image = tex.get_image() if tex != null else null
	_hit_images[path] = img
	return img

## Saves contain only numeric values, colors and allowlisted texture paths.
static func valid(data) -> bool:
	if not data is Dictionary or data.size() > 20000: return false
	for point in data:
		var row = data[point]
		if not point is Vector2 or not point.is_finite() or not row is Dictionary: return false
		if not row.get("radius") is float or not is_finite(row.radius) or row.radius <= 0.0 or row.radius > 2000.0: return false
		if not valid_color(row.get("color")) or not valid_color(row.get("radar")) or not row.get("hollywood") is bool: return false
		if not row.get("depth") is int or row.depth < -4096 or row.depth > 4096: return false
		if not row.get("paint") is int or row.paint < 0 or row.paint >= HouseColor.PaintMode.size(): return false
		if not row.get("skin") is int or row.skin < 0 or row.skin > 32: return false
		if not row.get("pose") is Array or row.pose.size() > 64: return false
		for layer in row.pose:
			if not layer is Array or layer.size() != 4 or not layer[0] is String: return false
			var path: String = layer[0]
			if (not path.begins_with("res://assets/ra2/") and not path.begins_with("res://assets/maps/") and not path.begins_with("res://assets/ra3/")) or ".." in path or "\\" in path or not path.ends_with(".png"): return false
			if not layer[1] is Rect2 or not layer[1].is_finite() or not layer[2] is Rect2 or not layer[2].is_finite() or not valid_color(layer[3]): return false
		if row.has("engineer_cursor") and (not row.engineer_cursor is String or row.engineer_cursor not in ["", "enter", "repair"]): return false
		if row.has("footprint"):
			if not row.footprint is PackedVector2Array or row.footprint.size() > 32: return false
			for vertex in row.footprint:
				if not vertex.is_finite(): return false
	return true

static func valid_color(color) -> bool:
	return color is Color and Vector4(color.r, color.g, color.b, color.a).is_finite()
