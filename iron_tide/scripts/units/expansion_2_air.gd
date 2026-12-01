extends RefCounted
const P=preload("res://scripts/rules/progression_parameters.gd")
const R=preload("res://scripts/units/expansion_rules.gd")
const KEY:="progression_v2"
const OBSERVE:="ps_low_observation"
const HOVER:="hover_sighting"
const AIR_UNITS := {"JUMPJET": true, "SHAD": true, "SCHP": true}
const EMPTY: Dictionary = {}

static func state(unit) -> Dictionary:
	return unit.special.get_or_add(KEY,{"side":unit.side})

static func observes(unit) -> bool:
	return AIR_UNITS.has(unit.unit_id) and not unit.passive.is_empty() and unit.passive.get("id")==OBSERVE

static func eligible(unit) -> bool:
	if not is_instance_valid(unit) or not AIR_UNITS.has(unit.unit_id):return false
	return R.active(unit) and (observes(unit) or (unit.unit_id=="JUMPJET" and R.talent_rank(unit,HOVER)>=0))

static func airborne(unit) -> bool:
	return unit.is_air_target() and unit.embarked_in==null and not unit.special.has("para_height")

static func still(unit) -> bool:
	return not unit._moving() and unit.position.distance_squared_to(unit.special.get(KEY,EMPTY).get("air_position",unit.position))<=.0001

static func tick(unit,dt:float) -> void:
	if not is_instance_valid(unit) or not AIR_UNITS.has(unit.unit_id) or not R.active(unit): return
	var obs: bool = not unit.passive.is_empty() and unit.passive.get("id") == OBSERVE
	var has_hover: bool = unit.unit_id == "JUMPJET" and R.talent_rank(unit, HOVER) >= 0
	if not obs and not has_hover: return
	var s := state(unit)
	var obs_prep := P.number("mechanic/air_observation", "observe_prepare")
	var hover_prep := P.number("mechanic/air_observation", "hover_prepare")
	var before := int(float(s.get("air_observe", 0)) >= obs_prep) + 2 * int(float(s.get("hover_age", 0)) >= hover_prep)
	if not airborne(unit):
		s.erase("air_observe"); s.erase("hover_age")
	else:
		if obs: s.air_observe = minf(obs_prep, float(s.get("air_observe", 0)) + dt)
		if has_hover:
			s.hover_age = minf(hover_prep, float(s.get("hover_age", 0)) + dt) if still(unit) else 0.0
	s.air_position = unit.position
	var after := int(float(s.get("air_observe", 0)) >= obs_prep) + 2 * int(float(s.get("hover_age", 0)) >= hover_prep)
	if before != after: unit.queue_redraw()

static func firing(unit) -> void:
	if not eligible(unit) or not observes(unit):return
	state(unit).air_observe=0.0;unit.queue_redraw()

static func hovering(unit) -> bool:
	if unit.unit_id != "JUMPJET": return false
	var s:Dictionary=unit.special.get(KEY,EMPTY)
	return R.talent_rank(unit,HOVER)>=0 and s.get("side",unit.side)==unit.side and airborne(unit) and still(unit) and float(s.get("hover_age",0))>=P.number("mechanic/air_observation","hover_prepare")-.000001

static func shot(unit,bonus:Dictionary) -> void:
	if hovering(unit):bonus.expansion_hover_damage=R.talent(unit,HOVER,"damage")

static func impact(target,source,amount:float,bonus:Dictionary) -> float:
	if not bonus.has("expansion_hover_damage") or bonus.get("expansion_extra",false) or bonus.get("equipment_secondary",false) or bonus.get("expansion_scatter",false):return amount
	if source is Projectile and source.target!=target:return amount
	return amount*(1.0+float(bonus.expansion_hover_damage))

static func sight(unit) -> float:
	if not eligible(unit) or not observes(unit) or not airborne(unit): return 0.0
	var s:Dictionary=unit.special.get(KEY,EMPTY)
	if s.get("side",unit.side)!=unit.side:return 0.0
	return R.value(unit,OBSERVE,"sight")*R.CELL if float(s.get("air_observe",0))>=P.number("mechanic/air_observation","observe_prepare")-.000001 else 0.0

static func entries(unit) -> Array:
	if not is_instance_valid(unit) or not AIR_UNITS.has(unit.unit_id) or not R.active(unit): return []
	var obs: bool = not unit.passive.is_empty() and unit.passive.get("id") == OBSERVE
	var has_hover: bool = unit.unit_id == "JUMPJET" and R.talent_rank(unit, HOVER) >= 0
	if not obs and not has_hover: return []
	if not airborne(unit): return []
	const V = preload("res://scripts/units/expansion_visual.gd")
	var s: Dictionary = unit.special.get(KEY, EMPTY)
	var same_side: bool = s.get("side", unit.side) == unit.side
	var out: Array = []
	if obs:
		var obs_prep := P.number("mechanic/air_observation", "observe_prepare")
		var obs_val := float(s.get("air_observe", 0))
		var active_sight := same_side and obs_val >= obs_prep - .000001 and R.value(unit, OBSERVE, "sight") > 0.0
		out.append(V.row("低空观察 · 视野增加" if active_sight else "低空观察 · 停火观察", maxf(0, obs_prep - obs_val), false, "sight"))
	if has_hover:
		var hover_prep := P.number("mechanic/air_observation", "hover_prepare")
		var hover_val := float(s.get("hover_age", 0))
		var active_hover := same_side and still(unit) and hover_val >= hover_prep - .000001
		out.append(V.row("悬停校枪 · 普通直击强化" if active_hover else "悬停校枪 · 静止校准", maxf(0, hover_prep - hover_val), false, "attack"))
	return out

static func draw(unit) -> void:
	if not is_instance_valid(unit) or not AIR_UNITS.has(unit.unit_id) or not R.active(unit): return
	if not airborne(unit): return
	var s: Dictionary = unit.special.get(KEY, EMPTY)
	if s.get("side", unit.side) != unit.side: return
	if not unit.passive.is_empty() and unit.passive.get("id") == OBSERVE:
		if float(s.get("air_observe", 0)) >= P.number("mechanic/air_observation", "observe_prepare") - .000001 and R.value(unit, OBSERVE, "sight") > 0.0:
			unit.draw_arc(Vector2(0, -unit._visual_lift()), unit.radius + 9, 0, TAU, 24, Color.CYAN, 1.2, true)
	if unit.unit_id == "JUMPJET" and R.talent_rank(unit, HOVER) >= 0 and still(unit) and float(s.get("hover_age", 0)) >= P.number("mechanic/air_observation", "hover_prepare") - .000001:
		unit.draw_arc(Vector2(0, -unit._visual_lift()), unit.radius + 4, 0, TAU, 20, Color.GOLD, 1.5, true)
