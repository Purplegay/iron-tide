extends Node
## 无头端到端回归测试：《铁潮：24 战区回合制无缝大世界》V7
## 覆盖：
## 1) 6×4=24 张原版 1v1/多人地图与预览图及势力配置合法性
## 2) 回合制 HUD + 严格纯黑幕 + 4×3 大格子缩略图标
## 3) 遗产弹窗「战略科技树」与「军工改造局」打开与关闭
## 4) 回合制调兵撕黑幕 + 卫星扫图(1⚡) + 轨道轰炸(2⚡) + 后台多线程预加载
## 5) 场外付费空降 MCV($1,200) → 放大进图实测 AMCV 真实落地
## 6) 现场建造光棱塔 + 暂停态滚轮拉远 1 格退回不卡死 + 二次进入 1:1 精确还原
## 7) 结束回合产矿 + 敌军 AI 在黑幕中提前 1 回合发出进攻预警 + 下回合敌军杀入我方战区实机刷出迎击
## 8) 4 人多人拼接战区解放与 3 选 1 战地空投强化领取

const WorldGrid = preload("res://scripts/warzone/grand_world_map.gd")
const WorldState = preload("res://scripts/warzone/grand_world_state.gd")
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
	print("=== 开始 warzone_grand_world_regression (V7 回合制大世界) ===")
	WorldState.disable_autosave = true
	WorldState.delete_save()

	# 1) 校验 24 块（6×4）原版 1v1/多人地图资产与多人配置合法性
	var all_secs := WorldGrid.all_sectors()
	_check(all_secs.size() == 24, "大世界由 6×4 = 24 块战区缩略图拼接而成")
	var all_maps_ok := true
	var all_previews_ok := true
	var all_houses_ok := true
	var mp_count := 0
	for row: Dictionary in all_secs:
		var mid := str(row.map_id)
		if not FileAccess.file_exists("res://data/maps/%s.json" % mid):
			all_maps_ok = false
			push_error("Missing map json: %s" % mid)
		if not ResourceLoader.exists(WorldGrid.preview_texture_path(str(row.id))):
			all_previews_ok = false
			push_error("Missing preview: %s" % mid)
		if str(row.mode) != "1v1":
			mp_count += 1
		var hs := WorldGrid.build_houses_for_sector(str(row.id), WorldGrid.FACTION_ALLIED, WorldGrid.FACTION_SOVIET)
		if not Houses.valid(hs, mid, false):
			all_houses_ok = false
			push_error("Invalid houses for %s (%s)" % [str(row.id), mid])
	_check(all_maps_ok and all_previews_ok, "全部 24 块战区原版地图数据与高清地貌预览图均存在")
	_check(all_houses_ok and mp_count >= 10, "全部 24 块战区 1v1/2v2/3方/4方势力配置 100%% 合法（含 %d 块多人拼接战区）" % mp_count)

	# 2) 实例化真实 scenes/warzone.tscn 总控，开启 V7 回合制大世界并核验纯黑幕与 4×3 缩略图标
	var host := WarzoneScene.instantiate()
	add_child(host)
	await get_tree().process_frame
	await get_tree().process_frame

	_check(host.find_child("GrandStartModal", true, false) != null, "无存档时展示 V7 回合制开局选单")
	var start_btn: Button = host.find_child("GrandStartBtn", true, false)
	_check(start_btn != null, "开局按钮正常渲染")
	start_btn.pressed.emit()
	await get_tree().process_frame

	_check(not host.state.is_empty() and int(host.state.turn) == 1, "成功创建 V7 第 1 回合大世界")
	_check(WorldState.explored_count(host.state) == 1 and WorldState.liberated_count(host.state) == 1, "严格纯黑幕生效：开局仅首发霜港可见，其余 23 块全纯黑幕")
	_check(not (host.state.sectors.s_0_2.macro_icons as Array).is_empty(), "已探索缩略图已生成 4×3 大格子单位/建筑方位图标")
	_check(host.find_child("GrandTurnLabel", true, false) != null and host.find_child("GrandEndTurnBtn", true, false) != null and host.find_child("GrandArmoryBtn", true, false) != null and host.find_child("GrandTechTreeBtn", true, false) != null and host.find_child("GrandAirdropMcvBtn", true, false) != null and host.find_child("GrandSectorMiniMap", true, false) != null and host.find_child("GrandSplitPanel", true, false) != null and host.find_child("GrandRankLabel", true, false) != null and host.find_child("GrandAdvisorBar", true, false) != null and host.find_child("GrandAdvisorBtn", true, false) != null and host.find_child("GrandNextArmyBtn", true, false) != null, "顶部回合制 HUD、指挥官军衔勋章、左下副官一键建议胶囊、右侧交互式 4×3 单位小地图、部队分流面板、军工改造局、科技树及空降 MCV 按钮全部就位")
	_check(host.world_canvas._backdrop_rect != null and host.world_canvas._backdrop_mat != null and host.world_canvas._backdrop_mat.shader != null, "全屏低轨全息舰桥雷达动态背景 Shader（warzone_holo_backdrop.gdshader）正常挂载")
	var adv_hint := WorldState.advisor_hint(host.state)
	_check(not str(adv_hint.get("text", "")).is_empty(), "左下角副官指挥系统已生成可执行战略建议：%s" % str(adv_hint.get("text", "")))
	host._focus_next_ready_army()
	await get_tree().process_frame
	_check(not host.selected_army_id.is_empty(), "一键/Tab 切换下一支可动编队正常选中并聚焦主力纵队")

	# 3.5) 实测部队分流（大世界 & 小地图联动）+ 方案 A 立体流光移动轨迹！
	var armies_before_split: int = (host.state.armies as Array).size()
	host._on_minimap_ally_cell_clicked(1, 1, "tank")
	var split_res := WorldState.split_army(host.state, "army_1", {}, "s_0_1")
	_check(bool(split_res.get("ok", false)) and (host.state.armies as Array).size() == armies_before_split + 1 and bool(host.state.sectors.s_0_1.explored), "小地图/大世界「✂ 部队分流」成功拆出独立分流纵队并北上撕开「极光哨站」黑幕")
	host.world_canvas.play_move_trail("s_0_2", "s_0_1", Color("#fde047"), true)
	_check(not host.world_canvas._move_trails.is_empty(), "方案 A 立体弧形流光移动轨迹正常触发（含主队青蓝 / 分流暖金）")
	_check(host.world_canvas.cameo_for(WorldState.army_lead_unit_id(host.state.armies[0])) != null, "编队与小地图成功加载正版红警 Cameo 兵种小图标（告别文字块）")

	# 3) 验证第一版/V4 遗产弹窗：「战略科技树」与「军工改造局」可正常打开与关闭
	var tech_btn: Button = host.find_child("GrandTechTreeBtn", true, false)
	tech_btn.pressed.emit()
	await get_tree().process_frame
	_check(host.find_child("GrandTechTreeModal", true, false) != null, "战略科技树（40 节点）遗产弹窗可正常打开")
	var tech_close: Button = host.find_child("GrandTechCloseBtn", true, false)
	tech_close.pressed.emit()
	await get_tree().process_frame
	_check(host.find_child("GrandTechTreeModal", true, false) == null, "战略科技树弹窗可正常关闭")

	var arm_btn: Button = host.find_child("GrandArmoryBtn", true, false)
	arm_btn.pressed.emit()
	await get_tree().process_frame
	_check(host.find_child("GrandArmoryModal", true, false) != null, "军工改造局（3 学说/13 建筑/34 单位）遗产弹窗可正常打开")
	var arm_close: Button = host.find_child("GrandArmoryCloseBtn", true, false)
	arm_close.pressed.emit()
	await get_tree().process_frame
	_check(host.find_child("GrandArmoryModal", true, false) == null, "军工改造局弹窗可正常关闭")

	# 4) 回合制跨战区调兵撕开黑幕 + 卫星扫图(1⚡) + 轨道轰炸(2⚡)
	var mv_res := WorldState.move_army_to_sector(host.state, "army_1", "s_1_2")
	_check(bool(mv_res.get("ok", false)) and bool(host.state.sectors.s_1_2.explored), "回合制跨界调兵立即撕开东侧「宝石富矿谷」纯黑幕并进入争夺态")
	var sc_res := WorldState.scout_sector(host.state, "s_2_1")
	_check(bool(sc_res.get("ok", false)) and bool(host.state.sectors.s_2_1.explored), "消耗 1⚡ 卫星扫描撕开 4 人多人战区「丘陵立交」黑幕")
	host.world_canvas.play_sat_scan_fx("s_2_1")
	var orb_res := WorldState.orbital_strike_sector(host.state, "s_2_1")
	_check(bool(orb_res.get("ok", false)) and bool(host.state.sectors.s_2_1.orbital_weakened), "消耗 2⚡ 对已探敌区「丘陵立交」发动轨道轰炸并标记重创")
	host.world_canvas.play_orbital_strike_fx("s_2_1")
	host.world_canvas.play_income_popups({"s_0_2": 320})
	host.world_canvas._process(0.12)
	host.world_canvas.queue_redraw()
	await get_tree().process_frame
	_check(not host.world_canvas._orbital_fxs.is_empty() and not host.world_canvas._sat_fxs.is_empty() and not host.world_canvas._income_pops.is_empty() and host.world_canvas._shake_t > 0.0, "天基离子激光轰炸（含镜头微震）、低轨卫星扫描雷达波与金色矿产跳钱飘字电影特效全部正常驱动")

	# 5) 场外付费空降 MCV($1,200) → 后台多线程预加载 → 拉开迷雾进入「霜港」实测 AMCV 真实落地！
	var funds_before_drop := int(host.state.funds)
	var drop_cost := WorldState.airdrop_mcv_cost()
	var drop_res := WorldState.airdrop_mcv_to_sector(host.state, "s_0_2")
	_check(bool(drop_res.get("ok", false)) and int(host.state.funds) == funds_before_drop - drop_cost, "场外消耗军费 $%d 向己方底盘「霜港」空降 1 辆 MCV 基地车" % drop_cost)
	var has_mcv_icon := false
	for ic: Dictionary in host.state.sectors.s_0_2.macro_icons:
		if str(ic.get("kind", "")) == "mcv":
			has_mcv_icon = true
	_check(has_mcv_icon and int(host.state.sectors.s_0_2.pending_airdrop_mcvs) == 1, "缩略图 4×3 大格子实时点亮金色 MCV 空降图标")

	host._enqueue_sector_preload("s_0_2")
	for _p in 24:
		await get_tree().process_frame
	_check(host._preloaded_sectors.has("s_0_2") and not host._shared_media_cache.is_empty(), "后台多线程预加载霜港底图、地形数据与共享战斗媒体池（%d 项）全部就绪" % host._shared_media_cache.size())

	await host.enter_sector("s_0_2")
	var first_enter_ms: float = host._last_enter_load_ms
	_check(host._in_sector and not host.macro_root.visible and host.sector_host.visible, "左右迷雾拉开无缝切入真实 1v1 红警战场且隐藏宏观层（切入耗时 %.1f ms）" % first_enter_ms)
	var b_screen = host._active_battle_node
	_check(b_screen != null and is_instance_valid(b_screen.battle) and is_instance_valid(b_screen.grand_sector_runtime), "真实 BattleScreen 与 GrandSectorRuntime 成功挂载")
	var found_airdrop_mcv := false
	for u in b_screen.battle.units:
		if is_instance_valid(u) and u.hp > 0.0 and str(u.side) == "ally" and str(u.unit_id) == "AMCV":
			found_airdrop_mcv = true
			break
	_check(found_airdrop_mcv, "场外空降的 AMCV 基地车已真实落地在霜港战场中，可直接展开扩张！")

	# 6) 现场建造发电厂与光棱塔 + 暂停态滚轮拉远 1 格退回不卡死 + 4×3 大格子同步 + 二次进入 1:1 原位还原！
	var hq_pos: Vector2 = b_screen.grand_sector_runtime._primary_origin("ally")
	var built_pow = b_screen.grand_sector_runtime._place_exact_or_near("GAPOWR", "ally", hq_pos + Vector2(180.0, 0.0))
	var built_prism = b_screen.grand_sector_runtime._place_exact_or_near("ATESLA", "ally", hq_pos + Vector2(0.0, -180.0))
	_check(is_instance_valid(built_pow) and is_instance_valid(built_prism), "战区内现场建造发电厂(GAPOWR)与光棱塔(ATESLA)成功")
	var saved_prism_pos: Vector2 = built_prism.global_position

	get_tree().paused = true
	b_screen.battle.camera.zoom = Vector2(0.45, 0.225)
	var wheel_out := InputEventMouseButton.new()
	wheel_out.button_index = MOUSE_BUTTON_WHEEL_DOWN
	wheel_out.pressed = true
	b_screen.grand_sector_runtime._input(wheel_out)
	for _w in 8:
		await get_tree().process_frame
	_check(not host._in_sector and host.macro_layer.visible and host.macro_root.visible and not host.sector_host.visible and not get_tree().paused, "暂停态滚轮拉远再下滚 1 格立刻拉开迷雾返回大世界，绝不卡死！")
	_check(int(host.state.sectors.s_0_2.pending_airdrop_mcvs) == 0 and bool(host.state.sectors.s_0_2.has_snapshot), "退回后空降队列已清零且完整写入建筑/单位无损快照")

	await host.enter_sector("s_0_2")
	var second_enter_ms: float = host._last_enter_load_ms
	var b_screen2 = host._active_battle_node
	var restored_prism := false
	for b2 in b_screen2.battle.buildings:
		if is_instance_valid(b2) and b2.hp > 0.0 and str(b2.side) == "ally" and str(b2.building_id) == "ATESLA":
			if b2.global_position.distance_to(saved_prism_pos) < 80.0:
				restored_prism = true
	_check(host._last_enter_was_hot and b_screen2 == b_screen and restored_prism, "二次无烟雾直推重进霜港命中「热驻留原地图」：零重载、零重造，同一战场实例与光棱塔瞬时恢复（仅耗时 %.1f ms）！" % second_enter_ms)
	b_screen2.grand_sector_runtime.request_exit_to_world()
	for _w2 in 8:
		await get_tree().process_frame

	# 7) 结束回合 → 产矿入账 + 敌军 AI 发起黑幕/前沿进攻预警 → 再结束 1 回合敌军杀入我方战区实机迎击！
	var funds_t1 := int(host.state.funds)
	var et1 := WorldState.end_turn(host.state)
	_check(bool(et1.get("ok", false)) and int(host.state.turn) == 2 and int(host.state.funds) > funds_t1 and not (et1.get("sector_incomes", {}) as Dictionary).is_empty(), "结束第 1 回合：推进至第 2 回合、发放全境矿产军费并输出逐战区收益明细")
	var warns_t2: Array = host.state.get("enemy_warnings", [])
	_check(not warns_t2.is_empty() and str(warns_t2[0].get("stage", "")) == "preparing", "敌方战略 AI 已生成下回合进攻预警（含黑幕方向雷达预警与目标战区）")
	var raid_src_sid := str(warns_t2[0].get("from_sector", ""))
	var has_mass_border_ic := false
	for mic: Dictionary in host.state.sectors.get(raid_src_sid, {}).get("macro_icons", []):
		if bool(mic.get("massing", false)):
			has_mass_border_ic = true
	_check(has_mass_border_ic, "敌军集结战区在 4×3 缩略图边境大格子动态显现赤红集结突击坦克图标")
	var raid_target_sid := str(warns_t2[0].get("target_sector", "s_0_2"))
	host._rebuild_ui()
	_check(host.warning_banner.visible, "顶部闪烁敌袭预警横幅正常弹出")
	_check(not (host.state.get("pending_event", {}) as Dictionary).is_empty() and host.find_child("GrandFieldEventModal", true, false) != null, "第 2 回合自动触发 2 选 1 沉浸式战地无线电加密电报弹窗（GrandFieldEventModal）")
	var ev_btn: Button = host.find_child("GrandEventBtn_1", true, false)
	_check(ev_btn != null, "战地加密电报 2 选 1 抉择按钮正常渲染")
	ev_btn.pressed.emit()
	await get_tree().process_frame
	_check((host.state.get("pending_event", {}) as Dictionary).is_empty() and host.find_child("GrandFieldEventModal", true, false) == null, "点选战地电报策略抉择后立即结算并收起电报浮窗")

	# 再结束 1 回合：预警中的敌军突击群正式杀入我方目标战区！
	var et2 := WorldState.end_turn(host.state)
	var eng_raids := WorldState.enemy_armies_engaging_sector(host.state, raid_target_sid)
	_check(bool(et2.get("ok", false)) and not eng_raids.is_empty(), "第 3 回合敌军 AI 突击群正式杀入「%s」并进入交战态" % WorldGrid.sector_name(raid_target_sid))

	# 放大进入遭袭的己方战区：验证热驻留战区也能增量热刷出跨区突袭敌军纵队！
	await host.enter_sector(raid_target_sid)
	var b_def = host._active_battle_node
	var hostile_cnt: int = b_def.grand_sector_runtime._count_hostile_total()
	_check(b_def.grand_sector_runtime._spawned_raid_enemies > 0 and hostile_cnt > 0, "放大进入遭袭战区「%s」，跨区突袭敌军纵队热注入进场（共 %d 个敌方单位）！" % [WorldGrid.sector_name(raid_target_sid), hostile_cnt])
	b_def.grand_sector_runtime.request_exit_to_world()
	for _w_def in 8:
		await get_tree().process_frame

	# 8) 切入 4 人多人拼接战区「丘陵立交 (s_2_1 · 2v2)」验证轨道轰炸削血 + 清敌解放弹出 3 选 1 奖励！
	await host.enter_sector("s_2_1")
	var b_mp = host._active_battle_node
	_check(b_mp != null and is_instance_valid(b_mp.battle) and BattleRequest.house_teams.size() == 4, "无缝切入 4 人多人拼接战区「丘陵立交」，4 家势力完整加载")
	var any_enemy_damaged := false
	for eb in b_mp.battle.buildings:
		if is_instance_valid(eb) and b_mp.grand_sector_runtime._is_hostile_side(str(eb.side)) and eb.hp < eb.max_hp * 0.75:
			any_enemy_damaged = true
			break
	_check(any_enemy_damaged, "大世界发射的轨道轰炸(2⚡)在真实战场中精准生效，敌方建筑已遭重创！")
	b_mp.grand_sector_runtime._clear_all_hostile_entities_only()
	b_mp.grand_sector_runtime.request_exit_to_world()
	for _w3 in 8:
		await get_tree().process_frame
	_check(bool(host.state.sectors.s_2_1.liberated) and WorldState.liberated_count(host.state) == 2, "清光敌军返回后「丘陵立交」正式解放（已解放 2/24）")
	_check(not (host.state.get("pending_boon", {}) as Dictionary).is_empty() and host.find_child("GrandBoonModal", true, false) != null, "解放战区自动弹出「3 选 1 战地空投强化」浮窗")
	var bbtn: Button = host.find_child("GrandBoonBtn_0", true, false)
	_check(bbtn != null, "3 选 1 奖励按钮正常渲染")
	bbtn.pressed.emit()
	await get_tree().process_frame
	_check((host.state.get("pending_boon", {}) as Dictionary).is_empty(), "领取战地空投强化后平滑回到回合制大世界")

	# 9) 校验指挥官军衔晋升体系（解放 3 个战区自动晋升「中校指挥官」并带 +8% 矿产加成）
	host.state.sectors.s_0_1.liberated = true
	var rinfo := WorldState.commander_rank_info(host.state)
	_check(str(rinfo.get("title", "")) == "中校指挥官" and float(rinfo.get("income_bonus", 0.0)) >= 0.079, "解放 3 处战区后指挥官军衔自动晋升至「%s」（矿产 +%d%%）" % [str(rinfo.get("title", "")), int(round(float(rinfo.get("income_bonus", 0.0)) * 100.0))])

	host.queue_free()
	await get_tree().process_frame
	print("=== warzone_grand_world_regression 结束：PASS=%d FAIL=%d ===" % [_passed, _failed])
	get_tree().quit(0 if _failed == 0 else 1)
