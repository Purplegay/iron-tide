extends "res://tests/ra3_damage_adapter_regression.gd"

func exercise_mode(mode: String) -> void:
	if mode == MatchRules.RA2:
		return
	setup_logistics_scene(mode, "苏俄")
	for node in battle.units + battle.buildings:
		node.free()
	battle.units.clear()
	battle.buildings.clear()
	if battle.fog != null:
		battle.fog.free()
		battle.fog = null

	# 1. 5 大战术目标归类 & 剔除底层护甲噪点
	for pair in [
		["E2", "步兵"], ["FLAKT", "步兵"], ["SHK", "步兵"],
		["FV", "轻甲"],
		["HTK", "重甲"], ["HTNK", "重甲"], ["APOC", "重甲"], ["MTNK", "重甲"],
		["ZEP", "空中"], ["ORCA", "空中"],
	]:
		var u = make_target(pair[0])
		check(CombatMath.tactical_armor_label(u) == pair[1], "战术护甲归类 %s -> %s" % [pair[0], pair[1]], CombatMath.tactical_armor_label(u))
		remove_actor(u)

	var pwr = battle._place_building("NAPOWR", "enemy", Vector2(2100, 1900), true)
	check(CombatMath.tactical_armor_label(pwr) == "建筑", "建筑归类为建筑", CombatMath.tactical_armor_label(pwr))
	remove_actor(pwr)

	for uid in ["E2", "HTNK", "SHK", "FLAKT", "HTK", "APOC", "V3", "MTNK", "SNIPE", "C4GDI_HUNTER"]:
		var d := GameData.get_unit(uid)
		var desc := CombatMath.describe_weapon(d.get("weapon", {}))
		for forbidden in ["特殊甲一", "特殊甲二", "木甲", "板甲", "防空甲"]:
			check(not desc.contains(forbidden), "%s 克制文案不含底层术语 %s" % [uid, forbidden], desc)
		var bb := CombatMath.format_tactical_bbcode(d)
		check(not bb.is_empty() and not bb.contains("\n"), "%s 详情克制条为单行非空" % uid, bb)

	# 2. 零延迟光标角标 + 全阵营单选/多选极简铭牌
	var cursor = battle.command_cursor
	var enemy_apoc = make_target("APOC")
	var enemy_air = make_target("ORCA")
	var ally_rhino1 = actor("HTNK", "ally", Vector2(1500, 1800))
	var ally_rhino2 = actor("HTNK", "ally", Vector2(1540, 1800))
	var ally_con1 = actor("E2", "ally", Vector2(1580, 1800))
	var ally_con2 = actor("E2", "ally", Vector2(1610, 1800))
	var ally_flak = actor("HTK", "ally", Vector2(1650, 1800))
	var ally_hunter = actor("C4GDI_HUNTER", "ally", Vector2(1690, 1800))

	# 单选犀牛打重坦 -> 克制 + 绿角标
	battle.clear_selection()
	battle.selected_units.append(ally_rhino1)
	cursor.state = "attack"
	cursor._refresh_hover_name(enemy_apoc, Vector2(520, 400), 0.0, "attack")
	check(cursor._counter_badge.visible and cursor._counter_badge.grade == "strong", "单选犀牛指天启零延迟显示绿色克制角标", cursor._counter_badge.grade)
	check(cursor._counter_badge.size.x >= 32.0 and cursor._counter_badge.size.y >= 32.0, "克制光标红绿角标尺寸已放大至 >=32px", str(cursor._counter_badge.size))
	cursor._refresh_hover_name(enemy_apoc, Vector2(520, 400), (cursor.NAME_DELAY + 0.02) * Engine.time_scale, "attack")
	check(cursor._name_plate.visible and cursor._name_label.text == enemy_apoc.display_name, "铭牌首行保持纯单位名", cursor._name_label.text)
	check(cursor._armor_label.visible and cursor._armor_label.text == "重甲", "敌军铭牌附带5大护甲标签", cursor._armor_label.text)
	check(cursor.counter_hint_text().contains("▲ 克制"), "单选犀牛指天启显示强克制", cursor.counter_hint_text())
	var badge_rect := Rect2(cursor._counter_badge.position, cursor._counter_badge.size)
	var plate_rect := Rect2(cursor._name_plate.position, cursor._name_plate.get_combined_minimum_size())
	check(not badge_rect.intersects(plate_rect), "放大后的光标克制角标与下方铭牌不重叠", "%s vs %s" % [str(badge_rect), str(plate_rect)])
	check(int(cursor._counter_labels[0].get_theme_font_size("font_size")) >= 15, "铭牌克制红绿行字号已放大至 >=15px")

	# 单选动员兵打重坦 -> 刮痧 + 红角标
	battle.clear_selection()
	battle.selected_units.append(ally_con1)
	cursor._refresh_hover_name(enemy_apoc, Vector2(520, 400), 0.01, "attack")
	check(cursor._counter_badge.visible and cursor._counter_badge.grade == "weak", "单选动员兵指天启零延迟显示红色刮痧角标", cursor._counter_badge.grade)
	check(cursor.counter_hint_text().contains("▼ 刮痧 25%"), "单选动员兵指天启显示刮痧25%", cursor.counter_hint_text())

	# 单选犀牛指空军 -> 不可防空 + 灰叉角标
	battle.clear_selection()
	battle.selected_units.append(ally_rhino1)
	cursor._refresh_hover_name(enemy_air, Vector2(560, 320), 0.0, "blocked")
	check(cursor._counter_badge.visible and cursor._counter_badge.grade == "blocked", "陆军指空军零延迟显示不可攻击角标", cursor._counter_badge.grade)
	cursor._refresh_hover_name(enemy_air, Vector2(560, 320), (cursor.NAME_DELAY + 0.02) * Engine.time_scale, "blocked")
	check(cursor._armor_label.text == "空中" and cursor.counter_hint_text().contains("不可防空"), "陆军指空军显示不可防空", cursor.counter_hint_text())

	# 混编多选（2犀牛 + 2动员兵 + 1防空车）指天启 -> 极简人数汇总
	battle.clear_selection()
	battle.selected_units.assign([ally_rhino1, ally_rhino2, ally_con1, ally_con2, ally_flak])
	cursor._refresh_hover_name(enemy_apoc, Vector2(520, 400), 0.0, "attack")
	cursor._refresh_hover_name(enemy_apoc, Vector2(520, 400), (cursor.NAME_DELAY + 0.02) * Engine.time_scale, "attack")
	var mix_ground: String = cursor.counter_hint_text()
	check(mix_ground.contains("▲2") and mix_ground.contains("▼3"), "混编指天启极简统计 ▲2 ▼3", mix_ground)

	# 同混编指空军 -> ▲1 ✕4
	cursor._refresh_hover_name(enemy_air, Vector2(560, 320), 0.0, "attack")
	cursor._refresh_hover_name(enemy_air, Vector2(560, 320), (cursor.NAME_DELAY + 0.02) * Engine.time_scale, "attack")
	var mix_air: String = cursor.counter_hint_text()
	check(mix_air.contains("▲1") and mix_air.contains("✕4"), "混编指空军极简统计 ▲1 ✕4", mix_air)

	# 伪装敌军不泄露角标与铭牌
	enemy_apoc.special["disguise"] = "E2"
	cursor._refresh_hover_name(enemy_apoc, Vector2(520, 400), 0.01, "attack")
	check(not cursor._name_plate.visible and not cursor._counter_badge.visible, "伪装敌军同时隐藏铭牌与克制角标")
	enemy_apoc.special.erase("disguise")

	# C&C4 单选兼容 + 取消选择清角标
	battle.clear_selection()
	battle.selected_units.append(ally_hunter)
	var enemy_grizzly = make_target("MTNK")
	cursor._refresh_hover_name(enemy_grizzly, Vector2(600, 400), 0.0, "attack")
	cursor._refresh_hover_name(enemy_grizzly, Vector2(600, 400), (cursor.NAME_DELAY + 0.02) * Engine.time_scale, "attack")
	check(cursor.counter_hint_text().contains("200%") and cursor._counter_badge.grade == "strong", "C&C4 猎手悬停灰熊同步新角标与铭牌", cursor.counter_hint_text())
	battle.clear_selection()
	cursor._refresh_hover_name(enemy_grizzly, Vector2(600, 400), 0.01, "select")
	check(not cursor._counter_badge.visible and cursor.counter_hint_text().is_empty(), "取消选择后立刻隐藏角标与克制行")

	# 3. 生产栏微点 + 悬停敌军自动绿框高亮（含 3s 移鼠记忆）+ Inspector 单行置顶彩色条
	var hud = screen.hud
	var hand = battle._place_building("NAHAND", "ally", Vector2(1200, 1600), true)
	var weap = battle._place_building("NAWEAP", "ally", Vector2(1350, 1600), true)
	hand._buildup_play = -1.0
	weap._buildup_play = -1.0
	hud.select_prod_tab("vehicle")
	hud._refresh_production()
	await get_tree().process_frame
	check(hud._prod_buttons.has("HTNK") and hud._prod_buttons["HTNK"].role_badge_color == CombatMath.ROLE_BADGE_COLORS["anti_armor"], "犀牛 Cameo 带有反甲色点")
	check(hud._prod_buttons.has("HTK") and hud._prod_buttons["HTK"].role_badge_color == CombatMath.ROLE_BADGE_COLORS["anti_air"], "防空履带 Cameo 带有防空色点")
	check(hud._prod_buttons.has("HARV") and hud._prod_buttons["HARV"].role_badge_color.a < 0.05, "采矿车不显示冗余定位点")

	# 悬停敌方重坦 -> 犀牛亮反制绿框，防空履带和采矿车不亮
	battle.hover_entity = enemy_apoc
	hud._refresh_counter_highlights(true)
	check(hud._prod_buttons["HTNK"].counter_highlight, "悬停敌方天启时右侧犀牛自动亮绿框")
	check(not hud._prod_buttons["HTK"].counter_highlight and not hud._prod_buttons["HARV"].counter_highlight, "非克制单位不亮绿框")

	# 模拟玩家移鼠前往右侧栏（hover_entity 变空）-> 3 秒记忆窗口内绿框保持
	battle.hover_entity = null
	hud._refresh_counter_highlights()
	check(hud._prod_buttons["HTNK"].counter_highlight, "移鼠至右侧栏期间保持 3s 反制绿框记忆")

	# 悬停空军 -> 防空履带亮绿框，犀牛灭绿框
	battle.hover_entity = enemy_air
	hud._refresh_counter_highlights()
	check(hud._prod_buttons["HTK"].counter_highlight and not hud._prod_buttons["HTNK"].counter_highlight, "悬停敌方空军时自动切换为高亮防空履带")

	# 记忆过期后全部恢复安静
	battle.hover_entity = null
	hud._counter_enemy_msec = Time.get_ticks_msec() - hud.COUNTER_MEMORY_MSEC - 500
	hud._refresh_counter_highlights()
	check(not hud._prod_buttons["HTK"].counter_highlight and not hud._prod_buttons["HTNK"].counter_highlight, "超过记忆窗口后自动清除反制高亮")

	# ProductionInspector 单行置顶彩色条 + 简介保持原格式 + 折叠联动
	var inspector = hud._production_inspector
	inspector.inspect(hud._prod_buttons["HTNK"])
	check(inspector.tactical_bar.visible and inspector.tactical_bar.text.contains("重甲") and not inspector.tactical_bar.text.contains("\n"), "ProductionInspector 置顶单行彩色克制条可见", inspector.tactical_bar.text)
	check(inspector.description.text.begins_with("简介　") and not inspector.description.text.contains("克制："), "详情正文保持简介开头且去除重复旧克制行", inspector.description.text)
	inspector._set_folded(true)
	check(not inspector.tactical_bar.visible, "详情栏折叠时同步隐藏克制条")
	inspector._set_folded(false)

	screen.free()
	Music.stop()
	Ra2Sfx.stop_all()
	await get_tree().process_frame
