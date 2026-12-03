extends Control
## 主菜单（方案 A · 双栏战略台）：去 Icon 化重构，采用顶栏状态 + 左主战模式（极淡水印 SVG）+ 右纯文字养成终端 + 底栏系统工具。

const MenuSvg = preload("res://scripts/ui/menu_svg.gd")
const MenuYurikoHover = preload("res://scripts/ui/menu_yuriko_hover.gd")
const MenuUnitParade = preload("res://scripts/ui/menu_unit_parade.gd")
const MenuBriefings = preload("res://scripts/ui/menu_briefings.gd")
const Upgrade = preload("res://scripts/ui/progression_upgrade.gd")
const Cnc4Catalog = preload("res://scripts/rules/cnc4_commander_catalog.gd")

const COL_CANVAS := Color(0.035, 0.051, 0.078)
const COL_BAR := Color(0.051, 0.075, 0.114, 0.94)
const COL_BAR_LINE := Color(0.133, 0.208, 0.302, 0.95)
const COL_CARD := Color(0.067, 0.094, 0.141, 0.96)
const COL_CARD_HOVER := Color(0.106, 0.141, 0.204, 0.98)
const COL_CARD_PRESS := Color(0.082, 0.165, 0.265, 0.98)
const COL_CARD_BORDER := Color(0.145, 0.224, 0.314, 0.92)
const COL_CARD_BORDER_HOVER := Color(0.361, 0.643, 0.922, 0.96)
const COL_HERO_BG := Color(0.078, 0.118, 0.176, 0.97)
const COL_SKIRMISH_BG := Color(0.102, 0.090, 0.129, 0.97)
const COL_TEXT_BRIGHT := Color(0.941, 0.965, 0.992)
const COL_TEXT_SUB := Color(0.518, 0.596, 0.686)
const COL_TEXT_MUTE := Color(0.369, 0.451, 0.545)
const COL_TRANSPARENT := Color(0, 0, 0, 0)
const BRIEFING_INTERVAL := 7.0
const BRIEFING_TIPS: Array[Dictionary] = MenuBriefings.TIPS

@onready var kit = UiKit

var title_ctrl: Control
var save_panel
var _content_margins: Array[MarginContainer] = []
var _yuriko_hover: Control = null
var _unit_parade: Control = null
var _credits_val_lbl: Label = null
var _cores_val_lbl: Label = null
var _diamonds_val_lbl: Label = null
var _pending_btn: Button = null
var _idle_tag_btn: Button = null
var _skill_draw_btn: Button
var _daily_draw_date: String = ""
var _daily_draw_tick: float = 0.0
var _brief_panel: PanelContainer = null
var _brief_text_box: VBoxContainer = null
var _brief_tip1: Label = null
var _brief_tip2: Label = null
var _brief_next_btn: Button = null
var _brief_order: Array[int] = []
var _brief_index: int = 0
var _brief_elapsed: float = 0.0
var _brief_panel_hovered: bool = false
var _brief_btn_hovered: bool = false
var _brief_tween: Tween = null

func _ready() -> void:
	var missing := GameData.missing_battle_resources()
	if not missing.is_empty():
		var dialog := AcceptDialog.new()
		dialog.title = "游戏资源不完整"
		dialog.dialog_text = "无法进入战场。请将完整游戏包解压到新文件夹，再从那里启动游戏。\n\n缺少或无法读取的文件：\n" + "\n".join(missing)
		dialog.ok_button_text = "退出游戏"
		dialog.confirmed.connect(get_tree().quit)
		dialog.canceled.connect(get_tree().quit)
		add_child(dialog)
		dialog.popup_centered()
		return
	Music.set_context("menu")
	set_anchors_preset(Control.PRESET_FULL_RECT)
	_build()
	resized.connect(_sync_responsive_margins)
	_sync_responsive_margins()

func _build() -> void:
	# 底层暗海背景与战术线框
	var bg := ColorRect.new()
	bg.color = COL_CANVAS
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)

	var deco := Control.new()
	deco.set_anchors_preset(Control.PRESET_FULL_RECT)
	deco.draw.connect(_draw_bg.bind(deco))
	deco.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(deco)

	# 根三段式布局：顶栏 / 主体双栏 / 底栏
	var root := VBoxContainer.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_theme_constant_override("separation", 0)
	add_child(root)

	var pending: Dictionary = MetaProgress.pending_rewards()
	var has_pending: bool = float(pending.get("credits", 0.0)) >= 1.0 or float(pending.get("cores", 0.0)) >= 0.5
	var idle_badge_state := _idle_badge_state(pending)

	root.add_child(_build_header(pending, has_pending))

	var body_margin := MarginContainer.new()
	body_margin.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body_margin.add_theme_constant_override("margin_top", 14)
	body_margin.add_theme_constant_override("margin_bottom", 8)
	_content_margins.append(body_margin)
	root.add_child(body_margin)

	var body_center := VBoxContainer.new()
	body_center.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body_center.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body_center.alignment = BoxContainer.ALIGNMENT_CENTER
	body_margin.add_child(body_center)

	var columns := HBoxContainer.new()
	columns.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	columns.add_theme_constant_override("separation", 34)
	body_center.add_child(columns)

	columns.add_child(_build_operations_column())
	columns.add_child(_build_terminal_column(idle_badge_state))

	# 底部随机单位动态巡逻展示带（置于主双栏与底栏之间，不遮挡任何入口）
	var parade_margin := MarginContainer.new()
	parade_margin.add_theme_constant_override("margin_top", 4)
	parade_margin.add_theme_constant_override("margin_bottom", 12)
	_content_margins.append(parade_margin)
	root.add_child(parade_margin)

	var parade := MenuUnitParade.new()
	parade.custom_minimum_size = Vector2(0, 94)
	parade_margin.add_child(parade)
	_unit_parade = parade

	root.add_child(_build_footer())

func _process(delta: float) -> void:
	if is_instance_valid(_skill_draw_btn):
		_daily_draw_tick -= delta
		if _daily_draw_tick <= 0.0:
			_daily_draw_tick = 1.0
			if _daily_draw_date != MetaProgress.Academy.day():
				_refresh_daily_draw_dot()
	if is_instance_valid(_brief_tip1) and not (_brief_panel_hovered or _brief_btn_hovered) and BRIEFING_TIPS.size() > 1:
		_brief_elapsed += delta
		if _brief_elapsed >= BRIEFING_INTERVAL:
			_brief_elapsed = 0.0
			_advance_briefing(1, true)

func _refresh_daily_draw_dot() -> void:
	_daily_draw_date = MetaProgress.Academy.day()
	if not is_instance_valid(_skill_draw_btn):
		return
	var free_daily := Upgrade.daily_free_draw()
	Upgrade.mark(_skill_draw_btn, free_daily)
	_skill_draw_btn.tooltip_text = "红点：今日有 1 次每日免费单抽可用。" if free_daily else ""

func _sync_responsive_margins() -> void:
	var w := size.x
	if w <= 0.0:
		w = get_viewport_rect().size.x
	var side := maxi(36, int((w - 1440.0) * 0.5))
	for m in _content_margins:
		if is_instance_valid(m):
			m.add_theme_constant_override("margin_left", side)
			m.add_theme_constant_override("margin_right", side)

# ==================== 1. 顶栏 COMMAND HEADER ====================

func _build_header(pending: Dictionary, has_pending: bool) -> Control:
	var bar := PanelContainer.new()
	bar.custom_minimum_size = Vector2(0, 74)
	var bar_sb := StyleBoxFlat.new()
	bar_sb.bg_color = COL_BAR
	bar_sb.border_color = COL_BAR_LINE
	bar_sb.border_width_bottom = 1
	bar_sb.content_margin_top = 0
	bar_sb.content_margin_bottom = 0
	bar.add_theme_stylebox_override("panel", bar_sb)

	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_top", 12)
	margin.add_theme_constant_override("margin_bottom", 12)
	_content_margins.append(margin)
	bar.add_child(margin)

	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 14)
	margin.add_child(row)

	# 左侧品牌区
	var brand := HBoxContainer.new()
	brand.add_theme_constant_override("separation", 12)
	row.add_child(brand)

	var emblem := TextureRect.new()
	emblem.texture = MenuSvg.brand_emblem(40)
	emblem.custom_minimum_size = Vector2(36, 40)
	emblem.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	emblem.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	emblem.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	brand.add_child(emblem)

	var titles := VBoxContainer.new()
	titles.alignment = BoxContainer.ALIGNMENT_CENTER
	titles.add_theme_constant_override("separation", 0)
	brand.add_child(titles)

	var t1 := kit.make_label("IRON TIDE", 22, COL_TEXT_BRIGHT)
	titles.add_child(t1)
	title_ctrl = t1
	var t2 := kit.make_label("铁 潮 · 即 时 战 略", 12, Color(0.847, 0.690, 0.345))
	titles.add_child(t2)

	var tier_short := str(MetaProgress.current_tier_data().get("short", MetaProgress.current_tier)).to_upper()
	var tier_pill := PanelContainer.new()
	tier_pill.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	tier_pill.add_theme_stylebox_override("panel", kit.panel_style(Color(0.086, 0.145, 0.220), Color(0.212, 0.361, 0.522), 3, 1, 8))
	var tier_lbl := kit.make_label("档位 %s" % tier_short, 12, Color(0.537, 0.769, 1.0))
	tier_pill.add_child(tier_lbl)
	brand.add_child(tier_pill)

	# 中间弹簧
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(spacer)

	# 右侧：待领挂机收益胶囊（条件显示，点击直接在主界面免费领取）
	if has_pending:
		var reward_btn := Button.new()
		reward_btn.name = "PendingRewardButton"
		reward_btn.text = "一键领取 +%d券 · +%d核心" % [int(pending.get("credits", 0)), int(pending.get("cores", 0))]
		reward_btn.tooltip_text = "点击直接领取当前挂机收益"
		reward_btn.custom_minimum_size = Vector2(0, 34)
		reward_btn.add_theme_font_size_override("font_size", 13)
		reward_btn.add_theme_stylebox_override("normal", kit.panel_style(Color(0.063, 0.145, 0.110), Color(0.173, 0.478, 0.322), 4, 1, 10))
		reward_btn.add_theme_stylebox_override("hover", kit.panel_style(Color(0.090, 0.210, 0.155), Color(0.361, 0.910, 0.576), 4, 1, 10))
		reward_btn.add_theme_stylebox_override("pressed", kit.panel_style(Color(0.060, 0.180, 0.125), Color(0.450, 0.950, 0.650), 4, 1, 10))
		reward_btn.add_theme_stylebox_override("disabled", kit.panel_style(Color(0.063, 0.145, 0.110, 0.85), Color(0.251, 0.690, 0.443, 0.75), 4, 1, 10))
		reward_btn.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
		reward_btn.add_theme_color_override("font_color", Color(0.533, 0.941, 0.690))
		reward_btn.add_theme_color_override("font_hover_color", Color(0.820, 1.0, 0.890))
		reward_btn.add_theme_color_override("font_disabled_color", Color(0.680, 0.980, 0.780))
		reward_btn.pressed.connect(_claim_idle_rewards_inline)
		MenuSvg.attach_hover_sheen(reward_btn, Color(0.38, 0.94, 0.60), 4.0, 0.85)
		row.add_child(reward_btn)
		_pending_btn = reward_btn

	# 合并钱包胶囊（仅保留 2 枚 16px 单色线性资源图标）
	var wallet_panel := PanelContainer.new()
	wallet_panel.custom_minimum_size = Vector2(0, 34)
	wallet_panel.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	wallet_panel.add_theme_stylebox_override("panel", kit.panel_style(Color(0.071, 0.102, 0.149), Color(0.149, 0.231, 0.329), 4, 1, 12))
	row.add_child(wallet_panel)

	var wallet_row := HBoxContainer.new()
	wallet_row.add_theme_constant_override("separation", 12)
	wallet_panel.add_child(wallet_row)

	wallet_row.add_child(_make_wallet_item("credits", "78d99a", "军需券", int(MetaProgress.balance("credits"))))
	wallet_row.add_child(_make_wallet_sep())
	wallet_row.add_child(_make_wallet_item("cores", "ffd166", "战略核心", int(MetaProgress.balance("cores"))))
	wallet_row.add_child(_make_wallet_sep())
	wallet_row.add_child(_make_wallet_item("diamonds", "74e4ff", "钻石", int(MetaProgress.balance("diamonds"))))

	# 阵营色快选（保留 HouseColorPicker 节点名）
	var color_picker := HouseColor.menu_picker()
	color_picker.custom_minimum_size = Vector2(118, 34)
	color_picker.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	color_picker.add_theme_font_size_override("font_size", 13)
	color_picker.add_theme_stylebox_override("normal", kit.panel_style(Color(0.071, 0.102, 0.149), Color(0.149, 0.231, 0.329), 4, 1, 8))
	color_picker.add_theme_stylebox_override("hover", kit.panel_style(COL_CARD_HOVER, COL_CARD_BORDER_HOVER, 4, 1, 8))
	row.add_child(color_picker)

	return bar

func _make_wallet_sep() -> ColorRect:
	var vline := ColorRect.new()
	vline.color = Color(0.149, 0.231, 0.329)
	vline.custom_minimum_size = Vector2(1, 16)
	vline.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	return vline

func _make_wallet_item(icon_id: String, hex: String, label_text: String, amount: int) -> HBoxContainer:
	var box := HBoxContainer.new()
	box.add_theme_constant_override("separation", 6)
	var ic := TextureRect.new()
	ic.texture = MenuSvg.icon(icon_id, hex, 16)
	ic.custom_minimum_size = Vector2(16, 16)
	ic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	ic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	ic.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	box.add_child(ic)
	box.add_child(kit.make_label(label_text, 12, Color(0.561, 0.639, 0.722)))
	var val_lbl := kit.make_label(str(amount), 14, COL_TEXT_BRIGHT)
	if icon_id == "credits":
		_credits_val_lbl = val_lbl
	elif icon_id == "cores":
		_cores_val_lbl = val_lbl
	elif icon_id == "diamonds":
		_diamonds_val_lbl = val_lbl
	box.add_child(val_lbl)
	return box

# ==================== 2. 左栏：作战部署 OPERATIONS ====================

func _build_operations_column() -> VBoxContainer:
	var col := VBoxContainer.new()
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.size_flags_stretch_ratio = 1.60
	col.add_theme_constant_override("separation", 12)

	col.add_child(_section_heading("作战部署", "OPERATIONS", Color(0.353, 0.651, 0.961), Color(0.608, 0.773, 0.937)))

	# Row 1: 主推 2 大模式（战役 / 遭遇战）
	var hero_row := HBoxContainer.new()
	hero_row.add_theme_constant_override("separation", 16)
	col.add_child(hero_row)

	_add_operation_card(
		hero_row,
		"01 · CAMPAIGN",
		"战 役",
		"选择阵营与任务 · 推进主线剧情与经典关卡",
		"进入指挥室 →",
		"campaign",
		Color(0.353, 0.659, 1.0),
		"7bc0ff",
		COL_HERO_BG,
		Color(0.184, 0.337, 0.490),
		true,
		func(): get_tree().change_scene_to_file("res://scenes/campaign_command.tscn")
	)
	_add_operation_card(
		hero_row,
		"02 · SKIRMISH",
		"遭遇战",
		"设置地图和对手 · 自由配置阵营与 AI 规则",
		"配置战局 →",
		"skirmish",
		Color(0.941, 0.431, 0.384),
		"ff8b7e",
		COL_SKIRMISH_BG,
		Color(0.320, 0.216, 0.255),
		true,
		func(): get_tree().change_scene_to_file("res://scenes/lobby.tscn")
	)

	# Row 2: 肉鸽远征 / 战区指挥
	var mid_row := HBoxContainer.new()
	mid_row.add_theme_constant_override("separation", 16)
	col.add_child(mid_row)

	var expedition := _add_operation_card(
		mid_row,
		"03 · EXPEDITION",
		"肉鸽远征",
		"招募部队，率领幸存者连闯 %d 关" % preload("res://scripts/expedition/catalog.gd").TOTAL,
		"",
		"expedition",
		Color(0.910, 0.651, 0.329),
		"f5be73",
		COL_CARD,
		COL_CARD_BORDER,
		false,
		func(): get_tree().change_scene_to_file("res://scenes/expedition.tscn")
	)
	var attention = preload("res://scripts/expedition/attention.gd")
	preload("res://scripts/ui/attention_dot.gd").mark(expedition, attention.any(Expedition.state), attention.summary(Expedition.state))

	# 战区指挥单独包裹一层独立父节点（已永久解锁，主菜单直接可进入）
	var warzone_wrap := VBoxContainer.new()
	warzone_wrap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	warzone_wrap.add_theme_constant_override("separation", 0)
	mid_row.add_child(warzone_wrap)

	var warzone_btn := _add_operation_card(
		warzone_wrap,
		"04 · WARZONE SLG",
		"战区指挥",
		"虚构大地图 SLG · 回合调兵与即时战斗",
		"",
		"warzone",
		Color(0.388, 0.831, 0.600),
		"63d499",
		COL_CARD,
		COL_CARD_BORDER,
		false,
		func():
			get_tree().change_scene_to_file("res://scenes/warzone.tscn"),
		false
	)
	warzone_btn.name = "WarzoneMenuButton"
	warzone_btn.disabled = false
	preload("res://scripts/ui/lock_badge.gd").mark(warzone_btn, false, "", "")

	# Row 3: 英雄列传 / 后花园
	var low_row := HBoxContainer.new()
	low_row.add_theme_constant_override("separation", 16)
	col.add_child(low_row)

	var chronicles_btn := _add_operation_card(
		low_row,
		"05 · CHRONICLES",
		"英雄列传",
		"第三人称射击 · 钻石解锁与养成",
		"",
		"chronicles",
		Color(0.780, 0.478, 0.910),
		"d594f0",
		COL_CARD,
		COL_CARD_BORDER,
		false,
		func(): get_tree().change_scene_to_file("res://scenes/chronicles_tps.tscn")
	)
	chronicles_btn.name = "HeroChroniclesMenuButton"

	var garden_btn := _add_operation_card(
		low_row,
		"06 · SANCTUARY",
		"后 花 园",
		"观察入驻英雄 · 增产军需券与核心",
		"",
		"garden",
		Color(0.420, 0.788, 0.788),
		"7fdada",
		COL_CARD,
		COL_CARD_BORDER,
		false,
		func(): get_tree().change_scene_to_file("res://scenes/backyard_garden.tscn")
	)
	garden_btn.name = "BackyardGardenMenuButton"

	# Row 4: 读取对局存档（左栏底部通栏继续条）
	col.add_child(_build_load_save_bar())

	return col

func _add_operation_card(
	parent: Node,
	code_tag: String,
	title: String,
	subtitle: String,
	action_hint: String,
	wm_id: String,
	accent: Color,
	wm_hex: String,
	bg_color: Color,
	border_color: Color,
	is_hero: bool,
	cb: Callable,
	muted_locked: bool = false
) -> Button:
	var btn := Button.new()
	btn.text = title
	btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	btn.custom_minimum_size = Vector2(0, 152 if is_hero else 112)
	btn.clip_contents = false
	_apply_card_button_style(btn, bg_color, border_color, 6)
	btn.pressed.connect(cb)
	parent.add_child(btn)

	# 内部裁切层：放左侧指示条 + 右下角极淡线性 SVG 水印，不影响外部角标（LockBadge / AttentionDot）
	var clip := Control.new()
	clip.name = "CardClip"
	clip.set_anchors_preset(Control.PRESET_FULL_RECT)
	clip.clip_contents = true
	clip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	btn.add_child(clip)

	var bar := ColorRect.new()
	bar.color = accent
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bar.anchor_left = 0.0
	bar.anchor_right = 0.0
	bar.anchor_top = 0.0
	bar.anchor_bottom = 1.0
	bar.offset_left = 1.0
	bar.offset_right = 5.0 if is_hero else 4.0
	bar.offset_top = 16.0
	bar.offset_bottom = -16.0
	clip.add_child(bar)

	var wm_rect: TextureRect = null
	if not wm_id.is_empty():
		var wm_tex := MenuSvg.watermark(wm_id, wm_hex, 128 if is_hero else 96)
		if wm_tex != null:
			btn.set_meta("watermark_id", wm_id)
			btn.set_meta("watermark_texture", wm_tex)
			wm_rect = TextureRect.new()
			wm_rect.name = "CardWatermark"
			wm_rect.texture = wm_tex
			wm_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
			wm_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			wm_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			wm_rect.modulate = Color(1, 1, 1, 0.13 if is_hero else 0.10)
			wm_rect.anchor_left = 1.0
			wm_rect.anchor_right = 1.0
			wm_rect.anchor_top = 0.5
			wm_rect.anchor_bottom = 0.5
			var wm_sz := 96.0 if is_hero else 74.0
			wm_rect.offset_left = -wm_sz - 16.0
			wm_rect.offset_right = -16.0
			wm_rect.offset_top = -wm_sz * 0.5
			wm_rect.offset_bottom = wm_sz * 0.5
			clip.add_child(wm_rect)

	# 文本排版层
	var pad := MarginContainer.new()
	pad.set_anchors_preset(Control.PRESET_FULL_RECT)
	pad.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pad.add_theme_constant_override("margin_left", 22)
	pad.add_theme_constant_override("margin_right", 20)
	pad.add_theme_constant_override("margin_top", 14 if is_hero else 12)
	pad.add_theme_constant_override("margin_bottom", 12 if is_hero else 10)
	btn.add_child(pad)

	var vb := VBoxContainer.new()
	vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vb.add_theme_constant_override("separation", 4 if is_hero else 3)
	pad.add_child(vb)

	var code_lbl := kit.make_label(code_tag, 11, accent if not muted_locked else Color(0.580, 0.482, 0.290))
	code_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vb.add_child(code_lbl)

	var title_lbl := kit.make_label(title, 26 if is_hero else 20, COL_TEXT_BRIGHT if not muted_locked else Color(0.520, 0.549, 0.592))
	title_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vb.add_child(title_lbl)

	var sub_lbl := kit.make_label(subtitle, 13, COL_TEXT_SUB if not muted_locked else Color(0.840, 0.700, 0.420))
	sub_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	sub_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	vb.add_child(sub_lbl)

	if not action_hint.is_empty():
		var grow := Control.new()
		grow.size_flags_vertical = Control.SIZE_EXPAND_FILL
		grow.mouse_filter = Control.MOUSE_FILTER_IGNORE
		vb.add_child(grow)
		var sep := ColorRect.new()
		sep.color = Color(accent.r, accent.g, accent.b, 0.22)
		sep.custom_minimum_size = Vector2(0, 1)
		sep.mouse_filter = Control.MOUSE_FILTER_IGNORE
		vb.add_child(sep)
		var act := kit.make_label(action_hint, 13, accent.lightened(0.25))
		act.mouse_filter = Control.MOUSE_FILTER_IGNORE
		vb.add_child(act)

	if not muted_locked:
		var base_alpha := 0.13 if is_hero else 0.10
		var hover_alpha := 0.28 if is_hero else 0.24
		MenuSvg.attach_hover_sheen(btn, accent, 6.0, 1.0 if is_hero else 0.92, wm_rect, base_alpha, hover_alpha, bar)

	return btn

func _build_load_save_bar() -> Button:
	var btn := Button.new()
	btn.text = "读取对局存档"
	btn.custom_minimum_size = Vector2(0, 50)
	btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_apply_card_button_style(btn, Color(0.063, 0.094, 0.141, 0.96), Color(0.157, 0.259, 0.376, 0.92), 6)
	btn.pressed.connect(func():
		if not is_instance_valid(save_panel):
			save_panel = preload("res://scripts/ui/save_panel.gd").new()
			add_child(save_panel)
		save_panel.open())

	var pad := MarginContainer.new()
	pad.set_anchors_preset(Control.PRESET_FULL_RECT)
	pad.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pad.add_theme_constant_override("margin_left", 22)
	pad.add_theme_constant_override("margin_right", 22)
	btn.add_child(pad)

	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_theme_constant_override("separation", 12)
	pad.add_child(row)

	var ic := TextureRect.new()
	ic.texture = MenuSvg.icon("load_save", "6ec2ff", 18)
	ic.custom_minimum_size = Vector2(18, 18)
	ic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	ic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	ic.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	ic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(ic)

	var lbl := kit.make_label("读取对局存档", 16, COL_TEXT_BRIGHT)
	lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(lbl)

	var desc := kit.make_label("继续上次未完成的战役或遭遇战进度", 13, Color(0.451, 0.541, 0.635))
	desc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	desc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(desc)

	var arrow := kit.make_label("打开存档列表 →", 13, Color(0.431, 0.761, 1.0))
	arrow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(arrow)

	MenuSvg.attach_hover_sheen(btn, Color(0.431, 0.761, 1.0), 6.0, 0.85)
	return btn

# ==================== 3. 右栏：指挥部终端 COMMAND TERMINAL ====================

func _build_terminal_column(idle_badge_state: String) -> VBoxContainer:
	var col := VBoxContainer.new()
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.size_flags_stretch_ratio = 1.0
	col.add_theme_constant_override("separation", 12)

	# 分区 1：基地与养成（2×4 纯文字紧凑卡片，0 小图标）
	col.add_child(_section_heading("基地与养成", "PROGRESSION", Color(0.847, 0.690, 0.345), Color(0.898, 0.784, 0.494)))

	var prog_grid := GridContainer.new()
	prog_grid.columns = 2
	prog_grid.add_theme_constant_override("h_separation", 12)
	prog_grid.add_theme_constant_override("v_separation", 9)
	col.add_child(prog_grid)

	var meta_btn := _add_terminal_tile(prog_grid, "驻防基地", "挂机收益 · 升级 · 改造", get_tree().change_scene_to_file.bind("res://scenes/meta.tscn"))
	if idle_badge_state == "full":
		_add_status_tag(meta_btn, "收益已满", Color(0.220, 0.165, 0.055, 0.96), Color(0.922, 0.722, 0.290), Color(1.0, 0.890, 0.560))
	elif idle_badge_state == "ready":
		_add_status_tag(meta_btn, "可领取", Color(0.063, 0.165, 0.118, 0.96), Color(0.251, 0.690, 0.443), Color(0.569, 0.961, 0.718))
	_add_terminal_tile(prog_grid, "英雄养成", "解锁 · 训练 · 专属皮肤", get_tree().change_scene_to_file.bind("res://scenes/heroes.tscn"))
	_add_terminal_tile(prog_grid, "科技树", "局外研究 · 永久解锁", get_tree().change_scene_to_file.bind("res://scenes/technology.tscn"))
	_add_terminal_tile(prog_grid, "每日任务", "进度 · 钻石奖励", get_tree().change_scene_to_file.bind("res://scenes/daily_tasks.tscn"))

	var exp_research_btn := _add_terminal_tile(prog_grid, "远征养成", "远征局外强化与节点", get_tree().change_scene_to_file.bind("res://scenes/expedition_research.tscn"))
	preload("res://scripts/expedition/research.gd").watch_entry(exp_research_btn)
	_add_terminal_tile(prog_grid, "单位养成", "兵种训练与词条进阶", get_tree().change_scene_to_file.bind("res://scenes/unit_training.tscn"))
	_skill_draw_btn = _add_terminal_tile(prog_grid, "技能抽卡", "抽取战术技能与卡池", get_tree().change_scene_to_file.bind("res://scenes/skill_draw.tscn"))
	_skill_draw_btn.name = "SkillDrawMenuButton"
	var on_meta_changed := func(): _refresh_daily_draw_dot()
	Events.meta_changed.connect(on_meta_changed)
	_skill_draw_btn.tree_exiting.connect(Events.meta_changed.disconnect.bind(on_meta_changed), CONNECT_ONE_SHOT)
	_refresh_daily_draw_dot()
	_add_terminal_tile(prog_grid, "涂 装", "单位外观 · 整套皮肤与独立挂件", get_tree().change_scene_to_file.bind("res://scenes/paint.tscn"))
	col.add_child(_build_cnc4_commander_bar())

	# 分区 2：档案与收藏（3 等分纯文字按钮，0 小图标）
	var arch_spacer := Control.new()
	arch_spacer.custom_minimum_size = Vector2(0, 4)
	col.add_child(arch_spacer)
	col.add_child(_section_heading("档案与收藏", "ARCHIVES", Color(0.431, 0.788, 0.722), Color(0.616, 0.878, 0.831)))

	var arch_row := HBoxContainer.new()
	arch_row.add_theme_constant_override("separation", 10)
	col.add_child(arch_row)

	_add_archive_tile(arch_row, "支线百科", "事件与图鉴", preload("res://scripts/expedition/field_guide.gd").open.bind(self))
	_add_archive_tile(arch_row, "CG 收藏", "战役过场影片", get_tree().change_scene_to_file.bind("res://scenes/cg_collection.tscn"))

	var yuriko_met: bool = preload("res://scripts/units/yuriko_school.gd").met()
	var yuriko_btn := _add_archive_tile(
		arch_row,
		"百合子手记" if yuriko_met else "？？？",
		"特别档案记录" if yuriko_met else "尚未遇见",
		get_tree().change_scene_to_file.bind("res://scenes/yuriko_school.tscn"),
		not yuriko_met
	)
	preload("res://scripts/units/yuriko_unread.gd").mark_entry(yuriko_btn)
	var yuriko_hover := MenuYurikoHover.new()
	add_child(yuriko_hover)
	yuriko_hover.setup(yuriko_btn)
	_yuriko_hover = yuriko_hover

	# 分区 3：指挥部简报（定时自动轮播 + 悬停暂停 + 点击/按钮切换）
	var brief_spacer := Control.new()
	brief_spacer.custom_minimum_size = Vector2(0, 2)
	col.add_child(brief_spacer)

	var brief := PanelContainer.new()
	brief.name = "BriefingPanel"
	brief.custom_minimum_size = Vector2(0, 78)
	brief.mouse_filter = Control.MOUSE_FILTER_STOP
	brief.tooltip_text = "左键切下一条 · 右键切上一条 · 鼠标悬停暂停自动轮播"
	brief.add_theme_stylebox_override("panel", kit.panel_style(Color(0.051, 0.078, 0.118, 0.92), Color(0.125, 0.200, 0.290, 0.85), 6, 1, 10))
	brief.mouse_entered.connect(func(): _brief_panel_hovered = true)
	brief.mouse_exited.connect(func(): _brief_panel_hovered = false)
	brief.gui_input.connect(_on_briefing_gui_input)
	col.add_child(brief)
	_brief_panel = brief

	var brief_vb := VBoxContainer.new()
	brief_vb.add_theme_constant_override("separation", 4)
	brief_vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	brief.add_child(brief_vb)

	var brief_hdr := HBoxContainer.new()
	brief_hdr.alignment = BoxContainer.ALIGNMENT_CENTER
	brief_hdr.add_theme_constant_override("separation", 8)
	brief_hdr.mouse_filter = Control.MOUSE_FILTER_PASS
	brief_vb.add_child(brief_hdr)

	var brief_title := kit.make_label("指挥部简报 · BRIEFING", 12, Color(0.424, 0.541, 0.659))
	brief_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	brief_title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	brief_hdr.add_child(brief_title)

	var brief_next := Button.new()
	brief_next.name = "BriefingNextButton"
	brief_next.text = "换一条 ›"
	brief_next.tooltip_text = "立即切换到下一条指挥部简报"
	brief_next.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	brief_next.add_theme_font_size_override("font_size", 11)
	brief_next.add_theme_stylebox_override("normal", kit.panel_style(Color(0.071, 0.114, 0.173, 0.92), Color(0.165, 0.278, 0.400, 0.90), 3, 1, 5))
	brief_next.add_theme_stylebox_override("hover", kit.panel_style(Color(0.106, 0.173, 0.255, 0.98), Color(0.361, 0.643, 0.922, 0.96), 3, 1, 5))
	brief_next.add_theme_stylebox_override("pressed", kit.panel_style(Color(0.082, 0.153, 0.239, 0.98), Color(0.550, 0.820, 1.0, 0.98), 3, 1, 5))
	brief_next.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	brief_next.add_theme_color_override("font_color", Color(0.576, 0.761, 0.941))
	brief_next.add_theme_color_override("font_hover_color", Color(0.922, 0.969, 1.0))
	brief_next.mouse_entered.connect(func(): _brief_btn_hovered = true)
	brief_next.mouse_exited.connect(func(): _brief_btn_hovered = false)
	brief_next.pressed.connect(_advance_briefing.bind(1, true))
	brief_hdr.add_child(brief_next)
	_brief_next_btn = brief_next

	var brief_text_box := VBoxContainer.new()
	brief_text_box.add_theme_constant_override("separation", 3)
	brief_text_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	brief_vb.add_child(brief_text_box)
	_brief_text_box = brief_text_box

	var tip1 := kit.make_label("", 12, Color(0.576, 0.659, 0.745))
	tip1.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	tip1.mouse_filter = Control.MOUSE_FILTER_IGNORE
	brief_text_box.add_child(tip1)
	_brief_tip1 = tip1

	var tip2 := kit.make_label("", 12, COL_TEXT_MUTE)
	tip2.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	tip2.mouse_filter = Control.MOUSE_FILTER_IGNORE
	brief_text_box.add_child(tip2)
	_brief_tip2 = tip2

	_init_briefing_order()
	_brief_index = 0
	_brief_elapsed = 0.0
	_apply_briefing(0)

	return col

func _init_briefing_order() -> void:
	_brief_order.clear()
	for i in range(BRIEFING_TIPS.size()):
		_brief_order.append(i)
	_brief_order.shuffle()

func _on_briefing_gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_LEFT:
			_advance_briefing(1, true)
		elif event.button_index == MOUSE_BUTTON_RIGHT:
			_advance_briefing(-1, true)

func _apply_briefing(idx: int) -> void:
	if BRIEFING_TIPS.is_empty():
		return
	if _brief_order.size() != BRIEFING_TIPS.size():
		_init_briefing_order()
	var safe_idx := posmod(idx, _brief_order.size())
	var item: Dictionary = BRIEFING_TIPS[_brief_order[safe_idx]]
	if is_instance_valid(_brief_tip1):
		_brief_tip1.text = str(item.get("lead", ""))
	if is_instance_valid(_brief_tip2):
		_brief_tip2.text = str(item.get("sub", ""))

func _advance_briefing(step: int = 1, animate: bool = true) -> void:
	if BRIEFING_TIPS.size() <= 1:
		return
	if _brief_order.size() != BRIEFING_TIPS.size():
		_init_briefing_order()
	_brief_index = posmod(_brief_index + step, _brief_order.size())
	_brief_elapsed = 0.0
	if _brief_tween != null and is_instance_valid(_brief_tween):
		_brief_tween.kill()
		_brief_tween = null
	if not animate or not is_inside_tree() or not is_instance_valid(_brief_text_box):
		if is_instance_valid(_brief_text_box):
			_brief_text_box.modulate.a = 1.0
		_apply_briefing(_brief_index)
		return
	var self_ref: WeakRef = weakref(self)
	var target_idx := _brief_index
	var tw := create_tween()
	_brief_tween = tw
	tw.tween_property(_brief_text_box, "modulate:a", 0.0, 0.12)
	tw.tween_callback(func():
		var me = self_ref.get_ref()
		if me != null and is_instance_valid(me):
			me._apply_briefing(target_idx))
	tw.tween_property(_brief_text_box, "modulate:a", 1.0, 0.16)

func _add_terminal_tile(parent: Node, title: String, subtitle: String, cb: Callable) -> Button:
	var btn := Button.new()
	btn.text = title
	btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	btn.custom_minimum_size = Vector2(0, 62)
	_apply_card_button_style(btn, COL_CARD, Color(0.133, 0.204, 0.290, 0.92), 5)
	btn.pressed.connect(cb)
	parent.add_child(btn)

	var pad := MarginContainer.new()
	pad.set_anchors_preset(Control.PRESET_FULL_RECT)
	pad.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pad.add_theme_constant_override("margin_left", 15)
	pad.add_theme_constant_override("margin_right", 12)
	pad.add_theme_constant_override("margin_top", 8)
	pad.add_theme_constant_override("margin_bottom", 8)
	btn.add_child(pad)

	var vb := VBoxContainer.new()
	vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vb.alignment = BoxContainer.ALIGNMENT_CENTER
	vb.add_theme_constant_override("separation", 3)
	pad.add_child(vb)

	var t := kit.make_label(title, 16, COL_TEXT_BRIGHT)
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vb.add_child(t)
	var s := kit.make_label(subtitle, 12, COL_TEXT_SUB)
	s.mouse_filter = Control.MOUSE_FILTER_IGNORE
	s.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	vb.add_child(s)

	MenuSvg.attach_hover_sheen(btn, Color(0.54, 0.80, 1.0), 5.0, 0.82)
	return btn

func _build_cnc4_commander_bar() -> Button:
	var btn := Button.new()
	btn.name = "Cnc4CommanderMenuButton"
	btn.text = "指挥官养成"
	btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	btn.custom_minimum_size = Vector2(0, 52)
	_apply_card_button_style(btn, Color(0.067, 0.100, 0.148, 0.96), Color(0.240, 0.420, 0.620, 0.92), 5)
	btn.pressed.connect(func():
		if get_tree().has_meta("cnc4_commander_return"):
			get_tree().remove_meta("cnc4_commander_return")
		get_tree().change_scene_to_file("res://scenes/cnc4_commander.tscn"))

	var pad := MarginContainer.new()
	pad.set_anchors_preset(Control.PRESET_FULL_RECT)
	pad.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pad.add_theme_constant_override("margin_left", 14)
	pad.add_theme_constant_override("margin_right", 14)
	pad.add_theme_constant_override("margin_top", 6)
	pad.add_theme_constant_override("margin_bottom", 6)
	btn.add_child(pad)

	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_theme_constant_override("separation", 10)
	pad.add_child(row)

	var ic := TextureRect.new()
	ic.name = "CommanderMenuIcon"
	ic.texture = Cnc4Catalog.class_icon("ALL")
	ic.custom_minimum_size = Vector2(26, 26)
	ic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	ic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	ic.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	ic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(ic)

	var vb := VBoxContainer.new()
	vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vb.alignment = BoxContainer.ALIGNMENT_CENTER
	vb.add_theme_constant_override("separation", 1)
	row.add_child(vb)

	var t := kit.make_label("指挥官养成", 15, COL_TEXT_BRIGHT)
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vb.add_child(t)
	var s := kit.make_label("C&C4 GDI 等级 · 兵种、防御建筑与研发授权", 11, COL_TEXT_SUB)
	s.mouse_filter = Control.MOUSE_FILTER_IGNORE
	s.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	vb.add_child(s)

	var pill := PanelContainer.new()
	pill.name = "CommanderStatusPill"
	pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pill.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(pill)

	var pill_lbl := kit.make_label("", 11, Color(0.569, 0.961, 0.718))
	pill_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pill.add_child(pill_lbl)

	var refresh_pill := func():
		if not is_instance_valid(pill) or not is_instance_valid(pill_lbl):
			return
		var st := Cnc4Catalog.stats("GDI")
		var lv := int(st.level)
		pill_lbl.text = "Lv.%d · 已激活 %d/%d" % [lv, int(st.active), int(st.total)]
		pill_lbl.add_theme_color_override("font_color", Color(0.569, 0.961, 0.718))
		pill.add_theme_stylebox_override("panel", kit.panel_style(Color(0.063, 0.165, 0.125, 0.94), Color(0.240, 0.620, 0.440), 4, 1, 5))
	refresh_pill.call()
	Events.meta_changed.connect(refresh_pill)
	btn.tree_exiting.connect(func():
		if Events.meta_changed.is_connected(refresh_pill):
			Events.meta_changed.disconnect(refresh_pill), CONNECT_ONE_SHOT)

	MenuSvg.attach_hover_sheen(btn, Color(0.95, 0.78, 0.34), 5.0, 0.85)
	return btn

func _add_archive_tile(parent: Node, title: String, subtitle: String, cb: Callable, locked: bool = false) -> Button:
	var btn := Button.new()
	btn.text = title
	btn.disabled = locked
	btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	btn.custom_minimum_size = Vector2(0, 56)
	_apply_card_button_style(
		btn,
		Color(0.051, 0.067, 0.094, 0.90) if locked else COL_CARD,
		Color(0.118, 0.153, 0.200, 0.85) if locked else Color(0.133, 0.204, 0.290, 0.92),
		5
	)
	btn.pressed.connect(cb)
	parent.add_child(btn)

	var pad := MarginContainer.new()
	pad.set_anchors_preset(Control.PRESET_FULL_RECT)
	pad.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pad.add_theme_constant_override("margin_left", 8)
	pad.add_theme_constant_override("margin_right", 8)
	pad.add_theme_constant_override("margin_top", 9)
	pad.add_theme_constant_override("margin_bottom", 8)
	btn.add_child(pad)

	var vb := VBoxContainer.new()
	vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vb.alignment = BoxContainer.ALIGNMENT_CENTER
	vb.add_theme_constant_override("separation", 2)
	pad.add_child(vb)

	var t := kit.make_label(title, 15, Color(0.388, 0.427, 0.486) if locked else COL_TEXT_BRIGHT)
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vb.add_child(t)
	var s := kit.make_label(subtitle, 11, Color(0.310, 0.345, 0.400) if locked else Color(0.451, 0.537, 0.624))
	s.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	s.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vb.add_child(s)

	if not locked:
		MenuSvg.attach_hover_sheen(btn, Color(0.45, 0.84, 0.76), 5.0, 0.82)
	return btn

# ==================== 4. 底栏 SYSTEM DOCK ====================

func _build_footer() -> Control:
	var bar := PanelContainer.new()
	bar.custom_minimum_size = Vector2(0, 56)
	var bar_sb := StyleBoxFlat.new()
	bar_sb.bg_color = Color(0.043, 0.063, 0.094, 0.96)
	bar_sb.border_color = COL_BAR_LINE
	bar_sb.border_width_top = 1
	bar_sb.content_margin_top = 0
	bar_sb.content_margin_bottom = 0
	bar.add_theme_stylebox_override("panel", bar_sb)

	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_top", 10)
	margin.add_theme_constant_override("margin_bottom", 10)
	_content_margins.append(margin)
	bar.add_child(margin)

	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 12)
	margin.add_child(row)

	var version := str(ProjectSettings.get_setting("application/config/version", "0.36"))
	var ver_lbl := kit.make_label("IRON TIDE RTS · v%s · 指挥终端就绪" % version, 12, Color(0.369, 0.451, 0.545))
	ver_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(ver_lbl)

	var settings := _make_footer_button("设 置", "起名 · 操控 · 显示与声音", Color(0.071, 0.102, 0.149), Color(0.149, 0.231, 0.329), Color(0.863, 0.910, 0.961), func(): get_tree().change_scene_to_file("res://scenes/settings.tscn"))
	settings.name = "SettingsButton"
	settings.icon = MenuSvg.icon("settings", "8fb8e0", 14)
	settings.add_theme_constant_override("icon_max_width", 14)
	settings.add_theme_constant_override("h_separation", 8)
	preload("res://scripts/ui/progression_upgrade.gd").mark(settings, MetaProgress.commander_name().is_empty())
	row.add_child(settings)

	var admin_btn := _make_footer_button("后 台", "单位测试场、数值调整与 GM 工具", Color(0.071, 0.102, 0.149), Color(0.149, 0.231, 0.329), Color(0.718, 0.804, 0.890), func(): get_tree().change_scene_to_file("res://scenes/admin.tscn"))
	row.add_child(admin_btn)

	var quit_btn := _make_footer_button("退 出", "结束游戏", Color(0.110, 0.075, 0.090), Color(0.341, 0.173, 0.204), Color(0.941, 0.588, 0.565), func(): get_tree().quit())
	row.add_child(quit_btn)

	return bar

func _make_footer_button(label: String, tip: String, bg: Color, border: Color, font_col: Color, cb: Callable) -> Button:
	var btn := Button.new()
	btn.text = label
	btn.tooltip_text = tip
	btn.custom_minimum_size = Vector2(108, 34)
	btn.add_theme_font_size_override("font_size", 14)
	btn.add_theme_stylebox_override("normal", kit.panel_style(bg, border, 4, 1, 10))
	btn.add_theme_stylebox_override("hover", kit.panel_style(bg.lightened(0.08), border.lightened(0.28), 4, 1, 10))
	btn.add_theme_stylebox_override("pressed", kit.panel_style(bg.lightened(0.14), border.lightened(0.40), 4, 1, 10))
	btn.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	btn.add_theme_color_override("font_color", font_col)
	btn.add_theme_color_override("font_hover_color", Color(1, 1, 1))
	btn.pressed.connect(cb)
	MenuSvg.attach_hover_sheen(btn, border.lightened(0.45), 4.0, 0.72)
	return btn

# ==================== 公共样式与背景自绘 ====================

func _section_heading(cn_title: String, en_title: String, accent: Color, text_col: Color) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	var tick := ColorRect.new()
	tick.color = accent
	tick.custom_minimum_size = Vector2(3, 14)
	tick.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(tick)
	row.add_child(kit.make_label(cn_title, 13, text_col))
	row.add_child(kit.make_label(en_title, 11, Color(0.329, 0.412, 0.506)))
	var line := ColorRect.new()
	line.color = Color(0.114, 0.184, 0.271)
	line.custom_minimum_size = Vector2(0, 1)
	line.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	line.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(line)
	return row

func _apply_card_button_style(btn: Button, bg: Color, border: Color, radius: int) -> void:
	btn.add_theme_stylebox_override("normal", kit.panel_style(bg, border, radius, 1, 0))
	btn.add_theme_stylebox_override("hover", kit.panel_style(COL_CARD_HOVER, COL_CARD_BORDER_HOVER, radius, 1, 0))
	btn.add_theme_stylebox_override("pressed", kit.panel_style(COL_CARD_PRESS, Color(0.55, 0.82, 1.0), radius, 1, 0))
	btn.add_theme_stylebox_override("disabled", kit.panel_style(bg, border, radius, 1, 0))
	btn.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	btn.add_theme_color_override("font_color", COL_TRANSPARENT)
	btn.add_theme_color_override("font_hover_color", COL_TRANSPARENT)
	btn.add_theme_color_override("font_pressed_color", COL_TRANSPARENT)
	btn.add_theme_color_override("font_focus_color", COL_TRANSPARENT)
	btn.add_theme_color_override("font_disabled_color", COL_TRANSPARENT)

func _idle_badge_state(pending: Dictionary) -> String:
	var credits := float(pending.get("credits", 0.0))
	var cores := float(pending.get("cores", 0.0))
	if credits < 1.0 and cores < 0.5:
		return ""
	var rate: Dictionary = MetaProgress.hourly_rate()
	var rate_c := maxf(1.0, float(rate.get("credits", 0.0)))
	var rate_k := maxf(0.1, float(rate.get("cores", 0.0)))
	var pending_hours := maxf(credits / rate_c, cores / rate_k)
	var cap_h := maxf(1.0, minf(MetaProgress.cap_hours(), MetaProgress.offline_hard_cap()))
	var fill_ratio := pending_hours / cap_h
	if fill_ratio >= 0.90:
		return "full"
	if fill_ratio >= 0.35 or pending_hours >= 2.0:
		return "ready"
	return ""

func _add_status_tag(target: Control, text: String, bg: Color, border: Color, font_col: Color) -> void:
	var tag := Button.new()
	tag.name = "IdleRewardTag"
	tag.text = text
	tag.tooltip_text = "点击直接领取挂机收益"
	tag.mouse_filter = Control.MOUSE_FILTER_STOP
	tag.z_index = 2
	tag.add_theme_font_size_override("font_size", 10)
	tag.add_theme_stylebox_override("normal", kit.panel_style(bg, border, 3, 1, 5))
	tag.add_theme_stylebox_override("hover", kit.panel_style(bg.lightened(0.12), border.lightened(0.25), 3, 1, 5))
	tag.add_theme_stylebox_override("pressed", kit.panel_style(bg.lightened(0.20), border.lightened(0.35), 3, 1, 5))
	tag.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	tag.add_theme_color_override("font_color", font_col)
	tag.add_theme_color_override("font_hover_color", Color(1, 1, 1))
	tag.pressed.connect(_claim_idle_rewards_inline)
	target.add_child(tag)
	tag.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	tag.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	tag.offset_right = -10
	tag.offset_top = 8
	_idle_tag_btn = tag

func _claim_idle_rewards_inline() -> void:
	var claimed: Dictionary = MetaProgress.claim_idle()
	var got_c := int(claimed.get("credits", 0.0))
	var got_k := int(claimed.get("cores", 0.0))
	if is_instance_valid(_credits_val_lbl):
		_credits_val_lbl.text = str(int(MetaProgress.balance("credits")))
	if is_instance_valid(_cores_val_lbl):
		_cores_val_lbl.text = str(int(MetaProgress.balance("cores")))
	if is_instance_valid(_idle_tag_btn):
		_idle_tag_btn.visible = false
		_idle_tag_btn.queue_free()
		_idle_tag_btn = null
	if is_instance_valid(_pending_btn):
		_pending_btn.disabled = true
		_pending_btn.text = "✓ 已领取 +%d券 · +%d核心" % [got_c, got_k]
		var btn_ref: WeakRef = weakref(_pending_btn)
		var tw := create_tween()
		tw.tween_interval(1.4)
		tw.tween_property(_pending_btn, "modulate:a", 0.0, 0.25)
		tw.tween_callback(func():
			var b: Button = btn_ref.get_ref()
			if b != null and is_instance_valid(b):
				b.visible = false)

func _draw_bg(ctrl: Control) -> void:
	var s := ctrl.size
	# 斜向低饱和科技网格
	var step := 48.0
	var c := Color(0.11, 0.18, 0.27, 0.30)
	var x := -s.y
	while x < s.x:
		ctrl.draw_line(Vector2(x, 0), Vector2(x + s.y, s.y), c, 1.0)
		x += step
	# 右侧极淡战术雷达经纬圈（氛围装饰，不干扰前景阅读）
	var center := Vector2(s.x * 0.85, s.y * 0.54)
	var ring_col := Color(0.498, 0.722, 0.941, 0.055)
	ctrl.draw_arc(center, 310.0, 0.0, TAU, 96, ring_col, 1.0, true)
	ctrl.draw_arc(center, 210.0, 0.0, TAU, 72, ring_col, 1.0, true)
	ctrl.draw_line(Vector2(center.x - 360.0, center.y), Vector2(s.x, center.y), ring_col, 1.0)
	ctrl.draw_line(Vector2(center.x, 76.0), Vector2(center.x, s.y - 56.0), ring_col, 1.0)
	# 顶部 2px 钢蓝军工光条
	ctrl.draw_rect(Rect2(0, 0, s.x, 2), Color(0.310, 0.584, 0.878, 0.82))
