extends RefCounted
## 《铁潮：战区指挥》V2 核心战略规则：多源 MCV 补给网络、单货币净收支、运力上限、战前预估与敌方 AI。

const WorldMap = preload("res://scripts/warzone/world_map.gd")
const TechTree = preload("res://scripts/warzone/tech_tree.gd")
const Armory = preload("res://scripts/warzone/armory.gd")

const BASE_MARCH_RANGE := 2
const BASE_MCV_DEFENSE_RANGE := 1
const BASE_PRODUCTION_RANGE := 2
const MAX_REINFORCEMENT_CONVOYS := 6

const MEMBER_TAG := "warzone_member"
const ENEMY_TAG := "warzone_enemy_member"
const UID_TAG := "warzone_uid"
const MCV_TAG := "warzone_mcv_unit"
const PROJECTED_FAC_TAG := "warzone_projected_facility"
const PROJECTED_HQ_TAG := "warzone_projected_hq"
const MINE_REF_TAG := "warzone_mine_refinery"

static func tech_mods() -> Dictionary:
	return MetaProgress.warzone_tech_modifiers()

static func armory_effects() -> Dictionary:
	return MetaProgress.warzone_armory_effects()

static func march_range(actor_kind: String = "legion", is_reinforcement: bool = false, legion_buffs: Dictionary = {}) -> int:
	var m := tech_mods()
	var ae := armory_effects()
	var rng := BASE_MARCH_RANGE + int(m.get("march_range_bonus", 0)) + int(ae.get("march_range_bonus", 0))
	if actor_kind == "mcv":
		rng += int(m.get("mcv_march_bonus", 0))
	elif is_reinforcement:
		rng += int(m.get("reinforcement_march_bonus", 0))
	if int(legion_buffs.get("overclock", 0)) > 0:
		rng += 1
	return clampi(rng, 1, 7)

static func max_legion_units() -> int:
	return WorldMap.MAX_LEGION_UNITS + int(tech_mods().get("max_legion_units_bonus", 0)) * 3

static func max_player_legions() -> int:
	return WorldMap.MAX_PLAYER_LEGIONS + int(tech_mods().get("max_legions_bonus", 0))

static func max_mcvs() -> int:
	return WorldMap.MCV_MAX + int(tech_mods().get("mcv_max_bonus", 0))

static func mcv_range() -> int:
	return BASE_MCV_DEFENSE_RANGE + int(tech_mods().get("mcv_range_bonus", 0))

static func mcv_defense_range() -> int:
	return mcv_range()

static func production_range(fac_id: String = "war_factory") -> int:
	var base_r := int(WorldMap.facility(fac_id).get("range_hops", BASE_PRODUCTION_RANGE))
	if base_r <= 0:
		base_r = BASE_PRODUCTION_RANGE
	var bonus := int(tech_mods().get("tech_hops_bonus", 0))
	if fac_id == "shipyard":
		bonus += int(armory_effects().get("shipyard_range_bonus", 0))
	return base_r + bonus

static func max_harvesters_per_base() -> int:
	return WorldMap.MAX_HARVESTERS_PER_BASE + int(tech_mods().get("max_harvesters_bonus", 0))

static func legion_max_ap(is_reinforcement: bool = false) -> int:
	var m := tech_mods()
	var base := WorldMap.UNIT_AP_MAX + int(m.get("legion_ap_bonus", 0))
	if is_reinforcement:
		base += int(m.get("reinforcement_ap_bonus", 0))
	return base

static func rts_budget_cap() -> int:
	return 5000 + int(tech_mods().get("rts_budget_cap_bonus", 0))

## 战略指令能量上限与每回合回复
static func strategic_energy_max(state: Dictionary) -> int:
	var ae := armory_effects()
	var extra := 0
	var per_pow := int(ae.get("energy_max_per_power", 0))
	if per_pow > 0:
		var nodes_state: Dictionary = state.get("nodes", {})
		for nid in nodes_state:
			if str(nodes_state[nid].get("owner", "")) == "ally" and "power_plant" in node_facilities(state, str(nid)):
				extra += per_pow
	return clampi(4 + extra, 4, 10)

static func strategic_energy_regen(state: Dictionary) -> int:
	var ae := armory_effects()
	var extra := 0
	var per_ref := int(ae.get("energy_regen_bonus", 0))
	if per_ref > 0:
		var nodes_state: Dictionary = state.get("nodes", {})
		var ref_cnt := 0
		for nid in nodes_state:
			if str(nodes_state[nid].get("owner", "")) == "ally" and "refinery" in node_facilities(state, str(nid)):
				ref_cnt += 1
		extra = mini(2, ref_cnt * per_ref)
	return 2 + extra

## 统计部队的前线 / 中坚 / 后排分布
static func formation_breakdown(units: Array) -> Dictionary:
	var front := 0
	var mid := 0
	var rear := 0
	for row: Dictionary in units:
		var line := Armory.unit_line(str(row.get("id", "")))
		match line:
			"front": front += 1
			"rear": rear += 1
			_: mid += 1
	return {"front": front, "mid": mid, "rear": rear, "total": units.size()}

## 查找可与主力军团联合协同参战的友军（位于同节点或与出发点/目标点相邻，用于冲刺 50~60 单位史诗会战！）
static func allied_support_legions(state: Dictionary, target_node: String, primary_legion_id: String, from_node: String = "") -> Array:
	var out: Array = []
	for leg: Dictionary in state.get("player_legions", []):
		var lid := str(leg.get("id", ""))
		if lid == primary_legion_id or leg.get("units", []).is_empty() or bool(leg.get("temp_garrison", false)):
			continue
		var lnode := str(leg.get("node", ""))
		var ok := false
		if lnode == target_node or (not from_node.is_empty() and lnode == from_node):
			ok = true
		elif WorldMap.is_adjacent(lnode, target_node):
			var ns: Dictionary = state.get("nodes", {}).get(lnode, {})
			if not bool(ns.get("bridge_broken", false)):
				ok = true
		if ok:
			out.append(leg)
	return out

static func context() -> Dictionary:
	return BattleRequest.combat_context.get("warzone", {})

static func active() -> bool:
	return not context().is_empty()

static func editor_context() -> Dictionary:
	return BattleRequest.combat_context.get("warzone_defense_editor", {})

static func editor_active() -> bool:
	return not editor_context().is_empty()

static func production_block_reason(side: String) -> String:
	if not active() or side != "ally":
		return ""
	if str(context().get("supply_status", "road")) == "cut":
		return "补给线已切断：无法在前线生产单位，请先突围、展开 MCV 或撤离"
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

## 应急手动整补报价（仅花单一军费；若处于维修厂覆盖圈，每回合末还会免费回血 35%）
static func repair_quote(units: Array, supply_status: String, has_repair_bay: bool = false) -> Dictionary:
	var missing := 0.0
	for row: Dictionary in units:
		missing += maxf(0.0, 1.0 - float(row.get("hp", 1.0)))
	if missing <= 0.01:
		return {"funds": 0, "heal_ratio": 0.0}
	var is_fast := supply_status == "rail" or has_repair_bay
	var heal_ratio := 1.0 if is_fast else 0.65
	var rate := 55.0 if has_repair_bay else (70.0 if supply_status == "rail" else 95.0)
	var mult := float(tech_mods().get("repair_cost_mult", 1.0))
	var funds_cost := maxi(30, ceili(missing * rate * mult))
	return {"funds": funds_cost, "heal_ratio": heal_ratio}

static func node_has_base(state: Dictionary, node_id: String) -> bool:
	var ns: Dictionary = state.get("nodes", {}).get(node_id, {})
	return str(ns.get("owner", "")) == "ally" and str(ns.get("base_kind", "")) in ["hq", "mcv"]

static func node_has_facilities(state: Dictionary, node_id: String) -> bool:
	var ns: Dictionary = state.get("nodes", {}).get(node_id, {})
	return str(ns.get("owner", "")) == "ally" and not node_facilities(state, node_id).is_empty()

static func node_has_war_factory(state: Dictionary, node_id: String) -> bool:
	var ns: Dictionary = state.get("nodes", {}).get(node_id, {})
	return str(ns.get("owner", "")) == "ally" and node_has_facility(state, node_id, "war_factory")

## 判定己方完好节点是否位于任一有效征兵/建造覆盖范围内（MCV 范围 / 战车工厂 / 兵营 / 造船厂建造范围均可直接招募！）
static func node_can_recruit_hub(state: Dictionary, node_id: String) -> bool:
	var ns: Dictionary = state.get("nodes", {}).get(node_id, {})
	if str(ns.get("owner", "")) != "ally" or bool(ns.get("bridge_broken", false)):
		return false
	if node_has_base(state, node_id) or node_has_facility(state, node_id, "war_factory") or node_has_facility(state, node_id, "barracks") or node_has_facility(state, node_id, "shipyard"):
		return true
	if mcv_range() >= 0 and nearest_base_hops(state, node_id, mcv_range()) <= mcv_range():
		return true
	var wf_rng := production_range("war_factory")
	if nearest_tech_hops(state, node_id, "war_factory", wf_rng) <= wf_rng:
		return true
	var bar_rng := production_range("barracks")
	if nearest_tech_hops(state, node_id, "barracks", bar_rng) <= bar_rng:
		return true
	var sy_rng := production_range("shipyard")
	if nearest_tech_hops(state, node_id, "shipyard", sy_rng) <= sy_rng:
		return true
	return false

## 汇总某节点的建造/招募覆盖来源（MCV / 战车工厂 / 前线兵营 / 造船厂）
static func node_recruit_coverage(state: Dictionary, node_id: String) -> Dictionary:
	var mcv_r := mcv_range()
	var wf_r := production_range("war_factory")
	var bar_r := production_range("barracks")
	var sy_r := production_range("shipyard")
	var mcv_h := nearest_base_hops(state, node_id, 12)
	var wf_h := nearest_tech_hops(state, node_id, "war_factory", 12)
	var bar_h := nearest_tech_hops(state, node_id, "barracks", 12)
	var sy_h := nearest_tech_hops(state, node_id, "shipyard", 12)
	return {
		"in_mcv": mcv_h <= mcv_r,
		"mcv_hops": mcv_h,
		"mcv_max": mcv_r,
		"in_war_factory": wf_h <= wf_r,
		"wf_hops": wf_h,
		"wf_max": wf_r,
		"in_barracks": bar_h <= bar_r,
		"bar_hops": bar_h,
		"bar_max": bar_r,
		"in_shipyard": sy_h <= sy_r,
		"sy_hops": sy_h,
		"sy_max": sy_r
	}

## 判定敌方在本场 RTS 中的建筑投影模式（4 级纵深基地体系：前线防线 + 中军军营/车厂 + 后排电厂/大本营）：
## - "army_only"：纯野战军队（来袭防守、撤离战、未来公司白军、野外营地/矿区/桥梁/隘口 → 0 敌方建筑）
## - "camp"：敌方前线军营（敌控铁路枢纽/兵站/机场/雷达站 → 前线防塔 + 敌方兵营 + 电厂，未被摧毁或断电前可有限波次增援！）
## - "forward_base"：敌方重装副大本营（敌控重装要塞 → 前线防塔网 + 中军兵营/战车工厂 + 后排电厂/副建造厂！）
## - "hq"：敌方总司令部大本营（east_hq → 最高规格三层纵深超级大本营）
static func enemy_battle_mode(state: Dictionary, node_id: String, kind: String, enemy_faction: String = "enemy") -> String:
	if kind != "assault":
		return "army_only"
	if enemy_faction == WorldMap.FACTION_FUTURETECH:
		return "army_only"
	var ns: Dictionary = state.get("nodes", {}).get(node_id, {})
	if str(ns.get("owner", "")) != "enemy":
		return "army_only"
	var tier := WorldMap.enemy_site_tier(node_id)
	if tier == "hq":
		return "hq"
	if tier == "forward_base":
		return "forward_base"
	if tier == "camp":
		if bool(ns.get("camp_razed", false)):
			return "army_only"
		return "camp"
	return "army_only"

static func node_facilities(state: Dictionary, node_id: String) -> Array:
	var ns: Dictionary = state.get("nodes", {}).get(node_id, {})
	var raw = ns.get("facilities", [])
	return raw if raw is Array else []

static func node_has_facility(state: Dictionary, node_id: String, fac_id: String) -> bool:
	return fac_id in node_facilities(state, node_id)

static func node_mine_refineries(state: Dictionary, node_id: String) -> int:
	if not WorldMap.is_mine_node(node_id):
		return 0
	var ns: Dictionary = state.get("nodes", {}).get(node_id, {})
	if str(ns.get("owner", "")) != "ally":
		return 0
	return clampi(int(ns.get("mine_refineries", 0)), 0, WorldMap.MINE_REFINERY_MAX)

static func mine_refinery_cost() -> int:
	return int(round(float(WorldMap.MINE_REFINERY_COST) * float(tech_mods().get("facility_cost_mult", 1.0))))

static func node_mine_refinery_income(state: Dictionary, node_id: String) -> int:
	var cnt := node_mine_refineries(state, node_id)
	if cnt <= 0:
		return 0
	var raw := cnt * WorldMap.mine_refinery_income(node_id)
	if "ore_purifier" in node_facilities(state, node_id):
		raw = int(round(float(raw) * 1.30))
	return raw

static func node_in_facility_aura(state: Dictionary, node_id: String, fac_id: String) -> bool:
	var fdef := WorldMap.facility(fac_id)
	var max_hops := maxi(1, int(fdef.get("range_hops", 1)))
	if fac_id == "repair_bay":
		max_hops += int(armory_effects().get("repair_range_bonus", 0))
	return nearest_tech_hops(state, node_id, fac_id, max_hops) <= max_hops

## 判断全战区是否已建成指定科技建筑（雷达 / 作战实验室 / 间谍卫星与复制中心均支持全局覆盖！）
static func global_tech_source_node(state: Dictionary, fac_id: String) -> String:
	if fac_id.is_empty():
		return ""
	var nodes_state: Dictionary = state.get("nodes", {})
	for row: Dictionary in WorldMap.all_nodes():
		var nid := str(row.id)
		var ns: Dictionary = nodes_state.get(nid, {})
		if str(ns.get("owner", "")) != "ally" or bool(ns.get("bridge_broken", false)):
			continue
		if node_has_facility(state, nid, fac_id):
			return nid
	return ""

static func has_global_tech(state: Dictionary, fac_id: String) -> bool:
	return not global_tech_source_node(state, fac_id).is_empty()

## 计算从 node_id 到最近一座拥有 fac_id 的己方已连通基地的最短图跳数（用于车厂/兵营/船厂建造范围与光环距离控制）
static func nearest_tech_hops(state: Dictionary, node_id: String, fac_id: String, max_search: int = 8) -> int:
	if fac_id.is_empty():
		return 0
	var nodes_state: Dictionary = state.get("nodes", {})
	var best := 999
	for row: Dictionary in WorldMap.all_nodes():
		var nid := str(row.id)
		var ns: Dictionary = nodes_state.get(nid, {})
		if str(ns.get("owner", "")) != "ally" or bool(ns.get("bridge_broken", false)):
			continue
		if not node_has_facility(state, nid, fac_id):
			continue
		var d := WorldMap.hop_distance(node_id, nid, max_search)
		if d < best:
			best = d
	return best

## 计算从 node_id 到最近一座己方总指挥部/已展开 MCV 基地的最短图跳数（用于 MCV 布防覆盖范围判定）
static func nearest_base_hops(state: Dictionary, node_id: String, max_search: int = 12) -> int:
	var nodes_state: Dictionary = state.get("nodes", {})
	var best := 999
	for row: Dictionary in WorldMap.all_nodes():
		var nid := str(row.id)
		var ns: Dictionary = nodes_state.get(nid, {})
		if str(ns.get("owner", "")) != "ally" or bool(ns.get("bridge_broken", false)):
			continue
		if not node_has_base(state, nid):
			continue
		var d := WorldMap.hop_distance(node_id, nid, max_search)
		if d < best:
			best = d
	return best

## 统一校验节点是否处于总指挥部 / 已展开 MCV 的覆盖范围内（默认 1 跳，科技树可升级扩大至 2→3 跳！）
static func mcv_coverage_check(state: Dictionary, node_id: String, action_label: String = "建造与布防") -> Dictionary:
	var eff_hops := mcv_range()
	var hops := nearest_base_hops(state, node_id, 12)
	if hops <= eff_hops:
		return {"ok": true, "hops": hops, "max_hops": eff_hops, "reason": ""}
	# 检查覆盖范围内是否有尚未展开的机动 MCV，给出精准提醒
	for mcv: Dictionary in state.get("player_mcvs", []):
		if not bool(mcv.get("alive", true)) or bool(mcv.get("deployed", false)):
			continue
		var md := WorldMap.hop_distance(node_id, str(mcv.get("node", "")), eff_hops)
		if md <= eff_hops:
			return {
				"ok": false, "hops": hops, "max_hops": eff_hops,
				"reason": "附近有未展开的 %s（距 %d 跳）：请先展开 MCV 基地车后再%s！" % [str(mcv.get("short", "MCV")), md, action_label]
			}
	var dist_txt := "暂无基地" if hops >= 999 else "当前距基地 %d 跳" % hops
	return {
		"ok": false, "hops": hops, "max_hops": eff_hops,
		"reason": "超出 MCV %s范围（%s，需 ≤%d 跳）：请将 MCV 开至附近展开，或点击科技树升级生产范围！" % [action_label, dist_txt, eff_hops]
	}

## 校验节点是否处于 MCV / 总指挥部布防覆盖范围内（默认 1 跳，科技树可升级扩大！）
static func mcv_defense_coverage_check(state: Dictionary, node_id: String) -> Dictionary:
	return mcv_coverage_check(state, node_id, "布防")

## 校验矿区节点是否处于总指挥部 / 已展开 MCV 基地的建造覆盖范围内（默认 1 跳，与 MCV 范围同源、可经科技树升级！）
static func mcv_mine_coverage_check(state: Dictionary, node_id: String) -> Dictionary:
	return mcv_coverage_check(state, node_id, "建造")

## 校验节点是否处于 MCV / 总指挥部设施建造覆盖范围内（MCV 范围内就行，不必压在同一格！）
static func mcv_build_coverage_check(state: Dictionary, node_id: String) -> Dictionary:
	return mcv_coverage_check(state, node_id, "建造设施")

## 校验节点是否处于 MCV / 总指挥部野战征兵覆盖范围内（MCV 也可以造军队！）
static func mcv_recruit_coverage_check(state: Dictionary, node_id: String) -> Dictionary:
	return mcv_coverage_check(state, node_id, "招募军队")

## 判断兵种归属的生产设施类型：海军舰船归「造船厂（shipyard）」，步兵系归「前线兵营（barracks）」，载具/重装/空军系归「战车工厂（war_factory）」
static func unit_prod_facility(spec: Dictionary) -> String:
	var uid := str(spec.get("id", ""))
	if str(spec.get("req_tech", "")) == "shipyard" or WorldMap.is_naval_unit(uid):
		return "shipyard"
	if str(spec.get("req_tech", "")) == "barracks":
		return "barracks"
	if uid in ["E1", "GGI", "E2", "FLAKT", "SNIPE", "DESO", "CLEG", "TANY", "BORIS", "JUMPJET", "SHK", "INIT", "BRUTE"]:
		return "barracks"
	return "war_factory"

## 校验某节点是否处于该兵种对应生产来源的建造范围内：
## 1) 车厂 / 兵营 / 船厂各自拥有局部建造范围（默认 2 跳 + 科技树升级，船厂还可叠干船坞改造）；
## 2) 总指挥部 / 已展开 MCV 覆盖范围内（默认 1 跳 + 科技树升级）可直接造陆军/空军（海军舰船必须位于造船厂建造范围内）！
static func unit_production_coverage_check(state: Dictionary, node_id: String, spec: Dictionary) -> Dictionary:
	var prod_fac := unit_prod_facility(spec)
	var base_hops := int(WorldMap.facility(prod_fac).get("range_hops", BASE_PRODUCTION_RANGE))
	var fac_chk := tech_coverage_check(state, node_id, prod_fac, base_hops)
	if fac_chk.ok:
		fac_chk["via"] = "facility"
		return fac_chk
	var fac_name := WorldMap.facility_name(prod_fac)
	var fac_eff := production_range(prod_fac)
	var fh := int(fac_chk.hops)
	var f_txt := "未建" if fh >= 999 else "%d跳" % fh
	if prod_fac == "shipyard":
		return {
			"ok": false,
			"hops": fh,
			"max_hops": fac_eff,
			"global": false,
			"tech_name": fac_name,
			"via": "",
			"reason": "超出「%s」建造范围（现%s，需 ≤%d跳）：请建造造船厂，或点击科技树/干船坞改造升级建造范围！" % [fac_name, f_txt, fac_eff]
		}
	var mcv_chk := mcv_recruit_coverage_check(state, node_id)
	if mcv_chk.ok:
		return {
			"ok": true,
			"hops": int(mcv_chk.hops),
			"max_hops": int(mcv_chk.max_hops),
			"global": false,
			"tech_name": "MCV 基地",
			"via": "mcv",
			"reason": ""
		}
	var mcv_eff := mcv_range()
	var mh := int(mcv_chk.hops)
	var m_txt := "无基地" if mh >= 999 else "%d跳" % mh
	return {
		"ok": false,
		"hops": mini(fh, mh),
		"max_hops": fac_eff,
		"global": false,
		"tech_name": "%s/MCV" % fac_name,
		"via": "",
		"reason": "超出「%s」(≤%d跳，现%s) 与 MCV(≤%d跳，现%s) 建造范围：请前推展开 MCV、建%s或点击科技树升级建造范围！" % [fac_name, fac_eff, f_txt, mcv_eff, m_txt, fac_name]
	}

## 校验某节点是否满足指定建筑的覆盖条件：
## - 科技建筑（空指部/雷达、作战实验室、间谍卫星/复制中心）：全战区全局覆盖（任意己方完好节点建成 1 座即全图生效）！
## - 生产建筑（战车工厂、前线兵营、造船厂）与局部光环建筑：严格按建造/辐射跳数范围判定！
static func tech_coverage_check(state: Dictionary, node_id: String, req_tech: String, req_hops: int) -> Dictionary:
	if req_tech.is_empty():
		return {"ok": true, "hops": 0, "max_hops": req_hops, "global": false, "tech_name": "", "reason": ""}
	var tech_name := WorldMap.facility_name(req_tech)
	if WorldMap.is_global_tech_facility(req_tech):
		var src_node := global_tech_source_node(state, req_tech)
		if not src_node.is_empty():
			var d := nearest_tech_hops(state, node_id, req_tech, 24)
			return {"ok": true, "hops": d, "max_hops": -1, "global": true, "source_node": src_node, "tech_name": tech_name, "reason": ""}
		return {"ok": false, "hops": 999, "max_hops": -1, "global": true, "source_node": "", "tech_name": tech_name, "reason": "尚未建造「%s」（全战区任意基地建成 1 座即可全局覆盖）" % tech_name}
	if req_hops <= 0:
		return {"ok": true, "hops": 0, "max_hops": req_hops, "global": false, "tech_name": tech_name, "reason": ""}
	var eff_hops := production_range(req_tech) if WorldMap.is_production_facility(req_tech) else (req_hops + int(tech_mods().get("tech_hops_bonus", 0)))
	var hops := nearest_tech_hops(state, node_id, req_tech, 12)
	if hops <= eff_hops:
		return {"ok": true, "hops": hops, "max_hops": eff_hops, "global": false, "tech_name": tech_name, "reason": ""}
	if hops >= 999:
		return {"ok": false, "hops": hops, "max_hops": eff_hops, "global": false, "tech_name": tech_name, "reason": "尚未建造「%s」（建造范围 ≤%d 跳）" % [tech_name, eff_hops]}
	return {"ok": false, "hops": hops, "max_hops": eff_hops, "global": false, "tech_name": tech_name, "reason": "超出「%s」建造范围（当前 %d 跳，需 ≤%d 跳；请前推建厂或点击科技树升级建造范围）" % [tech_name, hops, eff_hops]}

## 查找所有补给连通且处于 MCV / 车厂 / 兵营 / 船厂建造范围与全局科技覆盖下的己方安全出兵节点，返回距离 near_node 最近的出兵点
static func nearest_recruit_base(state: Dictionary, near_node: String, req_tech: String, req_hops: int, sup_info: Dictionary = {}, unit_spec: Dictionary = {}) -> Dictionary:
	var sup := sup_info if not sup_info.is_empty() else compute_supply(state)
	var best_node := ""
	var best_dist := 9999
	var best_chk: Dictionary = {}
	var any_hub := ""
	var any_hub_dist := 9999
	var any_hub_chk: Dictionary = {}
	var need_extra_tech := not req_tech.is_empty() and not (req_tech in WorldMap.PRODUCTION_FACILITIES)
	for row: Dictionary in WorldMap.all_nodes():
		var nid := str(row.id)
		if not node_can_recruit_hub(state, nid) or _has_enemy_at(state, nid):
			continue
		if str(sup.status.get(nid, "cut")) == "cut":
			continue
		var d := WorldMap.hop_distance(near_node, nid, 24) if not near_node.is_empty() else 0
		var prod_chk := unit_production_coverage_check(state, nid, unit_spec) if not unit_spec.is_empty() else {"ok": true, "reason": ""}
		var tchk := tech_coverage_check(state, nid, req_tech, req_hops) if need_extra_tech else prod_chk
		var eff_chk := prod_chk if not prod_chk.ok else tchk
		if d < any_hub_dist:
			any_hub_dist = d
			any_hub = nid
			any_hub_chk = eff_chk
		if prod_chk.ok and tchk.ok and d < best_dist:
			best_dist = d
			best_node = nid
			best_chk = tchk
	if not best_node.is_empty():
		return {"ok": true, "base_node": best_node, "distance": best_dist, "tech_check": best_chk}
	if not any_hub.is_empty():
		return {"ok": false, "base_node": any_hub, "distance": any_hub_dist, "tech_check": any_hub_chk, "reason": str(any_hub_chk.get("reason", "尚未处于 MCV / 车厂 / 兵营 / 船厂建造与全局科技范围内"))}
	return {"ok": false, "base_node": "", "distance": 9999, "tech_check": {}, "reason": "暂无补给连通的 MCV、车厂、兵营或船厂建造范围节点可供造兵"}

static func _has_enemy_at(state: Dictionary, node_id: String) -> bool:
	for ef: Dictionary in state.get("enemy_forces", []):
		if str(ef.get("node", "")) == node_id and not ef.get("units", []).is_empty():
			return true
	return false

## 一次 BFS 收集从 from_node 出发、步数 <= max_hops 的全部「单纯安全行军」目标及最短路径 {node_id: Array[String]}
## 严格保证：所有中间途经节点为己方完好无敌节点，终点无敌军、非断桥（跨 2+ 格不隔空闯入未探索黑雾）
static func collect_safe_march_paths(state: Dictionary, from_node: String, max_hops: int, ally_only_target: bool = false) -> Dictionary:
	var paths: Dictionary = {}
	if from_node.is_empty() or max_hops <= 0:
		return paths
	var nodes_state: Dictionary = state.get("nodes", {})
	var from_ns: Dictionary = nodes_state.get(from_node, {})
	if bool(from_ns.get("bridge_broken", false)):
		return paths
	var parent: Dictionary = {from_node: ""}
	var depth: Dictionary = {from_node: 0}
	var q: Array[String] = [from_node]
	while not q.is_empty():
		var cur: String = q.pop_front()
		var d: int = int(depth[cur])
		if d >= max_hops:
			continue
		for nb: String in WorldMap.neighbors(cur):
			if depth.has(nb):
				continue
			var ns: Dictionary = nodes_state.get(nb, {})
			if bool(ns.get("bridge_broken", false)):
				continue
			if _has_enemy_at(state, nb):
				continue
			var owner := str(ns.get("owner", ""))
			var nd := d + 1
			if ally_only_target and owner != "ally":
				continue
			var can_stop := owner == "ally" or (not ally_only_target and (nd == 1 or bool(ns.get("explored", false))))
			if not can_stop:
				continue
			depth[nb] = nd
			parent[nb] = cur
			var p: Array[String] = []
			var walk := nb
			while not walk.is_empty():
				p.push_front(walk)
				walk = str(parent.get(walk, ""))
			paths[nb] = p
			# 仅允许穿过「己方已控制」的无敌安全节点继续跨格延伸，不能借未占领/敌控格做跳板
			if owner == "ally" and nd < max_hops:
				q.append(nb)
	return paths

static func find_safe_march_path(state: Dictionary, from_node: String, target_node: String, max_hops: int, ally_only_target: bool = false) -> Array[String]:
	if from_node == target_node:
		return []
	var all_paths := collect_safe_march_paths(state, from_node, max_hops, ally_only_target)
	var raw = all_paths.get(target_node, [])
	var out: Array[String] = []
	if raw is Array:
		for item in raw:
			out.append(str(item))
	return out

## 读取节点提前修筑的 5 扇区防御站位工事：{zone_id: [bid1, bid2]}
static func node_defense_slots(state: Dictionary, node_id: String) -> Dictionary:
	var ns: Dictionary = state.get("nodes", {}).get(node_id, {})
	var raw = ns.get("defense_slots", {})
	return raw if raw is Dictionary else {}

## 读取节点在真实 RTS 地图上精确选址放置的防御工事：[{uid, bid, x, y, zone, wall_dir}]
static func node_defense_placements(state: Dictionary, node_id: String) -> Array:
	var ns: Dictionary = state.get("nodes", {}).get(node_id, {})
	var raw = ns.get("defense_placements", [])
	return raw if raw is Array else []

static func node_defense_max() -> int:
	return WorldMap.DEFENSE_ZONE_ORDER.size() * WorldMap.MAX_DEFENSES_PER_ZONE + int(tech_mods().get("defense_cap_bonus", 0))

static func node_defense_count(state: Dictionary, node_id: String) -> int:
	var slots := node_defense_slots(state, node_id)
	var total := node_defense_placements(state, node_id).size()
	for z in slots:
		var arr = slots[z]
		if arr is Array:
			total += (arr as Array).size()
	return total

static func node_defense_power(state: Dictionary, node_id: String, country: String) -> float:
	var slots := node_defense_slots(state, node_id)
	var p := 0.0
	for z in slots:
		var arr = slots[z]
		if arr is Array:
			for bid_raw in arr:
				var sp := WorldMap.defense_spec(country, str(bid_raw))
				p += float(sp.get("power", 20.0))
	for row_raw in node_defense_placements(state, node_id):
		if row_raw is Dictionary:
			var sp := WorldMap.defense_spec(country, str((row_raw as Dictionary).get("bid", "")))
			p += float(sp.get("power", 20.0))
	return p * float(tech_mods().get("defense_power_mult", 1.0))

## 合并 5 扇区快捷站位与实景地图精确放置，按扇区汇总建筑 ID（供 3D 沙盘微缩渲染与统计展示）
static func node_defense_zone_summary(state: Dictionary, node_id: String) -> Dictionary:
	var merged: Dictionary = {}
	var slots := node_defense_slots(state, node_id)
	for z in slots:
		var arr = slots[z]
		if arr is Array and not (arr as Array).is_empty():
			merged[str(z)] = (arr as Array).duplicate()
	for row_raw in node_defense_placements(state, node_id):
		if not (row_raw is Dictionary):
			continue
		var row: Dictionary = row_raw
		var z := str(row.get("zone", "front"))
		if not WorldMap.DEFENSE_ZONES.has(z):
			z = "front"
		var bid := str(row.get("bid", ""))
		if bid.is_empty():
			continue
		if not merged.has(z):
			merged[z] = []
		(merged[z] as Array).append(bid)
	return merged

## 根据真实 RTS 地图坐标相对我方基地→敌方方向，自动归类到 5 个战略扇区（front/north/south/center/rear）
static func classify_defense_zone(pos: Vector2, hq_pos: Vector2, enemy_pos: Vector2) -> String:
	var toward := (enemy_pos - hq_pos).normalized()
	if toward.length_squared() < 0.01:
		toward = Vector2(1.0, 0.0)
	var perp := Vector2(-toward.y, toward.x)
	var rel := pos - hq_pos
	var fwd := rel.dot(toward)
	var lat := rel.dot(perp)
	if fwd < -110.0:
		return "rear"
	if absf(lat) > maxf(165.0, absf(fwd) * 0.72):
		return "north" if lat < 0.0 else "south"
	if fwd > 200.0:
		return "front"
	return "center"

## 统一计算 4 段围墙阵在地图上的世界坐标（wall_dir: 0=横向拦路, 1=45°, 2=纵向, 3=135°）
static func wall_segment_positions(center: Vector2, toward: Vector2, wall_dir: int = 0, spacing: float = 40.0) -> Array[Vector2]:
	var base_dir := toward.normalized() if toward.length_squared() >= 0.01 else Vector2(1.0, 0.0)
	var perp := Vector2(-base_dir.y, base_dir.x)
	var angle := float(posmod(wall_dir, 4)) * (PI * 0.25)
	var axis := perp.rotated(angle).normalized()
	var pts: Array[Vector2] = []
	for wi in 4:
		pts.append(center + axis * ((float(wi) - 1.5) * spacing))
	return pts

## 收集全部己方补给源节点：霜港总指挥部 + 所有已展开的 MCV 前线基地！
static func supply_sources(state: Dictionary) -> Array[String]:
	var sources: Array[String] = []
	var nodes_state: Dictionary = state.get("nodes", {})
	for row: Dictionary in WorldMap.all_nodes():
		var nid := str(row.id)
		var ns: Dictionary = nodes_state.get(nid, {})
		if str(ns.get("owner", "")) != "ally" or bool(ns.get("bridge_broken", false)):
			continue
		if str(ns.get("base_kind", "")) in ["hq", "mcv"]:
			sources.append(nid)
	return sources

## 计算战区补给网络与编制运力上限（多源 BFS：总指挥部 + 所有已展开 MCV 前线基地）。
static func compute_supply(state: Dictionary) -> Dictionary:
	var nodes_state: Dictionary = state.get("nodes", {})
	var status: Dictionary = {}
	for row: Dictionary in WorldMap.all_nodes():
		status[str(row.id)] = "cut"

	var sources := supply_sources(state)
	if not sources.is_empty():
		# 1) 铁路干线连通 BFS（从全部补给源出发；补给源本身视为铁路级核心）
		var rail_q: Array[String] = []
		var rail_seen: Dictionary = {}
		for src: String in sources:
			status[src] = "rail"
			rail_seen[src] = true
			rail_q.append(src)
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
		var road_q: Array[String] = []
		var road_seen: Dictionary = {}
		for src: String in sources:
			road_seen[src] = true
			road_q.append(src)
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
	for row: Dictionary in WorldMap.all_nodes():
		var nid: String = str(row.id)
		var ns: Dictionary = nodes_state.get(nid, {})
		if str(ns.get("owner", "")) == "ally" and status[nid] == "cut":
			reasons[nid] = _diagnose_cut_reason(nid, nodes_state)

	var cut_legions: Array[String] = []
	var ae := armory_effects()
	var half_inf := bool(ae.get("half_infantry_cap", false))
	var capacity_used_f := 0.0
	for legion: Dictionary in state.get("player_legions", []):
		var lunits: Array = legion.get("units", [])
		for u: Dictionary in lunits:
			var uid := str(u.get("id", ""))
			if half_inf and uid in ["E1", "GGI", "E2", "FLAKT", "SNIPE", "DESO", "CLEG", "TANY", "BORIS", "JUMPJET", "SHK", "INIT", "BRUTE"]:
				capacity_used_f += 0.5
			else:
				capacity_used_f += 1.0
		if lunits.is_empty():
			continue
		var nid := str(legion.get("node", ""))
		if status.get(nid, "cut") == "cut":
			cut_legions.append(str(legion.id))
			if not reasons.has(nid):
				reasons[nid] = _diagnose_cut_reason(nid, nodes_state)
	var capacity_used := int(ceil(capacity_used_f))

	var per_wf_cap := int(ae.get("per_wf_capacity", 0))
	var capacity_max := 32 + int(tech_mods().get("capacity_bonus", 0)) + int(ae.get("capacity_bonus", 0))
	for row: Dictionary in WorldMap.all_nodes():
		var nid := str(row.id)
		var ns: Dictionary = nodes_state.get(nid, {})
		if str(ns.get("owner", "")) != "ally" or status.get(nid, "cut") == "cut":
			continue
		capacity_max += int(row.get("capacity", 1))
		if str(ns.get("base_kind", "")) == "mcv":
			capacity_max += 6
		if per_wf_cap > 0 and "war_factory" in node_facilities(state, nid):
			capacity_max += per_wf_cap

	return {
		"status": status,
		"sources": sources,
		"reasons": reasons,
		"cut_legions": cut_legions,
		"capacity_used": capacity_used,
		"capacity_max": capacity_max
	}

static func _diagnose_cut_reason(node_id: String, nodes_state: Dictionary) -> String:
	if bool(nodes_state.get("iron_bridge", {}).get("bridge_broken", false)):
		return "铁河大桥已被炸毁，且河东尚无已展开的 MCV 前线基地"
	if str(nodes_state.get("iron_bridge", {}).get("owner", "")) != "ally" and node_id in ["rail_hub", "north_airfield", "east_bastion", "east_hq"]:
		return "铁河大桥落入敌手，北线补给通道被切断（可在东岸展开 MCV 重建独立补给源）"
	if str(nodes_state.get("north_depot", {}).get("owner", "")) != "ally":
		return "白桦物资站失守，后方中转线中断"
	if bool(nodes_state.get("south_ford", {}).get("bridge_broken", false)):
		return "黑水渡口断桥，南线补给通道受阻"
	return "与总指挥部或任何已展开的 MCV 基地之间缺少完整通路"

## 重做后的战区五维净收支体系：
## 1) 领地税收（territory_funds）：连通补给的己方非矿区据点按类型稳定征税（断供点为 0）
## 2) 基地采矿（mining_funds）：严格遵循「自己基地造了采矿车才可采矿」（基础 $240 + 精炼厂 +$100 + 富矿/野矿 +$120）
## 3) 铁路贸易红利（rail_bonus_funds）：每座铁路连通的枢纽/兵站额外提供 +$45 后勤红利
## 4) 军团维护（upkeep_funds）：按编制轻度扣费，维修厂光环覆盖下维护费减半
static func compute_income(state: Dictionary, supply_info: Dictionary = {}) -> Dictionary:
	var sup := supply_info if not supply_info.is_empty() else compute_supply(state)
	var nodes_state: Dictionary = state.get("nodes", {})
	var territory_funds := 0
	var mining_funds := 0
	var harvester_mining_funds := 0
	var mine_refinery_funds := 0
	var rail_bonus_funds := 0
	var total_harvesters := 0
	var total_mine_refineries := 0
	var ally_node_count := 0

	var mods := tech_mods()
	var ae := armory_effects()
	var tax_mult := float(mods.get("tax_mult", 1.0))
	var harv_bonus := int(mods.get("harvester_income_bonus", 0))
	var harv_mult := float(ae.get("harvester_mult", 1.0))
	var power_extra_tax := int(ae.get("power_extra_tax", 0))
	var rail_mult := float(mods.get("rail_trade_mult", 1.0))
	var upkeep_mult := float(mods.get("upkeep_mult", 1.0))

	for row: Dictionary in WorldMap.all_nodes():
		var nid := str(row.id)
		var ns: Dictionary = nodes_state.get(nid, {})
		if str(ns.get("owner", "")) != "ally":
			continue
		var sup_st := str(sup.status.get(nid, "cut"))
		if sup_st == "cut":
			continue
		ally_node_count += 1
		var kind := str(row.get("kind", ""))
		# 矿区/野矿节点默认不白嫖采矿钱；需建造矿区矿场额外加矿，或由基地自建采矿车采掘；其余连通据点贡献领地税收
		if kind not in ["mine", "wild_mine"]:
			territory_funds += int(round(float(WorldMap.node_tax(nid)) * tax_mult))
		if "power_plant" in node_facilities(state, nid):
			territory_funds += 40 + power_extra_tax
		if sup_st == "rail" and kind in ["rail_hub", "depot", "hq"]:
			rail_bonus_funds += int(round(float(WorldMap.RAIL_TRADE_BONUS) * rail_mult))

		var mr_cnt := node_mine_refineries(state, nid)
		if mr_cnt > 0:
			total_mine_refineries += mr_cnt
			var mr_inc := node_mine_refinery_income(state, nid)
			mine_refinery_funds += mr_inc
			mining_funds += mr_inc

		var h_cnt := int(ns.get("harvesters", 0))
		var n_facs := node_facilities(state, nid)
		if h_cnt > 0 and (node_has_base(state, nid) or "refinery" in n_facs or "war_factory" in n_facs):
			total_harvesters += h_cnt
			var per_harv := WorldMap.HARVESTER_INCOME + harv_bonus
			if "refinery" in n_facs:
				per_harv += WorldMap.HARVESTER_REFINERY_BONUS
			if kind in ["mine", "wild_mine"]:
				per_harv += WorldMap.HARVESTER_RICH_MINE_BONUS
			var base_mining := int(round(float(h_cnt * per_harv) * harv_mult))
			if "ore_purifier" in n_facs:
				base_mining = int(round(float(base_mining) * 1.30))
			harvester_mining_funds += base_mining
			mining_funds += base_mining

	var base_funds := territory_funds + rail_bonus_funds
	var gross_funds := base_funds + mining_funds
	var upkeep_funds := 0
	var upkeep_saved := 0
	for legion: Dictionary in state.get("player_legions", []):
		if legion.get("units", []).is_empty():
			continue
		var leg_node := str(legion.get("node", ""))
		var in_repair := node_in_facility_aura(state, leg_node, "repair_bay")
		var leg_upkeep := 0
		for u: Dictionary in legion.get("units", []):
			leg_upkeep += WorldMap.unit_upkeep(str(u.get("id", "")))
		leg_upkeep = int(round(float(leg_upkeep) * upkeep_mult))
		if in_repair:
			var discounted := int(round(float(leg_upkeep) * 0.5))
			upkeep_saved += leg_upkeep - discounted
			upkeep_funds += discounted
		else:
			upkeep_funds += leg_upkeep

	var net_funds := gross_funds - upkeep_funds
	return {
		"funds": net_funds,
		"territory_funds": territory_funds,
		"rail_bonus_funds": rail_bonus_funds,
		"base_funds": base_funds,
		"mining_funds": mining_funds,
		"harvester_mining_funds": harvester_mining_funds,
		"mine_refinery_funds": mine_refinery_funds,
		"total_harvesters": total_harvesters,
		"total_mine_refineries": total_mine_refineries,
		"ally_node_count": ally_node_count,
		"gross_funds": gross_funds,
		"upkeep_funds": upkeep_funds,
		"upkeep_saved": upkeep_saved,
		"supply": int(sup.get("capacity_max", 12)),
		"capacity_used": int(sup.get("capacity_used", 0)),
		"capacity_max": int(sup.get("capacity_max", 12))
	}

## 计算三层战争迷雾与情报：
## visibility[node_id] ∈ {"visible"（实时视野）, "explored"（已探索暗雾）, "unexplored"（未探索黑雾）}
static func compute_intel(state: Dictionary) -> Dictionary:
	var nodes_state: Dictionary = state.get("nodes", {})
	var turn := int(state.get("turn", 1))
	var confirmed_nodes: Dictionary = {}

	# 1) 己方视野计算：
	#    strict_shroud（实时活沙盘严格黑幕）下，普通己方节点只提供自身（0跳）视野，敌方在未侦察前完全藏于黑幕；
	#    建有雷达/空指部或雷达站/机场提供 2 跳（+改装）视野；间谍卫星提供 4 跳；正在行军过半途的我军也会提前揭开下一格黑幕！
	var strict_shroud := bool(state.get("strict_shroud", false))
	var vis_bonus := int(tech_mods().get("vision_hops_bonus", 0))
	var ae := armory_effects()
	var radar_vis_extra := int(ae.get("radar_vision_bonus", 0))
	var has_spy_net := bool(ae.get("reveal_enemy_bases", false))
	var spy_net_built := false
	for row: Dictionary in WorldMap.all_nodes():
		var nid := str(row.id)
		if str(nodes_state.get(nid, {}).get("owner", "")) == "ally":
			var nfacs := node_facilities(state, nid)
			if "spy_clone" in nfacs:
				spy_net_built = true
			var base_hops := 0 if strict_shroud else 1
			if "spy_clone" in nfacs:
				base_hops = 4
			elif str(row.get("kind", "")) in ["radar", "airfield"] or "radar" in nfacs:
				base_hops = 2 + radar_vis_extra
			var eff_hops := base_hops + (vis_bonus if base_hops > 0 else 0)
			_mark_vision_hops(confirmed_nodes, nid, eff_hops)

	# 1a) 实时行军中的己方部队前探视野（走过半途提前揭开前方黑幕）
	for m: Dictionary in state.get("rt_marches", []):
		if str(m.get("side", "")) != "ally":
			continue
		var mpath: Array = m.get("path", [])
		var midx := int(m.get("seg_idx", 0))
		if midx >= 0 and midx < mpath.size():
			confirmed_nodes[str(mpath[midx])] = true
		if float(m.get("progress", 0.0)) >= 0.45 and midx + 1 < mpath.size():
			confirmed_nodes[str(mpath[midx + 1])] = true

	# 1b) 携带已改造火箭飞行兵（JUMPJET 高空侦察）的军团额外提供周边视野！
	if MetaProgress.is_warzone_unit_mod_active("JUMPJET"):
		for leg: Dictionary in state.get("player_legions", []):
			var has_jj := false
			for u: Dictionary in leg.get("units", []):
				if str(u.get("id", "")) == "JUMPJET":
					has_jj = true
					break
			if has_jj:
				_mark_vision_hops(confirmed_nodes, str(leg.get("node", "")), 2 + vis_bonus)

	# 1c) 间谍卫星「全境卫星情报网」：永久揭示敌方全部副大本营与前线军营
	if has_spy_net and spy_net_built:
		for row: Dictionary in WorldMap.all_nodes():
			var nid := str(row.id)
			if str(nodes_state.get(nid, {}).get("owner", "")) == "enemy" and WorldMap.enemy_site_tier(nid) in ["hq", "forward_base", "camp"]:
				confirmed_nodes[nid] = true

	# 2) 本回合或上回合侦察过的节点周围 2 跳（+ 科技加成）均确认
	for row: Dictionary in WorldMap.all_nodes():
		var nid := str(row.id)
		var recon_turn := int(nodes_state.get(nid, {}).get("recon_turn", -10))
		if recon_turn >= 1 and turn - recon_turn <= 1:
			_mark_vision_hops(confirmed_nodes, nid, 2 + vis_bonus)

	# 3) 汇总每节点三层可见性（visible / explored / unexplored）
	var visibility: Dictionary = {}
	var explored_count := 0
	var visible_count := 0
	for row: Dictionary in WorldMap.all_nodes():
		var nid := str(row.id)
		var ns: Dictionary = nodes_state.get(nid, {})
		if confirmed_nodes.has(nid):
			visibility[nid] = "visible"
			visible_count += 1
			explored_count += 1
		elif bool(ns.get("explored", false)):
			visibility[nid] = "explored"
			explored_count += 1
		else:
			visibility[nid] = "unexplored"

	var enemy_intel: Array = []
	var threatened_nodes: Dictionary = {}
	var alive_enemy_forces := 0
	var alive_futuretech_forces := 0
	for force: Dictionary in state.get("enemy_forces", []):
		if force.get("units", []).is_empty():
			continue
		alive_enemy_forces += 1
		var fac := str(force.get("faction", "enemy"))
		if fac == WorldMap.FACTION_FUTURETECH:
			alive_futuretech_forces += 1
		var nid := str(force.get("node", ""))
		var confirmed := confirmed_nodes.has(nid)
		var last_seen_turn := int(force.get("last_seen_turn", 0))
		var last_seen_node := str(force.get("last_seen_node", nid))
		# 位于未探索区且从未被目击的敌军完全隐蔽；严格黑幕模式下，非实时视野内的敌军全部隐藏于战争黑幕/暗雾！
		if not confirmed and (strict_shroud or last_seen_turn <= 0 or str(visibility.get(last_seen_node, "unexplored")) == "unexplored"):
			continue
		var unit_count: int = force.units.size()
		var avg_hp := average_hp(force.units)
		var intent := str(force.get("intent_node", nid))
		var entry := {
			"id": str(force.id),
			"name": str(force.name),
			"role": str(force.role),
			"faction": fac,
			"bounty_funds": int(force.get("bounty_funds", 0)),
			"confirmed": confirmed,
			"node": nid if confirmed else last_seen_node,
			"last_seen_turn": turn if confirmed else last_seen_turn,
			"unit_count": unit_count,
			"estimated_range": "%d~%d 编队" % [maxi(1, unit_count - 1), unit_count + 2],
			"avg_hp": avg_hp,
			"intent_node": intent if confirmed else ""
		}
		enemy_intel.append(entry)
		if confirmed:
			for nb: String in WorldMap.neighbors(nid):
				if str(nodes_state.get(nb, {}).get("owner", "")) == "ally":
					var prefix := "未来公司白军" if fac == WorldMap.FACTION_FUTURETECH else "敌军"
					var reason := "%s「%s」集结在相邻的 %s" % [prefix, str(force.name), WorldMap.node_name(nid)]
					if intent == nb:
						reason = "高危预警：%s「%s」准备突袭 %s%s" % [
							prefix,
							str(force.name),
							WorldMap.node_name(nb),
							"（意图炸桥切补给！）" if bool(WorldMap.node(nb).get("bridge", false)) else ""
						]
					threatened_nodes[nb] = {
						"node": nb,
						"confirmed": true,
						"high": intent == nb,
						"reason": reason
					}

	return {
		"confirmed_nodes": confirmed_nodes,
		"visibility": visibility,
		"explored_count": explored_count,
		"visible_count": visible_count,
		"total_nodes": WorldMap.all_nodes().size(),
		"alive_enemy_forces": alive_enemy_forces,
		"alive_futuretech_forces": alive_futuretech_forces,
		"enemies": enemy_intel,
		"threats": threatened_nodes.values()
	}

## 检查军团当前能否向目标节点推进或进攻（用于悬停预演与 AP 校验）
static func can_advance_to(state: Dictionary, legion: Dictionary, target_node: String) -> Dictionary:
	var from_node := str(legion.get("node", ""))
	if legion.get("units", []).is_empty():
		return {"ok": false, "reason": "军团已失去全部编制"}
	if int(legion.get("ap", 0)) <= 0:
		return {"ok": false, "reason": "本回合行动点（AP）已耗尽"}
	if from_node == target_node:
		return {"ok": false, "reason": "已位于该节点"}
	if not WorldMap.is_adjacent(from_node, target_node):
		return {"ok": false, "reason": "目标与当前节点不直接相邻"}
	var nodes_state: Dictionary = state.get("nodes", {})
	var target_state: Dictionary = nodes_state.get(target_node, {})
	if bool(target_state.get("bridge_broken", false)):
		return {"ok": false, "reason": "%s 桥梁已断，需先抢修桥梁" % WorldMap.node_name(target_node)}
	var from_state: Dictionary = nodes_state.get(from_node, {})
	if bool(from_state.get("bridge_broken", false)):
		return {"ok": false, "reason": "当前所在桥梁已毁，无法直接通行"}
	return {"ok": true, "reason": ""}

## 事前预估自动结算结果与 RTS 战场模式说明（完整支持联合协同军团、敌方军营/副大本营、战略 Buff 与局外改造）
static func preview_auto_resolve(state: Dictionary, engagement: Dictionary) -> Dictionary:
	var legion := _find_by_id(state.get("player_legions", []), str(engagement.get("legion_id", "")))
	var support_ids: Array = engagement.get("support_legion_ids", [])
	var p_units: Array = legion.get("units", []).duplicate()
	var combined_buffs: Dictionary = (legion.get("buffs", {}) as Dictionary).duplicate()
	for sid_raw in support_ids:
		var sleg := _find_by_id(state.get("player_legions", []), str(sid_raw))
		if not sleg.is_empty():
			p_units.append_array(sleg.get("units", []))
			var sb: Dictionary = sleg.get("buffs", {})
			for bk in sb:
				if int(sb[bk]) > int(combined_buffs.get(bk, 0)):
					combined_buffs[bk] = int(sb[bk])
	if bool(engagement.get("chrono_strike", false)):
		combined_buffs["chrono_strike"] = maxi(1, int(combined_buffs.get("chrono_strike", 0)))

	var enemies := _find_enemies(state, engagement.get("enemy_ids", []))
	var e_units: Array = []
	var enemy_faction := "enemy"
	for ef: Dictionary in enemies:
		if str(ef.get("faction", "enemy")) == WorldMap.FACTION_FUTURETECH:
			enemy_faction = WorldMap.FACTION_FUTURETECH
		e_units.append_array(ef.get("units", []))

	var p_power := maxf(1.0, unit_list_power(p_units))
	var e_power := maxf(1.0, unit_list_power(e_units))

	var kind := str(engagement.get("kind", "assault"))
	var nid := str(engagement.get("node", ""))
	var node_def := WorldMap.node(nid)
	var ns: Dictionary = state.get("nodes", {}).get(nid, {})
	var cut := str(engagement.get("supply_status", "road")) == "cut"
	var has_base := node_has_base(state, nid)
	var facs := node_facilities(state, nid)
	var def_cnt := node_defense_count(state, nid)
	var def_pwr := node_defense_power(state, nid, str(state.get("country", WorldMap.FACTION_ALLIED)))
	var enemy_mode := enemy_battle_mode(state, nid, kind, enemy_faction)
	var node_emp := int(ns.get("emp_until_turn", 0)) >= int(state.get("turn", 1))

	var tmods := tech_mods()
	var ae := armory_effects()
	p_power *= float(tmods.get("attack_mult", 1.0)) * float(tmods.get("auto_power_mult", 1.0))
	if enemy_faction == WorldMap.FACTION_FUTURETECH:
		p_power *= float(tmods.get("vs_futuretech_mult", 1.0))

	# 局外单位改造 & 学说加成
	var has_apoc_ignore_cut := false
	var has_future_aura := false
	var inf_count := 0
	var has_inf_wall := false
	var tower_chip := 0.0
	var unit_bonus_sum := 0.0
	var is_enemy_base := enemy_mode in ["camp", "forward_base", "hq"]
	for row: Dictionary in p_units:
		var uid := str(row.get("id", ""))
		if uid in ["E1", "E2", "GGI", "FLAKT"]:
			inf_count += 1
		var up_base := WorldMap.unit_power(row)
		if WorldMap.is_naval_unit(uid):
			if float(ae.get("naval_atk_mult", 1.0)) > 1.001:
				unit_bonus_sum += up_base * (float(ae.get("naval_atk_mult", 1.0)) - 1.0)
			if is_enemy_base and float(ae.get("naval_vs_base_mult", 0.0)) > 0.0:
				unit_bonus_sum += up_base * float(ae.get("naval_vs_base_mult", 0.0))
		if not MetaProgress.is_warzone_unit_mod_active(uid):
			continue
		var eff: Dictionary = Armory.unit_profile(uid).get("effects", {})
		var up := up_base
		unit_bonus_sum += up * float(eff.get("auto_power", 0.0))
		if is_enemy_base and float(eff.get("vs_base", 0.0)) > 0.0:
			unit_bonus_sum += up * float(eff.get("vs_base", 0.0))
		if bool(eff.get("ignore_cut", false)):
			has_apoc_ignore_cut = true
		if bool(eff.get("infantry_wall", false)):
			has_inf_wall = true
		if float(eff.get("legion_atk_aura", 0.0)) > 0.0:
			has_future_aura = true
		if float(eff.get("prebattle_tower_chip", 0.0)) > tower_chip:
			tower_chip = float(eff.get("prebattle_tower_chip", 0.0))
	p_power += unit_bonus_sum
	if has_future_aura:
		p_power *= 1.15
	if has_inf_wall and inf_count >= 4:
		p_power *= 1.15
	if float(ae.get("rear_attack_mult", 0.0)) > 0.0:
		var fb := formation_breakdown(p_units)
		if int(fb.rear) > 0:
			p_power *= (1.0 + float(ae.get("rear_attack_mult", 0.0)) * minf(1.0, float(fb.rear) / maxf(1.0, float(p_units.size()) * 0.35)))

	# 军团战略 Buff 加成
	if int(combined_buffs.get("chrono_strike", 0)) > 0:
		p_power *= (1.20 + float(ae.get("chrono_atk_extra", 0.0)))
	if int(combined_buffs.get("iron_curtain", 0)) > 0:
		p_power *= 1.25
	if int(combined_buffs.get("airborne_assault", 0)) > 0:
		p_power *= 1.18 if is_enemy_base else 1.10
	if int(combined_buffs.get("overclock", 0)) > 0:
		p_power *= 1.15

	# 基地/据点建筑加成
	if kind == "defend_bridge":
		if bool(ns.get("fortified", false)) or bool(legion.get("fortified", false)):
			p_power *= (1.20 + float(tmods.get("fortify_bonus_extra", 0.0)))
		if "defense" in facs:
			p_power *= (1.25 + float(ae.get("defense_extra_mult", 0.0)))
		if WorldMap.is_mine_node(nid) and float(ae.get("mine_defense_power", 0.0)) > 0.0:
			p_power += float(ae.get("mine_defense_power", 0.0))
		if def_pwr > 0.0:
			p_power += def_pwr
		p_power *= 1.12
	elif kind == "assault":
		var base_def_mult := 1.0
		match enemy_mode:
			"camp": base_def_mult = 1.16
			"forward_base": base_def_mult = 1.28
			"hq": base_def_mult = 1.36
		if node_emp:
			base_def_mult = 1.0 + (base_def_mult - 1.0) * 0.25
		elif tower_chip > 0.0:
			base_def_mult = 1.0 + (base_def_mult - 1.0) * (1.0 - tower_chip)
		e_power *= base_def_mult
	if cut and not bool(tmods.get("ignore_cut_penalty", false)) and not has_apoc_ignore_cut:
		p_power *= 0.85
	if str(state.get("nodes", {}).get("north_airfield", {}).get("owner", "")) == "ally":
		p_power *= 1.10
	var hops_bonus := int(tmods.get("tech_hops_bonus", 0))
	if float(ae.get("radar_aura_atk", 0.0)) > 0.0 and has_global_tech(state, "radar"):
		p_power *= (1.0 + float(ae.get("radar_aura_atk", 0.0)))
	if nearest_tech_hops(state, nid, "tactical_sw", 4 + hops_bonus) <= 4 + hops_bonus:
		p_power *= 1.12
	if nearest_tech_hops(state, nid, "super_weapon", 4 + hops_bonus) <= 4 + hops_bonus:
		p_power *= 1.18
	if float(ae.get("global_sw_atk", 0.0)) > 0.0:
		for row_sw: Dictionary in WorldMap.all_nodes():
			if str(state.get("nodes", {}).get(str(row_sw.id), {}).get("owner", "")) == "ally" and "super_weapon" in node_facilities(state, str(row_sw.id)):
				p_power *= (1.0 + float(ae.get("global_sw_atk", 0.0)))
				break

	var ratio := p_power / maxf(1.0, p_power + e_power)
	var win_chance := clampi(int(round(ratio * 100.0)), 12, 95)

	var enemy_rts_desc := "敌方：野战军队（前排+后排阵型，无基地建筑）"
	if enemy_mode == "hq":
		enemy_rts_desc = "敌方：总司令部大本营（前线防塔墙+双军营/双车厂+后排核电超武）"
	elif enemy_mode == "forward_base":
		enemy_rts_desc = "敌方：副大本营重工要塞（前线防塔+中军军营/车厂+后排电厂副基）"
	elif enemy_mode == "camp":
		enemy_rts_desc = "敌方：前线军营（前沿防塔+敌方兵营波次增援+后排电厂）"
	if node_emp:
		enemy_rts_desc += " [EMP断电瘫痪!]"

	var mr_cnt := node_mine_refineries(state, nid)
	var rts_mode := "大兵团野战突击（按前线/中坚/后排立体展开）"
	if has_base:
		var h_cnt := int(ns.get("harvesters", 0))
		var mr_tag := " · %d 座矿区矿场" % mr_cnt if mr_cnt > 0 else ""
		rts_mode = "基地联合作战（%d 设施 · %d 防塔 · %d 采矿车%s）" % [facs.size(), def_cnt, h_cnt, mr_tag]
	elif (not facs.is_empty() or def_cnt > 0 or mr_cnt > 0) and kind == "defend_bridge":
		var parts: Array[String] = []
		if not facs.is_empty():
			parts.append("%d 座留守设施" % facs.size())
		if def_cnt > 0:
			parts.append("%d 座防御工事" % def_cnt)
		if mr_cnt > 0:
			parts.append("%d 座矿场" % mr_cnt)
		rts_mode = "前线阵地防守战（带入 %s！）" % " + ".join(parts)
	elif bool(engagement.get("has_mobile_mcv", false)):
		rts_mode = "MCV 随行展开战（1 辆可展开 MCV + 纵深主力）"
	rts_mode += " ｜ " + enemy_rts_desc

	var p_form := formation_breakdown(p_units)
	var e_form := formation_breakdown(e_units)

	if kind == "evacuate":
		var loss_min := mini(p_units.size(), 1 if e_units.size() >= 3 else 0)
		var loss_max := mini(p_units.size(), maxi(1, int(ceil(float(p_units.size()) * 0.28))))
		return {
			"win_chance": 88,
			"expected_win": true,
			"player_power": p_power,
			"enemy_power": e_power,
			"player_units_count": p_units.size(),
			"enemy_units_count": e_units.size(),
			"player_formation": p_form,
			"enemy_formation": e_form,
			"enemy_base_mode": enemy_mode,
			"enemy_emp": node_emp,
			"active_buffs": combined_buffs,
			"rts_mode": "战术撤离战（掩护主力进入绿色撤离区） ｜ " + enemy_rts_desc,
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
		"player_power": p_power,
		"enemy_power": e_power,
		"player_units_count": p_units.size(),
		"enemy_units_count": e_units.size(),
		"player_formation": p_form,
		"enemy_formation": e_form,
		"enemy_base_mode": enemy_mode,
		"enemy_emp": node_emp,
		"active_buffs": combined_buffs,
		"rts_mode": rts_mode,
		"player_loss_text": "预计阵亡 %d~%d 编队（参战 %d），余部带伤" % [p_loss_min, p_loss_max, p_units.size()],
		"enemy_loss_text": "预计击毁 %d~%d 编队（敌军 %d）" % [e_loss_min, e_loss_max, e_units.size()],
		"retreat_risk": risk,
		"note": "可勾选相邻协同军团凑齐 50~60 单位史诗会战；进入 RTS 可亲手微操切敌后排军营与电厂！"
	}

## 执行自动结算，支持联合协同军团、前线护后排、铁幕减伤与战后自动维修改造
static func execute_auto_resolve(state: Dictionary, engagement: Dictionary) -> Dictionary:
	var preview := preview_auto_resolve(state, engagement)
	var kind := str(engagement.get("kind", "assault"))
	var legion := _find_by_id(state.get("player_legions", []), str(engagement.get("legion_id", "")))
	var support_legs: Array = []
	for sid_raw in engagement.get("support_legion_ids", []):
		var sleg := _find_by_id(state.get("player_legions", []), str(sid_raw))
		if not sleg.is_empty():
			support_legs.append(sleg)
	var enemies := _find_enemies(state, engagement.get("enemy_ids", []))

	var rng := RandomNumberGenerator.new()
	rng.seed = hash(str(state.get("seed", 1)) + ":" + str(state.get("turn", 1)) + ":" + str(engagement.get("id", "")))

	var p_before: int = legion.units.size()
	for sleg: Dictionary in support_legs:
		p_before += sleg.units.size()
	var e_before := 0
	for ef: Dictionary in enemies:
		e_before += ef.units.size()

	var outcome := "victory"
	if kind == "evacuate":
		outcome = "evacuated"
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
		for ef: Dictionary in enemies:
			for row: Dictionary in ef.units:
				row.hp = clampf(float(row.hp) - rng.randf_range(0.06, 0.14), 0.25, 1.0)
	else:
		var win_chance := float(preview.win_chance) / 100.0
		var win: bool = win_chance >= 0.50 or rng.randf() < win_chance
		outcome = "victory" if win else "defeat"
		var p_damage_scale := (1.0 - win_chance) * (0.72 if win else 1.15)
		var active_buffs: Dictionary = preview.get("active_buffs", {})
		if int(active_buffs.get("iron_curtain", 0)) > 0:
			p_damage_scale *= 0.65
		var ae := armory_effects()
		if float(ae.get("tsw_damage_reduce", 0.0)) > 0.0 and nearest_tech_hops(state, str(engagement.get("node", "")), "tactical_sw", 4 + int(tech_mods().get("tech_hops_bonus", 0))) <= 4 + int(tech_mods().get("tech_hops_bonus", 0)):
			p_damage_scale *= (1.0 - float(ae.get("tsw_damage_reduce", 0.0)))
		var e_damage_scale := win_chance * (1.28 if win else 0.72)

		var xp_mult := float(tech_mods().get("xp_gain_mult", 1.0))
		legion.units = _apply_unit_attrition_layered(legion.units, p_damage_scale, win, rng, xp_mult, true)
		for sleg: Dictionary in support_legs:
			sleg.units = _apply_unit_attrition_layered(sleg.units, p_damage_scale * 0.85, win, rng, xp_mult, true)
		for ef: Dictionary in enemies:
			ef.units = _apply_unit_attrition_layered(ef.units, e_damage_scale, not win, rng, 1.0, false)

	var p_after: int = legion.units.size()
	for sleg: Dictionary in support_legs:
		p_after += sleg.units.size()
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

## 分层承伤结算：前线承担主抗线，后排在有前线掩护时减损 28%，并触发步兵车/履带车战后自动微修
static func _apply_unit_attrition_layered(units: Array, damage_scale: float, winner: bool, rng: RandomNumberGenerator, xp_mult: float = 1.0, is_player: bool = false) -> Array:
	var has_front := false
	var front_shield := 0.0
	var post_heal := 0.0
	for u: Dictionary in units:
		var uid := str(u.get("id", ""))
		if Armory.unit_line(uid) == "front":
			has_front = true
		if is_player and MetaProgress.is_warzone_unit_mod_active(uid):
			var eff: Dictionary = Armory.unit_profile(uid).get("effects", {})
			front_shield = maxf(front_shield, float(eff.get("front_shield", 0.0)))
			post_heal = maxf(post_heal, float(eff.get("post_battle_heal", 0.0)))

	var result: Array = []
	for raw: Dictionary in units:
		var row: Dictionary = raw.duplicate(true)
		var line := Armory.unit_line(str(row.get("id", "")))
		var line_mult := 1.0
		if line == "rear" and has_front:
			line_mult = maxf(0.45, 0.72 - front_shield)
		elif line == "front":
			line_mult = 1.08
		var dmg := clampf(damage_scale * line_mult * rng.randf_range(0.55, 1.20), 0.06, 1.25)
		var next_hp := float(row.get("hp", 1.0)) - dmg
		if next_hp <= 0.06:
			continue
		if post_heal > 0.0 and winner:
			next_hp += post_heal
		row.hp = clampf(next_hp, 0.12, 1.0)
		var gained_xp := ((0.65 if winner else 0.25) + rng.randf_range(0.0, 0.45)) * xp_mult
		row.xp = float(row.get("xp", 0.0)) + gained_xp
		if float(row.xp) >= 2.2 and int(row.rank) < 2:
			row.rank = 2
		elif float(row.xp) >= 1.0 and int(row.rank) < 1:
			row.rank = 1
		result.append(row)
	if winner and result.is_empty() and not units.is_empty():
		var lone: Dictionary = units[0].duplicate(true)
		lone.hp = 0.22
		result.append(lone)
	return result

static func _mark_vision_hops(confirmed_nodes: Dictionary, origin: String, max_hops: int) -> void:
	confirmed_nodes[origin] = true
	if max_hops <= 0:
		return
	var dist: Dictionary = {origin: 0}
	var q: Array[String] = [origin]
	while not q.is_empty():
		var cur: String = q.pop_front()
		var d: int = int(dist[cur])
		if d >= max_hops:
			continue
		for nb: String in WorldMap.neighbors(cur):
			if not dist.has(nb):
				dist[nb] = d + 1
				confirmed_nodes[nb] = true
				q.append(nb)

## 敌方 AI 决策（透明、可读、不凭空刷兵）
static func plan_enemy_turn(state: Dictionary) -> Array:
	var nodes_state: Dictionary = state.get("nodes", {})
	var actions: Array = []

	var hub_is_ally := str(nodes_state.get("rail_hub", {}).get("owner", "")) == "ally"
	var bridge_state: Dictionary = nodes_state.get("iron_bridge", {})
	var bridge_broken := bool(bridge_state.get("bridge_broken", false))
	var bridge_ally := str(bridge_state.get("owner", "")) == "ally"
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

		if east_hq_ally and WorldMap.is_adjacent(cur, "east_hq"):
			target = "east_hq"
			reason = "反攻铁幕战区司令部"
		elif role == "切补给" and int(state.get("turn", 1)) >= int(force.get("sabotage_cooldown_until", 1)) and hub_is_ally and bridge_ally and not bridge_broken and WorldMap.is_adjacent(cur, "iron_bridge"):
			target = "iron_bridge"
			sabotage_bridge = true
			reason = "绕后突袭铁河大桥，企图炸桥切断北线补给"
		elif role == "切补给" and int(state.get("turn", 1)) >= int(force.get("sabotage_cooldown_until", 1)) and cur == "iron_bridge" and not bridge_broken:
			target = "iron_bridge"
			sabotage_bridge = true
			reason = "在铁河大桥布设爆破，阻断北线补给"
		elif role == "守枢纽" and cur != "rail_hub" and not hub_is_ally and WorldMap.is_adjacent(cur, "rail_hub"):
			target = "rail_hub"
			reason = "增援红松铁路枢纽"
		elif role == "守隘口" and hub_is_ally and bridge_broken and cur == "stone_pass" and _player_legions_at(state, "south_mine").is_empty():
			target = "stone_pass"
			reason = "封锁石门隘口，阻止南线绕行接通补给"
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
				target = "rail_hub"
				reason = "趁红松孤军断供发起反扑"
		elif role == "守矿区" and str(nodes_state.get("south_mine", {}).get("owner", "")) == "ally" and WorldMap.is_adjacent(cur, "south_mine"):
			target = "south_mine"
			reason = "反扑夺回赤铜矿谷"
		elif str(force.get("faction", "enemy")) == WorldMap.FACTION_FUTURETECH and bool(force.get("mobile_raid", false)):
			# 未来公司机动骚扰特遣队：沿路网主动向最近己方据点/矿区逼近骚扰！
			var next_step := _futuretech_next_harass_step(state, cur)
			if not next_step.is_empty() and next_step != cur:
				target = next_step
				reason = "未来公司亮白军团向 %s 机动骚扰" % WorldMap.node_name(next_step)
		elif role in ["北翼巡逻", "南翼破袭", "北翼主力", "南翼主力", "调预备队"]:
			# 仅在玩家推进至相邻点且敌方无守军空虚时积极反扑，避免未探索深处全图暴走
			for nb: String in WorldMap.neighbors(cur):
				if str(nodes_state.get(nb, {}).get("owner", "")) == "ally" and not bool(nodes_state.get(nb, {}).get("bridge_broken", false)):
					if _player_legions_at(state, nb).is_empty():
						target = nb
						sabotage_bridge = bool(WorldMap.node(nb).get("bridge", false)) and int(state.get("turn", 1)) >= int(force.get("sabotage_cooldown_until", 1))
						reason = "乘虚突袭防守空虚的 %s" % WorldMap.node_name(nb)
						break

		actions.append({
			"force_id": str(force.id),
			"from": cur,
			"to": target,
			"sabotage_bridge": sabotage_bridge,
			"reason": reason
		})
	return actions

static func _find_by_id(rows: Array, id: String) -> Dictionary:
	for row: Dictionary in rows:
		if str(row.get("id", "")) == id:
			return row
	return {}

static func _find_enemies(state: Dictionary, ids: Array) -> Array:
	var result: Array = []
	for ef: Dictionary in state.get("enemy_forces", []):
		if str(ef.get("id", "")) in ids:
			result.append(ef)
	return result

static func _player_legions_at(state: Dictionary, node_id: String) -> Array:
	var result: Array = []
	for leg: Dictionary in state.get("player_legions", []):
		if str(leg.get("node", "")) == node_id and not leg.get("units", []).is_empty():
			result.append(leg)
	return result

static func _futuretech_next_harass_step(state: Dictionary, from_node: String) -> String:
	var nodes_state: Dictionary = state.get("nodes", {})
	var best_nb := ""
	var best_score := 9999.0
	var ally_positions: Array[Vector2] = []
	for row: Dictionary in WorldMap.all_nodes():
		var nid := str(row.id)
		if str(nodes_state.get(nid, {}).get("owner", "")) == "ally":
			ally_positions.append(Vector2(row.pos))
	if ally_positions.is_empty():
		return from_node
	for nb: String in WorldMap.neighbors(from_node):
		var ns: Dictionary = nodes_state.get(nb, {})
		if bool(ns.get("bridge_broken", false)):
			continue
		if str(ns.get("owner", "")) == "ally":
			# 直接相邻己方节点，优先骚扰矿区/基地或无军团点
			var score := 0.0 if _player_legions_at(state, nb).is_empty() else 0.05
			if WorldMap.is_mine_node(nb) or node_has_base(state, nb):
				score -= 0.02
			if score < best_score:
				best_score = score
				best_nb = nb
			continue
		var p := Vector2(WorldMap.node(nb).get("pos", Vector2.ZERO))
		var min_d := 99.0
		for ap: Vector2 in ally_positions:
			min_d = minf(min_d, p.distance_to(ap))
		if min_d < best_score:
			best_score = min_d
			best_nb = nb
	return best_nb if not best_nb.is_empty() else from_node
