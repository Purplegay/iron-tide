extends Node
## 新版技能抽卡 UI 专项回归测试（无头隔离存档运行）。

const Academy = preload("res://scripts/rules/academy.gd")
const CardScope = preload("res://scripts/rules/skill_scope.gd")
const ContractPool = preload("res://scripts/rules/hero_contract_pool.gd")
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
	return dot != null and dot.visible

func _ready() -> void:
	if not OS.get_user_data_dir().contains("SkillPoolUiValidation"):
		push_error("refusing to run outside isolated user data dir: " + OS.get_user_data_dir())
		get_tree().quit(2)
		return

	MetaProgress.reset_save()
	MetaProgress.unlocked_skills.clear()
	MetaProgress.currency.cores = 500
	MetaProgress.currency.diamonds = 10000
	MetaProgress.academy.tickets = 3
	MetaProgress.academy.card_shards = 250
	MetaProgress.academy.erase("last_free_draw_date")

	var ui = load("res://scenes/meta.tscn").instantiate()
	ui.initial_page = "pool"
	add_child(ui)
	ui.set_process(false)
	await get_tree().process_frame

	var pv: SkillPoolView = ui.pool_view
	var candidates := MetaProgress.skill_draw_candidates()
	check(candidates.size() >= 50, "candidate pool has many cards (%d)" % candidates.size())

	# 1. 顶栏：规则折叠 + 资源支付按钮（免费 / 纯技能券 / 混合支付 / 纯钻石）
	var rule_toggle: Button = pv.find_child("RuleToggle", true, false)
	var rules_drawer: Control = pv.find_child("RulesDrawer", true, false)
	check(rule_toggle != null and rules_drawer != null and not rules_drawer.visible, "rules drawer starts collapsed to save vertical space")
	rule_toggle.pressed.emit()
	check(rules_drawer.visible, "clicking rule toggle expands rules drawer")
	rule_toggle.pressed.emit()
	check(not rules_drawer.visible, "clicking rule toggle again collapses rules drawer")

	var free_btn: Button = pv.find_child("FreeDailySkill", true, false)
	var draw1: Button = pv.find_child("DrawSkill", true, false)
	var draw10: Button = pv.find_child("DrawTen", true, false)
	check(free_btn.text.contains("免费") and not free_btn.disabled and marked(free_btn), "free draw button explicitly labels free and lights dot")
	check(draw1.text.contains("1 张技能券") and draw1.icon != null, "single draw uses tickets icon and name when tickets available")
	check(draw10.text.contains("3 张技能券") and draw10.text.contains("钻石") and draw10.icon != null, "ten draw lists both tickets and diamonds for mixed payment")

	# 2. 抽卡结果面板：免费单抽 + 10 连抽，验证结果卡片芯片与点击跳转
	free_btn.pressed.emit()
	await get_tree().process_frame
	var res_panel: Control = pv.find_child("DrawResultPanel", true, false)
	var res_flow: Control = pv.find_child("DrawResultCards", true, false)
	check(res_panel.visible and res_flow.get_child_count() == 1 and free_btn.disabled, "free draw opens result card panel with 1 chip and disables daily free")

	draw10.pressed.emit()
	await get_tree().process_frame
	check(res_panel.visible and res_flow.get_child_count() == 10, "ten draw displays 10 interactive result chips")
	check(MetaProgress.academy.tickets == 0 and draw1.text.contains("钻石"), "tickets consumed and single draw switches to diamonds display")

	if res_flow.get_child_count() > 0:
		var first_chip: Button = res_flow.get_child(0)
		first_chip.pressed.emit()
		await get_tree().process_frame
		check(not ui.selected_card.is_empty() or ui.training_group == "英雄", "clicking draw result chip inspects drawn card or hero contract")

	pv.find_child("DismissDrawResult", true, false).pressed.emit()
	check(not res_panel.visible, "dismiss button collapses draw result panel")

	# 3. 分类导航真正缩小显示列表，而非所有卡永远混堆
	pv.find_child("GroupTab_全部", true, false).pressed.emit()
	await get_tree().process_frame
	var all_count: int = pv.find_children("PoolCard_*", "Button", true, false).size()
	check(all_count >= candidates.size(), "all tab displays all regular cards (%d)" % all_count)

	pv.find_child("GroupTab_通用", true, false).pressed.emit()
	await get_tree().process_frame
	var univ_count: int = pv.find_children("PoolCard_*", "Button", true, false).size()
	check(univ_count > 0 and univ_count < all_count, "universal tab narrows list (%d < %d)" % [univ_count, all_count])

	pv.find_child("GroupTab_专属", true, false).pressed.emit()
	await get_tree().process_frame
	var excl_count: int = pv.find_children("PoolCard_*", "Button", true, false).size()
	check(excl_count > 0 and excl_count < all_count, "exclusive tab narrows list (%d < %d)" % [excl_count, all_count])

	# 4. 多维筛选与搜索
	pv.find_child("GroupTab_全部", true, false).pressed.emit()
	pv.find_child("SlotFilter_active", true, false).pressed.emit()
	await get_tree().process_frame
	check(pv.find_child("PoolEntries_active", true, false) != null and pv.find_child("PoolEntries_passive", true, false) == null, "active slot filter shows only W active cards")

	pv.find_child("SlotFilter_passive", true, false).pressed.emit()
	await get_tree().process_frame
	check(pv.find_child("PoolEntries_passive", true, false) != null and pv.find_child("PoolEntries_active", true, false) == null, "passive slot filter shows only passive cards")

	pv.find_child("SlotFilter_all", true, false).pressed.emit()
	pv.find_child("RarityFilter_legend", true, false).pressed.emit()
	await get_tree().process_frame
	var legend_tiles := pv.find_children("PoolCard_*", "Button", true, false)
	check(legend_tiles.size() > 0 and legend_tiles.size() < all_count, "legend rarity filter narrows list (%d)" % legend_tiles.size())
	for tile in legend_tiles:
		check(GameData.get_skill(tile.card_id).rarity == "legend", "every filtered tile is legend: " + str(tile.card_id))

	pv.find_child("ResetFilters", true, false).pressed.emit()
	await get_tree().process_frame
	var search: LineEdit = pv.find_child("PoolSearch", true, false)
	var sample_name: String = str(GameData.get_skill("ap_smoke").name)
	search.text = sample_name
	search.text_changed.emit(sample_name)
	await get_tree().process_frame
	var search_tiles := pv.find_children("PoolCard_*", "Button", true, false)
	check(search_tiles.size() > 0 and search_tiles.size() < 15, "search narrows cards by Chinese keyword (%d)" % search_tiles.size())
	pv.find_child("ClearSearch", true, false).pressed.emit()
	await get_tree().process_frame
	check(pv.find_children("PoolCard_*", "Button", true, false).size() == all_count, "clearing search restores full list")

	# 4b. 左下池子分区折叠：折叠/展开 W 主动技能与被动技能
	var active_toggle: Button = pv.find_child("SectionToggle_active", true, false)
	var passive_toggle: Button = pv.find_child("SectionToggle_passive", true, false)
	var active_entries: GridContainer = pv.find_child("PoolEntries_active", true, false)
	var passive_entries: GridContainer = pv.find_child("PoolEntries_passive", true, false)
	check(active_toggle != null and passive_toggle != null and active_entries.visible and passive_entries.visible, "both active and passive catalog sections start expanded")
	active_toggle.pressed.emit()
	await get_tree().process_frame
	check(pv.is_section_collapsed("active") and not active_entries.visible and active_toggle.text.contains("已折叠") and passive_entries.visible, "clicking active section header collapses all active skills while keeping passive visible")
	pv.refresh()
	await get_tree().process_frame
	check(pv.is_section_collapsed("active") and not pv.find_child("PoolEntries_active", true, false).visible, "collapsed active section persists across refresh")
	pv.select_card("ap_smoke", false, true)
	await get_tree().process_frame
	check(not pv.is_section_collapsed("active") and pv.find_child("PoolEntries_active", true, false).visible, "selecting card with clear_blocking_filters auto-expands collapsed section")
	pv.find_child("SectionToggle_active", true, false).pressed.emit()
	await get_tree().process_frame
	pv.find_child("SlotFilter_active", true, false).pressed.emit()
	await get_tree().process_frame
	check(not pv.is_section_collapsed("active") and pv.find_child("PoolEntries_active", true, false).visible, "explicitly filtering to active slot auto-expands active section")
	pv.find_child("SlotFilter_all", true, false).pressed.emit()
	await get_tree().process_frame
	pv.find_child("SectionToggle_passive", true, false).pressed.emit()
	await get_tree().process_frame
	check(pv.is_section_collapsed("passive") and not pv.find_child("PoolEntries_passive", true, false).visible, "clicking passive section header collapses all passive skills")
	pv.find_child("SectionToggle_passive", true, false).pressed.emit()
	await get_tree().process_frame
	check(not pv.is_section_collapsed("passive") and pv.find_child("PoolEntries_passive", true, false).visible, "clicking passive section header again expands passive skills")

	# 5. 右侧详情：等级预览、差异下划线、快捷演示、升级与碎片兑换
	if not MetaProgress.unlocked_skills.has("ap_smoke"):
		MetaProgress.unlocked_skills.append("ap_smoke")
	MetaProgress.academy.get_or_add("levels", {})["ap_smoke"] = 0
	MetaProgress.currency.cores = 500
	ui._refresh_pool()
	pv.select_card("ap_smoke", false, true)
	await get_tree().process_frame
	var desc_lbl: RichTextLabel = pv.find_child("TrainingDescription", true, false)
	for r in 4:
		pv.find_child("PreviewRankBtn_%d" % r, true, false).pressed.emit()
		check(desc_lbl.get_parsed_text().begins_with("Lv.%d" % r) and desc_lbl.text.begins_with("Lv.%d" % r), "inspector rank tab previews Lv.%d" % r)
		check(desc_lbl.get_parsed_text() == Academy.skill_description(GameData.get_skill("ap_smoke"), r), "parsed rank text matches authoritative description at Lv.%d" % r)
		check(desc_lbl.text.contains("[u]") and desc_lbl.text.contains("[/u]"), "rank preview underlines level differences at Lv.%d" % r)
	var before_rank := Academy.card_rank(MetaProgress, "ap_smoke")
	check(before_rank == 0, "previewing ranks does not upgrade card")

	# 5b. 差异下划线精准性：以磁暴脉冲（ap_shock_pulse）与全卡池验证
	pv.select_card("ap_shock_pulse", false, true)
	pv.select_preview_rank(3)
	await get_tree().process_frame
	var shock_card := GameData.get_skill("ap_shock_pulse")
	check(desc_lbl.get_parsed_text() == Academy.skill_description(shock_card, 3), "shock pulse parsed text exact at Lv.3")
	check(desc_lbl.text.contains("[u]100%[/u]") and desc_lbl.text.contains("[u]23[/u]"), "shock pulse underlines changing damage pct and cooldown at Lv.3")
	check(not desc_lbl.text.contains("[u]25%[/u]") and not desc_lbl.text.contains("[u]5[/u]") and not desc_lbl.text.contains("[u]Lv.3[/u]"), "shock pulse does not underline static numbers or rank prefix")
	var growth_step3: RichTextLabel = pv.find_child("GrowthStepLabel_3", true, false)
	check(growth_step3 != null and growth_step3.text.contains("[u]100%[/u]") and growth_step3.text.contains("[u]23[/u]"), "growth contrast step also underlines changing numbers")

	# 5c. 四档斜杠数值写法（如增派中队 10／13／16／20、侧翼掩护双组 4／6／8／10% & 5／10／15／20%）按当前预览等级精准下划线标出对应档位
	pv.select_card("ap_carrier_reserve", false, true)
	var expected_tiers := ["10", "13", "16", "20"]
	for r in 4:
		pv.select_preview_rank(r)
		await get_tree().process_frame
		check(desc_lbl.text.contains("[u]%s[/u]" % expected_tiers[r]), "carrier reserve underlines active tier %s at Lv.%d" % [expected_tiers[r], r])

	pv.select_card("ps_flank_cover", false, true)
	pv.select_preview_rank(2)
	await get_tree().process_frame
	check(desc_lbl.text.contains("[u]8[/u]") and desc_lbl.text.contains("[u]15[/u]") and not desc_lbl.text.contains("[u]4[/u]"), "flank cover underlines both active tier numbers at Lv.2")

	pv.select_card("ps_swimming", false, true)
	pv.select_preview_rank(3)
	await get_tree().process_frame
	check(not desc_lbl.text.contains("[u]"), "static rank-invariant card has no false-positive underline")

	pv.select_card("ap_twin", false, true)
	pv.select_preview_rank(3)
	await get_tree().process_frame
	check(desc_lbl.get_parsed_text() == Academy.skill_description(GameData.get_skill("ap_twin"), 3) and desc_lbl.text.contains("[u]"), "ap_twin extra rank-3 clause preserves exact parsed text with underline")

	# 全常规卡池无损与差异下划线覆盖检查
	var diff_all_ok := true
	for card in candidates:
		var descs: Array[String] = []
		var body_set := {}
		for r in 4:
			var d := Academy.skill_description(card, r)
			descs.append(d)
			var parts := SkillPoolView._split_rank_prefix(d)
			body_set[parts[1]] = true
		var bb := SkillPoolView.format_rank_diff_bbcode(descs, 3, "#ffe38a")
		var expects_diff := body_set.size() > 1 or str(descs[3]).contains("／")
		if expects_diff and not bb.contains("[u]"):
			diff_all_ok = false
			push_error("missing diff underline for card: " + str(card.id))
			break
		if not expects_diff and bb.contains("[u]"):
			diff_all_ok = false
			push_error("unexpected diff underline for static card: " + str(card.id))
			break
	check(diff_all_ok, "every candidate card accurately underlines rank differences without false positives")

	pv.select_card("ap_smoke", false, true)
	await get_tree().process_frame

	pv.find_child("SelectedCardDemo", true, false).pressed.emit()
	await get_tree().process_frame
	var gallery = ui.get_node_or_null("FactionCardDemos")
	check(gallery != null and gallery.stage.card == "ap_smoke", "inspector quick demo opens selected card directly")
	if gallery != null:
		gallery.free()
	await get_tree().process_frame

	var upgrade_btn: Button = pv.find_child("TrainingUpgrade", true, false)
	check(upgrade_btn.icon != null and upgrade_btn.text.contains("战略核心") and marked(upgrade_btn), "upgrade button shows cores icon, name and dot")
	upgrade_btn.pressed.emit()
	await get_tree().process_frame
	check(Academy.card_rank(MetaProgress, "ap_smoke") == 1, "inspector upgrade advances card rank")

	# 6. 英雄契约双栏模式：只显示 1 个契约详情而不是 10 个堆叠
	pv.find_child("GroupTab_英雄", true, false).pressed.emit()
	await get_tree().process_frame
	var contracts := ContractPool.entries()
	var selectors := pv.find_children("HeroContractSelect_*", "Button", true, false)
	check(selectors.size() == contracts.size(), "hero list shows all %d contract selectors" % contracts.size())
	var detail_host: Control = pv.find_child("HeroDetailHost", true, false)
	check(detail_host.get_child_count() == 1, "hero detail pane renders only 1 active contract at a time")
	var last_hid := str(contracts[contracts.size() - 1].hero_id)
	pv.find_child("HeroContractSelect_" + last_hid, true, false).pressed.emit()
	await get_tree().process_frame
	check(detail_host.get_child_count() == 1 and pv.find_child("HeroContract_" + last_hid, true, false) != null, "clicking contract selector switches right detail pane to " + last_hid)

	# 7. 多分辨率布局验证（顶栏固定、列数自适应、无底部越界、右栏常规与扩展卡无垂直滚动条）
	pv.find_child("GroupTab_全部", true, false).pressed.emit()
	pv.select_card("ap_shock_pulse", false, true)
	pv.select_preview_rank(3)
	ui.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)
	var cols_by_res := {}
	var insp_scroll: ScrollContainer = pv.find_child("InspectorScroll", true, false)
	for res in [Vector2(1280, 720), Vector2(1600, 900), Vector2(2048, 1152)]:
		ui.size = res
		for _f in 6:
			await get_tree().process_frame
		var top_banner: Control = pv.find_child("PoolTopBanner", true, false)
		var draw_controls: Control = pv.find_child("DrawControls", true, false)
		var active_grid: GridContainer = pv.find_child("PoolEntries_active", true, false)
		cols_by_res[int(res.x)] = active_grid.columns
		check(draw_controls is HBoxContainer, "DrawControls uses HBoxContainer to keep draw buttons horizontal at " + str(res))
		var r_free := free_btn.get_global_rect()
		var r_one := draw1.get_global_rect()
		var r_ten := draw10.get_global_rect()
		check(absf(r_free.position.y - r_one.position.y) <= 2.0 and absf(r_one.position.y - r_ten.position.y) <= 2.0, "draw buttons stay on one horizontal row at %s (%s, %s, %s)" % [str(res), str(r_free), str(r_one), str(r_ten)])
		check(r_free.end.x <= r_one.position.x + 1.0 and r_one.end.x <= r_ten.position.x + 1.0 and r_ten.end.x <= ui.get_global_rect().end.x + 1.0, "draw buttons sit left-to-right inside viewport at " + str(res))
		check(pv.catalog_scroll.get_global_rect().end.y <= ui.get_global_rect().end.y + 1.0, "catalog scroll fits viewport at " + str(res))
		check(not insp_scroll.get_v_scroll_bar().visible, "right inspector hides vertical scrollbar at %s (content_h=%.1f <= view_h=%.1f)" % [str(res), pv._inspector_content.size.y, insp_scroll.size.y])
		var banner_y := top_banner.global_position.y
		pv.catalog_scroll.scroll_vertical = 200
		await get_tree().process_frame
		check(is_equal_approx(banner_y, top_banner.global_position.y), "top banner stays pinned while scrolling catalog at " + str(res))
	# 再检查一张扩展长文案卡在 1600×900 下右栏也无垂直滚动条
	ui.size = Vector2(1600, 900)
	pv.select_card("ap_tractor_warhead", false, true)
	for _f in 6:
		await get_tree().process_frame
	check(not insp_scroll.get_v_scroll_bar().visible, "expansion card also fits right inspector without vertical scrollbar at 1600x900 (content_h=%.1f <= view_h=%.1f)" % [pv._inspector_content.size.y, insp_scroll.size.y])
	check(cols_by_res[2048] >= cols_by_res[1280], "grid columns scale up on wider resolution (%s)" % str(cols_by_res))

	ui.free()
	await get_tree().process_frame
	print("SKILL_POOL_UI_REGRESSION checks=%d failed=%d" % [checks, failed])
	get_tree().quit(0 if failed == 0 else 1)
