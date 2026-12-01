extends Control
class_name GMConsole
## GM 控制台：分页卡片式布局（局内战斗 / 单位测试 / 局外与模式）。
## 可浮在战斗界面右侧（battle_hud 已设置）或嵌在后台宽屏标签页（embed_mode = true）。

@onready var kit = UiKit

const SPEED_PRESETS: Array[float] = [0.5, 1.0, 1.5, 2.0, 3.0]

var battle_hud = null
var embed_mode: bool = false

var _body: Control
var _tabs: TabContainer
var _status: Label
var _context_badge: Label
var _battle_offline_tip: Label
var _expedition_info: Label
var _warzone_info: Label
var _unit_panel: Control
var _flag_checks: Dictionary = {}
var _speed_buttons: Dictionary = {}
var _warzone_enter_btn: Button
var _confirm_armed: Dictionary = {} # key -> { btn, default_text, armed_at_ms }

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_build()

func _build() -> void:
	var panel := kit.make_panel(Color(0.065, 0.082, 0.115, 0.98), Color(0.45, 0.34, 0.30, 0.95), 6, 1, 10)
	add_child(panel)
	panel.mouse_filter = Control.MOUSE_FILTER_STOP
	if embed_mode:
		panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	else:
		panel.set_anchors_and_offsets_preset(Control.PRESET_RIGHT_WIDE)
		panel.offset_left = -512
		panel.offset_right = -12
		panel.offset_top = 62
		panel.offset_bottom = -12

	var outer := VBoxContainer.new()
	outer.add_theme_constant_override("separation", 8)
	outer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	outer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	panel.add_child(outer)

	# 顶栏：标题 + 环境状态 + 天赋技能调参入口 + 浮窗关闭
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 8)
	outer.add_child(head)
	head.add_child(kit.make_label("GM 控制台", 18, Color(1.0, 0.76, 0.52)))
	_context_badge = kit.make_label("", 12, kit.COL_DIM)
	head.add_child(_context_badge)
	var sp := Control.new()
	sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(sp)

	var tuning := kit.make_button("天赋／技能数值编辑器", 13)
	tuning.name = "OpenProgressionEditor"
	tuning.pressed.connect(func():
		if has_node("ProgressionEditor"):
			get_node("ProgressionEditor").move_to_front()
			return
		var editor = preload("res://scripts/admin/progression_editor.gd").new()
		editor.name = "ProgressionEditor"
		add_child(editor))
	head.add_child(tuning)

	if not embed_mode:
		var close := kit.make_button("关闭 (Ctrl+G)", 13)
		close.pressed.connect(func(): visible = false)
		head.add_child(close)

	# 实时状态回执栏
	var status_box := kit.make_panel(Color(0.045, 0.06, 0.088, 0.95), Color(0.24, 0.36, 0.50, 0.8), 4, 1, 6)
	outer.add_child(status_box)
	_status = kit.make_label("", 12, kit.COL_OK)
	_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	status_box.add_child(_status)

	# 三大功能分页
	_tabs = TabContainer.new()
	_tabs.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_tabs.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	outer.add_child(_tabs)
	_body = _tabs

	_tabs.add_child(_build_battle_tab())
	_tabs.add_child(_build_unit_tab())
	_tabs.add_child(_build_meta_and_modes_tab())

	_select_default_tab()
	refresh()

func _select_default_tab() -> void:
	if _tabs == null:
		return
	if embed_mode:
		_tabs.current_tab = 2
	elif battle_hud != null and is_instance_valid(battle_hud.battle) and battle_hud.battle.gm_unit_lab:
		_tabs.current_tab = 1
	else:
		_tabs.current_tab = 0

func _make_tab_scroll(tab_name: String) -> VBoxContainer:
	var sc := kit.make_scroll()
	sc.name = tab_name
	sc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var pad := MarginContainer.new()
	pad.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pad.add_theme_constant_override("margin_left", 4)
	pad.add_theme_constant_override("margin_right", 6)
	pad.add_theme_constant_override("margin_top", 6)
	pad.add_theme_constant_override("margin_bottom", 6)
	sc.add_child(pad)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 10)
	vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pad.add_child(vb)
	vb.set_meta("tab_root", sc)
	return vb

func _make_card(title: String, accent: Color = UiKit.COL_ACCENT) -> PanelContainer:
	var card := kit.make_panel(Color(0.085, 0.105, 0.145, 0.96), Color(0.22, 0.34, 0.48, 0.85), 6, 1, 10)
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 7)
	vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	card.add_child(vb)
	vb.add_child(kit.make_label(title, 14, accent))
	vb.add_child(kit.divider())
	card.set_meta("body", vb)
	return card

func _make_grid(cols: int) -> GridContainer:
	var g := GridContainer.new()
	g.columns = cols
	g.add_theme_constant_override("h_separation", 6)
	g.add_theme_constant_override("v_separation", 6)
	g.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return g

func _add_btn(parent: Node, label: String, cb: Callable, node_name: String = "", tooltip: String = "", accent_bg: Color = Color(0, 0, 0, 0), accent_border: Color = Color(0, 0, 0, 0)) -> Button:
	var b := kit.make_button(label, 13)
	if not node_name.is_empty():
		b.name = node_name
	if not tooltip.is_empty():
		b.tooltip_text = tooltip
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	if accent_bg.a > 0.0:
		b.add_theme_stylebox_override("normal", kit.panel_style(accent_bg, accent_border, 4, 1, 8))
	b.pressed.connect(cb)
	parent.add_child(b)
	return b

# ------------------------------------------------------------------ 分页 1：局内战斗

func _build_battle_tab() -> Control:
	var root := _make_tab_scroll("局内战斗")

	_battle_offline_tip = kit.make_label("当前未在对局中：上方战斗开关可预先勾选，快捷指令需进入战场后生效。", 12, kit.COL_GOLD)
	_battle_offline_tip.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	root.add_child(_battle_offline_tip)

	var layout: Container = HBoxContainer.new() if embed_mode else VBoxContainer.new()
	layout.add_theme_constant_override("separation", 10)
	layout.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	root.add_child(layout)

	var left_col := VBoxContainer.new()
	left_col.add_theme_constant_override("separation", 10)
	left_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	layout.add_child(left_col)

	var right_col := VBoxContainer.new()
	right_col.add_theme_constant_override("separation", 10)
	right_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	layout.add_child(right_col)

	# 战斗开关卡片
	var flags_card := _make_card("战斗开关", kit.COL_ACCENT)
	left_col.add_child(flags_card)
	var flags_grid := _make_grid(2)
	flags_card.get_meta("body").add_child(flags_grid)

	var toggles := [
		["god_mode", "我方无敌", "我方单位与建筑免疫伤害"],
		["one_shot_kill", "一击必杀", "我方攻击瞬间击毁敌方目标"],
		["infinite_funds", "无限资金", "建造、生产与维修不扣资金"],
		["infinite_power", "无限电力", "始终满电，不触发低电减速或停机"],
		["no_build_time", "快速建造", "建筑、防御与单位生产 0.05 秒完成"],
		["reveal_map", "全图透视（关迷雾）", "临时揭开全部战争迷雾，关闭后恢复原探索状态"],
		["unlock_production_tech", "矿场造矿车科技", "调试开关：允许矿场直接生产矿车"],
	]
	for t in toggles:
		var chk := kit.make_check(t[1], (GM.get(t[0]) == true))
		chk.add_theme_font_size_override("font_size", 13)
		chk.tooltip_text = t[2]
		chk.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_flag_checks[t[0]] = chk
		chk.toggled.connect(func(on):
			GM.set_flag(t[0], on)
			_refresh_flags())
		flags_grid.add_child(chk)

	# 战场倍速卡片
	var speed_card := _make_card("战场倍速（基于尤复速度 4）", kit.COL_ACCENT_2)
	left_col.add_child(speed_card)
	var speed_row := HBoxContainer.new()
	speed_row.add_theme_constant_override("separation", 6)
	speed_card.get_meta("body").add_child(speed_row)
	for s in SPEED_PRESETS:
		var label := "×%s" % str(s).trim_suffix(".0")
		var sb := _add_btn(speed_row, label, func():
			BattleClock.set_speed(s)
			_sync_speed_buttons()
			_set_status("战场倍速已设为 ×%s" % str(GM.fast_forward).trim_suffix(".0")))
		_speed_buttons[s] = sb

	# 快捷战斗指令卡片
	var cmd_card := _make_card("快捷战斗指令", kit.COL_GOLD)
	right_col.add_child(cmd_card)
	var cmd_body: VBoxContainer = cmd_card.get_meta("body")

	var funds_grid := _make_grid(3)
	cmd_body.add_child(funds_grid)
	_add_btn(funds_grid, "+1000 资金", func(): _battle_cmd("资金 +1000", GM.cmd_add_funds(1000.0)))
	_add_btn(funds_grid, "+10000 资金", func(): _battle_cmd("资金 +10000", GM.cmd_add_funds(10000.0)))
	_add_btn(funds_grid, "+50000 资金", func(): _battle_cmd("资金 +50000", GM.cmd_add_funds(50000.0)))

	var ops_grid := _make_grid(2)
	cmd_body.add_child(ops_grid)
	_add_btn(ops_grid, "超武／支援立即就绪", func(): _battle_cmd("超武就绪", GM.cmd_ready_superweapons()), "ReadySuperweapons", "将我方全部已建成超武与支援建筑瞬间充能至 100%", Color(0.16, 0.22, 0.34), kit.COL_ACCENT)
	_add_btn(ops_grid, "己方全员回满血", func(): _battle_cmd("全员满血", GM.cmd_heal_allies()), "HealAllies", "立即回满我方全部单位与建筑血量", Color(0.12, 0.24, 0.18), kit.COL_OK)
	_add_btn(ops_grid, "解锁科技：建筑预约（仅本局我方）", func(): _battle_cmd("建筑预约", GM.cmd_unlock_structure_queue()), "UnlockStructureQueue")
	_add_btn(ops_grid, "解锁本局全部生产科技", func(): _battle_cmd("本局科技", GM.cmd_unlock_all_battle_tech()), "UnlockAllBattleTech")
	_add_btn(ops_grid, "清场（消灭全部敌方）", func(): _battle_cmd("清场", GM.cmd_kill_all_enemies()), "KillAllEnemies", "", Color(0.26, 0.14, 0.14), Color(0.78, 0.38, 0.38))
	var settle_row := HBoxContainer.new()
	settle_row.add_theme_constant_override("separation", 6)
	settle_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ops_grid.add_child(settle_row)
	_add_btn(settle_row, "强制胜利", func(): _battle_cmd("强制胜利", GM.cmd_force_win()), "ForceWin", "", Color(0.13, 0.25, 0.18), kit.COL_OK)
	_add_btn(settle_row, "强制失败", func(): _battle_cmd("强制失败", GM.cmd_force_lose()), "ForceLose", "", Color(0.26, 0.13, 0.13), kit.COL_WARN)

	return root.get_meta("tab_root")

# ------------------------------------------------------------------ 分页 2：单位测试

func _build_unit_tab() -> Control:
	var root := _make_tab_scroll("单位测试")
	var tools_panel = preload("res://scripts/admin/gm_unit_panel.gd").new()
	tools_panel.name = "GMUnitPanel"
	tools_panel.wide_mode = embed_mode
	tools_panel.notify = Callable(self, "_set_status")
	root.add_child(tools_panel)
	_unit_panel = tools_panel
	return root.get_meta("tab_root")

# ------------------------------------------------------------------ 分页 3：局外与模式

func _build_meta_and_modes_tab() -> Control:
	var root := _make_tab_scroll("局外与模式")

	var layout: Container = HBoxContainer.new() if embed_mode else VBoxContainer.new()
	layout.add_theme_constant_override("separation", 10)
	layout.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	root.add_child(layout)

	var left_col := VBoxContainer.new()
	left_col.add_theme_constant_override("separation", 10)
	left_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	layout.add_child(left_col)

	var right_col := VBoxContainer.new()
	right_col.add_theme_constant_override("separation", 10)
	right_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	layout.add_child(right_col)

	# 左侧 1：货币与票券
	var cur_card := _make_card("货币与道具发放", kit.COL_GOLD)
	left_col.add_child(cur_card)
	var cur_body: VBoxContainer = cur_card.get_meta("body")
	var cur_grid := _make_grid(3 if embed_mode else 2)
	cur_body.add_child(cur_grid)
	_add_btn(cur_grid, "+10000 军需券", func(): _meta_cmd(GM.cmd_grant_currency("credits", 10000)))
	_add_btn(cur_grid, "+500 战略核心", func(): _meta_cmd(GM.cmd_grant_currency("cores", 500)))
	_add_btn(cur_grid, "+9000 钻石", func(): _meta_cmd(GM.cmd_grant_currency("diamonds", 9000)), "GrantDiamonds")
	_add_btn(cur_grid, "+500 战略点", func(): _meta_cmd(GM.cmd_grant_currency("war_points", 500)), "GrantWarPoints")
	_add_btn(cur_grid, "+20 技能券", func(): _meta_cmd(GM.cmd_grant_academy_item("tickets", "技能券", 20)), "GrantSkillTickets")
	_add_btn(cur_grid, "+5 皮肤券", func(): _meta_cmd(GM.cmd_grant_academy_item("skin_ticket", "皮肤券", 5)), "GrantSkinTickets")
	_add_btn(cur_grid, "+200 技能碎片", func(): _meta_cmd(GM.cmd_grant_academy_item("card_shards", "技能碎片", 200)), "GrantCardShards")
	_add_btn(cur_grid, "+10 天赋点", func(): _meta_cmd(GM.cmd_grant_talent_points(10)), "GrantTalentPoints")

	var idle_row := HBoxContainer.new()
	idle_row.add_theme_constant_override("separation", 6)
	cur_body.add_child(idle_row)
	idle_row.add_child(kit.make_label("驻防挂机模拟（小时）", 12, kit.COL_DIM))
	var hours_sp := kit.make_spin(6, 1, 240, 1, 13)
	hours_sp.custom_minimum_size = Vector2(70, 30)
	idle_row.add_child(hours_sp)
	_add_btn(idle_row, "推进挂机时间", func(): _meta_cmd(GM.cmd_set_idle_hours(float(hours_sp.value))))

	# 左侧 2：一键解锁与拉满
	var unlock_card := _make_card("养成一键解锁／拉满", kit.COL_ACCENT)
	left_col.add_child(unlock_card)
	var unlock_grid := _make_grid(2)
	unlock_card.get_meta("body").add_child(unlock_grid)

	_add_btn(unlock_grid, "升至最高档位", func(): _meta_cmd(GM.cmd_grant_all_tiers()))
	_add_btn(unlock_grid, "拉满全部后勤升级", func(): _meta_cmd(GM.cmd_max_upgrades()))
	_add_btn(unlock_grid, "解锁全部永久科技", func(): _meta_cmd(GM.cmd_unlock_all_technologies()), "UnlockAllTechnologies", "解锁科技树中全部有效永久科技并结算研究外观")
	_add_btn(unlock_grid, "拉满远征永久研究", func(): _meta_cmd(GM.cmd_max_expedition_research()), "MaxExpeditionResearch", "拉满军团调度／前线后勤／战场情报／野战生产／折扣采购 5 条研究分支")
	_add_btn(unlock_grid, "解锁全部技能", func(): _meta_cmd(GM.cmd_unlock_all_skills()))
	_add_btn(unlock_grid, "一键解锁所有英雄", func(): _meta_cmd(GM.cmd_unlock_all_heroes()), "UnlockAllHeroes", "补齐所有英雄的生产解锁门槛并保存；已有更高进度保留。开新局体验出场，不升级天赋、不完成专属卡契约。")
	_add_btn(unlock_grid, "一键完成全部英雄契约", func(): _meta_cmd(GM.cmd_complete_hero_contracts()), "CompleteHeroContracts", "获得全部英雄契约、补齐任务进度并解锁专属技能。已有技能等级保留。")
	_add_btn(unlock_grid, "一键解锁百合子栏目与剧情", func(): _meta_cmd(preload("res://scripts/units/yuriko_bonds.gd").gm_unlock()), "UnlockYurikoStory")
	_add_btn(unlock_grid, "解锁单位养成尤里阵营", func(): _meta_cmd(GM.cmd_unlock_yuri_refit()), "UnlockYuriRefit", "模拟在铁潮远征中遇到尤里，立即开放驻防基地「单位养成」中的尤里阵营")
	_add_btn(unlock_grid, "解锁全部战役 CG", func(): _meta_cmd(GM.cmd_unlock_all_cg()), "UnlockAllCG", "将全部战役影片记为已收藏，方便直接回看与核对字幕")
	_add_btn(unlock_grid, "解锁全部涂装与外观", func(): _meta_cmd(GM.cmd_unlock_all_cosmetics()), "UnlockAllCosmetics", "解锁全部单位皮肤、涂装、挂件、车辙与武器特效")

	# 右侧 1：模式开关与专项调试（战区 SLG + 远征）
	var slg_card := _make_card("战区指挥（SLG · 已永久开放）", kit.COL_GOLD)
	right_col.add_child(slg_card)
	var slg_body: VBoxContainer = slg_card.get_meta("body")

	var slg_row := HBoxContainer.new()
	slg_row.add_theme_constant_override("separation", 8)
	slg_body.add_child(slg_row)
	var slg_status := kit.make_label("状态：已永久解锁，主菜单可直接进入", 13, kit.COL_OK)
	slg_status.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	slg_row.add_child(slg_status)

	if embed_mode:
		_warzone_enter_btn = kit.make_button("进入战区指挥（SLG）", 13)
		_warzone_enter_btn.name = "EnterWarzoneSLG"
		_warzone_enter_btn.disabled = false
		_warzone_enter_btn.tooltip_text = "直接进入「战区指挥」单机 SLG 模式。"
		_warzone_enter_btn.pressed.connect(func():
			get_tree().change_scene_to_file("res://scenes/warzone.tscn"))
		slg_row.add_child(_warzone_enter_btn)

	_warzone_info = kit.make_label("", 12, kit.COL_DIM)
	slg_body.add_child(_warzone_info)
	var wz_row := HBoxContainer.new()
	wz_row.add_theme_constant_override("separation", 6)
	slg_body.add_child(wz_row)
	_add_btn(wz_row, "战区 +500 资金 / +100 补给", func(): _meta_cmd(GM.cmd_warzone_add_resources(500, 100)), "WarzoneGrantResources")
	_add_confirm_btn(wz_row, "清空战区存档", "warzone_reset", func(): _meta_cmd(GM.cmd_warzone_reset()), Color(0.24, 0.14, 0.12), Color(0.75, 0.42, 0.30))

	# 右侧 2：肉鸽远征当前局辅助
	var exp_card := _make_card("肉鸽远征 · 当前局辅助", kit.COL_OK)
	right_col.add_child(exp_card)
	var exp_body: VBoxContainer = exp_card.get_meta("body")
	_expedition_info = kit.make_label("", 12, kit.COL_DIM)
	exp_body.add_child(_expedition_info)
	var exp_row := HBoxContainer.new()
	exp_row.add_theme_constant_override("separation", 6)
	exp_body.add_child(exp_row)
	_add_btn(exp_row, "当前远征 +500 补给", func(): _meta_cmd(GM.cmd_expedition_add_supplies(500)), "ExpeditionAddSupplies")
	_add_btn(exp_row, "当前远征 +2000 补给", func(): _meta_cmd(GM.cmd_expedition_add_supplies(2000)))

	# 右侧 3：危险存档操作（二次点击确认防误触）
	var danger_card := _make_card("存档重置（二次点击确认）", kit.COL_WARN)
	right_col.add_child(danger_card)
	var danger_row := HBoxContainer.new()
	danger_row.add_theme_constant_override("separation", 6)
	danger_card.get_meta("body").add_child(danger_row)
	_add_confirm_btn(danger_row, "清空抽取技能", "reset_skills", func(): _meta_cmd(GM.cmd_reset_skills()), Color(0.24, 0.18, 0.10), Color(0.78, 0.56, 0.25))
	_add_confirm_btn(danger_row, "重置局外存档", "reset_meta", func(): _meta_cmd(GM.cmd_reset_meta()), Color(0.28, 0.11, 0.12), Color(0.88, 0.34, 0.34))

	return root.get_meta("tab_root")

func _add_confirm_btn(parent: Node, label: String, key: String, action: Callable, bg: Color, border: Color) -> Button:
	var btn := kit.make_button(label, 13)
	btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	btn.add_theme_stylebox_override("normal", kit.panel_style(bg, border, 4, 1, 8))
	btn.pressed.connect(func():
		var now := Time.get_ticks_msec()
		var prev: Dictionary = _confirm_armed.get(key, {})
		if not prev.is_empty() and now - int(prev.get("armed_at_ms", 0)) <= 4000:
			_confirm_armed.erase(key)
			btn.text = label
			action.call()
		else:
			_confirm_armed[key] = {"btn": btn, "default_text": label, "armed_at_ms": now}
			btn.text = "再次点击确认：" + label
			_set_status("请在 4 秒内再次点击「%s」以确认执行" % label))
	parent.add_child(btn)
	return btn

# ------------------------------------------------------------------ 交互与同步

func _battle_cmd(label: String, result: String) -> void:
	_set_status("%s → %s" % [label, result])

func _meta_cmd(result: String) -> void:
	refresh()
	_set_status(result)

func _set_status(t: String) -> void:
	if _status != null:
		_status.text = t

func _refresh_flags() -> void:
	var active := PackedStringArray()
	if GM.god_mode: active.append("无敌")
	if GM.one_shot_kill: active.append("秒杀")
	if GM.infinite_funds: active.append("无限资金")
	if GM.infinite_power: active.append("无限电力")
	if GM.no_build_time: active.append("快速建造")
	if GM.reveal_map: active.append("全图透视")
	if GM.unlock_production_tech: active.append("矿场矿车")
	var summary := "已启用：" + " · ".join(active) if not active.is_empty() else "战斗开关均未启用"
	_set_status(summary)

func _sync_speed_buttons() -> void:
	for s in _speed_buttons:
		var btn: Button = _speed_buttons[s]
		if not is_instance_valid(btn):
			continue
		var active := is_equal_approx(GM.fast_forward, float(s))
		if active:
			btn.add_theme_stylebox_override("normal", kit.panel_style(Color(0.16, 0.36, 0.56), kit.COL_ACCENT_2, 4, 1, 8))
		else:
			btn.add_theme_stylebox_override("normal", kit.panel_style(Color(0.15, 0.19, 0.26), Color(0.28, 0.42, 0.6), 4, 1, 8))

func _sync_warzone_controls() -> void:
	if is_instance_valid(_warzone_enter_btn):
		_warzone_enter_btn.disabled = not GM.is_warzone_slg_unlocked()
	if is_instance_valid(_warzone_info):
		if Warzone.has_active_save():
			_warzone_info.text = "当前战区：第 %d/%d 回合 · 资金 %d · 补给 %d" % [
				int(Warzone.state.get("turn", 1)), int(Warzone.state.get("max_turns", 12)),
				int(Warzone.state.get("funds", 0)), int(Warzone.state.get("supply", 0))
			]
		else:
			_warzone_info.text = "当前战区：暂无进行中的存档"
	if is_instance_valid(_expedition_info):
		if not Expedition.state.is_empty():
			_expedition_info.text = "当前远征：第 %d 关 · 补给 %d" % [
				int(Expedition.state.get("stage", 1)), int(Expedition.state.get("supplies", 0))
			]
		else:
			_expedition_info.text = "当前远征：暂无进行中的远征"

func refresh() -> void:
	var in_battle := GM.has_battle_tools()
	if is_instance_valid(_context_badge):
		_context_badge.text = "· 战场联机中" if in_battle else "· 后台模式"
		_context_badge.add_theme_color_override("font_color", kit.COL_OK if in_battle else kit.COL_DIM)
	if is_instance_valid(_battle_offline_tip):
		_battle_offline_tip.visible = not in_battle
	for key in _flag_checks:
		_flag_checks[key].set_pressed_no_signal(GM.get(key) == true)
	_sync_speed_buttons()
	_sync_warzone_controls()
	_refresh_flags()

func _process(_delta: float) -> void:
	if not visible:
		return
	for key in _flag_checks:
		_flag_checks[key].set_pressed_no_signal(GM.get(key) == true)
	_sync_speed_buttons()
	_sync_warzone_controls()
	if not _confirm_armed.is_empty():
		var now := Time.get_ticks_msec()
		for key in _confirm_armed.keys():
			var entry: Dictionary = _confirm_armed[key]
			if now - int(entry.armed_at_ms) > 4000:
				var btn: Button = entry.btn
				if is_instance_valid(btn):
					btn.text = str(entry.default_text)
				_confirm_armed.erase(key)
