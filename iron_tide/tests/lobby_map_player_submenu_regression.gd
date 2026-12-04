extends Node

const SkirmishMaps = preload("res://scripts/world/skirmish_maps.gd")
const Preferences = preload("res://scripts/ui/lobby_preferences.gd")
const Houses = preload("res://scripts/rules/skirmish_houses.gd")

var checks: Array = []
var failed := 0

func check(ok: bool, label: String) -> void:
	checks.append({"name": label, "passed": ok})
	if ok:
		print("PASS ", label)
	else:
		failed += 1
		print("FAIL ", label)

func _ready() -> void:
	await get_tree().process_frame
	BattleRequest.reset()

	# 1. Verify PLAYER_COUNTS matches actual map JSON starts.size() for every map ID.
	var mismatch_ids: Array[String] = []
	for map_id in SkirmishMaps.IDS:
		var expected := 2
		var path := "res://data/maps/%s.json" % map_id
		if FileAccess.file_exists(path):
			var parsed = JSON.parse_string(FileAccess.get_file_as_string(path))
			expected = parsed.starts.size()
		if SkirmishMaps.player_count(map_id) != expected:
			mismatch_ids.append("%s(got=%d,expected=%d)" % [map_id, SkirmishMaps.player_count(map_id), expected])
	check(mismatch_ids.is_empty(), "all %d maps player_count matches map json starts.size() %s" % [SkirmishMaps.IDS.size(), str(mismatch_ids)])

	# 2. Instantiate real Lobby and inspect MapLayoutPicker structure.
	var lobby = load("res://scenes/lobby.tscn").instantiate()
	get_tree().root.add_child(lobby)
	await get_tree().process_frame

	var picker = lobby._layout_opt
	check(picker is OptionButton, "lobby _layout_opt remains an OptionButton")
	check(picker.item_count == SkirmishMaps.IDS.size(), "OptionButton item_count covers all maps")
	check(picker.get_player_groups() == [2, 3, 4, 5, 6, 8], "player count groups are sorted [2, 3, 4, 5, 6, 8]")

	var root_menu: PopupMenu = picker.get_category_menu()
	check(root_menu.item_count == 6, "root category menu has 6 player-count submenus")

	var seen_indices := {}
	var wrong_group_maps: Array[String] = []
	var multi_source_has_sep := true
	var single_source_no_sep := true
	for group in SkirmishMaps.grouped_by_player_count():
		var players: int = int(group.players)
		var submenu: PopupMenu = picker.get_player_submenu(players)
		check(submenu != null, "submenu exists for %dP" % players)
		var sep_count := 0
		var map_items := 0
		for i in submenu.item_count:
			if submenu.is_item_separator(i):
				sep_count += 1
				continue
			map_items += 1
			var map_index := submenu.get_item_id(i)
			seen_indices[map_index] = int(seen_indices.get(map_index, 0)) + 1
			var map_id: String = SkirmishMaps.IDS[map_index]
			if SkirmishMaps.player_count(map_id) != players:
				wrong_group_maps.append("%s in %dP" % [map_id, players])
		check(map_items == group.entries.size(), "%dP submenu lists all %d maps" % [players, group.entries.size()])
		if players == 8:
			if sep_count != 0:
				single_source_no_sep = false
		else:
			if sep_count < 2:
				multi_source_has_sep = false
	check(seen_indices.size() == SkirmishMaps.IDS.size(), "all %d maps appear across submenus without omissions" % SkirmishMaps.IDS.size())
	check(seen_indices.values().all(func(v): return v == 1), "no duplicate map entries across submenus")
	check(wrong_group_maps.is_empty(), "every submenu map belongs to its player count group")
	check(multi_source_has_sep, "multi-source player groups include source separators")
	check(single_source_no_sep, "single-source 8P group omits redundant separators")

	# 3. Clicking the picker opens the player-count category menu, NOT the flat native OptionButton popup.
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.pressed = true
	picker._gui_input(click)
	await get_tree().process_frame
	check(root_menu.visible, "left-clicking picker opens player-count category menu")
	check(not picker.get_popup().visible, "flat native OptionButton popup stays closed")
	root_menu.hide()

	# 4. Selecting maps via submenus updates selection, checkmarks, root marker, roster capacity and preferences.
	for test_case in [
		{"id": "ra3_island_arena", "players": 2},
		{"id": "yr_xbreak", "players": 3},
		{"id": "yr_crctbrd", "players": 4},
		{"id": "ra3_loch_mess", "players": 5},
		{"id": "yr_isleland", "players": 6},
		{"id": "yr_irvineca", "players": 8},
	]:
		var target_id: String = test_case.id
		var target_players: int = test_case.players
		var target_idx := SkirmishMaps.IDS.find(target_id)
		var submenu: PopupMenu = picker.get_player_submenu(target_players)
		submenu.id_pressed.emit(target_idx)
		await get_tree().process_frame

		check(picker.selected == target_idx, "submenu pick selects %s (idx %d)" % [target_id, target_idx])
		check(picker.get_item_text(picker.selected) == SkirmishMaps.NAMES[target_idx], "button text matches %s" % target_id)
		check(Preferences.read().map_layout == target_id, "preferences immediately save %s" % target_id)
		check(Houses.capacity(target_id) == target_players, "Houses.capacity matches %dP for %s" % [target_players, target_id])

		var checked_total := 0
		var target_checked := false
		for p in picker.get_player_groups():
			var sm: PopupMenu = picker.get_player_submenu(p)
			for i in sm.item_count:
				if sm.is_item_separator(i): continue
				if sm.is_item_checked(i):
					checked_total += 1
					if p == target_players and sm.get_item_id(i) == target_idx:
						target_checked = true
		check(checked_total == 1 and target_checked, "only %s is radio-checked across all submenus" % target_id)

		var root_idx := root_menu.get_item_index(target_players)
		check(root_menu.get_item_text(root_idx).begins_with("● "), "root menu marks active %dP group for %s" % [target_players, target_id])

	lobby.free()
	var output := OS.get_environment("IRON_TIDE_REPORT_DIR")
	if not output.is_empty():
		FileAccess.open(output.path_join("result.json"), FileAccess.WRITE).store_string(JSON.stringify({"checks": checks, "failed": failed}, "  "))
	print("SUMMARY passed=%d failed=%d" % [checks.size() - failed, failed])
	get_tree().quit(failed)
