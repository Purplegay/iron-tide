extends Node

const Academy = preload("res://scripts/rules/academy.gd")
const Upgrade = preload("res://scripts/ui/progression_upgrade.gd")

var checks: int = 0
var failed: int = 0

func check(ok: bool, msg: String) -> void:
	checks += 1
	if not ok:
		failed += 1
		push_error("FAIL: " + msg)

func marked(control: Node) -> bool:
	if control == null:
		return false
	var dot := control.get_node_or_null("UpgradeDot") as Control
	return dot != null and dot.visible and dot.mouse_filter == Control.MOUSE_FILTER_IGNORE

func _ready() -> void:
	if not OS.get_user_data_dir().contains("DailyFreeDrawDotValidation"):
		push_error("refusing to run outside isolated user data dir: " + OS.get_user_data_dir())
		get_tree().quit(2)
		return
	MetaProgress.reset_save()
	MetaProgress.unlocked_skills.clear()
	MetaProgress.currency.cores = 0
	MetaProgress.currency.diamonds = 500
	MetaProgress.academy.tickets = 2

	# 1. 新档有每日免费单抽：规则判定与三层 UI（主菜单入口、驻防基地页签、免费单抽按钮）全部亮红点
	check(Upgrade.daily_free_draw(), "fresh profile has daily free draw available")
	var menu = load("res://scenes/main.tscn").instantiate()
	var ui = load("res://scenes/meta.tscn").instantiate()
	ui.initial_page = "logistics"
	add_child(menu)
	add_child(ui)

	var menu_btn: Button = menu.find_child("SkillDrawMenuButton", true, false)
	check(menu_btn != null and marked(menu_btn), "main menu skill draw button shows red dot when daily free draw is available")
	check(menu_btn != null and menu_btn.tooltip_text.contains("每日免费单抽"), "main menu tooltip explains daily free draw")
	check(marked(ui.pool_tab), "meta screen pool tab shows red dot when on logistics page")
	check(ui.pool_tab.tooltip_text.contains("每日免费单抽"), "pool tab tooltip explains daily free draw")

	# 切到技能抽卡页，核验免费单抽按钮红点与幂等刷新
	ui._set_page("pool")
	var free_btn: Button = ui.pool_body.find_child("FreeDailySkill", true, false)
	check(free_btn != null and not free_btn.disabled and marked(free_btn), "daily free draw button is enabled and marked with red dot")
	check(free_btn != null and free_btn.tooltip_text.contains("免费"), "daily free draw button tooltip describes free draw")

	var dot_before = ui.pool_tab.get_node("UpgradeDot")
	var menu_dot_before = menu_btn.get_node("UpgradeDot")
	var saved_snapshot: Dictionary = MetaProgress.to_dict().duplicate(true)
	for i in 3:
		ui._refresh()
		menu._refresh_daily_draw_dot()
	check(ui.pool_tab.get_node("UpgradeDot") == dot_before and menu_btn.get_node("UpgradeDot") == menu_dot_before, "repeated refresh reuses red dot nodes without duplication")
	check(MetaProgress.to_dict() == saved_snapshot, "red dot queries and refresh never mutate save data")

	# 2. 真实点击每日免费单抽：消耗当日额度，三层红点同步熄灭，钻石与技能券无扣除
	free_btn = ui.pool_body.find_child("FreeDailySkill", true, false)
	free_btn.pressed.emit()
	var free_btn_after: Button = ui.pool_body.find_child("FreeDailySkill", true, false)
	check(not Upgrade.daily_free_draw(), "daily free draw becomes unavailable immediately after draw")
	check(MetaProgress.balance("diamonds") == 500 and int(MetaProgress.academy.get("tickets", 0)) == 2, "daily free draw spends neither diamonds nor tickets")
	check(int(MetaProgress.academy.get("card_shards", 0)) == 1, "daily free draw awards normal draw reward")
	check(free_btn_after != null and free_btn_after.disabled and not marked(free_btn_after), "daily free draw button disables and clears red dot")
	check(not marked(ui.pool_tab) and ui.pool_tab.tooltip_text.contains("当前没有"), "pool tab clears red dot and restores idle tooltip when no other alerts exist")
	check(not marked(menu_btn) and menu_btn.tooltip_text.is_empty(), "main menu skill draw button clears red dot and tooltip via meta_changed")

	# 3. 存档重载后仍保持熄灭
	MetaProgress.load_save()
	Events.meta_changed.emit()
	check(not Upgrade.daily_free_draw() and not marked(menu_btn) and not marked(ui.pool_tab), "cleared red dots survive save reload")

	# 4. 跨日刷新：无论停在主菜单、驻防基地后勤页还是技能抽卡页，都能自动重新点亮红点
	MetaProgress.academy.last_free_draw_date = "2000-01-01"
	ui._set_page("logistics")
	ui.pool_date = "2000-01-01"
	ui._process(2.0)
	check(marked(ui.pool_tab) and ui.pool_tab.tooltip_text.contains("每日免费单抽"), "cross-day tick relights pool tab red dot even when viewing logistics page")

	menu._daily_draw_date = "2000-01-01"
	menu._daily_draw_tick = 0.0
	menu._process(1.0)
	check(marked(menu_btn) and menu_btn.tooltip_text.contains("每日免费单抽"), "cross-day tick relights main menu skill draw red dot")

	ui._set_page("pool")
	var relit_btn: Button = ui.pool_body.find_child("FreeDailySkill", true, false)
	check(relit_btn != null and not relit_btn.disabled and marked(relit_btn), "opening pool page after cross-day shows enabled marked free draw button")

	# 5. 与技能升级红点叠加共存：抽完每日单抽后，主菜单与免费按钮熄灭，但 pool_tab 保留升级红点且更新提示
	const CARD := "ap_smoke"
	if not MetaProgress.skill_unlocked(CARD):
		MetaProgress.unlocked_skills.append(CARD)
	MetaProgress.academy.get_or_add("levels", {})[CARD] = 0
	var upgrade_cost: int = Academy.card_upgrade_cost(CARD, 0)
	MetaProgress.currency.cores = upgrade_cost
	Events.meta_changed.emit()
	check(marked(ui.pool_tab) and ui.pool_tab.tooltip_text.contains("每日免费单抽") and ui.pool_tab.tooltip_text.contains("战略核心足够升级"), "pool tab tooltip combines daily free draw and upgrade alerts")

	ui.pool_body.find_child("FreeDailySkill", true, false).pressed.emit()
	check(not marked(menu_btn) and not marked(ui.pool_body.find_child("FreeDailySkill", true, false)), "consuming free draw clears menu and free button dots even when upgrades remain")
	check(marked(ui.pool_tab) and not ui.pool_tab.tooltip_text.contains("每日免费单抽") and ui.pool_tab.tooltip_text.contains("战略核心足够升级"), "pool tab stays lit for remaining affordable upgrade without stale free draw text")

	MetaProgress.currency.cores = 0
	Events.meta_changed.emit()
	check(not marked(ui.pool_tab), "clearing upgrade affordability extinguishes pool tab red dot")

	menu.free()
	ui.free()
	print("DAILY_FREE_DRAW_DOT_RESULT checks=%d failed=%d" % [checks, failed])
	get_tree().quit(0 if failed == 0 else 1)
