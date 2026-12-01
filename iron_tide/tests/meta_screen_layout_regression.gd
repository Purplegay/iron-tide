extends Node

var checks: Array = []
var failed: int = 0

func check(ok: bool, msg: String, detail = null) -> void:
	checks.append({"passed": ok, "msg": msg, "detail": str(detail) if detail != null else ""})
	if not ok:
		failed += 1
		push_error("FAIL: %s %s" % [msg, str(detail) if detail != null else ""])

func _visible_progress_bars(root: Node) -> Array:
	var out: Array = []
	for bar in root.find_children("*", "ProgressBar", true, false):
		if bar is Control and (bar as Control).is_visible_in_tree():
			out.append(bar)
	return out

func _settle(frames := 3) -> void:
	for _i in frames:
		await get_tree().process_frame

func _ready() -> void:
	if not OS.get_user_data_dir().contains("CodexIronTideValidation"):
		push_error("Must run under isolated CodexIronTideValidation APPDATA")
		get_tree().quit(2)
		return

	MetaProgress.reset_save()
	MetaProgress.currency = {"credits": 151200.0, "cores": 3250.0, "diamonds": 5950.0}
	var rate := MetaProgress.hourly_rate()
	MetaProgress.idle = {
		"last_tick_unix": Time.get_unix_time_from_system() - 3600,
		"pending": {"credits": rate.credits * 3.0, "cores": rate.cores * 3.0}
	}
	MetaProgress.save()

	var screen: MetaScreen = load("res://scenes/meta.tscn").instantiate()
	add_child(screen)
	screen.set_process(false)
	await _settle()

	var top_bar: Control = screen.find_child("TopUnifiedBar", true, false)
	var back_btn: Button = screen.find_child("BackToMainMenu", true, false)
	var nav_tabs: Control = screen.find_child("BaseNavTabs", true, false)
	var wallet: Control = screen.find_child("WalletCapsule", true, false)
	check(top_bar != null and back_btn != null and nav_tabs != null and wallet != null, "unified single-row header nodes exist")

	# 1. 多分辨率单行顶栏检验（1280x720 / 1600x900 / 1920x1080）
	for sz in [Vector2i(1280, 720), Vector2i(1600, 900), Vector2i(1920, 1080)]:
		get_window().size = sz
		await _settle(4)
		var vp := get_viewport().get_visible_rect()
		var bar_rect := top_bar.get_global_rect()
		check(bar_rect.size.y <= 58.0, "unified top bar height <= 58px at %s" % str(sz), bar_rect.size)
		check(vp.encloses(bar_rect), "unified top bar fits viewport at %s" % str(sz), [bar_rect, vp])
		var row_y := back_btn.get_global_rect().position.y
		for btn in nav_tabs.get_children():
			if btn is Button:
				var r := (btn as Control).get_global_rect()
				check(absf(r.position.y - row_y) <= 8.0 and r.end.x <= vp.end.x + 1.0,
					"tab %s stays on single row inside viewport at %s" % [btn.text, str(sz)], [r, row_y, vp.end.x])
		var w_rect := wallet.get_global_rect()
		check(absf(w_rect.position.y - row_y) <= 10.0 and w_rect.end.x <= vp.end.x + 1.0,
			"wallet capsule stays on same single row inside viewport at %s" % str(sz), [w_rect, vp.end.x])

	# 2. 钱包三货币图标与数字检验
	for pair in [["credits", 151200, screen.credits_label], ["cores", 3250, screen.cores_label], ["diamonds", 5950, screen.diamonds_label]]:
		var lbl: Label = pair[2]
		var icon: TextureRect = lbl.get_parent().get_node("ResourceIcon")
		check(icon != null and icon.texture == screen.CostIcon.texture(pair[0]) and lbl.text.ends_with(screen._fmt(pair[1])),
			"wallet icon & amount ok for " + pair[0], lbl.text)

	# 3. 后勤页：零可见 ProgressBar + 弧形蓄能表盘 + 一键免费领取 + 3列网格升级
	get_window().size = Vector2i(1600, 900)
	await _settle(4)
	var logi_bars := _visible_progress_bars(screen.logistics_body)
	check(logi_bars.is_empty(), "logistics page has zero visible ProgressBar controls", logi_bars.size())
	check(screen.cap_bar != null and not screen.cap_bar.visible and screen.cap_bar.value > 0.0, "hidden cap_bar mirrors idle ratio for compatibility", screen.cap_bar.value)
	check(screen.idle_gauge != null and screen.idle_gauge.is_visible_in_tree() and screen.idle_gauge.ratio > 0.0, "IdleRingGauge is visible with positive ratio", screen.idle_gauge.ratio)

	var claim_btn: Button = screen.find_child("ClaimIdleButton", true, false)
	check(claim_btn != null and claim_btn.text.contains("免费"), "claim idle button explicitly marks free", claim_btn.text if claim_btn else "")
	var credits_before := MetaProgress.balance("credits")
	claim_btn.pressed.emit()
	await _settle(2)
	check(MetaProgress.balance("credits") > credits_before and is_equal_approx(screen.idle_gauge.ratio, 0.0),
		"claiming idle credits wallet and resets ring gauge", [credits_before, MetaProgress.balance("credits"), screen.idle_gauge.ratio])

	check(screen.upgrade_list is GridContainer and screen.upgrade_list.columns == 3, "logistics upgrades render in 3-column grid at 1600x900", screen.upgrade_list.columns)
	check(screen.upgrade_list.get_child_count() == MetaProgress.upgrades().size(), "all 9 logistics upgrades rendered in grid", screen.upgrade_list.get_child_count())

	# 验证 6 枚全局加成徽章严格单行横向排布（不竖向折成 6 行）
	var badge_row: Control = screen.find_child("GlobalBonusBadges", true, false)
	check(badge_row is HBoxContainer and badge_row.get_child_count() == 6, "GlobalBonusBadges is single-row HBox with 6 pills")
	if badge_row != null and badge_row.get_child_count() == 6:
		var b0_y := (badge_row.get_child(0) as Control).get_global_rect().position.y
		var all_same_row := true
		for c in badge_row.get_children():
			if absf((c as Control).get_global_rect().position.y - b0_y) > 2.0:
				all_same_row = false
		check(all_same_row, "all 6 global bonus pills stay on one horizontal row", badge_row.get_global_rect())

	# 验证满级后勤卡内分段细刻度随卡片全宽铺展，不缩在左侧一小块
	MetaProgress.upgrade_levels["atk"] = 20
	screen._refresh()
	await _settle(3)
	var first_card: Control = screen.upgrade_list.get_child(0)
	var dots_node: Control = null
	for child in first_card.find_children("*", "Control", true, false):
		if child is MetaScreen.LevelStepDots:
			dots_node = child
			break
	check(dots_node != null and dots_node.size.x >= first_card.size.x * 0.75,
		"maxed upgrade step dots span full card width instead of shrinking left", [dots_node.size.x if dots_node else 0.0, first_card.size.x])
	MetaProgress.upgrade_levels["atk"] = 0
	screen._refresh()
	await _settle(2)

	# 升级一项后勤并确认余额扣除与徽章同步
	first_card = screen.upgrade_list.get_child(0)
	var first_btn: Button = first_card.find_children("*", "Button", true, false)[0]
	check(first_btn.icon == screen.CostIcon.texture("credits") and first_btn.text.contains("军需券"), "upgrade button shows resource icon and currency name", first_btn.text)
	var atk_before := MetaProgress.upgrade_level("atk")
	first_btn.pressed.emit()
	await _settle(2)
	check(MetaProgress.upgrade_level("atk") == atk_before + 1, "upgrade click levels atk", MetaProgress.upgrade_level("atk"))
	check(screen.bonus_badges.has("attack_bonus") and (screen.bonus_badges["attack_bonus"] as Label).text.contains("攻"), "global bonus badge updates", (screen.bonus_badges["attack_bonus"] as Label).text)

	# 4. 单位养成页：顶部零横栏挤压，右侧详情紧贴顶栏下方，零可见 ProgressBar
	screen.tab_units_btn.pressed.emit()
	await _settle(3)
	check(screen.units_body.visible and screen.tab_units_btn.disabled, "units tab activates cleanly")
	var detail_scroll: Control = screen.unit_detail.get_parent()
	var top_end_y := top_bar.get_global_rect().end.y
	check(detail_scroll.get_global_rect().position.y <= top_end_y + 24.0,
		"unit detail starts right under single top bar with no stacked header bars", [detail_scroll.get_global_rect().position.y, top_end_y])
	screen._unit_sel = "MTNK"
	screen._rebuild_unit_detail()
	await _settle(2)
	var unit_bars := _visible_progress_bars(screen.units_body)
	check(unit_bars.is_empty(), "units page has zero visible ProgressBar controls", unit_bars.size())

	# 5. 全页签切换稳定性检验
	for pair in [
		[screen.hero_tab, screen.heroes],
		[screen.expedition_tab, screen.expedition_scroll],
		[screen.pool_tab, screen.pool_view],
		[screen.tab_technology_btn, screen.technology_body],
		[screen.tasks_tab, screen.tasks],
		[screen.shop_tab, screen.shop_body],
		[screen.tab_logi_btn, screen.logistics_body],
	]:
		(pair[0] as Button).pressed.emit()
		await _settle(2)
		check((pair[1] as Control).visible and (pair[0] as Button).disabled, "tab switch works for " + (pair[0] as Button).text)

	screen.free()
	print("META_SCREEN_LAYOUT_B checks=%d failed=%d" % [checks.size(), failed])
	get_tree().quit(0 if failed == 0 else 1)
