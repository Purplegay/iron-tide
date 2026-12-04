extends RefCounted

const BRANCHES := {"army":"军团调度", "supply":"前线后勤", "intel":"战场情报", "factory":"野战生产", "bargain":"折扣采购"}
const SUPPLY_BONUSES := {1:50, 2:10, 4:50, 6:10, 7:300, 8:30, 9:30}
const NODES := {
	"bargain":["一键锁定打折商品","一键购买打折商品"],
	"army":["第一批等待时间缩短10%","增援移速提高1%","第二批等待时间缩短10%","增援生命提高1%","第三批等待时间缩短10%","增援移速再提高1%","第一批等待缩短12%（原为10%）","增援生命再提高1%","第二批等待缩短12%（原为10%）","第三批等待缩短12%（原为10%）"],
	"supply":["出征时额外获得%d补给"%SUPPLY_BONUSES[1],"每场胜利额外获得%d补给"%SUPPLY_BONUSES[2],"商店增加一个货位","出征时再多获得%d补给"%SUPPLY_BONUSES[4],"每个营地多一次免费刷新","每场胜利再多获得%d补给"%SUPPLY_BONUSES[6],"本轮首胜额外获得%d补给"%SUPPLY_BONUSES[7],"出征时再多获得%d补给"%SUPPLY_BONUSES[8],"进入本轮第一个营地时获得%d补给"%SUPPLY_BONUSES[9],"本轮第一个营地再多一次免费刷新"],
	"intel":["预览任务敌军","视野提高1%，并在路线和战场上标出百合子的初遇雨棚","显示首批敌军数量","显示首批抵达时间","预览第二批敌军","视野再提高1%","显示第二批数量","显示第二批抵达时间","标记精英战术","两批敌军并列比较"],
	"factory":["载具生产时间缩短1%","步兵生产费用降低1%","首辆载具生产时间缩短20%","载具生产再快1%","首单步兵生产时间缩短20%","步兵生产时间缩短1%","首架飞机生产时间缩短15%","舰船生产时间缩短1%","飞机生产时间缩短1%","首艘舰船生产时间缩短15%"]}
const COST := [100,200,300,400,500,600,700,800,900,1000]
const Upgrade = preload("res://scripts/ui/progression_upgrade.gd")
const Style = preload("res://scripts/expedition/ui_style.gd")
const RouteWidgets = preload("res://scripts/expedition/research_route_widgets.gd")
const TechFX = preload("res://scripts/ui/tech_tree_fx.gd")
const BRANCH_META := {
	"army": {"color": "#38bdf8", "en": "ARMY DISPATCH", "keys": [0, 2, 4, 6, 8, 9]},
	"supply": {"color": "#fbbf24", "en": "FRONT LOGISTICS", "keys": [2, 4, 6, 9]},
	"intel": {"color": "#c084fc", "en": "BATTLEFIELD INTEL", "keys": [0, 1, 4, 8, 9]},
	"factory": {"color": "#fb923c", "en": "FIELD FACTORY", "keys": [2, 4, 6, 9]},
	"bargain": {"color": "#4ade80", "en": "DISCOUNT BARGAIN", "keys": [0, 1]},
}

static func rank(run:Dictionary, branch:String) -> int:
	return clampi(int(run.get("research",{}).get(branch,0)),0,10)

static func current_level(branch: String) -> int:
	return int(MetaProgress.academy.get("expedition_research", {}).get(branch, 0))

static func can_buy(branch: String, index: int) -> bool:
	return NODES.has(branch) and index >= 0 and index < NODES[branch].size() and index == current_level(branch) and MetaProgress.balance("cores") >= COST[index]

static func mark_entry(button: Button) -> void:
	for branch: String in BRANCHES:
		if can_buy(branch, current_level(branch)):
			Upgrade.mark(button, true)
			return
	Upgrade.mark(button, false)

static func watch_changes(control: Control, refresh: Callable) -> void:
	refresh.call()
	# Godot compares bound static methods by target and method, ignoring their arguments.
	var on_change := func(): refresh.call()
	Events.meta_changed.connect(on_change)
	control.tree_exiting.connect(Events.meta_changed.disconnect.bind(on_change), CONNECT_ONE_SHOT)

static func watch_entry(button: Button) -> void:
	watch_changes(button, mark_entry.bind(button))

static func buy(branch:String, expected:int) -> bool:
	if not can_buy(branch, expected): return false
	var meta = MetaProgress
	var old := MetaProgress.academy.duplicate(true)
	var levels:Dictionary = meta.academy.get("expedition_research",{}).duplicate()
	var cores := MetaProgress.balance("cores")
	levels[branch] = expected+1
	meta.academy.expedition_research = levels
	meta.currency.cores = cores-COST[expected]
	if not meta.save():
		meta.currency.cores=cores
		meta.academy=old
		return false
	Events.meta_changed.emit()
	return true

static func open(screen) -> void:
	for old in screen.get_children():
		if old.has_meta("expedition_research_modal"):
			screen.remove_child(old)
			old.queue_free()
	var modal := Style.ModalOverlay.new()
	modal.setup("远征司令部 · 永久研究", "关闭 ✕")
	screen.add_child(modal)
	watch_changes(modal.body_container, populate.bind(modal.body_container))

## 纯矢量 4px 纤细进度槽（替代传统 ProgressBar）
class ResearchMiniGauge extends Control:
	var ratio: float = 0.0
	var fill_color: Color = Color("#fbbf24")

	func _init(r: float, col: Color) -> void:
		ratio = clampf(r, 0.0, 1.0)
		fill_color = col
		custom_minimum_size = Vector2(40, 5)
		size_flags_horizontal = Control.SIZE_EXPAND_FILL
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		if size.x <= 4.0:
			return
		var h := 3.5
		var y := (size.y - h) * 0.5
		draw_rect(Rect2(Vector2(0.0, y), Vector2(size.x, h)), Color(0.07, 0.12, 0.19, 0.92), true)
		var fw := size.x * ratio
		if fw > 1.0:
			draw_rect(Rect2(Vector2(0.0, y), Vector2(fw, h)), fill_color, true)

static func _enhance_ancestor_scroll(node: Node) -> void:
	if node == null or not is_instance_valid(node):
		return
	var p := node.get_parent()
	while p != null:
		if p is ScrollContainer:
			TechFX.enhance_scroll(p as ScrollContainer, Color("#fbbf24"), 96.0)
			return
		p = p.get_parent()


static func _branch_summary(branch: String, lv: int) -> String:
	match branch:
		"army":
			if lv <= 0:
				return "未研究 · 缩短 1/2/3 批增援等待并增强移速生命"
			var b1 := 12 if lv >= 7 else (10 if lv >= 1 else 0)
			var b2 := 12 if lv >= 9 else (10 if lv >= 3 else 0)
			var b3 := 12 if lv >= 10 else (10 if lv >= 5 else 0)
			var spd := int(lv >= 2) + int(lv >= 6)
			var hp := int(lv >= 4) + int(lv >= 8)
			return "等待 -%d%%/-%d%%/-%d%% · 移速+%d%% 生命+%d%%" % [b1, b2, b3, spd, hp]
		"supply":
			if lv <= 0:
				return "未研究 · 强化出征与胜场补给、商店货位与免费刷新"
			var fake_run := {"research": {"supply": lv}, "history": []}
			var open_s := opening_supplies(fake_run)
			var win_s := SUPPLY_BONUSES[2] * int(lv >= 2) + SUPPLY_BONUSES[6] * int(lv >= 6)
			var slots := int(lv >= 3)
			var ref := int(lv >= 5) + int(lv >= 10)
			var extra := " · 首胜+300" if lv >= 7 else ""
			return "出征+%d · 胜+%d · +%d货位 · +%d刷新%s" % [open_s, win_s, slots, ref, extra]
		"intel":
			if lv <= 0:
				return "未研究 · 全息预览敌军波次、抵达时间与百合子雨棚"
			var parts := PackedStringArray()
			if lv >= 5:
				parts.append("两批并列" if lv >= 10 else "两批预览")
			elif lv >= 1:
				parts.append("首批预览")
			if lv >= 2:
				parts.append("视野+%d%%·雨棚" % (2 if lv >= 6 else 1))
			if lv >= 9:
				parts.append("精英战术")
			return " · ".join(parts)
		"factory":
			if lv <= 0:
				return "未研究 · 缩短载具/步兵/空/海首造与常驻产时"
			var v_spd := int(lv >= 1) + int(lv >= 4)
			var firsts := PackedStringArray()
			if lv >= 3:
				firsts.append("首车-20%")
			if lv >= 5:
				firsts.append("首步-20%")
			if lv >= 7:
				firsts.append("首空-15%")
			if lv >= 10:
				firsts.append("首舰-15%")
			var tail := (" · " + "/".join(firsts)) if not firsts.is_empty() else ""
			return "载具-%d%% 步兵费-%d%%%s" % [v_spd, int(lv >= 2), tail]
		_:
			if lv >= 2:
				return "已满级 · 一键锁定 + 一键购买打折商品"
			if lv == 1:
				return "已解锁一键锁定 · 下级解锁一键购买"
			return "营地商店一键锁定 / 购买打折货品"


static func populate(box: VBoxContainer) -> void:
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	box.add_theme_constant_override("separation", 10)
	for child in box.get_children():
		box.remove_child(child)
		child.queue_free()
	_enhance_ancestor_scroll(box)

	var cores := floori(MetaProgress.balance("cores"))
	var cost_tex: Texture2D = preload("res://scripts/ui/resource_cost_icon.gd").texture("cores")
	var total_done := 0
	var total_all := 0
	for b_id: String in BRANCHES:
		total_done += current_level(b_id)
		total_all += NODES[b_id].size()

	# ==================== 1. 顶部全息征程总览横幅（零 ProgressBar） ====================
	var head_panel := Style.make_surface(Color("#081320"), Color("#2a4d6f"), 8, 12, 10, 2)
	head_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	box.add_child(head_panel)
	var head_vb := VBoxContainer.new()
	head_vb.add_theme_constant_override("separation", 6)
	head_panel.add_child(head_vb)

	var head_top := HBoxContainer.new()
	head_top.add_theme_constant_override("separation", 12)
	head_vb.add_child(head_top)

	var title_vb := VBoxContainer.new()
	title_vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title_vb.add_theme_constant_override("separation", 2)
	head_top.add_child(title_vb)
	title_vb.add_child(UiKit.make_label("远征全息征程推进图 · 42 节点全景总览", 18, Color("#e0f2fe")))
	var sub_lbl := UiKit.make_label("点击发光前沿节点消耗战略核心研究，下次出征自动生效 · ★ 标识关键机制质变里程碑", 12, Color("#8aa9c5"))
	sub_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	title_vb.add_child(sub_lbl)

	# 战略核心余额胶囊
	var wallet_pill := Style.make_surface(Color("#1b170c"), Color("#ca8a04"), 6, 10, 6, 1)
	wallet_pill.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	head_top.add_child(wallet_pill)
	var wallet_hb := HBoxContainer.new()
	wallet_hb.add_theme_constant_override("separation", 6)
	wallet_pill.add_child(wallet_hb)
	var badge := TextureRect.new()
	badge.texture = cost_tex
	badge.custom_minimum_size = Vector2(20, 20)
	badge.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	badge.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	badge.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	wallet_hb.add_child(badge)
	wallet_hb.add_child(UiKit.make_label("可用战略核心 %d" % cores, 15, Style.GOLD))

	# 纯矢量总推进度条
	var prog_pill := Style.make_surface(Color("#0a1827"), Color("#244769"), 6, 10, 6, 1)
	prog_pill.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	head_top.add_child(prog_pill)
	var prog_hb := HBoxContainer.new()
	prog_hb.add_theme_constant_override("separation", 8)
	prog_pill.add_child(prog_hb)
	prog_hb.add_child(UiKit.make_label("总推进", 12, Color("#9fb7ce")))
	var gauge := RouteWidgets.VectorGaugeBar.new()
	gauge.custom_minimum_size = Vector2(128, 10)
	gauge.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	gauge.ratio = float(total_done) / float(maxi(1, total_all))
	gauge.accent = Color("#4ade80") if total_done >= total_all else Color("#fbbf24")
	prog_hb.add_child(gauge)
	prog_hb.add_child(UiKit.make_label("%d / %d" % [total_done, total_all], 13, Color("#fde047")))

	# 底部悬浮详情预览标签引用（供轨道节点 hover 动态更新，不增加多余 Button）
	var hover_title := UiKit.make_label("", 15, Color.WHITE)
	hover_title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var hover_detail := UiKit.make_label("", 12, Color("#b8cfe5"))
	hover_detail.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var default_focus_branch := "supply"
	var default_focus_idx := mini(current_level("supply"), NODES["supply"].size() - 1)
	for fb: String in ["army", "supply", "intel", "factory", "bargain"]:
		var clv := current_level(fb)
		if clv < NODES[fb].size() and can_buy(fb, clv):
			default_focus_branch = fb
			default_focus_idx = clv
			break

	var set_focus_preview := func(b_id: String, idx: int) -> void:
		var lv := current_level(b_id)
		var is_done := idx < lv
		var is_next := idx == lv
		var ok := can_buy(b_id, idx)
		var key_list: Array = BRANCH_META.get(b_id, {}).get("keys", [])
		var is_key := idx in key_list
		var tag := " ★ 关键质变里程碑" if is_key else ""
		hover_title.text = "【%s · Lv.%d】%s%s" % [BRANCHES[b_id], idx + 1, NODES[b_id][idx], tag]
		if is_done:
			hover_detail.text = "状态：✓ 已永久激活（消耗 %d 战略核心）· 新开一轮远征自动生效。" % COST[idx]
			hover_detail.add_theme_color_override("font_color", Color("#86efac"))
		elif is_next and ok:
			hover_detail.text = "状态：◆ 前沿可研究 · 消耗 %d 战略核心（当前余额 %d 充足）· 直接点击轨道高亮节点即可研究！" % [COST[idx], cores]
			hover_detail.add_theme_color_override("font_color", Color("#fde047"))
		elif is_next:
			hover_detail.text = "状态：前沿待研究 · 需要 %d 战略核心（还差 %d 核心）· 攒足核心后点击该节点解锁。" % [COST[idx], COST[idx] - cores]
			hover_detail.add_theme_color_override("font_color", Color("#fca5a5"))
		else:
			hover_detail.text = "状态：未解锁 · 需要先研究 %s Lv.%d，解锁后需 %d 战略核心。" % [BRANCHES[b_id], idx, COST[idx]]
			hover_detail.add_theme_color_override("font_color", Color("#8da4bd"))

	# ==================== 2. 4 条横向并行征程推进轨道（树序 0..39，保证 army[0] 为第 0 按钮） ====================
	for branch: String in ["army", "supply", "intel", "factory"]:
		var meta: Dictionary = BRANCH_META[branch]
		var bcol := Color(str(meta.color))
		var key_list: Array = meta.get("keys", [])
		var total_nodes: int = NODES[branch].size()
		var current := current_level(branch)
		var is_max := current >= total_nodes
		var next_affordable := current < total_nodes and can_buy(branch, current)

		var track_panel := Style.make_surface(Color(0.04, 0.075, 0.125, 0.96), Color("#4ade80") if is_max else Color(bcol.r, bcol.g, bcol.b, 0.52), 8, 10, 9, 1)
		track_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		box.add_child(track_panel)

		var track_hb := HBoxContainer.new()
		track_hb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		track_hb.add_theme_constant_override("separation", 12)
		track_panel.add_child(track_hb)

		# 左侧分支铭牌
		var plate := Style.make_surface(Color(0.055, 0.10, 0.16, 0.96), Color(bcol.r, bcol.g, bcol.b, 0.55), 6, 8, 8, 1)
		plate.custom_minimum_size = Vector2(186, 0)
		track_hb.add_child(plate)
		var plate_vb := VBoxContainer.new()
		plate_vb.add_theme_constant_override("separation", 4)
		plate.add_child(plate_vb)

		var phead := HBoxContainer.new()
		phead.add_theme_constant_override("separation", 6)
		plate_vb.add_child(phead)
		var bicon := RouteWidgets.BranchIconWidget.new()
		bicon.branch_id = branch
		bicon.accent = bcol
		bicon.custom_minimum_size = Vector2(24, 24)
		bicon.mouse_filter = Control.MOUSE_FILTER_IGNORE
		phead.add_child(bicon)
		var b_title := UiKit.make_label(BRANCHES[branch], 15, bcol)
		b_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		phead.add_child(b_title)
		phead.add_child(Style.make_badge("Lv.%d/%d" % [current, total_nodes], Style.OK_BG if is_max else Style.CYAN_BG, Style.OK_DIM if is_max else Color(bcol.r, bcol.g, bcol.b, 0.7), Style.OK if is_max else bcol, 11))

		plate_vb.add_child(UiKit.make_label(str(meta.en), 9, Color("#5f7e9c")))
		plate_vb.add_child(ResearchMiniGauge.new(float(current) / float(maxi(1, total_nodes)), Color("#4ade80") if is_max else bcol))
		var sum_l := UiKit.make_label(_branch_summary(branch, current), 10, Color("#9bb8d4"))
		sum_l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		plate_vb.add_child(sum_l)

		# 右侧横向征程推进轨（底层 RouteEnergyRail 发光能源管 + 5×2 整齐节点网格）
		var rail_wrap := MarginContainer.new()
		rail_wrap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		track_hb.add_child(rail_wrap)

		var rail := RouteWidgets.RouteEnergyRail.new()
		rail.completed_count = current
		rail.accent = Color("#4ade80") if is_max else bcol
		rail.can_buy_next = next_affordable
		rail.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		rail.size_flags_vertical = Control.SIZE_EXPAND_FILL
		rail_wrap.add_child(rail)

		var node_grid := GridContainer.new()
		node_grid.columns = 5
		node_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		node_grid.add_theme_constant_override("h_separation", 8)
		node_grid.add_theme_constant_override("v_separation", 8)
		rail_wrap.add_child(node_grid)

		for index in total_nodes:
			var is_done: bool = index < current
			var is_next: bool = index == current
			var affordable: bool = can_buy(branch, index)
			var is_key: bool = index in key_list
			var b := _make_route_node_button(branch, index, is_done, is_next, affordable, is_key, cores, bcol, cost_tex, set_focus_preview)
			node_grid.add_child(b)
			rail.node_controls.append(b)
		rail.call_deferred("queue_redraw")

	# ==================== 3. 底部全息浮坞：左「折扣采购 2 节点（树序 40..41）」+ 右「悬停详情与出征累计加成」 ====================
	var dock_hb := HBoxContainer.new()
	dock_hb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	dock_hb.add_theme_constant_override("separation", 12)
	box.add_child(dock_hb)

	# 左舱：折扣采购（Lv.X / 2），严格保持在 4 条主轨之后（按钮索引 40、41）
	var bg_lv := current_level("bargain")
	var bg_max := bg_lv >= NODES["bargain"].size()
	var bargain_panel := Style.make_surface(Color("#081914"), Color("#4ade80") if bg_max else Color("#2d7a53"), 8, 10, 9, 2)
	bargain_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bargain_panel.size_flags_stretch_ratio = 1.05
	dock_hb.add_child(bargain_panel)

	var bg_vb := VBoxContainer.new()
	bg_vb.add_theme_constant_override("separation", 6)
	bargain_panel.add_child(bg_vb)

	var bg_head := HBoxContainer.new()
	bg_head.add_theme_constant_override("separation", 6)
	bg_vb.add_child(bg_head)
	var bg_icon := RouteWidgets.BranchIconWidget.new()
	bg_icon.branch_id = "bargain"
	bg_icon.accent = Color("#4ade80")
	bg_icon.custom_minimum_size = Vector2(22, 22)
	bg_head.add_child(bg_icon)
	var bg_title := UiKit.make_label("折扣采购 · 营地商店快捷专项", 14, Color("#86efac"))
	bg_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bg_head.add_child(bg_title)
	bg_head.add_child(Style.make_badge("Lv.%d/2" % bg_lv, Style.OK_BG if bg_max else Style.CYAN_BG, Style.OK_DIM if bg_max else Style.CYAN_DIM, Style.OK if bg_max else Color("#4ade80"), 11))

	var bg_rail_wrap := MarginContainer.new()
	bg_rail_wrap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bg_vb.add_child(bg_rail_wrap)
	var bg_rail := RouteWidgets.RouteEnergyRail.new()
	bg_rail.completed_count = bg_lv
	bg_rail.accent = Color("#4ade80")
	bg_rail.can_buy_next = bg_lv < 2 and can_buy("bargain", bg_lv)
	bg_rail.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bg_rail.size_flags_vertical = Control.SIZE_EXPAND_FILL
	bg_rail_wrap.add_child(bg_rail)

	var bg_row := HBoxContainer.new()
	bg_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bg_row.add_theme_constant_override("separation", 14)
	bg_rail_wrap.add_child(bg_row)
	for bidx in NODES["bargain"].size():
		var b_btn := _make_route_node_button("bargain", bidx, bidx < bg_lv, bidx == bg_lv, can_buy("bargain", bidx), true, cores, Color("#4ade80"), cost_tex, set_focus_preview)
		bg_row.add_child(b_btn)
		bg_rail.node_controls.append(b_btn)
	bg_rail.call_deferred("queue_redraw")

	# 右舱：悬停/前沿节点详述 + 下次出征累计战备芯片
	var dock_right := Style.make_surface(Color("#081320"), Color("#fde047"), 8, 10, 9, 2)
	dock_right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	dock_right.size_flags_stretch_ratio = 1.45
	dock_hb.add_child(dock_right)
	var dr_vb := VBoxContainer.new()
	dr_vb.add_theme_constant_override("separation", 6)
	dock_right.add_child(dr_vb)
	dr_vb.add_child(hover_title)
	dr_vb.add_child(hover_detail)
	dr_vb.add_child(UiKit.divider())

	var chips_grid := GridContainer.new()
	chips_grid.columns = 3
	chips_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	chips_grid.add_theme_constant_override("h_separation", 8)
	chips_grid.add_theme_constant_override("v_separation", 5)
	dr_vb.add_child(chips_grid)

	var s_lv := current_level("supply")
	var a_lv := current_level("army")
	var i_lv := current_level("intel")
	var f_lv := current_level("factory")
	var fake_s := {"research": {"supply": s_lv}, "history": []}
	var chips := [
		["初始补给", "+%d" % opening_supplies(fake_s), "#fbbf24"],
		["胜场/首胜", "+%d%s" % [SUPPLY_BONUSES[2] * int(s_lv >= 2) + SUPPLY_BONUSES[6] * int(s_lv >= 6), " / +300" if s_lv >= 7 else ""], "#fbbf24"],
		["商店/刷新", "+%d格 / +%d次" % [int(s_lv >= 3), int(s_lv >= 5) + int(s_lv >= 10)], "#4ade80"],
		["增援调度", "Lv.%d · 移+%d%%" % [a_lv, int(a_lv >= 2) + int(a_lv >= 6)], "#38bdf8"],
		["战场情报", "两批并列" if i_lv >= 10 else ("两批预览" if i_lv >= 5 else ("首批预览" if i_lv >= 1 else "未解锁")), "#c084fc"],
		["野战首造", "全4系加速" if f_lv >= 10 else ("空/陆加速" if f_lv >= 7 else ("步/车-20%" if f_lv >= 5 else ("首车-20%" if f_lv >= 3 else "常规"))), "#fb923c"]
	]
	for ch in chips:
		var cp := Style.make_surface(Color("#0c1b2b"), Color("#223e5c"), 5, 8, 4, 1)
		cp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		chips_grid.add_child(cp)
		var chb := HBoxContainer.new()
		cp.add_child(chb)
		var lk := UiKit.make_label(str(ch[0]), 11, Color("#9fb7ce"))
		lk.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		chb.add_child(lk)
		chb.add_child(UiKit.make_label(str(ch[1]), 11, Color(str(ch[2]))))

	set_focus_preview.call(default_focus_branch, default_focus_idx)


static func _make_route_node_button(
	branch: String, index: int, is_done: bool, is_next: bool, affordable: bool,
	is_key: bool, cores: int, bcol: Color, cost_tex: Texture2D, on_focus: Callable
) -> Button:
	var second_line := "✓ 已研究" if is_done else "%d 战略核心" % COST[index]
	if is_next and not affordable:
		second_line += "（还差%d核心）" % (COST[index] - cores)
	var b := Button.new()
	b.text = NODES[branch][index] + "\n" + second_line
	b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.add_theme_constant_override("icon_max_width", 16)

	if is_done:
		Style.style_button(b, "ghost", 11, 50)
		var sb_done := Style.box_style(Color("#0c2219"), Color("#4ade80") if is_key else Style.OK_DIM, 6, 8, 5, 1, 3)
		b.add_theme_stylebox_override("disabled", sb_done)
		b.add_theme_stylebox_override("normal", sb_done)
		b.add_theme_color_override("font_disabled_color", Color("#c8fae0"))
	elif is_next and affordable:
		Style.style_button(b, "gold_soft", 11, 52)
		b.add_theme_stylebox_override("normal", Style.box_style(Color("#2b200c"), Color("#fde047"), 6, 8, 5, 2, 3))
		b.add_theme_stylebox_override("hover", Style.box_style(Color("#3d2d10"), Color("#fef08a"), 6, 8, 5, 2, 3))
		b.add_theme_color_override("font_color", Color("#fffbeb"))
	elif is_next:
		Style.style_button(b, "ghost", 11, 52)
		b.add_theme_stylebox_override("disabled", Style.box_style(Color("#1f1a12"), Color("#a16207"), 6, 8, 5, 1, 3))
		b.add_theme_color_override("font_disabled_color", Color("#fde68a"))
	else:
		Style.style_button(b, "ghost", 10, 48)
		var lock_bd := Color(bcol.r, bcol.g, bcol.b, 0.42) if is_key else Color("#243548")
		b.add_theme_stylebox_override("disabled", Style.box_style(Color("#09121d"), lock_bd, 6, 8, 5, 1, 2))
		b.add_theme_color_override("font_disabled_color", Color("#7b92a8") if is_key else Color("#5e7288"))

	b.pressed.connect(buy.bind(branch, index))
	b.mouse_entered.connect(func(): on_focus.call(branch, index))
	if not is_done:
		b.icon = cost_tex
	b.disabled = not affordable
	Upgrade.mark(b, not b.disabled)
	if index > current_level(branch):
		b.tooltip_text = "请先研究左侧前置节点（Lv.%d）" % index
	elif is_next and b.disabled:
		b.tooltip_text = "战略核心不足，还差 %d 核心" % (COST[index] - cores)
	else:
		b.tooltip_text = "%s Lv.%d · %s" % [BRANCHES[branch], index + 1, NODES[branch][index]]

	var fx_col := Color("#fde047") if (is_next and affordable) else (Color("#4ade80") if is_done else bcol)
	TechFX.attach_fx(b, fx_col, is_next and affordable, is_next and affordable and is_key)
	return b

static func opening_supplies(run:Dictionary) -> int:
	var level:=rank(run,"supply")
	return SUPPLY_BONUSES[1]*int(level>=1)+SUPPLY_BONUSES[4]*int(level>=4)+SUPPLY_BONUSES[8]*int(level>=8)

static func supply_reward(run:Dictionary) -> int:
	var level:=rank(run,"supply")
	return SUPPLY_BONUSES[2]*int(level>=2)+SUPPLY_BONUSES[6]*int(level>=6)+SUPPLY_BONUSES[7]*int(level>=7 and run.history.is_empty())

static func first_camp_supplies(run:Dictionary) -> int:
	return SUPPLY_BONUSES[9] if rank(run,"supply")>=9 else 0

static func production(battle,side:String,uid:String) -> float:
	if side!="ally" or battle==null:return 1.0
	var level:=rank(BattleRequest.combat_context.get("expedition",{}),"factory")
	if level==0:return 1.0
	var kind:=GameData.unit_production_category(GameData.get_unit(uid))
	var reduction:=0.0
	match kind:
		"vehicle": reduction=.01+(.01 if level>=4 else 0.0)
		"infantry": reduction=.01 if level>=6 else 0.0
		"air": reduction=.01 if level>=9 else 0.0
		"naval": reduction=.01 if level>=8 else 0.0
	if not battle.allied_state.get("research_built",{}).has(kind) and level>=int({"vehicle":3,"infantry":5,"air":7,"naval":10}.get(kind,11)):
		reduction+=.15 if kind in ["air","naval"] else .20
	return 1.0/(1.0-reduction)

static func accelerate(rows:Array,run:Dictionary) -> void:
	var level:=rank(run,"army")
	if level==0:return
	var times:Array=[]
	for row:Dictionary in rows:
		if str(row.get("hero",""))!="":continue
		var due:=float(row.due)
		if not times.has(due):times.append(due)
	times.sort()
	for row:Dictionary in rows:
		if str(row.get("hero",""))!="":continue
		var index:=times.find(float(row.due))
		if index<3 and level>=[1,3,5][index]:row.due*=.88 if level>=[7,9,10][index] else .90

class GreenModel extends Control:
	const TINT := Color(0.35, 1.0, 0.48)
	const PAD := 4.0
	const MAX_SCALE := 1.5
	const SHP_FACING := 5
	const VXL_TURN_SEC := 4.8
	const SHP_FPS := 8.0
	static var _bounds_cache: Dictionary = {}
	var id: String
	var elite_marked := false
	var _elapsed := 0.0
	var _drawn_id := ""
	var _drawn_frame := -1
	var _drawn_tur_frame := -1

	func _init() -> void:
		clip_contents = true
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	var _live: TextureRect
	var _portrait: Texture2D

	static func model_folder(uid: String) -> String:
		var data := GameData.get_unit(uid)
		if data.has("soviet_ra3"):
			return "res://assets/ra3/soviet/" + uid + "/"
		return str(data.get("cnc4_model", ""))

	static func fallback_texture(uid: String, folder: String) -> Texture2D:
		var paths := [GameData.ra2_cameo_path(uid)]
		if not folder.is_empty():
			paths = [folder + "portrait.png", folder + "button.png"] + paths
		for path: String in paths:
			if path.is_empty(): continue
			var resolved := AssetIO.resolve_texture_path(path)
			if ResourceLoader.exists(resolved):
				var tex := load(resolved) as Texture2D
				if tex != null: return tex
		return null

	func _ready() -> void:
		if id.is_empty() or not preview_parts(id).is_empty(): return
		var folder := model_folder(id)
		if not folder.is_empty() and DisplayServer.get_name() != "headless" and AssetIO.has_json(folder + "skin.json") and AssetIO.has_json(folder + "animations.json"):
			var view = load("res://scripts/ui/unit_showcase.gd").new()
			add_child(view)
			view.show_unit(id)
			if view.actor != null and view.actor._ra3_model != null:
				_live = view
				_live.custom_minimum_size = Vector2.ZERO
				_live.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
				_live.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
				_live.mouse_filter = Control.MOUSE_FILTER_IGNORE
				_live.self_modulate = TINT
				_live.show_behind_parent = true
			else:
				view.free()
		if _live == null:
			_portrait = fallback_texture(id, folder)
		# 展示控件自行驱动旋转，静态头像也无需逐帧查询精灵。
		set_process(false)
		queue_redraw()

	func _process(delta: float) -> void:
		if id.is_empty() or not is_visible_in_tree():
			return
		_elapsed += maxf(0.0, delta)
		var parts := preview_parts(id, _elapsed)
		if parts.is_empty():
			return
		if id != _drawn_id or int(parts.frame) != _drawn_frame or int(parts.tur_frame) != _drawn_tur_frame:
			queue_redraw()

	static func _vxl_frame(art: Dictionary, elapsed: float = 0.0) -> int:
		var facings := maxi(1, int(art.get("facings", 8)))
		var step := int(floor(maxf(0.0, elapsed) * float(facings) / VXL_TURN_SEC)) if facings > 1 else 0
		var facing := posmod(int(facings * 6 / 8) + int(art.get("facing_offset", 0)) + step, facings)
		var poses := maxi(1, int(art.get("poses", 1)))
		var fps := float(art.get("fps", 0.0))
		if poses <= 1 or fps <= 0.0:
			return facing
		var pose := posmod(int(floor(maxf(0.0, elapsed) * fps)), poses)
		return pose * facings + facing

	static func _shp_clip(seq: Dictionary) -> String:
		for clip in ["Hover", "Walk", "Idle1", "Guard"]:
			if seq.has(clip) and int(seq[clip].get("per", 0)) > 0:
				return clip
		return ""

	static func _unit_frame(unit_id: String, art: Dictionary, elapsed: float = 0.0) -> int:
		if str(art.get("kind", "")) == "vxl":
			return _vxl_frame(art, elapsed)
		var seq := RA2Art.seq(unit_id)
		var clip := _shp_clip(seq)
		if clip != "":
			var per := maxi(1, int(seq[clip].get("per", 1)))
			var phase := posmod(int(floor(maxf(0.0, elapsed) * SHP_FPS)), per) if per > 1 else 0
			var frame := RA2Art.seq_frame(seq, clip, SHP_FACING, phase)
			if frame >= 0:
				return frame
		return 0

	static func _merge_bounds(vis: Rect2, art: Dictionary, frame: int, offset: Vector2) -> Rect2:
		var fsrc := RA2Art.src_rect(art, frame)
		if not fsrc.has_area():
			return vis
		var fvis := RA2Art.visible_sprite_rect(art, Rect2(offset, fsrc.size), fsrc)
		if not fvis.has_area():
			return vis
		return fvis if not vis.has_area() else vis.merge(fvis)

	static func _preview_bounds(unit_id: String, art: Dictionary, tur: Dictionary, tur_offset: Vector2, fallback_src: Rect2) -> Rect2:
		var vis := Rect2()
		if str(art.get("kind", "")) == "vxl":
			var facings := maxi(1, int(art.get("facings", 8)))
			var poses := maxi(1, int(art.get("poses", 1))) if float(art.get("fps", 0.0)) > 0.0 else 1
			for pose in poses:
				for fi in facings:
					vis = _merge_bounds(vis, art, pose * facings + fi, Vector2.ZERO)
			if not tur.is_empty():
				var tfacings := maxi(1, int(tur.get("facings", 8)))
				var tposes := maxi(1, int(tur.get("poses", 1))) if float(tur.get("fps", 0.0)) > 0.0 else 1
				for tpose in tposes:
					for tfi in tfacings:
						vis = _merge_bounds(vis, tur, tpose * tfacings + tfi, tur_offset)
		else:
			var seq := RA2Art.seq(unit_id)
			var clip := _shp_clip(seq)
			if clip != "":
				var per := maxi(1, int(seq[clip].get("per", 1)))
				for phase in per:
					var f := RA2Art.seq_frame(seq, clip, SHP_FACING, phase)
					if f >= 0:
						vis = _merge_bounds(vis, art, f, Vector2.ZERO)
			else:
				vis = _merge_bounds(vis, art, 0, Vector2.ZERO)
		return vis if vis.has_area() else Rect2(Vector2.ZERO, fallback_src.size)

	static func preview_parts(unit_id: String, elapsed: float = 0.0) -> Dictionary:
		var art := RA2Art.art(unit_id)
		if art.is_empty():
			return {}
		var frame := _unit_frame(unit_id, art, elapsed)
		var src := RA2Art.src_rect(art, frame)
		var tur_id := str(art.get("turret", ""))
		var tur := RA2Art.art(tur_id) if tur_id != "" else {}
		var tur_frame := _vxl_frame(tur, elapsed) if not tur.is_empty() else -1
		var tur_src := RA2Art.src_rect(tur, tur_frame) if not tur.is_empty() else Rect2()
		var tur_offset := Vector2.ZERO
		if not tur.is_empty():
			var raw_offset: Array = tur.get("draw_offset", [0, 0])
			if raw_offset.size() >= 2:
				tur_offset = Vector2(float(raw_offset[0]), float(raw_offset[1]))
		var vis: Rect2 = _bounds_cache.get(unit_id, Rect2())
		if not vis.has_area():
			vis = _preview_bounds(unit_id, art, tur, tur_offset, src)
			_bounds_cache[unit_id] = vis
		return {
			"art": art,
			"frame": frame,
			"src": src,
			"tur": tur,
			"tur_frame": tur_frame,
			"tur_src": tur_src,
			"tur_offset": tur_offset,
			"vis": vis,
		}

	func _draw() -> void:
		if _live == null:
			if _portrait != null:
				var dims := _portrait.get_size()
				var extent := dims * minf(size.x / dims.x, size.y / dims.y)
				draw_texture_rect(_portrait, Rect2((size - extent) * 0.5, extent), false, TINT)
			else:
				var parts := preview_parts(id, _elapsed)
				if not parts.is_empty():
					_draw_sprite_parts(parts)
				else:
					draw_string(get_theme_default_font(), Vector2(0, size.y * 0.6), "暂无影像", HORIZONTAL_ALIGNMENT_CENTER, size.x, 11, TINT)
		_draw_badge()

	func _draw_sprite_parts(parts: Dictionary) -> void:
		_drawn_id = id
		_drawn_frame = int(parts.frame)
		_drawn_tur_frame = int(parts.tur_frame)
		RA2Art.begin_detail_draw(self)
		var vis: Rect2 = parts.vis
		var inner := Rect2(Vector2(PAD, PAD), (size - Vector2(PAD * 2.0, PAD * 2.0)).max(Vector2.ONE))
		var scale := minf(MAX_SCALE, minf(inner.size.x / maxf(1.0, vis.size.x), inner.size.y / maxf(1.0, vis.size.y)))
		var origin := inner.position + (inner.size - vis.size * scale) * 0.5 - vis.position * scale
		var body_src: Rect2 = parts.src
		RA2Art.draw_sprite(self, parts.art, Rect2(origin, body_src.size * scale), body_src, TINT)
		var tur: Dictionary = parts.tur
		if not tur.is_empty():
			var tur_src: Rect2 = parts.tur_src
			var tur_offset: Vector2 = parts.tur_offset
			RA2Art.draw_sprite(self, tur, Rect2(origin + tur_offset * scale, tur_src.size * scale), tur_src, TINT)

	func _draw_badge() -> void:
		if elite_marked:
			var font := get_theme_default_font()
			if font != null:
				var badge := "精英"
				var fs := 10
				var tw := font.get_string_size(badge, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x + 6.0
				var badge_box := Rect2(size.x - tw - 2.0, 2.0, tw, float(fs) + 4.0)
				draw_rect(badge_box, Color(0.18, 0.13, 0.03, 0.92))
				draw_rect(badge_box, UiKit.COL_GOLD, false, 1.0)
				draw_string(font, badge_box.position + Vector2(3.0, float(fs) + 1.0), badge, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, UiKit.COL_GOLD)

static func intel_panel(screen,box,run:Dictionary,route:Dictionary) -> void:
	var level:=rank(run,"intel")
	if level==0:return
	const Campaign=preload("res://scripts/expedition/campaign.gd")
	const EliteTactics=preload("res://scripts/expedition/elite_tactics.gd")
	var escort:bool=str(route.get("task",""))=="escort"
	var elite:bool=bool(route.get("elite",false))
	var tactic_id:String=str(route.get("elite_tactic",""))
	var tactic_spec:Dictionary=EliteTactics.ITEMS.get(tactic_id,{}) if elite else {}
	var elite_group:String=str(tactic_spec.get("group","")) if level>=9 and elite else ""
	var shell:=Style.make_surface(Style.HOLO_BG,Style.HOLO_BORDER,6,10,8,2)
	shell.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	box.add_child(shell)
	var content:=VBoxContainer.new()
	content.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	content.add_theme_constant_override("separation",8)
	shell.add_child(content)
	var holo_head := Style.make_surface(Style.HOLO_HEAD, Color(0, 0, 0, 0), 4, 8, 4)
	content.add_child(holo_head)
	var holo_title := UiKit.make_label("◎ 战场情报 · 全息敌援预览    [LIVE ↻]", 12, Style.HOLO_TEXT)
	holo_title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	holo_head.add_child(holo_title)
	var layout:Container=HBoxContainer.new() if level==10 else VBoxContainer.new()
	layout.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	layout.add_theme_constant_override("separation",10 if level==10 else 8)
	content.add_child(layout)
	var counts:Dictionary={}
	for wave in (2 if level>=5 else 1):
		counts.clear()
		for id in Campaign.preview_wave_units(run.stage,route,wave,int(run.get("cycle",1))):
			counts[id]=int(counts.get(id,0))+1
		var section:=VBoxContainer.new()
		section.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		section.add_theme_constant_override("separation",6)
		layout.add_child(section)
		var caption:="主要任务敌军" if level<3 else ("首批敌援" if wave==0 else "第二批敌援")
		if level>=(4 if wave==0 else 8):caption+=" · 约%d秒"%(([70,95] if escort else [45,90])[wave])
		section.add_child(screen.label(caption,13,Style.HOLO_TEXT))
		var row:=HFlowContainer.new()
		row.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		row.add_theme_constant_override("h_separation",8)
		row.add_theme_constant_override("v_separation",8)
		section.add_child(row)
		var show_count:bool=level>=(3 if wave==0 else 7)
		for id:String in counts:
			var unit_data:Dictionary=GameData.get_unit(id)
			var unit_name:String=str(unit_data.get("name",id))
			var marked:bool=not elite_group.is_empty() and GameData.unit_production_category(unit_data)==elite_group
			var card:=UiKit.make_panel(Color("#081414"),Style.GOLD if marked else Color("#2d6e4e"),5,1,5)
			card.tooltip_text=unit_name+(" ×%d"%counts[id] if show_count else "")+("\n受精英战术「%s」强化"%str(tactic_spec.get("name","")) if marked else "")
			row.add_child(card)
			var cell:=VBoxContainer.new()
			cell.add_theme_constant_override("separation",3)
			card.add_child(cell)
			var model:=GreenModel.new()
			model.id=id
			model.elite_marked=marked
			model.custom_minimum_size=Vector2(76,48)
			model.size_flags_horizontal=Control.SIZE_SHRINK_CENTER
			cell.add_child(model)
			var name_label:=UiKit.make_label(unit_name+(" ×%d"%counts[id] if show_count else ""),12,Style.GOLD if marked else Color("#d8ffe0"))
			name_label.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
			cell.add_child(name_label)
	if level>=9 and elite and not tactic_spec.is_empty():
		content.add_child(screen.label("精英标记 · %s：%s"%[str(tactic_spec.name),str(tactic_spec.desc)],12,Style.GOLD))
