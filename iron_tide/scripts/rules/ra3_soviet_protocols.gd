extends RefCounted
## RA3 苏联指挥官机密协议（Top Secret Protocols）规则引擎。
## 数据源：data/ra3_soviet_protocols.json（RA3 SDK PlayerTechStore_Soviet 15 节点）与 data/ra3_t1_protocol_audio.json。
## 所有状态均存入 world.allied_state 与 actor.special，天然支持战局快照保存与恢复。

const PACK_FILE := "ra3_soviet_protocols.json"
const STATE_KEY := "ra3_protocols"
const EVENTS_KEY := "ra3_protocol_events"
const FX_SCRIPT := preload("res://scripts/units/ra3_protocol_fx.gd")
const MODES := preload("res://scripts/units/ra3_soviet_modes.gd")

const COL_NAMES := ["装甲与磁能", "奇袭与轨道", "经济与生化"]

## 15 个协议的中文元信息、槽位归属、颜色与原版 XML 参数补充。
## 索引严格对应 data/ra3_soviet_protocols.json 的 nodes[0..14]。
const META := {
	"PlayerTech_Soviet_CrushPuppies": {
		"name": "碾压强化", "short": "碾压强化", "col": 0, "slot": "",
		"desc": "被动：己方载具碾压敌方单位时，按目标最大生命值的 50% 回复自身生命。",
		"color": "#ff8f3a",
	},
	"PlayerTech_Soviet_TerrorDroneEggs": {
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
		"desc": "主动（地点）：3 秒预警后砸落卫星残骸（主伤 300）并倾泻轨道库额外残骸（最多 3 枚）。",
		"color": "#ff7038", "delay": 3.0, "main_count": 1, "main_damage": 300.0, "main_taper": 75.0, "max_shots": 3, "audio": "r3sfx_p_orbit",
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
		"desc": "主动（地点）：6 秒预警后砸落 2 枚重型卫星残骸（各 500 伤）并倾泻轨道库残骸（最多 5 枚）。",
		"color": "#ff5b2b", "delay": 6.0, "main_count": 2, "main_damage": 500.0, "main_taper": 125.0, "max_shots": 5, "audio": "r3sfx_p_orbit",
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
		"desc": "主动（地点）：9 秒预警后砸落巨型空间站残骸（1500 伤）并倾泻轨道库残骸（最多 7 枚）。",
		"color": "#ff3824", "delay": 9.0, "main_count": 1, "main_damage": 1500.0, "main_taper": 375.0, "max_shots": 7, "audio": "r3sfx_p_orbit",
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
	var orange := float(cfg.get("orange", 12500.0))
	var red := float(cfg.get("red", 37500.0))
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
		"red": return float(cfg.get("decay_red", 300.0))
		"orange": return float(cfg.get("decay_orange", 150.0))
		_: return float(cfg.get("decay_yellow", 50.0))

## 将威胁值按原版 1x/2x/3x 分区映射到 0..14 格（黄 1..6、橙 7..12、红 13..14）。
static func threat_pips(threat_value: float) -> int:
	if threat_value <= 0.0: return 0
	var cfg := threat_cfg()
	var orange := maxf(1.0, float(cfg.get("orange", 12500.0)))
	var red := maxf(orange + 1.0, float(cfg.get("red", 37500.0)))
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

static func unlock(world, side: String, idx: int) -> bool:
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
	return true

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

static func can_cast_slot(world, side: String, slot: String) -> bool:
	if not is_instance_valid(world) or world.paused or world.ended: return false
	var entry := active_node_for_slot(world, side, slot)
	if entry.is_empty(): return false
	if slot_cooldown_left(world, side, slot) > 0.001: return false
	for b in world._buildings_for_side(side):
		if world.actor_alive(b) and b.building_id=="R3S_YARD" and b.is_operational(): return true
	return false

static func pick_irradiate_target(world, point: Vector2, search_radius := 44.0, side := "ally"):
	if not is_instance_valid(world): return null
	var best = null
	var best_d := search_radius
	for u in world.units:
		if not _valid_irradiate_actor(world, u, side): continue
		var d: float = u.global_position.distance_to(point)
		var reach: float = maxf(24.0, float(u.radius) + 18.0)
		if d <= reach and d < best_d:
			best_d = d
			best = u
	if best != null: return best
	return null

static func _valid_irradiate_actor(world, actor, side: String) -> bool:
	if not world.actor_alive(actor) or not actor is Unit: return false
	if not BattleRequest.friendly(side,actor.side) or AlliedAbilities.infantry(actor): return false
	if actor.embarked_in != null or actor.is_air_target() or NavalContact.submerged(actor): return false
	return not actor.special.has("iron_left")

## 释放指定槽位的主动机密协议。target_actor 仅 OBJECT 类协议使用（若为空则按 point 拾取）。
static func cast_slot(world, side: String, slot: String, point: Vector2, target_actor = null) -> bool:
	if not can_cast_slot(world, side, slot): return false
	if not point.is_finite(): return false
	if not Rect2(Vector2.ZERO, Vector2.ONE * float(world.map_size)).has_point(point): return false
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
		tagged += 1
	_play_audio(world, str(m.get("audio", "r3sfx_p_bounty")), point)
	_push_event(world, {
		"kind": "bounty_pulse", "side": side, "pos": point, "radius": radius,
		"age": 0.0, "duration": 1.2, "tagged": tagged,
	})
	return true

static func _cast_irradiate(world, side: String, target, m: Dictionary) -> bool:
	target.special["r3p_irradiated"] = {
		"side": side,
		"dot_acc": 0.0,
		"trail_pos": target.global_position,
		"age": 0.0,
	}
	_play_audio(world, str(m.get("audio", "r3sfx_p_toxic")), target.global_position)
	_push_event(world, {
		"kind": "toxic_hit", "side": side, "pos": target.global_position,
		"radius": 45.0, "age": 0.0, "duration": 1.0,
	})
	return true

static func _cast_orbital(world, side: String, point: Vector2, radius: float, m: Dictionary) -> bool:
	var st := side_state(world, side, true)
	var store: Array = st.get_or_add("orbit_store", [])
	var max_shots := int(m.get("max_shots", 3))
	var rank := int(m.get("rank", 1))
	var extra_shots: Array = []
	while extra_shots.size() < max_shots and not store.is_empty():
		extra_shots.append({"unit_id": str(store.pop_front()), "from_store": true})
	# 原版主残骸之外，若轨道库为空仍补基础太空碎片，保持打击层级差异
	var base_debris := rank
	while extra_shots.size() < base_debris:
		extra_shots.append({"unit_id": "debris", "from_store": false})
	_play_audio(world, "r3sfx_p_poison", point)
	_push_event(world, {
		"kind": "orbital_strike",
		"side": side,
		"pos": point,
		"radius": radius,
		"rank": rank,
		"age": 0.0,
		"delay": float(m.get("delay", 3.0)),
		"main_count": int(m.get("main_count", 1)),
		"main_done": 0,
		"main_damage": float(m.get("main_damage", 300.0)),
		"main_taper": float(m.get("main_taper", 75.0)),
		"extra_queue": extra_shots,
		"next_extra": 0.3,
		"impacts": [],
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
	_push_event(world, {
		"kind": "desolator_strike",
		"side": side,
		"pos": point,
		"radius": radius,
		"bombers": bombers,
		"offsets": offsets,
		"age": 0.0,
		"delay": float(m.get("delay", 5.0)),
		"dropped": false,
	})
	return true

static func _cast_magsat(world, side: String, point: Vector2, radius: float, m: Dictionary) -> bool:
	_play_audio(world, str(m.get("audio", "r3sfx_p_sat")), point)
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
	})
	return true

static func _cast_singularity(world, side: String, point: Vector2, radius: float, m: Dictionary) -> bool:
	_play_audio(world, str(m.get("audio", "r3sfx_p_sat")), point)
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
	})
	return true

static func _push_event(world, ev: Dictionary) -> void:
	world.allied_state.get_or_add(EVENTS_KEY, []).append(ev)

static func _play_audio(world, key: String, pos: Vector2) -> void:
	if key.is_empty(): return
	if is_instance_valid(world) and world.has_method("position_visible_to"):
		if not world.position_visible_to("ally", pos) and not world.allied_state.get(STATE_KEY, {}).has("ally"):
			return
	Ra2Sfx.play(key, pos, false)

static func ensure_fx_node(world) -> void:
	if not is_instance_valid(world) or not is_instance_valid(world.effects_root): return
	if world.effects_root.get_node_or_null("Ra3ProtocolFx") != null: return
	var fx := FX_SCRIPT.new()
	fx.name = "Ra3ProtocolFx"
	fx.world = world
	world.effects_root.add_child(fx)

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

## 刷新挂在单位与建筑上的协议状态（现金悬赏倒计时、毒素腐蚀 DOT 与路径留毒、磁力锁定衰减）。
static func _tick_actor_statuses(world, dt: float) -> void:
	for actor in world.units + world.buildings:
		if not world.actor_alive(actor): continue
		var sp: Dictionary = actor.special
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
			if (actor is Unit and actor.repairing) or (actor is Building and actor.repairing):
				sp.erase("r3p_irradiated")
				continue
			var irr: Dictionary = sp["r3p_irradiated"]
			irr["age"] = float(irr.get("age", 0.0)) + dt
			var acc := float(irr.get("dot_acc", 0.0)) + dt
			while acc >= 0.1:
				acc -= 0.1
				if not world.actor_alive(actor): break
				# 原版 PlayerPowerIrradiateTargetWeapon: 10 伤害 / 0.1s（按 RA3 辐射护甲倍率）
				apply_radiation_damage(world, actor, 10.0, str(irr.get("side", "ally")), true)
			irr["dot_acc"] = acc
			if not world.actor_alive(actor): continue
			# 移动路径留毒（LineSegmentDamageUpdate: 距离 25*1.5=37.5，节点寿命 10s）
			if actor is Unit and actor.embarked_in == null and not actor.is_air_target():
				var last_pos: Vector2 = irr.get("trail_pos", actor.global_position)
				if actor.global_position.distance_to(last_pos) >= 37.5:
					irr["trail_pos"] = actor.global_position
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
			"bounty_pulse", "toxic_hit", "orbital_blast":
				done = float(ev["age"]) >= float(ev.get("duration", 1.0))
			"orbital_strike":
				done = _tick_orbital_strike(world, ev, dt)
			"desolator_strike":
				done = _tick_desolator_strike(world, ev)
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

static func sync_water(world,events:Array)->void:
	var stage=world.stage_3d
	var native:bool=is_instance_valid(stage) and stage.ready_ok
	var waves:=PackedVector4Array()
	for ev in events:
		if not ev.get("vacuum",false) or not ev.get("over_water",false):continue
		var pos:Vector2=stage.world_2d_to_3d_xz(ev.pos) if native else ev.pos
		var scale:float=1.0/stage.world_px_per_3d if native else 1.0
		waves.append(Vector4(pos.x,pos.y,ev.age-ev.delay,scale))
		if waves.size()==4:break
	var count:=waves.size()
	if count==0 and not world.has_meta("active_implosions"):return
	if count>0:world.set_meta("active_implosions",count)
	else:world.remove_meta("active_implosions")
	waves.resize(4)
	if native:
		set_waves(stage._ocean_mat,waves,count)
	elif is_instance_valid(world._water_layer):
		for surface in world._water_layer.get_children():
			if surface is Polygon2D:set_waves(surface.material,waves,count)

static func set_waves(mat:ShaderMaterial,waves:PackedVector4Array,count:int)->void:
	if mat==null:return
	if count>0:mat.set_shader_parameter("implosions",waves)
	mat.set_shader_parameter("implosion_count",count)

static func _tick_orbital_strike(world, ev: Dictionary, dt: float) -> bool:
	var age := float(ev["age"])
	var delay := float(ev.get("delay", 3.0))
	if age < delay:
		return false
	var side := str(ev.get("side", "ally"))
	var center: Vector2 = ev["pos"]
	var radius := float(ev.get("radius", 112.5))
	var main_count := int(ev.get("main_count", 1))
	var main_done := int(ev.get("main_done", 0))
	# 主卫星残骸落地（Lv2 有 2 枚，间隔 0.45s）
	while main_done < main_count and age >= delay + float(main_done) * 0.45:
		var offset := Vector2.ZERO if main_count == 1 else Vector2((-38.0 if main_done == 0 else 38.0), (-18.0 if main_done == 0 else 18.0))
		var hit_pos := center + offset
		_orbital_explode(world, side, hit_pos, radius, float(ev.get("main_damage", 300.0)), float(ev.get("main_taper", 75.0)), true)
		main_done += 1
		ev["main_done"] = main_done
	# 额外轨道库/碎片残骸连续砸落
	var queue: Array = ev.get("extra_queue", [])
	if not queue.is_empty():
		ev["next_extra"] = float(ev.get("next_extra", 0.3)) - dt
		while float(ev["next_extra"]) <= 0.0 and not queue.is_empty():
			var piece: Dictionary = queue.pop_front()
			var idx := queue.size()
			var ang := float(idx) * 2.39996 + center.x * 0.01
			var dist := radius * (0.25 + 0.55 * fmod(float(idx) * 0.37 + 0.21, 1.0))
			var drop_pos := center + Vector2.from_angle(ang) * dist
			_orbital_explode(world, side, drop_pos, 30.0, 200.0, 0.0, false)
			ev["next_extra"] = float(ev["next_extra"]) + 0.32
	return main_done >= main_count and queue.is_empty() and age >= delay + 1.4

static func _orbital_explode(world, side: String, pos: Vector2, radius: float, max_dmg: float, taper: float, major: bool) -> void:
	_play_audio(world, "r3sfx_p_orbit", pos)
	_push_event(world, {
		"kind": "orbital_blast", "side": side, "pos": pos, "radius": radius,
		"age": 0.0, "duration": 1.1 if major else 0.55, "major": major,
	})
	if world.has_method("trigger_camera_shake") and world.position_visible_to("ally", pos):
		world.trigger_camera_shake(10.0 if major else 4.0, 0.35 if major else 0.16)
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

static func _tick_desolator_strike(world, ev: Dictionary) -> bool:
	var age := float(ev["age"])
	var delay := float(ev.get("delay", 5.0))
	if not bool(ev.get("dropped", false)) and age >= delay:
		ev["dropped"] = true
		var side := str(ev.get("side", "ally"))
		var center: Vector2 = ev["pos"]
		var radius := float(ev.get("radius", 225.0))
		_play_audio(world, "r3sfx_p_toxic", center)
		for off in ev.get("offsets", [Vector2.ZERO]):
			var drop_pos: Vector2 = center + (off as Vector2)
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
				"damage": 20.0,
				"damage_garrison": true,
				"skip_irradiated": false,
			})
	return age >= delay + 1.8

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
	if u.unit_id=="R3S_MCV": return 3
	if u.data.has("tech_level"):
		return clampi(int(u.data.get("tech_level", 1)), 1, 3)
	if u.unit_id in ["R3S_MCV", "MCV", "AMCV", "SMCV", "PCV", "APOC", "R3APOC", "R3FUTURE", "MTNK2", "BFRT", "DRED", "CARRIER"]:
		return 3
	var cost := float(u.data.get("cost", 800))
	if cost <= 950.0: return 1
	if cost <= 1500.0: return 2
	return 3

static func _magsat_valid_victim(world, u, max_tier: int) -> bool:
	if not world.actor_alive(u) or not (u is Unit): return false
	if u.embarked_in != null or u.is_air_target() or AlliedAbilities.infantry(u) or NavalContact.submerged(u): return false
	if u.special.has("iron_left") or u.special.has("hero_wreck"): return false
	if u.special.has("academy_hero") and max_tier < 3: return false
	return vehicle_tier(u) <= max_tier

static func _tick_magnetic_satellite(world, ev: Dictionary, dt: float) -> bool:
	var age := float(ev["age"])
	var delay := float(ev.get("delay", 2.0))
	var duration := float(ev.get("duration", 8.0))
	if age < delay: return false
	var side := str(ev.get("side", "ally"))
	var center: Vector2 = ev["pos"]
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
		# 向引力束中心拉近并持续抬升至轨道高度（DeathHeight 换算 185px）
		actor.global_position = actor.global_position.move_toward(center, 95.0 * dt)
		var lift := float(actor.special.get("r3p_mag_lift", 0.0)) + lift_speed * dt
		actor.special["r3p_mag_lift"] = lift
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
	return age >= delay + duration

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
	if age < delay: return false
	var side := str(ev.get("side", "ally"))
	var center: Vector2 = ev["pos"]
	var radius := float(ev.get("radius", 300.0))
	ev["pull_sfx_cd"] = maxf(0.0, float(ev.get("pull_sfx_cd", 0.0)) - dt)
	var acc := float(ev.get("tick_acc", 0.0)) + dt
	var do_dmg := false
	if acc >= 0.25:
		acc -= 0.25
		do_dmg = true
	ev["tick_acc"] = acc
	var pulled_any := false
	for actor in MODES.nearby(world, center, radius):
		if not world.actor_alive(actor): continue
		var d: float = actor.global_position.distance_to(center)
		if d > radius + float(actor.radius): continue
		if actor.special.has("iron_left"): continue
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
		# 越靠近奇点中心吸力越强（模拟 SqueezeFlingUpdate GatherAcceleration）
		var pull_spd := lerpf(155.0, 65.0, clampf(d / maxf(1.0, radius), 0.0, 1.0))
		actor.global_position = actor.global_position.move_toward(center, pull_spd * dt)
		actor.queue_redraw()
		if do_dmg:
			if AlliedAbilities.infantry(actor) and actor.unit_id != "R3S_DRONE":
				# 原版 KillFilter Include="INFANTRY" Exclude="SovietScoutVehicle"
				actor.receive_hit(maxf(55.0, float(actor.max_hp) * 0.45), "electric", {"protocol_side": side}, null)
			else:
				actor.receive_hit(14.0, "electric", {"protocol_side": side}, null)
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
## 4) 击杀敌方单位/建筑给予击杀方科技经验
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
	# 2. 毒素腐蚀死亡毒云（DesolatorField_IrradiatedTargetDeath: 30s, 半径 80*1.5=120, 20 伤 / 0.5s）
	if not temporal_erasure and sp.has("r3p_irradiated"):
		var irr: Dictionary = sp["r3p_irradiated"]
		var irr_side := str(irr.get("side", "ally"))
		_push_event(world, {
			"kind": "radiation_field",
			"subtype": "death",
			"side": irr_side,
			"pos": actor.global_position,
			"radius": 120.0,
			"age": 0.0,
			"duration": 30.0,
			"interval": 0.5,
			"tick_acc": 0.0,
			"damage": 20.0,
			"damage_garrison": false,
			"skip_irradiated": false,
		})
		ensure_fx_node(world)
		sp.erase("r3p_irradiated")
	# 3. 恐怖机器人奇袭（仅限己方非空军非步兵非恐怖机器人载具正常阵亡）
	if not temporal_erasure and actor is Unit and actor.unit_id in ["R3S_MINER","R3S_SPUT","R3S_MCV","R3S_FROG","R3S_SICKLE"]:
		if has_unlocked(world, actor.side, "PlayerTech_Soviet_TerrorDroneEggs"):
			var roll := test_force_drone_roll if test_force_drone_roll >= 0.0 else randf()
			if roll < 0.20:
				var drone = world.spawn_unit("R3S_DRONE", actor.side, actor.global_position)
				if is_instance_valid(drone):
					drone.special["r3p_egg_spawn"] = true
	# 4. 威胁值与击杀经验（按 RA3 RedAlerts.xml：击杀 +0.75×造价，阵亡 +3.0×造价，威胁区加速协议经验）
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
		var val := maxf(25.0, float(actor.data.get("cost", 100.0)))
		add_xp(world, killer_side, val * 0.12 * threat_xp_multiplier(world, killer_side))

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
