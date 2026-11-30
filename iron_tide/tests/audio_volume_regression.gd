extends Node

var total := 0
var failures := 0

func check(ok: bool, label: String) -> void:
	total += 1
	if not ok:
		failures += 1
		print("FAIL ", label)

func _ready() -> void:
	if not ProjectSettings.get_setting("application/config/custom_user_dir_name", "").begins_with("IronTideAudioVolumeTest-"):
		get_tree().quit(2)
		return
	await get_tree().process_frame
	var music_bus := AudioServer.get_bus_index(Music.BUS)
	var unit_bus := AudioServer.get_bus_index(Ra2Sfx.UNIT_BUS)
	check(music_bus > 0 and unit_bus > 0 and music_bus != unit_bus, "dedicated buses")
	check(Music.player.bus == Music.BUS and Music.outgoing.bus == Music.BUS, "both crossfade players use Music")
	var config := ConfigFile.new()
	config.set_value("music", "enabled", true)
	config.set_value("music", "volume", 0.1)
	config.save(Music.SETTINGS)
	Music.load_settings()
	Ra2Sfx.load_unit_volume()
	check(is_equal_approx(AudioServer.get_bus_volume_db(music_bus), -40.0), "legacy 10% setting is applied on load")
	check(Ra2Sfx.unit_volume == 1.0 and AudioServer.get_bus_volume_db(unit_bus) == 0.0, "legacy file keeps units at their old loudness")
	var settings := preload("res://scenes/settings.tscn").instantiate()
	add_child(settings)
	var controls = find_controls(settings)
	check(controls != null, "main settings contain shared audio controls")
	var second := preload("res://scripts/ui/music_controls.gd").new()
	add_child(second)
	controls.slider.value = 1
	check(is_equal_approx(AudioServer.get_bus_volume_db(music_bus), -80.0), "1% music immediately applies quieter gain")
	check(second.percent.text == "1%" and second.slider.value == 1, "other settings widget mirrors music")
	controls.slider.value = 100
	check(AudioServer.get_bus_volume_db(music_bus) == 0.0, "full music keeps original full-scale gain")
	controls.slider.value = 0
	check(AudioServer.is_bus_mute(music_bus) and not AudioServer.is_bus_mute(unit_bus), "music mute is independent")
	check(Ra2Sfx.play_voice(GameData.get_unit("E1"), "select", Vector2.INF, 0) and Ra2Sfx.unit_voice_active(), "actual global unit voice routes and starts")
	var voice: AudioStreamPlayer
	for player in Ra2Sfx._global_pool:
		if player.playing and player.get_meta("unit_voice", false): voice = player
	check(voice != null and voice.bus == Ra2Sfx.UNIT_BUS, "global voice uses unit bus")
	check(Ra2Sfx.play("GrizzlyTankAttack", Vector2.ZERO), "positional weapon starts")
	check(Ra2Sfx._pool.any(func(p): return p.stream != null and p.bus == Ra2Sfx.UNIT_BUS), "positional weapon uses unit bus")
	var actor := Node2D.new()
	add_child(actor)
	Ra2Sfx.start_attached_loop(actor, "SpyEngine", "spy_engine_audio", "SpyPlaneMoveLoop")
	var loop := actor.get_node_or_null("SpyEngine") as AudioStreamPlayer2D
	check(loop != null and loop.bus == Ra2Sfx.UNIT_BUS, "attached looping sound uses unit bus")
	controls.unit_slider.value = 0
	check(AudioServer.is_bus_mute(unit_bus) and not Ra2Sfx.unit_voice_active(), "muted unit bus no longer triggers music ducking")
	check(voice != null and voice.playing and loop != null and loop.playing, "already playing voice and loop muted without stop or restart")
	check(Ra2Sfx.play_eva("EVA_Building", "allied", 0) and Ra2Sfx._eva_player.bus == &"Master" and not AudioServer.is_bus_mute(0), "EVA remains independent of unit and music mutes")
	check(Ra2Sfx.play_interface("CampaignFactionHover") and Ra2Sfx._global_pool.any(func(p): return p.playing and p.bus == &"Master"), "campaign interface audio remains audible")
	second.slider.value = 10
	second.unit_slider.value = 35
	check(controls.unit_percent.text == "35%" and not AudioServer.is_bus_mute(unit_bus), "unit slider stays synchronized and unmutes")
	check(is_equal_approx(AudioServer.get_bus_volume_db(music_bus), -40.0) and is_equal_approx(AudioServer.get_bus_volume_db(unit_bus), linear_to_db(0.35 * 0.35)), "different levels apply independently")
	config.load(Music.SETTINGS)
	check(config.get_value("music", "volume") == 0.1 and config.get_value("units", "volume") == 0.35, "both percentages persist in the same settings file")
	Ra2Sfx.unit_volume = 0.9
	Ra2Sfx.load_unit_volume()
	check(is_equal_approx(Ra2Sfx.unit_volume, 0.35), "unit preference reloads")
	Ra2Sfx.stop_all()
	if loop != null: loop.stop()
	actor.queue_free()
	settings.queue_free()
	second.queue_free()
	await get_tree().process_frame
	await get_tree().process_frame
	print("AUDIO_VOLUME ", total - failures, "/", total)
	get_tree().quit(0 if failures == 0 else 1)

func find_controls(node: Node) -> Node:
	if node.get_script() == preload("res://scripts/ui/music_controls.gd"): return node
	for child in node.get_children():
		var found := find_controls(child)
		if found != null: return found
	return null
