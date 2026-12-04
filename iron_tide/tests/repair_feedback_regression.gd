extends Node

const Stage3D = preload("res://scripts/world/ra3_world_3d_stage.gd")

var _checks := 0
var _failed := 0

func _check(ok: bool, label: String) -> void:
	_checks += 1
	if not ok:
		_failed += 1
		print("FAIL ", label)

func _ready() -> void:
	call_deferred("_run")

func _check_repairs(world, st, point: Vector2) -> void:
	const Heal = preload("res://scripts/ui/healing_indicator.gd")
	var old_stage = world.stage_3d
	var old_visible: bool = world.visible
	world.stage_3d = st
	world.visible = false
	var u = world.spawn_unit("C4GDI_ORCA", "ally", point)
	var b = world._place_building("C4GDI_GUARDIAN", "ally", point + Vector2(90, 0), true, false)
	u.hp = u.max_hp - 26
	b.hp = b.max_hp - 32
	Cnc4PlayerPowers.side_state(world, "ally")["energy"] = Cnc4PlayerPowers.MAX_ENERGY
	_check(Cnc4PlayerPowers.cast(world, "ally", "SpecialPower_GDI_RepairZone", point), "cast GDI repair zone")
	_check(not u.is_visible_in_tree() and Heal.alpha(u) == 0.0 and Heal.alpha(b) == 0.0, "3D hidden battle before repair")
	Cnc4PlayerPowers.tick(world, 0.5)
	_check(u.hp == u.max_hp - 13 and b.hp == b.max_hp - 16, "GDI repair amounts")
	for actor in [u, b]:
		_check(Heal.alpha(actor) == 1.0, "3D repair pulse " + actor.name)
		Heal.tick(actor, 1.0)
		_check(Heal.alpha(actor) > 0.0 and Heal.alpha(actor) < 1.0, "fade " + actor.name)
	Cnc4PlayerPowers.tick(world, 0.5)
	for actor in [u, b]:
		_check(actor.hp == actor.max_hp and Heal.alpha(actor) == 1.0, "final repair refresh " + actor.name)
		Heal.tick(actor, 1.2)
	Cnc4PlayerPowers.tick(world, 0.5)
	_check(Heal.alpha(u) == 0.0 and Heal.alpha(b) == 0.0, "full health stays clear")
	u.hide()
	u.hp -= 10
	u.heal(5)
	_check(Heal.alpha(u) == 0.0, "hidden actor stays hidden")
	u.show()
	world.visible = true
	world.stage_3d = old_stage
	u.restore_hp_direct(1)
	b.hp -= 50
	b.set_repairing(true)
	b._process_building_repair(1.0)
	_check(Heal.alpha(u) > 0.0 and Heal.alpha(b) > 0.0 and b.repairing, "2D direct heal and manual wrench coexist")
	world.visible = old_visible
	var ids := [u.get_instance_id(), b.get_instance_id()]
	u.free()
	b.free()
	_check(not Heal._active_ids.has(ids[0]) and not Heal._active_ids.has(ids[1]), "freed actors clear pulses")

func _run() -> void:
	BattleRequest.configure_skirmish("iron_tide", {
		"country":"GDI (C&C4)", "enemy_country":"GDI (C&C4)", "map_layout":"coast",
		"map_size":3200, "opening":"prebuilt", "cnc4_crawler_class":"support",
		"cnc4_unlock_all_powers":true, "starting_funds":50000, "fog_of_war":true,
	})
	var screen = load("res://scenes/battle.tscn").instantiate()
	add_child(screen)
	await get_tree().process_frame
	await get_tree().process_frame
	var world = screen.battle
	var st := Stage3D.new()
	st.battle = world
	st.ready_ok = true
	_check_repairs(world, st, Vector2(900, 1700))
	st.free()
	print("REPAIR_RESULT checks=%d failed=%d" % [_checks, _failed])
	get_tree().quit(0 if _failed == 0 else 1)
