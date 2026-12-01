extends Node
## 《铁潮：战区指挥》V2 单机 SLG 核心管理器（独立 Autoload：Warzone）。
## 方案 A：实时行动点（AP） + 机动基地车（MCV）4 槽展开/打包 + 单货币战前拨款 + RTS 基地投影与空槽带兵回写。

const WorldMap = preload("res://scripts/warzone/world_map.gd")
const Rules = preload("res://scripts/warzone/rules.gd")
const Armory = preload("res://scripts/warzone/armory.gd")
const RealtimeSim = preload("res://scripts/warzone/realtime_sim.gd")

const SAVE_FILE := "user://warzone_slg.itwz"
const SAVE_VERSION := 6

signal state_changed
signal realtime_ticked(report: Dictionary)

var state: Dictionary = {}
var error: String = ""
var last_auto_resolve_result: Dictionary = {}
var last_editor_node: String = ""
var last_recruited_legion_id: String = ""
var disable_realtime_autosave: bool = false
var _rt_autosave_accum: float = 0.0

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
	RealtimeSim.ensure_fields(loaded)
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
		error = "战区存档格式版本不兼容，需重新开局"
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
	for key in ["id", "seed", "turn", "max_turns", "phase", "country", "enemy_country", "funds", "supply", "nodes", "player_legions", "player_mcvs", "enemy_forces", "engagements", "reports"]:
		if not value.has(key):
			return false
	if int(value.turn) < 1 or int(value.turn) > int(value.max_turns) + 1:
		return false
	return value.nodes is Dictionary and value.player_legions is Array and value.player_mcvs is Array and value.enemy_forces is Array

func commit(next: Dictionary) -> bool:
	if not _valid_state(next):
		error = "战区状态校验未通过，未写入存档"
		return false
	_update_exploration_fog(next)
	var sup := Rules.compute_supply(next)
	next.supply = int(sup.get("capacity_max", 12))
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
	var mods := Rules.tech_mods()
	var ae := Rules.armory_effects()
	var hq_facs: Array = ["refinery", "war_factory", "barracks"]
	if bool(ae.get("hq_start_radar", false)):
		hq_facs.append("radar")
	var nodes_state: Dictionary = {}
	for row: Dictionary in WorldMap.all_nodes():
		var nid := str(row.id)
		var is_west_hq := nid == "west_hq"
		nodes_state[nid] = {
			"owner": str(row.initial_owner),
			"bridge_broken": false,
			"fortified": str(row.kind) in ["fortress", "hq"],
			"recon_turn": -10,
			"explored": str(row.initial_owner) == "ally",
			"base_kind": "hq" if is_west_hq else "",
			"mcv_id": "",
			"facilities": hq_facs.duplicate() if is_west_hq else [],
			"harvesters": 0,
			"mine_refineries": 0,
			"defense_slots": {},
			"defense_placements": [],
			"wild_looted": false,
			"emp_until_turn": 0,
			"camp_razed": false
		}
	var init_legions := WorldMap.initial_player_legions(chosen)
	var leg_ap := Rules.legion_max_ap(false)
	for leg: Dictionary in init_legions:
		leg.ap = leg_ap
		leg.max_ap = leg_ap
		if not leg.has("buffs"):
			leg["buffs"] = {}
	# 钢铁洪流学说：开局主力额外配发 6 编队（快速迈向 50~60 单位史诗会战！）
	var extra_start := int(ae.get("start_extra_units", 0))
	if extra_start > 0 and init_legions.size() >= 2:
		var is_sov := chosen == WorldMap.FACTION_SOVIET
		var tk := "HTNK" if is_sov else "MTNK"
		var inf := "E2" if is_sov else "E1"
		var hinf := "FLAKT" if is_sov else "GGI"
		var extra_pool := [tk, tk, hinf, inf, inf, inf]
		for ei in extra_start:
			var target_l: Dictionary = init_legions[ei % 2]
			var uid_pick: String = extra_pool[ei % extra_pool.size()]
			target_l.units.append({"uid": "doc_u_%d" % (ei + 1), "id": uid_pick, "hp": 1.0, "rank": 0, "xp": 0.0})

	var init_mcvs := WorldMap.initial_player_mcvs()
	if int(ae.get("extra_start_mcv", 0)) > 0:
		init_mcvs.append({
			"id": "mcv_2",
			"name": "MCV-02 闪电基地车",
			"short": "MCV-2",
			"node": "west_hq",
			"deployed": false,
			"ap": WorldMap.MCV_AP_MAX,
			"max_ap": WorldMap.MCV_AP_MAX,
			"alive": true
		})

	var init_energy := 3 + int(ae.get("start_energy_bonus", 0))
	var next: Dictionary = {
		"id": cid,
		"seed": seed_value if seed_value != 0 else hash(cid),
		"turn": 1,
		"max_turns": WorldMap.MAX_TURNS,
		"phase": "active",
		"country": chosen,
		"enemy_country": enemy,
		"doctrine": str(ae.get("doctrine", "swarm")),
		"funds": 2100 + int(mods.get("start_funds_bonus", 0)) + int(ae.get("start_funds_bonus", 0)),
		"supply": 44,
		"command_energy": init_energy,
		"command_energy_max": 4,
		"power_cooldowns": {},
		"enemy_reserve_funds": 800,
		"east_hq_hold_turns": 0,
		"enemy_phase_pending": false,
		"futuretech_raids_spawned": 0,
		"unlocked_specials": [],
		"next_uid": 200,
		"nodes": nodes_state,
		"player_legions": init_legions,
		"player_mcvs": init_mcvs,
		"enemy_forces": WorldMap.initial_enemy_forces(enemy),
		"engagements": [],
		"pending_battle_id": "",
		"reports": [],
		"turn_events": [],
		"last_battle_summary": {}
	}
	next.command_energy_max = Rules.strategic_energy_max(next)
	next.command_energy = mini(init_energy, int(next.command_energy_max))
	var init_bps := int(mods.get("initial_blueprints", 0))
	for _bi in init_bps:
		_unlock_next_special_blueprint(next, false)
	RealtimeSim.ensure_fields(next)
	_update_exploration_fog(next)
	var doc_name := str(Armory.doctrine_def(str(next.doctrine)).get("name", "钢铁洪流学说"))
	_refresh_reports(next, [
		"实时活沙盘（%s）：时间实时流逝，空格随时暂停！右侧快建栏直接现场拍建筑/防塔/造兵，拖动或右键派部队驶入黑幕探索！" % doc_name,
		"战争黑幕警戒：未侦察前所有敌军与敌方据点均隐没于纯黑幕之下，请派军团沿公路推开黑幕或建造雷达扫描敌情！",
		"随时无缝指挥：小规模接触战直接在大地图实时炮火解决，攻克关键据点弹出「3 选 1 战地空投」，遭遇大基地可随时点【⚔ 接管RTS】亲自微操！"
	])
	return commit(next)

func _update_exploration_fog(s: Dictionary) -> void:
	var intel := Rules.compute_intel(s)
	var confirmed: Dictionary = intel.get("confirmed_nodes", {})
	var nodes_state: Dictionary = s.get("nodes", {})
	for nid in confirmed:
		if nodes_state.has(nid):
			nodes_state[nid].explored = true
	var turn := int(s.get("turn", 1))
	for ef: Dictionary in s.get("enemy_forces", []):
		if ef.get("units", []).is_empty():
			continue
		var en := str(ef.get("node", ""))
		if confirmed.has(en):
			ef.last_seen_node = en
			ef.last_seen_turn = turn

func get_legion(legion_id: String, source: Dictionary = {}) -> Dictionary:
	var s := source if not source.is_empty() else state
	for row: Dictionary in s.get("player_legions", []):
		if str(row.id) == legion_id:
			return row
	return {}

func get_mcv(mcv_id: String, source: Dictionary = {}) -> Dictionary:
	var s := source if not source.is_empty() else state
	for row: Dictionary in s.get("player_mcvs", []):
		if str(row.id) == mcv_id:
			return row
	return {}

func get_engagement(eng_id: String, source: Dictionary = {}) -> Dictionary:
	var s := source if not source.is_empty() else state
	for row: Dictionary in s.get("engagements", []):
		if str(row.id) == eng_id:
			return row
	return {}

func active_engagement(source: Dictionary = {}) -> Dictionary:
	var s := source if not source.is_empty() else state
	for row: Dictionary in s.get("engagements", []):
		if not bool(row.get("resolved", false)):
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

func mobile_mcv_at(node_id: String, source: Dictionary = {}) -> Dictionary:
	var s := source if not source.is_empty() else state
	for mcv: Dictionary in s.get("player_mcvs", []):
		if bool(mcv.get("alive", true)) and not bool(mcv.get("deployed", false)) and str(mcv.get("node", "")) == node_id:
			return mcv
	return {}

func deployed_mcv_at(node_id: String, source: Dictionary = {}) -> Dictionary:
	var s := source if not source.is_empty() else state
	for mcv: Dictionary in s.get("player_mcvs", []):
		if bool(mcv.get("alive", true)) and bool(mcv.get("deployed", false)) and str(mcv.get("node", "")) == node_id:
			return mcv
	return {}

func ready_actor_breakdown(source: Dictionary = {}) -> Dictionary:
	var s := source if not source.is_empty() else state
	var legions := 0
	var total_ap := 0
	var actors: Array = []
	for leg: Dictionary in s.get("player_legions", []):
		var ap := int(leg.get("ap", 0))
		if not leg.get("units", []).is_empty() and ap > 0:
			legions += 1
			total_ap += ap
			actors.append({
				"kind": "legion",
				"id": str(leg.id),
				"name": str(leg.get("name", "军团")),
				"node": str(leg.get("node", "")),
				"ap": ap,
				"max_ap": int(leg.get("max_ap", 2))
			})
	var mcvs := 0
	for mcv: Dictionary in s.get("player_mcvs", []):
		var ap := int(mcv.get("ap", 0))
		if bool(mcv.get("alive", true)) and not bool(mcv.get("deployed", false)) and ap > 0:
			mcvs += 1
			total_ap += ap
			actors.append({
				"kind": "mcv",
				"id": str(mcv.id),
				"name": str(mcv.get("name", "MCV 基地车")),
				"node": str(mcv.get("node", "")),
				"ap": ap,
				"max_ap": int(mcv.get("max_ap", 2))
			})
	return {"legions": legions, "mcvs": mcvs, "total": legions + mcvs, "total_ap": total_ap, "actors": actors}

func ready_actor_count(source: Dictionary = {}) -> int:
	return int(ready_actor_breakdown(source).total)

## 检查军团能否立即向目标节点移动/进攻（支持跨 2+ 格单纯安全行军；遇敌进攻与强渡断桥需相邻 1 格）
func can_move_legion(legion_id: String, target_node: String, source: Dictionary = {}) -> Dictionary:
	var s := source if not source.is_empty() else state
	if str(s.get("phase", "")) != "active":
		return {"ok": false, "reason": "当前存在待处理交战"}
	var legion := get_legion(legion_id, s)
	if legion.is_empty() or legion.units.is_empty():
		return {"ok": false, "reason": "军团无可用兵力"}
	if int(legion.get("ap", 0)) <= 0:
		return {"ok": false, "reason": "该军团本回合行动点（AP）已耗尽"}
	var from_node := str(legion.node)
	if from_node == target_node:
		return {"ok": false, "reason": "已位于该节点"}
	var target_state: Dictionary = s.nodes.get(target_node, {})
	var target_broken := bool(target_state.get("bridge_broken", false))
	var target_owner := str(target_state.get("owner", ""))
	var enemies := _enemies_at(s, target_node)

	# 1 格直接相邻：支持安全移动、探索、强渡断桥与遇敌进攻
	if WorldMap.is_adjacent(from_node, target_node):
		if target_broken:
			if target_owner == "enemy" or not enemies.is_empty():
				return {"ok": true, "reason": "强渡夺桥（击溃桥头敌军后即可抢修）", "bridge_assault": true, "is_combat": true, "hops": 1, "path": [from_node, target_node]}
			return {"ok": false, "reason": "%s 桥梁已断，请先点击「抢修断桥」" % WorldMap.node_name(target_node)}
		return {"ok": true, "reason": "", "bridge_assault": false, "is_combat": not enemies.is_empty(), "hops": 1, "path": [from_node, target_node]}

	# 2..N 格跨格单纯行军（默认 2 格，科技树/学说/超频 Buff 可扩展至 3~7 格；仅限安全通路，不可隔空发起战斗）
	var max_hops := Rules.march_range("legion", bool(legion.get("is_reinforcement", false)), legion.get("buffs", {}))
	if not enemies.is_empty():
		return {"ok": false, "reason": "进攻敌军需先抵近至相邻节点（跨 %d 格仅限单纯安全行军）" % max_hops}
	if target_broken:
		return {"ok": false, "reason": "%s 桥梁已断，无法跨格行军" % WorldMap.node_name(target_node)}
	var march_path := Rules.find_safe_march_path(s, from_node, target_node, max_hops, false)
	if not march_path.is_empty():
		var hops := march_path.size() - 1
		return {"ok": true, "reason": "安全跨 %d 格行军" % hops, "bridge_assault": false, "is_combat": false, "hops": hops, "path": march_path}
	return {"ok": false, "reason": "超出单纯安全行军范围（当前上限 %d 格，且途经节点须为己方无敌安全通路）" % max_hops}

## 检查机动 MCV 能否立即向目标节点移动（支持跨 2+ 格沿己方安全通路单纯行军）
func can_move_mcv(mcv_id: String, target_node: String, source: Dictionary = {}) -> Dictionary:
	var s := source if not source.is_empty() else state
	if str(s.get("phase", "")) != "active":
		return {"ok": false, "reason": "当前存在待处理交战"}
	var mcv := get_mcv(mcv_id, s)
	if mcv.is_empty() or not bool(mcv.get("alive", true)):
		return {"ok": false, "reason": "基地车不可用"}
	if bool(mcv.get("deployed", false)):
		return {"ok": false, "reason": "基地车已展开为前线基地，需先打包才能移动"}
	if int(mcv.get("ap", 0)) <= 0:
		return {"ok": false, "reason": "基地车本回合 AP 已耗尽"}
	var from_node := str(mcv.node)
	if from_node == target_node:
		return {"ok": false, "reason": "已位于该节点"}
	var target_state: Dictionary = s.nodes.get(target_node, {})
	if bool(target_state.get("bridge_broken", false)):
		return {"ok": false, "reason": "%s 断桥无法通行，请先抢修桥梁" % WorldMap.node_name(target_node)}
	if str(target_state.get("owner", "")) != "ally" or not _enemies_at(s, target_node).is_empty():
		return {"ok": false, "reason": "MCV 属于无武装工程载具，需先由军团肃清 %s" % WorldMap.node_name(target_node)}
	var max_hops := Rules.march_range("mcv", false)
	var march_path := Rules.find_safe_march_path(s, from_node, target_node, max_hops, true)
	if not march_path.is_empty():
		var hops := march_path.size() - 1
		return {"ok": true, "reason": "", "hops": hops, "path": march_path}
	return {"ok": false, "reason": "超出基地车安全行军范围（当前上限 %d 格，需全线为己方无敌通路）" % max_hops}

## 统一枚举军团或 MCV 本次 1 AP 可达的全部目标（含相邻 1 格进攻/探索 + 跨 2..N 格安全单纯行军）
func reachable_move_targets(actor_kind: String, actor_id: String, source: Dictionary = {}) -> Dictionary:
	var s := source if not source.is_empty() else state
	var targets: Dictionary = {}
	if str(s.get("phase", "")) != "active" or actor_id.is_empty():
		return targets
	if actor_kind == "legion":
		var leg := get_legion(actor_id, s)
		if leg.is_empty() or leg.units.is_empty() or int(leg.get("ap", 0)) <= 0:
			return targets
		var from_n := str(leg.node)
		for nb: String in WorldMap.neighbors(from_n):
			var chk := can_move_legion(actor_id, nb, s)
			if chk.ok:
				targets[nb] = chk
		var max_hops := Rules.march_range("legion", bool(leg.get("is_reinforcement", false)), leg.get("buffs", {}))
		var safe_paths := Rules.collect_safe_march_paths(s, from_n, max_hops, false)
		for dst in safe_paths:
			var d_id := str(dst)
			if targets.has(d_id):
				continue
			var p: Array = safe_paths[dst]
			targets[d_id] = {
				"ok": true,
				"reason": "安全跨 %d 格行军" % (p.size() - 1),
				"bridge_assault": false,
				"is_combat": false,
				"hops": p.size() - 1,
				"path": p
			}
	elif actor_kind == "mcv":
		var mcv := get_mcv(actor_id, s)
		if mcv.is_empty() or not bool(mcv.get("alive", true)) or bool(mcv.get("deployed", false)) or int(mcv.get("ap", 0)) <= 0:
			return targets
		var from_n := str(mcv.node)
		var max_hops := Rules.march_range("mcv", false)
		var safe_paths := Rules.collect_safe_march_paths(s, from_n, max_hops, true)
		for dst in safe_paths:
			var d_id := str(dst)
			var p: Array = safe_paths[dst]
			targets[d_id] = {
				"ok": true,
				"reason": "",
				"bridge_assault": false,
				"is_combat": false,
				"hops": p.size() - 1,
				"path": p
			}
	return targets

func can_deploy_mcv(mcv_id: String, source: Dictionary = {}) -> Dictionary:
	var s := source if not source.is_empty() else state
	if str(s.get("phase", "")) != "active":
		return {"ok": false, "reason": "当前阶段不可展开"}
	var mcv := get_mcv(mcv_id, s)
	if mcv.is_empty() or not bool(mcv.get("alive", true)):
		return {"ok": false, "reason": "基地车不可用"}
	if bool(mcv.get("deployed", false)):
		return {"ok": false, "reason": "已处于展开状态"}
	var free_ap := bool(Rules.tech_mods().get("free_mcv_deploy", false))
	if not free_ap and int(mcv.get("ap", 0)) <= 0:
		return {"ok": false, "reason": "展开基地需要 1 点 AP"}
	var nid := str(mcv.node)
	var ns: Dictionary = s.nodes.get(nid, {})
	if str(ns.get("owner", "")) != "ally" or not _enemies_at(s, nid).is_empty():
		return {"ok": false, "reason": "仅可在己方安全节点展开基地"}
	if bool(ns.get("bridge_broken", false)):
		return {"ok": false, "reason": "断桥上无法展开前线基地"}
	if str(ns.get("base_kind", "")) != "":
		return {"ok": false, "reason": "%s 已存在己方基地，请开往其他节点展开" % WorldMap.node_name(nid)}
	return {"ok": true, "reason": "", "free_ap": free_ap}

func can_pack_mcv(mcv_id: String, source: Dictionary = {}) -> Dictionary:
	var s := source if not source.is_empty() else state
	if str(s.get("phase", "")) != "active":
		return {"ok": false, "reason": "当前阶段不可打包"}
	var mcv := get_mcv(mcv_id, s)
	if mcv.is_empty() or not bool(mcv.get("alive", true)):
		return {"ok": false, "reason": "基地车不可用"}
	if not bool(mcv.get("deployed", false)):
		return {"ok": false, "reason": "基地车已在机动状态"}
	if int(mcv.get("ap", 0)) <= 0:
		return {"ok": false, "reason": "打包基地需要 1 点 AP"}
	return {"ok": true, "reason": ""}

func can_build_facility(node_id: String, fac_id: String, source: Dictionary = {}) -> Dictionary:
	var s := source if not source.is_empty() else state
	if str(s.get("phase", "")) != "active":
		return {"ok": false, "reason": "当前阶段不可建造设施"}
	var fdef := WorldMap.facility(fac_id)
	if fdef.is_empty():
		return {"ok": false, "reason": "未知设施类型"}
	var ns: Dictionary = s.get("nodes", {}).get(node_id, {})
	if str(ns.get("owner", "")) != "ally" or bool(ns.get("bridge_broken", false)):
		return {"ok": false, "reason": "仅可在己方完好节点建造基地设施"}
	if not _enemies_at(s, node_id).is_empty():
		return {"ok": false, "reason": "该节点仍有敌军活动，请先肃清敌军再建造设施"}
	var mcv_chk := Rules.mcv_build_coverage_check(s, node_id)
	if not mcv_chk.ok:
		return {"ok": false, "reason": str(mcv_chk.reason), "hops": int(mcv_chk.get("hops", 999)), "max_hops": int(mcv_chk.get("max_hops", 1))}
	var sup := Rules.compute_supply(s)
	if str(sup.status.get(node_id, "cut")) == "cut":
		return {"ok": false, "reason": "该节点补给线已切断，工程车无法送达建材"}
	var facs := Rules.node_facilities(s, node_id)
	if fac_id in facs:
		return {"ok": false, "reason": "该节点已建成「%s」" % str(fdef.name)}
	if facs.size() >= WorldMap.MAX_FACILITY_SLOTS:
		return {"ok": false, "reason": "该节点建筑已达上限（%d 座）" % WorldMap.MAX_FACILITY_SLOTS}
	var fac_disc := 1.0
	if "power_plant" in facs and float(Rules.armory_effects().get("local_fac_discount", 0.0)) > 0.0:
		fac_disc -= float(Rules.armory_effects().get("local_fac_discount", 0.0))
	var cost := int(round(float(fdef.cost) * float(Rules.tech_mods().get("facility_cost_mult", 1.0)) * fac_disc))
	if int(s.funds) < cost:
		return {"ok": false, "reason": "资金不足（需要 $%d）" % cost}
	return {"ok": true, "reason": "", "cost": cost, "hops": int(mcv_chk.get("hops", 0)), "max_hops": int(mcv_chk.get("max_hops", 1))}

## 校验任意己方连通矿区（富矿区/荒野矿脉）能否直接建造矿场以额外加矿（无需 MCV 展开！）
func can_build_mine_refinery(node_id: String, source: Dictionary = {}) -> Dictionary:
	var s := source if not source.is_empty() else state
	var built := Rules.node_mine_refineries(s, node_id)
	var per_income := WorldMap.mine_refinery_income(node_id)
	var cost := Rules.mine_refinery_cost()
	if str(s.get("phase", "")) != "active":
		return {"ok": false, "reason": "当前阶段不可建造矿场", "cost": cost, "income": per_income, "built": built, "max": WorldMap.MINE_REFINERY_MAX}
	if not WorldMap.is_mine_node(node_id):
		return {"ok": false, "reason": "仅富矿区与荒野矿脉节点可直接建造矿区矿场", "cost": cost, "income": per_income, "built": built, "max": WorldMap.MINE_REFINERY_MAX}
	var ns: Dictionary = s.get("nodes", {}).get(node_id, {})
	if str(ns.get("owner", "")) != "ally" or bool(ns.get("bridge_broken", false)):
		return {"ok": false, "reason": "仅可在己方已占领的矿区建造矿场", "cost": cost, "income": per_income, "built": built, "max": WorldMap.MINE_REFINERY_MAX}
	if not _enemies_at(s, node_id).is_empty():
		return {"ok": false, "reason": "该矿区仍有敌军活动，请先肃清敌军再建矿场", "cost": cost, "income": per_income, "built": built, "max": WorldMap.MINE_REFINERY_MAX}
	var mcv_chk := Rules.mcv_mine_coverage_check(s, node_id)
	if not mcv_chk.ok:
		return {"ok": false, "reason": str(mcv_chk.reason), "cost": cost, "income": per_income, "built": built, "max": WorldMap.MINE_REFINERY_MAX, "hops": int(mcv_chk.get("hops", 999)), "max_hops": int(mcv_chk.get("max_hops", 1))}
	var sup := Rules.compute_supply(s)
	if str(sup.status.get(node_id, "cut")) == "cut":
		return {"ok": false, "reason": "该矿区补给线已切断，无法运送矿场建材与外运矿石", "cost": cost, "income": per_income, "built": built, "max": WorldMap.MINE_REFINERY_MAX}
	if built >= WorldMap.MINE_REFINERY_MAX:
		return {"ok": false, "reason": "该矿区矿场已建满（%d/%d 座）" % [built, WorldMap.MINE_REFINERY_MAX], "cost": cost, "income": per_income, "built": built, "max": WorldMap.MINE_REFINERY_MAX}
	if int(s.funds) < cost:
		return {"ok": false, "reason": "资金不足（需要 $%d）" % cost, "cost": cost, "income": per_income, "built": built, "max": WorldMap.MINE_REFINERY_MAX}
	return {"ok": true, "reason": "", "cost": cost, "income": per_income, "built": built, "max": WorldMap.MINE_REFINERY_MAX, "hops": int(mcv_chk.get("hops", 0)), "max_hops": int(mcv_chk.get("max_hops", 1))}

func build_mine_refinery(node_id: String) -> bool:
	var chk := can_build_mine_refinery(node_id)
	if not chk.ok:
		error = str(chk.reason)
		return false
	var next := state.duplicate(true)
	var cost := int(chk.cost)
	var next_cnt := Rules.node_mine_refineries(next, node_id) + 1
	next.funds = int(next.funds) - cost
	next.nodes[node_id].mine_refineries = next_cnt
	var total_inc := Rules.node_mine_refinery_income(next, node_id)
	var msg := "在 %s 建成第 %d/%d 座「矿区矿场」（-$%d），每回合额外加矿 +$%d（本矿区合计 +$%d/回），防守战时将真实落入 RTS！" % [
		WorldMap.node_name(node_id), next_cnt, WorldMap.MINE_REFINERY_MAX, cost, int(chk.income), total_inc
	]
	next.turn_events.append(msg)
	_refresh_reports(next, [msg])
	return commit(next)

func _defense_mcv_check(s: Dictionary, node_id: String) -> Dictionary:
	return Rules.mcv_defense_coverage_check(s, node_id)

## 校验己方连通节点能否在指定扇区修筑防御站位工事（严格要求：前线不能直接布防，必须有 MCV 基地车展开或总指挥部在场！）
func can_build_defense(node_id: String, zone_id: String, def_bid: String, source: Dictionary = {}) -> Dictionary:
	var s := source if not source.is_empty() else state
	if str(s.get("phase", "")) != "active":
		return {"ok": false, "reason": "当前阶段不可布防"}
	if not WorldMap.DEFENSE_ZONES.has(zone_id):
		return {"ok": false, "reason": "无效的防御站位扇区"}
	var ns: Dictionary = s.get("nodes", {}).get(node_id, {})
	if str(ns.get("owner", "")) != "ally" or bool(ns.get("bridge_broken", false)):
		return {"ok": false, "reason": "仅可在己方完好节点提前修筑防御阵地"}
	var mcv_chk := _defense_mcv_check(s, node_id)
	if not mcv_chk.ok:
		return mcv_chk
	var sup := Rules.compute_supply(s)
	if str(sup.status.get(node_id, "cut")) == "cut":
		return {"ok": false, "reason": "该节点补给切断，工程车无法送达建材"}
	var spec := WorldMap.defense_spec(str(s.get("country", WorldMap.FACTION_ALLIED)), def_bid)
	if spec.is_empty():
		return {"ok": false, "reason": "当前阵营无法建造该防御建筑"}
	var req_tech := str(spec.get("req_tech", ""))
	var req_hops := int(spec.get("req_hops", 0))
	if not req_tech.is_empty():
		var tchk := Rules.tech_coverage_check(s, node_id, req_tech, req_hops)
		if not tchk.ok:
			return {"ok": false, "reason": str(tchk.reason)}
	if Rules.node_defense_count(s, node_id) >= Rules.node_defense_max():
		return {"ok": false, "reason": "该节点防御工事已达总上限（%d/%d）" % [Rules.node_defense_count(s, node_id), Rules.node_defense_max()]}
	var slots := Rules.node_defense_slots(s, node_id)
	var arr: Array = slots.get(zone_id, [])
	if arr.size() >= WorldMap.MAX_DEFENSES_PER_ZONE:
		return {"ok": false, "reason": "该扇区站位已满（%d/%d）" % [arr.size(), WorldMap.MAX_DEFENSES_PER_ZONE]}
	var cost := int(round(float(spec.cost) * float(Rules.tech_mods().get("defense_cost_mult", 1.0))))
	if int(s.funds) < cost:
		return {"ok": false, "reason": "资金不足（需要 $%d）" % cost}
	return {"ok": true, "reason": "", "cost": cost}

func build_defense(node_id: String, zone_id: String, def_bid: String) -> bool:
	var chk := can_build_defense(node_id, zone_id, def_bid)
	if not chk.ok:
		error = str(chk.reason)
		return false
	var next := state.duplicate(true)
	var cost := int(chk.cost)
	next.funds = int(next.funds) - cost
	var slots: Dictionary = next.nodes[node_id].get("defense_slots", {})
	var arr: Array = slots.get(zone_id, [])
	arr.append(def_bid)
	slots[zone_id] = arr
	next.nodes[node_id].defense_slots = slots
	var spec := WorldMap.defense_spec(str(next.country), def_bid)
	var zname := str(WorldMap.DEFENSE_ZONES[zone_id].name)
	var msg := "在 %s【%s】提前修筑「%s」（-$%d），突发防守战时将按该站位真实落入 RTS！" % [
		WorldMap.node_name(node_id), zname, str(spec.name), cost
	]
	next.turn_events.append(msg)
	_refresh_reports(next, [msg])
	return commit(next)

func sell_defense(node_id: String, zone_id: String, slot_index: int) -> bool:
	if str(state.get("phase", "")) != "active":
		error = "当前阶段不可拆除防御工事"
		return false
	var next := state.duplicate(true)
	var slots: Dictionary = next.nodes.get(node_id, {}).get("defense_slots", {})
	var arr: Array = slots.get(zone_id, [])
	if slot_index < 0 or slot_index >= arr.size():
		error = "该防御站位为空"
		return false
	var bid := str(arr[slot_index])
	arr.remove_at(slot_index)
	slots[zone_id] = arr
	next.nodes[node_id].defense_slots = slots
	var spec := WorldMap.defense_spec(str(next.country), bid)
	var refund_rate := 1.0 if bool(Rules.tech_mods().get("pack_refund_full", false)) else WorldMap.MCV_PACK_REFUND_RATE
	var refund := int(round(float(spec.get("cost", 120)) * refund_rate))
	next.funds = int(next.funds) + refund
	var msg := "已拆除 %s 防御工事「%s」，回收资金 +$%d。" % [WorldMap.node_name(node_id), str(spec.get("name", bid)), refund]
	next.turn_events.append(msg)
	_refresh_reports(next, [msg])
	return commit(next)

## 校验能否进入该节点的实景 RTS 地图进行自由选址布防（严格要求：前线无 MCV 不可布防，须 MCV 进驻展开或位于总指挥部！）
func can_enter_defense_editor(node_id: String, source: Dictionary = {}) -> Dictionary:
	var s := source if not source.is_empty() else state
	if str(s.get("phase", "")) != "active":
		return {"ok": false, "reason": "当前阶段不可进入实景布防"}
	var ns: Dictionary = s.get("nodes", {}).get(node_id, {})
	if ns.is_empty() or str(ns.get("owner", "")) != "ally":
		return {"ok": false, "reason": "仅己方控制节点可进入实景地图布防"}
	if bool(ns.get("bridge_broken", false)):
		return {"ok": false, "reason": "桥梁已损毁，请先抢修后再进入实景布防"}
	var mcv_chk := _defense_mcv_check(s, node_id)
	if not mcv_chk.ok:
		return mcv_chk
	return {"ok": true, "reason": ""}

## 校验在实景地图中能否继续放置指定防御建筑
func can_place_map_defense(node_id: String, def_bid: String, source: Dictionary = {}) -> Dictionary:
	var s := source if not source.is_empty() else state
	var enter_chk := can_enter_defense_editor(node_id, s)
	if not enter_chk.ok:
		return enter_chk
	var sup := Rules.compute_supply(s)
	if str(sup.status.get(node_id, "cut")) == "cut":
		return {"ok": false, "reason": "该节点补给切断，工程车无法送达建材"}
	var spec := WorldMap.defense_spec(str(s.get("country", WorldMap.FACTION_ALLIED)), def_bid)
	if spec.is_empty():
		return {"ok": false, "reason": "当前阵营无法建造该防御建筑"}
	var req_tech := str(spec.get("req_tech", ""))
	var req_hops := int(spec.get("req_hops", 0))
	if not req_tech.is_empty():
		var tchk := Rules.tech_coverage_check(s, node_id, req_tech, req_hops)
		if not tchk.ok:
			return {"ok": false, "reason": str(tchk.reason)}
	var cur_cnt := Rules.node_defense_count(s, node_id)
	var max_cnt := Rules.node_defense_max()
	if cur_cnt >= max_cnt:
		return {"ok": false, "reason": "该节点防御工事已达总上限（%d/%d）" % [cur_cnt, max_cnt]}
	var cost := int(round(float(spec.cost) * float(Rules.tech_mods().get("defense_cost_mult", 1.0))))
	if int(s.funds) < cost:
		return {"ok": false, "reason": "资金不足（需要 $%d）" % cost}
	return {"ok": true, "reason": "", "cost": cost}

## 在实景 RTS 地图上精确坐标放置 1 座防御工事（立即扣款并持久化到战区存档）
func place_map_defense(node_id: String, def_bid: String, pos: Vector2, zone_id: String = "front", wall_dir: int = 0) -> Dictionary:
	var chk := can_place_map_defense(node_id, def_bid)
	if not chk.ok:
		error = str(chk.reason)
		return {}
	var next := state.duplicate(true)
	var cost := int(chk.cost)
	next.funds = int(next.funds) - cost
	var uid := "def_%d" % int(next.get("next_uid", 100))
	next.next_uid = int(next.get("next_uid", 100)) + 1
	var z := zone_id if WorldMap.DEFENSE_ZONES.has(zone_id) else "front"
	var row := {
		"uid": uid,
		"bid": def_bid,
		"x": roundf(pos.x),
		"y": roundf(pos.y),
		"zone": z,
		"wall_dir": posmod(wall_dir, 4)
	}
	var list: Array = next.nodes[node_id].get("defense_placements", [])
	list.append(row)
	next.nodes[node_id].defense_placements = list
	var spec := WorldMap.defense_spec(str(next.country), def_bid)
	var msg := "在 %s 实景地图部署「%s」（-$%d），开战将按此精确坐标生效！" % [
		WorldMap.node_name(node_id), str(spec.get("name", def_bid)), cost
	]
	next.turn_events.append(msg)
	_refresh_reports(next, [msg])
	if not commit(next):
		return {}
	return row

## 拆除实景地图上指定 uid 的防御工事（本次新建退 100%，旧布防退 70%）
func remove_map_defense(node_id: String, uid: String, full_refund: bool = false) -> int:
	if str(state.get("phase", "")) != "active":
		error = "当前阶段不可拆除防御工事"
		return -1
	var next := state.duplicate(true)
	var list: Array = next.nodes.get(node_id, {}).get("defense_placements", [])
	var found_idx := -1
	var bid := ""
	for i in list.size():
		if list[i] is Dictionary and str((list[i] as Dictionary).get("uid", "")) == uid:
			found_idx = i
			bid = str((list[i] as Dictionary).get("bid", ""))
			break
	if found_idx < 0:
		error = "未找到指定的实景防御工事"
		return -1
	list.remove_at(found_idx)
	next.nodes[node_id].defense_placements = list
	var spec := WorldMap.defense_spec(str(next.country), bid)
	var base_cost := float(spec.get("cost", 120))
	var rate := 1.0 if (full_refund or bool(Rules.tech_mods().get("pack_refund_full", false))) else WorldMap.MCV_PACK_REFUND_RATE
	var refund := int(round(base_cost * rate))
	next.funds = int(next.funds) + refund
	var msg := "已拆除 %s 实景防御「%s」，返还资金 +$%d。" % [WorldMap.node_name(node_id), str(spec.get("name", bid)), refund]
	next.turn_events.append(msg)
	_refresh_reports(next, [msg])
	if not commit(next):
		return -1
	return refund

## 将旧的 5 扇区快捷布防一次性无缝迁移为带真实坐标的 defense_placements（不花钱、不重复计数）
func migrate_slot_defenses_to_placements(node_id: String, migrated_rows: Array) -> bool:
	if str(state.get("phase", "")) != "active":
		return false
	if not state.get("nodes", {}).has(node_id):
		return false
	var next := state.duplicate(true)
	var list: Array = next.nodes[node_id].get("defense_placements", [])
	var next_uid := int(next.get("next_uid", 100))
	for row_raw in migrated_rows:
		if not (row_raw is Dictionary):
			continue
		var r: Dictionary = (row_raw as Dictionary).duplicate(true)
		if str(r.get("uid", "")).is_empty():
			r["uid"] = "def_%d" % next_uid
			next_uid += 1
		list.append(r)
	next.next_uid = next_uid
	next.nodes[node_id].defense_placements = list
	next.nodes[node_id].defense_slots = {}
	return commit(next)

## 启动指定节点的实景 RTS 地图布防模式（不改动战区 phase，退出直接回到大地图）
func launch_defense_editor(node_id: String) -> bool:
	var chk := can_enter_defense_editor(node_id)
	if not chk.ok:
		error = str(chk.reason)
		return false
	var node_def := WorldMap.node(node_id)
	var rts_map := str(node_def.get("rts_map", "exp_plain"))
	var has_base := Rules.node_has_base(state, node_id)
	var facs: Array = Rules.node_facilities(state, node_id).duplicate()
	var sup := Rules.compute_supply(state)
	last_editor_node = node_id
	BattleSaves.pending = {}
	var config := {
		"country": str(state.country),
		"enemy_country": str(state.enemy_country),
		"difficulty": 1,
		"map_layout": rts_map,
		"map_size": 2400,
		"starting_funds": int(state.funds),
		"victory_condition": "short",
		"fog_of_war": false,
		"warzone_defense_editor": true
	}
	BattleRequest.configure_skirmish(MatchRules.EXTENDED, config)
	BattleRequest.freeze_combat_context()
	BattleRequest.combat_context.warzone_defense_editor = {
		"campaign_id": str(state.id),
		"node": node_id,
		"node_name": WorldMap.node_name(node_id),
		"rts_map": rts_map,
		"country": str(state.country),
		"has_base": has_base,
		"facilities": facs,
		"mine_refineries": Rules.node_mine_refineries(state, node_id),
		"defense_slots": Rules.node_defense_slots(state, node_id).duplicate(true),
		"defense_placements": Rules.node_defense_placements(state, node_id).duplicate(true),
		"supply_status": str(sup.status.get(node_id, "cut"))
	}
	return true

func can_build_new_mcv(node_id: String = "west_hq", source: Dictionary = {}) -> Dictionary:
	var s := source if not source.is_empty() else state
	var alive_count := 0
	for mcv: Dictionary in s.get("player_mcvs", []):
		if bool(mcv.get("alive", true)):
			alive_count += 1
	var max_mcv := Rules.max_mcvs()
	var cost := int(round(float(WorldMap.MCV_COST) * float(Rules.tech_mods().get("mcv_cost_mult", 1.0))))
	if str(s.get("phase", "")) != "active":
		return {"ok": false, "reason": "当前阶段不可生产 MCV", "cost": cost, "alive_count": alive_count, "max_mcv": max_mcv}
	if alive_count >= max_mcv:
		return {"ok": false, "reason": "战区最多同时保有 %d 辆 MCV" % max_mcv, "cost": cost, "alive_count": alive_count, "max_mcv": max_mcv}
	var ns: Dictionary = s.nodes.get(node_id, {})
	if str(ns.get("owner", "")) != "ally" or bool(ns.get("bridge_broken", false)) or not _enemies_at(s, node_id).is_empty():
		return {"ok": false, "reason": "需在己方安全节点生产新 MCV", "cost": cost, "alive_count": alive_count, "max_mcv": max_mcv}
	var wf_chk := Rules.tech_coverage_check(s, node_id, "war_factory", 2)
	if not wf_chk.ok:
		return {"ok": false, "reason": "需处于「战车工厂」生产范围内（%s）才可生产新 MCV" % str(wf_chk.reason), "cost": cost, "alive_count": alive_count, "max_mcv": max_mcv}
	var sup := Rules.compute_supply(s)
	if str(sup.status.get(node_id, "cut")) == "cut":
		return {"ok": false, "reason": "该节点补给切断，无法生产 MCV", "cost": cost, "alive_count": alive_count, "max_mcv": max_mcv}
	if int(s.funds) < cost:
		return {"ok": false, "reason": "资金不足（需要 $%d）" % cost, "cost": cost, "alive_count": alive_count, "max_mcv": max_mcv}
	return {"ok": true, "reason": "", "cost": cost, "alive_count": alive_count, "max_mcv": max_mcv}

func repairable_bridge_for(actor_id: String, source: Dictionary = {}) -> String:
	var s := source if not source.is_empty() else state
	var cur := ""
	var ap := 0
	var leg := get_legion(actor_id, s)
	if not leg.is_empty() and not leg.units.is_empty():
		cur = str(leg.node)
		ap = int(leg.get("ap", 0))
	else:
		var mcv := get_mcv(actor_id, s)
		if not mcv.is_empty() and bool(mcv.get("alive", true)) and not bool(mcv.get("deployed", false)):
			cur = str(mcv.node)
			ap = int(mcv.get("ap", 0))
	if cur.is_empty() or ap <= 0:
		return ""
	var sup := Rules.compute_supply(s)
	if str(sup.status.get(cur, "cut")) == "cut":
		return ""
	var candidates: Array[String] = [cur]
	candidates.append_array(WorldMap.neighbors(cur))
	for nid: String in candidates:
		var ns: Dictionary = s.nodes.get(nid, {})
		if bool(ns.get("bridge_broken", false)) and str(ns.get("owner", "")) == "ally" and _enemies_at(s, nid).is_empty():
			return nid
	return ""

func evacuation_destination(legion_id: String, source: Dictionary = {}) -> String:
	var s := source if not source.is_empty() else state
	var legion := get_legion(legion_id, s)
	if legion.is_empty():
		return "west_hq"
	var cur := str(legion.node)
	var sup := Rules.compute_supply(s)
	for nb: String in WorldMap.neighbors(cur):
		var ns: Dictionary = s.nodes.get(nb, {})
		if str(ns.get("owner", "")) == "ally" and not bool(ns.get("bridge_broken", false)) and str(sup.status.get(nb, "cut")) != "cut":
			return nb
	var last_safe := str(legion.get("last_safe_node", "west_hq"))
	if last_safe != cur and str(s.nodes.get(last_safe, {}).get("owner", "")) == "ally" and not bool(s.nodes.get(last_safe, {}).get("bridge_broken", false)):
		return last_safe
	var best := "west_hq"
	var cur_pos: Vector2 = WorldMap.node(cur).get("pos", Vector2.ZERO)
	var best_dist := INF
	for row: Dictionary in WorldMap.all_nodes():
		var nid := str(row.id)
		if nid == cur:
			continue
		if str(s.nodes.get(nid, {}).get("owner", "")) == "ally" and str(sup.status.get(nid, "cut")) != "cut":
			var d := cur_pos.distance_to(row.pos)
			if d < best_dist:
				best_dist = d
				best = nid
	return best

## ==================== 实时 AP 行动入口 ====================

## 军团立即移动或向敌方相邻节点发起进攻
func move_or_attack_legion(legion_id: String, target_node: String) -> bool:
	var chk := can_move_legion(legion_id, target_node)
	if not chk.ok:
		error = str(chk.reason)
		return false
	var next := state.duplicate(true)
	var leg := get_legion(legion_id, next)
	var from_node := str(leg.node)
	var prev_fortified := bool(leg.get("fortified", false))
	leg.ap = maxi(0, int(leg.get("ap", 1)) - 1)
	leg.fortified = false
	var enemies := _enemies_at(next, target_node)
	var sup := Rules.compute_supply(next)
	var sup_status := str(sup.status.get(from_node, "cut"))

	if enemies.is_empty():
		var march_path: Array = chk.get("path", [from_node, target_node])
		var hops := maxi(1, int(chk.get("hops", march_path.size() - 1)))
		var prev_node := str(march_path[march_path.size() - 2]) if march_path.size() >= 2 else from_node
		if str(next.nodes.get(prev_node, {}).get("owner", "")) == "ally" and not bool(next.nodes.get(prev_node, {}).get("bridge_broken", false)):
			leg.last_safe_node = prev_node
		elif str(next.nodes[from_node].owner) == "ally" and not bool(next.nodes[from_node].get("bridge_broken", false)):
			leg.last_safe_node = from_node
		for step_n in march_path:
			var sn := str(step_n)
			if next.nodes.has(sn):
				next.nodes[sn].recon_turn = int(next.turn)
		leg.node = target_node
		var was_enemy := str(next.nodes[target_node].owner) != "ally"
		next.nodes[target_node].owner = "ally"
		next.nodes[target_node].recon_turn = int(next.turn)
		var loot_msg := _claim_wild_loot(next, target_node)
		var hop_tag := "跨 %d 格行军" % hops if hops >= 2 else "进驻"
		var msg := "%s %s%s %s（剩余 %d AP）。%s" % [str(leg.name), hop_tag, "并收复" if was_enemy else "", WorldMap.node_name(target_node), int(leg.ap), loot_msg]
		next.turn_events.append(msg)
		_refresh_reports(next, [msg])
		return commit(next)

	# 触发即时交战（立刻弹出战前军费拨款浮窗！）
	var enemy_ids: Array = []
	for ef: Dictionary in enemies:
		enemy_ids.append(str(ef.id))
	var eng_id := "eng_t%d_%s_%d" % [int(next.turn), legion_id, int(next.next_uid)]
	next.next_uid = int(next.next_uid) + 1
	var bridge_assault := bool(chk.get("bridge_assault", false))
	var mob_mcv := mobile_mcv_at(from_node, next)
	var target_has_base := Rules.node_has_base(next, target_node)
	var can_spend_in_rts := (target_has_base or not mob_mcv.is_empty()) and sup_status != "cut"
	var default_budget := mini(int(next.funds), 1200) if can_spend_in_rts else 0
	var eng := {
		"id": eng_id,
		"kind": "assault",
		"node": target_node,
		"from_node": from_node,
		"legion_id": legion_id,
		"support_legion_ids": [],
		"enemy_ids": enemy_ids,
		"supply_status": sup_status,
		"fallback_node": from_node,
		"bridge_assault": bridge_assault,
		"has_base": target_has_base,
		"has_mobile_mcv": not mob_mcv.is_empty(),
		"mobile_mcv_id": str(mob_mcv.get("id", "")),
		"rts_budget": default_budget,
		"cancelable": true,
		"ap_spent": 1,
		"prev_fortified": prev_fortified,
		"chrono_strike": false,
		"title": ("强渡夺桥：%s" if bridge_assault else "进攻：%s") % WorldMap.node_name(target_node),
		"resolved": false,
		"outcome": "",
		"summary": ""
	}
	next.engagements = [eng]
	next.phase = "engagements"
	return commit(next)

## 军团原地驻防固守（1 AP）
func fortify_legion(legion_id: String) -> bool:
	if str(state.get("phase", "")) != "active":
		error = "当前存在待处理交战"
		return false
	var next := state.duplicate(true)
	var leg := get_legion(legion_id, next)
	if leg.is_empty() or leg.units.is_empty():
		error = "军团不可用"
		return false
	if int(leg.get("ap", 0)) <= 0:
		error = "该军团本回合 AP 已耗尽"
		return false
	leg.ap = int(leg.ap) - 1
	leg.fortified = true
	next.nodes[str(leg.node)].fortified = true
	var msg := "%s 在 %s 构筑野战工事，防守战力提升。" % [str(leg.name), WorldMap.node_name(str(leg.node))]
	next.turn_events.append(msg)
	_refresh_reports(next, [msg])
	return commit(next)

## 军团两跳侦察（1 AP）
func recon_legion(legion_id: String) -> bool:
	if str(state.get("phase", "")) != "active":
		error = "当前存在待处理交战"
		return false
	var next := state.duplicate(true)
	var leg := get_legion(legion_id, next)
	if leg.is_empty() or leg.units.is_empty():
		error = "军团不可用"
		return false
	if int(leg.get("ap", 0)) <= 0:
		error = "该军团本回合 AP 已耗尽"
		return false
	leg.ap = int(leg.ap) - 1
	next.nodes[str(leg.node)].recon_turn = int(next.turn)
	var msg := "%s 在 %s 周边展开侦察，两跳内敌军动向已确认。" % [str(leg.name), WorldMap.node_name(str(leg.node))]
	next.turn_events.append(msg)
	_refresh_reports(next, [msg])
	return commit(next)

## 军团应急手动整补（1 AP + 单一军费）
func resupply_legion(legion_id: String) -> bool:
	if str(state.get("phase", "")) != "active":
		error = "当前存在待处理交战"
		return false
	var next := state.duplicate(true)
	var leg := get_legion(legion_id, next)
	if leg.is_empty() or leg.units.is_empty():
		error = "军团不可用"
		return false
	if int(leg.get("ap", 0)) <= 0:
		error = "该军团本回合 AP 已耗尽"
		return false
	var cur := str(leg.node)
	var sup := Rules.compute_supply(next)
	var sup_status := str(sup.status.get(cur, "cut"))
	if sup_status == "cut":
		error = "补给线已切断，无法整补（可先在附近展开 MCV 建立前线补给源或撤离）"
		return false
	var has_rep := Rules.node_in_facility_aura(next, cur, "repair_bay")
	var quote := Rules.repair_quote(leg.units, sup_status, has_rep)
	if int(quote.funds) <= 0:
		error = "该军团全员满血，无需整补"
		return false
	if int(next.funds) < int(quote.funds):
		error = "资金不足（需要 $%d）" % int(quote.funds)
		return false
	next.funds = int(next.funds) - int(quote.funds)
	leg.ap = int(leg.ap) - 1
	var ratio := float(quote.heal_ratio)
	for u: Dictionary in leg.units:
		if ratio >= 0.99:
			u.hp = 1.0
		else:
			u.hp = clampf(float(u.hp) + (1.0 - float(u.hp)) * ratio, 0.1, 1.0)
	var msg := "%s 在 %s 完成应急整补（-$%d），耐久恢复至 %d%%。" % [
		str(leg.name), WorldMap.node_name(cur), int(quote.funds), int(round(Rules.average_hp(leg.units) * 100.0))
	]
	next.turn_events.append(msg)
	_refresh_reports(next, [msg])
	return commit(next)

## 军团战术撤离（1 AP；若受敌压迫或断供可进 RTS 撤离战，否则直接后撤至安全点）
func evacuate_legion(legion_id: String) -> bool:
	if str(state.get("phase", "")) != "active":
		error = "当前存在待处理交战"
		return false
	var next := state.duplicate(true)
	var leg := get_legion(legion_id, next)
	if leg.is_empty() or leg.units.is_empty():
		error = "军团不可用"
		return false
	if int(leg.get("ap", 0)) <= 0:
		error = "该军团本回合 AP 已耗尽"
		return false
	var cur := str(leg.node)
	var dest := evacuation_destination(legion_id, next)
	if dest == cur:
		error = "已处于安全后方，无需撤离"
		return false
	leg.ap = int(leg.ap) - 1
	var nearby_enemies: Array = []
	for ef: Dictionary in next.enemy_forces:
		if not ef.units.is_empty() and (str(ef.node) == cur or WorldMap.is_adjacent(cur, str(ef.node))):
			nearby_enemies.append(str(ef.id))
	var sup := Rules.compute_supply(next)
	var sup_status := str(sup.status.get(cur, "cut"))
	if nearby_enemies.is_empty() and sup_status != "cut":
		leg.node = dest
		leg.last_safe_node = dest
		var msg := "%s 安全后撤至 %s。" % [str(leg.name), WorldMap.node_name(dest)]
		next.turn_events.append(msg)
		_refresh_reports(next, [msg])
		return commit(next)
	if nearby_enemies.is_empty():
		for ef: Dictionary in next.enemy_forces:
			if not ef.units.is_empty():
				nearby_enemies.append(str(ef.id))
				break
	var eng_id := "evac_t%d_%s_%d" % [int(next.turn), legion_id, int(next.next_uid)]
	next.next_uid = int(next.next_uid) + 1
	var eng := {
		"id": eng_id,
		"kind": "evacuate",
		"node": cur,
		"from_node": cur,
		"legion_id": legion_id,
		"enemy_ids": nearby_enemies.slice(0, 1),
		"supply_status": sup_status,
		"fallback_node": dest,
		"has_base": false,
		"has_mobile_mcv": false,
		"mobile_mcv_id": "",
		"rts_budget": 0,
		"cancelable": true,
		"ap_spent": 1,
		"title": "战术撤离：%s → %s" % [WorldMap.node_name(cur), WorldMap.node_name(dest)],
		"resolved": false,
		"outcome": "",
		"summary": ""
	}
	next.engagements = [eng]
	next.phase = "engagements"
	return commit(next)

## 军团或机动 MCV 立即抢修断桥（1 AP + 单一修桥资金）
func repair_bridge(actor_id: String, bridge_node: String = "") -> bool:
	if str(state.get("phase", "")) != "active":
		error = "当前存在待处理交战"
		return false
	var target_bridge := bridge_node if not bridge_node.is_empty() else repairable_bridge_for(actor_id)
	if target_bridge.is_empty():
		error = "当前附近没有可抢修的己方断桥，或所在位置断供/无 AP"
		return false
	var bdef := WorldMap.node(target_bridge)
	var bmods := Rules.tech_mods()
	var cost := int(round(float(bdef.get("repair_funds", 240)) * (1.0 - float(bmods.get("bridge_repair_discount", 0.0)))))
	var free_ap := bool(bmods.get("free_bridge_repair_ap", false))
	if int(state.funds) < cost:
		error = "资金不足（修桥需 $%d）" % cost
		return false
	var next := state.duplicate(true)
	var leg := get_legion(actor_id, next)
	var actor_name := ""
	if not leg.is_empty():
		if not free_ap:
			leg.ap = maxi(0, int(leg.ap) - 1)
		actor_name = str(leg.name)
	else:
		var mcv := get_mcv(actor_id, next)
		if mcv.is_empty():
			error = "找不到执行修桥的部队"
			return false
		if not free_ap:
			mcv.ap = maxi(0, int(mcv.ap) - 1)
		actor_name = str(mcv.name)
	next.funds = int(next.funds) - cost
	next.nodes[target_bridge].bridge_broken = false
	var msg := "%s 花费 $%d 抢通 %s，跨河补给动脉恢复！" % [actor_name, cost, WorldMap.node_name(target_bridge)]
	next.turn_events.append(msg)
	_refresh_reports(next, [msg])
	return commit(next)

## 校验指定节点能否出厂指定兵种：
## - 战车工厂/兵营生产覆盖范围内（默认 2 跳 + 科技树升级）即可直接招募对应兵种；
## - 总指挥部/已展开 MCV 覆盖范围内（默认 1 跳 + 科技树升级）同样可以直接造军队！
func can_recruit_at_base(base_node: String, unit_id: String, source: Dictionary = {}, preferred_legion_id: String = "") -> Dictionary:
	var s := source if not source.is_empty() else state
	if str(s.get("phase", "")) != "active":
		return {"ok": false, "reason": "当前存在待处理交战，暂不可招募", "cost": 0, "spawn_base": base_node}
	var spec := WorldMap.recruit_spec(str(s.country), unit_id)
	if spec.is_empty():
		return {"ok": false, "reason": "当前阵营无法招募该兵种", "cost": 0, "spawn_base": base_node}
	var ns: Dictionary = s.get("nodes", {}).get(base_node, {})
	if str(ns.get("owner", "")) != "ally" or bool(ns.get("bridge_broken", false)):
		return {"ok": false, "reason": "仅可在己方完好安全节点招募军队", "cost": int(spec.funds), "spawn_base": base_node}
	if not _enemies_at(s, base_node).is_empty():
		return {"ok": false, "reason": "%s 仍有敌军活动，暂不可出兵" % WorldMap.node_name(base_node), "cost": int(spec.funds), "spawn_base": base_node}
	if not Rules.node_can_recruit_hub(s, base_node):
		return {"ok": false, "reason": "超出 MCV（≤%d跳）及车厂/兵营/船厂（≤%d跳）建造范围：请前推展开 MCV、建厂或点击科技树升级建造范围！" % [Rules.mcv_range(), Rules.production_range("war_factory")], "cost": int(spec.funds), "tech_blocked": true, "global_tech": false, "hops": 999, "max_hops": Rules.production_range("war_factory"), "req_tech_name": "车厂/兵营/船厂/MCV", "spawn_base": base_node}
	var sup := Rules.compute_supply(s)
	if int(sup.capacity_used) >= int(sup.capacity_max):
		return {"ok": false, "reason": "全军编制运力已满（%d / %d）" % [int(sup.capacity_used), int(sup.capacity_max)], "cost": 0, "spawn_base": base_node}
	var sup_status := str(sup.status.get(base_node, "cut"))
	if sup_status == "cut":
		return {"ok": false, "reason": "%s 补给线已切断，无法出兵" % WorldMap.node_name(base_node), "cost": 0, "spawn_base": base_node}

	var is_special := false
	for sp: Dictionary in WorldMap.SPECIAL_RECRUIT_CATALOG:
		if str(sp.id) == unit_id:
			is_special = true
			break
	if is_special:
		var unlocked: Array = s.get("unlocked_specials", [])
		if not (unit_id in unlocked):
			return {"ok": false, "reason": "尚未发现蓝图：攻克大世界「科技遗迹 / 未来金库」可解锁", "cost": int(spec.funds), "locked_blueprint": true, "spawn_base": base_node}

	var prod_chk := Rules.unit_production_coverage_check(s, base_node, spec)
	if not prod_chk.ok:
		return {"ok": false, "reason": str(prod_chk.reason), "cost": int(spec.funds), "tech_blocked": true, "global_tech": false, "hops": int(prod_chk.hops), "max_hops": int(prod_chk.max_hops), "req_tech_name": str(prod_chk.tech_name), "spawn_base": base_node}

	var req_tech := str(spec.get("req_tech", ""))
	var req_hops := int(spec.get("req_hops", 0))
	var tech_chk := prod_chk
	if not req_tech.is_empty() and not (req_tech in WorldMap.PRODUCTION_FACILITIES):
		tech_chk = Rules.tech_coverage_check(s, base_node, req_tech, req_hops)
		if not tech_chk.ok:
			return {"ok": false, "reason": str(tech_chk.reason), "cost": int(spec.funds), "tech_blocked": true, "global_tech": bool(tech_chk.get("global", false)), "hops": int(tech_chk.hops), "max_hops": int(tech_chk.max_hops), "req_tech_name": str(tech_chk.tech_name), "spawn_base": base_node}

	# 确定出厂后落入的编队：若 preferred_legion 正驻扎在该节点且有空槽则直入，否则入该节点待命增援纵队或新建增援纵队
	var max_units := Rules.max_legion_units()
	var pref := get_legion(preferred_legion_id, s) if not preferred_legion_id.is_empty() else {}
	var direct_into_pref: bool = not pref.is_empty() and str(pref.node) == base_node and int(pref.units.size()) < max_units
	if not direct_into_pref:
		var existing_convoy := _reinforcement_at_base(s, base_node, max_units)
		if existing_convoy.is_empty() and _reinforcement_count(s) >= Rules.MAX_REINFORCEMENT_CONVOYS:
			return {"ok": false, "reason": "在途基地增援纵队已达上限（%d 支），请先将现有增援纵队行军并入主力" % Rules.MAX_REINFORCEMENT_CONVOYS, "cost": int(spec.funds), "spawn_base": base_node}

	var cost := _recruit_unit_cost(s, base_node, spec, sup_status)
	var extra := {
		"cost": cost,
		"hops": int(tech_chk.hops),
		"max_hops": int(tech_chk.max_hops),
		"global_tech": bool(tech_chk.get("global", false)),
		"prod_via": str(prod_chk.get("via", "facility")),
		"prod_name": str(prod_chk.get("tech_name", "")),
		"prod_hops": int(prod_chk.get("hops", 0)),
		"prod_max_hops": int(prod_chk.get("max_hops", 0)),
		"spawn_base": base_node,
		"spawn_as_reinforcement": not direct_into_pref
	}
	if int(s.funds) < cost:
		extra["ok"] = false
		extra["reason"] = "战区军费不足（需要 $%d）" % cost
		return extra
	extra["ok"] = true
	extra["reason"] = ""
	return extra

func _recruit_unit_cost(s: Dictionary, base_node: String, spec: Dictionary, sup_status: String, is_batch: bool = false) -> int:
	var cost := float(spec.funds)
	var hops_bonus := int(Rules.tech_mods().get("tech_hops_bonus", 0))
	var ae := Rules.armory_effects()
	var uid := str(spec.get("id", ""))
	var is_inf := Rules.unit_prod_facility(spec) == "barracks"
	var is_nav := Rules.unit_prod_facility(spec) == "shipyard"
	var wf_rng := Rules.production_range("war_factory")
	var has_wf := Rules.nearest_tech_hops(s, base_node, "war_factory", wf_rng) <= wf_rng
	var has_ind := Rules.nearest_tech_hops(s, base_node, "ore_purifier", 2 + hops_bonus) <= 2 + hops_bonus
	if has_ind:
		cost *= 0.85
	elif has_wf and not is_nav:
		cost *= 0.90
	elif sup_status == "rail":
		cost *= 0.92
	if str(s.get("country", "")) == WorldMap.FACTION_SOVIET and not bool(spec.get("heavy", false)) and is_inf:
		if Rules.has_global_tech(s, "spy_clone"):
			cost *= 0.75
	if is_inf and float(ae.get("infantry_cost_discount", 0.0)) > 0.0:
		cost *= (1.0 - float(ae.get("infantry_cost_discount", 0.0)))
	if is_nav and float(ae.get("naval_cost_discount", 0.0)) > 0.0:
		cost *= (1.0 - float(ae.get("naval_cost_discount", 0.0)))
	if bool(spec.get("heavy", false)) and float(ae.get("heavy_cost_discount", 0.0)) > 0.0:
		cost *= (1.0 - float(ae.get("heavy_cost_discount", 0.0)))
	if uid in ["E1", "E2", "GGI", "FLAKT", "MTNK", "HTNK"] and float(ae.get("basic_recruit_discount", 0.0)) > 0.0:
		cost *= (1.0 - float(ae.get("basic_recruit_discount", 0.0)))
	if is_batch and float(ae.get("batch_recruit_discount", 0.0)) > 0.0:
		cost *= (1.0 - float(ae.get("batch_recruit_discount", 0.0)))
	cost *= float(Rules.tech_mods().get("recruit_cost_mult", 1.0))
	return maxi(20, int(round(cost)))

func _reinforcement_at_base(s: Dictionary, base_node: String, max_units: int) -> Dictionary:
	for leg: Dictionary in s.get("player_legions", []):
		if bool(leg.get("is_reinforcement", false)) and str(leg.node) == base_node and not leg.units.is_empty() and leg.units.size() < max_units:
			return leg
	return {}

func _reinforcement_count(s: Dictionary) -> int:
	var cnt := 0
	for leg: Dictionary in s.get("player_legions", []):
		if bool(leg.get("is_reinforcement", false)) and not leg.units.is_empty():
			cnt += 1
	return cnt

## 从指定基地真实生产并出厂 1 编队作战单位（支持批量 count=1/3/5 一键成营出兵、出厂复合装甲与双倍克隆仓！）
func recruit_at_base(base_node: String, unit_id: String, preferred_legion_id: String = "") -> bool:
	return recruit_at_base_batch(base_node, unit_id, 1, preferred_legion_id) > 0

func recruit_at_base_batch(base_node: String, unit_id: String, count: int, preferred_legion_id: String = "") -> int:
	var target_cnt := clampi(count, 1, 10)
	var first_chk := can_recruit_at_base(base_node, unit_id, state, preferred_legion_id)
	if not first_chk.ok:
		error = str(first_chk.reason)
		return 0
	var next := state.duplicate(true)
	var spec := WorldMap.recruit_spec(str(next.country), unit_id)
	var is_inf := Rules.unit_prod_facility(spec) == "barracks"
	var max_units := Rules.max_legion_units()
	var ae := Rules.armory_effects()
	var vet_rank := int(Rules.tech_mods().get("recruit_veteran_rank", 0))
	if not is_inf and int(ae.get("vehicle_start_rank", 0)) > vet_rank:
		vet_rank = int(ae.get("vehicle_start_rank", 0))
	var clone_chance := float(ae.get("clone_bonus_chance", 0.0)) if (is_inf and _has_any_facility(next, "spy_clone")) else 0.0
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(str(next.get("seed", 1)) + ":" + str(next.get("turn", 1)) + ":" + str(next.get("next_uid", 100)))

	var recruited := 0
	var cloned := 0
	var spent := 0
	var dest_name := ""
	for _i in target_cnt:
		var chk := can_recruit_at_base(base_node, unit_id, next, preferred_legion_id)
		if not chk.ok:
			break
		var sup := Rules.compute_supply(next)
		var sup_st := str(sup.status.get(base_node, "road"))
		var unit_cost := _recruit_unit_cost(next, base_node, spec, sup_st, target_cnt >= 3)
		if int(next.funds) < unit_cost:
			break
		next.funds = int(next.funds) - unit_cost
		spent += unit_cost
		var spawn_copies := 1
		if clone_chance > 0.0 and rng.randf() < clone_chance:
			spawn_copies = 2
			cloned += 1
		for _c in spawn_copies:
			var cur_sup := Rules.compute_supply(next)
			if _c > 0 and int(cur_sup.capacity_used) >= int(cur_sup.capacity_max):
				break
			var uid := "rec_%d" % int(next.next_uid)
			next.next_uid = int(next.next_uid) + 1
			var unit_row := {"uid": uid, "id": unit_id, "hp": 1.0, "rank": vet_rank, "xp": float(vet_rank) * 1.1}
			var target_leg := get_legion(preferred_legion_id, next) if not preferred_legion_id.is_empty() else {}
			var direct_into_pref: bool = not target_leg.is_empty() and str(target_leg.node) == base_node and int(target_leg.units.size()) < max_units
			if direct_into_pref:
				target_leg.units.append(unit_row)
				last_recruited_legion_id = str(target_leg.id)
				dest_name = str(target_leg.name)
			else:
				var convoy := _reinforcement_at_base(next, base_node, max_units)
				if convoy.is_empty():
					if _reinforcement_count(next) >= Rules.MAX_REINFORCEMENT_CONVOYS:
						break
					var cid_num := int(next.next_uid)
					next.next_uid = cid_num + 1
					var cid := "reinf_%d" % cid_num
					var bname := WorldMap.node_name(base_node)
					var short_b := bname.substr(0, mini(2, bname.length()))
					var r_ap := Rules.legion_max_ap(true)
					convoy = {
						"id": cid,
						"name": "%s增援纵队" % bname,
						"short": short_b + "援",
						"role": "基地出厂增援",
						"node": base_node,
						"last_safe_node": base_node,
						"ap": r_ap,
						"max_ap": r_ap,
						"fortified": false,
						"is_reinforcement": true,
						"buffs": {},
						"units": []
					}
					next.player_legions.append(convoy)
				convoy.units.append(unit_row)
				last_recruited_legion_id = str(convoy.id)
				dest_name = str(convoy.name)
		recruited += 1

	if recruited <= 0:
		error = str(first_chk.reason)
		return 0
	var clone_tag := "（双倍克隆额外获赠 +%d！）" % cloned if cloned > 0 else ""
	var msg := "【基地出兵】%s 生产 %d 编队「%s」（-$%d）入编「%s」%s" % [
		WorldMap.node_name(base_node), recruited + cloned, WorldMap.unit_name(unit_id), spent, dest_name, clone_tag
	]
	next.turn_events.append(msg)
	_refresh_reports(next, [msg])
	if not commit(next):
		return 0
	return recruited + cloned

func recruit_units_batch(legion_id: String, unit_id: String, count: int) -> int:
	var chk := can_recruit_unit(legion_id, unit_id)
	if not chk.ok:
		error = str(chk.reason)
		return 0
	var spawn_base := str(chk.get("spawn_base", ""))
	var leg := get_legion(legion_id, state)
	var pref := legion_id if (not leg.is_empty() and str(leg.node) == spawn_base) else ""
	return recruit_at_base_batch(spawn_base, unit_id, count, pref)

## 校验面向军团的招募请求：
## - 若军团正位于己方基地：直接在该基地出厂入编；
## - 若军团位于前线野外：绝不瞬移入编，改为寻找最近符合条件的己方基地出厂并生成增援纵队行军！
func can_recruit_unit(legion_id: String, unit_id: String, source: Dictionary = {}) -> Dictionary:
	var s := source if not source.is_empty() else state
	if str(s.get("phase", "")) != "active":
		return {"ok": false, "reason": "当前存在待处理交战，暂不可招募", "cost": 0}
	var leg := get_legion(legion_id, s)
	if leg.is_empty():
		return {"ok": false, "reason": "军团不存在", "cost": 0}
	var cur := str(leg.node)
	var sup := Rules.compute_supply(s)
	if str(sup.status.get(cur, "cut")) == "cut":
		return {"ok": false, "reason": "该军团当前断供，无法呼叫基地征兵", "cost": 0}
	if Rules.node_can_recruit_hub(s, cur):
		if leg.units.size() >= Rules.max_legion_units():
			return {"ok": false, "reason": "该军团已达编制上限（%d 编队）" % Rules.max_legion_units(), "cost": 0, "spawn_base": cur}
		return can_recruit_at_base(cur, unit_id, s, legion_id)
	# 军团不在基地/留守车厂兵营 → 查找最近处于车厂/兵营生产与科技范围内的己方出兵点，严格从基地出厂并行军！
	var spec := WorldMap.recruit_spec(str(s.country), unit_id)
	if spec.is_empty():
		return {"ok": false, "reason": "当前阵营无法招募该兵种", "cost": 0}
	var req_tech := str(spec.get("req_tech", ""))
	var req_hops := int(spec.get("req_hops", 0))
	var base_pick := Rules.nearest_recruit_base(s, cur, req_tech, req_hops, sup, spec)
	var bnode := str(base_pick.get("base_node", ""))
	if bnode.is_empty():
		return {"ok": false, "reason": str(base_pick.get("reason", "暂无处于车厂/兵营生产范围内的己方出兵基地")), "cost": int(spec.funds)}
	var res := can_recruit_at_base(bnode, unit_id, s, "")
	res["spawn_base"] = bnode
	res["spawn_as_reinforcement"] = true
	return res

## 招募单位统一入口（严格遵守：只有驻扎在基地才直接入编，前线军团须从最近基地出厂增援纵队行军！）
func recruit_unit(legion_id: String, unit_id: String) -> bool:
	var chk := can_recruit_unit(legion_id, unit_id)
	if not chk.ok:
		error = str(chk.reason)
		return false
	var spawn_base := str(chk.get("spawn_base", ""))
	var leg := get_legion(legion_id, state)
	var pref := legion_id if (not leg.is_empty() and str(leg.node) == spawn_base) else ""
	return recruit_at_base(spawn_base, unit_id, pref)

## 校验同节点两支己方军团/增援纵队能否合编（0 AP 免费合编）
func can_merge_legions(from_legion_id: String, to_legion_id: String, source: Dictionary = {}) -> Dictionary:
	var s := source if not source.is_empty() else state
	if str(s.get("phase", "")) != "active":
		return {"ok": false, "reason": "当前阶段不可合编"}
	if from_legion_id == to_legion_id:
		return {"ok": false, "reason": "无法与自身合编"}
	var src := get_legion(from_legion_id, s)
	var dst := get_legion(to_legion_id, s)
	if src.is_empty() or dst.is_empty() or src.units.is_empty() or dst.units.is_empty():
		return {"ok": false, "reason": "参与合编的部队无效"}
	if str(src.node) != str(dst.node):
		return {"ok": false, "reason": "需行军至同一节点才可合编"}
	var max_units := Rules.max_legion_units()
	var free_slots: int = max_units - int(dst.units.size())
	if free_slots <= 0:
		return {"ok": false, "reason": "%s 编制已满（%d/%d）" % [str(dst.name), dst.units.size(), max_units]}
	return {"ok": true, "reason": "", "transferable": mini(free_slots, src.units.size())}

## 将 from_legion 的兵力合编入同节点的 to_legion（0 AP，用于增援纵队抵达前线后并入主力）
func merge_legions(from_legion_id: String, to_legion_id: String) -> bool:
	var chk := can_merge_legions(from_legion_id, to_legion_id)
	if not chk.ok:
		error = str(chk.reason)
		return false
	var next := state.duplicate(true)
	var src := get_legion(from_legion_id, next)
	var dst := get_legion(to_legion_id, next)
	var moved_cnt := int(chk.transferable)
	var src_units: Array = src.units
	var dst_units: Array = dst.units
	for _i in moved_cnt:
		if src_units.is_empty():
			break
		dst_units.append(src_units.pop_front())
	src.units = src_units
	dst.units = dst_units
	var src_name := str(src.name)
	var dst_name := str(dst.name)
	if src_units.is_empty():
		var kept: Array = []
		for row: Dictionary in next.player_legions:
			if str(row.id) != from_legion_id:
				kept.append(row)
		next.player_legions = kept
	var msg := "「%s」已将 %d 个编队并入「%s」（现 %d/%d 编队）。" % [
		src_name, moved_cnt, dst_name, dst_units.size(), Rules.max_legion_units()
	]
	next.turn_events.append(msg)
	_refresh_reports(next, [msg])
	return commit(next)

## ==================== MCV 基地车行动入口 ====================

func move_mcv(mcv_id: String, target_node: String) -> bool:
	var chk := can_move_mcv(mcv_id, target_node)
	if not chk.ok:
		error = str(chk.reason)
		return false
	var next := state.duplicate(true)
	var mcv := get_mcv(mcv_id, next)
	var march_path: Array = chk.get("path", [str(mcv.node), target_node])
	var hops := maxi(1, int(chk.get("hops", march_path.size() - 1)))
	for step_n in march_path:
		var sn := str(step_n)
		if next.nodes.has(sn):
			next.nodes[sn].recon_turn = int(next.turn)
	mcv.node = target_node
	mcv.ap = maxi(0, int(mcv.ap) - 1)
	var hop_tag := "跨 %d 格机动抵达" % hops if hops >= 2 else "机动抵达"
	var msg := "%s %s %s（剩余 %d AP）。" % [str(mcv.name), hop_tag, WorldMap.node_name(target_node), int(mcv.ap)]
	next.turn_events.append(msg)
	_refresh_reports(next, [msg])
	return commit(next)

func deploy_mcv(mcv_id: String) -> bool:
	var chk := can_deploy_mcv(mcv_id)
	if not chk.ok:
		error = str(chk.reason)
		return false
	var next := state.duplicate(true)
	var mcv := get_mcv(mcv_id, next)
	var nid := str(mcv.node)
	var mods := Rules.tech_mods()
	mcv.deployed = true
	if not bool(mods.get("free_mcv_deploy", false)):
		mcv.ap = maxi(0, int(mcv.ap) - 1)
	next.nodes[nid].base_kind = "mcv"
	next.nodes[nid].mcv_id = mcv_id
	var existing_facs: Array = next.nodes[nid].get("facilities", []).duplicate()
	var added_barracks := false
	if bool(mods.get("mcv_free_barracks", false)) and not ("barracks" in existing_facs):
		existing_facs.append("barracks")
		added_barracks = true
	next.nodes[nid].facilities = existing_facs
	var msg := "%s 在 %s 展开完成！已建立独立前线补给源（运力 +4）%s！" % [
		str(mcv.name), WorldMap.node_name(nid),
		"并附带前线兵营" if added_barracks else "并开放设施与前线布防建造"
	]
	next.turn_events.append(msg)
	_refresh_reports(next, [msg])
	return commit(next)

func pack_mcv(mcv_id: String) -> bool:
	var chk := can_pack_mcv(mcv_id)
	if not chk.ok:
		error = str(chk.reason)
		return false
	var next := state.duplicate(true)
	var mcv := get_mcv(mcv_id, next)
	var nid := str(mcv.node)
	var facs := Rules.node_facilities(next, nid)
	mcv.deployed = false
	mcv.ap = maxi(0, int(mcv.ap) - 1)
	next.nodes[nid].base_kind = ""
	next.nodes[nid].mcv_id = ""
	# 核心规则：战车工厂与已建基地设施/采矿车留在原地，绝不跟随 MCV 移动！
	var kept_names: Array[String] = []
	for fid in facs:
		kept_names.append(WorldMap.facility_name(str(fid)))
	var msg := "%s 从 %s 打包起程%s。" % [
		str(mcv.name), WorldMap.node_name(nid),
		"；已建成的「%s」保留在原地继续运转（不随 MCV 移动）" % "、".join(kept_names) if not kept_names.is_empty() else ""
	]
	next.turn_events.append(msg)
	_refresh_reports(next, [msg])
	return commit(next)

func can_sell_facility(node_id: String, fac_id: String, source: Dictionary = {}) -> Dictionary:
	var s := source if not source.is_empty() else state
	if str(s.get("phase", "")) != "active":
		return {"ok": false, "reason": "当前阶段不可拆除设施", "refund": 0}
	var ns: Dictionary = s.get("nodes", {}).get(node_id, {})
	if str(ns.get("owner", "")) != "ally":
		return {"ok": false, "reason": "仅可拆除己方节点的设施", "refund": 0}
	var facs := Rules.node_facilities(s, node_id)
	if not (fac_id in facs):
		return {"ok": false, "reason": "该节点未建有此设施", "refund": 0}
	var fdef := WorldMap.facility(fac_id)
	var rate := 1.0 if bool(Rules.tech_mods().get("pack_refund_full", false)) else WorldMap.MCV_PACK_REFUND_RATE
	var refund := int(round(float(fdef.get("cost", 0)) * rate))
	return {"ok": true, "reason": "", "refund": refund}

func sell_facility(node_id: String, fac_id: String) -> bool:
	var chk := can_sell_facility(node_id, fac_id)
	if not chk.ok:
		error = str(chk.reason)
		return false
	var next := state.duplicate(true)
	var facs: Array = next.nodes[node_id].get("facilities", []).duplicate()
	facs.erase(fac_id)
	next.nodes[node_id].facilities = facs
	var refund := int(chk.refund)
	next.funds = int(next.funds) + refund
	var msg := "已拆除 %s 的「%s」，回收资金 +$%d。" % [WorldMap.node_name(node_id), WorldMap.facility_name(fac_id), refund]
	next.turn_events.append(msg)
	_refresh_reports(next, [msg])
	return commit(next)

func build_facility(node_id: String, fac_id: String) -> bool:
	var chk := can_build_facility(node_id, fac_id)
	if not chk.ok:
		error = str(chk.reason)
		return false
	var next := state.duplicate(true)
	var cost := int(chk.cost)
	next.funds = int(next.funds) - cost
	var facs: Array = next.nodes[node_id].get("facilities", [])
	facs.append(fac_id)
	next.nodes[node_id].facilities = facs
	var msg := "%s 基地建成「%s」（-$%d），该设施将在本区 RTS 战斗中真实部署！" % [WorldMap.node_name(node_id), WorldMap.facility_name(fac_id), cost]
	next.turn_events.append(msg)
	_refresh_reports(next, [msg])
	return commit(next)

func can_build_harvester(node_id: String, source: Dictionary = {}) -> Dictionary:
	var s := source if not source.is_empty() else state
	if str(s.get("phase", "")) != "active":
		return {"ok": false, "reason": "当前阶段不可建造采矿车"}
	var ns: Dictionary = s.nodes.get(node_id, {})
	if str(ns.get("owner", "")) != "ally":
		return {"ok": false, "reason": "仅可在己方节点建造采矿车"}
	var facs := Rules.node_facilities(s, node_id)
	if not ("refinery" in facs or "war_factory" in facs):
		return {"ok": false, "reason": "需先建造「精炼厂」或「战车工厂」才可生产采矿车"}
	var sup := Rules.compute_supply(s)
	if str(sup.status.get(node_id, "cut")) == "cut":
		return {"ok": false, "reason": "基地补给中断，无法生产采矿车"}
	var cur_h := int(s.nodes.get(node_id, {}).get("harvesters", 0))
	var max_h := Rules.max_harvesters_per_base()
	if cur_h >= max_h:
		return {"ok": false, "reason": "该基地采矿车已达上限（%d 辆）" % max_h}
	if int(s.funds) < WorldMap.HARVESTER_COST:
		return {"ok": false, "reason": "资金不足（需要 $%d）" % WorldMap.HARVESTER_COST}
	return {"ok": true, "reason": "", "cost": WorldMap.HARVESTER_COST}

func build_harvester(node_id: String) -> bool:
	var chk := can_build_harvester(node_id)
	if not chk.ok:
		error = str(chk.reason)
		return false
	var next := state.duplicate(true)
	next.funds = int(next.funds) - WorldMap.HARVESTER_COST
	next.nodes[node_id].harvesters = int(next.nodes[node_id].get("harvesters", 0)) + 1
	var msg := "%s 基地造出 1 辆采矿车（现 %d/%d 辆，-$%d），已投入采矿创收并将在本区 RTS 战场出动！" % [
		WorldMap.node_name(node_id), int(next.nodes[node_id].harvesters), Rules.max_harvesters_per_base(), WorldMap.HARVESTER_COST
	]
	next.turn_events.append(msg)
	_refresh_reports(next, [msg])
	return commit(next)

func can_recruit_new_legion(node_id: String = "west_hq", source: Dictionary = {}) -> Dictionary:
	var s := source if not source.is_empty() else state
	if str(s.get("phase", "")) != "active":
		return {"ok": false, "reason": "当前阶段不可组建新军团"}
	var alive_legions := 0
	for leg: Dictionary in s.get("player_legions", []):
		if not leg.get("units", []).is_empty() and not bool(leg.get("is_reinforcement", false)):
			alive_legions += 1
	var max_legs := Rules.max_player_legions()
	if alive_legions >= max_legs:
		return {"ok": false, "reason": "战区最多同时指挥 %d 支主力军团" % max_legs}
	var ns: Dictionary = s.nodes.get(node_id, {})
	if str(ns.get("owner", "")) != "ally" or bool(ns.get("bridge_broken", false)) or not _enemies_at(s, node_id).is_empty():
		return {"ok": false, "reason": "需在己方安全节点组建新军团"}
	var wf_chk := Rules.tech_coverage_check(s, node_id, "war_factory", 2)
	var mcv_chk := Rules.mcv_recruit_coverage_check(s, node_id)
	if not wf_chk.ok and not mcv_chk.ok:
		return {"ok": false, "reason": "需处于「战车工厂」(≤%d跳) 或 MCV(≤%d跳) 生产范围内才可组建新军团（可点击科技树升级生产范围）" % [Rules.production_range("war_factory"), Rules.mcv_range()]}
	var sup := Rules.compute_supply(s)
	if str(sup.status.get(node_id, "cut")) == "cut":
		return {"ok": false, "reason": "该基地补给切断，无法组建新军团"}
	if int(sup.capacity_used) + 4 > int(sup.capacity_max):
		return {"ok": false, "reason": "编制运力不足（需至少 4 点空余运力）"}
	var cost := int(round(float(WorldMap.NEW_LEGION_COST) * float(Rules.tech_mods().get("recruit_cost_mult", 1.0))))
	if int(s.funds) < cost:
		return {"ok": false, "reason": "资金不足（需要 $%d）" % cost}
	return {"ok": true, "reason": "", "cost": cost}

func recruit_new_legion(node_id: String = "west_hq") -> bool:
	var chk := can_recruit_new_legion(node_id)
	if not chk.ok:
		error = str(chk.reason)
		return false
	var next := state.duplicate(true)
	var cost := int(chk.cost)
	next.funds = int(next.funds) - cost
	var idx: int = (next.player_legions as Array).size() + 1
	var is_sov := str(next.country) == WorldMap.FACTION_SOVIET
	var tk := "HTNK" if is_sov else "MTNK"
	var ifv := "HTK" if is_sov else "FV"
	var inf := "E2" if is_sov else "E1"
	var uid_base := int(next.next_uid)
	next.next_uid = uid_base + 6
	var vet_rank := int(Rules.tech_mods().get("recruit_veteran_rank", 0))
	var ap_max := Rules.legion_max_ap(false)
	var hinf := "FLAKT" if is_sov else "GGI"
	next.player_legions.append({
		"id": "legion_%d" % idx,
		"name": "第%d合成集团军" % idx,
		"short": "%d军" % idx,
		"role": "多线机动主力",
		"node": node_id,
		"last_safe_node": node_id,
		"ap": ap_max,
		"max_ap": ap_max,
		"fortified": false,
		"buffs": {},
		"units": [
			{"uid": "nl_%d" % uid_base, "id": tk, "hp": 1.0, "rank": vet_rank, "xp": float(vet_rank) * 1.1},
			{"uid": "nl_%d" % (uid_base + 1), "id": tk, "hp": 1.0, "rank": vet_rank, "xp": float(vet_rank) * 1.1},
			{"uid": "nl_%d" % (uid_base + 2), "id": ifv, "hp": 1.0, "rank": vet_rank, "xp": float(vet_rank) * 1.1},
			{"uid": "nl_%d" % (uid_base + 3), "id": hinf, "hp": 1.0, "rank": vet_rank, "xp": float(vet_rank) * 1.1},
			{"uid": "nl_%d" % (uid_base + 4), "id": inf, "hp": 1.0, "rank": vet_rank, "xp": float(vet_rank) * 1.1},
			{"uid": "nl_%d" % (uid_base + 5), "id": inf, "hp": 1.0, "rank": vet_rank, "xp": float(vet_rank) * 1.1}
		]
	})
	var msg := "在 %s 组建全新「第%d合成集团军」（6 编队，-$%d），本回合即可从基地行军出征！" % [WorldMap.node_name(node_id), idx, cost]
	next.turn_events.append(msg)
	_refresh_reports(next, [msg])
	return commit(next)

func build_new_mcv(node_id: String = "west_hq") -> bool:
	var chk := can_build_new_mcv(node_id)
	if not chk.ok:
		error = str(chk.reason)
		return false
	var next := state.duplicate(true)
	var cost := int(chk.cost)
	next.funds = int(next.funds) - cost
	var idx: int = next.player_mcvs.size() + 1
	next.player_mcvs.append({
		"id": "mcv_%d" % idx,
		"name": "MCV-%02d 前线基地车" % idx,
		"short": "MCV-%d" % idx,
		"node": node_id,
		"deployed": false,
		"ap": WorldMap.MCV_AP_MAX,
		"max_ap": WorldMap.MCV_AP_MAX,
		"alive": true
	})
	var msg := "在 %s 生产出新基地车「MCV-%02d」（-$%d），本回合即可启程前推！" % [WorldMap.node_name(node_id), idx, cost]
	next.turn_events.append(msg)
	_refresh_reports(next, [msg])
	return commit(next)

## ==================== 战前军费拨款、自动结算与 RTS 联动 ====================

func engagement_can_budget(eng: Dictionary) -> bool:
	if str(eng.get("supply_status", "road")) == "cut" or str(eng.get("kind", "")) == "evacuate":
		return false
	return bool(eng.get("has_base", false)) or bool(eng.get("has_mobile_mcv", false)) or bool(eng.get("has_production", false))

func can_cancel_engagement(engagement_id: String, source: Dictionary = {}) -> bool:
	var s := source if not source.is_empty() else state
	if str(s.get("phase", "")) != "engagements":
		return false
	var eng := get_engagement(engagement_id, s)
	if eng.is_empty() or bool(eng.get("resolved", false)):
		return false
	var kind := str(eng.get("kind", ""))
	return bool(eng.get("cancelable", kind in ["assault", "evacuate"]))

func cancel_engagement(engagement_id: String) -> bool:
	if not can_cancel_engagement(engagement_id, state):
		error = "当前敌军主动来袭防卫战无法取消，请亲自指挥或自动结算"
		return false
	var next := state.duplicate(true)
	var eng := get_engagement(engagement_id, next)
	var leg := get_legion(str(eng.get("legion_id", "")), next)
	if not leg.is_empty():
		var refund_ap: int = int(eng.get("ap_spent", 1))
		var max_ap: int = int(leg.get("max_ap", WorldMap.UNIT_AP_MAX))
		leg.ap = mini(max_ap, int(leg.get("ap", 0)) + refund_ap)
		if eng.has("prev_fortified"):
			leg.fortified = bool(eng.get("prev_fortified", false))
	var remain: Array = []
	for row: Dictionary in next.get("engagements", []):
		if str(row.get("id", "")) != engagement_id:
			remain.append(row)
	next.engagements = remain
	var has_unresolved := false
	for row: Dictionary in remain:
		if not bool(row.get("resolved", false)):
			has_unresolved = true
			break
	if not has_unresolved:
		next.phase = "active"
	return commit(next)

func set_engagement_budget(engagement_id: String, budget_amount: int) -> bool:
	if str(state.get("phase", "")) != "engagements":
		return false
	var next := state.duplicate(true)
	var eng := get_engagement(engagement_id, next)
	if eng.is_empty() or bool(eng.get("resolved", false)):
		return false
	var max_b := mini(int(next.funds), Rules.rts_budget_cap()) if engagement_can_budget(eng) else 0
	eng.rts_budget = clampi(budget_amount, 0, max_b)
	return commit(next)

## 勾选/取消相邻或同点协同军团联合参战（轻松凑出 50~60 单位史诗大战！）
func toggle_engagement_support(engagement_id: String, support_legion_id: String) -> bool:
	if str(state.get("phase", "")) != "engagements":
		return false
	var next := state.duplicate(true)
	var eng := get_engagement(engagement_id, next)
	if eng.is_empty() or bool(eng.get("resolved", false)) or str(eng.get("kind", "")) == "evacuate":
		return false
	var sup_ids: Array = eng.get("support_legion_ids", [])
	if support_legion_id in sup_ids:
		sup_ids.erase(support_legion_id)
		eng.support_legion_ids = sup_ids
		return commit(next)
	var cands := Rules.allied_support_legions(next, str(eng.node), str(eng.legion_id), str(eng.get("from_node", "")))
	var valid := false
	for c: Dictionary in cands:
		if str(c.id) == support_legion_id:
			valid = true
			break
	if not valid:
		error = "该军团不在协同参战范围内"
		return false
	if sup_ids.size() >= 2:
		error = "单场会战最多联合 2 支协同军团"
		return false
	sup_ids.append(support_legion_id)
	eng.support_legion_ids = sup_ids
	return commit(next)

## ==================== 6 大战区战略指令与超时空转移 Buff 体系 ====================

func _has_any_facility(s: Dictionary, fac_id: String) -> bool:
	if fac_id.is_empty():
		return true
	var nodes_state: Dictionary = s.get("nodes", {})
	for nid in nodes_state:
		if str(nodes_state[nid].get("owner", "")) == "ally" and fac_id in Rules.node_facilities(s, str(nid)):
			return true
	return false

func strategic_power_cooldown_left(power_id: String, source: Dictionary = {}) -> int:
	var s := source if not source.is_empty() else state
	return maxi(0, int(s.get("power_cooldowns", {}).get(power_id, 0)))

func can_cast_strategic_power(power_id: String, target_node: String = "", actor_kind: String = "legion", actor_id: String = "", source: Dictionary = {}) -> Dictionary:
	var s := source if not source.is_empty() else state
	var pdef := Armory.power_def(power_id)
	if pdef.is_empty():
		return {"ok": false, "reason": "未知战略指令", "funds": 0, "energy": 0}
	if str(s.get("phase", "")) != "active":
		return {"ok": false, "reason": "当前存在待处理交战，暂不可下达战略指令", "funds": 0, "energy": 0}
	var ae := Rules.armory_effects()
	var req_fac := str(pdef.get("req_facility", ""))
	var unlocked_by_doc := (power_id == "chrono_shift" and bool(ae.get("unlock_chrono_early", false)))
	var unlocked_by_airfield := (power_id == "airborne_drop" and str(s.get("nodes", {}).get("north_airfield", {}).get("owner", "")) == "ally")
	if not req_fac.is_empty() and not _has_any_facility(s, req_fac) and not unlocked_by_doc and not unlocked_by_airfield:
		return {"ok": false, "reason": "需先在任意己方基地建成「%s」方可解锁" % WorldMap.facility_name(req_fac), "funds": int(pdef.funds), "energy": int(pdef.energy)}

	var cd := strategic_power_cooldown_left(power_id, s)
	if cd > 0:
		return {"ok": false, "reason": "冷却中（还剩 %d 回合）" % cd, "funds": int(pdef.funds), "energy": int(pdef.energy)}

	var energy_cost := int(pdef.energy)
	var funds_cost := int(pdef.funds)
	if power_id == "chrono_shift":
		if bool(ae.get("chrono_free", false)):
			funds_cost = 0
		elif actor_kind == "legion" and MetaProgress.is_warzone_unit_mod_active("CLEG"):
			var leg_chk := get_legion(actor_id, s)
			for u: Dictionary in leg_chk.get("units", []):
				if str(u.get("id", "")) == "CLEG":
					funds_cost = 0
					break

	var cur_e := int(s.get("command_energy", 0))
	if cur_e < energy_cost:
		return {"ok": false, "reason": "战略能量不足（需 %d ⚡，当前 %d ⚡）" % [energy_cost, cur_e], "funds": funds_cost, "energy": energy_cost}
	if int(s.get("funds", 0)) < funds_cost:
		return {"ok": false, "reason": "战区军费不足（需要 $%d）" % funds_cost, "funds": funds_cost, "energy": energy_cost}

	var mode := str(pdef.get("target_mode", "selected_legion"))
	if mode == "selected_legion":
		var leg := get_legion(actor_id, s)
		if leg.is_empty() or leg.units.is_empty():
			return {"ok": false, "reason": "请先选中一支存活的我方军团", "funds": funds_cost, "energy": energy_cost}
		if power_id == "airborne_drop" and leg.units.size() >= Rules.max_legion_units():
			return {"ok": false, "reason": "该军团编制已满（%d/%d），无法继续空降" % [leg.units.size(), Rules.max_legion_units()], "funds": funds_cost, "energy": energy_cost}
	elif mode == "any_explored":
		if actor_kind == "legion":
			var leg := get_legion(actor_id, s)
			if leg.is_empty() or leg.units.is_empty():
				return {"ok": false, "reason": "请先选中一支要超时空转移的军团", "funds": funds_cost, "energy": energy_cost}
		elif actor_kind == "mcv":
			var mcv := get_mcv(actor_id, s)
			if mcv.is_empty() or not bool(mcv.get("alive", true)) or bool(mcv.get("deployed", false)):
				return {"ok": false, "reason": "请选中未展开的机动 MCV", "funds": funds_cost, "energy": energy_cost}
		if not target_node.is_empty():
			var ns: Dictionary = s.get("nodes", {}).get(target_node, {})
			if ns.is_empty() or not bool(ns.get("explored", false)):
				return {"ok": false, "reason": "超时空转移仅可锁定已探索节点", "funds": funds_cost, "energy": energy_cost}
			if bool(ns.get("bridge_broken", false)) and _enemies_at(s, target_node).is_empty():
				return {"ok": false, "reason": "无法直接落点在无人断桥上", "funds": funds_cost, "energy": energy_cost}
			if actor_kind == "mcv" and (str(ns.get("owner", "")) != "ally" or not _enemies_at(s, target_node).is_empty()):
				return {"ok": false, "reason": "MCV 仅可超时空转移至己方安全节点", "funds": funds_cost, "energy": energy_cost}
	elif mode == "enemy_node":
		if not target_node.is_empty():
			var ns: Dictionary = s.get("nodes", {}).get(target_node, {})
			var enemies := _enemies_at(s, target_node)
			if ns.is_empty() or not bool(ns.get("explored", false)):
				return {"ok": false, "reason": "需选择已探索的敌方节点", "funds": funds_cost, "energy": energy_cost}
			if str(ns.get("owner", "")) != "enemy" and enemies.is_empty():
				return {"ok": false, "reason": "该节点无敌方目标", "funds": funds_cost, "energy": energy_cost}

	return {"ok": true, "reason": "", "funds": funds_cost, "energy": energy_cost}

func cast_strategic_power(power_id: String, target_node: String = "", actor_kind: String = "legion", actor_id: String = "") -> bool:
	var chk := can_cast_strategic_power(power_id, target_node, actor_kind, actor_id, state)
	if not chk.ok:
		error = str(chk.reason)
		return false
	var pdef := Armory.power_def(power_id)
	var mode := str(pdef.get("target_mode", "selected_legion"))
	if mode in ["any_explored", "enemy_node"] and target_node.is_empty():
		error = "请在地图上点击目标节点"
		return false

	var next := state.duplicate(true)
	var ae := Rules.armory_effects()
	next.funds = int(next.funds) - int(chk.funds)
	next.command_energy = maxi(0, int(next.get("command_energy", 0)) - int(chk.energy))
	var base_cd := int(pdef.cooldown) - int(ae.get("power_cd_reduction", 0))
	if power_id == "chrono_shift":
		base_cd -= int(ae.get("chrono_cd_reduction", 0))
	elif power_id == "spy_emp":
		base_cd -= int(ae.get("spy_cd_reduction", 0))
	elif power_id == "airborne_drop" and int(ae.get("airborne_extra_unit", 0)) > 0:
		base_cd -= 1
	var cds: Dictionary = next.get("power_cooldowns", {})
	cds[power_id] = maxi(1, base_cd)
	next.power_cooldowns = cds

	var msg := ""
	match power_id:
		"chrono_shift":
			if actor_kind == "mcv":
				var mcv := get_mcv(actor_id, next)
				mcv.node = target_node
				next.nodes[target_node].recon_turn = int(next.turn)
				msg = "【超时空转移】%s 无视距离瞬移抵达 %s！" % [str(mcv.name), WorldMap.node_name(target_node)]
			else:
				var leg := get_legion(actor_id, next)
				var from_n := str(leg.node)
				var buffs: Dictionary = leg.get("buffs", {})
				buffs["chrono_strike"] = 2
				leg.buffs = buffs
				var enemies := _enemies_at(next, target_node)
				if enemies.is_empty():
					if str(next.nodes.get(from_n, {}).get("owner", "")) == "ally":
						leg.last_safe_node = from_n
					leg.node = target_node
					next.nodes[target_node].owner = "ally"
					next.nodes[target_node].recon_turn = int(next.turn)
					var loot_msg := _claim_wild_loot(next, target_node)
					msg = "【超时空转移】%s 跨越战线跃迁至 %s 并获得「超时空突袭」Buff！%s" % [str(leg.name), WorldMap.node_name(target_node), loot_msg]
				else:
					# 直接触发「超时空突袭」切后排交战！
					var enemy_ids: Array = []
					for ef: Dictionary in enemies:
						enemy_ids.append(str(ef.id))
					var eng_id := "chrono_t%d_%s_%d" % [int(next.turn), actor_id, int(next.next_uid)]
					next.next_uid = int(next.next_uid) + 1
					var sup := Rules.compute_supply(next)
					var sup_st := str(sup.status.get(from_n, "road"))
					var eng := {
						"id": eng_id,
						"kind": "assault",
						"node": target_node,
						"from_node": from_n,
						"legion_id": actor_id,
						"support_legion_ids": [],
						"enemy_ids": enemy_ids,
						"supply_status": sup_st,
						"fallback_node": from_n,
						"bridge_assault": false,
						"has_base": false,
						"has_mobile_mcv": false,
						"mobile_mcv_id": "",
						"rts_budget": 0,
						"cancelable": false,
						"ap_spent": 0,
						"chrono_strike": true,
						"title": "超时空突袭：%s（切敌后排！）" % WorldMap.node_name(target_node),
						"resolved": false,
						"outcome": "",
						"summary": ""
					}
					next.engagements = [eng]
					next.phase = "engagements"
					msg = "【超时空转移】%s 超时空闪击 %s，直插敌方后排开战！" % [str(leg.name), WorldMap.node_name(target_node)]
		"iron_curtain":
			var leg := get_legion(actor_id, next)
			var buffs: Dictionary = leg.get("buffs", {})
			var dur := 2 + int(ae.get("iron_duration_bonus", 0))
			buffs["iron_curtain"] = dur
			leg.buffs = buffs
			msg = "【铁幕护盾】%s 获得 %d 回合铁幕无敌装甲（大地图战损 -35%%，RTS 开局前排无敌护盾 + 生命+25%%）！" % [str(leg.name), dur]
		"airborne_drop":
			var leg := get_legion(actor_id, next)
			var drop_cnt := 3 + int(ae.get("airborne_extra_unit", 0))
			var is_sov := str(next.country) == WorldMap.FACTION_SOVIET
			var pool := ["FLAKT", "E2", "E2", "FLAKT"] if is_sov else ["GGI", "E1", "E1", "JUMPJET"]
			var max_u := Rules.max_legion_units()
			var added := 0
			for di in drop_cnt:
				if leg.units.size() >= max_u:
					break
				var uid := "air_%d" % int(next.next_uid)
				next.next_uid = int(next.next_uid) + 1
				leg.units.append({"uid": uid, "id": pool[di % pool.size()], "hp": 1.0, "rank": 1, "xp": 1.1})
				added += 1
			var buffs: Dictionary = leg.get("buffs", {})
			buffs["airborne_assault"] = 2
			leg.buffs = buffs
			msg = "【空降伞兵】空投 %d 编队精锐伞兵直抵 %s（现 %d/%d），并赋予「空降突击」Buff！" % [added, str(leg.name), leg.units.size(), max_u]
		"overclock_blitz":
			var leg := get_legion(actor_id, next)
			leg.ap = int(leg.get("ap", 0)) + 2
			var buffs: Dictionary = leg.get("buffs", {})
			buffs["overclock"] = 1
			leg.buffs = buffs
			msg = "【战地超频】%s 立即恢复 +2 AP（当前 %d AP），本回合跨格行军 +1、RTS 移速+20%% / 火力+15%%！" % [str(leg.name), int(leg.ap)]
		"spy_emp":
			next.nodes[target_node].emp_until_turn = int(next.turn)
			next.nodes[target_node].recon_turn = int(next.turn)
			var stolen := 450
			next.funds = int(next.funds) + stolen
			msg = "【间谍断电】成功渗透 %s：窃取敌军军费 +$%d，本回合敌方军营停产且全部防塔断电瘫痪 25 秒！" % [WorldMap.node_name(target_node), stolen]
		"orbital_strike":
			var dmg := 0.35 + float(ae.get("orbital_dmg_bonus", 0.0))
			var hit_enemies := 0
			var destroyed_units := 0
			for ef: Dictionary in next.enemy_forces:
				if str(ef.node) != target_node or ef.units.is_empty():
					continue
				hit_enemies += 1
				var kept: Array = []
				for u: Dictionary in ef.units:
					var nhp := float(u.get("hp", 1.0)) - dmg
					if nhp <= 0.08:
						destroyed_units += 1
						continue
					u.hp = clampf(nhp, 0.12, 1.0)
					kept.append(u)
				ef.units = kept
			next.nodes[target_node].emp_until_turn = int(next.turn)
			var raze_note := ""
			if bool(ae.get("orbital_raze_camp", false)) and WorldMap.enemy_site_tier(target_node) == "camp":
				next.nodes[target_node].camp_razed = true
				raze_note = "并直接夷平了敌方前线军营！"
			msg = "【轨道轰炸】天基超武精确打击 %s：重创 %d 支敌军（蒸发 %d 编队），防塔瘫痪 1 回合%s" % [
				WorldMap.node_name(target_node), hit_enemies, destroyed_units, raze_note
			]

	next.turn_events.append(msg)
	_refresh_reports(next, [msg])
	return commit(next)

func resolve_auto(engagement_id: String) -> bool:
	if str(state.get("phase", "")) != "engagements":
		error = "当前没有待解决的交战"
		return false
	var next := state.duplicate(true)
	var eng := get_engagement(engagement_id, next)
	if eng.is_empty() or bool(eng.get("resolved", false)):
		error = "该交战不存在或已解决"
		return false
	var res := Rules.execute_auto_resolve(next, eng)
	var summary := "自动结算：我方损失 %d 编队（余 %d），敌方损失 %d 编队（余 %d）。" % [
		int(res.player_lost), int(res.player_after), int(res.enemy_lost), int(res.enemy_after)
	]
	last_auto_resolve_result = {
		"engagement_id": engagement_id,
		"outcome": str(res.outcome),
		"summary": summary,
		"player_lost": int(res.player_lost),
		"enemy_lost": int(res.enemy_lost)
	}
	_apply_engagement_outcome(next, eng, str(res.outcome), summary)
	return _finalize_engagement_step(next)

func launch_rts_battle(engagement_id: String, budget_override: int = -1) -> bool:
	if str(state.get("phase", "")) != "engagements":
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
	var n_eng := get_engagement(engagement_id, next)
	var can_spend := engagement_can_budget(n_eng)
	var desired := int(n_eng.get("rts_budget", 0)) if budget_override < 0 else budget_override
	var actual_budget := clampi(desired, 0, mini(int(next.funds), Rules.rts_budget_cap())) if can_spend else 0
	n_eng.rts_budget = actual_budget
	next.funds = int(next.funds) - actual_budget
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
	var support_ids: Array = eng.get("support_legion_ids", [])
	var player_units: Array = []
	var combined_buffs: Dictionary = (legion.get("buffs", {}) as Dictionary).duplicate()
	for u: Dictionary in legion.units:
		var cp := u.duplicate(true)
		cp["legion_id"] = str(legion.id)
		player_units.append(cp)
	for sid_raw in support_ids:
		var sleg := get_legion(str(sid_raw), state)
		if sleg.is_empty():
			continue
		for u: Dictionary in sleg.units:
			var cp := u.duplicate(true)
			cp["legion_id"] = str(sleg.id)
			player_units.append(cp)
		var sb: Dictionary = sleg.get("buffs", {})
		for bk in sb:
			if int(sb[bk]) > int(combined_buffs.get(bk, 0)):
				combined_buffs[bk] = int(sb[bk])
	if bool(eng.get("chrono_strike", false)):
		combined_buffs["chrono_strike"] = maxi(1, int(combined_buffs.get("chrono_strike", 0)))

	var enemy_units: Array = []
	var enemy_faction := "enemy"
	for ef: Dictionary in state.get("enemy_forces", []):
		if str(ef.id) in eng.enemy_ids:
			var fac := str(ef.get("faction", "enemy"))
			if fac == WorldMap.FACTION_FUTURETECH:
				enemy_faction = WorldMap.FACTION_FUTURETECH
			for u: Dictionary in ef.units:
				var copy := u.duplicate(true)
				copy.force_id = str(ef.id)
				copy.faction = fac
				enemy_units.append(copy)

	var nid := str(eng.node)
	var node_def := WorldMap.node(nid)
	var rts_map := str(node_def.get("rts_map", "exp_plain"))
	var has_base := Rules.node_has_base(state, nid)
	var is_ally_node := str(state.nodes.get(nid, {}).get("owner", "")) == "ally"
	var facs: Array = Rules.node_facilities(state, nid).duplicate() if (has_base or is_ally_node) else []
	var has_naval_unit := false
	for pu: Dictionary in player_units:
		if WorldMap.is_naval_unit(str(pu.get("id", ""))):
			has_naval_unit = true
			break
	if (has_naval_unit or "shipyard" in facs) and not (rts_map in ["river_delta", "crossings", "canal_city"]):
		rts_map = "river_delta"
	var owned_harvesters := int(state.nodes.get(nid, {}).get("harvesters", 0)) if (has_base or "refinery" in facs or "war_factory" in facs) else 0
	var mob_mcv_id := str(eng.get("mobile_mcv_id", ""))
	if has_base:
		mob_mcv_id = ""
	var can_spend := engagement_can_budget(eng)
	var starting_funds := int(eng.get("rts_budget", 0)) if can_spend else 0
	var enemy_base_mode := Rules.enemy_battle_mode(state, nid, str(eng.kind), enemy_faction)
	var enemy_emp := int(state.nodes.get(nid, {}).get("emp_until_turn", 0)) >= int(state.get("turn", 1))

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
		"node": nid,
		"node_name": WorldMap.node_name(nid),
		"country": str(state.country),
		"enemy_country": str(state.enemy_country),
		"enemy_base_mode": enemy_base_mode,
		"enemy_emp": enemy_emp,
		"legion_id": str(legion.id),
		"support_legion_ids": support_ids.duplicate(),
		"legion_name": str(legion.name),
		"supply_status": str(eng.supply_status),
		"rts_budget": starting_funds,
		"has_base": has_base,
		"base_kind": str(state.nodes.get(nid, {}).get("base_kind", "")),
		"facilities": facs,
		"mine_refineries": Rules.node_mine_refineries(state, nid),
		"defense_slots": Rules.node_defense_slots(state, nid).duplicate(true),
		"defense_placements": Rules.node_defense_placements(state, nid).duplicate(true),
		"harvesters": owned_harvesters,
		"mobile_mcv_id": mob_mcv_id,
		"max_legion_units": Rules.max_legion_units(),
		"player_units": player_units,
		"enemy_units": enemy_units,
		"enemy_faction": enemy_faction,
		"airfield_bonus": str(state.nodes.get("north_airfield", {}).get("owner", "")) == "ally",
		"active_buffs": combined_buffs,
		"chrono_strike": bool(eng.get("chrono_strike", false)) or int(combined_buffs.get("chrono_strike", 0)) > 0,
		"tech_mods": Rules.tech_mods(),
		"armory_effects": Rules.armory_effects()
	}
	return true

func owns_current_battle() -> bool:
	var wz := Rules.context()
	return state.get("phase", "") == "battle" and not wz.is_empty() and str(wz.get("campaign_id", "")) == str(state.get("id", "")) and str(wz.get("engagement_id", "")) == str(state.get("pending_battle_id", ""))

## 从真实 RTS 战场采集：原老兵血量/军衔 + 空编制槽带出新兵 + 超编 60% 折现 + 未花资金 80% 回流 + 基地建筑损毁回写！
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
	var support_ids: Array = eng.get("support_legion_ids", [])
	var participating_ids: Array[String] = [str(legion.id)]
	var p_before: int = legion.units.size()
	for sid_raw in support_ids:
		var sid := str(sid_raw)
		var sleg := get_legion(sid, next)
		if not sleg.is_empty():
			participating_ids.append(sid)
			p_before += sleg.units.size()
	var e_before := 0
	for ef: Dictionary in next.enemy_forces:
		if str(ef.id) in eng.enemy_ids:
			e_before += ef.units.size()

	# 1) 采集原军团成员（按 warzone_legion_id 分军团回写！）+ RTS 新造作战单位 + 随行 MCV 存活
	var surviving_by_legion: Dictionary = {}
	for lid_k in participating_ids:
		surviving_by_legion[lid_k] = []
	var newly_built_units: Array = []
	var mcv_survived := false
	var use_extract_filter := outcome_kind == "evacuated" and not extracted_uids.is_empty()
	var mcv_uid := WorldMap.mcv_unit_id(str(next.country))

	for unit in world.units:
		if not world.actor_alive(unit) or unit.side != "ally":
			continue
		if unit.special.get(Rules.MCV_TAG, false) or str(unit.unit_id) == mcv_uid:
			mcv_survived = true
			continue
		if unit.special.get(Rules.MEMBER_TAG, false):
			var uid := str(unit.special.get(Rules.UID_TAG, ""))
			if use_extract_filter and uid not in extracted_uids:
				continue
			var owner_lid := str(unit.special.get("warzone_legion_id", str(legion.id)))
			if not surviving_by_legion.has(owner_lid):
				owner_lid = str(legion.id)
			(surviving_by_legion[owner_lid] as Array).append({
				"uid": uid if not uid.is_empty() else "srv_%d" % (surviving_by_legion[owner_lid] as Array).size(),
				"id": str(unit.unit_id),
				"hp": clampf(unit.hp / maxf(1.0, unit.max_hp), 0.08, 1.0),
				"rank": clampi(int(unit.veteran_level), 0, 2),
				"xp": float(unit._vet_kills)
			})
		elif not unit.is_harvester and outcome_kind != "defeat":
			if use_extract_filter:
				continue
			newly_built_units.append({
				"uid": "rts_%d" % int(next.next_uid),
				"id": str(unit.unit_id),
				"hp": clampf(unit.hp / maxf(1.0, unit.max_hp), 0.12, 1.0),
				"rank": clampi(int(unit.veteran_level), 0, 2),
				"xp": float(unit._vet_kills)
			})
			next.next_uid = int(next.next_uid) + 1

	var smods := Rules.tech_mods()
	var ae := Rules.armory_effects()
	if outcome_kind == "evacuated" and not use_extract_filter:
		var evac_loss := 0.10 * float(smods.get("evac_damage_mult", 1.0))
		for lid_k in surviving_by_legion:
			for row: Dictionary in surviving_by_legion[lid_k]:
				row.hp = clampf(float(row.hp) * (1.0 - evac_loss), 0.12, 1.0)

	# 2) 空编制槽带出新造单位（优先填主力，再填协同军团），超编按折现返还资金！
	newly_built_units.sort_custom(func(a, b): return WorldMap.unit_power(a) > WorldMap.unit_power(b))
	var carried_new_count := 0
	var overflow_count := 0
	var overflow_refund := 0
	var max_leg_u := Rules.max_legion_units()
	var overflow_rate := minf(0.95, WorldMap.RTS_OVERFLOW_UNIT_REFUND_RATE + float(smods.get("rts_overflow_bonus", 0.0)))
	for row: Dictionary in newly_built_units:
		var placed := false
		for lid_k in participating_ids:
			var arr: Array = surviving_by_legion[lid_k]
			if arr.size() < max_leg_u:
				arr.append(row)
				carried_new_count += 1
				placed = true
				break
		if not placed:
			overflow_count += 1
			overflow_refund += int(round(float(WorldMap.unit_cost(str(row.id))) * overflow_rate))

	var surviving_members: Array = []
	for lid_k in participating_ids:
		var tleg := get_legion(lid_k, next)
		if not tleg.is_empty():
			tleg.units = surviving_by_legion[lid_k]
			surviving_members.append_array(tleg.units)

	# 3) RTS 未花余款 + 采矿净收益回流大地图（设采矿增量封顶防刷钱）
	var budget := int(eng.get("rts_budget", 0))
	var remaining_rts_funds := maxf(0.0, float(world.funds))
	var mining_cap := WorldMap.RTS_MAX_MINING_BONUS_RETURN + int(smods.get("rts_mining_cap_bonus", 0))
	var capped_pool := minf(remaining_rts_funds, float(budget + mining_cap))
	var refund_rate := minf(0.95, WorldMap.RTS_FUNDS_REFUND_RATE + float(smods.get("rts_refund_bonus", 0.0)) + float(ae.get("rts_refund_extra", 0.0)))
	var funds_returned := int(round(capped_pool * refund_rate))
	next.funds = int(next.funds) + funds_returned + overflow_refund

	# 4) 基地投影设施（含 MCV 迁走后留守原地的车厂/兵营等固定设施）与自建采矿车损毁真实回写大地图
	var nid := str(eng.node)
	var lost_facilities: Array[String] = []
	var node_had_facs := not Rules.node_facilities(next, nid).is_empty()
	if (bool(eng.get("has_base", false)) and Rules.node_has_base(next, nid)) or (node_had_facs and str(next.nodes.get(nid, {}).get("owner", "")) == "ally"):
		var alive_harv := 0
		for unit in world.units:
			if world.actor_alive(unit) and unit.side == "ally" and unit.is_harvester:
				alive_harv += 1
		if Rules.node_has_base(next, nid) or "refinery" in Rules.node_facilities(next, nid) or "war_factory" in Rules.node_facilities(next, nid):
			next.nodes[nid].harvesters = mini(Rules.max_harvesters_per_base(), alive_harv)
		var alive_facs: Dictionary = {}
		var hq_alive := false
		for b in world.buildings:
			if not is_instance_valid(b) or b.is_dead() or b.side != "ally":
				continue
			if b.special.get(Rules.PROJECTED_HQ_TAG, false) or str(b.building_id) == WorldMap.hq_building_id(str(next.country)):
				hq_alive = true
			var tag_fac := str(b.special.get(Rules.PROJECTED_FAC_TAG, ""))
			if not tag_fac.is_empty():
				alive_facs[tag_fac] = true
		var kept_facs: Array = []
		for fid in Rules.node_facilities(next, nid):
			if alive_facs.has(str(fid)):
				kept_facs.append(str(fid))
			else:
				lost_facilities.append(WorldMap.facility_name(str(fid)))
		next.nodes[nid].facilities = kept_facs
		if bool(eng.get("has_base", false)) and not hq_alive and str(next.nodes[nid].get("base_kind", "")) == "mcv" and outcome_kind == "defeat":
			var mid := str(next.nodes[nid].get("mcv_id", ""))
			var mcv := get_mcv(mid, next)
			if not mcv.is_empty():
				mcv.alive = false
				mcv.deployed = false
			next.nodes[nid].base_kind = ""
			next.nodes[nid].mcv_id = ""
			next.nodes[nid].facilities = []
	if not bool(eng.get("has_base", false)) and not str(eng.get("mobile_mcv_id", "")).is_empty():
		# 若随行机动 MCV 进场被摧毁（且未展开成建造厂）则记录损毁
		var hq_deployed := false
		for b in world.buildings:
			if is_instance_valid(b) and not b.is_dead() and b.side == "ally" and str(b.building_id) == WorldMap.hq_building_id(str(next.country)):
				hq_deployed = true
				break
		if not mcv_survived and not hq_deployed:
			var mcv := get_mcv(str(eng.mobile_mcv_id), next)
			if not mcv.is_empty():
				mcv.alive = false

	# 4a) 矿区独立矿场损毁精准回写大地图（无论是否展开 MCV 基地）
	var had_mr := Rules.node_mine_refineries(next, nid)
	if had_mr > 0 and (bool(eng.get("has_base", false)) or str(eng.get("kind", "")) == "defend_bridge"):
		var alive_mr := 0
		for b in world.buildings:
			if is_instance_valid(b) and not b.is_dead() and b.side == "ally" and b.special.get(Rules.MINE_REF_TAG, false):
				alive_mr += 1
		var kept_mr := mini(had_mr, alive_mr)
		next.nodes[nid].mine_refineries = kept_mr
		if kept_mr < had_mr:
			lost_facilities.append("矿区矿场×%d" % (had_mr - kept_mr))

	# 4b) 提前修筑的 5 扇区防御站位 & 实景地图精确放置防御工事损毁精确回写大地图！
	var had_def_slots := Rules.node_defense_slots(next, nid)
	if not had_def_slots.is_empty():
		var survived_slots: Dictionary = {}
		for b in world.buildings:
			if not is_instance_valid(b) or b.is_dead() or b.side != "ally":
				continue
			if not str(b.special.get("warzone_def_uid", "")).is_empty():
				continue
			var dz := str(b.special.get("warzone_def_zone", ""))
			var dbid := str(b.special.get("warzone_def_bid", ""))
			if not dz.is_empty() and not dbid.is_empty():
				if not survived_slots.has(dz):
					survived_slots[dz] = []
				(survived_slots[dz] as Array).append(dbid)
		next.nodes[nid].defense_slots = survived_slots
	var had_placements := Rules.node_defense_placements(next, nid)
	if not had_placements.is_empty():
		var alive_def_uids: Dictionary = {}
		for b in world.buildings:
			if not is_instance_valid(b) or b.is_dead() or b.side != "ally":
				continue
			var duid := str(b.special.get("warzone_def_uid", ""))
			if not duid.is_empty():
				alive_def_uids[duid] = true
		var kept_placements: Array = []
		for row_raw in had_placements:
			if row_raw is Dictionary and alive_def_uids.has(str((row_raw as Dictionary).get("uid", ""))):
				kept_placements.append((row_raw as Dictionary).duplicate(true))
		next.nodes[nid].defense_placements = kept_placements

	# 5) 采集敌军真实存活编制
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

	var p_after := surviving_members.size()
	var e_after := 0
	for fid in enemy_by_force:
		e_after += (enemy_by_force[fid] as Array).size()

	var extras: Array[String] = []
	if carried_new_count > 0:
		extras.append("新造 %d 编队入编带出" % carried_new_count)
	if overflow_refund > 0:
		extras.append("超编 %d 折现 +$%d" % [overflow_count, overflow_refund])
	if funds_returned > 0:
		extras.append("军费回流 +$%d" % funds_returned)
	if not lost_facilities.is_empty():
		extras.append("损毁设施：%s" % "、".join(lost_facilities))

	var summary := "实机指挥（%s）：带回 %d 编队（原 %d），敌余 %d/%d%s。" % [
		"胜利" if outcome_kind == "victory" else ("战术撤离" if outcome_kind == "evacuated" else "失利"),
		p_after, p_before, e_after, e_before,
		" · " + "，".join(extras) if not extras.is_empty() else ""
	]
	next.last_battle_summary = {
		"title": str(eng.title),
		"outcome": outcome_kind,
		"player_before": p_before,
		"player_after": p_after,
		"carried_new": carried_new_count,
		"overflow_refund": overflow_refund,
		"funds_returned": funds_returned,
		"lost_facilities": lost_facilities,
		"enemy_before": e_before,
		"enemy_after": e_after,
		"avg_hp": Rules.average_hp(surviving_members),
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
		if not legion.units.is_empty():
			legion.node = fallback
			legion.last_safe_node = fallback
		next.turn_events.append("%s 撤离至 %s。%s" % [str(legion.name), WorldMap.node_name(fallback), summary])
		return

	if outcome == "victory":
		var total_bounty := 0
		for ef: Dictionary in next.enemy_forces:
			if str(ef.id) in eng.enemy_ids:
				var b_amt := int(ef.get("bounty_funds", 0))
				if b_amt > 0:
					total_bounty += b_amt
					ef.bounty_funds = 0
				if str(ef.get("faction", "enemy")) == WorldMap.FACTION_FUTURETECH:
					# 未来公司骚扰军团被击溃即全数清剿
					ef.units = []
				elif not ef.units.is_empty():
					var retreat_to := _enemy_retreat_node(next, nid)
					ef.node = retreat_to
					ef.last_seen_node = retreat_to
					ef.last_seen_turn = int(next.turn)
					if str(ef.role) == "切补给":
						ef.sabotage_cooldown_until = int(next.turn) + 2
		var was_enemy_base := str(next.nodes[nid].get("owner", "")) == "enemy" and WorldMap.enemy_site_tier(nid) in ["camp", "forward_base", "hq"]
		next.nodes[nid].owner = "ally"
		next.nodes[nid].recon_turn = int(next.turn)
		var bonus_note := _claim_wild_loot(next, nid)
		var ae_v := Rules.armory_effects()
		var kill_bounty := int(ae_v.get("kill_bounty_per_unit", 0))
		if kill_bounty > 0 and _has_any_facility(next, "repair_bay"):
			var killed_est := maxi(1, int(last_auto_resolve_result.get("enemy_lost", int(next.last_battle_summary.get("enemy_before", 0)) - int(next.last_battle_summary.get("enemy_after", 0)))))
			var salvage := killed_est * kill_bounty
			next.funds = int(next.funds) + salvage
			bonus_note += " 战地回收废铁 +$%d！" % salvage
		if was_enemy_base:
			var hero_loot := 0
			for u: Dictionary in legion.get("units", []):
				var uid := str(u.get("id", ""))
				if uid in ["TANY", "BORIS"] and MetaProgress.is_warzone_unit_mod_active(uid):
					hero_loot = maxi(hero_loot, int(Armory.unit_profile(uid).get("effects", {}).get("base_loot_bonus", 0)))
			if hero_loot > 0:
				next.funds = int(next.funds) + hero_loot
				bonus_note += " 英雄斩首破营掠夺 +$%d！" % hero_loot
		if total_bounty > 0:
			var bounty_amt := int(round(float(total_bounty) * float(Rules.tech_mods().get("loot_bounty_mult", 1.0))))
			next.funds = int(next.funds) + bounty_amt
			bonus_note += " 击溃未来公司白军获悬赏 +$%d！" % bounty_amt
		if not legion.units.is_empty():
			if bool(next.nodes[nid].get("bridge_broken", false)):
				next.turn_events.append("%s 夺回断桥 %s 控制权！随后可立即抢修桥梁。%s%s" % [str(legion.name), WorldMap.node_name(nid), summary, bonus_note])
			else:
				if str(legion.node) != nid:
					legion.last_safe_node = str(legion.node)
					legion.node = nid
				next.turn_events.append("%s 攻占/守住 %s！%s%s" % [str(legion.name), WorldMap.node_name(nid), summary, bonus_note])
	elif outcome == "evacuated":
		if not legion.units.is_empty():
			legion.node = fallback
		if bool(eng.get("sabotage_bridge", false)) and WorldMap.node(nid).get("bridge", false):
			next.nodes[nid].owner = "enemy"
			next.nodes[nid].bridge_broken = true
			next.turn_events.append("%s 撤离至 %s；敌军炸毁 %s！%s" % [str(legion.name), WorldMap.node_name(fallback), WorldMap.node_name(nid), summary])
		else:
			next.turn_events.append("%s 战术撤离至 %s，保全残存主力。%s" % [str(legion.name), WorldMap.node_name(fallback), summary])
	else:
		if not legion.units.is_empty():
			legion.node = fallback
		if kind == "defend_bridge":
			next.nodes[nid].owner = "enemy"
			next.nodes[nid].mine_refineries = 0
			next.nodes[nid].harvesters = 0
			# 基地失守时，若为 MCV 基地则 MCV 紧急损毁/失陷；留守固定设施与防御工事一并失陷清空
			if str(next.nodes[nid].get("base_kind", "")) == "mcv":
				var mid := str(next.nodes[nid].get("mcv_id", ""))
				var mcv := get_mcv(mid, next)
				if not mcv.is_empty():
					mcv.alive = false
					mcv.deployed = false
				next.nodes[nid].base_kind = ""
				next.nodes[nid].mcv_id = ""
			next.nodes[nid].facilities = []
			next.nodes[nid].defense_slots = {}
			next.nodes[nid].defense_placements = []
			if bool(eng.get("sabotage_bridge", false)) and WorldMap.node(nid).get("bridge", false):
				next.nodes[nid].bridge_broken = true
				next.turn_events.append("%s 防守 %s 失利！敌军攻占并炸毁大桥！%s" % [str(legion.name), WorldMap.node_name(nid), summary])
			else:
				next.turn_events.append("%s 防守 %s 失利，退回 %s。%s" % [str(legion.name), WorldMap.node_name(nid), WorldMap.node_name(fallback), summary])
		else:
			next.turn_events.append("%s 进攻 %s 受挫，退回 %s。%s" % [str(legion.name), WorldMap.node_name(nid), WorldMap.node_name(fallback), summary])

func _finalize_engagement_step(next: Dictionary) -> bool:
	# 清理已结算的临时阵地守备连（不占长期主力编制）
	var active_garrisons: Dictionary = {}
	for eng: Dictionary in next.engagements:
		if not bool(eng.get("resolved", false)):
			active_garrisons[str(eng.get("legion_id", ""))] = true
	var kept_legions: Array = []
	for leg: Dictionary in next.get("player_legions", []):
		if bool(leg.get("temp_garrison", false)) and not active_garrisons.has(str(leg.get("id", ""))):
			continue
		kept_legions.append(leg)
	next.player_legions = kept_legions

	for eng: Dictionary in next.engagements:
		if not bool(eng.get("resolved", false)):
			next.phase = "engagements"
			return commit(next)
	next.engagements = []
	if bool(next.get("enemy_phase_pending", false)):
		return _finish_turn(next)
	next.phase = "active"
	_refresh_reports(next, next.turn_events.slice(maxi(0, next.turn_events.size() - 3)))
	return commit(next)

## ==================== 结束本回合：维修厂回血 → 敌军 AI 行动 → 净收支与新回合 ====================

func end_turn() -> bool:
	if str(state.get("phase", "")) != "active":
		error = "请先解决当前交战再结束回合"
		return false
	var next := state.duplicate(true)
	next.turn_events = []
	next.enemy_phase_pending = true

	# 1) 维修厂自动回血光环（免费恢复 35% + 科技树 + 纳米大修改装）
	var sup := Rules.compute_supply(next)
	var ae := Rules.armory_effects()
	var heal_ratio := WorldMap.REPAIR_BAY_HEAL_RATIO + float(Rules.tech_mods().get("repair_bay_heal_bonus", 0.0)) + float(ae.get("repair_heal_extra", 0.0))
	for leg: Dictionary in next.player_legions:
		if leg.units.is_empty():
			continue
		var nid := str(leg.node)
		if str(sup.status.get(nid, "cut")) != "cut" and Rules.node_in_facility_aura(next, nid, "repair_bay"):
			if Rules.damaged_units(leg.units) > 0:
				for u: Dictionary in leg.units:
					u.hp = clampf(float(u.hp) + heal_ratio, 0.1, 1.0)
				next.turn_events.append("维修厂光环自动修复 %s（耐久升至 %d%%）。" % [str(leg.name), int(round(Rules.average_hp(leg.units) * 100.0))])

	# 1b) 防塔阵「远程要塞炮击网」改装：每回合末自动炮击相邻 1 跳敌军（-12% 耐久）
	if bool(ae.get("auto_bombard_adjacent", false)):
		var bombarded := 0
		for row_b: Dictionary in WorldMap.all_nodes():
			var bnid := str(row_b.id)
			if str(next.nodes.get(bnid, {}).get("owner", "")) != "ally":
				continue
			if not ("defense" in Rules.node_facilities(next, bnid)):
				continue
			for nb: String in WorldMap.neighbors(bnid):
				for ef: Dictionary in next.enemy_forces:
					if str(ef.node) == nb and not ef.units.is_empty():
						for eu: Dictionary in ef.units:
							eu.hp = clampf(float(eu.get("hp", 1.0)) - 0.12, 0.12, 1.0)
						bombarded += 1
		if bombarded > 0:
			next.turn_events.append("【远程要塞炮击网】防塔阵对相邻 %d 支敌军发动自动炮击消耗（-12%% 耐久）！" % bombarded)

	# 2) 敌军 AI 回合行动
	var enemy_actions := Rules.plan_enemy_turn(next)
	var defense_engagements: Array = []
	var intel := Rules.compute_intel(next)

	for act: Dictionary in enemy_actions:
		var ef := _find_enemy(next, str(act.force_id))
		if ef.is_empty() or ef.units.is_empty():
			continue
		var from_n := str(act.from)
		var to_n := str(act.to)
		var sabotage := bool(act.get("sabotage_bridge", false))
		ef.intent_node = to_n
		if to_n == from_n and not sabotage:
			continue

		var defenders := _player_legions_at(next, to_n)
		var def_count := Rules.node_defense_count(next, to_n)
		if str(next.nodes[to_n].owner) == "ally" and (not defenders.is_empty() or def_count > 0):
			var def_leg: Dictionary
			var is_garrison := false
			if not defenders.is_empty():
				def_leg = defenders[0]
			else:
				# 玩家提前修筑了防御站位，无主力驻守时自动由「阵地守备连 + 全部预建站位防御塔」迎击突发防守战！
				is_garrison = true
				var g_inf := "E2" if str(next.country) == WorldMap.FACTION_SOVIET else "E1"
				var g_hinf := "FLAKT" if str(next.country) == WorldMap.FACTION_SOVIET else "GGI"
				var g_id := "garrison_%d" % int(next.next_uid)
				next.next_uid = int(next.next_uid) + 1
				def_leg = {
					"id": g_id, "name": "%s 阵地守备连" % WorldMap.node_name(to_n), "short": "守备",
					"role": "临时阵地守军", "node": to_n, "last_safe_node": to_n,
					"ap": 0, "max_ap": 1, "fortified": true, "temp_garrison": true,
					"units": [
						{"uid": g_id + "_1", "id": g_hinf, "hp": 1.0, "rank": 0, "xp": 0.0},
						{"uid": g_id + "_2", "id": g_inf, "hp": 1.0, "rank": 0, "xp": 0.0},
						{"uid": g_id + "_3", "id": g_inf, "hp": 1.0, "rank": 0, "xp": 0.0}
					]
				}
				next.player_legions.append(def_leg)
			var eng_id := "def_t%d_%s_%d" % [int(next.turn), str(ef.id), int(next.next_uid)]
			next.next_uid = int(next.next_uid) + 1
			var def_sup := str(sup.status.get(to_n, "cut"))
			var has_base := Rules.node_has_base(next, to_n)
			var to_facs := Rules.node_facilities(next, to_n)
			var has_prod := ("war_factory" in to_facs) or ("barracks" in to_facs) or ("shipyard" in to_facs)
			defense_engagements.append({
				"id": eng_id,
				"kind": "defend_bridge",
				"node": to_n,
				"from_node": to_n,
				"legion_id": str(def_leg.id),
				"enemy_ids": [str(ef.id)],
				"supply_status": def_sup,
				"fallback_node": evacuation_destination(str(def_leg.id), next),
				"sabotage_bridge": sabotage,
				"has_base": has_base,
				"has_production": has_prod,
				"has_mobile_mcv": false,
				"mobile_mcv_id": "",
				"is_garrison_defense": is_garrison,
				"rts_budget": 0 if (def_sup == "cut" or (not has_base and not has_prod)) else mini(int(next.funds), 800),
				"title": ("突发阵地坚守战：%s" if is_garrison else ("基地防卫：%s" if has_base else ("守桥解围：%s" if sabotage else "防御反击：%s"))) % WorldMap.node_name(to_n),
				"resolved": false,
				"outcome": "",
				"summary": ""
			})
			ef.node = to_n
		else:
			ef.node = to_n
			if intel.confirmed_nodes.has(to_n):
				ef.last_seen_node = to_n
				ef.last_seen_turn = int(next.turn)
			if str(next.nodes[to_n].owner) == "ally":
				var lost_mr := Rules.node_mine_refineries(next, to_n)
				next.nodes[to_n].owner = "enemy"
				next.nodes[to_n].mine_refineries = 0
				if lost_mr > 0:
					next.turn_events.append("警报：%s 遭敌占领，%d 座矿区矿场被摧毁！" % [WorldMap.node_name(to_n), lost_mr])
				# 无军团驻守的己方 MCV 基地被偷袭：自动紧急打包撤回最近安全节点（保住体验不莫名瞬间蒸发）
				if str(next.nodes[to_n].get("base_kind", "")) == "mcv":
					var mid := str(next.nodes[to_n].get("mcv_id", ""))
					var mcv := get_mcv(mid, next)
					next.nodes[to_n].base_kind = ""
					next.nodes[to_n].mcv_id = ""
					next.nodes[to_n].facilities = []
					next.nodes[to_n].harvesters = 0
					if not mcv.is_empty():
						mcv.deployed = false
						mcv.node = "west_hq"
						next.turn_events.append("警报：%s 遭敌偷袭失守，%s 紧急打包撤回霜港！" % [WorldMap.node_name(to_n), str(mcv.name)])
				elif not Rules.node_facilities(next, to_n).is_empty():
					next.nodes[to_n].facilities = []
					next.nodes[to_n].harvesters = 0
					next.turn_events.append("警报：%s 失守，留守固定设施与采矿车已被敌军摧毁！" % WorldMap.node_name(to_n))
				if sabotage and WorldMap.node(to_n).get("bridge", false):
					next.nodes[to_n].bridge_broken = true
					ef.sabotage_cooldown_until = int(next.turn) + 2
					next.turn_events.append("紧急警报：敌「%s」乘虚突袭并炸毁 %s！跨河补给线中断！" % [str(ef.name), WorldMap.node_name(to_n)])
				else:
					next.turn_events.append("敌军「%s」夺占了防守空虚的 %s。" % [str(ef.name), WorldMap.node_name(to_n)])

	if not defense_engagements.is_empty():
		next.engagements = defense_engagements
		next.phase = "engagements"
		return commit(next)

	return _finish_turn(next)

func _finish_turn(next: Dictionary) -> bool:
	next.enemy_phase_pending = false
	var sup := Rules.compute_supply(next)

	# 1) 检查胜利/失败
	var east_hq_ally := str(next.nodes.east_hq.owner) == "ally"
	var east_hq_supplied := east_hq_ally and str(sup.status.get("east_hq", "cut")) != "cut"
	if east_hq_supplied:
		next.east_hq_hold_turns = int(next.get("east_hq_hold_turns", 0)) + 1
	else:
		next.east_hq_hold_turns = 0

	var any_player_alive := false
	for leg: Dictionary in next.player_legions:
		if not leg.units.is_empty():
			any_player_alive = true
			break

	if int(next.east_hq_hold_turns) >= 2:
		next.phase = "victory"
		_refresh_reports(next, ["战区大捷！北陆联军夺占「铁幕战区司令部」并在补给连通下成功坚守，卡斯蒂尔走廊战役胜利！"])
		return commit(next)
	if not any_player_alive or str(next.nodes.west_hq.owner) != "ally":
		next.phase = "defeat"
		_refresh_reports(next, ["战区失利：北陆联军主力失陷或霜港总指挥部沦陷。"])
		return commit(next)
	if int(next.turn) >= int(next.max_turns):
		if east_hq_supplied:
			next.phase = "victory"
			_refresh_reports(next, ["战区胜利！我军在最终回合稳固占领并接通了「铁幕战区司令部」！"])
		else:
			next.phase = "defeat"
			_refresh_reports(next, ["回合耗尽：未能在 %d 回合内夺占并稳固铁幕战区司令部。" % int(next.max_turns)])
		return commit(next)

	# 2) 推进新回合：结算单货币净收支、工业厂国库利息、战略能量与冷却、回满 AP
	var inc := Rules.compute_income(next, sup)
	var ae := Rules.armory_effects()
	var interest_funds := 0
	var int_rate := float(ae.get("treasury_interest_rate", 0.0))
	if int_rate > 0.0 and _has_any_facility(next, "ore_purifier"):
		interest_funds = mini(650, int(round(float(next.funds) * int_rate)))
	next.funds = maxi(0, int(next.funds) + int(inc.funds) + interest_funds)
	next.turn = int(next.turn) + 1
	next.phase = "active"
	next.engagements = []

	# 战略指令能量回复与冷却递减
	var emax := Rules.strategic_energy_max(next)
	next.command_energy_max = emax
	next.command_energy = mini(emax, int(next.get("command_energy", 0)) + Rules.strategic_energy_regen(next))
	var cds: Dictionary = next.get("power_cooldowns", {})
	for pk in cds.keys():
		var left := maxi(0, int(cds[pk]) - 1)
		if left <= 0:
			cds.erase(pk)
		else:
			cds[pk] = left
	next.power_cooldowns = cds

	# 作战实验室「黑科技蓝图解析」：每 N 回合自动解锁 1 张未获得的特色蓝图
	var bp_int := int(ae.get("auto_blueprint_interval", 0))
	if bp_int > 0 and int(next.turn) % bp_int == 0 and _has_any_facility(next, "tech_lab"):
		var auto_bp := _unlock_next_special_blueprint(next, false)
		if not auto_bp.is_empty():
			next.turn_events.append("【作战实验室解析】" + auto_bp.strip_edges())

	for leg: Dictionary in next.player_legions:
		var lmax := Rules.legion_max_ap(bool(leg.get("is_reinforcement", false)))
		leg.max_ap = lmax
		leg.ap = lmax
		leg.fortified = false
		var lbuffs: Dictionary = leg.get("buffs", {})
		for bk in lbuffs.keys():
			var rem := int(lbuffs[bk]) - 1
			if rem <= 0:
				lbuffs.erase(bk)
			else:
				lbuffs[bk] = rem
		leg.buffs = lbuffs
	for mcv: Dictionary in next.player_mcvs:
		if bool(mcv.get("alive", true)):
			mcv.ap = int(mcv.get("max_ap", WorldMap.MCV_AP_MAX))
	for nid in next.nodes:
		var kind := str(WorldMap.node(str(nid)).get("kind", ""))
		next.nodes[nid].fortified = kind in ["fortress", "hq"]

	var next_enemy_plan := Rules.plan_enemy_turn(next)
	for act: Dictionary in next_enemy_plan:
		var ef := _find_enemy(next, str(act.force_id))
		if not ef.is_empty():
			ef.intent_node = str(act.to)

	# 3) 随机「未来公司（亮白色军队）」从野区/边疆出没骚扰！
	var raid_note := _maybe_spawn_futuretech_raid(next)

	var notes: Array = next.turn_events.duplicate()
	if not raid_note.is_empty():
		notes.append(raid_note)
	var mr_funds := int(inc.get("mine_refinery_funds", 0))
	var mr_note := "（含矿区矿场 +$%d）" % mr_funds if mr_funds > 0 else ""
	var int_note := "，国库利息 +$%d" % interest_funds if interest_funds > 0 else ""
	notes.append("第 %d 回合财政结算：领地税 +$%d，铁路红利 +$%d，采矿总计 +$%d%s%s，军团维护 -$%d%s，净入账 %s$%d；战略能量 %d/%d⚡。" % [
		int(next.turn), int(inc.get("territory_funds", 0)), int(inc.get("rail_bonus_funds", 0)),
		int(inc.get("mining_funds", 0)), mr_note, int_note, int(inc.upkeep_funds),
		"（维修厂省$%d）" % int(inc.get("upkeep_saved", 0)) if int(inc.get("upkeep_saved", 0)) > 0 else "",
		"+" if int(inc.funds) + interest_funds >= 0 else "", int(inc.funds) + interest_funds,
		int(next.command_energy), int(next.command_energy_max)
	])
	if east_hq_supplied:
		notes.append("胜利倒计时：已夺占并接通铁幕司令部！再守住 1 回合即可赢得战区胜利！")
	_refresh_reports(next, notes)
	return commit(next)

func _claim_wild_loot(next: Dictionary, nid: String) -> String:
	var note := ""
	var nd := WorldMap.node(nid)
	var kind := str(nd.get("kind", ""))
	if WorldMap.is_wild_node(nid):
		var ns: Dictionary = next.nodes.get(nid, {})
		if not bool(ns.get("wild_looted", false)):
			ns.wild_looted = true
			var loot := int(round(float(WorldMap.wild_loot_funds(nid)) * float(Rules.tech_mods().get("loot_bounty_mult", 1.0))))
			if loot > 0:
				next.funds = int(next.funds) + loot
				note += " 搜刮野区宝箱获军费 +$%d！" % loot
			if kind in ["wild_ruin", "wild_vault"]:
				note += _unlock_next_special_blueprint(next, kind == "wild_vault")
	elif kind == "fortress":
		var ns2: Dictionary = next.nodes.get(nid, {})
		if not bool(ns2.get("wild_looted", false)):
			ns2.wild_looted = true
			note += _unlock_next_special_blueprint(next, false)
	return note

func _unlock_next_special_blueprint(next: Dictionary, prefer_vault: bool) -> String:
	var unlocked: Array = next.get("unlocked_specials", [])
	var pool: Array = []
	for sp: Dictionary in WorldMap.SPECIAL_RECRUIT_CATALOG:
		var uid := str(sp.id)
		if uid in unlocked:
			continue
		if prefer_vault and str(sp.get("origin", "")).contains("未来金库"):
			pool.append(sp)
	if pool.is_empty():
		for sp: Dictionary in WorldMap.SPECIAL_RECRUIT_CATALOG:
			if not (str(sp.id) in unlocked):
				pool.append(sp)
	if pool.is_empty():
		return ""
	var picked: Dictionary = pool[0]
	var pid := str(picked.id)
	unlocked.append(pid)
	next.unlocked_specials = unlocked
	return " 发现特殊特色蓝图【%s（%s）】，在「%s」覆盖范围内即可招募！" % [
		WorldMap.unit_name(pid), str(picked.role), WorldMap.facility_name(str(picked.req_tech))
	]

func _maybe_spawn_futuretech_raid(next: Dictionary) -> String:
	var turn := int(next.get("turn", 1))
	if turn < 2:
		return ""
	var active_raids := 0
	for ef: Dictionary in next.get("enemy_forces", []):
		if not ef.get("units", []).is_empty() and str(ef.get("faction", "")) == WorldMap.FACTION_FUTURETECH and bool(ef.get("mobile_raid", false)):
			active_raids += 1
	if active_raids >= WorldMap.FUTURETECH_MAX_ACTIVE_RAIDS:
		return ""
	var rng := RandomNumberGenerator.new()
	rng.seed = int(next.get("seed", 1)) + turn * 7919 + active_raids * 131
	# 第 2 回合保底触发首次未来公司骚扰，之后每回合约 55% 概率触发
	if turn > 2 and rng.randf() > 0.55:
		return ""

	# 在距离己方据点 2 跳左右的野区/非己方空节点刷新未来公司亮白军团
	var nodes_state: Dictionary = next.get("nodes", {})
	var ally_nodes: Array[String] = []
	for row: Dictionary in WorldMap.all_nodes():
		var nid := str(row.id)
		if str(nodes_state.get(nid, {}).get("owner", "")) == "ally":
			ally_nodes.append(nid)
	if ally_nodes.is_empty():
		return ""

	var ring1: Dictionary = {}
	var ring2: Array[String] = []
	for a: String in ally_nodes:
		for nb: String in WorldMap.neighbors(a):
			ring1[nb] = true
	for r1 in ring1:
		for nb2: String in WorldMap.neighbors(str(r1)):
			if str(nodes_state.get(nb2, {}).get("owner", "")) != "ally" and not ring1.has(nb2):
				if _enemies_at(next, nb2).is_empty() and nb2 not in ring2:
					ring2.append(nb2)
	var wild_ring2: Array[String] = []
	for c: String in ring2:
		if WorldMap.is_wild_node(c):
			wild_ring2.append(c)
	var pool: Array[String] = wild_ring2 if not wild_ring2.is_empty() else ring2
	if pool.is_empty():
		return ""
	var spawn_node: String = pool[rng.randi_range(0, pool.size() - 1)]
	var target_node: String = ally_nodes[rng.randi_range(0, ally_nodes.size() - 1)]
	var raid_num := int(next.get("futuretech_raids_spawned", 0)) + 1
	next.futuretech_raids_spawned = raid_num
	var raid := WorldMap.make_futuretech_raid_force(raid_num, spawn_node, target_node, turn, rng)
	# 首次出没即让侦察系统标出其跃迁信号，便于玩家察觉与拦截
	raid.last_seen_node = spawn_node
	raid.last_seen_turn = turn
	next.nodes[spawn_node].explored = true
	next.enemy_forces.append(raid)
	return "【未来公司骚扰】亮白色「%s」（%d 编队）自野区 %s 跃迁出没！击溃可获悬赏 +$%d！" % [
		str(raid.name), raid.units.size(), WorldMap.node_name(spawn_node), int(raid.bounty_funds)
	]

func _refresh_reports(next: Dictionary, event_lines: Array) -> void:
	var sup := Rules.compute_supply(next)
	var intel := Rules.compute_intel(next)
	var reports: Array = []

	for lid: String in sup.cut_legions:
		var leg := get_legion(lid, next)
		var nid := str(leg.node)
		reports.append({
			"kind": "supply_cut",
			"node": nid,
			"text": "【断供告警】%s 位于 %s：%s。可在前线展开 MCV 重建补给源、抢修断桥或撤离！" % [
				str(leg.name), WorldMap.node_name(nid), str(sup.reasons.get(nid, "补给中断"))
			]
		})

	for th: Dictionary in intel.threats:
		reports.append({
			"kind": "threat",
			"node": str(th.node),
			"text": "【%s】%s" % ["确认预警" if bool(th.confirmed) else "估计预警", str(th.reason)]
		})

	for line in event_lines:
		reports.append({"kind": "event", "node": "", "text": str(line)})

	for entry: Dictionary in intel.enemies:
		if bool(entry.confirmed):
			var intent_txt := "，动向→" + WorldMap.node_name(str(entry.intent_node)) if not str(entry.intent_node).is_empty() and str(entry.intent_node) != str(entry.node) else "（驻防警戒）"
			reports.append({
				"kind": "intel",
				"node": str(entry.node),
				"text": "【确认情报】%s：%s（%d 编队，均血 %d%%）%s" % [
					WorldMap.node_name(str(entry.node)), str(entry.name),
					int(entry.unit_count), int(round(float(entry.avg_hp) * 100.0)), intent_txt
				]
			})
		else:
			reports.append({
				"kind": "intel",
				"node": str(entry.node),
				"text": "【估计情报】%s 附近（第 %d 回合末次目击）：约 %s（%s）" % [
					WorldMap.node_name(str(entry.node)), int(entry.last_seen_turn),
					str(entry.estimated_range), str(entry.name)
				]
			})
	next.reports = reports

func _enemies_at(s: Dictionary, node_id: String) -> Array:
	var result: Array = []
	for ef: Dictionary in s.get("enemy_forces", []):
		if str(ef.node) == node_id and not ef.units.is_empty():
			result.append(ef)
	return result

func _player_legions_at(s: Dictionary, node_id: String) -> Array:
	var result: Array = []
	for leg: Dictionary in s.get("player_legions", []):
		if str(leg.node) == node_id and not leg.units.is_empty():
			result.append(leg)
	return result

func _find_enemy(s: Dictionary, force_id: String) -> Dictionary:
	for ef: Dictionary in s.get("enemy_forces", []):
		if str(ef.id) == force_id:
			return ef
	return {}

func _enemy_retreat_node(s: Dictionary, from_node: String) -> String:
	for nb: String in WorldMap.neighbors(from_node):
		var ns: Dictionary = s.nodes.get(nb, {})
		if str(ns.get("owner", "")) == "enemy" and not bool(ns.get("bridge_broken", false)):
			return nb
	return "east_hq"

## ==================== V5 实时活沙盘（RTwP）与严格黑幕核心 API ====================

func is_realtime_mode(source: Dictionary = {}) -> bool:
	var s := state if source.is_empty() else source
	return bool(s.get("realtime_mode", true))

func set_realtime_mode(enabled: bool) -> void:
	if state.is_empty():
		return
	RealtimeSim.ensure_fields(state)
	state["realtime_mode"] = enabled
	state["strict_shroud"] = enabled
	state_changed.emit()

func set_time_scale(scale: float) -> void:
	if state.is_empty():
		return
	RealtimeSim.ensure_fields(state)
	var clamped := clampf(scale, 0.0, 4.0)
	if clamped <= 0.01:
		state["rt_paused"] = true
	else:
		state["rt_paused"] = false
		state["rt_time_scale"] = clamped
	realtime_ticked.emit({"time_scale_changed": true})

func toggle_pause() -> bool:
	if state.is_empty():
		return true
	RealtimeSim.ensure_fields(state)
	if not (state.get("rt_pending_boon", {}) as Dictionary).is_empty():
		state["rt_paused"] = true
		return true
	state["rt_paused"] = not bool(state.get("rt_paused", false))
	realtime_ticked.emit({"time_scale_changed": true})
	return bool(state.get("rt_paused", false))

func set_paused(paused: bool) -> void:
	if state.is_empty():
		return
	RealtimeSim.ensure_fields(state)
	state["rt_paused"] = paused
	realtime_ticked.emit({"time_scale_changed": true})

func tick_realtime(dt: float) -> Dictionary:
	if state.is_empty() or not is_realtime_mode():
		return {}
	if str(state.get("phase", "")) != "active":
		return {}
	var rep := RealtimeSim.step(state, dt)
	if bool(rep.get("intel_dirty", false)):
		_update_exploration_fog(state)
	var structural := bool(rep.get("structural_dirty", false)) or bool(rep.get("auto_paused", false))
	if not disable_realtime_autosave:
		_rt_autosave_accum += maxf(0.0, dt)
		if _rt_autosave_accum >= RealtimeSim.AUTO_SAVE_INTERVAL or bool(rep.get("auto_paused", false)) or str(state.get("phase", "")) != "active":
			_rt_autosave_accum = 0.0
			_save_state_silently()
	if structural:
		state_changed.emit()
	realtime_ticked.emit(rep)
	return rep

func _save_state_silently() -> void:
	if state.is_empty() or not _valid_state(state):
		return
	var payload := var_to_bytes(state)
	var tmp := SAVE_FILE + ".tmp"
	var file := FileAccess.open(tmp, FileAccess.WRITE)
	if file == null:
		return
	file.store_var({"version": SAVE_VERSION, "sha": BattleSaves.digest(payload), "payload": payload})
	file.flush()
	var write_err := file.get_error()
	file.close()
	if write_err == OK:
		if FileAccess.file_exists(SAVE_FILE):
			DirAccess.copy_absolute(SAVE_FILE, SAVE_FILE + ".bak")
		DirAccess.rename_absolute(tmp, SAVE_FILE)

func order_realtime_march(actor_kind: String, actor_id: String, target_node: String) -> Dictionary:
	if state.is_empty():
		return {"ok": false, "reason": "战区尚未开局"}
	var res := RealtimeSim.order_march(state, actor_kind, actor_id, target_node)
	if not bool(res.get("ok", false)):
		error = str(res.get("reason", "无法下达行军指令"))
		return res
	error = ""
	if not disable_realtime_autosave:
		_save_state_silently()
	state_changed.emit()
	return res

func can_queue_realtime_build(kind: String, node_id: String, item_id: String, count: int = 1, target_legion_id: String = "") -> Dictionary:
	if state.is_empty():
		return {"ok": false, "reason": "战区尚未开局"}
	return RealtimeSim.can_queue_build(state, kind, node_id, item_id, count, target_legion_id)

func queue_realtime_build(kind: String, node_id: String, item_id: String, count: int = 1, target_legion_id: String = "") -> Dictionary:
	if state.is_empty():
		return {"ok": false, "reason": "战区尚未开局"}
	var res := RealtimeSim.queue_build(state, kind, node_id, item_id, count, target_legion_id)
	if not bool(res.get("ok", false)):
		error = str(res.get("reason", "无法建造"))
		return res
	error = ""
	if not disable_realtime_autosave:
		_save_state_silently()
	state_changed.emit()
	return res

func pick_realtime_boon(choice_idx: int) -> Dictionary:
	if state.is_empty():
		return {"ok": false, "reason": "战区尚未开局"}
	var res := RealtimeSim.apply_boon_choice(state, choice_idx)
	if not bool(res.get("ok", false)):
		error = str(res.get("reason", "无法领取奖励"))
		return res
	error = ""
	_update_exploration_fog(state)
	if not disable_realtime_autosave:
		_save_state_silently()
	state_changed.emit()
	return res

func toggle_auto_reinforce(legion_id: String) -> bool:
	if state.is_empty():
		return false
	RealtimeSim.ensure_fields(state)
	var ar: Dictionary = state.get("rt_auto_reinforce", {})
	var next_val := not bool(ar.get(legion_id, false))
	ar[legion_id] = next_val
	state["rt_auto_reinforce"] = ar
	state_changed.emit()
	return next_val

func scout_scan_node(node_id: String) -> bool:
	if state.is_empty() or WorldMap.node(node_id).is_empty():
		error = "无效扫描目标"
		return false
	RealtimeSim.ensure_fields(state)
	var cur_e := int(state.get("command_energy", 0))
	if cur_e < 1:
		error = "战略能量不足（需要 1 点能量呼叫侦察机扫描）"
		return false
	state["command_energy"] = cur_e - 1
	var revealed: Dictionary = {}
	Rules._mark_vision_hops(revealed, node_id, 2)
	var nodes_state: Dictionary = state.get("nodes", {})
	for rnid in revealed:
		if nodes_state.has(rnid):
			nodes_state[rnid]["explored"] = true
			nodes_state[rnid]["recon_turn"] = int(state.get("turn", 1))
	var pulses: Array = state.get("rt_scout_pulses", [])
	pulses.append({"norm": WorldMap.node(node_id).get("pos", Vector2(0.5, 0.5)), "radius": 0.125, "ttl": 16.0})
	state["rt_scout_pulses"] = pulses
	_update_exploration_fog(state)
	error = ""
	state_changed.emit()
	return true

## 将大地图正在实时交火的冲突无缝升级为现有红警 RTS 亲自指挥关卡！
func enter_skirmish_rts(skirmish_id: String, budget_override: int = -1) -> bool:
	if state.is_empty():
		error = "战区尚未开局"
		return false
	var sk := RealtimeSim.get_skirmish(state, skirmish_id)
	if sk.is_empty():
		error = "该实时交火已结束"
		return false
	var nid := str(sk.get("node", ""))
	var ally_ids: Array = sk.get("ally_legion_ids", [])
	var enemy_ids: Array = sk.get("enemy_force_ids", [])
	if enemy_ids.is_empty():
		error = "敌军已被歼灭"
		return false

	var next := state.duplicate(true)
	# 移除该 skirmish（避免从 RTS 返回后重复交火）
	var kept_sk: Array = []
	for item: Dictionary in next.get("rt_skirmishes", []):
		if str(item.get("id", "")) != skirmish_id:
			kept_sk.append(item)
	next["rt_skirmishes"] = kept_sk
	next["rt_paused"] = true

	var lead_leg_id := str(ally_ids[0]) if not ally_ids.is_empty() else ""
	var sup_leg_ids: Array = []
	for i in range(1, ally_ids.size()):
		sup_leg_ids.append(str(ally_ids[i]))

	var fallback := "west_hq"
	for nb: String in WorldMap.neighbors(nid):
		if str(next.nodes.get(nb, {}).get("owner", "")) == "ally":
			fallback = nb
			break

	var sup_status := str(Rules.compute_supply(next).status.get(nid, "road"))
	var target_has_base := Rules.node_has_base(next, nid)
	var mob_mcv := mobile_mcv_at(nid, next)
	if mob_mcv.is_empty():
		mob_mcv = mobile_mcv_at(fallback, next)
	var can_spend := (target_has_base or not mob_mcv.is_empty()) and sup_status != "cut"
	var default_budget := mini(int(next.funds), 1200) if can_spend else 0
	var eng_id := "eng_rt_%s_%d" % [nid, int(next.next_uid)]
	next.next_uid = int(next.next_uid) + 1
	var is_def := str(next.nodes.get(nid, {}).get("owner", "")) == "ally"

	var eng := {
		"id": eng_id,
		"kind": "defense" if is_def else "assault",
		"node": nid,
		"from_node": fallback,
		"legion_id": lead_leg_id,
		"support_legion_ids": sup_leg_ids,
		"enemy_ids": enemy_ids.duplicate(),
		"supply_status": sup_status,
		"fallback_node": fallback,
		"bridge_assault": bool(WorldMap.node(nid).get("bridge", false)) and not is_def,
		"has_base": target_has_base,
		"has_mobile_mcv": not mob_mcv.is_empty(),
		"mobile_mcv_id": str(mob_mcv.get("id", "")),
		"is_garrison_defense": lead_leg_id.is_empty() and is_def,
		"rts_budget": budget_override if budget_override >= 0 else default_budget,
		"cancelable": false,
		"ap_spent": 0,
		"prev_fortified": false,
		"chrono_strike": false,
		"title": "亲临前线：%s" % WorldMap.node_name(nid),
		"resolved": false,
		"outcome": "",
		"summary": ""
	}
	next.engagements = [eng]
	next.phase = "engagements"
	if not commit(next):
		return false
	return launch_rts_battle(eng_id, eng.rts_budget)
