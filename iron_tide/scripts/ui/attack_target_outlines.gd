extends RefCounted
const Outline = preload("res://scripts/ui/unit_selection_outline.gd")
var marked := {}
var friendly_marked := {}
var _gen := 0
var elapsed := 0.0
var view_scale := Vector2.ZERO

func tick(world, delta: float) -> void:
	elapsed += BattleClock.control_delta(delta)
	if elapsed < 0.10 and not world.ended: return
	elapsed = 0.0
	refresh(world)

func refresh(world) -> void:
	_gen += 1
	var gen := _gen
	var scale: Vector2 = world.camera.zoom if is_instance_valid(world.camera) else Vector2.ONE
	var changed_view := scale != view_scale
	view_scale = scale
	var friend_meta := Outline.FRIEND_META
	var attack_meta := Outline.ATTACK_META
	var f_marked := friendly_marked
	var a_marked := marked
	var f_seen := 0
	var a_seen := 0
	if not world.ended:
		var ally_cells: PackedByteArray = world.fog.visible_cells.get("ally", world._empty_bytes) if world.fog != null else world._empty_bytes
		var teams: Dictionary = BattleRequest.house_teams
		var ally_team = teams.get("ally")
		var friendly_sides := PackedStringArray(["ally"])
		if ally_team != null:
			for side_name in teams:
				if side_name != "ally" and teams[side_name] == ally_team:
					friendly_sides.append(str(side_name))
		for fside in friendly_sides:
			var is_ally := fside == "ally"
			for entry in world._units_for_side(fside):
				if not is_instance_valid(entry): continue
				var u: Unit = entry
				if u.side != fside or u._dead or u.hp <= 0.0 or u.is_queued_for_deletion(): continue
				# A live friendly actor passes visibility unless carried by another actor.
				if u.embarked_in == null:
					var prev_g = f_marked.get(u)
					if prev_g == null:
						u.set_meta(friend_meta, true)
						u.queue_redraw()
						f_seen += 1
					elif prev_g != gen:
						if changed_view: u.queue_redraw()
						f_seen += 1
					f_marked[u] = gen
				if not is_ally: continue
				var target = u.attack_target
				if target == null or not is_instance_valid(target): continue
				var t_is_u := target is Unit
				var t_is_b := not t_is_u and target is Building
				if (not t_is_u and not t_is_b) or target._dead or target.hp <= 0.0 or target.is_queued_for_deletion() or not world.actor_visible_to_slot(BattleRequest.SLOT_ALLY, "ally", target, null, false, null, ally_cells): continue
				# Support orders use their own UI. A force-fire order can still mark a friend.
				if u.weapon.is_empty() or float(u.weapon.get("damage", 0)) <= 0.0: continue
				var visual = visual_actor(target)
				if is_instance_valid(visual):
					var prev_ag = a_marked.get(visual)
					if prev_ag == null:
						visual.set_meta(attack_meta, true)
						visual.queue_redraw()
						a_seen += 1
					elif prev_ag != gen:
						if changed_view: visual.queue_redraw()
						a_seen += 1
					a_marked[visual] = gen
		for fside in friendly_sides:
			var is_ally := fside == "ally"
			for entry in world._buildings_for_side(fside):
				if not is_instance_valid(entry): continue
				var b: Building = entry
				if b.side != fside or b._dead or b.hp <= 0.0 or b.is_queued_for_deletion(): continue
				var friend = b.get_node_or_null(^"ReaperMount") if (b._bid_flags & Building._BF_R3REAPERTURRET) != 0 else b
				if is_instance_valid(friend):
					var prev_fg = f_marked.get(friend)
					if prev_fg == null:
						friend.set_meta(friend_meta, true)
						friend.queue_redraw()
						f_seen += 1
					elif prev_fg != gen:
						if changed_view: friend.queue_redraw()
						f_seen += 1
					f_marked[friend] = gen
				if not is_ally: continue
				var target = b.attack_target
				if target == null or not is_instance_valid(target): continue
				if not b.is_operational(): continue
				var bt_is_u := target is Unit
				var bt_is_b := not bt_is_u and target is Building
				if (not bt_is_u and not bt_is_b) or target._dead or target.hp <= 0.0 or target.is_queued_for_deletion() or not world.actor_visible_to_slot(BattleRequest.SLOT_ALLY, "ally", target, null, false, null, ally_cells): continue
				if b.weapon.is_empty() or float(b.weapon.get("damage", 0)) <= 0.0: continue
				var visual = visual_actor(target)
				if is_instance_valid(visual):
					var prev_ag = a_marked.get(visual)
					if prev_ag == null:
						visual.set_meta(attack_meta, true)
						visual.queue_redraw()
						a_seen += 1
					elif prev_ag != gen:
						if changed_view: visual.queue_redraw()
						a_seen += 1
					a_marked[visual] = gen
	if a_marked.size() != a_seen: _sweep_stale(a_marked, gen, attack_meta)
	if f_marked.size() != f_seen: _sweep_stale(f_marked, gen, friend_meta)

func visual_actor(actor):
	return actor.get_node_or_null("ReaperMount") if actor is Building and actor.building_id=="R3REAPERTURRET" else actor

func _sweep_stale(table: Dictionary, gen: int, marker: StringName) -> void:
	if table.is_empty(): return
	var stale: Array = []
	for actor in table:
		if int(table[actor]) != gen:
			stale.append(actor)
	for actor in stale:
		table.erase(actor)
		if is_instance_valid(actor):
			actor.remove_meta(marker)
			Outline.clear(actor)
			actor.queue_redraw()
