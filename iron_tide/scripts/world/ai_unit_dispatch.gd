extends RefCounted
## One admission per distinct computer-controlled unit and rendered frame.
## Pending records use battle snapshot actor references, never instance IDs.
const LIMITS := [128,64,32,16]
const WAITING := "ai_dispatch_waiting"
const COMBAT_WINDOW := 2.0
const NORMAL_SHARE_DIVISOR := 4
var frame := -1
var admitted := {}
var limit := 128

func _begin(world) -> void:
	var now := Engine.get_process_frames()
	if frame == now: return
	frame = now
	admitted.clear()
	var lim: int = LIMITS[world.frame_pacing.tier] if is_instance_valid(world.frame_pacing) else LIMITS[0]
	limit = lim
	var waiting_raw = world.allied_state.get(WAITING)
	if waiting_raw == null: return
	var waiting: Dictionary = waiting_raw
	if waiting.is_empty(): return
	var tick := Engine.get_physics_frames()
	# Only classify requests when they actually compete for this frame.
	var congested := waiting.size() > lim
	var normal_quota := lim >> 2
	var combat_quota := lim - normal_quota
	var combat: Array = []
	var normal: Array = []
	var stale: Array = []
	var teams: Dictionary = BattleRequest.house_teams
	var enemy_slot := BattleRequest.SLOT_ENEMY
	var c_len := 0
	var n_len := 0
	for unit in waiting:
		var entry: Dictionary = waiting[unit]
		if not is_instance_valid(unit) or not unit is Unit:
			stale.append(unit)
			continue
		var u: Unit = unit
		if u._dead or u.hp <= 0.0 or u.is_queued_for_deletion() or u._is_ally or u.side != entry["owner"] or (u._side_slot != enemy_slot and not teams.has(u.side)):
			stale.append(unit)
			continue
		# If no physics step happened between two renders, keep a path request
		# in line until its caller actually gets to use the reservation.
		var pt = entry.get("path_tick")
		if pt != null:
			var pt_i: int = int(pt)
			if tick < pt_i or tick - pt_i > 4:
				entry.erase("path_tick")
		if entry.size() == 1:
			stale.append(unit)
			continue
		if not congested:
			admitted[u] = true
			continue
		var in_combat: bool = u._return_timer > 0.0 or u._hp_flash > 0.0 or u._muzzle > 0.0
		if not in_combat:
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
				in_combat = since >= 0.0 and since < COMBAT_WINDOW
		if in_combat:
			if c_len < lim:
				combat.append(u)
				c_len += 1
		else:
			if n_len < lim:
				normal.append(u)
				n_len += 1
		if c_len >= combat_quota and n_len >= normal_quota:
			break
	if not stale.is_empty():
		for dead_u in stale:
			waiting.erase(dead_u)
	if congested:
		# Oldest first inside each group. Give any unused share to the other group.
		var combat_seats := mini(c_len, lim - mini(normal_quota, n_len))
		for i in combat_seats: admitted[combat[i]] = true
		for i in mini(n_len, lim - combat_seats): admitted[normal[i]] = true

static func record_exchange(attacker, target) -> void:
	if not is_instance_valid(attacker) or not is_instance_valid(target): return
	if not (attacker is Unit or attacker is Building) or not (target is Unit or target is Building): return
	if BattleRequest.friendly(attacker.side, target.side): return
	if attacker is Unit:
		var au: Unit = attacker
		if not au._is_ally and (au._side_slot == BattleRequest.SLOT_ENEMY or BattleRequest.house_teams.has(au.side)):
			au._ai_exchange_at = au._anim
			au.special.ai_exchange_at = au._anim
	if target is Unit:
		var tu: Unit = target
		if not tu._is_ally and (tu._side_slot == BattleRequest.SLOT_ENEMY or BattleRequest.house_teams.has(tu.side)):
			tu._ai_exchange_at = tu._anim
			tu.special.ai_exchange_at = tu._anim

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
	if frame != Engine.get_process_frames():
		_begin(world)
	if admitted.has(unit): return true
	if admitted.size() == limit: return false
	admitted[unit] = true
	return true

func _entry(world,unit) -> Dictionary:
	# Allocate mutable queue records only on insertion, preserving existing owners.
	var state:Dictionary=world.allied_state
	var waiting=state.get(WAITING)
	if waiting==null:
		waiting={}
		state[WAITING]=waiting
	var entry=waiting.get(unit)
	if entry==null:
		entry={"owner":unit.side}
		waiting[unit]=entry
	return entry

func allow(world, unit) -> bool:
	if not world.skirmish: return true
	if unit is Unit:
		var u: Unit = unit
		if u._is_ally or (u._side_slot != BattleRequest.SLOT_ENEMY and not BattleRequest.house_teams.has(u.side)): return true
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
func allow_scan(world, unit) -> bool:
	if not world.skirmish: return true
	if unit is Unit:
		var u: Unit = unit
		if u._is_ally or (u._side_slot != BattleRequest.SLOT_ENEMY and not BattleRequest.house_teams.has(u.side)): return true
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
	if is_instance_valid(unit) and preload("res://scripts/world/air_relief.gd").blocks_order(world,unit,order): return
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
	_begin(world)
	var waiting_raw = world.allied_state.get(WAITING)
	if waiting_raw == null: return
	var waiting: Dictionary = waiting_raw
	if waiting.is_empty(): return
	var contacts := {}
	var phys_next := Engine.get_physics_frames() + 1
	for unit in admitted:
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
					preload("res://scripts/world/skirmish_fortress_crew.gd").board(ai, u, ship)
				else: u.logistics.request_board(ship)
		var has_ops := jobs.has("operations")
		var has_micro := jobs.has("micro")
		if not has_ops and not has_micro: continue
		if has_ops: ai.Operations.unit_decision(ai, u, null, contacts)
		if has_micro: ai.Micro.unit_decision(ai, u, null, jobs.micro, contacts)

static func _apply(world, unit, order: Dictionary) -> void:
	if not retail_order_allowed(world,unit,order): return
	if order.get("air_relief",false) and preload("res://scripts/world/air_relief.gd").assignment(world,unit).is_empty(): return
	if preload("res://scripts/world/air_relief.gd").blocks_order(world,unit,order): return
	if unit.embarked_in != null or unit.repairing or (not AlliedAbilities._frozen_candidates.is_empty() and AlliedAbilities.frozen(unit)): return
	match order.kind:
		"rally":
			preload("res://scripts/world/skirmish_assembly.gd").park(world,unit,order.point)
		"advance":
			unit.special.erase("ai_assembly_point")
			unit.special.erase("ai_assembly_cursor")
			unit.special.erase("ai_assembly_retry")
			unit.cancel_stance()
			var goal: Vector2 = order.point
			var used: Array[Vector2] = []
			if not unit.is_air and world.path_service != null:
				if order.batch>0:
					for other in world.units:
						if world.actor_alive(other) and other != unit and other.special.get("ai_formation_batch",-1)==order.batch:
							used.append(other.move_target)
				goal = world.resolve_move_slot(unit,goal,used,order.spacing)
			if preload("res://scripts/world/ai_blocked_route.gd").failed(world,unit,order.point,goal): return
			unit.special.erase("ai_blocked_route")
			unit.order_move(goal,true)
			if order.batch>0 and not unit.is_air: unit.special.ai_formation_batch = order.batch
		"attack":
			var target = order.target
			if is_instance_valid(target) and target is Building and WallArt.is_wall(target.data): return
			if not world.actor_alive(target) or BattleRequest.friendly(unit.side,target.side) or not unit.attack_domain_valid(target): return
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
