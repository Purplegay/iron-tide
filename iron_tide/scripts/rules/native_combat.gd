extends RefCounted

const Rules = preload("res://data/native_combat_rules.json")

static func install(game) -> void:
	for uid in Rules.data:
		var data: Dictionary = game.unit_index.get(uid, game.building_index.get(uid, {}))
		if data.is_empty(): continue
		var row: Dictionary = Rules.data[uid]
		data.native_vision = row.vision
		data.native_shroud = row.shroud
		if not uid.begins_with("R3S_"): continue
		data.sight = row.shroud
		if row.has("timing"):
			data.weapon.merge(row.timing, true)
		if not row.has("weapon") and not row.get("unarmed", false): continue
		if uid == "R3S_FROG" and data.get("weapon",{}).get("name") == row.weapon.name:
			if data.has("elite_weapon"):
				data.elite_weapon.report = row.weapon.report
			# 保留牛蛙独立定义的移动射击、弹速和音效。
			for field in ["range","damage","cooldown","aoe","ra2_ag","ra2_aa","report"]:
				data.weapon[field] = row.weapon[field]
			continue
		if row.has("special_weapon"):
			data.special_weapon = row.special_weapon.duplicate(true)
			data.inside_weapon = row.inside.duplicate(true)
		# 清除从尤复外形模板带入的主副武器，避免晋升恢复旧枪。
		for key in ["weapon", "anti_air_weapon", "elite_weapon", "elite_anti_air_weapon"]:
			data.erase(key)
		if data.has("veteran"):
			data.veteran = data.veteran.duplicate(true)
			data.veteran.erase("elite_weapon")
		if row.has("weapon"):
			data.weapon = row.weapon.duplicate(true)
		if row.has("anti_air_weapon"):
			data.anti_air_weapon = row.anti_air_weapon.duplicate(true)
			data.elite_anti_air_weapon = row.anti_air_weapon.duplicate(true)

static func acquisition(unit) -> float:
	if not unit.data.has("native_vision"): return unit.sight
	if unit.data.has("soviet_ra3"): return unit.sight
	var vision := float(unit.data.native_vision)
	if unit.unit_id.begins_with("C4"):
		return vision * float(unit.special.get("cnc4_modifiers", {}).get("VISION", 1.0))
	return vision * unit.sight / maxf(1.0, float(unit.data.sight))

static func fog_radius(actor) -> float:
	if not actor.data.has("native_shroud"): return actor.sight
	# 三辆苏联扩展车的 sight 记录主动搜索半径。鱼叉只强化 VISION。
	if actor.data.has("soviet_ra3"):
		return float(actor.data.native_shroud) * (1.25 if actor.veteran_level >= 3 else 1.0)
	if actor.data.id == "R3REAPERTURRET": return actor.data.native_shroud
	if actor.data.id == "YURIKO": return actor.data.native_shroud * actor.sight / maxf(1.0, actor.data.sight)
	return actor.sight

# 只迁移没有来源标记的旧快照。保留经验、受损生命、技能状态和剩余计时。
static func upgrade_data(data: Dictionary) -> bool:
	var id: String = data.get("id","")
	if data.has("native_vision") or not Rules.data.has(id): return false
	var current: Dictionary = GameData.unit_index.get(id,GameData.building_index.get(id,{}))
	if not current.has("native_vision"): return false
	data.native_vision = current.native_vision
	data.native_shroud = current.native_shroud
	if not id.begins_with("R3S_"): return true
	data.sight = current.sight
	var rule: Dictionary = Rules.data[id]
	if rule.has("timing"):
		data.weapon.merge(rule.timing,true)
	elif rule.has("weapon") or rule.get("unarmed",false):
		for k in ["weapon","special_weapon","inside_weapon","elite_weapon","anti_air_weapon","elite_anti_air_weapon"]:
			if current.has(k): data[k] = current[k].duplicate(true)
			else: data.erase(k)
		if data.has("veteran"): data.veteran.erase("elite_weapon")
	return true

static func restore(actor) -> void:
	var data: Dictionary = actor.data
	if actor is Unit and actor.unit_id == "R3S_FROG":
		for weapon in [actor._vet_elite_weapon, actor._ra2_weapon_override, data.get("elite_weapon", {})]:
			if weapon.get("report") == "FlakTrackAttackAir":
				weapon.report = Rules.data.R3S_FROG.weapon.report
	var old_sight := float(data.get("sight",0))
	if not upgrade_data(data) or not data.id.begins_with("R3S_"): return
	if old_sight > 0: actor.sight *= float(data.sight) / old_sight
	var row: Dictionary = Rules.data[data.id]
	if actor is Unit and actor.special.get("t1_mode",false):
		if data.id == "R3S_CONS": actor.weapon.cooldown = 1.5
		if data.id == "R3S_DREAD": actor.weapon.cooldown = data.weapon.cooldown * 0.5
		if data.id != "R3S_MINER": return
	if row.has("timing"): actor.weapon.merge(row.timing,true)
	elif row.has("weapon") or row.get("unarmed",false):
		actor.weapon = data.get("weapon",{}).duplicate(true)
		actor.attack_range = float(actor.weapon.get("range",0))
		if actor is Building: actor.cooldown = float(actor.weapon.get("cooldown",1))
