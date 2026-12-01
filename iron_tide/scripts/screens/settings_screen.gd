extends Control
## 入口：主菜单「设置」。各设置项即时保存。
## 宽屏双列零滚卡片布局（左：操控与节奏 / 右：画面与声音），告别窄单列长滚动条。
## 滚屏速度以当前基准（50 = 1170 px/s，原速度的 1.5 倍）线性缩放，见 MetaProgress.scroll_px_per_sec()。

@onready var kit = UiKit

var _box: PanelContainer
var _cols: BoxContainer

func _ready() -> void:
	Music.set_context("menu")
	set_anchors_preset(Control.PRESET_FULL_RECT)
	_build()
	resized.connect(_sync_responsive)
	_sync_responsive()

func _make_section_card(title: String) -> VBoxContainer:
	var card := kit.make_panel(Color(0.055, 0.082, 0.122, 0.96), Color(0.20, 0.40, 0.60, 0.72), 8, 1, 12)
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	card.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var col := VBoxContainer.new()
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.add_theme_constant_override("separation", 10)
	card.add_child(col)
	col.add_child(kit.make_label(title, 16, kit.COL_ACCENT_2))
	col.add_child(kit.divider())
	_cols.add_child(card)
	return col

func add_name_setting(parent:VBoxContainer) -> void:
	var row:=HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	parent.add_child(row)
	row.add_child(kit.make_label("指挥官名字",14,kit.COL_TEXT))
	var input:=LineEdit.new()
	input.name="CommanderNameInput"
	input.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	input.text=MetaProgress.commander_alias
	var login:=MetaProgress.system_login()
	input.placeholder_text="输入名字" if login.is_empty() else "默认使用 "+login
	row.add_child(input)
	var save_button:=kit.make_button("保存名字",14)
	row.add_child(save_button)
	var feedback:=kit.make_label("",12,kit.COL_GOLD)
	parent.add_child(feedback)
	feedback.visible=false
	var apply:=func():
		if MetaProgress.set_commander_alias(input.text):
			input.text=MetaProgress.commander_alias
			var current:=MetaProgress.commander_name()
			feedback.text="尚未起名" if current.is_empty() else "当前指挥官："+current
		else:feedback.text="名字未能保存，请重试。"
		feedback.show()
	save_button.pressed.connect(apply)
	input.text_submitted.connect(func(_value:String):apply.call())

func _build() -> void:
	var bg := ColorRect.new()
	bg.color = Color(0.032, 0.046, 0.068)
	add_child(bg)
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var scroll := ScrollContainer.new()
	scroll.name = "SettingsScroll"
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	scroll.follow_focus = true
	add_child(scroll)
	scroll.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var cc := CenterContainer.new()
	cc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	cc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	scroll.add_child(cc)

	_box = kit.make_panel(Color(0.062, 0.088, 0.125, 0.96), Color(0.26, 0.48, 0.72, 0.85), 10, 1, 16)
	_box.custom_minimum_size = Vector2(1080, 0)
	_box.mouse_filter = Control.MOUSE_FILTER_STOP
	cc.add_child(_box)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 12)
	_box.add_child(vb)

	# 顶部融合标题栏（标题 + 副标 + 返回按钮同行）
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 12)
	vb.add_child(top)
	top.add_child(kit.make_label("设 置", 26, kit.COL_ACCENT_2))
	var sub := kit.make_label("操控手感 · 画面显示 · 音效配置（即时保存）", 13, kit.COL_GOLD)
	sub.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	sub.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(sub)
	var bback := kit.make_button("← 返回主菜单", 14)
	bback.name = "SettingsBack"
	bback.custom_minimum_size = Vector2(148, 36)
	bback.pressed.connect(func() -> void: get_tree().change_scene_to_file("res://scenes/main.tscn"))
	top.add_child(bback)

	vb.add_child(kit.divider())

	# 双列卡片主体（宽屏并排零滚屏，窄屏自动竖排）
	_cols = BoxContainer.new()
	_cols.name = "SettingsColumns"
	_cols.add_theme_constant_override("separation", 14)
	_cols.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vb.add_child(_cols)

	# 左列：操控与节奏
	var left_col := _make_section_card("操控与节奏")
	add_name_setting(left_col)
	left_col.add_child(preload("res://scripts/ui/camera_controls.gd").new())
	left_col.add_child(preload("res://scripts/ui/battle_speed_controls.gd").new())
	preload("res://scripts/ui/battle_hotkeys.gd").add_button(left_col)

	# 右列：画面与声音
	var right_col := _make_section_card("画面与声音")
	var c3 := HBoxContainer.new()
	c3.add_theme_constant_override("separation", 12)
	c3.add_child(kit.make_label("事件字幕", 14, kit.COL_TEXT))
	var chk2 := CheckBox.new()
	chk2.text = "显示战斗事件字幕"
	chk2.button_pressed = MetaProgress.subtitles
	chk2.add_theme_font_size_override("font_size", 14)
	chk2.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	chk2.toggled.connect(func(on: bool) -> void: MetaProgress.set_subtitles(on))
	c3.add_child(chk2)
	right_col.add_child(c3)
	right_col.add_child(preload("res://scripts/ui/display_controls.gd").new())
	right_col.add_child(preload("res://scripts/ui/model_display_controls.gd").new())
	right_col.add_child(preload("res://scripts/ui/music_controls.gd").new())

func _sync_responsive() -> void:
	if not is_instance_valid(_box) or not is_instance_valid(_cols):
		return
	var w := size.x
	var narrow := w > 0.0 and w < 980.0
	_cols.vertical = narrow
	if narrow:
		_box.custom_minimum_size.x = maxf(360.0, w - 32.0)
	else:
		_box.custom_minimum_size.x = clampf(w - 80.0, 960.0, 1180.0)
