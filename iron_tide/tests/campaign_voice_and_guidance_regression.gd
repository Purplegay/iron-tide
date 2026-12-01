extends Node
## Cross-campaign voice playback, queue ordering, subtitle sync & guidance transition regression.

const Film = preload("res://scripts/ui/hollywood_film.gd")
const FieldRadio = preload("res://scripts/ui/field_radio.gd")
const AlliedFirst = preload("res://scripts/world/allied_first.gd")
const AlliedFinale = preload("res://scripts/world/allied_finale.gd")
const DejaVu = preload("res://scripts/world/deja_vu.gd")

var checks := 0
var failures := 0

func expect(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
	print("CAMPAIGN_VOICE ", ok, " ", label)

class MockHud extends Node:
	var transmissions: Array[Dictionary] = []
	var minimap: Control
	var _radio_dock: Control

	func show_field_transmission(who: String, message: String, contact_id: String) -> void:
		transmissions.append({"who": who, "message": message, "contact_id": contact_id})

class MockWorld extends Node:
	var hud: MockHud
	var allied_state: Dictionary = {}

func _ready() -> void:
	call_deferred("run")

func run() -> void:
	get_tree().current_scene = null
	await test_ra2_sfx_queue_and_subtitle_sync()
	await test_hollywood_film_chaining_and_separate_audio()
	await test_allied_first_single_player_and_hold()
	await test_allied_finale_queued_subtitles_and_drop_stale_eva()
	await test_speed_compatibility_matrix()
	print("CAMPAIGN_VOICE_SUMMARY checks=%d failures=%d" % [checks, failures])
	get_tree().quit(0 if failures == 0 else 1)

func test_ra2_sfx_queue_and_subtitle_sync() -> void:
	Ra2Sfx.stop_eva()
	# 1. EstablishBattlefieldControl queued during CG must be dropped when BattlefieldControlOnline arrives.
	var cg := Node.new()
	cg.add_to_group(&"hollywood_cg_audio")
	add_child(cg)
	Ra2Sfx.sync_eva_hold()
	Ra2Sfx.play_eva("EVA_EstablishBattlefieldControl", "allied", 0)
	expect(Ra2Sfx._eva_queue.size() == 1 and Ra2Sfx._eva_queue[0].event == "EVA_ESTABLISHBATTLEFIELDCONTROL", "CG 期间 EVA_EstablishBattlefieldControl 正常入队等待")
	Ra2Sfx.play_eva("EVA_BattlefieldControlOnline", "allied", 0)
	var has_stale := Ra2Sfx._eva_queue.any(func(i): return str(i.event) == "EVA_ESTABLISHBATTLEFIELDCONTROL")
	var has_online := Ra2Sfx._eva_queue.any(func(i): return str(i.event) == "EVA_BATTLEFIELDCONTROLONLINE")
	expect(not has_stale and has_online, "触发 EVA_BattlefieldControlOnline 时自动清除队列中过时的 EVA_EstablishBattlefieldControl，杜绝倒序播报")
	cg.remove_from_group(&"hollywood_cg_audio")
	cg.queue_free()
	await get_tree().process_frame
	Ra2Sfx.stop_eva()

	# 2. Higher-priority campaign dialogue (pri=4) queued in _eva_queue must NEVER be wiped by CRITICAL EVA (pri=2).
	var sub_log: Array[String] = []
	Ra2Sfx._eva_queue.append({"event": "XS1SO01", "file": "time_shift/xs1so01", "pri": 4, "on_start": func(): sub_log.append("xs1so01")})
	Ra2Sfx._eva_cur_pri = 1
	Ra2Sfx.play_eva("EVA_BaseUnderAttack", "soviet", 0)
	var kept_campaign := Ra2Sfx._eva_queue.any(func(i): return str(i.event) == "XS1SO01")
	expect(kept_campaign, "普通警报（pri=2）绝不误删队列中更高优先级的战役剧情语音（pri=4）")
	Ra2Sfx.stop_eva()

	# 3. Campaign line subtitle callback fires ONLY when that line actually starts playing (not on enqueue).
	sub_log.clear()
	Ra2Sfx.play_time_shift_line("xs1so01", func(): sub_log.append("line1"))
	Ra2Sfx.play_time_shift_line("xs1so02", func(): sub_log.append("line2"))
	Ra2Sfx.play_hollywood_line("xa2ev01", func(): sub_log.append("line3"))
	expect(sub_log == ["line1"] and Ra2Sfx._eva_queue.size() == 2, "3 条战役台词并发入队：仅第 1 条开口弹出字幕，后 2 条随音频排队不提前刷屏 (subs=%s q=%d)" % [str(sub_log), Ra2Sfx._eva_queue.size()])
	# Simulate line1 finished -> _process advances queue to line2
	Ra2Sfx._eva_player.stop()
	Ra2Sfx._process(0.016)
	expect(sub_log == ["line1", "line2"] and Ra2Sfx._eva_queue.size() == 1, "第 1 条播完后第 2 条开口并同步弹出第 2 条字幕 (subs=%s)" % str(sub_log))
	Ra2Sfx._eva_player.stop()
	Ra2Sfx._process(0.016)
	expect(sub_log == ["line1", "line2", "line3"] and Ra2Sfx._eva_queue.is_empty(), "第 2 条播完后第 3 条开口并同步弹出第 3 条字幕 (subs=%s)" % str(sub_log))
	Ra2Sfx.stop_eva()

func test_hollywood_film_chaining_and_separate_audio() -> void:
	var host := MockWorld.new()
	host.hud = MockHud.new()
	host.hud.minimap = Control.new()
	host.add_child(host.hud)
	host.add_child(host.hud.minimap)
	add_child(host)

	# 1. Chained show_clip inside completed callback must keep exact name "HollywoodFilm" (no @CanvasLayer@* rename).
	var chained_ok := [false]
	Film.show_clip(host, "S07_F00E", func():
		var still_old := host.has_node("HollywoodFilm")
		Film.show_clip(host, "S07_P01E")
		var second := host.get_node_or_null("HollywoodFilm")
		chained_ok[0] = (not still_old) and second != null and second.clip_id == "S07_P01E")
	var first := host.get_node_or_null("HollywoodFilm")
	expect(first != null and first.clip_id == "S07_F00E", "首段全屏片头 S07_F00E 以标准名 HollywoodFilm 挂载")
	if first != null:
		first.finish()
	expect(chained_ok[0], "finish() 立即释放 HollywoodFilm 节点名，回调内直接衔接 S07_P01E 不再发生同名自动改名")
	var second_node := host.get_node_or_null("HollywoodFilm")
	if second_node != null:
		second_node.finish()
	await get_tree().process_frame

	# 2. Separate-audio clips (including SOV01 S01_P01E) must be treated as radio audio and not cut off early.
	Film.show_clip(host, "S01_P01E")
	var s01 := host.get_node_or_null("HollywoodFilm")
	expect(s01 != null and s01._has_radio_audio(), "苏军 01 独立音轨简报 S01_P01E 被正确识别为权威音轨 (_has_radio_audio=true)")
	if s01 != null:
		s01._video_finished()
		var kept_alive: bool = (not s01.is_queued_for_deletion()) and bool(s01.hold_radio_frame)
		expect(kept_alive, "S01_P01E 视频先结束而独立音轨仍在播放时不提前截断音频且无缺图报错")
		s01.finish()
	await get_tree().process_frame
	host.queue_free()
	await get_tree().process_frame

func test_allied_first_single_player_and_hold() -> void:
	Ra2Sfx.stop_eva()
	var w := MockWorld.new()
	w.hud = MockHud.new()
	w.add_child(w.hud)
	add_child(w)

	Ra2Sfx.play_eva("EVA_EstablishBattlefieldControl", "allied", 0)
	AlliedFirst.speech(w, "伊娃", "第一条语音", "cevau75")
	AlliedFirst.speech(w, "伊娃", "第二条语音", "cevau61")
	AlliedFirst.speech(w, "伊娃", "第三条语音", "cevau70")
	var players := get_tree().get_nodes_in_group(&"allied_first_voice")
	var named := w.get_node_or_null("AlliedFirstVoice") as AudioStreamPlayer
	expect(players.size() == 1 and named != null and named.stream != null and named.stream.resource_path.ends_with("cevau70.wav"), "盟军 01 连续 3 次 speech 复用唯一 AlliedFirstVoice 播放器，零 @AudioStreamPlayer@* 叠音泄漏 (count=%d)" % players.size())
	expect(Ra2Sfx.campaign_voice_active() and Ra2Sfx._eva_player.stream_paused, "盟军 01 开播 speech 立即调用 sync_eva_hold 暂停全局 EVA，不叠音")

	w.queue_free()
	await get_tree().process_frame
	Ra2Sfx.stop_eva()

func test_allied_finale_queued_subtitles_and_drop_stale_eva() -> void:
	Ra2Sfx.stop_eva()
	var w := MockWorld.new()
	w.hud = MockHud.new()
	w.add_child(w.hud)
	add_child(w)

	AlliedFinale.speech(w, "ceva125", "警报：侦测到心灵控制器。")
	AlliedFinale.speech(w, "ceva128", "警报：侦测到基因突变器。")
	expect(w.hud.transmissions.size() == 1 and w.hud.transmissions[0].message == "警报：侦测到心灵控制器。", "盟军 07 连发 2 条 speech：仅第 1 条弹出字幕，第 2 条字幕随音频排队等待 (count=%d)" % w.hud.transmissions.size())
	var voices := get_tree().get_nodes_in_group(&"allied_finale_voice")
	var playing_count := 0
	var first_voice: AudioStreamPlayer = null
	for v in voices:
		if v is AudioStreamPlayer and v.playing:
			playing_count += 1
			first_voice = v
	expect(playing_count == 1 and first_voice != null, "盟军 07 同时仅 1 条语音播放 (playing=%d)" % playing_count)
	if first_voice != null:
		first_voice.stop()
		first_voice.finished.emit()
	await get_tree().process_frame
	expect(w.hud.transmissions.size() == 2 and w.hud.transmissions[1].message == "警报：侦测到基因突变器。", "第 1 条播完唤醒第 2 条时才同步弹出第 2 条字幕 (count=%d)" % w.hud.transmissions.size())

	w.queue_free()
	await get_tree().process_frame
	Ra2Sfx.stop_eva()

func test_speed_compatibility_matrix() -> void:
	var prev_scale := Engine.time_scale
	# 1. BattleClock.media_delta & HollywoodFilm.speed_scale invariant across any future NORMAL_SCALE / speed (0.5x..6.0x)
	var scales := [0.5, 1.0, 2.0, 3.0, 4.5, 6.0]
	var media_ok := true
	for sc in scales:
		Engine.time_scale = sc
		var got := BattleClock.media_delta(0.25 * sc)
		if absf(got - 0.25) > 0.0001:
			media_ok = false
	expect(media_ok, "BattleClock.media_delta 在 time_scale=0.5..6.0 全矩阵下严格守恒为 1:1 真实墙钟")

	var host := MockWorld.new()
	host.hud = MockHud.new()
	host.hud.minimap = Control.new()
	host.add_child(host.hud)
	host.add_child(host.hud.minimap)
	add_child(host)
	Engine.time_scale = 2.0
	Film.show_clip(host, "S01_P01E")
	var film := host.get_node_or_null("HollywoodFilm")
	var film_speed_ok := film != null
	if film != null:
		for sc in scales:
			Engine.time_scale = sc
			film._process(0.016)
			if absf(film.player.speed_scale * sc - 1.0) > 0.001:
				film_speed_ok = false
		film.finish()
	expect(film_speed_ok, "HollywoodFilm 播片中途动态切换 time_scale=0.5..6.0 时视频 speed_scale 实时补偿为 1.0x 原速")
	await get_tree().process_frame
	host.queue_free()
	await get_tree().process_frame

	# 2. FieldRadio.transmit_synced replaces finished voice caption immediately while preserving transmit() multi-line queueing
	var radio := FieldRadio.new()
	add_child(radio)
	radio.transmit_synced("索菲亚副官", "第一条语音字幕", "")
	expect(radio.visible and radio.body.text == "第一条语音字幕" and radio.waiting.is_empty(), "语音同步字幕首条立即显示")
	radio.transmit_synced("索菲亚副官", "第二条语音字幕", "")
	expect(radio.visible and radio.body.text == "第二条语音字幕" and radio.waiting.is_empty(), "高倍速下新语音开口时立即平滑替换前一条已说完的语音字幕，零积压滞后")
	radio.transmit("远征联络官", "普通队列第一行\n普通队列第二行", "")
	expect(radio.waiting.size() == 2, "普通多段文字 transmit() 依然完整排队不受影响 (waiting=%d)" % radio.waiting.size())
	if radio._playback != null:
		radio._playback.kill()
	radio.queue_free()
	await get_tree().process_frame

	# 3. Mid-briefing dynamic speed switching (1x -> 3x -> 0.5x -> 2x) keeps SOV02 briefing wall-clock invariant
	BattleRequest.skirmish = false
	BattleRequest.mission_id = ""
	BattleRequest.skirmish_config["difficulty"] = 1
	get_tree().change_scene_to_file("res://scenes/campaign_command.tscn")
	await get_tree().scene_changed
	await get_tree().process_frame
	var cmd = get_tree().current_scene
	cmd.choose_faction("soviet")
	await get_tree().process_frame
	for btn in cmd.find_children("*", "Button", true, false):
		if btn is Button and btn.text.contains("似曾相识"):
			btn.pressed.emit()
			break
	await get_tree().process_frame
	for btn in cmd.find_children("*", "Button", true, false):
		if btn is Button and btn.text == "出击":
			btn.pressed.emit()
			break
	await get_tree().scene_changed
	await get_tree().process_frame
	await get_tree().process_frame
	var w = get_tree().current_scene.battle
	if w.has_node("HollywoodFilm"):
		w.get_node("HollywoodFilm").finish()
		await get_tree().process_frame
		await get_tree().process_frame
	var s: Dictionary = w.allied_state.deja_vu
	var speed_plan := [1.0, 3.0, 0.5, 2.0, 1.5]
	var wall_clock := 0.0
	var step := 0
	var prev_cnt := 0
	var wall_at := {}
	while not bool(s.get("briefing_done", false)) and step < 120:
		BattleClock.set_speed(speed_plan[step % speed_plan.size()])
		step += 1
		wall_clock += 0.5
		DejaVu.tick(w, 0.5 * Engine.time_scale)
		while prev_cnt < s.voice_log.size():
			wall_at[str(s.voice_log[prev_cnt])] = wall_clock
			prev_cnt += 1
	Engine.time_scale = prev_scale
	BattleClock.leave_battle()
	var d1 := float(wall_at.get("Mis_xS2_ZofiaBriefing03", 0.0)) - float(wall_at.get("Mis_xS2_ZofiaBriefing01", 0.0))
	var d2 := float(wall_at.get("Mis_xS2_ZofiaBriefing04", 0.0)) - float(wall_at.get("Mis_xS2_ZofiaBriefing03", 0.0))
	var d3 := float(wall_at.get("Mis_xS2_ZofiaBriefing02", 0.0)) - float(wall_at.get("Mis_xS2_ZofiaBriefing04", 0.0))
	var d4 := float(wall_at.get("EVA_BattlefieldControlOnline", 0.0)) - float(wall_at.get("Mis_xS2_ZofiaBriefing02", 0.0))
	expect(bool(s.get("briefing_done", false)) and absf(wall_clock - 31.5) <= 1.0 and d1 >= 6.13 and d2 >= 10.61 and d3 >= 6.69 and d4 >= 5.53, "简报中途频繁在 0.5x~3.0x 动态变速，墙钟总长与全部语音间隔仍严格守恒零叠音 (wall=%.1fs gaps=%.1f/%.1f/%.1f/%.1f)" % [wall_clock, d1, d2, d3, d4])
