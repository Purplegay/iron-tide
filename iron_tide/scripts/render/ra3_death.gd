extends "res://scripts/render/native_death.gd"

func _init(id: String) -> void:
	uses_stage_particles = true
	stage_burn = id in ["R3S_BEAR","R3S_CONS","R3S_FLAK","R3S_ENG","R3S_NAT"]
	stage_sparks = id == "R3S_BEAR"

func priorities(id: String, ctx: Dictionary) -> Array:
	return preload("res://scripts/render/ra3_infantry_death.gd").priorities(id, ctx)
