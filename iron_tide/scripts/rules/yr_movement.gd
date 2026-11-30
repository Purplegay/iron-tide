extends RefCounted
## Retail Speed and terrain coefficients with a continuous-world locomotor adapter.
const DB = preload("res://data/yr_movement.json")
const Maps = preload("res://scripts/world/native_maps.gd")
const LEPTONS_PER_CELL := 256.0
const LEPTON_PER_TICK := Maps.CELL * BattleClock.RULE_TICKS_PER_SECOND / LEPTONS_PER_CELL
const ALIASES := {"DOG":"ADOG", "SOV_DOG":"DOG", "SENGINEER":"ENGINEER", "YENGINEER":"ENGINEER"}
const LAND := {0:"clear", 5:"tunnel", 6:"railroad", 7:"rock", 8:"rock", 9:"water", 10:"beach", 11:"road", 12:"road", 13:"clear", 14:"rough", 15:"rock"}

static func profile(data: Dictionary, layout: String) -> Dictionary:
	if not data.get("ra2", false): return {}
	var id: String = data.get("id", "")
	id = ALIASES.get(id, id)
	return DB.data.map_profiles.get(layout, {}).get(id, DB.data.units.get(id, {}))

static func base_speed(row: Dictionary, fallback: float) -> float:
	if row.is_empty(): return fallback
	if row.locomotor == "jumpjet": return float(row.jump_speed) * LEPTON_PER_TICK
	var divisor := 65.0 if row.locomotor in ["drive", "ship", "chrono"] else 100.0
	return minf(LEPTONS_PER_CELL, LEPTONS_PER_CELL * float(row.speed) / divisor) * LEPTON_PER_TICK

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
