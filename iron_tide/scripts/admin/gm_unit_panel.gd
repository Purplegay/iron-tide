extends VBoxContainer
## Shared by the main-menu backend and the in-battle Ctrl+G console.
const PREFERENCES := "user://gm_unit_picker.cfg"

var notify: Callable
var wide_mode: bool = false
var choices: OptionButton
var search: LineEdit
var count: SpinBox
var side: OptionButton
var rank: OptionButton
var health: SpinBox
var stationary: CheckBox
var ids: Array[String] = []

func _ready() -> void:
	add_theme_constant_override("separation", 8)
	size_flags_horizontal = Control.SIZE_EXPAND_FILL

	var columns: Container = HBoxContainer.new() if wide_mode else VBoxContainer.new()
	columns.add_theme_constant_override("separation", 10)
	columns.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	add_child(columns)

	# 卡片 1：筛选与生成
	var spawn_card := _make_card("单位生成（当前视野）", UiKit.COL_ACCENT)
	spawn_card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	columns.add_child(spawn_card)
	var sb: VBoxContainer = spawn_card.get_meta("body")

	search = LineEdit.new()
	search.placeholder_text = "搜索中文名称或单位 ID（如：未来、炮艇、R3、APOC）"
	search.name = "UnitSearch"
	search.clear_button_enabled = true
	search.custom_minimum_size = Vector2(0, 32)
	sb.add_child(search)

	choices = OptionButton.new()
	choices.name = "UnitChoice"
	choices.fit_to_longest_item = false
	choices.custom_minimum_size = Vector2(0, 32)
	choices.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sb.add_child(choices)

	search.text_changed.connect(_filter)
	choices.item_selected.connect(_remember_choice)
	visibility_changed.connect(_restore_choice)
	_restore_choice()
	if ids.is_empty(): _filter("")

	var row1 := HBoxContainer.new()
	row1.add_theme_constant_override("separation", 6)
	sb.add_child(row1)
	side = UiKit.make_option(["我方", "敌方"], 0, 13)
	side.custom_minimum_size = Vector2(78, 30)
	row1.add_child(side)
	row1.add_child(UiKit.make_label("数量", 12, UiKit.COL_DIM))
	count = UiKit.make_spin(1, 1, 50, 1, 13)
	count.custom_minimum_size = Vector2(68, 30)
	row1.add_child(count)
	rank = UiKit.make_option(["新兵", "老兵", "精英", "英雄（RA3）"], 0, 13)
	rank.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row1.add_child(rank)

	var row2 := HBoxContainer.new()
	row2.add_theme_constant_override("separation", 8)
	sb.add_child(row2)
	row2.add_child(UiKit.make_label("血量 %", 12, UiKit.COL_DIM))
	health = UiKit.make_spin(100, 1, 100, 1, 13)
	health.custom_minimum_size = Vector2(74, 30)
	row2.add_child(health)
	stationary = UiKit.make_check("靶标（地面静止、飞机飞行、不还击）", false)
	stationary.add_theme_font_size_override("font_size", 13)
	row2.add_child(stationary)

	var spawn_grid := GridContainer.new()
	spawn_grid.columns = 2
	spawn_grid.add_theme_constant_override("h_separation", 6)
	spawn_grid.add_theme_constant_override("v_separation", 6)
	spawn_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sb.add_child(spawn_grid)

	var spawn_btn := _add_button(spawn_grid, "生成所选单位", "SpawnUnit", func():
		if choices.selected < 0 or choices.selected >= ids.size(): return
		_remember_choice(choices.selected)
		command("spawn", {"id": ids[choices.selected], "count": int(count.value), "side": "ally" if side.selected == 0 else "enemy", "rank": rank.selected, "health": health.value, "stationary": stationary.button_pressed}))
	spawn_btn.add_theme_stylebox_override("normal", UiKit.panel_style(Color(0.14, 0.28, 0.42), UiKit.COL_ACCENT, 4, 1, 8))
	_add_button(spawn_grid, "生成所选方全阵营（各 1）", "SpawnFaction", func():
		command("faction", {"side": "ally" if side.selected == 0 else "enemy", "rank": rank.selected, "health": health.value, "stationary": stationary.button_pressed}))
	_add_button(spawn_grid, "生成测试靶标（全 RA3）", "SpawnTargets", func(): command("targets"))
	_add_button(spawn_grid, "快捷：未来坦克 + 先锋炮艇", "SpawnExpansion", func():
		var results: Array[String] = []
		for id in ["R3FUTURE", "R3HARBINGER"]:
			results.append(GM.cmd_unit_tools({"action": "spawn", "id": id, "side": "ally", "count": 1}))
		if notify.is_valid(): notify.call("\n".join(results)))

	# 卡片 2：选中单位调控
	var select_card := _make_card("选中单位调控（作用于当前框选）", UiKit.COL_GOLD)
	select_card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	columns.add_child(select_card)
	var tb: VBoxContainer = select_card.get_meta("body")

	var sel_grid := GridContainer.new()
	sel_grid.columns = 2
	sel_grid.add_theme_constant_override("h_separation", 6)
	sel_grid.add_theme_constant_override("v_separation", 6)
	sel_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tb.add_child(sel_grid)

	_add_button(sel_grid, "应用上方血量 %", "SetHealth", func(): command("health", {"health": health.value}))
	_add_button(sel_grid, "一键升星（+1 级）", "PromoteOnce", func(): command("promote"))
	_add_button(sel_grid, "应用上方军衔", "SetRank", func(): command("rank", {"rank": rank.selected}))
	_add_button(sel_grid, "重置冷却／补满弹药", "ResetCooldown", func(): command("reset"))
	_add_button(sel_grid, "停止并禁自动开火", "StopUnits", func(): command("stop"))
	var del_btn := _add_button(sel_grid, "删除选中单位", "DeleteSelected", func(): command("delete"))
	del_btn.add_theme_stylebox_override("normal", UiKit.panel_style(Color(0.24, 0.13, 0.14), Color(0.75, 0.36, 0.36), 4, 1, 8))

	var clear_btn := _add_button(tb, "清除本局全部 GM 生成单位", "ClearSpawns", func(): command("clear"))
	clear_btn.add_theme_stylebox_override("normal", UiKit.panel_style(Color(0.20, 0.15, 0.12), Color(0.68, 0.46, 0.30), 4, 1, 8))

	if not GM.has_battle_tools():
		var lab_btn := _add_button(self, "进入单位测试场（无 AI、无胜负结算、自动打开 GM）", "LaunchUnitLab", func():
			BattleRequest.configure_skirmish(MatchRules.EXTENDED, {"map_size": 3200, "starting_funds": 50000, "country": "美国", "enemy_base": "allied", "difficulty": 0, "fog_of_war": false, "gm_unit_lab": true})
			load("res://scripts/ui/battle_loading.gd").open(get_tree()))
		lab_btn.custom_minimum_size = Vector2(0, 38)
		lab_btn.add_theme_font_size_override("font_size", 15)
		lab_btn.add_theme_stylebox_override("normal", UiKit.panel_style(Color(0.12, 0.26, 0.22), UiKit.COL_OK, 5, 1, 10))

func _make_card(title: String, title_color: Color) -> PanelContainer:
	var card := UiKit.make_panel(Color(0.085, 0.105, 0.145, 0.96), Color(0.22, 0.34, 0.48, 0.85), 6, 1, 10)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 6)
	vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	card.add_child(vb)
	vb.add_child(UiKit.make_label(title, 14, title_color))
	vb.add_child(UiKit.divider())
	card.set_meta("body", vb)
	return card

func _add_button(parent: Node, text: String, id: String, callback: Callable) -> Button:
	var item := UiKit.make_button(text, 13)
	item.name = id
	item.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	item.pressed.connect(callback)
	parent.add_child(item)
	return item

func _remember_choice(index: int) -> void:
	if index < 0 or index >= ids.size(): return
	var prefs := ConfigFile.new()
	prefs.set_value("picker", "unit_id", ids[index])
	var error := prefs.save(PREFERENCES)
	if error != OK: push_warning("GM 单位选择保存失败：" + error_string(error))

func _restore_choice() -> void:
	if not is_visible_in_tree(): return
	search.clear()
	_filter("")
	var prefs := ConfigFile.new()
	if prefs.load(PREFERENCES) != OK: return
	var index := ids.find(str(prefs.get_value("picker", "unit_id", "")))
	if not ids.is_empty(): choices.select(maxi(0, index))

func _filter(query: String) -> void:
	var previous := ids[choices.selected] if choices.selected >= 0 and choices.selected < ids.size() else ""
	ids.clear()
	choices.clear()
	for data: Dictionary in GameData.units:
		if str(data.get("id", "")) in GameData.FieldCommission.HIDDEN: continue
		var id := str(data.get("id", ""))
		var label: String = "%s · %s" % [str(data.get("name", id)), id]
		if query.strip_edges().is_empty() or query.strip_edges().to_lower() in label.to_lower():
			ids.append(id)
			choices.add_item(label)
	if ids.has(previous): choices.select(ids.find(previous))

func button(text: String, id: String, callback: Callable) -> void:
	_add_button(self, text, id, callback)

func command(action: String, extra: Dictionary = {}) -> void:
	var request := extra.duplicate()
	request.action = action
	if notify.is_valid():
		notify.call(GM.cmd_unit_tools(request))
	else:
		GM.cmd_unit_tools(request)
