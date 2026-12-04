extends AudioStreamPlayer2D

const GROUP := &"ra3_sentry_audio"
const REPORT := "ra3_R3S_SENTRY_fire"
var remaining := 0.0

static func shot(actor: Building) -> void:
	var rounds := int(actor.special.get("ra3_defense_rounds", 0)) + 1
	var last := rounds >= int(actor.weapon.burst)
	var current := actor.get_node_or_null("SentryAudio")
	if current != null:
		if last:
			current.finish()
		else:
			current.remaining = float(actor.weapon.burst_delay) + 0.12
		return
	if last:
		return
	var meta: Dictionary = Ra2Sfx._resolved_spec(REPORT)
	if actor.get_tree().get_node_count_in_group(GROUP) >= int(meta.limit):
		return
	var playlist := AudioStreamPlaylist.new()
	playlist.shuffle = false
	playlist.loop = true
	playlist.fade_time = 0.0
	playlist.stream_count = meta.files.size()
	for i in meta.files.size():
		var sample := Ra2Sfx._stream(meta.files[i])
		if sample == null:
			Ra2Sfx.a_misses += 1
			return
		playlist.set_list_stream(i, sample)
	var player = new()
	player.name = "SentryAudio"
	player.stream = playlist
	player.bus = Ra2Sfx.UNIT_BUS
	player.max_distance = meta.max_distance
	player.volume_db = Ra2Sfx.event_volume_db(meta)
	player.pitch_scale = Ra2Sfx.event_pitch(meta)
	player.panning_strength = 0.6
	player.remaining = float(actor.weapon.burst_delay) + 0.12
	actor.add_child(player)
	player.add_to_group(GROUP)
	player.play()
	Ra2Sfx.a_plays += 1

func _process(delta: float) -> void:
	var actor := get_parent() as Building
	remaining -= BattleClock.native_delta(delta)
	if remaining <= 0.0 or actor.hp <= 0 or not actor.is_operational() or not is_instance_valid(actor.attack_target) or not actor._valid_weapon_target(actor.attack_target):
		finish()

func finish() -> void:
	if not is_in_group(GROUP):
		return
	Ra2Sfx.play(GameData.ra2_sound_spec(REPORT).decay, global_position)
	cancel()

func cancel() -> void:
	stop()
	remove_from_group(GROUP)
	queue_free()
	get_parent().remove_child(self)
