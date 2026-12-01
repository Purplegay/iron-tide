extends RefCounted
## 《铁潮：战区指挥》40 节点永久战略科技树：
## - 4 大分支（行军机动 / 后勤经济 / 军工基地 / 实战情报）× 10 节点 = 40 科技
## - 严格遵循双货币分工：数值强化（kind="stat"）消耗「军需券（credits）」，性质机制（kind="trait"）消耗「战略点/核心（cores）」

const BRANCH_ORDER := ["mobility", "economy", "industry", "combat"]

const BRANCHES := {
	"mobility": {"id": "mobility", "name": "行军与机动", "color": "#38bdf8", "desc": "提升单纯行军跨格距离、军团行动点、MCV 机动与基地增援投送效率。"},
	"economy":  {"id": "economy",  "name": "后勤与经济", "color": "#4ade80", "desc": "强化领地税收、铁路贸易、自建采矿车产出、野区赏金与战后回流。"},
	"industry": {"id": "industry", "name": "军工与基地", "color": "#fbbf24", "desc": "降低建筑与招募造价、扩大车厂/兵营/船厂建造范围与 MCV 范围、扩编军团/MCV 上限与老兵出厂。"},
	"combat":   {"id": "combat",   "name": "实战与情报", "color": "#f87171", "desc": "增强全军攻防耐久、战争黑雾侦察视野、断供应急与蓝图破译能力。"}
}

## 完整 40 个科技节点定义（20 数值型用军需券 + 20 性质型用战略点/核心）
const NODES: Array[Dictionary] = [
	# ==================== 一、行军与机动（10 节点：5 数值 + 5 性质）====================
	{
		"id": "mob_fuel_1", "branch": "mobility", "tier": 1, "col": 0, "kind": "stat",
		"currency": "credits", "cost": 120, "requires": [],
		"name": "高辛烷野战燃油", "desc": "军团应急手动整补费用 -12%。",
		"mods": {"repair_cost_mult": -0.12}
	},
	{
		"id": "mob_mcv_wheels", "branch": "mobility", "tier": 1, "col": 1, "kind": "stat",
		"currency": "credits", "cost": 200, "requires": [],
		"name": "重载装甲轮毂", "desc": "生产新机动基地车（MCV）战区军费造价 -15%。",
		"mods": {"mcv_cost_mult": -0.15}
	},
	{
		"id": "mob_march_3", "branch": "mobility", "tier": 2, "col": 0, "kind": "trait",
		"currency": "cores", "cost": 15, "requires": ["mob_fuel_1"],
		"name": "强行军纵队", "desc": "【性质】军团与 MCV 单纯安全行军跨格上限 +1（默认 2 格 → 3 格）。",
		"mods": {"march_range_bonus": 1}
	},
	{
		"id": "mob_mcv_march", "branch": "mobility", "tier": 2, "col": 1, "kind": "trait",
		"currency": "cores", "cost": 20, "requires": ["mob_mcv_wheels"],
		"name": "液压快展底盘", "desc": "【性质】未展开 MCV 单纯行军跨格额外 +1，且展开前线基地不消耗 AP。",
		"mods": {"mcv_march_bonus": 1, "free_mcv_deploy": true}
	},
	{
		"id": "mob_convoy_1", "branch": "mobility", "tier": 3, "col": 0, "kind": "stat",
		"currency": "credits", "cost": 260, "requires": ["mob_march_3"],
		"name": "快反增援车队", "desc": "基地招募出厂的增援纵队行军跨格额外 +1 格。",
		"mods": {"reinforcement_march_bonus": 1}
	},
	{
		"id": "mob_evac_safe", "branch": "mobility", "tier": 3, "col": 1, "kind": "stat",
		"currency": "credits", "cost": 280, "requires": ["mob_mcv_march"],
		"name": "殿后烟幕掩护", "desc": "战术撤退殿后耐久损耗减半（10% → 5%）。",
		"mods": {"evac_damage_mult": 0.5}
	},
	{
		"id": "mob_forced_ap", "branch": "mobility", "tier": 4, "col": 0, "kind": "trait",
		"currency": "cores", "cost": 35, "requires": ["mob_convoy_1"],
		"name": "摩托化连续突击", "desc": "【性质】所有主力军团每回合最大行动点 AP +1（2 → 3 AP）。",
		"mods": {"legion_ap_bonus": 1}
	},
	{
		"id": "mob_bridge_eng", "branch": "mobility", "tier": 4, "col": 1, "kind": "trait",
		"currency": "cores", "cost": 30, "requires": ["mob_evac_safe"],
		"name": "舟桥工兵连", "desc": "【性质】抢修断桥费用 -40%，且修桥不消耗行动点 AP。",
		"mods": {"bridge_repair_discount": 0.40, "free_bridge_repair_ap": true}
	},
	{
		"id": "mob_march_4", "branch": "mobility", "tier": 5, "col": 0, "kind": "trait",
		"currency": "cores", "cost": 48, "requires": ["mob_forced_ap"],
		"name": "闪电战公路直达", "desc": "【性质】单纯安全行军跨格上限再 +1（3 格 → 4 格，增援最高可达 5 格）。",
		"mods": {"march_range_bonus": 1}
	},
	{
		"id": "mob_rally_speed", "branch": "mobility", "tier": 5, "col": 1, "kind": "stat",
		"currency": "credits", "cost": 400, "requires": ["mob_bridge_eng"],
		"name": "前线接驳调度", "desc": "基地新出厂增援纵队初始行动点 AP +1，出厂当回合可高速直奔前线。",
		"mods": {"reinforcement_ap_bonus": 1}
	},

	# ==================== 二、后勤与经济（10 节点：5 数值 + 5 性质）====================
	{
		"id": "eco_tax_1", "branch": "economy", "tier": 1, "col": 0, "kind": "stat",
		"currency": "credits", "cost": 100, "requires": [],
		"name": "战区税务统筹", "desc": "所有补给连通领地的每回合基础税收 +12%。",
		"mods": {"tax_mult": 0.12}
	},
	{
		"id": "eco_mine_1", "branch": "economy", "tier": 1, "col": 1, "kind": "stat",
		"currency": "credits", "cost": 180, "requires": [],
		"name": "高容矿斗改造", "desc": "基地自建采矿车每辆每回合额外创收 +$45。",
		"mods": {"harvester_income_bonus": 45}
	},
	{
		"id": "eco_rail_hub", "branch": "economy", "tier": 2, "col": 0, "kind": "trait",
		"currency": "cores", "cost": 18, "requires": ["eco_tax_1"],
		"name": "干线货运枢纽", "desc": "【性质】铁路连通的枢纽与兵站贸易红利翻倍（+$45 → +$90/座）。",
		"mods": {"rail_trade_mult": 2.0}
	},
	{
		"id": "eco_harv_slot", "branch": "economy", "tier": 2, "col": 1, "kind": "trait",
		"currency": "cores", "cost": 24, "requires": ["eco_mine_1"],
		"name": "双坞卸矿平台", "desc": "【性质】每座己方基地可自建采矿车上限 +1（2 辆 → 3 辆）。",
		"mods": {"max_harvesters_bonus": 1}
	},
	{
		"id": "eco_upkeep_1", "branch": "economy", "tier": 3, "col": 0, "kind": "stat",
		"currency": "credits", "cost": 240, "requires": ["eco_rail_hub"],
		"name": "标准化军械备件", "desc": "全军团每回合单位维护费 -15%。",
		"mods": {"upkeep_mult": -0.15}
	},
	{
		"id": "eco_wild_loot", "branch": "economy", "tier": 3, "col": 1, "kind": "stat",
		"currency": "credits", "cost": 260, "requires": ["eco_harv_slot"],
		"name": "战场清点专员", "desc": "野区宝箱军费与击溃未来公司白军悬赏 +25%。",
		"mods": {"loot_bounty_mult": 0.25}
	},
	{
		"id": "eco_cap_expand", "branch": "economy", "tier": 4, "col": 0, "kind": "trait",
		"currency": "cores", "cost": 36, "requires": ["eco_upkeep_1"],
		"name": "总后勤扩编令", "desc": "【性质】全军编制运力上限永久 +8，最大可指挥主力军团上限 +2（6 → 8 支）。",
		"mods": {"capacity_bonus": 8, "max_legions_bonus": 2}
	},
	{
		"id": "eco_rts_refund", "branch": "economy", "tier": 4, "col": 1, "kind": "trait",
		"currency": "cores", "cost": 32, "requires": ["eco_wild_loot"],
		"name": "战后打捞工程队", "desc": "【性质】RTS 战场余款回流升至 90%（原 80%），超编单位折现升至 75%（原 60%）。",
		"mods": {"rts_refund_bonus": 0.10, "rts_overflow_bonus": 0.15}
	},
	{
		"id": "eco_start_funds", "branch": "economy", "tier": 5, "col": 0, "kind": "stat",
		"currency": "credits", "cost": 380, "requires": ["eco_cap_expand"],
		"name": "战区特别军费", "desc": "新开战区战役初始战区军费 +$500。",
		"mods": {"start_funds_bonus": 500}
	},
	{
		"id": "eco_mcv_salvage", "branch": "economy", "tier": 5, "col": 1, "kind": "trait",
		"currency": "cores", "cost": 46, "requires": ["eco_rts_refund"],
		"name": "模块化零损拆装", "desc": "【性质】拆除基地设施与防御工事的资金返还比例提升至 100%（原 70%）。",
		"mods": {"pack_refund_full": true}
	},

	# ==================== 三、军工与基地（10 节点：5 数值 + 5 性质）====================
	{
		"id": "ind_fac_cost", "branch": "industry", "tier": 1, "col": 0, "kind": "stat",
		"currency": "credits", "cost": 140, "requires": [],
		"name": "预制钢构模块", "desc": "基地全部 13 类遭遇战建筑造价 -12%。",
		"mods": {"facility_cost_mult": -0.12}
	},
	{
		"id": "ind_rec_cost", "branch": "industry", "tier": 1, "col": 1, "kind": "stat",
		"currency": "credits", "cost": 190, "requires": [],
		"name": "流水线兵工总装", "desc": "基地招募全部兵种与组建新军团造价 -10%。",
		"mods": {"recruit_cost_mult": -0.10}
	},
	{
		"id": "ind_tech_reach", "branch": "industry", "tier": 2, "col": 0, "kind": "trait",
		"currency": "cores", "cost": 20, "requires": ["ind_fac_cost"],
		"name": "远程生产中继 I", "desc": "【性质·建造范围升级】战车工厂/兵营/造船厂建造范围 +1 跳（2→3 跳），MCV 建厂/布防/征兵/矿场范围 +1 跳（1→2 跳）。",
		"mods": {"tech_hops_bonus": 1, "mcv_range_bonus": 1}
	},
	{
		"id": "ind_legion_slot", "branch": "industry", "tier": 2, "col": 1, "kind": "trait",
		"currency": "cores", "cost": 28, "requires": ["ind_rec_cost"],
		"name": "重装合成旅编制", "desc": "【性质】单支主力军团最大编队上限 +2（10 → 12 编队）。",
		"mods": {"max_legion_units_bonus": 2}
	},
	{
		"id": "ind_def_cost", "branch": "industry", "tier": 3, "col": 0, "kind": "stat",
		"currency": "credits", "cost": 230, "requires": ["ind_tech_reach"],
		"name": "快凝筑垒混凝土", "desc": "节点提前修筑防御工事造价 -15%。",
		"mods": {"defense_cost_mult": -0.15}
	},
	{
		"id": "ind_repair_aura", "branch": "industry", "tier": 3, "col": 1, "kind": "stat",
		"currency": "credits", "cost": 290, "requires": ["ind_legion_slot"],
		"name": "野战大修流水线", "desc": "维修厂回合末自动修复耐久比例提升至 55%（原 35%）。",
		"mods": {"repair_bay_heal_bonus": 0.20}
	},
	{
		"id": "ind_mcv_cap", "branch": "industry", "tier": 4, "col": 0, "kind": "trait",
		"currency": "cores", "cost": 34, "requires": ["ind_def_cost"],
		"name": "前沿基地集群", "desc": "【性质·建造范围升级】MCV 上限 +2（6 → 8 辆）、展开自带前线兵营，且战车工厂/兵营/造船厂建造范围与 MCV 范围再 +1 跳（厂 3→4 跳 / MCV 2→3 跳）！",
		"mods": {"mcv_max_bonus": 2, "mcv_free_barracks": true, "tech_hops_bonus": 1, "mcv_range_bonus": 1}
	},
	{
		"id": "ind_def_cap", "branch": "industry", "tier": 4, "col": 1, "kind": "trait",
		"currency": "cores", "cost": 36, "requires": ["ind_repair_aura"],
		"name": "纵深火力要塞", "desc": "【性质】单节点防御工事总数上限 +4，提前布防防御工事大地图战力 +20%。",
		"mods": {"defense_cap_bonus": 4, "defense_power_mult": 0.20}
	},
	{
		"id": "ind_vet_recruit", "branch": "industry", "tier": 5, "col": 0, "kind": "trait",
		"currency": "cores", "cost": 46, "requires": ["ind_mcv_cap"],
		"name": "士官精锐训练营", "desc": "【性质】所有在基地新招募出厂的作战单位直接携带 1 级老兵军衔。",
		"mods": {"recruit_veteran_rank": 1}
	},
	{
		"id": "ind_rts_budget", "branch": "industry", "tier": 5, "col": 1, "kind": "stat",
		"currency": "credits", "cost": 420, "requires": ["ind_def_cap"],
		"name": "战地军费授信", "desc": "RTS 战前拨款上限 +$2000（$3000 → $5000），采矿增量回流上限 +$1000。",
		"mods": {"rts_budget_cap_bonus": 2000, "rts_mining_cap_bonus": 1000}
	},

	# ==================== 四、实战与情报（10 节点：5 数值 + 5 性质）====================
	{
		"id": "cmb_atk_1", "branch": "combat", "tier": 1, "col": 0, "kind": "stat",
		"currency": "credits", "cost": 150, "requires": [],
		"name": "钨芯穿甲弹药", "desc": "我方全军在自动结算与 RTS 实战中攻击火力 +8%。",
		"mods": {"attack_mult": 0.08}
	},
	{
		"id": "cmb_hp_1", "branch": "combat", "tier": 1, "col": 1, "kind": "stat",
		"currency": "credits", "cost": 180, "requires": [],
		"name": "反应装甲加装", "desc": "我方全军在 RTS 实战中最大生命 +10%，自动结算战力 +6%。",
		"mods": {"hp_mult": 0.10, "auto_power_mult": 0.06}
	},
	{
		"id": "cmb_recon_wide", "branch": "combat", "tier": 2, "col": 0, "kind": "trait",
		"currency": "cores", "cost": 18, "requires": ["cmb_atk_1"],
		"name": "低轨侦察卫星", "desc": "【性质】所有己方据点实时视野与军团侦察范围额外 +1 跳，加速揭开 9 倍黑雾。",
		"mods": {"vision_hops_bonus": 1}
	},
	{
		"id": "cmb_fortify_wall", "branch": "combat", "tier": 2, "col": 1, "kind": "trait",
		"currency": "cores", "cost": 24, "requires": ["cmb_hp_1"],
		"name": "钢筋野战工事", "desc": "【性质】军团「驻防」防守战力加成由 +20% 提升至 +38%。",
		"mods": {"fortify_bonus_extra": 0.18}
	},
	{
		"id": "cmb_xp_gain", "branch": "combat", "tier": 3, "col": 0, "kind": "stat",
		"currency": "credits", "cost": 250, "requires": ["cmb_recon_wide"],
		"name": "战后复盘教官团", "desc": "自动结算中军团单位老兵经验获取 +40%。",
		"mods": {"xp_gain_mult": 0.40}
	},
	{
		"id": "cmb_atk_2", "branch": "combat", "tier": 3, "col": 1, "kind": "stat",
		"currency": "credits", "cost": 340, "requires": ["cmb_fortify_wall"],
		"name": "高能火控计算机", "desc": "我方全军在自动结算与 RTS 实战中攻击火力再 +10%。",
		"mods": {"attack_mult": 0.10}
	},
	{
		"id": "cmb_cut_resist", "branch": "combat", "tier": 4, "col": 0, "kind": "trait",
		"currency": "cores", "cost": 32, "requires": ["cmb_xp_gain"],
		"name": "空投应急补给包", "desc": "【性质】军团断供时免除自动结算 -15% 战力惩罚，并在断供 RTS 保留 $400 应急军费。",
		"mods": {"ignore_cut_penalty": true, "cut_emergency_funds": 400}
	},
	{
		"id": "cmb_ft_hunter", "branch": "combat", "tier": 4, "col": 1, "kind": "stat",
		"currency": "credits", "cost": 360, "requires": ["cmb_atk_2"],
		"name": "反白军电磁干扰弹", "desc": "对抗亮白色未来公司军团时，我方战力额外 +20%。",
		"mods": {"vs_futuretech_mult": 0.20}
	},
	{
		"id": "cmb_blueprint_boost", "branch": "combat", "tier": 5, "col": 0, "kind": "trait",
		"currency": "cores", "cost": 42, "requires": ["cmb_cut_resist"],
		"name": "绝密蓝图破译局", "desc": "【性质】每次新开战区战役自动破译解锁 2 张后期特殊特色兵种蓝图。",
		"mods": {"initial_blueprints": 2}
	},
	{
		"id": "cmb_elite_guard", "branch": "combat", "tier": 5, "col": 1, "kind": "trait",
		"currency": "cores", "cost": 54, "requires": ["cmb_ft_hunter"],
		"name": "铁潮近卫光环", "desc": "【性质】所有 1 级及以上老兵单位在 RTS 实战中额外获得攻击 +12% 与移速 +10%。",
		"mods": {"vet_attack_bonus": 0.12, "vet_speed_bonus": 0.10}
	}
]

static var _node_map: Dictionary = {}

static func _ensure_index() -> void:
	if not _node_map.is_empty():
		return
	for row: Dictionary in NODES:
		_node_map[str(row.id)] = row

static func all_nodes() -> Array[Dictionary]:
	return NODES

static func node_count() -> int:
	return NODES.size()

static func get_node(id: String) -> Dictionary:
	_ensure_index()
	return _node_map.get(id, {})

static func has_node(id: String) -> bool:
	_ensure_index()
	return _node_map.has(id)

static func branch_nodes(branch_id: String) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for row: Dictionary in NODES:
		if str(row.branch) == branch_id:
			out.append(row)
	return out

static func currency_label(currency: String) -> String:
	return "军需券" if currency == "credits" else "战略点"

static func kind_label(kind: String) -> String:
	return "数值" if kind == "stat" else "性质"

## 汇总已解锁科技列表的全部生效数值与性质开关
static func compute_modifiers(unlocked_ids: Array) -> Dictionary:
	_ensure_index()
	var mods := {
		"repair_cost_mult": 1.0,
		"mcv_cost_mult": 1.0,
		"march_range_bonus": 0,
		"mcv_march_bonus": 0,
		"free_mcv_deploy": false,
		"reinforcement_march_bonus": 0,
		"evac_damage_mult": 1.0,
		"legion_ap_bonus": 0,
		"bridge_repair_discount": 0.0,
		"free_bridge_repair_ap": false,
		"reinforcement_ap_bonus": 0,
		"tax_mult": 1.0,
		"harvester_income_bonus": 0,
		"rail_trade_mult": 1.0,
		"max_harvesters_bonus": 0,
		"upkeep_mult": 1.0,
		"loot_bounty_mult": 1.0,
		"capacity_bonus": 0,
		"max_legions_bonus": 0,
		"rts_refund_bonus": 0.0,
		"rts_overflow_bonus": 0.0,
		"start_funds_bonus": 0,
		"pack_refund_full": false,
		"facility_cost_mult": 1.0,
		"recruit_cost_mult": 1.0,
		"tech_hops_bonus": 0,
		"mcv_range_bonus": 0,
		"max_legion_units_bonus": 0,
		"defense_cost_mult": 1.0,
		"repair_bay_heal_bonus": 0.0,
		"mcv_max_bonus": 0,
		"mcv_free_barracks": false,
		"defense_cap_bonus": 0,
		"defense_power_mult": 1.0,
		"recruit_veteran_rank": 0,
		"rts_budget_cap_bonus": 0,
		"rts_mining_cap_bonus": 0,
		"attack_mult": 1.0,
		"hp_mult": 1.0,
		"auto_power_mult": 1.0,
		"vision_hops_bonus": 0,
		"fortify_bonus_extra": 0.0,
		"xp_gain_mult": 1.0,
		"ignore_cut_penalty": false,
		"cut_emergency_funds": 0,
		"vs_futuretech_mult": 1.0,
		"initial_blueprints": 0,
		"vet_attack_bonus": 0.0,
		"vet_speed_bonus": 0.0
	}
	var seen: Dictionary = {}
	for raw_id in unlocked_ids:
		var id := str(raw_id)
		if seen.has(id) or not _node_map.has(id):
			continue
		seen[id] = true
		var row: Dictionary = _node_map[id]
		var m: Dictionary = row.get("mods", {})
		for k in m:
			var v = m[k]
			match str(k):
				"repair_cost_mult", "mcv_cost_mult", "tax_mult", "upkeep_mult", "loot_bounty_mult", \
				"facility_cost_mult", "recruit_cost_mult", "defense_cost_mult", "defense_power_mult", \
				"attack_mult", "hp_mult", "auto_power_mult", "xp_gain_mult", "vs_futuretech_mult":
					mods[k] = float(mods[k]) + float(v)
				"evac_damage_mult":
					mods[k] = minf(float(mods[k]), float(v))
				"rail_trade_mult":
					mods[k] = maxf(float(mods[k]), float(v))
				"free_mcv_deploy", "free_bridge_repair_ap", "pack_refund_full", "mcv_free_barracks", "ignore_cut_penalty":
					mods[k] = bool(mods[k]) or bool(v)
				"recruit_veteran_rank":
					mods[k] = maxi(int(mods[k]), int(v))
				"march_range_bonus", "mcv_march_bonus", "reinforcement_march_bonus", "legion_ap_bonus", \
				"reinforcement_ap_bonus", "harvester_income_bonus", "max_harvesters_bonus", \
				"capacity_bonus", "max_legions_bonus", "start_funds_bonus", "tech_hops_bonus", "mcv_range_bonus", \
				"max_legion_units_bonus", "mcv_max_bonus", "defense_cap_bonus", "rts_budget_cap_bonus", \
				"rts_mining_cap_bonus", "vision_hops_bonus", "cut_emergency_funds", "initial_blueprints":
					mods[k] = int(mods[k]) + int(v)
				"bridge_repair_discount", "rts_refund_bonus", "rts_overflow_bonus", "repair_bay_heal_bonus", \
				"fortify_bonus_extra", "vet_attack_bonus", "vet_speed_bonus":
					mods[k] = float(mods[k]) + float(v)
	mods["repair_cost_mult"] = maxf(0.4, float(mods["repair_cost_mult"]))
	mods["mcv_cost_mult"] = maxf(0.5, float(mods["mcv_cost_mult"]))
	mods["upkeep_mult"] = maxf(0.4, float(mods["upkeep_mult"]))
	mods["facility_cost_mult"] = maxf(0.5, float(mods["facility_cost_mult"]))
	mods["recruit_cost_mult"] = maxf(0.5, float(mods["recruit_cost_mult"]))
	mods["defense_cost_mult"] = maxf(0.5, float(mods["defense_cost_mult"]))
	return mods
