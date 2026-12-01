extends Node
## 无头隔离回归：验证去除玩家侧 GM 解锁文案、GM 控制台分页布局、古老功能清理及补齐的新 GM 命令。

const Tech = preload("res://scripts/rules/production_technology.gd")
const Research = preload("res://scripts/expedition/research.gd")
const CampaignCG = preload("res://scripts/ui/campaign_cg_catalog.gd")

var checks := 0
var failed := 0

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

func _collect_texts(root: Node, out: Array[String]) -> void:
	if root is Label:
		out.append((root as Label).text)
	elif root is Button:
		out.append((root as Button).text)
	if root is Control and not (root as Control).tooltip_text.is_empty():
		out.append((root as Control).tooltip_text)
	for c in root.get_children():
		_collect_texts(c, out)

func _find_button_by_text(root: Node, needle: String) -> Button:
	if root is Button and (root as Button).text.contains(needle):
		return root
	for c in root.get_children():
		var hit := _find_button_by_text(c, needle)
		if hit != null:
			return hit
	return null

func run() -> void:
	print("=== 开始验证 GM 解锁文案清理、布局重构与新增 GM 功能 ===")
	MetaProgress.reset_save()
	Warzone.reset_campaign()
	GM.set_flag("unlock_warzone_slg", false)
	GM.set_flag("reveal_map", false)

	# 1. 验证战区指挥已永久解锁，主菜单直接可进入且不含锁定/GM提示
	var menu = load("res://scenes/main.tscn").instantiate()
	add_child(menu)
	await get_tree().process_frame
	var wz_btn: Button = menu.find_child("WarzoneMenuButton", true, false)
	check(wz_btn != null and not wz_btn.disabled, "主菜单战区指挥按钮已永久解锁且默认可点击")
	var wz_texts: Array[String] = []
	_collect_texts(wz_btn.get_parent(), wz_texts)
	var wz_joined := " | ".join(wz_texts)
	check(not wz_joined.contains("GM") and not wz_joined.contains("后台"), "主菜单战区指挥卡片与提示不含任何 GM/后台 解锁字样")
	check(not wz_joined.contains("暂未开放") and not wz_joined.contains("已锁定"), "主菜单战区指挥无锁定/暂未开放提示")
	menu.queue_free()

	var wz_open_scene = load("res://scenes/warzone.tscn").instantiate()
	add_child(wz_open_scene)
	await get_tree().process_frame
	var wz_screen_texts: Array[String] = []
	_collect_texts(wz_open_scene, wz_screen_texts)
	var wz_screen_joined := " | ".join(wz_screen_texts)
	check(not wz_screen_joined.contains("GM") and not wz_screen_joined.contains("前往后台"), "战区界面不含 GM 提示或前往后台按钮")
	check(wz_open_scene.find_child("WarzoneLockedHeading", true, false) == null and wz_open_scene.find_child("GoAdminGMButton", true, false) == null, "战区界面已永久解锁，不再显示锁定门禁与前往后台按钮")
	wz_open_scene.queue_free()
	await get_tree().process_frame

	# 2. 验证后台首页布局、默认标签页与古老功能清理
	var admin = load("res://scenes/admin.tscn").instantiate()
	add_child(admin)
	await get_tree().process_frame
	var top_tabs: TabContainer = null
	for c in admin.find_children("*", "TabContainer", true, false):
		if c.get_tab_count() >= 4 and c.get_tab_title(0) == "GM 控制台":
			top_tabs = c
			break
	check(top_tabs != null and top_tabs.current_tab == 0, "后台默认首页为「GM 控制台」标签页")
	var console: GMConsole = admin.find_child("GM 控制台", true, false).get_child(0)
	check(console != null and console._tabs.get_tab_count() == 3, "GM 控制台重构为 3 个清晰功能分页")
	check(console._tabs.current_tab == 2, "后台嵌入模式下 GM 控制台默认聚焦「局外与模式」页")
	check(_find_button_by_text(console, "跳过倒计时") == null, "已删除古老的「跳过倒计时」按钮")
	check(_find_button_by_text(console, "热重载 data/") == null, "已删除过时的「热重载 data/」按钮")
	check(_find_button_by_text(console, "×4") == null and _find_button_by_text(console, "×8") == null, "已删除失效的 ×4 / ×8 倍速按钮")
	check(_find_button_by_text(console, "×1.5") != null and _find_button_by_text(console, "×3") != null, "倍速按钮已更新为真实的 ×0.5 / ×1 / ×1.5 / ×2 / ×3")

	# 切换到「系统状态」检查无 cards.json 古老占位
	top_tabs.current_tab = top_tabs.get_tab_count() - 1
	await get_tree().process_frame
	var info_texts: Array[String] = []
	_collect_texts(top_tabs.get_tab_control(top_tabs.current_tab), info_texts)
	check(not (" | ".join(info_texts)).contains("抽卡占位"), "系统状态页已清除古老的 cards.json 抽卡占位文案")
	top_tabs.current_tab = 0
	await get_tree().process_frame

	# 3. 验证局外新增货币、票券、科技、远征研究、CG、外观及防误触重置
	console.find_child("GrantWarPoints", true, false).pressed.emit()
	console.find_child("GrantSkillTickets", true, false).pressed.emit()
	console.find_child("GrantSkinTickets", true, false).pressed.emit()
	console.find_child("GrantCardShards", true, false).pressed.emit()
	console.find_child("GrantTalentPoints", true, false).pressed.emit()
	MetaProgress.load_save()
	check(int(MetaProgress.balance("war_points")) == 500, "GM 发放战略点 +500 并落盘")
	check(int(MetaProgress.academy.get("tickets", 0)) == 20, "GM 发放技能券 +20 并落盘")
	check(int(MetaProgress.academy.get("skin_ticket", 0)) == 5, "GM 发放皮肤券 +5 并落盘")
	check(int(MetaProgress.academy.get("card_shards", 0)) == 200, "GM 发放技能碎片 +200 并落盘")
	check(MetaProgress.owned_talent_points == 10, "GM 发放天赋点 +10 并落盘")

	console.find_child("UnlockAllTechnologies", true, false).pressed.emit()
	var expected_tech_count := 0
	for tid: String in Tech.NODES:
		if tid not in Tech.BUNKER_LEVELS:
			expected_tech_count += 1
	check(MetaProgress.researched_count() == expected_tech_count, "GM 一键解锁全部永久科技（%d 项）" % expected_tech_count)

	console.find_child("MaxExpeditionResearch", true, false).pressed.emit()
	var all_exp_max := true
	for branch: String in Research.NODES:
		if Research.current_level(branch) != Research.NODES[branch].size():
			all_exp_max = false
	check(all_exp_max, "GM 一键拉满全部 5 条远征永久研究分支")

	console.find_child("UnlockAllCG", true, false).pressed.emit()
	var all_cg := true
	for g: Dictionary in CampaignCG.GROUPS:
		for clip in g.get("clips", []):
			if MetaProgress.campaign_cg.get(str(clip[0])) != true:
				all_cg = false
	check(all_cg, "GM 一键解锁全部战役 CG")

	console.find_child("UnlockAllCosmetics", true, false).pressed.emit()
	check(MetaProgress.cosmetic_owned("winter") and MetaProgress.cosmetic_owned("spectrum") and MetaProgress.cosmetic_owned("angel") and MetaProgress.cosmetic_owned("obsidian_night_owl"), "GM 一键解锁全部涂装、挂件、皮肤与武器特效")

	# 战区资源发放
	check(Warzone.start_new("allied", 20261130), "初始化战区存档用于 GM 资源测试")
	var wz_funds_before := int(Warzone.state.funds)
	var wz_sup_before := int(Warzone.state.supply)
	console.find_child("WarzoneGrantResources", true, false).pressed.emit()
	check(int(Warzone.state.funds) == wz_funds_before + 500 and int(Warzone.state.supply) >= wz_sup_before, "GM 战区资金 +500 生效并落盘（补给运力上限保持有效）")
	Warzone.reset_campaign()

	# 重置局外存档二次点击确认
	var reset_btn := _find_button_by_text(console, "重置局外存档")
	check(reset_btn != null, "存在重置局外存档按钮")
	reset_btn.pressed.emit()
	check(int(MetaProgress.balance("war_points")) == 500 and reset_btn.text.contains("再次点击确认"), "首次点击重置局外存档仅进入确认态，不误删档")
	reset_btn.pressed.emit()
	check(int(MetaProgress.balance("war_points")) == 0 and MetaProgress.researched_count() == 0, "二次点击确认后成功重置局外存档")

	# 局外误点战斗命令安全拦截
	check(GM.cmd_add_funds(1000.0) == "请先进入对局" and GM.cmd_ready_superweapons() == "请先进入对局" and GM.cmd_heal_allies() == "请先进入对局", "未进入对局时所有战斗命令安全提示请先进入对局")
	admin.queue_free()
	await get_tree().process_frame

	# 4. 验证局内新增 GM 功能（全图透视、超武就绪、全员回满血、本局全科技、删除选中单位）
	BattleRequest.configure_skirmish(MatchRules.EXTENDED, {
		"map_size": 2400, "starting_funds": 5000, "country": "美国", "enemy_base": "soviet", "difficulty": 0, "fog_of_war": true
	})
	var screen = load("res://scenes/battle.tscn").instantiate()
	add_child(screen)
	await get_tree().process_frame
	await get_tree().process_frame

	var world = screen.battle
	var hud = screen.hud
	hud._toggle_gm()
	await get_tree().process_frame
	check(hud.gm_console._tabs.current_tab == 0, "普通战场打开 GM 控制台默认停在「局内战斗」页")

	# 测试全图透视开关与关闭后不污染探索记录
	var far_pt := Vector2(world.map_size - 160.0, world.map_size - 160.0)
	check(world.fog != null and not world.fog.is_visible_at("ally", far_pt) and not world.fog.is_explored_at("ally", far_pt), "初始远角点处于未探索战争迷雾")
	GM.set_flag("reveal_map", true)
	check(world.fog.is_visible_at("ally", far_pt), "开启全图透视后远角点立即变为实时可见")
	GM.set_flag("reveal_map", false)
	check(not world.fog.is_visible_at("ally", far_pt) and not world.fog.is_explored_at("ally", far_pt), "关闭全图透视后恢复原探索状态且不污染未探索迷雾")

	# 测试己方全员回满血
	var ally_unit = world.spawn_unit("MTNK", "ally", world.player_start() + Vector2(120, 0))
	check(ally_unit != null, "生成我方受损测试单位")
	ally_unit.hp = ally_unit.max_hp * 0.25
	var heal_msg := GM.cmd_heal_allies()
	check(is_equal_approx(ally_unit.hp, ally_unit.max_hp) and heal_msg.contains("回满血量"), "GM 己方全员回满血生效")

	# 测试超武瞬间就绪
	var sw_b = world._place_building("GAWEAT", "ally", world.player_start() + Vector2(220, 120), true)
	if sw_b != null:
		sw_b.under_construction = false
		sw_b._sw_charge = 0.0
	var sw_msg := GM.cmd_ready_superweapons()
	check(sw_b != null and sw_b._sw_charge >= sw_b.sw_recharge() and sw_msg.contains("立即就绪"), "GM 超武瞬间就绪生效")

	# 测试解锁本局全部生产科技
	var tech_msg := GM.cmd_unlock_all_battle_tech()
	check(world.production_technology.is_unlocked("structure_queue_3", "ally") and world.production_technology.is_unlocked("unit_queue_5", "ally") and tech_msg.contains("生产科技"), "GM 一键解锁本局全部生产科技生效")

	# 测试删除选中单位
	var del_u = world.spawn_unit("E1", "enemy", world.player_start() + Vector2(180, 60))
	world.selected_units = [del_u]
	var del_msg := GM.cmd_unit_tools({"action": "delete"})
	await get_tree().process_frame
	check(not world.units.has(del_u) and del_msg.contains("已删除 1 个选中单位"), "GM 删除选中单位生效")

	# 测试倍速同步
	BattleClock.set_speed(1.5)
	check(is_equal_approx(GM.fast_forward, 1.5), "BattleClock 1.5× 倍速精确应用")

	screen.free()
	BattleRequest.reset()
	MetaProgress.reset_save()
	await get_tree().process_frame

	print("=== 验证结束：通过 %d / %d，失败 %d ===" % [checks - failed, checks, failed])
	get_tree().quit(0 if failed == 0 else 1)
