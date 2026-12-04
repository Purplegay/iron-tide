class_name Cnc4GdiAbilities
extends RefCounted
## EA C&C4 Tiberian Twilight native unit active/passive abilities & weapon passives:
## - C4GDI_TROOPER: Q 战术冲刺 (Sprint: +50% speed, +50% dodge/armor, 10s, CD 24s)
##                  E 喷气跃迁 (Jump Jets: 300px arc leap over obstacles/cliffs, JMP1/2/3 anims, CD 18s)
##                  Passive 战地急救包 (Medkits: out-of-combat +12 HP/s self-heal)
## - C4GDI_HUNTER:  Q 超载穿甲 (Overcharge AP: +30% atk/rof + Veteran purple-blue 3D FXGDICANNON, 8s, CD 22s)
## - C4GDI_TITAN:   Q 双联过载激光 (Twin Overcharge Laser: unlocks FXWEAPON02 twin beam + +20% atk, 8s, CD 25s)
##                  Passive 穿透致残激光 (EA LineDamageNugget line pierce + 2.0s 25% slow)
## - C4GDI_ORCA:    Q 紧急装填 (Rapid Reload: resets cooldown + 5s rapid salvo & +25% kiting speed, CD 18s)
## - C4GDI_GUARDIAN: Passive 震荡减速重炮 (EA AttributeModifier_GDIStructureCSlowdown: 5.0s 50% slow)

const Native = preload("res://scripts/rules/cnc4_native_commands.gd")
const PRIMARY := {
	"C4GDI_TROOPER": "allied_cnc4_sprint",
	"C4GDI_HUNTER": "allied_cnc4_overcharge",
	"C4GDI_TITAN": "allied_cnc4_twin_laser",
	"C4GDI_ORCA": "allied_cnc4_reload",
	"C4GDI_BULLDOG": "allied_cnc4_reload",
	"C4GDI_TALON": "allied_cnc4_reload",
	"C4GDI_STRIKER": "allied_cnc4_overcharge",
	"C4GDI_WOLF": "allied_cnc4_overcharge",
	"C4GDI_COMMANDO": "allied_cnc4_c4_blast",
	"C4GDI_SHOCKWAVE": "allied_cnc4_overcharge",
	"C4GDI_SANDSTORM": "allied_cnc4_reload",
	"C4GDI_MAMMOTH": "allied_cnc4_taunt_shield",
	"C4GDI_MASTODON": "allied_cnc4_depth_charge",
	"C4GDI_REFRACTOR": "allied_cnc4_refract_shield",
	"C4GDI_DOZER": "allied_cnc4_lay_mines",
	"C4GDI_LANCER": "allied_cnc4_lancer_deploy",
	"C4GDI_ENFORCER": "allied_cnc4_sprint",
	"C4GDI_DEFENDER": "allied_cnc4_sprint",
	"C4GDI_RAIDER": "allied_cnc4_sprint",
	"C4GDI_CAPTAIN": "allied_cnc4_sprint",
	"C4GDI_RHINO": "allied_cnc4_rhino_deploy",
	"C4GDI_JUGGERNAUT": "allied_cnc4_jugg_mines",
	"C4GDI_HURRICANE": "allied_cnc4_reload",
	"C4GDI_SPANNER": "allied_cnc4_purge_debuff",
	"C4GDI_PALADIN": "allied_cnc4_overcharge",
	"C4GDI_HAMMERHEAD": "allied_cnc4_overcharge",
	"C4GDI_FIREHAWK": "allied_cnc4_firehawk_rtb",
	"C4GDI_CONDUCTOR": "allied_cnc4_stasis_field",
	"C4GDI_THUNDERHEAD": "allied_cnc4_thunder_mode",
	"C4GDI_ARCHANGEL": "allied_cnc4_mass_repair",
	"C4GDI_KODIAK": "allied_cnc4_armor_up",
}
const SPECIAL := {
	"C4GDI_TROOPER": "allied_cnc4_jump",
	"C4GDI_TALON": "allied_cnc4_jump",
	"C4GDI_STRIKER": "allied_cnc4_jump",
	"C4GDI_COMMANDO": "allied_cnc4_jump",
	"C4GDI_SHOCKWAVE": "allied_cnc4_jump",
	"C4GDI_SANDSTORM": "allied_cnc4_jump",
	"C4GDI_DOZER": "allied_cnc4_dozer_build",
	"C4GDI_ENFORCER": "allied_cnc4_manual",
	"C4GDI_DEFENDER": "allied_cnc4_jump",
	"C4GDI_RAIDER": "allied_cnc4_c4_blast",
	"C4GDI_CAPTAIN": "allied_cnc4_jump",
	"C4GDI_PALADIN": "allied_cnc4_paladin_pd",
	"C4GDI_ARCHANGEL": "allied_cnc4_arch_buff",
}

const SPECS := {
	"allied_cnc4_sprint": {
		"name": "战术冲刺",
		"desc": "EA 原版 GDI 步兵冲刺：持续 10 秒移速提升 50%、闪避率提升 50%（大量触发敌方攻击 MISS，冷却 24 秒）。",
		"cooldown": 24.0,
		"duration": 10.0,
		"targeted": false,
		"glyph": "move",
	},
	"allied_cnc4_jump": {
		"name": "喷气跃迁",
		"desc": "EA 原版突击喷气推进：指定 300px 内空地沿高抛弧线跃过悬崖、围墙或水面（EA 原版冷却 5 秒）。",
		"cooldown": 5.0,
		"duration": 1.15,
		"targeted": true,
		"range": 300.0,
		"glyph": "deploy",
	},
	"allied_cnc4_overcharge": {
		"name": "超载聚焦",
		"desc": "武器系统过载：持续 8 秒伤害与射速各提升 30%，并激活强化蓝紫能量弹道（冷却 22 秒）。",
		"cooldown": 22.0,
		"duration": 8.0,
		"targeted": false,
		"glyph": "attack",
	},
	"allied_cnc4_twin_laser": {
		"name": "双联过载激光",
		"desc": "激活泰坦 Mk.II 副炮：持续 8 秒切换双联穿透激光齐射、激光伤害 +20% 并强化破闪避（-50%）与减速（冷却 25 秒）。",
		"cooldown": 25.0,
		"duration": 8.0,
		"targeted": false,
		"glyph": "attack",
	},
	"allied_cnc4_reload": {
		"name": "紧急装填",
		"desc": "EA 原版急速装弹：立即补满主武器弹匣并重置冷却，获得 5 秒射速强化与 25% 高速机动（冷却 18 秒）。",
		"cooldown": 18.0,
		"duration": 5.0,
		"targeted": false,
		"glyph": "attack",
	},
	"allied_cnc4_c4_blast": {
		"name": "C4 震荡炸药",
		"desc": "EA 原版突击队员高爆 C4：瞬间引爆周围 130px 范围，对敌方单位与建筑造成 280 点爆破重创（冷却 18 秒）。",
		"cooldown": 18.0,
		"duration": 1.0,
		"targeted": false,
		"glyph": "attack",
	},
	"allied_cnc4_taunt_shield": {
		"name": "激光嘲讽护盾",
		"desc": "EA 原版猛犸坦克嘲讽力场：持续 8 秒获得 45% 减伤并强迫 280px 内敌军转火攻击猛犸（冷却 24 秒）。",
		"cooldown": 24.0,
		"duration": 8.0,
		"targeted": false,
		"glyph": "deploy",
	},
	"allied_cnc4_depth_charge": {
		"name": "深水震荡炸弹",
		"desc": "EA 原版乳齿象抛射震荡弹：以自身为中心轰击 180px 范围敌军与建筑造成 300 爆破伤害并减速 40% 持续 3 秒（冷却 20 秒）。",
		"cooldown": 20.0,
		"duration": 3.0,
		"targeted": false,
		"glyph": "attack",
	},
	"allied_cnc4_refract_shield": {
		"name": "棱镜折射护盾",
		"desc": "研发折射装甲后，可强化正面折射 5 秒并反射至攻击者附近的额外目标。冷却 60 秒。",
		"cooldown": 60.0,
		"duration": 5.0,
		"targeted": false,
		"glyph": "deploy",
	},
	"allied_cnc4_lay_mines": {
		"name": "布设 EMP 地雷",
		"desc": "在自身周围布设 3 枚电磁地雷，敌军触发后炸伤并 EMP 瘫痪 3.5 秒（冷却 22 秒）。",
		"cooldown": 22.0,
		"duration": 1.0,
		"targeted": false,
		"glyph": "deploy",
	},
	"allied_cnc4_lancer_deploy": {
		"name": "聚焦架设",
		"desc": "原地架设高能激光平台，射程提升至 380、伤害提升 35%；再次点击收起移动。",
		"cooldown": 2.0,
		"duration": 0.0,
		"targeted": false,
		"glyph": "deploy",
	},
	"allied_cnc4_rhino_deploy": {
		"name": "重炮展开",
		"desc": "展开犀牛震荡重炮支架，射程提升至 780、溅射与伤害大幅增强；再次点击收起移动。",
		"cooldown": 3.0,
		"duration": 0.0,
		"targeted": false,
		"glyph": "deploy",
	},
	"allied_cnc4_jugg_mines": {
		"name": "抛射粘性雷",
		"desc": "向 520 范围内目标区发射 4 枚粘性震荡地雷封锁敌军路线（冷却 28 秒）。",
		"cooldown": 28.0,
		"duration": 1.0,
		"targeted": true,
		"range": 520.0,
		"glyph": "attack",
	},
	"allied_cnc4_purge_debuff": {
		"name": "净化脉冲",
		"desc": "指定距离 200 内的地点，在半径 200 内移除友方的攻防减益或敌方的攻防增益。包含自身，每个单位最多移除一项，冷却 30 秒。",
		"cooldown": 30.0,
		"duration": 0.0,
		"targeted": true,
		"range": 200.0,
		"area": 200.0,
		"glyph": "deploy",
	},
	"allied_cnc4_stasis_field": {
		"name": "静滞电磁场",
		"desc": "向目标区投射半径 160 电磁静滞场，瘫痪范围内敌方地面单位 3.5 秒（冷却 28 秒）。",
		"cooldown": 28.0,
		"duration": 3.5,
		"targeted": true,
		"range": 320.0,
		"glyph": "attack",
	},
	"allied_cnc4_thunder_mode": {
		"name": "空地形态切换",
		"desc": "地面形态只对地，飞行形态只对空。着陆耗时 1.1 秒，切换冷却 5 秒。",
		"cooldown": 5.0,
		"duration": 0.0,
		"targeted": false,
		"glyph": "deploy",
	},
	"allied_cnc4_mass_repair": {
		"name": "群体紧急大修",
		"desc": "立即修复半径 280 内全部友军 180 点生命，并赋予 8 秒 +20% 攻击强化（冷却 26 秒）。",
		"cooldown": 26.0,
		"duration": 8.0,
		"targeted": false,
		"glyph": "deploy",
	},
	"allied_cnc4_armor_up": {
		"name": "重装甲强化",
		"desc": "激活科迪亚克旗舰偏转装甲：8 秒内减伤 45% 并回复 250 点生命（冷却 26 秒）。",
		"cooldown": 26.0,
		"duration": 8.0,
		"targeted": false,
		"glyph": "deploy",
	},
	"allied_cnc4_dozer_build": {
		"name": "前线筑堡（免费）",
		"desc": "EA 原版推土机工兵现场筑堡：免费在前线原地搭建 1 座 GDI 防御碉堡（冷却 45 秒）。",
		"cooldown": 45.0,
		"duration": 0.0,
		"targeted": false,
		"glyph": "deploy",
	},
	"allied_cnc4_paladin_pd": {
		"name": "反导拦截开关（免费）",
		"desc": "切换主激光与反导模式。反导时仅拦截来袭飞弹，切换冷却 2 秒。",
		"cooldown": 2.0,
		"duration": 0.0,
		"targeted": false,
		"glyph": "deploy",
	},
	"allied_cnc4_firehawk_rtb": {
		"name": "返航补弹（免费）",
		"desc": "EA 原版火鹰返航指令：立即飞回己方爬行者基地补满 2 发重型航弹（冷却 2 秒）。",
		"cooldown": 2.0,
		"duration": 0.0,
		"targeted": false,
		"glyph": "move",
	},
	"allied_cnc4_arch_buff": {
		"name": "增幅光束切换（免费）",
		"desc": "切换大天使 3 线光束模式：在「治疗修复光束」「友军增伤光束（+25% 伤害）」「敌军干扰光束（-25% 伤害）」间循环切换（冷却 1.5 秒）。",
		"cooldown": 1.5,
		"duration": 0.0,
		"targeted": false,
		"glyph": "deploy",
	},
	"allied_cnc4_arch_debuff": {
		"name": "干扰光束模式（免费）",
		"desc": "切换大天使敌军干扰光束：对半径 310 内至多 3 名敌军施加 -25% 攻击削弱；再次点击恢复治疗光束（冷却 1.5 秒）。",
		"cooldown": 1.5,
		"duration": 0.0,
		"targeted": false,
		"glyph": "attack",
	},
}

const ORCA_CLIP_MAX := 5
const ORCA_SINGLE_RELOAD := 2.00
const TITAN_PREATTACK := 1.00

static func handles_id(skill_id: String) -> bool:
	return SPECS.has(skill_id) or Native.SPECS.has(skill_id)

static func spec(id: String, unit = null) -> Dictionary:
	if Native.SPECS.has(id): return Native.SPECS[id]
	if id == "allied_cnc4_armor_up" or (not Native.legacy() and id in RESEARCH_SKILLS): return RESEARCH_SKILLS[id]
	var row: Dictionary = SPECS.get(id,{})
	if not Native.legacy() and id == "allied_cnc4_sprint":
		row = row.duplicate()
		row.cooldown = 60.0
		row.desc = "冲刺 10 秒，移速提高 50%，闪避提高 50%，冷却 60 秒。"
	if not Native.legacy() and id == "allied_cnc4_jump" and is_instance_valid(unit) and unit.unit_id == "C4GDI_COMMANDO":
		row = row.duplicate()
		row.cooldown = 10.0
		row.desc = "指定 300 范围内的落点，使用喷气跃迁，冷却 10 秒。"
	return row

static func primary_for(unit_id: String) -> String:
	if not unit_id.begins_with("C4GDI_"): return ""
	if Native.legacy(): return str(PRIMARY.get(unit_id,""))
	var slots := Native.slots(unit_id)
	return "" if slots.is_empty() else str(slots[0])

static func special_for(unit_id: String) -> String:
	if not unit_id.begins_with("C4GDI_"): return ""
	if Native.legacy(): return str(SPECIAL.get(unit_id,""))
	var slots := Native.slots(unit_id)
	return str(slots[1]) if slots.size()>1 else ""

static func all_slots_for(unit_id: String) -> Array:
	if not unit_id.begins_with("C4GDI_"): return []
	if Native.legacy():
		var out: Array = []
		var pid := str(PRIMARY.get(unit_id, ""))
		var sid := str(SPECIAL.get(unit_id, ""))
		if not pid.is_empty(): out.append(pid)
		if not sid.is_empty() and sid != pid: out.append(sid)
		return out
	return Native.slots(unit_id)

static func definitions_for(unit) -> Array:
	var rows: Array = []
	for sk_id in all_slots_for(unit.unit_id):
		var id_s := str(sk_id)
		if id_s.is_empty() or expedition_locked(id_s): continue
		var s: Dictionary = spec(id_s, unit)
		if s.is_empty(): continue
		rows.append([id_s.trim_prefix("allied_"), s.name, s.desc, bool(s.targeted)])
	return rows

static func setup_ability(ability: Ability, unit = null) -> void:
	if not handles_id(ability.id):
		return
	var s: Dictionary = spec(ability.id,unit)
	ability.cooldown = float(s.cooldown)
	ability.duration = float(s.duration)
	if s.has("range"):
		ability.radius = float(s.range)

static func _state(unit) -> Dictionary:
	if not unit.special.has("cnc4_ab"):
		unit.special["cnc4_ab"] = {}
	return unit.special["cnc4_ab"]

static func weapons_locked(unit) -> bool:
	var st: Dictionary = unit.special.get("cnc4_ab",{})
	if unit.unit_id == "C4GDI_PALADIN": return not st.get("paladin_pd_off",true)
	return st.has("landing_left") or st.get("armor_mode",false)

static func apply_mode(unit, restoring := false) -> void:
	var st := _state(unit)
	if unit.unit_id == "C4GDI_THUNDERHEAD":
		var air: bool = st.get("thunder_aa_mode",false)
		unit.is_air = air or st.has("landing_left")
		unit.logistics.air_lift = 1.0 if unit.is_air else 0.0
		if unit.embarked_in == null:
			unit.collision_layer = 8 if unit.is_air else 1
			unit.collision_mask = 8 if unit.is_air else 7
			unit.remove_from_group("ground_units" if unit.is_air else "air_units")
			unit.add_to_group("air_units" if unit.is_air else "ground_units")
		unit.weapon = GameData.get_unit(unit.unit_id).weapon.duplicate(true)
		unit.weapon.ra2_aa = air
		unit.weapon.ra2_ag = not air
		if air: unit.weapon.name = "GDIVehicleAKJetLaser"
		unit.path_field = null
		unit._path_epoch = -1
	elif unit.unit_id == "C4GDI_PALADIN":
		unit.weapon = GameData.get_unit(unit.unit_id).weapon.duplicate(true)
	else:
		return
	if not restoring or weapons_locked(unit) or (is_instance_valid(unit.attack_target) and not unit.attack_domain_valid(unit.attack_target)):
		unit.attack_target = null
		unit.attack_ordered = false
		unit._burst_left = 0
		unit._burst_target = null
		for key in ["cnc4_preattack","cnc4_preattack_ready","cnc4_preattack_total"]: unit.special.erase(key)
	unit._refresh_weapon_derived()

static func _cd_left(unit, id: String) -> float:
	return maxf(0.0, float(_state(unit).get("cd_" + id, 0.0)))

static func _active_left(unit, id: String) -> float:
	return maxf(0.0, float(_state(unit).get("act_" + id, 0.0)))

static func is_active(unit, id: String) -> bool:
	return is_instance_valid(unit) and _active_left(unit, id) > 0.0

static func info(unit, ability: Ability) -> Dictionary:
	var id := ability.id
	var s: Dictionary = spec(id,unit)
	var cd_max := float(s.get("cooldown", 20.0))
	var cd := _cd_left(unit, id)
	var act := _active_left(unit, id)
	var jumping: bool = unit.special.has("cnc4_jump")
	var ready: bool = AlliedAbilities.alive(unit) and unit.embarked_in == null and not AlliedAbilities.frozen(unit) and unit._stun_timer <= 0.0 and cd <= 0.01 and not jumping
	ready = ready and id in all_slots_for(unit.unit_id) and Native.available(unit,id)
	if id == "allied_cnc4_refract_shield": ready = ready and Cnc4Progression.Commander.has_upgrade(unit._battle_world(), unit.side, "Upgrade_RefractionArmor")
	var st_i := _state(unit)
	var is_active_now: bool = act > 0.0
	match id:
		"allied_cnc4_storm": is_active_now = bool(st_i.get("storm", false))
		"allied_cnc4_paladin_pd": is_active_now = not bool(st_i.get("paladin_pd_off", true))
		"allied_cnc4_arch_buff": is_active_now = str(st_i.get("arch_mode", "heal")) == "buff"
		"allied_cnc4_arch_debuff": is_active_now = str(st_i.get("arch_mode", "heal")) == "debuff"
		"allied_cnc4_armor_up": is_active_now = act > 0.0 or bool(st_i.get("armor_mode", false))
		"allied_cnc4_thunder_mode": is_active_now = st_i.get("thunder_aa_mode",false)
	var is_toggle: bool = id in ["allied_cnc4_thunder_mode","allied_cnc4_storm", "allied_cnc4_paladin_pd", "allied_cnc4_arch_buff", "allied_cnc4_arch_debuff"] or id == "allied_cnc4_armor_up"
	return {
		"id": id,
		"name": str(s.get("name", ability.display_name)),
		"desc": str(s.get("desc", ability.desc)),
		"ready": ready,
		"cd_left": cd,
		"cooldown": cd_max,
		"cd_frac": clampf(cd / maxf(0.1, cd_max), 0.0, 1.0),
		"native_seconds": true,
		"active": is_active_now,
		"toggle": is_toggle,
		"glyph": str(s.get("glyph", "attack")),
		"icon": GameData.ra2_cameo_path(unit.unit_id),
	}

static func expedition_locked(id:String) -> bool:
	return not BattleRequest.combat_context.get("expedition",{}).is_empty() and id in [
		"allied_cnc4_lancer_deploy","allied_cnc4_rhino_deploy",
		"allied_cnc4_armor_up","allied_cnc4_arch_buff","allied_cnc4_arch_debuff",
		"allied_cnc4_storm","allied_cnc4_dozer_build"]

static func use(unit, id: String, point := Vector2.INF) -> bool:
	if expedition_locked(id):return false
	if not handles_id(id) or id not in all_slots_for(unit.unit_id):
		return false
	if not AlliedAbilities.alive(unit) or unit.embarked_in != null or AlliedAbilities.frozen(unit) or unit._stun_timer > 0.0:
		return false
	if unit.special.has("cnc4_jump") or _cd_left(unit, id) > 0.01:
		return false
	if not Native.available(unit,id): return false
	if id == "allied_cnc4_armor_up" or (not Native.legacy() and id in RESEARCH_SKILLS):
		return cast_research(unit,id)
	if Native.SPECS.has(id): return Native.cast(unit,id,point)
	var s: Dictionary = spec(id,unit)
	var st := _state(unit)
	var cd_val := float(s.cooldown) * Cnc4Progression.ability_cd_mult(unit)
	match id:
		"allied_cnc4_sprint":
			st["cd_" + id] = cd_val
			st["act_" + id] = float(s.duration)
			unit.add_buff("speed", float(s.duration) * BattleClock.NORMAL_SCALE, 0.50, "战术冲刺")
			if Native.legacy(): unit.add_buff("defense", float(s.duration) * BattleClock.NORMAL_SCALE, 0.25, "战术冲刺")
			Cnc4GdiFx.spawn_ability_cast_burst(unit.global_position, Color(0.38, 0.88, 1.0, 0.92), 34.0)
			Ra2Sfx.play_voice(unit.data, "move", unit.global_position, 250)
			return true
		"allied_cnc4_jump":
			var world = unit._battle_world()
			if world == null or not point.is_finite():
				return false
			var dest: Vector2 = point
			var delta: Vector2 = dest - unit.global_position
			var dist: float = delta.length()
			if dist < 24.0:
				return false
			if dist > float(s.range):
				dest = unit.global_position + delta.normalized() * float(s.range)
			if world.path_service != null:
				dest = world.path_service.nearest_reachable(dest, unit.global_position)
			if not dest.is_finite() or dest.distance_to(unit.global_position) < 20.0:
				return false
			st["cd_" + id] = cd_val
			st["act_" + id] = float(s.duration)
			unit.order_stop()
			unit.hull_angle = (dest - unit.global_position).angle()
			unit.special["cnc4_jump"] = {
				"start": unit.global_position,
				"end": dest,
				"age": 0.0,
				"dur": clampf(dest.distance_to(unit.global_position) / 265.0, 0.65, 1.18),
				"jet_acc": 0.0,
			}
			Cnc4GdiFx.spawn_ability_cast_burst(unit.global_position, Color(0.45, 0.82, 1.0, 0.92), 36.0)
			Ra2Sfx.play_voice(unit.data, "move", unit.global_position, 200)
			return true
		"allied_cnc4_overcharge":
			st["cd_" + id] = cd_val
			st["act_" + id] = float(s.duration)
			unit.add_buff("attack", float(s.duration) * BattleClock.NORMAL_SCALE, 0.30, "超载穿甲")
			unit._cd_timer = minf(unit._cd_timer, 0.15)
			Cnc4GdiFx.spawn_ability_cast_burst(unit.global_position, Color(0.62, 0.44, 1.0, 0.95), 46.0)
			Ra2Sfx.play_voice(unit.data, "attack", unit.global_position, 250)
			return true
		"allied_cnc4_twin_laser":
			st["cd_" + id] = cd_val
			st["act_" + id] = float(s.duration)
			unit.add_buff("attack", float(s.duration) * BattleClock.NORMAL_SCALE, 0.20, "双联过载激光")
			unit._cd_timer = minf(unit._cd_timer, 0.20)
			Cnc4GdiFx.spawn_ability_cast_burst(unit.global_position, Color(0.32, 0.82, 1.0, 0.96), 54.0)
			Ra2Sfx.play_voice(unit.data, "attack", unit.global_position, 250)
			return true
		"allied_cnc4_reload":
			st["cd_" + id] = cd_val
			st["act_" + id] = float(s.duration)
			st["clip_ammo"] = clip_max(unit)
			st["clip_reload_acc"] = 0.0
			st["clip_reloading"] = false
			st["orca_ammo"] = ORCA_CLIP_MAX
			st["orca_reload_acc"] = 0.0
			unit._cd_timer = 0.0
			unit.add_buff("speed", float(s.duration) * BattleClock.NORMAL_SCALE, 0.25, "紧急装填")
			Cnc4GdiFx.spawn_ability_cast_burst(unit.global_position, Color(0.42, 0.90, 1.0, 0.92), 42.0)
			Ra2Sfx.play_voice(unit.data, "ammo_reloaded", unit.global_position, 120)
			Ra2Sfx.play_voice(unit.data, "attack", unit.global_position, 250)
			return true
		"allied_cnc4_c4_blast":
			st["cd_" + id] = cd_val
			st["act_" + id] = float(s.duration)
			var w_c4 = unit._battle_world()
			var c4_dmg := 280.0 * Cnc4Progression.unit_damage_mult(unit)
			if w_c4 != null:
				for cand in w_c4.units:
					if not AlliedAbilities.alive(cand) or BattleRequest.friendly(cand.side, unit.side) or cand.is_air_target() or cand.embarked_in != null:
						continue
					if cand.global_position.distance_to(unit.global_position) <= 130.0 + float(cand.radius):
						cand.receive_hit(c4_dmg, "blast", unit.bonuses, unit, "GDICommandoC4")
				for b in w_c4.buildings:
					if not AlliedAbilities.alive(b) or BattleRequest.friendly(b.side, unit.side):
						continue
					if b.global_position.distance_to(unit.global_position) <= 130.0 + float(b.radius):
						b.receive_hit(c4_dmg * 1.35, "blast", unit.bonuses, unit, "GDICommandoC4")
			Cnc4GdiFx.spawn_death_explosion(unit.global_position, 1.25)
			Cnc4GdiFx.spawn_repair_pulse(unit.global_position, 130.0, Color(1.0, 0.65, 0.25, 0.92))
			Ra2Sfx.play_voice(unit.data, "attack", unit.global_position, 250)
			return true
		"allied_cnc4_taunt_shield":
			st["cd_" + id] = cd_val
			st["act_" + id] = float(s.duration)
			st["shield_flash"] = 0.55
			unit.add_buff("defense", float(s.duration) * BattleClock.NORMAL_SCALE, 0.45, "激光嘲讽护盾")
			var w_taunt = unit._battle_world()
			if w_taunt != null:
				for cand in w_taunt.units:
					if not AlliedAbilities.alive(cand) or BattleRequest.friendly(cand.side, unit.side) or cand.embarked_in != null:
						continue
					if cand.global_position.distance_to(unit.global_position) <= 280.0:
						apply_taunt(unit, cand, 4.0)
			Cnc4GdiFx.spawn_taunt_shield_burst(unit.global_position, 280.0)
			Ra2Sfx.play_voice(unit.data, "attack", unit.global_position, 250)
			return true
		"allied_cnc4_depth_charge":
			st["cd_" + id] = cd_val
			st["act_" + id] = float(s.duration)
			var w_dc = unit._battle_world()
			var dc_dmg := 300.0 * Cnc4Progression.unit_damage_mult(unit)
			if w_dc != null:
				for cand in w_dc.units:
					if not AlliedAbilities.alive(cand) or BattleRequest.friendly(cand.side, unit.side) or cand.is_air_target() or cand.embarked_in != null:
						continue
					if cand.global_position.distance_to(unit.global_position) <= 180.0 + float(cand.radius):
						cand.receive_hit(dc_dmg, "blast", unit.bonuses, unit, "GDIMastodonDepthCharge")
						cand.add_buff("electric_slow", 3.0 * BattleClock.NORMAL_SCALE, 0.40, "深水震荡减速")
				for b in w_dc.buildings:
					if not AlliedAbilities.alive(b) or BattleRequest.friendly(b.side, unit.side):
						continue
					if b.global_position.distance_to(unit.global_position) <= 180.0 + float(b.radius):
						b.receive_hit(dc_dmg * 1.25, "blast", unit.bonuses, unit, "GDIMastodonDepthCharge")
			Cnc4GdiFx.spawn_death_explosion(unit.global_position, 1.45)
			Cnc4GdiFx.spawn_repair_pulse(unit.global_position, 180.0, Color(1.0, 0.72, 0.28, 0.90))
			Ra2Sfx.play_voice(unit.data, "attack", unit.global_position, 250)
			return true
		"allied_cnc4_refract_shield":
			if not Cnc4Progression.Commander.has_upgrade(unit._battle_world(), unit.side, "Upgrade_RefractionArmor"): return false
			st["cd_" + id] = float(s.cooldown)
			st["act_" + id] = float(s.duration)
			st["shield_flash"] = 0.55
			Cnc4GdiFx.spawn_refract_shield_burst(unit.global_position)
			Ra2Sfx.play_voice(unit.data, "attack", unit.global_position, 250)
			return true
		"allied_cnc4_lay_mines":
			st["cd_" + id] = cd_val
			Cnc4PlayerPowers.deploy_mines(unit._battle_world(), unit.side, unit.global_position + Vector2.from_angle(unit.hull_angle) * 32.0, 3, 75.0, 3.5, 65.0)
			Ra2Sfx.play_voice(unit.data, "move", unit.global_position, 220)
			return true
		"allied_cnc4_lancer_deploy", "allied_cnc4_rhino_deploy":
			st["cd_" + id] = cd_val
			var deployed := not bool(st.get("cnc4_deployed", false))
			st["cnc4_deployed"] = deployed
			unit._deployed = deployed
			var base_w: Dictionary = GameData.get_unit(unit.unit_id).get("weapon", {}).duplicate(true)
			if deployed:
				unit.order_stop()
				if unit.unit_id == "C4GDI_LANCER":
					base_w["range"] = 380.0
					base_w["damage"] = float(base_w.get("damage", 52.0)) * 1.35
				else:
					base_w["range"] = 780.0
					base_w["damage"] = float(base_w.get("damage", 220.0)) * 1.30
					base_w["aoe"] = float(base_w.get("aoe", 95.0)) * 1.35
					base_w["splash"] = base_w["aoe"]
					Cnc4GdiFx.spawn_seismic_deploy_fx(unit.global_position, 78.0)
				Effects.spawn_text(unit.global_position, "阵地展开", Color(0.45, 0.90, 1.0))
			else:
				Effects.spawn_text(unit.global_position, "收起机动", Color(0.85, 0.92, 1.0))
			unit.weapon = base_w
			unit._refresh_weapon_derived()
			unit._recompute_bonuses()
			Cnc4GdiFx.spawn_ability_cast_burst(unit.global_position, Color(0.38, 0.84, 1.0, 0.92), 36.0)
			return true
		"allied_cnc4_jugg_mines":
			if not point.is_finite(): return false
			st["cd_" + id] = cd_val
			var dest_jm := point
			var d_jm: Vector2 = dest_jm - unit.global_position
			if d_jm.length() > float(s.get("range", 520.0)):
				dest_jm = unit.global_position + d_jm.normalized() * float(s.get("range", 520.0))
			var j_muzzle: Vector2 = unit._weapon_muzzle(0) if unit.has_method("_weapon_muzzle") else unit.global_position
			for mi in 4:
				var mang := float(mi) * TAU / 4.0
				var mr := 0.0 if mi == 0 else 90.0 * 0.58
				Cnc4GdiFx.spawn_arc_ordnance(j_muzzle, dest_jm + Vector2.from_angle(mang) * mr, 0.52 + float(mi) * 0.08, "sticky_mine")
			Cnc4PlayerPowers.deploy_mines(unit._battle_world(), unit.side, dest_jm, 4, 110.0, 2.5, 90.0)
			Ra2Sfx.play_voice(unit.data, "attack", unit.global_position, 220)
			return true
		"allied_cnc4_purge_debuff":
			var world = unit._battle_world()
			if world == null or not point.is_finite() or unit.global_position.distance_to(point) > float(s.range):
				return false
			st["cd_" + id] = cd_val
			Cnc4GdiFx.spawn_system_restore(unit, true)
			for target in world.units:
				if not AlliedAbilities.alive(target) or target.embarked_in != null or target.global_position.distance_to(point) > float(s.area):
					continue
				var friendly := BattleRequest.friendly(unit.side, target.side)
				for buff in target.buffs:
					var kind := str(buff.get("kind", ""))
					if friendly and kind not in ["cnc4_atk_debuff", "cnc4_dampen"]: continue
					if not friendly and kind not in ["attack", "red_alert_attack", "defense", "cnc4_rage"]: continue
					target.clear_buff(kind)
					Cnc4GdiFx.spawn_system_restore(target)
					break
			return true
		"allied_cnc4_stasis_field":
			if not point.is_finite(): return false
			st["cd_" + id] = cd_val
			var dest_sf := point
			var d_sf: Vector2 = dest_sf - unit.global_position
			if d_sf.length() > float(s.get("range", 320.0)):
				dest_sf = unit.global_position + d_sf.normalized() * float(s.get("range", 320.0))
			var w_sf = unit._battle_world()
			if w_sf != null:
				for cand in w_sf.units:
					if AlliedAbilities.alive(cand) and not BattleRequest.friendly(cand.side, unit.side) and not cand.is_air_target() and cand.embarked_in == null:
						if cand.global_position.distance_to(dest_sf) <= 160.0 + float(cand.radius):
							cand._stun_timer = maxf(float(cand._stun_timer), 3.5 * BattleClock.NORMAL_SCALE)
			# EA GDIVehicleAJ.xml ModuleTag_LaserDrawStaticField: FXAlienAABeam02 x FXGDIShellTrail
			var sf_muzzle: Vector2 = unit._weapon_muzzle(0) if unit.has_method("_weapon_muzzle") else unit.global_position
			Cnc4GdiFx.spawn_laser(sf_muzzle, dest_sf, Color(0.42, 0.90, 1.0, 0.96), 28.0, 0.55, "FXAlienAABeam02", "FXGDIShellTrail", unit, "GVJ_PITCH02", 0)
			Cnc4GdiFx.spawn_emp_burst(dest_sf, 160.0)
			Effects.spawn_text(dest_sf, "电磁静滞场", Color(0.45, 0.92, 1.0))
			return true
		"allied_cnc4_thunder_mode":
			st["cd_" + id] = cd_val
			var air_mode := not bool(st.get("thunder_aa_mode", false))
			st["thunder_aa_mode"] = air_mode
			if not air_mode: st["landing_left"] = 1.1
			apply_mode(unit)
			Effects.spawn_text(unit.global_position, "起飞制空" if air_mode else "降落对地", Color.SKY_BLUE)
			Cnc4GdiFx.spawn_ability_cast_burst(unit.global_position, Color(0.45, 0.85, 1.0, 0.92), 48.0)
			return true
		"allied_cnc4_mass_repair":
			st["cd_" + id] = cd_val
			var w_mr = unit._battle_world()
			if w_mr != null:
				for cand in w_mr.units:
					if AlliedAbilities.alive(cand) and BattleRequest.friendly(cand.side, unit.side) and cand.embarked_in == null and cand.global_position.distance_to(unit.global_position) <= 280.0:
						cand.heal(180.0)
						cand.add_buff("attack", 8.0 * BattleClock.NORMAL_SCALE, 0.20, "大天使增幅")
			Cnc4GdiFx.spawn_heal_pulse(unit.global_position, 280.0, true)
			Effects.spawn_text(unit.global_position, "群体紧急大修", Color(0.45, 1.0, 0.68))
			return true
		"allied_cnc4_dozer_build":
			if unit.special.has("gdi_patrol"): return false
			var w_db = unit._battle_world()
			if w_db == null: return false
			var bpos: Vector2 = unit.global_position + Vector2.from_angle(unit.hull_angle) * 68.0
			if w_db.path_service != null:
				var near_p: Vector2 = w_db.path_service.nearest_reachable(bpos, unit.global_position)
				if near_p.is_finite(): bpos = near_p
			var bld = w_db._place_building("C4GDI_BUNKER", unit.side, bpos, true, false)
			if not is_instance_valid(bld): return false
			st["cd_" + id] = cd_val
			Cnc4GdiFx.spawn_ability_cast_burst(bpos, Color(0.45, 0.90, 1.0, 0.92), 54.0)
			Cnc4GdiFx.spawn_welding_sparks(bpos)
			Effects.spawn_text(bpos, "前线筑堡", Color(0.50, 0.92, 1.0))
			Ra2Sfx.play_voice(unit.data, "move", unit.global_position, 220)
			return true
		"allied_cnc4_paladin_pd":
			st["cd_" + id] = cd_val
			st["paladin_pd_off"] = not bool(st.get("paladin_pd_off", true))
			apply_mode(unit)
			Effects.spawn_text(unit.global_position, "主激光" if st.paladin_pd_off else "反导拦截", Color.SKY_BLUE)
			Cnc4GdiFx.spawn_ability_cast_burst(unit.global_position, Color(0.55, 0.94, 1.0, 0.90), 38.0)
			Ra2Sfx.play_voice(unit.data, "move", unit.global_position, 200)
			return true
		"allied_cnc4_firehawk_rtb":
			st["cd_" + id] = cd_val
			if int(st.get("secondary_index",0)) > 0:
				st.rocket_rtb = true
				st.secondary_index = 0
				st.secondary_left = float(unit.data.cnc4_secondary_weapon.reload)
			var w_fh = unit._battle_world()
			var home_fh = Cnc4Progression.find_crawler(w_fh, unit.side) if w_fh != null else null
			st["clip_reloading"] = true
			if is_instance_valid(home_fh):
				unit.attack_target = null
				unit.order_move(home_fh.global_position)
			Cnc4GdiFx.spawn_ability_cast_burst(unit.global_position, Color(0.48, 0.88, 1.0, 0.90), 38.0)
			Effects.spawn_text(unit.global_position, "返航补弹", Color(0.55, 0.90, 1.0))
			Ra2Sfx.play_voice(unit.data, "move", unit.global_position, 200)
			return true
		"allied_cnc4_arch_buff":
			st["cd_" + id] = cd_val
			var cur_m := str(st.get("arch_mode", "heal"))
			var next_m := "buff" if cur_m == "heal" else ("debuff" if (cur_m == "buff" and Native.legacy()) else "heal")
			st["arch_mode"] = next_m
			var lbl := "友军增伤光束 (+25%)" if next_m == "buff" else ("敌军干扰光束 (-25%)" if next_m == "debuff" else "三线治疗光束")
			var col := Color(1.0, 0.85, 0.35) if next_m == "buff" else (Color(0.95, 0.42, 0.88) if next_m == "debuff" else Color(0.42, 1.0, 0.64))
			Effects.spawn_text(unit.global_position, lbl, col)
			Cnc4GdiFx.spawn_ability_cast_burst(unit.global_position, col, 48.0)
			Ra2Sfx.play_voice(unit.data, "attack", unit.global_position, 200)
			return true
		"allied_cnc4_arch_debuff":
			st["cd_" + id] = cd_val
			var cur_md := str(st.get("arch_mode", "heal"))
			var next_md := "heal" if cur_md == "debuff" else "debuff"
			st["arch_mode"] = next_md
			var lbl_d := "敌军干扰光束 (-25%)" if next_md == "debuff" else "三线治疗光束"
			var col_d := Color(0.95, 0.42, 0.88) if next_md == "debuff" else Color(0.42, 1.0, 0.64)
			Effects.spawn_text(unit.global_position, lbl_d, col_d)
			Cnc4GdiFx.spawn_ability_cast_burst(unit.global_position, col_d, 48.0)
			Ra2Sfx.play_voice(unit.data, "attack", unit.global_position, 200)
			return true
	return false

const RESEARCH_SKILLS := {
	"allied_cnc4_mass_repair":{"name":"增幅重构力场","desc":"固定位置 10 秒，每 2 秒修复半径 300 内友军 100 点生命。","duration":10.0,"cooldown":120.0,"targeted":false,"glyph":"deploy"},
	"allied_cnc4_armor_up":{"name":"防御机动姿态","desc":"切换停火姿态，移速提高 50%，自身减伤 50%，半径 250 内友军减伤 25%。","duration":0.0,"cooldown":5.0,"targeted":false,"glyph":"deploy"},
	"allied_cnc4_overcharge":{"name":"狂暴引擎","desc":"10 秒内射速提高至 4 倍，移速减半，命中和闪避降低。","duration":10.0,"cooldown":60.0,"targeted":false,"glyph":"attack"}
}

static func cast_research(u,id: String) -> bool:
	var st := _state(u)
	var spec_row: Dictionary = RESEARCH_SKILLS[id]
	st["cd_"+id] = spec_row.cooldown
	match id:
		"allied_cnc4_mass_repair":
			u.order_stop()
			st["repair_elapsed"] = 0.0
			u.add_buff("cnc4_lock",10.0*BattleClock.NORMAL_SCALE,1.0,"重构中")
		"allied_cnc4_armor_up":
			st["armor_mode"] = not st.get("armor_mode",false)
			u._recompute_bonuses()
		"allied_cnc4_overcharge":
			u.add_buff("cnc4_rage",10.0*BattleClock.NORMAL_SCALE,1.0,"狂暴引擎")
			u.add_buff("dodge",10.0*BattleClock.NORMAL_SCALE,-0.25,"狂暴闪避降低")
	if spec_row.duration > 0.0: st["act_"+id] = spec_row.duration
	Cnc4GdiFx.spawn_ability_cast_burst(u.global_position,Color.SKY_BLUE,65.0)
	return true

static func tick_research(u,st: Dictionary,dt: float) -> void:
	if st.has("repair_elapsed"):
		var elapsed := float(st.repair_elapsed) + dt
		var pulses := floori(minf(10.0,elapsed)/2.0) - floori(float(st.repair_elapsed)/2.0)
		st.repair_elapsed = elapsed
		if elapsed >= 10.0: st.erase("repair_elapsed")
		if pulses > 0:
			for ally in u._battle_world().units:
				if AlliedAbilities.alive(ally) and ally.embarked_in == null and BattleRequest.friendly(ally.side,u.side) and ally.global_position.distance_to(u.global_position) <= 300.0:
					ally.heal(100.0*pulses)
			Cnc4GdiFx.spawn_heal_pulse(u.global_position,300.0,true)
	if st.get("armor_mode",false):
		st["aura_left"] = float(st.get("aura_left",0.0))-dt
		if st.aura_left <= 0.0:
			st.aura_left = 0.5
			for ally in u._battle_world().units:
				if ally != u and AlliedAbilities.alive(ally) and ally.embarked_in == null and BattleRequest.friendly(ally.side,u.side) and ally.global_position.distance_to(u.global_position) <= 250.0:
					ally.add_buff("cnc4_escort",2.0*BattleClock.NORMAL_SCALE,0.25,"旗舰护航")

const NativeAssets = preload("res://scripts/render/native_assets.gd")
const _AUTO_W = preload("res://scripts/units/auto_w.gd")

static func tick(unit, delta: float) -> void:
	if not AlliedAbilities.alive(unit) or not unit.data.has("cnc4_model"):
		return
	var u_sp: Dictionary = unit.special
	if not NativeAssets.is_gdi(unit.data):
		# Non-GDI 3D models (e.g. RA3 Soviet R3S_*) only need external C&C4 buff/debuff timers.
		if u_sp.is_empty():
			return
		if u_sp.has("cnc4_rapid_left"):
			var rl_ng := float(u_sp["cnc4_rapid_left"]) - delta
			if rl_ng <= 0.0:
				u_sp.erase("cnc4_rapid_left")
			else:
				u_sp["cnc4_rapid_left"] = rl_ng
				if unit._cd_timer > 0.0:
					unit._cd_timer = maxf(0.0, unit._cd_timer - delta * 0.35)
		if u_sp.has("cnc4_mirror_left"):
			var ml_ng := float(u_sp["cnc4_mirror_left"]) - delta
			if ml_ng <= 0.0: u_sp.erase("cnc4_mirror_left")
			else: u_sp["cnc4_mirror_left"] = ml_ng
		if u_sp.has("cnc4_temp_shield_left"):
			var tsl_ng := float(u_sp["cnc4_temp_shield_left"]) - delta
			if tsl_ng <= 0.0 or float(u_sp.get("cnc4_temp_shield", 0.0)) <= 0.0:
				u_sp.erase("cnc4_temp_shield_left")
				u_sp.erase("cnc4_temp_shield")
				u_sp.erase("cnc4_temp_shield_max")
			else:
				u_sp["cnc4_temp_shield_left"] = tsl_ng
		if u_sp.has("cnc4_dodge_debuff_t"):
			var dt_ng := float(u_sp["cnc4_dodge_debuff_t"]) - delta
			if dt_ng <= 0.0:
				u_sp.erase("cnc4_dodge_debuff_t")
				u_sp.erase("cnc4_dodge_debuff_v")
			else:
				u_sp["cnc4_dodge_debuff_t"] = dt_ng
		return
	if unit.unit_id in Cnc4Progression.CRAWLER_MCVS:
		Cnc4Progression.Mining.tick_mobile(unit,delta)
	var st := _state(unit)
	if st.has("landing_left"):
		st.landing_left -= delta
		if st.landing_left <= 0.0:
			st.erase("landing_left")
			apply_mode(unit)
			Cnc4GdiFx.spawn_groundpound_fx(unit.global_position,60.0)
	if unit.unit_id == "C4GDI_MCV_SUP":
		preload("res://scripts/units/cnc4_secondary.gd").support(unit,st,delta)
	if unit.data.has("cnc4_secondary_weapon"):
		preload("res://scripts/units/cnc4_secondary.gd").tick(unit,st,delta)
	if st.has("repair_elapsed") or st.get("armor_mode",false): tick_research(unit,st,delta)
	if st.has("manual_remaining"):
		st.manual_remaining = float(st.manual_remaining)-delta
		if st.manual_remaining <= 0.0:
			st.erase("manual_remaining")
			st["clip_ammo"] = clip_max(unit)
			st["clip_reloading"] = false
			st["clip_reload_acc"] = 0.0
	var erase_keys: Array = []
	for k in st:
		if k is String and ((k as String).begins_with("cd_") or (k as String).begins_with("act_")):
			var v := float(st[k]) - delta
			if v <= 0.0:
				erase_keys.append(k)
			else:
				st[k] = v
	for ek in erase_keys:
		st.erase(ek)

	# Active fire-rate boost for Hunter Overcharge / Orca Rapid Reload / RapidFire power
	if Native.legacy() and is_active(unit, "allied_cnc4_overcharge") and unit._cd_timer > 0.0:
		unit._cd_timer = maxf(0.0, unit._cd_timer - delta * 0.30)
	if is_active(unit, "allied_cnc4_reload") and unit._cd_timer > 0.0:
		unit._cd_timer = maxf(0.0, unit._cd_timer - delta * 0.65)
	if not u_sp.is_empty():
		if u_sp.has("cnc4_rapid_left"):
			var rl := float(u_sp["cnc4_rapid_left"]) - delta
			if rl <= 0.0:
				u_sp.erase("cnc4_rapid_left")
			else:
				u_sp["cnc4_rapid_left"] = rl
				if unit._cd_timer > 0.0:
					unit._cd_timer = maxf(0.0, unit._cd_timer - delta * 0.35)
		if u_sp.has("cnc4_mirror_left"):
			var ml := float(u_sp["cnc4_mirror_left"]) - delta
			if ml <= 0.0: u_sp.erase("cnc4_mirror_left")
			else: u_sp["cnc4_mirror_left"] = ml
		if u_sp.has("cnc4_temp_shield_left"):
			var tsl := float(u_sp["cnc4_temp_shield_left"]) - delta
			if tsl <= 0.0 or float(u_sp.get("cnc4_temp_shield", 0.0)) <= 0.0:
				u_sp.erase("cnc4_temp_shield_left")
				u_sp.erase("cnc4_temp_shield")
				u_sp.erase("cnc4_temp_shield_max")
			else:
				u_sp["cnc4_temp_shield_left"] = tsl
	# Active C&C4 healer beams (Engineer, Dozer, Spanner, Archangel 3-beam)
	if bool(unit.data.get("cnc4_healer", false)):
		_tick_healer_beams(unit, delta)
	# GDI Engineer automatic anti-mine sweeper (EA GDIInfantryJAntiMineWeapon)
	if unit.unit_id == "C4GDI_ENGINEER":
		_tick_engineer_mine_sweep(unit, delta)
	# Paladin point-defense anti-missile laser
	if bool(unit.data.get("cnc4_point_defense", false)):
		_tick_point_defense(unit, delta)
	# Mastodon 4-shot sweep queue & independent dual AA/AG rocket pods
	if unit.unit_id == "C4GDI_MASTODON":
		_tick_mastodon_combat(unit, delta)
	# Mammoth periodic taunt laser
	if unit.unit_id == "C4GDI_MAMMOTH":
		_tick_mammoth_taunt(unit, delta)

	# Tick dodge debuffs (applied by Titan laser / Guardian cannon)
	if unit.special.has("cnc4_dodge_debuff_t"):
		var dt_left := float(unit.special["cnc4_dodge_debuff_t"]) - delta
		if dt_left <= 0.0:
			unit.special.erase("cnc4_dodge_debuff_t")
			unit.special.erase("cnc4_dodge_debuff_v")
		else:
			unit.special["cnc4_dodge_debuff_t"] = dt_left

	# EA PreAttackDelay (Titan Mk.II 1.0s & Refractor 0.9s muzzle charge-up before laser discharge)
	if float(unit.weapon.get("pre_attack_delay", 0.0)) > 0.0 and unit.special.has("cnc4_preattack"):
		var pre_t := float(unit.special["cnc4_preattack"]) - delta
		if pre_t <= 0.0:
			unit.special["cnc4_preattack"] = 0.0
			unit.special["cnc4_preattack_ready"] = true
		else:
			unit.special["cnc4_preattack"] = pre_t
		if not AlliedAbilities.alive(unit.attack_target):
			unit.special.erase("cnc4_preattack")
			unit.special.erase("cnc4_preattack_ready")

	# Unified EA C&C4 Clip / Reload system (Orca ONE_AT_A_TIME + Crawlers/Turrets AUTO clip reload)
	tick_clip(unit, delta)

	# Track time since last HP loss without relying on private Unit internals
	var prev_hp := float(st.get("last_hp", unit.hp))
	var hurt_age := float(st.get("hurt_age", 99.0)) + delta
	if unit.hp < prev_hp - 0.1:
		hurt_age = 0.0
	st["last_hp"] = unit.hp
	st["hurt_age"] = hurt_age

	# Defense Crawler MCV Energy Shield regen + active Q shield flash/reflect cooldown decay
	tick_shield(unit, delta)
	if shield_max(unit) <= 0.0 and float(st.get("shield_flash", 0.0)) > 0.0:
		st["shield_flash"] = maxf(0.0, float(st.get("shield_flash", 0.0)) - delta)
	if float(st.get("refract_cd", 0.0)) > 0.0:
		st["refract_cd"] = maxf(0.0, float(st.get("refract_cd", 0.0)) - delta)

	# EA CrawlerVehicleLocomotor MaxSpeedDamaged="120%": damaged mobile Crawlers gain +20% retreat speed when HP <= 50%
	if unit.unit_id in ["C4GDI_MCV", "C4GDI_MCV_DEF"]:
		var hp_f: float = float(unit.hp) / maxf(1.0, float(unit.max_hp))
		if hp_f <= 0.50:
			st["damaged_boost"] = true
			if not unit.has_buff("speed"):
				unit.add_buff("speed", 1.2 * BattleClock.NORMAL_SCALE, 0.20, "残血撤退加速")
		elif hp_f > 0.55 and bool(st.get("damaged_boost", false)):
			st["damaged_boost"] = false

	# Zone Trooper & Commando EA passive: Medkits out-of-combat auto-heal (+12/+15 HP/s)
	if unit.unit_id in ["C4GDI_TROOPER", "C4GDI_COMMANDO"] and unit.hp < unit.max_hp:
		if hurt_age >= 3.0:
			var h_rate := 15.0 if unit.unit_id == "C4GDI_COMMANDO" else 12.0
			unit.restore_hp_direct(h_rate * delta)

	# Zone Trooper active jump-jet ballistic flight (JMP1 -> JMP2 -> JMP3 + jetpack flames)
	if unit.special.has("cnc4_jump"):
		var j: Dictionary = unit.special["cnc4_jump"]
		j["age"] = float(j["age"]) + delta
		var dur := maxf(0.25, float(j["dur"]))
		var t := clampf(float(j["age"]) / dur, 0.0, 1.0)
		var start: Vector2 = j["start"]
		var dest: Vector2 = j["end"]
		unit.global_position = start.lerp(dest, t)
		unit.velocity = Vector2.ZERO
		# EA BezierProjectile high-arc jump (peak ~92px)
		var height := sin(t * PI) * 92.0
		unit.special["walker_height"] = height
		j["jet_acc"] = float(j.get("jet_acc", 0.0)) + delta
		if float(j["jet_acc"]) >= 0.05:
			j["jet_acc"] = 0.0
			var layer := Cnc4GdiFx._layer()
			if layer != null:
				layer.spawn_sprite("FXPropaneBlast_6x6_02", unit.global_position, 14.0, 26.0, 0.24, Color(0.42, 0.82, 1.0, 0.92), true, 1.4, 6, 6, 0.0, Vector2(0, 10.0), -height)
				layer.spawn_sprite("FXSmoke4x", unit.global_position, 12.0, 28.0, 0.45, Color(0.76, 0.78, 0.82, 0.42), false, 1.0, 2, 2, randf() * TAU, Vector2.ZERO, -height)
		if t >= 1.0:
			unit.global_position = dest
			unit.special.erase("cnc4_jump")
			unit.special.erase("walker_height")
			Cnc4GdiFx.spawn_repair_pulse(dest, 26.0, Color(0.75, 0.85, 0.95, 0.72))
		unit.queue_redraw()
		return

	# AI auto-cast for enemy/AI C&C4 units (player native Q/E stays under player control; suppressed in perf benchmarks)
	if unit.side != "ally" and not _AUTO_W.benchmark_suppressed():
		_tick_auto(unit, delta)

static func _tick_auto(unit, delta: float) -> void:
	var world = unit._battle_world()
	var delay_rng: Vector2 = preload("res://scripts/world/cnc4_skirmish_ai.gd").unit_ability_delay_range(world, unit.side)
	if delay_rng.x < 0.0:
		return
	var st := _state(unit)
	var gate := float(st.get("auto_gate", 0.45))
	var acc := float(st.get("auto_acc", 0.0)) + delta
	if acc < gate:
		st["auto_acc"] = acc
		return
	st["auto_acc"] = 0.0
	st["auto_gate"] = randf_range(delay_rng.x, maxf(delay_rng.x, delay_rng.y))
	var has_target: bool = AlliedAbilities.alive(unit.attack_target)
	var dist: float = unit.global_position.distance_to(unit.attack_target.global_position) if has_target else 9999.0
	var rng := float(unit.weapon.get("range", 280.0))
	if not Native.legacy():
		match unit.unit_id:
			"C4GDI_WOLF","C4GDI_BULLDOG":
				if not has_target and clip_ammo(unit) < clip_max(unit): use(unit,"allied_cnc4_manual")
				return
			"C4GDI_COMMANDO":
				if has_target and dist <= 150.0 and Native.target_ok(unit,unit.attack_target):
					use(unit,"allied_cnc4_satchel",unit.attack_target.global_position)
					return
			"C4GDI_MASTODON":
				if has_target and dist <= 185.0: use(unit,"allied_cnc4_depth_salvo")
				return
			"C4GDI_SANDSTORM":
				if has_target and not st.get("storm",false): use(unit,"allied_cnc4_storm")
				return
			"C4GDI_TROOPER","C4GDI_REFRACTOR": pass
			_: return
	match unit.unit_id:
		"C4GDI_TROOPER":
			var hurt_age := float(st.get("hurt_age", 99.0))
			if hurt_age < 1.5 or (has_target and dist > rng * 0.9 and dist < rng * 1.8):
				use(unit, "allied_cnc4_sprint")
			elif has_target and dist > rng * 1.15 and dist <= 310.0 and unit.hp >= unit.max_hp * 0.55:
				var approach_pt: Vector2 = unit.attack_target.global_position + unit.attack_target.global_position.direction_to(unit.global_position) * (rng * 0.72)
				use(unit, "allied_cnc4_jump", approach_pt)
		"C4GDI_HUNTER", "C4GDI_STRIKER", "C4GDI_WOLF", "C4GDI_SHOCKWAVE":
			if has_target and dist <= rng * 1.05:
				use(unit, "allied_cnc4_overcharge")
		"C4GDI_BULLDOG", "C4GDI_TALON", "C4GDI_SANDSTORM":
			if has_target and dist <= rng * 1.05 and clip_ammo(unit) <= 1:
				use(unit, "allied_cnc4_reload")
		"C4GDI_COMMANDO":
			if has_target and dist <= 130.0:
				use(unit, "allied_cnc4_c4_blast")
			elif has_target and dist > rng * 1.15 and dist <= 300.0 and unit.hp >= unit.max_hp * 0.55:
				var approach_c: Vector2 = unit.attack_target.global_position + unit.attack_target.global_position.direction_to(unit.global_position) * (rng * 0.65)
				use(unit, "allied_cnc4_jump", approach_c)
		"C4GDI_MAMMOTH":
			if has_target and dist <= 280.0 and (unit.hp < unit.max_hp * 0.85 or float(st.get("hurt_age", 99.0)) < 2.0):
				use(unit, "allied_cnc4_taunt_shield")
		"C4GDI_MASTODON":
			if has_target and dist <= 185.0:
				use(unit, "allied_cnc4_depth_charge")
		"C4GDI_REFRACTOR":
			if has_target and dist <= 260.0 and (unit.hp < unit.max_hp * 0.85 or float(st.get("hurt_age", 99.0)) < 2.0):
				use(unit, "allied_cnc4_refract_shield")
		"C4GDI_TITAN":
			if has_target and dist <= rng * 1.05:
				use(unit, "allied_cnc4_twin_laser")
		"C4GDI_ORCA":
			# EA GDIAircraftA.xml WeaponAiHintInfo:
			# UseKitingBehavior="true" HoldFireWhileKiting="true" ActivateKitingAmmoPercentage="10%" DeactivateKitingAmmoPercentage="50%"
			var cmax := maxi(1, clip_max(unit))
			var ammo := orca_ammo(unit)
			var ammo_pct := float(ammo) / float(cmax)
			if bool(st.get("kiting", false)):
				if ammo_pct >= 0.50:
					st["kiting"] = false
				elif has_target and dist < rng * 1.45 and not unit.has_move_order:
					var away_k: Vector2 = unit.attack_target.global_position.direction_to(unit.global_position)
					if away_k.is_zero_approx():
						away_k = Vector2.RIGHT
					unit.order_move(unit.global_position + away_k * 200.0)
			else:
				if has_target and dist <= rng * 1.05 and ammo <= 1:
					if not use(unit, "allied_cnc4_reload") and ammo_pct <= 0.10:
						st["kiting"] = true
						if not unit.has_move_order:
							var away: Vector2 = unit.attack_target.global_position.direction_to(unit.global_position)
							if away.is_zero_approx():
								away = Vector2.RIGHT
							unit.order_move(unit.global_position + away * 200.0)

static func clip_spec(actor) -> Dictionary:
	if not is_instance_valid(actor):
		return {}
	var w = actor.get("weapon")
	if w is Dictionary:
		var cs = (w as Dictionary).get("cnc4_clip", null)
		if cs is Dictionary and int((cs as Dictionary).get("size", 0)) > 0:
			return cs
	return {}

static func clip_max(actor) -> int:
	var cs := clip_spec(actor)
	if not cs.is_empty():
		return int(cs.get("size", 1))
	if is_instance_valid(actor) and actor is Unit and (actor as Unit).unit_id == "C4GDI_ORCA":
		return ORCA_CLIP_MAX
	return 0

static func clip_ammo(actor) -> int:
	var cmax := clip_max(actor)
	if cmax <= 0:
		return 0
	var st := _state(actor)
	if st.has("clip_ammo"):
		return int(st["clip_ammo"])
	if st.has("orca_ammo"):
		return int(st["orca_ammo"])
	return cmax

static func is_reloading(actor) -> bool:
	if not is_instance_valid(actor):
		return false
	var cs := clip_spec(actor)
	if cs.is_empty():
		return false
	var st := _state(actor)
	return bool(st.get("clip_reloading", false))

static func clip_reload_frac(actor) -> float:
	var cs := clip_spec(actor)
	if cs.is_empty():
		return 0.0
	var st := _state(actor)
	var mode := str(cs.get("reload_mode", "auto"))
	var reload_t := maxf(0.1, float(cs.get("clip_reload_time", 4.0)))
	if mode == "one_at_a_time":
		var cmax := maxi(1, int(cs.get("size", 5)))
		if clip_ammo(actor) >= cmax:
			return 0.0
		var single_t := reload_t / float(cmax)
		return clampf(float(st.get("clip_reload_acc", 0.0)) / single_t, 0.0, 1.0)
	if not bool(st.get("clip_reloading", false)):
		return 0.0
	return clampf(float(st.get("clip_reload_acc", 0.0)) / reload_t, 0.0, 1.0)

static func tick_clip(actor, delta: float) -> void:
	if actor == null:
		return
	var w: Dictionary = actor.weapon if (actor is Unit or actor is Building) else {}
	if w.is_empty() or not w.has("cnc4_clip"):
		return
	var cs := clip_spec(actor)
	if cs.is_empty():
		return
	var st := _state(actor)
	var cmax := maxi(1, int(cs.get("size", 1)))
	var ammo := int(st.get("clip_ammo", cmax))
	var mode := str(cs.get("reload_mode", "auto"))
	var reload_t := maxf(0.1, float(cs.get("clip_reload_time", 4.0)))
	var rate := (2.2 if (actor is Unit and is_active(actor, "allied_cnc4_reload")) else 1.0) * Cnc4Progression.reload_speed_mult(actor)
	if mode == "one_at_a_time":
		if ammo < cmax:
			var single_t := reload_t / float(cmax)
			var racc := float(st.get("clip_reload_acc", 0.0)) + delta * rate
			if racc >= single_t:
				racc -= single_t
				ammo = mini(cmax, ammo + 1)
				st["clip_ammo"] = ammo
				st["orca_ammo"] = ammo
				if ammo >= cmax:
					Ra2Sfx.play_voice(actor.data, "ammo_reloaded", actor.global_position, 180)
				else:
					Ra2Sfx.play_voice(actor.data, "ammo_load", actor.global_position, 180)
				actor.queue_redraw()
			st["clip_reload_acc"] = racc
		else:
			st["clip_ammo"] = ammo
			st["orca_ammo"] = ammo
			st["clip_reload_acc"] = 0.0
	elif mode == "return_to_base":
		if ammo <= 0 or bool(st.get("clip_reloading", false)):
			st["clip_reloading"] = true
			var world = Cnc4Progression.world_of(actor)
			var home = Cnc4Progression.find_crawler(world, actor.side)
			if is_instance_valid(home) and actor is Unit:
				var d_home: float = actor.global_position.distance_to(home.global_position)
				if d_home > 145.0:
					if not actor.has_move_order:
						actor.order_move(home.global_position)
					return
			var racc_rtb := float(st.get("clip_reload_acc", 0.0)) + delta * rate
			if racc_rtb >= reload_t:
				st["clip_ammo"] = cmax
				st["clip_reload_acc"] = 0.0
				st["clip_reloading"] = false
				Ra2Sfx.play_voice(actor.data, "ammo_reloaded", actor.global_position, 180)
				actor.queue_redraw()
			else:
				st["clip_reload_acc"] = racc_rtb
				actor.queue_redraw()
	else:
		if bool(st.get("clip_reloading", false)) or ammo <= 0:
			st["clip_reloading"] = true
			var racc := float(st.get("clip_reload_acc", 0.0)) + delta * rate
			if racc >= reload_t:
				st["clip_ammo"] = cmax
				st["clip_reload_acc"] = 0.0
				st["clip_reloading"] = false
				actor.queue_redraw()
			else:
				st["clip_reload_acc"] = racc
				actor.queue_redraw()

static func orca_ammo(unit) -> int:
	if not is_instance_valid(unit) or unit.unit_id != "C4GDI_ORCA":
		return ORCA_CLIP_MAX
	return clip_ammo(unit)

static func on_actor_shot(actor) -> void:
	if not is_instance_valid(actor):
		return
	var cs := clip_spec(actor)
	if not cs.is_empty():
		var st := _state(actor)
		var cmax := maxi(1, int(cs.get("size", 1)))
		var ammo := maxi(0, int(st.get("clip_ammo", cmax)) - 1)
		st["clip_ammo"] = ammo
		if actor is Unit and (actor as Unit).unit_id == "C4GDI_ORCA":
			st["orca_ammo"] = ammo
		st["clip_reload_acc"] = 0.0
		if ammo <= 0 and str(cs.get("reload_mode", "auto")) != "one_at_a_time":
			st["clip_reloading"] = true
		actor.queue_redraw()
	if actor is Unit and float((actor as Unit).weapon.get("pre_attack_delay", 0.0)) > 0.0:
		actor.special.erase("cnc4_preattack")
		actor.special.erase("cnc4_preattack_ready")

static func on_unit_shot(unit) -> void:
	on_actor_shot(unit)

## Gate called from Unit._try_fire_ready() and Building._fire() for PreAttackDelay & unified C&C4 clip reload
static func prepare_fire(actor, _target) -> bool:
	if not is_instance_valid(actor) or not actor.data.has("cnc4_model"):
		return true
	if actor is Unit and weapons_locked(actor): return false
	if actor is Unit and actor.unit_id == "C4GDI_MCV_SUP" and _target is Unit and _target.is_air_target(): return false
	if actor is Unit and actor.data.has("cnc4_secondary_weapon") and _target is Unit and _target.is_air_target() and not CombatMath.can_hit_air(actor.weapon): return false
	if actor is Unit and (_state(actor).has("manual_remaining") or _state(actor).get("armor_mode",false) or _state(actor).has("repair_elapsed")): return false
	if not Cnc4Progression.crawler_weapon_unlocked(actor):
		return false
	var cs := clip_spec(actor)
	if not cs.is_empty():
		var st := _state(actor)
		# EA GDIAircraftA HoldFireWhileKiting="true": AI Orca holds fire until ammo reloads >= 50%.
		if bool(st.get("kiting", false)):
			var cmax_k := maxi(1, int(cs.get("size", 1)))
			if float(clip_ammo(actor)) / float(cmax_k) >= 0.50:
				st["kiting"] = false
			else:
				return false
		if bool(st.get("clip_reloading", false)) or clip_ammo(actor) <= 0:
			return false
	if actor is Unit and float((actor as Unit).weapon.get("pre_attack_delay", 0.0)) > 0.0:
		var pre_dur := float((actor as Unit).weapon.get("pre_attack_delay", TITAN_PREATTACK)) * float(actor.special.get("cnc4_modifiers",{}).get("PREATTACK_DELAY",1.0))
		if actor.special.get("cnc4_preattack_ready", false):
			actor.special.erase("cnc4_preattack_ready")
			actor.special.erase("cnc4_preattack")
			return true
		if not actor.special.has("cnc4_preattack"):
			actor.special["cnc4_preattack"] = pre_dur
			actor.special["cnc4_preattack_total"] = pre_dur
		return false
	return true

static func is_structure_upgraded(bldg) -> bool:
	if not is_instance_valid(bldg) or not (bldg is Building):
		return false
	var b := bldg as Building
	if not (b.building_id in Cnc4DefenseSystems.UPGRADEABLE_STRUCTURES):
		return false
	return bool(b.special.get("cnc4_reinforced", false)) or bool(b.special.get("cnc4_structure_upgraded", false))

# Only consulted by a C&C4 weapon after native ArmorSet resolution.
const FOREIGN_ARMOR := {
	"AMCV":"crawler", "SMCV":"crawler", "PCV":"crawler", "R3S_MCV":"crawler",
	"GACNST":"crawler", "NACNST":"crawler", "YACNST":"crawler", "R3S_YARD":"crawler",
	"APOC":"heavy", "ZEP":"heavy", "MIND":"heavy", "CARRIER":"heavy",
	"DRED":"heavy", "BSUB":"heavy", "R3APOC":"heavy", "R3FUTURE":"heavy",
	"R3HARBINGER":"heavy",
	"MTNK":"medium_ground", "HTNK":"medium_ground", "LTNK":"medium_ground", "YTNK":"medium_ground",
	"MGTK":"medium_ground", "SREF":"medium_ground", "TNKD":"medium_ground", "TTNK":"medium_ground",
	"HTK":"medium_ground", "HARV":"medium_ground", "CMIN":"medium_ground", "SMIN":"medium_ground",
	"DEST":"medium_ground", "AEGIS":"medium_ground", "SUB":"medium_ground", "HYD":"medium_ground",
	"SAPC":"medium_ground", "YHVR":"medium_ground", "LCRF":"medium_ground", "R3MIRAGE":"medium_ground",
	"R3TESLA":"medium_ground", "R3REAPER":"medium_ground", "R3S_MINER":"medium_ground", "R3S_FROG":"medium_ground",
	"R3S_HAMMER":"medium_ground", "R3S_RAY":"medium_ground", "R3S_SPUT":"medium_ground",
	"ROBO":"medium_ground", "CDEST":"medium_ground", "R3S_BIKE":"light", "DRON":"light", "FV":"light", "DLPH":"light", "SQD":"light",
	"R3S_DRONE":"light", "R3S_SICKLE":"light",
	"GTGCAN":"reinforced", "ATESLA":"reinforced", "TESLA":"reinforced", "YAPSYT":"reinforced",
	"NABNKR":"reinforced", "NATBNK":"reinforced", "GAWALL":"reinforced", "NAWALL":"reinforced",
	"GAFWLL":"reinforced", "R3S_WALL":"reinforced",
}

static func counter_hint(weapon: Dictionary, target) -> String:
	if not weapon.has("cnc4_category"): return ""
	var ratio := combat_chain_mult(weapon,target)
	var mark := "▲ 克制" if ratio > 1.0 else ("▼ 受阻" if ratio < 1.0 else "＝ 普通")
	return "%s · 护甲倍率 %d%%" % [mark,roundi(ratio*100.0)]

## Resolve EA C&C4 GlobalData/Armor.xml armor class (light / medium_ground / medium_air / heavy / crawler / reinforced)
static func armor_class(target) -> String:
	if not is_instance_valid(target):
		return ""
	var td = target.get("data")
	if td is Dictionary and (td as Dictionary).has("cnc4_armor"):
		# EA GDIStructureC/D.xml: <ArmorSet Armor="ReinforcedArmor" Conditions="PLAYER_UPGRADE" />
		if is_structure_upgraded(target):
			return "reinforced"
		return str((td as Dictionary).get("cnc4_armor", "")).to_lower()
	var is_bldg := target is Building
	var is_air := (target is Unit) and (target as Unit).is_air_target()
	var is_inf := (target is Unit) and str((target as Unit).data.get("role", "")) == "infantry"
	var id: String = target.building_id if is_bldg else (target.unit_id if target is Unit else "")
	if FOREIGN_ARMOR.has(id):
		var mapped: String = FOREIGN_ARMOR[id]
		return "medium_air" if is_air and mapped == "medium_ground" else mapped
	var arm := str(target.get("armor")).to_lower()
	if is_bldg:
		return "reinforced" if arm in ["concrete", "reinforced"] else "heavy"
	if is_air:
		return "medium_air"
	if is_inf or arm in ["none", "flak", "light"]:
		return "light"
	if arm in ["medium"]:
		return "medium_ground"
	if arm in ["heavy", "steel"]:
		return "heavy"
	return "medium_ground"

## Default DamageSetting for each EA armor class. UI and actual hits use the same row.
static func combat_chain(weapon: Dictionary, target) -> String:
	var mult := combat_chain_mult(weapon,target)
	if mult > 1.0: return "STRONG"
	if mult < 1.0: return "WEAK"
	return "EQUAL"

static func combat_chain_mult(weapon: Dictionary, target) -> float:
	var category := str(weapon.get("cnc4_category","")).to_upper()
	if category=="MISSILE": category="ROCKET"
	if category.is_empty() or not is_instance_valid(target): return 1.0
	return float(Cnc4Progression.Commander.rules().armor.get(armor_class(target),{}).get(category,1.0))

static func is_strong_counter(weapon: Dictionary, target) -> bool:
	return combat_chain(weapon, target) == "STRONG"

## EA GlobalData/Armor.xml Directional Armor (SideDamageScalar=125%, RearDamageScalar=150%):
## Front (<=45 deg): 1.00x | Side (45..135 deg): 1.25x | Rear (>=135 deg): 1.50x
static func directional_armor_zone(target, source = null, blast_center := Vector2.INF) -> Dictionary:
	if not is_instance_valid(target) or not (target is Unit):
		return {"zone": "front", "mult": 1.0}
	var u := target as Unit
	if not bool(u.data.get("cnc4_directional_armor", false)):
		return {"zone": "front", "mult": 1.0}
	var hit_from := Vector2.INF
	if source is Projectile and is_instance_valid(source):
		var sh = (source as Projectile).shooter()
		if is_instance_valid(sh):
			hit_from = sh.global_position
		else:
			hit_from = (source as Projectile).global_position
	elif is_instance_valid(source) and source is Node2D:
		hit_from = (source as Node2D).global_position
	elif blast_center.is_finite():
		hit_from = blast_center
	if not hit_from.is_finite():
		return {"zone": "front", "mult": 1.0}
	var incoming_vec: Vector2 = hit_from - u.global_position
	if incoming_vec.length_squared() < 4.0:
		return {"zone": "front", "mult": 1.0}
	var rel_ang := absf(angle_difference(u.hull_angle, incoming_vec.angle()))
	if rel_ang >= deg_to_rad(135.0):
		return {"zone": "rear", "mult": 1.50}
	if rel_ang >= deg_to_rad(45.0):
		return {"zone": "side", "mult": 1.25}
	return {"zone": "front", "mult": 1.0}

static func apply_directional_armor(target, damage: float, source = null, blast_center := Vector2.INF) -> float:
	if damage <= 0.0:
		return damage
	var res := directional_armor_zone(target, source, blast_center)
	var mult := float(res.get("mult", 1.0))
	if mult <= 1.001:
		return damage
	var zone := str(res.get("zone", "side"))
	if zone == "rear" and is_instance_valid(target):
		var st := _state(target)
		var now_ms := Time.get_ticks_msec()
		if now_ms - int(st.get("rear_pop_ms", 0)) >= 700:
			st["rear_pop_ms"] = now_ms
			Effects.spawn_text(Effects.hit_position(target) + Vector2(0.0, -float(target.radius) - 18.0), "背击 ×1.5", Color(1.0, 0.72, 0.24, 0.96))
	return damage * mult

## EA Defense Crawler Energy Shield (GDICrawlerA: 600 shield, regens after 4s out of combat)
static func shield_max(actor) -> float:
	if not is_instance_valid(actor):
		return 0.0
	var base := float(actor.data.get("cnc4_shield_max", 0.0))
	if actor is Unit and actor.special.has("cnc4_temp_shield_max"):
		base += float(actor.special.get("cnc4_temp_shield_max", 0.0))
	return base

static func shield_current(actor) -> float:
	if not is_instance_valid(actor):
		return 0.0
	var base_max := float(actor.data.get("cnc4_shield_max", 0.0))
	var total := 0.0
	if base_max > 0.0:
		var st := _state(actor)
		if not st.has("shield_hp"):
			st["shield_hp"] = base_max
		total += clampf(float(st["shield_hp"]), 0.0, base_max)
	if actor is Unit and actor.special.has("cnc4_temp_shield"):
		total += maxf(0.0, float(actor.special.get("cnc4_temp_shield", 0.0)))
	return total

static func shield_frac(actor) -> float:
	var smax := shield_max(actor)
	return clampf(shield_current(actor) / smax, 0.0, 1.0) if smax > 0.0 else 0.0

static func absorb_shield(actor, damage: float) -> float:
	if damage <= 0.0:
		return 0.0
	var rem := damage
	# Absorb from temporary Personal Shields first
	if actor is Unit and actor.special.has("cnc4_temp_shield"):
		var tcur := maxf(0.0, float(actor.special.get("cnc4_temp_shield", 0.0)))
		if tcur > 0.0:
			var tab := minf(tcur, rem)
			actor.special["cnc4_temp_shield"] = tcur - tab
			rem -= tab
			_state(actor)["shield_flash"] = 0.35
			if actor.has_method("queue_redraw"): actor.queue_redraw()
			if rem <= 0.0: return 0.0
	var smax := float(actor.data.get("cnc4_shield_max", 0.0))
	if smax <= 0.0:
		return rem
	var st := _state(actor)
	var cur := clampf(float(st.get("shield_hp", smax)), 0.0, smax)
	st["shield_hit_age"] = 0.0
	if cur <= 0.0:
		return rem
	var absorbed := minf(cur, rem)
	Cnc4Progression.Commander.progress_amount(Cnc4Progression.world_of(actor),actor,null,"ShieldDamageAbsorbedThreshold","DamagedShielAbsorbedAward",absorbed)
	st["shield_hp"] = cur - absorbed
	st["shield_flash"] = 0.35
	if actor.has_method("queue_redraw"):
		actor.queue_redraw()
	return maxf(0.0, rem - absorbed)

static func tick_shield(actor, delta: float) -> void:
	var smax := shield_max(actor)
	if smax <= 0.0:
		return
	var st := _state(actor)
	if not st.has("shield_hp"):
		st["shield_hp"] = smax
	var hit_age := float(st.get("shield_hit_age", 99.0)) + delta
	st["shield_hit_age"] = hit_age
	var flash := maxf(0.0, float(st.get("shield_flash", 0.0)) - delta)
	st["shield_flash"] = flash
	var cur := float(st["shield_hp"])
	if cur < smax and hit_age >= 4.0:
		var regen := float(actor.data.get("cnc4_shield_regen", 30.0))
		st["shield_hp"] = minf(smax, cur + regen * delta)
		if actor.has_method("queue_redraw"):
			actor.queue_redraw()

static func transfer_shield(from_actor, to_actor) -> void:
	if not is_instance_valid(from_actor) or not is_instance_valid(to_actor):
		return
	if shield_max(from_actor) > 0.0 and shield_max(to_actor) > 0.0:
		var frac := shield_frac(from_actor)
		var st := _state(to_actor)
		st["shield_hp"] = shield_max(to_actor) * frac
		st["shield_hit_age"] = float(_state(from_actor).get("shield_hit_age", 99.0))

## EA C&C4 Dodge percentage (Sprint +50%, Titan laser -25%/-50%, Guardian cannon -50%)
static func dodge_chance(target) -> float:
	if not is_instance_valid(target) or not (target is Unit):
		return 0.0
	var d := float(target.special.get("cnc4_modifiers",{}).get("DODGE_PERCENTAGE_ADD",0.0))
	if is_active(target, "allied_cnc4_sprint"):
		d += 0.50
	if target.special.has("cnc4_dodge_debuff_v"):
		d += float(target.special["cnc4_dodge_debuff_v"])
	if target.has_method("buff_value"):
		d += float(target.buff_value("dodge"))
		d -= maxf(target.buff_value("cnc4_gravity"),target.buff_value("cnc4_gravity_aoe"))
	# Sheppard Tank friendly dodge aura (+20% within 240px)
	var world = Cnc4Progression.world_of(target)
	if world != null:
		for ally in world.units:
			if ally != target and AlliedAbilities.alive(ally) and BattleRequest.friendly(ally.side, target.side) and bool(ally.data.get("cnc4_dodge_aura", false)):
				if ally.global_position.distance_squared_to(target.global_position) <= 240.0 * 240.0:
					d += float(ally.data.get("cnc4_dodge_aura", 0.20))
					break
	return d

static func apply_dodge_debuff(target, delta_dodge: float, duration: float) -> void:
	if not is_instance_valid(target) or not (target is Unit):
		return
	var cur := float(target.special.get("cnc4_dodge_debuff_v", 0.0))
	target.special["cnc4_dodge_debuff_v"] = minf(cur, delta_dodge)
	target.special["cnc4_dodge_debuff_t"] = maxf(float(target.special.get("cnc4_dodge_debuff_t", 0.0)), duration)

## EA C&C4 Weapon.xml AccuracyParameters:
## - BaseCannonWeapon: HitModifierWhileMoving="-50%", MissType="OVERSHOOT"
## - BaseRocketWeapon: AccuracyDetailVersusMoving="-50%", MissDistance="50"
## - BaseLaserWeapon:  HitGroundFX="FX_GDILaser_Medium_Miss" (misses against high-dodge targets)
static func roll_hit(shooter, target, weapon: Dictionary, forced_roll := -1.0) -> Dictionary:
	var fx := str(weapon.get("cnc4_fx", ""))
	if fx.is_empty() or not is_instance_valid(target) or not (target is Unit):
		return {"hit": true, "chance": 1.0, "miss_point": Vector2.INF, "miss_type": ""}
	var move_mod := 0.0
	var miss_type := "overshoot"
	if fx in ["trooper_cannon", "rail_rifle", "heavy_cannon", "guardian_cannon", "artillery_cannon", "sonic_blast"]:
		if is_instance_valid(shooter) and shooter is Unit and (shooter as Unit).velocity.length_squared() > 25.0:
			move_mod -= 0.50
		miss_type = "overshoot"
	elif fx == "commando_cannon":
		# EA GDICommandoA.xml: CannonAccuracyParameters explicitly removed (no moving penalty, still respects target dodge)
		miss_type = "overshoot"
	elif fx in ["orca_rocket", "missile_turret", "crawler_rocket"]:
		if (target as Unit).velocity.length_squared() > 25.0:
			move_mod -= 0.50
		miss_type = "scatter"
	elif fx == "commando_rocket":
		# EA GDICommandoA.xml: RocketAccuracyParameters explicitly removed (no moving-target penalty, still respects target dodge)
		miss_type = "scatter"
	elif fx in ["titan_laser", "striker_laser", "refractor_laser"]:
		miss_type = "laser_miss"
	var dodge := dodge_chance(target)
	var accuracy := float(shooter.special.get("cnc4_modifiers",{}).get("HIT_PERCENTAGE_ADD",0.0)) if shooter is Unit or shooter is Building else 0.0
	if shooter is Unit and shooter.buff_value("cnc4_rage") > 0: accuracy -= 0.25
	var chance := clampf(1.0 + accuracy + move_mod - dodge, 0.05, 1.0)
	var r := forced_roll if forced_roll >= 0.0 else randf()
	if r < chance:
		return {"hit": true, "chance": chance, "miss_point": Vector2.INF, "miss_type": ""}
	var origin: Vector2 = shooter.global_position if is_instance_valid(shooter) else target.global_position - Vector2.RIGHT * 120.0
	var dir := origin.direction_to(target.global_position)
	if dir.is_zero_approx():
		dir = Vector2.RIGHT
	var side_vec := dir.orthogonal()
	var sign_f := -1.0 if randf() < 0.5 else 1.0
	var miss_pt: Vector2
	match miss_type:
		"scatter":
			var ang := randf() * TAU
			miss_pt = target.global_position + Vector2.from_angle(ang) * randf_range(48.0, 68.0)
		"laser_miss":
			miss_pt = target.global_position + dir * randf_range(40.0, 64.0) + side_vec * (sign_f * randf_range(16.0, 28.0))
		_:
			miss_pt = target.global_position + dir * randf_range(64.0, 98.0) + side_vec * (sign_f * randf_range(14.0, 28.0))
	return {"hit": false, "chance": chance, "miss_point": miss_pt, "miss_type": miss_type}

## Draw EA C&C4 DRAW_AMMO_BAR (unified for Orca 5-shot, Bulldog/Wolf/Talon/Sandstorm/Mammoth/Mastodon, Missile Turret, Crawlers/MCVs) + Defense Shield bar
static func draw_ammo_bar(actor) -> void:
	if not is_instance_valid(actor) or actor._dead:
		return
	var bar: Rect2 = actor.hp_bar_rect()
	var anchor := Vector2(bar.get_center().x, bar.position.y - 9.0)
	draw_ammo_bar_on(actor, actor, anchor, bar.size.x)

static func draw_ammo_bar_ra3_map(canvas: CanvasItem, actor, screen_pos: Vector2, show_hp: bool) -> void:
	var building := actor is Building
	var offset := (-13.0 if building else -12.0) if show_hp else -4.0
	draw_ammo_bar_on(canvas, actor, screen_pos + Vector2(0.0, offset), 54.0 if building else 40.0)

## Shared screen-space / local-space renderer used by both 2D Unit/Building._draw and Ra3World3DStage._draw_screen_overlay
static func draw_ammo_bar_on(canvas: CanvasItem, actor, anchor: Vector2, shield_w := 44.0) -> void:
	if not is_instance_valid(canvas) or not is_instance_valid(actor) or actor._dead:
		return
	var y_base := anchor.y
	# Defense Crawler energy shield gauge (blue translucent bar)
	var smax := shield_max(actor)
	if smax > 0.0:
		var sf := shield_frac(actor)
		var sy := y_base - 9.0
		canvas.draw_rect(Rect2(anchor.x - shield_w * 0.5 - 1.5, sy - 1.5, shield_w + 3.0, 6.0), Color(0.03, 0.08, 0.16, 0.78))
		canvas.draw_rect(Rect2(anchor.x - shield_w * 0.5, sy, shield_w * sf, 3.0), Color(0.32, 0.78, 1.0, 0.96))
	var cs := clip_spec(actor)
	if cs.is_empty() or not bool(cs.get("draw_bar", true)):
		return
	var total := maxi(1, int(cs.get("size", 1)))
	var ammo := clip_ammo(actor)
	var rfrac := clip_reload_frac(actor)
	if total > 8:
		var bar_w := 40.0
		var bx0 := anchor.x - bar_w * 0.5
		canvas.draw_rect(Rect2(bx0 - 2.0, y_base - 2.0, bar_w + 4.0, 7.0), Color(0.04, 0.07, 0.12, 0.78))
		canvas.draw_rect(Rect2(bx0, y_base, bar_w, 3.5), Color(0.20, 0.28, 0.36, 0.55))
		if ammo > 0:
			canvas.draw_rect(Rect2(bx0, y_base, bar_w * clampf(float(ammo) / float(total), 0.0, 1.0), 3.5), Color(0.28, 0.85, 1.0, 0.96))
		elif rfrac > 0.01:
			canvas.draw_rect(Rect2(bx0, y_base, bar_w * rfrac, 3.5), Color(0.95, 0.75, 0.28, 0.90))
		return
	var cell_w := 7.0 if total <= 4 else 6.0
	var gap := 2.0
	var total_w := float(total) * cell_w + float(total - 1) * gap
	var x0 := anchor.x - total_w * 0.5
	canvas.draw_rect(Rect2(x0 - 2.0, y_base - 2.0, total_w + 4.0, 7.0), Color(0.04, 0.07, 0.12, 0.78))
	for i in total:
		var cx := x0 + float(i) * (cell_w + gap)
		if i < ammo:
			canvas.draw_rect(Rect2(cx, y_base, cell_w, 3.5), Color(0.28, 0.85, 1.0, 0.96))
		else:
			canvas.draw_rect(Rect2(cx, y_base, cell_w, 3.5), Color(0.20, 0.28, 0.36, 0.55))
			if rfrac > 0.01 and (str(cs.get("reload_mode", "auto")) != "one_at_a_time" or i == ammo):
				canvas.draw_rect(Rect2(cx, y_base, cell_w * rfrac, 3.5), Color(0.95, 0.75, 0.28, 0.90))

## EA GDIVehicleAELaser LineDamageNugget (line pierce) + AttributeModifier_GDIVehicleAELaserSlowdown
## Base: 2.0s, SPEED=75% (25% slow), DODGE=-25% | Upgraded/Twin: 3.0s, SPEED=60% (40% slow), DODGE=-50%
static func titan_slow(unit, victim) -> void:
	if not (victim is Unit) or not AlliedAbilities.alive(victim): return
	var upgraded := Cnc4Progression.titan_dual_laser_unlocked(unit)
	var duration := 3.0 if upgraded else 2.0
	victim.add_buff("electric_slow",duration * BattleClock.NORMAL_SCALE,0.40 if upgraded else 0.25,"泰坦激光减速")
	apply_dodge_debuff(victim,-0.50 if upgraded else -0.25,duration)

## EA GDIStructureCWeapon AttributeModifier_GDIStructureCSlowdown (5s 50% seismic slow & -50% dodge)
static func on_guardian_hit(impact_pos: Vector2, shooter_side: String, radius := 48.0) -> void:
	var layer := Cnc4GdiFx._layer()
	if layer != null:
		Cnc4GdiFx.spawn_repair_pulse(impact_pos, 34.0, Color(0.45, 0.78, 1.0, 0.85))
	var host := Effects._host()
	if host == null:
		return
	var world = host.get_parent()
	if world == null or not (world is Battle):
		return
	for u in world.units:
		if not AlliedAbilities.alive(u) or BattleRequest.friendly(u.side, shooter_side):
			continue
		if u.is_air_target() or u.embarked_in != null:
			continue
		if u.global_position.distance_to(impact_pos) <= radius + float(u.radius):
			u.add_buff("electric_slow", 5.0 * BattleClock.NORMAL_SCALE, 0.50, "震荡减速")
			apply_dodge_debuff(u, -0.50, 5.0)

## GDIVehicleAFLaser LineDamageNugget. Primary damage is applied by Unit._fire_shot.
static func damage_laser_line(unit: Unit, primary, end: Vector2, weapon: Dictionary, bonus: Dictionary) -> void:
	var world := unit._battle_world()
	var origin := unit.global_position
	if world == null or origin.is_equal_approx(end):
		return
	var width := float(weapon["line_width"]) * 0.5
	# Snapshot the candidates because a lethal hit can remove an actor from its owner array.
	var victims: Array = world.units + world.buildings
	for victim in victims:
		if victim == primary or not AlliedAbilities.alive(victim) or BattleRequest.friendly(victim.side, unit.side):
			continue
		if victim is Unit and victim.embarked_in != null:
			continue
		# 平面投影相交不等于同一高度。穿透沿用本次开火的目标层。
		var airborne := victim is Unit and (victim as Unit).is_air_target()
		if not (weapon.get("ra2_aa",false) if airborne else weapon.get("ra2_ag",true)): continue
		var intersects := false
		if victim is Building:
			var poly: PackedVector2Array = victim.footprint_poly()
			var start_local: Vector2 = origin - victim.global_position
			var end_local: Vector2 = end - victim.global_position
			intersects = Geometry2D.is_point_in_polygon(start_local, poly) or Geometry2D.is_point_in_polygon(end_local, poly)
			for i in poly.size():
				if intersects:
					break
				var pts := Geometry2D.get_closest_points_between_segments(start_local, end_local, poly[i], poly[(i + 1) % poly.size()])
				intersects = pts[0].distance_squared_to(pts[1]) <= width * width
		else:
			var nearest := Geometry2D.get_closest_point_to_segment(victim.global_position, origin, end)
			intersects = nearest.distance_to(victim.global_position) <= width + float(victim.radius)
		if intersects:
			var amount := CombatMath.with_offense(float(weapon.damage),bonus)
			amount *= combat_chain_mult(weapon, victim) * Cnc4Progression.unit_damage_mult(unit)
			if weapon.get("cnc4_fx") == "titan_laser": titan_slow(unit,victim)
			victim.receive_hit(amount, "laser", bonus, unit, str(weapon.get("ra2_warhead", "")))

static func try_refract(unit, damage: float, attack_type: String, source, warhead: String, bonus: Dictionary) -> bool:
	if damage <= 0.0 or warhead == "GDIRefractorShield" or unit._cd_timer > 0.0 or unit.special.has("cnc4_preattack"): return false
	var attacker = source.shooter() if source is Projectile else source
	if not is_instance_valid(attacker) or not (attacker is Unit or attacker is Building) or not AlliedAbilities.alive(attacker): return false
	if BattleRequest.friendly(unit.side, attacker.side): return false
	var weapon: Dictionary = bonus.get("reference_weapon", {})
	if weapon.is_empty() and not str(bonus.get("impact_weapon","")).is_empty() and str(attacker.weapon.get("ra2_weapon_id","")) == str(bonus.impact_weapon):
		weapon = attacker.weapon
	var kind := str(weapon.get("cnc4_category", attack_type)).to_upper()
	if kind not in ["GUN","BULLET","LASER","CANNON"]: return false
	var incoming: Vector2 = unit.global_position.direction_to(attacker.global_position)
	if Vector2.from_angle(unit.hull_angle).dot(incoming) < cos(PI/4.0): return false
	var active := is_active(unit,"allied_cnc4_refract_shield")
	var crate := bool(unit.special.get("cnc4_crate_upgrade",false))
	if not active and not crate and randf() >= 0.75: return false
	var victims: Array = [attacker]
	if active:
		var world = unit._battle_world()
		if is_instance_valid(world):
			for candidate in world.units + world.buildings:
				if victims.size() >= (4 if crate else 3): break
				if candidate == attacker or not AlliedAbilities.alive(candidate) or BattleRequest.friendly(unit.side,candidate.side): continue
				if candidate is Unit and candidate.embarked_in != null: continue
				if candidate.global_position.distance_squared_to(attacker.global_position) <= 10000.0: victims.append(candidate)
	_state(unit)["shield_flash"] = 0.35
	Cnc4GdiFx.spawn_refract_shield_hit(unit.global_position, incoming)
	for victim in victims:
		var hit: Vector2 = Effects.hit_position(victim)
		victim.receive_hit(damage, attack_type, {}, unit, "GDIRefractorShield")
		Cnc4GdiFx.spawn_refractor_arc(unit.global_position, hit)
	return true

static func on_unit_damaged(unit, final_dmg: float, source = null, warhead_id := "") -> void:
	if final_dmg > 0.0 and is_active(unit, "allied_cnc4_taunt_shield"):
		_state(unit)["shield_flash"] = 0.35
	# Mirror Coat support power: reflect 35% damage back as prism arc
	if final_dmg > 0.0 and warhead_id != "GDIRefractorShield" and unit.special.has("cnc4_mirror_left"):
		var attacker = source.shooter() if source is Projectile else source
		if is_instance_valid(attacker) and (attacker is Unit or attacker is Building) and AlliedAbilities.alive(attacker) and not BattleRequest.friendly(unit.side, attacker.side):
			var st := _state(unit)
			if float(st.get("refract_cd", 0.0)) <= 0.0:
				st["refract_cd"] = 0.45
				attacker.receive_hit(final_dmg * 0.35, "laser", {}, unit, "GDIRefractorShield")
				Cnc4GdiFx.spawn_refractor_arc(unit.global_position, Effects.hit_position(attacker))

## ---- C&C4 New Mechanics: Healer Beams, Paladin Point Defense, Mastodon Sweep + Secondary Rockets, Mammoth Taunt, Cliff Climb ----
static func _has_parasite(target) -> bool:
	if not (target is Unit):
		return false
	return AlliedAbilities.alive(target.special.get("parasite")) or target.special.get("progression_v2", {}).has("hunt_tears")

static func can_cleanse_parasite(unit, target) -> bool:
	return bool(unit.data.get("cnc4_engineer", false)) and _has_parasite(target)

static func can_repair(unit, target) -> bool:
	if not AlliedAbilities.alive(target) or target == unit or not BattleRequest.friendly(target.side, unit.side):
		return false
	var needs_cleanse := can_cleanse_parasite(unit, target)
	if target.hp >= target.max_hp and not needs_cleanse:
		return false
	if target is Unit:
		return (needs_cleanse or target.can_receive_healing()) and target.embarked_in == null and (not target.is_air_target() or unit.weapon.get("ra2_aa", false))
	return target is Building

static func repair_range(unit, target) -> float:
	return float(unit.weapon.get("range", 210.0)) + float(target.radius)

# GDIAircraftD: the emitters cover overlapping 180 degree sectors.
static func _beam_slot(unit,target,used: Array) -> int:
	if unit.unit_id != "C4GDI_ARCHANGEL": return 0
	var angle: float = rad_to_deg(float(unit.hull_angle)-unit.global_position.angle_to_point(target.global_position))
	var best := -1
	var distance := 90.001
	for i in 4:
		if i in used: continue
		var offset := absf(wrapf(angle-45.0-i*90.0,-180.0,180.0))
		if offset < distance:
			distance = offset
			best = i
	if best >= 0: used.append(best)
	return best

static func _repair_one(unit, target, slot: int) -> void:
	var amount := float(unit.weapon.damage)
	if target is Building:
		target.restore_hp_direct(amount * 1.25)
		target.queue_redraw()
	else:
		if bool(unit.data.get("cnc4_engineer", false)):
			preload("res://scripts/units/soviet_advanced.gd").cleanse(target, true)
		target.heal(amount, unit)
	Cnc4GdiFx.fire_unit(unit, target, unit._weapon_muzzle(), slot)

static func _tick_healer_beams(unit, delta: float) -> void:
	var world = unit._battle_world()
	if world == null or unit._stun_timer > 0.0 or unit.embarked_in != null:
		return
	var st := _state(unit)
	var cd := maxf(0.35, float(unit.weapon.get("cooldown", 0.85)))
	var acc := minf(cd, float(st.get("heal_acc", cd)) + delta)
	st["heal_acc"] = acc
	if acc + 0.000001 < cd:
		return
	var used_beams := []
	var max_targets := 4 if unit.unit_id == "C4GDI_ARCHANGEL" else 1
	var arch_mode := str(st.get("arch_mode", "heal")) if unit.unit_id == "C4GDI_ARCHANGEL" else "heal"
	if arch_mode == "buff" or arch_mode == "debuff":
		var rng_m := float(unit.weapon.get("range", 310.0))
		var hits := 0
		for cand in world.units:
			if hits >= max_targets: break
			if cand == unit or not AlliedAbilities.alive(cand) or cand.embarked_in != null: continue
			var is_ally := BattleRequest.friendly(cand.side, unit.side)
			if arch_mode == "buff" and not is_ally: continue
			if arch_mode == "debuff" and is_ally: continue
			if cand.global_position.distance_to(unit.global_position) > rng_m + float(cand.radius): continue
			var emitter := _beam_slot(unit,cand,used_beams)
			if emitter < 0: continue
			var arch_bone: String = Cnc4GdiFx.BONES[unit.unit_id][emitter]
			var arch_orig: Vector2 = unit._ra3_model.bone_world(arch_bone) if (unit._ra3_model != null and unit._ra3_model.has_method("bone_world") and unit._ra3_model.bone_indices.has(arch_bone)) else unit.global_position
			var arch_end: Vector2 = Cnc4GdiFx.beam_endpoint(unit, cand)
			if arch_mode == "buff":
				cand.add_buff("attack", 2.2 * BattleClock.NORMAL_SCALE, 0.25, "大天使增伤光束")
				Cnc4GdiFx.spawn_laser(arch_orig, arch_end, Color(1.0, 0.85, 0.30, 0.92), 5.0, 0.32, "FXGDIHealingBeam", "FXLaserOverlay", unit, arch_bone, emitter, cand)
			else:
				cand.add_buff("cnc4_atk_debuff", 2.2 * BattleClock.NORMAL_SCALE, 0.25, "大天使削弱光束")
				Cnc4GdiFx.spawn_laser(arch_orig, arch_end, Color(0.95, 0.36, 0.88, 0.92), 5.0, 0.32, "FXGDIHealingBeam", "FXLaserOverlay", unit, arch_bone, emitter, cand)
			hits += 1
		if hits > 0:
			st.heal_acc = 0.0
			if not str(unit.weapon.get("report", "")).is_empty():
				Ra2Sfx.play_weapon(unit.weapon, unit.global_position)
		return
	var healed := 0
	var priority = unit.special.get("target") if unit.special.get("action") == "allied_repair" else null
	if can_repair(unit, priority):
		if unit.global_position.distance_to(priority.global_position) > repair_range(unit, priority):
			return
		_repair_one(unit, priority, _beam_slot(unit,priority,used_beams))
		healed += 1
	elif float(st.get("repair_scan", 0.0)) > delta:
		st.repair_scan -= delta
		return
	var up: Vector2 = unit.global_position
	var base_rng: float = float(unit.weapon.get("range", 210.0))
	var friend_sides: Array[String] = [unit.side]
	if world is Battle:
		var teams: Dictionary = BattleRequest.house_teams
		var my_t = teams.get(unit.side)
		if my_t != null:
			for s_name in teams:
				if str(s_name) != unit.side and teams[s_name] == my_t:
					friend_sides.append(str(s_name))
	var cleansed: Array = []
	if bool(unit.data.get("cnc4_engineer", false)) and healed < max_targets:
		var u_lists: Array = []
		if world is Battle:
			for fs in friend_sides: u_lists.append(world._units_for_side(fs))
		else:
			u_lists.append(world.units)
		for ul in u_lists:
			if healed >= max_targets: break
			for cand in ul:
				if cand == unit or cand == priority or not is_instance_valid(cand) or cand._dead or cand.hp <= 0.0: continue
				if cand.special.is_empty(): continue
				var cp: Vector2 = cand.global_position
				var rr: float = base_rng + float(cand.radius)
				if absf(cp.x - up.x) > rr or absf(cp.y - up.y) > rr or up.distance_squared_to(cp) > rr * rr: continue
				if not can_cleanse_parasite(unit, cand) or not can_repair(unit, cand): continue
				var emitter := _beam_slot(unit,cand,used_beams)
				if emitter < 0: continue
				_repair_one(unit,cand,emitter)
				cleansed.append(cand)
				healed += 1
				if healed >= max_targets: break
	if healed < max_targets:
		var groups: Array = []
		if world is Battle:
			for fs in friend_sides: groups.append(world._units_for_side(fs))
			for fs in friend_sides: groups.append(world._buildings_for_side(fs))
		else:
			groups.append(world.units)
			groups.append(world.buildings)
		var is_eng := bool(unit.data.get("cnc4_engineer", false))
		for group in groups:
			if healed >= max_targets: break
			for cand in group:
				if cand == unit or cand == priority or not is_instance_valid(cand) or cand._dead or cand.hp <= 0.0: continue
				if cand.hp >= cand.max_hp and (not is_eng or cand.special.is_empty()): continue
				var cp: Vector2 = cand.global_position
				var rr: float = base_rng + float(cand.radius)
				if absf(cp.x - up.x) > rr or absf(cp.y - up.y) > rr or up.distance_squared_to(cp) > rr * rr: continue
				if not cleansed.is_empty() and cand in cleansed: continue
				if not can_repair(unit, cand): continue
				var emitter := _beam_slot(unit,cand,used_beams)
				if emitter < 0: continue
				_repair_one(unit,cand,emitter)
				healed += 1
				if healed >= max_targets: break
	if healed == 0:
		st.repair_scan = 0.2
		st.erase("healed_recently")
		return
	st.erase("repair_scan")
	st["healed_recently"] = true
	st.heal_acc = 0.0
	if not str(unit.weapon.get("report", "")).is_empty():
		Ra2Sfx.play_weapon(unit.weapon, unit.global_position)

static func _tick_engineer_mine_sweep(unit, delta: float) -> void:
	var world = unit._battle_world()
	if world == null or unit._stun_timer > 0.0 or unit.embarked_in != null:
		return
	var st := _state(unit)
	var acc := float(st.get("mine_sweep_acc", 0.0)) + delta
	if acc < 0.55:
		st["mine_sweep_acc"] = acc
		return
	st["mine_sweep_acc"] = 0.0
	var pstate := Cnc4PlayerPowers._state(world)
	var mines: Array = pstate.get("mines", [])
	for i in range(mines.size() - 1, -1, -1):
		var m: Dictionary = mines[i]
		if BattleRequest.friendly(str(m.get("side", "")), unit.side):
			continue
		var mpos := Cnc4PlayerPowers._v2(m.get("pos", Vector2.ZERO))
		if mpos.distance_to(unit.global_position) <= 250.0:
			mines.remove_at(i)
			var eng_muzzle: Vector2 = unit._ra3_model.bone_world("FXHEALINGBONE") if (unit._ra3_model != null and unit._ra3_model.has_method("bone_world") and unit._ra3_model.bone_indices.has("FXHEALINGBONE")) else unit.global_position
			Cnc4GdiFx.spawn_laser(eng_muzzle, mpos, Color(0.45, 0.94, 1.0, 0.94), 4.0, 0.24, "FXGDILaser", "FXEnergyBeam", unit, "FXHEALINGBONE", 0)
			Cnc4GdiFx.spawn_emp_burst(mpos, 32.0)
			Effects.spawn_text(mpos, "排雷清除", Color(0.55, 0.96, 1.0))
			Ra2Sfx.play("CNC4_C4GDI_ENGINEER_fire", unit.global_position)
			return

static func _tick_point_defense(unit, delta: float) -> void:
	var world = unit._battle_world()
	if world == null or world.projectiles_root == null or unit._stun_timer > 0.0:
		return
	var st := _state(unit)
	if bool(st.get("paladin_pd_off", true)):
		return
	var acc := float(st.get("pd_acc", 0.0)) + delta
	if acc < 0.7:
		st["pd_acc"] = acc
		return
	st["pd_acc"] = 0.7
	var fired := 0
	var mounts = preload("res://scripts/units/cnc4_mounts.gd")
	var used := []
	for p in world.projectiles_root.get_children():
		if not (p is Projectile) or not is_instance_valid(p) or p.is_queued_for_deletion():
			continue
		if BattleRequest.friendly(str(p.owner_side), unit.side):
			continue
		if p._detonated or p.attacker_bonus.get("uninterceptable",false): continue
		if not p.cnc4_visual.get("targetable_missile",p.attack_type in ["missile","rocket"] and not p.ra2_arcing): continue
		if p.global_position.distance_to(unit.global_position) <= 400.0:
			# EA GDIAircraftP.xml ModuleTag_AntiRocketLaserDraw1..4: FXSightLaser x FXEnergyBeam
			var bone := ""
			for slot in mounts.PD:
				if slot[5] in used or not mounts.inside(unit,p,slot): continue
				bone = slot[5]
				used.append(bone)
				mounts.track(unit,slot,p,acc)
				break
			if bone.is_empty(): continue
			var pd_muzzle: Vector2 = mounts.muzzle(unit,bone,unit.global_position)
			var p_lift := maxf(1.6, float(p.presentation_lift(0.0)) / 11.0)
			Cnc4GdiFx.spawn_laser(pd_muzzle, p.global_position, Color(0.65, 0.96, 1.0, 0.98), 5.0, 0.20, "FXSightLaser", "FXEnergyBeam", unit, bone, 0, null, 0.0, p_lift)
			Cnc4GdiFx.spawn_ability_cast_burst(p.global_position, Color(0.55, 0.94, 1.0, 0.9), 18.0)
			Ra2Sfx.play_weapon(unit.weapon, unit.global_position)
			p.queue_free()
			st["pd_acc"] = 0.0
			fired += 1
			if fired == 4: return

## Mastodon EA GDIVehicleLSweepWeapon (4-shot sweeping sonic cannon while moving) + independent dual AA/AG rocket pods
static func trigger_mastodon_sweep(unit, target_pos: Vector2) -> void:
	if not is_instance_valid(unit) or unit.unit_id != "C4GDI_MASTODON":
		return
	var st := _state(unit)
	var dir: Vector2 = unit.global_position.direction_to(target_pos)
	if dir.is_zero_approx(): dir = Vector2.from_angle(unit.hull_angle)
	var side_v := dir.orthogonal()
	var spread := float(unit.weapon.get("cnc4_sweep_spread", 46.0))
	var queue: Array = []
	for i in 3:
		var lane := (-1.0 if i == 0 else (1.0 if i == 1 else 0.0))
		queue.append({"left": 0.22 * float(i + 1), "pos": target_pos + side_v * (lane * spread) + dir * (float(i) * 14.0)})
	st["sweep_queue"] = queue

static func _tick_mastodon_combat(unit, delta: float) -> void:
	var world = unit._battle_world()
	if world == null or world.projectiles_root == null or unit._stun_timer > 0.0:
		return
	var st := _state(unit)
	# 1. Process 4-shot sweep queue
	var q: Array = st.get("sweep_queue", [])
	for i in range(q.size() - 1, -1, -1):
		var item: Dictionary = q[i]
		item["left"] = float(item.get("left", 0.0)) - delta
		if float(item["left"]) <= 0.0:
			q.remove_at(i)
			var pt: Vector2 = item.get("pos", unit.global_position)
			var sw_dmg := float(unit.weapon.get("damage", 115.0)) * 0.55 * Cnc4Progression.unit_damage_mult(unit)
			var sw_aoe := float(unit.weapon.get("aoe", 75.0)) * 0.78
			var sw_w := {
				"name": "GDIVehicleLSweepWeapon",
				"type": "cannon",
				"damage": sw_dmg,
				"aoe": sw_aoe,
				"projectile_speed": float(unit.weapon.get("projectile_speed", 900.0)),
				"cnc4_fx": "sonic_heavy",
				"cnc4_category": "BLAST",
				"impact_sound": str(unit.weapon.get("impact_sound", "")),
			}
			var p := Projectile.new()
			# 补扫射各段的开火表现，并确保弹体从真实炮口骨出发，仍由原队列生成唯一的伤害弹体。
			var barrel := int(unit.special.get("cnc4_barrel", 0)) % 2
			var sw_muzzle: Vector2 = unit._weapon_muzzle(barrel)
			Cnc4GdiFx.fire_unit(unit, null, sw_muzzle, barrel, Vector2.INF, pt)
			p.setup(sw_muzzle, null, sw_w, sw_dmg, {}, unit.side, unit, true)
			p.target_point = pt
			world.projectiles_root.add_child(p)
			Ra2Sfx.play_weapon(unit.weapon, sw_muzzle)

## Mammoth Tank EA GDIVehicleDTauntTargetWeapon: periodic & active taunt laser forcing enemies to target Mammoth
static func apply_taunt(mammoth, victim, duration: float = 2.5) -> void:
	if not AlliedAbilities.alive(mammoth) or not AlliedAbilities.alive(victim) or not (victim is Unit):
		return
	if BattleRequest.friendly(mammoth.side, victim.side) or victim.embarked_in != null or victim.is_air_target():
		return
	victim.special["cnc4_taunt_target"] = mammoth
	victim.special["cnc4_taunt_left"] = maxf(float(victim.special.get("cnc4_taunt_left", 0.0)), duration)
	victim.attack_target = mammoth
	if victim.has_method("order_attack"):
		victim.order_attack(mammoth)
	Cnc4GdiFx.spawn_taunt_laser(mammoth, victim)

static func _tick_mammoth_taunt(unit, delta: float) -> void:
	var world = unit._battle_world()
	if world == null or unit._stun_timer > 0.0:
		return
	var cfg: Dictionary = unit.data.get("cnc4_taunt_laser", {})
	if cfg.is_empty():
		return
	var st := _state(unit)
	var tcd := float(st.get("taunt_laser_cd", 0.0)) - delta
	if tcd > 0.0:
		st["taunt_laser_cd"] = tcd
		return
	var rng := float(cfg.get("range", 250.0))
	var dur := float(cfg.get("duration", 2.5))
	var best = null
	var best_d := rng
	for cand in world.units:
		if not AlliedAbilities.alive(cand) or BattleRequest.friendly(cand.side, unit.side) or cand.is_air_target() or cand.embarked_in != null:
			continue
		if cand.weapon.is_empty(): continue
		var d: float = cand.global_position.distance_to(unit.global_position)
		if d <= best_d and cand.attack_target != unit:
			best_d = d
			best = cand
	if best != null:
		st["taunt_laser_cd"] = float(cfg.get("interval", 2.0))
		apply_taunt(unit, best, dur)

static func tick_taunt_victim(unit, delta: float) -> void:
	if not unit.special.has("cnc4_taunt_left"):
		return
	var left := float(unit.special["cnc4_taunt_left"]) - delta
	var taunter = unit.special.get("cnc4_taunt_target")
	if left <= 0.0 or not AlliedAbilities.alive(taunter):
		unit.special.erase("cnc4_taunt_left")
		unit.special.erase("cnc4_taunt_target")
		return
	unit.special["cnc4_taunt_left"] = left
	if unit.attack_target != taunter:
		unit.attack_target = taunter

static func taunt_override_target(unit):
	if not is_instance_valid(unit) or not unit.special.has("cnc4_taunt_left"):
		return null
	var taunter = unit.special.get("cnc4_taunt_target")
	return taunter if AlliedAbilities.alive(taunter) else null

## Native C&C4 cliff-climbing capability check
static func can_climb_cliffs(unit) -> bool:
	return is_instance_valid(unit) and bool(unit.data.get("cnc4_cliff_climb", false))
