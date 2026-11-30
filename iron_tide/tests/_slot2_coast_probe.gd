extends Node
## Run only with a read-only slot2 fixture copied into an isolated Godot profile.
const Story = preload("res://scripts/world/time_shift_events.gd")
const STARTS := [Vector2(6131.005,4496.425), Vector2(6077.488,3330.265), Vector2(6080.66,3324.446)]
var failed := 0

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	call_deferred("run")

func check(ok: bool, label: String) -> void:
	print("SOV01 COAST ", ok, " ", label)
	if not ok: failed += 1

func run() -> void:
	if not "--isolated-slot2-coast" in OS.get_cmdline_user_args():
		get_tree().quit(2)
		return
	var result := BattleSaves.prepare_load("slot2")
	check(result.ok, "读取存档 2 副本")
	if not result.ok:
		get_tree().quit(1)
		return
	var screen = load("res://scenes/battle.tscn").instantiate()
	add_child(screen)
	screen.get_node("BattleAutosave").process_mode = Node.PROCESS_MODE_DISABLED
	var world = screen.battle
	check(world.mission.id == "yr_time_shift" and world.allied_state.time_shift.get("phase") == 4, "读入苏军首关最终时代")
	var soldiers := []
	var old_targets := []
	for p in STARTS:
		var matches: Array = world.units.filter(func(u): return u.unit_id == "INIT" and u.side == "enemy" and u.position.distance_to(p) < 1.0)
		check(matches.size() == 1, "找到原地卡住的新兵 %s" % p)
		if matches.size() != 1: continue
		var unit = matches[0]
		soldiers.append(unit)
		old_targets.append(unit.attack_target)
		check(unit.attack_ordered and world.actor_alive(unit.attack_target) and not Story.mixed_attack_reachable(world,unit,unit.attack_target), "拒绝旧档中的隔水目标 %s" % p)
	world.paused = false
	get_tree().paused = false
	for frame in 120:
		await get_tree().physics_frame
	for i in soldiers.size():
		var unit = soldiers[i]
		check(world.actor_alive(unit) and unit.position.distance_to(STARTS[i]) > 100.0 and unit.attack_target != old_targets[i], "放弃旧目标后实际移动 %s" % STARTS[i])
	get_tree().quit(int(failed > 0))
