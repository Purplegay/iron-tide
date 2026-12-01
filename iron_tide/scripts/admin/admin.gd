extends Control
## admin/ 后台主界面。通过主菜单的「后台」按钮进入。
## 标签页：GM 控制台 / 天赋技能调参 / 数据编译器 / 经济调参 / 系统状态。

const DataCompilerScript := preload("res://scripts/admin/data_compiler.gd")
const EconomyEditorScript := preload("res://scripts/admin/economy_editor.gd")
const GMConsoleScript := preload("res://scripts/admin/gm_console.gd")
const CampaignCG := preload("res://scripts/ui/campaign_cg_catalog.gd")
const ExpeditionResearch := preload("res://scripts/expedition/research.gd")
const Academy := preload("res://scripts/rules/academy.gd")

@onready var kit = UiKit
var _info_body: VBoxContainer

func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)

	var bg := ColorRect.new()
	bg.color = Color(0.04, 0.05, 0.07)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bg)

	var pad := MarginContainer.new()
	pad.set_anchors_preset(Control.PRESET_FULL_RECT)
	pad.add_theme_constant_override("margin_left", 14)
	pad.add_theme_constant_override("margin_right", 14)
	pad.add_theme_constant_override("margin_top", 10)
	pad.add_theme_constant_override("margin_bottom", 10)
	add_child(pad)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 8)
	pad.add_child(vb)

	# 顶栏
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 10)
	vb.add_child(top)
	top.add_child(kit.make_label("IRON TIDE · 后台控制台", 22, kit.COL_ACCENT_2))
	var sub := kit.make_label("开发调试、GM 工具与数值调参工作台", 13, kit.COL_DIM)
	top.add_child(sub)
	var sp := Control.new()
	sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(sp)
	var back := kit.make_button("返回主菜单")
	back.pressed.connect(func(): get_tree().change_scene_to_file("res://scenes/main.tscn"))
	top.add_child(back)

	vb.add_child(kit.divider())

	var tabs := TabContainer.new()
	tabs.size_flags_vertical = Control.SIZE_EXPAND_FILL
	tabs.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vb.add_child(tabs)

	# GM 控制台（默认首页）
	var wrap := Control.new()
	wrap.name = "GM 控制台"
	tabs.add_child(wrap)
	var gc = GMConsoleScript.new()
	gc.embed_mode = true
	wrap.add_child(gc)

	# 天赋技能调参
	var tuning = preload("res://scripts/admin/progression_editor.gd").new()
	tuning.name = "天赋技能调参"
	tuning.embedded = true
	tabs.add_child(tuning)

	# 数据编译器
	var dc = DataCompilerScript.new()
	dc.name = "数据编译器"
	tabs.add_child(dc)

	# 经济调参
	var ee = EconomyEditorScript.new()
	ee.name = "经济调参"
	tabs.add_child(ee)

	# 系统状态
	var info := _make_info_tab()
	info.name = "系统状态"
	tabs.add_child(info)

	tabs.tab_changed.connect(func(idx: int):
		if tabs.get_tab_control(idx) == info:
			_refresh_info_tab())

func _make_info_tab() -> Control:
	var sc := kit.make_scroll()
	var pad := MarginContainer.new()
	pad.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pad.add_theme_constant_override("margin_left", 8)
	pad.add_theme_constant_override("margin_right", 8)
	pad.add_theme_constant_override("margin_top", 8)
	pad.add_theme_constant_override("margin_bottom", 8)
	sc.add_child(pad)

	_info_body = VBoxContainer.new()
	_info_body.add_theme_constant_override("separation", 10)
	_info_body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pad.add_child(_info_body)
	_refresh_info_tab()
	return sc

func _refresh_info_tab() -> void:
	if _info_body == null:
		return
	for child in _info_body.get_children():
		_info_body.remove_child(child)
		child.queue_free()

	var cols := HBoxContainer.new()
	cols.add_theme_constant_override("separation", 12)
	cols.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_info_body.add_child(cols)

	# 左栏：局外存档与资源总览
	var left_card := kit.make_panel(Color(0.085, 0.105, 0.145, 0.96), Color(0.22, 0.34, 0.48, 0.85), 6, 1, 10)
	left_card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cols.add_child(left_card)
	var lb := VBoxContainer.new()
	lb.add_theme_constant_override("separation", 5)
	left_card.add_child(lb)

	lb.add_child(kit.make_label("局外资源与存档", 15, kit.COL_GOLD))
	lb.add_child(kit.divider())
	lb.add_child(kit.make_label("  • 军需券：%d　·　战略核心：%d" % [int(MetaProgress.balance("credits")), int(MetaProgress.balance("cores"))], 13, kit.COL_GOLD))
	lb.add_child(kit.make_label("  • 钻石：%d　·　战略点：%d" % [int(MetaProgress.balance("diamonds")), int(MetaProgress.balance("war_points"))], 13, kit.COL_ACCENT_2))
	lb.add_child(kit.make_label("  • 技能券：%d　·　皮肤券：%d　·　技能碎片：%d" % [
		int(MetaProgress.academy.get("tickets", 0)),
		int(MetaProgress.academy.get("skin_ticket", 0)),
		int(MetaProgress.academy.get("card_shards", 0))
	], 13, kit.COL_TEXT))
	lb.add_child(kit.make_label("  • 天赋点：未分配 %d / 累计 %d" % [MetaProgress.unassigned_talent_points(), MetaProgress.owned_talent_points], 13, kit.COL_TEXT))
	lb.add_child(kit.make_label("  • 当前档位：%s（已解锁 %d 档）" % [MetaProgress.current_tier_data().get("name", MetaProgress.current_tier), MetaProgress.unlocked_tiers.size()], 13, kit.COL_TEXT))

	var bonus := MetaProgress.stat_bonuses()
	lb.add_child(kit.make_label("  • 全局加成：攻击 ×%.2f / 护甲 ×%.2f / 生命 ×%.2f / 速度 ×%.2f" % [
		bonus.attack_bonus, bonus.defense_bonus, bonus.hp_bonus, bonus.speed_bonus
	], 13, kit.COL_OK))
	lb.add_child(kit.make_label("  • 挂机速率：军需券 %.0f/时 · 核心 %.1f/时 · 上限 %.1f 小时" % [
		MetaProgress.hourly_rate().credits, MetaProgress.hourly_rate().cores, MetaProgress.cap_hours()
	], 13, kit.COL_DIM))

	var hero_unlocked := 0
	for hid: String in Academy.HEROES:
		if Academy.hero_build_count(MetaProgress, hid) >= Academy.hero_requirement(hid):
			hero_unlocked += 1
	var exp_levels := 0
	var exp_cap := 0
	for branch: String in ExpeditionResearch.NODES:
		exp_levels += ExpeditionResearch.current_level(branch)
		exp_cap += ExpeditionResearch.NODES[branch].size()
	var cg_total := 0
	var cg_owned := 0
	for group: Dictionary in CampaignCG.GROUPS:
		for clip in group.get("clips", []):
			cg_total += 1
			if MetaProgress.campaign_cg.get(str(clip[0])) == true:
				cg_owned += 1
	lb.add_child(kit.hsep(4))
	lb.add_child(kit.make_label("养成解锁进度", 15, kit.COL_ACCENT))
	lb.add_child(kit.divider())
	lb.add_child(kit.make_label("  • 永久科技：%d 项　·　可用技能：%d / %d" % [MetaProgress.researched_count(), MetaProgress.owned_skill_count(), MetaProgress.total_skill_count()], 13, kit.COL_TEXT))
	lb.add_child(kit.make_label("  • 已解锁英雄：%d / %d　·　远征研究：%d / %d 级" % [hero_unlocked, Academy.HEROES.size(), exp_levels, exp_cap], 13, kit.COL_TEXT))
	lb.add_child(kit.make_label("  • 战役 CG 收藏：%d / %d　·　已拥有外观：%d 项" % [cg_owned, cg_total, MetaProgress.owned_cosmetics.size()], 13, kit.COL_TEXT))

	# 右栏：数据规模与当前模式状态
	var right_card := kit.make_panel(Color(0.085, 0.105, 0.145, 0.96), Color(0.22, 0.34, 0.48, 0.85), 6, 1, 10)
	right_card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cols.add_child(right_card)
	var rb := VBoxContainer.new()
	rb.add_theme_constant_override("separation", 5)
	right_card.add_child(rb)

	rb.add_child(kit.make_label("数据配置总览", 15, kit.COL_ACCENT))
	rb.add_child(kit.divider())
	for row in [
		["版本", "v" + str(ProjectSettings.get_setting("application/config/version", ""))],
		["units.json", "%d 个单位 · %d 个建筑" % [GameData.units.size(), GameData.buildings.size()]],
		["combat.json", "%d 攻击类型 × %d 护甲类型" % [GameData.combat_attack_types.size(), GameData.combat_armor_types.size()]],
		["factions.json", "%d 个阵营" % GameData.factions.size()],
		["meta.json", "%d 档位 · %d 后勤升级 · %d 技能" % [GameData.meta_config.get("tiers", []).size(), GameData.meta_config.get("upgrades", []).size(), GameData.skills.size()]],
		["waves.json", "%d 个战役／挑战任务" % GameData.missions.size()],
	]:
		rb.add_child(kit.make_label("  • %s：%s" % [row[0], row[1]], 13, kit.COL_TEXT))

	rb.add_child(kit.hsep(4))
	rb.add_child(kit.make_label("当前模式状态", 15, kit.COL_OK))
	rb.add_child(kit.divider())
	var exp_text := "第 %d 关 · 补给 %d" % [int(Expedition.state.get("stage", 1)), int(Expedition.state.get("supplies", 0))] if not Expedition.state.is_empty() else "无进行中远征"
	var wz_text := "已永久开放" + (
		"（第 %d/%d 回合 · 资金 %d · 补给 %d）" % [int(Warzone.state.get("turn", 1)), int(Warzone.state.get("max_turns", 36)), int(Warzone.state.get("funds", 0)), int(Warzone.state.get("supply", 0))]
		if Warzone.has_active_save() else "（无战区存档）"
	)
	rb.add_child(kit.make_label("  • 肉鸽远征：%s" % exp_text, 13, kit.COL_TEXT))
	rb.add_child(kit.make_label("  • 战区指挥（SLG）：%s" % wz_text, 13, kit.COL_TEXT))

	rb.add_child(kit.hsep(4))
	var note := kit.make_label(
		"提示：数据编译器与经济调参器会直接改写内存配置并即时生效；仅在编辑器／未打包环境下可写回 res://data/。", 12, kit.COL_DIM)
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	rb.add_child(note)

func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and event.keycode == KEY_ESCAPE:
		get_tree().change_scene_to_file("res://scenes/main.tscn")
