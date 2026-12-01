extends RefCounted
const _COUNTERS = preload("res://scripts/world/battle_call_counters.gd")
## Independent continuous-map adapter for the YR DMisl/V3/CMisl rules. Positions and lift use world pixels.
const Native = preload("res://scripts/world/special_rules.gd")
const TICKS := 15.0
const SMOKE_FRAME := 3 # V3TRAIL has three bright frames followed by cooling smoke.
const LEPTON := Ra2Damage.PX_PER_CELL / 256.0
# artmd.ini [DRED] PrimaryFireFLH, with alternate port/starboard rails.
const RAIL := Vector3(30, 43, 92)
const V3_FLIGHT_KEYS := ["v3rocketpauseframes", "v3rockettiltframes", "v3rocketpitchfinal", "v3rocketacceleration", "v3rocketturnrate", "v3rocketbodylength", "v3rocketpitchinitial", "v3rocketraiserate"]
const DREAD_FLIGHT_KEYS := ["dmislpauseframes", "dmisltiltframes", "dmislpitchfinal", "dmislacceleration", "dmislturnrate", "dmislbodylength", "dmislpitchinitial", "dmislraiserate"]
const SOCKET_PATH := "res://assets/ra2/vxl/missile_launch_sockets.json"
const V3_YAW_BLEND_SECONDS := 0.35
const CMISL_TUBE_DEPTH := 26.0
static var _socket_cache: Dictionary = {}

static func _sockets() -> Dictionary:
	if _socket_cache.is_empty():
		var parsed = JSON.parse_string(FileAccess.get_file_as_string(SOCKET_PATH))
		if parsed is Dictionary: _socket_cache = parsed
	return _socket_cache

static func pitch_art(unit_id: String) -> Dictionary:
	var missiles: Dictionary = _sockets().get("missiles", {})
	if not missiles.has(unit_id): return {}
	return RA2Art.art(str(missiles[unit_id].get("atlas", unit_id + "_pitch")))

static func has_pitch_atlas(unit_id: String) -> bool:
	return not pitch_art(unit_id).is_empty()

static func pitch_index(unit_id: String, pitch_rad: float) -> int:
	var meta: Dictionary = _sockets().get("missiles", {}).get(unit_id, {})
	var pitches: Array = meta.get("pitches", [])
	if pitches.is_empty(): return 0
	var deg := rad_to_deg(pitch_rad)
	var best := 0
	var best_err := INF
	for i in pitches.size():
		var err := absf(float(pitches[i]) - deg)
		if err < best_err:
			best_err = err
			best = i
	return best

static func pivot_pixel(unit_id: String) -> Vector2:
	var piv: Array = _sockets().get("missiles", {}).get(unit_id, {}).get("pivot", [0.0, 0.0])
	return Vector2(float(piv[0]), float(piv[1])) if piv.size() == 2 else Vector2.ZERO

static func missile_pitch(missile) -> float:
	var state: Dictionary = missile.special.get("flight", {})
	if missile.unit_id == "CMISL":
		return float(state.get("pitch", PI * 0.5))
	return float(state.get("pitch", 0.0))

static func visual_heading(missile) -> float:
	if missile.unit_id != "V3ROCKET": return missile.hull_angle
	var state: Dictionary = missile.special.get("flight", {})
	if state.get("phase", "") != "boost" or not state.has("rail_heading"):
		return missile.hull_angle
	var rules: Dictionary = Native.data().general
	var release_t := (float(rules.get(V3_FLIGHT_KEYS[0], 0)) + float(rules.get(V3_FLIGHT_KEYS[1], 60))) / TICKS
	var since_release := maxf(0.0, float(state.get("elapsed", release_t)) - release_t)
	if since_release >= V3_YAW_BLEND_SECONDS: return missile.hull_angle
	return lerp_angle(float(state.rail_heading), missile.hull_angle, smoothstep(0.0, V3_YAW_BLEND_SECONDS, since_release))

static func sprite_frame(missile, art: Dictionary) -> int:
	var facing: int = missile._sprite_facing(art, visual_heading(missile))
	return pitch_index(missile.unit_id, missile_pitch(missile)) * int(art.get("facings", 32)) + facing

static func sprite_rect(missile, art: Dictionary, sc: float) -> Rect2:
	return Rect2(exhaust_offset(missile) - pivot_pixel(missile.unit_id) * sc, RA2Art.frame_size(art) * sc)

static func tube_clip_y(missile) -> float:
	if missile.unit_id != "CMISL": return INF
	var state: Dictionary = missile.special.get("flight", {})
	if state.is_empty(): return INF
	var windup := float(state.get("windup", 1.33))
	if float(state.get("elapsed", 0.0)) >= windup + 0.12: return INF
	var source = state.get("source")
	if not AlliedAbilities.alive(source): return INF
	var slot := int(state.get("tube_slot", 0))
	var sock := carrier_socket(missile, source._ra2, source.radius, source.hull_angle, slot)
	return (Iso.dir(source.position - missile.position) + sock).y

static func spawn_takeoff_fx(world, missile) -> void:
	if world == null or not world.position_visible_to("ally", missile.position): return
	var fx = Ra2Fx.play(world.effects_root, missile.position, "V3TAKOFF")
	if fx != null:
		fx.z_index = DepthLayers.AIR
		fx.draw_offset = exhaust_offset(missile)

static func mount(ship, rail: float) -> Vector2:
	var forward := Vector2.from_angle(ship.hull_angle)
	if ship.unit_id == "V3": return ship.position - forward * 160.0 * LEPTON # V3.PrimaryFireFLH=-160,0,75
	return ship.position + (forward * RAIL.x + forward.orthogonal() * rail * RAIL.y) * LEPTON

# Pick a reachable firing position on water, even when the ordered target is on land.
static func firing_position(ship, target) -> Vector2:
	var world = ship._battle_world()
	if world == null or world.path_service == null: return Vector2.INF
	var reach := OpenTopped.command_range(ship, target)
	var original: float = ship.position.distance_to(target.position)
	var nearest := Vector2.INF
	var best := INF
	var axis: float = target.position.direction_to(ship.position).angle()
	var pad := PathService.CELL
	for radius in [clampf(original,ship.min_range + pad,reach - pad), (reach + ship.min_range) * 0.5]:
		for i in 32:
			var point: Vector2 = target.position + Vector2.from_angle(axis + i * TAU / 32.0) * float(radius)
			if point.x < 0 or point.y < 0 or point.x >= world.map_size or point.y >= world.map_size or not world.on_water(point): continue
			var d: float = ship.position.distance_squared_to(point)
			if d < best and world.path_service.same_zone(ship.position,point,true):
				best = d
				nearest = point
	return nearest

static func prepare(missile, ship, rail: float) -> void:
	var state: Dictionary = missile.special.flight
	state.rail = rail
	state.phase = "rack"
	var v3: bool = missile.unit_id == "V3ROCKET"
	state.pitch = deg_to_rad(90.0 * Native.general("V3RocketPitchInitial" if v3 else "DMislPitchInitial",0))
	state.speed = 0.0
	missile.hull_angle = ship.hull_angle
	if v3:state.rail_heading=ship.hull_angle
	missile.logistics.air_lift = (75.0 if v3 else RAIL.z) * LEPTON

static func advance(missile, state: Dictionary, delta: float) -> bool:
	var _call_log_scope = _COUNTERS.enter(61) if _COUNTERS.owner != 0 else null
	var v3: bool = missile.unit_id == "V3ROCKET"
	# Read live rules once per integration call; no cross-frame config cache.
	var rules: Dictionary = Native.data().general
	var keys: Array = V3_FLIGHT_KEYS if v3 else DREAD_FLIGHT_KEYS
	var row: Dictionary = GameData.ra2_source_units[missile.unit_id]
	var pause := float(rules.get(keys[0],20))
	var tilt := float(rules.get(keys[1],60))
	var launch_pitch := deg_to_rad(90.0 * float(rules.get(keys[2],0.5)))
	var acceleration := float(rules.get(keys[3],0.8)) * LEPTON
	# Missile locomotor Speed is a percentage of a cell per tick. Acceleration
	# and BodyLength are already in leptons (ObjectRules / MissileLocomotor).
	var top_speed := minf(100.0, float(row.speed)) * Ra2Damage.PX_PER_CELL / 100.0
	var yaw_rate := deg_to_rad(float(row.extra.ROT))
	var pitch_rate := float(rules.get(keys[4],0.08))
	var nose := float(rules.get(keys[5],128)) * LEPTON * 0.5
	var previous_tick := floori(state.elapsed * TICKS / 2.0)
	var ticks := delta * TICKS
	var just_launched := false
	while ticks > 0.00001:
		if _COUNTERS.owner != 0: _COUNTERS.iterations(61, 1)
		# Rack and flight consume the same rule ticks; substep to preserve the trajectory.
		var step := minf(1.0, ticks)
		ticks -= step
		state.elapsed += step / TICKS
		if state.phase == "rack":
			if not AlliedAbilities.alive(state.source):
				AlliedAbilities.consume(missile)
				return false
			var raised := clampf(state.elapsed * TICKS - pause, 0.0, tilt)
			missile.position = mount(state.source,state.rail)
			missile.hull_angle = state.source.hull_angle
			state.pitch = lerpf(deg_to_rad(90.0 * float(rules.get(keys[6],0))), launch_pitch, raised / tilt)
			missile.logistics.air_lift = ((75.0 if v3 else RAIL.z) + raised * float(rules.get(keys[7],1))) * LEPTON
			if raised >= tilt:
				state.phase = "boost"
				just_launched = true
				Ra2Sfx.play("V3Attack" if v3 else "DreadnoughtAttack", missile.position)
				if v3:
					state.rail_heading=missile.hull_angle
					state.release_lift=missile.logistics.air_lift
					missile.hull_angle = missile.position.direction_to(state.aim).angle()
			continue
		var to_aim: Vector2 = state.aim - missile.position
		var height: float = missile.logistics.air_lift
		state.speed = minf(top_speed, state.speed + acceleration * step)
		if state.phase == "boost" and height >= float(state.altitude):
			if v3:
				state.phase = "curve"
				state.curve_start = missile.position
				state.curve_height = height
				state.curve_pitch = state.pitch
				state.curve_t = 0.0
			else: state.phase = "cruise"
		if state.phase == "curve":
			if advance_curve(missile, state, state.speed * step, nose): return true
			continue
		if state.phase == "cruise" and to_aim.length() <= height: state.phase = "dive"
		if state.phase != "boost":
			missile.hull_angle = rotate_toward(missile.hull_angle, to_aim.angle(), yaw_rate * step)
			var desired := -atan2(height,to_aim.length()) if state.phase == "dive" else 0.0
			state.pitch = move_toward(state.pitch, desired, pitch_rate * step)
		var travel: float = state.speed * step
		if state.phase == "dive" and Vector2(to_aim.length(),height).length() <= nose + travel:
			missile.position = state.aim
			missile.logistics.air_lift = 0.0
			return true
		missile.position += Vector2.from_angle(missile.hull_angle) * cos(state.pitch) * travel
		missile.logistics.air_lift = maxf(0.1, height + sin(state.pitch) * travel)
	var world = missile._battle_world()
	if just_launched and world != null:
		spawn_takeoff_fx(world, missile)
	if state.phase != "rack" and floori(state.elapsed * TICKS / 2.0) > previous_tick:
		if world != null and world.position_visible_to("ally",missile.position):
			if state.get("weapon_look")=="reentry":
				var exhaust:=exhaust_offset(missile)
				Effects.Looks.Signature.spawn(world.effects_root,missile.position,"meteor_smoke",0.0,exhaust)
				return false
			var smoke = Ra2Fx.play(world.effects_root, missile.position, "V3TRAIL")
			if smoke != null:
				smoke.z_index = DepthLayers.AIR - 1
				smoke.draw_offset = exhaust_offset(missile)
				smoke.start_at_frame(SMOKE_FRAME)
	return false

# V3RocketLazyCurve uses a smooth terminal arc, tangent to the boost leg.
# Work in the vertical plane through the aim; persist only scalar/vector state.
static func advance_curve(missile, state: Dictionary, travel: float, nose: float) -> bool:
	var start: Vector2 = state.curve_start
	var range_px := start.distance_to(state.aim)
	var a := Vector2(0, state.curve_height)
	var b := a + Vector2(range_px / 3.0, range_px / 3.0 * tan(state.curve_pitch))
	var c := Vector2(range_px * 0.85, b.y)
	var end := Vector2(range_px, 0)
	var t: float = state.curve_t
	t = minf(1.0, t + travel / maxf(1.0, a.bezier_derivative(b,c,end,t).length()))
	state.curve_t = t
	var p := a.bezier_interpolate(b,c,end,t)
	var tangent := a.bezier_derivative(b,c,end,t)
	state.pitch = tangent.angle()
	missile.position = start + start.direction_to(state.aim) * p.x
	missile.logistics.air_lift = p.y
	if end.distance_to(p) > nose: return false
	missile.position = state.aim
	missile.logistics.air_lift = 0
	return true

static func pose(missile, lift: float) -> Transform2D:
	if has_pitch_atlas(missile.unit_id): return Transform2D.IDENTITY
	var pitch: float = missile.special.get("flight",{}).get("pitch",0.0)
	var flat := Iso.dir(Vector2.from_angle(missile.hull_angle))
	var angle := flat.angle_to(flat * cos(pitch) + Vector2.UP * sin(pitch))
	var pivot := Vector2(0,-lift)
	var transform:=Transform2D(angle,pivot - pivot.rotated(angle))
	if missile.unit_id!="V3ROCKET":return transform
	var state:Dictionary=missile.special.get("flight",{})
	if state.get("phase","") not in ["rack","boost"]:return transform
	var source=state.get("source")
	var on_rail:bool=state.phase=="rack"
	var heading:float=source.hull_angle if on_rail and AlliedAbilities.alive(source) else state.get("rail_heading",missile.hull_angle)
	var radius:float=source.radius if AlliedAbilities.alive(source) else GameData.get_unit("V3").radius
	var socket:=tail_pixel(missile,RA2Art.art("V3"),radius,heading)
	var rail_ground:=Iso.dir(-Vector2.from_angle(heading)*160.0*LEPTON)
	var nozzle:=tail_pixel(missile,missile._ra2,missile.radius,missile.hull_angle)+pivot
	var bind_lift:float=lift if on_rail else state.get("release_lift",(75.0+Native.general("V3RocketTiltFrames",60)*Native.general("V3RocketRaiseRate",1))*LEPTON)
	var rise:=maxf(0,lift-bind_lift)
	var correction:=1.0-smoothstep(0.0,Native.general("V3RocketBodyLength",256)*LEPTON,rise)
	transform.origin+=(socket-rail_ground+Vector2.UP*rise-transform*nozzle)*correction
	return transform

# Draw the flame with the missile on every redraw, including between smoke puffs.
static func draw_exhaust(missile) -> void:
	var state:Dictionary = missile.special.get("flight", {})
	if missile.unit_id == "CMISL":
		if float(state.get("elapsed", 0.0)) < float(state.get("windup", 1.33)): return
	elif state.get("phase","rack") == "rack":
		return
	var tail := exhaust_offset(missile)
	if state.get("weapon_look")=="reentry" and state.get("phase","") in ["curve","dive"]:
		var heat:=smoothstep(0.0,0.42,-float(state.pitch))
		if heat>0:
			var nose := nose_offset(missile)
			Effects.Looks.Signature.missile_heat(missile,nose,tail.direction_to(nose),heat,state.elapsed)
	var trail := RA2Art.fx("V3TRAIL")
	if trail.is_empty(): return
	var frame := floori(float(state.elapsed) * float(trail.fps)) % SMOKE_FRAME
	var size:Vector2 = trail.cell
	missile.draw_texture_rect_region(trail.tex, Rect2(tail - size * 0.5, size), RA2Art.fx_rect(trail,frame))

static func nose_offset(missile) -> Vector2:
	var tail := exhaust_offset(missile)
	var meta: Dictionary = _sockets().get("missiles", {}).get(missile.unit_id, {})
	var rel_table: Array = meta.get("nose_rel", [])
	if not rel_table.is_empty():
		var art := pitch_art(missile.unit_id)
		var p_idx := pitch_index(missile.unit_id, missile_pitch(missile))
		var f: int = missile._sprite_facing(art if not art.is_empty() else missile._ra2, visual_heading(missile))
		var pair: Array = rel_table[p_idx][f]
		return tail + Vector2(float(pair[0]), float(pair[1])) * Unit.RA2_SPRITE_SCALE
	var lift: float = missile.logistics.air_lift
	return pose(missile, lift) * (end_pixel(missile, missile._ra2, missile.radius, missile.hull_angle, true) + Vector2.UP * lift)

static func exhaust_offset(missile) -> Vector2:
	var lift: float = missile.logistics.air_lift
	if not has_pitch_atlas(missile.unit_id):
		return pose(missile, lift) * (tail_pixel(missile, missile._ra2, missile.radius, missile.hull_angle) + Vector2.UP * lift)
	var state: Dictionary = missile.special.get("flight", {})
	if missile.unit_id == "CMISL":
		var windup := float(state.get("windup", 1.33))
		var elapsed := float(state.get("elapsed", 0.0))
		var source = state.get("source")
		if AlliedAbilities.alive(source):
			var slot := int(state.get("tube_slot", 0))
			var sock := carrier_socket(missile, source._ra2, source.radius, source.hull_angle, slot)
			var tube_screen := Iso.dir(source.position - missile.position) + sock
			if elapsed < windup:
				var raising := clampf(elapsed / maxf(0.01, windup), 0.0, 1.0)
				return tube_screen + Vector2.DOWN * (CMISL_TUBE_DEPTH * (1.0 - raising))
			var since := elapsed - windup
			var blend := smoothstep(0.0, 0.35, since)
			if blend < 1.0:
				var rise := maxf(0.0, lift - 16.0)
				return (tube_screen + Vector2.UP * rise).lerp(Vector2(0.0, -lift), blend)
		return Vector2(0.0, -lift)
	var phase: String = str(state.get("phase", ""))
	if phase == "rack" or phase == "boost":
		var v3: bool = missile.unit_id == "V3ROCKET"
		var source = state.get("source")
		var slot := int(state.get("rack_slot", 0 if float(state.get("rail", 1.0)) >= 0.0 else 1))
		var carrier_id := "V3" if v3 else "DRED"
		var heading: float = source.hull_angle if (phase == "rack" and AlliedAbilities.alive(source)) else float(state.get("rail_heading", source.hull_angle if AlliedAbilities.alive(source) else missile.hull_angle))
		var source_art: Dictionary = source._ra2 if AlliedAbilities.alive(source) else RA2Art.art("V3WO" if v3 else "DREDWO")
		var source_radius: float = source.radius if AlliedAbilities.alive(source) else float(GameData.get_unit(carrier_id).radius)
		var sock := carrier_socket(missile, source_art, source_radius, heading, slot)
		var rail_ground := Iso.dir(source.position - missile.position) if (phase == "rack" and AlliedAbilities.alive(source)) else -Iso.dir(mount_offset(carrier_id, heading, float(state.get("rail", 1.0))))
		if phase == "rack":
			return rail_ground + sock
		var bind_lift: float = float(state.get("release_lift", ((75.0 if v3 else RAIL.z) + Native.general("V3RocketTiltFrames" if v3 else "DMislTiltFrames", 60) * Native.general("V3RocketRaiseRate" if v3 else "DMislRaiseRate", 1)) * LEPTON))
		var rise := maxf(0.0, lift - bind_lift)
		var body_len := Native.general("V3RocketBodyLength" if v3 else "DMislBodyLength", 256 if v3 else 128) * LEPTON
		var correction := 1.0 - smoothstep(0.0, body_len, rise)
		var rail_anchor := rail_ground + sock + Vector2.UP * rise
		return Vector2(0.0, -lift).lerp(rail_anchor, correction)
	return Vector2(0.0, -lift)

static func mount_offset(carrier_id: String, heading: float, rail: float) -> Vector2:
	var forward := Vector2.from_angle(heading)
	if carrier_id == "V3": return -forward * 160.0 * LEPTON
	return (forward * RAIL.x + forward.orthogonal() * rail * RAIL.y) * LEPTON

static func carrier_socket(missile, art: Dictionary, radius: float, heading: float, slot: int = 0) -> Vector2:
	if art.is_empty(): return Vector2.ZERO
	var key := str(art.get("key", ""))
	var carrier: Dictionary = _sockets().get("carriers", {}).get(key, {})
	if not carrier.is_empty():
		var slots: Array = carrier.get("sockets", [])
		if not slots.is_empty():
			var idx := clampi(slot, 0, slots.size() - 1)
			var count := int(art.facings)
			var frame: int = missile._sprite_facing(art, heading)
			var pair: Array = slots[idx][frame]
			var rect := RA2Art.draw_rect(art, radius, range(count), 0.0, Unit.RA2_SPRITE_SCALE)
			return rect.position + Vector2(float(pair[0]), float(pair[1])) * Unit.RA2_SPRITE_SCALE
	return end_pixel(missile, art, radius, heading)

# On the loaded truck only the remapped missile fins identify the rail. On
# a free missile the dark nozzle extends beyond those fins: use its silhouette.
static func tail_pixel(missile,art:Dictionary,radius:float,heading:float) -> Vector2:
	var key := str(art.get("key", ""))
	if _sockets().get("carriers", {}).has(key):
		return carrier_socket(missile, art, radius, heading, 0)
	return end_pixel(missile,art,radius,heading)

static func end_pixel(missile,art:Dictionary,radius:float,heading:float,nose:=false) -> Vector2:
	if art.is_empty():return Vector2.ZERO
	var count:=int(art.facings)
	var frame:int=missile._sprite_facing(art,heading)
	var cache:Dictionary=art.get_or_add("missile_nose_pixels" if nose else "v3_tail_pixels",{})
	if cache.has(frame):return cache[frame]
	var rect:=RA2Art.draw_rect(art,radius,range(count),0.0,Unit.RA2_SPRITE_SCALE)
	var src:=Rect2i(RA2Art.src_rect(art,frame))
	var img:Image=RA2Art.sprite_image(art)
	if img==null:return rect.get_center()
	var az:=PI*0.25-(frame-int(art.get("facing_offset",0)))*TAU/count
	var forward:=Vector2(sin(az),-0.5*cos(az)).normalized()
	if nose:forward=-forward
	var loaded_truck:bool=art.get("key")=="V3"
	var aft:=INF
	var marked:=PackedVector2Array()
	for y in src.size.y:
		for x in src.size.x:
			var c:=img.get_pixel(src.position.x+x,src.position.y+y)
			if c.a<0.5:continue
			if loaded_truck and (c.b<=c.r*1.2 or c.b<=c.g*1.05):continue
			var pt:=Vector2(x+0.5,y+0.5)
			aft=minf(aft,pt.dot(forward))
			marked.append(pt)
	var sum:=Vector2.ZERO
	var n:=0
	for pt in marked:
		if pt.dot(forward)<=aft+2.0:
			sum+=pt;n+=1
	cache[frame]=rect.position+sum/float(n)*Unit.RA2_SPRITE_SCALE if n>0 else rect.get_center()
	return cache[frame]
