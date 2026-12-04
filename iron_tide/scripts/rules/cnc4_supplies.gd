extends RefCounted
## IronTide 地图用矿区做水晶投放点，用房主实际分配的出生位置作为返还区。
const RETURN_RADIUS := 125.0
const KEY := "supply_ground"
const EngineerHarvest = preload("res://scripts/rules/cnc4_engineer_harvest.gd")

static func initialize(world, root: Dictionary) -> void:
	var ground := {"sites":[], "drops":[], "homes":{}, "clock":0.0, "carriers_active":false}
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

static func _deliver_crystal(world, ground: Dictionary, supplies: Dictionary, u) -> bool:
	if not u.special.has("cnc4_crystal"): return false
	if not ground.homes.has(u.side): return false
	if u.global_position.distance_squared_to(ground.homes[u.side]) > RETURN_RADIUS * RETURN_RADIUS: return false
	var award: Dictionary = supplies.crystals[u.special.cnc4_crystal]
	u.special.erase("cnc4_crystal")
	var auto_st = u.special.get(EngineerHarvest.STATE_KEY)
	if auto_st is Dictionary:
		if str(auto_st.get("phase", "")) == "return" and u.has_move_order:
			u.order_stop(false)
		else:
			u.special.erase(EngineerHarvest.STATE_KEY)
	var state := Cnc4Progression.Commander.side_state(world,u.side)
	state["points"] = int(state.get("points",0)) + int(award.GiveUpgradePointsDie)
	state["team_points"] = int(state.get("team_points",0)) + int(award.GiveTeamPointsDie)
	state["earned_xp"] = int(state.get("earned_xp",0)) + int(float(Cnc4Progression.Commander.rules().awards.ExperienceAwards.CrystalCaptureAward))
	Effects.spawn_text(u.global_position, "+%d 升级点" % int(award.GiveUpgradePointsDie), Color.AQUAMARINE)
	Events.production_queue_changed.emit()
	return true

static func _sync_display(world, ground: Dictionary) -> void:
	if DisplayServer.get_name() == "headless": return
	var display = world.get_node_or_null("Cnc4SupplyDisplay")
	if not is_instance_valid(display):
		display = preload("res://scripts/world/cnc4_supply_display.gd").new()
		display.name = "Cnc4SupplyDisplay"
		world.add_child(display)
	display.sync(ground,world)

static var _carriers_by_bid: Dictionary = {}
static var _supplies_cfg_cache: Dictionary = {}
static var _crawler_mcv_set: Dictionary = {}
static var _display_by_bid: Dictionary = {}

static func tick(world, root: Dictionary, seconds: float) -> void:
	if not world.skirmish: return
	if not root.has(KEY):
		if not world._countries.values().has("GDI"): return
		initialize(world,root)
		if not root.has(KEY): return
	var ground: Dictionary = root[KEY]
	if _supplies_cfg_cache.is_empty():
		_supplies_cfg_cache = Cnc4Progression.Commander.rules().supplies
		for cid in Cnc4Progression.CRAWLER_MCVS:
			_crawler_mcv_set[cid] = true
	var supplies: Dictionary = _supplies_cfg_cache
	var drops: Array = ground.drops
	var display_dirty := false
	for site in ground.sites:
		var rem: float = float(site.remaining) - seconds
		if rem > 0.0:
			site.remaining = rem
			continue
		var exists := false
		for d in drops:
			if d.kind == site.kind and d.pos == site.pos:
				exists = true
				break
		if not exists:
			drops.append({"pos":site.pos,"kind":site.kind})
			display_dirty = true
		site.remaining = float(supplies.crystals[site.kind].repeat)
	var bid: int = world.get_instance_id()
	ground.clock = float(ground.clock) - seconds
	if ground.clock > 0:
		if bool(ground.get("carriers_active", false)):
			var tracked: Array = _carriers_by_bid.get(bid, [])
			var delivered := false
			var next_tracked: Array = []
			if not tracked.is_empty():
				for u in tracked:
					if not is_instance_valid(u) or u._dead or u.embarked_in != null or u.special.is_empty() or not u.special.has("cnc4_crystal"): continue
					if u.hp <= 0.0 or u.is_queued_for_deletion() or u.unit_id in Cnc4Progression.CRAWLER_MCVS: continue
					if _deliver_crystal(world, ground, supplies, u):
						delivered = true
					else:
						next_tracked.append(u)
			else:
				for u in world.units:
					if not is_instance_valid(u) or u._dead or u.embarked_in != null or u.special.is_empty() or not u.special.has("cnc4_crystal"): continue
					if u.hp <= 0.0 or u.is_queued_for_deletion() or u.unit_id in Cnc4Progression.CRAWLER_MCVS: continue
					if _deliver_crystal(world, ground, supplies, u):
						delivered = true
					else:
						next_tracked.append(u)
			_carriers_by_bid[bid] = next_tracked
			ground["carriers_active"] = not next_tracked.is_empty()
			if delivered or display_dirty:
				_sync_display(world, ground)
		elif display_dirty:
			_sync_display(world, ground)
	else:
		ground.clock = 0.20
		var next_carriers: Array = []
		var has_drops := not drops.is_empty()
		var prev_carriers := bool(ground.get("carriers_active", false))
		if has_drops or prev_carriers:
			var dmin_x := INF; var dmax_x := -INF; var dmin_y := INF; var dmax_y := -INF
			var has_vet_drop := false
			if has_drops:
				for d in drops:
					if d.kind == "veterancy":
						has_vet_drop = true
					var dp: Vector2 = d.pos
					if dp.x < dmin_x: dmin_x = dp.x
					if dp.x > dmax_x: dmax_x = dp.x
					if dp.y < dmin_y: dmin_y = dp.y
					if dp.y > dmax_y: dmax_y = dp.y
			var scan_lists: Array = []
			if not has_vet_drop and world is Battle:
				for hs_k in ground.homes:
					scan_lists.append(world._units_for_side(str(hs_k)))
			else:
				scan_lists.append(world.units)
			for u_list in scan_lists:
				for u in u_list:
					if not is_instance_valid(u) or u._dead or u.embarked_in != null or u.hp <= 0.0 or u.is_queued_for_deletion(): continue
					var sp: Dictionary = u.special
					var has_crystal: bool = not sp.is_empty() and sp.has("cnc4_crystal")
					if has_crystal:
						if _crawler_mcv_set.has(u.unit_id): continue
						if _deliver_crystal(world, ground, supplies, u):
							display_dirty = true
							continue
					if not has_drops:
						if has_crystal:
							next_carriers.append(u)
						continue
					if _crawler_mcv_set.has(u.unit_id): continue
					var pickup_r := maxf(50.0, float(u.radius) + 26.0)
					var upos: Vector2 = u.global_position
					if upos.x < dmin_x - pickup_r or upos.x > dmax_x + pickup_r or upos.y < dmin_y - pickup_r or upos.y > dmax_y + pickup_r:
						if has_crystal:
							next_carriers.append(u)
						continue
					var pickup_r2 := pickup_r * pickup_r
					for i in drops.size():
						var drop: Dictionary = drops[i]
						if upos.distance_squared_to(drop.pos) > pickup_r2: continue
						if not eligible(u, drop.kind, ground, world): continue
						if drop.kind in ["equipment","veterancy"]:
							if drop.kind == "equipment" and u.unit_id in supplies.crate_units:
								var already := bool(sp.get("cnc4_crate_upgrade", false))
								sp["cnc4_crate_upgrade"] = true
								u.heal(u.max_hp * float(supplies.heal)/100.0)
								Cnc4Progression.apply_to_unit(u)
								if u.side == "ally":
									Effects.spawn_text(upos, "+%d%% 生命" % int(supplies.heal) if already else "武器升级！+%d%% 生命" % int(supplies.heal), Color(0.45, 0.85, 1.0))
							elif u.can_gain_veterancy():
								var before: int = u.veteran_level
								u._grant_veteran(mini(3,u.veteran_level+1),true)
								var heal := (20.0 if before == u.veteran_level else 10.0) if drop.kind == "veterancy" else (10.0 if before == u.veteran_level else 5.0)
								u.heal(u.max_hp*heal/100.0)
								if u.side == "ally":
									var note := "晋升！+%d%% 生命" % int(heal) if u.veteran_level > before else "+%d%% 生命" % int(heal)
									Effects.spawn_text(upos, note, Color(0.45, 1.0, 0.55) if drop.kind == "veterancy" else Color(0.45, 0.85, 1.0))
							else: continue
						else:
							sp["cnc4_crystal"] = drop.kind
							has_crystal = true
							drops.remove_at(i)
							has_drops = not drops.is_empty()
							display_dirty = true
							EngineerHarvest.on_crystal_picked_up(world, ground, u)
							break
						drops.remove_at(i)
						has_drops = not drops.is_empty()
						display_dirty = true
						break
					if has_crystal:
						next_carriers.append(u)
		_carriers_by_bid[bid] = next_carriers
		var any_carriers := not next_carriers.is_empty()
		ground["carriers_active"] = any_carriers
		var disp = _display_by_bid.get(bid)
		var disp_ok := is_instance_valid(disp)
		if not disp_ok:
			disp = world.get_node_or_null("Cnc4SupplyDisplay")
			if is_instance_valid(disp):
				_display_by_bid[bid] = disp
				disp_ok = true
		if display_dirty or any_carriers != prev_carriers or not disp_ok:
			_sync_display(world, ground)
			_display_by_bid[bid] = world.get_node_or_null("Cnc4SupplyDisplay")
	EngineerHarvest.tick(world, ground, seconds)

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
		_sync_display(world, ground)
	if randf()*100.0 < chance:
		var kind := "equipment" if randf()*100.0 < float(rules.supplies.equipment_percent) else "veterancy"
		ground.drops.append({"kind":kind,"pos":victim.global_position})

