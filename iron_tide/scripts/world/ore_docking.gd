extends RefCounted

const Fields = preload("res://scripts/world/isle_ore.gd")
const KEY := "ore_docking"
const TURN := 1.5
const DROP := 2.0

static func front(rig) -> Vector2:
	return Vector2.from_angle(deg_to_rad(45.0 - float(rig.get_meta(&"ore_yaw_deg"))))

static func pad(rig) -> Vector2:
	# 模型托盘骨中心换算至战场坐标。
	return rig.global_position + front(rig) * (30.56884 * 0.135 * 11.0)

static func pick(world, point: Vector2):
	var layer = world.get_node_or_null("NativeOreDrills")
	if layer == null: return null
	for rig in layer.get_children():
		if not rig.has_meta(&"ore_yaw_deg"): continue
		var local: Vector2 = (point - rig.global_position).rotated(-front(rig).angle())
		if absf(local.y) > 53 or local.x < -60 or local.x > 87: continue
		if world.position_visible_to("ally", rig.global_position): return rig
	return null

static func assign(u, rig) -> void:
	u.order_stop(false)
	u.special[KEY] = {"index":rig.get_index(), "time":-1.0, "wait":0.0}
	u.harvest_state = "to_node" if u.cargo < u.cargo_cap else "to_base"
	if u.special.get("academy_hero") == "HARV": u.special.convoy_delivery = true

static func resolve(world, index: int):
	if not is_instance_valid(world): return null
	var layer = world.get_node_or_null("NativeOreDrills")
	if layer == null or index < 0 or index >= layer.get_child_count(): return null
	var rig = layer.get_child(index)
	return rig if rig.has_meta(&"ore_yaw_deg") else null

static func clear(u) -> void:
	if not u.special.has(KEY): return
	var state: Dictionary = u.special[KEY]
	u.special.erase(KEY)
	if state.time < 0: return
	var world = u._battle_world()
	var rig = resolve(world, state.index)
	if rig != null: reset_pose(world, rig)

static func reset_pose(world, rig) -> void:
	sync_drill_pose(world, rig, &"idle", 0.0, 0.0)

static func sync_drill_pose(world, rig, phase: StringName, progress: float, turn: float) -> void:
	# On isometric maps NativeOreDrill drives its own atlas animation.
	if Ra3World3DStage.is_active_for(world):
		world.stage_3d.set_ore_docking(rig, phase, progress, turn)

static func priority(world, u, state: Dictionary) -> bool:
	for other in world.units:
		if other == u or not is_instance_valid(other) or not other.is_harvester or other.hp <= 0: continue
		var order: Dictionary = other.special.get(KEY, {})
		if order.is_empty() or order.index != state.index: continue
		if order.get("leg", "") in ["ref_in", "ref_lane", "unload", "ref_out", "wait_ore"]: continue
		if order.get("leg", "") in ["mine_lane", "prepare", "mine_out"] or order.time >= 0 or order.wait > state.wait: return false
		if order.wait == state.wait and other.get_index() < u.get_index(): return false
	return true

static func approach(u, target: Vector2, delta: float, docking := false) -> void:
	if not u._steer_field_to(target): return
	if docking:
		# A* 可能止于托盘旁的格心。抵达末格后切到真实泊位，避免反复掉头追格心。
		var path: PackedVector2Array = u._path_pts
		if path.size() >= 2 and u._path_i == path.size() - 1 and not path[-1].is_equal_approx(target) \
				and u.global_position.distance_to(path[-1]) <= 12.0 and u.global_position.distance_to(target) <= 48.0:
			u.set_agent_path(PackedVector2Array([u.global_position, target]))
	if not u._go_to(target, delta, 12.0): u._face_harvest_travel()
	u._move_water_safe()

static func tick(u, delta: float) -> bool:
	var world = u._battle_world()
	var state: Dictionary = u.special[KEY]
	var rig = resolve(world, state.index)
	if rig == null:
		clear(u)
		return false
	var berth := pad(rig)
	var dir := front(rig)
	if state.time < 0:
		var distance: float = u.global_position.distance_to(berth)
		if distance > 110:
			state.wait = 0.0
			approach(u, berth + dir * 32, delta)
			return true
		state.wait += delta
		if not priority(world, u, state):
			var waiting := berth + dir.orthogonal() * 76
			if u.global_position.distance_to(waiting) > 18: approach(u, waiting, delta)
			else: u.velocity = Vector2.ZERO
			return true
		if distance > 24:
			approach(u, berth, delta, true)
			return true
		u._clear_field()
		u.harvest_state = "harvesting"
		state.time = 0.0
	u.velocity = Vector2.ZERO
	u.global_position = berth
	state.time += delta
	var t: float = state.time
	var phase := &"DOCKING_ACTIVE"
	var progress := t / TURN
	var turn := PI * progress
	if t >= TURN + DROP:
		phase = &"DOCKING_MOVEBACK"
		progress = (t - TURN - DROP) / TURN
		turn = PI * (1.0 - progress)
	elif t >= TURN:
		var half := DROP / 2.0
		phase = &"DOCKING_RETURN" if t < TURN + half else &"DOCKING_EXTRACT"
		progress = (t - TURN) / half if t < TURN + half else (t - TURN - half) / half
		turn = PI
	if state.has("leg"): turn = PI * minf(t / TURN, 1.0)
	u.hull_angle = dir.angle() + PI - turn
	u.turret_angle = u.hull_angle
	sync_drill_pose(world, rig, phase, progress, turn)
	if t < TURN * 2 + DROP: return true
	reset_pose(world, rig)
	state.time = -1.0
	state.wait = 0.0
	var receipt := Fields.take_at_drill(world, state.index, floori(u.cargo_cap - u.cargo))
	u._collect_cargo(receipt.ore + receipt.gems)
	u.cargo_gems += receipt.gems
	if receipt.ore + receipt.gems == 0 and not state.has("leg"): clear(u)
	u.harvest_state = "to_base" if u.cargo > 0 else "to_node"
	return true
