class_name ChroniclesLevelBuilder
extends RefCounted
## 构建《第一章 · 炉边的回音》三幕独立 3D 开放多路剧情地图：
##   - Zone 0 (radio_outpost)：雪夜前哨要塞（92m×92m 多路战壕/高地坡道 + 敌方前沿兵营/碉堡据点）
##   - Zone 1 (frozen_convoy_valley)：冰封补给谷（76m×100m 三路开放河谷：中路公路 + 西坡战壕 + 东侧冰河绕道 + 3 条横向穿插道）
##   - Zone 2 (river_bridgehead)：冻河渡口桥头堡黎明决战（88m×74m 多翼河岸码头 + 接应装甲车队 + 南岸敌方兵营/战车场）

const ARENA_HALF := 46.0

static func build_zone(parent: Node3D, zone_id: String, chapter_data: Dictionary, already_collected: Array = []) -> Dictionary:
	match zone_id:
		"frozen_convoy_valley":
			return build_frozen_convoy_valley(parent, chapter_data, already_collected)
		"river_bridgehead":
			return build_river_bridgehead(parent, chapter_data, already_collected)
		"vladivostok_boss":
			return build_vladivostok_boss(parent, chapter_data, already_collected)
		_:
			return build_hearth_echo(parent, chapter_data, already_collected)

static func build_hearth_echo(parent: Node3D, chapter_data: Dictionary, already_collected: Array = []) -> Dictionary:
	var root := Node3D.new()
	root.name = "HearthEchoArena"
	parent.add_child(root)

	_setup_environment(root, "night")

	var mat_snow := ChroniclesNativeMaterials.snow()
	var mat_wood := ChroniclesNativeMaterials.wood()
	var mat_sandbag := ChroniclesNativeMaterials.sandbag()
	var mat_brick := ChroniclesNativeMaterials.brick()
	var mat_metal := ChroniclesNativeMaterials.soviet_steel()
	var mat_soviet_red := _ally_house_armor_mat(root)
	var mat_pine := ChroniclesNativeMaterials.pine_foliage(false)
	var mat_pine_snow := ChroniclesNativeMaterials.snow()

	# 1. 《红警3：起义时刻》摩尔曼斯克雪港原生 3D 地图（真实 3D 地形 + 16 层原版地表/法线混合 + 130 段铁轨公路 + 苏联哨塔/营房/铁丝网/雪松/冰港）
	var uprising_map: ChroniclesUprisingMap = null
	if ChroniclesUprisingMap.has_map("murmansk_outpost"):
		var clear_circles: Array = [
			{"center": Vector3(0.0, 0.0, 0.0), "radius": 13.5},          # 中心电台广场与射击走廊
			{"center": Vector3(0.0, 0.0, -13.0), "radius": 6.5},         # 北向正面交火通道
			{"center": Vector3(-8.0, 0.0, -10.5), "radius": 4.2},        # 左侧建塔平地
			{"center": Vector3(8.5, 0.0, -10.5), "radius": 4.2},         # 右侧建塔平地
			{"center": Vector3(-24.0, 0.0, -18.5), "radius": 8.5},       # 西北战术高地平台与坡道
			{"center": Vector3(0.0, 0.0, -34.5), "radius": 7.0},         # 北口突围撤离光柱
			{"center": Vector3(-16.5, 0.0, -25.0), "radius": 6.2},       # 西翼敌方碉堡
			{"center": Vector3(17.5, 0.0, -25.0), "radius": 6.2},        # 东翼敌方碉堡
			{"center": Vector3(-28.0, 0.0, -28.0), "radius": 7.5},       # 西北敌方兵营
			{"center": Vector3(28.0, 0.0, -26.5), "radius": 7.5},        # 东北敌方兵营
			{"center": Vector3(13.2, 0.0, -11.4), "radius": 4.5},        # 东北天启残骸
			{"center": Vector3(17.5, 0.0, -9.5), "radius": 5.0},         # 东侧苏联战斗碉堡
			{"center": Vector3(11.5, 0.0, 16.5), "radius": 4.5},         # 南侧补给卡车
		]
		_append_collectible_clears(clear_circles, chapter_data, "radio_outpost")
		uprising_map = ChroniclesUprisingMap.load_map(root, "murmansk_outpost", {
			"terrain_tint": Color(0.76, 0.82, 0.90, 1.0),
			"road_tint": Color(0.74, 0.80, 0.88, 1.0),
			"prop_tint": Color(0.80, 0.85, 0.92, 1.0),
			"normal_strength": 0.78,
			"exclude_circles": clear_circles,
			"max_worklights": 0,
		})
	if uprising_map == null:
		# 兜底回退：程序化雪地主地面 + 战备道路
		_add_static_box(root, "SnowGround", Vector3(0, -0.5, 0), Vector3(136.0, 1.0, 136.0), mat_snow, 1)
		var mat_road := ChroniclesNativeMaterials.frozen_road()
		_add_mesh_box(root, "RoadNS", Vector3(0, 0.015, -6.0), Vector3(6.2, 0.03, 86.0), mat_road)
		_add_mesh_box(root, "RoadEW", Vector3(0, 0.016, 0.0), Vector3(86.0, 0.03, 5.6), mat_road)
		_add_mesh_box(root, "RoadWestFlank", Vector3(-22.0, 0.015, -8.0), Vector3(4.6, 0.03, 58.0), mat_road)
		_add_mesh_box(root, "RoadEastFlank", Vector3(22.0, 0.015, -8.0), Vector3(4.6, 0.03, 58.0), mat_road)
		_add_mesh_box(root, "RoadNorthCross", Vector3(0.0, 0.016, -24.0), Vector3(64.0, 0.03, 4.8), mat_road)
	else:
		# 保留侧翼路径标记锚点（供路线索引与兼容校验，视觉由起义原版道路承担）
		var flank_anchor := Node3D.new()
		flank_anchor.name = "RoadWestFlank"
		flank_anchor.position = Vector3(-22.0, uprising_map.get_height_at(-22.0, -8.0), -8.0)
		root.add_child(flank_anchor)

	# 2. 战场四周空气边界墙与雪林松树围挡
	var wall_h := 5.0
	_add_collider_box(root, "BoundN", Vector3(0, wall_h * 0.5, -ARENA_HALF), Vector3(ARENA_HALF * 2.0 + 4.0, wall_h, 2.0), 1)
	_add_collider_box(root, "BoundS", Vector3(0, wall_h * 0.5, ARENA_HALF), Vector3(ARENA_HALF * 2.0 + 4.0, wall_h, 2.0), 1)
	_add_collider_box(root, "BoundW", Vector3(-ARENA_HALF, wall_h * 0.5, 0), Vector3(2.0, wall_h, ARENA_HALF * 2.0 + 4.0), 1)
	_add_collider_box(root, "BoundE", Vector3(ARENA_HALF, wall_h * 0.5, 0), Vector3(2.0, wall_h, ARENA_HALF * 2.0 + 4.0), 1)

	# 3. 中心电台堡垒与炉火炊事点
	var radio_pos := Vector3(0.0, 0.0, 2.6)
	var radar_dish := _build_radio_post(root, radio_pos, mat_wood, mat_metal, mat_soviet_red)

	var campfire_pos := Vector3(-3.4, 0.0, 3.8)
	var campfire_light := _build_campfire_and_pot(root, campfire_pos, mat_metal, mat_wood)

	var soup_pos := Vector3(3.4, 0.0, 3.8)
	_build_soup_supply_crate(root, soup_pos, mat_wood, mat_soviet_red, mat_metal)

	# 4. 内圈环形沙袋防线（半高掩体，方便越肩探头与卧倒架枪）
	var sandbag_blocks: Array = [
		[Vector3(0.0, 0.52, -4.8), Vector3(5.6, 1.05, 1.0), 0.0],
		[Vector3(-6.4, 0.52, -2.2), Vector3(4.2, 1.05, 1.0), 0.55],
		[Vector3(6.4, 0.52, -2.2), Vector3(4.2, 1.05, 1.0), -0.55],
		[Vector3(-8.2, 0.52, 3.4), Vector3(4.4, 1.05, 1.0), 1.48],
		[Vector3(8.2, 0.52, 3.4), Vector3(4.4, 1.05, 1.0), -1.48],
		[Vector3(0.0, 0.52, 9.2), Vector3(6.2, 1.05, 1.0), 0.0],
	]
	for idx in sandbag_blocks.size():
		var sb: Array = sandbag_blocks[idx]
		_add_static_box(root, "InnerSandbag_%d" % idx, sb[0], sb[1], mat_sandbag, 1, float(sb[2]))

	# 5. 中远景立体掩体：原生起义 3D 天启战损残骸、军用卡车、巨岩、西侧废弃旧仓与东侧瞭望塔
	_add_static_box(root, "NorthLogA", Vector3(-6.5, 0.72, -13.5), Vector3(4.8, 1.45, 1.2), mat_wood, 1, 0.18)
	_add_static_box(root, "NorthLogB", Vector3(6.8, 0.72, -14.2), Vector3(4.8, 1.45, 1.2), mat_wood, 1, -0.22)
	# 东北战损天启坦克残骸（原生起义 3D 网格 + 碰撞体掩体）
	ChroniclesRa3Props.spawn_vehicle(root, "apoc_wreck", Vector3(13.2, 0.0, -11.4), 5.6, -34.0, false, "NorthApocWreck")
	_add_collider_box(root, "NorthApocWreckCol", Vector3(13.2, 1.15, -11.4), Vector3(4.6, 2.3, 3.2), 1)

	# 西侧废弃旧仓残墙（未加载起义实景时作为回退掩体；起义实景下由原版苏联营房与木屋替代）
	if uprising_map == null:
		_add_static_box(root, "OldWarehouseWallA", Vector3(-18.0, 2.1, -11.5), Vector3(8.5, 4.2, 0.9), mat_brick, 1, 0.0)
		_add_static_box(root, "OldWarehouseWallB", Vector3(-21.8, 2.1, -15.5), Vector3(0.9, 4.2, 7.6), mat_brick, 1, 0.0)
		_add_static_box(root, "OldWarehouseRoof", Vector3(-18.2, 4.35, -14.2), Vector3(8.8, 0.35, 6.2), mat_metal, 1, 0.0)
	_add_lamp_post(root, Vector3(-13.2, 0.0, -9.8), Color(1.0, 0.82, 0.52), 0.72)

	# 东侧原版起义 3D 苏联战斗碉堡 + 补给箱 + 探照灯（替换旧方块哨塔）
	ChroniclesRa3Props.spawn_vehicle(root, "sb_bunker", Vector3(17.5, 0.0, -9.5), 6.8, -35.0, false, "EastSovietBunker")
	_add_collider_box(root, "EastSovietBunkerCol", Vector3(17.5, 1.6, -9.5), Vector3(5.2, 3.2, 5.2), 1)
	ChroniclesRa3Props.spawn_vehicle(root, "np_crate", Vector3(4.8, 0.0, 5.2), 1.5, 22.0, false, "CampCrate")
	_add_lamp_post(root, Vector3(13.5, 0.0, 6.5), Color(0.75, 0.88, 1.0), 0.65)
	_add_lamp_post(root, Vector3(-13.5, 0.0, 7.2), Color(1.0, 0.78, 0.48), 0.65)

	# 东/西侧中距沙袋掩体 + 原生起义 3D 巨岩与军用补给卡车
	_add_static_box(root, "WestCover", Vector3(-15.5, 0.65, 2.5), Vector3(1.2, 1.3, 5.2), mat_sandbag, 1, 0.15)
	_add_static_box(root, "EastCover", Vector3(15.5, 0.65, 2.2), Vector3(1.2, 1.3, 5.2), mat_sandbag, 1, -0.15)
	ChroniclesRa3Props.spawn_static_prop(root, "truck", Vector3(11.5, 0.0, 16.5), 2.9, -22.0, Color(0.86, 0.90, 0.96), "SouthSupplyTruck")
	_add_collider_box(root, "SouthSupplyTruckCol", Vector3(11.5, 1.4, 16.5), Vector3(7.0, 2.8, 2.7), 1, -22.0)
	for rp in [
		[Vector3(-12.5, 0.0, -16.8), 2.3, 18.0],
		[Vector3(16.8, 0.0, 11.4), 2.5, 112.0],
		[Vector3(-16.2, 0.0, 14.5), 2.1, -65.0],
	]:
		var rpos: Vector3 = rp[0]
		ChroniclesRa3Props.spawn_static_prop(root, "rock", rpos, float(rp[1]), float(rp[2]), Color(0.84, 0.88, 0.96))
		_add_collider_box(root, "RockCol", rpos + Vector3(0.0, 0.9, 0.0), Vector3(2.2, 1.8, 2.2), 1)

	# 5.5 新增多路线战术高地与侧翼战壕（西北可登高俯射平台 + 东北木材厂绕后通道 + 南翼备战沙袋）
	_add_static_box(root, "NWRidgePlatform", Vector3(-24.0, 0.85, -18.5), Vector3(9.0, 1.7, 7.5), mat_brick, 1, 0.0)
	var nw_ramp := _add_static_box(root, "NWRidgeRamp", Vector3(-24.0, 0.42, -11.8), Vector3(4.2, 0.35, 7.2), mat_wood, 1, 0.0)
	nw_ramp.rotation_degrees.x = 14.5
	_add_static_box(root, "NWRidgeCover", Vector3(-24.0, 2.22, -21.8), Vector3(7.6, 1.05, 0.9), mat_sandbag, 1, 0.0)

	_add_static_box(root, "NETrenchWallA", Vector3(23.5, 0.72, -16.5), Vector3(5.6, 1.45, 1.1), mat_wood, 1, -0.25)
	_add_static_box(root, "NETrenchWallB", Vector3(28.0, 0.72, -8.0), Vector3(1.1, 1.45, 6.2), mat_sandbag, 1, 0.12)
	_add_static_box(root, "MidNorthBunkerSandbag", Vector3(0.0, 0.55, -19.0), Vector3(5.2, 1.1, 1.0), mat_sandbag, 1, 0.0)
	ChroniclesRa3Props.spawn_vehicle(root, "reaper_wreck", Vector3(-11.5, 0.0, -21.0), 4.4, 38.0, false, "NWReaperWreck")
	_add_collider_box(root, "NWReaperWreckCol", Vector3(-11.5, 1.15, -21.0), Vector3(3.4, 2.3, 3.4), 1)
	_add_lamp_post(root, Vector3(-24.0, 1.7, -19.0), Color(1.0, 0.78, 0.44), 0.75)
	_add_lamp_post(root, Vector3(24.0, 0.0, -18.5), Color(0.68, 0.86, 1.0), 0.75)

	# 6. 四周环绕原生起义 3D 雪夜松林（外推至 40~43m 边界，释放宽阔多路机动空间）
	var tree_ring: Array = [
		Vector3(-40, 0, -40), Vector3(-28, 0, -42), Vector3(-12, 0, -43), Vector3(12, 0, -43),
		Vector3(28, 0, -41), Vector3(40, 0, -38), Vector3(-43, 0, -24), Vector3(-43, 0, -6),
		Vector3(-42, 0, 12), Vector3(-38, 0, 28), Vector3(-20, 0, 40), Vector3(0, 0, 41),
		Vector3(20, 0, 39), Vector3(38, 0, 28), Vector3(43, 0, 12), Vector3(43, 0, -10),
		Vector3(-34, 0, -32), Vector3(34, 0, -32), Vector3(-34, 0, 20), Vector3(34, 0, 19),
	]
	for idx in tree_ring.size():
		var prop_id := "tree_pine" if idx % 3 != 1 else "tree_broad"
		var h := 7.6 + float(idx % 4) * 1.45
		ChroniclesRa3Props.spawn_static_prop(root, prop_id, tree_ring[idx], h, float(idx * 47 % 360), Color(0.76, 0.85, 0.98), "RA3SnowTree_%d" % idx)

	# 7. 可收集的本区炉火列传物件
	var collectible_nodes := _spawn_zone_collectibles(root, chapter_data, "radio_outpost", already_collected, uprising_map)

	# 7.5 北口突围撤离光柱（击退全部波次并拔除兵营后点亮，引导玩家跑向北口公路切入第二幕）
	var extraction_pos := Vector3(0.0, 0.0, -34.5)
	var extraction_beacon := _build_extraction_beacon(root, extraction_pos, "ExtractionBeacon_Zone0")
	extraction_beacon.visible = false

	# 8. 雪夜降雪粒子
	var snow := _build_snow_particles(root)

	return {
		"zone_id": "radio_outpost",
		"root": root,
		"uprising_map": uprising_map,
		"uprising_map_id": uprising_map.map_id if uprising_map != null else "",
		"bounds_half_x": ARENA_HALF - 2.0,
		"bounds_half_z": ARENA_HALF - 2.0,
		"player_spawn": Vector3(0.0, 0.1, 6.2),
		"player_spawn_yaw": 0.0,
		"has_radio": true,
		"radio_pos": radio_pos,
		"soup_pos": soup_pos,
		"campfire_pos": campfire_pos,
		"default_power_pos": Vector3(-6.2, 0.0, 7.2),
		"radar_dish": radar_dish,
		"campfire_light": campfire_light,
		"snow_particles": snow,
		"collectible_nodes": collectible_nodes,
		"extraction_pos": extraction_pos,
		"extraction_beacon": extraction_beacon,
		"roadblock_pos": Vector3.INF,
		"roadblock_node": null,
		"ally_follow": false,
		"ally_posts": [
			Vector3(-3.8, 0.0, -2.5),
			Vector3(3.8, 0.0, -2.5),
			Vector3(0.0, 0.0, 6.4),
		],
		"flak_slots": [
			Vector3(-9.5, 0.0, -7.2),
			Vector3(9.5, 0.0, -7.2),
		],
		"spawn_lanes": {
			"north": [Vector3(-6.0, 0.0, -38.0), Vector3(0.0, 0.0, -39.5), Vector3(6.5, 0.0, -38.0)],
			"west": [Vector3(-38.5, 0.0, -8.0), Vector3(-39.0, 0.0, 2.0), Vector3(-37.0, 0.0, 12.5)],
			"east": [Vector3(38.5, 0.0, -8.5), Vector3(39.0, 0.0, 2.0), Vector3(37.0, 0.0, 12.5)],
			"nw_ridge": [Vector3(-34.0, 0.0, -32.0), Vector3(-24.0, 0.0, -36.0)],
			"ne_trench": [Vector3(34.0, 0.0, -30.0), Vector3(24.0, 0.0, -35.0)],
			"sky_north": [Vector3(-12.0, 5.5, -36.0), Vector3(0.0, 5.8, -38.0), Vector3(12.0, 5.4, -36.0)],
			"sky_east": [Vector3(34.0, 5.6, -16.0), Vector3(34.0, 5.6, 8.0)],
		},
	}

## 第二幕独立 3D 开放多路地图：冰封补给谷（76m × 100m 三路开放河谷 + 3 条横向穿插联络道 + 敌方兵营/战车场/碉堡）
static func build_frozen_convoy_valley(parent: Node3D, chapter_data: Dictionary, already_collected: Array = []) -> Dictionary:
	var root := Node3D.new()
	root.name = "FrozenConvoyValleyArena"
	parent.add_child(root)

	_setup_environment(root, "blizzard")

	var mat_snow := ChroniclesNativeMaterials.snow()
	var mat_road := ChroniclesNativeMaterials.frozen_road()
	var mat_wood := ChroniclesNativeMaterials.wood()
	var mat_sandbag := ChroniclesNativeMaterials.sandbag()
	var mat_brick := ChroniclesNativeMaterials.brick()
	var mat_metal := ChroniclesNativeMaterials.soviet_steel()
	var mat_soviet_red := _ally_house_armor_mat(root)

	# 1. 《红警3：起义时刻》罗马尼亚东欧古堡河谷原生 3D 地图（112m×144m 真实起伏山地 + 16 层地表/法线 + 原版古堡石墙/崖壁/石板泥路）
	var uprising_map: ChroniclesUprisingMap = null
	if ChroniclesUprisingMap.has_map("romania_valley"):
		var v_clears: Array = [
			{"center": Vector3(0.0, 0.0, 40.0), "radius": 10.0},        # 南口出生与小队集结区
			{"center": Vector3(0.0, 0.0, 20.0), "radius": 8.0},         # 南段公路掩体带
			{"center": Vector3(0.0, 0.0, 2.0), "radius": 9.0},          # 中段篝火与热汤补给区
			{"center": Vector3(0.0, 0.0, -14.0), "radius": 8.5},        # 中段碉堡交火通道
			{"center": Vector3(0.0, 0.0, -34.5), "radius": 11.0},       # 北端路障检查站与双碉堡
			{"center": Vector3(0.0, 0.0, -43.5), "radius": 7.5},        # 北口撤离光柱
			{"center": Vector3(-28.5, 0.0, 13.5), "radius": 9.0},       # 西侧高地哨台与坡道
			{"center": Vector3(-23.5, 0.0, -6.0), "radius": 7.5},       # 西翼敌方兵营
			{"center": Vector3(23.5, 0.0, -28.0), "radius": 8.5},       # 北端敌方战车场
			{"center": Vector3(-14.5, 0.0, -21.5), "radius": 6.5},      # 前沿红军旧兵站
			{"center": Vector3(-11.5, 0.0, 14.5), "radius": 5.0},       # 机甲残骸
			{"center": Vector3(-11.2, 0.0, -5.5), "radius": 5.0},       # 天启残骸
			{"center": Vector3(11.4, 0.0, -1.8), "radius": 5.0},        # 补给卡车
		]
		_append_collectible_clears(v_clears, chapter_data, "frozen_convoy_valley")
		uprising_map = ChroniclesUprisingMap.load_map(root, "romania_valley", {
			"terrain_tint": Color(0.75, 0.81, 0.90, 1.0),
			"road_tint": Color(0.73, 0.79, 0.88, 1.0),
			"prop_tint": Color(0.78, 0.84, 0.92, 1.0),
			"normal_strength": 0.82,
			"exclude_circles": v_clears,
			"max_worklights": 0,
		})
	if uprising_map == null:
		# 兜底回退：程序化三路河谷地面与道路
		_add_static_box(root, "ValleyGround", Vector3(0.0, -0.5, 0.0), Vector3(112.0, 1.0, 130.0), mat_snow, 1)
		_add_mesh_box(root, "ValleyHighway", Vector3(0.0, 0.018, 0.0), Vector3(7.8, 0.036, 98.0), mat_road)
		_add_mesh_box(root, "ValleyWestTrail", Vector3(-20.0, 0.016, 0.0), Vector3(5.2, 0.032, 86.0), mat_road)
		var ice_mat := StandardMaterial3D.new()
		ice_mat.albedo_color = Color(0.54, 0.74, 0.90)
		ice_mat.roughness = 0.20
		ice_mat.metallic = 0.22
		_add_mesh_box(root, "ValleyEastFrozenRiver", Vector3(20.5, 0.020, 0.0), Vector3(7.6, 0.032, 88.0), ice_mat)
		for cz: float in [20.0, 0.0, -18.0]:
			_add_mesh_box(root, "ValleyCrossLink_%d" % int(cz), Vector3(0.0, 0.019, cz), Vector3(46.0, 0.032, 4.8), mat_road)
	else:
		# 保留东西侧翼路线逻辑锚点（视觉完全由起义原版罗马尼亚古堡河谷实景承担）
		for anchor_spec in [
			["ValleyWestTrail", Vector3(-20.0, 0.0, 0.0)],
			["ValleyEastFrozenRiver", Vector3(20.5, 0.0, 0.0)],
		]:
			var an := Node3D.new()
			an.name = str(anchor_spec[0])
			an.position = _grounded(uprising_map, anchor_spec[1])
			root.add_child(an)

	# 开放三路河谷边界碰撞墙（宽 76m，深 100m，彻底告别窄直一本道）
	var half_x := 38.0
	var half_z := 50.0
	_add_collider_box(root, "ValleyBoundN", Vector3(0.0, 2.5, -half_z), Vector3(half_x * 2.0 + 4.0, 5.0, 2.0), 1)
	_add_collider_box(root, "ValleyBoundS", Vector3(0.0, 2.5, half_z), Vector3(half_x * 2.0 + 4.0, 5.0, 2.0), 1)
	_add_collider_box(root, "ValleyBoundW", Vector3(-half_x, 2.5, 0.0), Vector3(2.0, 5.0, half_z * 2.0 + 4.0), 1)
	_add_collider_box(root, "ValleyBoundE", Vector3(half_x, 2.5, 0.0), Vector3(2.0, 5.0, half_z * 2.0 + 4.0), 1)

	# 三路交叉战术掩体链 + 西侧可登高观测台
	for sb_raw in [
		[Vector3(-4.2, 0.52, 26.0), Vector3(4.2, 1.05, 1.0), 0.18],
		[Vector3(4.6, 0.52, 18.0), Vector3(4.2, 1.05, 1.0), -0.22],
		[Vector3(-5.0, 0.52, 9.5), Vector3(4.6, 1.05, 1.0), 0.15],
		[Vector3(5.2, 0.52, -4.5), Vector3(4.4, 1.05, 1.0), -0.18],
		[Vector3(-5.4, 0.52, -13.0), Vector3(4.8, 1.05, 1.0), 0.22],
		[Vector3(4.8, 0.52, -23.5), Vector3(4.6, 1.05, 1.0), -0.16],
		[Vector3(-4.8, 0.52, -25.5), Vector3(4.4, 1.05, 1.0), 0.14],
		# 西路战壕掩体
		[Vector3(-18.5, 0.55, 22.0), Vector3(4.6, 1.1, 1.0), 0.12],
		[Vector3(-22.0, 0.55, 7.5), Vector3(4.8, 1.1, 1.0), -0.18],
		[Vector3(-19.5, 0.55, -16.5), Vector3(4.8, 1.1, 1.0), 0.20],
		# 东路冰河侧翼掩体
		[Vector3(18.5, 0.55, 17.5), Vector3(4.6, 1.1, 1.0), -0.15],
		[Vector3(21.5, 0.55, -1.5), Vector3(5.0, 1.1, 1.0), 0.16],
		[Vector3(19.0, 0.55, -18.5), Vector3(4.8, 1.1, 1.0), -0.20],
	]:
		var sb: Array = sb_raw
		_add_static_box(root, "ValleySandbag", _grounded(uprising_map, sb[0]), sb[1], mat_sandbag, 1, float(sb[2]))

	# 西侧高地哨台（带坡道可走上去俯射中路与盟军兵营）
	var wr_gy := _ground_y(uprising_map, -28.5, 11.5)
	_add_static_box(root, "ValleyWestRidge", Vector3(-28.5, wr_gy + 0.90, 11.5), Vector3(7.6, 1.8, 8.4), mat_brick, 1, 0.0)
	var wramp := _add_static_box(root, "ValleyWestRamp", Vector3(-28.5, wr_gy + 0.45, 18.8), Vector3(3.8, 0.35, 7.2), mat_wood, 1, 0.0)
	wramp.rotation_degrees.x = 14.5
	_add_static_box(root, "ValleyWestRidgeCover", Vector3(-25.0, wr_gy + 2.30, 11.5), Vector3(0.9, 1.0, 6.8), mat_sandbag, 1, 0.0)

	# 南口机甲残骸与废弃军用补给卡车
	ChroniclesRa3Props.spawn_vehicle(root, "reaper_wreck", _grounded(uprising_map, Vector3(-11.5, 0.0, 14.5)), 4.6, 42.0, false, "ValleyReaperWreck")
	_add_collider_box(root, "ValleyReaperCol", _grounded(uprising_map, Vector3(-11.5, 1.2, 14.5)), Vector3(3.6, 2.4, 3.6), 1)
	ChroniclesRa3Props.spawn_static_prop(root, "truck", _grounded(uprising_map, Vector3(11.2, 0.0, 21.5)), 2.8, -110.0, Color(0.84, 0.89, 0.96), "ValleySouthTruck")
	_add_collider_box(root, "ValleySouthTruckCol", _grounded(uprising_map, Vector3(11.2, 1.4, 21.5)), Vector3(6.8, 2.7, 2.65), 1, -110.0)

	# 中段翻车阵地 + 东侧仓库残骸 + 前沿红军旧兵站 + 野战篝火与热汤补给箱
	ChroniclesRa3Props.spawn_vehicle(root, "apoc_wreck", _grounded(uprising_map, Vector3(-11.2, 0.0, -5.5)), 5.6, 28.0, false, "ValleyMidApocWreck")
	_add_collider_box(root, "ValleyMidApocCol", _grounded(uprising_map, Vector3(-11.2, 1.2, -5.5)), Vector3(4.8, 2.4, 3.4), 1)
	ChroniclesRa3Props.spawn_static_prop(root, "truck", _grounded(uprising_map, Vector3(11.4, 0.0, -1.8)), 2.9, 145.0, Color(0.85, 0.90, 0.96), "ValleyMidTruck")
	_add_collider_box(root, "ValleyMidTruckCol", _grounded(uprising_map, Vector3(11.4, 1.4, -1.8)), Vector3(7.0, 2.8, 2.7), 1, 145.0)
	ChroniclesRa3Props.spawn_vehicle(root, "sb_barracks", _grounded(uprising_map, Vector3(-14.5, 0.0, -21.5)), 7.8, 18.0, false, "ValleyOldBarracks")
	_add_collider_box(root, "ValleyBarracksCol", _grounded(uprising_map, Vector3(-14.5, 1.8, -21.5)), Vector3(6.2, 3.6, 5.4), 1)
	ChroniclesRa3Props.spawn_vehicle(root, "np_crate", _grounded(uprising_map, Vector3(15.2, 0.0, -8.5)), 1.6, 15.0, false, "ValleySupplyCrate")

	var campfire_pos := _grounded(uprising_map, Vector3(-4.2, 0.0, 2.0))
	var campfire_light := _build_campfire_and_pot(root, campfire_pos, mat_metal, mat_wood)
	var soup_pos := _grounded(uprising_map, Vector3(4.2, 0.0, 2.0))
	_build_soup_supply_crate(root, soup_pos, mat_wood, mat_soviet_red, mat_metal)

	# 三路照明灯柱
	for lp in [
		[Vector3(-7.2, 0.0, 29.0), Color(1.0, 0.80, 0.48)],
		[Vector3(7.2, 0.0, 8.0), Color(0.74, 0.88, 1.0)],
		[Vector3(-22.0, 0.0, -10.0), Color(1.0, 0.82, 0.50)],
		[Vector3(22.0, 0.0, -10.0), Color(0.70, 0.88, 1.0)],
		[Vector3(7.5, 0.0, -29.0), Color(1.0, 0.45, 0.36)],
	]:
		_add_lamp_post(root, _grounded(uprising_map, lp[0]), lp[1], 0.70)

	# 北端盟军封锁路障检查站（左右双起义 3D 战斗碉堡 + 可爆破横跨公路路障门岗，统一接入敌方阵营色）
	ChroniclesRa3Props.spawn_vehicle(root, "sb_bunker", _grounded(uprising_map, Vector3(-12.8, 0.0, -34.0)), 6.4, 24.0, false, "ValleyWestBunker", ChroniclesCatalog.enemy_house_hex(), "enemy")
	_add_collider_box(root, "ValleyWestBunkerCol", _grounded(uprising_map, Vector3(-12.8, 1.6, -34.0)), Vector3(5.0, 3.2, 5.0), 1)
	ChroniclesRa3Props.spawn_vehicle(root, "sb_bunker", _grounded(uprising_map, Vector3(12.8, 0.0, -34.0)), 6.4, -24.0, false, "ValleyEastBunker", ChroniclesCatalog.enemy_house_hex(), "enemy")
	_add_collider_box(root, "ValleyEastBunkerCol", _grounded(uprising_map, Vector3(12.8, 1.6, -34.0)), Vector3(5.0, 3.2, 5.0), 1)

	var roadblock_pos := _grounded(uprising_map, Vector3(0.0, 0.0, -34.5))
	var mat_enemy_gate := _enemy_house_armor_mat()
	var roadblock_node := _build_roadblock_gate(root, roadblock_pos, mat_metal, mat_enemy_gate)
	if roadblock_node != null:
		roadblock_node.set_meta("house_std_mats", [mat_enemy_gate])
		roadblock_node.set_meta("ra3_house_side", "enemy")

	# 峡谷外围起义 3D 巨岩与雪林松树峭壁围挡（外推至 ±33m，三路完全畅通）
	var rock_z := -44.0
	var r_idx := 0
	while rock_z <= 44.0:
		for sx: float in [-1.0, 1.0]:
			var rx := sx * (33.5 + float((r_idx * 7) % 3) * 1.1)
			var rz := rock_z + float((r_idx * 5) % 4) - 1.5
			var rpos := _grounded(uprising_map, Vector3(rx, 0.0, rz))
			if r_idx % 2 == 0:
				ChroniclesRa3Props.spawn_static_prop(root, "rock", rpos, 3.8 + float(r_idx % 3) * 0.9, float(r_idx * 53 % 360), Color(0.76, 0.84, 0.96))
			else:
				ChroniclesRa3Props.spawn_static_prop(root, "tree_pine", rpos, 8.4 + float(r_idx % 3) * 1.4, float(r_idx * 41 % 360), Color(0.72, 0.83, 0.98), "ValleyPine_%d" % r_idx)
			r_idx += 1
		rock_z += 9.5

	# 路障北侧渡口撤离光柱（炸开路障后点亮）
	var extraction_pos := _grounded(uprising_map, Vector3(0.0, 0.0, -43.5))
	var extraction_beacon := _build_extraction_beacon(root, extraction_pos, "ExtractionBeacon_Zone1")
	extraction_beacon.visible = false

	var collectible_nodes := _spawn_zone_collectibles(root, chapter_data, "frozen_convoy_valley", already_collected, uprising_map)
	var snow := _build_snow_particles(root)

	return {
		"zone_id": "frozen_convoy_valley",
		"root": root,
		"uprising_map": uprising_map,
		"uprising_map_id": uprising_map.map_id if uprising_map != null else "",
		"bounds_half_x": half_x - 2.0,
		"bounds_half_z": half_z - 2.0,
		"player_spawn": _grounded(uprising_map, Vector3(0.0, 0.1, 40.0)),
		"player_spawn_yaw": 0.0,
		"has_radio": false,
		"radio_pos": _grounded(uprising_map, Vector3(0.0, 0.0, 40.0)),
		"soup_pos": soup_pos,
		"campfire_pos": campfire_pos,
		"default_power_pos": _grounded(uprising_map, Vector3(-7.8, 0.0, 38.5)),
		"radar_dish": null,
		"campfire_light": campfire_light,
		"snow_particles": snow,
		"collectible_nodes": collectible_nodes,
		"extraction_pos": extraction_pos,
		"extraction_beacon": extraction_beacon,
		"roadblock_pos": roadblock_pos,
		"roadblock_node": roadblock_node,
		"ally_follow": true,
		"ally_posts": [
			_grounded(uprising_map, Vector3(-3.0, 0.0, 42.5)),
			_grounded(uprising_map, Vector3(3.0, 0.0, 42.5)),
			_grounded(uprising_map, Vector3(0.0, 0.0, 44.0)),
		],
		"spawn_lanes": {},
	}

## 第三幕独立 3D 地图：冻河渡口桥头堡（黎明破晓天光 + 冰港船坞/龙门吊/重工车库 + 己方天启/磁暴救援车队 + Boss 决战）
static func build_river_bridgehead(parent: Node3D, chapter_data: Dictionary, already_collected: Array = []) -> Dictionary:
	var root := Node3D.new()
	root.name = "RiverBridgeheadArena"
	parent.add_child(root)

	_setup_environment(root, "dawn")

	var mat_snow := ChroniclesNativeMaterials.snow()
	var mat_road := ChroniclesNativeMaterials.frozen_road()
	var mat_wood := ChroniclesNativeMaterials.wood()
	var mat_sandbag := ChroniclesNativeMaterials.sandbag()
	var mat_metal := ChroniclesNativeMaterials.soviet_steel()
	var mat_soviet_red := _ally_house_armor_mat(root)

	# 1. 《红警3：起义时刻》黑狱盟军主基地原生 3D 战役地图（176m×176m 超大要塞台地 + 239 段军事基地道路 + 302 原版 3D 设施）
	var uprising_map: ChroniclesUprisingMap = null
	var map_id_to_load := "blacksite_base" if ChroniclesUprisingMap.has_map("blacksite_base") else "vladivostok_harbor"
	if ChroniclesUprisingMap.has_map(map_id_to_load):
		var b_clears: Array = [
			# 南侧我方桥头堡出发营地（z = +36 ~ +60）
			{"center": Vector3(0.0, 0.0, 48.0), "radius": 18.0},        # 信号台、营火、热汤箱、玩家与小队出生核心区
			{"center": Vector3(-20.0, 0.0, 56.0), "radius": 11.0},      # 己方船坞/后勤基地
			{"center": Vector3(20.0, 0.0, 54.0), "radius": 9.0},        # 己方龙门吊
			{"center": Vector3(-24.0, 0.0, 44.0), "radius": 9.5},       # 己方重工车厂
			{"center": Vector3(-11.0, 0.0, 51.0), "radius": 6.0},       # 救援天启坦克
			{"center": Vector3(11.0, 0.0, 51.0), "radius": 6.0},        # 救援磁暴坦克
			{"center": Vector3(22.0, 0.0, 42.0), "radius": 6.0},        # 救援补给卡车
			{"center": Vector3(0.0, 0.0, 30.0), "radius": 10.0},        # 中路推进大道
			# 北侧盟军主基地老巢三层建筑净空圈（防静态杂物与 18 座可摧毁 3D 建筑重叠穿模）
			{"center": Vector3(-26.0, 0.0, 20.0), "radius": 7.5},       # 外围西碉堡
			{"center": Vector3(0.0, 0.0, 16.0), "radius": 8.0},         # 外围中碉堡
			{"center": Vector3(26.0, 0.0, 20.0), "radius": 7.5},        # 外围东碉堡
			{"center": Vector3(-44.0, 0.0, 4.0), "radius": 8.5},        # 西翼南电厂
			{"center": Vector3(-44.0, 0.0, -9.0), "radius": 8.5},       # 西翼中电厂
			{"center": Vector3(-34.0, 0.0, -20.0), "radius": 8.5},      # 西翼北电厂
			{"center": Vector3(42.0, 0.0, 4.0), "radius": 10.0},        # 东翼南矿厂
			{"center": Vector3(42.0, 0.0, -13.0), "radius": 10.0},      # 东翼北矿厂
			{"center": Vector3(-13.0, 0.0, -4.0), "radius": 7.5},       # 西门光谱塔
			{"center": Vector3(13.0, 0.0, -4.0), "radius": 7.5},        # 东门光谱塔
			{"center": Vector3(-25.0, 0.0, -5.0), "radius": 9.0},       # 西翼兵营
			{"center": Vector3(26.0, 0.0, -5.0), "radius": 9.0},        # 东翼兵营
			{"center": Vector3(-23.0, 0.0, -23.0), "radius": 10.0},     # 西翼战车场
			{"center": Vector3(24.0, 0.0, -23.0), "radius": 10.0},      # 东翼战车场
			{"center": Vector3(0.0, 0.0, -47.0), "radius": 13.5},       # 核心盟军建造厂广场
			{"center": Vector3(-24.0, 0.0, -44.0), "radius": 11.5},     # 盟军空军指挥部
			{"center": Vector3(20.0, 0.0, -41.0), "radius": 8.0},       # 核心广场光谱塔
			{"center": Vector3(-9.5, 0.0, -34.0), "radius": 7.5},       # 主基地亲卫碉堡
			{"center": Vector3(0.0, 0.0, -36.0), "radius": 10.0},       # Boss 出击前广场
			# AI 建造厂前线扩建预设地基净空圈（防扩建碉堡/光谱塔/兵营与静态杂物重叠）
			{"center": Vector3(-14.0, 0.0, 24.0), "radius": 5.8},       # 前线西路扩建碉堡
			{"center": Vector3(14.0, 0.0, 24.0), "radius": 5.8},        # 前线东路扩建碉堡
			{"center": Vector3(0.0, 0.0, 8.0), "radius": 6.5},          # 中路推进扩建光谱塔
			{"center": Vector3(0.0, 0.0, -16.0), "radius": 7.5},        # 前线增援扩建兵营
		]
		_append_collectible_clears(b_clears, chapter_data, "river_bridgehead")
		uprising_map = ChroniclesUprisingMap.load_map(root, map_id_to_load, {
			"terrain_tint": Color(0.82, 0.82, 0.86, 1.0),
			"road_tint": Color(0.80, 0.80, 0.84, 1.0),
			"prop_tint": Color(0.84, 0.84, 0.88, 1.0),
			"normal_strength": 0.80,
			"exclude_circles": b_clears,
			"max_worklights": 0,
		})
	if uprising_map == null:
		# 兜底回退：程序化军事基地台地与三条进攻大道
		_add_static_box(root, "BridgeheadGround", Vector3(0.0, -0.5, 0.0), Vector3(148.0, 1.0, 148.0), mat_snow, 1)
		_add_mesh_box(root, "HarborDeckRoad", Vector3(0.0, 0.02, 0.0), Vector3(11.0, 0.04, 120.0), mat_road)
		_add_mesh_box(root, "HarborPierCross", Vector3(0.0, 0.022, 46.0), Vector3(84.0, 0.04, 8.0), mat_road)

	# 边界碰撞墙（128m × 128m 超大遭遇战攻城战区：x ∈ [-64, +64], z ∈ [-64, +64]）
	_add_collider_box(root, "BridgeBoundN", Vector3(0.0, 3.0, -64.0), Vector3(132.0, 6.0, 2.0), 1)
	_add_collider_box(root, "BridgeBoundS", Vector3(0.0, 3.0, 64.0), Vector3(132.0, 6.0, 2.0), 1)
	_add_collider_box(root, "BridgeBoundW", Vector3(-64.0, 3.0, 0.0), Vector3(2.0, 6.0, 132.0), 1)
	_add_collider_box(root, "BridgeBoundE", Vector3(64.0, 3.0, 0.0), Vector3(2.0, 6.0, 132.0), 1)

	# === 南侧我方苏联桥头堡司令营地（z = +44 ~ +58） ===
	var radio_pos := _grounded(uprising_map, Vector3(0.0, 0.0, 53.5))
	var radar_dish := _build_radio_post(root, radio_pos, mat_wood, mat_metal, mat_soviet_red)

	var campfire_pos := _grounded(uprising_map, Vector3(-4.8, 0.0, 50.0))
	var campfire_light := _build_campfire_and_pot(root, campfire_pos, mat_metal, mat_wood)
	var soup_pos := _grounded(uprising_map, Vector3(4.8, 0.0, 50.0))
	_build_soup_supply_crate(root, soup_pos, mat_wood, mat_soviet_red, mat_metal)

	# 己方起义 3D 接应基地设施 + 装甲车队（天启坦克 + 磁暴坦克，炮口朝北直指盟军老巢！）
	ChroniclesRa3Props.spawn_vehicle(root, "sb_navalyard", _grounded(uprising_map, Vector3(-20.0, 0.0, 56.5)), 11.5, 0.0, false, "BridgeheadNavalYard")
	ChroniclesRa3Props.spawn_vehicle(root, "sb_crane", _grounded(uprising_map, Vector3(20.0, 0.0, 54.0)), 8.2, 24.0, false, "BridgeheadCrane")
	_add_collider_box(root, "BridgeheadCraneCol", _grounded(uprising_map, Vector3(20.0, 2.0, 54.0)), Vector3(5.6, 4.0, 5.6), 1)
	ChroniclesRa3Props.spawn_vehicle(root, "sb_warfactory", _grounded(uprising_map, Vector3(-24.0, 0.0, 44.5)), 10.5, -28.0, false, "BridgeheadWarFactory")
	_add_collider_box(root, "BridgeheadWfCol", _grounded(uprising_map, Vector3(-24.0, 2.2, 44.5)), Vector3(8.0, 4.4, 7.2), 1)

	ChroniclesRa3Props.spawn_vehicle(root, "apoc", _grounded(uprising_map, Vector3(-11.0, 0.0, 51.0)), 5.8, -14.0, false, "RescueApocTank")
	_add_collider_box(root, "RescueApocCol", _grounded(uprising_map, Vector3(-11.0, 1.3, 51.0)), Vector3(4.8, 2.6, 3.6), 1)
	ChroniclesRa3Props.spawn_vehicle(root, "tesla", _grounded(uprising_map, Vector3(11.0, 0.0, 51.0)), 5.2, 14.0, false, "RescueTeslaTank")
	_add_collider_box(root, "RescueTeslaCol", _grounded(uprising_map, Vector3(11.0, 1.2, 51.0)), Vector3(4.4, 2.4, 3.2), 1)
	ChroniclesRa3Props.spawn_static_prop(root, "truck", _grounded(uprising_map, Vector3(22.0, 0.0, 42.0)), 2.9, 55.0, Color(0.92, 0.90, 0.88), "RescueSupplyTruck")
	_add_collider_box(root, "RescueTruckCol", _grounded(uprising_map, Vector3(22.0, 1.4, 42.0)), Vector3(7.0, 2.8, 2.7), 1, 55.0)
	ChroniclesRa3Props.spawn_vehicle(root, "np_crate", _grounded(uprising_map, Vector3(-6.2, 0.0, 46.5)), 1.6, 12.0, false, "BridgeheadCrate")

	# 己方北向桥头堡防线 + 中段推进掩体（供步兵和玩家推进老巢时逐段卡位）
	for sb_raw in [
		[Vector3(0.0, 0.52, 38.0), Vector3(7.0, 1.05, 1.0), 0.0],
		[Vector3(-10.5, 0.52, 39.5), Vector3(5.2, 1.05, 1.0), 0.32],
		[Vector3(10.5, 0.52, 39.5), Vector3(5.2, 1.05, 1.0), -0.32],
		[Vector3(-16.0, 0.52, 28.0), Vector3(5.0, 1.05, 1.0), 0.20],
		[Vector3(16.0, 0.52, 28.0), Vector3(5.0, 1.05, 1.0), -0.20],
		[Vector3(0.0, 0.52, 6.0), Vector3(6.0, 1.05, 1.0), 0.0],
		[Vector3(-34.0, 0.52, 12.0), Vector3(4.8, 1.05, 1.0), 0.45],
		[Vector3(34.0, 0.52, 12.0), Vector3(4.8, 1.05, 1.0), -0.45],
		[Vector3(0.0, 0.52, -26.0), Vector3(6.4, 1.05, 1.0), 0.0],
	]:
		var sb: Array = sb_raw
		_add_static_box(root, "BridgeSandbag", _grounded(uprising_map, sb[0]), sb[1], mat_sandbag, 1, float(sb[2]))

	# 战区战术照明灯柱（南侧暖橘苏联营地灯 + 北侧冷蓝盟军基地灯，形成强烈敌我阵营空间对比）
	for lp in [
		[Vector3(-12.0, 0.0, 46.0), Color(1.0, 0.78, 0.45)],
		[Vector3(12.0, 0.0, 46.0), Color(1.0, 0.78, 0.45)],
		[Vector3(-18.0, 0.0, 14.0), Color(0.60, 0.82, 1.0)],
		[Vector3(18.0, 0.0, 14.0), Color(0.60, 0.82, 1.0)],
		[Vector3(-36.0, 0.0, -4.0), Color(1.0, 0.88, 0.40)],
		[Vector3(36.0, 0.0, -4.0), Color(1.0, 0.72, 0.34)],
		[Vector3(-12.0, 0.0, -42.0), Color(0.45, 0.78, 1.0)],
		[Vector3(12.0, 0.0, -42.0), Color(0.45, 0.78, 1.0)],
	]:
		_add_lamp_post(root, _grounded(uprising_map, lp[0]), lp[1], 0.76)

	var collectible_nodes := _spawn_zone_collectibles(root, chapter_data, "river_bridgehead", already_collected, uprising_map)
	var extraction_pos := _grounded(uprising_map, Vector3(0.0, 0.0, -35.0))
	var extraction_beacon := _build_extraction_beacon(root, extraction_pos, "BridgeExtractionBeacon")
	var snow := _build_snow_particles(root)

	return {
		"zone_id": "river_bridgehead",
		"root": root,
		"uprising_map": uprising_map,
		"uprising_map_id": uprising_map.map_id if uprising_map != null else "",
		"bounds_half_x": 62.0,
		"bounds_half_z": 62.0,
		"player_spawn": _grounded(uprising_map, Vector3(0.0, 0.1, 45.5)),
		"player_spawn_yaw": 0.0,
		"has_radio": true,
		"radio_pos": radio_pos,
		"soup_pos": soup_pos,
		"campfire_pos": campfire_pos,
		"default_power_pos": _grounded(uprising_map, Vector3(8.5, 0.0, 46.5)),
		"radar_dish": radar_dish,
		"campfire_light": campfire_light,
		"snow_particles": snow,
		"collectible_nodes": collectible_nodes,
		"extraction_pos": extraction_pos,
		"extraction_beacon": extraction_beacon,
		"roadblock_pos": Vector3.INF,
		"roadblock_node": null,
		"ally_follow": true,
		"ally_posts": [
			_grounded(uprising_map, Vector3(-4.5, 0.0, 43.0)),
			_grounded(uprising_map, Vector3(4.5, 0.0, 43.0)),
			_grounded(uprising_map, Vector3(0.0, 0.0, 41.5)),
		],
		"spawn_lanes": {
			"north": [Vector3(-12.0, 0.0, -18.0), Vector3(0.0, 0.0, -20.0), Vector3(12.0, 0.0, -18.0)],
			"west": [Vector3(-30.0, 0.0, -8.0), Vector3(-28.0, 0.0, 6.0)],
			"east": [Vector3(30.0, 0.0, -8.0), Vector3(28.0, 0.0, 6.0)],
			"sky_north": [Vector3(-22.0, 5.6, -38.0), Vector3(0.0, 5.8, -40.0), Vector3(16.0, 5.5, -36.0)],
			"boss_north": [Vector3(0.0, 0.0, -39.0)],
		},
	}

## 第四幕独立 Boss 战场地：基于正版《红警3：起义时刻》海参崴冰港（vladivostok_harbor）调校的终极 Boss 决战广场
static func build_vladivostok_boss(parent: Node3D, chapter_data: Dictionary, already_collected: Array = []) -> Dictionary:
	var root := Node3D.new()
	root.name = "VladivostokBossArena"
	parent.add_child(root)

	_setup_environment(root, "dawn")

	var mat_snow := ChroniclesNativeMaterials.snow()
	var mat_road := ChroniclesNativeMaterials.frozen_road()
	var mat_wood := ChroniclesNativeMaterials.wood()
	var mat_sandbag := ChroniclesNativeMaterials.sandbag()
	var mat_metal := ChroniclesNativeMaterials.soviet_steel()
	var mat_soviet_red := _ally_house_armor_mat(root)

	var uprising_map: ChroniclesUprisingMap = null
	var map_id_to_load := "vladivostok_harbor" if ChroniclesUprisingMap.has_map("vladivostok_harbor") else "blacksite_base"
	if ChroniclesUprisingMap.has_map(map_id_to_load):
		var boss_clears: Array = [
			# 中央 Boss 冰港主决战广场（确保 8.2m 巨型光棱泰坦畅通机动与视野开阔）
			{"center": Vector3(0.0, 0.0, -16.0), "radius": 24.0},
			# 东西两翼光棱充能塔平台
			{"center": Vector3(-24.0, 0.0, -14.0), "radius": 9.5},
			{"center": Vector3(24.0, 0.0, -14.0), "radius": 9.5},
			# 南侧苏联突击登陆营地与反甲阵地
			{"center": Vector3(0.0, 0.0, 28.0), "radius": 18.0},
			{"center": Vector3(-16.0, 0.0, 22.0), "radius": 10.0},
			{"center": Vector3(16.0, 0.0, 22.0), "radius": 10.0},
			# 中段三路穿插掩体环通道
			{"center": Vector3(0.0, 0.0, 6.0), "radius": 14.0},
			{"center": Vector3(-20.0, 0.0, 4.0), "radius": 10.0},
			{"center": Vector3(20.0, 0.0, 4.0), "radius": 10.0},
		]
		_append_collectible_clears(boss_clears, chapter_data, "vladivostok_boss")
		uprising_map = ChroniclesUprisingMap.load_map(root, map_id_to_load, {
			"terrain_tint": Color(0.84, 0.87, 0.92, 1.0),
			"road_tint": Color(0.82, 0.85, 0.90, 1.0),
			"prop_tint": Color(0.88, 0.90, 0.94, 1.0),
			"normal_strength": 0.84,
			"exclude_circles": boss_clears,
			"max_worklights": 0,
		})
	if uprising_map == null:
		_add_static_box(root, "BossHarborGround", Vector3(0.0, -0.5, 0.0), Vector3(112.0, 1.0, 100.0), mat_snow, 1)
		_add_mesh_box(root, "BossHarborDeck", Vector3(0.0, 0.02, 0.0), Vector3(28.0, 0.04, 84.0), mat_road)

	# Boss 决战场安全边界（92m × 88m 港口决战台地，外围保留冻海港湾景深，不掉水）
	_add_collider_box(root, "BossBoundN", Vector3(0.0, 3.5, -44.0), Vector3(96.0, 7.0, 2.0), 1)
	_add_collider_box(root, "BossBoundS", Vector3(0.0, 3.5, 44.0), Vector3(96.0, 7.0, 2.0), 1)
	_add_collider_box(root, "BossBoundW", Vector3(-46.0, 3.5, 0.0), Vector3(2.0, 7.0, 92.0), 1)
	_add_collider_box(root, "BossBoundE", Vector3(46.0, 3.5, 0.0), Vector3(2.0, 7.0, 92.0), 1)

	# 南侧苏联前线补给点（篝火 + 滚烫热汤箱 + 接应装甲残骸）
	var campfire_pos := _grounded(uprising_map, Vector3(-5.2, 0.0, 32.5))
	var campfire_light := _build_campfire_and_pot(root, campfire_pos, mat_metal, mat_wood)
	var soup_pos := _grounded(uprising_map, Vector3(5.2, 0.0, 32.5))
	_build_soup_supply_crate(root, soup_pos, mat_wood, mat_soviet_red, mat_metal)

	ChroniclesRa3Props.spawn_vehicle(root, "apoc", _grounded(uprising_map, Vector3(-13.5, 0.0, 33.0)), 5.8, -18.0, false, "BossCampApocTank")
	_add_collider_box(root, "BossCampApocCol", _grounded(uprising_map, Vector3(-13.5, 1.3, 33.0)), Vector3(4.8, 2.6, 3.6), 1)
	ChroniclesRa3Props.spawn_vehicle(root, "tesla", _grounded(uprising_map, Vector3(13.5, 0.0, 33.0)), 5.2, 18.0, false, "BossCampTeslaTank")
	_add_collider_box(root, "BossCampTeslaCol", _grounded(uprising_map, Vector3(13.5, 1.2, 33.0)), Vector3(4.4, 2.4, 3.2), 1)
	ChroniclesRa3Props.spawn_vehicle(root, "sb_crane", _grounded(uprising_map, Vector3(-28.0, 0.0, 28.0)), 8.2, 30.0, false, "BossHarborCrane")
	_add_collider_box(root, "BossHarborCraneCol", _grounded(uprising_map, Vector3(-28.0, 2.0, 28.0)), Vector3(5.6, 4.0, 5.6), 1)

	# Boss 竞技场环形战术掩体（含 4 座重钢高掩体供玩家躲避蓄力光棱主炮 + 5 座沙袋射击位）
	for pillar_raw in [
		[Vector3(-12.5, 1.55, 8.0), Vector3(3.6, 3.1, 2.2), 0.25],
		[Vector3(12.5, 1.55, 8.0), Vector3(3.6, 3.1, 2.2), -0.25],
		[Vector3(-17.5, 1.55, -4.5), Vector3(3.2, 3.1, 2.6), 0.55],
		[Vector3(17.5, 1.55, -4.5), Vector3(3.2, 3.1, 2.6), -0.55],
	]:
		var pl: Array = pillar_raw
		_add_static_box(root, "BossCoverBunker", _grounded(uprising_map, pl[0]), pl[1], mat_metal, 1, float(pl[2]))

	for sb_raw in [
		[Vector3(0.0, 0.55, 17.5), Vector3(6.8, 1.10, 1.1), 0.0],
		[Vector3(-9.5, 0.55, 19.0), Vector3(5.2, 1.10, 1.1), 0.30],
		[Vector3(9.5, 0.55, 19.0), Vector3(5.2, 1.10, 1.1), -0.30],
		[Vector3(-7.0, 0.55, -1.5), Vector3(4.8, 1.10, 1.1), 0.35],
		[Vector3(7.0, 0.55, -1.5), Vector3(4.8, 1.10, 1.1), -0.35],
	]:
		var sb: Array = sb_raw
		_add_static_box(root, "BossArenaSandbag", _grounded(uprising_map, sb[0]), sb[1], mat_sandbag, 1, float(sb[2]))

	# 港口决战照明灯柱（南侧红军暖光 + 北侧 Boss 战场冰蓝/赤红警戒光）
	for lp in [
		[Vector3(-10.0, 0.0, 26.0), Color(1.0, 0.78, 0.45)],
		[Vector3(10.0, 0.0, 26.0), Color(1.0, 0.78, 0.45)],
		[Vector3(-22.0, 0.0, -4.0), Color(0.55, 0.85, 1.0)],
		[Vector3(22.0, 0.0, -4.0), Color(0.55, 0.85, 1.0)],
		[Vector3(-14.0, 0.0, -28.0), Color(1.0, 0.44, 0.32)],
		[Vector3(14.0, 0.0, -28.0), Color(1.0, 0.44, 0.32)],
	]:
		_add_lamp_post(root, _grounded(uprising_map, lp[0]), lp[1], 0.82)

	var collectible_nodes := _spawn_zone_collectibles(root, chapter_data, "vladivostok_boss", already_collected, uprising_map)
	var snow := _build_snow_particles(root)

	return {
		"zone_id": "vladivostok_boss",
		"root": root,
		"uprising_map": uprising_map,
		"uprising_map_id": uprising_map.map_id if uprising_map != null else "",
		"bounds_half_x": 45.0,
		"bounds_half_z": 43.0,
		"player_spawn": _grounded(uprising_map, Vector3(0.0, 0.1, 27.5)),
		"player_spawn_yaw": 0.0,
		"has_radio": false,
		"radio_pos": _grounded(uprising_map, Vector3(0.0, 0.0, 34.0)),
		"soup_pos": soup_pos,
		"campfire_pos": campfire_pos,
		"default_power_pos": _grounded(uprising_map, Vector3(9.5, 0.0, 29.0)),
		"radar_dish": null,
		"campfire_light": campfire_light,
		"snow_particles": snow,
		"collectible_nodes": collectible_nodes,
		"extraction_pos": Vector3.INF,
		"extraction_beacon": null,
		"roadblock_pos": Vector3.INF,
		"roadblock_node": null,
		"ally_follow": true,
		"ally_posts": [
			_grounded(uprising_map, Vector3(-4.5, 0.0, 24.5)),
			_grounded(uprising_map, Vector3(4.5, 0.0, 24.5)),
			_grounded(uprising_map, Vector3(0.0, 0.0, 23.0)),
		],
		"spawn_lanes": {
			"boss_north": [Vector3(0.0, 0.0, -20.0)],
			"west": [Vector3(-22.0, 0.0, -10.0), Vector3(-18.0, 0.0, -18.0)],
			"east": [Vector3(22.0, 0.0, -10.0), Vector3(18.0, 0.0, -18.0)],
			"sky_north": [Vector3(-12.0, 5.8, -24.0), Vector3(0.0, 5.8, -26.0), Vector3(12.0, 5.8, -24.0)],
		},
	}

static func _ally_house_armor_mat(owner_node: Node = null) -> StandardMaterial3D:
	var base := ChroniclesNativeMaterials.soviet_red_armor()
	var m := base.duplicate() as StandardMaterial3D
	if m != null:
		m.albedo_color = ChroniclesCatalog.ally_house_color()
		if owner_node != null:
			var arr: Array = owner_node.get_meta("house_std_mats", [])
			arr.append(m)
			owner_node.set_meta("house_std_mats", arr)
			owner_node.set_meta("ra3_house_side", "ally")
			owner_node.set_meta("ra3_house_color", m.albedo_color)
		return m
	return base

static func _enemy_house_armor_mat(owner_node: Node = null) -> StandardMaterial3D:
	var base := ChroniclesNativeMaterials.soviet_red_armor()
	var m := base.duplicate() as StandardMaterial3D
	if m != null:
		m.albedo_color = ChroniclesCatalog.enemy_house_color()
		if owner_node != null:
			var arr: Array = owner_node.get_meta("house_std_mats", [])
			arr.append(m)
			owner_node.set_meta("house_std_mats", arr)
			owner_node.set_meta("ra3_house_side", "enemy")
			owner_node.set_meta("ra3_house_color", m.albedo_color)
		return m
	return base

static func _ground_y(umap: ChroniclesUprisingMap, x: float, z: float) -> float:
	if umap != null:
		return umap.get_height_at(x, z)
	return 0.0

static func _grounded(umap: ChroniclesUprisingMap, pos: Vector3) -> Vector3:
	return Vector3(pos.x, pos.y + _ground_y(umap, pos.x, pos.z), pos.z)

static func _append_collectible_clears(clears: Array, chapter_data: Dictionary, zone_id: String, radius: float = 4.2) -> void:
	for item_raw in chapter_data.get("collectibles", []):
		if not (item_raw is Dictionary):
			continue
		var item: Dictionary = item_raw
		if str(item.get("zone_id", "radio_outpost")) != zone_id:
			continue
		var p: Vector3 = item.get("pos", Vector3.ZERO)
		clears.append({"center": Vector3(p.x, 0.0, p.z), "radius": radius})

static func _spawn_zone_collectibles(root: Node3D, chapter_data: Dictionary, zone_id: String, already_collected: Array, umap: ChroniclesUprisingMap = null) -> Array:
	var out: Array = []
	for item_raw in chapter_data.get("collectibles", []):
		var item: Dictionary = (item_raw as Dictionary).duplicate()
		var item_zone := str(item.get("zone_id", "radio_outpost"))
		var cid := str(item.get("id", ""))
		if item_zone != zone_id or already_collected.has(cid):
			continue
		if umap != null:
			var p: Vector3 = item.get("pos", Vector3.ZERO)
			item["pos"] = _grounded(umap, p)
		out.append(_build_collectible_marker(root, item))
	return out

static func _build_extraction_beacon(parent: Node3D, pos: Vector3, node_name: String) -> Node3D:
	var node := Node3D.new()
	node.name = node_name
	node.position = pos
	parent.add_child(node)

	var ring := MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = 2.45
	tm.outer_radius = 2.85
	ring.mesh = tm
	ring.position = Vector3(0.0, 0.08, 0.0)
	var rmat := StandardMaterial3D.new()
	rmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	rmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	rmat.albedo_color = Color(0.32, 0.96, 0.72, 0.90)
	rmat.emission_enabled = true
	rmat.emission = Color(0.32, 0.96, 0.72)
	rmat.emission_energy_multiplier = 1.35
	ring.material_override = rmat
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.add_child(ring)

	var beam := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.42
	cm.bottom_radius = 1.45
	cm.height = 14.0
	beam.mesh = cm
	beam.position = Vector3(0.0, 7.0, 0.0)
	beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var bmat := StandardMaterial3D.new()
	bmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	bmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	bmat.albedo_color = Color(1.0, 0.86, 0.34, 0.24)
	bmat.cull_mode = BaseMaterial3D.CULL_DISABLED
	beam.material_override = bmat
	node.add_child(beam)
	return node

static func _build_roadblock_gate(parent: Node3D, pos: Vector3, mat_metal: Material, mat_red: Material) -> Node3D:
	var gate := Node3D.new()
	gate.name = "RoadblockGate"
	gate.position = pos
	parent.add_child(gate)

	# 阻塞整条公路的碰撞体（爆破后隐藏并禁用）
	var col_body := _add_collider_box(gate, "RoadblockCollider", Vector3(0.0, 1.5, 0.0), Vector3(13.5, 3.0, 2.2), 1)
	col_body.set_meta("is_roadblock_col", true)

	# 立体钢筋拒马与红白警示横杆
	_add_mesh_box(gate, "MainBeam", Vector3(0.0, 1.35, 0.0), Vector3(12.8, 0.42, 0.42), mat_red)
	_add_mesh_box(gate, "LowerBeam", Vector3(0.0, 0.65, 0.0), Vector3(12.2, 0.36, 0.55), mat_metal)
	for ox: float in [-4.5, -1.5, 1.5, 4.5]:
		var post := _add_mesh_box(gate, "Hedgehog_%d" % int(ox * 10), Vector3(ox, 0.95, 0.0), Vector3(0.38, 1.95, 1.45), mat_metal)
		post.rotation_degrees = Vector3(18.0, 28.0, 0.0)

	# 红色爆破点光圈
	var c4_ring := MeshInstance3D.new()
	c4_ring.name = "RoadblockBlastRing"
	var tm := TorusMesh.new()
	tm.inner_radius = 1.65
	tm.outer_radius = 1.95
	c4_ring.mesh = tm
	c4_ring.position = Vector3(0.0, 0.12, 2.0)
	var rmat := StandardMaterial3D.new()
	rmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	rmat.albedo_color = Color(1.0, 0.32, 0.24)
	rmat.emission_enabled = true
	rmat.emission = Color(1.0, 0.30, 0.22)
	rmat.emission_energy_multiplier = 1.35
	c4_ring.material_override = rmat
	c4_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	gate.add_child(c4_ring)
	return gate

static func _setup_environment(root: Node3D, mood: String = "night") -> void:
	var we := WorldEnvironment.new()
	we.name = "NightSnowEnv"
	var env := Environment.new()
	var sky := Sky.new()
	var sky_mat := ProceduralSkyMaterial.new()
	sky_mat.sky_energy_multiplier = 0.82
	sky_mat.ground_energy_multiplier = 0.78
	if mood == "dawn":
		# 第三幕冻河渡口：破晓微光（冷蓝高空 + 柔和晨曦地平线）
		sky_mat.sky_top_color = Color(0.10, 0.16, 0.28)
		sky_mat.sky_horizon_color = Color(0.50, 0.38, 0.32)
		sky_mat.ground_bottom_color = Color(0.09, 0.11, 0.15)
		sky_mat.ground_horizon_color = Color(0.30, 0.26, 0.24)
		env.ambient_light_color = Color(0.44, 0.43, 0.50)
		env.ambient_light_energy = 0.46
		env.fog_light_color = Color(0.34, 0.30, 0.32)
		env.fog_density = 0.0085
	elif mood == "blizzard":
		# 第二幕冰封补给谷：幽蓝风雪峡谷
		sky_mat.sky_top_color = Color(0.03, 0.06, 0.13)
		sky_mat.sky_horizon_color = Color(0.11, 0.20, 0.32)
		sky_mat.ground_bottom_color = Color(0.05, 0.07, 0.11)
		sky_mat.ground_horizon_color = Color(0.12, 0.18, 0.27)
		env.ambient_light_color = Color(0.38, 0.46, 0.58)
		env.ambient_light_energy = 0.44
		env.fog_light_color = Color(0.14, 0.21, 0.32)
		env.fog_density = 0.015
	else:
		sky_mat.sky_top_color = Color(0.04, 0.07, 0.13)
		sky_mat.sky_horizon_color = Color(0.12, 0.19, 0.29)
		sky_mat.ground_bottom_color = Color(0.05, 0.07, 0.10)
		sky_mat.ground_horizon_color = Color(0.13, 0.17, 0.24)
		env.ambient_light_color = Color(0.38, 0.44, 0.56)
		env.ambient_light_energy = 0.42
		env.fog_light_color = Color(0.12, 0.17, 0.26)
		env.fog_density = 0.013
	sky.sky_material = sky_mat
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_sky_contribution = 0.0
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_exposure = 0.90
	env.tonemap_white = 2.6
	env.fog_enabled = true
	we.environment = env
	root.add_child(we)

	var moon := DirectionalLight3D.new()
	moon.name = "MoonLight"
	if mood == "dawn":
		moon.light_color = Color(0.98, 0.84, 0.70)
		moon.light_energy = 0.72
		moon.rotation_degrees = Vector3(-26.0, -35.0, 0.0)
	elif mood == "blizzard":
		moon.light_color = Color(0.80, 0.88, 0.98)
		moon.light_energy = 0.58
		moon.rotation_degrees = Vector3(-42.0, 28.0, 0.0)
	else:
		moon.light_color = Color(0.80, 0.87, 0.98)
		moon.light_energy = 0.62
		moon.rotation_degrees = Vector3(-42.0, 28.0, 0.0)
	moon.shadow_enabled = true
	moon.shadow_bias = 0.08
	moon.shadow_normal_bias = 1.6
	# 2 级级联阴影 + 72m 有效范围：阴影 Pass 渲染量直接减半，且近景 18m 内分辨率更锐利
	moon.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	moon.directional_shadow_max_distance = 72.0
	moon.directional_shadow_split_1 = 0.24
	moon.directional_shadow_fade_start = 0.82
	root.add_child(moon)

	# 补齐原版 RA3 对向柔和补光（不投阴影），仅轻微托起背光面暗部且避免高光过曝
	var fill := DirectionalLight3D.new()
	fill.name = "SceneFillLight"
	fill.light_color = Color(0.88, 0.86, 0.84) if mood == "dawn" else Color(0.78, 0.84, 0.94)
	fill.light_energy = 0.22 if mood == "dawn" else 0.20
	fill.rotation_degrees = Vector3(-28.0, 145.0 if mood == "dawn" else -152.0, 0.0)
	fill.shadow_enabled = false
	root.add_child(fill)

static func _make_snow_material() -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.72, 0.79, 0.87)
	m.roughness = 0.92
	var noise := FastNoiseLite.new()
	noise.frequency = 0.065
	var ntex := NoiseTexture2D.new()
	ntex.width = 256
	ntex.height = 256
	ntex.seamless = true
	ntex.noise = noise
	m.albedo_texture = ntex
	m.uv1_scale = Vector3(26.0, 26.0, 26.0)
	return m

static func _make_matte_material(col: Color, rough: float = 0.88, metallic: float = 0.05) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.roughness = rough
	m.metallic = metallic
	return m

static func _add_static_box(parent: Node3D, node_name: String, pos: Vector3, size: Vector3, mat: Material, layer: int = 1, yaw: float = 0.0) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.name = node_name
	body.position = pos
	body.rotation.y = yaw
	body.collision_layer = layer
	body.collision_mask = 0
	var cs := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	cs.shape = shape
	body.add_child(cs)
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.material_override = mat
	body.add_child(mi)
	parent.add_child(body)
	return body

static func _add_collider_box(parent: Node3D, node_name: String, pos: Vector3, size: Vector3, layer: int = 1, yaw_deg: float = 0.0) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.name = node_name
	body.position = pos
	body.rotation_degrees.y = yaw_deg
	body.collision_layer = layer
	body.collision_mask = 0
	var cs := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	cs.shape = shape
	body.add_child(cs)
	parent.add_child(body)
	return body

static func _add_mesh_box(parent: Node3D, node_name: String, pos: Vector3, size: Vector3, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = node_name
	mi.position = pos
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.material_override = mat
	parent.add_child(mi)
	return mi

static func _build_radio_post(parent: Node3D, pos: Vector3, _mat_wood: Material, mat_metal: Material, mat_red: Material) -> Node3D:
	var post := Node3D.new()
	post.name = "FieldRadioPost"
	post.position = pos
	parent.add_child(post)

	# 完整替换旧方块电台为原版《红警3：起义时刻》3D 苏联野战前哨站（保留防穿墙碰撞体与旋转雷达）
	_add_collider_box(post, "RadioBase", Vector3(0, 1.05, 0), Vector3(2.8, 2.1, 2.4), 1)
	ChroniclesRa3Props.spawn_vehicle(post, "sb_outpost", Vector3(0, 0.0, 0), 4.6, 0.0, false, "RadioOutpost3D")

	# 发光电台指示灯
	var lamp := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.14
	lamp.mesh = sm
	lamp.position = Vector3(0.5, 1.65, 1.15)
	var lm := StandardMaterial3D.new()
	lm.albedo_color = Color(0.25, 0.95, 0.45)
	lm.emission_enabled = true
	lm.emission = Color(0.2, 0.95, 0.4)
	lm.emission_energy_multiplier = 1.3
	lamp.material_override = lm
	post.add_child(lamp)

	# 顶部旋转雷达锚点
	var mast := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.06
	cm.bottom_radius = 0.09
	cm.height = 1.6
	mast.mesh = cm
	mast.position = Vector3(0, 3.6, -0.15)
	mast.material_override = mat_metal
	post.add_child(mast)

	var dish := Node3D.new()
	dish.name = "RadarDish"
	dish.position = Vector3(0, 4.75, -0.25)
	post.add_child(dish)
	var dish_mat := mat_red if mat_red != null else _ally_house_armor_mat(post)
	_add_mesh_box(dish, "DishBar", Vector3(0, 0, 0), Vector3(2.1, 0.22, 0.18), dish_mat)
	_add_mesh_box(dish, "DishWingL", Vector3(-0.95, 0, 0.25), Vector3(0.22, 0.5, 0.65), mat_metal)
	_add_mesh_box(dish, "DishWingR", Vector3(0.95, 0, 0.25), Vector3(0.22, 0.5, 0.65), mat_metal)
	return dish

static func _build_campfire_and_pot(parent: Node3D, pos: Vector3, mat_metal: Material, mat_wood: Material) -> OmniLight3D:
	var camp := Node3D.new()
	camp.name = "HearthCampfire"
	camp.position = pos
	parent.add_child(camp)

	# 柴堆 + 铁锅
	_add_mesh_box(camp, "Log1", Vector3(0, 0.15, 0), Vector3(1.1, 0.22, 0.24), mat_wood)
	var log2 := _add_mesh_box(camp, "Log2", Vector3(0, 0.15, 0), Vector3(0.24, 0.22, 1.1), mat_wood)
	log2.rotation.y = 0.4

	var fire := MeshInstance3D.new()
	var cone := CylinderMesh.new()
	cone.top_radius = 0.04
	cone.bottom_radius = 0.36
	cone.height = 0.65
	fire.mesh = cone
	fire.position = Vector3(0, 0.42, 0)
	var fm := StandardMaterial3D.new()
	fm.albedo_color = Color(1.0, 0.55, 0.14)
	fm.emission_enabled = true
	fm.emission = Color(1.0, 0.48, 0.08)
	fm.emission_energy_multiplier = 1.6
	fire.material_override = fm
	camp.add_child(fire)

	var pot := MeshInstance3D.new()
	var pm := CylinderMesh.new()
	pm.top_radius = 0.42
	pm.bottom_radius = 0.32
	pm.height = 0.45
	pot.mesh = pm
	pot.position = Vector3(0, 0.92, 0)
	pot.material_override = mat_metal
	camp.add_child(pot)

	var light := OmniLight3D.new()
	light.position = Vector3(0, 1.35, 0)
	light.light_color = Color(1.0, 0.62, 0.26)
	light.light_energy = 1.32
	light.omni_range = 11.5
	light.omni_attenuation = 1.65
	camp.add_child(light)
	return light

static func _build_soup_supply_crate(parent: Node3D, pos: Vector3, mat_wood: Material, mat_red: Material, mat_metal: Material) -> void:
	var node := Node3D.new()
	node.name = "HotSoupCrate"
	node.position = pos
	parent.add_child(node)
	_add_static_box(node, "CrateBody", Vector3(0, 0.48, 0), Vector3(1.5, 0.96, 1.1), mat_wood, 1)
	_add_mesh_box(node, "CrossH", Vector3(0, 0.99, 0), Vector3(0.65, 0.06, 0.22), mat_red)
	_add_mesh_box(node, "CrossV", Vector3(0, 0.99, 0), Vector3(0.22, 0.06, 0.65), mat_red)
	_add_mesh_box(node, "Kettle", Vector3(-0.42, 1.15, 0.12), Vector3(0.35, 0.35, 0.35), mat_metal)

static func _build_watchtower(parent: Node3D, pos: Vector3, mat_wood: Material, mat_red: Material, mat_metal: Material) -> void:
	var tower := Node3D.new()
	tower.name = "SovietWatchtower"
	tower.position = pos
	parent.add_child(tower)
	for ox in [-1.5, 1.5]:
		for oz in [-1.5, 1.5]:
			_add_static_box(tower, "Pillar_%s_%s" % [str(ox), str(oz)], Vector3(ox, 2.8, oz), Vector3(0.38, 5.6, 0.38), mat_wood, 1)
	_add_static_box(tower, "Deck", Vector3(0, 5.4, 0), Vector3(4.0, 0.35, 4.0), mat_wood, 1)
	_add_mesh_box(tower, "Banner", Vector3(0, 5.9, 2.02), Vector3(3.2, 0.7, 0.1), mat_red)
	_add_mesh_box(tower, "Roof", Vector3(0, 7.6, 0), Vector3(4.4, 0.25, 4.4), mat_metal)
	var spot := OmniLight3D.new()
	spot.position = Vector3(-1.2, 6.4, 1.6)
	spot.light_color = Color(1.0, 0.9, 0.65)
	spot.light_energy = 0.92
	spot.omni_range = 14.0
	spot.omni_attenuation = 1.65
	tower.add_child(spot)

static func _add_lamp_post(parent: Node3D, pos: Vector3, col: Color, _energy: float) -> void:
	var p := Node3D.new()
	p.position = pos
	parent.add_child(p)
	var m_pole := _make_matte_material(Color(0.2, 0.22, 0.26), 0.7)
	var pole := _add_mesh_box(p, "Pole", Vector3(0, 2.3, 0), Vector3(0.18, 4.6, 0.18), m_pole)
	pole.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var bulb := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.22
	bulb.mesh = sm
	bulb.position = Vector3(0, 4.6, 0)
	bulb.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var bm := StandardMaterial3D.new()
	bm.albedo_color = col
	bm.emission_enabled = true
	bm.emission = col
	bm.emission_energy_multiplier = 1.95
	bulb.material_override = bm
	p.add_child(bulb)

static func _build_pine_tree(parent: Node3D, pos: Vector3, sc: float, mat_wood: Material, mat_pine: Material, mat_snow: Material) -> void:
	var t := Node3D.new()
	t.position = pos
	t.scale = Vector3.ONE * sc
	parent.add_child(t)
	var trunk := MeshInstance3D.new()
	var tm := CylinderMesh.new()
	tm.top_radius = 0.22
	tm.bottom_radius = 0.34
	tm.height = 2.2
	trunk.mesh = tm
	trunk.position = Vector3(0, 1.1, 0)
	trunk.material_override = mat_wood
	t.add_child(trunk)

	for i in 3:
		var crown := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = 0.08
		cm.bottom_radius = 2.1 - float(i) * 0.45
		cm.height = 2.4
		crown.mesh = cm
		crown.position = Vector3(0, 2.7 + float(i) * 1.45, 0)
		crown.material_override = mat_snow if i == 2 else mat_pine
		t.add_child(crown)

static func _build_collectible_marker(parent: Node3D, item: Dictionary) -> Node3D:
	var node := Node3D.new()
	node.name = "Collectible_" + str(item.get("id", ""))
	node.position = item.get("pos", Vector3.ZERO)
	node.set_meta("collectible_id", str(item.get("id", "")))
	node.set_meta("collectible_name", str(item.get("name", "")))
	node.set_meta("collectible_note", str(item.get("note", "")))
	node.set_meta("collected", false)
	parent.add_child(node)

	# 1. 贴地暖金光环（node.position.y 距地 0.55m，故 local y = -0.46 贴合雪地表面）
	var ring := MeshInstance3D.new()
	ring.name = "GroundRing"
	var tm := TorusMesh.new()
	tm.inner_radius = 0.82
	tm.outer_radius = 1.04
	ring.mesh = tm
	ring.position = Vector3(0.0, -0.46, 0.0)
	var rmat := StandardMaterial3D.new()
	rmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	rmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	rmat.albedo_color = Color(1.0, 0.84, 0.30, 0.92)
	rmat.emission_enabled = true
	rmat.emission = Color(1.0, 0.80, 0.24)
	rmat.emission_energy_multiplier = 1.25
	ring.material_override = rmat
	node.add_child(ring)

	# 2. 纤细暖金指引光柱（7m 高，跨掩体可见且与青绿撤离光柱清晰区分）
	var beam := MeshInstance3D.new()
	beam.name = "BeaconBeam"
	var cm := CylinderMesh.new()
	cm.top_radius = 0.12
	cm.bottom_radius = 0.42
	cm.height = 7.0
	beam.mesh = cm
	beam.position = Vector3(0.0, 3.05, 0.0)
	beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var bmat := StandardMaterial3D.new()
	bmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	bmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	bmat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	bmat.albedo_color = Color(1.0, 0.82, 0.28, 0.18)
	bmat.cull_mode = BaseMaterial3D.CULL_DISABLED
	beam.material_override = bmat
	node.add_child(beam)

	# 3. 悬浮旋转遗物菱晶与外环（离地 ~0.95m 齐胸高度，易辨认不贴脚底）
	var core := Node3D.new()
	core.name = "Core"
	core.position = Vector3(0.0, 0.42, 0.0)
	node.add_child(core)

	var orb := MeshInstance3D.new()
	orb.name = "Orb"
	var bm := BoxMesh.new()
	bm.size = Vector3(0.52, 0.52, 0.52)
	orb.mesh = bm
	orb.rotation_degrees = Vector3(35.0, 0.0, 45.0)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(1.0, 0.88, 0.36)
	mat.emission_enabled = true
	mat.emission = Color(1.0, 0.78, 0.22)
	mat.emission_energy_multiplier = 1.35
	orb.material_override = mat
	core.add_child(orb)

	var halo := MeshInstance3D.new()
	halo.name = "OrbitHalo"
	var htm := TorusMesh.new()
	htm.inner_radius = 0.46
	htm.outer_radius = 0.54
	halo.mesh = htm
	halo.rotation_degrees = Vector3(55.0, 0.0, 22.0)
	halo.material_override = rmat
	halo.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	core.add_child(halo)
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	orb.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return node

static func _build_snow_particles(parent: Node3D) -> GPUParticles3D:
	var p := GPUParticles3D.new()
	p.name = "Snowfall"
	p.position = Vector3(0, 14.0, 0)
	p.amount = 240
	p.lifetime = 5.5
	p.visibility_aabb = AABB(Vector3(-36, -16, -36), Vector3(72, 20, 72))
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pm.emission_box_extents = Vector3(32.0, 1.5, 32.0)
	pm.direction = Vector3(0.18, -1.0, 0.12)
	pm.spread = 14.0
	pm.initial_velocity_min = 2.6
	pm.initial_velocity_max = 4.2
	pm.gravity = Vector3(0, -0.4, 0)
	pm.scale_min = 0.08
	pm.scale_max = 0.16
	p.process_material = pm
	var q := QuadMesh.new()
	q.size = Vector2(0.18, 0.18)
	var sm := StandardMaterial3D.new()
	sm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	sm.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	sm.albedo_color = Color(0.92, 0.96, 1.0, 0.78)
	sm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	q.material = sm
	p.draw_pass_1 = q
	parent.add_child(p)
	return p
