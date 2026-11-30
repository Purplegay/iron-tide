extends Node

var checks := 0
var failed := 0

func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failed += 1
		print("FAIL ", label)

func _ready() -> void:
	if not OS.get_user_data_dir().contains("CodexIronTideValidation"):
		get_tree().quit(2)
		return
	await get_tree().process_frame
	var art := RA2Art.fx("CDGAS")
	check(not art.is_empty() and art.count == 40 and art.fps == 7.5 and art.cell == Vector2(268, 150), "native atlas imports with all frames and playback rate")
	for mode in [MatchRules.RA2, MatchRules.EXTENDED]:
		BattleRequest.configure_skirmish(mode, {"map_size":2400, "fog_of_war":false})
		var screen = load("res://scenes/battle.tscn").instantiate()
		add_child(screen)
		var world: Battle = screen.battle
		screen.process_mode = Node.PROCESS_MODE_DISABLED
		var drone := world.spawn_unit("CAOS", "ally", Vector2(1000, 1000)) as Unit
		var target := world.spawn_unit("E2", "enemy", Vector2(1100, 1000)) as Unit
		var friend := world.spawn_unit("E2", "enemy", Vector2(1120, 1000)) as Unit
		var immune := world.spawn_unit("CAOS", "enemy", Vector2(1140, 1000)) as Unit
		var fx := func(): return world.effects_root.get_children().filter(func(node): return node is Ra2Fx and node.anim.get("image") == "CDGAS")
		check(fx.call().is_empty(), mode + " idle has no gas")
		drone.order_target(target, true, false)
		check(drone._active_weapon().get("name") == "ChaosAttack", mode + " selects ChaosAttack against ordered ground target")
		drone._fire_shot(target, true)
		var clouds: Array = fx.call()
		check(clouds.size() == 1, mode + " real weapon fires exactly one native cloud")
		check(target.special.has("chaos_seconds") and friend.special.has("chaos_seconds") and not immune.special.has("chaos_seconds"), mode + " preserves existing confusion and immunity")
		if clouds.size() == 1:
			var cloud := clouds[0] as Ra2Fx
			check(cloud.global_position == drone.global_position and cloud.visible, mode + " cloud originates from visible vehicle, not target")
			cloud._process(1.0)
			check(cloud.frame == 7 and not cloud.is_queued_for_deletion(), mode + " animation advances")
			cloud._process(5.0)
			check(cloud.is_queued_for_deletion(), mode + " one-shot cloud expires")
		screen.free()
		await get_tree().process_frame
	print("CHAOS_GAS checks=", checks, " failed=", failed)
	get_tree().quit(0 if failed == 0 else 1)
