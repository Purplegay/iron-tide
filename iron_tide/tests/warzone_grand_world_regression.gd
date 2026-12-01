extends Node
## 无头端到端回归测试：《铁潮：108 战区斜视角全息科技沙盘》V9
## 覆盖：
## 1) 12×9 = 108 张原版 1v1/多人地图与预览图及势力配置 100% 合法性（且地名不重复）
## 2) 进入 SLG 全息加载界面（GrandLoadingOverlay）一次性预热 battle.tscn + 34 张预览 + 34 份地图数据 + 共享媒体池
## 3) 开局部署自动将首发战区「霜港总指挥部 (s_0_4)」热驻留预建，首次进入小地块直接零二次加载秒开！
## 4) 回归科技感多格走格子（BFS 可达格 + 多格路径流光拖尾 + 右上角 108 格雷达小地图跳镜 + 保留斜视角底座与全息 Shader）
## 5) 部队分流（大小地图互通）+ 遗产弹窗「战略科技树」与「军工改造局」
## 6) 场外付费空降 MCV($1,200) → 首次进图直接命中热驻留并热落地 AMCV
## 7) 现场建造光棱塔 + 暂停态滚轮拉远退回不卡死 + 二次进入热驻留 1:1 瞬时恢复
## 8) 结束回合产矿 + 敌军 AI 预警 + 第 2 回合 2 选 1 无线电事件 + 敌军突袭热注入 + 4 人多人图解放弹 3 选 1 奖励 + 军衔晋升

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
	print("=== 开始 warzone_grand_world_regression (V9 108 战区全息加载与科技走格子) ===")
	WorldState.disable_autosave = true
	WorldState.delete_save()

	# 1) 校验 108 块（12×9）原版 1v1/多人地图资产、唯一中文地名与多人配置合法性
	var all_secs := WorldGrid.all_sectors()
	_check(all_secs.size() == 108 and WorldGrid.TOTAL_SECTORS >= 100, "大世界已扩容至 12×9 = %d 块可走格子战区（≥100）" % all_secs.size())
	var all_maps_ok := true
	var all_previews_ok := true
	var all_houses_ok := true
	var mp_count := 0
	var names_seen: Dictionary = {}
	for row: Dictionary in all_secs:
		var mid := str(row.map_id)
		names_seen[str(row.name)] = true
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
	_check(names_seen.size() == 108, "全部 108 块战区均拥有独立不重复中文地名（%d/108）" % names_seen.size())
	_check(all_maps_ok and all_previews_ok, "全部 108 块战区原版地图数据与高清地貌预览图均存在（共用 %d 套唯一地图）" % WorldGrid.unique_map_ids().size())
	_check(all_houses_ok and mp_count >= 35, "全部 108 块战区 1v1/2v2/3方/4方势力配置 100%% 合法（含 %d 块多人拼接战区）" % mp_count)

	# 2) 实例化真实 scenes/warzone.tscn 总控，校验进入 SLG 全息加载界面与全量预热！
	var host := WarzoneScene.instantiate()
	add_child(host)
	await get_tree().process_frame
	_check(host.find_child("GrandLoadingOverlay", true, false) != null and host.is_loading, "进入 SLG 立即弹出全息科技加载界面（GrandLoadingOverlay）执行一次性预热")
	await host.wait_until_ready()
	_check(not host.is_loading and host.loading_completed_once and host._battle_scene_cache != null and not host._shared_media_cache.is_empty() and host.world_canvas._preview_textures_by_map.size() >= 30, "SLG 加载界面一次性预热完成：battle.tscn、%d 套原版预览图与 %d 项共享特效全部就绪" % [host.world_canvas._preview_textures_by_map.size(), host._shared_media_cache.size()])

	_check(host.find_child("GrandStartModal", true, false) != null, "无存档时加载完毕后展示 108 战区回合制开局选单")
	var start_btn: Button = host.find_child("GrandStartBtn", true, false)
	_check(start_btn != null, "开局按钮正常渲染")
	start_btn.pressed.emit()
	await get_tree().process_frame
	await host.wait_until_ready()

	var home_sid := WorldGrid.home_sector_id()  # s_0_4
	_check(home_sid == "s_0_4" and not host.state.is_empty() and int(host.state.turn) == 1, "成功创建 108 战区第 1 回合大世界（首发霜港 %s）" % home_sid)
	_check(host._hot_sectors.has(home_sid) and host.world_canvas.hot_sector_ids.has(home_sid), "开局加载阶段已直接将「霜港总指挥部」预建进热驻留池，彻底消除首次进小地块二次加载！")
	_check(WorldState.explored_count(host.state) == 1 and WorldState.liberated_count(host.state) == 1, "严格纯黑幕生效：开局仅首发霜港可见，其余 107 块全纯黑幕")
	_check(not (host.state.sectors[home_sid].macro_icons as Array).is_empty(), "已探索缩略图已生成 4×3 大格子单位/建筑方位图标")
	_check(host.find_child("GrandTurnLabel", true, false) != null and host.find_child("GrandEndTurnBtn", true, false) != null and host.find_child("GrandArmoryBtn", true, false) != null and host.find_child("GrandTechTreeBtn", true, false) != null and host.find_child("GrandAirdropMcvBtn", true, false) != null and host.find_child("GrandSectorMiniMap", true, false) != null and host.find_child("GrandSplitPanel", true, false) != null and host.find_child("GrandRankLabel", true, false) != null and host.find_child("GrandAdvisorBar", true, false) != null and host.find_child("GrandAdvisorBtn", true, false) != null and host.find_child("GrandNextArmyBtn", true, false) != null, "顶部 HUD、军衔勋章、左下副官建议、右侧 4×3 小地图、分流面板、军工改造局、科技树及空降 MCV 按钮全部就位")
	_check(host.world_canvas._backdrop_rect != null and host.world_canvas._backdrop_mat != null and host.world_canvas._backdrop_mat.shader != null, "全屏低轨全息舰桥雷达动态背景 Shader 正常挂载（保留斜视角全息台）")
	_check(host.transition_layer != null and host.transition_mat != null and host.transition_mat.shader != null and host.world_canvas._radar_alpha < 0.65, "进出小地图全息光学渐变 Shader（warzone_sector_transition.gdshader）与右上角雷达半透柔和渐变就绪")

	# 2.5) 校验科技感多格走格子 BFS 与右上角 108 格战略雷达小地图
	var reach := WorldState.reachable_sectors_for_army(host.state, "army_1")
	_check(reach.has("s_1_4") and reach.has("s_0_3") and reach.has("s_0_5") and int(reach["s_1_4"].steps) == 1, "科技感走格子 BFS 准确计算首发周边可达格与消耗步数（%d 格可达）" % reach.size())
	var adv_hint := WorldState.advisor_hint(host.state)
	_check(not str(adv_hint.get("text", "")).is_empty(), "左下角副官指挥系统已生成可执行战略建议：%s" % str(adv_hint.get("text", "")))
	host._focus_next_ready_army()
	await get_tree().process_frame
	_check(not host.selected_army_id.is_empty(), "一键/Tab 切换下一支可动编队正常选中并聚焦主力纵队")

	# 3) 实测原子分流（取消不留碎片 + 选目标一步原子拆分 + 派遣立刻从本地热驻留战场真实扣除！）
	var home_hot_node = host._hot_sectors[home_sid]
	var home_units_before_split: int = home_hot_node.grand_sector_runtime._count_side_units("ally")
	var armies_before_split: int = (host.state.armies as Array).size()
	host._on_minimap_ally_cell_clicked(1, 1, "tank")
	host._do_split_army(true)
	_check(host.world_canvas.split_target_mode and (host.state.armies as Array).size() == armies_before_split, "点击分流先进入暖金瞄准态，选目标前绝不提前切碎原地编队")
	host._on_split_cancelled()
	_check(not host.world_canvas.split_target_mode and (host.state.armies as Array).size() == armies_before_split, "右键/Esc 取消分流瞄准后零残留碎片，原地编队完好无损")
	host._do_split_army(true)
	host._on_split_target_selected("s_0_3")
	await get_tree().process_frame
	var home_units_after_split: int = home_hot_node.grand_sector_runtime._count_side_units("ally")
	_check((host.state.armies as Array).size() == armies_before_split + 1 and bool(host.state.sectors.s_0_3.explored) and home_units_after_split < home_units_before_split, "原子分流北上撕开「隐秘矿谷」黑幕，且出发地热驻留霜港当场扣除已派走单位（%d → %d，绝不在本地残留可动）！" % [home_units_before_split, home_units_after_split])
	_check(not host.world_canvas._move_trails.is_empty(), "方案 A 科技多格立体流光移动轨迹正常触发（含分流暖金流光）")
	_check(host.world_canvas.cameo_for(WorldState.army_lead_unit_id(host.state.armies[0])) != null, "编队与小地图成功加载正版红警 Cameo 兵种小图标")

	# 3.5) 遗产弹窗：「战略科技树」与「军工改造局」打开与关闭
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

	# 4) 回合制跨战区调兵撕开黑幕（剩余主力全军派离霜港，验证霜港本地作战单位瞬间清零，仅留矿车！）+ 卫星扫图(1⚡) + 轨道轰炸(2⚡)
	var home_units_before_march: int = home_hot_node.grand_sector_runtime._count_side_units("ally")
	host._on_army_march_ordered("army_1", "s_1_4")
	await get_tree().process_frame
	var home_combat_left := 0
	for hu in home_hot_node.battle.units:
		if is_instance_valid(hu) and hu.hp > 0.0 and str(hu.side) == "ally" and not (str(hu.unit_id) in ["CMIN", "HARV", "SMIN"]):
			home_combat_left += 1
	_check(bool(host.state.sectors.s_1_4.explored) and home_combat_left == 0, "全军派遣离开霜港后立即生效：热驻留霜港本地战斗单位瞬间清零（%d → 0 战斗单位，仅留矿车），彻底杜绝派走后仍在本地能动！" % home_units_before_march)
	var sc_res := WorldState.scout_sector(host.state, "s_2_3")
	_check(bool(sc_res.get("ok", false)) and bool(host.state.sectors.s_2_3.explored), "消耗 1⚡ 卫星扫描撕开 4 人多人战区「丘陵立交 (s_2_3)」黑幕")
	host.world_canvas.play_sat_scan_fx("s_2_3")
	var orb_res := WorldState.orbital_strike_sector(host.state, "s_2_3")
	_check(bool(orb_res.get("ok", false)) and bool(host.state.sectors.s_2_3.orbital_weakened), "消耗 2⚡ 对已探敌区「丘陵立交」发动轨道轰炸并标记重创")
	host.world_canvas.play_orbital_strike_fx("s_2_3")
	host.world_canvas.play_income_popups({home_sid: 320})
	host.world_canvas._process(0.12)
	host.world_canvas.queue_redraw()
	await get_tree().process_frame
	_check(not host.world_canvas._orbital_fxs.is_empty() and not host.world_canvas._sat_fxs.is_empty() and not host.world_canvas._income_pops.is_empty() and host.world_canvas._shake_t > 0.0, "天基离子激光轰炸（含镜头微震）、低轨卫星扫描雷达波与金色矿产跳钱飘字电影特效全部正常驱动")

	# 5) 场外付费空降 MCV($1,200) → 首次直接进入「霜港」零二次加载命中热驻留 + AMCV 真实落地！
	var funds_before_drop := int(host.state.funds)
	var drop_cost := WorldState.airdrop_mcv_cost()
	var drop_res := WorldState.airdrop_mcv_to_sector(host.state, home_sid)
	_check(bool(drop_res.get("ok", false)) and int(host.state.funds) == funds_before_drop - drop_cost, "场外消耗军费 $%d 向己方底盘「霜港」空降 1 辆 MCV 基地车" % drop_cost)
	var has_mcv_icon := false
	for ic: Dictionary in host.state.sectors[home_sid].macro_icons:
		if str(ic.get("kind", "")) == "mcv":
			has_mcv_icon = true
	_check(has_mcv_icon and int(host.state.sectors[home_sid].pending_airdrop_mcvs) == 1, "缩略图 4×3 大格子实时点亮金色 MCV 空降图标")

	await host.enter_sector(home_sid)
	var first_enter_ms: float = host._last_enter_load_ms
	_check(host._in_sector and host._last_enter_was_hot and not host.macro_root.visible and host.sector_host.visible, "首次进入「霜港」直接命中开局预热驻留池：零二次加载秒入真实 1v1 战场（仅耗时 %.1f ms）！" % first_enter_ms)
	var b_screen = host._active_battle_node
	_check(b_screen != null and is_instance_valid(b_screen.battle) and is_instance_valid(b_screen.grand_sector_runtime), "真实 BattleScreen 与 GrandSectorRuntime 成功挂载")
	var found_airdrop_mcv := false
	for u in b_screen.battle.units:
		if is_instance_valid(u) and u.hp > 0.0 and str(u.side) == "ally" and str(u.unit_id) == "AMCV":
			found_airdrop_mcv = true
			break
	_check(found_airdrop_mcv, "场外空降的 AMCV 基地车通过热驻留增量热注入真实落地在霜港战场中！")

	# 6) 现场建造发电厂与光棱塔 + 暂停态滚轮拉远退回不卡死 + 二次进入热驻留 1:1 原位恢复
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
	_check(not host._in_sector and host.macro_layer.visible and host.macro_root.visible and not host.sector_host.visible and not get_tree().paused, "暂停态滚轮拉远再下滚 1 格立刻无烟雾返回大世界，绝不卡死！")
	_check(int(host.state.sectors[home_sid].pending_airdrop_mcvs) == 0 and bool(host.state.sectors[home_sid].has_snapshot), "退回后空降队列已清零且完整写入建筑/单位无损快照")

	await host.enter_sector(home_sid)
	var second_enter_ms: float = host._last_enter_load_ms
	var b_screen2 = host._active_battle_node
	var restored_prism := false
	for b2 in b_screen2.battle.buildings:
		if is_instance_valid(b2) and b2.hp > 0.0 and str(b2.side) == "ally" and str(b2.building_id) == "ATESLA":
			if b2.global_position.distance_to(saved_prism_pos) < 80.0:
				restored_prism = true
	_check(host._last_enter_was_hot and b_screen2 == b_screen and restored_prism, "二次无烟雾直推重进霜港命中热驻留原地图：零重载、同一战场实例与光棱塔瞬时恢复（仅耗时 %.1f ms）！" % second_enter_ms)
	b_screen2.grand_sector_runtime.request_exit_to_world()
	for _w2 in 8:
		await get_tree().process_frame

	# 7) 结束回合 → 产矿入账 + 敌军 AI 发起黑幕/前沿进攻预警 + 第 2 回合无线电电报 → 再结束 1 回合敌军杀入迎击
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
	var raid_target_sid := str(warns_t2[0].get("target_sector", home_sid))
	host._rebuild_ui()
	_check(host.warning_banner.visible, "顶部闪烁敌袭预警横幅正常弹出")
	_check(not (host.state.get("pending_event", {}) as Dictionary).is_empty() and host.find_child("GrandFieldEventModal", true, false) != null, "第 2 回合自动触发 2 选 1 沉浸式战地无线电加密电报弹窗（GrandFieldEventModal）")
	var ev_btn: Button = host.find_child("GrandEventBtn_1", true, false)
	_check(ev_btn != null, "战地加密电报 2 选 1 抉择按钮正常渲染")
	ev_btn.pressed.emit()
	await get_tree().process_frame
	_check((host.state.get("pending_event", {}) as Dictionary).is_empty() and host.find_child("GrandFieldEventModal", true, false) == null, "点选战地电报策略抉择后立即结算并收起电报浮窗")

	var et2 := WorldState.end_turn(host.state)
	var eng_raids := WorldState.enemy_armies_engaging_sector(host.state, raid_target_sid)
	_check(bool(et2.get("ok", false)) and not eng_raids.is_empty(), "第 3 回合敌军 AI 突击群正式杀入「%s」并进入交战态" % WorldGrid.sector_name(raid_target_sid))

	await host.enter_sector(raid_target_sid)
	var b_def = host._active_battle_node
	var hostile_cnt: int = b_def.grand_sector_runtime._count_hostile_total()
	_check(b_def.grand_sector_runtime._spawned_raid_enemies > 0 and hostile_cnt > 0, "放大进入遭袭战区「%s」，跨区突袭敌军纵队热注入进场（共 %d 个敌方单位）！" % [WorldGrid.sector_name(raid_target_sid), hostile_cnt])
	b_def.grand_sector_runtime.request_exit_to_world()
	for _w_def in 8:
		await get_tree().process_frame

	# 8) 切入 4 人多人拼接战区「丘陵立交 (s_2_3 · 2v2)」验证轨道轰炸削血 + 清敌解放弹出 3 选 1 奖励
	await host.enter_sector("s_2_3")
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
	_check(bool(host.state.sectors.s_2_3.liberated) and WorldState.liberated_count(host.state) == 2, "清光敌军返回后「丘陵立交」正式解放（已解放 2/108）")
	_check(not (host.state.get("pending_boon", {}) as Dictionary).is_empty() and host.find_child("GrandBoonModal", true, false) != null, "解放战区自动弹出「3 选 1 战地空投强化」浮窗")
	var bbtn: Button = host.find_child("GrandBoonBtn_0", true, false)
	_check(bbtn != null, "3 选 1 奖励按钮正常渲染")
	bbtn.pressed.emit()
	await get_tree().process_frame
	_check((host.state.get("pending_boon", {}) as Dictionary).is_empty(), "领取战地空投强化后平滑回到回合制大世界")

	# 9) 校验多战区热驻留来回切换时 BattleRequest 势力表不串台（1v1 恢复空表、4人恢复4家）+ HUD 菜单退出安全回大世界 + 军衔晋升 + 热驻留池容量
	await host.enter_sector(home_sid)
	var teams_in_1v1 := BattleRequest.house_teams.size()
	var hud_leave_ok := false
	if is_instance_valid(host._active_battle_node) and is_instance_valid(host._active_battle_node.hud):
		host._active_battle_node.hud._leave()
		for _wl in 8:
			await get_tree().process_frame
		hud_leave_ok = (not host._in_sector) and host.macro_root.visible and (not host.world_canvas.input_locked)
	await host.enter_sector("s_2_3")
	var teams_back_4p := BattleRequest.house_teams.size()
	host._active_battle_node.grand_sector_runtime.request_exit_to_world()
	for _wl2 in 8:
		await get_tree().process_frame
	_check(teams_in_1v1 == 0 and teams_back_4p == 4 and hud_leave_ok, "1v1 与 4 人热驻留战区来回切换时 BattleRequest 势力表精准切换（1v1=%d / 4人=%d，零串台），且 HUD 退出安全返回大世界！" % [teams_in_1v1, teams_back_4p])

	host.state.sectors.s_0_3.liberated = true
	host.state.sectors.s_0_3.owner = "ally"
	var rinfo := WorldState.commander_rank_info(host.state)
	_check(str(rinfo.get("title", "")) == "中校指挥官" and float(rinfo.get("income_bonus", 0.0)) >= 0.079, "解放 3 处战区后指挥官军衔自动晋升至「%s」（矿产 +%d%%）" % [str(rinfo.get("title", "")), int(round(float(rinfo.get("income_bonus", 0.0)) * 100.0))])
	_check(host.MAX_HOT_SECTORS >= 12 and host._hot_sectors.size() >= 2, "热驻留池上限已扩容至 %d（当前常驻 %d 个真实战区实例，切换零二次加载）" % [host.MAX_HOT_SECTORS, host._hot_sectors.size()])

	# 10) 邻接补给链连携收益加成 + 战区全灭沦陷归属同步修复
	var syn_n := WorldState.sector_synergy_links(host.state, home_sid)
	var inc_bd := WorldState.sector_income_breakdown(host.state)
	_check(syn_n >= 1 and int(inc_bd.get(home_sid, 0)) > 0, "已解放邻区形成补给链连携加成（霜港邻接 %d 座己方战区，收益 +%d%%）" % [syn_n, syn_n * 10])

	host.state.sectors.s_0_3.explored = true
	host.state.sectors.s_0_3.superweapon_hp_ratio = 0.35
	var fall_res := WorldState.apply_sector_exit_snapshot(host.state, "s_0_3", {
		"ally_buildings": [], "ally_units": [], "enemy_buildings": [{"id": "NACNST", "gx": 80, "gy": 80, "hp": 1.0}], "enemy_units": [],
		"ally_count": 0, "enemy_count": 1, "enemy_remaining": 1, "mcv_deployed": false, "victory": false
	})
	_check(bool(fall_res.get("ok", false)) and (not bool(host.state.sectors.s_0_3.get("liberated", true))) and str(host.state.sectors.s_0_3.get("owner", "")) == "enemy" and is_equal_approx(float(host.state.sectors.s_0_3.get("superweapon_hp_ratio", 0.0)), 1.0), "战区全灭沦陷时 liberated/owner/superweapon_hp_ratio 完整重置（杜绝幽灵已解放态）")

	# 11) 超时空战略跃迁（2⚡）：跨全图瞬移至已侦察目标战区 + 按钮与电影特效校验
	host.state.command_energy = 4
	host.state.sectors.s_5_4.explored = true
	host.state.sectors.s_5_4.visible = true
	host._ensure_valid_selected_army()
	host._rebuild_ui()
	await get_tree().process_frame
	var chrono_btn: Button = host.find_child("GrandChronoWarpBtn", true, false)
	var sw_btn_ui: Button = host.find_child("GrandSuperweaponBtn", true, false)
	_check(chrono_btn != null and sw_btn_ui != null, "右侧 2×2 战略超武矩阵按钮（超时空跃迁 / 阵营终极超武）正常渲染")
	var warp_aid: String = str(host.selected_army_id)
	var warp_from := str(WorldState.find_army(host.state, warp_aid).get("sector_id", ""))
	host._on_chrono_target_selected("s_5_4")
	await get_tree().process_frame
	_check(str(WorldState.find_army(host.state, warp_aid).get("sector_id", "")) == "s_5_4" and int(host.state.command_energy) == 2 and not host.world_canvas._chrono_fxs.is_empty(), "超时空跃迁（2⚡）成功将编队由 %s 跨图瞬移至 s_5_4 并触发双旋涡雷弧特效！" % warp_from)

	# 12) 阵营终极战略超武（3⚡）：闪电风暴/核弹直削敌防至 35% 并直接粉碎 preparing 敌袭预警！
	host.state.command_energy = 4
	host.state.sectors.s_5_4.liberated = false
	host.state.sectors.s_5_4.owner = "contested"
	host.state.sectors.s_5_4.enemy_power_est = 20
	host.state.enemy_armies.append({"id": "ea_test", "from_sector": "s_5_4", "target_sector": home_sid, "state": "preparing", "strength": 8})
	host.state.enemy_warnings.append({"from_sector": "s_5_4", "target_sector": home_sid, "stage": "preparing", "from_shroud": false, "dir_label": "东侧"})
	host.selected_sector_id = "s_5_4"
	host._on_superweapon_pressed()
	await get_tree().process_frame
	var sw_rem_prep := 0
	for w: Dictionary in host.state.enemy_warnings:
		if str(w.get("from_sector", "")) == "s_5_4" and str(w.get("stage", "")) == "preparing":
			sw_rem_prep += 1
	_check(is_equal_approx(float(host.state.sectors.s_5_4.get("superweapon_hp_ratio", 1.0)), 0.35) and sw_rem_prep == 0 and int(host.state.command_energy) == 1 and not host.world_canvas._superweapon_fxs.is_empty(), "阵营终极超武（3⚡）成功将敌防直削至 35%、粉碎集结突袭预警并触发电影级超武特效！")

	# 13) 大世界「⚔ 闪电突袭快攻」：按钮渲染 + 强编队快攻解放 + 炮火与解放脉冲波特效
	var warp_army := WorldState.find_army(host.state, warp_aid)
	for _k in 8:
		(warp_army.units as Array).append({"id": "SREF", "hp": 1.0, "rank": 2})
	host.state.sectors.s_5_4.enemy_power_est = 6
	host.selected_sector_id = "s_5_4"
	host._rebuild_side_panel()
	await get_tree().process_frame
	var blitz_btn: Button = host.find_child("GrandBlitzRaidBtn", true, false)
	var bprev := WorldState.preview_blitz_raid(host.state, "s_5_4")
	_check(blitz_btn != null and bool(bprev.get("ok", false)) and int(bprev.get("win_chance", 0)) >= 80, "大世界闪电突袭快攻按钮与高胜率预演正常显示（胜率 %d%%）" % int(bprev.get("win_chance", 0)))
	host._on_blitz_raid_pressed()
	await get_tree().process_frame
	_check(bool(host.state.sectors.s_5_4.get("liberated", false)) and not host.world_canvas._blitz_fxs.is_empty() and not host.world_canvas._liberation_fxs.is_empty(), "闪电突袭大捷直接解放 s_5_4 并触发曳光炮火 + 战区解放全息脉冲波！")

	# 领取闪电突袭解放触发的 3 选 1 奖励，保持状态整洁
	if not (host.state.get("pending_boon", {}) as Dictionary).is_empty():
		WorldState.pick_boon(host.state, 0)

	# 14) 冷读重载暗雷修复校验：有快照战区被淘汰热驻留池后，待注入增援单位仍能正常落位！
	host._evict_hot_sector(home_sid)
	host.state.sectors[home_sid]["has_snapshot"] = true
	host.state.sectors[home_sid]["pending_injected_units"] = [
		{"id": "MTNK", "hp": 1.0, "rank": 0},
		{"id": "MTNK", "hp": 1.0, "rank": 0}
	]
	await host.enter_sector(home_sid)
	var cold_inj_rem := (host.state.sectors[home_sid].get("pending_injected_units", []) as Array).size()
	var cold_mtnk := 0
	for u in host._active_battle_node.battle.units:
		if is_instance_valid(u) and u.hp > 0.0 and str(u.side) == "ally" and str(u.unit_id) == "MTNK":
			cold_mtnk += 1
	host._active_battle_node.grand_sector_runtime.request_exit_to_world()
	for _wl3 in 8:
		await get_tree().process_frame
	_check(cold_inj_rem == 0 and cold_mtnk >= 2, "热驻留淘汰后带快照冷读重载仍正确刷出待注入增援（MTNK=%d，待注入残留=%d）" % [cold_mtnk, cold_inj_rem])

	host.queue_free()
	await get_tree().process_frame
	print("=== warzone_grand_world_regression 结束：PASS=%d FAIL=%d ===" % [_passed, _failed])
	get_tree().quit(0 if _failed == 0 else 1)
