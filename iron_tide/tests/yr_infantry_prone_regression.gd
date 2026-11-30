extends "res://tests/base_recovery_regression.gd"

const Pose = preload("res://scripts/units/hollywood_infantry.gd")

func _ready() -> void:
	output_dir = OS.get_environment("IRON_TIDE_REPORT_DIR")
	if output_dir.is_empty() or not OS.get_user_data_dir().to_lower().contains("yr-prone-profile"):
		get_tree().quit(2)
		return
	await get_tree().process_frame
	GM.god_mode = false
	for mode in [MatchRules.RA2, MatchRules.EXTENDED]:
		start(mode)
		var labels := ["E1","E2","SHK","ENGINEER","GGI","TANY","GHOST","SPY","SENGINEER","YENGINEER","IVAN","FLAKT","BORIS","INIT","YURI","YURIPR","VIRUS","DESO","JUMPJET","BRUTE","CIV2","MTNK"]
		var actors := {}
		for i in labels.size():
			var id: String = labels[i]
			var u: Unit = battle.spawn_unit(id, "ally", Vector2(950 + (i % 6)*85, 1100 + (i / 6)*110))
			if not is_instance_valid(u):
				check(false, prefix + id + " spawn")
				continue
			u.process_mode = Node.PROCESS_MODE_DISABLED
			actors[id] = u
			var should_prone := i < 17
			var hp := u.hp
			u.receive_hit(5)
			check(u.hp < hp and u.is_prone() == should_prone, prefix + id + " standing real damage / eligibility")
			if should_prone:
				check(Pose.pose(u) == ("Prone" if id == "YURIPR" else "Down"), prefix + id + " entry pose")
				Pose.tick(u, .2)
				check(Pose.pose(u) == "Prone", prefix + id + " prone idle")
				var clip: Dictionary = u._seq.Prone
				var valid_frames := true
				for facing in 8:
					var frame := RA2Art.seq_frame(u._seq, "Prone", facing, 0)
					valid_frames = valid_frames and frame == int(clip.start) + facing * int(clip.stride) and frame < u._ra2.rects.size()
				check(valid_frames, prefix + id + " eight directional atlas frames")
			Pose.clear_prone(u)
		if actors.has_all(["INIT", "E2", "FLAKT", "E1", "YURI", "TANY", "GHOST"]):
			exercise_states(actors)
			exercise_reload(actors)
			var saved: Dictionary = BattleSaves.Snapshot.new().capture(battle)
			var remaining: float = actors.E2.special.prone_left
			BattleSaves.Snapshot.new().restore(battle, saved)
			var restored: Unit
			for unit in battle.units:
				if unit.unit_id == "E2": restored = unit; break
			check(is_instance_valid(restored) and restored.is_prone() and is_equal_approx(restored.special.prone_left, remaining), prefix + " actual snapshot preserves remaining prone state")
		await finish()
		get_tree().paused = false
	var f := FileAccess.open(output_dir.path_join("result.json"), FileAccess.WRITE)
	f.store_string(JSON.stringify({"checks": checks, "failed": failed}, "  "))
	print("YR PRONE checks=", checks.size(), " failures=", failed)
	get_tree().quit(0 if failed == 0 else 1)

func exercise_states(actors: Dictionary) -> void:
	var e2: Unit = actors.E2
	e2.velocity = Vector2(80, 0)
	e2.receive_hit(4)
	check(not e2.is_prone(), prefix + " moving standing soldier does not fall on first hit")
	e2.velocity = Vector2.ZERO
	e2.receive_hit(4, "bullet", {}, null, "ChronoBeam")
	check(not e2.is_prone(), prefix + " temporal exception")
	e2.receive_hit(0)
	check(not e2.is_prone(), prefix + " zero damage exception")
	e2.receive_hit(4)
	Pose.tick(e2, .2)
	e2.velocity = Vector2(80, 0)
	check(Pose.pose(e2) == "Crawl" and is_equal_approx(e2._ramped_speed(.1), e2.move_speed*.5), prefix + " crawling half speed")
	e2.receive_hit(4)
	check(is_equal_approx(e2.special.prone_left,2.0) and Pose.pose(e2) == "Crawl", prefix + " repeated hit refreshes without replaying Down")
	for item in [["SA", .7], ["AP", .5], ["VirusGas", 3.0]]:
		var prone := Ra2Damage.target_damage(10.0, item[0], e2, 0.0)
		var clock: float = e2.special.prone_left
		e2.special.erase("prone_left")
		var standing := Ra2Damage.target_damage(10.0, item[0], e2, 0.0)
		e2.special.prone_left = clock
		check(standing > 0 and is_equal_approx(prone, standing * item[1]), prefix + item[0] + " incoming damage multiplier", [standing, prone])
	Pose.tick(e2, 1.94)
	check(Pose.pose(e2) == "Up", prefix + " Up near timer end")
	Pose.tick(e2, .1)
	check(not e2.is_prone(), prefix + " timer expires")
	e2.velocity = Vector2.ZERO
	e2.receive_hit(4)
	Pose.tick(e2, .3)
	var flak: Unit = actors.FLAKT
	flak.receive_hit(4)
	check(is_equal_approx(flak._ramped_speed(.1), flak.move_speed * 2.0), prefix + " Crawls=no uses reference move factor, not half speed")
	var yuri: Unit = actors.YURI
	yuri.receive_hit(4)
	check(yuri.is_prone() and Pose.begin_pulse(yuri) and not yuri.is_prone() and Pose.pose(yuri) == "Deploy", prefix + " active Yuri pulse overrides prone")
	var gi: Unit = actors.E1
	gi.receive_hit(4)
	check(gi.is_prone(), prefix + " GI passive prone before active deploy")
	var gi_standing := gi.cooldown
	check(gi.set_deployed(true, false) and not gi.special.has("prone_left") and gi._active_weapon().ra2_weapon_id == "Para" and gi.is_prone() == BattleRequest.extensions_enabled(), prefix + " GI active deploy switches weapon; only extension retains legacy prone flag")
	check(is_equal_approx(gi_standing, 20.0 / 15.0) and is_equal_approx(gi.cooldown, 15.0 / 15.0), prefix + " GI uses deployed gun ROF instead of a prone modifier", [gi_standing, gi.cooldown])
	var ghost: Unit = actors.GHOST
	ghost.special.para_height = 15.0
	ghost.receive_hit(4)
	check(not ghost.is_prone(), prefix + " airborne infantry cannot go prone")
	ghost.special.erase("para_height")
	ghost.receive_hit(4)
	var carrier: Unit = actors.MTNK
	ghost.set_stowed(carrier)
	check(not ghost.is_prone() and not ghost.special.has("prone_left"), prefix + " embarking clears ground stance")
	ghost.set_stowed(null)

func exercise_reload(actors: Dictionary) -> void:
	var init: Unit = actors.INIT
	var target: Unit = battle.spawn_unit("MTNK", "enemy", init.position + Vector2(90, 0))
	target.process_mode = Node.PROCESS_MODE_DISABLED
	init.attack_target = target
	init.attack_ordered = true
	init.hull_angle = 0.0
	init.turret_angle = 0.0
	for rank in [0, 1, 2]:
		init._grant_veteran(rank, false)
		Pose.clear_prone(init)
		init._cd_timer = 0.0
		init._cancel_burst()
		var fired_standing := init._try_fire_ready()
		var standing := init._cd_timer
		var attack: float = init.bonuses.attack_bonus
		var weapon: String = init._active_weapon().ra2_weapon_id
		init.receive_hit(3)
		Pose.tick(init, .2)
		init._cd_timer = 0.0
		init._cancel_burst()
		var fired_prone := init._try_fire_ready()
		var expected := 1.0 if rank == 0 else 0.6
		check(is_equal_approx(standing, expected), prefix + " INIT rank %d retail reload modifier" % rank, [standing, expected, weapon])
		check(fired_standing and fired_prone and init._fire_sequence() == "FireProne" and init._active_weapon().ra2_weapon_id == weapon and is_equal_approx(init._cd_timer, standing) and init.bonuses.attack_bonus == attack, prefix + " INIT rank %d standing/lying first shot sets equal reload" % rank, [fired_standing, fired_prone, standing, init._cd_timer])
		check(not init._try_fire_ready(), prefix + " INIT rank %d cannot bypass remaining reload" % rank)
	for id in ["YURI", "YURIPR", "VIRUS"]:
		var unit: Unit = actors[id]
		unit._grant_veteran(1, false)
		check(is_equal_approx(float(unit.bonuses.get("veteran_rof", 1.0)), 1.0 if id == "VIRUS" else 0.6), prefix + id + " veteran ability flags")
		unit._grant_veteran(2, false)
		check(is_equal_approx(float(unit.bonuses.get("veteran_rof", 1.0)), 0.6), prefix + id + " elite ROF flag")
