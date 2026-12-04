extends AudioStreamPlayer2D

const GROUP := &"ra3_attack_audio"
const ATTACK := "Ra3AttackAudio"
const DISMANTLE := "Ra3DismantleAudio"
var source: Unit
var victim: Node
var event: String
var remaining := 0.0
var delay := 0.0
var fading := false

static func shot(actor: Unit, target: Node) -> void:
	var key := "grind"
	if actor.unit_id == "R3S_HAMMER":
		key = "hammer"
	elif actor.unit_id == "R3S_DESOL":
		key = "desol"
	var voice = start(actor, actor, target, key)
	if voice != null:
		voice.remaining = maxf(actor._cd_timer, actor.cooldown) + 0.12

static func burrow(host: Unit, drone: Unit, hit: bool) -> void:
	start(host, drone, host, "drone")
	if hit:
		start(host, drone, host, "dismantle")

static func start(anchor: Unit, actor: Unit, target: Node, key: String):
	var id := "ra3_attack_" + key
	var slot := DISMANTLE if key == "dismantle" else ATTACK
	if actor != anchor and key == "drone":
		slot = "Ra3ParasiteAudio"
	var current := anchor.get_node_or_null(NodePath(slot))
	if current != null:
		if current.source == actor and current.victim == target and not current.fading:
			return current
		current.cancel()
	var spec := GameData.ra2_sound_spec(id)
	if anchor.get_tree().get_node_count_in_group(id) >= int(spec.limit):
		return null
	var meta := Ra2Sfx._resolved_spec(id)
	var playlist := AudioStreamPlaylist.new()
	playlist.shuffle = not spec.sequential
	playlist.loop = spec.loop
	playlist.fade_time = 0.0
	if meta.files.is_empty():
		Ra2Sfx.a_misses += 1
		return null
	var files: Array = meta.files if spec.loop else [meta.files.pick_random()]
	playlist.stream_count = files.size()
	for i in files.size():
		var sample := Ra2Sfx._stream(files[i])
		if sample == null:
			Ra2Sfx.a_misses += 1
			return null
		playlist.set_list_stream(i, sample)
	var player = new()
	player.name = slot
	player.source = actor
	player.victim = target
	player.event = id
	player.stream = playlist
	player.bus = Ra2Sfx.UNIT_BUS
	player.max_distance = meta.max_distance
	player.volume_db = Ra2Sfx.event_volume_db(meta)
	player.pitch_scale = Ra2Sfx.event_pitch(meta)
	player.panning_strength = 0.6
	anchor.add_child(player)
	player.add_to_group(GROUP)
	player.add_to_group(id)
	if not spec.loop:
		player.finished.connect(player.cancel)
	if spec.has("delay_ms"):
		player.delay = randf_range(spec.delay_ms[0], spec.delay_ms[1]) * 0.001
	if player.delay <= 0.0:
		player.begin()
	return player

func begin() -> void:
	play()
	Ra2Sfx.a_plays += 1

func _process(delta: float) -> void:
	if fading: return
	if not is_instance_valid(source) or source._dead or not is_instance_valid(victim):
		cancel()
		return
	if source.unit_id == "R3S_DRONE":
		if victim.special.get("parasite") != source or victim.hp <= 0:
			cancel()
			return
		if delay > 0.0:
			delay -= BattleClock.media_delta(delta)
			if delay <= 0.0: begin()
		return
	remaining -= BattleClock.native_delta(delta)
	var mode := bool(source.special.get("t1_mode", false))
	var switched := (source.unit_id == "R3S_HAMMER" and not mode) or (source.unit_id == "R3S_DESOL" and mode)
	if switched or remaining <= 0.0 or source.attack_target != victim or source.embarked_in != null \
			or source._stun_timer > 0.0 or not source._weapon_target_valid(victim):
		finish()

func finish() -> void:
	if not GameData.ra2_sound_spec(event).fade_on_kill:
		cancel()
		return
	fading = true
	var tween := create_tween()
	tween.tween_property(self, "volume_db", -60.0, 0.08)
	tween.tween_callback(cancel)

func cancel() -> void:
	if not is_inside_tree(): return
	stop()
	remove_from_group(GROUP)
	remove_from_group(event)
	queue_free()
	get_parent().remove_child(self)
