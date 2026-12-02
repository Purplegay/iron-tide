extends RefCounted
const Rules = preload("res://scripts/world/special_rules.gd")
const Sites = preload("res://scripts/world/civilian_sites.gd")
const DeathRules = preload("res://scripts/core/yr_death_rules.gd")
const TeslaPulse = preload("res://scripts/buildings/tesla_pulse.gd")
const Chronoshift = preload("res://scripts/world/chronoshift.gd")

static var _combat_cached := false
static var _occupy_weapon_range := 0.0
static var _occupy_dmg_mult := 1.0
static var _occupy_rof_mult := 1.0
static var _bunker_range_bonus := 0.0
static var _bunker_dmg_mult := 1.0
static var _bunker_rof_mult := 1.0
static var _occupier_cache: Dictionary = {}
static var _unit_size_cache: Dictionary = {}

static func _ensure_combat_cache() -> void:
	if _combat_cached: return
	var c: Dictionary = DeathRules.data().combat
	_occupy_weapon_range = float(c.occupyweaponrange)
	_occupy_dmg_mult = float(c.occupydamagemultiplier)
	_occupy_rof_mult = float(c.occupyrofmultiplier)
	_bunker_range_bonus = float(c.bunkerweaponrangebonus) * Ra2Damage.PX_PER_CELL
	_bunker_dmg_mult = float(c.bunkerdamagemultiplier)
	_bunker_rof_mult = float(c.bunkerrofmultiplier)
	_combat_cached = true

static func _unit_is_occupier(unit) -> bool:
	var uid: String = unit.unit_id
	var cached = _occupier_cache.get(uid)
	if cached != null: return cached
	var native := DeathRules.type_data(uid)
	var ok := AlliedAbilities.flag(unit, "Occupier") or str(native.get("occupier", "no")).to_lower() == "yes"
	_occupier_cache[uid] = ok
	return ok

static func _unit_native_size(uid: String) -> float:
	var cached = _unit_size_cache.get(uid)
	if cached != null: return cached
	var sz := float(DeathRules.type_data(uid).get("size", 1))
	_unit_size_cache[uid] = sz
	return sz

static func slots(building) -> int:
	return int(building.data.get("garrison_slots", 0))

static func civilian_garrison(building) -> bool:
	return building is Building and slots(building) > 0 and (building.building_id == "CAHSE01" or "civilian" in building.data.get("tags", []))

const NON_BUNKERABLE := ["V3", "DRON", "BFRT", "CAOS", "MIND", "DTRUCK", "SMIN", "CMIN", "HARV", "AMCV", "SMCV", "PCV", "SCHP", "ZEP"]

static func bunkerable(unit) -> bool:
	if AlliedAbilities.infantry(unit) or unit.is_air or unit.is_naval or unit.is_harvester: return false
	if not unit.deploy_building_id().is_empty() or unit.unit_id in NON_BUNKERABLE: return false
	if unit.weapon.is_empty(): return false
	if unit.unit_id in ["LTNK", "YTNK", "MTNK", "HTNK", "TNKD", "SREF", "MGTK", "TTNK", "APOC", "ROBO", "TELE", "FV", "HTK"]: return true
	var native := DeathRules.type_data(unit.unit_id)
	return str(native.get("bunkerable", "yes")).to_lower() != "no" and str(native.get("turret", "yes")).to_lower() == "yes"

static func can_enter(unit, target) -> bool:
	if not target is Building or slots(target) == 0 or unit.embarked_in != null: return false
	var neutral_house: bool = civilian_garrison(target) and target.side == "neutral"
	if target.side != unit.side and not neutral_house: return false
	if target.data.has("extra_power"):
		return unit.is_infantry and _unit_native_size(unit.unit_id) <= float(target.data.size_limit) and target.is_operational() and target.special.get("occupants", []).size() < slots(target)
	var eligible := false
	if target.building_id == "NATBNK":
		eligible = bunkerable(unit)
	else:
		eligible = unit.is_infantry and _unit_is_occupier(unit)
	return eligible \
		and target.is_operational() and target.hp > target.max_hp * 0.25 and target.special.get("occupants", []).size() < slots(target)

static func can_repair(unit, target) -> bool:
	return unit.unit_id in ["ENGINEER", "SENGINEER", "YENGINEER"] and target is Building and target.building_id == "CABHUT" \
		and target.special.has("bridge_span") and not target.special.get("bridge_repaired", false)

static func _sync_garrison_room(unit, target) -> void:
	for key: String in ["allied_first_room", "allied_finale_room", "deja_vu_room", "time_shift_native_house"]:
		if not unit.special.has(key): continue
		var base_key: String = "garrison_base_" + key
		if not target.special.has(base_key):
			target.special[base_key] = str(target.special.get(key, "Neutral"))
		target.special[key] = unit.special[key]
	if unit.special.has("head_games_wing"):
		if not target.special.has("garrison_base_head_games_wing"):
			target.special["garrison_base_head_games_wing"] = int(target.special.get("head_games_wing", -1))
		target.special["head_games_wing"] = int(unit.special.head_games_wing)

static func _restore_garrison_room(building) -> void:
	for key: String in ["allied_first_room", "allied_finale_room", "deja_vu_room", "time_shift_native_house"]:
		var base_key: String = "garrison_base_" + key
		if building.special.has(base_key):
			building.special[key] = building.special[base_key]
			building.special.erase(base_key)
		elif building.special.has(key):
			building.special[key] = "Neutral"
	if building.special.has("garrison_base_head_games_wing"):
		var orig_wing: int = int(building.special["garrison_base_head_games_wing"])
		building.special.erase("garrison_base_head_games_wing")
		if orig_wing >= 0: building.special["head_games_wing"] = orig_wing
		else: building.special.erase("head_games_wing")
	elif building.special.has("head_games_wing"):
		building.special.erase("head_games_wing")

static func enter(unit, target) -> void:
	if not can_enter(unit, target): return
	var selection_affected: bool = target.battle.selected_building == target or target.battle.selected_units.has(unit) or target.battle.inspected_drones.has(unit)
	if target.side == "neutral":
		_sync_garrison_room(unit, target)
		AlliedAbilities.change_side(target, unit.side, true, false, unit)
	unit.order_stop()
	unit.set_stowed(target)
	if not target.special.has("occupants"): target.special.occupants = []
	target.special.occupants.append(unit)
	target.queue_redraw()
	unit.position = target.position
	if target.data.has("extra_power"):
		target.battle._update_power()
		preload("res://scripts/world/yuri_support.gd").play_building_fx(target.battle, "bio_reactor", target.position, Vector2.INF, float(target.data.extra_power))
	elif target.building_id == "NATBNK":
		preload("res://scripts/world/yuri_support.gd").play_building_fx(target.battle, "bunker_enter", target.position)
	if selection_affected: target.battle._emit_selection()

static func withdraw(building, unit) -> void:
	if not AlliedAbilities.alive(building) or building.side != "ally" or building.battle.paused or building.battle.ended: return
	if not AlliedAbilities.alive(unit) or unit.embarked_in != building or not building.special.get("occupants", []).has(unit): return
	_evacuate(building, [unit], false)
	if unit.embarked_in == building:
		Events.emit_message("碉堡出口受阻，驻军仍在堡内")

static func evacuate(building, destroyed := false, report_blocked := false) -> void:
	_evacuate(building, building.special.get("occupants", []).duplicate(), destroyed)
	if report_blocked:
		var remaining: int = building.special.get("occupants", []).size()
		if remaining > 0:
			Events.emit_message("出口受阻，仍有 %d 名驻军等待撤出" % remaining)

static func _evacuate(building, leaving: Array, destroyed: bool) -> void:
	var selection_affected: bool = building.battle.selected_building == building
	if not selection_affected:
		for u in leaving:
			if building.battle.selected_units.has(u) or building.battle.inspected_drones.has(u):
				selection_affected = true
				break
	var occupants: Array = building.special.get("occupants", [])
	var released_occupant := false
	for unit in leaving:
		if not AlliedAbilities.alive(unit): occupants.erase(unit); continue
		var placed := false
		for ring in [20.0, 60.0, 110.0]:
			for i in 16:
				var direction := Vector2.from_angle(i * TAU / 16.0)
				var point: Vector2 = building.position + direction * (building.footprint_clearance(direction) + unit.radius + ring)
				if not Chronoshift.landing_clear(building.battle, unit, point, [unit]): continue
				unit.position = point
				unit.set_stowed(null)
				unit.order_stop()
				occupants.erase(unit)
				placed = true
				released_occupant = true
				break
			if placed: break
		if not placed and destroyed:
			unit.hp = 0.0
			unit._die()
			occupants.erase(unit)
	if occupants.is_empty():
		building.attack_target = null
		ForceFire.clear(building)
	building.queue_redraw()
	if building.data.has("extra_power"):
		building.battle._update_power()
	if civilian_garrison(building) and occupants.is_empty() and not destroyed and building.side != "neutral":
		var announce: bool = released_occupant and building.side == "ally"
		_restore_garrison_room(building)
		AlliedAbilities.change_side(building, "neutral")
		if announce:
			Ra2Sfx.play_player_eva(building.battle, "EVA_StructureAbandoned")
	if selection_affected: building.battle._emit_selection()

static func tick_building(building) -> void:
	if not building.special.has("occupants") or slots(building) == 0: return
	var occ: Array = building.special.occupants
	var old_count: int = occ.size()
	var any_stale := false
	for u in occ:
		if not is_instance_valid(u) or u._dead or u.hp <= 0.0 or u.is_queued_for_deletion() or u.embarked_in != building:
			any_stale = true
			break
	if any_stale:
		var kept: Array = []
		for u in occ:
			if is_instance_valid(u) and not u._dead and u.hp > 0.0 and not u.is_queued_for_deletion() and u.embarked_in == building:
				kept.append(u)
		occ = kept
		building.special.occupants = occ
	if occ.is_empty():
		building.attack_target = null
		ForceFire.clear(building)
		if building.side != "neutral" and civilian_garrison(building):
			_restore_garrison_room(building)
			AlliedAbilities.change_side(building, "neutral")
	elif not building.data.has("extra_power") and building.hp <= building.max_hp * 0.25:
		evacuate(building)
		return
	if occ.size() != old_count:
		if building.data.has("extra_power"): building.battle._update_power()
		if occ.is_empty(): building.queue_redraw()
		if building.battle.selected_building == building: building.battle._emit_selection()

# YR OccupyWeaponRange is a base range. The original rule also credits the
# shooter's foundation. In continuous world space use half its narrower side.
static func bunker_range(building) -> float:
	_ensure_combat_cache()
	var half: Vector2 = building.foundation_half()
	var bonus := minf(half.x, half.y) / Building.BUILD_GRID
	var base := (_occupy_weapon_range + bonus) * Ra2Damage.PX_PER_CELL
	if building.building_id != "NABNKR" or building.battle == null: return base
	var level: int = building.battle.production_technology.bunker_level(building.side)
	if level == 0: return base
	var cap := float(GameData.get_unit("GGI").deployed_weapon.range) + 0.5 * Ra2Damage.PX_PER_CELL
	var tiers := 4.0 if BattleRequest.combat_context.get("bunker_talent_version", 0) >= 2 else 3.0
	return lerpf(base, cap, float(level) / tiers)

static func has_gunner(building, forced_target = null) -> bool:
	var occ = building.special.get("occupants")
	if occ == null or occ.is_empty(): return false
	for u in occ:
		if is_instance_valid(u) and not u._dead and u.hp > 0.0 and not u.is_queued_for_deletion() and u.embarked_in == building and u.fire_stance != "none":
			var gun := weapon(u)
			if not gun.is_empty() and (forced_target == null or ForceFire.weapon_reason(building.side, forced_target, gun).is_empty()): return true
	return false

static func weapon(unit) -> Dictionary:
	var b = unit.embarked_in
	var bdata: Dictionary = b.data
	if bdata.has("extra_power"): return {}
	_ensure_combat_cache()
	if b.building_id == "NATBNK":
		var gun: Dictionary = unit.data.get("elite_weapon" if unit.veteran_level >= 2 else "weapon", {}).duplicate()
		gun.range += _bunker_range_bonus
		gun.damage *= _bunker_dmg_mult
		gun.cooldown *= _bunker_rof_mult
		return gun
	var key := "EliteOccupyWeapon" if unit.veteran_level >= 2 else "OccupyWeapon"
	var id := str(AlliedAbilities.source(unit).get(key, "UCPara"))
	if bdata.has("garrison_weapons"):
		var weapon_id := str(DeathRules.type_data(unit.unit_id).get(key.to_lower(), id))
		var native: Dictionary = bdata.garrison_weapons.get(weapon_id, {})
		if unit.unit_id == "INIT":
			native = AlliedAbilities.weapon("YR_HOL_UCElitePsychicJab" if unit.veteran_level >= 2 else "YR_HOL_UCPsychicJab")
			native.projectile_speed = 0.0 # InvisibleHigh, originating at the building fire port.
		if native.is_empty(): return {}
		var adjusted := native.duplicate()
		adjusted.damage *= _occupy_dmg_mult
		adjusted.cooldown *= _occupy_rof_mult
		adjusted.range = bunker_range(b)
		return adjusted
	var raw: Dictionary = Rules.data().weapons.get(id, {})
	var w: Dictionary = unit.data.get("weapon", {}).duplicate(true)
	if raw.is_empty():
		return AlliedAbilities.weapon(id) if not GameData.ra2_weapon(id).is_empty() else w
	w.damage = float(raw.get("damage", 30))
	w.range = float(raw.get("range", 6)) * 55.0
	w.cooldown = float(raw.get("rof", 15)) / 15.0
	w.ra2_warhead = str(raw.get("warhead", "SA"))
	w.ra2_weapon_id = id
	w.projectile_speed = 0.0
	return w

static func visible_enemy(building, target) -> bool:
	if not is_instance_valid(target) or target._dead or target.hp <= 0.0 or target.is_queued_for_deletion(): return false
	var t_side: String = target.side
	if t_side == "neutral" or t_side == building.side or BattleRequest.friendly(building.side, t_side): return false
	if target is Unit:
		var tu: Unit = target
		if (tu._is_underwater_type and not tu.special.has("dive_remaining")) or AlliedAbilities.concealed(tu, building.side): return false
	return building.battle.actor_visible_to(building.side, target)

static func order_block_reason(building, target, forced := false) -> String:
	if not building.is_operational() or AlliedAbilities.frozen(building): return "%s尚不能开火" % building.display_name
	if not has_gunner(building): return "需要可开火的驻军，先让步兵进驻"
	if forced:
		if not building.battle.actor_alive(target) or target == building: return "目标无效"
		if not target is ForceFirePoint and not building.battle.actor_visible_to(building.side,target): return "目标不在视野中"
		if target is Unit and (NavalContact.submerged(target) or AlliedAbilities.concealed(target,building.side)): return "驻军无法攻击该目标"
	elif not visible_enemy(building, target):
		return "请选择可见的敌方目标"
	if target is Building and float(target.special.get("force_shield_left", 0.0)) > 0.0: return "目标受力场护盾保护"
	if target is Unit and target.is_air_target(): return "驻军只能攻击地面目标"
	var distance: float = building.position.distance_to(target.position)
	if target is Building: distance -= target.footprint_clearance(target.position.direction_to(building.position))
	var reach := bunker_range(building)
	if building.building_id == "NATBNK": reach = float(weapon(building.special.occupants[0]).range)
	if distance > reach: return "目标超出驻军射程"
	if forced and not has_gunner(building,target): return "驻军武器对该目标无效"
	return ""

static func tick(unit, delta: float) -> void:
	var building = unit.embarked_in
	if not is_instance_valid(building) or building._dead or building.hp <= 0.0 or building.is_queued_for_deletion(): return
	unit.position = building.position
	if building.data.has("extra_power"): return
	unit._cd_timer -= delta
	unit._think_timer -= delta
	var us: Dictionary = unit.special
	if not us.is_empty():
		var sf: int = unit._sync_special_flags()
		if (sf & Unit._SF_ALLIED_TICK) != 0:
			AlliedAbilities.tick_actor(unit, delta)
	if unit._dead or unit.hp <= 0.0 or unit.is_queued_for_deletion() or not building.is_operational() or unit.fire_stance == "none": return
	if unit._cd_timer > 0.0:
		if building.building_id == "NATBNK":
			var tracking = building.attack_target if AlliedAbilities.alive(building.attack_target) else unit.attack_target
			if AlliedAbilities.alive(tracking): unit.HollywoodTurrets.aim_in_bunker(unit, tracking, delta)
		return
	# No target and no acquisition due: avoid rebuilding the garrison weapon
	# and querying bunker technology for every idle occupant on every tick.
	if not is_instance_valid(building.attack_target) and unit._think_timer > 0.0: return
	var w := weapon(unit)
	if w.is_empty(): return
	var target = building.attack_target
	if not is_instance_valid(target) or not order_block_reason(building, target, ForceFire.active(building, target)).is_empty():
		ForceFire.clear(building)
		building.attack_target = null
		target = null
		# Empty bunkers used to scan every actor for every occupant, every tick.
		# Retain the ordinary acquisition cadence; a manual building target above
		# bypasses this wait. Reload and damage still use simulation time unchanged.
		if unit._think_timer > 0.0: return
		unit._think_timer = unit.TARGET_REFRESH
		var distance := float(w.get("range", 330.0))
		var best_sq := distance * distance
		var world = building.battle
		var upos: Vector2 = unit.position
		var b_side: String = building.side
		var candidates: Array = world.neighborhood.nearby_opponents(upos, distance, b_side, true) if world.units.size() >= 96 else world.units
		for cand in candidates:
			if not is_instance_valid(cand) or not cand is Unit: continue
			var actor: Unit = cand
			var d_sq: float = upos.distance_squared_to(actor.position)
			if d_sq <= best_sq and not actor.is_air_target() and visible_enemy(building, actor) and not WallArt.shot_blocked(world, building, actor, w):
				best_sq = d_sq
				target = actor
	if target != null:
		if ForceFire.active(building, target) and not ForceFire.weapon_reason(building.side, target, w).is_empty(): return
		if WallArt.shot_blocked(building.battle, building, target, w): return
		# Only empty searches back off. A ready gun with an enemy keeps its
		# original fire cadence, including weapons faster than TARGET_REFRESH.
		unit._think_timer = 0.0
		unit.attack_target = target
		if building.building_id == "NATBNK" and not unit.HollywoodTurrets.aim_in_bunker(unit, target, delta): return
		unit._fire_shot(target)
		unit._cd_timer = float(w.get("cooldown", 1.0)) * TeslaPulse.reload_multiplier(building)
		unit.special.garrison_reload_duration = unit._cd_timer
