class_name Cnc4Wreck3D
extends "res://scripts/render/native_debris.gd"

static func profile_for(actor_id: String) -> String:
	match actor_id:
		"C4GDI_CRAWLER", "C4GDI_MCV", "C4GDI_CRAWLER_DEF", "C4GDI_MCV_DEF":
			return "crawler_b_col"
		"C4GDI_CRAWLER_SUP", "C4GDI_MCV_SUP", \
		"C4GDI_MAMMOTH", "C4GDI_MASTODON", "C4GDI_REFRACTOR", \
		"C4GDI_KODIAK", "C4GDI_ARCHANGEL", "C4GDI_JUGGERNAUT", "C4GDI_RHINO", \
		"C4GDI_ION_CANNON", "C4GDI_CRYSTAL_SHIELD", "C4GDI_SKYSTRIKE", "C4GDI_FOCUS", "C4GDI_FALCON", "C4GDI_TUNNEL":
			return "debris_large_col"
		"C4GDI_ORCA", "C4GDI_BULLDOG", "C4GDI_TALON", "C4GDI_STRIKER", \
		"C4GDI_WOLF", "C4GDI_HURRICANE", "C4GDI_SPANNER", "C4GDI_PALADIN", \
		"C4GDI_ARMADILLO", "C4GDI_SHEPPARD", "C4GDI_SPARTAN":
			return "debris_small_col"
		_:
			return "debris_medium_col"

static func spawn(host: Node, actor_id: String, world_pos: Vector2, heading: float, scale_mul := 1.0, col := Color(0.32, 0.34, 0.36)) -> Node2D:
	return spawn_profile(host, profile_for(actor_id), world_pos, heading, scale_mul, col)
