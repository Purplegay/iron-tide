extends RefCounted
## Independent continuous-world adapter for YR Fly / Jumpjet locomotors.
## Parameters: installed rulesmd.ini and YRpp locomotor fields. Curve integration
## and projected pixels are Godot adaptations, not a copy of engine assembly.
const LEPTONS_PER_CELL := 256.0
const WORLD_CELL := 55.0
const HEIGHT_PIXEL := 30.0 / LEPTONS_PER_CELL
const TICKS := BattleClock.RULE_TICKS_PER_SECOND
const DEFAULT_FLIGHT_LEVEL := 1500.0

var unit: Unit
var jumpjet := false
var height := DEFAULT_FLIGHT_LEVEL
var crash_speed := 0.0
var crash_lift := -1.0
var climb := 512.0
var turn_rate := deg_to_rad(63.28125)
var acceleration := 200.0
var horizontal_speed := 0.0
var balloon := false
var landable := true
var no_wobbles := true
var wobble := 0.0
var deviation := 0.0
var _is_jumpjet := false
var _wobble_freq := 0.0
var _height_px := 0.0
var _cache_valid := false
var _cache_anim := -1.0
var _cache_air_lift := -1.0
var _cache_vel := Vector2.ZERO
var _cache_move_speed := -1.0
var _cache_seed := -1
var _cache_lift := 0.0
const _JJ_FREQ := TAU / 2.4

func setup(actor) -> void:
	unit = actor
	_is_jumpjet = unit.unit_id == "JUMPJET"
	_cache_valid = false
	if unit.unit_id == "R3HARBINGER":
		# Uprising AlliedGunshipAircraftLocomotor. Native wall seconds, normalized for BattleClock.NORMAL_SCALE.
		jumpjet = true
		balloon = true
		landable = false
		height = 190.0 * 1.5 / HEIGHT_PIXEL
		climb = height / BattleClock.NORMAL_SCALE # Continuous takeoff adapter; native acceleration is one wall second.
		horizontal_speed = BattleClock.authored_speed(unit.data, 120.0 * 1.5)
		turn_rate = (PI / 2.5) / BattleClock.NORMAL_SCALE
		acceleration = horizontal_speed / BattleClock.NORMAL_SCALE
		no_wobbles = true
		_height_px = height * HEIGHT_PIXEL
		return
	if unit.is_air and unit.unit_id.begins_with("R3"):
		_setup_ra3_air()
		return
	if unit.is_air and unit.unit_id.begins_with("C4"):
		_setup_cnc4_air()
		return
	var row: Dictionary = GameData.ra2_source_units.get(unit.unit_id, {})
	var raw: Dictionary = {}
	for key in row.get("extra", {}): raw[str(key).to_lower()] = row.extra[key]
	var movement: Dictionary = unit.yr_movement
	jumpjet = movement.get("locomotor", "") == "jumpjet" or str(row.get("locomotor", "")).contains("92612C46") or GameData._ra2_flag(raw.get("jumpjet", false))
	balloon = GameData._ra2_flag(raw.get("balloonhover", false)) or unit.unit_id == "DISK"
	# AirportBound (ORCA/BEAG) and carrier-spawned aircraft (HORNET/ASW) land only
	# on their reserved airfield pad or ship deck via tick_return, never on open ground.
	var airport_bound := GameData._ra2_flag(raw.get("airportbound", false))
	var carrier_spawned := GameData._ra2_flag(raw.get("spawned", false))
	landable = GameData._ra2_flag(raw.get("landable", not balloon)) and not balloon and not airport_bound and not carrier_spawned
	# Extension helicopters / winged creatures have no YR source profile.
	# Preserve their authored speed and airborne idle behavior, using hover motion.
	if row.is_empty() and movement.is_empty() and unit.is_air:
		jumpjet = true
		balloon = true
		landable = false
	if jumpjet:
		if unit.unit_id == "JUMPJET" and GameData._ra2_flag(raw.get("crashable", false)):
			crash_speed = float(raw.get("jumpjetcrash", 5.0)) * 2.0 * TICKS * HEIGHT_PIXEL
		height = float(raw.get("jumpjetheight", 500))
		climb = float(raw.get("jumpjetclimb", 5)) * TICKS
		turn_rate = float(raw.get("jumpjetturnrate", 4)) * TAU / 256.0 * TICKS
		horizontal_speed = unit.base_speed if not movement.is_empty() else float(raw.get("jumpjetspeed", 14)) * TICKS * WORLD_CELL / LEPTONS_PER_CELL
		# Accel changes lepton/tick speed each logic tick. Converting to world/s²
		# needs both time factors; one factor stretched the ramp by 15 times.
		acceleration = float(movement.get("jump_accel", raw.get("jumpjetaccel", 2))) * TICKS * TICKS * WORLD_CELL / LEPTONS_PER_CELL
		no_wobbles = GameData._ra2_flag(raw.get("jumpjetnowobbles", false))
		wobble = float(raw.get("jumpjetwobbles", 0.15))
		deviation = float(raw.get("jumpjetdeviation", 40))
		if row.is_empty() and movement.is_empty():
			horizontal_speed = maxf(1.0, unit.base_speed)
			acceleration = horizontal_speed * 2.0
			climb = 300.0
			no_wobbles = true
	else:
		height = float(raw.get("flightlevel", DEFAULT_FLIGHT_LEVEL))
		turn_rate = float(raw.get("rot", 3)) * TAU / 256.0 * TICKS
		# Fly uses PitchSpeed for takeoff; this continuous VTOL ramp is an adapter.
		climb = float(raw.get("pitchspeed", 1.0)) * LEPTONS_PER_CELL * 2.0
		acceleration = maxf(1.0, unit.move_speed) * 2.0
	height = maxf(1.0, height)
	climb = maxf(1.0, climb)
	turn_rate = maxf(0.01, turn_rate)
	acceleration = maxf(1.0, acceleration)
	# YR JumpjetWobbles is wobbles per second (not per logic tick).
	_wobble_freq = wobble * TAU
	_height_px = height * HEIGHT_PIXEL

func _setup_ra3_air() -> void:
	# SovietAntiGroundAircraft / FighterAircraft / BomberAircraft in Locomotor.xml.
	# Keep the dedicated Uprising gunship orbit above. Other air units hover.
	var twin := unit.unit_id == "R3S_TWIN"
	jumpjet = true
	balloon = true
	landable = false
	height = (130.0 if twin else 175.0) * 1.5 / HEIGHT_PIXEL
	horizontal_speed = maxf(1.0, unit.base_speed)
	turn_rate = PI / ((1.0 if twin else 2.0) * BattleClock.NORMAL_SCALE)
	acceleration = horizontal_speed / ((0.5 if twin else 1.0) * BattleClock.NORMAL_SCALE)
	# Continuous takeoff adapter, 10 native height units per rule tick.
	climb = 10.0 * 1.5 * TICKS / HEIGHT_PIXEL
	no_wobbles = true
	_height_px = height * HEIGHT_PIXEL

func _setup_cnc4_air() -> void:
	# Preserve the GDI roster's existing hover scale and authored cruise speeds.
	# Deployment and transformations are explicit orders, never idle landings.
	jumpjet = true
	balloon = true
	landable = false
	height = 500.0
	climb = 300.0
	horizontal_speed = maxf(1.0, unit.base_speed)
	turn_rate = TAU * 4.0 / 256.0 * TICKS
	acceleration = horizontal_speed * 2.0
	no_wobbles = true
	_height_px = height * HEIGHT_PIXEL

## Death is already credited. Only the SHP and its separation from the ground advance here.
func begin_air_death(lift: float) -> bool:
	if lift <= 0.0 or crash_speed <= 0.0:
		return false
	for sequence in ["AirDeathStart", "AirDeathFalling", "AirDeathFinish"]:
		if int(unit._seq.get(sequence, {}).get("per", 0)) <= 0: return false
	crash_lift = lift
	unit._anim = 0.0
	unit.special.death_sequence = "AirDeathStart"
	unit._dying = lift / crash_speed + float(unit._seq.AirDeathFinish.per) / TICKS
	return true

func update_air_death() -> void:
	var finish_time := float(unit._seq.AirDeathFinish.per) / TICKS
	crash_lift = maxf(0.0, unit._dying - finish_time) * crash_speed
	if crash_lift <= 0.0:
		unit.special.death_sequence = "AirDeathFinish"
		unit._anim = finish_time - unit._dying
	elif unit._anim >= float(unit._seq.AirDeathStart.per) / TICKS:
		unit.special.death_sequence = "AirDeathFalling"

func visual_lift() -> float:
	if crash_lift >= 0.0: return crash_lift
	var air_lift: float = unit.logistics.air_lift
	var anim: float = unit._anim
	var seed_v: int = unit._seed
	if _cache_valid and unit.night_skin == null and _cache_anim == anim and _cache_air_lift == air_lift and _cache_seed == seed_v:
		if not _is_jumpjet or (_cache_vel == unit.velocity and _cache_move_speed == unit.move_speed):
			return _cache_lift
	var offset := 0.0
	if jumpjet and not no_wobbles and air_lift >= 0.99:
		offset = sin(anim * _wobble_freq + float(seed_v % 97)) * deviation
	var lift := maxf(0.0, height * air_lift + offset) * HEIGHT_PIXEL
	if _is_jumpjet:
		# Requested visual jetpack sway, independent of YR JumpjetNoWobbles and
		# locomotor height. Share this offset with picking, muzzle and HP anchors.
		var vel: Vector2 = unit.velocity
		var moving := 0.0 if vel == Vector2.ZERO else clampf(vel.length() / maxf(1.0, max_speed()), 0.0, 1.0)
		var amplitude := lerpf(2.5, 0.8, moving)
		var airborne := smoothstep(0.65, 1.0, air_lift)
		var phase := TAU * float(posmod(seed_v, 997)) / 997.0
		lift += sin(anim * _JJ_FREQ + phase) * amplitude * airborne
		_cache_vel = vel
		_cache_move_speed = unit.move_speed
	if unit.night_skin != null:
		return lift + unit.night_skin.hover_lift(unit)
	_cache_anim = anim
	_cache_air_lift = air_lift
	_cache_seed = seed_v
	_cache_lift = lift
	_cache_valid = true
	return lift

func altitude(target: float, delta: float) -> void:
	unit.logistics.air_lift = move_toward(unit.logistics.air_lift, target, climb / height * delta * (Unit.Training.scale(unit) if unit.unit_id == "SHAD" else 1.0))
	unit.queue_redraw()

func max_speed() -> float:
	if unit.unit_id == "R3S_MIG" and unit.logistics.air_state == "returning" and unit.special.get("mig_return_left", 0.0) > 0.0:
		return unit.move_speed * 1.25
	if not jumpjet: return unit.move_speed * preload("res://scripts/units/electric_cards.gd").return_speed(unit)
	# Keep veterancy / extension buffs on top of the flight cruise baseline.
	var base := maxf(1.0, unit.base_speed)
	return horizontal_speed * unit.move_speed / base

func face(destination: Vector2, delta: float) -> void:
	var direction: Vector2 = destination - unit.position
	if direction.is_zero_approx(): return
	unit.hull_angle = rotate_toward(unit.hull_angle, direction.angle(), turn_rate * delta)
	unit.turret_angle = unit.hull_angle
	unit.aim_dir = Vector2.from_angle(unit.hull_angle)

func travel(destination: Vector2, delta: float, arrival := 5.0) -> bool:
	var offset: Vector2 = destination - unit.position
	var distance := offset.length()
	if distance <= arrival:
		unit.velocity = Vector2.ZERO
		return true
	face(destination, delta)
	# Take off vertically first. No ground-level sliding across buildings.
	if unit.logistics.air_lift < 0.95:
		unit.velocity = Vector2.ZERO
		return false
	var top := max_speed()
	var angle := absf(angle_difference(unit.hull_angle, offset.angle()))
	# Bounded steering changes the actual velocity, not only the displayed nose.
	# Slow down before tight turns / arrival so the turn radius cannot trap a
	# destination inside an endless orbit.
	var desired := minf(top, sqrt(2.0 * acceleration * maxf(0.0, distance - arrival)))
	# Radius matters while turning, not while flying directly toward the goal.
	# The braking-distance cap above still handles the straight-line arrival.
	if angle > deg_to_rad(20.0):
		desired = minf(desired, distance * turn_rate * 0.65)
	desired *= maxf(0.0 if jumpjet else 0.15, cos(angle))
	var speed := move_toward(unit.velocity.length(), desired, acceleration * delta)
	speed = minf(speed, distance / maxf(delta, 0.001))
	unit.velocity = Vector2.from_angle(unit.hull_angle) * speed
	unit._move_water_safe()
	return false

func can_land(boarding := false) -> bool:
	return can_land_at(unit.position, boarding)

func can_land_at(center: Vector2, boarding := false) -> bool:
	if (not landable or balloon) and not (boarding and unit.unit_id == "R3S_TWIN"): return false
	var world = unit._battle_world()
	if world == null or world.path_service == null: return false
	# A transport may descend beside waiting infantry, but never onto terrain
	# blockers or water. Passenger placement keeps its stricter occupancy test.
	for i in 9:
		var point: Vector2 = center if i == 0 else center + Vector2.from_angle(TAU * (i - 1) / 8.0) * unit.radius
		if point.x < 0.0 or point.y < 0.0 or point.x >= world.map_size or point.y >= world.map_size:
			return false
		if world.in_water_world(point) or world.path_service.is_blocked(point): return false
	return true

func process_combat(delta: float) -> void:
	if unit.unit_id=="R3HARBINGER":
		preload("res://scripts/units/ra3_gunship_flight.gd").tick(unit,self,delta)
		return
	var target = unit.attack_target
	var valid: bool = AlliedAbilities.alive(target) and (unit.attack_ordered or unit.fire_stance != "none") and unit._automatic_target_allowed(target) and unit._weapon_domain_valid(target)
	var disk_drain := false
	var effective_range := unit.attack_range
	if valid and unit.unit_id == "DISK":
		var disk_weapon: Dictionary = unit._weapon_for_target(target)
		if disk_weapon.get("name", "") == "DiskDrain":
			disk_drain = true
			effective_range = float(disk_weapon.get("range", effective_range))
	var target_dist: float = (CommandoCombat.distance_to(unit, target) if disk_drain else unit.position.distance_to(target.position)) if valid else INF
	var in_range: bool = valid and target_dist <= effective_range and target_dist >= unit.min_range
	# Retaliation can establish a pursuit origin even without a later chase.
	# Ordinary air pursuit is read-only; ask it only when its answer matters.
	var pursuing: bool = valid and unit._can_pursue_attacker(target, effective_range)
	if valid and not pursuing and (unit.unit_id == "ZEP" or disk_drain or (not unit.attack_ordered and ((unit.has_move_order and not unit.attack_move) or (not in_range and not unit.hold_position)))):
		pursuing = preload("res://scripts/units/ai_engagement.gd").air_pursuit(unit,target,true)
	if valid and (unit.attack_ordered or unit.attack_move or not unit.has_move_order or pursuing):
		if unit.unit_id=="ZEP" and (in_range or unit.attack_ordered or pursuing) and not unit.hold_position and unit.position.distance_to(target.position)>8.0:
			travel(target.position,delta)
			return
		if disk_drain and not unit.hold_position and unit.position.distance_to(target.position) > 16.0:
			travel(target.position, delta, 14.0)
			return
		if in_range:
			face(target.position, delta)
			unit.velocity = unit.velocity.move_toward(Vector2.ZERO, acceleration * delta)
			unit._move_water_safe()
			if unit.attack_ordered: unit.has_move_order = false
			return
		if not unit.hold_position and (unit.attack_ordered or pursuing):
			var away: Vector2 = target.position.direction_to(unit.position)
			var approach: Vector2 = target.position + away * maxf(unit.min_range + 12.0, effective_range * 0.75)
			travel(approach, delta)
			return
	if unit.patrolling and unit.patrol_points.size() == 2 and not unit.has_move_order:
		unit.patrol_index = 1 - unit.patrol_index
		unit.order_move(unit.patrol_points[unit.patrol_index], true)
	if unit.has_move_order:
		if travel(unit.move_target, delta):
			unit.has_move_order = false
			unit.attack_ordered = false
			unit._advance_queue()
	else:
		unit.velocity = unit.velocity.move_toward(Vector2.ZERO, acceleration * delta)
		unit._move_water_safe()
