extends RefCounted

static func stage(charge:float,thresholds:Array) -> int:
	return 2 if charge>=thresholds[1] else (1 if charge>=thresholds[0] else 0)

# Retail HVA supplies two barrel poses. The playback rate increases with gun stage.
static func spin(actor,dt:float,charge:float,thresholds:Array) -> int:
	if charge<=0:
		actor.special.erase("barrel_phase")
		return 0
	var fps:=BattleClock.RULE_TICKS_PER_SECOND*(1+stage(charge,thresholds))
	var phase:=fposmod(float(actor.special.get("barrel_phase",0.0))+dt*fps,2.0)
	actor.special.barrel_phase=phase
	return floori(phase)

static func frame(unit) -> int:
	if unit._ra2_tur.is_empty(): return 0
	var facings: int = maxi(1, int(unit._ra2_tur.get("facings", 32)))
	var facing: int = unit._sprite_facing(unit._ra2_tur, unit.turret_angle)
	var poses: int = maxi(1, int(unit._ra2_tur.get("poses", 1)))
	var raw_count: int = int(unit._ra2_tur.get("count", 0))
	var count: int = raw_count if raw_count > 0 else facings * poses
	var idx: int = facing + int(unit.special.get("barrel_phase", 0)) * facings
	return idx if idx < count else facing % count

static func bunker_rect(site, unit, art: Dictionary = {}) -> Rect2:
	if art.is_empty(): art = unit._ra2
	var base := RA2Art.draw_rect(site._ra2, site.radius, site.body_anchor_frames(site._body_damage_frame())).position
	var wall := RA2Art.art("NATBNK_B")
	var foot := RA2Art.anchor(wall, [0])
	# Half of the 2x2 foundation's projected depth, from its front edge to its centre.
	var dock := base + foot - Vector2(0, 30)
	var fsize := RA2Art.frame_size(art) * Unit.RA2_SPRITE_SCALE
	var origins: Array = unit._weapon_art.get("origins", [])
	var idx: int = frame(unit) if not unit._ra2_tur.is_empty() else 0
	if not origins.is_empty() and idx >= 0 and idx < origins.size():
		var origin: Array = origins[idx]
		return Rect2(dock - Vector2(origin[0], origin[1]) * Unit.RA2_SPRITE_SCALE, fsize)
	return Rect2(dock - fsize * 0.5, fsize)

static func draw_bunker_vehicle(site, turret: bool) -> void:
	var occupants: Array = site.special.get("occupants", [])
	if occupants.is_empty(): return
	var unit = occupants[0]
	if not AlliedAbilities.alive(unit) or unit.embarked_in != site: return
	var art: Dictionary = unit._ra2_tur if turret else unit._ra2
	if art.is_empty(): return
	var index: int = frame(unit) if turret else int(unit._sprite_facing(art, unit.hull_angle))
	RA2Art.draw_sprite(site, art, bunker_rect(site, unit, art), RA2Art.src_rect(art, index), RA2Art.sprite_grade(art))

static func aim_in_bunker(unit, target, dt: float) -> bool:
	var angle: float = unit.global_position.angle_to_point(target.global_position)
	unit.turret_angle = rotate_toward(unit.turret_angle, angle, unit.turn_rate_rad() * dt)
	unit.aim_dir = Vector2.from_angle(unit.turret_angle)
	unit.embarked_in.queue_redraw()
	return absf(angle_difference(unit.turret_angle, angle)) <= deg_to_rad(2)
