extends Node
const Maps = preload("res://scripts/world/native_maps.gd")

func _ready() -> void:
	var service := PathService.new()
	var checks := 0
	var failures := 0
	for id in ["yr_isleland", "yr_crctbrd", "yr_isleland"]:
		service.native_map_id = id
		var expected := Maps.data(id)
		checks += 2
		failures += int(not is_same(service.native_terrain_row(), expected))
		failures += int(not is_same(service.native_terrain_row(), expected))
	service.free()
	print("TERRAIN_ROW checks=", checks, " failed=", failures)
	get_tree().quit(0 if failures == 0 else 1)