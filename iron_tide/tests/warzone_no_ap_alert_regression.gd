extends Node
## 无头回归测试：专项验证《铁潮：战区指挥》无行动点（AP）时右下角闪烁提醒与交互闭环。

var failed := 0
var checks := 0

func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failed += 1
		push_error("[FAIL] " + label)
	else:
		print("[PASS] " + label)

func _ready() -> void:
	if not OS.get_user_data_dir().contains("CodexIronTideValidation"):
		push_error("必须使用隔离存档目录运行测试")
		get_tree().quit(2)
		return
	run.call_deferred()

func run() -> void:
	print("=== 开始验证《铁潮：战区指挥》右下角无行动点闪烁提醒闭环 ===")
	GM.cmd_set_warzone_slg_unlocked(true)
	Warzone.reset_campaign()
	check(Warzone.start_new("allied", 20261130), "初始化新战区存档成功")

	var ui = load("res://scenes/warzone.tscn").instantiate()
	add_child(ui)
	await get_tree().process_frame

	# 1. 初始状态：仍有未耗尽 AP 的单位，右下角常驻翡翠绿呼吸提醒，且误点「结束回合」弹出防误点确认框
	var bd0: Dictionary = Warzone.ready_actor_breakdown()
	check(int(bd0.legions) == 2 and int(bd0.mcvs) == 1 and Warzone.ready_actor_count() == 3 and int(bd0.get("total_ap", 0)) >= 6, "开局可行动与剩余 AP 统计正确：2 支军团 + 1 辆机动 MCV = 3 支（共 %d AP）" % int(bd0.get("total_ap", 0)))
	ui._process(0.15)
	var badge0: PanelContainer = ui.find_child("EndTurnPulseBadge", true, false)
	var btn0: Button = ui.find_child("EndTurnButton", true, false)
	check(badge0 != null and badge0.visible and ui._end_turn_alert_mode == "has_unspent_ap" and not ui._end_turn_pulse_active, "尚有单位未耗尽 AP 时，右下角常驻翡翠绿呼吸提醒条并展示剩余 AP")
	check(btn0 != null and btn0.text.contains("尚有 3 支未耗尽 AP"), "右下角结束回合按钮清晰展示未耗尽 AP 单位数与剩余点数")

	# 验证未耗尽 AP 时点击「结束回合」弹出防误点提醒弹窗而不直接跳过回合
	var turn0 := int(Warzone.state.get("turn", 1))
	btn0.pressed.emit()
	await get_tree().process_frame
	var confirm_modal: Control = ui.find_child("UnspentApConfirmModal", true, false)
	check(confirm_modal != null and ui.show_end_turn_confirm and int(Warzone.state.get("turn", 1)) == turn0, "尚有未耗尽 AP 时点击「结束回合」弹出防误点确认弹窗而不直接跳过回合")
	var focus_next_btn: Button = ui.find_child("ConfirmFocusNextReadyBtn", true, false)
	check(focus_next_btn != null and ui.find_child("ConfirmForceEndTurnBtn", true, false) != null, "防误点弹窗提供「定位下一可动 (Tab)」与「仍要结束回合」双通道操作")
	focus_next_btn.pressed.emit()
	await get_tree().process_frame
	check(not ui.show_end_turn_confirm and ui.find_child("UnspentApConfirmModal", true, false) == null, "点击弹窗内「定位下一可动」后自动关闭弹窗并聚焦可行动部队")

	# 2. 场景 A：当前选中军团 AP 耗尽，但仍有其他军团可动
	var s_partial: Dictionary = Warzone.state.duplicate(true)
	s_partial.player_legions[0].ap = 0
	s_partial.player_legions[1].ap = 2
	Warzone.commit(s_partial)
	ui.selected_actor_kind = "legion"
	ui.selected_actor_id = str(s_partial.player_legions[0].id)
	ui._rebuild()
	await get_tree().process_frame
	ui._process(0.18)
	var badge_a: PanelContainer = ui.find_child("EndTurnPulseBadge", true, false)
	check(badge_a != null and badge_a.visible and ui._end_turn_alert_mode == "actor_spent" and not ui._end_turn_pulse_active, "当前军团无 AP 且尚有其他军团可动时，右下角立即切换为橙金切换提醒条")

	# 重复拖拽/操作无 AP 军团报错，验证急促快闪与按钮边框联动
	ui._show_notice("该军团本回合行动点（AP）已耗尽", true)
	ui._process(0.12)
	check(ui._end_turn_burst_timer > 0.0 and is_instance_valid(ui._end_turn_style) and ui._end_turn_style.shadow_size > 0, "操作无 AP 单位触发报错后，右下角立即进入急促外发光快闪")

	# 3. 切到下一支仍有 AP 的军团后，回到温和的未耗尽 AP 翡翠绿提醒态
	ui._select_next_ready_actor()
	await get_tree().process_frame
	ui._process(0.10)
	var badge_ready: PanelContainer = ui.find_child("EndTurnPulseBadge", true, false)
	check(ui._end_turn_burst_timer == 0.0 and badge_ready != null and badge_ready.visible and ui._end_turn_alert_mode == "has_unspent_ap", "切换到有 AP 的可动单位后，急促报错停止并恢复温和的未耗尽 AP 提醒")

	# 4. 场景 B：全部军团无 AP，仅剩后方未展开的机动 MCV 有 AP
	var s_mcv_only: Dictionary = Warzone.state.duplicate(true)
	for leg: Dictionary in s_mcv_only.player_legions:
		leg.ap = 0
	for mcv: Dictionary in s_mcv_only.player_mcvs:
		mcv.deployed = false
		mcv.ap = 2
	Warzone.commit(s_mcv_only)
	ui._rebuild()
	await get_tree().process_frame
	ui._process(0.20)
	var bd_mcv: Dictionary = Warzone.ready_actor_breakdown()
	var badge_b: PanelContainer = ui.find_child("EndTurnPulseBadge", true, false)
	var btn_b: Button = ui.find_child("EndTurnButton", true, false)
	check(int(bd_mcv.legions) == 0 and int(bd_mcv.mcvs) == 1, "全部军团耗尽 AP 仅剩机动 MCV 时细分统计准确")
	check(badge_b != null and badge_b.visible and ui._end_turn_pulse_active and ui._end_turn_alert_mode == "legions_done_mcv_only" and btn_b != null and btn_b.text.contains("剩 1 辆 MCV"), "全军团无行动仅剩机动 MCV 时，右下角浮条与结束回合按钮同步呼吸闪烁")

	# 5. 场景 C：已展开的 MCV 基地虽在回合刷新有 2 AP，但绝不误计入可动单位 -> 准确激活全军无行动最强闪烁
	var s_deployed: Dictionary = Warzone.state.duplicate(true)
	for leg: Dictionary in s_deployed.player_legions:
		leg.ap = 0
	for mcv: Dictionary in s_deployed.player_mcvs:
		mcv.deployed = true
		mcv.ap = 2
	Warzone.commit(s_deployed)
	ui._rebuild()
	await get_tree().process_frame
	ui._process(0.22)
	var badge_c: PanelContainer = ui.find_child("EndTurnPulseBadge", true, false)
	var btn_c: Button = ui.find_child("EndTurnButton", true, false)
	check(Warzone.ready_actor_count() == 0, "已展开前线基地的 MCV（即使保留 2 AP）不计入待行动单位数")
	check(badge_c != null and badge_c.visible and ui._end_turn_pulse_active and ui._end_turn_alert_mode == "no_ap_all", "全军无剩余行动点时右下角进入最强 no_ap_all 持续脉冲闪烁")
	check(btn_c != null and btn_c.text.contains("本回合已无剩余行动点") and is_instance_valid(ui._end_turn_style) and ui._end_turn_style.shadow_size >= 6, "右下角结束回合按钮同步呈现高对比脉冲外发光样式")

	# 验证动画两帧颜色确实在动态闪烁变化
	var col1: Color = ui._end_turn_alert_style.bg_color
	ui._process(0.32)
	var col2: Color = ui._end_turn_alert_style.bg_color
	check(not col1.is_equal_approx(col2), "右下角提醒条颜色随时间持续动态闪烁变化")

	# 6. 验证直接点击右下角提醒条可推进回合，新回合 AP 恢复后闪烁熄灭
	var turn_before := int(Warzone.state.get("turn", 1))
	var click_ev := InputEventMouseButton.new()
	click_ev.button_index = MOUSE_BUTTON_LEFT
	click_ev.pressed = true
	badge_c.gui_input.emit(click_ev)
	await get_tree().process_frame
	ui._process(0.10)
	var turn_after := int(Warzone.state.get("turn", 1))
	var badge_after: PanelContainer = ui.find_child("EndTurnPulseBadge", true, false)
	check(turn_after == turn_before + 1, "点击全军无行动时的右下角提醒条可直接结束并推进至下一回合（无需二次弹窗）")
	check(badge_after != null and badge_after.visible and not ui._end_turn_pulse_active and ui._end_turn_alert_mode == "has_unspent_ap", "新回合 AP 恢复后自动切换回温和的未耗尽 AP 绿色提醒态")

	# 7. 验证在防误点弹窗中点击「仍要结束回合」可确认放弃剩余 AP 推进回合
	var btn_force_test: Button = ui.find_child("EndTurnButton", true, false)
	btn_force_test.pressed.emit()
	await get_tree().process_frame
	var force_btn: Button = ui.find_child("ConfirmForceEndTurnBtn", true, false)
	check(force_btn != null, "新回合有未耗尽 AP 时点击结束回合再次弹出确认框")
	var t_before_force := int(Warzone.state.get("turn", 1))
	force_btn.pressed.emit()
	await get_tree().process_frame
	check(int(Warzone.state.get("turn", 1)) == t_before_force + 1 and not ui.show_end_turn_confirm, "点击确认框内「仍要结束回合」后正常推进至下一回合")

	ui.queue_free()
	await get_tree().process_frame
	print("=== 战区右下角无行动点闪烁提醒验证汇总：%d / %d 通过，%d 失败 ===" % [checks - failed, checks, failed])
	get_tree().quit(0 if failed == 0 else 1)
