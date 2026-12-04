class_name AlliedAbilities
extends RefCounted
## Independent continuous-world adapters. Original parameters are exported locally.
## `special` is explicit saved state, including actor references, never node metadata.
const EMPTY_LOOKUP: Dictionary = {}
const STOLEN_LABS := {"GATECH": "RequiresStolenAlliedTech", "NATECH": "RequiresStolenSovietTech", "YATECH": "RequiresStolenThirdTech"}
# Both factories in a production category grant the same training benefit.
const TRAINING_SITES := {"GAPILE":"GAPILE", "NAHAND":"GAPILE", "GAWEAP":"GAWEAP", "NAWEAP":"GAWEAP", "YAWEAP":"GAWEAP", "YABRCK":"GAPILE"}
const STATUS_TIMERS := ["blackout", "reveal", "chrono_left"]
const SPY_REFINERIES := ["GAREFN", "NAREFN", "YAREFN"]
const SPY_POWER := ["GAPOWR", "NAPOWR", "NANRCT", "YAPOWR"]
const NON_COMBAT_UNITS := {"SPY": true, "ENGINEER": true, "SENGINEER": true, "YENGINEER": true}
const ANTI_INFANTRY_ONLY_UNITS := {"DOG": true, "SOV_DOG": true, "SNIPE": true}
const HEAD_GAMES_UNITS := {"VIRUS": true, "TELE": true, "CAOS": true}
const ChronoFx = preload("res://scripts/world/chrono_miner_fx.gd")
const TemporalVisual = preload("res://scripts/units/temporal_visual.gd")
static var _frozen_candidates: Dictionary = {}
static var _dive_cloak_ids: Dictionary = {}

static func register_frozen_candidate(actor) -> void:
	if is_instance_valid(actor):
		_frozen_candidates[actor.get_instance_id()] = true

static func register_dive_cloak(actor) -> void:
	if is_instance_valid(actor):
		_dive_cloak_ids[actor.get_instance_id()] = true

static func unregister_dive_cloak(actor) -> void:
	if is_instance_valid(actor):
		_dive_cloak_ids.erase(actor.get_instance_id())

static func source(actor) -> Dictionary:
	# Callers legitimately pass buildings too (e.g. battle._capture_enemy_music_roster
	# iterates units + buildings). Buildings carry `building_id`, not `unit_id`.
	if actor is Building:
		return GameData.ra2_source_buildings.get(actor.building_id, EMPTY_LOOKUP).get("extra", {})
	var rows: Dictionary = GameData.allied_capabilities.get("units", EMPTY_LOOKUP)
	if rows.has(actor.unit_id): return rows[actor.unit_id]
	return GameData.ra2_source_units.get(actor.unit_id, EMPTY_LOOKUP).get("extra", {})

static func flag(unit, key: String) -> bool:
	if key=="ImmuneToPsionics":
		if unit.data.get("immune_to_psionics",false): return true
		if unit is Building:
			var row := preload("res://scripts/core/yr_death_rules.gd").type_data(unit.building_id)
			return str(row.get("immunetopsionics", "yes")).to_lower() != "no"
	if key=="DetectDisguise" and unit.data.get("detect_disguise",false): return true
	return GameData._ra2_flag(source(unit).get(key, false))

static func alive(actor) -> bool:
	if not is_instance_valid(actor): return false
	if actor is Unit:
		var unit: Unit = actor
		return not unit.is_queued_for_deletion() and unit.hp > 0.0 and not unit._dead
	if actor is Building:
		var building: Building = actor
		return not building.is_queued_for_deletion() and building.hp > 0.0 and not building._dead
	return not actor.is_queued_for_deletion() and actor.hp > 0.0 and not actor._dead

static func infantry(actor) -> bool:
	return actor is Unit and (actor as Unit).is_infantry

static func infantry_teleporter(unit) -> bool:
	return infantry(unit) and flag(unit, "Teleporter")

static func weapon(name: String) -> Dictionary:
	if GameData.capability_weapon_cache.has(name): return GameData.capability_weapon_cache[name].duplicate()
	var id := "YR_CAP_" + name
	if GameData.ra2_weapon(id).is_empty(): id = name
	if GameData.ra2_weapon(id).is_empty(): return {}
	var result := GameData.spawned_weapon(id)
	var raw := GameData.ra2_weapon(id)
	result.min_range = GameData._num(raw.get("min_range")) * 55.0
	result.ra2_aa = GameData.ra2_projectile(str(result.ra2_projectile)).get("aa", false)
	result.attack_type = "rocket" if result.ra2_aa else "bullet"
	GameData.capability_weapon_cache[name] = result.duplicate()
	return result

static func effective_weapon(unit, target = null) -> Dictionary:
	return unit._effective_native_weapon(target)

static func is_repair_ifv(unit) -> bool:
	return unit.unit_id == "FV" and float(unit._active_weapon().get("damage", 0)) < 0.0

static func refresh_ifv_art(unit) -> void:
	if unit.unit_id != "FV": return
	preload("res://scripts/units/progression_expansion_2.gd").crew_changed(unit)
	var mode := 0
	if not unit.logistics.passengers.is_empty() and alive(unit.logistics.passengers[0]): mode = int(source(unit.logistics.passengers[0]).get("IFVMode", 0))
	var turret := 0
	var row := source(unit)
	for key in row:
		if str(key).ends_with("TurretWeapon") and int(row[key]) == mode:
			turret = int(row.get(str(key).trim_suffix("Weapon") + "Index", 0))
	var id := "FV_tur" + (str(turret) if turret > 0 else "")
	var art := RA2Art.art(id)
	if not art.is_empty():
		unit._ra2_tur = art
		if not art.has("img"):
			var pixels: Image = art.tex.get_image()
			if pixels.is_compressed(): pixels.decompress()
			art.img = pixels
	var descriptor := RA2Art.weapon_descriptor("FV_mode" + str(turret) if turret > 0 else "FV")
	if not descriptor.is_empty(): unit._weapon_art = descriptor
	unit.queue_redraw()

static func install(unit) -> void:
	# Membership follows immutable unit capabilities; allegiance, life and range
	# are still checked live. Avoid scanning every tank for every hidden target.
	if flag(unit, "DetectDisguise"): unit.add_to_group("disguise_detectors")
	if infantry(unit): unit.add_to_group("disguise_contact_infantry")
	if unit.unit_id == "MGTK": update_mirage_tree(unit)
	# Also normalize legacy saved ability arrays; C4 remains an attack behavior.
	unit.skills = unit.skills.filter(func(ability): return ability.id != "allied_c4")
	# GI/GGI already expose an innate deployment toggle. Old loadouts and
	# snapshots may still contain the equivalent extension ability; normalize
	# the runtime list without changing stored loadouts or other skill state.
	# The SEAL used to receive this extension ability despite having no deploy command.
	if unit.unit_id in ["E1", "GGI", "GHOST"]:
		unit.skills = unit.skills.filter(func(ability): return ability.id != "ap_deploy")
	var definitions: Array = []
	if unit.data.has("soviet_ra3"):
		definitions.append(["soviet_"+unit.unit_id.to_lower(),preload("res://scripts/units/ra3_soviet.gd").LABELS[unit.unit_id],unit.data.desc,unit.unit_id=="R3REAPER"])
	if unit.data.has("cnc4_model"):
		# Snapshot skills may have been installed with a different command set.
		var allowed := [Cnc4GdiAbilities.primary_for(unit.unit_id),Cnc4GdiAbilities.special_for(unit.unit_id)]
		unit.skills = unit.skills.filter(func(skill): return not Cnc4GdiAbilities.handles_id(skill.id) or skill.id in allowed)
		for crow in Cnc4GdiAbilities.definitions_for(unit):
			definitions.append(crow)
	if Ra3Mirage.handles(unit): definitions.append(["ra3_field", "幻影场", "开启后停火，隐藏附近友方地面部队。", false])
	if unit.unit_id == Ra3Expansion.FUTURE: definitions.append(["ra3_riot", "暴乱光束", "指定位置，准备后双束交叉扫射。", true])
	if unit.unit_id == Ra3Expansion.HARBINGER: definitions.append(["ra3_gunship", "切换武器", "切换对撞炮与前部机炮。", false])
	match unit.unit_id:
		"E1": definitions = [["deploy", "卧倒据守", "部署机枪，固定射击；再次点击起身。", false]]
		"ENGINEER", "SENGINEER", "YENGINEER", "R3S_ENG": definitions = [["engineer", "工程作业", "选择敌方可占领建筑、己方受损建筑，或断桥的维修小屋。到达后占领或完全修复，消耗工程师。可拆除己方目标上的 C4。"+("右键己方游隼迫降机体，连续维修 5 秒提前救起，此项不消耗工程师。" if BattleRequest.extensions_enabled() else ""), true]]
		"SPY": definitions = [["disguise", "伪装", "选择敌方步兵复制外观；警犬和识破伪装单位能发现间谍。", true], ["infiltrate", "渗透", "进入敌方矿场窃款、电厂断电、兵营或战车工厂获得训练；渗透作战实验室窃取对应阵营科技，空指部清除敌方地图探索，超武建筑重置充能。", true]]
		"FV": definitions = [["unload", "卸下乘员", "卸下乘员并恢复导弹。步兵右键登车，按乘员类型切换武器；工程师变为维修车。", false]]
	if infantry_teleporter(unit):
		definitions.append(["chrono", "超时空移动", "选择空闲地面传送；距离越远，抵达后恢复所需时间越长。", true])
	if unit.unit_id == "PTROOP":
		definitions.append(["release", "解除控制", "释放当前心灵控制的单位。心控者死亡也会解除控制。", false])
	if unit.unit_id == "MGTK":
		definitions.append(["mirage", "静止伪装", "开关自动伪装；静止时伪装，移动、开火或受伤后显形。", false])
	var native: Array[Ability] = []
	for row in definitions:
		var id: String = "allied_" + row[0]
		var exists := false
		for current in unit.skills:
			if current.id == id: exists = true
		if exists: continue
		var ability := Ability.new()
		ability.setup({"id": id, "name": row[1], "desc": row[2], "effect": id, "radius": 1.0 if row[3] else 0.0, "target": "enemies"})
		if id==Ra3Expansion.BEAM: ability.radius=preload("res://scripts/units/ra3_riot.gd").range_limit()
		if id=="allied_soviet_r3reaper":ability.radius=300.0
		if Cnc4GdiAbilities.handles_id(id): Cnc4GdiAbilities.setup_ability(ability,unit)
		native.append(ability)
	unit.skills = native + unit.skills
	unit._has_active_skills = not unit.skills.is_empty()

static func info(unit, ability) -> Dictionary:
	if ability.id == "allied_special" and unit.unit_id == "SCHP":
		return {"id": ability.id, "name": "收炮起飞" if unit.is_deployed() else "部署火炮",
			"desc": "部署后原地使用火炮；收炮起飞后恢复移动。降落需要空地，展开或收起期间不能再次切换。",
			"ready": unit.ability_ready(UnitSkillLayout.index(unit, 2)), "cd_left": 0.0, "cooldown": 0.0,
			"cd_frac": 0.0, "active": unit.is_deployed(), "toggle": true, "glyph": "deploy"}
	if ability.id == "allied_special" and not unit.deploy_building_id().is_empty():
		return {"id":ability.id,"name":"选址展开","desc":"左键选择可达的地基，基地车驶至指定位置后展开。点击已选基地车可原地展开。","ready":unit.ability_ready(UnitSkillLayout.index(unit,2)), "icon":GameData.ra2_cameo_path(unit.unit_id)}

	if Cnc4GdiAbilities.handles_id(ability.id): return Cnc4GdiAbilities.info(unit, ability)
	if ability.id.begins_with("allied_soviet_"):return preload("res://scripts/units/ra3_soviet.gd").ability(unit)
	if ability.id in [Ra3Expansion.BEAM, Ra3Expansion.TOGGLE]: return Ra3Expansion.info(unit)
	if ability.id == Ra3Mirage.SKILL: return Ra3Mirage.info(unit)
	var active: bool = unit._deployed if ability.id == "allied_deploy" else bool(unit.special.get("mirage_enabled", true)) if ability.id == "allied_mirage" else false
	return {"id": ability.id, "name": ("起身" if active else "卧倒据守") if ability.id == "allied_deploy" else ability.display_name,
		"desc": ability.desc, "ready": alive(unit) and unit.embarked_in == null and not frozen(unit) and unit._stun_timer <= 0.0,
		"cd_left": 0.0, "cooldown": 0.0, "cd_frac": 0.0, "active": active, "toggle": ability.id in ["allied_deploy", "allied_mirage"],
		"glyph": "deploy" if ability.id == "allied_deploy" else "repair" if ability.id == "allied_engineer" else "attack"}

static func use(unit, id: String, target = null, point := Vector2.INF) -> bool:
	if preload("res://scripts/units/tanya_talents.gd").locked(unit):return false
	if Cnc4GdiAbilities.handles_id(id): return Cnc4GdiAbilities.use(unit, id, point)
	if unit.data.has("soviet_ra3") and id=="allied_soviet_"+unit.unit_id.to_lower():return preload("res://scripts/units/ra3_soviet.gd").use(unit,point)
	if id in [Ra3Expansion.BEAM, Ra3Expansion.TOGGLE]: return Ra3Expansion.use(unit, point)
	if id == Ra3Mirage.SKILL: return Ra3Mirage.toggle(unit)
	if not alive(unit) or unit.embarked_in != null or unit._stun_timer > 0.0 or frozen(unit): return false
	if id == "allied_engineer" and alive(target) and preload("res://scripts/units/civilian_orders.gd").can_repair(unit,target): id = "allied_bridge"
	match id:
		"ivan_bridge":
			if not can_order(unit, target, id): return false
			unit.order_move(approach(unit, target), true)
			unit.attack_target = target
			unit.attack_ordered = true
			unit.attack_move = false
			return true
		"allied_special": return unit.deploy()
		"allied_deploy": return unit.deploy()
		"allied_unload": return unit.logistics.request_unload()
		"allied_release":
			release_control(unit)
			return true
		"allied_mirage":
			unit.special.mirage_enabled = not bool(unit.special.get("mirage_enabled", true))
			unit.special.reveal = 1.0
			update_mirage_tree(unit)
			return true
		"allied_chrono": return teleport(unit, point)
		"allied_disguise":
			if not can_order(unit, target, id): return false
			unit.order_stop()
			unit.special.disguise = target.unit_id
			if unit.side == "ally": Events.emit_message("伪装：" + target.display_name, Color(0.7, 0.95, 1.0))
			Ra2Sfx.play_voice(unit.data, "attack", unit.global_position, 250)
			unit.queue_redraw()
			return true
	if not can_order(unit, target, id): return false
	var explicit_c4:bool=id=="allied_c4" and unit.attack_ordered
	unit.order_move(approach(unit, target))
	if explicit_c4:unit.special.c4_explicit=true
	unit.attack_target = null
	unit.special.action = id
	unit.special.target = target
	if id in ["allied_engineer", "allied_bridge"] and target is Building and not BattleRequest.friendly(target.side, unit.side):
		var civilian := preload("res://scripts/units/civilian_orders.gd")
		unit.special.fog_target_point = target.global_position
		unit.special.fog_target_radius = target.radius
		unit.special.fog_target_cursor = "repair" if (id == "allied_bridge" or civilian.civilian_garrison(target)) else "enter"
		unit.special.fog_target_footprint = target.footprint_poly()
	Ra2Sfx.play_voice(unit.data, "attack" if id == "allied_c4" else "move", unit.global_position, 250)
	return true

static func is_engineer(unit) -> bool:
	return unit is Unit and unit.unit_id in ["ENGINEER", "SENGINEER", "YENGINEER", "R3S_ENG", "C4GDI_ENGINEER"]

static func can_use_fog_engineer(unit) -> bool:
	return alive(unit) and is_engineer(unit) and unit.embarked_in == null and unit._stun_timer <= 0.0 and not frozen(unit)

static func building_capturable(target) -> bool:
	if not target is Building: return false
	var row: Dictionary = GameData.ra2_source_buildings.get(target.building_id, {})
	if target.data.get("hollywood_art", false) and not target.data.has("capturable") and not row.has("capturable"):
		var native := preload("res://scripts/core/yr_death_rules.gd")
		return native.flag(native.type_data(target.building_id), "capturable")
	return target.data.get("capturable", row.get("capturable", false)) == true

static func use_fog_engineer(unit, site: Dictionary) -> bool:
	if preload("res://scripts/units/tanya_talents.gd").locked(unit): return false
	if not can_use_fog_engineer(unit): return false
	var world = unit._battle_world()
	if world == null: return false
	var fog_point = site.get("point")
	var cursor: String = str(site.get("cursor", ""))
	if not fog_point is Vector2 or not fog_point.is_finite() or cursor not in ["enter", "repair"]: return false
	if world.position_visible_to(unit.side, fog_point):
		var match_info := _find_visible_fog_engineer_target(unit, world, fog_point, null, cursor)
		if match_info.is_empty(): return false
		return use(unit, str(match_info.action), match_info.target)
	if not world.position_explored_by(unit.side, fog_point): return false
	var radius := maxf(1.0, float(site.get("radius", 32.0)))
	var footprint: PackedVector2Array = site.get("footprint", PackedVector2Array()) if site.get("footprint") is PackedVector2Array else PackedVector2Array()
	unit.order_move(_fog_approach(unit, fog_point, radius, footprint))
	unit.attack_target = null
	unit.special.action = "allied_engineer"
	unit.special.erase("target")
	unit.special.fog_target_point = fog_point
	unit.special.fog_target_radius = radius
	unit.special.fog_target_cursor = cursor
	unit.special.fog_target_footprint = footprint
	Ra2Sfx.play_voice(unit.data, "move", unit.global_position, 250)
	return true

static func can_order(unit, target, id: String) -> bool:
	return _valid_order_pair(unit, target, id) and _action_allowed(unit, target, id)

static func _valid_order_pair(unit, target, action := "") -> bool:
	if not alive(unit) or not alive(target) or unit == target: return false
	var world = unit._battle_world()
	if world == null: return false
	if action=="allied_engineer" and unit.unit_id=="YENGINEER" and unit.side=="enemy" and world.mission.get("id")=="yr_time_shift" and unit.special.get("shift_reactor_fixer",false) and target is Building and target.special.get("shift_reactor_repair_target",false):
		return target.side=="enemy" # The scripted engineer knows its own reactor; never retake a captured one.
	if action == "allied_engineer" and unit.unit_id == "YENGINEER" and unit.side == "enemy" and world.mission.get("id") == "yr_time_shift" and unit.special.get("shift_plant") == target:
		return true
	if action == "allied_engineer" and world.mission.get("id") == "yr_allied_first" and unit.side == "enemy" and target is Building and target.side == "ally" and unit.special.get("allied_first_retake", "") == target.building_id and target.building_id.begins_with("CAPOWR0"):
		return true # The scenario gives this patrol the assigned plant location.
	if action=="allied_bridge" and world.mission.get("id")=="yr_hollywood" and unit.side=="enemy" and unit.special.get("hollywood_bridge_target")==target:
		return true # The scripted fixer knows its designated hut.
	if action=="allied_engineer" and world.mission.get("id")=="yr_allied_finale" and unit.side=="enemy" and unit.special.has("finale_oil_wp") and target==world.AlliedFinale.Branches.oil(world,int(unit.special.finale_oil_wp)):
		return true # The original team is ordered to capture this exact waypoint site.
	return world.actor_visible_to(unit.side, target)

static func _action_allowed(unit, target, id: String) -> bool:
	if id=="allied_c4" and target is Building and target.is_protected_mission_plant(): return false
	if target.special.get("expedition_protected",false) and id in ["allied_engineer","allied_c4","allied_infiltrate"]:return false
	match id:
		"ivan_bridge":
			return unit.unit_id in ["IVAN", "CIVAN"] and target is Building and target.special.get("bridge_repaired", false) and preload("res://scripts/units/soviet_specials.gd").accepts_bomb(unit, target)
		"tesla_charge": return preload("res://scripts/units/tesla_support.gd").accepts(unit,target)
		"yuri_recycle": return target is Building and target.building_id == "YAGRND" and target.side == unit.side and target.battle.skirmish and target.is_operational() and unit.embarked_in == null and not unit.is_air and not unit.is_naval and unit.logistics.passengers.is_empty() and not unit.special.get("expedition_mission_unit", false)
		"allied_garrison": return preload("res://scripts/units/civilian_orders.gd").can_enter(unit, target)
		"allied_bridge": return preload("res://scripts/units/civilian_orders.gd").can_repair(unit, target)
		"allied_disguise":
			return unit.unit_id == "SPY" and unit.embarked_in == null and unit._stun_timer <= 0.0 and not frozen(unit) \
				and infantry(target) and not BattleRequest.friendly(target.side,unit.side) and target.embarked_in == null
		"cnc4_tunnel_enter":
			return Cnc4DefenseSystems.can_enter_tunnel(unit, target)
		"allied_engineer":
			if unit.unit_id not in ["ENGINEER", "SENGINEER", "YENGINEER", "R3S_ENG", "C4GDI_ENGINEER"]: return false
			if preload("res://scripts/units/peregrine_service.gd").engineer_allowed(unit,target):return true
			if preload("res://scripts/units/civilian_orders.gd").can_repair(unit,target): return true
			if BattleRequest.friendly(target.side,unit.side) and (target.special.has("c4_left") or target.special.has("ivan_bomb")): return true
			if not target is Building or target.under_construction: return false
			if unit.unit_id == "C4GDI_ENGINEER":
				return not BattleRequest.friendly(target.side,unit.side) and building_capturable(target)
			if preload("res://scripts/units/civilian_orders.gd").civilian_garrison(target) and target.side in [unit.side, "neutral"]: return target.hp < target.max_hp
			if BattleRequest.friendly(target.side,unit.side): return target.hp < target.max_hp
			return building_capturable(target)
		"allied_c4":
			return CommandoCombat.building_c4(unit, target) and (unit.fire_stance != "none" or unit.attack_ordered or unit.special.get("c4_explicit",false))
		"allied_infiltrate":
			return unit.unit_id == "SPY" and target is Building and not BattleRequest.friendly(target.side,unit.side) and not target.under_construction and (target.special.has("hollywood_plant") or target.building_id in SPY_POWER or target.building_id in SPY_REFINERIES or TRAINING_SITES.has(target.building_id) or STOLEN_LABS.has(target.building_id) or preload("res://scripts/units/spy_operations.gd").supported(target))
		"allied_repair":
			if unit.data.get("cnc4_healer", false):
				return Cnc4GdiAbilities.can_repair(unit, target)
			return is_repair_ifv(unit) and target is Unit and not infantry(target) and not target.is_air and BattleRequest.friendly(target.side,unit.side) and target.hp < target.max_hp and target.embarked_in == null
	return false

static func default_order(unit, target) -> String:
	if not _valid_order_pair(unit, target): return ""
	for action in ["yuri_recycle", "cnc4_tunnel_enter", "ivan_bridge", "tesla_charge", "allied_garrison", "allied_bridge", "allied_engineer", "allied_infiltrate", "allied_repair"]:
		if _action_allowed(unit, target, action): return action
	return ""

static func approach(unit, target) -> Vector2:
	var direction: Vector2 = target.global_position.direction_to(unit.global_position)
	if direction.is_zero_approx(): direction = Vector2.RIGHT
	var reach: float = target.footprint_clearance(direction) if target is Building else target.radius
	return target.global_position + direction * (reach + unit.radius + 10.0)

static func cancel(unit) -> void:
	unit.special.erase("convoy_press_order")
	if unit.special.has("convoy"):unit.special.convoy.erase("press")
	unit.special.erase("leizhu_court_order")
	unit.special.erase("peregrine_hunt_order")
	unit.special.erase("walker_approach")
	preload("res://scripts/units/ra3_riot.gd").cancel_approach(unit)
	unit.special.erase("pounce")
	ForceFire.clear(unit)
	CommandoCombat.cancel_entry(unit)
	unit.special.erase("action")
	unit.special.erase("target")
	unit.special.erase("fog_target_point")
	unit.special.erase("fog_target_radius")
	unit.special.erase("fog_target_cursor")
	unit.special.erase("fog_target_footprint")
	unit.special.erase("c4_resume")
	unit.special.erase("c4_explicit")
	unit.special.erase("commando_resume")
	release_temporal(unit)

static func consume(unit) -> void:
	# Entering a building consumes the actor without death audio, kill credit or unit-lost.
	unit._dead = true
	unit.hp = 0.0
	unit._battle_world().selected_units.erase(unit)
	for group in ["combatants", "ground_units", "allies", "enemies", "ally_targets", "enemy_targets"]:
		unit.remove_from_group(group)
	unit.hide()
	unit.queue_free()

static func _apply_control_paint(actor, owner: String, source) -> void:
	actor.special.erase("control_paint")
	if is_instance_valid(source) and (source is Unit or source is Building):
		var paint := HouseColor.paint_identity(source, owner, actor)
		if not paint.is_empty():
			actor.special["control_paint"] = paint

static func change_side(actor, owner: String, refresh_world := true, keep_garrison := false, source = null) -> void:
	if actor.side == owner: return
	var old_side: String = actor.side
	actor.special.erase("dominator_source")
	if actor.special.has("controller"):
		var current_ctrl = actor.special.get("controller")
		if not is_instance_valid(current_ctrl) or current_ctrl != source or current_ctrl.side != owner:
			actor.special.erase("controller")
			actor.special.erase("original_side")
			actor.special.erase("mind_control_link_left")
	if actor.special.has("psi_controller") or actor.special.has("psi_original_side"):
		var psi_ctrl = actor.special.get("psi_controller")
		if not is_instance_valid(psi_ctrl) or psi_ctrl != source or psi_ctrl.side != owner:
			var marker = actor.get_node_or_null("YurikoGuardMarker")
			if marker != null:
				actor.remove_child(marker)
				marker.queue_free()
			actor.special.erase("psi_controller")
			actor.special.erase("psi_original_side")
			actor.special.erase("psi_guard_offset")
	_apply_control_paint(actor, owner, source)
	var world = actor._battle_world() if actor is Unit else actor.battle
	if actor is Building:
		release_control(actor)
		if not keep_garrison and actor.data.has("garrison_slots") and not actor.special.get("occupants", []).is_empty():
			preload("res://scripts/units/civilian_orders.gd").evacuate(actor,true)
		if actor.side=="enemy" and world.mission.get("id")=="yr_head_games" and actor.building_id in ["NACNST","GACNST","YACNST"]:
			world.allied_state["s07_no_yard_%d"%int(actor.special.get("head_games_wing",-1))]=true
		actor.special.has_been_captured = true
		if owner != "enemy" and world.mission.get("id") == "yr_time_shift" and actor.building_id in world.TimeShift.POWER_PLANTS:
			actor.special.erase("yuri_power")
		while not actor.production.is_empty(): actor.cancel_at(0)
		actor.set_repairing(false)
	else:
		actor.order_stop()
		for passenger in actor.logistics.passengers:
			if alive(passenger):
				passenger.side = owner
				_apply_control_paint(passenger, owner, source)
				preload("res://scripts/expedition/elite_tactics.gd").ownership_changed(passenger)
				passenger.refresh_house_color()
	actor.side = owner
	preload("res://scripts/expedition/elite_tactics.gd").ownership_changed(actor)
	if actor is Building:
		world.invalidate_building_membership()
		preload("res://scripts/rules/joint_ra2_production.gd").sync_catalog(actor)
		preload("res://scripts/expedition/rules.gd").sync_training_permits(actor)
	if world is Battle: world.invalidate_ai_population()
	BattleRequest.sync_house_groups(actor)
	preload("res://scripts/world/brutal_three.gd").grant(actor)
	if actor is Building: SupportSystems.join_charge(actor)
	if actor is Building and actor.building_id == "CAOILD" and (owner in ["ally", "enemy"] or BattleRequest.house_teams.has(owner)):
		if BattleRequest.is_ai_house(owner) and actor.position == world.allied_state.get("oil_mid_point", Vector2.INF):
			world.ai_decisions(owner).erase("oil_engineer_losses")
			world.ai_decisions(owner).erase("oil_retry_left")
		if not actor.special.get("oil_claimed", false):
			actor.special.oil_claimed = true
			world.credit_side(world.economy_owner(actor), float(actor.data.oil_startup))
		if owner == "ally":
			Ra2Sfx.play_player_eva(world, "EVA_TechBuildingCaptured")
			Events.emit_message("已占领科技钻油井，可在附近建造")
	if actor is Building and actor.building_id=="CAMACH" and owner=="ally" and world.mission.get("id")=="yr_allied_finale":
		Ra2Sfx.play_player_eva(world, "EVA_TechBuildingCaptured")
		Events.emit_message("已占领机械维修厂，受损的己方车辆会持续恢复耐久。")
	actor.attack_target = null
	for group in ["allies", "enemies", "ally_targets", "enemy_targets"]: actor.remove_from_group(group)
	if (owner in ["ally", "enemy"] or BattleRequest.house_teams.has(owner)):
		actor.add_to_group("enemy_targets" if owner == "ally" else "ally_targets")
		actor.add_to_group("allies" if owner == "ally" else "enemies")
	if actor is Building:
		actor.remove_from_group("ally_buildings"); actor.remove_from_group("enemy_buildings")
		if (owner in ["ally", "enemy"] or BattleRequest.house_teams.has(owner)): actor.add_to_group("ally_buildings" if owner == "ally" else "enemy_buildings")
	if actor is Unit and is_instance_valid(world.skirmish_ai):
		world.skirmish_ai._army.erase(actor)
		if owner == "enemy" and not actor.is_harvester and actor.deploy_building_id().is_empty(): world.skirmish_ai._army.append(actor)
	if actor is Unit and actor.embarked_in != null:
		BattleRequest.sync_unit_target_groups(actor,false)
	var selection_affected: bool = world.selected_units.has(actor) or world.selected_building == actor or world.inspected_drones.has(actor)
	actor.refresh_house_color()
	actor.set_selected(false)
	world.selected_units.erase(actor)
	if world.selected_building == actor: world.selected_building = null
	if refresh_world:
		var ally_affected := old_side == "ally" or owner == "ally"
		refresh_after_side_changes(world, selection_affected or ally_affected, ally_affected)

static func refresh_after_side_changes(world, refresh_selection := true, refresh_production := true) -> void:
	world._update_power()
	if refresh_selection: world._emit_selection()
	if refresh_production: Events.production_queue_changed.emit()

static func _fog_approach(unit, point: Vector2, radius: float, footprint := PackedVector2Array()) -> Vector2:
	var direction: Vector2 = point.direction_to(unit.global_position)
	if direction.is_zero_approx(): direction = Vector2.RIGHT
	if footprint.size() >= 3:
		var local: Vector2 = unit.global_position - point
		var best := Vector2.ZERO
		var best_d := INF
		for i in footprint.size():
			var seg := Geometry2D.get_closest_point_to_segment(local, footprint[i], footprint[(i + 1) % footprint.size()])
			var d := local.distance_squared_to(seg)
			if d < best_d:
				best_d = d
				best = seg
		return point + best + direction * (unit.radius + 10.0)
	return point + direction * (radius + unit.radius + 10.0)

static func _fog_engineer_matches_intent(unit, target: Building, action: String, expected_cursor: String) -> bool:
	if expected_cursor.is_empty(): return true
	var civilian := preload("res://scripts/units/civilian_orders.gd")
	var actual_cursor := "repair" if (action == "allied_bridge" or BattleRequest.friendly(target.side, unit.side) or (target.side == "neutral" and civilian.civilian_garrison(target))) else "enter"
	return actual_cursor == expected_cursor

static func _find_visible_fog_engineer_target(unit, world, fog_point: Vector2, preferred, expected_cursor: String) -> Dictionary:
	var candidates: Array = []
	if alive(preferred) and preferred is Building and preferred.global_position.distance_squared_to(fog_point) <= 4.0:
		candidates.append(preferred)
	for b in world.buildings:
		if b != preferred and alive(b) and b.global_position.distance_squared_to(fog_point) <= 4.0:
			candidates.append(b)
	var civilian := preload("res://scripts/units/civilian_orders.gd")
	for cand: Building in candidates:
		if not world.actor_visible_to(unit.side, cand): continue
		var real_action := "allied_bridge" if civilian.can_repair(unit, cand) else "allied_engineer"
		if not can_order(unit, cand, real_action): continue
		if not _fog_engineer_matches_intent(unit, cand, real_action, expected_cursor): continue
		return {"target": cand, "action": real_action}
	return {}

## Returns -1 when a live visible building is bound and ready for normal entry,
## 1 while still marching toward the explored fog memory, or 0 when cancelled.
static func _resolve_fog_engineer(unit, target, delta: float) -> int:
	var world = unit._battle_world()
	var fog_point = unit.special.get("fog_target_point")
	if world == null or not fog_point is Vector2 or not fog_point.is_finite() or not is_engineer(unit):
		cancel(unit)
		return 0
	if world.position_visible_to(unit.side, fog_point):
		var match_info := _find_visible_fog_engineer_target(unit, world, fog_point, target, str(unit.special.get("fog_target_cursor", "")))
		if match_info.is_empty():
			cancel(unit)
			unit.velocity = Vector2.ZERO
			unit.has_move_order = false
			return 0
		unit.special.target = match_info.target
		unit.special.action = match_info.action
		return -1
	if not world.position_explored_by(unit.side, fog_point):
		cancel(unit)
		unit.velocity = Vector2.ZERO
		unit.has_move_order = false
		return 0
	var radius := maxf(1.0, float(unit.special.get("fog_target_radius", 32.0)))
	var footprint: PackedVector2Array = unit.special.get("fog_target_footprint", PackedVector2Array()) if unit.special.get("fog_target_footprint") is PackedVector2Array else PackedVector2Array()
	var destination := _fog_approach(unit, fog_point, radius, footprint)
	var reach: float = unit.radius + 24.0
	if unit.global_position.distance_to(destination) > reach:
		unit._go_to(destination, delta, 4.0)
		unit._face_if_moving()
		unit._move_water_safe()
		return 1
	# Reached the remembered site without regaining real vision (e.g. gap shroud): never capture blind.
	cancel(unit)
	unit.velocity = Vector2.ZERO
	unit.has_move_order = false
	return 0

static func tick_action(unit, delta: float) -> bool:
	var target = unit.special.get("target")
	var action: String = unit.special.get("action", "")
	if action.is_empty(): return false
	if action == "allied_c4": return CommandoCombat.tick_c4(unit, delta)
	if not can_order(unit, target, action):
		if action in ["allied_engineer", "allied_bridge"] and unit.special.has("fog_target_point"):
			var resolved := _resolve_fog_engineer(unit, target, delta)
			if resolved >= 0: return resolved == 1
			target = unit.special.get("target")
			action = unit.special.get("action", "")
		else:
			cancel(unit)
			return false
	elif action in ["allied_engineer", "allied_bridge"] and unit.special.has("fog_target_cursor") and target is Building \
			and not _fog_engineer_matches_intent(unit, target, action, str(unit.special.get("fog_target_cursor", ""))):
		cancel(unit)
		unit.velocity = Vector2.ZERO
		unit.has_move_order = false
		return false
	if action=="allied_engineer" and target is Unit and target.special.has("peregrine") and target.special.has("hero_wreck"):
		return preload("res://scripts/units/peregrine_service.gd").engineer_tick(unit,target,delta)
	if action == "tesla_charge":
		preload("res://scripts/units/tesla_support.gd").tick(unit,target,delta)
		return true
	var destination := approach(unit, target)
	var reach: float = unit.attack_range if action == "allied_repair" else unit.radius + 24.0
	var cnc4_repair: bool = action == "allied_repair" and unit.data.get("cnc4_healer", false)
	if cnc4_repair:
		reach = Cnc4GdiAbilities.repair_range(unit, target)
	var distance: float = unit.global_position.distance_to(target.global_position) if action == "allied_repair" else unit.global_position.distance_to(destination)
	if distance > reach:
		# The navigation grid can end outside the exact building approach point.
		# Hand off only the final nearby segment to physical movement, otherwise
		# the unit keeps steering back to that already-reached grid waypoint.
		var final_entry_step: bool = (action == "allied_engineer" and target is Building or action in ["allied_infiltrate", "allied_garrison", "allied_bridge"]) and distance <= PathService.CELL * 2.0 \
			and unit._path_pts.size() >= 2 and unit._path_i >= unit._path_pts.size() - 1 \
			and (unit.position.distance_to(unit._path_pts[-1]) <= reach or distance < unit._path_pts[-1].distance_to(destination))
		if final_entry_step: unit._move_toward(destination, delta, false)
		else: unit._go_to(destination, delta, 4.0)
		unit._face_if_moving()
		unit._move_water_safe()
		return true
	if action in ["allied_infiltrate", "allied_garrison", "allied_bridge"] and not enter_infiltration_target(unit, target, delta):
		return true
	unit.velocity = Vector2.ZERO
	unit.has_move_order = false
	if action == "yuri_recycle":
		var salvage: int = int(preload("res://scripts/core/yr_death_rules.gd").type_data(unit.unit_id).get("soylent", unit.data.get("cost", 0)))
		target.battle.credit_side(unit.side, salvage)
		target.play_special()
		preload("res://scripts/world/yuri_support.gd").play_building_fx(target.battle, "grinder", target.art_center(), target.position, salvage)
		consume(unit)
		return true
	if action == "cnc4_tunnel_enter":
		Cnc4DefenseSystems.enter_tunnel(unit, target)
		return true
	if action == "allied_garrison":
		preload("res://scripts/units/civilian_orders.gd").enter(unit, target)
		return true
	if action == "allied_bridge":
		if preload("res://scripts/world/civilian_sites.gd").repair(target) and unit.side == "ally":
			Ra2Sfx.play_player_eva(target.battle, "EVA_BridgeRepaired")
		consume(unit)
		return true
	if action == "allied_repair":
		if cnc4_repair:
			return true # 与自动维修共用计时器。
		unit.special.repair_left = float(unit.special.get("repair_left", 0.0)) - delta
		if unit.special.repair_left <= 0.0:
			var w: Dictionary = unit._active_weapon()
			preload("res://scripts/units/soviet_advanced.gd").cleanse(target, true)
			target.heal(absf(float(w.damage)), unit)
			unit.special.repair_left = float(w.cooldown)
			Ra2Sfx.play_weapon(w, unit.global_position)
			var repair_arc := Effects.spawn_beam(unit._weapon_muzzle(), target.global_position, Color(0.7, 0.9, 1), "tesla", 1.4, 0.25)
			if unit.unit_id == "FV": Effects.bind_stage(repair_arc, unit, target, unit._battle_world())
		return true
	if action == "allied_engineer":
		if BattleRequest.friendly(target.side,unit.side) and target.special.has("ivan_bomb"):
			preload("res://scripts/units/soviet_specials.gd").remove_bomb(target,false)
			cancel(unit)
			Effects.spawn_text(target.global_position, "已拆除伊文炸弹", Color.LIGHT_GREEN)
			return true
		if BattleRequest.friendly(target.side,unit.side) and target.special.has("c4_left"):
			target.special.erase("c4_left"); target.special.erase("c4_owner")
			target.special.erase("c4_secondary");target.special.erase("c4_side")
			TemporalVisual.sync(target)
			cancel(unit)
			Effects.spawn_text(target.global_position, "已拆除 C4", Color(0.5, 1, 0.8))
			return true
		if BattleRequest.friendly(target.side,unit.side) or preload("res://scripts/units/civilian_orders.gd").civilian_garrison(target): target.hp = target.max_hp; target.queue_redraw()
		else:
			# Credit the mission's power contest only when the engineer finishes entering.
			if unit.unit_id == "YENGINEER" and unit.side == "enemy" and unit.special.get("shift_plant") == target:
				target.special.yuri_power = true
			if unit.side=="enemy" and target.battle.mission.get("id")=="yr_time_shift" and unit.special.has("shift_global_house"):
				target.special.time_shift_native_house=unit.special.shift_global_house
			if unit.side=="enemy" and target.battle.mission.get("id")=="yr_allied_finale":
				if unit.special.has("finale_oil_wp") and target.building_id=="CAOILD": target.special.allied_finale_room="Yuri3"
				elif unit.special.has("finale_engineer_rush"): target.special.allied_finale_room=unit.special.allied_finale_room
			if unit.side == "enemy" and target.battle.mission.get("id") == "yr_deja_vu":
				var dv_room := str(unit.special.get("deja_vu_room", "BadGuy1 House"))
				target.special.deja_vu_room = dv_room
				if target.special.get("deja_vu_refinery", false) and target.battle.allied_state.has("deja_vu"):
					target.battle.allied_state.deja_vu["refinery_owner"] = dv_room
			var previous_side: String = target.side
			change_side(target, unit.side, true, false, unit)
			var already_announced: bool = target.building_id == "CAOILD" or (target.building_id == "CAMACH" and target.battle.mission.get("id") == "yr_allied_finale")
			if unit.side == "ally" and not already_announced:
				Ra2Sfx.play_player_eva(target.battle, "EVA_TechBuildingCaptured" if previous_side == "neutral" else "EVA_BuildingCaptured")
	elif action == "allied_infiltrate":
		resolve_infiltration(unit, target)
		return true
	if unit.unit_id == "C4GDI_ENGINEER":
		cancel(unit)
		Cnc4GdiFx.spawn_ability_cast_burst(target.global_position, Color(0.45, 0.92, 1.0, 0.92), 46.0)
		Ra2Sfx.play_voice(unit.data, "attack", unit.global_position, 200)
		return true
	consume(unit)
	return true

static func resolve_infiltration(unit, target) -> void:
	var world = unit._battle_world()
	var thief: String = unit.side
	var victim: String = target.side
	var id: String = target.building_id
	var at: Vector2 = target.global_position
	# Finish the order before synchronous HUD/economy listeners can run it twice.
	cancel(unit)
	consume(unit)
	if target.special.has("hollywood_plant") and thief == "ally": target.special.hollywood_infiltrated = true
	var result := "EVA_BuildingInfiltrated"
	var warning := ""
	if id in SPY_REFINERIES:
		var percent := clampf(float(GameData.allied_capabilities.get("general", {}).get("SpyMoneyStealPercent", 0.5)), 0.0, 1.0)
		if not world.skirmish and world.mission.get("id") in ["yr_time_shift","yr_hollywood","yr_head_games","yr_deja_vu"]: percent=0.05 # Retail map [General] overrides.
		var stolen: float = world.transfer_spy_funds(world.economy_owner(target), world.economy_owner(unit), percent, at)
		if stolen > 0.0:
			result = "EVA_BuildingInfCashStolen"
			warning = "EVA_CashStolen"
	elif id in SPY_POWER:
		world.allied_state["blackout_" + victim] = float(GameData.allied_capabilities.get("general", {}).get("SpyPowerBlackout", 1000)) / 15.0
		result = "EVA_BuildingInfiltratedPowerSabotaged"
		warning = "EVA_PowerSabotaged"
	elif STOLEN_LABS.has(id):
		var key := "stolen_" + thief + "_" + str(STOLEN_LABS[id])
		if not world.allied_state.get(key, false):
			result = "EVA_BuildingInfTechStolen"
			warning = "EVA_TechnologyStolen"
		world.allied_state[key] = true
		Events.production_queue_changed.emit()
		if thief == "ally":
			Events.emit_message("实验室渗透成功：已窃取科技，前往兵营查看解锁单位。", Color(0.5, 1.0, 0.75))
	elif TRAINING_SITES.has(id):
		var key := "training_" + thief + "_" + str(TRAINING_SITES[id])
		if not world.allied_state.get(key, false):
			result = "EVA_NewTechnologyAcquired"
		world.allied_state[key] = true
	else:
		match preload("res://scripts/units/spy_operations.gd").resolve(world, target, victim):
			"radar":
				result = "EVA_BuildingInfRadarSabotaged"
				warning = "EVA_RadarSabotaged"
			"superweapon":
				warning = "EVA_BuildingInfiltrated"
	if thief == "ally":
		Ra2Sfx.play_player_eva(world, result)
	elif victim == "ally" and not warning.is_empty():
		Ra2Sfx.play_player_eva(world, warning)

static func enter_infiltration_target(unit, target, delta: float) -> bool:
	var footprint: PackedVector2Array = target.footprint_poly()
	if Geometry2D.is_point_in_polygon(unit.global_position - target.global_position, footprint): return true
	var direction: Vector2 = target.global_position.direction_to(unit.global_position)
	if direction.is_zero_approx(): direction = Vector2.RIGHT
	var point: Vector2 = target.global_position + direction * maxf(0.0, target.footprint_clearance(direction) - 8.0)
	var motion: Vector2 = unit.global_position.direction_to(point) * minf(unit.move_speed * delta, unit.global_position.distance_to(point))
	if not unit._domain_ok(unit.global_position + motion):
		unit.velocity = Vector2.ZERO
		return false
	unit._face(point)
	unit.velocity = motion / maxf(delta, 0.001)
	# Enter only the assigned building. Walls, other structures and units keep
	# their real collisions; no exception or entry-stage state survives a tick.
	var already_excluded: bool = unit.get_collision_exceptions().has(target)
	if not already_excluded: unit.add_collision_exception_with(target)
	unit.move_with_traffic_exceptions(motion)
	if not already_excluded: unit.remove_collision_exception_with(target)
	return Geometry2D.is_point_in_polygon(unit.global_position - target.global_position, footprint)

static func tick_actor(actor, delta: float, live_checked := false) -> bool:
	var is_unit := actor is Unit
	var keys_mutated := false
	if is_unit:
		var unit: Unit = actor
		if unit._is_allied_special_uid or not Ra3Mirage._source_ids.is_empty() or not Ra3Mirage.CloakVisual._active_ids.is_empty():
			var uid: String = unit.unit_id
			if uid == Ra3Mirage.ID or Ra3Mirage.CloakVisual.has_visual(unit) or Ra3Mirage.has_sources(unit.get_tree()):
				Ra3Mirage.tick(unit, BattleClock.native_delta(delta))
			if uid == Ra3Expansion.FUTURE or uid == Ra3Expansion.HARBINGER: Ra3Expansion.tick(unit, BattleClock.native_delta(delta))
	if not live_checked:
		if not is_instance_valid(actor) or actor.is_queued_for_deletion() or actor.hp <= 0.0 or actor._dead: return false
	elif actor._dead or actor.hp <= 0.0:
		return false
	var state: Dictionary = actor.special
	if state.is_empty() or (state.size() == 1 and (state.has("progression_v1") or state.has("progression_v2") or state.has("brutal_shield"))):
		if is_unit and (actor as Unit)._is_allied_special_uid and (actor as Unit).unit_id == "MGTK":
			var before_sz := state.size()
			update_mirage_tree(actor)
			if actor.special.size() != before_sz: keys_mutated = true
		if not TemporalVisual._active_ids.is_empty() and TemporalVisual.has_visual(actor):
			TemporalVisual.sync(actor)
		return keys_mutated
	var has_c4 := state.has("c4_left")
	var has_chrono := state.has("chrono_left")
	var has_temporal := state.has("temporal_by")
	if has_c4 or ((has_chrono or has_temporal) and frozen(actor)): actor.queue_redraw()
	if state.has("blackout"):
		var b_before: float = state.blackout
		var b_next := b_before - delta
		if b_next <= 0.0:
			state.erase("blackout")
			keys_mutated = true
			if b_before > 0.0: actor.queue_redraw()
		else:
			state.blackout = b_next
	if state.has("reveal"):
		var r_before: float = state.reveal
		var r_next := r_before - delta
		if r_next <= 0.0:
			state.erase("reveal")
			keys_mutated = true
			if r_before > 0.0: actor.queue_redraw()
		else:
			state.reveal = r_next
	if has_chrono:
		var c_before: float = state.chrono_left
		var c_next := c_before - delta
		if c_next <= 0.0:
			state.erase("chrono_left")
			keys_mutated = true
			if not has_temporal: _frozen_candidates.erase(actor.get_instance_id())
			if c_before > 0.0: actor.queue_redraw()
		else:
			state.chrono_left = c_next
	if is_unit and (actor as Unit)._is_allied_special_uid and (actor as Unit).unit_id == "MGTK" and not state.has("mirage_tree"):
		var before_sz := state.size()
		update_mirage_tree(actor)
		if actor.special.size() != before_sz: keys_mutated = true
	if has_c4:
		if state.get("c4_secondary",false) and not preload("res://scripts/units/tanya_operations.gd").chain_valid(actor):
			for key in ["c4_left","c4_owner","c4_secondary","c4_side"]:state.erase(key)
			TemporalVisual.sync(actor);return true
		state.c4_left -= delta
		if state.c4_left <= 0.0:
			var owner = state.get("c4_owner")
			state.yr_c4_death = true
			state.erase("c4_left")
			state.erase("c4_owner")
			TemporalVisual.sync(actor)
			actor.hp = 0.0
			actor._die(owner)
			return true
	if state.has("controller"):
		if not alive(state.controller):
			_clear_mind_control(actor)
			keys_mutated = true
			state = actor.special
			has_temporal = state.has("temporal_by")
			has_c4 = state.has("c4_left")
	if has_temporal:
		var owner = state.temporal_by
		if not alive(owner) or owner.special.get("temporal_target") != actor:
			state.erase("temporal_by")
			keys_mutated = true
			has_temporal = false
	if has_temporal or has_c4 or (not TemporalVisual._active_ids.is_empty() and TemporalVisual.has_visual(actor)):
		TemporalVisual.sync(actor)
	return keys_mutated

static func frozen(actor) -> bool:
	if _frozen_candidates.is_empty(): return false
	var id: int = actor.get_instance_id()
	if not _frozen_candidates.has(id): return false
	# Most actors never carry either state; avoid a null actor validity call on
	# every movement, range and target check. Active effects still resolve live.
	var state: Dictionary = actor.special
	if not state.has("chrono_left") and not state.has("temporal_by"):
		_frozen_candidates.erase(id)
		return false
	if float(state.get("chrono_left", 0.0)) <= 0.0 and not alive(state.get("temporal_by")):
		if not state.has("temporal_by"): _frozen_candidates.erase(id)
		return false
	return Unit.TankHero.rank(actor,true) < 4

static func teleport(unit, point: Vector2) -> bool:
	var world = unit._battle_world()
	if not infantry_teleporter(unit) or not point.is_finite() or world == null or not unit.logistics.landing_clear(world, point, unit.radius): return false
	var distance: float = unit.global_position.distance_to(point)
	var rules: Dictionary = GameData.allied_capabilities.get("general", {})
	unit.order_stop()
	ChronoFx.spawn(world, unit.global_position, "WARPOUT")
	ChronoFx.spawn(world, point, "WARPOUT")
	if unit.unit_id == "CIVAN":
		var native := source(unit)
		Ra2Sfx.play(str(native.get("ChronoOutSound","")),unit.global_position)
		Ra2Sfx.play(str(native.get("ChronoInSound","")),point)
	if unit.unit_id == "CLEG" and UnitSkillLayout.find(unit, "ap_chrono_return") >= 0:
		unit.special.return_origin = unit.global_position
		unit.special.return_window = 6.0
	unit.global_position = point
	unit.reset_physics_interpolation()
	unit._last_water_pos = point
	# World cell = 55; original cell = 256 leptons, original rules clock = 15 Hz.
	unit.special.chrono_left = maxf(float(rules.get("ChronoMinimumDelay", 16)), distance / 55.0 * 256.0 / maxf(1.0, float(rules.get("ChronoDistanceFactor", 48)))) / 15.0
	if unit.unit_id == "CLEG": unit.special.chrono_left /= Unit.Training.timing_scale(unit)
	register_frozen_candidate(unit)
	Ra2Sfx.play_voice(unit.data, "move", point, 250)
	return true

const MASTERMIND_SAFE_LINKS := 3

static func active_mind_links_count(unit) -> int:
	if not is_instance_valid(unit) or not unit.special.has("mind_links"): return 0
	var count := 0
	for link in unit.special.mind_links:
		if alive(link) and link.special.get("controller") == unit:
			count += 1
	return count

static func mastermind_auto_capped(unit) -> bool:
	return is_instance_valid(unit) and unit.unit_id == "MIND" \
		and active_mind_links_count(unit) >= MASTERMIND_SAFE_LINKS

static func valid_weapon_target(unit: Unit, target, w: Dictionary, ordinary_visibility := false, live_checked := false) -> bool:
	var awf: int = unit._allied_weapon_flags
	if (awf & 1) != 0 and Ra3Mirage.field_active(unit): return false
	if (not live_checked and not alive(target)) or float(w.get("damage", 0)) < 0.0 or frozen(unit): return false
	if (awf & 2) != 0: return false
	var target_is_unit := target is Unit
	var ts: Dictionary = target.special
	if not ts.is_empty():
		var skip_tb := target_is_unit and (target as Unit)._special_keys_snap.size() == ts.size() and ((target as Unit)._special_flags & Unit._SF_ALLIED_TICK) == 0
		if not skip_tb:
			var tb = ts.get("temporal_by")
			if tb != null and alive(tb) and tb != unit and Unit.TankHero.rank(target, true) < 4: return false
	if (awf & 4) != 0 and not (target_is_unit and (target as Unit).is_infantry): return false
	var wh_raw = w.get("ra2_warhead")
	var wh_sf: int = GameData.warhead_special_flags(str(wh_raw)) if wh_raw != null else 0
	if wh_sf != 0:
		if ts.get("expedition_protected", false): return false
		if target is ForceFirePoint: return false
	if (awf & 8) != 0 and not preload("res://scripts/units/head_games_weapons.gd").eligible(unit, target): return false
	if (wh_sf & 1) != 0:
		var uid: String = unit.unit_id
		if BattleRequest.friendly(target.side, unit.side): return false
		if not (target_is_unit or uid == "YURIPR" and target is Building): return false
		if ts.get("expedition_mission_unit", false) or str(ts.get("expedition_objective", "")) == "defense": return false
		if target_is_unit and (target as Unit).is_air or flag(target, "ImmuneToPsionics") or ts.has("controller"): return false
		if uid == "MIND":
			if not unit._is_ally and active_mind_links_count(unit) >= MASTERMIND_SAFE_LINKS: return false
		elif alive(unit.special.get("controlled")): return false
	if (wh_sf & 2) != 0:
		if target_is_unit and ((target as Unit).is_air or GameData.unit_blocks_warp((target as Unit).unit_id)): return false
	if not ordinary_visibility and target_is_unit and concealed(target, unit.side) and not (unit.attack_ordered and unit.attack_target == target): return false
	return true

static func special_shot(unit, target, w: Dictionary) -> bool:
	if unit.unit_id in ["TELE","CAOS","DISK","VIRUS"] and preload("res://scripts/units/head_games_weapons.gd").shot(unit,target,w): return true
	if preload("res://scripts/units/dog_pounce.gd").start(unit, target, w): return true
	var flags: Dictionary = GameData.warhead_combat_rule(str(w.get("ra2_warhead", "")))
	if flags.get("mind_control", false):
		if not valid_weapon_target(unit, target, w): return true
		if unit.unit_id=="MIND": unit.special.get_or_add("mind_links",[]).append(target)
		unit.special.controlled = target
		apply_mind_control(unit, target)
		if unit.unit_id == "YURI":
			Ra2Fx.play_impact(Effects._host(), w.ra2_warhead, w.damage, Effects.hit_position(target))
		else:
			Effects.spawn_beam(unit.global_position, target.global_position, Color(0.85, 0.35, 1), "laser", 2.0, 0.8)
		return true
	if flags.get("temporal", false):
		if not valid_weapon_target(unit, target, w): return true
		release_temporal(unit)
		unit.special.temporal_target = target
		var book:Dictionary=unit.special.get(Unit.YRTalents.BOOK,{})
		unit.special.temporal_work = float(book.work) if not book.is_empty() and is_same(book.target,target) and book.left>0 else 0.0
		unit.special.erase(Unit.YRTalents.BOOK)
		if Effects.Looks.current(unit)=="time_fracture":unit.special.temporal_skin="time_fracture"
		target.special.temporal_by = unit
		register_frozen_candidate(target)
		TemporalVisual.sync(target)
		return true
	return false

# Retail rules define these sounds separately from weapon Reports; both are Type=global.
static func apply_mind_control(controller, target) -> void:
	target.special.original_side = target.side
	target.special.controller = controller
	change_side(target, controller.side, true, false, controller)
	Ra2Sfx.play("YuriMindControl")

static func _clear_mind_control(target) -> void:
	var original: String = target.special.get("original_side", target.side)
	target.special.erase("controller")
	target.special.erase("original_side")
	target.special.erase("mind_control_link_left") # Clear legacy snapshot data on release.
	if target.side == original: return
	change_side(target, original)
	Ra2Sfx.play("MindCleared")

static func release_control(unit) -> void:
	if unit.special.has("tower_links"):
		for link in unit.special.tower_links:
			if alive(link) and link.special.get("controller") == unit:
				_clear_mind_control(link)
		unit.special.erase("tower_links")
	if unit.special.has("mind_links"):
		for link in unit.special.mind_links:
			if alive(link) and link.special.get("controller")==unit:
				_clear_mind_control(link)
		unit.special.erase("mind_links")
	var target = unit.special.get("controlled")
	unit.special.erase("controlled")
	unit.special.erase("control_line_left")
	if alive(target) and target.special.get("controller") == unit:
		_clear_mind_control(target)

static func release_temporal(unit) -> void:
	var target = unit.special.get("temporal_target")
	if is_instance_valid(target) and target.special.get("temporal_by") == unit:
		if alive(target):Unit.YRTalents.remember(unit,target)
		target.special.erase("temporal_by")
		TemporalVisual.sync(target)
	unit.special.erase("temporal_target"); unit.special.erase("temporal_work"); unit.special.erase("temporal_skin")

static func channel(unit, delta: float) -> bool:
	var target = unit.special.get("temporal_target")
	if target == null: return false
	if not alive(target) or unit.attack_target != target or unit._stun_timer > 0.0 \
			or (unit.embarked_in != null and not OpenTopped.active(unit)) or not unit._weapon_target_valid(target) \
			or (OpenTopped.active(unit) and unit.global_position.distance_to(target.global_position) > float(unit.embarked_in.data.open_topped.warp_distance)):
		release_temporal(unit)
		return false
	unit.velocity = Vector2.ZERO
	unit.special.temporal_work = 0.0 if Unit.TankHero.rank(target,true)>=4 else float(unit.special.get("temporal_work", 0.0)) + TemporalVisual.erase_rate(unit) * delta
	TemporalVisual.sync(target)
	unit.special.channel_fx = float(unit.special.get("channel_fx", 0.0)) - delta
	if unit.special.channel_fx <= 0.0:
		unit.special.channel_fx = 0.15
		var look:String=unit.special.get("temporal_skin","")
		var aim:Vector2=target.art_center() if look=="time_fracture" else target.global_position
		Effects.spawn_beam(unit._weapon_muzzle(),aim,TemporalVisual.BEAM_COLOR,"laser",2.0,0.2,look)
	if unit.special.temporal_work >= target.max_hp:
		var world = target.battle if target is Building else target._battle_world()
		var target_pos: Vector2 = target.global_position
		var target_center: Vector2 = target.art_center()
		var target_lift: float = target._visual_lift() if target is Unit else 0.0
		var erase_scale := _temporal_erase_scale(target)
		var is_fracture: bool = unit.special.get("temporal_skin") == "time_fracture"
		release_temporal(unit)
		target.hp = 0.0
		target._die(unit, true)
		if target._dead:
			if is_fracture:
				Effects.Looks.Signature.spawn(Effects._host(), target_center, "chrono_seam")
			ChronoFx.spawn_warp_away(world, target_pos, erase_scale, target_lift)
	return true

static func _temporal_erase_scale(target) -> float:
	if target is Building:
		var bounds: Rect2 = target.footprint_rect()
		var span := maxf(bounds.size.x, bounds.size.y)
		return clampf(span / 110.0, 1.0, 1.6)
	if target is Unit and not infantry(target):
		return clampf(float(target.radius) / 22.0, 1.0, 1.35)
	return 1.0

static func concealed(unit: Unit, observer: String) -> bool:
	var s: Dictionary = unit.special
	var s_has := not s.is_empty()
	if s_has:
		if s.size() == 1:
			var v1 = s.get("progression_v1")
			if v1 != null:
				if float(v1.get("dive_cloak", 0)) > 0 and not BattleRequest.friendly(unit.side, observer):
					return not preload("res://scripts/units/tanya_operations.gd").detects(unit._battle_world(), observer, unit)
				if not Ra3Mirage._source_ids.is_empty() and Ra3Mirage.field_conceals(unit, observer):
					return not preload("res://scripts/units/tanya_operations.gd").detects(unit._battle_world(), observer, unit)
				if unit.side == observer: return false
				var uid_fast := unit.unit_id
				if uid_fast != "MGTK" and uid_fast != Ra3Mirage.ID: return false
			else:
				if s.has("contact_reporters") and Unit.FactionCards.contact_exposes(unit, observer): return false
				if unit.unit_id == "GHOST" and s.has("progression_v2") and preload("res://scripts/units/expansion_2_infiltration.gd").hidden(unit): return preload("res://scripts/units/tanya_operations.gd").concealed(unit, observer)
				if s.has("commando_hero_v2") and preload("res://scripts/units/tanya_talents.gd").hidden(unit): return preload("res://scripts/units/tanya_operations.gd").concealed(unit, observer)
				if unit.side != observer and s.has("echo_cloaked"): return not preload("res://scripts/units/tanya_operations.gd").detects(unit._battle_world(), observer, unit)
				if not Ra3Mirage._source_ids.is_empty() and Ra3Mirage.field_conceals(unit, observer): return not preload("res://scripts/units/tanya_operations.gd").detects(unit._battle_world(), observer, unit)
				if unit.side == observer or float(s.get("reveal", 0.0)) > 0.0: return false
		else:
			if s.has("contact_reporters") and Unit.FactionCards.contact_exposes(unit, observer): return false
			if unit.unit_id == "GHOST" and s.has("progression_v2") and preload("res://scripts/units/expansion_2_infiltration.gd").hidden(unit): return preload("res://scripts/units/tanya_operations.gd").concealed(unit, observer)
			if s.has("commando_hero_v2") and preload("res://scripts/units/tanya_talents.gd").hidden(unit): return preload("res://scripts/units/tanya_operations.gd").concealed(unit, observer)
			if unit.side != observer and s.has("echo_cloaked"): return not preload("res://scripts/units/tanya_operations.gd").detects(unit._battle_world(), observer, unit)
			var v1 = s.get("progression_v1")
			if v1 != null and float(v1.get("dive_cloak", 0)) > 0 and not BattleRequest.friendly(unit.side, observer): return not preload("res://scripts/units/tanya_operations.gd").detects(unit._battle_world(), observer, unit)
			if not Ra3Mirage._source_ids.is_empty() and Ra3Mirage.field_conceals(unit, observer): return not preload("res://scripts/units/tanya_operations.gd").detects(unit._battle_world(), observer, unit)
			if unit.side == observer or float(s.get("reveal", 0.0)) > 0.0: return false
	else:
		if not Ra3Mirage._source_ids.is_empty() and Ra3Mirage.field_conceals(unit, observer): return not preload("res://scripts/units/tanya_operations.gd").detects(unit._battle_world(), observer, unit)
		if unit.side == observer: return false
		if unit.unit_id != "MGTK" and unit.unit_id != Ra3Mirage.ID: return false
	var hidden: bool = (unit.unit_id == Ra3Mirage.ID and Ra3Mirage.disguised(unit)) or (s_has and s.has("disguise")) or (unit.unit_id == "MGTK" and mirage_at_rest(unit))
	if not hidden: return false
	var world = unit._battle_world()
	if world == null: return false
	if preload("res://scripts/units/tanya_operations.gd").detects(world,observer,unit):return false
	if unit.get_tree().has_group(&"psychic_sensors") and preload("res://scripts/world/yuri_support.gd").reveals(world,observer,unit.position): return false
	for other in unit.get_tree().get_nodes_in_group("disguise_detectors"):
		if other.side != observer or not alive(other) or not world.is_ancestor_of(other): continue
		if other is Building:
			if not other.is_operational(): continue
		elif other.embarked_in != null: continue
		if other.sight > 0.0 and other.global_position.distance_squared_to(unit.global_position) <= other.sight * other.sight: return false
	if unit.unit_id == "MGTK":
		# Contact exposure is local; keep group/owner/liveness checks live.
		var contacts: Array = world.neighborhood.nearby(unit.global_position, 55.0) if world is Battle else unit.get_tree().get_nodes_in_group("disguise_contact_infantry")
		for other in contacts:
			if not is_instance_valid(other) or not other.is_in_group("disguise_contact_infantry") or other.is_in_group("disguise_detectors"): continue
			if other.side != observer or other.embarked_in != null or not alive(other) or not world.is_ancestor_of(other): continue
			if other.global_position.distance_squared_to(unit.global_position) <= 55.0 * 55.0: return false
	return true

static func mirage_at_rest(unit: Unit) -> bool:
	return unit.special.get("mirage_enabled", true) and unit.velocity.length() < 1.0 and not unit.has_move_order

static func update_mirage_tree(unit) -> void:
	# Keep this tank's chosen tree across movement and reveal; re-rolling every
	# time it stops made the disguise visibly jump between unrelated trees.
	if not mirage_at_rest(unit) or float(unit.special.get("reveal", 0)) > 0:
		return
	if not unit.special.has("mirage_tree"):
		var trees: PackedStringArray
		if not BattleRequest.skirmish and BattleRequest.mission_id == "yr_deja_vu":
			trees = PackedStringArray(["TREE26", "TREE27", "TREE28", "TREE25"])
		else:
			var rules: Dictionary = preload("res://scripts/world/special_rules.gd").data().general
			trees = str(rules.defaultmiragedisguises).split(",", false)
		unit.special.mirage_tree = trees[randi_range(0, trees.size() - 1)].strip_edges()
		unit.queue_redraw()

static func draw_disguise(unit) -> bool:
	var visual := disguise_visual(unit)
	if visual.is_empty(): return false
	var rect := RA2Art.draw_rect(visual.art, unit.radius, visual.anchors, 0.0, unit.RA2_SPRITE_SCALE)
	if unit.unit_id == "SPY" and unit._trained_swimmer():
		unit._draw_trained_swimmer(visual.art,rect,RA2Art.src_rect(visual.art,visual.frame),Color(1,1,1,Ra3Mirage.CloakVisual.opacity(unit)))
		return true
	unit.draw_body_sprite(visual.art, rect, RA2Art.src_rect(visual.art, visual.frame), Color(1, 1, 1, Ra3Mirage.CloakVisual.opacity(unit)))
	return true

static func disguise_visual(unit) -> Dictionary:
	if unit._dead or float(unit.special.get("reveal", 0.0)) > 0.0 or unit.special.has("para_height"): return {}
	var id: String = unit.special.get("disguise", "")
	if unit.unit_id == "MGTK" and mirage_at_rest(unit): id = unit.special.get("mirage_tree", "")
	if Ra3Mirage.disguised(unit): id = "TREE01"
	if id.is_empty(): return {}
	var art := RA2Art.art(id)
	if art.is_empty() and not BattleRequest.skirmish and BattleRequest.mission_id == "yr_deja_vu" and id.begins_with("TREE"):
		var snow_path := "res://assets/maps/yr/sov02/%s.png" % id
		if ResourceLoader.exists(snow_path):
			var stex := load(snow_path) as Texture2D
			if stex != null:
				art = {"kind": "shp", "key": id, "tex": stex, "rects": [{"x": 0, "y": 0, "w": stex.get_width(), "h": stex.get_height()}], "count": 1, "dmg": 1, "cell": [stex.get_width(), stex.get_height()]}
	if art.is_empty(): return {}
	if unit.unit_id == "MGTK" or id == "TREE01": return {"art": art, "anchors": [0], "frame": 0}
	var sequence := RA2Art.seq(id)
	var facing := RA2Art.facing_index(unit.hull_angle, 8)
	var frame := maxi(0, RA2Art.seq_frame(sequence, "Walk" if unit.velocity.length() > 4.0 else "Guard", facing, int(unit._walk_phase * 6.0)))
	if unit.idle_pose != null and unit.idle_pose.appearance == id and unit.idle_pose.frame >= 0 and not unit._moving():
		frame = unit.idle_pose.frame
	return {"art": art, "anchors": range(8), "frame": frame}

static func draw_status(unit) -> void:
	var s: Dictionary = unit.special
	var soviet := preload("res://scripts/units/soviet_specials.gd")
	if s.is_empty() or (s.size() == 1 and (s.has("progression_v1") or s.has("brutal_shield"))):
		if soviet._squid_grip_ids.is_empty() or not soviet._squid_grip_ids.has(unit.get_instance_id()):
			return
	soviet.draw_status(unit)
	var label := ""
	var color := Color(0.55, 0.85, 1)
	if float(s.get("chrono_left", 0.0)) > 0.0: label = "恢复 %.1fs" % s.chrono_left
	if s.has("temporal_by") and alive(s.temporal_by): label = "超时空抹除"; color = Color(0.7, 0.9, 1)
	var controller = s.get("controller")
	if controller != null and alive(controller):
		label = "心灵控制"
		color = Color(0.9, 0.5, 1)
		var art := RA2Art.fx("MINDANIM")
		if unit is Unit and not art.is_empty():
			var rect := RA2Art.fx_rect(art,int(unit._anim*float(art.fps))%int(art.count))
			unit.draw_texture_rect_region(art.tex,Rect2(Vector2(-rect.size.x*0.5,-unit.radius*2-rect.size.y),rect.size),rect)
	if unit is Building and not label.is_empty(): unit.draw_string(ThemeDB.fallback_font, Vector2(-25, -unit.radius * 2.8 - 35), label, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, color)
