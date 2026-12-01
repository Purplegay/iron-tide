extends Node2D
## Saved gameplay records + disposable renderer. All motion uses 15-tick YR units.
const Rules = preload("res://scripts/core/yr_death_rules.gd")
const Blast = preload("res://scripts/core/yr_death_combat.gd")
const Fx = preload("res://scripts/core/yr_death_fx.gd")
const KEY := "yr_vehicle_debris"
const PX_PER_LEPTON := 55.0 / 256.0
static var _meta_cache: Dictionary = {}
static var _gravity_accel: float = -1.0
var world
var textures: Dictionary = {}
var _had_drawn := false

static func _get_gravity_accel() -> float:
	if _gravity_accel < 0.0:
		_gravity_accel = float(Rules.data().gravity) * PX_PER_LEPTON * 225.0
	return _gravity_accel

static func _meta_for(id: String, shp: bool) -> Dictionary:
	var mkey := ("s:" if shp else "v:") + id
	var cached = _meta_cache.get(mkey)
	if cached != null: return cached
	var art: Dictionary = Rules.data().get("animations" if shp else "voxels")[id]
	var raw: Dictionary = art.raw
	var trailer := str(raw.get("traileranim", "")).to_upper()
	var expire := str(raw.get("expireanim", "")).to_upper()
	var sz := Vector2(float(art.cell[0]), float(art.cell[1]))
	var org := sz * 0.5 if shp else Vector2(float(art.origin[0]), float(art.origin[1]))
	var m := {
		"trailer": trailer,
		"has_trailer": not trailer.is_empty(),
		"trailer_sep": maxf(1.0, float(raw.get("trailerseperation", 2))) / 15.0,
		"duration": maxf(1.0, float(raw.get("duration", 75))) / 15.0,
		"elasticity": clampf(float(raw.get("elasticity", 0)), 0.0, 1.0),
		"expire": expire,
		"has_expire": not expire.is_empty(),
		"damage": float(raw.get("damage", 0)),
		"warhead": str(raw.get("warhead", "")),
		"count": int(art.get("count", 1)),
		"rects": art.rects,
		"size": sz,
		"origin": org,
	}
	_meta_cache[mkey] = m
	return m

static func rng_for(world) -> RandomNumberGenerator:
	if not world.allied_state.has("yr_debris_rng"):
		var rng := RandomNumberGenerator.new(); rng.randomize()
		world.allied_state.yr_debris_rng = rng
	return world.allied_state.yr_debris_rng

static func restore(world):
	var visual = world.effects_root.get_node_or_null("YrVehicleDebris")
	if visual == null:
		visual = load("res://scripts/core/yr_vehicle_debris.gd").new()
		visual.name = "YrVehicleDebris"; visual.world = world
		visual.z_as_relative = false; visual.z_index = DepthLayers.FX
		visual.add_to_group("per_piece_fog_visibility")
		world.effects_root.add_child(visual)
	return visual

static func spawn(unit) -> void:
	var building: bool = unit is Building
	var row := Rules.type_data(unit.building_id if building else unit.unit_id)
	var world = unit.battle if building else unit._battle_world()
	if world == null: return
	spawn_at(world,row,unit.global_position,unit.side,0.0 if building else unit._visual_lift(),building)

static func spawn_at(world, row: Dictionary, point: Vector2, side: String, height: float, building: bool) -> void:
	if row.get("native_category", "") not in ["VehicleTypes", "AircraftTypes", "BuildingTypes"]: return
	var rng := rng_for(world)
	var maximum := clampi(int(row.get("maxdebris", 0)), 0, 32)
	# An intercepted V3 or Dread missile always sheds at least one original scrap voxel.
	var minimum := int(row.get("mindebris", 0))
	if Rules.flag(row, "missilespawn"): minimum = maxi(minimum, 1)
	var count := rng.randi_range(clampi(minimum, 0, maximum), maximum)
	var damages := str(row.get("debrisdamages", "yes")).to_lower() not in ["no", "false", "0"]
	if building:
		var animations := Rules.names(row, "debrisanims")
		if animations.is_empty(): animations = Rules.names(row, "debrisanim")
		animations.assign(animations.filter(func(id): return Rules.data().animations.has(id)))
		if animations.is_empty(): return
		for i in count: launch(world, animations[rng.randi_range(0, animations.size()-1)], point, side, 12.0, damages, "shp")
		return
	var declared := Rules.names(row, "debristypes")
	var caps := str(row.get("debrismaximums", "")).split(",")
	var used := {}
	var defaults := Rules.names(Rules.data().general, "explosivevoxeldebris" if Rules.flag(row, "explodes") else "scrapvoxeldebris")
	for i in count:
		var eligible: Array[String] = []
		for n in declared.size():
			if n < caps.size() and int(used.get(declared[n], 0)) < int(caps[n]) and Rules.data().voxels.has(declared[n]): eligible.append(declared[n])
		if eligible.is_empty(): eligible.assign(defaults.filter(func(id): return Rules.data().voxels.has(id)))
		if eligible.is_empty(): continue
		var id: String = eligible[rng.randi_range(0, eligible.size() - 1)]
		used[id] = int(used.get(id, 0)) + 1
		launch(world, id, point, side, maxf(8.0, height), damages)

static func launch(world, id: String, point: Vector2, side: String, height := 8.0, damages := true, kind := "vxl") -> Dictionary:
	var entry: Dictionary = Rules.data().get("animations" if kind == "shp" else "voxels", {}).get(id, {})
	if entry.is_empty(): return {}
	var raw: Dictionary = entry.raw
	var rng := rng_for(world)
	var speed := float(raw.get("maxxyvel", 0)) * PX_PER_LEPTON * 15.0
	var state := {"id": id, "kind": kind, "point": point, "side": side, "age": 0.0, "lift": height, "damages": damages,
		"velocity": Vector2.from_angle(rng.randf_range(0.0, TAU)) * rng.randf_range(0.35, 1.0) * speed,
		"vz": rng.randf_range(float(raw.get("minzvel", 0)), float(raw.get("maxzvel", raw.get("minzvel", 0)))) * PX_PER_LEPTON * 15.0,
		"spin": rng.randf_range(float(raw.get("minangularvelocity", 0)), float(raw.get("maxangularvelocity", 0))) * PI / 180.0 * 15.0,
		"phase": rng.randf_range(0.0, TAU), "facing": rng.randi_range(0, 15), "bounces": 0, "next_smoke": 0.0}
	var rates := str(raw.get("randomrate", "900,900")).split(",")
	state.fps = rng.randf_range(float(rates[0]), float(rates[-1])) / 60.0
	if not world.allied_state.has(KEY): world.allied_state[KEY] = []
	world.allied_state[KEY].append(state)
	restore(world)
	return state

func _physics_process(delta: float) -> void:
	if not is_instance_valid(world): queue_free(); return
	if world.paused or world.ended or get_tree().paused: return
	var states = world.allied_state.get(KEY)
	if states == null or (states as Array).is_empty():
		if _had_drawn:
			_had_drawn = false
			queue_redraw()
		return
	# Keep integration stable on slow frames; gameplay never depends on visibility.
	var remaining := delta
	while remaining > 0.000001:
		var step := minf(remaining, 1.0 / 60.0)
		advance(step)
		remaining -= step
		if (states as Array).is_empty():
			break
	_had_drawn = not (states as Array).is_empty()
	queue_redraw()

func advance(delta: float) -> void:
	var states_var = world.allied_state.get(KEY)
	if states_var == null: return
	var states: Array = states_var
	var n := states.size()
	if n == 0: return
	var grav_step := _get_gravity_accel() * delta
	# Damage can append debris through a chain explosion. Only process items
	# present at the start of this substep (indices < n) in original order.
	var i := 0
	while i < n:
		var state: Dictionary = states[i]
		var shp: bool = state.get("kind", "vxl") == "shp"
		var meta: Dictionary = _meta_for(str(state.id), shp)
		var age: float = float(state.age) + delta
		state.age = age
		state.point = (state.point as Vector2) + (state.velocity as Vector2) * delta
		var vz: float = float(state.vz) - grav_step
		state.vz = vz
		var lift: float = float(state.lift) + vz * delta
		state.lift = lift
		if meta.has_trailer and age >= float(state.get("next_smoke", 0.0)):
			var smoke = Fx.play(world, state.point, meta.trailer)
			if smoke != null: smoke.lift = maxf(0.0, lift)
			state.next_smoke = age + float(meta.trailer_sep)
		var expired: bool = age >= float(meta.duration)
		var impact: bool = lift <= 0.0
		if not expired and not impact:
			i += 1
			continue
		var elasticity: float = meta.elasticity
		var water: bool = world.in_water_world(state.point)
		if impact and not expired and not water and elasticity > 0.0 and absf(vz) > 12.0 and int(state.bounces) < 8:
			state.lift = 0.0
			state.vz = absf(vz) * elasticity
			state.velocity = (state.velocity as Vector2) * elasticity
			state.bounces = int(state.bounces) + 1
			i += 1
			continue
		states.remove_at(i) # Consumption precedes any reentrant damage callbacks.
		n -= 1
		if water: continue
		if meta.has_expire: Fx.play(world, state.point, meta.expire)
		# ExpireAnim already supplies the original impact; do not layer a second blast.
		if state.damages: Blast.queue_blast(world, state.point, state.side, float(meta.damage), meta.warhead, "", false)

func _draw() -> void:
	var states_var = world.allied_state.get(KEY)
	if states_var == null: return
	var states: Array = states_var
	if states.is_empty(): return
	Iso.begin(self)
	draw_set_transform(Vector2.ZERO, Iso.eff_angle(), Iso.up())
	for state in states:
		if not world.position_visible_to("ally", state.point): continue
		var shp: bool = state.get("kind", "vxl") == "shp"
		var sid: String = str(state.id)
		var meta: Dictionary = _meta_for(sid, shp)
		var texture: Texture2D = textures.get(sid)
		if texture == null:
			texture = load("res://assets/ra2/death/" + sid + ".png")
			textures[sid] = texture
		var pose := posmod(int((float(state.phase) + float(state.spin) * float(state.age)) / TAU * 8.0), 8)
		var frame := posmod(int(float(state.age) * float(state.fps)), int(meta.count)) if shp else pose * 16 + int(state.facing)
		var rect: Dictionary = meta.rects[frame]
		var point := Iso.dir(state.point)
		draw_ellipse_shadow(point, 3.0)
		var size: Vector2 = meta.size
		var origin: Vector2 = meta.origin
		draw_texture_rect_region(texture, Rect2(point - origin - Vector2(0.0, maxf(0.0, float(state.lift))), size), Rect2(rect.x, rect.y, rect.w, rect.h))

func draw_ellipse_shadow(point: Vector2, radius: float) -> void:
	draw_circle(point, radius, Color(0, 0, 0, 0.2))
