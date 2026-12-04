class_name CombatMath
extends RefCounted
const Economy = preload("res://scripts/core/cross_economy.gd")
const FinalDamage=preload("res://scripts/core/final_damage.gd")
## 战斗数学的唯一来源。所有伤害都要经过这里，方便平衡与调试。

## 克制倍率：攻击类型 × 护甲类型
static func multiplier(attack_type: String, armor_type: String) -> float:
	return GameData.armor_multiplier(attack_type, armor_type)

## 单发伤害（RA2 弹头 Verses 优先；否则回退旧克制表）
static func raw_damage(weapon, target_armor: String, target_ra2_armor: String = "") -> float:
	if weapon == null or weapon.is_empty():
		return 0.0
	var dmg := float(weapon.get("damage", 0.0))
	# RA2 规则路径：武器带真实弹头 -> 伤害 = damage × warhead.Verses[目标护甲类别]
	var wh := str(weapon.get("ra2_warhead", ""))
	if wh != "":
		var cls := target_ra2_armor if target_ra2_armor != "" else GameData.to_ra2_armor(target_armor)
		var v := GameData.ra2_verse(wh, cls)
		if v >= 0.0:
			return dmg * v
	# 回退：引擎自带单位 / 未知弹头 -> 旧克制表
	var at := str(weapon.get("attack_type", "bullet"))
	return dmg * multiplier(at, GameData.to_engine_armor(target_armor))

## 该武器能否攻击空中目标（RA2 用弹道 AA 标志；引擎自带单位回退旧克制表）
static func can_hit_air(weapon) -> bool:
	if weapon == null or weapon.is_empty():
		return false
	if weapon.has("ra2_aa"):
		return (weapon.get("ra2_aa", false) == true)
	var at := str(weapon.get("attack_type", "bullet"))
	return multiplier(at, "air") >= 0.6

## 局外攻击加成
## Growth only: skills, veterancy, weapon verses and target armor stay outside.
static func compress_growth(raw: float, cap: float = 0.0, threshold: float = 2.0) -> float:
	if cap <= threshold or raw <= threshold: return raw
	var span := cap - threshold
	var curve := log(1.0 + (raw - threshold) / span)
	return threshold + span * curve / (1.0 + curve)

static func begin_growth(bonuses: Dictionary, cap: float) -> void:
	if cap <= 2.0: return
	var raw := float(bonuses.get("attack_bonus", 1.0))
	bonuses.growth_attack_raw = raw
	bonuses.growth_attack_cap = cap
	bonuses.attack_bonus = compress_growth(raw, cap)

## Replace the previous compressed growth with the aggregate, preserving cards/buffs.
## Caller applies this ratio to its cached base attack, not every projectile/hit.
static func additional_growth_ratio(bonuses: Dictionary, factor: float) -> float:
	var cap := float(bonuses.get("growth_attack_cap", 0.0))
	if cap <= 2.0: return factor
	var old := float(bonuses.get("growth_attack_raw", 1.0))
	bonuses.growth_attack_raw = old * factor
	return compress_growth(old * factor, cap) / maxf(0.0001, compress_growth(old, cap))

static func damage_caption(amount: float) -> String:
	if amount > 0.0 and amount < 1.0:
		return "<0.01" if amount < 0.01 else String.num(amount, 2)
	return str(int(amount))

static func with_offense(damage: float, bonuses: Dictionary) -> float:
	# 老兵 FIREPOWER 与常规攻击乘算（RA2：VeteranCombat ×）
	return damage * float(bonuses.get("attack_bonus", 1.0)) * float(bonuses.get("veteran_attack", 1.0))

## 老兵 ROF 修正后的冷却（RA2 VetROF=0.6 → 射速更快）
static func veteran_cooldown(base: float, bonuses: Dictionary) -> float:
	return max(0.05, base * float(bonuses.get("veteran_rof", 1.0)))

## 局外防御加成（作为除数，越高受伤越少）
static func with_defense(damage: float, bonuses: Dictionary) -> float:
	return damage / maxf(0.05, float(bonuses.get("defense_bonus", 1.0))) \
		/ maxf(0.05, float(bonuses.get("veteran_defense", 1.0)))

## 完整伤害预估（AI/UI）；发射/投射物传 null 防御，实际防御只在 receive_hit 扣一次。
## dist_px：弹着点到目标中心的距离（格 = PX_PER_CELL）。>0 时按 RA2 CellSpread/PercentAtMax 衰减。
## target：目标节点，用于 ProneDamage（卧倒减免）判定；不传则不减免。
static func full_damage(weapon, target_armor: String, attacker_bonus = null, defender_bonus = null, target_ra2_armor: String = "", dist_px: float = 0.0, target = null) -> float:
	var d := raw_damage(weapon, target_armor, target_ra2_armor)
	var wh := str(weapon.get("ra2_warhead", "")) if weapon is Dictionary else ""
	if wh == "RA3_PRISM" and target != null:
		d = Ra3MirageDamage.raw_damage(weapon,target)
	if wh != "" and Ra2Damage.has(wh):
		# RA2 Warhead.computeDamage：Verses 之后、量化之前
		if target != null and Ra2Damage.is_prone(target):
			d *= Ra2Damage.prone_damage(wh)
		# RA2 Warhead.detonate：PercentAtMax 线性衰减
		d *= Ra2Damage.distance_factor(dist_px, wh)
	d = with_offense(d, attacker_bonus if attacker_bonus is Dictionary else {})
	return with_defense(d, defender_bonus if defender_bonus is Dictionary else {})

## 5 大面向玩家的战术目标归类（隐藏 special_1 / special_2 / flak / plate 等底层护甲术语）
const TACTICAL_BUCKETS := ["infantry", "light", "heavy", "building", "air"]
const TACTICAL_BUCKET_LABELS := {
	"infantry": "步兵",
	"light": "轻甲",
	"heavy": "重甲",
	"building": "建筑",
	"air": "空中",
}
const TACTICAL_BUCKET_COLORS := {
	"infantry": Color(0.43, 0.91, 0.72),
	"light": Color(0.49, 0.83, 0.99),
	"heavy": Color(0.99, 0.83, 0.30),
	"building": Color(0.85, 0.71, 1.00),
	"air": Color(0.98, 0.66, 0.83),
}
const ROLE_BADGE_COLORS := {
	"anti_inf": Color(0.23, 0.51, 0.96),
	"anti_armor": Color(0.96, 0.62, 0.04),
	"anti_air": Color(0.02, 0.71, 0.83),
	"siege": Color(0.66, 0.33, 0.97),
}
const ROLE_BADGE_LABELS := {
	"anti_inf": "反步",
	"anti_armor": "反甲",
	"anti_air": "防空",
	"siege": "攻城",
}

static var _weapon_profile_cache: Dictionary = {}
static var _role_badge_cache: Dictionary = {}
static var _tactical_summary_cache: Dictionary = {}

static func clear_ui_caches() -> void:
	_weapon_profile_cache.clear()
	_role_badge_cache.clear()
	_tactical_summary_cache.clear()

static func tactical_armor_id(entity) -> String:
	if entity == null:
		return ""
	if entity is Dictionary:
		var d: Dictionary = entity
		var role := str(d.get("role", "")).to_lower()
		var tags: Array = d.get("tags", []) if d.get("tags", []) is Array else []
		var cnc4_arm := str(d.get("cnc4_armor", "")).to_lower()
		if role == "air" or tags.has("air") or str(d.get("armor", "")).to_lower() == "air" or cnc4_arm == "medium_air":
			return "air"
		if d.has("foundation") or role == "structure" or tags.has("structure") or cnc4_arm == "reinforced":
			return "building"
		if role == "infantry" or tags.has("infantry"):
			return "infantry"
		if not cnc4_arm.is_empty():
			if cnc4_arm == "light":
				return "light"
			return "heavy"
		var ra2_arm := str(d.get("ra2_armor", "")).to_lower()
		if not ra2_arm.is_empty():
			if ra2_arm in ["none", "flak", "plate"]:
				return "infantry"
			if ra2_arm == "light":
				return "light"
			if ra2_arm in ["medium", "heavy", "special_1", "special_2"]:
				return "heavy"
			if ra2_arm in ["wood", "steel", "concrete"]:
				return "building"
		var eng_arm := str(d.get("armor", "")).to_lower()
		match eng_arm:
			"unarmored", "none", "flak", "plate": return "infantry"
			"light": return "light"
			"medium", "heavy": return "heavy"
			"structure", "wood", "steel", "concrete", "reinforced": return "building"
			"air": return "air"
		return "heavy"
	if not is_instance_valid(entity):
		return ""
	if entity is Building:
		return "building"
	if entity is Unit:
		if entity.is_air_target():
			return "air"
		var td = entity.get("data")
		if td is Dictionary and not (td as Dictionary).is_empty():
			return tactical_armor_id(td)
		return tactical_armor_id({"armor": str(entity.armor)})
	return ""

static func tactical_armor_label(entity) -> String:
	var bid := tactical_armor_id(entity)
	return str(TACTICAL_BUCKET_LABELS.get(bid, ""))

static func tactical_armor_color(bucket_id: String) -> Color:
	return TACTICAL_BUCKET_COLORS.get(bucket_id, Color(0.82, 0.86, 0.90))

static func _weapon_cache_key(weapon: Dictionary) -> String:
	var wh := str(weapon.get("ra2_warhead", ""))
	var cnc4 := str(weapon.get("cnc4_category", ""))
	var at := str(weapon.get("attack_type", ""))
	var aa := "1" if can_hit_air(weapon) else "0"
	var ag := "0" if (weapon.get("ra2_ag", true) == false or GameData.projectile_blocks_ground(str(weapon.get("ra2_projectile", "")))) else "1"
	var rng := int(roundf(float(weapon.get("range", 0.0))))
	return "%s|%s|%s|%s|%s|%d" % [cnc4, wh, at, aa, ag, rng]

## 计算单把武器对 5 大战术桶的典型倍率（已过滤 special_1 / special_2 噪点）
static func weapon_bucket_scores(weapon: Dictionary) -> Dictionary:
	if weapon == null or weapon.is_empty():
		return {}
	var key := _weapon_cache_key(weapon)
	if _weapon_profile_cache.has(key):
		return _weapon_profile_cache[key]
	var scores := {"infantry": 1.0, "light": 1.0, "heavy": 1.0, "building": 1.0, "air": 0.0}
	var aa := can_hit_air(weapon)
	var ag: bool = not (weapon.get("ra2_ag", true) == false or GameData.projectile_blocks_ground(str(weapon.get("ra2_projectile", ""))))
	if weapon.has("cnc4_category"):
		var cat := str(weapon.cnc4_category).to_upper()
		if cat == "MISSILE":
			cat = "ROCKET"
		var rules_armor: Dictionary = Cnc4Progression.Commander.rules().armor
		scores["infantry"] = float(rules_armor.get("light", {}).get(cat, 1.0)) if ag else 0.0
		scores["light"] = float(rules_armor.get("light", {}).get(cat, 1.0)) if ag else 0.0
		var mg := float(rules_armor.get("medium_ground", {}).get(cat, 1.0))
		var hv := float(rules_armor.get("heavy", {}).get(cat, 1.0))
		scores["heavy"] = maxf(mg, hv) if ag else 0.0
		scores["building"] = float(rules_armor.get("reinforced", {}).get(cat, 1.0)) if ag else 0.0
		scores["air"] = float(rules_armor.get("medium_air", {}).get(cat, 1.0)) if aa else 0.0
	else:
		var wh := str(weapon.get("ra2_warhead", ""))
		if wh != "" and GameData.has_ra2_warhead(wh):
			var v_none := maxf(0.0, GameData.ra2_verse(wh, "none"))
			var v_flak := maxf(0.0, GameData.ra2_verse(wh, "flak"))
			var v_plate := maxf(0.0, GameData.ra2_verse(wh, "plate"))
			var v_light := maxf(0.0, GameData.ra2_verse(wh, "light"))
			var v_med := maxf(0.0, GameData.ra2_verse(wh, "medium"))
			var v_heavy := maxf(0.0, GameData.ra2_verse(wh, "heavy"))
			var v_wood := maxf(0.0, GameData.ra2_verse(wh, "wood"))
			var v_steel := maxf(0.0, GameData.ra2_verse(wh, "steel"))
			var v_conc := maxf(0.0, GameData.ra2_verse(wh, "concrete"))
			scores["infantry"] = (v_none * 0.5 + v_flak * 0.25 + v_plate * 0.25) if ag else 0.0
			scores["light"] = v_light if ag else 0.0
			scores["heavy"] = (v_med * 0.45 + v_heavy * 0.55) if ag else 0.0
			scores["building"] = (v_wood * 0.25 + v_steel * 0.45 + v_conc * 0.30) if ag else 0.0
			scores["air"] = maxf(v_light, v_med) if aa else 0.0
		else:
			var at := str(weapon.get("attack_type", "bullet"))
			scores["infantry"] = multiplier(at, "unarmored") if ag else 0.0
			scores["light"] = multiplier(at, "light") if ag else 0.0
			scores["heavy"] = ((multiplier(at, "medium") + multiplier(at, "heavy")) * 0.5) if ag else 0.0
			scores["building"] = multiplier(at, "structure") if ag else 0.0
			scores["air"] = multiplier(at, "air") if aa else 0.0
	_weapon_profile_cache[key] = scores
	return scores

## 单把武器对具体目标的真实护甲倍率；-1.0 表示无法攻击该域/无武装
static func counter_ratio(weapon: Dictionary, target) -> float:
	if weapon == null or weapon.is_empty() or not is_instance_valid(target):
		return -1.0
	var is_air := (target is Unit) and (target as Unit).is_air_target()
	if is_air and not can_hit_air(weapon):
		return -1.0
	if not is_air and (weapon.get("ra2_ag", true) == false or GameData.projectile_blocks_ground(str(weapon.get("ra2_projectile", "")))):
		return -1.0
	if weapon.has("cnc4_category"):
		return Cnc4GdiAbilities.combat_chain_mult(weapon, target)
	var wh := str(weapon.get("ra2_warhead", ""))
	if wh != "" and GameData.has_ra2_warhead(wh):
		var td = target.get("data")
		var ra2_arm := str((td as Dictionary).get("ra2_armor", "")) if td is Dictionary else ""
		var cls := ra2_arm if not ra2_arm.is_empty() else GameData.to_ra2_armor(str(target.get("armor")))
		var v := GameData.ra2_verse(wh, cls)
		if v >= 0.0:
			return v
	var at := str(weapon.get("attack_type", "bullet"))
	var eng_arm := "air" if is_air else GameData.to_engine_armor(str(target.get("armor")))
	return multiplier(at, eng_arm)

## 统一实时克制评级：strong / normal / weak / blocked
static func counter_grade(weapon: Dictionary, target) -> String:
	var ratio := counter_ratio(weapon, target)
	if ratio < 0.0:
		return "blocked"
	if ratio <= 0.01:
		return "weak"
	if weapon.has("cnc4_category"):
		if ratio >= 1.15:
			return "strong"
		if ratio <= 0.75:
			return "weak"
		return "normal"
	var is_air := (target is Unit) and (target as Unit).is_air_target()
	if is_air and can_hit_air(weapon) and ratio >= 0.85:
		return "strong"
	if ratio >= 1.15:
		return "strong"
	if ratio <= 0.45:
		return "weak"
	if ratio >= 0.92:
		var scores := weapon_bucket_scores(weapon)
		var floor_v := minf(minf(float(scores.get("infantry", 1.0)), float(scores.get("light", 1.0))),
			minf(float(scores.get("heavy", 1.0)), float(scores.get("building", 1.0))))
		if floor_v <= 0.58:
			return "strong"
	return "normal"

## 汇总当前选中单位（或单个防御建筑）对敌方目标的克制情况
static func evaluate_attackers(attackers: Array, target) -> Dictionary:
	var bucket := tactical_armor_id(target)
	var out := {
		"total": 0, "strong": 0, "normal": 0, "weak": 0, "blocked": 0,
		"cursor_grade": "", "single_ratio": -1.0, "single_grade": "",
		"target_armor": str(TACTICAL_BUCKET_LABELS.get(bucket, "")),
		"target_armor_color": tactical_armor_color(bucket),
		"is_air": (target is Unit) and (target as Unit).is_air_target(),
		"summary_line": "",
	}
	if not is_instance_valid(target) or attackers.is_empty():
		return out
	var last_ratio := -1.0
	var last_grade := ""
	for actor in attackers:
		if not is_instance_valid(actor) or actor.is_queued_for_deletion():
			continue
		if float(actor.get("hp")) <= 0.0:
			continue
		var spec: Dictionary = {}
		var domain_ok := false
		if actor is Building:
			spec = actor.weapon if actor.weapon is Dictionary else {}
			if spec.is_empty():
				continue
			domain_ok = actor.attack_order_reason(target).is_empty()
		elif actor is Unit:
			if actor.embarked_in != null or actor.is_ordinary_harvester():
				continue
			spec = actor._weapon_for_target(target)
			if spec.is_empty():
				spec = actor.weapon if actor.weapon is Dictionary else {}
			if spec.is_empty():
				continue
			domain_ok = actor.attack_domain_valid(target)
		else:
			continue
		out["total"] = int(out["total"]) + 1
		if not domain_ok:
			out["blocked"] = int(out["blocked"]) + 1
			last_ratio = -1.0
			last_grade = "blocked"
			continue
		var g := counter_grade(spec, target)
		var r := counter_ratio(spec, target)
		out[g] = int(out[g]) + 1
		last_ratio = r
		last_grade = g
	var total := int(out["total"])
	if total == 0:
		return out
	var n_strong := int(out["strong"])
	var n_normal := int(out["normal"])
	var n_weak := int(out["weak"])
	var n_blocked := int(out["blocked"])
	if n_blocked == total:
		out["cursor_grade"] = "blocked"
	elif n_strong > 0 and n_strong >= n_weak:
		out["cursor_grade"] = "strong"
	elif n_strong == 0 and n_weak > n_normal:
		out["cursor_grade"] = "weak"
	else:
		out["cursor_grade"] = "normal"
	if total == 1:
		out["single_ratio"] = last_ratio
		out["single_grade"] = last_grade
		match last_grade:
			"strong": out["summary_line"] = "▲ 克制 %d%%" % roundi(last_ratio * 100.0)
			"weak": out["summary_line"] = "▼ 刮痧 %d%%" % roundi(last_ratio * 100.0)
			"blocked": out["summary_line"] = "✕ 不可防空" if bool(out["is_air"]) else "✕ 无法攻击"
			_: out["summary_line"] = "＝ 普通 %d%%" % roundi(last_ratio * 100.0)
	else:
		var parts := PackedStringArray()
		if n_strong > 0: parts.append("▲%d" % n_strong)
		if n_normal > 0: parts.append("＝%d" % n_normal)
		if n_weak > 0: parts.append("▼%d" % n_weak)
		if n_blocked > 0: parts.append("✕%d" % n_blocked)
		out["summary_line"] = " ".join(parts)
	return out

## 收集实体全部可用武器（主武器 + 防空副武器 + 副武器 + 部署武器），避免遗漏防空/部署克制
static func entity_weapons(entity_data: Dictionary) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if entity_data.is_empty():
		return out
	for key in ["weapon", "anti_air_weapon", "secondary_weapon", "deployed_weapon", "elite_weapon"]:
		var w = entity_data.get(key)
		if w is Dictionary and not (w as Dictionary).is_empty():
			if key == "elite_weapon" and not out.is_empty():
				continue
			out.append(w)
	return out

static func _is_noncombat_role(entity_data: Dictionary) -> bool:
	var role := str(entity_data.get("role", "")).to_lower()
	if role in ["economy", "harvester", "mcv", "engineer"]:
		return true
	if entity_data.has("harvester"):
		return true
	var tags: Array = entity_data.get("tags", []) if entity_data.get("tags", []) is Array else []
	return tags.has("harvester") or tags.has("mcv")

## 判断生产卡片对应的兵种/防御是否强克指定敌方目标（用于右侧栏反制高亮）
static func entity_counters_target(entity_data: Dictionary, target) -> bool:
	if entity_data.is_empty() or not is_instance_valid(target):
		return false
	if _is_noncombat_role(entity_data):
		return false
	for w in entity_weapons(entity_data):
		if counter_grade(w, target) == "strong":
			return true
	return false

## Cameo 右下角极简定位微点（仅 1 个主定位色点，无冗余贴字）
static func unit_role_badge(entity_data: Dictionary) -> Dictionary:
	if entity_data.is_empty():
		return {}
	var sid := str(entity_data.get("id", ""))
	if not sid.is_empty() and _role_badge_cache.has(sid):
		return _role_badge_cache[sid]
	var weapons := entity_weapons(entity_data)
	if weapons.is_empty() or _is_noncombat_role(entity_data):
		if not sid.is_empty(): _role_badge_cache[sid] = {}
		return {}
	var merged := {"infantry": 0.0, "light": 0.0, "heavy": 0.0, "building": 0.0, "air": 0.0}
	var any_aa := false
	var main_cat := str(weapons[0].get("cnc4_category", "")).to_upper()
	var max_range := 0.0
	for w in weapons:
		max_range = maxf(max_range, float(w.get("range", 0.0)))
		if can_hit_air(w):
			any_aa = true
		var s := weapon_bucket_scores(w)
		for b in TACTICAL_BUCKETS:
			merged[b] = maxf(float(merged[b]), float(s.get(b, 0.0)))
	var tags: Array = entity_data.get("tags", []) if entity_data.get("tags", []) is Array else []
	var has_aa_slot := entity_data.get("anti_air_weapon") is Dictionary and not (entity_data.get("anti_air_weapon") as Dictionary).is_empty()
	var badge_id := ""
	if main_cat == "ROCKET" or main_cat == "MISSILE" or (any_aa and (tags.has("anti_air") or tags.has("aa") or (has_aa_slot and float(merged["heavy"]) <= 0.72) or (float(merged["heavy"]) <= 0.65 and float(merged["building"]) <= 0.35))):
		badge_id = "anti_air"
	elif main_cat == "BLAST" or (float(merged["building"]) >= 0.85 and (float(merged["building"]) > float(merged["heavy"]) + 0.1 or max_range >= 420.0)):
		badge_id = "siege"
	elif main_cat in ["CANNON", "LASER"] or (float(merged["heavy"]) >= 0.85 and float(merged["heavy"]) >= float(merged["infantry"]) + 0.12):
		badge_id = "anti_armor"
	elif main_cat == "GUN" or (float(merged["infantry"]) >= 0.85 and float(merged["infantry"]) >= float(merged["heavy"]) + 0.12):
		badge_id = "anti_inf"
	elif any_aa and float(merged["air"]) >= 0.85:
		badge_id = "anti_air"
	elif float(merged["heavy"]) >= 0.85:
		badge_id = "anti_armor"
	elif float(merged["infantry"]) >= 0.85:
		badge_id = "anti_inf"
	var res := {} if badge_id.is_empty() else {
		"id": badge_id,
		"label": str(ROLE_BADGE_LABELS.get(badge_id, "")),
		"color": ROLE_BADGE_COLORS.get(badge_id, Color.WHITE),
	}
	if not sid.is_empty():
		_role_badge_cache[sid] = res
	return res

## 单位/建筑的 5 大目标攻防摘要（供 ProductionInspector 彩色单行展示与简洁文案）
static func entity_tactical_summary(entity_data: Dictionary) -> Dictionary:
	if entity_data.is_empty():
		return {}
	var sid := str(entity_data.get("id", ""))
	if not sid.is_empty() and _tactical_summary_cache.has(sid):
		return _tactical_summary_cache[sid]
	var self_id := tactical_armor_id(entity_data)
	var weapons := entity_weapons(entity_data)
	var strong: Array[String] = []
	var weak: Array[String] = []
	var can_air := false
	if not weapons.is_empty():
		var merged := {"infantry": 0.0, "light": 0.0, "heavy": 0.0, "building": 0.0, "air": 0.0}
		var is_cnc4 := false
		for w in weapons:
			if w.has("cnc4_category"):
				is_cnc4 = true
			if can_hit_air(w):
				can_air = true
			var s := weapon_bucket_scores(w)
			for b in TACTICAL_BUCKETS:
				merged[b] = maxf(float(merged[b]), float(s.get(b, 0.0)))
		var g_floor := minf(minf(float(merged["infantry"]), float(merged["light"])),
			minf(float(merged["heavy"]), float(merged["building"])))
		for b in ["infantry", "light", "heavy", "building"]:
			var v := float(merged[b])
			if (is_cnc4 and v >= 1.15) or (not is_cnc4 and (v >= 1.15 or (v >= 0.92 and g_floor <= 0.58))):
				strong.append(str(TACTICAL_BUCKET_LABELS[b]))
			elif (is_cnc4 and v <= 0.75) or (not is_cnc4 and v <= 0.45):
				weak.append(str(TACTICAL_BUCKET_LABELS[b]))
		if can_air and float(merged["air"]) >= 0.85:
			if strong.size() < 3:
				strong.append("空中")
		if strong.size() > 3:
			strong = strong.slice(0, 3)
		if weak.size() > 2:
			weak = weak.slice(0, 2)
	var out := {
		"self_id": self_id,
		"self_label": str(TACTICAL_BUCKET_LABELS.get(self_id, "")),
		"has_weapon": not weapons.is_empty(),
		"strong": strong,
		"weak": weak,
		"can_air": can_air,
	}
	if not sid.is_empty():
		_tactical_summary_cache[sid] = out
	return out

## ProductionInspector 单行彩色 BBCode 战术克制条
static func format_tactical_bbcode(entity_data: Dictionary) -> String:
	var s := entity_tactical_summary(entity_data)
	if s.is_empty():
		return ""
	var parts := PackedStringArray()
	var self_lbl := str(s.get("self_label", ""))
	if not self_lbl.is_empty():
		var col_hex := tactical_armor_color(str(s.get("self_id", ""))).to_html(false)
		parts.append("[color=#94a3b8]自身[/color] [color=#%s]%s[/color]" % [col_hex, self_lbl])
	if bool(s.get("has_weapon", false)):
		var strong: Array = s.get("strong", [])
		var weak: Array = s.get("weak", [])
		if not strong.is_empty():
			parts.append("[color=#4ade80]克[/color] [color=#86efac]%s[/color]" % "·".join(PackedStringArray(strong)))
		if not weak.is_empty():
			parts.append("[color=#fb7185]弱[/color] [color=#fda4af]%s[/color]" % "·".join(PackedStringArray(weak)))
		if bool(s.get("can_air", false)):
			if not strong.has("空中"):
				parts.append("[color=#38bdf8]可防空[/color]")
		else:
			parts.append("[color=#64748b]不可防空[/color]")
	return "  ".join(parts)

## 对 UI 展示用的克制提示（5 大目标精简版，告别 special_1 / 木甲等底层术语）
static func describe_weapon(weapon) -> String:
	if weapon == null or not (weapon is Dictionary) or weapon.is_empty():
		return "无武装"
	var scores := weapon_bucket_scores(weapon)
	var is_cnc4: bool = weapon.has("cnc4_category")
	var can_air := can_hit_air(weapon)
	var g_floor := minf(minf(float(scores["infantry"]), float(scores["light"])),
		minf(float(scores["heavy"]), float(scores["building"])))
	var strong := PackedStringArray()
	var weak := PackedStringArray()
	for b in ["infantry", "light", "heavy", "building"]:
		var v := float(scores[b])
		if (is_cnc4 and v >= 1.15) or (not is_cnc4 and (v >= 1.15 or (v >= 0.92 and g_floor <= 0.58))):
			strong.append(str(TACTICAL_BUCKET_LABELS[b]))
		elif (is_cnc4 and v <= 0.75) or (not is_cnc4 and v <= 0.45):
			weak.append(str(TACTICAL_BUCKET_LABELS[b]))
	if can_air and float(scores["air"]) >= 0.85 and strong.size() < 3:
		strong.append("空中")
	var parts := PackedStringArray()
	if not strong.is_empty():
		parts.append("克 " + "·".join(strong))
	if not weak.is_empty():
		parts.append("弱 " + "·".join(weak))
	if parts.is_empty():
		parts.append("均衡火力")
	parts.append("可防空" if can_air else "不可防空")
	return " · ".join(parts)

## 秒伤期望（不含克制）
static func dps(weapon) -> float:
	if weapon == null or weapon.is_empty():
		return 0.0
	var dmg := float(weapon.get("damage", 0.0))
	var cd: float = max(0.05, float(weapon.get("cooldown", 1.0)))
	var burst: int = int(max(1, int(weapon.get("burst", 1))))
	return dmg * float(burst) / cd
