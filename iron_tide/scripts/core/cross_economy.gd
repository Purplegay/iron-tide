extends RefCounted
## Each role stores reference HP, reference cost (RA2, RA3, CNC4), durability
## share and three ID lists. Synthetic anchors are mixed-match tuning only.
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

static func durability(id: String, cost: float, row: Array) -> float:
	if RULES.data.durability.has(id): return float(RULES.data.durability[id])
	return clampf(1.0 + (cost/float(row[1][0])-1.0)*float(row[2]),0.65,1.65)

static func factor(target, bonus: Dictionary, warhead: String) -> float:
	var native3 := warhead in ["RA3_PRISM","RA3_EXPANSION"]
	var origin := int(bonus.get("economy_origin",-1))
	if native3: origin = 1
	elif bonus.get("cnc4_attack",false): origin = 2
	if origin < 0: return 1.0
	var id: String = target.unit_id if target is Unit else target.building_id
	var entry: Array = index().get(id,[])
	if entry.is_empty(): return 1.0
	var target_game := int(entry[0])
	if target_game == origin: return 1.0
	var row: Array = RULES.data.roles[entry[1]]
	var hp := float(target.data.get("hp",0))
	var cost := float(target.data.get("cost",0))
	if hp <= 0 or cost <= 0: return 1.0
	# The RA3 adapters have already multiplied by target HP / SDK profile HP.
	# Replace that denominator once, retaining the weapon's armor modifier.
	if native3:
		var profile := Ra3MirageDamage.profile(target)
		if profile.is_empty(): return 1.0
		hp = float(profile.hp)
	var anchor := 1.0 + (float(row[1][origin])/float(row[1][0])-1.0)*float(row[2])
	var pace := float(RULES.data.pace[origin][target_game]) if RULES.data.has("pace") else 1.0
	var adjustments: Dictionary = RULES.data.matchups.get(bonus.get("economy_unit",""),{})
	return hp / float(row[0][origin]) * anchor / durability(id,cost,row) * pace * float(adjustments.get(id,1.0))
