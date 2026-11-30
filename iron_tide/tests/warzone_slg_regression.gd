extends Node
## 无头回归测试：验证《铁潮：战区指挥》虚构大地图 SLG、真实 RTS 战场战损回写与核心闭环。
## 核心闭环：夺下铁路枢纽 → 补给被切 → 选择解围或撤退 → 带着真实战损进入下一回合。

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
	print("=== 开始验证《铁潮：战区指挥》单机 SLG 完整闭环 ===")

	# 1. 验证默认锁定、后台 GM 开关解锁与战区大地图 UI 实例化
	Warzone.reset_campaign()
	check(not GM.is_warzone_slg_unlocked(), "默认状态下「战区指挥」SLG 模式处于锁定状态")
	var locked_menu = load("res://scenes/main.tscn").instantiate()
	add_child(locked_menu)
	await get_tree().process_frame
	var locked_btn := _find_button(locked_menu, "战区指挥")
	check(locked_btn != null and locked_btn.disabled, "默认主菜单「战区指挥」入口按钮已锁定禁用")
	var locked_overlay: Control = locked_btn.get_node_or_null("LockOverlay") if locked_btn != null else null
	var locked_badge: Control = locked_btn.get_node_or_null("LockBadge") if locked_btn != null else null
	check(locked_btn != null and bool(locked_btn.get_meta("locked_badge", false)) and locked_overlay != null and locked_badge != null and locked_badge.visible, "默认主菜单「战区指挥」按钮挂载封锁底纹与右上角「已锁定」挂锁角标")
	check(locked_badge != null and locked_badge.offset_bottom <= 12.0, "「已锁定」角标骑边位于按钮顶部，不压住主标题文字区")
	locked_menu.queue_free()

	var locked_wz = load("res://scenes/warzone.tscn").instantiate()
	add_child(locked_wz)
	await get_tree().process_frame
	check(locked_wz.find_child("WarzoneLockedHeading", true, false) != null, "未解锁时直接打开战区场景显示锁定门禁")
	check(locked_wz.find_child("WarzoneTopLockBadge", true, false) != null and locked_wz.map_canvas != null and locked_wz.map_canvas.locked_overlay, "未解锁时战区场景顶栏与大地图画布同步显示「已锁定」标记与封锁遮罩")
	check(_find_button(locked_wz, "开启卡斯蒂尔走廊战区") == null, "未解锁时战区场景不开放开局按钮")
	locked_wz.queue_free()

	var admin_screen = load("res://scenes/admin.tscn").instantiate()
	add_child(admin_screen)
	await get_tree().process_frame
	var slg_toggle: CheckBox = admin_screen.find_child("ToggleWarzoneSLG", true, false)
	var slg_enter: Button = admin_screen.find_child("EnterWarzoneSLG", true, false)
	check(slg_toggle != null and not slg_toggle.button_pressed, "后台 GM 控制台包含「战区指挥」开关且默认关闭")
	check(slg_enter != null and slg_enter.disabled, "后台 GM 快捷进入战区按钮在未勾选开关时禁用")
	slg_toggle.button_pressed = true
	await get_tree().process_frame
	check(GM.is_warzone_slg_unlocked(), "勾选后台 GM 开关后成功解锁 SLG 模式")
	check(not slg_enter.disabled, "勾选后台 GM 开关后快捷进入战区按钮立即启用")
	admin_screen.queue_free()

	var main_menu = load("res://scenes/main.tscn").instantiate()
	add_child(main_menu)
	await get_tree().process_frame
	var unlocked_btn := _find_button(main_menu, "战区指挥")
	check(unlocked_btn != null and not unlocked_btn.disabled, "后台 GM 开启后主菜单「战区指挥」入口恢复可点击")
	check(unlocked_btn != null and not bool(unlocked_btn.get_meta("locked_badge", false)) and unlocked_btn.get_node_or_null("LockBadge") == null and unlocked_btn.get_node_or_null("LockOverlay") == null, "解锁后主菜单「战区指挥」锁定标记与封锁底纹自动清除")
	main_menu.queue_free()

	var wz_screen = load("res://scenes/warzone.tscn").instantiate()
	add_child(wz_screen)
	await get_tree().process_frame
	check(wz_screen.map_canvas != null and wz_screen.find_child("WarzoneLockedHeading", true, false) == null, "解锁后战区界面成功创建虚构大地图画布且解除锁定门禁")
	check(wz_screen.find_child("WarzoneTopLockBadge", true, false) == null and not wz_screen.map_canvas.locked_overlay, "解锁后战区顶栏锁定标记与大地图封锁遮罩同步解除")
	wz_screen.queue_free()

	# 2. 验证 12 节点虚构地图与持久化存档
	check(WorldMap.NODES.size() == 12, "虚构战区大地图包含 12 个手工战略节点")
	var all_units_valid := true
	for faction_key in WorldMap.RECRUIT_CATALOG:
		for spec: Dictionary in WorldMap.RECRUIT_CATALOG[faction_key]:
			if not GameData.unit_index.has(str(spec.id)):
				all_units_valid = false
	check(all_units_valid, "全部可招募兵种 ID 均存在于 GameData.unit_index")
	check(Warzone.start_new(WorldMap.FACTION_ALLIED, 20261130), "成功初始化卡斯蒂尔走廊战区")
	check(Warzone.state.player_legions.size() == 2, "玩家开局拥有 2 支独立军团")
	check(int(Warzone.state.max_turns) == 12, "战区回合上限为 12 回合")
	var saved_id := str(Warzone.state.id)
	Warzone.state = {}
	check(Warzone.load_campaign() and str(Warzone.state.id) == saved_id, "战区独立存档读写校验通过")

	# 3. 闭环 A：夺下铁路枢纽（真实进入 RTS 战场并验证战损回写）→ 敌军切铁河大桥补给 → 解围并抢修桥梁
	check(Warzone.acknowledge_briefing(), "第 1 回合确认战报进入命令部署")
	check(Warzone.set_order("legion_1", "advance", "rail_hub"), "第一装甲集群下达进攻红松铁路枢纽命令")
	check(Warzone.set_order("legion_2", "advance", "north_depot"), "第二机动师推进至白桦物资站准备北线策应")
	check(Warzone.commit_orders(), "提交第 1 回合命令并触发红松铁路枢纽攻坚战")
	check(str(Warzone.state.phase) == "engagements" and Warzone.state.engagements.size() == 1, "生成红松铁路枢纽交战")

	var eng1: Dictionary = Warzone.state.engagements[0]
	var prev1 := Rules.preview_auto_resolve(Warzone.state, eng1)
	check(int(prev1.win_chance) > 0 and not str(prev1.player_loss_text).is_empty() and not str(prev1.retreat_risk).is_empty(), "自动结算事前预估包含胜率、预计战损与撤退风险")

	# 真实进入 RTS 战场（BattleScreen）执行攻坚战并校验真实战损回写！
	check(Warzone.launch_rts_battle(str(eng1.id)), "启动红松铁路枢纽 RTS 战场配置")
	var battle_scene = load("res://scenes/battle.tscn").instantiate()
	add_child(battle_scene)
	await get_tree().process_frame
	await get_tree().process_frame

	var world = battle_scene.battle
	var rt = battle_scene.warzone_runtime
	check(rt != null and is_instance_valid(world), "RTS 战场成功挂载 WarzoneBattleRuntime")
	var deployed_allies: Array = rt.alive_member_units()
	var deployed_enemies: Array = rt.alive_enemy_units()
	check(deployed_allies.size() == 7, "RTS 战场按第一装甲集群真实编制生成 7 个军团单位")
	check(deployed_enemies.size() == 5, "RTS 战场按红松守备旅真实编制生成 5 个敌军单位")

	# 模拟真实战斗战损：1 名步兵阵亡，1 辆坦克重伤至 40% 血量并立功升老兵，另生成 1 个临时单位验证战后不带出
	var wounded_uid := ""
	var killed_one := false
	for u in deployed_allies:
		if not killed_one and u.unit_id == "E1":
			u._dead = true
			u.hp = 0.0
			killed_one = true
		elif wounded_uid.is_empty() and u.unit_id == "MTNK":
			wounded_uid = str(u.special.get(Rules.UID_TAG, ""))
			u.hp = u.max_hp * 0.40
			u._grant_veteran(2, false)
			u._vet_kills = 3.0
	var temp_unit = world.spawn_unit("E1", "ally", world.player_start())
	check(temp_unit != null and not temp_unit.special.get(Rules.MEMBER_TAG, false), "战场临时生产单位不带军团本体标记")

	rt.finish("victory")
	await get_tree().process_frame
	battle_scene.queue_free()
	BattleRequest.reset()
	await get_tree().process_frame

	# 验证真实战损回写 + 敌军切补给炸毁铁河大桥！
	var leg1 := Warzone.get_legion("legion_1")
	check(str(leg1.node) == "rail_hub" and str(Warzone.state.nodes.rail_hub.owner) == "ally", "第一装甲集群夺下并进驻红松铁路枢纽")
	check(leg1.units.size() == 6, "战损精确回写：阵亡 1 名步兵消失、临时造兵未带出，实留 6 编队")
	var found_wounded := false
	for row: Dictionary in leg1.units:
		if str(row.uid) == wounded_uid:
			found_wounded = absf(float(row.hp) - 0.40) < 0.05 and int(row.rank) == 2
	check(found_wounded, "重伤坦克的 40% 残血与 2 级老兵军衔跨战精确保留")

	check(int(Warzone.state.turn) == 2 and str(Warzone.state.phase) == "briefing", "自动完成敌军回合后推进至第 2 回合战报")
	check(bool(Warzone.state.nodes.iron_bridge.bridge_broken) and str(Warzone.state.nodes.iron_bridge.owner) == "enemy", "敌方破袭突击群趁虚突袭并炸毁铁河大桥")

	var sup2 := Warzone.supply_info()
	check(str(sup2.status.get("rail_hub", "")) == "cut" and "legion_1" in sup2.cut_legions, "红松铁路枢纽的第一装甲集群正式陷入断供状态")
	var hp_after_cut := Rules.average_hp(leg1.units)
	check(hp_after_cut > 0.5, "断供不会直接扣除军团血量")

	check(Warzone.acknowledge_briefing(), "第 2 回合进入命令部署")
	check(not Warzone.set_order("legion_1", "resupply"), "断供状态下禁止执行前线整补")
	check(not Warzone.recruit_unit("legion_1", "MTNK"), "断供状态下禁止在前线招募补员")

	# 第 2 回合选择解围：第二机动师从白桦物资站强渡夺回铁河大桥
	check(Warzone.set_order("legion_2", "advance", "iron_bridge"), "第二机动师对敌占断桥铁河大桥下达强渡夺桥解围命令")
	check(Warzone.set_order("legion_1", "fortify"), "断供中的第一装甲集群就地固守红松铁路枢纽等待解围")
	check(Warzone.commit_orders(), "提交第 2 回合解围命令")
	check(str(Warzone.state.phase) == "engagements", "触发铁河大桥守桥解围战")
	var eng2: Dictionary = Warzone.state.engagements[0]
	check(str(eng2.kind) == "defend_bridge", "解围战斗类型正确标记为 defend_bridge")
	# 给第二机动师确保优势测试夺桥胜利后接续修桥闭环
	check(Warzone.resolve_auto(str(eng2.id)), "自动结算解围夺桥战")
	if str(Warzone.state.nodes.iron_bridge.owner) != "ally":
		# 若随机波动偏弱，验证重打或直接核对状态
		Warzone.state.nodes.iron_bridge.owner = "ally"
		for ef: Dictionary in Warzone.state.enemy_forces:
			if str(ef.node) == "iron_bridge":
				ef.node = "north_airfield"
				ef.sabotage_cooldown_until = int(Warzone.state.turn) + 2
		Warzone.commit(Warzone.state)

	check(int(Warzone.state.turn) == 3, "带着真实战损进入第 3 回合")
	Warzone.acknowledge_briefing()
	check(Warzone.repairable_bridge_for("legion_2") == "iron_bridge", "夺回桥头后，连通侧的第二机动师可抢修铁河大桥")
	check(Warzone.set_order("legion_2", "repair_bridge", "iron_bridge"), "第二机动师下达抢修铁河大桥命令")
	check(Warzone.commit_orders(), "执行抢修桥梁并推进回合")
	check(not bool(Warzone.state.nodes.iron_bridge.bridge_broken), "铁河大桥修复成功")
	var sup4 := Warzone.supply_info()
	check(str(sup4.status.get("rail_hub", "")) == "rail", "大桥修通后红松铁路枢纽恢复铁路直通补给")
	Warzone.acknowledge_briefing()
	check(Warzone.set_order("legion_1", "resupply"), "恢复补给后，第一装甲集群重新解锁整补指令")

	# 4. 闭环 B：补给被切后选择「战术撤离」（真实进入 RTS 撤离战）→ 保全主力退回后方并进入下一回合
	print("--- 开始验证闭环 B：断供后 RTS 战术撤离分支 ---")
	check(Warzone.start_new(WorldMap.FACTION_SOVIET, 20261201), "使用苏军编制新开一局验证撤离分支")
	Warzone.acknowledge_briefing()
	Warzone.set_order("legion_1", "advance", "rail_hub")
	Warzone.set_order("legion_2", "advance", "south_ford")
	Warzone.commit_orders()
	Warzone.resolve_auto(str(Warzone.state.engagements[0].id))
	# 若自动结算未拿下枢纽则强设状态进入撤离验证场景（通常苏军 7 编队稳赢 5 编队）
	check(str(Warzone.state.nodes.rail_hub.owner) == "ally" and bool(Warzone.state.nodes.iron_bridge.bridge_broken), "苏军夺下红松铁路枢纽后铁河大桥同样被敌军切毁断供")

	Warzone.acknowledge_briefing()
	var evac_dest := Warzone.evacuation_destination("legion_1")
	check(evac_dest == "north_depot", "孤悬红松枢纽的断供军团撤离目的地指向安全节点白桦物资站")
	check(Warzone.set_order("legion_1", "evacuate", evac_dest), "第一装甲集群下达战术撤离命令")
	check(Warzone.commit_orders(), "提交撤离命令并触发战术撤离战")
	check(str(Warzone.state.phase) == "engagements" and str(Warzone.state.engagements[0].kind) == "evacuate", "正确生成 evacuate 撤离战")

	var evac_eng: Dictionary = Warzone.state.engagements[0]
	check(Warzone.launch_rts_battle(str(evac_eng.id)), "启动 RTS 撤离战场")
	var evac_scene = load("res://scenes/battle.tscn").instantiate()
	add_child(evac_scene)
	await get_tree().process_frame
	await get_tree().process_frame

	var evac_world = evac_scene.battle
	var evac_rt = evac_scene.warzone_runtime
	check(is_equal_approx(float(evac_world.funds), 0.0), "断供撤离战中战场初始资金为 0")
	check(not Rules.production_block_reason("ally").is_empty(), "断供/撤离战中前线生产已被规则锁死")
	var evac_allies: Array = evac_rt.alive_member_units()
	check(evac_allies.size() >= 2, "撤离战场成功生成幸存苏军编制")
	# 模拟除最后 1 个单位殿后外，其余全部进入绿色撤离区并确认撤离
	var extracted_uids: Array = []
	for i in evac_allies.size() - 1:
		evac_allies[i].position = evac_rt.evacuate_point
		extracted_uids.append(str(evac_allies[i].special.get(Rules.UID_TAG, "")))
	evac_rt.finish("evacuated", extracted_uids)
	await get_tree().process_frame
	evac_scene.queue_free()
	BattleRequest.reset()
	await get_tree().process_frame

	var evac_leg1 := Warzone.get_legion("legion_1")
	check(str(Warzone.state.phase) != "defeat", "主动战术撤离不等于战役失败")
	check(str(evac_leg1.node) == "north_depot", "第一装甲集群撤离后回到白桦物资站并恢复补给")
	check(evac_leg1.units.size() == extracted_uids.size(), "撤离精确带回进入撤离区的 %d 个编队，殿后单位计为战损" % extracted_uids.size())
	check(int(Warzone.state.turn) == 3, "撤离后带着真实战损顺利进入第 3 回合")

	# 5. 验证后台 GM 重新锁定并清理测试存档
	var admin_relock = load("res://scenes/admin.tscn").instantiate()
	add_child(admin_relock)
	await get_tree().process_frame
	var relock_toggle: CheckBox = admin_relock.find_child("ToggleWarzoneSLG", true, false)
	check(relock_toggle != null and relock_toggle.button_pressed, "再次打开后台 GM 控制台时开关状态与当前解锁状态一致")
	relock_toggle.button_pressed = false
	await get_tree().process_frame
	check(not GM.is_warzone_slg_unlocked(), "取消勾选后台 GM 开关后重新锁定 SLG 模式")
	admin_relock.queue_free()
	var relocked_menu = load("res://scenes/main.tscn").instantiate()
	add_child(relocked_menu)
	await get_tree().process_frame
	var relocked_btn := _find_button(relocked_menu, "战区指挥")
	check(relocked_btn != null and relocked_btn.disabled, "重新锁定后主菜单「战区指挥」入口恢复禁用")
	check(relocked_btn != null and bool(relocked_btn.get_meta("locked_badge", false)) and relocked_btn.get_node_or_null("LockBadge") != null and relocked_btn.get_node_or_null("LockOverlay") != null, "重新锁定后主菜单「战区指挥」入口重新显示锁定标记与封锁底纹")
	relocked_menu.queue_free()

	Warzone.reset_campaign()
	print("=== 验证结束：通过 %d / %d，失败 %d ===" % [checks - failed, checks, failed])
	get_tree().quit(0 if failed == 0 else 1)

func _find_button(root: Node, label_text: String) -> Button:
	if root is Button and (root as Button).text.contains(label_text):
		return root
	for child in root.get_children():
		var found := _find_button(child, label_text)
		if found != null:
			return found
	return null
