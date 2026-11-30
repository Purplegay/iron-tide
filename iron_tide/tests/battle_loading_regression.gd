extends Node

const Loader = preload("res://scripts/ui/battle_loading.gd")
const Showcase = preload("res://scripts/ui/unit_showcase.gd")
var checks := 0
var failures := 0

func _ready() -> void:
	start.call_deferred()

func start() -> void:
	var tree := get_tree()
	if not ProjectSettings.get_setting("application/config/use_custom_user_dir", false) or not str(ProjectSettings.get_setting("application/config/custom_user_dir_name", "")).begins_with("IronTideLoadingTest-"):
		printerr("Refusing to run outside an isolated IronTideLoadingTest user directory")
		tree.quit(2)
		return
	# Keep the fixture alive through actual change_scene_to_packed calls.
	if get_parent() != tree.root: reparent(tree.root, false)
	run()

func check(ok: bool, description: String) -> void:
	checks += 1
	if ok: return
	failures += 1
	printerr("FAIL: ", description)

func run() -> void:
	var tree := get_tree()
	var root := tree.root
	var catalog := Loader.unit_catalog()
	var expected := GameData.unit_index.duplicate()
	for source in [GameData.hollywood_yuri.units, GameData.naval_support_units, Loader.CAMPAIGN_UNITS.data.units, Loader.CREW.data().get("crew_units", {})]:
		expected.merge(source)
	expected.erase("")
	check(catalog == expected, "complete unique catalog")
	for id in ["E1", "APOC", "CARRIER", "HORNET", "YURIKO", "R3MIRAGE", "CRUISE", "CLNT", "PDPLANE"]:
		check(catalog.has(id), "includes " + id)
	var preview := Showcase.new()
	add_child(preview)
	var projection := Iso.K
	for id: String in catalog:
		var definition: Dictionary = catalog[id]
		check(str(definition.get("id", "")) == id, "definition key " + id)
		preview.show_loading_unit(definition)
		check(is_instance_valid(preview.actor) and preview.actor.unit_id == id and preview.actor.get_groups().is_empty() and not preview.actor.can_process(), "isolated preview " + id)
	preview.free()
	check(Iso.K == projection, "preserve projection")
	BattleRequest.configure_mission("m01", {"campaign_growth":false,"difficulty":1})
	check(Loader.unit_catalog() == catalog, "original campaign rules do not restrict the gallery")
	print("BATTLE_LOADING catalog and previews checked: ", catalog.size())
	check(Loader.open(tree) == OK, "enter battle")
	var overlay := root.get_node("BattleLoading")
	var selected: String = overlay.shown_unit_id
	check(catalog.has(selected), "sampled an actual unit")
	check(Loader.open(tree) == ERR_BUSY, "duplicate guarded")
	check(tree.paused, "previous view paused")
	var held := true
	for i in 1000:
		if not is_instance_valid(overlay): break
		held = held and overlay.shown_unit_id == selected
		await tree.process_frame
	check(held, "one unit per load")
	var battle := tree.current_scene as BattleScreen
	check(battle != null and is_instance_valid(battle.battle), "real battle ready")
	check(not root.has_node("BattleLoading") and not tree.paused, "overlay removed, battle unpaused")
	if battle != null:
		print("BATTLE_LOADING first battle ready: ", battle.battle.mission.get("id", ""))
		var saved := BattleSaves.save_slot(battle.battle, "slot1")
		check(saved.ok, "create isolated manual save: " + str(saved.message))
		var loaded := BattleSaves.load_into_scene("slot1")
		check(loaded.ok, "load save through real entry: " + str(loaded.message))
		check(root.has_node("BattleLoading"), "save uses overlay")
		for i in 1000:
			if not root.has_node("BattleLoading"): break
			await tree.process_frame
		check(tree.current_scene is BattleScreen and tree.current_scene != battle and BattleSaves.pending.is_empty(), "new battle restored snapshot")
	print("BATTLE_LOADING catalog=%d checks=%d failures=%d" % [catalog.size(), checks, failures])
	tree.quit(int(failures > 0))
