extends RefCounted
const Shift = preload("res://scripts/world/chronoshift.gd")
const Ops = preload("res://scripts/world/skirmish_operations.gd")
const NavalContact = preload("res://scripts/units/naval_contact.gd")
const SovietSpecials = preload("res://scripts/units/soviet_specials.gd")

const VACUUM_MIN_SCORE := 600.0

static func consider(ai, launcher, visible: Array) -> void:
	var world = ai.battle
	match launcher.sw_type():
		"VacuumBomb":
			var aim := choose_vacuum_target(ai, launcher, visible)
			if aim.is_finite():
				launcher.fire_superweapon(aim)
		"AmerParaDrop", "ParaDrop":
			for target in visible:
				if not target is Building or target.data.get("tags",[]).has("civilian"): continue
				for i in 8:
					var at: Vector2 = target.position + Vector2.from_angle(i * TAU / 8.0) * 230
					if world.position_visible_to(ai.house_id, at) and launcher.fire_superweapon(at): return
		"GeneticConverter":
			var mutator_r: float = preload("res://scripts/world/yuri_support.gd").MUTATOR_RADIUS
			var best_point := Vector2.INF
			var best_score := 0.0
			for target in visible:
				if not target is Unit or target.embarked_in != null or not AlliedAbilities.infantry(target) or target.unit_id == "BRUTE": continue
				if target.special.get("expedition_mission_unit", false): continue
				var pt: Vector2 = target.position
				var score := 0.0
				for other in visible:
					if not other is Unit or other.embarked_in != null or not AlliedAbilities.infantry(other) or other.unit_id == "BRUTE": continue
					if other.special.get("expedition_mission_unit", false): continue
					if pt.distance_to(other.position) <= mutator_r:
						score += float(other.data.get("cost", 200))
				for own in world.units:
					if not world.actor_alive(own) or own.embarked_in != null or not BattleRequest.friendly(own.side, ai.house_id) or not AlliedAbilities.infantry(own): continue
					if pt.distance_to(own.position) <= mutator_r:
						if own.unit_id == "BRUTE":
							if own.hp < own.max_hp * 0.7: score += 100.0
						else:
							score -= float(own.data.get("cost", 200)) * 2.0
				if score > best_score:
					best_score = score
					best_point = pt
			if best_point.is_finite() and best_score >= 400.0:
				launcher.fire_superweapon(best_point)
		"PsychicDominator":
			var ys = preload("res://scripts/world/yuri_support.gd")
			var mind_r: float = ys.DOMINATOR_MIND_RADIUS
			var blast_r: float = ys.DOMINATOR_BLAST_RADIUS
			var best_point := Vector2.INF
			var best_score := 0.0
			for target in visible:
				if target is Unit and (target.is_air or target.embarked_in != null): continue
				var pt: Vector2 = target.position
				var score := 0.0
				for other in visible:
					var d: float = pt.distance_to(other.position)
					if d > blast_r: continue
					var cost := float(other.data.get("cost", 200))
					if other is Unit:
						if other.is_air or other.embarked_in != null or other.special.get("expedition_mission_unit", false): continue
						if d <= mind_r and not AlliedAbilities.flag(other, "ImmuneToPsionics"):
							score += cost * 2.0
						else:
							score += cost * 0.5
					elif other is Building:
						var dmg := Ra2Damage.target_damage(1000.0, "DominatorWH", other, d)
						score += cost * clampf(dmg / maxf(1.0, other.max_hp), 0.0, 1.0)
				for own in world.buildings:
					if not world.actor_alive(own) or not BattleRequest.friendly(own.side, ai.house_id): continue
					var d: float = pt.distance_to(own.position)
					if d <= blast_r:
						var dmg := Ra2Damage.target_damage(1000.0, "DominatorWH", own, d)
						score -= float(own.data.get("cost", 400)) * clampf(dmg / maxf(1.0, own.max_hp), 0.0, 1.0) * 2.5
				if score > best_score:
					best_score = score
					best_point = pt
			if best_point.is_finite() and best_score >= 600.0:
				launcher.fire_superweapon(best_point)
		"SpyPlane", "PsychicReveal":
			if world.fog == null: return
			var goal:Vector2=ai.objective()
			for point in [goal, world.allied_state.get("oil_mid_point",goal), (goal+ai.base_center)*0.5]:
				if not world.position_visible_to(ai.house_id, point):
					launcher.fire_superweapon(point)
					return
		"ForceShield":
			for site in world.buildings:
				if not world.actor_alive(site) or site.side != ai.house_id or site.under_construction: continue
				if not (site.is_hq or site.is_refinery() or not site.buildable.is_empty() or not site.superweapon.is_empty()): continue
				if site.hp >= site.max_hp * 0.75 or site.special.has("force_shield_left") or site.special.has("iron_left"): continue
				if visible.any(func(attacker): return attacker.attack_target == site):
					launcher.fire_superweapon(site.position)
					return
		"ChronoSphere":
			send_armour(ai, launcher, visible)

static func send_armour(ai, launcher, visible: Array) -> void:
	var world = ai.battle
	for target in visible:
		if not target is Building or target.data.get("tags", []).has("civilian"): continue
		for tank in world.units:
			if tank.special.has("yr_skirmish_team") or not armour(world, tank,ai.house_id) or tank.position.distance_to(target.position) < 600: continue
			var group := Shift.actors(world, tank.position, ai.house_id)
			if group.is_empty() or not group.all(func(u): return not u.special.has("yr_skirmish_team") and armour(world, u,ai.house_id)): continue
			for i in 8:
				var direction: Vector2 = target.position.direction_to(tank.position).rotated(i * TAU / 8)
				var drop: Vector2 = target.position + direction * (target.footprint_clearance(direction) + 150)
				if not world.position_visible_to(ai.house_id, drop): continue
				if not group.all(func(u): return Shift.landing_clear(world, u, drop + u.position - tank.position, group)): continue
				if launcher.fire_superweapon(drop, tank.position):
					for unit in group:
						ai._army.erase(unit)
						Ops.order_attack(unit, target)
					return

static func armour(world, unit, owner := "enemy") -> bool:
	return world.actor_alive(unit) and unit.side == owner and unit.embarked_in == null and not unit.is_air and not unit.is_naval and not unit.is_harvester and not AlliedAbilities.infantry(unit) and not AlliedAbilities.flag(unit, "Organic") and not unit.weapon.is_empty() and unit.deploy_building_id().is_empty() and not unit.is_deployed() and not unit.repairing and not unit.special.has("ai_oil_post")

## RA3 真空内爆弹（Command_VacuumBomb）遭遇战 AI 选点。
## 对照原版 Uprising LogicCommand.xml (Heuristic=PLAYER_AOE_ATTACK, MaxTargetSpeed=0.0)
## 与 VacuumBombEffect.xml / Weapon.xml (RadiusDamageAffects=ALLIES ENEMIES NEUTRALS)：
## - 单位吸入半径 radius=300（含空军，排除铁幕/潜航/装载）；
## - 建筑脉冲半径 pulse_radius=450（8s 32 次脉冲累计 1440~480 伤害，排除铁幕/力场）；
## - 严格扣除友方单位与建筑自伤，避免自爆己方基地或主力，并避开已生效的真空弹落点。
static func choose_vacuum_target(ai, launcher, visible: Array) -> Vector2:
	if visible.is_empty() or not is_instance_valid(launcher) or not launcher.sw_ready():
		return Vector2.INF
	var world = ai.battle
	var owner: String = ai.house_id
	var unit_r: float = maxf(1.0, float(launcher.superweapon.get("radius", 300.0)))
	var bldg_r: float = unit_r * 1.5

	var active_vacuums: Array[Vector2] = []
	for ev in world.allied_state.get("ra3_protocol_events", []):
		if ev is Dictionary and ev.get("vacuum", false):
			var p = ev.get("pos", Vector2.INF)
			if p is Vector2 and p.is_finite():
				active_vacuums.append(p)

	var friendly_bldgs: Array = []
	for own_b in world.buildings:
		if not world.actor_alive(own_b) or not BattleRequest.friendly(own_b.side, owner):
			continue
		if own_b.special.has("iron_left") or own_b.special.has("force_shield_left"):
			continue
		friendly_bldgs.append(own_b)

	var friendly_units: Array = []
	for own_u in world.units:
		if not world.actor_alive(own_u) or not BattleRequest.friendly(own_u.side, owner):
			continue
		if own_u.embarked_in != null or own_u.special.has("iron_left") or NavalContact.submerged(own_u):
			continue
		friendly_units.append(own_u)

	var best_point := Vector2.INF
	var best_score := 0.0
	for target in visible:
		if not world.actor_alive(target):
			continue
		if target is Building:
			if target.data.get("tags", []).has("civilian"):
				continue
			if target.special.has("iron_left") or target.special.has("force_shield_left"):
				continue
		elif target is Unit:
			if target.embarked_in != null or target.special.has("iron_left") or NavalContact.submerged(target):
				continue
		else:
			continue

		var pt: Vector2 = target.global_position
		if not SovietSpecials.can_aim_at(launcher, pt):
			continue
		var overlaps_active := false
		for active_pos in active_vacuums:
			if pt.distance_to(active_pos) < unit_r:
				overlaps_active = true
				break
		if overlaps_active:
			continue

		var score := 0.0
		for other in visible:
			if not world.actor_alive(other):
				continue
			var d: float = pt.distance_to(other.global_position)
			if other is Building:
				if other.data.get("tags", []).has("civilian") or other.special.has("iron_left") or other.special.has("force_shield_left"):
					continue
				if d <= bldg_r + float(other.radius):
					var est_dmg := lerpf(1440.0, 480.0, clampf(d / bldg_r, 0.0, 1.0))
					var frac := clampf(est_dmg / maxf(1.0, float(other.max_hp)), 0.15, 1.0)
					var cost := maxf(200.0, float(other.data.get("cost", 400)))
					var key_mult := 1.25 if (other.is_hq or other.is_refinery() or not other.superweapon.is_empty() or not other.buildable.is_empty()) else 1.0
					score += cost * frac * key_mult
			elif other is Unit:
				if other.embarked_in != null or other.special.has("iron_left") or NavalContact.submerged(other):
					continue
				if d <= unit_r + float(other.radius):
					var stationary: bool = not other.has_move_order and other.velocity.length_squared() < 16.0
					var move_mult := 1.0 if stationary else 0.55
					score += maxf(100.0, float(other.data.get("cost", 200))) * move_mult

		for own_b in friendly_bldgs:
			var d: float = pt.distance_to(own_b.global_position)
			if d <= bldg_r + float(own_b.radius):
				var est_dmg := lerpf(1440.0, 480.0, clampf(d / bldg_r, 0.0, 1.0))
				var frac := clampf(est_dmg / maxf(1.0, float(own_b.max_hp)), 0.15, 1.0)
				score -= maxf(200.0, float(own_b.data.get("cost", 400))) * frac * 2.5
				if own_b == launcher or own_b.is_hq:
					score -= 2000.0

		for own_u in friendly_units:
			var d: float = pt.distance_to(own_u.global_position)
			if d <= unit_r + float(own_u.radius):
				score -= maxf(100.0, float(own_u.data.get("cost", 200))) * 2.5

		if score > best_score:
			best_score = score
			best_point = pt

	if best_point.is_finite() and best_score >= VACUUM_MIN_SCORE:
		return best_point
	return Vector2.INF
