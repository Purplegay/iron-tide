extends Node

var checks: Array = []
var failed: int = 0

func check(ok: bool, msg: String, detail = null) -> void:
	checks.append({"passed": ok, "msg": msg, "detail": str(detail) if detail != null else ""})
	if not ok:
		failed += 1
		push_error("FAIL: %s %s" % [msg, str(detail) if detail != null else ""])

func _settle(frames := 3) -> void:
	for _i in frames:
		await get_tree().process_frame

func _visible_progress_bars(root: Node) -> int:
	var n := 0
	for bar in root.find_children("*", "ProgressBar", true, false):
		if bar is Control and (bar as Control).is_visible_in_tree():
			n += 1
	return n

func _ready() -> void:
	if not OS.get_user_data_dir().contains("CodexIronTideValidation"):
		push_error("Must run under isolated CodexIronTideValidation APPDATA")
		get_tree().quit(2)
		return

	MetaProgress.reset_save()
	MetaProgress.currency = {"credits": 88000.0, "cores": 2600.0, "diamonds": 1200.0}
	MetaProgress.academy.hero_builds = {"E1": 60, "E2": 80, "MTNK": 25, "ORCA": 10, "TANY": 6, "BORIS": 0}
	MetaProgress.academy.hero_escort_ranks = {"E2": 3, "ORCA": 3}
	MetaProgress.academy.hero_survival_ranks = {"E2": 5, "ORCA": 2}
	MetaProgress.academy.affinity = {"E2": 4268, "ORCA": 1545}
	MetaProgress.academy.furnace_contract = true
	MetaProgress.academy.furnace_complete = true
	MetaProgress.save()

	# 1. 全局极细军工 ScrollBar 主题校验
	var root_theme: Theme = get_tree().root.theme
	check(root_theme != null, "root theme initialized")
	if root_theme != null:
		var v_grab := root_theme.get_stylebox("grabber", "VScrollBar") as StyleBoxFlat
		var h_grab := root_theme.get_stylebox("grabber", "HScrollBar") as StyleBoxFlat
		check(v_grab != null and v_grab.content_margin_left == 3 and v_grab.content_margin_right == 3, "VScrollBar grabber uses slim 6px style")
		check(h_grab != null and h_grab.content_margin_top == 3 and h_grab.content_margin_bottom == 3, "HScrollBar grabber uses slim 6px style")
		var inc_icon := root_theme.get_icon("increment", "VScrollBar")
		check(inc_icon != null and inc_icon.get_width() <= 1, "VScrollBar arrows are hidden")
	var sample_scroll := UiKit.make_scroll()
	check(sample_scroll.horizontal_scroll_mode == ScrollContainer.SCROLL_MODE_DISABLED, "UiKit.make_scroll disables horizontal scroll by default")
	sample_scroll.free()

	# 2. 英雄养成：固定侧栏 + 右侧全高 4 子界面切换（0 内嵌 ScrollContainer，彻底杜绝滚中滚）
	var screen: MetaScreen = load("res://scenes/heroes.tscn").instantiate()
	add_child(screen)
	screen.set_process(false)
	await _settle(4)

	var heroes = screen.heroes
	check(heroes.visible and screen.hero_tab.disabled, "heroes scene opens directly on heroes page")

	var sidebar: Control = heroes.find_child("HeroSidebar", true, false)
	var main_ws: Control = heroes.find_child("HeroMainWorkspace", true, false)
	var subtab_bar: Control = heroes.find_child("HeroSubtabBar", true, false)
	var subpage_host: Control = heroes.find_child("HeroSubpageHost", true, false)
	check(sidebar != null and main_ws != null and subtab_bar != null and subpage_host != null,
		"sidebar and 4-subpage workspace nodes exist")

	var nested_scrolls := []
	for sc in subpage_host.find_children("*", "ScrollContainer", true, false):
		var cur: Node = sc.get_parent()
		var in_popup := false
		while cur != null and cur != subpage_host:
			if cur is PopupMenu or cur is OptionButton:
				in_popup = true
				break
			cur = cur.get_parent()
		if not in_popup:
			nested_scrolls.append(sc)
	check(nested_scrolls.is_empty(), "hero right workspace contains ZERO nested ScrollContainers", nested_scrolls.size())

	# 选中炉火（信息最满的英雄：5级生存+3级护卫+究极传说炉火契约双卡），验收 1600x900 与 1920x1080 四个子界面全部完整无截断
	heroes.hero_buttons["E2"].pressed.emit()
	await _settle(3)
	for sz in [Vector2i(1600, 900), Vector2i(1920, 1080)]:
		get_window().size = sz
		await _settle(4)
		var vp := get_viewport().get_visible_rect()
		check(sidebar.get_global_rect().end.x <= main_ws.get_global_rect().position.x + 2.0,
			"sidebar stays left of main workspace at %s" % str(sz))
		for key in ["overview", "talents", "loadout", "contract"]:
			var tab_btn: Button = heroes.find_child("HeroSubtab_" + key, true, false)
			tab_btn.pressed.emit()
			await _settle(3)
			check(heroes.active_subpage == key, "switched to hero subpage %s at %s" % [key, str(sz)])
			var outer_vbar: VScrollBar = heroes.get_v_scroll_bar()
			check(not outer_vbar.visible or outer_vbar.max_value <= outer_vbar.page + 4.0,
				"subpage %s needs no main vertical scrollbar at %s" % [key, str(sz)],
				[outer_vbar.visible, outer_vbar.max_value, outer_vbar.page])
			if key == "talents":
				check(heroes.talent_demo.get_global_rect().end.y <= vp.end.y + 4.0,
					"talent demo fits completely without half-crop at %s" % str(sz),
					[heroes.talent_demo.get_global_rect(), vp])
			elif key == "contract":
				check(heroes.contract_panel.get_global_rect().end.y <= vp.end.y + 4.0,
					"furnace contract and both reward cards fit completely at %s" % str(sz),
					[heroes.contract_panel.get_global_rect(), vp])

	# 3. 载具英雄（北辰/引片等 DRIVER_IDS）防抬头竖折偏移回归 + 侧边栏切人/筛选
	get_window().size = Vector2i(1600, 900)
	await _settle(2)
	var header_bar: Control = heroes.find_child("HeroHeaderSubtabBar", true, false)
	for drv_id in ["MTNK", "FV", "ORCA", "TTNK"]:
		heroes.hero_buttons[drv_id].pressed.emit()
		heroes.set_subpage("overview")
		await _settle(2)
		var hr := header_bar.get_global_rect()
		var pr: Rect2 = (heroes.portrait_switch as Control).get_global_rect()
		check(hr.size.y <= 42.0, "header stays compact single-row for driver hero %s" % drv_id, hr.size)
		check(heroes.portrait_switch.visible and pr.size.x >= 220.0 and pr.size.y <= 72.0,
			"portrait_switch does not collapse vertically for %s" % drv_id, pr.size)
	check(heroes.selected == "TTNK", "driver hero selection synced")

	heroes.hero_buttons["ORCA"].pressed.emit()
	await _settle(2)
	check(heroes.selected == "ORCA" and heroes.escort_title.text.contains("王牌航线"), "sidebar switches to ORCA")
	var search: LineEdit = heroes.find_child("HeroSearchInput", true, false)
	search.text = "炉火"
	search.text_changed.emit("炉火")
	await _settle(2)
	check(heroes.hero_buttons["E2"].visible and not heroes.hero_buttons["ORCA"].visible, "sidebar search filters hero list")
	search.text = ""
	search.text_changed.emit("")
	await _settle(2)
	heroes.find_child("HeroFilter_locked", true, false).pressed.emit()
	await _settle(2)
	check(heroes.hero_buttons["BORIS"].visible and not heroes.hero_buttons["E2"].visible, "locked filter shows locked heroes only")
	heroes.find_child("HeroFilter_all", true, false).pressed.emit()
	await _settle(2)

	heroes.hero_buttons["E2"].pressed.emit()
	heroes.set_subpage("talents")
	await _settle(2)
	check(heroes._survival_pills.get_child_count() == 6, "E2 survival renders 6 level pills")
	heroes._survival_pills.get_child(4).pressed.emit()
	await _settle(2)
	check(heroes.talent_demo.talent.selected == 1 and heroes.talent_demo.levels.selected == 4, "Lv.4 pill drives talent demo")
	check(_visible_progress_bars(heroes) == 0, "hero progression has zero visible ProgressBars")

	# 4. 远征养成页：无可见 ProgressBar 且 5 栏紧凑呈现
	screen.expedition_tab.pressed.emit()
	await _settle(3)
	check(screen.expedition_scroll.visible, "expedition research tab visible")
	check(_visible_progress_bars(screen.expedition_tree) == 0, "expedition research has zero visible ProgressBars")
	var exp_btns := screen.expedition_tree.find_children("*", "Button", true, false)
	check(exp_btns.size() == 42, "all 42 expedition research buttons intact", exp_btns.size())

	# 5. 极窄独立视口 (540x900) 自动回退单列不溢出
	var narrow_vp := SubViewport.new()
	narrow_vp.size = Vector2i(540, 900)
	add_child(narrow_vp)
	var narrow_page = load("res://scripts/ui/hero_progression.gd").new()
	narrow_page.size = Vector2(540, 900)
	narrow_vp.add_child(narrow_page)
	narrow_page.open_page()
	await _settle(3)
	check(narrow_page._is_narrow_layout and narrow_page.hero_grid.columns == 2, "narrow viewport switches to single-column fallback")
	check(narrow_page.progress_label.get_global_rect().end.x <= 542.0, "narrow progress label fits inside 540px", narrow_page.progress_label.get_global_rect())
	narrow_vp.free()

	screen.free()

	# 6. 涂装工房：1600x900 三栏宽屏布局（左兵种侧栏 + 中大舞台 + 右槽位卡）
	get_window().size = Vector2i(1600, 900)
	await _settle(2)
	var paint = load("res://scenes/paint.tscn").instantiate()
	add_child(paint)
	await _settle(4)
	var p_sb: Control = paint.find_child("PaintSidebar", true, false)
	var p_st: Control = paint.find_child("PaintStageCard", true, false)
	var p_sl: Control = paint.find_child("PaintSlotsCard", true, false)
	check(p_sb != null and p_st != null and p_sl != null, "paint 3-column cards exist")
	check(p_sb.get_global_rect().end.x <= p_st.get_global_rect().position.x + 2.0 and p_st.get_global_rect().end.x <= p_sl.get_global_rect().position.x + 2.0,
		"paint workshop renders 3 columns side by side at 1600x900",
		[p_sb.get_global_rect(), p_st.get_global_rect(), p_sl.get_global_rect()])
	paint.free()

	# 7. 设置页：1280x720 双列零滚屏，返回按钮直接在首屏内
	get_window().size = Vector2i(1280, 720)
	await _settle(2)
	var settings = load("res://scenes/settings.tscn").instantiate()
	add_child(settings)
	await _settle(4)
	var s_cols: BoxContainer = settings.find_child("SettingsColumns", true, false)
	var s_back: Control = settings.find_child("SettingsBack", true, false)
	var s_scroll: ScrollContainer = settings.find_child("SettingsScroll", true, false)
	check(s_cols != null and not s_cols.vertical, "settings renders 2 columns side by side at 1280x720")
	check(get_viewport().get_visible_rect().encloses(s_back.get_global_rect()), "settings back button visible without scrolling at 1280x720")
	var s_vbar: VScrollBar = s_scroll.get_v_scroll_bar()
	check(not s_vbar.visible or s_vbar.max_value <= s_vbar.page + 4.0, "settings needs no vertical scroll at 1280x720", [s_vbar.visible, s_vbar.max_value, s_vbar.page])
	settings.free()

	print("HERO_PROGRESSION_LAYOUT_B checks=%d failed=%d" % [checks.size(), failed])
	get_tree().quit(0 if failed == 0 else 1)
