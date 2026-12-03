extends RefCounted
## The score observes combat events and saves its simulation-time windows with the battle.
const KEY := "battle_music_director"
const LOSS_WINDOW := 20.0
const PUSH_WINDOW := 120.0
const YURIKO_QUIET_KILLS := 10
const YURIKO_COMBAT_KILLS := 20
const QUIET_WINDOW := 20.0
const POLL := 0.5
const CONTACT_WINDOW := 20.0
const COMBAT_IDLE := 60.0
const VISIBLE_COUNT := 3
const NO_CONTACT := -1000.0

static func yuriko_quiet(score: Dictionary) -> bool:
	if int(score.get("yuriko_kills", 0)) >= YURIKO_COMBAT_KILLS: return true
	return score.has("yuriko_last_contact") and float(score.time) - float(score.yuriko_last_contact) >= QUIET_WINDOW

static func state(world) -> Dictionary:
	return world.allied_state.get_or_add(KEY, {
		"time": 0.0, "entered": 0.0, "last_advantage_exit": -PUSH_WINDOW,
		"advantage": false, "structures": [], "family": "battle",
		"contact": "base", "contact_entered": 0.0,
	})

static func begin(world, restored: bool) -> void:
	if not restored: world.allied_state.erase(KEY)
	var score := state(world)
	if restored and (score.has("yuriko_kills") or score.has("yuriko_last_contact")) and preload("res://scripts/units/yuriko.gd").hero(world) == null:
		clear_yuriko_score(score)
	var mood := str(score.get("mood", "victory" if score.advantage else "battle"))
	# Older saves only distinguished exploration from combat. Preserve their current music.
	if not score.has("contact"):
		score.contact = "combat" if score.get("engaged", false) else "base"
		score.contact_entered = score.entered
		if score.contact == "combat": score.outgoing_at = score.time
	# Actor instance IDs are only valid in the live scene, not across loads.
	if world.has_meta(KEY): world.remove_meta(KEY)
	Music.set_meta("director_state", score)
	Music.set_context("results" if world.ended else "battle", world.roster_faction("ally"),
		score.contact != "combat", score.get("map_track", ""), score.get("combat_id", ""), mood,
		yuriko_quiet(score), score.contact in ["threat", "post_combat"], score.get("gdi_phase", "battle"))
	if world.ended: return
	score.combat_id = Music.combat_id
	score.map_track = Music.exploration_id
	score.mood = mood
	Music.uprising_triggered = score.family == "uprising"

static func superweapon_used(world, side: String) -> void:
	if world.ended or Music.context != "battle" or side == "neutral": return
	if side != "ally" and BattleRequest.friendly("ally", side): return
	Music.play_cue("superweapon_used" if side == "ally" else "enemy_superweapon")
	var score := state(world)
	mark_yuriko_contact(score, float(score.time) + POLL - world._music_check_left)

static func exchange(world, attacker, target) -> void:
	var score = world.allied_state.get(KEY)
	if score == null or world.ended or world.paused or Music.context != "battle": return
	if not (attacker is Unit or attacker is Building) or not (target is Unit or target is Building): return
	var outgoing: bool = attacker.side == "ally"
	if not outgoing and target.side != "ally": return
	if attacker.side == "neutral" or target.side == "neutral" or BattleRequest.friendly(attacker.side, target.side): return
	var direction := "outgoing_at" if outgoing else "incoming_at"
	var now: float = float(score.time) + POLL - world._music_check_left
	score[direction] = now
	mark_yuriko_contact(score, now)
	if Music.faction == "gdi":
		# StandardPathMusic counts off-screen engagements too. Keep only the six newest.
		if not outgoing:
			var recent_gdi := visible_contacts(world, "incoming_at")
			recent_gdi.erase(attacker.get_instance_id())
			recent_gdi[attacker.get_instance_id()] = now
			if recent_gdi.size() > 6: recent_gdi.erase(recent_gdi.keys()[0])
		return
	# Active combat only needs the last contact for the disengagement check.
	if score.contact == "combat": return
	var canvas_actor := attacker as Node2D
	if not canvas_actor.get_viewport_rect().has_point(canvas_actor.get_global_transform_with_canvas().origin): return
	var recent := visible_contacts(world, direction)
	var actor_id: int = attacker.get_instance_id()
	recent.erase(actor_id)
	recent[actor_id] = now
	# Only the most recent three distinct attackers can affect the threshold.
	if recent.size() > VISIBLE_COUNT: recent.erase(recent.keys()[0])

static func visible_contacts(world, direction: String) -> Dictionary:
	if not world.has_meta(KEY): world.set_meta(KEY, {"outgoing_at": {}, "incoming_at": {}})
	return world.get_meta(KEY)[direction]

static func has_visible_contact(world, direction: String, now: float) -> bool:
	if not world.has_meta(KEY): return false
	var recent := visible_contacts(world, direction)
	return recent.size() >= VISIBLE_COUNT and float(recent.values()[0]) >= now - CONTACT_WINDOW

static func mark_yuriko_contact(score: Dictionary, now: float) -> void:
	if score.has("yuriko_last_contact") and score.yuriko_last_contact != now:
		score.yuriko_last_contact = now
		Music.set_yuriko_quiet(yuriko_quiet(score))

static func gdi_near_enemy(world) -> bool:
	for unit in world._units_for_side("ally"):
		if not world.actor_alive(unit): continue
		var count := 0
		for enemy in world.neighborhood.nearby_opponents(unit.global_position, 400.0, "ally", true):
			if not world.actor_alive(enemy) or enemy.side == "neutral": continue
			if unit.global_position.distance_squared_to(enemy.global_position) <= 160000.0:
				count += 1
				if count >= 3: return true
	return false

static func update_gdi_contact(world, score: Dictionary, now: float) -> void:
	var last := maxf(score.get("outgoing_at", NO_CONTACT), score.get("incoming_at", NO_CONTACT))
	var contact: String = score.contact
	var phase: String = score.get("gdi_phase", "battle")
	var incoming := 0
	for stamp in visible_contacts(world, "incoming_at").values():
		if now - float(stamp) <= CONTACT_WINDOW: incoming += 1
	if contact == "combat":
		if now - float(score.contact_entered) < CONTACT_WINDOW: return
		if now - last > CONTACT_WINDOW:
			contact = "post_combat"
			phase = "post_combat"
		elif incoming >= 6: phase = "big_fight"
		elif phase == "big_fight" and incoming < 3: phase = "battle"
		elif phase == "first_fight" and now - float(score.contact_entered) >= 28.0: phase = "battle"
	elif now - last <= CONTACT_WINDOW:
		score.entered = now
		phase = ("big_fight" if incoming >= 6 else "battle") if contact == "post_combat" else "first_fight"
		contact = "combat"
	elif contact == "base" and gdi_near_enemy(world):
		contact = "threat"
	if contact == score.contact and phase == score.get("gdi_phase", "battle"): return
	score.contact = contact
	score.contact_entered = now
	score.gdi_phase = phase
	if contact == "post_combat":
		score.mood = "battle"
		score.advantage = false
	Music.set_gdi_phase(phase, contact)
	if contact == "post_combat": Music.set_battle_stage("battle")

static func update_contact(world, score: Dictionary, now: float) -> void:
	if Music.faction == "gdi":
		update_gdi_contact(world, score, now)
		return
	var contact: String = score.contact
	var outgoing_at := float(score.get("outgoing_at", NO_CONTACT))
	var incoming_at := float(score.get("incoming_at", NO_CONTACT))
	var elapsed := now - float(score.contact_entered)
	var next := contact
	if contact == "combat":
		if score.mood != "victory" and elapsed >= CONTACT_WINDOW and maxf(outgoing_at, incoming_at) < now - COMBAT_IDLE:
			next = "post_combat"
	elif (contact == "base" or elapsed >= CONTACT_WINDOW) and has_visible_contact(world, "outgoing_at", now) and has_visible_contact(world, "incoming_at", now):
		next = "combat"
	elif contact == "base" and minf(outgoing_at, incoming_at) >= now - CONTACT_WINDOW:
		next = "threat"
	if next == contact: return
	score.contact = next
	score.contact_entered = now
	if next == "combat":
		score.entered = now
		if world.has_meta(KEY): world.remove_meta(KEY)
	Music.set_contact_stage(next)
	if next == "post_combat":
		score.mood = "battle"
		Music.set_battle_stage("battle")

static func trigger_uprising(world) -> void:
	if world.ended: return
	var score := state(world)
	if score.family == "uprising": return
	score.family = "uprising"
	Music.uprising_triggered = true
	if score.contact == "combat" and score.get("mood", "battle") == "battle" and Music.cue.is_empty():
		Music.play_cue("uprising")

static func clear_yuriko_score(score: Dictionary) -> void:
	score.erase("yuriko_kills")
	score.erase("yuriko_last_contact")

static func yuriko_departed(world) -> void:
	clear_yuriko_score(state(world))
	Music.end_yuriko_music()

static func death(world, victim, killer) -> void:
	if not is_instance_valid(world) or world.ended or victim.side == "neutral": return
	if victim is Unit and victim.unit_id == "YURIKO" and victim.side == "ally":
		preload("res://scripts/units/yuriko_school.gd").record_classic_echo_death(world, victim)
		yuriko_departed(world)
	if not is_instance_valid(killer): return
	var attacker_side: String
	if killer is Projectile: attacker_side = killer.owner_side
	elif killer is Unit or killer is Building: attacker_side = killer.side
	else: return
	if attacker_side == "neutral" or BattleRequest.friendly(attacker_side, victim.side): return
	if attacker_side != "ally" and victim.side != "ally": return
	if victim.special.get("house_eliminated", false) or victim.special.has("expansion_temporary"): return
	var score := state(world)
	if Music.faction == "gdi" and score.contact == "combat":
		if (victim is Building and victim.building_id in Cnc4Progression.CRAWLER_BUILDINGS) or (victim is Unit and victim.unit_id in Cnc4Progression.CRAWLER_MCVS):
			var big: bool = score.get("gdi_phase") == "big_fight"
			if victim.side == "ally": Music.play_cue("big_player" if big else "disadvantage")
			else: Music.play_cue("big_enemy" if big else "small_enemy")
	if attacker_side == "ally" and (victim is Building or victim is Unit):
		var source = killer.shooter() if killer is Projectile else killer
		if source is Unit and source.unit_id == "YURIKO" and world.actor_alive(source):
			preload("res://scripts/units/yuriko_school.gd").record_classic_echo_kill(world, source, victim)
			var total := int(score.get("yuriko_kills", 0)) + 1
			score.yuriko_kills = total
			if total == YURIKO_QUIET_KILLS:
				score.yuriko_last_contact = maxf(float(score.get("outgoing_at", NO_CONTACT)), float(score.get("incoming_at", NO_CONTACT)))
			if total == YURIKO_QUIET_KILLS or total == YURIKO_COMBAT_KILLS:
				Music.set_yuriko_quiet(yuriko_quiet(score))
	if victim is Building:
		var tags: Array = victim.data.get("tags", [])
		if "defense" in tags or "wall" in tags or "civilian" in tags: return
		var structures: Array = score.structures if attacker_side == "ally" else score.get_or_add("lost_structures", [])
		structures.append(score.time)
	elif victim is Unit and victim.unit_id not in world.SUPPORT_FLIGHTS and not AlliedAbilities.flag(victim, "DontScore"):
		var events: Array = score.get_or_add("losses" if victim.side == "ally" else "kills", [])
		events.append(score.time)

static func trim_window(events: Array, cutoff: float) -> void:
	while not events.is_empty() and float(events[0]) < cutoff:
		events.pop_front()

static func tick(world, delta: float) -> void:
	if world.ended or world.paused or world.get_tree().paused or Music.context != "battle": return
	var score := state(world)
	score.time = float(score.time) + delta
	var now: float = score.time
	var losses: Array = score.get_or_add("losses", [])
	var kills: Array = score.get_or_add("kills", [])
	trim_window(losses, now - LOSS_WINDOW)
	trim_window(kills, now - LOSS_WINDOW)
	trim_window(score.structures, now - PUSH_WINDOW)
	var lost_structures: Array = score.get_or_add("lost_structures", [])
	trim_window(lost_structures, now - PUSH_WINDOW)
	if score.has("yuriko_last_contact"): Music.set_yuriko_quiet(yuriko_quiet(score))
	update_contact(world, score, now)
	if score.contact != "combat": return
	var mood := str(score.get("mood", "battle"))
	var next := "battle"
	if (losses.size() >= 3 and 2 * kills.size() <= losses.size()) or (lost_structures.size() >= 5 and lost_structures.size() > score.structures.size()):
		next = "disadvantage"
	elif mood == "victory" and now - float(score.entered) < PUSH_WINDOW:
		next = "victory"
	elif mood != "victory" and now - float(score.entered) >= LOSS_WINDOW and now - float(score.last_advantage_exit) >= PUSH_WINDOW and score.structures.size() >= 5:
		next = "victory"
	if next == mood: return
	if mood == "victory": score.last_advantage_exit = now
	score.mood = next
	score.advantage = next == "victory"
	score.entered = now
	Music.set_battle_stage(next)
