extends RefCounted
## 《铁潮：战区指挥》V5 实时活沙盘模拟引擎（Real-Time with Pause + 现场建造 + 实时行军交火 + 严格黑幕）
## 职责：驱动连续时间流逝、每秒资金流入、实时公路行军、现场建造读条、大地图实时交火、敌军波次与据点 3 选 1 战地奖励。

const WorldMap = preload("res://scripts/warzone/world_map.gd")
const Rules = preload("res://scripts/warzone/rules.gd")
const Armory = preload("res://scripts/warzone/armory.gd")

const CYCLE_SECONDS := 20.0          # 每 20 秒相当于 1 个战略周期（能源充能 / 冷却衰减 / 战区日志周期）
const INCOME_POPUP_INTERVAL := 2.8   # 每 2.8 秒在核心产出基地飘金色收益数字
const AI_THINK_INTERVAL := 6.0       # 敌军实时 AI 思考间隔
const SKIRMISH_TICK_INTERVAL := 0.85 # 大地图实时交火每轮炮击间隔
const BASE_MARCH_SPEED := 0.36       # 每秒推进 36% 公路段（约 2.8 秒走一格，铁路 1.55×）
const MCV_MARCH_SPEED := 0.28
const ENEMY_MARCH_SPEED := 0.24
const AUTO_SAVE_INTERVAL := 15.0     # 节流自动落盘间隔（防每帧 I/O 卡顿）

const BOON_POOL := [
	{
		"id": "airdrop_tanks",
		"title": "装甲空投补给",
		"desc": "立刻为进攻主力空投 3 辆主力坦克（盟军灰熊 / 苏军犀牛）！",
		"tag": "即时兵力",
		"color": "#38bdf8"
	},
	{
		"id": "airdrop_heavy",
		"title": "王牌重装空投",
		"desc": "立刻空投 2 辆顶级重坦（盟军光棱 / 苏军天启）直达前线！",
		"tag": "王牌空投",
		"color": "#a78bfa"
	},
	{
		"id": "firepower_up",
		"title": "高爆穿甲弹药",
		"desc": "全军在大地图实时交火与战斗中火力永久 +18%！",
		"tag": "全局强化",
		"color": "#fb923c"
	},
	{
		"id": "economy_boom",
		"title": "矿脉超频开采",
		"desc": "全战区实时资金流速永久 +25%，并立刻获得 $550 军费！",
		"tag": "经济暴涨",
		"color": "#fde047"
	},
	{
		"id": "fast_construct",
		"title": "模块化战地施工",
		"desc": "所有前线建筑、防御塔与造兵读条速度永久 +35%！",
		"tag": "建造加速",
		"color": "#4ade80"
	},
	{
		"id": "tower_overcharge",
		"title": "防塔电容过载",
		"desc": "所有前线防御塔火力与守备能力永久 +30%！",
		"tag": "铜墙铁壁",
		"color": "#22d3ee"
	},
	{
		"id": "emergency_funds",
		"title": "战区紧急拨款",
		"desc": "立刻向国库空投 $1,100 军费，瞬间爆兵拍塔！",
		"tag": "巨额军费",
		"color": "#fbbf24"
	},
	{
		"id": "recon_sweep",
		"title": "高空侦察扫描",
		"desc": "永久驱散当前战线前方大片战争黑幕（3 跳范围），暴露隐藏敌军与金库！",
		"tag": "破除黑幕",
		"color": "#60a5fa"
	},
	{
		"id": "field_repair",
		"title": "全军纳米抢修",
		"desc": "全战区所有己方军团立即恢复 45% 耐久，并充满战略能量！",
		"tag": "战地回复",
		"color": "#34d399"
	},
	{
		"id": "blitz_engines",
		"title": "涡轮增压行军",
		"desc": "全军与 MCV 在大地图公路行军速度永久 +25%！",
		"tag": "闪电机动",
		"color": "#f472b6"
	}
]

static func ensure_fields(s: Dictionary) -> void:
	if s.is_empty():
		return
	if not s.has("realtime_mode"):
		s["realtime_mode"] = true
	if not s.has("strict_shroud"):
		s["strict_shroud"] = true
	if not s.has("rt_clock"):
		s["rt_clock"] = 0.0
	if not s.has("rt_time_scale"):
		s["rt_time_scale"] = 1.0
	if not s.has("rt_paused"):
		s["rt_paused"] = false
	if not s.has("rt_income_accum"):
		s["rt_income_accum"] = 0.0
	if not s.has("rt_income_popup_accum"):
		s["rt_income_popup_accum"] = 0.0
	if not s.has("rt_cycle_accum"):
		s["rt_cycle_accum"] = 0.0
	if not s.has("rt_ai_accum"):
		s["rt_ai_accum"] = 0.0
	if not s.has("rt_wave_countdown"):
		s["rt_wave_countdown"] = 48.0
	if not s.has("rt_wave_index"):
		s["rt_wave_index"] = 0
	if not s.has("rt_marches"):
		s["rt_marches"] = []
	if not s.has("rt_build_queue"):
		s["rt_build_queue"] = []
	if not s.has("rt_skirmishes"):
		s["rt_skirmishes"] = []
	if not s.has("rt_pending_boon"):
		s["rt_pending_boon"] = {}
	if not s.has("rt_boon_mods"):
		s["rt_boon_mods"] = {
			"damage_mult": 1.0,
			"income_mult": 1.0,
			"build_speed_mult": 1.0,
			"defense_power_mult": 1.0,
			"march_speed_mult": 1.0,
			"taken": []
		}
	if not s.has("rt_guide_step"):
		s["rt_guide_step"] = 0
	if not s.has("rt_auto_reinforce"):
		s["rt_auto_reinforce"] = {}
	if not s.has("rt_scout_pulses"):
		s["rt_scout_pulses"] = []
	if not s.has("rt_next_job_id"):
		s["rt_next_job_id"] = 1
	if not s.has("rt_income_per_sec"):
		s["rt_income_per_sec"] = income_per_second(s)
	if not s.has("rt_last_wave_target"):
		s["rt_last_wave_target"] = ""

static func boon_mods(s: Dictionary) -> Dictionary:
	var bm: Dictionary = s.get("rt_boon_mods", {})
	return {
		"damage_mult": float(bm.get("damage_mult", 1.0)),
		"income_mult": float(bm.get("income_mult", 1.0)),
		"build_speed_mult": float(bm.get("build_speed_mult", 1.0)),
		"defense_power_mult": float(bm.get("defense_power_mult", 1.0)),
		"march_speed_mult": float(bm.get("march_speed_mult", 1.0)),
		"taken": bm.get("taken", [])
	}

## 实时模式下每秒净资金流入（新手友好：保证正收益，矿场/矿车越多跳钱越爽！）
static func income_per_second(s: Dictionary) -> float:
	var inc := Rules.compute_income(s)
	var gross := float(inc.get("gross", 500))
	var upkeep := float(inc.get("upkeep", 0))
	# 实时模式轻量化维护费（只扣 25%，保证玩家永不陷入负经济死锁）
	var net_per_cycle := maxf(260.0, gross - upkeep * 0.25)
	var bm := boon_mods(s)
	return (net_per_cycle / CYCLE_SECONDS) * float(bm.get("income_mult", 1.0))

## 返回某条行军当前在归一化大世界中的精确坐标（用于 3D 车队绘制与实时撕开黑幕！）
static func march_norm_pos(march: Dictionary) -> Vector2:
	var path: Array = march.get("path", [])
	if path.is_empty():
		return Vector2(0.05, 0.48)
	var idx := clampi(int(march.get("seg_idx", 0)), 0, maxi(0, path.size() - 1))
	var a_nd := WorldMap.node(str(path[idx]))
	var a_pos: Vector2 = a_nd.get("pos", Vector2(0.05, 0.48))
	if idx + 1 >= path.size():
		return a_pos
	var b_nd := WorldMap.node(str(path[idx + 1]))
	var b_pos: Vector2 = b_nd.get("pos", a_pos)
	var prog := clampf(float(march.get("progress", 0.0)), 0.0, 1.0)
	return a_pos.lerp(b_pos, prog)

## 查询某个己方单位/MCV是否正在行军
static func active_march_for(s: Dictionary, actor_kind: String, actor_id: String) -> Dictionary:
	for m: Dictionary in s.get("rt_marches", []):
		if str(m.get("side", "")) == "ally" and str(m.get("actor_kind", "")) == actor_kind and str(m.get("actor_id", "")) == actor_id:
			return m
	return {}

## 查询某个节点当前是否处于实时交火中
static func skirmish_at(s: Dictionary, node_id: String) -> Dictionary:
	for sk: Dictionary in s.get("rt_skirmishes", []):
		if str(sk.get("node", "")) == node_id:
			return sk
	return {}

static func get_skirmish(s: Dictionary, skirmish_id: String) -> Dictionary:
	for sk: Dictionary in s.get("rt_skirmishes", []):
		if str(sk.get("id", "")) == skirmish_id:
			return sk
	return {}

static func is_legion_in_skirmish(s: Dictionary, legion_id: String) -> bool:
	for sk: Dictionary in s.get("rt_skirmishes", []):
		if legion_id in sk.get("ally_legion_ids", []):
			return true
	return false

## BFS 规划任意两节点间的最短可行公路路线（支持跨多格连续行军、直接向黑幕边界探索）
static func find_path(s: Dictionary, from_node: String, target_node: String, for_mcv: bool = false, allow_enemy_target: bool = true) -> Array:
	if from_node.is_empty() or target_node.is_empty() or from_node == target_node:
		return []
	if WorldMap.node(from_node).is_empty() or WorldMap.node(target_node).is_empty():
		return []
	var nodes_state: Dictionary = s.get("nodes", {})
	var queue: Array = [[from_node]]
	var visited: Dictionary = {from_node: true}
	var max_depth := 12

	while not queue.is_empty():
		var path: Array = queue.pop_front()
		if path.size() > max_depth:
			continue
		var cur := str(path[-1])
		for nb: String in WorldMap.neighbors(cur):
			if visited.has(nb):
				continue
			var nbs: Dictionary = nodes_state.get(nb, {})
			var broken := bool(nbs.get("bridge_broken", false))
			var owner := str(nbs.get("owner", "enemy"))
			var is_target := nb == target_node
			# 断桥拦截（除非军团专门去修桥且它就是终点）
			if broken and (for_mcv or not is_target):
				continue
			if for_mcv and owner != "ally":
				continue
			if not is_target:
				# 中途不可直接穿过敌占或有敌军驻扎的节点（必须先打下再继续推进）
				if owner != "ally":
					continue
				if _has_alive_enemies_at(s, nb):
					continue
			else:
				if not allow_enemy_target and owner != "ally":
					continue
			var next_path := path.duplicate()
			next_path.append(nb)
			if is_target:
				return next_path
			visited[nb] = true
			queue.append(next_path)
	return []

static func _has_alive_enemies_at(s: Dictionary, node_id: String) -> bool:
	for ef: Dictionary in s.get("enemy_forces", []):
		if str(ef.get("node", "")) == node_id and not (ef.get("units", []) as Array).is_empty():
			return true
	return false

static func _enemies_at(s: Dictionary, node_id: String) -> Array:
	var out: Array = []
	for ef: Dictionary in s.get("enemy_forces", []):
		if str(ef.get("node", "")) == node_id and not (ef.get("units", []) as Array).is_empty():
			out.append(ef)
	return out

static func _ally_legions_at(s: Dictionary, node_id: String) -> Array:
	var out: Array = []
	for leg: Dictionary in s.get("player_legions", []):
		if str(leg.get("node", "")) == node_id and not (leg.get("units", []) as Array).is_empty():
			out.append(leg)
	return out

static func _find_legion(s: Dictionary, legion_id: String) -> Dictionary:
	for leg: Dictionary in s.get("player_legions", []):
		if str(leg.get("id", "")) == legion_id:
			return leg
	return {}

static func _find_mcv(s: Dictionary, mcv_id: String) -> Dictionary:
	for m: Dictionary in s.get("player_mcvs", []):
		if str(m.get("id", "")) == mcv_id:
			return m
	return {}

static func _find_enemy(s: Dictionary, force_id: String) -> Dictionary:
	for ef: Dictionary in s.get("enemy_forces", []):
		if str(ef.get("id", "")) == force_id:
			return ef
	return {}

static func _alloc_job_id(s: Dictionary, prefix: String) -> String:
	var n := int(s.get("rt_next_job_id", 1))
	s["rt_next_job_id"] = n + 1
	return "%s_%d" % [prefix, n]

## 下达己方军团/MCV 实时连续行军指令（自动取消旧路线、支持改道、零 AP 卡壳！）
static func order_march(s: Dictionary, actor_kind: String, actor_id: String, target_node: String) -> Dictionary:
	ensure_fields(s)
	if str(s.get("phase", "")) != "active":
		return {"ok": false, "reason": "当前阶段不可下达行军指令"}
	if WorldMap.node(target_node).is_empty():
		return {"ok": false, "reason": "目标地点无效"}

	var from_node := ""
	var for_mcv := actor_kind == "mcv"
	if for_mcv:
		var mcv := _find_mcv(s, actor_id)
		if mcv.is_empty() or not bool(mcv.get("alive", true)):
			return {"ok": false, "reason": "未找到机动基地车"}
		if bool(mcv.get("deployed", false)):
			return {"ok": false, "reason": "MCV 已展开为基地，请先打包再移动"}
		from_node = str(mcv.get("node", ""))
	else:
		var leg := _find_legion(s, actor_id)
		if leg.is_empty() or (leg.get("units", []) as Array).is_empty():
			return {"ok": false, "reason": "未找到有效作战军团"}
		from_node = str(leg.get("node", ""))
		# 若当前处于实时交火中，下达撤向己方安全节点的指令视为脱离战斗撤退！
		if is_legion_in_skirmish(s, actor_id):
			if str(s.get("nodes", {}).get(target_node, {}).get("owner", "")) != "ally" or _has_alive_enemies_at(s, target_node):
				return {"ok": false, "reason": "交战中只能向己方安全节点撤退，或点击【⚔ 接管RTS】亲自指挥"}
			_detach_legion_from_skirmishes(s, actor_id)

	if from_node == target_node:
		return {"ok": false, "reason": "已在目标地点"}

	var path := find_path(s, from_node, target_node, for_mcv, not for_mcv)
	if path.size() < 2:
		# 如果当前正在路上，尝试从下一节点改道
		var existing := active_march_for(s, actor_kind, actor_id)
		if not existing.is_empty():
			var epath: Array = existing.get("path", [])
			var eidx := int(existing.get("seg_idx", 0))
			if eidx + 1 < epath.size():
				var alt_from := str(epath[eidx + 1])
				var alt_path := find_path(s, alt_from, target_node, for_mcv, not for_mcv)
				if alt_path.size() >= 2:
					path = [str(epath[eidx])] + alt_path
		if path.size() < 2:
			return {"ok": false, "reason": "无法连通至该地点（道路被敌占据点或断桥阻隔）"}

	# 移除该单位之前的行军记录
	var kept: Array = []
	for m: Dictionary in s.get("rt_marches", []):
		if not (str(m.get("side", "")) == "ally" and str(m.get("actor_kind", "")) == actor_kind and str(m.get("actor_id", "")) == actor_id):
			kept.append(m)
	var bm := boon_mods(s)
	var spd := (MCV_MARCH_SPEED if for_mcv else BASE_MARCH_SPEED) * float(bm.get("march_speed_mult", 1.0))
	var tech_spd := 1.0 + float(Rules.tech_mods().get("legion_ap_bonus", 0)) * 0.12
	spd *= tech_spd

	var march_job := {
		"id": _alloc_job_id(s, "march"),
		"side": "ally",
		"actor_kind": actor_kind,
		"actor_id": actor_id,
		"path": path,
		"seg_idx": 0,
		"progress": 0.0,
		"speed": spd,
		"intent": "move"
	}
	kept.append(march_job)
	s["rt_marches"] = kept
	return {"ok": true, "path": path, "march": march_job}

static func _detach_legion_from_skirmishes(s: Dictionary, legion_id: String) -> void:
	var kept: Array = []
	for sk: Dictionary in s.get("rt_skirmishes", []):
		var allies: Array = sk.get("ally_legion_ids", [])
		allies.erase(legion_id)
		sk["ally_legion_ids"] = allies
		var nid := str(sk.get("node", ""))
		var ns: Dictionary = s.get("nodes", {}).get(nid, {})
		var has_def := Rules.node_defense_count(s, nid) > 0 and str(ns.get("owner", "")) == "ally"
		if not allies.is_empty() or has_def:
			kept.append(sk)
	s["rt_skirmishes"] = kept

## 查询实时现场建造的合法性与造价/耗时（比回合制大幅减负，新手直观！）
static func can_queue_build(s: Dictionary, kind: String, node_id: String, item_id: String, count: int = 1, target_legion_id: String = "") -> Dictionary:
	ensure_fields(s)
	if str(s.get("phase", "")) != "active":
		return {"ok": false, "reason": "当前不可建造"}
	var ns: Dictionary = s.get("nodes", {}).get(node_id, {})
	if ns.is_empty():
		return {"ok": false, "reason": "无效地点"}
	if str(ns.get("owner", "")) != "ally":
		return {"ok": false, "reason": "只能在己方占领的领地现场建造"}
	if not skirmish_at(s, node_id).is_empty() and kind != "defense":
		return {"ok": false, "reason": "该节点正在交火中（仅允许紧急抢建防塔）"}

	var sup := Rules.compute_supply(s)
	var sup_status := str(sup.get("status", {}).get(node_id, "cut"))
	if sup_status == "cut":
		return {"ok": false, "reason": "该节点已断供，请先连通补给线或展开 MCV"}

	var country := str(s.get("country", WorldMap.FACTION_ALLIED))
	var funds := int(s.get("funds", 0))
	var bm := boon_mods(s)
	var mcv_near := bool(Rules.mcv_coverage_check(s, node_id).get("ok", false))
	var speed_mult := float(bm.get("build_speed_mult", 1.0)) * (1.35 if mcv_near else 1.0)
	var facs := Rules.node_facilities(s, node_id)

	match kind:
		"facility":
			var fdef: Dictionary = WorldMap.facility(item_id)
			if fdef.is_empty():
				return {"ok": false, "reason": "未知建筑类型"}
			if item_id in facs:
				return {"ok": false, "reason": "该据点已建成「%s」" % str(fdef.name)}
			for bj: Dictionary in s.get("rt_build_queue", []):
				if str(bj.get("kind", "")) == "facility" and str(bj.get("node", "")) == node_id and str(bj.get("item_id", "")) == item_id:
					return {"ok": false, "reason": "「%s」正在施工中" % str(fdef.name)}
			if facs.size() >= WorldMap.MAX_FACILITY_SLOTS:
				return {"ok": false, "reason": "该据点建筑槽位已满"}
			var cost := _facility_cost(item_id)
			if funds < cost:
				return {"ok": false, "reason": "资金不足（需要 $%d）" % cost}
			var dur := clampf((4.5 if item_id in ["barracks", "power_plant", "refinery", "repair_bay"] else (6.5 if item_id in ["war_factory", "shipyard", "radar", "defense"] else 8.5)) / speed_mult, 1.8, 12.0)
			return {"ok": true, "cost": cost, "duration": dur, "label": str(fdef.name), "fast_bonus": mcv_near}

		"mine_refinery":
			if not WorldMap.is_mine_node(node_id):
				return {"ok": false, "reason": "仅富矿区 / 荒野矿脉可建造矿区矿场"}
			var built_mr := Rules.node_mine_refineries(s, node_id)
			var queued_mr := 0
			for bj: Dictionary in s.get("rt_build_queue", []):
				if str(bj.get("kind", "")) == "mine_refinery" and str(bj.get("node", "")) == node_id:
					queued_mr += 1
			if built_mr + queued_mr >= WorldMap.MINE_REFINERY_MAX:
				return {"ok": false, "reason": "矿场已达上限（%d/%d）" % [WorldMap.MINE_REFINERY_MAX, WorldMap.MINE_REFINERY_MAX]}
			var cost := Rules.mine_refinery_cost()
			if funds < cost:
				return {"ok": false, "reason": "资金不足（需要 $%d）" % cost}
			return {"ok": true, "cost": cost, "duration": clampf(4.2 / speed_mult, 1.5, 8.0), "label": "矿区矿场", "fast_bonus": mcv_near}

		"harvester":
			if not ("refinery" in facs) and str(ns.get("base_kind", "")) != "hq":
				return {"ok": false, "reason": "该据点需先建成「矿石精炼场」才可制造采矿车"}
			var cur_h := int(ns.get("harvesters", 0))
			var q_h := 0
			for bj: Dictionary in s.get("rt_build_queue", []):
				if str(bj.get("kind", "")) == "harvester" and str(bj.get("node", "")) == node_id:
					q_h += 1
			if cur_h + q_h >= WorldMap.MAX_HARVESTERS_PER_BASE:
				return {"ok": false, "reason": "该基地采矿车已满（%d/%d）" % [WorldMap.MAX_HARVESTERS_PER_BASE, WorldMap.MAX_HARVESTERS_PER_BASE]}
			var cost := WorldMap.HARVESTER_COST
			if funds < cost:
				return {"ok": false, "reason": "资金不足（需要 $%d）" % cost}
			return {"ok": true, "cost": cost, "duration": clampf(3.8 / speed_mult, 1.4, 7.0), "label": "采矿车", "fast_bonus": mcv_near}

		"defense":
			var ddef: Dictionary = WorldMap.defense_spec(country, item_id)
			if ddef.is_empty():
				return {"ok": false, "reason": "未知防御工事"}
			var req_tech := str(ddef.get("req_tech", ""))
			if not req_tech.is_empty() and not Rules.has_global_tech(s, req_tech):
				var tname := str(WorldMap.facility(req_tech).get("name", req_tech))
				return {"ok": false, "reason": "需全战区建成 1 座「%s」解锁" % tname}
			var cur_d := Rules.node_defense_count(s, node_id)
			var q_d := 0
			for bj: Dictionary in s.get("rt_build_queue", []):
				if str(bj.get("kind", "")) == "defense" and str(bj.get("node", "")) == node_id:
					q_d += 1
			if cur_d + q_d >= Rules.node_defense_max():
				return {"ok": false, "reason": "该据点防御工事已达上限（%d/%d）" % [Rules.node_defense_max(), Rules.node_defense_max()]}
			var cost := int(round(float(ddef.get("cost", 180)) * (1.0 - float(Rules.tech_mods().get("defense_cost_discount", 0.0)))))
			if funds < cost:
				return {"ok": false, "reason": "资金不足（需要 $%d）" % cost}
			return {"ok": true, "cost": cost, "duration": clampf(3.5 / speed_mult, 1.3, 7.0), "label": str(ddef.name), "fast_bonus": mcv_near}

		"unit":
			var spec: Dictionary = WorldMap.recruit_spec(country, item_id)
			if spec.is_empty():
				return {"ok": false, "reason": "未知作战单位"}
			var req_t := str(spec.get("req_tech", ""))
			if not req_t.is_empty() and not Rules.has_global_tech(s, req_t):
				var tname2 := str(WorldMap.facility(req_t).get("name", req_t))
				return {"ok": false, "reason": "需全战区建成 1 座「%s」解锁" % tname2}
			var n := clampi(count, 1, 5)
			var unit_cost := int(spec.get("cost", 150))
			if "war_factory" in facs or str(ns.get("base_kind", "")) == "hq":
				unit_cost = int(round(float(unit_cost) * 0.92))
			var total_cost := unit_cost * n
			if funds < total_cost:
				return {"ok": false, "reason": "资金不足（需要 $%d）" % total_cost}
			# 确保有可用目标军团或新建空间
			var max_u := Rules.max_legion_units()
			var tgt_leg := _find_legion(s, target_legion_id) if not target_legion_id.is_empty() else {}
			if tgt_leg.is_empty():
				var at_here := _ally_legions_at(s, node_id)
				for lg: Dictionary in at_here:
					if (lg.get("units", []) as Array).size() < max_u:
						tgt_leg = lg
						break
			var need_new_legion := tgt_leg.is_empty() or (tgt_leg.get("units", []) as Array).size() + n > max_u
			if need_new_legion:
				var alive_l := 0
				for lg2: Dictionary in s.get("player_legions", []):
					if not (lg2.get("units", []) as Array).is_empty():
						alive_l += 1
				if alive_l >= Rules.max_player_legions():
					return {"ok": false, "reason": "军团编制已满，请先选中不满编军团或扩编科技"}
			var dur_u := clampf((2.4 + float(n - 1) * 1.1) / speed_mult, 1.2, 8.5)
			var u_label := "%s ×%d" % [str(spec.get("name", item_id)), n] if n > 1 else str(spec.get("name", item_id))
			return {"ok": true, "cost": total_cost, "duration": dur_u, "label": u_label, "count": n, "fast_bonus": mcv_near}

		"mcv":
			var alive_m := 0
			for mv: Dictionary in s.get("player_mcvs", []):
				if bool(mv.get("alive", true)):
					alive_m += 1
			var q_m := 0
			for bj: Dictionary in s.get("rt_build_queue", []):
				if str(bj.get("kind", "")) == "mcv":
					q_m += 1
			if alive_m + q_m >= WorldMap.MCV_MAX:
				return {"ok": false, "reason": "MCV 数量已达上限（%d）" % WorldMap.MCV_MAX}
			if not ("war_factory" in facs) and str(ns.get("base_kind", "")) != "hq":
				return {"ok": false, "reason": "需在总指挥部或建有战车工厂的据点制造 MCV"}
			var mcost := WorldMap.MCV_COST
			if funds < mcost:
				return {"ok": false, "reason": "资金不足（需要 $%d）" % mcost}
			return {"ok": true, "cost": mcost, "duration": clampf(6.5 / speed_mult, 2.5, 10.0), "label": "机动基地车 MCV", "fast_bonus": mcv_near}

	return {"ok": false, "reason": "未知建造指令"}

## 立即扣费并开始现场施工读条！
static func queue_build(s: Dictionary, kind: String, node_id: String, item_id: String, count: int = 1, target_legion_id: String = "") -> Dictionary:
	var chk := can_queue_build(s, kind, node_id, item_id, count, target_legion_id)
	if not chk.ok:
		return chk
	var cost := int(chk.get("cost", 0))
	s["funds"] = maxi(0, int(s.get("funds", 0)) - cost)
	var job := {
		"id": _alloc_job_id(s, "build"),
		"kind": kind,
		"node": node_id,
		"item_id": item_id,
		"count": int(chk.get("count", count)),
		"target_legion_id": target_legion_id,
		"label": str(chk.get("label", item_id)),
		"cost": cost,
		"elapsed": 0.0,
		"duration": float(chk.get("duration", 4.0))
	}
	var q: Array = s.get("rt_build_queue", [])
	q.append(job)
	s["rt_build_queue"] = q
	return {"ok": true, "job": job}

## 实时主步进循环（由 Warzone.tick_realtime(dt) 在渲染帧驱动）
static func step(s: Dictionary, raw_dt: float) -> Dictionary:
	ensure_fields(s)
	var out := {
		"structural_dirty": false,
		"intel_dirty": false,
		"funds_changed": false,
		"fx_events": [],
		"popups": [],
		"notices": [],
		"auto_paused": false
	}
	if str(s.get("phase", "")) != "active":
		return out
	# 有待选 3 选 1 战地奖励时自动保持暂停
	if not (s.get("rt_pending_boon", {}) as Dictionary).is_empty():
		s["rt_paused"] = true
		return out
	if bool(s.get("rt_paused", false)):
		return out
	var scale := clampf(float(s.get("rt_time_scale", 1.0)), 0.0, 4.0)
	if scale <= 0.001:
		return out

	var dt := clampf(raw_dt, 0.0, 0.12) * scale
	s["rt_clock"] = float(s.get("rt_clock", 0.0)) + dt

	# 1) 临时侦察脉冲衰减
	var pulses: Array = s.get("rt_scout_pulses", [])
	if not pulses.is_empty():
		var alive_p: Array = []
		for p: Dictionary in pulses:
			p["ttl"] = float(p.get("ttl", 0.0)) - dt
			if float(p.ttl) > 0.0:
				alive_p.append(p)
			else:
				out.intel_dirty = true
		s["rt_scout_pulses"] = alive_p

	# 2) 每秒连续资金流入 + 金币飘字
	var ips := income_per_second(s)
	s["rt_income_per_sec"] = ips
	var inc_acc := float(s.get("rt_income_accum", 0.0)) + ips * dt
	if inc_acc >= 1.0:
		var whole := int(floor(inc_acc))
		s["funds"] = int(s.get("funds", 0)) + whole
		inc_acc -= float(whole)
		out.funds_changed = true
	s["rt_income_accum"] = inc_acc

	var pop_acc := float(s.get("rt_income_popup_accum", 0.0)) + dt
	if pop_acc >= INCOME_POPUP_INTERVAL:
		pop_acc -= INCOME_POPUP_INTERVAL
		var batch_amt := int(round(ips * INCOME_POPUP_INTERVAL))
		if batch_amt > 0:
			var econ_node := _pick_primary_income_node(s)
			if not econ_node.is_empty():
				out.popups.append({
					"node": econ_node,
					"text": "+$%d" % batch_amt,
					"color": "#fde047"
				})
	s["rt_income_popup_accum"] = pop_acc

	# 3) 现场建造队列读条与竣工
	_step_build_queue(s, dt, out)

	# 4) 己方 & 敌方公路实时行军（含边走边推开黑幕、踩宝箱、接触触发交火！）
	_step_marches(s, dt, out)

	# 5) 3D 沙盘实时交火结算（含防塔炮火 + 3D 弹道特效 + 解放据点弹出 3 选 1 奖励！）
	_step_skirmishes(s, dt, out)

	# 6) 战略周期（每 20 秒：充能战略指令能量 / 维修厂回血 / 自动补兵 / 冷却衰减）
	var cyc := float(s.get("rt_cycle_accum", 0.0)) + dt
	if cyc >= CYCLE_SECONDS:
		cyc -= CYCLE_SECONDS
		_step_strategic_cycle(s, out)
	s["rt_cycle_accum"] = cyc

	# 7) 敌方实时 AI 与反扑波次倒计时
	_step_enemy_ai_and_waves(s, dt, out)

	return out

static func _pick_primary_income_node(s: Dictionary) -> String:
	var nodes_state: Dictionary = s.get("nodes", {})
	var best := "west_hq"
	var best_score := -1
	for nid: String in nodes_state:
		var ns: Dictionary = nodes_state[nid]
		if str(ns.get("owner", "")) != "ally":
			continue
		var sc := int(ns.get("harvesters", 0)) * 3 + Rules.node_mine_refineries(s, nid) * 2
		if nid == "west_hq":
			sc += 2
		if sc > best_score:
			best_score = sc
			best = nid
	return best

static func _step_build_queue(s: Dictionary, dt: float, out: Dictionary) -> void:
	var q: Array = s.get("rt_build_queue", [])
	if q.is_empty():
		return
	var still_building: Array = []
	var country := str(s.get("country", WorldMap.FACTION_ALLIED))
	for job: Dictionary in q:
		job["elapsed"] = float(job.get("elapsed", 0.0)) + dt
		if float(job.elapsed) < float(job.get("duration", 4.0)):
			still_building.append(job)
			continue
		# 竣工！
		var nid := str(job.get("node", ""))
		var ns: Dictionary = s.get("nodes", {}).get(nid, {})
		if ns.is_empty() or str(ns.get("owner", "")) != "ally":
			# 施工期间据点沦陷，返还 70% 资金
			s["funds"] = int(s.get("funds", 0)) + int(round(float(job.get("cost", 0)) * 0.70))
			out.funds_changed = true
			continue
		var kind := str(job.get("kind", ""))
		var item_id := str(job.get("item_id", ""))
		match kind:
			"facility":
				var facs: Array = ns.get("facilities", [])
				if not (item_id in facs):
					facs.append(item_id)
					ns["facilities"] = facs
				out.popups.append({"node": nid, "text": "✓ 建成 %s" % str(job.get("label", "")), "color": "#4ade80"})
				out.notices.append("【施工完成】%s 建成「%s」！" % [WorldMap.node_name(nid), str(job.get("label", ""))])
				if item_id in ["radar", "spy_clone"]:
					out.intel_dirty = true
				if item_id == "refinery":
					_advance_guide_step(s, 0, out)
			"mine_refinery":
				ns["mine_refineries"] = mini(WorldMap.MINE_REFINERY_MAX, int(ns.get("mine_refineries", 0)) + 1)
				out.popups.append({"node": nid, "text": "✓ 矿场竣工 产矿飙升!", "color": "#fde047"})
				out.notices.append("【产矿提速】%s 矿区矿场竣工，实时收入大幅提升！" % WorldMap.node_name(nid))
				_advance_guide_step(s, 0, out)
			"harvester":
				ns["harvesters"] = mini(WorldMap.MAX_HARVESTERS_PER_BASE, int(ns.get("harvesters", 0)) + 1)
				out.popups.append({"node": nid, "text": "✓ 采矿车出厂!", "color": "#fde047"})
				out.notices.append("【采矿车就位】%s 采矿车投入运转，每秒资金流速加快！" % WorldMap.node_name(nid))
				_advance_guide_step(s, 0, out)
			"defense":
				var dslots: Dictionary = ns.get("defense_slots", {})
				var pick_zone := "front"
				for zid: String in WorldMap.DEFENSE_ZONE_ORDER:
					var arr: Array = dslots.get(zid, [])
					if arr.size() < WorldMap.MAX_DEFENSES_PER_ZONE:
						pick_zone = zid
						break
				var zarr: Array = dslots.get(pick_zone, [])
				zarr.append(item_id)
				dslots[pick_zone] = zarr
				ns["defense_slots"] = dslots
				out.popups.append({"node": nid, "text": "🛡 %s 就绪!" % str(job.get("label", "")), "color": "#22d3ee"})
				out.notices.append("【防线加固】%s 部署「%s」完毕，自动迎击来犯敌军！" % [WorldMap.node_name(nid), str(job.get("label", ""))])
				_advance_guide_step(s, 2, out)
			"unit":
				_deliver_built_units(s, nid, country, item_id, int(job.get("count", 1)), str(job.get("target_legion_id", "")), out)
			"mcv":
				var mcvs: Array = s.get("player_mcvs", [])
				var new_idx := mcvs.size() + 1
				mcvs.append({
					"id": "mcv_%d" % new_idx,
					"name": "MCV-%02d 前线基地车" % new_idx,
					"short": "MCV-%d" % new_idx,
					"node": nid,
					"deployed": false,
					"ap": WorldMap.MCV_AP_MAX,
					"max_ap": WorldMap.MCV_AP_MAX,
					"alive": true
				})
				s["player_mcvs"] = mcvs
				out.popups.append({"node": nid, "text": "✓ 新 MCV 基地车出厂!", "color": "#fbbf24"})
				out.notices.append("【重工交付】全新 MCV 基地车已在 %s 出厂！" % WorldMap.node_name(nid))
		out.structural_dirty = true
	s["rt_build_queue"] = still_building

static func _deliver_built_units(s: Dictionary, nid: String, country: String, unit_id: String, count: int, target_legion_id: String, out: Dictionary) -> void:
	var max_u := Rules.max_legion_units()
	var target_leg := _find_legion(s, target_legion_id) if not target_legion_id.is_empty() else {}
	var delivered_leg := {}
	# 若指定军团就在当前节点且有空位，直接加入！
	if not target_leg.is_empty() and str(target_leg.get("node", "")) == nid and (target_leg.get("units", []) as Array).size() + count <= max_u:
		delivered_leg = target_leg
	else:
		# 找当前节点的未满编军团
		for lg: Dictionary in _ally_legions_at(s, nid):
			if (lg.get("units", []) as Array).size() + count <= max_u:
				delivered_leg = lg
				break
	var is_new_convoy := false
	if delivered_leg.is_empty():
		var next_uid := int(s.get("next_uid", 500))
		var legs: Array = s.get("player_legions", [])
		var lid := "legion_rt_%d" % next_uid
		s["next_uid"] = next_uid + 1
		delivered_leg = {
			"id": lid,
			"name": "第%d前线合成旅" % (legs.size() + 1),
			"short": "旅-%d" % (legs.size() + 1),
			"node": nid,
			"ap": WorldMap.UNIT_AP_MAX,
			"max_ap": WorldMap.UNIT_AP_MAX,
			"fortified": false,
			"is_reinforcement": not target_leg.is_empty(),
			"buffs": {},
			"units": []
		}
		legs.append(delivered_leg)
		s["player_legions"] = legs
		is_new_convoy = not target_leg.is_empty() and str(target_leg.get("node", "")) != nid

	var next_u := int(s.get("next_uid", 500))
	var spec: Dictionary = WorldMap.recruit_spec(country, unit_id)
	var uname := str(spec.get("name", WorldMap.unit_name(unit_id)))
	for _i in count:
		(delivered_leg.units as Array).append({
			"uid": "rtu_%d" % next_u,
			"id": unit_id,
			"hp": 1.0,
			"rank": 0,
			"xp": 0.0
		})
		next_u += 1
	s["next_uid"] = next_u
	out.popups.append({"node": nid, "text": "+%d %s" % [count, uname], "color": "#60a5fa"})
	# 如果是远端前线军团叫的增援，自动沿公路派过去！
	if is_new_convoy and not target_leg.is_empty():
		var dest := str(target_leg.get("node", ""))
		if not dest.is_empty() and dest != nid:
			order_march(s, "legion", str(delivered_leg.id), dest)

static func _step_marches(s: Dictionary, dt: float, out: Dictionary) -> void:
	var marches: Array = s.get("rt_marches", [])
	if marches.is_empty():
		return
	var active_marches: Array = []
	var nodes_state: Dictionary = s.get("nodes", {})

	for m: Dictionary in marches:
		var path: Array = m.get("path", [])
		var idx := int(m.get("seg_idx", 0))
		if path.size() < 2 or idx + 1 >= path.size():
			continue
		var side := str(m.get("side", "ally"))
		var a_id := str(path[idx])
		var b_id := str(path[idx + 1])

		# 确认行军实体依然存活且不在交火中
		if side == "ally":
			if str(m.get("actor_kind", "")) == "mcv":
				var mv := _find_mcv(s, str(m.get("actor_id", "")))
				if mv.is_empty() or not bool(mv.get("alive", true)) or bool(mv.get("deployed", false)):
					continue
			else:
				var lg := _find_legion(s, str(m.get("actor_id", "")))
				if lg.is_empty() or (lg.get("units", []) as Array).is_empty() or is_legion_in_skirmish(s, str(m.get("actor_id", ""))):
					continue
		else:
			var ef := _find_enemy(s, str(m.get("actor_id", "")))
			if ef.is_empty() or (ef.get("units", []) as Array).is_empty():
				continue

		var edge := WorldMap.edge_between(a_id, b_id)
		var rail_mult := 1.55 if bool(edge.get("rail", false)) else 1.0
		var spd := float(m.get("speed", BASE_MARCH_SPEED)) * rail_mult
		var prev_prog := float(m.get("progress", 0.0))
		var prog := prev_prog + spd * dt
		m["progress"] = prog

		# 己方行军过半途时提前揭开下一节点的黑幕（红警斥候前探手感！）
		if side == "ally" and prev_prog < 0.48 and prog >= 0.48:
			if nodes_state.has(b_id) and not bool(nodes_state[b_id].get("explored", false)):
				nodes_state[b_id]["explored"] = true
				out.intel_dirty = true
				out.structural_dirty = true

		if prog < 1.0:
			active_marches.append(m)
			continue

		# 抵达当前段终点 b_id！
		m["seg_idx"] = idx + 1
		m["progress"] = 0.0
		var arrived_final := (idx + 1) >= (path.size() - 1)
		var continue_march := not arrived_final

		if side == "ally":
			if str(m.get("actor_kind", "")) == "mcv":
				var mv := _find_mcv(s, str(m.get("actor_id", "")))
				if str(nodes_state.get(b_id, {}).get("owner", "")) == "ally" and not _has_alive_enemies_at(s, b_id):
					mv["node"] = b_id
					out.structural_dirty = true
					out.intel_dirty = true
					if arrived_final:
						out.popups.append({"node": b_id, "text": "MCV 已抵达!", "color": "#fbbf24"})
				else:
					continue_march = false
			else:
				var lg := _find_legion(s, str(m.get("actor_id", "")))
				# 若是断桥且有资金，自动就地抢修
				if bool(nodes_state.get(b_id, {}).get("bridge_broken", false)):
					var rcost := int(WorldMap.node(b_id).get("repair_funds", 220))
					if int(s.get("funds", 0)) >= rcost:
						s["funds"] = int(s.get("funds", 0)) - rcost
						nodes_state[b_id]["bridge_broken"] = false
						out.popups.append({"node": b_id, "text": "🔧 抢修大桥 (-$%d)" % rcost, "color": "#38bdf8"})
						out.funds_changed = true
					else:
						out.notices.append("【受阻】%s 桥梁已毁，抢修需 $%d！" % [WorldMap.node_name(b_id), rcost])
						continue_march = false
						continue

				lg["node"] = b_id
				if nodes_state.has(b_id):
					nodes_state[b_id]["explored"] = true
				out.structural_dirty = true
				out.intel_dirty = true

				var enemies_here := _enemies_at(s, b_id)
				if not enemies_here.is_empty():
					# 撞上敌军！立刻爆发大地图实时交火！
					_start_or_join_skirmish(s, b_id, str(lg.id), enemies_here, out)
					continue_march = false
				else:
					# 无敌军防守：立刻解放占领并领宝箱！
					var prev_owner := str(nodes_state.get(b_id, {}).get("owner", "enemy"))
					if prev_owner != "ally":
						_capture_node_for_ally(s, b_id, str(lg.id), out)
					# 如果这是增援纵队抵达了已有主力节点，自动合编！
					if arrived_final and bool(lg.get("is_reinforcement", false)):
						_try_auto_merge_at(s, b_id, str(lg.id), out)
		else:
			# 敌军行军抵达 b_id
			var ef := _find_enemy(s, str(m.get("actor_id", "")))
			ef["node"] = b_id
			out.structural_dirty = true
			out.intel_dirty = true
			var ns_b: Dictionary = nodes_state.get(b_id, {})
			if str(ns_b.get("owner", "")) == "ally":
				var allies_here := _ally_legions_at(s, b_id)
				var has_def := Rules.node_defense_count(s, b_id) > 0
				if not allies_here.is_empty() or has_def:
					# 敌军进攻撞上我方驻军或防塔：立刻在沙盘爆发实时防御战！
					var lead_id := str(allies_here[0].id) if not allies_here.is_empty() else ""
					_start_or_join_skirmish(s, b_id, lead_id, [ef], out)
					out.notices.append("【前线告警】敌军「%s」正在进攻 %s！" % [str(ef.get("name", "敌军")), WorldMap.node_name(b_id)])
					continue_march = false
				else:
					# 无人防守的空据点失守（但总部 west_hq 不可无战斗瞬间失守，给一点守备防塔/保底）
					if b_id != "west_hq":
						ns_b["owner"] = "enemy"
						ns_b["facilities"] = []
						ns_b["harvesters"] = 0
						ns_b["mine_refineries"] = 0
						out.popups.append({"node": b_id, "text": "⚠ 据点失守!", "color": "#ef4444"})
						out.notices.append("【失守警报】%s 缺乏驻军与防塔，已被敌军夺回！" % WorldMap.node_name(b_id))
						continue_march = false
					else:
						_start_or_join_skirmish(s, b_id, "", [ef], out)
						continue_march = false

		if continue_march:
			active_marches.append(m)

	s["rt_marches"] = active_marches

static func _try_auto_merge_at(s: Dictionary, nid: String, convoy_id: String, out: Dictionary) -> void:
	var convoy := _find_legion(s, convoy_id)
	if convoy.is_empty():
		return
	var max_u := Rules.max_legion_units()
	for lg: Dictionary in _ally_legions_at(s, nid):
		if str(lg.id) == convoy_id:
			continue
		var space := max_u - (lg.get("units", []) as Array).size()
		if space > 0:
			var moved := 0
			while space > 0 and not (convoy.units as Array).is_empty():
				(lg.units as Array).append((convoy.units as Array).pop_front())
				space -= 1
				moved += 1
			if moved > 0:
				out.popups.append({"node": nid, "text": "合编 +%d 编队" % moved, "color": "#38bdf8"})
			break
	if (convoy.get("units", []) as Array).is_empty():
		var kept: Array = []
		for lg2: Dictionary in s.get("player_legions", []):
			if str(lg2.id) != convoy_id:
				kept.append(lg2)
		s["player_legions"] = kept

static func _start_or_join_skirmish(s: Dictionary, nid: String, ally_legion_id: String, enemy_forces: Array, out: Dictionary) -> void:
	var existing := skirmish_at(s, nid)
	if not existing.is_empty():
		if not ally_legion_id.is_empty() and not (ally_legion_id in existing.ally_legion_ids):
			(existing.ally_legion_ids as Array).append(ally_legion_id)
		for ef: Dictionary in enemy_forces:
			var eid := str(ef.get("id", ""))
			if not eid.is_empty() and not (eid in existing.enemy_force_ids):
				(existing.enemy_force_ids as Array).append(eid)
		return

	var ally_ids: Array = []
	for lg: Dictionary in _ally_legions_at(s, nid):
		if not (str(lg.id) in ally_ids):
			ally_ids.append(str(lg.id))
	if not ally_legion_id.is_empty() and not (ally_legion_id in ally_ids):
		ally_ids.append(ally_legion_id)

	var enemy_ids: Array = []
	for ef: Dictionary in _enemies_at(s, nid):
		if not (str(ef.id) in enemy_ids):
			enemy_ids.append(str(ef.id))
	for ef2: Dictionary in enemy_forces:
		var eid2 := str(ef2.get("id", ""))
		if not eid2.is_empty() and not (eid2 in enemy_ids):
			enemy_ids.append(eid2)

	var tier := WorldMap.enemy_site_tier(nid)
	var is_major := tier in ["hq", "forward_base"]
	var sk := {
		"id": _alloc_job_id(s, "sk"),
		"node": nid,
		"ally_legion_ids": ally_ids,
		"enemy_force_ids": enemy_ids,
		"tick_accum": 0.0,
		"elapsed": 0.0,
		"is_major_base": is_major,
		"title": "%s 实时交火" % WorldMap.node_name(nid)
	}
	var sks: Array = s.get("rt_skirmishes", [])
	sks.append(sk)
	s["rt_skirmishes"] = sks
	out.popups.append({"node": nid, "text": "⚔ 接敌交火!", "color": "#f97316"})
	if is_major:
		out.notices.append("【大战爆发】%s 遭遇敌方重装基地！可点击战场【⚔ 接管RTS】亲自微操，或大地图远程火力压制！" % WorldMap.node_name(nid))
	else:
		out.notices.append("【前线接火】我军在 %s 与敌军展开实时交锋！" % WorldMap.node_name(nid))

static func _step_skirmishes(s: Dictionary, dt: float, out: Dictionary) -> void:
	var sks: Array = s.get("rt_skirmishes", [])
	if sks.is_empty():
		return
	var country := str(s.get("country", WorldMap.FACTION_ALLIED))
	var enemy_country := str(s.get("enemy_country", WorldMap.FACTION_SOVIET))
	var bm := boon_mods(s)
	var kept: Array = []

	for sk: Dictionary in sks:
		var nid := str(sk.get("node", ""))
		sk["elapsed"] = float(sk.get("elapsed", 0.0)) + dt
		sk["tick_accum"] = float(sk.get("tick_accum", 0.0)) + dt

		# 汇总存活双方
		var alive_allies: Array = []
		for lid: String in sk.get("ally_legion_ids", []):
			var lg := _find_legion(s, lid)
			if not lg.is_empty() and str(lg.get("node", "")) == nid and not (lg.get("units", []) as Array).is_empty():
				alive_allies.append(lg)
		var alive_enemies: Array = []
		for eid: String in sk.get("enemy_force_ids", []):
			var ef := _find_enemy(s, eid)
			if not ef.is_empty() and str(ef.get("node", "")) == nid and not (ef.get("units", []) as Array).is_empty():
				alive_enemies.append(ef)

		var ns: Dictionary = s.get("nodes", {}).get(nid, {})
		var ally_def_power := 0.0
		if str(ns.get("owner", "")) == "ally":
			ally_def_power = Rules.node_defense_power(s, nid, country) * float(bm.get("defense_power_mult", 1.0))
			if nid == "west_hq":
				ally_def_power += 60.0

		# 检查胜负是否已分
		if alive_enemies.is_empty():
			if not alive_allies.is_empty() or ally_def_power > 0.0:
				var winner_id := str(alive_allies[0].id) if not alive_allies.is_empty() else ""
				_capture_node_for_ally(s, nid, winner_id, out)
			out.structural_dirty = true
			continue
		if alive_allies.is_empty() and ally_def_power <= 0.0:
			out.popups.append({"node": nid, "text": "前线失利!", "color": "#ef4444"})
			out.notices.append("【战况通报】%s 进攻受挫，请补充兵力或调集防塔/超武再攻！" % WorldMap.node_name(nid))
			out.structural_dirty = true
			continue

		if float(sk.tick_accum) < SKIRMISH_TICK_INTERVAL:
			kept.append(sk)
			continue
		sk["tick_accum"] = float(sk.tick_accum) - SKIRMISH_TICK_INTERVAL

		# 计算本轮交火火力
		var ally_units: Array = []
		var ally_iron := false
		var ally_overdrive := false
		for lg: Dictionary in alive_allies:
			ally_units.append_array(lg.get("units", []))
			var buffs: Dictionary = lg.get("buffs", {})
			if int(buffs.get("iron_curtain", 0)) > 0:
				ally_iron = true
			if int(buffs.get("overdrive", 0)) > 0:
				ally_overdrive = true

		var enemy_units: Array = []
		for ef: Dictionary in alive_enemies:
			enemy_units.append_array(ef.get("units", []))

		var ally_pwr := _group_power(ally_units) * float(bm.get("damage_mult", 1.0))
		if ally_overdrive:
			ally_pwr *= 1.32
		ally_pwr += ally_def_power * 1.15

		var enemy_pwr := _group_power(enemy_units)
		var emp_on := int(ns.get("emp_until_turn", 0)) >= int(s.get("turn", 1))
		if str(ns.get("owner", "")) == "enemy" and not emp_on:
			var tier := WorldMap.enemy_site_tier(nid)
			if tier == "camp":
				enemy_pwr += 55.0
			elif tier == "forward_base":
				enemy_pwr += 120.0
			elif tier == "hq":
				enemy_pwr += 220.0

		# 发射 3D 实时交火炮弹与爆炸特效！
		out.fx_events.append({
			"kind": "skirmish_volley",
			"node": nid,
			"has_tower": ally_def_power > 0.0
		})

		# 对敌造成战损（每轮削血并概率击毁前排单位）
		var dmg_to_enemy := clampf((ally_pwr / maxf(45.0, enemy_pwr + 35.0)) * 0.26, 0.07, 0.62)
		var killed_e := _apply_skirmish_damage(alive_enemies, dmg_to_enemy)

		# 对我造成战损（铁幕护盾免疫大部分伤害；若仅有防塔迎敌则敌军消耗防塔耐久）
		var dmg_to_ally := clampf((enemy_pwr / maxf(50.0, ally_pwr + 40.0)) * 0.20, 0.04, 0.48)
		if ally_iron:
			dmg_to_ally *= 0.15
		var killed_a := _apply_skirmish_damage(alive_allies, dmg_to_ally) if not alive_allies.is_empty() else 0

		if killed_e > 0:
			out.popups.append({"node": nid, "text": "击毁敌军 -%d" % killed_e, "color": "#fb923c"})
		elif killed_a > 0:
			out.popups.append({"node": nid, "text": "战损 -%d" % killed_a, "color": "#fca5a5"})
		out.structural_dirty = true

		# 再次检查是否本轮结束战斗
		var e_left := 0
		for ef: Dictionary in alive_enemies:
			e_left += (ef.get("units", []) as Array).size()
		var a_left := 0
		for lg: Dictionary in alive_allies:
			a_left += (lg.get("units", []) as Array).size()

		if e_left <= 0:
			var winner_id := str(alive_allies[0].id) if not alive_allies.is_empty() else ""
			_capture_node_for_ally(s, nid, winner_id, out)
		elif a_left <= 0 and ally_def_power <= 0.0:
			out.popups.append({"node": nid, "text": "我军溃退!", "color": "#ef4444"})
		else:
			kept.append(sk)

	s["rt_skirmishes"] = kept

static func _apply_skirmish_damage(groups: Array, ratio: float) -> int:
	var kills := 0
	var dmg_budget := ratio
	for g: Dictionary in groups:
		var units: Array = g.get("units", [])
		if units.is_empty():
			continue
		# 从前排第一个单位开始承伤
		var target_idx := 0
		var u: Dictionary = units[target_idx]
		var hp := float(u.get("hp", 1.0)) - dmg_budget * 2.2
		if hp <= 0.05:
			units.remove_at(target_idx)
			kills += 1
		else:
			u["hp"] = hp
		# 顺带轻微溅射第二个单位
		if units.size() > 1:
			var u2: Dictionary = units[1]
			u2["hp"] = maxf(0.12, float(u2.get("hp", 1.0)) - dmg_budget * 0.65)
		g["units"] = units
	return kills

static func _capture_node_for_ally(s: Dictionary, nid: String, winner_legion_id: String, out: Dictionary) -> void:
	var ns: Dictionary = s.get("nodes", {}).get(nid, {})
	if ns.is_empty():
		return
	var prev_owner := str(ns.get("owner", "enemy"))
	var nd := WorldMap.node(nid)
	var is_wild := bool(nd.get("wild", false))
	var tier := WorldMap.enemy_site_tier(nid)

	ns["owner"] = "ally"
	ns["explored"] = true
	ns["camp_razed"] = true
	out.intel_dirty = true
	out.structural_dirty = true

	# 战利品与悬赏
	var reward_funds := 0
	if is_wild and not bool(ns.get("wild_looted", false)):
		ns["wild_looted"] = true
		reward_funds = int(nd.get("loot_funds", 420))
	elif prev_owner == "enemy":
		reward_funds = 650 if tier == "forward_base" else (380 if tier == "camp" else 220)
	if reward_funds > 0:
		s["funds"] = int(s.get("funds", 0)) + reward_funds
		out.funds_changed = true
		out.popups.append({"node": nid, "text": "★ 占领! +$%d" % reward_funds, "color": "#4ade80"})
	else:
		out.popups.append({"node": nid, "text": "★ 守卫成功!", "color": "#4ade80"})

	# 推进新手引导第 2 步（首次占领据点）
	if prev_owner != "ally":
		_advance_guide_step(s, 1, out)

	# 攻克敌方总司令部直接大胜！
	if nid == "east_hq":
		s["phase"] = "victory"
		out.notices.append("【战区大捷】铁幕战区司令部已全面解放，北陆联军赢得史诗胜利！")
		return

	# 攻克重要据点（敌军营 / 副大本营 / 野外金库 / 科技遗迹）弹出 3 选 1 战地空投奖励！
	var boon_worthy := prev_owner != "ally" and (
		tier in ["camp", "forward_base"]
		or str(nd.get("kind", "")) in ["wild_vault", "wild_ruin", "fortress", "rail_hub", "radar", "airfield"]
	)
	if boon_worthy and (s.get("rt_pending_boon", {}) as Dictionary).is_empty():
		_trigger_boon_choice(s, nid, winner_legion_id, out)

static func _trigger_boon_choice(s: Dictionary, nid: String, legion_id: String, out: Dictionary) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = int(hash("%s_%d_%d" % [nid, int(s.get("rt_clock", 0.0) * 10.0), int(s.get("funds", 0))]))
	var pool := BOON_POOL.duplicate(true)
	var picks: Array = []
	while picks.size() < 3 and not pool.is_empty():
		var i := rng.randi_range(0, pool.size() - 1)
		picks.append(pool[i])
		pool.remove_at(i)
	s["rt_pending_boon"] = {
		"node": nid,
		"node_name": WorldMap.node_name(nid),
		"legion_id": legion_id,
		"choices": picks
	}
	s["rt_paused"] = true
	out.auto_paused = true
	out.notices.append("【战地空投】攻克 %s，请选择 1 项战地强化奖励！" % WorldMap.node_name(nid))

## 玩家选择 3 选 1 战地空投奖励并自动恢复时间流逝！
static func apply_boon_choice(s: Dictionary, choice_idx: int) -> Dictionary:
	ensure_fields(s)
	var pending: Dictionary = s.get("rt_pending_boon", {})
	if pending.is_empty():
		return {"ok": false, "reason": "当前无待选奖励"}
	var choices: Array = pending.get("choices", [])
	if choice_idx < 0 or choice_idx >= choices.size():
		return {"ok": false, "reason": "无效选项"}
	var pick: Dictionary = choices[choice_idx]
	var bid := str(pick.get("id", ""))
	var nid := str(pending.get("node", "west_hq"))
	var lid := str(pending.get("legion_id", ""))
	var country := str(s.get("country", WorldMap.FACTION_ALLIED))
	var is_sov := country == WorldMap.FACTION_SOVIET
	var bm: Dictionary = s.get("rt_boon_mods", {})
	var taken: Array = bm.get("taken", [])
	taken.append(bid)
	bm["taken"] = taken
	var msg := "已获得「%s」！" % str(pick.get("title", bid))
	var dummy_out := {"popups": [], "notices": []}

	match bid:
		"airdrop_tanks":
			_deliver_built_units(s, nid, country, "HTNK" if is_sov else "MTNK", 3, lid, dummy_out)
			msg = "已向 %s 空投 3 辆主力坦克！" % WorldMap.node_name(nid)
		"airdrop_heavy":
			_deliver_built_units(s, nid, country, "APOC" if is_sov else "SREF", 2, lid, dummy_out)
			msg = "已向 %s 空投 2 辆王牌重坦！" % WorldMap.node_name(nid)
		"firepower_up":
			bm["damage_mult"] = float(bm.get("damage_mult", 1.0)) + 0.18
		"economy_boom":
			bm["income_mult"] = float(bm.get("income_mult", 1.0)) + 0.25
			s["funds"] = int(s.get("funds", 0)) + 550
		"fast_construct":
			bm["build_speed_mult"] = float(bm.get("build_speed_mult", 1.0)) + 0.35
		"tower_overcharge":
			bm["defense_power_mult"] = float(bm.get("defense_power_mult", 1.0)) + 0.30
		"emergency_funds":
			s["funds"] = int(s.get("funds", 0)) + 1100
		"recon_sweep":
			var nodes_state: Dictionary = s.get("nodes", {})
			var revealed: Dictionary = {}
			Rules._mark_vision_hops(revealed, nid, 3)
			for rnid in revealed:
				if nodes_state.has(rnid):
					nodes_state[rnid]["explored"] = true
					nodes_state[rnid]["recon_turn"] = int(s.get("turn", 1)) + 2
			msg = "高空侦察扫描已揭开 %s 周边 3 跳大片黑幕！" % WorldMap.node_name(nid)
		"field_repair":
			for lg: Dictionary in s.get("player_legions", []):
				for u: Dictionary in lg.get("units", []):
					u["hp"] = minf(1.0, float(u.get("hp", 1.0)) + 0.45)
			s["command_energy"] = int(s.get("command_energy_max", 4))
		"blitz_engines":
			bm["march_speed_mult"] = float(bm.get("march_speed_mult", 1.0)) + 0.25

	s["rt_boon_mods"] = bm
	s["rt_pending_boon"] = {}
	s["rt_paused"] = false
	s["rt_income_per_sec"] = income_per_second(s)
	return {"ok": true, "message": msg, "node": nid}

static func _step_strategic_cycle(s: Dictionary, out: Dictionary) -> void:
	var next_turn := mini(int(s.get("max_turns", WorldMap.MAX_TURNS)), int(s.get("turn", 1)) + 1)
	s["turn"] = next_turn
	# 战略能量自动充能
	var emax := Rules.strategic_energy_max(s)
	s["command_energy_max"] = emax
	s["command_energy"] = mini(emax, int(s.get("command_energy", 0)) + Rules.strategic_energy_regen(s))
	# 冷却衰减
	var cds: Dictionary = s.get("power_cooldowns", {})
	for pid in cds.keys():
		var left := int(cds[pid]) - 1
		if left <= 0:
			cds.erase(pid)
		else:
			cds[pid] = left
	s["power_cooldowns"] = cds
	# 维修厂辐射自动回血 & 军团 AP 保持充沛（兼容战略技能）
	for lg: Dictionary in s.get("player_legions", []):
		if (lg.get("units", []) as Array).is_empty():
			continue
		lg["ap"] = int(lg.get("max_ap", WorldMap.UNIT_AP_MAX))
		var nid := str(lg.get("node", ""))
		if not is_legion_in_skirmish(s, str(lg.id)) and str(s.get("nodes", {}).get(nid, {}).get("owner", "")) == "ally":
			var heal := 0.28 if Rules.node_in_facility_aura(s, nid, "repair_bay") else 0.08
			for u: Dictionary in lg.get("units", []):
				u["hp"] = minf(1.0, float(u.get("hp", 1.0)) + heal)
		# 自动补兵托管（若玩家打开了该军团自动补兵开关）
		var ar: Dictionary = s.get("rt_auto_reinforce", {})
		if bool(ar.get(str(lg.id), false)) and not is_legion_in_skirmish(s, str(lg.id)):
			var max_u := Rules.max_legion_units()
			if (lg.get("units", []) as Array).size() < max_u and int(s.get("funds", 0)) >= 260:
				var country := str(s.get("country", WorldMap.FACTION_ALLIED))
				var auto_uid := "HTNK" if country == WorldMap.FACTION_SOVIET else "MTNK"
				var spawn_node := nid if str(s.get("nodes", {}).get(nid, {}).get("owner", "")) == "ally" else "west_hq"
				queue_build(s, "unit", spawn_node, auto_uid, 1, str(lg.id))
	out.structural_dirty = true

static func _step_enemy_ai_and_waves(s: Dictionary, dt: float, out: Dictionary) -> void:
	# 1) 敌方进攻波倒计时
	var wave_cd := float(s.get("rt_wave_countdown", 48.0)) - dt
	if wave_cd <= 0.0:
		var widx := int(s.get("rt_wave_index", 0)) + 1
		s["rt_wave_index"] = widx
		wave_cd = clampf(62.0 - float(widx) * 2.0, 38.0, 62.0)
		_launch_enemy_wave(s, widx, out)
	s["rt_wave_countdown"] = wave_cd

	# 2) 敌军后方基地常规缓慢补兵
	var ai_acc := float(s.get("rt_ai_accum", 0.0)) + dt
	if ai_acc >= AI_THINK_INTERVAL:
		ai_acc -= AI_THINK_INTERVAL
		var enemy_country := str(s.get("enemy_country", WorldMap.FACTION_SOVIET))
		var e_tk := "HTNK" if enemy_country == WorldMap.FACTION_SOVIET else "MTNK"
		var nodes_state: Dictionary = s.get("nodes", {})
		for ef: Dictionary in s.get("enemy_forces", []):
			if str(ef.get("faction", "enemy")) != "enemy":
				continue
			var enid := str(ef.get("node", ""))
			if str(nodes_state.get(enid, {}).get("owner", "")) != "enemy":
				continue
			var tier := WorldMap.enemy_site_tier(enid)
			if tier in ["camp", "forward_base", "hq"] and skirmish_at(s, enid).is_empty():
				var cap := 10 if tier == "camp" else (16 if tier == "forward_base" else 24)
				if (ef.get("units", []) as Array).size() < cap:
					var nu := int(s.get("next_uid", 500))
					s["next_uid"] = nu + 1
					(ef.units as Array).append({"uid": "e_rt_%d" % nu, "id": e_tk, "hp": 1.0, "rank": 0, "xp": 0.0})
					break
	s["rt_ai_accum"] = ai_acc

static func _launch_enemy_wave(s: Dictionary, wave_idx: int, out: Dictionary) -> void:
	var nodes_state: Dictionary = s.get("nodes", {})
	var enemy_country := str(s.get("enemy_country", WorldMap.FACTION_SOVIET))
	# 找到离己方领地最近的敌占基地作为出兵点
	var best_src := ""
	var best_target := ""
	var best_dist := 999
	for row: Dictionary in WorldMap.all_nodes():
		var nid := str(row.id)
		if str(nodes_state.get(nid, {}).get("owner", "")) != "enemy":
			continue
		if not skirmish_at(s, nid).is_empty():
			continue
		# BFS 找到最近的己方节点
		var q: Array = [[nid]]
		var vis: Dictionary = {nid: true}
		while not q.is_empty():
			var path: Array = q.pop_front()
			if path.size() > 5 or path.size() >= best_dist:
				continue
			var cur := str(path[-1])
			for nb: String in WorldMap.neighbors(cur):
				if vis.has(nb):
					continue
				if bool(nodes_state.get(nb, {}).get("bridge_broken", false)):
					continue
				if str(nodes_state.get(nb, {}).get("owner", "")) == "ally":
					best_src = nid
					best_target = nb
					best_dist = path.size()
					q.clear()
					break
				if str(nodes_state.get(nb, {}).get("owner", "")) == "enemy":
					vis[nb] = true
					var np := path.duplicate()
					np.append(nb)
					q.append(np)
	if best_src.is_empty() or best_target.is_empty():
		return

	# 构建敌军进攻纵队并沿真实公路出发！
	var e_path := _find_enemy_path(s, best_src, best_target)
	if e_path.size() < 2:
		return
	var nu := int(s.get("next_uid", 500))
	var wave_size := mini(10, 3 + wave_idx)
	var is_sov := enemy_country == WorldMap.FACTION_SOVIET
	var pool := ["HTNK", "FLAKT", "E2", "V3"] if is_sov else ["MTNK", "GGI", "E1", "FV"]
	var units: Array = []
	for i in wave_size:
		units.append({"uid": "ew_%d_%d" % [wave_idx, nu + i], "id": pool[i % pool.size()], "hp": 1.0, "rank": 0, "xp": 0.0})
	s["next_uid"] = nu + wave_size
	var fid := "enemy_wave_%d" % wave_idx
	var ef := {
		"id": fid,
		"name": "第%d波敌军反扑纵队" % wave_idx,
		"role": "raid",
		"faction": "enemy",
		"node": best_src,
		"intent_node": best_target,
		"last_seen_node": "",
		"last_seen_turn": 0,
		"units": units
	}
	(s.get("enemy_forces", []) as Array).append(ef)
	(s.get("rt_marches", []) as Array).append({
		"id": _alloc_job_id(s, "emarch"),
		"side": "enemy",
		"actor_kind": "enemy",
		"actor_id": fid,
		"path": e_path,
		"seg_idx": 0,
		"progress": 0.0,
		"speed": ENEMY_MARCH_SPEED,
		"intent": "attack"
	})
	s["rt_last_wave_target"] = best_target
	out.notices.append("【雷达预警】黑幕深处监测到敌军第 %d 波反扑动向，正朝 %s 方向逼近！请在路口抢建防御塔或调兵迎击！" % [wave_idx, WorldMap.node_name(best_target)])
	out.structural_dirty = true

static func _find_enemy_path(s: Dictionary, from_node: String, target_node: String) -> Array:
	var nodes_state: Dictionary = s.get("nodes", {})
	var q: Array = [[from_node]]
	var vis: Dictionary = {from_node: true}
	while not q.is_empty():
		var path: Array = q.pop_front()
		if path.size() > 7:
			continue
		var cur := str(path[-1])
		for nb: String in WorldMap.neighbors(cur):
			if vis.has(nb):
				continue
			if bool(nodes_state.get(nb, {}).get("bridge_broken", false)):
				continue
			var np := path.duplicate()
			np.append(nb)
			if nb == target_node:
				return np
			if str(nodes_state.get(nb, {}).get("owner", "")) == "enemy":
				vis[nb] = true
				q.append(np)
	return []

static func _advance_guide_step(s: Dictionary, expected_step: int, out: Dictionary) -> void:
	var cur := int(s.get("rt_guide_step", 0))
	if cur != expected_step:
		return
	s["rt_guide_step"] = cur + 1
	var bonus := 280 if cur < 2 else 450
	s["funds"] = int(s.get("funds", 0)) + bonus
	out.funds_changed = true
	if cur == 0:
		out.notices.append("【指挥引导 1/3 完成】矿场/采矿车就绪！奖励 +$%d，现在拖动或右键派部队驶入东方黑幕探索！" % bonus)
	elif cur == 1:
		out.notices.append("【指挥引导 2/3 完成】首次撕开黑幕夺下据点！奖励 +$%d，请在右侧栏选一座防御塔拍在前线防敌军反扑！" % bonus)
	elif cur == 2:
		out.notices.append("【指挥引导 3/3 全部完成】前线防线成型！奖励 +$%d，尽情扩张直捣东岸铁幕总司令部！" % bonus)

## 返回当前新手轻引导任务提示文本（3 步完成后返回空串）
static func guide_hint_text(s: Dictionary) -> String:
	var step_idx := int(s.get("rt_guide_step", 0))
	match step_idx:
		0:
			return "▶ 新手目标 1/3：点右侧栏【建筑 → 采矿车 或 矿区矿场】拍在己方基地/灰岩矿区（奖 +$280）"
		1:
			return "▶ 新手目标 2/3：选中铁河大桥军团，右键或拖动驶入东方漆黑黑幕，探明并夺下首个据点（奖 +$280）"
		2:
			return "▶ 新手目标 3/3：点右侧栏【防塔】在前线路口现场拍下 1 座防御塔迎击敌军波次（奖 +$450）"
	return ""

## 收集所有实时视野揭幕源（归一化坐标 + 揭幕半径），供 3D 纯黑幕 Shader 实时渲染！
static func compute_shroud_revealers(s: Dictionary, intel_info: Dictionary) -> Array:
	var out: Array = []
	var vis_map: Dictionary = intel_info.get("visibility", {})
	var nodes_state: Dictionary = s.get("nodes", {})

	# 1) 所有实时可见节点与已探索节点
	for row: Dictionary in WorldMap.all_nodes():
		var nid := str(row.id)
		var vis := str(vis_map.get(nid, "unexplored"))
		if vis == "unexplored":
			continue
		var norm: Vector2 = row.pos
		var ns: Dictionary = nodes_state.get(nid, {})
		var owner := str(ns.get("owner", "enemy"))
		var rad := 0.052
		if vis == "visible" and owner == "ally":
			var facs := Rules.node_facilities(s, nid)
			if "spy_clone" in facs:
				rad = 0.155
			elif "radar" in facs or str(row.get("kind", "")) in ["radar", "airfield"]:
				rad = 0.105
			elif str(row.get("kind", "")) == "hq" or not str(ns.get("base_kind", "")).is_empty():
				rad = 0.068
			else:
				rad = 0.056
		out.append({
			"pos": norm,
			"radius": rad,
			"live": vis == "visible"
		})

	# 2) 所有正在公路上实时行军的己方军团与 MCV（车队开到哪，黑幕实时撕开到哪！）
	for m: Dictionary in s.get("rt_marches", []):
		if str(m.get("side", "")) != "ally":
			continue
		out.append({
			"pos": march_norm_pos(m),
			"radius": 0.072,
			"live": true
		})

	# 3) 临时侦察脉冲
	for p: Dictionary in s.get("rt_scout_pulses", []):
		out.append({
			"pos": p.get("norm", Vector2(0.5, 0.5)),
			"radius": float(p.get("radius", 0.10)),
			"live": true
		})
	return out

static func _facility_cost(fac_id: String) -> int:
	var base := float(WorldMap.facility(fac_id).get("cost", 300))
	var disc := float(Rules.tech_mods().get("facility_cost_discount", 0.0))
	return maxi(80, int(round(base * (1.0 - disc))))

static func _group_power(units: Array) -> float:
	var total := 0.0
	for u: Dictionary in units:
		total += WorldMap.unit_power(u)
	return total
