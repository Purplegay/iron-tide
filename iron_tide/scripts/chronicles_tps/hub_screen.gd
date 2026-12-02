extends Control
## 「英雄列传」第三人称射击（TPS）大厅界面（分页 + 可展开子菜单清爽布局）：
##   - 左侧：列传英雄名册（选中可玩英雄自动展开 3 项快捷子菜单：列传战役 / 专属养成 / 后花园入驻）
##   - 右侧顶部：紧凑英雄铭牌 + 未解锁 10,000 钻石购买条 + 可折叠「角色档案与技能详情」子菜单
##   - 右侧主体：3 个独立功能页签彻底分离「列传战役」「专属养成」「后花园入驻」，一屏全览不拥挤

const CostIcon = preload("res://scripts/ui/resource_cost_icon.gd")

const SUB_TABS: Array = [
	{"id": "campaign", "label": "列传战役"},
	{"id": "upgrade", "label": "专属养成"},
	{"id": "weapon", "label": "武器养成"},
	{"id": "garden", "label": "后花园入驻"},
]

var selected_hero_id: String = ChroniclesCatalog.DEFAULT_HERO_ID
var active_tab_id: String = "campaign"
var profile_expanded: bool = false
var controls_expanded: bool = false

var hero_list_box: VBoxContainer
var detail_root: VBoxContainer
var wallet_row: HBoxContainer
var notice_lbl: Label

func _ready() -> void:
	Music.set_context("menu")
	set_anchors_preset(Control.PRESET_FULL_RECT)
	selected_hero_id = ChroniclesProgress.active_hero_id
	_build_ui()
	_refresh()

func _build_ui() -> void:
	var bg := ColorRect.new()
	bg.color = Color(0.04, 0.05, 0.08)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)

	var margin := MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 22)
	margin.add_theme_constant_override("margin_right", 22)
	margin.add_theme_constant_override("margin_top", 14)
	margin.add_theme_constant_override("margin_bottom", 14)
	add_child(margin)

	var root_vb := VBoxContainer.new()
	root_vb.add_theme_constant_override("separation", 10)
	margin.add_child(root_vb)

	# 顶栏
	var top_bar := HBoxContainer.new()
	top_bar.add_theme_constant_override("separation", 12)
	root_vb.add_child(top_bar)

	var back_btn := UiKit.make_button("← 返回主菜单", 14)
	back_btn.name = "BackToMenuButton"
	back_btn.pressed.connect(func(): get_tree().change_scene_to_file("res://scenes/main.tscn"))
	top_bar.add_child(back_btn)

	var garden_btn := UiKit.make_button("进入 3D 后花园", 14)
	garden_btn.name = "OpenBackyardGardenButton"
	garden_btn.pressed.connect(func(): get_tree().change_scene_to_file("res://scenes/backyard_garden.tscn"))
	top_bar.add_child(garden_btn)

	var title_vb := VBoxContainer.new()
	title_vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top_bar.add_child(title_vb)
	title_vb.add_child(UiKit.make_label("英雄列传  ·  第三人称越肩射击（TPS）", 22, UiKit.COL_GOLD))
	title_vb.add_child(UiKit.make_label("钻石解锁列传 · 解锁即入驻 3D 后花园 · 通关激活凯旋产出加成与全基地挂机上限 +2h", 12, UiKit.COL_DIM))

	var color_picker := HouseColor.menu_picker()
	color_picker.custom_minimum_size = Vector2(180, 34)
	top_bar.add_child(color_picker)

	wallet_row = HBoxContainer.new()
	wallet_row.add_theme_constant_override("separation", 12)
	top_bar.add_child(wallet_row)

	root_vb.add_child(UiKit.divider())

	# 主体左右分栏
	var body := HBoxContainer.new()
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 14)
	root_vb.add_child(body)

	# 左侧：英雄名册 + 选中英雄展开子菜单
	var left_panel := UiKit.make_panel(Color(0.07, 0.09, 0.13, 0.94), Color(0.45, 0.52, 0.68))
	left_panel.custom_minimum_size = Vector2(292, 0)
	body.add_child(left_panel)

	var lvb := VBoxContainer.new()
	lvb.add_theme_constant_override("separation", 8)
	left_panel.add_child(lvb)
	lvb.add_child(UiKit.make_label("列传英雄名册", 17, UiKit.COL_ACCENT_2))
	lvb.add_child(UiKit.divider())

	var l_scroll := ScrollContainer.new()
	l_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	lvb.add_child(l_scroll)

	hero_list_box = VBoxContainer.new()
	hero_list_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hero_list_box.add_theme_constant_override("separation", 6)
	l_scroll.add_child(hero_list_box)

	# 右侧：紧凑英雄头 + 页签切换 + 独立子页内容
	var right_panel := UiKit.make_panel(Color(0.07, 0.09, 0.13, 0.94), Color(0.84, 0.52, 0.28))
	right_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.add_child(right_panel)

	var scroll := ScrollContainer.new()
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	right_panel.add_child(scroll)

	detail_root = VBoxContainer.new()
	detail_root.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	detail_root.add_theme_constant_override("separation", 10)
	scroll.add_child(detail_root)

	notice_lbl = UiKit.make_label("", 13, UiKit.COL_OK)
	root_vb.add_child(notice_lbl)

func select_tab(tab_id: String) -> void:
	active_tab_id = tab_id
	_refresh()

func _refresh_wallet() -> void:
	for c in wallet_row.get_children():
		wallet_row.remove_child(c)
		c.queue_free()
	CostIcon.balance_label(wallet_row, "diamonds", "钻石 %d" % int(MetaProgress.balance("diamonds")), 13, Color(0.52, 0.90, 1.0))
	CostIcon.balance_label(wallet_row, "credits", "军需券 %d" % int(MetaProgress.balance("credits")), 13, UiKit.COL_OK)
	CostIcon.balance_label(wallet_row, "cores", "战略核心 %d" % int(MetaProgress.balance("cores")), 13, UiKit.COL_GOLD)

func _any_upgrade_affordable(hero_id: String) -> bool:
	for t_raw in ChroniclesCatalog.UPGRADE_TRACKS:
		var t: Dictionary = t_raw
		if ChroniclesProgress.can_buy_upgrade(hero_id, str(t.get("id", ""))):
			return true
	return false

func _refresh() -> void:
	_refresh_wallet()
	_refresh_left_nav()
	_refresh_right_panel()

func _refresh_left_nav() -> void:
	for c in hero_list_box.get_children():
		hero_list_box.remove_child(c)
		c.queue_free()

	for h_raw in ChroniclesCatalog.HEROES:
		var h: Dictionary = h_raw
		var hid := str(h.get("id", ""))
		var playable := bool(h.get("playable", false))
		var unlocked := ChroniclesProgress.is_hero_unlocked(hid)
		var cleared := ChroniclesProgress.is_hero_cleared(hid)
		var is_sel := hid == selected_hero_id
		var tag := "规划中"
		if playable:
			if cleared:
				tag = "已通关"
			elif unlocked:
				tag = "已解锁"
			else:
				tag = "钻石 %d" % ChroniclesCatalog.unlock_diamonds(hid)
		var prefix := ("▾ " if is_sel else "▸ ") if playable else "  "
		var label := "%s%s [%s] · %s" % [prefix, str(h.get("name", hid)), str(h.get("faction_label", "")), tag]
		var btn := UiKit.make_button(label, 14)
		btn.name = "HeroSelect_" + hid
		btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
		if is_sel:
			btn.add_theme_color_override("font_color", UiKit.COL_GOLD)
		elif not playable:
			btn.add_theme_color_override("font_color", UiKit.COL_DIM)
		btn.pressed.connect(func():
			selected_hero_id = hid
			_refresh()
		)
		hero_list_box.add_child(btn)

		# 选中可玩英雄后自动展开树状子菜单：战役 / 养成 / 后花园入驻
		if is_sel and playable:
			var sub_wrap := MarginContainer.new()
			sub_wrap.name = "HeroSubMenu_" + hid
			sub_wrap.add_theme_constant_override("margin_left", 18)
			sub_wrap.add_theme_constant_override("margin_top", 2)
			sub_wrap.add_theme_constant_override("margin_bottom", 6)
			hero_list_box.add_child(sub_wrap)

			var sub_vb := VBoxContainer.new()
			sub_vb.add_theme_constant_override("separation", 5)
			sub_wrap.add_child(sub_vb)

			var up_lvl := ChroniclesProgress.total_upgrade_levels(hid)
			var up_max := ChroniclesCatalog.UPGRADE_TRACKS.size() * ChroniclesCatalog.UPGRADE_MAX_LEVEL
			var wep_lvl := ChroniclesProgress.total_weapon_mod_levels(hid)
			var wep_max := ChroniclesCatalog.WEAPON_MOD_TRACKS.size() * ChroniclesCatalog.WEAPON_MOD_MAX_LEVEL
			var in_g := ChroniclesProgress.is_in_garden(hid)
			var can_up := _any_upgrade_affordable(hid)
			var can_wep := ChroniclesProgress.any_weapon_action_affordable(hid)

			for st_raw in SUB_TABS:
				var st: Dictionary = st_raw
				var tid := str(st.get("id", "campaign"))
				var t_txt := str(st.get("label", tid))
				if tid == "upgrade":
					t_txt += " (%d/%d%s)" % [up_lvl, up_max, " · 可升" if can_up else ""]
				elif tid == "weapon":
					t_txt += " (%d/%d%s)" % [wep_lvl, wep_max, " · 可改" if can_wep else ""]
				elif tid == "garden":
					t_txt += " (%s)" % ("已入驻" if in_g else ("可入驻" if unlocked else "未解锁"))
				var sbtn := UiKit.make_button("↳  " + t_txt, 13)
				sbtn.name = "LeftSubTab_%s_%s" % [hid, tid]
				sbtn.alignment = HORIZONTAL_ALIGNMENT_LEFT
				if active_tab_id == tid:
					sbtn.add_theme_color_override("font_color", UiKit.COL_GOLD)
				sbtn.pressed.connect(select_tab.bind(tid))
				sub_vb.add_child(sbtn)

func _refresh_right_panel() -> void:
	for c in detail_root.get_children():
		detail_root.remove_child(c)
		c.queue_free()

	var hero := ChroniclesCatalog.hero(selected_hero_id)
	var playable := bool(hero.get("playable", false))
	var unlocked := ChroniclesProgress.is_hero_unlocked(selected_hero_id)

	# 1. 紧凑英雄头卡（标题、状态徽章、每小时产出预览 + 展开档案子菜单按钮）
	var head_panel := UiKit.make_panel(Color(0.09, 0.10, 0.14, 0.96), Color(0.84, 0.60, 0.28))
	detail_root.add_child(head_panel)
	var hvb := VBoxContainer.new()
	hvb.add_theme_constant_override("separation", 6)
	head_panel.add_child(hvb)

	var top_line := HBoxContainer.new()
	top_line.add_theme_constant_override("separation", 12)
	hvb.add_child(top_line)

	var head := UiKit.make_label("%s  ·  %s" % [str(hero.get("name", "")), str(hero.get("title", ""))], 22, Color(str(hero.get("accent_hex", "#f6c453"))))
	head.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top_line.add_child(head)

	if playable:
		var g_bonus := ChroniclesProgress.hero_garden_hourly_bonus(selected_hero_id)
		var rate_badge := HBoxContainer.new()
		rate_badge.add_theme_constant_override("separation", 8)
		top_line.add_child(rate_badge)
		rate_badge.add_child(UiKit.make_label("后花园：", 12, UiKit.COL_DIM))
		CostIcon.balance_label(rate_badge, "credits", "+%d/h" % roundi(float(g_bonus.get("credits", 0.0))), 12, UiKit.COL_OK)
		CostIcon.balance_label(rate_badge, "cores", "+%.1f/h" % float(g_bonus.get("cores", 0.0)), 12, UiKit.COL_GOLD)

		var profile_btn := UiKit.make_button("▾ 收起档案与技能" if profile_expanded else "▸ 展开档案与技能", 12)
		profile_btn.name = "HubProfileExpandButton"
		profile_btn.pressed.connect(func():
			profile_expanded = not profile_expanded
			_refresh_right_panel()
		)
		top_line.add_child(profile_btn)

	hvb.add_child(UiKit.make_label(str(hero.get("quote", "")), 13, UiKit.COL_GOLD))

	# 可展开子菜单：角色简介、主武器、主动/被动技能与键位速览（默认收起，保持主页面一屏清爽）
	if playable and profile_expanded:
		var prof_box := VBoxContainer.new()
		prof_box.name = "HubProfileExpandedPanel"
		prof_box.add_theme_constant_override("separation", 6)
		hvb.add_child(prof_box)
		prof_box.add_child(UiKit.divider())

		var summary := UiKit.make_label(str(hero.get("summary", "")), 13, UiKit.COL_TEXT)
		summary.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		prof_box.add_child(summary)

		var skills: Dictionary = hero.get("skills", {})
		var weapon: Dictionary = hero.get("weapon", {})
		var kit_panel := UiKit.make_panel(Color(0.11, 0.09, 0.08, 0.94), Color(0.85, 0.56, 0.24))
		prof_box.add_child(kit_panel)
		var kvb := VBoxContainer.new()
		kvb.add_theme_constant_override("separation", 5)
		kit_panel.add_child(kvb)
		kvb.add_child(UiKit.make_label("主武器：%s（基础 %d 发弹鼓 · 右键越肩精瞄）" % [str(weapon.get("name", "")), int(weapon.get("mag_size", 36))], 13, Color(0.95, 0.96, 1.0)))
		var act := UiKit.make_label("主动技 [%s] %s：%s" % [str(skills.get("active_key", "Q / C")), str(skills.get("active_name", "")), str(skills.get("active_desc", ""))], 12, UiKit.COL_GOLD)
		act.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		kvb.add_child(act)
		var pas := UiKit.make_label("被动技 [%s] %s：%s" % [str(skills.get("passive_key", "被动")), str(skills.get("passive_name", "")), str(skills.get("passive_desc", ""))], 12, Color(0.65, 0.90, 1.0))
		pas.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		kvb.add_child(pas)

	if not playable:
		var soon := UiKit.make_label("该英雄的第三人称列传章节正在规划制作中，敬请期待！\n目前可在左侧选择「炉火」购买并体验第一章试玩《炉边的回音》。", 15, UiKit.COL_DIM)
		soon.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		detail_root.add_child(soon)
		return

	# 2. 未解锁门禁横条（醒目展示 10,000 钻石购买按钮，附钻石图标）
	if not unlocked:
		_build_unlock_banner(detail_root, hero)

	# 3. 独立功能页签栏（列传战役 / 专属养成 / 后花园入驻 彻底分开！）
	var tab_bar := HBoxContainer.new()
	tab_bar.name = "HubSectionTabBar"
	tab_bar.add_theme_constant_override("separation", 8)
	detail_root.add_child(tab_bar)

	var up_lvl := ChroniclesProgress.total_upgrade_levels(selected_hero_id)
	var up_max := ChroniclesCatalog.UPGRADE_TRACKS.size() * ChroniclesCatalog.UPGRADE_MAX_LEVEL
	var wep_lvl := ChroniclesProgress.total_weapon_mod_levels(selected_hero_id)
	var wep_max := ChroniclesCatalog.WEAPON_MOD_TRACKS.size() * ChroniclesCatalog.WEAPON_MOD_MAX_LEVEL
	var in_g := ChroniclesProgress.is_in_garden(selected_hero_id)
	var can_up := _any_upgrade_affordable(selected_hero_id)
	var can_wep := ChroniclesProgress.any_weapon_action_affordable(selected_hero_id)

	for st_raw in SUB_TABS:
		var st: Dictionary = st_raw
		var tid := str(st.get("id", "campaign"))
		var lbl := str(st.get("label", tid))
		if tid == "campaign":
			lbl = "⚔  " + lbl
		elif tid == "upgrade":
			lbl = "⚙  %s · Lv.%d/%d%s" % [lbl, up_lvl, up_max, "（可升级）" if can_up else ""]
		elif tid == "weapon":
			lbl = "⌖  %s · Lv.%d/%d%s" % [lbl, wep_lvl, wep_max, "（可改造）" if can_wep else ""]
		elif tid == "garden":
			lbl = "🏡  %s · %s" % [lbl, "已入驻" if in_g else ("可入驻" if unlocked else "待解锁")]
		var tbtn := UiKit.make_button(lbl, 15)
		tbtn.name = "HubTab_" + tid
		tbtn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tbtn.custom_minimum_size = Vector2(0, 40)
		if active_tab_id == tid:
			tbtn.add_theme_color_override("font_color", UiKit.COL_GOLD)
		tbtn.pressed.connect(select_tab.bind(tid))
		tab_bar.add_child(tbtn)

	# 4. 按当前激活页签渲染对应独立页面（仅渲染当前页签，避免大段信息互相挤压）
	match active_tab_id:
		"upgrade":
			_build_upgrade_tab(detail_root, hero, unlocked)
		"weapon":
			_build_weapon_tab(detail_root, hero, unlocked)
		"garden":
			_build_garden_tab(detail_root, hero)
		_:
			_build_campaign_tab(detail_root, hero, unlocked)

func _build_unlock_banner(parent: VBoxContainer, hero: Dictionary) -> void:
	var cost_dia := ChroniclesCatalog.unlock_diamonds(selected_hero_id)
	var have_dia := int(MetaProgress.balance("diamonds"))
	var lock_panel := UiKit.make_panel(Color(0.11, 0.08, 0.09, 0.96), Color(0.48, 0.85, 1.0))
	parent.add_child(lock_panel)
	var lvb := VBoxContainer.new()
	lvb.add_theme_constant_override("separation", 6)
	lock_panel.add_child(lvb)
	lvb.add_child(UiKit.make_label("解锁「%s」个人列传（解锁即可入驻 3D 后花园）" % str(hero.get("name", "")), 16, Color(0.62, 0.92, 1.0)))
	var ldesc := UiKit.make_label("购买后永久开放列传章节与双货币养成并可立即入驻后花园；通关列传更享后花园产出 ×1.50~×1.75、全基地离线挂机上限 +2 小时及 3D 红星凯旋纪念碑。", 12, UiKit.COL_TEXT)
	ldesc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	lvb.add_child(ldesc)
	var buy_row := HBoxContainer.new()
	buy_row.add_theme_constant_override("separation", 12)
	lvb.add_child(buy_row)
	var buy_btn := UiKit.make_button("购买解锁 · 钻石 %d" % cost_dia, 16)
	buy_btn.name = "UnlockChronicle_" + selected_hero_id
	buy_btn.icon = CostIcon.texture("diamonds")
	buy_btn.add_theme_constant_override("icon_max_width", 22)
	buy_btn.custom_minimum_size = Vector2(280, 42)
	buy_btn.disabled = have_dia < cost_dia
	buy_btn.pressed.connect(func():
		if ChroniclesProgress.unlock_hero(selected_hero_id):
			notice_lbl.text = "已消耗 钻石 %d，永久解锁「%s」英雄列传！" % [cost_dia, str(hero.get("name", ""))]
			_refresh()
	)
	buy_row.add_child(buy_btn)
	if have_dia < cost_dia:
		buy_row.add_child(UiKit.make_label("当前钻石 %d / %d" % [have_dia, cost_dia], 12, Color(0.95, 0.52, 0.48)))

## 页签 1：列传战役（聚焦章节简报、三档难度倍率、醒目出击按钮与可折叠键位说明）
func _build_campaign_tab(parent: VBoxContainer, hero: Dictionary, unlocked: bool) -> void:
	var page := VBoxContainer.new()
	page.name = "HubTabPage_campaign"
	page.add_theme_constant_override("separation", 10)
	parent.add_child(page)

	for ch_raw in ChroniclesCatalog.hero_chapters(selected_hero_id):
		var ch: Dictionary = ch_raw
		var cid := str(ch.get("id", ""))
		var rec := ChroniclesProgress.get_chapter_record(cid)
		var cpanel := UiKit.make_panel(Color(0.09, 0.11, 0.16, 0.96), Color(0.92, 0.70, 0.28))
		page.add_child(cpanel)
		var cvb := VBoxContainer.new()
		cvb.add_theme_constant_override("separation", 9)
		cpanel.add_child(cvb)

		var top_r := HBoxContainer.new()
		cvb.add_child(top_r)
		var ctitle := UiKit.make_label("%s  —  %s" % [str(ch.get("title", "")), str(ch.get("subtitle", ""))], 19, UiKit.COL_GOLD)
		ctitle.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		top_r.add_child(ctitle)
		var best_rank := str(rec.get("best_rank", ""))
		var badge_txt := "最高评级 %s" % best_rank if not best_rank.is_empty() else "尚未通关"
		top_r.add_child(UiKit.make_label(badge_txt, 14, UiKit.COL_OK if bool(rec.get("cleared", false)) else UiKit.COL_DIM))

		var brief := UiKit.make_label(str(ch.get("briefing", "")), 13, UiKit.COL_TEXT)
		brief.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		cvb.add_child(brief)

		var found_cnt := (rec.get("collectibles", []) as Array).size()
		var total_col := (ch.get("collectibles", []) as Array).size()
		var cleared_diff_cnt := ChroniclesProgress.cleared_difficulties(cid).size()
		cvb.add_child(UiKit.make_label(
			"战绩记录：最高得分 %d   ·   最高击杀 %d   ·   列传物件 %d / %d   ·   首通难度 %d / %d" % [
				int(rec.get("best_score", 0)),
				int(rec.get("best_kills", 0)),
				found_cnt,
				total_col,
				cleared_diff_cnt,
				ChroniclesCatalog.DIFFICULTIES.size(),
			],
			12,
			UiKit.COL_DIM
		))

		# 三档难度选择条（各难度独立记录首通奖励领取状态）
		var diff_row := HBoxContainer.new()
		diff_row.add_theme_constant_override("separation", 8)
		cvb.add_child(diff_row)
		diff_row.add_child(UiKit.make_label("作战难度：", 13, UiKit.COL_TEXT))
		for d_raw in ChroniclesCatalog.DIFFICULTIES:
			var d: Dictionary = d_raw
			var did := str(d.get("id", "standard"))
			var d_cleared := ChroniclesProgress.is_difficulty_cleared(cid, did)
			var d_tag := "已首通✓" if d_cleared else "首通未领"
			var dbtn := UiKit.make_button("%s · %s" % [str(d.get("name", "")), d_tag], 13)
			dbtn.name = "DifficultySelect_" + did
			if did == ChroniclesProgress.active_difficulty_id:
				dbtn.add_theme_color_override("font_color", UiKit.COL_GOLD)
			elif d_cleared:
				dbtn.add_theme_color_override("font_color", UiKit.COL_OK)
			dbtn.pressed.connect(func():
				ChroniclesProgress.active_difficulty_id = did
				_refresh_right_panel()
			)
			diff_row.add_child(dbtn)

		var cur_diff := ChroniclesCatalog.difficulty(ChroniclesProgress.active_difficulty_id)
		var cur_diff_id := str(cur_diff.get("id", ChroniclesCatalog.DEFAULT_DIFFICULTY_ID))
		var cur_diff_name := str(cur_diff.get("name", "标准"))
		var cur_diff_cleared := ChroniclesProgress.is_difficulty_cleared(cid, cur_diff_id)
		var cur_fc := ChroniclesCatalog.difficulty_first_clear_reward(cid, cur_diff_id)
		var preview_rw := ChroniclesCatalog.compute_multi_difficulty_rewards(cid, true, cur_diff_id, ChroniclesProgress.cleared_difficulties(cid))
		var lower_names: Array = preview_rw.get("bonus_lower_names", [])
		cvb.add_child(UiKit.make_label(str(cur_diff.get("desc", "")), 12, Color(0.68, 0.90, 0.78)))

		var fc_row := HBoxContainer.new()
		fc_row.name = "DifficultyFirstClearRow_" + cid
		fc_row.add_theme_constant_override("separation", 10)
		cvb.add_child(fc_row)
		if cur_diff_cleared:
			fc_row.add_child(UiKit.make_label("[%s] 首通奖励已领取：" % cur_diff_name, 12, UiKit.COL_DIM))
			CostIcon.balance_label(fc_row, "credits", "%d 军需券" % int(cur_fc.get("credits", 0)), 12, UiKit.COL_DIM)
			CostIcon.balance_label(fc_row, "cores", "%d 战略核心" % int(cur_fc.get("cores", 0)), 12, UiKit.COL_DIM)
			fc_row.add_child(UiKit.make_label("（重复通关不再发货币，仍刷新战绩与收集）", 12, UiKit.COL_DIM))
		elif not lower_names.is_empty():
			fc_row.add_child(UiKit.make_label("[%s] 直通合计首通奖励：" % cur_diff_name, 12, UiKit.COL_GOLD))
			CostIcon.balance_label(fc_row, "credits", "+%d 军需券" % int(preview_rw.get("credits", 0)), 12, UiKit.COL_OK)
			CostIcon.balance_label(fc_row, "cores", "+%d 战略核心" % int(preview_rw.get("cores", 0)), 12, UiKit.COL_GOLD)
			fc_row.add_child(UiKit.make_label("（含同步解锁并领取「%s」首通）" % "、".join(PackedStringArray(lower_names)), 12, Color(0.68, 0.92, 1.0)))
		else:
			fc_row.add_child(UiKit.make_label("[%s] 首次通关奖励：" % cur_diff_name, 12, UiKit.COL_GOLD))
			CostIcon.balance_label(fc_row, "credits", "+%d 军需券" % int(cur_fc.get("credits", 0)), 12, UiKit.COL_OK)
			CostIcon.balance_label(fc_row, "cores", "+%d 战略核心" % int(cur_fc.get("cores", 0)), 12, UiKit.COL_GOLD)
			fc_row.add_child(UiKit.make_label("（每难度限领 1 次，失败/复刷无货币奖励）", 12, UiKit.COL_TEXT))

		# 起始幕次快捷选择（可从第一幕完整四幕推进，或一键空降第四幕海参崴冰港独立 Boss 战）
		var zones_arr: Array = ch.get("zones", [])
		if zones_arr.size() > 1:
			var act_row := HBoxContainer.new()
			act_row.add_theme_constant_override("separation", 6)
			cvb.add_child(act_row)
			act_row.add_child(UiKit.make_label("出击幕次：", 13, UiKit.COL_TEXT))
			var cur_z_idx := clampi(ChroniclesProgress.active_start_zone_index, 0, zones_arr.size() - 1)
			ChroniclesProgress.active_start_zone_index = cur_z_idx
			var act_short_names := ["一幕 · 雪夜守阵", "二幕 · 补给谷", "三幕 · 盟军老巢", "四幕 · Boss 决战"]
			for zi in zones_arr.size():
				var z_dict: Dictionary = zones_arr[zi]
				var z_short: String = str(act_short_names[zi]) if zi < act_short_names.size() else str(z_dict.get("act_label", "第 %d 幕" % (zi + 1)))
				var zbtn := UiKit.make_button(z_short, 12)
				zbtn.name = "StartActSelect_%d" % zi
				if zi == cur_z_idx:
					zbtn.add_theme_color_override("font_color", Color(1.0, 0.44, 0.30) if zi == zones_arr.size() - 1 else UiKit.COL_GOLD)
				elif zi == zones_arr.size() - 1:
					zbtn.add_theme_color_override("font_color", Color(1.0, 0.72, 0.46))
				zbtn.pressed.connect(func():
					ChroniclesProgress.active_start_zone_index = zi
					_refresh_right_panel()
				)
				act_row.add_child(zbtn)

		var play_btn := UiKit.make_button(
			"出击 · 进入《%s》" % str(ch.get("title", "")) if unlocked else "需先消耗 钻石 %d 解锁列传" % ChroniclesCatalog.unlock_diamonds(selected_hero_id),
			17
		)
		play_btn.name = "LaunchChapter_" + cid
		play_btn.custom_minimum_size = Vector2(0, 48)
		play_btn.disabled = not unlocked
		play_btn.pressed.connect(func():
			ChroniclesProgress.active_hero_id = selected_hero_id
			ChroniclesProgress.active_chapter_id = cid
			ChroniclesFpsLoading.open_stage(get_tree(), {"zone_index": ChroniclesProgress.active_start_zone_index})
		)
		cvb.add_child(play_btn)

	# 底部折叠子菜单：TPS 操作键位与回血机制速览（默认收起，点开即看）
	var ctrl_btn := UiKit.make_button("▾ 收起操作键位与回血说明" if controls_expanded else "▸ 展开操作键位与四重回血说明", 12)
	ctrl_btn.name = "HubControlsExpandButton"
	ctrl_btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
	ctrl_btn.pressed.connect(func():
		controls_expanded = not controls_expanded
		_refresh_right_panel()
	)
	page.add_child(ctrl_btn)

	if controls_expanded:
		var cbox := UiKit.make_panel(Color(0.07, 0.10, 0.12, 0.92), Color(0.45, 0.62, 0.75))
		cbox.name = "HubControlsExpandedPanel"
		page.add_child(cbox)
		var clbl := UiKit.make_label(
			"• 现代 FPS 机动与射击：WASD 移动 · Space 跳跃 · Shift 冲刺 · Ctrl 战术滑铲 · Alt/V 翻滚（无敌帧）· G 起义燃烧瓶 · X 肾上腺素超载 · 左键射击 · 右键精瞄 · R 换弹（寻敌改为被动：交火立即标出，久未见敌自动标出追踪）\n"
			+ "• 战地旋转建造盘与快捷键：按住 Tab 或鼠标中键拖动并松开即建（或轻点 Tab / 中键切出保持 · 滚轮旋转 · 左键确认 · 右键/Esc/Tab/中键取消 · 附带战术慢动作）；也可直按 [1]哨戒炮 [2]苏联防空炮 [3]磁暴线圈 [8]磁能反应炉 · [4]动员兵 [5]防空步兵 [6]磁暴步兵 [7]犀牛坦克 [9]磁暴坦克\n"
			+ "• 炉火专属技与回血：[Q / C] 金鳞战垒 · [F] 锅盖近战/弹反（可反弹炮弹/弹幕与任何激光） · [E] 敲饭盒/拾取/爆破 · [H] 随身热汤 / 急救箱 / 篝火暖身 / 升星自回血",
			12,
			UiKit.COL_TEXT
		)
		clbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		cbox.add_child(clbl)

## 页签 2：列传专属养成（独立展示当前战斗总属性 + 2×2 双货币养成卡片）
func _build_upgrade_tab(parent: VBoxContainer, hero: Dictionary, unlocked: bool) -> void:
	var page := VBoxContainer.new()
	page.name = "HubTabPage_upgrade"
	page.add_theme_constant_override("separation", 10)
	parent.add_child(page)

	var bonuses := ChroniclesProgress.hero_combat_bonuses(selected_hero_id)
	var stats: Dictionary = hero.get("stats", {})
	var weapon: Dictionary = hero.get("weapon", {})
	var skills: Dictionary = hero.get("skills", {})

	# 顶部养成实战总览条（单一公式：列传自身永久加成 × 主线单位改造/学院训练，仅作用于本英雄且在列传与常规战场完全一致）
	var chr_self: Dictionary = bonuses.get("chronicle_self", {})
	var main_b: Dictionary = bonuses.get("main_hero", {})
	var hp_mult := maxf(1.0, float(bonuses.get("hp_mult", 1.0)))
	var shield_mult := maxf(1.0, float(bonuses.get("shield_mult", bonuses.get("skill_mult", 1.0))))
	var dr_pct := roundi(float(bonuses.get("damage_reduction", 0.0)) * 100.0)
	var sum_panel := UiKit.make_panel(Color(0.08, 0.11, 0.15, 0.95), Color(0.46, 0.72, 0.90))
	page.add_child(sum_panel)
	var svb := VBoxContainer.new()
	svb.add_theme_constant_override("separation", 5)
	sum_panel.add_child(svb)
	svb.add_child(UiKit.make_label("本英雄全模式统一永久加成（仅对%s本人生效 · 列传与常规战场加成完全一致）" % str(hero.get("name", "")), 14, Color(0.62, 0.90, 1.0)))
	svb.add_child(UiKit.make_label(
		"综合攻击 ×%.2f  ·  综合生命 ×%.2f（%d）  ·  护甲减伤 %d%%  ·  金鳞护盾/破盾 ×%.2f（%d）  ·  龙卫截空 +%.1fs  ·  列传弹鼓 %d 发" % [
			float(bonuses.get("damage_mult", 1.0)),
			hp_mult,
			roundi(float(stats.get("max_hp", 160.0)) * hp_mult),
			dr_pct,
			shield_mult,
			roundi(float(skills.get("shield_max", 120.0)) * shield_mult),
			float(bonuses.get("extra_flak_duration", 0.0)),
			int(weapon.get("mag_size", 36)) + int(bonuses.get("extra_mag", 0)),
		],
		13,
		UiKit.COL_GOLD
	))
	var self_atk_pct := roundi((float(chr_self.get("attack_mult", 1.0)) - 1.0) * 100.0)
	var self_hp_pct := roundi((float(chr_self.get("hp_mult", 1.0)) - 1.0) * 100.0)
	var self_sh_pct := roundi((float(chr_self.get("shield_mult", 1.0)) - 1.0) * 100.0)
	var self_flak := float(chr_self.get("flak_extra_life", 0.0))
	var sync_parts := PackedStringArray()
	sync_parts.append("列传自身永久：攻击 +%d%% · 生命 +%d%% · 金鳞 +%d%% · 龙卫 +%.1fs（仅加成%s本人，常规战场同步生效）" % [
		self_atk_pct, self_hp_pct, self_sh_pct, self_flak, str(hero.get("name", "")),
	])
	if bool(main_b.get("has_any", false)):
		sync_parts.append("主线单位/学院：攻击 ×%.2f · 生命 ×%.2f · 减伤 %d%% · 技能 ×%.2f（全模式同公式）" % [
			float(main_b.get("damage_mult", 1.0)),
			float(main_b.get("hp_mult", 1.0)),
			dr_pct,
			float(main_b.get("shield_mult", 1.0)),
		])
	var main_lbl := UiKit.make_label("\n".join(sync_parts), 12, UiKit.COL_OK if (bool(chr_self.get("has_any", false)) or bool(main_b.get("has_any", false))) else UiKit.COL_DIM)
	main_lbl.name = "HubMainHeroSyncLabel"
	main_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	svb.add_child(main_lbl)

	var up_grid := GridContainer.new()
	up_grid.columns = 2
	up_grid.add_theme_constant_override("h_separation", 12)
	up_grid.add_theme_constant_override("v_separation", 12)
	page.add_child(up_grid)

	for track_raw in ChroniclesCatalog.UPGRADE_TRACKS:
		var track: Dictionary = track_raw
		var tid := str(track.get("id", ""))
		var lvl := ChroniclesProgress.upgrade_level(selected_hero_id, tid)
		var maxed := lvl >= ChroniclesCatalog.UPGRADE_MAX_LEVEL
		var cost := ChroniclesCatalog.upgrade_cost(tid, lvl)
		var upanel := UiKit.make_panel(Color(0.08, 0.10, 0.14, 0.96), Color(0.95, 0.78, 0.34) if maxed else Color(0.45, 0.62, 0.80))
		upanel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		up_grid.add_child(upanel)
		var uvb := VBoxContainer.new()
		uvb.add_theme_constant_override("separation", 6)
		upanel.add_child(uvb)

		var title_r := HBoxContainer.new()
		uvb.add_child(title_r)
		var tn := UiKit.make_label(str(track.get("name", tid)), 16, UiKit.COL_GOLD)
		tn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		title_r.add_child(tn)
		title_r.add_child(UiKit.make_label("Lv.%d / %d" % [lvl, ChroniclesCatalog.UPGRADE_MAX_LEVEL], 14, UiKit.COL_OK if maxed else UiKit.COL_TEXT))

		var udesc := UiKit.make_label(str(track.get("desc", "")), 12, UiKit.COL_DIM)
		udesc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		uvb.add_child(udesc)

		var ubtn := UiKit.make_button("", 13)
		ubtn.name = "UpgradeTrack_%s_%s" % [selected_hero_id, tid]
		ubtn.custom_minimum_size = Vector2(0, 38)
		if maxed:
			ubtn.text = "已满级"
			ubtn.disabled = true
		else:
			var c_cr := int(cost.get("credits", 0))
			var c_co := int(cost.get("cores", 0))
			ubtn.icon = CostIcon.texture("credits", "cores")
			ubtn.add_theme_constant_override("icon_max_width", 38)
			ubtn.text = ("升级 · 军需券 %d + 战略核心 %d" % [c_cr, c_co]) if unlocked else ("解锁列传后可升级 · 军需券 %d + 核心 %d" % [c_cr, c_co])
			ubtn.disabled = not ChroniclesProgress.can_buy_upgrade(selected_hero_id, tid)
			ubtn.pressed.connect(func():
				if ChroniclesProgress.buy_upgrade(selected_hero_id, tid):
					notice_lbl.text = "%s 升至 Lv.%d！（消耗 军需券 %d + 战略核心 %d）" % [str(track.get("name", tid)), lvl + 1, c_cr, c_co]
					_refresh()
			)
		uvb.add_child(ubtn)

## 页签 3：武器养成体系（消耗军需券 + 战略核心：3 把特色主武器锻造切换 + 4 大部件独立改造）
func _build_weapon_tab(parent: VBoxContainer, hero: Dictionary, unlocked: bool) -> void:
	var page := VBoxContainer.new()
	page.name = "HubTabPage_weapon"
	page.add_theme_constant_override("separation", 10)
	parent.add_child(page)

	var prof := ChroniclesProgress.equipped_weapon_profile(selected_hero_id)
	var eq_id := str(prof.get("id", ChroniclesCatalog.DEFAULT_WEAPON_ID))
	var mod_tot := int(prof.get("total_mod_level", 0))
	var mod_max := ChroniclesCatalog.WEAPON_MOD_TRACKS.size() * ChroniclesCatalog.WEAPON_MOD_MAX_LEVEL

	# 顶部：当前装备武器实战参数总览
	var sum_panel := UiKit.make_panel(Color(0.09, 0.11, 0.15, 0.96), Color(0.92, 0.62, 0.30))
	page.add_child(sum_panel)
	var svb := VBoxContainer.new()
	svb.add_theme_constant_override("separation", 5)
	sum_panel.add_child(svb)
	var head_row := HBoxContainer.new()
	svb.add_child(head_row)
	var w_title := UiKit.make_label("当前装备：%s  （%s）" % [str(prof.get("name", "")), str(prof.get("role", ""))], 16, UiKit.COL_GOLD)
	w_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head_row.add_child(w_title)
	head_row.add_child(UiKit.make_label("部件总强化 +%d / %d" % [mod_tot, mod_max], 13, Color(0.66, 0.92, 1.0)))

	var burn_note := "  ·  铝热灼烧 %.0f/s (%.0fs)" % [float(prof.get("burn_dps", 0.0)), float(prof.get("burn_duration", 0.0))] if float(prof.get("burn_dps", 0.0)) > 0.0 else ""
	var stat_lbl := UiKit.make_label(
		"实战单发 %.1f  ·  射速 %.1f 发/秒  ·  弹鼓 %d / %d  ·  换弹 %.2fs  ·  射程 %.0fm  ·  爆头 ×%.2f  ·  对甲/建筑 +%d%%%s" % [
			float(prof.get("effective_damage", 24.0)),
			float(prof.get("fire_rate_rps", 9.5)),
			int(prof.get("mag_size", 36)),
			int(prof.get("reserve_max", 288)),
			float(prof.get("reload_time", 1.45)),
			float(prof.get("range", 95.0)),
			float(prof.get("headshot_mult", 1.45)),
			roundi(float(prof.get("armor_bonus", 0.0)) * 100.0),
			burn_note,
		],
		13,
		Color(0.96, 0.90, 0.72)
	)
	stat_lbl.name = "HubWeaponSummaryLabel"
	stat_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	svb.add_child(stat_lbl)
	svb.add_child(UiKit.make_label("所有武器锻造与部件强化均消耗 军需券 + 战略核心，已解锁武器可随时免费切换，4 大部件强化对「%s」全部主武器通用生效。" % str(hero.get("name", "炉火")), 12, UiKit.COL_DIM))

	# 上区：主武器军械库（3 联卡）
	page.add_child(UiKit.make_label("一、主武器军械库（锻造解锁 · 自由切换）", 15, Color(0.65, 0.92, 1.0)))
	var arsenal_grid := GridContainer.new()
	arsenal_grid.columns = 3
	arsenal_grid.add_theme_constant_override("h_separation", 10)
	arsenal_grid.add_theme_constant_override("v_separation", 10)
	page.add_child(arsenal_grid)

	for w_raw in ChroniclesCatalog.hero_weapons(selected_hero_id):
		var w: Dictionary = w_raw
		var wid := str(w.get("id", ""))
		var w_unlocked := ChroniclesProgress.is_weapon_unlocked(selected_hero_id, wid)
		var is_eq := wid == eq_id
		var wpanel := UiKit.make_panel(
			Color(0.11, 0.09, 0.08, 0.96) if is_eq else Color(0.08, 0.10, 0.14, 0.95),
			Color(0.98, 0.78, 0.34) if is_eq else (Color(0.45, 0.72, 0.56) if w_unlocked else Color(0.40, 0.52, 0.66))
		)
		wpanel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		arsenal_grid.add_child(wpanel)
		var wvb := VBoxContainer.new()
		wvb.add_theme_constant_override("separation", 5)
		wpanel.add_child(wvb)

		var wtop := HBoxContainer.new()
		wvb.add_child(wtop)
		var wn := UiKit.make_label(str(w.get("name", wid)), 15, UiKit.COL_GOLD if is_eq else Color(0.94, 0.96, 1.0))
		wn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		wtop.add_child(wn)
		wtop.add_child(UiKit.make_label("已装备" if is_eq else ("已拥有" if w_unlocked else "待锻造"), 12, UiKit.COL_OK if w_unlocked else Color(0.96, 0.62, 0.42)))

		wvb.add_child(UiKit.make_label(str(w.get("role", "")), 12, Color(0.65, 0.88, 1.0)))
		var wstat := UiKit.make_label(
			"基础伤害 %.0f · 弹容 %d · 射速 %.1f/s · 穿甲 +%d%%" % [
				float(w.get("damage", 24.0)),
				int(w.get("mag_size", 36)),
				1.0 / maxf(0.02, float(w.get("fire_interval", 0.105))),
				roundi(float(w.get("armor_bonus", 0.0)) * 100.0),
			],
			11,
			UiKit.COL_TEXT
		)
		wstat.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		wvb.add_child(wstat)

		var wdesc := UiKit.make_label(str(w.get("desc", "")), 11, UiKit.COL_DIM)
		wdesc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		wdesc.size_flags_vertical = Control.SIZE_EXPAND_FILL
		wvb.add_child(wdesc)

		var wbtn := UiKit.make_button("", 12)
		wbtn.name = "WeaponSelect_%s_%s" % [selected_hero_id, wid]
		wbtn.custom_minimum_size = Vector2(0, 36)
		if is_eq:
			wbtn.text = "当前已装备"
			wbtn.disabled = true
		elif w_unlocked:
			wbtn.text = "装备（免费）"
			wbtn.disabled = false
			wbtn.pressed.connect(func():
				if ChroniclesProgress.equip_weapon(selected_hero_id, wid):
					notice_lbl.text = "已免费切换主武器为「%s」！" % str(w.get("name", wid))
					_refresh()
			)
		else:
			var cost: Dictionary = w.get("unlock_cost", {})
			var c_cr := int(cost.get("credits", 0))
			var c_co := int(cost.get("cores", 0))
			wbtn.icon = CostIcon.texture("credits", "cores")
			wbtn.add_theme_constant_override("icon_max_width", 36)
			wbtn.text = ("锻造 · 军需券 %d + 战略核心 %d" % [c_cr, c_co]) if unlocked else ("解锁列传后可锻造 · 军需券 %d + 核心 %d" % [c_cr, c_co])
			wbtn.disabled = not ChroniclesProgress.can_unlock_weapon(selected_hero_id, wid)
			wbtn.pressed.connect(func():
				if ChroniclesProgress.unlock_weapon(selected_hero_id, wid, true):
					notice_lbl.text = "已锻造并装备「%s」！（消耗 军需券 %d + 战略核心 %d）" % [str(w.get("name", wid)), c_cr, c_co]
					_refresh()
			)
		wvb.add_child(wbtn)

	# 下区：4 大武器部件改造（2x2 网格）
	page.add_child(UiKit.make_label("二、武器部件改造（全武器通用 · 军需券 + 战略核心）", 15, Color(0.65, 0.92, 1.0)))
	var mod_grid := GridContainer.new()
	mod_grid.columns = 2
	mod_grid.add_theme_constant_override("h_separation", 12)
	mod_grid.add_theme_constant_override("v_separation", 12)
	page.add_child(mod_grid)

	for m_raw in ChroniclesCatalog.WEAPON_MOD_TRACKS:
		var m: Dictionary = m_raw
		var mid := str(m.get("id", ""))
		var lvl := ChroniclesProgress.weapon_mod_level(selected_hero_id, mid)
		var maxed := lvl >= ChroniclesCatalog.WEAPON_MOD_MAX_LEVEL
		var cost := ChroniclesCatalog.weapon_mod_cost(mid, lvl)
		var mpanel := UiKit.make_panel(Color(0.08, 0.10, 0.14, 0.96), Color(0.95, 0.78, 0.34) if maxed else Color(0.45, 0.62, 0.80))
		mpanel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		mod_grid.add_child(mpanel)
		var mvb := VBoxContainer.new()
		mvb.add_theme_constant_override("separation", 6)
		mpanel.add_child(mvb)

		var title_r := HBoxContainer.new()
		mvb.add_child(title_r)
		var mn := UiKit.make_label(str(m.get("name", mid)), 16, UiKit.COL_GOLD)
		mn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		title_r.add_child(mn)
		title_r.add_child(UiKit.make_label("Lv.%d / %d" % [lvl, ChroniclesCatalog.WEAPON_MOD_MAX_LEVEL], 14, UiKit.COL_OK if maxed else UiKit.COL_TEXT))

		var mdesc := UiKit.make_label(str(m.get("desc", "")), 12, UiKit.COL_DIM)
		mdesc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		mvb.add_child(mdesc)

		var mbtn := UiKit.make_button("", 13)
		mbtn.name = "WeaponMod_%s_%s" % [selected_hero_id, mid]
		mbtn.custom_minimum_size = Vector2(0, 38)
		if maxed:
			mbtn.text = "已满级"
			mbtn.disabled = true
		else:
			var c_cr := int(cost.get("credits", 0))
			var c_co := int(cost.get("cores", 0))
			mbtn.icon = CostIcon.texture("credits", "cores")
			mbtn.add_theme_constant_override("icon_max_width", 38)
			mbtn.text = ("强化 · 军需券 %d + 战略核心 %d" % [c_cr, c_co]) if unlocked else ("解锁列传后可强化 · 军需券 %d + 核心 %d" % [c_cr, c_co])
			mbtn.disabled = not ChroniclesProgress.can_buy_weapon_mod(selected_hero_id, mid)
			mbtn.pressed.connect(func():
				if ChroniclesProgress.buy_weapon_mod(selected_hero_id, mid):
					notice_lbl.text = "武器部件「%s」强化至 Lv.%d！（消耗 军需券 %d + 战略核心 %d）" % [str(m.get("name", mid)), lvl + 1, c_cr, c_co]
					_refresh()
			)
		mvb.add_child(mbtn)

## 页签 4：3D 后花园入驻与凯旋特权管理（彻底独立清晰）
func _build_garden_tab(parent: VBoxContainer, hero: Dictionary) -> void:
	var page := VBoxContainer.new()
	page.name = "HubTabPage_garden"
	page.add_theme_constant_override("separation", 10)
	parent.add_child(page)

	var can_garden := ChroniclesProgress.can_enter_garden(selected_hero_id)
	var in_garden := ChroniclesProgress.is_in_garden(selected_hero_id)
	var g_bonus := ChroniclesProgress.hero_garden_hourly_bonus(selected_hero_id)
	var g_tier := ChroniclesProgress.hero_garden_clear_tier(selected_hero_id)
	var scene_mult := ChroniclesProgress.garden_scene_bonus_mult()
	var effective_cr := float(g_bonus.get("credits", 0.0)) * scene_mult
	var effective_co := float(g_bonus.get("cores", 0.0)) * scene_mult

	var gpanel := UiKit.make_panel(Color(0.07, 0.11, 0.09, 0.96), Color(0.56, 0.82, 0.48))
	page.add_child(gpanel)
	var gvb := VBoxContainer.new()
	gvb.add_theme_constant_override("separation", 8)
	gpanel.add_child(gvb)

	gvb.add_child(UiKit.make_label("3D 后花园入驻状态：%s" % ("已在园中执勤" if in_garden else ("已解锁 · 可立即入驻" if can_garden else "需先解锁英雄列传")), 17, UiKit.COL_OK if in_garden else UiKit.COL_GOLD))
	gvb.add_child(UiKit.make_label("当前产出档位：%s   ·   已购 3D 场景总增幅：×%.2f" % [str(g_tier.get("label", "")), scene_mult], 13, UiKit.COL_TEXT))

	var grow := HBoxContainer.new()
	grow.add_theme_constant_override("separation", 12)
	gvb.add_child(grow)
	grow.add_child(UiKit.make_label("实际每小时产出：", 14, UiKit.COL_TEXT))
	CostIcon.balance_label(grow, "credits", "+%d 军需券/小时" % roundi(effective_cr), 14, UiKit.COL_OK)
	CostIcon.balance_label(grow, "cores", "+%.1f 战略核心/小时" % effective_co, 14, UiKit.COL_GOLD)

	var gbtn_row := HBoxContainer.new()
	gbtn_row.add_theme_constant_override("separation", 10)
	gvb.add_child(gbtn_row)
	var place_btn := UiKit.make_button("撤出后花园" if in_garden else "安排入驻后花园", 15)
	place_btn.name = "HubGardenToggle_" + selected_hero_id
	place_btn.custom_minimum_size = Vector2(220, 42)
	place_btn.disabled = not can_garden
	place_btn.pressed.connect(func():
		ChroniclesProgress.set_in_garden(selected_hero_id, not in_garden)
		notice_lbl.text = "已将「%s」%s后花园！" % [str(hero.get("name", "")), "撤出" if in_garden else "安排入驻"]
		_refresh()
	)
	gbtn_row.add_child(place_btn)

	var go_garden_btn := UiKit.make_button("前往 3D 后花园观赏", 15)
	go_garden_btn.name = "HubGoGardenButton"
	go_garden_btn.custom_minimum_size = Vector2(220, 42)
	go_garden_btn.pressed.connect(func(): get_tree().change_scene_to_file("res://scenes/backyard_garden.tscn"))
	gbtn_row.add_child(go_garden_btn)

	# 凯旋特权与 5 场景联动说明卡
	var perk_panel := UiKit.make_panel(Color(0.08, 0.10, 0.14, 0.94), Color(0.84, 0.66, 0.30))
	page.add_child(perk_panel)
	var pvb := VBoxContainer.new()
	pvb.add_theme_constant_override("separation", 6)
	perk_panel.add_child(pvb)
	pvb.add_child(UiKit.make_label("入驻与通关特权一览", 15, UiKit.COL_GOLD))
	var cleared := ChroniclesProgress.is_hero_cleared(selected_hero_id)
	var mastered := ChroniclesProgress.is_hero_mastered(selected_hero_id)
	pvb.add_child(UiKit.make_label("• [%s] 解锁列传即可入驻 3D 后花园，实时叠加每小时军需券与战略核心产出（×1.0）" % ("已达成" if can_garden else "待解锁"), 12, UiKit.COL_OK if can_garden else UiKit.COL_DIM))
	pvb.add_child(UiKit.make_label("• [%s] 通关列传激活「凯旋荣光 ×1.50」产出、全基地离线挂机上限永久 +2 小时，并在 3D 庭院点亮红星凯旋纪念碑" % ("已达成" if cleared else "未通关"), 12, UiKit.COL_OK if cleared else UiKit.COL_TEXT))
	pvb.add_child(UiKit.make_label("• [%s] 达成 S 级评级或集齐全部 3 件列传物件，进一步升级为「金鳞典藏 ×1.75」超高产出" % ("已达成" if mastered else "待达成"), 12, UiKit.COL_GOLD if mastered else UiKit.COL_TEXT))
	pvb.add_child(UiKit.make_label("• 在 3D 后花园内还可扩购「地下装甲车库 / 战略司令室 / 实弹靶场 / 冰港停机坪」4 大场景，最高再叠加 +57% 全园产出。", 12, Color(0.62, 0.88, 1.0)))
