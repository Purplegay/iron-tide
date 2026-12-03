extends Control
## 《铁潮：无缝大世界》V9 百格全息科技沙盘主控场景（挂于 scenes/warzone.tscn）
## 核心体验：
## - 12×9 = 108 块原版红警 1v1 与多人实景战区，保留 2.5D 斜视角全息科技沙盘台 + 回归方案 A 科技感多格走格子
## - 进入 SLG 专属全息加载界面：一次性预载战场模板、34 张原版地图数据/预览、共享素材并预热首发/已探索战区热驻留池，彻底消除小地块二次加载！
## - 热驻留原地图池扩容至 12 个活跃战区 + 空闲帧后台静默预热新探索小地块，进入任意已探索小地块零重载、零重新建造瞬时秒开
## - 大世界与右侧交互式 4×3 战区小地图双端支持「✂ 部队分流」，配右上角 108 格全图战略雷达小地图、空降 MCV、黑幕敌袭预警、科技树与军工改造局

const WorldGrid = preload("res://scripts/warzone/grand_world_map.gd")
const WorldState = preload("res://scripts/warzone/grand_world_state.gd")
const WorldCanvasScript = preload("res://scripts/warzone/grand_world_canvas.gd")
const MiniMapScript = preload("res://scripts/warzone/grand_sector_minimap.gd")
const SectorRuntime = preload("res://scripts/warzone/grand_sector_runtime.gd")
const NativeMaps = preload("res://scripts/world/native_maps.gd")
const TechTree = preload("res://scripts/warzone/tech_tree.gd")
const Armory = preload("res://scripts/warzone/armory.gd")
const LegacyMap = preload("res://scripts/warzone/world_map.gd")
const CostIcon = preload("res://scripts/ui/resource_cost_icon.gd")
const GrandCards = preload("res://scripts/warzone/grand_cards.gd")
const HeroPortraits = preload("res://scripts/ui/hero_portraits.gd")

const BATTLE_SCENE_PATH := "res://scenes/battle.tscn"
const TRANSITION_SHADER_PATH := "res://shaders/warzone_sector_transition.gdshader"
const MAX_HOT_SECTORS := 12
const SECTOR_AUTOSAVE_INTERVAL_MS := 30000

signal loading_finished

var state: Dictionary = {}
var selected_sector_id: String = WorldGrid.home_sector_id()
var selected_army_id: String = "army_1"
var start_country: String = WorldGrid.FACTION_ALLIED

var transition_layer: CanvasLayer
var transition_rect: ColorRect
var transition_mat: ShaderMaterial

var loading_layer: CanvasLayer
var loading_overlay: Control
var loading_stage_label: Label
var loading_pct_label: Label
var loading_detail_label: Label
var loading_progress_bar: ProgressBar
var is_loading: bool = true
var loading_completed_once: bool = false

var macro_layer: CanvasLayer
var macro_root: Control
var world_canvas
var top_bar_host: HBoxContainer
var warning_banner: PanelContainer
var warning_btn: Button
var powers_panel: PanelContainer
var powers_host: VBoxContainer
var sector_action_bar: PanelContainer
var sector_action_host: VBoxContainer
var side_panel: PanelContainer             # 兼容别名：指向底部全宽指挥坞 GrandBottomDock（已彻底取消右侧大块！）
var side_host: HBoxContainer               # 底部指挥坞横向三段容器
var sector_minimap
var notice_bar: PanelContainer
var notice_label: Label
var advisor_bar: PanelContainer
var advisor_btn: Button
var modal_layer: Control
var sector_host: Node2D

var _active_battle_node: Node = null
var _active_sector_id: String = ""
var _hot_sectors: Dictionary = {}            # sector_id -> BattleScreen（热驻留，零二次加载！）
var _hot_sector_order: Array[String] = []
var _hot_prewarm_queue: Array[String] = []
var _bg_prewarm_cooldown: float = 0.0
var _battle_scene_cache: PackedScene = null
var _threaded_pending: Dictionary = {}
var _preloaded_textures: Dictionary = {}
var _preloaded_map_order: Array[String] = []
var _preloaded_sectors: Dictionary = {}
var _map_data_warm_queue: Array[String] = []
var _shared_media_queue: Array[String] = []
var _shared_media_pending: Dictionary = {}
var _shared_media_cache: Dictionary = {}
var _last_enter_load_ms: float = 0.0
var _last_enter_was_hot: bool = false
var _transitioning: bool = false
var _in_sector: bool = false

var _show_tech_modal: bool = false
var _tech_branch: String = "mobility"
var _show_armory_modal: bool = false
var _armory_tab: String = "doctrine"
var _show_deck_modal: bool = false
var _bottom_dock_tab: String = "army"        # "army" | "infantry" | "vehicle"（底部指挥坞中区分页签）
var _coverage_overlay_kind: String = ""      # "" | "base" | "barracks" | "war_factory"（点击覆盖标签白框高亮全图范围）
var _split_counts: Dictionary = {}           # uid -> 要分流拆出的数量
var _pending_split_army_id: String = ""      # 待选目标战区的原子分流编队 ID（选完目标才拆分，取消零碎片！）
var _pending_split_half: bool = false

var _turn_lbl: Label = null
var _funds_lbl: Label = null
var _energy_lbl: Label = null
var _lib_lbl: Label = null
var _end_turn_btn: Button = null
var _end_turn_style: StyleBoxFlat = null
var _end_turn_hover_style: StyleBoxFlat = null
var _advisor_bar_style: StyleBoxFlat = null
var _advisor_btn_style: StyleBoxFlat = null
var _advisor_btn_hover_style: StyleBoxFlat = null
var _end_turn_pulse_mode: String = ""         # "" | "end_turn" | "warn"
var _end_turn_pulse_active: bool = false
var _end_turn_pulse_time: float = 0.0
var _end_turn_burst_timer: float = 0.0
var _notice_timer: float = 0.0
var _last_sector_autosave_ms: int = 0
var _exit_flushed: bool = false

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	Music.set_context("camp")
	set_anchors_preset(Control.PRESET_FULL_RECT)

	_seed_shared_media_warmup()
	_build_shell()
	_build_loading_overlay()

	state = WorldState.load_state()
	if not state.is_empty():
		selected_sector_id = WorldGrid.home_sector_id()
		if not (state.get("armies", []) as Array).is_empty():
			selected_army_id = str(state.armies[0].id)
			selected_sector_id = str(state.armies[0].get("sector_id", selected_sector_id))
		var last_sid := str(state.get("last_sector_id", ""))
		if not last_sid.is_empty() and (state.get("sectors", {}) as Dictionary).has(last_sid):
			selected_sector_id = last_sid
		var last_aid := str(state.get("last_army_id", ""))
		if not last_aid.is_empty() and not WorldState.find_army(state, last_aid).is_empty():
			selected_army_id = last_aid

	call_deferred("_run_initial_loading")

func wait_until_ready() -> void:
	while is_loading and is_inside_tree():
		await get_tree().process_frame

func _autosave_disabled_by_cli() -> bool:
	return OS.has_feature("editor") and "--campaign-test-no-autosave" in OS.get_cmdline_user_args()

## 战区内定期静默无损自动保存（不递增 battle_count，不误弹结算，防止中途崩退/强关丢档）
func _autosave_active_sector_live() -> bool:
	if state.is_empty() or not _in_sector or _active_sector_id.is_empty():
		return false
	if WorldState.disable_autosave:
		return false
	if not is_instance_valid(_active_battle_node) or not ("grand_sector_runtime" in _active_battle_node):
		return false
	var rt = _active_battle_node.grand_sector_runtime
	if not is_instance_valid(rt) or not rt.has_method("capture_snapshot"):
		return false
	state["last_sector_id"] = _active_sector_id
	state["last_army_id"] = selected_army_id
	var snap: Dictionary = rt.capture_snapshot()
	var ok := WorldState.sync_sector_live_snapshot(state, _active_sector_id, snap)
	if ok:
		_last_sector_autosave_ms = Time.get_ticks_msec()
	return ok

## 中途退出统一自动保存（覆盖窗口关闭 X / Alt+F4、返回主菜单、场景切换；若正在小世界内则先采集战区完整快照再落盘，幂等不重复结算）
func flush_autosave_on_exit() -> bool:
	if state.is_empty():
		return false
	if _exit_flushed:
		return true
	var cur_sid := _active_sector_id if (_in_sector and not _active_sector_id.is_empty()) else selected_sector_id
	if not cur_sid.is_empty():
		state["last_sector_id"] = cur_sid
	if not selected_army_id.is_empty():
		state["last_army_id"] = selected_army_id
	if _in_sector and not _exit_flushed and not _active_sector_id.is_empty() and is_instance_valid(_active_battle_node) and "grand_sector_runtime" in _active_battle_node:
		var rt = _active_battle_node.grand_sector_runtime
		if is_instance_valid(rt) and rt.has_method("capture_snapshot"):
			_exit_flushed = true
			var snap: Dictionary = rt.capture_snapshot()
			var res := WorldState.apply_sector_exit_snapshot(state, _active_sector_id, snap)
			return bool(res.get("ok", false))
	_exit_flushed = true
	return WorldState.save_state(state)

func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		flush_autosave_on_exit()

func _exit_tree() -> void:
	flush_autosave_on_exit()
	_clear_all_hot_sectors()
	SectorRuntime.clear_active()

func _build_shell() -> void:
	# Layer 1: 真实 1v1/多人战区挂载容器（含热驻留实例池）
	sector_host = Node2D.new()
	sector_host.name = "GrandSectorHost"
	sector_host.visible = false
	add_child(sector_host)

	# Layer 2: 宏观 2.5D 斜视角全息科技沙盘层（与 BattleScreen Camera2D 物理隔离）
	macro_layer = CanvasLayer.new()
	macro_layer.name = "GrandMacroLayer"
	macro_layer.layer = 1
	macro_layer.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(macro_layer)

	macro_root = Control.new()
	macro_root.name = "GrandMacroRoot"
	macro_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	macro_layer.add_child(macro_root)

	# 100% 全屏无右侧大块的连续无缝斜视角战略沙盘！
	world_canvas = WorldCanvasScript.new()
	world_canvas.name = "GrandWorldCanvas"
	world_canvas.set_anchors_preset(Control.PRESET_FULL_RECT)
	world_canvas.sector_selected.connect(_on_sector_selected)
	world_canvas.army_selected.connect(_on_army_selected)
	world_canvas.army_march_ordered.connect(_on_army_march_ordered)
	world_canvas.split_target_selected.connect(_on_split_target_selected)
	world_canvas.split_cancelled.connect(_on_split_cancelled)
	world_canvas.chrono_target_selected.connect(_on_chrono_target_selected)
	world_canvas.chrono_cancelled.connect(_on_chrono_cancelled)
	world_canvas.preload_sector_requested.connect(_enqueue_sector_preload)
	world_canvas.enter_sector_requested.connect(enter_sector)
	world_canvas.scout_sector_clicked.connect(_on_scout_clicked)
	world_canvas.camera_moved.connect(_reposition_floating_sector_bar)
	macro_root.add_child(world_canvas)
	resized.connect(_reposition_floating_sector_bar)

	# 顶部全宽极简单行 HUD（贴顶窄条，最大程度让出无缝斜地图视野！）
	var top_panel := UiKit.make_panel(Color(0.035, 0.072, 0.125, 0.92), Color("#38bdf8"), 6, 1, 6)
	top_panel.name = "GrandTopHUD"
	top_panel.set_anchors_preset(Control.PRESET_TOP_WIDE)
	top_panel.offset_left = 10
	top_panel.offset_right = -10
	top_panel.offset_top = 8
	top_panel.offset_bottom = 46
	macro_root.add_child(top_panel)
	top_bar_host = HBoxContainer.new()
	top_bar_host.add_theme_constant_override("separation", 8)
	top_panel.add_child(top_bar_host)

	# 左上角紧凑半透浮动卡「战略指令 ⚡」（复刻原版左上超武卡，完全不占主地图视野！）
	powers_panel = UiKit.make_panel(Color(0.032, 0.072, 0.130, 0.90), Color("#38bdf8"), 8, 1, 8)
	powers_panel.name = "GrandPowersPanel"
	powers_panel.set_anchors_preset(Control.PRESET_TOP_LEFT)
	powers_panel.offset_left = 10
	powers_panel.offset_right = 198
	powers_panel.offset_top = 56
	powers_panel.offset_bottom = 298
	powers_panel.hide()
	macro_root.add_child(powers_panel)
	powers_host = VBoxContainer.new()
	powers_host.add_theme_constant_override("separation", 5)
	powers_panel.add_child(powers_host)

	# 顶部居中黑幕敌袭雷达预警横幅（避开左上超武卡与右上 108 格雷达）
	warning_banner = UiKit.make_panel(Color(0.36, 0.05, 0.07, 0.94), Color("#f87171"), 6, 2, 4)
	warning_banner.name = "GrandWarningBanner"
	warning_banner.set_anchors_preset(Control.PRESET_TOP_WIDE)
	warning_banner.offset_left = 214
	warning_banner.offset_right = -238
	warning_banner.offset_top = 54
	warning_banner.offset_bottom = 84
	warning_banner.hide()
	macro_root.add_child(warning_banner)
	warning_btn = UiKit.make_button("", 12)
	warning_btn.name = "GrandWarningJumpBtn"
	warning_btn.add_theme_color_override("font_color", Color("#fee2e2"))
	warning_btn.pressed.connect(_on_warning_banner_clicked)
	warning_banner.add_child(warning_btn)

	# 顶部轻提示 Toast
	notice_bar = UiKit.make_panel(Color(0.04, 0.10, 0.17, 0.92), UiKit.COL_GOLD, 6, 1, 5)
	notice_bar.set_anchors_preset(Control.PRESET_TOP_WIDE)
	notice_bar.offset_left = 224
	notice_bar.offset_right = -248
	notice_bar.offset_top = 88
	notice_bar.offset_bottom = 114
	notice_bar.hide()
	macro_root.add_child(notice_bar)
	notice_label = UiKit.make_label("", 12, UiKit.COL_GOLD)
	notice_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	notice_bar.add_child(notice_label)

	# 地图中央贴近选中战区的「悬浮上下文操作快捷条」（复刻截图中间细长快捷栏！）
	sector_action_bar = UiKit.make_panel(Color(0.036, 0.082, 0.145, 0.94), Color("#38bdf8"), 8, 1, 7)
	sector_action_bar.name = "GrandSectorActionBar"
	sector_action_bar.hide()
	macro_root.add_child(sector_action_bar)
	sector_action_host = VBoxContainer.new()
	sector_action_host.add_theme_constant_override("separation", 4)
	sector_action_bar.add_child(sector_action_host)

	# 右下角结束回合按钮正上方的紧凑绿色/红色副官引导胶囊（复刻截图右下提示条！）
	advisor_bar = UiKit.make_panel(Color(0.04, 0.14, 0.10, 0.94), Color("#4ade80"), 8, 1, 4)
	advisor_bar.name = "GrandAdvisorBar"
	_advisor_bar_style = advisor_bar.get_theme_stylebox("panel") as StyleBoxFlat
	advisor_bar.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	advisor_bar.offset_left = -460
	advisor_bar.offset_right = -10
	advisor_bar.offset_top = -156
	advisor_bar.offset_bottom = -128
	advisor_bar.hide()
	macro_root.add_child(advisor_bar)
	var adv_hb := HBoxContainer.new()
	adv_hb.add_theme_constant_override("separation", 6)
	advisor_bar.add_child(adv_hb)
	advisor_btn = UiKit.make_button("", 11)
	advisor_btn.name = "GrandAdvisorBtn"
	advisor_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	advisor_btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
	_advisor_btn_style = UiKit.panel_style(Color(0.15, 0.19, 0.26, 0.96), Color(0.28, 0.42, 0.6, 0.85), 4, 1, 8)
	_advisor_btn_hover_style = UiKit.panel_style(Color(0.21, 0.29, 0.40, 0.98), Color(0.45, 0.72, 1.0, 0.95), 4, 1, 8)
	advisor_btn.add_theme_stylebox_override("normal", _advisor_btn_style)
	advisor_btn.add_theme_stylebox_override("hover", _advisor_btn_hover_style)
	advisor_btn.add_theme_stylebox_override("pressed", _advisor_btn_hover_style)
	advisor_btn.add_theme_stylebox_override("focus", _advisor_btn_style)
	advisor_btn.pressed.connect(_on_advisor_clicked)
	adv_hb.add_child(advisor_btn)

	# 底部全宽紧凑指挥坞（高 116px，彻底取代旧右侧 372px 大块！左编队卡 · 中兵种 Cameo 横排+迷你小图 · 右结束回合大钮）
	side_panel = UiKit.make_panel(Color(0.032, 0.070, 0.125, 0.95), Color("#38bdf8"), 8, 1, 8)
	side_panel.name = "GrandBottomDock"
	side_panel.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	side_panel.offset_left = 10
	side_panel.offset_right = -10
	side_panel.offset_top = -124
	side_panel.offset_bottom = -8
	side_panel.hide()
	macro_root.add_child(side_panel)

	side_host = HBoxContainer.new()
	side_host.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	side_host.size_flags_vertical = Control.SIZE_EXPAND_FILL
	side_host.add_theme_constant_override("separation", 10)
	side_panel.add_child(side_host)

	# 中央模态层（开局 / 3选1空投 / 科技树 / 军工改造局 / 结算）
	modal_layer = Control.new()
	modal_layer.set_anchors_preset(Control.PRESET_FULL_RECT)
	modal_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	macro_root.add_child(modal_layer)

	# 进出小地图丝滑全息光学渐变过渡层（layer=85，覆盖沙盘与战场 HUD，彻底消除硬切唐突感！）
	transition_layer = CanvasLayer.new()
	transition_layer.name = "GrandTransitionLayer"
	transition_layer.layer = 85
	transition_layer.process_mode = Node.PROCESS_MODE_ALWAYS
	transition_layer.visible = false
	add_child(transition_layer)

	transition_rect = ColorRect.new()
	transition_rect.name = "GrandTransitionFadeRect"
	transition_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	transition_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	transition_rect.color = Color(0.02, 0.05, 0.10, 0.0)
	if ResourceLoader.exists(TRANSITION_SHADER_PATH):
		var tsh := load(TRANSITION_SHADER_PATH)
		if tsh is Shader:
			transition_mat = ShaderMaterial.new()
			transition_mat.shader = tsh
			transition_mat.set_shader_parameter("progress", 0.0)
			transition_rect.material = transition_mat
	transition_layer.add_child(transition_rect)

## ==================== 进入 SLG 专属全息科技加载界面 + 一次性全量预热（消除小地块二次加载！） ====================

func _build_loading_overlay() -> void:
	loading_layer = CanvasLayer.new()
	loading_layer.name = "GrandLoadingLayer"
	loading_layer.layer = 90
	loading_layer.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(loading_layer)

	loading_overlay = Control.new()
	loading_overlay.name = "GrandLoadingOverlay"
	loading_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	loading_overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	loading_layer.add_child(loading_overlay)

	var bg := ColorRect.new()
	bg.color = Color(0.015, 0.038, 0.075, 0.98)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	loading_overlay.add_child(bg)

	var card := UiKit.make_panel(Color(0.035, 0.085, 0.155, 0.98), Color("#38bdf8"), 12, 2, 24)
	card.name = "GrandLoadingCard"
	card.set_anchors_preset(Control.PRESET_CENTER)
	card.offset_left = -350
	card.offset_right = 350
	card.offset_top = -150
	card.offset_bottom = 150
	loading_overlay.add_child(card)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 12)
	card.add_child(vb)

	var title := UiKit.make_label("铁潮 · 108 战区全息战略沙盘", 24, UiKit.COL_GOLD)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vb.add_child(title)

	var sub := UiKit.make_label("HOLOGRAPHIC GRAND WARZONE INITIALIZING", 11, Color("#7dd3fc"))
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vb.add_child(sub)

	vb.add_child(UiKit.divider())

	var st_row := HBoxContainer.new()
	st_row.add_theme_constant_override("separation", 8)
	vb.add_child(st_row)

	loading_stage_label = UiKit.make_label("正在初始化战略指挥台...", 14, Color("#e0f2fe"))
	loading_stage_label.name = "GrandLoadingStageLabel"
	loading_stage_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	st_row.add_child(loading_stage_label)

	loading_pct_label = UiKit.make_label("0%", 15, Color("#4ade80"))
	loading_pct_label.name = "GrandLoadingPctLabel"
	st_row.add_child(loading_pct_label)

	loading_progress_bar = ProgressBar.new()
	loading_progress_bar.name = "GrandLoadingProgress"
	loading_progress_bar.min_value = 0.0
	loading_progress_bar.max_value = 100.0
	loading_progress_bar.value = 0.0
	loading_progress_bar.show_percentage = false
	loading_progress_bar.custom_minimum_size = Vector2(0, 22)
	var bg_sb := StyleBoxFlat.new()
	bg_sb.bg_color = Color(0.02, 0.05, 0.10, 0.96)
	bg_sb.border_color = Color("#1e4976")
	bg_sb.set_border_width_all(1)
	bg_sb.set_corner_radius_all(6)
	var fill_sb := StyleBoxFlat.new()
	fill_sb.bg_color = Color("#0ea5e9")
	fill_sb.border_color = Color("#7dd3fc")
	fill_sb.set_border_width_all(1)
	fill_sb.set_corner_radius_all(5)
	loading_progress_bar.add_theme_stylebox_override("background", bg_sb)
	loading_progress_bar.add_theme_stylebox_override("fill", fill_sb)
	vb.add_child(loading_progress_bar)

	loading_detail_label = UiKit.make_label("一次性预加载 108 块战区地图数据、34 套原版红警实景与热驻留核心，进入小地块零二次加载！", 12, Color("#93c5fd"))
	loading_detail_label.name = "GrandLoadingDetailLabel"
	loading_detail_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	loading_detail_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vb.add_child(loading_detail_label)

func _set_loading_progress(pct: float, stage_text: String, detail_text: String = "") -> void:
	if is_instance_valid(loading_progress_bar):
		loading_progress_bar.value = clampf(pct, 0.0, 100.0)
	if is_instance_valid(loading_pct_label):
		loading_pct_label.text = "%d%%" % int(round(clampf(pct, 0.0, 100.0)))
	if is_instance_valid(loading_stage_label):
		loading_stage_label.text = stage_text
	if not detail_text.is_empty() and is_instance_valid(loading_detail_label):
		loading_detail_label.text = detail_text

func _show_loading_overlay(pct: float, stage_text: String, detail_text: String = "") -> void:
	is_loading = true
	if is_instance_valid(loading_layer):
		loading_layer.visible = true
	if is_instance_valid(loading_overlay):
		loading_overlay.visible = true
	_set_loading_progress(pct, stage_text, detail_text)

func _hide_loading_overlay() -> void:
	is_loading = false
	loading_completed_once = true
	if is_instance_valid(loading_overlay):
		loading_overlay.visible = false
	if is_instance_valid(loading_layer):
		loading_layer.visible = false
	loading_finished.emit()

func _run_initial_loading() -> void:
	if not is_inside_tree():
		return
	var is_headless := DisplayServer.get_name() == "headless"
	_show_loading_overlay(4.0, "1/4 · 加载核心红警实时战场引擎...", "正在加载 battle.tscn 模板与共享战场管线")
	await get_tree().process_frame

	# 阶段 1 (4% -> 20%): 异步加载 battle.tscn 核心战斗模板
	if _battle_scene_cache == null:
		ResourceLoader.load_threaded_request(BATTLE_SCENE_PATH)
		var guard := 0
		while _battle_scene_cache == null and guard < 600 and is_inside_tree():
			var st_b := ResourceLoader.load_threaded_get_status(BATTLE_SCENE_PATH)
			if st_b == ResourceLoader.THREAD_LOAD_LOADED:
				_battle_scene_cache = ResourceLoader.load_threaded_get(BATTLE_SCENE_PATH)
				break
			elif st_b == ResourceLoader.THREAD_LOAD_FAILED or st_b == ResourceLoader.THREAD_LOAD_INVALID_RESOURCE:
				_battle_scene_cache = load(BATTLE_SCENE_PATH)
				break
			guard += 1
			_set_loading_progress(4.0 + minf(14.0, float(guard) * 0.5), "1/4 · 加载核心红警实时战场引擎...")
			await get_tree().process_frame
		if _battle_scene_cache == null:
			_battle_scene_cache = load(BATTLE_SCENE_PATH)
	_set_loading_progress(20.0, "2/4 · 多线程预加载 34 套原版红警实景预览与共享特效...")
	await get_tree().process_frame

	# 阶段 2 (20% -> 52%): 并行加载全部 34 张唯一原版地图预览图 + 共享战斗特效素材池
	var uniq_maps := WorldGrid.unique_map_ids()
	var preview_pending: Dictionary = {}
	for mid: String in uniq_maps:
		var pp := WorldGrid.preview_path_for_map(mid)
		if ResourceLoader.exists(pp):
			if ResourceLoader.load_threaded_request(pp) == OK:
				preview_pending[pp] = mid
	var shared_total := _shared_media_queue.size()
	var preview_total := maxi(1, preview_pending.size())
	var media_pending: Dictionary = {}
	for mp: String in _shared_media_queue:
		if not _shared_media_cache.has(mp) and ResourceLoader.load_threaded_request(mp) == OK:
			media_pending[mp] = true
	_shared_media_queue.clear()

	var p_done := 0
	var m_done := 0
	var guard2 := 0
	while (not preview_pending.is_empty() or not media_pending.is_empty()) and guard2 < 900 and is_inside_tree():
		guard2 += 1
		for pp: String in preview_pending.keys():
			var st_p := ResourceLoader.load_threaded_get_status(pp)
			if st_p == ResourceLoader.THREAD_LOAD_LOADED:
				var tex = ResourceLoader.load_threaded_get(pp)
				if tex is Texture2D and is_instance_valid(world_canvas):
					world_canvas.set_map_preview_texture(str(preview_pending[pp]), tex)
				preview_pending.erase(pp)
				p_done += 1
			elif st_p == ResourceLoader.THREAD_LOAD_FAILED or st_p == ResourceLoader.THREAD_LOAD_INVALID_RESOURCE:
				preview_pending.erase(pp)
				p_done += 1
		for mp2: String in media_pending.keys():
			var st_m := ResourceLoader.load_threaded_get_status(mp2)
			if st_m == ResourceLoader.THREAD_LOAD_LOADED:
				var mres = ResourceLoader.load_threaded_get(mp2)
				if mres != null:
					_shared_media_cache[mp2] = mres
				media_pending.erase(mp2)
				m_done += 1
			elif st_m == ResourceLoader.THREAD_LOAD_FAILED or st_m == ResourceLoader.THREAD_LOAD_INVALID_RESOURCE:
				media_pending.erase(mp2)
				m_done += 1
		var frac2 := float(p_done + m_done) / float(maxi(1, preview_total + shared_total))
		_set_loading_progress(
			20.0 + frac2 * 32.0,
			"2/4 · 多线程预加载原版实景预览与特效 (%d/%d)..." % [p_done, preview_total],
			"共享战斗特效已常驻 %d/%d 项 · 108 块战区共用零冗余解码" % [m_done, shared_total]
		)
		await get_tree().process_frame

	# 阶段 3 (52% -> 78%): 分帧预解析全部 34 份 NativeMaps 地形数据 + 预载首发及周边地形贴图
	var home_sid := WorldGrid.home_sector_id()
	var warm_sids: Array[String] = [home_sid]
	if not state.is_empty():
		if selected_sector_id != home_sid:
			warm_sids.append(selected_sector_id)
		for sid in state.get("sectors", {}):
			if bool(state.sectors[sid].get("explored", false)) and not (str(sid) in warm_sids):
				warm_sids.append(str(sid))
				if warm_sids.size() >= 6:
					break
	for nb: String in WorldGrid.neighbors(home_sid):
		if not (nb in warm_sids):
			warm_sids.append(nb)
	for wsid: String in warm_sids:
		_enqueue_sector_preload(wsid)

	var batch_maps := 8 if is_headless else 3
	var m_idx := 0
	while m_idx < uniq_maps.size() and is_inside_tree():
		var stop_i := mini(uniq_maps.size(), m_idx + batch_maps)
		for k in range(m_idx, stop_i):
			NativeMaps.data(uniq_maps[k])
		m_idx = stop_i
		_poll_threaded_preloads()
		var frac3 := float(m_idx) / float(maxi(1, uniq_maps.size()))
		_set_loading_progress(
			52.0 + frac3 * 22.0,
			"3/4 · 预解析 108 战区地图地形与寻路格网 (%d/%d)..." % [m_idx, uniq_maps.size()],
			"已同步预加载首发与前线小地块高精地形与桥梁贴图"
		)
		await get_tree().process_frame

	# 等待首发与邻区核心地形贴图异步完成
	var guard3 := 0
	while not _threaded_pending.is_empty() and guard3 < 240 and is_inside_tree():
		guard3 += 1
		_poll_threaded_preloads()
		_set_loading_progress(74.0 + minf(4.0, float(guard3) * 0.2), "3/4 · 同步前线小地块高精地形与桥梁贴图...")
		await get_tree().process_frame

	# 阶段 4 (78% -> 100%): 若有有效存档，直接把已探索核心战区预实例化进热驻留池，彻底消除小地块二次加载！
	if not state.is_empty():
		var prewarm_targets: Array[String] = []
		if not selected_sector_id.is_empty() and bool(state.get("sectors", {}).get(selected_sector_id, {}).get("explored", false)):
			prewarm_targets.append(selected_sector_id)
		if bool(state.get("sectors", {}).get(home_sid, {}).get("explored", false)) and not (home_sid in prewarm_targets):
			prewarm_targets.append(home_sid)
		for pi in prewarm_targets.size():
			var psid := prewarm_targets[pi]
			_set_loading_progress(
				80.0 + float(pi) * (18.0 / float(maxi(1, prewarm_targets.size()))),
				"4/4 · 预热小地块实景「%s」（零二次加载）..." % WorldGrid.sector_name(psid),
				"预实例化并热驻留战场，进入小地块直接秒开不卡顿"
			)
			await get_tree().process_frame
			_prewarm_hot_sector(psid)
		world_canvas.focus_sector(selected_sector_id, 0.90)
		_enqueue_sector_and_neighbors_preload(selected_sector_id)

	_set_loading_progress(100.0, "全息战略沙盘就绪！", "108 块战区数据与热驻留核心已准备完毕")
	_rebuild_ui()
	await get_tree().process_frame
	_hide_loading_overlay()

## 在后台/加载界面无闪屏预热指定小地块至热驻留池（消除首次进入小地块的二次加载！）
func _prewarm_hot_sector(sid: String) -> bool:
	if sid.is_empty() or state.is_empty() or _hot_sectors.has(sid) or _in_sector:
		return false
	var sec: Dictionary = state.get("sectors", {}).get(sid, {})
	if sec.is_empty() or not bool(WorldState.can_enter_sector(state, sid).get("ok", false)):
		return false
	if _battle_scene_cache == null:
		_battle_scene_cache = load(BATTLE_SCENE_PATH)
	if _battle_scene_cache == null:
		return false
	_poll_threaded_preloads()
	SectorRuntime.prepare_battle_request(state, sid, _on_sector_exited)
	var node: Node = _battle_scene_cache.instantiate()
	sector_host.add_child(node)
	if is_instance_valid(node.grand_sector_runtime):
		node.grand_sector_runtime.hot_suspend(node, true)
	else:
		node.visible = false
		node.process_mode = Node.PROCESS_MODE_DISABLED
	# 首次冷建已按当前最新 armies_in_sector 刷出部队，清空历史迁移队列防止重复注入或误扣！
	sec["pending_departed_units"] = []
	sec["pending_injected_units"] = []
	SectorRuntime.clear_active()
	get_tree().paused = false
	BattleClock.leave_battle()
	Ra2Sfx.stop_all()
	Music.set_context("camp")
	_touch_hot_sector(sid, node)
	_mark_sector_preloaded(sid)
	return true

func _enqueue_hot_prewarm(sid: String) -> void:
	if sid.is_empty() or _hot_sectors.has(sid) or (sid in _hot_prewarm_queue):
		return
	if state.is_empty():
		return
	if bool(WorldState.can_enter_sector(state, sid).get("ok", false)):
		_hot_prewarm_queue.append(sid)

func _start_new_campaign_with_prewarm() -> void:
	_clear_all_hot_sectors()
	_hot_prewarm_queue.clear()
	_exit_flushed = false
	_last_sector_autosave_ms = 0
	state = WorldState.create_new(start_country)
	WorldState.save_state(state)
	selected_sector_id = WorldGrid.home_sector_id()
	selected_army_id = str(state.armies[0].id)
	_enqueue_sector_and_neighbors_preload(selected_sector_id)

	_show_loading_overlay(
		72.0,
		"正在部署「%s」实景战区（消除小地块二次加载）..." % WorldGrid.sector_name(selected_sector_id),
		"正在将首发总指挥部压入热驻留池，进出小地块全程零重载秒开"
	)
	await get_tree().process_frame
	_poll_threaded_preloads()
	_prewarm_hot_sector(selected_sector_id)
	_set_loading_progress(100.0, "战区部署完成！", "「%s」已热驻留就绪 · 滚轮放大直接无重载进入！" % WorldGrid.sector_name(selected_sector_id))
	world_canvas.focus_sector(selected_sector_id, 0.90)
	_rebuild_ui()
	await get_tree().process_frame
	_hide_loading_overlay()
	_show_notice("★ 108 战区第 1 回合开战！霜港已预热驻留（零二次加载），拖拽或右键科技发光格推进！", false, 6.0)

func _show_notice(text: String, warn: bool = false, dur: float = 4.6) -> void:
	if not is_instance_valid(notice_label):
		return
	notice_label.text = text
	notice_label.add_theme_color_override("font_color", UiKit.COL_WARN if warn else UiKit.COL_GOLD)
	notice_bar.visible = not text.is_empty()
	_notice_timer = dur

func _process(delta: float) -> void:
	if _notice_timer > 0.0:
		_notice_timer = maxf(0.0, _notice_timer - delta)
		if _notice_timer <= 0.0 and is_instance_valid(notice_bar):
			notice_bar.hide()

	if is_loading:
		return

	_poll_threaded_preloads()

	if not _in_sector and not _map_data_warm_queue.is_empty():
		var next_mid: String = _map_data_warm_queue.pop_front()
		NativeMaps.data(next_mid)

	# 空闲帧静默热预建已探索小地块至热驻留池（玩家思考/浏览沙盘时悄悄预热，真正消除小地块二次加载！）
	if _bg_prewarm_cooldown > 0.0:
		_bg_prewarm_cooldown = maxf(0.0, _bg_prewarm_cooldown - delta)
	if not _in_sector and not _transitioning and not state.is_empty() and _bg_prewarm_cooldown <= 0.0 and not _hot_prewarm_queue.is_empty():
		var busy_drag: bool = is_instance_valid(world_canvas) and (world_canvas._panning or world_canvas._drag_started)
		if not busy_drag and _hot_sectors.size() < MAX_HOT_SECTORS:
			var cand_sid: String = _hot_prewarm_queue[0]
			if _hot_sectors.has(cand_sid) or not bool(state.get("sectors", {}).get(cand_sid, {}).get("explored", false)):
				_hot_prewarm_queue.pop_front()
			elif _preloaded_sectors.has(cand_sid):
				_hot_prewarm_queue.pop_front()
				if _prewarm_hot_sector(cand_sid):
					_bg_prewarm_cooldown = 0.85
					if is_instance_valid(world_canvas):
						world_canvas.queue_redraw()
			else:
				_enqueue_sector_preload(cand_sid)
				_bg_prewarm_cooldown = 0.25

	if _in_sector and not _transitioning and not state.is_empty() and not WorldState.disable_autosave and not _autosave_disabled_by_cli():
		var now_ms := Time.get_ticks_msec()
		if _last_sector_autosave_ms <= 0:
			_last_sector_autosave_ms = now_ms
		elif now_ms - _last_sector_autosave_ms >= SECTOR_AUTOSAVE_INTERVAL_MS:
			_autosave_active_sector_live()

	if not _in_sector and not _transitioning and not state.is_empty():
		if WorldState.tick_visual_fx(state, delta) and is_instance_valid(world_canvas):
			world_canvas.queue_redraw()
		var had_burst := _end_turn_burst_timer > 0.0
		if had_burst:
			_end_turn_burst_timer = maxf(0.0, _end_turn_burst_timer - delta)
		if _end_turn_pulse_active or had_burst:
			_end_turn_pulse_time += delta
			_apply_end_turn_pulse_visual()

func _input(event: InputEvent) -> void:
	if is_loading or _in_sector or _transitioning or not (event is InputEventKey):
		return
	var ke := event as InputEventKey
	if not ke.pressed or ke.echo:
		return
	if ke.ctrl_pressed or ke.alt_pressed or ke.meta_pressed:
		return
	var focus := get_viewport().gui_get_focus_owner() if get_viewport() != null else null
	if focus is LineEdit or focus is TextEdit:
		return
	var kc: int = ke.keycode if ke.keycode != KEY_NONE else ke.physical_keycode
	if kc == KEY_ESCAPE:
		if _show_tech_modal or _show_armory_modal:
			_show_tech_modal = false
			_show_armory_modal = false
			_rebuild_ui()
			get_viewport().set_input_as_handled()
			return
		if world_canvas.scout_mode or world_canvas.split_target_mode or world_canvas.chrono_mode:
			world_canvas.scout_mode = false
			world_canvas.split_target_mode = false
			world_canvas.chrono_mode = false
			_pending_split_army_id = ""
			_pending_split_half = false
			world_canvas.queue_redraw()
			_show_notice("已取消当前瞄准模式（编队完好无损）。")
			get_viewport().set_input_as_handled()
			return
		if not _coverage_overlay_kind.is_empty():
			_coverage_overlay_kind = ""
			world_canvas.set_coverage_overlay({})
			_rebuild_side_panel()
			get_viewport().set_input_as_handled()
			return
		if state.is_empty():
			get_tree().change_scene_to_file("res://scenes/main.tscn")
			get_viewport().set_input_as_handled()
			return
	if state.is_empty() or _show_tech_modal or _show_armory_modal:
		return
	var has_modal := not (state.get("pending_boon", {}) as Dictionary).is_empty() or not (state.get("pending_event", {}) as Dictionary).is_empty()
	if has_modal:
		return
	match kc:
		KEY_TAB:
			_focus_next_ready_army()
			get_viewport().set_input_as_handled()
		KEY_E:
			enter_sector(selected_sector_id)
			get_viewport().set_input_as_handled()
		KEY_F:
			world_canvas.focus_sector(selected_sector_id, 0.96)
			get_viewport().set_input_as_handled()
		KEY_1:
			var sc_btn: Button = find_child("GrandScoutBtn", true, false)
			if sc_btn != null and not sc_btn.disabled:
				sc_btn.pressed.emit()
				get_viewport().set_input_as_handled()
		KEY_2:
			var ob_btn: Button = find_child("GrandOrbitalBtn", true, false)
			if ob_btn != null and not ob_btn.disabled:
				ob_btn.pressed.emit()
				get_viewport().set_input_as_handled()
		KEY_3:
			var ch_btn: Button = find_child("GrandChronoWarpBtn", true, false)
			if ch_btn != null and not ch_btn.disabled:
				ch_btn.pressed.emit()
				get_viewport().set_input_as_handled()
		KEY_4:
			var sw_btn: Button = find_child("GrandSuperweaponBtn", true, false)
			if sw_btn != null and not sw_btn.disabled:
				sw_btn.pressed.emit()
				get_viewport().set_input_as_handled()
		KEY_SPACE:
			var bz_btn: Button = find_child("GrandBlitzRaidBtn", true, false)
			if bz_btn != null and not bz_btn.disabled:
				bz_btn.pressed.emit()
				get_viewport().set_input_as_handled()

## ==================== 3 级常驻后台多线程预加载引擎 ====================

func _seed_shared_media_warmup() -> void:
	var fx_names := ["EXPLOSML", "EXPLOMED", "EXPLOLRG", "TWLT070", "TWLT100", "PIFF", "PIFFPIFF", "GUNFIRE", "VTMUZZLE", "S_BANG16", "S_BANG24", "S_BANG34", "S_BANG48", "S_CLSN16", "S_CLSN22", "S_CLSN30", "S_CLSN42", "S_TUMU22", "S_TUMU30", "S_TUMU42"]
	for fn: String in fx_names:
		var p1 := RA2Art.FX_DIR + fn + ".png"
		if ResourceLoader.exists(p1) and not (p1 in _shared_media_queue):
			_shared_media_queue.append(p1)
		var p2 := "res://assets/ra2/death/" + fn + ".png"
		if ResourceLoader.exists(p2) and not (p2 in _shared_media_queue):
			_shared_media_queue.append(p2)

func _enqueue_sector_and_neighbors_preload(sector_id: String) -> void:
	_enqueue_sector_preload(sector_id)
	if state.is_empty():
		return
	for nb: String in WorldGrid.neighbors(sector_id):
		_enqueue_sector_preload(nb)

func _enqueue_sector_preload(sector_id: String) -> void:
	if sector_id.is_empty() or _preloaded_sectors.has(sector_id):
		return
	var sdef := WorldGrid.sector(sector_id)
	if sdef.is_empty():
		return
	var map_id := str(sdef.map_id)
	if not (map_id in _map_data_warm_queue):
		_map_data_warm_queue.append(map_id)

	var paths: Array[String] = [
		AssetIO.resolve_texture_path("res://assets/maps/yr/%s_terrain.png" % map_id),
		AssetIO.resolve_texture_path("res://assets/maps/yr/%s_bridge_ground.png" % map_id),
		AssetIO.resolve_texture_path("res://assets/maps/yr/%s_bridge_atlas.png" % map_id)
	]
	var requested_any := false
	for p: String in paths:
		if _preloaded_textures.has(p) or _threaded_pending.has(p):
			continue
		if ResourceLoader.exists(p):
			var err := ResourceLoader.load_threaded_request(p)
			if err == OK:
				_threaded_pending[p] = {"sector_id": sector_id, "map_id": map_id}
				requested_any = true
	if not requested_any:
		_mark_sector_preloaded(sector_id)

func _poll_threaded_preloads() -> void:
	if _battle_scene_cache == null:
		var st_b := ResourceLoader.load_threaded_get_status(BATTLE_SCENE_PATH)
		if st_b == ResourceLoader.THREAD_LOAD_LOADED:
			_battle_scene_cache = ResourceLoader.load_threaded_get(BATTLE_SCENE_PATH)

	while not _in_sector and _shared_media_pending.size() < 2 and not _shared_media_queue.is_empty():
		var mp: String = _shared_media_queue.pop_front()
		if _shared_media_cache.has(mp) or _shared_media_pending.has(mp):
			continue
		if ResourceLoader.load_threaded_request(mp) == OK:
			_shared_media_pending[mp] = true
	if not _shared_media_pending.is_empty():
		var m_done: Array[String] = []
		for mp2: String in _shared_media_pending.keys():
			var st_m := ResourceLoader.load_threaded_get_status(mp2)
			if st_m == ResourceLoader.THREAD_LOAD_LOADED:
				var mres = ResourceLoader.load_threaded_get(mp2)
				if mres != null:
					_shared_media_cache[mp2] = mres
				m_done.append(mp2)
			elif st_m == ResourceLoader.THREAD_LOAD_FAILED or st_m == ResourceLoader.THREAD_LOAD_INVALID_RESOURCE:
				m_done.append(mp2)
		for md: String in m_done:
			_shared_media_pending.erase(md)

	if _threaded_pending.is_empty():
		return
	var done_paths: Array[String] = []
	for p: String in _threaded_pending.keys():
		var st_p := ResourceLoader.load_threaded_get_status(p)
		if st_p == ResourceLoader.THREAD_LOAD_LOADED:
			var res = ResourceLoader.load_threaded_get(p)
			var info: Dictionary = _threaded_pending[p]
			if res != null:
				_cache_texture(p, str(info.map_id), res)
			done_paths.append(p)
		elif st_p == ResourceLoader.THREAD_LOAD_FAILED or st_p == ResourceLoader.THREAD_LOAD_INVALID_RESOURCE:
			done_paths.append(p)

	for dp: String in done_paths:
		var info: Dictionary = _threaded_pending[dp]
		_threaded_pending.erase(dp)
		var sid := str(info.sector_id)
		var still_loading := false
		for rem_p: String in _threaded_pending:
			if str(_threaded_pending[rem_p].sector_id) == sid:
				still_loading = true
				break
		if not still_loading:
			_mark_sector_preloaded(sid)

func _cache_texture(path: String, map_id: String, res: Resource) -> void:
	_preloaded_textures[path] = res
	if not (map_id in _preloaded_map_order):
		_preloaded_map_order.append(map_id)
	while _preloaded_map_order.size() > 24:
		var evict_mid: String = _preloaded_map_order.pop_front()
		for k: String in _preloaded_textures.keys():
			if k.find("/%s_" % evict_mid) != -1:
				_preloaded_textures.erase(k)

func _mark_sector_preloaded(sector_id: String) -> void:
	_preloaded_sectors[sector_id] = true
	if is_instance_valid(world_canvas):
		world_canvas.preloaded_sector_id = sector_id
		world_canvas.preloaded_sector_ids[sector_id] = true
		world_canvas.queue_redraw()

## ==================== 热驻留原地图池（零重加载、零重新建造！）+ 无烟雾光学直推切入 ====================

func _clear_all_hot_sectors() -> void:
	for sid in _hot_sectors.keys():
		var node: Node = _hot_sectors[sid]
		if is_instance_valid(node):
			if "grand_sector_runtime" in node and is_instance_valid(node.grand_sector_runtime) and not node.grand_sector_runtime.is_suspended():
				node.grand_sector_runtime.hot_suspend(node, true)
			if node.get_parent() == sector_host:
				sector_host.remove_child(node)
			node.queue_free()
	_hot_sectors.clear()
	_hot_sector_order.clear()
	_active_battle_node = null
	_active_sector_id = ""
	_in_sector = false
	BattleClock.leave_battle()
	if is_instance_valid(world_canvas):
		world_canvas.hot_sector_ids.clear()

func _touch_hot_sector(sid: String, node: Node) -> void:
	_hot_sectors[sid] = node
	_hot_sector_order.erase(sid)
	_hot_sector_order.append(sid)
	while _hot_sector_order.size() > MAX_HOT_SECTORS:
		var evict_sid: String = _hot_sector_order.pop_front()
		if evict_sid == _active_sector_id:
			_hot_sector_order.append(evict_sid)
			break
		var ev_node: Node = _hot_sectors.get(evict_sid)
		_hot_sectors.erase(evict_sid)
		if is_instance_valid(ev_node):
			if "grand_sector_runtime" in ev_node and is_instance_valid(ev_node.grand_sector_runtime) and not ev_node.grand_sector_runtime.is_suspended():
				ev_node.grand_sector_runtime.hot_suspend(ev_node, true)
			if ev_node.get_parent() == sector_host:
				sector_host.remove_child(ev_node)
			ev_node.queue_free()
			if not _in_sector:
				Music.set_context("camp")
	if is_instance_valid(world_canvas):
		world_canvas.hot_sector_ids.clear()
		for hsid in _hot_sectors.keys():
			world_canvas.hot_sector_ids[hsid] = true

func _set_transition_progress(p: float, focus_uv: Vector2 = Vector2(0.5, 0.5)) -> void:
	var c := clampf(p, 0.0, 1.0)
	if not is_instance_valid(transition_layer) or not is_instance_valid(transition_rect):
		return
	transition_layer.visible = c > 0.002
	if transition_mat != null:
		transition_mat.set_shader_parameter("progress", c)
		transition_mat.set_shader_parameter("focus_u", clampf(focus_uv.x, 0.1, 0.9))
		transition_mat.set_shader_parameter("focus_v", clampf(focus_uv.y, 0.1, 0.9))
	else:
		transition_rect.color = Color(0.02, 0.05, 0.10, c * 0.92)

## 全息光学渐变过渡（真实墙钟驱动，彻底消除进出小地图的硬切唐突感！）
func _play_transition_fade(from_p: float, to_p: float, dur_ms: int, zoom_macro: bool = false, z0: float = 0.9, z1: float = 1.35, focus_uv: Vector2 = Vector2(0.5, 0.5), battle_cam: Camera2D = null, bz0: float = 0.0, bz1: float = 0.0) -> void:
	if DisplayServer.get_name() == "headless":
		_set_transition_progress(to_p, focus_uv)
		if zoom_macro and is_instance_valid(world_canvas):
			world_canvas.cam_zoom = z1
		if is_instance_valid(battle_cam) and bz1 > 0.0:
			battle_cam.zoom = Iso.cam_zoom(bz1)
		return
	var dur_us := maxi(1000, dur_ms * 1000)
	var start_us := Time.get_ticks_usec()
	while true:
		var elapsed := Time.get_ticks_usec() - start_us
		var t := clampf(float(elapsed) / float(dur_us), 0.0, 1.0)
		var eased := t * t * (3.0 - 2.0 * t)
		_set_transition_progress(lerpf(from_p, to_p, eased), focus_uv)
		if zoom_macro and is_instance_valid(world_canvas):
			world_canvas.cam_zoom = lerpf(z0, z1, eased)
			world_canvas.queue_redraw()
		if is_instance_valid(battle_cam) and bz0 > 0.0 and bz1 > 0.0:
			battle_cam.zoom = Iso.cam_zoom(lerpf(bz0, bz1, eased))
		if t >= 1.0:
			break
		await get_tree().process_frame

func enter_sector(sector_id: String) -> void:
	if _transitioning or _in_sector or state.is_empty():
		return
	var enter_chk := WorldState.can_enter_sector(state, sector_id)
	if not bool(enter_chk.get("ok", false)):
		_show_notice(str(enter_chk.get("reason", "当前战区无法直接进入。")), true)
		return
	var sec: Dictionary = state.get("sectors", {}).get(sector_id, {})

	_transitioning = true
	if is_instance_valid(world_canvas):
		world_canvas.input_locked = true
		world_canvas.split_target_mode = false
		world_canvas.scout_mode = false
		world_canvas.chrono_mode = false
	_pending_split_army_id = ""
	_pending_split_half = false
	selected_sector_id = sector_id
	_enqueue_sector_preload(sector_id)

	# 计算小地块在屏幕上的光学聚焦中心
	var focus_uv := Vector2(0.40, 0.50)
	if is_instance_valid(world_canvas) and get_viewport_rect().size.x > 64.0:
		var z0 := float(world_canvas.cam_zoom)
		world_canvas.focus_sector(sector_id, z0)
		var sp: Vector2 = world_canvas.sector_screen_pos(sector_id)
		var vp := get_viewport_rect().size
		focus_uv = Vector2(sp.x / vp.x, sp.y / vp.y)
		# 1) 阶段一：沙盘镜头平滑推近 + 全息光学渐晕柔和合拢（0.21s）
		var z1 := minf(WorldCanvasScript.MAX_ZOOM + 0.35, z0 * 1.48)
		await _play_transition_fade(0.0, 1.0, 210, true, z0, z1, focus_uv)

	var t0_us := Time.get_ticks_usec()
	_poll_threaded_preloads()
	if get_viewport() != null:
		get_viewport().gui_release_focus()
	macro_root.visible = false
	macro_root.modulate.a = 1.0
	macro_layer.visible = false
	_in_sector = true
	_exit_flushed = false
	_last_sector_autosave_ms = Time.get_ticks_msec()
	_active_sector_id = sector_id
	state["last_sector_id"] = sector_id
	state["last_army_id"] = selected_army_id
	sector_host.visible = true

	# 2) 优先命中「热驻留原地图池」：零重载、零重新建造，瞬间恢复原封不动的真实战区！
	if _hot_sectors.has(sector_id) and is_instance_valid(_hot_sectors[sector_id]):
		_last_enter_was_hot = true
		_active_battle_node = _hot_sectors[sector_id]
		if is_instance_valid(_active_battle_node.grand_sector_runtime):
			_active_battle_node.grand_sector_runtime.hot_resume(_active_battle_node, state, _on_sector_exited)
		_touch_hot_sector(sector_id, _active_battle_node)
		await get_tree().process_frame
	else:
		_last_enter_was_hot = false
		SectorRuntime.prepare_battle_request(state, sector_id, _on_sector_exited)
		if _battle_scene_cache == null:
			var st_b := ResourceLoader.load_threaded_get_status(BATTLE_SCENE_PATH)
			if st_b == ResourceLoader.THREAD_LOAD_LOADED:
				_battle_scene_cache = ResourceLoader.load_threaded_get(BATTLE_SCENE_PATH)
			else:
				_battle_scene_cache = load(BATTLE_SCENE_PATH)
		_active_battle_node = _battle_scene_cache.instantiate()
		sector_host.add_child(_active_battle_node)
		# 首次冷建已按当前最新 armies_in_sector 刷出部队，清空历史迁移队列防止下次重复注入或误扣
		sec["pending_departed_units"] = []
		sec["pending_injected_units"] = []
		_touch_hot_sector(sector_id, _active_battle_node)
		await get_tree().process_frame
		await get_tree().process_frame

	_last_enter_load_ms = float(Time.get_ticks_usec() - t0_us) / 1000.0

	# 3) 阶段二：真实战区镜头平滑定焦 + 全息光学渐晕柔和散开显影（0.25s，绝不生硬弹出！）
	var bcam: Camera2D = null
	var bz_target := 0.92
	if is_instance_valid(_active_battle_node) and is_instance_valid(_active_battle_node.battle) and is_instance_valid(_active_battle_node.battle.camera):
		bcam = _active_battle_node.battle.camera
		bz_target = maxf(0.75, float(bcam.zoom.x))
		_active_battle_node.battle.view_zoom = bz_target
	await _play_transition_fade(1.0, 0.0, 250, false, 0.0, 0.0, Vector2(0.5, 0.5), bcam, maxf(0.66, bz_target * 0.88), bz_target)
	if is_instance_valid(_active_battle_node) and is_instance_valid(_active_battle_node.battle) and is_instance_valid(bcam):
		_active_battle_node.battle.view_zoom = float(bcam.zoom.x)
	_set_transition_progress(0.0)
	_transitioning = false

func _on_sector_exited(sector_id: String, snapshot: Dictionary) -> void:
	if _transitioning or not _in_sector:
		return
	_transitioning = true
	if is_instance_valid(world_canvas):
		world_canvas.input_locked = true
	get_tree().paused = false
	Ra2Sfx.stop_all()

	# 0) 阶段一：在真实战区仍清晰可见时平滑渐暗合拢（不破坏热驻留战场 view_zoom 基准）
	await _play_transition_fade(0.0, 1.0, 180, false, 0.0, 0.0, Vector2(0.5, 0.5))

	# 1) 热驻留挂起当前战区（先记录倍速并释放物理帧率，再还原全局大世界时钟！）
	if is_instance_valid(_active_battle_node):
		if is_instance_valid(_active_battle_node.grand_sector_runtime):
			_active_battle_node.grand_sector_runtime.hot_suspend(_active_battle_node)
		else:
			_active_battle_node.visible = false
			_active_battle_node.process_mode = Node.PROCESS_MODE_DISABLED
	sector_host.visible = false
	SectorRuntime.clear_active()
	get_tree().paused = false
	BattleClock.leave_battle()
	await get_tree().process_frame

	# 2) 无损同步建筑/单位快照与 4×3 小地图大格子图标
	state["last_sector_id"] = sector_id
	state["last_army_id"] = selected_army_id
	var res := WorldState.apply_sector_exit_snapshot(state, sector_id, snapshot)
	_ensure_valid_selected_army(sector_id)
	_in_sector = false
	_exit_flushed = false
	_last_sector_autosave_ms = 0
	_active_sector_id = ""
	if get_viewport() != null:
		get_viewport().gui_release_focus()
	macro_layer.visible = true
	macro_root.visible = true
	macro_root.modulate.a = 1.0
	Music.set_context("camp")

	var start_z := 1.38 if DisplayServer.get_name() != "headless" else 0.94
	world_canvas.focus_sector(sector_id, start_z)
	if bool(res.get("just_liberated", false)) and is_instance_valid(world_canvas):
		world_canvas.play_liberation_wave_fx(sector_id)
	_enqueue_sector_and_neighbors_preload(sector_id)
	_rebuild_ui()

	# 3) 阶段二：沙盘镜头平滑回拉 + 全息光学渐晕丝滑散开回到斜视角科技沙盘（0.24s）
	await _play_transition_fade(1.0, 0.0, 240, true, start_z, 0.92, Vector2(0.42, 0.50))
	_set_transition_progress(0.0)
	if is_instance_valid(world_canvas):
		world_canvas.input_locked = false
		if DisplayServer.get_name() != "headless":
			world_canvas.arm_zoom_cooldown(0.65)

	if bool(res.get("ok", false)):
		_show_notice("🔥 原地图已热驻留（下次秒进不重载） · " + str(res.get("summary", "")), false, 6.0)
	_transitioning = false

## ==================== 交互与部队分流响应 ====================

func _on_sector_selected(sid: String) -> void:
	selected_sector_id = sid
	_split_counts.clear()
	if bool(state.get("sectors", {}).get(sid, {}).get("explored", false)):
		_enqueue_sector_preload(sid)
		_enqueue_hot_prewarm(sid)
	_rebuild_side_panel()

func _on_army_selected(aid: String) -> void:
	selected_army_id = aid
	_split_counts.clear()
	var a := WorldState.find_army(state, aid)
	if not a.is_empty():
		selected_sector_id = str(a.get("sector_id", selected_sector_id))
	_rebuild_side_panel()

## 同步跨战区派遣/分流对热驻留实例的即时扣除与到达注入（派遣即刻生效，本地绝不再残留可动！）
func _sync_hot_sector_transfer(from_sid: String, to_sid: String, moved_units: Array) -> void:
	if _hot_sectors.has(from_sid) and is_instance_valid(_hot_sectors[from_sid]):
		var fn = _hot_sectors[from_sid]
		if "grand_sector_runtime" in fn and is_instance_valid(fn.grand_sector_runtime):
			fn.grand_sector_runtime.apply_pending_departures(state)
	if not to_sid.is_empty() and _hot_sectors.has(to_sid) and is_instance_valid(_hot_sectors[to_sid]):
		if not bool(state.get("sectors", {}).get(to_sid, {}).get("has_snapshot", false)):
			WorldState.queue_sector_arrivals(state, to_sid, moved_units, true)

func _on_army_march_ordered(aid: String, target_sid: String) -> void:
	var a0 := WorldState.find_army(state, aid)
	var from_sid := str(a0.get("sector_id", selected_sector_id))
	var res := WorldState.move_army_to_sector(state, aid, target_sid)
	if bool(res.get("ok", false)):
		var arrived := str(res.get("arrived_sector", target_sid))
		selected_sector_id = arrived
		_sync_hot_sector_transfer(from_sid, arrived, res.get("moved_units", []))
		# 播方案 A 科技多格流光行军轨迹！
		var walked: Array = res.get("path", [from_sid, arrived])
		if world_canvas.has_method("play_move_trail_path"):
			world_canvas.play_move_trail_path(walked, Color("#38bdf8"), false)
		else:
			world_canvas.play_move_trail(from_sid, arrived, Color("#38bdf8"), false)
		_enqueue_sector_and_neighbors_preload(arrived)
		_enqueue_hot_prewarm(arrived)
		var rev: Array = res.get("revealed", [])
		if not rev.is_empty():
			_show_notice("⚡ 已派遣至「%s」并撕开黑幕（本地已同步撤离）！" % WorldGrid.sector_name(arrived))
		elif bool(res.get("contested", false)):
			_show_notice("⚔ 编队已派遣抵近敌占区「%s」（本地已同步撤离），滚轮直推开战！" % WorldGrid.sector_name(arrived))
		else:
			_show_notice("⚡ 编队已移至「%s」（耗 %d 格，出发地已同步撤离）。" % [WorldGrid.sector_name(arrived), int(res.get("steps", 1))])
		_rebuild_ui()
	else:
		_show_notice(str(res.get("reason", "无法移动")), true)

func _active_split_army() -> Dictionary:
	var local := WorldState.armies_in_sector(state, selected_sector_id)
	if local.is_empty():
		return {}
	for a: Dictionary in local:
		if str(a.id) == selected_army_id:
			return a
	return local[0]

func _on_minimap_ally_cell_clicked(gx: int, gy: int, kind: String) -> void:
	var army := _active_split_army()
	if army.is_empty():
		_show_notice("当前战区无驻守机动编队可分流。")
		return
	selected_army_id = str(army.id)
	# 按当前选中编队的精确兵种明细自动预选同类兵种的一半（确保永不超单队上限！）
	_split_counts.clear()
	var breakdown := WorldState.army_unit_breakdown(army)
	var total_u := (army.get("units", []) as Array).size()
	var picked := 0
	for row: Dictionary in breakdown:
		var uid := str(row.id)
		var cnt := int(row.count)
		if kind.is_empty() or str(row.kind) == kind:
			var want := maxi(1, cnt / 2) if cnt >= 2 else (1 if total_u > 1 else 0)
			if picked + want >= total_u:
				want = maxi(0, total_u - 1 - picked)
			if want > 0:
				_split_counts[uid] = want
				picked += want
	_bottom_dock_tab = "army"
	_show_notice("✂ 已在小地图预选 (%d,%d) 格单位，可微调数量后点击「分流」选目标格出击！" % [gx, gy])
	_rebuild_side_panel()

func set_bottom_dock_tab(tab: String) -> void:
	if not (tab in ["army", "infantry", "vehicle"]):
		return
	if _bottom_dock_tab == tab:
		return
	_bottom_dock_tab = tab
	_rebuild_side_panel()

static func _short_recruit_lock_label(reason: String) -> String:
	if reason.contains("作战实验室"):
		return "需作战实验室"
	if reason.contains("空指部") or reason.contains("雷达"):
		return "需空指部/雷达"
	if reason.contains("战车工厂"):
		return "需车厂覆盖"
	if reason.contains("兵营"):
		return "需兵营覆盖"
	if reason.contains("进驻") or reason.contains("解放"):
		return "需先派兵进驻"
	return "未解锁"

func _do_split_army(half_only: bool, target_sid: String = "") -> void:
	var splits_left := WorldState.splits_remaining(state)
	var splits_max := WorldState.max_splits_per_turn(state)
	if splits_left <= 0:
		_pending_split_army_id = ""
		_pending_split_half = false
		if is_instance_valid(world_canvas):
			world_canvas.split_target_mode = false
			world_canvas.queue_redraw()
		_show_notice("本回合分流次数已达上限（%d/%d），请结束回合后恢复。" % [splits_max, splits_max], true)
		return
	var army := _active_split_army()
	if army.is_empty():
		_show_notice("当前战区没有可分流的机动编队。", true)
		return
	var aid := str(army.id)
	selected_army_id = aid
	if int(army.get("moves_left", 0)) <= 0:
		_show_notice("该编队本回合行动力已用尽，无法分流出击，请先结束回合。", true)
		return
	if (army.get("units", []) as Array).size() < 2:
		_show_notice("该编队不足 2 个单位，无法再分流。", true)
		return

	# 未传目标战区时：先进入暖金选目标瞄准态，绝不提前把编队切碎留在原地！
	if target_sid.is_empty():
		_pending_split_army_id = aid
		_pending_split_half = half_only
		world_canvas.split_target_mode = true
		world_canvas.scout_mode = false
		world_canvas.chrono_mode = false
		world_canvas.queue_redraw()
		_show_notice("✂ 请点击任意高亮可达战区射出暖金分流流光（右键 / Esc 取消，不会拆碎原地编队）！")
		return

	# 原子一步执行拆分 + 跨格派遣 + 热驻留出发地立刻扣除！
	var spec: Dictionary = {} if half_only else _split_counts.duplicate(true)
	var res := WorldState.split_army(state, aid, spec, target_sid)
	_pending_split_army_id = ""
	_pending_split_half = false
	world_canvas.split_target_mode = false
	if bool(res.get("ok", false)):
		selected_army_id = str(res.get("new_army_id", aid))
		_split_counts.clear()
		var mv: Dictionary = res.get("moved", {})
		var from_sid := str(res.get("from_sector", selected_sector_id))
		var arr := str(mv.get("arrived_sector", target_sid))
		selected_sector_id = arr
		_sync_hot_sector_transfer(from_sid, arr, res.get("split_units", []))
		var walked: Array = mv.get("path", [from_sid, arr])
		if world_canvas.has_method("play_move_trail_path"):
			world_canvas.play_move_trail_path(walked, Color("#fde047"), true)
		else:
			world_canvas.play_move_trail(from_sid, arr, Color("#fde047"), true)
		_enqueue_sector_and_neighbors_preload(arr)
		_enqueue_hot_prewarm(arr)
		_show_notice("✂ 分流纵队（%d 单位）已出发进驻「%s」（出发地留守 %d · 本轮分流余 %d/%d 次）！" % [
			int(res.get("split_count", 0)), WorldGrid.sector_name(arr), int(res.get("kept_count", 0)),
			int(res.get("splits_left", WorldState.splits_remaining(state))), int(res.get("splits_max", WorldState.max_splits_per_turn(state)))
		])
		_rebuild_ui()
	else:
		_show_notice(str(res.get("reason", "无法分流")), true)
		world_canvas.queue_redraw()

func _on_split_target_selected(target_sid: String) -> void:
	if _pending_split_army_id.is_empty():
		world_canvas.split_target_mode = false
		return
	var aid := _pending_split_army_id
	var half := _pending_split_half
	var army := WorldState.find_army(state, aid)
	if army.is_empty():
		_on_split_cancelled()
		return
	if str(army.get("sector_id", "")) == target_sid:
		_on_split_cancelled()
		_show_notice("已取消分流（点击当前战区不拆分，编队完好无损）。")
		return
	selected_army_id = aid
	selected_sector_id = str(army.get("sector_id", selected_sector_id))
	_do_split_army(half, target_sid)

func _on_split_cancelled() -> void:
	_pending_split_army_id = ""
	_pending_split_half = false
	if is_instance_valid(world_canvas):
		world_canvas.split_target_mode = false
		world_canvas.queue_redraw()
	_show_notice("已取消分流瞄准（原地编队未受影响）。")

## 主动淘汰单个热驻留战区（如闪电突袭直接解放后清除旧敌军热驻留缓存，确保下次进入为清爽解放态）
func _evict_hot_sector(sid: String) -> void:
	if not _hot_sectors.has(sid):
		return
	var node: Node = _hot_sectors[sid]
	_hot_sectors.erase(sid)
	_hot_sector_order.erase(sid)
	if is_instance_valid(node):
		if "grand_sector_runtime" in node and is_instance_valid(node.grand_sector_runtime) and not node.grand_sector_runtime.is_suspended():
			node.grand_sector_runtime.hot_suspend(node, true)
		if node.get_parent() == sector_host:
			sector_host.remove_child(node)
		node.queue_free()
		if not _in_sector:
			Music.set_context("camp")
	if is_instance_valid(world_canvas):
		world_canvas.hot_sector_ids.erase(sid)

## 确保 selected_army_id 永远不会悬空（如战斗全灭或闪电突袭损耗后自动切至存活编队）
func _ensure_valid_selected_army(prefer_sid: String = "") -> void:
	if state.is_empty():
		selected_army_id = ""
		return
	if not selected_army_id.is_empty():
		var cur := WorldState.find_army(state, selected_army_id)
		if not cur.is_empty() and not (cur.get("units", []) as Array).is_empty():
			return
	var target_sid := prefer_sid if not prefer_sid.is_empty() else selected_sector_id
	var local := WorldState.armies_in_sector(state, target_sid)
	if not local.is_empty():
		selected_army_id = str(local[0].id)
		return
	for a: Dictionary in state.get("armies", []):
		if not (a.get("units", []) as Array).is_empty():
			selected_army_id = str(a.id)
			return
	selected_army_id = ""

func _on_scout_clicked(sid: String) -> void:
	var res := WorldState.scout_sector(state, sid)
	world_canvas.scout_mode = false
	if bool(res.get("ok", false)):
		selected_sector_id = sid
		Ra2Sfx.play("IronCurtainDeflect", Vector2.INF)
		world_canvas.play_sat_scan_fx(sid)
		_enqueue_sector_preload(sid)
		if bool(WorldState.can_enter_sector(state, sid).get("ok", false)):
			_enqueue_hot_prewarm(sid)
		_show_notice(str(res.get("message", "")))
		_rebuild_ui()
	else:
		_show_notice(str(res.get("reason", "无法扫描")), true)
		world_canvas.queue_redraw()

func _on_recruit_unit_pressed(sector_id: String, uid: String) -> void:
	var res := WorldState.recruit_unit_to_sector(state, sector_id, uid, 1)
	if bool(res.get("ok", false)):
		var aid := str(res.get("army_id", ""))
		if not aid.is_empty():
			selected_army_id = aid
		selected_sector_id = sector_id
		if _hot_sectors.has(sector_id) and is_instance_valid(_hot_sectors[sector_id]):
			if not bool(state.get("sectors", {}).get(sector_id, {}).get("has_snapshot", false)):
				WorldState.queue_sector_arrivals(state, sector_id, res.get("units", []), true)
		Ra2Sfx.play("UnitReady", Vector2.INF)
		_enqueue_sector_preload(sector_id)
		_enqueue_hot_prewarm(sector_id)
		_show_notice(str(res.get("message", "")))
		_rebuild_ui()
	else:
		_show_notice(str(res.get("reason", "无法在该战区补兵")), true)

func _on_chrono_target_selected(target_sid: String) -> void:
	world_canvas.chrono_mode = false
	if selected_army_id.is_empty():
		_ensure_valid_selected_army(selected_sector_id)
	var res := WorldState.chrono_warp_army(state, selected_army_id, target_sid)
	if bool(res.get("ok", false)):
		var from_sid := str(res.get("from_sector", selected_sector_id))
		var arr := str(res.get("arrived_sector", target_sid))
		selected_sector_id = arr
		_sync_hot_sector_transfer(from_sid, arr, res.get("moved_units", []))
		Ra2Sfx.play("ChronoMinerTeleport", Vector2.INF)
		world_canvas.play_chrono_warp_fx(from_sid, arr)
		_enqueue_sector_and_neighbors_preload(arr)
		_enqueue_hot_prewarm(arr)
		_show_notice(str(res.get("message", "")))
		_rebuild_ui()
	else:
		_show_notice(str(res.get("reason", "无法超时空跃迁")), true)
		world_canvas.queue_redraw()

func _on_chrono_cancelled() -> void:
	if is_instance_valid(world_canvas):
		world_canvas.chrono_mode = false
		world_canvas.queue_redraw()
	_show_notice("已取消超时空跃迁瞄准。")

func _on_superweapon_pressed() -> void:
	var res := WorldState.superweapon_strike_sector(state, selected_sector_id)
	if bool(res.get("ok", false)):
		var kind := str(res.get("kind", "lightning"))
		if kind == "nuke":
			Ra2Sfx.play("Explosion13", Vector2.INF)
		else:
			Ra2Sfx.play("PrismTowerAttack", Vector2.INF)
			Ra2Sfx.play("Explosion09", Vector2.INF)
		world_canvas.play_superweapon_fx(selected_sector_id, kind)
		_show_notice(str(res.get("message", "")), false, 6.0)
		_rebuild_ui()
	else:
		_show_notice(str(res.get("reason", "无法释放终极超武")), true)

func _on_blitz_raid_pressed() -> void:
	var sid := selected_sector_id
	var res := WorldState.execute_blitz_raid(state, sid)
	if bool(res.get("ok", false)):
		var vic := bool(res.get("victory", false))
		_ensure_valid_selected_army(sid)
		if vic:
			# 闪电突袭大捷解放后淘汰旧敌军热驻留，保证后续进入直接为清爽解放态！
			_evict_hot_sector(sid)
		elif _hot_sectors.has(sid) and is_instance_valid(_hot_sectors[sid]):
			var fn = _hot_sectors[sid]
			if "grand_sector_runtime" in fn and is_instance_valid(fn.grand_sector_runtime):
				fn.grand_sector_runtime.apply_pending_departures(state)
		Ra2Sfx.play("GrizzlyTankAttack", Vector2.INF)
		Ra2Sfx.play("Explosion13" if vic else "Explosion09", Vector2.INF)
		world_canvas.play_blitz_raid_fx(sid, vic)
		_show_notice(str(res.get("message", "")), not vic, 6.0)
		_rebuild_ui()
	else:
		_show_notice(str(res.get("reason", "无法发动闪电突袭")), true)

func _on_end_turn_pressed() -> void:
	var res := WorldState.end_turn(state)
	if bool(res.get("ok", false)):
		_end_turn_burst_timer = 0.0
		world_canvas.play_income_popups(res.get("sector_incomes", {}))
		var evs: Array = res.get("events", [])
		var headline := str(evs[-1]) if not evs.is_empty() else "已进入第 %d 回合！" % int(res.get("turn", 1))
		var is_warn := headline.find("🚨") != -1 or headline.find("🔥") != -1
		_show_notice(headline, is_warn, 6.5)
		_enqueue_sector_and_neighbors_preload(selected_sector_id)
		_rebuild_ui()
	else:
		_show_notice(str(res.get("reason", "无法结束回合")), true)

func _focus_next_ready_army() -> void:
	if state.is_empty():
		return
	var ready: Array = []
	for a: Dictionary in state.get("armies", []):
		if not (a.get("units", []) as Array).is_empty() and int(a.get("moves_left", 0)) > 0:
			ready.append(a)
	if ready.is_empty():
		_end_turn_burst_timer = 1.4
		_sync_end_turn_pulse_state()
		_apply_end_turn_pulse_visual()
		_show_notice("本回合全军均已行动完毕，可点击右下「▶ 结束回合」领矿产！")
		return
	var idx := 0
	for i in ready.size():
		if str(ready[i].id) == selected_army_id:
			idx = (i + 1) % ready.size()
			break
	var pick: Dictionary = ready[idx]
	selected_army_id = str(pick.id)
	selected_sector_id = str(pick.sector_id)
	world_canvas.focus_sector(selected_sector_id, 0.96)
	_rebuild_ui()
	_show_notice("⚡ 已聚焦待命编队（剩余 %d 移动格），拖向翠绿/青蓝高亮战区即走！" % int(pick.moves_left))

func _on_advisor_clicked() -> void:
	var hint := WorldState.advisor_hint(state)
	var k := str(hint.get("kind", ""))
	if k == "end_turn":
		_on_end_turn_pressed()
		return
	var sid := str(hint.get("sector_id", ""))
	if not sid.is_empty():
		selected_sector_id = sid
		if not str(hint.get("army_id", "")).is_empty():
			selected_army_id = str(hint.army_id)
		world_canvas.focus_sector(sid, 0.98)
		_rebuild_ui()

func _on_warning_banner_clicked() -> void:
	var warns: Array = state.get("enemy_warnings", [])
	if warns.is_empty():
		return
	var w: Dictionary = warns[0]
	var tgt := str(w.get("target_sector", selected_sector_id))
	selected_sector_id = tgt
	world_canvas.focus_sector(tgt, 1.02)
	_enqueue_sector_preload(tgt)
	_rebuild_side_panel()
	if str(w.get("stage", "")) == "engaging":
		_show_notice("🔥 已定位遭袭战区「%s」，直接滚轮放大或点右侧大按钮迎击！" % WorldGrid.sector_name(tgt), true)
	else:
		_show_notice("🚨 已定位受威胁战区「%s」：下回合将遭%s敌军突袭，可提前空降 MCV 或分流派兵设防！" % [WorldGrid.sector_name(tgt), str(w.get("dir_label", "前线"))], true)

## ==================== 科技沙盘 UI 重建 ====================

func _toggle_coverage_overlay(kind: String) -> void:
	if kind.is_empty() or _coverage_overlay_kind == kind:
		_coverage_overlay_kind = ""
		world_canvas.set_coverage_overlay({})
		_rebuild_side_panel()
		return
	_coverage_overlay_kind = kind
	var ov := WorldState.producer_coverage_overlay(state, kind)
	world_canvas.set_coverage_overlay(ov)
	_rebuild_side_panel()
	var cnt := (ov.get("sectors", {}) as Dictionary).size()
	_show_notice("⬜ 已在大地图与雷达点亮「%s」覆盖范围白框（最大 %d 格 · 当前覆盖 %d 块已探战区，再点按钮或按 Esc 关闭）。" % [
		str(ov.get("label", kind)), int(ov.get("max_hops", 0)), cnt
	])

func _clear(node: Node) -> void:
	for c in node.get_children():
		node.remove_child(c)
		c.queue_free()

func _rebuild_ui() -> void:
	_clear(top_bar_host)
	_clear(modal_layer)
	_turn_lbl = null
	_funds_lbl = null
	_energy_lbl = null
	_lib_lbl = null

	top_bar_host.add_child(UiKit.make_label("铁潮 · %d战区全息沙盘" % WorldGrid.TOTAL_SECTORS, 14, UiKit.COL_GOLD))

	if not state.is_empty():
		_turn_lbl = UiKit.make_label("第 %d/%d 回合" % [int(state.get("turn", 1)), int(state.get("max_turns", WorldState.MAX_TURNS))], 13, Color("#e0f2fe"))
		_turn_lbl.name = "GrandTurnLabel"
		top_bar_host.add_child(_turn_lbl)

		_funds_lbl = UiKit.make_label("军费 $%d (+$%d/回)" % [int(state.get("funds", 0)), WorldState.turn_income(state)], 12, UiKit.COL_OK)
		_funds_lbl.name = "GrandFundsLabel"
		_funds_lbl.mouse_filter = Control.MOUSE_FILTER_STOP
		_funds_lbl.mouse_default_cursor_shape = Control.CURSOR_HELP
		_funds_lbl.tooltip_text = WorldState.economy_tooltip_text(state)
		top_bar_host.add_child(_funds_lbl)

		_energy_lbl = UiKit.make_label("⚡ %d/%d" % [int(state.get("command_energy", 0)), int(state.get("command_energy_max", 4))], 12, Color("#38bdf8"))
		_energy_lbl.name = "GrandEnergyLabel"
		top_bar_host.add_child(_energy_lbl)

		var rinfo := WorldState.commander_rank_info(state)
		var rank_lbl := UiKit.make_label("🎖 %s" % str(rinfo.title), 12, Color(str(rinfo.color)))
		rank_lbl.name = "GrandRankLabel"
		rank_lbl.mouse_filter = Control.MOUSE_FILTER_STOP
		rank_lbl.tooltip_text = "已解放 %d/%d 战区 · 当前军衔加成：%s" % [int(rinfo.liberated), WorldGrid.TOTAL_SECTORS, str(rinfo.bonus_desc)]
		top_bar_host.add_child(rank_lbl)

		_lib_lbl = UiKit.make_label("解放 %d/%d" % [WorldState.liberated_count(state), WorldGrid.TOTAL_SECTORS], 12, Color("#7dd3fc"))
		_lib_lbl.name = "GrandProgressLabel"
		top_bar_host.add_child(_lib_lbl)

		var arm_btn := UiKit.make_button("军工改造局", 12)
		arm_btn.name = "GrandArmoryBtn"
		arm_btn.add_theme_color_override("font_color", Color("#38bdf8"))
		arm_btn.pressed.connect(func():
			_show_armory_modal = true
			_show_tech_modal = false
			_show_deck_modal = false
			_rebuild_ui())
		top_bar_host.add_child(arm_btn)

		var tech_btn := UiKit.make_button("科技树(%d/40)" % MetaProgress.warzone_techs.size(), 12)
		tech_btn.name = "GrandTechTreeBtn"
		tech_btn.add_theme_color_override("font_color", Color("#fde047"))
		tech_btn.pressed.connect(func():
			_show_tech_modal = true
			_show_armory_modal = false
			_show_deck_modal = false
			_rebuild_ui())
		top_bar_host.add_child(tech_btn)

		var buff_cnt := WorldState.total_buff_card_stacks(state)
		var hero_cnt := (state.get("recruited_heroes", []) as Array).size()
		var deck_btn := UiKit.make_button("🃏 卡组(Buff×%d · ⭐%d)" % [buff_cnt, hero_cnt], 12)
		deck_btn.name = "GrandDeckBtn"
		deck_btn.add_theme_color_override("font_color", Color("#c084fc"))
		deck_btn.tooltip_text = "查看当前已收集的肉鸽战术 Buff 牌与地图事件招募的传奇英雄名册"
		deck_btn.pressed.connect(func():
			_show_deck_modal = not _show_deck_modal
			_show_tech_modal = false
			_show_armory_modal = false
			_rebuild_ui())
		top_bar_host.add_child(deck_btn)

	var sp := Control.new()
	sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top_bar_host.add_child(sp)

	if not state.is_empty():
		var ov := UiKit.make_button("全景俯瞰", 12)
		ov.pressed.connect(func(): world_canvas.overview_all())
		top_bar_host.add_child(ov)

		var ff := UiKit.make_button("聚焦前线", 12)
		ff.pressed.connect(func(): world_canvas.focus_sector(selected_sector_id, 0.96))
		top_bar_host.add_child(ff)

		var rst := UiKit.make_button("重开战区", 12)
		rst.pressed.connect(func():
			_clear_all_hot_sectors()
			WorldState.delete_save()
			state = {}
			_rebuild_ui())
		top_bar_host.add_child(rst)

	var back_menu := UiKit.make_button("返回主菜单", 12)
	back_menu.pressed.connect(func():
		flush_autosave_on_exit()
		get_tree().change_scene_to_file("res://scenes/main.tscn"))
	top_bar_host.add_child(back_menu)

	_refresh_warning_banner()

	if state.is_empty():
		_end_turn_pulse_active = false
		_end_turn_pulse_mode = ""
		_end_turn_burst_timer = 0.0
		_coverage_overlay_kind = ""
		side_panel.hide()
		if is_instance_valid(powers_panel): powers_panel.hide()
		if is_instance_valid(sector_action_bar): sector_action_bar.hide()
		if is_instance_valid(advisor_bar): advisor_bar.hide()
		world_canvas.set_coverage_overlay({})
		world_canvas.set_state({}, "", "")
		if _show_tech_modal:
			_build_tech_tree_modal()
		elif _show_armory_modal:
			_build_armory_modal()
		else:
			_build_start_modal()
		return

	world_canvas.covered_sector_ids = WorldState.covered_sectors_map(state)
	world_canvas.set_coverage_overlay(WorldState.producer_coverage_overlay(state, _coverage_overlay_kind) if not _coverage_overlay_kind.is_empty() else {})
	world_canvas.set_state(state, selected_sector_id, selected_army_id)
	side_panel.show()
	if is_instance_valid(powers_panel): powers_panel.show()
	if is_instance_valid(sector_action_bar): sector_action_bar.show()
	_rebuild_side_panel()
	_refresh_advisor_bar()

	if _show_tech_modal:
		_build_tech_tree_modal()
	elif _show_armory_modal:
		_build_armory_modal()
	elif _show_deck_modal:
		_build_deck_modal()
	elif str(state.get("phase", "")) in ["victory", "defeat"]:
		_build_finish_modal()
	elif not (state.get("pending_boon", {}) as Dictionary).is_empty():
		_build_boon_modal()
	elif not (state.get("pending_event", {}) as Dictionary).is_empty():
		_build_field_event_modal()
	elif not (state.get("pending_map_card", {}) as Dictionary).is_empty():
		_build_map_card_modal()

func _sync_end_turn_pulse_state() -> void:
	var prev_active := _end_turn_pulse_active
	var mode := ""
	if not state.is_empty() and str(state.get("phase", "")) == "active":
		var blocked := not (state.get("pending_boon", {}) as Dictionary).is_empty() \
			or not (state.get("pending_event", {}) as Dictionary).is_empty() \
			or not (state.get("pending_map_card", {}) as Dictionary).is_empty() \
			or _show_tech_modal or _show_armory_modal or _show_deck_modal
		if not blocked:
			var hint_k := str(WorldState.advisor_hint(state).get("kind", ""))
			if hint_k == "end_turn" or hint_k == "warn":
				mode = hint_k
	_end_turn_pulse_mode = mode
	_end_turn_pulse_active = not mode.is_empty()
	if _end_turn_pulse_active and not prev_active:
		# 刚进入全军行动完毕时从高光峰值起跳，瞬间给出清晰视觉反馈
		_end_turn_pulse_time = PI * 0.5 / 6.0

func _apply_end_turn_pulse_visual() -> void:
	var pulsing := _end_turn_pulse_active or _end_turn_burst_timer > 0.0
	var mode := _end_turn_pulse_mode
	if mode.is_empty() and _end_turn_burst_timer > 0.0:
		mode = "end_turn"
	if not pulsing:
		if is_instance_valid(_end_turn_style):
			_end_turn_style.bg_color = Color(0.15, 0.19, 0.26, 0.96)
			_end_turn_style.border_color = Color(0.28, 0.42, 0.60, 0.85)
			_end_turn_style.set_border_width_all(1)
			_end_turn_style.shadow_size = 0
			_end_turn_style.shadow_color = Color(0, 0, 0, 0)
		if is_instance_valid(_end_turn_hover_style):
			_end_turn_hover_style.bg_color = Color(0.21, 0.29, 0.40, 0.98)
			_end_turn_hover_style.border_color = Color(0.45, 0.72, 1.0, 0.95)
			_end_turn_hover_style.set_border_width_all(1)
			_end_turn_hover_style.shadow_size = 0
			_end_turn_hover_style.shadow_color = Color(0, 0, 0, 0)
		if is_instance_valid(_end_turn_btn):
			_end_turn_btn.add_theme_color_override("font_color", Color("#4ade80"))
			_end_turn_btn.add_theme_color_override("font_hover_color", Color.WHITE)
		var hint := WorldState.advisor_hint(state) if not state.is_empty() else {}
		var hcol := Color(str(hint.get("color", "#4ade80")))
		if is_instance_valid(_advisor_bar_style):
			_advisor_bar_style.bg_color = Color(0.04, 0.10, 0.14, 0.94)
			_advisor_bar_style.border_color = hcol
			_advisor_bar_style.set_border_width_all(1)
			_advisor_bar_style.shadow_size = 0
			_advisor_bar_style.shadow_color = Color(0, 0, 0, 0)
		if is_instance_valid(_advisor_btn_style):
			_advisor_btn_style.bg_color = Color(0.15, 0.19, 0.26, 0.96)
			_advisor_btn_style.border_color = Color(0.28, 0.42, 0.60, 0.85)
		if is_instance_valid(_advisor_btn_hover_style):
			_advisor_btn_hover_style.bg_color = Color(0.21, 0.29, 0.40, 0.98)
			_advisor_btn_hover_style.border_color = Color(0.45, 0.72, 1.0, 0.95)
		if is_instance_valid(advisor_btn):
			advisor_btn.add_theme_color_override("font_color", hcol)
		return

	var burst := _end_turn_burst_timer > 0.0
	var speed := 11.0 if burst else (6.0 if mode == "end_turn" else 4.8)
	var wave := 0.5 + 0.5 * sin(_end_turn_pulse_time * speed)
	if mode == "warn":
		var e_bg := Color(0.24, 0.15, 0.04, 0.98).lerp(Color(0.60, 0.36, 0.06, 1.0), wave)
		var e_bd := Color("#fbbf24").lerp(Color("#ffffff"), wave)
		var e_sh_sz := int(round(lerpf(4.0, 14.0, wave)))
		var e_sh_col := Color(1.0, 0.74, 0.14, lerpf(0.28, 0.82, wave))
		if is_instance_valid(_end_turn_style):
			_end_turn_style.bg_color = e_bg
			_end_turn_style.border_color = e_bd
			_end_turn_style.set_border_width_all(2)
			_end_turn_style.shadow_size = e_sh_sz
			_end_turn_style.shadow_color = e_sh_col
		if is_instance_valid(_end_turn_hover_style):
			_end_turn_hover_style.bg_color = e_bg.lightened(0.14)
			_end_turn_hover_style.border_color = Color("#ffffff")
			_end_turn_hover_style.set_border_width_all(2)
			_end_turn_hover_style.shadow_size = e_sh_sz + 2
			_end_turn_hover_style.shadow_color = e_sh_col
		if is_instance_valid(_end_turn_btn):
			_end_turn_btn.add_theme_color_override("font_color", Color("#fef08a").lerp(Color.WHITE, wave))
			_end_turn_btn.add_theme_color_override("font_hover_color", Color.WHITE)
		if is_instance_valid(_advisor_bar_style):
			_advisor_bar_style.bg_color = Color(0.16, 0.10, 0.03, 0.95).lerp(Color(0.36, 0.22, 0.05, 0.99), wave)
			_advisor_bar_style.border_color = e_bd
			_advisor_bar_style.set_border_width_all(2)
			_advisor_bar_style.shadow_size = int(round(lerpf(3.0, 11.0, wave)))
			_advisor_bar_style.shadow_color = Color(1.0, 0.74, 0.14, lerpf(0.25, 0.75, wave))
		var a_bg := Color(0.20, 0.14, 0.05, 0.96).lerp(Color(0.46, 0.28, 0.06, 1.0), wave)
		if is_instance_valid(_advisor_btn_style):
			_advisor_btn_style.bg_color = a_bg
			_advisor_btn_style.border_color = Color("#fbbf24").lerp(Color("#fef08a"), wave)
		if is_instance_valid(_advisor_btn_hover_style):
			_advisor_btn_hover_style.bg_color = a_bg.lightened(0.14)
			_advisor_btn_hover_style.border_color = Color("#ffffff")
		if is_instance_valid(advisor_btn):
			advisor_btn.add_theme_color_override("font_color", Color("#fde68a").lerp(Color.WHITE, wave))
	else:
		var e_bg := Color(0.06, 0.24, 0.14, 0.98).lerp(Color(0.18, 0.62, 0.34, 1.0), wave)
		var e_bd := Color("#4ade80").lerp(Color("#ffffff"), wave)
		var e_sh_sz := int(round(lerpf(5.0, 16.0, wave)))
		var e_sh_col := Color(0.29, 0.94, 0.54, lerpf(0.34, 0.90, wave))
		if is_instance_valid(_end_turn_style):
			_end_turn_style.bg_color = e_bg
			_end_turn_style.border_color = e_bd
			_end_turn_style.set_border_width_all(2)
			_end_turn_style.shadow_size = e_sh_sz
			_end_turn_style.shadow_color = e_sh_col
		if is_instance_valid(_end_turn_hover_style):
			_end_turn_hover_style.bg_color = e_bg.lightened(0.14)
			_end_turn_hover_style.border_color = Color("#ffffff")
			_end_turn_hover_style.set_border_width_all(2)
			_end_turn_hover_style.shadow_size = e_sh_sz + 2
			_end_turn_hover_style.shadow_color = e_sh_col
		if is_instance_valid(_end_turn_btn):
			_end_turn_btn.add_theme_color_override("font_color", Color("#bbf7d0").lerp(Color.WHITE, wave))
			_end_turn_btn.add_theme_color_override("font_hover_color", Color.WHITE)
		if is_instance_valid(_advisor_bar_style):
			_advisor_bar_style.bg_color = Color(0.04, 0.15, 0.10, 0.95).lerp(Color(0.11, 0.38, 0.22, 0.99), wave)
			_advisor_bar_style.border_color = e_bd
			_advisor_bar_style.set_border_width_all(2)
			_advisor_bar_style.shadow_size = int(round(lerpf(3.0, 12.0, wave)))
			_advisor_bar_style.shadow_color = Color(0.29, 0.94, 0.54, lerpf(0.28, 0.80, wave))
		var a_bg := Color(0.08, 0.22, 0.15, 0.96).lerp(Color(0.18, 0.52, 0.30, 1.0), wave)
		if is_instance_valid(_advisor_btn_style):
			_advisor_btn_style.bg_color = a_bg
			_advisor_btn_style.border_color = Color("#4ade80").lerp(Color("#bbf7d0"), wave)
		if is_instance_valid(_advisor_btn_hover_style):
			_advisor_btn_hover_style.bg_color = a_bg.lightened(0.14)
			_advisor_btn_hover_style.border_color = Color("#ffffff")
		if is_instance_valid(advisor_btn):
			advisor_btn.add_theme_color_override("font_color", Color("#bbf7d0").lerp(Color.WHITE, wave))

func _refresh_advisor_bar() -> void:
	if not is_instance_valid(advisor_bar) or state.is_empty():
		return
	var hint := WorldState.advisor_hint(state)
	if hint.is_empty():
		advisor_bar.hide()
		_sync_end_turn_pulse_state()
		_apply_end_turn_pulse_visual()
		return
	advisor_btn.text = str(hint.get("text", ""))
	advisor_btn.add_theme_color_override("font_color", Color(str(hint.get("color", "#38bdf8"))))
	advisor_bar.show()
	_sync_end_turn_pulse_state()
	_apply_end_turn_pulse_visual()

func _refresh_warning_banner() -> void:
	if not is_instance_valid(warning_banner) or state.is_empty():
		if is_instance_valid(warning_banner):
			warning_banner.hide()
		return
	var warns: Array = state.get("enemy_warnings", [])
	if warns.is_empty():
		warning_banner.hide()
		return
	var w: Dictionary = warns[0]
	var tname := WorldGrid.sector_name(str(w.get("target_sector", "")))
	var dtxt := str(w.get("dir_label", "前线"))
	if str(w.get("stage", "")) == "engaging":
		warning_btn.text = "🔥 敌军已杀入「%s」！点击聚焦并直接放大迎击！" % tname
	elif bool(w.get("from_shroud", false)):
		warning_btn.text = "🚨 黑幕雷达预警：%s黑幕深处敌军集结，下回合将突袭「%s」！（点击聚焦）" % [dtxt, tname]
	else:
		warning_btn.text = "⚠ 敌情动向：%s敌军正在集结，下回合将进攻「%s」！（点击聚焦）" % [dtxt, tname]
	warning_banner.show()

## 贴近选中战区的悬浮操作条自动定位（严格避让左上战略指令、右上 108 格雷达与底部指挥坞！）
func _reposition_floating_sector_bar() -> void:
	if not is_instance_valid(sector_action_bar) or not is_instance_valid(world_canvas) or state.is_empty():
		return
	var vp := get_viewport_rect().size
	if vp.x < 320.0 or vp.y < 240.0:
		return
	var anchor: Vector2 = world_canvas.sector_screen_pos(selected_sector_id)
	var min_sz := sector_action_bar.get_combined_minimum_size()
	var bw := maxf(420.0, min_sz.x)
	var bh := maxf(60.0, min_sz.y)
	var px := clampf(anchor.x - bw * 0.5, 208.0, maxf(208.0, vp.x - bw - 232.0))
	var py := anchor.y + 38.0
	if py + bh > vp.y - 166.0:
		py = anchor.y - bh - 44.0
	py = clampf(py, 94.0, maxf(94.0, vp.y - bh - 166.0))
	sector_action_bar.position = Vector2(px, py)
	sector_action_bar.size = Vector2(bw, bh)

## 刷新三大紧凑全屏 HUD（彻底告别右侧大块！左上超武卡 + 中央悬浮战区快捷条 + 底部全宽编队与兵种卡指挥坞）
func _rebuild_side_panel() -> void:
	if not is_instance_valid(side_host) or state.is_empty():
		return
	_clear(side_host)
	if is_instance_valid(powers_host): _clear(powers_host)
	if is_instance_valid(sector_action_host): _clear(sector_action_host)

	var sdef := WorldGrid.sector(selected_sector_id)
	var sec: Dictionary = state.get("sectors", {}).get(selected_sector_id, {})
	var explored := bool(sec.get("explored", false))
	var liberated := bool(sec.get("liberated", false))
	var owner := str(sec.get("owner", "enemy"))
	var is_hot := _hot_sectors.has(selected_sector_id)
	var cur_en := int(state.get("command_energy", 0))
	var max_en := int(state.get("command_energy_max", 4)) + int(WorldState.commander_rank_info(state).get("energy_bonus", 0))
	var local_armies := WorldState.armies_in_sector(state, selected_sector_id)
	var active_army := _active_split_army()
	var breakdown := WorldState.army_unit_breakdown(active_army) if not active_army.is_empty() else []
	var total_local := (active_army.get("units", []) as Array).size() if not active_army.is_empty() else 0
	var mv_left_a := int(active_army.get("moves_left", 0)) if not active_army.is_empty() else 0
	var splits_left := WorldState.splits_remaining(state)
	var splits_max := WorldState.max_splits_per_turn(state)

	# ========== A) 左上角紧凑浮卡「战略指令 ⚡ X/Y」（复刻原版左上超武卡！） ==========
	if is_instance_valid(powers_host):
		powers_host.add_child(UiKit.make_label("战略指令 ⚡ %d/%d" % [cur_en, max_en], 12, Color("#38bdf8")))

		var scout_btn := UiKit.make_button("📡 卫星扫图 (%d⚡)" % WorldState.SCOUT_ENERGY_COST, 11)
		scout_btn.name = "GrandScoutBtn"
		scout_btn.add_theme_color_override("font_color", Color("#fde047") if world_canvas.scout_mode else Color("#38bdf8"))
		scout_btn.pressed.connect(func():
			if not explored:
				_on_scout_clicked(selected_sector_id)
			else:
				world_canvas.scout_mode = not world_canvas.scout_mode
				if world_canvas.scout_mode:
					world_canvas.chrono_mode = false
					world_canvas.split_target_mode = false
					_show_notice("📡 请点击任意未探索迷雾战区扫描（耗 %d⚡，右键取消）" % WorldState.SCOUT_ENERGY_COST)
				world_canvas.queue_redraw()
				_rebuild_side_panel())
		powers_host.add_child(scout_btn)

		var orb_btn := UiKit.make_button("☄ 轨道轰炸 (%d⚡)" % WorldState.ORBITAL_ENERGY_COST, 11)
		orb_btn.name = "GrandOrbitalBtn"
		orb_btn.disabled = (not explored) or liberated or cur_en < WorldState.ORBITAL_ENERGY_COST
		orb_btn.add_theme_color_override("font_color", Color("#f87171") if not orb_btn.disabled else Color("#64748b"))
		orb_btn.pressed.connect(func():
			var r := WorldState.orbital_strike_sector(state, selected_sector_id)
			if bool(r.get("ok", false)):
				Ra2Sfx.play("PrismTowerAttack", Vector2.INF)
				world_canvas.play_orbital_strike_fx(selected_sector_id)
				_show_notice(str(r.get("message", "")))
				_rebuild_ui()
			else:
				_show_notice(str(r.get("reason", "")), true))
		powers_host.add_child(orb_btn)

		var has_sel_army := not WorldState.find_army(state, selected_army_id).is_empty()
		var chrono_btn := UiKit.make_button("🌀 超时空跃迁 (%d⚡)" % WorldState.CHRONO_ENERGY_COST, 11)
		chrono_btn.name = "GrandChronoWarpBtn"
		chrono_btn.disabled = (not has_sel_army) or cur_en < WorldState.CHRONO_ENERGY_COST
		chrono_btn.add_theme_color_override("font_color", Color("#fde047") if world_canvas.chrono_mode else (Color("#22d3ee") if not chrono_btn.disabled else Color("#64748b")))
		chrono_btn.tooltip_text = "消耗 %d⚡ 将当前选中编队跨 108 格瞬移至任意已侦察战区（快捷键 3）" % WorldState.CHRONO_ENERGY_COST
		chrono_btn.pressed.connect(func():
			world_canvas.chrono_mode = not world_canvas.chrono_mode
			if world_canvas.chrono_mode:
				world_canvas.scout_mode = false
				world_canvas.split_target_mode = false
				_show_notice("🌀 请点击任意已侦察战区发动超时空战略跃迁（耗 %d⚡，右键 / Esc 取消）！" % WorldState.CHRONO_ENERGY_COST)
			world_canvas.queue_redraw()
			_rebuild_side_panel())
		powers_host.add_child(chrono_btn)

		var is_sov_sw := str(state.get("country", "")) == WorldGrid.FACTION_SOVIET
		var sw_label := ("☢ 战术核弹 (%d⚡)" if is_sov_sw else "⚡ 闪电风暴 (%d⚡)") % WorldState.SUPERWEAPON_ENERGY_COST
		var sw_btn := UiKit.make_button(sw_label, 11)
		sw_btn.name = "GrandSuperweaponBtn"
		sw_btn.disabled = (not explored) or liberated or cur_en < WorldState.SUPERWEAPON_ENERGY_COST
		sw_btn.add_theme_color_override("font_color", (Color("#fb923c") if is_sov_sw else Color("#c084fc")) if not sw_btn.disabled else Color("#64748b"))
		sw_btn.tooltip_text = "阵营终极超武：将敌区守军直削至 35% 残血，并直接粉碎该区下回合突袭集结（快捷键 4）！"
		sw_btn.pressed.connect(_on_superweapon_pressed)
		powers_host.add_child(sw_btn)

		var mcv_chk := WorldState.can_airdrop_mcv(state, selected_sector_id)
		var mcv_en := int(mcv_chk.get("energy_cost", WorldState.airdrop_mcv_energy_cost()))
		var mcv_cd := int(mcv_chk.get("cd", WorldState.airdrop_mcv_cd(state)))
		var mcv_lbl := ("✈ 空降MCV (CD %d回)" % mcv_cd) if mcv_cd > 0 else ("✈ 空降MCV (%d⚡)" % mcv_en)
		var mcv_btn := UiKit.make_button(mcv_lbl, 11)
		mcv_btn.name = "GrandAirdropMcvBtn"
		mcv_btn.disabled = not bool(mcv_chk.get("ok", false))
		mcv_btn.add_theme_color_override("font_color", Color("#fde047") if not mcv_btn.disabled else (Color("#f59e0b") if mcv_cd > 0 else Color("#64748b")))
		mcv_btn.tooltip_text = str(mcv_chk.get("reason", "消耗 %d⚡ 向己方/争夺底盘战略空降 1 辆 MCV（冷却 %d 回合），放大进图即可展开！" % [mcv_en, WorldState.AIRDROP_MCV_COOLDOWN]))
		mcv_btn.pressed.connect(func():
			var r := WorldState.airdrop_mcv_to_sector(state, selected_sector_id)
			if bool(r.get("ok", false)):
				_show_notice(str(r.get("message", "")))
				_rebuild_ui()
			else:
				_show_notice(str(r.get("reason", "")), true))
		powers_host.add_child(mcv_btn)

		var reinf_chk := WorldState.can_quick_reinforce(state, selected_army_id)
		var reinf_en := int(reinf_chk.get("energy_cost", WorldState.REINFORCE_ENERGY_COST))
		var reinf_cd := int(reinf_chk.get("cd", WorldState.reinforce_cd(state)))
		var reinf_lbl := ("🛡 增援3坦 (CD %d回)" % reinf_cd) if reinf_cd > 0 else ("🛡 增援3坦 (%d⚡)" % reinf_en)
		var reinf_btn := UiKit.make_button(reinf_lbl, 11)
		reinf_btn.name = "GrandQuickReinforceBtn"
		reinf_btn.disabled = not bool(reinf_chk.get("ok", false))
		reinf_btn.add_theme_color_override("font_color", Color("#38bdf8") if not reinf_btn.disabled else (Color("#f59e0b") if reinf_cd > 0 else Color("#64748b")))
		reinf_btn.tooltip_text = str(reinf_chk.get("reason", "消耗 %d⚡ 在基地/车厂覆盖范围内向选中编队战略增援 3 辆主力坦克（冷却 %d 回合）！" % [reinf_en, WorldState.REINFORCE_COOLDOWN]))
		reinf_btn.pressed.connect(func():
			var r := WorldState.quick_reinforce_army(state, selected_army_id)
			if bool(r.get("ok", false)):
				var a_sid := str(r.get("sector_id", ""))
				if _hot_sectors.has(a_sid) and not bool(state.get("sectors", {}).get(a_sid, {}).get("has_snapshot", false)):
					WorldState.queue_sector_arrivals(state, a_sid, r.get("units", []), true)
				Ra2Sfx.play("UnitReady", Vector2.INF)
				_show_notice(str(r.get("message", "")))
				_rebuild_ui()
			else:
				_show_notice(str(r.get("reason", "")), true))
		powers_host.add_child(reinf_btn)

	# ========== B) 地图中央动态贴合选中战区的「悬浮操作快捷条」（精简两行不挡沙盘；范围补兵已迁至底栏分页签与战场内建造） ==========
	var enter_chk := WorldState.can_enter_sector(state, selected_sector_id)
	var can_enter := bool(enter_chk.get("ok", false))
	var cov := WorldState.sector_production_coverage(state, selected_sector_id)
	var can_rec := bool(cov.get("can_recruit", false))
	if is_instance_valid(sector_action_host):
		var title_txt := "未知迷雾战区" if not explored else "%s [%s]" % [str(sdef.name), WorldGrid.mode_badge(str(sdef.mode))]
		var info_row := HBoxContainer.new()
		info_row.add_theme_constant_override("separation", 5)
		info_row.alignment = BoxContainer.ALIGNMENT_BEGIN
		sector_action_host.add_child(info_row)

		var cov_entries: Array[Dictionary] = []
		var cov_tips: Array[String] = []
		var left_str := title_txt
		var right_str := ""
		if explored:
			var st_str := "★已解放" if (liberated and owner == "ally") else ("⚔激战中" if owner == "contested" else "敌军盘踞")
			var syn_links := WorldState.sector_synergy_links(state, selected_sector_id)
			var syn_str := " · 🔗补给链+%d%%" % (syn_links * 10) if (liberated and owner == "ally" and syn_links > 0) else ""
			var asset_txt := WorldState.sector_assets_compact_text(state, selected_sector_id)
			var asset_str := " · 🏗%s" % asset_txt if not asset_txt.is_empty() else ""
			left_str = "%s · %s%s%s" % [title_txt, st_str, syn_str, asset_str]

			if bool(cov.get("in_base", false)):
				var bh := int(cov.base_hops)
				var bm := int(cov.base_max)
				var btxt := "基地本区(覆%d格)" % bm if bh == 0 else "基地距%d格(覆%d格)" % [bh, bm]
				cov_entries.append({"kind": "base", "text": btxt, "hops": bh, "max": bm})
				cov_tips.append("建造厂：距最近建造厂 %d 格 / 覆盖上限 %d 格" % [bh, bm])
			if bool(cov.get("in_barracks", false)):
				var rh := int(cov.bar_hops)
				var rm := int(cov.bar_max)
				var rtxt := "兵营本区(覆%d格)" % rm if rh == 0 else "兵营距%d格(覆%d格)" % [rh, rm]
				cov_entries.append({"kind": "barracks", "text": rtxt, "hops": rh, "max": rm})
				cov_tips.append("兵营：距最近兵营 %d 格 / 覆盖上限 %d 格" % [rh, rm])
			if bool(cov.get("in_war_factory", false)):
				var wh := int(cov.wf_hops)
				var wm := int(cov.wf_max)
				var wtxt := "车厂本区(覆%d格)" % wm if wh == 0 else "车厂距%d格(覆%d格)" % [wh, wm]
				cov_entries.append({"kind": "war_factory", "text": wtxt, "hops": wh, "max": wm})
				cov_tips.append("战车厂：距最近战车厂 %d 格 / 覆盖上限 %d 格" % [wh, wm])

			var g_tags: Array[String] = []
			if bool(cov.get("has_radar", false)): g_tags.append("雷达")
			if bool(cov.get("has_tech_lab", false)): g_tags.append("高科")
			if bool(cov.get("has_clone_discount", false)): g_tags.append("复制75折")
			if bool(cov.get("has_indp_discount", false)): g_tags.append("工业75折")
			var gtech_str := "🌐全局科技:%s" % "/".join(g_tags) if not g_tags.is_empty() else ""
			var hot_str := "🔥热驻留(秒进)" if is_hot else ("⚡已预载" if _preloaded_sectors.has(selected_sector_id) else "")
			var ai_txt := str(sec.get("ai_behavior_label", ""))
			var ai_str := "敌AI:%s" % ai_txt if (not liberated and not ai_txt.is_empty()) else ""
			var r_parts: Array[String] = []
			for rp: String in [gtech_str, hot_str, ai_str]:
				if not rp.is_empty():
					r_parts.append(rp)
			right_str = " · ".join(r_parts)

		var info_lbl := UiKit.make_label(left_str, 11, Color("#e0f2fe") if explored else Color("#94a3b8"))
		info_lbl.name = "GrandSectorInfoLabel"
		if explored:
			info_lbl.mouse_filter = Control.MOUSE_FILTER_STOP
			var mcaps := WorldState.sector_mining_caps(state, selected_sector_id)
			var massets := WorldState.sector_ally_assets(state, selected_sector_id)
			var cur_inc := int(WorldState.sector_income_breakdown(state).get(selected_sector_id, 0))
			var tip_parts: Array[String] = [
				"%s [%s] · 底矿 $%d/回 · 计息上限：矿场 %d/%d 座 · 采矿车 %d/%d 辆" % [
					str(sdef.name), str(mcaps.tier_label), int(mcaps.base_income),
					int(massets.refineries), int(mcaps.max_refineries),
					int(massets.harvesters), int(mcaps.max_harvesters)
				],
				"  · 回合产矿：%s / 满产上限 +$%d/回（超出上限的矿场/矿车不计入回合产矿）" % [
					("+$%d/回" % cur_inc) if cur_inc > 0 else "未解放暂不产矿", int(mcaps.max_sector_income)
				]
			]
			if not cov_tips.is_empty():
				tip_parts.append("生产覆盖（点击右侧按钮可在大地图点亮白框范围）：")
				for ct: String in cov_tips:
					tip_parts.append("  · " + ct)
			info_lbl.tooltip_text = "\n".join(tip_parts)
		info_row.add_child(info_lbl)

		var shown_active_kind := false
		for ce: Dictionary in cov_entries:
			var ckind := str(ce.kind)
			var is_on := _coverage_overlay_kind == ckind
			if is_on:
				shown_active_kind = true
			var cbtn := Button.new()
			cbtn.name = "GrandCovToggleBtn_" + ckind
			cbtn.text = ("⬜ " if is_on else "🏭 ") + str(ce.text)
			cbtn.focus_mode = Control.FOCUS_NONE
			cbtn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
			cbtn.custom_minimum_size = Vector2(0, 20)
			cbtn.add_theme_font_size_override("font_size", 10)
			var st_norm := UiKit.panel_style(
				Color(0.22, 0.34, 0.48, 0.96) if is_on else Color(0.06, 0.14, 0.24, 0.92),
				Color("#ffffff") if is_on else Color(0.49, 0.83, 0.99, 0.65),
				4, 2 if is_on else 1, 6
			)
			st_norm.content_margin_top = 1
			st_norm.content_margin_bottom = 1
			var st_hov := UiKit.panel_style(
				Color(0.28, 0.42, 0.58, 0.98) if is_on else Color(0.12, 0.24, 0.38, 0.96),
				Color("#ffffff"),
				4, 2, 6
			)
			st_hov.content_margin_top = 1
			st_hov.content_margin_bottom = 1
			cbtn.add_theme_stylebox_override("normal", st_norm)
			cbtn.add_theme_stylebox_override("hover", st_hov)
			cbtn.add_theme_stylebox_override("pressed", st_hov)
			cbtn.add_theme_color_override("font_color", Color("#ffffff") if is_on else Color("#bae6fd"))
			cbtn.add_theme_color_override("font_hover_color", Color("#ffffff"))
			var ov_prev := WorldState.producer_coverage_overlay(state, ckind)
			var cov_cnt := (ov_prev.get("sectors", {}) as Dictionary).size()
			var cov_extra := "；基地覆盖内战区初始地附带建造空间，可直接远程建建筑/防御（各图电力独立）" if ckind == "base" else ""
			cbtn.tooltip_text = "%s · 点击%s全图白框覆盖范围（已覆盖 %d 块已探战区，最大 %d 格%s）" % [
				str(ce.text), "关闭" if is_on else "显示", cov_cnt, int(ce.max), cov_extra
			]
			var cap_kind := ckind
			cbtn.pressed.connect(func(): _toggle_coverage_overlay(cap_kind))
			info_row.add_child(cbtn)

		if not _coverage_overlay_kind.is_empty() and not shown_active_kind:
			var cls_cov := Button.new()
			cls_cov.name = "GrandCovCloseBtn"
			cls_cov.text = "⬜ 关闭范围白框"
			cls_cov.focus_mode = Control.FOCUS_NONE
			cls_cov.custom_minimum_size = Vector2(0, 20)
			cls_cov.add_theme_font_size_override("font_size", 10)
			var st_c := UiKit.panel_style(Color(0.22, 0.34, 0.48, 0.96), Color("#ffffff"), 4, 2, 6)
			st_c.content_margin_top = 1
			st_c.content_margin_bottom = 1
			cls_cov.add_theme_stylebox_override("normal", st_c)
			cls_cov.add_theme_stylebox_override("hover", st_c)
			cls_cov.add_theme_color_override("font_color", Color("#ffffff"))
			cls_cov.pressed.connect(func(): _toggle_coverage_overlay(""))
			info_row.add_child(cls_cov)

		if not right_str.is_empty():
			info_row.add_child(UiKit.make_label(" · " + right_str, 11, Color("#93c5fd")))

		var bar_btns := HBoxContainer.new()
		bar_btns.add_theme_constant_override("separation", 5)
		sector_action_host.add_child(bar_btns)

		var enter_lbl := "🔍 进入原地图" if can_enter else ("📡 仅侦察·先派兵" if explored else "🔒 未侦察")
		var enter_btn := UiKit.make_button(enter_lbl, 11)
		enter_btn.name = "GrandEnterSectorBtn"
		enter_btn.disabled = not can_enter
		enter_btn.tooltip_text = "放平切入真实原版红警战区（共享全图全局科技，覆盖范围内进图也可直接造兵）" if can_enter else str(enter_chk.get("reason", ""))
		enter_btn.add_theme_color_override("font_color", Color("#4ade80") if can_enter else Color("#64748b"))
		enter_btn.pressed.connect(func(): enter_sector(selected_sector_id))
		bar_btns.add_child(enter_btn)

		var mc_here := WorldState.map_card_at(state, selected_sector_id)
		if explored and not mc_here.is_empty():
			var can_open_card := (not local_armies.is_empty()) or (liberated and owner == "ally")
			var mk := str(mc_here.get("kind", ""))
			var c_lbl := ("⭐ 招募英雄" if mk == "hero_recruit" else ("✨ 抽Buff牌" if mk == "buff_card" else "🃏 翻事件牌")) if can_open_card else ("🔒 派兵触发:" + str(mc_here.get("title", "事件")))
			var c_btn := UiKit.make_button(c_lbl, 11)
			c_btn.name = "GrandTriggerMapCardBtn"
			c_btn.disabled = not can_open_card
			var c_col := Color("#fde047") if mk == "hero_recruit" else (Color("#c084fc") if mk == "buff_card" else Color("#38bdf8"))
			c_btn.add_theme_color_override("font_color", c_col if can_open_card else Color("#64748b"))
			c_btn.pressed.connect(func():
				var aid_t := str(local_armies[0].id) if not local_armies.is_empty() else selected_army_id
				WorldState.trigger_map_card_at(state, selected_sector_id, aid_t)
				_rebuild_ui())
			bar_btns.add_child(c_btn)

		var blitz_prev := WorldState.preview_blitz_raid(state, selected_sector_id)
		if bool(blitz_prev.get("ok", false)):
			var win_pct := int(blitz_prev.get("win_chance", 50))
			var exp_win := bool(blitz_prev.get("expected_win", false))
			var blitz_btn := UiKit.make_button("⚔ 闪电突袭(%d%%)" % win_pct, 11)
			blitz_btn.name = "GrandBlitzRaidBtn"
			blitz_btn.add_theme_color_override("font_color", Color("#4ade80") if exp_win else Color("#fb923c"))
			blitz_btn.tooltip_text = "大世界快攻（我 %d vs 敌 %d · 快捷键 Space）" % [int(blitz_prev.ally_power), int(blitz_prev.enemy_power)]
			blitz_btn.pressed.connect(_on_blitz_raid_pressed)
			bar_btns.add_child(blitz_btn)

		var half_lbl := "✂ 对半分流(%d/%d)" % [splits_left, splits_max] if splits_left > 0 else "分流已达上限(0/%d)" % splits_max
		if splits_left > 0 and mv_left_a <= 0 and total_local >= 2:
			half_lbl = "行动力用尽"
		var half_btn := UiKit.make_button(half_lbl, 11)
		half_btn.name = "GrandSplitHalfBtn"
		half_btn.disabled = total_local < 2 or mv_left_a <= 0 or splits_left <= 0
		half_btn.tooltip_text = "本回合剩余分流次数：%d/%d（结束回合恢复；准将/元帅军衔提升上限）" % [splits_left, splits_max]
		half_btn.add_theme_color_override("font_color", Color("#7dd3fc") if not half_btn.disabled else Color("#64748b"))
		half_btn.pressed.connect(func(): _do_split_army(true))
		bar_btns.add_child(half_btn)

		var chosen_sum := 0
		for br2: Dictionary in breakdown:
			chosen_sum += clampi(int(_split_counts.get(str(br2.id), 0)), 0, int(br2.count))
		var custom_lbl := "✂ 拆出%d兵出击" % chosen_sum if chosen_sum > 0 else "✂ 选兵分流"
		var go_split := UiKit.make_button(custom_lbl, 11)
		go_split.name = "GrandSplitCustomBtn"
		go_split.disabled = total_local < 2 or mv_left_a <= 0 or splits_left <= 0 or chosen_sum <= 0 or chosen_sum >= total_local
		go_split.tooltip_text = "先在底部兵种卡片点 + 选好分流数量，再点此拆兵出击！"
		go_split.add_theme_color_override("font_color", Color("#fde047") if not go_split.disabled else Color("#64748b"))
		go_split.pressed.connect(func(): _do_split_army(false))
		bar_btns.add_child(go_split)

		if local_armies.size() >= 2:
			var mg_btn := UiKit.make_button("🔗 合编", 11)
			mg_btn.name = "GrandMergeArmiesBtn"
			mg_btn.add_theme_color_override("font_color", Color("#4ade80"))
			mg_btn.pressed.connect(func():
				var mr := WorldState.merge_armies_in_sector(state, selected_sector_id)
				if bool(mr.get("ok", false)):
					selected_army_id = str(mr.get("main_army_id", selected_army_id))
					_split_counts.clear()
					_show_notice(str(mr.get("message", "")))
					_rebuild_ui()
				else:
					_show_notice(str(mr.get("reason", "")), true))
			bar_btns.add_child(mg_btn)

	# ========== C) 底部全宽紧凑指挥坞（左：机动编队卡 · 中：战区迷你小图 + 分页签「驻军分流 / 步兵建造 / 载具建造」 · 右：结束回合大钮） ==========
	# C1) 左侧：全战区机动编队卡片 + 下一可动(Tab)
	var roster_col := VBoxContainer.new()
	roster_col.custom_minimum_size = Vector2(274, 0)
	roster_col.add_theme_constant_override("separation", 4)
	side_host.add_child(roster_col)

	var ready_cnt := 0
	for a0: Dictionary in state.get("armies", []):
		if not (a0.get("units", []) as Array).is_empty() and int(a0.get("moves_left", 0)) > 0:
			ready_cnt += 1
	var r_head := HBoxContainer.new()
	r_head.add_theme_constant_override("separation", 6)
	roster_col.add_child(r_head)
	var r_lbl := UiKit.make_label("战区部队 (%d支可动)" % ready_cnt, 11, Color("#93c5fd"))
	r_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	r_head.add_child(r_lbl)
	var tab_btn := UiKit.make_button("下一可动 (Tab)", 10)
	tab_btn.name = "GrandNextArmyBtn"
	tab_btn.add_theme_color_override("font_color", Color("#fde047"))
	tab_btn.pressed.connect(_focus_next_ready_army)
	r_head.add_child(tab_btn)

	var r_scroll := ScrollContainer.new()
	r_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	r_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	roster_col.add_child(r_scroll)
	var r_hb := HBoxContainer.new()
	r_hb.add_theme_constant_override("separation", 6)
	r_scroll.add_child(r_hb)

	for a: Dictionary in state.get("armies", []):
		var u_arr: Array = a.get("units", [])
		if u_arr.is_empty():
			continue
		var aid := str(a.id)
		var is_cur := aid == selected_army_id
		var mv := int(a.get("moves_left", 0))
		var card := UiKit.make_panel(
			Color(0.06, 0.16, 0.26, 0.96) if is_cur else Color(0.04, 0.09, 0.16, 0.92),
			Color("#fde047") if is_cur else (Color("#4ade80") if mv > 0 else Color("#334155")),
			6, 1, 5
		)
		card.custom_minimum_size = Vector2(96, 72)
		r_hb.add_child(card)
		var cvb := VBoxContainer.new()
		cvb.add_theme_constant_override("separation", 2)
		card.add_child(cvb)
		var top_r := HBoxContainer.new()
		top_r.add_theme_constant_override("separation", 4)
		cvb.add_child(top_r)
		var lead_tex: Texture2D = world_canvas.cameo_for(WorldState.army_lead_unit_id(a))
		if lead_tex != null:
			var tr := TextureRect.new()
			tr.texture = lead_tex
			tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			tr.custom_minimum_size = Vector2(28, 22)
			top_r.add_child(tr)
		var nm_btn := UiKit.make_button("%s(%d)" % [str(a.get("short", "主力")), u_arr.size()], 10)
		nm_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		nm_btn.add_theme_color_override("font_color", Color("#fde047") if is_cur else Color("#e2e8f0"))
		var cap_aid := aid
		var cap_sid := str(a.get("sector_id", selected_sector_id))
		nm_btn.pressed.connect(func():
			selected_army_id = cap_aid
			selected_sector_id = cap_sid
			_split_counts.clear()
			world_canvas.focus_sector(cap_sid, maxf(0.86, world_canvas.cam_zoom))
			_rebuild_ui())
		top_r.add_child(nm_btn)
		cvb.add_child(UiKit.make_label("%s · 可动%d格" % [WorldGrid.sector_name(cap_sid).left(4), mv], 9, Color("#4ade80") if mv > 0 else Color("#64748b")))

	# C2) 中区（弹性填满）：迷你 4×3 交互战区小图 + 选中编队红警兵种 Cameo 横排卡片带（点 +/- 直接选分流！）
	var mid_box := UiKit.make_panel(Color(0.036, 0.082, 0.145, 0.94), Color("#fde047") if (total_local >= 2 and mv_left_a > 0 and splits_left > 0) else Color("#243b55"), 6, 1, 6)
	mid_box.name = "GrandSplitPanel"
	mid_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	side_host.add_child(mid_box)
	var mid_hb := HBoxContainer.new()
	mid_hb.add_theme_constant_override("separation", 8)
	mid_box.add_child(mid_hb)

	# 精致迷你 4×3 战区缩略图（仅占 136×90，不占地又能直接点击己方格预选分流！）
	sector_minimap = MiniMapScript.new()
	sector_minimap.name = "GrandSectorMiniMap"
	sector_minimap.custom_minimum_size = Vector2(136, 90)
	sector_minimap.setup(world_canvas, state, selected_sector_id)
	sector_minimap.ally_cell_clicked.connect(_on_minimap_ally_cell_clicked)
	mid_hb.add_child(sector_minimap)

	var unit_col := VBoxContainer.new()
	unit_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	unit_col.add_theme_constant_override("separation", 3)
	mid_hb.add_child(unit_col)

	var rcat_dock: Array = WorldState.recruit_catalog_for_sector(state, selected_sector_id) if explored else []
	var inf_ready_cnt := 0
	var veh_ready_cnt := 0
	for re0: Dictionary in rcat_dock:
		if bool(re0.get("ok", false)):
			if str(re0.get("cat", "")) == "infantry":
				inf_ready_cnt += 1
			else:
				veh_ready_cnt += 1

	var tab_hdr := HBoxContainer.new()
	tab_hdr.name = "GrandDockTabs"
	tab_hdr.add_theme_constant_override("separation", 5)
	unit_col.add_child(tab_hdr)

	var dock_tabs := [
		{
			"id": "army",
			"label": ("📋 驻军分流(%d)" % total_local) if total_local > 0 else "📋 驻军分流",
			"accent": Color("#fde047"),
			"idle_col": Color("#cbd5e1"),
			"tip": "查看选中战区驻守编队的兵种明细，并通过 +/- 拆兵分流"
		},
		{
			"id": "infantry",
			"label": ("🪖 步兵建造(%d)" % inf_ready_cnt) if inf_ready_cnt > 0 else "🪖 步兵建造",
			"accent": Color("#4ade80"),
			"idle_col": Color("#7dd3fc") if (explored and can_rec) else Color("#94a3b8"),
			"tip": "在当前战区覆盖范围内直接花军费训练步兵（也可点击「进入原地图」在战区内建造）"
		},
		{
			"id": "vehicle",
			"label": ("🛡 载具建造(%d)" % veh_ready_cnt) if veh_ready_cnt > 0 else "🛡 载具建造",
			"accent": Color("#38bdf8"),
			"idle_col": Color("#7dd3fc") if (explored and can_rec) else Color("#94a3b8"),
			"tip": "在当前战区覆盖范围内直接花军费生产装甲载具（也可点击「进入原地图」在战区内建造）"
		}
	]
	for tdef: Dictionary in dock_tabs:
		var tid := str(tdef.id)
		var is_active_tab := _bottom_dock_tab == tid
		var t_accent: Color = tdef.accent
		var tbtn := Button.new()
		tbtn.name = "GrandDockTab_%s" % tid
		tbtn.text = str(tdef.label)
		tbtn.focus_mode = Control.FOCUS_NONE
		tbtn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		tbtn.custom_minimum_size = Vector2(0, 22)
		tbtn.add_theme_font_size_override("font_size", 10)
		var st_t_norm := UiKit.panel_style(
			Color(0.11, 0.22, 0.34, 0.98) if is_active_tab else Color(0.05, 0.10, 0.17, 0.90),
			t_accent if is_active_tab else Color(0.24, 0.36, 0.50, 0.72),
			4, 2 if is_active_tab else 1, 7
		)
		st_t_norm.content_margin_top = 1
		st_t_norm.content_margin_bottom = 1
		var st_t_hov := UiKit.panel_style(
			Color(0.15, 0.28, 0.42, 0.98),
			t_accent,
			4, 2 if is_active_tab else 1, 7
		)
		st_t_hov.content_margin_top = 1
		st_t_hov.content_margin_bottom = 1
		tbtn.add_theme_stylebox_override("normal", st_t_norm)
		tbtn.add_theme_stylebox_override("hover", st_t_hov)
		tbtn.add_theme_stylebox_override("pressed", st_t_hov)
		tbtn.add_theme_color_override("font_color", t_accent if is_active_tab else (tdef.idle_col as Color))
		tbtn.add_theme_color_override("font_hover_color", Color("#ffffff"))
		tbtn.tooltip_text = str(tdef.tip)
		var cap_tid := tid
		tbtn.pressed.connect(func(): set_bottom_dock_tab(cap_tid))
		tab_hdr.add_child(tbtn)

	var hdr_txt := ""
	var hdr_col := Color("#94a3b8")
	if _bottom_dock_tab == "army":
		hdr_txt = "当前战区无驻守机动编队 · 本轮分流余 %d/%d 次" % [splits_left, splits_max]
		if not active_army.is_empty():
			hdr_txt = "%s · 驻地：%s（%d单位 · 分流余 %d/%d 次 · 点 +/- 选分流）" % [
				str(active_army.get("name", "主力")), WorldGrid.sector_name(selected_sector_id), total_local, splits_left, splits_max
			]
		hdr_col = Color("#fde047") if splits_left > 0 else Color("#94a3b8")
	else:
		var sname_dock := WorldGrid.sector_name(selected_sector_id)
		var cur_funds_dock := int(state.get("funds", 0))
		if not explored:
			hdr_txt = "未侦察战区 · 先卫星扫图或派兵开雾后建造"
			hdr_col = Color("#94a3b8")
		elif can_rec:
			var cov_bits: Array[String] = []
			if bool(cov.get("in_base", false)):
				cov_bits.append("基地%d跳" % int(cov.base_hops))
			if _bottom_dock_tab == "infantry" and bool(cov.get("in_barracks", false)):
				cov_bits.append("兵营%d跳" % int(cov.bar_hops))
			elif _bottom_dock_tab == "vehicle" and bool(cov.get("in_war_factory", false)):
				cov_bits.append("车厂%d跳" % int(cov.wf_hops))
			hdr_txt = "目标：%s · 军费 $%d · %s（点击即刻出兵，或进原地图内建造）" % [
				sname_dock, cur_funds_dock, (" / ".join(cov_bits) if not cov_bits.is_empty() else "覆盖区内")
			]
			hdr_col = Color("#86efac")
		elif bool(cov.get("target_eligible", false)):
			hdr_txt = "目标：%s · 超出生产覆盖（基地≤%d跳 · 兵营/车厂≤%d跳）" % [sname_dock, int(cov.base_max), int(cov.wf_max)]
			hdr_col = Color("#fbbf24")
		else:
			hdr_txt = "目标：%s · 需先派兵进驻或解放后方可范围补兵" % sname_dock
			hdr_col = Color("#94a3b8")
	var hdr_lbl := UiKit.make_label(hdr_txt, 10, hdr_col)
	hdr_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hdr_lbl.clip_text = true
	tab_hdr.add_child(hdr_lbl)

	var u_scroll := ScrollContainer.new()
	u_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	u_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	u_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	unit_col.add_child(u_scroll)
	var u_hb := HBoxContainer.new()
	u_hb.add_theme_constant_override("separation", 6)
	u_scroll.add_child(u_hb)

	if _bottom_dock_tab == "army":
		if breakdown.is_empty():
			u_hb.add_child(UiKit.make_label("选择我方机动编队即可在此一览全部兵种与一键分流；或切至「步兵建造 / 载具建造」页签直接补兵。", 11, Color("#64748b")))
		else:
			for br: Dictionary in breakdown:
				var uid := str(br.id)
				var cnt := int(br.count)
				var cur_sp := clampi(int(_split_counts.get(uid, 0)), 0, cnt)
				var ucard := UiKit.make_panel(
					Color(0.08, 0.16, 0.25, 0.96) if cur_sp > 0 else Color(0.045, 0.10, 0.17, 0.92),
					Color("#fde047") if cur_sp > 0 else Color("#334155"),
					5, 1, 4
				)
				ucard.custom_minimum_size = Vector2(96, 68)
				u_hb.add_child(ucard)
				var uvb := VBoxContainer.new()
				uvb.add_theme_constant_override("separation", 2)
				ucard.add_child(uvb)
				var top_u := HBoxContainer.new()
				top_u.add_theme_constant_override("separation", 4)
				uvb.add_child(top_u)
				var ctex: Texture2D = world_canvas.cameo_for(uid)
				if ctex != null:
					var tr := TextureRect.new()
					tr.texture = ctex
					tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
					tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
					tr.custom_minimum_size = Vector2(36, 26)
					top_u.add_child(tr)
				var ul := UiKit.make_label("%s\n×%d" % [LegacyMap.unit_name(uid).left(4), cnt], 10, Color("#e2e8f0"))
				ul.size_flags_horizontal = Control.SIZE_EXPAND_FILL
				top_u.add_child(ul)

				var adj := HBoxContainer.new()
				adj.add_theme_constant_override("separation", 3)
				uvb.add_child(adj)
				var cap_u := uid
				var cap_c := cnt
				var mb := UiKit.make_button("-", 10)
				mb.custom_minimum_size = Vector2(22, 20)
				mb.pressed.connect(func():
					_split_counts[cap_u] = maxi(0, int(_split_counts.get(cap_u, 0)) - 1)
					_rebuild_side_panel())
				adj.add_child(mb)
				var sp_lbl := UiKit.make_label("分%d" % cur_sp, 10, Color("#fde047") if cur_sp > 0 else Color("#64748b"))
				sp_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
				sp_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
				adj.add_child(sp_lbl)
				var pb := UiKit.make_button("+", 10)
				pb.custom_minimum_size = Vector2(22, 20)
				pb.pressed.connect(func():
					_split_counts[cap_u] = mini(cap_c, int(_split_counts.get(cap_u, 0)) + 1)
					_rebuild_side_panel())
				adj.add_child(pb)
	else:
		u_hb.name = "GrandRecruitBar"
		if explored and can_rec:
			for entry: Dictionary in rcat_dock:
				if str(entry.get("cat", "")) != _bottom_dock_tab:
					continue
				var r_uid := str(entry.id)
				var r_ok := bool(entry.ok)
				var r_cost := int(entry.cost)
				var r_reason := str(entry.reason)
				var r_locked := (not r_ok) and (not r_reason.begins_with("军费不足"))
				var r_card := UiKit.make_panel(
					Color(0.055, 0.135, 0.215, 0.96) if r_ok else (Color(0.04, 0.08, 0.13, 0.88) if r_locked else Color(0.09, 0.11, 0.16, 0.92)),
					Color("#38bdf8") if r_ok else (Color("#334155") if r_locked else Color("#b45309")),
					5, 1, 4
				)
				r_card.custom_minimum_size = Vector2(132, 68)
				u_hb.add_child(r_card)
				var rvb := VBoxContainer.new()
				rvb.add_theme_constant_override("separation", 3)
				r_card.add_child(rvb)

				var r_top := HBoxContainer.new()
				r_top.add_theme_constant_override("separation", 5)
				rvb.add_child(r_top)
				var ctex_r: Texture2D = world_canvas.cameo_for(r_uid)
				if ctex_r != null:
					var tr_r := TextureRect.new()
					tr_r.texture = ctex_r
					tr_r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
					tr_r.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
					tr_r.custom_minimum_size = Vector2(36, 26)
					tr_r.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
					if not r_ok:
						tr_r.modulate = Color(0.45, 0.50, 0.58, 0.55) if r_locked else Color(0.90, 0.86, 0.76, 0.85)
					r_top.add_child(tr_r)
				var r_title := UiKit.make_label(
					"%s\n军费 $%d" % [str(entry.name), r_cost],
					10,
					Color("#e2e8f0") if r_ok else (Color("#64748b") if r_locked else Color("#fbbf24"))
				)
				r_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
				r_top.add_child(r_title)

				var btn_txt := ("+ 建造 $%d" % r_cost) if r_ok else (_short_recruit_lock_label(r_reason) if r_locked else ("军费不足 $%d" % r_cost))
				var r_btn := UiKit.make_button(btn_txt, 10)
				r_btn.name = "GrandRecruitBtn_%s" % r_uid
				r_btn.custom_minimum_size = Vector2(0, 22)
				r_btn.disabled = not r_ok
				r_btn.add_theme_color_override("font_color", Color("#4ade80"))
				r_btn.add_theme_color_override("font_disabled_color", Color("#64748b") if r_locked else Color("#fbbf24"))
				r_btn.tooltip_text = "在「%s」范围内立即出兵：%s（消耗军费 $%d）" % [WorldGrid.sector_name(selected_sector_id), str(entry.name), r_cost] if r_ok else r_reason
				var cap_sid_r := selected_sector_id
				var cap_uid_r := r_uid
				r_btn.pressed.connect(func(): _on_recruit_unit_pressed(cap_sid_r, cap_uid_r))
				rvb.add_child(r_btn)
		elif explored and bool(cov.get("target_eligible", false)):
			var ov_box := HBoxContainer.new()
			ov_box.add_theme_constant_override("separation", 8)
			ov_box.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			u_hb.add_child(ov_box)
			ov_box.add_child(UiKit.make_label(
				"⚠ 「%s」超出后方覆盖范围（基地≤%d跳 · 兵营/车厂≤%d跳），可空降 MCV、进图建造或升级科技树扩距" % [
					WorldGrid.sector_name(selected_sector_id), int(cov.base_max), int(cov.wf_max)
				],
				11, Color("#fbbf24")
			))
			var up_rng_btn := UiKit.make_button("🔬 科技树升级范围", 11)
			up_rng_btn.name = "GrandUpgradeRangeBtn"
			up_rng_btn.add_theme_color_override("font_color", Color("#fde047"))
			up_rng_btn.pressed.connect(func():
				_show_tech_modal = true
				_show_armory_modal = false
				_rebuild_ui())
			ov_box.add_child(up_rng_btn)
			if can_enter:
				var in_build_btn := UiKit.make_button("🔍 进图建造", 11)
				in_build_btn.name = "GrandEnterBuildBtn"
				in_build_btn.add_theme_color_override("font_color", Color("#4ade80"))
				in_build_btn.pressed.connect(func(): enter_sector(selected_sector_id))
				ov_box.add_child(in_build_btn)
		else:
			var empty_rec := UiKit.make_label(
				"需先派部队进驻或解放「%s」后方可在此分页签建造增援（进入原地图也可就地建造）。" % WorldGrid.sector_name(selected_sector_id),
				11, Color("#64748b")
			)
			empty_rec.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			u_hb.add_child(empty_rec)

	# C3) 右区：醒目方正的「结束回合 · 推进战局」大按钮（全军行动完毕自动呼吸脉冲闪烁！）
	var end_btn := UiKit.make_button("▶ 结束第 %d 回合\n推进战局 (+$%d)" % [int(state.get("turn", 1)), WorldState.turn_income(state)], 13)
	end_btn.name = "GrandEndTurnBtn"
	end_btn.custom_minimum_size = Vector2(194, 0)
	end_btn.size_flags_vertical = Control.SIZE_EXPAND_FILL
	end_btn.add_theme_color_override("font_color", Color("#4ade80"))
	end_btn.disabled = str(state.get("phase", "")) != "active" \
		or not (state.get("pending_boon", {}) as Dictionary).is_empty() \
		or not (state.get("pending_event", {}) as Dictionary).is_empty() \
		or not (state.get("pending_map_card", {}) as Dictionary).is_empty()
	var end_sb := UiKit.panel_style(Color(0.15, 0.19, 0.26, 0.96), Color(0.28, 0.42, 0.60, 0.85), 6, 1, 8)
	var end_hover_sb := UiKit.panel_style(Color(0.21, 0.29, 0.40, 0.98), Color(0.45, 0.72, 1.0, 0.95), 6, 1, 8)
	end_btn.add_theme_stylebox_override("normal", end_sb)
	end_btn.add_theme_stylebox_override("hover", end_hover_sb)
	end_btn.add_theme_stylebox_override("pressed", end_hover_sb)
	end_btn.add_theme_stylebox_override("focus", end_sb)
	end_btn.pressed.connect(_on_end_turn_pressed)
	side_host.add_child(end_btn)
	_end_turn_btn = end_btn
	_end_turn_style = end_sb
	_end_turn_hover_style = end_hover_sb
	_sync_end_turn_pulse_state()
	_apply_end_turn_pulse_visual()

	call_deferred("_reposition_floating_sector_bar")

## ==================== 模态弹窗体系（开局 / 3选1 / 科技树遗产 / 军工改造局遗产 / 结算） ====================

func _make_modal(w: float, h: float, border_col: Color) -> VBoxContainer:
	var dim := ColorRect.new()
	dim.color = Color(0.02, 0.04, 0.08, 0.65)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	modal_layer.add_child(dim)
	var card := UiKit.make_panel(Color(0.05, 0.09, 0.15, 0.98), border_col, 10, 2, 16)
	card.set_anchors_preset(Control.PRESET_CENTER)
	card.offset_left = -w * 0.5
	card.offset_right = w * 0.5
	card.offset_top = -h * 0.5
	card.offset_bottom = h * 0.5
	modal_layer.add_child(card)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 10)
	card.add_child(vb)
	return vb

func _build_start_modal() -> void:
	var vb := _make_modal(710, 430, UiKit.COL_GOLD)
	vb.name = "GrandStartModal"
	var h := UiKit.make_label("《铁潮：%d 战区斜视角全息科技沙盘》" % WorldGrid.TOTAL_SECTORS, 22, UiKit.COL_GOLD)
	h.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vb.add_child(h)
	var desc := UiKit.make_label(
		"• 12×9 = 108 块原版红警 1v1 与多人实景战区！保留 2.5D 斜视角全息台底座，回归高对比科技感多格走格子与方案 A 流光行军！\n• 进场统一全息加载预热 + 12 战区热驻留池 + 后台静默预热新探索区，进入小地块零二次加载、零重新建造瞬时秒开！\n• 右上角常驻 108 格战略雷达小地图一键跳镜，右侧 4×3 交互式单位小地图支持「✂ 部队分流」双路夹击与场外空降 MCV！\n• 回合制轻松指挥，内置黑幕敌袭预警、敌军 AI 进攻、战地无线电事件与战局外「战略科技树 / 军工改造局」！",
		12, Color("#cbd8e6")
	)
	desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	vb.add_child(desc)
	vb.add_child(UiKit.divider())

	var frow := HBoxContainer.new()
	frow.add_theme_constant_override("separation", 12)
	vb.add_child(frow)
	for fac: String in [WorldGrid.FACTION_ALLIED, WorldGrid.FACTION_SOVIET]:
		var btn := UiKit.make_button("盟军（美国 · 光棱/幻影/多功能）" if fac == WorldGrid.FACTION_ALLIED else "苏军（苏俄 · 犀牛/磁暴/天启）", 13)
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		btn.add_theme_color_override("font_color", UiKit.COL_GOLD if start_country == fac else Color("#93c5fd"))
		var cap_f := fac
		btn.pressed.connect(func():
			start_country = cap_f
			_rebuild_ui())
		frow.add_child(btn)

	var ddef := Armory.doctrine_def(MetaProgress.warzone_doctrine)
	var meta_row := HBoxContainer.new()
	meta_row.add_theme_constant_override("separation", 10)
	vb.add_child(meta_row)
	var dlbl := UiKit.make_label("当前学说：%s · 已激活科技 %d/40" % [str(ddef.get("name", "钢铁洪流")), MetaProgress.warzone_techs.size()], 12, Color("#7dd3fc"))
	dlbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	meta_row.add_child(dlbl)
	var a_btn := UiKit.make_button("军工改造局", 12)
	a_btn.pressed.connect(func():
		_show_armory_modal = true
		_rebuild_ui())
	meta_row.add_child(a_btn)
	var t_btn := UiKit.make_button("战略科技树", 12)
	t_btn.pressed.connect(func():
		_show_tech_modal = true
		_rebuild_ui())
	meta_row.add_child(t_btn)

	var go_btn := UiKit.make_button("▶ 开启 %d 战区全息科技沙盘征战" % WorldGrid.TOTAL_SECTORS, 16)
	go_btn.name = "GrandStartBtn"
	go_btn.add_theme_color_override("font_color", Color("#4ade80"))
	go_btn.pressed.connect(func(): _start_new_campaign_with_prewarm())
	vb.add_child(go_btn)

func _build_tech_tree_modal() -> void:
	var vp := get_viewport_rect().size
	var w := clampf(vp.x - 90.0, 820.0, 1080.0) if vp.x > 100.0 else 960.0
	var h := clampf(vp.y - 80.0, 520.0, 680.0) if vp.y > 100.0 else 600.0
	var vb := _make_modal(w, h, Color("#fde047"))
	vb.name = "GrandTechTreeModal"

	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 10)
	vb.add_child(head)
	head.add_child(UiKit.make_label("战区战略科技树（永久跨局生效 · %d/%d）" % [MetaProgress.warzone_techs.size(), TechTree.node_count()], 16, Color("#fde047")))
	var sp := Control.new()
	sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(sp)
	CostIcon.balance_label(head, "credits", "军需券 %d" % int(floor(MetaProgress.balance("credits"))), 12, Color("#86efac"))
	CostIcon.balance_label(head, "cores", "战略点 %d" % int(floor(MetaProgress.balance("cores"))), 12, Color("#fde047"))
	var close_b := UiKit.make_button("关闭 (Esc)", 12)
	close_b.name = "GrandTechCloseBtn"
	close_b.pressed.connect(func():
		_show_tech_modal = false
		_rebuild_ui())
	head.add_child(close_b)

	var tabs := HBoxContainer.new()
	tabs.add_theme_constant_override("separation", 8)
	vb.add_child(tabs)
	for bid: String in TechTree.BRANCH_ORDER:
		var bdef: Dictionary = TechTree.BRANCHES[bid]
		var tb := UiKit.make_button(str(bdef.name), 12)
		tb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tb.add_theme_color_override("font_color", Color(str(bdef.color)) if _tech_branch == bid else Color("#94a3b8"))
		var cap_b := bid
		tb.pressed.connect(func():
			_tech_branch = cap_b
			_rebuild_ui())
		tabs.add_child(tb)

	var sc := ScrollContainer.new()
	sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	vb.add_child(sc)
	var grid := GridContainer.new()
	grid.columns = 2
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grid.add_theme_constant_override("h_separation", 10)
	grid.add_theme_constant_override("v_separation", 8)
	sc.add_child(grid)

	for row: Dictionary in TechTree.branch_nodes(_tech_branch):
		var tid := str(row.id)
		var owned := MetaProgress.has_warzone_tech(tid)
		var block := MetaProgress.warzone_tech_block_reason(tid)
		var cur := str(row.currency)
		var cost := int(row.cost)
		var card := UiKit.make_panel(Color(0.06, 0.14, 0.19, 0.96) if owned else Color(0.06, 0.09, 0.15, 0.94), Color("#4ade80") if owned else Color("#334155"), 7, 2 if owned else 1, 9)
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		grid.add_child(card)
		var chb := HBoxContainer.new()
		chb.add_theme_constant_override("separation", 8)
		card.add_child(chb)
		var ivb := VBoxContainer.new()
		ivb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		ivb.add_theme_constant_override("separation", 3)
		chb.add_child(ivb)
		ivb.add_child(UiKit.make_label("T%d · %s" % [int(row.tier), str(row.name)], 13, Color("#86efac") if owned else Color("#f8fafc")))
		var dl := UiKit.make_label(str(row.desc), 11, Color("#cbd5e1"))
		dl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		ivb.add_child(dl)

		var btn := UiKit.make_button("", 11)
		btn.custom_minimum_size = Vector2(124, 38)
		if owned:
			btn.text = "✓ 已激活"
			btn.disabled = true
		else:
			btn.icon = CostIcon.texture(cur)
			btn.text = "%s %d" % [TechTree.currency_label(cur), cost]
			btn.disabled = not block.is_empty()
			btn.tooltip_text = block
		var cap_tid := tid
		var cap_name := str(row.name)
		btn.pressed.connect(func():
			if MetaProgress.buy_warzone_tech(cap_tid):
				if not state.is_empty():
					var mm := WorldState.army_max_moves()
					for a: Dictionary in state.get("armies", []):
						a["moves_max"] = mm
				_show_notice("★ 已永久解锁战略科技「%s」！" % cap_name)
				_rebuild_ui()
			else:
				_show_notice(MetaProgress.warzone_tech_block_reason(cap_tid), true))
		chb.add_child(btn)

func _build_armory_modal() -> void:
	var vp := get_viewport_rect().size
	var w := clampf(vp.x - 90.0, 820.0, 1080.0) if vp.x > 100.0 else 960.0
	var h := clampf(vp.y - 80.0, 520.0, 680.0) if vp.y > 100.0 else 600.0
	var vb := _make_modal(w, h, Color("#38bdf8"))
	vb.name = "GrandArmoryModal"

	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 10)
	vb.add_child(head)
	head.add_child(UiKit.make_label("战局外 · 军工改造局（永久定制专属流派）", 16, Color("#38bdf8")))
	var sp := Control.new()
	sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(sp)
	CostIcon.balance_label(head, "credits", "军需券 %d" % int(floor(MetaProgress.balance("credits"))), 12, Color("#fde047"))
	CostIcon.balance_label(head, "cores", "战略点 %d" % int(floor(MetaProgress.balance("cores"))), 12, Color("#c084fc"))
	var close_b := UiKit.make_button("关闭 (Esc)", 12)
	close_b.name = "GrandArmoryCloseBtn"
	close_b.pressed.connect(func():
		_show_armory_modal = false
		_rebuild_ui())
	head.add_child(close_b)

	var tabs := HBoxContainer.new()
	tabs.add_theme_constant_override("separation", 8)
	vb.add_child(tabs)
	for tspec in [
		["doctrine", "一、战略学说 (3选1)"],
		["buildings", "二、建筑改装 (%d/%d)" % [MetaProgress.warzone_building_mods_equipped.size(), LegacyMap.FACILITY_ORDER.size()]],
		["units", "三、单位改造 (%d/%d)" % [MetaProgress.warzone_active_unit_mods().size(), Armory.all_unit_mod_ids().size()]]
	]:
		var tid := str(tspec[0])
		var tb := UiKit.make_button(str(tspec[1]), 12)
		tb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tb.add_theme_color_override("font_color", Color("#fde047") if _armory_tab == tid else Color("#94a3b8"))
		var cap_t := tid
		tb.pressed.connect(func():
			_armory_tab = cap_t
			_rebuild_ui())
		tabs.add_child(tb)

	var sc := ScrollContainer.new()
	sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	vb.add_child(sc)

	if _armory_tab == "doctrine":
		var vlist := VBoxContainer.new()
		vlist.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		vlist.add_theme_constant_override("separation", 8)
		sc.add_child(vlist)
		for did: String in Armory.DOCTRINE_ORDER:
			var ddef := Armory.doctrine_def(did)
			var act := MetaProgress.warzone_doctrine == did
			var card := UiKit.make_panel(Color(0.07, 0.13, 0.20, 0.96), Color(str(ddef.color)) if act else Color("#334155"), 8, 2 if act else 1, 10)
			vlist.add_child(card)
			var hb := HBoxContainer.new()
			hb.add_theme_constant_override("separation", 10)
			card.add_child(hb)
			var info := VBoxContainer.new()
			info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			hb.add_child(info)
			info.add_child(UiKit.make_label("%s · [%s]" % [str(ddef.name), str(ddef.tag)], 14, Color(str(ddef.color))))
			var dl := UiKit.make_label(str(ddef.desc), 12, Color("#e2e8f0"))
			dl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			info.add_child(dl)
			var pb := UiKit.make_button("✓ 当前启用" if act else "切换学说", 12)
			pb.disabled = act
			pb.custom_minimum_size = Vector2(124, 36)
			var cap_d := did
			var cap_dn := str(ddef.name)
			pb.pressed.connect(func():
				MetaProgress.set_warzone_doctrine(cap_d)
				_show_notice("已切换战区战略学说为「%s」！" % cap_dn)
				_rebuild_ui())
			hb.add_child(pb)
	elif _armory_tab == "buildings":
		var blist := VBoxContainer.new()
		blist.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		blist.add_theme_constant_override("separation", 8)
		sc.add_child(blist)
		for fid: String in LegacyMap.FACILITY_ORDER:
			var fdef := LegacyMap.facility(fid)
			var bmods := Armory.building_mods_for(fid)
			var eq_id := MetaProgress.equipped_warzone_building_mod(fid)
			var card := UiKit.make_panel(Color(0.06, 0.10, 0.17, 0.95), Color("#4ade80") if not eq_id.is_empty() else Color("#334155"), 7, 1, 8)
			blist.add_child(card)
			var hb := HBoxContainer.new()
			hb.add_theme_constant_override("separation", 8)
			card.add_child(hb)
			var fl := UiKit.make_label(str(fdef.name), 13, UiKit.COL_GOLD)
			fl.custom_minimum_size = Vector2(120, 0)
			hb.add_child(fl)
			for bm: Dictionary in bmods:
				var mid := str(bm.id)
				var owned := MetaProgress.has_warzone_building_mod(mid)
				var eq := eq_id == mid
				var cur := str(bm.currency)
				var cost := int(bm.cost)
				var br := MetaProgress.warzone_building_mod_block_reason(mid)
				var bpanel := UiKit.make_panel(Color(0.05, 0.12, 0.18, 0.96) if eq else Color(0.05, 0.08, 0.13, 0.92), Color("#4ade80") if eq else Color("#334155"), 6, 1, 7)
				bpanel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
				hb.add_child(bpanel)
				var bvb := VBoxContainer.new()
				bvb.add_theme_constant_override("separation", 3)
				bpanel.add_child(bvb)
				bvb.add_child(UiKit.make_label("路线 %s · %s" % [str(bm.branch), str(bm.name)], 12, Color("#4ade80") if eq else Color("#fde047")))
				var dl := UiKit.make_label(str(bm.desc), 10, Color("#cbd5e1"))
				dl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
				bvb.add_child(dl)
				var ab := UiKit.make_button("", 11)
				if eq:
					ab.text = "✓ 已装配（卸下）"
				elif owned:
					ab.text = "装配"
				else:
					ab.icon = CostIcon.texture(cur)
					ab.text = "%s %d" % [TechTree.currency_label(cur), cost]
					ab.disabled = not br.is_empty()
					ab.tooltip_text = br
				var cap_fid := fid
				var cap_mid := mid
				var cap_eq := eq
				var cap_owned := owned
				ab.pressed.connect(func():
					if cap_eq:
						MetaProgress.equip_warzone_building_mod(cap_fid, "")
					elif cap_owned:
						MetaProgress.equip_warzone_building_mod(cap_fid, cap_mid)
					else:
						MetaProgress.buy_warzone_building_mod(cap_mid)
					_rebuild_ui())
				bvb.add_child(ab)
	else:
		var ugrid := GridContainer.new()
		ugrid.columns = 2
		ugrid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		ugrid.add_theme_constant_override("h_separation", 8)
		ugrid.add_theme_constant_override("v_separation", 8)
		sc.add_child(ugrid)
		for uid: String in Armory.all_unit_mod_ids():
			var up := Armory.unit_profile(uid)
			var owned := MetaProgress.has_warzone_unit_mod(uid)
			var act_u := MetaProgress.is_warzone_unit_mod_active(uid)
			var cur := str(up.get("currency", "credits"))
			var cost := int(up.get("cost", 150))
			var br := MetaProgress.warzone_unit_mod_block_reason(uid)
			var card := UiKit.make_panel(Color(0.06, 0.13, 0.19, 0.96) if act_u else Color(0.06, 0.09, 0.15, 0.94), Color("#4ade80") if act_u else Color("#334155"), 7, 1, 8)
			card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			ugrid.add_child(card)
			var uvb := VBoxContainer.new()
			uvb.add_theme_constant_override("separation", 3)
			card.add_child(uvb)
			uvb.add_child(UiKit.make_label("%s · %s" % [LegacyMap.unit_name(uid), str(up.mod_name)], 12, Color("#fde047") if act_u else Color.WHITE))
			var dl := UiKit.make_label(str(up.mod_desc), 10, Color("#cbd5e1"))
			dl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			uvb.add_child(dl)
			var ub := UiKit.make_button("", 11)
			if act_u:
				ub.text = "✓ 已启用（关闭）"
			elif owned:
				ub.text = "启用此改造"
			else:
				ub.icon = CostIcon.texture(cur)
				ub.text = "%s %d" % [TechTree.currency_label(cur), cost]
				ub.disabled = not br.is_empty()
				ub.tooltip_text = br
			var cap_uid := uid
			var cap_owned := owned
			var cap_act := act_u
			ub.pressed.connect(func():
				if cap_owned:
					MetaProgress.toggle_warzone_unit_mod(cap_uid, not cap_act)
				else:
					MetaProgress.buy_warzone_unit_mod(cap_uid)
				_rebuild_ui())
			uvb.add_child(ub)

## 沉浸式战地无线电随机事件（2 选 1 战略电报）
func _build_field_event_modal() -> void:
	var ev: Dictionary = state.get("pending_event", {})
	if ev.is_empty():
		return
	var is_sov := str(state.get("country", "")) == WorldGrid.FACTION_SOVIET
	var sender := str(ev.get("sender_soviet", "前线密电") if is_sov else ev.get("sender_allied", "EVA 战略中枢"))
	var vb := _make_modal(660, 320, Color("#38bdf8"))
	vb.name = "GrandFieldEventModal"
	vb.add_child(UiKit.make_label("📻 " + sender, 12, Color("#7dd3fc")))
	vb.add_child(UiKit.make_label(str(ev.get("title", "战地加密电报")), 19, UiKit.COL_GOLD))
	var story := UiKit.make_label(str(ev.get("story", "")), 13, Color("#e2e8f0"))
	story.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	story.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vb.add_child(story)
	vb.add_child(UiKit.divider())

	var choices: Array = ev.get("choices", [])
	for i in choices.size():
		var ch: Dictionary = choices[i]
		var col := Color(str(ch.get("color", "#38bdf8")))
		var cost := int(ch.get("cost_funds", 0))
		var b := UiKit.make_button(str(ch.get("label", "执行方案")), 13)
		b.name = "GrandEventBtn_%d" % i
		b.custom_minimum_size = Vector2(0, 44)
		b.disabled = cost > 0 and int(state.get("funds", 0)) < cost
		b.add_theme_color_override("font_color", col if not b.disabled else Color("#64748b"))
		var cap_i := i
		b.pressed.connect(func():
			var r := WorldState.resolve_field_event(state, cap_i)
			if bool(r.get("ok", false)):
				_show_notice(str(r.get("message", "")))
				_rebuild_ui()
			else:
				_show_notice(str(r.get("reason", "")), true))
		vb.add_child(b)

func _build_boon_modal() -> void:
	var pending: Dictionary = state.get("pending_boon", {})
	if pending.is_empty():
		return
	var vb := _make_modal(760, 350, Color("#fbbf24"))
	vb.name = "GrandBoonModal"
	var h := UiKit.make_label("★ 战区解放空投 · 「%s」已光复！" % str(pending.get("sector_name", "")), 18, UiKit.COL_GOLD)
	h.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vb.add_child(h)

	var row := HBoxContainer.new()
	row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	row.add_theme_constant_override("separation", 12)
	vb.add_child(row)
	var choices: Array = pending.get("choices", [])
	for i in choices.size():
		var c: Dictionary = choices[i]
		var col := Color(str(c.get("color", "#38bdf8")))
		var card := UiKit.make_panel(Color(0.05, 0.10, 0.16, 0.98), col, 8, 2, 10)
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(card)
		var cv := VBoxContainer.new()
		cv.add_theme_constant_override("separation", 8)
		card.add_child(cv)
		cv.add_child(UiKit.make_label("【%s】" % str(c.get("tag", "")), 11, col))
		cv.add_child(UiKit.make_label(str(c.get("title", "")), 15, Color("#f8fafc")))
		var dl := UiKit.make_label(str(c.get("desc", "")), 12, Color("#cbd8e6"))
		dl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		dl.size_flags_vertical = Control.SIZE_EXPAND_FILL
		cv.add_child(dl)
		var pb := UiKit.make_button("领取此强化", 13)
		pb.name = "GrandBoonBtn_%d" % i
		pb.add_theme_color_override("font_color", col)
		var cap_i := i
		pb.pressed.connect(func():
			var r := WorldState.pick_boon(state, cap_i)
			if bool(r.get("ok", false)):
				_show_notice("★ " + str(r.get("message", "")))
				_rebuild_ui())
		cv.add_child(pb)

func _build_finish_modal() -> void:
	var win := str(state.get("phase", "")) == "victory"
	var vb := _make_modal(520, 260, Color("#4ade80") if win else Color("#f87171"))
	var h := UiKit.make_label("🏆 %d 战区全息大世界全面大捷！" % WorldGrid.TOTAL_SECTORS if win else "战局结束 · 未能在回合内攻克总司令部", 20, Color("#4ade80") if win else Color("#f87171"))
	h.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vb.add_child(h)
	vb.add_child(UiKit.make_label("历时 %d / %d 回合 · 共解放 %d / %d 块战区！" % [int(state.get("turn", 1)), int(state.get("max_turns", WorldState.MAX_TURNS)), WorldState.liberated_count(state), WorldGrid.TOTAL_SECTORS], 13, Color("#e2e8f0")))
	var again := UiKit.make_button("重新开启新征战", 14)
	again.pressed.connect(func():
		_clear_all_hot_sectors()
		WorldState.delete_save()
		state = {}
		_rebuild_ui())
	vb.add_child(again)
	var menu := UiKit.make_button("返回主菜单", 13)
	menu.pressed.connect(func():
		flush_autosave_on_exit()
		get_tree().change_scene_to_file("res://scenes/main.tscn"))
	vb.add_child(menu)

## ==================== 肉鸽化大世界地图卡牌弹窗（英雄招募 / 3选1 Buff牌 / 地图事件牌 / 卡组总览） ====================

func _build_map_card_modal() -> void:
	var pm: Dictionary = state.get("pending_map_card", {})
	if pm.is_empty():
		return
	var kind := str(pm.get("kind", ""))
	if kind == "hero_recruit":
		_build_hero_recruit_modal(pm)
	elif kind == "buff_card":
		_build_buff_draft_modal(pm)
	elif kind == "event_card":
		_build_map_event_modal(pm)

func _build_hero_recruit_modal(pm: Dictionary) -> void:
	var hid := str(pm.get("hero_id", ""))
	var hname := str(pm.get("hero_name", hid))
	var role := str(pm.get("role", "传奇英雄"))
	var cost := int(pm.get("cost", 700))
	var can_afford := int(state.get("funds", 0)) >= cost

	var vb := _make_modal(720, 390, Color("#fde047"))
	vb.name = "GrandHeroRecruitModal"
	vb.add_child(UiKit.make_label("⭐ 地图事件 · 传奇英雄招募（%s）" % str(pm.get("sector_name", "")), 18, Color("#fde047")))

	var body := HBoxContainer.new()
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 14)
	vb.add_child(body)

	var ptex := HeroPortraits.texture(hid)
	var portrait_box := UiKit.make_panel(Color(0.04, 0.08, 0.14, 0.96), Color("#fde047"), 8, 2, 4)
	portrait_box.custom_minimum_size = Vector2(210, 172)
	body.add_child(portrait_box)
	if ptex != null:
		var tr := TextureRect.new()
		tr.texture = ptex
		tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		tr.custom_minimum_size = Vector2(200, 162)
		portrait_box.add_child(tr)
	else:
		var fl := UiKit.make_label("⭐ " + hname, 16, Color("#fef08a"))
		fl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		fl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		portrait_box.add_child(fl)

	var info := VBoxContainer.new()
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info.add_theme_constant_override("separation", 8)
	body.add_child(info)
	info.add_child(UiKit.make_label("%s  ·  [%s]" % [hname, role], 16, Color("#ffffff")))
	info.add_child(UiKit.make_label("SLG 英雄仅由大世界地图事件招募，入队后随编队转战全图 108 战区！", 11, Color("#7dd3fc")))
	var story := UiKit.make_label(str(pm.get("story", "")), 13, Color("#e2e8f0"))
	story.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	story.size_flags_vertical = Control.SIZE_EXPAND_FILL
	info.add_child(story)

	vb.add_child(UiKit.divider())
	var recruit_btn := UiKit.make_button("⭐ 正式招募「%s」编入当前编队（消耗军费 $%d）" % [hname, cost], 13)
	recruit_btn.name = "GrandHeroRecruitAcceptBtn"
	recruit_btn.custom_minimum_size = Vector2(0, 44)
	recruit_btn.disabled = not can_afford
	recruit_btn.add_theme_color_override("font_color", Color("#fde047") if can_afford else Color("#64748b"))
	if not can_afford:
		recruit_btn.tooltip_text = "军费不足（需 $%d，当前 $%d）" % [cost, int(state.get("funds", 0))]
	recruit_btn.pressed.connect(func():
		var r := WorldState.resolve_hero_recruit(state, true)
		if bool(r.get("ok", false)):
			var rsid := str(r.get("sector_id", ""))
			if not rsid.is_empty() and _hot_sectors.has(rsid) and is_instance_valid(_hot_sectors[rsid]):
				WorldState.queue_sector_arrivals(state, rsid, [r.get("unit", {})], true)
			_show_notice(str(r.get("message", "")))
			_rebuild_ui()
		else:
			_show_notice(str(r.get("reason", "")), true))
	vb.add_child(recruit_btn)

	var alt_btn := UiKit.make_button(str(pm.get("alt_label", "婉拒招募 · 转为领取前线补给并抽 1 张 Buff 牌")), 12)
	alt_btn.name = "GrandHeroRecruitAltBtn"
	alt_btn.custom_minimum_size = Vector2(0, 38)
	alt_btn.add_theme_color_override("font_color", Color("#c084fc"))
	alt_btn.pressed.connect(func():
		var r := WorldState.resolve_hero_recruit(state, false)
		if bool(r.get("ok", false)):
			_show_notice(str(r.get("message", "")))
			_rebuild_ui())
	vb.add_child(alt_btn)

func _build_buff_draft_modal(pm: Dictionary) -> void:
	var choices: Array = pm.get("choices", [])
	var vb := _make_modal(820, 390, Color("#c084fc"))
	vb.name = "GrandBuffDraftModal"
	var h := UiKit.make_label("✨ 战术 Buff 牌 · 3 选 1（%s）" % str(pm.get("sector_name", "")), 18, Color("#e9d5ff"))
	h.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vb.add_child(h)
	var sub := UiKit.make_label("持有即生效，贯穿大世界战略与所有 108 格 RTS 战场！", 12, Color("#93c5fd"))
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vb.add_child(sub)

	var row := HBoxContainer.new()
	row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	row.add_theme_constant_override("separation", 12)
	vb.add_child(row)

	for i in choices.size():
		var c: Dictionary = choices[i]
		var bid := str(c.get("id", ""))
		var rarity := str(c.get("rarity", "普通"))
		var rcol := GrandCards.rarity_color(rarity)
		var scope_tag := "⚔ 战区RTS" if str(c.get("scope", "rts")) == "rts" else "🗺 大世界战略"
		var cur_s := int(c.get("current_stack", 0))
		var max_s := int(c.get("max_stack", 1))

		var card := UiKit.make_panel(Color(0.055, 0.085, 0.16, 0.98), rcol, 8, 2, 10)
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(card)
		var cv := VBoxContainer.new()
		cv.add_theme_constant_override("separation", 7)
		card.add_child(cv)
		cv.add_child(UiKit.make_label("【%s · %s】" % [rarity, scope_tag], 11, rcol))
		cv.add_child(UiKit.make_label("%s %s" % [str(c.get("icon", "✨")), str(c.get("name", bid))], 15, Color("#ffffff")))
		cv.add_child(UiKit.make_label("层数：%d → %d / %d" % [cur_s, cur_s + 1, max_s], 11, Color("#94a3b8")))
		var dl := UiKit.make_label(str(c.get("desc", "")), 12, Color("#e2e8f0"))
		dl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		dl.size_flags_vertical = Control.SIZE_EXPAND_FILL
		cv.add_child(dl)

		var pb := UiKit.make_button("收入卡组并立即生效", 13)
		pb.name = "GrandBuffPickBtn_%d" % i
		pb.add_theme_color_override("font_color", rcol)
		var cap_bid := bid
		pb.pressed.connect(func():
			var r := WorldState.choose_buff_card(state, cap_bid)
			if bool(r.get("ok", false)):
				_show_notice(str(r.get("message", "")))
				_rebuild_ui()
			else:
				_show_notice(str(r.get("reason", "")), true))
		cv.add_child(pb)

func _build_map_event_modal(pm: Dictionary) -> void:
	var rarity := str(pm.get("rarity", "稀有"))
	var rcol := GrandCards.rarity_color(rarity)
	var vb := _make_modal(680, 360, rcol)
	vb.name = "GrandMapEventModal"
	vb.add_child(UiKit.make_label("【%s地图事件 · %s】" % [rarity, str(pm.get("sector_name", ""))], 12, rcol))
	vb.add_child(UiKit.make_label(str(pm.get("title", "🃏 地图事件")), 19, UiKit.COL_GOLD))
	var story := UiKit.make_label(str(pm.get("story", "")), 13, Color("#e2e8f0"))
	story.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	story.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vb.add_child(story)
	vb.add_child(UiKit.divider())

	var choices: Array = pm.get("choices", [])
	for i in choices.size():
		var ch: Dictionary = choices[i]
		var col := Color(str(ch.get("color", "#38bdf8")))
		var cost := int(ch.get("cost_funds", 0))
		var b := UiKit.make_button(str(ch.get("label", "执行方案")), 13)
		b.name = "GrandMapEventBtn_%d" % i
		b.custom_minimum_size = Vector2(0, 42)
		b.disabled = cost > 0 and int(state.get("funds", 0)) < cost
		b.add_theme_color_override("font_color", col if not b.disabled else Color("#64748b"))
		var cap_i := i
		b.pressed.connect(func():
			var r := WorldState.resolve_map_event(state, cap_i)
			if bool(r.get("ok", false)):
				_show_notice(str(r.get("message", "")))
				_rebuild_ui()
			else:
				_show_notice(str(r.get("reason", "")), true))
		vb.add_child(b)

func _build_deck_modal() -> void:
	var vb := _make_modal(820, 520, Color("#c084fc"))
	vb.name = "GrandDeckModal"
	var head := HBoxContainer.new()
	vb.add_child(head)
	head.add_child(UiKit.make_label("🃏 战区战术卡组 & 已招募英雄名册", 18, Color("#e9d5ff")))
	var sp := Control.new()
	sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(sp)
	var close_b := UiKit.make_button("关闭", 12)
	close_b.name = "GrandDeckCloseBtn"
	close_b.pressed.connect(func():
		_show_deck_modal = false
		_rebuild_ui())
	head.add_child(close_b)

	var bmods := WorldState.buff_mods(state)
	var sum_lbl := UiKit.make_label(
		"RTS 生效：攻 ×%.2f · 血 ×%.2f · 速 ×%.2f · 射速 ×%.2f · 射程 ×%.2f   |   大世界：行动力 +%d · 范围 +%d跳 · 分流 +%d · 矿产 +%d%%" % [
			float(bmods.atk_mult), float(bmods.hp_mult), float(bmods.speed_mult), float(bmods.fire_rate_mult), float(bmods.range_mult),
			int(bmods.extra_moves), int(bmods.extra_range_hops), int(bmods.extra_splits), int(round(float(bmods.income_bonus) * 100.0))
		],
		11, Color("#7dd3fc")
	)
	sum_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	vb.add_child(sum_lbl)
	vb.add_child(UiKit.divider())

	var sc := ScrollContainer.new()
	sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	vb.add_child(sc)
	var content := VBoxContainer.new()
	content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	content.add_theme_constant_override("separation", 10)
	sc.add_child(content)

	# 1) 已招募英雄区
	var rec: Array = state.get("recruited_heroes", [])
	var wounded: Array = state.get("wounded_heroes", [])
	content.add_child(UiKit.make_label("⭐ 已通过地图事件招募的传奇英雄（%d/6）" % rec.size(), 14, Color("#fde047")))
	if rec.is_empty():
		content.add_child(UiKit.make_label("尚未招募任何英雄。派遣编队探索地图上闪烁「⭐ 英雄信号」的战区即可招募入队！", 12, Color("#94a3b8")))
	else:
		var hrow := HFlowContainer.new()
		hrow.add_theme_constant_override("h_separation", 8)
		hrow.add_theme_constant_override("v_separation", 8)
		content.add_child(hrow)
		for hid_raw in rec:
			var hid := str(hid_raw)
			var hdef := GrandCards.hero_def(hid)
			var is_w := hid in wounded
			var hc := UiKit.make_panel(Color(0.06, 0.11, 0.19, 0.96), Color("#f87171") if is_w else Color("#fde047"), 6, 1, 8)
			hc.custom_minimum_size = Vector2(240, 68)
			hrow.add_child(hc)
			var hb := HBoxContainer.new()
			hb.add_theme_constant_override("separation", 8)
			hc.add_child(hb)
			var ptex := HeroPortraits.texture(hid)
			if ptex != null:
				var tr := TextureRect.new()
				tr.texture = ptex
				tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
				tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
				tr.custom_minimum_size = Vector2(58, 48)
				hb.add_child(tr)
			var hv := VBoxContainer.new()
			hb.add_child(hv)
			hv.add_child(UiKit.make_label(str(hdef.get("name", hid)), 13, Color("#fef08a") if not is_w else Color("#fca5a5")))
			hv.add_child(UiKit.make_label("状态：%s" % ("⚠ 负伤（可通过野战医疗事件救回）" if is_w else "✓ 随编队作战中"), 11, Color("#fca5a5") if is_w else Color("#4ade80")))

	content.add_child(UiKit.divider())
	# 2) 已收集战术 Buff 牌区
	var bcards: Dictionary = state.get("buff_cards", {})
	content.add_child(UiKit.make_label("✨ 已收集的战术 Buff 牌（共 %d 层）" % WorldState.total_buff_card_stacks(state), 14, Color("#c084fc")))
	if bcards.is_empty():
		content.add_child(UiKit.make_label("尚未收集任何 Buff 牌。探索带「✨ Buff牌」或「🃏 地图事件」的战区，或解放战区领取空投即可构筑卡组！", 12, Color("#94a3b8")))
	else:
		var grid := GridContainer.new()
		grid.columns = 2
		grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		grid.add_theme_constant_override("h_separation", 8)
		grid.add_theme_constant_override("v_separation", 8)
		content.add_child(grid)
		for bid_raw in bcards.keys():
			var bid := str(bid_raw)
			var stk := int(bcards[bid_raw])
			if stk <= 0:
				continue
			var bdef := GrandCards.buff_def(bid)
			var rcol := GrandCards.rarity_color(str(bdef.get("rarity", "普通")))
			var bc := UiKit.make_panel(Color(0.055, 0.09, 0.16, 0.96), rcol, 6, 1, 8)
			bc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			grid.add_child(bc)
			var bvb := VBoxContainer.new()
			bvb.add_theme_constant_override("separation", 3)
			bc.add_child(bvb)
			bvb.add_child(UiKit.make_label("%s %s  [%s · %d/%d层]" % [str(bdef.get("icon", "✨")), str(bdef.get("name", bid)), str(bdef.get("rarity", "普通")), stk, int(bdef.get("max_stack", 1))], 12, rcol))
			var dl := UiKit.make_label(str(bdef.get("desc", "")), 11, Color("#e2e8f0"))
			dl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			bvb.add_child(dl)
