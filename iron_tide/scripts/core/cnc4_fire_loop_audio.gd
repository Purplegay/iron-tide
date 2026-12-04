class_name Cnc4FireLoopAudio
extends AudioStreamPlayer2D
## EA C&C4 FiringLoopSound 单单位持续循环播放器。
## 对齐 EA SoundEffects.xml Control="LOOP IMMEDIATE_DECAY_ON_KILL"、Limit="3"
## 与 WeaponTemplate FiringLoopSoundContinuesDuringReload="false"：
## 1) 同一单位连射只维持 1 轨循环音，绝不按单发冷却叠播；
## 2) 全场同 sound id 限制最大并发轨数（默认 3），机群齐射不炸麦；
## 3) 停火、进入换弹、目标失效、建筑离线或单位阵亡时平滑淡出停止。

const GROUP_NAME := &"cnc4_fire_loop_audio"
const NODE_NAME := &"Cnc4FireLoopReport"
const FADE_OUT_SEC := 0.08
const DEFAULT_LIMIT := 3

var report := ""
var remaining := 0.0
var releasing := false
var _fade_tween: Tween = null


static func shot(actor: Node, weapon: Dictionary, reload: float) -> bool:
	if not is_instance_valid(actor) or not actor.is_inside_tree():
		return false
	var id := str(weapon.get("report", ""))
	if id.is_empty():
		return false
	var player := actor.get_node_or_null(NodePath(NODE_NAME)) as Cnc4FireLoopAudio
	var reloading := Cnc4GdiAbilities.is_reloading(actor)
	if player != null and is_instance_valid(player) and not player.is_queued_for_deletion():
		if player.report == id and not player.releasing:
			player.remaining = 0.09 if reloading else (maxf(reload, 0.14) + 0.14)
			return true
		player.stop_fade()
	var limit := _sound_limit(id)
	if limit > 0 and _active_count(actor.get_tree(), id) >= limit:
		return false
	var files: Array = GameData.ra2_sound_files(id)
	if files.is_empty():
		Ra2Sfx.a_misses += 1
		return false
	var original: AudioStreamWAV = Ra2Sfx._stream(str(files[randi() % files.size()]))
	if original == null:
		Ra2Sfx.a_misses += 1
		return false
	var loop := original.duplicate() as AudioStreamWAV
	if loop == null:
		return false
	var bytes_per_sample := 2 if loop.format == AudioStreamWAV.FORMAT_16_BITS else 1
	var channels := 2 if loop.stereo else 1
	var frame_count := int(loop.data.size() / maxi(1, bytes_per_sample * channels))
	if frame_count <= 0:
		frame_count = roundi(loop.get_length() * float(loop.mix_rate))
	loop.loop_mode = AudioStreamWAV.LOOP_FORWARD
	loop.loop_begin = 0
	loop.loop_end = maxi(1, frame_count)
	var voice := Cnc4FireLoopAudio.new()
	voice.name = NODE_NAME
	voice.bus = Ra2Sfx.UNIT_BUS
	voice.attenuation = 1.0
	voice.panning_strength = 0.6
	voice.report = id
	voice.remaining = 0.10 if reloading else (maxf(reload, 0.14) + 0.14)
	voice.stream = loop
	voice.volume_db = linear_to_db(clampf(GameData.ra2_sound_volume(id) * Ra2Sfx._master_linear, 0.0001, 4.0))
	voice.max_distance = maxf(GameData.ra2_sound_range_cells(id), 0.5) * Ra2Sfx.PX_PER_CELL
	voice.set_meta("unit_voice", false)
	actor.add_child(voice)
	voice.add_to_group(GROUP_NAME)
	voice.play()
	Ra2Sfx.a_plays += 1
	return true


static func _sound_limit(id: String) -> int:
	var spec: Dictionary = GameData.ra2_sound_spec(id)
	var lim := int(spec.get("limit", DEFAULT_LIMIT))
	return lim if lim > 0 else DEFAULT_LIMIT


static func _active_count(tree: SceneTree, id: String) -> int:
	if tree == null:
		return 0
	var count := 0
	for node in tree.get_nodes_in_group(GROUP_NAME):
		if node is Cnc4FireLoopAudio and is_instance_valid(node) and not node.is_queued_for_deletion():
			var loop_node := node as Cnc4FireLoopAudio
			if not loop_node.releasing and loop_node.playing and loop_node.report == id:
				count += 1
	return count


func force_stop() -> void:
	releasing = true
	if _fade_tween != null and _fade_tween.is_valid():
		_fade_tween.kill()
	stop()
	if is_in_group(GROUP_NAME):
		remove_from_group(GROUP_NAME)
	queue_free()


func stop_fade() -> void:
	if releasing:
		return
	releasing = true
	if _fade_tween != null and _fade_tween.is_valid():
		_fade_tween.kill()
	if not is_inside_tree() or not playing:
		stop()
		queue_free()
		return
	_fade_tween = create_tween()
	_fade_tween.tween_property(self, "volume_db", -50.0, FADE_OUT_SEC)
	_fade_tween.tween_callback(_finish_stop)


func _finish_stop() -> void:
	stop()
	queue_free()


func _process(delta: float) -> void:
	if releasing:
		return
	remaining -= delta
	var actor := get_parent()
	if actor == null or not is_instance_valid(actor):
		stop_fade()
		return
	var dead: bool = float(actor.get("hp")) <= 0.0
	var reloading := Cnc4GdiAbilities.is_reloading(actor) and remaining <= 0.0
	var target = actor.get("attack_target")
	var no_target: bool = target == null or not is_instance_valid(target) or float(target.get("hp")) <= 0.0
	var offline: bool = (actor is Building) and not (actor as Building).is_operational()
	if remaining <= 0.0 or dead or reloading or no_target or offline:
		stop_fade()
