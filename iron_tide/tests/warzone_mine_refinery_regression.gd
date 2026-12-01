extends Node
## 《铁潮：战区指挥》矿区建造矿场额外加矿全闭环无头回归测试

const WorldMap = preload("res://scripts/warzone/world_map.gd")
const Rules = preload("res://scripts/warzone/rules.gd")

var _passed := 0
var _failed := 0

func check(cond: bool, msg: String) -> void:
	if cond:
		_passed += 1
		print("[PASS] ", msg)
	else:
		_failed += 1
		push_error("[FAIL] " + msg)
		print("[FAIL] ", msg)

func _ready() -> void:
	if not OS.get_user_data_dir().contains("CodexIronTideValidation"):
		push_error("必须使用隔离存档目录运行测试")
		get_tree().quit(2)
		return
	call_deferred("_run")

func _run() -> void:
	print("=== 开始《铁潮：战区指挥》矿区建造矿场额外加矿端到端回归 ===")
	# 解锁战区 SLG 门禁
	var admin_screen = load("res://scenes/admin.tscn").instantiate()
	add_child(admin_screen)
	await get_tree().process_frame
	var slg_toggle: CheckBox = admin_screen.find_child("ToggleWarzoneSLG", true, false)
	if slg_toggle != null:
		slg_toggle.button_pressed = true
	await get_tree().process_frame
	admin_screen.queue_free()
	await get_tree().process_frame

	Warzone.reset_campaign()
	check(Warzone.start_new(WorldMap.FACTION_ALLIED, 20261206), "开局创建盟军战区存档")

	# 1. 基础校验：开局矿场为 0、非矿区/敌占矿区不可建造
	var inc0 := Warzone.income_info()
	check(Rules.node_mine_refineries(Warzone.state, "west_mine") == 0, "开局灰岩矿区矿场数为 0")
	check(int(inc0.get("mining_funds", -1)) == 0 and int(inc0.get("mine_refinery_funds", -1)) == 0 and int(inc0.get("total_mine_refineries", -1)) == 0, "开局未建矿场且无采矿车时采矿收益严格为 0")
	check(not Warzone.can_build_mine_refinery("west_hq").ok, "非矿区节点（总指挥部）禁止建造矿区矿场")
	check(not Warzone.can_build_mine_refinery("north_depot").ok, "非矿区节点（物资站）禁止建造矿区矿场")
	check(not Warzone.can_build_mine_refinery("south_mine").ok, "敌占矿区（赤铜矿谷）禁止建造矿区矿场")

	# 2. UI 入口测试：点击无 MCV 的己方矿区，弹出带货币图标的「建矿场」按钮并可点击建造
	var wz_ui = load("res://scenes/warzone.tscn").instantiate()
	add_child(wz_ui)
	await get_tree().process_frame
	wz_ui._on_node_clicked("west_mine", false)
	await get_tree().process_frame

	var mr_btn: Button = wz_ui.find_child("MineRefineryBtn", true, false)
	check(mr_btn != null and not mr_btn.disabled, "点击无 MCV 的灰岩矿区后环形菜单出现可点击的「建矿场」按钮")
	check(mr_btn != null and mr_btn.icon != null and "资金" in mr_btn.text and "+$%d/回" % WorldMap.MINE_REFINERY_INCOME in mr_btn.text, "建矿场按钮按规范显示货币图标、名称、造价与额外加矿数值")

	Warzone.set_paused(true)
	var cost := Rules.mine_refinery_cost()
	var funds_before := int(Warzone.state.funds)
	mr_btn.pressed.emit()
	await get_tree().process_frame
	check(int(Warzone.state.funds) == funds_before - cost, "点击建矿场正确扣除 $%d 资金" % cost)
	check(Rules.node_mine_refineries(Warzone.state, "west_mine") == 1, "灰岩矿区建成第 1 座矿场")
	var inc1 := Warzone.income_info()
	check(int(inc1.get("mine_refinery_funds", 0)) == WorldMap.MINE_REFINERY_INCOME and int(inc1.get("mining_funds", 0)) == WorldMap.MINE_REFINERY_INCOME, "建成第 1 座矿区矿场后每回合额外加矿 +$%d" % WorldMap.MINE_REFINERY_INCOME)

	# 建造第 2 座达上限
	check(Warzone.build_mine_refinery("west_mine"), "灰岩矿区扩建第 2 座矿场成功")
	await get_tree().process_frame
	check(Rules.node_mine_refineries(Warzone.state, "west_mine") == WorldMap.MINE_REFINERY_MAX, "灰岩矿区达到矿场上限 %d 座" % WorldMap.MINE_REFINERY_MAX)
	var inc2 := Warzone.income_info()
	check(int(inc2.get("mine_refinery_funds", 0)) == WorldMap.MINE_REFINERY_INCOME * 2, "2 座矿区矿场合计每回合额外加矿 +$%d" % (WorldMap.MINE_REFINERY_INCOME * 2))
	check(not Warzone.can_build_mine_refinery("west_mine").ok, "达到上限后不可继续建造第 3 座矿场")
	var mr_btn_full: Button = wz_ui.find_child("MineRefineryBtn", true, false)
	check(mr_btn_full != null and mr_btn_full.disabled and "矿场已满" in mr_btn_full.text, "矿场建满后按钮自动切换为禁用「矿场已满」状态")

	# 3. 荒野矿脉（wild_mine）MCV 附近范围校验 + 高品位矿脉额外加矿测试
	var wild_mine_id := ""
	var wild_mine_adj := ""
	for row: Dictionary in WorldMap.all_nodes():
		if str(row.get("kind", "")) == "wild_mine":
			var cand := str(row.id)
			if WorldMap.hop_distance("west_hq", cand, 12) >= 3:
				for nb: String in WorldMap.neighbors(cand):
					if not WorldMap.is_mine_node(nb) and not bool(WorldMap.node(nb).get("bridge", false)):
						wild_mine_id = cand
						wild_mine_adj = nb
						break
			if not wild_mine_id.is_empty():
				break
	check(not wild_mine_id.is_empty() and not wild_mine_adj.is_empty(), "定位到距总指挥部 >= 3 跳的荒野矿脉（%s）及其相邻节点（%s）" % [wild_mine_id, wild_mine_adj])
	var s_wild := Warzone.state.duplicate(true)
	s_wild.funds = 4000
	# 找到从 west_hq 到 wild_mine_id 的路径并占领，保证纯道路补给连通
	var parent: Dictionary = {"west_hq": ""}
	var q: Array[String] = ["west_hq"]
	while not q.is_empty():
		var cur: String = q.pop_front()
		if cur == wild_mine_id:
			break
		for nb: String in WorldMap.neighbors(cur):
			if not parent.has(nb):
				parent[nb] = cur
				q.append(nb)
	var walk := wild_mine_id
	while not walk.is_empty():
		s_wild.nodes[walk].owner = "ally"
		walk = str(parent.get(walk, ""))
	s_wild.nodes[wild_mine_adj].owner = "ally"
	for ef: Dictionary in s_wild.enemy_forces:
		if str(ef.get("node", "")) in [wild_mine_id, wild_mine_adj]:
			ef.units = []
	Warzone.commit(s_wild)

	# 3a) 即使补给连通，远端矿区不在已展开 MCV/基地 1 跳附近时必须拦截！
	var chk_far := Warzone.can_build_mine_refinery(wild_mine_id)
	check(not chk_far.ok and "超出 MCV 建造范围" in str(chk_far.reason), "远端荒野矿脉超出 MCV 建造范围时严格拦截建造矿场")

	# 3b) 把未展开机动 MCV 开到该矿区相邻 1 跳处，仍需先展开 MCV 才可建矿场
	var s_mcv_near := Warzone.state.duplicate(true)
	s_mcv_near.player_mcvs[0].node = wild_mine_adj
	s_mcv_near.player_mcvs[0].ap = 2
	Warzone.commit(s_mcv_near)
	var chk_unpacked := Warzone.can_build_mine_refinery(wild_mine_id)
	check(not chk_unpacked.ok and "先展开 MCV" in str(chk_unpacked.reason), "附近仅有未展开机动 MCV 时提示先展开 MCV 再建造矿场")

	# 3c) 在相邻 1 跳节点展开 MCV（无需踩在矿区正上方！），立即允许在附近荒野矿脉建矿场！
	check(Warzone.deploy_mcv("mcv_1"), "在荒野矿脉相邻 1 跳节点（%s）展开 MCV-01" % WorldMap.node_name(wild_mine_adj))
	check(Warzone.build_mine_refinery(wild_mine_id), "MCV 展开后可在附近 1 跳荒野矿脉直接建造矿场")
	var inc_wm := Warzone.income_info()
	var expected_wild_inc := WorldMap.MINE_REFINERY_INCOME + WorldMap.WILD_MINE_REFINERY_EXTRA
	check(int(inc_wm.get("mine_refinery_funds", 0)) == WorldMap.MINE_REFINERY_INCOME * 2 + expected_wild_inc, "荒野矿脉单座矿场额外加矿 +$%d（总矿场加矿 +$%d）" % [expected_wild_inc, WorldMap.MINE_REFINERY_INCOME * 2 + expected_wild_inc])

	# 收回 MCV-01 供下一段测试使用
	var s_pack_wm := Warzone.state.duplicate(true)
	s_pack_wm.player_mcvs[0].ap = 2
	Warzone.commit(s_pack_wm)
	check(Warzone.pack_mcv("mcv_1"), "打包 MCV-01 准备开赴灰岩矿区叠加测试")

	# 4. 与 MCV 基地 + 采矿车 + 精炼器（+30%）叠加，以及 MCV 打包保留矿区独立矿场
	var s_mcv := Warzone.state.duplicate(true)
	s_mcv.nodes[wild_mine_id].mine_refineries = 0
	s_mcv.funds = 4000
	var mcv1: Dictionary = s_mcv.player_mcvs[0]
	mcv1.node = "west_mine"
	mcv1.ap = 2
	Warzone.commit(s_mcv)
	check(Warzone.deploy_mcv("mcv_1"), "将 MCV-01 在已建矿场的灰岩矿区展开为前线基地")
	check(Rules.node_mine_refineries(Warzone.state, "west_mine") == 2, "MCV 展开后原有 2 座矿区矿场完整保留")

	wz_ui.selected_node = "west_mine"
	wz_ui.show_build_popup = true
	wz_ui._rebuild()
	await get_tree().process_frame
	var fac_mr_btn: Button = wz_ui.find_child("FacilityMineRefineryBtn", true, false)
	check(fac_mr_btn != null and "矿区矿场已满" in fac_mr_btn.text, "基地建设弹窗同步显示矿区矿场状态行")

	check(Warzone.build_facility("west_mine", "refinery"), "在灰岩矿区 MCV 基地建造精炼厂")
	check(Warzone.build_facility("west_mine", "ore_purifier"), "在灰岩矿区 MCV 基地建造精炼器（+30%采矿加成）")
	check(Warzone.build_harvester("west_mine"), "在灰岩矿区 MCV 基地自建 1 辆采矿车")
	var inc_combo := Warzone.income_info()
	var exp_mr_combo := int(round(float(WorldMap.MINE_REFINERY_INCOME * 2) * 1.30))
	var exp_harv_combo := int(round(float(WorldMap.HARVESTER_INCOME + WorldMap.HARVESTER_REFINERY_BONUS + WorldMap.HARVESTER_RICH_MINE_BONUS) * 1.30))
	check(int(inc_combo.get("mine_refinery_funds", 0)) == exp_mr_combo, "精炼器使灰岩矿区 2 座矿场加矿升至 +$%d/回" % exp_mr_combo)
	check(int(inc_combo.get("harvester_mining_funds", 0)) == exp_harv_combo, "采矿车收入保持独立统计（+$%d/回）" % exp_harv_combo)
	check(int(inc_combo.get("mining_funds", 0)) == exp_mr_combo + exp_harv_combo, "矿区矿场与基地采矿车收益严格叠加（合计 +$%d/回）" % (exp_mr_combo + exp_harv_combo))

	# 6. 实景地图布防编辑器矿场参照投影测试（在 MCV 已展开状态下进入实景布防）
	check(Warzone.launch_defense_editor("west_mine"), "在已展开 MCV 的灰岩矿区启动实景地图布防编辑器")
	var ed_scene = load("res://scenes/battle.tscn").instantiate()
	add_child(ed_scene)
	await get_tree().process_frame
	await get_tree().process_frame
	var ed_world = ed_scene.battle
	var ed_ref_cnt := 0
	for b in ed_world.buildings:
		if is_instance_valid(b) and not b.is_dead() and b.side == "ally" and b.special.get(Rules.MINE_REF_TAG, false):
			ed_ref_cnt += 1
	check(ed_ref_cnt == 2, "实景布防编辑器真实投影 2 座灰岩矿区矿场作为布防参照（实测 %d 座）" % ed_ref_cnt)
	ed_scene.queue_free()
	BattleRequest.combat_context.erase("warzone_defense_editor")
	await get_tree().process_frame

	# MCV 打包撤离：独立矿区矿场与原地留存设施继续运转
	var s_ap := Warzone.state.duplicate(true)
	s_ap.player_mcvs[0].ap = 2
	Warzone.commit(s_ap)
	check(Warzone.pack_mcv("mcv_1"), "MCV-01 从灰岩矿区打包离开")
	check(Rules.node_mine_refineries(Warzone.state, "west_mine") == 2 and not Rules.node_has_base(Warzone.state, "west_mine"), "MCV 打包离开后灰岩矿区独立 2 座矿区矿场完整保留")
	var inc_after_pack := Warzone.income_info()
	check(int(inc_after_pack.get("mine_refinery_funds", 0)) == exp_mr_combo, "打包后独立矿区矿场继续稳定额外加矿（+$%d/回）" % exp_mr_combo)

	# 5. 回合结算真实入账校验
	var funds_pre_turn := int(Warzone.state.funds)
	var expected_net := int(Warzone.income_info().funds)
	# 清空敌军防止触发打断结束回合的防守战，纯测财政结算
	var s_peace := Warzone.state.duplicate(true)
	for ef: Dictionary in s_peace.enemy_forces:
		ef.units = []
	Warzone.commit(s_peace)
	check(Warzone.end_turn(), "结束回合推进财政结算")
	check(int(Warzone.state.funds) == maxi(0, funds_pre_turn + expected_net), "回合财政结算真实入账（含矿区矿场额外加矿）")

	wz_ui.queue_free()
	await get_tree().process_frame

	# 7. RTS 防守战真实投影 + 战损精准回写测试（显式清空自建采矿车，纯验矿区矿场不白送免费矿车）
	var s_def := Warzone.state.duplicate(true)
	s_def.nodes.west_mine.harvesters = 0
	s_def.player_legions[0].node = "west_mine"
	s_def.enemy_forces.append({
		"id": "e_mine_test", "name": "矿区突袭测试队", "role": "测试",
		"faction": "enemy", "node": "west_mine", "intent_node": "west_mine",
		"last_seen_node": "west_mine", "last_seen_turn": int(s_def.turn),
		"units": [{"uid": "em_1", "id": "E2", "hp": 1.0, "rank": 0, "xp": 0.0}]
	})
	s_def.phase = "engagements"
	s_def.engagements = [{
		"id": "eng_mine_def_test",
		"kind": "defend_bridge",
		"node": "west_mine",
		"from_node": "west_mine",
		"legion_id": str(s_def.player_legions[0].id),
		"enemy_ids": ["e_mine_test"],
		"supply_status": "road",
		"fallback_node": "west_hq",
		"sabotage_bridge": false,
		"has_base": false,
		"has_mobile_mcv": false,
		"mobile_mcv_id": "",
		"rts_budget": 0,
		"title": "矿区矿场防卫战：灰岩矿区",
		"resolved": false,
		"outcome": "",
		"summary": ""
	}]
	Warzone.commit(s_def)
	check(Warzone.launch_rts_battle("eng_mine_def_test", 0), "启动无 MCV 灰岩矿区防守战 RTS")
	var b_scene = load("res://scenes/battle.tscn").instantiate()
	add_child(b_scene)
	await get_tree().process_frame
	await get_tree().process_frame
	var b_world = b_scene.battle
	var rts_mr_buildings: Array = []
	var rts_harv_cnt := 0
	for b in b_world.buildings:
		if is_instance_valid(b) and not b.is_dead() and b.side == "ally" and b.special.get(Rules.MINE_REF_TAG, false):
			rts_mr_buildings.append(b)
	for u in b_world.units:
		if b_world.actor_alive(u) and u.side == "ally" and u.is_harvester:
			rts_harv_cnt += 1
	check(rts_mr_buildings.size() == 2, "RTS 防守战精确投影 2 座带标签的矿区矿场（实测 %d 座）" % rts_mr_buildings.size())
	check(rts_harv_cnt == 0, "投影矿区矿场绝不白送免费采矿车（实测采矿车 %d 辆）" % rts_harv_cnt)

	# 模拟其中 1 座矿场在战斗中被毁，结算胜利回写大地图
	if not rts_mr_buildings.is_empty():
		var doomed = rts_mr_buildings[0]
		doomed.hp = 0.0
		b_world.buildings.erase(doomed)
		doomed.queue_free()
	await get_tree().process_frame

	var summary := Warzone.settle_rts_battle(b_world, "victory")
	check(Rules.node_mine_refineries(Warzone.state, "west_mine") == 1, "战后 1 座矿场被毁精准回写大地图（剩余 1 座）")
	check("矿区矿场×1" in summary.get("lost_facilities", []), "战后摘要正确记录损毁「矿区矿场×1」")
	b_scene.queue_free()
	BattleRequest.combat_context.erase("warzone")
	await get_tree().process_frame

	print("=== 矿区矿场回归完成：通过 %d 项，失败 %d 项 ===" % [_passed, _failed])
	get_tree().quit(0 if _failed == 0 else 1)
