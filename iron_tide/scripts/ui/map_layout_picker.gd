class_name MapLayoutPicker
extends OptionButton
## 按地图支持人数分类的多级子菜单地图选择器。
## 继承自 OptionButton，保留全部地图的线性索引、selected/select/item_selected 接口，
## 并在玩家交互展开时弹出「人数分组 → 地图列表」两级子菜单。

const SkirmishMaps = preload("res://scripts/world/skirmish_maps.gd")

var _map_ids: Array[String] = []
var _map_names: Array[String] = []
var _category_menu: PopupMenu
var _group_rows: Array[Dictionary] = []
var _submenus_by_players: Dictionary = {}
var _item_index_by_map_index: Dictionary = {}
var _last_popup_hide_ms: int = -1000
var _redirecting_native_popup: bool = false

func _init() -> void:
	add_theme_font_size_override("font_size", 15)

func setup_maps(ids: Array, names: Array, default_index: int = 0) -> void:
	clear()
	_map_ids.clear()
	_map_names.clear()
	var count := mini(ids.size(), names.size())
	for i in count:
		var map_id := str(ids[i])
		var map_name := str(names[i])
		_map_ids.append(map_id)
		_map_names.append(map_name)
		add_item(map_name, i)
		var desc := str(SkirmishMaps.MAPS.get(map_id, {}).get("desc", ""))
		if not desc.is_empty():
			get_popup().set_item_tooltip(i, desc)
	if count > 0:
		select(clampi(default_index, 0, count - 1))
	_rebuild_category_menu()
	_update_button_tooltip()

func _ready() -> void:
	var native_popup := get_popup()
	if not native_popup.about_to_popup.is_connected(_on_native_popup_about_to_popup):
		native_popup.about_to_popup.connect(_on_native_popup_about_to_popup)
	if not item_selected.is_connected(_on_self_item_selected):
		item_selected.connect(_on_self_item_selected)
	if _category_menu == null and item_count > 0:
		_rebuild_category_menu()
	_update_button_tooltip()

func get_category_menu() -> PopupMenu:
	if _category_menu == null:
		_rebuild_category_menu()
	return _category_menu

func get_player_submenu(players: int) -> PopupMenu:
	if _category_menu == null:
		_rebuild_category_menu()
	return _submenus_by_players.get(players)

func get_player_groups() -> Array[int]:
	var groups: Array[int] = []
	for row in _group_rows:
		groups.append(int(row.players))
	return groups

func _rebuild_category_menu() -> void:
	if _category_menu != null:
		_category_menu.queue_free()
	_group_rows.clear()
	_submenus_by_players.clear()
	_item_index_by_map_index.clear()

	_category_menu = PopupMenu.new()
	_category_menu.name = "MapPlayerCountMenu"
	_category_menu.submenu_popup_delay = 0.12
	_category_menu.add_theme_font_size_override("font_size", 15)
	_category_menu.popup_hide.connect(func(): _last_popup_hide_ms = Time.get_ticks_msec())
	add_child(_category_menu)

	var grouped := SkirmishMaps.grouped_by_player_count(_map_ids, _map_names)
	for group in grouped:
		var players: int = int(group.players)
		var entries: Array = group.entries
		var submenu := PopupMenu.new()
		submenu.name = "Players%dMapsMenu" % players
		submenu.add_theme_font_size_override("font_size", 15)
		submenu.id_pressed.connect(_on_submenu_map_chosen)

		var sources_present := {}
		for entry in entries:
			sources_present[str(entry.source)] = true
		var show_source_headers := sources_present.size() > 1
		var last_source := ""
		for entry in entries:
			var src := str(entry.source)
			if show_source_headers and src != last_source:
				submenu.add_separator(SkirmishMaps.source_label(src))
				last_source = src
			var map_index: int = int(entry.index)
			submenu.add_radio_check_item(str(entry.name), map_index)
			var sub_item_idx := submenu.item_count - 1
			var desc := str(entry.desc)
			var tip := desc if not desc.is_empty() else "%d 人地图 · %s" % [players, SkirmishMaps.source_label(src)]
			submenu.set_item_tooltip(sub_item_idx, tip)
			_item_index_by_map_index[map_index] = {"players": players, "submenu": submenu, "item_index": sub_item_idx}

		_category_menu.add_child(submenu)
		var base_label := "%d 人地图（%d 张）" % [players, entries.size()]
		_category_menu.add_submenu_node_item(base_label, submenu, players)
		var root_item_idx := _category_menu.item_count - 1
		_submenus_by_players[players] = submenu
		_group_rows.append({
			"players": players,
			"count": entries.size(),
			"base_label": base_label,
			"root_index": root_item_idx,
			"submenu": submenu,
		})
	_sync_menu_selection()

func _sync_menu_selection() -> void:
	if _category_menu == null:
		return
	var current_players := -1
	if selected >= 0 and selected < _map_ids.size():
		current_players = SkirmishMaps.player_count(_map_ids[selected])
	for row in _group_rows:
		var players: int = int(row.players)
		var root_idx: int = int(row.root_index)
		var active := players == current_players
		_category_menu.set_item_text(root_idx, ("● " if active else "   ") + str(row.base_label))
		var submenu: PopupMenu = row.submenu
		for i in submenu.item_count:
			if submenu.is_item_separator(i):
				continue
			submenu.set_item_checked(i, submenu.get_item_id(i) == selected)

func _update_button_tooltip() -> void:
	if selected < 0 or selected >= _map_ids.size():
		return
	var map_id := _map_ids[selected]
	var map_name := _map_names[selected]
	var players := SkirmishMaps.player_count(map_id)
	var desc := str(SkirmishMaps.MAPS.get(map_id, {}).get("desc", ""))
	if desc.is_empty():
		tooltip_text = "%s · 支持 %d 人（点击按人数分类选择地图）" % [map_name, players]
	else:
		tooltip_text = "%s · 支持 %d 人\n%s" % [map_name, players, desc]

func refresh_selection_display() -> void:
	_sync_menu_selection()
	_update_button_tooltip()

func _on_self_item_selected(_index: int) -> void:
	refresh_selection_display()

func _on_submenu_map_chosen(map_index: int) -> void:
	if map_index < 0 or map_index >= item_count:
		return
	select(map_index)
	_sync_menu_selection()
	_update_button_tooltip()
	item_selected.emit(map_index)

func show_category_menu() -> void:
	if disabled or item_count == 0:
		return
	if _category_menu == null:
		_rebuild_category_menu()
	_sync_menu_selection()
	var win := get_window()
	var max_h := 560
	if win != null and win.size.y > 0:
		max_h = clampi(int(round(float(win.size.y) * 0.72)), 300, 960)
	for row in _group_rows:
		var submenu: PopupMenu = row.submenu
		submenu.max_size = Vector2i(0, max_h)
		submenu.reset_size()
	var xform := get_screen_transform()
	var top_left := xform * Vector2.ZERO
	var bottom_right := xform * size
	var rect := Rect2(top_left, bottom_right - top_left)
	var popup_pos := Vector2i(roundi(rect.position.x), roundi(rect.end.y))
	_category_menu.min_size = Vector2i(maxi(roundi(rect.size.x), 220), 0)
	_category_menu.reset_size()
	_category_menu.popup(Rect2i(popup_pos, Vector2i(_category_menu.min_size.x, 1)))

func _gui_input(event: InputEvent) -> void:
	if disabled:
		return
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		accept_event()
		if event.pressed:
			if _category_menu != null and _category_menu.visible:
				_category_menu.hide()
			elif Time.get_ticks_msec() - _last_popup_hide_ms > 150:
				grab_focus()
				show_category_menu()
		return
	if event.is_action_pressed("ui_accept") or event.is_action_pressed("ui_select") or event.is_action_pressed("ui_down"):
		accept_event()
		show_category_menu()

func _on_native_popup_about_to_popup() -> void:
	if _redirecting_native_popup:
		return
	_redirecting_native_popup = true
	get_popup().hide.call_deferred()
	show_category_menu.call_deferred()
	set_deferred("_redirecting_native_popup", false)
