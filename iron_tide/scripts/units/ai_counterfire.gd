extends RefCounted
## Local, O(1) reaction to a real hit. Never issues a route or touches player orders.
const RESUME := "ai_counterfire_resume"

static func update(unit: Unit) -> bool:
	if unit._is_ally or (unit._side_slot != BattleRequest.SLOT_ENEMY and not BattleRequest.house_teams.has(unit.side)): return false
	var sp: Dictionary = unit.special
	var has_resume := not sp.is_empty() and sp.has(RESUME)
	if unit._return_timer <= 0.0 and not has_resume: return false
	var target = sp.get("retaliation_target") if not sp.is_empty() else null
	var valid: bool = unit._return_timer > 0.0 and target != null and is_instance_valid(target) and not target._dead and target.hp > 0.0 and not target.is_queued_for_deletion()
	valid = valid and not unit.is_harvester and not unit.repairing and unit.embarked_in == null and not unit.is_air and unit.logistics.ammo_max == 0
	valid = valid and unit._fire_stance_id != Unit.FireStanceId.NONE and not sp.has("action") and not unit.weapon.is_empty()
	if valid:
		if BattleRequest.friendly(unit.side, target.side):
			valid = false
		else:
			# Reject distant attackers before visibility/domain work. These queries
			# are read-only; order restoration below still runs for every rejection.
			var distance := CommandoCombat.distance_to(unit, target)
			valid = distance >= unit.min_range and distance <= OpenTopped.command_range(unit, target)
	if valid:
		var world := unit._battle_world()
		valid = world != null and world.actor_visible_to_slot(unit._side_slot, unit.side, target) and unit.attack_domain_valid(target)
	if valid and unit._burst_left > 0 and unit._burst_target != target: return false
	if not valid:
		if has_resume:
			var previous: Dictionary = sp[RESUME]
			sp.erase(RESUME)
			unit.attack_target = previous.target if AlliedAbilities.alive(previous.target) else null
			unit.attack_ordered = previous.ordered and unit.attack_target != null
		return false
	if not has_resume:
		sp[RESUME] = {"target": unit.attack_target, "ordered": unit.attack_ordered}
	unit.attack_target = target
	unit.attack_ordered = false
	return true
