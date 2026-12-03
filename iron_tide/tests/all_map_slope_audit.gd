extends Node
## Load the production Ground for every registered map without opening a battle or a save.
const Native = preload("res://scripts/world/native_maps.gd")
const Skirmish = preload("res://scripts/world/skirmish_maps.gd")
const Surface = preload("res://scripts/world/ground.gd")

func _ready() -> void:
	var layouts: Array = Skirmish.IDS.duplicate()
	for layout in Native.IDS:
		if not layouts.has(layout): layouts.append(layout)
	for mission in GameData.missions:
		var layout := str(mission.get("map_layout", "coast"))
		if not layouts.has(layout): layouts.append(layout)
	for layout in ["exp_fortress", "exp_plain"]:
		if not layouts.has(layout): layouts.append(layout)
	var failures := 0
	var native_count := 0
	for layout: String in layouts:
		var ground := Surface.new()
		var ok := true
		var slopes := 0
		if Native.has(layout):
			native_count += 1
			var data := Native.data(layout)
			var side := int(data.side)
			ground.native_id = layout
			ground.map_size = Native.size_for(layout)
			for tile: Array in data.cells:
				var ramp := int(tile[6])
				slopes += int(ramp != 0)
				if data.ramp_mask[int(tile[1]) * side + int(tile[0])] != ramp:
					ok = false
		add_child(ground)
		var surface := ground.get_child(ground.get_child_count() - 1) as Polygon2D
		if Native.has(layout):
			var bridge_ground := layout in Native.OVERPASS_IDS
			var suffix := "bridge_ground" if bridge_ground else "terrain"
			var expected := AssetIO.resolve_texture_path("res://assets/maps/yr/%s_%s.png" % [layout, suffix])
			ok = ok and surface != null and surface.texture != null and surface.texture.resource_path == expected
			ok = ok and ((ground.overpass != null) == bridge_ground)
		else:
			ok = surface != null and surface.texture == null and surface.material is ShaderMaterial
		print("MAP_SLOPE ", layout, " slopes=", slopes, " ok=", ok, " surface=", surface.texture.resource_path if surface != null and surface.texture != null else "procedural")
		failures += int(not ok)
		ground.free()
	print("MAP_SLOPE_TOTAL maps=", layouts.size(), " native=", native_count, " failures=", failures)
	get_tree().quit(int(failures != 0 or native_count != Native.IDS.size() + 6))
