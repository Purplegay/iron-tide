extends RefCounted
## 《铁潮：战区指挥》虚构世界战区大地图与单位配置（卡斯蒂尔走廊）。

const MAX_TURNS := 12
const FACTION_ALLIED := "美国"
const FACTION_SOVIET := "苏俄"

const WORLD_TITLE := "卡斯蒂尔走廊 · 虚构战区"
const WORLD_SUBTITLE := "北陆联军与铁幕集团围绕卡斯蒂尔河谷展开 12 回合战区争夺"

const NODE_KINDS := {
	"hq": {"label": "总指挥部", "desc": "核心补给源与司令部。夺下敌方司令部并保持补给连通守住 1 回合即获胜。"},
	"mine": {"label": "矿区", "desc": "每回合稳定产出大量资金，用于整补、招募与抢修桥梁。"},
	"depot": {"label": "物资兵站", "desc": "后勤中转节点，提供稳定战略补给产出。"},
	"bridge": {"label": "跨河大桥", "desc": "跨河交通咽喉。桥梁被炸毁后会阻断通行与补给线，需派部队花费资金与补给抢修。"},
	"rail_hub": {"label": "铁路枢纽", "desc": "前线铁路动脉核心。保持铁路连通时，前线整补与重装补员效率大幅提升。"},
	"airfield": {"label": "前线机场", "desc": "控制后提供周边确认侦察视野，并为前线作战提供空中掩护加成。"},
	"pass": {"label": "山地隘口", "desc": "连接北线铁路枢纽与南线矿谷的中部要道，可用于侧击或绕行接通南线补给。"},
	"fortress": {"label": "前沿要塞", "desc": "敌方东岸坚固防线，自带守军工事加成。"}
}

const NODES := [
	{
		"id": "west_hq", "name": "霜港总指挥部", "kind": "hq",
		"pos": Vector2(0.08, 0.49), "initial_owner": "ally",
		"rail": true, "bridge": false, "funds": 220, "supply": 40,
		"rts_map": "exp_plain", "desc": "北陆联军西岸总补给源。全部补给线由此向外延伸。"
	},
	{
		"id": "west_mine", "name": "灰岩矿区", "kind": "mine",
		"pos": Vector2(0.15, 0.21), "initial_owner": "ally",
		"rail": false, "bridge": false, "funds": 320, "supply": 10,
		"rts_map": "ore_frontier", "desc": "西岸露天矿场，为北线推进提供核心军费。"
	},
	{
		"id": "north_depot", "name": "白桦物资站", "kind": "depot",
		"pos": Vector2(0.28, 0.30), "initial_owner": "ally",
		"rail": true, "bridge": false, "funds": 80, "supply": 35,
		"rts_map": "exp_plain", "desc": "北线铁路编组站，直接衔接铁河大桥。"
	},
	{
		"id": "iron_bridge", "name": "铁河大桥", "kind": "bridge",
		"pos": Vector2(0.45, 0.25), "initial_owner": "ally",
		"rail": true, "bridge": true, "funds": 40, "supply": 10,
		"repair_funds": 240, "repair_supply": 25,
		"rts_map": "river_delta", "desc": "横跨卡斯蒂尔河的铁路公路两用桥。一旦失守或被炸断，北线前锋将立即断供。"
	},
	{
		"id": "rail_hub", "name": "红松铁路枢纽", "kind": "rail_hub",
		"pos": Vector2(0.62, 0.29), "initial_owner": "enemy",
		"rail": true, "bridge": false, "funds": 160, "supply": 45,
		"rts_map": "exp_plain", "desc": "东岸核心铁路枢纽。夺下并接通铁路后，前线整补可完全修复并解锁重装补员。"
	},
	{
		"id": "north_airfield", "name": "鹰巢前线机场", "kind": "airfield",
		"pos": Vector2(0.77, 0.16), "initial_owner": "enemy",
		"rail": false, "bridge": false, "funds": 120, "supply": 20,
		"rts_map": "canal_city", "desc": "北翼高地机场，敌方快速突击群常由此绕后切断铁河大桥补给。"
	},
	{
		"id": "south_ford", "name": "黑水渡口", "kind": "bridge",
		"pos": Vector2(0.27, 0.74), "initial_owner": "ally",
		"rail": false, "bridge": true, "funds": 40, "supply": 15,
		"repair_funds": 200, "repair_supply": 20,
		"rts_map": "crossings", "desc": "南线河谷渡桥。北桥若断，可由此经南线开辟第二条补给动脉。"
	},
	{
		"id": "south_mine", "name": "赤铜矿谷", "kind": "mine",
		"pos": Vector2(0.47, 0.79), "initial_owner": "enemy",
		"rail": false, "bridge": false, "funds": 360, "supply": 15,
		"rts_map": "ore_frontier", "desc": "富矿山谷，掌控后显著充实军费，并打通前往石门隘口的南线走廊。"
	},
	{
		"id": "stone_pass", "name": "石门隘口", "kind": "pass",
		"pos": Vector2(0.57, 0.56), "initial_owner": "enemy",
		"rail": false, "bridge": false, "funds": 60, "supply": 15,
		"rts_map": "exp_plain", "desc": "南北两线的咽喉通道。北桥被炸后，可由赤铜矿谷经此为红松枢纽接通绕行补给。"
	},
	{
		"id": "south_depot", "name": "松岭兵站", "kind": "depot",
		"pos": Vector2(0.73, 0.74), "initial_owner": "enemy",
		"rail": false, "bridge": false, "funds": 110, "supply": 30,
		"rts_map": "ore_frontier", "desc": "敌方南线后勤基地，直通黑铁要塞与司令部南翼。"
	},
	{
		"id": "east_bastion", "name": "黑铁要塞", "kind": "fortress",
		"pos": Vector2(0.80, 0.48), "initial_owner": "enemy",
		"rail": true, "bridge": false, "funds": 140, "supply": 25,
		"rts_map": "exp_fortress", "desc": "铁幕集团东岸主防线，控扼直达战区司令部的铁路正门。"
	},
	{
		"id": "east_hq", "name": "铁幕战区司令部", "kind": "hq",
		"pos": Vector2(0.92, 0.45), "initial_owner": "enemy",
		"rail": true, "bridge": false, "funds": 200, "supply": 40,
		"rts_map": "exp_fortress", "desc": "敌方战区指挥中枢。夺下并在补给连通状态下守住 1 回合即可赢得战区胜利。"
	}
]

## 无向路网：rail=true 表示铁路干线（连通时为铁路级补给），否则为公路。
const EDGES := [
	{"a": "west_hq", "b": "west_mine", "rail": false},
	{"a": "west_mine", "b": "north_depot", "rail": false},
	{"a": "west_hq", "b": "north_depot", "rail": true},
	{"a": "north_depot", "b": "iron_bridge", "rail": true},
	{"a": "iron_bridge", "b": "rail_hub", "rail": true},
	{"a": "rail_hub", "b": "north_airfield", "rail": false},
	{"a": "iron_bridge", "b": "north_airfield", "rail": false},
	{"a": "rail_hub", "b": "east_bastion", "rail": true},
	{"a": "north_airfield", "b": "east_bastion", "rail": false},
	{"a": "rail_hub", "b": "stone_pass", "rail": false},
	{"a": "west_hq", "b": "south_ford", "rail": false},
	{"a": "south_ford", "b": "south_mine", "rail": false},
	{"a": "south_mine", "b": "stone_pass", "rail": false},
	{"a": "south_mine", "b": "south_depot", "rail": false},
	{"a": "stone_pass", "b": "south_depot", "rail": false},
	{"a": "stone_pass", "b": "east_bastion", "rail": false},
	{"a": "south_depot", "b": "east_bastion", "rail": false},
	{"a": "south_depot", "b": "east_hq", "rail": false},
	{"a": "east_bastion", "b": "east_hq", "rail": true}
]

## 虚构大陆地形矢量（归一化 0..1 坐标，用于手绘大地图画布）
const TERRAIN_LANDMASS := [
	Vector2(0.03, 0.08), Vector2(0.97, 0.06), Vector2(0.98, 0.92),
	Vector2(0.84, 0.95), Vector2(0.22, 0.94), Vector2(0.04, 0.86), Vector2(0.02, 0.34)
]

const TERRAIN_RIVER_MAIN := [
	Vector2(0.49, 0.02), Vector2(0.46, 0.14), Vector2(0.45, 0.25),
	Vector2(0.42, 0.40), Vector2(0.37, 0.56), Vector2(0.29, 0.72),
	Vector2(0.24, 0.88), Vector2(0.19, 0.99)
]

const TERRAIN_RIVER_BRANCH := [
	Vector2(0.42, 0.40), Vector2(0.51, 0.46), Vector2(0.64, 0.42), Vector2(0.75, 0.34)
]

const TERRAIN_MOUNTAINS := [
	[Vector2(0.52, 0.47), Vector2(0.57, 0.43), Vector2(0.63, 0.48), Vector2(0.61, 0.62), Vector2(0.51, 0.61)],
	[Vector2(0.74, 0.30), Vector2(0.85, 0.28), Vector2(0.92, 0.35), Vector2(0.86, 0.41), Vector2(0.75, 0.39)],
	[Vector2(0.19, 0.06), Vector2(0.35, 0.08), Vector2(0.32, 0.17), Vector2(0.18, 0.15)]
]

const REGION_LABELS := [
	{"text": "霜港西岸", "pos": Vector2(0.14, 0.40)},
	{"text": "卡斯蒂尔河", "pos": Vector2(0.38, 0.48)},
	{"text": "北线铁路走廊", "pos": Vector2(0.54, 0.14)},
	{"text": "赤铜矿谷地", "pos": Vector2(0.48, 0.90)},
	{"text": "东岸铁幕防线", "pos": Vector2(0.85, 0.62)}
]

## 可招募兵种目录（完全使用游戏真实单位 ID）
const RECRUIT_CATALOG := {
	FACTION_ALLIED: [
		{"id": "E1", "funds": 110, "supply": 8, "power": 12.0, "rail_only": false, "role": "步兵"},
		{"id": "GGI", "funds": 150, "supply": 10, "power": 18.0, "rail_only": false, "role": "反甲步兵"},
		{"id": "FV", "funds": 210, "supply": 14, "power": 24.0, "rail_only": false, "role": "机动支援"},
		{"id": "MTNK", "funds": 260, "supply": 18, "power": 32.0, "rail_only": false, "role": "主战坦克"},
		{"id": "SREF", "funds": 380, "supply": 26, "power": 46.0, "rail_only": true, "role": "铁路重装"}
	],
	FACTION_SOVIET: [
		{"id": "E2", "funds": 100, "supply": 8, "power": 11.0, "rail_only": false, "role": "步兵"},
		{"id": "FLAKT", "funds": 140, "supply": 10, "power": 16.0, "rail_only": false, "role": "防空步兵"},
		{"id": "HTK", "funds": 190, "supply": 14, "power": 23.0, "rail_only": false, "role": "机动支援"},
		{"id": "HTNK", "funds": 270, "supply": 18, "power": 34.0, "rail_only": false, "role": "主战坦克"},
		{"id": "APOC", "funds": 420, "supply": 30, "power": 52.0, "rail_only": true, "role": "铁路重装"}
	]
}

const UNIT_POWER := {
	"E1": 12.0, "GGI": 18.0, "FV": 24.0, "MTNK": 32.0, "SREF": 46.0, "MGTK": 40.0,
	"E2": 11.0, "FLAKT": 16.0, "HTK": 23.0, "HTNK": 34.0, "APOC": 52.0, "SHK": 22.0
}

static var _node_cache: Dictionary = {}

static func node_map() -> Dictionary:
	if _node_cache.is_empty():
		for row: Dictionary in NODES:
			_node_cache[str(row.id)] = row
	return _node_cache

static func node(id: String) -> Dictionary:
	return node_map().get(id, {})

static func node_name(id: String) -> String:
	return str(node(id).get("name", id))

static func neighbors(id: String) -> Array[String]:
	var result: Array[String] = []
	for edge: Dictionary in EDGES:
		if edge.a == id:
			result.append(str(edge.b))
		elif edge.b == id:
			result.append(str(edge.a))
	return result

static func edge_between(a: String, b: String) -> Dictionary:
	for edge: Dictionary in EDGES:
		if (edge.a == a and edge.b == b) or (edge.a == b and edge.b == a):
			return edge
	return {}

static func is_adjacent(a: String, b: String) -> bool:
	return not edge_between(a, b).is_empty()

static func recruit_list(country: String) -> Array:
	return RECRUIT_CATALOG.get(country, RECRUIT_CATALOG[FACTION_ALLIED])

static func recruit_spec(country: String, unit_id: String) -> Dictionary:
	for row: Dictionary in recruit_list(country):
		if str(row.id) == unit_id:
			return row
	return {}

static func unit_name(unit_id: String) -> String:
	var data := GameData.get_unit(unit_id)
	if not data.is_empty():
		return str(data.get("name", unit_id))
	return unit_id

static func unit_power(row: Dictionary) -> float:
	var base := float(UNIT_POWER.get(str(row.get("id", "")), 20.0))
	var hp := clampf(float(row.get("hp", 1.0)), 0.05, 1.0)
	var rank := clampi(int(row.get("rank", 0)), 0, 2)
	return base * (0.45 + 0.55 * hp) * (1.0 + 0.22 * rank)

static func initial_player_legions(country: String) -> Array:
	var is_soviet := country == FACTION_SOVIET
	var tank := "HTNK" if is_soviet else "MTNK"
	var ifv := "HTK" if is_soviet else "FV"
	var inf := "E2" if is_soviet else "E1"
	var heavy_inf := "FLAKT" if is_soviet else "GGI"
	return [
		{
			"id": "legion_1",
			"name": "第一装甲集群",
			"role": "北线突击主力",
			"node": "iron_bridge",
			"last_safe_node": "north_depot",
			"order": {},
			"units": [
				_make_unit("p1_1", tank, 1.0, 1, 1.0),
				_make_unit("p1_2", tank, 1.0, 0, 0.0),
				_make_unit("p1_3", tank, 0.92, 0, 0.0),
				_make_unit("p1_4", ifv, 1.0, 0, 0.0),
				_make_unit("p1_5", heavy_inf, 1.0, 0, 0.0),
				_make_unit("p1_6", inf, 1.0, 0, 0.0),
				_make_unit("p1_7", inf, 1.0, 0, 0.0)
			]
		},
		{
			"id": "legion_2",
			"name": "第二机动师",
			"role": "预备与两翼支援",
			"node": "west_hq",
			"last_safe_node": "west_hq",
			"order": {},
			"units": [
				_make_unit("p2_1", tank, 1.0, 0, 0.0),
				_make_unit("p2_2", ifv, 1.0, 0, 0.0),
				_make_unit("p2_3", ifv, 1.0, 0, 0.0),
				_make_unit("p2_4", heavy_inf, 1.0, 0, 0.0),
				_make_unit("p2_5", inf, 1.0, 0, 0.0),
				_make_unit("p2_6", inf, 1.0, 0, 0.0)
			]
		}
	]

static func initial_enemy_forces(enemy_country: String) -> Array:
	var is_soviet := enemy_country == FACTION_SOVIET
	var tank := "HTNK" if is_soviet else "MTNK"
	var ifv := "HTK" if is_soviet else "FV"
	var inf := "E2" if is_soviet else "E1"
	var heavy_inf := "FLAKT" if is_soviet else "GGI"
	var heavy_tank := "APOC" if is_soviet else "SREF"
	return [
		{
			"id": "e_hub_guard",
			"name": "红松枢纽守备旅",
			"role": "守枢纽",
			"node": "rail_hub",
			"intent_node": "rail_hub",
			"last_seen_node": "rail_hub",
			"last_seen_turn": 1,
			"units": [
				_make_unit("eh_1", tank, 0.90, 0, 0.0),
				_make_unit("eh_2", ifv, 1.0, 0, 0.0),
				_make_unit("eh_3", heavy_inf, 1.0, 0, 0.0),
				_make_unit("eh_4", inf, 1.0, 0, 0.0),
				_make_unit("eh_5", inf, 1.0, 0, 0.0)
			]
		},
		{
			"id": "e_raider",
			"name": "鹰巢破袭突击群",
			"role": "切补给",
			"node": "north_airfield",
			"intent_node": "iron_bridge",
			"last_seen_node": "north_airfield",
			"last_seen_turn": 1,
			"units": [
				_make_unit("er_1", tank, 1.0, 0, 0.0),
				_make_unit("er_2", ifv, 1.0, 1, 1.0),
				_make_unit("er_3", ifv, 1.0, 0, 0.0),
				_make_unit("er_4", inf, 1.0, 0, 0.0),
				_make_unit("er_5", inf, 1.0, 0, 0.0)
			]
		},
		{
			"id": "e_south_guard",
			"name": "赤铜矿谷警备团",
			"role": "守矿区",
			"node": "south_mine",
			"intent_node": "south_mine",
			"last_seen_node": "south_mine",
			"last_seen_turn": 1,
			"units": [
				_make_unit("es_1", tank, 0.85, 0, 0.0),
				_make_unit("es_2", ifv, 1.0, 0, 0.0),
				_make_unit("es_3", inf, 1.0, 0, 0.0),
				_make_unit("es_4", inf, 1.0, 0, 0.0)
			]
		},
		{
			"id": "e_pass_watch",
			"name": "石门山地连",
			"role": "守隘口",
			"node": "stone_pass",
			"intent_node": "stone_pass",
			"last_seen_node": "stone_pass",
			"last_seen_turn": 1,
			"units": [
				_make_unit("ep_1", ifv, 1.0, 0, 0.0),
				_make_unit("ep_2", heavy_inf, 1.0, 0, 0.0),
				_make_unit("ep_3", inf, 1.0, 0, 0.0)
			]
		},
		{
			"id": "e_reserve",
			"name": "黑铁预备装甲师",
			"role": "调预备队",
			"node": "east_bastion",
			"intent_node": "east_bastion",
			"last_seen_node": "east_bastion",
			"last_seen_turn": 1,
			"units": [
				_make_unit("eb_1", heavy_tank, 1.0, 1, 1.0),
				_make_unit("eb_2", tank, 1.0, 0, 0.0),
				_make_unit("eb_3", tank, 1.0, 0, 0.0),
				_make_unit("eb_4", heavy_inf, 1.0, 0, 0.0),
				_make_unit("eb_5", inf, 1.0, 0, 0.0)
			]
		},
		{
			"id": "e_hq_guard",
			"name": "司令部直属卫队",
			"role": "守司令部",
			"node": "east_hq",
			"intent_node": "east_hq",
			"last_seen_node": "east_hq",
			"last_seen_turn": 1,
			"units": [
				_make_unit("eq_1", heavy_tank, 1.0, 1, 1.0),
				_make_unit("eq_2", tank, 1.0, 0, 0.0),
				_make_unit("eq_3", ifv, 1.0, 0, 0.0),
				_make_unit("eq_4", heavy_inf, 1.0, 0, 0.0),
				_make_unit("eq_5", inf, 1.0, 0, 0.0)
			]
		}
	]

static func _make_unit(uid: String, id: String, hp: float, rank: int, xp: float) -> Dictionary:
	return {"uid": uid, "id": id, "hp": clampf(hp, 0.05, 1.0), "rank": rank, "xp": xp}
