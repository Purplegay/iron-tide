extends Node2D
## LeaveRubble uses the original final visible SHP frame, never reverse buildup.
## Cosmetic persistent terrain: no combat actor, production, selection or blocker.
const Rules = preload("res://scripts/core/yr_death_rules.gd")
const THEATER_CODES := {
	"TEMPERATE": "tem", "SNOW": "sno", "URBAN": "urb",
	"NEWURBAN": "ubn", "DESERT": "des", "LUNAR": "lun",
}
var world
var art: Dictionary = {}
var rubble_texture: Texture2D
var radius := 38.0
var frame := 0
var knowledge: Dictionary = {}

static func _rubble_frame(source: Dictionary) -> int:
	if source.is_empty(): return -1
	var count := int(source.get("count", 0))
	var visible_count := count / 2 if bool(source.get("shadow", true)) else count
	# Retail LeaveRubble renders the 4th visible frame (index 3); 6-frame sheets have only 3 visible poses.
	return 3 if visible_count >= 4 else -1

static func _resolve_art(building_id: String) -> Dictionary:
	var snow_site := RA2Art.allied_finale_site(building_id)
	if not snow_site.is_empty(): return snow_site
	var ra3_site := RA2Art.ra3_map_site(building_id)
	if not ra3_site.is_empty(): return ra3_site
	var data := GameData.get_building(building_id)
	var art_id := str(data.get("art_id", building_id))
	var source := RA2Art.art(art_id)
	if source.is_empty() and art_id != building_id:
		source = RA2Art.art(building_id)
	return source

static func leave(building) -> void:
	if building.under_construction or not Rules.flag(Rules.type_data(building.building_id), "leaverubble"): return
	var source: Dictionary = building._ra2
	if _rubble_frame(source) < 0: return
	var world = building.battle
	if not world.allied_state.has("building_rubble"): world.allied_state.building_rubble = []
	world.allied_state.building_rubble.append({"id":building.building_id, "point":building.position, "radius":building.radius,
		"seen":world.position_visible_to("ally", building.position)})
	restore(world)

static func restore(world) -> void:
	for node in world.get_tree().get_nodes_in_group("yr_building_rubble"):
		if node.world == world: node.free()
	for row in world.allied_state.get("building_rubble", []):
		var bid := str(row.id)
		var source := _resolve_art(bid)
		var rubble_frame := _rubble_frame(source)
		if rubble_frame < 0: continue
		var node = load("res://scripts/buildings/building_rubble.gd").new()
		node.world = world; node.art = source; node.radius = float(row.radius)
		if bid == "CAOILD":
			var map := preload("res://scripts/world/native_maps.gd").data(world.map_layout())
			var theater_key := str(map.get("theater", "URBAN")).to_upper()
			var theater := str(THEATER_CODES.get(theater_key, "urb"))
			var rubble_path := "res://assets/ra2/shp/CAOILD_RUBBLE_%s.png" % theater
			node.rubble_texture = load(rubble_path if ResourceLoader.exists(rubble_path) else "res://assets/ra2/shp/CAOILD_RUBBLE_urb.png")
		node.knowledge = row
		node.frame = rubble_frame
		node.position = row.point
		node.z_as_relative = false; node.z_index = DepthLayers.DECAL
		world.add_child(node); node.add_to_group("yr_building_rubble")
		node._process(0.0)

func _process(_delta: float) -> void:
	# An unseen destruction must not reveal a new ruin through explored fog.
	if world.position_visible_to("ally", position): knowledge.seen = true
	visible = bool(knowledge.get("seen", false)) and world.position_explored_by("ally", position)

func _draw() -> void:
	Iso.begin(self)
	var anchor := RA2Art.anchor(art, [0])
	var base := Vector2(-anchor.x, radius * 0.35 - anchor.y)
	if rubble_texture != null:
		draw_texture(rubble_texture, base)
		return
	RA2Art.draw_sprite(self, art, Rect2(base, RA2Art.frame_size(art)), RA2Art.src_rect(art, frame))
