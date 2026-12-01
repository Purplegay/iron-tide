extends "res://scripts/ui/production_tooltip.gd"
## 新版技能卡池的紧凑卡牌瓦片：展示图标、稀有度、槽位、持有等级与可培养红点，保留权威悬浮详情。
const Academy = preload("res://scripts/rules/academy.gd")
const Scope = preload("res://scripts/rules/skill_scope.gd")
const Upgrade = preload("res://scripts/ui/progression_upgrade.gd")
const ProgressIcon = preload("res://scripts/ui/progression_icon.gd")
const NewContent = preload("res://scripts/ui/progression_new.gd")

var card_id: String = ""
var _card: Dictionary = {}
var _selected: bool = false
var _owned: bool = false

static func rarity_label(rarity: String) -> String:
	match rarity:
		"ultimate":
			return "究极传说"
		"legend":
			return "传说"
		"epic":
			return "史诗"
		"rare":
			return "稀有"
		_:
			return "普通"

func setup(card: Dictionary, title: String = "", selected: bool = false) -> void:
	_card = card
	card_id = str(card.get("id", ""))
	_selected = selected
	name = "PoolCard_" + card_id
	text = ""
	clip_contents = false
	custom_minimum_size = Vector2(216, 58)
	size_flags_horizontal = Control.SIZE_EXPAND_FILL

	var rarity := str(card.get("rarity", "common"))
	var color := Scope.rarity_color(card)
	_owned = MetaProgress.skill_unlocked(card_id)
	var rank := Academy.card_rank(MetaProgress, card_id) if _owned else 0
	var maxed := _owned and rank >= Academy.CARD_MAX_RANK
	var can_upgrade := Upgrade.card(card_id)
	var can_legend := Upgrade.legend_unlock(card_id)
	var exchange_cost := int(Academy.EXCHANGE.get(rarity, 0))
	var can_redeem := (not _owned) and exchange_cost > 0 and int(MetaProgress.academy.get("card_shards", 0)) >= exchange_cost

	for state in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_hover_pressed_color"]:
		add_theme_color_override(state, color)
	_apply_styles(color)

	for child in get_children():
		if child.name == "UpgradeDot":
			continue
		remove_child(child)
		child.queue_free()

	var margin := MarginContainer.new()
	margin.name = "TileMargin"
	margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 8)
	margin.add_theme_constant_override("margin_right", 10)
	margin.add_theme_constant_override("margin_top", 6)
	margin.add_theme_constant_override("margin_bottom", 6)
	add_child(margin)

	var row := HBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_theme_constant_override("separation", 8)
	margin.add_child(row)

	var icon_frame := PanelContainer.new()
	icon_frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	icon_frame.custom_minimum_size = Vector2(42, 42)
	icon_frame.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var frame_border := color if _owned else color.darkened(0.45)
	var frame_bg := Color(0.06, 0.08, 0.11, 0.95) if _owned else Color(0.05, 0.06, 0.08, 0.85)
	icon_frame.add_theme_stylebox_override("panel", UiKit.panel_style(frame_bg, frame_border, 4, 1, 2))
	row.add_child(icon_frame)

	var icon := TextureRect.new()
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	icon.texture = ProgressIcon.texture(card_id)
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.custom_minimum_size = Vector2(36, 36)
	if not _owned:
		icon.modulate = Color(0.72, 0.76, 0.82, 0.82)
	icon_frame.add_child(icon)

	var info := VBoxContainer.new()
	info.mouse_filter = Control.MOUSE_FILTER_IGNORE
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	info.add_theme_constant_override("separation", 2)
	row.add_child(info)

	var display_name := NewContent.card_name(card_id) if title.is_empty() else title
	var name_label := UiKit.make_label(display_name, 14, color if _owned else color.lerp(Color(0.78, 0.82, 0.88), 0.25))
	name_label.name = "CardNameLabel"
	name_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	name_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	name_label.clip_text = true
	info.add_child(name_label)

	var meta_row := HBoxContainer.new()
	meta_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	meta_row.add_theme_constant_override("separation", 6)
	info.add_child(meta_row)

	var slot_text := "W主动" if str(card.get("type", "")) == "active" else "被动"
	var group_text := Scope.group(card)
	var tag_label := UiKit.make_label("%s · %s · %s" % [rarity_label(rarity), slot_text, group_text], 11, UiKit.COL_DIM)
	tag_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tag_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	tag_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	meta_row.add_child(tag_label)

	var status_text := ""
	var status_color := UiKit.COL_DIM
	if maxed:
		status_text = "满级"
		status_color = UiKit.COL_OK
	elif _owned:
		status_text = "Lv.%d/3" % rank
		status_color = UiKit.COL_GOLD if can_upgrade else UiKit.COL_ACCENT_2
	elif can_redeem:
		status_text = "可兑换"
		status_color = UiKit.COL_GOLD
	else:
		status_text = "未获得"
		status_color = Color(0.5, 0.56, 0.64)
	var status_label := UiKit.make_label(status_text, 11, status_color)
	status_label.name = "CardStatusLabel"
	status_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	meta_row.add_child(status_label)

	var scope_desc := Scope.description(card)
	var tip_lines := PackedStringArray([
		"%s · %s · %s" % [card.name, "W 主动" if card.type == "active" else "被动", rarity_label(rarity)],
		"已获得 · 当前 Lv.%d / %d" % [rank, Academy.CARD_MAX_RANK] if _owned else "未获得 · 预览 Lv.0",
	])
	if not scope_desc.is_empty():
		tip_lines.append(scope_desc)
	tip_lines.append(Academy.skill_description(card, rank))
	if can_upgrade:
		tip_lines.append("可升级至 Lv.%d · %d 战略核心" % [rank + 1, Academy.card_upgrade_cost(card_id, rank)])
	elif can_legend:
		tip_lines.append("可解锁 · %d 兑换碎片" % Academy.EXCHANGE.legend)
	elif can_redeem:
		tip_lines.append("可兑换 · %d 兑换碎片" % exchange_cost)
	tip_lines.append("点击查看各级效果与培养。")
	tooltip_text = "\n".join(tip_lines)

	Upgrade.mark(self, can_upgrade or can_legend)

func set_selected_state(selected: bool) -> void:
	if _selected == selected:
		return
	_selected = selected
	if not _card.is_empty():
		_apply_styles(Scope.rarity_color(_card))

func _apply_styles(color: Color) -> void:
	var bg := Color(0.11, 0.15, 0.21, 0.96) if _owned else Color(0.075, 0.095, 0.13, 0.88)
	var border := color.darkened(0.28) if _owned else Color(0.2, 0.26, 0.34, 0.85)
	var normal := UiKit.panel_style(bg, border, 5, 1, 0)
	if _selected:
		normal.bg_color = Color(0.15, 0.24, 0.34, 0.98)
		normal.border_color = UiKit.RA_CYAN.lerp(color, 0.35)
		normal.set_border_width_all(2)
	else:
		normal.border_width_left = 3
	add_theme_stylebox_override("normal", normal)

	var hover := UiKit.panel_style(Color(0.16, 0.23, 0.32, 0.98), Color.WHITE, 5, 1, 0)
	add_theme_stylebox_override("hover", hover)
	add_theme_stylebox_override("hover_pressed", hover)
	add_theme_stylebox_override("focus", hover)

	var pressed_style := UiKit.panel_style(Color(0.14, 0.3, 0.46, 0.98), Color.WHITE, 5, 1, 0)
	add_theme_stylebox_override("pressed", pressed_style)
