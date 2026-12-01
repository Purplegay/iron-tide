extends Control
## 《铁潮：战区指挥》V2 3D 立体指挥界面（方案 A）：
## 顶部安全边距 HUD + 90% 3D 立体沙盘（含红警建筑/单位模型）+ 避让式节点快捷栏 + 底部高清单位模型指挥坞 + 中央战前拨款浮窗。

const WorldMap = preload("res://scripts/warzone/world_map.gd")
const Rules = preload("res://scripts/warzone/rules.gd")
const TechTree = preload("res://scripts/warzone/tech_tree.gd")
const TechTreeWidgets = preload("res://scripts/warzone/tech_tree_board_widgets.gd")
const TechFX = preload("res://scripts/ui/tech_tree_fx.gd")
const Armory = preload("res://scripts/warzone/armory.gd")
const RealtimeSim = preload("res://scripts/warzone/realtime_sim.gd")
const MapCanvasScript = preload("res://scripts/warzone/map_canvas.gd")
const UnitModelViewScript = preload("res://scripts/warzone/unit_model_view.gd")
const AutoBattleOverlayScript = preload("res://scripts/warzone/auto_battle_overlay.gd")
const CostIcon = preload("res://scripts/ui/resource_cost_icon.gd")
const BattleLoading = preload("res://scripts/ui/battle_loading.gd")
const Bookmarks = preload("res://scripts/ui/progression_bookmarks.gd")

var map_canvas
var top_bar_host: HBoxContainer
var notice_bar: PanelContainer
var notice_label: Label
var guide_bar: PanelContainer
var guide_label: Label
var sidebar_panel: PanelContainer
var sidebar_host: VBoxContainer
var dock_panel: PanelContainer
var dock_host: HBoxContainer
var map_overlay_layer: Control
var modal_layer: Control
var auto_battle_layer: Control
var _auto_battle_overlay = null
var _radial_node: Control

var selected_node: String = "iron_bridge"
var selected_actor_kind: String = "legion"
var selected_actor_id: String = "legion_1"
var start_country: String = WorldMap.FACTION_ALLIED

var show_reports_drawer: bool = false
var show_recruit_popup: bool = false
var show_build_popup: bool = false
var show_defense_popup: bool = false
var show_tech_tree_popup: bool = false
var show_armory_popup: bool = false
var show_tech_overlay: bool = false
var show_end_turn_confirm: bool = false
var sidebar_collapsed: bool = false
var sidebar_tab: String = "building"   # "building" | "defense" | "unit"
var sidebar_unit_batch: int = 1
var placement_spec: Dictionary = {}
var scout_targeting: bool = false
var selected_defense_zone: String = "front"
var recruit_tab: String = "main"
var recruit_batch: int = 1
var recruit_base_node: String = ""
var tech_tree_branch: String = "mobility"
var armory_tab: String = "doctrine"
var targeting_power_id: String = ""

var _rt_clock_label: Label = null
var _rt_funds_label: Label = null
var _rt_wave_label: Label = null
var _rt_pause_btn: Button = null
var _rt_speed_btns: Dictionary = {}
var _rt_hud_accum: float = 0.0

var _end_turn_btn: Button = null
var _end_turn_style: StyleBoxFlat = null
var _end_turn_alert_badge: PanelContainer = null
var _end_turn_alert_style: StyleBoxFlat = null
var _end_turn_alert_label: Label = null
var _next_ready_btn: Button = null
var _ready_breath_cards: Array = []
var _end_turn_pulse_active: bool = false
var _end_turn_alert_mode: String = ""
var _end_turn_ready_count: int = 0
var _end_turn_ready_mcvs: int = 0
var _end_turn_ready_ap: int = 0
var _end_turn_burst_timer: float = 0.0
var _pulse_time: float = 0.0
var bookmarks = Bookmarks.new()
var _tracked_scrolls: Array[ScrollContainer] = []
var _bookmarks_dirty: bool = false
var _dock_roster_scroll_h: int = 0
var _dock_units_scroll_h: Dictionary = {}
var _tracked_h_scrolls: Dictionary = {}
var _pending_h_scrolls: Dictionary = {}

func _ready() -> void:
	Music.set_context("camp")
	set_anchors_preset(Control.PRESET_FULL_RECT)
	var saved_tech_branch := str(bookmarks.get_value("warzone_tech_branch", "mobility"))
	if TechTree.BRANCHES.has(saved_tech_branch):
		tech_tree_branch = saved_tech_branch
	var saved_armory_tab := str(bookmarks.get_value("warzone_armory_tab", "doctrine"))
	if saved_armory_tab in ["doctrine", "buildings", "units"]:
		armory_tab = saved_armory_tab
	Warzone.state_changed.connect(_rebuild)
	Events.meta_changed.connect(_rebuild)
	resized.connect(_reposition_radial_only)
	var returned_node := Warzone.last_editor_node
	if not returned_node.is_empty():
		selected_node = returned_node
		Warzone.last_editor_node = ""
	_build_shell()
	_rebuild()
	if not returned_node.is_empty():
		_show_notice("已同步 %s 的实景防线布局（当前已布防 %d/%d）！" % [
			WorldMap.node_name(returned_node),
			Rules.node_defense_count(Warzone.state, returned_node),
			Rules.node_defense_max()
		])

func _process(delta: float) -> void:
	# 0) 实时活沙盘时间流逝主驱动（打开模态大弹窗或处于暂停时自动停表）
	if GM.is_warzone_slg_unlocked() and Warzone.has_active_save() and Warzone.is_realtime_mode():
		var s_rt := Warzone.state
		var modal_blocking := show_armory_popup or show_tech_tree_popup or show_end_turn_confirm or is_instance_valid(_auto_battle_overlay)
		if str(s_rt.get("phase", "")) == "active" and not modal_blocking:
			var rep := Warzone.tick_realtime(delta)
			if not rep.is_empty():
				var pops: Array = rep.get("popups", [])
				if not pops.is_empty() and is_instance_valid(map_canvas):
					map_canvas.push_realtime_popups(pops)
				var notes: Array = rep.get("notices", [])
				if not notes.is_empty():
					_show_notice(str(notes[-1]))
				if is_instance_valid(map_canvas):
					map_canvas.update_realtime_frame(Warzone.state, rep.get("fx_events", []), delta)
		elif is_instance_valid(map_canvas):
			map_canvas.update_realtime_frame(Warzone.state, [], delta)
		_rt_hud_accum += delta
		if _rt_hud_accum >= 0.16:
			_rt_hud_accum = 0.0
			_refresh_realtime_hud_labels()

	if _end_turn_burst_timer > 0.0:
		_end_turn_burst_timer = maxf(0.0, _end_turn_burst_timer - delta)
	var need_end_pulse := _end_turn_pulse_active or not _end_turn_alert_mode.is_empty() or _end_turn_burst_timer > 0.0
	var has_breath := not _ready_breath_cards.is_empty()
	if need_end_pulse or has_breath:
		_pulse_time += delta
	# 1) 底部指挥坞全员可移动单位卡片持续呼吸光效
	if has_breath:
		for item: Dictionary in _ready_breath_cards:
			var sb: StyleBoxFlat = item.get("style")
			if not is_instance_valid(sb):
				continue
			var ph := float(item.get("phase", 0.0))
			var bwave := 0.5 + 0.5 * sin(_pulse_time * 3.4 + ph)
			var bg_a: Color = item.bg_a
			var bg_b: Color = item.bg_b
			var bd_a: Color = item.bd_a
			var bd_b: Color = item.bd_b
			sb.bg_color = bg_a.lerp(bg_b, bwave)
			sb.border_color = bd_a.lerp(bd_b, bwave)
	# 2) 右下角无行动点闪烁提醒
	if not need_end_pulse:
		if is_instance_valid(_next_ready_btn):
			_next_ready_btn.modulate = Color.WHITE
		if is_instance_valid(_end_turn_alert_badge):
			_end_turn_alert_badge.visible = false
		if is_instance_valid(_end_turn_style):
			_end_turn_style.bg_color = Color(0.15, 0.19, 0.26, 0.96)
			_end_turn_style.border_color = Color(0.30, 0.46, 0.66, 1.0)
			_end_turn_style.shadow_size = 0
			_end_turn_style.shadow_color = Color(0, 0, 0, 0)
		return
	var burst := _end_turn_burst_timer > 0.0
	var speed := 11.2 if burst else (6.4 if _end_turn_alert_mode == "no_ap_all" else (3.6 if _end_turn_alert_mode == "has_unspent_ap" else 4.8))
	var wave := 0.5 + 0.5 * sin(_pulse_time * speed)
	if _end_turn_alert_mode == "no_ap_all" or (_end_turn_pulse_active and _end_turn_ready_count == 0):
		if is_instance_valid(_end_turn_style):
			_end_turn_style.bg_color = Color(0.38, 0.15, 0.03, 0.98).lerp(Color(0.88, 0.44, 0.05, 1.0), wave)
			_end_turn_style.border_color = Color("#f59e0b").lerp(Color("#ffffff"), wave)
			_end_turn_style.shadow_size = int(round(lerpf(6.0, 15.0, wave)))
			_end_turn_style.shadow_color = Color(1.0, 0.68, 0.08, lerpf(0.35, 0.85, wave))
		if is_instance_valid(_end_turn_btn):
			_end_turn_btn.add_theme_color_override("font_color", Color("#fef08a").lerp(Color.WHITE, wave))
			_end_turn_btn.add_theme_color_override("font_hover_color", Color.WHITE)
		if is_instance_valid(_end_turn_alert_badge):
			_end_turn_alert_badge.visible = true
			if is_instance_valid(_end_turn_alert_style):
				_end_turn_alert_style.bg_color = Color(0.48, 0.16, 0.02, 0.98).lerp(Color(0.94, 0.42, 0.04, 1.0), wave)
				_end_turn_alert_style.border_color = Color("#fbbf24").lerp(Color("#ffffff"), wave)
				_end_turn_alert_style.shadow_size = int(round(lerpf(6.0, 16.0, wave)))
				_end_turn_alert_style.shadow_color = Color(1.0, 0.62, 0.08, lerpf(0.40, 0.92, wave))
			if is_instance_valid(_end_turn_alert_label):
				_end_turn_alert_label.text = "⚡ 本回合无行动 · 点击结束回合 ▼"
				_end_turn_alert_label.add_theme_color_override("font_color", Color("#fef08a").lerp(Color.WHITE, wave))
		if is_instance_valid(_next_ready_btn):
			_next_ready_btn.modulate = Color.WHITE
	elif _end_turn_alert_mode == "legions_done_mcv_only":
		if is_instance_valid(_end_turn_style):
			_end_turn_style.bg_color = Color(0.24, 0.14, 0.04, 0.96).lerp(Color(0.68, 0.34, 0.06, 1.0), wave)
			_end_turn_style.border_color = Color("#f59e0b").lerp(Color("#fef08a"), wave)
			_end_turn_style.shadow_size = int(round(lerpf(4.0, 11.0, wave)))
			_end_turn_style.shadow_color = Color(1.0, 0.72, 0.14, lerpf(0.25, 0.72, wave))
		if is_instance_valid(_end_turn_btn):
			_end_turn_btn.add_theme_color_override("font_color", Color("#fde68a").lerp(Color.WHITE, wave))
		if is_instance_valid(_end_turn_alert_badge):
			_end_turn_alert_badge.visible = true
			if is_instance_valid(_end_turn_alert_style):
				_end_turn_alert_style.bg_color = Color(0.36, 0.16, 0.03, 0.97).lerp(Color(0.84, 0.38, 0.05, 1.0), wave)
				_end_turn_alert_style.border_color = Color("#fb923c").lerp(Color("#ffffff"), wave)
				_end_turn_alert_style.shadow_size = int(round(lerpf(5.0, 14.0, wave)))
				_end_turn_alert_style.shadow_color = Color(1.0, 0.56, 0.12, lerpf(0.35, 0.85, wave))
			if is_instance_valid(_end_turn_alert_label):
				_end_turn_alert_label.text = "⚡ 军团已无行动 · 剩 %d 辆 MCV (%d AP) ▼" % [maxi(1, _end_turn_ready_mcvs), maxi(1, _end_turn_ready_ap)]
				_end_turn_alert_label.add_theme_color_override("font_color", Color("#fef08a").lerp(Color.WHITE, wave))
		if is_instance_valid(_next_ready_btn) and not _next_ready_btn.disabled:
			_next_ready_btn.modulate = Color.WHITE.lerp(Color("#fef08a"), 0.25 + 0.55 * wave)
	elif _end_turn_alert_mode == "has_unspent_ap" and not burst:
		# 仍有单位未耗尽 AP：右下角柔和翡翠绿呼吸常驻提醒，防玩家遗漏可行动单位
		if is_instance_valid(_end_turn_alert_badge):
			_end_turn_alert_badge.visible = true
			if is_instance_valid(_end_turn_alert_style):
				_end_turn_alert_style.bg_color = Color(0.05, 0.20, 0.15, 0.94).lerp(Color(0.09, 0.36, 0.24, 0.98), wave)
				_end_turn_alert_style.border_color = Color("#22c55e").lerp(Color("#bbf7d0"), wave)
				_end_turn_alert_style.shadow_size = int(round(lerpf(3.0, 9.0, wave)))
				_end_turn_alert_style.shadow_color = Color(0.22, 0.88, 0.52, lerpf(0.22, 0.58, wave))
			if is_instance_valid(_end_turn_alert_label):
				_end_turn_alert_label.text = "● 尚有 %d 支未耗尽 AP（余 %d 点）· 点此/Tab" % [maxi(1, _end_turn_ready_count), maxi(1, _end_turn_ready_ap)]
				_end_turn_alert_label.add_theme_color_override("font_color", Color("#bbf7d0").lerp(Color.WHITE, wave))
		if is_instance_valid(_end_turn_style):
			_end_turn_style.bg_color = Color(0.13, 0.18, 0.25, 0.96)
			_end_turn_style.border_color = Color(0.28, 0.52, 0.62, 1.0).lerp(Color("#4ade80"), 0.25 * wave)
			_end_turn_style.shadow_size = 0
			_end_turn_style.shadow_color = Color(0, 0, 0, 0)
		if is_instance_valid(_next_ready_btn) and not _next_ready_btn.disabled:
			_next_ready_btn.modulate = Color.WHITE.lerp(Color("#bbf7d0"), 0.18 + 0.35 * wave)
	else:
		# 当前选中单位 AP 已耗尽、但仍有其他可动单位：右下角浮条持续闪烁提醒，报错时进入急促快闪并联动按钮边框
		if is_instance_valid(_end_turn_alert_badge):
			_end_turn_alert_badge.visible = true
			if is_instance_valid(_end_turn_alert_style):
				var lo_bg := Color(0.46, 0.14, 0.04, 0.98) if burst else Color(0.24, 0.13, 0.04, 0.96)
				var hi_bg := Color(0.92, 0.34, 0.06, 1.0) if burst else Color(0.62, 0.28, 0.05, 0.99)
				_end_turn_alert_style.bg_color = lo_bg.lerp(hi_bg, wave)
				_end_turn_alert_style.border_color = Color("#fb923c").lerp(Color("#ffffff" if burst else "#fef08a"), wave)
				_end_turn_alert_style.shadow_size = int(round(lerpf(5.0 if burst else 3.0, 15.0 if burst else 9.0, wave)))
				_end_turn_alert_style.shadow_color = Color(1.0, 0.48, 0.12, lerpf(0.35, 0.88 if burst else 0.65, wave))
			if is_instance_valid(_end_turn_alert_label):
				_end_turn_alert_label.text = "⚡ 本队无行动 · 尚有 %d 支未耗尽 AP (%d 点) ▼" % [maxi(1, _end_turn_ready_count), maxi(1, _end_turn_ready_ap)]
				_end_turn_alert_label.add_theme_color_override("font_color", Color("#fed7aa").lerp(Color.WHITE, wave))
		if is_instance_valid(_end_turn_style):
			if burst:
				_end_turn_style.bg_color = Color(0.20, 0.16, 0.12, 0.96).lerp(Color(0.44, 0.24, 0.08, 0.98), wave)
				_end_turn_style.border_color = Color("#fb923c").lerp(Color("#fef08a"), wave)
				_end_turn_style.shadow_size = int(round(lerpf(3.0, 9.0, wave)))
				_end_turn_style.shadow_color = Color(1.0, 0.55, 0.12, lerpf(0.20, 0.62, wave))
			else:
				_end_turn_style.bg_color = Color(0.15, 0.19, 0.26, 0.96)
				_end_turn_style.border_color = Color(0.30, 0.46, 0.66, 1.0)
				_end_turn_style.shadow_size = 0
				_end_turn_style.shadow_color = Color(0, 0, 0, 0)
		if is_instance_valid(_next_ready_btn) and not _next_ready_btn.disabled:
			_next_ready_btn.modulate = Color.WHITE.lerp(Color("#fef08a"), (0.35 if burst else 0.20) + (0.65 if burst else 0.45) * wave)

func _unhandled_input(event: InputEvent) -> void:
	if not (event is InputEventKey):
		return
	var ke := event as InputEventKey
	if not ke.pressed or ke.echo:
		return
	if is_instance_valid(_auto_battle_overlay):
		if ke.keycode in [KEY_SPACE, KEY_ENTER, KEY_KP_ENTER, KEY_ESCAPE]:
			_auto_battle_overlay.skip_or_confirm()
			get_viewport().set_input_as_handled()
		return
	if ke.keycode == KEY_SPACE and GM.is_warzone_slg_unlocked() and Warzone.has_active_save() and Warzone.is_realtime_mode() and str(Warzone.state.get("phase", "")) == "active":
		var paused_now := Warzone.toggle_pause()
		_refresh_realtime_hud_labels()
		_show_notice("⏸ 已战术暂停（暂停期间仍可自由现场拍建筑、造兵与规划路线）" if paused_now else "▶ 已恢复实时时间流逝")
		get_viewport().set_input_as_handled()
		return
	if ke.keycode in [KEY_1, KEY_2, KEY_3] and GM.is_warzone_slg_unlocked() and Warzone.has_active_save() and Warzone.is_realtime_mode() and str(Warzone.state.get("phase", "")) == "active":
		var spd := 1.0 if ke.keycode == KEY_1 else (2.0 if ke.keycode == KEY_2 else 4.0)
		Warzone.set_time_scale(spd)
		_refresh_realtime_hud_labels()
		_show_notice("时间流速已切换至 %d×" % int(spd))
		get_viewport().set_input_as_handled()
		return
	if ke.keycode == KEY_TAB and GM.is_warzone_slg_unlocked() and Warzone.has_active_save() and str(Warzone.state.get("phase", "")) == "active":
		_select_next_ready_actor()
		get_viewport().set_input_as_handled()
		return
	if ke.keycode == KEY_ESCAPE and _handle_escape_action():
		get_viewport().set_input_as_handled()

func _handle_escape_action() -> bool:
	if not placement_spec.is_empty():
		placement_spec = {}
		if is_instance_valid(map_canvas):
			map_canvas.set_placement_mode({})
		_show_notice("已取消现场建造瞄准。")
		return true
	if scout_targeting:
		scout_targeting = false
		_show_notice("已取消侦察机扫描瞄准。")
		_rebuild()
		return true
	if not targeting_power_id.is_empty():
		targeting_power_id = ""
		_show_notice("已取消战略指令瞄准。")
		_rebuild()
		return true
	if show_end_turn_confirm or show_tech_tree_popup or show_armory_popup or show_recruit_popup or show_build_popup or show_defense_popup or show_reports_drawer:
		show_end_turn_confirm = false
		show_tech_tree_popup = false
		show_armory_popup = false
		show_recruit_popup = false
		show_build_popup = false
		show_defense_popup = false
		show_reports_drawer = false
		recruit_base_node = ""
		_rebuild()
		return true
	if not GM.is_warzone_slg_unlocked() or not Warzone.has_active_save():
		get_tree().change_scene_to_file("res://scenes/main.tscn")
		return true
	var s := Warzone.state
	if str(s.get("phase", "")) == "engagements":
		var eng := Warzone.active_engagement(s)
		if not eng.is_empty():
			var eid := str(eng.get("id", ""))
			if Warzone.can_cancel_engagement(eid, s):
				if Warzone.cancel_engagement(eid):
					selected_node = str(eng.get("from_node", selected_node))
					_show_notice("已取消行动并返还 1 点 AP。")
					return true
			else:
				_show_notice("敌军主动来袭，无法取消该场防卫战，请亲自指挥或自动结算。", true)
				return true
	return false

func _build_shell() -> void:
	var bg := ColorRect.new()
	bg.color = Color("#06101c")
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)

	# 1) 全屏 3D 战略沙盘
	map_canvas = MapCanvasScript.new()
	map_canvas.set_anchors_preset(Control.PRESET_FULL_RECT)
	map_canvas.node_clicked.connect(_on_node_clicked)
	map_canvas.drag_move_requested.connect(_on_drag_move)
	map_canvas.actor_badge_clicked.connect(_on_actor_badge_clicked)
	map_canvas.placement_clicked.connect(_on_placement_clicked)
	map_canvas.placement_cancelled.connect(func():
		placement_spec = {}
		_show_notice("已退出建筑现场放置模式。"))
	map_canvas.skirmish_takeover_requested.connect(_on_skirmish_takeover)
	map_canvas.camera_moved.connect(_reposition_radial_only)
	add_child(map_canvas)

	# 2) 地图内悬浮控件层
	map_overlay_layer = Control.new()
	map_overlay_layer.set_anchors_preset(Control.PRESET_FULL_RECT)
	map_overlay_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(map_overlay_layer)

	# 3) 顶部极简悬浮 HUD（安全边距，杜绝顶边/左右裁切）
	var top_panel := UiKit.make_panel(Color(0.05, 0.08, 0.13, 0.94), Color(0.28, 0.48, 0.68), 8, 1, 8)
	top_panel.set_anchors_preset(Control.PRESET_TOP_WIDE)
	top_panel.offset_left = 14
	top_panel.offset_right = -14
	top_panel.offset_top = 10
	top_panel.offset_bottom = 58
	add_child(top_panel)
	top_bar_host = HBoxContainer.new()
	top_bar_host.add_theme_constant_override("separation", 8)
	top_panel.add_child(top_bar_host)

	# 新手 3 步轻引导条（极简贴顶，完成 3 步自动隐藏）
	guide_bar = UiKit.make_panel(Color(0.04, 0.12, 0.10, 0.92), Color("#34d399"), 6, 1, 5)
	guide_bar.name = "RealtimeGuideBar"
	guide_bar.set_anchors_preset(Control.PRESET_CENTER_TOP)
	guide_bar.offset_left = -360
	guide_bar.offset_right = 360
	guide_bar.offset_top = 62
	guide_bar.offset_bottom = 88
	guide_bar.hide()
	add_child(guide_bar)
	guide_label = UiKit.make_label("", 12, Color("#bbf7d0"))
	guide_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	guide_bar.add_child(guide_label)

	# 顶部操作反馈 Toast 条
	notice_bar = UiKit.make_panel(Color(0.06, 0.11, 0.18, 0.94), UiKit.COL_GOLD, 6, 1, 6)
	notice_bar.set_anchors_preset(Control.PRESET_CENTER_TOP)
	notice_bar.offset_left = -310
	notice_bar.offset_right = 310
	notice_bar.offset_top = 92
	notice_bar.offset_bottom = 120
	notice_bar.hide()
	add_child(notice_bar)
	notice_label = UiKit.make_label("", 12, UiKit.COL_GOLD)
	notice_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	notice_bar.add_child(notice_label)

	# 3b) 右侧红警经典「战地现场快建侧边栏」（随时可收起）
	sidebar_panel = UiKit.make_panel(Color(0.04, 0.08, 0.13, 0.95), Color(0.28, 0.56, 0.78), 8, 2, 8)
	sidebar_panel.name = "RealtimeBuildSidebar"
	sidebar_panel.set_anchors_preset(Control.PRESET_RIGHT_WIDE)
	sidebar_panel.offset_left = -256
	sidebar_panel.offset_right = -14
	sidebar_panel.offset_top = 66
	sidebar_panel.offset_bottom = -160
	sidebar_panel.hide()
	add_child(sidebar_panel)
	sidebar_host = VBoxContainer.new()
	sidebar_host.add_theme_constant_override("separation", 6)
	sidebar_panel.add_child(sidebar_host)

	# 4) 底部高清单位模型横向指挥坞（加高至 144px，充足展示每张高清单位模型卡片！）
	dock_panel = UiKit.make_panel(Color(0.05, 0.08, 0.13, 0.96), Color(0.32, 0.52, 0.74), 10, 2, 10)
	dock_panel.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	dock_panel.offset_left = 14
	dock_panel.offset_right = -14
	dock_panel.offset_top = -152
	dock_panel.offset_bottom = -8
	add_child(dock_panel)
	dock_host = HBoxContainer.new()
	dock_host.add_theme_constant_override("separation", 10)
	dock_panel.add_child(dock_host)

	# 5) 中央模态浮层
	modal_layer = Control.new()
	modal_layer.set_anchors_preset(Control.PRESET_FULL_RECT)
	modal_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(modal_layer)

	# 6) 自动战斗实景演播层（位于模态浮层之上，state_changed 重绘时不中断动画）
	auto_battle_layer = Control.new()
	auto_battle_layer.set_anchors_preset(Control.PRESET_FULL_RECT)
	auto_battle_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(auto_battle_layer)

func _show_notice(text: String, warn: bool = false) -> void:
	if not is_instance_valid(notice_label):
		return
	notice_label.text = text
	notice_label.add_theme_color_override("font_color", UiKit.COL_WARN if warn else UiKit.COL_GOLD)
	notice_bar.visible = not text.is_empty()
	if text.find("行动点") >= 0 or text.find("AP") >= 0 or text.find("无剩余可移动") >= 0:
		if warn or text.find("无剩余可移动") >= 0:
			_end_turn_burst_timer = 3.2

func _exit_tree() -> void:
	_remember_active_scrolls(true, true)

func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		_remember_active_scrolls(true, true)

func _bind_scroll_bookmark(sc: ScrollContainer, key: String) -> void:
	_tracked_scrolls.append(sc)
	bookmarks.restore(sc, key)
	var vbar := sc.get_v_scroll_bar()
	if is_instance_valid(vbar):
		vbar.value_changed.connect(func(_v: float):
			if not is_instance_valid(sc):
				return
			var sid := sc.get_instance_id()
			if bookmarks.bound.has(sid) and not bookmarks.pending.has(sid):
				bookmarks.remember(sc)
				_bookmarks_dirty = true)

func _bind_h_scroll(sc: ScrollContainer, key: String, saved_offset: int) -> void:
	_tracked_h_scrolls[key] = sc
	if saved_offset <= 0:
		return
	var sid := sc.get_instance_id()
	_pending_h_scrolls[sid] = true
	_restore_h_scroll_deferred(sc, sid, saved_offset)

func _restore_h_scroll_deferred(sc: ScrollContainer, sid: int, saved_offset: int) -> void:
	for _frame in 2:
		if not is_instance_valid(sc) or not sc.is_inside_tree():
			_pending_h_scrolls.erase(sid)
			return
		await get_tree().process_frame
	if is_instance_valid(sc) and sc.is_inside_tree():
		sc.scroll_horizontal = maxi(0, saved_offset)
	_pending_h_scrolls.erase(sid)

func _remember_active_scrolls(exiting: bool = false, flush_save: bool = false) -> void:
	for sc in _tracked_scrolls:
		if is_instance_valid(sc):
			var sid := sc.get_instance_id()
			if bookmarks.bound.has(sid) and not bookmarks.pending.has(sid):
				var k := str(bookmarks.bound[sid])
				var prev := int(bookmarks.config.get_value("scroll", k, -1))
				bookmarks.remember(sc, exiting)
				if int(bookmarks.config.get_value("scroll", k, -1)) != prev:
					_bookmarks_dirty = true
			bookmarks.bound.erase(sid)
			bookmarks.pending.erase(sid)
	_tracked_scrolls.clear()
	for hk: String in _tracked_h_scrolls.keys():
		var hsc: ScrollContainer = _tracked_h_scrolls[hk]
		if is_instance_valid(hsc) and (exiting or hsc.is_visible_in_tree()):
			var hsid := hsc.get_instance_id()
			if not _pending_h_scrolls.has(hsid):
				if hk == "dock_roster":
					_dock_roster_scroll_h = hsc.scroll_horizontal
				elif hk.begins_with("dock_units/"):
					_dock_units_scroll_h[hk] = hsc.scroll_horizontal
			_pending_h_scrolls.erase(hsid)
	_tracked_h_scrolls.clear()
	if flush_save and _bookmarks_dirty:
		bookmarks.save()
		_bookmarks_dirty = false

func _clear(node: Node) -> void:
	for c in node.get_children():
		node.remove_child(c)
		c.queue_free()

func _rebuild() -> void:
	_remember_active_scrolls(false, true)
	_clear(top_bar_host)
	_clear(dock_host)
	_clear(map_overlay_layer)
	_clear(modal_layer)
	_radial_node = null
	_end_turn_btn = null
	_end_turn_style = null
	_end_turn_alert_badge = null
	_end_turn_alert_style = null
	_end_turn_alert_label = null
	_next_ready_btn = null
	_rt_clock_label = null
	_rt_funds_label = null
	_rt_wave_label = null
	_rt_pause_btn = null
	_rt_speed_btns.clear()
	_ready_breath_cards.clear()
	_end_turn_pulse_active = false
	_end_turn_alert_mode = ""
	_end_turn_ready_count = 0
	_end_turn_ready_mcvs = 0
	_end_turn_ready_ap = 0

	var slg_unlocked := GM.is_warzone_slg_unlocked()
	var has_save := slg_unlocked and Warzone.has_active_save()
	var s := Warzone.state

	top_bar_host.add_child(UiKit.make_label("铁潮：战区指挥", 15, UiKit.COL_GOLD))

	if not slg_unlocked:
		var top_lock := preload("res://scripts/ui/lock_badge.gd").make_pill("已锁定")
		top_lock.name = "WarzoneTopLockBadge"
		top_bar_host.add_child(top_lock)
		_add_spacer(top_bar_host)
		var locked_back := UiKit.make_button("返回主菜单", 13)
		locked_back.pressed.connect(func(): get_tree().change_scene_to_file("res://scenes/main.tscn"))
		top_bar_host.add_child(locked_back)
		dock_panel.hide()
		if is_instance_valid(sidebar_panel):
			sidebar_panel.hide()
		if is_instance_valid(guide_bar):
			guide_bar.hide()
		map_canvas.right_sidebar_inset = 0.0
		map_canvas.set_locked(true)
		map_canvas.set_data({}, "", "", "")
		_build_locked_modal()
		return

	map_canvas.set_locked(false)

	if has_save:
		var sup := Warzone.supply_info(s)
		var inc := Warzone.income_info(s)
		var intel := Warzone.intel_info(s)
		var is_rt := Warzone.is_realtime_mode(s)
		if is_rt:
			RealtimeSim.ensure_fields(s)
			var is_paused := bool(s.get("rt_paused", false))
			var cur_spd := float(s.get("rt_time_scale", 1.0))
			_rt_pause_btn = UiKit.make_button("▶ 继续" if is_paused else "⏸ 暂停", 12)
			_rt_pause_btn.name = "RealtimePauseBtn"
			_rt_pause_btn.tooltip_text = "快捷键 Space：随时战术暂停/继续（暂停期间也可拍建筑、造兵、派兵！）"
			_rt_pause_btn.add_theme_color_override("font_color", Color("#fde047") if is_paused else Color("#4ade80"))
			_rt_pause_btn.pressed.connect(func():
				Warzone.toggle_pause()
				_refresh_realtime_hud_labels())
			top_bar_host.add_child(_rt_pause_btn)

			for spd_v: float in [1.0, 2.0, 4.0]:
				var sbtn := UiKit.make_button("%d×" % int(spd_v), 12)
				sbtn.name = "RealtimeSpeed_%dx" % int(spd_v)
				sbtn.custom_minimum_size = Vector2(34, 0)
				var active_s := not is_paused and is_equal_approx(cur_spd, spd_v)
				sbtn.add_theme_color_override("font_color", Color("#fde047") if active_s else Color("#93c5fd"))
				var captured_spd := spd_v
				sbtn.pressed.connect(func():
					Warzone.set_time_scale(captured_spd)
					_refresh_realtime_hud_labels())
				top_bar_host.add_child(sbtn)
				_rt_speed_btns[int(spd_v)] = sbtn

			var clk := int(floor(float(s.get("rt_clock", 0.0))))
			_rt_clock_label = UiKit.make_label("%02d:%02d" % [clk / 60, clk % 60], 13, UiKit.COL_ACCENT_2)
			_rt_clock_label.name = "RealtimeClockLabel"
			top_bar_host.add_child(_rt_clock_label)

			var ips := RealtimeSim.income_per_second(s)
			_rt_funds_label = CostIcon.balance_label(
				top_bar_host, "credits",
				"$%d (+$%d/秒)" % [int(s.funds), int(round(ips))],
				12, UiKit.COL_OK
			)
			_rt_funds_label.name = "RealtimeFundsLabel"
			_rt_funds_label.tooltip_text = "实时每秒净流入资金：占领更多据点、建矿区矿场与采矿车可让资金肉眼可见飙升！"

			var wcd := maxi(0, int(ceil(float(s.get("rt_wave_countdown", 48.0)))))
			_rt_wave_label = UiKit.make_label("⚠敌袭 %02d:%02d" % [wcd / 60, wcd % 60], 12, Color("#fb923c") if wcd > 12 else Color("#ff5b5b"))
			_rt_wave_label.name = "RealtimeWaveLabel"
			_rt_wave_label.tooltip_text = "黑幕深处敌军下一次反扑进攻波倒计时预警，请提前在路口现场拍防御塔或布防！"
			top_bar_host.add_child(_rt_wave_label)

			var exp_lbl_rt := UiKit.make_label("已探 %d/%d" % [int(intel.get("explored_count", 0)), int(intel.get("total_nodes", 160))], 12, Color("#7dd3fc"))
			top_bar_host.add_child(exp_lbl_rt)

			var seen_e := (intel.get("enemies", []) as Array).size()
			var foe_lbl_rt := UiKit.make_label("视野敌军 %d股" % seen_e if seen_e > 0 else "视野无敌(黑幕中)", 12, Color("#fca5a5") if seen_e > 0 else Color("#94a3b8"))
			foe_lbl_rt.tooltip_text = "严格黑幕模式：未侦察前敌军全部隐藏于战争黑幕，请派部队前推、造雷达或呼叫侦察扫描！"
			top_bar_host.add_child(foe_lbl_rt)
		else:
			top_bar_host.add_child(UiKit.make_label("T%d/%d" % [int(s.turn), int(s.max_turns)], 14, UiKit.COL_ACCENT_2))
			var net_sign := "+" if int(inc.funds) >= 0 else ""
			var funds_lbl := CostIcon.balance_label(
				top_bar_host, "credits",
				"资金 %d（净%s%d | 税+%d 铁+%d 矿+%d 维-%d）" % [
					int(s.funds), net_sign, int(inc.funds),
					int(inc.get("territory_funds", 0)), int(inc.get("rail_bonus_funds", 0)),
					int(inc.get("mining_funds", 0)), int(inc.upkeep_funds)
				],
				12, UiKit.COL_OK
			)
			funds_lbl.tooltip_text = "五维新收益体系：\n• 领地税 +%d（连通据点征税，断供为 0）\n• 铁路红利 +%d（铁路枢纽/兵站连通奖励）\n• 采矿总计 +%d（基地采矿车 +%d[%d辆] + 矿区矿场 +%d[%d座]；矿区连通可直接建矿场额外加矿）\n• 军团维护 -%d（维修厂覆盖区内军团减半，已省 $%d）\n• 额外横财：清剿野区宝箱（+$360~720）与击溃未来公司白军悬赏！" % [
				int(inc.get("territory_funds", 0)), int(inc.get("rail_bonus_funds", 0)),
				int(inc.get("mining_funds", 0)),
				int(inc.get("harvester_mining_funds", 0)), int(inc.get("total_harvesters", 0)),
				int(inc.get("mine_refinery_funds", 0)), int(inc.get("total_mine_refineries", 0)),
				int(inc.upkeep_funds), int(inc.get("upkeep_saved", 0))
			]
			var cap_lbl := UiKit.make_label("运力 %d/%d" % [int(sup.capacity_used), int(sup.capacity_max)], 12, UiKit.COL_GOLD if int(sup.capacity_used) < int(sup.capacity_max) else UiKit.COL_WARN)
			cap_lbl.tooltip_text = "全军团编制运力上限（占领枢纽/兵站或展开 MCV 基地可提高上限）。"
			top_bar_host.add_child(cap_lbl)

			var exp_lbl := UiKit.make_label("探索 %d/%d" % [int(intel.get("explored_count", 0)), int(intel.get("total_nodes", 160))], 12, Color("#7dd3fc"))
			exp_lbl.tooltip_text = "9 倍大世界已揭开迷雾的节点数（含 48 处野区；右上小地图可点击瞬移镜头）。"
			top_bar_host.add_child(exp_lbl)

			var ft_cnt := int(intel.get("alive_futuretech_forces", 0))
			var foe_lbl := UiKit.make_label("敌 %d股%s" % [int(intel.get("alive_enemy_forces", 0)), "(白%d)" % ft_cnt if ft_cnt > 0 else ""], 12, Color("#f4f8ff") if ft_cnt > 0 else Color("#fca5a5"))
			foe_lbl.tooltip_text = "全图敌军总量（其中亮白色「未来公司」军团 %d 股，会随机从野区出没骚扰，击溃有高额悬赏）。" % ft_cnt
			top_bar_host.add_child(foe_lbl)

			var mcv_dep := 0
			var mcv_mob := 0
			for mcv: Dictionary in s.get("player_mcvs", []):
				if bool(mcv.get("alive", true)):
					if bool(mcv.get("deployed", false)):
						mcv_dep += 1
					else:
						mcv_mob += 1
			top_bar_host.add_child(UiKit.make_label("MCV %d展/%d车" % [mcv_dep, mcv_mob], 12, Color("#fde047")))

		var ce := int(s.get("command_energy", 0))
		var ce_max := int(s.get("command_energy_max", Rules.strategic_energy_max(s)))
		var en_lbl := UiKit.make_label("⚡%d/%d" % [ce, ce_max], 12, Color("#38bdf8"))
		en_lbl.tooltip_text = "战略指令能量（自动回复 +%d，用于呼叫侦察扫描、超时空转移、铁幕护盾、空降伞兵与轨道轰炸）" % Rules.strategic_energy_regen(s)
		top_bar_host.add_child(en_lbl)

		if is_rt:
			var sb_toggle := UiKit.make_button("快建栏 ▸" if not sidebar_collapsed else "◂ 展开快建", 12)
			sb_toggle.name = "ToggleSidebarBtn"
			sb_toggle.add_theme_color_override("font_color", Color("#4ade80"))
			sb_toggle.pressed.connect(func():
				sidebar_collapsed = not sidebar_collapsed
				_rebuild())
			top_bar_host.add_child(sb_toggle)

		var warn_text := ""
		var warn_col := Color("#93c5fd")
		if not sup.cut_legions.is_empty():
			warn_text = "断供(%d)" % sup.cut_legions.size()
			warn_col = Color("#ff7b7b")
		else:
			for rep: Dictionary in s.get("reports", []):
				if str(rep.get("kind", "")) == "threat":
					warn_text = "敌情预警!"
					warn_col = Color("#fde047")
					break
		var rep_btn := UiKit.make_button(warn_text if not warn_text.is_empty() else "战报(%d)" % s.get("reports", []).size(), 12)
		rep_btn.add_theme_color_override("font_color", warn_col)
		rep_btn.pressed.connect(func():
			show_reports_drawer = not show_reports_drawer
			_rebuild())
		top_bar_host.add_child(rep_btn)

	_add_spacer(top_bar_host)

	var armory_btn := UiKit.make_button("军工改造局 (%d建/%d兵)" % [MetaProgress.warzone_building_mods_equipped.size(), MetaProgress.warzone_active_unit_mods().size()], 12)
	armory_btn.name = "WarzoneArmoryBtn"
	armory_btn.add_theme_color_override("font_color", Color("#38bdf8"))
	armory_btn.tooltip_text = "战局外专属定制：3 套开局战略学说 + 13 类基地建筑 2 选 1 改装 + 34 种兵种专属战略/RTS 改造特技！"
	armory_btn.pressed.connect(func():
		show_armory_popup = not show_armory_popup
		show_tech_tree_popup = false
		show_recruit_popup = false
		show_build_popup = false
		show_defense_popup = false
		targeting_power_id = ""
		_rebuild())
	top_bar_host.add_child(armory_btn)

	var tech_btn := UiKit.make_button("战略科技树 (%d/%d)" % [MetaProgress.warzone_techs.size(), TechTree.node_count()], 12)
	tech_btn.name = "WarzoneTechTreeBtn"
	tech_btn.add_theme_color_override("font_color", Color("#fde047"))
	tech_btn.tooltip_text = "40 节点永久战区科技树：数值强化消耗军需券，性质机制（如跨格行军+1、额外AP、基地扩编）消耗战略点(核心)。"
	tech_btn.pressed.connect(func():
		show_tech_tree_popup = not show_tech_tree_popup
		show_armory_popup = false
		show_recruit_popup = false
		show_build_popup = false
		show_defense_popup = false
		targeting_power_id = ""
		_rebuild())
	top_bar_host.add_child(tech_btn)

	if has_save:
		var cov_btn := UiKit.make_button("科技覆盖网" + (" ●" if show_tech_overlay else ""), 12)
		cov_btn.name = "TechOverlayBtn"
		cov_btn.toggle_mode = true
		cov_btn.button_pressed = show_tech_overlay
		cov_btn.add_theme_color_override("font_color", Color("#c084fc") if show_tech_overlay else Color("#93c5fd"))
		cov_btn.tooltip_text = "在大地图高亮各科技建筑（兵营/重工/雷达/作战实验室/超武）的辐射跳数覆盖范围"
		cov_btn.pressed.connect(func():
			show_tech_overlay = not show_tech_overlay
			_rebuild())
		top_bar_host.add_child(cov_btn)

		var ov_btn := UiKit.make_button("全图俯瞰", 12)
		ov_btn.pressed.connect(func(): map_canvas.overview_camera())
		top_bar_host.add_child(ov_btn)

		var cam_btn := UiKit.make_button("聚焦前线", 12)
		cam_btn.pressed.connect(func(): map_canvas.focus_node(selected_node))
		top_bar_host.add_child(cam_btn)

		var restart_btn := UiKit.make_button("重开战区", 12)
		restart_btn.pressed.connect(func():
			show_reports_drawer = false
			show_recruit_popup = false
			show_build_popup = false
			Warzone.reset_campaign()
			_show_notice("已重置战区进度，可重新选择阵营开局。"))
		top_bar_host.add_child(restart_btn)

	var back_btn := UiKit.make_button("返回主菜单", 12)
	back_btn.pressed.connect(func(): get_tree().change_scene_to_file("res://scenes/main.tscn"))
	top_bar_host.add_child(back_btn)

	if not has_save:
		dock_panel.hide()
		if is_instance_valid(sidebar_panel):
			sidebar_panel.hide()
		if is_instance_valid(guide_bar):
			guide_bar.hide()
		map_canvas.right_sidebar_inset = 0.0
		map_canvas.set_data({}, "", "", "")
		if show_armory_popup:
			_build_armory_popup()
		elif show_tech_tree_popup:
			_build_tech_tree_popup()
		else:
			_build_start_modal()
		return

	_ensure_valid_selection(s)
	var is_rt_active := Warzone.is_realtime_mode(s) and str(s.get("phase", "active")) == "active"
	var show_sidebar := is_rt_active and not sidebar_collapsed and not show_armory_popup and not show_tech_tree_popup
	map_canvas.right_sidebar_inset = 252.0 if show_sidebar else 0.0
	map_canvas.set_data(s, selected_node, selected_actor_kind, selected_actor_id)
	map_canvas.set_tech_overlay(show_tech_overlay or show_build_popup or show_defense_popup or show_recruit_popup)
	dock_panel.show()
	_build_bottom_dock(s)

	if is_instance_valid(sidebar_panel):
		if show_sidebar:
			sidebar_panel.show()
			_build_realtime_sidebar(s)
		else:
			sidebar_panel.hide()
	if is_instance_valid(guide_bar):
		var gtxt := RealtimeSim.guide_hint_text(s) if is_rt_active else ""
		if not gtxt.is_empty():
			guide_label.text = gtxt
			guide_bar.show()
		else:
			guide_bar.hide()

	var phase := str(s.get("phase", "active"))
	if show_reports_drawer:
		_build_reports_drawer(s)

	if show_armory_popup:
		_build_armory_popup()
	elif show_tech_tree_popup:
		_build_tech_tree_popup()
	else:
		match phase:
			"active":
				_build_strategic_powers_bar(s)
				_build_radial_menu(s)
				if not (s.get("rt_pending_boon", {}) as Dictionary).is_empty():
					_build_boon_modal(s)
				elif show_end_turn_confirm:
					_build_unspent_ap_confirm_modal(s)
				elif show_recruit_popup:
					_build_recruit_popup(s)
				elif show_build_popup:
					_build_facility_popup(s)
				elif show_defense_popup:
					_build_defense_popup(s)
			"engagements":
				_build_engagement_modal(s)
			"battle":
				_build_pending_battle_modal(s)
			"victory", "defeat":
				_build_finish_modal(s)

func _ensure_valid_selection(s: Dictionary) -> void:
	if selected_actor_kind == "legion":
		var leg := Warzone.get_legion(selected_actor_id, s)
		if leg.is_empty() or leg.units.is_empty():
			for row: Dictionary in s.player_legions:
				if not row.units.is_empty():
					selected_actor_id = str(row.id)
					selected_node = str(row.node)
					return
	elif selected_actor_kind == "mcv":
		var mcv := Warzone.get_mcv(selected_actor_id, s)
		if mcv.is_empty() or not bool(mcv.get("alive", true)):
			selected_actor_kind = "legion"
			if not s.player_legions.is_empty():
				selected_actor_id = str(s.player_legions[0].id)
				selected_node = str(s.player_legions[0].node)

## ==================== 底部高清单位模型横向指挥坞 ====================

func _build_bottom_dock(s: Dictionary) -> void:
	var sup := Warzone.supply_info(s)
	var phase_active := str(s.get("phase", "")) == "active"
	var ally_col := HouseColor.player_color()
	var country := str(s.get("country", WorldMap.FACTION_ALLIED))

	# 1) 左侧：部队 & MCV 带缩略模型切换卡
	var roster_col := VBoxContainer.new()
	roster_col.add_theme_constant_override("separation", 5)
	roster_col.custom_minimum_size = Vector2(360, 0)
	dock_host.add_child(roster_col)

	var head_row := HBoxContainer.new()
	head_row.add_theme_constant_override("separation", 6)
	roster_col.add_child(head_row)
	var ready_total := Warzone.ready_actor_count(s)
	head_row.add_child(UiKit.make_label("战区部队与基地车" + ("（%d 支可移动）" % ready_total if ready_total > 0 else "（本回合全员已行动）"), 11, Color("#4ade80") if ready_total > 0 else UiKit.COL_DIM))
	_add_spacer(head_row)
	var next_btn := UiKit.make_button("下一可动 (Tab)" if ready_total > 0 else "无待命", 11)
	next_btn.name = "NextReadyActorBtn"
	next_btn.disabled = not phase_active or ready_total == 0
	if phase_active and ready_total > 0:
		next_btn.add_theme_color_override("font_color", Color("#fde047"))
	next_btn.tooltip_text = "切换到下一支仍有行动点（AP）的可移动部队并聚焦镜头（快捷键 Tab）"
	next_btn.pressed.connect(_select_next_ready_actor)
	head_row.add_child(next_btn)
	_next_ready_btn = next_btn

	var cards_scroll := ScrollContainer.new()
	cards_scroll.name = "WarzoneDockRosterScroll"
	cards_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cards_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	cards_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	roster_col.add_child(cards_scroll)
	_bind_h_scroll(cards_scroll, "dock_roster", _dock_roster_scroll_h)

	var cards_row := HBoxContainer.new()
	cards_row.add_theme_constant_override("separation", 6)
	cards_row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	cards_scroll.add_child(cards_row)

	for leg: Dictionary in s.player_legions:
		if leg.get("units", []).is_empty():
			continue
		var lid := str(leg.id)
		var is_sel := selected_actor_kind == "legion" and selected_actor_id == lid
		var cut := str(sup.status.get(str(leg.node), "cut")) == "cut"
		var ap := int(leg.get("ap", 0))
		var can_act := phase_active and ap > 0
		var lead_uid := _lead_unit_id(leg.units, country)
		var card := _make_actor_tab_card(
			lead_uid, false, ally_col,
			"%s (%d)" % [str(leg.get("short", leg.name)), leg.units.size()],
			"%s · %s%s" % [WorldMap.node_name(str(leg.node)).substr(0, 4), "可动 %dAP" % ap if can_act else "已行动", " 断供" if cut else ""],
			is_sel, cut, can_act,
			func():
				selected_actor_kind = "legion"
				selected_actor_id = lid
				selected_node = str(leg.node)
				show_build_popup = false
				map_canvas.focus_node(selected_node)
				_rebuild()
		)
		card.custom_minimum_size = Vector2(114, 0)
		cards_row.add_child(card)

	var mcv_uid := WorldMap.mcv_unit_id(country)
	for mcv: Dictionary in s.get("player_mcvs", []):
		if not bool(mcv.get("alive", true)):
			continue
		var mid := str(mcv.id)
		var is_sel := selected_actor_kind == "mcv" and selected_actor_id == mid
		var dep := bool(mcv.get("deployed", false))
		var ap := int(mcv.get("ap", 0))
		var can_act := phase_active and ap > 0 and not dep
		var card := _make_actor_tab_card(
			WorldMap.hq_building_id(country) if dep else mcv_uid, dep, Color("#ffd24a"),
			"%s %s" % [str(mcv.get("short", "MCV")), "基地" if dep else "机动"],
			"%s · %s" % [WorldMap.node_name(str(mcv.node)).substr(0, 4), "已展开" if dep else ("可动 %dAP" % ap if can_act else "已行动")],
			is_sel, false, can_act,
			func():
				selected_actor_kind = "mcv"
				selected_actor_id = mid
				selected_node = str(mcv.node)
				show_recruit_popup = false
				map_canvas.focus_node(selected_node)
				_rebuild()
		)
		card.custom_minimum_size = Vector2(114, 0)
		cards_row.add_child(card)

	# 2) 中间：真实红警单位模型卡片栏 或 MCV 4 槽建造模型栏
	var mid_panel := UiKit.make_panel(Color(0.07, 0.11, 0.17, 0.92), Color(0.24, 0.42, 0.58), 6, 1, 8)
	mid_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	dock_host.add_child(mid_panel)
	var mid_col := VBoxContainer.new()
	mid_col.add_theme_constant_override("separation", 4)
	mid_panel.add_child(mid_col)

	if selected_actor_kind == "mcv":
		_build_dock_mcv_section(mid_col, s, phase_active, ally_col, country)
	else:
		_build_dock_legion_section(mid_col, s, sup, phase_active, ally_col)

	# 3) 右侧：醒目「结束回合」大按钮 + 右下角四档常驻呼吸闪烁提醒卡（无论耗尽或未耗尽 AP 均有清晰提醒）
	var bd := Warzone.ready_actor_breakdown(s)
	var ready_cnt := int(bd.total)
	var ready_legions := int(bd.legions)
	var ready_mcvs := int(bd.mcvs)
	var ready_ap := int(bd.get("total_ap", 0))
	var sel_spent := _is_selected_actor_out_of_ap(s)
	var no_ap_left := phase_active and ready_cnt == 0
	var legions_done_mcv_only := phase_active and ready_legions == 0 and ready_mcvs > 0
	var actor_spent_mode := phase_active and ready_cnt > 0 and not legions_done_mcv_only and sel_spent
	var has_unspent_mode := phase_active and ready_cnt > 0 and not legions_done_mcv_only and not sel_spent

	_end_turn_ready_count = ready_cnt
	_end_turn_ready_mcvs = ready_mcvs
	_end_turn_ready_ap = ready_ap
	if no_ap_left:
		_end_turn_alert_mode = "no_ap_all"
	elif legions_done_mcv_only:
		_end_turn_alert_mode = "legions_done_mcv_only"
	elif actor_spent_mode:
		_end_turn_alert_mode = "actor_spent"
	elif has_unspent_mode:
		_end_turn_alert_mode = "has_unspent_ap"
	else:
		_end_turn_alert_mode = ""
	_end_turn_pulse_active = no_ap_left or legions_done_mcv_only

	var end_col := VBoxContainer.new()
	end_col.add_theme_constant_override("separation", 4)
	end_col.custom_minimum_size = Vector2(214, 0)
	end_col.size_flags_vertical = Control.SIZE_EXPAND_FILL
	dock_host.add_child(end_col)

	# 独立悬浮在右下角「结束回合」按钮正上方的醒目可点击闪烁提醒条（不挤占底栏高度、高对比外发光）
	var alert_style := StyleBoxFlat.new()
	alert_style.bg_color = Color(0.06, 0.24, 0.17, 0.96) if has_unspent_mode else Color(0.56, 0.22, 0.03, 0.98)
	alert_style.border_color = Color("#4ade80") if has_unspent_mode else Color("#fbbf24")
	alert_style.set_border_width_all(2)
	alert_style.set_corner_radius_all(8)
	alert_style.content_margin_left = 10
	alert_style.content_margin_right = 10
	alert_style.content_margin_top = 6
	alert_style.content_margin_bottom = 6
	alert_style.shadow_size = 7 if has_unspent_mode else 10
	alert_style.shadow_color = Color(0.22, 0.88, 0.52, 0.45) if has_unspent_mode else Color(1.0, 0.65, 0.08, 0.72)
	var alert_badge := PanelContainer.new()
	alert_badge.name = "EndTurnPulseBadge"
	alert_badge.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	alert_badge.offset_left = -316
	alert_badge.offset_right = -14
	alert_badge.offset_top = -196
	alert_badge.offset_bottom = -156
	alert_badge.mouse_filter = Control.MOUSE_FILTER_STOP
	alert_badge.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	alert_badge.add_theme_stylebox_override("panel", alert_style)
	alert_badge.visible = phase_active and (not _end_turn_alert_mode.is_empty() or _end_turn_burst_timer > 0.0)
	alert_badge.tooltip_text = "本回合已无剩余行动点，点击此处或下方按钮立即结束回合" if no_ap_left else "当前仍有 %d 支单位未耗尽 AP（余 %d 点），点击快速切换定位（快捷键 Tab）" % [ready_cnt, ready_ap]
	alert_badge.gui_input.connect(func(ev: InputEvent):
		if ev is InputEventMouseButton and (ev as InputEventMouseButton).pressed and (ev as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
			if _end_turn_alert_mode == "no_ap_all" or _end_turn_ready_count == 0:
				_trigger_end_turn()
			else:
				_select_next_ready_actor())
	var alert_text := "⚡ 本回合无行动 · 点击结束回合 ▼"
	if legions_done_mcv_only:
		alert_text = "⚡ 军团已无行动 · 剩 %d 辆 MCV (%d AP) ▼" % [ready_mcvs, maxi(1, ready_ap)]
	elif has_unspent_mode:
		alert_text = "● 尚有 %d 支未耗尽 AP（余 %d 点）· 点此/Tab" % [ready_cnt, maxi(1, ready_ap)]
	elif not no_ap_left:
		alert_text = "⚡ 本队无行动 · 尚有 %d 支未耗尽 AP (%d 点) ▼" % [maxi(1, ready_cnt), maxi(1, ready_ap)]
	var alert_lbl := UiKit.make_label(alert_text, 12, Color("#bbf7d0") if has_unspent_mode else Color("#fef08a"))
	alert_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	alert_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	alert_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	alert_badge.add_child(alert_lbl)
	map_overlay_layer.add_child(alert_badge)
	_end_turn_alert_badge = alert_badge
	_end_turn_alert_style = alert_style
	_end_turn_alert_label = alert_lbl

	var btn_text := "结束回合 · 推进战局\n尚有 %d 支未耗尽 AP（余 %d 点）" % [ready_cnt, ready_ap]
	if no_ap_left:
		btn_text = "⚡ 结束回合 · 推进战局\n本回合已无剩余行动点"
	elif legions_done_mcv_only:
		btn_text = "⚡ 结束回合 · 推进战局\n军团已无行动（剩 %d 辆 MCV）" % ready_mcvs
	var end_btn := UiKit.make_button(btn_text, 13)
	end_btn.name = "EndTurnButton"
	end_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	end_btn.size_flags_vertical = Control.SIZE_EXPAND_FILL
	end_btn.add_theme_color_override("font_color", Color("#fef08a") if _end_turn_pulse_active else UiKit.COL_GOLD)
	end_btn.disabled = not phase_active
	if phase_active:
		var pulse_sb := StyleBoxFlat.new()
		pulse_sb.bg_color = Color(0.46, 0.22, 0.04, 0.98) if _end_turn_pulse_active else Color(0.15, 0.19, 0.26, 0.96)
		pulse_sb.border_color = Color("#fbbf24") if _end_turn_pulse_active else Color(0.30, 0.46, 0.66, 1.0)
		pulse_sb.set_border_width_all(2 if _end_turn_pulse_active else 1)
		pulse_sb.set_corner_radius_all(8)
		pulse_sb.content_margin_left = 8
		pulse_sb.content_margin_right = 8
		pulse_sb.content_margin_top = 6
		pulse_sb.content_margin_bottom = 6
		if _end_turn_pulse_active:
			pulse_sb.shadow_size = 10
			pulse_sb.shadow_color = Color(1.0, 0.68, 0.08, 0.65)
		end_btn.add_theme_stylebox_override("normal", pulse_sb)
		end_btn.add_theme_stylebox_override("hover", pulse_sb)
		end_btn.add_theme_stylebox_override("pressed", pulse_sb)
		end_btn.add_theme_stylebox_override("focus", pulse_sb)
		_end_turn_style = pulse_sb
	end_btn.pressed.connect(_request_end_turn)
	end_col.add_child(end_btn)
	_end_turn_btn = end_btn

func _request_end_turn() -> void:
	if Warzone.ready_actor_count() > 0:
		show_recruit_popup = false
		show_build_popup = false
		show_defense_popup = false
		show_tech_tree_popup = false
		show_end_turn_confirm = true
		_rebuild()
		return
	_trigger_end_turn()

func _trigger_end_turn() -> void:
	show_end_turn_confirm = false
	show_recruit_popup = false
	show_build_popup = false
	show_defense_popup = false
	_end_turn_burst_timer = 0.0
	if Warzone.end_turn():
		_show_notice("已推进至第 %d 回合。" % int(Warzone.state.get("turn", 1)))
	else:
		_show_notice(Warzone.error, true)

func _build_unspent_ap_confirm_modal(s: Dictionary) -> void:
	var bd := Warzone.ready_actor_breakdown(s)
	var actors: Array = bd.get("actors", [])
	if actors.is_empty():
		show_end_turn_confirm = false
		return
	var dismiss := func():
		show_end_turn_confirm = false
		_rebuild()
	var modal_h := clampf(210.0 + float(mini(actors.size(), 6)) * 38.0, 250.0, 460.0)
	var col := _make_centered_modal(540.0, modal_h, Color("#fbbf24"), dismiss)
	col.get_parent().name = "UnspentApConfirmModal"

	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 8)
	col.add_child(head)
	head.add_child(_wrap_label("⚠ 尚有 %d 支单位未耗尽 AP（共余 %d 点）" % [actors.size(), int(bd.get("total_ap", 0))], 18, Color("#fde047")))
	var close_b := UiKit.make_button("✕ 取消 (Esc)", 11)
	close_b.pressed.connect(dismiss)
	head.add_child(close_b)

	col.add_child(_wrap_label("直接结束回合将放弃以下单位本回合剩余的行动点（AP）。你可以点击右侧「定位操作」立即切过去行动：", 12, Color("#cbd5e1")))

	var sc := ScrollContainer.new()
	sc.name = "WarzoneUnspentApScroll"
	sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	col.add_child(sc)
	_bind_scroll_bookmark(sc, "warzone_unspent_ap")
	var list := VBoxContainer.new()
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list.add_theme_constant_override("separation", 6)
	sc.add_child(list)

	for row: Dictionary in actors:
		var item_panel := UiKit.make_panel(Color(0.08, 0.13, 0.21, 0.96), Color("#4ade80") if str(row.kind) == "legion" else Color("#fbbf24"), 6, 1, 6)
		list.add_child(item_panel)
		var hb := HBoxContainer.new()
		hb.add_theme_constant_override("separation", 8)
		item_panel.add_child(hb)
		var kind_tag := "【军团】" if str(row.kind) == "legion" else "【机动MCV】"
		hb.add_child(UiKit.make_label("%s %s · 驻地：%s" % [kind_tag, str(row.name), WorldMap.node_name(str(row.node))], 12, Color.WHITE))
		_add_spacer(hb)
		hb.add_child(UiKit.make_label("余 %d/%d AP" % [int(row.ap), int(row.max_ap)], 12, Color("#4ade80") if str(row.kind) == "legion" else Color("#fde047")))
		var loc_btn := UiKit.make_button("定位操作", 11)
		loc_btn.add_theme_color_override("font_color", Color("#fde047"))
		var ak := str(row.kind)
		var aid := str(row.id)
		var anode := str(row.node)
		var aname := str(row.name)
		loc_btn.pressed.connect(func():
			show_end_turn_confirm = false
			selected_actor_kind = ak
			selected_actor_id = aid
			selected_node = anode
			map_canvas.focus_node(anode)
			_rebuild()
			_show_notice("已定位未耗尽 AP 单位：%s（可继续移动或执行指令）。" % aname))
		hb.add_child(loc_btn)

	var btn_row := HBoxContainer.new()
	btn_row.add_theme_constant_override("separation", 10)
	col.add_child(btn_row)

	var next_b := UiKit.make_button("定位下一可动 (Tab)", 13)
	next_b.name = "ConfirmFocusNextReadyBtn"
	next_b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	next_b.custom_minimum_size = Vector2(0, 40)
	next_b.add_theme_color_override("font_color", Color("#4ade80"))
	next_b.pressed.connect(func():
		show_end_turn_confirm = false
		_select_next_ready_actor())
	btn_row.add_child(next_b)

	var force_b := UiKit.make_button("仍要结束回合", 13)
	force_b.name = "ConfirmForceEndTurnBtn"
	force_b.custom_minimum_size = Vector2(142, 40)
	force_b.add_theme_color_override("font_color", Color("#fbbf24"))
	force_b.pressed.connect(_trigger_end_turn)
	btn_row.add_child(force_b)

func _is_selected_actor_out_of_ap(s: Dictionary) -> bool:
	if selected_actor_kind == "legion":
		var leg := Warzone.get_legion(selected_actor_id, s)
		return not leg.is_empty() and not leg.get("units", []).is_empty() and int(leg.get("ap", 0)) <= 0
	if selected_actor_kind == "mcv":
		var mcv := Warzone.get_mcv(selected_actor_id, s)
		return not mcv.is_empty() and bool(mcv.get("alive", true)) and not bool(mcv.get("deployed", false)) and int(mcv.get("ap", 0)) <= 0
	return false

func _make_actor_tab_card(entity_id: String, is_building: bool, col: Color, title_txt: String, sub_txt: String, selected: bool, warn: bool, can_act: bool, cb: Callable) -> Control:
	var border := Color("#fde047") if selected else (UiKit.COL_WARN if warn else (Color("#4ade80") if can_act else Color("#334155")))
	var bg := Color(0.11, 0.22, 0.36, 0.96) if selected else (Color(0.08, 0.16, 0.24, 0.95) if can_act else Color(0.05, 0.09, 0.14, 0.88))
	var panel := UiKit.make_panel(bg, border, 6, 2 if (selected or can_act) else 1, 5)
	if can_act:
		var sb := panel.get_theme_stylebox("panel")
		if sb is StyleBoxFlat:
			var dup_sb: StyleBoxFlat = sb.duplicate()
			panel.add_theme_stylebox_override("panel", dup_sb)
			_ready_breath_cards.append({
				"style": dup_sb,
				"phase": float(_ready_breath_cards.size()) * 0.55,
				"bg_a": bg,
				"bg_b": Color(0.18, 0.34, 0.52, 0.98) if selected else Color(0.10, 0.28, 0.32, 0.98),
				"bd_a": border,
				"bd_b": Color("#ffffff") if selected else Color("#bbf7d0")
			})
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	panel.mouse_filter = Control.MOUSE_FILTER_STOP
	panel.gui_input.connect(func(ev: InputEvent):
		if ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT:
			cb.call())

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 2)
	vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_child(vb)

	var mv := UnitModelViewScript.new()
	mv.custom_minimum_size = Vector2(56, 38)
	mv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mv.size_flags_vertical = Control.SIZE_EXPAND_FILL
	mv.setup(entity_id, is_building, col, true)
	panel.mouse_entered.connect(func(): mv.set_hovering(true))
	panel.mouse_exited.connect(func(): mv.set_hovering(false))
	vb.add_child(mv)

	var t1 := UiKit.make_label(title_txt, 11, Color("#fde047") if selected else (Color.WHITE if can_act else Color("#94a3b8")))
	t1.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	t1.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vb.add_child(t1)

	var t2 := UiKit.make_label(sub_txt, 10, UiKit.COL_WARN if warn else (Color("#4ade80") if can_act else Color("#64748b")))
	t2.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	t2.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vb.add_child(t2)
	return panel

func _build_dock_legion_section(parent: VBoxContainer, s: Dictionary, sup: Dictionary, phase_active: bool, ally_col: Color) -> void:
	var leg := Warzone.get_legion(selected_actor_id, s)
	if leg.is_empty():
		parent.add_child(UiKit.make_label("请选择一支军团或基地车", 13, UiKit.COL_DIM))
		return
	var cur := str(leg.node)
	var cur_sup := str(sup.status.get(cur, "cut"))
	var has_rep := Rules.node_in_facility_aura(s, cur, "repair_bay")
	var hdr := HBoxContainer.new()
	hdr.add_theme_constant_override("separation", 8)
	parent.add_child(hdr)
	hdr.add_child(UiKit.make_label("%s · 驻地：%s（%d/%d 编队 · 均血 %d%%）" % [
		str(leg.name), WorldMap.node_name(cur), leg.units.size(), WorldMap.MAX_LEGION_UNITS,
		int(round(Rules.average_hp(leg.units) * 100.0))
	], 12, UiKit.COL_WARN if cur_sup == "cut" else UiKit.COL_ACCENT_2))
	if has_rep:
		hdr.add_child(UiKit.make_label("[维修厂光环：回合末自动修护 35%]", 11, UiKit.COL_OK))
	elif cur_sup == "cut":
		hdr.add_child(UiKit.make_label("[断供：请展开 MCV 或接通补给]", 11, Color("#ff8a8a")))

	var scroll := ScrollContainer.new()
	scroll.name = "WarzoneDockUnitsScroll"
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	parent.add_child(scroll)
	var units_scroll_key := "dock_units/" + str(leg.id)
	_bind_h_scroll(scroll, units_scroll_key, int(_dock_units_scroll_h.get(units_scroll_key, 0)))

	var strip := HBoxContainer.new()
	strip.add_theme_constant_override("separation", 7)
	scroll.add_child(strip)

	# 每一张单位卡展示高清红警单位模型（支持悬停加速 360° 旋转 + 全员柔和呼吸动效！）
	var leg_can_act := phase_active and int(leg.get("ap", 0)) > 0
	for u: Dictionary in leg.units:
		var uid := str(u.id)
		var stars := "★★" if int(u.rank) >= 2 else ("★" if int(u.rank) == 1 else "")
		var hp_pct := int(round(float(u.hp) * 100.0))
		var col := UiKit.COL_OK if hp_pct >= 75 else (UiKit.COL_GOLD if hp_pct >= 45 else UiKit.COL_WARN)
		var card_bg := Color(0.09, 0.16, 0.25, 0.96)
		var card := UiKit.make_panel(card_bg, col, 6, 2 if leg_can_act else 1, 4)
		if phase_active:
			var csb := card.get_theme_stylebox("panel")
			if csb is StyleBoxFlat:
				var cdup: StyleBoxFlat = csb.duplicate()
				card.add_theme_stylebox_override("panel", cdup)
				_ready_breath_cards.append({
					"style": cdup,
					"phase": float(_ready_breath_cards.size()) * 0.42,
					"bg_a": card_bg,
					"bg_b": Color(0.13, 0.25, 0.38, 0.98) if leg_can_act else Color(0.11, 0.18, 0.28, 0.96),
					"bd_a": col,
					"bd_b": col.lerp(Color.WHITE, 0.55 if leg_can_act else 0.22)
				})
		card.custom_minimum_size = Vector2(88, 86)
		var skin_nm := UnitModelViewScript.equipped_skin_name(uid)
		card.tooltip_text = "%s %s · 耐久 %d%% · 每回合维护 -$%d%s" % [
			WorldMap.unit_name(uid), stars, hp_pct, WorldMap.unit_upkeep(uid),
			" · 皮肤：%s" % skin_nm if not skin_nm.is_empty() else ""
		]
		strip.add_child(card)

		var cc := VBoxContainer.new()
		cc.add_theme_constant_override("separation", 2)
		card.add_child(cc)

		var mv := UnitModelViewScript.new()
		mv.custom_minimum_size = Vector2(76, 46)
		mv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		mv.setup(uid, false, ally_col, true)
		card.mouse_entered.connect(func(): mv.set_hovering(true))
		card.mouse_exited.connect(func(): mv.set_hovering(false))
		cc.add_child(mv)

		var name_txt := (stars + " " if not stars.is_empty() else "") + WorldMap.unit_name(uid).substr(0, 5)
		var nm := UiKit.make_label(name_txt, 10, Color("#fef08a") if not stars.is_empty() else Color.WHITE)
		nm.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		cc.add_child(nm)

		# 真实彩色耐久进度条
		var bar := ProgressBar.new()
		bar.min_value = 0.0
		bar.max_value = 100.0
		bar.value = float(hp_pct)
		bar.show_percentage = false
		bar.custom_minimum_size = Vector2(0, 6)
		bar.modulate = col
		cc.add_child(bar)

	# 末尾「+ 基地征兵」空槽按钮（从车厂/兵营覆盖范围内基地出厂并行军汇合）
	var max_leg_u := Rules.max_legion_units()
	var rec_btn := UiKit.make_button("+ 基地征兵\n(%d/%d)" % [leg.units.size(), max_leg_u], 11)
	rec_btn.custom_minimum_size = Vector2(88, 86)
	rec_btn.disabled = not phase_active or cur_sup == "cut" or (Rules.node_can_recruit_hub(s, str(leg.node)) and leg.units.size() >= max_leg_u)
	rec_btn.add_theme_color_override("font_color", Color("#7dd3fc"))
	rec_btn.pressed.connect(func():
		recruit_base_node = ""
		show_recruit_popup = not show_recruit_popup
		show_build_popup = false
		show_defense_popup = false
		_rebuild())
	strip.add_child(rec_btn)

func _build_dock_mcv_section(parent: VBoxContainer, s: Dictionary, phase_active: bool, ally_col: Color, country: String) -> void:
	var mcv := Warzone.get_mcv(selected_actor_id, s)
	if mcv.is_empty():
		return
	var nid := str(mcv.node)
	var dep := bool(mcv.get("deployed", false))
	var hdr := HBoxContainer.new()
	hdr.add_theme_constant_override("separation", 8)
	parent.add_child(hdr)
	hdr.add_child(UiKit.make_label("%s · 位置：%s · %s（AP %d/%d）" % [
		str(mcv.name), WorldMap.node_name(nid),
		"已展开前线基地（独立补给源 + 运力+4）" if dep else "机动状态（拖拽至己方节点前推或就地展开）",
		int(mcv.get("ap", 0)), int(mcv.get("max_ap", 2))
	], 12, Color("#fde047")))

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	parent.add_child(row)

	var mcv_rng := Rules.mcv_range()
	var prod_rng := Rules.production_range("war_factory")
	if not dep:
		var mcv_preview := UnitModelViewScript.new()
		mcv_preview.custom_minimum_size = Vector2(88, 76)
		mcv_preview.setup(WorldMap.mcv_unit_id(country), false, Color("#ffd24a"), true)
		row.add_child(mcv_preview)

		var chk := Warzone.can_deploy_mcv(selected_actor_id, s)
		var dep_btn := UiKit.make_button("展开为前线基地 (-1 AP)", 13)
		dep_btn.custom_minimum_size = Vector2(210, 0)
		dep_btn.disabled = not phase_active or not chk.ok
		dep_btn.tooltip_text = str(chk.reason) if not chk.ok else "展开后立刻建立独立补给源，并在周围 %d 跳范围内开放建厂、布防、建矿场与招募军队！" % mcv_rng
		dep_btn.add_theme_color_override("font_color", Color("#fde047"))
		dep_btn.pressed.connect(func():
			if Warzone.deploy_mcv(selected_actor_id):
				_show_notice("MCV 已在 %s 展开！周围 %d 跳内可直接招募军队、建造设施与布防。" % [WorldMap.node_name(nid), Rules.mcv_range()])
			else:
				_show_notice(Warzone.error, true))
		row.add_child(dep_btn)

		if Rules.node_can_recruit_hub(s, nid):
			var mob_rec_btn := UiKit.make_button("招募军队\n(覆盖范围内)", 11)
			mob_rec_btn.name = "McvDockRecruitBtn"
			mob_rec_btn.custom_minimum_size = Vector2(116, 0)
			mob_rec_btn.disabled = not phase_active
			mob_rec_btn.add_theme_color_override("font_color", Color("#4ade80"))
			mob_rec_btn.pressed.connect(func():
				selected_node = nid
				recruit_base_node = nid
				show_recruit_popup = true
				show_build_popup = false
				show_defense_popup = false
				_rebuild())
			row.add_child(mob_rec_btn)

		var hint := _wrap_label("提示：展开后可在周围 %d 跳内直接招募基础陆军、建造车厂/兵营/船厂等全部设施与布防；车厂/兵营/船厂建造范围 %d 跳，科技建筑全局覆盖！点击右侧可升级建造范围。" % [mcv_rng, prod_rng], 11, UiKit.COL_DIM)
		row.add_child(hint)

		var upg_btn0 := UiKit.make_button("科技树\n升级范围(%d/%d跳)" % [mcv_rng, prod_rng], 11)
		upg_btn0.name = "McvDockUpgradeRangeBtn"
		upg_btn0.custom_minimum_size = Vector2(126, 0)
		upg_btn0.add_theme_color_override("font_color", Color("#fde047"))
		upg_btn0.tooltip_text = "打开「军工与基地」科技树升级 MCV 建造/征兵范围与车厂/兵营/船厂建造范围"
		upg_btn0.pressed.connect(_open_production_range_tech_tree)
		row.add_child(upg_btn0)
	else:
		var pack_chk := Warzone.can_pack_mcv(selected_actor_id, s)
		var pack_btn := UiKit.make_button("打包迁移 (-1 AP)\n设施留守原地", 11)
		pack_btn.custom_minimum_size = Vector2(128, 0)
		pack_btn.disabled = not phase_active or not pack_chk.ok
		pack_btn.tooltip_text = str(pack_chk.reason) if not pack_chk.ok else "打包为机动 MCV 开往下一前线；已建成的战车工厂、兵营与基地设施保留在原地，不跟随 MCV 移动！"
		pack_btn.pressed.connect(func():
			if Warzone.pack_mcv(selected_actor_id):
				_show_notice("基地车已打包起程！原节点已建成的车厂与设施保留在原地继续运转。")
			else:
				_show_notice(Warzone.error, true))
		row.add_child(pack_btn)

		var rec_mcv_btn := UiKit.make_button("招募军队\n(MCV %d跳内)" % mcv_rng, 11)
		rec_mcv_btn.name = "McvDockRecruitBtn"
		rec_mcv_btn.custom_minimum_size = Vector2(114, 0)
		rec_mcv_btn.disabled = not phase_active
		rec_mcv_btn.add_theme_color_override("font_color", Color("#4ade80"))
		rec_mcv_btn.tooltip_text = "MCV 基地可直接招募军队与组建新军团（范围 %d 跳；建战车工厂/兵营可扩大至 %d 跳并享折扣）！" % [mcv_rng, prod_rng]
		rec_mcv_btn.pressed.connect(func():
			selected_node = nid
			recruit_base_node = nid
			show_recruit_popup = true
			show_build_popup = false
			show_defense_popup = false
			_rebuild())
		row.add_child(rec_mcv_btn)

		var facs := Rules.node_facilities(s, nid)
		for fid: String in WorldMap.CORE_FACILITY_ORDER:
			var fdef := WorldMap.facility(fid)
			var built := fid in facs
			var bchk := Warzone.can_build_facility(nid, fid, s)
			var fbid := WorldMap.facility_rts_bid(country, fid)
			var fcard := _make_facility_card(fbid, ally_col, str(fdef.name), int(fdef.cost), built, phase_active and bchk.ok, str(fdef.desc) if (built or bchk.ok) else str(bchk.reason), func():
				if Warzone.build_facility(nid, fid):
					_show_notice("已在 %s 建成「%s」！" % [WorldMap.node_name(nid), str(fdef.name)])
				else:
					_show_notice(Warzone.error, true))
			row.add_child(fcard)
		var more_btn := UiKit.make_button("全部建筑(%d/%d)\n& 布防/新军团" % [facs.size(), WorldMap.MAX_FACILITY_SLOTS], 11)
		more_btn.custom_minimum_size = Vector2(114, 0)
		more_btn.add_theme_color_override("font_color", Color("#7dd3fc"))
		more_btn.pressed.connect(func():
			selected_node = nid
			show_build_popup = true
			show_defense_popup = false
			show_recruit_popup = false
			_rebuild())
		row.add_child(more_btn)

		var upg_btn := UiKit.make_button("科技树\n升级范围(%d/%d)" % [mcv_rng, prod_rng], 11)
		upg_btn.name = "McvDockUpgradeRangeBtn"
		upg_btn.custom_minimum_size = Vector2(108, 0)
		upg_btn.add_theme_color_override("font_color", Color("#fde047"))
		upg_btn.tooltip_text = "打开「军工与基地」科技树升级 MCV 建厂/布防/征兵范围与车厂/兵营/船厂建造范围"
		upg_btn.pressed.connect(_open_production_range_tech_tree)
		row.add_child(upg_btn)

func _make_facility_card(bid: String, col: Color, title_txt: String, cost: int, built: bool, enabled: bool, tip: String, cb: Callable, sell_cb: Callable = Callable()) -> Control:
	var border := UiKit.COL_OK if built else (Color("#fde047") if enabled else Color("#334155"))
	var panel := UiKit.make_panel(Color(0.08, 0.14, 0.22, 0.96), border, 6, 1, 4)
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	panel.tooltip_text = tip
	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 5)
	panel.add_child(hb)

	var mv := UnitModelViewScript.new()
	mv.custom_minimum_size = Vector2(52, 52)
	mv.setup(bid, true, col, true)
	panel.mouse_entered.connect(func(): mv.set_hovering(true))
	panel.mouse_exited.connect(func(): mv.set_hovering(false))
	hb.add_child(mv)

	var vb := VBoxContainer.new()
	vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vb.add_theme_constant_override("separation", 3)
	hb.add_child(vb)
	vb.add_child(UiKit.make_label(title_txt, 11, UiKit.COL_OK if built else Color.WHITE))
	var act_row := HBoxContainer.new()
	act_row.add_theme_constant_override("separation", 4)
	vb.add_child(act_row)
	var btn := UiKit.make_button("✓ 已建成" if built else "资金 %d" % cost, 10)
	btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	if not built:
		btn.icon = CostIcon.texture("credits")
	btn.disabled = built or not enabled
	btn.pressed.connect(cb)
	act_row.add_child(btn)
	if built and sell_cb.is_valid():
		var sb := UiKit.make_button("拆", 10)
		sb.tooltip_text = "拆除该设施并按比例回收资金"
		sb.pressed.connect(sell_cb)
		act_row.add_child(sb)
	return panel

func _open_production_range_tech_tree() -> void:
	tech_tree_branch = "industry"
	bookmarks.set_value("warzone_tech_branch", "industry")
	_bookmarks_dirty = true
	show_tech_tree_popup = true
	show_recruit_popup = false
	show_build_popup = false
	show_defense_popup = false
	_rebuild()

## ==================== 避让式节点悬浮快捷栏（永不遮挡 3D 模型与部队标牌） ====================

func _build_radial_menu(s: Dictionary) -> void:
	if selected_node.is_empty():
		return
	var ns: Dictionary = s.nodes.get(selected_node, {})
	if str(ns.get("owner", "")) != "ally":
		return
	var items: Array = []

	if WorldMap.is_mine_node(selected_node):
		var mr_chk := Warzone.can_build_mine_refinery(selected_node, s)
		var mr_built := int(mr_chk.get("built", 0))
		var mr_max := int(mr_chk.get("max", WorldMap.MINE_REFINERY_MAX))
		var mr_cost := int(mr_chk.get("cost", WorldMap.MINE_REFINERY_COST))
		var mr_inc := int(mr_chk.get("income", WorldMap.MINE_REFINERY_INCOME))
		var mr_total_inc := Rules.node_mine_refinery_income(s, selected_node)
		var cap_mine_node := selected_node
		if mr_built >= mr_max:
			items.append({
				"name": "MineRefineryBtn",
				"text": "矿场已满 (%d/%d · +$%d/回)" % [mr_built, mr_max, mr_total_inc],
				"col": Color("#86efac"),
				"icon": null,
				"disabled": true,
				"tooltip": "该矿区已建满 %d 座矿场，补给连通时每回合稳定额外加矿 +$%d。" % [mr_max, mr_total_inc],
				"cb": func(): pass
			})
		else:
			items.append({
				"name": "MineRefineryBtn",
				"text": "建矿场 (%d/%d · +$%d/回) · 资金 %d" % [mr_built, mr_max, mr_inc, mr_cost],
				"col": Color("#fde047"),
				"icon": CostIcon.texture("credits"),
				"disabled": not mr_chk.ok,
				"tooltip": "在 MCV / 基地附近矿区（≤%d跳内）直接建造矿场，每座每回合额外加矿 +$%d，防守战时真实落入 RTS！" % [Rules.mcv_defense_range(), mr_inc] if mr_chk.ok else str(mr_chk.reason),
				"cb": func():
					if Warzone.build_mine_refinery(cap_mine_node):
						_show_notice("已在 %s 建成矿区矿场（额外 +$%d/回）！" % [WorldMap.node_name(cap_mine_node), mr_inc])
					else:
						_show_notice(Warzone.error, true)
			})

	var has_base_here := Rules.node_has_base(s, selected_node)
	var has_facs_here := Rules.node_has_facilities(s, selected_node)
	var mcv_build_chk := Rules.mcv_build_coverage_check(s, selected_node)
	var in_mcv_build := bool(mcv_build_chk.ok)
	if has_base_here or has_facs_here or in_mcv_build:
		var facs := Rules.node_facilities(s, selected_node)
		var b_lbl := ("基地建设 (%d/%d)" if (has_base_here or in_mcv_build) else "留守设施 (%d/%d)") % [facs.size(), WorldMap.MAX_FACILITY_SLOTS]
		var b_tip := "MCV 范围内（%d/%d 跳）可直接建造车厂/兵营/船厂/精炼厂等全部遭遇战设施！" % [int(mcv_build_chk.get("hops", 0)), int(mcv_build_chk.get("max_hops", Rules.mcv_range()))] if in_mcv_build else "查看或拆除该节点留守设施"
		items.append({
			"name": "RadialBuildBtn",
			"text": b_lbl,
			"col": Color("#fde047") if (has_base_here or in_mcv_build) else Color("#38bdf8"),
			"icon": null,
			"tooltip": b_tip,
			"cb": func():
				show_build_popup = not show_build_popup
				show_recruit_popup = false
				show_defense_popup = false
				_rebuild()
		})
	var can_rec_here := Rules.node_can_recruit_hub(s, selected_node)
	if can_rec_here:
		var cov := Rules.node_recruit_coverage(s, selected_node)
		var srcs: Array[String] = []
		if bool(cov.in_war_factory):
			srcs.append("车厂")
		if bool(cov.in_barracks):
			srcs.append("兵营")
		if bool(cov.get("in_shipyard", false)):
			srcs.append("船厂")
		if bool(cov.in_mcv):
			srcs.append("MCV")
		items.append({
			"name": "RadialRecruitBtn",
			"text": "招募军队 (%s)" % "/".join(srcs) if not srcs.is_empty() else "基地征兵出厂",
			"col": Color("#4ade80"),
			"icon": null,
			"tooltip": "当前节点处于 %s 建造范围内，可直接招募军队（科技建筑全图覆盖，可点科技树升级建造范围）！" % "、".join(srcs),
			"cb": func():
				recruit_base_node = selected_node
				show_recruit_popup = not show_recruit_popup
				show_build_popup = false
				show_defense_popup = false
				_rebuild()
		})
	if not in_mcv_build or not can_rec_here:
		items.append({
			"name": "RadialUpgradeRangeBtn",
			"text": "科技树升级范围",
			"col": Color("#fde047"),
			"icon": null,
			"tooltip": "打开「军工与基地」科技树升级 MCV 建造/布防/征兵范围（现%d跳）与车厂/兵营/船厂建造范围（现%d跳）！" % [Rules.mcv_range(), Rules.production_range("war_factory")],
			"cb": _open_production_range_tech_tree
		})

	var def_cnt := Rules.node_defense_count(s, selected_node)
	var def_max := Rules.node_defense_max()
	var edit_chk := Warzone.can_enter_defense_editor(selected_node, s)
	items.append({
		"text": "进图布防 (%d/%d)" % [def_cnt, def_max],
		"col": Color("#38bdf8"),
		"icon": null,
		"disabled": not edit_chk.ok,
		"tooltip": "进入该节点真实 RTS 地图自由选址布防（处于 MCV %d 跳覆盖范围内）" % Rules.mcv_defense_range() if edit_chk.ok else str(edit_chk.reason),
		"cb": func():
			_enter_defense_map_editor(selected_node)
	})
	items.append({
		"text": "快捷布防" if edit_chk.ok else ("查看/拆除防线" if def_cnt > 0 else "布防需MCV"),
		"col": Color("#93c5fd"),
		"icon": null,
		"disabled": not edit_chk.ok and def_cnt <= 0,
		"tooltip": "按 5 扇区快捷修筑防御工事" if edit_chk.ok else str(edit_chk.reason),
		"cb": func():
			show_defense_popup = not show_defense_popup
			show_build_popup = false
			show_recruit_popup = false
			_rebuild()
	})

	var mob_mcv := Warzone.mobile_mcv_at(selected_node, s)
	if not mob_mcv.is_empty():
		var dep_chk := Warzone.can_deploy_mcv(str(mob_mcv.id), s)
		if dep_chk.ok:
			var mid := str(mob_mcv.id)
			var dep_ap_txt := "(0 AP)" if bool(dep_chk.get("free_ap", false)) else "(-1 AP)"
			items.append({
				"text": "展开 MCV " + dep_ap_txt,
				"col": Color("#fde047"),
				"icon": null,
				"cb": func():
					if Warzone.deploy_mcv(mid):
						selected_actor_kind = "mcv"
						selected_actor_id = mid
						_show_notice("MCV 已展开为前线战略基地！开放周围 %d 跳布防与设施建造！" % Rules.mcv_defense_range())
					else:
						_show_notice(Warzone.error, true)
			})
	var dep_mcv := Warzone.deployed_mcv_at(selected_node, s)
	if not dep_mcv.is_empty() and Warzone.can_pack_mcv(str(dep_mcv.id), s).ok:
		var mid2 := str(dep_mcv.id)
		items.append({
			"text": "打包 MCV (-1 AP)",
			"col": Color("#fbbf24"),
			"icon": null,
			"tooltip": "将 MCV 打包迁移，已建成的战车工厂/兵营等设施保留在原地（不跟随移动）",
			"cb": func():
				if Warzone.pack_mcv(mid2):
					_show_notice("MCV 已打包起程！已建成的战车工厂与设施保留在原地继续运转。")
				else:
					_show_notice(Warzone.error, true)
		})

	var leg := Warzone.get_legion(selected_actor_id, s) if selected_actor_kind == "legion" else {}
	if not leg.is_empty() and str(leg.node) == selected_node:
		for other_leg: Dictionary in s.get("player_legions", []):
			var oid := str(other_leg.id)
			if oid == selected_actor_id or str(other_leg.node) != selected_node or other_leg.units.is_empty():
				continue
			var mchk := Warzone.can_merge_legions(selected_actor_id, oid, s)
			if mchk.ok:
				var o_name := str(other_leg.name)
				items.append({
					"text": "汇合整编→%s (0 AP)" % str(other_leg.get("short", o_name)),
					"col": Color("#4ade80"),
					"icon": null,
					"cb": func():
						if Warzone.merge_legions(selected_actor_id, oid):
							selected_actor_kind = "legion"
							selected_actor_id = oid
							_show_notice("增援部队已并入「%s」！" % o_name)
						else:
							_show_notice(Warzone.error, true)
				})
				break
	if not leg.is_empty() and str(leg.node) == selected_node and int(leg.get("ap", 0)) > 0:
		var bridge_id := Warzone.repairable_bridge_for(selected_actor_id, s)
		if not bridge_id.is_empty():
			var rf := int(WorldMap.node(bridge_id).get("repair_funds", 240))
			items.append({
				"text": "修桥 资金 %d" % rf,
				"col": Color("#7dd3fc"),
				"icon": CostIcon.texture("credits"),
				"disabled": int(s.funds) < rf,
				"cb": func():
					if Warzone.repair_bridge(selected_actor_id, bridge_id):
						_show_notice("已抢通 %s！" % WorldMap.node_name(bridge_id))
					else:
						_show_notice(Warzone.error, true)
			})
		var sup_st := str(Warzone.supply_info(s).status.get(selected_node, "cut"))
		var q := Rules.repair_quote(leg.units, sup_st, Rules.node_in_facility_aura(s, selected_node, "repair_bay"))
		if int(q.funds) > 0 and sup_st != "cut":
			items.append({
				"text": "整补 资金 %d" % int(q.funds),
				"col": UiKit.COL_OK,
				"icon": CostIcon.texture("credits"),
				"disabled": int(s.funds) < int(q.funds),
				"cb": func():
					if Warzone.resupply_legion(selected_actor_id):
						_show_notice("应急整补完成！")
					else:
						_show_notice(Warzone.error, true)
			})
		items.append({
			"text": "驻防 (-1 AP)",
			"col": Color("#93c5fd"),
			"icon": null,
			"cb": func():
				if Warzone.fortify_legion(selected_actor_id):
					_show_notice("军团已构筑野战防线。")
				else:
					_show_notice(Warzone.error, true)
		})
		items.append({
			"text": "侦察 (-1 AP)",
			"col": Color("#5eead4"),
			"icon": null,
			"cb": func():
				if Warzone.recon_legion(selected_actor_id):
					_show_notice("已确认周边两跳敌情。")
				else:
					_show_notice(Warzone.error, true)
		})
		if selected_node != "west_hq":
			items.append({
				"text": "撤离 (-1 AP)",
				"col": Color("#fca5a5") if sup_st == "cut" else UiKit.COL_DIM,
				"icon": null,
				"cb": func():
					if Warzone.evacuate_legion(selected_actor_id):
						_show_notice("已执行战术撤离指令。")
					else:
						_show_notice(Warzone.error, true)
			})
	elif selected_actor_kind == "mcv":
		var b_mcv := Warzone.repairable_bridge_for(selected_actor_id, s)
		if not b_mcv.is_empty():
			var rf2 := int(WorldMap.node(b_mcv).get("repair_funds", 240))
			items.append({
				"text": "MCV修桥 资金 %d" % rf2,
				"col": Color("#7dd3fc"),
				"icon": CostIcon.texture("credits"),
				"disabled": int(s.funds) < rf2,
				"cb": func():
					if Warzone.repair_bridge(selected_actor_id, b_mcv):
						_show_notice("基地车工程队已抢通 %s！" % WorldMap.node_name(b_mcv))
					else:
						_show_notice(Warzone.error, true)
			})

	if items.is_empty():
		return

	# 整齐排列在节点下方偏离 3D 模型的紧凑悬浮操作胶囊条，彻底杜绝按钮互相或与军团标签重叠！
	var bar_panel := UiKit.make_panel(Color(0.04, 0.08, 0.14, 0.92), Color("#38bdf8"), 8, 1, 6)
	bar_panel.name = "RadialMenu"
	map_overlay_layer.add_child(bar_panel)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 4)
	bar_panel.add_child(vbox)

	var road_preview: Dictionary = map_canvas.road_preview_info() if is_instance_valid(map_canvas) else {}
	if str(road_preview.get("origin", "")) == selected_node:
		var road_summary := _format_road_summary(road_preview)
		if not road_summary.is_empty():
			var walk_cnt: int = (road_preview.get("walkable", {}) as Dictionary).size()
			var r_col := Color("#86efac") if str(road_preview.get("mode", "")) == "actor_move" and walk_cnt > 0 else Color("#7dd3fc")
			var r_lbl := UiKit.make_label(road_summary, 11, r_col)
			r_lbl.name = "RoadSummaryLabel"
			r_lbl.tooltip_text = "沿地图中发光流动道路拖拽单位或右键点击目标节点即可行军（-1 AP）；红色虚线表示断桥或当前载具不可通行的阻断路。"
			vbox.add_child(r_lbl)

	var hbox := HBoxContainer.new()
	hbox.add_theme_constant_override("separation", 6)
	vbox.add_child(hbox)
	for item: Dictionary in items:
		var b := UiKit.make_button(str(item.text), 11)
		if not str(item.get("name", "")).is_empty():
			b.name = str(item.get("name", ""))
		b.add_theme_color_override("font_color", item.col)
		if item.icon != null:
			b.icon = item.icon
		b.disabled = bool(item.get("disabled", false))
		if not str(item.get("tooltip", "")).is_empty():
			b.tooltip_text = str(item.get("tooltip", ""))
		b.pressed.connect(item.cb)
		hbox.add_child(b)

	_radial_node = bar_panel
	_reposition_radial_only.call_deferred()

func _format_road_summary(road_preview: Dictionary) -> String:
	var walkable: Dictionary = road_preview.get("walkable", {})
	var blocked: Dictionary = road_preview.get("blocked", {})
	if walkable.is_empty() and blocked.is_empty():
		return ""
	var dests: Array[String] = []
	var unknown_cnt := 0
	for nb_raw in walkable:
		var nb := str(nb_raw)
		var info: Dictionary = walkable[nb_raw]
		if bool(info.get("is_unexplored", false)):
			unknown_cnt += 1
			continue
		var nm := WorldMap.node_name(nb)
		if bool(info.get("is_combat", false)):
			nm += "⚔"
		elif bool(info.get("is_wild", false)):
			nm += "★"
		elif bool(info.get("is_rail", false)):
			nm += "(铁)"
		dests.append(nm)
	if unknown_cnt > 0:
		dests.append("未探索区×%d" % unknown_cnt if unknown_cnt > 1 else "未探索区")
	var txt := ""
	if dests.is_empty():
		txt = "可行道路 (0条)"
	else:
		var shown: Array[String] = []
		for i in mini(dests.size(), 5):
			shown.append(dests[i])
		var tail := " 等" if dests.size() > 5 else ""
		txt = "可行道路 (%d条)：%s%s" % [walkable.size(), " · ".join(shown), tail]
	if not blocked.is_empty():
		txt += " | 阻断 %d" % blocked.size()
	if str(road_preview.get("mode", "")) == "actor_exhausted":
		txt += "（AP已耗尽）"
	return txt

func _reposition_radial_only() -> void:
	if not is_instance_valid(_radial_node) or selected_node.is_empty():
		return
	var center: Vector2 = map_canvas.node_screen_pos(selected_node)
	var sz := _radial_node.get_combined_minimum_size()
	var px := clampf(center.x - sz.x * 0.5, 16.0, maxf(16.0, size.x - sz.x - 16.0))
	# 默认放节点名称条正下方（y + 52），若太贴近底部指挥坞则自动翻到节点上方（y - 96）
	var py := center.y + 52.0
	if py + sz.y > size.y - 182.0:
		py = center.y - sz.y - 68.0
	py = clampf(py, 66.0, maxf(66.0, size.y - sz.y - 182.0))
	_radial_node.position = Vector2(px, py)

## ==================== 带高清单位/建筑模型的招募与建造浮窗 ====================

func _build_recruit_popup(s: Dictionary) -> void:
	var leg := Warzone.get_legion(selected_actor_id, s) if selected_actor_kind == "legion" else {}
	var explicit_base := recruit_base_node if (not recruit_base_node.is_empty() and Rules.node_can_recruit_hub(s, recruit_base_node)) else ""
	if explicit_base.is_empty() and leg.is_empty():
		return
	var cur := explicit_base if not explicit_base.is_empty() else str(leg.node)
	var leg_at_base := not leg.is_empty() and Rules.node_can_recruit_hub(s, str(leg.node))
	var ally_col := HouseColor.player_color()
	var unlocked_specials: Array = s.get("unlocked_specials", [])
	var prod_rng := Rules.production_range("war_factory")

	var panel := UiKit.make_panel(Color(0.05, 0.09, 0.15, 0.97), Color("#38bdf8"), 8, 2, 12)
	panel.name = "RecruitPopup"
	panel.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	panel.offset_left = -420
	panel.offset_right = 420
	panel.offset_top = -530
	panel.offset_bottom = -160
	map_overlay_layer.add_child(panel)

	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 8)
	panel.add_child(col)

	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 8)
	col.add_child(head)
	var title_txt := ""
	var mcv_rng := Rules.mcv_range()
	var sy_rng := Rules.production_range("shipyard")
	if not explicit_base.is_empty():
		title_txt = "征兵出厂 · %s（车/兵 %d跳 · 船厂 %d跳 · MCV %d跳 · 科技全局）" % [WorldMap.node_name(explicit_base), prod_rng, sy_rng, mcv_rng]
	elif leg_at_base:
		title_txt = "征兵出厂 · %s（%s 直入 · 厂 %d跳/船 %d跳/MCV %d跳）" % [WorldMap.node_name(cur), str(leg.name), prod_rng, sy_rng, mcv_rng]
	else:
		title_txt = "征兵出厂 · 超出范围，从最近覆盖点(车/兵%d跳·船%d跳·MCV%d跳)出厂行军" % [prod_rng, sy_rng, mcv_rng]
	head.add_child(UiKit.make_label(title_txt, 13, UiKit.COL_GOLD))
	_add_spacer(head)
	var tech_rng_btn := UiKit.make_button("科技树升级建造范围 (厂%d/MCV%d跳)" % [prod_rng, mcv_rng], 11)
	tech_rng_btn.name = "UpgradeRangeTechBtn"
	tech_rng_btn.add_theme_color_override("font_color", Color("#fde047"))
	tech_rng_btn.tooltip_text = "打开「军工与基地」科技树，研究「远程生产中继 I / 前沿基地集群」扩大战车工厂、兵营、造船厂建造范围与 MCV 范围！"
	tech_rng_btn.pressed.connect(_open_production_range_tech_tree)
	head.add_child(tech_rng_btn)
	var close_b := UiKit.make_button("关闭 (Esc)", 11)
	close_b.pressed.connect(func():
		show_recruit_popup = false
		recruit_base_node = ""
		_rebuild())
	head.add_child(close_b)

	# 分页切卡：常规/高科主线编制 vs 后期特殊特色蓝图
	var tab_row := HBoxContainer.new()
	tab_row.add_theme_constant_override("separation", 8)
	col.add_child(tab_row)
	var main_tab := UiKit.make_button("遭遇战全兵种（%d 种）" % WorldMap.recruit_list(str(s.country)).size(), 12)
	main_tab.toggle_mode = true
	main_tab.button_pressed = recruit_tab == "main"
	main_tab.pressed.connect(func():
		recruit_tab = "main"
		_rebuild())
	tab_row.add_child(main_tab)

	var sp_tab := UiKit.make_button("后期特殊特色蓝图（已解锁 %d/%d）" % [unlocked_specials.size(), WorldMap.SPECIAL_RECRUIT_CATALOG.size()], 12)
	sp_tab.name = "SpecialRecruitTabBtn"
	sp_tab.toggle_mode = true
	sp_tab.button_pressed = recruit_tab == "special"
	if unlocked_specials.size() > 0:
		sp_tab.add_theme_color_override("font_color", Color("#fde047"))
	sp_tab.pressed.connect(func():
		recruit_tab = "special"
		_rebuild())
	tab_row.add_child(sp_tab)

	_add_spacer(tab_row)
	tab_row.add_child(UiKit.make_label("批量出兵：", 11, Color("#93c5fd")))
	for b_cnt: int in [1, 3, 5]:
		var bb := UiKit.make_button("×%d" % b_cnt, 11)
		bb.name = "RecruitBatchBtn_%d" % b_cnt
		bb.toggle_mode = true
		bb.button_pressed = recruit_batch == b_cnt
		if recruit_batch == b_cnt:
			bb.add_theme_color_override("font_color", Color("#fde047"))
		var cap_b := b_cnt
		bb.pressed.connect(func():
			recruit_batch = cap_b
			_rebuild())
		tab_row.add_child(bb)

	if recruit_tab == "special":
		var clue_row := HBoxContainer.new()
		clue_row.name = "SpecialBlueprintClueRow"
		clue_row.add_theme_constant_override("separation", 6)
		col.add_child(clue_row)
		if unlocked_specials.size() >= WorldMap.SPECIAL_RECRUIT_CATALOG.size():
			clue_row.add_child(UiKit.make_label("★ 全部 %d 张后期特殊特色蓝图已集齐！在对应科技辐射跳数内即可随时招募。" % WorldMap.SPECIAL_RECRUIT_CATALOG.size(), 11, UiKit.COL_OK))
		else:
			var intel_sp := Warzone.intel_info(s)
			var vis_sp: Dictionary = intel_sp.get("visibility", {})
			var clues: Array = []
			for n_row: Dictionary in WorldMap.all_nodes():
				var cnid := str(n_row.id)
				var ckind := str(n_row.get("kind", ""))
				if not (ckind in ["wild_ruin", "wild_vault", "fortress"]):
					continue
				if str(vis_sp.get(cnid, "unexplored")) == "unexplored":
					continue
				var cns: Dictionary = s.get("nodes", {}).get(cnid, {})
				if bool(cns.get("wild_looted", false)) or str(cns.get("owner", "")) == "ally":
					continue
				clues.append({"id": cnid, "name": str(n_row.name), "hops": WorldMap.hop_distance(cur, cnid, 24), "vault": ckind == "wild_vault"})
			clues.sort_custom(func(a, b): return int(a.hops) < int(b.hops))
			if clues.is_empty():
				clue_row.add_child(UiKit.make_label("📜 蓝图寻踪：派遣军团向黑雾深处探索「科技遗迹 / 未来金库 / 重装要塞」即可发现特殊特色蓝图！", 11, Color("#e9d5ff")))
			else:
				clue_row.add_child(UiKit.make_label("📜 已知蓝图点（点击定位）：", 11, Color("#e9d5ff")))
				for ci in mini(clues.size(), 4):
					var citem: Dictionary = clues[ci]
					var cb := UiKit.make_button("%s (%d跳)" % [str(citem.name), int(citem.hops)], 10)
					cb.add_theme_color_override("font_color", Color("#fde047") if bool(citem.vault) else Color("#d8b4fe"))
					var target_cid := str(citem.id)
					cb.pressed.connect(func():
						map_canvas.focus_node(target_cid)
						_show_notice("已定位蓝图藏身点「%s」，攻克即可解锁新特殊特色兵种！" % WorldMap.node_name(target_cid)))
					clue_row.add_child(cb)

	var sc := ScrollContainer.new()
	sc.name = "WarzoneRecruitScroll"
	sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	col.add_child(sc)
	_bind_scroll_bookmark(sc, "warzone_recruit/" + recruit_tab)

	var grid := GridContainer.new()
	grid.columns = 3
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grid.add_theme_constant_override("h_separation", 8)
	grid.add_theme_constant_override("v_separation", 8)
	sc.add_child(grid)

	var list: Array = WorldMap.recruit_list(str(s.country)) if recruit_tab == "main" else WorldMap.special_recruit_list()
	for spec: Dictionary in list:
		var uid := str(spec.id)
		var chk := Warzone.can_recruit_at_base(explicit_base, uid, s, selected_actor_id if leg_at_base and str(leg.node) == explicit_base else "") if not explicit_base.is_empty() else Warzone.can_recruit_unit(selected_actor_id, uid, s)
		var can_buy := bool(chk.ok)
		var cost := int(chk.get("cost", int(spec.funds)))
		var spawn_base := str(chk.get("spawn_base", explicit_base))
		var as_reinf := bool(chk.get("spawn_as_reinforcement", false))
		var req_tech := str(spec.get("req_tech", ""))
		var req_hops := int(chk.get("max_hops", int(spec.get("req_hops", 0))))
		var tname := WorldMap.facility_name(req_tech) if not req_tech.is_empty() else ""

		var border := Color("#5db8ff") if can_buy else (Color("#f59e0b") if bool(chk.get("locked_blueprint", false)) else Color("#334155"))
		var card := UiKit.make_panel(Color(0.08, 0.14, 0.22, 0.96), border, 6, 1, 6)
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		grid.add_child(card)
		var hb := HBoxContainer.new()
		hb.add_theme_constant_override("separation", 6)
		card.add_child(hb)

		var mv := UnitModelViewScript.new()
		mv.custom_minimum_size = Vector2(54, 54)
		mv.setup(uid, false, ally_col, true, true)
		hb.add_child(mv)

		var vb := VBoxContainer.new()
		vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		vb.add_theme_constant_override("separation", 2)
		hb.add_child(vb)
		var line_tag := Armory.line_label(Armory.unit_line(uid))
		var mod_star := "★" if MetaProgress.is_warzone_unit_mod_active(uid) else ""
		vb.add_child(UiKit.make_label("%s[%s]%s · %s" % [WorldMap.unit_name(uid), line_tag, mod_star, str(spec.role)], 11, Color("#fde047") if recruit_tab == "special" else Color.WHITE))

		var status_txt := ""
		var status_col := UiKit.COL_OK
		if bool(chk.get("locked_blueprint", false)):
			status_txt = "🔒 攻克野区遗迹/金库解锁"
			status_col = Color("#fbbf24")
		elif bool(chk.get("tech_blocked", false)):
			var h: int = int(chk.get("hops", 999))
			var miss_name := str(chk.get("req_tech_name", tname))
			if bool(chk.get("global_tech", false)):
				status_txt = "✗ 需全局「%s」(未建)" % miss_name
			else:
				status_txt = "✗ 需%s ≤%d跳(%s)" % [miss_name, req_hops, "未建" if h >= 999 else "%d跳" % h]
			status_col = Color("#f87171")
		elif as_reinf and not spawn_base.is_empty():
			var via_tag := "MCV" if str(chk.get("prod_via", "")) == "mcv" else str(chk.get("prod_name", "生产点"))
			status_txt = "%s出兵：%s" % [via_tag, WorldMap.node_name(spawn_base)]
			status_col = Color("#7dd3fc")
		elif bool(chk.get("global_tech", false)):
			var p_via := "MCV" if str(chk.get("prod_via", "")) == "mcv" else str(chk.get("prod_name", "厂"))
			status_txt = "✓ %s %d/%d跳 · %s[全局]" % [p_via, int(chk.get("prod_hops", 0)), int(chk.get("prod_max_hops", prod_rng)), tname]
			status_col = Color("#86efac")
		elif str(chk.get("prod_via", "")) == "mcv" and not WorldMap.is_global_tech_facility(req_tech):
			status_txt = "✓ MCV野战 %d/%d跳 · 维-%d" % [int(chk.get("prod_hops", 0)), int(chk.get("prod_max_hops", mcv_rng)), int(spec.upkeep)]
			status_col = Color("#fde047")
		elif not tname.is_empty():
			status_txt = "✓ %s %d/%d跳 · 维-%d" % [tname, int(chk.get("hops", 0)), req_hops, int(spec.upkeep)]
			status_col = Color("#86efac")
		else:
			status_txt = "维护 -%d/回" % int(spec.upkeep)
			status_col = UiKit.COL_DIM
		vb.add_child(UiKit.make_label(status_txt, 10, status_col))

		var btn_verb := "基地出厂" if as_reinf else "招募"
		var batch_tag := "×%d" % recruit_batch if recruit_batch > 1 else ""
		var rb := UiKit.make_button("%s%s 资金 %d" % [btn_verb, batch_tag, cost * recruit_batch], 10)
		rb.icon = CostIcon.texture("credits")
		rb.disabled = not can_buy
		if not can_buy:
			rb.tooltip_text = str(chk.reason)
		var cap_base := explicit_base
		var cap_as_reinf := as_reinf
		var cap_spawn_base := spawn_base
		var cap_batch := recruit_batch
		rb.pressed.connect(func():
			var produced := Warzone.recruit_at_base_batch(cap_base, uid, cap_batch, selected_actor_id if leg_at_base and str(leg.node) == cap_base else "") if not cap_base.is_empty() else Warzone.recruit_units_batch(selected_actor_id, uid, cap_batch)
			if produced > 0:
				if cap_as_reinf and not Warzone.last_recruited_legion_id.is_empty():
					selected_actor_kind = "legion"
					selected_actor_id = Warzone.last_recruited_legion_id
					selected_node = cap_spawn_base
					map_canvas.focus_node(cap_spawn_base)
					_show_notice("已在 %s 基地出厂 %d 编队「%s」，已切至增援纵队，可直接拖拽跨格行军赶赴前线！" % [WorldMap.node_name(cap_spawn_base), produced, WorldMap.unit_name(uid)])
				else:
					_show_notice("已从基地出厂 %d 编队「%s」入编！" % [produced, WorldMap.unit_name(uid)])
			else:
				_show_notice(Warzone.error, true))
		vb.add_child(rb)

	# 招募浮窗底部：一键组建新军团（MCV 范围内或战车工厂范围内均可直接组建）
	var rec_new_node := explicit_base if not explicit_base.is_empty() else cur
	if not rec_new_node.is_empty():
		var rec_leg_chk := Warzone.can_recruit_new_legion(rec_new_node, s)
		var rec_leg_cost := int(rec_leg_chk.get("cost", WorldMap.NEW_LEGION_COST))
		var rec_leg_row := HBoxContainer.new()
		rec_leg_row.add_theme_constant_override("separation", 8)
		col.add_child(rec_leg_row)
		var rec_leg_btn := UiKit.make_button("在 %s 组建全新军团（4 编队 · MCV/车厂范围内可造）· 资金 %d" % [WorldMap.node_name(rec_new_node), rec_leg_cost], 11)
		rec_leg_btn.name = "RecruitPopupNewLegionBtn"
		rec_leg_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		rec_leg_btn.icon = CostIcon.texture("credits")
		rec_leg_btn.disabled = not rec_leg_chk.ok
		rec_leg_btn.tooltip_text = "在 MCV（≤%d跳）或战车工厂（≤%d跳）覆盖范围内直接组建全新独立军团！" % [mcv_rng, prod_rng] if rec_leg_chk.ok else str(rec_leg_chk.reason)
		var cap_nl_node := rec_new_node
		rec_leg_btn.pressed.connect(func():
			if Warzone.recruit_new_legion(cap_nl_node):
				show_recruit_popup = false
				recruit_base_node = ""
				_show_notice("已在 %s 组建全新合成旅军团，本回合即可出征！" % WorldMap.node_name(cap_nl_node))
			else:
				_show_notice(Warzone.error, true))
		rec_leg_row.add_child(rec_leg_btn)

func _build_facility_popup(s: Dictionary) -> void:
	var has_base_here := Rules.node_has_base(s, selected_node)
	var has_facs_here := Rules.node_has_facilities(s, selected_node)
	var in_mcv_build := bool(Rules.mcv_build_coverage_check(s, selected_node).ok)
	if not has_base_here and not has_facs_here and not in_mcv_build:
		return
	var facs := Rules.node_facilities(s, selected_node)
	var ally_col := HouseColor.player_color()
	var country := str(s.get("country", WorldMap.FACTION_ALLIED))
	var hops_bonus := int(Rules.tech_mods().get("tech_hops_bonus", 0))
	var prod_rng := Rules.production_range("war_factory")
	var mcv_def_rng := Rules.mcv_range()

	var panel := UiKit.make_panel(Color(0.05, 0.09, 0.15, 0.97), Color("#fde047"), 8, 2, 12)
	panel.name = "FacilityPopup"
	panel.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	panel.offset_left = -430
	panel.offset_right = 430
	panel.offset_top = -568
	panel.offset_bottom = -160
	map_overlay_layer.add_child(panel)

	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 8)
	panel.add_child(col)

	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 8)
	col.add_child(head)
	var fac_title := ""
	if has_base_here:
		fac_title = "遭遇战基地建设 · %s（%d/%d · MCV%d跳 · 车/兵/船建造范围%d跳 · 科技全局）" % [WorldMap.node_name(selected_node), facs.size(), WorldMap.MAX_FACILITY_SLOTS, mcv_def_rng, prod_rng]
	elif in_mcv_build:
		fac_title = "MCV 范围内建设 · %s（%d/%d · MCV覆盖≤%d跳 · 设施不随MCV移动）" % [WorldMap.node_name(selected_node), facs.size(), WorldMap.MAX_FACILITY_SLOTS, mcv_def_rng]
	else:
		fac_title = "留守固定设施 · %s（%d/%d · MCV已移走，车厂/设施留守原地）" % [WorldMap.node_name(selected_node), facs.size(), WorldMap.MAX_FACILITY_SLOTS]
	head.add_child(UiKit.make_label(fac_title, 12, UiKit.COL_GOLD))
	_add_spacer(head)
	var tech_rng_btn2 := UiKit.make_button("科技树升级范围", 11)
	tech_rng_btn2.name = "FacilityUpgradeRangeBtn"
	tech_rng_btn2.add_theme_color_override("font_color", Color("#fde047"))
	tech_rng_btn2.pressed.connect(_open_production_range_tech_tree)
	head.add_child(tech_rng_btn2)
	var go_def := UiKit.make_button("切至布防", 11)
	go_def.add_theme_color_override("font_color", Color("#38bdf8"))
	go_def.pressed.connect(func():
		show_build_popup = false
		show_defense_popup = true
		_rebuild())
	head.add_child(go_def)
	var close_b := UiKit.make_button("关闭 (Esc)", 11)
	close_b.pressed.connect(func():
		show_build_popup = false
		_rebuild())
	head.add_child(close_b)

	var sc := ScrollContainer.new()
	sc.name = "WarzoneFacilityScroll"
	sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	col.add_child(sc)
	_bind_scroll_bookmark(sc, "warzone_facility")

	var grid := GridContainer.new()
	grid.columns = 2
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grid.add_theme_constant_override("h_separation", 8)
	grid.add_theme_constant_override("v_separation", 8)
	sc.add_child(grid)

	for fid: String in WorldMap.FACILITY_ORDER:
		var fdef := WorldMap.facility(fid)
		var built := fid in facs
		var chk := Warzone.can_build_facility(selected_node, fid, s)
		var fbid := WorldMap.facility_rts_bid(country, fid)
		var rh := int(fdef.get("range_hops", 0))
		var title := str(fdef.name)
		if WorldMap.is_global_tech_facility(fid):
			title = "%s（全局覆盖）" % str(fdef.name)
		elif WorldMap.is_production_facility(fid):
			title = "%s（建造范围%d跳）" % [str(fdef.name), Rules.production_range(fid)]
		elif rh > 0:
			var eff_rh := (rh + hops_bonus) if fid != "repair_bay" else (rh + int(Rules.armory_effects().get("repair_range_bonus", 0)))
			title = "%s（辐射%d跳）" % [str(fdef.name), eff_rh]
		var cap_fid := fid
		var cap_fname := str(fdef.name)
		var card := _make_facility_card(fbid, ally_col, title, int(chk.get("cost", int(fdef.cost))), built, chk.ok, str(fdef.desc) if (built or chk.ok) else str(chk.reason), func():
			if Warzone.build_facility(selected_node, cap_fid):
				_show_notice("遭遇战建筑「%s」已落成并立于 3D 沙盘！" % cap_fname)
			else:
				_show_notice(Warzone.error, true),
			func():
				if Warzone.sell_facility(selected_node, cap_fid):
					_show_notice("已拆除「%s」并回收资金。" % cap_fname)
				else:
					_show_notice(Warzone.error, true))
		grid.add_child(card)

	var harv_row := HBoxContainer.new()
	harv_row.add_theme_constant_override("separation", 8)
	col.add_child(harv_row)
	var harv_mv := UnitModelViewScript.new()
	harv_mv.custom_minimum_size = Vector2(56, 40)
	harv_mv.setup(WorldMap.harvester_unit_id(country), false, ally_col, true)
	harv_row.add_child(harv_mv)
	var cur_harv := int(s.nodes.get(selected_node, {}).get("harvesters", 0))
	var harv_chk := Warzone.can_build_harvester(selected_node, s)
	var harv_btn := UiKit.make_button("建造采矿车（%d/%d · 基础+$%d/回）· 资金 %d" % [cur_harv, Rules.max_harvesters_per_base(), WorldMap.HARVESTER_INCOME, WorldMap.HARVESTER_COST], 12)
	harv_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	harv_btn.icon = CostIcon.texture("credits")
	harv_btn.disabled = not harv_chk.ok
	harv_btn.tooltip_text = "基地造出采矿车后才产生采矿收入（精炼厂+$100、矿区+$120），并在本区 RTS 战场真实出动采矿！" if harv_chk.ok else str(harv_chk.reason)
	harv_btn.pressed.connect(func():
		if Warzone.build_harvester(selected_node):
			_show_notice("采矿车已出厂！基地开始采矿创收，RTS 战场也将出动对应采矿车。")
		else:
			_show_notice(Warzone.error, true))
	harv_row.add_child(harv_btn)

	if WorldMap.is_mine_node(selected_node):
		var mr_row := HBoxContainer.new()
		mr_row.add_theme_constant_override("separation", 8)
		col.add_child(mr_row)
		var mr_mv := UnitModelViewScript.new()
		mr_mv.custom_minimum_size = Vector2(56, 40)
		mr_mv.setup(WorldMap.facility_rts_bid(country, "refinery"), true, ally_col, true)
		mr_row.add_child(mr_mv)
		var mr_chk2 := Warzone.can_build_mine_refinery(selected_node, s)
		var mr_b2 := int(mr_chk2.get("built", 0))
		var mr_m2 := int(mr_chk2.get("max", WorldMap.MINE_REFINERY_MAX))
		var mr_c2 := int(mr_chk2.get("cost", WorldMap.MINE_REFINERY_COST))
		var mr_i2 := int(mr_chk2.get("income", WorldMap.MINE_REFINERY_INCOME))
		var mr_btn := UiKit.make_button(
			"矿区矿场已满（%d/%d · 额外+$%d/回）" % [mr_b2, mr_m2, Rules.node_mine_refinery_income(s, selected_node)]
			if mr_b2 >= mr_m2 else
			"建造矿区矿场（%d/%d · 额外+$%d/回）· 资金 %d" % [mr_b2, mr_m2, mr_i2, mr_c2],
			12
		)
		mr_btn.name = "FacilityMineRefineryBtn"
		mr_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		if mr_b2 < mr_m2:
			mr_btn.icon = CostIcon.texture("credits")
		mr_btn.disabled = not mr_chk2.ok
		mr_btn.tooltip_text = "矿区专属额外加矿设施（与采矿车收益叠加，建造精炼器/工业厂再享 +30% 加成）！" if mr_chk2.ok else str(mr_chk2.reason)
		var cap_sn := selected_node
		mr_btn.pressed.connect(func():
			if Warzone.build_mine_refinery(cap_sn):
				_show_notice("矿区矿场已落成（额外 +$%d/回）！" % mr_i2)
			else:
				_show_notice(Warzone.error, true))
		mr_row.add_child(mr_btn)

	var mcv_row := HBoxContainer.new()
	mcv_row.add_theme_constant_override("separation", 8)
	col.add_child(mcv_row)
	var mcv_mv := UnitModelViewScript.new()
	mcv_mv.custom_minimum_size = Vector2(56, 40)
	mcv_mv.setup(WorldMap.mcv_unit_id(country), false, Color("#ffd24a"), true)
	mcv_row.add_child(mcv_mv)
	var mcv_chk := Warzone.can_build_new_mcv(selected_node, s)
	var mcv_cost := int(mcv_chk.get("cost", WorldMap.MCV_COST))
	var mcv_alive := int(mcv_chk.get("alive_count", 0))
	var mcv_max := int(mcv_chk.get("max_mcv", Rules.max_mcvs()))
	var mcv_btn := UiKit.make_button("生产新机动基地车 MCV（%d/%d）· 资金 %d" % [mcv_alive, mcv_max, mcv_cost], 12)
	mcv_btn.name = "BuildNewMcvBtn"
	mcv_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mcv_btn.icon = CostIcon.texture("credits")
	mcv_btn.disabled = not mcv_chk.ok
	mcv_btn.tooltip_text = "低价量产多辆 MCV（上限 %d 辆）分路前推展开布防与建厂！" % mcv_max if mcv_chk.ok else str(mcv_chk.reason)
	mcv_btn.pressed.connect(func():
		if Warzone.build_new_mcv(selected_node):
			show_build_popup = false
			_show_notice("新基地车（MCV）已出厂，本回合即可拖拽前推！")
		else:
			_show_notice(Warzone.error, true))
	mcv_row.add_child(mcv_btn)

	var fac_leg_row := HBoxContainer.new()
	fac_leg_row.add_theme_constant_override("separation", 8)
	col.add_child(fac_leg_row)
	var fac_leg_mv := UnitModelViewScript.new()
	fac_leg_mv.custom_minimum_size = Vector2(56, 40)
	fac_leg_mv.setup("HTNK" if country == WorldMap.FACTION_SOVIET else "MTNK", false, ally_col, true)
	fac_leg_row.add_child(fac_leg_mv)
	var fac_leg_chk := Warzone.can_recruit_new_legion(selected_node, s)
	var fac_leg_cost := int(fac_leg_chk.get("cost", WorldMap.NEW_LEGION_COST))
	var fac_leg_btn := UiKit.make_button("组建新军团（4 编队 · 多线作战）· 资金 %d" % fac_leg_cost, 12)
	fac_leg_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	fac_leg_btn.icon = CostIcon.texture("credits")
	fac_leg_btn.disabled = not fac_leg_chk.ok
	fac_leg_btn.tooltip_text = "在 MCV 或战车工厂生产范围内组建一支全新独立军团（上限 %d 支）" % Rules.max_player_legions() if fac_leg_chk.ok else str(fac_leg_chk.reason)
	fac_leg_btn.pressed.connect(func():
		if Warzone.recruit_new_legion(selected_node):
			show_build_popup = false
			_show_notice("新军团已组建完成，本回合即可投入多线探图与进攻！")
		else:
			_show_notice(Warzone.error, true))
	fac_leg_row.add_child(fac_leg_btn)

func _enter_defense_map_editor(nid: String) -> void:
	if Warzone.launch_defense_editor(nid):
		show_defense_popup = false
		show_build_popup = false
		show_recruit_popup = false
		BattleLoading.open(get_tree())
	else:
		_show_notice(Warzone.error, true)

## 可视化「5 扇区防御站位提前建造」浮窗（支持一键直接进入真实 RTS 地图自由选址放置！）
func _build_defense_popup(s: Dictionary) -> void:
	var ns: Dictionary = s.get("nodes", {}).get(selected_node, {})
	if str(ns.get("owner", "")) != "ally":
		return
	var ally_col := HouseColor.player_color()
	var country := str(s.get("country", WorldMap.FACTION_ALLIED))
	var d_slots := Rules.node_defense_slots(s, selected_node)
	var d_places := Rules.node_defense_placements(s, selected_node)
	var total_def := Rules.node_defense_count(s, selected_node)
	var max_def := Rules.node_defense_max()

	var panel := UiKit.make_panel(Color(0.05, 0.09, 0.15, 0.97), Color("#38bdf8"), 8, 2, 12)
	panel.name = "DefenseLayoutPopup"
	panel.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	panel.offset_left = -430
	panel.offset_right = 430
	panel.offset_top = -560
	panel.offset_bottom = -160
	map_overlay_layer.add_child(panel)

	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 8)
	panel.add_child(col)

	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 8)
	col.add_child(head)
	head.add_child(UiKit.make_label("前线防御建造 · %s（%d/%d · 实景%d · MCV布防范围%d跳）" % [WorldMap.node_name(selected_node), total_def, max_def, d_places.size(), Rules.mcv_defense_range()], 12, Color("#7dd3fc")))
	_add_spacer(head)
	var def_tech_btn := UiKit.make_button("科技树升级范围", 11)
	def_tech_btn.name = "DefenseUpgradeRangeBtn"
	def_tech_btn.add_theme_color_override("font_color", Color("#fde047"))
	def_tech_btn.pressed.connect(_open_production_range_tech_tree)
	head.add_child(def_tech_btn)
	var enter_map_chk := Warzone.can_enter_defense_editor(selected_node, s)
	var go_map := UiKit.make_button("进入地图自由放置", 12)
	go_map.name = "EnterDefenseMapBtn"
	go_map.add_theme_color_override("font_color", Color("#86efac"))
	go_map.disabled = not enter_map_chk.ok
	go_map.tooltip_text = "直接进入该节点真实 RTS 地图，查看道路/桥梁/敌军来袭方向并自由选址摆放防御工事" if enter_map_chk.ok else str(enter_map_chk.reason)
	go_map.pressed.connect(func(): _enter_defense_map_editor(selected_node))
	head.add_child(go_map)
	if Rules.node_has_base(s, selected_node) or Rules.node_has_facilities(s, selected_node) or Rules.mcv_build_coverage_check(s, selected_node).ok:
		var go_base := UiKit.make_button("切至基地建筑", 11)
		go_base.add_theme_color_override("font_color", Color("#fde047"))
		go_base.pressed.connect(func():
			show_defense_popup = false
			show_build_popup = true
			_rebuild())
		head.add_child(go_base)
	var close_b := UiKit.make_button("关闭 (Esc)", 11)
	close_b.pressed.connect(func():
		show_defense_popup = false
		_rebuild())
	head.add_child(close_b)

	if not enter_map_chk.ok:
		col.add_child(UiKit.make_label("⚠ " + str(enter_map_chk.reason), 11, Color("#fbbf24")))

	# 汇总各扇区的快捷布防与实景手摆防御
	var map_by_zone: Dictionary = {}
	for row_raw in d_places:
		if row_raw is Dictionary:
			var r: Dictionary = row_raw
			var rz := str(r.get("zone", "front"))
			if not map_by_zone.has(rz):
				map_by_zone[rz] = []
			(map_by_zone[rz] as Array).append(r)

	# 1) 上半部：5 扇区战术站位选择栏（直观呈现 后方 / 北翼 / 核心 / 南翼 / 前沿正面→敌袭方向）
	var zone_row := HBoxContainer.new()
	zone_row.add_theme_constant_override("separation", 6)
	col.add_child(zone_row)
	for zid: String in ["rear", "north", "center", "south", "front"]:
		var zdef: Dictionary = WorldMap.DEFENSE_ZONES[zid]
		var z_arr: Array = d_slots.get(zid, [])
		var m_arr: Array = map_by_zone.get(zid, [])
		var combined_items: Array = []
		for si in z_arr.size():
			combined_items.append({"kind": "slot", "bid": str(z_arr[si]), "idx": si})
		for mr in m_arr:
			combined_items.append({"kind": "map", "bid": str(mr.get("bid", "")), "uid": str(mr.get("uid", ""))})
		var is_sel := selected_defense_zone == zid
		var zcard := UiKit.make_panel(Color(0.09, 0.19, 0.30, 0.96) if is_sel else Color(0.06, 0.10, 0.16, 0.94), Color("#fde047") if is_sel else Color("#335577"), 6, 2 if is_sel else 1, 6)
		zcard.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		zcard.custom_minimum_size = Vector2(0, 108)
		zcard.mouse_filter = Control.MOUSE_FILTER_STOP
		var z_cap := zid
		zcard.gui_input.connect(func(ev: InputEvent):
			if ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT:
				selected_defense_zone = z_cap
				_rebuild())
		zone_row.add_child(zcard)

		var zvb := VBoxContainer.new()
		zvb.add_theme_constant_override("separation", 3)
		zcard.add_child(zvb)
		var hdr_txt := "%s (%d)%s" % [str(zdef.name), combined_items.size(), " ▶敌" if zid == "front" else ""]
		var zlbl := UiKit.make_label(hdr_txt, 11, Color("#fde047") if is_sel else Color("#cbd5e1"))
		zlbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		zvb.add_child(zlbl)

		var slots_hb := HBoxContainer.new()
		slots_hb.alignment = BoxContainer.ALIGNMENT_CENTER
		slots_hb.add_theme_constant_override("separation", 4)
		zvb.add_child(slots_hb)
		var show_n := maxi(WorldMap.MAX_DEFENSES_PER_ZONE, mini(combined_items.size(), 3))
		for si in show_n:
			if si < combined_items.size():
				var it: Dictionary = combined_items[si]
				var dbid := str(it.bid)
				var item_vb := VBoxContainer.new()
				item_vb.add_theme_constant_override("separation", 1)
				var mv := UnitModelViewScript.new()
				mv.custom_minimum_size = Vector2(44, 38)
				mv.setup(dbid, true, ally_col, false, true)
				item_vb.add_child(mv)
				var del_b := UiKit.make_button("拆·图" if str(it.kind) == "map" else "拆", 9)
				if str(it.kind) == "map":
					var uid_cap := str(it.uid)
					del_b.tooltip_text = "拆除实景地图放置的该防御工事并回收 70% 资金"
					del_b.pressed.connect(func():
						var ref := Warzone.remove_map_defense(selected_node, uid_cap, false)
						if ref >= 0:
							_show_notice("已拆除实景防御工事并回收资金 +%d。" % ref)
						else:
							_show_notice(Warzone.error, true))
				else:
					var s_idx := int(it.idx)
					del_b.pressed.connect(func():
						if Warzone.sell_defense(selected_node, z_cap, s_idx):
							_show_notice("已拆除站位防御工事并回收 70% 资金。")
						else:
							_show_notice(Warzone.error, true))
				item_vb.add_child(del_b)
				slots_hb.add_child(item_vb)
			else:
				var empty_l := UiKit.make_label("[空位]", 10, Color("#475569"))
				empty_l.custom_minimum_size = Vector2(44, 38)
				empty_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
				empty_l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
				slots_hb.add_child(empty_l)

	var cur_zdef: Dictionary = WorldMap.DEFENSE_ZONES.get(selected_defense_zone, WorldMap.DEFENSE_ZONES["front"])
	col.add_child(UiKit.make_label("当前选中站位：【%s】— %s" % [str(cur_zdef.name), str(cur_zdef.desc)], 11, Color("#93c5fd")))

	# 2) 下半部：可提前建造的遭遇战防御建筑列表
	var d_grid := GridContainer.new()
	d_grid.columns = 3
	d_grid.size_flags_vertical = Control.SIZE_EXPAND_FILL
	d_grid.add_theme_constant_override("h_separation", 8)
	d_grid.add_theme_constant_override("v_separation", 8)
	col.add_child(d_grid)

	for spec: Dictionary in WorldMap.defense_list(country):
		var dbid := str(spec.id)
		var chk := Warzone.can_build_defense(selected_node, selected_defense_zone, dbid, s)
		var dcard := UiKit.make_panel(Color(0.08, 0.14, 0.22, 0.96), Color("#38bdf8") if chk.ok else Color("#334155"), 6, 1, 6)
		dcard.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		dcard.tooltip_text = str(spec.desc)
		d_grid.add_child(dcard)

		var hb := HBoxContainer.new()
		hb.add_theme_constant_override("separation", 6)
		dcard.add_child(hb)

		var mv := UnitModelViewScript.new()
		mv.custom_minimum_size = Vector2(52, 52)
		mv.setup(dbid, true, ally_col, false, true)
		hb.add_child(mv)

		var vb := VBoxContainer.new()
		vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		vb.add_theme_constant_override("separation", 2)
		hb.add_child(vb)
		vb.add_child(UiKit.make_label("%s · %s" % [str(spec.name), str(spec.role)], 11, Color.WHITE))
		var req_t := str(spec.get("req_tech", ""))
		var req_h := int(spec.get("req_hops", 0))
		if not req_t.is_empty():
			var tchk := Rules.tech_coverage_check(s, selected_node, req_t, req_h)
			var is_glob := bool(tchk.get("global", false))
			var def_tech_lbl := ("✓ %s[全局覆盖]" % str(tchk.tech_name) if is_glob else "✓ %s %d/%d跳" % [str(tchk.tech_name), int(tchk.hops), req_h]) if tchk.ok else ("✗ 需全局「%s」(未建)" % str(tchk.tech_name) if is_glob else "✗ 需%s ≤%d跳" % [str(tchk.tech_name), req_h])
			vb.add_child(UiKit.make_label(def_tech_lbl, 10, Color("#86efac") if tchk.ok else Color("#f87171")))
		else:
			vb.add_child(UiKit.make_label("防力 +%.0f · 无需高科" % float(spec.power), 10, UiKit.COL_DIM))
		var bbtn := UiKit.make_button("布防 资金 %d" % int(spec.cost), 10)
		bbtn.icon = CostIcon.texture("credits")
		bbtn.disabled = not chk.ok
		if not chk.ok:
			bbtn.tooltip_text = str(chk.reason)
		bbtn.pressed.connect(func():
			if Warzone.build_defense(selected_node, selected_defense_zone, dbid):
				_show_notice("已在【%s】部署「%s」，突发防守战将直接生效！" % [str(cur_zdef.name), str(spec.name)])
			else:
				_show_notice(Warzone.error, true))
		vb.add_child(bbtn)

	var leg_row := HBoxContainer.new()
	leg_row.add_theme_constant_override("separation", 8)
	col.add_child(leg_row)
	var leg_mv := UnitModelViewScript.new()
	leg_mv.custom_minimum_size = Vector2(56, 40)
	leg_mv.setup("HTNK" if country == WorldMap.FACTION_SOVIET else "MTNK", false, ally_col, true)
	leg_row.add_child(leg_mv)
	var leg_chk := Warzone.can_recruit_new_legion(selected_node, s)
	var leg_btn := UiKit.make_button("组建新军团（4 编队 · 多线作战）· 资金 %d" % WorldMap.NEW_LEGION_COST, 12)
	leg_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	leg_btn.icon = CostIcon.texture("credits")
	leg_btn.disabled = not leg_chk.ok
	leg_btn.tooltip_text = "在 MCV 或战车工厂生产范围内组建一支全新独立军团（上限 %d 支）" % Rules.max_player_legions() if leg_chk.ok else str(leg_chk.reason)
	leg_btn.pressed.connect(func():
		if Warzone.recruit_new_legion(selected_node):
			show_build_popup = false
			_show_notice("新军团已组建完成，本回合即可投入多线探图与进攻！")
		else:
			_show_notice(Warzone.error, true))
	leg_row.add_child(leg_btn)

func _build_reports_drawer(s: Dictionary) -> void:
	var panel := UiKit.make_panel(Color(0.05, 0.08, 0.13, 0.96), Color("#5db8ff"), 8, 2, 10)
	panel.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	panel.offset_left = -430
	panel.offset_right = -14
	panel.offset_top = 66
	panel.offset_bottom = 440
	map_overlay_layer.add_child(panel)

	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 6)
	panel.add_child(col)

	var head := HBoxContainer.new()
	col.add_child(head)
	head.add_child(UiKit.make_label("第 %d 回合 · 战区情报流（非阻塞）" % int(s.turn), 14, UiKit.COL_GOLD))
	_add_spacer(head)
	var close_b := UiKit.make_button("收起", 11)
	close_b.pressed.connect(func():
		show_reports_drawer = false
		_rebuild())
	head.add_child(close_b)

	var sc := ScrollContainer.new()
	sc.name = "WarzoneReportsScroll"
	sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	col.add_child(sc)
	_bind_scroll_bookmark(sc, "warzone_reports")
	var list := VBoxContainer.new()
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list.add_theme_constant_override("separation", 5)
	sc.add_child(list)

	for row: Dictionary in s.get("reports", []):
		var kind := str(row.get("kind", "event"))
		var tc := UiKit.COL_TEXT
		if kind == "supply_cut":
			tc = Color("#ff8a8a")
		elif kind == "threat":
			tc = Color("#ffd46b")
		elif kind == "intel":
			tc = Color("#9ad5ff") if str(row.text).contains("确认情报") else UiKit.COL_DIM
		list.add_child(_wrap_label("• " + str(row.text), 12, tc))

## ==================== 中央模态窗口 ====================

func _make_centered_modal(width: float, height: float, border_col: Color, on_backdrop_click: Callable = Callable()) -> VBoxContainer:
	var dim := ColorRect.new()
	dim.color = Color(0.02, 0.04, 0.08, 0.56)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	if on_backdrop_click.is_valid():
		dim.gui_input.connect(func(ev: InputEvent):
			if ev is InputEventMouseButton and (ev as InputEventMouseButton).pressed and (ev as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
				on_backdrop_click.call())
	modal_layer.add_child(dim)

	var card := UiKit.make_panel(Color(0.06, 0.10, 0.16, 0.98), border_col, 10, 2, 16)
	card.set_anchors_preset(Control.PRESET_CENTER)
	card.offset_left = -width * 0.5
	card.offset_right = width * 0.5
	card.offset_top = -height * 0.5
	card.offset_bottom = height * 0.5
	modal_layer.add_child(card)

	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 10)
	card.add_child(col)
	return col

func _build_locked_modal() -> void:
	var col := _make_centered_modal(460.0, 210.0, UiKit.COL_WARN)
	var heading := _wrap_label("「战区指挥」暂未开放", 22, UiKit.COL_WARN)
	heading.name = "WarzoneLockedHeading"
	col.add_child(heading)
	col.add_child(_wrap_label("该模式仍在制作与调优中，敬请期待。", 14, UiKit.COL_TEXT))
	col.add_child(UiKit.divider())
	var go_menu := UiKit.make_button("返回主菜单 (Esc)", 15)
	go_menu.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	go_menu.pressed.connect(func(): get_tree().change_scene_to_file("res://scenes/main.tscn"))
	col.add_child(go_menu)

func _build_start_modal() -> void:
	var col := _make_centered_modal(680.0, 520.0, UiKit.COL_GOLD)
	var head_row := HBoxContainer.new()
	head_row.add_theme_constant_override("separation", 8)
	col.add_child(head_row)
	head_row.add_child(_wrap_label("《铁潮：战区指挥》V5 · 实时活沙盘 & 黑幕大世界", 20, UiKit.COL_GOLD))
	var arm_open := UiKit.make_button("军工改造局", 12)
	arm_open.add_theme_color_override("font_color", Color("#38bdf8"))
	arm_open.pressed.connect(func():
		show_armory_popup = true
		_rebuild())
	head_row.add_child(arm_open)
	var exit_btn := UiKit.make_button("返回主菜单 (Esc)", 12)
	exit_btn.pressed.connect(func(): get_tree().change_scene_to_file("res://scenes/main.tscn"))
	head_row.add_child(exit_btn)
	col.add_child(_wrap_label("告别枯燥回合打卡！时间实时流逝（Space 随时战术暂停 / 1×·2×·4× 变速），右侧红警快建栏直接往大地图现场拍建筑与防塔！", 12, UiKit.COL_TEXT))
	col.add_child(UiKit.divider())
	col.add_child(_wrap_label(
		"• 纯黑幕战争迷雾（Shroud）：未侦察前敌人、基地与地形全隐没于漆黑黑幕！派车队沿公路驶入即可边走边撕开黑幕，或呼叫侦察机/造雷达扫图。\n• 现场拍建筑 & 实时大地图交火：直接在大地图拍矿场/光棱塔/磁暴线圈实时施工，接触敌军当场开打，遭遇重装基地可随时一键【⚔ 亲自接管 RTS】！\n• 爽游正反馈节奏：资金每秒跳动、敌军倒计时波次反扑、每攻克重要据点弹出「3 选 1 战地空投强化」，新手 3 步轻引导即刻上手！",
		12, UiKit.COL_DIM))
	col.add_child(UiKit.divider())
	col.add_child(_wrap_label("1) 选择开局战略学说：", 13, Color("#38bdf8")))
	var doc_row := HBoxContainer.new()
	doc_row.add_theme_constant_override("separation", 8)
	col.add_child(doc_row)
	for did: String in Armory.DOCTRINE_ORDER:
		var ddef := Armory.doctrine_def(did)
		var active_d := MetaProgress.warzone_doctrine == did
		var db := UiKit.make_button("%s\n[%s]" % [str(ddef.name), str(ddef.tag)], 11)
		db.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		db.toggle_mode = true
		db.button_pressed = active_d
		db.tooltip_text = str(ddef.desc)
		if active_d:
			db.add_theme_color_override("font_color", Color(str(ddef.color)))
		var cap_did := did
		db.pressed.connect(func():
			MetaProgress.set_warzone_doctrine(cap_did)
			_rebuild())
		doc_row.add_child(db)
	var cur_d := Armory.doctrine_def(MetaProgress.warzone_doctrine)
	col.add_child(_wrap_label("当前学说效果：" + str(cur_d.desc), 11, Color(str(cur_d.color))))

	col.add_child(_wrap_label("2) 选择北陆联军阵营装备：", 13, UiKit.COL_ACCENT_2))

	var pick_row := HBoxContainer.new()
	pick_row.add_theme_constant_override("separation", 10)
	col.add_child(pick_row)
	for entry in [[WorldMap.FACTION_ALLIED, "盟军编制（灰熊 / 幻影 / 光棱 / 盟军MCV）"], [WorldMap.FACTION_SOVIET, "苏军编制（犀牛 / V3 / 天启 / 苏军MCV）"]]:
		var btn := UiKit.make_button(str(entry[1]), 13)
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		btn.toggle_mode = true
		btn.button_pressed = start_country == str(entry[0])
		btn.pressed.connect(func():
			start_country = str(entry[0])
			_rebuild())
		pick_row.add_child(btn)

	var launch := UiKit.make_button("开启卡斯蒂尔大兵团战区", 16)
	launch.custom_minimum_size = Vector2(0, 46)
	launch.add_theme_color_override("font_color", UiKit.COL_GOLD)
	launch.pressed.connect(func():
		if Warzone.start_new(start_country):
			selected_actor_kind = "legion"
			selected_actor_id = "legion_1"
			selected_node = "iron_bridge"
			_show_notice("40 分钟史诗大兵团战区已展开！左侧可一键使用战略指令，顶部可随时打开军工改造局。")
		else:
			_show_notice(Warzone.error, true))
	col.add_child(launch)

func _build_engagement_modal(s: Dictionary) -> void:
	var eng := Warzone.active_engagement(s)
	if eng.is_empty():
		return
	var prev := Rules.preview_auto_resolve(s, eng)
	var leg := Warzone.get_legion(str(eng.legion_id), s)
	var can_budget := Warzone.engagement_can_budget(eng)
	var can_cancel := Warzone.can_cancel_engagement(str(eng.id), s)
	var max_budget := mini(int(s.funds), Rules.rts_budget_cap()) if can_budget else 0
	var cur_budget := clampi(int(eng.get("rts_budget", 0)), 0, max_budget)
	var eid := str(eng.id)
	var from_node := str(eng.get("from_node", selected_node))

	var do_cancel := func():
		if Warzone.cancel_engagement(eid):
			selected_node = from_node
			_show_notice("已取消行动并返还 1 点 AP。")
		else:
			_show_notice(Warzone.error, true)

	var col := _make_centered_modal(690.0, 540.0, UiKit.COL_GOLD, do_cancel if can_cancel else Callable())

	var title_row := HBoxContainer.new()
	title_row.add_theme_constant_override("separation", 8)
	col.add_child(title_row)
	title_row.add_child(_wrap_label("战前指挥简报 · " + str(eng.title), 19, UiKit.COL_GOLD))
	if can_cancel:
		var top_close := UiKit.make_button("✕ 取消 (Esc)", 12)
		top_close.name = "EngagementCancelTopBtn"
		top_close.tooltip_text = "取消本次行动并返还 1 点 AP，返回大地图"
		top_close.pressed.connect(do_cancel)
		title_row.add_child(top_close)
	else:
		var top_menu := UiKit.make_button("返回主菜单", 12)
		top_menu.tooltip_text = "暂退回主菜单（当前防卫战进度已自动保存）"
		top_menu.pressed.connect(func(): get_tree().change_scene_to_file("res://scenes/main.tscn"))
		title_row.add_child(top_menu)

	col.add_child(_wrap_label("战场模式：%s" % str(prev.get("rts_mode", "")), 12, Color("#7dd3fc")))
	# 前线/中坚/后排兵力分布与生效 Buff 展示
	var pform: Dictionary = prev.get("player_formation", {"front": 0, "mid": 0, "rear": 0})
	var eform: Dictionary = prev.get("enemy_formation", {"front": 0, "mid": 0, "rear": 0})
	var form_lbl := _wrap_label(
		"立体纵深对比：我方 %d 编队（前线 %d · 中坚 %d · 后排 %d）  VS  敌方 %d 编队（前线 %d · 中坚 %d · 后排 %d）" % [
			int(prev.get("player_units_count", leg.units.size())), int(pform.front), int(pform.mid), int(pform.rear),
			int(prev.get("enemy_units_count", 0)), int(eform.front), int(eform.mid), int(eform.rear)
		],
		12, Color("#fde68a")
	)
	col.add_child(form_lbl)

	var abuffs: Dictionary = prev.get("active_buffs", {})
	if not abuffs.is_empty() or bool(prev.get("enemy_emp", false)):
		var bnames: Array[String] = []
		for bk in abuffs:
			if int(abuffs[bk]) > 0:
				bnames.append("★" + str(Armory.buff_def(str(bk)).name))
		if bool(prev.get("enemy_emp", false)):
			bnames.append("⚡敌方EMP断电(防塔瘫痪/军营停产)")
		if not bnames.is_empty():
			col.add_child(_wrap_label("本场生效战略 Buff：" + " ｜ ".join(bnames), 12, Color("#4ade80")))

	# 联合协同参战：勾选同点或相邻友军凑出 50~60 单位史诗会战！
	var eng_nid := str(eng.get("node", ""))
	if str(eng.get("kind", "")) != "evacuate":
		var sup_cands := Rules.allied_support_legions(s, eng_nid, str(eng.legion_id), from_node)
		if not sup_cands.is_empty():
			var sup_row := HBoxContainer.new()
			sup_row.name = "JointBattleSupportRow"
			sup_row.add_theme_constant_override("separation", 6)
			col.add_child(sup_row)
			sup_row.add_child(UiKit.make_label("联合协同（凑50~60大军）：", 11, Color("#38bdf8")))
			var cur_sups: Array = eng.get("support_legion_ids", [])
			for sleg: Dictionary in sup_cands:
				var slid := str(sleg.id)
				var checked := slid in cur_sups
				var sb := UiKit.make_button("%s%s (%d队)" % ["✓ " if checked else "+ ", str(sleg.name), sleg.units.size()], 11)
				sb.name = "SupportToggle_" + slid
				sb.toggle_mode = true
				sb.button_pressed = checked
				if checked:
					sb.add_theme_color_override("font_color", Color("#4ade80"))
				var cap_slid := slid
				sb.pressed.connect(func(): Warzone.toggle_engagement_support(eid, cap_slid))
				sup_row.add_child(sb)

	var eng_def_cnt := Rules.node_defense_count(s, eng_nid)
	if str(eng.get("kind", "")) == "defend_bridge" and eng_def_cnt > 0:
		var def_names: Array[String] = []
		for p_raw in Rules.node_defense_placements(s, eng_nid):
			if p_raw is Dictionary:
				def_names.append(WorldMap.defense_name(str(s.country), str((p_raw as Dictionary).get("bid", ""))))
		for dz_key in WorldMap.DEFENSE_ZONE_ORDER:
			for dbid_raw in Rules.node_defense_slots(s, eng_nid).get(dz_key, []):
				def_names.append(WorldMap.defense_name(str(s.country), str(dbid_raw)))
		var def_banner := _wrap_label("🛡 提前布防已就绪（共 %d 座：%s），将在本场突发防守战按站位直接参战！" % [eng_def_cnt, "、".join(def_names.slice(0, mini(def_names.size(), 6))) + (" 等" if def_names.size() > 6 else "")], 12, UiKit.COL_OK)
		def_banner.name = "EngagementPrebuiltDefenseBanner"
		col.add_child(def_banner)
	col.add_child(_wrap_label("我方：%s（%d/%d 编队 · 均血 %d%%） · 预计胜率 %d%%" % [
		str(leg.get("name", "")), leg.get("units", []).size(), WorldMap.MAX_LEGION_UNITS,
		int(round(Rules.average_hp(leg.get("units", [])) * 100.0)), int(prev.win_chance)
	], 13, UiKit.COL_TEXT))

	var bar_bg := ProgressBar.new()
	bar_bg.min_value = 0.0
	bar_bg.max_value = 100.0
	bar_bg.value = float(prev.win_chance)
	bar_bg.show_percentage = false
	bar_bg.custom_minimum_size = Vector2(0, 14)
	col.add_child(bar_bg)

	col.add_child(_wrap_label("自动结算预估：\n• 我方：%s\n• 敌方：%s\n• 风险：%s" % [
		str(prev.player_loss_text), str(prev.enemy_loss_text), str(prev.retreat_risk)
	], 12, Color("#cfe4f7")))
	col.add_child(UiKit.divider())

	var budget_lbl := UiKit.make_label("", 13, Color("#fde047") if max_budget > 0 else UiKit.COL_WARN)
	col.add_child(budget_lbl)

	var slider := HSlider.new()
	slider.min_value = 0
	slider.max_value = maxi(100, max_budget)
	slider.step = 100
	slider.value = cur_budget
	slider.editable = max_budget > 0
	col.add_child(slider)

	var rts_btn := UiKit.make_button("", 14)
	var update_budget_ui := func(val: int):
		var clamped := clampi(val, 0, max_budget)
		if not can_budget and str(eng.get("supply_status", "road")) != "cut" and str(eng.get("kind", "")) != "evacuate":
			budget_lbl.text = "纯野战（未携带 MCV）：无基地车与建筑，不可拨款（将 MCV 拖至出发点随行即可带基地车进场！）"
		else:
			budget_lbl.text = "RTS 战场军费拨款：资金 %d / 可用上限 %d（余款 80%% 回流 · 空槽带出新兵）" % [clamped, max_budget]
		rts_btn.text = "亲自指挥（进入 RTS · 拨款 %d）" % clamped if clamped > 0 else "亲自指挥（进入 RTS）"
		rts_btn.icon = CostIcon.texture("credits") if clamped > 0 else null

	slider.value_changed.connect(func(v: float): update_budget_ui.call(int(round(v))))

	var preset_row := HBoxContainer.new()
	preset_row.add_theme_constant_override("separation", 8)
	col.add_child(preset_row)
	for preset in [[0, "零拨款 ($0)"], [mini(800, max_budget), "标准 ($%d)" % mini(800, max_budget)], [mini(1600, max_budget), "重金 ($%d)" % mini(1600, max_budget)]]:
		var pb := UiKit.make_button(str(preset[1]), 11)
		pb.disabled = max_budget == 0 and int(preset[0]) > 0
		var pv := int(preset[0])
		pb.pressed.connect(func():
			slider.value = pv
			update_budget_ui.call(pv))
		preset_row.add_child(pb)

	update_budget_ui.call(cur_budget)

	var btn_row := HBoxContainer.new()
	btn_row.add_theme_constant_override("separation", 10)
	col.add_child(btn_row)

	rts_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rts_btn.custom_minimum_size = Vector2(0, 44)
	rts_btn.add_theme_color_override("font_color", UiKit.COL_GOLD)
	rts_btn.pressed.connect(func():
		var chosen_b := 0 if max_budget == 0 else clampi(int(round(slider.value)), 0, max_budget)
		if Warzone.launch_rts_battle(eid, chosen_b):
			BattleLoading.open(get_tree())
		else:
			_show_notice(Warzone.error, true))
	btn_row.add_child(rts_btn)

	var auto_btn := UiKit.make_button("自动战斗", 14)
	auto_btn.name = "EngagementAutoBtn"
	auto_btn.custom_minimum_size = Vector2(120, 44)
	auto_btn.pressed.connect(func(): _trigger_auto_battle_with_animation(eid))
	btn_row.add_child(auto_btn)

	if can_cancel:
		var cancel_btn := UiKit.make_button("取消返回", 14)
		cancel_btn.name = "EngagementCancelBtn"
		cancel_btn.custom_minimum_size = Vector2(106, 44)
		cancel_btn.tooltip_text = "退出简报、取消行动并返还 1 点 AP（快捷键 Esc）"
		cancel_btn.pressed.connect(do_cancel)
		btn_row.add_child(cancel_btn)

func _build_pending_battle_modal(s: Dictionary) -> void:
	var col := _make_centered_modal(480.0, 260.0, UiKit.COL_GOLD)
	col.add_child(_wrap_label("存在尚未结算的战区 RTS 交战", 18, UiKit.COL_GOLD))
	var eid := str(s.get("pending_battle_id", ""))
	var cont := UiKit.make_button("继续进入 RTS 战斗", 15)
	cont.custom_minimum_size = Vector2(0, 42)
	cont.pressed.connect(func():
		if Warzone.prepare_battle_request(eid):
			BattleLoading.open(get_tree())
		else:
			_show_notice(Warzone.error, true))
	col.add_child(cont)

	var fallback := UiKit.make_button("改用自动结算该场交战", 14)
	fallback.pressed.connect(func():
		var next := Warzone.state.duplicate(true)
		next.phase = "engagements"
		if Warzone.commit(next):
			Warzone.resolve_auto(eid))
	col.add_child(fallback)

	var back_menu := UiKit.make_button("返回主菜单", 13)
	back_menu.pressed.connect(func(): get_tree().change_scene_to_file("res://scenes/main.tscn"))
	col.add_child(back_menu)

func _build_finish_modal(s: Dictionary) -> void:
	var win := str(s.phase) == "victory"
	var col := _make_centered_modal(520.0, 340.0, UiKit.COL_OK if win else UiKit.COL_WARN)
	col.add_child(_wrap_label("战区战役胜利！" if win else "战区战役失利", 26, UiKit.COL_OK if win else UiKit.COL_WARN))
	col.add_child(_wrap_label("历时 %d / %d 回合 · 剩余资金 %d" % [int(s.turn), int(s.max_turns), int(s.funds)], 14, UiKit.COL_TEXT))
	col.add_child(UiKit.divider())
	for row: Dictionary in s.get("reports", []):
		if str(row.get("kind", "")) == "event":
			col.add_child(_wrap_label("• " + str(row.text), 13, UiKit.COL_TEXT))
	var act_row := HBoxContainer.new()
	act_row.add_theme_constant_override("separation", 10)
	col.add_child(act_row)
	var again := UiKit.make_button("开启新的卡斯蒂尔走廊战区", 15)
	again.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	again.custom_minimum_size = Vector2(0, 46)
	again.pressed.connect(func(): Warzone.reset_campaign())
	act_row.add_child(again)
	var exit_menu := UiKit.make_button("返回主菜单", 14)
	exit_menu.custom_minimum_size = Vector2(124, 46)
	exit_menu.pressed.connect(func(): get_tree().change_scene_to_file("res://scenes/main.tscn"))
	act_row.add_child(exit_menu)

## ==================== 交互回调 ====================

func _on_actor_badge_clicked(actor_kind: String, actor_id: String, node_id: String) -> void:
	if not GM.is_warzone_slg_unlocked():
		return
	selected_actor_kind = actor_kind
	selected_actor_id = actor_id
	selected_node = node_id
	show_recruit_popup = false
	show_build_popup = false
	_rebuild()

func _on_drag_move(actor_kind: String, actor_id: String, target_node: String) -> void:
	if not GM.is_warzone_slg_unlocked() or not Warzone.has_active_save():
		return
	var prev_node := ""
	if actor_kind == "legion":
		prev_node = str(Warzone.get_legion(actor_id, Warzone.state).get("node", ""))
	else:
		prev_node = str(Warzone.get_mcv(actor_id, Warzone.state).get("node", ""))
	selected_actor_kind = actor_kind
	selected_actor_id = actor_id
	show_recruit_popup = false
	show_build_popup = false
	# 实时活沙盘模式：下达沿真实公路平滑行军，边走边撕开战争黑幕！
	if Warzone.is_realtime_mode():
		var res := Warzone.order_realtime_march(actor_kind, actor_id, target_node)
		if bool(res.get("ok", false)):
			var path_arr: Array = res.get("path", [])
			if is_instance_valid(map_canvas) and not prev_node.is_empty():
				map_canvas.play_move_trail(prev_node, target_node, Color("#fde047") if actor_kind == "mcv" else Color("#38bdf8"))
			var dest_vis := str(Warzone.intel_info().get("visibility", {}).get(target_node, "unexplored"))
			var dest_name := "未知黑幕区" if dest_vis == "unexplored" else WorldMap.node_name(target_node)
			_show_notice("▶ 已出发前往「%s」（沿路 %d 段，实时推开黑幕）" % [dest_name, maxi(1, path_arr.size() - 1)])
		else:
			_show_notice(Warzone.error, true)
		return
	var ok := Warzone.move_or_attack_legion(actor_id, target_node) if actor_kind == "legion" else Warzone.move_mcv(actor_id, target_node)
	if ok:
		selected_node = target_node
		if is_instance_valid(map_canvas) and not prev_node.is_empty():
			var trail_col := Color("#f87171") if str(Warzone.state.get("phase", "")) == "engagements" else (Color("#fde047") if actor_kind == "mcv" else Color("#4ade80"))
			map_canvas.play_move_trail(prev_node, target_node, trail_col)
		_show_notice("已执行前往 %s 的即时行动。" % WorldMap.node_name(target_node))
	else:
		_show_notice(Warzone.error, true)

func _on_node_clicked(node_id: String, right_button: bool) -> void:
	if not GM.is_warzone_slg_unlocked() or not Warzone.has_active_save():
		return
	var s := Warzone.state
	if scout_targeting:
		if right_button:
			scout_targeting = false
			_show_notice("已取消侦察扫描瞄准。")
			_rebuild()
			return
		if Warzone.scout_scan_node(node_id):
			scout_targeting = false
			_show_notice("📡 侦察机已扫描目标空域，撕开周边 2 跳战争黑幕！")
		else:
			_show_notice(Warzone.error, true)
		return
	if not targeting_power_id.is_empty():
		if right_button:
			targeting_power_id = ""
			_show_notice("已取消战略指令瞄准。")
			_rebuild()
			return
		var pid := targeting_power_id
		if Warzone.cast_strategic_power(pid, node_id, selected_actor_kind, selected_actor_id):
			targeting_power_id = ""
			selected_node = node_id
			_show_notice("已发动战略指令【%s】→ %s！" % [str(Armory.power_def(pid).get("name", pid)), WorldMap.node_name(node_id)])
		else:
			_show_notice(Warzone.error, true)
		return
	if right_button and str(s.phase) == "active":
		_on_drag_move(selected_actor_kind, selected_actor_id, node_id)
		return
	selected_node = node_id
	show_recruit_popup = false
	show_build_popup = false
	for leg: Dictionary in s.player_legions:
		if str(leg.node) == node_id and not leg.units.is_empty():
			selected_actor_kind = "legion"
			selected_actor_id = str(leg.id)
			_rebuild()
			return
	for mcv: Dictionary in s.get("player_mcvs", []):
		if bool(mcv.get("alive", true)) and str(mcv.node) == node_id:
			selected_actor_kind = "mcv"
			selected_actor_id = str(mcv.id)
			_rebuild()
			return
	_rebuild()

func _trigger_auto_battle_with_animation(eid: String) -> void:
	var pre_state := Warzone.state.duplicate(true)
	var eng := Warzone.get_engagement(eid, pre_state)
	if eng.is_empty():
		return
	var lid := str(eng.get("legion_id", ""))
	var pre_leg := Warzone.get_legion(lid, pre_state)
	var ally_before: Array = pre_leg.get("units", []).duplicate(true)
	var enemy_ids: Array = eng.get("enemy_ids", [])
	var enemy_before: Array = []
	var enemy_names: Array[String] = []
	var is_ft := false
	for ef: Dictionary in pre_state.get("enemy_forces", []):
		if str(ef.get("id", "")) in enemy_ids:
			if str(ef.get("faction", "enemy")) == WorldMap.FACTION_FUTURETECH:
				is_ft = true
			enemy_names.append(str(ef.get("name", "敌军")))
			for u: Dictionary in ef.get("units", []):
				enemy_before.append(u.duplicate(true))

	if not Warzone.resolve_auto(eid):
		_show_notice(Warzone.error, true)
		return

	var post_state := Warzone.state
	var post_leg := Warzone.get_legion(lid, post_state)
	var ally_after: Array = post_leg.get("units", []).duplicate(true)
	var enemy_after: Array = []
	for ef: Dictionary in post_state.get("enemy_forces", []):
		if str(ef.get("id", "")) in enemy_ids:
			for u: Dictionary in ef.get("units", []):
				enemy_after.append(u.duplicate(true))

	var from_node := str(eng.get("from_node", ""))
	var target_node := str(eng.get("node", ""))
	if not target_node.is_empty():
		map_canvas.focus_node(target_node)
	map_canvas.play_auto_battle_fx(from_node, target_node)

	var res_info: Dictionary = Warzone.last_auto_resolve_result
	var payload := {
		"title": str(eng.get("title", "自动战斗")),
		"ally_name": str(pre_leg.get("name", "我军")),
		"enemy_name": " / ".join(enemy_names) if not enemy_names.is_empty() else "铁幕守军",
		"country": str(pre_state.get("country", WorldMap.FACTION_ALLIED)),
		"ally_color": HouseColor.player_color(),
		"ally_units_before": ally_before,
		"ally_units_after": ally_after,
		"enemy_units_before": enemy_before,
		"enemy_units_after": enemy_after,
		"outcome": str(res_info.get("outcome", "victory")),
		"summary": str(res_info.get("summary", "交战已自动结算，真实战损已回写大地图。")),
		"is_futuretech": is_ft,
		"from_node": from_node,
		"target_node": target_node
	}
	_show_auto_battle_overlay(payload)

func _show_auto_battle_overlay(payload: Dictionary) -> void:
	_clear(auto_battle_layer)
	var ov = AutoBattleOverlayScript.new()
	ov.name = "AutoBattleOverlay"
	ov.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	ov.setup(payload)
	ov.finished.connect(func():
		if is_instance_valid(_auto_battle_overlay):
			_auto_battle_overlay.queue_free()
		_auto_battle_overlay = null
		_show_notice(str(payload.get("summary", "交战已结算。"))))
	auto_battle_layer.add_child(ov)
	_auto_battle_overlay = ov

func _select_next_ready_actor() -> void:
	var s := Warzone.state
	var ready_actors: Array = []
	for leg: Dictionary in s.get("player_legions", []):
		if not leg.units.is_empty() and int(leg.get("ap", 0)) > 0:
			ready_actors.append({"kind": "legion", "id": str(leg.id), "node": str(leg.node), "name": str(leg.get("name", "军团"))})
	for mcv: Dictionary in s.get("player_mcvs", []):
		if bool(mcv.get("alive", true)) and not bool(mcv.get("deployed", false)) and int(mcv.get("ap", 0)) > 0:
			ready_actors.append({"kind": "mcv", "id": str(mcv.id), "node": str(mcv.node), "name": str(mcv.get("name", "MCV"))})
	if ready_actors.is_empty():
		_show_notice("本回合已无剩余可移动单位，可点击「结束回合」。")
		return
	var cur_idx := -1
	for i in ready_actors.size():
		if str(ready_actors[i].kind) == selected_actor_kind and str(ready_actors[i].id) == selected_actor_id:
			cur_idx = i
			break
	var next_row: Dictionary = ready_actors[(cur_idx + 1) % ready_actors.size()]
	selected_actor_kind = str(next_row.kind)
	selected_actor_id = str(next_row.id)
	selected_node = str(next_row.node)
	show_recruit_popup = false
	show_build_popup = false
	_end_turn_burst_timer = 0.0
	map_canvas.focus_node(selected_node)
	_rebuild()
	_show_notice("已聚焦可移动单位：%s（拖拽或右键高亮相邻点行动）。" % str(next_row.name))

## ==================== 40 节点战区永久战略科技树浮窗（方案 B · 高密度指挥官卡片看板） ====================

func _build_tech_tree_popup() -> void:
	var close_cb := func():
		show_tech_tree_popup = false
		_rebuild()
	var vp := get_viewport_rect().size
	var modal_w := clampf(vp.x - 48.0, 960.0, 1440.0) if vp.x > 100.0 else 1180.0
	var modal_h := clampf(vp.y - 44.0, 620.0, 860.0) if vp.y > 100.0 else 660.0
	var cur_bdef: Dictionary = TechTree.BRANCHES.get(tech_tree_branch, TechTree.BRANCHES["mobility"])
	var cur_bcol := Color(str(cur_bdef.color))

	var col := _make_centered_modal(modal_w, modal_h, cur_bcol, close_cb)
	var modal_card: Control = col.get_parent() as Control
	if modal_card != null:
		modal_card.name = "WarzoneTechTreePopup"

	# -------------------- 1. 顶部指挥顶栏（标题 + 双货币胶囊 + 关闭） --------------------
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 10)
	col.add_child(head)

	var title_vb := VBoxContainer.new()
	title_vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title_vb.add_theme_constant_override("separation", 2)
	head.add_child(title_vb)
	title_vb.add_child(UiKit.make_label("战区战略科技树 · 指挥官高密度看板（已激活 %d / %d）" % [MetaProgress.warzone_techs.size(), TechTree.node_count()], 18, Color("#e0f2fe")))
	title_vb.add_child(UiKit.make_label("双货币分工：数值强化耗「军需券」 · 性质机制突破耗「战略点」 · 永久跨局生效", 11, Color("#88a7c4")))

	var cr_pill := UiKit.make_panel(Color("#0c201b"), Color("#2e7d56"), 6, 1, 7)
	head.add_child(cr_pill)
	var cr_hb := HBoxContainer.new()
	cr_pill.add_child(cr_hb)
	CostIcon.balance_label(cr_hb, "credits", "军需券 %d（数值）" % int(floor(MetaProgress.balance("credits"))), 13, Color("#86efac"))

	var co_pill := UiKit.make_panel(Color("#1d180c"), Color("#ca8a04"), 6, 1, 7)
	head.add_child(co_pill)
	var co_hb := HBoxContainer.new()
	co_pill.add_child(co_hb)
	CostIcon.balance_label(co_hb, "cores", "战略点 %d（性质）" % int(floor(MetaProgress.balance("cores"))), 13, Color("#fde047"))

	var close_b := UiKit.make_button("关闭 (Esc)", 12)
	close_b.custom_minimum_size = Vector2(96, 36)
	close_b.pressed.connect(close_cb)
	head.add_child(close_b)

	col.add_child(UiKit.divider())

	# -------------------- 2. 主体双栏：左侧 4 分支与全局加成导轨 + 右侧 T1~T5 高密度双轨矩阵 --------------------
	var body_hb := HBoxContainer.new()
	body_hb.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body_hb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body_hb.add_theme_constant_override("separation", 12)
	col.add_child(body_hb)

	# ---------- 左侧导轨（4 分支导航 + 全局已激活加成速览） ----------
	var side_panel := UiKit.make_panel(Color(0.038, 0.068, 0.115, 0.96), Color("#213d5a"), 8, 1, 10)
	side_panel.custom_minimum_size = Vector2(268, 0)
	side_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body_hb.add_child(side_panel)

	var side_vb := VBoxContainer.new()
	side_vb.add_theme_constant_override("separation", 8)
	side_panel.add_child(side_vb)
	side_vb.add_child(UiKit.make_label("BRANCHES // 40 节点总览 (%d/%d)" % [MetaProgress.warzone_techs.size(), TechTree.node_count()], 11, Color("#7dd3fc")))

	for bid: String in TechTree.BRANCH_ORDER:
		var bdef: Dictionary = TechTree.BRANCHES[bid]
		var bcol := Color(str(bdef.color))
		var bnodes := TechTree.branch_nodes(bid)
		var owned_cnt := 0
		for row: Dictionary in bnodes:
			if MetaProgress.has_warzone_tech(str(row.id)):
				owned_cnt += 1
		var is_cur := tech_tree_branch == bid
		var card_bg := Color(bcol.r * 0.14, bcol.g * 0.16, bcol.b * 0.22, 0.96) if is_cur else Color(0.055, 0.088, 0.14, 0.96)
		var tab_wrap := UiKit.make_panel(card_bg, bcol if is_cur else Color("#1f3650"), 7, 2 if is_cur else 1, 7)
		side_vb.add_child(tab_wrap)
		TechFX.attach_fx(tab_wrap, bcol, is_cur, false)

		var tvb := VBoxContainer.new()
		tvb.add_theme_constant_override("separation", 4)
		tab_wrap.add_child(tvb)

		var top_line := HBoxContainer.new()
		top_line.add_theme_constant_override("separation", 6)
		tvb.add_child(top_line)

		var bicon := TechTreeWidgets.BranchBadgeIcon.new()
		bicon.branch_id = bid
		bicon.accent = bcol
		bicon.custom_minimum_size = Vector2(20, 20)
		bicon.mouse_filter = Control.MOUSE_FILTER_IGNORE
		top_line.add_child(bicon)

		var tb := UiKit.make_button("%s (%d/%d)" % [str(bdef.name), owned_cnt, bnodes.size()], 13)
		tb.name = "TechBranchTab_" + bid
		tb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tb.alignment = HORIZONTAL_ALIGNMENT_LEFT
		tb.toggle_mode = true
		tb.button_pressed = is_cur
		tb.custom_minimum_size = Vector2(0, 26)
		tb.add_theme_color_override("font_color", bcol if is_cur else UiKit.COL_TEXT)
		tb.add_theme_stylebox_override("normal", UiKit.panel_style(Color(0, 0, 0, 0), Color(0, 0, 0, 0), 4, 0, 2))
		tb.add_theme_stylebox_override("hover", UiKit.panel_style(Color(bcol.r, bcol.g, bcol.b, 0.15), Color(0, 0, 0, 0), 4, 0, 2))
		tb.add_theme_stylebox_override("pressed", UiKit.panel_style(Color(0, 0, 0, 0), Color(0, 0, 0, 0), 4, 0, 2))
		var cap_bid := bid
		tb.pressed.connect(func():
			tech_tree_branch = cap_bid
			bookmarks.set_value("warzone_tech_branch", cap_bid)
			_bookmarks_dirty = true
			_rebuild())
		top_line.add_child(tb)

		var pbar := ProgressBar.new()
		pbar.max_value = float(maxi(1, bnodes.size()))
		pbar.value = float(owned_cnt)
		pbar.show_percentage = false
		pbar.custom_minimum_size = Vector2(0, 6)
		var pbg := StyleBoxFlat.new()
		pbg.bg_color = Color("#07101a")
		pbg.set_corner_radius_all(3)
		var pfg := StyleBoxFlat.new()
		pfg.bg_color = bcol
		pfg.set_corner_radius_all(3)
		pbar.add_theme_stylebox_override("background", pbg)
		pbar.add_theme_stylebox_override("fill", pfg)
		tvb.add_child(pbar)

	# 左侧下方：全局已激活战区加成实时速览
	var sum_panel := UiKit.make_panel(Color("#081320"), Color("#234260"), 7, 1, 8)
	sum_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	side_vb.add_child(sum_panel)
	var sum_sc := ScrollContainer.new()
	sum_sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	sum_sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	sum_panel.add_child(sum_sc)
	TechFX.enhance_scroll(sum_sc, cur_bcol, 80.0)
	var sum_vb := VBoxContainer.new()
	sum_vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sum_vb.add_theme_constant_override("separation", 4)
	sum_sc.add_child(sum_vb)
	sum_vb.add_child(UiKit.make_label("全局已激活战区加成", 12, Color("#fde047")))
	sum_vb.add_child(UiKit.divider())

	var mods: Dictionary = MetaProgress.warzone_tech_modifiers()
	var summary_rows := [
		["军团安全行军", "%d 格" % Rules.march_range("legion", false), "#38bdf8"],
		["增援行军距离", "%d 格" % Rules.march_range("legion", true), "#38bdf8"],
		["军团最大 AP", "%d AP" % Rules.legion_max_ap(false), "#38bdf8"],
		["MCV 建造范围", "%d 跳" % Rules.mcv_range(), "#fbbf24"],
		["车厂/兵营/船厂", "%d 跳" % Rules.production_range("war_factory"), "#fbbf24"],
		["单军团编队上限", "%d 编队" % (10 + int(mods.get("max_legion_units_bonus", 0))), "#fbbf24"],
		["领地基础税收", "+%d%%" % int(round((float(mods.get("tax_mult", 1.0)) - 1.0) * 100.0)), "#4ade80"],
		["全军维护费减免", "%d%%" % int(round((float(mods.get("upkeep_mult", 1.0)) - 1.0) * 100.0)), "#4ade80"],
		["全军攻防加成", "攻+%d%% 血+%d%%" % [int(round((float(mods.get("attack_mult", 1.0)) - 1.0) * 100.0)), int(round((float(mods.get("hp_mult", 1.0)) - 1.0) * 100.0))], "#f87171"],
		["据点/军团视野", "+%d 跳" % int(mods.get("vision_hops_bonus", 0)), "#f87171"]
	]
	for sr in summary_rows:
		var rhb := HBoxContainer.new()
		sum_vb.add_child(rhb)
		var lk := UiKit.make_label(str(sr[0]), 11, Color("#a5bed6"))
		lk.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		rhb.add_child(lk)
		rhb.add_child(UiKit.make_label(str(sr[1]), 11, Color(str(sr[2]))))

	# ---------- 右侧：当前分支横幅 + T1~T5 高密度双轨卡片矩阵 ----------
	var right_vb := VBoxContainer.new()
	right_vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right_vb.size_flags_vertical = Control.SIZE_EXPAND_FILL
	right_vb.add_theme_constant_override("separation", 8)
	body_hb.add_child(right_vb)

	var bnodes := TechTree.branch_nodes(tech_tree_branch)
	var cur_owned := 0
	for row: Dictionary in bnodes:
		if MetaProgress.has_warzone_tech(str(row.id)):
			cur_owned += 1

	var banner := UiKit.make_panel(Color(0.055, 0.11, 0.18, 0.96), cur_bcol, 8, 1, 9)
	right_vb.add_child(banner)
	var ban_vb := VBoxContainer.new()
	ban_vb.add_theme_constant_override("separation", 5)
	banner.add_child(ban_vb)

	var ban_top := HBoxContainer.new()
	ban_top.add_theme_constant_override("separation", 8)
	ban_vb.add_child(ban_top)
	var ban_icon := TechTreeWidgets.BranchBadgeIcon.new()
	ban_icon.branch_id = tech_tree_branch
	ban_icon.accent = cur_bcol
	ban_icon.custom_minimum_size = Vector2(24, 24)
	ban_top.add_child(ban_icon)
	ban_top.add_child(UiKit.make_label("%s（%d / %d）" % [str(cur_bdef.name), cur_owned, bnodes.size()], 15, cur_bcol))
	var ban_desc := UiKit.make_label(str(cur_bdef.desc), 11, Color("#b6cde3"))
	ban_desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	ban_desc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ban_top.add_child(ban_desc)

	var track_names := {
		"mobility": ["左轨 · 军团行军与 AP 突击线", "右轨 · MCV 展开、舟桥与撤退保障线"],
		"economy": ["左轨 · 税务、铁路贸易与后勤扩编线", "右轨 · 采矿产能、野区赏金与战后打捞线"],
		"industry": ["左轨 · 基地建设、生产范围与精锐老兵线", "右轨 · 军团编队、维修与要塞布防线"],
		"combat": ["左轨 · 火力穿甲、侦察视野与断供应急线", "右轨 · 装甲耐久、驻防工事与近卫光环线"]
	}
	var tlabels: Array = track_names.get(tech_tree_branch, ["左轨 · 主线 A", "右轨 · 主线 B"])
	var track_bar := HBoxContainer.new()
	track_bar.add_theme_constant_override("separation", 10)
	ban_vb.add_child(track_bar)
	var track_spacer := Control.new()
	track_spacer.custom_minimum_size = Vector2(54, 0)
	track_bar.add_child(track_spacer)
	for ti in 2:
		var tp := UiKit.make_panel(Color("#081422"), Color("#244a6e"), 4, 1, 4)
		tp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		track_bar.add_child(tp)
		var tl := UiKit.make_label(str(tlabels[ti]), 11, Color("#7dd3fc") if ti == 0 else Color("#fde68a"))
		tl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		tp.add_child(tl)

	# 5 层阶梯 × 2 列高密度卡片列表（保留 WarzoneTechTreeScroll 命名与滚动书签）
	var sc := ScrollContainer.new()
	sc.name = "WarzoneTechTreeScroll"
	sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	sc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	right_vb.add_child(sc)
	TechFX.enhance_scroll(sc, cur_bcol, 100.0)
	_bind_scroll_bookmark(sc, "warzone_tech_tree/" + tech_tree_branch)

	var tier_vbox := VBoxContainer.new()
	tier_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tier_vbox.add_theme_constant_override("separation", 0)
	sc.add_child(tier_vbox)

	var by_tier: Dictionary = {}
	for row: Dictionary in bnodes:
		var t := int(row.get("tier", 1))
		if not by_tier.has(t):
			by_tier[t] = []
		by_tier[t].append(row)

	for tier in range(1, 6):
		var tier_nodes: Array = by_tier.get(tier, [])
		if tier_nodes.is_empty():
			continue

		# 阶梯间垂直发光前置导管（T1→T2→T3→T4→T5）
		if tier > 1:
			var pipe := TechTreeWidgets.TierConnectorStrip.new()
			pipe.custom_minimum_size = Vector2(0, 22)
			pipe.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			pipe.mouse_filter = Control.MOUSE_FILTER_IGNORE
			for tn: Dictionary in tier_nodes:
				var nid := str(tn.id)
				var st := "owned" if MetaProgress.has_warzone_tech(nid) else ("can_buy" if MetaProgress.warzone_tech_block_reason(nid).is_empty() else "locked")
				if int(tn.get("col", 0)) == 0:
					pipe.left_state = st
				else:
					pipe.right_state = st
			tier_vbox.add_child(pipe)

		var row_hb := HBoxContainer.new()
		row_hb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row_hb.add_theme_constant_override("separation", 10)
		tier_vbox.add_child(row_hb)

		# 左侧阶梯标牌 T1..T5
		var tier_panel := UiKit.make_panel(Color("#0b1827"), Color(cur_bcol.r, cur_bcol.g, cur_bcol.b, 0.72), 6, 1, 6)
		tier_panel.custom_minimum_size = Vector2(54, 126)
		row_hb.add_child(tier_panel)
		var tier_vb := VBoxContainer.new()
		tier_vb.alignment = BoxContainer.ALIGNMENT_CENTER
		tier_vb.add_theme_constant_override("separation", 2)
		tier_panel.add_child(tier_vb)
		var t_big := UiKit.make_label("T%d" % tier, 15, cur_bcol)
		t_big.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		tier_vb.add_child(t_big)
		var t_sub := UiKit.make_label("第%d阶" % tier, 10, Color("#7c9ab5"))
		t_sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		tier_vb.add_child(t_sub)

		for row: Dictionary in tier_nodes:
			var tid := str(row.id)
			var owned := MetaProgress.has_warzone_tech(tid)
			var block_reason := MetaProgress.warzone_tech_block_reason(tid)
			var can_buy := block_reason.is_empty()
			var kind := str(row.kind)
			var cur := str(row.currency)
			var cost := int(row.cost)
			var border_col := Color("#4ade80") if owned else (Color("#fde047") if (can_buy and kind == "trait") else (Color("#38bdf8") if can_buy else Color("#293b4f")))
			var bg_col := Color(0.05, 0.135, 0.095, 0.96) if owned else (Color(0.068, 0.115, 0.185, 0.96) if can_buy else Color(0.048, 0.072, 0.115, 0.96))

			var card := UiKit.make_panel(bg_col, border_col, 7, 2 if (owned or can_buy) else 1, 9)
			card.name = "TechNodeCard_" + tid
			card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			card.custom_minimum_size = Vector2(0, 126)
			row_hb.add_child(card)
			TechFX.attach_fx(card, border_col, can_buy, can_buy and kind == "trait")

			# 高密度横向双区卡片：左信息 + 右内置研究按钮
			var card_hb := HBoxContainer.new()
			card_hb.add_theme_constant_override("separation", 10)
			card.add_child(card_hb)

			var info_vb := VBoxContainer.new()
			info_vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			info_vb.add_theme_constant_override("separation", 4)
			card_hb.add_child(info_vb)

			var title_hb := HBoxContainer.new()
			title_hb.add_theme_constant_override("separation", 6)
			info_vb.add_child(title_hb)
			title_hb.add_child(UiKit.make_label(str(row.name), 14, Color("#86efac") if owned else (Color.WHITE if can_buy else Color("#94a3b8"))))

			var is_range_tech := tid in ["ind_tech_reach", "ind_mcv_cap"]
			var badge_txt := "★ 生产范围+1跳" if is_range_tech else ("◆ 性质·战略点" if kind == "trait" else "● 数值·军需券")
			var badge_col := Color("#4ade80") if is_range_tech else (Color("#fde047") if kind == "trait" else Color("#7dd3fc"))
			var badge_bg := Color("#0e3626") if is_range_tech else (Color("#2b200c") if kind == "trait" else Color("#0b2236"))
			var badge_p := UiKit.make_panel(badge_bg, Color(badge_col.r, badge_col.g, badge_col.b, 0.72), 4, 1, 3)
			title_hb.add_child(badge_p)
			badge_p.add_child(UiKit.make_label(badge_txt, 10, badge_col))

			var desc_l := _wrap_label(str(row.desc), 11, Color("#d4e4f4") if (owned or can_buy) else Color("#70849c"))
			desc_l.size_flags_vertical = Control.SIZE_EXPAND_FILL
			info_vb.add_child(desc_l)

			var reqs: Array = row.get("requires", [])
			if reqs.is_empty():
				info_vb.add_child(UiKit.make_label("前置：无（初始解锁）", 10, Color("#79a993") if owned else Color("#7c9ab5")))
			else:
				var req_names: Array[String] = []
				var all_req_ok := true
				for rq in reqs:
					var rdef := TechTree.get_node(str(rq))
					var r_ok := MetaProgress.has_warzone_tech(str(rq))
					if not r_ok:
						all_req_ok = false
					req_names.append(("✓ " if r_ok else "未解锁·") + str(rdef.get("name", str(rq))))
				info_vb.add_child(UiKit.make_label("前置：" + " + ".join(req_names), 10, Color("#86efac") if all_req_ok else Color("#64748b")))

			# 右侧内置研究操作按钮
			var btn_col := VBoxContainer.new()
			btn_col.alignment = BoxContainer.ALIGNMENT_CENTER
			btn_col.custom_minimum_size = Vector2(138, 0)
			card_hb.add_child(btn_col)

			var buy_btn := UiKit.make_button("", 11)
			buy_btn.name = "TechBuyBtn_" + tid
			buy_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			buy_btn.custom_minimum_size = Vector2(138, 44)
			if owned:
				buy_btn.text = "✓ 已永久激活"
				buy_btn.disabled = true
				buy_btn.add_theme_stylebox_override("disabled", UiKit.panel_style(Color("#123825"), Color("#4ade80"), 5, 1, 6))
				buy_btn.add_theme_color_override("font_disabled_color", Color("#86efac"))
			else:
				buy_btn.icon = CostIcon.texture(cur)
				buy_btn.text = "研究\n%d %s" % [cost, TechTree.currency_label(cur)]
				buy_btn.disabled = not can_buy
				if can_buy:
					if kind == "trait":
						buy_btn.add_theme_stylebox_override("normal", UiKit.panel_style(Color("#783f0d"), Color("#fde047"), 5, 1, 6))
						buy_btn.add_theme_stylebox_override("hover", UiKit.panel_style(Color("#9a5210"), Color("#fef08a"), 5, 2, 6))
						buy_btn.add_theme_color_override("font_color", Color("#fffbeb"))
					else:
						buy_btn.add_theme_stylebox_override("normal", UiKit.panel_style(Color("#0c4a6e"), Color("#38bdf8"), 5, 1, 6))
						buy_btn.add_theme_stylebox_override("hover", UiKit.panel_style(Color("#0369a1"), Color("#7dd3fc"), 5, 2, 6))
						buy_btn.add_theme_color_override("font_color", Color("#f0f9ff"))
				else:
					buy_btn.tooltip_text = block_reason
					buy_btn.add_theme_stylebox_override("disabled", UiKit.panel_style(Color("#0d1522"), Color("#29394d"), 5, 1, 6))
					buy_btn.add_theme_color_override("font_disabled_color", Color("#64748b"))
			var cap_tid := tid
			var cap_name := str(row.name)
			buy_btn.pressed.connect(func():
				if MetaProgress.buy_warzone_tech(cap_tid):
					_show_notice("已永久解锁战区科技「%s」！" % cap_name)
				else:
					_show_notice(MetaProgress.warzone_tech_block_reason(cap_tid), true))
			btn_col.add_child(buy_btn)
			TechFX.attach_fx(buy_btn, Color("#fde047") if kind == "trait" else Color("#38bdf8"), can_buy, false)

## ==================== 战区战略指令条（超时空转移 / 铁幕 / 空降 / 超频 / 间谍断电 / 轨道轰炸） ====================

func _build_strategic_powers_bar(s: Dictionary) -> void:
	var panel := UiKit.make_panel(Color(0.04, 0.08, 0.14, 0.94), Color("#38bdf8"), 8, 1, 8)
	panel.name = "StrategicPowersBar"
	panel.set_anchors_preset(Control.PRESET_TOP_LEFT)
	panel.offset_left = 14
	panel.offset_top = 68
	panel.offset_right = 202
	panel.offset_bottom = 358
	map_overlay_layer.add_child(panel)

	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 5)
	panel.add_child(col)

	var ce := int(s.get("command_energy", 0))
	var ce_max := int(s.get("command_energy_max", Rules.strategic_energy_max(s)))
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 4)
	col.add_child(head)
	head.add_child(UiKit.make_label("战略指令 ⚡%d/%d" % [ce, ce_max], 12, Color("#38bdf8")))
	if not targeting_power_id.is_empty():
		var cbtn := UiKit.make_button("取消", 10)
		cbtn.pressed.connect(func():
			targeting_power_id = ""
			_rebuild())
		head.add_child(cbtn)

	if not targeting_power_id.is_empty():
		var tp := Armory.power_def(targeting_power_id)
		col.add_child(_wrap_label("🎯 正在瞄准【%s】：请点击地图目标节点（右键/Esc取消）" % str(tp.get("name", "")), 10, Color("#fde047")))

	for pid: String in Armory.STRATEGIC_POWER_ORDER:
		var pdef := Armory.power_def(pid)
		var mode := str(pdef.get("target_mode", "selected_legion"))
		var chk := Warzone.can_cast_strategic_power(pid, "", selected_actor_kind, selected_actor_id, s)
		var cd := Warzone.strategic_power_cooldown_left(pid, s)
		var fcost := int(chk.get("funds", int(pdef.funds)))
		var ecost := int(chk.get("energy", int(pdef.energy)))
		var is_targeting := targeting_power_id == pid

		var cost_tag := "%d⚡" % ecost if fcost == 0 else "%d⚡ $%d" % [ecost, fcost]
		var suffix := " (CD:%d)" % cd if cd > 0 else (" [瞄准中]" if is_targeting else " (%s)" % cost_tag)
		var btn := UiKit.make_button(str(pdef.short) + suffix, 11)
		btn.name = "StrategicPowerBtn_" + pid
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		btn.custom_minimum_size = Vector2(0, 32)
		if is_targeting:
			btn.add_theme_color_override("font_color", Color("#fde047"))
		elif chk.ok:
			btn.add_theme_color_override("font_color", Color(str(pdef.color)))
		else:
			btn.disabled = true
		var tip_cost := "⚡%d" % ecost if fcost == 0 else "⚡%d + 资金 $%d" % [ecost, fcost]
		btn.tooltip_text = "%s\n消耗：%s（冷却 %d 回合）\n%s%s" % [
			str(pdef.name), tip_cost, int(pdef.cooldown),
			str(pdef.desc),
			"\n不可用原因：" + str(chk.reason) if not chk.ok else ""
		]
		var cap_pid := pid
		var cap_mode := mode
		var cap_name := str(pdef.name)
		btn.pressed.connect(func():
			if cap_mode == "selected_legion":
				targeting_power_id = ""
				if Warzone.cast_strategic_power(cap_pid, "", selected_actor_kind, selected_actor_id):
					_show_notice("已发动战略指令【%s】！" % cap_name)
				else:
					_show_notice(Warzone.error, true)
			else:
				if targeting_power_id == cap_pid:
					targeting_power_id = ""
					_rebuild()
				else:
					targeting_power_id = cap_pid
					show_recruit_popup = false
					show_build_popup = false
					show_defense_popup = false
					_show_notice("🎯 已进入【%s】瞄准模式：请直接点击地图上的目标节点！" % cap_name)
					_rebuild())
		col.add_child(btn)

## ==================== 战局外「军工改造局」弹窗（3 学说 + 12 建筑 2 选 1 + 28 单位改造） ====================

func _build_armory_popup() -> void:
	var col := _make_centered_modal(960.0, 620.0, Color("#38bdf8"), func():
		show_armory_popup = false
		_rebuild())
	col.name = "WarzoneArmoryModal"

	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 10)
	col.add_child(head)
	head.add_child(UiKit.make_label("战局外 · 军工改造局（永久解锁 · 随时定制你的专属流派）", 18, Color("#38bdf8")))
	_add_spacer(head)
	CostIcon.balance_label(head, "credits", "军需券 %d" % int(floor(MetaProgress.balance("credits"))), 13, Color("#fde047"))
	CostIcon.balance_label(head, "cores", "战略点 %d" % int(floor(MetaProgress.balance("cores"))), 13, Color("#c084fc"))
	var close_b := UiKit.make_button("关闭 (Esc)", 12)
	close_b.pressed.connect(func():
		show_armory_popup = false
		_rebuild())
	head.add_child(close_b)

	var tabs := HBoxContainer.new()
	tabs.add_theme_constant_override("separation", 8)
	col.add_child(tabs)
	for tspec in [
		["doctrine", "一、战略学说（3 选 1）"],
		["buildings", "二、%d 类基地建筑改装（%d/%d 已装配）" % [WorldMap.FACILITY_ORDER.size(), MetaProgress.warzone_building_mods_equipped.size(), WorldMap.FACILITY_ORDER.size()]],
		["units", "三、%d 种单位专属改造（%d/%d 已激活）" % [Armory.all_unit_mod_ids().size(), MetaProgress.warzone_active_unit_mods().size(), Armory.all_unit_mod_ids().size()]]
	]:
		var tid := str(tspec[0])
		var tb := UiKit.make_button(str(tspec[1]), 12)
		tb.name = "ArmoryTab_" + tid
		tb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tb.toggle_mode = true
		tb.button_pressed = armory_tab == tid
		if armory_tab == tid:
			tb.add_theme_color_override("font_color", Color("#fde047"))
		var cap_t := tid
		tb.pressed.connect(func():
			armory_tab = cap_t
			bookmarks.set_value("warzone_armory_tab", cap_t)
			_bookmarks_dirty = true
			_rebuild())
		tabs.add_child(tb)

	var sc := ScrollContainer.new()
	sc.name = "WarzoneArmoryScroll"
	sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	col.add_child(sc)
	_bind_scroll_bookmark(sc, "warzone_armory/" + armory_tab)

	var ally_col := HouseColor.player_color()
	var preview_country := str(Warzone.state.get("country", start_country)) if Warzone.has_active_save() else start_country

	if armory_tab == "doctrine":
		var vlist := VBoxContainer.new()
		vlist.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		vlist.add_theme_constant_override("separation", 10)
		sc.add_child(vlist)
		vlist.add_child(_wrap_label("战略学说决定每局开局预设与战略节奏（新开战区立即生效，可随时切换）：", 12, UiKit.COL_DIM))
		for did: String in Armory.DOCTRINE_ORDER:
			var ddef := Armory.doctrine_def(did)
			var active_d := MetaProgress.warzone_doctrine == did
			var card := UiKit.make_panel(Color(0.07, 0.12, 0.20, 0.96), Color(str(ddef.color)) if active_d else Color("#334155"), 8, 2 if active_d else 1, 12)
			vlist.add_child(card)
			var hb := HBoxContainer.new()
			hb.add_theme_constant_override("separation", 12)
			card.add_child(hb)
			var info := VBoxContainer.new()
			info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			info.add_theme_constant_override("separation", 4)
			hb.add_child(info)
			info.add_child(UiKit.make_label("%s  ·  [%s]" % [str(ddef.name), str(ddef.tag)], 15, Color(str(ddef.color))))
			info.add_child(_wrap_label(str(ddef.desc), 12, Color("#e2e8f0")))
			var pick_b := UiKit.make_button("✓ 当前启用" if active_d else "切换此学说", 12)
			pick_b.name = "DoctrinePickBtn_" + did
			pick_b.custom_minimum_size = Vector2(150, 40)
			pick_b.disabled = active_d
			var cap_d := did
			var cap_dn := str(ddef.name)
			pick_b.pressed.connect(func():
				MetaProgress.set_warzone_doctrine(cap_d)
				_show_notice("已切换战区战略学说为「%s」（新开战区生效）！" % cap_dn))
			hb.add_child(pick_b)
	elif armory_tab == "buildings":
		var blist := VBoxContainer.new()
		blist.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		blist.add_theme_constant_override("separation", 8)
		sc.add_child(blist)
		for fid: String in WorldMap.FACILITY_ORDER:
			var fdef := WorldMap.facility(fid)
			var bmods := Armory.building_mods_for(fid)
			var eq_id := MetaProgress.equipped_warzone_building_mod(fid)
			var card := UiKit.make_panel(Color(0.07, 0.11, 0.18, 0.96), Color("#4ade80") if not eq_id.is_empty() else Color("#334155"), 8, 1, 10)
			blist.add_child(card)
			var row := HBoxContainer.new()
			row.add_theme_constant_override("separation", 10)
			card.add_child(row)
			var mv := UnitModelViewScript.new()
			mv.custom_minimum_size = Vector2(64, 64)
			mv.setup(WorldMap.facility_rts_bid(preview_country, fid), true, ally_col, false, true)
			row.add_child(mv)
			var left_info := VBoxContainer.new()
			left_info.custom_minimum_size = Vector2(150, 0)
			left_info.add_theme_constant_override("separation", 3)
			row.add_child(left_info)
			left_info.add_child(UiKit.make_label(str(fdef.name), 13, UiKit.COL_GOLD))
			left_info.add_child(UiKit.make_label("分类：" + str(fdef.category), 11, UiKit.COL_DIM))
			left_info.add_child(UiKit.make_label("状态：" + ("已装配改造" if not eq_id.is_empty() else "原厂标准"), 11, Color("#4ade80") if not eq_id.is_empty() else Color("#94a3b8")))

			for bm: Dictionary in bmods:
				var mid := str(bm.id)
				var owned := MetaProgress.has_warzone_building_mod(mid)
				var equipped := eq_id == mid
				var cur := str(bm.currency)
				var cost := int(bm.cost)
				var block_r := MetaProgress.warzone_building_mod_block_reason(mid)
				var bpanel := UiKit.make_panel(Color(0.05, 0.12, 0.18, 0.96) if equipped else Color(0.05, 0.08, 0.14, 0.92), Color("#4ade80") if equipped else (Color("#38bdf8") if owned else Color("#334155")), 6, 2 if equipped else 1, 8)
				bpanel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
				row.add_child(bpanel)
				var bvb := VBoxContainer.new()
				bvb.add_theme_constant_override("separation", 4)
				bpanel.add_child(bvb)
				bvb.add_child(UiKit.make_label("路线 %s · %s" % [str(bm.branch), str(bm.name)], 12, Color("#4ade80") if equipped else Color("#fde047")))
				bvb.add_child(_wrap_label(str(bm.desc), 11, Color("#dbeafe")))
				var ab := UiKit.make_button("", 11)
				ab.name = "BuildingModBtn_" + mid
				if equipped:
					ab.text = "✓ 已装配（点击卸下）"
				elif owned:
					ab.text = "装配此路线"
				else:
					ab.icon = CostIcon.texture(cur)
					ab.text = "解锁 · %s %d" % [TechTree.currency_label(cur), cost]
					ab.disabled = not block_r.is_empty()
					if not block_r.is_empty():
						ab.tooltip_text = block_r
				var cap_fid := fid
				var cap_mid := mid
				var cap_mname := str(bm.name)
				var cap_owned := owned
				var cap_eq := equipped
				ab.pressed.connect(func():
					if cap_eq:
						MetaProgress.equip_warzone_building_mod(cap_fid, "")
						_show_notice("已卸下建筑改造「%s」。" % cap_mname)
					elif cap_owned:
						MetaProgress.equip_warzone_building_mod(cap_fid, cap_mid)
						_show_notice("已装配建筑改造「%s」！" % cap_mname)
					else:
						if MetaProgress.buy_warzone_building_mod(cap_mid):
							_show_notice("已解锁并自动装配建筑改造「%s」！" % cap_mname)
						else:
							_show_notice(MetaProgress.warzone_building_mod_block_reason(cap_mid), true))
				bvb.add_child(ab)
	else:
		var ugrid := GridContainer.new()
		ugrid.columns = 2
		ugrid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		ugrid.add_theme_constant_override("h_separation", 10)
		ugrid.add_theme_constant_override("v_separation", 8)
		sc.add_child(ugrid)
		for uid: String in Armory.all_unit_mod_ids():
			var up := Armory.unit_profile(uid)
			var owned := MetaProgress.has_warzone_unit_mod(uid)
			var active_u := MetaProgress.is_warzone_unit_mod_active(uid)
			var line_str := Armory.line_label(str(up.line))
			var line_col := Color("#f97316") if str(up.line) == "front" else (Color("#c084fc") if str(up.line) == "rear" else Color("#38bdf8"))
			var card := UiKit.make_panel(Color(0.06, 0.13, 0.19, 0.96) if active_u else Color(0.06, 0.09, 0.15, 0.94), Color("#4ade80") if active_u else Color("#334155"), 8, 2 if active_u else 1, 8)
			card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			ugrid.add_child(card)
			var hb := HBoxContainer.new()
			hb.add_theme_constant_override("separation", 8)
			card.add_child(hb)
			var mv := UnitModelViewScript.new()
			mv.custom_minimum_size = Vector2(56, 56)
			mv.setup(uid, false, ally_col, true, true)
			hb.add_child(mv)
			var vb := VBoxContainer.new()
			vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			vb.add_theme_constant_override("separation", 3)
			hb.add_child(vb)
			var hr := HBoxContainer.new()
			hr.add_theme_constant_override("separation", 6)
			vb.add_child(hr)
			hr.add_child(UiKit.make_label("%s · %s" % [WorldMap.unit_name(uid), str(up.mod_name)], 12, Color("#fde047") if active_u else Color.WHITE))
			_add_spacer(hr)
			hr.add_child(UiKit.make_label("[%s]" % line_str, 11, line_col))
			vb.add_child(_wrap_label(str(up.mod_desc), 11, Color("#dbeafe")))
			var ub := UiKit.make_button("", 11)
			ub.name = "UnitModBtn_" + uid
			var cur := str(up.currency)
			var cost := int(up.cost)
			var block_r := MetaProgress.warzone_unit_mod_block_reason(uid)
			if owned:
				ub.text = "✓ 已激活（点击停用）" if active_u else "已解锁（点击启用）"
			else:
				ub.icon = CostIcon.texture(cur)
				ub.text = "改装解锁 · %s %d" % [TechTree.currency_label(cur), cost]
				ub.disabled = not block_r.is_empty()
				if not block_r.is_empty():
					ub.tooltip_text = block_r
			var cap_uid := uid
			var cap_uname := WorldMap.unit_name(uid)
			var cap_owned := owned
			var cap_act := active_u
			ub.pressed.connect(func():
				if cap_owned:
					MetaProgress.toggle_warzone_unit_mod(cap_uid, not cap_act)
					_show_notice("%s单位改造「%s」。" % ["已停用" if cap_act else "已启用", cap_uname])
				else:
					if MetaProgress.buy_warzone_unit_mod(cap_uid):
						_show_notice("已解锁并激活「%s」专属改造！" % cap_uname)
					else:
						_show_notice(MetaProgress.warzone_unit_mod_block_reason(cap_uid), true))
			vb.add_child(ub)

func _lead_unit_id(units: Array, country: String) -> String:
	var best_id := "HTNK" if country == WorldMap.FACTION_SOVIET else "MTNK"
	var best_p := -1.0
	for u: Dictionary in units:
		var p := WorldMap.unit_power(u)
		if p > best_p:
			best_p = p
			best_id = str(u.id)
	return best_id

func _add_spacer(box: HBoxContainer) -> void:
	var sp := Control.new()
	sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	box.add_child(sp)

func _wrap_label(text: String, font_size: int, color: Color) -> Label:
	var lbl := UiKit.make_label(text, font_size, color)
	lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return lbl

## ==================== V5 实时活沙盘 UI：顶栏轻量刷新 / 红警现场快建栏 / 3选1奖励弹窗 ====================

func _refresh_realtime_hud_labels() -> void:
	if not Warzone.has_active_save():
		return
	var s := Warzone.state
	var is_paused := bool(s.get("rt_paused", false))
	var cur_spd := float(s.get("rt_time_scale", 1.0))
	if is_instance_valid(_rt_pause_btn):
		_rt_pause_btn.text = "▶ 继续" if is_paused else "⏸ 暂停"
		_rt_pause_btn.add_theme_color_override("font_color", Color("#fde047") if is_paused else Color("#4ade80"))
	for k in _rt_speed_btns:
		var btn: Button = _rt_speed_btns[k]
		if is_instance_valid(btn):
			var on := not is_paused and int(round(cur_spd)) == int(k)
			btn.add_theme_color_override("font_color", Color("#fde047") if on else Color("#93c5fd"))
	if is_instance_valid(_rt_clock_label):
		var clk := int(floor(float(s.get("rt_clock", 0.0))))
		_rt_clock_label.text = "%02d:%02d" % [clk / 60, clk % 60]
	if is_instance_valid(_rt_funds_label):
		var ips := float(s.get("rt_income_per_sec", RealtimeSim.income_per_second(s)))
		_rt_funds_label.text = "$%d (+$%d/秒)" % [int(s.get("funds", 0)), int(round(ips))]
	if is_instance_valid(_rt_wave_label):
		var wcd := maxi(0, int(ceil(float(s.get("rt_wave_countdown", 48.0)))))
		_rt_wave_label.text = "⚠敌袭 %02d:%02d" % [wcd / 60, wcd % 60]
		_rt_wave_label.add_theme_color_override("font_color", Color("#ff5b5b") if wcd <= 12 else Color("#fb923c"))

func _on_placement_clicked(node_id: String) -> void:
	if placement_spec.is_empty():
		return
	var kind := str(placement_spec.get("kind", ""))
	var item_id := str(placement_spec.get("item_id", ""))
	var cnt := int(placement_spec.get("count", 1))
	var lid := selected_actor_id if selected_actor_kind == "legion" else ""
	var res := Warzone.queue_realtime_build(kind, node_id, item_id, cnt, lid)
	if bool(res.get("ok", false)):
		selected_node = node_id
		var job: Dictionary = res.get("job", {})
		_show_notice("⚒ 已在 %s 现场动工「%s」（预计 %.1f 秒竣工）！" % [
			WorldMap.node_name(node_id), str(job.get("label", item_id)), float(job.get("duration", 4.0))
		])
		# 保持放置模式方便连续拍多座防塔（若资金不足则自动退出）
		if not bool(Warzone.can_queue_realtime_build(kind, node_id, item_id, cnt, lid).get("ok", false)):
			var any_ok := false
			for row: Dictionary in WorldMap.all_nodes():
				if bool(Warzone.can_queue_realtime_build(kind, str(row.id), item_id, cnt, lid).get("ok", false)):
					any_ok = true
					break
			if not any_ok:
				placement_spec = {}
				if is_instance_valid(map_canvas):
					map_canvas.set_placement_mode({})
	else:
		_show_notice(Warzone.error, true)

func _on_skirmish_takeover(skirmish_id: String) -> void:
	if Warzone.enter_skirmish_rts(skirmish_id):
		BattleLoading.open(get_tree())
	else:
		_show_notice(Warzone.error, true)

func _enter_placement_mode(kind: String, item_id: String, label: String, count: int = 1) -> void:
	placement_spec = {"kind": kind, "item_id": item_id, "label": label, "count": count}
	scout_targeting = false
	targeting_power_id = ""
	if is_instance_valid(map_canvas):
		map_canvas.set_placement_mode(placement_spec)
	_show_notice("⚒ 现场建造「%s」：请在大地图上点击绿色亮圈据点直接拍下！（右键取消）" % label)

func _build_realtime_sidebar(s: Dictionary) -> void:
	if not is_instance_valid(sidebar_host):
		return
	_clear(sidebar_host)
	var country := str(s.get("country", WorldMap.FACTION_ALLIED))
	var ally_col := HouseColor.player_color()
	var is_sov := country == WorldMap.FACTION_SOVIET

	# 顶部标题与收起按钮
	var hdr := HBoxContainer.new()
	hdr.add_theme_constant_override("separation", 6)
	sidebar_host.add_child(hdr)
	hdr.add_child(UiKit.make_label("红警现场快建栏", 13, UiKit.COL_GOLD))
	_add_spacer(hdr)
	var close_sb := UiKit.make_button("收起", 11)
	close_sb.pressed.connect(func():
		sidebar_collapsed = true
		_rebuild())
	hdr.add_child(close_sb)

	# 快捷辅助条：侦察扫描 + 选中军团自动补兵
	var util_row := HBoxContainer.new()
	util_row.add_theme_constant_override("separation", 4)
	sidebar_host.add_child(util_row)
	var scout_btn := UiKit.make_button("📡侦察黑幕(1⚡)" if not scout_targeting else "📡点黑幕扫描...", 11)
	scout_btn.name = "RealtimeScoutBtn"
	scout_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scout_btn.add_theme_color_override("font_color", Color("#fde047") if scout_targeting else Color("#38bdf8"))
	scout_btn.tooltip_text = "消耗 1 点战略能量，点击大地图任意黑幕点呼叫侦察机立刻揭开 2 跳战争黑幕！"
	scout_btn.pressed.connect(func():
		scout_targeting = not scout_targeting
		if scout_targeting:
			placement_spec = {}
			if is_instance_valid(map_canvas):
				map_canvas.set_placement_mode({})
			_show_notice("📡 请左键点击黑幕中的任意方向呼叫侦察扫描（消耗 1 战略能量，右键取消）")
		_rebuild())
	util_row.add_child(scout_btn)

	if selected_actor_kind == "legion" and not selected_actor_id.is_empty():
		var ar_on := bool(s.get("rt_auto_reinforce", {}).get(selected_actor_id, false))
		var ar_btn := UiKit.make_button("🔁自动补兵:开" if ar_on else "🔁自动补兵:关", 11)
		ar_btn.name = "AutoReinforceBtn"
		ar_btn.add_theme_color_override("font_color", Color("#4ade80") if ar_on else Color("#94a3b8"))
		ar_btn.tooltip_text = "开启后，当前选中军团战损不满编时自动消耗军费补造主力坦克"
		ar_btn.pressed.connect(func():
			var nv := Warzone.toggle_auto_reinforce(selected_actor_id)
			_show_notice("已%s该军团自动补兵托管。" % ("开启" if nv else "关闭")))
		util_row.add_child(ar_btn)

	# 三页签切换：建筑 / 防塔 / 造兵
	var tabs := HBoxContainer.new()
	tabs.add_theme_constant_override("separation", 4)
	sidebar_host.add_child(tabs)
	for tspec in [
		{"id": "building", "label": "🏗 建筑"},
		{"id": "defense", "label": "🛡 防塔"},
		{"id": "unit", "label": "⚔ 造兵"}
	]:
		var tid := str(tspec.id)
		var tb := UiKit.make_button(str(tspec.label), 12)
		tb.name = "SidebarTab_%s" % tid
		tb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tb.add_theme_color_override("font_color", UiKit.COL_GOLD if sidebar_tab == tid else Color("#cbd8e6"))
		tb.pressed.connect(func():
			sidebar_tab = tid
			_rebuild())
		tabs.add_child(tb)

	# 当前选中落点提示
	var sel_is_ally := str(s.get("nodes", {}).get(selected_node, {}).get("owner", "")) == "ally"
	var target_nid := selected_node if sel_is_ally else "west_hq"
	var tip_lbl := UiKit.make_label(
		"点项→拍大地图（或⚡直建于 %s）" % WorldMap.node_name(target_nid),
		10, Color("#93c5fd")
	)
	sidebar_host.add_child(tip_lbl)

	# 列表滚动区
	var sc := ScrollContainer.new()
	sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	sidebar_host.add_child(sc)
	var list := VBoxContainer.new()
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list.add_theme_constant_override("separation", 5)
	sc.add_child(list)

	if sidebar_tab == "building":
		# 经济快捷项：采矿车 & 富矿区矿场（新手开局第一步！）
		_add_sidebar_build_row(list, "harvester", WorldMap.harvester_unit_id(country), false, ally_col,
			"采矿车", WorldMap.HARVESTER_COST, "军费 $%d · 提升实时跳钱速度" % WorldMap.HARVESTER_COST, target_nid)
		_add_sidebar_build_row(list, "mine_refinery", "NAREFN" if is_sov else "GAREFN", true, ally_col,
			"矿区矿场", Rules.mine_refinery_cost(), "军费 $%d · 拍在富矿区暴涨收入" % Rules.mine_refinery_cost(), target_nid)
		for fid: String in ["refinery", "barracks", "war_factory", "radar", "repair_bay", "shipyard", "tech_lab", "power_plant", "ore_purifier", "spy_clone"]:
			var fdef: Dictionary = WorldMap.facility(fid)
			var fbid := WorldMap.facility_rts_bid(country, fid)
			var fcost := RealtimeSim._facility_cost(fid)
			_add_sidebar_build_row(list, "facility", fid, true, ally_col,
				str(fdef.name), fcost, "军费 $%d · %s" % [fcost, str(fdef.get("category", "基地"))], target_nid, fbid)
	elif sidebar_tab == "defense":
		for ddef: Dictionary in WorldMap.defense_list(country):
			var dbid := str(ddef.id)
			var dcost := int(round(float(ddef.get("cost", 180)) * (1.0 - float(Rules.tech_mods().get("defense_cost_discount", 0.0)))))
			_add_sidebar_build_row(list, "defense", dbid, true, ally_col,
				str(ddef.name), dcost, "军费 $%d · %s" % [dcost, str(ddef.get("role", "防御"))], target_nid, dbid)
	else:
		# 批量倍率切换（×1 / ×3）
		var br := HBoxContainer.new()
		br.add_theme_constant_override("separation", 4)
		list.add_child(br)
		br.add_child(UiKit.make_label("出兵批量:", 11, Color("#cbd8e6")))
		for bn: int in [1, 3]:
			var bb := UiKit.make_button("×%d" % bn, 11)
			bb.add_theme_color_override("font_color", UiKit.COL_GOLD if sidebar_unit_batch == bn else Color("#93c5fd"))
			var cap_bn := bn
			bb.pressed.connect(func():
				sidebar_unit_batch = cap_bn
				_rebuild())
			br.add_child(bb)

		var u_list: Array = ["E2", "FLAKT", "HTNK", "HTK", "V3", "APOC", "ZEP"] if is_sov else ["E1", "GGI", "MTNK", "FV", "JUMPJET", "MGTK", "SREF"]
		for uid: String in u_list:
			var spec: Dictionary = WorldMap.recruit_spec(country, uid)
			if spec.is_empty():
				continue
			var ucost := int(spec.get("cost", 150)) * sidebar_unit_batch
			_add_sidebar_build_row(list, "unit", uid, false, ally_col,
				"%s ×%d" % [str(spec.get("name", uid)), sidebar_unit_batch],
				ucost, "军费 $%d · 出厂直赴前线" % ucost, target_nid, uid, sidebar_unit_batch)
		_add_sidebar_build_row(list, "mcv", "SMCV" if is_sov else "AMCV", false, Color("#fbbf24"),
			"机动基地车 MCV", WorldMap.MCV_COST, "军费 $%d · 前线展开新基地" % WorldMap.MCV_COST, target_nid, "SMCV" if is_sov else "AMCV")

	# 正在施工队列迷你摘要
	var bq: Array = s.get("rt_build_queue", [])
	if not bq.is_empty():
		var q_lbl := UiKit.make_label("正在施工：%d 项（见地图绿条）" % bq.size(), 11, Color("#4ade80"))
		sidebar_host.add_child(q_lbl)

func _add_sidebar_build_row(parent: VBoxContainer, kind: String, item_id: String, is_bldg: bool, col: Color, title: String, cost: int, sub: String, quick_node: String, preview_id: String = "", count: int = 1) -> void:
	var pid := preview_id if not preview_id.is_empty() else item_id
	var card := UiKit.make_panel(Color(0.06, 0.11, 0.17, 0.96), Color(0.24, 0.42, 0.60), 6, 1, 5)
	parent.add_child(card)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	card.add_child(row)

	var mv = UnitModelViewScript.new()
	mv.custom_minimum_size = Vector2(36, 36)
	mv.setup(pid, is_bldg, col, false, true)
	row.add_child(mv)

	var info := VBoxContainer.new()
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info.add_theme_constant_override("separation", 1)
	row.add_child(info)
	info.add_child(UiKit.make_label(title, 12, Color("#f1f5f9")))
	info.add_child(UiKit.make_label(sub, 10, Color("#93c5fd") if int(Warzone.state.get("funds", 0)) >= cost else Color("#f87171")))

	var btns := VBoxContainer.new()
	btns.add_theme_constant_override("separation", 2)
	row.add_child(btns)
	var place_btn := UiKit.make_button("拍地图", 10)
	place_btn.name = "SidebarPlace_%s_%s" % [kind, item_id]
	place_btn.add_theme_color_override("font_color", Color("#4ade80"))
	place_btn.pressed.connect(func():
		_enter_placement_mode(kind, item_id, title, count))
	btns.add_child(place_btn)

	var lid := selected_actor_id if selected_actor_kind == "legion" else ""
	var qchk := Warzone.can_queue_realtime_build(kind, quick_node, item_id, count, lid)
	var q_btn := UiKit.make_button("⚡就地", 10)
	q_btn.name = "SidebarQuick_%s_%s" % [kind, item_id]
	q_btn.disabled = not bool(qchk.get("ok", false))
	q_btn.tooltip_text = "直接消耗军费 $%d 在「%s」施工" % [cost, WorldMap.node_name(quick_node)] if bool(qchk.get("ok", false)) else str(qchk.get("reason", "暂不可建"))
	q_btn.pressed.connect(func():
		var res := Warzone.queue_realtime_build(kind, quick_node, item_id, count, lid)
		if bool(res.get("ok", false)):
			_show_notice("⚒ 已在 %s 开始施工「%s」！" % [WorldMap.node_name(quick_node), title])
		else:
			_show_notice(Warzone.error, true))
	btns.add_child(q_btn)

func _build_boon_modal(s: Dictionary) -> void:
	var pending: Dictionary = s.get("rt_pending_boon", {})
	if pending.is_empty():
		return
	var vb := _make_centered_modal(780, 380, Color("#fbbf24"))
	vb.name = "RealtimeBoonModal"
	var head := UiKit.make_label("★ 战地空投补给 · 攻克「%s」（已自动暂停）" % str(pending.get("node_name", "")), 18, UiKit.COL_GOLD)
	head.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vb.add_child(head)
	var sub := UiKit.make_label("请任选 1 项免费战地强化或即时空投增援，选后自动继续时间流逝：", 13, Color("#cbd8e6"))
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vb.add_child(sub)

	var cards := HBoxContainer.new()
	cards.size_flags_vertical = Control.SIZE_EXPAND_FILL
	cards.add_theme_constant_override("separation", 14)
	vb.add_child(cards)

	var choices: Array = pending.get("choices", [])
	for i in choices.size():
		var c: Dictionary = choices[i]
		var accent := Color(str(c.get("color", "#38bdf8")))
		var cp := UiKit.make_panel(Color(0.05, 0.10, 0.16, 0.98), accent, 10, 2, 12)
		cp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		cp.size_flags_vertical = Control.SIZE_EXPAND_FILL
		cards.add_child(cp)

		var cv := VBoxContainer.new()
		cv.add_theme_constant_override("separation", 8)
		cp.add_child(cv)
		cv.add_child(UiKit.make_label("【%s】" % str(c.get("tag", "战地强化")), 12, accent))
		cv.add_child(UiKit.make_label(str(c.get("title", "")), 16, Color("#f8fafc")))
		var d_lbl := _wrap_label(str(c.get("desc", "")), 13, Color("#cbd8e6"))
		d_lbl.size_flags_vertical = Control.SIZE_EXPAND_FILL
		cv.add_child(d_lbl)

		var pick_btn := UiKit.make_button("免费领取此强化", 13)
		pick_btn.name = "BoonChoiceBtn_%d" % i
		pick_btn.add_theme_color_override("font_color", accent)
		var cap_idx := i
		pick_btn.pressed.connect(func():
			var res := Warzone.pick_realtime_boon(cap_idx)
			if bool(res.get("ok", false)):
				_show_notice("★ %s" % str(res.get("message", "已领取战地奖励！")))
			else:
				_show_notice(Warzone.error, true))
		cv.add_child(pick_btn)
