extends VBoxContainer
## C&C4 GDI 爬行者局内科技升级（T1 -> T2 -> T3）与自由换系（进攻/防御/支援）操作面板。
## 可挂载于展开爬行者基地（C4GDI_CRAWLER*）、移动爬行者（C4GDI_MCV*），以及指令甲板「建筑」页签。

var actor = null
var battle = null
var deck_mode := false
var status: Label
var tech_btn: Button
var tech_bar: ProgressBar
var unlock_hint: Label
var switch_btn: Button

func setup(target_actor) -> void:
	actor = target_actor
	battle = Cnc4Progression.world_of(target_actor)
	deck_mode = false
	_build_ui()

func setup_for_deck(target_battle) -> void:
	actor = null
	battle = target_battle
	deck_mode = true
	_build_ui()

func _build_ui() -> void:
	name = "Cnc4CrawlerPanel"
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	add_theme_constant_override("separation", 4 if deck_mode else 3)

	status = Label.new()
	status.add_theme_font_size_override("font_size", 12)
	status.add_theme_color_override("font_color", Color("8cd8ff"))
	status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	add_child(status)

	tech_btn = Button.new()
	tech_btn.name = "Cnc4TechUpgradeBtn"
	tech_btn.custom_minimum_size = Vector2(0, 40) if deck_mode else Vector2(240, 32)
	tech_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tech_btn.focus_mode = Control.FOCUS_NONE
	tech_btn.expand_icon = true
	tech_btn.add_theme_constant_override("icon_max_width", 24 if deck_mode else 26)
	if deck_mode:
		tech_btn.add_theme_font_size_override("font_size", 12)
		tech_btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
		tech_btn.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	tech_btn.pressed.connect(func():
		if not is_instance_valid(battle):
			return
		var st := Cnc4Progression.research_state(battle, "ally")
		if int(st.get("target", 0)) > 0:
			Cnc4Progression.resume_research(battle, "ally")
		else:
			Cnc4Progression.start_research(battle, "ally"))
	tech_btn.gui_input.connect(func(event):
		if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_RIGHT and event.pressed:
			if is_instance_valid(battle):
				Cnc4Progression.right_click_research(battle, "ally")
				accept_event())
	add_child(tech_btn)
	var research_menu := preload("res://scripts/ui/cnc4_commander_menu.gd").new()
	research_menu.battle = battle
	add_child(research_menu)

	tech_bar = ProgressBar.new()
	tech_bar.custom_minimum_size.y = 10
	add_child(tech_bar)

	if deck_mode:
		unlock_hint = Label.new()
		unlock_hint.name = "Cnc4TechUnlockHint"
		unlock_hint.add_theme_font_size_override("font_size", 11)
		unlock_hint.add_theme_color_override("font_color", Color("9ab5c7"))
		unlock_hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		add_child(unlock_hint)

	switch_btn = Button.new()
	switch_btn.name = "Cnc4ClassSwitchBtn"
	switch_btn.custom_minimum_size = Vector2(0, 34) if deck_mode else Vector2(240, 30)
	switch_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	switch_btn.focus_mode = Control.FOCUS_NONE
	switch_btn.expand_icon = true
	switch_btn.add_theme_constant_override("icon_max_width", 22 if deck_mode else 24)
	if deck_mode:
		switch_btn.add_theme_font_size_override("font_size", 12)
		switch_btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
		switch_btn.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var emblem_path := "res://assets/cnc4/gdi/gdi_emblem.png"
	if ResourceLoader.exists(emblem_path):
		switch_btn.icon = load(emblem_path)
	switch_btn.pressed.connect(func():
		if not is_instance_valid(battle):
			return
		var target_crawler := _resolve_crawler()
		if is_instance_valid(target_crawler):
			battle.request_cnc4_class_switch(target_crawler))
	add_child(switch_btn)

	_process(0.0)

func _resolve_crawler() -> Node:
	if not deck_mode:
		return actor as Node
	return Cnc4Progression.find_crawler(battle, "ally")

func _process(_delta: float) -> void:
	if not is_instance_valid(battle) or (not deck_mode and not is_instance_valid(actor)):
		queue_free()
		return
	var crawler := _resolve_crawler()
	var tier := Cnc4Progression.tech_tier(battle, "ally")
	var respawn := Cnc4Progression.respawn_left(battle, "ally")
	if is_instance_valid(crawler):
		var cls := Cnc4Progression.crawler_class_of(crawler)
		status.text = "GDI 爬行者 · %s · 当前 T%d 科技" % [Cnc4Progression.class_label(cls), tier]
	elif respawn > 0.05:
		status.text = "GDI 爬行者重构中（%ds）· 当前 T%d 科技" % [int(ceil(respawn)), tier]
	else:
		status.text = "GDI 科技 · 当前 T%d 科技（等待爬行者部署）" % tier

	var st := Cnc4Progression.research_state(battle, "ally")
	var target := int(st.get("target", 0))
	tech_bar.visible = target > 0
	if target > 0:
		var rule: Dictionary = Cnc4Progression.TIERS[target]
		var icon_p := str(rule.get("icon", ""))
		if ResourceLoader.exists(icon_p):
			tech_btn.icon = load(icon_p)
		tech_bar.value = clampf(float(st.get("elapsed", 0.0)) / maxf(0.1, float(st.get("total", 1.0))) * 100.0, 0.0, 100.0)
		var paused_flag := bool(st.get("paused", false))
		tech_btn.text = ("继续研发：" if paused_flag else "升级中：") + "%s  %d%%" % [str(rule.name), int(tech_bar.value)]
		tech_btn.disabled = not paused_flag
		tech_btn.tooltip_text = "右键暂停，再次右键取消并全额退回已付资金；左键继续。\n解锁单位：%s\n%s" % [str(rule.get("unlocks", "")), str(rule.summary)]
		if is_instance_valid(unlock_hint):
			unlock_hint.text = "T%d 解锁：%s" % [target, str(rule.get("unlocks", ""))]
	elif tier < 3:
		var next := tier + 1
		var rule: Dictionary = Cnc4Progression.TIERS[next]
		var icon_p := str(rule.get("icon", ""))
		if ResourceLoader.exists(icon_p):
			tech_btn.icon = load(icon_p)
		var cmd := Cnc4Progression.Commander.side_state(battle,"ally")
		var cost := int(Cnc4Progression.Commander.rules().upgrades["Upgrade_Tech_Up_Rank%d" % tier].points)
		tech_btn.text = "升级%s · %d 升级点（现有 %d）" % [str(rule.name),cost,int(cmd.get("points",0))]
		var reason := Cnc4Progression.start_research_reason(battle, "ally")
		tech_btn.disabled = not reason.is_empty()
		tech_btn.tooltip_text = reason if not reason.is_empty() else str(rule.summary)
		if is_instance_valid(unlock_hint):
			unlock_hint.text = "T%d 解锁：%s" % [next, str(rule.get("unlocks", ""))]
	else:
		var t3_icon := "res://assets/cnc4/gdi/ui/tech_t3.png"
		if ResourceLoader.exists(t3_icon):
			tech_btn.icon = load(t3_icon)
		tech_btn.text = "三级科技 (T3) 已满级"
		tech_btn.disabled = true
		tech_btn.tooltip_text = "已解锁全部爬行者 T2/T3 塔楼、泰坦双联激光、高阶单位与全军终极强化。"
		if is_instance_valid(unlock_hint):
			unlock_hint.text = "已解锁全部 T2 / T3 单位与全军终极强化"

	var trial := Cnc4Progression.Commander.trial(battle)
	if not trial.is_empty() and is_instance_valid(unlock_hint):
		var catalog = preload("res://scripts/rules/cnc4_commander_catalog.gd")
		unlock_hint.text += "\n本局试用 · %s系 · %s" % [catalog.CLASS_NAMES[trial["class"]],catalog.display_name(trial)]
	var sw_reason := Cnc4Progression.switch_reason(battle, crawler) if is_instance_valid(crawler) else ("爬行者重构中（剩余 %ds）" % int(ceil(respawn)) if respawn > 0.05 else "需要己方爬行者存活")
	var cd := Cnc4Progression.switch_cooldown_left(battle, "ally")
	if not is_instance_valid(crawler) and respawn > 0.05:
		switch_btn.text = "爬行者重构中（%ds）· 免费" % int(ceil(respawn))
	elif cd > 0.05:
		switch_btn.text = "自由切换职业（冷却 %ds）· 免费" % int(ceil(cd))
	else:
		switch_btn.text = "自由切换职业（进攻/防御/支援）· 免费"
	switch_btn.disabled = not sw_reason.is_empty()
	switch_btn.tooltip_text = sw_reason if not sw_reason.is_empty() else "免费：回收当前爬行者（退还队列费用）并重选进攻/防御/支援轨道空降；保留全部已造部队、防御工事与 T%d 科技等级（冷却 20s）。" % tier
