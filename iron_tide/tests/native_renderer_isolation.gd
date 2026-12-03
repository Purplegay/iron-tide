extends Node

const Factory = preload("res://scripts/render/native_unit_model.gd")
const RA = "res://scripts/units/ra3_expansion_model.gd"
const GDI = "res://scripts/units/cnc4_unit_model.gd"

func _ready() -> void:
	var gdi := "--gdi" in OS.get_cmdline_user_args()
	var other := RA if gdi else GDI
	var data := {"cnc4_model": "fixture"}
	if not gdi: data["ra3_source"] = true
	if not gdi: data["ra3_angle"] = 0
	var model = Factory.new_for_data(data)
	var structure := Cnc4BuildingModel.new_for_data(data)
	var death = preload("res://scripts/render/native_death.gd").for_actor("C4GDI_TITAN" if gdi else "R3S_BEAR", not gdi)
	var side := "cnc4" if gdi else "ra3"
	var other_side := "ra3" if gdi else "cnc4"
	var ok: bool = model.get_script().resource_path == (GDI if gdi else RA)
	ok = ok and not ResourceLoader.has_cached(other)
	ok = ok and model.has_method("_attach_ra3_mode_3d_fx") == (not gdi)
	ok = ok and model.has_method("_update_cnc4_ability_3d_fx") == gdi
	ok = ok and structure.get_script().resource_path == "res://scripts/buildings/"+side+"_building_renderer.gd"
	ok = ok and structure.is_ra3_building() == (not gdi)
	ok = ok and death.get_script().resource_path == "res://scripts/render/"+side+"_death.gd"
	ok = ok and not ResourceLoader.has_cached("res://scripts/buildings/"+other_side+"_building_renderer.gd")
	ok = ok and not ResourceLoader.has_cached("res://scripts/render/"+other_side+"_death.gd")
	if gdi:
		ok = ok and is_equal_approx(death.initial, 0.75) and not death.stage_burn
	else:
		ok = ok and death.stage_burn and death.stage_sparks
	structure.free()
	print("RENDER_ISOLATION gdi=",gdi," other_cached=",ResourceLoader.has_cached(other)," ok=",ok)
	model.free()
	get_tree().quit(0 if ok else 1)
