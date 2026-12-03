extends Node

const Director := preload("res://scripts/world/battle_music_director.gd")
var failed := 0
var total := 0

func check(ok: bool, label: String) -> void:
	total += 1
	if not ok:
		failed += 1
		printerr("FAIL: ", label, " [", Music.stage, "]")

func _ready() -> void:
	if not ProjectSettings.get_setting("application/config/custom_user_dir_name", "").begins_with("IronTidePathMusic-"):
		get_tree().quit(2)
		return
	Music.enabled = true
	BattleRequest.configure_skirmish(MatchRules.EXTENDED, {"country": "美国", "map_size": 2400})
	var screen = open_battle()
	var world = screen.battle
	var a: Array = []
	var b: Array = []
	for i in 3:
		a.append(world.spawn_unit("E1", "ally", Vector2(500, 500 + i * 35)))
		b.append(world.spawn_unit("E2", "enemy", Vector2(580, 500 + i * 35)))
	world.camera.global_position = a[0].global_position
	world.camera.force_update_scroll()
	check(Music.stage == "explore" and Music.player.playing, "opening exploration track")
	for i in 5: world.reveal_attack(a[0], b[0])
	Director.tick(world, 0.5)
	check(Music.stage == "explore", "one-sided firing is not a skirmish")
	for i in 5: world.reveal_attack(b[0], a[0])
	Director.tick(world, 0.5)
	check(Music.stage == "threat" and Music.player.stream.resource_path.ends_with("/threatened-in-havana.mp3"), "first two-way contact selects distinct light track")
	var score := Director.state(world)
	Director.tick(world, 20.0)
	check(Music.stage == "threat", "repeat fire from the same attackers does not satisfy threshold")
	world.camera.global_position = Vector2(2200, 2200)
	world.camera.force_update_scroll()
	exchange(world, a, b)
	Director.tick(world, 0.5)
	check(Music.stage == "threat", "off-screen group cannot start combat")
	check(BattleSaves.save_slot(world, "slot1").ok, "save in threat stage")
	screen.free()
	check(BattleSaves.prepare_load("slot1").ok, "stage threat save")
	screen = open_battle()
	world = screen.battle
	check(Music.stage == "threat" and Director.state(world).contact_entered == score.contact_entered, "restore threat and dwell clock")
	a.clear()
	b.clear()
	for i in 3:
		a.append(world.spawn_unit("E1", "ally", Vector2(500, 500 + i * 35)))
		b.append(world.spawn_unit("E2", "enemy", Vector2(580, 500 + i * 35)))
	world.camera.global_position = a[0].global_position
	world.camera.force_update_scroll()
	Director.superweapon_used(world, "ally")
	exchange(world, a, b)
	Director.tick(world, 0.5)
	check(Music.stage == "superweapon_used" and Director.state(world).contact == "combat", "visible combat advances under superweapon cue")
	Music._on_finished()
	check(Music.stage == "battle" and Music.player.playing, "cue returns to correct faction combat track")
	var combat_id := Music.combat_id
	world.paused = true
	Director.tick(world, 65.0)
	check(Music.stage == "battle", "paused battle does not age out")
	world.paused = false
	Director.tick(world, 60.0)
	check(Music.stage == "threat" and Director.state(world).contact == "post_combat", "idle combat returns to threat")
	exchange(world, a, b)
	Director.tick(world, 0.5)
	check(Music.stage == "threat", "fresh threat stage cannot immediately reenter combat")
	Director.tick(world, 19.5)
	check(Music.stage == "battle" and Music.combat_id == combat_id, "same continuing fight can reenter after dwell")
	Music.finish_battle(true)
	check(Music.stage == "victory" and Music.player.playing, "match victory still takes priority")
	screen.free()
	exercise_gdi()
	print("PATH MUSIC: ", total - failed, "/", total)
	get_tree().quit(0 if failed == 0 else 1)

func open_battle():
	var screen = load("res://scenes/battle.tscn").instantiate()
	add_child(screen)
	screen.process_mode = Node.PROCESS_MODE_DISABLED
	get_tree().paused = false
	screen.battle.paused = false
	return screen

func exchange(world, a: Array, b: Array) -> void:
	for i in 3:
		world.reveal_attack(a[i], b[i])
		world.reveal_attack(b[i], a[i])

func check_gdi(track: String) -> void:
	check(Music.player.playing and Music.player.stream.resource_path == "res://assets/music/gdi-" + track + ".mp3" and Music._segment == Vector2.ZERO, "GDI recording " + track)

func exercise_gdi() -> void:
	BattleRequest.configure_skirmish("iron_tide", {"country":"GDI (C&C4)", "enemy_country":"GDI (C&C4)", "map_layout":"coast", "map_size":3200, "opening":"prebuilt", "cnc4_crawler_class":"offense"})
	var screen = open_battle()
	var world = screen.battle
	check_gdi("explore")
	var ally = world.spawn_unit("E1", "ally", Vector2(500, 500))
	var enemies := []
	for i in 6:
		enemies.append(world.spawn_unit("E2", "enemy", Vector2(580, 500 + i * 35)))
	Director.tick(world, 0.5)
	check_gdi("threat")
	Director.exchange(world, enemies[0], ally)
	Director.tick(world, 0.5)
	check_gdi("first_fight")
	Director.tick(world, 19.0)
	for enemy in enemies: Director.exchange(world, enemy, ally)
	Director.tick(world, 1.0)
	check_gdi("big_fight")
	Music.stop()
	Director.begin(world, true)
	check_gdi("big_fight")
	Music.set_enabled(false)
	Music.set_enabled(true)
	check_gdi("big_fight")
	for building in world.buildings:
		if building.building_id in Cnc4Progression.CRAWLER_BUILDINGS and building.side == "enemy":
			Director.death(world, building, ally)
			break
	check_gdi("big_enemy")
	Music._on_finished()
	check_gdi("big_fight")
	Director.tick(world, 21.0)
	check_gdi("post_combat")
	Director.exchange(world, ally, enemies[0])
	Director.tick(world, 0.5)
	check_gdi("battle")
	Music.set_battle_stage("disadvantage")
	check_gdi("disadvantage")
	Music.set_battle_stage("victory")
	check_gdi("victory")
	Music.finish_battle(true)
	check_gdi("match_win")
	screen.free()
	check(not Music.player.playing, "leaving GDI battle stops playback")
