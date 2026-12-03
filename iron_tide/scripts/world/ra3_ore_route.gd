extends RefCounted
## 起义苏联矿车的双端停靠。通用矿车只复用矿井机械动画和库存。
const Reserve = preload("res://scripts/world/ra3_ore_reserve.gd")
const Dock = preload("res://scripts/world/ore_docking.gd")
const Audio = preload("res://scripts/units/ra3_soviet_audio.gd")
const Asset = preload("res://scripts/core/asset_io.gd")
const MineSkin = "res://assets/ra3/skirmish_3d/_shared/structures/nb_orenode/skin.json"
const HomeSkin = "res://assets/ra3/t1_soviet/R3S_REF/skin.json"
const HASHES = ["be83a422","b0094548","d96b69dc","64b28abe","59e33504","5e63b15d","6c1fd904","6ece095d","5eca175a"]
const NAMES = ["DockStart","DockAction","DockEnd","QUE01","QUE02","QUE03","QUE04","QUE05","QUE06"]
static var sockets := {}

static func point(site, slot: int) -> Vector2:
	var mine: bool = site.has_meta(&"ore_yaw_deg")
	if not sockets.has(mine):
		var points := PackedVector2Array()
		points.resize(NAMES.size())
		var skin: Dictionary = Asset.load_json(MineSkin if mine else HomeSkin)
		for bone in skin.bones:
			var i := HASHES.find(str(bone.name).trim_prefix("bone_")) if mine else NAMES.find(bone.name)
			if i >= 0: points[i] = Vector2(bone.position[0], bone.position[2])
		sockets[mine] = points
	var axis: Vector2 = Dock.front(site) if mine else site.dock_outward()
	var scale: float = 0.135 * 11.0 if mine else 1.5 * site.data.cnc4_scale
	return site.global_position + sockets[mine][slot].rotated(axis.angle()) * scale

static func valid_home(u, home) -> bool:
	return is_instance_valid(home) and home.hp > 0 and home.is_operational() and home.building_id == "R3S_REF" and Battle.HeadEconomy.same_refinery_house(u._battle_world(), u, home)

static func bind(u, world) -> bool:
	var layer = world.get_node_or_null("NativeOreDrills")
	if layer == null: return false
	var best := INF
	var rig = null
	for candidate in layer.get_children():
		if not candidate.has_meta(&"ore_yaw_deg"): continue
		var distance: float = u.home_base.global_position.distance_squared_to(candidate.global_position)
		if distance < best:
			rig = candidate
			best = distance
	if rig == null: return false
	u._claim_release()
	u.resource_node = null
	u.special[Dock.KEY] = {"index":rig.get_index(), "time":-1.0, "wait":0.0}
	return true

static func queue_slot(world, u, s: Dictionary) -> int:
	var slot := 3
	for other in world.units:
		if not is_instance_valid(other) or other == u or not other.is_harvester or other.hp <= 0: continue
		var state: Dictionary = other.special.get(Dock.KEY, {})
		if state.get("index", -1) != s.index or state.get("leg", "") != "mine_in": continue
		if state.wait > s.wait or (state.wait == s.wait and other.get_index() < u.get_index()): slot += 1
	return mini(slot, 8)

static func tick(u, dt: float) -> bool:
	var world = u._battle_world()
	if not is_instance_valid(world) or not world.map_layout().begins_with("ra3_"): return false
	if u.special.has("manual_scatter") or u.hold_position or u.patrolling: return false
	if u.harvest_state in ["", "idle"]:
		if not u.auto_harvest_enabled: return false
		u.auto_harvest_idle += dt
		u.velocity = Vector2.ZERO
		if u.auto_harvest_idle < u.AUTO_HARVEST_IDLE_SECONDS: return true
		u.auto_harvest_idle = 0.0
		u.harvest_state = "to_base" if u.cargo > 0 else "to_node"
	if not valid_home(u, u.home_base):
		if is_instance_valid(u.home_base) and u.home_base.building_id != "R3S_REF" and u.home_base.hp > 0: return false
		if not is_instance_valid(u.home_base) and u._home_tick > 0:
			u._home_tick -= dt
			u.velocity = Vector2.ZERO
			return true
		u.home_base = u._pick_home_base()
		u._home_tick = 1.0
		if not valid_home(u, u.home_base):
			if is_instance_valid(u.home_base): return false
			u._unlock_dock()
			u.velocity = Vector2.ZERO
			return true
		u._unlock_dock()
		if u.special.has(Dock.KEY): u.special[Dock.KEY].erase("leg")
	if not u.special.has(Dock.KEY) and not bind(u, world): return false
	var s: Dictionary = u.special[Dock.KEY]
	var rig = Dock.resolve(world, s.index)
	if rig == null:
		Dock.clear(u)
		return false
	if not s.has("leg"):
		u._harvest_exit = Vector2.INF
		u._clear_field()
		s.leg = "load" if s.time >= 0 else ("ref_in" if u.cargo > 0 or u.harvest_state == "to_base" else "mine_in")
		# 厂内赠车沿卸矿后的离厂车道驶出。普通空车保持原来的入矿路线。
		if s.leg == "mine_in" and u.global_position.distance_to(ProductionExit.miner_create_point(u.home_base)) < 0.5:
			s.leg = "ref_out"
	var home = u.home_base
	# 同一物理步内跨过已抵达的标记点。实际移动、装卸和排队各最多执行一次。
	for transition in 5:
		match s.leg:
			"mine_in":
				s.wait += dt
				if not Dock.priority(world, u, s):
					Dock.approach(u, point(rig, queue_slot(world, u, s)), dt)
					break
				if not enter(u, rig, Dock.front(rig), dt): break
				s.leg = "mine_lane"
			"mine_lane":
				if not drive(u, point(rig, 1), dt) or not align(u, -Dock.front(rig)): break
				s.leg = "prepare"
			"prepare":
				if Reserve.entry(world, s.index).reset > 0: break
				s.leg = "load"
				s.time = 0.0
				u.harvest_state = "harvesting"
				break
			"load":
				s.time += dt
				var progress := clampf(BattleClock.native_delta(s.time) / Reserve.DELIVERY, 0.0, 1.0)
				u.velocity = Vector2.ZERO
				u.hull_angle = Dock.front(rig).angle() + PI * (1.0 - progress)
				u.turret_angle = u.hull_angle
				if is_instance_valid(world.stage_3d):
					world.stage_3d.set_ore_docking(rig, &"DOCKING_ACTIVE", progress, PI * progress)
				if progress >= 1.0:
					u._collect_cargo(Reserve.take(world, s.index, u.cargo_cap - u.cargo))
					s.time = -1.0
					s.wait = 0.0
					s.leg = "mine_out"
					u.harvest_state = "to_base"
				break
			"mine_out":
				if not drive(u, point(rig, 2), dt): break
				s.leg = "ref_in"
			"ref_in", "ref_lane", "unload":
				var prior: String = s.leg
				refinery(u, home, s, dt)
				if prior != "ref_in" or s.leg != "ref_lane": break
			"ref_out":
				if not drive(u, point(home, 2), dt): break
				s.leg = "mine_in"
			"wait_ore":
				s.leg = "mine_in"
	return true

static func enter(u, site, axis: Vector2, dt: float) -> bool:
	var start := point(site, 0)
	var offset: Vector2 = u.global_position - start
	# 紧邻两站的出入口会交叠。已经进入下一条车道时不回头补走入口。
	var side := offset.cross(axis)
	if absf(side) <= u.radius * 2.0 and offset.dot(axis) <= 6 and (u.global_position - point(site, 1)).dot(axis) >= -5:
		if absf(side) > u.radius * 0.5:
			drive(u, start + axis * offset.dot(axis), dt)
			return false
		u._clear_field()
		return true
	if offset.length() <= 8.0: return true
	if offset.length() < 45:
		return drive(u, start, dt)
	Dock.approach(u, start, dt)
	return false

static func align(u, heading: Vector2) -> bool:
	u.hull_angle = heading.angle()
	u.turret_angle = u.hull_angle
	return absf(angle_difference(u._hull_prev, u.hull_angle)) < 0.12

static func drive(u, target: Vector2, dt: float) -> bool:
	var diff: Vector2 = target - u.global_position
	u.velocity = Vector2.ZERO
	if diff.length() < 0.5: return true
	if not align(u, diff): return false
	u.velocity = diff.limit_length(u.move_speed * u.terrain_move_factor() * dt) / dt
	# 只有已预留的本厂车道可进厂，保留地形和其他实体碰撞。
	var home = u.home_base
	var lane: bool = u.special[Dock.KEY].leg in ["ref_lane","ref_out"]
	var exempt: bool = lane and not home in u.get_collision_exceptions()
	if exempt: u.add_collision_exception_with(home)
	u._move_water_safe()
	if exempt: u.remove_collision_exception_with(home)
	return false

static func refinery(u, home, s: Dictionary, dt: float) -> void:
	u.harvest_state = "unloading" if s.leg == "unload" else "to_base"
	if not u._dock_locked or u._dock_home != home:
		u._dock_home = home
		u._dock_locked = true
		u._dock_phase = 0
	var traffic = home.refinery_traffic
	if traffic.index_of(home, u) < 0: traffic.join(home, u)
	if s.leg == "ref_in":
		if traffic.departing != null and traffic.departing.get_ref() == u: traffic.departing = null
		if not traffic.can_enter(home, u):
			Dock.approach(u, point(home, clampi(2 + traffic.index_of(home, u), 3, 8)), dt)
			return
		if enter(u, home, home.dock_outward(), dt):
			s.leg = "ref_lane"
			u._dock_phase = 1
		return
	if s.leg == "ref_lane":
		if not drive(u, point(home, 1), dt): return
		s.leg = "unload"
		u.harvest_state = "unloading"
		u._unload_timer = u.unload_time
		home.t1_audio().returning = -1.0
		Audio.cue(home, u._battle_world(), "table")
		return
	u.velocity = Vector2.ZERO
	var progress := 1.0 - clampf((u._unload_timer - dt) / u.unload_time, 0, 1)
	u.hull_angle = home.dock_outward().angle() + PI * (1.0 - progress)
	u.turret_angle = u.hull_angle
	home.t1_audio().unload(home, u._unload_timer, u.unload_time, dt)
	u._unload_timer -= dt
	if u._unload_timer > 0.000001: return
	u._unload_timer = 0.0
	u._unload_cargo(u.cargo)
	u._unlock_dock()
	u.harvest_state = "to_node"
	s.leg = "ref_out"
