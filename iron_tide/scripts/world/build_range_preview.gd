extends RefCounted
## Shows the grid centers allowed by adjacency, not a promise of clear terrain.
## Placement checks water, obstructions and payment.

## Shared construction yard reach; this is not a native YR Adjacent value.
const YARD_REACH_CELLS := 12.0
## Half-size (in cells) of the initial landing pad when remote-building under SLG rear base coverage.
const GRAND_REMOTE_PAD_HALF_CELLS := 1.5

var _signature: Array = []
var cells: Dictionary = {}
var edges := PackedVector2Array()
var edges_rev: int = 0
var expansion_cells: Dictionary = {}
var expansion_edges := PackedVector2Array()
var expansion_edges_rev: int = 0
var _expansion_signature: Array = []
var _fast_upd_pf: int = -1
var _fast_upd_armed := ""
var _fast_upd_sel_b: Variant = null
var _fast_upd_sel_u_cnt: int = -1
var _fast_upd_src_cnt: int = -1
var _fast_upd_map_sz: float = -1.0

static var _provides_cache: Dictionary = {}
static var _ally_eligible_cache: Dictionary = {}
static var _adj_dist_cache: Dictionary = {}

static func _compute_provides_range(data: Dictionary, id: String) -> bool:
	var tags = data.get("tags")
	if tags is Array and (tags as Array).has("civilian"):
		# Ownership is checked by placement_zones; this also covers older saved derricks.
		return id == "CAOILD" or (id == "CALA05" and data.get("base_normal", false))
	var rule: Dictionary = GameData.yr_baseline.get("entities", {}).get(id, {})
	return bool(rule.get("base_normal", data.get("base_normal", not WallArt.is_wall(data))))

static func _ally_eligible_id(building_id: String) -> bool:
	var cached = _ally_eligible_cache.get(building_id)
	if cached != null: return cached
	var raw: Dictionary = GameData.ra2_source_buildings.get(building_id, {}).get("extra", {})
	# Retail rulesmd.ini spells the flag "Eligibile".
	var res := GameData._ra2_flag(raw.get("EligibileForAllyBuilding", false))
	_ally_eligible_cache[building_id] = res
	return res

static func provides_range(data: Dictionary) -> bool:
	var id: String = str(data.get("id", ""))
	if not id.is_empty() and not data.has("base_normal"):
		var tags = data.get("tags")
		if tags is Array and (tags as Array).has("civilian"):
			return id == "CAOILD"
		var cached = _provides_cache.get(id)
		if cached != null: return cached
		var base_entry = GameData.building_index.get(id)
		if base_entry is Dictionary and not (base_entry as Dictionary).has("base_normal"):
			var res := _compute_provides_range(data, id)
			_provides_cache[id] = res
			return res
	elif not id.is_empty() and is_same(data, GameData.building_index.get(id)):
		var cached = _provides_cache.get(id)
		if cached != null: return cached
		var res := _compute_provides_range(data, id)
		_provides_cache[id] = res
		return res
	return _compute_provides_range(data, id)

static func usable_source(building, side: String) -> bool:
	if not is_instance_valid(building) or building._dead or building.hp <= 0 or building.under_construction or building.is_queued_for_deletion():
		return false
	var b_side: String = building.side
	if b_side != side:
		if not BattleRequest.friendly(side, b_side) or not _ally_eligible_id(building.building_id):
			return false
	return provides_range(building.data)

static func _collect_source_buildings(world, side: String) -> Array:
	if world is Battle:
		var own: Array = world._buildings_for_side(side)
		var teams: Dictionary = BattleRequest.house_teams
		if teams.is_empty():
			return own
		var my_team = teams.get(side)
		if my_team == null:
			return own
		var extra: Array = []
		for other_side: String in teams:
			if other_side == side or teams[other_side] != my_team:
				continue
			for cand in world._buildings_for_side(other_side):
				if is_instance_valid(cand) and _ally_eligible_id(cand.building_id):
					extra.append(cand)
		if extra.is_empty():
			return own
		var combined := own.duplicate()
		combined.append_array(extra)
		return combined
	return world.buildings

static func adjacency_sources(world, side: String = "ally") -> Array[Rect2]:
	var result: Array[Rect2] = []
	for b in _collect_source_buildings(world, side):
		if not usable_source(b, side): continue
		result.append(Placement.aabb(world.footprint_of(b), b.global_position))
	return result

static func adjacency_distance(_world, data: Dictionary) -> float:
	var id: String = str(data.get("id", ""))
	if not id.is_empty():
		var base_entry = GameData.building_index.get(id)
		if is_same(data, base_entry) or (base_entry is Dictionary and data.get("adjacent") == (base_entry as Dictionary).get("adjacent")):
			var cached = _adj_dist_cache.get(id)
			if cached != null: return cached
			var rule: Dictionary = GameData.yr_baseline.get("entities", {}).get(id, {})
			var dist := Ra2Damage.PX_PER_CELL * float(rule.get("adjacent", data.get("adjacent", 2.0)))
			_adj_dist_cache[id] = dist
			return dist
	var rule: Dictionary = GameData.yr_baseline.get("entities", {}).get(id, {})
	return Ra2Damage.PX_PER_CELL * float(rule.get("adjacent", data.get("adjacent", 2.0)))

## Use the same per-source envelope for placement and the blue/green overlays.
static func source_distance(world, target_data: Dictionary, source_data: Dictionary) -> float:
	var distance := adjacency_distance(world, target_data)
	if "hq" in source_data.get("tags", []):
		distance = maxf(distance, Ra2Damage.PX_PER_CELL * YARD_REACH_CELLS)
	return distance

static func placement_zones(world, data: Dictionary, side: String = "ally") -> Array:
	var result: Array = []
	var base := 0.0
	var yard_reach := 0.0
	var distance_read := false
	for cand in _collect_source_buildings(world, side):
		if not is_instance_valid(cand): continue
		var b: Building = cand
		if b._dead or b.hp <= 0.0 or b.under_construction or b.is_queued_for_deletion(): continue
		var b_side: String = b.side
		if b_side != side:
			if not BattleRequest.friendly(side, b_side) or not _ally_eligible_id(b.building_id):
				continue
		if not provides_range(b.data): continue
		if not distance_read:
			base = adjacency_distance(world, data)
			yard_reach = maxf(base, Ra2Damage.PX_PER_CELL * YARD_REACH_CELLS)
			distance_read = true
		var reach := yard_reach if b.is_hq else base
		result.append({"rect": Placement.aabb(world.footprint_of(b), b.global_position), "distance": reach})
	if BattleRequest.extensions_enabled():
		for vehicle in world.get_tree().get_nodes_in_group("mobile_construction_yards"):
			if vehicle._combat_world != world or vehicle.side != side or not world.actor_alive(vehicle) or vehicle.embarked_in != null:
				continue
			var yard: Dictionary = vehicle.mobile_yard
			result.append({"rect": Placement.aabb(Building.placement_poly(yard), vehicle.global_position),
				"distance": source_distance(world, data, yard)})
	if side == "ally" and world is Battle and world.grand_sector_mode and world.grand_remote_build_reach_cells > 0.0 and world.grand_remote_build_anchor.length_squared() > 1.0:
		var anchor: Vector2 = world.grand_remote_build_anchor
		var half := Ra2Damage.PX_PER_CELL * GRAND_REMOTE_PAD_HALF_CELLS
		var pad := Rect2(anchor - Vector2(half, half), Vector2(half * 2.0, half * 2.0))
		var reach := maxf(adjacency_distance(world, data), Ra2Damage.PX_PER_CELL * world.grand_remote_build_reach_cells)
		result.append({"rect": pad, "distance": reach})
	return result

static func allows_placement(world, rect: Rect2, data: Dictionary, side: String = "ally") -> bool:
	return zones_allow(rect, placement_zones(world, data, side))

static func zones_allow(rect: Rect2, zones: Array) -> bool:
	var rx0 := rect.position.x
	var ry0 := rect.position.y
	var rx1 := rx0 + rect.size.x
	var ry1 := ry0 + rect.size.y
	for zone in zones:
		var zr: Rect2 = zone["rect"]
		var d: float = float(zone["distance"])
		if rx1 >= zr.position.x - d and rx0 <= zr.position.x + zr.size.x + d and ry1 >= zr.position.y - d and ry0 <= zr.position.y + zr.size.y + d:
			return true
	return false

static func zone_coverage(world, zones: Array, local: Rect2) -> Dictionary:
	var result := {}
	for zone in zones:
		var sources: Array[Rect2] = [zone.rect]
		result.merge(coverage(world, sources, local, float(zone.distance)))
	return result

static func selected_base(world) -> bool:
	if BattleRequest.extensions_enabled() and world.selected_units.size() == 1:
		var vehicle = world.selected_units[0]
		if world.actor_alive(vehicle) and vehicle.side == "ally" and vehicle.embarked_in == null and not vehicle.mobile_yard.is_empty():
			return true
	var building = world.selected_building
	return is_instance_valid(building) and (building.is_hq or building.building_id == "CAOILD") and building.side == "ally" \
		and building.hp > 0.0 and not building._dead and not building.is_queued_for_deletion() \
		and not building.under_construction

func update(world) -> void:
	if (world.armed_build.is_empty() and not selected_base(world)) or world.ended:
		_fast_upd_pf = -1
		if not _signature.is_empty() or not cells.is_empty() or not edges.is_empty():
			_signature.clear()
			cells.clear()
			edges.clear()
			edges_rev += 1
		clear_expansion()
		return
	var armed: String = world.armed_build
	var cur_pf := Engine.get_physics_frames()
	var ally_cnt: int = (world._buildings_for_side("ally").size() if world is Battle else world.buildings.size())
	if armed.is_empty() and _fast_upd_pf == cur_pf and _fast_upd_armed == armed \
			and is_same(_fast_upd_sel_b, world.selected_building) and _fast_upd_sel_u_cnt == world.selected_units.size() \
			and _fast_upd_src_cnt == ally_cnt and _fast_upd_map_sz == float(world.map_size) and not _signature.is_empty():
		return
	# Base selection uses the first power plant foundation as its reference.
	# Picking a building switches to that type's exact footprint and Adjacent.
	var data: Dictionary = GameData.get_building(world.roster_id("GAPOWR") if armed.is_empty() else armed)
	var local := Rect2() if data.is_empty() else Placement.aabb(Building.placement_poly(data))
	var zones := placement_zones(world, data)
	var distance := source_distance(world, data, data)
	var signature: Array = [local, zones, distance, world.map_size]
	if signature != _signature:
		_signature = signature
		cells = zone_coverage(world, zones, local)
		edges = boundary(cells, world.BUILD_GRID)
		edges_rev += 1
		_expansion_signature.clear()
	_fast_upd_pf = cur_pf
	_fast_upd_armed = armed
	_fast_upd_sel_b = world.selected_building
	_fast_upd_sel_u_cnt = world.selected_units.size()
	_fast_upd_src_cnt = ally_cnt
	_fast_upd_map_sz = float(world.map_size)
	update_expansion(world, data, local, distance)

func clear_expansion() -> void:
	expansion_cells.clear()
	if not expansion_edges.is_empty():
		expansion_edges.clear()
		expansion_edges_rev += 1
	_expansion_signature.clear()

func update_expansion(world, data: Dictionary, local: Rect2, distance: float) -> void:
	if world.armed_build.is_empty() or data.is_empty() or not provides_range(data):
		clear_expansion()
		return
	var raw_pos: Vector2 = world.world_mouse_pos() if world.has_method("world_mouse_pos") else world.get_global_mouse_position()
	var position: Vector2 = world.build_preview_world_pos(raw_pos) if world.has_method("build_preview_world_pos") else world.snap_build_pos(world.preview_override if world.preview_override != Vector2.INF else raw_pos)
	# Recheck live blockers even when the cursor stays in the same grid cell.
	var bfacing: int = world._build_facing if data.has("cnc4_model") else -1
	var allowed: bool = world.build_spot_ok(position, data, int(world.struct_ready.get(world.armed_build, 0)) > 0, "ally", null, false, null, false, bfacing).ok
	if not allowed:
		clear_expansion()
		return
	var signature: Array = [position, local, distance]
	if signature == _expansion_signature: return
	_expansion_signature = signature
	# Predict the exact same placement envelope after this foundation completes.
	# Terrain and occupancy still apply; this does not grant territory.
	var future_source: Array[Rect2] = [Rect2(local.position + position, local.size)]
	expansion_cells = coverage(world, future_source, local, distance)
	for cell in cells: expansion_cells.erase(cell)
	expansion_edges = boundary(expansion_cells, world.BUILD_GRID)
	expansion_edges_rev += 1

static func coverage(world, sources: Array[Rect2], local: Rect2, distance: float) -> Dictionary:
	var result: Dictionary = {}
	var grid: float = world.BUILD_GRID
	for source in sources:
		# AABB gap <= distance, solved for the proposed building's grid center.
		var low: Vector2 = (source.position - Vector2.ONE * distance - local.end).max(-local.position)
		var high: Vector2 = (source.end + Vector2.ONE * distance - local.position).min(Vector2.ONE * world.map_size - local.end)
		for x in range(int(ceil(low.x / grid)), int(floor(high.x / grid)) + 1):
			for y in range(int(ceil(low.y / grid)), int(floor(high.y / grid)) + 1):
				result[Vector2i(x, y)] = true
	return result

static func boundary(region: Dictionary, grid: float) -> PackedVector2Array:
	var result := PackedVector2Array()
	var half := grid * 0.5
	var directions := [Vector2i.UP, Vector2i.RIGHT, Vector2i.DOWN, Vector2i.LEFT]
	var corners := [Vector2(-half, -half), Vector2(half, -half), Vector2(half, half), Vector2(-half, half)]
	for cell in region:
		var center := Vector2(cell) * grid
		for i in 4:
			if not region.has(cell + directions[i]):
				result.append(center + corners[i])
				result.append(center + corners[(i + 1) % 4])
	return result

func paint(world: Node2D) -> void:
	update(world)
	if cells.is_empty(): return
	paint_region(world, cells, edges, Color(0.16, 0.80, 1.0, 0.09), Color(0.30, 0.88, 1.0, 0.95))
	paint_region(world, expansion_cells, expansion_edges, Color(0.35, 1.0, 0.30, 0.18), Color(0.55, 1.0, 0.35, 1.0))

func paint_region(world: Node2D, region: Dictionary, outline: PackedVector2Array, fill: Color, stroke: Color) -> void:
	if region.is_empty(): return
	var grid: float = world.BUILD_GRID
	for cell in region:
		world.draw_rect(Rect2(Vector2(cell) * grid - Vector2.ONE * grid * 0.5, Vector2.ONE * grid), fill)
	# Screen-sized edges remain legible when zoomed out without thickening at 4x.
	var transform := world.get_global_transform_with_canvas()
	var projected := PackedVector2Array()
	for point in outline: projected.append(transform * point)
	world.draw_set_transform_matrix(transform.affine_inverse())
	world.draw_multiline(projected, Color(0.01, 0.12, 0.18, 0.8), 4.5, true)
	world.draw_multiline(projected, stroke, 2.0, true)
	world.draw_set_transform_matrix(Transform2D.IDENTITY)
