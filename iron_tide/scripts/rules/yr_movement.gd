extends RefCounted
## Retail Speed and terrain coefficients with a continuous-world locomotor adapter.
const DB = preload("res://data/yr_movement.json")
const Maps = preload("res://scripts/world/native_maps.gd")
const LEPTONS_PER_CELL := 256.0
const LEPTON_PER_TICK := Maps.CELL * BattleClock.RULE_TICKS_PER_SECOND / LEPTONS_PER_CELL
## Harmonize RA2 ground vehicle and naval ship speeds toward RA3 pacing at Yuri Speed 4 (30 ticks/s):
## drive/ship/chrono-vehicle use divisor 65 (MTNK 177.7 -> 138.6, HTNK 152.3 -> 118.8, APOC 101.5 -> 79.2,
## DEST 152.3 -> 118.8 px/s). Infantry (foot), hover (divisor 100), aircraft, and missiles stay unchanged.
const VEHICLE_NAVAL_PACE_SCALE := 0.78
const ALIASES := {"DOG":"ADOG", "SOV_DOG":"DOG", "SENGINEER":"ENGINEER", "YENGINEER":"ENGINEER"}
const LAND := {0:"clear", 5:"tunnel", 6:"railroad", 7:"rock", 8:"rock", 9:"water", 10:"beach", 11:"road", 12:"road", 13:"clear", 14:"rough", 15:"rock"}
const _WATER_TYPES := {"hover": true, "amphibious": true, "floatbeach": true}
const _INV_CELL := 1.0 / Maps.CELL
static var _type_tables: Dictionary = {}

static func _table_for(move_type: String) -> Dictionary:
	var cached = _type_tables.get(move_type)
	if cached != null:
		return cached
	var terrain: Dictionary = DB.data.terrain
	var clear_f := float(terrain.get("clear", {}).get(move_type, 1.0))
	var by_code: Array[float] = []
	by_code.resize(16)
	for code in 16:
		var land_name: String = LAND.get(code, "clear")
		by_code[code] = float(terrain.get(land_name, {}).get(move_type, 1.0))
	var tbl := {
		"by_code": by_code,
		"road": float(terrain.get("road", {}).get(move_type, 1.0)),
		"tiberium": float(terrain.get("tiberium", {}).get(move_type, 1.0)),
		"water": float(terrain.get("water", {}).get(move_type, 1.0)),
		"clear": clear_f,
	}
	_type_tables[move_type] = tbl
	return tbl

static func profile(data: Dictionary, layout: String) -> Dictionary:
	if not data.get("ra2", false): return {}
	var id: String = data.get("id", "")
	id = ALIASES.get(id, id)
	return DB.data.map_profiles.get(layout, {}).get(id, DB.data.units.get(id, {}))

static func base_speed(row: Dictionary, fallback: float) -> float:
	if row.is_empty(): return fallback
	if row.locomotor == "jumpjet": return float(row.jump_speed) * LEPTON_PER_TICK
	var divisor := 65.0 if row.locomotor in ["drive", "ship", "chrono"] else 100.0
	var speed := minf(LEPTONS_PER_CELL, LEPTONS_PER_CELL * float(row.speed) / divisor) * LEPTON_PER_TICK
	if row.locomotor in ["drive", "ship"] or (row.locomotor == "chrono" and str(row.get("type", "")) != "foot"):
		speed *= VEHICLE_NAVAL_PACE_SCALE
	return speed

static func terrain_factor(row: Dictionary, land: String) -> float:
	return float(DB.data.terrain.get(land, {}).get(row.type, 1.0))

static func land_at(unit, world, row: Dictionary) -> String:
	var point: Vector2 = unit.global_position
	var path = world.path_service
	if unit.special.has("hollywood_on_deck"): return "road"
	if not path.native_map_id.is_empty():
		var map: Dictionary = path.native_terrain_row()
		var cell := Vector2i((point / Maps.CELL).floor())
		if cell.x < 0 or cell.y < 0 or cell.x >= int(map.side) or cell.y >= int(map.side): return "clear"
		# Layered decks only count from above. Low decks replace the underlying lane.
		if (not unit.is_naval or unit.is_amphibious) and (map.low_bridge_cells.has(cell) or (is_instance_valid(world.ground) and world.ground.overpass == null and map.bridge_section_by_cell.has(cell))):
			if (int(path.bridge_flags.get(cell, 1)) & 1) != 0: return "road"
		var ore: Object = world.native_movement_ore.get(cell)
		if is_instance_valid(ore) and not ore.is_empty(): return "tiberium"
		return LAND.get(map.movement_land[cell.y * int(map.side) + cell.x], "clear")
	if unit.is_naval or row.type in ["hover", "amphibious", "floatbeach"]:
		if path.in_naval_water(point):
			if not unit.is_naval and path.near_deck(point): return "road"
			return "water"
	return "clear"

static func factor_at(unit, world, row: Dictionary) -> float:
	var tbl: Dictionary = _table_for(row.type)
	var sp: Dictionary = unit.special
	if not sp.is_empty() and sp.has("hollywood_on_deck"):
		return float(tbl.road)
	var path: PathService = world.path_service
	var point: Vector2 = unit.global_position
	if path._has_native_map:
		if path._native_query_side <= 0:
			path._ensure_native_query_row()
		var side := path._native_query_side
		var cx := floori(point.x * _INV_CELL)
		var cy := floori(point.y * _INV_CELL)
		if cx < 0 or cy < 0 or cx >= side or cy >= side:
			return float(tbl.clear)
		var check_bridge: bool = (path._native_has_low_bridge or path._native_has_bridge_sec) and (not unit.is_naval or unit.is_amphibious)
		var code: int = path._native_query_land[cy * side + cx]
		var by_code: Array[float] = tbl.by_code
		var base_f: float = by_code[code] if (code >= 0 and code < 16) else float(tbl.clear)
		var check_ore: bool = not world.native_movement_ore.is_empty() and float(tbl.tiberium) != base_f
		if check_bridge or check_ore:
			var cell := Vector2i(cx, cy)
			if check_bridge:
				var map: Dictionary = path._native_query_row
				if map.low_bridge_cells.has(cell) or (path._native_has_bridge_sec and is_instance_valid(world.ground) and world.ground.overpass == null and map.bridge_section_by_cell.has(cell)):
					if (int(path.bridge_flags.get(cell, 1)) & 1) != 0:
						return float(tbl.road)
			if check_ore:
				var ore: Object = world.native_movement_ore.get(cell)
				if is_instance_valid(ore) and not ore.is_empty():
					return float(tbl.tiberium)
		return base_f
	if unit.is_naval or _WATER_TYPES.has(row.type):
		if path.in_naval_water(point):
			if not unit.is_naval and path.near_deck(point):
				return float(tbl.road)
			return float(tbl.water)
	return float(tbl.clear)
