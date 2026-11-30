extends VBoxContainer
## Shared by main-menu settings and the in-battle settings popover.
var toggle: CheckBox
var slider: HSlider
var percent: Label
var title: Label
var next_button: Button
var unit_slider: HSlider
var unit_percent: Label

func _ready() -> void:
	add_theme_constant_override("separation", 6)
	var row := HBoxContainer.new()
	add_child(row)
	toggle = CheckBox.new()
	toggle.text = "背景音乐"
	toggle.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(toggle)
	next_button = UiKit.make_button("下一首", 12)
	row.add_child(next_button)
	title = UiKit.make_label("", 12, UiKit.COL_ACCENT_2)
	title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	title.tooltip_text = "进入地图先播放探索曲，首次交火后切至己方阵营战斗曲。"
	add_child(title)
	var music_volume := _add_volume_row("音乐音量", "只调背景音乐，0% 静音")
	slider = music_volume[0]
	percent = music_volume[1]
	var units := _add_volume_row("单位声音", "调整单位语音和战斗音效，不影响背景音乐和任务播报")
	unit_slider = units[0]
	unit_percent = units[1]
	toggle.toggled.connect(Music.set_enabled)
	slider.value_changed.connect(func(value): Music.set_volume(value / 100.0))
	next_button.pressed.connect(Music.skip_or_replay)
	Music.changed.connect(refresh)
	unit_slider.value_changed.connect(func(value: float) -> void: Ra2Sfx.set_unit_volume(value / 100.0))
	Ra2Sfx.unit_volume_changed.connect(_refresh_unit_volume)
	refresh()
	_refresh_unit_volume()

func _add_volume_row(caption: String, hint: String) -> Array[Control]:
	var row := HBoxContainer.new()
	add_child(row)
	row.add_child(UiKit.make_label(caption, 12, UiKit.COL_TEXT))
	var bar := HSlider.new()
	bar.max_value = 100
	bar.step = 1
	bar.custom_minimum_size = Vector2(80, 24)
	bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bar.tooltip_text = hint
	row.add_child(bar)
	var value := UiKit.make_label("", 12, UiKit.COL_TEXT)
	value.custom_minimum_size.x = 40
	row.add_child(value)
	return [bar, value]

func _refresh_unit_volume() -> void:
	unit_slider.set_value_no_signal(Ra2Sfx.unit_volume * 100.0)
	unit_percent.text = "%d%%" % roundi(Ra2Sfx.unit_volume * 100.0)

func refresh() -> void:
	toggle.set_pressed_no_signal(Music.enabled)
	slider.set_value_no_signal(Music.volume * 100.0)
	slider.editable = Music.enabled
	percent.text = "%d%%" % roundi(Music.volume * 100.0)
	title.text = Music.current_title() if Music.enabled else "背景音乐已关闭"
	if Music.enabled and Music.context not in ["battle","camp"]:
		title.text = "远征营地或进入地图后播放"
	next_button.text = "下一首" if Music.stage=="explore" else "重播"
	next_button.disabled = not Music.enabled or Music.tracks.is_empty() or Music.context not in ["battle","camp"]
