extends RichTextLabel

const Academy=preload("res://scripts/rules/academy.gd")
const Showcase=preload("res://scripts/ui/unit_showcase.gd")

func _ready() -> void:
	bbcode_enabled=true
	fit_content=true
	scroll_active=false
	mouse_filter=Control.MOUSE_FILTER_PASS
	add_theme_font_size_override("normal_font_size",get_theme_font_size("font_size","Label"))

func show_requirement(hero:String,count:int) -> void:
	if hero in Academy.Stars.IDS:
		text="中立英雄 · 各阵营均可在中立英雄制造所招募，同一位英雄同时在场一人。"
		return
	if hero in ["FV","HARV"]:
		text=("已解锁" if count>0 else "尚未解锁")+"　·　"+("己方步兵登上普通多功能步兵车，当场晋升，每局一次。" if hero=="FV" else "同一辆武装矿车先打伤敌人，再采矿入仓。后续局首辆付费生产的武装矿车晋升，每局一次。")
		return
	var goal:=Academy.hero_requirement(hero)
	var units:=PackedStringArray()
	var arrival:String
	var action:="累计生产"
	if hero=="ORCA":
		for id:String in Academy.PEREGRINE_PRODUCTS:
			units.append(unit_link(id))
		action="累计主动生产以下任一机型"
		arrival="达标从下一局生效。扩展遭遇战中，盟军玩家首次生产上述机型时额外赠送游隼，原机保留，游隼不占机场位。"
	elif hero in ["TNKD","TERROR"]:
		var direct := int(MetaProgress.academy.get("hero_builds",{}).get(hero,0))
		var alt := Academy.pair6_alt_count(MetaProgress,hero)
		var alt_goal := Academy.pair6_alt_goal(hero)
		var unlocked := count >= goal
		var unit_name:String = GameData.get_unit(hero).name
		if hero=="TNKD":
			text="%s　·　双路径任一解锁：累计生产 %s %d / %d，或累计生产任意盟军战斗地面载具 %d / %d。扩展遭遇战：德国建成战车工厂直接免费赠送钨锋；其余盟军国家需建成战车工厂 + 空指部并付费生产 3 辆盟军战斗载具后增援出场（每局限 1 辆）。"%["已解锁" if unlocked else "尚未解锁",unit_link(hero),direct,goal,alt,alt_goal]
		else:
			text="%s　·　双路径任一解锁：累计训练 %s %d / %d，或累计训练任意苏联战斗步兵 %d / %d。扩展遭遇战：古巴建成兵营直接免费赠送燃芯；其余苏联国家需建成兵营 + 雷达并付费训练 5 名苏联战斗步兵后增援出场（每局限 1 名，绝不自杀）。"%["已解锁" if unlocked else "尚未解锁",unit_link(hero),direct,goal,alt,alt_goal]
		return
	else:
		units.append(unit_link(hero))
		var unit_name:String=GameData.get_unit(hero).name
		if hero in Unit.TankHero.IDS:
			arrival="每场扩展遭遇战，对应阵营车厂就绪后自动赠送 1 辆%s，不占生产队列。"%Academy.HEROES[hero]
		elif hero=="TTNK":
			action="累计主动生产"
			arrival="达标从下一局生效。每局第三辆%s完成时额外赠送雷铸，原车保留。"%unit_name
		elif hero in Academy.Commandos.IDS:
			action="兵营累计主动生产"
			arrival="达标从下一局生效。每场扩展遭遇战首名主动生产的%s满军衔出厂，带 ☆ 英雄标记。远征中，招募英雄、超时空编制普通兵和兵营普通兵各可同时在场一名。"%unit_name
		else:
			action="兵营累计生产"
			arrival="解锁后，每场扩展遭遇战首名%s以英雄「%s」身份满军衔出厂。"%[unit_name,Academy.HEROES[hero]]
	text="%s　·　%s %s　%d / %d。%s"%["已解锁" if count>=goal else "尚未解锁",action,"、".join(units),count,goal,arrival]

func unit_link(id:String) -> String:
	return "[hint=%s][color=#%s][u]%s[/u][/color][/hint]"%[id,UiKit.COL_ACCENT_2.to_html(false),GameData.get_unit(id).name]

func _make_custom_tooltip(id:String) -> Object:
	if not GameData.unit_index.has(id):return null
	var panel:=UiKit.make_panel(UiKit.COL_PANEL,UiKit.COL_ACCENT_2)
	var column:=VBoxContainer.new()
	panel.add_child(column)
	column.add_child(UiKit.make_label(GameData.get_unit(id).name,16,UiKit.COL_ACCENT_2))
	var model:=Showcase.new()
	model.ready.connect(model.show_unit.bind(id),CONNECT_ONE_SHOT)
	column.add_child(model)
	return panel
