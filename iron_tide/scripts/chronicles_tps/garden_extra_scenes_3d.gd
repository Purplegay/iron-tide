class_name BackyardGardenExtraScenes3D
extends RefCounted
## 3D 后花园 4 大可购买扩展场景构建器（基于仓库原生《红警3：起义时刻》PBR 材质）：
##   1. garage         - 地下装甲车库（4 联重型坦克整备车位、液压龙门吊、备件工作台）
##   2. command_room   - 战略司令室（青蓝全息 3D 作战沙盘、四联战况巨屏、首长红木作战桌）
##   3. shooting_range - 实弹靶场（沙袋卧射位、弹药整备架、多排红白圆靶与钢板靶、观察哨塔）
##   4. harbor_deck    - 冰港停机坪（临海重钢码头、巨型 H 停机坪、港口龙门吊、集装箱与灯塔）

static func build_garage(world_root: Node3D) -> Dictionary:
	_setup_env(
		world_root,
		Color(0.06, 0.08, 0.11),
		Color(0.14, 0.17, 0.21),
		Color(0.38, 0.44, 0.52),
		0.38,
		Color(0.94, 0.90, 0.84),
		0.60,
		Vector3(-56.0, 28.0, 0.0),
		0.004
	)

	var root := Node3D.new()
	root.name = "GardenGarageRoot"
	world_root.add_child(root)

	var m_floor := ChroniclesNativeMaterials.frozen_road()
	var m_conc := ChroniclesNativeMaterials.stone_dark()
	var m_wall := ChroniclesNativeMaterials.stone()
	var m_steel := ChroniclesNativeMaterials.soviet_steel()
	var m_red := _ally_house_mat(root)
	var m_yellow := _mat(Color(0.96, 0.78, 0.16), 0.52, 0.15)
	var m_dark := _mat(Color(0.18, 0.20, 0.23), 0.72, 0.35)
	var m_lamp := _emissive(Color(1.0, 0.90, 0.68), 1.45)
	var m_warn := _emissive(Color(1.0, 0.44, 0.12), 1.35)

	# 宽阔重钢混凝土地板（38m x 32m，轻松并排停放 4+ 辆重型坦克）
	_add_box(root, "GarageFloor", Vector3(0.0, -0.30, 0.0), Vector3(38.0, 0.60, 32.0), m_floor)
	_add_box(root, "CenterDriveway", Vector3(0.0, 0.02, 1.5), Vector3(7.6, 0.04, 30.0), m_conc)

	# 半切面地下加固北墙、西墙与承重钢柱（南/东保持敞开便于 360° 观赏）
	_add_box(root, "NorthBunkerWall", Vector3(0.0, 4.2, -15.6), Vector3(38.4, 8.4, 0.8), m_conc)
	_add_box(root, "WestBunkerWall", Vector3(-18.6, 4.2, 0.0), Vector3(0.8, 8.4, 32.0), m_conc)
	_add_box(root, "NorthWallStripe", Vector3(0.0, 1.35, -15.16), Vector3(37.6, 0.45, 0.08), m_red)
	_add_box(root, "WestWallStripe", Vector3(-18.16, 1.35, 0.0), Vector3(0.08, 0.45, 31.2), m_red)
	# 东侧与南侧低矮防护矮墙（不挡视角）
	_add_box(root, "EastLowCurb", Vector3(18.6, 0.55, 0.0), Vector3(0.6, 1.1, 32.0), m_wall)
	_add_box(root, "SouthLowCurbL", Vector3(-11.8, 0.55, 15.6), Vector3(14.0, 1.1, 0.6), m_wall)
	_add_box(root, "SouthLowCurbR", Vector3(11.8, 0.55, 15.6), Vector3(14.0, 1.1, 0.6), m_wall)
	# 北墙重型装甲卷帘入口大门
	_add_box(root, "BlastDoorFrame", Vector3(0.0, 3.6, -15.10), Vector3(9.6, 7.2, 0.35), m_steel)
	_add_box(root, "BlastDoorLeaf", Vector3(0.0, 3.3, -14.95), Vector3(8.4, 6.4, 0.25), m_dark)
	_add_box(root, "BlastDoorChevron", Vector3(0.0, 6.65, -14.88), Vector3(8.8, 0.36, 0.16), m_yellow)

	# 两侧加固钢立柱与上方镂空钢梁
	for pz: float in [-13.5, -4.5, 4.5, 13.5]:
		_add_box(root, "PillarW_%d" % int(pz), Vector3(-17.8, 4.2, pz), Vector3(0.75, 8.4, 0.75), m_steel)
		_add_box(root, "PillarE_%d" % int(pz), Vector3(17.8, 4.2, pz), Vector3(0.75, 8.4, 0.75), m_steel)
		_add_box(root, "RoofTruss_%d" % int(pz), Vector3(0.0, 8.2, pz), Vector3(36.2, 0.38, 0.42), m_steel)

	# 4 联重型坦克整备车位（左右各 2 个超大车位，带黄黑警示框、履带导轨与轮胎挡墩）
	var bay_positions: Array = [
		Vector3(-10.5, 0.0, -6.2),
		Vector3(-10.5, 0.0, 5.8),
		Vector3(10.5, 0.0, -6.2),
		Vector3(10.5, 0.0, 5.8),
	]
	for idx in bay_positions.size():
		var bp: Vector3 = bay_positions[idx]
		var bay := Node3D.new()
		bay.name = "TankBay_%d" % (idx + 1)
		bay.position = bp
		root.add_child(bay)
		_add_box(bay, "Pad", Vector3(0.0, 0.03, 0.0), Vector3(9.2, 0.06, 8.4), m_dark)
		# 黄线车位框（四角错开拼接避免共面重叠）
		_add_box(bay, "LineN", Vector3(0.0, 0.07, -4.1), Vector3(9.4, 0.03, 0.20), m_yellow)
		_add_box(bay, "LineS", Vector3(0.0, 0.07, 4.1), Vector3(9.4, 0.03, 0.20), m_yellow)
		_add_box(bay, "LineW", Vector3(-4.6, 0.07, 0.0), Vector3(0.20, 0.03, 8.0), m_yellow)
		_add_box(bay, "LineE", Vector3(4.6, 0.07, 0.0), Vector3(0.20, 0.03, 8.0), m_yellow)
		# 双履带检修沟钢轨
		_add_box(bay, "RailA", Vector3(0.0, 0.08, -1.65), Vector3(7.4, 0.06, 0.52), m_steel)
		_add_box(bay, "RailB", Vector3(0.0, 0.08, 1.65), Vector3(7.4, 0.06, 0.52), m_steel)
		# 车位防撞挡墩与警戒灯柱
		var stop_x := -3.9 if bp.x < 0.0 else 3.9
		_add_box(bay, "WheelStop", Vector3(stop_x, 0.26, 0.0), Vector3(0.45, 0.42, 4.6), m_yellow)
		_add_box(bay, "BayLampPost", Vector3(stop_x, 1.45, -3.7), Vector3(0.18, 2.9, 0.18), m_steel)
		var b_light := MeshInstance3D.new()
		var bm := SphereMesh.new()
		bm.radius = 0.18
		b_light.mesh = bm
		b_light.position = Vector3(stop_x, 2.98, -3.7)
		b_light.material_override = m_warn if idx % 2 == 0 else m_lamp
		bay.add_child(b_light)

	# 4 联车位实车进驻原生《红警3：起义时刻》四大重装 3D 载具（天启 / 磁暴 / 收割机甲 / 未来坦克 X-1）
	ChroniclesRa3Props.spawn_vehicle(root, "apoc", Vector3(-10.5, 0.08, -6.2), 6.2, 0.0, false, "GarageParkedApoc")
	ChroniclesRa3Props.spawn_vehicle(root, "tesla", Vector3(-10.5, 0.08, 5.8), 5.2, 0.0, false, "GarageParkedTesla")
	ChroniclesRa3Props.spawn_vehicle(root, "reaper", Vector3(10.5, 0.08, -6.2), 5.6, 180.0, false, "GarageParkedReaper")
	ChroniclesRa3Props.spawn_vehicle(root, "future", Vector3(10.5, 0.08, 5.8), 5.4, 180.0, false, "GarageParkedFuture")

	# 原版《红警3：起义时刻》完整 3D 苏联重工战车厂 + 苏联工业重型起重机（替换旧自拼方块龙门吊与方块货架）
	ChroniclesRa3Props.spawn_vehicle(root, "sb_warfactory", Vector3(0.0, 0.04, -12.6), 12.8, 180.0, false, "GarageWarFactory")
	ChroniclesRa3Props.spawn_vehicle(root, "sb_crane", Vector3(-14.2, 0.04, -11.5), 7.8, 40.0, false, "GarageCrane")
	ChroniclesRa3Props.spawn_vehicle(root, "np_crate", Vector3(14.0, 0.04, -11.8), 1.9, -20.0, false, "GarageWorkbench")
	ChroniclesRa3Props.spawn_vehicle(root, "np_healcrate", Vector3(15.6, 0.04, -10.2), 1.6, 15.0, false, "GarageHealCrate")

	# 顶部两盏工业吊灯（暖冷对比）
	var warm_light := _add_hanging_lamp(root, Vector3(-8.0, 7.2, 0.0), Color(1.0, 0.88, 0.66), 1.22, 20.0, m_lamp)
	var cool_light := _add_hanging_lamp(root, Vector3(8.0, 7.2, 0.0), Color(0.76, 0.90, 1.0), 1.12, 20.0, m_lamp)

	return {
		"scene_id": "garage",
		"root": root,
		"spots": {
			"bay_left": Vector3(-5.8, 0.0, -5.8),
			"bay_right": Vector3(5.8, 0.0, 5.2),
			"workbench": Vector3(-12.8, 0.0, -10.8),
			"crane_center": Vector3(0.0, 0.0, 0.8),
		},
		"bounds": Vector2(16.0, 13.0),
		"elevated_zones": [],
		"campfire_light": warm_light,
		"kitchen_light": cool_light,
		"trophy_monument": null,
	}

static func build_command_room(world_root: Node3D) -> Dictionary:
	_setup_env(
		world_root,
		Color(0.05, 0.08, 0.13),
		Color(0.11, 0.16, 0.24),
		Color(0.42, 0.50, 0.62),
		0.38,
		Color(0.95, 0.91, 0.84),
		0.58,
		Vector3(-52.0, 32.0, 0.0),
		0.0035
	)

	var root := Node3D.new()
	root.name = "GardenCommandRoot"
	world_root.add_child(root)

	var m_floor := ChroniclesNativeMaterials.plank_floor()
	var m_stone := ChroniclesNativeMaterials.stone_dark()
	var m_steel := ChroniclesNativeMaterials.soviet_steel()
	var m_red := _ally_house_mat(root)
	var m_wood := ChroniclesNativeMaterials.wood_dark()
	var m_carpet := _mat(Color(0.56, 0.14, 0.14), 0.90, 0.04)
	var m_gold := _mat(Color(0.96, 0.78, 0.28), 0.30, 0.72)
	var m_holo := _emissive(Color(0.26, 0.84, 1.0), 1.35)
	var m_holo_red := _emissive(Color(1.0, 0.34, 0.26), 1.45)
	var m_screen := _emissive(Color(0.18, 0.66, 0.88), 1.15)

	# 指挥大厅地板 + 中央红毯拼花
	_add_box(root, "CommandFloor", Vector3(0.0, -0.30, 0.0), Vector3(28.0, 0.60, 24.0), m_stone)
	_add_box(root, "CommandWoodInlay", Vector3(0.0, 0.02, 0.0), Vector3(24.0, 0.04, 20.0), m_floor)
	_add_box(root, "CommandRedCarpet", Vector3(0.0, 0.05, 0.0), Vector3(13.0, 0.03, 10.5), m_carpet)

	# 半切面指挥厅北墙与西墙（深钢 + 暖木护墙板 + 金色装饰条）
	_add_box(root, "NorthWall", Vector3(0.0, 3.8, -11.6), Vector3(28.0, 7.6, 0.65), m_steel)
	_add_box(root, "WestWall", Vector3(-13.6, 3.8, 0.0), Vector3(0.65, 7.6, 24.0), m_steel)
	_add_box(root, "NorthWainscot", Vector3(0.0, 1.05, -11.22), Vector3(27.2, 2.1, 0.16), m_wood)
	_add_box(root, "WestWainscot", Vector3(-13.22, 1.05, 0.0), Vector3(0.16, 2.1, 23.2), m_wood)
	_add_box(root, "GoldTrimN", Vector3(0.0, 2.15, -11.18), Vector3(27.2, 0.14, 0.14), m_gold)
	_add_box(root, "GoldTrimW", Vector3(-13.18, 2.15, 0.0), Vector3(0.14, 0.14, 23.2), m_gold)

	# 北墙四联发光战况巨屏
	var screen_grp := Node3D.new()
	screen_grp.name = "CommandBigScreen"
	screen_grp.position = Vector3(0.0, 4.45, -11.05)
	root.add_child(screen_grp)
	_add_box(screen_grp, "ScreenFrame", Vector3(0.0, 0.0, -0.08), Vector3(17.6, 3.8, 0.24), m_wood)
	for si in 4:
		var sx := -6.3 + float(si) * 4.2
		_add_box(screen_grp, "Panel_%d" % si, Vector3(sx, 0.0, 0.08), Vector3(3.8, 3.2, 0.08), m_screen)
		_add_box(screen_grp, "GridH_%d" % si, Vector3(sx, 0.2, 0.15), Vector3(3.4, 0.08, 0.04), m_holo)
		_add_box(screen_grp, "Marker_%d" % si, Vector3(sx + float(si % 2 - 0.5) * 1.1, -0.35 + float(si) * 0.22, 0.16), Vector3(0.32, 0.32, 0.06), m_holo_red)

	# 中央发光青蓝 3D 全息作战沙盘台（核心地标）
	var holo := Node3D.new()
	holo.name = "CommandHoloTable"
	holo.position = Vector3(0.0, 0.0, -0.4)
	root.add_child(holo)
	_add_box(holo, "TablePedestal", Vector3(0.0, 0.48, 0.0), Vector3(5.6, 0.96, 3.6), m_steel)
	_add_box(holo, "TableRim", Vector3(0.0, 1.00, 0.0), Vector3(6.4, 0.18, 4.4), m_wood)
	_add_box(holo, "HoloGlass", Vector3(0.0, 1.10, 0.0), Vector3(5.7, 0.06, 3.7), m_holo)
	# 全息投影上的原生起义 3D 微缩全息战车与战艇机模型（替换旧方块占位）
	ChroniclesRa3Props.spawn_vehicle(holo, "apoc", Vector3(-1.35, 1.16, 0.15), 1.85, 32.0, true, "HoloApocModel")
	ChroniclesRa3Props.spawn_vehicle(holo, "harbinger", Vector3(1.25, 1.65, -0.25), 2.15, -140.0, true, "HoloHarbingerModel")
	var ring := MeshInstance3D.new()
	var rm := TorusMesh.new()
	rm.inner_radius = 1.65
	rm.outer_radius = 1.78
	ring.mesh = rm
	ring.position = Vector3(0.0, 1.95, 0.0)
	ring.material_override = m_holo
	holo.add_child(ring)

	var holo_light := OmniLight3D.new()
	holo_light.name = "HoloTableGlow"
	holo_light.position = Vector3(0.0, 2.35, 0.0)
	holo_light.light_color = Color(0.32, 0.86, 1.0)
	holo_light.light_energy = 1.12
	holo_light.omni_range = 11.0
	holo_light.omni_attenuation = 1.65
	holo.add_child(holo_light)

	# 围桌 6 把指挥椅
	for cx: float in [-2.2, 0.0, 2.2]:
		for cz: float in [-3.0, 3.0]:
			_add_box(holo, "ChairSeat_%d_%d" % [int(cx), int(cz)], Vector3(cx, 0.50, cz), Vector3(0.78, 0.14, 0.78), m_red)
			_add_box(holo, "ChairBack_%d_%d" % [int(cx), int(cz)], Vector3(cx, 0.92, cz + (0.34 if cz > 0.0 else -0.34)), Vector3(0.78, 0.78, 0.12), m_wood)

	# 北侧与西侧矗立原版《红警3：起义时刻》完整 3D 司令总部建筑群（建设总部 + 超级作战实验室 + 前哨站）
	ChroniclesRa3Props.spawn_vehicle(root, "sb_conyard", Vector3(-6.2, 0.04, -7.8), 9.6, 180.0, false, "CommandConYard")
	ChroniclesRa3Props.spawn_vehicle(root, "sb_tech", Vector3(6.8, 0.04, -7.6), 8.6, 180.0, false, "CommandTechLab")
	ChroniclesRa3Props.spawn_vehicle(root, "sb_outpost", Vector3(-9.2, 0.04, 1.8), 5.4, 70.0, false, "CommanderDesk")
	ChroniclesRa3Props.spawn_vehicle(root, "np_crate", Vector3(9.4, 0.04, 2.6), 1.8, -30.0, false, "CommandSupplyCrate")

	var warm_light := _add_hanging_lamp(root, Vector3(-8.0, 5.8, -2.5), Color(1.0, 0.84, 0.56), 1.02, 14.0, _emissive(Color(1.0, 0.88, 0.62), 1.35))

	return {
		"scene_id": "command_room",
		"root": root,
		"spots": {
			"holo_table": Vector3(0.0, 0.0, 3.8),
			"commander_desk": Vector3(-6.8, 0.0, -3.2),
			"big_screen": Vector3(2.6, 0.0, -7.8),
		},
		"bounds": Vector2(11.5, 9.5),
		"elevated_zones": [],
		"campfire_light": holo_light,
		"kitchen_light": warm_light,
		"trophy_monument": null,
	}

static func build_shooting_range(world_root: Node3D) -> Dictionary:
	_setup_env(
		world_root,
		Color(0.22, 0.40, 0.62),
		Color(0.78, 0.68, 0.56),
		Color(0.68, 0.66, 0.60),
		0.42,
		Color(0.98, 0.90, 0.78),
		0.76,
		Vector3(-42.0, 38.0, 0.0),
		0.0045
	)

	var root := Node3D.new()
	root.name = "GardenRangeRoot"
	world_root.add_child(root)

	var m_soil := ChroniclesNativeMaterials.soil()
	var m_gravel := ChroniclesNativeMaterials.stone()
	var m_sandbag := ChroniclesNativeMaterials.sandbag()
	var m_wood := ChroniclesNativeMaterials.wood()
	var m_wood_d := ChroniclesNativeMaterials.wood_dark()
	var m_steel := ChroniclesNativeMaterials.soviet_steel()
	var m_red := _ally_house_mat(root)
	var m_white := _mat(Color(0.95, 0.95, 0.92), 0.70, 0.05)
	var m_crate := _mat(Color(0.30, 0.42, 0.26), 0.84, 0.12)

	# 44m x 38m 演训靶场基底 + 碎石射手区
	_add_box(root, "RangeGround", Vector3(0.0, -0.32, 0.0), Vector3(54.0, 0.64, 48.0), m_soil)
	_add_box(root, "FiringApron", Vector3(0.0, 0.03, 10.5), Vector3(26.0, 0.06, 9.0), m_gravel)

	# 远端高防弹土堤与红白警戒旗
	_add_box(root, "BackstopBerm", Vector3(0.0, 2.3, -15.5), Vector3(38.0, 4.6, 5.2), m_soil)
	_add_box(root, "LeftBerm", Vector3(-19.5, 1.5, -2.0), Vector3(3.2, 3.0, 30.0), m_soil)
	_add_box(root, "RightBerm", Vector3(19.5, 1.5, -2.0), Vector3(3.2, 3.0, 30.0), m_soil)
	for fx: float in [-13.0, 0.0, 13.0]:
		_add_box(root, "WarnPole_%d" % int(fx), Vector3(fx, 6.2, -15.2), Vector3(0.14, 3.8, 0.14), m_steel)
		_add_box(root, "WarnFlag_%d" % int(fx), Vector3(fx + 0.65, 7.6, -15.2), Vector3(1.2, 0.72, 0.06), m_red)

	# 近端沙袋卧射位掩体与射击台（RangeFiringLine）
	var line := Node3D.new()
	line.name = "RangeFiringLine"
	line.position = Vector3(0.0, 0.0, 8.2)
	root.add_child(line)
	for bi in 5:
		var bx := -10.0 + float(bi) * 5.0
		_add_box(line, "SandbagWall_%d" % bi, Vector3(bx, 0.52, 0.0), Vector3(3.6, 1.04, 0.95), m_sandbag)
		_add_box(line, "ShootMat_%d" % bi, Vector3(bx, 0.06, 1.65), Vector3(1.8, 0.05, 2.2), m_crate)
	# 顶部遮阳靶场棚顶（保留南面敞开不遮挡）
	for px: float in [-11.5, 0.0, 11.5]:
		_add_box(line, "CanopyPost_%d" % int(px), Vector3(px, 1.9, 3.4), Vector3(0.24, 3.8, 0.24), m_wood_d)
	_add_box(line, "CanopyBeam", Vector3(0.0, 3.85, 3.4), Vector3(24.0, 0.22, 0.28), m_wood)

	# 东侧原版起义 3D 军用补给箱 + 医疗箱（RangeAmmoRack），西侧原版起义 3D 苏联战斗碉堡与前哨指挥站
	var ammo := Node3D.new()
	ammo.name = "RangeAmmoRack"
	ammo.position = Vector3(12.2, 0.0, 10.6)
	root.add_child(ammo)
	ChroniclesRa3Props.spawn_vehicle(ammo, "np_crate", Vector3(0.0, 0.0, 0.0), 2.0, -20.0, false, "RangeCrateA")
	ChroniclesRa3Props.spawn_vehicle(ammo, "np_healcrate", Vector3(2.4, 0.0, 0.4), 1.8, 18.0, false, "RangeHealCrate")
	ChroniclesRa3Props.spawn_vehicle(root, "sb_bunker", Vector3(-14.6, 0.0, 6.4), 7.2, 35.0, false, "RangeWatchtower")
	ChroniclesRa3Props.spawn_vehicle(root, "sb_outpost", Vector3(-14.2, 0.0, -4.8), 6.2, 55.0, false, "RangeOutpost")

	# 中远端多排红白同心圆标靶与钢板人形靶（RangeTargets）
	var targets := Node3D.new()
	targets.name = "RangeTargets"
	root.add_child(targets)
	for tz: float in [-2.5, -9.5]:
		for ti in 5:
			var tx := -10.0 + float(ti) * 5.0
			var tgt := Node3D.new()
			tgt.name = "Target_%d_%d" % [int(tz), ti]
			tgt.position = Vector3(tx, 0.0, tz)
			targets.add_child(tgt)
			_add_box(tgt, "Post", Vector3(0.0, 0.78, 0.0), Vector3(0.18, 1.56, 0.18), m_wood_d)
			_add_box(tgt, "BoardOuter", Vector3(0.0, 1.52, 0.08), Vector3(1.35, 1.35, 0.12), m_white if tz > -5.0 else m_steel)
			_add_box(tgt, "RingRed", Vector3(0.0, 1.52, 0.16), Vector3(0.88, 0.88, 0.06), m_red)
			_add_box(tgt, "Bullseye", Vector3(0.0, 1.52, 0.21), Vector3(0.36, 0.36, 0.06), m_white)

	# 靶场停放原生起义 3D 军用弹药卡车 + 外围原生起义 3D 松林与岩石
	ChroniclesRa3Props.spawn_static_prop(root, "truck", Vector3(14.5, 0.0, 2.5), 2.8, -110.0, Color.WHITE, "RangeAmmoTruck")
	for ti in 6:
		var tx := -22.0 + float(ti) * 8.8
		ChroniclesRa3Props.spawn_static_prop(root, "tree_pine" if ti % 2 == 0 else "tree_broad", Vector3(tx, 0.0, -21.0), 8.2, float(ti * 61 % 360))
	ChroniclesRa3Props.spawn_static_prop(root, "rock", Vector3(-16.5, 0.0, -10.5), 2.4, 42.0)

	return {
		"scene_id": "shooting_range",
		"root": root,
		"spots": {
			"firing_line": Vector3(-1.2, 0.0, 9.8),
			"ammo_rack": Vector3(9.6, 0.0, 10.6),
			"target_lane": Vector3(2.4, 0.0, 1.6),
		},
		"bounds": Vector2(16.0, 13.5),
		"elevated_zones": [],
		"campfire_light": null,
		"kitchen_light": null,
		"trophy_monument": null,
	}

static func build_harbor_deck(world_root: Node3D) -> Dictionary:
	_setup_env(
		world_root,
		Color(0.15, 0.30, 0.52),
		Color(0.68, 0.76, 0.86),
		Color(0.60, 0.68, 0.78),
		0.44,
		Color(0.96, 0.93, 0.86),
		0.74,
		Vector3(-38.0, 44.0, 0.0),
		0.004
	)

	var root := Node3D.new()
	root.name = "GardenHarborRoot"
	world_root.add_child(root)

	var m_deck := ChroniclesNativeMaterials.frozen_road()
	var m_steel := ChroniclesNativeMaterials.soviet_steel()
	var m_conc := ChroniclesNativeMaterials.stone_dark()
	var m_yellow := _mat(Color(0.98, 0.80, 0.18), 0.48, 0.16)
	var m_sea := _mat(Color(0.08, 0.26, 0.44), 0.14, 0.36)
	var m_nav_cyan := _emissive(Color(0.26, 0.88, 1.0), 1.4)

	# 广阔反光深蓝海面
	_add_box(root, "HarborSea", Vector3(0.0, -1.6, 0.0), Vector3(140.0, 0.5, 140.0), m_sea)

	# 重钢军港主甲板（40m x 30m）+ 海岸钢桩
	_add_box(root, "HarborDeck", Vector3(0.0, -0.60, 0.0), Vector3(40.0, 1.20, 30.0), m_deck)
	_add_box(root, "DeckRimN", Vector3(0.0, 0.08, -14.8), Vector3(40.2, 0.22, 0.5), m_yellow)
	_add_box(root, "DeckRimS", Vector3(0.0, 0.08, 14.8), Vector3(40.2, 0.22, 0.5), m_yellow)
	_add_box(root, "DeckRimE", Vector3(19.8, 0.08, 0.0), Vector3(0.5, 0.22, 29.1), m_yellow)
	_add_box(root, "DeckRimW", Vector3(-19.8, 0.08, 0.0), Vector3(0.5, 0.22, 29.1), m_yellow)

	# 醒目巨型黄色 H 直升机/战机停机坪（HarborHelipad）
	var pad := Node3D.new()
	pad.name = "HarborHelipad"
	pad.position = Vector3(-3.0, 0.0, 1.2)
	root.add_child(pad)
	var disc := MeshInstance3D.new()
	var dm := CylinderMesh.new()
	dm.top_radius = 8.4
	dm.bottom_radius = 8.5
	dm.height = 0.08
	dm.radial_segments = 32
	disc.mesh = dm
	disc.position = Vector3(0.0, 0.04, 0.0)
	disc.material_override = m_conc
	pad.add_child(disc)
	var outer_ring := MeshInstance3D.new()
	var orm := TorusMesh.new()
	orm.inner_radius = 7.65
	orm.outer_radius = 8.15
	outer_ring.mesh = orm
	outer_ring.position = Vector3(0.0, 0.09, 0.0)
	outer_ring.material_override = m_yellow
	pad.add_child(outer_ring)
	# 中央巨型 H 标线（横杠与两竖净接不共面重叠）
	_add_box(pad, "H_Left", Vector3(-2.1, 0.10, 0.0), Vector3(0.85, 0.05, 6.2), m_yellow)
	_add_box(pad, "H_Right", Vector3(2.1, 0.10, 0.0), Vector3(0.85, 0.05, 6.2), m_yellow)
	_add_box(pad, "H_Bar", Vector3(0.0, 0.10, 0.0), Vector3(3.35, 0.05, 0.85), m_yellow)
	# 四角青色着陆导航灯
	for lx: float in [-8.4, 8.4]:
		for lz: float in [-8.4, 8.4]:
			var nl := MeshInstance3D.new()
			var nsm := SphereMesh.new()
			nsm.radius = 0.26
			nl.mesh = nsm
			nl.position = Vector3(lx, 0.28, lz)
			nl.material_override = m_nav_cyan
			pad.add_child(nl)

	# 停机坪正中央停放原生《红警3：起义时刻》3D 先锋武装战艇机 + 码头补给卡车 + 整套红警3军港建筑群
	ChroniclesRa3Props.spawn_vehicle(pad, "harbinger", Vector3(0.0, 0.12, 0.0), 11.2, -32.0, false, "HarborParkedHarbinger")
	ChroniclesRa3Props.spawn_static_prop(root, "truck", Vector3(7.6, 0.0, 9.2), 2.8, -15.0, Color.WHITE, "HarborSupplyTruck")
	ChroniclesRa3Props.spawn_vehicle(root, "np_crate", Vector3(11.4, 0.0, 8.8), 1.9, 12.0, false, "HarborCrateA")

	# 东侧原版起义 3D 苏联空军机场 + 苏联重型起重机（替换旧方块吊机与方块集装箱）
	ChroniclesRa3Props.spawn_vehicle(root, "sb_airfield", Vector3(12.2, 0.04, -5.8), 12.5, -90.0, false, "HarborCargo")
	ChroniclesRa3Props.spawn_vehicle(root, "sb_crane", Vector3(13.6, 0.04, 4.5), 7.6, -130.0, false, "HarborPortCrane")

	# 西北海角原版起义 3D 苏联军港船坞 + 导航灯塔光
	ChroniclesRa3Props.spawn_vehicle(root, "sb_navalyard", Vector3(-15.5, -0.35, -10.2), 11.8, 35.0, false, "HarborLighthouse")
	var lh_light := OmniLight3D.new()
	lh_light.position = Vector3(-14.5, 8.5, -9.5)
	lh_light.light_color = Color(1.0, 0.88, 0.48)
	lh_light.light_energy = 1.32
	lh_light.omni_range = 20.0
	lh_light.omni_attenuation = 1.65
	root.add_child(lh_light)

	# 沿码头边缘系缆桩
	for bx: float in [-14.0, -5.0, 4.0, 13.0]:
		var bollard := MeshInstance3D.new()
		var bm := CylinderMesh.new()
		bm.top_radius = 0.28
		bm.bottom_radius = 0.34
		bm.height = 0.72
		bollard.mesh = bm
		bollard.position = Vector3(bx, 0.36, 13.6)
		bollard.material_override = m_steel
		root.add_child(bollard)

	return {
		"scene_id": "harbor_deck",
		"root": root,
		"spots": {
			"helipad_center": Vector3(-3.0, 0.0, 1.2),
			"pier_edge": Vector3(-11.2, 0.0, 10.6),
			"cargo_area": Vector3(6.8, 0.0, 4.2),
		},
		"bounds": Vector2(17.0, 12.2),
		"elevated_zones": [],
		"campfire_light": lh_light,
		"kitchen_light": null,
		"trophy_monument": null,
	}

static func _setup_env(
	parent: Node3D,
	sky_top: Color,
	sky_horizon: Color,
	ambient: Color,
	ambient_energy: float,
	sun_col: Color,
	sun_energy: float,
	sun_rot: Vector3,
	fog_density: float
) -> void:
	var we := WorldEnvironment.new()
	we.name = "SceneEnvironment"
	var env := Environment.new()
	var sky := Sky.new()
	var smat := ProceduralSkyMaterial.new()
	smat.sky_energy_multiplier = 0.82
	smat.ground_energy_multiplier = 0.78
	smat.sky_top_color = sky_top
	smat.sky_horizon_color = sky_horizon
	smat.ground_bottom_color = sky_top.darkened(0.4)
	smat.ground_horizon_color = sky_horizon.darkened(0.25)
	sky.sky_material = smat
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_sky_contribution = 0.0
	env.ambient_light_color = ambient
	env.ambient_light_energy = ambient_energy
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_exposure = 0.90
	env.tonemap_white = 2.6
	env.fog_enabled = true
	env.fog_light_color = sky_horizon
	env.fog_density = fog_density
	we.environment = env
	parent.add_child(we)

	var sun := DirectionalLight3D.new()
	sun.name = "SceneKeyLight"
	sun.light_color = sun_col
	sun.light_energy = sun_energy
	sun.rotation_degrees = sun_rot
	sun.shadow_enabled = true
	sun.shadow_bias = 0.08
	sun.shadow_normal_bias = 1.6
	parent.add_child(sun)

	var fill := DirectionalLight3D.new()
	fill.name = "SceneFillLight"
	fill.light_color = Color(0.80, 0.86, 0.94)
	fill.light_energy = 0.18
	fill.rotation_degrees = Vector3(-30.0, sun_rot.y + 180.0, 0.0)
	fill.shadow_enabled = false
	parent.add_child(fill)

static func _add_hanging_lamp(parent: Node3D, pos: Vector3, col: Color, energy: float, rng: float, bulb_mat: Material) -> OmniLight3D:
	var fixture := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(2.4, 0.24, 0.72)
	fixture.mesh = bm
	fixture.position = pos
	fixture.material_override = bulb_mat
	parent.add_child(fixture)
	var light := OmniLight3D.new()
	light.position = pos + Vector3(0.0, -0.5, 0.0)
	light.light_color = col
	light.light_energy = energy
	light.omni_range = rng
	light.omni_attenuation = 1.65
	parent.add_child(light)
	return light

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
