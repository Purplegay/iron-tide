class_name BackyardGardenBuilder3D
extends RefCounted
## 原生 Godot 3D「后花园」精细场景构建器：
##   - 半开放切面 3D 温馨小房间与完整小厨房（石基台阶、木地板、护墙板、亮窗台与第四只白釉碗、
##     砖砌双灶大铁锅+热气粒子+铜水壶、料理砧板与蔬菜油盐罐、多层碗柜米袋、格子布实木餐桌与四碗、
##     暖光吊灯、行军小床与屋顶外冒烟砖烟囱）
##   - 精细立体庭院（错缝青石步石、露天篝火吊锅、反光睡莲小池塘与木拱桥、蔬菜菜畦与番茄架、
##     劈柴垛、木晾衣绳、暖光庭院路灯、凉亭长椅、红信箱、花坛、木拱门篱笆与多树种松桦林）

const SPOTS_3D := {
	"kitchen_stove": Vector3(-5.0, 0.34, -7.2),
	"kitchen_counter": Vector3(-1.9, 0.34, -7.0),
	"kitchen_table": Vector3(-3.3, 0.34, -4.6),
	"campfire": Vector3(0.4, 0.0, 1.2),
	"veggie_patch": Vector3(-12.4, 0.0, 2.6),
	"pond_bridge": Vector3(12.2, 0.0, -1.8),
	"flowerbed": Vector3(8.2, 0.0, -8.8),
	"bench": Vector3(14.0, 0.0, -12.6),
	"woodpile": Vector3(-13.2, 0.0, -6.4),
	"mailbox": Vector3(-8.4, 0.0, 13.8),
	"trophy": Vector3(4.2, 0.0, -1.2),
	"tank_apron": Vector3(12.2, 0.0, 11.4),
}

static func build_scene(world_root: Node3D, scene_id: String) -> Dictionary:
	match scene_id:
		"garage":
			return BackyardGardenExtraScenes3D.build_garage(world_root)
		"command_room":
			return BackyardGardenExtraScenes3D.build_command_room(world_root)
		"shooting_range":
			return BackyardGardenExtraScenes3D.build_shooting_range(world_root)
		"harbor_deck":
			return BackyardGardenExtraScenes3D.build_harbor_deck(world_root)
		_:
			return build(world_root)

static func build(world_root: Node3D) -> Dictionary:
	_setup_environment(world_root)

	var mats := {
		"grass": ChroniclesNativeMaterials.grass(),
		"stone": ChroniclesNativeMaterials.stone(),
		"stone_dark": ChroniclesNativeMaterials.stone_dark(),
		"road": ChroniclesNativeMaterials.frozen_road(),
		"wood": ChroniclesNativeMaterials.wood(),
		"wood_light": ChroniclesNativeMaterials.wood_light(),
		"wood_dark": ChroniclesNativeMaterials.wood_dark(),
		"floor": ChroniclesNativeMaterials.plank_floor(),
		"wall_cream": ChroniclesNativeMaterials.wall_cream(),
		"brick": ChroniclesNativeMaterials.brick(),
		"roof_tile": ChroniclesNativeMaterials.roof_tile(),
		"soil": ChroniclesNativeMaterials.soil(),
		"iron": ChroniclesNativeMaterials.soviet_steel(),
		"copper": _mat(Color(0.76, 0.46, 0.22), 0.35, 0.70),
		"ceramic": _mat(Color(0.95, 0.96, 0.94), 0.30, 0.05),
		"red": ChroniclesNativeMaterials.soviet_red_armor(),
		"house": _ally_house_mat(world_root),
		"yellow": _mat(Color(0.96, 0.80, 0.22), 0.50, 0.16),
		"cloth": _mat(Color(0.88, 0.76, 0.54), 0.92),
		"blanket": _mat(Color(0.68, 0.28, 0.22), 0.90),
		"water": _make_water_mat(),
		"leaf": ChroniclesNativeMaterials.pine_foliage(true),
		"pine_a": ChroniclesNativeMaterials.pine_foliage(false),
		"pine_b": ChroniclesNativeMaterials.pine_foliage(true),
		"birch": _mat(Color(0.86, 0.85, 0.80), 0.85),
	}

	# 1. 超大 48m×48m 立体庄园草坪基底 + 外围柔和草坡丘陵（为后续停放各种坦克预留宽阔场地）
	_add_box(world_root, "GardenLawn", Vector3(0, -0.32, 0), Vector3(92.0, 0.64, 92.0), mats.grass)
	for hill in [
		[Vector3(-31.0, -0.4, -24.0), Vector3(16.0, 2.8, 13.0)],
		[Vector3(31.5, -0.5, -24.5), Vector3(15.0, 2.6, 13.0)],
		[Vector3(32.5, -0.6, 23.0), Vector3(14.0, 2.2, 13.0)],
		[Vector3(-30.0, -0.6, 22.0), Vector3(14.0, 2.2, 12.0)],
	]:
		var hm := MeshInstance3D.new()
		var sm := SphereMesh.new()
		sm.radius = 1.0
		hm.mesh = sm
		hm.position = hill[0]
		hm.scale = hill[1]
		hm.material_override = mats.grass
		world_root.add_child(hm)

	# 2. 错缝青石板步石小径与中心拼花石台
	_build_stepping_stone_paths(world_root, mats)

	# 3. 核心建筑：半切面 3D 温馨小房间与完整小厨房（北侧偏西）
	var kitchen_light := _build_cottage_with_kitchen(world_root, Vector3(-3.6, 0.0, -6.4), mats)

	# 4. 露天篝火铁锅小广场（庭院中心偏南）
	var campfire_light := _build_outdoor_campfire(world_root, SPOTS_3D["campfire"], mats)

	# 5. 东侧睡莲小池塘 + 拱形木小桥
	_build_lily_pond_and_bridge(world_root, SPOTS_3D["pond_bridge"], mats)

	# 6. 东南超大「重装坦克演武停放坪」（含 4 座标准装甲车位标线、碎石车道与检修设施）
	_build_tank_apron(world_root, SPOTS_3D["tank_apron"], mats)

	# 7. 西侧舒展菜畦（番茄架、白菜、胡萝卜）+ 劈柴垛 + 晾衣架
	_build_veggie_patch(world_root, SPOTS_3D["veggie_patch"], mats)
	_build_woodpile_and_axe(world_root, SPOTS_3D["woodpile"], mats)
	_build_clothesline(world_root, Vector3(-13.8, 0.0, 9.2), mats)

	# 8. 东北红砖花坛 + 攀藤木凉亭长椅 + 原版起义 3D 苏联营房地标 + 庭院路灯 + 苏联红信箱
	_build_flowerbed(world_root, SPOTS_3D["flowerbed"], mats)
	_build_gazebo_bench(world_root, SPOTS_3D["bench"], mats)
	ChroniclesRa3Props.spawn_vehicle(world_root, "sb_barracks", Vector3(16.2, 0.0, -17.4), 9.6, -35.0, false, "GardenSovietBarracks")
	_build_mailbox(world_root, SPOTS_3D["mailbox"], mats)
	for lp in [Vector3(-0.4, 0, -2.2), Vector3(5.6, 0, 2.6), Vector3(-7.4, 0, 6.4), Vector3(8.2, 0, -11.6), Vector3(4.2, 0, 14.2)]:
		_build_garden_lantern(world_root, lp, mats)

	# 9. 通关列传专属 3D 凯旋纪念碑与红星奖杯（默认隐藏，通关对应列传后自动在庭院中点亮陈列！）
	var trophy_monument := _build_trophy_monument(world_root, SPOTS_3D["trophy"], mats)

	# 10. 扩大后的四周木拱门篱笆（47m×47m）+ 混合松树与白桦林 + 暖金萤火粒子
	_build_fence_and_woods(world_root, mats)
	_build_fireflies(world_root)

	return {
		"scene_id": "garden",
		"root": world_root,
		"spots": SPOTS_3D,
		"bounds": Vector2(21.5, 21.5),
		"elevated_zones": [
			{"min_x": -7.3, "max_x": 0.1, "min_z": -9.2, "max_z": -3.6, "y": 0.35},
			{"min_x": 11.2, "max_x": 13.2, "min_z": -4.5, "max_z": 0.9, "y": 0.42},
		],
		"campfire_light": campfire_light,
		"kitchen_light": kitchen_light,
		"trophy_monument": trophy_monument,
		"kitchen_center": Vector3(-3.6, 1.4, -6.2),
		"courtyard_center": Vector3(0.4, 0.9, 1.2),
		"tank_apron_center": SPOTS_3D["tank_apron"] + Vector3(0.0, 0.8, 0.0),
	}

## 扩建新增：东南重装坦克与载具停放演武坪（为后续停放天启/犀牛等各类坦克预留宽阔硬化车位）
static func _build_tank_apron(parent: Node3D, pos: Vector3, mats: Dictionary) -> void:
	var apron := Node3D.new()
	apron.name = "GardenTankApron"
	apron.position = pos
	parent.add_child(apron)

	# 硬化碎石重装停放坪（17.2m x 14.2m）+ 连通南门的重型车道
	_add_box(apron, "ApronBase", Vector3(0.0, 0.04, 0.0), Vector3(17.2, 0.08, 14.2), mats.road)
	_add_box(apron, "ApronCurbN", Vector3(0.0, 0.14, -7.15), Vector3(17.4, 0.22, 0.34), mats.stone_dark)
	_add_box(apron, "ApronCurbE", Vector3(8.65, 0.14, 0.0), Vector3(0.34, 0.22, 14.4), mats.stone_dark)
	_add_box(apron, "ApronDriveway", Vector3(-11.2, 0.03, 5.2), Vector3(7.6, 0.06, 4.6), mats.road)

	# 4 个宽阔坦克标准车位（带黄白标线与水泥止轮挡墩）
	for row in 2:
		for col in 2:
			var bx := -4.1 + float(col) * 8.2
			var bz := -3.3 + float(row) * 6.6
			_add_box(apron, "BayLineN_%d_%d" % [row, col], Vector3(bx, 0.09, bz - 2.6), Vector3(6.8, 0.03, 0.16), mats.yellow)
			_add_box(apron, "BayLineS_%d_%d" % [row, col], Vector3(bx, 0.09, bz + 2.6), Vector3(6.8, 0.03, 0.16), mats.yellow)
			_add_box(apron, "BayLineW_%d_%d" % [row, col], Vector3(bx - 3.4, 0.09, bz), Vector3(0.16, 0.03, 5.04), mats.yellow)
			_add_box(apron, "BayLineE_%d_%d" % [row, col], Vector3(bx + 3.4, 0.09, bz), Vector3(0.16, 0.03, 5.04), mats.yellow)
			_add_box(apron, "WheelStop_%d_%d" % [row, col], Vector3(bx + 2.75, 0.22, bz), Vector3(0.36, 0.30, 3.2), mats.stone_dark)

	# 东南坦克演武坪实景整备：原版起义 3D 苏联起重机 + 军用补给箱 + 实车停放天启/磁暴坦克（另留 2 空车位待扩展）
	ChroniclesRa3Props.spawn_vehicle(apron, "sb_crane", Vector3(-6.8, 0.08, -5.2), 6.2, 35.0, false, "GardenApronCrane")
	ChroniclesRa3Props.spawn_vehicle(apron, "np_crate", Vector3(-7.4, 0.08, 3.6), 1.6, 15.0, false, "GardenApronCrateA")
	ChroniclesRa3Props.spawn_vehicle(apron, "np_healcrate", Vector3(-5.6, 0.08, 4.4), 1.4, -20.0, false, "GardenApronHealCrate")
	ChroniclesRa3Props.spawn_vehicle(apron, "apoc", Vector3(-4.1, 0.08, -3.3), 5.6, 180.0, false, "GardenParkedApoc")
	ChroniclesRa3Props.spawn_vehicle(apron, "tesla", Vector3(4.1, 0.08, -3.3), 4.8, 180.0, false, "GardenParkedTesla")

static func _build_trophy_monument(parent: Node3D, pos: Vector3, mats: Dictionary) -> Node3D:
	var mon := Node3D.new()
	mon.name = "GardenTrophyMonument"
	mon.position = pos
	mon.visible = false
	parent.add_child(mon)

	var mat_gold := _mat(Color(1.0, 0.82, 0.28), 0.25, 0.78)
	# 两级大理石底座 + 发光金鳞奖杯 + 红星凯旋旗杆
	_add_box(mon, "PedestalBase", Vector3(0, 0.16, 0), Vector3(1.65, 0.32, 1.65), mats.stone_dark)
	_add_box(mon, "PedestalTop", Vector3(0, 0.48, 0), Vector3(1.15, 0.32, 1.15), mats.stone)
	var cup := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.36
	cm.bottom_radius = 0.18
	cm.height = 0.62
	cup.mesh = cm
	cup.position = Vector3(0, 0.96, 0)
	cup.material_override = mat_gold
	mon.add_child(cup)
	# 顶部暖金发光纪念球 + 凯旋红旗
	var star := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.20
	star.mesh = sm
	star.position = Vector3(0, 1.44, 0)
	star.material_override = _emissive(Color(1.0, 0.84, 0.26), 1.4)
	mon.add_child(star)
	_add_box(mon, "FlagPole", Vector3(-0.62, 1.45, -0.45), Vector3(0.08, 2.7, 0.08), mats.iron)
	_add_box(mon, "VictoryBanner", Vector3(-0.08, 2.38, -0.45), Vector3(1.05, 0.64, 0.06), mats.house)

	var glow := OmniLight3D.new()
	glow.position = Vector3(0, 1.85, 0)
	glow.light_color = Color(1.0, 0.84, 0.34)
	glow.light_energy = 0.90
	glow.omni_range = 6.5
	glow.omni_attenuation = 1.65
	mon.add_child(glow)
	return mon

static func _setup_environment(world_root: Node3D) -> void:
	var we := WorldEnvironment.new()
	we.name = "GardenEnvironment"
	var env := Environment.new()
	var sky := Sky.new()
	var smat := ProceduralSkyMaterial.new()
	smat.sky_energy_multiplier = 0.82
	smat.ground_energy_multiplier = 0.78
	smat.sky_top_color = Color(0.20, 0.38, 0.62)
	smat.sky_horizon_color = Color(0.80, 0.68, 0.54)
	smat.ground_bottom_color = Color(0.13, 0.20, 0.13)
	smat.ground_horizon_color = Color(0.40, 0.44, 0.34)
	sky.sky_material = smat
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_sky_contribution = 0.0
	env.ambient_light_color = Color(0.68, 0.70, 0.66)
	env.ambient_light_energy = 0.42
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_exposure = 0.90
	env.tonemap_white = 2.6
	env.fog_enabled = true
	env.fog_light_color = Color(0.66, 0.62, 0.56)
	env.fog_density = 0.005
	we.environment = env
	world_root.add_child(we)

	var sun := DirectionalLight3D.new()
	sun.name = "WarmSunLight"
	sun.light_color = Color(0.98, 0.90, 0.76)
	sun.light_energy = 0.76
	sun.rotation_degrees = Vector3(-44.0, 34.0, 0.0)
	sun.shadow_enabled = true
	sun.shadow_bias = 0.08
	sun.shadow_normal_bias = 1.6
	world_root.add_child(sun)

	var fill := DirectionalLight3D.new()
	fill.name = "GardenFillLight"
	fill.light_color = Color(0.80, 0.86, 0.94)
	fill.light_energy = 0.18
	fill.rotation_degrees = Vector3(-30.0, -146.0, 0.0)
	fill.shadow_enabled = false
	world_root.add_child(fill)

static func _build_stepping_stone_paths(parent: Node3D, mats: Dictionary) -> void:
	var paths := Node3D.new()
	paths.name = "SteppingStonePaths"
	parent.add_child(paths)

	# 中心圆石拼花广场
	var plaza := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 3.2
	cm.bottom_radius = 3.35
	cm.height = 0.08
	cm.radial_segments = 24
	plaza.mesh = cm
	plaza.position = Vector3(0.4, 0.04, 1.2)
	plaza.material_override = mats.stone
	paths.add_child(plaza)

	var rim := MeshInstance3D.new()
	var rm := TorusMesh.new()
	rm.inner_radius = 3.1
	rm.outer_radius = 3.36
	rim.mesh = rm
	rim.position = Vector3(0.4, 0.07, 1.2)
	rim.material_override = mats.stone_dark
	paths.add_child(rim)

	# 铺向小厨房门前、池塘、菜畦、花坛、信箱与南门演武坪的错缝石板步石
	var trails: Array = [
		[Vector3(0.4, 0, -1.8), Vector3(-2.6, 0, -3.2), 5],
		[Vector3(3.4, 0, 0.8), Vector3(9.4, 0, -1.6), 6],
		[Vector3(-2.6, 0, 1.4), Vector3(-10.2, 0, 2.4), 7],
		[Vector3(2.8, 0, -1.2), Vector3(7.2, 0, -7.2), 6],
		[Vector3(-1.4, 0, 3.8), Vector3(-7.6, 0, 12.6), 8],
		[Vector3(0.4, 0, 4.4), Vector3(0.4, 0, 20.5), 11],
		[Vector3(2.8, 0, 4.2), Vector3(5.2, 0, 10.6), 6],
	]
	for t_idx in trails.size():
		var tr: Array = trails[t_idx]
		var a: Vector3 = tr[0]
		var b: Vector3 = tr[1]
		var cnt: int = int(tr[2])
		for i in cnt:
			var frac := float(i) / maxf(1.0, float(cnt - 1))
			var p := a.lerp(b, frac)
			var jitter := Vector3(sin(float(i * 3 + t_idx)) * 0.14, 0.035, cos(float(i * 5 + t_idx)) * 0.14)
			var stone := _add_box(paths, "Step_%d_%d" % [t_idx, i], p + jitter, Vector3(0.92 + float(i % 2) * 0.18, 0.07, 0.68 + float((i + 1) % 2) * 0.14), mats.stone if i % 2 == 0 else mats.stone_dark)
			stone.rotation.y = sin(float(i + t_idx)) * 0.25

## 核心特色：半开放切面 3D 温馨小房间与完整小厨房（南、东双面敞开便于 3D 观赏室内一举一动）
static func _build_cottage_with_kitchen(parent: Node3D, pos: Vector3, mats: Dictionary) -> OmniLight3D:
	var cottage := Node3D.new()
	cottage.name = "GardenKitchenCottage"
	cottage.position = pos
	parent.add_child(cottage)

	# 1. 石砌台基 + 室内拼缝木地板 + 入口两级木台阶
	_add_box(cottage, "StoneFoundation", Vector3(0, 0.15, 0), Vector3(7.6, 0.30, 5.8), mats.stone_dark)
	_add_box(cottage, "KitchenWoodFloor", Vector3(0, 0.32, 0), Vector3(7.2, 0.06, 5.4), mats.floor)
	_add_box(cottage, "EntryStep1", Vector3(0.8, 0.16, 3.12), Vector3(2.0, 0.16, 0.48), mats.wood)
	_add_box(cottage, "EntryStep2", Vector3(0.8, 0.07, 3.55), Vector3(2.2, 0.14, 0.44), mats.wood_dark)

	# 2. 半切面结构墙：北墙（带窗户）+ 西墙（带木护墙板与厨具挂架），南/东保持低矮腰墙或敞开方便镜头观察
	# 北墙分段留出明亮窗洞
	_add_box(cottage, "NorthWallLeft", Vector3(-2.35, 1.75, -2.65), Vector3(2.6, 2.9, 0.24), mats.wall_cream)
	_add_box(cottage, "NorthWallRight", Vector3(2.35, 1.75, -2.65), Vector3(2.6, 2.9, 0.24), mats.wall_cream)
	_add_box(cottage, "NorthWallBelowWin", Vector3(0.0, 0.85, -2.65), Vector3(2.2, 1.1, 0.24), mats.wall_cream)
	_add_box(cottage, "NorthWallAboveWin", Vector3(0.0, 2.85, -2.65), Vector3(2.2, 0.7, 0.24), mats.wall_cream)
	# 白色窗框、窗格与窗台上的《第四只白釉碗》
	_add_box(cottage, "WindowSill", Vector3(0.0, 1.42, -2.56), Vector3(2.25, 0.10, 0.40), mats.wood_light)
	_add_box(cottage, "WindowFrameV", Vector3(0.0, 1.95, -2.65), Vector3(0.08, 1.05, 0.12), mats.ceramic)
	_add_box(cottage, "WindowFrameH", Vector3(0.0, 1.95, -2.65), Vector3(2.15, 0.08, 0.12), mats.ceramic)
	var sill_bowl := MeshInstance3D.new()
	sill_bowl.name = "FourthWhiteBowlOnSill"
	var sbm := CylinderMesh.new()
	sbm.top_radius = 0.15
	sbm.bottom_radius = 0.10
	sbm.height = 0.12
	sill_bowl.mesh = sbm
	sill_bowl.position = Vector3(0.45, 1.53, -2.52)
	sill_bowl.material_override = mats.ceramic
	cottage.add_child(sill_bowl)

	# 西墙 + 下半原木护墙板
	_add_box(cottage, "WestWall", Vector3(-3.55, 1.75, 0.0), Vector3(0.24, 2.9, 5.4), mats.wall_cream)
	_add_box(cottage, "WestWainscot", Vector3(-3.40, 0.82, 0.0), Vector3(0.08, 1.0, 5.2), mats.wood_light)
	_add_box(cottage, "NorthWainscot", Vector3(0.0, 0.82, -2.50), Vector3(7.0, 1.0, 0.08), mats.wood_light)

	# 四角立柱 + 镂空屋顶大梁 + 半掀红色斜瓦后屋檐（保证 3D 俯视/斜视不挡厨房内部！）
	for cx in [-3.52, 3.52]:
		for cz in [-2.62, 2.62]:
			_add_box(cottage, "CornerPost_%s_%s" % [str(cx), str(cz)], Vector3(cx, 1.78, cz), Vector3(0.24, 2.96, 0.24), mats.wood_dark)
	_add_box(cottage, "TopBeamN", Vector3(0, 3.22, -2.62), Vector3(7.4, 0.20, 0.22), mats.wood_dark)
	_add_box(cottage, "TopBeamS", Vector3(0, 3.22, 2.62), Vector3(7.4, 0.18, 0.18), mats.wood_dark)
	_add_box(cottage, "TopBeamW", Vector3(-3.52, 3.22, 0.0), Vector3(0.22, 0.20, 5.5), mats.wood_dark)
	_add_box(cottage, "TopBeamE", Vector3(3.52, 3.22, 0.0), Vector3(0.18, 0.18, 5.5), mats.wood_dark)
	var back_roof := _add_box(cottage, "CutawayBackRoof", Vector3(0, 3.68, -1.75), Vector3(7.9, 0.18, 2.8), mats.roof_tile)
	back_roof.rotation_degrees.x = -22.0

	# 3. 砖砌厨房大灶台 + 双灶炉火 + 咕嘟红菜汤大锅 + 铜水壶 + 抽烟罩 + 屋顶外冒烟砖烟囱
	var stove := Node3D.new()
	stove.name = "KitchenBrickStove"
	stove.position = Vector3(-2.15, 0.35, -1.75)
	cottage.add_child(stove)
	_add_box(stove, "StoveBody", Vector3(0, 0.45, 0), Vector3(2.2, 0.90, 1.15), mats.brick)
	_add_box(stove, "StoveTop", Vector3(0, 0.93, 0), Vector3(2.3, 0.08, 1.24), mats.stone_dark)
	# 灶膛暖橘色火口
	var hearth_glow := _add_box(stove, "FireboxGlow", Vector3(-0.45, 0.34, 0.56), Vector3(0.58, 0.36, 0.08), _emissive(Color(1.0, 0.48, 0.10), 2.8))
	hearth_glow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# 炉灶上的炖汤黑铁大锅
	var kpot := MeshInstance3D.new()
	var kpm := CylinderMesh.new()
	kpm.top_radius = 0.34
	kpm.bottom_radius = 0.28
	kpm.height = 0.34
	kpot.mesh = kpm
	kpot.position = Vector3(-0.48, 1.14, 0.0)
	kpot.material_override = mats.iron
	stove.add_child(kpot)
	# 旁边的亮铜烧水壶（热水票）
	var kettle := MeshInstance3D.new()
	var km := CylinderMesh.new()
	km.top_radius = 0.16
	km.bottom_radius = 0.22
	km.height = 0.26
	kettle.mesh = km
	kettle.position = Vector3(0.52, 1.10, 0.05)
	kettle.material_override = mats.copper
	stove.add_child(kettle)
	# 灶台上方的烟罩与穿透屋顶的砖烟囱
	_add_box(stove, "Hood", Vector3(0, 2.15, -0.10), Vector3(2.1, 0.42, 1.0), mats.iron)
	_add_box(stove, "ChimneyFlue", Vector3(-0.35, 3.45, -0.25), Vector3(0.75, 2.6, 0.75), mats.brick)
	# 屋顶烟囱顶袅袅炊烟粒子
	stove.add_child(_make_steam_particles(Vector3(-0.35, 4.82, -0.25), 0.38, 0.55, 24))
	# 锅内上升热气粒子
	stove.add_child(_make_steam_particles(Vector3(-0.48, 1.38, 0.0), 0.22, 0.28, 16))

	# 4. 实木备菜料理台（砧板、红番茄、葱段、陶瓷油盐罐、菜刀）
	var counter := Node3D.new()
	counter.name = "KitchenPrepCounter"
	counter.position = Vector3(1.55, 0.35, -1.78)
	cottage.add_child(counter)
	_add_box(counter, "CabinetBase", Vector3(0, 0.44, 0), Vector3(2.4, 0.88, 0.98), mats.wood)
	_add_box(counter, "CounterTop", Vector3(0, 0.91, 0), Vector3(2.5, 0.08, 1.08), mats.wood_light)
	_add_box(counter, "CuttingBoard", Vector3(-0.45, 0.98, 0.06), Vector3(0.66, 0.05, 0.44), mats.cloth)
	# 砧板上的番茄与葱段
	for v_idx in 3:
		var tom := MeshInstance3D.new()
		var tsm := SphereMesh.new()
		tsm.radius = 0.085
		tom.mesh = tsm
		tom.position = Vector3(-0.60 + float(v_idx) * 0.16, 1.06, 0.02 + float(v_idx % 2) * 0.08)
		tom.material_override = mats.red
		counter.add_child(tom)
	_add_box(counter, "GreenOnion", Vector3(-0.22, 1.03, 0.12), Vector3(0.28, 0.05, 0.06), mats.leaf)
	# 油盐罐（致敬《最后一行盐》）
	for j_idx in 3:
		var jar := MeshInstance3D.new()
		var jm := CylinderMesh.new()
		jm.top_radius = 0.08
		jm.bottom_radius = 0.09
		jm.height = 0.22
		jar.mesh = jm
		jar.position = Vector3(0.45 + float(j_idx) * 0.25, 1.06, -0.18)
		jar.material_override = mats.ceramic if j_idx != 1 else mats.copper
		counter.add_child(jar)

	# 5. 西墙木碗柜、补丁米袋与墙上锅盖挂架
	var shelf := Node3D.new()
	shelf.name = "KitchenCupboard"
	shelf.position = Vector3(-2.95, 0.35, 0.85)
	cottage.add_child(shelf)
	_add_box(shelf, "CupboardBody", Vector3(0, 0.92, 0), Vector3(0.68, 1.84, 1.85), mats.wood_dark)
	for row in 3:
		_add_box(shelf, "ShelfBoard_%d" % row, Vector3(0.06, 0.45 + float(row) * 0.52, 0), Vector3(0.60, 0.06, 1.72), mats.wood_light)
		for b_i in 4:
			var bowl := MeshInstance3D.new()
			var bm := CylinderMesh.new()
			bm.top_radius = 0.11
			bm.bottom_radius = 0.08
			bm.height = 0.09
			bowl.mesh = bm
			bowl.position = Vector3(0.12, 0.53 + float(row) * 0.52, -0.60 + float(b_i) * 0.40)
			bowl.material_override = mats.ceramic
			shelf.add_child(bowl)
	# 墙脚补丁米袋
	var sack := MeshInstance3D.new()
	var skm := CylinderMesh.new()
	skm.top_radius = 0.24
	skm.bottom_radius = 0.30
	skm.height = 0.58
	sack.mesh = skm
	sack.position = Vector3(-2.85, 0.64, 2.08)
	sack.material_override = mats.cloth
	cottage.add_child(sack)

	# 6. 室内实木餐桌 + 暖色桌布 + 四只白釉碗与中心汤盆 + 两条木长凳
	var dining := Node3D.new()
	dining.name = "KitchenDiningTable"
	dining.position = Vector3(0.45, 0.35, 0.85)
	cottage.add_child(dining)
	_add_box(dining, "TableTop", Vector3(0, 0.76, 0), Vector3(1.95, 0.09, 1.25), mats.wood_light)
	_add_box(dining, "TableCloth", Vector3(0, 0.81, 0), Vector3(1.55, 0.03, 0.92), mats.cloth)
	for lx in [-0.82, 0.82]:
		for lz in [-0.50, 0.50]:
			_add_box(dining, "Leg_%s_%s" % [str(lx), str(lz)], Vector3(lx, 0.38, lz), Vector3(0.10, 0.76, 0.10), mats.wood_dark)
	# 桌上四只白釉碗 + 中央热汤盆
	for bp in [Vector3(-0.52, 0.87, -0.26), Vector3(0.52, 0.87, -0.26), Vector3(-0.52, 0.87, 0.26), Vector3(0.52, 0.87, 0.26)]:
		var bw := MeshInstance3D.new()
		var bwm := CylinderMesh.new()
		bwm.top_radius = 0.12
		bwm.bottom_radius = 0.08
		bwm.height = 0.08
		bw.mesh = bwm
		bw.position = bp
		bw.material_override = mats.ceramic
		dining.add_child(bw)
	var tureen := MeshInstance3D.new()
	var tm := CylinderMesh.new()
	tm.top_radius = 0.20
	tm.bottom_radius = 0.16
	tm.height = 0.14
	tureen.mesh = tm
	tureen.position = Vector3(0, 0.90, 0)
	tureen.material_override = mats.red
	dining.add_child(tureen)
	# 两侧木长凳
	_add_box(dining, "DiningBenchN", Vector3(0, 0.44, -0.92), Vector3(1.65, 0.10, 0.34), mats.wood)
	_add_box(dining, "DiningBenchS", Vector3(0, 0.44, 0.92), Vector3(1.65, 0.10, 0.34), mats.wood)

	# 7. 房间东侧温馨行军小床 + 叠好的红军毛毯与枕头
	var cot := Node3D.new()
	cot.name = "KitchenRoomCot"
	cot.position = Vector3(2.65, 0.35, 0.65)
	cottage.add_child(cot)
	_add_box(cot, "BedFrame", Vector3(0, 0.34, 0), Vector3(1.05, 0.16, 2.05), mats.wood_dark)
	_add_box(cot, "Mattress", Vector3(0, 0.48, 0), Vector3(0.96, 0.14, 1.94), mats.cloth)
	_add_box(cot, "WarmBlanket", Vector3(0, 0.56, 0.28), Vector3(0.98, 0.08, 1.25), mats.blanket)
	_add_box(cot, "Pillow", Vector3(0, 0.58, -0.68), Vector3(0.68, 0.12, 0.36), mats.ceramic)

	# 8. 室内暖黄吊灯（照亮整个小厨房的烟火暖意）
	var lamp := MeshInstance3D.new()
	var lm := SphereMesh.new()
	lm.radius = 0.18
	lamp.mesh = lm
	lamp.position = Vector3(0.2, 2.92, -0.2)
	lamp.material_override = _emissive(Color(1.0, 0.86, 0.52), 1.4)
	cottage.add_child(lamp)
	var kitchen_light := OmniLight3D.new()
	kitchen_light.name = "KitchenWarmLight"
	kitchen_light.position = Vector3(0.2, 2.65, -0.2)
	kitchen_light.light_color = Color(1.0, 0.82, 0.48)
	kitchen_light.light_energy = 1.12
	kitchen_light.omni_range = 9.5
	kitchen_light.omni_attenuation = 1.65
	cottage.add_child(kitchen_light)
	return kitchen_light

static func _build_outdoor_campfire(parent: Node3D, pos: Vector3, mats: Dictionary) -> OmniLight3D:
	var hearth := Node3D.new()
	hearth.name = "GardenCampfirePot"
	hearth.position = pos
	parent.add_child(hearth)
	for i in 10:
		var ang := float(i) * TAU / 10.0
		var b := _add_box(hearth, "Brick_%d" % i, Vector3(cos(ang) * 0.85, 0.18, sin(ang) * 0.85), Vector3(0.46, 0.34, 0.32), mats.brick)
		b.rotation.y = -ang
	var fire := MeshInstance3D.new()
	var fc := CylinderMesh.new()
	fc.top_radius = 0.05
	fc.bottom_radius = 0.40
	fc.height = 0.62
	fire.mesh = fc
	fire.position = Vector3(0, 0.34, 0)
	fire.material_override = _emissive(Color(1.0, 0.54, 0.14), 1.5)
	hearth.add_child(fire)
	for sx in [-0.95, 0.95]:
		_add_box(hearth, "Post_%s" % str(sx), Vector3(sx, 0.86, 0), Vector3(0.11, 1.72, 0.11), mats.wood_dark)
	_add_box(hearth, "CrossBar", Vector3(0, 1.68, 0), Vector3(2.1, 0.10, 0.10), mats.wood_dark)
	var pot := MeshInstance3D.new()
	var pm := CylinderMesh.new()
	pm.top_radius = 0.48
	pm.bottom_radius = 0.36
	pm.height = 0.48
	pot.mesh = pm
	pot.position = Vector3(0, 0.94, 0)
	pot.material_override = mats.iron
	hearth.add_child(pot)
	hearth.add_child(_make_steam_particles(Vector3(0, 1.28, 0), 0.28, 0.36, 22))
	var light := OmniLight3D.new()
	light.position = Vector3(0, 1.45, 0)
	light.light_color = Color(1.0, 0.66, 0.28)
	light.light_energy = 1.20
	light.omni_range = 10.0
	light.omni_attenuation = 1.65
	hearth.add_child(light)
	return light

static func _build_lily_pond_and_bridge(parent: Node3D, pos: Vector3, mats: Dictionary) -> void:
	var pond := Node3D.new()
	pond.name = "GardenLilyPond"
	pond.position = pos
	parent.add_child(pond)
	var water := MeshInstance3D.new()
	var wm := CylinderMesh.new()
	wm.top_radius = 3.2
	wm.bottom_radius = 3.2
	wm.height = 0.08
	wm.radial_segments = 24
	water.mesh = wm
	water.position = Vector3(0, 0.03, 0)
	water.scale = Vector3(1.15, 1.0, 0.88)
	water.material_override = mats.water
	pond.add_child(water)
	# 池岸鹅卵石圈
	for i in 18:
		var ang := float(i) * TAU / 18.0
		var rock := MeshInstance3D.new()
		var rm := SphereMesh.new()
		rm.radius = 0.32 + float(i % 3) * 0.09
		rock.mesh = rm
		rock.position = Vector3(cos(ang) * 3.65, 0.14, sin(ang) * 2.85)
		rock.scale = Vector3(1.15, 0.65, 1.0)
		rock.material_override = mats.stone if i % 2 == 0 else mats.stone_dark
		pond.add_child(rock)
	# 绿色睡莲叶与粉红睡莲花
	var pink := _mat(Color(0.98, 0.56, 0.72), 0.5)
	for lp in [Vector3(-1.4, 0.09, 0.9), Vector3(1.5, 0.09, -0.7), Vector3(0.4, 0.09, 1.4), Vector3(-1.6, 0.09, -1.0)]:
		var pad := MeshInstance3D.new()
		var pm := CylinderMesh.new()
		pm.top_radius = 0.42
		pm.bottom_radius = 0.42
		pm.height = 0.04
		pad.mesh = pm
		pad.position = lp
		pad.material_override = mats.leaf
		pond.add_child(pad)
		var fl := MeshInstance3D.new()
		var fm := SphereMesh.new()
		fm.radius = 0.12
		fl.mesh = fm
		fl.position = lp + Vector3(0, 0.08, 0)
		fl.material_override = pink
		pond.add_child(fl)
	# 跨池拱形小木桥
	_add_box(pond, "BridgeDeck", Vector3(0, 0.36, 0), Vector3(1.5, 0.12, 5.4), mats.wood_light)
	for sx in [-0.68, 0.68]:
		_add_box(pond, "BridgeRail_%s" % str(sx), Vector3(sx, 0.88, 0), Vector3(0.08, 0.09, 5.2), mats.wood)
		for pz in [-2.2, 0.0, 2.2]:
			_add_box(pond, "BridgePost_%s_%s" % [str(sx), str(pz)], Vector3(sx, 0.62, pz), Vector3(0.10, 0.62, 0.10), mats.wood_dark)

static func _build_veggie_patch(parent: Node3D, pos: Vector3, mats: Dictionary) -> void:
	var vp := Node3D.new()
	vp.name = "GardenVeggiePatch"
	vp.position = pos
	parent.add_child(vp)
	_add_box(vp, "Frame", Vector3(0, 0.16, 0), Vector3(3.8, 0.32, 4.4), mats.wood)
	_add_box(vp, "SoilBed", Vector3(0, 0.20, 0), Vector3(3.4, 0.28, 4.0), mats.soil)
	var cabbage_mat := _mat(Color(0.38, 0.72, 0.34), 0.75)
	for row in 3:
		for col in 3:
			var x := -1.05 + float(col) * 1.05
			var z := -1.3 + float(row) * 1.3
			if row == 0:
				# 番茄木架与红番茄
				_add_box(vp, "Stake_%d" % col, Vector3(x, 0.78, z), Vector3(0.06, 1.1, 0.06), mats.wood_light)
				var bush := MeshInstance3D.new()
				var bm := SphereMesh.new()
				bm.radius = 0.28
				bush.mesh = bm
				bush.position = Vector3(x, 0.62, z)
				bush.material_override = mats.leaf
				vp.add_child(bush)
				var tom := MeshInstance3D.new()
				var tm := SphereMesh.new()
				tm.radius = 0.09
				tom.mesh = tm
				tom.position = Vector3(x + 0.18, 0.65, z + 0.16)
				tom.material_override = mats.red
				vp.add_child(tom)
			else:
				# 圆润大白菜
				var cab := MeshInstance3D.new()
				var cm := SphereMesh.new()
				cm.radius = 0.24
				cab.mesh = cm
				cab.position = Vector3(x, 0.42, z)
				cab.scale = Vector3(1.1, 0.8, 1.1)
				cab.material_override = cabbage_mat
				vp.add_child(cab)

static func _build_woodpile_and_axe(parent: Node3D, pos: Vector3, mats: Dictionary) -> void:
	var wp := Node3D.new()
	wp.name = "GardenWoodpile"
	wp.position = pos
	parent.add_child(wp)
	for r in 3:
		for c in (4 - r):
			var log_m := MeshInstance3D.new()
			var lm := CylinderMesh.new()
			lm.top_radius = 0.14
			lm.bottom_radius = 0.14
			lm.height = 1.05
			log_m.mesh = lm
			log_m.rotation_degrees.z = 90.0
			log_m.position = Vector3(0, 0.16 + float(r) * 0.24, -0.45 + float(c) * 0.28 + float(r) * 0.14)
			log_m.material_override = mats.wood if (r + c) % 2 == 0 else mats.wood_dark
			wp.add_child(log_m)
	# 劈柴木墩
	var stump := MeshInstance3D.new()
	var sm := CylinderMesh.new()
	sm.top_radius = 0.34
	sm.bottom_radius = 0.38
	sm.height = 0.56
	stump.mesh = sm
	stump.position = Vector3(0.95, 0.28, 0.35)
	stump.material_override = mats.wood_light
	wp.add_child(stump)

static func _build_clothesline(parent: Node3D, pos: Vector3, mats: Dictionary) -> void:
	var cl := Node3D.new()
	cl.name = "GardenClothesline"
	cl.position = pos
	parent.add_child(cl)
	_add_box(cl, "PoleA", Vector3(0, 1.15, -1.6), Vector3(0.12, 2.3, 0.12), mats.wood_dark)
	_add_box(cl, "PoleB", Vector3(0, 1.15, 1.6), Vector3(0.12, 2.3, 0.12), mats.wood_dark)
	_add_box(cl, "Rope", Vector3(0, 2.15, 0), Vector3(0.03, 0.03, 3.2), mats.cloth)
	var shirt_cols := [mats.cloth, mats.red, _mat(Color(0.38, 0.32, 0.26), 0.88)]
	for i in 3:
		_add_box(cl, "Cloth_%d" % i, Vector3(0, 1.78, -0.85 + float(i) * 0.85), Vector3(0.06, 0.68, 0.54), shirt_cols[i])

static func _build_flowerbed(parent: Node3D, pos: Vector3, mats: Dictionary) -> void:
	var fb := Node3D.new()
	fb.name = "GardenFlowerbed"
	fb.position = pos
	parent.add_child(fb)
	_add_box(fb, "Border", Vector3(0, 0.22, 0), Vector3(4.2, 0.44, 2.5), mats.brick)
	_add_box(fb, "Soil", Vector3(0, 0.28, 0), Vector3(3.7, 0.38, 2.0), mats.soil)
	var petals := [
		_mat(Color(0.98, 0.34, 0.32), 0.55),
		_mat(Color(1.0, 0.84, 0.26), 0.55),
		_mat(Color(0.96, 0.96, 1.0), 0.55),
		_mat(Color(0.96, 0.52, 0.78), 0.55),
	]
	for i in 15:
		var fx := -1.45 + float(i % 5) * 0.72
		var fz := -0.64 + float(i / 5) * 0.64
		_add_box(fb, "Stem_%d" % i, Vector3(fx, 0.62, fz), Vector3(0.06, 0.34, 0.06), mats.leaf)
		var bud := MeshInstance3D.new()
		var sm := SphereMesh.new()
		sm.radius = 0.14
		bud.mesh = sm
		bud.position = Vector3(fx, 0.82, fz)
		bud.material_override = petals[i % petals.size()]
		fb.add_child(bud)

static func _build_gazebo_bench(parent: Node3D, pos: Vector3, mats: Dictionary) -> void:
	var g := Node3D.new()
	g.name = "GardenBenchGazebo"
	g.position = pos
	parent.add_child(g)
	_add_box(g, "Floor", Vector3(0, 0.08, 0), Vector3(3.9, 0.16, 3.2), mats.wood_light)
	for ox in [-1.7, 1.7]:
		for oz in [-1.3, 1.3]:
			_add_box(g, "Pillar_%s_%s" % [str(ox), str(oz)], Vector3(ox, 1.48, oz), Vector3(0.20, 2.8, 0.20), mats.wood_dark)
	_add_box(g, "RoofBase", Vector3(0, 2.92, 0), Vector3(4.1, 0.20, 3.3), mats.wood)
	var roof := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.18
	cm.bottom_radius = 2.65
	cm.height = 1.05
	cm.radial_segments = 4
	roof.mesh = cm
	roof.position = Vector3(0, 3.55, 0)
	roof.rotation.y = PI * 0.25
	roof.material_override = mats.roof_tile
	g.add_child(roof)
	_add_box(g, "BenchSeat", Vector3(0, 0.56, 0), Vector3(2.4, 0.12, 0.72), mats.wood)
	_add_box(g, "BenchBack", Vector3(0, 0.96, -0.32), Vector3(2.4, 0.56, 0.10), mats.wood)
	_add_box(g, "BenchLegL", Vector3(-0.95, 0.30, 0), Vector3(0.14, 0.52, 0.62), mats.wood_dark)
	_add_box(g, "BenchLegR", Vector3(0.95, 0.30, 0), Vector3(0.14, 0.52, 0.62), mats.wood_dark)

static func _build_mailbox(parent: Node3D, pos: Vector3, mats: Dictionary) -> void:
	var m := Node3D.new()
	m.name = "GardenMailbox"
	m.position = pos
	parent.add_child(m)
	_add_box(m, "Post", Vector3(0, 0.72, 0), Vector3(0.18, 1.44, 0.18), mats.wood_dark)
	_add_box(m, "Box", Vector3(0, 1.50, 0.08), Vector3(0.55, 0.45, 0.78), mats.red)
	_add_box(m, "Flag", Vector3(0.32, 1.64, 0.08), Vector3(0.06, 0.34, 0.18), mats.iron)
	_add_box(m, "MessTin", Vector3(0.66, 0.15, 0.38), Vector3(0.32, 0.22, 0.24), mats.iron)

static func _build_garden_lantern(parent: Node3D, pos: Vector3, mats: Dictionary) -> void:
	var l := Node3D.new()
	l.position = pos
	parent.add_child(l)
	_add_box(l, "Pole", Vector3(0, 1.15, 0), Vector3(0.12, 2.3, 0.12), mats.iron)
	_add_box(l, "Cap", Vector3(0, 2.48, 0), Vector3(0.42, 0.10, 0.42), mats.iron)
	var bulb := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.14
	bulb.mesh = sm
	bulb.position = Vector3(0, 2.32, 0)
	bulb.material_override = _emissive(Color(1.0, 0.86, 0.52), 2.6)
	l.add_child(bulb)

static func _build_fence_and_woods(parent: Node3D, mats: Dictionary) -> void:
	var f_lim := 23.5
	for side in 4:
		for i in range(-21, 22, 3):
			if side == 1 and abs(i) <= 3:
				continue # 南面留出宽阔装甲车通行木拱门入口
			var p := Vector3.ZERO
			if side == 0: p = Vector3(float(i), 0.55, -f_lim)
			elif side == 1: p = Vector3(float(i), 0.55, f_lim)
			elif side == 2: p = Vector3(-f_lim, 0.55, float(i))
			else: p = Vector3(f_lim, 0.55, float(i))
			_add_box(parent, "FencePost_%d_%d" % [side, i], p, Vector3(0.20, 1.15, 0.20), mats.wood)
	_add_box(parent, "RailN", Vector3(0, 0.84, -f_lim), Vector3(47.0, 0.14, 0.12), mats.wood_light)
	_add_box(parent, "RailSL", Vector3(-13.8, 0.84, f_lim), Vector3(19.4, 0.14, 0.12), mats.wood_light)
	_add_box(parent, "RailSR", Vector3(13.8, 0.84, f_lim), Vector3(19.4, 0.14, 0.12), mats.wood_light)
	_add_box(parent, "RailW", Vector3(-f_lim, 0.84, 0), Vector3(0.12, 0.14, 47.0), mats.wood_light)
	_add_box(parent, "RailE", Vector3(f_lim, 0.84, 0), Vector3(0.12, 0.14, 47.0), mats.wood_light)
	# 南侧宽阔庄园木拱门（宽度 7.6m，方便后续重型坦克驶入）
	_add_box(parent, "GatePostL", Vector3(-3.8, 1.85, f_lim), Vector3(0.32, 3.7, 0.32), mats.wood_dark)
	_add_box(parent, "GatePostR", Vector3(3.8, 1.85, f_lim), Vector3(0.32, 3.7, 0.32), mats.wood_dark)
	_add_box(parent, "GateLint", Vector3(0.0, 3.62, f_lim), Vector3(8.4, 0.32, 0.42), mats.wood_dark)

	# 外围大圈原生《红警3：起义时刻》3D 松树与阔叶林 + 庭院岩石（替换旧圆锥假树）
	var trees: Array = [
		Vector3(-27.5, 0, -26.5), Vector3(-16.5, 0, -28.0), Vector3(-5.0, 0, -28.5),
		Vector3(6.5, 0, -28.0), Vector3(17.5, 0, -27.5), Vector3(27.5, 0, -25.5),
		Vector3(-28.5, 0, -14.0), Vector3(-28.2, 0, 0.0), Vector3(-28.0, 0, 14.5),
		Vector3(-26.5, 0, 26.5), Vector3(-13.5, 0, 28.2), Vector3(13.8, 0, 28.0),
		Vector3(27.2, 0, 26.0), Vector3(28.5, 0, 14.0), Vector3(28.5, 0, 0.0),
		Vector3(28.0, 0, -14.0), Vector3(-21.2, 0, -19.5), Vector3(21.0, 0, -19.2),
		Vector3(-20.5, 0, 19.5),
	]
	for idx in trees.size():
		var prop_id := "tree_broad" if idx % 2 == 0 else "tree_pine"
		var h := 7.2 + float(idx % 4) * 1.35
		ChroniclesRa3Props.spawn_static_prop(parent, prop_id, trees[idx], h, float(idx * 53 % 360), Color(0.96, 1.0, 0.94), "RA3GardenTree_%d" % idx)
	for rp in [
		[Vector3(17.8, 0.0, -3.2), 1.85, 25.0],
		[Vector3(-19.5, 0.0, -11.5), 2.1, 140.0],
		[Vector3(-17.8, 0.0, 16.5), 1.7, -45.0],
	]:
		ChroniclesRa3Props.spawn_static_prop(parent, "rock", rp[0], float(rp[1]), float(rp[2]), Color(0.94, 0.94, 0.90))

static func _build_fireflies(parent: Node3D) -> void:
	var p := GPUParticles3D.new()
	p.name = "GardenFireflies"
	p.position = Vector3(0, 2.6, 0)
	p.amount = 72
	p.lifetime = 6.0
	p.visibility_aabb = AABB(Vector3(-25, -2, -25), Vector3(50, 10, 50))
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pm.emission_box_extents = Vector3(21.0, 2.2, 21.0)
	pm.direction = Vector3(0, 1, 0)
	pm.spread = 180.0
	pm.initial_velocity_min = 0.15
	pm.initial_velocity_max = 0.45
	pm.gravity = Vector3.ZERO
	p.process_material = pm
	var q := QuadMesh.new()
	q.size = Vector2(0.16, 0.16)
	var sm := StandardMaterial3D.new()
	sm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	sm.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	sm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	sm.albedo_color = Color(1.0, 0.90, 0.44, 0.82)
	q.material = sm
	p.draw_pass_1 = q
	parent.add_child(p)

static func _make_steam_particles(pos: Vector3, radius: float, quad_sz: float, amount: int) -> GPUParticles3D:
	var steam := GPUParticles3D.new()
	steam.position = pos
	steam.amount = amount
	steam.lifetime = 2.6
	var ppm := ParticleProcessMaterial.new()
	ppm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	ppm.emission_sphere_radius = radius
	ppm.direction = Vector3(0, 1, 0)
	ppm.spread = 18.0
	ppm.initial_velocity_min = 0.65
	ppm.initial_velocity_max = 1.25
	ppm.gravity = Vector3(0.08, 0.24, 0)
	ppm.scale_min = 0.45
	ppm.scale_max = 1.15
	steam.process_material = ppm
	var qm := QuadMesh.new()
	qm.size = Vector2(quad_sz * 1.45, quad_sz * 1.45)
	qm.material = ChroniclesNativeMaterials.steam_quad_mat(0.52)
	steam.draw_pass_1 = qm
	return steam

static func _make_grass_mat() -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.27, 0.49, 0.23)
	m.roughness = 0.94
	var noise := FastNoiseLite.new()
	noise.frequency = 0.08
	var ntex := NoiseTexture2D.new()
	ntex.width = 256
	ntex.height = 256
	ntex.seamless = true
	ntex.noise = noise
	m.albedo_texture = ntex
	m.uv1_scale = Vector3(20.0, 20.0, 20.0)
	return m

static func _make_plank_mat() -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.62, 0.44, 0.25)
	m.roughness = 0.82
	var noise := FastNoiseLite.new()
	noise.frequency = 0.14
	var ntex := NoiseTexture2D.new()
	ntex.width = 128
	ntex.height = 128
	ntex.seamless = true
	ntex.noise = noise
	m.albedo_texture = ntex
	m.uv1_scale = Vector3(4.0, 14.0, 4.0)
	return m

static func _make_water_mat() -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.16, 0.48, 0.56, 0.86)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.roughness = 0.16
	m.metallic = 0.25
	return m

static func _ally_house_mat(owner_node: Node = null) -> StandardMaterial3D:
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

static func _emissive(col: Color, energy: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.emission_enabled = true
	m.emission = col
	m.emission_energy_multiplier = energy
	return m

static func _mat(col: Color, rough: float = 0.85, metallic: float = 0.05) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.roughness = rough
	m.metallic = metallic
	return m

static func _add_box(parent: Node3D, p_name: String, pos: Vector3, sz: Vector3, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = p_name
	var bm := BoxMesh.new()
	bm.size = sz
	mi.mesh = bm
	mi.position = pos
	mi.material_override = mat
	parent.add_child(mi)
	return mi
