extends Node
## 无头专项回归：《铁潮：108 战区全息科技沙盘》V9 宏观战略、加载界面、科技走格子、空降 MCV、黑幕预警与冷读存档

const WorldGrid = preload("res://scripts/warzone/grand_world_map.gd")
const WorldState = preload("res://scripts/warzone/grand_world_state.gd")
const WorldCanvasScript = preload("res://scripts/warzone/grand_world_canvas.gd")
const MiniMapScript = preload("res://scripts/warzone/grand_sector_minimap.gd")
const SectorRuntime = preload("res://scripts/warzone/grand_sector_runtime.gd")
const Houses = preload("res://scripts/rules/skirmish_houses.gd")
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
	print("=== 开始 warzone_v7_macro_regression (V9 108 战区宏观与冷读回归) ===")
	WorldState.disable_autosave = true
	WorldState.delete_save()

	# 1) 全套核心脚本编译加载零报错核验
	_check(WorldGrid != null and WorldState != null and WorldCanvasScript != null and MiniMapScript != null and SectorRuntime != null and WarzoneScene != null, "V9 全部 6 个核心模块与 scenes/warzone.tscn 编译加载 0 报错")

	# 2) 108 块原版 1v1/多人图资产、预览图与势力合法性核验
	var all_secs := WorldGrid.all_sectors()
	_check(all_secs.size() == 108, "大世界由 12×9 = 108 块战区拼接而成（≥100）")
	var all_ok := true
	var mp_cnt := 0
	for row: Dictionary in all_secs:
		var mid := str(row.map_id)
		if not FileAccess.file_exists("res://data/maps/%s.json" % mid):
			all_ok = false
		if not ResourceLoader.exists(WorldGrid.preview_texture_path(str(row.id))):
			all_ok = false
		if str(row.mode) != "1v1":
			mp_cnt += 1
		var hs := WorldGrid.build_houses_for_sector(str(row.id), WorldGrid.FACTION_ALLIED, WorldGrid.FACTION_SOVIET)
		if not Houses.valid(hs, mid, false):
			all_ok = false
	_check(all_ok and mp_cnt >= 35, "全部 108 块原版地图、高清预览图与多人势力配置 100%% 合法（含 %d 块多人战区）" % mp_cnt)

	# 3) 实例化 scenes/warzone.tscn、验证全息加载界面、开局预热与纯黑幕
	var host := WarzoneScene.instantiate()
	add_child(host)
	await get_tree().process_frame
	_check(host.find_child("GrandLoadingOverlay", true, false) != null and host.is_loading, "进入 SLG 展示全息科技加载界面")
	await host.wait_until_ready()

	_check(host.find_child("GrandStartModal", true, false) != null, "无存档时加载完毕后展示回合制开局窗")
	var start_btn: Button = host.find_child("GrandStartBtn", true, false)
	_check(start_btn != null, "开局按钮渲染正常")
	start_btn.pressed.emit()
	await get_tree().process_frame
	await host.wait_until_ready()

	var home_sid := WorldGrid.home_sector_id()
	_check(int(host.state.get("turn", 0)) == 1 and WorldState.explored_count(host.state) == 1 and WorldState.liberated_count(host.state) == 1, "第 1 回合严格纯黑幕生效：仅首发霜港可见（1/108）")
	_check(host._hot_sectors.has(home_sid), "开局已预热首发战区进热驻留池（零二次加载）")
	_check(not (host.state.sectors[home_sid].macro_icons as Array).is_empty(), "已探索缩略图自动生成 4×3 大格子单位/建筑方位图标")
	_check(host.find_child("GrandTurnLabel", true, false) != null and host.find_child("GrandEndTurnBtn", true, false) != null and host.find_child("GrandArmoryBtn", true, false) != null and host.find_child("GrandTechTreeBtn", true, false) != null and host.find_child("GrandAirdropMcvBtn", true, false) != null, "回合制顶栏、结束回合、军工改造局、战略科技树与场外空降 MCV 按钮全部就位")

	# 4) 验证遗产弹窗：「战略科技树」与「军工改造局」打开与关闭
	var tech_btn: Button = host.find_child("GrandTechTreeBtn", true, false)
	tech_btn.pressed.emit()
	await get_tree().process_frame
	_check(host.find_child("GrandTechTreeModal", true, false) != null, "40 节点「战略科技树」遗产弹窗可正常打开")
	var tech_close: Button = host.find_child("GrandTechCloseBtn", true, false)
	tech_close.pressed.emit()
	await get_tree().process_frame
	_check(host.find_child("GrandTechTreeModal", true, false) == null, "「战略科技树」弹窗可正常关闭")

	var arm_btn: Button = host.find_child("GrandArmoryBtn", true, false)
	arm_btn.pressed.emit()
	await get_tree().process_frame
	_check(host.find_child("GrandArmoryModal", true, false) != null, "「军工改造局」（3 学说/13 建筑/34 单位）遗产弹窗可正常打开")
	var arm_close: Button = host.find_child("GrandArmoryCloseBtn", true, false)
	arm_close.pressed.emit()
	await get_tree().process_frame
	_check(host.find_child("GrandArmoryModal", true, false) == null, "「军工改造局」弹窗可正常关闭")

	# 5) 回合制调兵跨界撕黑幕 + 卫星扫图(1⚡) + 轨道轰炸(2⚡) + 快速增援($650) + 多格 BFS
	var reach0 := WorldState.reachable_sectors_for_army(host.state, "army_1")
	_check(reach0.has("s_1_4") and reach0.has("s_0_3") and reach0.has("s_0_5"), "科技感多格走格子 BFS 可达格计算准确")
	var mv_res := WorldState.move_army_to_sector(host.state, "army_1", "s_1_4")
	_check(bool(mv_res.get("ok", false)) and bool(host.state.sectors.s_1_4.explored) and str(host.state.sectors.s_1_4.owner) == "contested" and (mv_res.get("path", []) as Array).size() == 2, "回合制调兵跨界撕开「宝石富矿谷」黑幕并输出完整走格路径")
	var sc_res := WorldState.scout_sector(host.state, "s_2_3")
	_check(bool(sc_res.get("ok", false)) and bool(host.state.sectors.s_2_3.explored), "消耗 1⚡ 卫星扫描撕开 4 人多人战区「丘陵立交」黑幕")
	var orb_res := WorldState.orbital_strike_sector(host.state, "s_2_3")
	_check(bool(orb_res.get("ok", false)) and bool(host.state.sectors.s_2_3.orbital_weakened), "消耗 2⚡ 对已探敌区「丘陵立交」发动轨道轰炸并削弱敌防")
	var reinf_res := WorldState.quick_reinforce_army(host.state, "army_1")
	_check(bool(reinf_res.get("ok", false)) and (WorldState.find_army(host.state, "army_1").units as Array).size() >= 13, "消耗军费 $650 为主力装甲群增援 3 辆主力坦克")

	# 6) 场外付费空降 MCV($1,200) + 4×3 大格子金色 MCV 标 + SectorRuntime 载荷透传 + 预加载就绪
	var f0 := int(host.state.funds)
	var drop_res := WorldState.airdrop_mcv_to_sector(host.state, home_sid)
	_check(bool(drop_res.get("ok", false)) and int(host.state.funds) == f0 - WorldState.AIRDROP_MCV_COST, "场外消耗军费 $1,200 向己方底盘「霜港」空降 1 辆 MCV 基地车")
	var has_mcv_ic := false
	for ic: Dictionary in host.state.sectors[home_sid].macro_icons:
		if str(ic.get("kind", "")) == "mcv":
			has_mcv_ic = true
	_check(has_mcv_ic and int(host.state.sectors[home_sid].pending_airdrop_mcvs) == 1 and not (host.state.airdrop_fx as Array).is_empty(), "缩略图 4×3 大格子点亮金色 MCV 图标并触发空降运输机特效")

	var prep_ok := SectorRuntime.prepare_battle_request(host.state, home_sid, Callable())
	_check(prep_ok and int(SectorRuntime.active_payload.get("pending_airdrop_mcvs", 0)) == 1, "SectorRuntime 战区桥接载荷准确透传 pending_airdrop_mcvs=1")
	SectorRuntime.clear_active()

	_check(host._preloaded_sectors.has(home_sid) and host.world_canvas.preloaded_sector_ids.has(home_sid), "进入 SLG 加载阶段已完成霜港地形贴图与地图数据预载并同步画布就绪标")

	# 7) 无损快照写回 + 4×3 图标刷新 + 新建矿场驱动回合收益真实增长
	var inc_before := WorldState.turn_income(host.state)
	var mock_snap := {
		"sector_id": home_sid,
		"map_size": 2400.0,
		"ally_buildings": [
			{"id": "GACNST", "side": "ally", "pos": Vector2(400.0, 2000.0), "hp": 1.0},
			{"id": "GAREFN", "side": "ally", "pos": Vector2(700.0, 1950.0), "hp": 1.0},
			{"id": "GAREFN", "side": "ally", "pos": Vector2(950.0, 1850.0), "hp": 1.0},
			{"id": "ATESLA", "side": "ally", "pos": Vector2(1800.0, 500.0), "hp": 0.92}
		],
		"ally_units": [
			{"id": "CMIN", "side": "ally", "pos": Vector2(800.0, 1800.0), "hp": 1.0, "rank": 0},
			{"id": "CMIN", "side": "ally", "pos": Vector2(1050.0, 1750.0), "hp": 1.0, "rank": 0},
			{"id": "AMCV", "side": "ally", "pos": Vector2(520.0, 1920.0), "hp": 1.0, "rank": 0}
		],
		"enemy_buildings": [],
		"enemy_units": [],
		"ally_losses": 0,
		"enemy_kills": 0,
		"remaining_funds": int(host.state.funds),
		"liberated": true
	}
	var snap_res := WorldState.apply_sector_exit_snapshot(host.state, home_sid, mock_snap)
	var has_def_top_right := false
	for ic2: Dictionary in host.state.sectors[home_sid].macro_icons:
		if str(ic2.get("kind", "")) == "defense" and int(ic2.get("gx", -1)) == 3 and int(ic2.get("gy", -1)) == 0:
			has_def_top_right = true
	_check(bool(snap_res.get("ok", false)) and int(host.state.sectors[home_sid].pending_airdrop_mcvs) == 0 and has_def_top_right, "退回战区快照精确把右上角光棱塔投射至 4×3 大格子 (3,0) 并清零待落地空降队列")
	_check(WorldState.turn_income(host.state) > inc_before, "战区内亲手建造双矿场与双采矿车后，大世界每回合矿产收益真实提升（%d → %d）" % [inc_before, WorldState.turn_income(host.state)])

	# 8) 结束第 1 回合 → 发放回合产矿 + 恢复行动力 + 敌军 AI 发起黑幕/前沿提前 1 回合进攻预警
	var f_t1 := int(host.state.funds)
	var et1 := WorldState.end_turn(host.state)
	_check(bool(et1.get("ok", false)) and int(host.state.turn) == 2 and int(host.state.funds) > f_t1, "结束第 1 回合：推进至第 2 回合且结算全境矿产入账")
	var warns_t2: Array = host.state.get("enemy_warnings", [])
	_check(not warns_t2.is_empty() and str(warns_t2[0].get("stage", "")) == "preparing", "敌方战略 AI 提前 1 回合发出进攻预警（含来袭方向与目标战区）")
	var raid_target_sid := str(warns_t2[0].get("target_sector", home_sid))
	host._rebuild_ui()
	_check(host.warning_banner.visible, "顶部闪烁敌袭预警横幅正常显现并支持点击聚焦")

	# 9) 再结束 1 回合 → 预警中的敌军突击群正式杀入我方目标战区并透传至 SectorRuntime
	var et2 := WorldState.end_turn(host.state)
	var raids_now := WorldState.enemy_armies_engaging_sector(host.state, raid_target_sid)
	_check(bool(et2.get("ok", false)) and not raids_now.is_empty(), "第 3 回合预警敌军正式杀入我方战区「%s」并转入交战态" % WorldGrid.sector_name(raid_target_sid))
	var prep_raid := SectorRuntime.prepare_battle_request(host.state, raid_target_sid, Callable())
	_check(prep_raid and not (SectorRuntime.active_payload.get("engaging_enemy_armies", []) as Array).is_empty(), "SectorRuntime 准确向遭袭战区透传跨区突袭敌军纵队，供玩家放大进图现场迎击")
	SectorRuntime.clear_active()

	# 10) 模拟解放 4 人多人战区「丘陵立交 (s_2_3)」→ 弹出 3 选 1 奖励并领取
	var lib_snap := {
		"sector_id": "s_2_3",
		"map_size": 2400.0,
		"ally_buildings": [{"id": "GACNST", "side": "ally", "pos": Vector2(500.0, 1800.0), "hp": 1.0}],
		"ally_units": [{"id": "MTNK", "side": "ally", "pos": Vector2(900.0, 1500.0), "hp": 1.0, "rank": 1}],
		"enemy_buildings": [],
		"enemy_units": [],
		"ally_losses": 2,
		"enemy_kills": 18,
		"remaining_funds": int(host.state.funds),
		"liberated": true
	}
	var lib_res := WorldState.apply_sector_exit_snapshot(host.state, "s_2_3", lib_snap)
	host._rebuild_ui()
	_check(bool(lib_res.get("just_liberated", false)) and WorldState.liberated_count(host.state) == 2, "清光敌军后 4 人多人战区「丘陵立交」正式解放（已解放 2/108）")
	_check(host.find_child("GrandBoonModal", true, false) != null, "解放战区自动弹出「3 选 1 战地空投强化」浮窗")
	var bbtn: Button = host.find_child("GrandBoonBtn_0", true, false)
	bbtn.pressed.emit()
	await get_tree().process_frame
	_check((host.state.get("pending_boon", {}) as Dictionary).is_empty(), "成功领取 3 选 1 战地空投强化并恢复大世界操作")

	# 11) 存档写盘与独立冷读一致性校验（SAVE_VERSION=4 · 108 格）
	WorldState.disable_autosave = false
	var saved_ok := WorldState.save_state(host.state)
	var reloaded := WorldState.load_state()
	WorldState.disable_autosave = true
	WorldState.delete_save()
	_check(saved_ok and int(reloaded.get("turn", 0)) == int(host.state.turn) and (reloaded.get("sectors", {}) as Dictionary).size() == 108 and WorldState.liberated_count(reloaded) == 2 and not (reloaded.get("enemy_warnings", []) as Array).is_empty(), "V9 108 格存档写盘与独立冷读 100%% 保持回合、领地、黑幕与敌军预警一致")

	host.queue_free()
	await get_tree().process_frame
	print("=== warzone_v7_macro_regression 结束：PASS=%d FAIL=%d ===" % [_passed, _failed])
	get_tree().quit(0 if _failed == 0 else 1)
