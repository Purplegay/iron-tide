extends Node2D
const _COUNTERS = preload("res://scripts/world/battle_call_counters.gd")
const _SN_PER_PIECE_FOG := &"per_piece_fog_visibility"
const _SN_BUILDING_CRATERS := ^"BuildingCraters"
const _SN_RESOURCE_NODES := &"resource_nodes"
## Independent shared visibility: 40-world-unit cells, persistent terrain exploration.
## The player's last-seen structures are presentation only, never combat sight.

const CELL := 40.0
const INV_CELL := 1.0 / CELL
# An unpacked Allied or Soviet yard scouts 12 original cells instead of 8.
const CONSTRUCTION_YARD_SIGHT_SCALE := 1.5
const SCOUT_SIGHT_SECONDS := 5.0
const BLAST_SIGHT_SECONDS := 3.0
const DEATH_SIGHT_SECONDS := 3.0
const FIRE_REVEAL_SECONDS := 3.0
const FIRE_REVEAL_RADIUS := 120.0
const SUPERWEAPON_REVEAL_SECONDS := 10.0
const EXPEDITION_INTEL_SIGHT_SECONDS := 20.0
const MAX_HELD_SIGHT_SECONDS := maxf(SCOUT_SIGHT_SECONDS, SUPERWEAPON_REVEAL_SECONDS)
const SUPERWEAPON_REVEAL_RADIUS := 2.0 * Ra2Damage.PX_PER_CELL
const IVAN_BOMB_SIGHT := 3.0 * CELL
# Presentation only. Do not extend visibility/targeting while terrain fades.
const EXPLORED_OPACITY := 0.45
const FOG_RETURN_FADE := 1.2
var battle: Battle
var building_memory := preload("res://scripts/world/fog_building_memory.gd").new()
var width := 0
var visible_cells: Dictionary = {}
var explored_cells: Dictionary = {}
var texture: ImageTexture
var mask_image: Image
var starting_ore: Dictionary = {}
var firing_positions: Dictionary = {}
var _held_buildings := {"ally": {}, "enemy": {}} # Coalesce a volley against the same building.
var sight_until := {"ally": {}, "enemy": {}}
var _lease_index: Dictionary = {}
const HeldSightLeases = preload("res://scripts/world/held_sight_leases.gd")
const SecondExpansion = preload("res://scripts/units/progression_expansion_2.gd")
const EMPTY_DICT: Dictionary = {}
var _scouts:Dictionary = {} # Last sampled footprints, indexed by observing actor.
var _scout_sample_time := 0.0
var sight_clock := 0.0
var rebuild_count := 0
var _elapsed := 0.0
var _last_rebuild_frame := -1
var _last_process_frame := -1
var _last_rebuild_pf := -1
var minimap_mask_revision := 0
# Ordinary scouting is shared by allies. Batch the union of their discs in
# native image storage while keeping each observer's explored/held cells separate.
var _live_masks: Dictionary = {}
var _live_mask_pool: Dictionary = {}
var _vacated_mask_pool: Dictionary = {}
var _vacated_dirty_rows: Dictionary = {}
var _vacated_byte_pool: Dictionary = {}
const EMPTY_ARR := []
var _empty_bytes := PackedByteArray()
var _sight_batch_pool: Dictionary = {}
var _obs_slot_cap := 0
var _obs_vis_count := -1
var _known_obs_slots := PackedByteArray()
var _obs_team_by_slot: Array = []
var _moved_old_buf: Array = []
var _moved_cur_buf: Array = []
var _found_tracks: Dictionary = {}
var _scout_epoch: int = 0
var _scout_actors: Dictionary = {}
var _tracked_scouts_ref: Dictionary = {}
var _vanished_old_buf: Array = []
var _surface_img: Image = null
var _vis_identical_leader: Dictionary = {}
var _vis_side_mutated := false
var _exp_identical_leader: Dictionary = {}
var _exp_tracked_refs: Dictionary = {}
var _exp_side_mutated := false
var _broadcast_masks: Dictionary = {}
var _broadcast_keys: Dictionary = {}
var _broadcast_proj_xform := Transform2D.IDENTITY
var _mask_rgba := PackedByteArray()
const _EXPLORED_ALPHA_BYTE: int = 115 # roundi(0.45 * 255.0) == 115 == Color(0,0,0,0.45).a8
var _native_api: Object = NativeRuntime.ensure()
var _live_bytes: Dictionary = {}
var _live_extra_pts: Dictionary = {}
var _live_extra_rads: Dictionary = {}
var _foundation_bytes: Dictionary = {}
var _foundation_bkeys: Dictionary = {}
var _broadcast_bytes: Dictionary = {}
var _broadcast_bkeys: Dictionary = {}

class _FoundTrack extends RefCounted:
	var team
	var dirty := false
	var idx := 0
	var prev_keys: Array = []
	var points: Array = []

class VacatedScratch extends RefCounted:
	var buf := PackedByteArray()
	var indices: Array[int] = []
	var jobs_old: Array = []
	var jobs_cur: Array = []
	var raster_width: int = 0
	var task: int = -1

	func ensure_size(total: int) -> void:
		if buf.size() != total:
			buf.resize(total)
			buf.fill(0)

	func clear_used() -> void:
		for i in indices:
			buf[i] = 0
		indices.clear()
		jobs_old.clear()
		jobs_cur.clear()
		task = -1

	func raster_batch() -> void:
		var w := raster_width
		var n := jobs_old.size()
		for ji in range(n):
			raster_vacated(w, jobs_old[ji], jobs_cur[ji])

	func raster_vacated(size: int, old: Dictionary, current: Dictionary) -> void:
		var p: Vector2 = old.point
		var radius: float = old.radius
		var has_current := not current.is_empty()
		var px := p.x
		var py := p.y
		var ax := 0.0
		var ay := 0.0
		var r := 0.0
		if has_current:
			var at: Vector2 = current.point
			ax = at.x
			ay = at.y
			r = current.radius
			if radius >= 0.0 and r >= radius:
				var ddx := px - ax
				var ddy := py - ay
				var dr := r - radius
				if ddx * ddx + ddy * ddy <= dr * dr:
					return
		var radius_squared := radius * radius
		var current_squared := r * r
		var inv_cell := INV_CELL
		var cell_sz := CELL
		var max_idx := size - 1
		var lo_x := maxi(0, floori((px - radius) * inv_cell))
		var hi_x := mini(max_idx, floori((px + radius) * inv_cell))
		var lo_y := maxi(0, floori((py - radius) * inv_cell))
		var hi_y := mini(max_idx, floori((py + radius) * inv_cell))
		if hi_x < lo_x or hi_y < lo_y:
			return
		var cy := floori(py * inv_cell)
		var acy := floori(ay * inv_cell) if has_current else -1
		var y0 := float(lo_y) * cell_sz
		var row := lo_y * size
		for y in range(lo_y, hi_y + 1):
			var y1 := y0 + cell_sz
			var dy := 0.0 if y == cy else ((py - y1) if y < cy else (y0 - py))
			var span2 := radius_squared - dy * dy
			if span2 < 0.0:
				y0 = y1
				row += size
				continue
			var left: int
			var end: int
			if y == cy:
				left = lo_x
				end = hi_x + 1
			else:
				var span := sqrt(span2)
				left = maxi(lo_x, ceili((px - span) * inv_cell) - 1)
				end = mini(hi_x, floori((px + span) * inv_cell)) + 1
			if left >= end:
				y0 = y1
				row += size
				continue
			var skip_left := end
			var skip_end := end
			if has_current:
				var offset_y := 0.0 if y == acy else ((ay - y1) if y < acy else (y0 - ay))
				var overlap2 := current_squared - offset_y * offset_y
				if overlap2 >= 0.0:
					var overlap := sqrt(overlap2)
					skip_left = clampi(ceili((ax - overlap) * inv_cell) - 1, left, end)
					skip_end = clampi(floori((ax + overlap) * inv_cell) + 1, left, end)
			if skip_end <= skip_left:
				for x in range(left, end):
					var idx := row + x
					if buf[idx] == 0:
						buf[idx] = 1
						indices.append(idx)
			else:
				if skip_left != left or skip_end != end:
					if skip_left > left:
						for x in range(left, skip_left):
							var idx := row + x
							if buf[idx] == 0:
								buf[idx] = 1
								indices.append(idx)
					if skip_end < end:
						for x in range(skip_end, end):
							var idx := row + x
							if buf[idx] == 0:
								buf[idx] = 1
								indices.append(idx)
			y0 = y1
			row += size
# One union per alliance for the buildings that did not move/change range.
# Rebuilt from current footprints on capture, destruction, power/weapon changes.
var _foundation_masks: Dictionary = {}
var _foundation_keys: Dictionary = {}
var _scout_tiles: Dictionary = {}
var _scout_radii: Dictionary = {}
var _building_sight_cells: Dictionary = {}
var _proj_angle := NAN
var _proj_k := NAN
var _proj_xform := Transform2D.IDENTITY
var _proj_margin := Vector2.ZERO
var _proj_inv := Transform2D.IDENTITY
var _white_cells: Image
var _previous_visible := PackedByteArray()
var _previous_explored := PackedByteArray()
var _fading_cells: Dictionary = {}

# Each worker writes one alliance's private CPU image. Scene nodes, permanent
# exploration, timers, texture uploads and publishing stay on the main thread.
class SightBatch:
	var points := PackedVector2Array()
	var radii := PackedFloat64Array()
	var mask: Image
	var width: int
	var task := -1
	var tiles: Dictionary = {}
	var prev_radii: Dictionary = {}

	func rasterize() -> void:
		var next_tiles := {}
		var next_radii := {}
		var max_idx := width - 1
		var inv_c := INV_CELL
		var cell_sz := CELL
		var dst := mask
		for i in points.size():
			var point := points[i]
			var radius := radii[i]
			var tile = tiles.get(point)
			if tile != null and tile.radius == radius:
				dst.blit_rect_mask(tile.image, tile.image, tile.rect, tile.origin)
				next_tiles[point] = tile
			elif prev_radii.get(point, -1.0) == radius:
				var px := point.x
				var py := point.y
				var lo_x := maxi(0, floori((px - radius) * inv_c))
				var hi_x := mini(max_idx, floori((px + radius) * inv_c))
				var lo_y := maxi(0, floori((py - radius) * inv_c))
				var hi_y := mini(max_idx, floori((py + radius) * inv_c))
				if hi_x < lo_x or hi_y < lo_y: continue
				var iw := hi_x - lo_x + 1
				var ih := hi_y - lo_y + 1
				var image := Image.create(iw, ih, false, Image.FORMAT_LA8)
				image.fill(Color.TRANSPARENT)
				var r2 := radius * radius
				var cy := floori(py * inv_c)
				var y0 := float(lo_y) * cell_sz
				# Calculate in original world coordinates, including exact cell edges.
				for y in range(lo_y, hi_y + 1):
					if y == cy:
						image.fill_rect(Rect2i(0, y - lo_y, iw, 1), Color.WHITE)
						y0 += cell_sz
						continue
					var dy := (py - (y0 + cell_sz)) if y < cy else (y0 - py)
					y0 += cell_sz
					var span2 := r2 - dy * dy
					if span2 < 0.0: continue
					var span := sqrt(span2)
					var left := maxi(lo_x, ceili((px - span) * inv_c) - 1)
					var right := mini(hi_x, floori((px + span) * inv_c))
					if left <= right: image.fill_rect(Rect2i(left - lo_x, y - lo_y, right - left + 1, 1), Color.WHITE)
				tile = {"radius": radius, "image": image, "origin": Vector2i(lo_x, lo_y), "rect": Rect2i(0, 0, iw, ih)}
				dst.blit_rect_mask(image, image, tile.rect, tile.origin)
				next_tiles[point] = tile
			else:
				var px := point.x
				var py := point.y
				var lo_x := maxi(0, floori((px - radius) * inv_c))
				var hi_x := mini(max_idx, floori((px + radius) * inv_c))
				var lo_y := maxi(0, floori((py - radius) * inv_c))
				var hi_y := mini(max_idx, floori((py + radius) * inv_c))
				if hi_x >= lo_x and hi_y >= lo_y:
					var r2 := radius * radius
					var cy := floori(py * inv_c)
					var y0 := float(lo_y) * cell_sz
					for y in range(lo_y, hi_y + 1):
						if y == cy:
							dst.fill_rect(Rect2i(lo_x, y, hi_x - lo_x + 1, 1), Color.WHITE)
							y0 += cell_sz
							continue
						var dy := (py - (y0 + cell_sz)) if y < cy else (y0 - py)
						y0 += cell_sz
						var span2 := r2 - dy * dy
						if span2 < 0.0: continue
						var span := sqrt(span2)
						var left := maxi(lo_x, ceili((px - span) * inv_c) - 1)
						var right := mini(hi_x, floori((px + span) * inv_c))
						if left <= right: dst.fill_rect(Rect2i(left, y, right - left + 1, 1), Color.WHITE)
				next_radii[point] = radius
		tiles = next_tiles # Bound retention to the current scouts; no moving-position history.
		prev_radii = next_radii

	static func raster_disc(image: Image, size: int, point: Vector2, radius: float) -> void:
		var inv_c := INV_CELL
		var cell_sz := CELL
		var px := point.x
		var py := point.y
		var max_idx := size - 1
		var lo_x := maxi(0, floori((px - radius) * inv_c))
		var hi_x := mini(max_idx, floori((px + radius) * inv_c))
		var lo_y := maxi(0, floori((py - radius) * inv_c))
		var hi_y := mini(max_idx, floori((py + radius) * inv_c))
		if hi_x < lo_x or hi_y < lo_y: return
		var r2 := radius * radius
		var cy := floori(py * inv_c)
		var y0 := float(lo_y) * cell_sz
		for y in range(lo_y, hi_y + 1):
			if y == cy:
				image.fill_rect(Rect2i(lo_x, y, hi_x - lo_x + 1, 1), Color.WHITE)
				y0 += cell_sz
				continue
			var dy := (py - (y0 + cell_sz)) if y < cy else (y0 - py)
			y0 += cell_sz
			var span2 := r2 - dy * dy
			if span2 < 0.0: continue
			var span := sqrt(span2)
			var left := maxi(lo_x, ceili((px - span) * inv_c) - 1)
			var right := mini(hi_x, floori((px + span) * inv_c))
			if left <= right: image.fill_rect(Rect2i(left, y, right - left + 1, 1), Color.WHITE)

	static func raster_vacated(image: Image, size: int, old: Dictionary, current: Dictionary) -> Vector2i:
		var p: Vector2 = old.point
		var radius: float = old.radius
		var has_current := not current.is_empty()
		var px := p.x
		var py := p.y
		var ax := 0.0
		var ay := 0.0
		var r := 0.0
		if has_current:
			var at: Vector2 = current.point
			ax = at.x
			ay = at.y
			r = current.radius
			if px == ax and py == ay and radius >= 0.0 and r >= radius:
				return Vector2i(-1, -1)
		var radius_squared := radius * radius
		var current_squared := r * r
		var inv_cell := 1.0 / CELL
		var max_idx := size - 1
		var lo_x := maxi(0, floori((px - radius) * inv_cell))
		var hi_x := mini(max_idx, floori((px + radius) * inv_cell))
		var lo_y := maxi(0, floori((py - radius) * inv_cell))
		var hi_y := mini(max_idx, floori((py + radius) * inv_cell))
		var bounds := Vector2i(-1, -1)
		for y in range(lo_y, hi_y + 1):
			var y0 := y * CELL
			var y1 := y0 + CELL
			var dy := py - clampf(py, y0, y1)
			var span2 := radius_squared - dy * dy
			if span2 < 0.0: continue
			var span := sqrt(span2)
			var left := maxi(lo_x, ceili((px - span) * inv_cell) - 1)
			var end := mini(hi_x, floori((px + span) * inv_cell)) + 1
			if left >= end: continue
			var skip_left := end
			var skip_end := end
			if has_current:
				var offset_y := ay - clampf(ay, y0, y1)
				var overlap2 := current_squared - offset_y * offset_y
				if overlap2 >= 0.0:
					var overlap := sqrt(overlap2)
					skip_left = clampi(ceili((ax - overlap) * inv_cell) - 1, left, end)
					skip_end = clampi(floori((ax + overlap) * inv_cell) + 1, left, end)
			var first_written := left
			var last_written := end - 1
			if skip_end <= skip_left:
				image.fill_rect(Rect2i(left, y, end - left, 1), Color.WHITE)
			else:
				if skip_left == left and skip_end == end: continue
				if skip_left > left: image.fill_rect(Rect2i(left, y, skip_left - left, 1), Color.WHITE)
				else: first_written = skip_end
				if skip_end < end: image.fill_rect(Rect2i(skip_end, y, end - skip_end, 1), Color.WHITE)
				else: last_written = skip_left - 1
			var row := y * size
			if bounds.x < 0: bounds.x = row + first_written
			bounds.y = row + last_written
		return bounds

	static func raster_vacated_bytes(buf: PackedByteArray, out: PackedInt32Array, size: int, old: Dictionary, current: Dictionary) -> void:
		var p: Vector2 = old.point
		var radius: float = old.radius
		var has_current := not current.is_empty()
		var px := p.x
		var py := p.y
		var ax := 0.0
		var ay := 0.0
		var r := 0.0
		if has_current:
			var at: Vector2 = current.point
			ax = at.x
			ay = at.y
			r = current.radius
			if px == ax and py == ay and radius >= 0.0 and r >= radius:
				return
		var radius_squared := radius * radius
		var current_squared := r * r
		var inv_cell := 1.0 / CELL
		var max_idx := size - 1
		var lo_x := maxi(0, floori((px - radius) * inv_cell))
		var hi_x := mini(max_idx, floori((px + radius) * inv_cell))
		var lo_y := maxi(0, floori((py - radius) * inv_cell))
		var hi_y := mini(max_idx, floori((py + radius) * inv_cell))
		for y in range(lo_y, hi_y + 1):
			var y0 := y * CELL
			var y1 := y0 + CELL
			var dy := py - clampf(py, y0, y1)
			var span2 := radius_squared - dy * dy
			if span2 < 0.0: continue
			var span := sqrt(span2)
			var left := maxi(lo_x, ceili((px - span) * inv_cell) - 1)
			var end := mini(hi_x, floori((px + span) * inv_cell)) + 1
			if left >= end: continue
			var skip_left := end
			var skip_end := end
			if has_current:
				var offset_y := ay - clampf(ay, y0, y1)
				var overlap2 := current_squared - offset_y * offset_y
				if overlap2 >= 0.0:
					var overlap := sqrt(overlap2)
					skip_left = clampi(ceili((ax - overlap) * inv_cell) - 1, left, end)
					skip_end = clampi(floori((ax + overlap) * inv_cell) + 1, left, end)
			var row := y * size
			if skip_end <= skip_left:
				for x in range(left, end):
					var idx := row + x
					if buf[idx] == 0:
						buf[idx] = 1
						out.append(idx)
			else:
				if skip_left == left and skip_end == end: continue
				if skip_left > left:
					for x in range(left, skip_left):
						var idx := row + x
						if buf[idx] == 0:
							buf[idx] = 1
							out.append(idx)
				if skip_end < end:
					for x in range(skip_end, end):
						var idx := row + x
						if buf[idx] == 0:
							buf[idx] = 1
							out.append(idx)

func setup(world) -> void:
	battle = world
	width = ceili(battle.map_size / CELL)
	for side in (["ally","enemy"] if BattleRequest.house_teams.is_empty() else BattleRequest.house_teams.keys()):
		_held_buildings[side] = {}
		sight_until[side] = {}
		var cells := PackedByteArray()
		cells.resize(width * width)
		cells.fill(0)
		visible_cells[side] = cells.duplicate()
		explored_cells[side] = cells.duplicate()
	z_index = 4090
	process_priority = 100
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	for host in [battle, battle.enemy_root]:
		host.child_entered_tree.connect(_filter_spawned_actor)
	for host in [battle.effects_root, battle.projectiles_root]:
		host.child_entered_tree.connect(_on_transient_entered)
	_remember_starting_ore()
	rebuild()

func _filter_spawned_actor(actor) -> void:
	# Constructors set identity/position before add_child. Hide in that same call,
	# so an enemy produced on explored terrain cannot flash before the next tick.
	if actor is Unit or actor is Building:
		actor.visible = battle.actor_visible_to("ally", actor)

func _remember_starting_ore() -> void:
	# Starting resource intelligence keeps both economies usable on generated maps.
	# Remember terrain only: rebuild clears current visibility before any draw.
	for side in visible_cells:
		var nearest = null
		var distance := INF
		for actor in battle.units + battle.buildings:
			if not battle.actor_alive(actor) or actor.side != side:
				continue
			for ore in get_tree().get_nodes_in_group("resource_nodes"):
				if not is_instance_valid(ore) or ore.is_queued_for_deletion() or battle.in_water_world(ore.global_position):
					continue
				var d: float = actor.global_position.distance_squared_to(ore.global_position)
				if d < distance:
					distance = d
					nearest = ore
		if nearest != null:
			starting_ore[side] = nearest.global_position
			_reveal(side, nearest.global_position, CELL * 2.0)

func _process(delta: float) -> void:
	var _call_log_scope = _COUNTERS.enter(20) if _COUNTERS.owner != 0 else null
	if battle == null or battle.ended or battle.paused or get_tree().paused:
		return
	var step := maxf(0.0,delta)
	sight_clock += step
	for side in _held_buildings: _held_buildings[side].clear()
	_advance_visual(step)
	var reveal_expired := false
	var scout_cover := {} # Lazy, valid only for this synchronous expiry pass.
	for id in firing_positions.keys():
		firing_positions[id].remaining -= step
		if firing_positions[id].remaining <= 0.0:
			var expired: Dictionary = firing_positions[id]
			firing_positions.erase(id)
			# An independent held lease or current scout can cover this whole shot.
			# Remove the shot immediately; ordinary scout changes keep their cadence.
			if not reveal_expired:
				if _held_covers_firing(expired):
					if _COUNTERS.owner != 0: _COUNTERS.iterations(84,1)
				elif _scout_covers_firing(expired,scout_cover):
					if _COUNTERS.owner != 0: _COUNTERS.iterations(86,1)
				else: reveal_expired = true
	var fx_root := battle.effects_root
	if fx_root.get_child_count() > 0:
		for child in fx_root.get_children():
			_filter_transient(child)
	var proj_root := battle.projectiles_root
	if proj_root.get_child_count() > 0:
		for child in proj_root.get_children():
			_filter_transient(child)
	var frame := Engine.get_process_frames()
	var pf := Engine.get_physics_frames()
	var ran_phys_this_frame := pf != _last_rebuild_pf
	_last_rebuild_pf = pf
	var same_frame_engine_pass := _last_rebuild_frame == frame and _last_process_frame != frame and step <= 0.25
	_last_process_frame = frame
	if not same_frame_engine_pass:
		_elapsed += delta
	var cadence := 0.1
	if battle is Battle and battle.frame_pacing != null:
		cadence = battle.frame_pacing.FOG_SECONDS[battle.frame_pacing.tier]
	# Ordinary scouting never outruns the 15 Hz world; immediate fire reveals
	# and expiry still publish synchronously through their existing paths.
	cadence = maxf(cadence, Engine.time_scale / 15.0)
	var stagger_off_physics := ran_phys_this_frame and not reveal_expired and _elapsed < cadence + 0.04 and DisplayServer.get_name() != "headless"
	if reveal_expired or (not same_frame_engine_pass and _elapsed >= cadence and not stagger_off_physics) or (same_frame_engine_pass and _has_expired_sight_lease()):
		rebuild()

func _has_expired_sight_lease() -> bool:
	for side in sight_until:
		var held: Dictionary = sight_until[side]
		for deadline in held.values():
			if sight_clock >= float(deadline):
				return true
	return false

# A sufficient held-sight proof only; unheld cells reject this proof.
# The caller separately checks current scouts before rebuilding. Held deadlines
# are read live, with the same strict expiry and alliance sharing as the stamps.
func _held_covers_firing(shot: Dictionary) -> bool:
	var _call_log_scope = _COUNTERS.enter(83) if _COUNTERS.owner != 0 else null
	var owner: String = shot.side
	var observers: Array[Dictionary] = []
	for side in visible_cells:
		if side == owner or (BattleRequest.house_teams.has(side) and BattleRequest.friendly(side,owner)):
			observers.append(sight_until[side])
	if observers.is_empty(): return true
	var p: Vector2 = shot.position
	var radius := FIRE_REVEAL_RADIUS
	var lo := Vector2i(floori((p.x-radius)/CELL),floori((p.y-radius)/CELL))
	var hi := Vector2i(floori((p.x+radius)/CELL),floori((p.y+radius)/CELL))
	var r2 := radius * radius
	for y in range(maxi(0,lo.y),mini(width-1,hi.y)+1):
		var dy := p.y-clampf(p.y,y*CELL,(y+1)*CELL)
		var span2 := r2-dy*dy
		if span2 < 0: continue
		var half_span := sqrt(span2)
		var left := maxi(maxi(lo.x,0),ceili((p.x-half_span)/CELL)-1)
		var right := mini(mini(hi.x,width-1),floori((p.x+half_span)/CELL))
		for x in range(left,right+1):
			var index := y*width+x
			for held: Dictionary in observers:
				if _COUNTERS.owner != 0: _COUNTERS.iterations(83,1)
				if float(held.get(index,0.0)) <= sight_clock: return false
	return true

# A single currently alive friendly scout must contain the whole firing disc.
# The margin makes round-off conservative. Partial overlap is never sufficient.
# Snapshot only during this non-yielding pass; next frame reads deaths, ownership,
# transport, position, deployment and effective weapon/sight range again.
var _max_scout_reach := 0.0

func _scout_covers_firing(shot: Dictionary, cache: Dictionary) -> bool:
	var _call_log_scope = _COUNTERS.enter(85) if _COUNTERS.owner != 0 else null
	var owner: String = shot.side
	if not visible_cells.has(owner): return false
	var at: Vector2 = shot.position
	if rebuild_count > 0 and battle.units.size() + battle.buildings.size() >= 64 and battle.neighborhood != null:
		var reach := maxf(_max_scout_reach + 256.0, 1100.0)
		var max_clear := maxf(0.0, _max_scout_reach - FIRE_REVEAL_RADIUS)
		var max_clear_sq := max_clear * max_clear
		for actor in battle.neighborhood.nearby_allies(at, reach, owner):
			if _COUNTERS.owner != 0: _COUNTERS.iterations(85, 1)
			if not is_instance_valid(actor) or actor._dead or actor.hp <= 0.0 or actor.is_queued_for_deletion(): continue
			if not visible_cells.has(actor.side) or not BattleRequest.friendly(owner, actor.side): continue
			if actor is Unit and (actor as Unit).embarked_in != null: continue
			if not actor.special.is_empty() and actor.special.has("expansion_temporary"): continue
			var d2 := at.distance_squared_to(actor.global_position)
			if d2 >= max_clear_sq: continue
			var clearance := vision_radius(actor) - FIRE_REVEAL_RADIUS - 0.01
			if clearance > 0.0 and d2 < clearance * clearance:
				return true
		return false
	# Valid skirmish team IDs are integers; standalone houses keep a separate key.
	# The caller discards this cache at the end of the synchronous expiry pass.
	var key: Variant = BattleRequest.house_teams.get(owner)
	if not key is int: key = owner
	if not cache.has(key):
		var positions: Array[Vector2] = []
		var clearances: Array[float] = []
		for actor in battle.units + battle.buildings:
			if _COUNTERS.owner != 0: _COUNTERS.iterations(85,1)
			if not is_instance_valid(actor) or not visible_cells.has(actor.side) or not BattleRequest.friendly(owner,actor.side) or not battle.actor_alive(actor): continue
			if actor.special.has("expansion_temporary") or (actor is Unit and actor.embarked_in != null): continue
			var clearance := vision_radius(actor)-FIRE_REVEAL_RADIUS-0.01
			if clearance <= 0.0: continue
			positions.append(actor.global_position)
			clearances.append(clearance*clearance)
		cache[key] = {"positions":positions,"clearances":clearances}
	var sources: Dictionary = cache[key]
	var points: Array = sources.positions
	var bounds: Array = sources.clearances
	for i in points.size():
		if at.distance_squared_to(points[i]) < bounds[i]: return true
	return false

## Reveal the shot location to the attacked side, never track an unseen retreat.
func reveal_attack(attacker, target) -> void:
	if not battle.actor_alive(attacker) or not battle.actor_alive(target):
		return
	if BattleRequest.friendly(attacker.side,target.side) or not visible_cells.has(target.side):
		return
	if attacker is Unit and attacker.embarked_in != null:
		return
	var observer: String = target.side
	var origin: Vector2 = attacker.global_position
	var attacker_id: int = attacker.get_instance_id()
	var previous: Dictionary = firing_positions.get(attacker_id, {})
	firing_positions[attacker_id] = {
		"side": observer, "position": origin, "remaining": FIRE_REVEAL_SECONDS,
	}
	# Hidden first shots must update targetability, sprites and the fog texture in
	# the same call. Already visible volleys only refresh their expiry/position.
	var index := _index(origin)
	var changed: bool = index < 0 or visible_cells[observer][index] == 0
	var ping_origin := changed and BattleRequest.friendly(observer, "ally")
	var player_building_changed := false
	if target is Building and visible_cells.has(attacker.side) and not _held_buildings[attacker.side].has(target.get_instance_id()) and battle.actor_visible_to_slot(attacker._side_slot, attacker.side, target):
		if _hold_building(attacker.side, target):
			changed = true
			player_building_changed = attacker.side == "ally"
	if attacker is Building:
		changed = _hold_building(observer, attacker) or changed
	if changed:
		# A moving shot can replace an old footprint. Rebuild in that case to
		# revoke any expired vision, including temporary sight from another house.
		if not previous.is_empty() and (previous.side != observer or previous.position != origin):
			rebuild()
		else:
			_reveal(observer, origin, FIRE_REVEAL_RADIUS)
			# The reveal disc is shared with the observer's allies. The target
			# building footprint above is stamped for the attacking house only.
			if player_building_changed or BattleRequest.friendly("ally", observer):
				_publish_combat_sight()
	if ping_origin:
		Events.emit_radar_ping(origin, "firing_origin")

## A successful strategic launch exposes the source footprint and the target area.
## Existing held cells preserve expiry across saves without tracking a moved source.
func reveal_superweapon(source: Building, target := Vector2.INF) -> void:
	if not battle.actor_alive(source) or not source.broadcasts_superweapon() or not visible_cells.has(source.side): return
	for observer in visible_cells:
		if BattleRequest.friendly(observer,source.side): continue
		_hold_building(observer, source, SUPERWEAPON_REVEAL_SECONDS)
		_reveal(observer, source.global_position, SUPERWEAPON_REVEAL_RADIUS, SUPERWEAPON_REVEAL_SECONDS)
	if target.is_finite():
		var radius := SUPERWEAPON_REVEAL_RADIUS
		if source.sw_type()=="MultiMissile": radius=nuclear_reveal_radius()
		elif source.sw_type()=="LightningStorm": radius=storm_reveal_radius(source.superweapon.get("storm",{}))
		else: radius=maxf(radius,float(source.superweapon.get("radius",radius)))
		_hold_superweapon_area(target,radius)
	rebuild()

static func nuclear_reveal_radius() -> float:
	var payload: Dictionary = preload("res://scripts/core/yr_death_rules.gd").data().weapons.NUKEPAYLOAD
	return maxf(SUPERWEAPON_REVEAL_RADIUS,Ra2Damage.cells(payload.warhead)*Ra2Damage.PX_PER_CELL)

static func storm_reveal_radius(rules: Dictionary, version := 2) -> float:
	var cells := maxf(0.0,float(rules.get("cell_spread",10)))
	var spread := cells if version<2 else maxf(0.0,cells-1.0)*0.5
	# Cover square scatter corners, lightning-rod attraction and local bolt art.
	return spread*Ra2Damage.PX_PER_CELL*sqrt(2.0)+3.5*Ra2Damage.PX_PER_CELL

func _hold_superweapon_area(point: Vector2, radius: float) -> void:
	if not point.is_finite(): return
	# Broadcast to each observer once; ordinary alliance sharing would restamp peers.
	for observer in visible_cells:
		_stamp_one(observer,point,radius,SUPERWEAPON_REVEAL_SECONDS,false,{})

func reveal_superweapon_impact(point: Vector2, radius: float) -> void:
	_hold_superweapon_area(point,maxf(radius,SUPERWEAPON_REVEAL_RADIUS))
	_publish_combat_sight()

## RA3 机密协议目标区视野显形（对应原版 INERT_SHROUD_REVEALER / VisionInfo，仅对施放方及其盟友生效）。
func reveal_protocol_area(side: String, point: Vector2, radius: float, duration: float = 8.0) -> void:
	if not point.is_finite() or not visible_cells.has(side):
		return
	var r := maxf(radius, SUPERWEAPON_REVEAL_RADIUS)
	var hold := clampf(duration, 1.5, MAX_HELD_SIGHT_SECONDS)
	_reveal(side, point, r, hold)
	_publish_combat_sight()

func _hold_active_superweapons() -> void:
	var launches: Array = battle.allied_state.get("soviet_nukes",[])
	if not launches.is_empty():
		var radius := nuclear_reveal_radius()
		for launch in launches:
			_hold_superweapon_area(launch.point,radius)
	for state in LightningStorm.storms(battle):
		_hold_superweapon_area(state.target,storm_reveal_radius(state.rules,int(state.get("version",1))))

func reveal_building_hit(observer: String, building: Building) -> void:
	if not visible_cells.has(observer) or observer == building.side or not battle.actor_visible_to(observer, building): return
	if _hold_building(observer, building): _publish_combat_sight()

## Cover the hull, including elevated art projected onto fog cells. Snapshot the
## cells so later shots renew their own local window without granting enemy sight.
func _hold_building(observer: String, building: Building, hold_seconds := FIRE_REVEAL_SECONDS) -> bool:
	var repeated: Dictionary = _held_buildings[observer]
	var id := building.get_instance_id()
	if hold_seconds > 0.0:
		if repeated.has(id) and hold_seconds <= FIRE_REVEAL_SECONDS: return false
		repeated[id] = true
	return _apply_building_sight(observer, _building_sight_indices(building), hold_seconds)

func _building_sight_indices(building: Building) -> PackedInt32Array:
	var id := building._cached_instance_id if building._cached_instance_id != 0 else building.get_instance_id()
	var eff_a := Iso.eff_angle()
	var eff_k := Iso.K
	if _proj_angle != eff_a or _proj_k != eff_k:
		_proj_angle = eff_a
		_proj_k = eff_k
		_proj_xform = Transform2D(Iso.dir(Vector2.RIGHT), Iso.dir(Vector2.DOWN), Vector2.ZERO)
		_proj_margin = (_proj_xform.x.abs() + _proj_xform.y.abs()) * CELL
		_proj_inv = _proj_xform.affine_inverse()
	var raw_rect := building.combat_sight_rect()
	var rect := Rect2(raw_rect.position - _proj_margin, raw_rect.size + 2.0 * _proj_margin)
	var center := building.global_position
	var cached = _building_sight_cells.get(id)
	if cached != null and cached.rect == rect and cached.projection == _proj_xform and cached.position == center and cached.width == width:
		return cached.indices
	var ground := _proj_inv * rect
	ground.position += center
	var lo := Vector2i((ground.position / CELL).floor()).clampi(0, width - 1)
	var hi := Vector2i((ground.end / CELL).floor()).clampi(0, width - 1)
	var indices := _building_footprint_cells(rect, _proj_xform, center, lo, hi)
	_building_sight_cells[id] = {"rect":rect,"projection":_proj_xform,"position":center,"width":width,"indices":indices}
	return indices

func _apply_building_sight(observer: String, indices: PackedInt32Array, hold_seconds: float) -> bool:
	_vis_side_mutated = true
	_exp_side_mutated = true
	var cells: PackedByteArray = visible_cells[observer]
	var explored: PackedByteArray = explored_cells[observer]
	var held: Dictionary = sight_until[observer]
	var leases: HeldSightLeases = _lease_index.get(observer)
	var changed_leases: Array = []
	var until := sight_clock + hold_seconds
	var changed := false
	for index in indices:
		changed = changed or cells[index] == 0
		if hold_seconds > 0.0 and until > float(held.get(index, 0.0)):
			held[index] = until
			if leases != null: changed_leases.append(index)
		cells[index] = 1
		explored[index] = 1
	if leases != null and not changed_leases.is_empty(): leases.record(held, changed_leases, until)
	return changed

# All observers in a synchronous rebuild see the same current sprite footprint.
func _broadcast_site_sight(building: Building) -> void:
	var indices := PackedInt32Array()
	var prepared := false
	var stamped_teams := {}
	for observer in visible_cells:
		if BattleRequest.friendly(observer, building.side): continue
		if not prepared:
			indices = _building_sight_indices(building)
			prepared = true
		_apply_building_sight(observer, indices, 0.0)
		if not _live_masks.is_empty():
			var team = BattleRequest.house_teams.get(observer, observer)
			if stamped_teams.has(team): continue
			stamped_teams[team] = true
		_reveal(observer, building.global_position, SUPERWEAPON_REVEAL_RADIUS)


func _building_footprint_cells(rect: Rect2, projection: Transform2D, position: Vector2, lo: Vector2i, hi: Vector2i) -> PackedInt32Array:
	var indices := PackedInt32Array()
	for y in range(lo.y, hi.y + 1):
		for x in range(lo.x, hi.x + 1):
			var point := (Vector2(x, y) + Vector2(0.5, 0.5)) * CELL
			if rect.has_point(projection * (point - position)): indices.append(y * width + x)
	return indices

func _on_transient_entered(child: Node) -> void:
	if child is Projectile and (child as Projectile).ra2_inviso and not (child as Projectile).is_sonic:
		return
	_filter_transient.call_deferred(child)

func _filter_transient(node) -> void:
	if not is_instance_valid(node) or not node is Node2D:
		return
	# Shared debris renderer lives at the origin and checks each fragment in _draw.
	if node.is_in_group(_SN_PER_PIECE_FOG): return
	# Beams store world endpoints rather than setting their Node2D position.
	if node is Effects.Beam and node.sight_from.is_finite() and node.sight_to.is_finite():
		node.visible = is_visible_at("ally", node.sight_from) and is_visible_at("ally", node.sight_to)
	elif node is Projectile:
		node.visible = is_visible_at("ally", node.ground_position_for_sight())
	elif node.get("from") is Vector2 and node.get("to") is Vector2:
		node.visible = is_visible_at("ally", node.get("from")) and is_visible_at("ally", node.get("to"))
	else:
		node.visible = is_visible_at("ally", node.global_position)

func _index(p: Vector2) -> int:
	if p.x < 0.0 or p.y < 0.0 or p.x >= battle.map_size or p.y >= battle.map_size:
		return -1
	return int(p.y / CELL) * width + int(p.x / CELL)

func is_visible_at(side: String, p: Vector2) -> bool:
	if p.x < 0.0 or p.y < 0.0 or p.x >= battle.map_size or p.y >= battle.map_size:
		return false
	var cells = visible_cells.get(side)
	return cells != null and (cells as PackedByteArray)[int(p.y / CELL) * width + int(p.x / CELL)] != 0

func is_explored_at(side: String, p: Vector2) -> bool:
	if p.x < 0.0 or p.y < 0.0 or p.x >= battle.map_size or p.y >= battle.map_size:
		return false
	var cells = explored_cells.get(side)
	return cells != null and (cells as PackedByteArray)[int(p.y / CELL) * width + int(p.x / CELL)] != 0

func reshroud_at(side:String,point:Vector2,radius:float) -> void:
	if not explored_cells.has(side) or not visible_cells.has(side):return
	_exp_identical_leader.clear()
	_exp_tracked_refs.clear()
	var min_cell:=Vector2i(((point-Vector2.ONE*radius)/CELL).floor())
	var max_cell:=Vector2i(((point+Vector2.ONE*radius)/CELL).floor())
	for y in range(maxi(0,min_cell.y),mini(int(explored_cells[side].size()/width)-1,max_cell.y)+1):
		for x in range(maxi(0,min_cell.x),mini(width-1,max_cell.x)+1):
			var index:=y*width+x
			if visible_cells[side][index]==0 and ((Vector2(x,y)+Vector2.ONE*0.5)*CELL).distance_squared_to(point)<=radius*radius:
				explored_cells[side][index]=0
	if side=="ally":
		for pos in building_memory.records.keys():
			if not is_explored_at(side,pos):building_memory.forget(pos)
	rebuild()

func reset_exploration(side: String) -> void:
	if not explored_cells.has(side): return
	_exp_identical_leader.clear()
	_exp_tracked_refs.clear()
	sight_until[side].clear()
	for id in _scouts.keys():
		if _scouts[id].side == side: _scouts.erase(id)
	explored_cells[side].fill(0)
	for id in firing_positions.keys():
		if firing_positions[id].side == side: firing_positions.erase(id)
	if side == "ally":
		building_memory.restore({})
		_previous_visible.resize(width * width)
		_previous_visible.fill(0)
		_fading_cells.clear()
	# Current scouts and an operational satellite still provide real sight.
	rebuild()

## Project rule: retain scouting sight, but never leave the current weapon range blind.
## Read derived range each rebuild so deployment, elite weapons and IFV passengers agree.
func _ally_intel_scale() -> float:
	var exp_ctx: Dictionary = BattleRequest.combat_context.get("expedition", EMPTY_DICT)
	if exp_ctx.is_empty(): return 1.0
	var research: Dictionary = exp_ctx.get("research", EMPTY_DICT)
	if research.is_empty(): return 1.0
	var level := int(research.get("intel", 0))
	return 1.0 + 0.01 * int(level >= 2) + 0.01 * int(level >= 6)

func vision_radius(actor) -> float:
	if actor is Unit:
		var scale := _ally_intel_scale() if actor.side == "ally" else 1.0
		return _unit_vision_radius(actor) * scale
	return _building_vision_radius(actor)

func _building_vision_radius(actor) -> float:
	if not actor.special.is_empty() and actor.special.has("expansion_temporary"): return 0.0
	var radius := maxf(CELL, preload("res://scripts/rules/native_combat.gd").fog_radius(actor))
	if actor is Building:
		var b: Building = actor
		if (b._bid_flags & Building._BF_CNST) != 0 and not b.under_construction:
			radius = maxf(radius, b.sight * CONSTRUCTION_YARD_SIGHT_SCALE)
		if b._has_garrison_weapons:
			var garrison = preload("res://scripts/units/civilian_orders.gd")
			return maxf(radius, garrison.bunker_range(b)) if garrison.has_gunner(b) else radius
		return maxf(radius, b.attack_range) if not b.weapon.is_empty() else radius
	return maxf(radius, actor.attack_range) if not actor.weapon.is_empty() else radius

func _unit_vision_radius(unit: Unit) -> float:
	var sp: Dictionary = unit.special
	var sp_has := not sp.is_empty()
	var sp_sync := not sp_has or unit._sk_len == sp.size()
	var sf: int = unit._special_flags
	if sp_has and (not sp_sync or (sf & Unit._SF_FOG_REBUILD) != 0) and sp.has("expansion_temporary"): return 0.0
	var radius := maxf(CELL, preload("res://scripts/rules/native_combat.gd").fog_radius(unit))
	if unit._has_sensor_cells or (sp_has and (not sp_sync or (sf & Unit._SF_WEAPON_MOD) != 0) and sp.has("academy_hero")):
		radius = maxf(radius, NavalContact.sensor_range(unit))
	if not unit.mobile_yard.is_empty():
		radius = maxf(radius, float(unit.mobile_yard.get("sight", 300)) * CONSTRUCTION_YARD_SIGHT_SCALE)
	if not unit.is_harvester:
		var no_passengers := unit.logistics.passengers.is_empty()
		if not unit._has_anti_air_weapon and no_passengers:
			if radius < unit.attack_range:
				if unit._simple_loadout and not unit._deployed and unit.embarked_in == null and (not sp_has or (sp_sync and (sf & Unit._SF_WEAPON_MOD) == 0)):
					if not unit._ra2_weapon_override.is_empty() or not unit.weapon.is_empty():
						radius = unit.attack_range
				elif not unit._active_weapon().is_empty():
					radius = unit.attack_range
		elif no_passengers and not unit._deployed and unit.embarked_in == null and unit._is_plain_aa_vision \
			and (not sp_has or (sp_sync and (sf & Unit._SF_WEAPON_MOD) == 0) or (not sp.has("hero_wreck") and not sp.has("convoy_projection") and not sp.has("peregrine") and not sp.has("academy_hero"))):
			var base_w: Dictionary = unit._ra2_weapon_override if not unit._ra2_weapon_override.is_empty() else unit.weapon
			if not base_w.is_empty():
				radius = maxf(radius, float(base_w.get("range", unit.attack_range)))
			elif not unit._active_weapon().is_empty():
				radius = maxf(radius, OpenTopped.command_range(unit))
		elif not unit._active_weapon().is_empty():
			radius = maxf(radius, OpenTopped.command_range(unit))
	if (unit._passive_flags & Unit._PF_SCOUT) != 0 and not unit.passive.is_empty():
		radius *= 1.0 + Unit.DomainCards.passive_bonus(unit, Unit.DomainCards.SCOUT)
	if sp_has and (not sp_sync or (sf & Unit._SF_PROG_V2) != 0) and sp.has(SecondExpansion.KEY):
		radius += SecondExpansion.sight(unit)
	return radius

func hold_unit_sight(unit) -> void:
	_scouts.erase(unit.get_instance_id()) # Death supplies its own three-second sight.
	if unit.embarked_in != null or not visible_cells.has(unit.side): return
	_stamp_sight(unit.side,unit.global_position,vision_radius(unit), DEATH_SIGHT_SECONDS, true)
	if unit.special.has("spy_photo"):
		_stamp_sight(unit.side,unit.special.spy_photo,float(unit.data.recon_camera.radius), DEATH_SIGHT_SECONDS, true)

# A moving contact grants its current footprint only. Ordinary scout hold time
# would otherwise keep feeding live intelligence after the mark expired.
func reveal_contact(observer:String,target) -> void:
	if battle.actor_alive(target) and target.embarked_in==null and target.side!=observer:
		_reveal(observer,target.global_position,vision_radius(target))

func reveal_ivan_blast(side: String, point: Vector2) -> void:
	_reveal(side, point, IVAN_BOMB_SIGHT, BLAST_SIGHT_SECONDS)

func _reveal(side: String, p: Vector2, radius: float, hold_seconds := 0.0) -> void:
	_stamp_sight(side, p, radius, hold_seconds, false)

func _stamp_sight(side: String, p: Vector2, radius: float, hold_seconds: float, only_visible: bool, current: Dictionary = {}) -> void:
	if not _live_bytes.is_empty() and hold_seconds == 0 and not only_visible and current.is_empty() and visible_cells.has(side):
		var team = BattleRequest.house_teams.get(side, side)
		(_live_extra_pts[team] as PackedVector2Array).append(p)
		(_live_extra_rads[team] as PackedFloat64Array).append(radius)
		return
	if not _live_masks.is_empty() and hold_seconds == 0 and not only_visible and current.is_empty() and visible_cells.has(side):
		var team = BattleRequest.house_teams.get(side,side)
		_stamp_one(side,p,radius,hold_seconds,only_visible,current,_live_masks[team])
		return
	for member: String in BattleRequest.house_teams:
		if member != side and BattleRequest.friendly(member,side):
			_stamp_one(member,p,radius,hold_seconds,only_visible,current)
	_stamp_one(side,p,radius,hold_seconds,only_visible,current)

func _stamp_one(side: String, p: Vector2, radius: float, hold_seconds: float, only_visible: bool, current: Dictionary, live_mask: Image = null) -> void:
	if not visible_cells.has(side):
		return
	if live_mask != null:
		SightBatch.raster_disc(live_mask, width, p, radius)
		return
	_vis_side_mutated = true
	_exp_side_mutated = true
	var cells: PackedByteArray = visible_cells[side]
	var explored: PackedByteArray = explored_cells[side]
	var held: Dictionary = sight_until[side]
	var leases: HeldSightLeases = _lease_index.get(side)
	var changed_leases: Array = []
	var deadline := sight_clock + hold_seconds
	var lo := Vector2i(floori((p.x - radius) / CELL), floori((p.y - radius) / CELL))
	var hi := Vector2i(floori((p.x + radius) / CELL), floori((p.y + radius) / CELL))
	var r2 := radius * radius
	for y in range(maxi(0, lo.y), mini(width - 1, hi.y) + 1):
		# A disc intersects a contiguous span of cells in each row. Interior
		# cells need no individual nearest-corner distance test.
		var dy := p.y - clampf(p.y,y*CELL,(y+1)*CELL)
		var span2 := r2 - dy*dy
		if span2 < 0:continue
		var half_span := sqrt(span2)
		var left := maxi(maxi(lo.x,0),ceili((p.x-half_span)/CELL)-1)
		var right := mini(mini(hi.x,width-1),floori((p.x+half_span)/CELL))
		if left>right:continue
		var start := y*width+left
		var end := y*width+right+1
		if hold_seconds<=0 and not only_visible and current.is_empty():
			for index in range(start,end):
				cells[index]=1
				explored[index]=1
			continue
		# A moving scout holds only the part of its old footprint it just
		# vacated. Skip the overlapping horizontal span as one run.
		var skip_start := end
		var skip_end := end
		if not current.is_empty():
			var pos: Vector2 = current.point
			var r: float = current.radius
			var offset_y := pos.y - clampf(pos.y, y * CELL,(y + 1) * CELL)
			var overlap2 := r * r - offset_y * offset_y
			if overlap2 >= 0:
				var span := sqrt(overlap2)
				skip_start = clampi(y * width + ceili((pos.x - span) / CELL) - 1, start, end)
				skip_end = clampi(y * width + floori((pos.x + span) / CELL) + 1, start, end)
		var index := start
		while index < end:
			if index == skip_start and skip_end > index:
				index = skip_end
				continue
			if not only_visible or cells[index] != 0:
				if hold_seconds > 0 and deadline > float(held.get(index, 0.0)):
					held[index] = deadline
					if leases != null: changed_leases.append(index)
				if not only_visible:
					cells[index] = 1
					explored[index] = 1
			index += 1
	if leases != null and not changed_leases.is_empty(): leases.record(held, changed_leases, deadline)
	visible_cells[side] = cells
	explored_cells[side] = explored

static func bomb_position(actor) -> Vector2:
	var carrier = actor
	var visited := {}
	while carrier is Unit and is_instance_valid(carrier.embarked_in):
		if visited.has(carrier): return actor.global_position
		visited[carrier] = true
		carrier = carrier.embarked_in
	return carrier.global_position

func _begin_live_bytes() -> void:
	_live_bytes.clear()
	_live_extra_pts.clear()
	_live_extra_rads.clear()
	var total := width * width
	for side in visible_cells:
		var team = BattleRequest.house_teams.get(side, side)
		if not _live_bytes.has(team):
			var buf := PackedByteArray()
			buf.resize(total)
			_live_bytes[team] = buf
			_live_extra_pts[team] = PackedVector2Array()
			_live_extra_rads[team] = PackedFloat64Array()

func _apply_live_bytes() -> void:
	var _call_log_scope = _COUNTERS.enter(43) if _COUNTERS.owner != 0 else null
	var teams := BattleRequest.house_teams
	var fast_vis := not _vis_side_mutated and not _vis_identical_leader.is_empty()
	for layer_i in 2:
		var layer: Dictionary = visible_cells if layer_i == 0 else explored_cells
		var converted := {}
		var by_side_res := {}
		for side in visible_cells:
			if layer_i == 0 and fast_vis:
				var leader = _vis_identical_leader.get(side)
				if leader != null and by_side_res.has(leader):
					layer[side] = (by_side_res[leader] as PackedByteArray).duplicate()
					continue
			var team = teams.get(side, side)
			var input: PackedByteArray = layer[side]
			var variants: Array = converted.get_or_add(team, [])
			var reused := false
			for pair: Array in variants:
				if input == pair[0]:
					var dup := (pair[1] as PackedByteArray).duplicate()
					layer[side] = dup
					if layer_i == 0: by_side_res[side] = dup
					reused = true
					break
			if reused: continue
			var mask_b: PackedByteArray = _live_bytes[team]
			var result: PackedByteArray = _native_api.fog_or_mask(input, mask_b)
			variants.append([input, result])
			layer[side] = result
			if layer_i == 0: by_side_res[side] = result
	_live_bytes.clear()
	_live_extra_pts.clear()
	_live_extra_rads.clear()

func _begin_live_masks() -> void:
	var _call_log_scope = _COUNTERS.enter(67) if _COUNTERS.owner != 0 else null
	if _white_cells == null or _white_cells.get_width()!=width:
		_white_cells=Image.create(width,width,false,Image.FORMAT_L8)
		# Visibility bytes are 0 or 1, not 0 or 255.
		_white_cells.fill(Color(1.0/255.0,1.0/255.0,1.0/255.0))
	for side in visible_cells:
		var team = BattleRequest.house_teams.get(side,side)
		if not _live_masks.has(team):
			var mask: Image = _live_mask_pool.get(team)
			if mask == null or mask.get_width() != width:
				mask = Image.create(width, width, false, Image.FORMAT_LA8)
				_live_mask_pool[team] = mask
			if _COUNTERS.owner != 0: _COUNTERS.iterations(67,1)
			mask.fill(Color.TRANSPARENT)
			_live_masks[team]=mask

func _apply_live_masks() -> void:
	var _call_log_scope = _COUNTERS.enter(43) if _COUNTERS.owner != 0 else null
	var area:=Rect2i(0,0,width,width)
	var teams := BattleRequest.house_teams
	var fast_vis := not _vis_side_mutated and not _vis_identical_leader.is_empty()
	if _surface_img == null or _surface_img.get_width() != width or _surface_img.get_height() != width:
		_surface_img = Image.create(width, width, false, Image.FORMAT_L8)
	var surface: Image = _surface_img
	for layer_i in 2:
		var layer: Dictionary = visible_cells if layer_i == 0 else explored_cells
		var converted := {}
		var by_side_res := {}
		for side in visible_cells:
			if layer_i == 0 and fast_vis:
				var leader = _vis_identical_leader.get(side)
				if leader != null and by_side_res.has(leader):
					layer[side] = (by_side_res[leader] as PackedByteArray).duplicate()
					continue
			var team = teams.get(side,side)
			var input: PackedByteArray = layer[side]
			var variants: Array = converted.get_or_add(team, [])
			var reused := false
			# Allies often have identical inputs. Reuse only a byte-identical layer
			# with the same mask, and keep each observer's mutable result independent.
			for pair: Array in variants:
				if input == pair[0]:
					var dup := (pair[1] as PackedByteArray).duplicate()
					layer[side] = dup
					if layer_i == 0: by_side_res[side] = dup
					reused = true
					break
			if reused: continue
			var mask:Image=_live_masks[team]
			surface.set_data(width,width,false,Image.FORMAT_L8,input)
			surface.blit_rect_mask(_white_cells,mask,area,Vector2i.ZERO)
			var result := surface.get_data()
			variants.append([input,result])
			layer[side]=result
			if layer_i == 0: by_side_res[side] = result
	_live_masks.clear()

func _merge_foundation_masks(footprints:Dictionary) -> void:
	for side in visible_cells:
		var team = BattleRequest.house_teams.get(side,side)
		if not footprints.has(team):continue
		var points:Array=footprints[team]
		footprints.erase(team) # Each alliance contributes its union once.
		if points.is_empty(): continue
		var mask:Image=_foundation_masks.get(team)
		if mask==null or mask.get_width()!=width or points!=_foundation_keys.get(team):
			mask=Image.create(width,width,false,Image.FORMAT_LA8)
			mask.fill(Color.TRANSPARENT)
			for v:Vector3 in points:
				_stamp_one(side,Vector2(v.x,v.y),v.z,0.0,false,{},mask)
			_foundation_keys[team]=points
			_foundation_masks[team]=mask
		var live:Image=_live_masks[team]
		live.blit_rect_mask(mask,mask,Rect2i(0,0,width,width),Vector2i.ZERO)

func _hold_vacated_scouts(scouts: Dictionary, remaining: float) -> void:
	_hold_vacated_scouts_delta(scouts, remaining, EMPTY_ARR, EMPTY_ARR, -1)

func _hold_vacated_scouts_delta(scouts: Dictionary, remaining: float, moved_old: Array, moved_cur: Array, kept_count: int, vanished_old: Array = EMPTY_ARR) -> void:
	var _call_log_scope = _COUNTERS.enter(42) if _COUNTERS.owner != 0 else null
	# Small encounters do not amortize creating alliance masks.
	if _scouts.size() < 64 and vanished_old.is_empty():
		for id in _scouts:
			var old: Dictionary = _scouts[id]
			var current: Dictionary = scouts.get(id,{})
			if old == current: continue
			if current.get("side") != old.side: current = {}
			_stamp_sight(old.side,old.point,old.radius,remaining,false,current)
		return
	# Union each scout's OLD minus its OWN current footprint, not union(old)
	# minus union(current): another scout's death must not erase this hold time.
	var touched_teams: Array = []
	var teams := BattleRequest.house_teams
	var total_cells := width * width
	if _native_api != null:
		var native_old := {}
		var native_cur := {}
		if kept_count >= 0 and (kept_count + moved_old.size() == _scouts.size() or is_same(scouts, _scouts)):
			for m_i in range(moved_old.size()):
				var old: Dictionary = moved_old[m_i]
				if not visible_cells.has(old.side): continue
				var current: Dictionary = moved_cur[m_i]
				if current.get("side") != old.side: current = EMPTY_DICT
				elif current.point == old.point and float(old.radius) >= 0.0 and float(current.radius) >= float(old.radius): continue
				var team = teams.get(old.side, old.side)
				var oa: PackedFloat64Array
				var ca: PackedFloat64Array
				if not native_old.has(team):
					oa = PackedFloat64Array()
					ca = PackedFloat64Array()
					touched_teams.append(team)
				else:
					oa = native_old[team]
					ca = native_cur[team]
				var op: Vector2 = old.point
				oa.append(op.x); oa.append(op.y); oa.append(float(old.radius))
				if current.is_empty():
					ca.append(0.0); ca.append(0.0); ca.append(-1.0)
				else:
					var cp: Vector2 = current.point
					ca.append(cp.x); ca.append(cp.y); ca.append(float(current.radius))
				native_old[team] = oa
				native_cur[team] = ca
			for v_i in range(vanished_old.size()):
				var old_v: Dictionary = vanished_old[v_i]
				if not visible_cells.has(old_v.side): continue
				var team_v = teams.get(old_v.side, old_v.side)
				var oa_v: PackedFloat64Array
				var ca_v: PackedFloat64Array
				if not native_old.has(team_v):
					oa_v = PackedFloat64Array()
					ca_v = PackedFloat64Array()
					touched_teams.append(team_v)
				else:
					oa_v = native_old[team_v]
					ca_v = native_cur[team_v]
				var op_v: Vector2 = old_v.point
				oa_v.append(op_v.x); oa_v.append(op_v.y); oa_v.append(float(old_v.radius))
				ca_v.append(0.0); ca_v.append(0.0); ca_v.append(-1.0)
				native_old[team_v] = oa_v
				native_cur[team_v] = ca_v
		else:
			for id in _scouts:
				var old: Dictionary = _scouts[id]
				var cur = scouts.get(id)
				if is_same(old, cur): continue
				if not visible_cells.has(old.side): continue
				var current: Dictionary = EMPTY_DICT if cur == null else cur
				if not current.is_empty():
					if old == current: continue
					if current.get("side") != old.side: current = EMPTY_DICT
					elif current.point == old.point and float(old.radius) >= 0.0 and float(current.radius) >= float(old.radius): continue
				var team = teams.get(old.side, old.side)
				var oa: PackedFloat64Array
				var ca: PackedFloat64Array
				if not native_old.has(team):
					oa = PackedFloat64Array()
					ca = PackedFloat64Array()
					touched_teams.append(team)
				else:
					oa = native_old[team]
					ca = native_cur[team]
				var op: Vector2 = old.point
				oa.append(op.x); oa.append(op.y); oa.append(float(old.radius))
				if current.is_empty():
					ca.append(0.0); ca.append(0.0); ca.append(-1.0)
				else:
					var cp: Vector2 = current.point
					ca.append(cp.x); ca.append(cp.y); ca.append(float(current.radius))
				native_old[team] = oa
				native_cur[team] = ca
		var deadline_n := sight_clock + remaining
		var can_share_n := not _vis_side_mutated and not _vis_identical_leader.is_empty()
		for team in touched_teams:
			var n_oa: PackedFloat64Array = native_old[team]
			var n_ca: PackedFloat64Array = native_cur[team]
			var indices_n: PackedInt32Array = _native_api.fog_raster_vacated(width, CELL, n_oa, n_ca)
			if indices_n.is_empty(): continue
			var team_sides_n: Array[String] = []
			for side in visible_cells:
				if teams.get(side, side) == team:
					team_sides_n.append(side)
			var leader_cells_n := {}
			var leader_changed_n := {}
			for pass_idx in (2 if can_share_n else 1):
				for side in team_sides_n:
					var leader = _vis_identical_leader.get(side) if can_share_n else null
					var is_member := leader != null
					if pass_idx == 0 and is_member: continue
					if pass_idx == 1 and not is_member: continue
					var held: Dictionary = sight_until[side]
					var leases: HeldSightLeases = _lease_index.get(side)
					if _COUNTERS.owner != 0: _COUNTERS.iterations(42, indices_n.size())
					if is_member and leases == null and leader_cells_n.has(leader):
						var l_changed: Array = leader_changed_n[leader]
						for ci in l_changed:
							held[ci] = deadline_n
						visible_cells[side] = (leader_cells_n[leader] as PackedByteArray).duplicate()
						var explored_m: PackedByteArray = explored_cells[side]
						explored_cells[side] = _empty_bytes
						for idx_i in indices_n:
							explored_m[idx_i] = 1
						explored_cells[side] = explored_m
						continue
					var cells: PackedByteArray = visible_cells[side]
					visible_cells[side] = _empty_bytes
					var explored: PackedByteArray = explored_cells[side]
					explored_cells[side] = _empty_bytes
					if leases != null:
						var changed_leases: Array = []
						for idx_i in indices_n:
							var prev_d = held.get(idx_i)
							if prev_d == null or deadline_n > float(prev_d):
								held[idx_i] = deadline_n
								changed_leases.append(idx_i)
							cells[idx_i] = 1
							explored[idx_i] = 1
						if not changed_leases.is_empty(): leases.record(held, changed_leases, deadline_n)
						if can_share_n and not is_member:
							leader_cells_n[side] = cells
							leader_changed_n[side] = changed_leases
					else:
						for idx_i in indices_n:
							var prev_d = held.get(idx_i)
							if prev_d == null or deadline_n > float(prev_d):
								held[idx_i] = deadline_n
							cells[idx_i] = 1
							explored[idx_i] = 1
					visible_cells[side] = cells
					explored_cells[side] = explored
		return
	if kept_count >= 0 and (kept_count + moved_old.size() == _scouts.size() or is_same(scouts, _scouts)):
		for m_i in range(moved_old.size()):
			var old: Dictionary = moved_old[m_i]
			if not visible_cells.has(old.side): continue
			var current: Dictionary = moved_cur[m_i]
			if current.get("side") != old.side: current = EMPTY_DICT
			elif current.point == old.point and float(old.radius) >= 0.0 and float(current.radius) >= float(old.radius): continue
			var team = teams.get(old.side, old.side)
			var scratch: VacatedScratch = _vacated_byte_pool.get(team)
			if scratch == null:
				scratch = VacatedScratch.new()
				_vacated_byte_pool[team] = scratch
			scratch.ensure_size(total_cells)
			var had := not scratch.indices.is_empty()
			scratch.raster_vacated(width, old, current)
			if not had and not scratch.indices.is_empty():
				touched_teams.append(team)
		for v_i in range(vanished_old.size()):
			var old_v: Dictionary = vanished_old[v_i]
			if not visible_cells.has(old_v.side): continue
			var team_v = teams.get(old_v.side, old_v.side)
			var scratch_v: VacatedScratch = _vacated_byte_pool.get(team_v)
			if scratch_v == null:
				scratch_v = VacatedScratch.new()
				_vacated_byte_pool[team_v] = scratch_v
			scratch_v.ensure_size(total_cells)
			var had_v := not scratch_v.indices.is_empty()
			scratch_v.raster_vacated(width, old_v, EMPTY_DICT)
			if not had_v and not scratch_v.indices.is_empty():
				touched_teams.append(team_v)
	else:
		for id in _scouts:
			var old: Dictionary = _scouts[id]
			var cur = scouts.get(id)
			if is_same(old, cur): continue
			if not visible_cells.has(old.side): continue
			var current: Dictionary = EMPTY_DICT if cur == null else cur
			if not current.is_empty():
				if old == current: continue
				if current.get("side") != old.side: current = EMPTY_DICT
				# An expanding footprint at the same point vacates nothing.
				elif current.point == old.point and float(old.radius) >= 0.0 and float(current.radius) >= float(old.radius): continue
			var team = teams.get(old.side, old.side)
			var scratch: VacatedScratch = _vacated_byte_pool.get(team)
			if scratch == null:
				scratch = VacatedScratch.new()
				_vacated_byte_pool[team] = scratch
			scratch.ensure_size(total_cells)
			var had := not scratch.indices.is_empty()
			scratch.raster_vacated(width, old, current)
			if not had and not scratch.indices.is_empty():
				touched_teams.append(team)
	var deadline := sight_clock + remaining
	var can_share_team := not _vis_side_mutated and not _vis_identical_leader.is_empty()
	for team in touched_teams:
		var scratch: VacatedScratch = _vacated_byte_pool[team]
		var indices: Array[int] = scratch.indices
		var team_sides: Array[String] = []
		for side in visible_cells:
			if teams.get(side, side) == team:
				team_sides.append(side)
		var leader_cells_by_side := {}
		var leader_changed_by_side := {}
		# Process leaders first so identical allied members can memcpy visible_cells and copy only changed_leases.
		for pass_idx in (2 if can_share_team else 1):
			for side in team_sides:
				var leader = _vis_identical_leader.get(side) if can_share_team else null
				var is_member := leader != null
				if pass_idx == 0 and is_member: continue
				if pass_idx == 1 and not is_member: continue
				var held: Dictionary = sight_until[side]
				var leases: HeldSightLeases = _lease_index.get(side)
				if _COUNTERS.owner != 0: _COUNTERS.iterations(42, indices.size())
				if is_member and leases == null and leader_cells_by_side.has(leader):
					var l_changed: Array = leader_changed_by_side[leader]
					for ci in l_changed:
						held[ci] = deadline
					visible_cells[side] = (leader_cells_by_side[leader] as PackedByteArray).duplicate()
					var explored_m: PackedByteArray = explored_cells[side]
					explored_cells[side] = _empty_bytes
					for i in indices:
						explored_m[i] = 1
					explored_cells[side] = explored_m
					continue
				var cells: PackedByteArray = visible_cells[side]
				visible_cells[side] = _empty_bytes
				var explored: PackedByteArray = explored_cells[side]
				explored_cells[side] = _empty_bytes
				if leases != null:
					var changed_leases: Array = []
					for i in indices:
						var prev_d = held.get(i)
						if prev_d == null or deadline > float(prev_d):
							held[i] = deadline
							changed_leases.append(i)
						cells[i] = 1
						explored[i] = 1
					if not changed_leases.is_empty(): leases.record(held, changed_leases, deadline)
					if can_share_team and not is_member:
						leader_cells_by_side[side] = cells
						leader_changed_by_side[side] = changed_leases
				else:
					for i in indices:
						var prev_d = held.get(i)
						if prev_d == null or deadline > float(prev_d):
							held[i] = deadline
						cells[i] = 1
						explored[i] = 1
				visible_cells[side] = cells
				explored_cells[side] = explored
		scratch.clear_used()

func _expire_held_sight() -> void:
	var _call_log_scope = _COUNTERS.enter(41) if _COUNTERS.owner != 0 else null
	_vis_identical_leader.clear()
	_vis_side_mutated = false
	var teams := BattleRequest.house_teams
	var pending := visible_cells.keys()
	var total_cells := width * width
	while not pending.is_empty():
		var side: String = pending.pop_front()
		var held: Dictionary = sight_until[side]
		var held_sz := held.size()
		var side_team = teams.get(side, side)
		var identical := []
		# Compare BEFORE expiry mutates the source. Allied observers frequently
		# hold identical cells/deadlines, but saved or temporary reveals may differ.
		if held_sz == 0:
			for i in range(pending.size()-1,-1,-1):
				var other_side: String = pending[i]
				if (sight_until[other_side] as Dictionary).is_empty():
					identical.append(other_side)
					pending.remove_at(i)
		else:
			var probe_ready := false
			var probe_k: Variant = null
			var probe_v: Variant = null
			for i in range(pending.size()-1,-1,-1):
				var other_side: String = pending[i]
				var other_held: Dictionary = sight_until[other_side]
				if held_sz != other_held.size():
					continue
				if not is_same(held, other_held):
					if not probe_ready:
						probe_ready = true
						for k_first in held:
							probe_k = k_first
							probe_v = held[k_first]
							break
					if not other_held.has(probe_k) or other_held[probe_k] != probe_v:
						continue
					if held != other_held:
						continue
				identical.append(other_side)
				pending.remove_at(i)
		var leases: HeldSightLeases = _lease_index.get(side)
		if leases == null:
			leases = HeldSightLeases.new()
			_lease_index[side] = leases
		if identical.is_empty():
			visible_cells[side] = leases.expire(held, total_cells, sight_clock)
			continue
		# Retain the single lease index on the lead observer and mirror only the
		# actually expired keys to identical peers, avoiding a full-table scan.
		for member in identical:
			_lease_index.erase(member)
			if teams.get(member, member) == side_team:
				_vis_identical_leader[member] = side
		var expired: Array = []
		var cells := leases.expire(held, total_cells, sight_clock, expired)
		visible_cells[side] = cells
		for member in identical:
			# Keep observer tables independent, including existing references to
			# their dictionaries. A subsequent reveal must not affect its peers.
			var observer: Dictionary = sight_until[member]
			if not is_same(observer, held) and not expired.is_empty():
				if _COUNTERS.owner != 0: _COUNTERS.iterations(71, expired.size())
				for index in expired: observer.erase(index)
			visible_cells[member] = cells.duplicate()

func rebuild() -> void:
	var _call_log_scope = _COUNTERS.enter(21) if _COUNTERS.owner != 0 else null
	rebuild_count += 1
	_elapsed = 0.0
	_last_rebuild_frame = Engine.get_process_frames()
	for side in _held_buildings: _held_buildings[side].clear()
	if not _building_sight_cells.is_empty() and (rebuild_count & 15) == 0:
		for id in _building_sight_cells.keys():
			if not is_instance_id_valid(id): _building_sight_cells.erase(id)
	_expire_held_sight()
	SupportSystems.apply_intelligence(self)
	var use_native_live := _native_api != null and battle.units.size() >= 128
	if use_native_live: _begin_live_bytes()
	elif battle.units.size() >= 128: _begin_live_masks()
	var hollywood: Dictionary = battle.allied_state.get("hollywood", EMPTY_DICT)
	if hollywood.get("briefing", false):
		_reveal("ally", battle.Hollywood.briefing_point(hollywood), battle.Hollywood.BRIEFING_SIGHT)
	var head_stage := int(battle.allied_state.get("head_brief_stage", 0))
	if head_stage > 0:
		battle.HeadGames.reveal_briefing_site(battle, head_stage)
	if battle.grand_sector_mode and battle.grand_remote_build_reach_cells > 0.0 and battle.grand_remote_build_anchor.length_squared() > 1.0:
		_reveal("ally", battle.grand_remote_build_anchor, Ra2Damage.PX_PER_CELL * (battle.grand_remote_build_reach_cells + 2.0))
	var batches := {}
	if use_native_live:
		for team in _live_bytes:
			var batch: SightBatch = _sight_batch_pool.get(team)
			if batch == null:
				batch = SightBatch.new()
				_sight_batch_pool[team] = batch
			batch.points.clear()
			batch.radii.clear()
			batch.task = -1
			batch.width = width
			batches[team] = batch
	else:
		for team in _live_masks:
			var batch: SightBatch = _sight_batch_pool.get(team)
			if batch == null:
				batch = SightBatch.new()
				_sight_batch_pool[team] = batch
			batch.points.clear()
			batch.radii.clear()
			batch.task = -1
			batch.mask = _live_masks[team]
			batch.width = width
			batches[team] = batch
	var prev_scouts := _scouts
	var prev_epoch := _scout_epoch
	_scout_epoch += 1
	var cur_epoch := _scout_epoch
	var use_inplace := is_same(_tracked_scouts_ref, prev_scouts) and prev_epoch > 0 and prev_scouts.size() >= 64
	var scouts: Dictionary = prev_scouts if use_inplace else {}
	var prev_total := prev_scouts.size()
	var seen_prev := 0
	if not use_inplace:
		_scout_actors.clear()
	var has_batches := not batches.is_empty()
	var has_live_masks := (not _live_bytes.is_empty()) if use_native_live else (not _live_masks.is_empty())
	var ally_scale := _ally_intel_scale()
	var house_teams := BattleRequest.house_teams
	var cur_slot_cap := BattleRequest._next_side_slot
	var vis_cnt := visible_cells.size()
	if _obs_vis_count != vis_cnt or _obs_slot_cap < cur_slot_cap:
		_obs_vis_count = vis_cnt
		_obs_slot_cap = cur_slot_cap
		_known_obs_slots.resize(_obs_slot_cap)
		_known_obs_slots.fill(0)
		_obs_team_by_slot.resize(_obs_slot_cap)
		for obs_side in visible_cells:
			var sl := BattleRequest.slot_for_side(str(obs_side))
			if sl >= _obs_slot_cap:
				var old_cap := _obs_slot_cap
				_obs_slot_cap = sl + 1
				_known_obs_slots.resize(_obs_slot_cap)
				for k in range(old_cap, _obs_slot_cap): _known_obs_slots[k] = 0
				_obs_team_by_slot.resize(_obs_slot_cap)
			_known_obs_slots[sl] = 1
			_obs_team_by_slot[sl] = house_teams.get(obs_side, obs_side)
	var slot_cap := _obs_slot_cap
	var known_obs_slots := _known_obs_slots
	var obs_team_by_slot := _obs_team_by_slot
	var batch_by_slot: Array = []
	var found_track_by_slot: Array = []
	var active_tracks: Array = []
	if has_batches:
		batch_by_slot.resize(slot_cap)
		for sl in range(slot_cap):
			if known_obs_slots[sl] != 0:
				batch_by_slot[sl] = batches.get(obs_team_by_slot[sl])
	if has_live_masks:
		found_track_by_slot.resize(slot_cap)
		for sl in range(slot_cap):
			if known_obs_slots[sl] != 0:
				var tm = obs_team_by_slot[sl]
				var ft: _FoundTrack = _found_tracks.get(tm)
				if ft == null:
					ft = _FoundTrack.new()
					ft.team = tm
					_found_tracks[tm] = ft
				if ft.idx != -1:
					ft.idx = -1
					active_tracks.append(ft)
				found_track_by_slot[sl] = ft
		for ft: _FoundTrack in active_tracks:
			ft.idx = 0
			var pk = _foundation_bkeys.get(ft.team) if use_native_live else _foundation_keys.get(ft.team)
			var pm_ok: bool = (_foundation_bytes.has(ft.team) and (_foundation_bytes[ft.team] as PackedByteArray).size() == width * width) if use_native_live else (_foundation_masks.get(ft.team) != null and (_foundation_masks[ft.team] as Image).get_width() == width)
			if pk != null and pm_ok:
				ft.dirty = false
				ft.prev_keys = pk
				ft.points = EMPTY_ARR
			else:
				ft.dirty = true
				ft.prev_keys = EMPTY_ARR
				ft.points = []
	var kept_count := 0
	var moved_old := _moved_old_buf
	var moved_cur := _moved_cur_buf
	moved_old.clear()
	moved_cur.clear()
	for unit in battle.units:
		if not is_instance_valid(unit): continue
		var u: Unit = unit
		if u._dead or u.hp <= 0.0 or u.is_queued_for_deletion(): continue
		var sp: Dictionary = u.special
		var sp_has := not sp.is_empty()
		var sp_sync := not sp_has or u._sk_len == sp.size()
		var sf: int = u._special_flags
		var check_fog: bool = sp_has and (not sp_sync or (sf & Unit._SF_FOG_REBUILD) != 0)
		if check_fog:
			if sp.has("contact_left"):
				reveal_contact(u.side, sp.get("contact_target"))
			if sp.has("ivan_bomb"):
				_reveal(sp.ivan_bomb.side, bomb_position(u), IVAN_BOMB_SIGHT)
		if u.embarked_in != null:
			continue
		if check_fog:
			if sp.has("reed_watch"):
				_reveal("ally", u.global_position, 0.0)
			if sp.has("expansion_temporary"): continue
		var owner: String = u.side
		var u_slot := u._side_slot
		if u_slot < slot_cap and known_obs_slots[u_slot] != 0:
			var radius: float
			if sp_sync and not u._has_sensor_cells and u.mobile_yard.is_empty() and (u._passive_flags & Unit._PF_SCOUT) == 0 and (sf & (Unit._SF_PROG_V2 | Unit._SF_WEAPON_MOD)) == 0 and u.logistics.passengers.is_empty():
				if not u._has_anti_air_weapon:
					radius = maxf(CELL, preload("res://scripts/rules/native_combat.gd").fog_radius(u) if u._is_soviet_ra3 else u.sight)
					if not u.is_harvester and radius < u.attack_range:
						if u._simple_loadout and not u._deployed:
							if not u._ra2_weapon_override.is_empty() or not u.weapon.is_empty():
								radius = u.attack_range
						elif not u._active_weapon().is_empty():
							radius = u.attack_range
				elif u._is_plain_aa_vision and not u._deployed:
					radius = maxf(CELL, preload("res://scripts/rules/native_combat.gd").fog_radius(u) if u._is_soviet_ra3 else u.sight)
					if not u.is_harvester:
						var base_w: Dictionary = u._ra2_weapon_override if not u._ra2_weapon_override.is_empty() else u.weapon
						if not base_w.is_empty():
							radius = maxf(radius, float(base_w.get("range", u.attack_range)))
						elif not u._active_weapon().is_empty():
							radius = maxf(radius, OpenTopped.command_range(u))
				else:
					radius = _unit_vision_radius(u)
			else:
				radius = _unit_vision_radius(u)
			if u._is_ally: radius *= ally_scale
			if radius > _max_scout_reach: _max_scout_reach = radius
			var center: Vector2 = u.global_position
			if use_inplace and u._fog_scout_epoch == prev_epoch:
				u._fog_scout_epoch = cur_epoch
				seen_prev += 1
				if u._fog_scout_slot == u_slot and u._fog_scout_pos == center and u._fog_scout_rad == radius:
					kept_count += 1
				else:
					var prev_r := u._fog_scout_dict
					var rec := {"side": owner, "point": center, "radius": radius}
					var uid_m: int = u._cached_instance_id if u._cached_instance_id != 0 else u.get_instance_id()
					scouts[uid_m] = rec
					u._fog_scout_dict = rec
					u._fog_scout_slot = u_slot
					u._fog_scout_pos = center
					u._fog_scout_rad = radius
					moved_old.append(prev_r)
					moved_cur.append(rec)
			else:
				var uid: int = u._cached_instance_id if u._cached_instance_id != 0 else u.get_instance_id()
				var prev = prev_scouts.get(uid)
				if prev != null and is_same(prev, u._fog_scout_dict) and u._fog_scout_slot == u_slot and u._fog_scout_pos == center and u._fog_scout_rad == radius:
					if not use_inplace: scouts[uid] = prev
					kept_count += 1
					seen_prev += 1
				elif prev != null and prev.side == owner and prev.point == center and prev.radius == radius:
					if not use_inplace: scouts[uid] = prev
					u._fog_scout_dict = prev
					u._fog_scout_slot = u_slot
					u._fog_scout_pos = center
					u._fog_scout_rad = radius
					kept_count += 1
					seen_prev += 1
				else:
					var rec := {"side": owner, "point": center, "radius": radius}
					scouts[uid] = rec
					u._fog_scout_dict = rec
					u._fog_scout_slot = u_slot
					u._fog_scout_pos = center
					u._fog_scout_rad = radius
					if prev != null:
						moved_old.append(prev)
						moved_cur.append(rec)
						seen_prev += 1
				u._fog_scout_epoch = cur_epoch
				_scout_actors[uid] = u
			if has_batches:
				var batch: SightBatch = batch_by_slot[u_slot]
				batch.points.append(center)
				batch.radii.append(radius)
			else:
				_reveal(owner, center, radius)
		if check_fog:
			if sp.has("spy_photo"): _reveal(owner, sp.spy_photo, float(u.data.recon_camera.radius))
			if sp.has("parasite"):
				var drone = sp.get("parasite")
				if battle.actor_alive(drone) and drone.embarked_in == u:
					_reveal(drone.side, u.global_position, vision_radius(drone))
			if sp.has("squid"):
				var squid = sp.get("squid")
				if NavalContact.grip_host(squid) == u:
					_reveal(squid.side, u.global_position, vision_radius(squid))
	var bcast_buildings: Array = []
	for building in battle.buildings:
		if not is_instance_valid(building): continue
		var b: Building = building
		if b._dead or b.hp <= 0.0 or b.is_queued_for_deletion(): continue
		var owner: String = b.side
		var b_slot := b._side_slot
		var owner_tracked := b_slot < slot_cap and known_obs_slots[b_slot] != 0
		if not b.superweapon.is_empty() and not b.under_construction and b.broadcasts_superweapon() and owner_tracked:
			# Derive ongoing intelligence from the live site, including on old saves.
			if has_live_masks:
				bcast_buildings.append(b)
			else:
				_broadcast_site_sight(b)
		var sp: Dictionary = b.special
		if not sp.is_empty() and not (sp.size() == 1 and sp.has("brutal_shield")):
			if sp.has("contact_left"):
				reveal_contact(owner, sp.get("contact_target"))
			if sp.has("ivan_bomb"):
				_reveal(sp.ivan_bomb.side, bomb_position(b), IVAN_BOMB_SIGHT)
			if sp.has("reed_watch"):
				_reveal("ally", b.global_position, 0.0)
			if sp.has("expansion_temporary"): continue
		if owner_tracked:
			var radius := maxf(CELL, preload("res://scripts/rules/native_combat.gd").fog_radius(b))
			if (b._bid_flags & Building._BF_CNST) != 0 and not b.under_construction:
				radius = maxf(radius, b.sight * CONSTRUCTION_YARD_SIGHT_SCALE)
			if b._has_garrison_weapons:
				var garrison = preload("res://scripts/units/civilian_orders.gd")
				if garrison.has_gunner(b): radius = maxf(radius, garrison.bunker_range(b))
			elif not b.weapon.is_empty():
				radius = maxf(radius, b.attack_range)
			if radius > _max_scout_reach: _max_scout_reach = radius
			var center: Vector2 = b.global_position
			if use_inplace and b._fog_scout_epoch == prev_epoch:
				b._fog_scout_epoch = cur_epoch
				seen_prev += 1
				if b._fog_scout_slot == b_slot and b._fog_scout_pos == center and b._fog_scout_rad == radius:
					kept_count += 1
				else:
					var prev_br := b._fog_scout_dict
					var rec := {"side": owner, "point": center, "radius": radius}
					var bid_m: int = b._cached_instance_id if b._cached_instance_id != 0 else b.get_instance_id()
					scouts[bid_m] = rec
					b._fog_scout_dict = rec
					b._fog_scout_slot = b_slot
					b._fog_scout_pos = center
					b._fog_scout_rad = radius
					moved_old.append(prev_br)
					moved_cur.append(rec)
			else:
				var bid: int = b._cached_instance_id if b._cached_instance_id != 0 else b.get_instance_id()
				var prev = prev_scouts.get(bid)
				if prev != null and is_same(prev, b._fog_scout_dict) and b._fog_scout_slot == b_slot and b._fog_scout_pos == center and b._fog_scout_rad == radius:
					if not use_inplace: scouts[bid] = prev
					kept_count += 1
					seen_prev += 1
				elif prev != null and prev.side == owner and prev.point == center and prev.radius == radius:
					if not use_inplace: scouts[bid] = prev
					b._fog_scout_dict = prev
					b._fog_scout_slot = b_slot
					b._fog_scout_pos = center
					b._fog_scout_rad = radius
					kept_count += 1
					seen_prev += 1
				else:
					var rec := {"side": owner, "point": center, "radius": radius}
					scouts[bid] = rec
					b._fog_scout_dict = rec
					b._fog_scout_slot = b_slot
					b._fog_scout_pos = center
					b._fog_scout_rad = radius
					if prev != null:
						moved_old.append(prev)
						moved_cur.append(rec)
						seen_prev += 1
				b._fog_scout_epoch = cur_epoch
				_scout_actors[bid] = b
			if has_live_masks:
				var ft: _FoundTrack = found_track_by_slot[b_slot]
				if ft.dirty:
					ft.points.append(Vector3(center.x, center.y, radius))
				else:
					var fidx := ft.idx
					var pk := ft.prev_keys
					if fidx < pk.size():
						var pv: Vector3 = pk[fidx]
						if pv.x == center.x and pv.y == center.y and pv.z == radius:
							ft.idx = fidx + 1
						else:
							ft.dirty = true
							ft.points = pk.slice(0, fidx)
							ft.points.append(Vector3(center.x, center.y, radius))
					else:
						ft.dirty = true
						ft.points = pk.duplicate()
						ft.points.append(Vector3(center.x, center.y, radius))
			else:
				_reveal(owner, center, radius)
	for shot in firing_positions.values():
		_reveal(str(shot.side), shot.position, FIRE_REVEAL_RADIUS)
	if has_batches and use_native_live:
		var total_w2 := width * width
		for ft: _FoundTrack in active_tracks:
			var fpts: Array = []
			var need_build := false
			if not ft.dirty:
				if ft.idx == ft.prev_keys.size():
					if ft.idx > 0:
						_live_bytes[ft.team] = (_foundation_bytes[ft.team] as PackedByteArray).duplicate()
				else:
					fpts = ft.prev_keys.slice(0, ft.idx)
					need_build = true
			else:
				fpts = ft.points
				need_build = true
			if need_build:
				var fmask_b: PackedByteArray = _foundation_bytes.get(ft.team, PackedByteArray())
				if fmask_b.size() != total_w2 or fpts != _foundation_bkeys.get(ft.team):
					var bp := PackedVector2Array()
					var br := PackedFloat64Array()
					bp.resize(fpts.size())
					br.resize(fpts.size())
					for fi in fpts.size():
						var fv: Vector3 = fpts[fi]
						bp[fi] = Vector2(fv.x, fv.y)
						br[fi] = fv.z
					fmask_b = _native_api.fog_raster_discs(width, CELL, bp, br, PackedByteArray())
					_foundation_bkeys[ft.team] = fpts
					_foundation_bytes[ft.team] = fmask_b
				if not fpts.is_empty():
					_live_bytes[ft.team] = fmask_b.duplicate()
		if not bcast_buildings.is_empty():
			var eff_a := Iso.eff_angle()
			var eff_k := Iso.K
			if _proj_angle != eff_a or _proj_k != eff_k:
				_proj_angle = eff_a
				_proj_k = eff_k
				_proj_xform = Transform2D(Iso.dir(Vector2.RIGHT), Iso.dir(Vector2.DOWN), Vector2.ZERO)
				_proj_margin = (_proj_xform.x.abs() + _proj_xform.y.abs()) * CELL
				_proj_inv = _proj_xform.affine_inverse()
			if _broadcast_proj_xform != _proj_xform:
				_broadcast_bkeys.clear()
				_broadcast_proj_xform = _proj_xform
			var rep_by_team := {}
			for obs_side in visible_cells:
				var tm = house_teams.get(obs_side, obs_side)
				if not rep_by_team.has(tm):
					rep_by_team[tm] = obs_side
			var bcast_n := bcast_buildings.size()
			var bcast_ids := PackedInt64Array()
			var bcast_pos := PackedVector2Array()
			var bcast_rects: Array[Rect2] = []
			bcast_ids.resize(bcast_n)
			bcast_pos.resize(bcast_n)
			bcast_rects.resize(bcast_n)
			for bi in bcast_n:
				var bb: Building = bcast_buildings[bi]
				bcast_ids[bi] = bb._cached_instance_id if bb._cached_instance_id != 0 else bb.get_instance_id()
				bcast_pos[bi] = bb.global_position
				bcast_rects[bi] = bb.combat_sight_rect()
			for target_team in _live_bytes:
				var rep_side: String = rep_by_team.get(target_team, "")
				if rep_side.is_empty(): continue
				var bkey: Array = []
				var enemy_bcast: Array = []
				for bi in bcast_n:
					var bb: Building = bcast_buildings[bi]
					if BattleRequest.friendly(rep_side, bb.side): continue
					enemy_bcast.append(bb)
					bkey.append(bcast_ids[bi])
					bkey.append(bcast_pos[bi])
					bkey.append(bcast_rects[bi])
				if enemy_bcast.is_empty(): continue
				var bmask_b: PackedByteArray = _broadcast_bytes.get(target_team, PackedByteArray())
				if bmask_b.size() != total_w2 or bkey != _broadcast_bkeys.get(target_team):
					var bc_pts := PackedVector2Array()
					var bc_rads := PackedFloat64Array()
					var base_b := PackedByteArray()
					base_b.resize(total_w2)
					for bb_any in enemy_bcast:
						var bb: Building = bb_any
						var idxs := _building_sight_indices(bb)
						for idx_i in range(idxs.size()):
							base_b[idxs[idx_i]] = 1
						bc_pts.append(bb.global_position)
						bc_rads.append(SUPERWEAPON_REVEAL_RADIUS)
					bmask_b = _native_api.fog_raster_discs(width, CELL, bc_pts, bc_rads, base_b)
					_broadcast_bytes[target_team] = bmask_b
					_broadcast_bkeys[target_team] = bkey
				_live_bytes[target_team] = _native_api.fog_or_mask(_live_bytes[target_team], bmask_b)
		for team in batches:
			var batch: SightBatch = batches[team]
			var ex_pts: PackedVector2Array = _live_extra_pts[team]
			if not ex_pts.is_empty():
				batch.points.append_array(ex_pts)
				batch.radii.append_array(_live_extra_rads[team])
			_live_bytes[team] = _native_api.fog_raster_discs(width, CELL, batch.points, batch.radii, _live_bytes[team])
	elif has_batches:
		var full_area := Rect2i(0, 0, width, width)
		var dirty_foundations: Dictionary = {}
		for ft: _FoundTrack in active_tracks:
			if not ft.dirty:
				var fidx := ft.idx
				if fidx == ft.prev_keys.size():
					if fidx > 0:
						var fmask: Image = _foundation_masks[ft.team]
						(_live_masks[ft.team] as Image).blit_rect_mask(fmask, fmask, full_area, Vector2i.ZERO)
				else:
					dirty_foundations[ft.team] = ft.prev_keys.slice(0, fidx)
			else:
				dirty_foundations[ft.team] = ft.points
		if not dirty_foundations.is_empty():
			_merge_foundation_masks(dirty_foundations)
		if not bcast_buildings.is_empty():
			var eff_a := Iso.eff_angle()
			var eff_k := Iso.K
			if _proj_angle != eff_a or _proj_k != eff_k:
				_proj_angle = eff_a
				_proj_k = eff_k
				_proj_xform = Transform2D(Iso.dir(Vector2.RIGHT), Iso.dir(Vector2.DOWN), Vector2.ZERO)
				_proj_margin = (_proj_xform.x.abs() + _proj_xform.y.abs()) * CELL
				_proj_inv = _proj_xform.affine_inverse()
			if _broadcast_proj_xform != _proj_xform:
				_broadcast_keys.clear()
				_broadcast_proj_xform = _proj_xform
			var rep_by_team := {}
			for obs_side in visible_cells:
				var tm = house_teams.get(obs_side, obs_side)
				if not rep_by_team.has(tm):
					rep_by_team[tm] = obs_side
			var bcast_n := bcast_buildings.size()
			var bcast_ids := PackedInt64Array()
			var bcast_pos := PackedVector2Array()
			var bcast_rects: Array[Rect2] = []
			bcast_ids.resize(bcast_n)
			bcast_pos.resize(bcast_n)
			bcast_rects.resize(bcast_n)
			for bi in bcast_n:
				var bb: Building = bcast_buildings[bi]
				bcast_ids[bi] = bb._cached_instance_id if bb._cached_instance_id != 0 else bb.get_instance_id()
				bcast_pos[bi] = bb.global_position
				bcast_rects[bi] = bb.combat_sight_rect()
			for target_team in _live_masks:
				var rep_side: String = rep_by_team.get(target_team, "")
				if rep_side.is_empty(): continue
				var bkey: Array = []
				var enemy_bcast: Array = []
				for bi in bcast_n:
					var bb: Building = bcast_buildings[bi]
					if BattleRequest.friendly(rep_side, bb.side): continue
					enemy_bcast.append(bb)
					bkey.append(bcast_ids[bi])
					bkey.append(bcast_pos[bi])
					bkey.append(bcast_rects[bi])
				if enemy_bcast.is_empty(): continue
				var bmask: Image = _broadcast_masks.get(target_team)
				if bmask == null or bmask.get_width() != width or bkey != _broadcast_keys.get(target_team):
					if bmask == null or bmask.get_width() != width:
						bmask = Image.create(width, width, false, Image.FORMAT_LA8)
						_broadcast_masks[target_team] = bmask
					bmask.fill(Color.TRANSPARENT)
					for bb_any in enemy_bcast:
						var bb: Building = bb_any
						var idxs := _building_sight_indices(bb)
						for idx_i in range(idxs.size()):
							var ci := idxs[idx_i]
							bmask.set_pixel(ci % width, ci / width, Color.WHITE)
						SightBatch.raster_disc(bmask, width, bb.global_position, SUPERWEAPON_REVEAL_RADIUS)
					_broadcast_keys[target_team] = bkey
				(_live_masks[target_team] as Image).blit_rect_mask(bmask, bmask, full_area, Vector2i.ZERO)
		for batch: SightBatch in batches.values():
			if batch.points.size() >= 24 and OS.get_processor_count() > 2:
				batch.task = WorkerThreadPool.add_task(batch.rasterize, false, "Alliance sight")
			else:
				batch.rasterize()
	# Only a vacated footprint starts a scout timer. A stationary scout that dies
	# or a separate temporary reveal must not refresh it for five more seconds.
	var vanished_old := _vanished_old_buf
	vanished_old.clear()
	if use_inplace and seen_prev < prev_total:
		var drop_ids: Array = []
		for id in scouts:
			var actor = _scout_actors.get(id)
			if not is_instance_valid(actor) or actor._fog_scout_epoch != cur_epoch:
				vanished_old.append(scouts[id])
				drop_ids.append(id)
		for id in drop_ids:
			scouts.erase(id)
			_scout_actors.erase(id)
	var remaining := SCOUT_SIGHT_SECONDS - (sight_clock - _scout_sample_time)
	if remaining > 0:
		_hold_vacated_scouts_delta(scouts, remaining, moved_old, moved_cur, kept_count, vanished_old)
	_scouts = scouts
	_tracked_scouts_ref = scouts
	_scout_sample_time = sight_clock
	if has_batches:
		if use_native_live:
			_apply_live_bytes()
		else:
			for batch: SightBatch in batches.values():
				if batch.task >= 0: WorkerThreadPool.wait_for_task_completion(batch.task)
			_apply_live_masks()
	_hold_active_superweapons()
	if battle.allied_state.get("commander_orders", EMPTY_DICT).get("su", EMPTY_DICT).has("burn_left"):
		for side:String in visible_cells:
			if BattleRequest.friendly("ally",side):
				visible_cells[side].fill(1)
				explored_cells[side].fill(1)
	elif GM.reveal_map:
		for side:String in visible_cells:
			if BattleRequest.friendly("ally",side):
				visible_cells[side].fill(1)
	_publish_combat_sight()

func forget_observed_removal(building: Building) -> void:
	var point := building.global_position
	if building_memory.records.has(point) and (BattleRequest.friendly("ally", building.side) or (is_visible_at("ally", point) and battle.actor_visible_to("ally", building))):
		building_memory.forget(point)

func _publish_combat_sight() -> void:
	var _call_log_scope = _COUNTERS.enter(45) if _COUNTERS.owner != 0 else null
	var b_units: Array = battle.units
	var b_buildings: Array = battle.buildings
	if _COUNTERS.owner != 0: _COUNTERS.iterations(45, b_units.size() + b_buildings.size())
	var observed := {}
	var ally_friend_slots: PackedByteArray = BattleRequest.ally_friend_slots()
	var af_len := ally_friend_slots.size()
	var use_fog_fast: bool = battle.fog == self and visible_cells.has("ally")
	var ally_cells: PackedByteArray = visible_cells.ally if use_fog_fast else PackedByteArray()
	var map_sz: float = battle.map_size
	var w: int = width
	var has_buoys: bool = get_tree().has_group(Unit.FactionCards.BUOYS)
	var no_mirage: bool = Ra3Mirage._source_ids.is_empty()
	var vis_mask: int = Unit._SF_VISIBLE if AlliedAbilities._dive_cloak_ids.is_empty() else (Unit._SF_VISIBLE | Unit._SF_PROG_V1)
	for entry in b_units:
		if not is_instance_valid(entry):
			continue
		var u: Unit = entry
		var new_vis: bool = false
		if u.embarked_in == null:
			var u_slot := u._side_slot
			if u_slot < af_len and ally_friend_slots[u_slot] != 0:
				new_vis = true
			elif use_fog_fast:
				var p := u.global_position
				var in_fog := p.x < 0.0 or p.y < 0.0 or p.x >= map_sz or p.y >= map_sz or ally_cells[int(p.y * INV_CELL) * w + int(p.x * INV_CELL)] == 0
				var us: Dictionary = u.special
				var u_sz := us.size()
				var u_sf := 0 if u_sz == 0 else (u._special_flags if u._sk_len == u_sz else u._sync_special_flags())
				if in_fog:
					if (not has_buoys or not u.is_naval) and (u_sf & Unit._SF_VISIBLE) == 0:
						new_vis = false
					else:
						new_vis = battle.actor_visible_to_slot(BattleRequest.SLOT_ALLY, "ally", u, null, false, null, ally_cells)
				elif no_mirage and not u._is_underwater_type and (u_sf & vis_mask) == 0:
					new_vis = true
				else:
					new_vis = battle.actor_visible_to_slot(BattleRequest.SLOT_ALLY, "ally", u, null, false, null, ally_cells)
			else:
				new_vis = battle.actor_visible_to_slot(BattleRequest.SLOT_ALLY, "ally", u)
		if u.visible != new_vis:
			u.visible = new_vis
			if new_vis:
				u.queue_redraw()
		if not new_vis and u.hovered:
			u.set_hovered(false)
	var mem_records: Dictionary = building_memory.records
	var has_memory := not mem_records.is_empty()
	for entry in b_buildings:
		if not is_instance_valid(entry):
			continue
		var b: Building = entry
		var b_slot := b._side_slot
		var is_ally_side: bool = b_slot < af_len and ally_friend_slots[b_slot] != 0
		var new_vis: bool
		var in_ally_sight := false
		var p := b.global_position
		if is_ally_side:
			new_vis = true
		elif use_fog_fast:
			var cell_vis := p.x >= 0.0 and p.y >= 0.0 and p.x < map_sz and p.y < map_sz and ally_cells[int(p.y * INV_CELL) * w + int(p.x * INV_CELL)] != 0
			in_ally_sight = cell_vis
			var bs: Dictionary = b.special
			var b_sz := bs.size()
			var b_sf := 0 if b_sz == 0 else (b._b_sflags if b._b_sk_len == b_sz else b._sync_b_special_flags())
			if not cell_vis:
				if (b_sf & Building._BSF_FOG_VIS) == 0:
					new_vis = false
				else:
					new_vis = battle.actor_visible_to_slot(BattleRequest.SLOT_ALLY, "ally", b, null, false, null, ally_cells)
			elif no_mirage and b_sf == 0:
				new_vis = true
			else:
				new_vis = battle.actor_visible_to_slot(BattleRequest.SLOT_ALLY, "ally", b, null, false, null, ally_cells)
		else:
			new_vis = battle.actor_visible_to_slot(BattleRequest.SLOT_ALLY, "ally", b)
		if b.visible != new_vis:
			b.visible = new_vis
		if not new_vis and b.hovered:
			b.set_hovered(false)
		if new_vis and not b.is_queued_for_deletion() and b.hp > 0.0 and not b._dead:
			if is_ally_side:
				if has_memory and mem_records.has(p):
					building_memory.forget(p)
					has_memory = not mem_records.is_empty()
			elif (b._bid_flags & Building._BF_R3REAPERTURRET) == 0 and (in_ally_sight if use_fog_fast else is_visible_at("ally", p)):
				observed[p] = true
				building_memory.observe(b)
	building_memory.publish(self, observed)
	_sync_mask()

func _sync_mask() -> void:
	var _call_log_scope = _COUNTERS.enter(44) if _COUNTERS.owner != 0 else null
	var initial := mask_image == null
	var visible_now: PackedByteArray = visible_cells.ally
	var explored_now: PackedByteArray = explored_cells.ally
	if _native_api != null:
		var res: Array = _native_api.fog_sync_rgba(visible_now, explored_now, _previous_visible, _previous_explored, _mask_rgba, _EXPLORED_ALPHA_BYTE, initial)
		if not bool(res[0]):
			return
		minimap_mask_revision += 1
		var craters_n := battle.get_node_or_null(_SN_BUILDING_CRATERS)
		if craters_n != null: craters_n.reveal(battle)
		if initial:
			mask_image = Image.create(width, width, false, Image.FORMAT_RGBA8)
		var rgba_out: PackedByteArray = res[1]
		var start_fade: PackedInt32Array = res[2]
		var clear_fade: PackedInt32Array = res[3]
		var check_exp: PackedInt32Array = res[4]
		if not _fading_cells.is_empty() and not clear_fade.is_empty():
			for ci in clear_fade:
				_fading_cells.erase(ci)
		for si in start_fade:
			_fading_cells[si] = 0.0
		if not check_exp.is_empty():
			var has_f := not _fading_cells.is_empty()
			for ei in check_exp:
				if not has_f or not _fading_cells.has(ei):
					rgba_out[(ei << 2) | 3] = _EXPLORED_ALPHA_BYTE
		_mask_rgba = rgba_out
		_previous_visible = visible_now.duplicate()
		_previous_explored = explored_now.duplicate()
		mask_image.set_data(width, width, false, Image.FORMAT_RGBA8, _mask_rgba)
		_upload_mask()
		return
	var explored_same := not initial and explored_now == _previous_explored
	if explored_same and visible_now == _previous_visible:
		return
	minimap_mask_revision += 1
	var craters := battle.get_node_or_null(_SN_BUILDING_CRATERS)
	if craters != null: craters.reveal(battle)
	if initial or _mask_rgba.size() != width * width * 4:
		mask_image = Image.create(width, width, false, Image.FORMAT_RGBA8)
		_mask_rgba.resize(width * width * 4)
		_mask_rgba.fill(0)
	# Compare unchanged spans in native packed-array code before visiting individual cells.
	const CHUNK := 512
	var start := 0
	while start < visible_now.size():
		var end := mini(start + CHUNK, visible_now.size())
		if initial or visible_now.slice(start, end) != _previous_visible.slice(start, end) or (not explored_same and explored_now.slice(start, end) != _previous_explored.slice(start, end)):
			_sync_mask_span(start, end, visible_now, explored_now, initial)
		start = end
	_previous_visible = visible_now.duplicate()
	if not explored_same: _previous_explored = explored_now.duplicate()
	mask_image.set_data(width, width, false, Image.FORMAT_RGBA8, _mask_rgba)
	_upload_mask()

func _sync_mask_span(start: int, end: int, visible_now: PackedByteArray, explored_now: PackedByteArray, initial: bool) -> void:
	if _COUNTERS.owner != 0: _COUNTERS.iterations(44,end-start)
	var rgba := _mask_rgba
	if initial:
		for i in range(start, end):
			if visible_now[i] != 0:
				rgba[(i << 2) | 3] = 0
				_fading_cells.erase(i)
			elif explored_now[i] != 0:
				rgba[(i << 2) | 3] = _EXPLORED_ALPHA_BYTE
			else:
				rgba[(i << 2) | 3] = 255
				_fading_cells.erase(i)
	else:
		var prev_vis := _previous_visible
		var prev_exp := _previous_explored
		var has_fade := not _fading_cells.is_empty()
		for i in range(start, end):
			var current_visible := visible_now[i]
			var current_explored := explored_now[i]
			if current_visible == prev_vis[i] and current_explored == prev_exp[i]:
				continue
			if current_visible != 0:
				rgba[(i << 2) | 3] = 0
				if has_fade: _fading_cells.erase(i)
			elif current_explored != 0:
				if prev_vis[i] != 0:
					_fading_cells[i] = 0.0
					has_fade = true
					rgba[(i << 2) | 3] = 0
				elif not has_fade or not _fading_cells.has(i):
					rgba[(i << 2) | 3] = _EXPLORED_ALPHA_BYTE
			else:
				rgba[(i << 2) | 3] = 255
				if has_fade: _fading_cells.erase(i)
	_mask_rgba = rgba

## Rebuilds never restart a fade; only regaining real sight resets its timer.
func _advance_visual(delta: float) -> void:
	var _call_log_scope = _COUNTERS.enter(46) if _COUNTERS.owner != 0 else null
	if mask_image == null or _fading_cells.is_empty() or delta <= 0.0:
		return
	if _COUNTERS.owner != 0: _COUNTERS.iterations(46,_fading_cells.size())
	var changed := false
	var rgba := _mask_rgba
	var inv_fade := 1.0 / FOG_RETURN_FADE
	var exp_scale := EXPLORED_OPACITY * 255.0
	var done_keys: Array = []
	for i in _fading_cells:
		var age: float = float(_fading_cells[i]) + delta
		_fading_cells[i] = age
		var a8 := int(roundf(exp_scale * clampf(age * inv_fade, 0.0, 1.0)))
		var off := (int(i) << 2) | 3
		if rgba[off] != a8:
			rgba[off] = a8
			changed = true
		if age >= FOG_RETURN_FADE:
			done_keys.append(i)
	for k in done_keys:
		_fading_cells.erase(k)
	_mask_rgba = rgba
	if changed:
		mask_image.set_data(width, width, false, Image.FORMAT_RGBA8, _mask_rgba)
		_upload_mask()

func _upload_mask() -> void:
	var _call_log_scope = _COUNTERS.enter(22) if _COUNTERS.owner != 0 else null
	if texture == null:
		texture = ImageTexture.create_from_image(mask_image)
	else:
		texture.update(mask_image)
	if is_visible_in_tree():
		queue_redraw()

func _draw() -> void:
	if texture != null:
		draw_texture_rect(texture, Rect2(Vector2.ZERO, Vector2.ONE * width * CELL), false)
