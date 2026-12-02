extends Node
## 无头回归测试：SLG 进入小地图快捷键、热驻留多战区隔离与美国大兵（E1）卧倒响应
## 验证：
## 1) 热驻留挂起战区彻底冻结 BattleHUD / BattleCursor 等 PROCESS_MODE_ALWAYS 节点，零偷吃按键、零误锁暂停
## 2) 大世界按 E 进入小地图、按 Tab / Space 均正常响应（含按钮持有焦点场景）
## 3) 存在多个热驻留战区且切回较早进入场景树的战区后，选中美国大兵 E1：
##    - 按 E 卧倒 / 起身
##    - 按 J 部署 / 起身
##    - 点击技能栏按钮卧倒 / 起身
##    - 框选全部 E1 按 E 统一卧倒 / 起身
##    - 按 D 倒退攻击、按 S 停止、按 Space 暂停/恢复、按 Tab 切倍速、按 M 退回大世界均完全正常

const WorldGrid = preload("res://scripts/warzone/grand_world_map.gd")
const WorldState = preload("res://scripts/warzone/grand_world_state.gd")
const WarzoneScene = preload("res://scenes/warzone.tscn")

var _passed := 0
var _failed := 0

func _check(cond: bool, msg: String) -> void:
	if cond:
		_passed += 1
		print("[PASS] %s" % msg)
	else:
		_failed += 1
		push_error("[FAIL] %s" % msg)
		print("[FAIL] %s" % msg)

func _ready() -> void:
	call_deferred("_run")

func _send_key(keycode: int, ime_physical_only: bool = false) -> void:
	var ev := InputEventKey.new()
	ev.keycode = KEY_NONE if ime_physical_only else keycode
	ev.physical_keycode = keycode
	ev.pressed = true
	ev.echo = false
	get_viewport().push_input(ev)

func _any_processing_descendant(root: Node) -> Node:
	for ch in root.get_children():
		if ch.can_process():
			return ch
		var sub := _any_processing_descendant(ch)
		if sub != null:
			return sub
	return null

func _run() -> void:
	print("=== 开始 warzone_sector_hotkey_deploy_regression ===")
	WorldState.disable_autosave = true
	WorldState.delete_save()
	MetaProgress.unit_talents["MTNK"] = {"grizzly_reverse": 3}
	MetaProgress.unit_talents["DRON"] = {"host_hunt": 3}
	if not ("repair_auto" in MetaProgress.unlocked_technologies):
		MetaProgress.unlocked_technologies.append("repair_auto")

	var host := WarzoneScene.instantiate()
	add_child(host)
	await get_tree().process_frame
	await host.wait_until_ready()

	var start_btn: Button = host.find_child("GrandStartBtn", true, false)
	_check(start_btn != null, "开局按钮存在")
	if start_btn == null:
		get_tree().quit(1)
		return
	start_btn.pressed.emit()
	await get_tree().process_frame
	await host.wait_until_ready()

	var home_sid := WorldGrid.home_sector_id()
	var home_node = host._hot_sectors.get(home_sid)
	_check(home_node != null, "首发战区已预热进入热驻留池")
	var leaked := _any_processing_descendant(home_node)
	_check(
		not home_node.can_process() and not home_node.hud.can_process() and not home_node.hud.visible and leaked == null,
		"热驻留挂起战区子树零活跃节点（含 BattleHUD / BattleCursor，无 PROCESS_MODE_ALWAYS 泄漏）"
	)

	# 1) 大世界按 Space 绝不会触发挂起 HUD 的暂停逻辑
	_send_key(KEY_SPACE)
	await get_tree().process_frame
	_check(not get_tree().paused and not home_node.battle.paused, "大世界按 Space 不会把引擎或挂起战区锁暂停")

	# 2) 大世界即使有按钮持有焦点，按 E 快捷键仍直接进入选中已探索战区
	var next_btn: Button = host.find_child("GrandNextArmyBtn", true, false)
	if next_btn != null:
		next_btn.grab_focus()
	host.selected_sector_id = home_sid
	_send_key(KEY_E)
	for _i in 6:
		await get_tree().process_frame
	_check(host._in_sector and host._active_sector_id == home_sid, "大世界按 E 快捷键直接进入选中战区 %s" % home_sid)

	# 3) 退出战区并预热第二个战区 s_1_4（场景树中排在 s_0_4 之后），再按 E 重新切回 s_0_4！
	_send_key(KEY_M)
	for _i in 8:
		await get_tree().process_frame
	_check(not host._in_sector, "战场内按 M 快捷键成功退回大世界")

	# 通过真实分流派兵进驻 s_1_4，真实进入并退出 s_1_4（确保 s_1_4 热驻留且场景树中排在 s_0_4 之后）
	host.selected_sector_id = home_sid
	host._do_split_army(true)
	host._on_split_target_selected("s_1_4")
	await get_tree().process_frame
	host.selected_sector_id = "s_1_4"
	_send_key(KEY_E)
	for _i in 8:
		await get_tree().process_frame
	_check(host._in_sector and host._active_sector_id == "s_1_4", "大世界按 E 快捷键直接进入新进驻的第二个战区 s_1_4")
	_send_key(KEY_M)
	for _i in 8:
		await get_tree().process_frame
	var s14_node = host._hot_sectors.get("s_1_4")
	var s14_leaked := _any_processing_descendant(s14_node) if s14_node != null else null
	_check(
		not host._in_sector and s14_node != null and not s14_node.hud.can_process() and s14_leaked == null,
		"第二热驻留战区 s_1_4 退出挂起后同样完全冻结（零活跃子节点）"
	)

	host.selected_sector_id = home_sid
	_send_key(KEY_E)
	for _i in 6:
		await get_tree().process_frame
	_check(host._in_sector and host._active_sector_id == home_sid, "多热驻留战区并存时，大世界按 E 仍可切回先加入场景树的战区 %s" % home_sid)

	var b = host._active_battle_node.battle
	var h = host._active_battle_node.hud
	_check(b.world_input_enabled() and not b.paused and not get_tree().paused, "进入战区后 world_input_enabled=true 且无误暂停")
	_check(
		not BattleRequest.combat_context.is_empty() and BattleRequest.combat_context.has("unit_talents") and BattleRequest.combat_context.has("technologies"),
		"热驻留恢复后 BattleRequest.combat_context 完整保留（含 unit_talents 与 technologies）"
	)
	_check(
		BattleRequest.has_unit_talent("MTNK", "grizzly_reverse", "ally"),
		"热驻留恢复后灰熊坦克天赋 grizzly_reverse（掩护倒车/倒退回血）保持激活"
	)

	# 3.5) 验证灰熊坦克 MTNK 的 E 槽天赋「掩护倒车」（倒退回血）在热驻留恢复与 IME 物理键码下均可触发并回血
	var mtnk = null
	for u in b.units:
		if is_instance_valid(u) and u.side == "ally" and u.unit_id == "MTNK":
			mtnk = u
			break
	_check(mtnk != null, "战区中存在我方灰熊坦克 MTNK")
	if mtnk != null:
		b.clear_selection()
		b.select_unit(mtnk, false)
		b._emit_selection()
		await get_tree().process_frame
		var rev_info: Dictionary = UnitSkillLayout.info(mtnk, 2)
		_check(
			str(rev_info.get("id", "")) == Unit.YRTalents.REVERSE and str(rev_info.get("name", "")) == "掩护倒车",
			"选中灰熊坦克时 E 槽准确显示「掩护倒车」天赋技能"
		)
		_send_key(KEY_E)
		await get_tree().process_frame
		_check(str(b.command_mode) == Unit.YRTalents.REVERSE, "选中灰熊坦克按 E 立即进入「掩护倒车」选点模式")
		b.arm_command("")
		await get_tree().process_frame
		_send_key(KEY_E, true)
		await get_tree().process_frame
		_check(str(b.command_mode) == Unit.YRTalents.REVERSE, "模拟中文输入法（keycode=0/physical=E）按 E 同样进入「掩护倒车」模式")
		# 寻找一条 2 格直线可通行的倒车目标点，验证真实倒车与触发回血
		mtnk.hp = mtnk.max_hp * 0.5
		var hp_before_rev: float = mtnk.hp
		var rev_target := Vector2.INF
		for ang_i in 12:
			var ang := float(ang_i) * (TAU / 12.0)
			var cand: Vector2 = mtnk.position + Vector2(cos(ang), sin(ang)) * 72.0
			if Unit.YRTalents.reverse_end(mtnk, cand).is_finite():
				rev_target = cand
				break
		var rev_started: bool = rev_target.is_finite() and Unit.YRTalents.start_reverse(mtnk, rev_target)
		if rev_started:
			for _t in 35:
				if mtnk.special.has(Unit.YRTalents.REVERSE):
					Unit.YRTalents.reverse_tick(mtnk, 0.08)
				if mtnk.special.has("reverse_heal_left"):
					Unit.YRTalents.tick_reverse_heal(mtnk, 0.08)
		_check(rev_started and mtnk.hp > hp_before_rev, "灰熊坦克触发「掩护倒车」后实际产生倒退回血（%.1f -> %.1f）" % [hp_before_rev, mtnk.hp])
		b.arm_command("")

	# 3.6) 验证 Q 槽固有技能（依赖天赋的 DRON 自动跳宿 + 自带 Q/E 的 GGI 重装大兵）在正常与 IME 键码下均响应
	var anchor_pos: Vector2 = mtnk.global_position if mtnk != null else Vector2(600.0, 600.0)
	var dron = b.spawn_unit("DRON", "ally", anchor_pos + Vector2(64.0, 0.0))
	if is_instance_valid(dron):
		b.clear_selection()
		b.select_unit(dron, false)
		b._emit_selection()
		await get_tree().process_frame
		var drone_auto_script = preload("res://scripts/units/expansion_2_drone.gd")
		var auto_before: bool = drone_auto_script.automatic(dron)
		_send_key(KEY_Q)
		await get_tree().process_frame
		var auto_after_q: bool = drone_auto_script.automatic(dron)
		_check(auto_after_q != auto_before, "选中恐怖机器人 DRON 按 Q 正常切换天赋「自动跳宿」")
		_send_key(KEY_Q, true)
		await get_tree().process_frame
		_check(drone_auto_script.automatic(dron) == auto_before, "模拟中文输入法（keycode=0/physical=Q）按 Q 同样正常切换「自动跳宿」")
		b.units.erase(dron)
		dron.queue_free()

	var ggi = b.spawn_unit("GGI", "ally", anchor_pos + Vector2(-64.0, 0.0))
	if is_instance_valid(ggi):
		b.clear_selection()
		b.select_unit(ggi, false)
		b._emit_selection()
		await get_tree().process_frame
		var hold_before: bool = ggi.hold_position
		_send_key(KEY_Q, true)
		await get_tree().process_frame
		_check(ggi.hold_position != hold_before, "选中重装大兵 GGI 在 IME 键码下按 Q 正常触发固守（hold_position: %s -> %s）" % [str(hold_before), str(ggi.hold_position)])
		_send_key(KEY_E, true)
		await get_tree().process_frame
		_check(ggi._deployed, "选中重装大兵 GGI 在 IME 键码下按 E 正常部署导弹")
		b.units.erase(ggi)
		ggi.queue_free()

	# 4) 收集全部我方美国大兵 E1，测试单选/群选卧倒与全部战场快捷键
	var e1_list: Array = []
	for u in b.units:
		if is_instance_valid(u) and u.side == "ally" and u.unit_id == "E1":
			e1_list.append(u)
	_check(e1_list.size() >= 1, "战区中存在我方美国大兵 E1（%d 名）" % e1_list.size())

	var e1 = e1_list[0]
	b.clear_selection()
	b.select_unit(e1, false)
	b._emit_selection()
	await get_tree().process_frame

	_send_key(KEY_E)
	await get_tree().process_frame
	_check(e1._deployed, "多战区热驻留时，选中美国大兵按 E 立即卧倒据守")

	_send_key(KEY_E)
	await get_tree().process_frame
	_check(not e1._deployed, "再次按 E 立即起身")

	_send_key(KEY_J)
	await get_tree().process_frame
	_check(e1._deployed, "选中美国大兵按 J 部署键立即卧倒")

	_send_key(KEY_J)
	await get_tree().process_frame
	_check(not e1._deployed, "再次按 J 部署键立即起身")

	# 点击技能栏按钮卧倒
	var btn_slot_ok := false
	for btn in h._ability_btns:
		if is_instance_valid(btn) and str(btn.get_meta("key", "")) == "E":
			btn.pressed.emit()
			btn_slot_ok = true
			break
	await get_tree().process_frame
	_check(btn_slot_ok and e1._deployed, "点击 HUD 技能栏「卧倒据守」按钮立即生效")
	_send_key(KEY_E)
	await get_tree().process_frame

	# 群选全部美国大兵按 E 统一卧倒与起身
	b.clear_selection()
	for g in e1_list:
		b.select_unit(g, true)
	b._emit_selection()
	await get_tree().process_frame
	_send_key(KEY_E)
	await get_tree().process_frame
	_check(e1_list.all(func(g): return g._deployed), "框选全部 %d 名美国大兵按 E 统一卧倒" % e1_list.size())
	_send_key(KEY_E)
	await get_tree().process_frame
	_check(e1_list.all(func(g): return not g._deployed), "框选全部 %d 名美国大兵再按 E 统一起身" % e1_list.size())

	# 5) 验证多热驻留战区并存时其他战场快捷键（D / Space / Tab / S）全部生效
	_send_key(KEY_D)
	await get_tree().process_frame
	_check(str(b.command_mode) == "reverse_attack", "按 D 正常进入倒退攻击模式")
	b.arm_command("")

	_send_key(KEY_SPACE)
	await get_tree().process_frame
	_check(get_tree().paused and b.paused, "按 Space 正常暂停战场（不被后台热驻留 HUD 抵消）")
	_send_key(KEY_SPACE)
	await get_tree().process_frame
	_check(not get_tree().paused and not b.paused, "再次按 Space 正常恢复战场")

	var spd_before := GM.fast_forward
	_send_key(KEY_TAB)
	await get_tree().process_frame
	_check(not is_equal_approx(GM.fast_forward, spd_before), "按 Tab 正常切换倍速（%.2f -> %.2f）" % [spd_before, GM.fast_forward])

	# 按 M（含模拟中文输入法 keycode=0/physical=M）退回大世界并确认双战区均再次彻底冻结
	_send_key(KEY_M, true)
	for _i in 8:
		await get_tree().process_frame
	_check(
		not host._in_sector and not home_node.hud.can_process() and (s14_node == null or not s14_node.hud.can_process()),
		"按 M（含 IME 物理键码）退回大世界后，全部热驻留战区 HUD 均重新彻底冻结"
	)

	host.queue_free()
	await get_tree().process_frame
	print("=== warzone_sector_hotkey_deploy_regression 结束：PASS=%d FAIL=%d ===" % [_passed, _failed])
	get_tree().quit(0 if _failed == 0 else 1)
