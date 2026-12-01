extends VBoxContainer
signal demo_requested(card:String,unit_id:String)
const Loadouts=preload("res://scripts/rules/hero_loadouts.gd")
const Scope=preload("res://scripts/rules/skill_scope.gd")
const Icon=preload("res://scripts/ui/progression_icon.gd")
const Upgrade=preload("res://scripts/ui/progression_upgrade.gd")
var unit_id:=""
var inheritance:Label
var _slots_box: BoxContainer

func _init() -> void:
	add_theme_constant_override("separation", 6)
	resized.connect(_sync_slots_orientation)

func _sync_slots_orientation() -> void:
	if is_instance_valid(_slots_box):
		var eff_w := size.x if size.x > 0.0 else get_viewport_rect().size.x
		_slots_box.vertical = eff_w > 0.0 and eff_w < 680.0

func refresh(id:String) -> void:
	unit_id=id
	for child in get_children():remove_child(child);child.queue_free()
	var inh_panel := UiKit.make_panel(Color(0.055, 0.088, 0.132, 0.94), Color(0.18, 0.36, 0.54, 0.65), 6, 1, 8)
	add_child(inh_panel)
	var inh_col := VBoxContainer.new()
	inh_col.add_theme_constant_override("separation", 3)
	inh_panel.add_child(inh_col)
	inh_col.add_child(UiKit.make_label("继承本体改造 · "+str(GameData.get_unit(id).name),14,UiKit.COL_ACCENT_2))
	inheritance=UiKit.make_label("",12,UiKit.COL_OK)
	inheritance.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	inh_col.add_child(inheritance)
	var bonus:=MetaProgress.unit_stat_bonus(id)
	var track_parts:=PackedStringArray()
	for track in MetaProgress.unit_upgrade_tracks():
		var key:String=track.id
		if key=="skill" and MetaProgress.skill_training_benefits(id).is_empty():continue
		track_parts.append("%s Lv.%d / %d（%s）"%[track.name,MetaProgress.unit_level(id,key),track.max_level,"继承生效" if MetaProgress.effect_enabled("track",key,id) else "本体已停用"])
	var lines:=PackedStringArray([
		"火力 ×%.2f · 减伤系数 ×%.2f（与英雄训练叠加）"%[bonus.attack_bonus,bonus.defense_bonus],
		"  |  ".join(track_parts)
	])
	var benefits:=MetaProgress.skill_training_benefits(id)
	if not benefits.is_empty():lines.append(preload("res://scripts/rules/skill_training.gd").description(benefits,false))
	inheritance.text="\n".join(lines)
	if id in MetaProgress.Academy.Stars.IDS:return
	var head_row := HBoxContainer.new()
	head_row.add_theme_constant_override("separation", 8)
	add_child(head_row)
	head_row.add_child(UiKit.make_label("英雄独立装配 · W 主动 + 被动",14,UiKit.COL_ACCENT_2))
	var help:=UiKit.make_label("与普通兵种分开保存 · 共享已获卡牌等级",11,UiKit.COL_DIM)
	help.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	help.horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT
	help.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	head_row.add_child(help)
	var loadout:=Loadouts.effective(MetaProgress,id)
	_slots_box = BoxContainer.new()
	_slots_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_slots_box.add_theme_constant_override("separation", 10)
	_sync_slots_orientation()
	add_child(_slots_box)
	_slot(_slots_box,"active",str(loadout.active[0]))
	_slot(_slots_box,"passive",str(loadout.passive))

func _slot(parent:Control,kind:String,current:String) -> void:
	var is_active := kind == "active"
	var border_col := Color(0.76, 0.56, 0.18, 0.78) if is_active else Color(0.22, 0.44, 0.64, 0.78)
	var card := UiKit.make_panel(Color(0.062, 0.095, 0.142, 0.96), border_col, 6, 1, 10)
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	parent.add_child(card)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 4)
	card.add_child(box)
	var row:=HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	box.add_child(row)
	var badge := UiKit.make_panel(Color(0.22, 0.15, 0.06, 0.95) if is_active else Color(0.08, 0.20, 0.30, 0.95), border_col, 4, 1, 4)
	badge.custom_minimum_size = Vector2(30, 28)
	var badge_lbl := UiKit.make_label("W" if is_active else "被", 13, Color("#fde047") if is_active else UiKit.COL_ACCENT_2)
	badge_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	badge_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	badge.add_child(badge_lbl)
	row.add_child(badge)
	var title_lbl := UiKit.make_label("英雄 W 主动" if is_active else "英雄被动",13,UiKit.COL_ACCENT_2)
	title_lbl.custom_minimum_size.x = 76
	row.add_child(title_lbl)
	var picker:=OptionButton.new();picker.name=kind
	picker.add_theme_constant_override("icon_max_width",24)
	picker.custom_minimum_size.y = 30
	picker.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	row.add_child(picker)
	picker.add_item("（空）");picker.set_item_metadata(0,"")
	for card_data in MetaProgress.owned_skills(kind):
		if not UnitSkillLayout.compatible(unit_id,card_data.id,true) or (is_active and not UnitSkillLayout.equippable(unit_id,card_data.id,true)):continue
		var rank:=MetaProgress.Academy.card_rank(MetaProgress,card_data.id)
		picker.add_icon_item(Icon.texture(card_data.id),("专属 · " if Scope.exclusive(card_data) else "")+str(card_data.name)+" · Lv.%d"%rank)
		var index:=picker.item_count-1
		picker.get_popup().set_item_icon_max_width(index,24)
		picker.set_item_metadata(index,card_data.id)
		picker.get_popup().set_item_tooltip(index,MetaProgress.Academy.skill_description(card_data,rank))
		if card_data.id==current:
			picker.select(index)
			picker.add_theme_color_override("font_color",Scope.rarity_color(card_data))
	picker.tooltip_text=picker.get_popup().get_item_tooltip(picker.selected)
	Upgrade.mark(picker,Upgrade.skill_slots(unit_id,true)[kind])
	var demo:=UiKit.make_button("▶ 演示",12)
	demo.custom_minimum_size = Vector2(76, 30)
	demo.disabled=current.is_empty()
	row.add_child(demo)
	demo.pressed.connect(func():demo_requested.emit(current,unit_id))
	var detail:=UiKit.make_label(picker.tooltip_text,12,UiKit.COL_DIM)
	detail.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	detail.visible = not detail.text.is_empty()
	box.add_child(detail)
	picker.item_selected.connect(func(index):
		if not Loadouts.equip(MetaProgress,unit_id,kind,str(picker.get_item_metadata(index))):
			Events.emit_message("英雄装配未保存，请检查技能或存档。",UiKit.COL_WARN)
			refresh(unit_id))
