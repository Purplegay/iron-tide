extends RefCounted
## One admission per distinct computer-controlled unit and rendered frame.
## Pending records use battle snapshot actor references, never instance IDs.
const LIMITS := [128,64,32,16]
const WAITING := "ai_dispatch_waiting"
const COMBAT_WINDOW := 2.0
const NORMAL_SHARE_DIVISOR := 4
const _AIR_RELIEF = preload("res://scripts/world/air_relief.gd")
const _ASSEMBLY = preload("res://scripts/world/skirmish_assembly.gd")
const _BLOCKED_ROUTE = preload("res://scripts/world/ai_blocked_route.gd")
const _FORTRESS_CREW = preload("res://scripts/world/skirmish_fortress_crew.gd")
var frame := -1
var admitted := {}
var _admitted_list: Array = []
var _admitted_count := 0
var _admit_gen := 0
var _self_id := 0
var limit := 128
var _combat_watch: Dictionary = {}
var _tracked_waiting: Dictionary = {}
var _wait_seq: int = 1

func _init() -> void:
	_self_id = get_instance_id()

func _sync_waiting_tracking(waiting: Dictionary) -> void:
	_tracked_waiting = waiting
	for unit in waiting.keys():
		if is_instance_valid(unit) and unit is Unit:
			var u: Unit = unit
			u._dispatch_wait_seq = _wait_seq
			_wait_seq += 1
			if not u._is_ally and _in_combat(u):
				_combat_watch[u] = true

func _begin(world) -> void:
	var now := Engine.get_process_frames()
	if frame == now: return
	frame = now
	_admit_gen += 1
	admitted.clear()
	_admitted_list.clear()
	_admitted_count = 0
	var lim: int = LIMITS[world.frame_pacing.tier] if is_instance_valid(world.frame_pacing) else LIMITS[0]
	limit = lim
	var waiting_raw = world.allied_state.get(WAITING)
	if waiting_raw == null: return
	var waiting: Dictionary = waiting_raw
	if waiting.is_empty(): return
	if not is_same(_tracked_waiting, waiting):
		_sync_waiting_tracking(waiting)
	var tick := Engine.get_physics_frames()
	# Only classify requests when they actually compete for this frame.
	var congested := waiting.size() > lim
	var teams: Dictionary = BattleRequest.house_teams
	if BattleRequest._team_by_slot_count != teams.size():
		BattleRequest.sync_team_slots()
	var tbs: PackedInt32Array = BattleRequest._team_by_slot
	var tbs_len := tbs.size()
	var enemy_slot := BattleRequest.SLOT_ENEMY
	var sid := _self_id
	var gen := _admit_gen
	if not congested:
		var stale: Array = []
		for unit in waiting.keys():
			if not is_instance_valid(unit) or not unit is Unit:
				stale.append(unit)
				continue
			var entry: Dictionary = waiting[unit]
			var u: Unit = unit
			var sl := u._side_slot
			if u._dead or u.hp <= 0.0 or u.is_queued_for_deletion() or u._is_ally or u.side != entry["owner"] or (sl != enemy_slot and not (sl >= 0 and sl < tbs_len and tbs[sl] >= 0) and not (sl >= tbs_len and teams.has(u.side))):
				stale.append(unit)
				continue
			var pt = entry.get("path_tick")
			if pt != null:
				var pt_i: int = int(pt)
				if tick < pt_i or tick - pt_i > 4:
					entry.erase("path_tick")
			if entry.size() == 1:
				stale.append(unit)
				continue
			admitted[u] = true
			_admitted_list.append(u)
			u._dispatch_admit_owner = sid
			u._dispatch_admit_gen = gen
		if not stale.is_empty():
			for dead_u in stale:
				waiting.erase(dead_u)
		_admitted_count = _admitted_list.size()
		return
	var normal_quota := lim >> 2
	var combat: Array = []
	var combat_seqs: PackedInt64Array = PackedInt64Array()
	var combat_set := {}
	var stale_c: Array = []
	var c_len := 0
	if not _combat_watch.is_empty():
		# Freed object keys can compare equal during Dictionary iteration. Walk
		# a bounded snapshot and rebuild the watch in its original order.
		var watched := _combat_watch.keys()
		_combat_watch.clear()
		for unit in watched:
			if not is_instance_valid(unit) or not (unit is Unit):
				continue
			var u: Unit = unit
			if u._dead or u.hp <= 0.0 or u.is_queued_for_deletion() or u._is_ally:
				if waiting.has(unit): stale_c.append(unit)
				continue
			var in_c: bool = u._return_timer > 0.0 or u._hp_flash > 0.0 or u._muzzle > 0.0
			if not in_c:
				var ex: float = u._ai_exchange_at
				if ex == -2.0:
					var sp: Dictionary = u.special
					if not sp.is_empty() and sp.has("ai_exchange_at"):
						ex = float(sp["ai_exchange_at"])
					else:
						ex = -1.0
					u._ai_exchange_at = ex
				if ex >= 0.0:
					var since: float = u._anim - ex
					in_c = since >= 0.0 and since < COMBAT_WINDOW
			if not in_c:
				continue
			_combat_watch[u] = true
			var e_raw = waiting.get(u)
			if e_raw == null: continue
			var e: Dictionary = e_raw
			var sl := u._side_slot
			if u.side != e["owner"] or (sl != enemy_slot and not (sl >= 0 and sl < tbs_len and tbs[sl] >= 0) and not (sl >= tbs_len and teams.has(u.side))):
				stale_c.append(u)
				continue
			var pt = e.get("path_tick")
			if pt != null:
				var pt_i: int = int(pt)
				if tick < pt_i or tick - pt_i > 4:
					e.erase("path_tick")
			if e.size() == 1:
				stale_c.append(u)
				continue
			combat_set[u] = true
			var s_val: int = u._dispatch_wait_seq
			if c_len < lim:
				combat.append(u)
				combat_seqs.append(s_val)
				var j := c_len
				c_len += 1
				while j > 0 and combat_seqs[j - 1] > s_val:
					combat_seqs[j] = combat_seqs[j - 1]
					combat[j] = combat[j - 1]
					j -= 1
				combat_seqs[j] = s_val
				combat[j] = u
			elif s_val < combat_seqs[lim - 1]:
				var j := lim - 1
				while j > 0 and combat_seqs[j - 1] > s_val:
					combat_seqs[j] = combat_seqs[j - 1]
					combat[j] = combat[j - 1]
					j -= 1
				combat_seqs[j] = s_val
				combat[j] = u
	var n_cap := maxi(normal_quota, lim - c_len)
	var normal: Array = []
	var n_len := 0
	for unit in waiting.keys():
		if not combat_set.is_empty() and combat_set.has(unit): continue
		if not is_instance_valid(unit) or not unit is Unit:
			stale_c.append(unit)
			continue
		var u: Unit = unit
		var entry: Dictionary = waiting[u]
		var sl := u._side_slot
		if u._dead or u.hp <= 0.0 or u.is_queued_for_deletion() or u._is_ally or u.side != entry["owner"] or (sl != enemy_slot and not (sl >= 0 and sl < tbs_len and tbs[sl] >= 0) and not (sl >= tbs_len and teams.has(u.side))):
			stale_c.append(u)
			continue
		var pt = entry.get("path_tick")
		if pt != null:
			var pt_i: int = int(pt)
			if tick < pt_i or tick - pt_i > 4:
				entry.erase("path_tick")
		if entry.size() == 1:
			stale_c.append(u)
			continue
		if u._return_timer > 0.0 or u._hp_flash > 0.0 or u._muzzle > 0.0:
			_combat_watch[u] = true
			if c_len < lim:
				var s_val: int = u._dispatch_wait_seq
				combat.append(u)
				combat_seqs.append(s_val)
				var j := c_len
				c_len += 1
				while j > 0 and combat_seqs[j - 1] > s_val:
					combat_seqs[j] = combat_seqs[j - 1]
					combat[j] = combat[j - 1]
					j -= 1
				combat_seqs[j] = s_val
				combat[j] = u
				n_cap = maxi(normal_quota, lim - c_len)
			continue
		normal.append(u)
		n_len += 1
		if n_len >= n_cap:
			break
	if not stale_c.is_empty():
		for dead_u in stale_c:
			waiting.erase(dead_u)
	# Oldest first inside each group. Give any unused share to the other group.
	var combat_seats := mini(c_len, lim - mini(normal_quota, n_len))
	for i in combat_seats:
		var cu: Unit = combat[i]
		admitted[cu] = true
		_admitted_list.append(cu)
		cu._dispatch_admit_owner = sid
		cu._dispatch_admit_gen = gen
	for i in mini(n_len, lim - combat_seats):
		var nu: Unit = normal[i]
		admitted[nu] = true
		_admitted_list.append(nu)
		nu._dispatch_admit_owner = sid
		nu._dispatch_admit_gen = gen
	_admitted_count = _admitted_list.size()

static func record_exchange(attacker, target) -> void:
	if not is_instance_valid(attacker) or not is_instance_valid(target): return
	if not (attacker is Unit or attacker is Building) or not (target is Unit or target is Building): return
	if BattleRequest.friendly(attacker.side, target.side): return
	if attacker is Unit:
		var au: Unit = attacker
		if not au._is_ally and (au._side_slot == BattleRequest.SLOT_ENEMY or BattleRequest.house_teams.has(au.side)):
			au._ai_exchange_at = au._anim
			au.special.ai_exchange_at = au._anim
			if au._combat_world != null: au._combat_world.ai_dispatch._combat_watch[au] = true
	if target is Unit:
		var tu: Unit = target
		if not tu._is_ally and (tu._side_slot == BattleRequest.SLOT_ENEMY or BattleRequest.house_teams.has(tu.side)):
			tu._ai_exchange_at = tu._anim
			tu.special.ai_exchange_at = tu._anim
			if tu._combat_world != null: tu._combat_world.ai_dispatch._combat_watch[tu] = true

static func _in_combat(unit) -> bool:
	if unit._return_timer > 0.0 or unit._hp_flash > 0.0 or unit._muzzle > 0.0: return true
	var ex: float = unit._ai_exchange_at
	if ex == -2.0:
		var sp: Dictionary = unit.special
		ex = float(sp["ai_exchange_at"]) if (not sp.is_empty() and sp.has("ai_exchange_at")) else -1.0
		unit._ai_exchange_at = ex
	if ex < 0.0: return false
	var since: float = unit._anim - ex
	return since >= 0.0 and since < COMBAT_WINDOW

func _admit(world,unit) -> bool:
	var now := Engine.get_process_frames()
	if frame != now:
		_begin(world)
	if unit is Unit:
		var u: Unit = unit
		if u._dispatch_admit_owner == _self_id and u._dispatch_admit_gen == _admit_gen:
			return true
		if _admitted_count >= limit:
			return false
		u._dispatch_admit_owner = _self_id
		u._dispatch_admit_gen = _admit_gen
		admitted[u] = true
		_admitted_list.append(u)
		_admitted_count += 1
		return true
	if admitted.has(unit): return true
	if _admitted_count >= limit: return false
	admitted[unit] = true
	_admitted_list.append(unit)
	_admitted_count += 1
	return true

func _entry(world,unit) -> Dictionary:
	# Allocate mutable queue records only on insertion, preserving existing owners.
	var state:Dictionary=world.allied_state
	var waiting=state.get(WAITING)
	if waiting==null:
		waiting={}
		state[WAITING]=waiting
		_tracked_waiting = waiting
	elif not is_same(_tracked_waiting, waiting):
		_sync_waiting_tracking(waiting)
	var entry=waiting.get(unit)
	if entry==null:
		entry={"owner":unit.side}
		waiting[unit]=entry
		if unit is Unit:
			(unit as Unit)._dispatch_wait_seq = _wait_seq
			_wait_seq += 1
	return entry

func allow_ai_unit(world: Battle, u: Unit) -> bool:
	if not world.skirmish: return true
	if frame != Engine.get_process_frames():
		_begin(world)
	if u._dispatch_admit_owner != _self_id or u._dispatch_admit_gen != _admit_gen:
		if _admitted_count >= limit:
			var state: Dictionary = world.allied_state
			var waiting = state.get(WAITING)
			if waiting == null:
				waiting = {}
				state[WAITING] = waiting
				_tracked_waiting = waiting
			elif not is_same(_tracked_waiting, waiting):
				_sync_waiting_tracking(waiting)
			var wdict: Dictionary = waiting
			var entry = wdict.get(u)
			if entry == null:
				entry = {"owner": u.side}
				wdict[u] = entry
				u._dispatch_wait_seq = _wait_seq
				_wait_seq += 1
			var tick := Engine.get_physics_frames()
			var edict: Dictionary = entry
			if edict.get("path_tick", -1) != tick: edict["path_tick"] = tick
			return false
		u._dispatch_admit_owner = _self_id
		u._dispatch_admit_gen = _admit_gen
		admitted[u] = true
		_admitted_list.append(u)
		_admitted_count += 1
	var waiting_raw = world.allied_state.get(WAITING)
	if waiting_raw != null:
		var wdict: Dictionary = waiting_raw
		var entry_raw = wdict.get(u)
		if entry_raw != null:
			var edict: Dictionary = entry_raw
			edict.erase("path_tick")
			if edict.size() == 1: wdict.erase(u)
	return true

func allow(world, unit) -> bool:
	if not world.skirmish: return true
	if unit is Unit:
		var u: Unit = unit
		if u._is_ally or (u._side_slot != BattleRequest.SLOT_ENEMY and not BattleRequest.house_teams.has(u.side)): return true
		if world is Battle:
			return allow_ai_unit(world, u)
	elif not BattleRequest.is_ai_house(unit.side):
		return true
	if not _admit(world,unit):
		var entry := _entry(world,unit)
		var tick := Engine.get_physics_frames()
		if entry.get("path_tick", -1) != tick: entry.path_tick = tick
		return false
	var waiting = world.allied_state.get(WAITING)
	if waiting != null and waiting.has(unit):
		var entry: Dictionary = waiting[unit]
		entry.erase("path_tick")
		if entry.size()==1: waiting.erase(unit)
	return true

# Target acquisition can wait in the same fair queue as other AI decisions.
# A grant wakes the ordinary unit think path, where current orders still win.
func allow_scan_ai_unit(world: Battle, u: Unit) -> bool:
	if not world.skirmish: return true
	if frame != Engine.get_process_frames():
		_begin(world)
	if u._dispatch_admit_owner != _self_id or u._dispatch_admit_gen != _admit_gen:
		if _admitted_count >= limit:
			var state: Dictionary = world.allied_state
			var waiting = state.get(WAITING)
			if waiting == null:
				waiting = {}
				state[WAITING] = waiting
				_tracked_waiting = waiting
			elif not is_same(_tracked_waiting, waiting):
				_sync_waiting_tracking(waiting)
			var wdict: Dictionary = waiting
			var entry = wdict.get(u)
			if entry == null:
				entry = {"owner": u.side, "scan": true}
				wdict[u] = entry
				u._dispatch_wait_seq = _wait_seq
				_wait_seq += 1
			elif not (entry as Dictionary).has("scan"):
				(entry as Dictionary)["scan"] = true
			return false
		u._dispatch_admit_owner = _self_id
		u._dispatch_admit_gen = _admit_gen
		admitted[u] = true
		_admitted_list.append(u)
		_admitted_count += 1
	var waiting_raw = world.allied_state.get(WAITING)
	if waiting_raw != null:
		var wdict: Dictionary = waiting_raw
		var entry_raw = wdict.get(u)
		if entry_raw != null:
			var edict: Dictionary = entry_raw
			edict.erase("scan")
			if edict.size() == 1: wdict.erase(u)
	return true

func allow_scan(world, unit) -> bool:
	if not world.skirmish: return true
	if unit is Unit:
		var u: Unit = unit
		if u._is_ally or (u._side_slot != BattleRequest.SLOT_ENEMY and not BattleRequest.house_teams.has(u.side)): return true
		if world is Battle:
			return allow_scan_ai_unit(world, u)
	elif not BattleRequest.is_ai_house(unit.side):
		return true
	if not _admit(world,unit):
		var entry := _entry(world,unit)
		if not entry.has("scan"): entry.scan = true
		return false
	var waiting = world.allied_state.get(WAITING)
	if waiting != null and waiting.has(unit):
		var entry:Dictionary = waiting[unit]
		entry.erase("scan")
		if entry.size()==1: waiting.erase(unit)
	return true

static func retail_order_allowed(world,unit,order: Dictionary) -> bool:
	if order.has("yr_skirmish_team"):
		return unit.special.get("yr_skirmish_team") == order.yr_skirmish_team and (order.kind != "attack" or (world.actor_alive(order.target) and world.actor_visible_to(unit.side,order.target)))
	return not unit.special.has("yr_skirmish_team") or order.get("air_relief",false) or order.kind == "detour"

func submit(world, unit, order: Dictionary) -> void:
	if is_instance_valid(unit) and not retail_order_allowed(world,unit,order): return
	if is_instance_valid(unit) and unit.special.get("expedition_objective","")=="command":return
	if is_instance_valid(unit) and _AIR_RELIEF.blocks_order(world,unit,order): return
	if not world.actor_alive(unit) or not BattleRequest.is_ai_house(unit.side): return
	if _admit(world,unit):
		cancel_order(world,unit)
		_apply(world,unit,order)
	else:
		_entry(world,unit).order = order
		if not unit.special.has("ai_dispatch_pending"): unit.special.ai_dispatch_pending = true

static func cancel_order(world,unit) -> void:
	if not unit.special.erase("ai_dispatch_pending"): return
	var waiting_raw = world.allied_state.get(WAITING)
	if waiting_raw != null:
		var waiting: Dictionary = waiting_raw
		if waiting.has(unit):
			waiting[unit].erase("order")
			if waiting[unit].size()==1: waiting.erase(unit)

func defer_job(world,unit,kind:String,value) -> bool:
	if _admit(world,unit):
		var waiting_raw = world.allied_state.get(WAITING)
		if waiting_raw != null:
			var waiting: Dictionary = waiting_raw
			var entry_raw = waiting.get(unit)
			if entry_raw != null:
				var entry: Dictionary = entry_raw
				var jobs_raw = entry.get("jobs")
				if jobs_raw != null:
					var jdict: Dictionary = jobs_raw
					jdict.erase(kind)
					if jdict.is_empty(): entry.erase("jobs")
					if entry.size()==1: waiting.erase(unit)
		return false
	var entry_new := _entry(world,unit)
	var jobs_existing = entry_new.get("jobs")
	var jobs: Dictionary
	if jobs_existing != null:
		jobs = jobs_existing
	else:
		jobs = {}
		entry_new["jobs"] = jobs
	# Marker jobs and object targets are idempotent. Leave structured intents
	# and micro timing on their existing latest-payload path.
	if kind == "operations" or kind == "recover" or kind == "board":
		if is_same(jobs.get(kind), value): return true
	jobs[kind] = value
	return true

func pump(world) -> void:
	if not world.skirmish or world.paused or world.ended or world.get_tree().paused: return
	if frame != Engine.get_process_frames():
		_begin(world)
	var waiting_raw = world.allied_state.get(WAITING)
	if waiting_raw == null: return
	var waiting: Dictionary = waiting_raw
	if waiting.is_empty(): return
	var contacts := {}
	var phys_next := Engine.get_physics_frames() + 1
	var idx := 0
	while idx < _admitted_list.size():
		var unit = _admitted_list[idx]
		idx += 1
		var entry_raw = waiting.get(unit)
		if entry_raw == null: continue
		var entry: Dictionary = entry_raw
		if not is_instance_valid(unit) or not unit is Unit:
			waiting.erase(unit)
			continue
		var u: Unit = unit
		if u._dead or u.hp <= 0.0 or u.is_queued_for_deletion() or u.side != entry["owner"]:
			waiting.erase(u)
			continue
		var order_raw = entry.get("order")
		var jobs_raw = entry.get("jobs")
		if entry.erase("scan"):
			u._scan_grant_until = phys_next
			u._think_timer = 0.0
		if order_raw != null: entry.erase("order")
		if jobs_raw != null: entry.erase("jobs")
		if not u.special.is_empty(): u.special.erase("ai_dispatch_pending")
		if entry.size() == 1: waiting.erase(u)
		if order_raw != null and not (order_raw as Dictionary).is_empty(): _apply(world, u, order_raw)
		if jobs_raw == null: continue
		var jobs: Dictionary = jobs_raw
		if jobs.is_empty() or u._dead or u.hp <= 0.0 or u.is_queued_for_deletion() or u.side != entry["owner"] or (not u.special.is_empty() and u.special.has("yr_skirmish_team")): continue
		var ai = world.house_controllers.get(u.side, world.skirmish_ai)
		if not is_instance_valid(ai): continue
		if jobs.has("recover") and not world.owned_building_ids(u.side).has(world.roster_id("GACNST", u.side)):
			ai._recover_base()
			if u._dead or u.hp <= 0.0 or u.is_queued_for_deletion(): continue
		if jobs.has("interaction"):
			var task: Dictionary = jobs.interaction
			if world.actor_alive(task.target) and AlliedAbilities.use(u, task.action, task.target): ai._army.erase(u)
		if jobs.has("board"):
			var ship = jobs.board
			if world.actor_alive(ship) and ship.side == u.side and u.special.get("ai_carrier") == ship:
				if ship.unit_id == "BFRT":
					_FORTRESS_CREW.board(ai, u, ship)
				else: u.logistics.request_board(ship)
		var has_ops := jobs.has("operations")
		var has_micro := jobs.has("micro")
		if not has_ops and not has_micro: continue
		if has_ops: ai.Operations.unit_decision(ai, u, null, contacts)
		if has_micro: ai.Micro.unit_decision(ai, u, null, jobs.micro, contacts)

static func _apply(world, unit, order: Dictionary) -> void:
	if not retail_order_allowed(world,unit,order): return
	if order.get("air_relief",false) and _AIR_RELIEF.assignment(world,unit).is_empty(): return
	if _AIR_RELIEF.blocks_order(world,unit,order): return
	if unit.embarked_in != null or unit.repairing or (not AlliedAbilities._frozen_candidates.is_empty() and AlliedAbilities.frozen(unit)): return
	match order.kind:
		"rally":
			_ASSEMBLY.park(world,unit,order.point)
		"advance":
			unit.special.erase("ai_assembly_point")
			unit.special.erase("ai_assembly_cursor")
			unit.special.erase("ai_assembly_retry")
			unit.cancel_stance()
			var goal: Vector2 = order.point
			var used: Array[Vector2] = []
			if not unit.is_air and world.path_service != null:
				if order.batch>0:
					var batch_id = order.batch
					var cand_units: Array = world._units_for_side(unit.side) if world is Battle else world.units
					for other in cand_units:
						if other == unit or not is_instance_valid(other): continue
						var ou: Unit = other
						if ou._dead or ou.hp <= 0.0 or ou.is_queued_for_deletion() or ou.special.is_empty(): continue
						if ou.special.get("ai_formation_batch", -1) == batch_id:
							used.append(ou.move_target)
				goal = world.resolve_move_slot(unit,goal,used,order.spacing)
			if _BLOCKED_ROUTE.failed(world,unit,order.point,goal): return
			unit.special.erase("ai_blocked_route")
			unit.order_move(goal,true)
			if order.batch>0 and not unit.is_air: unit.special.ai_formation_batch = order.batch
		"attack":
			var target = order.target
			if not is_instance_valid(target): return
			if target is Building and (target as Building).is_wall_type: return
			if target._dead or target.hp <= 0.0 or target.is_queued_for_deletion() or BattleRequest.friendly(unit.side,target.side) or not unit.attack_domain_valid(target): return
			if unit.logistics.ammo_max > 0 and (unit.logistics.ammo == 0 or unit.logistics.air_state in ["returning","rearming"]): return
			# Keep the active approach path and reload/burst for a repeated AI order.
			if unit.attack_ordered and is_same(unit.attack_target, target):
				return
			unit.order_target(target, false, false)
		"detour":
			if not unit.has_move_order or not unit.move_target.is_equal_approx(order.goal): return
			var via: Vector2 = world.path_service.nearest_reachable(unit.position+order.offset,unit.position,false,8,unit.is_amphibious)
			if via.is_finite() and via.distance_to(unit.position)>20:
				unit.order_move(via,order.attack)
				unit.queue_waypoint(order.goal,null,order.attack)
		"move": unit.order_move(order.point,order.attack)
		"area_guard":
			unit.order_guard()
			unit.cancel_stance()
			unit.special.campaign_area_guard=unit.position
			unit.special.yr_flak_post=order.site
		"guard": unit.order_guard()
		"stop": unit.order_stop()
