extends Node
const Dispatch = preload("res://scripts/world/ai_unit_dispatch.gd")
class Pacing:
	var tier := 3
class World:
	var frame_pacing := Pacing.new()
	var allied_state := {}
var failures := 0

func check(ok: bool, label: String) -> void:
	if not ok:
		failures += 1
		push_error(label)

func _ready() -> void:
	var world := World.new()
	var dispatch := Dispatch.new()
	var waiting := {}
	world.allied_state[Dispatch.WAITING] = waiting
	var live: Array[Unit] = []
	var removed: Array[Unit] = []
	for i in 48:
		var actor := Unit.new()
		actor.side = "enemy"
		waiting[actor] = {"owner":"enemy", "scan":true}
		if i % 2 == 0:
			removed.append(actor)
			dispatch._combat_watch[actor] = true
		else:
			if live.size() < 14:
				actor._muzzle = 0.5
				dispatch._combat_watch[actor] = true
			live.append(actor)
	for actor in removed: actor.free()
	dispatch._begin(world)
	check(dispatch._combat_watch.keys() == live.slice(0,14), "retain only living combatants in order")
	check(dispatch._admitted_list == live.slice(0,12) + live.slice(14,18), "preserve combat FIFO and four normal seats")
	dispatch.frame = -1
	world.frame_pacing.tier = 0
	dispatch._begin(world)
	check(dispatch._admitted_list == live, "all live requests admitted without congestion")
	check(waiting.keys() == live, "discard all freed keys")
	for actor in live: actor.free()
	print("AI dispatch freed regression failures: ", failures)
	get_tree().quit(0 if failures == 0 else 1)
