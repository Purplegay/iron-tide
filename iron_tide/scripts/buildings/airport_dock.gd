extends RefCounted
## Original art.ini [GAAIRC] DockingOffset0..3, in leptons.
const OFFSETS := [Vector2(0, -128), Vector2(0, 128), Vector2(256, -128), Vector2(256, 128)]
## Raster calibration for the current 188x162 GAAIRC + GAAIRCBB SHP canvas.
## The four painted centers are (124,110), (94,125), (154,125), (124,140).
const CANVAS_ORIGIN := Vector2(109, 117.5)

static func can_produce(building, uid: String) -> bool:
	var raw: Dictionary = GameData.ra2_source_units.get(uid, {}).get("extra", {})
	return int(raw.get("Ammo", 0)) > 0 and str(raw.get("Dock", "GAAIRC,AMRADR")).split(",").has(building.building_id)

static func destroy_assigned_aircraft(building, temporal_erasure: bool) -> void:
	if not is_instance_valid(building.battle): return
	if int(GameData.ra2_source_buildings.get(building.building_id, {}).get("extra", {}).get("NumberOfDocks", 0)) <= 0: return
	for plane in building.battle.units.duplicate():
		if not building.battle.actor_alive(plane) or plane.side != building.side: continue
		if plane.logistics.home != building or not GameData._ra2_flag(plane.logistics.source.get("AirportBound", false)): continue
		plane.logistics.home = null
		plane.logistics.dock_slot = -1
		plane.hp = 0.0
		plane._die(null, temporal_erasure)

static func free_slot(building) -> int:
	if not is_instance_valid(building) or building.hp <= 0.0 or building.is_building_unfinished(): return -1
	var docks := int(GameData.ra2_source_buildings.get(building.building_id, {}).get("extra", {}).get("NumberOfDocks", 0))
	if docks <= 0: return -1
	var used := 0
	var full_mask := (1 << docks) - 1
	var world = building.battle
	var units: Array = world._units_for_side(building.side) if world is Battle else world.units
	for other in units:
		if is_instance_valid(other) and other.hp > 0.0 and other.logistics.home == building:
			var sl: int = other.logistics.dock_slot
			if sl >= 0 and sl < docks:
				used |= (1 << sl)
				if used == full_mask: return -1
	for slot in docks:
		if (used & (1 << slot)) == 0:
			return slot
	return -1

static func production_point(building, uid: String) -> Vector2:
	var slot := free_slot(building)
	if slot < 0: return Vector2.INF
	if not supported(building): return building.position + Vector2((slot % 2) * 44.0 - 22.0, (slot / 2) * 44.0 - 22.0)
	return from_art(building, RA2Art.art(uid), RA2Art.weapon_descriptor(uid).get("origins", []), float(GameData.get_unit(uid).get("radius", 8.0)), Unit.RA2_SPRITE_SCALE, slot)

static var _ground_offset_cache: Dictionary = {}
static var _anchor_cache: Dictionary = {}

static func supported(building) -> bool:
	return (building.building_id == "GAAIRC" or building.building_id == "AMRADR") and RA2Art.frame_size(building._ra2) == Vector2(188, 162)

static func destination(building, plane, slot: int) -> Vector2:
	return from_art(building, plane._ra2, plane._weapon_art.get("origins", []), plane.radius, plane.RA2_SPRITE_SCALE, slot)

static func from_art(building, art: Dictionary, origins: Array, radius: float, scale: float, slot: int) -> Vector2:
	var offset: Vector2 = OFFSETS[clampi(slot, 0, OFFSETS.size() - 1)]
	var pixel := CANVAS_ORIGIN + Vector2((offset.x - offset.y) * 30.0, (offset.x + offset.y) * 15.0) / 256.0
	var b_art: Dictionary = building._ra2
	var dmg_frame: int = building._body_damage_frame()
	var b_key: String = str(b_art.get("key", ""))
	var anchor: Vector2
	if not b_key.is_empty():
		var a_key := [b_key, dmg_frame]
		var cached_a = _anchor_cache.get(a_key)
		if cached_a is Vector2:
			anchor = cached_a
		else:
			anchor = RA2Art.anchor(b_art, [dmg_frame])
			_anchor_cache[a_key] = anchor
	else:
		anchor = RA2Art.anchor(b_art, [dmg_frame])
	var base: Vector2 = Vector2(-anchor.x, -anchor.y) * building.RA2_SPRITE_SCALE + Vector2(0, building.radius * 0.35)
	# The VXL model origin differs from the bottom-of-content unit drawing anchor.
	# Use exported per-facing origins, shared with the actual muzzle projection.
	var ground_offset := Vector2.ZERO
	if not origins.is_empty():
		var art_key: String = str(art.get("key", ""))
		var cache_key := [art_key, origins.size(), origins[0], radius, scale] if not art_key.is_empty() else []
		var cached = _ground_offset_cache.get(cache_key) if not art_key.is_empty() else null
		if cached is Vector2:
			ground_offset = cached
		else:
			# Per-facing atlas origins vary by less than one pixel due to raster
			# rounding. Average them so steering never chases a moving docking goal.
			var origin := Vector2.ZERO
			for point in origins: origin += Vector2(point[0], point[1])
			origin /= float(origins.size())
			var rect := RA2Art.draw_rect(art, radius, range(int(art.get("facings", 32))), 0.0, scale)
			ground_offset = rect.position + origin * scale
			if not art_key.is_empty():
				_ground_offset_cache[cache_key] = ground_offset
	return building.position + RA2Art.art_dir(base + pixel * building.RA2_SPRITE_SCALE - ground_offset)
