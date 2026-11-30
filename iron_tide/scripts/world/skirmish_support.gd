extends RefCounted
const Shift = preload("res://scripts/world/chronoshift.gd")
const Ops = preload("res://scripts/world/skirmish_operations.gd")

static func consider(ai, launcher, visible: Array) -> void:
	var world = ai.battle
	match launcher.sw_type():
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
