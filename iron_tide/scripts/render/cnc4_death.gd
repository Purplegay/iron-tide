extends "res://scripts/render/native_death.gd"

func _init(id: String) -> void:
	infantry = id in ["C4GDI_TROOPER", "C4GDI_COMMANDO"]
	if id in ["C4GDI_CRAWLER", "C4GDI_CRAWLER_DEF", "C4GDI_CRAWLER_SUP"]:
		collapse_time = 1.35
		collapse_start = 1.45
		collapse_end = 2.35
		collapse_debris = 1.40
		extra_debris = "debris_large_col" if id in ["C4GDI_CRAWLER", "C4GDI_CRAWLER_DEF"] else ""
	elif id in ["C4GDI_ION_CANNON", "C4GDI_CRYSTAL_SHIELD", "C4GDI_TUNNEL"]:
		collapse_time = 1.15
		collapse_start = 1.25
		collapse_end = 1.95
		collapse_debris = 1.25
		extra_debris = "debris_medium_col"
	elif id in ["C4GDI_SKYSTRIKE", "C4GDI_FOCUS", "C4GDI_MINING_STATION"]:
		collapse_time = 1.05
		collapse_start = 1.15
		collapse_end = 1.75
		collapse_debris = 1.15
	debris = Cnc4Wreck3D.profile_for(id)
	if id in ["C4GDI_MCV", "C4GDI_MCV_DEF", "C4GDI_MCV_SUP"]:
		initial = 1.25
		secondary = 1.05
		final_blast = 2.05
		wreck = 1.35
	elif id in ["C4GDI_MAMMOTH", "C4GDI_MASTODON", "C4GDI_REFRACTOR", "C4GDI_KODIAK", "C4GDI_ARCHANGEL", "C4GDI_JUGGERNAUT", "C4GDI_RHINO", "C4GDI_THUNDERHEAD", "C4GDI_CONDUCTOR"]:
		initial = 0.95
		secondary = 0.85
		final_blast = 1.65
		wreck = 1.18
	elif id == "C4GDI_TITAN":
		initial = 0.75
		secondary = 0.65
		final_blast = 1.45
		wreck = 1.05
	elif id in ["C4GDI_BULLDOG", "C4GDI_TALON", "C4GDI_STRIKER", "C4GDI_WOLF", "C4GDI_ARMADILLO", "C4GDI_SHEPPARD", "C4GDI_SPARTAN", "C4GDI_SPANNER", "C4GDI_HURRICANE", "C4GDI_PALADIN", "C4GDI_FIREHAWK"]:
		initial = 0.48
		secondary = 0.48
		final_blast = 0.9
		wreck = 0.82
	if id in ["C4GDI_MCV_SUP", "C4GDI_KODIAK", "C4GDI_ARCHANGEL"]:
		air_blast = 2.20
		air_wreck = 1.35
	elif id in ["C4GDI_HAMMERHEAD", "C4GDI_THUNDERHEAD", "C4GDI_FIREHAWK"]:
		air_blast = 1.55
