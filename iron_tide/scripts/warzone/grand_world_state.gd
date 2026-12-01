extends RefCounted
## 《铁潮：无缝大世界》V7 回合制战略 + 24 张实景缩略图大格子图标 + 付费空降 MCV + 敌军 AI 进攻与黑幕预警 + 科技/改造遗产接入

const WorldGrid = preload("res://scripts/warzone/grand_world_map.gd")
const TechTree = preload("res://scripts/warzone/tech_tree.gd")
const Armory = preload("res://scripts/warzone/armory.gd")

const SAVE_FILE := "user://warzone_grand_world.itgw"
const SAVE_VERSION := 4
const MAX_TURNS := 90
const BASE_ARMY_MOVES := 2              # 每支编队每回合基础移动格数（科技树可升级至 3~4 格）
const SCOUT_ENERGY_COST := 1            # 卫星侦察扫描一片黑幕战区消耗 1 点战略能量
const ORBITAL_ENERGY_COST := 2          # 轨道轰炸削弱已探敌区守军消耗 2 点战略能量
const CHRONO_ENERGY_COST := 2           # 超时空战略跃迁：跨全图 108 格瞬间传送编队至任意已探索战区
const SUPERWEAPON_ENERGY_COST := 3      # 阵营终极战略超武：盟军闪电风暴 / 苏军战术核弹（直削至 35% 并打断集结！）
const AIRDROP_MCV_COST := 1200          # 场外付费空降 1 辆机动基地车（MCV）到己方占领/争夺底盘
const REINFORCE_COST := 650             # 给选中编队快速增援 3 辆主力坦克
const GRID_COLS := 4                    # 每张缩略图内划分 4×3 大格子展示单位/建筑大体方位
const GRID_ROWS := 3

const BOON_POOL: Array[Dictionary] = [
	{"id": "funds_drop", "title": "战区紧急空投拨款", "tag": "军费爆发", "color": "#fde047", "desc": "立刻向国库空投 $1,500 军费，方便空降基地车与扩编！"},
	{"id": "tank_airdrop", "title": "精锐装甲空投连", "tag": "王牌兵力", "color": "#38bdf8", "desc": "立刻向当前战区主力编队空投 4 辆主力重型坦克！"},
	{"id": "heavy_airdrop", "title": "终极重坦空投组", "tag": "决战利器", "color": "#a78bfa", "desc": "立刻空投 2 辆顶级重坦（盟军光棱 / 苏军天启）直达前线！"},
	{"id": "mining_boost", "title": "全境矿脉超频", "tag": "全局经济", "color": "#4ade80", "desc": "所有已解放战区每回合产矿收益永久 +25%！"},
	{"id": "energy_surge", "title": "战略能源超载", "tag": "卫星超武", "color": "#22d3ee", "desc": "战略能量上限 +1 并立刻回满，加速卫星扫图与轨道打击！"},
	{"id": "sat_sweep", "title": "低轨侦察卫星扫图", "tag": "撕开黑幕", "color": "#60a5fa", "desc": "立刻揭开当前战区周围全部相邻黑幕战区的情报与敌军动向！"}
]

## 沉浸式战地无线电随机事件池（每 2~3 回合触发一次 2 选 1 战略抉择，提升代入感与爽点！）
const FIELD_EVENT_POOL: Array[Dictionary] = [
	{
		"id": "chrono_smuggler",
		"title": "加密频道：超时空黑市军火商队",
		"sender_allied": "EVA 战略中枢 · 加密电报",
		"sender_soviet": "索菲亚情报部 · 前线密电",
		"story": "一支游走在战区边缘的神秘重装商队愿以内部折扣向我们秘密交付两辆终极主战重坦；也可以直接查扣他们的充能核心为指挥部超频供能。",
		"choices": [
			{"label": "秘密采购 2 辆顶级重坦 (军费 $400)", "cost_funds": 400, "effect": "heavy_2", "color": "#fde047"},
			{"label": "查扣能源核心 (+2⚡ 战略能量并补 $300)", "cost_funds": 0, "effect": "energy_and_funds", "color": "#38bdf8"}
		]
	},
	{
		"id": "cipher_intercept",
		"title": "截获敌军加密频段：前线调防表",
		"sender_allied": "谭雅前沿侦察组 · 急电",
		"sender_soviet": "鲍里斯突击营 · 急电",
		"story": "前线侦察班截获了敌军无线电密码本！我们可以立刻定位两片未知黑幕战区的布防与 AI 动向，或反向发送伪造指令扰乱敌军进攻集结。",
		"choices": [
			{"label": "破译坐标：免费揭开 2 块深处黑幕战区", "cost_funds": 0, "effect": "reveal_2", "color": "#60a5fa"},
			{"label": "电子欺骗：削弱前沿敌军 + 立即获 $550 情报赏金", "cost_funds": 0, "effect": "jam_and_funds", "color": "#4ade80"}
		]
	},
	{
		"id": "ore_vein_surge",
		"title": "地质勘探喜讯：富矿脉高能喷涌",
		"sender_allied": "战区矿业工程团 · 战报",
		"sender_soviet": "工业联合指挥部 · 战报",
		"story": "我方后方已解放战区探测到罕见的高纯度宝石矿脉！可以立刻组织突击抢采变现，或铺设永久自动精炼管网拉高长线回合产出。",
		"choices": [
			{"label": "立刻抢采变现：国库当场入账 +$850", "cost_funds": 0, "effect": "funds_850", "color": "#fde047"},
			{"label": "铺设精炼管网：全境每回合矿产永久 +15%", "cost_funds": 0, "effect": "income_15", "color": "#4ade80"}
		]
	},
	{
		"id": "ace_instructor",
		"title": "王牌装甲教官抵达战区",
		"sender_allied": "盟军最高司令部 · 嘉奖令",
		"sender_soviet": "莫斯科总参谋部 · 嘉奖令",
		"story": "总参特派传奇装甲教官亲临前线！可以立刻对主力编队实施突击特训（全员晋升老兵，进入原地图直接带老兵光环），或组织强行军补给。",
		"choices": [
			{"label": "全员老兵特训：主力编队全体晋升 1 级老兵", "cost_funds": 0, "effect": "vet_all", "color": "#a78bfa"},
			{"label": "战地燃油超频：全军本回合额外 +2 移动格", "cost_funds": 0, "effect": "moves_plus_2", "color": "#38bdf8"}
		]
	}
]

const COMMANDER_RANKS: Array[Dictionary] = [
	{"min_lib": 1,  "title": "少校指挥官", "color": "#93c5fd", "bonus_desc": "战区先遣权限"},
	{"min_lib": 3,  "title": "中校指挥官", "color": "#38bdf8", "bonus_desc": "全境矿产 +8%"},
	{"min_lib": 8,  "title": "上校指挥官", "color": "#4ade80", "bonus_desc": "全境矿产 +16% · 战略能量上限 +1"},
	{"min_lib": 18, "title": "准将司令",   "color": "#fde047", "bonus_desc": "全境矿产 +25% · 战略能量上限 +1"},
	{"min_lib": 36, "title": "少将总司令", "color": "#fb923c", "bonus_desc": "全境矿产 +35% · 战略能量上限 +2"},
	{"min_lib": 64, "title": "铁潮元帅",   "color": "#f472b6", "bonus_desc": "全境矿产 +50% · 战略能量上限 +2"}
]

static var disable_autosave: bool = false

static func tech_mods() -> Dictionary:
	return TechTree.compute_modifiers(MetaProgress.warzone_techs)

static func armory_effects() -> Dictionary:
	return Armory.compute_armory_effects(
		MetaProgress.warzone_doctrine,
		MetaProgress.warzone_building_mods_equipped,
		MetaProgress.warzone_active_unit_mods()
	)

static func army_max_moves() -> int:
	return BASE_ARMY_MOVES + int(tech_mods().get("legion_ap_bonus", 0))

static func airdrop_mcv_cost() -> int:
	var mult := float(tech_mods().get("mcv_cost_mult", 1.0))
	return maxi(600, int(round(float(AIRDROP_MCV_COST) * mult)))

static func create_new(country: String = WorldGrid.FACTION_ALLIED) -> Dictionary:
	var chosen := country if country in [WorldGrid.FACTION_ALLIED, WorldGrid.FACTION_SOVIET] else WorldGrid.FACTION_ALLIED
	var enemy := WorldGrid.FACTION_SOVIET if chosen == WorldGrid.FACTION_ALLIED else WorldGrid.FACTION_ALLIED
	var is_sov := chosen == WorldGrid.FACTION_SOVIET
	var home_id := WorldGrid.home_sector_id()
	var tmods := tech_mods()
	var ae := armory_effects()

	var sectors: Dictionary = {}
	for row: Dictionary in WorldGrid.all_sectors():
		var sid := str(row.id)
		var is_home := sid == home_id
		var mode := str(row.mode)
		var est_enemy := 0 if is_home else (10 if mode == "1v1" else (18 if mode == "3p_ffa" else 24))
		if str(row.tier) == "hq":
			est_enemy = 36
		var sec := {
			"id": sid,
			"owner": "ally" if is_home else "enemy",
			"liberated": is_home,
			"explored": is_home,
			"visible": is_home,
			"has_snapshot": false,
			"ally_buildings": [],
			"ally_units": [],
			"enemy_buildings": [],
			"enemy_units": [],
			"pending_airdrop_mcvs": int(ae.get("extra_start_mcv", 0)) if is_home else 0,
			"pending_injected_units": [],
			"pending_departed_units": [],
			"ally_harvesters": 1 if is_home else 0,
			"ally_refineries": 1 if is_home else 0,
			"enemy_power_est": est_enemy,
			"ai_behavior": "idle" if is_home else "fortify",
			"ai_behavior_label": "" if is_home else "⚙ 工事戒备",
			"ai_target_sector": "",
			"orbital_weakened": false,
			"macro_icons": [],
			"battle_count": 0,
			"last_summary": ""
		}
		sec["macro_icons"] = _build_default_macro_icons(row, is_home, est_enemy)
		sectors[sid] = sec

	var init_units: Array = []
	var tk := "HTNK" if is_sov else "MTNK"
	var inf := "E2" if is_sov else "E1"
	var aa := "HTK" if is_sov else "FV"
	var extra_tanks := int(ae.get("start_extra_units", 0)) / 2
	for _i in (4 + extra_tanks):
		init_units.append({"id": tk, "hp": 1.0, "rank": 0})
	for _i in 2:
		init_units.append({"id": aa, "hp": 1.0, "rank": 0})
	for _i in 4:
		init_units.append({"id": inf, "hp": 1.0, "rank": 0})

	var max_mv := army_max_moves()
	var armies: Array = [
		{
			"id": "army_1",
			"name": "第一先遣装甲群",
			"short": "一装群",
			"sector_id": home_id,
			"world_pos": WorldGrid.sector_center_grid(home_id),
			"visual_from": WorldGrid.sector_center_grid(home_id),
			"visual_t": 1.0,
			"moves_left": max_mv,
			"moves_max": max_mv,
			"units": init_units
		}
	]

	var start_funds := 2800 + int(tmods.get("start_funds_bonus", 0)) + int(ae.get("start_funds_bonus", 0))
	var energy_max := 4 + int(ae.get("start_energy_bonus", 0))
	var st := {
		"version": SAVE_VERSION,
		"country": chosen,
		"enemy_country": enemy,
		"doctrine": str(ae.get("doctrine", "swarm")),
		"phase": "active",
		"turn": 1,
		"max_turns": MAX_TURNS,
		"funds": start_funds,
		"income_mult": 1.0,
		"command_energy": mini(energy_max, 3 + int(ae.get("start_energy_bonus", 0))),
		"command_energy_max": energy_max,
		"next_army_id": 2,
		"next_enemy_raid_id": 1,
		"enemy_armies": [],          # 敌方战略 AI 集结/进攻纵队
		"enemy_warnings": [],        # 黑幕中与前线的敌军进攻预警（提前 1 回合告警！）
		"airdrop_fx": [],            # 场外空降 MCV 的运输机飞行表现事件
		"turn_log": ["第 1 回合开战！左键拖/右键调动编队探开黑幕，滚轮放大进入 1v1/多人战区现场建造，操作完点击「结束回合」。"],
		"sectors": sectors,
		"armies": armies,
		"pending_boon": {},
		"pending_event": {},
		"events_seen": [],
		"boons_taken": [],
		"last_settlement": ""
	}
	recompute_visibility(st)
	refresh_sector_macro_icons(st, home_id)
	return st

static func ensure_compat(st: Dictionary) -> void:
	if not st.has("turn"): st["turn"] = 1
	if not st.has("max_turns"): st["max_turns"] = MAX_TURNS
	if not st.has("command_energy"): st["command_energy"] = 3
	if not st.has("command_energy_max"): st["command_energy_max"] = 4
	if not st.has("enemy_armies"): st["enemy_armies"] = []
	if not st.has("enemy_warnings"): st["enemy_warnings"] = []
	if not st.has("airdrop_fx"): st["airdrop_fx"] = []
	if not st.has("turn_log"): st["turn_log"] = []
	if not st.has("pending_event"): st["pending_event"] = {}
	if not st.has("events_seen"): st["events_seen"] = []
	if not st.has("next_enemy_raid_id"): st["next_enemy_raid_id"] = 1
	var max_mv := army_max_moves()
	for a: Dictionary in st.get("armies", []):
		if not a.has("moves_left"): a["moves_left"] = max_mv
		if not a.has("moves_max"): a["moves_max"] = max_mv
		if not a.has("visual_from"): a["visual_from"] = a.get("world_pos", WorldGrid.sector_center_grid(str(a.get("sector_id", WorldGrid.home_sector_id()))))
		if not a.has("visual_t"): a["visual_t"] = 1.0
	for sid in st.get("sectors", {}):
		var sec: Dictionary = st.sectors[sid]
		if not sec.has("pending_airdrop_mcvs"): sec["pending_airdrop_mcvs"] = 0
		if not sec.has("pending_injected_units"): sec["pending_injected_units"] = []
		if not sec.has("pending_departed_units"): sec["pending_departed_units"] = []
		if not sec.has("ai_behavior"): sec["ai_behavior"] = "idle" if bool(sec.get("liberated", false)) else "fortify"
		if not sec.has("ai_behavior_label"): sec["ai_behavior_label"] = "" if bool(sec.get("liberated", false)) else "⚙ 工事戒备"
		if not sec.has("ai_target_sector"): sec["ai_target_sector"] = ""
		if not sec.has("orbital_weakened"): sec["orbital_weakened"] = false
		if not sec.has("macro_icons") or (sec.get("macro_icons", []) as Array).is_empty():
			sec["macro_icons"] = _build_default_macro_icons(WorldGrid.sector(sid), bool(sec.get("liberated", false)), int(sec.get("enemy_power_est", 10)))

static func _build_default_macro_icons(row: Dictionary, is_ally: bool, enemy_est: int) -> Array:
	var out: Array = []
	if is_ally:
		out.append({"gx": 0, "gy": 2, "side": "ally", "kind": "base", "count": 1})
		out.append({"gx": 1, "gy": 2, "side": "ally", "kind": "refinery", "count": 1})
	else:
		var mode := str(row.get("mode", "1v1"))
		out.append({"gx": 3, "gy": 0, "side": "enemy", "kind": "base", "count": 1})
		out.append({"gx": 2, "gy": 0, "side": "enemy", "kind": "defense", "count": 2})
		out.append({"gx": 2, "gy": 1, "side": "enemy", "kind": "tank", "count": maxi(3, enemy_est / 2)})
		if mode != "1v1":
			out.append({"gx": 3, "gy": 2, "side": "enemy", "kind": "base", "count": 1})
			out.append({"gx": 1, "gy": 2, "side": "enemy", "kind": "tank", "count": 5})
	return out

## 根据战区真实建筑/单位坐标，实时聚合生成 4×3 战略大格子缩略图标！
static func refresh_sector_macro_icons(st: Dictionary, sector_id: String, map_size: float = 2400.0) -> void:
	var sec: Dictionary = st.get("sectors", {}).get(sector_id, {})
	if sec.is_empty():
		return
	var buckets: Dictionary = {}
	var ms := maxf(800.0, map_size)

	if bool(sec.get("has_snapshot", false)):
		for b: Dictionary in sec.get("ally_buildings", []):
			var p: Vector2 = b.get("pos", Vector2(ms * 0.25, ms * 0.75))
			_add_grid_bucket(buckets, "ally", _classify_building_icon(str(b.get("id", ""))), p, ms, 1)
		for u: Dictionary in sec.get("ally_units", []):
			var p: Vector2 = u.get("pos", Vector2(ms * 0.35, ms * 0.65))
			_add_grid_bucket(buckets, "ally", _classify_unit_icon(str(u.get("id", ""))), p, ms, 1)
		for eb: Dictionary in sec.get("enemy_buildings", []):
			var p: Vector2 = eb.get("pos", Vector2(ms * 0.78, ms * 0.22))
			_add_grid_bucket(buckets, "enemy", _classify_building_icon(str(eb.get("id", ""))), p, ms, 1)
		for eu: Dictionary in sec.get("enemy_units", []):
			var p: Vector2 = eu.get("pos", Vector2(ms * 0.68, ms * 0.32))
			_add_grid_bucket(buckets, "enemy", _classify_unit_icon(str(eu.get("id", ""))), p, ms, 1)
	else:
		for base_ic: Dictionary in _build_default_macro_icons(WorldGrid.sector(sector_id), bool(sec.get("liberated", false)), int(sec.get("enemy_power_est", 10))):
			var key := "%s:%d:%d:%s" % [str(base_ic.side), int(base_ic.gx), int(base_ic.gy), str(base_ic.kind)]
			buckets[key] = base_ic.duplicate(true)

	# 叠加待进场的新空降 MCV 基地车金标
	var pmcv := int(sec.get("pending_airdrop_mcvs", 0))
	if pmcv > 0:
		buckets["ally:1:2:mcv"] = {"gx": 1, "gy": 2, "side": "ally", "kind": "mcv", "count": pmcv}

	# 叠加驻守此战区的己方大地图编队大体兵力图标
	var local_armies := armies_in_sector(st, sector_id)
	if not local_armies.is_empty() and not bool(sec.get("has_snapshot", false)):
		var tk_c := 0
		var inf_c := 0
		for a: Dictionary in local_armies:
			for u: Dictionary in a.get("units", []):
				if _classify_unit_icon(str(u.get("id", ""))) == "infantry":
					inf_c += 1
				else:
					tk_c += 1
		if tk_c > 0:
			buckets["ally:1:1:tank"] = {"gx": 1, "gy": 1, "side": "ally", "kind": "tank", "count": tk_c}
		if inf_c > 0:
			buckets["ally:2:1:infantry"] = {"gx": 2, "gy": 1, "side": "ally", "kind": "infantry", "count": inf_c}

	# 若该敌区正在集结准备突袭某相邻战区，将主力敌军坦克大格子推至朝向目标的边境大格子！
	var ai_beh := str(sec.get("ai_behavior", ""))
	var ai_tgt := str(sec.get("ai_target_sector", ""))
	if ai_beh == "massing" and not ai_tgt.is_empty() and not bool(sec.get("liberated", false)):
		var edge_cell := _border_grid_cell(sector_id, ai_tgt)
		buckets["enemy:%d:%d:tank_mass" % [edge_cell.x, edge_cell.y]] = {
			"gx": edge_cell.x, "gy": edge_cell.y,
			"side": "enemy", "kind": "tank",
			"count": maxi(5, int(sec.get("enemy_power_est", 10)) / 2),
			"massing": true
		}

	# 叠加杀入此战区的敌方跨区进攻纵队图标（精准标在来袭方向边境大格子！）
	for ea: Dictionary in st.get("enemy_armies", []):
		if str(ea.get("sector_id", "")) == sector_id and str(ea.get("state", "")) == "engaging":
			var from_sid := str(ea.get("from_sector", ""))
			var ecell := _border_grid_cell(sector_id, from_sid)
			buckets["enemy:%d:%d:raid" % [ecell.x, ecell.y]] = {
				"gx": ecell.x, "gy": ecell.y,
				"side": "enemy", "kind": "tank",
				"count": int(ea.get("strength", 6)),
				"massing": true
			}

	sec["macro_icons"] = buckets.values()

static func _border_grid_cell(base_sid: String, other_sid: String) -> Vector2i:
	var a := WorldGrid.sector(base_sid)
	var b := WorldGrid.sector(other_sid)
	if a.is_empty() or b.is_empty():
		return Vector2i(2, 1)
	var dx := int(b.col) - int(a.col)
	var dy := int(b.row) - int(a.row)
	if dx > 0: return Vector2i(GRID_COLS - 1, 1)
	if dx < 0: return Vector2i(0, 1)
	if dy < 0: return Vector2i(2, 0)
	if dy > 0: return Vector2i(2, GRID_ROWS - 1)
	return Vector2i(2, 1)

static func _add_grid_bucket(buckets: Dictionary, side: String, kind: String, pos: Vector2, map_size: float, add_cnt: int) -> void:
	var gx := clampi(int(floor((pos.x / map_size) * float(GRID_COLS))), 0, GRID_COLS - 1)
	var gy := clampi(int(floor((pos.y / map_size) * float(GRID_ROWS))), 0, GRID_ROWS - 1)
	var key := "%s:%d:%d:%s" % [side, gx, gy, kind]
	if buckets.has(key):
		buckets[key]["count"] = int(buckets[key].count) + add_cnt
	else:
		buckets[key] = {"gx": gx, "gy": gy, "side": side, "kind": kind, "count": add_cnt}

static func _classify_building_icon(bid: String) -> String:
	if bid in ["GACNST", "NACNST", "YACNST"]: return "base"
	if bid in ["GAREFN", "NAREFN", "YAREFN", "GAOREP", "NAINDP"]: return "refinery"
	if bid in ["GAPILL", "ATESLA", "NASAM", "GTGCAN", "NALASR", "TESLA", "NAFLAK", "NABNKR", "YAGGUN"]: return "defense"
	return "factory"

static func _classify_unit_icon(uid: String) -> String:
	if uid in ["AMCV", "SMCV", "PCV"]: return "mcv"
	if uid in ["CMIN", "HARV", "SMIN"]: return "harvester"
	if uid in ["E1", "E2", "GGI", "FLAKT", "SNIPE", "DESO", "TANY", "BORIS", "JUMPJET", "INIT", "SHK", "CLEG"]: return "infantry"
	return "tank"

static func commander_rank_info(st: Dictionary) -> Dictionary:
	var lib := liberated_count(st)
	var best: Dictionary = COMMANDER_RANKS[0]
	for r: Dictionary in COMMANDER_RANKS:
		if lib >= int(r.min_lib):
			best = r
	var inc_bonus := 0.0
	var e_bonus := 0
	if lib >= 64: inc_bonus = 0.50; e_bonus = 2
	elif lib >= 36: inc_bonus = 0.35; e_bonus = 2
	elif lib >= 18: inc_bonus = 0.25; e_bonus = 1
	elif lib >= 8: inc_bonus = 0.16; e_bonus = 1
	elif lib >= 3: inc_bonus = 0.08; e_bonus = 0
	var out := best.duplicate(true)
	out["income_bonus"] = inc_bonus
	out["energy_bonus"] = e_bonus
	out["liberated"] = lib
	return out

## 邻接补给链连携系数：四邻每多 1 座已解放己方战区，矿产额外 +10%（最高 +40%）
static func sector_synergy_links(st: Dictionary, sid: String) -> int:
	var sectors: Dictionary = st.get("sectors", {})
	var n := 0
	for nb: String in WorldGrid.neighbors(sid):
		var ns: Dictionary = sectors.get(nb, {})
		if bool(ns.get("liberated", false)) or str(ns.get("owner", "")) == "ally":
			n += 1
	return n

## 逐战区回合产矿明细（供结束回合时在每座己方斜战区上方齐齐飘起金色 +$ 飘字！）
static func sector_income_breakdown(st: Dictionary) -> Dictionary:
	var out: Dictionary = {}
	var sectors: Dictionary = st.get("sectors", {})
	var rank_mult := 1.0 + float(commander_rank_info(st).get("income_bonus", 0.0))
	var mult := float(st.get("income_mult", 1.0)) * float(tech_mods().get("tax_mult", 1.0)) * rank_mult
	for row: Dictionary in WorldGrid.all_sectors():
		var sid := str(row.id)
		var sec: Dictionary = sectors.get(sid, {})
		if bool(sec.get("liberated", false)) or str(sec.get("owner", "")) == "ally":
			var base := float(row.get("income_base", 18)) * 16.0
			var refs := int(sec.get("ally_refineries", 0))
			var harvs := int(sec.get("ally_harvesters", 0))
			var syn_mult := 1.0 + float(sector_synergy_links(st, sid)) * 0.10
			out[sid] = maxi(80, int(round((base + float(refs) * 140.0 + float(harvs) * 120.0) * mult * syn_mult)))
	return out

## 每回合总军费产出（已解放战区基础矿产 + 亲手建造的矿场/采矿车 + 科技/强化/军衔加成）
static func turn_income(st: Dictionary) -> int:
	var sum := 0
	for v in sector_income_breakdown(st).values():
		sum += int(v)
	return maxi(320, sum)

## 智能副官一键操作指引（让操作极其简单，新手 3 秒上手！）
static func advisor_hint(st: Dictionary) -> Dictionary:
	if st.is_empty():
		return {}
	if not (st.get("pending_boon", {}) as Dictionary).is_empty():
		return {"kind": "boon", "text": "★ 请先领取解放空投 3 选 1 奖励！", "sector_id": str(st.pending_boon.get("sector_id", "")), "color": "#fde047"}
	if not (st.get("pending_event", {}) as Dictionary).is_empty():
		return {"kind": "event", "text": "📻 收到前线加密电报，请指挥官拍板！", "sector_id": WorldGrid.home_sector_id(), "color": "#38bdf8"}
	var warns: Array = st.get("enemy_warnings", [])
	for w: Dictionary in warns:
		if str(w.get("stage", "")) == "engaging":
			var sid := str(w.get("target_sector", ""))
			return {"kind": "defend", "text": "🔥 紧急迎击：敌军已杀入「%s」，点此定位并放大开战！" % WorldGrid.sector_name(sid), "sector_id": sid, "color": "#f87171"}
	for a: Dictionary in st.get("armies", []):
		if not (a.get("units", []) as Array).is_empty() and int(a.get("moves_left", 0)) > 0:
			var asid := str(a.get("sector_id", ""))
			return {"kind": "move", "text": "⚡ 编队待命：位于「%s」（剩余 %d 格），拖拽流光探索黑幕或进攻！" % [WorldGrid.sector_name(asid), int(a.moves_left)], "sector_id": asid, "army_id": str(a.id), "color": "#38bdf8"}
	if not warns.is_empty():
		var w0: Dictionary = warns[0]
		var wsid := str(w0.get("target_sector", ""))
		return {"kind": "warn", "text": "🚨 预警提示：下回合敌军突袭「%s」，可空降 MCV 设防或结束回合！" % WorldGrid.sector_name(wsid), "sector_id": wsid, "color": "#fbbf24"}
	return {"kind": "end_turn", "text": "▶ 全军已行动完毕！点击「结束回合」领取 +$%d 矿产并推进战局！" % turn_income(st), "sector_id": "", "color": "#4ade80"}

## 触发与处理沉浸式战地无线电随机事件（2 选 1）
static func _maybe_queue_field_event(st: Dictionary) -> void:
	var turn := int(st.get("turn", 1))
	if turn < 2 or (turn % 2) != 0:
		return
	if not (st.get("pending_event", {}) as Dictionary).is_empty() or not (st.get("pending_boon", {}) as Dictionary).is_empty():
		return
	var seen: Array = st.get("events_seen", [])
	var pool: Array = []
	for ev: Dictionary in FIELD_EVENT_POOL:
		if not (str(ev.id) in seen):
			pool.append(ev)
	if pool.is_empty():
		st["events_seen"] = []
		pool = FIELD_EVENT_POOL.duplicate(true)
	var pick: Dictionary = pool[turn % pool.size()].duplicate(true)
	st["pending_event"] = pick

static func resolve_field_event(st: Dictionary, choice_idx: int) -> Dictionary:
	ensure_compat(st)
	var ev: Dictionary = st.get("pending_event", {})
	if ev.is_empty():
		return {"ok": false, "reason": "当前无待处理的战地电报"}
	var choices: Array = ev.get("choices", [])
	if choice_idx < 0 or choice_idx >= choices.size():
		return {"ok": false, "reason": "无效选项"}
	var ch: Dictionary = choices[choice_idx]
	var cost := int(ch.get("cost_funds", 0))
	if cost > 0 and int(st.get("funds", 0)) < cost:
		return {"ok": false, "reason": "军费不足（该选项需 $%d）" % cost}
	st["funds"] = int(st.get("funds", 0)) - cost
	var eff := str(ch.get("effect", ""))
	var is_sov := str(st.get("country", "")) == WorldGrid.FACTION_SOVIET
	var msg := "已执行指挥官命令！"
	match eff:
		"heavy_2":
			_airdrop_units(st, WorldGrid.home_sector_id(), "APOC" if is_sov else "SREF", 2)
			msg = "✈ 黑市商队已秘密交付 2 辆顶级重坦至霜港编队！"
		"energy_and_funds":
			st["command_energy"] = mini(int(st.get("command_energy_max", 4)) + 2, int(st.get("command_energy", 0)) + 2)
			st["funds"] = int(st.get("funds", 0)) + 300
			msg = "⚡ 已查扣充能核心：战略能量 +2、军费 +$300！"
		"reveal_2":
			var rev_cnt := 0
			for row: Dictionary in WorldGrid.all_sectors():
				var sid := str(row.id)
				if not bool(st.sectors[sid].get("explored", false)):
					st.sectors[sid]["explored"] = true
					st.sectors[sid]["visible"] = true
					refresh_sector_macro_icons(st, sid)
					rev_cnt += 1
					if rev_cnt >= 2:
						break
			msg = "📡 密码破译成功：已免费撕开 %d 块黑幕战区的情报！" % rev_cnt
		"jam_and_funds":
			st["funds"] = int(st.get("funds", 0)) + 550
			for sid in st.sectors:
				if not bool(st.sectors[sid].get("liberated", false)):
					st.sectors[sid]["enemy_power_est"] = maxi(4, int(st.sectors[sid].get("enemy_power_est", 10)) - 2)
			msg = "📡 电子欺骗生效：前沿敌军陷入混乱，获情报赏金 +$550！"
		"funds_850":
			st["funds"] = int(st.get("funds", 0)) + 850
			msg = "💰 突击抢采完成：国库立刻入账 +$850！"
		"income_15":
			st["income_mult"] = float(st.get("income_mult", 1.0)) + 0.15
			msg = "⛏ 精炼管网竣工：全境每回合矿产收益永久 +15%！"
		"vet_all":
			if not (st.get("armies", []) as Array).is_empty():
				for u: Dictionary in st.armies[0].get("units", []):
					u["rank"] = mini(2, int(u.get("rank", 0)) + 1)
			msg = "★ 王牌教官特训完成：主力编队全体晋升 1 级老兵！"
		"moves_plus_2":
			for a: Dictionary in st.get("armies", []):
				a["moves_left"] = int(a.get("moves_left", 0)) + 2
			msg = "⚡ 燃油超频完成：全军本回合额外 +2 移动格！"

	(st.events_seen as Array).append(str(ev.get("id", "")))
	st["pending_event"] = {}
	recompute_visibility(st)
	save_state(st)
	return {"ok": true, "message": msg}

## 场外付费空降 1 辆机动基地车（MCV）到己方占领/争夺底盘！
static func can_airdrop_mcv(st: Dictionary, sector_id: String) -> Dictionary:
	ensure_compat(st)
	var sec: Dictionary = st.get("sectors", {}).get(sector_id, {})
	if sec.is_empty():
		return {"ok": false, "reason": "无效战区"}
	var is_owned := bool(sec.get("liberated", false)) or str(sec.get("owner", "")) in ["ally", "contested"]
	if not is_owned:
		return {"ok": false, "reason": "只能向己方已占领或正在争夺的战区底盘空降 MCV"}
	if int(sec.get("pending_airdrop_mcvs", 0)) >= 2:
		return {"ok": false, "reason": "该战区已有 2 辆待展开空降 MCV，请放大进去展开后再增派"}
	var cost := airdrop_mcv_cost()
	if int(st.get("funds", 0)) < cost:
		return {"ok": false, "reason": "军费不足（场外空降 MCV 需要 $%d）" % cost}
	return {"ok": true, "cost": cost}

static func airdrop_mcv_to_sector(st: Dictionary, sector_id: String) -> Dictionary:
	var chk := can_airdrop_mcv(st, sector_id)
	if not bool(chk.get("ok", false)):
		return chk
	var cost := int(chk.get("cost", AIRDROP_MCV_COST))
	st["funds"] = int(st.get("funds", 0)) - cost
	var sec: Dictionary = st.sectors[sector_id]
	sec["pending_airdrop_mcvs"] = int(sec.get("pending_airdrop_mcvs", 0)) + 1
	sec["explored"] = true
	sec["visible"] = true
	(st.airdrop_fx as Array).append({
		"sector_id": sector_id,
		"t": 0.0,
		"dur": 2.2,
		"label": "✈ 空降 MCV 基地车!"
	})
	refresh_sector_macro_icons(st, sector_id)
	save_state(st)
	return {
		"ok": true,
		"cost": cost,
		"message": "✈ 已消耗军费 $%d 向「%s」空降 1 辆 MCV 基地车！放大进入即可立刻展开扩建！" % [cost, WorldGrid.sector_name(sector_id)]
	}

## 回合制调兵：消耗移动格数立刻跨战区行军（平滑滑行表现 + 跨界立刻撕开黑幕！）
static func move_army_to_sector(st: Dictionary, army_id: String, target_sid: String) -> Dictionary:
	ensure_compat(st)
	var army := find_army(st, army_id)
	if army.is_empty():
		return {"ok": false, "reason": "未找到作战编队"}
	var cur_sid := str(army.get("sector_id", ""))
	if cur_sid == target_sid:
		return {"ok": false, "reason": "编队已位于该战区"}
	var path := find_sector_path(cur_sid, target_sid)
	if path.size() < 2:
		return {"ok": false, "reason": "目标战区不可达"}
	var hops := path.size() - 1
	var left := int(army.get("moves_left", 0))
	if left <= 0:
		return {"ok": false, "reason": "该编队本回合行动力已用尽，请点击「结束回合」恢复"}
	# 若目标超过剩余移动格数，则沿最短路径前进至本回合可达的最远一格（极其顺手，不报错卡死！）
	var step_hops := mini(hops, left)
	var actual_sid := cur_sid
	var walked_path: Array[String] = [cur_sid]
	var sectors: Dictionary = st.get("sectors", {})
	var revealed: Array = []
	for i in range(1, step_hops + 1):
		var next_sid := str(path[i])
		actual_sid = next_sid
		walked_path.append(next_sid)
		if sectors.has(next_sid) and not bool(sectors[next_sid].get("explored", false)):
			sectors[next_sid]["explored"] = true
			sectors[next_sid]["visible"] = true
			revealed.append(next_sid)
		# 踏入敌占战区停下准备交战，不盲目穿越敌占区
		if not bool(sectors.get(next_sid, {}).get("liberated", false)):
			step_hops = i
			break

	var prev_pos: Vector2 = army.get("world_pos", WorldGrid.sector_center_grid(cur_sid))
	army["visual_from"] = prev_pos
	army["visual_t"] = 0.0
	army["sector_id"] = actual_sid
	army["world_pos"] = WorldGrid.sector_center_grid(actual_sid)
	army["moves_left"] = maxi(0, left - step_hops)

	var moved_units: Array = army.get("units", [])
	# 派遣立刻生效：从出发地快照/注入队列/热驻留待撤离队列中精准扣除这批单位，绝不允许派走后仍在本地能动！
	queue_sector_departures(st, cur_sid, moved_units)

	var entered_enemy := not bool(sectors.get(actual_sid, {}).get("liberated", false))
	if entered_enemy:
		sectors[actual_sid]["owner"] = "contested"
	# 目的地同步登记到达队列（若目标战区已有历史快照，直接写入 pending_injected_units）
	queue_sector_arrivals(st, actual_sid, moved_units, false)

	refresh_sector_macro_icons(st, cur_sid)
	refresh_sector_macro_icons(st, actual_sid)
	recompute_visibility(st)
	save_state(st)
	return {
		"ok": true,
		"from_sector": cur_sid,
		"arrived_sector": actual_sid,
		"path": walked_path,
		"steps": step_hops,
		"moved_units": moved_units.duplicate(true),
		"revealed": revealed,
		"contested": entered_enemy
	}

## 派遣离开本地战区时立刻生效：先抵消未落地的 pending_injected_units，再从快照 ally_units 扣除，并记入 pending_departed_units 供热驻留实例当场撤离！
static func queue_sector_departures(st: Dictionary, sid: String, units_list: Array) -> void:
	var sec: Dictionary = st.get("sectors", {}).get(sid, {})
	if sec.is_empty() or units_list.is_empty():
		return
	var inj: Array = sec.get("pending_injected_units", [])
	var dep: Array = sec.get("pending_departed_units", [])
	var snap_u: Array = sec.get("ally_units", [])
	var has_snap := bool(sec.get("has_snapshot", false))
	for urow: Dictionary in units_list:
		var uid := str(urow.get("id", ""))
		if uid.is_empty():
			continue
		# 1) 若这批兵刚调来还没进图，先直接抵消 pending_injected_units
		var canceled_inj := false
		for i in range(inj.size() - 1, -1, -1):
			if str((inj[i] as Dictionary).get("id", "")) == uid:
				inj.remove_at(i)
				canceled_inj = true
				break
		if canceled_inj:
			continue
		# 2) 从本地无损快照 ally_units 中同步扣除（防止退回或冷加载把已派走单位重新刷回本地！）
		if has_snap:
			for j in range(snap_u.size() - 1, -1, -1):
				if str((snap_u[j] as Dictionary).get("id", "")) == uid:
					snap_u.remove_at(j)
					break
		# 3) 记入待撤离队列（若该战区处于热驻留，立刻或恢复时从真实战场移除）
		dep.append(uid)
	sec["pending_injected_units"] = inj
	sec["pending_departed_units"] = dep
	if has_snap:
		sec["ally_units"] = snap_u

## 派遣抵达目标战区时登记到达：先抵消刚撤离未落地的 pending_departed_units，再按需压入 pending_injected_units！
static func queue_sector_arrivals(st: Dictionary, sid: String, units_list: Array, force_hot_inject: bool = false) -> void:
	var sec: Dictionary = st.get("sectors", {}).get(sid, {})
	if sec.is_empty() or units_list.is_empty():
		return
	var dep: Array = sec.get("pending_departed_units", [])
	var inj: Array = sec.get("pending_injected_units", [])
	var need_inject := force_hot_inject or bool(sec.get("has_snapshot", false))
	for urow: Dictionary in units_list:
		var uid := str(urow.get("id", ""))
		if uid.is_empty():
			continue
		var canceled_dep := false
		for i in range(dep.size() - 1, -1, -1):
			if str(dep[i]) == uid:
				dep.remove_at(i)
				canceled_dep = true
				break
		if canceled_dep:
			continue
		if need_inject:
			inj.append(urow.duplicate(true))
	sec["pending_departed_units"] = dep
	sec["pending_injected_units"] = inj

## 科技感多格走格子 BFS：精确计算选中编队在当前剩余步数内全部可达战区与最短路径！
static func reachable_sectors_for_army(st: Dictionary, army_id: String) -> Dictionary:
	var out: Dictionary = {}
	var army := find_army(st, army_id)
	if army.is_empty():
		return out
	var left := int(army.get("moves_left", 0))
	if left <= 0:
		return out
	var start_sid := str(army.get("sector_id", ""))
	if start_sid.is_empty():
		return out
	var sectors: Dictionary = st.get("sectors", {})
	var queue: Array = [{"sid": start_sid, "steps": 0, "path": [start_sid]}]
	var best_steps: Dictionary = {start_sid: 0}
	while not queue.is_empty():
		var cur: Dictionary = queue.pop_front()
		var c_sid := str(cur.sid)
		var c_steps := int(cur.steps)
		if c_steps >= left:
			continue
		for nb: String in WorldGrid.neighbors(c_sid):
			var ns := c_steps + 1
			if best_steps.has(nb) and int(best_steps[nb]) <= ns:
				continue
			best_steps[nb] = ns
			var npath: Array = (cur.path as Array).duplicate()
			npath.append(nb)
			var nsec: Dictionary = sectors.get(nb, {})
			var is_lib := bool(nsec.get("liberated", false))
			var is_exp := bool(nsec.get("explored", false))
			out[nb] = {
				"steps": ns,
				"path": npath,
				"attack": not is_lib,
				"unexplored": not is_exp
			}
			# 仅已解放己方战区允许继续跨步穿越；敌占/未知战区抵达即停步交战或探索
			if is_lib and ns < left:
				queue.append({"sid": nb, "steps": ns, "path": npath})
	return out

## 部队分流操作（大世界与小地图均可直接调用）：支持按兵种数量拆分或按兵种均匀对半分兵，并可选原子立刻流光派往目标战区！
static func split_army(st: Dictionary, army_id: String, split_counts: Dictionary = {}, target_sid: String = "") -> Dictionary:
	ensure_compat(st)
	var army := find_army(st, army_id)
	if army.is_empty():
		return {"ok": false, "reason": "未找到可分流的作战编队"}
	var cur_sid := str(army.get("sector_id", WorldGrid.home_sector_id()))
	# 若带目标战区，先做行动力与可达性预校验，绝不提前切碎编队留下原地碎片！
	if not target_sid.is_empty():
		if target_sid == cur_sid:
			return {"ok": false, "reason": "分流目标不能与当前战区相同"}
		if int(army.get("moves_left", 0)) <= 0:
			return {"ok": false, "reason": "该编队本回合行动力已用尽，无法分流出击，请先结束回合"}
		if find_sector_path(cur_sid, target_sid).size() < 2:
			return {"ok": false, "reason": "目标战区不可达"}
	var units: Array = army.get("units", [])
	if units.size() < 2:
		return {"ok": false, "reason": "编队至少需要 2 个单位才能分流"}

	var to_split: Array = []
	var to_keep: Array = []
	if split_counts.is_empty():
		# 按兵种均匀对半拆分（保证留守与分出两路都均衡携带坦克与步兵！）
		var by_type: Dictionary = {}
		for u: Dictionary in units:
			var uid := str(u.get("id", "MTNK"))
			if not by_type.has(uid):
				by_type[uid] = []
			(by_type[uid] as Array).append(u)
		var toggle := 0
		for uid in by_type.keys():
			var grp: Array = by_type[uid]
			for u: Dictionary in grp:
				if (toggle % 2) == 0:
					to_split.append((u as Dictionary).duplicate(true))
				else:
					to_keep.append((u as Dictionary).duplicate(true))
				toggle += 1
	else:
		var rem_need := split_counts.duplicate(true)
		for u: Dictionary in units:
			var uid := str(u.get("id", ""))
			var want := int(rem_need.get(uid, 0))
			if want > 0:
				to_split.append(u.duplicate(true))
				rem_need[uid] = want - 1
			else:
				to_keep.append(u.duplicate(true))

	if to_split.is_empty() or to_keep.is_empty():
		return {"ok": false, "reason": "分流数量无效：留守与分出部队都至少需要保留 1 个单位"}

	army["units"] = to_keep
	var nid := int(st.get("next_army_id", 2))
	st["next_army_id"] = nid + 1
	var new_id := "army_%d" % nid
	var new_army := {
		"id": new_id,
		"name": "第%d分流突击群" % nid,
		"short": "%d分队" % nid,
		"sector_id": cur_sid,
		"world_pos": WorldGrid.sector_center_grid(cur_sid),
		"visual_from": WorldGrid.sector_center_grid(cur_sid),
		"visual_t": 1.0,
		"moves_left": int(army.get("moves_left", army_max_moves())),
		"moves_max": int(army.get("moves_max", army_max_moves())),
		"units": to_split
	}
	(st.armies as Array).append(new_army)
	refresh_sector_macro_icons(st, cur_sid)

	var move_info: Dictionary = {}
	if not target_sid.is_empty() and target_sid != cur_sid:
		move_info = move_army_to_sector(st, new_id, target_sid)
	else:
		save_state(st)

	return {
		"ok": true,
		"new_army_id": new_id,
		"from_sector": cur_sid,
		"split_count": to_split.size(),
		"kept_count": to_keep.size(),
		"split_units": to_split.duplicate(true),
		"moved": move_info,
		"message": "✂ 已分流拆出 %d 个单位（留守 %d）！" % [to_split.size(), to_keep.size()]
	}

## 统计单支编队的精确可分流兵种明细（杜绝拿全区多队总和拆分单队导致报错！）
static func army_unit_breakdown(army: Dictionary) -> Array:
	var counts: Dictionary = {}
	for u: Dictionary in army.get("units", []):
		var uid := str(u.get("id", "MTNK"))
		counts[uid] = int(counts.get(uid, 0)) + 1
	var out: Array = []
	for uid in counts.keys():
		out.append({"id": str(uid), "count": int(counts[uid]), "kind": _classify_unit_icon(str(uid))})
	out.sort_custom(func(a, b): return int(a.count) > int(b.count))
	return out

## 一键合编同一战区内的多支机动编队（消除碎片编队）
static func merge_armies_in_sector(st: Dictionary, sector_id: String) -> Dictionary:
	ensure_compat(st)
	var local := armies_in_sector(st, sector_id)
	if local.size() < 2:
		return {"ok": false, "reason": "当前战区不足 2 支编队，无需合编"}
	var main_a: Dictionary = local[0]
	var min_mv := int(main_a.get("moves_left", 0))
	var merged_cnt := 0
	for i in range(1, local.size()):
		var sub: Dictionary = local[i]
		min_mv = mini(min_mv, int(sub.get("moves_left", 0)))
		for u: Dictionary in sub.get("units", []):
			(main_a.units as Array).append(u.duplicate(true))
			merged_cnt += 1
		sub["units"] = []
	main_a["moves_left"] = min_mv
	var kept: Array = []
	for a: Dictionary in st.get("armies", []):
		if not (a.get("units", []) as Array).is_empty():
			kept.append(a)
	st["armies"] = kept
	refresh_sector_macro_icons(st, sector_id)
	save_state(st)
	return {
		"ok": true,
		"main_army_id": str(main_a.id),
		"total_units": (main_a.units as Array).size(),
		"message": "🔗 已将同战区多支编队合编为「%s」（共 %d 单位）！" % [str(main_a.name), (main_a.units as Array).size()]
	}

## 返回编队主力代表兵种 ID（用于直接显示红警真实兵种小图标，告别文字方块！）
static func army_lead_unit_id(army: Dictionary) -> String:
	var prio := ["APOC", "SREF", "MGTK", "KROV", "AMCV", "SMCV", "HTNK", "MTNK", "TTNK", "FV", "HTK", "TANY", "BORIS", "E1", "E2"]
	var units: Array = army.get("units", [])
	var best_idx := 999
	var best_uid := "MTNK"
	for u: Dictionary in units:
		var uid := str(u.get("id", "MTNK"))
		var idx := prio.find(uid)
		if idx != -1 and idx < best_idx:
			best_idx = idx
			best_uid = uid
		elif best_idx == 999:
			best_uid = uid
	return best_uid

## 统计指定战区内己方作战编队的兵种明细（供右侧交互式小地图与分流滑块面板使用）
static func sector_unit_breakdown(st: Dictionary, sector_id: String) -> Array:
	var counts: Dictionary = {}
	for a: Dictionary in armies_in_sector(st, sector_id):
		for u: Dictionary in a.get("units", []):
			var uid := str(u.get("id", "MTNK"))
			counts[uid] = int(counts.get(uid, 0)) + 1
	var out: Array = []
	for uid in counts.keys():
		out.append({"id": str(uid), "count": int(counts[uid]), "kind": _classify_unit_icon(str(uid))})
	out.sort_custom(func(a, b): return int(a.count) > int(b.count))
	return out

## 消耗 1 点战略能量呼叫低轨卫星扫描撕开黑幕（露出敌军大格子方位与 AI 意图！）
static func scout_sector(st: Dictionary, target_sid: String) -> Dictionary:
	ensure_compat(st)
	var sectors: Dictionary = st.get("sectors", {})
	if not sectors.has(target_sid):
		return {"ok": false, "reason": "无效战区"}
	if int(st.get("command_energy", 0)) < SCOUT_ENERGY_COST:
		return {"ok": false, "reason": "战略能量不足（卫星扫描需 %d⚡，结束回合自动回复）" % SCOUT_ENERGY_COST}
	st["command_energy"] = int(st.get("command_energy", 0)) - SCOUT_ENERGY_COST
	sectors[target_sid]["explored"] = true
	sectors[target_sid]["visible"] = true
	refresh_sector_macro_icons(st, target_sid)
	save_state(st)
	return {"ok": true, "message": "📡 卫星已扫开「%s」黑幕，已呈现敌军大格子方位与当前 AI 动向！" % WorldGrid.sector_name(target_sid)}

## 遗产战略指令：消耗 2 点战略能量对已探敌区发动轨道轰炸，大幅削弱守军！
static func orbital_strike_sector(st: Dictionary, target_sid: String) -> Dictionary:
	ensure_compat(st)
	var sec: Dictionary = st.get("sectors", {}).get(target_sid, {})
	if sec.is_empty() or not bool(sec.get("explored", false)):
		return {"ok": false, "reason": "只能对已侦察的敌方战区发动轨道轰炸"}
	if bool(sec.get("liberated", false)):
		return {"ok": false, "reason": "不能轰炸已解放战区"}
	if int(st.get("command_energy", 0)) < ORBITAL_ENERGY_COST:
		return {"ok": false, "reason": "战略能量不足（轨道轰炸需 %d⚡）" % ORBITAL_ENERGY_COST}
	st["command_energy"] = int(st.get("command_energy", 0)) - ORBITAL_ENERGY_COST
	sec["orbital_weakened"] = true
	sec["superweapon_hp_ratio"] = minf(float(sec.get("superweapon_hp_ratio", 1.0)), 0.55)
	sec["enemy_power_est"] = maxi(2, int(round(float(sec.get("enemy_power_est", 10)) * 0.55)))
	sec["ai_behavior_label"] = "☄ 遭轨道重创"
	refresh_sector_macro_icons(st, target_sid)
	save_state(st)
	return {"ok": true, "message": "☄ 轨道轰炸命中「%s」！该战区敌军已遭重创，现在放大进入可轻松平推！" % WorldGrid.sector_name(target_sid)}

## 超时空战略跃迁（2⚡）：跨 108 格全图瞬间传送选中编队至任意已探索战区（不耗移动格，且出发地立刻扣除！）
static func chrono_warp_army(st: Dictionary, army_id: String, target_sid: String) -> Dictionary:
	ensure_compat(st)
	var army := find_army(st, army_id)
	if army.is_empty():
		return {"ok": false, "reason": "请先选中一支机动编队"}
	var cur_sid := str(army.get("sector_id", ""))
	if cur_sid == target_sid:
		return {"ok": false, "reason": "编队已位于目标战区"}
	var sec: Dictionary = st.get("sectors", {}).get(target_sid, {})
	if sec.is_empty() or not bool(sec.get("explored", false)):
		return {"ok": false, "reason": "超时空跃迁只能锁定已侦察（非纯黑幕）的战区坐标"}
	if int(st.get("command_energy", 0)) < CHRONO_ENERGY_COST:
		return {"ok": false, "reason": "战略能量不足（超时空跃迁需 %d⚡）" % CHRONO_ENERGY_COST}

	st["command_energy"] = int(st.get("command_energy", 0)) - CHRONO_ENERGY_COST
	var moved_units: Array = (army.get("units", []) as Array).duplicate(true)
	army["visual_from"] = WorldGrid.sector_center_grid(cur_sid)
	army["visual_t"] = 0.0
	army["sector_id"] = target_sid
	army["world_pos"] = WorldGrid.sector_center_grid(target_sid)

	queue_sector_departures(st, cur_sid, moved_units)
	if not bool(sec.get("liberated", false)):
		sec["owner"] = "contested"
	queue_sector_arrivals(st, target_sid, moved_units, false)

	refresh_sector_macro_icons(st, cur_sid)
	refresh_sector_macro_icons(st, target_sid)
	recompute_visibility(st)
	save_state(st)
	return {
		"ok": true,
		"from_sector": cur_sid,
		"arrived_sector": target_sid,
		"moved_units": moved_units,
		"message": "🌀 超时空跃迁完成！「%s」已跨图瞬移至「%s」（原驻地已同步撤离）！" % [str(army.get("name", "主力")), WorldGrid.sector_name(target_sid)]
	}

## 阵营终极战略超武（3⚡）：盟军 ⚡ 闪电风暴 / 苏军 ☢ 战术核弹（直削至 35% 并直接粉碎该区敌军集结突袭！）
static func superweapon_strike_sector(st: Dictionary, target_sid: String) -> Dictionary:
	ensure_compat(st)
	var sec: Dictionary = st.get("sectors", {}).get(target_sid, {})
	if sec.is_empty() or not bool(sec.get("explored", false)):
		return {"ok": false, "reason": "只能对已侦察的敌方战区释放终极战略超武"}
	if bool(sec.get("liberated", false)):
		return {"ok": false, "reason": "不能轰击已解放己方战区"}
	if int(st.get("command_energy", 0)) < SUPERWEAPON_ENERGY_COST:
		return {"ok": false, "reason": "战略能量不足（终极战略超武需 %d⚡）" % SUPERWEAPON_ENERGY_COST}

	var is_sov := str(st.get("country", "")) == WorldGrid.FACTION_SOVIET
	st["command_energy"] = int(st.get("command_energy", 0)) - SUPERWEAPON_ENERGY_COST
	sec["orbital_weakened"] = true
	sec["superweapon_hp_ratio"] = 0.35
	sec["enemy_power_est"] = maxi(1, int(round(float(sec.get("enemy_power_est", 10)) * 0.38)))
	sec["ai_behavior"] = "stunned"
	sec["ai_behavior_label"] = "☢ 遭核爆瘫痪" if is_sov else "⚡ 遭闪电重创"
	sec["ai_target_sector"] = ""

	# 直接打断从该战区集结待发的敌军突袭预警！
	var disrupted := false
	var keep_ea: Array = []
	for ea: Dictionary in st.get("enemy_armies", []):
		if str(ea.get("from_sector", "")) == target_sid and str(ea.get("state", "")) == "preparing":
			disrupted = true
			continue
		keep_ea.append(ea)
	st["enemy_armies"] = keep_ea
	var keep_w: Array = []
	for w: Dictionary in st.get("enemy_warnings", []):
		if str(w.get("from_sector", "")) == target_sid and str(w.get("stage", "")) == "preparing":
			continue
		keep_w.append(w)
	st["enemy_warnings"] = keep_w

	refresh_sector_macro_icons(st, target_sid)
	save_state(st)
	var sw_name := "☢ 战术核弹" if is_sov else "⚡ 闪电风暴"
	var extra := "，并彻底粉碎了其下回合突袭集结！" if disrupted else "！"
	return {
		"ok": true,
		"kind": "nuke" if is_sov else "lightning",
		"disrupted": disrupted,
		"message": "%s 直击「%s」！敌军残血直压至 35%%%s" % [sw_name, WorldGrid.sector_name(target_sid), extra]
	}

static func _unit_power_weight(uid: String, rank: int) -> float:
	var base := 1.0
	if uid in ["APOC", "SREF", "MGTK", "KROV", "DRED", "CARRIER"]: base = 3.1
	elif uid in ["HTNK", "MTNK", "TTNK", "TNKD", "DEST", "SUB"]: base = 1.9
	elif uid in ["FV", "HTK", "TANY", "BORIS", "JUMPJET"]: base = 1.4
	elif uid in ["AMCV", "SMCV"]: base = 0.6
	else: base = 0.9
	return base * (1.0 + float(clampi(rank, 0, 2)) * 0.25)

## 预演大世界「⚔ 闪电突袭」快攻胜率（让玩家自由选择：大地图炮火快推 或 亲自进原地图微操！）
static func preview_blitz_raid(st: Dictionary, sector_id: String) -> Dictionary:
	ensure_compat(st)
	var sec: Dictionary = st.get("sectors", {}).get(sector_id, {})
	if sec.is_empty() or not bool(sec.get("explored", false)):
		return {"ok": false, "reason": "战区未侦察"}
	if bool(sec.get("liberated", false)) and enemy_armies_engaging_sector(st, sector_id).is_empty():
		return {"ok": false, "reason": "该战区已解放且无敌军"}
	var local := armies_in_sector(st, sector_id)
	if local.is_empty():
		return {"ok": false, "reason": "请先派遣我军编队进入该战区，再发动闪电突袭"}
	var ally_pow := 0.0
	var unit_cnt := 0
	for a: Dictionary in local:
		for u: Dictionary in a.get("units", []):
			ally_pow += _unit_power_weight(str(u.get("id", "MTNK")), int(u.get("rank", 0)))
			unit_cnt += 1
	var tmods := tech_mods()
	ally_pow *= (1.0 + float(tmods.get("attack_bonus", 0.0)) + float(tmods.get("hp_bonus", 0.0)) * 0.5)
	var enemy_est := maxi(2, int(sec.get("enemy_power_est", 10)))
	for ea: Dictionary in enemy_armies_engaging_sector(st, sector_id):
		enemy_est += int(ea.get("strength", 6))
	var sdef := WorldGrid.sector(sector_id)
	var diff_mult := 1.0 + float(int(sdef.get("difficulty", 0))) * 0.16
	var enemy_pow := float(enemy_est) * 1.35 * diff_mult
	var ratio := ally_pow / maxf(1.0, enemy_pow)
	var win_chance := clampi(int(round(clampf(ratio * 58.0, 12.0, 96.0))), 12, 96)
	return {
		"ok": true,
		"ally_power": int(round(ally_pow)),
		"enemy_power": int(round(enemy_pow)),
		"unit_count": unit_cnt,
		"win_chance": win_chance,
		"expected_win": ratio >= 0.92
	}

## 执行大世界「⚔ 闪电突袭」快攻结算（无需切图，大地图炮火火球演出直出战果与 3 选 1 奖励！）
static func execute_blitz_raid(st: Dictionary, sector_id: String) -> Dictionary:
	var prev := preview_blitz_raid(st, sector_id)
	if not bool(prev.get("ok", false)):
		return prev
	var sec: Dictionary = st.sectors[sector_id]
	var local := armies_in_sector(st, sector_id)
	var ally_p := float(prev.ally_power)
	var enemy_p := float(prev.enemy_power)
	var ratio := ally_p / maxf(1.0, enemy_p)
	var victory := ratio >= 0.92

	var loss_frac := clampf(0.10 / maxf(0.5, ratio), 0.0, 0.35) if victory else clampf(0.28 + 0.18 * (1.0 - ratio), 0.20, 0.50)
	var total_lost := 0
	var lost_units_for_hot: Array = []
	for a: Dictionary in local:
		var units: Array = a.get("units", [])
		var drop_n := mini(maxi(0, units.size() - (1 if victory else 0)), int(floor(float(units.size()) * loss_frac)))
		for _k in drop_n:
			if units.is_empty():
				break
			var rem: Dictionary = units.pop_back()
			lost_units_for_hot.append(rem)
			total_lost += 1
		a["units"] = units
		a["moves_left"] = 0

	var kept_armies: Array = []
	for a: Dictionary in st.get("armies", []):
		if not (a.get("units", []) as Array).is_empty():
			kept_armies.append(a)
	st["armies"] = kept_armies

	if not lost_units_for_hot.is_empty():
		queue_sector_departures(st, sector_id, lost_units_for_hot)

	var just_liberated := false
	if victory:
		var was_lib := bool(sec.get("liberated", false))
		sec["liberated"] = true
		sec["owner"] = "ally"
		sec["enemy_power_est"] = 0
		sec["enemy_buildings"] = []
		sec["enemy_units"] = []
		sec["ai_behavior"] = "idle"
		sec["ai_behavior_label"] = ""
		sec["orbital_weakened"] = false
		sec["superweapon_hp_ratio"] = 1.0
		var clean_ea: Array = []
		for ea: Dictionary in st.get("enemy_armies", []):
			if str(ea.get("sector_id", "")) != sector_id or str(ea.get("state", "")) != "engaging":
				clean_ea.append(ea)
		st["enemy_armies"] = clean_ea
		var clean_w: Array = []
		for w: Dictionary in st.get("enemy_warnings", []):
			if str(w.get("target_sector", "")) != sector_id or str(w.get("stage", "")) != "engaging":
				clean_w.append(w)
		st["enemy_warnings"] = clean_w
		just_liberated = not was_lib
		if just_liberated:
			var sdef := WorldGrid.sector(sector_id)
			var bonus := 600 if str(sdef.get("mode", "1v1")) == "1v1" else 950
			st["funds"] = int(st.get("funds", 0)) + bonus
			if sector_id == WorldGrid.hq_sector_id():
				st["phase"] = "victory"
			else:
				_queue_boon_choice(st, sector_id)
	else:
		sec["enemy_power_est"] = maxi(2, int(round(float(sec.get("enemy_power_est", 10)) * 0.65)))
		sec["owner"] = "contested"

	refresh_sector_macro_icons(st, sector_id)
	recompute_visibility(st)
	save_state(st)
	return {
		"ok": true,
		"victory": victory,
		"just_liberated": just_liberated,
		"losses": total_lost,
		"lost_units": lost_units_for_hot,
		"message": ("★ 闪电突袭大捷！「%s」一举解放（战损 %d）！" % [WorldGrid.sector_name(sector_id), total_lost]) if victory else ("⚔ 闪电突袭重创敌军 35%%（我方战损 %d），可增援再攻或放大亲自收割！" % total_lost)
	}

static func quick_reinforce_army(st: Dictionary, army_id: String) -> Dictionary:
	var army := find_army(st, army_id)
	if army.is_empty():
		return {"ok": false, "reason": "请先选中一支作战编队"}
	if int(st.get("funds", 0)) < REINFORCE_COST:
		return {"ok": false, "reason": "军费不足（增援 3 辆主力坦克需 $%d）" % REINFORCE_COST}
	st["funds"] = int(st.get("funds", 0)) - REINFORCE_COST
	var tk := "HTNK" if str(st.get("country", "")) == WorldGrid.FACTION_SOVIET else "MTNK"
	for _i in 3:
		(army.units as Array).append({"id": tk, "hp": 1.0, "rank": 0})
	refresh_sector_macro_icons(st, str(army.get("sector_id", "")))
	save_state(st)
	return {"ok": true, "message": "已向「%s」增援 3 辆主力坦克！" % str(army.get("name", ""))}

## 结束回合：统一结算产矿军费、恢复编队移动力与战略能量、推进敌军 AI 进攻与黑幕预警！
static func end_turn(st: Dictionary) -> Dictionary:
	ensure_compat(st)
	if str(st.get("phase", "")) != "active":
		return {"ok": false, "reason": "当前战局已结束"}
	if not (st.get("pending_boon", {}) as Dictionary).is_empty():
		return {"ok": false, "reason": "请先领取待选的 3 选 1 战地空投奖励"}

	var next_turn := int(st.get("turn", 1)) + 1
	st["turn"] = next_turn
	var per_sector_inc := sector_income_breakdown(st)
	var gain := turn_income(st)
	st["funds"] = int(st.get("funds", 0)) + gain
	var rinfo := commander_rank_info(st)
	var emax := int(st.get("command_energy_max", 4)) + int(rinfo.get("energy_bonus", 0))
	st["command_energy"] = mini(emax, int(st.get("command_energy", 0)) + 2)

	var max_mv := army_max_moves()
	for a: Dictionary in st.get("armies", []):
		a["moves_max"] = max_mv
		a["moves_left"] = max_mv

	var events: Array[String] = ["第 %d 回合：全境矿场与领地入账 +$%d，全军行动力与战略能量已恢复。" % [next_turn, gain]]

	# 敌方战略 AI 回合：执行已预警进攻 + 发起新一轮黑幕/前沿预警！
	_run_enemy_ai_turn(st, events)

	# 周期触发沉浸式战地无线电随机事件（2 选 1）
	_maybe_queue_field_event(st)

	if next_turn > int(st.get("max_turns", MAX_TURNS)) and not bool(st.sectors.get(WorldGrid.hq_sector_id(), {}).get("liberated", false)):
		st["phase"] = "defeat"
		events.append("已达最大回合上限，未能攻克铁幕总司令部。")

	st["turn_log"] = events
	recompute_visibility(st)
	save_state(st)
	return {"ok": true, "turn": next_turn, "income": gain, "sector_incomes": per_sector_inc, "events": events}

static func _run_enemy_ai_turn(st: Dictionary, events: Array[String]) -> void:
	var sectors: Dictionary = st.get("sectors", {})
	var kept_ea: Array = []
	var warnings: Array = []

	# 1) 上回合处于预警集结态（preparing）的敌军，本回合正式杀入我方目标战区！
	for ea: Dictionary in st.get("enemy_armies", []):
		var e_state := str(ea.get("state", "preparing"))
		var src_sid := str(ea.get("from_sector", ""))
		var tgt_sid := str(ea.get("target_sector", ""))
		if not sectors.has(src_sid) or not sectors.has(tgt_sid):
			continue
		if e_state == "preparing":
			if bool(sectors[src_sid].get("liberated", false)):
				continue  # 出发地已被我方提前端掉！
			ea["state"] = "engaging"
			ea["sector_id"] = tgt_sid
			ea["world_pos"] = WorldGrid.sector_center_grid(tgt_sid)
			sectors[tgt_sid]["owner"] = "contested"
			sectors[src_sid]["ai_behavior"] = "fortify"
			sectors[src_sid]["ai_behavior_label"] = "⚙ 补充守军"
			sectors[src_sid]["ai_target_sector"] = ""
			refresh_sector_macro_icons(st, tgt_sid)
			events.append("🔥 敌袭爆发：「%s」方向敌军装甲突击群已杀入「%s」！请滚轮放大进入现场迎击！" % [
				_direction_label(tgt_sid, src_sid), WorldGrid.sector_name(tgt_sid)
			])
			warnings.append({
				"id": str(ea.id),
				"from_sector": src_sid,
				"target_sector": tgt_sid,
				"from_shroud": false,
				"stage": "engaging",
				"dir_label": _direction_label(tgt_sid, src_sid)
			})
			kept_ea.append(ea)
		elif e_state == "engaging":
			if bool(sectors[tgt_sid].get("liberated", false)) and str(sectors[tgt_sid].get("owner", "")) == "ally":
				continue
			warnings.append({
				"id": str(ea.id),
				"from_sector": src_sid,
				"target_sector": tgt_sid,
				"from_shroud": false,
				"stage": "engaging",
				"dir_label": _direction_label(tgt_sid, src_sid)
			})
			kept_ea.append(ea)

	st["enemy_armies"] = kept_ea

	# 2) 敌方 AI 多态战略行为：后方增援前线、扩建重工、构筑工事，并从前沿（含黑幕区！）发起提前 1 回合的进攻预警！
	var frontline_enemy_sids: Array[String] = []
	var candidates: Array = []
	for row: Dictionary in WorldGrid.all_sectors():
		var sid := str(row.id)
		var sec: Dictionary = sectors.get(sid, {})
		if bool(sec.get("liberated", false)) or str(sec.get("owner", "")) == "ally":
			continue
		var touches_ally := false
		for nb: String in WorldGrid.neighbors(sid):
			var nsec: Dictionary = sectors.get(nb, {})
			if bool(nsec.get("liberated", false)) or str(nsec.get("owner", "")) == "ally":
				touches_ally = true
				candidates.append({"from": sid, "to": nb})
		if touches_ally:
			frontline_enemy_sids.append(sid)
			sec["enemy_power_est"] = mini(36, int(sec.get("enemy_power_est", 10)) + 1)
			if str(sec.get("ai_behavior", "")) != "massing":
				sec["ai_behavior"] = "building"
				sec["ai_behavior_label"] = "⚙ 扩建重工(%d)" % int(sec.enemy_power_est)
		else:
			# 纵深敌区：周期性向邻接的前沿敌区调兵增援，或强化本区工事
			var reinf_nb := ""
			for nb2: String in WorldGrid.neighbors(sid):
				if nb2 in frontline_enemy_sids:
					reinf_nb = nb2
					break
			if not reinf_nb.is_empty() and int(sec.get("enemy_power_est", 10)) > 8:
				sec["enemy_power_est"] = maxi(6, int(sec.enemy_power_est) - 1)
				sectors[reinf_nb]["enemy_power_est"] = mini(36, int(sectors[reinf_nb].get("enemy_power_est", 10)) + 2)
				sec["ai_behavior"] = "reinforcing"
				sec["ai_behavior_label"] = "➡ 增援→" + WorldGrid.sector_name(reinf_nb).left(4)
				sec["ai_target_sector"] = reinf_nb
			else:
				sec["enemy_power_est"] = mini(36, int(sec.get("enemy_power_est", 10)) + 1)
				sec["ai_behavior"] = "fortify"
				sec["ai_behavior_label"] = "🛡 构筑工事(%d)" % int(sec.enemy_power_est)
				sec["ai_target_sector"] = ""
		refresh_sector_macro_icons(st, sid)

	if kept_ea.size() < 3 and not candidates.is_empty():
		var rng := RandomNumberGenerator.new()
		rng.seed = int(hash(str(int(st.get("turn", 1))) + "_" + str(int(st.get("next_enemy_raid_id", 1)))))
		var pick: Dictionary = candidates[rng.randi_range(0, candidates.size() - 1)]
		var from_sid := str(pick.from)
		var to_sid := str(pick.to)
		var dup := false
		for ea0: Dictionary in st.enemy_armies:
			if str(ea0.get("target_sector", "")) == to_sid:
				dup = true
				break
		if not dup:
			var rid := int(st.get("next_enemy_raid_id", 1))
			st["next_enemy_raid_id"] = rid + 1
			var strength := mini(12, 5 + int(st.get("turn", 1)) / 3)
			var new_ea := {
				"id": "eraid_%d" % rid,
				"name": "铁幕第%d装甲突击群" % rid,
				"from_sector": from_sid,
				"target_sector": to_sid,
				"sector_id": from_sid,
				"world_pos": WorldGrid.sector_center_grid(from_sid),
				"state": "preparing",
				"strength": strength
			}
			(st.enemy_armies as Array).append(new_ea)
			sectors[from_sid]["ai_behavior"] = "massing"
			sectors[from_sid]["ai_behavior_label"] = "⚠ 下回合突袭→" + WorldGrid.sector_name(to_sid).left(4)
			sectors[from_sid]["ai_target_sector"] = to_sid
			refresh_sector_macro_icons(st, from_sid)
			var from_shroud := not bool(sectors[from_sid].get("explored", false))
			var dir_txt := _direction_label(to_sid, from_sid)
			warnings.append({
				"id": str(new_ea.id),
				"from_sector": from_sid,
				"target_sector": to_sid,
				"from_shroud": from_shroud,
				"stage": "preparing",
				"dir_label": dir_txt
			})
			if from_shroud:
				events.append("🚨 黑幕雷达预警：%s黑幕深处侦测到敌军装甲集结，下回合将突袭「%s」！" % [dir_txt, WorldGrid.sector_name(to_sid)])
			else:
				events.append("⚠ 敌情动向：「%s」敌军正在边境大格子集结突击群，下回合将进攻「%s」！" % [WorldGrid.sector_name(from_sid), WorldGrid.sector_name(to_sid)])

	st["enemy_warnings"] = warnings

static func _direction_label(base_sid: String, threat_sid: String) -> String:
	var a := WorldGrid.sector(base_sid)
	var b := WorldGrid.sector(threat_sid)
	if a.is_empty() or b.is_empty(): return "前线"
	var dx := int(b.col) - int(a.col)
	var dy := int(b.row) - int(a.row)
	if dx > 0: return "东侧"
	if dx < 0: return "西侧"
	if dy < 0: return "北侧"
	if dy > 0: return "南侧"
	return "前沿"

## 仅推进视觉滑行插值与空降特效（回合制大世界不自动扣时间、不制造催促焦虑！）
static func tick_visual_fx(st: Dictionary, dt: float) -> bool:
	var dirty := false
	for a: Dictionary in st.get("armies", []):
		var vt := float(a.get("visual_t", 1.0))
		if vt < 1.0:
			a["visual_t"] = minf(1.0, vt + dt * 2.6)
			dirty = true
	var fxs: Array = st.get("airdrop_fx", [])
	if not fxs.is_empty():
		var keep: Array = []
		for fx: Dictionary in fxs:
			fx["t"] = float(fx.get("t", 0.0)) + dt
			if float(fx.t) < float(fx.get("dur", 2.2)):
				keep.append(fx)
		st["airdrop_fx"] = keep
		dirty = true
	return dirty

## 退出战区：100% 无损保存全部建筑坐标/血量与单位快照 + 刷新 4×3 大格子缩略图标 + 解放弹出 3 选 1 奖励！
static func apply_sector_exit_snapshot(st: Dictionary, sector_id: String, snapshot: Dictionary) -> Dictionary:
	ensure_compat(st)
	var sectors: Dictionary = st.get("sectors", {})
	if not sectors.has(sector_id):
		return {"ok": false, "reason": "无效战区"}
	var sec: Dictionary = sectors[sector_id]
	var was_liberated := bool(sec.get("liberated", false))

	var ally_b: Array = snapshot.get("ally_buildings", [])
	var ally_u: Array = snapshot.get("ally_units", [])
	var enemy_b: Array = snapshot.get("enemy_buildings", [])
	var enemy_u: Array = snapshot.get("enemy_units", [])
	var ally_losses := int(snapshot.get("ally_losses", 0))
	var enemy_kills := int(snapshot.get("enemy_kills", 0))
	var remaining_funds := int(snapshot.get("remaining_funds", int(st.get("funds", 0))))
	var map_sz := float(snapshot.get("map_size", 2400.0))

	sec["has_snapshot"] = true
	sec["explored"] = true
	sec["visible"] = true
	sec["pending_airdrop_mcvs"] = 0
	sec["pending_injected_units"] = []
	sec["pending_departed_units"] = []
	sec["orbital_weakened"] = false
	sec["superweapon_hp_ratio"] = 1.0
	sec["ally_buildings"] = ally_b.duplicate(true)
	sec["ally_units"] = ally_u.duplicate(true)
	sec["enemy_buildings"] = enemy_b.duplicate(true)
	sec["enemy_units"] = enemy_u.duplicate(true)
	sec["battle_count"] = int(sec.get("battle_count", 0)) + 1

	var ref_cnt := 0
	for b: Dictionary in ally_b:
		if str(b.get("id", "")) in ["GAREFN", "NAREFN", "YAREFN", "GAOREP", "NAINDP"]:
			ref_cnt += 1
	var harv_cnt := 0
	var combat_units: Array = []
	for u: Dictionary in ally_u:
		var uid := str(u.get("id", ""))
		if uid in ["CMIN", "HARV", "SMIN"]:
			harv_cnt += 1
		else:
			combat_units.append({"id": uid, "hp": float(u.get("hp", 1.0)), "rank": int(u.get("rank", 0))})
	sec["ally_refineries"] = ref_cnt
	sec["ally_harvesters"] = harv_cnt

	var local_armies := armies_in_sector(st, sector_id)
	if not local_armies.is_empty():
		local_armies[0]["units"] = combat_units.duplicate(true)
		for i in range(1, local_armies.size()):
			local_armies[i]["units"] = []
		var kept_armies: Array = []
		for a: Dictionary in st.get("armies", []):
			if not (a.get("units", []) as Array).is_empty():
				kept_armies.append(a)
		if kept_armies.is_empty() and not combat_units.is_empty():
			kept_armies.append(local_armies[0])
		st["armies"] = kept_armies
	elif not combat_units.is_empty():
		var nid := int(st.get("next_army_id", 2))
		st["next_army_id"] = nid + 1
		var max_mv := army_max_moves()
		(st.armies as Array).append({
			"id": "army_%d" % nid,
			"name": "第%d战区合成群" % nid,
			"short": "%d群" % nid,
			"sector_id": sector_id,
			"world_pos": WorldGrid.sector_center_grid(sector_id),
			"visual_from": WorldGrid.sector_center_grid(sector_id),
			"visual_t": 1.0,
			"moves_left": max_mv,
			"moves_max": max_mv,
			"units": combat_units
		})

	st["funds"] = maxi(0, remaining_funds)

	var enemy_rem := enemy_b.size() + enemy_u.size()
	sec["enemy_power_est"] = enemy_rem
	var now_liberated := bool(snapshot.get("liberated", false)) or (enemy_rem == 0 and (not ally_b.is_empty() or not ally_u.is_empty()))
	if now_liberated:
		sec["liberated"] = true
		sec["owner"] = "ally"
		sec["ai_behavior"] = "idle"
		sec["ai_behavior_label"] = ""
		var clean_ea: Array = []
		for ea: Dictionary in st.get("enemy_armies", []):
			if str(ea.get("sector_id", "")) != sector_id or str(ea.get("state", "")) != "engaging":
				clean_ea.append(ea)
		st["enemy_armies"] = clean_ea
		var clean_w: Array = []
		for w: Dictionary in st.get("enemy_warnings", []):
			if str(w.get("target_sector", "")) != sector_id or str(w.get("stage", "")) != "engaging":
				clean_w.append(w)
		st["enemy_warnings"] = clean_w
	elif not ally_b.is_empty() or not ally_u.is_empty():
		sec["owner"] = "contested"
	else:
		sec["liberated"] = false
		sec["owner"] = "enemy"

	refresh_sector_macro_icons(st, sector_id, map_sz)

	var just_liberated := now_liberated and not was_liberated
	var summary := "「%s」已无损保存（建筑 %d · 部队 %d · 击毁 %d · 战损 %d）" % [
		WorldGrid.sector_name(sector_id), ally_b.size(), ally_u.size(), enemy_kills, ally_losses
	]
	sec["last_summary"] = summary
	st["last_settlement"] = summary

	if just_liberated:
		var sdef := WorldGrid.sector(sector_id)
		var bonus := 600 if str(sdef.get("mode", "1v1")) == "1v1" else 950
		st["funds"] = int(st.get("funds", 0)) + bonus
		if sector_id == WorldGrid.hq_sector_id():
			st["phase"] = "victory"
		else:
			_queue_boon_choice(st, sector_id)

	recompute_visibility(st)
	save_state(st)
	return {"ok": true, "just_liberated": just_liberated, "summary": summary}

static func _queue_boon_choice(st: Dictionary, sector_id: String) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = int(hash(sector_id + str(int(st.get("turn", 1))) + str(int(st.get("funds", 0)))))
	var pool := BOON_POOL.duplicate(true)
	var picks: Array = []
	while picks.size() < 3 and not pool.is_empty():
		var idx := rng.randi_range(0, pool.size() - 1)
		picks.append(pool[idx])
		pool.remove_at(idx)
	st["pending_boon"] = {
		"sector_id": sector_id,
		"sector_name": WorldGrid.sector_name(sector_id),
		"choices": picks
	}

static func pick_boon(st: Dictionary, choice_idx: int) -> Dictionary:
	var pending: Dictionary = st.get("pending_boon", {})
	if pending.is_empty():
		return {"ok": false, "reason": "当前无待选空投奖励"}
	var choices: Array = pending.get("choices", [])
	if choice_idx < 0 or choice_idx >= choices.size():
		return {"ok": false, "reason": "无效选项"}
	var pick: Dictionary = choices[choice_idx]
	var bid := str(pick.get("id", ""))
	var sid := str(pending.get("sector_id", WorldGrid.home_sector_id()))
	var is_sov := str(st.get("country", "")) == WorldGrid.FACTION_SOVIET
	var msg := "已领取「%s」！" % str(pick.get("title", bid))

	match bid:
		"funds_drop":
			st["funds"] = int(st.get("funds", 0)) + 1500
		"tank_airdrop":
			_airdrop_units(st, sid, "HTNK" if is_sov else "MTNK", 4)
		"heavy_airdrop":
			_airdrop_units(st, sid, "APOC" if is_sov else "SREF", 2)
		"mining_boost":
			st["income_mult"] = float(st.get("income_mult", 1.0)) + 0.25
		"energy_surge":
			st["command_energy_max"] = int(st.get("command_energy_max", 4)) + 1
			st["command_energy"] = int(st.command_energy_max)
		"sat_sweep":
			for nb: String in WorldGrid.neighbors(sid):
				if st.sectors.has(nb):
					st.sectors[nb]["explored"] = true
					st.sectors[nb]["visible"] = true
					refresh_sector_macro_icons(st, nb)

	(st.get("boons_taken", []) as Array).append(bid)
	st["pending_boon"] = {}
	recompute_visibility(st)
	save_state(st)
	return {"ok": true, "message": msg}

static func _airdrop_units(st: Dictionary, sid: String, uid: String, cnt: int) -> void:
	var local := armies_in_sector(st, sid)
	var target: Dictionary = local[0] if not local.is_empty() else (st.armies[0] if not (st.armies as Array).is_empty() else {})
	if target.is_empty():
		var nid := int(st.get("next_army_id", 2))
		st["next_army_id"] = nid + 1
		var max_mv := army_max_moves()
		target = {
			"id": "army_%d" % nid,
			"name": "空降装甲纵队",
			"short": "空降群",
			"sector_id": sid,
			"world_pos": WorldGrid.sector_center_grid(sid),
			"visual_from": WorldGrid.sector_center_grid(sid),
			"visual_t": 1.0,
			"moves_left": max_mv,
			"moves_max": max_mv,
			"units": []
		}
		(st.armies as Array).append(target)
	for _i in cnt:
		(target.units as Array).append({"id": uid, "hp": 1.0, "rank": 0})
	refresh_sector_macro_icons(st, sid)

static func save_state(st: Dictionary) -> bool:
	if disable_autosave or st.is_empty():
		return false
	var payload := var_to_bytes(st)
	var tmp := SAVE_FILE + ".tmp"
	var f := FileAccess.open(tmp, FileAccess.WRITE)
	if f == null:
		return false
	f.store_var({"version": SAVE_VERSION, "payload": payload})
	f.flush()
	var err := f.get_error()
	f.close()
	if err != OK:
		return false
	if FileAccess.file_exists(SAVE_FILE):
		DirAccess.copy_absolute(SAVE_FILE, SAVE_FILE + ".bak")
	return DirAccess.rename_absolute(tmp, SAVE_FILE) == OK

static func load_state() -> Dictionary:
	if not FileAccess.file_exists(SAVE_FILE):
		return {}
	var f := FileAccess.open(SAVE_FILE, FileAccess.READ)
	if f == null:
		return {}
	var env = f.get_var(false)
	f.close()
	if not env is Dictionary or int(env.get("version", 0)) < 1 or not env.get("payload") is PackedByteArray:
		return {}
	var decoded = bytes_to_var(env.payload)
	if not decoded is Dictionary or not decoded.has("sectors") or not decoded.has("armies"):
		return {}
	var dec_sectors: Dictionary = decoded.get("sectors", {})
	if dec_sectors.size() != WorldGrid.TOTAL_SECTORS or not dec_sectors.has(WorldGrid.home_sector_id()):
		return {}
	ensure_compat(decoded)
	recompute_visibility(decoded)
	return decoded

static func delete_save() -> void:
	if FileAccess.file_exists(SAVE_FILE):
		DirAccess.remove_absolute(SAVE_FILE)
	if FileAccess.file_exists(SAVE_FILE + ".bak"):
		DirAccess.remove_absolute(SAVE_FILE + ".bak")

static func recompute_visibility(st: Dictionary) -> void:
	var sectors: Dictionary = st.get("sectors", {})
	for sid in sectors:
		sectors[sid]["visible"] = false
	for sid in sectors:
		var sec: Dictionary = sectors[sid]
		if str(sec.get("owner", "")) == "ally" or bool(sec.get("liberated", false)):
			sec["visible"] = true
			sec["explored"] = true
			if _sector_has_radar(sec):
				for nb: String in WorldGrid.neighbors(sid):
					if sectors.has(nb):
						sectors[nb]["visible"] = true
						sectors[nb]["explored"] = true
	for army: Dictionary in st.get("armies", []):
		if (army.get("units", []) as Array).is_empty():
			continue
		var asid := str(army.get("sector_id", ""))
		if sectors.has(asid):
			sectors[asid]["visible"] = true
			sectors[asid]["explored"] = true

static func _sector_has_radar(sec: Dictionary) -> bool:
	for b: Dictionary in sec.get("ally_buildings", []):
		var bid := str(b.get("id", ""))
		if bid in ["GAAIRC", "NARADR", "GASPYSAT", "NAPSIS"]:
			return true
	return false

static func liberated_count(st: Dictionary) -> int:
	var n := 0
	for sid in st.get("sectors", {}):
		if bool(st.sectors[sid].get("liberated", false)):
			n += 1
	return n

static func explored_count(st: Dictionary) -> int:
	var n := 0
	for sid in st.get("sectors", {}):
		if bool(st.sectors[sid].get("explored", false)):
			n += 1
	return n

static func find_army(st: Dictionary, army_id: String) -> Dictionary:
	for a: Dictionary in st.get("armies", []):
		if str(a.get("id", "")) == army_id:
			return a
	return {}

static func armies_in_sector(st: Dictionary, sector_id: String) -> Array:
	var out: Array = []
	for a: Dictionary in st.get("armies", []):
		if str(a.get("sector_id", "")) == sector_id and not (a.get("units", []) as Array).is_empty():
			out.append(a)
	return out

static func enemy_armies_engaging_sector(st: Dictionary, sector_id: String) -> Array:
	var out: Array = []
	for ea: Dictionary in st.get("enemy_armies", []):
		if str(ea.get("sector_id", "")) == sector_id and str(ea.get("state", "")) == "engaging":
			out.append(ea)
	return out

static func find_sector_path(from_sid: String, to_sid: String) -> Array:
	if from_sid == to_sid or WorldGrid.sector(from_sid).is_empty() or WorldGrid.sector(to_sid).is_empty():
		return []
	var q: Array = [[from_sid]]
	var vis: Dictionary = {from_sid: true}
	while not q.is_empty():
		var path: Array = q.pop_front()
		var cur := str(path[-1])
		for nb: String in WorldGrid.neighbors(cur):
			if vis.has(nb):
				continue
			var np := path.duplicate()
			np.append(nb)
			if nb == to_sid:
				return np
			vis[nb] = true
			q.append(np)
	return []
