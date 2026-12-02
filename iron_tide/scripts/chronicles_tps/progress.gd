class_name ChroniclesProgress
extends RefCounted
## 英雄列传 TPS 与「后花园」独立进度管理器：
##   - 10,000 钻石购买解锁列传（通过 MetaProgress 真实扣款）
##   - 消耗军需券 + 战略核心升级列传养成轨（真实作用于 TPS 实战与后花园产出）
##   - 通关后解锁「后花园」入驻资格，入驻后实时叠加至 MetaProgress 每小时军需券与战略核心挂机收益

const SAVE_PATH := "user://chronicles_tps_progress.json"
const RANK_ORDER := {"": 0, "D": 1, "C": 2, "B": 3, "A": 4, "S": 5}

static var active_hero_id: String = ChroniclesCatalog.DEFAULT_HERO_ID
static var active_chapter_id: String = ChroniclesCatalog.DEFAULT_CHAPTER_ID
static var active_difficulty_id: String = ChroniclesCatalog.DEFAULT_DIFFICULTY_ID
static var active_start_zone_index: int = 0

static var _cache: Dictionary = {}
static var _cache_dir: String = ""

static func _default_state() -> Dictionary:
	return {
		"version": 4,
		"unlocked_heroes": [],
		"hero_upgrades": {},
		"hero_weapons": {},
		"garden_residents": [],
		"unlocked_garden_scenes": [ChroniclesCatalog.DEFAULT_GARDEN_SCENE_ID],
		"active_garden_scene": ChroniclesCatalog.DEFAULT_GARDEN_SCENE_ID,
		"chapters": {},
		"boss_codex": {},
		"mouse_sensitivity": 0.0026,
	}

static func invalidate_cache() -> void:
	_cache = {}
	_cache_dir = ""

static func load_all() -> Dictionary:
	var cur_dir := OS.get_user_data_dir()
	if not _cache.is_empty() and _cache_dir == cur_dir:
		return _cache
	var out := _default_state()
	if FileAccess.file_exists(SAVE_PATH):
		var parsed = JSON.parse_string(FileAccess.get_file_as_string(SAVE_PATH))
		if parsed is Dictionary:
			out.merge(parsed, true)
	if not (out.get("unlocked_heroes") is Array):
		out["unlocked_heroes"] = []
	if not (out.get("hero_upgrades") is Dictionary):
		out["hero_upgrades"] = {}
	if not (out.get("hero_weapons") is Dictionary):
		out["hero_weapons"] = {}
	if not (out.get("garden_residents") is Array):
		out["garden_residents"] = []
	if not (out.get("unlocked_garden_scenes") is Array):
		out["unlocked_garden_scenes"] = [ChroniclesCatalog.DEFAULT_GARDEN_SCENE_ID]
	elif not (out["unlocked_garden_scenes"] as Array).has(ChroniclesCatalog.DEFAULT_GARDEN_SCENE_ID):
		(out["unlocked_garden_scenes"] as Array).append(ChroniclesCatalog.DEFAULT_GARDEN_SCENE_ID)
	if str(out.get("active_garden_scene", "")).is_empty():
		out["active_garden_scene"] = ChroniclesCatalog.DEFAULT_GARDEN_SCENE_ID
	if not (out.get("chapters") is Dictionary):
		out["chapters"] = {}
	if not (out.get("boss_codex") is Dictionary):
		out["boss_codex"] = {}
	if not out.has("mouse_sensitivity"):
		out["mouse_sensitivity"] = 0.0026
	_cache = out
	_cache_dir = cur_dir
	return _cache

static func save_all(data: Dictionary) -> bool:
	_cache = data
	_cache_dir = OS.get_user_data_dir()
	var f := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if f == null:
		return false
	f.store_string(JSON.stringify(data, "\t"))
	f.close()
	return true

# ------------------------------------------------------------------ 10,000 钻石购买解锁列传

static func is_hero_unlocked(hero_id: String) -> bool:
	var all := load_all()
	return (all.get("unlocked_heroes", []) as Array).has(hero_id)

static func can_unlock_hero(hero_id: String) -> bool:
	var h := ChroniclesCatalog.hero(hero_id)
	if not bool(h.get("playable", false)) or is_hero_unlocked(hero_id):
		return false
	var cost := float(ChroniclesCatalog.unlock_diamonds(hero_id))
	return MetaProgress.balance("diamonds") >= cost

static func unlock_hero(hero_id: String) -> bool:
	if not can_unlock_hero(hero_id):
		return false
	var cost := float(ChroniclesCatalog.unlock_diamonds(hero_id))
	if not MetaProgress.spend("diamonds", cost):
		return false
	MetaProgress.save()
	var all := load_all()
	var unlocked: Array = all.get("unlocked_heroes", [])
	if not unlocked.has(hero_id):
		unlocked.append(hero_id)
	all["unlocked_heroes"] = unlocked
	save_all(all)
	return true

# ------------------------------------------------------------------ 列传内部养成（消耗军需券 + 战略核心）

static func upgrade_level(hero_id: String, track_id: String) -> int:
	var all := load_all()
	var hu: Dictionary = all.get("hero_upgrades", {})
	var per_hero = hu.get(hero_id, {})
	if per_hero is Dictionary:
		return int((per_hero as Dictionary).get(track_id, 0))
	return 0

static func total_upgrade_levels(hero_id: String) -> int:
	var total := 0
	for t in ChroniclesCatalog.UPGRADE_TRACKS:
		total += upgrade_level(hero_id, str(t.get("id", "")))
	return total

static func can_buy_upgrade(hero_id: String, track_id: String) -> bool:
	if not is_hero_unlocked(hero_id):
		return false
	var lvl := upgrade_level(hero_id, track_id)
	if lvl >= ChroniclesCatalog.UPGRADE_MAX_LEVEL:
		return false
	var cost := ChroniclesCatalog.upgrade_cost(track_id, lvl)
	if cost.is_empty():
		return false
	return MetaProgress.balance("credits") >= float(cost.get("credits", 0)) and MetaProgress.balance("cores") >= float(cost.get("cores", 0))

static func buy_upgrade(hero_id: String, track_id: String) -> bool:
	if not can_buy_upgrade(hero_id, track_id):
		return false
	var lvl := upgrade_level(hero_id, track_id)
	var cost := ChroniclesCatalog.upgrade_cost(track_id, lvl)
	var need_credits := float(cost.get("credits", 0))
	var need_cores := float(cost.get("cores", 0))
	# 若英雄已在后花园，先按旧速率结算已过时间的挂机收益
	if is_in_garden(hero_id):
		MetaProgress.accrue_idle()
	if not MetaProgress.spend("credits", need_credits):
		return false
	if not MetaProgress.spend("cores", need_cores):
		MetaProgress.grant("credits", need_credits)
		return false
	MetaProgress.save()
	var all := load_all()
	var hu: Dictionary = all.get("hero_upgrades", {})
	var per_hero: Dictionary = hu.get(hero_id, {}) if hu.get(hero_id, {}) is Dictionary else {}
	per_hero[track_id] = lvl + 1
	hu[hero_id] = per_hero
	all["hero_upgrades"] = hu
	save_all(all)
	Events.meta_changed.emit()
	return true

# ------------------------------------------------------------------ 英雄列传武器养成体系（消耗军需券 + 战略核心）

static func _hero_weapon_entry(hero_id: String) -> Dictionary:
	var all := load_all()
	var hw: Dictionary = all.get("hero_weapons", {})
	var raw = hw.get(hero_id, {})
	var entry: Dictionary = raw if raw is Dictionary else {}
	var default_id := ChroniclesCatalog.DEFAULT_WEAPON_ID
	var list := ChroniclesCatalog.hero_weapons(hero_id)
	if not list.is_empty():
		default_id = str((list[0] as Dictionary).get("id", default_id))
	var unlocked: Array = []
	if entry.get("unlocked") is Array:
		unlocked = (entry.get("unlocked") as Array).duplicate()
	if not unlocked.has(default_id):
		unlocked.append(default_id)
	var equipped := str(entry.get("equipped", default_id))
	if not unlocked.has(equipped):
		equipped = default_id
	var mods: Dictionary = {}
	if entry.get("mods") is Dictionary:
		mods = (entry.get("mods") as Dictionary).duplicate()
	return {
		"unlocked": unlocked,
		"equipped": equipped,
		"mods": mods,
	}

static func is_weapon_unlocked(hero_id: String, weapon_id: String) -> bool:
	var spec := ChroniclesCatalog.weapon_spec(hero_id, weapon_id)
	if bool(spec.get("default_unlocked", false)):
		return true
	var entry := _hero_weapon_entry(hero_id)
	return (entry.get("unlocked", []) as Array).has(weapon_id)

static func equipped_weapon_id(hero_id: String) -> String:
	return str(_hero_weapon_entry(hero_id).get("equipped", ChroniclesCatalog.DEFAULT_WEAPON_ID))

static func can_unlock_weapon(hero_id: String, weapon_id: String) -> bool:
	if not is_hero_unlocked(hero_id) or is_weapon_unlocked(hero_id, weapon_id):
		return false
	var spec := ChroniclesCatalog.weapon_spec(hero_id, weapon_id)
	if spec.is_empty() or str(spec.get("id", "")) != weapon_id:
		return false
	var cost: Dictionary = spec.get("unlock_cost", {})
	return MetaProgress.balance("credits") >= float(cost.get("credits", 0)) and MetaProgress.balance("cores") >= float(cost.get("cores", 0))

static func unlock_weapon(hero_id: String, weapon_id: String, auto_equip: bool = true) -> bool:
	if not can_unlock_weapon(hero_id, weapon_id):
		return false
	var spec := ChroniclesCatalog.weapon_spec(hero_id, weapon_id)
	var cost: Dictionary = spec.get("unlock_cost", {})
	var need_cr := float(cost.get("credits", 0))
	var need_co := float(cost.get("cores", 0))
	if not MetaProgress.spend("credits", need_cr):
		return false
	if not MetaProgress.spend("cores", need_co):
		MetaProgress.grant("credits", need_cr)
		return false
	MetaProgress.save()
	var all := load_all()
	var hw: Dictionary = all.get("hero_weapons", {})
	var entry := _hero_weapon_entry(hero_id)
	var unlocked: Array = entry.get("unlocked", [])
	if not unlocked.has(weapon_id):
		unlocked.append(weapon_id)
	entry["unlocked"] = unlocked
	if auto_equip:
		entry["equipped"] = weapon_id
	hw[hero_id] = entry
	all["hero_weapons"] = hw
	save_all(all)
	Events.meta_changed.emit()
	return true

static func equip_weapon(hero_id: String, weapon_id: String) -> bool:
	if not is_weapon_unlocked(hero_id, weapon_id):
		return false
	var all := load_all()
	var hw: Dictionary = all.get("hero_weapons", {})
	var entry := _hero_weapon_entry(hero_id)
	entry["equipped"] = weapon_id
	hw[hero_id] = entry
	all["hero_weapons"] = hw
	save_all(all)
	return true

static func weapon_mod_level(hero_id: String, mod_id: String) -> int:
	var entry := _hero_weapon_entry(hero_id)
	var mods: Dictionary = entry.get("mods", {})
	return clampi(int(mods.get(mod_id, 0)), 0, ChroniclesCatalog.WEAPON_MOD_MAX_LEVEL)

static func total_weapon_mod_levels(hero_id: String) -> int:
	var total := 0
	for m_raw in ChroniclesCatalog.WEAPON_MOD_TRACKS:
		total += weapon_mod_level(hero_id, str((m_raw as Dictionary).get("id", "")))
	return total

static func can_buy_weapon_mod(hero_id: String, mod_id: String) -> bool:
	if not is_hero_unlocked(hero_id):
		return false
	var lvl := weapon_mod_level(hero_id, mod_id)
	if lvl >= ChroniclesCatalog.WEAPON_MOD_MAX_LEVEL:
		return false
	var cost := ChroniclesCatalog.weapon_mod_cost(mod_id, lvl)
	if cost.is_empty():
		return false
	return MetaProgress.balance("credits") >= float(cost.get("credits", 0)) and MetaProgress.balance("cores") >= float(cost.get("cores", 0))

static func buy_weapon_mod(hero_id: String, mod_id: String) -> bool:
	if not can_buy_weapon_mod(hero_id, mod_id):
		return false
	var lvl := weapon_mod_level(hero_id, mod_id)
	var cost := ChroniclesCatalog.weapon_mod_cost(mod_id, lvl)
	var need_cr := float(cost.get("credits", 0))
	var need_co := float(cost.get("cores", 0))
	if not MetaProgress.spend("credits", need_cr):
		return false
	if not MetaProgress.spend("cores", need_co):
		MetaProgress.grant("credits", need_cr)
		return false
	MetaProgress.save()
	var all := load_all()
	var hw: Dictionary = all.get("hero_weapons", {})
	var entry := _hero_weapon_entry(hero_id)
	var mods: Dictionary = entry.get("mods", {})
	mods[mod_id] = lvl + 1
	entry["mods"] = mods
	hw[hero_id] = entry
	all["hero_weapons"] = hw
	save_all(all)
	Events.meta_changed.emit()
	return true

static func any_weapon_action_affordable(hero_id: String) -> bool:
	if not is_hero_unlocked(hero_id):
		return false
	for w_raw in ChroniclesCatalog.hero_weapons(hero_id):
		if can_unlock_weapon(hero_id, str((w_raw as Dictionary).get("id", ""))):
			return true
	for m_raw in ChroniclesCatalog.WEAPON_MOD_TRACKS:
		if can_buy_weapon_mod(hero_id, str((m_raw as Dictionary).get("id", ""))):
			return true
	return false

## 单一事实源：合并「当前装备武器基表 × 4 大武器改造部件 × 英雄综合战斗加成」，供大厅、加载页与 TPS 实战共用
static func equipped_weapon_profile(hero_id: String) -> Dictionary:
	var wid := equipped_weapon_id(hero_id)
	var spec := ChroniclesCatalog.weapon_spec(hero_id, wid)
	if spec.is_empty():
		spec = ChroniclesCatalog.hero(hero_id).get("weapon", {})
	var bonuses := hero_combat_bonuses(hero_id)
	var lv_barrel := weapon_mod_level(hero_id, "barrel")
	var lv_receiver := weapon_mod_level(hero_id, "receiver")
	var lv_drum := weapon_mod_level(hero_id, "drum")
	var lv_ammo := weapon_mod_level(hero_id, "ammo")
	var total_mod := lv_barrel + lv_receiver + lv_drum + lv_ammo

	var base_dmg := float(spec.get("damage", 24.0))
	var dmg_mod_mult := 1.0 + float(lv_barrel) * 0.07
	var effective_damage := base_dmg * dmg_mod_mult * float(bonuses.get("damage_mult", 1.0))

	var rof_mult := 1.0 + float(lv_receiver) * 0.05
	var base_interval := float(spec.get("fire_interval", 0.105))
	var effective_interval := base_interval / maxf(0.5, rof_mult)

	var spread_mult := maxf(0.45, 1.0 - float(lv_receiver) * 0.08)
	var base_mag := int(spec.get("mag_size", 36))
	var base_res := int(spec.get("reserve_max", 288))
	var mod_extra_mag := 0 if lv_drum <= 0 else maxi(lv_drum * 4, roundi(float(base_mag) * float(lv_drum) * 0.12))
	var hero_extra_mag := int(bonuses.get("extra_mag", 0))
	var mag_size := base_mag + mod_extra_mag + hero_extra_mag
	var reserve_max := base_res + (mod_extra_mag + hero_extra_mag) * 6

	var reload_speed_mult := float(bonuses.get("reload_speed_mult", 1.0)) * (1.0 + float(lv_drum) * 0.06)
	var effective_reload := float(spec.get("reload_time", 1.45)) / maxf(0.5, reload_speed_mult)

	var effective_range := float(spec.get("range", 95.0)) + float(lv_barrel) * 6.0
	var headshot_mult := float(spec.get("headshot_mult", 1.45)) + float(lv_ammo) * 0.10
	var armor_bonus := float(spec.get("armor_bonus", 0.0)) + float(lv_ammo) * 0.08
	var burn_dps := float(spec.get("burn_dps", 0.0))
	var burn_duration := float(spec.get("burn_duration", 0.0))
	var tracer_hot := bool(spec.get("tracer_hot", false)) or lv_ammo >= 3

	return {
		"id": str(spec.get("id", wid)),
		"name": str(spec.get("name", "老兵冲锋步枪")),
		"role": str(spec.get("role", "均衡突击")),
		"desc": str(spec.get("desc", "")),
		"sfx": str(spec.get("sfx", "ConscriptAttack")),
		"base_damage": base_dmg,
		"effective_damage": effective_damage,
		"damage_mod_mult": dmg_mod_mult,
		"fire_interval": effective_interval,
		"fire_rate_rps": 1.0 / maxf(0.02, effective_interval),
		"rof_mod_mult": rof_mult,
		"mag_size": mag_size,
		"reserve_max": reserve_max,
		"reload_time": effective_reload,
		"prone_damage_mult": float(spec.get("prone_damage_mult", 2.5)),
		"prone_rof_mult": float(spec.get("prone_rof_mult", 1.18)),
		"spread_stand": float(spec.get("spread_stand", 0.022)) * spread_mult,
		"spread_ads": float(spec.get("spread_ads", 0.008)) * spread_mult,
		"spread_prone": float(spec.get("spread_prone", 0.004)) * spread_mult,
		"range": effective_range,
		"headshot_mult": headshot_mult,
		"armor_bonus": armor_bonus,
		"burn_dps": burn_dps,
		"burn_duration": burn_duration,
		"tracer_hot": tracer_hot,
		"total_mod_level": total_mod,
		"mods": {
			"barrel": lv_barrel,
			"receiver": lv_receiver,
			"drum": lv_drum,
			"ammo": lv_ammo,
		},
	}

const AcademyRules = preload("res://scripts/rules/academy.gd")

## 列传永久自身加成（严格仅作用于该英雄本人，在英雄列传 TPS 与常规战场完全一致生效）
static func hero_self_permanent_bonus(hero_id: String) -> Dictionary:
	var fp := upgrade_level(hero_id, "firepower")
	var vit := upgrade_level(hero_id, "vitality")
	var bas := upgrade_level(hero_id, "bastion")
	var logi := upgrade_level(hero_id, "logistics")
	var attack_mult := 1.0 + float(fp) * 0.06
	var hp_mult := 1.0 + float(vit) * 0.08
	var shield_mult := 1.0 + float(bas) * 0.10
	var burst_mult := 1.0 + float(bas) * 0.10
	var flak_extra_life := float(logi) * 1.5
	var has_any := fp > 0 or vit > 0 or bas > 0 or logi > 0
	return {
		"has_any": has_any,
		"attack_mult": attack_mult,
		"hp_mult": hp_mult,
		"shield_mult": shield_mult,
		"burst_mult": burst_mult,
		"flak_extra_life": flak_extra_life,
		"firepower_lv": fp,
		"vitality_lv": vit,
		"bastion_lv": bas,
		"logistics_lv": logi,
	}

## 冻结所有可玩列传英雄的自身永久加成（供 BattleRequest 写入 combat_context，仅对各自英雄本人生效）
static func all_hero_self_permanent_bonuses() -> Dictionary:
	var out: Dictionary = {}
	for h_raw in ChroniclesCatalog.HEROES:
		var h: Dictionary = h_raw
		if not bool(h.get("playable", false)):
			continue
		var hid := str(h.get("id", ""))
		if hid.is_empty():
			continue
		var b := hero_self_permanent_bonus(hid)
		if bool(b.get("has_any", false)):
			out[hid] = b
	return out

## 按与主线常规战场（unit.gd + academy.gd + furnace_legend.gd）完全一致的公式计算该英雄单位的跨模式通用加成：
##   - 全军科技（MetaProgress.stat_bonuses） × 该单位改造（MetaProgress.unit_stat_bonus） × 英雄学院训练（严格 HERO_TRAINING_SCALE=0.25）
##   - 技能卡等级按 skills.json 真实档位比例同步，保证「单位的加成在哪里都一样」
static func main_hero_progression_bonuses(hero_id: String) -> Dictionary:
	var global_b: Dictionary = MetaProgress.stat_bonuses()
	var g_atk := maxf(1.0, float(global_b.get("attack_bonus", 1.0)))
	var g_hp := maxf(1.0, float(global_b.get("hp_bonus", 1.0)))
	var g_def := maxf(1.0, float(global_b.get("defense_bonus", 1.0)))

	var unit_b: Dictionary = MetaProgress.unit_stat_bonus(hero_id)
	var u_atk := maxf(1.0, float(unit_b.get("attack_bonus", 1.0)))
	var u_hp := maxf(1.0, float(unit_b.get("hp_bonus", 1.0)))
	var u_def := maxf(1.0, float(unit_b.get("defense_bonus", 1.0)))
	var u_skill := maxf(1.0, float(unit_b.get("skill_bonus", 1.0)))

	var training: Dictionary = MetaProgress.academy.get("hero_training", {})
	var fp_rank := AcademyRules.training_rank(training, hero_id, "firepower")
	var hp_rank := AcademyRules.training_rank(training, hero_id, "health")
	var ac_atk := 1.0 + 0.01 * AcademyRules.training_percent("firepower", fp_rank, AcademyRules.HERO_TRAINING_SCALE)
	var ac_hp := 1.0 + 0.01 * AcademyRules.training_percent("health", hp_rank, AcademyRules.HERO_TRAINING_SCALE)

	var bastion_card_rank := clampi(AcademyRules.card_rank(MetaProgress, "ap_furnace_bastion"), 0, 3) if hero_id == "E2" else 0
	var flak_card_rank := clampi(AcademyRules.card_rank(MetaProgress, "ps_furnace_flak"), 0, 3) if hero_id == "E2" else 0

	var card_shield_ratio := 1.0
	var card_burst_ratio := 1.0
	if hero_id == "E2" and bastion_card_rank > 0:
		var b_card: Dictionary = GameData.get_skill("ap_furnace_bastion")
		var s_arr: Array = b_card.get("shield_by_rank", [])
		var br_arr: Array = b_card.get("burst_by_rank", [])
		if bastion_card_rank < s_arr.size() and float(s_arr[0]) > 0.0:
			card_shield_ratio = float(s_arr[bastion_card_rank]) / float(s_arr[0])
		if bastion_card_rank < br_arr.size() and float(br_arr[0]) > 0.0:
			card_burst_ratio = float(br_arr[bastion_card_rank]) / float(br_arr[0])

	var extra_flak_from_card := 0.0
	if hero_id == "E2" and flak_card_rank > 0:
		var f_card: Dictionary = GameData.get_skill("ps_furnace_flak")
		var l_arr: Array = f_card.get("life_by_rank", [])
		if flak_card_rank < l_arr.size():
			extra_flak_from_card = maxf(0.0, float(l_arr[flak_card_rank]) - float(l_arr[0]))

	var dmg_mult := g_atk * u_atk * ac_atk
	var hp_mult := g_hp * u_hp * ac_hp
	var def_mult := g_def * u_def
	var dr := clampf(1.0 - (1.0 / maxf(1.0, def_mult)), 0.0, 0.70)
	var shield_mult := u_skill * card_shield_ratio
	var burst_mult := u_skill * card_burst_ratio
	var has_any := (
		dmg_mult > 1.001
		or hp_mult > 1.001
		or dr > 0.001
		or shield_mult > 1.001
		or burst_mult > 1.001
		or extra_flak_from_card > 0.001
	)
	return {
		"has_any": has_any,
		"damage_mult": dmg_mult,
		"hp_mult": hp_mult,
		"defense_mult": def_mult,
		"damage_reduction": dr,
		"skill_mult": shield_mult,
		"shield_mult": shield_mult,
		"burst_mult": burst_mult,
		"extra_flak_from_card": extra_flak_from_card,
		"academy_atk_mult": ac_atk,
		"academy_hp_mult": ac_hp,
		"academy_fp_rank": fp_rank,
		"academy_hp_rank": hp_rank,
		"bastion_card_rank": bastion_card_rank,
		"flak_card_rank": flak_card_rank,
	}

## 单一事实源：合并「列传自身永久加成」与「常规单位/英雄加成」，保证该英雄在列传与常规战场倍率完全一致
static func hero_combat_bonuses(hero_id: String) -> Dictionary:
	var self_b := hero_self_permanent_bonus(hero_id)
	var main_b := main_hero_progression_bonuses(hero_id)
	var fp := int(self_b.get("firepower_lv", 0))
	var vit := int(self_b.get("vitality_lv", 0))
	var bas := int(self_b.get("bastion_lv", 0))
	var logi := int(self_b.get("logistics_lv", 0))

	var total_dmg := float(self_b.get("attack_mult", 1.0)) * float(main_b.get("damage_mult", 1.0))
	var total_hp := float(self_b.get("hp_mult", 1.0)) * float(main_b.get("hp_mult", 1.0))
	var total_shield := float(self_b.get("shield_mult", 1.0)) * float(main_b.get("shield_mult", 1.0))
	var total_burst := float(self_b.get("burst_mult", 1.0)) * float(main_b.get("burst_mult", 1.0))
	var total_flak_extra := float(self_b.get("flak_extra_life", 0.0)) + float(main_b.get("extra_flak_from_card", 0.0))
	return {
		"damage_mult": total_dmg,
		"hp_mult": total_hp,
		"defense_mult": float(main_b.get("defense_mult", 1.0)),
		"damage_reduction": float(main_b.get("damage_reduction", 0.0)),
		"skill_mult": total_shield,
		"shield_mult": total_shield,
		"burst_mult": total_burst,
		"extra_mag": fp * 4,
		"extra_hp": 0.0,
		"extra_thermos": vit / 2,
		"soup_heal_ratio": 0.65 + float(vit) * 0.05,
		"extra_shield": 0.0,
		"extra_burst_damage": 0.0,
		"shield_cd_reduce": float(bas) * 1.2,
		"extra_flak_duration": total_flak_extra,
		"reload_speed_mult": 1.0 + float(logi) * 0.08,
		"chronicle_self": self_b,
		"main_hero": main_b,
	}

# ------------------------------------------------------------------ 章节通关记录与后花园入驻

static func get_chapter_record(chapter_id: String) -> Dictionary:
	var all := load_all()
	var chapters: Dictionary = all.get("chapters", {})
	var rec = chapters.get(chapter_id, {})
	return rec if rec is Dictionary else {}

static func cleared_difficulties(chapter_id: String) -> Array:
	var rec := get_chapter_record(chapter_id)
	var out: Array = []
	if rec.has("cleared_difficulties") and rec.get("cleared_difficulties") is Array:
		for raw_d in rec.get("cleared_difficulties", []):
			var did := str(ChroniclesCatalog.difficulty(str(raw_d)).get("id", ""))
			if not did.is_empty() and not out.has(did):
				out.append(did)
		return out
	# 兼容旧存档：此前仅记录整章 cleared=true，默认折算为标准难度已首通
	if bool(rec.get("cleared", false)):
		out.append(ChroniclesCatalog.DEFAULT_DIFFICULTY_ID)
	return out

static func is_difficulty_cleared(chapter_id: String, difficulty_id: String) -> bool:
	var diff_id := str(ChroniclesCatalog.difficulty(difficulty_id).get("id", ChroniclesCatalog.DEFAULT_DIFFICULTY_ID))
	return cleared_difficulties(chapter_id).has(diff_id)

## 通关指定难度时，将一并解锁并领取首通奖励的全部未领难度（包含本难度及所有未领低难度）
static func pending_first_clear_difficulties(chapter_id: String, difficulty_id: String) -> Array:
	var cleared := cleared_difficulties(chapter_id)
	var out: Array = []
	for did_raw in ChroniclesCatalog.difficulties_up_to(difficulty_id):
		var did := str(did_raw)
		if not cleared.has(did):
			out.append(did)
	return out

static func is_chapter_cleared(chapter_id: String) -> bool:
	return bool(get_chapter_record(chapter_id).get("cleared", false)) or not cleared_difficulties(chapter_id).is_empty()

static func is_hero_cleared(hero_id: String) -> bool:
	for ch in ChroniclesCatalog.hero_chapters(hero_id):
		if is_chapter_cleared(str(ch.get("id", ""))):
			return true
	return false

static func can_enter_garden(hero_id: String) -> bool:
	return is_hero_unlocked(hero_id)

static func is_hero_mastered(hero_id: String) -> bool:
	for ch in ChroniclesCatalog.hero_chapters(hero_id):
		var cid := str(ch.get("id", ""))
		var rec := get_chapter_record(cid)
		if not bool(rec.get("cleared", false)):
			continue
		var total_col := (ch.get("collectibles", []) as Array).size()
		var found_col := (rec.get("collectibles", []) as Array).size()
		if str(rec.get("best_rank", "")) == "S" or (total_col > 0 and found_col >= total_col):
			return true
	return false

## 通关后花园专属增幅档位：未通关=×1.0；通关=凯旋荣光×1.50 + 离线挂机上限+2h；S级或全收集=金鳞典藏×1.75 + 离线挂机上限+2h
static func hero_garden_clear_tier(hero_id: String) -> Dictionary:
	if is_hero_mastered(hero_id):
		return {"tier": "mastered", "label": "金鳞典藏 ×1.75 · 挂机上限 +2h", "mult": 1.75, "cap_hours": 2.0}
	if is_hero_cleared(hero_id):
		return {"tier": "cleared", "label": "凯旋荣光 ×1.50 · 挂机上限 +2h", "mult": 1.50, "cap_hours": 2.0}
	return {"tier": "unlocked", "label": "基础入驻 ×1.0（通关可升至 ×1.50~×1.75）", "mult": 1.0, "cap_hours": 0.0}

static func cleared_cap_hours_bonus() -> float:
	var extra := 0.0
	for h in ChroniclesCatalog.HEROES:
		var hid := str(h.get("id", ""))
		if is_hero_unlocked(hid) and is_hero_cleared(hid):
			extra += 2.0
	return extra

static func garden_residents() -> Array:
	var all := load_all()
	var raw: Array = all.get("garden_residents", [])
	var valid: Array = []
	for hid in raw:
		var s := str(hid)
		if can_enter_garden(s) and not valid.has(s):
			valid.append(s)
	return valid

static func is_in_garden(hero_id: String) -> bool:
	return garden_residents().has(hero_id)

static func set_in_garden(hero_id: String, placed: bool) -> bool:
	if placed and not can_enter_garden(hero_id):
		return false
	var all := load_all()
	var res: Array = garden_residents()
	var changed := false
	if placed and not res.has(hero_id):
		MetaProgress.accrue_idle()
		res.append(hero_id)
		changed = true
	elif not placed and res.has(hero_id):
		MetaProgress.accrue_idle()
		res.erase(hero_id)
		changed = true
	if changed:
		all["garden_residents"] = res
		save_all(all)
		MetaProgress.save()
		Events.meta_changed.emit()
	return true

## 单名英雄入驻后花园时的每小时军需券与战略核心产出（通关享受 ×1.50，S 级或全收集享受 ×1.75！）
static func hero_garden_hourly_bonus(hero_id: String) -> Dictionary:
	var h := ChroniclesCatalog.hero(hero_id)
	var base_cr := float(h.get("garden_base_credits_per_hour", 180.0))
	var base_co := float(h.get("garden_base_cores_per_hour", 6.0))
	var total_lv := total_upgrade_levels(hero_id)
	var logi_lv := upgrade_level(hero_id, "logistics")
	var mult := float(hero_garden_clear_tier(hero_id).get("mult", 1.0))
	return {
		"credits": (base_cr + float(total_lv) * 15.0 + float(logi_lv) * 20.0) * mult,
		"cores": (base_co + float(total_lv) * 0.5 + float(logi_lv) * 1.0) * mult,
		"mult": mult,
	}

# ------------------------------------------------------------------ 3D 后花园多场景钻石购买与全园增产

static func is_garden_scene_unlocked(scene_id: String) -> bool:
	var s := ChroniclesCatalog.garden_scene(scene_id)
	if int(s.get("price_diamonds", 0)) <= 0:
		return true
	var all := load_all()
	return (all.get("unlocked_garden_scenes", []) as Array).has(scene_id)

static func can_buy_garden_scene(scene_id: String) -> bool:
	if is_garden_scene_unlocked(scene_id):
		return false
	var cost := float(ChroniclesCatalog.garden_scene(scene_id).get("price_diamonds", 0))
	return cost > 0.0 and MetaProgress.balance("diamonds") >= cost

static func buy_garden_scene(scene_id: String) -> bool:
	if not can_buy_garden_scene(scene_id):
		return false
	var cost := float(ChroniclesCatalog.garden_scene(scene_id).get("price_diamonds", 0))
	MetaProgress.accrue_idle()
	if not MetaProgress.spend("diamonds", cost):
		return false
	MetaProgress.save()
	var all := load_all()
	var list: Array = all.get("unlocked_garden_scenes", [ChroniclesCatalog.DEFAULT_GARDEN_SCENE_ID])
	if not list.has(scene_id):
		list.append(scene_id)
	all["unlocked_garden_scenes"] = list
	all["active_garden_scene"] = scene_id
	save_all(all)
	Events.meta_changed.emit()
	return true

static func active_garden_scene() -> String:
	var all := load_all()
	var sid := str(all.get("active_garden_scene", ChroniclesCatalog.DEFAULT_GARDEN_SCENE_ID))
	return sid if is_garden_scene_unlocked(sid) else ChroniclesCatalog.DEFAULT_GARDEN_SCENE_ID

static func set_active_garden_scene(scene_id: String) -> bool:
	if not is_garden_scene_unlocked(scene_id):
		return false
	var all := load_all()
	all["active_garden_scene"] = scene_id
	save_all(all)
	return true

## 所有已解锁 3D 场景提供的全园挂机产出总倍率（1.0 + 各已购场景 bonus_pct）
static func garden_scene_bonus_mult() -> float:
	var bonus := 0.0
	for s in ChroniclesCatalog.GARDEN_SCENES:
		var sid := str(s.get("id", ""))
		if is_garden_scene_unlocked(sid):
			bonus += float(s.get("income_bonus_pct", 0.0))
	return 1.0 + bonus

## 全部已入驻后花园英雄合计的每小时军需券与战略核心加成（乘以已购 3D 场景总增幅，直接接入 MetaProgress.hourly_rate）
static func garden_hourly_bonus() -> Dictionary:
	var total_cr := 0.0
	var total_co := 0.0
	for hid in garden_residents():
		var b := hero_garden_hourly_bonus(str(hid))
		total_cr += float(b.get("credits", 0.0))
		total_co += float(b.get("cores", 0.0))
	var scene_mult := garden_scene_bonus_mult()
	return {"credits": total_cr * scene_mult, "cores": total_co * scene_mult, "scene_mult": scene_mult}

static func record_result(chapter_id: String, result: Dictionary) -> Dictionary:
	# 若通关将提升后花园产出倍率，先按旧速率结算已过时段挂机收益
	if bool(result.get("won", false)):
		MetaProgress.accrue_idle()
	var all := load_all()
	var chapters: Dictionary = all.get("chapters", {})
	var prev: Dictionary = chapters.get(chapter_id, {}) if chapters.get(chapter_id, {}) is Dictionary else {}
	var won := bool(result.get("won", false))
	var rank := str(result.get("rank", "D"))
	var prev_rank := str(prev.get("best_rank", ""))
	var best_rank := rank if int(RANK_ORDER.get(rank, 0)) > int(RANK_ORDER.get(prev_rank, 0)) else prev_rank
	var prev_time := float(prev.get("best_time", 0.0))
	var elapsed := float(result.get("elapsed", 0.0))
	var best_time := prev_time
	if won and (best_time <= 0.0 or elapsed < best_time):
		best_time = elapsed
	var found_ids: Array = []
	for cid in prev.get("collectibles", []):
		if not found_ids.has(str(cid)):
			found_ids.append(str(cid))
	for cid in result.get("collectibles", []):
		if not found_ids.has(str(cid)):
			found_ids.append(str(cid))
	var cleared_diffs: Array = cleared_difficulties(chapter_id)
	if won:
		var diff_id := str(ChroniclesCatalog.difficulty(str(result.get("difficulty_id", active_difficulty_id))).get("id", ChroniclesCatalog.DEFAULT_DIFFICULTY_ID))
		# 通关更高难度自动一并解锁所有低难度首通记录
		for unlock_raw in ChroniclesCatalog.difficulties_up_to(diff_id):
			var u_id := str(unlock_raw)
			if not cleared_diffs.has(u_id):
				cleared_diffs.append(u_id)
	var updated := {
		"cleared": bool(prev.get("cleared", false)) or won or not cleared_diffs.is_empty(),
		"cleared_difficulties": cleared_diffs,
		"best_rank": best_rank,
		"best_score": maxi(int(prev.get("best_score", 0)), int(result.get("score", 0))),
		"best_kills": maxi(int(prev.get("best_kills", 0)), int(result.get("kills", 0))),
		"best_time": best_time,
		"plays": int(prev.get("plays", 0)) + 1,
		"collectibles": found_ids,
	}
	chapters[chapter_id] = updated
	all["chapters"] = chapters
	save_all(all)
	return updated

static func mouse_sensitivity() -> float:
	var all := load_all()
	return clampf(float(all.get("mouse_sensitivity", 0.0026)), 0.0008, 0.008)

static func set_mouse_sensitivity(val: float) -> void:
	var all := load_all()
	all["mouse_sensitivity"] = clampf(val, 0.0008, 0.008)
	save_all(all)

# ------------------------------------------------------------------ 支线百科 · 列传 Boss 驾驶员宿敌档案

static func get_boss_codex(pilot_id: String) -> Dictionary:
	var all := load_all()
	var codex: Dictionary = all.get("boss_codex", {})
	var rec = codex.get(pilot_id, {})
	return rec if rec is Dictionary else {}

static func is_boss_codex_unlocked(pilot_id: String) -> bool:
	var rec := get_boss_codex(pilot_id)
	return bool(rec.get("encountered", false)) or not (rec.get("unlocked_beats", []) as Array).is_empty()

static func record_boss_codex_beat(pilot_id: String, beat_id: String, defeated: bool = false, diff_id: String = "") -> bool:
	if pilot_id.is_empty():
		return false
	var all := load_all()
	var codex: Dictionary = all.get("boss_codex", {})
	var prev: Dictionary = codex.get(pilot_id, {}) if codex.get(pilot_id, {}) is Dictionary else {}
	var beats: Array = []
	for b in prev.get("unlocked_beats", []):
		if not beats.has(str(b)):
			beats.append(str(b))
	var changed := not bool(prev.get("encountered", false))
	if not beat_id.is_empty() and not beats.has(beat_id):
		beats.append(beat_id)
		changed = true
	var was_defeated := bool(prev.get("defeated", false))
	var now_defeated := was_defeated or defeated
	if defeated and not was_defeated:
		changed = true
	var duels := int(prev.get("duels_completed", 0))
	if beat_id == "p3_overdrive" or (defeated and duels <= 0):
		duels = maxi(duels, 1)
	var first_diff := str(prev.get("first_seen_diff", ""))
	if first_diff.is_empty() and not diff_id.is_empty():
		first_diff = diff_id
	codex[pilot_id] = {
		"encountered": true,
		"duel_started": bool(prev.get("duel_started", false)) or beat_id == "p2_duel_start",
		"defeated": now_defeated,
		"unlocked_beats": beats,
		"first_seen_diff": first_diff,
		"duels_completed": duels,
	}
	all["boss_codex"] = codex
	if changed or defeated:
		save_all(all)
	return changed
