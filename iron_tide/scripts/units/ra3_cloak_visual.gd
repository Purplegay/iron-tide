extends RefCounted
## Owner presentation for broadcast invisibility; gameplay remains field_conceals.
## SDK: GameObject opacity 0.4..0.9, UnitAISettings cycle 60 frames at 30 Hz,
## InvisibilityBroadcastUpdate refresh 0.2s. The cosine interpolation is an
## adapter, not a claim about the closed-source engine's interpolation curve.
const STATE := &"ra3_cloak_visual"
const PERIOD := 60.0 / 30.0
const UPDATE_PERIOD := 0.2
static var _active_ids: Dictionary = {}

static func has_visual(unit) -> bool:
	return not _active_ids.is_empty() and _active_ids.has(unit.get_instance_id()) and unit.has_meta(STATE)

static func eligible(unit) -> bool:
	return unit is Unit and unit.side == "ally" and AlliedAbilities.alive(unit) \
		and unit.embarked_in == null and not unit.is_air_target() \
		and float(unit.special.get("reveal", 0.0)) <= 0.0 and not Ra3Mirage.field_active(unit)

static func tick(unit, delta: float) -> void:
	if not unit is Unit: return
	if not Ra3Mirage.has_sources(unit.get_tree()) or not eligible(unit):
		if unit.has_meta(STATE):
			unit.remove_meta(STATE)
			unit.queue_redraw()
		_active_ids.erase(unit.get_instance_id())
		return
	var state: Dictionary = unit.get_meta(STATE, {"check_left": 0.0, "covered": false, "phase": 0.0})
	if state.covered:
		state.phase = fposmod(float(state.phase) + delta, PERIOD)
	state.check_left -= delta
	if state.check_left <= 0.0:
		state.check_left = UPDATE_PERIOD
		var covered := Ra3Mirage.field_conceals(unit, "enemy")
		if covered != state.covered:
			state.phase = 0.0
			unit.queue_redraw()
		state.covered = covered
	if state.covered:
		unit.queue_redraw()
	unit.set_meta(STATE, state)
	_active_ids[unit.get_instance_id()] = true

static func opacity(unit) -> float:
	var s: Dictionary = unit.special
	if not s.is_empty():
		if s.size() == 1:
			var v1 = s.get("progression_v1")
			if v1 != null:
				if float(v1.get("dive_cloak", 0)) > 0: return 0.32
			else:
				if unit.unit_id == "GHOST" and s.has("progression_v2") and preload("res://scripts/units/expansion_2_infiltration.gd").hidden(unit): return 0.32
				if s.has("echo_cloaked"): return 0.32
		else:
			if unit.unit_id == "GHOST" and s.has("progression_v2") and preload("res://scripts/units/expansion_2_infiltration.gd").hidden(unit): return 0.32
			if s.has("echo_cloaked"): return 0.32
			var v1 = s.get("progression_v1")
			if v1 != null and float(v1.get("dive_cloak", 0)) > 0: return 0.32
	if _active_ids.is_empty() or not has_visual(unit) or not eligible(unit): return 1.0
	var state: Dictionary = unit.get_meta(STATE, {})
	if not state.get("covered", false): return 1.0
	return 0.65 + 0.25 * cos(float(state.phase) * TAU / PERIOD)
