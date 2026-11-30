extends Node

const Cloud = preload("res://scripts/world/yr_virus_cloud.gd")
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
	check(RA2Art.fx("VIRUSD").get("count", 0) == 35 and RA2Art.fx("TXGASG").get("count", 0) == 20, "both retail textures load")
	for mode in [MatchRules.RA2, MatchRules.EXTENDED]:
		BattleRequest.configure_skirmish(mode, {"map_size":2400, "fog_of_war":false})
		var screen = load("res://scenes/battle.tscn").instantiate()
		add_child(screen)
		var world: Battle = screen.battle
		screen.process_mode = Node.PROCESS_MODE_DISABLED
		var center := Vector2(1200, 1200)
		var shooter: Unit = world.spawn_unit("VIRUS", "ally", center - Vector2(130, 0))
		var victim: Unit = world.spawn_unit("E2", "enemy", center)
		var regular: Unit = world.spawn_unit("E2", "enemy", center + Vector2(100, 0))
		var immune: Unit = world.spawn_unit("VIRUS", "enemy", center + Vector2(5, 20))
		var friend: Unit = world.spawn_unit("E2", "ally", center + Vector2(8, 10))
		friend.hp = 200
		var first_hp := friend.hp
		var immune_hp := immune.hp
		victim.hp = 1
		regular.receive_hit(1000.0)
		check(not world.allied_state.has(Cloud.KEY), mode + " normal kill has no virus cloud")
		shooter.order_target(victim, true, false)
		shooter._fire_shot(victim, true)
		check(world.allied_state.get(Cloud.KEY, []).size() == 1 and victim._dead, mode + " true weapon kill starts virus death")
		if not world.allied_state.has(Cloud.KEY):
			screen.free()
			continue
		check(get_tree().get_nodes_in_group(Cloud.VISUAL_GROUP).size() == 1, mode + " death visual before clouds")
		var clock := Cloud.death_ticks()
		Cloud.tick(world, (clock - 1.0) / Cloud.TPS)
		check(friend.hp == first_hp, mode + " no damage before cloud phase")
		Cloud.tick(world, 2.0 / Cloud.TPS)
		var gases := get_tree().get_nodes_in_group(Cloud.VISUAL_GROUP).filter(func(n): return n.anim.image == "TXGASG")
		check(gases.size() == 3 and friend.hp < first_hp and immune.hp == immune_hp, mode + " three clouds, friendly damage and poison immunity")
		var state: Dictionary = world.allied_state[Cloud.KEY][0]
		var age := float(state.age)
		var next_tick := float(state.next_tick)
		var snapshot := BattleSaves.Snapshot.new().capture(world)
		BattleSaves.Snapshot.new().restore(world, snapshot)
		state = world.allied_state.get(Cloud.KEY, [{}])[0]
		check(state.get("age") == age and state.get("next_tick") == next_tick, mode + " active phase and next pulse restored")
		check(get_tree().get_nodes_in_group(Cloud.VISUAL_GROUP).filter(func(n): return n.anim.image == "TXGASG").size() == 3, mode + " cloud art is rebuilt from snapshot")
		var late: Unit = world.spawn_unit("E2", "enemy", center + Vector2(16, 0))
		late.hp = 200
		var hp := late.hp
		Cloud.tick(world, 10.0 / Cloud.TPS)
		check(late.hp == hp, mode + " load does not replay a damage pulse")
		var chain: Unit = world.spawn_unit("E2", "enemy", center + Vector2(20, 0))
		chain.hp = 1.0
		Cloud.tick(world, 20.0 / Cloud.TPS)
		check(late.hp < hp, mode + " late entrant takes the next pulse")
		check(chain._dead and world.allied_state[Cloud.KEY].size() == 2, mode + " poison kill triggers a second cloud sequence")
		Cloud.tick(world, 20.0)
		check(not world.allied_state.has(Cloud.KEY), mode + " cloud expires")
		screen.free()
		await get_tree().process_frame
	print("VIRUS_CLOUD checks=", checks, " failed=", failed)
	get_tree().quit(0 if failed == 0 else 1)
