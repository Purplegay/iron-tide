extends "res://tests/expedition_regression.gd"

const FT := preload("res://scripts/expedition/futuretech_story.gd")
const Guide := preload("res://scripts/expedition/field_guide.gd")
const Insights := preload("res://scripts/expedition/insights.gd")
const GainJournal := preload("res://scripts/expedition/gain_journal.gd")
const FieldRadio := preload("res://scripts/ui/field_radio.gd")

func _ready() -> void:
	if not OS.get_user_data_dir().contains("CodexIronTideValidation"):
		get_tree().quit(2)
		return
	MetaProgress.reset_save()
	check_data_and_portraits()
	check_ten_cycle_scarcity_curve()
	check_multi_speaker_radio_faces()
	await check_battle_beacon_and_settlement()
	await check_camp_and_truth_revelation()
	await check_field_guide_tab()
	print("FUTURETECH STORY checks=", checks.size(), " failed=", failed)
	get_tree().quit(0 if failed == 0 else 1)

func check_data_and_portraits() -> void:
	var npcs := FT.npcs()
	check(npcs.size() == 4, "four FutureTech subplot NPCs defined")
	for id: String in ["ft_auditor", "ft_clerk", "ft_observer", "ft_director"]:
		check(FT.is_npc(id), "npc recognized " + id)
		var def := FT.npc_def(id)
		check(not str(def.get("name", "")).is_empty() and not str(def.get("cover_title", "")).is_empty() and not str(def.get("true_title", "")).is_empty(), "npc metadata complete " + id)
		var tex := FT.npc_portrait(id)
		check(tex != null and tex.get_width() == 256 and tex.get_height() == 256, "npc portrait loaded 256x256 " + id)
	var frags := FT.fragments()
	check(frags.size() == FT.TOTAL_FRAGMENTS and FT.TOTAL_FRAGMENTS == 10, "ten FutureTech fragments defined")
	for i in frags.size():
		var row: Dictionary = frags[i]
		check(str(row.id) == "ft_%02d" % (i + 1) and int(row.index) == i + 1, "fragment ordering %d" % (i + 1))
		check(FT.is_npc(str(row.npc)), "fragment npc valid %d" % (i + 1))
		check(not str(row.opening_intercept).is_empty() and not str(row.collect_dialogue).is_empty() and not str(row.dossier_body).is_empty(), "fragment texts non-empty %d" % (i + 1))
	var rev := FT.revelation()
	check(not str(rev.get("title", "")).is_empty() and rev.get("scenes", []).size() == 4 and not str(rev.get("truth_dossier", "")).is_empty(), "final truth revelation complete")
	var raw_json := FileAccess.get_file_as_string(FT.DATA_PATH)
	check(not raw_json.contains("暗线"), "story json never breaks fourth wall with 暗线")

func check_ten_cycle_scarcity_curve() -> void:
	MetaProgress.futuretech_archive = {}
	# 1-3 周目非常少：1周目最多1块、2周目无新块(仍为1)、3周目最多2块；10周目才收齐10块
	var expected_caps := [1, 1, 2, 3, 4, 5, 6, 8, 9, 10]
	for c in range(1, 11):
		check(FT.max_collectible_for_cycle(c) == expected_caps[c - 1], "cycle %d max collectible == %d" % [c, expected_caps[c - 1]])
	# 第 1 周目前 9 关完全静默（不刷信标、不弹怪话），第 10 关起才开始出现第 1 块
	check(FT.next_available_fragment({"cycle": 1, "stage": 1}).is_empty(), "cycle 1 stage 1 has no fragment yet")
	check(FT.next_available_fragment({"cycle": 1, "stage": 9}).is_empty(), "cycle 1 stage 9 still quiet")
	check(str(FT.next_available_fragment({"cycle": 1, "stage": 10}).get("id", "")) == "ft_01", "cycle 1 stage 10 unlocks ft_01")
	# 模拟收齐 1 周目后进入 2 周目：2 周目没有新碎片，且 30 关里仅有 2 关稀疏露脸插播
	MetaProgress.futuretech_archive["ft_01"] = {"cycle": 1, "stage": 10, "camp_read": true}
	check(FT.next_available_fragment({"cycle": 1, "stage": 25}).is_empty(), "cycle 1 cannot collect ft_02")
	check(FT.next_available_fragment({"cycle": 2, "stage": 30}).is_empty(), "cycle 2 has no new fragment (sparse 1-3)")
	var c2_cameos := 0
	for s in range(1, 31):
		if not FT._pick_ambient_cameo({"id": "c2", "cycle": 2, "stage": s}).is_empty():
			c2_cameos += 1
	check(c2_cameos == 2, "cycle 2 has only 2 sparse cameos across 30 stages")
	# 第 3 周目前 7 关静默，第 8 关解锁 ft_02
	check(FT.next_available_fragment({"cycle": 3, "stage": 7}).is_empty(), "cycle 3 stage 7 quiet before min_stage")
	check(str(FT.next_available_fragment({"cycle": 3, "stage": 8}).get("id", "")) == "ft_02", "cycle 3 stage 8 unlocks ft_02")
	# 高周目老存档补拿：第 7 周目 0/10 在第 1 关和第 6 关应立即可刷 ft_01，不再被 ft_01 的第 10 关门槛卡住
	MetaProgress.futuretech_archive = {}
	check(str(FT.next_available_fragment({"cycle": 7, "stage": 1}).get("id", "")) == "ft_01", "cycle 7 legacy save catches up ft_01 from stage 1")
	check(str(FT.next_available_fragment({"cycle": 7, "stage": 6}).get("id", "")) == "ft_01", "cycle 7 legacy save catches up ft_01 on stage 6")
	for i in range(1, 6):
		MetaProgress.futuretech_archive["ft_%02d" % i] = {"cycle": 7, "stage": i, "camp_read": true}
	# 补完历史残片 ft_01..ft_05 后，当前周目首发残片 ft_06 (cycle=7, min_stage=2) 仍遵守 min_stage
	check(FT.next_available_fragment({"cycle": 7, "stage": 1}).is_empty(), "cycle 7 debut ft_06 still respects min_stage 2 on stage 1")
	check(str(FT.next_available_fragment({"cycle": 7, "stage": 2}).get("id", "")) == "ft_06", "cycle 7 debut ft_06 unlocks on stage 2")
	# 第 9 周目即便拿齐前 9 块，仍严格禁止解锁第 10 块与真相
	for i in range(1, 10):
		MetaProgress.futuretech_archive["ft_%02d" % i] = {"cycle": i, "stage": 10, "camp_read": true}
	check(FT.collected_count() == 9 and not FT.truth_unlocked(), "9/10 does not unlock truth")
	check(FT.next_available_fragment({"cycle": 9, "stage": 30}).is_empty(), "cycle 9 withholds ft_10")
	check(FT.display_title("ft_director") == "？？？", "director true identity hidden before 10/10")
	# 第 10 周目正式开放 ft_10
	check(str(FT.next_available_fragment({"cycle": 10, "stage": 1}).get("id", "")) == "ft_10", "cycle 10 unlocks ft_10")
	MetaProgress.futuretech_archive = {}
	MetaProgress.save()

func check_multi_speaker_radio_faces() -> void:
	var radio := FieldRadio.new()
	add_child(radio)
	var seen_faces: Array[String] = []
	radio.speaker_changed.connect(func(id: String):
		if not id.is_empty():
			seen_faces.append(id))
	var f10 := FT.fragment_by_id("ft_10")
	radio.transmit(FT.npc_def("ft_director").callsign, str(f10.collect_dialogue), "ft_director")
	# 立即排空后续队列以检验多角色轮换头像 ID
	while not radio.waiting.is_empty():
		if radio._playback != null:
			radio._playback.kill()
		radio._show_next()
	check("ft_director" in seen_faces and "ft_clerk" in seen_faces and "ft_auditor" in seen_faces, "ft_10 multi-speaker radio switches faces across director/clerk/auditor")
	radio.free()

func check_battle_beacon_and_settlement() -> void:
	MetaProgress.futuretech_archive = {}
	MetaProgress.save()
	new_ready("美国", 10)
	check(FT.stage_has_fragment(Expedition.state), "stage 10 in cycle 1 offers ft_01 on routes")
	check(Expedition.launch(0), "launch cycle 1 stage 10")
	if not instantiate_battle():
		return
	var rt = screen.expedition_runtime
	var ops = rt.field_ops
	check(ops.data.has("futuretech") and str(ops.data.futuretech.fragment_id) == "ft_01", "battle spawns ft_01 beacon")
	var ft_btn: Array = screen.hud.expedition_panel.find_children("FutureTechSignal", "Button", true, false)
	check(ft_btn.size() == 1 and ft_btn[0].is_visible_in_tree(), "HUD shows FutureTech signal locate button")
	check(ops.markers().any(func(m): return str(m.get("key", "")) == "futuretech_signal" and not str(m.get("title", "")).contains("暗线")), "minimap receives FutureTech signal marker without 暗线")
	check(ops.compact_summary().contains("白频信号") and ops.summary().contains("白频信号"), "expedition summary lists FutureTech signal")
	check(not ops.compact_summary().contains("暗线") and not ops.summary().contains("暗线"), "expedition summary omits 暗线")
	# 推进 13 秒触发开场 NPC 露脸说怪话
	ops.tick(13.0)
	check(ops.data.futuretech.get("opening_sent", false), "opening FutureTech weird intercept fires")
	check(screen.hud.minimap.radio_contact_id == "ft_auditor", "minimap displays ft_auditor face on radar")
	var radar_tip: String = screen.hud.minimap._get_tooltip(Vector2(20, 20))
	check(radar_tip.contains("范德梅尔") and radar_tip.contains("通讯中"), "minimap tooltip safely shows FutureTech NPC callsign")
	check(screen.hud.field_radio != null and screen.hud.field_radio.visible, "radio subtitle displays weird dialogue")
	# 检查点存读档保留信标与已播报状态
	var saved_pos: Vector2 = ops.data.futuretech.position
	check(Expedition.checkpoint(battle) and Expedition.load_run() and Expedition.prepare_battle(), "checkpoint preserves FutureTech beacon")
	await finish()
	if not instantiate_battle():
		return
	rt = screen.expedition_runtime
	ops = rt.field_ops
	check(ops.data.has("futuretech") and ops.data.futuretech.position == saved_pos and ops.data.futuretech.get("opening_sent", false), "restored battle retains beacon position and sent state")
	# 派地面单位靠近信标完成截获
	var scout = battle.spawn_unit("E1", "ally", ops.data.futuretech.position)
	check(scout != null, "spawn ally unit at FutureTech beacon")
	ops.tick(0.2)
	check(ops.data.futuretech.get("collected", false), "ally ground unit collects FutureTech beacon")
	rt.refresh_status()
	var ft_btn_after: Array = screen.hud.expedition_panel.find_children("FutureTechSignal", "Button", true, false)
	check(ft_btn_after.size() == 1 and ft_btn_after[0].disabled and ft_btn_after[0].text.begins_with("已截获"), "HUD locate button updates to collected state")
	# 战败不结算碎片
	var pre_state := Expedition.state.duplicate(true)
	check(Expedition.settle(battle, false), "settle defeat")
	MetaProgress.load_save()
	check(not FT.is_collected("ft_01"), "defeat does not persist collected FutureTech fragment")
	# 恢复本场并模拟胜利结算
	Expedition.state = pre_state
	check(Expedition.settle(battle, true), "settle victory with ft_01")
	var last_report: Dictionary = Expedition.state.battle_reports[-1]
	check(str(last_report.get("futuretech_fragment", "")) == "ft_01", "victory report records futuretech_fragment")
	var review_str: String = Insights.review_text(last_report)
	check(review_str.contains("未喷漆的出厂单") and not review_str.contains("暗线") and not review_str.contains("未来科技"), "insights report displays decrypted fragment title without 暗线 or early spoiler")
	MetaProgress.load_save()
	check(FT.is_collected("ft_01") and FT.collected_count() == 1, "victory persists ft_01 to MetaProgress")
	check(GainJournal.dialogue(1).has(["futuretech", "fragment", "ft_01"]), "gain journal indexes collected fragment")
	# 模拟落盘失败后重启重试交付
	MetaProgress.futuretech_archive.erase("ft_01")
	check(MetaProgress.save() and Expedition.load_run(), "reload retries pending FutureTech delivery")
	MetaProgress.load_save()
	check(FT.is_collected("ft_01"), "retry restores ft_01 to MetaProgress")
	await finish()

func check_camp_and_truth_revelation() -> void:
	# 模拟领取战后奖励与事件后进入下一关营地（phase == "ready"），验证未读残片破译卡
	var ready_state := Expedition.state.duplicate(true)
	Expedition.ready(ready_state)
	check(Expedition.commit(ready_state), "enter ready camp phase after stage 10 victory")
	var camp = load("res://scenes/expedition.tscn").instantiate()
	add_child(camp)
	await get_tree().process_frame
	var frag_card: Array = camp.find_children("FutureTechFragmentCard_ft_01", "PanelContainer", true, false)
	check(frag_card.size() == 1 and frag_card[0].is_visible_in_tree(), "camp displays unread ft_01 decryption card")
	if not frag_card.is_empty():
		var card_labels: Array = frag_card[0].find_children("*", "Label", true, false)
		check(card_labels.all(func(l): return not l.text.contains("暗线") and not l.text.contains("未来科技")), "ft_01 decryption card avoids 暗线 and early spoiler")
		var ack_btns: Array = frag_card[0].find_children("*", "Button", true, false).filter(func(b): return b.text == "收进加密档案")
		check(ack_btns.size() == 1, "fragment card has acknowledge button")
		if not ack_btns.is_empty():
			ack_btns[0].pressed.emit()
			check(not frag_card[0].visible and FT.unread_fragments().is_empty(), "acknowledging hides fragment card and persists camp_read")
	camp.free()
	# 凑齐 1..9 周目残片，进入第 10 周目并结算第 10 块残片，触发终极真相揭露（同步覆盖 complete 结算页）
	for i in range(1, 10):
		MetaProgress.futuretech_archive["ft_%02d" % i] = {"cycle": i, "stage": 10, "camp_read": true}
	MetaProgress.save()
	var run10 := {"id": "cycle10-run", "cycle": 10, "stage": 30}
	var report10 := {}
	FT.settle(run10, {"futuretech": {"fragment_id": "ft_10", "collected": true}}, report10)
	check(str(report10.get("futuretech_fragment", "")) == "ft_10" and report10.get("futuretech_truth", false), "cycle 10 settle unlocks truth")
	check(FT.deliver(run10), "deliver 10th fragment and truth unlock")
	MetaProgress.load_save()
	check(FT.collected_count() == 10 and FT.truth_unlocked() and FT.has_unread_truth(), "10/10 unlocks unread truth revelation")
	check(FT.display_title("ft_director").contains("未来科技董事会"), "truth unlock reveals director true title")
	var complete_state := Expedition.state.duplicate(true)
	complete_state.stage = 30
	complete_state.cycle = 10
	complete_state.phase = "complete"
	check(Expedition.commit(complete_state), "enter cycle 10 complete settlement phase")
	var camp10 = load("res://scenes/expedition.tscn").instantiate()
	add_child(camp10)
	await get_tree().process_frame
	var truth_card: Array = camp10.find_children("FutureTechTruthCard", "PanelContainer", true, false)
	check(truth_card.size() == 1 and truth_card[0].is_visible_in_tree(), "camp displays FutureTech Truth Revelation card on 10/10")
	if not truth_card.is_empty():
		var portraits: Array = truth_card[0].find_children("*", "TextureRect", true, false)
		check(portraits.size() == 4, "truth card displays all four NPC portraits")
		var ack_truth: Array = truth_card[0].find_children("*", "Button", true, false).filter(func(b): return b.text.contains("铭记真相"))
		check(ack_truth.size() == 1, "truth card has archive button")
		if not ack_truth.is_empty():
			ack_truth[0].pressed.emit()
			check(not truth_card[0].visible and not FT.has_unread_truth(), "archiving truth hides card and persists _truth_read")
	camp10.free()

func check_field_guide_tab() -> void:
	# 0/10 状态
	MetaProgress.futuretech_archive = {}
	var book0 = load("res://scenes/field_guide.tscn").instantiate()
	add_child(book0)
	await get_tree().process_frame
	var tabs0: TabContainer = book0.find_children("*", "TabContainer", true, false)[0]
	check(tabs0.get_tab_count() >= 4 and tabs0.get_tab_control(3).name == "加密频段", "0/10 guide tab named 加密频段")
	tabs0.current_tab = 3
	var ft_tab0 := tabs0.get_tab_control(3)
	var list0: ItemList = ft_tab0.find_children("*", "ItemList", true, false)[0]
	list0.select(3)
	list0.item_selected.emit(3)
	var labels0 := ft_tab0.find_children("*", "Label", true, false)
	check(labels0.any(func(l): return l.text.contains("前置残片 [01/10]") and l.text.contains("独立于常规战场支线")), "locked fragment 04 explains sequential prerequisite and separate beacon")
	check(labels0.all(func(l): return not l.text.contains("暗线") and not l.text.contains("未来科技") and not l.text.contains("白幕")), "0/10 locked fragment avoids 暗线 and spoilers")
	list0.select(10)
	list0.item_selected.emit(10)
	var locked_zero_labels := ft_tab0.find_children("*", "Label", true, false)
	check(locked_zero_labels.all(func(l): return not l.text.contains("暗线") and not l.text.contains("未来科技") and not l.text.contains("白幕")), "0/10 locked zero dossier avoids 暗线 and spoilers")
	book0.free()
	# 1/10 部分收集状态：页签名应为「加密频段 · 1/10」，不暴露暗线字样
	MetaProgress.futuretech_archive = {"ft_01": {"cycle": 1, "stage": 10, "camp_read": true}}
	var book1 = load("res://scenes/field_guide.tscn").instantiate()
	add_child(book1)
	await get_tree().process_frame
	var tabs1: TabContainer = book1.find_children("*", "TabContainer", true, false)[0]
	check(tabs1.get_tab_title(3) == "加密频段 · 1/10", "partial progress guide tab title is 加密频段 · 1/10")
	book1.free()
	# 10/10 真相揭露状态
	for i in range(1, 11):
		MetaProgress.futuretech_archive["ft_%02d" % i] = {"cycle": i, "stage": 10, "camp_read": true}
	MetaProgress.futuretech_archive["_truth_unlocked"] = true
	MetaProgress.futuretech_archive["_truth_read"] = true
	var book10 = load("res://scenes/field_guide.tscn").instantiate()
	add_child(book10)
	await get_tree().process_frame
	var tabs10: TabContainer = book10.find_children("*", "TabContainer", true, false)[0]
	check(tabs10.get_tab_count() >= 4 and tabs10.get_tab_control(3).name == "未来科技 · 真相", "10/10 guide tab named 未来科技 · 真相")
	tabs10.current_tab = 3
	var ft_tab := tabs10.get_tab_control(3)
	var list: ItemList = ft_tab.find_children("*", "ItemList", true, false)[0]
	check(list.item_count == 11, "FutureTech tab lists 10 fragments + 1 final truth entry")
	# 选中终极真相项（索引 10）
	list.select(10)
	list.item_selected.emit(10)
	var truth_labels := ft_tab.find_children("*", "Label", true, false)
	check(truth_labels.any(func(l): return l.text.contains("白幕协议")) and truth_labels.all(func(l): return not l.text.contains("暗线")), "truth entry renders White Curtain revelation without 暗线")
	# 选中第 1 份残片（索引 0）
	list.select(0)
	list.item_selected.emit(0)
	var frag_labels := ft_tab.find_children("*", "Label", true, false)
	check(frag_labels.any(func(l): return l.text.contains("未喷漆的出厂单")), "fragment 1 entry renders title and dossier")
	book10.free()
