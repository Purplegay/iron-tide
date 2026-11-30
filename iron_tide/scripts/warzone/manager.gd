extends Node
## 《铁潮：战区指挥》单机 SLG 核心管理器（独立 Autoload：Warzone）。
## 独立维护战区大地图状态、持久化存档、回合推进、敌方 AI 与 RTS 真实战损回写。

const WorldMap = preload("res://scripts/warzone/world_map.gd")
const Rules = preload("res://scripts/warzone/rules.gd")

const SAVE_FILE := "user://warzone_slg.itwz"
const SAVE_VERSION := 1

signal state_changed

var state: Dictionary = {}
var error: String = ""

func _ready() -> void:
	load_campaign()

func has_active_save() -> bool:
	return not state.is_empty() and int(state.get("turn", 0)) >= 1

func load_campaign() -> bool:
	error = ""
	if not FileAccess.file_exists(SAVE_FILE):
		state = {}
		return true
	var loaded := _read_file(SAVE_FILE)
	if loaded.is_empty():
		state = {}
		return false
	state = loaded
	return true

func _read_file(path: String) -> Dictionary:
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		error = "无法读取战区存档"
		return {}
	if file.get_length() > 32 * 1024 * 1024:
		error = "战区存档异常过大"
		return {}
	var envelope = file.get_var(false)
	if not envelope is Dictionary or int(envelope.get("version", 0)) != SAVE_VERSION or not envelope.get("payload") is PackedByteArray:
		error = "战区存档格式不兼容"
		return {}
	if BattleSaves.digest(envelope.payload) != str(envelope.get("sha", "")):
		error = "战区存档校验失败"
		return {}
	var decoded = bytes_to_var(envelope.payload)
	if not _valid_state(decoded):
		error = "战区存档数据无效"
		return {}
	return decoded

func _valid_state(value) -> bool:
	if not value is Dictionary:
		return false
	for key in ["id", "seed", "turn", "max_turns", "phase", "country", "enemy_country", "funds", "supply", "nodes", "player_legions", "enemy_forces", "engagements", "reports"]:
		if not value.has(key):
			return false
	if int(value.turn) < 1 or int(value.turn) > int(value.max_turns) + 1:
		return false
	return value.nodes is Dictionary and value.player_legions is Array and value.enemy_forces is Array

func commit(next: Dictionary) -> bool:
	if not _valid_state(next):
		error = "战区状态校验未通过，未写入存档"
		return false
	var payload := var_to_bytes(next)
	var tmp := SAVE_FILE + ".tmp"
	var file := FileAccess.open(tmp, FileAccess.WRITE)
	if file == null:
		error = "无法写入战区存档，请检查目录权限"
		return false
	file.store_var({"version": SAVE_VERSION, "sha": BattleSaves.digest(payload), "payload": payload})
	file.flush()
	var write_err := file.get_error()
	file.close()
	if write_err != OK or _read_file(tmp).is_empty():
		error = "战区临时存档校验失败"
		return false
	if FileAccess.file_exists(SAVE_FILE):
		DirAccess.copy_absolute(SAVE_FILE, SAVE_FILE + ".bak")
	if DirAccess.rename_absolute(tmp, SAVE_FILE) != OK:
		error = "无法替换战区存档"
		return false
	state = next
	error = ""
	state_changed.emit()
	return true

func reset_campaign() -> void:
	state = {}
	error = ""
	if FileAccess.file_exists(SAVE_FILE):
		DirAccess.remove_absolute(SAVE_FILE)
	if FileAccess.file_exists(SAVE_FILE + ".bak"):
		DirAccess.remove_absolute(SAVE_FILE + ".bak")
	state_changed.emit()

func start_new(country: String = WorldMap.FACTION_ALLIED, seed_value: int = 0) -> bool:
	var chosen := country if country in [WorldMap.FACTION_ALLIED, WorldMap.FACTION_SOVIET] else WorldMap.FACTION_ALLIED
	var enemy := WorldMap.FACTION_SOVIET if chosen == WorldMap.FACTION_ALLIED else WorldMap.FACTION_ALLIED
	var cid := Crypto.new().generate_random_bytes(12).hex_encode()
	var nodes_state: Dictionary = {}
	for row: Dictionary in WorldMap.NODES:
		nodes_state[str(row.id)] = {
			"owner": str(row.initial_owner),
			"bridge_broken": false,
			"fortified": str(row.kind) in ["fortress", "hq"],
			"recon_turn": 1 if str(row.initial_owner) == "ally" else -10
		}
	var next: Dictionary = {
		"id": cid,
		"seed": seed_value if seed_value != 0 else hash(cid),
		"turn": 1,
		"max_turns": WorldMap.MAX_TURNS,
		"phase": "briefing",
		"country": chosen,
		"enemy_country": enemy,
		"funds": 680,
		"supply": 85,
		"enemy_reserve_funds": 500,
		"east_hq_hold_turns": 0,
		"enemy_phase_done": false,
		"next_uid": 100,
		"nodes": nodes_state,
		"player_legions": WorldMap.initial_player_legions(chosen),
		"enemy_forces": WorldMap.initial_enemy_forces(enemy),
		"engagements": [],
		"pending_battle_id": "",
		"reports": [],
		"turn_events": [],
		"last_battle_summary": {}
	}
	_refresh_briefing_reports(next, [
		"战区目标：在 %d 回合内夺下「铁幕战区司令部」，并在补给连通的状态下坚守 1 回合。" % WorldMap.MAX_TURNS,
		"北线态势：第一装甲集群已推进至铁河大桥，前方红松铁路枢纽可发起攻坚；注意鹰巢机场驻有敌军破袭突击群，若大桥防守空虚可能被绕后切补给。",
		"南线态势：第二机动师位于霜港总指挥部，可北上护桥支援，或经黑水渡口开辟南线矿谷绕行路线。"
	])
	return commit(next)

func acknowledge_briefing() -> bool:
	if state.get("phase", "") != "briefing":
		return false
	var next := state.duplicate(true)
	next.phase = "orders"
	return commit(next)

func get_legion(legion_id: String, source: Dictionary = {}) -> Dictionary:
	var s := source if not source.is_empty() else state
	for row: Dictionary in s.get("player_legions", []):
		if str(row.id) == legion_id:
			return row
	return {}

func get_engagement(eng_id: String, source: Dictionary = {}) -> Dictionary:
	var s := source if not source.is_empty() else state
	for row: Dictionary in s.get("engagements", []):
		if str(row.id) == eng_id:
			return row
	return {}

func supply_info(source: Dictionary = {}) -> Dictionary:
	var s := source if not source.is_empty() else state
	return Rules.compute_supply(s)

func intel_info(source: Dictionary = {}) -> Dictionary:
	var s := source if not source.is_empty() else state
	return Rules.compute_intel(s)

func income_info(source: Dictionary = {}) -> Dictionary:
	var s := source if not source.is_empty() else state
	return Rules.compute_income(s)

## 检查军团当前是否可向目标节点下达「推进 / 强渡夺桥」命令
func can_order_advance(legion_id: String, target_node: String) -> Dictionary:
	var legion := get_legion(legion_id)
	if legion.is_empty() or legion.units.is_empty():
		return {"ok": false, "reason": "军团无可用兵力"}
	var from_node := str(legion.node)
	if from_node == target_node:
		return {"ok": false, "reason": "已在目标节点"}
	if not WorldMap.is_adjacent(from_node, target_node):
		return {"ok": false, "reason": "只能向相邻节点推进"}
	var target_state: Dictionary = state.nodes.get(target_node, {})
	var target_broken := bool(target_state.get("bridge_broken", false))
	var target_owner := str(target_state.get("owner", ""))
	if target_broken:
		# 敌占断桥允许发起「强渡夺桥/解围」战斗；己方已控断桥则需先抢修桥梁再通行
		if target_owner == "enemy" or not _enemies_at(state, target_node).is_empty():
			return {"ok": true, "reason": "强渡夺桥（清除桥头敌军后可抢修桥梁）", "bridge_assault": true}
		return {"ok": false, "reason": "%s 处于断桥状态，请先下达「抢修桥梁」命令" % WorldMap.node_name(target_node)}
	return {"ok": true, "reason": ""}

## 检查军团能否对相邻（或自身所在）断桥下达抢修命令
func repairable_bridge_for(legion_id: String) -> String:
	var legion := get_legion(legion_id)
	if legion.is_empty() or legion.units.is_empty():
		return ""
	var sup := Rules.compute_supply(state)
	var cur := str(legion.node)
	if str(sup.status.get(cur, "cut")) == "cut":
		return ""
	var candidates: Array[String] = [cur]
	candidates.append_array(WorldMap.neighbors(cur))
	for nid: String in candidates:
		var ns: Dictionary = state.nodes.get(nid, {})
		if bool(ns.get("bridge_broken", false)) and str(ns.get("owner", "")) == "ally" and _enemies_at(state, nid).is_empty():
			return nid
	return ""

## 找到军团撤离时的最近安全己方节点
func evacuation_destination(legion_id: String, source: Dictionary = {}) -> String:
	var s := source if not source.is_empty() else state
	var legion := get_legion(legion_id, s)
	if legion.is_empty():
		return "west_hq"
	var cur := str(legion.node)
	var sup := Rules.compute_supply(s)
	# 优先撤到相邻的补给连通己方节点
	for nb: String in WorldMap.neighbors(cur):
		var ns: Dictionary = s.nodes.get(nb, {})
		if str(ns.get("owner", "")) == "ally" and not bool(ns.get("bridge_broken", false)) and str(sup.status.get(nb, "cut")) != "cut":
			return nb
	# 其次尝试上次安全出发点（若仍由我方控制且未断桥）
	var last_safe := str(legion.get("last_safe_node", "west_hq"))
	if last_safe != cur and str(s.nodes.get(last_safe, {}).get("owner", "")) == "ally" and not bool(s.nodes.get(last_safe, {}).get("bridge_broken", false)):
		return last_safe
	# 再其次寻找全图距离当前节点最近的己方连通节点（模拟渡河突围撤回后方）
	var best := "north_depot" if str(s.nodes.get("north_depot", {}).get("owner", "")) == "ally" else "west_hq"
	var cur_pos: Vector2 = WorldMap.node(cur).get("pos", Vector2.ZERO)
	var best_dist := INF
	for row: Dictionary in WorldMap.NODES:
		var nid := str(row.id)
		if nid == cur:
			continue
		if str(s.nodes.get(nid, {}).get("owner", "")) == "ally" and str(sup.status.get(nid, "cut")) != "cut":
			var d := cur_pos.distance_to(row.pos)
			if d < best_dist:
				best_dist = d
				best = nid
	return best

func set_order(legion_id: String, kind: String, target_node: String = "") -> bool:
	if state.get("phase", "") not in ["orders", "briefing"]:
		error = "当前阶段不可下达军团命令"
		return false
	var next := state.duplicate(true)
	next.phase = "orders"
	var legion := get_legion(legion_id, next)
	if legion.is_empty() or legion.units.is_empty():
		error = "该军团已无可用作战单位"
		return false

	var sup := Rules.compute_supply(next)
	var cur_node := str(legion.node)
	var cur_supply := str(sup.status.get(cur_node, "cut"))

	match kind:
		"advance":
			var check := can_order_advance(legion_id, target_node)
			if not check.ok:
				error = str(check.reason)
				return false
			legion.order = {"kind": "advance", "target": target_node, "bridge_assault": bool(check.get("bridge_assault", false))}
		"fortify":
			legion.order = {"kind": "fortify", "target": cur_node}
		"recon":
			legion.order = {"kind": "recon", "target": cur_node}
		"resupply":
			if cur_supply == "cut":
				error = "补给线已切断，无法在此执行整补！请先解围、修桥或选择撤离。"
				return false
			var quote := Rules.repair_quote(legion.units, cur_supply)
			if int(quote.funds) == 0:
				error = "该军团全员满血，无需整补。"
				return false
			if int(next.funds) < int(quote.funds) or int(next.supply) < int(quote.supply):
				error = "资源不足：整补需要 资金 %d、补给 %d" % [int(quote.funds), int(quote.supply)]
				return false
			legion.order = {"kind": "resupply", "target": cur_node, "funds": int(quote.funds), "supply": int(quote.supply)}
		"repair_bridge":
			var bridge_id := target_node if not target_node.is_empty() else repairable_bridge_for(legion_id)
			if bridge_id.is_empty() or not bool(next.nodes.get(bridge_id, {}).get("bridge_broken", false)):
				error = "附近没有可抢修的己方断桥"
				return false
			if cur_supply == "cut":
				error = "当前军团自身断供，需由补给连通一侧的部队抢修桥梁"
				return false
			var bdef := WorldMap.node(bridge_id)
			var rf := int(bdef.get("repair_funds", 240))
			var rs := int(bdef.get("repair_supply", 25))
			if int(next.funds) < rf or int(next.supply) < rs:
				error = "资源不足：抢修 %s 需要 资金 %d、补给 %d" % [WorldMap.node_name(bridge_id), rf, rs]
				return false
			legion.order = {"kind": "repair_bridge", "target": bridge_id, "funds": rf, "supply": rs}
		"evacuate":
			if cur_node == "west_hq":
				error = "已位于总指挥部，无需撤离"
				return false
			var dest := evacuation_destination(legion_id, next)
			legion.order = {"kind": "evacuate", "target": dest}
		"clear":
			legion.order = {}
		_:
			error = "未知命令类型"
			return false

	return commit(next)

## 在补给连通节点直接招募单位进入军团编制（断供禁用）
func recruit_unit(legion_id: String, unit_id: String) -> bool:
	if state.get("phase", "") not in ["orders", "briefing"]:
		error = "只能在命令部署阶段招募补员"
		return false
	var next := state.duplicate(true)
	next.phase = "orders"
	var legion := get_legion(legion_id, next)
	if legion.is_empty():
		error = "军团不存在"
		return false
	if legion.units.size() >= 10:
		error = "该军团编制已达上限（10 编队）"
		return false
	var sup := Rules.compute_supply(next)
	var cur_supply := str(sup.status.get(str(legion.node), "cut"))
	if cur_supply == "cut":
		error = "补给线已切断，无法在前线招募补员！"
		return false
	var spec := WorldMap.recruit_spec(str(next.country), unit_id)
	if spec.is_empty():
		error = "当前阵营无法招募该兵种"
		return false
	if bool(spec.get("rail_only", false)) and cur_supply != "rail":
		error = "重装单位需在铁路连通节点招募（如霜港或已连通的红松枢纽）"
		return false
	var f_cost := int(spec.funds)
	var s_cost := int(spec.supply)
	if cur_supply == "rail":
		f_cost = int(round(float(f_cost) * 0.85))
	if int(next.funds) < f_cost or int(next.supply) < s_cost:
		error = "资源不足：需要 资金 %d、补给 %d" % [f_cost, s_cost]
		return false
	next.funds = int(next.funds) - f_cost
	next.supply = int(next.supply) - s_cost
	var uid := "rec_%d" % int(next.next_uid)
	next.next_uid = int(next.next_uid) + 1
	legion.units.append({"uid": uid, "id": unit_id, "hp": 1.0, "rank": 0, "xp": 0.0})
	next.turn_events.append("%s 在 %s 补充了 1 编队 %s（消耗资金 %d、补给 %d）。" % [str(legion.name), WorldMap.node_name(str(legion.node)), WorldMap.unit_name(unit_id), f_cost, s_cost])
	return commit(next)

## 提交并执行本回合全部命令
func commit_orders() -> bool:
	if state.get("phase", "") not in ["orders", "briefing"]:
		error = "当前阶段无法提交命令"
		return false
	var next := state.duplicate(true)
	next.phase = "orders"
	next.engagements = []
	next.enemy_phase_done = false
	next.turn_events = []

	var sup := Rules.compute_supply(next)
	# 清除上一回合的临时驻防标记（保留要塞与司令部固有防御）
	for nid: String in next.nodes:
		var kind := str(WorldMap.node(nid).get("kind", ""))
		next.nodes[nid].fortified = kind in ["fortress", "hq"]

	# 1) 先执行非进攻类命令：侦察、整补、驻防、抢修桥梁、撤离
	for legion: Dictionary in next.player_legions:
		if legion.units.is_empty():
			legion.order = {}
			continue
		var order: Dictionary = legion.get("order", {})
		var o_kind := str(order.get("kind", "fortify"))
		var cur_node := str(legion.node)
		var cur_supply := str(sup.status.get(cur_node, "cut"))
		match o_kind:
			"recon":
				next.nodes[cur_node].recon_turn = int(next.turn)
				next.turn_events.append("%s 在 %s 派出侦察分队，已更新周边两跳内确认情报。" % [str(legion.name), WorldMap.node_name(cur_node)])
			"fortify":
				next.nodes[cur_node].fortified = true
				next.turn_events.append("%s 在 %s 构筑阵地固守。" % [str(legion.name), WorldMap.node_name(cur_node)])
			"resupply":
				if cur_supply == "cut":
					next.turn_events.append("%s 在 %s 因断供未能完成整补。" % [str(legion.name), WorldMap.node_name(cur_node)])
				else:
					var quote := Rules.repair_quote(legion.units, cur_supply)
					if int(next.funds) >= int(quote.funds) and int(next.supply) >= int(quote.supply):
						next.funds = int(next.funds) - int(quote.funds)
						next.supply = int(next.supply) - int(quote.supply)
						for row: Dictionary in legion.units:
							row.hp = minf(1.0, float(row.hp) + float(quote.heal_ratio))
						next.turn_events.append("%s 在 %s 完成%s整补（消耗资金 %d、补给 %d）。" % [
							str(legion.name), WorldMap.node_name(cur_node),
							"铁路满血" if cur_supply == "rail" else "公路野战",
							int(quote.funds), int(quote.supply)
						])
			"repair_bridge":
				var bridge_id := str(order.get("target", ""))
				var rf := int(order.get("funds", 240))
				var rs := int(order.get("supply", 25))
				if bool(next.nodes.get(bridge_id, {}).get("bridge_broken", false)) and int(next.funds) >= rf and int(next.supply) >= rs:
					next.funds = int(next.funds) - rf
					next.supply = int(next.supply) - rs
					next.nodes[bridge_id].bridge_broken = false
					next.nodes[bridge_id].fortified = true
					if _legions_at(next, bridge_id).is_empty():
						legion.last_safe_node = cur_node
						legion.node = bridge_id
					next.turn_events.append("%s 成功抢修并进驻守护 %s，跨河通道与补给线已恢复！（消耗资金 %d、补给 %d）" % [
						str(legion.name), WorldMap.node_name(bridge_id), rf, rs
					])
			"evacuate":
				var dest := str(order.get("target", evacuation_destination(str(legion.id), next)))
				var blocking_enemies := _adjacent_or_local_enemies(next, cur_node)
				if blocking_enemies.is_empty():
					legion.node = dest
					legion.last_safe_node = dest
					next.turn_events.append("%s 顺利从 %s 撤回 %s。" % [str(legion.name), WorldMap.node_name(cur_node), WorldMap.node_name(dest)])
				else:
					next.engagements.append(_make_engagement(next, "evacuate", cur_node, str(legion.id), blocking_enemies, cur_supply, dest))
					next.turn_events.append("%s 正在敌军压迫下从 %s 向 %s 实施战术撤离。" % [str(legion.name), WorldMap.node_name(cur_node), WorldMap.node_name(dest)])

	# 2) 再结算我方推进命令（遇敌则加入交战队列，无敌则直接推进并占领）
	for legion: Dictionary in next.player_legions:
		if legion.units.is_empty():
			continue
		var order: Dictionary = legion.get("order", {})
		if str(order.get("kind", "")) != "advance":
			continue
		var from_node := str(legion.node)
		var target_node := str(order.get("target", ""))
		var cur_supply := str(sup.status.get(from_node, "cut"))
		var defenders := _enemy_ids_at(next, target_node)
		var is_bridge_assault := bool(order.get("bridge_assault", false)) or (target_node in ["iron_bridge", "south_ford"] and str(next.nodes[target_node].owner) == "enemy")
		if defenders.is_empty():
			# 无驻军：直接推进并夺取控制权
			if not bool(next.nodes[target_node].get("bridge_broken", false)):
				legion.last_safe_node = from_node
				legion.node = target_node
			next.nodes[target_node].owner = "ally"
			next.nodes[target_node].recon_turn = int(next.turn)
			next.turn_events.append("%s 无阻力进占 %s。" % [str(legion.name), WorldMap.node_name(target_node)])
		else:
			var kind := "defend_bridge" if is_bridge_assault else "assault"
			next.engagements.append(_make_engagement(next, kind, target_node, str(legion.id), defenders, cur_supply, from_node))
			next.turn_events.append("%s 向 %s 发起%s，与敌军遭遇！" % [
				str(legion.name), WorldMap.node_name(target_node),
				"夺桥解围战" if kind == "defend_bridge" else "攻坚战"
			])

	# 清空军团待执行命令槽
	for legion: Dictionary in next.player_legions:
		legion.order = {}

	if not next.engagements.is_empty():
		next.phase = "engagements"
		return commit(next)

	# 本回合我方没有交战，直接推进敌方回合
	return _advance_after_player_engagements(next)

func _make_engagement(s: Dictionary, kind: String, node_id: String, legion_id: String, enemy_ids: Array, supply_status: String, fallback_node: String, sabotage_bridge: bool = false) -> Dictionary:
	var eid := "eng_t%d_%d_%s" % [int(s.turn), s.engagements.size() + 1, node_id]
	var titles := {
		"assault": "攻坚战 · 夺取 %s" % WorldMap.node_name(node_id),
		"defend_bridge": "守桥解围战 · %s" % WorldMap.node_name(node_id),
		"evacuate": "战术撤离 · 脱离 %s" % WorldMap.node_name(node_id)
	}
	return {
		"id": eid,
		"kind": kind,
		"title": titles.get(kind, "战区交战 · " + WorldMap.node_name(node_id)),
		"node": node_id,
		"legion_id": legion_id,
		"enemy_ids": enemy_ids.duplicate(),
		"supply_status": supply_status,
		"fallback_node": fallback_node,
		"sabotage_bridge": sabotage_bridge,
		"resolved": false,
		"outcome": "",
		"summary": ""
	}

## 自动结算单场交战
func resolve_auto(engagement_id: String) -> bool:
	if state.get("phase", "") != "engagements":
		error = "当前不在交战解决阶段"
		return false
	var next := state.duplicate(true)
	var eng := get_engagement(engagement_id, next)
	if eng.is_empty() or bool(eng.get("resolved", false)):
		error = "该交战不存在或已解决"
		return false
	var res := Rules.execute_auto_resolve(next, eng)
	_apply_engagement_outcome(next, eng, str(res.outcome), "自动结算：我方损失 %d 编队（幸存 %d），敌方损失 %d 编队（残余 %d）。" % [
		int(res.player_lost), int(res.player_after), int(res.enemy_lost), int(res.enemy_after)
	])
	return _finalize_engagement_step(next)

## 启动真实 RTS 战场解决单场交战
func launch_rts_battle(engagement_id: String) -> bool:
	if state.get("phase", "") != "engagements":
		error = "当前不在交战解决阶段"
		return false
	var eng := get_engagement(engagement_id, state)
	if eng.is_empty() or bool(eng.get("resolved", false)):
		error = "该交战不存在或已解决"
		return false
	var legion := get_legion(str(eng.legion_id), state)
	if legion.is_empty() or legion.units.is_empty():
		error = "参战军团无可用兵力"
		return false

	var next := state.duplicate(true)
	next.phase = "battle"
	next.pending_battle_id = engagement_id
	if not commit(next):
		return false
	return prepare_battle_request(engagement_id)

func prepare_battle_request(engagement_id: String) -> bool:
	var eng := get_engagement(engagement_id, state)
	if eng.is_empty():
		error = "缺少待进入的交战配置"
		return false
	var legion := get_legion(str(eng.legion_id), state)
	var enemy_units: Array = []
	for ef: Dictionary in state.get("enemy_forces", []):
		if str(ef.id) in eng.enemy_ids:
			for u: Dictionary in ef.units:
				var copy := u.duplicate(true)
				copy.force_id = str(ef.id)
				enemy_units.append(copy)

	var node_def := WorldMap.node(str(eng.node))
	var rts_map := str(node_def.get("rts_map", "exp_plain"))
	var cut := str(eng.get("supply_status", "road")) == "cut"
	var starting_funds := 0 if (cut or str(eng.kind) == "evacuate") else (1200 if str(eng.supply_status) == "rail" else 800)

	BattleSaves.pending = {}
	var config := {
		"country": str(state.country),
		"enemy_country": str(state.enemy_country),
		"difficulty": 1,
		"map_layout": rts_map,
		"map_size": 2400,
		"starting_funds": starting_funds,
		"victory_condition": "short",
		"fog_of_war": false
	}
	BattleRequest.configure_skirmish(MatchRules.EXTENDED, config)
	BattleRequest.freeze_combat_context()
	BattleRequest.combat_context.warzone = {
		"campaign_id": str(state.id),
		"turn": int(state.turn),
		"engagement_id": engagement_id,
		"title": str(eng.title),
		"kind": str(eng.kind),
		"node": str(eng.node),
		"node_name": WorldMap.node_name(str(eng.node)),
		"legion_id": str(legion.id),
		"legion_name": str(legion.name),
		"supply_status": str(eng.supply_status),
		"player_units": legion.units.duplicate(true),
		"enemy_units": enemy_units,
		"airfield_bonus": str(state.nodes.get("north_airfield", {}).get("owner", "")) == "ally"
	}
	return true

func owns_current_battle() -> bool:
	var wz := Rules.context()
	return state.get("phase", "") == "battle" and not wz.is_empty() and str(wz.get("campaign_id", "")) == str(state.get("id", "")) and str(wz.get("engagement_id", "")) == str(state.get("pending_battle_id", ""))

## 从真实 RTS 战场采集存活单位的精确血量、军衔和经验，并回写大地图状态！
## outcome_kind: "victory" | "defeat" | "evacuated"
func settle_rts_battle(world, outcome_kind: String, extracted_uids: Array = []) -> Dictionary:
	if not owns_current_battle():
		error = "当前战斗不属于进行中的战区存档"
		return {}
	var next := state.duplicate(true)
	var eng_id := str(next.pending_battle_id)
	var eng := get_engagement(eng_id, next)
	if eng.is_empty():
		error = "找不到对应的战区交战记录"
		return {}

	var legion := get_legion(str(eng.legion_id), next)
	var p_before: int = legion.units.size()
	var e_before := 0
	for ef: Dictionary in next.enemy_forces:
		if str(ef.id) in eng.enemy_ids:
			e_before += ef.units.size()

	# 1) 采集己方真实存活的军团本体单位（战场临时生产的单位不带 MEMBER_TAG，默认不带出！）
	var surviving_player: Array = []
	var use_extract_filter := outcome_kind == "evacuated" and not extracted_uids.is_empty()
	for unit in world.units:
		if not world.actor_alive(unit) or unit.side != "ally":
			continue
		if not unit.special.get(Rules.MEMBER_TAG, false):
			continue
		var uid := str(unit.special.get(Rules.UID_TAG, ""))
		if use_extract_filter and uid not in extracted_uids:
			continue
		surviving_player.append({
			"uid": uid if not uid.is_empty() else "srv_%d" % surviving_player.size(),
			"id": str(unit.unit_id),
			"hp": clampf(unit.hp / maxf(1.0, unit.max_hp), 0.08, 1.0),
			"rank": clampi(int(unit.veteran_level), 0, 2),
			"xp": float(unit._vet_kills)
		})

	# 若玩家手动点「战术撤退」且没有专门指定撤离区名单，允许带走场上仍存活的军团单位（承受轻度殿后损耗）
	if outcome_kind == "evacuated" and not use_extract_filter:
		for row: Dictionary in surviving_player:
			row.hp = clampf(float(row.hp) * 0.90, 0.12, 1.0)

	legion.units = surviving_player

	# 2) 采集敌方真实存活的部队（不凭空满血复活！）
	var enemy_by_force: Dictionary = {}
	for eid: String in eng.enemy_ids:
		enemy_by_force[eid] = []
	if outcome_kind != "victory":
		for unit in world.units:
			if not world.actor_alive(unit) or unit.side != "enemy":
				continue
			if not unit.special.get(Rules.ENEMY_TAG, false):
				continue
			var fid := str(unit.special.get("warzone_force_id", eng.enemy_ids[0] if not eng.enemy_ids.is_empty() else ""))
			if not enemy_by_force.has(fid):
				enemy_by_force[fid] = []
			enemy_by_force[fid].append({
				"uid": str(unit.special.get(Rules.UID_TAG, "esrv_%d" % enemy_by_force[fid].size())),
				"id": str(unit.unit_id),
				"hp": clampf(unit.hp / maxf(1.0, unit.max_hp), 0.08, 1.0),
				"rank": clampi(int(unit.veteran_level), 0, 2),
				"xp": float(unit._vet_kills)
			})
	for ef: Dictionary in next.enemy_forces:
		if enemy_by_force.has(str(ef.id)):
			ef.units = enemy_by_force[str(ef.id)]

	var p_after := surviving_player.size()
	var e_after := 0
	for fid in enemy_by_force:
		e_after += (enemy_by_force[fid] as Array).size()

	var summary := "实机指挥（%s）：带回幸存 %d / %d 编队（阵亡 %d），敌军剩余 %d / %d 编队。" % [
		"胜利" if outcome_kind == "victory" else ("战术撤离" if outcome_kind == "evacuated" else "失利"),
		p_after, p_before, p_before - p_after, e_after, e_before
	]
	next.last_battle_summary = {
		"title": str(eng.title),
		"outcome": outcome_kind,
		"player_before": p_before,
		"player_after": p_after,
		"player_lost": p_before - p_after,
		"enemy_before": e_before,
		"enemy_after": e_after,
		"enemy_lost": e_before - e_after,
		"avg_hp": Rules.average_hp(surviving_player),
		"summary": summary
	}
	next.pending_battle_id = ""
	next.phase = "engagements"

	_apply_engagement_outcome(next, eng, outcome_kind, summary)
	_finalize_engagement_step(next)
	return next.last_battle_summary

func _apply_engagement_outcome(next: Dictionary, eng: Dictionary, outcome: String, summary: String) -> void:
	eng.resolved = true
	eng.outcome = outcome
	eng.summary = summary

	var legion := get_legion(str(eng.legion_id), next)
	var nid := str(eng.node)
	var kind := str(eng.kind)
	var fallback := str(eng.get("fallback_node", legion.get("last_safe_node", "west_hq")))

	if kind == "evacuate":
		# 撤离：幸存部队退至目标安全节点，原节点若有敌军压迫则可能失守
		if not legion.units.is_empty():
			legion.node = fallback
			legion.last_safe_node = fallback
		next.turn_events.append("%s 撤离至 %s。%s" % [str(legion.name), WorldMap.node_name(fallback), summary])
		return

	if outcome == "victory":
		# 驱逐该节点残余敌军（若有幸存敌军则退回敌方邻近节点，破袭群进入 2 回合整顿冷却）
		for ef: Dictionary in next.enemy_forces:
			if str(ef.id) in eng.enemy_ids and not ef.units.is_empty():
				var retreat_to := _enemy_retreat_node(next, nid)
				ef.node = retreat_to
				ef.last_seen_node = retreat_to
				ef.last_seen_turn = int(next.turn)
				if str(ef.role) == "切补给":
					ef.sabotage_cooldown_until = int(next.turn) + 2
		next.nodes[nid].owner = "ally"
		next.nodes[nid].recon_turn = int(next.turn)
		if not legion.units.is_empty():
			if bool(next.nodes[nid].get("bridge_broken", false)):
				# 强渡夺桥胜利后控制桥头，部队停在出发岸准备下回合抢修桥梁（避免陷在断桥上）
				next.turn_events.append("%s 夺回断桥 %s 控制权！下回合可立即抢修桥梁。%s" % [str(legion.name), WorldMap.node_name(nid), summary])
			else:
				if str(legion.node) != nid:
					legion.last_safe_node = str(legion.node)
					legion.node = nid
				next.turn_events.append("%s 攻占/守住 %s！%s" % [str(legion.name), WorldMap.node_name(nid), summary])
	elif outcome == "evacuated":
		if not legion.units.is_empty():
			legion.node = fallback
		if bool(eng.get("sabotage_bridge", false)) and WorldMap.node(nid).get("bridge", false):
			next.nodes[nid].owner = "enemy"
			next.nodes[nid].bridge_broken = true
			next.turn_events.append("%s 主动撤离至 %s；敌军趁机炸毁 %s，补给线中断！%s" % [str(legion.name), WorldMap.node_name(fallback), WorldMap.node_name(nid), summary])
		else:
			next.turn_events.append("%s 战术撤离至 %s，保全残存主力。%s" % [str(legion.name), WorldMap.node_name(fallback), summary])
	else:
		# 战败
		if not legion.units.is_empty():
			legion.node = fallback
		if kind == "defend_bridge":
			next.nodes[nid].owner = "enemy"
			if bool(eng.get("sabotage_bridge", false)) and WorldMap.node(nid).get("bridge", false):
				next.nodes[nid].bridge_broken = true
				next.turn_events.append("%s 守桥失利！敌军攻占并炸毁 %s，北线补给已断！%s" % [str(legion.name), WorldMap.node_name(nid), summary])
			else:
				next.turn_events.append("%s 守卫 %s 失利，退回 %s。%s" % [str(legion.name), WorldMap.node_name(nid), WorldMap.node_name(fallback), summary])
		else:
			next.turn_events.append("%s 进攻 %s 受挫，退回 %s。%s" % [str(legion.name), WorldMap.node_name(nid), WorldMap.node_name(fallback), summary])

func _finalize_engagement_step(next: Dictionary) -> bool:
	for eng: Dictionary in next.engagements:
		if not bool(eng.get("resolved", false)):
			next.phase = "engagements"
			return commit(next)
	if not bool(next.get("enemy_phase_done", false)):
		return _advance_after_player_engagements(next)
	return _finish_turn(next)

## 玩家进攻全部结算完毕后，执行敌方回合（切补给 / 守枢纽 / 调预备队）
func _advance_after_player_engagements(next: Dictionary) -> bool:
	next.enemy_phase_done = true
	var enemy_actions := Rules.plan_enemy_turn(next)
	var new_engagements: Array = []

	for act: Dictionary in enemy_actions:
		var ef := _find_enemy(next, str(act.enemy_id))
		if ef.is_empty() or ef.units.is_empty():
			continue
		var from_node := str(act.from)
		var to_node := str(act.to)
		var sabotage := bool(act.get("sabotage_bridge", false))
		if to_node == from_node:
			if sabotage and WorldMap.node(to_node).get("bridge", false) and not bool(next.nodes[to_node].bridge_broken):
				next.nodes[to_node].bridge_broken = true
				next.turn_events.append("警报：敌军「%s」炸毁了 %s！" % [str(ef.name), WorldMap.node_name(to_node)])
			continue

		var defenders := _legions_at(next, to_node)
		if defenders.is_empty():
			# 敌军长驱直入（核心闭环：空虚的铁河大桥被破袭突击群夺占并炸断！）
			ef.node = to_node
			ef.last_seen_node = to_node
			ef.last_seen_turn = int(next.turn)
			next.nodes[to_node].owner = "enemy"
			if sabotage and WorldMap.node(to_node).get("bridge", false):
				next.nodes[to_node].bridge_broken = true
				next.turn_events.append("【补给切断】敌军「%s」绕后突袭空虚的 %s 并炸毁桥面！北线补给动脉已彻底切断！" % [str(ef.name), WorldMap.node_name(to_node)])
			else:
				next.turn_events.append("敌军「%s」从 %s 进占 %s（%s）。" % [str(ef.name), WorldMap.node_name(from_node), WorldMap.node_name(to_node), str(act.reason)])
		else:
			# 敌军撞上我方驻防军团 -> 触发守桥/解围防御战！
			var target_legion: Dictionary = defenders[0]
			var sup := Rules.compute_supply(next)
			var cur_supply := str(sup.status.get(to_node, "cut"))
			var fallback := evacuation_destination(str(target_legion.id), next)
			new_engagements.append(_make_engagement(next, "defend_bridge", to_node, str(target_legion.id), [str(ef.id)], cur_supply, fallback, sabotage))
			next.turn_events.append("敌军「%s」突袭 %s（%s），%s 迎战守桥！" % [str(ef.name), WorldMap.node_name(to_node), str(act.reason), str(target_legion.name)])

	# 敌军有限后方补员（不凭空刷兵：仅当敌方控制司令部且储备足够时，给司令部/要塞受损驻军小幅补血）
	if str(next.nodes.get("east_hq", {}).get("owner", "")) == "enemy" and int(next.get("enemy_reserve_funds", 0)) >= 120:
		for ef: Dictionary in next.enemy_forces:
			if str(ef.node) in ["east_hq", "east_bastion"] and not ef.units.is_empty():
				for u: Dictionary in ef.units:
					if float(u.hp) < 0.85:
						u.hp = minf(1.0, float(u.hp) + 0.18)
						next.enemy_reserve_funds = maxi(0, int(next.enemy_reserve_funds) - 60)
						break

	if not new_engagements.is_empty():
		next.engagements = new_engagements
		next.phase = "engagements"
		return commit(next)

	return _finish_turn(next)

## 回合收尾：校验胜负条件、结算下回合资源与情报战报
func _finish_turn(next: Dictionary) -> bool:
	var sup := Rules.compute_supply(next)

	# 1) 失败判定：霜港失守或两支军团全灭
	var any_player_unit := false
	for legion: Dictionary in next.player_legions:
		if not legion.units.is_empty():
			any_player_unit = true
	if str(next.nodes.west_hq.owner) != "ally":
		next.phase = "defeat"
		_refresh_briefing_reports(next, ["战区失利：霜港总指挥部沦陷，北陆防线全面崩溃。"])
		return commit(next)
	if not any_player_unit:
		next.phase = "defeat"
		_refresh_briefing_reports(next, ["战区失利：我方全部参战军团已丧失战斗力。"])
		return commit(next)

	# 2) 胜利判定：占领铁幕战区司令部且补给连通并守住 1 回合
	if str(next.nodes.east_hq.owner) == "ally" and str(sup.status.get("east_hq", "cut")) != "cut":
		next.east_hq_hold_turns = int(next.get("east_hq_hold_turns", 0)) + 1
		if int(next.east_hq_hold_turns) >= 1:
			next.phase = "victory"
			_refresh_briefing_reports(next, ["战区胜利！我军夺下「铁幕战区司令部」并在补给连通状态下成功守住防线，卡斯蒂尔走廊战役告捷！"])
			return commit(next)
	else:
		next.east_hq_hold_turns = 0

	# 3) 回合上限判定
	if int(next.turn) >= int(next.max_turns):
		next.phase = "defeat"
		_refresh_briefing_reports(next, ["战区失利：已达 %d 回合上限，未能按期完成战区目标。" % int(next.max_turns)])
		return commit(next)

	# 4) 进入下一回合，发放连通节点的资金与补给产出
	next.turn = int(next.turn) + 1
	next.engagements = []
	next.enemy_phase_done = false
	var inc := Rules.compute_income(next, sup)
	next.funds = int(next.funds) + int(inc.funds)
	next.supply = int(next.supply) + int(inc.supply)
	# 更新确认视野内的敌军最后出现位置
	var intel := Rules.compute_intel(next)
	for ef: Dictionary in next.enemy_forces:
		if ef.units.is_empty():
			continue
		if intel.confirmed_nodes.has(str(ef.node)):
			ef.last_seen_node = str(ef.node)
			ef.last_seen_turn = int(next.turn)

	var highlights: Array = next.turn_events.duplicate()
	highlights.append("第 %d 回合后勤入账：资金 +%d、补给 +%d（仅计算补给连通的己方节点）。" % [int(next.turn), int(inc.funds), int(inc.supply)])
	next.phase = "briefing"
	_refresh_briefing_reports(next, highlights)
	return commit(next)

func _refresh_briefing_reports(next: Dictionary, highlights: Array) -> void:
	var sup := Rules.compute_supply(next)
	var intel := Rules.compute_intel(next)
	var rows: Array = []
	for line: String in highlights:
		rows.append({"kind": "event", "text": line})
	for lid: String in sup.cut_legions:
		var leg := get_legion(lid, next)
		var nid := str(leg.node)
		var reason := str(sup.reasons.get(nid, "补给线中断"))
		rows.append({
			"kind": "supply_cut",
			"text": "【断供警报】%s（位于 %s）补给已切断：%s。部队不会直接掉血，但无法整补和前线招募，建议立即解围、抢修桥梁或战术撤离！" % [str(leg.name), WorldMap.node_name(nid), reason]
		})
	for threat: Dictionary in intel.threats:
		rows.append({
			"kind": "threat",
			"text": "【%s · 受袭预警】%s" % ["确认情报" if bool(threat.confirmed) else "估计情报", str(threat.reason)]
		})
	for ef: Dictionary in intel.enemies:
		var tag := "确认情报" if bool(ef.confirmed) else "估计情报"
		var detail := "%d 编队 · 平均耐久 %d%%" % [int(ef.unit_count), int(round(float(ef.avg_hp) * 100.0))] if bool(ef.confirmed) else "规模估计 %s · 上次目击第 %d 回合" % [str(ef.estimated_range), int(ef.last_seen_turn)]
		rows.append({
			"kind": "intel",
			"text": "【%s】%s（%s）位于 %s · %s" % [tag, str(ef.name), str(ef.role), WorldMap.node_name(str(ef.node)), detail]
		})
	next.reports = rows

func _enemies_at(s: Dictionary, node_id: String) -> Array:
	var result: Array = []
	for ef: Dictionary in s.get("enemy_forces", []):
		if not ef.units.is_empty() and str(ef.node) == node_id:
			result.append(ef)
	return result

func _enemy_ids_at(s: Dictionary, node_id: String) -> Array:
	var result: Array = []
	for ef: Dictionary in _enemies_at(s, node_id):
		result.append(str(ef.id))
	return result

func _adjacent_or_local_enemies(s: Dictionary, node_id: String) -> Array:
	var result := _enemy_ids_at(s, node_id)
	for nb: String in WorldMap.neighbors(node_id):
		for eid: String in _enemy_ids_at(s, nb):
			if eid not in result:
				result.append(eid)
	return result

func _legions_at(s: Dictionary, node_id: String) -> Array:
	var result: Array = []
	for leg: Dictionary in s.get("player_legions", []):
		if not leg.units.is_empty() and str(leg.node) == node_id:
			result.append(leg)
	return result

func _find_enemy(s: Dictionary, eid: String) -> Dictionary:
	for ef: Dictionary in s.get("enemy_forces", []):
		if str(ef.id) == eid:
			return ef
	return {}

func _enemy_retreat_node(s: Dictionary, from_node: String) -> String:
	for nb: String in WorldMap.neighbors(from_node):
		if str(s.nodes.get(nb, {}).get("owner", "")) == "enemy" and not bool(s.nodes.get(nb, {}).get("bridge_broken", false)):
			return nb
	return "east_hq"
