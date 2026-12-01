extends Control
## 《铁潮：无缝大世界》V8 主控场景（挂于 scenes/warzone.tscn）
## 核心体验：
## - 2.5D 斜视角全息科技沙盘 + 方案 A 立体流光行军 + 真实红警 Cameo 小图标（告别“2群”文字块）
## - 取消遮屏烟雾！滚轮放大直接光学放平切入真实红警原地图，退回无缝拉远回到沙盘
## - 热驻留原地图池（最多保留 3 个活跃战区实例）：再次进入零重加载、零重新建造，建筑与施工进度 100% 原封不动瞬时恢复
## - 大世界与右侧交互式 4×3 战区小地图双端支持「✂ 部队分流」，配合空降 MCV、黑幕敌袭预警、战略科技树与军工改造局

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

const BATTLE_SCENE_PATH := "res://scenes/battle.tscn"
const MAX_HOT_SECTORS := 3

var state: Dictionary = {}
var selected_sector_id: String = "s_0_2"
var selected_army_id: String = "army_1"
var start_country: String = WorldGrid.FACTION_ALLIED

var macro_layer: CanvasLayer
var macro_root: Control
var world_canvas
var top_bar_host: HBoxContainer
var warning_banner: PanelContainer
var warning_btn: Button
var side_panel: PanelContainer
var side_host: VBoxContainer
var sector_minimap
var notice_bar: PanelContainer
var notice_label: Label
var advisor_bar: PanelContainer
var advisor_btn: Button
var modal_layer: Control
var sector_host: Node2D

var _active_battle_node: Node = null
var _active_sector_id: String = ""
var _hot_sectors: Dictionary = {}            # sector_id -> BattleScreen（热驻留，不重载建造！）
var _hot_sector_order: Array[String] = []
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
var _split_counts: Dictionary = {}           # uid -> 要分流拆出的数量

var _turn_lbl: Label = null
var _funds_lbl: Label = null
var _energy_lbl: Label = null
var _lib_lbl: Label = null
var _notice_timer: float = 0.0

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	Music.set_context("camp")
	set_anchors_preset(Control.PRESET_FULL_RECT)

	ResourceLoader.load_threaded_request(BATTLE_SCENE_PATH)
	_seed_shared_media_warmup()

	_build_shell()

	state = WorldState.load_state()
	if not state.is_empty():
		selected_sector_id = WorldGrid.home_sector_id()
		if not (state.get("armies", []) as Array).is_empty():
			selected_army_id = str(state.armies[0].id)
		world_canvas.focus_sector(selected_sector_id, 0.90)
		_enqueue_sector_and_neighbors_preload(selected_sector_id)
	_rebuild_ui()

func _exit_tree() -> void:
	_clear_all_hot_sectors()
	SectorRuntime.clear_active()
	if not state.is_empty():
		WorldState.save_state(state)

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

	# 左侧 76% 满高无底栏斜视角全息科技沙盘
	world_canvas = WorldCanvasScript.new()
	world_canvas.name = "GrandWorldCanvas"
	world_canvas.set_anchors_preset(Control.PRESET_FULL_RECT)
	world_canvas.offset_right = -376
	world_canvas.sector_selected.connect(_on_sector_selected)
	world_canvas.army_selected.connect(_on_army_selected)
	world_canvas.army_march_ordered.connect(_on_army_march_ordered)
	world_canvas.preload_sector_requested.connect(_enqueue_sector_preload)
	world_canvas.enter_sector_requested.connect(enter_sector)
	world_canvas.scout_sector_clicked.connect(_on_scout_clicked)
	macro_root.add_child(world_canvas)

	# 左侧顶部清爽单行回合制 HUD
	var top_panel := UiKit.make_panel(Color(0.035, 0.075, 0.13, 0.95), Color("#38bdf8"), 8, 1, 8)
	top_panel.name = "GrandTopHUD"
	top_panel.set_anchors_preset(Control.PRESET_TOP_WIDE)
	top_panel.offset_left = 14
	top_panel.offset_right = -390
	top_panel.offset_top = 10
	top_panel.offset_bottom = 54
	macro_root.add_child(top_panel)
	top_bar_host = HBoxContainer.new()
	top_bar_host.add_theme_constant_override("separation", 8)
	top_panel.add_child(top_bar_host)

	# 顶部黑幕敌袭雷达预警横幅（仅预警时弹出，点击一键聚焦）
	warning_banner = UiKit.make_panel(Color(0.36, 0.05, 0.07, 0.95), Color("#f87171"), 6, 2, 4)
	warning_banner.name = "GrandWarningBanner"
	warning_banner.set_anchors_preset(Control.PRESET_TOP_WIDE)
	warning_banner.offset_left = 120
	warning_banner.offset_right = -496
	warning_banner.offset_top = 60
	warning_banner.offset_bottom = 92
	warning_banner.hide()
	macro_root.add_child(warning_banner)
	warning_btn = UiKit.make_button("", 12)
	warning_btn.name = "GrandWarningJumpBtn"
	warning_btn.add_theme_color_override("font_color", Color("#fee2e2"))
	warning_btn.pressed.connect(_on_warning_banner_clicked)
	warning_banner.add_child(warning_btn)

	# 顶部轻提示 Toast
	notice_bar = UiKit.make_panel(Color(0.04, 0.10, 0.17, 0.94), UiKit.COL_GOLD, 6, 1, 6)
	notice_bar.set_anchors_preset(Control.PRESET_TOP_WIDE)
	notice_bar.offset_left = 140
	notice_bar.offset_right = -516
	notice_bar.offset_top = 98
	notice_bar.offset_bottom = 126
	notice_bar.hide()
	macro_root.add_child(notice_bar)
	notice_label = UiKit.make_label("", 12, UiKit.COL_GOLD)
	notice_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	notice_bar.add_child(notice_label)

	# 左下角「🎖 副官一键指挥建议 + Tab 切可动编队」极简引导胶囊（不遮沙盘，3 秒上手！）
	advisor_bar = UiKit.make_panel(Color(0.035, 0.09, 0.16, 0.94), Color("#38bdf8"), 10, 1, 6)
	advisor_bar.name = "GrandAdvisorBar"
	advisor_bar.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	advisor_bar.offset_left = 14
	advisor_bar.offset_right = 630
	advisor_bar.offset_top = -54
	advisor_bar.offset_bottom = -12
	advisor_bar.hide()
	macro_root.add_child(advisor_bar)
	var adv_hb := HBoxContainer.new()
	adv_hb.add_theme_constant_override("separation", 8)
	advisor_bar.add_child(adv_hb)
	advisor_btn = UiKit.make_button("", 12)
	advisor_btn.name = "GrandAdvisorBtn"
	advisor_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	advisor_btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
	advisor_btn.pressed.connect(_on_advisor_clicked)
	adv_hb.add_child(advisor_btn)
	var tab_btn := UiKit.make_button("⏭ 下支编队 (Tab)", 11)
	tab_btn.name = "GrandNextArmyBtn"
	tab_btn.add_theme_color_override("font_color", Color("#7dd3fc"))
	tab_btn.pressed.connect(_focus_next_ready_army)
	adv_hb.add_child(tab_btn)

	# 右侧 368px 经典红警科技战情仪（4×3 交互式小地图 + 部队分流 + 空降 MCV + 战略指令 + 结束回合）
	side_panel = UiKit.make_panel(Color(0.038, 0.078, 0.135, 0.97), Color("#38bdf8"), 10, 2, 10)
	side_panel.name = "GrandSidePanel"
	side_panel.set_anchors_preset(Control.PRESET_RIGHT_WIDE)
	side_panel.offset_left = -372
	side_panel.offset_right = -10
	side_panel.offset_top = 10
	side_panel.offset_bottom = -10
	side_panel.hide()
	macro_root.add_child(side_panel)

	var side_sc := ScrollContainer.new()
	side_sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	side_sc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	side_sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	side_panel.add_child(side_sc)

	side_host = VBoxContainer.new()
	side_host.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	side_host.add_theme_constant_override("separation", 8)
	side_sc.add_child(side_host)

	# 中央模态层（开局 / 3选1空投 / 科技树 / 军工改造局 / 胜负结算）
	modal_layer = Control.new()
	modal_layer.set_anchors_preset(Control.PRESET_FULL_RECT)
	modal_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	macro_root.add_child(modal_layer)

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

	_poll_threaded_preloads()

	if not _in_sector and not _map_data_warm_queue.is_empty():
		var next_mid: String = _map_data_warm_queue.pop_front()
		NativeMaps.data(next_mid)

	if not _in_sector and not _transitioning and not state.is_empty():
		if WorldState.tick_visual_fx(state, delta) and is_instance_valid(world_canvas):
			world_canvas.queue_redraw()

func _unhandled_input(event: InputEvent) -> void:
	if _in_sector or _transitioning or not (event is InputEventKey):
		return
	var ke := event as InputEventKey
	if not ke.pressed or ke.echo:
		return
	if ke.keycode == KEY_ESCAPE:
		if _show_tech_modal or _show_armory_modal:
			_show_tech_modal = false
			_show_armory_modal = false
			_rebuild_ui()
			get_viewport().set_input_as_handled()
			return
		if world_canvas.scout_mode or world_canvas.split_target_mode:
			world_canvas.scout_mode = false
			world_canvas.split_target_mode = false
			world_canvas.queue_redraw()
			_show_notice("已取消当前瞄准模式。")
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
	match ke.keycode:
		KEY_TAB:
			_focus_next_ready_army()
			get_viewport().set_input_as_handled()
		KEY_E:
			enter_sector(selected_sector_id)
			get_viewport().set_input_as_handled()
		KEY_F:
			world_canvas.focus_sector(selected_sector_id, 0.96)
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
		"res://assets/maps/yr/%s_terrain.png" % map_id,
		"res://assets/maps/yr/%s_bridge_ground.png" % map_id,
		"res://assets/maps/yr/%s_bridge_atlas.png" % map_id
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
	while _preloaded_map_order.size() > 8:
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
			if node.get_parent() == sector_host:
				sector_host.remove_child(node)
			node.queue_free()
	_hot_sectors.clear()
	_hot_sector_order.clear()
	_active_battle_node = null
	_active_sector_id = ""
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
			if ev_node.get_parent() == sector_host:
				sector_host.remove_child(ev_node)
			ev_node.queue_free()
	if is_instance_valid(world_canvas):
		world_canvas.hot_sector_ids.clear()
		for hsid in _hot_sectors.keys():
			world_canvas.hot_sector_ids[hsid] = true

## 无烟雾光学直推缩放过渡（采用真实墙钟驱动，绝不受暂停/倍速影响！）
func _play_optical_dive(zoom_in: bool, sector_id: String) -> void:
	if DisplayServer.get_name() == "headless":
		return
	var dur_us := 150000 if zoom_in else 130000
	var start_us := Time.get_ticks_usec()
	var z0 := float(world_canvas.cam_zoom)
	var z1 := minf(WorldCanvasScript.MAX_ZOOM + 0.35, z0 * 1.42) if zoom_in else 0.94
	if zoom_in:
		world_canvas.focus_sector(sector_id, z0)
	while true:
		var elapsed := Time.get_ticks_usec() - start_us
		var t := clampf(float(elapsed) / float(dur_us), 0.0, 1.0)
		var eased := t * t * (3.0 - 2.0 * t)
		if zoom_in:
			world_canvas.cam_zoom = lerpf(z0, z1, eased)
			macro_root.modulate.a = 1.0 - eased
		else:
			world_canvas.cam_zoom = lerpf(z0, z1, eased)
			macro_root.modulate.a = eased
		world_canvas.queue_redraw()
		if t >= 1.0:
			break
		await get_tree().process_frame

func enter_sector(sector_id: String) -> void:
	if _transitioning or _in_sector or state.is_empty():
		return
	var sec: Dictionary = state.get("sectors", {}).get(sector_id, {})
	if sec.is_empty() or not bool(sec.get("explored", false)):
		_show_notice("该战区仍处于未侦察纯黑幕中！请先派部队跨界探索或使用「📡 卫星扫图」。", true)
		return

	_transitioning = true
	selected_sector_id = sector_id
	_enqueue_sector_preload(sector_id)

	# 1) 零烟雾！直接镜头光学俯冲直推放大（0.15s，无头自动跳过）
	await _play_optical_dive(true, sector_id)

	var t0_us := Time.get_ticks_usec()
	_poll_threaded_preloads()
	macro_root.visible = false
	macro_root.modulate.a = 1.0
	macro_layer.visible = false
	_in_sector = true
	_active_sector_id = sector_id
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
		_touch_hot_sector(sector_id, _active_battle_node)
		await get_tree().process_frame
		await get_tree().process_frame

	_last_enter_load_ms = float(Time.get_ticks_usec() - t0_us) / 1000.0
	_transitioning = false

func _on_sector_exited(sector_id: String, snapshot: Dictionary) -> void:
	if _transitioning or not _in_sector:
		return
	_transitioning = true
	get_tree().paused = false
	BattleClock.leave_battle()
	Ra2Sfx.stop_all()

	# 1) 热驻留挂起当前战区（绝不销毁重来，彻底解决“原地图不要再加载一次建造”！）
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
	var res := WorldState.apply_sector_exit_snapshot(state, sector_id, snapshot)
	_in_sector = false
	_active_sector_id = ""
	macro_layer.visible = true
	macro_root.visible = true
	macro_root.modulate.a = 0.0 if DisplayServer.get_name() != "headless" else 1.0
	Music.set_context("camp")

	world_canvas.focus_sector(sector_id, 1.32 if DisplayServer.get_name() != "headless" else 0.94)
	_enqueue_sector_and_neighbors_preload(sector_id)
	_rebuild_ui()

	# 3) 零烟雾！直接镜头光学拉远无缝回到斜视角科技沙盘！
	await _play_optical_dive(false, sector_id)
	macro_root.modulate.a = 1.0

	if bool(res.get("ok", false)):
		_show_notice("🔥 原地图已热驻留（下次秒进不重载） · " + str(res.get("summary", "")), false, 6.0)
	_transitioning = false

## ==================== 交互与部队分流响应 ====================

func _on_sector_selected(sid: String) -> void:
	selected_sector_id = sid
	_split_counts.clear()
	if bool(state.get("sectors", {}).get(sid, {}).get("explored", false)):
		_enqueue_sector_preload(sid)
	_rebuild_side_panel()

func _on_army_selected(aid: String) -> void:
	selected_army_id = aid
	_split_counts.clear()
	var a := WorldState.find_army(state, aid)
	if not a.is_empty():
		selected_sector_id = str(a.get("sector_id", selected_sector_id))
	_rebuild_side_panel()

func _on_army_march_ordered(aid: String, target_sid: String) -> void:
	var a0 := WorldState.find_army(state, aid)
	var from_sid := str(a0.get("sector_id", selected_sector_id))
	var res := WorldState.move_army_to_sector(state, aid, target_sid)
	if bool(res.get("ok", false)):
		var arrived := str(res.get("arrived_sector", target_sid))
		selected_sector_id = arrived
		# 播方案 A 霓虹青蓝立体弧形流光拖尾！
		world_canvas.play_move_trail(from_sid, arrived, Color("#38bdf8"), false)
		_enqueue_sector_and_neighbors_preload(arrived)
		var rev: Array = res.get("revealed", [])
		if not rev.is_empty():
			_show_notice("⚡ 流光推进至「%s」并撕开黑幕！滚轮直推放大进入原地图！" % WorldGrid.sector_name(arrived))
		elif bool(res.get("contested", false)):
			_show_notice("⚔ 编队已流光抵近敌占区「%s」，滚轮直推开战！" % WorldGrid.sector_name(arrived))
		else:
			_show_notice("⚡ 编队已流光移至「%s」（耗 %d 移动格）。" % [WorldGrid.sector_name(arrived), int(res.get("steps", 1))])
		_rebuild_ui()
	else:
		_show_notice(str(res.get("reason", "无法移动")), true)

func _on_minimap_ally_cell_clicked(gx: int, gy: int, kind: String) -> void:
	var local := WorldState.armies_in_sector(state, selected_sector_id)
	if local.is_empty():
		_show_notice("当前战区无驻守机动编队可分流。")
		return
	selected_army_id = str(local[0].id)
	# 自动预选该格子同类兵种的一半准备分流！
	_split_counts.clear()
	var breakdown := WorldState.sector_unit_breakdown(state, selected_sector_id)
	for row: Dictionary in breakdown:
		var uid := str(row.id)
		var cnt := int(row.count)
		if kind.is_empty() or str(row.kind) == kind:
			if cnt >= 2:
				_split_counts[uid] = maxi(1, cnt / 2)
			elif cnt == 1 and breakdown.size() > 1:
				_split_counts[uid] = 1
	_show_notice("✂ 已在小地图选中 (%d,%d) 格单位图标，可调右侧数量后点「分流」双路流光出击！" % [gx, gy])
	_rebuild_side_panel()

func _do_split_army(half_only: bool, target_sid: String = "") -> void:
	var local := WorldState.armies_in_sector(state, selected_sector_id)
	if local.is_empty():
		_show_notice("当前战区没有可分流的机动编队。", true)
		return
	var aid := selected_army_id
	if WorldState.find_army(state, aid).is_empty() or str(WorldState.find_army(state, aid).get("sector_id", "")) != selected_sector_id:
		aid = str(local[0].id)
	var spec: Dictionary = {} if half_only else _split_counts
	var res := WorldState.split_army(state, aid, spec, target_sid)
	if bool(res.get("ok", false)):
		selected_army_id = str(res.get("new_army_id", aid))
		_split_counts.clear()
		if not target_sid.is_empty():
			var mv: Dictionary = res.get("moved", {})
			var arr := str(mv.get("arrived_sector", target_sid))
			selected_sector_id = arr
			world_canvas.play_move_trail(str(res.get("from_sector", "")), arr, Color("#fde047"), true)
			_show_notice("✂ 分流纵队（%d 单位）已沿暖金流光进驻「%s」！" % [int(res.get("split_count", 0)), WorldGrid.sector_name(arr)])
		else:
			world_canvas.split_target_mode = true
			_show_notice(str(res.get("message", "已分流！")) + " 现在可直接点击相邻战区射出分流流光（右键取消）！")
		_rebuild_ui()
	else:
		_show_notice(str(res.get("reason", "无法分流")), true)

func _on_scout_clicked(sid: String) -> void:
	var res := WorldState.scout_sector(state, sid)
	world_canvas.scout_mode = false
	if bool(res.get("ok", false)):
		selected_sector_id = sid
		world_canvas.play_sat_scan_fx(sid)
		_enqueue_sector_preload(sid)
		_show_notice(str(res.get("message", "")))
		_rebuild_ui()
	else:
		_show_notice(str(res.get("reason", "无法扫描")), true)
		world_canvas.queue_redraw()

func _on_end_turn_pressed() -> void:
	var res := WorldState.end_turn(state)
	if bool(res.get("ok", false)):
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

	top_bar_host.add_child(UiKit.make_label("铁潮 · 24战区全息沙盘", 14, UiKit.COL_GOLD))

	if not state.is_empty():
		_turn_lbl = UiKit.make_label("第 %d/%d 回合" % [int(state.get("turn", 1)), int(state.get("max_turns", WorldState.MAX_TURNS))], 13, Color("#e0f2fe"))
		_turn_lbl.name = "GrandTurnLabel"
		top_bar_host.add_child(_turn_lbl)

		_funds_lbl = UiKit.make_label("军费 $%d (+$%d/回)" % [int(state.get("funds", 0)), WorldState.turn_income(state)], 12, UiKit.COL_OK)
		_funds_lbl.name = "GrandFundsLabel"
		top_bar_host.add_child(_funds_lbl)

		_energy_lbl = UiKit.make_label("⚡ %d/%d" % [int(state.get("command_energy", 0)), int(state.get("command_energy_max", 4))], 12, Color("#38bdf8"))
		_energy_lbl.name = "GrandEnergyLabel"
		top_bar_host.add_child(_energy_lbl)

		var rinfo := WorldState.commander_rank_info(state)
		var rank_lbl := UiKit.make_label("🎖 %s" % str(rinfo.title), 12, Color(str(rinfo.color)))
		rank_lbl.name = "GrandRankLabel"
		rank_lbl.tooltip_text = "已解放 %d/24 战区 · 当前军衔加成：%s" % [int(rinfo.liberated), str(rinfo.bonus_desc)]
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
			_rebuild_ui())
		top_bar_host.add_child(arm_btn)

		var tech_btn := UiKit.make_button("科技树(%d/40)" % MetaProgress.warzone_techs.size(), 12)
		tech_btn.name = "GrandTechTreeBtn"
		tech_btn.add_theme_color_override("font_color", Color("#fde047"))
		tech_btn.pressed.connect(func():
			_show_tech_modal = true
			_show_armory_modal = false
			_rebuild_ui())
		top_bar_host.add_child(tech_btn)

	var sp := Control.new()
	sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top_bar_host.add_child(sp)

	if not state.is_empty():
		var ov := UiKit.make_button("全景", 12)
		ov.pressed.connect(func(): world_canvas.overview_all())
		top_bar_host.add_child(ov)

		var rst := UiKit.make_button("重开", 12)
		rst.pressed.connect(func():
			_clear_all_hot_sectors()
			WorldState.delete_save()
			state = {}
			_rebuild_ui())
		top_bar_host.add_child(rst)

	var back_menu := UiKit.make_button("主菜单", 12)
	back_menu.pressed.connect(func(): get_tree().change_scene_to_file("res://scenes/main.tscn"))
	top_bar_host.add_child(back_menu)

	_refresh_warning_banner()

	if state.is_empty():
		side_panel.hide()
		if is_instance_valid(advisor_bar):
			advisor_bar.hide()
		world_canvas.set_state({}, "", "")
		if _show_tech_modal:
			_build_tech_tree_modal()
		elif _show_armory_modal:
			_build_armory_modal()
		else:
			_build_start_modal()
		return

	world_canvas.set_state(state, selected_sector_id, selected_army_id)
	side_panel.show()
	_rebuild_side_panel()
	_refresh_advisor_bar()

	if _show_tech_modal:
		_build_tech_tree_modal()
	elif _show_armory_modal:
		_build_armory_modal()
	elif str(state.get("phase", "")) in ["victory", "defeat"]:
		_build_finish_modal()
	elif not (state.get("pending_boon", {}) as Dictionary).is_empty():
		_build_boon_modal()
	elif not (state.get("pending_event", {}) as Dictionary).is_empty():
		_build_field_event_modal()

func _refresh_advisor_bar() -> void:
	if not is_instance_valid(advisor_bar) or state.is_empty():
		return
	var hint := WorldState.advisor_hint(state)
	if hint.is_empty():
		advisor_bar.hide()
		return
	advisor_btn.text = str(hint.get("text", ""))
	advisor_btn.add_theme_color_override("font_color", Color(str(hint.get("color", "#38bdf8"))))
	advisor_bar.show()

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

## 右侧经典红警科技战情仪：4×3 交互式单位小地图 + 部队分流 + 空降 MCV + 战略指令 + 结束回合
func _rebuild_side_panel() -> void:
	if not is_instance_valid(side_host) or state.is_empty():
		return
	_clear(side_host)
	var sdef := WorldGrid.sector(selected_sector_id)
	var sec: Dictionary = state.get("sectors", {}).get(selected_sector_id, {})
	var explored := bool(sec.get("explored", false))
	var liberated := bool(sec.get("liberated", false))
	var owner := str(sec.get("owner", "enemy"))
	var is_hot := _hot_sectors.has(selected_sector_id)

	# 1) 战区抬头 + 热驻留/预载标签
	var title_txt := "未知黑幕战区" if not explored else "%s [%s]" % [str(sdef.name), WorldGrid.mode_badge(str(sdef.mode))]
	side_host.add_child(UiKit.make_label(title_txt, 16, UiKit.COL_GOLD if explored else Color("#94a3b8")))
	if explored:
		var st_str := "★ 已解放" if (liberated and owner == "ally") else ("⚔ 激战中" if owner == "contested" else "敌方盘踞")
		var hot_str := " · 🔥 热驻留(秒进不重载)" if is_hot else (" · ⚡ 已后台预载" if _preloaded_sectors.has(selected_sector_id) else "")
		side_host.add_child(UiKit.make_label(st_str + hot_str, 11, Color("#4ade80") if (liberated or is_hot) else Color("#fbbf24")))

	# 2) 交互式 4×3 战区单位小地图（支持直接点击格子内单位图标触发分流！）
	side_host.add_child(UiKit.make_label("4×3 交互式单位小地图（点己方图标格可直接分流）", 11, Color("#93c5fd")))
	sector_minimap = MiniMapScript.new()
	sector_minimap.name = "GrandSectorMiniMap"
	sector_minimap.setup(world_canvas, state, selected_sector_id)
	sector_minimap.ally_cell_clicked.connect(_on_minimap_ally_cell_clicked)
	side_host.add_child(sector_minimap)

	# 3) 「✂ 部队分流」交互面板（大世界与小地图同步！）
	var breakdown := WorldState.sector_unit_breakdown(state, selected_sector_id)
	var total_local := 0
	for br: Dictionary in breakdown:
		total_local += int(br.count)
	var split_box := UiKit.make_panel(Color(0.05, 0.11, 0.19, 0.96), Color("#fde047") if total_local >= 2 else Color("#243b55"), 8, 1, 8)
	split_box.name = "GrandSplitPanel"
	side_host.add_child(split_box)
	var svb := VBoxContainer.new()
	svb.add_theme_constant_override("separation", 5)
	split_box.add_child(svb)
	svb.add_child(UiKit.make_label("✂ 部队分流（当前驻军 %d 单位 · 大小地图互通）" % total_local, 12, Color("#fde047")))

	if total_local >= 2:
		for br: Dictionary in breakdown:
			var uid := str(br.id)
			var cnt := int(br.count)
			var cur_sp := clampi(int(_split_counts.get(uid, 0)), 0, cnt)
			var row := HBoxContainer.new()
			row.add_theme_constant_override("separation", 6)
			svb.add_child(row)
			var ctex: Texture2D = world_canvas.cameo_for(uid)
			if ctex != null:
				var tr := TextureRect.new()
				tr.texture = ctex
				tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
				tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
				tr.custom_minimum_size = Vector2(30, 22)
				row.add_child(tr)
			var ul := UiKit.make_label("%s ×%d" % [LegacyMap.unit_name(uid), cnt], 11, Color("#e2e8f0"))
			ul.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			row.add_child(ul)
			var mb := UiKit.make_button("-", 11)
			mb.custom_minimum_size = Vector2(26, 24)
			var cap_u := uid
			var cap_c := cnt
			mb.pressed.connect(func():
				_split_counts[cap_u] = maxi(0, int(_split_counts.get(cap_u, 0)) - 1)
				_rebuild_side_panel())
			row.add_child(mb)
			row.add_child(UiKit.make_label("分%d" % cur_sp, 11, Color("#fde047") if cur_sp > 0 else Color("#64748b")))
			var pb := UiKit.make_button("+", 11)
			pb.custom_minimum_size = Vector2(26, 24)
			pb.pressed.connect(func():
				_split_counts[cap_u] = mini(cap_c, int(_split_counts.get(cap_u, 0)) + 1)
				_rebuild_side_panel())
			row.add_child(pb)

		var act_row := HBoxContainer.new()
		act_row.add_theme_constant_override("separation", 6)
		svb.add_child(act_row)
		var half_btn := UiKit.make_button("✂ 一键对半分流", 11)
		half_btn.name = "GrandSplitHalfBtn"
		half_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		half_btn.add_theme_color_override("font_color", Color("#7dd3fc"))
		half_btn.pressed.connect(func(): _do_split_army(true))
		act_row.add_child(half_btn)

		var chosen_sum := 0
		for v in _split_counts.values():
			chosen_sum += int(v)
		var go_split := UiKit.make_button("✂ 拆出%d单位流光出击" % chosen_sum if chosen_sum > 0 else "✂ 按选定数量分流", 11)
		go_split.name = "GrandSplitCustomBtn"
		go_split.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		go_split.disabled = chosen_sum <= 0 or chosen_sum >= total_local
		go_split.add_theme_color_override("font_color", Color("#fde047") if not go_split.disabled else Color("#64748b"))
		go_split.pressed.connect(func(): _do_split_army(false))
		act_row.add_child(go_split)
	else:
		svb.add_child(UiKit.make_label("需有 ≥2 个机动单位在此战区方可拆分两路。", 11, Color("#64748b")))

	# 4) 敌军 AI 态势与黑幕雷达预警卡
	var warns: Array = state.get("enemy_warnings", [])
	var ai_txt := str(sec.get("ai_behavior_label", ""))
	if not warns.is_empty() or (explored and not liberated and not ai_txt.is_empty()):
		var wb := UiKit.make_panel(Color(0.20, 0.04, 0.06, 0.94), Color("#f87171"), 8, 1, 8)
		side_host.add_child(wb)
		var wvb := VBoxContainer.new()
		wvb.add_theme_constant_override("separation", 3)
		wb.add_child(wvb)
		wvb.add_child(UiKit.make_label("🚨 敌军 AI 行为与黑幕预警", 12, Color("#fecaca")))
		for w: Dictionary in warns:
			var wn := WorldGrid.sector_name(str(w.get("target_sector", "")))
			var wl := "• [%s] %s敌军下回合突袭「%s」" % ["黑幕预警" if bool(w.get("from_shroud", false)) else "前沿", str(w.get("dir_label", "")), wn]
			if str(w.get("stage", "")) == "engaging":
				wl = "• [🔥激战] 敌军已杀入「%s」！" % wn
			var lbl := UiKit.make_label(wl, 11, Color("#fca5a5"))
			lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			wvb.add_child(lbl)
		if explored and not liberated and not ai_txt.is_empty():
			wvb.add_child(UiKit.make_label("• 当前选区敌AI：%s" % ai_txt, 11, Color("#fde68a")))

	# 5) 核心明码资源大按钮组
	var enter_btn := UiKit.make_button("🔍 放平直入原地图 (零重载)" if is_hot else ("🔍 放平直入原地图" if explored else "🔒 黑幕未侦察"), 13)
	enter_btn.name = "GrandEnterSectorBtn"
	enter_btn.custom_minimum_size = Vector2(0, 40)
	enter_btn.disabled = not explored
	enter_btn.add_theme_color_override("font_color", Color("#4ade80") if explored else Color("#64748b"))
	enter_btn.pressed.connect(func(): enter_sector(selected_sector_id))
	side_host.add_child(enter_btn)

	var mcv_chk := WorldState.can_airdrop_mcv(state, selected_sector_id)
	var mcv_cost := WorldState.airdrop_mcv_cost()
	var mcv_btn := UiKit.make_button("✈ 空降MCV 基地车 (军费 $%d)" % mcv_cost, 12)
	mcv_btn.name = "GrandAirdropMcvBtn"
	mcv_btn.custom_minimum_size = Vector2(0, 36)
	mcv_btn.disabled = not bool(mcv_chk.get("ok", false))
	mcv_btn.add_theme_color_override("font_color", Color("#fde047") if not mcv_btn.disabled else Color("#64748b"))
	mcv_btn.tooltip_text = str(mcv_chk.get("reason", "向己方/争夺底盘空降 1 辆 MCV，放大进图直接落地展开！"))
	mcv_btn.pressed.connect(func():
		var r := WorldState.airdrop_mcv_to_sector(state, selected_sector_id)
		if bool(r.get("ok", false)):
			_show_notice(str(r.get("message", "")))
			_rebuild_ui()
		else:
			_show_notice(str(r.get("reason", "")), true))
	side_host.add_child(mcv_btn)

	var pow_row := HBoxContainer.new()
	pow_row.add_theme_constant_override("separation", 6)
	side_host.add_child(pow_row)

	var scout_btn := UiKit.make_button("📡 卫星扫图 (%d⚡)" % WorldState.SCOUT_ENERGY_COST, 12)
	scout_btn.name = "GrandScoutBtn"
	scout_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scout_btn.add_theme_color_override("font_color", Color("#fde047") if world_canvas.scout_mode else Color("#38bdf8"))
	scout_btn.pressed.connect(func():
		if not explored:
			_on_scout_clicked(selected_sector_id)
		else:
			world_canvas.scout_mode = not world_canvas.scout_mode
			if world_canvas.scout_mode:
				_show_notice("📡 请点击任意漆黑黑幕战区进行卫星扫描（耗 %d⚡，右键取消）" % WorldState.SCOUT_ENERGY_COST)
			world_canvas.queue_redraw())
	pow_row.add_child(scout_btn)

	var orb_btn := UiKit.make_button("☄ 轨道轰炸 (%d⚡)" % WorldState.ORBITAL_ENERGY_COST, 12)
	orb_btn.name = "GrandOrbitalBtn"
	orb_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	orb_btn.disabled = (not explored) or liberated or int(state.get("command_energy", 0)) < WorldState.ORBITAL_ENERGY_COST
	orb_btn.add_theme_color_override("font_color", Color("#f87171") if not orb_btn.disabled else Color("#64748b"))
	orb_btn.pressed.connect(func():
		var r := WorldState.orbital_strike_sector(state, selected_sector_id)
		if bool(r.get("ok", false)):
			world_canvas.play_orbital_strike_fx(selected_sector_id)
			_show_notice(str(r.get("message", "")))
			_rebuild_ui()
		else:
			_show_notice(str(r.get("reason", "")), true))
	pow_row.add_child(orb_btn)

	if not selected_army_id.is_empty():
		var reinf_btn := UiKit.make_button("+ 快速增援 3 坦 (军费 $%d)" % WorldState.REINFORCE_COST, 12)
		reinf_btn.name = "GrandQuickReinforceBtn"
		reinf_btn.add_theme_color_override("font_color", Color("#38bdf8"))
		reinf_btn.pressed.connect(func():
			var r := WorldState.quick_reinforce_army(state, selected_army_id)
			if bool(r.get("ok", false)):
				_show_notice(str(r.get("message", "")))
				_rebuild_ui()
			else:
				_show_notice(str(r.get("reason", "")), true))
		side_host.add_child(reinf_btn)

	side_host.add_child(UiKit.divider())

	# 6) 侧栏最底：超大醒目「▶ 结束第 X 回合」按钮
	var end_btn := UiKit.make_button("▶ 结束第 %d 回合 (+$%d)" % [int(state.get("turn", 1)), WorldState.turn_income(state)], 15)
	end_btn.name = "GrandEndTurnBtn"
	end_btn.custom_minimum_size = Vector2(0, 48)
	end_btn.add_theme_color_override("font_color", Color("#4ade80"))
	end_btn.disabled = str(state.get("phase", "")) != "active" or not (state.get("pending_boon", {}) as Dictionary).is_empty() or not (state.get("pending_event", {}) as Dictionary).is_empty()
	end_btn.pressed.connect(_on_end_turn_pressed)
	side_host.add_child(end_btn)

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
	var vb := _make_modal(690, 420, UiKit.COL_GOLD)
	vb.name = "GrandStartModal"
	var h := UiKit.make_label("《铁潮：24 战区斜视角全息科技沙盘》", 22, UiKit.COL_GOLD)
	h.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vb.add_child(h)
	var desc := UiKit.make_label(
		"• 2.5D 斜视角全息科技沙盘 + 24 张原版红警 1v1 与多人实景地图，零烟雾直推放大直接进入原地图！\n• 热驻留原地图引擎：退回沙盘不销毁战区，二次进入零重加载、零重新建造，一切原封不动！\n• 大小地图全面展示红警真实单位/建筑小图标，支持「✂ 部队分流」双路流光出击与场外空降 MCV！\n• 回合制轻松指挥，内置黑幕敌袭预警、敌军 AI 进攻与战局外「战略科技树 / 军工改造局」！",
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

	var go_btn := UiKit.make_button("▶ 开启全息科技沙盘征战", 16)
	go_btn.name = "GrandStartBtn"
	go_btn.add_theme_color_override("font_color", Color("#4ade80"))
	go_btn.pressed.connect(func():
		state = WorldState.create_new(start_country)
		WorldState.save_state(state)
		selected_sector_id = WorldGrid.home_sector_id()
		selected_army_id = str(state.armies[0].id)
		world_canvas.focus_sector(selected_sector_id, 0.90)
		_enqueue_sector_and_neighbors_preload(selected_sector_id)
		_rebuild_ui()
		_show_notice("★ 第 1 回合开战！拖拽兵种小图标射出流光推进，或在右侧小地图点单位分流双路夹击！", false, 6.0))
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
	var h := UiKit.make_label("🏆 24 战区全息大世界全面大捷！" if win else "战局结束 · 未能在回合内攻克总司令部", 20, Color("#4ade80") if win else Color("#f87171"))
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
	menu.pressed.connect(func(): get_tree().change_scene_to_file("res://scenes/main.tscn"))
	vb.add_child(menu)
