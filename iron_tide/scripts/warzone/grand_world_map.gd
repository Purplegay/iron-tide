extends RefCounted
## 《铁潮：无缝大世界》6×4 = 24 战区超大大陆配置（每块战区对应一张完整原版红警2/尤复 1v1 或多人实景地图！）

const COLS := 6
const ROWS := 4
const TOTAL_SECTORS := COLS * ROWS

const FACTION_ALLIED := "美国"
const FACTION_SOVIET := "苏俄"

## 24 块无缝拼接战区：
## 第 0 行（北境冰原）：雪地剧场 1v1 / 2v2 / 4人要塞
## 第 1 行（中北走廊）：绿野 / 河谷 / 桥梁 / 多人主战场
## 第 2 行（中南腹地）：玩家首发西岸基地 → 富矿谷 → 运河城 → 铁幕总司令部
## 第 3 行（南域荒漠与海湾）：沙漠油井 / 焦土矿带 / 太平洋海战多人区
const SECTORS: Array[Dictionary] = [
	# ---- Row 0: 北境霜原 ----
	{"id": "s_0_0", "col": 0, "row": 0, "name": "冰封前哨谷", "map_id": "yr_mojosprt", "theater": "SNOW", "mode": "1v1", "players": 2, "tier": "frontier", "difficulty": 0, "income_base": 14, "desc": "北境雪原前沿哨站，夺下后可建立北方寒地分矿。"},
	{"id": "s_1_0", "col": 1, "row": 0, "name": "弹片雪山", "map_id": "yr_shrapnel", "theater": "SNOW", "mode": "2v2", "players": 4, "tier": "multiplayer", "difficulty": 1, "income_base": 20, "desc": "4人雪山断桥多人图：友军前锋与敌方两路集群展开山地拉锯！"},
	{"id": "s_2_0", "col": 2, "row": 0, "name": "深度冻结带", "map_id": "yr_deepfrze", "theater": "SNOW", "mode": "1v1", "players": 2, "tier": "resource", "difficulty": 1, "income_base": 24, "desc": "冰原高品位矿脉带，抢建精炼厂可带来丰厚持续军费。"},
	{"id": "s_3_0", "col": 3, "row": 0, "name": "冰河纪元", "map_id": "yr_ice_age", "theater": "SNOW", "mode": "3p_ffa", "players": 3, "tier": "multiplayer", "difficulty": 1, "income_base": 26, "desc": "三方混战雪原大图：苏军、尤里残部与我军三方角逐冰川矿区！"},
	{"id": "s_4_0", "col": 4, "row": 0, "name": "孤注一掷要塞", "map_id": "yr_hailmary", "theater": "URBAN", "mode": "1v1", "players": 2, "tier": "fortress", "difficulty": 2, "income_base": 28, "desc": "拱卫东岸北翼的重装筑垒城防，驻有重型装甲集群。"},
	{"id": "s_5_0", "col": 5, "row": 0, "name": "古堡禁区", "map_id": "yr_transylv", "theater": "NEWURBAN", "mode": "2v2", "players": 4, "tier": "fortress", "difficulty": 2, "income_base": 32, "desc": "东岸北端 4 人多人要塞图，敌方精锐副司令部盘踞于此！"},

	# ---- Row 1: 中北主轴 ----
	{"id": "s_0_1", "col": 0, "row": 1, "name": "隐秘矿谷", "map_id": "yr_hidvally", "theater": "TEMPERATE", "mode": "1v1", "players": 2, "tier": "resource", "difficulty": 0, "income_base": 18, "desc": "紧邻霜港北侧的隐蔽富矿峡谷，极适合新手开局扩张第一座分矿！"},
	{"id": "s_1_1", "col": 1, "row": 1, "name": "狂暴河桥", "map_id": "yr_riverram", "theater": "TEMPERATE", "mode": "1v1", "players": 2, "tier": "frontier", "difficulty": 0, "income_base": 18, "desc": "跨河桥头堡战区，在桥头现场拍下光棱塔/磁暴线圈极易守难攻。"},
	{"id": "s_2_1", "col": 2, "row": 1, "name": "丘陵立交", "map_id": "yr_hills", "theater": "TEMPERATE", "mode": "2v2", "players": 4, "tier": "multiplayer", "difficulty": 1, "income_base": 24, "desc": "经典 4 人高桥立体战区，控制制高点与跨河大桥即可掌控中路动脉！"},
	{"id": "s_3_1", "col": 3, "row": 1, "name": "四角争霸区", "map_id": "yr_fourcorners", "theater": "TEMPERATE", "mode": "4p_war", "players": 4, "tier": "multiplayer", "difficulty": 1, "income_base": 28, "desc": "4 方混战大地图！四股势力齐聚中央富矿盆地，乱战抢矿超刺激！"},
	{"id": "s_4_1", "col": 4, "row": 1, "name": "电路板重镇", "map_id": "yr_crctbrd", "theater": "URBAN", "mode": "2v2", "players": 4, "tier": "fortress", "difficulty": 2, "income_base": 30, "desc": "东岸工业枢纽城市，四通八达的桥梁与巷战防线。"},
	{"id": "s_5_1", "col": 5, "row": 1, "name": "零点核心城", "map_id": "yr_groundze", "theater": "NEWURBAN", "mode": "2v2", "players": 4, "tier": "fortress", "difficulty": 2, "income_base": 34, "desc": "铁幕总司令部正北门户，密集城防与重工群驻守！"},

	# ---- Row 2: 西岸总基地 → 中央决战走廊 → 东岸总司令部 ----
	{"id": "s_0_2", "col": 0, "row": 2, "name": "霜港总指挥部", "map_id": "yr_newhghts", "theater": "TEMPERATE", "mode": "1v1", "players": 2, "tier": "home", "difficulty": 0, "income_base": 22, "desc": "我军西岸大本营！可随时放大进来现场扩建电厂、矿场、车厂、造大军团开往前线。"},
	{"id": "s_1_2", "col": 1, "row": 2, "name": "宝石富矿谷", "map_id": "yr_valley", "theater": "TEMPERATE", "mode": "1v1", "players": 2, "tier": "resource", "difficulty": 0, "income_base": 26, "desc": "遍布高价值彩矿的富饶山谷，初期核心经济命脉。"},
	{"id": "s_2_2", "col": 2, "row": 2, "name": "亚马孙河谷", "map_id": "yr_amazon", "theater": "TEMPERATE", "mode": "2v2", "players": 4, "tier": "multiplayer", "difficulty": 1, "income_base": 26, "desc": "水陆双栖 4 人高桥地图，可现场拍造船厂与重装装甲协同平推！"},
	{"id": "s_3_2", "col": 3, "row": 2, "name": "波托马克河", "map_id": "yr_potomac", "theater": "URBAN", "mode": "3p_ffa", "players": 3, "tier": "multiplayer", "difficulty": 1, "income_base": 28, "desc": "三方跨河混战都市区，夺占河岸高地即可炮击对岸基地。"},
	{"id": "s_4_2", "col": 4, "row": 2, "name": "绞肉机防线", "map_id": "yr_grinder", "theater": "TEMPERATE", "mode": "1v1", "players": 2, "tier": "fortress", "difficulty": 2, "income_base": 30, "desc": "通往敌方总司令部的钢铁绞肉隘口，适合重坦与超武对轰！"},
	{"id": "s_5_2", "col": 5, "row": 2, "name": "铁幕战区司令部", "map_id": "yr_irvineca", "theater": "NEWURBAN", "mode": "2v2", "players": 4, "tier": "hq", "difficulty": 2, "income_base": 45, "desc": "最终决战超大型 8 出生点都市总司令部！彻底攻克此战区即赢得大世界全面胜利！"},

	# ---- Row 3: 南域沙漠矿带 & 海洋战区 ----
	{"id": "s_0_3", "col": 0, "row": 3, "name": "沙丘巡逻站", "map_id": "yr_dunepatr", "theater": "DESERT", "mode": "1v1", "players": 2, "tier": "frontier", "difficulty": 0, "income_base": 16, "desc": "西南沙漠前哨，视野开阔，适合快速坦克突袭开荒。"},
	{"id": "s_1_3", "col": 1, "row": 3, "name": "干热矿漠", "map_id": "yr_dryheat", "theater": "DESERT", "mode": "3p_ffa", "players": 3, "tier": "resource", "difficulty": 1, "income_base": 24, "desc": "三方争夺的烈日矿漠，油井与金矿储量惊人。"},
	{"id": "s_2_3", "col": 2, "row": 3, "name": "埃及古遗迹", "map_id": "yr_tourofegypt", "theater": "DESERT", "mode": "2v2", "players": 4, "tier": "multiplayer", "difficulty": 1, "income_base": 26, "desc": "金字塔与神庙林立的 4 人沙漠大战场，解放必掉重磅战地空投！"},
	{"id": "s_3_3", "col": 3, "row": 3, "name": "猪湾登陆战", "map_id": "yr_bayopigs", "theater": "URBAN", "mode": "2v2", "players": 4, "tier": "multiplayer", "difficulty": 1, "income_base": 28, "desc": "经典海湾大型多人图，支持建船厂跨海两栖登陆包抄！"},
	{"id": "s_4_3", "col": 4, "row": 3, "name": "太平洋高地", "map_id": "yr_pacific", "theater": "TEMPERATE", "mode": "2v2", "players": 4, "tier": "fortress", "difficulty": 2, "income_base": 32, "desc": "东南海岛要塞群，海空联合作战的终极试炼场。"},
	{"id": "s_5_3", "col": 5, "row": 3, "name": "竞技场禁卫军", "map_id": "yr_arena", "theater": "URBAN", "mode": "4p_war", "players": 4, "tier": "fortress", "difficulty": 2, "income_base": 36, "desc": "总司令部南翼 4 方精锐大混战区，攻破即可南北合围总司令部！"}
]

static var _by_id: Dictionary = {}
static var _by_grid: Dictionary = {}

static func _ensure_index() -> void:
	if not _by_id.is_empty():
		return
	for row: Dictionary in SECTORS:
		_by_id[str(row.id)] = row
		_by_grid[Vector2i(int(row.col), int(row.row))] = row

static func all_sectors() -> Array[Dictionary]:
	_ensure_index()
	return SECTORS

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
	return "s_0_2"

static func hq_sector_id() -> String:
	return "s_5_2"

static func preview_texture_path(sector_id: String) -> String:
	var s := sector(sector_id)
	var mid := str(s.get("map_id", "yr_newhghts"))
	return "res://assets/maps/yr/%s_preview.png" % mid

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
		return Vector2(0.5, 2.5)
	return Vector2(float(s.col) + 0.5, float(s.row) + 0.5)

## 四邻接相连战区（无缝拼接共享边）
static func neighbors(sector_id: String) -> Array[String]:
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
	# 默认标准 1v1
	return [
		{"country": player_country, "team": 1, "seat": 0, "spawn": 0, "color": "auto"},
		{"country": enemy_country, "team": 2, "seat": 1, "spawn": 1, "difficulty": diff, "color": "auto"}
	]
