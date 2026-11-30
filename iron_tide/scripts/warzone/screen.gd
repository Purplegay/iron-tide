extends Control
## 《铁潮：战区指挥》战区大地图主界面（虚构世界 · 卡斯蒂尔走廊）。

const WorldMap = preload("res://scripts/warzone/world_map.gd")
const Rules = preload("res://scripts/warzone/rules.gd")
const MapCanvasScript = preload("res://scripts/warzone/map_canvas.gd")
const CostIcon = preload("res://scripts/ui/resource_cost_icon.gd")
const BattleLoading = preload("res://scripts/ui/battle_loading.gd")

var map_canvas
var right_scroll: ScrollContainer
var right_body: VBoxContainer
var top_bar_host: HBoxContainer
var notice_label: Label
var selected_node: String = "iron_bridge"
var selected_legion_id: String = "legion_1"
var viewing_briefing_in_orders: bool = false
var start_country: String = WorldMap.FACTION_ALLIED

func _ready() -> void:
	Music.set_context("camp")
	set_anchors_preset(Control.PRESET_FULL_RECT)
	Warzone.state_changed.connect(_rebuild)
	_build_shell()
	_rebuild()

func _build_shell() -> void:
	var bg := ColorRect.new()
	bg.color = Color("#08101a")
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)

	var root_col := VBoxContainer.new()
	root_col.set_anchors_preset(Control.PRESET_FULL_RECT)
	root_col.add_theme_constant_override("separation", 6)
	add_child(root_col)

	var top_panel := UiKit.make_panel(Color(0.06, 0.09, 0.14, 0.96), Color(0.28, 0.48, 0.68), 4, 1, 8)
	root_col.add_child(top_panel)
	top_bar_host = HBoxContainer.new()
	top_bar_host.add_theme_constant_override("separation", 14)
	top_panel.add_child(top_bar_host)

	notice_label = UiKit.make_label("", 13, UiKit.COL_GOLD)
	notice_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	notice_label.hide()
	root_col.add_child(notice_label)

	var split := HBoxContainer.new()
	split.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	split.size_flags_vertical = Control.SIZE_EXPAND_FILL
	split.add_theme_constant_override("separation", 8)
	root_col.add_child(split)

	var map_frame := UiKit.make_panel(Color(0.05, 0.08, 0.12, 0.95), Color(0.24, 0.42, 0.60), 6, 1, 4)
	map_frame.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	map_frame.size_flags_vertical = Control.SIZE_EXPAND_FILL
	map_frame.size_flags_stretch_ratio = 1.65
	split.add_child(map_frame)

	map_canvas = MapCanvasScript.new()
	map_canvas.node_clicked.connect(_on_node_clicked)
	map_frame.add_child(map_canvas)

	var side_frame := UiKit.make_panel(Color(0.06, 0.09, 0.13, 0.96), Color(0.32, 0.50, 0.70), 6, 1, 10)
	side_frame.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	side_frame.size_flags_vertical = Control.SIZE_EXPAND_FILL
	side_frame.size_flags_stretch_ratio = 1.0
	side_frame.custom_minimum_size = Vector2(440, 0)
	split.add_child(side_frame)

	right_scroll = ScrollContainer.new()
	right_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	right_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	side_frame.add_child(right_scroll)

	right_body = VBoxContainer.new()
	right_body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right_body.add_theme_constant_override("separation", 10)
	right_scroll.add_child(right_body)

func _show_notice(text: String, warn: bool = false) -> void:
	if not is_instance_valid(notice_label):
		return
	notice_label.text = text
	notice_label.add_theme_color_override("font_color", UiKit.COL_WARN if warn else UiKit.COL_GOLD)
	notice_label.visible = not text.is_empty()

func _clear(node: Node) -> void:
	for c in node.get_children():
		c.queue_free()

func _rebuild() -> void:
	_clear(top_bar_host)
	_clear(right_body)

	var slg_unlocked := GM.is_warzone_slg_unlocked()
	var has_save := slg_unlocked and Warzone.has_active_save()
	var s := Warzone.state

	# 顶部信息栏
	var title := UiKit.make_label("铁潮：战区指挥 · %s" % WorldMap.WORLD_TITLE, 18, UiKit.COL_GOLD)
	top_bar_host.add_child(title)

	if not slg_unlocked:
		var top_lock := preload("res://scripts/ui/lock_badge.gd").make_pill("已锁定")
		top_lock.name = "WarzoneTopLockBadge"
		top_bar_host.add_child(top_lock)
		var locked_spacer := Control.new()
		locked_spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		top_bar_host.add_child(locked_spacer)
		var locked_back := UiKit.make_button("返回主菜单", 13)
		locked_back.pressed.connect(func(): get_tree().change_scene_to_file("res://scenes/main.tscn"))
		top_bar_host.add_child(locked_back)
		map_canvas.set_locked(true)
		map_canvas.set_data({}, "", "")
		_build_locked_panel()
		return

	map_canvas.set_locked(false)

	if has_save:
		var sup := Warzone.supply_info(s)
		var inc := Warzone.income_info(s)
		top_bar_host.add_child(UiKit.make_label("第 %d / %d 回合" % [int(s.turn), int(s.max_turns)], 15, UiKit.COL_ACCENT_2))
		CostIcon.balance_label(top_bar_host, "credits", "资金 %d (+%d)" % [int(s.funds), int(inc.funds)], 14, UiKit.COL_OK)
		CostIcon.balance_label(top_bar_host, "supplies", "补给 %d (+%d)" % [int(s.supply), int(inc.supply)], 14, UiKit.COL_GOLD)
		if not sup.cut_legions.is_empty():
			top_bar_host.add_child(UiKit.make_label("断供警报：%d 支军团！" % sup.cut_legions.size(), 14, UiKit.COL_WARN))
		else:
			top_bar_host.add_child(UiKit.make_label("目标：夺下铁幕司令部并守 1 回合", 13, UiKit.COL_DIM))

	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top_bar_host.add_child(spacer)

	if has_save:
		var restart_btn := UiKit.make_button("重开战区", 13)
		restart_btn.pressed.connect(func():
			Warzone.reset_campaign()
			_show_notice("已重置战区进度，可重新选择阵营开局。"))
		top_bar_host.add_child(restart_btn)

	var back_btn := UiKit.make_button("返回主菜单", 13)
	back_btn.pressed.connect(func(): get_tree().change_scene_to_file("res://scenes/main.tscn"))
	top_bar_host.add_child(back_btn)

	if not has_save:
		map_canvas.set_data({}, "", "")
		_build_start_panel()
		return

	# 确保选中军团仍存在
	var sel_leg := Warzone.get_legion(selected_legion_id, s)
	if sel_leg.is_empty() and not s.player_legions.is_empty():
		selected_legion_id = str(s.player_legions[0].id)

	map_canvas.set_data(s, selected_node, selected_legion_id)

	var phase := str(s.get("phase", "briefing"))
	match phase:
		"briefing":
			_build_briefing_panel(s, false)
		"orders":
			if viewing_briefing_in_orders:
				_build_briefing_panel(s, true)
			else:
				_build_orders_panel(s)
		"engagements":
			_build_engagements_panel(s)
		"battle":
			_build_pending_battle_panel(s)
		"victory", "defeat":
			_build_finish_panel(s)

func _build_locked_panel() -> void:
	var heading := _wrap_label("「战区指挥」暂未开放", 20, UiKit.COL_WARN)
	heading.name = "WarzoneLockedHeading"
	right_body.add_child(heading)
	right_body.add_child(_wrap_label("该模式仍在制作与调优中，敬请期待。", 14, UiKit.COL_TEXT))
	right_body.add_child(UiKit.divider())
	var go_menu := UiKit.make_button("返回主菜单", 15)
	go_menu.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	go_menu.pressed.connect(func(): get_tree().change_scene_to_file("res://scenes/main.tscn"))
	right_body.add_child(go_menu)

func _build_start_panel() -> void:
	right_body.add_child(_wrap_label("虚构战区单机 SLG · 首版沙盘", 20, UiKit.COL_GOLD))
	right_body.add_child(_wrap_label(WorldMap.WORLD_SUBTITLE, 14, UiKit.COL_TEXT))
	right_body.add_child(UiKit.divider())
	right_body.add_child(_wrap_label(
		"核心规则：\n• 12 节点虚构大陆，含北线铁路走廊与南线矿谷绕行路线。\n• 指挥 2 支独立军团，仅管理「资金」与「补给」两项资源。\n• 关键交战可进入红警式即时战斗（RTS），小交火可事前看预估自动结算。\n• 战后回到同一张大地图：领地、断桥、补给线、幸存部队残血与老兵等级跨战保留。\n• 断供不直接掉血，但会锁死前线整补与补员；主动撤退不等于战役失败。",
		13, UiKit.COL_DIM))
	right_body.add_child(UiKit.divider())
	right_body.add_child(_wrap_label("选择北陆联军装备编制：", 15, UiKit.COL_ACCENT_2))

	var pick_row := HBoxContainer.new()
	pick_row.add_theme_constant_override("separation", 10)
	right_body.add_child(pick_row)
	for entry in [[WorldMap.FACTION_ALLIED, "盟军编制（灰熊 / 多功能车 / 光棱）"], [WorldMap.FACTION_SOVIET, "苏军编制（犀牛 / 履带车 / 天启）"]]:
		var btn := UiKit.make_button(str(entry[1]), 14)
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		btn.toggle_mode = true
		btn.button_pressed = start_country == str(entry[0])
		btn.pressed.connect(func():
			start_country = str(entry[0])
			_rebuild())
		pick_row.add_child(btn)

	var launch := UiKit.make_button("开启卡斯蒂尔走廊战区 · 免费", 17)
	launch.custom_minimum_size = Vector2(0, 48)
	launch.pressed.connect(func():
		if Warzone.start_new(start_country):
			selected_legion_id = "legion_1"
			selected_node = "iron_bridge"
			viewing_briefing_in_orders = false
			_show_notice("战区已部署！请先阅览第 1 回合战报。")
		else:
			_show_notice(Warzone.error, true))
	right_body.add_child(launch)

func _build_briefing_panel(s: Dictionary, inside_orders: bool) -> void:
	right_body.add_child(_wrap_label("第 %d 回合 · 战区战报" % int(s.turn), 20, UiKit.COL_GOLD))
	var sup := Warzone.supply_info(s)
	if not sup.cut_legions.is_empty():
		var alert_box := UiKit.make_panel(Color("#3a1519"), Color("#ff5b5b"), 6, 2, 10)
		right_body.add_child(alert_box)
		var alert_col := VBoxContainer.new()
		alert_col.add_theme_constant_override("separation", 4)
		alert_box.add_child(alert_col)
		alert_col.add_child(_wrap_label("紧急后勤告警：补给线被切断！", 15, Color("#ff8a8a")))
		for lid: String in sup.cut_legions:
			var leg := Warzone.get_legion(lid, s)
			alert_col.add_child(_wrap_label("• %s（%s）：%s" % [str(leg.name), WorldMap.node_name(str(leg.node)), str(sup.reasons.get(str(leg.node), "补给中断"))], 13, Color("#ffe3b5")))

	for row: Dictionary in s.get("reports", []):
		var kind := str(row.get("kind", "event"))
		var col := UiKit.COL_TEXT
		if kind == "supply_cut":
			col = Color("#ff8a8a")
		elif kind == "threat":
			col = Color("#ffd46b")
		elif kind == "intel":
			col = Color("#9ad5ff") if str(row.text).contains("确认情报") else UiKit.COL_DIM
		right_body.add_child(_wrap_label("• " + str(row.text), 13, col))

	right_body.add_child(UiKit.divider())
	var go_btn := UiKit.make_button("返回命令部署" if inside_orders else "确认战报 · 进入下达命令", 16)
	go_btn.custom_minimum_size = Vector2(0, 44)
	go_btn.pressed.connect(func():
		viewing_briefing_in_orders = false
		if str(Warzone.state.get("phase", "")) == "briefing":
			Warzone.acknowledge_briefing()
		else:
			_rebuild())
	right_body.add_child(go_btn)

func _build_orders_panel(s: Dictionary) -> void:
	var sup := Warzone.supply_info(s)
	var top_row := HBoxContainer.new()
	top_row.add_theme_constant_override("separation", 8)
	right_body.add_child(top_row)
	top_row.add_child(_wrap_label("第 %d 回合 · 军团部署" % int(s.turn), 18, UiKit.COL_GOLD))
	var rep_btn := UiKit.make_button("查看战报", 13)
	rep_btn.pressed.connect(func():
		viewing_briefing_in_orders = true
		_rebuild())
	top_row.add_child(rep_btn)

	# 1) 选中节点情报卡
	var ndef := WorldMap.node(selected_node)
	if not ndef.is_empty():
		var ns: Dictionary = s.nodes.get(selected_node, {})
		var owner := str(ns.get("owner", "enemy"))
		var n_sup := str(sup.status.get(selected_node, "cut"))
		var card := UiKit.make_panel(Color(0.08, 0.12, 0.18, 0.92), Color("#5db8ff") if owner == "ally" else Color("#d96565"), 6, 1, 8)
		right_body.add_child(card)
		var cc := VBoxContainer.new()
		cc.add_theme_constant_override("separation", 3)
		card.add_child(cc)
		var sup_txt := "铁路连通" if n_sup == "rail" else ("公路连通" if n_sup == "road" else "补给切断")
		cc.add_child(_wrap_label("%s · %s（%s）" % [str(ndef.name), str(WorldMap.NODE_KINDS[str(ndef.kind)].label), "我方控制" if owner == "ally" else "敌方控制"], 15, UiKit.COL_ACCENT_2))
		cc.add_child(_wrap_label("产出：资金 +%d / 回合 · 补给 +%d / 回合 · 后勤：%s%s" % [
			int(ndef.funds), int(ndef.supply),
			sup_txt if owner == "ally" else "敌控区",
			" · 【断桥】" if bool(ns.get("bridge_broken", false)) else ""
		], 12, UiKit.COL_WARN if (owner == "ally" and n_sup == "cut") or bool(ns.get("bridge_broken", false)) else UiKit.COL_TEXT))
		cc.add_child(_wrap_label(str(ndef.desc), 12, UiKit.COL_DIM))

	# 2) 军团选择标签
	var leg_tabs := HBoxContainer.new()
	leg_tabs.add_theme_constant_override("separation", 8)
	right_body.add_child(leg_tabs)
	for leg: Dictionary in s.player_legions:
		var lid := str(leg.id)
		var l_sup := str(sup.status.get(str(leg.node), "cut"))
		var order_tag := _order_short_label(leg.get("order", {}))
		var b := UiKit.make_button("%s (%d编队)\n%s%s" % [
			str(leg.name), leg.units.size(), order_tag,
			" · 断供!" if l_sup == "cut" else ""
		], 13)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.toggle_mode = true
		b.button_pressed = lid == selected_legion_id
		b.pressed.connect(func():
			selected_legion_id = lid
			selected_node = str(leg.node)
			_rebuild())
		leg_tabs.add_child(b)

	# 3) 当前选中军团详情与命令
	var legion := Warzone.get_legion(selected_legion_id, s)
	if not legion.is_empty():
		var cur_node := str(legion.node)
		var cur_sup := str(sup.status.get(cur_node, "cut"))
		var is_cut := cur_sup == "cut"
		var avg_hp := int(round(Rules.average_hp(legion.units) * 100.0))

		var info_col := VBoxContainer.new()
		info_col.add_theme_constant_override("separation", 4)
		right_body.add_child(info_col)
		info_col.add_child(_wrap_label("%s · 驻地：%s · 平均耐久 %d%% · 当前计划：%s" % [
			str(legion.name), WorldMap.node_name(cur_node), avg_hp, _order_long_label(legion.get("order", {}))
		], 14, UiKit.COL_WARN if is_cut else UiKit.COL_TEXT))
		if is_cut:
			info_col.add_child(_wrap_label("【断供中】%s。不可整补或招募，可强行突围、等待解围或执行战术撤离！" % str(sup.reasons.get(cur_node, "后勤中断")), 12, Color("#ff8a8a")))

		# 真实部队编制列表（带残血与老兵星级）
		var roster_box := VBoxContainer.new()
		roster_box.add_theme_constant_override("separation", 2)
		right_body.add_child(roster_box)
		for u: Dictionary in legion.units:
			var stars := "★★" if int(u.rank) >= 2 else ("★" if int(u.rank) == 1 else "")
			var hp_pct := int(round(float(u.hp) * 100.0))
			var col := UiKit.COL_OK if hp_pct >= 75 else (UiKit.COL_GOLD if hp_pct >= 45 else UiKit.COL_WARN)
			roster_box.add_child(_wrap_label("  • %s %s  耐久 %d%%" % [WorldMap.unit_name(str(u.id)), stars, hp_pct], 12, col))
		if legion.units.is_empty():
			roster_box.add_child(_wrap_label("  （该军团已全员阵亡）", 12, UiKit.COL_WARN))

		right_body.add_child(UiKit.divider())
		right_body.add_child(_wrap_label("主要行动（每军团每回合 1 项；也可直接右键地图相邻节点推进）：", 13, UiKit.COL_ACCENT_2))

		# 相邻可推进按钮
		var adv_grid := GridContainer.new()
		adv_grid.columns = 2
		adv_grid.add_theme_constant_override("h_separation", 6)
		adv_grid.add_theme_constant_override("v_separation", 6)
		right_body.add_child(adv_grid)
		for nb: String in WorldMap.neighbors(cur_node):
			var chk := Warzone.can_order_advance(selected_legion_id, nb)
			var is_enemy := str(s.nodes[nb].owner) == "enemy"
			var label := ("强渡夺桥：" if bool(chk.get("bridge_assault", false)) else ("进攻：" if is_enemy else "推进：")) + WorldMap.node_name(nb) + " · 免费"
			var b := UiKit.make_button(label, 12)
			b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			b.disabled = not chk.ok
			if not chk.ok:
				b.tooltip_text = str(chk.reason)
			b.pressed.connect(func():
				if Warzone.set_order(selected_legion_id, "advance", nb):
					_show_notice("已命令 %s 向 %s 行动。" % [str(legion.name), WorldMap.node_name(nb)])
				else:
					_show_notice(Warzone.error, true))
			adv_grid.add_child(b)

		# 驻防 / 侦察 / 整补 / 撤离 / 抢修桥梁
		var act_grid := GridContainer.new()
		act_grid.columns = 2
		act_grid.add_theme_constant_override("h_separation", 6)
		act_grid.add_theme_constant_override("v_separation", 6)
		right_body.add_child(act_grid)

		var fort_btn := UiKit.make_button("驻防固守 · 免费", 12)
		fort_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		fort_btn.pressed.connect(func():
			Warzone.set_order(selected_legion_id, "fortify")
			_show_notice("%s 将构筑阵地固守。" % str(legion.name)))
		act_grid.add_child(fort_btn)

		var recon_btn := UiKit.make_button("侦察两跳情报 · 免费", 12)
		recon_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		recon_btn.pressed.connect(func():
			Warzone.set_order(selected_legion_id, "recon")
			_show_notice("%s 将在周边展开侦察，确认敌军动向。" % str(legion.name)))
		act_grid.add_child(recon_btn)

		var quote := Rules.repair_quote(legion.units, cur_sup)
		var res_text := "整补受损（资金 %d + 补给 %d）" % [int(quote.funds), int(quote.supply)] if int(quote.funds) > 0 else "整补（全员满血）"
		var res_btn := UiKit.make_button(res_text, 12)
		res_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		if int(quote.funds) > 0:
			res_btn.icon = CostIcon.texture("credits", "supplies")
		res_btn.disabled = is_cut or int(quote.funds) == 0 or int(s.funds) < int(quote.funds) or int(s.supply) < int(quote.supply)
		if is_cut:
			res_btn.tooltip_text = "补给线已切断，无法整补！"
		res_btn.pressed.connect(func():
			if Warzone.set_order(selected_legion_id, "resupply"):
				_show_notice("%s 已排入整补计划。" % str(legion.name))
			else:
				_show_notice(Warzone.error, true))
		act_grid.add_child(res_btn)

		var evac_dest := Warzone.evacuation_destination(selected_legion_id, s)
		var evac_btn := UiKit.make_button("战术撤离 → %s · 免费" % WorldMap.node_name(evac_dest), 12)
		evac_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		evac_btn.disabled = cur_node == "west_hq" or legion.units.is_empty()
		if is_cut:
			evac_btn.add_theme_color_override("font_color", UiKit.COL_GOLD)
		evac_btn.pressed.connect(func():
			if Warzone.set_order(selected_legion_id, "evacuate", evac_dest):
				_show_notice("%s 计划战术撤离至 %s（可进 RTS 撤离战保全老兵）。" % [str(legion.name), WorldMap.node_name(evac_dest)])
			else:
				_show_notice(Warzone.error, true))
		act_grid.add_child(evac_btn)

		var bridge_id := Warzone.repairable_bridge_for(selected_legion_id)
		if not bridge_id.is_empty():
			var bdef := WorldMap.node(bridge_id)
			var rf := int(bdef.get("repair_funds", 240))
			var rs := int(bdef.get("repair_supply", 25))
			var rep_b := UiKit.make_button("抢修断桥 %s（资金 %d + 补给 %d）" % [WorldMap.node_name(bridge_id), rf, rs], 13)
			rep_b.icon = CostIcon.texture("credits", "supplies")
			rep_b.disabled = int(s.funds) < rf or int(s.supply) < rs
			rep_b.pressed.connect(func():
				if Warzone.set_order(selected_legion_id, "repair_bridge", bridge_id):
					_show_notice("%s 将抢修 %s，恢复补给通道！" % [str(legion.name), WorldMap.node_name(bridge_id)])
				else:
					_show_notice(Warzone.error, true))
			right_body.add_child(rep_b)

		# 招募补员区（展示资源图标、名称和数量；断供锁死）
		right_body.add_child(UiKit.divider())
		right_body.add_child(_wrap_label("补员招募（%s）：" % ("断供锁死" if is_cut else ("铁路 85 折 + 重装可用" if cur_sup == "rail" else "公路常规补员")), 13, UiKit.COL_WARN if is_cut else UiKit.COL_ACCENT_2))
		var rec_grid := GridContainer.new()
		rec_grid.columns = 2
		rec_grid.add_theme_constant_override("h_separation", 6)
		rec_grid.add_theme_constant_override("v_separation", 6)
		right_body.add_child(rec_grid)
		for spec: Dictionary in WorldMap.recruit_list(str(s.country)):
			var uid := str(spec.id)
			var f_cost := int(round(float(spec.funds) * 0.85)) if cur_sup == "rail" else int(spec.funds)
			var s_cost := int(spec.supply)
			var rb := UiKit.make_button("%s\n资金 %d + 补给 %d" % [WorldMap.unit_name(uid), f_cost, s_cost], 11)
			rb.icon = CostIcon.texture("credits", "supplies")
			rb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			var rail_blocked := bool(spec.get("rail_only", false)) and cur_sup != "rail"
			rb.disabled = is_cut or rail_blocked or legion.units.size() >= 10 or int(s.funds) < f_cost or int(s.supply) < s_cost
			if is_cut:
				rb.tooltip_text = "补给线已切断，无法招募"
			elif rail_blocked:
				rb.tooltip_text = "需在铁路连通节点招募重装单位"
			rb.pressed.connect(func():
				if Warzone.recruit_unit(selected_legion_id, uid):
					_show_notice("已为 %s 招募 1 编队 %s。" % [str(legion.name), WorldMap.unit_name(uid)])
				else:
					_show_notice(Warzone.error, true))
			rec_grid.add_child(rb)

	right_body.add_child(UiKit.divider())
	var commit_btn := UiKit.make_button("执行本回合命令 · 推进战局", 16)
	commit_btn.custom_minimum_size = Vector2(0, 48)
	commit_btn.add_theme_color_override("font_color", UiKit.COL_GOLD)
	commit_btn.pressed.connect(func():
		if Warzone.commit_orders():
			_show_notice("本回合命令已执行。")
		else:
			_show_notice(Warzone.error, true))
	right_body.add_child(commit_btn)

func _build_engagements_panel(s: Dictionary) -> void:
	right_body.add_child(_wrap_label("第 %d 回合 · 解决交战" % int(s.turn), 20, UiKit.COL_GOLD))
	right_body.add_child(_wrap_label("关键交战推荐进入 RTS 亲自指挥降低战损；小交火可先看预估再自动结算。", 13, UiKit.COL_DIM))

	for eng: Dictionary in s.get("engagements", []):
		var resolved := bool(eng.get("resolved", false))
		var panel := UiKit.make_panel(Color(0.08, 0.11, 0.16, 0.96), UiKit.COL_OK if resolved else UiKit.COL_GOLD, 6, 2, 10)
		right_body.add_child(panel)
		var col := VBoxContainer.new()
		col.add_theme_constant_override("separation", 6)
		panel.add_child(col)

		var leg := Warzone.get_legion(str(eng.legion_id), s)
		col.add_child(_wrap_label(str(eng.title), 16, UiKit.COL_GOLD if not resolved else UiKit.COL_OK))
		col.add_child(_wrap_label("我方：%s（%d 编队 · 平均耐久 %d%%） · 补给：%s" % [
			str(leg.get("name", "")), leg.get("units", []).size(),
			int(round(Rules.average_hp(leg.get("units", [])) * 100.0)),
			"断供（禁止前线生产）" if str(eng.supply_status) == "cut" else ("铁路直通" if str(eng.supply_status) == "rail" else "公路连通")
		], 12, UiKit.COL_WARN if str(eng.supply_status) == "cut" else UiKit.COL_TEXT))

		if resolved:
			col.add_child(_wrap_label("已结算：" + str(eng.summary), 13, UiKit.COL_OK))
		else:
			var prev := Rules.preview_auto_resolve(s, eng)
			col.add_child(_wrap_label("自动结算预估：胜率约 %d%%\n• 我方预计：%s\n• 敌方预计：%s\n• 撤退风险：%s" % [
				int(prev.win_chance), str(prev.player_loss_text), str(prev.enemy_loss_text), str(prev.retreat_risk)
			], 12, Color("#cfe4f7")))

			var row := HBoxContainer.new()
			row.add_theme_constant_override("separation", 8)
			col.add_child(row)
			var eid := str(eng.id)
			var rts_btn := UiKit.make_button("亲自指挥（进入 RTS）", 14)
			rts_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			rts_btn.add_theme_color_override("font_color", UiKit.COL_GOLD)
			rts_btn.pressed.connect(func():
				if Warzone.launch_rts_battle(eid):
					BattleLoading.open(get_tree())
				else:
					_show_notice(Warzone.error, true))
			row.add_child(rts_btn)

			var auto_btn := UiKit.make_button("自动结算", 14)
			auto_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			auto_btn.pressed.connect(func():
				if Warzone.resolve_auto(eid):
					_show_notice("交战已自动结算，战损已回写大地图。")
				else:
					_show_notice(Warzone.error, true))
			row.add_child(auto_btn)

func _build_pending_battle_panel(s: Dictionary) -> void:
	right_body.add_child(_wrap_label("存在尚未结算的战区 RTS 交战", 18, UiKit.COL_GOLD))
	var eid := str(s.get("pending_battle_id", ""))
	var cont := UiKit.make_button("继续进入 RTS 战斗", 16)
	cont.pressed.connect(func():
		if Warzone.prepare_battle_request(eid):
			BattleLoading.open(get_tree())
		else:
			_show_notice(Warzone.error, true))
	right_body.add_child(cont)

	var fallback := UiKit.make_button("改用自动结算该场交战", 14)
	fallback.pressed.connect(func():
		var next := Warzone.state.duplicate(true)
		next.phase = "engagements"
		if Warzone.commit(next):
			Warzone.resolve_auto(eid))
	right_body.add_child(fallback)

func _build_finish_panel(s: Dictionary) -> void:
	var win := str(s.phase) == "victory"
	right_body.add_child(_wrap_label("战区战役胜利！" if win else "战区战役失利", 26, UiKit.COL_OK if win else UiKit.COL_WARN))
	right_body.add_child(_wrap_label("历时 %d / %d 回合 · 剩余资金 %d · 剩余补给 %d" % [int(s.turn), int(s.max_turns), int(s.funds), int(s.supply)], 14, UiKit.COL_TEXT))
	right_body.add_child(UiKit.divider())
	for row: Dictionary in s.get("reports", []):
		if str(row.get("kind", "")) == "event":
			right_body.add_child(_wrap_label("• " + str(row.text), 13, UiKit.COL_TEXT))
	var again := UiKit.make_button("开启新的卡斯蒂尔走廊战区 · 免费", 16)
	again.custom_minimum_size = Vector2(0, 46)
	again.pressed.connect(func(): Warzone.reset_campaign())
	right_body.add_child(again)

func _on_node_clicked(node_id: String, right_button: bool) -> void:
	if not GM.is_warzone_slg_unlocked():
		return
	selected_node = node_id
	if not Warzone.has_active_save():
		return
	var s := Warzone.state
	# 若点击了我方军团所在节点，自动切换选中该军团
	if not right_button:
		for leg: Dictionary in s.player_legions:
			if str(leg.node) == node_id and not leg.units.is_empty():
				selected_legion_id = str(leg.id)
				break
	elif str(s.phase) in ["orders", "briefing"]:
		# 右键快捷向相邻节点下达推进命令
		if Warzone.set_order(selected_legion_id, "advance", node_id):
			_show_notice("已快捷命令选中军团推进至 %s。" % WorldMap.node_name(node_id))
			return
		else:
			_show_notice(Warzone.error, true)
	_rebuild()

func _order_short_label(order: Dictionary) -> String:
	match str(order.get("kind", "")):
		"advance": return "→" + WorldMap.node_name(str(order.get("target", "")))
		"fortify": return "驻防"
		"recon": return "侦察"
		"resupply": return "整补"
		"repair_bridge": return "修桥"
		"evacuate": return "撤离"
	return "待命(默认驻防)"

func _order_long_label(order: Dictionary) -> String:
	match str(order.get("kind", "")):
		"advance": return ("强渡夺桥：" if bool(order.get("bridge_assault", false)) else "推进：") + WorldMap.node_name(str(order.get("target", "")))
		"fortify": return "原地驻防固守"
		"recon": return "周边两跳侦察"
		"resupply": return "原地整补（资金 %d + 补给 %d）" % [int(order.get("funds", 0)), int(order.get("supply", 0))]
		"repair_bridge": return "抢修断桥 %s" % WorldMap.node_name(str(order.get("target", "")))
		"evacuate": return "战术撤离 → %s" % WorldMap.node_name(str(order.get("target", "")))
	return "待命（未指派时默认原地驻防）"

func _wrap_label(text: String, font_size: int, color: Color) -> Label:
	var lbl := UiKit.make_label(text, font_size, color)
	lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return lbl
