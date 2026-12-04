extends Node

const BattleScreenScript := preload("res://scripts/screens/battle_screen.gd")

var checks := 0
var failed := 0

func check(ok: bool, msg: String) -> void:
	checks += 1
	if not ok:
		failed += 1
	print(("PASS " if ok else "FAIL ") + msg)

func _ready() -> void:
	call_deferred("_run")

func _find_poster(root: Node) -> TextureRect:
	if root == null:
		return null
	var hit := root.find_child("VictoryPoster", true, false)
	if hit is TextureRect:
		return hit
	return null

func _find_button(root: Node, text: String) -> Button:
	if root == null:
		return null
	if root is Button and root.text == text:
		return root
	for child in root.get_children():
		var hit := _find_button(child, text)
		if hit != null:
			return hit
	return null

func _verify_skirmish_victory(country_label: String, expected_faction: String, expected_path: String, expect_wide: bool) -> void:
	BattleRequest.reset()
	BattleRequest.skirmish = true
	BattleRequest.mission_id = "skirmish"
	BattleRequest.skirmish_config = {
		"map_layout": "exp_plain",
		"fog_of_war": false,
		"superweapons": false,
		"starting_funds": 10000,
		"houses": [
			{"slot": 0, "country": country_label, "team": 1, "human": true},
			{"slot": 1, "country": "Americans", "team": 2, "difficulty": "easy"},
		],
	}
	var screen := BattleScreenScript.new()
	add_child(screen)
	await get_tree().process_frame
	var actual_faction: String = screen.battle.roster_faction("ally")
	check(actual_faction == expected_faction, "%s roster_faction=%s (expect %s)" % [country_label, actual_faction, expected_faction])
	screen.battle.end_battle(true, false, true)
	check(screen.result_overlay != null and screen.result_overlay.name == "VictoryAnnouncement", "%s opens VictoryAnnouncement" % country_label)
	var poster := _find_poster(screen.result_overlay)
	check(poster != null, "%s creates VictoryPoster node" % country_label)
	if poster != null:
		check(poster.visible, "%s VictoryPoster is visible" % country_label)
		check(poster.texture != null, "%s VictoryPoster texture loaded" % country_label)
		if poster.texture != null:
			check(poster.texture.resource_path == expected_path, "%s poster path=%s (expect %s)" % [country_label, poster.texture.resource_path, expected_path])
			var tsz := poster.texture.get_size()
			check(tsz.x > 100.0 and tsz.y > 100.0, "%s poster texture non-empty (%dx%d)" % [country_label, int(tsz.x), int(tsz.y)])
			if expect_wide:
				check(poster.custom_minimum_size.x > 250.0 and poster.custom_minimum_size.x > poster.custom_minimum_size.y, "%s wide emblem preserves landscape size (%s)" % [country_label, str(poster.custom_minimum_size)])
			else:
				check(is_equal_approx(poster.custom_minimum_size.x, 210.0) and poster.custom_minimum_size.y >= poster.custom_minimum_size.x, "%s portrait poster keeps RA3 vertical layout (%s)" % [country_label, str(poster.custom_minimum_size)])
	var proceed := _find_button(screen.result_overlay, "查看结算")
	check(proceed != null, "%s has proceed button" % country_label)
	if proceed != null:
		proceed.pressed.emit()
		await get_tree().process_frame
		check(_find_button(screen.result_overlay, "重新挑战") != null, "%s proceed transitions to settlement card" % country_label)
	if country_label == "GDI":
		var viewport := SubViewport.new()
		add_child(viewport)
		screen.overlay_layer.reparent(viewport)
		for dimensions in [Vector2i(1600, 900), Vector2i(1920, 1080), Vector2i(1200, 675)]:
			viewport.size = dimensions
			await _check_results(screen, dimensions)
		viewport.queue_free()
	screen.queue_free()
	await get_tree().process_frame

func _check_results(screen: BattleScreen, dimensions: Vector2i) -> void:
	for outcome in ["胜利", "失败", "平局", "长奖励"]:
		var data := {"mission":"skirmish", "win":outcome in ["胜利", "长奖励"], "draw":outcome == "平局",
			"cnc4_xp":2900, "cnc4_before":12, "cnc4_after":13,
			"cnc4_breakdown":{"完赛":1500,"胜利":500,"表现":500,"难度":400,"新手":0},
			"alliance_reward":{"allies":2,"discount":20,"correction":0,"percent":80},
			"rewards":{"credits":1650,"cores":16}}
		if outcome == "长奖励":
			data.cosmetic_rewards = []
			for i in 40:
				data.cosmetic_rewards.append("test_%d" % i)
		screen._show_result(data)
		for frame in 4:
			await get_tree().process_frame
		var bounds := screen.result_overlay.get_global_rect()
		var panel := screen.result_overlay.find_children("*", "PanelContainer", true, false)[0] as Control
		var rect := panel.get_global_rect()
		check(bounds.size == Vector2(dimensions), outcome + " 视口尺寸")
		print("layout ", outcome, " ", bounds, " ", rect)
		check(bounds.encloses(rect) and bounds.get_center().distance_to(rect.get_center()) <= 1.0, outcome + " 面板完整居中")
		var details := panel.find_children("*", "ScrollContainer", true, false)[0] as ScrollContainer
		check(details.size.y > 0 and not details.get_h_scroll_bar().visible, outcome + " 正文可见且无需横滚")
		check(details.get_v_scroll_bar().visible == (outcome == "长奖励"), outcome + " 按需滚动")
		if outcome == "长奖励":
			details.scroll_vertical = int(details.get_v_scroll_bar().max_value)
			await get_tree().process_frame
			var body := details.get_child(0) as Control
			check(details.scroll_vertical > 0 and body.get_global_rect().end.y <= details.get_global_rect().end.y + 1, "可滚到奖励末尾")
		for caption in ["重新挑战", "选择关卡", "前往驻防", "返回主菜单"]:
			var button := _find_button(panel, caption)
			check(button != null and button.is_visible_in_tree() and button.size.y > 0 and rect.encloses(button.get_global_rect()) and bounds.encloses(button.get_global_rect()), outcome + " 可见 " + caption)

func _run() -> void:
	# 1. 映射表与静态资源校验
	var map_cases := {
		"allied": "res://assets/ra3/ui/victory/allied.png",
		"ra3_allied": "res://assets/ra3/ui/victory/allied.png",
		"soviet": "res://assets/ra3/ui/victory/soviet.png",
		"ra3_soviet": "res://assets/ra3/ui/victory/soviet.png",
		"japan": "res://assets/ra3/ui/victory/japan.png",
		"ra3_japan": "res://assets/ra3/ui/victory/japan.png",
		"gdi": "res://assets/cnc4/ui/victory/gdi.png",
		"cnc4_gdi": "res://assets/cnc4/ui/victory/gdi.png",
		"nod": "res://assets/cnc4/ui/victory/nod.png",
		"cnc4_nod": "res://assets/cnc4/ui/victory/nod.png",
	}
	for faction in map_cases:
		var expected: String = map_cases[faction]
		var got := BattleScreenScript.victory_poster_path(faction)
		check(got == expected, "map %s -> %s" % [faction, got])
		check(ResourceLoader.exists(got), "resource exists %s" % got)
		var tex: Texture2D = load(got)
		check(tex != null and tex.get_width() > 100 and tex.get_height() > 100, "texture loads %s" % got)
		var sz := BattleScreenScript.victory_poster_size(tex, Vector2(1600, 900))
		check(sz.x >= 210.0 and sz.y >= 180.0 and sz.x <= 360.0 and sz.y <= 304.0, "poster size within bounds for %s: %s" % [faction, str(sz)])

	# 2. 真实 BattleScreen 遭遇战结算端到端校验（覆盖 RA2 / RA3 苏联 / C&C4 GDI）
	await _verify_skirmish_victory("Americans", "allied", "res://assets/ra3/ui/victory/allied.png", false)
	await _verify_skirmish_victory("Russians", "soviet", "res://assets/ra3/ui/victory/soviet.png", false)
	await _verify_skirmish_victory("RA3Soviet", "ra3_soviet", "res://assets/ra3/ui/victory/soviet.png", false)
	await _verify_skirmish_victory("GDI", "gdi", "res://assets/cnc4/ui/victory/gdi.png", true)

	print("VICTORY_POSTER_REGRESSION checks=%d failed=%d" % [checks, failed])
	get_tree().quit(0 if failed == 0 else 1)
