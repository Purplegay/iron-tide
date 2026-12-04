class_name Cnc4Progression
extends RefCounted
## C&C4 Tiberian Twilight 局内科技升级（T1 -> T2 -> T3，Player-Wide 全局继承）
## 与三系爬行者自由切换 / 损毁重构规则单一事实源。

const Points = preload("res://scripts/rules/cnc4_command_points.gd")
const Commander = preload("res://scripts/rules/cnc4_commander.gd")
const Mining = preload("res://scripts/rules/cnc4_mining.gd")
const STATE_KEY := "cnc4_prog"
const SWITCH_COOLDOWN := 20.0
const RESPAWN_DELAY := 15.0

const CRAWLER_BUILDINGS := ["C4GDI_CRAWLER", "C4GDI_CRAWLER_DEF", "C4GDI_CRAWLER_SUP"]
const CRAWLER_MCVS := ["C4GDI_MCV", "C4GDI_MCV_DEF", "C4GDI_MCV_SUP"]

const TIERS := {
	2: {
		"name": "二级科技 (T2)",
		"short": "T2",
		"cost": 5.0,
		"seconds": 0.0,
		"icon": "res://assets/cnc4/gdi/ui/tech_t2.png",
		"unlocks": "进攻：突击队员/冲击波/沙暴 · 防御：武装士兵/防空塔/激光炮台 · 支援：锤头鲨/火鹰/音速指挥车",
		"summary": "爬行者升起主炮台并解锁 T2 部队、防御塔与指挥官支援技能。",
	},
	3: {
		"name": "三级科技 (T3)",
		"short": "T3",
		"cost": 9.0,
		"seconds": 0.0,
		"icon": "res://assets/cnc4/gdi/ui/tech_t3.png",
		"unlocks": "进攻：猛犸/乳齿象/折射 · 防御：犀牛/巨兽/离子炮 · 支援：雷头/大天使/科迪亚克",
		"summary": "爬行者升起 T3 塔楼并解锁终极兵种、离子炮超武与 T3 支援技能。",
	},
}

static func find_crawler(battle, side: String = "ally") -> Node:
	if battle == null:
		return null
	var bldgs: Array = battle._buildings_for_side(side) if battle.has_method("_buildings_for_side") else battle.buildings
	for b in bldgs:
		if is_instance_valid(b) and not b.is_queued_for_deletion() and not b._dead and b.hp > 0.0 and b.side == side and b.building_id in CRAWLER_BUILDINGS:
			return b
	for u in battle.units:
		if is_instance_valid(u) and not u.is_queued_for_deletion() and not u._dead and u.hp > 0.0 and u.side == side and u.unit_id in CRAWLER_MCVS:
			return u
	return null

static func world_of(actor):
	if not is_instance_valid(actor):
		return null
	if actor is Building:
		return actor.battle
	if actor is Unit:
		return actor._battle_world()
	return null

static func _root(battle) -> Dictionary:
	if battle == null:
		return {}
	if not battle.allied_state.has(STATE_KEY) or not (battle.allied_state[STATE_KEY] is Dictionary):
		battle.allied_state[STATE_KEY] = {
			"tiers": {},
			"research": {},
			"switch_cd": {},
			"respawn": {},
		}
	return battle.allied_state[STATE_KEY]

static func tech_tier(battle, side: String = "ally") -> int:
	if battle == null:
		return 1
	var r := _root(battle)
	var tiers: Dictionary = r.get("tiers", {})
	return clampi(int(tiers.get(side, 1)), 1, 3)

static func set_tech_tier(battle, side: String, tier: int, animate := false) -> void:
	if battle == null:
		return
	var r := _root(battle)
	var tiers: Dictionary = r.get_or_add("tiers", {})
	var prev := clampi(int(tiers.get(side, 1)), 1, 3)
	var next := clampi(tier, 1, 3)
	tiers[side] = next
	if next > prev:
		_on_tier_reached(battle, side, prev, next, animate)
	else:
		sync_side_actors(battle, side, false)

static func research_state(battle, side: String = "ally") -> Dictionary:
	if battle == null:
		return {"target": 0, "elapsed": 0.0, "total": 1.0, "paid": 0.0, "price": 0.0, "paused": false}
	var r := _root(battle)
	var map: Dictionary = r.get("research", {})
	if map.has(side) and map[side] is Dictionary:
		return map[side]
	return {"target": 0, "elapsed": 0.0, "total": 1.0, "paid": 0.0, "price": 0.0, "paused": false}

static func _store_research(battle, side: String, st: Dictionary) -> void:
	var r := _root(battle)
	var map: Dictionary = r.get_or_add("research", {})
	map[side] = st

static func start_research_reason(battle, side: String = "ally") -> String:
	if battle == null:
		return "战场未就绪"
	var cur := tech_tier(battle, side)
	if cur >= 3:
		return "已达最高三级科技 (T3)"
	var st := research_state(battle, side)
	if int(st.get("target", 0)) > 0:
		return "正在研发中"
	if not battle.has_gdi_crawler(side):
		return "需要己方爬行者存活"
	return Commander.upgrade_reason(battle, side, "Upgrade_Tech_Up_Rank%d" % cur)

static func start_research(battle, side: String = "ally") -> bool:
	if not start_research_reason(battle,side).is_empty(): return false
	return Commander.research(battle,side,"Upgrade_Tech_Up_Rank%d" % tech_tier(battle,side))

static func resume_research(battle, side: String = "ally") -> void:
	var st := research_state(battle, side)
	if int(st.get("target", 0)) <= 0:
		return
	st["paused"] = false
	_store_research(battle, side, st)

static func right_click_research(battle, side: String = "ally") -> void:
	var st := research_state(battle, side)
	if int(st.get("target", 0)) <= 0:
		return
	if not bool(st.get("paused", false)):
		st["paused"] = true
		_store_research(battle, side, st)
		if side == "ally":
			Events.emit_message("科技升级已暂停（再次右键取消并全额退费）", Color(0.95, 0.85, 0.45))
		return
	var refund := float(st.get("paid", 0.0))
	if refund > 0.0:
		battle.credit_income(side, refund)
	_store_research(battle, side, {"target": 0, "elapsed": 0.0, "total": 1.0, "paid": 0.0, "price": 0.0, "paused": false})
	if side == "ally":
		Events.emit_message("已取消科技升级，退回资金 $%d" % int(round(refund)), Color(0.95, 0.78, 0.45))

static func switch_cooldown_left(battle, side: String = "ally") -> float:
	if battle == null:
		return 0.0
	var r := _root(battle)
	var cds: Dictionary = r.get("switch_cd", {})
	return maxf(0.0, float(cds.get(side, 0.0)))

static func set_switch_cooldown(battle, side: String, sec: float) -> void:
	if battle == null:
		return
	var r := _root(battle)
	var cds: Dictionary = r.get_or_add("switch_cd", {})
	cds[side] = maxf(0.0, sec)

static func respawn_left(battle, side: String = "ally") -> float:
	if battle == null:
		return 0.0
	var r := _root(battle)
	var rsp: Dictionary = r.get("respawn", {})
	return maxf(0.0, float(rsp.get(side, 0.0)))

static func start_respawn(battle, side: String, sec: float = RESPAWN_DELAY) -> void:
	if battle == null:
		return
	var r := _root(battle)
	var rsp: Dictionary = r.get_or_add("respawn", {})
	rsp[side] = maxf(0.5, sec)

static func clear_respawn(battle, side: String) -> void:
	if battle == null:
		return
	var r := _root(battle)
	var rsp: Dictionary = r.get("respawn", {})
	rsp.erase(side)

static func switch_reason(battle, actor) -> String:
	if battle == null or not is_instance_valid(actor):
		return "目标无效"
	var side := str(actor.side)
	if side != "ally":
		return "仅可切换己方爬行者"
	var cd := switch_cooldown_left(battle, side)
	if cd > 0.05:
		return "轨道换装冷却中（剩余 %ds）" % int(ceil(cd))
	if actor is Building:
		var b: Building = actor
		if not (b.building_id in CRAWLER_BUILDINGS):
			return "仅支持 GDI 爬行者"
		if b.is_cnc4_unpacking() or b.under_construction or b._dead:
			return "爬行者正在空降或展开中"
	elif actor is Unit:
		var u: Unit = actor
		if not (u.unit_id in CRAWLER_MCVS):
			return "仅支持 GDI 爬行者"
		if u._dead or float(u.special.get("cnc4_deploying_left", 0.0)) > 0.0:
			return "爬行者正在变形部署中"
	else:
		return "目标无效"
	return ""

static func tick(battle, delta: float) -> void:
	if battle == null or battle.ended or battle.paused:
		return
	var ndt := BattleClock.native_delta(delta)
	if ndt <= 0.0:
		return
	var r := _root(battle)
	Commander.tick_jobs(battle,ndt)
	if r.has("charges"): Cnc4GdiAbilities.Native.tick_charges(battle,r,ndt)
	preload("res://scripts/rules/cnc4_supplies.gd").tick(battle,r,ndt)
	# 1. Tick switch cooldowns
	var cds: Dictionary = r.get("switch_cd", {})
	for side in cds.keys():
		var left := maxf(0.0, float(cds[side]) - ndt)
		if left <= 0.0:
			cds.erase(side)
		else:
			cds[side] = left
	# 2. Tick active tech research per side
	var rmap: Dictionary = r.get("research", {})
	for side in rmap.keys():
		var st: Dictionary = rmap[side]
		var target := int(st.get("target", 0))
		if target <= 0 or bool(st.get("paused", false)):
			continue
		if not battle.has_gdi_crawler(side):
			continue
		var total := maxf(0.1, float(st.get("total", 12.0)))
		var price := maxf(0.0, float(st.get("price", 0.0)))
		var elapsed := float(st.get("elapsed", 0.0))
		var paid := float(st.get("paid", 0.0))
		var step := minf(ndt, maxf(0.0, total - elapsed))
		var need := minf(price / total * step, maxf(0.0, price - paid))
		var pay := minf(need, maxf(0.0, battle.funds_for(side)))
		if side == "ally" and GM.infinite_funds:
			pay = need
		if pay > 0.0 and not battle.spend_side(side, pay):
			pay = 0.0
		paid += pay
		if need > 0.0:
			step *= pay / need
		elapsed += step
		st["elapsed"] = elapsed
		st["paid"] = paid
		if elapsed >= total - 0.0001 and paid >= price - 0.01:
			rmap[side] = {"target": 0, "elapsed": 0.0, "total": 1.0, "paid": 0.0, "price": 0.0, "paused": false}
			set_tech_tier(battle, side, target, true)
		else:
			rmap[side] = st
	# 3. Tick destroyed-crawler respawn countdown (ally)
	var rsp: Dictionary = r.get("respawn", {})
	for side in rsp.keys():
		if battle.has_gdi_crawler(side):
			rsp.erase(side)
			continue
		var left := maxf(0.0, float(rsp[side]) - ndt)
		if left <= 0.0:
			rsp.erase(side)
			if side == "ally":
				battle._on_cnc4_respawn_ready()
		else:
			rsp[side] = left
	# 4. Tick GDI Commander Player Powers, Ion Cannon, EMP mines, Backup Husks & Spartan Turrets
	Cnc4PlayerPowers.tick(battle, ndt)

static func _on_tier_reached(battle, side: String, _prev: int, next: int, animate: bool) -> void:
	sync_side_actors(battle, side, animate)
	if side == "ally":
		var rule: Dictionary = TIERS.get(next, {})
		Ra2Sfx.play("CNC4_TECH_UPGRADE", Vector2.INF, 300)
		Events.emit_message("GDI 科技升级完成：%s！%s" % [str(rule.get("name", "T%d" % next)), str(rule.get("summary", ""))], Color(0.45, 0.96, 1.0))
		Events.production_queue_changed.emit()

static func sync_side_actors(battle, side: String, animate := false) -> void:
	if battle == null:
		return
	var tier := tech_tier(battle, side)
	for b in battle.buildings:
		if is_instance_valid(b) and not b._dead and b.side == side and b.data.has("cnc4_model"):
			apply_to_building(b, tier, animate)
	for u in battle.units:
		if is_instance_valid(u) and not u._dead and u.side == side and u.data.has("cnc4_model"):
			apply_to_unit(u, tier)

static func sync_all_visuals(battle) -> void:
	if battle == null:
		return
	for b in battle.buildings:
		if is_instance_valid(b) and not b._dead and b.data.has("cnc4_model"):
			apply_to_building(b, tech_tier(battle, b.side), false)
	for u in battle.units:
		if is_instance_valid(u) and not u._dead and u.data.has("cnc4_model"):
			apply_to_unit(u, tech_tier(battle, u.side))

static func crawler_weapon_unlocked(actor, tier: int = -1) -> bool:
	if actor == null or not is_instance_valid(actor):
		return false
	var id := str(actor.building_id if actor is Building else actor.unit_id)
	if id == "C4GDI_MCV_DEF":
		# EA GDICrawlerAVehicle.xml: POTENTIAL_WEAPON only (vehicle mesh has no gun barrels; fires only when deployed).
		return false
	if not (id in CRAWLER_BUILDINGS or id in CRAWLER_MCVS):
		return true
	var t := tier if tier >= 1 else tech_tier(world_of(actor), str(actor.side))
	# EA GDICrawlerA/B/C XML: ObjectStatus="WEAPON_UPGRADED_01" requires Upgrade_Tech_Up_Rank1 (Tech Tier 2+).
	return t >= 2

static func start_reinforcement(b) -> bool:
	if not AlliedAbilities.alive(b) or b.building_id not in Cnc4DefenseSystems.UPGRADEABLE_STRUCTURES: return false
	if b.under_construction or b.is_cnc4_unpacking() or b.battle.paused or b.battle.ended: return false
	if b.special.has("cnc4_reinforce_left") or Cnc4GdiAbilities.is_structure_upgraded(b): return false
	if tech_tier(b.battle,b.side)<2: return false
	b.special["cnc4_reinforce_left"] = 10.0
	b.battle._emit_selection()
	return true

static func tick_reinforcement(b, seconds: float) -> void:
	var left := float(b.special.cnc4_reinforce_left)-seconds
	if left>0.0:
		b.special.cnc4_reinforce_left = left
		return
	b.special.erase("cnc4_reinforce_left")
	b.special["cnc4_reinforced"] = true
	apply_to_building(b)
	if b.battle.selected_building == b: b.battle._emit_selection()

static func apply_to_building(b, tier: int = -1, animate := false) -> void:
	if b == null or not is_instance_valid(b) or not b.data.has("cnc4_model"):
		return
	if tier < 1:
		tier = tech_tier(b.battle, b.side)
	var applied := int(b.special.get("cnc4_applied_tier", 1))
	var base_b: Dictionary = GameData.get_building(b.building_id)
	var base_hp := float(base_b.get("hp", b.data.get("hp", b.max_hp)))
	if not b.special.has("cnc4_hp_mult"):
		b.special["cnc4_hp_mult"] = maxf(0.1, float(b.max_hp) / maxf(1.0, base_hp))
	var hp_mult := float(b.special["cnc4_hp_mult"])
	var is_crawler: bool = b.building_id in CRAWLER_BUILDINGS
	var is_sup: bool = b.building_id == "C4GDI_CRAWLER_SUP"
	var is_def: bool = b.building_id == "C4GDI_CRAWLER_DEF"
	var hp_bonus := 0.0
	if is_crawler:
		if tier >= 2: hp_bonus += 250.0 if is_sup else 350.0
		if tier >= 3: hp_bonus += 350.0 if is_sup else 450.0
		# Passive Tiberium supply boost
		b._crawler_income = [0.0,60.0,80.0,100.0][tier]
		# Repair aura boost
		var base_heal := float(b.data.get("crawler_heal_rate", 0.0))
		if base_heal <= 0.0 and b.data.has("repair_aura"):
			base_heal = float((b.data.repair_aura as Dictionary).get("hps", 0.0))
		if base_heal > 0.0:
			var heal_add := (8.0 if tier == 2 else (18.0 if tier >= 3 else 0.0))
			if is_sup: heal_add = 10.0 if tier == 2 else (22.0 if tier >= 3 else 0.0)
			b._crawler_heal_rate = base_heal + heal_add
			if is_def and Commander.has_upgrade(b.battle,b.side,"Upgrade_GDIDefenseEnhancedRepair"):
				var repair: Dictionary = Commander.rules().units[b.building_id].modifiers.Upgrade_GDIDefenseEnhancedRepair
				b._crawler_heal_radius = float(base_b.get("crawler_heal_radius",0.0))*float(repair.AUTO_HEAL_RADIUS)
				b._crawler_heal_rate *= float(repair.AUTO_HEAL)
		# Defense Crawler shield upgrade (600 -> 1000 -> 1400)
		if is_def:
			var sh_max := 600.0 if tier == 1 else (1000.0 if tier == 2 else 1400.0)
			var sh_regen := 35.0 if tier == 1 else (48.0 if tier == 2 else 65.0)
			if Commander.has_upgrade(b.battle,b.side,"Upgrade_GDIDefenseAdvancedShields"): sh_max += 1000.0
			var old_sh_max := float(b.data.get("cnc4_shield_max", 600.0))
			if is_same(b.data,base_b): b.data = b.data.duplicate()
			b.data["cnc4_shield_max"] = sh_max
			b.data["cnc4_shield_regen"] = sh_regen
			if sh_max > old_sh_max:
				var st_ab: Dictionary = b.special.get_or_add("cnc4_ab", {})
				if st_ab.has("shield_hp"):
					st_ab["shield_hp"] = minf(sh_max, float(st_ab["shield_hp"]) + (sh_max - old_sh_max))
		# EA XML: Crawlers are unarmed at T1 (turret meshes TECH2/TECH3 hidden & stowed);
		# upgrading to T2 opens roof hatches, raises the turret (UT1-UT2) and unlocks self-defense weapons.
		if b.building_id == "C4GDI_CRAWLER" and not b.data.has("cnc4_machine_gun"):
			b.data = b.data.duplicate()
			for slot in ["cnc4_secondary_weapon","cnc4_machine_gun"]: b.data[slot] = base_b[slot]
		var base_w: Dictionary = base_b.get("weapon", {})
		if not crawler_weapon_unlocked(b, tier) or base_w.is_empty():
			b.weapon = {}
			b.attack_range = 0.0
			b.attack_target = null
		else:
			var w_copy: Dictionary = base_w.duplicate(true)
			var base_dmg := float(base_w.get("damage", 50.0))
			var base_rng := float(base_w.get("range", 380.0))
			var dmg_mul := 1.20 if tier == 2 else 1.44
			w_copy["damage"] = base_dmg * dmg_mul
			w_copy["range"] = base_rng + (35.0 if tier >= 2 else 0.0) + (25.0 if tier >= 3 else 0.0)
			if b.building_id == "C4GDI_CRAWLER": w_copy["crawler_aux"] = tier >= 3
			# EA GDICrawlerAStructureWeaponUpgraded: T3 unlocks 2nd rear dual-cannon turret -> ClipSize 2 -> 4
			if tier >= 3 and is_def and w_copy.has("cnc4_clip") and w_copy["cnc4_clip"] is Dictionary:
				var old_clip := int((b.weapon.get("cnc4_clip", {}) as Dictionary).get("size", 2))
				(w_copy["cnc4_clip"] as Dictionary)["size"] = 4
				if old_clip < 4:
					var st_c: Dictionary = b.special.get_or_add("cnc4_ab", {})
					if st_c.has("clip_ammo"):
						st_c["clip_ammo"] = mini(4, int(st_c["clip_ammo"]) + (4 - old_clip))
			b.weapon = w_copy
			b.attack_range = float(w_copy["range"])
			b.cooldown = maxf(0.05, float(w_copy.get("cooldown", 0.25)))
	else:
		if b.building_id in Cnc4DefenseSystems.UPGRADEABLE_STRUCTURES and Cnc4GdiAbilities.is_structure_upgraded(b):
			if base_b.has("weapon") and base_b.weapon is Dictionary and not base_b.weapon.is_empty():
				b.weapon = base_b.weapon.duplicate(true)
			match b.building_id:
				"C4GDI_GUARDIAN":
					hp_bonus = 150.0
					b.weapon["name"] = "GDIStructureCWeapon_Upgraded"
					b.weapon["damage"] = 50.0
					b.weapon["slow_radius"] = 50.0
				"C4GDI_MISSILE":
					hp_bonus = 100.0
					var upgrade: Dictionary = Commander.rules().units[b.building_id].modifiers.UpgradeGDIStructureD
					b.attack_range = float(base_b.weapon.range)*float(upgrade.RANGE)
					b.weapon.range = b.attack_range
					b.sight = float(base_b.sight)*float(upgrade.SHROUD_CLEARING)
				"C4GDI_BUNKER":
					hp_bonus = 250.0
					if not b.weapon.is_empty():
						b.weapon["damage"] = float(base_b.weapon.get("damage", 26.0)) * 1.25
					if is_same(b.data, base_b): b.data = b.data.duplicate()
					b.data["garrison_capacity"] = int(base_b.get("garrison_capacity", 5)) + 2
				"C4GDI_TUNNEL":
					hp_bonus = 250.0
					if is_same(b.data, base_b): b.data = b.data.duplicate()
					b.data["cnc4_shield_max"] = float(base_b.get("cnc4_shield_max", 0.0)) + 350.0
				"C4GDI_FALCON":
					hp_bonus = 200.0
					if not b.weapon.is_empty():
						b.weapon["damage"] = float(base_b.weapon.get("damage", 58.0)) * 1.22
						b.attack_range = float(base_b.weapon.get("range", 440.0)) + 50.0
						b.weapon["range"] = b.attack_range
				"C4GDI_FOCUS":
					hp_bonus = 200.0
					if not b.weapon.is_empty():
						var emp_on := Cnc4DefenseSystems.is_focus_emp(b)
						b.weapon["damage"] = float(base_b.weapon.get("damage", 95.0)) * 1.25 * (0.70 if emp_on else 1.0)
						b.attack_range = float(base_b.weapon.get("range", 440.0)) + 45.0
						b.weapon["range"] = b.attack_range
						b.weapon["cnc4_emp_beam"] = emp_on
	if b.building_id == "C4GDI_CRAWLER":
		for tech in ["Upgrade_GDI_Offense_CrawlerTech2","Upgrade_GDI_Offense_CrawlerTech3"]:
			if Commander.has_upgrade(b.battle,b.side,tech): hp_bonus += 200.0
	var target_max_hp: float = (base_hp + hp_bonus) * hp_mult
	if target_max_hp > float(b.max_hp) + 0.1:
		var delta_hp: float = target_max_hp - float(b.max_hp)
		b.max_hp = target_max_hp
		b.hp = minf(float(b.max_hp), float(b.hp) + delta_hp)
	if b.building_id in ["C4GDI_CRYSTAL_SHIELD","C4GDI_TUNNEL"] and Commander.has_upgrade(b.battle,b.side,"Upgrade_GDIDefenseAdvancedShields"):
		var capacity := float(base_b.get("cnc4_shield_max",0.0)) + 750.0
		var previous := float(b.data.get("cnc4_shield_max",0.0))
		if previous < capacity:
			b.data = b.data.duplicate()
			b.data["cnc4_shield_max"] = capacity
			var shield: Dictionary = b.special.get_or_add("cnc4_ab",{})
			if shield.has("shield_hp"): shield.shield_hp = minf(capacity,float(shield.shield_hp)+capacity-previous)
	b.special["cnc4_applied_tier"] = tier
	if b._cnc4_model != null:
		var visual_tier := tier if is_crawler else (2 if Cnc4GdiAbilities.is_structure_upgraded(b) else 1)
		b._cnc4_model.set_tech_tier(visual_tier, animate and tier > applied)
	if animate and tier > applied:
		Cnc4GdiFx.spawn_heal_pulse(b.global_position, maxf(95.0, b.radius * 1.8), tier >= 3)

static func apply_to_unit(u, tier: int = -1) -> void:
	if u == null or not is_instance_valid(u) or not u.data.has("cnc4_model"):
		return
	var u_world = world_of(u)
	if tier < 1:
		tier = tech_tier(u_world, u.side)
	var applied := int(u.special.get("cnc4_applied_tier", 1))
	var base_data := GameData.get_unit(u.unit_id)
	var base_hp := float(base_data.get("hp", u.max_hp))
	if not u.special.has("cnc4_hp_mult"):
		u.special["cnc4_hp_mult"] = maxf(0.1, float(u.max_hp) / maxf(1.0, base_hp))
	var hp_mult := float(u.special["cnc4_hp_mult"])
	var is_mcv: bool = u.unit_id in CRAWLER_MCVS
	var hp_bonus := 0.0
	if u.unit_id == "C4GDI_MCV":
		for tech in ["Upgrade_GDI_Offense_CrawlerTech2","Upgrade_GDI_Offense_CrawlerTech3"]:
			if Commander.has_upgrade(u_world,u.side,tech): hp_bonus += 200.0
	if is_mcv:
		var is_sup: bool = u.unit_id == "C4GDI_MCV_SUP"
		if tier >= 2: hp_bonus += 250.0 if is_sup else 350.0
		if tier >= 3: hp_bonus += 350.0 if is_sup else 450.0
		if u.unit_id == "C4GDI_MCV_DEF":
			var sh_max := 600.0 if tier == 1 else (1000.0 if tier == 2 else 1400.0)
			var sh_regen := 25.0 if tier == 1 else (38.0 if tier == 2 else 52.0)
			if Commander.has_upgrade(u_world,u.side,"Upgrade_GDIDefenseAdvancedShields"): sh_max += 1000.0
			var old_sh_max := float(u.data.get("cnc4_shield_max", 600.0))
			if is_same(u.data,base_data): u.data = u.data.duplicate()
			u.data["cnc4_shield_max"] = sh_max
			u.data["cnc4_shield_regen"] = sh_regen
			if sh_max > old_sh_max:
				var st_ab: Dictionary = u.special.get_or_add("cnc4_ab", {})
				if st_ab.has("shield_hp"):
					st_ab["shield_hp"] = minf(sh_max, float(st_ab["shield_hp"]) + (sh_max - old_sh_max))
		if is_sup:
			var base_spd := float(base_data.get("speed", 80.0))
			u.base_speed = base_spd * (1.0 if tier == 1 else (1.15 if tier == 2 else 1.30))
			u.move_speed = u.base_speed
		if u.unit_id == "C4GDI_MCV":
			if is_same(u.data,base_data): u.data = u.data.duplicate()
			u._has_anti_air_weapon = tier >= 3
			u._simple_loadout = false
			for slot in ["cnc4_secondary_weapon","cnc4_machine_gun"]: u.data[slot] = base_data[slot]
			for slot in ["anti_air_weapon","elite_anti_air_weapon"]:
				if tier >= 3: u.data[slot] = base_data.cnc4_secondary_weapon
				else: u.data.erase(slot)
		var base_w: Dictionary = base_data.get("weapon", {})
		if not crawler_weapon_unlocked(u, tier) or base_w.is_empty():
			u.weapon = {}
			u.attack_range = 0.0
			u.can_hit_air = false
			u.attack_target = null
		else:
			var w_copy: Dictionary = base_w.duplicate(true)
			var base_dmg := float(base_w.get("damage", 50.0))
			w_copy["damage"] = base_dmg * (1.20 if tier == 2 else 1.44)
			if u.unit_id == "C4GDI_MCV": w_copy["crawler_aux"] = tier >= 3
			u.weapon = w_copy
			u.attack_range = float(w_copy.get("range", 360.0))
			u.cooldown = maxf(0.05, float(w_copy.get("cooldown", 0.25)))
			u.can_hit_air = CombatMath.can_hit_air(w_copy)
	var target_max_hp: float = (base_hp + hp_bonus) * hp_mult
	if u.unit_id=="C4GDI_TROOPER" and Commander.has_upgrade(u_world,u.side,"Upgrade_GDIDefenseInfantryMedkit"):
		u.special["cnc4_medkit"] = true
		target_max_hp += 75.0
	if target_max_hp > float(u.max_hp) + 0.1:
		var delta_hp: float = target_max_hp - float(u.max_hp)
		u.max_hp = target_max_hp
		u.hp = minf(float(u.max_hp), float(u.hp) + delta_hp)
	Commander.update_unit_modifiers(u,u_world)
	u.special["cnc4_applied_tier"] = tier
	if u._ra3_model != null and u._ra3_model.has_method("sync_cnc4_tech_tier"):
		u._ra3_model.sync_cnc4_tech_tier(unit_visual_tier(u))
	if tier > applied and u_world != null:
		Cnc4GdiFx.spawn_heal_pulse(u.global_position, maxf(48.0, u.radius * 2.0), tier >= 3)

static func unit_damage_mult(u) -> float:
	return float(u.special.get("cnc4_modifiers",{}).get("DAMAGE_MULT",1.0)) if is_instance_valid(u) else 1.0

static func reload_speed_mult(actor) -> float:
	return 1.0/maxf(0.01,float(actor.special.get("cnc4_modifiers",{}).get("CLIP_RELOAD_TIME",1.0))) if is_instance_valid(actor) else 1.0

static func ability_cd_mult(_u) -> float:
	return 1.0

static func titan_dual_laser_unlocked(u) -> bool:
	return is_instance_valid(u) and u.unit_id == "C4GDI_TITAN" and (bool(u.special.get("cnc4_crate_upgrade",false)) or (Cnc4GdiAbilities.Native.legacy() and Cnc4GdiAbilities.is_active(u,"allied_cnc4_twin_laser")))

static func unit_visual_tier(u) -> int:
	if u == null or not is_instance_valid(u):
		return 1
	var t := tech_tier(world_of(u), u.side)
	if u.unit_id == "C4GDI_TITAN":
		return 2 if titan_dual_laser_unlocked(u) else 1
	return t

static func class_label(cls: String) -> String:
	match cls:
		"defense": return "防御系"
		"support": return "支援系"
		_: return "进攻系"

static func crawler_class_of(actor) -> String:
	if actor == null:
		return "offense"
	var id := str(actor.building_id if actor is Building else actor.unit_id)
	if id in ["C4GDI_CRAWLER_DEF", "C4GDI_MCV_DEF"]:
		return "defense"
	if id in ["C4GDI_CRAWLER_SUP", "C4GDI_MCV_SUP"]:
		return "support"
	return "offense"
