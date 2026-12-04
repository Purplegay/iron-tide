extends Node
## 无头回归测试：验证独立 C&C4 GDI 指挥官养成界面、全量 106 项官方图标与中文名称、随等级自动激活、筛选、主菜单/大厅入口与局内研发菜单图标。

const Commander = preload("res://scripts/rules/cnc4_commander.gd")
const Catalog = preload("res://scripts/rules/cnc4_commander_catalog.gd")

var checks := 0
var failed := 0

func check(ok: bool, label: String) -> void:
	checks += 1
	if ok:
		print("[PASS] " + label)
	else:
		failed += 1
		push_error("[FAIL] " + label)

func _settle(frames := 3) -> void:
	for _i in frames:
		await get_tree().process_frame

func _ready() -> void:
	if not OS.get_user_data_dir().contains("CodexIronTideValidation"):
		push_error("必须使用隔离存档目录运行测试")
		get_tree().quit(2)
		return
	run.call_deferred()

func run() -> void:
	print("=== 开始验证 C&C4 GDI 指挥官独立养成界面（自动激活 + 全量图标） ===")
	MetaProgress.reset_save()
	MetaProgress.cnc4_commander = {"GDI": {"xp": 0, "grants": {}}}
	MetaProgress.save()

	# 1. 全量 106 项 GDI 授权图标与中文名核验，及 Lv.1 自动激活验证
	var ents: Dictionary = Commander.rules().entitlements
	var gdi_count := 0
	var lv1_count := 0
	var lv1_active := 0
	var lv2_active_at_lv1 := 0
	var missing_icons: Array[String] = []
	var raw_names: Array[String] = []
	var empty_descs: Array[String] = []
	var unique_icons := {}
	for eid: String in ents:
		var row: Dictionary = ents[eid]
		if str(row.get("faction", "")) != "GDI":
			continue
		gdi_count += 1
		if int(row.level) == 1:
			lv1_count += 1
			if Commander.owned(eid):
				lv1_active += 1
		elif int(row.level) == 2 and Commander.owned(eid):
			lv2_active_at_lv1 += 1
		var ipath := Catalog.icon_path(row)
		var tex := Catalog.icon_texture(row)
		if tex == null or tex.get_width() <= 0:
			missing_icons.append("%s(%s)" % [eid, ipath])
		else:
			unique_icons[ipath] = true
		var nm := Catalog.display_name(row)
		if nm.begins_with("GDIInfantry") or nm.begins_with("GDIVehicle") or nm.begins_with("GDIAircraft") or nm.begins_with("GDIStructure") or nm.begins_with("Upgrade_") or nm.begins_with("SpecialPower_"):
			raw_names.append("%s=%s" % [eid, nm])
		if Catalog.description(row).is_empty():
			empty_descs.append(eid)

	check(gdi_count == 106, "GDI 指挥官授权总数正确 (%d == 106)" % gdi_count)
	check(lv1_count > 0 and lv1_active == lv1_count and lv2_active_at_lv1 == 0, "0 XP 时全部 %d 项 Lv.1 授权已自动激活，且 Lv.2 尚未激活" % lv1_count)
	check(missing_icons.is_empty(), "全部 106 项 GDI 授权均有有效原版 PNG 图标（缺失: %s）" % str(missing_icons))
	check(unique_icons.size() >= 80, "去重官方原版图标数量丰富（实际: %d）" % unique_icons.size())
	check(raw_names.is_empty(), "全部 106 项 GDI 授权均已中文化，零原始内部资产名（残留: %s）" % str(raw_names))
	check(empty_descs.is_empty(), "全部 106 项 GDI 授权均有中文说明（缺失: %s）" % str(empty_descs))

	# 2. 主界面外置入口校验
	var main_menu: Control = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	add_child(main_menu)
	main_menu.set_anchors_preset(Control.PRESET_TOP_LEFT)
	main_menu.size = Vector2(1600, 900)
	await _settle()
	var menu_cmd_btn: Button = main_menu.find_child("Cnc4CommanderMenuButton", true, false)
	var menu_cmd_icon: TextureRect = menu_cmd_btn.find_child("CommanderMenuIcon", true, false) if menu_cmd_btn != null else null
	var menu_pill: Control = menu_cmd_btn.find_child("CommanderStatusPill", true, false) if menu_cmd_btn != null else null
	var menu_pill_lbl: Label = menu_pill.get_child(0) as Label if (menu_pill != null and menu_pill.get_child_count() > 0) else null
	check(menu_cmd_btn != null and menu_cmd_btn.visible and menu_cmd_btn.text == "指挥官养成", "主菜单「基地与养成」已外置独立「指挥官养成」入口")
	check(menu_cmd_icon != null and menu_cmd_icon.texture != null, "主菜单「指挥官养成」入口带有 GDI 徽标图标")
	check(menu_pill_lbl != null and menu_pill_lbl.text.contains("已激活") and not menu_pill_lbl.text.contains("可领"), "主菜单入口胶囊显示已激活数而非可领取: " + (menu_pill_lbl.text if menu_pill_lbl else ""))
	main_menu.queue_free()
	await _settle(2)

	# 3. 遭遇战大厅已移除旧 MenuButton 并替换为带图标的独立养成入口按钮
	var lobby: Control = (load("res://scenes/lobby.tscn") as PackedScene).instantiate()
	add_child(lobby)
	await _settle()
	var lobby_btn: Button = lobby.find_child("Cnc4CommanderLobbyButton", true, false)
	var old_menus := lobby.find_children("*", "MenuButton", true, false)
	check(lobby_btn != null and lobby_btn.icon != null and not lobby_btn.text.contains("可领"), "大厅已接入带图标的「GDI 指挥官养成」跳转按钮: " + (lobby_btn.text if lobby_btn else ""))
	check(old_menus.is_empty(), "大厅已彻底移除旧纯文字 MenuButton 下拉框（残留: %d）" % old_menus.size())
	lobby.queue_free()
	await _settle(2)

	# 4. 实例化独立指挥官养成界面，检查多分辨率排版、图标渲染、无手动领取按钮及自动激活刷新
	var screen: Control = (load("res://scenes/cnc4_commander.tscn") as PackedScene).instantiate()
	add_child(screen)
	for sz in [Vector2i(1280, 720), Vector2i(1600, 900)]:
		get_window().size = sz
		await _settle(4)
		var vp := get_viewport().get_visible_rect()
		var top_bar: Control = screen.find_child("CommanderTopBar", true, false)
		var ribbon: Control = screen.find_child("CommanderLevelRibbon", true, false)
		var filter_bar: Control = screen.find_child("CommanderFilterBar", true, false)
		check(vp.encloses(top_bar.get_global_rect()), "顶栏在 %s 下完整落在视口内" % str(sz))
		check(vp.encloses(ribbon.get_global_rect()), "20 级等级轨道在 %s 下完整落在视口内" % str(sz))
		check(vp.encloses(filter_bar.get_global_rect()), "职业与分类筛选栏在 %s 下完整落在视口内" % str(sz))

	check(screen.find_child("CommanderClaimAllButton", true, false) == null, "顶栏已移除旧手动「一键免费领取」按钮")
	var manual_claim_btns := 0
	for b in screen.find_children("*", "Button", true, false):
		if (b as Button).text.contains("领取"):
			manual_claim_btns += 1
	check(manual_claim_btns == 0, "全界面零「领取」手动按钮（实际: %d）" % manual_claim_btns)

	# 检查所有卡片都渲染了非空图标
	var grid: GridContainer = screen.find_child("CommanderEntitlementGrid", true, false)
	check(grid != null and grid.get_child_count() == 106, "全部职业默认渲染 106 张授权卡片（实际: %d）" % (grid.get_child_count() if grid else 0))
	var icon_missing_cards := 0
	for card in grid.get_children():
		var ic: TextureRect = card.find_child("EntitlementIcon", true, false)
		if ic == null or ic.texture == null:
			icon_missing_cards += 1
	check(icon_missing_cards == 0, "全部 106 张卡片均渲染有效图标（缺失: %d）" % icon_missing_cards)

	# 首张卡片在 Lv.1 已自动激活
	var first_pill: Control = grid.get_child(0).find_child("StatusPill", true, false)
	var first_lbl: Label = first_pill.get_child(0) as Label if (first_pill != null and first_pill.get_child_count() > 0) else null
	check(first_lbl != null and first_lbl.text == "✓ 已自动激活", "Lv.1 卡片直接显示「✓ 已自动激活」: " + (first_lbl.text if first_lbl else ""))

	# 职业筛选页签带图标且筛选正确
	var heavy_tab: Button = screen.find_child("ClassTab_HEAVY", true, false)
	check(heavy_tab != null and heavy_tab.icon != null, "进攻系页签带有进攻爬行者原版图标")
	heavy_tab.pressed.emit()
	await _settle(2)
	var heavy_count := grid.get_child_count()
	check(heavy_count > 15 and heavy_count < 50, "切换进攻系后仅显示进攻系授权卡片（实际: %d）" % heavy_count)

	# 经验达 1000 升级到 Lv.2 后无需点击，Lv.2 授权自动激活并刷新界面
	var active_before := int(Catalog.stats("GDI").active)
	MetaProgress.cnc4_commander.GDI.xp = 1000
	Events.meta_changed.emit()
	await _settle(2)
	var active_after := int(Catalog.stats("GDI").active)
	var lv_lbl: Label = screen.find_child("CommanderLevelLabel", true, false)
	var active_lbl: Label = screen.find_child("CommanderActiveCountLabel", true, false)
	check(lv_lbl != null and lv_lbl.text == "Lv.2", "经验达 1000 后等级标签实时刷新为 Lv.2")
	check(active_after > active_before and active_lbl != null and active_lbl.text == "已激活 %d / 106" % active_after, "升至 Lv.2 后所有二级授权自动激活且顶栏计数同步刷新（%d -> %d）" % [active_before, active_after])

	# 仅看已激活 & 仅看已实装筛选
	var all_tab: Button = screen.find_child("ClassTab_ALL", true, false)
	all_tab.pressed.emit()
	await _settle(2)
	var card_order: Array[String] = []
	for card in grid.get_children():
		card_order.append(card.name.trim_prefix("Card_"))
	var active_chk: CheckBox = screen.find_child("OnlyActiveCheck", true, false)
	active_chk.button_pressed = true
	await _settle(2)
	check(grid.get_child_count() == active_after, "开启「仅看已激活」精确过滤到当前已激活项目 (%d)" % grid.get_child_count())
	active_chk.button_pressed = false
	var playable_chk: CheckBox = screen.find_child("OnlyPlayableCheck", true, false)
	playable_chk.button_pressed = true
	await _settle(2)
	check(grid.get_child_count() == int(Catalog.stats("GDI").playable_total), "开启「仅看已实装」精确过滤到当前已实装项目 (%d)" % grid.get_child_count())

	# 4b. 校验同等级进攻系 T1 单位卡片顺序与 EA 官方槽位 / 战场生产栏一致
	heavy_tab.pressed.emit()
	await _settle(2)
	var unit_cat_btn: Button = screen.find_child("CatTab_unit", true, false)
	if unit_cat_btn != null:
		unit_cat_btn.pressed.emit()
		await _settle(2)
	var heavy_lv1_cards: Array[String] = []
	for card in grid.get_children():
		var eid := card.name.trim_prefix("Card_")
		var row: Dictionary = ents.get(eid, {})
		if int(row.get("level", 0)) == 1:
			heavy_lv1_cards.append(str(row.get("unit", "")))
	check(heavy_lv1_cards == ["C4GDI_ENGINEER", "C4GDI_TALON", "C4GDI_HUNTER", "C4GDI_WOLF", "C4GDI_TITAN"], "进攻系 Lv.1 单位卡片遵循官方槽位顺序: " + str(heavy_lv1_cards))

	screen.queue_free()
	await _settle(2)

	# 5. 局内研发下拉菜单图标化、T1->T2->T3 分组排序与自动激活文案核验
	var cmd_menu := preload("res://scripts/ui/cnc4_commander_menu.gd").new()
	add_child(cmd_menu)
	await _settle(2)
	cmd_menu._populate()
	var pop := cmd_menu.get_popup()
	var menu_order: Array[String] = []
	var levels_sorted := true
	var last_level := 0
	for i in range(1, pop.item_count):
		var menu_id := str(pop.get_item_metadata(i))
		menu_order.append(menu_id)
		var menu_level := int(ents.get(menu_id, {}).get("level", -1))
		if menu_level < last_level:
			levels_sorted = false
		last_level = menu_level
	check(levels_sorted and menu_order.size() == 106 and menu_order == card_order, "授权总览与全部 106 张卡片顺序一致，等级升序")
	check(cmd_menu.icon != null and pop.item_count > 10 and pop.get_item_icon(1) != null, "指挥官菜单项已挂载官方原版图标")
	check(pop.get_item_text(1).contains("已自动激活") and not pop.get_item_text(1).contains("免费领取"), "指挥官菜单项显示自动激活而非手动领取: " + pop.get_item_text(1))

	# 模拟局内进攻/防御/支援三系研发菜单，校验 T1 -> T2 -> T3 严格单调递增且分组标题正确
	BattleRequest.configure_skirmish(MatchRules.EXTENDED, {"map_layout": "coast", "map_size": 3200, "starting_funds": 10000, "country": "GDI (C&C4)", "enemy_country": "苏俄", "opening": "prebuilt", "cnc4_crawler_class": "offense"})
	var bscreen = (load("res://scenes/battle.tscn") as PackedScene).instantiate()
	add_child(bscreen)
	bscreen.process_mode = Node.PROCESS_MODE_DISABLED
	cmd_menu.battle = bscreen.battle
	for cls in ["offense", "defense", "support"]:
		bscreen.battle.cnc4_crawler_class = cls
		cmd_menu._populate()
		var tiers: Array[int] = []
		var seps: Array[String] = []
		var monotonic := true
		var prev_tier := 0
		var prev_lv := 0
		for i in range(1, pop.item_count):
			if pop.is_item_separator(i):
				seps.append(pop.get_item_text(i))
				continue
			var item_eid := str(pop.get_item_metadata(i))
			var row: Dictionary = ents.get(item_eid, {})
			var t := Catalog.upgrade_tier(str(row.get("asset", "")))
			var lv := int(row.get("level", 0))
			tiers.append(t)
			if t < prev_tier or (t == prev_tier and lv < prev_lv):
				monotonic = false
			prev_tier = t
			prev_lv = lv
		check(monotonic and tiers.size() >= 10 and seps == ["T1 基础研发", "T2 科技研发", "T3 终极研发"], "局内 %s 系研发菜单按 T1->T2->T3 分组且同层按等级升序（共 %d 项，分组 %s）" % [cls, tiers.size(), str(seps)])
	bscreen.free()
	cmd_menu.queue_free()

	print("=== C&C4 GDI 指挥官养成回归结束：通过 %d / %d，失败 %d ===" % [checks - failed, checks, failed])
	get_tree().quit(0 if failed == 0 else 1)
