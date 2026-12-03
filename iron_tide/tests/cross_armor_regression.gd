extends "res://tests/ra3_damage_adapter_regression.gd"

func exercise_mode(mode: String) -> void:
	if mode == MatchRules.RA2: return
	setup_logistics_scene(mode,"美国")
	for node in battle.units+battle.buildings: node.free()
	battle.units.clear()
	battle.buildings.clear()
	if battle.fog!=null: battle.fog.free(); battle.fog=null
	var grizzly = make_target("MTNK")
	var mirage = make_target("R3MIRAGE")
	var hunter = make_target("C4GDI_HUNTER")
	for victim in [grizzly,mirage,hunter]:
		var id: String = victim.unit_id
		check(victim.ra2_armor == "heavy" and is_equal_approx(CombatMath.raw_damage(grizzly.weapon,victim.armor,victim.ra2_armor),65.0),"RA2 AP → "+id)
		var prism := Ra3MirageDamage.raw_damage(mirage.weapon,victim)
		var expected: float = {"MTNK":125.0,"R3MIRAGE":200.0,"C4GDI_HUNTER":375.0}[id]
		check(is_equal_approx(prism,expected),"RA3 PRISM → "+id,prism)
		check(Cnc4GdiAbilities.combat_chain_mult(hunter.weapon,victim)==2.0,"C&C4 加农 → "+id)
		check(Cnc4GdiAbilities.counter_hint(hunter.weapon,victim).contains("200%"),"提示与结算一致 "+id)
	for row in [["APOC","heavy"],["R3APOC","heavy"],["ZEP","heavy"],["AMCV","crawler"],["R3S_MCV","crawler"],["E1","light"],["R3S_CONS","light"],["DEST","medium_ground"],["ORCA","medium_air"],["C4GDI_TALON","light"]]:
		var victim = make_target(row[0])
		check(Cnc4GdiAbilities.armor_class(victim)==row[1],"护甲 "+row[0],Cnc4GdiAbilities.armor_class(victim))
		remove_actor(victim)
	var bulldog=make_target("C4GDI_BULLDOG")
	check(is_equal_approx(Ra3MirageDamage.raw_damage(mirage.weapon,bulldog),200.0*1.7*float(bulldog.data.hp)/360.0),"RA3 对轻型车采用 IFV 模板")
	var scatter = preload("res://scripts/units/ra3_scatter.gd")
	check(is_equal_approx(scatter.cannon_damage(100.0,bulldog),170.0*float(bulldog.data.hp)/360.0),"RA3 散射使用 IFV 炮击系数")
	check(is_equal_approx(Ra3Expansion.raw_damage(100.0,"NEUTRON",bulldog),100.0*float(bulldog.data.hp)/360.0),"RA3 扩展伤害只归一化一次")
	var kinds := ["GUN","CANNON","MISSILE","LASER","BLAST"]
	var matrix := {"E1":[2,1,1,0.5,1],"MTNK":[1,2,1,0.75,1],"ORCA":[1,1,2,0.75,1],"APOC":[0.5,1,0.75,2,1],"AMCV":[0.75,0.75,0.75,1,0.75],"GTGCAN":[0.5,0.5,0.5,0.5,2]}
	for id in matrix:
		var victim = battle._place_building(id,"enemy",Vector2(2300,2200),true) if id=="GTGCAN" else make_target(id)
		for i in kinds.size():
			check(Cnc4GdiAbilities.combat_chain_mult({"cnc4_category":kinds[i]},victim)==matrix[id][i],"EA 默认倍率 "+id+" "+kinds[i])
		remove_actor(victim)
	var cursor = battle.command_cursor
	battle.clear_selection()
	var ally = actor("C4GDI_HUNTER","ally",Vector2(1650,1800))
	battle.selected_units.append(ally)
	cursor.state="attack"
	cursor._refresh_hover_name(grizzly,Vector2(500,400),0.0)
	cursor._refresh_hover_name(grizzly,Vector2(500,400),(cursor.NAME_DELAY+0.01)*Engine.time_scale)
	check(cursor.counter_hint_text().contains("200%"),"单选猎手悬停灰熊显示克制",cursor.counter_hint_text())
	battle.clear_selection()
	cursor._refresh_hover_name(grizzly,Vector2(500,400),0.01)
	check(cursor._name_label.text==grizzly.display_name and cursor.counter_hint_text().is_empty(),"取消选择清除倍率",cursor.counter_hint_text())
	var mirage_profiles: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/ra3_mirage_targets.json")).profiles
	for id in Ra3MirageDamage.GDI_PROFILES:
		var key: String = Ra3MirageDamage.GDI_PROFILES[id]
		check(mirage_profiles.has(key) and Ra3Expansion.rules.target_profiles.profiles.has(key) and scatter.rules.cannon_armor.has(key),"三种 RA3 伤害模板 "+id)
	screen.free()
	Music.stop()
	Ra2Sfx.stop_all()
	await get_tree().process_frame
