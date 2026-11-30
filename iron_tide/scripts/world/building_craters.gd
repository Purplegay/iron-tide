extends Node2D
## Persistent, cosmetic YR smudges. One per ground cell; never a pathing change.
const NativeMaps = preload("res://scripts/world/native_maps.gd")
const KEY := "yr_building_craters"
const NODE_NAME := "BuildingCraters"
const CELL := NativeMaps.CELL
const PROJECTED_SCALE := CELL / (30.0 * 1.41421356237)
const ATLAS_CELL := Vector2(112, 80)
const ATLAS_ORIGIN := Vector2(44, 24)
const THEATERS := {"SNOW":"sno", "URBAN":"urb", "NEWURBAN":"ubn", "DESERT":"des", "LUNAR":"lun"}
var stamps: Dictionary
var pending: Array[Vector2i] = []
var atlas: Texture2D

static func stamp(world, point: Vector2, variant: int) -> void:
	var cell := Vector2i((point / CELL).floor())
	var center := cell_center(cell)
	if not Rect2(Vector2.ZERO, Vector2.ONE * world.map_size).has_point(center) or world.on_water(center): return
	var map := NativeMaps.data(world.map_layout())
	if not map.is_empty():
		var index := cell.y * int(map.side) + cell.x
		if int(map.mask[index]) != 1 or map.bridge_section_by_cell.has(cell) or map.ramp_mask[index] != 0: return
		if world.path_service != null and world.path_service.native_flags(center) != 1: return
	var entries: Dictionary = world.allied_state.get_or_add(KEY, {})
	if entries.has(cell): return
	entries[cell] = {"variant": variant, "seen": world.position_visible_to("ally", center)}
	var layer = world.get_node_or_null(NODE_NAME)
	if layer == null:
		restore(world)
	else:
		if entries[cell].seen: layer.queue_redraw()
		else: layer.pending.append(cell)

static func restore(world) -> void:
	var previous := world.get_node_or_null(NODE_NAME) as Node
	if previous != null: previous.free()
	var entries: Dictionary = world.allied_state.get(KEY, {})
	if entries.is_empty(): return
	var layer = load("res://scripts/world/building_craters.gd").new()
	layer.name = NODE_NAME
	layer.z_index = DepthLayers.DECAL
	layer.z_as_relative = false
	var theater := str(NativeMaps.data(world.map_layout()).get("theater", "TEMPERATE"))
	layer.atlas = load("res://assets/ra2/craters/craters_%s.png" % THEATERS.get(theater, "tem"))
	layer.stamps = entries
	if is_instance_valid(world.ground): layer.modulate = world.ground.modulate
	for cell: Vector2i in entries:
		if not entries[cell].seen: layer.pending.append(cell)
	world.add_child(layer)
	layer.reveal(world)

static func cell_center(cell: Vector2i) -> Vector2:
	return (Vector2(cell) + Vector2.ONE * 0.5) * CELL

# Called on visibility publication, not per rendered frame. Seen marks stay in
# explored fog; never show a new mark at the location of an unseen destruction.
func reveal(world) -> void:
	if pending.is_empty(): return
	var remaining: Array[Vector2i] = []
	for cell in pending:
		if world.position_visible_to("ally", cell_center(cell)):
			stamps[cell].seen = true
			queue_redraw()
		else:
			remaining.append(cell)
	pending = remaining

func _draw() -> void:
	for cell: Vector2i in stamps:
		var stamp_data: Dictionary = stamps[cell]
		if not stamp_data.seen: continue
		var index := clampi(int(stamp_data.variant), 0, 11)
		var source := Rect2(Vector2(index % 4, floori(index / 4.0)) * ATLAS_CELL, ATLAS_CELL)
		# Inverse of the original 60x30 projection, scaled to the map's grid.
		# The current camera then projects it like any other ground texture.
		draw_set_transform(cell_center(cell), PI / 4.0, Vector2(PROJECTED_SCALE, 2.0 * PROJECTED_SCALE))
		draw_texture_rect_region(atlas, Rect2(-ATLAS_ORIGIN, ATLAS_CELL), source)
