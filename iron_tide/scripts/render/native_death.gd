extends RefCounted
## One presentation profile per detached actor. Timing and scale are independent of simulation.
var initial := 0.58
var secondary := 0.60
var final_blast := 1.15
var wreck := 0.95
var air_blast := 1.35
var air_wreck := 0.95
var collapse_time := 0.85
var collapse_start := 1.05
var collapse_end := 1.55
var collapse_debris := 1.05
var infantry := false
var uses_stage_particles := false
var stage_burn := false
var stage_sparks := false
var debris := "debris_medium_col"
var extra_debris := ""

static func for_actor(id: String, from_ra3: bool):
	var path := "res://scripts/render/ra3_death.gd" if from_ra3 else "res://scripts/render/cnc4_death.gd"
	return load(path).new(id)

func scatter(layer: Node, pos: Vector2, heading: float, scale_factor: float, tint: Color) -> void:
	preload("res://scripts/render/native_debris.gd").spawn_profile(layer, debris, pos, heading, scale_factor, tint)

func priorities(_id: String, _ctx: Dictionary) -> Array:
	return []
