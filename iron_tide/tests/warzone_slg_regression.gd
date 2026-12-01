extends Node
## 无头回归测试：验证《铁潮：战区指挥》V2（方案 A：MCV 移动战区 + 实时 AP + 单货币战前拨款 + RTS 基地投影与空槽带兵）。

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
	print("=== 开始验证《铁潮：战区指挥》V2 方案 A 完整闭环 ===")

	# 1. 验证「战区指挥」已永久解锁开放（主菜单直接进入、战区场景无锁屏、后台快捷入口始终可用）
	Warzone.reset_campaign()
	check(GM.is_warzone_slg_unlocked(), "「战区指挥」SLG 模式已永久解锁，默认即处于开放状态")
	var main_menu = load("res://scenes/main.tscn").instantiate()
	add_child(main_menu)
	await get_tree().process_frame
	var wz_btn := _find_button(main_menu, "战区指挥")
	check(wz_btn != null and not wz_btn.disabled, "默认主菜单「战区指挥」入口按钮已永久解锁可点击")
	check(wz_btn != null and not bool(wz_btn.get_meta("locked_badge", false)), "默认主菜单「战区指挥」按钮无锁定角标与封锁遮罩")
	main_menu.queue_free()

	var open_wz = load("res://scenes/warzone.tscn").instantiate()
	add_child(open_wz)
	await get_tree().process_frame
	check(open_wz.find_child("WarzoneLockedHeading", true, false) == null, "直接打开战区场景无锁定门禁")
	check(open_wz.find_child("WarzoneTopLockBadge", true, false) == null and open_wz.map_canvas != null and not open_wz.map_canvas.locked_overlay, "顶栏与大地图画布无锁定标记与封锁遮罩")
	open_wz.queue_free()

	var admin_screen = load("res://scenes/admin.tscn").instantiate()
	add_child(admin_screen)
	await get_tree().process_frame
	var slg_enter: Button = admin_screen.find_child("EnterWarzoneSLG", true, false)
	check(slg_enter != null and not slg_enter.disabled, "后台 GM 控制台「进入战区指挥（SLG）」快捷入口默认启用")
	admin_screen.queue_free()

	# 2. 验证 9 倍超大世界（160 节点 + 48 野区）、58 支敌军（含未来公司白军）、五维新收益、皮肤预览与 3D 沙盘 UI
	const Stage3D = preload("res://scripts/warzone/map_3d_stage.gd")
	const UnitModelView = preload("res://scripts/warzone/unit_model_view.gd")
	var all_nodes := WorldMap.all_nodes()
	var all_edges := WorldMap.all_edges()
	var wild_count := 0
	for r: Dictionary in all_nodes:
		if bool(r.get("wild", false)):
			wild_count += 1
	check(is_equal_approx(Stage3D.MAP_W * Stage3D.MAP_H, 76.0 * 44.0 * 9.0), "3D 战略陆块物理面积精确扩容 9 倍（%.0f×%.0f = %.0f）" % [Stage3D.MAP_W, Stage3D.MAP_H, Stage3D.MAP_W * Stage3D.MAP_H])
	check(all_nodes.size() >= 150 and wild_count >= 40, "9 倍超大世界生成 %d 个战略节点（含 %d 处中立野区与金库）" % [all_nodes.size(), wild_count])
	var all_edges_valid := true
	for edge: Dictionary in all_edges:
		if WorldMap.node(str(edge.a)).is_empty() or WorldMap.node(str(edge.b)).is_empty():
			all_edges_valid = false
	check(all_edges_valid and all_edges.size() >= 280, "160 节点全图路网边端点均合法（共 %d 条连线）" % all_edges.size())
	var all_units_valid := true
	for faction_key in WorldMap.RECRUIT_CATALOG:
		for spec: Dictionary in WorldMap.RECRUIT_CATALOG[faction_key]:
			if not GameData.unit_index.has(str(spec.id)):
				all_units_valid = false
	for ft_uid: String in WorldMap.FUTURETECH_ELITE_POOL:
		if not GameData.unit_index.has(ft_uid):
			all_units_valid = false
	for sp: Dictionary in WorldMap.SPECIAL_RECRUIT_CATALOG:
		if not GameData.unit_index.has(str(sp.id)):
			all_units_valid = false
	check(all_units_valid and GameData.unit_index.has("AMCV") and GameData.unit_index.has("SMCV"), "全部主线招募、8 种特殊特色蓝图、盟/苏 MCV 与未来公司白军兵种 ID 均存在于 GameData")
	var all_facs_valid := true
	for fid: String in WorldMap.FACILITY_ORDER:
		var f := WorldMap.facility(fid)
		if GameData.get_building(str(f.allied_bid)).is_empty() or GameData.get_building(str(f.soviet_bid)).is_empty():
			all_facs_valid = false
	for fk in WorldMap.DEFENSE_CATALOG:
		for drow: Dictionary in WorldMap.DEFENSE_CATALOG[fk]:
			if GameData.get_building(str(drow.id)).is_empty():
				all_facs_valid = false
	check(all_facs_valid, "全部 10 类遭遇战建筑与盟/苏全套防御工事建筑 ID 均存在于 GameData")

	check(Warzone.start_new(WorldMap.FACTION_ALLIED, 20261130), "成功初始化 V4 9 倍大世界卡斯蒂尔战区")
	check(str(Warzone.state.phase) == "active", "开局直接进入零锁屏 active 实时操作态")
	check(Warzone.state.player_legions.size() == 2 and Warzone.state.player_mcvs.size() == 1, "开局配备 2 支独立军团与 1 辆机动 MCV 基地车")
	var init_ft_cnt := 0
	for ef: Dictionary in Warzone.state.enemy_forces:
		if str(ef.get("faction", "")) == WorldMap.FACTION_FUTURETECH:
			init_ft_cnt += 1
	check(Warzone.state.enemy_forces.size() >= 50 and init_ft_cnt >= 15, "全战区初始部署 %d 支敌对军团（含 %d 支亮白色未来公司野区卫队）" % [Warzone.state.enemy_forces.size(), init_ft_cnt])
	var intel0 := Warzone.intel_info()
	check(int(intel0.explored_count) < 25 and str(intel0.visibility.get("east_hq", "")) == "unexplored" and str(intel0.visibility.get("bear_factory", "")) == "unexplored", "开局绝大部分 9 倍疆域处于未探索黑雾（已探 %d / %d）" % [int(intel0.explored_count), all_nodes.size()])
	check(intel0.enemies.size() < 15, "未探索黑雾内的深处敌军与野区未来公司不泄露情报（当前仅暴露前沿 %d / %d 支）" % [intel0.enemies.size(), Warzone.state.enemy_forces.size()])
	var inc0 := Warzone.income_info()
	check(int(inc0.get("territory_funds", 0)) > 0 and int(inc0.get("rail_bonus_funds", 0)) > 0 and int(inc0.get("mining_funds", 0)) == 0, "新五维收益正常结算：领地税 +%d、铁路红利 +%d、未造采矿车采矿 0" % [int(inc0.get("territory_funds", 0)), int(inc0.get("rail_bonus_funds", 0))])
	var saved_id := str(Warzone.state.id)
	Warzone.state = {}
	check(Warzone.load_campaign() and str(Warzone.state.id) == saved_id, "V4 战区独立存档校验读写通过")

	# 验证「预览带皮肤」：给灰熊坦克 MTNK 装备「钴蓝白瓷」后，2D 模型卡与 3D/演播纹理均应用皮肤材质！
	var tex_mtnk_stock := UnitModelView.build_sprite3d_texture("MTNK", false, Color("#57a8ff"), 0.375, false)
	MetaProgress.owned_cosmetics["cobalt_porcelain"] = true
	MetaProgress.set_cosmetic("MTNK", "skin", "cobalt_porcelain")
	check(UnitModelView.equipped_skin_code("MTNK", true) == 4, "已装备 MTNK「钴蓝白瓷」皮肤并由 UnitModelView 识别为 skin_code=4")
	var tex_mtnk_skin := UnitModelView.build_sprite3d_texture("MTNK", false, Color("#57a8ff"), 0.375, true)
	var skin_differs := false
	if tex_mtnk_stock != null and tex_mtnk_skin != null:
		var img_a := tex_mtnk_stock.get_image()
		var img_b := tex_mtnk_skin.get_image()
		if img_a != null and img_b != null and img_a.get_data() != img_b.get_data():
			skin_differs = true
	check(skin_differs, "3D 沙盘与自动战斗纹理成功按玩家已装备皮肤像素重烘（与原版纹理产生真实视觉差异）")

	var wz_screen = load("res://scenes/warzone.tscn").instantiate()
	add_child(wz_screen)
	await get_tree().process_frame
	check(wz_screen.map_canvas != null and wz_screen.dock_panel != null and wz_screen.dock_panel.visible, "解锁后成功实例化全屏大地图画布与底部横向指挥坞")
	check(wz_screen.map_canvas.sub_viewport != null and wz_screen.map_canvas.stage_3d != null and wz_screen.map_canvas.stage_3d.camera != null, "大地图画布成功挂载原生 3D SubViewport、228×132 九倍立体地形舞台与 3D 战略相机")
	var sprite3d_cnt := _count_nodes_of_type(wz_screen.map_canvas.stage_3d, "Sprite3D")
	var mesh3d_cnt := _count_nodes_of_type(wz_screen.map_canvas.stage_3d, "MeshInstance3D")
	check(sprite3d_cnt >= 12 and mesh3d_cnt >= 240, "9 倍 3D 沙盘成功生成立体地形/云海（%d Mesh3D）与已探区真实红警模型（%d Sprite3D）" % [mesh3d_cnt, sprite3d_cnt])
	check(_all_sprite3d_full_billboard(wz_screen.map_canvas.stage_3d), "全部 3D 模型使用完整 BILLBOARD_ENABLED 正对俯视镜头，无纵横比压扁")
	var dock_model_views := _count_script_nodes(wz_screen.dock_panel, "res://scripts/warzone/unit_model_view.gd")
	check(dock_model_views >= 7, "底部指挥坞单位卡与部队卡已挂载真实单位模型组件（%d 个）" % dock_model_views)
	var found_skinned_dock := _has_skinned_model_view(wz_screen.dock_panel, "MTNK", 4)
	check(found_skinned_dock, "底部指挥坞 MTNK 预览卡片已真实挂载「钴蓝白瓷」皮肤 Shader 材质")
	var tex_mcv := UnitModelView.build_sprite3d_texture("AMCV", false, Color("#ffd24a"))
	var tex_tesla := UnitModelView.build_sprite3d_texture("ATESLA", true, Color("#ff5b4a"))
	check(tex_mtnk_skin != null and tex_mcv != null and tex_tesla != null, "单位/基地车/建筑高清模型纹理（含独立炮塔、皮肤与房色重映射）合成成功")
	check(wz_screen.find_child("RadialMenu", true, false) != null, "选中己方节点时自动在地图内生成避让式节点快捷栏")
	var stack_state: Dictionary = Warzone.state.duplicate(true)
	stack_state.player_mcvs[0].node = "iron_bridge"
	var stack_slots: Dictionary = Stage3D.ally_node_slots(stack_state)
	var leg_slot: Dictionary = stack_slots.get("legion:legion_1", {})
	var mcv_slot: Dictionary = stack_slots.get("mcv:mcv_1", {})
	var leg_pos3d: Vector3 = wz_screen.map_canvas.stage_3d.ally_actor_world_pos("iron_bridge", int(leg_slot.get("slot", 0)), int(leg_slot.get("total", 1)))
	var mcv_pos3d: Vector3 = wz_screen.map_canvas.stage_3d.ally_actor_world_pos("iron_bridge", int(mcv_slot.get("slot", 0)), int(mcv_slot.get("total", 1)))
	check(int(leg_slot.get("total", 0)) == 2 and int(leg_slot.get("slot", -1)) != int(mcv_slot.get("slot", -1)) and leg_pos3d.distance_to(mcv_pos3d) >= 2.0, "同节点驻扎军团与 MCV 时自动分配独立 3D 停泊槽且间距 %.2f >= 2.0" % leg_pos3d.distance_to(mcv_pos3d))
	var mock_badges: Array = [
		{"rect": Rect2(Vector2(200.0, 200.0), Vector2(88.0, 22.0))},
		{"rect": Rect2(Vector2(202.0, 202.0), Vector2(84.0, 20.0))}
	]
	var mock_obstacles: Array = [Rect2(Vector2(198.0, 210.0), Vector2(96.0, 20.0))]
	wz_screen.map_canvas._separate_badge_rects(mock_badges, mock_obstacles)
	var sep_r0: Rect2 = mock_badges[0].rect
	var sep_r1: Rect2 = mock_badges[1].rect
	var obs_r: Rect2 = mock_obstacles[0]
	check(not sep_r0.intersects(sep_r1) and not sep_r0.intersects(obs_r) and not sep_r1.intersects(obs_r), "同节点重叠 2D 部队标牌自动互相挤开并避让节点名称胶囊")
	check(wz_screen.map_canvas.stage_3d._ready_beacons.size() >= 3, "3D 沙盘为全部开局可移动单位生成悬浮跳动指示标（%d 个）" % wz_screen.map_canvas.stage_3d._ready_beacons.size())
	var road_prev0: Dictionary = wz_screen.map_canvas.road_preview_info()
	var road_lbl: Label = wz_screen.find_child("RoadSummaryLabel", true, false)
	check(str(road_prev0.get("origin", "")) == "iron_bridge" and str(road_prev0.get("mode", "")) == "actor_move" and (road_prev0.get("walkable", {}) as Dictionary).has("rail_hub") and (road_prev0.get("walkable", {}) as Dictionary).has("north_airfield"), "点击/选中铁河大桥军团时立即计算并高亮全部可行走道路（%d 条）" % (road_prev0.get("walkable", {}) as Dictionary).size())
	check(wz_screen.map_canvas.stage_3d._road_flow_markers.size() >= 6 and road_lbl != null and road_lbl.text.contains("可行道路"), "3D 沙盘生成沿路流动光粒（%d 颗）且节点快捷栏同步列出可行走道路清单" % wz_screen.map_canvas.stage_3d._road_flow_markers.size())
	wz_screen._on_node_clicked("west_mine", false)
	await get_tree().process_frame
	var road_prev_inspect: Dictionary = wz_screen.map_canvas.road_preview_info()
	check(str(road_prev_inspect.get("origin", "")) == "west_mine" and str(road_prev_inspect.get("mode", "")) == "inspect_node" and (road_prev_inspect.get("walkable", {}) as Dictionary).has("west_hq") and wz_screen.map_canvas.stage_3d._road_flow_markers.size() >= 4, "点击无驻军节点（灰岩矿区）同样即时点亮该点连通的可行走道路与 3D 流动路标")
	wz_screen._on_node_clicked("rail_hub", false)
	await get_tree().process_frame
	var road_prev_hidden: Dictionary = wz_screen.map_canvas.road_preview_info()
	check(road_prev_hidden.is_empty(), "严格纯黑幕下，点击未侦察敌方节点（红松铁路枢纽）绝不泄密其连通道路")
	var s_rev_rail: Dictionary = Warzone.state.duplicate(true)
	s_rev_rail.nodes.rail_hub.explored = true
	s_rev_rail.nodes.rail_hub.recon_turn = int(s_rev_rail.turn)
	wz_screen.map_canvas.set_data(s_rev_rail, "rail_hub", wz_screen.selected_actor_kind, wz_screen.selected_actor_id)
	var road_prev_enemy: Dictionary = wz_screen.map_canvas.road_preview_info()
	check(str(road_prev_enemy.get("origin", "")) == "rail_hub" and str(road_prev_enemy.get("mode", "")) == "inspect_node" and (road_prev_enemy.get("walkable", {}) as Dictionary).has("iron_bridge") and wz_screen.map_canvas.stage_3d._road_flow_markers.size() >= 6, "点击已探明敌方节点（红松铁路枢纽）同样即时高亮其全部连通可行走道路")
	var mcv_preview_state: Dictionary = Warzone.state.duplicate(true)
	mcv_preview_state.player_mcvs[0].node = "iron_bridge"
	wz_screen.map_canvas.set_data(mcv_preview_state, "iron_bridge", "mcv", "mcv_1")
	var road_prev_mcv: Dictionary = wz_screen.map_canvas.road_preview_info()
	check((road_prev_mcv.get("walkable", {}) as Dictionary).has("north_depot") and (road_prev_mcv.get("blocked", {}) as Dictionary).has("rail_hub"), "点击机动 MCV 时精确区分己方可通行道路与敌占禁入阻断道路")
	var zero_ap_state: Dictionary = Warzone.state.duplicate(true)
	zero_ap_state.player_legions[0].ap = 0
	wz_screen.map_canvas.set_data(zero_ap_state, "iron_bridge", "legion", "legion_1")
	var road_prev_zero: Dictionary = wz_screen.map_canvas.road_preview_info()
	check(str(road_prev_zero.get("mode", "")) == "actor_exhausted" and (road_prev_zero.get("walkable", {}) as Dictionary).size() >= 3 and wz_screen.map_canvas.stage_3d._road_flow_markers.size() >= 6, "点击 AP 已耗尽部队时仍清晰标示可行走道路并提示 AP 耗尽")
	wz_screen.map_canvas.set_data(Warzone.state, "iron_bridge", "legion", "legion_1")
	var prev_sel_id: String = str(wz_screen.selected_actor_id)
	check(wz_screen.find_child("NextReadyActorBtn", true, false) != null, "底部指挥坞提供醒目的「下一可动 (Tab)」快捷定位按钮")
	wz_screen._select_next_ready_actor()
	check(str(wz_screen.selected_actor_id) != prev_sel_id, "执行「下一可动 (Tab)」成功轮切并聚焦到下一支有 AP 的可移动单位（%s → %s）" % [prev_sel_id, str(wz_screen.selected_actor_id)])
	wz_screen.queue_free()

	# 验证「侦察 (-1 AP)」实时驱散 2 跳战争黑雾并暴露新区域与敌军！
	var exp_before_recon := int(Warzone.intel_info().explored_count)
	check(Warzone.recon_legion("legion_1"), "铁河大桥第一装甲集群执行侦察驱散 2 跳黑雾")
	var intel_after_recon := Warzone.intel_info()
	check(int(intel_after_recon.explored_count) > exp_before_recon and str(intel_after_recon.visibility.get("mid_radar", "")) == "visible", "侦察成功驱散中游黑雾（已探索 %d → %d）" % [exp_before_recon, int(intel_after_recon.explored_count)])

	# 3. 闭环 A-0：验证战前简报「取消返回 / Esc 退出并返还 AP」与「没带基地车开局就是没基地车」的纯野战突击
	check(int(Warzone.income_info().mining_funds) == 0, "基地尚未建造采矿车时，大地图采矿收入为 0（不可白嫖采矿）")
	var ap_before_cancel_test := int(Warzone.get_legion("legion_1").ap)
	check(Warzone.move_or_attack_legion("legion_1", "rail_hub"), "未携 MCV 时第一装甲集群消费 1 AP 弹出战前指挥简报")
	var wz_eng_ui = load("res://scenes/warzone.tscn").instantiate()
	add_child(wz_eng_ui)
	await get_tree().process_frame
	check(wz_eng_ui.find_child("EngagementCancelTopBtn", true, false) != null and wz_eng_ui.find_child("EngagementCancelBtn", true, false) != null, "战前指挥简报弹窗同时提供右上角「✕ 取消 (Esc)」与底部「取消返回」退出键位")
	check(wz_eng_ui._handle_escape_action(), "在战前指挥简报按 Esc 可直接取消行动并退出弹窗")
	await get_tree().process_frame
	check(str(Warzone.state.phase) == "active" and int(Warzone.get_legion("legion_1").ap) == ap_before_cancel_test, "取消战前简报后立即返回大地图并精确返还 1 点 AP")
	wz_eng_ui.queue_free()
	await get_tree().process_frame

	check(Warzone.move_or_attack_legion("legion_1", "rail_hub"), "再次发起未携 MCV 的纯野战突击")
	var eng_nomcv: Dictionary = Warzone.state.engagements[0]
	check(not Warzone.engagement_can_budget(eng_nomcv), "未携带 MCV 的纯野战锁死拨款，避免无基地白扣国库资金")
	check(Warzone.launch_rts_battle(str(eng_nomcv.id), 600), "启动未携带 MCV 的纯野战 RTS 战场")
	var nomcv_scene = load("res://scenes/battle.tscn").instantiate()
	add_child(nomcv_scene)
	await get_tree().process_frame
	await get_tree().process_frame
	var nm_world = nomcv_scene.battle
	var nm_ally_blds := 0
	var nm_enemy_blds := 0
	var nm_mcvs := 0
	var nm_harvs := 0
	for b in nm_world.buildings:
		if is_instance_valid(b) and not b.is_dead() and not b.is_queued_for_deletion():
			if b.side == "ally":
				nm_ally_blds += 1
			elif b.side == "enemy":
				nm_enemy_blds += 1
	for u in nm_world.units:
		if nm_world.actor_alive(u) and not u.is_queued_for_deletion() and u.side == "ally":
			if str(u.unit_id) in ["AMCV", "SMCV"]:
				nm_mcvs += 1
			if u.is_harvester:
				nm_harvs += 1
	check(nm_ally_blds == 0 and nm_mcvs == 0 and nm_harvs == 0, "没带基地车开局严格做到：0 我方建筑、0 基地车、0 采矿车（纯部队野战）")
	check(nm_enemy_blds == 4 and is_equal_approx(float(nm_world.enemy_funds), 0.0) and (nm_world.skirmish_ai == null or not nm_world.skirmish_ai.is_processing()), "敌方前线军营节点（rail_hub）按 V4 规则部署 4 座前线军营建筑（防塔×2+兵营+电厂）并停用遭遇战 AI")
	nomcv_scene.warzone_runtime._process(0.5)
	check(not nm_world.ended and nomcv_scene.warzone_runtime.enemy_base_mode == "camp", "敌方前线军营开局不会误判速胜")
	check(is_equal_approx(float(nm_world.funds), 0.0), "纯野战未带 MCV 战场资金为 0")
	nomcv_scene.warzone_runtime.finish("evacuated")
	await get_tree().process_frame
	nomcv_scene.queue_free()
	BattleRequest.reset()
	await get_tree().process_frame

	# 3. 闭环 A-1：先将 MCV-1 拖至铁河大桥随行进攻 → 开局部署真实 AMCV + 战前军费拨款 $600 + 空槽带兵 + 超编 60% 折现 + 余款 80% 回流
	check(Warzone.start_new(WorldMap.FACTION_ALLIED, 20261130), "重新开局验证 MCV 随行出击与拨款闭环")
	check(Warzone.move_mcv("mcv_1", "iron_bridge"), "MCV-1 消费 1 AP 从白桦物资站前推至铁河大桥与主力汇合")
	var funds_before_attack := int(Warzone.state.funds)
	check(Warzone.move_or_attack_legion("legion_1", "rail_hub"), "第一装甲集群携 MCV 随行消费 1 AP 进攻红松铁路枢纽")
	check(int(Warzone.get_legion("legion_1").ap) == 1, "第一装甲集群剩余 1 点 AP")
	check(str(Warzone.state.phase) == "engagements" and Warzone.state.engagements.size() == 1, "遇敌立即弹出即时交战与拨款浮窗")

	var eng1: Dictionary = Warzone.state.engagements[0]
	var prev1 := Rules.preview_auto_resolve(Warzone.state, eng1)
	check(bool(eng1.get("has_mobile_mcv", false)) and Warzone.engagement_can_budget(eng1), "随行携带 MCV 时开放战前军费拨款")
	check(int(prev1.win_chance) > 0 and not str(prev1.rts_mode).is_empty(), "战前预估包含胜率与 RTS 战场模式说明")
	check(Warzone.launch_rts_battle(str(eng1.id), 600), "战前滑块拨款 $600 并启动 MCV 随行 RTS 战场")
	check(int(Warzone.state.funds) == funds_before_attack - 600, "开战瞬间从大地图国库精确扣除 $600 军费拨款")

	var battle_scene = load("res://scenes/battle.tscn").instantiate()
	add_child(battle_scene)
	await get_tree().process_frame
	await get_tree().process_frame

	var world = battle_scene.battle
	var rt = battle_scene.warzone_runtime
	check(rt != null and is_instance_valid(world), "RTS 战场成功挂载 V2 WarzoneBattleRuntime")
	check(is_equal_approx(float(world.funds), 600.0), "RTS 战场初始资金精确等于战前滑块拨款 $600")
	var mcv_spawned := 0
	var init_harv := 0
	for u in world.units:
		if world.actor_alive(u) and not u.is_queued_for_deletion() and u.side == "ally":
			if str(u.unit_id) == "AMCV":
				mcv_spawned += 1
			if u.is_harvester:
				init_harv += 1
	check(mcv_spawned == 1 and init_harv == 0, "MCV 随行战开局精确部署 1 辆可展开 AMCV 且 0 辆白送采矿车")
	var deployed_allies: Array = rt.alive_member_units()
	var init_leg1_cnt := deployed_allies.size()
	check(init_leg1_cnt >= 12, "按第一装甲集团军真实大兵团编制生成常备单位（实测 %d）" % init_leg1_cnt)

	# 模拟战损 1 名步兵，1 辆灰熊残血 40% 升 2 级老兵；另在战场新造足够坦克填满空槽并溢出 1 辆超编折现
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
	var max_slots_v4 := Rules.max_legion_units()
	var free_after_loss := max_slots_v4 - (init_leg1_cnt - 1)
	for k in (free_after_loss + 1):
		world.spawn_unit("MTNK", "ally", world.player_start() + Vector2(30 * (k % 6), 40 + 28 * (k / 6)))
	world.funds = 500.0 # 模拟战后战场余款 $500（80% = +$400 回流）

	rt.finish("victory")
	await get_tree().process_frame
	battle_scene.queue_free()
	BattleRequest.reset()
	await get_tree().process_frame

	var leg1 := Warzone.get_legion("legion_1")
	var sum1: Dictionary = Warzone.state.last_battle_summary
	check(str(Warzone.state.phase) == "active", "进攻结算后立即回到 active 态，可继续操作剩余 AP")
	check(str(leg1.node) == "rail_hub" and str(Warzone.state.nodes.rail_hub.owner) == "ally", "第一装甲集群夺占红松铁路枢纽")
	check(leg1.units.size() == max_slots_v4 and int(sum1.carried_new) == free_after_loss, "RTS 新造单位填满 %d 个空编制槽带回大地图（总计 %d 编队）" % [free_after_loss, max_slots_v4])
	var expected_overflow := int(round(float(WorldMap.unit_cost("MTNK")) * WorldMap.RTS_OVERFLOW_UNIT_REFUND_RATE))
	check(int(sum1.overflow_refund) == expected_overflow, "超出 %d 编制上限的 1 辆坦克按折现返还 $%d" % [max_slots_v4, expected_overflow])
	check(int(sum1.funds_returned) == 400, "战场结余资金 $500 按 80% 精确回流 +$400")
	var found_wounded := false
	for row: Dictionary in leg1.units:
		if str(row.uid) == wounded_uid:
			found_wounded = absf(float(row.hp) - 0.40) < 0.05 and int(row.rank) == 2
	check(found_wounded, "重伤老兵 40% 残血与 2 级军衔跨战精确保留")

	# 4. 验证 MCV 基地车完整机制：跨河 → 展开成新补给源 → 建 4 槽设施 + 自建采矿车才可采矿 → 真实投影进 RTS 防守战并回写损毁 → 维修厂自动回血 → 打包返 70%
	print("--- 开始验证 MCV 基地车展开、4 槽建设、自建采矿车与 RTS 投影闭环 ---")
	# MCV-1 已在铁河大桥（剩 1 AP），花第 2 点 AP 跨河抵达红松枢纽
	check(Warzone.move_mcv("mcv_1", "rail_hub"), "MCV-1 跨河抵达红松铁路枢纽")

	# 结束第 1 回合：敌方鹰巢破袭群趁虚炸毁铁河大桥，同时第 2 回合刷出亮白色「未来公司」骚扰特遣队！
	check(Warzone.end_turn(), "结束第 1 回合并触发敌方回合")
	check(int(Warzone.state.turn) == 2 and bool(Warzone.state.nodes.iron_bridge.bridge_broken), "推进至第 2 回合且敌军炸毁铁河大桥")
	check(int(Warzone.state.get("futuretech_raids_spawned", 0)) >= 1, "第 2 回合成功在野区/外围刷出亮白色「未来公司」随机骚扰特遣队")
	check(str(Warzone.supply_info().status.get("rail_hub", "")) == "cut", "铁桥断毁后，尚未展开 MCV 时红松枢纽陷入断供")
	check(not Warzone.recruit_unit("legion_1", "MTNK"), "断供状态下禁止在前线招募")

	# 关键战略高光：在河东红松枢纽就地展开 MCV-1 → 瞬间重建独立前线补给源，破解断供！
	var cap_before := int(Warzone.supply_info().capacity_max)
	check(Warzone.deploy_mcv("mcv_1"), "在河东红松铁路枢纽展开 MCV-1 为前线战略基地")
	var sup_after_mcv := Warzone.supply_info()
	check(str(sup_after_mcv.status.get("rail_hub", "")) == "rail", "展开 MCV 后红松枢纽立即成为独立补给源，无视后方断桥破解断供！")
	check(int(sup_after_mcv.capacity_max) >= cap_before + 4, "展开 MCV 后全军编制运力上限提升")

	# 给足军费验证 4 槽全建造 + 造了精炼厂但未造采矿车仍为 0 采矿收入 → 基地建造采矿车后才开始采矿（新收益 $340/回）+ 维修厂维护减半！
	var s_rich := Warzone.state.duplicate(true)
	s_rich.funds = 4500
	Warzone.commit(s_rich)
	check(Warzone.build_facility("rail_hub", "refinery"), "在 MCV 基地建造「精炼厂」")
	check(int(Warzone.income_info().mining_funds) == 0, "仅造精炼厂未造采矿车时，采矿收入仍为 0")
	check(Warzone.build_harvester("rail_hub"), "在红松 MCV 基地自建 1 辆采矿车（-$220）")
	check(int(Warzone.income_info().mining_funds) == WorldMap.HARVESTER_INCOME + WorldMap.HARVESTER_REFINERY_BONUS, "基地造出采矿车后立即产生新收益采矿收入（+$%d/回合）" % (WorldMap.HARVESTER_INCOME + WorldMap.HARVESTER_REFINERY_BONUS))
	check(Warzone.build_facility("rail_hub", "war_factory"), "在 MCV 基地建造「战车厂」")
	check(Warzone.build_facility("rail_hub", "repair_bay"), "在 MCV 基地建造「维修厂」")
	check(int(Warzone.income_info().get("upkeep_saved", 0)) > 0, "维修厂覆盖圈内的军团享受维护费减半（已省 $%d）" % int(Warzone.income_info().get("upkeep_saved", 0)))
	check(Warzone.build_facility("rail_hub", "defense"), "在 MCV 基地建造「防御阵地」")

	# 验证进驻相邻野区节点即时搜刮野区宝箱赏金（优先遗迹以验证蓝图发现）
	var near_wild := ""
	for prefer_ruin: bool in [true, false]:
		for nb: String in WorldMap.neighbors("west_hq"):
			if WorldMap.is_wild_node(nb) and not bool(Warzone.state.nodes.get(nb, {}).get("wild_looted", false)):
				if prefer_ruin and not (str(WorldMap.node(nb).get("kind", "")) in ["wild_ruin", "wild_vault"]):
					continue
				var has_e := false
				for ef: Dictionary in Warzone.state.enemy_forces:
					if str(ef.node) == nb and not ef.units.is_empty():
						has_e = true
						break
				if not has_e:
					near_wild = nb
					break
		if not near_wild.is_empty():
			break
	if not near_wild.is_empty():
		var f_before_wild := int(Warzone.state.funds)
		check(Warzone.move_or_attack_legion("legion_2", near_wild), "第二机动师进驻霜港近郊野区「%s」" % WorldMap.node_name(near_wild))
		check(int(Warzone.state.funds) == f_before_wild + WorldMap.wild_loot_funds(near_wild) and bool(Warzone.state.nodes[near_wild].wild_looted), "占领野区立刻爆出一次性野区宝箱军费（+$%d）" % WorldMap.wild_loot_funds(near_wild))
	check(Rules.node_facilities(Warzone.state, "rail_hub").size() == 4, "MCV 基地前 4 座核心设施建成")

	# 验证科技距离范围控制 + 完整遭遇战建筑（雷达/作战实验室/超级武器）+ 特殊蓝图解锁 + 5 扇区防御站位提前建造！
	var s_extra := Warzone.state.duplicate(true)
	s_extra.funds = 8000
	s_extra.player_legions[0].units = s_extra.player_legions[0].units.slice(0, 8)
	if not s_extra.get("unlocked_specials", []).has("TNKD"):
		Warzone._unlock_next_special_blueprint(s_extra, false)
	Warzone.commit(s_extra)
	check(not Warzone.can_recruit_unit("legion_1", "SREF").ok, "未建作战实验室时招募光棱坦克 SREF 被科技距离规则精确拦截")
	check(Warzone.state.get("unlocked_specials", []).has("TNKD"), "先前进驻霜港近郊遗迹已自动发现首张后期特殊蓝图 TNKD")
	check(not Warzone.can_recruit_unit("legion_1", "R3FUTURE").ok and bool(Warzone.can_recruit_unit("legion_1", "R3FUTURE").get("locked_blueprint", false)), "未发现蓝图时后期特殊单位 R3FUTURE 处于蓝图锁定态")
	check(not Warzone.can_build_defense("rail_hub", "front", "GTGCAN").ok, "未建作战实验室时无法在前沿站位提前修筑法国巨炮 GTGCAN")

	check(Warzone.build_facility("rail_hub", "radar"), "在红松基地建造遭遇战建筑「空指部 / 雷达」（全局科技覆盖）")
	check(Warzone.build_facility("rail_hub", "tech_lab"), "在红松基地建造遭遇战建筑「作战实验室」（全局科技覆盖）")
	check(Warzone.build_facility("rail_hub", "super_weapon"), "在红松基地建造遭遇战建筑「超级武器」（辐射 4 跳）")
	var chk_lab_near := Rules.tech_coverage_check(Warzone.state, "rail_hub", "tech_lab", 0)
	var chk_lab_far := Rules.tech_coverage_check(Warzone.state, "east_hq", "tech_lab", 0)
	check(chk_lab_near.ok and bool(chk_lab_near.get("global", false)), "红松节点满足作战实验室全局科技覆盖")
	check(chk_lab_far.ok and bool(chk_lab_far.get("global", false)), "远端铁幕司令部同样享受作战实验室全局科技覆盖（科技无跳数距离限制）")
	check(not Rules.tech_coverage_check(Warzone.state, "east_hq", "war_factory", 2).ok, "远端铁幕司令部超出战车工厂 2 跳建造范围（车厂仍具局部建造范围）")

	# 模拟攻克遗迹解锁特殊蓝图后可招募，并在红松提前修筑 3 个扇区防御站位！
	var s_bp := Warzone.state.duplicate(true)
	Warzone._unlock_next_special_blueprint(s_bp, false)
	s_bp.player_legions[0].units = s_bp.player_legions[0].units.slice(0, 8)
	Warzone.commit(s_bp)
	check(Warzone.state.get("unlocked_specials", []).size() >= 2, "攻克遗迹/要塞可持续解锁更多后期特殊特色兵种蓝图")
	var unlocked_uid := str(Warzone.state.unlocked_specials[0])
	check(Warzone.recruit_unit("legion_1", unlocked_uid), "在科技覆盖范围内成功招募已解锁特殊特色兵种「%s」" % WorldMap.unit_name(unlocked_uid))
	check(Warzone.build_defense("rail_hub", "front", "GTGCAN"), "在前沿正面站位提前修筑法国巨炮（GTGCAN）应对突发防守战")
	check(Warzone.build_defense("rail_hub", "north", "NASAM"), "在北翼侧防站位提前修筑爱国者飞弹（NASAM）")
	check(Warzone.build_defense("rail_hub", "south", "GAPILL"), "在南翼侧防站位提前修筑机枪碉堡（GAPILL）")
	check(Rules.node_defense_count(Warzone.state, "rail_hub") == 3, "红松节点已提前布防 3 座分扇区防御工事")

	# 验证防御站位编辑器、招募双页 UI 与全员无行动点时右下角闪烁提醒！
	var wz_def_ui = load("res://scenes/warzone.tscn").instantiate()
	add_child(wz_def_ui)
	wz_def_ui.selected_node = "rail_hub"
	wz_def_ui.show_defense_popup = true
	wz_def_ui._rebuild()
	await get_tree().process_frame
	check(wz_def_ui.find_child("DefenseLayoutPopup", true, false) != null, "成功打开可视化 5 扇区「防御站位提前建造」面板")
	wz_def_ui.show_defense_popup = false
	wz_def_ui.show_recruit_popup = true
	wz_def_ui.recruit_tab = "special"
	wz_def_ui._rebuild()
	await get_tree().process_frame
	check(wz_def_ui.find_child("RecruitPopup", true, false) != null and wz_def_ui.find_child("SpecialRecruitTabBtn", true, false) != null, "前线招募浮窗包含「后期特殊特色蓝图」切页与科技距离状态提示")
	# 模拟全军本回合 AP 耗尽（含已展开基地 MCV 保留 2 AP 的真实回合场景），验证右下角结束回合按钮与闪烁提示条自动点亮并正常脉冲动画
	var s_noap_backup := Warzone.state.duplicate(true)
	var s_noap := Warzone.state.duplicate(true)
	for leg_ap: Dictionary in s_noap.player_legions:
		leg_ap.ap = 0
	for mcv_ap: Dictionary in s_noap.player_mcvs:
		mcv_ap.ap = 2 if bool(mcv_ap.get("deployed", false)) else 0
	Warzone.commit(s_noap)
	check(Warzone.ready_actor_count() == 0, "已展开前线基地的 MCV 不再误计入待行动单位，全军团耗尽 AP 后可动数准确归零")
	wz_def_ui.show_recruit_popup = false
	wz_def_ui._rebuild()
	await get_tree().process_frame
	wz_def_ui._process(0.18)
	var pulse_badge: Control = wz_def_ui.find_child("EndTurnPulseBadge", true, false)
	var end_turn_btn: Button = wz_def_ui.find_child("EndTurnButton", true, false)
	check(pulse_badge != null and pulse_badge.visible and wz_def_ui._end_turn_pulse_active and wz_def_ui._end_turn_alert_mode == "no_ap_all" and end_turn_btn != null, "全军无剩余行动点时，右下角悬浮闪烁提醒条与结束回合按钮高亮脉冲自动激活")

	# 模拟当前选中军团 AP 耗尽，但仍有其他军团可动：验证右下角即时显示闪烁切换提醒 + 报错急促闪烁
	var s_partial := s_noap.duplicate(true)
	if s_partial.player_legions.size() >= 2:
		s_partial.player_legions[0].ap = 0
		s_partial.player_legions[1].ap = 2
		Warzone.commit(s_partial)
		wz_def_ui.selected_actor_kind = "legion"
		wz_def_ui.selected_actor_id = str(s_partial.player_legions[0].id)
		wz_def_ui._rebuild()
		await get_tree().process_frame
		wz_def_ui._process(0.18)
		var partial_badge: Control = wz_def_ui.find_child("EndTurnPulseBadge", true, false)
		check(partial_badge != null and partial_badge.visible and wz_def_ui._end_turn_alert_mode == "actor_spent", "当前选中军团 AP 耗尽且尚有其他军团可动时，右下角立即亮起闪烁切换提醒")
		wz_def_ui._show_notice("该军团本回合行动点（AP）已耗尽", true)
		check(wz_def_ui._end_turn_burst_timer > 0.0, "操作无行动点单位时立即触发右下角急促提醒闪烁")

	# 模拟全部军团 AP 耗尽但仍有未展开机动 MCV 待命：验证右下角切换为军团无行动提醒并激活呼吸闪烁
	var s_mcv_only := s_noap.duplicate(true)
	s_mcv_only.player_mcvs.append({
		"id": "mcv_mobile_test",
		"name": "测试机动基地车",
		"short": "MCV-T",
		"node": "west_hq",
		"deployed": false,
		"ap": 2,
		"max_ap": 2,
		"alive": true
	})
	Warzone.commit(s_mcv_only)
	wz_def_ui._rebuild()
	await get_tree().process_frame
	wz_def_ui._process(0.18)
	var mcv_only_badge: Control = wz_def_ui.find_child("EndTurnPulseBadge", true, false)
	check(mcv_only_badge != null and mcv_only_badge.visible and wz_def_ui._end_turn_pulse_active and wz_def_ui._end_turn_alert_mode == "legions_done_mcv_only", "全军团无行动仅剩未展开机动 MCV 时，右下角自动点亮呼吸闪烁提醒")

	Warzone.commit(s_noap_backup)
	wz_def_ui.queue_free()
	await get_tree().process_frame

	check(Warzone.build_new_mcv("rail_hub"), "在建有战车厂的 MCV 基地生产第 2 辆机动基地车（-$1200）")
	check(Warzone.state.player_mcvs.size() == 2, "玩家现拥有 2 辆 MCV 基地车")
	check(Warzone.recruit_new_legion("rail_hub"), "在建有战车厂的前线基地组建第 3 支独立军团（多线作战）")
	check(Warzone.state.player_legions.size() == 3, "玩家现指挥 3 支独立军团")

	# 触发红松基地 RTS 战斗，验证完整遭遇战建筑 + 5 扇区防御站位真实投影落地 + 损毁精准回写大地图！
	var sim_s := Warzone.state.duplicate(true)
	sim_s.engagements = [{
		"id": "eng_base_proj",
		"kind": "defend_bridge",
		"node": "rail_hub",
		"from_node": "rail_hub",
		"legion_id": "legion_1",
		"enemy_ids": ["e_reserve"],
		"supply_status": "rail",
		"fallback_node": "rail_hub",
		"has_base": true,
		"has_mobile_mcv": false,
		"mobile_mcv_id": "",
		"rts_budget": 400,
		"title": "基地防卫：红松铁路枢纽",
		"resolved": false,
		"outcome": "",
		"summary": ""
	}]
	sim_s.phase = "engagements"
	Warzone.commit(sim_s)
	check(not Warzone.can_cancel_engagement("eng_base_proj"), "敌方来袭防卫战不可取消（仅主动进攻/撤离支持取消并返还 AP）")
	check(Warzone.launch_rts_battle("eng_base_proj", 400), "启动红松 MCV 基地防卫 RTS 战场")

	var proj_scene = load("res://scenes/battle.tscn").instantiate()
	add_child(proj_scene)
	await get_tree().process_frame
	await get_tree().process_frame

	var p_world = proj_scene.battle
	var p_rt = proj_scene.warzone_runtime
	var found_wf := false
	var found_rep = null
	var found_tech := false
	var found_sw := false
	var found_front_cannon := false
	var found_north_sam := false
	var found_south_pill = null
	var tower_count := 0
	for b in p_world.buildings:
		if not is_instance_valid(b) or b.is_dead() or b.side != "ally":
			continue
		var tag := str(b.special.get(Rules.PROJECTED_FAC_TAG, ""))
		var dz := str(b.special.get("warzone_def_zone", ""))
		var dbid := str(b.special.get("warzone_def_bid", ""))
		if tag == "war_factory":
			found_wf = true
		elif tag == "repair_bay":
			found_rep = b
		elif tag == "tech_lab" and str(b.building_id) == "GATECH":
			found_tech = true
		elif tag == "super_weapon" and str(b.building_id) == "GAWEAT":
			found_sw = true
		elif tag == "defense" and str(b.building_id) == "ATESLA":
			tower_count += 1
		if dz == "front" and dbid == "GTGCAN":
			found_front_cannon = true
		elif dz == "north" and dbid == "NASAM":
			found_north_sam = true
		elif dz == "south" and dbid == "GAPILL":
			found_south_pill = b
	var proj_harvs := 0
	for u in p_world.units:
		if p_world.actor_alive(u) and not u.is_queued_for_deletion() and u.side == "ally" and u.is_harvester:
			proj_harvs += 1
	var proj_enemy_blds := 0
	for b in p_world.buildings:
		if is_instance_valid(b) and not b.is_dead() and not b.is_queued_for_deletion() and b.side == "enemy":
			proj_enemy_blds += 1
	check(proj_enemy_blds == 0 and is_equal_approx(float(p_world.enemy_funds), 0.0), "敌军主动来袭防守战中，来袭敌方只有军队：0 敌方兵营与其他建筑、0 敌方资金")
	check(proj_harvs == 1, "基地自建 1 辆采矿车时，RTS 防守战精确部署 1 辆采矿车")
	var test_ref = p_world._place_building("GAREFN", "ally", p_world.player_start() + Vector2(240, -180), true, true)
	check(test_ref != null and str(test_ref.special.get("construction_free_unit", "")) == "", "战区 RTS 现场造精炼厂不白送免费采矿车，必须自己基地造采矿车才可采矿")
	check(found_wf and found_rep != null and tower_count == 2 and found_tech and found_sw, "RTS 战场完整带入全部遭遇战建筑：战车厂、维修厂、双光棱塔、作战实验室（GATECH）与天气控制机（GAWEAT）")
	check(found_front_cannon and found_north_sam and found_south_pill != null, "提前布防的 3 扇区防御站位（前沿巨炮 GTGCAN / 北翼爱国者 NASAM / 南翼碉堡 GAPILL）全部精准投影入 RTS！")

	# 模拟战斗中维修厂与南翼机枪碉堡被敌军炸毁，验证战后同步回写大地图
	found_rep.hp = 0.0
	found_rep._dead = true
	found_south_pill.hp = 0.0
	found_south_pill._dead = true
	p_rt.finish("victory")
	await get_tree().process_frame
	proj_scene.queue_free()
	BattleRequest.reset()
	await get_tree().process_frame

	check(not ("repair_bay" in Rules.node_facilities(Warzone.state, "rail_hub")), "RTS 中被炸毁的维修厂精确回写并从大地图基地移除")
	check("defense" in Rules.node_facilities(Warzone.state, "rail_hub") and "tech_lab" in Rules.node_facilities(Warzone.state, "rail_hub"), "RTS 中幸存的防御阵地与作战实验室在大地图得以保留")
	var post_defs := Rules.node_defense_slots(Warzone.state, "rail_hub")
	check(Rules.node_defense_count(Warzone.state, "rail_hub") == 2 and post_defs.get("south", []).is_empty() and "GTGCAN" in post_defs.get("front", []), "RTS 中被炸毁的南翼碉堡精确移除，幸存的前沿巨炮与北翼爱国者保留回写大地图")

	# 重新补建维修厂验证回合末免费自动回血 35%
	check(Warzone.build_facility("rail_hub", "repair_bay"), "重建维修厂验证自动回血光环")
	var hp_before_turn := Rules.average_hp(Warzone.get_legion("legion_1").units)
	check(Warzone.end_turn(), "推进至第 3 回合触发维修厂免费自动回血")
	var hp_after_turn := Rules.average_hp(Warzone.get_legion("legion_1").units)
	check(hp_after_turn > hp_before_turn, "回合末维修厂光环免费恢复军团耐久（%.0f%% → %.0f%%）" % [hp_before_turn * 100.0, hp_after_turn * 100.0])

	# 验证 MCV 打包迁移后已建车厂与基地设施保留在原地（不跟随 MCV 移动）
	var funds_before_pack := int(Warzone.state.funds)
	var facs_before_pack := Rules.node_facilities(Warzone.state, "rail_hub").duplicate()
	check(Warzone.pack_mcv("mcv_1"), "红松基地 MCV-1 打包起程（已建车厂与基地设施留守原地）")
	check(int(Warzone.state.funds) == funds_before_pack, "MCV 打包不拆毁既有设施（资金不变）")
	check(Rules.node_facilities(Warzone.state, "rail_hub").size() == facs_before_pack.size() and "war_factory" in Rules.node_facilities(Warzone.state, "rail_hub"), "MCV 打包离开后战车工厂与全部既有设施保留在红松枢纽原地（不跟随移动）")
	check(str(Warzone.state.nodes.rail_hub.base_kind) == "" and not bool(Warzone.get_mcv("mcv_1").deployed), "打包后节点清除 MCV 建造厂状态且 MCV-1 恢复机动")

	# 验证「突发防守关卡」：红松枢纽无主力驻守但留有提前布防站位，敌军突袭时自动触发突发阵地坚守战！
	var s_gar := Warzone.state.duplicate(true)
	for leg_g: Dictionary in s_gar.player_legions:
		leg_g.node = "west_hq"
	s_gar.nodes.north_airfield.owner = "enemy"
	s_gar.enemy_forces = [{
		"id": "e_sudden_raid", "name": "铁幕突袭先遣团", "role": "北翼巡逻",
		"faction": "enemy", "node": "north_airfield", "home_node": "north_airfield",
		"last_seen_node": "north_airfield", "last_seen_turn": int(s_gar.turn),
		"intent_node": "rail_hub", "sabotage_cooldown_until": 99,
		"units": [
			{"uid": "sr_1", "id": "HTNK", "hp": 0.7, "rank": 0, "xp": 0.0},
			{"uid": "sr_2", "id": "E2", "hp": 0.7, "rank": 0, "xp": 0.0}
		]
	}]
	Warzone.commit(s_gar)
	var legs_before_gar: int = Warzone.state.player_legions.size()
	check(Warzone.end_turn(), "推进回合测试无主力预建防线遭敌军突发偷袭")
	var gar_eng := Warzone.active_engagement()
	check(str(Warzone.state.phase) == "engagements" and bool(gar_eng.get("is_garrison_defense", false)) and str(gar_eng.get("node", "")) == "rail_hub", "无主力但有预建防御站位的红松节点遭袭，自动触发「突发阵地坚守战」")
	check(Warzone.resolve_auto(str(gar_eng.get("id", ""))), "突发阵地坚守战可正常自动结算")
	var has_temp_left := false
	for leg_chk: Dictionary in Warzone.state.player_legions:
		if bool(leg_chk.get("temp_garrison", false)):
			has_temp_left = true
	check(not has_temp_left and Warzone.state.player_legions.size() == legs_before_gar, "突发防守战结算后临时阵地守备连自动清理，不占用玩家编制")

	# 5. 闭环 B：苏军编制 + 断供 RTS 战术撤离分支
	print("--- 开始验证闭环 B：苏军编制与断供 RTS 撤离分支 ---")
	check(Warzone.start_new(WorldMap.FACTION_SOVIET, 20261201), "使用苏军编制新开战区")
	check(Warzone.move_or_attack_legion("legion_1", "rail_hub"), "苏军第一装甲集群进攻红松枢纽")
	var wz_auto_ui = load("res://scenes/warzone.tscn").instantiate()
	add_child(wz_auto_ui)
	await get_tree().process_frame
	var auto_eid := str(Warzone.state.engagements[0].id)
	wz_auto_ui._trigger_auto_battle_with_animation(auto_eid)
	await get_tree().process_frame
	check(not Warzone.last_auto_resolve_result.is_empty() and str(Warzone.state.phase) == "active", "点击「自动战斗」同步真实结算并记录战果摘要")
	check(is_instance_valid(wz_auto_ui._auto_battle_overlay) and wz_auto_ui.map_canvas.stage_3d._fx_items.size() > 0, "自动战斗同时启动中央双军炮火实景演播面板与 3D 沙盘炮火特效")
	await get_tree().process_frame
	var ov_node: Control = wz_auto_ui._auto_battle_overlay
	var vp_rect: Rect2 = ov_node.get_viewport_rect()
	var ov_dim := ov_node.find_child("AutoBattleDim", true, false) as Control
	var ov_card := ov_node.find_child("AutoBattleCard", true, false) as Control
	var ov_arena := ov_node.find_child("AutoBattleArena", true, false) as Control
	check(ov_node.size.x >= vp_rect.size.x - 2.0 and ov_node.size.y >= vp_rect.size.y - 2.0, "自动战斗演播根节点铺满视口而非坍缩为 0x0 飞向左上角（size=%s, vp=%s）" % [str(ov_node.size), str(vp_rect.size)])
	check(is_instance_valid(ov_dim) and ov_dim.size.x >= vp_rect.size.x - 2.0 and ov_dim.size.y >= vp_rect.size.y - 2.0, "自动战斗全屏暗化遮罩完整覆盖视口")
	if is_instance_valid(ov_card):
		var card_rect: Rect2 = ov_card.get_global_rect()
		var center_err: float = (card_rect.get_center() - vp_rect.get_center()).length()
		check(card_rect.position.x > 0.0 and card_rect.position.y > 0.0 and card_rect.end.x < vp_rect.size.x and card_rect.end.y < vp_rect.size.y and center_err <= 2.5, "自动战斗演播主面板精确居中在屏幕内无左上角裁切（rect=%s, vp=%s, err=%.2f）" % [str(card_rect), str(vp_rect.size), center_err])
	else:
		check(false, "自动战斗演播主面板 AutoBattleCard 应存在")
	check(is_instance_valid(ov_arena) and ov_arena.size.x >= 700.0 and ov_arena.size.y >= 280.0, "自动战斗交火画布正常展开（arena=%s）" % [str(ov_arena.size) if is_instance_valid(ov_arena) else "null"])
	wz_auto_ui._auto_battle_overlay.skip_or_confirm()
	check(wz_auto_ui._auto_battle_overlay.is_finished(), "自动战斗动画按 Space/跳过可瞬间定格至真实战果")
	wz_auto_ui._auto_battle_overlay.skip_or_confirm()
	await get_tree().process_frame
	check(not is_instance_valid(wz_auto_ui._auto_battle_overlay), "确认战果后自动战斗演播面板正常关闭释放")
	wz_auto_ui.queue_free()
	await get_tree().process_frame
	if str(Warzone.state.nodes.rail_hub.owner) != "ally":
		var fix_s := Warzone.state.duplicate(true)
		fix_s.nodes.rail_hub.owner = "ally"
		Warzone.get_legion("legion_1", fix_s).node = "rail_hub"
		Warzone.commit(fix_s)
	check(Warzone.end_turn(), "结束第 1 回合使敌方破袭群炸毁铁桥导致红松断供")
	check(bool(Warzone.state.nodes.iron_bridge.bridge_broken), "苏军分支铁河大桥被敌军炸毁")
	check(Warzone.evacuate_legion("legion_1"), "断供中的苏军发起战术撤离")
	check(str(Warzone.state.phase) == "engagements" and str(Warzone.state.engagements[0].kind) == "evacuate", "正确触发 evacuate 撤离战")

	var evac_eng: Dictionary = Warzone.state.engagements[0]
	check(Warzone.launch_rts_battle(str(evac_eng.id), 500), "尝试带资金进断供撤离战（应强制锁 0 拨款）")
	var evac_scene = load("res://scenes/battle.tscn").instantiate()
	add_child(evac_scene)
	await get_tree().process_frame
	await get_tree().process_frame

	var evac_world = evac_scene.battle
	var evac_rt = evac_scene.warzone_runtime
	var evac_enemy_blds := 0
	for b in evac_world.buildings:
		if is_instance_valid(b) and not b.is_dead() and not b.is_queued_for_deletion() and b.side == "enemy":
			evac_enemy_blds += 1
	check(evac_enemy_blds == 0, "断供撤离战中，追击敌方只有军队：0 敌方建筑")
	check(is_equal_approx(float(evac_world.funds), 0.0), "断供撤离战强制锁死战场资金为 0")
	check(not Rules.production_block_reason("ally").is_empty(), "断供撤离战前线生产已被规则锁死")
	var evac_allies: Array = evac_rt.alive_member_units()
	var extracted_uids: Array = []
	for i in maxi(1, evac_allies.size() - 1):
		evac_allies[i].position = evac_rt.evacuate_point
		extracted_uids.append(str(evac_allies[i].special.get(Rules.UID_TAG, "")))
	evac_rt.finish("evacuated", extracted_uids)
	await get_tree().process_frame
	evac_scene.queue_free()
	BattleRequest.reset()
	await get_tree().process_frame

	var evac_leg1 := Warzone.get_legion("legion_1")
	check(str(Warzone.state.phase) == "active", "主动撤离不判战役失败并立即返回大地图可操作态")
	check(str(evac_leg1.node) == "north_depot" and evac_leg1.units.size() == extracted_uids.size(), "精确带回撤离区内 %d 个苏军编队至安全节点" % extracted_uids.size())

	# 5b. 验证敌方要塞（fortress：仅防塔+电厂，无兵营/建造厂/战车厂/精炼厂）与敌方总司令部（hq：完整基地）区分
	var fort_s := Warzone.state.duplicate(true)
	fort_s.engagements = [{
		"id": "eng_fort_check",
		"kind": "assault",
		"node": "east_bastion",
		"from_node": "mid_bastion",
		"legion_id": "legion_1",
		"enemy_ids": ["e_reserve"],
		"supply_status": "rail",
		"fallback_node": "mid_bastion",
		"has_base": false,
		"has_mobile_mcv": false,
		"mobile_mcv_id": "",
		"rts_budget": 0,
		"title": "要塞攻坚：黑铁要塞",
		"resolved": false,
		"outcome": "",
		"summary": ""
	}]
	fort_s.phase = "engagements"
	Warzone.commit(fort_s)
	check(Warzone.launch_rts_battle("eng_fort_check", 0), "启动敌方重装要塞攻坚 RTS 战场")
	var fort_scene = load("res://scenes/battle.tscn").instantiate()
	add_child(fort_scene)
	await get_tree().process_frame
	await get_tree().process_frame
	var f_world = fort_scene.battle
	var f_rt = fort_scene.warzone_runtime
	var fort_prod_blds := 0
	var fort_def_blds := 0
	for b in f_world.buildings:
		if not is_instance_valid(b) or b.is_dead() or b.is_queued_for_deletion() or b.side != "enemy":
			continue
		if str(b.building_id) in ["GACNST", "NACNST", "GAPILE", "NAHAND", "GAWEAP", "NAWEAP", "GAREFN", "NAREFN"]:
			fort_prod_blds += 1
		if bool(b.special.get("warzone_enemy_fort_def", false)):
			fort_def_blds += 1
	f_rt._process(0.5)
	check(f_rt.enemy_base_mode == "forward_base" and fort_prod_blds >= 3 and fort_def_blds == 3 and not f_world.ended, "敌方重装要塞按 V4 副大本营部署副建造厂+兵营+车厂+3 座防塔+双电厂且不误判速胜")
	f_rt.finish("evacuated")
	await get_tree().process_frame
	fort_scene.queue_free()
	BattleRequest.reset()
	await get_tree().process_frame

	var hq_s := Warzone.state.duplicate(true)
	hq_s.engagements = [{
		"id": "eng_hq_check",
		"kind": "assault",
		"node": "east_hq",
		"from_node": "citadel_bridge",
		"legion_id": "legion_1",
		"enemy_ids": ["e_hq_guard"],
		"supply_status": "rail",
		"fallback_node": "citadel_bridge",
		"has_base": false,
		"has_mobile_mcv": false,
		"mobile_mcv_id": "",
		"rts_budget": 0,
		"title": "总攻：铁幕战区司令部",
		"resolved": false,
		"outcome": "",
		"summary": ""
	}]
	hq_s.phase = "engagements"
	Warzone.commit(hq_s)
	check(Warzone.launch_rts_battle("eng_hq_check", 0), "启动敌方总司令部总攻 RTS 战场")
	var hq_scene = load("res://scenes/battle.tscn").instantiate()
	add_child(hq_scene)
	await get_tree().process_frame
	await get_tree().process_frame
	var h_rt = hq_scene.warzone_runtime
	check(h_rt.enemy_base_mode == "hq" and h_rt.enemy_has_hq_target and h_rt._tagged_building("enemy_hq") != null, "进攻敌方总司令部（east_hq）保留完整总司令部基地并标记核心指挥部目标")
	h_rt.finish("evacuated")
	await get_tree().process_frame
	hq_scene.queue_free()
	BattleRequest.reset()
	await get_tree().process_frame

	# 6. 验证永久解锁状态不可被意外关闭并清理测试存档
	GM.cmd_set_warzone_slg_unlocked(false)
	check(GM.is_warzone_slg_unlocked(), "「战区指挥」SLG 模式保持永久解锁开放状态")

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

func _count_nodes_of_type(root: Node, cls_name: String) -> int:
	if root == null:
		return 0
	var n := 1 if root.is_class(cls_name) else 0
	for child in root.get_children():
		n += _count_nodes_of_type(child, cls_name)
	return n

func _all_sprite3d_full_billboard(root: Node) -> bool:
	if root == null:
		return true
	if root is Sprite3D and (root as Sprite3D).billboard != BaseMaterial3D.BILLBOARD_ENABLED:
		return false
	for child in root.get_children():
		if not _all_sprite3d_full_billboard(child):
			return false
	return true

func _count_script_nodes(root: Node, script_path: String) -> int:
	if root == null:
		return 0
	var sc = root.get_script()
	var n := 1 if (sc != null and str(sc.resource_path) == script_path) else 0
	for child in root.get_children():
		n += _count_script_nodes(child, script_path)
	return n

func _has_skinned_model_view(root: Node, target_id: String, target_skin: int) -> bool:
	if root == null:
		return false
	var sc = root.get_script()
	if sc != null and str(sc.resource_path) == "res://scripts/warzone/unit_model_view.gd":
		if str(root.entity_id) == target_id and int(root.equipped_skin_code_val) == target_skin:
			if root.material is ShaderMaterial and int((root.material as ShaderMaterial).get_shader_parameter("unit_skin")) == target_skin:
				return true
	for child in root.get_children():
		if _has_skinned_model_view(child, target_id, target_skin):
			return true
	return false
