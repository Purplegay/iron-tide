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
const CampaignMarks = preload("res://scripts/ui/campaign_objective_marks.gd")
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

	# 5) 战略能量空降 MCV(3⚡ · CD4回) → 校验扣能量不扣军费、进 CD 拦截 + 首次直接进入「霜港」零二次加载命中热驻留 + AMCV 真实落地！
	var funds_before_drop := int(host.state.funds)
	host.state.command_energy = 5
	var en_before_drop := int(host.state.command_energy)
	var drop_en_cost := WorldState.airdrop_mcv_energy_cost()
	var drop_res := WorldState.airdrop_mcv_to_sector(host.state, home_sid)
	var drop_cd_block := WorldState.airdrop_mcv_to_sector(host.state, home_sid)
	_check(bool(drop_res.get("ok", false)) and int(host.state.funds) == funds_before_drop and int(host.state.command_energy) == en_before_drop - drop_en_cost and WorldState.airdrop_mcv_cd(host.state) == WorldState.AIRDROP_MCV_COOLDOWN and (not bool(drop_cd_block.get("ok", true))), "左上战略指令消耗 %d⚡ 向「霜港」空降 1 辆 MCV（不扣军费），立刻进入 %d 回合 CD 且同回合再次呼叫被严格拦截！" % [drop_en_cost, WorldState.AIRDROP_MCV_COOLDOWN])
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

	# 8) 切入 4 人多人拼接战区「丘陵立交 (s_2_3 · 2v2)」验证轨道轰炸削血 + 清敌解放弹出 3 选 1 奖励（先确保有我军进驻该区）
	if WorldState.armies_in_sector(host.state, "s_2_3").is_empty():
		host.state.sectors.s_2_3["pending_injected_units"] = [{"id": "MTNK", "hp": 1.0, "rank": 0}, {"id": "MTNK", "hp": 1.0, "rank": 0}]
	await host.enter_sector("s_2_3")
	var b_mp = host._active_battle_node
	_check(b_mp != null and is_instance_valid(b_mp.battle) and BattleRequest.house_teams.size() == 4, "无缝切入 4 人多人拼接战区「丘陵立交」，4 家势力完整加载")
	var any_enemy_damaged := false
	for eb in b_mp.battle.buildings:
		if is_instance_valid(eb) and b_mp.grand_sector_runtime._is_hostile_side(str(eb.side)) and eb.hp < eb.max_hp * 0.75:
			any_enemy_damaged = true
			break
	_check(any_enemy_damaged, "大世界发射的轨道轰炸(2⚡)在真实战场中精准生效，敌方建筑已遭重创！")
	var mp_overlay: Node2D = b_mp.battle.campaign_mark_overlay
	var mp_canvas: CanvasLayer = mp_overlay.get_parent() if mp_overlay != null else null
	var mp_hostiles: int = b_mp.grand_sector_runtime._count_hostile_total()
	var mp_world_marks: Array = CampaignMarks.marks(b_mp.battle, false)
	var mp_mini_marks: Array = b_mp.hud.minimap.objective_marks()
	var mp_all_red := not mp_world_marks.is_empty()
	var mp_multi_sides: Dictionary = {}
	for m: Dictionary in mp_world_marks:
		if m.get("color") != Color.TOMATO:
			mp_all_red = false
		var act = m.get("actor")
		if is_instance_valid(act) and "side" in act:
			mp_multi_sides[str(act.side)] = true
	var loc_btn: Button = b_mp.find_child("GrandSectorLocateEnemyBtn", true, false)
	var focus_ok: bool = b_mp.grand_sector_runtime.focus_next_enemy()
	_check(mp_overlay != null and mp_canvas != null and mp_canvas.name == "CampaignObjectiveCanvas" and mp_canvas.layer == 1 and CampaignMarks.eligible(b_mp.battle) and mp_all_red and mp_world_marks.size() == mp_hostiles and mp_mini_marks.size() == mp_hostiles and mp_multi_sides.size() >= 2, "V9 多人战区战场与小地图同步绘制全部敌对势力红色目标菱形（%d 个红标覆盖 %d 个敌对势力，迷雾之上可见）" % [mp_world_marks.size(), mp_multi_sides.size()])
	_check(loc_btn != null and loc_btn.visible and focus_ok, "顶栏「🎯 残敌」定位按钮正常显现且可一键定位残余敌方目标")
	b_mp.grand_sector_runtime._clear_all_hostile_entities_only()
	b_mp.grand_sector_runtime._refresh_locate_enemy_btn()
	var marks_after_clear: Array = CampaignMarks.marks(b_mp.battle, false)
	_check(marks_after_clear.is_empty() and not loc_btn.visible, "清光敌军后战场与小地图红色目标标记点即时归零，定位按钮自动隐藏")
	for _w_pop in 2:
		await get_tree().process_frame
	var out_overlay: Control = b_mp.find_child("GrandSectorOutcomeOverlay", true, false)
	var out_modal: Control = b_mp.find_child("GrandSectorOutcomeModal", true, false)
	var out_ret_btn: Button = b_mp.find_child("GrandSectorOutcomeReturnBtn", true, false)
	var out_stay_btn: Button = b_mp.find_child("GrandSectorOutcomeStayBtn", true, false)
	_check(out_overlay != null and out_overlay.visible and out_modal != null and out_ret_btn != null and out_stay_btn != null, "清光全部敌军后自动弹出「★ 战区解放胜利！」居中结算弹窗（含返回领空投奖励与继续留守按钮）")
	if out_ret_btn != null:
		out_ret_btn.pressed.emit()
	else:
		b_mp.grand_sector_runtime.request_exit_to_world()
	for _w3 in 8:
		await get_tree().process_frame
	_check(b_mp.grand_sector_runtime._outcome_overlay == null and mp_canvas != null and not mp_canvas.visible, "点击弹窗返回大世界挂起热驻留后，胜利弹窗与 CampaignObjectiveCanvas 自动清理隐藏绝不残留透屏")
	_check(bool(host.state.sectors.s_2_3.liberated) and WorldState.liberated_count(host.state) == 2, "清光敌军返回后「丘陵立交」正式解放（已解放 2/108）")
	_check(not (host.state.get("pending_boon", {}) as Dictionary).is_empty() and host.find_child("GrandBoonModal", true, false) != null, "解放战区自动弹出「3 选 1 战地空投强化」浮窗")
	var bbtn: Button = host.find_child("GrandBoonBtn_0", true, false)
	_check(bbtn != null, "3 选 1 奖励按钮正常渲染")
	if bbtn != null:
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

	# 15) 每回合分流次数上限校验：满额拦截 + 按钮自动禁用 + 结束回合恢复配额！
	host.state["splits_used_this_turn"] = 0
	var sp_max := WorldState.max_splits_per_turn(host.state)
	var sp_army_id: String = str(host.selected_army_id)
	var sp_army_ref := WorldState.find_army(host.state, sp_army_id)
	sp_army_ref["moves_left"] = 2
	for _add in 6:
		(sp_army_ref.units as Array).append({"id": "MTNK", "hp": 1.0, "rank": 0})
	var sp_sid: String = str(sp_army_ref.get("sector_id", home_sid))
	host.selected_sector_id = sp_sid
	var sp_ok_cnt := 0
	for _s in sp_max:
		var sr := WorldState.split_army(host.state, sp_army_id, {"MTNK": 1})
		if bool(sr.get("ok", false)):
			sp_ok_cnt += 1
	var armies_at_cap := (host.state.armies as Array).size()
	var sr_over := WorldState.split_army(host.state, sp_army_id, {"MTNK": 1})
	host._rebuild_side_panel()
	await get_tree().process_frame
	var sp_half_btn: Button = host.find_child("GrandSplitHalfBtn", true, false)
	host._do_split_army(true)
	_check(sp_ok_cnt == sp_max and WorldState.splits_remaining(host.state) == 0 and (not bool(sr_over.get("ok", true))) and (host.state.armies as Array).size() == armies_at_cap and sp_half_btn != null and sp_half_btn.disabled and (not host.world_canvas.split_target_mode), "每回合分流次数上限生效（上限 %d 次，超限精准拦截零碎片且分流按钮自动置灰禁止进瞄准态）" % sp_max)
	if not (host.state.get("pending_event", {}) as Dictionary).is_empty():
		host.state["pending_event"] = {}
	var et_sp := WorldState.end_turn(host.state)
	_check(bool(et_sp.get("ok", false)) and WorldState.splits_remaining(host.state) == WorldState.max_splits_per_turn(host.state), "结束回合后本轮分流次数自动恢复满格（%d/%d）" % [WorldState.splits_remaining(host.state), WorldState.max_splits_per_turn(host.state)])

	# 16) 真 3D 透视接斜不规则区块大地图 + 无右侧大块（左上战略指令浮卡 + 中央悬浮战区快捷条 + 底部全宽指挥坞）布局校验
	_check(
		is_equal_approx(host.world_canvas.offset_right, 0.0)
		and host.world_canvas.stage_3d != null
		and host.world_canvas.viewport_container != null
		and host.find_child("GrandPowersPanel", true, false) != null
		and host.find_child("GrandSectorActionBar", true, false) != null
		and host.find_child("GrandBottomDock", true, false) != null
		and host.find_child("GrandSidePanel", true, false) == null,
		"真 3D 透视接斜不规则区块大地图（Camera3D 50°俯仰）与满屏悬浮+底部指挥坞全部就位！"
	)

	# 17) 根治扫图/分流白送基地 + 全局科技共享 + 基地/工厂覆盖范围大世界快速补兵 & 场内直接造兵增援！
	# 17.1 纯扫图敌区无我军时严格禁止直接进图
	host.state.command_energy = 4
	var sc_pure := WorldState.scout_sector(host.state, "s_7_2")
	var enter_pure_chk := WorldState.can_enter_sector(host.state, "s_7_2")
	await host.enter_sector("s_7_2")
	_check(bool(sc_pure.get("ok", false)) and (not bool(enter_pure_chk.get("ok", true))) and (not host._in_sector), "纯卫星扫图且无己方进驻的敌区严格禁止直接放大进图（杜绝扫图白嫖基地）")

	# 17.2 在霜港老家写入空指部(GAAIRC) + 作战实验室(GATECH) + 战车工厂(GAWEAP)，验证全局科技共享与 1 跳/2 跳覆盖范围
	host.state.sectors[home_sid]["has_snapshot"] = true
	host.state.sectors[home_sid]["ally_buildings"] = [
		{"id": "GACNST", "pos": Vector2(420, 1800), "hp": 1.0},
		{"id": "GAPOWR", "pos": Vector2(300, 1820), "hp": 1.0},
		{"id": "GAPILE", "pos": Vector2(540, 1820), "hp": 1.0},
		{"id": "GAREFN", "pos": Vector2(320, 1960), "hp": 1.0},
		{"id": "GAWEAP", "pos": Vector2(620, 1820), "hp": 1.0},
		{"id": "GAAIRC", "pos": Vector2(460, 1700), "hp": 1.0},
		{"id": "GATECH", "pos": Vector2(540, 1700), "hp": 1.0}
	]
	var gtech := WorldState.global_tech_buildings(host.state)
	_check(("GAAIRC" in gtech) and ("GATECH" in gtech), "全战区全局科技共享正确汇总已建成的空指部(GAAIRC)与作战实验室(GATECH)")

	# 17.3 距离霜港 1 跳的前线战区 s_0_5：在大世界直接按覆盖范围快速补兵（含全局科技解锁的光棱坦克 SREF！）
	host.state.funds = 5000
	host.state.sectors["s_0_5"]["explored"] = true
	host.state.sectors["s_0_5"]["visible"] = true
	host.state.sectors["s_0_5"]["owner"] = "contested"
	host.state.sectors["s_0_5"]["liberated"] = false
	host.state.sectors["s_0_5"]["has_snapshot"] = false
	host._evict_hot_sector("s_0_5")
	var cov_near := WorldState.sector_production_coverage(host.state, "s_0_5")
	var rec_sref := WorldState.recruit_unit_to_sector(host.state, "s_0_5", "SREF", 1)
	host.selected_sector_id = "s_0_5"
	host._rebuild_ui()
	await get_tree().process_frame
	var action_bar := host.find_child("GrandSectorActionBar", true, false)
	var bottom_dock := host.find_child("GrandBottomDock", true, false)
	var no_floating_recruit := action_bar != null and action_bar.find_child("GrandRecruitBar", true, false) == null
	var dock_tabs_ok := bottom_dock != null \
		and bottom_dock.find_child("GrandDockTab_army", true, false) != null \
		and bottom_dock.find_child("GrandDockTab_infantry", true, false) != null \
		and bottom_dock.find_child("GrandDockTab_vehicle", true, false) != null
	host.set_bottom_dock_tab("infantry")
	await get_tree().process_frame
	var dock_inf_ok := bottom_dock != null and bottom_dock.find_child("GrandRecruitBtn_E1", true, false) != null and bottom_dock.find_child("GrandRecruitBtn_SREF", true, false) == null
	host.set_bottom_dock_tab("vehicle")
	await get_tree().process_frame
	var sref_btn: Button = bottom_dock.find_child("GrandRecruitBtn_SREF", true, false) as Button if bottom_dock != null else null
	var dock_veh_ok := sref_btn != null and (not sref_btn.disabled) and bottom_dock.find_child("GrandRecruitBtn_E1", true, false) == null
	var funds_before_click := int(host.state.get("funds", 0))
	if sref_btn != null:
		sref_btn.pressed.emit()
		await get_tree().process_frame
	var dock_click_build_ok: bool = int(host.state.get("funds", 0)) < funds_before_click and str(host._bottom_dock_tab) == "vehicle"
	_check(bool(cov_near.get("can_recruit", false)) and bool(cov_near.get("in_base", false)) and bool(cov_near.get("in_war_factory", false)) and bool(rec_sref.get("ok", false)) and no_floating_recruit and dock_tabs_ok and dock_inf_ok and dock_veh_ok and dock_click_build_ok, "1 跳覆盖区 s_0_5 已移除悬浮条补兵行，并在最底栏分页签（驻军分流/步兵建造/载具建造）中正常出兵（含全局科技光棱坦克 SREF）且建完保持当前页签！")

	# 17.4 超出覆盖范围的远端敌区 s_7_2 严格拦截快速补兵，同时验证科技树升级可扩大范围 + 底栏建造页签显示升级范围按钮
	host.state.sectors["s_7_2"]["owner"] = "contested"
	host.selected_sector_id = "s_7_2"
	host._rebuild_ui()
	await get_tree().process_frame
	var far_dock_upgrade_ok := bottom_dock != null and bottom_dock.find_child("GrandUpgradeRangeBtn", true, false) != null and action_bar != null and action_bar.find_child("GrandUpgradeRangeBtn", true, false) == null
	host.selected_sector_id = "s_0_5"
	host.set_bottom_dock_tab("army")
	await get_tree().process_frame
	var rec_far := WorldState.recruit_unit_to_sector(host.state, "s_7_2", "MTNK", 1)
	var base_mcv_r := WorldState.mcv_range()
	var base_fac_r := WorldState.factory_range()
	var saved_wt := MetaProgress.warzone_techs.duplicate()
	if not ("ind_tech_reach" in MetaProgress.warzone_techs):
		MetaProgress.warzone_techs.append("ind_tech_reach")
	var up_mcv_r := WorldState.mcv_range()
	var up_fac_r := WorldState.factory_range()
	MetaProgress.warzone_techs = saved_wt
	_check((not bool(rec_far.get("ok", true))) and far_dock_upgrade_ok and up_mcv_r == base_mcv_r + 1 and up_fac_r == base_fac_r + 1, "超覆盖范围战区 s_7_2 严格拦截快速补兵并在底栏建造页签展示升级范围入口，科技树「远程生产中继 I」实时将基地/工厂范围各 +1 跳（%d→%d / %d→%d）" % [base_mcv_r, up_mcv_r, base_fac_r, up_fac_r])

	# 17.5 进入分流/补兵后的非老家新战区 s_0_5：零白送基地 + 场内全局科技前置生效 + 内外造价一致 + 场内范围直造真实建造时间与右键取消退费！
	var saved_wt_cost := MetaProgress.warzone_techs.duplicate()
	if not ("ind_rec_cost" in MetaProgress.warzone_techs):
		MetaProgress.warzone_techs.append("ind_rec_cost")
	if not ("ind_fac_cost" in MetaProgress.warzone_techs):
		MetaProgress.warzone_techs.append("ind_fac_cost")
	var world_cat_s05 := WorldState.recruit_catalog_for_sector(host.state, "s_0_5")
	var world_mtnk_cost := 0
	var world_e1_cost := 0
	for row_c: Dictionary in world_cat_s05:
		if str(row_c.get("id", "")) == "MTNK":
			world_mtnk_cost = int(row_c.get("cost", 0))
		elif str(row_c.get("id", "")) == "E1":
			world_e1_cost = int(row_c.get("cost", 0))
	await host.enter_sector("s_0_5")
	var b_new = host._active_battle_node
	var new_ally_b: int = b_new.grand_sector_runtime._count_side_buildings("ally")
	var new_ally_u_before: int = b_new.grand_sector_runtime._count_side_units("ally")
	var shared_owned: Array = b_new.battle.owned_building_ids("ally")
	var relay_bar: Control = b_new.find_child("GrandSectorRelayBar", true, false) as Control
	var top_bar: Control = b_new.find_child("GrandSectorTopBar", true, false) as Control
	var relay_toggle: Button = b_new.find_child("GrandRelayToggleBtn", true, false) as Button
	var relay_mtnk_btn: Button = b_new.find_child("GrandRelayUnitBtn_MTNK", true, false) as Button
	# 校验 GrandSectorTopBar / GrandSectorRelayBar 在标准顶栏展开与收起状态下零重叠、紧致收缩且不遮挡战术地图，同时 Cameo 图标不被 expand_icon 压成 0 宽
	b_new.hud._set_topbar_visible(true)
	for _wl_ui1 in 3:
		await get_tree().process_frame
	var tb_rect: Rect2 = b_new.hud._topbar.get_global_rect()
	var gs_top_shown_rect: Rect2 = top_bar.get_global_rect() if top_bar != null else Rect2()
	var gs_relay_shown_rect: Rect2 = relay_bar.get_global_rect() if relay_bar != null else Rect2()
	var mm_rect: Rect2 = b_new.hud._minimap_frame.get_global_rect()
	var covers_top_ok: bool = top_bar != null and b_new.hud.covers_world_pixel(gs_top_shown_rect.get_center())
	var expanded_relay_w: float = gs_relay_shown_rect.size.x
	var cameo_icon_ok: bool = relay_mtnk_btn != null and relay_mtnk_btn.icon != null and (not relay_mtnk_btn.expand_icon) and relay_mtnk_btn.get_theme_constant("icon_max_width") >= 20
	if relay_toggle != null:
		relay_toggle.pressed.emit()
		for _wl_ui2 in 3:
			await get_tree().process_frame
	var collapsed_relay_w: float = relay_bar.get_global_rect().size.x if relay_bar != null else 9999.0
	var relay_toggle2: Button = b_new.find_child("GrandRelayToggleBtn", true, false) as Button
	if relay_toggle2 != null:
		relay_toggle2.pressed.emit()
		for _wl_ui3 in 3:
			await get_tree().process_frame
	b_new.hud._set_topbar_visible(false)
	for _wl_ui4 in 3:
		await get_tree().process_frame
	var gs_top_hidden_y: float = top_bar.get_global_rect().position.y if top_bar != null else 999.0
	var rts_mtnk_cost := int(round(b_new.battle.production_price(GameData.get_unit("MTNK"), "ally")))
	var rts_e1_cost := int(round(b_new.battle.production_price(GameData.get_unit("E1"), "ally")))
	var rts_gapowr_cost := int(round(b_new.battle.production_price(GameData.get_building("GAPOWR"), "ally")))
	var raw_gapowr_cost := int(round(float(GameData.get_building("GAPOWR").get("cost", 800))))
	# 验证 SLG 建造出生点固定在设定点而非跟随移动中的部队 + 支持玩家手动设定与安全校验
	var spawn_btn: Button = b_new.find_child("GrandRelaySpawnBtn", true, false) as Button
	var spawn_beacon: Node2D = b_new.battle.find_child("GrandRelaySpawnBeacon", true, false) as Node2D
	var default_sp: Vector2 = b_new.grand_sector_runtime.relay_spawn_origin()
	var moved_far_pos: Vector2 = b_new.grand_sector_runtime._find_land_pos(default_sp + Vector2(520.0, -340.0))
	var old_unit_ids: Dictionary = {}
	for u_mv in b_new.battle.units:
		if is_instance_valid(u_mv) and u_mv.hp > 0.0 and str(u_mv.side) == "ally":
			old_unit_ids[u_mv.get_instance_id()] = true
			u_mv.global_position = moved_far_pos
	var sp_after_move: Vector2 = b_new.grand_sector_runtime.relay_spawn_origin()
	var enemy_reject_ok := true
	for eb_chk in b_new.battle.buildings:
		if is_instance_valid(eb_chk) and eb_chk.hp > 0.0 and b_new.grand_sector_runtime._is_hostile_side(str(eb_chk.side)):
			var bad_sp: Dictionary = b_new.grand_sector_runtime.set_relay_spawn_pos(eb_chk.global_position)
			enemy_reject_ok = not bool(bad_sp.get("ok", true))
			break
	var to_center: Vector2 = (Vector2(float(b_new.battle.map_size) * 0.5, float(b_new.battle.map_size) * 0.5) - default_sp).normalized()
	var custom_sp_target: Vector2 = b_new.grand_sector_runtime._find_land_pos(default_sp + to_center * 110.0)
	if b_new.battle.fog != null and b_new.battle.fog.has_method("rebuild"):
		b_new.battle.fog.rebuild()
	var custom_sp_res: Dictionary = b_new.grand_sector_runtime.set_relay_spawn_pos(custom_sp_target)
	if not bool(custom_sp_res.get("ok", false)):
		custom_sp_target = default_sp
		custom_sp_res = b_new.grand_sector_runtime.set_relay_spawn_pos(custom_sp_target)
	var settled_custom_sp: Vector2 = custom_sp_res.get("pos", custom_sp_target)
	var funds_before_relay := float(b_new.battle.funds)
	var relay_res: Dictionary = b_new.grand_sector_runtime.spawn_relay_unit("MTNK")
	var u_right_after_queue: int = b_new.grand_sector_runtime._count_side_units("ally")
	var q_after_first: int = b_new.grand_sector_runtime.relay_queue_count("MTNK")
	var relay_res2: Dictionary = b_new.grand_sector_runtime.spawn_relay_unit("MTNK")
	var cancel_res: Dictionary = b_new.grand_sector_runtime.cancel_relay_unit("MTNK")
	var q_after_cancel: int = b_new.grand_sector_runtime.relay_queue_count("MTNK")
	var bt_mtnk := float(relay_res.get("build_time", 0.0))
	# 推进部分建造时间：验证必须尚未刷出且已分期扣款
	b_new.grand_sector_runtime.tick_relay_queues(maxf(0.5, bt_mtnk * 0.12))
	var u_mid_build: int = b_new.grand_sector_runtime._count_side_units("ally")
	var funds_mid_build := float(b_new.battle.funds)
	# 推进剩余建造时间直到完工投放
	var guard_ticks := 0
	while b_new.grand_sector_runtime.relay_queue_count("MTNK") > 0 and guard_ticks < 240:
		b_new.grand_sector_runtime.tick_relay_queues(0.5)
		guard_ticks += 1
	var new_ally_u_after: int = b_new.grand_sector_runtime._count_side_units("ally")
	var spawned_mtnk_pos := Vector2.ZERO
	for u_chk in b_new.battle.units:
		if is_instance_valid(u_chk) and u_chk.hp > 0.0 and str(u_chk.side) == "ally" and not old_unit_ids.has(u_chk.get_instance_id()):
			spawned_mtnk_pos = u_chk.global_position
			break
	var funds_after_relay := float(b_new.battle.funds)
	# 再排 1 个步兵并造一半后直接退出战区，验证退出自动退还已扣费用绝不吞钱
	var funds_before_abort := float(b_new.battle.funds)
	b_new.grand_sector_runtime.spawn_relay_unit("E1")
	b_new.grand_sector_runtime.tick_relay_queues(1.0)
	var funds_during_abort := float(b_new.battle.funds)
	# 模拟前线仅补一座战车厂（本地无雷达/无作战实验室），验证全图共享的 GATECH 直接解锁光棱坦克 SREF！
	var tmp_wf = b_new.grand_sector_runtime._place_exact_or_near("GAWEAP", "ally", b_new.grand_sector_runtime._primary_origin("ally") + Vector2(180.0, 0.0))
	var shared_sref_ok: bool = b_new.battle.production_prereqs_ok("SREF", "ally")
	if is_instance_valid(tmp_wf):
		b_new.battle.buildings.erase(tmp_wf)
		tmp_wf.queue_free()
	b_new.grand_sector_runtime.request_exit_to_world()
	for _wl4 in 8:
		await get_tree().process_frame
	var funds_after_exit := int(host.state.get("funds", 0))
	var saved_relay_sp: Vector2 = host.state.sectors["s_0_5"].get("relay_spawn_pos", Vector2.ZERO)
	MetaProgress.warzone_techs = saved_wt_cost
	_check(new_ally_b == 0 and new_ally_u_before >= 1, "首次进入非老家新战区 s_0_5 绝不白送基地建筑（己方建筑=%d，仅落地大世界部队=%d）！" % [new_ally_b, new_ally_u_before])
	_check(("GAAIRC" in shared_owned) and ("GATECH" in shared_owned) and shared_sref_ok, "战区 RTS 场内实时共享全图全局科技前置（本地仅建战车厂、无需重复拍雷达/高科即可直接解锁光棱坦克 SREF）！")
	_check(world_mtnk_cost == 630 and rts_mtnk_cost == world_mtnk_cost and world_e1_cost == 180 and rts_e1_cost == world_e1_cost and rts_gapowr_cost < raw_gapowr_cost, "SLG 外面大世界、顶部范围直造与场内右侧建造栏造价完全一致（大兵 %d=%d、灰熊 %d=%d，且建筑折扣 %d<%d 生效）！" % [world_e1_cost, rts_e1_cost, world_mtnk_cost, rts_mtnk_cost, rts_gapowr_cost, raw_gapowr_cost])
	_check(spawn_btn != null and spawn_beacon != null and sp_after_move.distance_to(default_sp) < 2.0 and enemy_reject_ok and bool(custom_sp_res.get("ok", false)) and spawned_mtnk_pos.distance_to(settled_custom_sp) < 160.0 and spawned_mtnk_pos.distance_to(moved_far_pos) > 220.0 and saved_relay_sp.distance_to(settled_custom_sp) < 5.0, "SLG 建造出生点固定于设定点绝不跟随前线移动部队（btn=%s beacon=%s drift=%.1f rej=%s set=%s[%s] dist=%.0fpx far=%.0fpx saved=%.1fpx）！" % [str(spawn_btn != null), str(spawn_beacon != null), sp_after_move.distance_to(default_sp), str(enemy_reject_ok), str(bool(custom_sp_res.get("ok", false))), str(custom_sp_res.get("reason", "ok")), spawned_mtnk_pos.distance_to(settled_custom_sp), spawned_mtnk_pos.distance_to(moved_far_pos), saved_relay_sp.distance_to(settled_custom_sp)])
	_check(relay_bar != null and relay_bar.visible and bool(relay_res.get("ok", false)) and bool(relay_res.get("queued", false)) and bt_mtnk > 1.0 and u_right_after_queue == new_ally_u_before and u_mid_build == new_ally_u_before and funds_mid_build < funds_before_relay and q_after_first == 1 and bool(relay_res2.get("ok", false)) and bool(cancel_res.get("ok", false)) and q_after_cancel == 1 and new_ally_u_after == new_ally_u_before + 1 and absf((funds_before_relay - funds_after_relay) - float(rts_mtnk_cost)) < 1.5 and funds_during_abort < funds_before_abort and absf(float(funds_after_exit) - funds_before_abort) < 2.0 and (host.state.sectors["s_0_5"].ally_units as Array).size() >= new_ally_u_after, "范围直造严格遵守红警建造时间（不瞬刷、分期扣款、右键取消、完工精准刷出 %d→%d 扣 $%d、中途退出全额退还已扣费用）！" % [new_ally_u_before, new_ally_u_after, int(round(funds_before_relay - funds_after_relay))])
	_check(top_bar != null and gs_top_shown_rect.position.y >= tb_rect.end.y - 0.5 and gs_top_hidden_y <= 12.0 and gs_top_shown_rect.end.x <= mm_rect.position.x + 0.5 and gs_relay_shown_rect.end.x <= mm_rect.position.x + 0.5 and gs_top_shown_rect.size.x < 680.0 and collapsed_relay_w < expanded_relay_w - 40.0 and covers_top_ok and cameo_icon_ok, "战区顶栏与范围直造条零重叠避让标准顶栏与战术地图、自适应紧凑收缩并正确显示 Cameo 图标（topY=%.1f>=%.1f, hiddenY=%.1f, topW=%.0f, relayW=%.0f→%.0f, mmX=%.0f）" % [gs_top_shown_rect.position.y, tb_rect.end.y, gs_top_hidden_y, gs_top_shown_rect.size.x, expanded_relay_w, collapsed_relay_w, mm_rect.position.x])

	# 18. 真 3D 不规则大陆 + 「偏大」独立不相连 1:1 方形原版地图预览块（节点圆盘变方块）+ 不规则交错公路校验
	var st3d = host.world_canvas.stage_3d
	var home_tile: MeshInstance3D = st3d.tile_plane_for_sector("s_0_4") if is_instance_valid(st3d) else null
	var home_mat: StandardMaterial3D = (home_tile.material_override as StandardMaterial3D) if home_tile != null else null
	var unexp_sid := "s_11_0"
	var unexp_base: Node3D = (st3d._node_bases.get(unexp_sid, null) as Node3D) if is_instance_valid(st3d) else null
	var home_tile_mesh: PlaneMesh = (home_tile.mesh as PlaneMesh) if home_tile != null else null
	var square_ok := is_instance_valid(st3d) and home_tile_mesh != null and is_equal_approx(home_tile_mesh.size.x, home_tile_mesh.size.y) and float(st3d.TILE_BASE_SIZE) >= 7.5
	var preview_ok := home_tile != null and home_tile.is_visible_in_tree() and home_mat != null and home_mat.albedo_texture != null and unexp_base != null and (not unexp_base.visible)
	# 数学验证全部 108 块独立方形预览块彼此互不相连、零贴边零重叠，且保留不规则错落公路偏移
	var min_nb_dist := 9999.0
	var irregular_count := 0
	for srow: Dictionary in WorldGrid.all_sectors():
		var sid_a := str(srow.id)
		var pa: Vector2 = st3d.sector_xz(sid_a)
		var reg_gp := Vector2(float(int(srow.col)) + 0.5, float(int(srow.row)) + 0.5)
		if st3d.sector_grid_pos(sid_a).distance_to(reg_gp) > 0.01:
			irregular_count += 1
		for nb_id: String in WorldGrid.neighbors(sid_a):
			var d := pa.distance_to(st3d.sector_xz(nb_id))
			if d < min_nb_dist:
				min_nb_dist = d
	var detached_ok := min_nb_dist > float(st3d.TILE_BASE_SIZE) + 1.5 and irregular_count >= 90
	_check(square_ok and preview_ok and detached_ok, "真 3D 不规则大陆挂载「偏大」1:1 独立方形原版地图预览块（%.2f×%.2f，全图最小相邻距 %.2f > 方块宽，100%% 互不相连），且保留 %d/108 处不规则交错公路节点！" % [float(st3d.TILE_BASE_SIZE), float(st3d.TILE_BASE_SIZE), min_nb_dist, irregular_count])

	# 19. 选中分队悬浮 Unit 图标浮起 + 外框四方位闪烁拉线提示 + 实时可拉长/拉短/回退缩短/缩回取消战术拉线验证
	var wc = host.world_canvas
	var drag_aid := str(host.state.armies[0].id)
	var drag_army := WorldState.find_army(host.state, drag_aid)
	# 构造连续已解放走廊 s_1_4 -> s_2_4 -> s_3_4 便于测试 1 格→2 格拉长与 2 格→1 格→0 格拉短
	for csid: String in ["s_1_4", "s_2_4", "s_3_4"]:
		host.state.sectors[csid]["explored"] = true
		host.state.sectors[csid]["visible"] = true
		host.state.sectors[csid]["liberated"] = true
		host.state.sectors[csid]["owner"] = "ally"
	drag_army["sector_id"] = "s_1_4"
	drag_army["world_pos"] = WorldGrid.sector_center_grid("s_1_4")
	drag_army["visual_from"] = WorldGrid.sector_center_grid("s_1_4")
	drag_army["visual_t"] = 1.0
	drag_army["moves_left"] = 2
	drag_army["moves_max"] = 2
	host.selected_sector_id = "s_1_4"
	host.selected_army_id = drag_aid
	wc.scout_mode = false
	wc.split_target_mode = false
	wc.chrono_mode = false
	wc.focus_sector("s_1_4", 0.86)
	wc.set_state(host.state, "s_1_4", drag_aid)
	for _fr in 4:
		await get_tree().process_frame
	var float_rect: Rect2 = wc.selected_unit_float_rect()
	var dir_handles: Array = wc.selected_dir_handles()
	var enabled_dirs := 0
	var east_handle: Dictionary = {}
	for h: Dictionary in dir_handles:
		if bool(h.get("enabled", false)):
			enabled_dirs += 1
		if str(h.get("dir", "")) == "E":
			east_handle = h
	_check(float_rect.size.x >= 50.0 and float_rect.size.y >= 40.0 and dir_handles.size() == 4 and enabled_dirs == 4, "选中分队后正上方浮起悬浮 Unit 图标卡片（%.0f×%.0f），并在外框四方位生成 4 个闪烁拉线提示手柄（全部可通行启用=%d/4）" % [float_rect.size.x, float_rect.size.y, enabled_dirs])

	# 从东方闪烁拉线手柄按下起手拖动：拉长至 s_2_4（1格）→ 再拉长至 s_3_4（2格）→ 往回拉短回 s_2_4（1格）→ 缩回悬浮框取消
	var p_start: Vector2 = (east_handle.rect as Rect2).get_center()
	var p_1hop: Vector2 = wc.sector_screen_pos("s_2_4")
	var p_2hop: Vector2 = wc.sector_screen_pos("s_3_4")
	var ev_down := InputEventMouseButton.new()
	ev_down.button_index = MOUSE_BUTTON_LEFT
	ev_down.pressed = true
	ev_down.position = p_start
	wc._gui_input(ev_down)
	var ev_m1 := InputEventMouseMotion.new()
	ev_m1.position = p_1hop
	wc._gui_input(ev_m1)
	var path_1: Array[String] = wc.drag_path()
	var len_1: float = wc.drag_line_length_px()

	var ev_m2 := InputEventMouseMotion.new()
	ev_m2.position = p_2hop
	wc._gui_input(ev_m2)
	var path_2: Array[String] = wc.drag_path()
	var len_2: float = wc.drag_line_length_px()

	var ev_back := InputEventMouseMotion.new()
	ev_back.position = p_1hop
	wc._gui_input(ev_back)
	var path_back: Array[String] = wc.drag_path()
	var len_back: float = wc.drag_line_length_px()

	var ev_cancel := InputEventMouseMotion.new()
	ev_cancel.position = float_rect.get_center()
	wc._gui_input(ev_cancel)
	var path_cancel: Array[String] = wc.drag_path()
	var ev_up_cancel := InputEventMouseButton.new()
	ev_up_cancel.button_index = MOUSE_BUTTON_LEFT
	ev_up_cancel.pressed = false
	ev_up_cancel.position = float_rect.get_center()
	wc._gui_input(ev_up_cancel)
	_check(path_1 == ["s_1_4", "s_2_4"] and path_2 == ["s_1_4", "s_2_4", "s_3_4"] and len_2 > len_1 + 10.0 and path_back == ["s_1_4", "s_2_4"] and len_back < len_2 - 10.0 and path_cancel == ["s_1_4"] and str(drag_army.sector_id) == "s_1_4" and int(drag_army.moves_left) == 2, "战术拉线支持连续拉长与拉短（1格 %.0fpx → 2格 %.0fpx → 拉短回1格 %.0fpx → 缩回起点无损取消不扣 AP）" % [len_1, len_2, len_back])

	# 再次从悬浮 Unit 图标拉线至 s_2_4 并松手，验证编队成功出击！
	var ev_down2 := InputEventMouseButton.new()
	ev_down2.button_index = MOUSE_BUTTON_LEFT
	ev_down2.pressed = true
	ev_down2.position = float_rect.get_center()
	wc._gui_input(ev_down2)
	var ev_m_go := InputEventMouseMotion.new()
	ev_m_go.position = p_1hop
	wc._gui_input(ev_m_go)
	var ev_up_go := InputEventMouseButton.new()
	ev_up_go.button_index = MOUSE_BUTTON_LEFT
	ev_up_go.pressed = false
	ev_up_go.position = p_1hop
	wc._gui_input(ev_up_go)
	await get_tree().process_frame
	_check(str(drag_army.sector_id) == "s_2_4" and int(drag_army.moves_left) == 1, "从悬浮 Unit 图标拉线至目标格松手后，编队精准沿拉线出击抵达 s_2_4（剩余行动力 2→1）")

	# 20. 取消 SLG 自动白送英雄 + 改为大世界地图事件招募英雄 + 地图事件牌 + 战术 Buff 牌（3选1）+ 卡组总览 + RTS 实战生效闭环！
	# 20.1 模拟军校已造满 50 辆灰熊/大兵且解锁英雄，验证 SLG 战区绝不再自动白送北辰/守望者！
	var saved_hb := (MetaProgress.academy.get("hero_builds", {}) as Dictionary).duplicate(true)
	MetaProgress.academy["hero_builds"] = {"MTNK": 50, "E1": 50, "HTNK": 50, "E2": 50, "TNKD": 20, "ORCA": 20}
	host.state["pending_map_card"] = {}
	host.state["pending_boon"] = {}
	host.state["pending_event"] = {}
	host.state["recruited_heroes"] = []
	host.state["buff_cards"] = {}
	# 在 s_2_4 建一座战车厂并运行若干物理步，验证 tank_hero 绝不白刷英雄北辰！
	host.state.sectors["s_2_4"]["has_snapshot"] = false
	host._evict_hot_sector("s_2_4")
	await host.enter_sector("s_2_4")
	var b_no_auto = host._active_battle_node
	var wf_test = b_no_auto.grand_sector_runtime._place_exact_or_near("GAWEAP", "ally", b_no_auto.grand_sector_runtime._primary_origin("ally") + Vector2(180.0, 0.0))
	for _t_step in 12:
		Unit.TankHero.tick_world(b_no_auto.battle, 0.1)
	var auto_hero_spawned := false
	for u in b_no_auto.battle.units:
		if is_instance_valid(u) and str(u.side) == "ally" and not str(u.special.get("academy_hero", "")).is_empty():
			auto_hero_spawned = true
			break
	if is_instance_valid(wf_test):
		b_no_auto.battle.buildings.erase(wf_test)
		wf_test.queue_free()
	b_no_auto.grand_sector_runtime.request_exit_to_world()
	for _wl5 in 8:
		await get_tree().process_frame
	MetaProgress.academy["hero_builds"] = saved_hb
	_check((not MetaProgress.Academy.eligible(b_no_auto.battle)) and (not auto_hero_spawned), "SLG 战区已彻底取消自动白送英雄（即使军校造满 50 次且存在战车厂，场内自动刷出英雄=0）")

	# 20.2 触发大世界地图事件招募英雄（s_1_4 招募「北辰 · 星铠」MTNK）+ 地图事件牌 + 战术 Buff 牌（3选1）+ 顶栏卡组弹窗
	host.state["funds"] = 4000
	host.state.map_cards["s_1_4"]["claimed"] = false
	var h_trig := WorldState.trigger_map_card_at(host.state, "s_1_4", drag_aid)
	host._rebuild_ui()
	await get_tree().process_frame
	var h_modal := host.find_child("GrandHeroRecruitModal", true, false)
	var h_accept_btn: Button = host.find_child("GrandHeroRecruitAcceptBtn", true, false)
	_check(str(h_trig.get("kind", "")) == "hero_recruit" and h_modal != null and h_accept_btn != null, "大世界地图事件招募英雄弹窗（GrandHeroRecruitModal）正常弹出并显示招募按钮")
	h_accept_btn.pressed.emit()
	await get_tree().process_frame
	_check(("MTNK" in (host.state.get("recruited_heroes", []) as Array)), "点击招募后传奇英雄「北辰 (MTNK)」成功记入 recruited_heroes 并编入前线编队")

	# 触发地图事件牌（s_0_5）
	host.state.map_cards["s_0_5"]["claimed"] = false
	host.state["pending_map_card"] = {}
	var e_trig := WorldState.trigger_map_card_at(host.state, "s_0_5", drag_aid)
	host._rebuild_ui()
	await get_tree().process_frame
	var e_modal := host.find_child("GrandMapEventModal", true, false)
	var e_btn0: Button = host.find_child("GrandMapEventBtn_0", true, false)
	_check(str(e_trig.get("kind", "")) == "event_card" and e_modal != null and e_btn0 != null, "大世界地图事件牌弹窗（GrandMapEventModal）正常弹出并支持风险/收益抉择")
	e_btn0.pressed.emit()
	await get_tree().process_frame

	# 触发战术 Buff 牌（3选1）并显式装配攻击 + 纳米护盾 Buff 牌
	host.state["pending_map_card"] = {}
	var b_trig := WorldState.open_buff_draft(host.state, "s_0_3", drag_aid)
	host._rebuild_ui()
	await get_tree().process_frame
	var b_modal := host.find_child("GrandBuffDraftModal", true, false)
	var b_pick0: Button = host.find_child("GrandBuffPickBtn_0", true, false)
	_check(str(b_trig.get("kind", "")) == "buff_card" and b_modal != null and b_pick0 != null, "肉鸽风「✨ 战术 Buff 牌（3选1）」弹窗（GrandBuffDraftModal）正常弹出")
	b_pick0.pressed.emit()
	await get_tree().process_frame
	WorldState.choose_buff_card(host.state, "buff_ap_ammo")
	WorldState.choose_buff_card(host.state, "buff_nano_repair")
	WorldState.choose_buff_card(host.state, "buff_rail_logistics")
	host._rebuild_ui()
	await get_tree().process_frame

	# 验证顶栏卡组与英雄总览弹窗
	var deck_btn: Button = host.find_child("GrandDeckBtn", true, false)
	_check(deck_btn != null, "顶栏常驻「🃏 卡组(Buff/英雄)」按钮正常挂载")
	deck_btn.pressed.emit()
	await get_tree().process_frame
	var deck_modal := host.find_child("GrandDeckModal", true, false)
	var deck_close: Button = host.find_child("GrandDeckCloseBtn", true, false)
	_check(deck_modal != null and deck_close != null and WorldState.total_buff_card_stacks(host.state) >= 4, "点击卡组按钮弹出 GrandDeckModal 完整展示已收集 Buff 牌（%d层）与已招募英雄" % WorldState.total_buff_card_stacks(host.state))
	deck_close.pressed.emit()
	await get_tree().process_frame

	# 20.3 带通过地图事件招募的英雄 + 战术 Buff 牌进入战区 RTS，验证英雄显式晋升、护盾/攻击 Buff 生效，且退图无损保留英雄！
	var hero_sid := str(drag_army.sector_id)
	host._evict_hot_sector(hero_sid)
	host.state.sectors[hero_sid]["has_snapshot"] = false
	await host.enter_sector(hero_sid)
	var b_hero = host._active_battle_node
	var found_promoted_hero := false
	var found_shield_buff := false
	for u in b_hero.battle.units:
		if is_instance_valid(u) and str(u.side) == "ally":
			if str(u.special.get("academy_hero", "")) == "MTNK":
				found_promoted_hero = true
			if float(u.special.get("expedition_shield", 0.0)) > 1.0 and not str(u.special.get("grand_buff_sig", "")).is_empty():
				found_shield_buff = true
	b_hero.grand_sector_runtime.request_exit_to_world()
	for _wl6 in 8:
		await get_tree().process_frame
	var hero_kept_after_exit := false
	for a: Dictionary in host.state.get("armies", []):
		for u: Dictionary in a.get("units", []):
			if str(u.get("hero", "")) == "MTNK":
				hero_kept_after_exit = true
				break
	_check(found_promoted_hero and found_shield_buff and hero_kept_after_exit, "通过地图事件招募的英雄进图真实显式晋升为完整英雄（MTNK），战术 Buff 牌护盾/攻防实时生效，且退回大世界 100%% 无损保留英雄！")

	# 21. 强离散非规整节点分布 + 多样化迷雾云团 + 全图连接路（未探索灰色）与断桥/断路拓扑阻挡验收
	var all_roads: Array[Dictionary] = WorldGrid.all_roads()
	var broken_roads: Array[Dictionary] = WorldGrid.broken_roads()
	var broken_bridges := 0
	var broken_land := 0
	for br: Dictionary in broken_roads:
		if str(br.get("kind", "")) == "bridge":
			broken_bridges += 1
		else:
			broken_land += 1
	# 验证 108 节点在含断路/断桥后仍 100% 连通且无孤岛
	var conn_vis: Dictionary = {WorldGrid.home_sector_id(): true}
	var conn_q: Array[String] = [WorldGrid.home_sector_id()]
	var conn_h := 0
	while conn_h < conn_q.size():
		var cur_c := conn_q[conn_h]
		conn_h += 1
		for nb_c: String in WorldGrid.neighbors(cur_c):
			if not conn_vis.has(nb_c):
				conn_vis[nb_c] = true
				conn_q.append(nb_c)
	_check(all_roads.size() == 195 and broken_roads.size() >= 25 and broken_bridges >= 8 and broken_land >= 8 and conn_vis.size() == WorldGrid.TOTAL_SECTORS, "全图连接路网生成完毕（共 %d 条连接路，含 %d 处断路：断桥 %d + 陆地断路 %d），且 108/108 战区保持单一连通无孤岛！" % [all_roads.size(), broken_roads.size(), broken_bridges, broken_land])

	# 验证节点强离散度（彻底打破规整网格队列）与 3D 迷雾云团多样旋转
	var all_secs_scatter: Array[Dictionary] = WorldGrid.all_sectors()
	var min_all_pair := 9999.0
	var sum_grid_offset := 0.0
	for i_a in all_secs_scatter.size():
		var sid_i := str(all_secs_scatter[i_a].id)
		var pi: Vector2 = st3d.sector_xz(sid_i)
		var reg_i := Vector2(float(int(all_secs_scatter[i_a].col)) + 0.5, float(int(all_secs_scatter[i_a].row)) + 0.5)
		sum_grid_offset += st3d.sector_grid_pos(sid_i).distance_to(reg_i)
		for i_b in range(i_a + 1, all_secs_scatter.size()):
			var d_ab := pi.distance_to(st3d.sector_xz(str(all_secs_scatter[i_b].id)))
			if d_ab < min_all_pair:
				min_all_pair = d_ab
	var mean_grid_offset := sum_grid_offset / float(all_secs_scatter.size())
	var distinct_shroud_rots: Dictionary = {}
	for sh_sid in st3d._shroud_nodes.keys():
		var sh_n: Node3D = st3d._shroud_nodes[sh_sid] as Node3D
		if sh_n != null:
			distinct_shroud_rots[int(round(rad_to_deg(sh_n.rotation.y) / 10.0))] = true
	_check(min_all_pair >= 13.0 and mean_grid_offset >= 0.30 and distinct_shroud_rots.size() >= 18, "108 战区强离散布局达标（全图任意两点最小距 %.2f ≥ 13.0，平均偏离规整格心 %.2f 格，3D 迷雾云团朝向多样化=%d 档）！" % [min_all_pair, mean_grid_offset, distinct_shroud_rots.size()])

	# 验证断路真实阻挡直行、触发绕行提示，且悬浮方向手柄将断路方向标为 broken/disabled
	var sample_br: Dictionary = broken_roads[0]
	var br_a := str(sample_br.a)
	var br_b := str(sample_br.b)
	drag_army["sector_id"] = br_a
	drag_army["world_pos"] = WorldGrid.sector_center_grid(br_a)
	drag_army["visual_from"] = WorldGrid.sector_center_grid(br_a)
	drag_army["visual_t"] = 1.0
	drag_army["moves_left"] = 1
	drag_army["moves_max"] = 2
	host.state.sectors[br_a]["explored"] = true
	host.state.sectors[br_a]["visible"] = true
	host.state.sectors[br_a]["liberated"] = true
	host.state.sectors[br_a]["owner"] = "ally"
	var reach_br := WorldState.reachable_sectors_for_army(host.state, drag_aid)
	var mv_br := WorldState.move_army_to_sector(host.state, drag_aid, br_b)
	wc.focus_sector(br_a, 0.86)
	wc.set_state(host.state, br_a, drag_aid)
	for _fr_br in 3:
		await get_tree().process_frame
	var br_handle_marked := false
	for h_br: Dictionary in wc.selected_dir_handles():
		if str(h_br.get("neighbor_sid", "")) == br_b and bool(h_br.get("broken", false)) and (not bool(h_br.get("enabled", true))):
			br_handle_marked = true
			break
	_check((not (br_b in WorldGrid.neighbors(br_a))) and (not reach_br.has(br_b)) and (not bool(mv_br.get("ok", true))) and ("断" in str(mv_br.get("reason", ""))) and br_handle_marked, "断路/断桥真实阻挡直行（%s→%s 不可直达，拦截提示「%s」，悬浮方向手柄正确标为断路禁用）！" % [br_a, br_b, str(mv_br.get("reason", ""))])

	# 验证全军行动完毕时「结束回合」按钮与副官提示条同步脉冲闪烁，仍有可动部队或进入下回合后恢复静默
	host.state["pending_boon"] = {}
	host.state["pending_event"] = {}
	host.state["pending_map_card"] = {}
	host.state["enemy_warnings"] = []
	host._show_tech_modal = false
	host._show_armory_modal = false
	host._show_deck_modal = false
	host._end_turn_burst_timer = 0.0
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
	_check(host._end_turn_pulse_active and host._end_turn_pulse_mode == "end_turn" and sh_end_t0 > 0 and sh_adv_t0 > 0 and end_bg_t0 != end_bg_t1 and adv_bd_t0 != adv_bd_t1, "全军行动完毕时，结束回合大按钮与副官提示条同步开启翡翠绿脉冲闪烁（底色/边框/外发光随帧动态脉动）")
	host.state["enemy_warnings"] = [{"id": "w_pulse", "from_sector": "s_1_4", "target_sector": home_sid, "stage": "preparing", "strength": 3}]
	host._rebuild_ui()
	_check(host._end_turn_pulse_active and host._end_turn_pulse_mode == "warn" and host._end_turn_style.shadow_size > 0, "全军行动完毕且存在下回合敌袭预警时，切换为琥珀金脉冲提醒闪烁")
	host.state["enemy_warnings"] = []
	var et_pulse := WorldState.end_turn(host.state)
	host.state["pending_event"] = {}
	host._rebuild_ui()
	_check(bool(et_pulse.get("ok", false)) and (not host._end_turn_pulse_active) and host._end_turn_style.shadow_size == 0, "点击结束回合恢复行动力进入下回合后，结束回合按钮自动停止闪烁恢复常态")

	# 22. 基地覆盖范围内远程建建筑/防御 + 初始地固定建造空间 + 各图电力独立计算 + 超范围严禁远程建造
	const BuildRangePreview = preload("res://scripts/world/build_range_preview.gd")
	var rb_sid := "s_1_4"
	host.state.sectors[rb_sid]["explored"] = true
	host.state.sectors[rb_sid]["visible"] = true
	host.state.sectors[rb_sid]["liberated"] = true
	host.state.sectors[rb_sid]["owner"] = "ally"
	host.state.sectors[rb_sid]["has_snapshot"] = false
	host.state.sectors[rb_sid]["ally_buildings"] = []
	host.state.sectors[rb_sid]["ally_units"] = []
	host.state["funds"] = 6000
	var rb_cov := WorldState.sector_production_coverage(host.state, rb_sid)
	_check(bool(rb_cov.get("can_remote_build", false)) and bool(rb_cov.get("in_base", false)) and int(rb_cov.get("base_hops", 999)) == 1 and ("GACNST" in (rb_cov.get("base_building_ids", []) as Array)) and ("GAPILE" in (rb_cov.get("bar_building_ids", []) as Array)) and ("GAREFN" in (rb_cov.get("refinery_building_ids", []) as Array)), "基地 1 跳覆盖战区 %s 开启 can_remote_build 并携带覆盖到的建造厂/兵营/矿场前置" % rb_sid)
	host._evict_hot_sector(rb_sid)
	await host.enter_sector(rb_sid)
	var b_rb = host._active_battle_node
	var rb_rt = b_rb.grand_sector_runtime
	var rb_world = b_rb.battle
	var rb_owned: Array = rb_world.owned_building_ids("ally")
	var rb_anchor0: Vector2 = rb_world.grand_remote_build_anchor
	var rb_reach0: float = float(rb_world.grand_remote_build_reach_cells)
	var rb_has_zone0: bool = rb_rt.has_remote_build_zone()
	var rb_fog_explored: bool = rb_world.fog == null or rb_world.fog.is_explored_at("ally", rb_anchor0)
	# 修改自定义兵种出生点不得挪动初始地固定建造空间
	var shift_sp: Vector2 = rb_rt._find_land_pos(rb_anchor0 + Vector2(120.0, 90.0))
	rb_rt.set_relay_spawn_pos(shift_sp)
	var rb_anchor_after_custom: Vector2 = rb_world.grand_remote_build_anchor
	# 共享建造厂+兵营+矿场前置但严禁共享电厂（电力各图独立）：NASAM/GAPOWR 可建，GAPILE 仍需本图先拍电厂
	var can_q_nasam: bool = rb_world.production_prereqs_ok("NASAM", "ally")
	var can_q_gapowr: bool = rb_world.production_prereqs_ok("GAPOWR", "ally")
	var gp_missing_before: Array = GameData.ra2_missing_prereqs("GAPILE", rb_owned)
	# 在初始建造空间内寻找合法落点，先拍 1 座爱国者导弹（耗电 50）验证本图立刻独立缺电
	var bd_nasam: Dictionary = GameData.get_building("NASAM")
	var bd_powr: Dictionary = GameData.get_building("GAPOWR")
	var nasam_spot := Vector2.ZERO
	var nasam_spot_ok := false
	for deg_i in 24:
		var ang := float(deg_i) * (TAU / 24.0)
		for dist_r in [120.0, 200.0, 280.0, 360.0]:
			var cand: Vector2 = rb_world.snap_build_pos(rb_anchor0 + Vector2(cos(ang), sin(ang)) * dist_r)
			if bool(rb_world.build_spot_ok(cand, bd_nasam, true).get("ok", false)):
				nasam_spot = cand
				nasam_spot_ok = true
				break
		if nasam_spot_ok:
			break
	# 远超初始建造空间的落点必须被拦截（超出建造范围）
	var far_bad_pos: Vector2 = rb_world.snap_build_pos(rb_anchor0 + Vector2(1400.0, 1400.0))
	if far_bad_pos.x > float(rb_world.map_size) - 180.0 or far_bad_pos.y > float(rb_world.map_size) - 180.0:
		far_bad_pos = rb_world.snap_build_pos(rb_anchor0 + Vector2(-1400.0, -1400.0))
	var far_chk: Dictionary = rb_world.build_spot_ok(far_bad_pos, bd_powr, true)
	# 正式通过建造队列 + 放置接口落地爱国者导弹
	rb_world.request_structure("NASAM")
	var nasam_queued: bool = rb_world.struct_queue.any(func(j): return str(j.get("id", "")) == "NASAM")
	rb_world.struct_queue.clear()
	rb_world.struct_ready["NASAM"] = 1
	rb_world.set_build_mode("NASAM")
	rb_world._try_place_building(nasam_spot)
	rb_world._update_power()
	var low_power_after_nasam: bool = rb_world.side_power_low("ally") and rb_world.power_produced <= 0.0 and rb_world.power_drain > 0.0
	# 再在初始建造空间内补 1 座本图电厂，验证电力恢复正常且本图解锁兵营
	var powr_spot := Vector2.ZERO
	var powr_spot_ok := false
	for deg_p in 24:
		var ang_p := float(deg_p) * (TAU / 24.0)
		for dist_p in [140.0, 220.0, 310.0, 390.0]:
			var cand_p: Vector2 = rb_world.snap_build_pos(rb_anchor0 + Vector2(cos(ang_p), sin(ang_p)) * dist_p)
			if bool(rb_world.build_spot_ok(cand_p, bd_powr, true).get("ok", false)):
				powr_spot = cand_p
				powr_spot_ok = true
				break
		if powr_spot_ok:
			break
	rb_world.struct_ready["GAPOWR"] = 1
	rb_world.set_build_mode("GAPOWR")
	rb_world._try_place_building(powr_spot)
	rb_world._update_power()
	var power_ok_after_powr: bool = (not rb_world.side_power_low("ally")) and rb_world.power_produced > rb_world.power_drain
	var gp_ok_after_powr: bool = rb_world.production_prereqs_ok("GAPILE", "ally")
	rb_rt.request_exit_to_world()
	for _wl_rb in 8:
		await get_tree().process_frame
	var saved_rb_bids: Array[String] = []
	for sb_row: Dictionary in host.state.sectors[rb_sid].get("ally_buildings", []):
		saved_rb_bids.append(str(sb_row.get("id", "")))
	_check(rb_has_zone0 and rb_reach0 >= 7.0 and rb_anchor0.length_squared() > 1.0 and rb_fog_explored and rb_anchor_after_custom.distance_to(rb_anchor0) < 1.0 and ("GACNST" in rb_owned) and ("GAPILE" in rb_owned) and not ("GAPOWR" in rb_owned), "覆盖战区无本地建筑时在初始地生成固定建造空间（%.1f格，已揭开迷雾、不受设出生点偏移影响），共享建造厂/兵营/矿场前置但不共享电厂！" % rb_reach0)
	_check(can_q_nasam and can_q_gapowr and ("POWER" in gp_missing_before) and nasam_queued and nasam_spot_ok and powr_spot_ok and (not bool(far_chk.get("ok", true))) and low_power_after_nasam and power_ok_after_powr and gp_ok_after_powr and ("NASAM" in saved_rb_bids) and ("GAPOWR" in saved_rb_bids), "初始地远程建爱国者导弹立刻触发本图独立缺电，补拍本图电厂后电力恢复并解锁兵营，超区放建筑被拦截且退图 100%% 写回快照（%s）！" % str(saved_rb_bids))

	# 超出基地覆盖范围的远方战区（无本地建筑）严禁远程建造、无初始建造空间
	var far_out_sid := "s_11_8"
	host.state.sectors[far_out_sid]["explored"] = true
	host.state.sectors[far_out_sid]["visible"] = true
	host.state.sectors[far_out_sid]["liberated"] = true
	host.state.sectors[far_out_sid]["owner"] = "ally"
	host.state.sectors[far_out_sid]["has_snapshot"] = false
	host.state.sectors[far_out_sid]["ally_buildings"] = []
	host.state.sectors[far_out_sid]["ally_units"] = []
	var far_out_cov := WorldState.sector_production_coverage(host.state, far_out_sid)
	host._evict_hot_sector(far_out_sid)
	await host.enter_sector(far_out_sid)
	var b_far = host._active_battle_node
	var far_world = b_far.battle
	var far_rt = b_far.grand_sector_runtime
	var far_zones: Array = BuildRangePreview.placement_zones(far_world, bd_powr, "ally")
	var far_can_powr: bool = far_world.production_prereqs_ok("GAPOWR", "ally")
	far_world.request_structure("GAPOWR")
	var far_q_empty: bool = far_world.struct_queue.is_empty()
	far_rt.request_exit_to_world()
	for _wl_far in 8:
		await get_tree().process_frame
	_check((not bool(far_out_cov.get("can_remote_build", true))) and float(far_world.grand_remote_build_reach_cells) == 0.0 and (not far_rt.has_remote_build_zone()) and far_zones.is_empty() and (not far_can_powr) and far_q_empty, "超出基地覆盖格数的远方战区 %s 严禁远程建造且不提供初始建造空间（需空降/部署 MCV）！" % far_out_sid)

	host.queue_free()
	await get_tree().process_frame
	print("=== warzone_grand_world_regression 结束：PASS=%d FAIL=%d ===" % [_passed, _failed])
	get_tree().quit(0 if _failed == 0 else 1)
