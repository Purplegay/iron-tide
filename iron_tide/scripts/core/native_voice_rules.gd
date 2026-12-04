extends RefCounted
## 口令由说话者决定，指挥官播报由玩家阵营决定。跨代混编仍由战场选一个代表。
const Catalog = preload("res://data/native_voices.json")
const Scale = preload("res://scripts/rules/cross_scale.gd")

static func era(data: Dictionary) -> String:
	if data.get("id", "") == "YURIKO": return "ra3"
	return Scale.era_of_data(data)

static func voice_id(data: Dictionary, kind: String) -> String:
	var original: Dictionary = data.get("voice", {})
	var extra: Dictionary = Catalog.data.voices.get(data.get("id", ""), {})
	var sound: String = extra.get(kind, "") if kind == "created" else ""
	if sound.is_empty(): sound = original.get(kind, "")
	if sound.is_empty() and kind == "created": sound = original.get("create", "")
	if sound.is_empty(): sound = extra.get(kind, "")
	if sound.is_empty() and kind in ["enter", "harvest"]:
		sound = original.get("move", "")
	return sound

static func command(actor, kind: String) -> String:
	var family := era(actor.data)
	if family == "ra2": return kind
	var desired := kind
	if kind == "select":
		if family == "cnc4" and actor.hp <= actor.max_hp * 0.5 and not voice_id(actor.data, "select_damaged").is_empty():
			desired = "select_damaged"
		elif actor.native_hurt_voice_left > 0.0:
			desired = "select_under_fire"
		elif AlliedAbilities.alive(actor.attack_target):
			desired = "select_battle"
	elif kind == "move" and actor.attack_move:
		desired = "move_attack"
	elif kind == "attack" and family == "ra3":
		if (actor.unit_id == "R3APOC" and actor.special.get("soviet_mode", false)) or (actor.unit_id == "R3S_HAMMER" and actor.special.get("t1_mode", false)):
			desired = "attack_special"
	return kind if desired != kind and voice_id(actor.data, desired).is_empty() else desired

static func eva_family(side: String) -> String:
	if side == "ra3_soviet": return "ra3"
	if side in ["gdi", "nod"]: return "cnc4"
	return "ra2"

static func eva_files(side: String, key: String) -> Array:
	if side not in ["ra3_soviet", "gdi"]: return []
	return Catalog.data.eva[eva_family(side)].get(key.to_upper(), [])
