extends RefCounted
## SOV02SMD (Deja Vu) map AI driver (81 retail AITriggerTypes) and TeamType script executor.

const Data = preload("res://data/ra2/sov02_ai.json")
const ScriptData = preload("res://data/ra2/sov02_script.json")

const ROOM_TO_HOUSE := {
	"BadGuy1": "BadGuy1 House",
	"BadGuy2": "BadGuy2 House",
	"BadGuy3": "BadGuy3 House",
	"Germany1": "German1 House",
	"Germany2": "German2 House",
	"Germany3": "German3 House",
	"Einstein": "Einstein House",
	"Player": "Player House",
	"Neutral": "Civilian House",
	"Temp": "Temp House",
}

const HOUSE_TO_SHORT := {
	"BadGuy1 House": "BadGuy1",
	"BadGuy2 House": "BadGuy2",
	"BadGuy3 House": "BadGuy3",
	"German1 House": "Germany1",
	"German2 House": "Germany2",
	"German3 House": "Germany3",
	"Einstein House": "Einstein",
	"Player House": "Player",
	"Civilian House": "Neutral",
	"Temp House": "Temp",
}

const AI_TICK_INTERVAL := 5.0
const AI_ROOMS := ["BadGuy1 House", "BadGuy2 House", "German1 House", "German2 House", "German3 House"]

static func canonical_room(name: String) -> String:
	return ROOM_TO_HOUSE.get(name, name)

static func waypoint(world, id: int) -> Vector2:
	var wps: Dictionary = world.NativeMaps.data(world.map_layout()).get("waypoints", {})
	var p = wps.get(str(id), [])
	if p is Array and p.size() >= 2:
		return Vector2(float(p[0]), float(p[1])) * 55.0
	return Vector2(world.map_size * 0.5, world.map_size * 0.5)

static func letter_to_wp(code: String) -> int:
	if code.is_empty(): return -1
	var n := 0
	for i in code.length():
		n = n * 26 + (code.unicode_at(i) - 64)
	return n - 1

static func room_buildings(world, room: String) -> Array:
	var out := []
	for b in world.buildings:
		if world.actor_alive(b) and not b.under_construction and b.side == "enemy" and str(b.special.get("deja_vu_room", "")) == room:
			out.append(b)
	return out

static func room_ids(world, room: String) -> Array:
	var out := []
	for b in room_buildings(world, room):
		out.append(b.building_id)
	return out

static func room_units(world, room: String) -> Array:
	var out := []
	for u in world.units:
		if world.actor_alive(u) and u.side == "enemy" and str(u.special.get("deja_vu_room", "")) == room:
			out.append(u)
	return out

static func _compare(lhs: float, rhs: float, comparator: int) -> bool:
	match comparator:
		0: return lhs < rhs
		1: return lhs <= rhs
		2: return absf(lhs - rhs) < 0.001
		3: return lhs >= rhs
		4: return lhs > rhs
		5: return absf(lhs - rhs) >= 0.001
	return lhs >= rhs

static func _count_type(world, side: String, room: String, obj_id: String) -> int:
	if obj_id.is_empty() or obj_id == "<none>": return 0
	var n := 0
	for b in world.buildings:
		if not world.actor_alive(b) or b.under_construction or b.side != side: continue
		if side == "enemy" and not room.is_empty() and str(b.special.get("deja_vu_room", "")) != room: continue
		if b.building_id == obj_id: n += 1
	for u in world.units:
		if not world.actor_alive(u) or u.side != side: continue
		if side == "enemy" and not room.is_empty() and str(u.special.get("deja_vu_room", "")) != room: continue
		if u.unit_id == obj_id: n += 1
	return n

static func rule_matches(world, rule: Dictionary, difficulty: int) -> bool:
	if not bool(rule.get("enabled", false)): return false
	var diffs: Array = rule.get("difficulty", [true, true, true])
	if difficulty < 0 or difficulty >= diffs.size() or not bool(diffs[difficulty]): return false
	var room := canonical_room(str(rule.get("room", "")))
	var cond := int(rule.get("condition", 6))
	var cmp := int(rule.get("comparator", 3))
	var target_count := float(rule.get("count", 0))
	var related := str(rule.get("related", "<none>"))
	match cond:
		0: # Enemy (player) owns count of related
			return _compare(float(_count_type(world, "ally", "", related)), target_count, cmp)
		1: # AI room owns count of related
			return _compare(float(_count_type(world, "enemy", room, related)), target_count, cmp)
		4: # AI room credits
			var acct: String = world.CampaignEconomy.account(room)
			return _compare(world.funds_for(acct), target_count, cmp)
		6: # Default / always eligible
			return true
	return false

static func _factory_for_unit(world, room: String, unit_id: String):
	var def := GameData.get_unit(unit_id)
	if def.is_empty(): return null
	var built_at := str(def.get("built_at", ""))
	var candidates := []
	if built_at in ["GAPILE", "NAHAND", "YABRCK"] or str(def.get("role", "")) == "infantry":
		candidates = ["GAPILE"]
	elif built_at in ["GAAIRC", "AMRADR"] or bool(def.get("is_air", false)) or unit_id == "ORCA":
		candidates = ["GAAIRC", "AMRADR"]
	else:
		candidates = ["GAWEAP"]
	var best = null
	for b in room_buildings(world, room):
		if b.building_id in candidates and b.is_operational():
			if best == null or b.production.size() < best.production.size():
				best = b
	return best

static func _team_cost(units_spec: Array) -> float:
	var total := 0.0
	for item in units_spec:
		var def := GameData.get_unit(str(item[0]))
		total += float(def.get("cost", 0)) * float(item[1])
	return total

static func _active_team_count(world, team_id: String) -> int:
	var seen := {}
	for u in world.units:
		if not world.actor_alive(u) or u.side != "enemy": continue
		var rec = u.special.get("deja_vu_team", {})
		if rec is Dictionary and str(rec.get("id", "")) == team_id:
			seen[str(rec.get("serial", "0"))] = true
	return seen.size()

static func can_produce_rule(world, rule: Dictionary) -> bool:
	var room := canonical_room(str(rule.get("room", "")))
	var team: Dictionary = rule.get("team", {})
	var units_spec: Array = team.get("units", [])
	if units_spec.is_empty(): return false
	var max_teams := maxi(1, int(team.get("max", 1)))
	if _active_team_count(world, str(team.get("id", ""))) >= max_teams: return false
	var owned := []
	for b in room_buildings(world, room):
		owned.append(b.building_id)
	for item in units_spec:
		var uid := str(item[0])
		if _factory_for_unit(world, room, uid) == null: return false
		if uid != "TNKD" and not GameData.ra2_prereq_ok(uid, owned, world.allied_state, "enemy"):
			return false
	var acct: String = world.CampaignEconomy.account(room)
	if world.funds_for(acct) + 0.001 < _team_cost(units_spec): return false
	return true

static func dispatch_rule(world, rule: Dictionary, ignore_prereq := false) -> Dictionary:
	var s: Dictionary = world.allied_state.get("deja_vu", {})
	var room := canonical_room(str(rule.get("room", "")))
	var team: Dictionary = rule.get("team", {})
	var units_spec: Array = team.get("units", [])
	if units_spec.is_empty(): return {"ok": false, "reason": "empty_team"}
	var owned := []
	for b in room_buildings(world, room):
		owned.append(b.building_id)
	var factories := {}
	for item in units_spec:
		var uid := str(item[0])
		var fac = _factory_for_unit(world, room, uid)
		if fac == null: return {"ok": false, "reason": "no_factory:" + uid}
		if not ignore_prereq and uid != "TNKD" and not GameData.ra2_prereq_ok(uid, owned, world.allied_state, "enemy"):
			return {"ok": false, "reason": "prereq:" + uid}
		factories[uid] = fac
	var cost := _team_cost(units_spec)
	var acct: String = world.CampaignEconomy.account(room)
	if world.funds_for(acct) + 0.001 < cost:
		return {"ok": false, "reason": "no_funds"}
	var serial := int(s.get("team_serial", 0)) + 1
	s["team_serial"] = serial
	var orders: Dictionary = s.get_or_add("ai_orders", {})
	var queued := 0
	for item in units_spec:
		var uid := str(item[0])
		var cnt := int(item[1])
		var fac = factories[uid]
		if not fac.buildable.has(uid): fac.buildable.append(uid)
		for _i in cnt:
			if fac.enqueue(uid):
				queued += 1
				var qlist: Array = orders.get_or_add(str(fac.get_instance_id()), [])
				qlist.append({"uid": uid, "team_id": str(team.get("id", "")), "rule_id": str(rule.get("id", "")), "room": room, "serial": serial, "script": team.get("script", [])})
	if queued <= 0:
		return {"ok": false, "reason": "enqueue_failed"}
	var active: Dictionary = s.get_or_add("ai_dispatched_rules", {})
	active[str(rule.get("id", ""))] = int(active.get(str(rule.get("id", "")), 0)) + 1
	return {"ok": true, "queued": queued, "room": room, "serial": serial, "rule_id": str(rule.get("id", ""))}

static func tick(world, delta: float) -> void:
	if world.ended or not world.allied_state.has("deja_vu"): return
	var s: Dictionary = world.allied_state.deja_vu
	_tick_scripted_units(world, delta)
	var wait := float(s.get("ai_wait", AI_TICK_INTERVAL)) - delta
	if wait > 0.0:
		s["ai_wait"] = wait
		return
	s["ai_wait"] = AI_TICK_INTERVAL
	var auto_on: Dictionary = s.get("ai_auto_on", {})
	var diff := clampi(int(BattleRequest.skirmish_config.get("difficulty", 1)), 0, 2)
	for room in AI_ROOMS:
		if not auto_on.get(room, false): continue
		var best: Dictionary = {}
		var best_weight := -1.0
		var seed_idx := int(s.get("ai_rr", 0))
		for i in Data.data.rules.size():
			var idx := (i + seed_idx) % Data.data.rules.size()
			var rule: Dictionary = Data.data.rules[idx]
			if canonical_room(str(rule.get("room", ""))) != room: continue
			if not rule_matches(world, rule, diff): continue
			if not can_produce_rule(world, rule): continue
			var w := float(rule.get("weight", 50.0))
			if w > best_weight:
				best_weight = w
				best = rule
		if not best.is_empty():
			s["ai_rr"] = seed_idx + 1
			dispatch_rule(world, best)

static func produced(world, unit, producer) -> void:
	if unit == null or producer == null or not world.allied_state.has("deja_vu"): return
	var room := str(producer.special.get("deja_vu_room", "BadGuy1 House"))
	unit.special.deja_vu_room = room
	unit.refresh_house_color()
	var s: Dictionary = world.allied_state.deja_vu
	var orders: Dictionary = s.get("ai_orders", {})
	var key := str(producer.get_instance_id())
	var qlist: Array = orders.get(key, [])
	for i in qlist.size():
		if str(qlist[i].get("uid", "")) == unit.unit_id:
			var rec: Dictionary = qlist[i]
			qlist.remove_at(i)
			if qlist.is_empty(): orders.erase(key)
			assign_script(world, unit, str(rec.team_id), str(rec.room), int(rec.serial), rec.script)
			return
	# Fallback: attack player base
	_order_hunt_player(world, unit)

static func assign_script(world, unit, team_id: String, room: String, serial: int, steps: Array) -> void:
	unit.special.deja_vu_room = room
	unit.special.deja_vu_team = {
		"id": team_id,
		"serial": serial,
		"steps": steps.duplicate(true),
		"ip": 0,
		"wait": 0.0,
		"moved": false,
	}
	unit.refresh_house_color()
	_advance_unit_script(world, unit, 0.0)

static func spawn_team(world, team_id: String, override_wp_code := "") -> Array:
	var teams: Dictionary = ScriptData.data.get("teams", {})
	var rec: Dictionary = teams.get(team_id.to_lower(), {})
	if rec.is_empty(): return []
	var t: Dictionary = rec.team
	var tf: Dictionary = rec.task_force
	var sc: Dictionary = rec.script
	var room := canonical_room(str(t.get("house", "BadGuy1")))
	var side := "ally" if room == "Player House" else ("neutral" if room == "Civilian House" else "enemy")
	var wp_code := override_wp_code if not override_wp_code.is_empty() else str(t.get("waypoint", ""))
	var wp_num := letter_to_wp(wp_code)
	var origin := waypoint(world, wp_num) if wp_num >= 0 else _room_anchor(world, room)
	var s: Dictionary = world.allied_state.get("deja_vu", {})
	var serial := int(s.get("team_serial", 0)) + 1
	s["team_serial"] = serial
	var steps := []
	var keys := sc.keys()
	keys.sort_custom(func(a, b): return int(a) < int(b))
	for k in keys:
		if str(k).is_valid_int():
			var parts := str(sc[k]).split(",")
			steps.append([int(parts[0]), int(parts[1]) if parts.size() > 1 else 0])
	var spawned := []
	var tf_keys := tf.keys()
	tf_keys.sort_custom(func(a, b): return int(a) < int(b))
	var offset_idx := 0
	for k in tf_keys:
		if not str(k).is_valid_int(): continue
		var parts := str(tf[k]).split(",")
		var cnt := int(parts[0])
		var uid := str(parts[1])
		for _i in cnt:
			var raw_pt := origin + Vector2((offset_idx % 4 - 1.5) * 34.0, (int(offset_idx / 4) - 1.0) * 34.0)
			offset_idx += 1
			var def := GameData.get_unit(uid)
			var is_air := bool(def.get("is_air", false)) or uid in ["ORCA", "JUMPJET", "SHAD"]
			var pt: Vector2 = raw_pt if is_air else world.path_service.nearest_reachable(raw_pt, origin, false, 6)
			var u = world.spawn_unit(uid, side, pt)
			if u == null: continue
			u.special.deja_vu_room = room
			u.refresh_house_color()
			spawned.append(u)
	for u in spawned:
		if side == "ally":
			# Player reinforcement: execute move/set-local steps cleanly without locking control
			_apply_player_team_steps(world, u, team_id.to_lower(), serial, steps)
		else:
			assign_script(world, u, team_id.to_lower(), room, serial, steps)
	return spawned

static func create_team(world, team_id: String, override_wp_code := "") -> Array:
	var teams: Dictionary = ScriptData.data.get("teams", {})
	var rec: Dictionary = teams.get(team_id.to_lower(), {})
	if rec.is_empty(): return []
	var t: Dictionary = rec.team
	var tf: Dictionary = rec.task_force
	var sc: Dictionary = rec.script
	var room := canonical_room(str(t.get("house", "BadGuy1")))
	var s: Dictionary = world.allied_state.get("deja_vu", {})
	var serial := int(s.get("team_serial", 0)) + 1
	s["team_serial"] = serial
	var steps := []
	var keys := sc.keys()
	keys.sort_custom(func(a, b): return int(a) < int(b))
	for k in keys:
		if str(k).is_valid_int():
			var parts := str(sc[k]).split(",")
			steps.append([int(parts[0]), int(parts[1]) if parts.size() > 1 else 0])
	# Recruit idle on-map units of this room matching the TaskForce first; spawn remainder if needed.
	var recruited := []
	var missing := []
	var tf_keys := tf.keys()
	tf_keys.sort_custom(func(a, b): return int(a) < int(b))
	for k in tf_keys:
		if not str(k).is_valid_int(): continue
		var parts := str(tf[k]).split(",")
		var need := int(parts[0])
		var uid := str(parts[1])
		for u in room_units(world, room):
			if need <= 0: break
			if u.unit_id == uid and u not in recruited and not u.special.has("deja_vu_team"):
				recruited.append(u)
				need -= 1
		if need > 0:
			missing.append([uid, need])
	# For scripted map teams with missing members (e.g. Refinery Grabber / Tank Destroyers / Mirage / Battle Fortress),
	# spawn from waypoint or factory so the retail event always delivers its players-visible squad.
	# Only fill missing Action 4 CreateTeam members if this house still has a live presence on the battlefield.
	if room_buildings(world, room).is_empty() and recruited.is_empty():
		return []
	var wp_code := override_wp_code if not override_wp_code.is_empty() else str(t.get("waypoint", ""))
	var wp_num := letter_to_wp(wp_code)
	var origin := waypoint(world, wp_num) if wp_num >= 0 else _room_anchor(world, room)
	var off := 0
	for item in missing:
		var uid := str(item[0])
		var cnt := int(item[1])
		var fac = _factory_for_unit(world, room, uid)
		var base_pt: Vector2 = fac.position + Vector2(0, 85) if fac != null else origin
		# Do not conjure an AMCV if the room's preplaced AMCV already deployed or died
		if uid == "AMCV": continue
		# Engineers for Refinery Grabber require barracks
		if uid == "ENGINEER" and fac == null: continue
		for _i in cnt:
			var raw_pt := base_pt + Vector2((off % 4 - 1.5) * 32.0, (int(off / 4)) * 32.0)
			off += 1
			var def := GameData.get_unit(uid)
			var is_air := bool(def.get("is_air", false)) or uid in ["ORCA", "JUMPJET"]
			var pt: Vector2 = raw_pt if is_air else world.path_service.nearest_reachable(raw_pt, base_pt, false, 6)
			var u = world.spawn_unit(uid, "enemy", pt)
			if u != null:
				u.special.deja_vu_room = room
				u.refresh_house_color()
				if fac != null and u.logistics != null and GameData._ra2_flag(u.logistics.source.get("AirportBound", false)):
					u.logistics.choose_home(fac)
				recruited.append(u)
	for u in recruited:
		assign_script(world, u, team_id.to_lower(), room, serial, steps)
	return recruited

static func destroy_team(world, team_id: String) -> void:
	var tid := team_id.to_lower()
	for u in world.units:
		if not world.actor_alive(u): continue
		var rec = u.special.get("deja_vu_team", {})
		if rec is Dictionary and str(rec.get("id", "")) == tid:
			u.special.erase("deja_vu_team")

static func release_player_teams(world) -> void:
	for u in world.units:
		if not world.actor_alive(u) or u.side != "ally": continue
		var rec = u.special.get("deja_vu_team", {})
		if rec is Dictionary and not rec.is_empty():
			var steps: Array = rec.get("steps", [])
			var ip := int(rec.get("ip", 0))
			for idx in range(maxi(0, ip), steps.size()):
				var step: Array = steps[idx]
				if int(step[0]) == 39:
					world.DejaVu.set_script_local(world, int(step[1]), true)
			u.special.erase("deja_vu_team")
		u.hold_position = false

static func _apply_player_team_steps(world, unit, team_id: String, serial: int, steps: Array) -> void:
	var s: Dictionary = world.allied_state.get("deja_vu", {})
	unit.hold_position = false
	if bool(s.get("briefing_done", false)):
		# Post-briefing reinforcements (e.g. MCV): apply immediate locals & single move order without seizing control.
		for step in steps:
			var op := int(step[0])
			var arg := int(step[1])
			if op == 39:
				world.DejaVu.set_script_local(world, arg, true)
			elif op == 3:
				unit.order_move(waypoint(world, arg), false)
		return
	unit.special.deja_vu_team = {"id": team_id, "serial": serial, "steps": steps.duplicate(true), "ip": 0, "wait": 0.0, "moved": false, "player": true}
	_advance_unit_script(world, unit, 0.0)

static func _room_anchor(world, room: String) -> Vector2:
	for b in room_buildings(world, room):
		if b.building_id in ["GACNST", "GAWEAP", "GAPILE"]:
			return b.position + Vector2(0, 80)
	for b in room_buildings(world, room):
		return b.position + Vector2(0, 80)
	return waypoint(world, 98)

static func _tick_scripted_units(world, delta: float) -> void:
	for u in world.units:
		if not world.actor_alive(u) or not u.special.has("deja_vu_team"): continue
		_advance_unit_script(world, u, delta)

static func _advance_unit_script(world, u, delta: float) -> void:
	var rec: Dictionary = u.special.get("deja_vu_team", {})
	if rec.is_empty(): return
	if bool(rec.get("player", false)):
		var ds: Dictionary = world.allied_state.get("deja_vu", {})
		if bool(ds.get("briefing_done", false)) or u.attack_ordered:
			u.special.erase("deja_vu_team")
			u.hold_position = false
			return
	var steps: Array = rec.get("steps", [])
	var ip := int(rec.get("ip", 0))
	if ip < 0 or ip >= steps.size():
		u.special.erase("deja_vu_team")
		return
	var wait := float(rec.get("wait", 0.0))
	if wait > 0.0:
		wait -= delta
		rec["wait"] = maxf(0.0, wait)
		if wait > 0.0: return
	var guard := 0
	while ip < steps.size() and guard < 8:
		guard += 1
		var step: Array = steps[ip]
		var op := int(step[0])
		var arg := int(step[1])
		match op:
			0: # Attack target category
				_order_hunt_player(world, u, arg)
				ip += 1
				rec["ip"] = ip
				return
			1: # Attack/Capture/Garrison waypoint (e.g. Refinery Grabber wp 65, Barn Garrison wp 79)
				var goal := waypoint(world, arg)
				if u.unit_id == "ENGINEER":
					var ref = _nearest_building(world, goal, "GAREFN", 240.0)
					if ref != null and ref.side != u.side:
						if not rec.get("moved", false):
							rec["moved"] = true
							u.order_move(ref.position, false)
						if u.position.distance_to(ref.position) <= ref.radius + 45.0:
							world.DejaVu.on_engineer_capture_refinery(world, u, ref)
							u.special.erase("deja_vu_team")
							return
						if not u.has_move_order:
							u.order_move(ref.position, false)
						rec["ip"] = ip
						return
					ip += 1
				else:
					var civ_orders := preload("res://scripts/units/civilian_orders.gd")
					var barn = _nearest_garrisonable(world, u, goal, 260.0)
					if barn != null and civ_orders.can_enter(u, barn):
						if u.position.distance_to(barn.position) <= barn.radius + 55.0:
							civ_orders.enter(u, barn)
							u.special.erase("deja_vu_team")
							return
						if not u.has_move_order:
							u.order_move(barn.position, false)
						rec["ip"] = ip
						return
					ip += 1
			3, 16: # Move / Patrol to waypoint
				var goal := waypoint(world, arg)
				if not rec.get("moved", false):
					rec["moved"] = true
					u.order_move(goal, op == 16 and u.side == "enemy")
				if u.position.distance_to(goal) <= 95.0 or (not u.has_move_order and u.position.distance_to(goal) <= 180.0):
					rec["moved"] = false
					ip += 1
				else:
					if not u.has_move_order:
						u.order_move(goal, op == 16 and u.side == "enemy")
					rec["ip"] = ip
					return
			5: # Wait (in RA2 ticks/seconds; retail script 5,N is seconds in YR map triggers)
				if not rec.get("waited", false):
					rec["waited"] = true
					rec["wait"] = float(arg)
					rec["ip"] = ip
					return
				rec["waited"] = false
				ip += 1
			6: # Jump to 1-based step index
				ip = clampi(arg - 1, 0, maxi(0, steps.size() - 1))
				rec["moved"] = false
				rec["waited"] = false
				rec["ip"] = ip
				return
			8: # Unload transport (e.g. Battle Fortress / NightHawk)
				if u.logistics != null and not u.logistics.passengers.is_empty():
					u.deploy()
				ip += 1
			9: # Deploy (e.g. BadGuy2 AMCV -> GACNST)
				if u.unit_id == "AMCV" and u.side == "enemy":
					world.DejaVu.deploy_enemy_mcv(world, u)
					u.special.erase("deja_vu_team")
					return
				ip += 1
			11: # Mission mode (5=Guard, 11=Area Guard)
				if u.side != "ally":
					u.hold_position = (arg == 5)
					if arg == 11: u.special.campaign_area_guard = u.global_position
				else:
					u.hold_position = false
				ip += 1
			14, 34: # Load into transport (Battle Fortress / IFV)
				if u.is_infantry and u.embarked_in == null:
					var carrier = _nearest_ally_unit(world, u, "BFRT", 280.0)
					if carrier == null:
						carrier = _nearest_ally_unit(world, u, "FV", 280.0)
					if carrier != null and carrier.logistics != null and carrier.logistics.can_board(u):
						u.logistics.request_board(carrier)
				ip += 1
			21: # Patrol / Area guard pause
				if u.side != "ally":
					u.special.campaign_area_guard = u.global_position
				ip += 1
			39: # Set Local variable! (Critical: Troops1/2/3_Arrived & Chronosphere Timer Hack!)
				world.DejaVu.set_script_local(world, arg, true)
				ip += 1
			46, 47: # Attack / Move to specific enemy building type (low 16 bits = BuildingType index)
				if u.side == "enemy":
					_order_target_player_building(world, u, arg & 0xFFFF, op == 46)
				ip += 1
				rec["ip"] = ip
				return
			49: # Hunt / Attack anything
				if u.unit_id == "CMIN":
					u.is_harvester = true
					ip += 1
				else:
					_order_hunt_player(world, u)
					ip += 1
			50: # Wait/delay seconds (scaled safely)
				if not rec.get("waited", false):
					rec["waited"] = true
					rec["wait"] = minf(float(arg) * 0.1, 15.0)
					rec["ip"] = ip
					return
				rec["waited"] = false
				ip += 1
			53, 54: # Gather at enemy / base (brief regroup pause)
				if not rec.get("waited", false):
					rec["waited"] = true
					rec["wait"] = 1.5
					rec["ip"] = ip
					return
				rec["waited"] = false
				ip += 1
			56, 58: # Move to friendly building (defensive rally around own base structure)
				if u.side == "enemy":
					var home_room := str(u.special.get("deja_vu_room", "BadGuy1 House"))
					var anchor := _room_anchor(world, home_room)
					if u.position.distance_to(anchor) > 140.0 and not u.has_move_order:
						u.order_move(anchor, true)
				ip += 1
			_:
				ip += 1
	rec["ip"] = ip
	if ip >= steps.size():
		u.special.erase("deja_vu_team")

static func _nearest_garrisonable(world, unit, pt: Vector2, max_dist: float):
	var civ_orders := preload("res://scripts/units/civilian_orders.gd")
	var best = null
	var best_d := max_dist
	for b in world.buildings:
		if not world.actor_alive(b) or not civ_orders.can_enter(unit, b): continue
		var d: float = b.position.distance_to(pt)
		if d < best_d:
			best_d = d
			best = b
	return best

static func _nearest_building(world, pt: Vector2, bid: String, max_dist: float):
	var best = null
	var best_d := max_dist
	for b in world.buildings:
		if not world.actor_alive(b) or b.building_id != bid: continue
		var d: float = b.position.distance_to(pt)
		if d < best_d:
			best_d = d
			best = b
	return best

static func _nearest_ally_unit(world, unit, uid: String, max_dist: float):
	var best = null
	var best_d := max_dist
	for other in world.units:
		if not world.actor_alive(other) or other == unit or other.side != unit.side or other.unit_id != uid: continue
		var d: float = other.position.distance_to(unit.position)
		if d < best_d:
			best_d = d
			best = other
	return best

static func _order_target_player_building(world, unit, btype_idx: int, attack_mode: bool) -> void:
	var preferred := []
	if btype_idx in [1, 2, 25]: preferred = ["NACNST", "GACNST"]
	elif btype_idx in [9, 10, 11]: preferred = ["NAPOWR", "NANRCT", "NAINDP"]
	elif btype_idx in [12, 13, 14]: preferred = ["NAREFN", "NAWEAP", "NAHAND"]
	var target = null
	var best_d := INF
	for b in world.buildings:
		if not world.actor_alive(b) or b.side != "ally": continue
		var bonus := -1600.0 if b.building_id in preferred else 0.0
		var d: float = unit.position.distance_to(b.position) + bonus
		if d < best_d:
			best_d = d
			target = b
	if target != null:
		unit.order_move(target.position, attack_mode)
		if attack_mode:
			unit.attack_target = target
			if unit.logistics != null and GameData._ra2_flag(unit.logistics.source.get("AirportBound", false)):
				unit.attack_ordered = true
	else:
		_order_hunt_player(world, unit)

static func _order_hunt_player(world, unit, category := 0) -> void:
	if unit.side != "enemy": return
	var target = null
	var best_d := INF
	for b in world.buildings:
		if not world.actor_alive(b) or b.side != "ally": continue
		var bonus := 0.0
		if category == 4 and b.is_hq: bonus = -1200.0
		elif category == 9 and b.power > 0: bonus = -1200.0
		elif category == 2 and b.building_id in ["NAREFN", "GAREFN"]: bonus = -1200.0
		var d: float = unit.position.distance_to(b.position) + bonus
		if d < best_d:
			best_d = d
			target = b
	if target == null or category in [1, 5]:
		for u in world.units:
			if not world.actor_alive(u) or u.side != "ally" or u.embarked_in != null: continue
			var d: float = unit.position.distance_to(u.position)
			if d < best_d:
				best_d = d
				target = u
	if target != null:
		unit.order_move(target.position, true)
		unit.attack_target = target
		if unit.logistics != null and GameData._ra2_flag(unit.logistics.source.get("AirportBound", false)):
			unit.attack_ordered = true
	else:
		unit.order_move(waypoint(world, 98), true)
