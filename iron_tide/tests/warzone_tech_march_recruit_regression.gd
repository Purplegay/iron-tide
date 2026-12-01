extends Node
## 无头回归测试：验证「战区指挥」三项核心战略升级：
## 1) 40 节点战区科技树（20 数值型消耗军需券 + 20 性质型消耗战略点/核心、前置依赖、持久化、UI 展示与实战生效）
## 2) 招募军队不能直接出现在前线，必须由己方基地出厂集结为增援纵队沿路行军，抵达同点后一键 0 AP 合编
## 3) 单纯安全行军默认可跨 2 个格子，遇敌进攻需相邻 1 格；科技树可扩展至 3 格 / 4 格（增援 5 格）

const WorldMap = preload("res://scripts/warzone/world_map.gd")
const Rules = preload("res://scripts/warzone/rules.gd")
const TechTree = preload("res://scripts/warzone/tech_tree.gd")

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
	print("=== 开始验证 SLG 40 节点科技树 / 基地出兵行军 / 跨格单纯行军回归 ===")
	MetaProgress.reset_save()
	Warzone.reset_campaign()
	GM.cmd_set_warzone_slg_unlocked(true)

	# 1. 验证 40 节点科技树配置完整性与双货币严格分工
	var nodes := TechTree.all_nodes()
	check(nodes.size() == 40, "战区科技树精准包含 40 个科技节点（实际 %d）" % nodes.size())
	var id_set: Dictionary = {}
	var branch_counts := {}
	var stat_cnt := 0
	var trait_cnt := 0
	var currency_rule_ok := true
	var req_valid := true
	for row: Dictionary in nodes:
		var tid := str(row.id)
		id_set[tid] = true
		var b := str(row.branch)
		branch_counts[b] = int(branch_counts.get(b, 0)) + 1
		if str(row.kind) == "stat":
			stat_cnt += 1
			if str(row.currency) != "credits":
				currency_rule_ok = false
		elif str(row.kind) == "trait":
			trait_cnt += 1
			if str(row.currency) != "cores":
				currency_rule_ok = false
		else:
			currency_rule_ok = false
	for row: Dictionary in nodes:
		for rq in row.get("requires", []):
			if not id_set.has(str(rq)):
				req_valid = false
	check(id_set.size() == 40 and req_valid, "40 个科技节点 ID 全唯一且全部前置依赖合法")
	check(int(branch_counts.get("mobility", 0)) == 10 and int(branch_counts.get("economy", 0)) == 10 and int(branch_counts.get("industry", 0)) == 10 and int(branch_counts.get("combat", 0)) == 10, "四大战略分支各含 10 个科技节点")
	check(currency_rule_ok and stat_cnt == 20 and trait_cnt == 20, "严格落实双货币规则：20 个数值科技全用军需券（credits）、20 个性质科技全用战略点（cores）")

	# 2. 验证默认跨 2 格单纯安全行军 + 禁止跨 2 格直接开战 + MCV 跨 2 格行军
	check(Warzone.start_new(WorldMap.FACTION_ALLIED, 20261130), "初始化卡斯蒂尔战区")
	check(Rules.march_range("legion", false) == 2 and Rules.march_range("mcv", false) == 2, "无科技时军团与 MCV 单纯安全行军默认上限均为 2 格")

	# legion_2 开局在 west_hq，路径 west_hq -> north_depot -> iron_bridge 正好 2 格且全己方安全
	var chk_2hop := Warzone.can_move_legion("legion_2", "iron_bridge")
	check(chk_2hop.ok and int(chk_2hop.get("hops", 0)) == 2 and not bool(chk_2hop.get("is_combat", true)), "第二机动师从霜港总指挥部（west_hq）可直接跨 2 格安全行军至铁河大桥（iron_bridge）")
	# 试图从 north_depot 隔 2 格（经 iron_bridge）进攻敌占 rail_hub 应被拦截
	var chk_far_attack := Warzone.can_move_legion("legion_2", "rail_hub")
	check(not chk_far_attack.ok, "禁止跨格隔空发起战斗（必须抵近相邻 1 格进攻敌军）")
	# 实测执行 2 格行军
	var ap_before := int(Warzone.get_legion("legion_2").ap)
	check(Warzone.move_or_attack_legion("legion_2", "iron_bridge"), "第二机动师消耗 1 AP 一步跨 2 格抵达铁河大桥")
	check(str(Warzone.get_legion("legion_2").node) == "iron_bridge" and int(Warzone.get_legion("legion_2").ap) == ap_before - 1, "跨 2 格行军仅消耗 1 AP 且位置准确更新")

	# 验证 MCV 单纯行军也能跨 2 格（mcv_1 在 north_depot -> west_hq -> south_ford 正好 2 格全己方安全）
	var chk_mcv_2 := Warzone.can_move_mcv("mcv_1", "south_ford")
	check(chk_mcv_2.ok and int(chk_mcv_2.get("hops", 0)) == 2, "机动 MCV 同样支持默认跨 2 格单纯安全行军（north_depot -> west_hq -> south_ford）")
	check(Warzone.move_mcv("mcv_1", "south_ford") and str(Warzone.get_mcv("mcv_1").node) == "south_ford", "机动 MCV 一步跨 2 格安全抵达黑水渡口")

	# 3. 验证核心规则：「车厂/兵营范围内可直接招募，超出范围的深前线军团不能空降，必须从覆盖区出厂增援纵队行军并 0 AP 合编」
	Warzone.start_new(WorldMap.FACTION_ALLIED, 20261130)
	# 将 rail_hub（距 west_hq 3 跳，超出默认 2 跳车厂/兵营范围）设为己方安全点并前推 legion_1 至此
	var s_far := Warzone.state.duplicate(true)
	s_far.nodes.rail_hub.owner = "ally"
	s_far.nodes.rail_hub.explored = true
	for ef: Dictionary in s_far.enemy_forces:
		if str(ef.node) == "rail_hub":
			ef.units = []
	for lg: Dictionary in s_far.player_legions:
		if str(lg.id) == "legion_1":
			lg.node = "rail_hub"
	Warzone.commit(s_far)
	var leg1_before: int = Warzone.get_legion("legion_1").units.size()
	var chk_front_rec := Warzone.can_recruit_unit("legion_1", "MTNK")
	var spawn_hub := str(chk_front_rec.get("spawn_base", ""))
	check(chk_front_rec.ok and not spawn_hub.is_empty() and spawn_hub != "rail_hub" and bool(chk_front_rec.get("spawn_as_reinforcement", false)), "超出车厂 2 跳范围的深前线军团（legion_1@rail_hub）招募时绝不空降，指向最近生产覆盖点出厂增援（%s）" % spawn_hub)
	check(Warzone.recruit_unit("legion_1", "MTNK"), "为深前线第一装甲集群从最近覆盖点征召 1 编队灰熊坦克")
	check(Warzone.get_legion("legion_1").units.size() == leg1_before, "新招募单位绝不空降到深前线 legion_1（仍保持 %d 编队）" % leg1_before)
	var convoy_id := Warzone.last_recruited_legion_id
	var convoy := Warzone.get_legion(convoy_id)
	check(not convoy.is_empty() and bool(convoy.get("is_reinforcement", false)) and str(convoy.node) == spawn_hub and convoy.units.size() == 1, "新兵在最近覆盖点 %s 集结为独立可动「基地增援纵队」（%s）" % [spawn_hub, convoy_id])

	# 再招 1 队大兵自动并入同一增援纵队，不刷屏拆队
	check(Warzone.recruit_unit("legion_1", "E1"), "同点再招 1 编队大兵")
	convoy = Warzone.get_legion(convoy_id)
	check(convoy.units.size() == 2 and Warzone.get_legion("legion_1").units.size() == leg1_before, "同点连招自动汇入同一增援纵队（现 2 编队），深前线军团仍未凭空加兵")

	# 同节点合编在未抵达前应被拦截
	check(not Warzone.can_merge_legions(convoy_id, "legion_1").ok, "增援纵队尚未行军抵达前线节点时禁止合编")
	# 增援纵队从出厂点行军抵达深前线 rail_hub！
	check(Warzone.move_or_attack_legion(convoy_id, "rail_hub"), "增援纵队从 %s 行军开赴前线 rail_hub" % spawn_hub)
	check(str(Warzone.get_legion(convoy_id).node) == "rail_hub", "增援纵队成功抵达前线红松铁路枢纽")
	# 抵达同点后一键 0 AP 合编并入 legion_1
	check(Warzone.can_merge_legions(convoy_id, "legion_1").ok, "增援纵队抵达同节点后开放一键合编")
	check(Warzone.merge_legions(convoy_id, "legion_1"), "执行 0 AP 汇合整编将增援并入第一装甲集群")
	check(Warzone.get_legion("legion_1").units.size() == leg1_before + 2 and Warzone.get_legion(convoy_id).is_empty(), "合编后前线第一装甲集群增至 %d 编队，且空增援纵队自动清理" % (leg1_before + 2))

	# 驻扎在基地内部的军团（legion_2@west_hq）招募直接由基地出厂入编
	var leg2_before: int = Warzone.get_legion("legion_2").units.size()
	check(Warzone.recruit_unit("legion_2", "E1") and Warzone.get_legion("legion_2").units.size() == leg2_before + 1, "本身驻扎在己方基地的军团（legion_2@west_hq）征兵直接由本基地出厂入编")

	# 4. 验证科技树购买、前置拦截、双货币扣费、存档持久化与 UI 渲染
	check(not MetaProgress.can_buy_warzone_tech("mob_march_3"), "未解前置 mob_fuel_1 时禁止研究强行军纵队 mob_march_3")
	MetaProgress.grant("credits", 3000.0)
	MetaProgress.grant("cores", 300.0)
	var cr_before := MetaProgress.balance("credits")
	var co_before := MetaProgress.balance("cores")
	check(MetaProgress.buy_warzone_tech("mob_fuel_1"), "消耗 120 军需券研究数值科技「高辛烷野战燃油」")
	check(is_equal_approx(MetaProgress.balance("credits"), cr_before - 120.0) and is_equal_approx(MetaProgress.balance("cores"), co_before), "数值科技精确仅扣除军需券（不扣战略点）")
	check(MetaProgress.buy_warzone_tech("mob_march_3"), "消耗 15 战略点研究性质科技「强行军纵队」（跨格行军 2 -> 3 格）")
	check(is_equal_approx(MetaProgress.balance("cores"), co_before - 15.0), "性质科技精确仅扣除战略点（cores）")
	check(Rules.march_range("legion", false) == 3, "解锁「强行军纵队」后军团单纯安全行军上限立刻提升至 3 格")

	# 测试真正跨 3 格行军（将 rail_hub 设为己方已清敌节点，legion_2 从 west_hq -> north_depot -> iron_bridge -> rail_hub 正好 3 格！）
	var s3 := Warzone.state.duplicate(true)
	s3.nodes.rail_hub.owner = "ally"
	for ef: Dictionary in s3.enemy_forces:
		if str(ef.node) == "rail_hub":
			ef.units = []
	Warzone.commit(s3)
	var chk_3hop := Warzone.can_move_legion("legion_2", "rail_hub")
	check(chk_3hop.ok and int(chk_3hop.get("hops", 0)) == 3, "解锁强行军科技后，legion_2 可从 west_hq 一步跨 3 格直达红松铁路枢纽")
	check(Warzone.move_or_attack_legion("legion_2", "rail_hub") and str(Warzone.get_legion("legion_2").node) == "rail_hub", "实测一步跨 3 格单纯安全行军成功抵达 rail_hub")

	# 继续解锁 4 格行军（mob_convoy_1 + mob_forced_ap + mob_march_4）与多分支代表科技
	check(MetaProgress.buy_warzone_tech("mob_convoy_1") and MetaProgress.buy_warzone_tech("mob_forced_ap") and MetaProgress.buy_warzone_tech("mob_march_4"), "顺序解锁机动分支直达 T5「闪电战公路直达」")
	check(Rules.march_range("legion", false) == 4 and Rules.march_range("legion", true) == 5 and Rules.legion_max_ap(false) == 3, "满机动科技生效：主力单次跨 4 格、基地增援跨 5 格、军团 AP 升至 3")

	# 验证经济/军工/实战科技：税收 +12%、老兵出厂、展开自带兵营、0 AP 展开、攻击+8%/生命+10%/老兵光环入 RTS
	var tax_before := int(Warzone.income_info().get("territory_funds", 0))
	check(MetaProgress.buy_warzone_tech("eco_tax_1"), "解锁「战区税务统筹」（领地税 +12%）")
	check(int(Warzone.income_info().get("territory_funds", 0)) > tax_before, "税务科技立即提升战区每回合领地税收（%d -> %d）" % [tax_before, int(Warzone.income_info().get("territory_funds", 0))])

	check(MetaProgress.buy_warzone_tech("mob_mcv_wheels") and MetaProgress.buy_warzone_tech("mob_mcv_march"), "解锁 MCV「液压快展底盘」（0 AP 展开）")
	check(MetaProgress.buy_warzone_tech("ind_fac_cost") and MetaProgress.buy_warzone_tech("ind_tech_reach") and MetaProgress.buy_warzone_tech("ind_def_cost") and MetaProgress.buy_warzone_tech("ind_mcv_cap") and MetaProgress.buy_warzone_tech("ind_vet_recruit"), "解锁军工分支至「士官精锐训练营」（基地出厂即 1 级老兵）")
	check(MetaProgress.buy_warzone_tech("cmb_atk_1") and MetaProgress.buy_warzone_tech("cmb_hp_1"), "解锁实战科技「穿甲弹药（攻+8%）」与「反应装甲（血+10%）」")

	# 重载 MetaProgress 存档验证战区科技持久保存
	var tech_cnt_saved := MetaProgress.warzone_techs.size()
	MetaProgress.warzone_techs = []
	MetaProgress.load_save()
	check(MetaProgress.warzone_techs.size() == tech_cnt_saved and MetaProgress.has_warzone_tech("mob_march_4"), "战区科技树经 iron_tide_meta.json 重载后完整持久保留（%d 项）" % MetaProgress.warzone_techs.size())

	# 验证基地新出厂老兵军衔 & 新展开 MCV 0 AP 且自带前线兵营
	check(Warzone.recruit_at_base("west_hq", "MTNK"), "士官训练营生效后从 west_hq 基地出厂新兵")
	var vet_convoy := Warzone.get_legion(Warzone.last_recruited_legion_id)
	check(not vet_convoy.is_empty() and int(vet_convoy.units[vet_convoy.units.size() - 1].rank) == 1, "解锁「士官精锐训练营」后，基地新招募单位直接带 1 级老兵军衔")
	var mcv_ap_before := int(Warzone.get_mcv("mcv_1").ap)
	check(Warzone.deploy_mcv("mcv_1"), "在北站展开 MCV-1 验证 0 AP 展开与自带兵营")
	check(int(Warzone.get_mcv("mcv_1").ap) == mcv_ap_before and "barracks" in Rules.node_facilities(Warzone.state, "north_depot"), "「液压快展底盘 + 前沿基地集群」生效：0 AP 展开且新基地自带前线兵营")

	# 验证实战科技（攻+8% / 血+10%）真实投影进 RTS 战场单位属性！
	var s_rts := Warzone.state.duplicate(true)
	s_rts.engagements = [{
		"id": "eng_tech_rts", "kind": "assault", "node": "north_airfield", "from_node": "iron_bridge",
		"legion_id": "legion_1", "enemy_ids": ["e_raider"], "supply_status": "rail",
		"fallback_node": "iron_bridge", "has_base": false, "has_mobile_mcv": false, "mobile_mcv_id": "",
		"rts_budget": 0, "title": "科技实战校验：鹰巢前线机场", "resolved": false, "outcome": "", "summary": ""
	}]
	s_rts.phase = "engagements"
	Warzone.commit(s_rts)
	check(Warzone.launch_rts_battle("eng_tech_rts", 0), "启动 RTS 战场校验科技树实战属性加成")
	var bscene = load("res://scenes/battle.tscn").instantiate()
	add_child(bscene)
	await get_tree().process_frame
	await get_tree().process_frame
	var bworld = bscene.battle
	var brt = bscene.warzone_runtime
	var ally_u = brt.alive_member_units()[0]
	var base_hp := float(GameData.get_unit(str(ally_u.unit_id)).get("hp", 300.0))
	check(ally_u.bonuses.attack_bonus >= 1.079 and ally_u.max_hp >= base_hp * 1.09, "战区科技树攻击(+8%%)与最大生命(+10%%)真实生效于 RTS 战场单位（atk=%.2f, max_hp=%.1f/%.1f）" % [ally_u.bonuses.attack_bonus, ally_u.max_hp, base_hp])
	brt.finish("evacuated")
	await get_tree().process_frame
	bscene.queue_free()
	BattleRequest.reset()
	await get_tree().process_frame

	# 5. 验证 40 节点科技树弹窗 UI 与 4 分支切换正常渲染
	var wz_ui = load("res://scenes/warzone.tscn").instantiate()
	add_child(wz_ui)
	await get_tree().process_frame
	var tech_btn: Button = wz_ui.find_child("WarzoneTechTreeBtn", true, false)
	check(tech_btn != null and tech_btn.text.contains("/40"), "顶栏挂载醒目「战略科技树 (X/40)」入口按钮")
	tech_btn.pressed.emit()
	await get_tree().process_frame
	var popup: Node = wz_ui.find_child("WarzoneTechTreePopup", true, false)
	check(popup != null, "点击顶栏按钮成功打开 40 节点战区科技树浮窗")
	var tab_eco: Button = wz_ui.find_child("TechBranchTab_economy", true, false)
	check(tab_eco != null and wz_ui.find_child("TechNodeCard_mob_march_3", true, false) != null, "科技树浮窗正常渲染机动分支卡片与经济分支切页")
	tab_eco.pressed.emit()
	await get_tree().process_frame
	check(wz_ui.find_child("TechNodeCard_eco_rail_hub", true, false) != null, "切换至经济分支后正常渲染对应 10 项科技卡片")
	check(wz_ui._handle_escape_action() and not wz_ui.show_tech_tree_popup, "按 Esc 可正常关闭战区科技树浮窗")
	wz_ui.queue_free()
	await get_tree().process_frame

	Warzone.reset_campaign()
	MetaProgress.reset_save()
	print("=== 专项回归结束：通过 %d / %d，失败 %d ===" % [checks - failed, checks, failed])
	get_tree().quit(0 if failed == 0 else 1)
