extends RefCounted
## IronTide 地图用矿区做水晶投放点，用房主实际分配的出生位置作为返还区。
const RETURN_RADIUS := 125.0
const KEY := "supply_ground"

static func initialize(world, root: Dictionary) -> void:
	var ground := {"sites":[], "drops":[], "homes":{}, "clock":0.0}
	var starts := BattleRequest.Houses.starts(world.map_layout(),world.map_size)
	for i in maxi(2, BattleRequest.skirmish_config.get("houses",[]).size()):
		var side := BattleRequest.Houses.id(i)
		var slot := BattleRequest.house_spawn(i)
		if slot >= 0 and slot < starts.size() and world.roster_faction(side) == "gdi":
			ground.homes[side] = starts[slot]
	if ground.homes.is_empty(): return
	var rules: Dictionary = Cnc4Progression.Commander.rules().supplies.crystals
	for ore in world.get_tree().get_nodes_in_group("resource_nodes"):
		if not world.is_ancestor_of(ore) or ore.is_queued_for_deletion(): continue
		var p: Vector2 = ore.global_position
		var kind := "blue" if ore.resource_kind == "gems" else "green"
		var close := false
		for site in ground.sites:
			if site.kind == kind and p.distance_squared_to(site.pos) < 360.0 * 360.0:
				close = true
				break
		if not close:
			ground.sites.append({"pos":p,"kind":kind,"remaining":float(rules[kind].first)})
	root[KEY] = ground

static func eligible(u, kind: String, ground: Dictionary, world) -> bool:
	if not AlliedAbilities.alive(u) or u.embarked_in != null or u.unit_id in Cnc4Progression.CRAWLER_MCVS: return false
	if kind == "veterancy": return u.can_gain_veterancy()
	if not ground.homes.has(u.side): return false
	if kind == "return": return u.special.has("cnc4_crystal")
	if kind == "equipment":
		return Cnc4Progression.Commander.class_key(world, u.side) == "HEAVY" and (u.unit_id in Cnc4Progression.Commander.rules().supplies.crate_units or u.can_gain_veterancy())
	return not u.is_air_target() and not u.special.has("cnc4_crystal")

static func pointer(world, point: Vector2) -> Dictionary:
	if world.selected_units.is_empty(): return {}
	var ground: Dictionary = world.allied_state.get(Cnc4Progression.STATE_KEY, {}).get(KEY, {})
	if ground.is_empty() or not world.position_visible_to("ally", point): return {}
	var best := 44.0 * 44.0
	var kind := ""
	var pos := point
	for drop in ground.drops:
		var d := point.distance_squared_to(drop.pos)
		if d > best or not world.position_visible_to("ally", drop.pos): continue
		if drop.kind == "equipment" and (not ground.homes.has("ally") or Cnc4Progression.Commander.class_key(world) != "HEAVY"): continue
		best = d
		kind = drop.kind
		pos = drop.pos
	if kind.is_empty() and ground.homes.has("ally") and point.distance_to(ground.homes.ally) <= RETURN_RADIUS:
		kind = "return"
	if kind.is_empty(): return {}
	var courier = null
	var distance := INF
	for u in world.selected_units:
		if not eligible(u, kind, ground, world) or u.side != "ally": continue
		var d: float = u.global_position.distance_squared_to(pos)
		if d < distance:
			distance = d
			courier = u
	if courier == null: return {}
	return {"unit":courier, "pos":pos, "kind":kind}

static func tick(world, root: Dictionary, seconds: float) -> void:
	if not world.skirmish: return
	if not root.has(KEY):
		if not world._countries.values().has("GDI"): return
		initialize(world,root)
		if not root.has(KEY): return
	var ground: Dictionary = root[KEY]
	var supplies: Dictionary = Cnc4Progression.Commander.rules().supplies
	for site in ground.sites:
		site.remaining = float(site.remaining) - seconds
		if site.remaining > 0: continue
		if not ground.drops.any(func(d): return d.kind == site.kind and d.pos == site.pos):
			ground.drops.append({"pos":site.pos,"kind":site.kind})
		site.remaining = float(supplies.crystals[site.kind].repeat)
	ground.clock = float(ground.clock) - seconds
	if ground.clock > 0: return
	ground.clock = 0.20
	for u in world.units:
		if not AlliedAbilities.alive(u) or u.embarked_in != null or u.unit_id in Cnc4Progression.CRAWLER_MCVS: continue
		var is_gdi_side: bool = ground.homes.has(u.side)
		if u.special.has("cnc4_crystal"):
			if is_gdi_side and u.global_position.distance_squared_to(ground.homes[u.side]) <= RETURN_RADIUS * RETURN_RADIUS:
				var award: Dictionary = supplies.crystals[u.special.cnc4_crystal]
				u.special.erase("cnc4_crystal")
				var state := Cnc4Progression.Commander.side_state(world,u.side)
				state["points"] = int(state.get("points",0)) + int(award.GiveUpgradePointsDie)
				state["team_points"] = int(state.get("team_points",0)) + int(award.GiveTeamPointsDie)
				state["earned_xp"] = int(state.get("earned_xp",0)) + int(float(Cnc4Progression.Commander.rules().awards.ExperienceAwards.CrystalCaptureAward))
				Effects.spawn_text(u.global_position, "+%d 升级点" % int(award.GiveUpgradePointsDie), Color.AQUAMARINE)
				Events.production_queue_changed.emit()
				continue
		var pickup_r := maxf(50.0, float(u.radius) + 26.0)
		var pickup_r2 := pickup_r * pickup_r
		for i in ground.drops.size():
			var drop: Dictionary = ground.drops[i]
			if u.global_position.distance_squared_to(drop.pos) > pickup_r2: continue
			if not eligible(u, drop.kind, ground, world): continue
			if drop.kind in ["equipment","veterancy"]:
				if drop.kind == "equipment" and u.unit_id in supplies.crate_units:
					var already := bool(u.special.get("cnc4_crate_upgrade", false))
					u.special["cnc4_crate_upgrade"] = true
					u.heal(u.max_hp * float(supplies.heal)/100.0)
					Cnc4Progression.apply_to_unit(u)
					if u.side == "ally":
						Effects.spawn_text(u.global_position, "+%d%% 生命" % int(supplies.heal) if already else "武器升级！+%d%% 生命" % int(supplies.heal), Color(0.45, 0.85, 1.0))
				elif u.can_gain_veterancy():
					var before: int = u.veteran_level
					u._grant_veteran(mini(3,u.veteran_level+1),true)
					var heal := (20.0 if before == u.veteran_level else 10.0) if drop.kind == "veterancy" else (10.0 if before == u.veteran_level else 5.0)
					u.heal(u.max_hp*heal/100.0)
					if u.side == "ally":
						var note := "晋升！+%d%% 生命" % int(heal) if u.veteran_level > before else "+%d%% 生命" % int(heal)
						Effects.spawn_text(u.global_position, note, Color(0.45, 1.0, 0.55) if drop.kind == "veterancy" else Color(0.45, 0.85, 1.0))
				else: continue
			else:
				u.special["cnc4_crystal"] = drop.kind
			ground.drops.remove_at(i)
			break
	if DisplayServer.get_name() != "headless":
		var display = world.get_node_or_null("Cnc4SupplyDisplay")
		if not is_instance_valid(display):
			display = preload("res://scripts/world/cnc4_supply_display.gd").new()
			display.name = "Cnc4SupplyDisplay"
			world.add_child(display)
		display.sync(ground,world)

static func on_kill(world, victim, killer) -> void:
	if not is_instance_valid(world) or not world.skirmish: return
	var root := Cnc4Progression._root(world)
	if not root.has(KEY): return
	var ground: Dictionary = root[KEY]
	var uid: String = victim.unit_id if victim is Unit else victim.building_id
	var rules := Cnc4Progression.Commander.rules()
	var chance := int(rules.units.get(uid, {}).get("crate_chance",0))
	if is_instance_valid(killer) and killer is Projectile: killer = killer.shooter()
	if not is_instance_valid(killer) or not (killer is Unit or killer is Building) or BattleRequest.friendly(killer.side,victim.side): return
	if victim is Unit and victim.special.has("cnc4_crystal"):
		victim.special.erase("cnc4_crystal")
		if ground.homes.has(killer.side):
			var state := Cnc4Progression.Commander.side_state(world,killer.side)
			state["earned_xp"] = int(state.get("earned_xp",0)) + int(float(rules.awards.ExperienceAwards.CrystalCarrierKillBonusAward))
	if randf()*100.0 < chance:
		var kind := "equipment" if randf()*100.0 < float(rules.supplies.equipment_percent) else "veterancy"
		ground.drops.append({"kind":kind,"pos":victim.global_position})

