extends Node

const Psi = preload("res://scripts/units/yuriko.gd")
var failures := 0
var checks := 0

func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok: failures += 1
	print("PASS " if ok else "FAIL ", label)

func _ready() -> void:
	if not ProjectSettings.get_setting("application/config/use_custom_user_dir", false):
		get_tree().quit(2)
		return
	await get_tree().process_frame
	for cls in ["offense", "defense", "support", "destroyed", "barracks"]:
		await run_case(cls)
	print("RESULT ", checks, " checks, ", failures, " failures")
	get_tree().quit(1 if failures else 0)

func run_case(cls: String) -> void:
	var country := "美国" if cls == "barracks" else "GDI (C&C4)"
	BattleRequest.configure_skirmish(MatchRules.EXTENDED, {"country":country, "map_layout":"coast", "map_size":3200, "cnc4_crawler_class":cls})
	var screen = load("res://scenes/battle.tscn").instantiate()
	add_child(screen)
	var w = screen.battle
	if cls == "barracks":
		w._place_building("GAPILE", "ally", w.player_start()+Vector2(175,95), true)
		check(Psi.summon(w), "original barracks")
	else:
		var b = Cnc4Progression.find_crawler(w)
		if cls == "destroyed":
			b._die()
			check(not Psi.summon(w), "destroyed crawler")
			var mobile = w.spawn_unit("C4GDI_MCV", "ally", w.player_start()+Vector2(190,90))
			check(w.actor_alive(mobile) and not Psi.summon(w), "mobile crawler")
		else:
			check(Cnc4Progression.crawler_class_of(b) == cls, cls+" selected")
			check(not Psi.summon(w), cls+" dropping")
			for frame in 480:
				if not b.is_cnc4_orbital_dropping() and not b.is_cnc4_unpacking(): break
				await get_tree().process_frame
			check(not w.allied_state.get("yuriko_summoned",false), cls+" charge intact")
			var exit_pos := ProductionExit.point(b,Psi.ID)
			check(Psi.summon(w), cls+" deployed")
			var hero = Psi.hero(w)
			check(hero != null and hero.global_position.distance_to(exit_pos)<1.0 and hero.special.psi_support_left>0, cls+" exit and timer")
			check(w.allied_state.get("yuriko_summoned",false) and not Psi.summon(w), cls+" once only")
	screen.queue_free()
	await get_tree().process_frame
