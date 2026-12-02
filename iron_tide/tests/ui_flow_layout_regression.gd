extends Node
## 全仓 UI 横排操作组与 HFlowContainer 多分辨率无头布局回归测试。

var stage: SubViewport
var checks: int = 0
var failed: int = 0

func check(ok: bool, msg: String) -> void:
	checks += 1
	if not ok:
		failed += 1
		push_error("FAIL: " + msg)

func _settle(frames := 5) -> void:
	for _i in frames:
		await get_tree().process_frame

func _mount(node: Control, res: Vector2i) -> void:
	stage.size = res
	node.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)
	node.position = Vector2.ZERO
	node.size = Vector2(res)

func _assert_single_horizontal_row(nodes: Array[Control], vp: Rect2, label: String) -> void:
	check(nodes.size() >= 2, label + " has >=2 visible controls")
	if nodes.size() < 2:
		return
	var r0 := nodes[0].get_global_rect()
	var cy0 := r0.position.y + r0.size.y * 0.5
	var prev_end_x := -1e9
	for n in nodes:
		var r := n.get_global_rect()
		var cy := r.position.y + r.size.y * 0.5
		check(absf(cy - cy0) <= 6.0, "%s stays on one horizontal row (%s vs cy0=%.1f)" % [label, str(r), cy0])
		check(r.position.x >= prev_end_x - 1.0, "%s ordered left-to-right without overlap (%s after %.1f)" % [label, str(r), prev_end_x])
		check(r.end.x <= vp.end.x + 1.5 and r.end.y <= vp.end.y + 1.5, "%s stays inside viewport %s (rect=%s)" % [label, str(vp), str(r)])
		prev_end_x = r.end.x

func _row_buckets(nodes: Array[Control]) -> Array[Array]:
	var rows: Array[Array] = []
	for c in nodes:
		var r := c.get_global_rect()
		var cy := r.position.y + r.size.y * 0.5
		var placed := false
		for row in rows:
			var rr: Rect2 = (row[0] as Control).get_global_rect()
			var rcy := rr.position.y + rr.size.y * 0.5
			var y_overlap := minf(r.end.y, rr.end.y) - maxf(r.position.y, rr.position.y)
			if absf(cy - rcy) <= 12.0 or y_overlap >= minf(r.size.y, rr.size.y) * 0.45:
				row.append(c)
				placed = true
				break
		if not placed:
			rows.append([c])
	return rows

func _assert_no_stacked_hflows(root: Control, label: String) -> void:
	for fc in root.find_children("*", "HFlowContainer", true, false):
		var c := fc as HFlowContainer
		if not c.is_visible_in_tree():
			continue
		var vis: Array[Control] = []
		for ch in c.get_children():
			if ch is Control and (ch as Control).is_visible_in_tree() and (ch as Control).size.x > 0.5:
				vis.append(ch as Control)
		if vis.size() >= 2:
			var rows := _row_buckets(vis)
			check(rows.size() < vis.size(), "%s HFlowContainer %s must not collapse into vertical stack (%d children -> %d rows)" % [label, c.name, vis.size(), rows.size()])

func _ready() -> void:
	if not OS.get_user_data_dir().contains("CodexIronTideValidation"):
		push_error("Must run under isolated CodexIronTideValidation APPDATA")
		get_tree().quit(2)
		return

	var watchdog := Timer.new()
	watchdog.wait_time = 60.0
	watchdog.one_shot = true
	watchdog.timeout.connect(func():
		push_error("WATCHDOG TIMEOUT")
		get_tree().quit(3))
	add_child(watchdog)
	watchdog.start()

	MetaProgress.reset_save()
	MetaProgress.currency = {"credits": 150000.0, "cores": 5000.0, "diamonds": 12000.0}
	MetaProgress.academy["tickets"] = 3
	MetaProgress.academy["card_shards"] = 250
	MetaProgress.academy["victory_shards"] = 20
	MetaProgress.academy["skin_ticket"] = 2
	MetaProgress.yuriko_school["met"] = true
	MetaProgress.yuriko_school["affinity"] = 30
	MetaProgress.yuriko_school["gifts"] = {"cola": 2}
	# 解锁一张雷铸专属卡以验证含“升级”按钮的 3 按钮奖励行也能单行横排
	var leizhu_cards: Array = preload("res://scripts/rules/expansion_contracts.gd").cards()["TTNK"]
	if not MetaProgress.unlocked_skills.has(str(leizhu_cards[0])):
		MetaProgress.unlocked_skills.append(str(leizhu_cards[0]))
	MetaProgress.save()

	stage = SubViewport.new()
	stage.size = Vector2i(1600, 900)
	add_child(stage)

	var resolutions := [Vector2i(1280, 720), Vector2i(1600, 900), Vector2i(1920, 1080)]

	# 1. MetaScreen：技能抽卡（纯钻石 + 混合支付）、商店碎片兑换、英雄契约奖励卡
	var meta: Control = load("res://scenes/meta.tscn").instantiate()
	stage.add_child(meta)
	meta.set_process(false)
	for res in resolutions:
		var vp := Rect2(Vector2.ZERO, Vector2(res))
		_mount(meta, res)
		# 1a. 技能抽卡（纯钻石 / 混合支付）
		meta._set_page("pool")
		for ticket_count in [0, 3, 10]:
			MetaProgress.academy["tickets"] = ticket_count
			meta.pool_view.refresh()
			await _settle(4)
			var dc: Control = meta.pool_view.find_child("DrawControls", true, false)
			check(dc is HBoxContainer, "DrawControls is HBoxContainer (%s, tickets=%d)" % [str(res), ticket_count])
			var draw_btns: Array[Control] = [
				meta.pool_view.find_child("FreeDailySkill", true, false) as Control,
				meta.pool_view.find_child("DrawSkill", true, false) as Control,
				meta.pool_view.find_child("DrawTen", true, false) as Control,
			]
			_assert_single_horizontal_row(draw_btns, vp, "SkillPool DrawControls(%s, tickets=%d)" % [str(res), ticket_count])
			_assert_no_stacked_hflows(meta.pool_view, "SkillPool(%s, tickets=%d)" % [str(res), ticket_count])

		# 1b. 商店碎片兑换按钮横排
		meta._set_page("shop")
		await _settle(4)
		var shop_row: Control = meta.shop_body.find_child("ShopExchangeRow", true, false)
		check(shop_row != null, "ShopExchangeRow exists at " + str(res))
		if shop_row != null:
			var ex_btns: Array[Control] = []
			for ch in shop_row.get_children():
				if ch is Button:
					ex_btns.append(ch as Control)
			_assert_single_horizontal_row(ex_btns, vp, "MetaShop ExchangeRow(%s)" % str(res))

		# 1c. 英雄契约奖励卡操作按钮行（含 2 按钮与 3 按钮含升级）
		meta._set_page("heroes")
		meta.heroes._select_hero("TTNK")
		meta.heroes.set_subpage("contract")
		await _settle(5)
		for cid in leizhu_cards:
			var act_row: Control = meta.heroes.find_child("RewardActions_" + str(cid), true, false)
			check(act_row != null, "HeroContract RewardActions_%s exists at %s" % [str(cid), str(res)])
			if act_row != null:
				var rbtns: Array[Control] = []
				for ch in act_row.get_children():
					if ch is Button:
						rbtns.append(ch as Control)
				_assert_single_horizontal_row(rbtns, vp, "HeroContract RewardActions_%s(%s)" % [str(cid), str(res)])
		_assert_no_stacked_hflows(meta, "MetaHeroes(%s)" % str(res))
	meta.queue_free()
	await _settle(3)

	# 2. YurikoSchool：好感升级浮窗 3 按钮单行且不掉出屏幕底边 + 礼物行单行横排
	var ys: Control = load("res://scenes/yuriko_school.tscn").instantiate()
	stage.add_child(ys)
	for res in resolutions:
		var vp := Rect2(Vector2.ZERO, Vector2(res))
		_mount(ys, res)
		ys.hub(4)
		await _settle(5)
		var aff_row: Control = ys.stage.find_child("AffinityChoices", true, false)
		check(aff_row is HBoxContainer, "Yuriko AffinityChoices is HBoxContainer at " + str(res))
		if aff_row != null:
			var aff_btns: Array[Control] = []
			for ch in aff_row.get_children():
				if ch is Button:
					aff_btns.append(ch as Control)
			_assert_single_horizontal_row(aff_btns, vp, "Yuriko AffinityChoices(%s)" % str(res))
		var dock: Control = ys.stage.find_child("AffinityChoicesDock", true, false)
		if dock != null:
			var dr := dock.get_global_rect()
			check(dr.end.y <= vp.end.y + 1.5 and dr.end.x <= vp.end.x + 1.5, "Yuriko AffinityChoicesDock fits viewport at %s (rect=%s)" % [str(res), str(dr)])
		for gid: String in ys.give_buttons:
			var gb: Button = ys.give_buttons[gid]
			var bb: Button = ys.buy_buttons[gid]
			check(bb.icon != null and (bb.text.contains("加价") or bb.text.contains("降价")) and bb.text.contains("战略核心"), "Yuriko GiftRow_%s buy button preserves cost icon & quote" % gid)
			_assert_single_horizontal_row([gb, bb], Rect2(Vector2.ZERO, Vector2(res.x, 99999.0)), "Yuriko GiftRow_%s(%s)" % [gid, str(res)])
		_assert_no_stacked_hflows(ys, "YurikoSchool(%s)" % str(res))
	ys.queue_free()
	await _settle(3)

	# 3. ExpeditionScreen：开局页与 5 个营地页签无折叠成竖排的 HFlowContainer
	Expedition.state = {}
	var exp_ui: Control = load("res://scenes/expedition.tscn").instantiate()
	stage.add_child(exp_ui)
	var opening: Dictionary = exp_ui.opening.duplicate(true)
	Expedition.start("美国", "", 12345, opening)
	var st: Dictionary = Expedition.state.duplicate(true)
	st.stage = 12
	st.phase = "ready"
	st.supplies = 400
	st.kits = 2
	st["research"] = {"intel": 10}
	Expedition.commit(st)
	for res in [Vector2i(1280, 720), Vector2i(1600, 900)]:
		_mount(exp_ui, res)
		exp_ui.show_new = true
		exp_ui.build()
		exp_ui.resize_grids()
		await _settle(4)
		_assert_no_stacked_hflows(exp_ui, "ExpeditionOpening(%s)" % str(res))
		exp_ui.show_new = false
		for t in [0, 1, 2, 3, 4]:
			exp_ui.change_tab(t)
			exp_ui.resize_grids()
			await _settle(4)
			_assert_no_stacked_hflows(exp_ui, "ExpeditionTab%d(%s)" % [t, str(res)])
	exp_ui.queue_free()
	await _settle(3)

	print("UI_FLOW_LAYOUT_REGRESSION checks=%d failed=%d" % [checks, failed])
	get_tree().quit(0 if failed == 0 else 1)
