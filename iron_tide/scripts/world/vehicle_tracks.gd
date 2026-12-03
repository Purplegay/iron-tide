class_name VehicleTracks
extends Node2D
## Cosmetic ground marks only. Never changes movement, collision or saved orders.
const TRACKED := ["R3MIRAGE", "R3FUTURE", "R3TESLA", "R3APOC", "MTNK", "TNKD", "SREF", "MGTK", "BFRT", "C4GDI_HUNTER", "C4GDI_TITAN", "C4GDI_MCV", "C4GDI_MCV_DEF", "C4GDI_BULLDOG", "C4GDI_WOLF", "C4GDI_SHOCKWAVE", "C4GDI_MAMMOTH", "C4GDI_MASTODON", "C4GDI_REFRACTOR", "C4GDI_SPARTAN", "C4GDI_ARMADILLO", "C4GDI_RHINO", "C4GDI_JUGGERNAUT", "C4GDI_SHEPPARD", "C4GDI_CONDUCTOR", "C4GDI_DOZER"]
const TRACKED_SET := {"R3MIRAGE": true, "R3FUTURE": true, "R3TESLA": true, "R3APOC": true, "MTNK": true, "TNKD": true, "SREF": true, "MGTK": true, "BFRT": true, "C4GDI_HUNTER": true, "C4GDI_TITAN": true, "C4GDI_MCV": true, "C4GDI_MCV_DEF": true, "C4GDI_BULLDOG": true, "C4GDI_WOLF": true, "C4GDI_SHOCKWAVE": true, "C4GDI_MAMMOTH": true, "C4GDI_MASTODON": true, "C4GDI_REFRACTOR": true, "C4GDI_SPARTAN": true, "C4GDI_ARMADILLO": true, "C4GDI_RHINO": true, "C4GDI_JUGGERNAUT": true, "C4GDI_SHEPPARD": true, "C4GDI_CONDUCTOR": true, "C4GDI_DOZER": true}
const _META_POS := &"track_position"
const _META_HEAD := &"track_heading"
const _META_REM := &"track_remainder"
const _META_CHEV := &"chevron_stop"
static var _battle_layers: Dictionary = {}
const CHEVRON = preload("res://assets/cosmetics/chevron_track.svg")
const Arrow = preload("res://scripts/world/chevron_arrow.gd")
const STOP_DELAY := 0.25
const STEP := 5.0
const LIFETIME := 18.0
const LIMIT := 1600
const ROOT := "res://assets/ra3/mirage/presentation/"
var marks: Array = []
var clock := 0.0
var world
var _redraw_clock := 0.0
var _batches: Array[MultiMeshInstance2D] = []
var batch_updates := 0
const UPDATE_INTERVAL := 0.20

func _ready() -> void:
	# Fog rebuilds at priority 100. Filter the batch after its current visibility.
	process_priority = 110
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	var half := STEP * 0.53
	arrays[Mesh.ARRAY_VERTEX] = PackedVector3Array([
		Vector3(-half,-3.2,0),Vector3(-half,3.2,0),Vector3(half,3.2,0),Vector3(half,-3.2,0)])
	arrays[Mesh.ARRAY_TEX_UV] = PackedVector2Array([Vector2(0,0),Vector2(1,0),Vector2(1,1),Vector2(0,1)])
	arrays[Mesh.ARRAY_INDEX] = PackedInt32Array([0,1,2,0,2,3])
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	for texture in [tank_texture, tire_texture]:
		_add_batch(texture,mesh)

func _add_batch(texture:Texture2D,mesh:Mesh) -> void:
	var batch := MultiMeshInstance2D.new()
	batch.texture = texture
	batch.multimesh = MultiMesh.new()
	batch.multimesh.transform_format = MultiMesh.TRANSFORM_2D
	batch.multimesh.use_colors = true
	batch.multimesh.mesh = mesh
	batch.multimesh.instance_count = LIMIT
	batch.multimesh.visible_instance_count = 0
	add_child(batch)
	_batches.append(batch)

var tire_texture: Texture2D = load(ROOT+"EXTireTrack2.png")
var tank_texture: Texture2D = load(ROOT+"EXTnkTrack.png")

static func supports_tire_skin(id: String) -> bool:
	return (id.begins_with("R3") or id in ["C4GDI_HUNTER", "C4GDI_BULLDOG", "C4GDI_SHOCKWAVE", "C4GDI_ARMADILLO", "C4GDI_CONDUCTOR"]) and id in TRACKED

static func _layer_for(battle):
	var bid: int = battle.get_instance_id()
	var cached = _battle_layers.get(bid)
	if cached != null and is_instance_valid(cached) and cached.get_parent() == battle:
		return cached
	var found = battle.get_node_or_null("VehicleTracks")
	if found != null:
		_battle_layers[bid] = found
	return found

static func sample(unit, delta: float) -> void:
	var uid: String = unit.unit_id
	if not TRACKED_SET.has(uid): return
	var current: Vector2 = unit.global_position
	var prev_raw = unit.get_meta(_META_POS, false)
	var hull_ang: float = unit.hull_angle
	if prev_raw is Vector2 and prev_raw == current:
		var old_h = unit.get_meta(_META_HEAD, hull_ang)
		if old_h != hull_ang:
			unit.set_meta(_META_HEAD, hull_ang)
		if float(unit.get_meta(_META_REM, 0.0)) == 0.0 and not unit.has_meta(_META_CHEV):
			return
	var is_r3: bool = uid.begins_with("R3") or uid in ["C4GDI_HUNTER", "C4GDI_BULLDOG", "C4GDI_SHOCKWAVE", "C4GDI_ARMADILLO", "C4GDI_CONDUCTOR"]
	var chevron: bool = unit.side == "ally" and uid.begins_with("R3") and MetaProgress.cosmetic_style(uid).get("track") == "chevron_track"
	var previous: Vector2 = prev_raw if prev_raw is Vector2 else current
	var old_heading: float = float(unit.get_meta(_META_HEAD, hull_ang))
	if not (prev_raw is Vector2) or prev_raw != current:
		unit.set_meta(_META_POS, current)
	if old_heading != hull_ang or not unit.has_meta(_META_HEAD):
		unit.set_meta(_META_HEAD, hull_ang)
	var distance := current.distance_to(previous)
	var battle = unit._battle_world()
	var sp: Dictionary = unit.special
	if delta <= 0.0 or unit._dead or unit.embarked_in != null or unit.is_air or unit.is_naval or battle == null \
		or (not sp.is_empty() and sp.has("walker_jump")) \
		or not unit.is_visible_in_tree() or not battle.actor_visible_to("ally", unit) or AlliedAbilities.concealed(unit,"ally") \
		or distance > maxf(80.0, unit.move_speed * delta * 4.0):
		unit.set_meta(_META_REM, 0.0)
		if unit.has_meta(_META_CHEV): unit.remove_meta(_META_CHEV)
		return
	if not chevron and unit.has_meta(_META_CHEV): unit.remove_meta(_META_CHEV)
	if distance < 0.001:
		if chevron and unit.has_meta(_META_CHEV):
			var left := float(unit.get_meta(_META_CHEV)) - delta
			if left > 0.0:
				unit.set_meta(_META_CHEV, left)
			else:
				unit.remove_meta(_META_CHEV)
				var tracks: VehicleTracks = _layer_for(battle)
				if tracks != null: tracks.plant_arrow(unit)
		return
	var layer = _layer_for(battle)
	if layer == null:
		layer = VehicleTracks.new(); layer.name = "VehicleTracks"; layer.world = battle
		layer.z_as_relative = false; layer.z_index = DepthLayers.DECAL + 1
		battle.add_child(layer)
		_battle_layers[battle.get_instance_id()] = layer
	var remainder: float = float(unit.get_meta(_META_REM, 0.0))
	var cursor := STEP - remainder
	if chevron and (cursor <= distance or unit.has_meta(_META_CHEV)):
		unit.set_meta(_META_CHEV, STOP_DELAY)
	var owner_id: int = unit.get_instance_id() if chevron else 0
	var rad: float = unit.radius
	var spacing: float = 16.0 if uid == "R3MIRAGE" else rad * 0.65
	var back_off: float = rad * 0.6
	while cursor <= distance:
		var fraction := cursor / distance
		var heading := lerp_angle(old_heading, hull_ang, fraction)
		var forward := Vector2.RIGHT.rotated(heading)
		var lateral := forward.orthogonal() * spacing
		var center: Vector2 = previous.lerp(current, fraction) - forward * back_off
		layer.add_mark(center - lateral, heading, is_r3, chevron, owner_id)
		layer.add_mark(center + lateral, heading, is_r3, chevron, owner_id)
		cursor += STEP
	unit.set_meta(_META_REM, fmod(remainder + distance, STEP))

func plant_arrow(unit) -> void:
	var owner_id: int = unit.get_instance_id()
	var farthest: Dictionary = {}
	var best_distance := -1.0
	for mark: Dictionary in marks:
		if mark.get("owner_id",0) != owner_id or clock - float(mark.born) >= LIFETIME: continue
		var distance: float = unit.global_position.distance_squared_to(mark.position)
		if distance >= best_distance:
			best_distance = distance
			farthest = mark
	if farthest.is_empty(): return
	var arrow := Arrow.new()
	arrow.position = farthest.position
	arrow.heading = farthest.angle
	arrow.world = world
	arrow.visible = world.position_visible_to("ally",arrow.position)
	add_child(arrow)

func add_mark(point: Vector2, heading: float, ra3: bool,chevron:=false,owner_id:=0) -> void:
	if chevron and _batches.size()==2:_add_batch(CHEVRON,_batches[0].multimesh.mesh)
	marks.append({"position": point, "angle": heading, "born": clock, "ra3": ra3, "chevron":chevron,
		"transform": Transform2D(heading, point)})
	if chevron: marks.back().owner_id = owner_id
	while marks.size() > LIMIT: marks.pop_front()

func _process(delta: float) -> void:
	clock += delta
	while not marks.is_empty() and clock - float(marks[0].born) >= LIFETIME:
		marks.pop_front()
	_redraw_clock += BattleClock.control_delta(delta)
	# Sampling keeps every footprint. Only cosmetic GPU uploads/fading wait
	# for the 5 Hz presentation cadence, independent of simulation speed.
	if _redraw_clock + 0.000001 >= UPDATE_INTERVAL:
		_redraw_clock = 0.0
		_refresh_batches()

func _refresh_batches() -> void:
	var n_batches := _batches.size()
	if n_batches == 0: return
	if not is_instance_valid(world) or marks.is_empty():
		for i in n_batches: _batches[i].multimesh.visible_instance_count = 0
		batch_updates += 1
		return
	var counts0 := 0
	var counts1 := 0
	var counts2 := 0
	var mm0: MultiMesh = _batches[0].multimesh
	var mm1: MultiMesh = _batches[1].multimesh if n_batches > 1 else null
	var mm2: MultiMesh = _batches[2].multimesh if n_batches > 2 else null
	var canvas := get_global_transform_with_canvas()
	var screen := get_viewport_rect().grow(24.0)
	var fog = world.fog
	var use_fog: bool = fog != null and fog.visible_cells.has("ally")
	var ally_cells: PackedByteArray = fog.visible_cells["ally"] if use_fog else PackedByteArray()
	var fog_w: int = fog.width if use_fog else 0
	var fog_len: int = ally_cells.size()
	var fog_cell: float = float(fog.CELL) if use_fog else 40.0
	var now_clock := clock
	for mark: Dictionary in marks:
		var mp: Vector2 = mark["position"]
		if not screen.has_point(canvas * mp): continue
		if use_fog:
			if mp.x < 0.0 or mp.y < 0.0: continue
			var gx := int(mp.x / fog_cell)
			var gy := int(mp.y / fog_cell)
			if gx >= fog_w or gy >= fog_w: continue
			var idx := gy * fog_w + gx
			if idx >= fog_len or ally_cells[idx] == 0: continue
		var opacity := 0.8 * clampf((LIFETIME - (now_clock - float(mark["born"]))) * 0.2, 0.0, 1.0)
		var col := Color(1.0, 1.0, 1.0, opacity)
		if mark["chevron"]:
			mm2.set_instance_transform_2d(counts2, mark["transform"])
			mm2.set_instance_color(counts2, col)
			counts2 += 1
		elif mark["ra3"]:
			mm1.set_instance_transform_2d(counts1, mark["transform"])
			mm1.set_instance_color(counts1, col)
			counts1 += 1
		else:
			mm0.set_instance_transform_2d(counts0, mark["transform"])
			mm0.set_instance_color(counts0, col)
			counts0 += 1
	mm0.visible_instance_count = counts0
	if mm1 != null: mm1.visible_instance_count = counts1
	if mm2 != null: mm2.visible_instance_count = counts2
	batch_updates += 1
