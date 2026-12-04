extends Node
## Ra2Sfx —— RA2 音效播放服务（autoload）。
## 事实源：data/ra2/sound_specs.json（sound.ini [SoundList]）+ assets/ra2/sfx/*.wav。
## 口径：Weapon Report=<sound id> → [sound.ini] 的 <id> → Sounds=[...] → 随机取一个 wav。
## Volume= 归一为线性 0..1；Range= 单位格 → px(max_distance)。

signal unit_volume_changed

const NativeVoice = preload("res://scripts/core/native_voice_rules.gd")
var _native_locks := {"ra3": {}, "cnc4": {}}
var _native_channels: Dictionary = {}
const UNIT_BUS := &"UnitSfx"
const AUDIO_SETTINGS := "user://audio_settings.cfg"
const POOL_SIZE := 32
const PX_PER_CELL := 55.0
const COMMAND_VOICE_KINDS := ["created", "select_damaged", "guard", "move_attack", "move_special", "select_mirage", "select_battle", "select_under_fire", "retreat", "select", "move", "attack", "attack_special", "attack_beam", "feedback", "harvest", "enter", "capture", "deploy_command", "secondary_attack", "select_deactivated", "select_enslaved"]

const CACHE_ENTRIES := 1024
const CACHE_BYTES := 64 * 1024 * 1024
const _CACHE_LRU_ENTRY_THRESHOLD := CACHE_ENTRIES - 16
const _CACHE_LRU_BYTE_THRESHOLD := CACHE_BYTES - 1048576
var _cached_sizes: Dictionary[String, int] = {}
var _cached_len_msec: Dictionary = {}
var _cached_bytes := 0
var _cache: Dictionary = {}                 # file -> AudioStreamWAV
var _spec_cache: Dictionary = {}            # sound id -> pre-resolved playback metadata
var _pool: Array[AudioStreamPlayer2D] = []
var _pool_unit_voice: Array[bool] = []
var _pool_end_msec: PackedInt64Array = PackedInt64Array()
var _pool_sound_id: PackedStringArray = PackedStringArray()
var _cursor := 0
var _global_pool: Array[AudioStreamPlayer] = []
var _global_pool_unit_voice: Array[bool] = []
var _global_pool_end_msec: PackedInt64Array = PackedInt64Array()
var _global_pool_sound_id: PackedStringArray = PackedStringArray()
var _global_cursor := 0
var _sfx_last_msec: Dictionary = {}
# A retail line can contain speech and a simultaneous psychic layer.
var _yuriko_layers: Array[Node] = []
var _yuriko_next: Dictionary = {}
var _master_linear := 1.0
var unit_volume := 1.0
var _voice_lock: Dictionary = {}            # sound id -> 上次播放 msec（语音节流）
var a_plays := 0                            # 诊断：成功播放次数
var a_misses := 0                           # 诊断：无音频/空 id 次数
var _support_ready_frame := -1
var a_voice_plays := 0                      # 诊断：成功播放的单位语音次数
var a_voice_misses := 0                     # 诊断：该单位无此语音的次数

# ---- EVA（规则事实源：eva.ini；音频 assets/ra2/eva/*.wav）----
# RA2 口径：EVA 是全局 2D 播音，逐条排队；高优先级可打断低优先级；同事件短时去重。
const EVA_PRI := {"LOW": 0, "NORMAL": 1, "IMPORTANT": 2, "CRITICAL": 3}
const EVA_VOLUME_DB := -4.0
const REINFORCEMENTS_ARRIVED := "EVA_ReinforcementsHaveArrived"
const STRATEGIC_SUPPORT_READY := "STRATEGIC_SUPPORT_READY"
const SUPPORT_READY_FILE := "irontide_support_ready.wav"
var eva_enabled := true
var _eva_player: AudioStreamPlayer
var _eva_queue: Array[Dictionary] = []      # 待播 [{event, file, pri}]
var _eva_cur_pri := -1
var _eva_last: Dictionary = {}              # event -> 上次入队 msec（去重）
var a_eva_plays := 0                        # 诊断：成功播放的 EVA 条数
var a_eva_misses := 0                       # 诊断：没有该事件/音频的次数
var a_eva_queued := 0                       # 诊断：排队次数

func _ready() -> void:
	if AudioServer.get_bus_index(UNIT_BUS) < 0:
		AudioServer.add_bus()
		AudioServer.set_bus_name(AudioServer.bus_count - 1, UNIT_BUS)
		AudioServer.set_bus_send(AudioServer.get_bus_index(UNIT_BUS), &"Master")
	load_unit_volume()
	process_mode = Node.PROCESS_MODE_ALWAYS
	for i in POOL_SIZE:
		var p := AudioStreamPlayer2D.new()
		p.bus = UNIT_BUS
		p.attenuation = 1.0
		p.panning_strength = 0.6
		p.set_meta("unit_voice", false)
		add_child(p)
		_pool.append(p)
		_pool_unit_voice.append(false)
		var global_player := AudioStreamPlayer.new()
		global_player.bus = UNIT_BUS
		global_player.set_meta("unit_voice", false)
		add_child(global_player)
		_global_pool.append(global_player)
		_global_pool_unit_voice.append(false)
	_pool_end_msec.resize(POOL_SIZE)
	_pool_end_msec.fill(0)
	_pool_sound_id.resize(POOL_SIZE)
	_pool_sound_id.fill("")
	_global_pool_end_msec.resize(POOL_SIZE)
	_global_pool_end_msec.fill(0)
	_global_pool_sound_id.resize(POOL_SIZE)
	_global_pool_sound_id.fill("")
	_eva_player = AudioStreamPlayer.new()
	_eva_player.bus = "Master"
	add_child(_eva_player)

const CAMPAIGN_VOICE_GROUPS := [&"allied_first_voice", &"allied_finale_voice", &"deja_vu_voice"]

func campaign_voice_active() -> bool:
	if not is_inside_tree(): return false
	for grp in CAMPAIGN_VOICE_GROUPS:
		for voice in get_tree().get_nodes_in_group(grp):
			if is_instance_valid(voice) and not voice.is_queued_for_deletion() and voice.playing:
				return true
	return false

func _eva_suppressed() -> bool:
	if not is_inside_tree(): return false
	if get_tree().has_group(&"hollywood_cg_audio"): return true
	return campaign_voice_active()

func sync_eva_hold() -> void:
	if not is_instance_valid(_eva_player): return
	var cg_audio := is_inside_tree() and get_tree().has_group(&"hollywood_cg_audio")
	if is_inside_tree():
		for grp in CAMPAIGN_VOICE_GROUPS:
			for voice in get_tree().get_nodes_in_group(grp):
				if is_instance_valid(voice) and not voice.is_queued_for_deletion() and voice.stream_paused != cg_audio:
					voice.stream_paused = cg_audio
		if not cg_audio:
			var finale_busy := false
			var next_queued: AudioStreamPlayer = null
			for voice in get_tree().get_nodes_in_group(&"allied_finale_voice"):
				if not is_instance_valid(voice) or voice.is_queued_for_deletion(): continue
				if voice.playing:
					finale_busy = true
					break
				if next_queued == null and voice.get_meta("allied_finale_queued", false):
					next_queued = voice
			if not finale_busy and next_queued != null:
				next_queued.remove_meta("allied_finale_queued")
				var on_start: Variant = next_queued.get_meta("allied_finale_on_start", Callable())
				if on_start is Callable and on_start.is_valid():
					next_queued.remove_meta("allied_finale_on_start")
					on_start.call()
				next_queued.play()
	var hold_eva := _eva_suppressed()
	if _eva_player.stream_paused != hold_eva: _eva_player.stream_paused = hold_eva

func _process(_dt: float) -> void:
	if not is_instance_valid(_eva_player):return
	sync_eva_hold()
	if not _eva_suppressed() and not _eva_player.playing and not _eva_queue.is_empty():
		var nxt: Dictionary = _eva_queue.pop_front()
		_start_eva(nxt)

func _exit_tree() -> void:
	stop_all()
	_cache.clear()
	_cached_sizes.clear()
	_cached_len_msec.clear()
	_cached_bytes = 0

## A battle owns playback, while the autoload keeps reusable players and assets.
## Clear session cooldowns too: a new battle must not inherit suppressed responses.
var _audio_session := 0

func stop_all() -> void:
	_audio_session += 1
	if is_inside_tree():
		get_tree().call_group("ra3_sentry_audio", "cancel")
		get_tree().call_group("ra3_attack_audio", "cancel")
	_yuriko_next.clear()
	for layer in _yuriko_layers:
		layer.stop()
		layer.queue_free()
	_yuriko_layers.clear()
	stop_eva()
	if is_inside_tree():
		for audio in get_tree().get_nodes_in_group("spy_engine_audio"):
			audio.stop()
			audio.queue_free()
		for audio in get_tree().get_nodes_in_group("ivan_tick_audio"):
			if is_instance_valid(audio.get_parent()): stop_ivan_tick(audio.get_parent())
		for audio in get_tree().get_nodes_in_group("cnc4_fire_loop_audio"):
			if is_instance_valid(audio):
				if audio.has_method("force_stop"):
					audio.force_stop()
				else:
					audio.stop()
					audio.queue_free()
	for player in _pool:
		if is_instance_valid(player):
			player.stop()
			player.stream = null
	for player in _global_pool:
		if is_instance_valid(player):
			player.stop()
			player.stream = null
	if is_instance_valid(_eva_player):
		_eva_player.stream = null
	_voice_lock.clear()
	for locks in _native_locks.values(): locks.clear()
	for channel in _native_channels.values():
		channel.stop()
		channel.stream = null
	_support_ready_frame = -1
	_eva_last.clear()
	_cursor = 0
	_global_cursor = 0
	_pool_end_msec.fill(0)
	_pool_sound_id.fill("")
	_global_pool_end_msec.fill(0)
	_global_pool_sound_id.fill("")
	_sfx_last_msec.clear()

# The advisor belongs to the commander, including when operating a captured factory.
const SUPERWEAPON_ALERT_VOICES := {
	"LightningStorm": "EVA_LightningStormCreated", "MultiMissile": "EVA_NuclearMissileLaunched",
	"ChronoSphere": "EVA_ChronosphereActivated", "IronCurtain": "EVA_IronCurtainActivated",
}

const SUPERWEAPON_DETECTED_VOICES := {
	"LightningStorm": "EVA_WeatherDeviceReady", "MultiMissile": "EVA_NuclearSiloDetected",
	"ChronoSphere": "EVA_ChronosphereDetected", "IronCurtain": "EVA_IronCurtainDetected",
	"PsychicDominator": "EVA_PsychicDominatorDetected", "GeneticConverter": "EVA_GeneticMutatorDetected",
}

const SUPPORT_READY_VOICES := {
	"LightningStorm": "EVA_LightningStormReady", "MultiMissile": "EVA_NuclearMissileReady",
	"ChronoSphere": "EVA_ChronosphereReady", "IronCurtain": "EVA_IronCurtainReady",
	"AmerParaDrop": "EVA_ReinforcementsReady",
	"ParaDrop": "EVA_ReinforcementsReady",
}

func play_support_ready(world, weapon_type := "") -> void:
	if SUPPORT_READY_VOICES.has(weapon_type):
		play_player_eva(world, SUPPORT_READY_VOICES[weapon_type])
		return
	var frame := Engine.get_process_frames()
	if _support_ready_frame != frame:
		_support_ready_frame = frame
		play("SupportReady")
		if eva_enabled:
			_queue_eva(STRATEGIC_SUPPORT_READY, SUPPORT_READY_FILE, EVA_PRI.NORMAL, 1800)

func play_enemy_superweapon_detected(world, weapon_type: String) -> void:
	if weapon_type == "VacuumBomb":
		_play_vacuum_warning(world.roster_faction(), false)
		return
	play_player_eva(world, SUPERWEAPON_DETECTED_VOICES.get(weapon_type, "EVA_BeaconDetected"), 0)

func _play_vacuum_warning(faction: String, launched: bool) -> void:
	if not eva_enabled: return
	var advisor := "Aeva"
	if faction in ["soviet", "ra3_soviet"]: advisor = "Seva"
	elif faction in ["japan", "ra3_empire"]: advisor = "Ieva"
	var clip := advisor + "_WarnVacuumImploder" + ("Launch" if launched else "Det")
	_queue_eva(clip, "protocol/" + clip, EVA_PRI.CRITICAL if launched else EVA_PRI.IMPORTANT, 0)

func play_enemy_superweapon_alert(world, weapon_type: String) -> void:
	if weapon_type == "VacuumBomb":
		_play_vacuum_warning(world.roster_faction(), true)
		return
	if SUPERWEAPON_ALERT_VOICES.has(weapon_type):
		play_player_eva(world, SUPERWEAPON_ALERT_VOICES[weapon_type], 0)
		return
	var player := _take_global_player()
	player.bus = &"Master"
	player.stream = _stream("uwarning.wav")
	player.set_meta("unit_voice", false)
	player.volume_db = _linear_to_db(maxf(0.0001, _master_linear))
	player.play()

func play_player_promotion(world) -> void:
	# Retail UpgradeVeteran and UpgradeElite both use gupgrad1 at Volume=50.
	if play_player_eva(world, "EVA_UnitPromoted"):
		if is_instance_valid(world) and NativeVoice.eva_family(world.roster_faction()) != "ra2": return
		var cue := _stream("gupgrad1.wav")
		if cue != null:
			var player := _take_global_player()
			player.bus = UNIT_BUS
			player.stream = cue
			player.set_meta("unit_voice", false)
			player.volume_db = _linear_to_db(maxf(0.0001, 0.5 * _master_linear))
			player.play()

func play_player_eva(world, event: String, min_gap_ms: int = 1200) -> bool:
	var faction: String = world.roster_faction() if is_instance_valid(world) else "allied"
	return play_eva(event, faction, min_gap_ms)

## 播放一条 EVA 语音。event 形如 "EVA_ConstructionComplete"；side 用 "allied"/"soviet" 选语言。
func play_eva(event: String, side: String = "allied", min_gap_ms: int = 1200) -> bool:
	if not eva_enabled or event.strip_edges() == "":
		a_eva_misses += 1
		return false
	var key := event.to_upper()
	var family := NativeVoice.eva_family(side)
	if family != "ra2":
		var clips := NativeVoice.eva_files(side, key)
		if clips.is_empty(): return false
		var priority: int = EVA_PRI.IMPORTANT if key.contains("UNDERATTACK") else EVA_PRI.NORMAL
		if key in ["EVA_VICTORY", "EVA_DEFEAT"]: priority = EVA_PRI.CRITICAL
		return _queue_eva(side + "/" + key, clips.pick_random(), priority, min_gap_ms)
	if key == "EVA_BATTLEFIELDCONTROLONLINE":
		drop_queued_eva("EVA_EstablishBattlefieldControl")
	if not GameData.has_ra2_eva(key):
		a_eva_misses += 1
		return false
	var spec: Dictionary = GameData.ra2_eva_spec(key)
	var id := GameData.ra2_eva_sound_id(key, side)
	var f: Dictionary = GameData.ra2_eva_file(id)
	if f.is_empty():
		a_eva_misses += 1
		return false
	var pri := int(EVA_PRI.get(str(spec.get("priority", "NORMAL")).to_upper(), 1))
	return _queue_eva(key, str(f.get("file", "")), pri, min_gap_ms)

const PROTOCOL_TARGET := "Seva_SelectTarget"

func play_build_eva(clip: String) -> void:
	if eva_enabled:
		_queue_eva(clip, "build/" + clip, EVA_PRI.NORMAL, 1000, true)

func play_protocol_eva(clip: String) -> void:
	if not eva_enabled: return
	_queue_eva(clip, "protocol/" + clip, EVA_PRI.NORMAL, 900, true)

func drop_queued_eva(event: String) -> void:
	var target := event.to_upper()
	for index in range(_eva_queue.size() - 1, -1, -1):
		if str(_eva_queue[index].get("event", "")).to_upper() == target:
			_eva_queue.remove_at(index)

func _queue_eva(key: String, file: String, pri: int, min_gap_ms: int, wait_for_current := false, on_start := Callable()) -> bool:
	var now := Time.get_ticks_msec()
	# 同事件 min_gap_ms 内去重（生产循环 / 反复受击等易刷屏）
	if now - int(_eva_last.get(key, -999999)) < min_gap_ms:
		return false
	_eva_last[key] = now
	var item := {"event": key, "file": file, "pri": pri, "on_start": on_start}
	# Higher-priority alerts interrupt. Ordinary announcements of equal priority queue in order.
	if _eva_suppressed() or (_eva_player.playing and (wait_for_current or _eva_cur_pri >= pri)):
		# Keep simultaneous ordinary lines intelligible and coalesce repeats.
		if key != REINFORCEMENTS_ARRIVED.to_upper():
			for waiting in _eva_queue:
				if waiting.event == key: return false
		_eva_queue.append(item)
		a_eva_queued += 1
		return true
	# Only drop lower-priority queued items; never wipe higher-priority campaign dialogue or arrival notices.
	for index in range(_eva_queue.size() - 1, -1, -1):
		if int(_eva_queue[index].get("pri", 1)) < pri and _eva_queue[index].event != REINFORCEMENTS_ARRIVED.to_upper():
			_eva_queue.remove_at(index)
	_start_eva(item)
	return true

func stop_eva() -> void:
	_eva_queue.clear()
	_eva_cur_pri = -1
	if is_instance_valid(_eva_player):
		_eva_player.stop()
		_eva_player.stream_paused = false

func _start_eva(item: Dictionary) -> void:
	var on_start: Variant = item.get("on_start", Callable())
	if on_start is Callable and on_start.is_valid():
		on_start.call()
	var s := _stream_eva(str(item.get("file", "")))
	if s == null:
		a_eva_misses += 1
		return
	_eva_player.stream = s
	_eva_player.volume_db = EVA_VOLUME_DB
	_eva_player.play()
	_eva_cur_pri = int(item.get("pri", 1))
	a_eva_plays += 1

func play_victory_eva(faction: String) -> void:
	if not eva_enabled:
		return
	stop_eva()
	if NativeVoice.eva_family(faction) != "ra2":
		play_eva("EVA_Victory", faction, 0)
	elif faction == "japan":
		_queue_eva("RA3_VICTORY", "victory/japan", EVA_PRI.CRITICAL, 0)
	else:
		play_eva("EVA_YouAreVictorious", faction, 0)

func play_hollywood_line(clip: String, on_start := Callable()) -> void:
	if eva_enabled and clip in ["xa2ev01", "xa2ev02", "xa2ev03", "xa2ev04", "xa2ev05", "xa2ev06", "xa2yu01", "xa2gg01", "xa2ar01", "xa2sl01", "cevau71", "cevau54", "cevau92", "cevau93", "xs3yu05"]:
		_queue_eva(clip, "hollywood/" + clip, 4, 0, true, on_start)
	elif on_start.is_valid():
		on_start.call()

func play_time_shift_line(clip:String, on_start := Callable()) -> bool:
	if not eva_enabled:
		if on_start.is_valid(): on_start.call()
		return false
	return _queue_eva(clip, "time_shift/" + clip, 4, 0, true, on_start)

func play_head_games_line(clip: String, on_start := Callable()) -> bool:
	if not eva_enabled:
		if on_start.is_valid(): on_start.call()
		return false
	return _queue_eva(clip, "head_games/" + clip, 4, 0, true, on_start)

func _stream_eva(file_name: String) -> AudioStreamWAV:
	if file_name.begins_with("res://assets/"): return _cached_stream(file_name, file_name)
	if file_name == "":
		return null
	if file_name.begins_with("build/") or file_name.begins_with("victory/") or file_name.begins_with("protocol/"):
		return _cached_stream(file_name, "res://assets/ra3/ui/" + file_name + ".wav")
	if file_name.begins_with("time_shift/") or file_name.begins_with("hollywood/") or file_name.begins_with("head_games/"):
		return _cached_stream(file_name, "res://assets/ra2/" + file_name + ".wav")
	return _cached_stream("eva:" + file_name, GameData.ra2_eva_path(file_name))

func load_unit_volume() -> void:
	var config := ConfigFile.new()
	config.load(AUDIO_SETTINGS)
	unit_volume = clampf(float(config.get_value("units", "volume", 1.0)), 0.0, 1.0)
	_apply_unit_volume()
	unit_volume_changed.emit()

func set_unit_volume(value: float) -> void:
	unit_volume = clampf(value, 0.0, 1.0)
	_apply_unit_volume()
	var config := ConfigFile.new()
	config.load(AUDIO_SETTINGS)
	config.set_value("units", "volume", unit_volume)
	config.save(AUDIO_SETTINGS)
	unit_volume_changed.emit()

func _apply_unit_volume() -> void:
	var bus := AudioServer.get_bus_index(UNIT_BUS)
	AudioServer.set_bus_volume_db(bus, linear_to_db(maxf(unit_volume * unit_volume, 0.0001)))
	AudioServer.set_bus_mute(bus, unit_volume == 0.0)

func set_master_linear(v: float) -> void:
	_master_linear = clampf(v, 0.0, 2.0)

func _stream(file_name: String) -> AudioStreamWAV:
	if file_name == "UButto_sidebara":
		return _cached_stream(file_name, "res://assets/ra3/ui/build/UButto_sidebara.wav")
	var hit = _cache.get(file_name)
	if hit != null:
		if _cache.size() >= _CACHE_LRU_ENTRY_THRESHOLD or _cached_bytes >= _CACHE_LRU_BYTE_THRESHOLD:
			_cache.erase(file_name)
			_cache[file_name] = hit
		return hit
	return _cached_stream(file_name, GameData.ra2_sfx_path(file_name))

func _stream_len_msec(s: AudioStreamWAV) -> int:
	var cached = _cached_len_msec.get(s)
	if cached != null: return int(cached)
	var ms := int(s.get_length() * 1000.0)
	_cached_len_msec[s] = ms
	return ms

func _cached_stream(key: String, path: String) -> AudioStreamWAV:
	if _cache.has(key):
		var hit: AudioStreamWAV = _cache[key]
		if _cache.size() >= _CACHE_LRU_ENTRY_THRESHOLD or _cached_bytes >= _CACHE_LRU_BYTE_THRESHOLD:
			_cache.erase(key)
			_cache[key] = hit
		return hit
	var stream := load(path) as AudioStreamWAV if ResourceLoader.exists(path) else null
	var bytes := stream.data.size() if stream != null else 0
	if bytes > CACHE_BYTES: return stream
	while _cache.size() >= CACHE_ENTRIES or _cached_bytes + bytes > CACHE_BYTES:
		var oldest: String = _cache.keys()[0]
		_cached_bytes -= _cached_sizes[oldest]
		_cached_sizes.erase(oldest)
		_cache.erase(oldest)
	_cache[key] = stream
	_cached_sizes[key] = bytes
	_cached_bytes += bytes
	return stream

func _resolved_spec(id: String) -> Dictionary:
	if id == "UButto_sidebara":
		return {"files":[id], "loop":false, "volume":0.6, "global":true, "layers":[]}
	var cached = _spec_cache.get(id)
	if cached != null:
		return cached
	var files: Array = GameData.ra2_sound_files(id)
	var spec: Dictionary = GameData.ra2_sound_spec(id)
	var is_global := false
	for token in str(spec.get("type", "")).to_lower().split(" ", false):
		if token == "global":
			is_global = true
			break
	var entry := {
		"files": files,
		"loop": _num(spec.get("loop", 0)) != 0.0,
		"volume": GameData.ra2_sound_volume(id),
		"max_distance": maxf(GameData.ra2_sound_range_cells(id), 0.5) * PX_PER_CELL,
		"global": is_global,
		"layers": spec.get("layers", []),
		"delay_ms": spec.get("delay_ms", []),
		"pitch_percent": spec.get("pitch_percent", []),
		"volume_shift": spec.get("volume_shift", 0),
		"limit": int(_num(spec.get("limit", 0))),
		"min_gap_ms": int(_num(spec.get("min_gap_ms", 0))),
	}
	_spec_cache[id] = entry
	return entry

## 播放一个 sound id（sound.ini 里的名字，如 "GrizzlyTankAttack"）。
## pos 为世界坐标；pos 传 Vector2.INF 表示全局播放（不受镜头距离影响）。
func play(id: String, pos := Vector2.INF, unit_voice: bool = false) -> bool:
	return _play_sound(id, pos, unit_voice, false)

func play_interface(id: String) -> bool:
	return _play_sound(id, Vector2.INF, false, false, &"Master")

func _play_sound(id: String, pos: Vector2, unit_voice: bool, yuriko: bool, bus: StringName = UNIT_BUS) -> bool:
	if id.is_empty():
		a_misses += 1
		return false
	var meta: Dictionary = _resolved_spec(id)
	var files: Array = meta.files
	if files.is_empty():
		a_misses += 1
		return false
	var now_msec := 0
	var min_gap_ms: int = int(meta.get("min_gap_ms", 0))
	var conc_limit: int = int(meta.get("limit", 0))
	var positional := pos.is_finite() and not bool(meta.global)
	if min_gap_ms > 0 or conc_limit > 0:
		now_msec = Time.get_ticks_msec()
		if min_gap_ms > 0 and now_msec - int(_sfx_last_msec.get(id, -9999999)) < min_gap_ms:
			return false
		if conc_limit > 0 and not yuriko:
			var active := 0
			if positional:
				for i in POOL_SIZE:
					if _pool_sound_id[i] == id and now_msec < _pool_end_msec[i] and _pool[i].playing:
						active += 1
			else:
				for i in POOL_SIZE:
					if _global_pool_sound_id[i] == id and now_msec < _global_pool_end_msec[i] and _global_pool[i].playing:
						active += 1
			if active >= conc_limit:
				return false
	var file_name := str(files[randi() % files.size()])
	var s := _stream(file_name)
	if s == null:
		a_misses += 1
		return false
	# 循环
	if meta.loop:
		s.loop_mode = AudioStreamWAV.LOOP_FORWARD
		s.loop_begin = 0
		s.loop_end = s.data.size() / (2 * (2 if s.stereo else 1))
	var volume_db := event_volume_db(meta)
	var pitch := event_pitch(meta)
	if positional:
		var p: AudioStreamPlayer2D
		if yuriko:
			p = AudioStreamPlayer2D.new()
			p.panning_strength = 0.6
			p.bus = UNIT_BUS
			_track_yuriko_layer(p)
			p.set_meta("unit_voice", unit_voice)
		else:
			var idx := _take_player_index()
			p = _pool[idx]
			if _pool_unit_voice[idx] != unit_voice:
				_pool_unit_voice[idx] = unit_voice
				p.set_meta("unit_voice", unit_voice)
			_pool_sound_id[idx] = id
			_pool_end_msec[idx] = (Time.get_ticks_msec() + _stream_len_msec(s) - 20) if not meta.loop else 9223372036854775000
		p.stream = s
		p.volume_db = volume_db
		p.pitch_scale = pitch
		p.max_distance = float(meta.max_distance)
		p.global_position = pos
		p.play()
	else:
		var p: AudioStreamPlayer
		if yuriko:
			p = AudioStreamPlayer.new()
			_track_yuriko_layer(p)
			p.set_meta("unit_voice", unit_voice)
		else:
			var idx := _take_global_player_index()
			p = _global_pool[idx]
			if _global_pool_unit_voice[idx] != unit_voice:
				_global_pool_unit_voice[idx] = unit_voice
				p.set_meta("unit_voice", unit_voice)
			_global_pool_sound_id[idx] = id
			_global_pool_end_msec[idx] = (Time.get_ticks_msec() + _stream_len_msec(s) - 20) if not meta.loop else 9223372036854775000
		p.bus = bus
		p.stream = s
		p.volume_db = volume_db
		p.pitch_scale = pitch
		p.play()
	if min_gap_ms > 0:
		_sfx_last_msec[id] = now_msec if now_msec > 0 else Time.get_ticks_msec()
	a_plays += 1
	# Native RA3 Multisound is concurrent layers, not a single random pool.
	var layers: Array = meta.layers
	if not layers.is_empty():
		for layer in layers:
			var delay: Array = _resolved_spec(str(layer)).get("delay_ms", [])
			if delay.is_empty():
				_play_sound(str(layer), pos, unit_voice, yuriko, bus)
			else:
				_delayed_layer(str(layer), pos, delay, _audio_session)
	return true

func _delayed_layer(id: String, pos: Vector2, delay: Array, session: int) -> void:
	var seconds := randf_range(float(delay[0]), float(delay[1])) * 0.001
	await get_tree().create_timer(seconds, false, false, true).timeout
	if session == _audio_session:
		play(id, pos)

func event_pitch(meta: Dictionary) -> float:
	var pitch: Array = meta.get("pitch_percent", [])
	return 1.0 if pitch.is_empty() else 1.0 + randf_range(pitch[0], pitch[1]) * 0.01

func event_volume_db(meta: Dictionary) -> float:
	var shift := float(meta.get("volume_shift", 0))
	var gain := float(meta.volume)
	if shift != 0.0:
		gain *= 1.0 + randf_range(shift, 0.0) * 0.01
	return _linear_to_db(clampf(gain * _master_linear, 0.0001, 4.0))

func _track_yuriko_layer(player: Node) -> void:
	add_child(player)
	_yuriko_layers.append(player)
	player.finished.connect(_on_yuriko_layer_finished.bind(player), CONNECT_ONE_SHOT)

func _on_yuriko_layer_finished(player: Node) -> void:
	if not _yuriko_layers.has(player): return
	_yuriko_layers.erase(player)
	player.queue_free()
	if _yuriko_layers.is_empty() and not _yuriko_next.is_empty():
		var next := _yuriko_next
		_yuriko_next = {}
		_start_yuriko_voice(next.id, next.pos)

func _start_yuriko_voice(id: String, pos: Vector2) -> bool:
	if not _play_sound(id, pos, true, true): return false
	a_voice_plays += 1
	return true

func _request_yuriko_voice(id: String, pos: Vector2, kind: String) -> bool:
	if _yuriko_layers.is_empty(): return _start_yuriko_voice(id, pos)
	# Keep one relevant response during rapid orders. A farewell supersedes waiting orders.
	if _yuriko_next.get("farewell", false): return false
	_yuriko_next = {"id": id, "pos": pos, "farewell": kind in ["die", "die_fire", "die_shock", "crush"]}
	return true

## Bomb owns its positional sound so removal, loading or disarm stops the loop.
func start_ivan_tick(actor) -> void:
	start_attached_loop(actor,"IvanTick","ivan_tick_audio","CrazyIvanBombTick")

func start_attached_loop(actor, node_name: String, group: String, sound: String, limit:=3) -> void:
	if actor.has_node(NodePath(node_name)) or get_tree().get_nodes_in_group(group).size() >= limit: return
	var files := GameData.ra2_sound_files(sound)
	if files.is_empty(): return
	var original := _stream(files.pick_random())
	if original == null: return
	var audio := AudioStreamPlayer2D.new()
	audio.name = node_name
	audio.bus = UNIT_BUS
	var loop := original.duplicate() as AudioStreamWAV
	loop.loop_mode = AudioStreamWAV.LOOP_FORWARD
	loop.loop_end = roundi(loop.get_length() * loop.mix_rate)
	audio.stream = loop
	audio.volume_db = _linear_to_db(clampf(GameData.ra2_sound_volume(sound) * _master_linear,0.0001,4.0))
	audio.max_distance = maxf(GameData.ra2_sound_range_cells(sound),0.5) * PX_PER_CELL
	actor.add_child(audio)
	audio.add_to_group(group)
	audio.play()

func stop_ivan_tick(actor) -> void:
	var audio := actor.get_node_or_null("IvanTick") as AudioStreamPlayer2D
	if audio != null:
		audio.stop()
		actor.remove_child(audio)
		audio.queue_free()

func play_weapon(weapon: Dictionary, pos := Vector2.INF) -> bool:
	return play(str(weapon.get("report", "")), pos)

## 语音 id：读取运行时单位/建筑数据的 voice 块。
## 事实源：rules.ini 的 VoiceSelect/VoiceMove/VoiceAttack/VoiceFeedback/VoiceSpecialAttack/
## DieSound/CrushSound/DeploySound/UndeploySound → data/ra2_allied.json 的 <entry>.voice。
## kind: select / move / attack / feedback / special / die / crush / deploy / undeploy
func voice_id(data: Dictionary, kind: String) -> String:
	if NativeVoice.era(data) != "ra2": return NativeVoice.voice_id(data, kind)
	var override: String = str(GameData.ra2_voice_overrides.get(str(data.get("id", "")), {}).get(kind, ""))
	if not override.is_empty() and not GameData.ra2_sound_files(override).is_empty():
		return override
	# Older packs have no dedicated resource command acknowledgements.
	if kind in ["harvest", "enter"]:
		var original: Dictionary = data.get("voice", {})
		if not str(original.get(kind, "")).is_empty():
			return str(original[kind])
		return voice_id(data, "move")
	var v = data.get("voice", null)
	if v == null or not (v is Dictionary):
		return ""
	var res := str(v.get(kind, ""))
	if res.is_empty() and kind == "created":
		res = str(v.get("create", ""))
	return res

func has_voice(data: Dictionary, kind: String) -> bool:
	return voice_id(data, kind) != ""

## 播放单位语音。throttle_ms > 0 时同一 sound id 在该毫秒窗口内只播一次
## （近似 RA2 的 Limit=，避免框选 / 群体阵亡时叠成机关枪）。
func play_voice(data: Dictionary, kind: String, pos := Vector2.INF, throttle_ms: int = 120) -> bool:
	# Command acknowledgements answer the player, regardless of camera distance.
	# Death, deploy and other world events retain their positional audio.
	var voice_pos: Vector2 = Vector2.INF if kind in COMMAND_VOICE_KINDS else pos
	var id := voice_id(data, kind)
	if id == "":
		a_voice_misses += 1
		return false
	var now := Time.get_ticks_msec()
	var family := NativeVoice.era(data)
	var locks: Dictionary = _native_locks.get(family, _voice_lock)
	if throttle_ms > 0 and now - int(locks.get(id, -9999999)) < throttle_ms:
		return false
	if data.get("id", "") == "YURIKO":
		if not _request_yuriko_voice(id, voice_pos, kind): return false
	elif family != "ra2" and kind in COMMAND_VOICE_KINDS and _resolved_spec(id).layers.is_empty():
		if not _native_response(family, id, kind): return false
		a_voice_plays += 1
	else:
		if not play(id, voice_pos, true): return false
		a_voice_plays += 1
	if throttle_ms > 0: locks[id] = now
	return true

## 播放建造/部署等 startSound（如 art/anim 数据里的 startSound）。
func _native_response(family: String, id: String, kind: String) -> bool:
	var spec := _resolved_spec(id)
	if spec.files.is_empty(): return false
	# 出厂提示和玩家指令分轨，同类后发替换先发，不抢另一代的播放器。
	var lane := family + ("/created" if kind == "created" else "/command")
	var channel: AudioStreamPlayer = _native_channels.get(lane)
	if channel == null:
		channel = AudioStreamPlayer.new()
		channel.bus = UNIT_BUS
		channel.set_meta("unit_voice", true)
		add_child(channel)
		_native_channels[lane] = channel
	var stream := _stream(spec.files.pick_random())
	if stream == null: return false
	channel.set_meta("voice_id", id)
	channel.stream = stream
	channel.volume_db = _linear_to_db(clampf(float(spec.volume) * _master_linear, 0.0001, 4.0))
	channel.play()
	a_plays += 1
	return true

func play_variant(ids: Array, pos := Vector2.INF) -> bool:
	for id in ids:
		if play(str(id), pos):
			return true
	return false

func _take_player_index() -> int:
	# 优先找一个没在播的；否则轮转
	var n := _pool.size()
	var idx := _cursor
	if idx >= n: idx = 0
	var now := Time.get_ticks_msec()
	var ends := _pool_end_msec
	for _i in n:
		if now >= ends[idx] and not _pool[idx].playing:
			var next_idx := idx + 1
			_cursor = 0 if next_idx >= n else next_idx
			return idx
		idx += 1
		if idx >= n: idx = 0
	var chosen := _cursor
	if chosen >= n: chosen = 0
	var next_chosen := chosen + 1
	_cursor = 0 if next_chosen >= n else next_chosen
	return chosen

func _take_player() -> AudioStreamPlayer2D:
	return _pool[_take_player_index()]

func _take_global_player_index() -> int:
	var n := _global_pool.size()
	var idx := _global_cursor
	if idx >= n: idx = 0
	var now := Time.get_ticks_msec()
	var ends := _global_pool_end_msec
	for _i in n:
		if now >= ends[idx] and not _global_pool[idx].playing:
			var next_idx := idx + 1
			_global_cursor = 0 if next_idx >= n else next_idx
			return idx
		idx += 1
		if idx >= n: idx = 0
	var chosen := _global_cursor
	if chosen >= n: chosen = 0
	var next_chosen := chosen + 1
	_global_cursor = 0 if next_chosen >= n else next_chosen
	return chosen

func _take_global_player() -> AudioStreamPlayer:
	return _global_pool[_take_global_player_index()]

func _linear_to_db(v: float) -> float:
	return linear_to_db(v) if v > 0.0 else -80.0

func _num(v) -> float:
	if v == null:
		return 0.0
	if v is float or v is int:
		return float(v)
	return 0.0

## 诊断摘要（供探针使用）
func stats() -> Dictionary:
	return {"plays": a_plays, "misses": a_misses, "voice_plays": a_voice_plays,
		"voice_misses": a_voice_misses, "eva_plays": a_eva_plays, "eva_misses": a_eva_misses,
		"eva_queued": a_eva_queued, "cached": _cache.size(), "pool": _pool.size()}

## Only active tagged voices duck music; reusing a pool slot for a weapon clears it.
func unit_voice_active() -> bool:
	if unit_volume == 0.0: return false
	if not _yuriko_layers.is_empty(): return true
	for channel in _native_channels.values():
		if channel.playing: return true
	for i in _global_pool.size():
		if _global_pool_unit_voice[i] and _global_pool[i].playing:
			return true
	for i in _pool.size():
		if _pool_unit_voice[i] and _pool[i].playing:
			return true
	return false
