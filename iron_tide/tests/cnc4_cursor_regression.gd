extends Node

const Cnc4Cursor = preload("res://scripts/ui/cnc4_targeting.gd")
const Uprising = preload("res://scripts/ui/ra3_targeting.gd")

var failures := 0
var passed := 0

func check(ok: bool, label: String) -> void:
	if ok:
		passed += 1
	else:
		failures += 1
		print("FAIL: ", label)

func _wait_frames(n: int = 2) -> void:
	for _i in n:
		await get_tree().process_frame

func _ready() -> void:
	# 1. Atlas & metadata integrity
	var first := Cnc4Cursor.sample("MoveTo", 0.0)
	check(not first.is_empty(), "MoveTo sample non-empty")
	check(Cnc4Cursor.frames.size() == 67, "60 C&C4 cursor definitions + 7 extra scroll directions = 67 sequences")
	check(Cnc4Cursor.atlas != null, "C&C4 cursor atlas loaded")
	var atlas_rect := Rect2(Vector2.ZERO, Cnc4Cursor.atlas.get_size())
	for k in Cnc4Cursor.frames:
		var seq: Array = Cnc4Cursor.frames[k]
		check(not seq.is_empty(), "sequence non-empty: " + k)
		for item in seq:
			var r: Rect2 = item.texture.region
			check(atlas_rect.encloses(r), "region inside atlas: " + k)
			check(Rect2(Vector2.ZERO, r.size).has_point(item.hotspot), "hotspot inside frame: " + k)

	# Verify animated sequences advance frames over time
	for anim_key in ["MoveTo", "Normal", "DefaultAttackObject", "StrongAttackObject", "WeakAttackObject", "GetCrate", "Enter", "ReverseMoveTo", "Leap", "ThrowC4", "AcceleratedConstruction", "PlaceBeacon"]:
		var f0 := Cnc4Cursor.sample(anim_key, 0.0)
		var changed := false
		for step in range(1, 20):
			var fn := Cnc4Cursor.sample(anim_key, step * 0.08)
			if fn.texture != f0.texture:
				changed = true
				break
		check(changed, "animated C&C4 cursor advances frames: " + anim_key)

	# Verify no active mapping points to obsolete SCCTargetAbility ("DUMMY" art)
	var dummy_reg: Rect2 = Cnc4Cursor.sample("TargetAbility", 0.0).texture.region
	for st in Cnc4Cursor.MAP:
		var mapped: String = Cnc4Cursor.MAP[st]
		check(Cnc4Cursor.sample(mapped, 0.0).texture.region != dummy_reg, "MAP[%s] avoids DUMMY cursor" % st)
	for pid in Cnc4Cursor.POWER_CURSORS:
		var mapped: String = Cnc4Cursor.POWER_CURSORS[pid]
		check(Cnc4Cursor.sample(mapped, 0.0).texture.region != dummy_reg, "POWER_CURSORS[%s] avoids DUMMY cursor" % pid)
	for sid in Cnc4Cursor.SKILL_CURSORS:
		var mapped: String = Cnc4Cursor.SKILL_CURSORS[sid]
		check(Cnc4Cursor.sample(mapped, 0.0).texture.region != dummy_reg, "SKILL_CURSORS[%s] avoids DUMMY cursor" % sid)

	# 2. Live battle cursor era split (RA2 / RA3 / C&C4) on 2D map and RA3 map config
	for map_id in ["coast", "ra3_infinity_isle"]:
		await _exercise_battle(map_id)

	print("CNC4_CURSOR_REGRESSION passed=", passed, " failed=", failures)
	get_tree().quit(failures)

func _exercise_battle(map_id: String) -> void:
	var tag := map_id + ": "
	BattleRequest.configure_skirmish("iron_tide", {
		"country": "GDI (C&C4)", "enemy_country": "Russia",
		"map_layout": map_id, "map_size": 3200, "starting_funds": 8000, "fog_of_war": false,
	})
	var screen = load("res://scenes/battle.tscn").instantiate()
	var stage := SubViewport.new()
	stage.size = Vector2i(1280, 720)
	stage.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(stage)
	stage.add_child(screen)
	await get_tree().physics_frame
	await get_tree().physics_frame
	var battle = screen.battle
	check(battle.map_layout() == map_id, tag + "actual map layout")
	var selector = screen.overlay_layer.get_node_or_null("Cnc4CrawlerSelector")
	if selector != null:
		selector._choose("offense")
	elif battle.needs_cnc4_crawler_selection():
		battle.choose_cnc4_crawler_class("offense")
	await _wait_frames(2)
	battle.set_process(false)
	battle.set_physics_process(false)
	screen.hud.set_process(false)
	await _wait_frames(3)
	get_window().focus_entered.emit()
	var cursor = battle.command_cursor
	check(is_instance_valid(cursor), tag + "command_cursor created")

	# Clear existing units for deterministic test
	battle.clear_selection()
	battle.right_click_move = true
	battle.camera.position = Vector2(1600, 1600)
	battle.camera.reset_smoothing()
	battle.camera.force_update_scroll()
	await _wait_frames(1)

	# Empty selection under GDI faction -> C&C4 Normal cursor
	check(Cnc4Cursor.owns(battle), tag + "empty selection in GDI faction owned by C&C4")
	check(not Uprising.owns(battle), tag + "empty selection in GDI faction not owned by RA3")
	check(Cnc4Cursor.pointer(battle, "arrow") == "Normal", tag + "GDI arrow -> Normal")
	check(Cnc4Cursor.pointer(battle, "select") == "Selecting", tag + "GDI select -> Selecting")

	# Spawn C&C4 trooper, C&C4 crawler, RA3 conscript, RA2 medium tank, enemy targets
	var trooper = battle.spawn_unit("C4GDI_TROOPER", "ally", Vector2(1500, 1600))
	var crawler = battle.buildings.filter(func(b): return b.side == "ally" and b.building_id == "C4GDI_CRAWLER")[0]
	var ra3_cons = battle.spawn_unit("R3S_CONS", "ally", Vector2(1560, 1680))
	var ra2_tank = battle.spawn_unit("MTNK", "ally", Vector2(1620, 1680))
	var enemy_inf = battle.spawn_unit("E2", "enemy", Vector2(1740, 1600))
	var enemy_tank = battle.spawn_unit("HTNK", "enemy", Vector2(1780, 1680))
	for a in [trooper, crawler, ra3_cons, ra2_tank, enemy_inf, enemy_tank]:
		if is_instance_valid(a):
			a.process_mode = Node.PROCESS_MODE_DISABLED

	# Select C&C4 Trooper -> C&C4 MoveTo cursor (exact user screenshot scenario)
	battle.selected_units = [trooper]
	battle.selected_building = null
	check(Cnc4Cursor.owns(battle) and not Uprising.owns(battle), tag + "C4GDI_TROOPER owned by C&C4")
	check(Cnc4Cursor.pointer(battle, "move") == "MoveTo", tag + "C4GDI_TROOPER move -> MoveTo")
	check(Cnc4Cursor.pointer(battle, "attack", "strong") == "StrongAttackObject", tag + "strong counter -> StrongAttackObject")
	check(Cnc4Cursor.pointer(battle, "attack", "weak") == "WeakAttackObject", tag + "weak counter -> WeakAttackObject")
	check(Cnc4Cursor.pointer(battle, "attack", "") == "DefaultAttackObject", tag + "default attack -> DefaultAttackObject")
	check(Cnc4Cursor.pointer(battle, "attack_move") == "AttackMoveTo", tag + "attack_move -> AttackMoveTo")
	check(Cnc4Cursor.pointer(battle, "patrol") == "Guard", tag + "patrol -> Guard")
	check(Cnc4Cursor.pointer(battle, "harvest") == "GetCrate", tag + "harvest -> GetCrate")
	check(Cnc4Cursor.pointer(battle, "repair") == "Repair", tag + "repair -> Repair")
	check(Cnc4Cursor.pointer(battle, "enter") == "Enter", tag + "enter -> Enter")
	check(Cnc4Cursor.pointer(battle, "blocked") == "Invalid", tag + "blocked -> Invalid")
	check(Cnc4Cursor.pointer(battle, "enter_blocked") == "Invalid", tag + "enter_blocked -> Invalid")
	check(Cnc4Cursor.pointer(battle, "reverse_attack") == "ReverseMoveTo", tag + "reverse_attack -> ReverseMoveTo")

	# Exercise full BattleCursor.refresh() on screen empty ground -> verify live sprite texture & native crop
	var vp_center: Vector2 = battle.get_viewport().get_visible_rect().get_center()
	var motion := InputEventMouseMotion.new()
	motion.position = vp_center + Vector2(60, -140)
	motion.global_position = motion.position
	get_window().focus_entered.emit()
	battle.edge_panning = false
	stage.push_input(motion, true)
	cursor.refresh(0.0)
	check(cursor.cursor_era == "cnc4", tag + "refresh sets cursor_era=cnc4 for C4GDI_TROOPER")
	check(cursor.retail_key == "MoveTo", tag + "refresh sets retail_key=MoveTo on empty ground")
	check(cursor.sprite.texture is AtlasTexture and cursor.sprite.texture.atlas == Cnc4Cursor.atlas, tag + "sprite uses C&C4 atlas")
	var crop: Image = cursor._native_frame(cursor.sprite.texture)
	check(crop != null and crop.get_size() == Vector2i(32, 32) and crop.get_used_rect().has_area(), tag + "native frame crop valid 32x32")

	# Select C&C4 Crawler building
	battle.selected_units = []
	battle.selected_building = crawler
	check(Cnc4Cursor.owns(battle) and not Uprising.owns(battle), tag + "C4GDI_CRAWLER building owned by C&C4")

	# Era switching: C&C4 -> RA3 -> RA2 -> mixed selection
	battle.selected_building = null
	battle.selected_units = [ra3_cons]
	cursor.refresh(0.0)
	check(cursor.cursor_era == "ra3" and cursor.retail_key == "MoveTo", tag + "switching to R3S_CONS switches cursor_era=ra3")
	check(cursor.sprite.texture.atlas == Uprising.atlas, tag + "R3S_CONS uses RA3 atlas")

	battle.selected_units = [ra2_tank]
	cursor.refresh(0.0)
	check(cursor.cursor_era == "ra2" and cursor.retail_key.is_empty(), tag + "switching to MTNK switches cursor_era=ra2")

	battle.selected_units = [trooper, ra3_cons]
	cursor.refresh(0.0)
	check(cursor.cursor_era == "cnc4", tag + "mixed [C4, RA3] uses lead unit C&C4 cursor")

	battle.selected_units = [ra3_cons, trooper]
	cursor.refresh(0.0)
	check(cursor.cursor_era == "ra3", tag + "mixed [RA3, C4] uses lead unit RA3 cursor")

	# C&C4 Commander Powers override even when RA3 unit is selected
	battle.selected_units = [ra3_cons]
	battle.cnc4_pending_power = "SpecialPower_GDI_IonCannon"
	check(Cnc4Cursor.owns(battle) and not Uprising.owns(battle), tag + "cnc4_pending_power forces C&C4 cursor")
	check(Cnc4Cursor.pointer(battle, "nuke") == "StrongAttackObject", tag + "IonCannon -> StrongAttackObject")
	battle.cnc4_pending_power = "SpecialPower_GDI_EnhanceConstruction"
	check(Cnc4Cursor.pointer(battle, "power") == "AcceleratedConstruction", tag + "EnhanceConstruction -> AcceleratedConstruction")
	battle.cnc4_pending_power = "SpecialPower_GDI_RepairZone"
	check(Cnc4Cursor.pointer(battle, "power") == "Repair", tag + "RepairZone -> Repair")
	battle.cnc4_pending_power = "SpecialPower_GDI_EMPMineDrop"
	check(Cnc4Cursor.pointer(battle, "para_drop") == "ThrowC4", tag + "EMPMineDrop -> ThrowC4")
	battle.cnc4_pending_power = "SpecialPower_GDI_ScoutDrone"
	check(Cnc4Cursor.pointer(battle, "spy_plane") == "PlaceBeacon", tag + "ScoutDrone -> PlaceBeacon")
	battle.cnc4_pending_power = ""

	# RA3 protocol overrides even when C&C4 unit is selected
	battle.selected_units = [trooper]
	battle.command_mode = "ra3_protocol"
	check(Uprising.owns(battle) and not Cnc4Cursor.owns(battle), tag + "ra3_protocol forces RA3 cursor")
	battle.command_mode = ""

	# C&C4 build placement & MCV deploy site
	battle.armed_build = "C4GDI_TURRET"
	check(Cnc4Cursor.owns(battle) and Cnc4Cursor.pointer(battle, "move") == "AcceleratedConstruction", tag + "armed C&C4 build -> AcceleratedConstruction")
	check(Cnc4Cursor.pointer(battle, "blocked") == "Invalid", tag + "blocked C&C4 build -> Invalid")
	battle.armed_build = ""

	stage.queue_free()
	await _wait_frames(2)
