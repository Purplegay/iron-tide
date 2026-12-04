extends Node

const Tech = preload("res://scripts/rules/production_technology.gd")
const TreeView = preload("res://scripts/ui/technology_tree.gd")
const Supplies = preload("res://scripts/rules/cnc4_supplies.gd")
const EngHarvest = preload("res://scripts/rules/cnc4_engineer_harvest.gd")
const Counters = preload("res://scripts/world/battle_call_counters.gd")

var passed := 0
var failed := 0

func check(ok: bool, label: String) -> void:
	if ok:
		passed += 1
	else:
		failed += 1
		print("FAIL: ", label)

func _frames(n := 4) -> void:
	for _i in n:
		await get_tree().process_frame

func _path_calls() -> int:
	return int(Counters.buckets[14][0])

func _reset_path_calls() -> void:
	Counters.start(1)

func _find_open_point(w, center: Vector2, min_dist: float, max_dist: float, base_rects: Array[Rect2], inside_base: bool) -> Vector2:
	for r: float in [min_dist, (min_dist + max_dist) * 0.5, max_dist]:
		for i in 16:
			var a := float(i) * TAU / 16.0
			var p: Vector2 = center + Vector2(cos(a), sin(a)) * r
			if p.x < 120.0 or p.y < 120.0 or p.x > w.map_size - 120.0 or p.y > w.map_size - 120.0:
				continue
			if w.path_service != null and w.path_service.in_water(p):
				continue
			if EngHarvest.point_in_rects(p, base_rects) != inside_base:
				continue
			return p
	return Vector2.INF

func _begin_gdi_battle(mode: String):
	BattleRequest.configure_skirmish(mode, {
		"country": "GDI (C&C4)",
		"enemy_country": "GDI (C&C4)",
		"map_layout": "coast",
		"map_size": 3200,
		"starting_funds": 25000,
		"opening": "prebuilt",
		"fog_of_war": false,
		"cnc4_crawler_class": "offense",
	})
	var screen = load("res://scenes/battle.tscn").instantiate()
	add_child(screen)
	return screen

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	await _frames(2)

	# ==================== 1. 科技树研究、持久化、开关与 UI 校验 ====================
	MetaProgress.reset_save()
	GM.unlock_production_tech = false
	var tid := Tech.GDI_ENGINEER_AUTO_TIBERIUM
	var def := MetaProgress.technology_definition(tid)
	check(not def.is_empty() and int(def.get("cost", 0)) == 40 and str(def.get("currency", "")) == "cores", "tech definition registered with 40 cores cost")

	MetaProgress.currency.cores = 39.0
	var ui = TreeView.new()
	add_child(ui)
	await _frames(2)
	check(ui.cards.has(tid), "technology_tree creates card for gdi_engineer_auto_tiberium")
	check(ui.cards[tid].button.disabled and "还差 1" in ui.cards[tid].status.text, "unaffordable card shows exact core shortage")
	MetaProgress.currency.cores = 40.0
	ui.refresh()
	check(not ui.cards[tid].button.disabled, "card enables when affordable")
	ui.cards[tid].button.pressed.emit()
	check(MetaProgress.technology_owned(tid) and MetaProgress.technology_active(tid) and MetaProgress.balance("cores") == 0.0, "research unlocks permanently and spends 40 cores")
	ui.cards[tid].button.pressed.emit()
	check(MetaProgress.unlocked_technologies.count(tid) == 1 and MetaProgress.balance("cores") == 0.0, "repeat click cannot double-charge")
	MetaProgress.unlocked_technologies.clear()
	MetaProgress.load_save()
	check(MetaProgress.technology_owned(tid) and MetaProgress.technology_active(tid), "unlock persists across save reload")
	check(MetaProgress.set_effect_enabled("tech", tid, "", false) and not MetaProgress.technology_active(tid), "toggle off disables tech without losing ownership")
	BattleRequest.freeze_combat_context()
	check(not BattleRequest.combat_context.get("technologies", []).has(tid), "disabled tech excluded from new match context")
	check(MetaProgress.set_effect_enabled("tech", tid, "", true) and MetaProgress.technology_active(tid), "toggle on re-enables tech")
	ui.free()
	await _frames(2)

	# 真实科技树页面可达性
	var page = load("res://scenes/technology.tscn").instantiate()
	add_child(page)
	await _frames(4)
	check(page.technology_tree.cards.has(tid) and page.technology_body.visible, "real technology page exposes new tech card")
	for dim in [Vector2i(1280, 720), Vector2i(1600, 900)]:
		get_window().size = dim
		await _frames(3)
		var card: Dictionary = page.technology_tree.cards[tid]
		page.technology_body.ensure_control_visible(card.button)
		await _frames(3)
		check(card.button.is_visible_in_tree() and get_viewport().get_visible_rect().encloses(card.button.get_global_rect()), "new tech card button reachable at " + str(dim))
	page.free()
	await _frames(2)

	# ==================== 2. 经典模式 / 未解锁门禁验证 ====================
	var classic_screen = _begin_gdi_battle(MatchRules.RA2)
	await _frames(3)
	var cw = classic_screen.battle
	check(not cw.production_technology.is_unlocked(tid, "ally") and not EngHarvest.enabled_for(cw, "ally"), "RA2 classic mode excludes gdi_engineer_auto_tiberium")
	classic_screen.queue_free()
	await _frames(3)

	MetaProgress.set_effect_enabled("tech", tid, "", false)
	var locked_screen = _begin_gdi_battle(MatchRules.EXTENDED)
	await _frames(3)
	var lw = locked_screen.battle
	var lroot := Cnc4Progression._root(lw)
	Supplies.tick(lw, lroot, 0.25)
	var lground: Dictionary = lroot[Supplies.KEY]
	var lrects := EngHarvest.own_base_rects(lw, "ally")
	var lhome: Vector2 = lground.homes["ally"]
	var lc_pos := _find_open_point(lw, lhome, 220.0, 320.0, lrects, true)
	var le_pos := _find_open_point(lw, lhome, 140.0, 220.0, lrects, true)
	lground.drops = [{"pos": lc_pos, "kind": "green"}]
	var leng = lw.spawn_unit("C4GDI_ENGINEER", "ally", le_pos, null, false, false)
	_reset_path_calls()
	for _t in 15:
		Supplies.tick(lw, lroot, 0.2)
	check(not leng.has_move_order and _path_calls() == 0, "locked tech dispatches nothing and does 0 pathfinding calls")
	locked_screen.queue_free()
	await _frames(3)

	# ==================== 3. 完整自采机制 + 1s 周期 + 基地范围 + 寻路优化验证 ====================
	MetaProgress.set_effect_enabled("tech", tid, "", true)
	var screen = _begin_gdi_battle(MatchRules.EXTENDED)
	await _frames(3)
	var w = screen.battle
	w.process_mode = Node.PROCESS_MODE_DISABLED # 手动驱动 tick 以便精确统计调用次数与时序
	check(w.production_technology.is_unlocked(tid, "ally") and EngHarvest.enabled_for(w, "ally"), "extended battle activates gdi_engineer_auto_tiberium")

	var root := Cnc4Progression._root(w)
	Supplies.tick(w, root, 0.05)
	var ground: Dictionary = root[Supplies.KEY]
	check(ground.homes.has("ally"), "GDI skirmish initializes ally return home")
	var home_pos: Vector2 = ground.homes["ally"]
	var base_rects := EngHarvest.own_base_rects(w, "ally")
	check(not base_rects.is_empty(), "ally own base rects non-empty with crawler")

	# 3a) 零工程师时，即使基地内有水晶也不寻路
	var in_base_c1 := _find_open_point(w, home_pos, 240.0, 340.0, base_rects, true)
	var in_base_c2 := Vector2.INF
	for offset in [Vector2(260, -220), Vector2(-260, -200), Vector2(260, 200), Vector2(-260, 200)]:
		var cand := _find_open_point(w, home_pos + offset, 60.0, 180.0, base_rects, true)
		if cand.is_finite() and cand.distance_to(in_base_c1) >= 140.0:
			in_base_c2 = cand
			break
	var out_base_c := Vector2.INF
	for anchor in [Vector2(w.map_size * 0.72, w.map_size * 0.28), Vector2(w.map_size * 0.75, w.map_size * 0.55), Vector2(w.map_size * 0.50, w.map_size * 0.25)]:
		var cand := _find_open_point(w, anchor, 40.0, 240.0, base_rects, false)
		if cand.is_finite():
			out_base_c = cand
			break
	check(in_base_c1.is_finite() and in_base_c2.is_finite() and out_base_c.is_finite(), "found valid in-base and out-of-base test points (%s, %s, %s)" % [str(in_base_c1), str(in_base_c2), str(out_base_c)])
	ground.drops = [{"pos": in_base_c1, "kind": "green"}]
	ground["auto_eng_acc"] = 0.0
	_reset_path_calls()
	for _t in 3:
		EngHarvest.tick(w, ground, 1.0)
	check(_path_calls() == 0, "0 engineers -> 0 pathfinding calls")

	# 3b) 基地内工程师 + 0 水晶 -> 0 寻路
	var eng1_pos := _find_open_point(w, home_pos, 150.0, 220.0, base_rects, true)
	var eng1 = w.spawn_unit("C4GDI_ENGINEER", "ally", eng1_pos, null, false, false)
	check(w._gdi_engineers_for_side("ally").has(eng1), "battle indexes ally C4GDI_ENGINEER")
	ground.drops = []
	ground["auto_eng_acc"] = 0.0
	_reset_path_calls()
	for _t in 3:
		EngHarvest.tick(w, ground, 1.0)
	check(not eng1.has_move_order and _path_calls() == 0, "0 crystals -> 0 pathfinding calls")

	# 3c) 基地外水晶（即使基地内工程师空闲）-> 不采且 0 寻路
	ground.drops = [{"pos": out_base_c, "kind": "blue"}]
	ground["auto_eng_acc"] = 0.0
	_reset_path_calls()
	EngHarvest.tick(w, ground, 1.0)
	check(not eng1.has_move_order and _path_calls() == 0, "out-of-base crystal ignored with 0 pathfinding calls")

	# 3d) 基地外前线工程师（即使基地内有水晶）-> 不拉回且 0 寻路
	eng1.global_position = out_base_c + Vector2(90, 0)
	ground.drops = [{"pos": in_base_c1, "kind": "green"}]
	ground["auto_eng_acc"] = 0.0
	_reset_path_calls()
	EngHarvest.tick(w, ground, 1.0)
	check(not eng1.has_move_order and _path_calls() == 0, "frontline out-of-base engineer not pulled back (0 pathfinding)")

	# 3e) 1 秒定时门控：累计 0.9s 不触发寻路，满 1.0s 触发且仅 1 次 path_for_unit（无二次寻路）
	eng1.global_position = eng1_pos
	ground.drops = [{"pos": in_base_c1, "kind": "green"}]
	ground["auto_eng_acc"] = 0.0
	_reset_path_calls()
	for _i in 9:
		EngHarvest.tick(w, ground, 0.1)
	check(not eng1.has_move_order and _path_calls() == 0, "0.9s elapsed triggers 0 checks and 0 pathfinding calls")
	EngHarvest.tick(w, ground, 0.11)
	check(eng1.has_move_order and eng1.special.has(EngHarvest.STATE_KEY) and str(eng1.special[EngHarvest.STATE_KEY].phase) == "pickup", "1.0s elapsed dispatches idle in-base engineer to pickup crystal")
	check(_path_calls() == 1, "single precomputed path passed to order_move -> exact 1 path_for_unit call (got %d)" % _path_calls())

	# 3f) 重复认领防护：第二名空闲工程师在只有 1 颗水晶时不被派去抢同一颗
	var eng2 = w.spawn_unit("C4GDI_ENGINEER", "ally", eng1_pos + Vector2(28, 12), null, false, false)
	_reset_path_calls()
	EngHarvest.tick(w, ground, 1.0)
	check(not eng2.has_move_order and _path_calls() == 0, "second idle engineer does not duplicate-claim crystal (0 pathfinding)")

	# 3g) 多颗水晶分派：新增第二颗水晶后，第二名工程师认领第二颗
	ground.drops.append({"pos": in_base_c2, "kind": "blue"})
	_reset_path_calls()
	EngHarvest.tick(w, ground, 1.0)
	check(eng2.has_move_order and eng2.special.has(EngHarvest.STATE_KEY) and eng2.special[EngHarvest.STATE_KEY].target == in_base_c2, "second idle engineer claims distinct second crystal")
	check(_path_calls() == 1, "second engineer dispatch uses exact 1 path_for_unit call (got %d)" % _path_calls())

	# 3h) 目标水晶被他人抢先拾取 -> 下一秒自动停下并清标不白跑
	ground.drops.erase(ground.drops[1]) # 移除 in_base_c2
	_reset_path_calls()
	EngHarvest.tick(w, ground, 1.0)
	check(not eng2.has_move_order and not eng2.special.has(EngHarvest.STATE_KEY) and _path_calls() == 0, "stolen crystal stops auto-walking engineer cleanly")

	# 3i) 完整闭环：拾取水晶 -> 立即自动返航 -> 到达返还区交付并获得升级点 + 自动停稳
	var pts_before := int(Cnc4Progression.Commander.side_state(w, "ally").get("points", 0))
	eng1.global_position = in_base_c1
	ground.clock = 0.0
	_reset_path_calls()
	Supplies.tick(w, root, 0.25)
	check(eng1.special.get("cnc4_crystal", "") == "green", "engineer picks up green crystal")
	check(eng1.has_move_order and eng1.special.has(EngHarvest.STATE_KEY) and str(eng1.special[EngHarvest.STATE_KEY].phase) == "return", "pickup immediately dispatches return to home zone")
	check(_path_calls() == 1, "instant return dispatch uses exact 1 path_for_unit call (got %d)" % _path_calls())
	eng1.global_position = home_pos + Vector2(60, 0)
	Supplies.tick(w, root, 0.25)
	var pts_after := int(Cnc4Progression.Commander.side_state(w, "ally").get("points", 0))
	check(not eng1.special.has("cnc4_crystal") and not eng1.special.has(EngHarvest.STATE_KEY) and not eng1.has_move_order and pts_after > pts_before, "delivery awards upgrade points and resets engineer to idle")

	# 3j) 玩家手动指令优先 + 坚守(Hold Position) + 正在维修时不打断
	ground.drops = [{"pos": in_base_c1, "kind": "green"}]
	eng1.global_position = eng1_pos
	eng1.hold_position = true
	eng2.hold_position = true
	_reset_path_calls()
	EngHarvest.tick(w, ground, 1.0)
	check(not eng1.has_move_order and _path_calls() == 0, "hold_position prevents auto-harvest")
	eng1.hold_position = false
	eng1.special["cnc4_ability"] = {"healed_recently": true}
	_reset_path_calls()
	EngHarvest.tick(w, ground, 1.0)
	check(not eng1.has_move_order and _path_calls() == 0, "actively repairing engineer is not pulled away")
	eng1.special["cnc4_ability"].erase("healed_recently")
	# 手动移动指令清除 cnc4_auto_harvest 且不被自动采晶覆盖
	var manual_dest := in_base_c2
	EngHarvest.tick(w, ground, 1.0)
	check(eng1.special.has(EngHarvest.STATE_KEY), "idle engineer resumes auto-harvest after repair finishes")
	eng1.order_move(manual_dest)
	check(not eng1.special.has(EngHarvest.STATE_KEY) and eng1.has_move_order, "manual order_move immediately clears auto-harvest tag")
	var saved_move_target: Vector2 = eng1.move_target
	_reset_path_calls()
	EngHarvest.tick(w, ground, 1.0)
	check(eng1.move_target == saved_move_target and not eng1.special.has(EngHarvest.STATE_KEY) and _path_calls() == 0, "manual move order is never overwritten by auto-harvest")

	# 3k) 不可达水晶退避缓存：阻断位置仅探路 1 次，5 秒退避期内 0 次寻路
	eng1.order_stop(false)
	eng1.global_position = eng1_pos
	var blocked_pos := Vector2.INF
	if not w.water_rects.is_empty():
		var wr: Rect2 = w.water_rects[0]
		# 寻找落在基地范围内或把临时基地扩到水面附近
		blocked_pos = wr.get_center()
		# 在水面中心放一颗水晶并临时用额外建筑或仅测不可达位置
	# 用真实障碍/水域测试：在 base_rects 内注入一块水域并刷新 path_service
	var water_spot := _find_open_point(w, home_pos, 260.0, 360.0, base_rects, true)
	if water_spot.is_finite() and w.path_service != null:
		var test_water := Rect2(water_spot - Vector2(120, 120), Vector2(240, 240))
		var orig_water: Array = w.water_rects.duplicate()
		w.water_rects.append(test_water)
		w.path_service.set_water(w.water_rects)
		ground.drops = [{"pos": water_spot, "kind": "green"}]
		ground["auto_eng_acc"] = 0.0
		_reset_path_calls()
		EngHarvest.tick(w, ground, 1.0)
		var first_calls := _path_calls()
		check(first_calls == 1 and not eng1.has_move_order, "unreachable in-base crystal probes path once and refuses invalid move (calls=%d)" % first_calls)
		_reset_path_calls()
		for _b in 4:
			EngHarvest.tick(w, ground, 1.0)
		check(_path_calls() == 0, "unreachable crystal backoff suppresses A* for 4s (calls=%d)" % _path_calls())
		# 恢复水域，epoch 变化后自动失效退避并可重新寻路
		w.water_rects = orig_water
		w.path_service.set_water(w.water_rects)
		_reset_path_calls()
		EngHarvest.tick(w, ground, 1.0)
		check(_path_calls() == 1 and eng1.has_move_order, "terrain epoch change invalidates unreachable cache immediately (calls=%d)" % _path_calls())

	# 3l) 存读档兼容性验证
	w.process_mode = Node.PROCESS_MODE_INHERIT
	var snap := BattleSaves.save_slot(w, "slot10")
	check(snap.ok and BattleSaves.prepare_load("slot10").ok, "save mid auto-harvest succeeds (%s)" % str(snap.get("reason", "")))
	if snap.ok:
		BattleSaves.restore_pending(w)
		w.paused = false
		get_tree().paused = false
		check(w.production_technology.is_unlocked(tid, "ally"), "restored battle retains gdi_engineer_auto_tiberium")

	Counters.stop(1)
	print("CNC4_ENG_HARVEST_SUMMARY passed=%d failed=%d" % [passed, failed])
	screen.queue_free()
	await _frames(2)
	get_tree().quit(0 if failed == 0 else 1)
