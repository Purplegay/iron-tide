extends Node
## 无头回归测试：《铁潮：战区指挥》V5 实时活沙盘 + 现场建造 + 严格纯黑幕（Shroud）

const WorldMap = preload("res://scripts/warzone/world_map.gd")
const Rules = preload("res://scripts/warzone/rules.gd")
const RealtimeSim = preload("res://scripts/warzone/realtime_sim.gd")
const WarzoneScene = preload("res://scenes/warzone.tscn")

var _passed := 0
var _failed := 0

func _check(cond: bool, msg: String) -> void:
	if cond:
		_passed += 1
		print("[PASS] %s" % msg)
	else:
		_failed += 1
		push_error("[FAIL] %s" % msg)
		print("[FAIL] %s" % msg)

func _ready() -> void:
	call_deferred("_run")

func _run() -> void:
	print("=== 开始 warzone_realtime_shroud_regression ===")
	Warzone.disable_realtime_autosave = true
	Warzone.reset_campaign()
	MetaProgress.warzone_techs = []
	MetaProgress.warzone_doctrine = "swarm"

	# 1) 开局默认实时活沙盘 + 严格纯黑幕验证
	_check(Warzone.start_new(WorldMap.FACTION_ALLIED, 20261201), "盟军开局启动成功")
	var s0 := Warzone.state
	_check(Warzone.is_realtime_mode(s0) and bool(s0.get("strict_shroud", false)), "新开局默认启用实时活沙盘与严格纯黑幕")
	var intel0 := Warzone.intel_info(s0)
	_check(int(intel0.explored_count) == 5, "开局仅己方 5 处西岸领地可见（实测 %d）" % int(intel0.explored_count))
	_check(str(intel0.visibility.get("rail_hub", "")) == "unexplored" and str(intel0.visibility.get("north_airfield", "")) == "unexplored" and str(intel0.visibility.get("east_hq", "")) == "unexplored", "未侦察前所有相邻及深处敌方据点均处于未探索纯黑幕")
	_check((intel0.get("enemies", []) as Array).is_empty(), "未侦察前敌人完全隐没于黑幕，绝不泄露敌军情报（实测暴露 %d 股）" % (intel0.get("enemies", []) as Array).size())

	# 2) 加载真实战区场景，核验 3D 连续纯黑幕 Shader 与实时 UI 控件
	var ui := WarzoneScene.instantiate()
	add_child(ui)
	await get_tree().process_frame
	await get_tree().process_frame

	var stage = ui.map_canvas.stage_3d
	_check(stage != null and is_instance_valid(stage._shroud_plane), "3D 沙盘成功挂载连续纯黑幕遮罩平面")
	var a_hq: float = stage.shroud_alpha_at_norm(WorldMap.node("west_hq").pos)
	var a_rail: float = stage.shroud_alpha_at_norm(WorldMap.node("rail_hub").pos)
	var a_ehq: float = stage.shroud_alpha_at_norm(WorldMap.node("east_hq").pos)
	_check(a_hq <= 0.05, "己方霜港总指挥部黑幕完全透明（alpha=%.3f）" % a_hq)
	_check(a_rail >= 0.88 and a_ehq >= 0.95, "未侦察敌方据点被纯黑幕彻底遮蔽（rail_hub=%.3f, east_hq=%.3f）" % [a_rail, a_ehq])
	_check(ui.find_child("RealtimePauseBtn", true, false) != null and ui.find_child("RealtimeSpeed_2x", true, false) != null and ui.find_child("RealtimeBuildSidebar", true, false) != null and ui.find_child("RealtimeGuideBar", true, false) != null, "顶栏实时暂停/变速控件、右侧红警现场快建栏与新手轻引导条全部正常渲染")

	# 3) 暂停 / 变速 / 实时资金跳动验证
	Warzone.set_paused(true)
	var clk_before := float(Warzone.state.rt_clock)
	var funds_before := int(Warzone.state.funds)
	Warzone.tick_realtime(2.0)
	_check(is_equal_approx(float(Warzone.state.rt_clock), clk_before) and int(Warzone.state.funds) == funds_before, "战术暂停期间时间与资金完全冻结")

	Warzone.set_time_scale(2.0)
	for _i in 25:
		Warzone.tick_realtime(0.1)
	_check(float(Warzone.state.rt_clock) >= 4.9 and int(Warzone.state.funds) > funds_before + 40, "2× 实时流速正常推进并持续跳钱（%.1fs, $%d -> $%d）" % [float(Warzone.state.rt_clock), funds_before, int(Warzone.state.funds)])

	# 4) 现场建造读条与竣工（采矿车 + 前线防塔 + 新手引导推进）
	var q_harv := Warzone.queue_realtime_build("harvester", "west_hq", "CMIN")
	_check(bool(q_harv.get("ok", false)), "霜港现场排入采矿车施工队列")
	var q_def := Warzone.queue_realtime_build("defense", "iron_bridge", "GAPILL")
	_check(bool(q_def.get("ok", false)), "铁河大桥前线直接现场排入机枪碉堡施工队列")
	_check(int(Warzone.state.nodes.west_hq.harvesters) == 0 and Rules.node_defense_count(Warzone.state, "iron_bridge") == 0, "读条未完成前不提前竣工")
	for _j in 30:
		Warzone.tick_realtime(0.1)
	_check(int(Warzone.state.nodes.west_hq.harvesters) == 1 and Rules.node_defense_count(Warzone.state, "iron_bridge") == 1, "实时读条完成后采矿车与前线防塔自动竣工")
	_check(int(Warzone.state.rt_guide_step) >= 1, "建造采矿车后新手轻引导自动推进（step=%d）" % int(Warzone.state.rt_guide_step))

	# 5) 侦察机主动扫描揭开黑幕
	var e_before := int(Warzone.state.command_energy)
	_check(Warzone.scout_scan_node("fir_outpost"), "消耗 1 战略能量呼叫侦察机扫描冷杉哨站")
	_check(int(Warzone.state.command_energy) == e_before - 1 and str(Warzone.intel_info().visibility.get("fir_outpost", "")) == "visible", "侦察扫描后冷杉哨站立刻变为实时可见")
	ui.map_canvas.set_data(Warzone.state, ui.selected_node, ui.selected_actor_kind, ui.selected_actor_id)
	var a_fir: float = stage.shroud_alpha_at_norm(WorldMap.node("fir_outpost").pos)
	_check(a_fir <= 0.05, "侦察扫描后 3D 纯黑幕在该点实时消散（alpha=%.3f）" % a_fir)

	# 6) 实时公路行军边走边撕开黑幕 + 接触敌军爆发大地图实时交火 + 3选1奖励！
	var leg1 := Warzone.get_legion("legion_1")
	# 强化第一装甲集群确保大地图交火能快速打赢红松铁路枢纽
	for k in 8:
		(leg1.units as Array).append({"uid": "test_heavy_%d" % k, "id": "SREF", "hp": 1.0, "rank": 0, "xp": 0.0})
	var mres := Warzone.order_realtime_march("legion", "legion_1", "rail_hub")
	_check(bool(mres.get("ok", false)) and not (Warzone.state.rt_marches as Array).is_empty(), "向黑幕中的红松铁路枢纽下达实时沿路行军")

	var saw_mid_reveal := false
	var saw_skirmish := false
	var saw_fx := false
	var captured_rail := false
	for _step in 260:
		var rep := Warzone.tick_realtime(0.1)
		if str(Warzone.intel_info().visibility.get("rail_hub", "")) == "visible":
			saw_mid_reveal = true
		if not (Warzone.state.rt_skirmishes as Array).is_empty():
			saw_skirmish = true
		for ev: Dictionary in rep.get("fx_events", []):
			if str(ev.get("kind", "")) == "skirmish_volley":
				saw_fx = true
		if str(Warzone.state.nodes.rail_hub.owner) == "ally":
			captured_rail = true
			break
	_check(saw_mid_reveal, "军团沿公路开进黑幕时自动撕开前方红松铁路枢纽黑幕")
	_check(saw_skirmish and saw_fx, "抵达敌占红松铁路枢纽后在大地图直接爆发实时炮火交锋并触发 3D 炮弹特效")
	_check(captured_rail, "大地图实时交火成功击溃守军并解放红松铁路枢纽")
	var pending_boon: Dictionary = Warzone.state.get("rt_pending_boon", {})
	_check(not pending_boon.is_empty() and (pending_boon.get("choices", []) as Array).size() == 3 and bool(Warzone.state.rt_paused), "攻克敌军营自动弹出「3 选 1 战地空投奖励」并自动战术暂停")
	var pick_res := Warzone.pick_realtime_boon(0)
	_check(bool(pick_res.get("ok", false)) and (Warzone.state.get("rt_pending_boon", {}) as Dictionary).is_empty() and not bool(Warzone.state.rt_paused), "领取战地空投奖励成功并自动恢复实时时间流逝")

	# 7) 实时交火一键「⚔ 亲自接管 RTS 战场」验证
	var mres2 := Warzone.order_realtime_march("legion", "legion_1", "north_airfield")
	_check(bool(mres2.get("ok", false)), "主力继续向鹰巢前线机场发起实时进军")
	var sk_id := ""
	for _s2 in 120:
		Warzone.tick_realtime(0.1)
		var sk := RealtimeSim.skirmish_at(Warzone.state, "north_airfield")
		if not sk.is_empty():
			sk_id = str(sk.id)
			break
	_check(not sk_id.is_empty(), "抵达鹰巢前线机场触发新一轮实时交火")
	var takeover_ok := Warzone.enter_skirmish_rts(sk_id)
	_check(takeover_ok and str(Warzone.state.phase) == "battle" and Warzone.owns_current_battle(), "点击「亲自接管 RTS」成功将大地图实时交火无缝切入真实红警 RTS 战场")

	ui.queue_free()
	await get_tree().process_frame
	print("=== warzone_realtime_shroud_regression 结束：PASS=%d FAIL=%d ===" % [_passed, _failed])
	get_tree().quit(0 if _failed == 0 else 1)
