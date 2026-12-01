extends Node
## 无头回归测试：战区战略科技树 / 军工改造局等面板滚动条（bar）与分页记忆
## 覆盖：
## 1) 科技树向下滚动后点击研究（触发 Events.meta_changed -> _rebuild），滚动条保持原位不弹回顶部
## 2) 科技树 4 个分支各自独立记忆滚动偏移，切换分支再切回准确恢复
## 3) 关闭并重新打开科技树弹窗、以及重建整个战区界面（磁盘持久化），保持上次分支与各分支滚动位置
## 4) 军工改造局在单位/建筑页向下滚动后解锁/启停改造刷新不回顶，切换分页独立记忆并持久化
## 5) 非法持久化分支名安全回退，且 UI 书签不改动玩家局外货币与科技进度

const Bookmarks = preload("res://scripts/ui/progression_bookmarks.gd")
const WarzoneScreenScript = preload("res://scripts/warzone/screen.gd")

var failed := 0
var checks := 0
var surface: SubViewport

func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failed += 1
		push_error("[FAIL] " + label)
		print("[FAIL] " + label)
	else:
		print("[PASS] " + label)

func settle(frames: int = 5) -> void:
	for _i in frames:
		await get_tree().process_frame

func _find_by_name(root: Node, target: String) -> Node:
	if root == null:
		return null
	if root.name == target:
		return root
	for c in root.get_children():
		var hit := _find_by_name(c, target)
		if hit != null:
			return hit
	return null

func _make_screen():
	var ui = WarzoneScreenScript.new()
	surface.add_child(ui)
	return ui

func _ready() -> void:
	if not OS.get_user_data_dir().contains("CodexIronTideValidation"):
		push_error("必须使用隔离存档目录运行测试")
		get_tree().quit(2)
		return
	run.call_deferred()

func run() -> void:
	print("=== 开始验证战区科技树 / 军工改造局滚动条位置记忆 ===")
	surface = SubViewport.new()
	surface.size = Vector2i(1280, 720)
	add_child(surface)

	# 清理隔离环境旧书签和存档
	if FileAccess.file_exists(Bookmarks.PATH):
		DirAccess.remove_absolute(Bookmarks.PATH)
	MetaProgress.reset_save()
	Warzone.reset_campaign()
	GM.cmd_set_warzone_slg_unlocked(true)
	MetaProgress.currency["credits"] = 50000.0
	MetaProgress.currency["cores"] = 500.0

	var ui = _make_screen()
	await settle()

	# 1. 打开战区战略科技树，切到「实战与情报」分支并向下滚动
	var tech_btn := _find_by_name(ui, "WarzoneTechTreeBtn") as Button
	check(tech_btn != null, "顶栏存在战略科技树按钮")
	tech_btn.pressed.emit()
	await settle()

	var combat_tab := _find_by_name(ui, "TechBranchTab_combat") as Button
	check(combat_tab != null, "科技树包含实战与情报分页按钮")
	combat_tab.pressed.emit()
	await settle()

	var sc := _find_by_name(ui, "WarzoneTechTreeScroll") as ScrollContainer
	check(sc != null, "科技树存在 WarzoneTechTreeScroll 滚动容器")
	sc.scroll_vertical = 240
	await settle()
	var combat_y := sc.scroll_vertical
	check(combat_y > 0, "科技树实战与情报分页可向下滚动（实际偏移 %d）" % combat_y)

	# 2. 在已滚动状态下点击研究一个科技（触发 Events.meta_changed -> _rebuild），验证滚动条不弹回顶部
	var buy_btn := _find_by_name(ui, "TechBuyBtn_cmb_atk_1") as Button
	check(buy_btn != null and not buy_btn.disabled, "找到可研究的实战分支科技按钮 TechBuyBtn_cmb_atk_1")
	buy_btn.pressed.emit()
	await settle()
	sc = _find_by_name(ui, "WarzoneTechTreeScroll") as ScrollContainer
	check(sc != null and sc.scroll_vertical == combat_y, "研究科技刷新界面后，滚动条保持原位（期望 %d，实际 %d）" % [combat_y, sc.scroll_vertical if sc != null else -1])

	# 3. 切到「行军与机动」分支，验证各自独立滚动偏移
	var mob_tab := _find_by_name(ui, "TechBranchTab_mobility") as Button
	mob_tab.pressed.emit()
	await settle()
	sc = _find_by_name(ui, "WarzoneTechTreeScroll") as ScrollContainer
	check(sc != null and sc.scroll_vertical == 0, "首次切换至行军与机动分支时从顶部开始（实际 %d）" % (sc.scroll_vertical if sc != null else -1))
	sc.scroll_vertical = 150
	await settle()
	var mob_y := sc.scroll_vertical
	check(mob_y > 0 and mob_y != combat_y, "行军与机动分支滚动至独立位置（实际 %d）" % mob_y)

	# 切回实战与情报，再切回行军与机动
	combat_tab = _find_by_name(ui, "TechBranchTab_combat") as Button
	combat_tab.pressed.emit()
	await settle()
	sc = _find_by_name(ui, "WarzoneTechTreeScroll") as ScrollContainer
	check(sc != null and sc.scroll_vertical == combat_y, "切回实战与情报分支恢复原偏移（期望 %d，实际 %d）" % [combat_y, sc.scroll_vertical if sc != null else -1])

	mob_tab = _find_by_name(ui, "TechBranchTab_mobility") as Button
	mob_tab.pressed.emit()
	await settle()
	sc = _find_by_name(ui, "WarzoneTechTreeScroll") as ScrollContainer
	check(sc != null and sc.scroll_vertical == mob_y, "切回行军与机动分支恢复各自偏移（期望 %d，实际 %d）" % [mob_y, sc.scroll_vertical if sc != null else -1])

	# 4. 关闭再重新打开科技树弹窗，验证仍记忆分支与位置
	ui._handle_escape_action()
	await settle()
	check(_find_by_name(ui, "WarzoneTechTreeScroll") == null, "按 Esc 正常关闭科技树弹窗")
	tech_btn = _find_by_name(ui, "WarzoneTechTreeBtn") as Button
	tech_btn.pressed.emit()
	await settle()
	sc = _find_by_name(ui, "WarzoneTechTreeScroll") as ScrollContainer
	check(ui.tech_tree_branch == "mobility" and sc != null and sc.scroll_vertical == mob_y, "重新打开科技树保持上次分支与滚动位置（分支 %s，偏移 %d）" % [ui.tech_tree_branch, sc.scroll_vertical if sc != null else -1])

	# 5. 验证军工改造局（28 种单位改造 + 12 类建筑改装）滚动记忆与解锁刷新不回顶
	var armory_btn := _find_by_name(ui, "WarzoneArmoryBtn") as Button
	armory_btn.pressed.emit()
	await settle()
	var units_tab := _find_by_name(ui, "ArmoryTab_units") as Button
	units_tab.pressed.emit()
	await settle()
	var asc := _find_by_name(ui, "WarzoneArmoryScroll") as ScrollContainer
	check(asc != null, "军工改造局存在 WarzoneArmoryScroll 滚动容器")
	asc.scroll_vertical = 360
	await settle()
	var armory_units_y := asc.scroll_vertical
	check(armory_units_y > 0, "军工改造局单位改造页可向下滚动（实际 %d）" % armory_units_y)

	var umod_btn := _find_by_name(ui, "UnitModBtn_V3") as Button
	check(umod_btn != null and not umod_btn.disabled, "找到可解锁的单位改造按钮 UnitModBtn_V3")
	umod_btn.pressed.emit()
	await settle()
	asc = _find_by_name(ui, "WarzoneArmoryScroll") as ScrollContainer
	check(asc != null and asc.scroll_vertical == armory_units_y, "解锁单位改造刷新后滚动条不弹回顶部（期望 %d，实际 %d）" % [armory_units_y, asc.scroll_vertical if asc != null else -1])

	var bld_tab := _find_by_name(ui, "ArmoryTab_buildings") as Button
	bld_tab.pressed.emit()
	await settle()
	asc = _find_by_name(ui, "WarzoneArmoryScroll") as ScrollContainer
	asc.scroll_vertical = 220
	await settle()
	var armory_bld_y := asc.scroll_vertical
	check(armory_bld_y > 0, "军工改造局建筑改装页可滚动至独立位置（实际 %d）" % armory_bld_y)

	# 6. 销毁并重建战区界面，验证磁盘持久化跨会话恢复
	var wallet_before: Dictionary = MetaProgress.currency.duplicate()
	var techs_before: Array = MetaProgress.warzone_techs.duplicate()
	ui.free()
	await settle()

	ui = _make_screen()
	await settle()
	tech_btn = _find_by_name(ui, "WarzoneTechTreeBtn") as Button
	tech_btn.pressed.emit()
	await settle()
	sc = _find_by_name(ui, "WarzoneTechTreeScroll") as ScrollContainer
	check(ui.tech_tree_branch == "mobility" and sc != null and sc.scroll_vertical == mob_y, "重建界面后科技树恢复持久化分支与偏移（期望 %d，实际 %d）" % [mob_y, sc.scroll_vertical if sc != null else -1])

	combat_tab = _find_by_name(ui, "TechBranchTab_combat") as Button
	combat_tab.pressed.emit()
	await settle()
	sc = _find_by_name(ui, "WarzoneTechTreeScroll") as ScrollContainer
	check(sc != null and sc.scroll_vertical == combat_y, "重建界面后其他科技分支偏移同样持久化保留（期望 %d，实际 %d）" % [combat_y, sc.scroll_vertical if sc != null else -1])

	armory_btn = _find_by_name(ui, "WarzoneArmoryBtn") as Button
	armory_btn.pressed.emit()
	await settle()
	asc = _find_by_name(ui, "WarzoneArmoryScroll") as ScrollContainer
	check(ui.armory_tab == "buildings" and asc != null and asc.scroll_vertical == armory_bld_y, "重建界面后军工改造局恢复上次分页与滚动位置（分页 %s，期望 %d，实际 %d）" % [ui.armory_tab, armory_bld_y, asc.scroll_vertical if asc != null else -1])

	units_tab = _find_by_name(ui, "ArmoryTab_units") as Button
	units_tab.pressed.emit()
	await settle()
	asc = _find_by_name(ui, "WarzoneArmoryScroll") as ScrollContainer
	check(asc != null and asc.scroll_vertical == armory_units_y, "重建界面后军工改造局单位页偏移同样保留（期望 %d，实际 %d）" % [armory_units_y, asc.scroll_vertical if asc != null else -1])

	# 7. 非法持久化值安全回退 & 不污染存档进度
	ui.free()
	await settle()
	var bad_mem := Bookmarks.new()
	bad_mem.set_value("warzone_tech_branch", "nonexistent_branch")
	bad_mem.set_value("warzone_armory_tab", "nonexistent_tab")
	bad_mem.save()

	ui = _make_screen()
	await settle()
	check(ui.tech_tree_branch == "mobility" and ui.armory_tab == "doctrine", "非法持久化分页值安全回退到默认分页")
	check(MetaProgress.currency == wallet_before and MetaProgress.warzone_techs == techs_before, "滚动书签纯 UI 偏好不改动玩家货币与科技进度")

	ui.free()
	await settle()
	print("=== 战区滚动条记忆回归测试完成：checks=%d failed=%d ===" % [checks, failed])
	get_tree().quit(failed)
