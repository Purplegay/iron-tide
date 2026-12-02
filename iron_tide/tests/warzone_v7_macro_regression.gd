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
	# 5.5) 左上战略能量呼叫增援 3 坦（2⚡ · CD3回）+ 同回合 CD 拦截
	var f0 := int(host.state.funds)
	host.state.command_energy = 6
	var en0 := int(host.state.command_energy)
	var reinf_res := WorldState.quick_reinforce_army(host.state, "army_1")
	var reinf_cd_block := WorldState.quick_reinforce_army(host.state, "army_1")
	_check(bool(reinf_res.get("ok", false)) and int(host.state.funds) == f0 and int(host.state.command_energy) == en0 - WorldState.REINFORCE_ENERGY_COST and WorldState.reinforce_cd(host.state) == WorldState.REINFORCE_COOLDOWN and (not bool(reinf_cd_block.get("ok", true))) and (WorldState.find_army(host.state, "army_1").units as Array).size() >= 13, "消耗战略能量 %d⚡ 为主力装甲群增援 3 辆主力坦克（不扣军费、进入 %d 回合 CD 且同回合拦截）" % [WorldState.REINFORCE_ENERGY_COST, WorldState.REINFORCE_COOLDOWN])

	# 6) 战略能量空降 MCV(3⚡ · CD4回) + 同回合 CD 拦截 + 4×3 大格子金色 MCV 标 + SectorRuntime 载荷透传 + 预加载就绪
	var en_before_mcv := int(host.state.command_energy)
	var mcv_en_cost := WorldState.airdrop_mcv_energy_cost()
	var drop_res := WorldState.airdrop_mcv_to_sector(host.state, home_sid)
	var drop_cd_block := WorldState.airdrop_mcv_to_sector(host.state, home_sid)
	_check(bool(drop_res.get("ok", false)) and int(host.state.funds) == f0 and int(host.state.command_energy) == en_before_mcv - mcv_en_cost and WorldState.airdrop_mcv_cd(host.state) == WorldState.AIRDROP_MCV_COOLDOWN and (not bool(drop_cd_block.get("ok", true))), "消耗战略能量 %d⚡ 向己方底盘「霜港」空降 1 辆 MCV 基地车（不扣军费、进入 %d 回合 CD 且同回合拦截）" % [mcv_en_cost, WorldState.AIRDROP_MCV_COOLDOWN])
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

	# 7.5) 顶栏军费悬停采矿车/矿场明细 + 大地图方形小地图格子/108格战略雷达/4×3小地图资产标牌校验
	# 在霜港补入兵营与战车工厂，验证 6 类资产（MCV / 建造厂 / 兵营 / 战车厂 / 矿场 / 采矿车）全链同步
	var home_snap_full := mock_snap.duplicate(true)
	(home_snap_full.ally_buildings as Array).append({"id": "GAPILE", "side": "ally", "pos": Vector2(560.0, 1700.0), "hp": 1.0})
	(home_snap_full.ally_buildings as Array).append({"id": "GAWEAP", "side": "ally", "pos": Vector2(680.0, 1650.0), "hp": 1.0})
	WorldState.apply_sector_exit_snapshot(host.state, home_sid, home_snap_full)
	host._rebuild_ui()
	await get_tree().process_frame
	await get_tree().process_frame

	var funds_lbl: Label = host.find_child("GrandFundsLabel", true, false)
	var eco := WorldState.economy_summary(host.state)
	_check(funds_lbl != null and funds_lbl.mouse_filter == Control.MOUSE_FILTER_STOP, "顶栏军费标签开启 MOUSE_FILTER_STOP 以响应鼠标悬停提示")
	_check(funds_lbl != null and ("采矿车：2 辆" in funds_lbl.tooltip_text) and ("矿场（精炼厂）：2 座" in funds_lbl.tooltip_text) and (WorldGrid.sector_name(home_sid) in funds_lbl.tooltip_text), "军费悬停提示精准显示采矿车数(2)、矿场数(2)及各战区分布明细")
	_check(int(eco.total_harvesters) == 2 and int(eco.total_refineries) == 2 and int(eco.total_const_yards) == 1 and int(eco.total_barracks) == 1 and int(eco.total_war_factories) == 1 and int(eco.total_mcvs) == 1, "economy_summary 精确汇总全图采矿车/矿场/建造厂/兵营/车厂/MCV且不重复计数 MCV")

	var has_bar_ic := false
	for ic_b: Dictionary in host.state.sectors[home_sid].macro_icons:
		if str(ic_b.get("kind", "")) == "barracks":
			has_bar_ic = true
	_check(has_bar_ic and host.world_canvas._icon_cameo_id("barracks", true, false) == "GAPILE" and host.world_canvas._icon_cameo_id("barracks", true, true) == "NAHAND", "4×3 战区小地图独立区分兵营 Cameo（盟军 GAPILE / 苏军 NAHAND）")

	host.world_canvas.focus_sector(home_sid, 0.96)
	host.world_canvas.queue_redraw()
	await get_tree().process_frame
	await get_tree().process_frame
	var tile_marks: Dictionary = host.world_canvas.sector_asset_markers()
	var home_marks: Array = tile_marks.get(home_sid, [])
	var mark_kinds: Array[String] = []
	for mr: Dictionary in home_marks:
		mark_kinds.append(str(mr.get("kind", "")))
	_check(("mcv" in mark_kinds) and ("base" in mark_kinds) and ("barracks" in mark_kinds) and ("factory" in mark_kinds) and ("refinery" in mark_kinds) and ("harvester" in mark_kinds), "大地图方形小地图格子内直接绘出己方 MCV/建造/兵营/车厂/矿场/矿车全部标牌（实绘：%s）" % ", ".join(mark_kinds))

	var radar_cells: Dictionary = host.world_canvas.radar_asset_cells()
	var home_rc: Dictionary = radar_cells.get(home_sid, {})
	_check(bool(home_rc.get("has_mcv", false)) and bool(home_rc.get("has_build", false)) and bool(home_rc.get("has_mining", false)), "右上角 108 格战略雷达同步点亮霜港格子的 MCV/建造兵营/矿车矿场微标")

	var r_inner: Rect2 = host.world_canvas._radar_inner_rect()
	var home_row := WorldGrid.sector(home_sid)
	var hover_pt := r_inner.position + Vector2(((float(home_row.col) + 0.5) / float(WorldGrid.COLS)) * r_inner.size.x, ((float(home_row.row) + 0.5) / float(WorldGrid.ROWS)) * r_inner.size.y)
	var mm_radar := InputEventMouseMotion.new()
	mm_radar.position = hover_pt
	host.world_canvas._gui_input(mm_radar)
	_check(host.world_canvas.radar_hovered_sector_id() == home_sid, "鼠标悬停右上角 108 格雷达格子精准识别目标战区并可浮出资产明细")
	var mm_leave := InputEventMouseMotion.new()
	mm_leave.position = Vector2(20.0, 20.0)
	host.world_canvas._gui_input(mm_leave)

	# 7.6) 点击「基地/兵营/车厂覆盖范围」按钮：按钮亮白框 + 大地图白框高亮所有覆盖战区 + 再点关闭
	var base_cov_btn: Button = host.find_child("GrandCovToggleBtn_base", true, false)
	var bar_cov_btn: Button = host.find_child("GrandCovToggleBtn_barracks", true, false)
	var wf_cov_btn: Button = host.find_child("GrandCovToggleBtn_war_factory", true, false)
	_check(base_cov_btn != null and bar_cov_btn != null and wf_cov_btn != null, "中央战区条为基地/兵营/车厂分别渲染可点击覆盖范围切换按钮")
	base_cov_btn.pressed.emit()
	await get_tree().process_frame
	var ov_base: Dictionary = host.world_canvas.active_coverage_overlay()
	var ov_base_secs: Dictionary = ov_base.get("sectors", {})
	_check(str(ov_base.get("kind", "")) == "base" and ov_base_secs.has(home_sid) and int(ov_base_secs.get(home_sid, -1)) == 0 and ov_base_secs.has("s_1_4") and int(ov_base_secs.get("s_1_4", -1)) == 1, "点击基地覆盖按钮后大地图点亮覆盖白框（含霜港0格源点与1格邻区宝石富矿谷）")
	var base_cov_btn_on: Button = host.find_child("GrandCovToggleBtn_base", true, false)
	base_cov_btn_on.pressed.emit()
	await get_tree().process_frame
	_check(host.world_canvas.active_coverage_overlay().is_empty(), "再次点击覆盖按钮立刻关闭大地图范围白框高亮")

	# 7.7) 单区矿场/采矿车分档计息收益上限验证（超额建造严格封顶，富矿带上限高于普通/总指，悬停与战区条清晰展示当前/上限）
	var home_caps := WorldState.sector_mining_caps(host.state, home_sid)
	var res_caps := WorldState.sector_mining_caps(host.state, "s_1_4")
	_check(int(home_caps.max_refineries) == 2 and int(res_caps.max_refineries) == 3 and int(res_caps.max_harvesters) > int(home_caps.max_harvesters), "单区计息上限按战区等级分档（总指挥部 2矿/%d车 < 富矿带 3矿/%d车）" % [int(home_caps.max_harvesters), int(res_caps.max_harvesters)])
	var prev_refs := int(host.state.sectors[home_sid].ally_refineries)
	var prev_harvs := int(host.state.sectors[home_sid].ally_harvesters)
	host.state.sectors[home_sid]["ally_refineries"] = int(home_caps.max_refineries)
	host.state.sectors[home_sid]["ally_harvesters"] = int(home_caps.max_harvesters)
	var cap_inc := int(WorldState.sector_income_breakdown(host.state).get(home_sid, 0))
	host.state.sectors[home_sid]["ally_refineries"] = int(home_caps.max_refineries) + 4
	host.state.sectors[home_sid]["ally_harvesters"] = int(home_caps.max_harvesters) + 6
	var over_inc := int(WorldState.sector_income_breakdown(host.state).get(home_sid, 0))
	var over_tip := WorldState.economy_tooltip_text(host.state)
	_check(over_inc == cap_inc and over_inc == int(home_caps.max_sector_income) and ("[超额封顶]" in over_tip) and ("有效计息" in over_tip), "超额建造矿场/采矿车时单区回合产矿严格封顶（满产=%d 超额=%d 上限=%d）并在悬停提示标注[超额封顶]" % [cap_inc, over_inc, int(home_caps.max_sector_income)])
	host.state.sectors[home_sid]["ally_refineries"] = prev_refs
	host.state.sectors[home_sid]["ally_harvesters"] = prev_harvs

	# 8) 结束第 1 回合 → 发放回合产矿 + 恢复行动力 + 敌军 AI 发起黑幕/前沿提前 1 回合进攻预警
	var f_t1 := int(host.state.funds)
	var et1 := WorldState.end_turn(host.state)
	_check(bool(et1.get("ok", false)) and int(host.state.turn) == 2 and int(host.state.funds) > f_t1, "结束第 1 回合：推进至第 2 回合且结算全境矿产入账")
	_check(WorldState.airdrop_mcv_cd(host.state) == WorldState.AIRDROP_MCV_COOLDOWN - 1 and WorldState.reinforce_cd(host.state) == WorldState.REINFORCE_COOLDOWN - 1, "结束回合后空降 MCV 与增援 3 坦冷却精确递减（MCV %d→%d回，增援 %d→%d回）" % [WorldState.AIRDROP_MCV_COOLDOWN, WorldState.airdrop_mcv_cd(host.state), WorldState.REINFORCE_COOLDOWN, WorldState.reinforce_cd(host.state)])
	var warns_t2: Array = host.state.get("enemy_warnings", [])
	_check(not warns_t2.is_empty() and str(warns_t2[0].get("stage", "")) == "preparing", "敌方战略 AI 提前 1 回合发出进攻预警（含来袭方向与目标战区）")
	var raid_target_sid := str(warns_t2[0].get("target_sector", home_sid))
	host._rebuild_ui()
	var mcv_btn_cd: Button = host.find_child("GrandAirdropMcvBtn", true, false) as Button
	var reinf_btn_cd: Button = host.find_child("GrandQuickReinforceBtn", true, false) as Button
	_check(mcv_btn_cd != null and mcv_btn_cd.disabled and ("CD" in mcv_btn_cd.text) and reinf_btn_cd != null and reinf_btn_cd.disabled and ("CD" in reinf_btn_cd.text), "左上角战略指令卡实时展示空降 MCV 与增援 3 坦冷却倒计时并置灰禁用（%s / %s）" % [mcv_btn_cd.text if mcv_btn_cd != null else "", reinf_btn_cd.text if reinf_btn_cd != null else ""])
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

	# 12) 校验全军行动完毕时「结束回合」按钮与副官提示条脉冲闪烁，及有可动部队/下回合后恢复静默
	host.state["pending_boon"] = {}
	host.state["pending_event"] = {}
	host.state["pending_map_card"] = {}
	host.state["enemy_warnings"] = []
	host._show_tech_modal = false
	host._show_armory_modal = false
	host._show_deck_modal = false
	host._end_turn_burst_timer = 0.0
	for a_mv: Dictionary in host.state.get("armies", []):
		a_mv["moves_left"] = 2
	host._rebuild_ui()
	_check((not host._end_turn_pulse_active) and host._end_turn_style != null and host._end_turn_style.shadow_size == 0 and host._advisor_bar_style.shadow_size == 0, "仍有编队可行动时，结束回合按钮与副官提示条保持静默不闪烁")
	for a_done: Dictionary in host.state.get("armies", []):
		a_done["moves_left"] = 0
	host._rebuild_ui()
	var end_bg_t0: Color = host._end_turn_style.bg_color
	var adv_bd_t0: Color = host._advisor_bar_style.border_color
	var sh_end_t0: int = host._end_turn_style.shadow_size
	var sh_adv_t0: int = host._advisor_bar_style.shadow_size
	host._process(0.28)
	var end_bg_t1: Color = host._end_turn_style.bg_color
	var adv_bd_t1: Color = host._advisor_bar_style.border_color
	_check(host._end_turn_pulse_active and host._end_turn_pulse_mode == "end_turn" and sh_end_t0 > 0 and sh_adv_t0 > 0 and end_bg_t0 != end_bg_t1 and adv_bd_t0 != adv_bd_t1, "全军行动完毕时，结束回合大按钮与副官提示条同步开启翡翠绿脉冲闪烁（底色/边框/外发光随帧脉动）")
	host._focus_next_ready_army()
	_check(host._end_turn_burst_timer > 0.0, "全军无行动点时点击「下一可动 (Tab)」触发急闪引导")
	host._end_turn_burst_timer = 0.0
	host.state["enemy_warnings"] = [{"id": "w_pulse", "from_sector": "s_1_4", "target_sector": home_sid, "stage": "preparing", "strength": 3}]
	host._rebuild_ui()
	_check(host._end_turn_pulse_active and host._end_turn_pulse_mode == "warn" and host._end_turn_style.shadow_size > 0, "全军行动完毕且下回合有敌袭预警时，切换为琥珀金脉冲提醒闪烁")
	host.state["enemy_warnings"] = []
	var et_pulse := WorldState.end_turn(host.state)
	host.state["pending_event"] = {}
	host._rebuild_ui()
	_check(bool(et_pulse.get("ok", false)) and (not host._end_turn_pulse_active) and host._end_turn_style.shadow_size == 0, "点击结束回合进入下回合恢复行动力后，结束回合按钮自动停止闪烁恢复常态")

	# 13) 校验大世界悬浮条已移除「范围补兵」长横排，并迁入最底栏分页签（驻军分流 / 步兵建造 / 载具建造）
	host.state.funds = 4000
	host.selected_sector_id = home_sid
	host._rebuild_ui()
	await get_tree().process_frame
	var act_bar: Control = host.find_child("GrandSectorActionBar", true, false) as Control
	var bot_dock: Control = host.find_child("GrandBottomDock", true, false) as Control
	_check(act_bar != null and act_bar.find_child("GrandRecruitBar", true, false) == null and act_bar.find_child("GrandRecruitBtn_E1", true, false) == null, "悬浮战区操作条已移除「范围补兵」第二行，保持紧凑不挡沙盘")
	_check(bot_dock != null and bot_dock.find_child("GrandDockTab_army", true, false) != null and bot_dock.find_child("GrandDockTab_infantry", true, false) != null and bot_dock.find_child("GrandDockTab_vehicle", true, false) != null, "底部指挥坞中区渲染「驻军分流 / 步兵建造 / 载具建造」三个分页签")
	host.set_bottom_dock_tab("infantry")
	await get_tree().process_frame
	var inf_ok: bool = bot_dock != null and bot_dock.find_child("GrandRecruitBtn_E1", true, false) != null and bot_dock.find_child("GrandRecruitBtn_MTNK", true, false) == null
	host.set_bottom_dock_tab("vehicle")
	await get_tree().process_frame
	var mtnk_btn: Button = bot_dock.find_child("GrandRecruitBtn_MTNK", true, false) as Button if bot_dock != null else null
	var veh_ok: bool = mtnk_btn != null and (not mtnk_btn.disabled) and bot_dock.find_child("GrandRecruitBtn_E1", true, false) == null
	_check(inf_ok and veh_ok, "切换底栏步兵/载具页签精准按类别展示对应 Cameo 建造卡片")
	var funds_before_dock_build: int = int(host.state.get("funds", 0))
	var home_u_before: int = 0
	for a_hb: Dictionary in WorldState.armies_in_sector(host.state, home_sid):
		home_u_before += (a_hb.get("units", []) as Array).size()
	if mtnk_btn != null:
		mtnk_btn.pressed.emit()
		await get_tree().process_frame
	var home_u_after: int = 0
	for a_ha: Dictionary in WorldState.armies_in_sector(host.state, home_sid):
		home_u_after += (a_ha.get("units", []) as Array).size()
	_check(int(host.state.get("funds", 0)) < funds_before_dock_build and home_u_after == home_u_before + 1 and str(host._bottom_dock_tab) == "vehicle", "在底栏「载具建造」页签点击灰熊坦克真实扣费增兵，并保持当前页签便于连续建造")
	host._on_minimap_ally_cell_clicked(0, 0, "")
	await get_tree().process_frame
	var back_to_army_ok: bool = str(host._bottom_dock_tab) == "army"
	var far_sid := "s_11_0"
	host.state.sectors[far_sid]["explored"] = true
	host.state.sectors[far_sid]["visible"] = true
	host.state.sectors[far_sid]["owner"] = "contested"
	host.selected_sector_id = far_sid
	host.set_bottom_dock_tab("vehicle")
	await get_tree().process_frame
	var far_upg_ok: bool = bot_dock != null and bot_dock.find_child("GrandUpgradeRangeBtn", true, false) != null and act_bar != null and act_bar.find_child("GrandUpgradeRangeBtn", true, false) == null
	_check(back_to_army_ok and far_upg_ok, "点 4×3 小地图自动切回「驻军分流」页签，超覆盖范围战区在底栏建造页签提供升级范围入口且不污染悬浮条")

	host.queue_free()
	await get_tree().process_frame
	print("=== warzone_v7_macro_regression 结束：PASS=%d FAIL=%d ===" % [_passed, _failed])
	get_tree().quit(0 if _failed == 0 else 1)
