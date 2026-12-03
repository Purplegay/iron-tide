class_name Cnc4PlayerPowers
extends RefCounted
## C&C4 GDI 15 项指挥官支援技能（Player Powers）、离子炮控制中心超武、
## 后备系统重型载具残骸接管（Backup Systems Husk）、斯巴达自动炮塔残骸与 EMP 电磁雷区。
## 全部运行时状态以纯标量/字典存入 Cnc4Progression._root(battle)，天然支持存读档。

const MAX_ENERGY := 100.0
const START_ENERGY := 45.0
const BASE_REGEN := 1.6
const SUPPORT_REGEN := 2.6
const ION_CHARGE_SECONDS := 90.0

const POWERS: Array[Dictionary] = [
	# ---- T1 (5) ----
	{
		"id": "SpecialPower_GDI_ScoutDrone",
		"name": "侦察无人机",
		"short": "侦察",
		"tier": 1,
		"cost": 15.0,
		"cooldown": 25.0,
		"radius": 300.0,
		"duration": 25.0,
		"color": "#4ce6ff",
		"target": "area",
		"cursor": "spy_plane",
		"icon": "res://assets/cnc4/gdi/ui/entitlements/GDI_SP_ReconDrone.png",
		"audio": "CNC4_POWER_SCOUT_DRONE",
		"desc": "部署高空侦察无人机，持续 25 秒揭开半径 300 战争迷雾并侦测隐形单位。",
	},
	{
		"id": "SpecialPower_GDI_RepairZone",
		"name": "维修区域",
		"short": "维修区",
		"tier": 1,
		"cost": 20.0,
		"cooldown": 35.0,
		"radius": 200.0,
		"duration": 12.0,
		"color": "#42eb82",
		"target": "ally",
		"cursor": "power",
		"icon": "res://assets/cnc4/gdi/ui/entitlements/GDI_SP_FieldRepairs.png",
		"audio": "CNC4_POWER_REPAIR_ZONE",
		"desc": "在目标区域建立持续 12 秒的纳米维修场，每秒修复范围内友军单位与建筑 26 点生命。",
	},
	{
		"id": "SpecialPower_GDI_Restoration",
		"name": "状态重启",
		"short": "重启",
		"tier": 1,
		"cost": 20.0,
		"cooldown": 35.0,
		"radius": 140.0,
		"duration": 1.0,
		"color": "#52ffb8",
		"target": "ally",
		"cursor": "chrono",
		"icon": "res://assets/cnc4/gdi/ui/entitlements/GDI_SP_StatusReboot.png",
		"audio": "CNC4_POWER_RESTORATION",
		"desc": "瞬间恢复半径 140 内友军 45% 生命值并清除 EMP 瘫痪、减速与嘲讽等全部负面状态。",
	},
	{
		"id": "SpecialPower_GDI_EnhanceConstruction",
		"name": "强化建造",
		"short": "强建",
		"tier": 1,
		"cost": 20.0,
		"cooldown": 40.0,
		"radius": 220.0,
		"duration": 20.0,
		"color": "#ffd44d",
		"target": "ally_bld",
		"cursor": "power",
		"icon": "res://assets/cnc4/gdi/ui/entitlements/GDI_SP_AcceleratedConstruction.png",
		"audio": "CNC4_POWER_ENHANCE_CONSTRUCTION",
		"desc": "强化半径 220 内己方爬行者与建筑 20 秒：大幅修复耐久、提供 30% 减伤与额外补给效率。",
	},
	{
		"id": "SpecialPower_GDI_RapidFire",
		"name": "火力过载",
		"short": "过载",
		"tier": 1,
		"cost": 25.0,
		"cooldown": 45.0,
		"radius": 170.0,
		"duration": 12.0,
		"color": "#ff993b",
		"target": "ally_unit",
		"cursor": "iron",
		"icon": "res://assets/cnc4/gdi/ui/entitlements/GDI_SP_Overkill.png",
		"audio": "CNC4_POWER_RAPID_FIRE",
		"desc": "激活半径 170 内全部友军过载火控 12 秒：攻击力 +25%、射速显著加快。",
	},
	# ---- T2 (6) ----
	{
		"id": "SpecialPower_GDI_EngineerElite",
		"name": "精英工程师空投",
		"short": "工兵空投",
		"tier": 2,
		"cost": 30.0,
		"cooldown": 50.0,
		"radius": 70.0,
		"duration": 1.0,
		"color": "#5cd6ff",
		"target": "drop",
		"cursor": "para_drop",
		"icon": "res://assets/cnc4/gdi/ui/entitlements/GDI_SP_TechSupport.png",
		"audio": "CNC4_POWER_ENGINEER_ELITE",
		"desc": "轨道空投 1 名 3 星满级精英 GDI 工程师直达前线，可立即修复友军或抢占重型载具残骸。",
	},
	{
		"id": "SpecialPower_GDI_EMPMineDrop",
		"name": "EMP 地雷空投",
		"short": "EMP 雷",
		"tier": 2,
		"cost": 30.0,
		"cooldown": 50.0,
		"radius": 110.0,
		"duration": 45.0,
		"color": "#4cb8ff",
		"target": "enemy",
		"cursor": "para_drop",
		"icon": "res://assets/cnc4/gdi/ui/entitlements/GDI_SP_EMPMineDrop.png",
		"audio": "CNC4_POWER_EMP_MINE_DROP",
		"desc": "在目标区投放 5 枚电磁脉冲地雷，敌军触发后造成 85 伤害并 EMP 瘫痪 4 秒。",
	},
	{
		"id": "SpecialPower_GDI_PersonalShields",
		"name": "单兵能量护盾",
		"short": "单兵盾",
		"tier": 2,
		"cost": 35.0,
		"cooldown": 55.0,
		"radius": 300.0,
		"duration": 15.0,
		"color": "#4dcfff",
		"target": "ally_unit",
		"cursor": "chrono",
		"icon": "res://assets/cnc4/gdi/ui/entitlements/GDI_SP_PointDefenceShields.png",
		"audio": "CNC4_POWER_PERSONAL_SHIELDS",
		"desc": "为半径 300 内所有友军套上持续 15 秒的 260 点高能偏转护盾。",
	},
	{
		"id": "SpecialPower_GDI_SupplyDrop",
		"name": "轨道补给空投",
		"short": "补给箱",
		"tier": 2,
		"cost": 35.0,
		"cooldown": 55.0,
		"radius": 90.0,
		"duration": 1.0,
		"color": "#5cff85",
		"target": "ally_unit",
		"cursor": "para_drop",
		"icon": "res://assets/cnc4/gdi/ui/entitlements/GDI_SP_SupplyDrop.png",
		"audio": "CNC4_POWER_SUPPLY_DROP",
		"desc": "向目标点空投 2 个 GDI 强化装备箱与战地补给，拾取即刻回血、晋升强化并获得资金补给。",
	},
	{
		"id": "SpecialPower_GDI_MirrorCoat",
		"name": "镜面反射涂层",
		"short": "镜面甲",
		"tier": 2,
		"cost": 35.0,
		"cooldown": 55.0,
		"radius": 200.0,
		"duration": 12.0,
		"color": "#7ef2ff",
		"target": "ally_unit",
		"cursor": "chrono",
		"icon": "res://assets/cnc4/gdi/ui/entitlements/GDI_SP_MirrorCoat.png",
		"audio": "CNC4_POWER_MIRROR_COAT",
		"desc": "为半径 200 内友军覆上 12 秒镜面反射涂层：减伤 35% 并将 35% 来袭火力以棱镜激光反弹给攻击者。",
	},
	{
		"id": "SpecialPower_GDI_MassPromotion",
		"name": "群体晋升",
		"short": "群晋升",
		"tier": 2,
		"cost": 40.0,
		"cooldown": 65.0,
		"radius": 300.0,
		"duration": 1.0,
		"color": "#ffe252",
		"target": "ally_unit",
		"cursor": "power",
		"icon": "res://assets/cnc4/gdi/ui/entitlements/GDI_SP_BattleHardening.png",
		"audio": "CNC4_POWER_MASS_PROMOTION",
		"desc": "立即将半径 300 内全部己方作战单位提升 1 级老兵/精英星级并回复 25% 生命。",
	},
	# ---- T3 (4) ----
	{
		"id": "SpecialPower_GDI_Resonance",
		"name": "声波共鸣场",
		"short": "声波场",
		"tier": 3,
		"cost": 45.0,
		"cooldown": 70.0,
		"radius": 200.0,
		"duration": 10.0,
		"color": "#64b0ff",
		"target": "both",
		"cursor": "power",
		"icon": "res://assets/cnc4/gdi/ui/entitlements/GDI_SP_DisplacementField.png",
		"audio": "CNC4_POWER_RESONANCE",
		"desc": "在目标区激活持续 10 秒的声波共鸣场：友军攻防 +20%，敌军持续承受声波震荡伤害并减速 40%。",
	},
	{
		"id": "SpecialPower_GDI_SonicArtillery",
		"name": "声波火炮轰炸",
		"short": "声波炮",
		"tier": 3,
		"cost": 50.0,
		"cooldown": 75.0,
		"radius": 250.0,
		"duration": 4.0,
		"color": "#ff7840",
		"target": "enemy",
		"cursor": "nuke",
		"icon": "res://assets/cnc4/gdi/ui/entitlements/GDI_SP_SonicArtillery.png",
		"audio": "CNC4_POWER_SONIC_ARTILLERY",
		"desc": "呼叫远程声波火炮对半径 250 区域连续轰击 5 发高爆声波炮弹，重创敌方装甲与防御工事。",
	},
	{
		"id": "SpecialPower_GDI_FirehawkStrike",
		"name": "火鹰编队空袭",
		"short": "火鹰袭",
		"tier": 3,
		"cost": 55.0,
		"cooldown": 80.0,
		"radius": 175.0,
		"duration": 3.0,
		"color": "#ff6a33",
		"target": "enemy",
		"cursor": "boris_airstrike",
		"icon": "res://assets/cnc4/gdi/ui/entitlements/GDI_SP_FireHawkAirstrike.png",
		"audio": "CNC4_POWER_FIREHAWK_STRIKE",
		"desc": "召唤 3 波火鹰轰炸编队超音速掠过目标区投掷重型航弹，毁灭性清除密集敌阵。",
	},
	{
		"id": "SpecialPower_GDI_SeismicDisturbance",
		"name": "地震冲击波",
		"short": "地震波",
		"tier": 3,
		"cost": 60.0,
		"cooldown": 90.0,
		"radius": 480.0,
		"duration": 4.5,
		"color": "#ff522b",
		"target": "enemy",
		"cursor": "nuke",
		"icon": "res://assets/cnc4/gdi/ui/entitlements/GDI_SP_SeismicDisturbance.png",
		"audio": "CNC4_POWER_SEISMIC_DISTURBANCE",
		"desc": "引爆半径 480 超大范围连续 3 波地震冲击，对范围内全部地面敌军与建筑造成巨额爆破与强力减速。",
	},
]

const ION_SPEC := {
	"id": "SpecialPower_GDI_IonCannon",
	"name": "轨道离子炮打击",
	"short": "离子炮",
	"tier": 3,
	"cost": 0.0,
	"cooldown": ION_CHARGE_SECONDS,
	"radius": 240.0,
	"duration": 2.4,
	"color": "#5cf2ff",
	"target": "enemy",
	"cursor": "nuke",
	"icon": "res://assets/cnc4/gdi/C4GDI_ION_CANNON/button.png",
	"audio": "CNC4_ION_CANNON_FIRE",
	"desc": "离子炮控制中心终极武器：2.4 秒轨道聚焦后降下毁灭性离子光柱，对半径 240 内敌军与建筑造成 1200 点毁灭伤害。",
}

static var _by_id: Dictionary = {}

static func has_active_overlay(battle) -> bool:
	if battle == null:
		return false
	var st := _state(battle)
	return not (st.get("zones", []) as Array).is_empty() \
		or not (st.get("strikes", []) as Array).is_empty() \
		or not (st.get("mines", []) as Array).is_empty() \
		or not (st.get("husks", []) as Array).is_empty() \
		or not (st.get("spartan_turrets", []) as Array).is_empty()

static func preview_sub_points(power_id: String, center: Vector2) -> Array[Dictionary]:
	var sp := spec_of(power_id)
	var rad := float(sp.get("radius", 160.0))
	var out: Array[Dictionary] = []
	match power_id:
		"SpecialPower_GDI_EMPMineDrop":
			for i in 5:
				var ang := float(i) * TAU / 5.0
				var r := 0.0 if i == 0 else rad * 0.58
				out.append({"pos": center + Vector2.from_angle(ang) * r, "radius": 34.0})
		"SpecialPower_GDI_SupplyDrop":
			for i in 2:
				var offset := Vector2(-38.0 + float(i) * 76.0, 0.0)
				out.append({"pos": center + offset, "radius": 36.0})
		"SpecialPower_GDI_SonicArtillery":
			for i in 5:
				var ang := float(i) * TAU / 5.0
				var off := Vector2.ZERO if i == 0 else Vector2.from_angle(ang) * (rad * 0.45)
				out.append({"pos": center + off, "radius": 115.0})
		"SpecialPower_GDI_FirehawkStrike":
			for i in 3:
				var off := Vector2(-75.0 + float(i) * 75.0, -25.0 + float(i) * 25.0)
				out.append({"pos": center + off, "radius": 120.0})
	return out

static func spec_of(power_id: String) -> Dictionary:
	if power_id == ION_SPEC.id:
		return ION_SPEC
	if _by_id.is_empty():
		for row in POWERS:
			_by_id[str(row.id)] = row
	return _by_id.get(power_id, {})

static func _state(battle) -> Dictionary:
	var root := Cnc4Progression._root(battle)
	if not root.has("powers") or not (root["powers"] is Dictionary):
		root["powers"] = {
			"sides": {},
			"zones": [],
			"strikes": [],
			"mines": [],
			"husks": [],
			"spartan_turrets": [],
			"next_uid": 1,
		}
	return root["powers"]

static func _next_uid(battle) -> int:
	var st := _state(battle)
	var id := int(st.get("next_uid", 1))
	st["next_uid"] = id + 1
	return id

static func side_state(battle, side: String = "ally") -> Dictionary:
	var st := _state(battle)
	var sides: Dictionary = st.get_or_add("sides", {})
	if not sides.has(side) or not (sides[side] is Dictionary):
		sides[side] = {
			"energy": START_ENERGY,
			"cds": {},
			"ion_cd": ION_CHARGE_SECONDS * 0.5,
			"ai_cd": 10.0,
		}
	return sides[side]

static func energy(battle, side: String = "ally") -> float:
	if battle == null:
		return 0.0
	return float(side_state(battle, side).get("energy", START_ENERGY))

static func cooldown_left(battle, side: String, power_id: String) -> float:
	if battle == null:
		return 0.0
	var ss := side_state(battle, side)
	if power_id == ION_SPEC.id:
		return maxf(0.0, float(ss.get("ion_cd", 0.0)))
	var cds: Dictionary = ss.get("cds", {})
	return maxf(0.0, float(cds.get(power_id, 0.0)))

static func is_ion_source(b, side: String) -> bool:
	return AlliedAbilities.alive(b) and b.side == side and b.building_id == "C4GDI_ION_CANNON" and not b.under_construction and not b.is_cnc4_unpacking()

static func has_ion_cannon(battle, side: String) -> bool:
	if battle == null:
		return false
	for b in battle.buildings:
		if is_ion_source(b, side):
			return true
	return false

static func is_power_unlocked(battle, side: String, power_id: String) -> bool:
	if power_id == ION_SPEC.id:
		return has_ion_cannon(battle, side)
	if side != "ally":
		return true
	if bool(BattleRequest.skirmish_config.get("cnc4_unlock_all_powers", false)):
		return true
	# Look up commander entitlement; auto-unlocks by GDI commander level
	var rules: Dictionary = Cnc4Progression.Commander.rules()
	for eid: String in rules.get("entitlements", {}):
		var row: Dictionary = rules.entitlements[eid]
		if str(row.get("faction", "")) == "GDI" and str(row.get("asset", "")) == power_id:
			return Cnc4Progression.Commander.owned(eid)
	return true

static func cast_reason(battle, side: String, power_id: String) -> String:
	if battle == null or battle.ended:
		return "战场未就绪"
	var sp := spec_of(power_id)
	if sp.is_empty():
		return "未知支援技能"
	if power_id == ION_SPEC.id:
		if not has_ion_cannon(battle, side):
			return "需要建造离子炮控制中心"
		var icd := cooldown_left(battle, side, power_id)
		if icd > 0.05:
			return "离子炮充能中（剩余 %ds）" % int(ceil(icd))
		return ""
	if not battle.has_gdi_crawler(side):
		return "需要己方爬行者存活"
	if power_id == "SpecialPower_GDI_EngineerElite":
		var cp_reason := Cnc4Progression.Points.reason(battle, side, "C4GDI_ENGINEER")
		if not cp_reason.is_empty(): return cp_reason
	var need_tier := int(sp.get("tier", 1))
	if Cnc4Progression.tech_tier(battle, side) < need_tier:
		return "需要升至 T%d 科技" % need_tier
	if not is_power_unlocked(battle, side, power_id):
		var rules: Dictionary = Cnc4Progression.Commander.rules()
		var req_lv := 1
		for eid: String in rules.get("entitlements", {}):
			var row: Dictionary = rules.entitlements[eid]
			if str(row.get("faction", "")) == "GDI" and str(row.get("asset", "")) == power_id:
				req_lv = int(row.get("level", 1))
				break
		return "需要 GDI 指挥官达到 Lv.%d 自动激活" % req_lv
	var cd := cooldown_left(battle, side, power_id)
	if cd > 0.05:
		return "冷却中（剩余 %ds）" % int(ceil(cd))
	var cost := float(sp.get("cost", 20.0))
	if energy(battle, side) + 0.01 < cost:
		return "支援能量不足（需要 %d，当前 %d）" % [int(cost), int(floor(energy(battle, side)))]
	return ""

static func cast(battle, side: String, power_id: String, point: Vector2) -> bool:
	if battle == null or not point.is_finite():
		return false
	if not cast_reason(battle, side, power_id).is_empty():
		return false
	var sp := spec_of(power_id)
	var ss := side_state(battle, side)
	if power_id == ION_SPEC.id:
		ss["ion_cd"] = ION_CHARGE_SECONDS
	else:
		ss["energy"] = maxf(0.0, float(ss.get("energy", 0.0)) - float(sp.get("cost", 0.0)))
		var cds: Dictionary = ss.get_or_add("cds", {})
		cds[power_id] = float(sp.get("cooldown", 30.0))
	var audio_key := str(sp.get("audio", ""))
	if not audio_key.is_empty():
		Ra2Sfx.play(audio_key, point)
	var rad := float(sp.get("radius", 180.0))
	var dur := float(sp.get("duration", 10.0))
	var st := _state(battle)
	var zones: Array = st.get_or_add("zones", [])
	var strikes: Array = st.get_or_add("strikes", [])

	match power_id:
		"SpecialPower_GDI_ScoutDrone":
			zones.append({"uid": _next_uid(battle), "kind": "scout", "side": side, "pos": point, "radius": rad, "left": dur, "total": dur, "acc": 0.0})
			Cnc4GdiFx.spawn_repair_pulse(point, rad, Color(0.35, 0.90, 1.0, 0.92))
		"SpecialPower_GDI_RepairZone":
			zones.append({"uid": _next_uid(battle), "kind": "repair", "side": side, "pos": point, "radius": rad, "left": dur, "total": dur, "acc": 0.0})
			Cnc4GdiFx.spawn_heal_pulse(point, rad, true)
		"SpecialPower_GDI_Restoration":
			for u in battle.units:
				if AlliedAbilities.alive(u) and BattleRequest.friendly(u.side, side) and u.embarked_in == null and u.global_position.distance_to(point) <= rad + float(u.radius):
					u.heal(float(u.max_hp) * 0.45)
					u._stun_timer = 0.0
					u.special.erase("cnc4_taunt_target")
					u.special.erase("cnc4_taunt_left")
					u.special.erase("cnc4_dodge_debuff_t")
					u.special.erase("cnc4_dodge_debuff_v")
					u.buffs = u.buffs.filter(func(b): return not str(b.get("kind", "")) in ["electric_slow", "leizhu_slow_20", "leizhu_slow_25", "leizhu_slow_30", "leizhu_slow_35"])
					u._recompute_bonuses()
			for b in battle.buildings:
				if AlliedAbilities.alive(b) and BattleRequest.friendly(b.side, side) and b.global_position.distance_to(point) <= rad + float(b.radius):
					b.restore_hp_direct(float(b.max_hp) * 0.35)
					b.queue_redraw()
			Cnc4GdiFx.spawn_heal_pulse(point, rad, true)
			Effects.spawn_text(point, "状态重启 · 净化回血", Color(0.42, 1.0, 0.72))
		"SpecialPower_GDI_EnhanceConstruction":
			zones.append({"uid": _next_uid(battle), "kind": "enhance", "side": side, "pos": point, "radius": rad, "left": dur, "total": dur, "acc": 0.0})
			for b in battle.buildings:
				if AlliedAbilities.alive(b) and BattleRequest.friendly(b.side, side) and b.global_position.distance_to(point) <= rad + float(b.radius):
					b.restore_hp_direct(float(b.max_hp) * 0.25)
					b.special["cnc4_enhanced_left"] = dur
					b.queue_redraw()
			Cnc4GdiFx.spawn_repair_pulse(point, rad, Color(0.95, 0.82, 0.32, 0.92))
		"SpecialPower_GDI_RapidFire":
			for u in battle.units:
				if AlliedAbilities.alive(u) and BattleRequest.friendly(u.side, side) and u.embarked_in == null and u.global_position.distance_to(point) <= rad + float(u.radius):
					u.add_buff("attack", dur * BattleClock.NORMAL_SCALE, 0.25, "火力过载")
					u.special["cnc4_rapid_left"] = dur
			Cnc4GdiFx.spawn_ability_cast_burst(point, Color(1.0, 0.56, 0.24, 0.95), rad * 0.55)
			Effects.spawn_text(point, "火力过载 +25%", Color(1.0, 0.72, 0.34))
		"SpecialPower_GDI_EngineerElite":
			var drop_pt := point
			if battle.path_service != null:
				drop_pt = battle.path_service.nearest_reachable(point, point)
			if not drop_pt.is_finite():
				drop_pt = point
			var eng = battle.spawn_unit("C4GDI_ENGINEER", side, drop_pt)
			if is_instance_valid(eng):
				eng._grant_veteran(2, false)
				if side == "ally":
					Ra2Sfx.play_voice(eng.data, "created", drop_pt, 150)
			Cnc4GdiFx.spawn_orbital_drop_beam(drop_pt, Color(0.45, 0.88, 1.0, 0.96), 68.0)
			Effects.spawn_text(drop_pt, "精英工程师空投", Color(0.55, 0.92, 1.0))
		"SpecialPower_GDI_EMPMineDrop":
			deploy_mines(battle, side, point, 5, 85.0, 4.0, rad)
			Cnc4GdiFx.spawn_orbital_drop_beam(point, Color(0.38, 0.84, 1.0, 0.92), rad * 0.7)
			Effects.spawn_text(point, "EMP 电磁雷区", Color(0.45, 0.85, 1.0))
		"SpecialPower_GDI_PersonalShields":
			for u in battle.units:
				if AlliedAbilities.alive(u) and BattleRequest.friendly(u.side, side) and u.embarked_in == null and u.global_position.distance_to(point) <= rad + float(u.radius):
					u.special["cnc4_temp_shield"] = 260.0
					u.special["cnc4_temp_shield_max"] = 260.0
					u.special["cnc4_temp_shield_left"] = dur
					u.queue_redraw()
			Cnc4GdiFx.spawn_repair_pulse(point, rad, Color(0.32, 0.82, 1.0, 0.95))
			Effects.spawn_text(point, "单兵能量护盾 +260", Color(0.42, 0.88, 1.0))
		"SpecialPower_GDI_SupplyDrop":
			for i in 2:
				var offset := Vector2(-38.0 + float(i) * 76.0, 0.0)
				var spt := point + offset
				for u in battle.units:
					if AlliedAbilities.alive(u) and BattleRequest.friendly(u.side, side) and u.embarked_in == null and u.global_position.distance_to(spt) <= 130.0:
						u.heal(float(u.max_hp) * 0.40)
						u.special["cnc4_crate_upgrade"] = true
						u.add_buff("attack", 20.0 * BattleClock.NORMAL_SCALE, 0.15, "补给强化")
				Cnc4GdiFx.spawn_orbital_drop_beam(spt, Color(0.45, 1.0, 0.55, 0.95), 54.0)
			battle.credit_income(side, 350.0)
			Effects.spawn_text(point, "轨道补给空投 +$350", Color(0.45, 1.0, 0.62))
		"SpecialPower_GDI_MirrorCoat":
			for u in battle.units:
				if AlliedAbilities.alive(u) and BattleRequest.friendly(u.side, side) and u.embarked_in == null and u.global_position.distance_to(point) <= rad + float(u.radius):
					u.special["cnc4_mirror_left"] = dur
					u.add_buff("defense", dur * BattleClock.NORMAL_SCALE, 0.35, "镜面反射")
			Cnc4GdiFx.spawn_refract_shield_burst(point)
			Effects.spawn_text(point, "镜面反射涂层", Color(0.55, 0.95, 1.0))
		"SpecialPower_GDI_MassPromotion":
			var promoted := 0
			for u in battle.units:
				if AlliedAbilities.alive(u) and BattleRequest.friendly(u.side, side) and u.embarked_in == null and u.global_position.distance_to(point) <= rad + float(u.radius):
					if u.veteran_level < 2:
						u._grant_veteran(u.veteran_level + 1, side == "ally")
					u.heal(float(u.max_hp) * 0.25)
					promoted += 1
			Cnc4GdiFx.spawn_ability_cast_burst(point, Color(1.0, 0.88, 0.32, 0.96), rad * 0.55)
			Effects.spawn_text(point, "群体晋升 ×%d" % maxi(1, promoted), Color(1.0, 0.90, 0.38))
		"SpecialPower_GDI_Resonance":
			zones.append({"uid": _next_uid(battle), "kind": "resonance", "side": side, "pos": point, "radius": rad, "left": dur, "total": dur, "acc": 0.0})
			Cnc4GdiFx.spawn_repair_pulse(point, rad, Color(0.32, 0.72, 1.0, 0.95))
		"SpecialPower_GDI_SonicArtillery":
			for i in 5:
				var ang := float(i) * TAU / 5.0
				var off := Vector2.ZERO if i == 0 else Vector2.from_angle(ang) * (rad * 0.45)
				strikes.append({"uid": _next_uid(battle), "kind": "sonic_shell", "side": side, "pos": point + off, "radius": 115.0, "damage": 180.0, "left": 0.65 + float(i) * 0.62, "total": 0.65 + float(i) * 0.62})
			Effects.spawn_text(point, "声波火炮锁定！", Color(0.45, 0.82, 1.0))
		"SpecialPower_GDI_FirehawkStrike":
			for i in 3:
				var off := Vector2(-75.0 + float(i) * 75.0, -25.0 + float(i) * 25.0)
				strikes.append({"uid": _next_uid(battle), "kind": "firehawk_bomb", "side": side, "pos": point + off, "radius": 120.0, "damage": 240.0, "left": 0.85 + float(i) * 0.52, "total": 0.85 + float(i) * 0.52})
			Cnc4GdiFx.spawn_airstrike_flyby(point, 3)
			Effects.spawn_text(point, "火鹰编队空袭！", Color(1.0, 0.68, 0.28))
		"SpecialPower_GDI_SeismicDisturbance":
			for i in 3:
				strikes.append({"uid": _next_uid(battle), "kind": "seismic", "side": side, "pos": point, "radius": rad, "damage": 175.0, "left": 0.80 + float(i) * 1.15, "total": 0.80 + float(i) * 1.15})
			Effects.spawn_text(point, "地震冲击波预警！", Color(1.0, 0.55, 0.24))
		"SpecialPower_GDI_IonCannon":
			strikes.append({"uid": _next_uid(battle), "kind": "ion_cannon", "side": side, "pos": point, "radius": rad, "damage": 1200.0, "left": ION_SPEC.duration, "total": ION_SPEC.duration})
			Effects.spawn_text(point, "警告：轨道离子炮锁定！", Color(0.42, 0.92, 1.0))
			if side == "ally":
				Events.emit_message("轨道离子炮已锁定目标坐标，2.4 秒后降下毁灭光柱！", Color(0.42, 0.92, 1.0))
	return true

static func deploy_mines(battle, side: String, center: Vector2, count: int, damage: float, emp_sec: float, spread: float = 85.0) -> void:
	if battle == null:
		return
	var st := _state(battle)
	var mines: Array = st.get_or_add("mines", [])
	for i in count:
		var ang := float(i) * TAU / float(maxi(1, count))
		var r := 0.0 if (count == 1 or i == 0) else spread * 0.58
		var pos := center + Vector2.from_angle(ang) * r
		mines.append({
			"uid": _next_uid(battle),
			"side": side,
			"pos": pos,
			"radius": 52.0,
			"damage": damage,
			"emp": emp_sec,
			"left": 60.0,
		})
	Cnc4GdiFx.spawn_repair_pulse(center, spread, Color(0.38, 0.80, 1.0, 0.88))

## Spawn Backup Systems Husk (Mammoth / Mastodon / Rhino) or Spartan Auto-Turret on death
static func on_unit_killed(battle, unit) -> void:
	if battle == null or not is_instance_valid(unit) or not unit.data.has("cnc4_model"):
		return
	if bool(unit.special.get("cnc4_suicided", false)):
		return
	var st := _state(battle)
	if bool(unit.data.get("cnc4_spartan_turret", false)):
		var turrets: Array = st.get_or_add("spartan_turrets", [])
		turrets.append({
			"uid": _next_uid(battle),
			"side": unit.side,
			"pos": unit.global_position,
			"angle": unit.hull_angle,
			"hp": 320.0,
			"max_hp": 320.0,
			"range": 290.0,
			"damage": 52.0,
			"cd": 0.4,
			"left": 45.0,
		})
		Effects.spawn_text(unit.global_position, "斯巴达自动炮塔展开", Color(0.55, 0.88, 1.0))
		return
	if bool(unit.data.get("cnc4_spawns_husk", false)):
		var husks: Array = st.get_or_add("husks", [])
		var max_h := maxf(260.0, float(unit.max_hp) * 0.28)
		husks.append({
			"uid": _next_uid(battle),
			"unit_id": unit.unit_id,
			"name": str(unit.data.get("name", unit.unit_id)),
			"orig_side": unit.side,
			"pos": unit.global_position,
			"angle": unit.hull_angle,
			"radius": float(unit.radius),
			"hp": max_h,
			"max_hp": max_h,
			"capture_side": "",
			"capture_prog": 0.0,
			"left": 38.0,
		})
		Effects.spawn_text(unit.global_position, "残骸可被工程师接管", Color(0.96, 0.84, 0.36))

static func husks_of(battle) -> Array:
	if battle == null:
		return []
	return _state(battle).get("husks", [])

static func _v2(raw) -> Vector2:
	if raw is Vector2:
		return raw
	if raw is Array and raw.size() >= 2:
		return Vector2(float(raw[0]), float(raw[1]))
	if raw is Dictionary:
		return Vector2(float(raw.get("x", 0.0)), float(raw.get("y", 0.0)))
	return Vector2.ZERO

static func damage_husks_in_radius(battle, center: Vector2, radius: float, damage: float, attacker_side: String) -> void:
	if battle == null or damage <= 0.0:
		return
	var st := _state(battle)
	var husks: Array = st.get("husks", [])
	for i in range(husks.size() - 1, -1, -1):
		var h: Dictionary = husks[i]
		var hp_pos: Vector2 = _v2(h.get("pos", Vector2.ZERO))
		if hp_pos.distance_to(center) <= radius + float(h.get("radius", 24.0)):
			h["hp"] = float(h.get("hp", 100.0)) - damage
			h["quiet"] = 0.0
			if float(h["hp"]) <= 0.0:
				Cnc4GdiFx.spawn_death_explosion(hp_pos, 1.1)
				husks.remove_at(i)
	var turrets: Array = st.get("spartan_turrets", [])
	for i in range(turrets.size() - 1, -1, -1):
		var t: Dictionary = turrets[i]
		if BattleRequest.friendly(str(t.get("side", "")), attacker_side):
			continue
		var tp: Vector2 = _v2(t.get("pos", Vector2.ZERO))
		if tp.distance_to(center) <= radius + 20.0:
			t["hp"] = float(t.get("hp", 100.0)) - damage
			if float(t["hp"]) <= 0.0:
				Cnc4GdiFx.spawn_death_explosion(tp, 0.85)
				turrets.remove_at(i)

static func tick(battle, delta: float) -> void:
	if battle == null or battle.ended or battle.paused:
		return
	var st := _state(battle)
	var sides: Dictionary = st.get_or_add("sides", {})
	# Ensure every active GDI side regenerates support power energy & ticks cooldowns
	var gdi_sides: Array[String] = []
	for s in battle._countries:
		if battle.roster_faction(s) == "gdi":
			gdi_sides.append(s)
	for s in gdi_sides:
		var ss := side_state(battle, s)
		var has_sup := false
		for b in battle.buildings:
			if AlliedAbilities.alive(b) and b.side == s and b.building_id == "C4GDI_CRAWLER_SUP":
				has_sup = true
				break
		if not has_sup:
			for u in battle.units:
				if AlliedAbilities.alive(u) and u.side == s and u.unit_id == "C4GDI_MCV_SUP":
					has_sup = true
					break
		var regen := SUPPORT_REGEN if has_sup else BASE_REGEN
		if has_sup and Cnc4Progression.Commander.has_upgrade(battle,s,"Upgrade_GDI_Support_CrawlerTech3"):
			regen *= 2.0
		ss["energy"] = minf(MAX_ENERGY, float(ss.get("energy", START_ENERGY)) + regen * delta)
		var cds: Dictionary = ss.get_or_add("cds", {})
		for k in cds.keys():
			var nv := float(cds[k]) - delta
			if nv <= 0.0:
				cds.erase(k)
			else:
				cds[k] = nv
		if has_ion_cannon(battle, s):
			var before := float(ss.get("ion_cd", 0.0))
			ss["ion_cd"] = maxf(0.0, before - delta)
			if s == "ally" and before > 0.05 and ss["ion_cd"] <= 0.05:
				Events.emit_message("轨道离子炮已就绪", Color(0.45, 0.96, 1.0))
		# AI auto-cast GDI support powers (respects AutoW benchmark suppression)
		if s != "ally" and not preload("res://scripts/units/auto_w.gd").benchmark_suppressed():
			var aicd := float(ss.get("ai_cd", 10.0)) - delta
			if aicd <= 0.0:
				ss["ai_cd"] = 8.0
				_tick_ai_powers(battle, s)
			else:
				ss["ai_cd"] = aicd

	# Tick persistent zones
	var zones: Array = st.get("zones", [])
	for i in range(zones.size() - 1, -1, -1):
		var z: Dictionary = zones[i]
		z["left"] = float(z.get("left", 0.0)) - delta
		var acc := float(z.get("acc", 0.0)) + delta
		if acc >= 0.5:
			acc -= 0.5
			var zkind := str(z.get("kind", ""))
			var zside := str(z.get("side", "ally"))
			var zpos: Vector2 = _v2(z.get("pos", Vector2.ZERO))
			var zrad := float(z.get("radius", 180.0))
			if zkind == "repair":
				for u in battle.units:
					if AlliedAbilities.alive(u) and BattleRequest.friendly(u.side, zside) and u.embarked_in == null and u.global_position.distance_to(zpos) <= zrad + float(u.radius):
						u.heal(13.0)
				for b in battle.buildings:
					if AlliedAbilities.alive(b) and BattleRequest.friendly(b.side, zside) and b.global_position.distance_to(zpos) <= zrad + float(b.radius):
						b.restore_hp_direct(16.0)
						b.queue_redraw()
				Cnc4GdiFx.spawn_heal_pulse(zpos, zrad * 0.72, false)
			elif zkind == "scout":
				if battle.fog != null and battle.fog.has_method("_reveal"):
					battle.fog._reveal(zside, zpos, zrad, 1.0)
				for u in battle.units:
					if AlliedAbilities.alive(u) and not BattleRequest.friendly(u.side, zside) and u.global_position.distance_to(zpos) <= zrad:
						u.special["cnc4_detected_left"] = 1.5
				var layer_sc := Cnc4GdiFx._layer()
				if layer_sc != null:
					var orbit := float(z.get("left", 0.0)) * 2.2
					var drone_pt := zpos + Vector2.from_angle(orbit) * (zrad * 0.32)
					layer_sc.spawn_sprite("FXLenzFlare01", drone_pt, 24.0, 10.0, 0.45, Color(0.38, 0.90, 1.0, 0.85), true, 1.55, 1, 1, 0.0, Vector2.ZERO, -95.0)
			elif zkind == "resonance":
				for u in battle.units:
					if not AlliedAbilities.alive(u) or u.embarked_in != null or u.global_position.distance_to(zpos) > zrad + float(u.radius):
						continue
					if BattleRequest.friendly(u.side, zside):
						u.add_buff("attack", 1.2 * BattleClock.NORMAL_SCALE, 0.20, "声波共鸣")
					else:
						u.receive_hit(18.0, "blast", {}, null, "GDISonicResonance")
						u.add_buff("electric_slow", 1.2 * BattleClock.NORMAL_SCALE, 0.40, "声波共鸣减速")
				Cnc4GdiFx.spawn_repair_pulse(zpos, zrad * 0.85, Color(0.32, 0.76, 1.0, 0.75))
			elif zkind == "enhance":
				for b in battle.buildings:
					if AlliedAbilities.alive(b) and BattleRequest.friendly(b.side, zside) and b.global_position.distance_to(zpos) <= zrad + float(b.radius):
						b.restore_hp_direct(12.0)
		z["acc"] = acc
		if float(z["left"]) <= 0.0:
			zones.remove_at(i)

	# Tick delayed orbital/artillery/ion strikes
	var strikes: Array = st.get("strikes", [])
	for i in range(strikes.size() - 1, -1, -1):
		var sk: Dictionary = strikes[i]
		sk["left"] = float(sk.get("left", 0.0)) - delta
		if float(sk["left"]) > 0.0:
			if str(sk.get("kind", "")) == "ion_cannon":
				Cnc4GdiFx.tick_ion_cannon_converge(sk, delta)
			continue
		strikes.remove_at(i)
		var sk_side := str(sk.get("side", "ally"))
		var sk_pos: Vector2 = _v2(sk.get("pos", Vector2.ZERO))
		var sk_rad := float(sk.get("radius", 120.0))
		var sk_dmg := float(sk.get("damage", 180.0))
		var sk_kind := str(sk.get("kind", "sonic_shell"))
		if sk_kind == "ion_cannon" and battle.fog != null and battle.fog.has_method("reveal_superweapon_impact"):
			battle.fog.reveal_superweapon_impact(sk_pos, sk_rad)
		for u in battle.units:
			if not AlliedAbilities.alive(u) or BattleRequest.friendly(u.side, sk_side) or u.embarked_in != null:
				continue
			if sk_kind == "seismic" and u.is_air_target():
				continue
			var d: float = u.global_position.distance_to(sk_pos)
			if d <= sk_rad + float(u.radius):
				var falloff := clampf(1.0 - 0.45 * (d / maxf(1.0, sk_rad)), 0.45, 1.0)
				u.receive_hit(sk_dmg * falloff, "blast", {}, null, "CNC4PlayerPower")
				if sk_kind in ["seismic", "sonic_shell", "ion_cannon"]:
					u.add_buff("electric_slow", 3.5 * BattleClock.NORMAL_SCALE, 0.45, "震荡减速")
		for b in battle.buildings:
			if not AlliedAbilities.alive(b) or BattleRequest.friendly(b.side, sk_side):
				continue
			var d: float = b.global_position.distance_to(sk_pos)
			if d <= sk_rad + float(b.radius):
				var falloff := clampf(1.0 - 0.35 * (d / maxf(1.0, sk_rad)), 0.55, 1.0)
				b.receive_hit(sk_dmg * falloff, "blast", {}, null, "CNC4PlayerPower")
		damage_husks_in_radius(battle, sk_pos, sk_rad, sk_dmg * 0.5, sk_side)
		if sk_kind == "ion_cannon":
			Cnc4GdiFx.spawn_ion_cannon_strike(sk_pos, sk_rad)
		elif sk_kind == "firehawk_bomb":
			Cnc4GdiFx.spawn_death_explosion(sk_pos, 1.6)
		elif sk_kind == "seismic":
			Cnc4GdiFx.spawn_death_explosion(sk_pos, 1.75)
			Cnc4GdiFx.spawn_repair_pulse(sk_pos, sk_rad, Color(1.0, 0.65, 0.25, 0.92))
		else:
			Cnc4GdiFx.impact_at("sonic_heavy", sk_pos, sk_rad)

	# Tick EMP mines
	var mines: Array = st.get("mines", [])
	for i in range(mines.size() - 1, -1, -1):
		var m: Dictionary = mines[i]
		m["left"] = float(m.get("left", 0.0)) - delta
		if float(m["left"]) <= 0.0:
			mines.remove_at(i)
			continue
		var mpos: Vector2 = _v2(m.get("pos", Vector2.ZERO))
		var mside := str(m.get("side", "ally"))
		var triggered := false
		for u in battle.units:
			if not AlliedAbilities.alive(u) or BattleRequest.friendly(u.side, mside) or u.is_air_target() or u.embarked_in != null:
				continue
			if u.global_position.distance_to(mpos) <= 34.0 + float(u.radius):
				triggered = true
				break
		if triggered:
			var mrad := float(m.get("radius", 52.0))
			var mdmg := float(m.get("damage", 85.0))
			var memp := float(m.get("emp", 4.0))
			for u in battle.units:
				if not AlliedAbilities.alive(u) or BattleRequest.friendly(u.side, mside) or u.is_air_target() or u.embarked_in != null:
					continue
				if u.global_position.distance_to(mpos) <= mrad + float(u.radius):
					u.receive_hit(mdmg, "blast", {}, null, "CNC4EMPMine")
					if memp > 0.0:
						u._stun_timer = maxf(float(u._stun_timer), memp * BattleClock.NORMAL_SCALE)
			Cnc4GdiFx.spawn_emp_burst(mpos, mrad)
			mines.remove_at(i)

	# Tick Backup Systems Husks (engineer capture / decay)
	var husks: Array = st.get("husks", [])
	for i in range(husks.size() - 1, -1, -1):
		var h: Dictionary = husks[i]
		h["left"] = float(h.get("left", 0.0)) - delta
		if float(h["left"]) <= 0.0 or float(h.get("hp", 0.0)) <= 0.0:
			husks.remove_at(i)
			continue
		var hpos: Vector2 = _v2(h.get("pos", Vector2.ZERO))
		var owner := str(h.get("orig_side",""))
		if Cnc4Progression.Commander.has_upgrade(battle,owner,"Upgrade_BackupSystems"):
			h["quiet"] = float(h.get("quiet",0.0)) + delta
			if h.quiet >= 6.0:
				var pulses := floori(h.quiet - 5.0)
				h.quiet -= pulses
				h["repair"] = minf(1.0,float(h.get("repair",0.0)) + pulses * 0.1)
				h.hp = minf(h.max_hp,h.hp + pulses * h.max_hp * 0.1)
				if h.repair >= 0.99999 and h.hp >= h.max_hp and Cnc4Progression.Points.reason(battle, owner, h.unit_id).is_empty():
					var restored = battle.spawn_unit(h.unit_id,owner,hpos)
					if is_instance_valid(restored):
						restored.hull_angle = h.angle
						restored.hp = restored.max_hp * 0.45
						Cnc4GdiFx.spawn_heal_pulse(hpos,90.0,true)
						husks.remove_at(i)
						continue
		var capturer = null
		for u in battle.units:
			if not AlliedAbilities.alive(u) or u.embarked_in != null or u._stun_timer > 0.0:
				continue
			var is_eng: bool = bool(u.data.get("cnc4_engineer", false)) or AlliedAbilities.is_engineer(u)
			if is_eng and u.global_position.distance_to(hpos) <= 98.0 + float(h.get("radius", 24.0)):
				capturer = u
				break
		if capturer != null:
			var cside: String = capturer.side
			if str(h.get("capture_side", "")) != cside:
				h["capture_side"] = cside
				h["capture_prog"] = 0.0
			h["capture_prog"] = float(h.get("capture_prog", 0.0)) + delta / 2.2
			if float(h["capture_prog"]) >= 1.0:
				var uid := str(h.get("unit_id", "C4GDI_MAMMOTH"))
				if not Cnc4Progression.Points.reason(battle, cside, uid).is_empty(): continue
				var revived = battle.spawn_unit(uid, cside, hpos)
				if is_instance_valid(revived):
					revived.hull_angle = float(h.get("angle", 0.0))
					revived.hp = float(revived.max_hp) * 0.45
					revived.queue_redraw()
				Cnc4GdiFx.spawn_heal_pulse(hpos, 90.0, true)
				Effects.spawn_text(hpos, "残骸接管复活：%s" % str(h.get("name", uid)), Color(0.45, 1.0, 0.65))
				husks.remove_at(i)

	# Tick Spartan Auto-Turret Husks
	var turrets: Array = st.get("spartan_turrets", [])
	for i in range(turrets.size() - 1, -1, -1):
		var t: Dictionary = turrets[i]
		t["left"] = float(t.get("left", 0.0)) - delta
		if float(t["left"]) <= 0.0 or float(t.get("hp", 0.0)) <= 0.0:
			turrets.remove_at(i)
			continue
		t["cd"] = maxf(0.0, float(t.get("cd", 0.0)) - delta)
		if float(t["cd"]) <= 0.0:
			var tpos: Vector2 = _v2(t.get("pos", Vector2.ZERO))
			var tside := str(t.get("side", "ally"))
			var trng := float(t.get("range", 290.0))
			var best = null
			var best_d := trng
			for u in battle.units:
				if not AlliedAbilities.alive(u) or BattleRequest.friendly(u.side, tside) or u.is_air_target() or u.embarked_in != null:
					continue
				var d: float = u.global_position.distance_to(tpos)
				if d <= best_d:
					best_d = d
					best = u
			if best != null:
				t["angle"] = tpos.angle_to_point(best.global_position)
				t["cd"] = 1.45
				best.receive_hit(float(t.get("damage", 52.0)), "cannon", {}, null, "GDISpartanTurret")
				var layer_st := Cnc4GdiFx._layer()
				if layer_st != null:
					var sdir := tpos.direction_to(best.global_position)
					layer_st.spawn_sprite("FXGDICannonFlash", tpos + sdir * 12.0, 32.0, 42.0, 0.16, Color(0.45, 0.78, 1.0, 0.98), true, 1.55, 1, 1, Cnc4GdiFx._iso_angle(sdir) + PI)
				Cnc4GdiFx.spawn_laser(tpos, best.global_position, Color(0.42, 0.84, 1.0, 0.92), 5.0, 0.22, "FXGDILaser", "FXEnergyBeam", null, "", -1, best)
				Cnc4GdiFx.impact_at("heavy_cannon", best.global_position, 18.0)
				Ra2Sfx.play("CNC4_C4GDI_SPARTAN_fire", tpos)

static func _tick_ai_powers(battle, side: String) -> void:
	if has_ion_cannon(battle, side) and cooldown_left(battle, side, ION_SPEC.id) <= 0.05:
		for b in battle.buildings:
			if AlliedAbilities.alive(b) and not BattleRequest.friendly(b.side, side):
				cast(battle, side, ION_SPEC.id, b.global_position)
				return
	var en := energy(battle, side)
	if en < 25.0:
		return
	var tier := Cnc4Progression.tech_tier(battle, side)
	# Pick a frontline combat cluster for offensive or supportive power
	var enemy_pt := Vector2.INF
	var ally_hurt_pt := Vector2.INF
	for u in battle.units:
		if not AlliedAbilities.alive(u) or u.embarked_in != null:
			continue
		if BattleRequest.friendly(u.side, side):
			if float(u.hp) < float(u.max_hp) * 0.65 and not ally_hurt_pt.is_finite():
				ally_hurt_pt = u.global_position
		elif not enemy_pt.is_finite():
			enemy_pt = u.global_position
	if ally_hurt_pt.is_finite() and cast_reason(battle, side, "SpecialPower_GDI_RepairZone").is_empty():
		cast(battle, side, "SpecialPower_GDI_RepairZone", ally_hurt_pt)
		return
	if enemy_pt.is_finite():
		var off_list := ["SpecialPower_GDI_SeismicDisturbance", "SpecialPower_GDI_FirehawkStrike", "SpecialPower_GDI_SonicArtillery", "SpecialPower_GDI_EMPMineDrop"]
		for pid in off_list:
			if tier >= int(spec_of(pid).get("tier", 1)) and cast_reason(battle, side, pid).is_empty():
				cast(battle, side, pid, enemy_pt)
				return

## 持续区域、打击预警、地雷、残骸与斯巴达炮塔的 2D/3D 地图叠加层由 scripts/ui/support_target_overlay.gd 统一绘制。
