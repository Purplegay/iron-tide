extends Node
## 《铁潮：战区指挥》实景地图自由放置防御工事专项无头回归验证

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

func _find_legal_spot(ed, bid: String, origin: Vector2, toward: Vector2, perp: Vector2) -> Vector2:
	for r in [160.0, 240.0, 320.0, 420.0, 520.0]:
		for lat in [0.0, 120.0, -120.0, 240.0, -240.0, 360.0, -360.0]:
			var cand: Vector2 = origin + toward * r + perp * lat
			var chk: Dictionary = ed.check_placement_at(bid, cand)
			if bool(chk.get("ok", false)):
				return cand
	return Vector2.INF

func _run() -> void:
	print("=== 开始《铁潮：战区指挥》实景地图自由布防端到端回归 ===")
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
	check(Warzone.start_new(WorldMap.FACTION_ALLIED, 20261205), "开局创建盟军战区存档")

	# 1. 验证大地图环形菜单与防御弹窗入口
	var wz_ui = load("res://scenes/warzone.tscn").instantiate()
	add_child(wz_ui)
	await get_tree().process_frame
	wz_ui.selected_node = "west_mine"
	wz_ui.show_defense_popup = true
	wz_ui._rebuild()
	await get_tree().process_frame

	var enter_btn: Button = wz_ui.find_child("EnterDefenseMapBtn", true, false)
	check(enter_btn != null and not enter_btn.disabled, "防御建造弹窗顶部存在可点击的「进入地图自由放置」按钮")

	# 先在旧 5 扇区弹窗里快捷放 1 座机枪碉堡，验证进图时自动无缝迁移
	var funds_init := int(Warzone.state.funds)
	check(Warzone.build_defense("west_mine", "north", "GAPILL"), "先在旧北翼槽位快捷建造 1 座机枪碉堡（-$150）")
	check(int(Warzone.state.funds) == funds_init - 150, "快捷建造正确扣除 150 资金")
	wz_ui.queue_free()
	await get_tree().process_frame

	# 2. 进入「灰岩矿区」真实 RTS 地图布防编辑器
	check(Warzone.launch_defense_editor("west_mine"), "调用 launch_defense_editor 启动灰岩矿区实景地图布防")
	check(str(Warzone.state.phase) == "active", "进入实景布防不锁定战区 phase（仍为 active）")
	check(Rules.editor_active(), "BattleRequest 正确激活 warzone_defense_editor 上下文")

	var editor_scene = load("res://scenes/battle.tscn").instantiate()
	add_child(editor_scene)
	await get_tree().process_frame
	await get_tree().process_frame

	var world = editor_scene.battle
	var ed = editor_scene.warzone_editor_runtime
	var hud = editor_scene.hud
	check(world.warzone_defense_editor == true and ed != null, "battle.tscn 成功进入实景布防编辑器模式并挂载 defense_editor_runtime")
	check(world.skirmish_ai == null, "实景布防模式下未启动敌方 AI")
	var enemy_cnt := 0
	for u in world.units:
		if is_instance_valid(u) and not u.is_queued_for_deletion():
			enemy_cnt += 1
	for b in world.buildings:
		if is_instance_valid(b) and not b.is_queued_for_deletion() and b.side == "enemy":
			enemy_cnt += 1
	check(enemy_cnt == 0, "实景布防地图已清理全部敌方建筑与默认单位")
	check(not hud.prod_panel.visible and not hud._topbar.visible and hud._minimap_frame.visible, "常规战斗顶栏与建造侧栏已隐藏，仅保留小地图")
	check(editor_scene.find_child("DefenseEditorTopBar", true, false) != null and editor_scene.find_child("DefenseEditorDock", true, false) != null, "专属实景布防顶栏与底部防御建造坞成功挂载")

	# 验证旧 5 扇区快捷防塔已自动无缝迁移为带坐标的 defense_placements
	var migrated_places := Rules.node_defense_placements(Warzone.state, "west_mine")
	var remaining_slots := Rules.node_defense_slots(Warzone.state, "west_mine")
	check(migrated_places.size() == 1 and remaining_slots.is_empty() and Rules.node_defense_count(Warzone.state, "west_mine") == 1, "旧 5 扇区快捷防御进图后自动免费迁移为实景坐标记录且不重复计数")
	var migrated_uid := str(migrated_places[0].uid)

	# 验证敌军集结禁建区拦阻
	var bad_chk: Dictionary = ed.check_placement_at("GAPILL", ed.enemy_hq_pos)
	check(not bool(bad_chk.get("ok", true)) and "敌军" in str(bad_chk.get("reason", "")), "敌军来袭集结禁建区正确阻止贴脸堵门建造")

	# 3. 实景地图精确坐标放置 1 座机枪碉堡 + 1 组旋转 4 段围墙阵 + 1 座临时爱国者防空塔
	var perp := Vector2(-ed.toward_enemy.y, ed.toward_enemy.x)
	var spot_pill := _find_legal_spot(ed, "GAPILL", ed.ally_hq_pos, ed.toward_enemy, perp)
	check(spot_pill.is_finite(), "在灰岩矿区实景地图找到机枪碉堡合法空地")
	var funds_before_pill := int(Warzone.state.funds)
	var placed_pill: Dictionary = ed.try_place_at("GAPILL", spot_pill)
	check(not placed_pill.is_empty() and int(Warzone.state.funds) == funds_before_pill - 150, "实景放置机枪碉堡成功并实时扣除 150 资金")
	var pill_uid := str(placed_pill.uid)
	var pill_pos := Vector2(float(placed_pill.x), float(placed_pill.y))

	ed.wall_dir = 1
	var spot_wall := _find_legal_spot(ed, "GAWALL", ed.ally_hq_pos + perp * 160.0, ed.toward_enemy, perp)
	check(spot_wall.is_finite(), "在灰岩矿区实景地图找到旋转 4 段围墙阵合法空地")
	var funds_before_wall := int(Warzone.state.funds)
	var placed_wall: Dictionary = ed.try_place_at("GAWALL", spot_wall)
	check(not placed_wall.is_empty() and int(placed_wall.get("wall_dir", -1)) == 1 and int(Warzone.state.funds) == funds_before_wall - 110, "实景放置 45° 旋转 4 段围墙阵成功并扣除 110 资金")
	var wall_uid := str(placed_wall.uid)
	var wall_group: Array = ed.placed_buildings_by_uid.get(wall_uid, [])
	check(wall_group.size() == 4, "围墙阵在实景地图上精确落成 4 段真实围墙且归属同一 uid")

	# 临时放 1 座爱国者再立即拆除，验证本次新建 100% 全额退款
	var spot_sam := _find_legal_spot(ed, "NASAM", ed.ally_hq_pos - perp * 160.0, ed.toward_enemy, perp)
	check(spot_sam.is_finite(), "找到爱国者飞弹合法测试空地")
	var funds_before_sam := int(Warzone.state.funds)
	var placed_sam: Dictionary = ed.try_place_at("NASAM", spot_sam)
	check(not placed_sam.is_empty() and int(Warzone.state.funds) == funds_before_sam - 220, "实景放置爱国者飞弹成功（-$220）")
	var refund_new: int = ed.try_demolish_uid(str(placed_sam.uid))
	check(refund_new == 220 and int(Warzone.state.funds) == funds_before_sam, "本次进图新建的防御当场拆除按 100% 全额退款（+$220）")

	# 拆除旧迁移来的防御塔，验证按 70% 退款
	var funds_before_old_del := int(Warzone.state.funds)
	var refund_old: int = ed.try_demolish_uid(migrated_uid)
	check(refund_old == 105 and int(Warzone.state.funds) == funds_before_old_del + 105, "历史已有防御拆除按 70% 回收资金（+$105）")
	check(Rules.node_defense_count(Warzone.state, "west_mine") == 2, "拆除后灰岩矿区精确保留 2 处实景布防（机枪碉堡 + 4 段围墙阵）")

	# 关闭编辑器
	editor_scene.queue_free()
	BattleRequest.reset()
	await get_tree().process_frame

	# 4. 触发灰岩矿区真实 RTS 防守战，验证 100% 按精确坐标落地 + 战损回写！
	var sim_s := Warzone.state.duplicate(true)
	sim_s.engagements = [{
		"id": "eng_west_mine_def",
		"kind": "defend_bridge",
		"node": "west_mine",
		"from_node": "west_mine",
		"legion_id": "legion_1",
		"enemy_ids": [str(sim_s.enemy_forces[0].id)],
		"supply_status": "road",
		"fallback_node": "west_hq",
		"has_base": false,
		"has_mobile_mcv": false,
		"mobile_mcv_id": "",
		"rts_budget": 0,
		"title": "实景防线检验：灰岩矿区防守战",
		"resolved": false,
		"outcome": "",
		"summary": ""
	}]
	sim_s.phase = "engagements"
	Warzone.commit(sim_s)
	check(Warzone.launch_rts_battle("eng_west_mine_def", 0), "启动灰岩矿区真实 RTS 防守战")

	var battle_scene = load("res://scenes/battle.tscn").instantiate()
	add_child(battle_scene)
	await get_tree().process_frame
	await get_tree().process_frame

	var b_world = battle_scene.battle
	var b_rt = battle_scene.warzone_runtime
	var found_pill = null
	var found_walls := 0
	for b in b_world.buildings:
		if not is_instance_valid(b) or b.is_dead() or b.side != "ally":
			continue
		var duid := str(b.special.get("warzone_def_uid", ""))
		if duid == pill_uid:
			found_pill = b
		elif duid == wall_uid:
			found_walls += 1
	check(found_pill != null, "实战 RTS 成功按 uid 落地玩家在实景地图手摆的机枪碉堡")
	if found_pill != null:
		var pos_err: float = found_pill.global_position.distance_to(pill_pos)
		check(pos_err <= 2.0, "实战机枪碉堡坐标与玩家手摆精确位置一致（误差 %.2f px）" % pos_err)
	check(found_walls == 4, "实战 RTS 完整按 45° 旋转方向投影 4 段围墙阵（实际 %d 段）" % found_walls)

	# 模拟战斗中机枪碉堡被击毁，围墙阵幸存 → 结算后精准回写大地图
	found_pill.hp = 0.0
	found_pill._dead = true
	b_rt.finish("victory")
	await get_tree().process_frame
	battle_scene.queue_free()
	BattleRequest.reset()
	await get_tree().process_frame

	var post_places := Rules.node_defense_placements(Warzone.state, "west_mine")
	check(post_places.size() == 1 and str(post_places[0].uid) == wall_uid, "战损精准回写：被毁的实景机枪碉堡已移除，幸存的围墙阵原坐标保留")

	# 5. 验证返回大地图后 3D 沙盘汇总与弹窗显示正常
	var wz_back = load("res://scenes/warzone.tscn").instantiate()
	add_child(wz_back)
	await get_tree().process_frame
	var summary := Rules.node_defense_zone_summary(Warzone.state, "west_mine")
	var sum_cnt := 0
	for z in summary:
		sum_cnt += (summary[z] as Array).size()
	check(sum_cnt == 1, "3D 沙盘防御汇总接口正确包含实景放置工事")
	wz_back.queue_free()
	await get_tree().process_frame

	print("=== 实景地图自由布防专项回归完成：%d 通过 / %d 失败 ===" % [_passed, _failed])
	get_tree().quit(0 if _failed == 0 else 1)
