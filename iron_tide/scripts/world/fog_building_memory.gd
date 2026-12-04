extends RefCounted
## Player presentation only. Keys are the last observed world positions, not actor IDs.
## This deliberately survives the removal and replacement of an unobserved actor.

class Silhouette extends Node2D:
	var pose: Array = []
	var model_3d: Dictionary = {}
	var radius := 0.0
	var tint := Color.WHITE
	var lift := 0.0
	var _textures: Dictionary = {}
	var _snap_3d: Dictionary = {}
	var _warmup_frames := 0

	func setup_3d() -> void:
		if model_3d.is_empty():
			set_process(false)
			return
		var kind := str(model_3d.get("kind", ""))
		if kind == "cnc4":
			_snap_3d = Cnc4BuildingModel.build_fog_snapshot(self, model_3d, tint, radius)
		elif kind == "ra3_map":
			_snap_3d = Ra3MapStructure3D.build_fog_snapshot(self, model_3d, tint)
		if not _snap_3d.is_empty():
			_warmup_frames = 2
			set_process(true)
			queue_redraw()
		else:
			set_process(false)

	func sync_3d_view() -> void:
		if _snap_3d.is_empty():
			return
		var kind := str(_snap_3d.get("kind", ""))
		if kind == "cnc4":
			Cnc4BuildingModel.sync_fog_snapshot_view(_snap_3d)
		elif kind == "ra3_map":
			Ra3MapStructure3D.sync_fog_snapshot_view(_snap_3d)
		_warmup_frames = maxi(_warmup_frames, 1)
		set_process(true)
		queue_redraw()

	func _process(_delta: float) -> void:
		if _warmup_frames <= 0 or _snap_3d.is_empty():
			set_process(false)
			return
		var vp: SubViewport = _snap_3d.get("viewport")
		if vp != null and is_instance_valid(vp):
			vp.render_target_update_mode = SubViewport.UPDATE_ONCE
		queue_redraw()
		_warmup_frames -= 1
		if _warmup_frames <= 0:
			set_process(false)

	func _draw() -> void:
		Iso.begin_lifted(self, lift)
		if not _snap_3d.is_empty():
			var kind := str(_snap_3d.get("kind", ""))
			var vp: SubViewport = _snap_3d.get("viewport")
			if kind == "cnc4":
				draw_colored_polygon(Iso.ell(Vector2(0, radius * 0.32), radius * 1.15, radius * 1.15), Color(0.0, 0.0, 0.0, 0.34))
				if not bool(_snap_3d.get("dropping", false)) and vp != null and is_instance_valid(vp):
					var col := Color(1, 1, 1, 0.86) if bool(_snap_3d.get("under_construction", false)) else Color.WHITE
					draw_texture_rect(vp.get_texture(), _snap_3d.draw_rect, false, col)
				return
			elif kind == "ra3_map":
				if vp != null and is_instance_valid(vp):
					draw_texture_rect(vp.get_texture(), _snap_3d.draw_rect, false)
					return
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

const _CIVILIAN_ORDERS := preload("res://scripts/units/civilian_orders.gd")

static func engineer_cursor_for(building: Building) -> String:
	if building.under_construction or (not building.special.is_empty() and building.special.get("expedition_protected", false)): return ""
	if building.building_id == "CABHUT" and building.special.has("bridge_span") and not building.special.get("bridge_repaired", false):
		return "repair"
	if building._is_neutral and _CIVILIAN_ORDERS.civilian_garrison(building):
		return "repair" if building.hp < building.max_hp else ""
	if not BattleRequest.friendly(building.side, "ally") and AlliedAbilities.building_capturable(building):
		return "enter"
	return ""

func observe(building: Building) -> void:
	var point := building.global_position
	var pose: Array = building.fog_pose()
	var model_3d: Dictionary = building.fog_model_3d()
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
		if is_same(meta[10], pose) and (is_same(meta[13], model_3d) or meta[13] == model_3d):
			return
		meta[10] = pose
		meta[13] = model_3d
		var updated := {"pose": pose, "radius": brad, "color": bcol,
			"radar": meta[9], "paint": meta[6], "skin": meta[7], "hollywood": meta[8], "depth": bdepth,
			"engineer_cursor": ecursor, "footprint": meta[12]}
		if not model_3d.is_empty():
			updated["model_3d"] = model_3d
		records[point] = updated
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
	var entry := {"pose": pose, "radius": brad, "color": bcol,
		"radar": radar, "paint": paint, "skin": skin, "hollywood": hollywood, "depth": bdepth,
		"engineer_cursor": ecursor, "footprint": footprint}
	if not model_3d.is_empty():
		entry["model_3d"] = model_3d
	records[point] = entry
	_observe_meta[point] = [bid, mat, bside, bcol, brad, bdepth, paint, skin, hollywood, radar, pose, ecursor, footprint, model_3d]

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
	node.model_3d = row.get("model_3d", {})
	node.radius = row.radius
	node.tint = row.color
	node.lift = float(node.model_3d.get("lift", 0.0)) if not node.model_3d.is_empty() else 0.0
	if node.model_3d.is_empty():
		node.material = HouseColor.material_for(row.color, row.paint, row.skin, row.hollywood)
	else:
		node.material = null
	node.z_as_relative = false
	node.z_index = row.depth
	fog.add_child(node)
	node.global_position = point
	node.setup_3d()
	_nodes[point] = node
	shown[point] = row

func sync_view() -> void:
	var view := Vector2(Iso.eff_angle(), Iso.K)
	if _view == view: return
	_view = view
	for node in _nodes.values():
		node.sync_3d_view()
		node.queue_redraw()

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
		if row.has("model_3d") and not valid_model_3d(row.model_3d): return false
	return true

static func valid_model_3d(m) -> bool:
	if not m is Dictionary or m.size() > 24: return false
	var kind = m.get("kind")
	if not kind is String: return false
	if kind == "cnc4":
		var folder = m.get("folder")
		if not folder is String or ".." in (folder as String) or "\\" in (folder as String):
			return false
		if not m.get("building_id") is String: return false
		if not (folder as String).begins_with("res://assets/cnc4/"):
			var bd:=GameData.get_building(m.building_id)
			if not bd.has("ra3_angle") or folder!=bd.get("cnc4_model") or not m.get("t1_water",false) is bool: return false
		for num_key in ["world_angle", "turret_angle", "build_progress", "frame_size", "scale", "lift"]:
			var v = m.get(num_key)
			if not (v is float or v is int) or not is_finite(float(v)): return false
		var tier = m.get("tech_tier")
		if not tier is int or tier < 1 or tier > 3: return false
		for bool_key in ["has_aimed", "damaged", "under_construction", "dropping"]:
			if not m.get(bool_key) is bool: return false
		return true
	if kind == "ra3_map":
		for id_key in ["map_id", "struct_id"]:
			var s = m.get(id_key)
			if not s is String or (s as String).is_empty() or "/" in (s as String) or "\\" in (s as String) or ".." in (s as String):
				return false
		if not m.get("neutral") is bool: return false
		for num_key in ["damaged", "lift"]:
			var v = m.get(num_key)
			if not (v is float or v is int) or not is_finite(float(v)): return false
		return true
	return false

static func valid_color(color) -> bool:
	return color is Color and Vector4(color.r, color.g, color.b, color.a).is_finite()
