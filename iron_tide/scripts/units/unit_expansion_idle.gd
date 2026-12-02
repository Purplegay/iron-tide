extends RefCounted
const _COUNTERS = preload("res://scripts/world/battle_call_counters.gd")
## Conservative fast path for actors with bookkeeping only. Unknown state
## always falls back, so a newly attached effect is handled on the same tick.
const INERT_KEYS := {"arc_count": true, "shot_idle": true, "shot_origin": true,
	"rest": true, "scrap_idle": true, "scrap_drop": true, "volley": true, "prism_damage": true}
const INERT_KEY_LIST_8 := ["arc_count", "shot_idle", "shot_origin", "rest", "scrap_idle", "scrap_drop", "volley", "prism_damage"]
const INERT_KEY_LIST_6 := ["rest", "shot_origin", "volley", "arc_count", "prism_damage", "shot_idle"]
const INERT_KEY_LIST_4 := ["arc_count", "shot_idle", "scrap_drop", "scrap_idle"]
const Rules = preload("res://scripts/units/expansion_rules.gd")

static func is_inert(state: Dictionary) -> bool:
	var sz := state.size()
	if sz == 0: return true
	if sz > 8: return false
	if sz == 8: return state.has_all(INERT_KEY_LIST_8)
	if sz == 2:
		if state.has("arc_count") and state.has("shot_idle"): return true
	elif sz == 4:
		if state.has_all(INERT_KEY_LIST_4): return true
	elif sz == 6:
		if state.has_all(INERT_KEY_LIST_6): return true
	return INERT_KEYS.has_all(state.keys())

# Standalone callers still resolve the live state. The growth tick provides
# the value it just read, so the hot path does not repeat that lookup.
static func try_tick(unit: Unit, delta: float) -> bool:
	return try_tick_with_state(unit, delta, unit.special.get("progression_v1"))

static func try_tick_with_state(unit: Unit, delta: float, existing) -> bool:
	if not unit.passive.is_empty() and unit.passive.get("id") == "ps_spine_scrap": return false
	var is_ally := unit._is_ally
	if is_ally:
		# Every ordinary unit may have bookkeeping-only state. Hero/summon
		# handlers and autonomous talents must still run on the current tick.
		var sp: Dictionary = unit.special
		if not sp.is_empty() and (sp.has("academy_hero") or sp.has("expansion_temporary")): return false
		var uid: String = unit.unit_id
		if (uid == "MGTK" and Rules.talent_rank(unit, "mirage_afterheat") >= 0) or (uid == "TTNK" and Rules.talent_rank(unit, "ground_capacitor") >= 0): return false
	var state: Dictionary = existing if existing != null else unit.special.get_or_add("progression_v1", {})
	var sz := state.size()
	if sz == 2:
		if not (state.has("arc_count") and state.has("shot_idle")): return false
		if int(state.arc_count) != 0: state.arc_count = 0
		state.shot_idle = float(state.shot_idle) + delta
		unit._v1_inert_ref = state
		unit._v1_inert_sz = 2
		if is_ally and (unit.unit_id == "E1" or unit.unit_id == "GGI"):
			if _COUNTERS.owner != 0: _COUNTERS.iterations(78, 1)
		return true
	if sz > 8: return false
	if sz > 0:
		if float(state.get("prism_damage", 0.0)) != 0.0: return false
		if not ((sz == 8 and state.has_all(INERT_KEY_LIST_8)) or (sz == 4 and state.has_all(INERT_KEY_LIST_4)) or (sz == 6 and state.has_all(INERT_KEY_LIST_6)) or INERT_KEYS.has_all(state.keys())): return false
	# These are the only writes performed by Cards/Talents/Heroes.tick for
	# this state: no timed effects, no player talent, no autonomous scrap passive.
	if int(state.get("arc_count", 0)) != 0 or not state.has("arc_count"): state.arc_count = 0
	state.shot_idle = float(state.get("shot_idle", 0.0)) + delta
	unit._v1_inert_ref = state
	unit._v1_inert_sz = state.size()
	if is_ally and (unit.unit_id == "E1" or unit.unit_id == "GGI"):if _COUNTERS.owner != 0: _COUNTERS.iterations(78,1)
	return true
