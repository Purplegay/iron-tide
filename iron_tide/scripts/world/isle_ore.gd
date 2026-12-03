extends RefCounted
## 固定矿场和露天矿格只使用 ResourceNode 的存量，不额外发钱。
const CELL := 55.0
# MapsMultiplayer.big / map_mp_2_rao1，陆地 OreNode 的 SAGE X、Y、角度。
# 以原烘焙格为键，保留资源与矿场索引。OreNode.xml 的精炼厂提示沿局部 +X 偏移 180。
const SITES := {
	Vector2i(64, 91): Vector3(3392.694092, 934.799072, 45),
	Vector2i(70, 42): Vector3(1865.343506, 2886.414063, -135),
	Vector2i(85, 92): Vector3(4156.369141, 1634.834961, 135),
	Vector2i(85, 70): Vector3(3413.907227, 2419.723389, -45),
	Vector2i(49, 64): Vector3(1886.556885, 1359.063232, 135),
	Vector2i(48, 42): Vector3(1101.668457, 2101.525391, -45),
}
# 横向、后向，单位为逻辑格。
const PATCH := [Vector2i(-1, 2), Vector2i(0, 2), Vector2i(1, 2),
	Vector2i(-2, 3), Vector2i(-1, 3), Vector2i(0, 3), Vector2i(1, 3),
	Vector2i(0, 4), Vector2i(1, 4)]
# 北高地沿小屋外缘收窄，避开崖下和坡道。
const NORTH := [Vector2i(1, 2), Vector2i(0, 2), Vector2i(-1, 2),
	Vector2i(1, 3), Vector2i(0, 3), Vector2i(-1, 3),
	Vector2i(-1, 4), Vector2i(-2, 4), Vector2i(-3, 4)]

static func site_position(key: Vector2i) -> Vector2:
	var site: Vector3 = SITES[key]
	var local := Vector2(site.x - 2650.0, 1900.0 - site.y)
	return (Vector2(67, 67) + local.rotated(PI / 4.0) / 50.0) * CELL

static func rear_cell(key: Vector2i, index: int) -> Vector2i:
	var site: Vector3 = SITES[key]
	var front := Vector2i(Vector2.from_angle(deg_to_rad(45.0 - site.z)).round())
	var offset: Vector2i = NORTH[index] if key == Vector2i(70, 42) else PATCH[index]
	return key - front * offset.y + Vector2i(-front.y, front.x) * offset.x

static func site_info(settings: Dictionary, key: Vector2i) -> Dictionary:
	var sites: Dictionary = settings.get("ra3_ore_sites", {})
	if not sites.is_empty():
		var arr = sites.get("%d,%d" % [key.x, key.y], [])
		if arr is Array and arr.size() >= 3:
			return {"pos": Vector2(float(arr[0]), float(arr[1])), "yaw_deg": float(arr[2])}
	if SITES.has(key):
		return {"pos": site_position(key), "yaw_deg": float(SITES[key].z)}
	return {}

static func layout(row: Dictionary, settings: Dictionary) -> void:
	if settings.has("ra3_ore_sites") and not (settings.ra3_ore_sites as Dictionary).is_empty():
		_layout_ra3(row, settings)
		return
	var fields := []
	var moves := []
	var occupied := {}
	for drill in settings.drills:
		var origin := Vector2i(drill[0], drill[1])
		if not SITES.has(origin): return
		var field := []
		for r in row.resources:
			var delta := (Vector2i(r[0], r[1]) - origin).abs()
			if maxi(delta.x, delta.y) > 1: continue
			if field.size() >= PATCH.size(): return
			var cell := rear_cell(origin, field.size())
			if not row.ore_ground.has(cell) or occupied.has(cell): return
			occupied[cell] = true
			moves.append([r, cell])
			field.append(cell)
		if field.size() != PATCH.size(): return
		fields.append(field)
	for pair in moves:
		pair[0][0] = pair[1].x
		pair[0][1] = pair[1].y
	settings.rear_fields = fields
	# 旧版按格网纵轴摆放。读档保留矿格原坐标、认领关系和存量。
	var previous := []
	for drill in settings.drills:
		var key := Vector2i(drill[0], drill[1])
		var sign_y := -1 if key in [Vector2i(64, 91), Vector2i(85, 70), Vector2i(48, 42)] else 1
		var field := []
		for offset: Vector2i in PATCH:
			var cell := key + offset * sign_y
			if key == Vector2i(70, 42): cell.x -= 1
			field.append(cell)
		previous.append(field)
	settings.previous_rear_fields = previous

static func _layout_ra3(row: Dictionary, settings: Dictionary) -> void:
	var sites: Dictionary = settings.get("ra3_ore_sites", {})
	var elev_map := {}
	var ramp_map := {}
	for tile: Array in row.cells:
		var cell := Vector2i(int(tile[0]), int(tile[1]))
		elev_map[cell] = int(tile[3])
		ramp_map[cell] = int(tile[6]) if tile.size() > 6 else 0
	var drill_cells := {}
	for drill: Array in settings.drills:
		drill_cells[Vector2i(int(drill[0]), int(drill[1]))] = true
	var struct_pts: Array[Vector2] = []
	for s: Array in row.get("structures", []):
		if s.size() >= 3:
			struct_pts.append(Vector2(float(s[1]), float(s[2])))
	var start_cells: Array[Vector2i] = []
	for st: Array in row.get("starts", []):
		if st.size() >= 2:
			start_cells.append(Vector2i(int(st[0]), int(st[1])))
	var fields := []
	var occupied := {}
	var claimed_res := {}
	var moves := []
	var extras := []
	var target_count := PATCH.size()
	for drill: Array in settings.drills:
		var origin := Vector2i(int(drill[0]), int(drill[1]))
		var site_arr = sites.get("%d,%d" % [origin.x, origin.y], [])
		var yaw_deg := float(site_arr[2]) if (site_arr is Array and site_arr.size() >= 3) else 45.0
		var front := Vector2i(Vector2.from_angle(deg_to_rad(45.0 - yaw_deg)).round())
		if front == Vector2i.ZERO:
			front = Vector2i(1, 0)
		var side := Vector2i(-front.y, front.x)
		var origin_elev: int = int(elev_map.get(origin, 0))
		var mine_res: Array = []
		for ri in row.resources.size():
			if claimed_res.has(ri): continue
			var r: Array = row.resources[ri]
			var delta := (Vector2i(int(r[0]), int(r[1])) - origin).abs()
			if maxi(delta.x, delta.y) <= 1:
				claimed_res[ri] = true
				mine_res.append(r)
				if mine_res.size() >= target_count:
					break
		var picked: Array[Vector2i] = []
		for offset: Vector2i in PATCH:
			var cell := origin - front * offset.y + side * offset.x
			if _ra3_cell_ok(row, cell, origin_elev, elev_map, ramp_map, occupied, drill_cells, struct_pts, start_cells, true):
				occupied[cell] = true
				picked.append(cell)
		if picked.size() < target_count:
			_fill_ra3_candidates(row, origin, front, side, origin_elev, elev_map, ramp_map, occupied, drill_cells, struct_pts, start_cells, true, target_count, picked)
		if picked.size() < mine_res.size():
			_fill_ra3_candidates(row, origin, front, side, origin_elev, elev_map, ramp_map, occupied, drill_cells, struct_pts, start_cells, false, target_count, picked)
		for i in mini(mine_res.size(), picked.size()):
			moves.append([mine_res[i], picked[i]])
		for i in range(mine_res.size(), picked.size()):
			extras.append([picked[i], "ore", 11])
		fields.append(picked)
	for pair in moves:
		pair[0][0] = pair[1].x
		pair[0][1] = pair[1].y
	for item in extras:
		var c: Vector2i = item[0]
		row.resources.append([c.x, c.y, item[1], item[2]])
		settings.variants.append(posmod(c.x * 7 + c.y * 13, 12) + 1)
	settings.rear_fields = fields

static func _ra3_cell_ok(row: Dictionary, cell: Vector2i, origin_elev: int, elev_map: Dictionary, ramp_map: Dictionary, occupied: Dictionary, drill_cells: Dictionary, struct_pts: Array[Vector2], start_cells: Array[Vector2i], check_start: bool) -> bool:
	if not row.ore_ground.has(cell) or occupied.has(cell) or drill_cells.has(cell):
		return false
	if int(elev_map.get(cell, -999)) != origin_elev or int(ramp_map.get(cell, 0)) != 0:
		return false
	for sp: Vector2 in struct_pts:
		if absf(float(cell.x) - sp.x) < 1.25 and absf(float(cell.y) - sp.y) < 1.25:
			return false
	if check_start:
		for stc: Vector2i in start_cells:
			if maxi(absi(cell.x - stc.x), absi(cell.y - stc.y)) <= 2:
				return false
	return true

static func _fill_ra3_candidates(row: Dictionary, origin: Vector2i, front: Vector2i, side: Vector2i, origin_elev: int, elev_map: Dictionary, ramp_map: Dictionary, occupied: Dictionary, drill_cells: Dictionary, struct_pts: Array[Vector2], start_cells: Array[Vector2i], check_start: bool, target_count: int, picked: Array[Vector2i]) -> void:
	var cands: Array = []
	for dy in range(-5, 6):
		for dx in range(-5, 6):
			if dx == 0 and dy == 0: continue
			var cell := origin + Vector2i(dx, dy)
			if not _ra3_cell_ok(row, cell, origin_elev, elev_map, ramp_map, occupied, drill_cells, struct_pts, start_cells, check_start):
				continue
			var rear_dot := -float(dx * front.x + dy * front.y)
			var side_d := absf(float(dx * side.x + dy * side.y))
			var dist := sqrt(float(dx * dx + dy * dy))
			var front_pen := 100.0 if (rear_dot < -0.5 and side_d <= 1.5 and dist <= 4.0) else 0.0
			var rear_pen := 0.0 if rear_dot >= 1.0 else (10.0 if rear_dot >= 0.0 else 30.0)
			var body_pen := 15.0 if dist < 1.5 else 0.0
			cands.append([front_pen + rear_pen + body_pen + dist, cell])
	cands.sort_custom(func(a: Array, b: Array) -> bool:
		if not is_equal_approx(a[0], b[0]):
			return a[0] < b[0]
		var ca: Vector2i = a[1]
		var cb: Vector2i = b[1]
		return ca.y < cb.y if ca.x == cb.x else ca.x < cb.x
	)
	for entry: Array in cands:
		if picked.size() >= target_count:
			break
		var cell: Vector2i = entry[1]
		if not occupied.has(cell):
			occupied[cell] = true
			picked.append(cell)

static func active_fields(settings: Dictionary, cells: Dictionary) -> Array:
	for name in ["rear_fields", "previous_rear_fields"]:
		var candidate: Array = settings.get(name, [])
		if candidate.is_empty(): continue
		var matches := true
		for field in candidate:
			if not cells.has_all(field):
				matches = false
				break
		if matches: return candidate
	return []

static func refill(world, field: Array, cells: Dictionary) -> bool:
	var candidate = null
	for cell: Vector2i in field:
		var node = cells.get(cell)
		if not is_instance_valid(node) or node.resource_kind != "ore" or node.amount >= node.max_amount:
			continue
		if world._ore_tile_blocked(node.position, CELL * 0.35): continue
		if candidate == null or node.amount < candidate.amount:
			candidate = node
	if candidate == null: return false
	candidate.amount = minf(candidate.max_amount, candidate.amount + (4 if candidate.is_empty() else 1))
	candidate.depleted = false
	candidate.queue_redraw()
	return true

## RA3 固定采集入口。返回实际采到的金矿和宝石份数，运输交付由调用者处理。
static func take_at_drill(world, index: int, requested: int) -> Dictionary:
	var result := {"ore": 0, "gems": 0}
	if not world.map_layout().begins_with("ra3_") or requested <= 0: return result
	var settings: Dictionary = load("res://scripts/world/native_maps.gd").data(world.map_layout()).ore_rules
	var fields := active_fields(settings, world.native_movement_ore)
	if index < 0 or index >= fields.size(): return result
	for cell in fields[index]:
		var node = world.native_movement_ore.get(cell)
		if not is_instance_valid(node) or node.claim_owner() != null: continue
		# 原生矿格最末一帧没有收益。
		var count := mini(requested, maxi(0, floori(node.amount) - 1))
		if count == 0: continue
		var taken := int(node.extract(count))
		result[node.resource_kind] += taken
		requested -= taken
		if requested == 0: break
	return result
