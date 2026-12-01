extends Node
## 无头专项回归测试：验证单机 SLG《铁潮：战区指挥》核心生产与范围规则：
## 1) MCV 范围内就行：总指挥部/已展开 MCV 覆盖范围（默认 1 跳，科技树 1→2→3 跳）内任意己方安全节点皆可建基地设施、布防、建矿场、招募军队
## 2) MCV 也可以造军队：前线展开的 MCV（即使周围无车厂/兵营）本身及其覆盖范围内可直接招募基础步兵/载具与组建新军团，底部 MCV 指挥坞直达招募
## 3) 车厂与兵营也是范围内就可以招募：留守车厂/兵营（不随 MCV 移动）覆盖范围内（默认 2 跳，科技树 2→3→4 跳）任意己方安全节点可直接招募对应兵种
## 4) 点击科技树升级生产范围：招募/建设/布防/MCV 坞/超范围节点菜单均可直达军工科技树，研究后 MCV 与车厂/兵营范围即时扩大

const WorldMap = preload("res://scripts/warzone/world_map.gd")
const Rules = preload("res://scripts/warzone/rules.gd")

var checks := 0
var failed := 0

func check(ok: bool, label: String) -> void:
	checks += 1
	if ok:
		print("[PASS] ", label)
	else:
		failed += 1
		push_error("[FAIL] " + label)
		print("[FAIL] ", label)

func _ready() -> void:
	if not OS.get_user_data_dir().contains("CodexIronTideValidation"):
		push_error("必须使用隔离存档目录运行测试")
		get_tree().quit(2)
		return
	call_deferred("_run")

func _run() -> void:
	print("=== 开始验证：MCV 范围建厂布防造兵 / MCV 造军队 / 车厂兵营范围招募 / 科技树升级生产范围 ===")
	MetaProgress.reset_save()
	Warzone.reset_campaign()
	GM.cmd_set_warzone_slg_unlocked(true)
	check(Warzone.start_new(WorldMap.FACTION_ALLIED, 20261130), "初始化盟军战区存档成功")

	# 1. 基础常量：低价多 MCV + 默认范围
	check(WorldMap.MCV_COST > 0 and WorldMap.MCV_COST <= 500 and WorldMap.MCV_MAX == 6, "MCV 造价已降至低价（$%d ≤ $500）且基础保有上限提升至 6 辆" % WorldMap.MCV_COST)
	check(Rules.mcv_range() == 1 and Rules.mcv_defense_range() == 1 and Rules.production_range("war_factory") == 2 and Rules.production_range("barracks") == 2, "默认范围准确：MCV 范围 1 跳、车厂/兵营生产 2 跳")

	# 2. MCV 范围内就行：布防、建矿场、建造基地设施皆在 MCV 覆盖范围内即可执行！
	# west_hq=0跳、west_mine=1跳、north_depot=1跳 均在总指挥部 1 跳覆盖内；iron_bridge=2跳 在 MCV 范围外！
	check(Warzone.can_build_defense("west_hq", "front", "GAPILL").ok, "总指挥部（0跳）允许布防")
	check(Warzone.can_build_defense("west_mine", "front", "GAPILL").ok, "总指挥部 1 跳内灰岩矿区允许布防")
	check(Warzone.can_build_facility("north_depot", "power_plant").ok, "总指挥部 1 跳内无基地节点（north_depot）在 MCV 范围内直接允许建造基地设施")
	check(Warzone.build_facility("north_depot", "power_plant"), "在总指挥部 1 跳范围内的白桦物资站成功建成发电厂（无需本点展开 MCV）")
	var chk_fac_far := Warzone.can_build_facility("iron_bridge", "power_plant")
	var chk_front_no_mcv := Warzone.can_build_defense("iron_bridge", "front", "GAPILL")
	var chk_ed_no_mcv := Warzone.can_enter_defense_editor("iron_bridge")
	check(not chk_fac_far.ok and not chk_front_no_mcv.ok and not chk_ed_no_mcv.ok, "前线铁河大桥（距总指挥部 2 跳且附近 MCV 未展开）严格拦截建厂与布防")
	check("MCV" in str(chk_front_no_mcv.reason) and "MCV" in str(chk_fac_far.reason), "超出 MCV 范围拦截原因清晰提示 MCV（%s）" % str(chk_fac_far.reason))

	# 车厂/兵营也是范围内就可以招募：iron_bridge 距 west_hq 正好 2 跳（在车厂/兵营 2 跳范围内，虽无 MCV 也无本点工厂）
	check(Rules.node_can_recruit_hub(Warzone.state, "iron_bridge"), "铁河大桥位于 west_hq 车厂/兵营 2 跳覆盖范围内，直接识别为可招募节点")
	check(Warzone.can_recruit_at_base("iron_bridge", "MTNK").ok and Warzone.can_recruit_at_base("iron_bridge", "E1").ok, "无基地/无本点车厂的铁河大桥（2跳）处于车厂与兵营范围内，直接允许招募坦克 MTNK 与步兵 E1")

	# 展开位于白桦物资站（距铁河大桥 1 跳）的 MCV-1，铁河大桥立刻进入 MCV 1 跳范围并解锁建厂与布防！
	check(Warzone.deploy_mcv("mcv_1"), "在白桦物资站（north_depot）展开 MCV-1")
	check(Warzone.can_build_facility("iron_bridge", "power_plant").ok and Warzone.can_build_defense("iron_bridge", "front", "GAPILL").ok and Warzone.can_enter_defense_editor("iron_bridge").ok, "MCV-1 展开后，1 跳内的铁河大桥立即允许建造设施、快捷布防与进图布防")
	check(Warzone.build_defense("iron_bridge", "front", "GAPILL"), "在 MCV 覆盖范围内的铁河大桥成功修筑机枪碉堡")

	# 3. 批量低价生产多辆 MCV（验证可造至 6 辆且每辆 $450）
	var s_rich := Warzone.state.duplicate(true)
	s_rich.funds = 10000
	Warzone.commit(s_rich)
	var funds_before_mcv := int(Warzone.state.funds)
	check(Warzone.build_new_mcv("west_hq"), "在霜港总指挥部生产第 2 辆 MCV")
	check(int(Warzone.state.funds) == funds_before_mcv - WorldMap.MCV_COST, "生产新 MCV 精确扣除低价 $%d" % WorldMap.MCV_COST)
	for _i in 4:
		Warzone.build_new_mcv("west_hq")
	check(Warzone.state.player_mcvs.size() == 6, "连续量产成功支持同时保有 6 辆 MCV")
	check(not Warzone.can_build_new_mcv("west_hq").ok, "达到基础上限 6 辆后正确拦截第 7 辆 MCV")

	# 4. 验证「MCV 也可以造军队」+「MCV 1 跳范围内也可造军队」+「高科单位仍受科技约束」
	# 开通远端节点：rail_hub(3跳) -> river_islet(4跳) -> mid_bastion(5跳) -> east_bastion(6跳) -> citadel_bridge(7跳) -> east_hq(8跳)
	var s_path := Warzone.state.duplicate(true)
	for nid: String in ["rail_hub", "river_islet", "mid_bastion", "east_bastion", "citadel_bridge", "east_hq"]:
		s_path.nodes[nid].owner = "ally"
		s_path.nodes[nid].explored = true
	for ef: Dictionary in s_path.enemy_forces:
		if str(ef.node) in ["rail_hub", "river_islet", "mid_bastion", "east_bastion", "citadel_bridge", "east_hq"]:
			ef.units = []
	for m: Dictionary in s_path.player_mcvs:
		if str(m.id) == "mcv_2":
			m.node = "mid_bastion"
			m.ap = 2
		elif str(m.id) == "mcv_3":
			m.node = "river_islet"
			m.ap = 2
	Warzone.commit(s_path)

	check(Warzone.deploy_mcv("mcv_2"), "在 5 跳外的断钢前哨（mid_bastion，无车厂无兵营）展开 MCV-2")
	var chk_mcv_tank := Warzone.can_recruit_at_base("mid_bastion", "MTNK")
	var chk_mcv_inf := Warzone.can_recruit_at_base("mid_bastion", "E1")
	var chk_mcv_lab := Warzone.can_recruit_at_base("mid_bastion", "SREF")
	check(chk_mcv_tank.ok and str(chk_mcv_tank.get("prod_via", "")) == "mcv", "远端展开的 MCV-2（无车厂）可直接招募主战坦克 MTNK（MCV 也可以造军队）")
	check(chk_mcv_inf.ok and str(chk_mcv_inf.get("prod_via", "")) == "mcv", "远端展开的 MCV-2（无兵营）可直接招募步兵 E1（MCV 也可以造军队）")
	check(Warzone.recruit_at_base("mid_bastion", "MTNK"), "实测由无车厂的前线 MCV-2 直接出厂 1 编队灰熊坦克")
	check(Warzone.can_recruit_new_legion("mid_bastion").ok and Warzone.recruit_new_legion("mid_bastion"), "远端无车厂的前线 MCV-2 也可直接组建全新合成旅军团")
	check(not chk_mcv_lab.ok and bool(chk_mcv_lab.get("tech_blocked", false)), "光棱坦克 SREF 仍需作战实验室覆盖（保留高科科技纵深）")

	# 验证 MCV-2 周围 1 跳内的无基地节点 east_bastion 同样可在 MCV 范围内建厂与造兵，而 2 跳外的 citadel_bridge 超出 MCV 1 跳范围
	check(Warzone.can_recruit_at_base("east_bastion", "E1").ok and Warzone.can_recruit_at_base("east_bastion", "MTNK").ok, "距 MCV-2 1 跳内的黑铁要塞（无基地/无工厂）可直接招募军队（MCV 范围内就行）")
	check(Warzone.can_build_facility("east_bastion", "power_plant").ok, "距 MCV-2 1 跳内的黑铁要塞可直接建造基地设施（MCV 范围内就行）")
	check(not Warzone.can_recruit_at_base("citadel_bridge", "MTNK").ok, "距 MCV-2 2 跳外的铁幕护城桥超出默认 1 跳 MCV 范围，当前不可招募")

	# 打包并移走 MCV-2，确保 mid_bastion / east_bastion 不再处于任何 MCV 覆盖内，专门验证留守兵营/车厂 2 跳范围招募！
	check(Warzone.pack_mcv("mcv_2"), "将 MCV-2 打包移除，隔离测试车厂与兵营独立覆盖范围")
	var s_move2 := Warzone.state.duplicate(true)
	for m: Dictionary in s_move2.player_mcvs:
		if str(m.id) == "mcv_2":
			m.node = "west_hq"
			m.ap = 2
	Warzone.commit(s_move2)
	check(not Warzone.can_recruit_at_base("mid_bastion", "E1").ok and not Warzone.can_recruit_at_base("mid_bastion", "MTNK").ok, "MCV-2 撤离后，断钢前哨（5跳）不再处于任何 MCV/车厂/兵营范围内，禁止招募")

	# 5. 验证「车厂/兵营也是范围内就可以招募」+「车厂不跟随 MCV 移动」
	# 在 river_islet（距 mid_bastion 1 跳、距 east_bastion 2 跳、距 citadel_bridge 3 跳）展开 MCV-3 建兵营与车厂，再打包迁走 MCV-3！
	check(Warzone.deploy_mcv("mcv_3"), "在河心沙洲（river_islet）展开 MCV-3")
	check(Warzone.build_facility("river_islet", "barracks"), "在河心沙洲建成前线兵营")
	# 打包迁走 MCV-3，让 river_islet 仅剩留守兵营（无 MCV 覆盖影响）
	var funds_pre_pack := int(Warzone.state.funds)
	check(Warzone.pack_mcv("mcv_3"), "打包迁走 MCV-3（验证兵营留守原地不随 MCV 移动）")
	check(int(Warzone.state.funds) == funds_pre_pack, "打包 MCV 不拆毁设施（资金不变，设施留守原地）")
	check(Warzone.can_recruit_at_base("east_bastion", "E1").ok, "仅靠 2 跳外河心沙洲的留守兵营，无基地无兵营的黑铁要塞（2跳）可直接招募步兵 E1（兵营范围内即可招募）")
	check(not Warzone.can_recruit_at_base("east_bastion", "MTNK").ok, "仅有兵营覆盖无车厂/MCV 覆盖时，黑铁要塞禁止招募灰熊坦克 MTNK")

	# 重新展开 MCV-3 补建战车工厂并打包迁走
	var s_redep := Warzone.state.duplicate(true)
	for m: Dictionary in s_redep.player_mcvs:
		if str(m.id) == "mcv_3":
			m.ap = 2
	Warzone.commit(s_redep)
	check(Warzone.deploy_mcv("mcv_3") and Warzone.build_facility("river_islet", "war_factory") and Warzone.pack_mcv("mcv_3"), "在河心沙洲建成战车工厂后再次打包迁走 MCV-3")
	var islet_facs := Rules.node_facilities(Warzone.state, "river_islet")
	check("war_factory" in islet_facs and "barracks" in islet_facs, "MCV-3 打包迁走后，战车工厂与兵营完整保留在河心沙洲原地")
	check(Warzone.can_recruit_at_base("river_islet", "MTNK").ok and Warzone.can_recruit_at_base("east_bastion", "MTNK").ok, "MCV 离开后，留守车厂节点及其 2 跳范围内无基地节点（east_bastion）均可直接招募灰熊坦克 MTNK（车厂范围内即可招募）")
	check(not Warzone.can_recruit_at_base("citadel_bridge", "MTNK").ok, "距留守车厂 3 跳的铁幕护城桥超出默认 2 跳生产范围，当前无法招募坦克")

	# 6. 验证无 MCV 留守车厂/兵营节点进入 RTS 防守战真实投影与战损回写
	var s_rts := Warzone.state.duplicate(true)
	s_rts.engagements = [{
		"id": "eng_fixed_wf_def", "kind": "defend_bridge", "node": "river_islet", "from_node": "river_islet",
		"legion_id": "legion_1", "enemy_ids": [str(s_rts.enemy_forces[0].id)], "supply_status": "rail",
		"fallback_node": "rail_hub", "has_base": false, "has_production": true, "has_mobile_mcv": false,
		"mobile_mcv_id": "", "rts_budget": 300, "title": "留守车厂防卫：河心沙洲",
		"resolved": false, "outcome": "", "summary": ""
	}]
	s_rts.phase = "engagements"
	Warzone.commit(s_rts)
	check(Warzone.launch_rts_battle("eng_fixed_wf_def", 300), "启动无 MCV 留守车厂节点的 RTS 防守战")
	var bscene = load("res://scenes/battle.tscn").instantiate()
	add_child(bscene)
	await get_tree().process_frame
	await get_tree().process_frame
	var bworld = bscene.battle
	var has_hq_b := false
	var wf_b = null
	var bar_b = null
	for b in bworld.buildings:
		if is_instance_valid(b) and not b.is_dead() and b.side == "ally":
			if str(b.building_id) == "GACNST":
				has_hq_b = true
			elif str(b.special.get(Rules.PROJECTED_FAC_TAG, "")) == "war_factory":
				wf_b = b
			elif str(b.special.get(Rules.PROJECTED_FAC_TAG, "")) == "barracks":
				bar_b = b
	check(not has_hq_b and wf_b != null and bar_b != null, "无 MCV 留守节点进入 RTS：0 建造厂，真实投影留守战车工厂 GAWEAP 与兵营 GAPILE")
	wf_b._dead = true
	wf_b.hp = 0.0
	Warzone.settle_rts_battle(bworld, "victory")
	bscene.queue_free()
	BattleRequest.reset()
	await get_tree().process_frame
	var after_islet := Rules.node_facilities(Warzone.state, "river_islet")
	check(not ("war_factory" in after_islet) and ("barracks" in after_islet), "RTS 中被毁的留守战车工厂精确回写移除，幸存兵营保留")

	# 恢复河心沙洲战车工厂，并将 mcv_1 打包以验证科技树升级生产范围（2→3→4 跳）与 MCV 范围（1→2→3 跳）
	var s_wf_back := Warzone.state.duplicate(true)
	s_wf_back.nodes.river_islet.facilities = ["barracks", "war_factory"]
	s_wf_back.nodes.north_depot.base_kind = ""
	s_wf_back.nodes.north_depot.mcv_id = ""
	for m: Dictionary in s_wf_back.player_mcvs:
		if str(m.id) == "mcv_1":
			m.deployed = false
	Warzone.commit(s_wf_back)
	check(not Warzone.can_build_defense("iron_bridge", "north", "GAPILL").ok and not Warzone.can_build_facility("iron_bridge", "power_plant").ok, "MCV-1 打包后，铁河大桥（距 west_hq 2 跳）重新超出 1 跳 MCV 范围")

	# 7. 验证全部 UI 入口：MCV 指挥坞直接招募军队、非基地覆盖节点悬浮栏显示建厂/招募、超范围节点一键跳科技树升级范围！
	var ui = load("res://scenes/warzone.tscn").instantiate()
	add_child(ui)
	await get_tree().process_frame
	# 7a) 选中无基地但处于车厂/兵营 2 跳范围内的节点 east_bastion：悬浮栏直接有「招募军队」与「科技树升级范围」
	ui.selected_node = "east_bastion"
	ui.show_recruit_popup = false
	ui.show_build_popup = false
	ui.show_tech_tree_popup = false
	ui._rebuild()
	await get_tree().process_frame
	var rad_rec_btn: Button = ui.find_child("RadialRecruitBtn", true, false)
	var rad_upg_btn: Button = ui.find_child("RadialUpgradeRangeBtn", true, false)
	check(rad_rec_btn != null, "处于车厂/兵营范围内的无基地节点（east_bastion）悬浮栏直接提供「招募军队」入口")
	check(rad_upg_btn != null, "超出 MCV 建厂范围的节点悬浮栏直接提供「科技树升级范围」快捷入口")

	# 7b) 选中 MCV 1 跳范围内的无基地节点 west_mine：悬浮栏直接提供「基地建设」入口
	ui.selected_node = "west_mine"
	ui._rebuild()
	await get_tree().process_frame
	check(ui.find_child("RadialBuildBtn", true, false) != null, "处于 MCV 1 跳范围内的无基地节点（west_mine）悬浮栏直接提供「基地建设」入口")

	# 7c) 展开 MCV-1 后选中 MCV-1：底部 MCV 指挥坞提供「招募军队」与「科技树升级范围」按钮
	check(Warzone.deploy_mcv("mcv_1"), "重新展开 MCV-1 验证底部 MCV 指挥坞造兵入口")
	ui.selected_actor_kind = "mcv"
	ui.selected_actor_id = "mcv_1"
	ui.selected_node = "north_depot"
	ui._rebuild()
	await get_tree().process_frame
	var mcv_rec_btn: Button = ui.find_child("McvDockRecruitBtn", true, false)
	var mcv_upg_btn: Button = ui.find_child("McvDockUpgradeRangeBtn", true, false)
	check(mcv_rec_btn != null and mcv_upg_btn != null, "底部 MCV 指挥坞提供「招募军队」与「科技树升级范围」按钮")
	if mcv_rec_btn != null:
		mcv_rec_btn.pressed.emit()
		await get_tree().process_frame
		check(ui.show_recruit_popup and ui.find_child("RecruitPopupNewLegionBtn", true, false) != null, "点击 MCV 指挥坞「招募军队」成功打开招募浮窗并支持一键组建新军团")
	var upg_btn: Button = ui.find_child("UpgradeRangeTechBtn", true, false)
	check(upg_btn != null, "招募浮窗顶部提供一键「科技树升级生产范围」按钮")
	if upg_btn != null:
		upg_btn.pressed.emit()
		await get_tree().process_frame
		check(ui.show_tech_tree_popup and ui.tech_tree_branch == "industry" and ui.find_child("WarzoneTechTreePopup", true, false) != null, "点击按钮直接打开「军工与基地」科技树弹窗")
	ui.queue_free()
	await get_tree().process_frame

	# 打包回 MCV-1，让 iron_bridge 回到距 west_hq 2 跳测试科技树升级
	var s_pack_m1 := Warzone.state.duplicate(true)
	s_pack_m1.nodes.north_depot.base_kind = ""
	s_pack_m1.nodes.north_depot.mcv_id = ""
	for m: Dictionary in s_pack_m1.player_mcvs:
		if str(m.id) == "mcv_1":
			m.deployed = false
	Warzone.commit(s_pack_m1)

	# 8. 研究 T2「远程生产中继 I」：生产范围 2→3 跳，MCV 范围 1→2 跳！
	MetaProgress.grant("credits", 3000.0)
	MetaProgress.grant("cores", 300.0)
	check(MetaProgress.buy_warzone_tech("ind_fac_cost") and MetaProgress.buy_warzone_tech("ind_tech_reach"), "研究科技树「远程生产中继 I」升级生产与 MCV 范围")
	check(Rules.production_range("war_factory") == 3 and Rules.production_range("barracks") == 3 and Rules.mcv_range() == 2, "升级后：车厂/兵营生产范围升至 3 跳，MCV 范围升至 2 跳")
	check(Warzone.can_recruit_at_base("citadel_bridge", "MTNK").ok, "升级至 3 跳生产范围后，距河心沙洲 3 跳的铁幕护城桥立即允许招募灰熊坦克 MTNK！")
	check(Warzone.can_build_defense("iron_bridge", "north", "GAPILL").ok and Warzone.can_build_facility("iron_bridge", "power_plant").ok, "升级至 2 跳 MCV 范围后，距总指挥部 2 跳的铁河大桥立即允许布防与建造设施！")

	# 继续研究 T4「前沿基地集群」：生产范围 3→4 跳，MCV 范围 2→3 跳，MCV 上限 6→8 辆！
	check(MetaProgress.buy_warzone_tech("ind_def_cost") and MetaProgress.buy_warzone_tech("ind_mcv_cap"), "研究科技树「前沿基地集群」二次升级生产范围与 MCV 上限")
	check(Rules.production_range("war_factory") == 4 and Rules.mcv_range() == 3 and Rules.max_mcvs() == 8, "满级军工科技生效：车厂/兵营生产范围达 4 跳、MCV 范围达 3 跳、MCV 保有上限达 8 辆")
	check(Warzone.can_recruit_at_base("east_hq", "MTNK").ok, "升级至 4 跳生产范围后，距河心沙洲 4 跳的东岸总司令部同样进入车厂生产覆盖并可招募坦克！")
	check(Warzone.can_build_new_mcv("west_hq").ok and Warzone.build_new_mcv("west_hq"), "上限升至 8 辆后立即成功生产第 7 辆 MCV")

	# 9. 验证造船厂独立建造范围（默认 2 跳 → 科技升级 4 跳 → 干船坞改造 5 跳）+ 霜港全局作战实验室跨 8 跳解锁远端船厂造航母！
	check(Warzone.build_facility("west_hq", "tech_lab"), "在霜港总指挥部建成作战实验室（验证科技全局覆盖）")
	var s_sy := Warzone.state.duplicate(true)
	s_sy.nodes.river_islet.facilities = ["barracks", "war_factory", "shipyard"]
	Warzone.commit(s_sy)
	check(Rules.production_range("shipyard") == 4, "满级军工科技下，造船厂建造范围同步升至 4 跳")
	check(Warzone.can_recruit_at_base("east_hq", "DEST").ok and Warzone.can_recruit_at_base("east_hq", "CARRIER").ok, "河心沙洲留守船厂 4 跳覆盖东岸司令部，且霜港作战实验室全局生效，可直接招募驱逐舰与航母！")
	check(Warzone.recruit_at_base("east_hq", "DEST"), "实测在留守船厂 4 跳覆盖范围内成功招募 1 编队驱逐舰 DEST")
	check(MetaProgress.buy_warzone_building_mod("sy_drydock"), "解锁并装配造船厂「远洋联合干船坞」改装")
	check(Rules.production_range("shipyard") == 5, "装配「远洋联合干船坞」后造船厂建造范围额外 +1 跳（4 → 5 跳）")

	# 10. 验证手动拆除设施（sell_facility）按 70% 返还
	var funds_pre_sell := int(Warzone.state.funds)
	check(Warzone.sell_facility("river_islet", "barracks"), "手动拆除河心沙洲留守兵营（70% 返还）")
	check(int(Warzone.state.funds) == funds_pre_sell + int(round(220.0 * 0.70)), "拆除兵营精确返还 70% 资金（+$154）")

	print("=== MCV 范围/MCV 造军队/车厂兵营船厂范围/全局科技/科技树升级回归汇总：%d / %d 通过，%d 失败 ===" % [checks - failed, checks, failed])
	get_tree().quit(0 if failed == 0 else 1)
