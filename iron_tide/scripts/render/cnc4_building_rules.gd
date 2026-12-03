extends RefCounted

static func initial_tier(actor: Building, crawler: bool) -> int:
	if crawler: return Cnc4Progression.tech_tier(actor.battle, actor.side)
	return 2 if upgraded(actor) else 1

static func upgraded(actor: Building) -> bool:
	return Cnc4GdiAbilities.is_structure_upgraded(actor)

static func shield_fraction(actor: Building) -> float:
	return Cnc4GdiAbilities.shield_frac(actor)

static func land(pos: Vector2, kind: String) -> void:
	Cnc4GdiFx.spawn_crawler_land_fx(pos, kind)

static func build_effect(actor: Building, step: float) -> void:
	Cnc4GdiFx.tick_crawler_build_fx(actor, actor.global_position, actor.radius, step)

static func burrow_dust(pos: Vector2, radius: float) -> void:
	Cnc4GdiFx.spawn_burrow_dust_fx(pos, radius)

static func tick_building_ambient(actor: Building, step: float, exhaust_pts: Array) -> void:
	if actor.building_id == "C4GDI_CRAWLER_SUP":
		Cnc4GdiFx.tick_hover_and_thruster_fx(actor, step, exhaust_pts)
	elif actor.building_id == "C4GDI_ION_CANNON":
		Cnc4GdiFx.tick_ion_cannon_building_fx(actor, step)

static func crawler(id: String) -> bool:
	return id in ["C4GDI_CRAWLER", "C4GDI_CRAWLER_DEF", "C4GDI_CRAWLER_SUP"]
