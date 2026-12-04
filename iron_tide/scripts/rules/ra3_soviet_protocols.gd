extends RefCounted
## RA3 苏联指挥官机密协议（Top Secret Protocols）规则引擎。
## 数据源：data/ra3_soviet_protocols.json（RA3 SDK PlayerTechStore_Soviet 15 节点）与 data/ra3_t1_protocol_audio.json。
## 所有状态均存入 world.allied_state 与 actor.special，天然支持战局快照保存与恢复。

const PACK_FILE := "ra3_soviet_protocols.json"
const STATE_KEY := "ra3_protocols"
const EVENTS_KEY := "ra3_protocol_events"
const MapBridge := preload("res://scripts/rules/ra3_protocol_map_bridge.gd")
const NativeFx := preload("res://scripts/units/ra3_protocol_native_fx.gd")
const MODES := preload("res://scripts/units/ra3_soviet_modes.gd")
const TERROR_EGG_VEHICLES := [
	"R3S_MINER", "R3S_SPUT", "R3S_MCV", "R3S_FROG", "R3S_SICKLE",
	"R3S_HAMMER", "R3S_V4", "R3APOC", "R3S_GRIND", "R3S_BIKE", "R3TESLA", "R3REAPER",
]

const COL_NAMES := ["装甲与磁能", "奇袭与轨道", "经济与生化"]

## 15 个协议的中文元信息、槽位归属、颜色与原版 XML 参数补充。
## 索引严格对应 data/ra3_soviet_protocols.json 的 nodes[0..14]。
const META := {
	"PlayerTech_Soviet_CrushPuppies": {
		"unlock_voice": "Seva_GrinderTreadsUpgradeAuth",
		"unlock_sfx": "r3sfx_protocol_grinder_treads",
		"name": "碾压强化", "short": "碾压强化", "col": 0, "slot": "",
		"desc": "被动：己方载具碾压敌方单位时，按目标最大生命值的 50% 回复自身生命。",
		"color": "#ff8f3a",
	},
	"PlayerTech_Soviet_TerrorDroneEggs": {
		"unlock_voice": "Seva_TerrorDroneSurpUpgAuth",
		"name": "恐怖机器人奇袭", "short": "机蛛奇袭", "col": 1, "slot": "",
		"desc": "被动：己方载具被摧毁时有 20% 概率在原地留下一台己方恐怖机器人。",
		"color": "#ff6352",
	},
	"PlayerTech_Soviet_ProductionKickbacks": {
		"ready_voice": "Seva_CashBountyReady",
		"name": "现金悬赏", "short": "现金悬赏", "col": 2, "slot": "kickbacks",
		"desc": "主动（地点）：标记范围内地面单位与建筑（含友军） 30 秒，期间被摧毁返还 25% 造价资金。",
		"color": "#ffd84d", "duration": 30.0, "refund": 0.25, "audio": "r3sfx_p_bounty",
	},
	"PlayerTech_Soviet_IrradiateTarget": {
		"ready_voice": "Seva_ToxicCorrisionReady",
		"name": "毒素腐蚀", "short": "毒素腐蚀", "col": 0, "slot": "irradiate",
		"desc": "主动（目标）：持续腐蚀友军载具或舰船并在其移动路径留毒；治疗/维修可清除，死亡后释放 30 秒毒云。",
		"color": "#7dff4f", "audio": "r3sfx_p_toxic",
	},
	"PlayerTech_Soviet_OrbitalRefuse_Rank1": {
		"ready_voice": "Seva_OrbitalDropReady",
		"name": "轨道垃圾投放 I", "short": "轨道垃圾 I", "col": 1, "slot": "orbital", "rank": 1,
		"desc": "主动（地点）：3 秒预警与流星前奏后，砸落 3 枚卫星残骸（各主伤 300）并倾泻轨道库载具/残骸（最多 3 枚）。",
		"color": "#ff7038", "delay": 3.0, "main_count": 3, "main_damage": 300.0, "main_taper": 75.0, "max_shots": 3, "meteors": 4, "audio": "r3sfx_p_orbit",
	},
	"PlayerTech_Soviet_DesolatorBomb_Rank1": {
		"ready_voice": "Seva_DesolatorAirstrkeReady",
		"name": "辐射空袭 I", "short": "辐射空袭 I", "col": 2, "slot": "desolator", "rank": 1,
		"desc": "主动（地点）：5 秒预警后呼叫 1 架轰炸机投下辐射弹，形成持续 30 秒的剧毒区。",
		"color": "#8cff3b", "delay": 5.0, "bombers": 1, "audio": "r3sfx_p_poison",
	},
	"PlayerTech_Soviet_MagneticSatellite_Rank_1": {
		"ready_voice": "Seva_MagneticSatellteReady",
		"name": "磁力卫星 I", "short": "磁力卫星 I", "col": 0, "slot": "magsat", "rank": 1,
		"desc": "主动（地点）：2 秒后展开 8 秒引力束，将范围内轻型（T1）载具吸入轨道并存入垃圾库。",
		"color": "#5ce4ff", "delay": 2.0, "duration": 8.0, "pull_radius": 45.0, "lift_speed": 48.0, "max_tier": 1, "audio": "r3sfx_p_sat",
	},
	"PlayerTech_Soviet_OrbitalRefuse_Rank2": {
		"ready_voice": "Seva_OrbitalDumpReady",
		"name": "轨道垃圾投放 II", "short": "轨道垃圾 II", "col": 1, "slot": "orbital", "rank": 2,
		"desc": "主动（地点）：6 秒预警与流星前奏后，砸落 2 枚重型卫星残骸（各 500 伤）并倾泻轨道库残骸（最多 5 枚）。",
		"color": "#ff5b2b", "delay": 6.0, "main_count": 2, "main_damage": 500.0, "main_taper": 125.0, "max_shots": 5, "meteors": 8, "audio": "r3sfx_p_orbit",
	},
	"PlayerTech_Soviet_DesolatorBomb_Rank2": {
		"ready_voice": "Seva_DesolatorDualAirstrkeReady",
		"name": "辐射空袭 II", "short": "辐射空袭 II", "col": 2, "slot": "desolator", "rank": 2,
		"desc": "主动（地点）：5 秒预警后呼叫 2 架轰炸机投下 2 枚辐射弹，扩大剧毒封锁区域。",
		"color": "#78ff29", "delay": 5.0, "bombers": 2, "audio": "r3sfx_p_poison",
	},
	"PlayerTech_Soviet_MagneticSatellite_Rank_2": {
		"ready_voice": "Seva_SuprMagnticSatellteReady",
		"name": "磁力卫星 II", "short": "磁力卫星 II", "col": 0, "slot": "magsat", "rank": 2,
		"desc": "主动（地点）：2 秒后展开 13 秒强引力束，扩大半径，可吸取轻中型（T1/T2）载具。",
		"color": "#45d0ff", "delay": 2.0, "duration": 13.0, "pull_radius": 60.0, "lift_speed": 64.0, "max_tier": 2, "audio": "r3sfx_p_sat",
	},
	"PlayerTech_Soviet_OrbitalRefuse_Rank3": {
		"ready_voice": "Seva_OrbitalDownpourReady",
		"name": "轨道垃圾投放 III", "short": "轨道垃圾 III", "col": 1, "slot": "orbital", "rank": 3,
		"desc": "主动（地点）：9 秒预警与流星前奏后，砸落巨型空间站残骸（1500 伤）并倾泻轨道库残骸（最多 7 枚）。",
		"color": "#ff3824", "delay": 9.0, "main_count": 1, "main_damage": 1500.0, "main_taper": 375.0, "max_shots": 7, "meteors": 12, "audio": "r3sfx_p_orbit",
	},
	"PlayerTech_Soviet_DesolatorBomb_Rank3": {
		"ready_voice": "Seva_DesolatorDeltaAirstrkeReady",
		"name": "辐射空袭 III", "short": "辐射空袭 III", "col": 2, "slot": "desolator", "rank": 3,
		"desc": "主动（地点）：5 秒预警后呼叫 3 架轰炸机三角投弹，覆盖大面积致命剧毒。",
		"color": "#64ff14", "delay": 5.0, "bombers": 3, "audio": "r3sfx_p_poison",
	},
	"PlayerTech_Soviet_MagneticSatellite_Rank_3": {
		"ready_voice": "Svea_UltraNagnticSatellteReady",
		"name": "磁力卫星 III", "short": "磁力卫星 III", "col": 0, "slot": "magsat", "rank": 3,
		"desc": "主动（地点）：5 秒后展开 18 秒极限引力束，可吸取全等级（含 T3 重型）载具。",
		"color": "#38b6ff", "delay": 5.0, "duration": 18.0, "pull_radius": 75.0, "lift_speed": 82.0, "max_tier": 3, "audio": "r3sfx_p_sat",
	},
	"PlayerTech_ProductionBonus_Soviet": {
		"unlock_voice": "Seva_MassProdUpgradeAuth",
		"unlock_sfx": "r3sfx_protocol_mass_production",
		"name": "大规模生产", "short": "大规模生产", "col": 1, "slot": "",
		"desc": "被动：己方所有单位与建筑的建造与生产造价降低 25%。",
		"color": "#ffb938", "cost_mult": 0.75,
	},
	"PlayerTech_Soviet_MagneticSingularity": {
		"ready_voice": "Svea_MagnticSingularityReady",
		"name": "磁力奇点", "short": "磁力奇点", "col": 2, "slot": "singularity",
		"desc": "主动（地点）：5 秒后展开 10 秒电磁奇点，强力牵引并瘫痪范围内地面与水面单位，击杀被卷入的步兵。",
		"color": "#b266ff", "delay": 5.0, "duration": 10.0, "audio": "r3sfx_p_sat",
	},
}

const ACTIVE_SLOTS := ["kickbacks", "irradiate", "orbital", "desolator", "magsat", "singularity"]

## 测试钩子：>0 时强制触发恐怖机器人生成（用于确定性回归测试），<0 时使用原版 20% 概率。
static var test_force_drone_roll: float = -1.0

static func pack() -> Dictionary:
	return GameData.raw_docs.get(PACK_FILE, {})

static func nodes() -> Array:
	return pack().get("nodes", [])

static func node_by_id(id: String) -> Dictionary:
	for n in nodes():
		if str(n.get("id", "")) == id:
			return n
	return {}

static func node_index(id: String) -> int:
	var list := nodes()
	for i in list.size():
		if str(list[i].get("id", "")) == id:
			return i
	return -1

static func meta(id: String) -> Dictionary:
	return META.get(id, {})

static func icon_path(id: String) -> String:
	var n := node_by_id(id)
	if n.is_empty(): return ""
	return "res://assets/ra3/t1_soviet/protocols/%s.png" % str(n.get("icon", ""))

static func enabled_for(world, side: String) -> bool:
	if not is_instance_valid(world): return false
	if not world.has_method("roster_faction"): return false
	return world.roster_faction(side) == "ra3_soviet"

static func active_sides(world) -> Array[String]:
	var result: Array[String] = []
	if not is_instance_valid(world) or not world.skirmish: return result
	if enabled_for(world, "ally"): result.append("ally")
	if enabled_for(world, "enemy"): result.append("enemy")
	var houses = world.allied_state.get("house_ai", {})
	if houses is Dictionary:
		for h in houses.keys():
			var hs := str(h)
			if not result.has(hs) and enabled_for(world, hs):
				result.append(hs)
	return result

static func side_state(world, side: String, create := true) -> Dictionary:
	if not is_instance_valid(world): return {}
	if not create and not world.allied_state.has(STATE_KEY): return {}
	var root: Dictionary = world.allied_state.get_or_add(STATE_KEY, {}) if create else world.allied_state.get(STATE_KEY, {})
	if not root.has(side):
		if not create: return {}
		var cfg := pack()
		root[side] = {
			"rank": 1,
			"xp": 0.0,
			"threat": 0.0,
			"points": int(cfg.get("initial", 1)),
			"unlocked": [],
			"cooldowns": {},
			"orbit_store": [],
			"ai_timer": 4.0,
		}
	return root[side]

static func has_unlocked(world, side: String, id: String) -> bool:
	if not enabled_for(world, side): return false
	var st := side_state(world, side, false)
	if st.is_empty(): return false
	var idx := node_index(id)
	return idx >= 0 and (st.get("unlocked", []) as Array).has(idx)

static func cost_multiplier(world, side: String) -> float:
	if has_unlocked(world, side, "PlayerTech_ProductionBonus_Soviet"):
		return 0.75
	for other in world.allied_state.get(STATE_KEY,{}):
		if BattleRequest.friendly(side,other) and has_unlocked(world,other,"PlayerTech_ProductionBonus_Soviet"): return 0.95
	return 1.0

static func rank_threshold(rank: int) -> float:
	var ranks: Array = pack().get("ranks", [])
	var idx := rank - 1
	if idx < 0 or idx >= ranks.size(): return 0.0
	return float(ranks[idx])

static func threat_cfg() -> Dictionary:
	var cfg = pack().get("threat", {})
	return cfg if cfg is Dictionary else {}

static func threat_max() -> float:
	return maxf(1.0, float(threat_cfg().get("max", 50000.0)))

static func threat_zone(threat_value: float) -> String:
	var cfg := threat_cfg()
	var orange := float(cfg.get("orange", 20000.0))
	var red := float(cfg.get("red", 49000.0))
	if threat_value >= red: return "red"
	if threat_value >= orange: return "orange"
	return "yellow"

static func threat_xp_multiplier_for(threat_value: float) -> float:
	var cfg := threat_cfg()
	match threat_zone(threat_value):
		"red": return float(cfg.get("xp_mult_red", 2.0))
		"orange": return float(cfg.get("xp_mult_orange", 1.5))
		_: return float(cfg.get("xp_mult_yellow", 1.0))

static func threat_xp_multiplier(world, side: String) -> float:
	var st := side_state(world, side, false)
	return threat_xp_multiplier_for(float(st.get("threat", 0.0)))

static func threat_decay_rate(threat_value: float) -> float:
	var cfg := threat_cfg()
	match threat_zone(threat_value):
		"red": return float(cfg.get("decay_red", 50.0))
		"orange": return float(cfg.get("decay_orange", 150.0))
		_: return float(cfg.get("decay_yellow", 50.0))

## 将威胁值按原版 1x/2x/3x 分区映射到 0..14 格（黄 1..6、橙 7..12、红 13..14）。
static func threat_pips(threat_value: float) -> int:
	if threat_value <= 0.0: return 0
	var cfg := threat_cfg()
	var orange := maxf(1.0, float(cfg.get("orange", 20000.0)))
	var red := maxf(orange + 1.0, float(cfg.get("red", 49000.0)))
	var cap := maxf(red + 1.0, float(cfg.get("max", 50000.0)))
	if threat_value < orange:
		return clampi(ceili((threat_value / orange) * 6.0), 1, 6)
	if threat_value < red:
		var t := (threat_value - orange) / (red - orange)
		return 6 + clampi(floori(t * 6.0) + 1, 1, 6)
	var tr := clampf((threat_value - red) / (cap - red), 0.0, 1.0)
	return 12 + clampi(floori(tr * 2.0) + 1, 1, 2)

static func add_threat(world, side: String, amount: float) -> void:
	if amount <= 0.0 or not enabled_for(world, side): return
	var st := side_state(world, side, true)
	st["threat"] = minf(threat_max(), maxf(0.0, float(st.get("threat", 0.0))) + amount)

static func add_xp(world, side: String, amount: float) -> void:
	if amount <= 0.0 or not enabled_for(world, side): return
	var st := side_state(world, side, true)
	var max_rank := maxi(1, (pack().get("ranks", []) as Array).size())
	var rank: int = int(st.get("rank", 1))
	if rank >= max_rank: return
	var xp: float = float(st.get("xp", 0.0)) + amount
	var leveled := false
	while rank < max_rank:
		var need := rank_threshold(rank)
		if need <= 0.0 or xp < need: break
		xp -= need
		rank += 1
		st["points"] = int(st.get("points", 0)) + 1
		leveled = true
	if rank >= max_rank:
		xp = 0.0
	st["rank"] = rank
	st["xp"] = xp
	if leveled and side == "ally":
		if not world.ended and GameData.ra2_sound_specs.has("r3sfx_protocol_point_awarded"):
			Ra2Sfx.play_interface("r3sfx_protocol_point_awarded")
		Events.emit_message("机密协议升级至 Lv.%d！获得 1 点协议点（当前可用 %d 点）" % [rank, int(st.points)], Color(0.55, 0.92, 1.0))

static func can_unlock(world, side: String, idx: int) -> Dictionary:
	if not enabled_for(world, side): return {"ok": false, "reason": "当前阵营不可用"}
	return check_unlock(side_state(world,side,true),idx)

static func check_unlock(st:Dictionary,idx:int) -> Dictionary:
	var list := nodes()
	if idx < 0 or idx >= list.size(): return {"ok": false, "reason": "无效协议"}
	var unlocked: Array = st.get("unlocked", [])
	if unlocked.has(idx): return {"ok": false, "reason": "已解锁"}
	var n: Dictionary = list[idx]
	var prev: int = int(n.get("prev", -1))
	if prev >= 0 and not unlocked.has(prev):
		var prev_id := str(list[prev].get("id", ""))
		return {"ok": false, "reason": "需先解锁前置：%s" % str(meta(prev_id).get("name", prev_id))}
	var req_lvl: int = int(n.get("level", 1))
	if int(st.get("rank", 1)) < req_lvl:
		return {"ok": false, "reason": "需要协议等级 Lv.%d" % req_lvl}
	var cost: int = int(n.get("cost", 1))
	if int(st.get("points", 0)) < cost:
		return {"ok": false, "reason": "协议点不足"}
	return {"ok": true, "reason": ""}

static func unlock(world, side: String, idx: int, announce := true) -> bool:
	var chk := can_unlock(world, side, idx)
	if not chk.ok: return false
	var list := nodes()
	var n: Dictionary = list[idx]
	var id := str(n.get("id", ""))
	var st := side_state(world, side, true)
	var unlocked: Array = st.get("unlocked", [])
	unlocked.append(idx)
	st["points"] = int(st.get("points", 0)) - int(n.get("cost", 1))
	# 同线高阶替代：按原版 LeechRechargePercentFromSpecialPower 继承低阶冷却进度比例。
	var m := meta(id)
	var slot := str(m.get("slot", ""))
	if slot != "":
		var cds: Dictionary = st.get_or_add("cooldowns", {})
		var prev: int = int(n.get("prev", -1))
		if prev >= 0:
			var prev_n: Dictionary = list[prev]
			var prev_id := str(prev_n.get("id", ""))
			if str(meta(prev_id).get("slot", "")) == slot:
				var prev_total := maxf(1.0, float(prev_n.get("cooldown", 0.0)))
				var prev_left := float(cds.get(slot, 0.0))
				var frac := clampf(prev_left / prev_total, 0.0, 1.0)
				cds[slot] = float(n.get("cooldown", 0.0)) * frac
		if not cds.has(slot):
			cds[slot] = 0.0
	if side == "ally":
		Events.emit_message("已解锁机密协议：%s" % str(m.get("name", id)), Color(0.65, 1.0, 0.72))
		if announce:
			_announce_unlocked(world, side, [idx])
	return true

static func unlock_batch(world, side: String, indices: Array) -> Array[int]:
	var done: Array[int] = []
	for raw_idx in indices:
		var idx := int(raw_idx)
		if unlock(world, side, idx, false):
			done.append(idx)
	if side == "ally" and not done.is_empty():
		_announce_unlocked(world, side, done)
	return done

static func _announce_unlocked(world, side: String, indices: Array) -> void:
	if side != "ally" or not is_instance_valid(world) or world.ended or indices.is_empty(): return
	var list := nodes()
	var best_slot_idx: Dictionary = {}
	var best_slot_rank: Dictionary = {}
	for raw_idx in indices:
		var idx := int(raw_idx)
		if idx < 0 or idx >= list.size(): continue
		var m := meta(str(list[idx].get("id", "")))
		var slot := str(m.get("slot", ""))
		if slot.is_empty(): continue
		var rk := int(m.get("rank", 1))
		if rk >= int(best_slot_rank.get(slot, -1)):
			best_slot_rank[slot] = rk
			best_slot_idx[slot] = idx
	var yard_ok := has_operational_yard(world, side)
	for raw_idx in indices:
		var idx := int(raw_idx)
		if idx < 0 or idx >= list.size(): continue
		var m := meta(str(list[idx].get("id", "")))
		var slot := str(m.get("slot", ""))
		if slot.is_empty():
			var sfx := str(m.get("unlock_sfx", ""))
			if not sfx.is_empty() and GameData.ra2_sound_specs.has(sfx):
				Ra2Sfx.play_interface(sfx)
			var voice := str(m.get("unlock_voice", ""))
			if not voice.is_empty():
				Ra2Sfx.play_protocol_eva(voice)
		elif int(best_slot_idx.get(slot, -1)) == idx and yard_ok and slot_cooldown_left(world, side, slot) <= 0.001:
			var voice := str(m.get("ready_voice", ""))
			if not voice.is_empty():
				Ra2Sfx.play_protocol_eva(voice)

## 返回该方当前每个主动槽位已解锁的最高阶节点列表（按 ACTIVE_SLOTS 顺序）。
static func active_slot_nodes(world, side: String) -> Array:
	var result := []
	if not enabled_for(world, side): return result
	var st := side_state(world, side, false)
	if st.is_empty(): return result
	var unlocked: Array = st.get("unlocked", [])
	var list := nodes()
	for slot in ACTIVE_SLOTS:
		var best_idx := -1
		var best_rank := -1
		for idx in unlocked:
			var i := int(idx)
			if i < 0 or i >= list.size(): continue
			var id := str(list[i].get("id", ""))
			var m := meta(id)
			if str(m.get("slot", "")) != slot: continue
			var rk := int(m.get("rank", 1))
			if rk > best_rank:
				best_rank = rk
				best_idx = i
		if best_idx >= 0:
			var entry: Dictionary = list[best_idx].duplicate()
			entry["index"] = best_idx
			entry["slot"] = slot
			result.append(entry)
	return result

static func slot_cooldown_left(world, side: String, slot: String) -> float:
	var st := side_state(world, side, false)
	if st.is_empty(): return 0.0
	return maxf(0.0, float(st.get("cooldowns", {}).get(slot, 0.0)))

static func active_node_for_slot(world, side: String, slot: String) -> Dictionary:
	for entry in active_slot_nodes(world, side):
		if str(entry.get("slot", "")) == slot:
			return entry
	return {}

static func has_operational_yard(world, side: String) -> bool:
	if not is_instance_valid(world): return false
	for b in world._buildings_for_side(side):
		if world.actor_alive(b) and b.building_id=="R3S_YARD" and b.is_operational(): return true
	return false

static func can_cast_slot(world, side: String, slot: String) -> bool:
	if not is_instance_valid(world) or world.paused or world.ended: return false
	var entry := active_node_for_slot(world, side, slot)
	if entry.is_empty(): return false
	if slot_cooldown_left(world, side, slot) > 0.001: return false
	return has_operational_yard(world, side)

static func pick_irradiate_target(world, point: Vector2, search_radius := 44.0, side := "ally", screen_pos := Vector2.INF):
	return MapBridge.pick_irradiate_target(world, point, search_radius, side, screen_pos)

static func _valid_irradiate_actor(world, actor, side: String) -> bool:
	if not world.actor_alive(actor) or not actor is Unit: return false
	if not BattleRequest.friendly(side,actor.side) or AlliedAbilities.infantry(actor): return false
	if actor.embarked_in != null or actor.is_air_target() or NavalContact.submerged(actor): return false
	return not actor.special.has("iron_left")

## 释放指定槽位的主动机密协议。target_actor 仅 OBJECT 类协议使用（若为空则按 point 拾取）。
static func cast_slot(world, side: String, slot: String, point: Vector2, target_actor = null) -> bool:
	if not can_cast_slot(world, side, slot): return false
	if not point.is_finite(): return false
	if not MapBridge.point_in_bounds(world, point): return false
	var entry := active_node_for_slot(world, side, slot)
	var id := str(entry.get("id", ""))
	var m := meta(id)
	var radius := float(entry.get("radius", 0.0))
	var ok := false
	match slot:
		"kickbacks":
			ok = _cast_kickbacks(world, side, point, radius, m)
		"irradiate":
			var target = target_actor if target_actor != null else pick_irradiate_target(world, point, 44.0, side)
			if not _valid_irradiate_actor(world,target,side):
				if side == "ally":
					Events.emit_message("毒素腐蚀需要指定友军地面载具或舰船", Color(1.0, 0.8, 0.45))
				return false
			ok = _cast_irradiate(world, side, target, m)
		"orbital":
			ok = _cast_orbital(world, side, point, radius, m)
		"desolator":
			ok = _cast_desolator(world, side, point, radius, m)
		"magsat":
			ok = _cast_magsat(world, side, point, radius, m)
		"singularity":
			ok = _cast_singularity(world, side, point, radius, m)
	if not ok: return false
	var st := side_state(world, side, true)
	st.get_or_add("cooldowns", {})[slot] = float(entry.get("cooldown", 120.0))
	ensure_fx_node(world)
	if side == "ally":
		Events.emit_message("已部署机密协议：%s" % str(m.get("name", id)), Color(0.72, 0.94, 1.0))
	return true

static func _cast_kickbacks(world, side: String, point: Vector2, radius: float, m: Dictionary) -> bool:
	var dur := float(m.get("duration", 30.0))
	var refund := float(m.get("refund", 0.25))
	var tagged := 0
	for actor in MODES.nearby(world, point, radius):
		if not world.actor_alive(actor): continue
		if actor is Unit and (actor.embarked_in != null or actor.is_air_target() or NavalContact.submerged(actor)): continue
		if actor.global_position.distance_to(point) > radius + float(actor.radius): continue
		var claims: Dictionary = actor.special.get_or_add("r3p_bounty", {})
		claims[side] = {"left": dur, "refund": refund}
		track_status_actor(actor)
		tagged += 1
	_play_audio(world, str(m.get("audio", "r3sfx_p_bounty")), point)
	MapBridge.reveal_protocol_area(world, side, point, radius, 4.0)
	_push_event(world, {
		"kind": "bounty_pulse", "side": side, "pos": point, "radius": radius,
		"age": 0.0, "duration": 1.2, "tagged": tagged,
	})
	return true

static func _cast_irradiate(world, side: String, target, m: Dictionary) -> bool:
	target.special["r3p_irradiated"] = {
		"side": side,
		"dot_acc": 0.0,
		"fx_acc": 0.0,
		"trail_pos": target.global_position,
		"age": 0.0,
	}
	track_status_actor(target)
	_play_audio(world, str(m.get("audio", "r3sfx_p_toxic")), target.global_position)
	_play_audio(world, "r3sfx_pf_toxic_hit", target.global_position)
	NativeFx.spawn_particles(world, target.global_position, ["SovietToxicHit", "SovietToxicHit_Embers"], 0.0, true)
	_push_event(world, {
		"kind": "toxic_hit", "side": side, "pos": target.global_position,
		"radius": 45.0, "age": 0.0, "duration": 0.9,
	})
	return true

static func _cast_orbital(world, side: String, point: Vector2, radius: float, m: Dictionary) -> bool:
	var st := side_state(world, side, true)
	var store: Array = st.get_or_add("orbit_store", [])
	var max_shots := int(m.get("max_shots", 3))
	var rank := int(m.get("rank", 1))
	var delay := float(m.get("delay", 3.0))
	var main_count := int(m.get("main_count", 1))
	var main_dmg := float(m.get("main_damage", 300.0))
	var main_taper := float(m.get("main_taper", 75.0))
	var meteor_count := int(m.get("meteors", 4))
	var extra_shots: Array = []
	while extra_shots.size() < max_shots and not store.is_empty():
		extra_shots.append({"unit_id": str(store.pop_front()), "from_store": true})
	var base_debris := rank
	while extra_shots.size() < base_debris:
		extra_shots.append({"unit_id": "debris", "from_store": false})
	var falling: Array = []
	var sat_kind := "sat3" if rank >= 3 else ("sat2" if rank == 2 else "sat1")
	for mi in meteor_count:
		var ang := deg_to_rad(260.0 + fmod(float(mi) * 7.3, 20.0))
		var t_hit := clampf(0.95 + (delay - 1.15) * (float(mi) / float(maxi(1, meteor_count - 1))), 0.85, maxf(0.95, delay - 0.25))
		var off_a := float(mi) * 2.39996 + point.x * 0.017
		var off_r := minf(radius * 0.72, 48.0 + fmod(float(mi) * 23.0, 62.0))
		var tgt := point + Vector2.from_angle(off_a) * off_r
		var from_p := tgt + Vector2.from_angle(ang) * (420.0 + fmod(float(mi) * 73.0, 180.0))
		falling.append({
			"kind": "meteor", "unit_id": "", "from_pos": from_p, "target_pos": tgt,
			"start_h": 460.0, "start_age": maxf(0.0, t_hit - 0.95), "impact_age": t_hit,
			"hit": false, "fly_sfx": false, "trail_acc": 0.0, "rot_seed": float(mi) * 1.1,
			"major": false, "damage": 0.0, "taper": 0.0, "radius": 24.0, "rank": rank,
		})
	for si in main_count:
		var ang := deg_to_rad(262.0 + float(si) * 6.5)
		var impact_t := delay + float(si) * (0.38 if rank == 1 else 0.45)
		var flight_dur := 1.45 if rank >= 3 else 1.1
		var off := Vector2.ZERO
		if main_count == 2:
			off = Vector2((-38.0 if si == 0 else 38.0), (-18.0 if si == 0 else 18.0))
		elif main_count >= 3:
			off = Vector2.from_angle(float(si) * TAU / 3.0 + 0.4) * (24.0 + float(si) * 14.0)
		var tgt := point + off
		var from_p := tgt + Vector2.from_angle(ang) * (620.0 + float(si) * 90.0)
		falling.append({
			"kind": sat_kind, "unit_id": "", "from_pos": from_p, "target_pos": tgt,
			"start_h": 680.0 if rank >= 3 else (560.0 + float(si % 2) * 110.0),
			"start_age": maxf(0.0, impact_t - flight_dur), "impact_age": impact_t,
			"hit": false, "fly_sfx": false, "trail_acc": 0.0, "rot_seed": float(si) * 2.1 + 0.3,
			"major": true, "damage": main_dmg, "taper": main_taper, "radius": radius, "rank": rank,
		})
	for ei in extra_shots.size():
		var piece: Dictionary = extra_shots[ei]
		var ang := deg_to_rad(252.0 + fmod(float(ei) * 11.7, 36.0))
		var impact_t := delay + 0.32 + float(ei) * 0.32
		var off_a := float(ei) * 2.39996 + point.x * 0.01
		var dist := radius * (0.25 + 0.55 * fmod(float(ei) * 0.37 + 0.21, 1.0))
		var tgt := point + Vector2.from_angle(off_a) * dist
		var from_p := tgt + Vector2.from_angle(ang) * 560.0
		var uid_s := str(piece.get("unit_id", "debris"))
		falling.append({
			"kind": "stored_unit" if bool(piece.get("from_store", false)) else "sat1",
			"unit_id": uid_s, "from_pos": from_p, "target_pos": tgt,
			"start_h": 520.0, "start_age": maxf(0.0, impact_t - 0.95), "impact_age": impact_t,
			"hit": false, "fly_sfx": false, "trail_acc": 0.0, "rot_seed": float(ei) * 1.9 + 0.7,
			"major": false, "damage": 200.0, "taper": 0.0, "radius": 30.0, "rank": 1,
		})
	_play_audio(world, "r3sfx_pf_orbit_flare", point)
	NativeFx.spawn_particles(world, point, ["BeaconFlare", "BeaconSmoke"], 0.0, true)
	MapBridge.reveal_protocol_area(world, side, point, radius, delay + 4.5)
	_push_event(world, {
		"kind": "orbital_strike",
		"side": side,
		"pos": point,
		"radius": radius,
		"rank": rank,
		"age": 0.0,
		"delay": delay,
		"beacon_acc": 0.0,
		"falling_bodies": falling,
	})
	return true

static func _cast_desolator(world, side: String, point: Vector2, radius: float, m: Dictionary) -> bool:
	var bombers := int(m.get("bombers", 1))
	var offsets := [Vector2.ZERO]
	if bombers == 2:
		offsets = [Vector2(0.0, -75.0), Vector2(0.0, 75.0)]
	elif bombers >= 3:
		offsets = [Vector2(75.0, 0.0), Vector2(-75.0, 75.0), Vector2(-75.0, -75.0)]
	_play_audio(world, str(m.get("audio", "r3sfx_p_poison")), point)
	NativeFx.spawn_particles(world, point, ["BeaconFlare", "BeaconSmoke"], 0.0, true)
	MapBridge.reveal_protocol_area(world, side, point, radius, float(m.get("delay", 5.0)) + 5.0)
	_push_event(world, {
		"kind": "desolator_strike",
		"side": side,
		"pos": point,
		"radius": radius,
		"bombers": bombers,
		"offsets": offsets,
		"dir": Vector2(0.866, 0.5),
		"age": 0.0,
		"delay": float(m.get("delay", 5.0)),
		"beacon_acc": 0.0,
		"fly_sfx": false,
		"dropped": false,
	})
	return true

static func _cast_magsat(world, side: String, point: Vector2, radius: float, m: Dictionary) -> bool:
	_play_audio(world, str(m.get("audio", "r3sfx_p_sat")), point)
	NativeFx.spawn_particles(world, point, ["BeaconFlare", "BeaconSmoke"], 0.0, true)
	MapBridge.reveal_protocol_area(world, side, point, maxf(radius, 150.0), float(m.get("delay", 2.0)) + float(m.get("duration", 8.0)))
	_push_event(world, {
		"kind": "magnetic_satellite",
		"side": side,
		"pos": point,
		"radius": radius,
		"pull_radius": float(m.get("pull_radius", 45.0)),
		"rank": int(m.get("rank", 1)),
		"max_tier": int(m.get("max_tier", 1)),
		"lift_speed": float(m.get("lift_speed", 48.0)),
		"age": 0.0,
		"delay": float(m.get("delay", 2.0)),
		"duration": float(m.get("duration", 8.0)),
		"pulled_count": 0,
		"pull_sfx_cd": 0.0,
		"beacon_acc": 0.0,
		"fx_acc": 0.0,
		"started": false,
	})
	return true

static func _cast_singularity(world, side: String, point: Vector2, radius: float, m: Dictionary) -> bool:
	_play_audio(world, str(m.get("audio", "r3sfx_p_sat")), point)
	NativeFx.spawn_particles(world, point, ["BeaconFlare", "BeaconSmoke"], 0.0, true)
	MapBridge.reveal_protocol_area(world, side, point, radius, float(m.get("delay", 5.0)) + float(m.get("duration", 10.0)))
	_push_event(world, {
		"kind": "magnetic_singularity",
		"side": side,
		"pos": point,
		"radius": radius,
		"age": 0.0,
		"delay": float(m.get("delay", 5.0)),
		"duration": float(m.get("duration", 10.0)),
		"tick_acc": 0.0,
		"pull_sfx_cd": 0.0,
		"beacon_acc": 0.0,
		"fx_acc": 0.0,
		"started": false,
		"arm_targets": [],
	})
	return true

static func _push_event(world, ev: Dictionary) -> void:
	var seq: int = int(world.allied_state.get("ra3_protocol_uid_seq", 0)) + 1
	world.allied_state["ra3_protocol_uid_seq"] = seq
	ev["uid"] = seq
	world.allied_state.get_or_add(EVENTS_KEY, []).append(ev)

static func event_visible_to_ally(world, ev: Dictionary) -> bool:
	if not is_instance_valid(world): return false
	var pos: Vector2 = ev.get("pos", Vector2.ZERO)
	if world.position_visible_to("ally", pos): return true
	var ev_side := str(ev.get("side", ""))
	return not ev_side.is_empty() and BattleRequest.friendly("ally", ev_side)

static func _play_audio(world, key: String, pos: Vector2) -> void:
	if key.is_empty(): return
	if is_instance_valid(world) and world.has_method("position_visible_to"):
		if not world.position_visible_to("ally", pos) and not world.allied_state.get(STATE_KEY, {}).has("ally"):
			return
	Ra2Sfx.play(key, pos, false)

static func ensure_fx_node(world) -> void:
	MapBridge.ensure_presentation(world)

static func restore(world) -> void:
	if not is_instance_valid(world): return
	if not active_sides(world).is_empty() or not (world.allied_state.get(EVENTS_KEY, []) as Array).is_empty():
		ensure_fx_node(world)

## 每帧推进（由 battle._process 调用，delta 为战场步进 delta）。
static func tick(world, delta: float) -> void:
	if not is_instance_valid(world) or world.paused or world.ended or world.get_tree().paused: return
	var sides := active_sides(world)
	var events: Array = world.allied_state.get(EVENTS_KEY, [])
	if sides.is_empty() and events.is_empty(): return
	var dt := BattleClock.native_delta(delta)
	if dt <= 0.0: return
	ensure_fx_node(world)
	var rate := float(pack().get("rate", 1.0))
	for s in sides:
		var st := side_state(world, s, true)
		var threat_val := maxf(0.0, float(st.get("threat", 0.0)))
		var xp_mult := threat_xp_multiplier_for(threat_val)
		add_xp(world, s, rate * xp_mult * dt)
		if threat_val > 0.0:
			st["threat"] = maxf(0.0, threat_val - threat_decay_rate(threat_val) * dt)
		var cds: Dictionary = st.get_or_add("cooldowns", {})
		for slot in cds.keys():
			var left := float(cds[slot])
			if left > 0.0:
				cds[slot] = maxf(0.0, left - dt)
				if s == "ally" and left > 0.001 and cds[slot] <= 0.001 and can_cast_slot(world, s, slot):
					var entry := active_node_for_slot(world, s, slot)
					Ra2Sfx.play_protocol_eva(meta(entry.id).ready_voice)
		if s != "ally":
			_tick_ai_side(world, s, st, dt)
	_tick_actor_statuses(world, dt)
	_tick_events(world, dt)

static var _status_actors_by_bid: Dictionary = {} # int(world_id) -> Dictionary{actor_id: actor}

static func track_status_actor(actor) -> void:
	if not is_instance_valid(actor): return
	var world = actor.battle if actor is Building else actor._battle_world()
	if world == null: return
	var bid: int = world.get_instance_id()
	var bucket: Dictionary = _status_actors_by_bid.get(bid, {})
	if bucket.is_empty() and not _status_actors_by_bid.has(bid):
		_status_actors_by_bid[bid] = bucket
	var aid: int = actor._cached_instance_id if actor._cached_instance_id != 0 else actor.get_instance_id()
	bucket[aid] = actor

static func active_status_actors(world) -> Dictionary:
	if world == null: return {}
	var bid: int = world.get_instance_id()
	if not _status_actors_by_bid.has(bid):
		var bucket: Dictionary = {}
		for u_any in world.units:
			if not is_instance_valid(u_any): continue
			var u: Unit = u_any
			if u._dead or u.special.is_empty(): continue
			var sf := u._special_flags if u._sk_len == u.special.size() else u._sync_special_flags()
			if (sf & Unit._SF_PROTOCOL_FX) != 0:
				var uid: int = u._cached_instance_id if u._cached_instance_id != 0 else u.get_instance_id()
				bucket[uid] = u
		for b_any in world.buildings:
			if not is_instance_valid(b_any): continue
			var b: Building = b_any
			if b._dead or b.special.is_empty(): continue
			var bsf := b._b_sflags if b._b_sk_len == b.special.size() else b._sync_b_special_flags()
			if (bsf & Building._BSF_PROTOCOL_FX) != 0:
				var bid2: int = b._cached_instance_id if b._cached_instance_id != 0 else b.get_instance_id()
				bucket[bid2] = b
		_status_actors_by_bid[bid] = bucket
	return _status_actors_by_bid[bid]

## 刷新挂在单位与建筑上的协议状态（现金悬赏倒计时、毒素腐蚀 DOT 与路径留毒、磁力锁定衰减）。
static func _tick_actor_statuses(world, dt: float) -> void:
	var bucket := active_status_actors(world)
	if bucket.is_empty():
		return
	var drop_ids: Array = []
	for aid in bucket:
		var actor = bucket[aid]
		if not is_instance_valid(actor) or actor._dead or actor.hp <= 0.0 or actor.is_queued_for_deletion():
			drop_ids.append(aid)
			continue
		var sp: Dictionary = actor.special
		if sp.is_empty():
			drop_ids.append(aid)
			continue
		var is_unit := actor is Unit
		_tick_one_actor_status(world, actor, sp, dt, is_unit)
		if not sp.has("r3p_bounty") and not sp.has("r3p_mag_lock") and not sp.has("r3p_mag_lift") and not sp.has("r3p_irradiated") and not sp.has("bomb_target"):
			drop_ids.append(aid)
	for did in drop_ids:
		bucket.erase(did)

static func _tick_one_actor_status(world, actor, sp: Dictionary, dt: float, is_unit: bool) -> void:
	if sp.has("r3p_bounty"):
		var b: Dictionary = sp["r3p_bounty"]
		for owner in b.keys():
			b[owner].left -= dt
			if b[owner].left <= 0: b.erase(owner)
		if b.is_empty(): sp.erase("r3p_bounty")
	if sp.has("r3p_mag_lock"):
		var ml: float = float(sp["r3p_mag_lock"]) - dt
		if ml <= 0.0:
			sp.erase("r3p_mag_lock")
			if sp.has("r3p_mag_lift") and float(sp["r3p_mag_lift"]) > 0.0:
				# 磁力卫星提前结束但载具未到顶：平滑回落
				sp["r3p_mag_lift"] = maxf(0.0, float(sp["r3p_mag_lift"]) - 140.0 * dt)
				if float(sp["r3p_mag_lift"]) <= 0.01:
					sp.erase("r3p_mag_lift")
		else:
			sp["r3p_mag_lock"] = ml
	elif sp.has("r3p_mag_lift"):
		var lift := maxf(0.0, float(sp["r3p_mag_lift"]) - 160.0 * dt)
		if lift <= 0.01:
			sp.erase("r3p_mag_lift")
		else:
			sp["r3p_mag_lift"] = lift
	if sp.has("r3p_irradiated"):
		if actor.repairing:
			sp.erase("r3p_irradiated")
			return
		var irr: Dictionary = sp["r3p_irradiated"]
		irr["age"] = float(irr.get("age", 0.0)) + dt
		var acc := float(irr.get("dot_acc", 0.0)) + dt
		while acc >= 0.1:
			acc -= 0.1
			if not world.actor_alive(actor): break
			# 原版 PlayerPowerIrradiateTargetWeapon: 10 伤害 / 0.1s（按 RA3 辐射护甲倍率）
			apply_radiation_damage(world, actor, 10.0, str(irr.get("side", "ally")), true)
		irr["dot_acc"] = acc
		var fx_acc := float(irr.get("fx_acc", 0.0)) + dt
		if fx_acc >= 0.42:
			fx_acc = 0.0
			NativeFx.spawn_particles(world, actor.global_position, ["SovietToxic_Cloud"], 0.0, true)
		irr["fx_acc"] = fx_acc
		if not world.actor_alive(actor): return
		# 移动路径留毒（LineSegmentDamageUpdate: 距离 25*1.5=37.5，节点寿命 10s）
		if is_unit and actor.embarked_in == null and not actor.is_air_target():
			var last_pos: Vector2 = irr.get("trail_pos", actor.global_position)
			if actor.global_position.distance_to(last_pos) >= 37.5:
				irr["trail_pos"] = actor.global_position
				NativeFx.spawn_particles(world, actor.global_position, ["SovietToxic_Node", "SovietToxicCloudFlash", "SovietToxicCloudShimmer", "SovietToxicCloudPuddle"], 0.0, true)
				_push_event(world, {
						"kind": "radiation_field",
						"subtype": "trail",
						"side": str(irr.get("side", "ally")),
						"pos": actor.global_position,
						"radius": 37.5,
						"age": 0.0,
						"duration": 10.0,
						"interval": 0.1,
						"tick_acc": 0.0,
						"fx_acc": 0.0,
						"damage": 10.0,
						"skip_irradiated": true,
					})

static func _tick_events(world, dt: float) -> void:
	var events: Array = world.allied_state.get(EVENTS_KEY, [])
	if events.is_empty(): return
	for i in range(events.size() - 1, -1, -1):
		var ev: Dictionary = events[i]
		ev["age"] = float(ev.get("age", 0.0)) + dt
		var done := false
		match str(ev.get("kind", "")):
			"bounty_pulse", "toxic_hit", "orbital_blast", "reactor_nuke_blast":
				done = float(ev["age"]) >= float(ev.get("duration", 1.0))
			"orbital_strike":
				done = _tick_orbital_strike(world, ev, dt)
			"desolator_strike":
				done = _tick_desolator_strike(world, ev, dt)
			"radiation_field":
				done = _tick_radiation_field(world, ev, dt)
			"magnetic_satellite":
				done = _tick_magnetic_satellite(world, ev, dt)
			"magnetic_singularity":
				done = _tick_magnetic_singularity(world, ev, dt)
			_:
				done = true
		if done:
			events.remove_at(i)
	sync_water(world,events)
	if events.is_empty():
		world.allied_state.erase(EVENTS_KEY)

static func sync_water(world, events: Array) -> void:
	MapBridge.sync_water_implosions(world, events)

static func _tick_orbital_strike(world, ev: Dictionary, dt: float) -> bool:
	var age := float(ev["age"])
	var delay := float(ev.get("delay", 3.0))
	var side := str(ev.get("side", "ally"))
	var center: Vector2 = ev["pos"]
	var rank := int(ev.get("rank", 1))
	if age < delay:
		var bacc := float(ev.get("beacon_acc", 0.0)) + dt
		if bacc >= 0.45:
			bacc = 0.0
			NativeFx.spawn_particles(world, center, ["BeaconFlare", "BeaconSmoke"], 0.0, true)
		ev["beacon_acc"] = bacc
	var bodies: Array = ev.get("falling_bodies", [])
	if bodies.is_empty():
		if age < delay:
			return false
		var radius := float(ev.get("radius", 112.5))
		var main_count := int(ev.get("main_count", 1))
		var main_done := int(ev.get("main_done", 0))
		while main_done < main_count and age >= delay + float(main_done) * 0.45:
			var offset := Vector2.ZERO if main_count == 1 else Vector2((-38.0 if main_done == 0 else 38.0), (-18.0 if main_done == 0 else 18.0))
			_orbital_explode(world, side, center + offset, radius, float(ev.get("main_damage", 300.0)), float(ev.get("main_taper", 75.0)), true, rank, "")
			main_done += 1
			ev["main_done"] = main_done
		return main_done >= main_count and age >= delay + 1.4
	var any_pending := false
	var last_impact := delay
	for body: Dictionary in bodies:
		var t0 := float(body.get("start_age", 0.0))
		var t1 := float(body.get("impact_age", delay))
		last_impact = maxf(last_impact, t1)
		if bool(body.get("hit", false)):
			continue
		any_pending = true
		if age < t0:
			continue
		var bkind := str(body.get("kind", "sat1"))
		var pinfo := NativeFx.orbital_body_pose(body, age)
		var pos_now: Vector2 = pinfo.pos
		var h_now := float(pinfo.height)
		var dir_now: Vector2 = pinfo.dir
		if not bool(body.get("fly_sfx", false)):
			body["fly_sfx"] = true
			if bkind == "meteor":
				_play_audio(world, "r3sfx_pf_orbit_meteor_fly", pos_now)
			elif bkind == "sat3":
				_play_audio(world, "r3sfx_pf_orbit_sat_fly", pos_now)
			else:
				_play_audio(world, "r3sfx_pf_orbit_debris_fly", pos_now)
		var tacc := float(body.get("trail_acc", 0.0)) + dt
		var interval := 0.14 if bkind == "meteor" else 0.11
		if tacc >= interval:
			tacc = 0.0
			var w3d := Vector3.INF
			if Ra3World3DStage.is_active_for(world):
				var sc3: float = 1.5 / maxf(0.01, float(world.stage_3d.world_px_per_3d))
				w3d = world.stage_3d.world_2d_to_3d(pos_now, true, h_now * sc3)
			var trail_pos := pos_now + Iso.lift_world_offset(h_now * 1.5) if not Ra3World3DStage.is_active_for(world) else pos_now
			if bkind == "meteor":
				NativeFx.spawn_particles(world, trail_pos, ["SovietOrbitalDebrisTinyFire", "SovietOrbitalDebrisTinyGlow", "SovietOrbitalDebrisTinySparks"], dir_now.angle(), true, w3d)
			elif bkind == "sat3":
				NativeFx.spawn_particles(world, trail_pos, ["SovietOrbitalDebrisLargeFire", "SovietOrbitalDebrisLargeGlow", "SovietOrbitalDebrisLargeSmoke", "SovietOrbitalDebrisLargeSparks"], dir_now.angle(), true, w3d)
			else:
				NativeFx.spawn_particles(world, trail_pos, ["SovietOrbitalDebrisFire", "SovietOrbitalDebrisGlow", "SovietOrbitalDebrisSmoke", "SovietOrbitalDebrisSparks"], dir_now.angle(), true, w3d)
		body["trail_acc"] = tacc
		if bkind != "meteor" and h_now > 15.0 and h_now < 220.0:
			for actor in MODES.nearby(world, pos_now, 24.0):
				if world.actor_alive(actor) and actor is Unit and actor.is_air_target() and not actor.special.has("iron_left"):
					actor.receive_hit(9999.0, "explosive", {"protocol_side": side}, null)
		if age >= t1:
			body["hit"] = true
			var hit_pos: Vector2 = body.target_pos
			if bkind == "meteor":
				_play_audio(world, "r3sfx_pf_orbit_meteor_hit", hit_pos)
				NativeFx.spawn_fx_list(world, hit_pos, "FX_OrbitalFlamingMeteorImpactExplosion", dir_now.angle())
				NativeFx.spawn_particles(world, hit_pos, ["SovietOrbitalDebrisTinyFire", "SovietOrbitalDebrisTinySparks"], dir_now.angle(), true)
			else:
				var body_rank := int(body.get("rank", rank))
				var su := str(body.get("unit_id", "")) if bkind == "stored_unit" else ""
				_orbital_explode(world, side, hit_pos, float(body.get("radius", 30.0)), float(body.get("damage", 200.0)), float(body.get("taper", 0.0)), bool(body.get("major", false)), body_rank, su, dir_now)
	return not any_pending and age >= last_impact + 1.2

static func _orbital_explode(world, side: String, pos: Vector2, radius: float, max_dmg: float, taper: float, major: bool, rank := 1, stored_unit := "", dir := Vector2.RIGHT) -> void:
	var over_water: bool = world.in_water_world(pos)
	if major and rank >= 3:
		_play_audio(world, "r3sfx_pf_orbit_sat_hit1", pos)
		_play_audio(world, "r3sfx_pf_orbit_sat_hit2", pos)
		NativeFx.spawn_fx_list(world, pos, "FX_OrbitalDebrisLvl3", dir.angle())
	else:
		_play_audio(world, "r3sfx_pf_exp_large" if major else "r3sfx_p_orbit", pos)
		NativeFx.spawn_fx_list(world, pos, "FX_OrbitalDebrisLvl1", dir.angle())
	if over_water:
		_play_audio(world, "r3sfx_pf_orbit_water", pos)
	if not stored_unit.is_empty():
		var uw := Ra3Wreck.spawn_from(world, stored_unit, pos, dir.angle(), dir * 95.0)
		if uw == null:
			NativeFx.spawn_satellite_wreck(world, 1, pos, dir.angle(), dir * 95.0)
	elif major:
		NativeFx.spawn_satellite_wreck(world, rank, pos, dir.angle(), dir * 110.0)
	else:
		NativeFx.spawn_satellite_wreck(world, 1, pos, dir.angle(), dir * 80.0)
	MapBridge.reveal_protocol_area(world, side, pos, maxf(radius, 120.0), 4.0)
	_push_event(world, {
		"kind": "orbital_blast", "side": side, "pos": pos, "radius": radius,
		"age": 0.0, "duration": 1.1 if major else 0.55, "major": major,
	})
	if world.has_method("trigger_camera_shake") and world.position_visible_to("ally", pos):
		world.trigger_camera_shake(12.0 if (major and rank >= 3) else (9.0 if major else 4.0), 0.42 if major else 0.16)
	# 原版 SovietOrbitalRefuse Warhead: RadiusDamageAffects="ALLIES ENEMIES NEUTRALS"
	for actor in MODES.nearby(world, pos, radius):
		if not world.actor_alive(actor): continue
		if actor is Unit and (actor.embarked_in != null or actor.is_air_target() or NavalContact.submerged(actor)): continue
		var dist: float = actor.global_position.distance_to(pos)
		var reach: float = radius + float(actor.radius)
		if dist > reach: continue
		var edge := maxf(0.0, dist - float(actor.radius))
		var frac := clampf(edge / maxf(1.0, radius), 0.0, 1.0)
		var dmg := lerpf(max_dmg, taper, frac)
		if dmg > 0.0:
			actor.receive_hit(dmg, "explosive", {"protocol_side": side}, null)

static func _tick_desolator_strike(world, ev: Dictionary, dt: float) -> bool:
	var age := float(ev["age"])
	var delay := float(ev.get("delay", 5.0))
	var center: Vector2 = ev["pos"]
	if age < delay:
		var bacc := float(ev.get("beacon_acc", 0.0)) + dt
		if bacc >= 0.45:
			bacc = 0.0
			NativeFx.spawn_particles(world, center, ["BeaconFlare", "BeaconSmoke"], 0.0, true)
		ev["beacon_acc"] = bacc
	if not bool(ev.get("fly_sfx", false)) and age >= delay - 1.9:
		ev["fly_sfx"] = true
		_play_audio(world, "r3sfx_pf_bomber_fly", center)
	if not bool(ev.get("dropped", false)) and age >= delay:
		ev["dropped"] = true
		var side := str(ev.get("side", "ally"))
		var radius := float(ev.get("radius", 225.0))
		_play_audio(world, "r3sfx_pf_desol_explo", center)
		for off in ev.get("offsets", [Vector2.ZERO]):
			var drop_pos: Vector2 = center + (off as Vector2)
			MapBridge.reveal_protocol_area(world, side, drop_pos, radius, 10.0)
			NativeFx.spawn_fx_list(world, drop_pos, "FX_SovDesolatorDisperse")
			NativeFx.spawn_fx_list(world, drop_pos, "FX_SovDesolatorDecal")
			NativeFx.spawn_particles(world, drop_pos, ["Soviet_Desolator", "Soviet_Desolator02", "Soviet_Desolator03", "Soviet_Desolator04"], 0.0, true)
			_push_event(world, {
				"kind": "radiation_field",
				"subtype": "bomb",
				"side": side,
				"pos": drop_pos,
				"radius": radius,
				"age": 0.0,
				"duration": 30.0,
				"interval": 0.1,
				"tick_acc": 0.0,
				"fx_acc": 0.0,
				"damage": 20.0,
				"damage_garrison": true,
				"skip_irradiated": false,
			})
	return age >= delay + 2.4

static func _tick_radiation_field(world, ev: Dictionary, dt: float) -> bool:
	var age := float(ev["age"])
	var dur := float(ev.get("duration", 30.0))
	var interval := maxf(0.05, float(ev.get("interval", 0.1)))
	var acc := float(ev.get("tick_acc", 0.0)) + dt
	var center: Vector2 = ev["pos"]
	var radius := float(ev.get("radius", 120.0))
	var dmg := float(ev.get("damage", 20.0))
	var side := str(ev.get("side", "ally"))
	var skip_irr := bool(ev.get("skip_irradiated", false))
	var dmg_garrison := bool(ev.get("damage_garrison", false))
	var subtype := str(ev.get("subtype", "bomb"))
	var fx_acc := float(ev.get("fx_acc", 0.0)) + dt
	var fx_step := 0.85 if subtype == "trail" else 0.62
	if fx_acc >= fx_step and age < dur - 0.8:
		fx_acc = 0.0
		if subtype == "bomb":
			NativeFx.spawn_particles(world, center, ["Soviet_Desolator", "Soviet_Desolator02", "Soviet_Desolator03", "Soviet_Desolator04"], 0.0, true)
		elif subtype == "death":
			NativeFx.spawn_particles(world, center, ["SovietToxic_Cloud", "SovietToxicCloudShimmer"], 0.0, true)
		else:
			NativeFx.spawn_particles(world, center, ["SovietToxic_Node", "SovietToxicCloudFlash"], 0.0, true)
	ev["fx_acc"] = fx_acc
	while acc >= interval:
		acc -= interval
		for actor in MODES.nearby(world, center, radius):
			if not world.actor_alive(actor): continue
			if actor.global_position.distance_to(center) > radius + float(actor.radius): continue
			if actor is Building:
				if dmg_garrison:
					for occ in actor.special.get("occupants", []).duplicate():
						if world.actor_alive(occ) and AlliedAbilities.infantry(occ):
							occ.receive_hit(10.0, "radiation", {"protocol_side": side}, null)
							break
				continue
			if actor is Unit:
				if actor.embarked_in != null or actor.is_air_target() or NavalContact.submerged(actor): continue
				if skip_irr and actor.special.has("r3p_irradiated"): continue
				apply_radiation_damage(world, actor, dmg, side, false)
	ev["tick_acc"] = acc
	return age >= dur

## 依据 RA3 SDK GlobalData/Armor.xml 的 RADIATION 护甲倍率结算辐射伤害：
## 步兵 100%，载具/水面船只 5%，建筑与恐怖机器人 0%，铁幕免疫。
static func apply_radiation_damage(world, actor, base_damage: float, caster_side: String, is_host_dot: bool) -> float:
	if not world.actor_alive(actor) or base_damage <= 0.0: return 0.0
	if actor.special.has("iron_left"): return 0.0
	var mult := 0.0
	if actor is Building:
		# 毒素腐蚀直击建筑时在原版仍留标记等待死亡/移动，建筑对 RADIATION 护甲 0%
		mult = 0.0
	elif actor is Unit:
		if actor.unit_id == "R3S_DRONE" and not is_host_dot:
			mult = 0.0
		elif AlliedAbilities.infantry(actor):
			mult = 1.0
		else:
			mult = 0.05
	var final := base_damage * mult
	if final <= 0.0: return 0.0
	actor.receive_hit(final, "radiation", {"protocol_side": caster_side}, null)
	return final

static func vehicle_tier(u: Unit) -> int:
	if u.unit_id in ["R3S_MCV", "R3S_V4", "R3S_DREAD", "R3S_GRIND", "R3APOC", "R3FUTURE"]: return 3
	if u.unit_id in ["R3S_DRONE", "R3S_TROOP"]: return 1
	if u.data.has("tech_level"):
		return clampi(int(u.data.get("tech_level", 1)), 1, 3)
	if u.unit_id in ["MCV", "AMCV", "SMCV", "PCV", "APOC", "MTNK2", "BFRT", "DRED", "CARRIER"]:
		return 3
	var cost := float(u.data.get("cost", 800))
	if cost <= 950.0: return 1
	if cost <= 1500.0: return 2
	return 3

static func _magsat_valid_victim(world, u, max_tier: int) -> bool:
	if not world.actor_alive(u) or not (u is Unit): return false
	if u.embarked_in != null or u.is_air_target() or NavalContact.submerged(u): return false
	# 原版 MagneticSatelliteEffect.xml: 含 VEHICLE，另显式包含 SovietScoutVehicle (R3S_DRONE) 与 SovietHeavyAntiVehicleInfantry (R3S_TROOP)
	if AlliedAbilities.infantry(u) and u.unit_id != "R3S_TROOP": return false
	if u.special.has("iron_left") or u.special.has("hero_wreck"): return false
	if u.special.has("academy_hero") and max_tier < 3: return false
	return vehicle_tier(u) <= max_tier

static func _tick_magnetic_satellite(world, ev: Dictionary, dt: float) -> bool:
	var age := float(ev["age"])
	var delay := float(ev.get("delay", 2.0))
	var duration := float(ev.get("duration", 8.0))
	var center: Vector2 = ev["pos"]
	if age < delay:
		var bacc := float(ev.get("beacon_acc", 0.0)) + dt
		if bacc >= 0.45:
			bacc = 0.0
			NativeFx.spawn_particles(world, center, ["BeaconFlare", "BeaconSmoke"], 0.0, true)
		ev["beacon_acc"] = bacc
		return false
	var side := str(ev.get("side", "ally"))
	var rank := clampi(int(ev.get("rank", 1)), 1, 3)
	if not bool(ev.get("started", false)):
		ev["started"] = true
		_play_audio(world, "r3sfx_pf_magsat_loop", center)
	var fx_acc := float(ev.get("fx_acc", 0.0)) + dt
	if fx_acc >= 0.35:
		fx_acc = 0.0
		var on_water: bool = world.in_water_world(center)
		var ps := ["FXMagneticSatelliteMistLevel%d" % rank] if on_water else ["FXMagneticSatelliteMotesLevel%d" % rank, "FXMagneticSatelliteDustLevel%d" % rank]
		NativeFx.spawn_particles(world, center, ps, 0.0, true)
	ev["fx_acc"] = fx_acc
	var pull_r := float(ev.get("pull_radius", 45.0))
	var max_tier := int(ev.get("max_tier", 1))
	var lift_speed := float(ev.get("lift_speed", 48.0))
	ev["pull_sfx_cd"] = maxf(0.0, float(ev.get("pull_sfx_cd", 0.0)) - dt)
	var pulled_any := false
	for actor in MODES.nearby(world, center, pull_r + 18.0):
		if not _magsat_valid_victim(world, actor, max_tier): continue
		var d: float = actor.global_position.distance_to(center)
		if d > pull_r + float(actor.radius): continue
		pulled_any = true
		actor.order_stop()
		actor.velocity = Vector2.ZERO
		actor._spd_cur = 0.0
		actor.stun(0.35 * BattleClock.NORMAL_SCALE)
		actor.special["r3p_mag_lock"] = 0.35
		actor.global_position = actor.global_position.move_toward(center, 95.0 * dt)
		var lift := float(actor.special.get("r3p_mag_lift", 0.0)) + lift_speed * dt
		actor.special["r3p_mag_lift"] = lift
		track_status_actor(actor)
		actor.queue_redraw()
		if lift >= 185.0:
			var st := side_state(world, side, true)
			var store: Array = st.get_or_add("orbit_store", [])
			if store.size() < 20:
				store.append(actor.unit_id)
			ev["pulled_count"] = int(ev.get("pulled_count", 0)) + 1
			actor.special.erase("r3p_mag_lift")
			actor.special.erase("r3p_mag_lock")
			actor._die(null, true)
	if pulled_any and float(ev["pull_sfx_cd"]) <= 0.0:
		_play_audio(world, "r3sfx_p_pull", center)
		ev["pull_sfx_cd"] = 2.4
	if age >= delay + duration:
		_play_audio(world, "r3sfx_pf_magsat_end", center)
		return true
	return false

# VacuumBombEffect.xml uses GatherEjectUpdate and a separate structure-only pulse.
# SDK GatherEjectUpdate, normalized to the 30 Hz source clock. Integrate
# the radial acceleration analytically to keep varying step sizes equivalent.
static func gather_position(p: Vector2, center: Vector2, elapsed: float, step: float) -> Vector2:
	var offset := p-center
	var acceleration := 0.01 * 30.0 * 30.0 * 1.5
	var travel := (48.0 + acceleration * (elapsed-0.5*step))*step
	var turn := 0.1*30.0*step*clampf(1.0-offset.length()/300.0,0.0,1.0)
	return center+offset.rotated(turn).limit_length(maxf(0.0,offset.length()-travel))

static func _tick_vacuum(world, ev: Dictionary, dt: float) -> bool:
	var elapsed := float(ev.age) - float(ev.delay)
	if elapsed < 0.0: return false
	var center: Vector2 = ev.pos
	if not ev.get("vacuum_started",false):
		ev.vacuum_started = true
		ev.over_water = world.in_water_world(center)
		_play_audio(world,"r3sfx_vacuum_start",center)
	if elapsed >= 5.0 and not ev.get("vacuum_flash",false):
		ev.vacuum_flash = true
		_play_audio(world,"r3sfx_vacuum_flash",center)
	var radius := float(ev.radius)
	var pulse_radius := radius*1.5
	var step := maxf(0.0,minf(elapsed,float(ev.duration))-maxf(0.0,elapsed-dt))
	var acc := float(ev.get("tick_acc",0.0))+step
	var pulses := floori((acc+0.000001)/0.25)
	ev.tick_acc = maxf(0.0,acc-pulses*0.25)
	var done := elapsed >= float(ev.duration)
	for actor in MODES.nearby(world,center,pulse_radius):
		if not world.actor_alive(actor) or actor.special.has("iron_left"): continue
		var dist: float = actor.global_position.distance_to(center)
		if actor is Building:
			if dist > pulse_radius+actor.radius or actor.special.has("force_shield_left"): continue
			var amount := lerpf(45.0,15.0,clampf(dist/pulse_radius,0.0,1.0))
			for i in pulses:
				if not world.actor_alive(actor): break
				actor.receive_hit(amount,"explosive",{"protocol_side":ev.side},null)
			continue
		if not actor is Unit or dist > radius+actor.radius or actor.embarked_in != null or NavalContact.submerged(actor): continue
		actor.order_stop()
		actor.velocity = Vector2.ZERO
		actor._spd_cur = 0.0
		actor.stun(0.4*BattleClock.NORMAL_SCALE)
		actor.special.r3p_mag_lock = 0.4
		actor.special.r3p_mag_lift = move_toward(float(actor.special.get("r3p_mag_lift",0.0)),112.5,step*150.0)
		if dist < 36.0 or done:
			actor.receive_hit(99999.0,"explosive",{"protocol_side":ev.side},null)
			continue
		actor.global_position = gather_position(actor.global_position,center,elapsed,step)
		actor.queue_redraw()
	return done

static func _tick_magnetic_singularity(world, ev: Dictionary, dt: float) -> bool:
	if ev.get("vacuum",false): return _tick_vacuum(world,ev,dt)
	var age := float(ev["age"])
	var delay := float(ev.get("delay", 5.0))
	var duration := float(ev.get("duration", 10.0))
	var center: Vector2 = ev["pos"]
	if age < delay:
		var bacc := float(ev.get("beacon_acc", 0.0)) + dt
		if bacc >= 0.45:
			bacc = 0.0
			NativeFx.spawn_particles(world, center, ["BeaconFlare", "BeaconSmoke"], 0.0, true)
		ev["beacon_acc"] = bacc
		return false
	var side := str(ev.get("side", "ally"))
	var radius := float(ev.get("radius", 300.0))
	if not bool(ev.get("started", false)):
		ev["started"] = true
		_play_audio(world, "r3sfx_pf_sing_fire", center)
		NativeFx.spawn_particles(world, center, ["TeslaSingularityCoreDistortion", "TeslaSingularityCoreFlare", "TeslaSingularityCoreLight", "TeslaSingularityCoreLightning"], 0.0, true)
	var fx_acc := float(ev.get("fx_acc", 0.0)) + dt
	if fx_acc >= 0.45:
		fx_acc = 0.0
		NativeFx.spawn_particles(world, center, ["TeslaSingularityCoreFlare", "TeslaSingularityCoreLightning"], 0.0, true)
	ev["fx_acc"] = fx_acc
	ev["pull_sfx_cd"] = maxf(0.0, float(ev.get("pull_sfx_cd", 0.0)) - dt)
	var acc := float(ev.get("tick_acc", 0.0)) + dt
	var do_dmg := false
	if acc >= 0.25:
		acc -= 0.25
		do_dmg = true
	ev["tick_acc"] = acc
	var pulled_any := false
	var arm_targets: Array = []
	for actor in MODES.nearby(world, center, radius):
		if not world.actor_alive(actor): continue
		var d: float = actor.global_position.distance_to(center)
		if d > radius + float(actor.radius): continue
		if actor.special.has("iron_left"): continue
		if arm_targets.size() < 8:
			arm_targets.append(actor.global_position)
		if actor is Building:
			if do_dmg and not actor.special.has("force_shield_left"):
				actor.receive_hit(18.0, "electric", {"protocol_side": side}, null)
			continue
		if not (actor is Unit): continue
		if actor.embarked_in != null or actor.is_air_target() or NavalContact.submerged(actor): continue
		pulled_any = true
		actor.order_stop()
		actor.velocity = Vector2.ZERO
		actor._spd_cur = 0.0
		actor.stun(0.4 * BattleClock.NORMAL_SCALE)
		actor.special["r3p_mag_lock"] = 0.4
		track_status_actor(actor)
		var pull_spd := lerpf(155.0, 65.0, clampf(d / maxf(1.0, radius), 0.0, 1.0))
		actor.global_position = actor.global_position.move_toward(center, pull_spd * dt)
		actor.queue_redraw()
		if do_dmg:
			if AlliedAbilities.infantry(actor) and actor.unit_id != "R3S_DRONE":
				actor.receive_hit(maxf(55.0, float(actor.max_hp) * 0.45), "electric", {"protocol_side": side}, null)
			else:
				actor.receive_hit(14.0, "electric", {"protocol_side": side}, null)
	ev["arm_targets"] = arm_targets
	if pulled_any and float(ev["pull_sfx_cd"]) <= 0.0:
		_play_audio(world, "r3sfx_p_pull", center)
		ev["pull_sfx_cd"] = 2.6
	return age >= delay + duration

## 被动 0：碾压强化（Crush Puppies）——己方载具碾压敌方单位回复目标 50% 最大生命。
static func on_crush(crusher: Unit, victim) -> void:
	if not is_instance_valid(crusher) or not is_instance_valid(victim): return
	var world := crusher._battle_world()
	if not is_instance_valid(world): return
	if not has_unlocked(world, crusher.side, "PlayerTech_Soviet_CrushPuppies"): return
	var heal_amt := float(victim.max_hp) * 0.5
	if heal_amt > 0.0:
		crusher.heal(heal_amt, crusher, true)

## 治疗或维修清除毒素腐蚀（原版 RemoveIfHealed="true" / ForbiddenParentStatus="UNDERGOING_REPAIR"）。
static func on_healed(actor) -> void:
	if is_instance_valid(actor) and actor.special.has("r3p_irradiated"):
		actor.special.erase("r3p_irradiated")

## 单位或建筑死亡钩子：
## 1) 现金悬赏 25% 造价返现
## 2) 毒素腐蚀死亡释放 30s 剧毒区域
## 3) 恐怖机器人奇袭（己方载具死亡 20% 原地生成 R3S_DRONE）
## 4) 击杀敌方与己方阵亡按起义时刻 1.1 零售版 RedAlertTemplate 推进威胁值（威胁区倍率决定时间协议经验增速，不再直加击杀经验）
static func on_actor_died(world, actor, killer, temporal_erasure := false) -> void:
	if not is_instance_valid(world) or not is_instance_valid(actor): return
	var sp: Dictionary = actor.special
	# 1. 现金悬赏返现
	if sp.has("r3p_bounty"):
		var b: Dictionary = sp["r3p_bounty"]
		for owner_side in b:
			var gain := roundf(float(actor.data.get("cost",0.0))*float(b[owner_side].refund))
			if gain <= 0.0: continue
			world.credit_side(owner_side, gain)
			_play_audio(world, "r3sfx_p_bounty", actor.global_position)
			if owner_side == "ally":
				Events.emit_message("现金悬赏返还 +$%d" % int(gain), Color(1.0, 0.9, 0.35))
		sp.erase("r3p_bounty")
	# 2. 毒素腐蚀死亡爆发 + 毒云（Weapon_IrradiatedTargetDieOneShot 5000 辐射伤 + DesolatorField_IrradiatedTargetDeath 30s）
	if not temporal_erasure and sp.has("r3p_irradiated"):
		var irr: Dictionary = sp["r3p_irradiated"]
		var irr_side := str(irr.get("side", "ally"))
		var die_pos: Vector2 = actor.global_position
		sp.erase("r3p_irradiated")
		_play_audio(world, "r3sfx_pf_desol_explo", die_pos)
		NativeFx.spawn_particles(world, die_pos, ["SovietToxic_XP", "SovietToxicXP_Embers"], 0.0, true)
		for victim in MODES.nearby(world, die_pos, 120.0):
			if victim == actor or not world.actor_alive(victim): continue
			if victim is Unit and (victim.embarked_in != null or victim.is_air_target() or NavalContact.submerged(victim)): continue
			if victim.global_position.distance_to(die_pos) <= 120.0 + float(victim.radius):
				apply_radiation_damage(world, victim, 5000.0, irr_side, false)
		_push_event(world, {
			"kind": "radiation_field",
			"subtype": "death",
			"side": irr_side,
			"pos": die_pos,
			"radius": 120.0,
			"age": 0.0,
			"duration": 30.0,
			"interval": 0.5,
			"tick_acc": 0.0,
			"fx_acc": 0.0,
			"damage": 20.0,
			"damage_garrison": false,
			"skip_irradiated": false,
		})
		ensure_fx_node(world)
	# 3. 恐怖机器人奇袭（原版 SovietTerrorDroneSpawnUpgradePlayerPower：全部己方地面/两栖载具正常阵亡 20% 原地生成 R3S_DRONE）
	if not temporal_erasure and actor is Unit and actor.unit_id in TERROR_EGG_VEHICLES:
		if has_unlocked(world, actor.side, "PlayerTech_Soviet_TerrorDroneEggs"):
			var roll := test_force_drone_roll if test_force_drone_roll >= 0.0 else randf()
			if roll < 0.20:
				var drone = world.spawn_unit("R3S_DRONE", actor.side, actor.global_position)
				if is_instance_valid(drone):
					drone.special["r3p_egg_spawn"] = true
					_play_audio(world, "r3sfx_pf_drone_egg", actor.global_position)
	# 4. 威胁值（按起义时刻 1.1 零售版 BaseRedAlert：击杀 +0.75×造价，阵亡 +3.0×造价；协议经验仅随时间按警戒区 1.0×/1.5×/2.0× 积累）
	var scoreable: bool = actor.side != "neutral" and not sp.get("house_eliminated", false) and not sp.has("expansion_temporary") and not AlliedAbilities.flag(actor, "DontScore")
	if scoreable and actor is Unit and actor.unit_id in world.SUPPORT_FLIGHTS:
		scoreable = false
	var cost_val := maxf(0.0, float(actor.data.get("cost", 0.0)))
	var tcfg := threat_cfg()
	if scoreable and cost_val > 0.0 and enabled_for(world, actor.side):
		add_threat(world, actor.side, cost_val * float(tcfg.get("death_mult", 3.0)))
	var killer_side := _resolve_killer_side(killer)
	if killer_side != "" and not BattleRequest.friendly(killer_side, actor.side) and enabled_for(world, killer_side):
		if scoreable and cost_val > 0.0:
			add_threat(world, killer_side, cost_val * float(tcfg.get("kill_mult", 0.75)))

static func _resolve_killer_side(killer) -> String:
	if killer == null or not is_instance_valid(killer): return ""
	if killer is Projectile:
		return str(killer.owner_side)
	if killer is Unit or killer is Building:
		return str(killer.side)
	return ""

## AI 自动加点与施放机密协议（用于对手或友军 AI 选择苏联 (RA3) 时）。
static func _tick_ai_side(world, side: String, st: Dictionary, dt: float) -> void:
	var timer := float(st.get("ai_timer", 4.0)) - dt
	if timer > 0.0:
		st["ai_timer"] = timer
		return
	st["ai_timer"] = 4.5
	# 1. 有协议点时按战术优先序自动解锁
	if int(st.get("points", 0)) > 0:
		var order := [2, 1, 0, 5, 4, 3, 8, 7, 6, 11, 10, 9, 13, 14, 12]
		for idx in order:
			if can_unlock(world, side, idx).ok:
				unlock(world, side, idx)
				break
	# 2. 检查就绪主动协议并在合适敌方目标处释放
	var slots := active_slot_nodes(world, side)
	if slots.is_empty(): return
	for entry in slots:
		var slot := str(entry.get("slot", ""))
		if not can_cast_slot(world, side, slot): continue
		if slot == "irradiate":
			var target = _ai_best_single_target(world, side)
			if target != null:
				cast_slot(world, side, slot, target.global_position, target)
				return
		else:
			var radius := maxf(75.0, float(entry.get("radius", 150.0)))
			var cluster := _ai_best_cluster(world, side, radius, slot == "magsat")
			if cluster.score >= 2:
				cast_slot(world, side, slot, cluster.pos)
				return

static func _ai_best_single_target(world, side: String):
	var best = null
	var best_val := 0.0
	for u in world.units:
		if not _valid_irradiate_actor(world, u, side): continue
		if u.special.has("r3p_irradiated"): continue
		var v := float(u.data.get("cost", 100.0))
		if v > best_val:
			best_val = v
			best = u
	return best

static func _ai_best_cluster(world, side: String, radius: float, vehicles_only: bool) -> Dictionary:
	var best_pos := Vector2.ZERO
	var best_score := 0
	var candidates := []
	for u in world.units:
		if not world.actor_alive(u) or BattleRequest.friendly(side, u.side) or not world.actor_visible_to(side,u): continue
		if u.embarked_in != null or u.is_air_target() or NavalContact.submerged(u): continue
		if vehicles_only and AlliedAbilities.infantry(u): continue
		candidates.append(u)
	if not vehicles_only:
		for b in world.buildings:
			if world.actor_alive(b) and not BattleRequest.friendly(side, b.side) and world.actor_visible_to(side,b):
				candidates.append(b)
	for c in candidates:
		var p: Vector2 = c.global_position
		var score := 0
		for other in candidates:
			if other.global_position.distance_to(p) <= radius:
				score += 2 if (other is Building) else 1
		if score > best_score:
			best_score = score
			best_pos = p
	return {"pos": best_pos, "score": best_score}
