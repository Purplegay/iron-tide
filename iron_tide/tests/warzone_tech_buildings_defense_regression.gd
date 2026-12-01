extends Node
## 无头回归测试：专项验证「后期特殊特色蓝图 + 科技解锁距离范围控制 + 遭遇战全 12 座建筑带入 RTS + 防御站位提前建造与突发防守关卡」完整闭环。

const WorldMap = preload("res://scripts/warzone/world_map.gd")
const Rules = preload("res://scripts/warzone/rules.gd")

var failed := 0
var checks := 0

func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failed += 1
		push_error("[FAIL] " + label)
	else:
		print("[PASS] " + label)

func _ready() -> void:
	if not OS.get_user_data_dir().contains("CodexIronTideValidation"):
		push_error("必须使用隔离存档目录运行测试")
		get_tree().quit(2)
		return
	run.call_deferred()

func run() -> void:
	print("=== 开始验证：后期特殊特色蓝图 / 科技距离范围 / 遭遇战全建筑带入 / 提前布防与突发防守关卡 ===")
	GM.cmd_set_warzone_slg_unlocked(true)
	Warzone.reset_campaign()
	check(Warzone.start_new(WorldMap.FACTION_ALLIED, 20261130), "初始化盟军战区存档成功")

	# 1. 验证遭遇战全 13 座建筑（含造船厂）与盟/苏 6+6 防御目录、6 种海军主力舰与 8 种后期特殊特色蓝图均存在于 GameData
	check(WorldMap.FACILITY_ORDER.size() == 13 and WorldMap.MAX_FACILITY_SLOTS == 13, "基地建筑目录扩展至完整 13 座遭遇战建筑（含造船厂、间谍卫星/复制中心与双超武）")
	var all_bld_valid := true
	for fid: String in WorldMap.FACILITY_ORDER:
		for fac: String in [WorldMap.FACTION_ALLIED, WorldMap.FACTION_SOVIET]:
			var bid := WorldMap.facility_rts_bid(fac, fid)
			if GameData.get_building(bid).is_empty():
				all_bld_valid = false
	check(all_bld_valid, "全部 13 类盟/苏遭遇战基地建筑 ID（含 GAYARD/NAYARD 造船厂）均存在于 GameData")

	var all_naval_valid := true
	for nuid: String in ["DEST", "AEGIS", "CARRIER", "SUB", "HYD", "DRED"]:
		if GameData.get_unit(nuid).is_empty():
			all_naval_valid = false
	check(all_naval_valid, "全部 6 种盟/苏海军舰船（DEST/AEGIS/CARRIER/SUB/HYD/DRED）均存在于 GameData")

	var all_def_valid := WorldMap.defense_list(WorldMap.FACTION_ALLIED).size() == 6 and WorldMap.defense_list(WorldMap.FACTION_SOVIET).size() == 6
	for fac: String in [WorldMap.FACTION_ALLIED, WorldMap.FACTION_SOVIET]:
		for drow: Dictionary in WorldMap.defense_list(fac):
			if GameData.get_building(str(drow.id)).is_empty():
				all_def_valid = false
	check(all_def_valid, "盟军与苏军均具备 6 种遭遇战完整可站位防御工事且全部存在于 GameData")

	var all_sp_valid := WorldMap.SPECIAL_RECRUIT_CATALOG.size() == 8
	for srow: Dictionary in WorldMap.SPECIAL_RECRUIT_CATALOG:
		if GameData.get_unit(str(srow.id)).is_empty():
			all_sp_valid = false
	check(all_sp_valid, "全部 8 种后期特殊特色兵种蓝图均存在于 GameData")

	# 2. 注入充裕军费用于建造全部遭遇战建筑与测试科技辐射距离
	var s0: Dictionary = Warzone.state.duplicate(true)
	s0.funds = 12000
	Warzone.commit(s0)

	# 验证未建高科前禁止招募高科兵种 & 未解锁蓝图前禁止招募特殊兵种
	var chk_lock_sp: Dictionary = Warzone.can_recruit_at_base("west_hq", "R3FUTURE")
	check(not bool(chk_lock_sp.ok) and bool(chk_lock_sp.get("locked_blueprint", false)), "未探索发现蓝图前禁止招募后期特殊特色兵种 R3FUTURE")
	var chk_no_lab: Dictionary = Warzone.can_recruit_at_base("west_hq", "SREF")
	check(not bool(chk_no_lab.ok) and bool(chk_no_lab.get("tech_blocked", false)), "未建作战实验室前招募光棱坦克 SREF 被科技规则拦截")

	# 未建造船厂前禁止招募海军舰船（即使有 MCV 与车厂/兵营）
	var chk_no_sy: Dictionary = Warzone.can_recruit_at_base("west_hq", "DEST")
	check(not bool(chk_no_sy.ok) and bool(chk_no_sy.get("tech_blocked", false)), "未建造船厂前，即使位于总指挥部也禁止招募驱逐舰 DEST")

	# 在 west_hq 建齐其余全部遭遇战建筑（共 13 座）
	for fid: String in WorldMap.FACILITY_ORDER:
		if not (fid in Rules.node_facilities(Warzone.state, "west_hq")):
			check(Warzone.build_facility("west_hq", fid), "在霜港总指挥部建成遭遇战建筑：%s" % WorldMap.facility_name(fid))
	check(Rules.node_facilities(Warzone.state, "west_hq").size() == 13, "霜港总指挥部已建齐全部 13 座遭遇战建筑（含造船厂）")

	# 3. 验证「科技全局覆盖」+「车厂/兵营/船厂严格具备局部建造范围」！
	var far_node := ""
	var prod_max := Rules.production_range("shipyard")
	for nrow: Dictionary in WorldMap.all_nodes():
		var nid := str(nrow.id)
		var d := WorldMap.hop_distance("west_hq", nid, 12)
		if d >= prod_max + 3 and far_node.is_empty():
			far_node = nid
	check(not far_node.is_empty(), "定位到远端测试节点（%s，距霜港 ≥%d 跳）" % [far_node, prod_max + 3])
	var lab_far := Rules.tech_coverage_check(Warzone.state, far_node, "tech_lab", 0)
	var rad_far := Rules.tech_coverage_check(Warzone.state, far_node, "radar", 0)
	var spy_far := Rules.tech_coverage_check(Warzone.state, far_node, "spy_clone", 0)
	check(lab_far.ok and bool(lab_far.get("global", false)) and rad_far.ok and bool(rad_far.get("global", false)) and spy_far.ok and bool(spy_far.get("global", false)), "雷达/作战实验室/特勤中心全部全局覆盖，远端节点（%s）直接通过科技校验" % far_node)
	check(not Rules.tech_coverage_check(Warzone.state, far_node, "war_factory", 2).ok and not Rules.tech_coverage_check(Warzone.state, far_node, "barracks", 2).ok and not Rules.tech_coverage_check(Warzone.state, far_node, "shipyard", 2).ok, "车厂/兵营/船厂各自严格受建造范围（≤%d 跳）约束，远端节点 %s 超距被拦截" % [prod_max, far_node])
	check(Warzone.can_recruit_at_base("iron_bridge", "DEST").ok and Warzone.can_recruit_at_base("iron_bridge", "CARRIER").ok, "船厂建造范围（2 跳）内的铁河大桥在全局作战实验室支持下可直接招募驱逐舰与航空母舰")

	# 实测远端节点：无 MCV 时不能布防，MCV 展开后借助霜港全局作战实验室可直接修筑法国巨炮 GTGCAN（科技全局覆盖）！
	var s_dist: Dictionary = Warzone.state.duplicate(true)
	s_dist.nodes[far_node].owner = "ally"
	s_dist.nodes[far_node].explored = true
	for ef: Dictionary in s_dist.enemy_forces:
		if str(ef.node) == far_node:
			ef.units = []
	Warzone.commit(s_dist)
	check(not Warzone.can_build_defense(far_node, "front", "GTGCAN").ok, "远端节点在无 MCV 覆盖时仍禁止直接布防")
	check(not Warzone.can_build_defense("iron_bridge", "front", "GTGCAN").ok, "前线铁河大桥在无 MCV 覆盖时禁止直接布防")
	check(Warzone.deploy_mcv("mcv_1"), "在白桦物资站展开 MCV-1 以覆盖前线铁河大桥布防范围")
	check(Warzone.can_build_defense("iron_bridge", "front", "GTGCAN").ok, "MCV 展开进入覆盖范围且在全局作战实验室支持下，前沿铁河大桥允许修筑法国巨炮")
	check(Warzone.pack_mcv("mcv_1"), "回收 MCV-1 保持白桦物资站后续无基地突发防守战用例一致")
	# 在远端节点展开一座无科技建筑的前线 MCV 基地，验证借助霜港全局高科可直接建巨炮与招募光棱坦克，但仍无法造船（超出船厂建造范围）！
	var s_far_mcv: Dictionary = Warzone.state.duplicate(true)
	s_far_mcv.nodes[far_node].base_kind = "mcv"
	Warzone.commit(s_far_mcv)
	check(Warzone.can_build_defense(far_node, "front", "GTGCAN").ok, "远端前线基地（距霜港 ≥5 跳）借助霜港全局作战实验室直接允许修筑法国巨炮 GTGCAN")
	check(Warzone.can_recruit_at_base(far_node, "SREF").ok, "远端前线基地（无本地实验室）借助霜港全局作战实验室直接允许招募光棱坦克 SREF")
	check(not Warzone.can_recruit_at_base(far_node, "DEST").ok and not Warzone.can_recruit_at_base(far_node, "CARRIER").ok, "远端前线基地超出造船厂 2 跳建造范围，即使有全局科技仍禁止招募舰船")
	var s_far_clean: Dictionary = Warzone.state.duplicate(true)
	s_far_clean.nodes[far_node].base_kind = ""
	Warzone.commit(s_far_clean)

	# 4. 验证后期探索攻克遗迹/未来金库解锁特殊特色蓝图，并可在科技覆盖区内真实招募
	var s_bp: Dictionary = Warzone.state.duplicate(true)
	var ruin_id := ""
	var vault_id := ""
	for nrow: Dictionary in WorldMap.all_nodes():
		var k := str(nrow.get("kind", ""))
		if k == "wild_ruin" and ruin_id.is_empty():
			ruin_id = str(nrow.id)
		elif k == "wild_vault" and vault_id.is_empty():
			vault_id = str(nrow.id)
	var note1: String = Warzone._claim_wild_loot(s_bp, ruin_id)
	var note2: String = Warzone._claim_wild_loot(s_bp, vault_id)
	Warzone.commit(s_bp)
	var unlocked: Array = Warzone.state.get("unlocked_specials", [])
	check(unlocked.size() >= 2 and note1.contains("发现特殊特色蓝图") and note2.contains("发现特殊特色蓝图"), "攻克科技遗迹与未来金库自动解锁后期特殊特色蓝图（已解锁 %d 张）" % unlocked.size())
	var sp_uid := str(unlocked[0])
	check(Warzone.recruit_at_base("west_hq", sp_uid), "在满足科技辐射覆盖的基地成功招募已解锁特殊特色兵种：%s" % WorldMap.unit_name(sp_uid))

	# 5. 验证 UI 科技覆盖网切换与蓝图寻宝线索栏
	var ui = load("res://scenes/warzone.tscn").instantiate()
	add_child(ui)
	ui.selected_node = "west_hq"
	ui.show_tech_overlay = true
	ui.show_recruit_popup = true
	ui.recruit_tab = "special"
	ui._rebuild()
	await get_tree().process_frame
	check(ui.find_child("TechOverlayBtn", true, false) != null and ui.map_canvas.show_tech_overlay, "顶栏提供「科技覆盖网」开关并在大地图实时开启科技距离覆盖可视化")
	check(ui.find_child("SpecialBlueprintClueRow", true, false) != null, "招募浮窗「后期特殊特色蓝图」页签显示已探索蓝图遗迹/金库寻宝线索栏")
	ui.queue_free()
	await get_tree().process_frame

	# 6. 验证遭遇战全 12 座建筑真实带入 RTS 战场 + 单座超武损毁精确回写
	var s_proj: Dictionary = Warzone.state.duplicate(true)
	s_proj.engagements = [{
		"id": "eng_full_skirmish_buildings",
		"kind": "defend_bridge",
		"node": "west_hq",
		"from_node": "west_hq",
		"legion_id": "legion_1",
		"enemy_ids": [str(s_proj.enemy_forces[0].id)],
		"supply_status": "rail",
		"fallback_node": "west_hq",
		"has_base": true,
		"has_mobile_mcv": false,
		"mobile_mcv_id": "",
		"rts_budget": 400,
		"title": "基地全建筑防卫：霜港总指挥部",
		"resolved": false, "outcome": "", "summary": ""
	}]
	s_proj.phase = "engagements"
	Warzone.commit(s_proj)
	check(Warzone.launch_rts_battle("eng_full_skirmish_buildings", 400), "启动携带全 12 座遭遇战建筑的 RTS 防守战场")

	var bscene = load("res://scenes/battle.tscn").instantiate()
	add_child(bscene)
	await get_tree().process_frame
	await get_tree().process_frame
	var world = bscene.battle
	var spawned_bids: Dictionary = {}
	var csph_node = null
	for b in world.buildings:
		if is_instance_valid(b) and not b.is_dead() and b.side == "ally":
			spawned_bids[str(b.building_id)] = true
			if str(b.building_id) == "GACSPH":
				csph_node = b
	var must_have := ["GACNST", "GAREFN", "GAWEAP", "GADEPT", "GAPILE", "GAYARD", "GAAIRC", "GATECH", "GAOREP", "GASPYSAT", "GACSPH", "GAWEAT", "ATESLA"]
	var missing: Array[String] = []
	for bid: String in must_have:
		if not spawned_bids.has(bid):
			missing.append(bid)
	check(missing.is_empty(), "全部 13 类遭遇战建筑（含造船厂 GAYARD）完整带入 RTS 战场（缺失：%s）" % (",".join(missing) if not missing.is_empty() else "无"))
	check(not world.water_rects.is_empty(), "包含造船厂的 RTS 战场自动启用水道地图（water_rects 非空）")

	# 摧毁超时空传送仪 GACSPH 并结束战斗，验证精确损毁回写大地图且其余建筑完好保留
	if csph_node != null:
		csph_node._dead = true
		csph_node.hp = 0.0
	Warzone.settle_rts_battle(world, "victory")
	bscene.queue_free()
	await get_tree().process_frame
	var post_facs := Rules.node_facilities(Warzone.state, "west_hq")
	check(not ("tactical_sw" in post_facs) and ("spy_clone" in post_facs) and ("super_weapon" in post_facs), "RTS 中被毁的超时空传送仪精确回写移除，未毁的间谍卫星与天气控制机完整保留")

	# 7. 验证「防御站位提前建造」+「无主力驻守节点遭遇突发防守关卡」完整闭环！
	check(Warzone.build_defense("north_depot", "front", "GTGCAN"), "在白桦物资站前沿正面站位提前修筑法国巨炮（GTGCAN）")
	check(Warzone.build_defense("north_depot", "north", "NASAM"), "在白桦物资站北翼侧防站位提前修筑爱国者飞弹（NASAM）")
	var place_ok: Dictionary = Warzone.place_map_defense("north_depot", "GAPILL", Vector2(720.0, 620.0), "south", 0)
	check(not place_ok.is_empty() and not str(place_ok.get("uid", "")).is_empty(), "在白桦物资站南翼实景坐标提前放置机枪碉堡（GAPILL）")
	check(Rules.node_defense_count(Warzone.state, "north_depot") == 3, "白桦物资站累计提前布防 3 座防御工事")

	# 移走白桦物资站所有己方军团，并在相邻的铁河大桥/红松放置敌军，模拟无主力驻守时敌军突发偷袭！
	var s_raid: Dictionary = Warzone.state.duplicate(true)
	for leg: Dictionary in s_raid.player_legions:
		if str(leg.node) == "north_depot":
			leg.node = "west_hq"
	# 构造一次无主力驻守、仅靠提前建造防御站位触发的突发阵地坚守战
	var g_id := "garrison_test_99"
	s_raid.player_legions.append({
		"id": g_id, "name": "白桦物资站 阵地守备连", "short": "守备",
		"role": "临时阵地守军", "node": "north_depot", "last_safe_node": "north_depot",
		"ap": 0, "max_ap": 1, "fortified": true, "temp_garrison": true,
		"units": [
			{"uid": "gt_1", "id": "GGI", "hp": 1.0, "rank": 0, "xp": 0.0},
			{"uid": "gt_2", "id": "E1", "hp": 1.0, "rank": 0, "xp": 0.0}
		]
	})
	s_raid.engagements = [{
		"id": "eng_sudden_defense",
		"kind": "defend_bridge",
		"node": "north_depot",
		"from_node": "north_depot",
		"legion_id": g_id,
		"enemy_ids": [str(s_raid.enemy_forces[0].id)],
		"supply_status": "rail",
		"fallback_node": "west_hq",
		"has_base": false,
		"has_mobile_mcv": false,
		"mobile_mcv_id": "",
		"is_garrison_defense": true,
		"rts_budget": 0,
		"title": "突发阵地坚守战：白桦物资站",
		"resolved": false, "outcome": "", "summary": ""
	}]
	s_raid.phase = "engagements"
	Warzone.commit(s_raid)

	# 验证战前指挥简报清晰呈现「提前布防已就绪」横幅
	var ui2 = load("res://scenes/warzone.tscn").instantiate()
	add_child(ui2)
	await get_tree().process_frame
	var def_banner: Control = ui2.find_child("EngagementPrebuiltDefenseBanner", true, false)
	check(def_banner != null and def_banner.visible, "突发防守战前指挥简报醒目展示提前布防工事就绪清单")
	ui2.queue_free()
	await get_tree().process_frame

	# 进入无基地突发防守 RTS 战场，验证全部 3 座预建防御塔按站位落地 + 自动配供电电厂 + 损毁精确回写
	check(Warzone.launch_rts_battle("eng_sudden_defense", 0), "进入无基地突发阵地防守 RTS 战场")
	var dscene = load("res://scenes/battle.tscn").instantiate()
	add_child(dscene)
	await get_tree().process_frame
	await get_tree().process_frame
	var dworld = dscene.battle
	var found_gtgcan := false
	var found_nasam := false
	var found_gpill := false
	var found_power := false
	var gpill_b = null
	for b in dworld.buildings:
		if is_instance_valid(b) and not b.is_dead() and b.side == "ally":
			match str(b.building_id):
				"GTGCAN": found_gtgcan = true
				"NASAM": found_nasam = true
				"GAPILL":
					found_gpill = true
					gpill_b = b
				"GAPOWR": found_power = true
	check(found_gtgcan and found_nasam and found_gpill and found_power, "突发防守战中提前建造的巨炮/爱国者/实景机枪碉堡全部按站位落地并自动配套野战电厂")

	if gpill_b != null:
		gpill_b._dead = true
		gpill_b.hp = 0.0
	Warzone.settle_rts_battle(dworld, "victory")
	dscene.queue_free()
	await get_tree().process_frame
	check(Rules.node_defense_count(Warzone.state, "north_depot") == 2, "突发防守战中被毁的实景机枪碉堡精确移除，幸存巨炮与爱国者保留回写大地图")

	# 8. 验证苏军阵营复制中心全局步兵 75 折、造船厂与潜艇/无畏舰、以及 NAPSIS 心灵探测器防御目录
	Warzone.reset_campaign()
	check(Warzone.start_new(WorldMap.FACTION_SOVIET, 20261130), "切换苏军阵营开局验证")
	var ss: Dictionary = Warzone.state.duplicate(true)
	ss.funds = 8000
	Warzone.commit(ss)
	var e2_before := int(Warzone.can_recruit_at_base("west_hq", "E2").get("cost", 0))
	check(Warzone.build_facility("west_hq", "spy_clone") and Warzone.build_facility("west_hq", "tech_lab") and Warzone.build_facility("west_hq", "shipyard"), "苏军基地成功建成复制中心、作战实验室与造船厂")
	var e2_after := int(Warzone.can_recruit_at_base("west_hq", "E2").get("cost", 0))
	check(e2_after < e2_before, "苏军复制中心全局生效使步兵招募成本降低（$%d → $%d）" % [e2_before, e2_after])
	check(Warzone.can_recruit_at_base("iron_bridge", "SUB").ok and Warzone.can_recruit_at_base("iron_bridge", "DRED").ok, "苏军造船厂 2 跳范围内在全局作战实验室支持下可直接招募台风潜艇 SUB 与无畏级战舰 DRED")
	check(Warzone.deploy_mcv("mcv_1"), "苏军在白桦物资站展开 MCV-1 覆盖铁河大桥布防范围")
	check(Warzone.build_defense("iron_bridge", "rear", "NAPSIS"), "苏军在 MCV 布防与全局作战实验室覆盖下成功修筑心灵探测器（NAPSIS）")

	print("=== 战区特殊蓝图/科技距离/全建筑/提前布防验证汇总：%d / %d 通过，%d 失败 ===" % [checks - failed, checks, failed])
	get_tree().quit(0 if failed == 0 else 1)
