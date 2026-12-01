extends RefCounted
## AI contact policy. Passive target acquisition alone does not occupy a unit.
const RESUME := "ai_pursuit_resume"

static func begin_ground_pursuit(unit: Unit) -> void:
	if BattleRequest.is_ai_house(unit.side) and unit.has_move_order and not unit.special.has(RESUME):
		unit.special[RESUME]={"goal":unit.move_target,"advance":unit.attack_move}

static func resume_route(unit: Unit) -> void:
	if not unit.special.has(RESUME): return
	var target = unit.special.get("retaliation_target")
	if unit._can_pursue_attacker(target,unit.attack_range): return
	var saved:Dictionary=unit.special[RESUME]
	unit.special.erase(RESUME)
	unit.order_move(saved.goal,saved.advance)

static func visible_enemy(unit: Unit, target) -> bool:
	if not AlliedAbilities.alive(target) or BattleRequest.friendly(unit.side,target.side): return false
	var world := unit._battle_world()
	return world!=null and world.actor_visible_to_slot(unit._side_slot,unit.side,target) and unit.attack_domain_valid(target)

static func air_pursuit(unit: Unit, target, validated_contact := false) -> bool:
	if not unit.is_air or unit.logistics.ammo_max>0 or not BattleRequest.is_ai_house(unit.side): return false
	if unit.hold_position or unit.repairing or unit.embarked_in!=null or unit.special.has("action"): return false
	if unit.fire_stance!="free" and not unit.attack_move: return false
	if unit.has_move_order and not unit.attack_move: return false
	if not unit.order_queue.is_empty() or unit.special.has("finished_attack_route"): return false
	if (not validated_contact and not AlliedAbilities.alive(target)) or unit.position.distance_to(target.position)>maxf(unit.sight,unit.attack_range): return false
	# Flight just checked life, automatic targeting and its own weapon domain.
	# Pursuit additionally requires raw visibility (no viewer/tracking exception).
	if validated_contact:
		if BattleRequest.friendly(unit.side,target.side): return false
		var world := unit._battle_world()
		return world!=null and world.actor_visible_to_slot(unit._side_slot,unit.side,target)
	return unit._automatic_target_allowed(target) and visible_enemy(unit,target)

## Area Guard is a mission, not passive Guard or the player's stand-ground order.
static func area_guard_active(unit: Unit) -> bool:
	if not unit.special.has("campaign_area_guard"): return false
	if unit.side != "enemy" and not (unit.special.has("yr_flak_post") and BattleRequest.is_ai_house(unit.side)): return false
	if unit.hold_position or unit.fire_stance != "free": return false
	if unit.has_move_order or unit.attack_ordered or unit.attack_move or unit.patrolling or not unit.order_queue.is_empty(): return false
	if unit._deployed or unit.repairing or unit.embarked_in != null or unit.is_harvester or unit.is_air or unit.weapon.is_empty(): return false
	return not unit.special.has("action") and not unit.special.has("finished_attack_route")

## Retail rules distinguish the longer Area Guard scan from Guard and provide
## per-type GuardRange. The radius formula is from the ts-ra2 reference, not
## a measured retail pursuit cap. Reuse the scan zone as a bounded post leash.
static func area_guard_radius(unit: Unit, reach: float) -> float:
	if is_inf(reach): return 15.0 * Ra2Damage.PX_PER_CELL
	var raw := preload("res://scripts/core/yr_death_rules.gd").type_data(unit.unit_id)
	var cells := maxf(reach / Ra2Damage.PX_PER_CELL, float(raw.get("guardrange", 0.0)))
	return clampf(2.0 * cells - 1.0, 0.0, 15.0) * Ra2Damage.PX_PER_CELL

static func area_guard_contains(unit: Unit, post: Vector2, target, radius: float) -> bool:
	var point: Vector2 = target.closest_footprint_point(post) if target is Building and not unit.is_naval else target.global_position
	return post.distance_squared_to(point) <= radius * radius

## Caller has already checked the mission, and resolved weapon reach/domain.
static func area_guard(unit: Unit, target, reach: float, distance: float, delta: float) -> bool:
	var post: Vector2 = unit.special.campaign_area_guard
	if AlliedAbilities.alive(target) and reach > 0.0:
		var limit := area_guard_radius(unit, reach)
		if post.distance_squared_to(unit.global_position) <= limit * limit and area_guard_contains(unit, post, target, limit):
			var world := unit._battle_world()
			if world != null and not BattleRequest.friendly(unit.side, target.side) and world.actor_visible_to_slot(unit._side_slot, unit.side, target):
				if distance <= reach: return false # Normal firing, including minimum range.
				if unit._chase_goal == post: unit._chase_goal = Vector2.INF
				unit._chase_target(unit._attack_approach(target), delta, true)
				unit._face_if_moving()
				unit._move_water_safe()
				return true
	if unit.attack_target != null:
		unit.attack_target = null
		unit._cancel_burst()
	if unit.global_position.distance_squared_to(post) > Unit.ARRIVE_EPS * Unit.ARRIVE_EPS:
		if unit._chase_goal != post: unit._chase_goal = Vector2.INF
		unit._chase_target(post, delta, true)
		unit._face_if_moving()
		unit._move_water_safe()
		return true
	unit._chase_goal = Vector2.INF
	unit.velocity = Vector2.ZERO
	return true

static func busy(unit: Unit) -> bool:
	if unit.unit_id == "DISK" and preload("res://scripts/units/disk_drain.gd").is_draining(unit, unit._battle_world()):
		return true
	var target = unit.attack_target
	if not AlliedAbilities.alive(target): return false
	if unit.attack_ordered: return true
	if unit.fire_stance=="none" or not unit._automatic_target_allowed(target): return false
	if not visible_enemy(unit,target): return false
	var reach := OpenTopped.command_range(unit,target)
	var distance := CommandoCombat.distance_to(unit,target)
	return (distance>=unit.min_range and distance<=reach) or unit._can_pursue_attacker(target,reach) or air_pursuit(unit,target)
