extends RefCounted
const PROFILE := "res://assets/ra2/american_paradrop.json"
static var rules: Dictionary = {}

static func profile() -> Dictionary:
	if rules.is_empty(): rules = JSON.parse_string(FileAccess.get_file_as_string(PROFILE))
	return rules

static func configure(field) -> void:
	if field.building_id in ["GAAIRC", "AMRADR"] and field.battle.mission.get("id") in ["yr_hollywood", "yr_deja_vu"]:
		field.special.american_airfield = false
		if field.sw_type() == "AmerParaDrop":
			field.superweapon = {}
			field._sw_charge = 0.0
			field._sw_was_ready = false
		return
	if field.building_id != "GAAIRC" or field.special.has("american_airfield"): return
	# The shared airport model stands for AMRADR only when built by Americans.
	field.special.american_airfield = field.battle._countries.get(field.side, "") == "Americans" and not field.special.get("has_been_captured", false)
	if field.special.american_airfield: field.superweapon = profile().duplicate(true)

static func valid_zone(world, point: Vector2) -> bool:
	return point.is_finite() and Rect2(Vector2.ZERO,Vector2.ONE*world.map_size).has_point(point) and not world.in_water_world(point) and not world.path_service.is_blocked(point)

static func _start_drop(world, side: String, point: Vector2, infantry: String, count: int, story_tags: Dictionary = {}) -> bool:
	if not valid_zone(world, point) or count <= 0: return false
	var dir := 1 if point.x > world.map_size * 0.5 else -1
	var start := Vector2(0 if dir == 1 else world.map_size, point.y)
	var plane = world.spawn_unit(str(profile().plane), side, start)
	if plane == null: return false
	plane.special.para_target = point
	plane.special.para_count = count
	plane.special.para_infantry = infantry
	plane.special.para_left = count
	if not story_tags.is_empty():
		plane.special.para_story_tags=story_tags.duplicate()
		var house_changed := false
		for key: String in ["allied_first_room", "allied_finale_room", "head_games_wing", "time_shift_native_house", "expedition_wave_arrival", "expedition_reinforcement_paint"]:
			if story_tags.has(key):
				plane.special[key] = story_tags[key]
				house_changed = true
		if house_changed: plane.refresh_house_color()
	plane.special.para_dir = dir
	plane.hull_angle = 0.0 if dir == 1 else PI
	plane.logistics.air_lift = 1.0
	return true

static func launch(field, point: Vector2) -> bool:
	var world = field.battle
	var infantry := str(field.superweapon.infantry)
	if field.sw_type() == "ParaDrop" and field.side == "enemy" and world.enemy_faction == "yuri": infantry = "INIT"
	return _start_drop(world, field.side, point, infantry, int(field.superweapon.count))

# Mission scripts use the same aircraft, chute and landing rules as a real
# paradrop, but do not require a constructed superweapon building.
static func launch_story(world, point: Vector2, infantry: String, count: int, entry := Vector2.INF, tags: Dictionary = {}, side: String = "ally") -> bool:
	if not _start_drop(world, side, point, infantry, count, tags): return false
	if entry.is_finite():
		var plane = world.units.back()
		plane.position = entry
		plane.special.para_approach = not is_equal_approx(entry.y, point.y)
		plane.special.para_dir = 1 if point.x > entry.x else -1
		plane.hull_angle = 0.0 if int(plane.special.para_dir)==1 else PI
		plane.reset_physics_interpolation()
	return true

static func launch_story_manifest(world, point: Vector2, manifest: Array[String], entry: Vector2, tags: Dictionary, side: String = "ally") -> bool:
	if manifest.is_empty() or not launch_story(world,point,manifest[0],manifest.size(),entry,tags,side): return false
	world.units.back().special.para_manifest=manifest.duplicate()
	return true

static func launch_manifest(world, side: String, point: Vector2, manifest: Array[String], entry := Vector2.INF, tags: Dictionary = {}, order_goal := Vector2.INF, elite_tactic := "", drop_span := 0.0) -> bool:
	if not launch_story_manifest(world, point, manifest, entry, tags, side): return false
	var plane = world.units.back()
	if order_goal.is_finite(): plane.special.para_order_goal = order_goal
	if not elite_tactic.is_empty(): plane.special.para_elite_tactic = elite_tactic
	if drop_span > 0.0: plane.special.para_drop_span = drop_span
	return true

static func open_ground(world, at: Vector2, except = null, clearance: float = 9.0) -> Vector2:
	var pad := maxf(9.0, clearance)
	var rings := 4 if pad <= 10.0 else 8
	var step := 28.0 if pad <= 10.0 else maxf(28.0, pad * 1.45)
	var check_buildings := pad > 10.0
	for ring in rings:
		for i in maxi(1, ring * 8):
			var p := at + Vector2.RIGHT.rotated(TAU * i / maxi(1, ring * 8)) * ring * step
			if not valid_zone(world,p): continue
			if check_buildings and world.buildings.any(func(b): return world.actor_alive(b) and Placement.circle_hits_poly(b.footprint_poly(), p, pad, b.position)): continue
			if world.units.any(func(u): return u != except and world.actor_alive(u) and not u.is_air and u.embarked_in == null and u.position.distance_to(p) < u.radius + pad): continue
			return p
	return Vector2.INF

static func fly(plane, delta: float) -> void:
	var world = plane._battle_world()
	if world.paused or world.ended or world.get_tree().paused: return
	var spec := profile()
	var dir := int(plane.special.para_dir)
	var goal: Vector2 = plane.special.para_target
	var radius := float(spec.radius_leptons) * 55.0 / 256.0
	var span := float(plane.special.para_drop_span) if plane.special.has("para_drop_span") else minf(radius, 120.0)
	var count := int(plane.special.get("para_count", spec.count))
	var start_x := clampf(goal.x - span, 16, world.map_size - 2 * span - 16)
	if plane.special.get("para_approach",false):
		var approach := Vector2(start_x-32.0 if dir==1 else start_x+2.0*span+32.0,goal.y)
		var direction: Vector2 = plane.position.direction_to(approach)
		if not direction.is_zero_approx(): plane.hull_angle=direction.angle()
		plane.position=plane.position.move_toward(approach,plane.move_speed*delta)
		if plane.position.is_equal_approx(approach):
			plane.special.erase("para_approach")
			plane.hull_angle=0.0 if dir==1 else PI
		plane.queue_redraw()
		return
	var end_x := float(world.map_size) if dir == 1 else 0.0
	plane.position.x = move_toward(plane.position.x,end_x,plane.move_speed*delta)
	if world.actor_visible_to("ally",plane): Ra2Sfx.start_attached_loop(plane,"CargoEngine","para_engine_audio","PDPlaneMoveLoop")
	var engine = plane.get_node_or_null("CargoEngine")
	if engine != null: engine.stream_paused = not world.actor_visible_to("ally",plane)
	while plane.special.para_left > 0:
		var index := count - int(plane.special.para_left)
		var lane := index if dir == 1 else count - 1 - index
		var x := start_x + (lane + 0.5) * 2.0 * span / count
		if (plane.position.x - x) * dir < 0: break
		plane.special.para_left -= 1
		var manifest: Array = plane.special.get("para_manifest",[])
		var infantry: String = manifest[index] if index<manifest.size() else str(plane.special.get("para_infantry",spec.infantry))
		var pad := maxf(9.0, float(GameData.get_unit(infantry).get("radius", 9.0)))
		var point := open_ground(world,Vector2(x,goal.y),null,pad)
		if not point.is_finite(): point = open_ground(world,goal,null,pad)
		if not point.is_finite(): continue
		var soldier = world.spawn_unit(infantry,plane.side,point)
		if soldier == null: continue
		if plane.special.has("para_story_tags"):
			soldier.special.merge(plane.special.para_story_tags, true)
			soldier.refresh_house_color()
		if plane.special.has("para_order_goal"):
			soldier.special.para_order_goal = plane.special.para_order_goal
		if plane.special.has("para_elite_tactic"):
			preload("res://scripts/expedition/elite_tactics.gd").apply(soldier, str(plane.special.para_elite_tactic))
		soldier.special.para_height = plane._visual_lift()
		soldier.special.para_age = 0.0
		soldier.special.para_collision = [soldier.collision_layer,soldier.collision_mask]
		soldier.collision_layer = 0
		soldier.collision_mask = 0
		soldier.remove_from_group("ground_units")
		soldier.add_to_group("air_units")
	if is_equal_approx(plane.position.x,end_x): AlliedAbilities.consume(plane)
	else: plane.queue_redraw()

static func descend(unit, delta: float) -> void:
	var world = unit._battle_world()
	if world.paused or world.ended or world.get_tree().paused: return
	unit.special.para_age += delta
	var fall_pixels_per_second: float = float(profile().fall_leptons) * BattleClock.RULE_TICKS_PER_SECOND * unit.flight.HEIGHT_PIXEL
	unit.special.para_height = move_toward(float(unit.special.para_height), 0.0, fall_pixels_per_second * delta)
	if unit.special.para_height <= 0:
		var landing := open_ground(world,unit.position,unit,maxf(9.0,float(unit.radius)))
		if not landing.is_finite() and float(unit.radius) > 10.0 and valid_zone(world,unit.position):
			var snapped: Vector2 = world.path_service.nearest_reachable(unit.position,unit.position,false,12)
			if valid_zone(world,snapped): landing = snapped
		unit.collision_layer = int(unit.special.para_collision[0])
		unit.collision_mask = int(unit.special.para_collision[1])
		unit.remove_from_group("air_units")
		unit.add_to_group("ground_units")
		for key in ["para_height","para_age","para_collision"]: unit.special.erase(key)
		if not landing.is_finite():
			unit.hp = 0
			unit._die()
			return
		unit.position = landing
		if unit.special.has("para_order_goal"):
			var move_goal: Vector2 = unit.special.para_order_goal
			unit.special.erase("para_order_goal")
			if move_goal.is_finite(): unit.order_move(move_goal,true)
	unit.queue_redraw()

# Keep the source sheet and faction-specific T1 parachutes untouched.
static var white_sheet: Texture2D

static func whiten_canopy(image: Image) -> void:
	for y in image.get_height():
		for x in image.get_width():
			var c := image.get_pixel(x,y)
			if c.a < 0.01: continue
			# Preserve the dark rigging, outlines and transparent margins.
			if y >= 186 and y % 186 >= 64: continue
			var shade := c.get_luminance()
			if shade < 0.10: continue
			var value := clampf(0.52 + 0.65 * shade, 0.0, 1.0)
			image.set_pixel(x,y,Color(value,value,value,c.a))

static func chute_art(unit) -> Dictionary:
	var art := RA2Art.art(profile().chute)
	var world = unit._battle_world()
	if world == null or not world.allied_state.has("expedition_task") or unit.special.has("t1_fall_rate"):
		return art
	var source: Texture2D = art.get("tex")
	if source == null: return art
	if white_sheet == null:
		var image := source.get_image()
		if image == null or image.is_empty(): return art
		if image.is_compressed() and image.decompress() != OK: return art
		image.clear_mipmaps()
		image.convert(Image.FORMAT_RGBA8)
		whiten_canopy(image)
		white_sheet = ImageTexture.create_from_image(image)
	var result := art.duplicate()
	for key in ["detail","detail_tex","detail_scale"]: result.erase(key)
	result.tex = white_sheet
	return result

static func draw_chute(unit) -> void:
	var spec := profile()
	var art := chute_art(unit)
	if art.is_empty(): return
	var frame := int(float(unit.special.para_age) * float(spec.fps))
	if frame > int(spec.loop_end):
		frame = int(spec.loop_start) + posmod(frame-int(spec.loop_start),int(spec.loop_end)-int(spec.loop_start)+1)
	var size := RA2Art.frame_size(art)
	var attach: Vector2 = Vector2.UP * (float(unit.special.para_height) + unit.radius)
	RA2Art.draw_sprite(unit,art,Rect2(attach-size*0.5,size),RA2Art.src_rect(art,frame))
