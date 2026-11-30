extends RefCounted
## 《铁潮：战区指挥》核心战略规则：补给网络、情报分级、自动结算与敌方 AI。

const WorldMap = preload("res://scripts/warzone/world_map.gd")

const MEMBER_TAG := "warzone_member"
const ENEMY_TAG := "warzone_enemy_member"
const UID_TAG := "warzone_uid"

static func context() -> Dictionary:
	return BattleRequest.combat_context.get("warzone", {})

static func active() -> bool:
	return not context().is_empty()

static func production_block_reason(side: String) -> String:
	if not active() or side != "ally":
		return ""
	if str(context().get("supply_status", "road")) == "cut":
		return "补给线已切断：无法在前线生产单位，请先突围或撤离"
	if str(context().get("kind", "")) == "evacuate":
		return "撤离行动中无法调用前线生产"
	return ""

static func unit_list_power(units: Array) -> float:
	var total := 0.0
	for row: Dictionary in units:
		total += WorldMap.unit_power(row)
	return total

static func average_hp(units: Array) -> float:
	if units.is_empty():
		return 0.0
	var sum := 0.0
	for row: Dictionary in units:
		sum += clampf(float(row.get("hp", 1.0)), 0.0, 1.0)
	return sum / float(units.size())

static func damaged_units(units: Array) -> int:
	var count := 0
	for row: Dictionary in units:
		if float(row.get("hp", 1.0)) < 0.98:
			count += 1
	return count

static func repair_quote(units: Array, supply_status: String) -> Dictionary:
	var missing := 0.0
	for row: Dictionary in units:
		missing += maxf(0.0, 1.0 - float(row.get("hp", 1.0)))
	if missing <= 0.01:
		return {"funds": 0, "supply": 0, "heal_ratio": 0.0}
	var is_rail := supply_status == "rail"
	var heal_ratio := 1.0 if is_rail else 0.60
	var funds_cost := maxi(40, ceili(missing * (70.0 if is_rail else 95.0)))
	var supply_cost := maxi(6, ceili(missing * (8.0 if is_rail else 12.0)))
	return {"funds": funds_cost, "supply": supply_cost, "heal_ratio": heal_ratio}

## 计算战区补给网络：从霜港总指挥部(west_hq)出发 BFS。
## 返回 {"status": {node_id: "rail"|"road"|"cut"}, "reasons": {node_id: String}, "cut_legions": Array[String]}
static func compute_supply(state: Dictionary) -> Dictionary:
	var nodes_state: Dictionary = state.get("nodes", {})
	var status: Dictionary = {}
	for row: Dictionary in WorldMap.NODES:
		status[str(row.id)] = "cut"

	if nodes_state.get("west_hq", {}).get("owner", "") == "ally":
		# 1) 铁路干线连通 BFS
		var rail_q: Array[String] = ["west_hq"]
		var rail_seen: Dictionary = {"west_hq": true}
		status["west_hq"] = "rail"
		while not rail_q.is_empty():
			var cur: String = rail_q.pop_front()
			for nb: String in WorldMap.neighbors(cur):
				if rail_seen.has(nb):
					continue
				var edge := WorldMap.edge_between(cur, nb)
				if not bool(edge.get("rail", false)):
					continue
				var ns: Dictionary = nodes_state.get(nb, {})
				if str(ns.get("owner", "")) != "ally" or bool(ns.get("bridge_broken", false)):
					continue
				rail_seen[nb] = true
				status[nb] = "rail"
				rail_q.append(nb)

		# 2) 全公路/铁路连通 BFS
		var road_q: Array[String] = ["west_hq"]
		var road_seen: Dictionary = {"west_hq": true}
		while not road_q.is_empty():
			var cur: String = road_q.pop_front()
			for nb: String in WorldMap.neighbors(cur):
				if road_seen.has(nb):
					continue
				var ns: Dictionary = nodes_state.get(nb, {})
				if str(ns.get("owner", "")) != "ally" or bool(ns.get("bridge_broken", false)):
					continue
				road_seen[nb] = true
				if status[nb] != "rail":
					status[nb] = "road"
				road_q.append(nb)

	var reasons: Dictionary = {}
	for row: Dictionary in WorldMap.NODES:
		var nid: String = str(row.id)
		var ns: Dictionary = nodes_state.get(nid, {})
		if str(ns.get("owner", "")) == "ally" and status[nid] == "cut":
			reasons[nid] = _diagnose_cut_reason(nid, nodes_state)

	var cut_legions: Array[String] = []
	for legion: Dictionary in state.get("player_legions", []):
		if legion.get("units", []).is_empty():
			continue
		var nid := str(legion.get("node", ""))
		if status.get(nid, "cut") == "cut":
			cut_legions.append(str(legion.id))
			if not reasons.has(nid):
				reasons[nid] = _diagnose_cut_reason(nid, nodes_state)

	return {"status": status, "reasons": reasons, "cut_legions": cut_legions}

static func _diagnose_cut_reason(node_id: String, nodes_state: Dictionary) -> String:
	if bool(nodes_state.get("iron_bridge", {}).get("bridge_broken", false)):
		return "铁河大桥已被炸毁，北线补给动脉中断"
	if str(nodes_state.get("iron_bridge", {}).get("owner", "")) != "ally" and node_id in ["rail_hub", "north_airfield", "east_bastion", "east_hq"]:
		return "铁河大桥落入敌手，北线补给通道被切断"
	if str(nodes_state.get("north_depot", {}).get("owner", "")) != "ally":
		return "白桦物资站失守，后方中转线中断"
	if bool(nodes_state.get("south_ford", {}).get("bridge_broken", false)):
		return "黑水渡口断桥，南线补给通道受阻"
	return "与霜港总指挥部之间缺少己方完整通路"

## 计算战区每回合资金与补给产出（仅计算处于补给连通的己方节点）
static func compute_income(state: Dictionary, supply_info: Dictionary = {}) -> Dictionary:
	var sup := supply_info if not supply_info.is_empty() else compute_supply(state)
	var nodes_state: Dictionary = state.get("nodes", {})
	var funds := 0
	var supply := 0
	for row: Dictionary in WorldMap.NODES:
		var nid := str(row.id)
		if str(nodes_state.get(nid, {}).get("owner", "")) != "ally":
			continue
		if str(sup.status.get(nid, "cut")) == "cut":
			continue
		funds += int(row.get("funds", 0))
		supply += int(row.get("supply", 0))
	return {"funds": funds, "supply": supply}

## 计算战争情报：区分「确认情报」与「估计情报」，并识别可能受袭的己方节点。
static func compute_intel(state: Dictionary) -> Dictionary:
	var nodes_state: Dictionary = state.get("nodes", {})
	var turn := int(state.get("turn", 1))
	var confirmed_nodes: Dictionary = {}

	# 1) 所有己方节点及其直接相邻节点为确认视野
	for row: Dictionary in WorldMap.NODES:
		var nid := str(row.id)
		if str(nodes_state.get(nid, {}).get("owner", "")) == "ally":
			confirmed_nodes[nid] = true
			for nb: String in WorldMap.neighbors(nid):
				confirmed_nodes[nb] = true

	# 2) 本回合或上回合侦察过的节点周围 2 跳均确认
	for row: Dictionary in WorldMap.NODES:
		var nid := str(row.id)
		var recon_turn := int(nodes_state.get(nid, {}).get("recon_turn", -10))
		if turn - recon_turn <= 1:
			confirmed_nodes[nid] = true
			for nb: String in WorldMap.neighbors(nid):
				confirmed_nodes[nb] = true
				for nb2: String in WorldMap.neighbors(nb):
					confirmed_nodes[nb2] = true

	# 3) 若占领鹰巢机场，获得整个北岸与东岸前沿确认视野
	if str(nodes_state.get("north_airfield", {}).get("owner", "")) == "ally":
		for nid: String in ["north_airfield", "rail_hub", "iron_bridge", "east_bastion", "east_hq"]:
			confirmed_nodes[nid] = true

	var enemy_intel: Array = []
	var threatened_nodes: Dictionary = {}
	for force: Dictionary in state.get("enemy_forces", []):
		if force.get("units", []).is_empty():
			continue
		var nid := str(force.get("node", ""))
		var confirmed := confirmed_nodes.has(nid)
		var unit_count: int = force.units.size()
		var avg_hp := average_hp(force.units)
		var intent := str(force.get("intent_node", nid))
		var entry := {
			"id": str(force.id),
			"name": str(force.name),
			"role": str(force.role),
			"confirmed": confirmed,
			"node": nid if confirmed else str(force.get("last_seen_node", nid)),
			"last_seen_turn": turn if confirmed else int(force.get("last_seen_turn", 1)),
			"unit_count": unit_count,
			"estimated_range": "%d~%d 编队" % [maxi(1, unit_count - 1), unit_count + 2],
			"avg_hp": avg_hp,
			"intent_node": intent if confirmed else ""
		}
		enemy_intel.append(entry)
		# 识别可能受袭的己方节点
		for nb: String in WorldMap.neighbors(nid):
			if str(nodes_state.get(nb, {}).get("owner", "")) == "ally":
				var reason := "敌军「%s」集结在相邻的 %s" % [str(force.name), WorldMap.node_name(nid)]
				if intent == nb:
					reason = "高危预警：「%s」准备突袭 %s%s" % [
						str(force.name),
						WorldMap.node_name(nb),
						"（意图炸桥切补给！）" if nb == "iron_bridge" else ""
					]
				threatened_nodes[nb] = {
					"node": nb,
					"confirmed": confirmed,
					"high": intent == nb,
					"reason": reason
				}

	return {
		"confirmed_nodes": confirmed_nodes,
		"enemies": enemy_intel,
		"threats": threatened_nodes.values()
	}

## 检查军团能否从当前节点推进到目标节点
static func can_advance_to(state: Dictionary, legion: Dictionary, target_node: String) -> Dictionary:
	var from_node := str(legion.get("node", ""))
	if legion.get("units", []).is_empty():
		return {"ok": false, "reason": "军团已失去全部编制"}
	if from_node == target_node:
		return {"ok": false, "reason": "已位于该节点"}
	if not WorldMap.is_adjacent(from_node, target_node):
		return {"ok": false, "reason": "目标与当前节点不直接相邻"}
	var nodes_state: Dictionary = state.get("nodes", {})
	var target_state: Dictionary = nodes_state.get(target_node, {})
	if bool(target_state.get("bridge_broken", false)):
		return {"ok": false, "reason": "%s 桥梁已断，需先从相邻己方节点抢修" % WorldMap.node_name(target_node)}
	var from_state: Dictionary = nodes_state.get(from_node, {})
	if bool(from_state.get("bridge_broken", false)):
		return {"ok": false, "reason": "当前所在桥梁已毁，无法直接通行"}
	return {"ok": true, "reason": ""}

## 事前预估自动结算结果（用于玩家决策是否亲自进入 RTS 战斗或撤退）
static func preview_auto_resolve(state: Dictionary, engagement: Dictionary) -> Dictionary:
	var legion := _find_by_id(state.get("player_legions", []), str(engagement.get("legion_id", "")))
	var enemies := _find_enemies(state, engagement.get("enemy_ids", []))
	var p_units: Array = legion.get("units", [])
	var e_units: Array = []
	for ef: Dictionary in enemies:
		e_units.append_array(ef.get("units", []))

	var p_power := maxf(1.0, unit_list_power(p_units))
	var e_power := maxf(1.0, unit_list_power(e_units))

	var kind := str(engagement.get("kind", "assault"))
	var nid := str(engagement.get("node", ""))
	var node_def := WorldMap.node(nid)
	var ns: Dictionary = state.get("nodes", {}).get(nid, {})
	var cut := str(engagement.get("supply_status", "road")) == "cut"

	if kind == "defend_bridge":
		if bool(ns.get("fortified", false)):
			p_power *= 1.25
		p_power *= 1.12
	elif kind == "assault":
		if str(node_def.get("kind", "")) == "fortress":
			e_power *= 1.22
		elif str(node_def.get("kind", "")) == "hq":
			e_power *= 1.18
	if cut:
		p_power *= 0.85
	if str(state.get("nodes", {}).get("north_airfield", {}).get("owner", "")) == "ally":
		p_power *= 1.10

	var ratio := p_power / maxf(1.0, p_power + e_power)
	var win_chance := clampi(int(round(ratio * 100.0)), 12, 95)

	if kind == "evacuate":
		var loss_min := mini(p_units.size(), 1 if e_units.size() >= 3 else 0)
		var loss_max := mini(p_units.size(), maxi(1, int(ceil(float(p_units.size()) * 0.28))))
		return {
			"win_chance": 88,
			"expected_win": true,
			"player_loss_text": "%d~%d 编队殿后折损（带走大部分幸存老兵）" % [loss_min, loss_max],
			"enemy_loss_text": "轻微迟滞（1~2 编队受损）",
			"retreat_risk": "低 · 主动撤离不会导致战役失败，部队将退回安全节点",
			"note": "适合补给被切且主力重伤时保全老兵力量"
		}

	var p_loss_min := clampi(int(floor((1.0 - ratio) * float(p_units.size()) * 0.45)), 0, p_units.size())
	var p_loss_max := clampi(int(ceil((1.0 - ratio) * float(p_units.size()) * 0.90)), p_loss_min, p_units.size())
	var e_loss_min := clampi(int(floor(ratio * float(e_units.size()) * 0.55)), 0, e_units.size())
	var e_loss_max := clampi(int(ceil(ratio * float(e_units.size()) * 1.05)), e_loss_min, e_units.size())

	var risk := "低"
	if win_chance < 45:
		risk = "高（可能被迫败退并承受重损）"
	elif win_chance < 65:
		risk = "中（即使获胜主力也将严重带伤）"
	if cut:
		risk += " · 当前断供，战后无法前线整补"

	return {
		"win_chance": win_chance,
		"expected_win": ratio >= 0.48,
		"player_loss_text": "预计阵亡 %d~%d 编队，余部带伤" % [p_loss_min, p_loss_max],
		"enemy_loss_text": "预计击毁 %d~%d 编队" % [e_loss_min, e_loss_max],
		"retreat_risk": risk,
		"note": "亲自指挥（RTS）可通过微操大幅降低战损"
	}

## 执行自动结算，直接按真实比例更新我方与敌方单位血量/阵亡/老兵经验
static func execute_auto_resolve(state: Dictionary, engagement: Dictionary) -> Dictionary:
	var preview := preview_auto_resolve(state, engagement)
	var kind := str(engagement.get("kind", "assault"))
	var legion := _find_by_id(state.get("player_legions", []), str(engagement.get("legion_id", "")))
	var enemies := _find_enemies(state, engagement.get("enemy_ids", []))

	var rng := RandomNumberGenerator.new()
	rng.seed = hash(str(state.get("seed", 1)) + ":" + str(state.get("turn", 1)) + ":" + str(engagement.get("id", "")))

	var p_before: int = legion.units.size()
	var e_before := 0
	for ef: Dictionary in enemies:
		e_before += ef.units.size()

	var outcome := "victory"
	if kind == "evacuate":
		outcome = "evacuated"
		# 撤离自动结算：少量殿后损失，其余单位带轻伤撤出
		var sac := mini(maxi(0, legion.units.size() - 1), 1 if e_before >= 3 else 0)
		var surviving: Array = []
		var sorted: Array = legion.units.duplicate(true)
		sorted.sort_custom(func(a, b): return WorldMap.unit_power(a) > WorldMap.unit_power(b))
		for i in sorted.size():
			var row: Dictionary = sorted[i]
			if i >= sorted.size() - sac:
				continue
			row.hp = clampf(float(row.hp) - rng.randf_range(0.08, 0.18), 0.15, 1.0)
			surviving.append(row)
		legion.units = surviving
		# 敌方受轻微迟滞损伤
		for ef: Dictionary in enemies:
			for row: Dictionary in ef.units:
				row.hp = clampf(float(row.hp) - rng.randf_range(0.06, 0.14), 0.25, 1.0)
	else:
		var win_chance := float(preview.win_chance) / 100.0
		var win: bool = win_chance >= 0.50 or rng.randf() < win_chance
		outcome = "victory" if win else "defeat"
		var p_damage_scale := (1.0 - win_chance) * (0.72 if win else 1.15)
		var e_damage_scale := win_chance * (1.28 if win else 0.72)

		legion.units = _apply_unit_attrition(legion.units, p_damage_scale, win, rng)
		for ef: Dictionary in enemies:
			ef.units = _apply_unit_attrition(ef.units, e_damage_scale, not win, rng)

	var p_after: int = legion.units.size()
	var e_after := 0
	for ef: Dictionary in enemies:
		e_after += ef.units.size()

	return {
		"outcome": outcome,
		"player_before": p_before,
		"player_after": p_after,
		"player_lost": p_before - p_after,
		"enemy_before": e_before,
		"enemy_after": e_after,
		"enemy_lost": e_before - e_after
	}

static func _apply_unit_attrition(units: Array, damage_scale: float, winner: bool, rng: RandomNumberGenerator) -> Array:
	var result: Array = []
	for raw: Dictionary in units:
		var row: Dictionary = raw.duplicate(true)
		var dmg := clampf(damage_scale * rng.randf_range(0.55, 1.20), 0.08, 1.25)
		var next_hp := float(row.get("hp", 1.0)) - dmg
		if next_hp <= 0.06:
			continue
		row.hp = clampf(next_hp, 0.12, 1.0)
		var gained_xp := (0.65 if winner else 0.25) + rng.randf_range(0.0, 0.45)
		row.xp = float(row.get("xp", 0.0)) + gained_xp
		if float(row.xp) >= 2.2 and int(row.rank) < 2:
			row.rank = 2
		elif float(row.xp) >= 1.0 and int(row.rank) < 1:
			row.rank = 1
		result.append(row)
	# 获胜方至少保底 1 个残血单位避免出现“胜利却全灭”的反直觉情况
	if winner and result.is_empty() and not units.is_empty():
		var lone: Dictionary = units[0].duplicate(true)
		lone.hp = 0.22
		result.append(lone)
	return result

## 敌方 AI 决策（透明、可读、不凭空刷兵）：
## 1) 切补给：玩家夺下红松铁路枢纽且铁河大桥防守空虚时，鹰巢破袭突击群果断突袭铁河大桥并炸毁桥梁！
## 2) 守枢纽：枢纽受威胁时靠拢支援。
## 3) 调预备队：前线失守时从黑铁要塞向前线调动预备装甲师。
static func plan_enemy_turn(state: Dictionary) -> Array:
	var nodes_state: Dictionary = state.get("nodes", {})
	var actions: Array = []

	var hub_is_ally := str(nodes_state.get("rail_hub", {}).get("owner", "")) == "ally"
	var bridge_state: Dictionary = nodes_state.get("iron_bridge", {})
	var bridge_broken := bool(bridge_state.get("bridge_broken", false))
	var bridge_ally := str(bridge_state.get("owner", "")) == "ally"
	var bridge_defenders := _player_legions_at(state, "iron_bridge")
	var bastion_ally := str(nodes_state.get("east_bastion", {}).get("owner", "")) == "ally"
	var east_hq_ally := str(nodes_state.get("east_hq", {}).get("owner", "")) == "ally"

	for force: Dictionary in state.get("enemy_forces", []):
		if force.get("units", []).is_empty():
			continue
		var cur := str(force.get("node", ""))
		var role := str(force.get("role", ""))
		var target := cur
		var sabotage_bridge := false
		var reason := "就地警戒"

		# 最高优先级：司令部反扑
		if east_hq_ally and WorldMap.is_adjacent(cur, "east_hq"):
			target = "east_hq"
			reason = "反攻铁幕战区司令部"
		# 行为 1：切补给（核心闭环驱动！战败撤退或刚爆破后需 2 回合重整冷却）
		elif role == "切补给" and int(state.get("turn", 1)) >= int(force.get("sabotage_cooldown_until", 1)) and hub_is_ally and bridge_ally and not bridge_broken and WorldMap.is_adjacent(cur, "iron_bridge"):
			target = "iron_bridge"
			sabotage_bridge = true
			reason = "绕后突袭铁河大桥，企图炸桥切断北线补给"
		elif role == "切补给" and int(state.get("turn", 1)) >= int(force.get("sabotage_cooldown_until", 1)) and cur == "iron_bridge" and not bridge_broken:
			target = "iron_bridge"
			sabotage_bridge = true
			reason = "在铁河大桥布设爆破，阻断北线补给"
		# 行为 2：守枢纽 / 围困孤军
		elif role == "守枢纽" and cur != "rail_hub" and not hub_is_ally and WorldMap.is_adjacent(cur, "rail_hub"):
			target = "rail_hub"
			reason = "增援红松铁路枢纽"
		elif role == "守隘口" and hub_is_ally and bridge_broken and cur == "stone_pass" and _player_legions_at(state, "south_mine").is_empty():
			target = "stone_pass"
			reason = "封锁石门隘口，阻止南线绕行接通补给"
		# 行为 3：调预备队
		elif role == "调预备队":
			if east_hq_ally and WorldMap.is_adjacent(cur, "east_hq"):
				target = "east_hq"
				reason = "预备师紧急回援司令部"
			elif bastion_ally and WorldMap.is_adjacent(cur, "east_bastion"):
				target = "east_bastion"
				reason = "预备师反击黑铁要塞"
			elif hub_is_ally and cur == "east_bastion" and str(nodes_state.get("north_airfield", {}).get("owner", "")) == "ally":
				target = "north_airfield"
				reason = "预备师北上夺回鹰巢机场"
			elif hub_is_ally and cur == "east_bastion" and bridge_broken and not _player_legions_at(state, "rail_hub").is_empty():
				# 保持威慑并封锁东进，避免瞬间合围把玩家一回合秒杀
				target = "east_bastion"
				reason = "在黑铁要塞严阵以待，封锁断供前锋东进"
		# 若有相邻的空虚己方桥头/兵站且自己兵力充沛，偶尔施压
		elif role == "守矿区" and cur == "south_mine" and str(nodes_state.get("south_ford", {}).get("owner", "")) == "ally" and _player_legions_at(state, "south_ford").is_empty() and int(state.get("turn", 1)) >= 4:
			target = "south_ford"
			reason = "南线部队试探性压迫黑水渡口"

		# 检查目标是否可通行（不跨越断桥）
		if target != cur and bool(nodes_state.get(target, {}).get("bridge_broken", false)):
			target = cur
			reason = "前方断桥受阻，转入就地戒备"

		force.intent_node = target
		actions.append({
			"enemy_id": str(force.id),
			"from": cur,
			"to": target,
			"sabotage_bridge": sabotage_bridge,
			"bridge_unoccupied": target == "iron_bridge" and bridge_defenders.is_empty(),
			"reason": reason
		})

	return actions

static func _player_legions_at(state: Dictionary, node_id: String) -> Array:
	var result: Array = []
	for legion: Dictionary in state.get("player_legions", []):
		if not legion.get("units", []).is_empty() and str(legion.get("node", "")) == node_id:
			result.append(legion)
	return result

static func _find_by_id(list: Array, id: String) -> Dictionary:
	for row: Dictionary in list:
		if str(row.get("id", "")) == id:
			return row
	return {}

static func _find_enemies(state: Dictionary, enemy_ids: Array) -> Array:
	var result: Array = []
	for ef: Dictionary in state.get("enemy_forces", []):
		if str(ef.get("id", "")) in enemy_ids and not ef.get("units", []).is_empty():
			result.append(ef)
	return result
