extends RefCounted
## 跨作只查目标类别与双方来源。旧角色登记列仍供名册导入器使用。
const RULES = preload("res://data/cross_economy.json")
static var catalog: Dictionary = {}

static func index() -> Dictionary:
	if not catalog.is_empty(): return catalog
	for role in RULES.data.roles:
		var row: Array = RULES.data.roles[role]
		for game in 3:
			for id in str(row[3+game]).split(" ",false):
				catalog[id] = [game,role]
	return catalog

static func game_of(actor) -> int:
	if not is_instance_valid(actor): return -1
	var id: String = actor.unit_id if actor is Unit else (actor.building_id if actor is Building else "")
	var entry: Array = index().get(id,[])
	return -1 if entry.is_empty() else int(entry[0])

static func category(data: Dictionary, role: String, building: bool) -> String:
	if building: return "building"
	match str(data.get("role","")):
		"air": return "air"
		"naval": return "naval"
		"infantry": return "infantry"
	return RULES.data.categories[role]

static func factor(target, bonus: Dictionary, warhead: String) -> float:
	var origin := int(bonus.get("economy_origin",-1))
	if warhead in ["RA3_PRISM","RA3_EXPANSION"]: origin = 1
	elif bonus.get("cnc4_attack",false): origin = 2
	if origin < 0 or origin >= 3: return 1.0
	var id: String = target.unit_id if target is Unit else target.building_id
	var entry: Array = index().get(id,[])
	if entry.is_empty() or int(entry[0]) == origin: return 1.0
	var kind := category(target.data,entry[1],target is Building)
	return float(RULES.data.fixed[kind][origin][int(entry[0])])
