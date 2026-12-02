extends RefCounted
## 《铁潮：无缝大世界》12×9 = 108 战区超大大陆配置（每块战区对应一张完整原版红警2/尤复 1v1 或多人实景地图！）
## 5 大战略剧场地带自然分布：
## - Row 0~1（北境霜原 & 极地月面高科禁区）：SNOW + LUNAR
## - Row 2~4（西岸总基地 → 中路绿野河谷桥梁 → 东岸工业重镇 → 铁幕总司令部）：TEMPERATE → URBAN/NEWURBAN
## - Row 5~6（中南运河群岛 & 钢铁城防走廊）：TEMPERATE → URBAN/NEWURBAN
## - Row 7~8（南域荒漠矿带 & 太平洋海湾登录区）：DESERT + 海岸多人图

const COLS := 12
const ROWS := 9
const TOTAL_SECTORS := COLS * ROWS

const FACTION_ALLIED := "美国"
const FACTION_SOVIET := "苏俄"

const HOME_COL := 0
const HOME_ROW := 4
const HQ_COL := 11
const HQ_ROW := 4

## 34 张全部已核验原版尤复/红警2 零售地图池（按剧场与出生点容量严格分桶，100% 通过 SkirmishHouses.valid）
const POOL_SNOW := [
	{"map_id": "yr_mojosprt", "theater": "SNOW", "cap": 4},
	{"map_id": "yr_shrapnel", "theater": "SNOW", "cap": 4},
	{"map_id": "yr_deepfrze", "theater": "SNOW", "cap": 4},
	{"map_id": "yr_ice_age", "theater": "SNOW", "cap": 6}
]
const POOL_LUNAR := [
	{"map_id": "yr_moonpatr", "theater": "LUNAR", "cap": 4}
]
const POOL_TEMP_DUEL := [
	{"map_id": "yr_newhghts", "theater": "TEMPERATE", "cap": 2},
	{"map_id": "yr_hidvally", "theater": "TEMPERATE", "cap": 2},
	{"map_id": "yr_riverram", "theater": "TEMPERATE", "cap": 2},
	{"map_id": "yr_dustbowl", "theater": "TEMPERATE", "cap": 2},
	{"map_id": "yr_grinder", "theater": "TEMPERATE", "cap": 2}
]
const POOL_TEMP_MULTI := [
	{"map_id": "yr_valley", "theater": "TEMPERATE", "cap": 4},
	{"map_id": "yr_hills", "theater": "TEMPERATE", "cap": 4},
	{"map_id": "yr_fourcorners", "theater": "TEMPERATE", "cap": 4},
	{"map_id": "yr_amazon", "theater": "TEMPERATE", "cap": 4},
	{"map_id": "yr_lostlake", "theater": "TEMPERATE", "cap": 4},
	{"map_id": "yr_pacific", "theater": "TEMPERATE", "cap": 4},
	{"map_id": "yr_seaofiso", "theater": "TEMPERATE", "cap": 4},
	{"map_id": "yr_tsunami", "theater": "TEMPERATE", "cap": 4},
	{"map_id": "yr_isleland", "theater": "TEMPERATE", "cap": 6},
	{"map_id": "yr_unrepent", "theater": "TEMPERATE", "cap": 6},
	{"map_id": "yr_monsterm", "theater": "TEMPERATE", "cap": 8}
]
const POOL_URBAN := [
	{"map_id": "yr_hailmary", "theater": "URBAN", "cap": 2},
	{"map_id": "yr_crctbrd", "theater": "URBAN", "cap": 4},
	{"map_id": "yr_groundze", "theater": "NEWURBAN", "cap": 4},
	{"map_id": "yr_arena", "theater": "URBAN", "cap": 4},
	{"map_id": "yr_oceansid", "theater": "URBAN", "cap": 4},
	{"map_id": "yr_bayopigs", "theater": "URBAN", "cap": 6},
	{"map_id": "yr_potomac", "theater": "URBAN", "cap": 6},
	{"map_id": "yr_transylv", "theater": "NEWURBAN", "cap": 6},
	{"map_id": "yr_irvineca", "theater": "NEWURBAN", "cap": 8}
]
const POOL_DESERT := [
	{"map_id": "yr_dunepatr", "theater": "DESERT", "cap": 2},
	{"map_id": "yr_dryheat", "theater": "DESERT", "cap": 4},
	{"map_id": "yr_tourofegypt", "theater": "DESERT", "cap": 6},
	{"map_id": "yr_highexpr", "theater": "DESERT", "cap": 6}
]

## 108 块不重复中文战略战区地名（12 列 × 9 行，由西向东分 5 大战区走廊）
const SECTOR_NAMES := [
	# Row 0: 极北冻原带
	["极光哨站", "冰封前哨谷", "寒霜雷达峰", "弹片雪山", "深冻裂谷", "白熊补给站", "极夜冰原", "冰河纪元", "北极星要塞", "冻土铁轨口", "寂静月面站", "古堡北禁区"],
	# Row 1: 北翼冰河与雪林防线
	["雪松前哨", "霜狼隘口", "冰桥哨卡", "冷杉富矿谷", "暴雪高地", "断冰河湾", "霜原重工区", "银镜湖畔", "极地空港", "孤注北防线", "月海试验场", "黑杉堡垒"],
	# Row 2: 中北翠林与河谷主轴
	["北岸兵站", "翠林哨所", "失落湖畔", "狂暴河桥", "青石桥头", "红松枢纽", "丘陵北坡", "翡翠盆地", "风车高地", "工业外环", "电路北城区", "零点北门"],
	# Row 3: 西岸近郊 → 中央河谷走廊
	["隐秘矿谷", "白桦物资站", "丘陵立交", "铁河大桥", "中游水闸", "四角争霸区", "双桥枢纽", "波托马克北岸", "巨兽谷口", "钢铁厂区", "零点核心城", "铁幕北卫城"],
	# Row 4: 西岸总指挥部 → 中央决战走廊 → 铁幕总司令部
	["霜港总指挥部", "宝石富矿谷", "绿野前锋站", "亚马孙河谷", "中央大平原", "波托马克河", "不屈隘口", "重装集结地", "电路板重镇", "绞肉机防线", "铁幕近卫门", "铁幕战区司令部"],
	# Row 5: 中南水网与群岛走廊
	["西岸船坞", "清泉矿区", "双子运河", "海啸海峡", "群岛跳板", "隔绝之海", "南桥防线", "海滨重镇", "竞技场西门", "南翼要塞", "黑曜兵工厂", "铁幕南卫城"],
	# Row 6: 过渡丘陵与海岸工业带
	["松林矿场", "灰岩高地", "沙尘盆地", "南岸铁路口", "猪湾登陆战", "海角雷达站", "太平洋西岛", "太平洋高地", "滨海炮台", "红岸堡垒", "竞技场禁卫军", "东岸海防部"],
	# Row 7: 南域荒漠矿带
	["沙丘巡逻站", "赤岩前哨", "干热矿漠", "烈日油井", "流沙隘口", "埃及古遗迹", "黄金绿洲", "焦土矿带", "高爆试验区", "荒漠列车站", "蝎尾堡垒", "东南矿业枢"],
	# Row 8: 极南荒漠与深海防线
	["南端哨塔", "风蚀峡谷", "赤沙油田", "荒原采矿点", "沙暴防线", "金字塔高地", "海湾补给港", "南海前哨岛", "雷暴海峡", "远洋要塞", "绝壁炮阵", "铁幕东南角"]
]

## 关键特色格硬编码覆盖（保留玩家最熟悉的经典战区与地标位置）
const FEATURED_OVERRIDES := {
	"s_0_4": {"map_id": "yr_newhghts", "theater": "TEMPERATE", "mode": "1v1", "players": 2, "tier": "home", "difficulty": 0, "income_base": 24, "desc": "我军西岸大本营！可随时直推放大进入现场扩建电厂、矿场、车厂、造大军团东征百格大陆。"},
	"s_1_4": {"map_id": "yr_valley", "theater": "TEMPERATE", "mode": "1v1", "players": 2, "tier": "resource", "difficulty": 0, "income_base": 26, "desc": "遍布高价值彩矿的富饶山谷，初期核心经济命脉。"},
	"s_0_3": {"map_id": "yr_hidvally", "theater": "TEMPERATE", "mode": "1v1", "players": 2, "tier": "resource", "difficulty": 0, "income_base": 20, "desc": "紧邻霜港北侧的隐蔽富矿峡谷，极适合开局扩张第一座分矿！"},
	"s_2_3": {"map_id": "yr_hills", "theater": "TEMPERATE", "mode": "2v2", "players": 4, "tier": "multiplayer", "difficulty": 1, "income_base": 26, "desc": "经典 4 人高桥立体战区，控制制高点与跨河大桥即可掌控中路动脉！"},
	"s_3_4": {"map_id": "yr_amazon", "theater": "TEMPERATE", "mode": "2v2", "players": 4, "tier": "multiplayer", "difficulty": 1, "income_base": 28, "desc": "水陆双栖 4 人高桥地图，可现场拍造船厂与重装装甲协同平推！"},
	"s_5_3": {"map_id": "yr_fourcorners", "theater": "TEMPERATE", "mode": "4p_war", "players": 4, "tier": "multiplayer", "difficulty": 1, "income_base": 30, "desc": "4 方混战大地图！四股势力齐聚中央富矿盆地，乱战抢矿超刺激！"},
	"s_5_4": {"map_id": "yr_potomac", "theater": "URBAN", "mode": "3p_ffa", "players": 3, "tier": "multiplayer", "difficulty": 1, "income_base": 28, "desc": "三方跨河混战都市区，夺占河岸高地即可炮击对岸基地。"},
	"s_9_4": {"map_id": "yr_grinder", "theater": "TEMPERATE", "mode": "1v1", "players": 2, "tier": "fortress", "difficulty": 2, "income_base": 32, "desc": "通往敌方总司令部的钢铁绞肉隘口，适合重坦与超武对轰！"},
	"s_11_4": {"map_id": "yr_irvineca", "theater": "NEWURBAN", "mode": "2v2", "players": 4, "tier": "hq", "difficulty": 2, "income_base": 50, "desc": "最终决战超大型 8 出生点都市总司令部！彻底攻克此战区即赢得百格大世界全面胜利！"}
}

static var _sectors: Array[Dictionary] = []
static var _by_id: Dictionary = {}
static var _by_grid: Dictionary = {}
static var _unique_map_ids: Array[String] = []
static var _roads: Array[Dictionary] = []
static var _broken_roads: Array[Dictionary] = []
static var _roads_by_key: Dictionary = {}
static var _broken_keys: Dictionary = {}
static var _neighbors_by_id: Dictionary = {}

## 6 条纵横大陆的立体大河/运河水系（单一真相源，同时驱动 3D 河道建造与断桥/跨河桥梁判定）
const RIVER_PATHS := [
	[Vector2(1.9, 0.0), Vector2(2.45, 1.5), Vector2(2.85, 3.0), Vector2(2.15, 5.7), Vector2(2.95, 7.6), Vector2(3.15, 9.0)],
	[Vector2(5.15, 0.0), Vector2(4.75, 2.2), Vector2(5.15, 3.8), Vector2(5.95, 5.8), Vector2(5.35, 7.5), Vector2(4.95, 9.0)],
	[Vector2(8.95, 0.0), Vector2(8.35, 2.4), Vector2(7.95, 4.2), Vector2(8.85, 6.6), Vector2(9.15, 7.9), Vector2(8.85, 9.0)],
	[Vector2(0.0, 2.05), Vector2(2.45, 2.65), Vector2(5.05, 2.15), Vector2(7.95, 2.05), Vector2(10.2, 2.75), Vector2(12.0, 2.85)],
	[Vector2(0.0, 6.05), Vector2(2.6, 5.75), Vector2(5.45, 6.25), Vector2(8.15, 6.85), Vector2(10.3, 6.25), Vector2(12.0, 5.95)],
	[Vector2(2.85, 3.0), Vector2(4.95, 4.15), Vector2(7.95, 4.2)]
]

const TARGET_BROKEN_ROADS := 38

## 保护开局核心走廊与终局决战主通道，确保绝不会在起步 1~2 格被堵死
const PROTECTED_ROAD_PAIRS := [
	["s_0_4", "s_1_4"], ["s_0_4", "s_0_3"], ["s_0_4", "s_0_5"],
	["s_1_4", "s_2_4"], ["s_2_4", "s_3_4"], ["s_1_4", "s_1_3"], ["s_1_4", "s_1_5"],
	["s_1_3", "s_2_3"], ["s_2_4", "s_2_3"],
	["s_10_4", "s_11_4"], ["s_11_3", "s_11_4"], ["s_11_5", "s_11_4"]
]

static func _ensure_index() -> void:
	if not _sectors.is_empty():
		return
	var map_seen: Dictionary = {}
	for r in ROWS:
		for c in COLS:
			var sid := "s_%d_%d" % [c, r]
			var sname: String = str(SECTOR_NAMES[r][c])
			var row: Dictionary
			if FEATURED_OVERRIDES.has(sid):
				row = (FEATURED_OVERRIDES[sid] as Dictionary).duplicate(true)
				row["id"] = sid
				row["col"] = c
				row["row"] = r
				row["name"] = sname
			else:
				row = _build_sector_entry(c, r, sid, sname)
			_sectors.append(row)
			_by_id[sid] = row
			_by_grid[Vector2i(c, r)] = row
			var mid := str(row.map_id)
			if not map_seen.has(mid):
				map_seen[mid] = true
				_unique_map_ids.append(mid)
	_build_road_network()

static func road_key(a_id: String, b_id: String) -> String:
	return (a_id + "|" + b_id) if a_id <= b_id else (b_id + "|" + a_id)

static func _segments_intersect_2d(p1: Vector2, p2: Vector2, p3: Vector2, p4: Vector2) -> bool:
	var d1 := p2 - p1
	var d2 := p4 - p3
	var denom := d1.x * d2.y - d1.y * d2.x
	if absf(denom) < 0.00001:
		return false
	var diff := p3 - p1
	var t := (diff.x * d2.y - diff.y * d2.x) / denom
	var u := (diff.x * d1.y - diff.y * d1.x) / denom
	return t >= 0.0 and t <= 1.0 and u >= 0.0 and u <= 1.0

static func _edge_crosses_river(a_grid: Vector2, b_grid: Vector2) -> bool:
	for river: Array in RIVER_PATHS:
		for i in range(river.size() - 1):
			if _segments_intersect_2d(a_grid, b_grid, river[i], river[i + 1]):
				return true
	return false

static func _build_road_network() -> void:
	_roads.clear()
	_broken_roads.clear()
	_roads_by_key.clear()
	_broken_keys.clear()
	_neighbors_by_id.clear()

	var protected: Dictionary = {}
	for pair: Array in PROTECTED_ROAD_PAIRS:
		protected[road_key(str(pair[0]), str(pair[1]))] = true

	var adj: Dictionary = {}
	for row: Dictionary in _sectors:
		adj[str(row.id)] = []

	var all_edges: Array[Dictionary] = []
	for row: Dictionary in _sectors:
		var sid_a := str(row.id)
		var ca := int(row.col)
		var ra := int(row.row)
		var ga := Vector2(float(ca) + 0.5, float(ra) + 0.5)
		for d: Vector2i in [Vector2i(1, 0), Vector2i(0, 1)]:
			var nb: Dictionary = _by_grid.get(Vector2i(ca + d.x, ra + d.y), {})
			if nb.is_empty():
				continue
			var sid_b := str(nb.id)
			var gb := Vector2(float(int(nb.col)) + 0.5, float(int(nb.row)) + 0.5)
			var rk := road_key(sid_a, sid_b)
			var is_bridge := _edge_crosses_river(ga, gb)
			var edge := {
				"key": rk,
				"a": sid_a,
				"b": sid_b,
				"kind": "bridge" if is_bridge else "road",
				"broken": false,
				"reason": ""
			}
			all_edges.append(edge)
			(adj[sid_a] as Array).append(sid_b)
			(adj[sid_b] as Array).append(sid_a)

	# 确定性挑选断桥与断路：均衡配比大河断桥（最多 22 处，保留足够战略桥头堡）与内陆塌方断路（最多 16 处），同时严守全图 108 格连通且每节点至少 2 条通路！
	var bridge_cands: Array[Dictionary] = []
	var land_cands: Array[Dictionary] = []
	for ei in all_edges.size():
		var e: Dictionary = all_edges[ei]
		var rk := str(e.key)
		if protected.has(rk):
			continue
		var a_row: Dictionary = _by_id[str(e.a)]
		var b_row: Dictionary = _by_id[str(e.b)]
		var h := absf(sin(float(int(a_row.col) * 73 + int(a_row.row) * 191 + int(b_row.col) * 37 + int(b_row.row) * 109) * 0.6180339))
		if str(e.kind) == "bridge":
			bridge_cands.append({"idx": ei, "score": h})
		else:
			land_cands.append({"idx": ei, "score": h})
	bridge_cands.sort_custom(func(x, y): return float(x.score) > float(y.score))
	land_cands.sort_custom(func(x, y): return float(x.score) > float(y.score))

	var broken_bridges_n := 0
	var broken_land_n := 0
	var max_broken_bridges := 22
	var max_broken_land := TARGET_BROKEN_ROADS - max_broken_bridges
	for cand_group: Array in [bridge_cands, land_cands]:
		var is_br_grp := cand_group == bridge_cands
		for cand: Dictionary in cand_group:
			if is_br_grp and broken_bridges_n >= max_broken_bridges:
				break
			if (not is_br_grp) and broken_land_n >= max_broken_land:
				break
			var e: Dictionary = all_edges[int(cand.idx)]
			var a_id := str(e.a)
			var b_id := str(e.b)
			var list_a: Array = adj[a_id]
			var list_b: Array = adj[b_id]
			if list_a.size() <= 2 or list_b.size() <= 2:
				continue
			list_a.erase(b_id)
			list_b.erase(a_id)
			if _is_graph_connected(adj, home_sector_id(), _sectors.size()):
				e["broken"] = true
				e["reason"] = "断桥" if str(e.kind) == "bridge" else "断路"
				_broken_keys[str(e.key)] = true
				if is_br_grp:
					broken_bridges_n += 1
				else:
					broken_land_n += 1
			else:
				list_a.append(b_id)
				list_b.append(a_id)

	for e: Dictionary in all_edges:
		_roads.append(e)
		_roads_by_key[str(e.key)] = e
		if bool(e.broken):
			_broken_roads.append(e)

	for sid in adj.keys():
		var typed: Array[String] = []
		for nb_id in adj[sid]:
			typed.append(str(nb_id))
		_neighbors_by_id[str(sid)] = typed

static func _is_graph_connected(adj: Dictionary, start_sid: String, expected_count: int) -> bool:
	var vis: Dictionary = {start_sid: true}
	var q: Array[String] = [start_sid]
	var head := 0
	while head < q.size():
		var cur := q[head]
		head += 1
		for nb in adj.get(cur, []):
			var nsid := str(nb)
			if not vis.has(nsid):
				vis[nsid] = true
				q.append(nsid)
	return vis.size() >= expected_count

static func _build_sector_entry(c: int, r: int, sid: String, sname: String) -> Dictionary:
	var dist := absi(c - HOME_COL) + absi(r - HOME_ROW)
	var diff := 0 if dist <= 3 else (1 if dist <= 8 else 2)
	var pick_pool: Array = POOL_TEMP_MULTI
	var h := (c * 7 + r * 13 + c * r * 3)
	if r <= 1:
		if c >= 9 and r == 0 and c == 10 or (r == 1 and c == 10):
			pick_pool = POOL_LUNAR
		elif c >= 9:
			pick_pool = POOL_URBAN
		else:
			pick_pool = POOL_SNOW
	elif r >= 7:
		if c >= 6 and r == 8 and (c == 6 or c == 7 or c == 8):
			pick_pool = POOL_TEMP_MULTI
		elif c >= 10:
			pick_pool = POOL_URBAN
		else:
			pick_pool = POOL_DESERT
	elif c >= 8:
		pick_pool = POOL_URBAN
	elif dist <= 2:
		pick_pool = POOL_TEMP_DUEL
	elif (h % 5) == 0:
		pick_pool = POOL_TEMP_DUEL
	else:
		pick_pool = POOL_TEMP_MULTI

	var spec: Dictionary = pick_pool[posmod(h, pick_pool.size())]
	var mid := str(spec.map_id)
	var theater := str(spec.theater)
	var cap := int(spec.cap)

	var mode := "1v1"
	var players := 2
	if cap >= 4 and dist >= 2:
		var m_roll := posmod(c * 5 + r * 3, 10)
		if m_roll in [2, 5, 8]:
			mode = "2v2"
			players = 4
		elif m_roll in [4, 9]:
			mode = "3p_ffa"
			players = 3
		elif m_roll == 7 and cap >= 4 and dist >= 4:
			mode = "4p_war"
			players = 4

	var tier := "frontier"
	if c >= 9:
		tier = "fortress"
	elif mode != "1v1":
		tier = "multiplayer"
	elif (c + r) % 3 == 0:
		tier = "resource"

	var inc := 14 + mini(22, dist * 2) + (4 if mode != "1v1" else 0) + (4 if tier == "resource" else 0)
	var desc := _describe_sector(sname, theater, mode, tier)
	return {
		"id": sid,
		"col": c,
		"row": r,
		"name": sname,
		"map_id": mid,
		"theater": theater,
		"mode": mode,
		"players": players,
		"tier": tier,
		"difficulty": diff,
		"income_base": inc,
		"desc": desc
	}

static func _describe_sector(sname: String, theater: String, mode: String, tier: String) -> String:
	var th_cn := "冰原" if theater == "SNOW" else ("荒漠" if theater == "DESERT" else ("月面高科" if theater == "LUNAR" else ("城市工业" if theater in ["URBAN", "NEWURBAN"] else "绿野河谷")))
	var mode_cn := mode_badge(mode)
	if tier == "fortress":
		return "%s%s重装要塞（%s），东岸强敌驻防，攻克可斩获丰厚矿脉与战地空投。" % [sname, th_cn, mode_cn]
	if tier == "resource":
		return "%s%s富矿带（%s），占领并扩建精炼厂可显著抬升每回合全局军费。" % [sname, th_cn, mode_cn]
	return "%s%s战区（%s），可随时放大进入原版红警实景图现场建造与作战。" % [sname, th_cn, mode_cn]

static func all_sectors() -> Array[Dictionary]:
	_ensure_index()
	return _sectors

static func unique_map_ids() -> Array[String]:
	_ensure_index()
	return _unique_map_ids

static func sector(sector_id: String) -> Dictionary:
	_ensure_index()
	return _by_id.get(sector_id, {})

static func sector_at(col: int, row: int) -> Dictionary:
	_ensure_index()
	return _by_grid.get(Vector2i(col, row), {})

static func sector_name(sector_id: String) -> String:
	var s := sector(sector_id)
	return str(s.get("name", sector_id))

static func home_sector_id() -> String:
	return "s_%d_%d" % [HOME_COL, HOME_ROW]

static func hq_sector_id() -> String:
	return "s_%d_%d" % [HQ_COL, HQ_ROW]

static func preview_texture_path(sector_id: String) -> String:
	var s := sector(sector_id)
	var mid := str(s.get("map_id", "yr_newhghts"))
	return "res://assets/maps/yr/%s_preview.png" % mid

static func preview_path_for_map(map_id: String) -> String:
	return "res://assets/maps/yr/%s_preview.png" % map_id

static func mode_badge(mode: String) -> String:
	match mode:
		"1v1": return "1v1 遭遇战"
		"2v2": return "2v2 联合作战"
		"3p_ffa": return "3方混战"
		"4p_war": return "4方大混战"
	return "战区"

## 战区中心在 [0..COLS, 0..ROWS] 连续大陆坐标系中的位置
static func sector_center_grid(sector_id: String) -> Vector2:
	var s := sector(sector_id)
	if s.is_empty():
		return Vector2(float(HOME_COL) + 0.5, float(HOME_ROW) + 0.5)
	return Vector2(float(s.col) + 0.5, float(s.row) + 0.5)

static func all_roads() -> Array[Dictionary]:
	_ensure_index()
	return _roads

static func broken_roads() -> Array[Dictionary]:
	_ensure_index()
	return _broken_roads

static func road_info(a_id: String, b_id: String) -> Dictionary:
	_ensure_index()
	return _roads_by_key.get(road_key(a_id, b_id), {})

static func is_road_broken(a_id: String, b_id: String) -> bool:
	_ensure_index()
	return _broken_keys.has(road_key(a_id, b_id))

static func are_connected(a_id: String, b_id: String) -> bool:
	_ensure_index()
	var r: Dictionary = _roads_by_key.get(road_key(a_id, b_id), {})
	return (not r.is_empty()) and (not bool(r.get("broken", false)))

## 几何四邻接战区（包含断路/断桥的相邻战区，用于 UI 提示与道路绘制）
static func raw_grid_neighbors(sector_id: String) -> Array[String]:
	var s := sector(sector_id)
	if s.is_empty():
		return []
	var c := int(s.col)
	var r := int(s.row)
	var out: Array[String] = []
	for d: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
		var nb := sector_at(c + d.x, r + d.y)
		if not nb.is_empty():
			out.append(str(nb.id))
	return out

## 实际可通行的连接公路邻接战区（已自动排除断桥/断路，行军/补给/AI 统一遵循！）
static func neighbors(sector_id: String) -> Array[String]:
	_ensure_index()
	var lst = _neighbors_by_id.get(sector_id, [])
	var out: Array[String] = []
	for nb in lst:
		out.append(str(nb))
	return out

static func grid_distance(a_id: String, b_id: String) -> int:
	var a := sector(a_id)
	var b := sector(b_id)
	if a.is_empty() or b.is_empty():
		return 99
	return absi(int(a.col) - int(b.col)) + absi(int(a.row) - int(b.row))

## 为指定战区生成合法的 BattleRequest 多人/1v1 势力列表（兼容 SkirmishHouses.valid）
static func build_houses_for_sector(sector_id: String, player_country: String, enemy_country: String) -> Array:
	var s := sector(sector_id)
	var mode := str(s.get("mode", "1v1"))
	var diff := clampi(int(s.get("difficulty", 1)), 0, 2)
	var third_country := "尤里" if player_country != "尤里" else "苏俄"
	var allied_partner := "英国" if player_country == FACTION_ALLIED else "伊拉克"
	match mode:
		"2v2":
			return [
				{"country": player_country, "team": 1, "seat": 0, "spawn": 0, "color": "auto"},
				{"country": enemy_country, "team": 2, "seat": 1, "spawn": 1, "difficulty": diff, "color": "auto"},
				{"country": allied_partner, "team": 1, "seat": 2, "spawn": 2, "difficulty": maxi(0, diff - 1), "color": "auto"},
				{"country": enemy_country, "team": 2, "seat": 3, "spawn": 3, "difficulty": diff, "color": "auto"}
			]
		"3p_ffa":
			return [
				{"country": player_country, "team": 1, "seat": 0, "spawn": 0, "color": "auto"},
				{"country": enemy_country, "team": 2, "seat": 1, "spawn": 1, "difficulty": diff, "color": "auto"},
				{"country": third_country, "team": 3, "seat": 2, "spawn": 2, "difficulty": maxi(0, diff - 1), "color": "auto"}
			]
		"4p_war":
			return [
				{"country": player_country, "team": 1, "seat": 0, "spawn": 0, "color": "auto"},
				{"country": enemy_country, "team": 2, "seat": 1, "spawn": 1, "difficulty": diff, "color": "auto"},
				{"country": third_country, "team": 3, "seat": 2, "spawn": 2, "difficulty": maxi(0, diff - 1), "color": "auto"},
				{"country": enemy_country, "team": 4, "seat": 3, "spawn": 3, "difficulty": maxi(0, diff - 1), "color": "auto"}
			]
	return [
		{"country": player_country, "team": 1, "seat": 0, "spawn": 0, "color": "auto"},
		{"country": enemy_country, "team": 2, "seat": 1, "spawn": 1, "difficulty": diff, "color": "auto"}
	]
