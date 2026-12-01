class_name ChroniclesCombatRules
extends RefCounted
## 英雄列传 FPS/TPS 战斗克制唯一事实源（严格对接 data/ra2/warheads.json 原版红警2 弹头×护甲矩阵）。
## 解决原版 FPS 中“步枪全额打重坦、军犬啃坦克/防御塔、狙击手点爆坦克、坦克炮秒步兵”等克制失衡问题。

const UNIT_ARMOR: Dictionary = {
	"E1": "none",
	"DOG": "none",
	"JUMPJET": "none",
	"SNIPE": "none",
	"CLEG": "none",
	"FLAKT": "none",
	"E2": "flak",
	"GHOST": "flak",
	"GHOST_BOSS": "flak",
	"GGI": "plate",
	"SHK": "plate",
	"FV": "light",
	"MGTK": "light",
	"SREF": "light",
	"MTNK": "heavy",
	"HTNK": "heavy",
	"TTNK": "heavy",
	"HTK": "heavy",
	"PRISM_TITAN_BOSS": "heavy",
}

const STRUCTURE_ARMOR: Dictionary = {
	"ENEMY_BARRACKS": "steel",
	"ENEMY_WARFACTORY": "wood",
	"ENEMY_PILLBOX": "steel",
	"ENEMY_CONYARD": "concrete",
	"ENEMY_POWER": "wood",
	"ENEMY_PRISM": "steel",
	"ENEMY_REFINERY": "wood",
	"ENEMY_AIRFIELD": "steel",
	"SENTRY": "steel",
	"FLAK_TOWER": "steel",
	"TESLA_COIL": "steel",
	"POWER_PLANT": "steel",
	"RADIO": "steel",
}

const ARMOR_LABELS: Dictionary = {
	"none": "步兵",
	"flak": "防弹",
	"plate": "重步",
	"light": "轻甲",
	"heavy": "重甲",
	"wood": "建筑",
	"steel": "钢构",
	"concrete": "工事",
}

const WARHEAD_LABELS: Dictionary = {
	"SA": "轻武器",
	"AP": "穿甲",
	"HE": "高爆",
	"FlakWH": "防空破片",
	"Electric": "高压磁暴",
	"HollowPoint": "反步兵",
	"ParasiteDog": "撕咬",
	"MirageWH": "光热",
	"CometWH": "光棱拆建",
	"ChronoBeam": "超时空",
	"Melee": "锅盖冲击",
}

static func armor_for_unit(kind: String) -> String:
	return str(UNIT_ARMOR.get(kind.to_upper(), "none"))

static func armor_for_structure(kind: String) -> String:
	return str(STRUCTURE_ARMOR.get(kind.to_upper(), "steel"))

static func armor_label(armor_class: String) -> String:
	return str(ARMOR_LABELS.get(armor_class, "常规"))

static func is_vehicle_or_building_armor(armor_class: String) -> bool:
	return armor_class in ["light", "medium", "heavy", "wood", "steel", "concrete"]

static func counter_tip_for_armor(armor_class: String) -> String:
	match armor_class:
		"heavy":
			return "⚠ 轻武器对重甲大幅跳弹！请改用 [3]磁暴线圈 / [6]磁暴兵 / [7]犀牛坦克 / [9]磁暴坦克 或 [G]燃烧瓶反甲！"
		"light":
			return "⚠ 轻武器对装甲载具衰减明显！呼叫 [7]犀牛坦克 / [6]磁暴兵 / [9]磁暴坦克 迅速穿甲击杀！"
		"wood", "steel", "concrete":
			return "⚠ 冲锋步枪拆建筑效率偏低！请投掷 [G]起义燃烧瓶 或让 [7]犀牛坦克 轰击建筑！"
		_:
			return ""

static func can_warhead_hurt(warhead: String, armor_class: String, target_airborne: bool = false) -> bool:
	var r := resolve_damage(100.0, warhead, armor_class, target_airborne)
	return float(r.mult) > 0.02

static func _ra2_base_verse(warhead: String, armor_class: String, fallback: float) -> float:
	if Engine.has_singleton("GameData") or (GameData != null and GameData.has_method("ra2_verse")):
		var v: float = GameData.ra2_verse(warhead, armor_class)
		if v >= 0.0:
			return v
	return fallback

## 计算最终伤害、克制倍率与反馈标签（counter / normal / resist / immune）
static func resolve_damage(
	raw_damage: float,
	warhead: String,
	armor_class: String,
	target_airborne: bool = false,
	opts: Dictionary = {}
) -> Dictionary:
	if raw_damage <= 0.0:
		return {"damage": 0.0, "mult": 0.0, "tag": "immune"}

	var armor := armor_class if not armor_class.is_empty() else "none"
	var mult := 1.0

	match warhead:
		"SA":
			# 步枪/冲锋枪/哨戒炮/机枪碉堡：专精反步兵，对轻甲/重甲/建筑显著衰减，逼出专业反甲兵种与燃烧瓶
			if armor == "none":
				mult = 1.15
			elif armor == "flak":
				mult = 0.90
			elif armor == "plate":
				mult = 0.70
			elif armor == "light":
				mult = 0.35
			elif armor in ["medium", "heavy"]:
				mult = 0.15
			elif armor == "wood":
				mult = 0.45
			elif armor == "steel":
				mult = 0.30
			elif armor == "concrete":
				mult = 0.18
			else:
				mult = _ra2_base_verse("SA", armor, 1.0)
			if bool(opts.get("prone_ap", false)):
				# 炉火卧倒「金鳞战垒」热能弹药：反步兵与重步极强，对轻甲/重甲/建筑略有穿透但仍远弱于专业反甲
				if armor in ["none", "flak"]:
					mult = maxf(mult, 1.15)
				elif armor == "plate":
					mult = maxf(mult, 0.95)
				elif armor == "light":
					mult = maxf(mult, 0.48)
				elif armor in ["medium", "heavy"]:
					mult = maxf(mult, 0.26)
				elif armor in ["wood", "steel", "concrete"]:
					mult = maxf(mult, 0.38)
			if target_airborne:
				var is_player := bool(opts.get("is_player", false))
				mult *= 0.72 if is_player else 0.35
		"AP":
			# 灰熊/犀牛坦克主炮、重装大兵反甲火箭：重甲与轻甲绝对克星，炮打步兵极弱
			mult = _ra2_base_verse("AP", armor, 1.0)
			if armor in ["none", "flak", "plate"]:
				mult = 0.20
			elif armor == "light":
				mult = 1.15
			elif armor in ["medium", "heavy"]:
				mult = 1.40
			elif armor in ["wood", "steel", "concrete"]:
				mult = maxf(mult, 0.90)
		"HE":
			# 起义迫击炮摩托燃烧瓶 / 多功能车火箭 / 金鳞破盾冲击波
			mult = _ra2_base_verse("HE", armor, 1.0)
			if bool(opts.get("anti_structure", false)):
				# 玩家起义燃烧瓶 [G]：焚城破建 ×1.60、步兵群 ×1.25、轻甲 ×1.05、重甲 ×0.95
				if armor in ["wood", "steel", "concrete"]:
					mult = 1.60
				elif armor == "heavy":
					mult = 0.95
				elif armor == "light":
					mult = 1.05
				else:
					mult = 1.25
			elif bool(opts.get("is_burst", false)):
				# 炉火金鳞破盾冲击波：近身清步兵特强，对建筑与轻甲亦有冲击力，对重甲偏弱
				if armor in ["none", "flak", "plate"]:
					mult = 1.25
				elif armor in ["wood", "steel", "concrete"]:
					mult = 1.25
				elif armor == "light":
					mult = 0.85
				elif armor == "heavy":
					mult = 0.55
		"FlakWH":
			# 防空步兵 / 苏联防空炮 / 龙卫防空履带车：绝对空军克星，对重甲坦克/建筑几乎无效
			if target_airborne:
				mult = 2.15
			else:
				if armor == "none":
					mult = 1.20
				elif armor == "flak":
					mult = 1.0
				elif armor == "plate":
					mult = 0.72
				elif armor == "light":
					mult = 0.45
				elif armor in ["medium", "heavy"]:
					mult = 0.12
				elif armor in ["wood", "steel", "concrete"]:
					mult = 0.10
				else:
					mult = _ra2_base_verse("FlakTWH", armor, 0.5)
		"Electric":
			# 磁暴步兵 / 磁暴线圈 / 磁暴坦克：高压电弧专克重甲、轻甲与精锐重步，对建筑减半，不可打空
			if target_airborne:
				mult = 0.0
			else:
				if armor in ["medium", "heavy"]:
					mult = 1.45
				elif armor == "light":
					mult = 1.25
				elif armor == "plate":
					mult = 1.30
				elif armor in ["none", "flak"]:
					mult = 1.05
				elif armor in ["wood", "steel", "concrete"]:
					mult = 0.55
				else:
					mult = _ra2_base_verse("Electric", armor, 1.0)
		"HollowPoint":
			# 盟军狙击手 / 海豹突击队：反步兵致命杀手，对载具与建筑近乎无效
			if armor == "none":
				mult = 1.80
			elif armor in ["flak", "plate"]:
				mult = 1.15
			else:
				mult = 0.08
		"ParasiteDog":
			# 盟军军犬：撕咬步兵极快，对载具/防御塔/建筑完全免疫
			if armor in ["none", "flak", "plate"]:
				mult = 1.25
			else:
				mult = 0.0
		"MirageWH":
			# 幻影坦克光热炮：原版伏击反步兵与反装甲俱佳，但拆建筑极弱
			if armor in ["none", "flak", "plate"]:
				mult = 1.30
			elif armor == "light":
				mult = 1.20
			elif armor in ["medium", "heavy"]:
				mult = 1.10
			elif armor in ["wood", "steel", "concrete"]:
				mult = 0.20
			else:
				mult = _ra2_base_verse("MirageWH", armor, 1.0)
		"CometWH":
			# 光棱坦克/光谱塔光棱束：拆建筑/防御塔毁灭级（×2.20），清步兵强（×1.25+折射），打重甲坦克减半（×0.45）
			if armor in ["wood", "steel", "concrete"]:
				mult = 2.20
			elif armor in ["none", "flak", "plate"]:
				mult = 1.25
			elif armor == "light":
				mult = 0.80
			elif armor in ["medium", "heavy"]:
				mult = 0.45
			else:
				mult = _ra2_base_verse("CometWH", armor, 1.0)
		"ChronoBeam":
			if armor in ["none", "flak", "plate"]:
				mult = 1.15
			elif armor in ["light", "medium", "heavy"]:
				mult = 1.05
			else:
				mult = 0.50
		"Melee":
			# 炉火凹窝锅盖近战：专克贴脸军犬与步兵，敲坦克/建筑极弱
			if armor in ["none", "flak", "plate"]:
				mult = 1.30
			elif armor == "light":
				mult = 0.35
			else:
				mult = 0.18
		_:
			mult = _ra2_base_verse(warhead, armor, 1.0)

	var final_dmg := raw_damage * mult
	var tag := "normal"
	if mult <= 0.02:
		tag = "immune"
		final_dmg = 0.0
	elif mult >= 1.25:
		tag = "counter"
	elif mult <= 0.50:
		tag = "resist"

	return {
		"damage": final_dmg,
		"mult": mult,
		"tag": tag,
	}
