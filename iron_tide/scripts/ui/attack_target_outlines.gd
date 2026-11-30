extends RefCounted
const Outline = preload("res://scripts/ui/unit_selection_outline.gd")
var marked := {}
var friendly_marked := {}
var elapsed := 0.0
var view_scale := Vector2.ZERO

func tick(world, delta: float) -> void:
	elapsed += delta
	if elapsed < 0.10 and not world.ended: return
	elapsed = 0.0
	refresh(world)

func refresh(world) -> void:
	var current := {}
	var friends := {}
	var scale: Vector2 = world.camera.zoom if is_instance_valid(world.camera) else Vector2.ONE
	var changed_view := scale != view_scale
	view_scale = scale
	if not world.ended:
		var teams: Dictionary = BattleRequest.house_teams
		var ally_team = teams.get("ally")
		var friendly_sides: Dictionary = {"ally": true}
		var has_allied_ai := false
		if ally_team != null:
			for side_name in teams:
				if side_name != "ally" and teams[side_name] == ally_team:
					friendly_sides[side_name] = true
					has_allied_ai = true
		for entry in world.units:
			if not is_instance_valid(entry): continue
			var u: Unit = entry
			var uside: String = u.side
			if uside != "ally" and (not has_allied_ai or not friendly_sides.has(uside)): continue
			if u.is_queued_for_deletion() or u.hp <= 0.0 or u._dead: continue
			# A live friendly actor passes visibility unless carried by another actor.
			if u.embarked_in == null:
				friends[u] = true
			if uside != "ally": continue
			var target = u.attack_target
			if target == null or not world.actor_alive(target) or not (target is Unit or target is Building) or not world.actor_visible_to("ally", target): continue
			# Support orders use their own UI. A force-fire order can still mark a friend.
			if u.weapon.is_empty() or float(u.weapon.get("damage", 0)) <= 0.0: continue
			var visual = visual_actor(target)
			if is_instance_valid(visual): current[visual] = true
		for fside in friendly_sides:
			for entry in world._buildings_for_side(str(fside)):
				if not is_instance_valid(entry): continue
				var b: Building = entry
				if b.side != fside or b.is_queued_for_deletion() or b.hp <= 0.0 or b._dead: continue
				var friend = b.get_node_or_null("ReaperMount") if b.building_id == "R3REAPERTURRET" else b
				if is_instance_valid(friend): friends[friend] = true
				if fside != "ally": continue
				if not b.is_operational(): continue
				var target = b.attack_target
				if target == null or not world.actor_alive(target) or not (target is Unit or target is Building) or not world.actor_visible_to("ally", target): continue
				if b.weapon.is_empty() or float(b.weapon.get("damage", 0)) <= 0.0: continue
				var visual = visual_actor(target)
				if is_instance_valid(visual): current[visual] = true
	_sync_marks(marked,current,Outline.ATTACK_META,changed_view)
	_sync_marks(friendly_marked,friends,Outline.FRIEND_META,changed_view)
	marked = current
	friendly_marked = friends

func visual_actor(actor):
	return actor.get_node_or_null("ReaperMount") if actor is Building and actor.building_id=="R3REAPERTURRET" else actor

func _sync_marks(previous: Dictionary, current: Dictionary, marker: StringName, changed_view: bool) -> void:
	for actor in previous:
		if not is_instance_valid(actor) or current.has(actor): continue
		actor.remove_meta(marker)
		Outline.clear(actor)
		actor.queue_redraw()
	for actor in current:
		if not previous.has(actor):
			actor.set_meta(marker,true)
			actor.queue_redraw()
		elif changed_view: actor.queue_redraw()
