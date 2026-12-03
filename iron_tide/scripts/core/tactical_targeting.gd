extends RefCounted
## Independent local target policy. Callers retain visibility/domain/order authority.
## Scores are preferences, not damage changes or predictions of guaranteed kills.

const OUTSIDE_RANGE_PENALTY := 16.0
# Mobile targets: effectiveness <= 4, volley <= 4, wound <= 0.6,
# current <= 0.5, and no structure bonus. Round the ceiling up for safety.
const OUTSIDE_RANGE_SCORE_CEILING := 10.0 - OUTSIDE_RANGE_PENALTY

static func score(shooter, target, weapon: Dictionary, current) -> float:
	return score_at_distance(shooter, target, weapon, current, shooter.global_position.distance_to(target.global_position))

# Score a mind-control victim for Mastermind: prioritize expensive, healthy,
# armed, armored/veteran units over cheap cannon fodder or near-dead targets.
# Returns a value in [0.0, 9.2] so in-range scores stay <= 10.0 and preserve
# OUTSIDE_RANGE_SCORE_CEILING pruning invariants.
static func mastermind_target_value(target) -> float:
	if not (target is Unit):
		return 0.0
	var tu: Unit = target
	var cost: float = float(tu.data.get("cost", 0.0))
	if cost <= 0.0:
		cost = float(tu.max_hp) * 2.0
	var cost_score := clampf(cost / 1800.0, 0.0, 1.0) * 4.2
	var chassis_score := 0.0 if tu.is_infantry else 1.8
	var thp := float(tu.hp)
	var hp_ratio := clampf(thp / maxf(1.0, float(tu.max_hp)), 0.0, 1.0)
	var hp_bulk := clampf(thp / 800.0, 0.0, 1.0)
	var health_score := 0.9 * hp_ratio + 0.9 * hp_bulk
	var armed: bool = (not tu.is_harvester) and (not tu.weapon.is_empty() or not tu.data.get("anti_air_weapon", {}).is_empty())
	var combat_score := (0.8 if armed else 0.0) + clampf(float(tu.veteran_level), 0.0, 2.0) * 0.3
	return cost_score + chassis_score + health_score + combat_score

static func _score_mastermind_at_distance(shooter, target, current, distance: float) -> float:
	var s_range := maxf(1.0, float(shooter.attack_range))
	var result := mastermind_target_value(target)
	result -= 0.4 * clampf(distance / s_range, 0.0, 2.0)
	if distance > s_range:
		result -= OUTSIDE_RANGE_PENALTY
	if target == current:
		result += 0.35
	return result

# Keep the measured distance query-local; no per-actor cache or invalidation.
static func score_at_distance(shooter, target, weapon: Dictionary, current, distance: float) -> float:
	if distance < float(weapon.get("min_range", 0.0)):
		return -INF
	if shooter is Unit and (shooter as Unit).unit_id == "MIND" and target is Unit:
		return _score_mastermind_at_distance(shooter, target, current, distance)
	var t_armor: String
	var t_ra2: String
	var t_bonuses
	var is_bldg := false
	if target is Unit:
		var tu: Unit = target
		t_armor = tu.armor
		t_ra2 = tu.ra2_armor
		t_bonuses = tu.bonuses
	elif target is Building:
		var tb: Building = target
		t_armor = tb.armor
		t_ra2 = tb.ra2_armor
		t_bonuses = tb.bonuses
		is_bldg = true
	else:
		var armor = target.get("ra2_armor")
		t_armor = str(target.get("armor"))
		t_ra2 = "" if armor == null else str(armor)
		t_bonuses = target.get("bonuses")
	var damage := CombatMath.full_damage(weapon, t_armor, shooter.bonuses, t_bonuses, t_ra2, 0.0, target)
	if damage <= 0.0:
		return -INF
	var effectiveness := clampf(damage / maxf(1.0, float(weapon.get("damage", 0.0))), 0.0, 4.0)
	var volley := damage * maxi(1, int(weapon.get("burst", 1)))
	var thp := float(target.hp)
	var volleys := maxf(1.0, ceil(thp / maxf(0.01, volley)))
	var wounded := 1.0 - clampf(thp / maxf(1.0, float(target.max_hp)), 0.0, 1.0)
	var s_range := float(shooter.attack_range)
	var result := 2.0 * sqrt(effectiveness) + 4.0 / volleys + 0.6 * wounded
	result -= 0.5 * distance / maxf(1.0, s_range)
	# A shootable target always beats a target which would need pursuit.
	if distance > s_range:
		result -= OUTSIDE_RANGE_PENALTY
	elif is_bldg and shooter is Unit:
		var su: Unit = shooter
		if not su._is_ally and (su._side_slot == BattleRequest.SLOT_ENEMY or BattleRequest.house_teams.has(su.side)):
			result += 2.0
	if target == current:
		result += 0.5
	return result
