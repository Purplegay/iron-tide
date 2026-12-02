extends Node
## Regression oracle for nuclear missile launch and impact audio:
## verifies real AudioEffectCapture mixer PCM output when the camera is far from the silo.
const Special = preload("res://scripts/units/soviet_specials.gd")

var checks: Array[Dictionary] = []
var failed := 0
var capture := AudioEffectCapture.new()
var camera := Camera2D.new()

func check(ok: bool, label: String, detail: Variant = null) -> void:
	checks.append({"ok": ok, "label": label, "detail": detail})
	if not ok:
		failed += 1
	print(("PASS " if ok else "FAIL ") + label + " " + str(detail))

func reset_audio() -> void:
	Music.stop()
	Ra2Sfx.stop_all()
	await get_tree().create_timer(0.12).timeout
	capture.clear_buffer()

func peak(wait_sec := 0.45) -> float:
	await get_tree().create_timer(wait_sec).timeout
	var frames := capture.get_buffer(capture.get_frames_available())
	check(not frames.is_empty(), "mixer supplied frames", frames.size())
	var value := 0.0
	for frame in frames:
		value = maxf(value, maxf(absf(frame.x), absf(frame.y)))
	return value

func _ready() -> void:
	var report_dir := OS.get_environment("IRON_TIDE_REPORT_DIR")
	if report_dir.is_empty() or not OS.get_user_data_dir().contains("CodexIronTideValidation"):
		get_tree().quit(2)
		return
	AudioServer.set_bus_mute(AudioServer.get_bus_index("Music"), true)
	capture.buffer_length = 2.0
	AudioServer.add_bus_effect(0, capture)
	add_child(camera)
	camera.position = Vector2(5000, 5000)
	camera.make_current()
	await get_tree().process_frame
	await get_tree().physics_frame

	# 1. Distant non-global SFX still attenuates, while global nuclear SFX stay audible from afar.
	await reset_audio()
	check(Ra2Sfx.play("GrizzlyTankAttack", Vector2.ZERO), "distant local weapon accepted")
	check(await peak() < 0.0001, "distant local weapon still attenuates")

	for snd in ["NukeLaunch", "NukeSiren", "NukeIntro", "NukeExplosion", "IronCurtainBlast"]:
		await reset_audio()
		check(Ra2Sfx.play(snd, Vector2.ZERO), snd + " distant positional call accepted")
		var p := await peak()
		check(p > 0.001, snd + " global spec bypasses distance attenuation", p)

	# 2. Real battle silo launch from far off-camera plays NukeLaunch, NukeSiren and EVA.
	for mode in [MatchRules.RA2, MatchRules.EXTENDED]:
		BattleRequest.configure_skirmish(mode, {"map_size": 3200, "starting_funds": 8000})
		var screen: Node = load("res://scenes/battle.tscn").instantiate()
		add_child(screen)
		screen.process_mode = Node.PROCESS_MODE_DISABLED
		var battle = screen.battle
		battle.power_low = false
		battle.enemy_power.low = false
		if battle.fog != null:
			battle.fog.free()
			battle.fog = null
		var target := Vector2(2800, 2800)
		battle.camera.position = target
		battle.camera.make_current()
		await get_tree().process_frame
		for side in ["ally", "enemy"]:
			var tag := "%s %s: " % [mode, side]
			var silo = battle._place_building("NAMISL", side, Vector2(300, 300 if side == "ally" else 520), true)
			silo._buildup_play = -1.0
			silo._sw_charge = silo.sw_recharge()
			await reset_audio()
			check(silo.fire_superweapon(target), tag + "distant NAMISL fires")
			var launch_count := 0
			var siren_count := 0
			for player in Ra2Sfx._global_pool:
				if player.playing and player.stream != null:
					if player.stream.resource_path.ends_with("/snuklaun.wav"): launch_count += 1
					if player.stream.resource_path.ends_with("/snuksire.wav"): siren_count += 1
			var spatial_nuke := 0
			for player in Ra2Sfx._pool:
				if player.playing and player.stream != null and (player.stream.resource_path.ends_with("/snuklaun.wav") or player.stream.resource_path.ends_with("/snuksire.wav")):
					spatial_nuke += 1
			check(launch_count == 1, tag + "snuklaun plays once on global pool", launch_count)
			check(siren_count == 1, tag + "snuksire plays once on global pool", siren_count)
			check(spatial_nuke == 0, tag + "nuke launch sounds do not route to attenuated 2D pool", spatial_nuke)
			var eva_id := GameData.ra2_eva_sound_id("EVA_NuclearMissileLaunched", battle.roster_faction())
			var eva_file := str(GameData.ra2_eva_file(eva_id).get("file", ""))
			check(Ra2Sfx._eva_player.playing and Ra2Sfx._eva_player.stream == Ra2Sfx._stream_eva(eva_file), tag + "plays EVA_NuclearMissileLaunched")
			var launch_peak := await peak()
			check(launch_peak > 0.001, tag + "nuke launch audio reaches mixer", launch_peak)
			battle.buildings.erase(silo)
			silo.free()
		# 3. Impact from far off-camera still reaches mixer via global NukeIntro + NukeExplosion.
		battle.camera.position = Vector2(200, 200)
		await reset_audio()
		var launches: Array = battle.allied_state.get("soviet_nukes", [])
		check(launches.size() == 2, mode + " two launched nukes tracked", launches.size())
		if not launches.is_empty():
			launches[0].left = 0.05
			Special.tick_world(battle, 0.1)
			var intro_playing := false
			var expl_playing := false
			for player in Ra2Sfx._global_pool:
				if player.playing and player.stream != null:
					if player.stream.resource_path.ends_with("/snukintr.wav"): intro_playing = true
					if player.stream.resource_path.ends_with("/snukexpl.wav"): expl_playing = true
			check(intro_playing and expl_playing, mode + " distant impact plays global NukeIntro and NukeExplosion", [intro_playing, expl_playing])
			var impact_peak := await peak()
			check(impact_peak > 0.001, mode + " distant impact reaches mixer", impact_peak)
		screen.free()
		await get_tree().process_frame

	Ra2Sfx.stop_all()
	var f := FileAccess.open(report_dir.path_join("result.json"), FileAccess.WRITE)
	f.store_string(JSON.stringify({"checks": checks, "failed": failed}, "  "))
	f.close()
	get_tree().quit(0 if failed == 0 else 1)
