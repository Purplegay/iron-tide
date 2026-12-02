extends Ra2Fx
## Unit warp rings, independent of the Chronosphere superweapon blast.
## Original Flat/Layer=ground/Translucent art; playback uses the documented adapter.

var world: Node
var finish_on_end := false

static func spawn(battle, pos: Vector2, image: String) -> Node:
	var metadata := RA2Art.fx(image)
	if metadata.is_empty():
		return null
	var effect = load("res://scripts/world/chrono_miner_fx.gd").new()
	effect.world = battle
	effect.anim = metadata
	effect.fps = float(metadata.get("fps", NOMINAL_FPS))
	effect.position = pos
	effect.z_as_relative = false
	effect.z_index = DepthLayers.GROUND_OBJ + 1
	effect.tint = Color(1.0, 1.0, 1.0, 0.5)
	# Initialize visibility synchronously: deferred fog filtering must not flash
	# a hidden enemy's destination for a frame.
	effect.visible = battle.position_visible_to("ally", pos)
	battle.effects_root.add_child(effect)
	return effect

static func spawn_warp_away(battle, pos: Vector2, px_scale := 1.0, lift := 0.0) -> Node:
	if not is_instance_valid(battle) or not is_instance_valid(battle.effects_root):
		return null
	var metadata := RA2Art.fx("WARPAWAY")
	if metadata.is_empty():
		return null
	var effect = load("res://scripts/world/chrono_miner_fx.gd").new()
	effect.world = battle
	effect.finish_on_end = true
	effect.anim = metadata
	effect.fps = maxf(1.0, float(metadata.get("fps", NOMINAL_FPS)))
	effect.node_scale = maxf(0.5, px_scale)
	effect.position = pos
	if lift > 0.0:
		effect.draw_offset = RA2Art.art_dir(Vector2(0.0, -lift))
	effect.z_as_relative = false
	effect.z_index = DepthLayers.FX + 1
	effect.tint = Color(1.0, 1.0, 1.0, 0.85)
	effect.visible = battle.position_visible_to("ally", pos)
	battle.effects_root.add_child(effect)
	effect.queue_redraw()
	var snd := str(metadata.get("sound", ""))
	if effect.visible and not snd.is_empty() and Ra2Sfx != null:
		Ra2Sfx.play(snd, pos)
	return effect

func _process(delta: float) -> void:
	if not is_instance_valid(world):
		queue_free()
		return
	visible = world.position_visible_to("ally", global_position)
	if world.paused or (world.ended and not finish_on_end):
		return
	super._process(maxf(0.0, delta))
