extends RefCounted
## CNC4 指挥官的局外授权、局内升级点和结算。原始数值由 compile_commander.py 导出。
const DATA := "res://data/cnc4_commander.json"
static var _data: Dictionary = {}
static var _by_asset: Dictionary = {}
static var _by_unit: Dictionary = {}

static func rules() -> Dictionary:
	if _data.is_empty():
		_data = JSON.parse_string(FileAccess.get_file_as_string(DATA))
		for eid: String in _data.entitlements:
			var row: Dictionary = _data.entitlements[eid]
			_by_asset["%s/%s/%s" % [row.faction, row["class"], row.asset]] = eid
			if not str(row.unit).is_empty():
				_by_unit.get_or_add(row.unit, []).append(eid)
	return _data

static func level(faction := "GDI") -> int:
	var xp := int(MetaProgress.cnc4_commander.get(faction, {}).get("xp", 0))
	var result := 1
	for row in rules().levels:
		if xp < int(row.xp): break
		result = int(row.level)
	return result

static func owned(eid: String) -> bool:
	var row: Dictionary = rules().entitlements.get(eid, {})
	if row.is_empty(): return false
	return level(str(row.faction)) >= int(row.level)

static func claim(eid: String) -> bool:
	return owned(eid)

static func class_key(world, side := "ally") -> String:
	if side == "ally": return {"offense":"HEAVY", "support":"SUPPORT", "defense":"DEFENSE"}.get(str(world.cnc4_crawler_class),"HEAVY")
	var actor := Cnc4Progression.find_crawler(world, side)
	var kind := Cnc4Progression.crawler_class_of(actor) if is_instance_valid(actor) else str(world.cnc4_crawler_class)
	return {"offense":"HEAVY", "support":"SUPPORT", "defense":"DEFENSE"}.get(kind, "HEAVY")

static func trial(world) -> Dictionary:
	if world == null or not world.skirmish or world.roster_faction("ally") != "gdi": return {}
	var state := side_state(world,"ally")
	var entries: Dictionary = rules().entitlements
	if not state.has("trial_id"):
		var candidates: Array[String] = []
		for eid: String in entries:
			var row: Dictionary = entries[eid]
			if row.faction != "GDI" or not GameData.unit_index.has(row.unit) or owned(eid): continue
			var tier := int(GameData.unit_index[row.unit].get("tech_level",1))
			var tech := "GDI/%s/Upgrade_Tech_Up_Rank%d" % [row["class"],tier-1]
			if tier == 1 or owned(_by_asset.get(tech,"")): candidates.append(eid)
		state.trial_id = "" if candidates.is_empty() else candidates[absi(str(world.match_id).hash()) % candidates.size()]
	return entries.get(state.trial_id, {})

static func in_deck_class(world, uid: String) -> bool:
	if not uid.begins_with("C4GDI_"): return true
	rules()
	# 共用设施没有职业授权记录，仍保留原有地图限制。
	if not _by_unit.has(uid): return true
	if world.cnc4_crawler_class.is_empty(): return false
	var kind := class_key(world)
	for eid in _by_unit[uid]:
		if _data.entitlements[eid]["class"] == kind: return true
	return false

static func production_reason(world, uid: String, side: String) -> String:
	if side != "ally" or not uid.begins_with("C4GDI_") or world == null or not world.skirmish: return ""
	rules()
	if not _by_unit.has(uid): return ""
	var kind := class_key(world, side)
	for eid in _by_unit[uid]:
		var row: Dictionary = _data.entitlements[eid]
		if row["class"] != kind: continue
		return "" if owned(eid) or trial(world).get("unit","") == uid else "需要 GDI 指挥官达到 Lv.%d 自动激活此%s" % [int(row.level), "建筑" if GameData.is_building(uid) else "单位"]
	return "当前爬行者职业无法建造此建筑" if GameData.is_building(uid) else "当前爬行者职业无法生产此单位"

static func match_state(world) -> Dictionary:
	return Cnc4Progression._root(world).get_or_add("commander", {})

static func side_state(world, side: String) -> Dictionary:
	return match_state(world).get_or_add(side, {})

static func has_upgrade(world, side: String, asset: String) -> bool:
	if world == null: return false
	if asset.begins_with("Upgrade_Tech_Up_Rank"):
		return Cnc4Progression.tech_tier(world, side) > int(asset.right(1))
	return side_state(world, side).get("upgrades", {}).has(asset)

const PASSIVE_RESEARCH := [
	"Upgrade_GDI_Offense_CrawlerTech2","Upgrade_GDI_Offense_CrawlerTech3",
	"Upgrade_GDI_Defense_CrawlerTech2","Upgrade_GDI_Defense_CrawlerTech3",
	"Upgrade_GDI_Support_CrawlerTech3","Upgrade_BackupSystems",
	"Upgrade_GDIDefenseDozerBlades","Upgrade_GDIDefenseAdvancedShields","Upgrade_GDIVehicleAKGravityLaser"
]

static func installed_upgrade(asset: String) -> bool:
	if asset in PASSIVE_RESEARCH: return true
	if asset in ["Upgrade_Tech_Up_Rank1","Upgrade_Tech_Up_Rank2","Upgrade_AssaultJump","Upgrade_GDIDefenseInfantryMedkit","Upgrade_GDIDefenseEnhancedRepair"]:
		return true
	if asset in Cnc4GdiAbilities.Native.REQUIRED.values(): return true
	for row in rules().units.values():
		if row.get("modifiers",{}).has(asset): return true
	return false

static func tick_medkit(u, seconds: float) -> void:
	if not is_instance_valid(u.embarked_in) or not (u.embarked_in is Building):
		u.special.erase("cnc4_medkit_elapsed")
		return
	var elapsed := float(u.special.get("cnc4_medkit_elapsed",0.0))+seconds
	var count := floori(elapsed)
	if count > 0: u.heal(100.0*count)
	u.special["cnc4_medkit_elapsed"] = elapsed-count

static func upgrade_reason(world, side: String, asset: String) -> String:
	var spec: Dictionary = rules().upgrades.get(asset, {})
	if spec.is_empty() or not world.has_gdi_crawler(side): return "需要己方爬行者"
	if not installed_upgrade(asset): return "当前单位尚未接入此项研发"
	if has_upgrade(world, side, asset): return "已完成研发"
	var eid: String = _by_asset.get("GDI/%s/%s" % [class_key(world, side),asset], "")
	if eid.is_empty(): return "当前职业不包含此项研发"
	if side == "ally" and not owned(eid): return "需要 GDI 指挥官达到 Lv.%d 自动激活此项研发" % int(rules().entitlements[eid].level)
	var state := side_state(world,side)
	if not state.get("job", {}).is_empty(): return "已有研发进行中"
	for parent in spec.requires:
		if not has_upgrade(world,side,parent): return "前置升级尚未完成"
	if int(state.get("points",0)) < int(spec.points): return "升级点不足"
	return ""

static func research(world, side: String, asset: String) -> bool:
	if world == null or world.ended or world.paused or not upgrade_reason(world,side,asset).is_empty(): return false
	var state := side_state(world,side)
	var spec: Dictionary = rules().upgrades[asset]
	state["points"] = int(state.get("points",0)) - int(spec.points)
	state["job"] = {"asset":asset,"remaining":float(spec.seconds),"cost":int(spec.points)}
	Events.production_queue_changed.emit()
	return true

static func tick_jobs(world, seconds: float) -> void:
	var states: Dictionary = Cnc4Progression._root(world).get("commander", {})
	for side in states:
		var state: Dictionary = states[side]
		if not state.has("job"): continue
		var job: Dictionary = state.job
		job.remaining = maxf(0.0, float(job.remaining) - seconds)
		if job.remaining > 0.0: continue
		var asset := str(job.asset)
		state.erase("job")
		state.get_or_add("upgrades", {})[asset] = true
		if asset.begins_with("Upgrade_Tech_Up_Rank"):
			Cnc4Progression.set_tech_tier(world,side,int(asset.right(1))+1,true)
		else:
			Cnc4Progression.sync_side_actors(world,side,false)
		Events.production_queue_changed.emit()

static func update_unit_modifiers(u, world) -> void:
	var active: Dictionary = side_state(world,u.side).get("upgrades",{}) if is_instance_valid(world) else {}
	var values := {}
	var modifiers: Dictionary = rules().units.get(u.unit_id,{}).get("modifiers",{})
	for upgrade in modifiers:
		if not active.has(upgrade) and not (upgrade == "Upgrade_Crate_Level1" and u.special.get("cnc4_crate_upgrade",false)): continue
		for kind in modifiers[upgrade]:
			values[kind] = float(values.get(kind,1.0))*float(modifiers[upgrade][kind])
	if u.unit_id == "C4GDI_MCV":
		if active.has("Upgrade_GDI_Offense_CrawlerTech2"): values["SPEED"] = float(values.get("SPEED",1.0))*1.1
		if active.has("Upgrade_GDI_Offense_CrawlerTech3"): values["SPEED"] = float(values.get("SPEED",1.0))*1.2
	if u.unit_id == "C4GDI_TROOPER" and active.has("Upgrade_AssaultJump"):
		values["SPEED"] = float(values.get("SPEED",1.0))*100.0/80.0
	var equipment: Dictionary = rules().units.get(u.unit_id,{}).get("weapons",{}).get("equipment",{})
	if not equipment.is_empty() and u.special.get("cnc4_crate_upgrade",false) and u.weapon.name != equipment.name:
		u.weapon = u.weapon.duplicate(true)
		var previous_range: float = u.weapon.range
		GameData.apply_xml_weapon(u.weapon,equipment)
		u.weapon.range = previous_range
	var old: Dictionary = u.special.get("cnc4_modifiers",{})
	if old == values: return
	var range_mult := float(values.get("RANGE",1.0))/float(old.get("RANGE",1.0))
	u.attack_range *= range_mult
	if not u.weapon.is_empty():
		u.weapon = u.weapon.duplicate()
		u.weapon["range"] = float(u.weapon.get("range",0.0))*range_mult
	u.sight *= float(values.get("SHROUD_CLEARING",1.0))/float(old.get("SHROUD_CLEARING",1.0))
	u._base_speed *= float(values.get("SPEED",1.0))/float(old.get("SPEED",1.0))
	u.special["cnc4_modifiers"] = values
	u._recompute_bonuses()

static func progress_amount(world, actor, other, threshold: String, award: String, amount: float) -> void:
	if amount <= 0.0 or not is_instance_valid(world) or not world.skirmish: return
	if is_instance_valid(actor) and actor is Projectile: actor = actor.shooter()
	if not is_instance_valid(actor) or not (actor is Unit or actor is Building) or actor.side != "ally" or world.roster_faction("ally") != "gdi": return
	if other != null and (BattleRequest.friendly(actor.side,other.side) != (threshold == "HealObjectThreshold")): return
	var awards: Dictionary = rules().awards.ExperienceAwards
	var st := side_state(world,actor.side)
	var totals: Dictionary = st.get_or_add("participation",{})
	var total := float(totals.get(threshold,0.0))+amount
	var limit := float(awards[threshold])
	var n := floori(total/limit)
	totals[threshold] = total - n*limit
	st["earned_xp"] = int(st.get("earned_xp",0)) + n*int(awards[award])

static func score_kill(world, victim, killer) -> void:
	preload("res://scripts/rules/cnc4_supplies.gd").on_kill(world,victim,killer)
	if not is_instance_valid(world) or not world.skirmish or not is_instance_valid(killer): return
	if killer is Projectile: killer = killer.shooter()
	if not is_instance_valid(killer) or not (killer is Unit or killer is Building): return
	if killer.side != "ally" or world.roster_faction("ally") != "gdi" or BattleRequest.friendly(killer.side,victim.side): return
	var uid: String = victim.unit_id if victim is Unit else victim.building_id
	var value := int(float(rules().units.get(uid, {}).get("participation", 0)) * float(rules().awards.ExperienceAwards.KilledObjectExperienceMultiplier))
	if value > 0:
		var st := side_state(world,"ally")
		st["earned_xp"] = int(st.get("earned_xp",0)) + value

static func settle(world, result: Dictionary) -> void:
	if not world.skirmish or world.roster_faction("ally") != "gdi" or result.gm_forced: return
	var receipt := str(result.get("match_id",""))
	if receipt.is_empty() or MetaProgress.settled_matches.has(receipt): return
	var state := side_state(world,"ally")
	if state.get("quit",false) or not state.get("commanded",false): return
	var config: Dictionary = BattleRequest.skirmish_config
	var houses: Array = config.get("houses", [])
	var difficulty := int(config.get("difficulty",1))
	if houses.size() >= 2:
		difficulty = -1
		for house in houses.slice(1):
			if house.team != houses[0].team:
				difficulty = maxi(difficulty,int(house.get("difficulty",config.get("difficulty",1))))
		if difficulty < 0: return
	var account: Dictionary = MetaProgress.cnc4_commander.get_or_add("GDI", {})
	var games := int(account.get("completed",0))
	var breakdown := {
		"完赛":1500, "胜利":500 if result.win else 0,
		"表现":clampi(int(state.get("earned_xp",0))*5,0,500),
		"难度":clampi(difficulty-1,0,2)*200, "新手":500 if games < 3 else 0,
	}
	var earned := 0
	for amount in breakdown.values(): earned += int(amount)
	result["cnc4_before"] = level()
	account["xp"] = int(account.get("xp",0)) + earned
	account["completed"] = games+1
	result["cnc4_xp"] = earned
	result["cnc4_breakdown"] = breakdown
	result["cnc4_after"] = level()
