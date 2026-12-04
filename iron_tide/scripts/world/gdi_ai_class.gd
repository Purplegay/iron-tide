extends RefCounted

const Progression = preload("res://scripts/rules/cnc4_progression.gd")
const Tactics = preload("res://scripts/world/skirmish_tactics.gd")
const COOLDOWN := 20.0
const GUARD_RADIUS := 480.0

static func tick(ai, delta: float) -> void:
	if not preload("res://scripts/world/cnc4_skirmish_ai.gd").can_switch_class(int(ai.difficulty)):
		return
	var state: Dictionary = ai.ai_state
	state.gdi_check_left = float(state.get("gdi_check_left",0.0)) - delta
	if state.gdi_check_left > 0.0: return
	state.gdi_check_left = 2.0
	state.erase("gdi_wait_queue")
	var world: Battle = ai.battle
	var base = Progression.find_crawler(world,ai.house_id)
	if not base is Building or not base.is_operational() or base.under_construction: return
	var home: String = state.get_or_add("gdi_home_class",base.building_id)
	var desired := home
	for unit in Tactics.visible_opponents(world,ai.house_id):
		if unit.embarked_in != null or unit.is_harvester: continue
		if base.position.distance_squared_to(unit.position) <= GUARD_RADIUS * GUARD_RADIUS:
			desired = "C4GDI_CRAWLER_DEF"
			break
		if unit.is_air_target(): desired = "C4GDI_CRAWLER_SUP"
	if desired == base.building_id: return
	# Finish paid orders before replacing the production line.
	if not base.production.is_empty():
		state.gdi_wait_queue = true
		return
	var replacement = world._place_building(desired,ai.house_id,base.position,true,false,false,int(base.special.get("cnc4_facing",-1)))
	if not is_instance_valid(replacement): return
	replacement.hp = replacement.max_hp * (base.hp / base.max_hp)
	var rally := world.rally_for(base)
	if rally.is_finite(): world._set_rally(replacement,rally)
	world._clear_rally(base)
	if world.selected_building == base: world.selected_building = null
	base._dead = true
	base.hp = 0.0
	world.buildings.erase(base)
	base.queue_free()
	world.invalidate_building_membership()
	world.clear_ai_decision_cache()
	world._refresh_pathing()
	state.gdi_check_left = COOLDOWN
