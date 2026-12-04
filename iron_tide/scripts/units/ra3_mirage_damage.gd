class_name Ra3MirageDamage
extends RefCounted
## Cross-game adapter approved by the user; never rewrite Yuri target stats.
static var reference: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/ra3_mirage_targets.json"))

# 跨作仅使用 RA3 甲型映射，目标血量不参与倍率。
const GDI_PROFILES := {
	"C4GDI_TROOPER":"anti_vehicle_infantry", "C4GDI_COMMANDO":"commando",
	"C4GDI_BULLDOG":"ifv", "C4GDI_TALON":"ifv", "C4GDI_STRIKER":"ifv",
	"C4GDI_ORCA":"tank", "C4GDI_HUNTER":"tank", "C4GDI_TITAN":"tank",
	"C4GDI_WOLF":"tank", "C4GDI_SHOCKWAVE":"artillery", "C4GDI_SANDSTORM":"artillery",
	"C4GDI_MAMMOTH":"tank", "C4GDI_MASTODON":"artillery", "C4GDI_REFRACTOR":"tank",
	"C4GDI_MCV":"mcv", "C4GDI_MCV_DEF":"mcv", "C4GDI_MCV_SUP":"mcv",
	"C4GDI_CRAWLER":"construction_yard", "C4GDI_CRAWLER_DEF":"construction_yard",
	"C4GDI_CRAWLER_SUP":"construction_yard", "C4GDI_GUARDIAN":"defense", "C4GDI_MISSILE":"defense"
}

static func profile_key(profiles: Dictionary, id: String, category: String) -> String:
	if GDI_PROFILES.has(id): return GDI_PROFILES[id]
	return profiles.mapping.get(id,profiles.fallback[category])

static func profile(target) -> Dictionary:
	if not is_instance_valid(target) or not (target is Unit or target is Building): return {}
	if target is Unit and target.data.get("veteran",{}).get("native_ra3",false): return {}
	if target is Unit and target.data.get("ra3_native",false): return {}
	var id: String = target.unit_id if target is Unit else target.building_id
	var category := "building" if target is Building else ("naval" if target.is_naval else ("infantry" if AlliedAbilities.infantry(target) else "vehicle"))
	return reference.profiles[profile_key(reference,id,category)]

static func raw_damage(weapon: Dictionary, target) -> float:
	var row := profile(target)
	var damage := float(weapon.get("damage",0.0))
	if row.is_empty(): return damage
	# 跨作保留原版甲型系数，固定倍率只在受击时应用。
	if CombatMath.Economy.game_of(target) in [0,2]: return damage*float(row.prism_multiplier)
	# Baseline config, never current/max HP: wounds and health upgrades must not
	# change outgoing damage. Generic/Yuri armor is replaced, not applied twice.
	var hp := float(target.data.get("hp",row.hp))
	return damage*float(row.prism_multiplier)*hp/float(row.hp)
