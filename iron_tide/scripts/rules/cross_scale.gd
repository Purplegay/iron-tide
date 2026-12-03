class_name CrossScale
extends RefCounted
## Cross-era visual & collision alignment helper.
## - Visual scales (cnc4_scale / cnc4_frame_size) always apply so C&C4 / RA3 models
##   match RA2 proportions and fit their BUILD_GRID (40px) footprints cleanly.
## - Collision radii preserve each era's native radius in pure same-era battles
##   (e.g. C&C4 vs C&C4, RA3 vs RA3) and switch to RA2-aligned `cross_radius`
##   when multiple eras fight together in the same match.

static func era_of_data(d: Dictionary) -> String:
	if d.is_empty():
		return "ra2"
	var id := str(d.get("id", ""))
	var fac := str(d.get("faction", "")).to_lower()
	if id.begins_with("C4") or fac in ["gdi", "nod"]:
		return "cnc4"
	if id.begins_with("R3") or fac.begins_with("ra3") or d.has("soviet_ra3") or d.has("ra3_angle") or str(d.get("expansion", "")).begins_with("ra3"):
		return "ra3"
	if d.has("cnc4_model"):
		return "cnc4"
	return "ra2"

static func era_of_country(country: String) -> String:
	var c := country.strip_edges()
	if c == "GDI" or c == "Nod" or c.begins_with("C4"):
		return "cnc4"
	if c.begins_with("RA3"):
		return "ra3"
	return "ra2"

static func era_of_faction(fac: String) -> String:
	var f := fac.strip_edges().to_lower()
	if f in ["gdi", "nod"] or f.begins_with("cnc4"):
		return "cnc4"
	if f.begins_with("ra3"):
		return "ra3"
	return "ra2"

static func _collect_battle_eras(battle) -> Array[String]:
	var eras: Array[String] = []
	var add_era := func(e: String) -> void:
		if not e.is_empty() and not eras.has(e):
			eras.append(e)
	if battle != null:
		var countries_var = battle.get("_countries")
		if countries_var is Dictionary and not (countries_var as Dictionary).is_empty():
			for v in (countries_var as Dictionary).values():
				add_era.call(era_of_country(str(v)))
		if eras.is_empty() and battle.has_method("roster_faction"):
			add_era.call(era_of_faction(str(battle.roster_faction("ally"))))
			if battle.has_method("house_faction"):
				add_era.call(era_of_faction(str(battle.house_faction("enemy"))))
	if eras.is_empty() and BattleRequest.skirmish:
		var cfg: Dictionary = BattleRequest.skirmish_config
		var rows: Array = cfg.get("houses", [])
		if not rows.is_empty():
			for r in rows:
				if r is Dictionary:
					add_era.call(era_of_country(str((r as Dictionary).get("country", ""))))
		else:
			if cfg.has("player_country"):
				add_era.call(era_of_country(str(cfg.get("player_country", ""))))
			if cfg.has("enemy_country"):
				add_era.call(era_of_country(str(cfg.get("enemy_country", ""))))
	return eras

static func is_cross_era_for(d: Dictionary, battle = null) -> bool:
	var my_era := era_of_data(d)
	if my_era == "ra2":
		return false
	var eras := _collect_battle_eras(battle)
	if eras.is_empty():
		return false
	for e in eras:
		if e != my_era:
			return true
	return false

static func effective_radius(d: Dictionary, battle = null, fallback: float = 8.0) -> float:
	var native_r := float(d.get("radius", fallback))
	if not d.has("cross_radius"):
		return native_r
	if is_cross_era_for(d, battle):
		return float(d.get("cross_radius", native_r))
	return native_r
