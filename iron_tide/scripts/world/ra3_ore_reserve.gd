extends RefCounted
## 起义 BaseOreNode 30000 / 250 = 120 满车。折算为项目矿车的普通矿份数。
const CAPACITY := 4800.0
const LOW_LOAD := 9.6 # 40 × 60 / 250
const KEY := "ra3_ore_reserves"
const DELIVERY := 2.0
const RETURN := 3.5
const EXTRACT := 2.0
const MOVE_BACK := 3.5
const RECOVERY := RETURN + EXTRACT + MOVE_BACK

static func entry(world, index: int) -> Dictionary:
	if not world.allied_state.has(KEY): world.allied_state[KEY] = {}
	var deposits: Dictionary = world.allied_state[KEY]
	var key := str(index)
	if not deposits.has(key): deposits[key] = {"left":CAPACITY,"reset":0.0}
	return deposits[key]

static func take(world, index: int, space: float) -> float:
	var deposit := entry(world,index)
	var amount := minf(space, deposit.left if deposit.left > 0.0 else LOW_LOAD)
	deposit.left = maxf(0, deposit.left - amount)
	deposit.reset = RECOVERY
	return amount

static func advance(world, dt: float) -> void:
	if not world.allied_state.has(KEY): return
	var deposits: Dictionary = world.allied_state[KEY]
	for key in deposits:
		var deposit: Dictionary = deposits[key]
		if deposit.reset <= 0: continue
		deposit.reset = maxf(0.0, deposit.reset - BattleClock.native_delta(dt))
		if Ra3World3DStage.is_active_for(world):
			_sync_drill_ra3_map(world, int(key), deposit.reset)

static func _sync_drill_ra3_map(world, index: int, remaining: float) -> void:
	var layer = world.get_node_or_null("NativeOreDrills")
	if layer == null or index >= layer.get_child_count(): return
	var rig = layer.get_child(index)
	var t: float = RECOVERY - remaining
	if remaining <= 0:
		world.stage_3d.set_ore_docking(rig, &"idle", 0.0, 0.0)
	elif t < RETURN:
		world.stage_3d.set_ore_docking(rig, &"DOCKING_RETURN", t / RETURN, PI * (1.0 - t / RETURN))
	elif t < RETURN + EXTRACT:
		world.stage_3d.set_ore_docking(rig, &"DOCKING_EXTRACT", (t - RETURN) / EXTRACT, 0.0)
	else:
		world.stage_3d.set_ore_docking(rig, &"DOCKING_MOVEBACK", (t - RETURN - EXTRACT) / MOVE_BACK, 0.0)
