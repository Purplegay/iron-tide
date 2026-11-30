extends CanvasLayer
## Root overlay: preserve the ordinary battle scene and scene_changed contract.

const BATTLE := "res://scenes/battle.tscn"
const OVERLAY := "res://scenes/battle_loading.tscn"
const BACKDROP := preload("res://assets/ui/battle_loading.svg")
const PRINT_SIZE := Vector2(1920, 1080)
const CAMPAIGN_UNITS := preload("res://data/time_shift_assets.json")
const CREW := preload("res://scripts/core/yr_death_rules.gd")
const FRAME := Rect2(115, 852, 1122, 32)
const TIPS := [
	"先派侦察单位开视野，\n再让主力跟进。",
	"矿车为基地运回资金。\n进攻时别忘了保护矿区。",
	"留意敌军有没有飞机。\n普通地面火力不一定能对空。",
]

var shown_unit_id := ""
var _page := Control.new()
var _screen: ColorRect
var _progress := 0.0
var _progress_art: Control
var _percent: Label
var _status: Label
var _heading: Label
var _old_pause := false
var _entered := false
var _failed := false
var _retry: Button
var _back: Button

static func open(tree: SceneTree) -> Error:
	if tree.root.has_node("BattleLoading"): return ERR_BUSY
	var overlay := load(OVERLAY) as PackedScene
	if overlay == null: return ERR_CANT_OPEN
	var loader := overlay.instantiate()
	tree.root.add_child(loader)
	return OK

static func unit_catalog() -> Dictionary:
	# get_unit() is match-scoped for campaign fallbacks. The loading gallery is not.
	var units := GameData.unit_index.duplicate()
	units.merge(GameData.hollywood_yuri.units)
	units.merge(GameData.naval_support_units)
	units.merge(CAMPAIGN_UNITS.data.units)
	units.merge(CREW.data().get("crew_units", {}))
	units.erase("")
	return units

func _ready() -> void:
	layer = 120
	process_mode = Node.PROCESS_MODE_ALWAYS
	_old_pause = get_tree().paused
	_screen = ColorRect.new()
	_screen.color = Color("050b11")
	add_child(_screen)
	_screen.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_screen.add_child(_page)
	_page.size = PRINT_SIZE
	_page.mouse_filter = Control.MOUSE_FILTER_IGNORE
	get_viewport().size_changed.connect(_fit)
	_fit()
	var panel := TextureRect.new()
	panel.texture = BACKDROP
	panel.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	panel.size = PRINT_SIZE
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_page.add_child(panel)
	_text("作战指挥部   /   战场载入", Vector2(96, 52), 20, Color("d5e5e9"))
	_text("●  战区指挥终端", Vector2(1634, 52), 18, Color("92d3de"))
	_text("IRON TIDE  /  RTS", Vector2(205, 178), 23, Color("89c6d2"))
	_text("战区指挥网", Vector2(205, 208), 21, Color("bccfd6"))
	_text("钢铁之潮", Vector2(102, 278), 123, Color("e6eef0"), 6)
	_text("IRON TIDE", Vector2(115, 424), 69, Color("a0b7c3"), 3)
	_text("战场正在部署，请稍候。", Vector2(112, 570), 26, Color("c0d4db"))
	_heading = _text("正在加载战场", Vector2(105, 749), 33, Color("e6f0f2"))
	_text("LOADING BATTLEFIELD", Vector2(107, 804), 18, Color("91aebd"))
	_percent = _text("0%", Vector2(1004, 741), 64, Color("a0f0ff"))
	_percent.size.x = 240
	_percent.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_status = _text("正在准备加载", Vector2(107, 914), 21, Color("a7bec9"))
	_text("作战提示", Vector2(1380, 757), 23, Color("8bd5df"))
	_text("战术显示终端   /   IRON TIDE", Vector2(134, 990), 17, Color("829ca9"))
	_progress_art = Control.new()
	_progress_art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_page.add_child(_progress_art)
	_progress_art.draw.connect(_draw_progress)
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	_text(TIPS[rng.randi_range(0, TIPS.size() - 1)], Vector2(1342, 829), 26, Color("e2ebed"))
	var catalog := unit_catalog()
	if not catalog.is_empty():
		var keys := catalog.keys()
		shown_unit_id = str(keys[rng.randi_range(0, keys.size() - 1)])
		var definition: Dictionary = catalog[shown_unit_id]
		var unit_name := _text(str(definition.get("name", shown_unit_id)), Vector2(1190, 595), 29, Color("d3edf2"), 4)
		unit_name.size.x = 585
		unit_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		# Let the static loading screen paint before assembling the model.
		_show_unit.call_deferred(definition)
	get_tree().paused = true
	_begin.call_deferred()

func _fit() -> void:
	var available := get_viewport().get_visible_rect().size
	var factor := minf(available.x / PRINT_SIZE.x, available.y / PRINT_SIZE.y)
	_page.scale = Vector2.ONE * factor
	_page.position = (available - PRINT_SIZE * factor) * 0.5

func _text(value: String, at: Vector2, pixels: int, color: Color, outline := 0) -> Label:
	var widget := Label.new()
	widget.text = value
	widget.position = at
	widget.mouse_filter = Control.MOUSE_FILTER_IGNORE
	widget.add_theme_font_size_override("font_size", pixels)
	widget.add_theme_color_override("font_color", color)
	widget.add_theme_color_override("font_outline_color", Color("07131d"))
	widget.add_theme_constant_override("outline_size", outline)
	_page.add_child(widget)
	return widget

func _show_unit(definition: Dictionary) -> void:
	await get_tree().process_frame
	await get_tree().process_frame
	var model = load("res://scripts/ui/unit_showcase.gd").new()
	model.position = Vector2(974, 253)
	model.size = Vector2(852, 341)
	_page.add_child(model)
	_page.move_child(model, 1)
	model.show_loading_unit(definition)

func _set_status(value: String, ratio: float) -> void:
	_status.text = value
	_progress = maxf(_progress, clampf(ratio, 0.0, 1.0))
	_percent.text = "%d%%" % roundi(_progress * 100.0)
	_progress_art.queue_redraw()

func _draw_progress() -> void:
	_progress_art.draw_rect(FRAME.grow(8.0), Color("050c13"))
	_progress_art.draw_rect(FRAME.grow(8.0), Color("577682"), false, 2.0)
	_progress_art.draw_rect(FRAME, Color("1d303d"))
	var edge := FRAME.position.x + FRAME.size.x * _progress
	for index in 40:
		var x := FRAME.position.x + float(index) * 28.0
		var start := Vector2(x, FRAME.position.y)
		var width := minf(25.0, edge - x)
		if width > 0.0:
			_progress_art.draw_rect(Rect2(start, Vector2(width, FRAME.size.y)), Color("1287ae").lerp(Color("99f0ff"), float(index) / 39.0))
		_progress_art.draw_line(start + Vector2(26, 0), start + Vector2(26, FRAME.size.y), Color("101c25"), 2.0)
	if _progress > 0.0:
		_progress_art.draw_line(Vector2(edge, FRAME.position.y), Vector2(edge, FRAME.end.y), Color("c9fdff"), 2.0)

func _input(event: InputEvent) -> void:
	if not _failed or not (event is InputEventMouse or event is InputEventKey or event is InputEventJoypadButton):
		get_viewport().set_input_as_handled()

func _begin() -> void:
	_failed = false
	_progress = 0.0
	_heading.text = "正在加载战场"
	_set_status("正在读取战场场景与资源", 0.0)
	await get_tree().process_frame
	await get_tree().process_frame
	var err := ResourceLoader.load_threaded_request(BATTLE, "PackedScene")
	if err != OK:
		_fail()
		return
	var steps := []
	var state := ResourceLoader.load_threaded_get_status(BATTLE, steps)
	while state == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
		if not steps.is_empty(): _set_status("正在读取战场场景与资源", float(steps[0]) * 0.9)
		await get_tree().process_frame
		state = ResourceLoader.load_threaded_get_status(BATTLE, steps)
	if state != ResourceLoader.THREAD_LOAD_LOADED:
		if state == ResourceLoader.THREAD_LOAD_FAILED: ResourceLoader.load_threaded_get(BATTLE)
		_fail()
		return
	var packed := ResourceLoader.load_threaded_get(BATTLE) as PackedScene
	if packed == null:
		_fail()
		return
	_set_status("正在部署地图与部队", 0.95)
	await get_tree().process_frame
	await get_tree().process_frame
	var tree := get_tree()
	# BattleScreen setup requires an unpaused tree and keeps its original _ready semantics.
	tree.paused = false
	if tree.change_scene_to_packed(packed) != OK:
		tree.paused = true
		_fail()
		return
	await tree.scene_changed
	_set_status("战场已就绪", 1.0)
	_entered = true
	queue_free()

func _fail() -> void:
	_failed = true
	_heading.text = "无法加载战场"
	_status.text = "战场资源读取失败。请重试，或返回主菜单。"
	if _retry == null:
		_retry = _button("重试", Vector2(1540, 907), _retry_load)
		_back = _button("返回主菜单", Vector2(1674, 907), _cancel)
	_retry.show()
	_back.show()
	_retry.grab_focus()

func _button(value: String, at: Vector2, action: Callable) -> Button:
	var button := Button.new()
	button.text = value
	button.position = at
	button.custom_minimum_size = Vector2(120, 43)
	button.add_theme_font_size_override("font_size", 21)
	button.pressed.connect(action)
	_page.add_child(button)
	return button

func _retry_load() -> void:
	_retry.hide()
	_back.hide()
	_begin()

func _cancel() -> void:
	BattleSaves.pending = {}
	if Expedition.owns_battle(): Expedition.cancel_launch()
	if get_tree().change_scene_to_file("res://scenes/main.tscn") == OK:
		_entered = true
		get_tree().paused = false
		queue_free()

func _exit_tree() -> void:
	if not _entered and get_tree() != null:
		get_tree().paused = _old_pause
