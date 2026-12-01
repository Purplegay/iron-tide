extends RefCounted
## Floating Disc (DISK) drain link, original DISKRAY animation, and anti-stacking
## coordination so multiple discs spread across distinct drainable buildings.

const TARGET_KEY := "disk_drain_target"
const DRAINER_KEY := "disk_drainer"
const FX_META := &"_disk_drain_fx"
const HOVER_ARRIVAL := 16.0
const BREAK_MARGIN := 32.0
const DRAIN_SOUND := "FloatingDiscStealLoop"
const DRAIN_FX_ID := "DISKRAY"

static func drainable_building(target) -> bool:
	return is_instance_valid(target) and target is Building and (target.power > 0 or target.is_refinery() or not target.weapon.is_empty() or target.building_id in ["YAGGUN", "YAPSYT"])

static func _alive_actor(actor, world = null) -> bool:
	if not is_instance_valid(actor): return false
	if world != null: return world.actor_alive(actor)
	return AlliedAbilities.alive(actor)

static func drainer_of(building, world = null) -> Unit:
	if not is_instance_valid(building) or not (building is Building): return null
	var drainer = building.special.get(DRAINER_KEY)
	if drainer == null: return null
	if not is_instance_valid(drainer) or not (drainer is Unit) or not _alive_actor(drainer, world) or drainer.unit_id != "DISK" \
			or drainer.embarked_in != null or AlliedAbilities.frozen(drainer) \
			or not is_same(drainer.special.get(TARGET_KEY), building) \
			or BattleRequest.friendly(drainer.side, building.side):
		building.special.erase(DRAINER_KEY)
		return null
	return drainer

static func occupied_by_other(unit, building, world = null) -> bool:
	var holder := drainer_of(building, world)
	return holder != null and not is_same(holder, unit)

static func is_draining(unit, world = null) -> bool:
	if not is_instance_valid(unit) or not (unit is Unit) or unit.unit_id != "DISK": return false
	var target = unit.special.get(TARGET_KEY)
	if not is_instance_valid(target) or not (target is Building) or not _alive_actor(target, world): return false
	return not BattleRequest.friendly(unit.side, target.side) and drainable_building(target)

static func claimed_by_other(unit, building, world = null, team_taken: Dictionary = {}) -> bool:
	if not is_instance_valid(building) or not (building is Building): return false
	if team_taken.has(building): return true
	if occupied_by_other(unit, building, world): return true
	if world == null and unit is Unit: world = unit._battle_world()
	if world == null: return false
	var my_dist_sq: float = unit.global_position.distance_squared_to(building.global_position)
	var my_id: int = unit.get_instance_id()
	for other in world.units:
		if is_same(other, unit) or not (other is Unit) or other.unit_id != "DISK": continue
		if not world.actor_alive(other) or other.embarked_in != null or AlliedAbilities.frozen(other): continue
		if not BattleRequest.friendly(other.side, unit.side): continue
		if is_same(other.special.get(TARGET_KEY), building):
			return true
		if is_same(other.attack_target, building) and drainable_building(building):
			var other_dist_sq: float = other.global_position.distance_squared_to(building.global_position)
			if other_dist_sq < my_dist_sq - 1.0 or (absf(other_dist_sq - my_dist_sq) <= 1.0 and other.get_instance_id() < my_id):
				return true
	return false

static func can_drain(unit, target) -> bool:
	if not (unit is Unit) or unit.unit_id != "DISK" or not drainable_building(target):
		return false
	return not occupied_by_other(unit, target, unit._battle_world())

static func score_target(unit, target, current, world = null) -> float:
	if not drainable_building(target): return -INF
	if claimed_by_other(unit, target, world): return -INF
	var priority := 4.5
	if target.power > 0:
		priority = 7.5 if (world == null or not world.side_power_blackout(target.side)) else 5.0
	elif target.is_refinery():
		priority = 6.5
	elif not target.weapon.is_empty() or target.building_id in ["YAGGUN", "YAPSYT"]:
		priority = 6.0 if float(target.special.get("disk_drain_left", 0.0)) <= 0.0 else 4.5
	var dist: float = unit.global_position.distance_to(target.global_position)
	var result := priority - 0.5 * dist / maxf(1.0, float(unit.sight))
	if is_same(target, current): result += 0.6
	return result

static func pick_alternate_target(unit, world, preferred_targets: Array = [], taken: Dictionary = {}) -> Node:
	if world == null: return null
	var best_drain = null
	var best_drain_score := -INF
	var best_other = null
	var best_other_score := -INF
	var candidates: Array = preferred_targets if not preferred_targets.is_empty() else (world.buildings + world.units)
	for candidate in candidates:
		if not world.actor_alive(candidate) or BattleRequest.friendly(unit.side, candidate.side): continue
		if candidate is Building and (candidate as Building).is_wall_type: continue
		if candidate is Unit and (candidate.embarked_in != null or candidate.side == "neutral"): continue
		if candidate.special.get("expedition_protected", false): continue
		if not world.actor_visible_to(unit.side, candidate): continue
		if not unit.attack_domain_valid(candidate): continue
		if drainable_building(candidate):
			if taken.has(candidate) or claimed_by_other(unit, candidate, world, taken): continue
			var s := score_target(unit, candidate, unit.attack_target, world)
			if s > best_drain_score:
				best_drain_score = s
				best_drain = candidate
		elif best_drain == null:
			var d: float = unit.global_position.distance_to(candidate.global_position)
			var val := (3.0 if candidate is Building else 2.0) - d / maxf(1.0, world.map_size)
			if val > best_other_score:
				best_other_score = val
				best_other = candidate
	return best_drain if best_drain != null else best_other

static func apply_shot(unit, target) -> void:
	var world = unit._battle_world()
	if world == null or not (target is Building) or not drainable_building(target): return
	if occupied_by_other(unit, target, world):
		stop(unit)
		return
	var previous = unit.special.get(TARGET_KEY)
	if previous != null and not is_same(previous, target):
		stop(unit)
	var fresh_link: bool = not is_same(unit.special.get(TARGET_KEY), target)
	unit.special[TARGET_KEY] = target
	target.special[DRAINER_KEY] = unit
	unit._disc_trace("drain.begin", target)
	if target.power > 0:
		var key: String = "blackout_" + target.side
		var was_blackout: bool = world.side_power_blackout(target.side)
		world.allied_state[key] = maxf(4.0, float(world.allied_state.get(key, 0.0)))
		if not was_blackout and target.side == "ally":
			Events.emit_message("镭射幽浮正在吸取电力，基地断电！", Color(1.0, 0.67, 0.35))
	elif target.is_refinery():
		var amount: float = world.transfer_drain_funds(world.economy_owner(target), world.economy_owner(unit), 50.0)
		if amount > 0.0 and (target.side == "ally" or unit.side == "ally"):
			var loss: bool = target.side == "ally"
			var color := Color(1.0, 0.55, 0.4) if loss else Color(0.5, 1.0, 0.75)
			var shown := ("%.2f" % amount).trim_suffix("00").trim_suffix(".") if amount >= 0.01 else "不到 0.01"
			var message := "敌方镭射幽浮从我方采矿场偷走 %s 资金。" if loss else "镭射幽浮从敌方采矿场偷到 %s 资金。"
			Events.emit_message(message % shown, color)
			Effects.spawn_text(target.art_center(), ("−" if loss else "+") + shown, color, Vector2(0, -20))
	elif not target.weapon.is_empty() or target.building_id in ["YAGGUN", "YAPSYT"]:
		var was_drained := float(target.special.get("disk_drain_left", 0.0)) > 0.0
		target.special.disk_drain_left = maxf(4.0, float(target.special.get("disk_drain_left", 0.0)))
		target.queue_redraw()
		if not was_drained and target.side == "ally":
			Events.emit_message("敌方镭射幽浮瘫痪了我方防御设施！", Color(1.0, 0.67, 0.35))
	ensure_fx(unit, target, fresh_link)
	unit._disc_trace("drain.created", target)

static func ensure_fx(unit, target, play_start_sound := false) -> Node2D:
	var existing = unit.get_meta(FX_META) if unit.has_meta(FX_META) else null
	if is_instance_valid(existing) and not existing.is_queued_for_deletion():
		existing.rebind(unit, target)
		if play_start_sound: existing.trigger_sound()
		return existing
	var host := Effects._host()
	if host == null: return null
	var fx := DiskRayFx.new()
	fx.setup(unit, target)
	host.add_child(fx)
	unit.set_meta(FX_META, fx)
	if play_start_sound: fx.trigger_sound()
	return fx

static func stop(unit) -> void:
	if not is_instance_valid(unit): return
	var target = unit.special.get(TARGET_KEY)
	unit.special.erase(TARGET_KEY)
	if is_instance_valid(target) and target is Building and is_same(target.special.get(DRAINER_KEY), unit):
		target.special.erase(DRAINER_KEY)
	if unit.has_meta(FX_META):
		var fx = unit.get_meta(FX_META)
		unit.remove_meta(FX_META)
		if is_instance_valid(fx) and not fx.is_queued_for_deletion():
			fx.queue_free()

static func tick(unit, _delta: float) -> void:
	if not is_instance_valid(unit) or not (unit is Unit) or unit.unit_id != "DISK": return
	var target = unit.special.get(TARGET_KEY)
	if target == null:
		if unit.has_meta(FX_META): stop(unit)
		return
	var world = unit._battle_world()
	if world == null or unit._dead or unit.hp <= 0.0 or unit.embarked_in != null \
			or unit._stun_timer > 0.0 or AlliedAbilities.frozen(unit) \
			or not is_instance_valid(target) or not (target is Building) or not world.actor_alive(target) \
			or BattleRequest.friendly(unit.side, target.side) or not drainable_building(target):
		stop(unit)
		return
	if not is_same(unit.attack_target, target) or (unit.has_move_order and not unit.attack_move and not unit.attack_ordered):
		stop(unit)
		return
	var max_dist := maxf(float(unit.data.get("secondary_weapon", {}).get("range", 82.5)), 82.5) + BREAK_MARGIN
	if CommandoCombat.distance_to(unit, target) > max_dist:
		stop(unit)
		return
	if not is_same(target.special.get(DRAINER_KEY), unit):
		if drainer_of(target, world) != null:
			stop(unit)
			return
		target.special[DRAINER_KEY] = unit
	ensure_fx(unit, target, false)


class DiskRayFx extends Node2D:
	var disc: Unit
	var target: Building
	var anim: Dictionary = {}
	var frame: int = 0
	var fps: float = 3.333
	var _age: float = 0.0
	var _sound_cd: float = 0.0

	func setup(p_disc: Unit, p_target: Building) -> void:
		disc = p_disc
		target = p_target
		anim = RA2Art.fx(DRAIN_FX_ID)
		fps = maxf(1.0, float(anim.get("fps", 3.333)))
		z_as_relative = false
		z_index = DepthLayers.AIR - 1
		sync_transform()

	func rebind(p_disc: Unit, p_target: Building) -> void:
		disc = p_disc
		target = p_target
		sync_transform()

	func trigger_sound() -> void:
		if _sound_cd > 0.0 or not is_instance_valid(disc) or Ra2Sfx == null: return
		var world = disc._battle_world()
		if world != null and disc.side != "ally" and (not is_instance_valid(target) or target.side != "ally") and not world.actor_visible_to("ally", disc):
			return
		Ra2Sfx.play(DRAIN_SOUND, disc.global_position)
		_sound_cd = 1.6

	func sync_transform() -> void:
		if not is_instance_valid(disc) or not is_instance_valid(target): return
		position = disc._disc_center()
		var world = disc._battle_world()
		if world != null:
			visible = disc.side == "ally" or target.side == "ally" \
				or world.actor_visible_to("ally", disc) or world.actor_visible_to("ally", target)

	func _process(delta: float) -> void:
		if not is_instance_valid(disc) or not is_instance_valid(target) or disc._dead or target.is_dead() \
				or not is_same(disc.special.get(TARGET_KEY), target):
			queue_free()
			return
		var world = disc._battle_world()
		if world != null and (world.paused or world.ended):
			return
		sync_transform()
		_age += delta
		var count := maxi(1, int(anim.get("count", 4)))
		var next_frame := int(floor(_age * fps)) % count
		if next_frame != frame:
			frame = next_frame
		if _sound_cd > 0.0:
			_sound_cd = maxf(0.0, _sound_cd - delta)
		else:
			trigger_sound()
		queue_redraw()

	func _draw() -> void:
		if not is_instance_valid(disc) or not is_instance_valid(target): return
		Iso.begin(self)
		var from_world: Vector2 = disc._disc_center()
		var to_world: Vector2 = target.art_center()
		var delta_screen: Vector2 = Iso.dir(to_world - from_world)
		var top_y := 4.0
		var height := clampf(delta_screen.y - top_y + 18.0, 48.0, 128.0)
		var center_x := delta_screen.x * 0.5
		var tex: Texture2D = anim.get("tex")
		if tex != null:
			var src: Rect2 = RA2Art.fx_rect(anim, frame)
			if src.size != Vector2.ZERO:
				var width := src.size.x * maxf(1.0, height / maxf(1.0, src.size.y) * 0.92)
				var dst := Rect2(Vector2(center_x - width * 0.5, top_y), Vector2(width, height))
				# Soft golden energy cone halo beneath the authentic DISKRAY rings.
				var pulse := 0.85 + 0.15 * sin(_age * TAU * 2.2)
				var cone := PackedVector2Array([
					Vector2(-width * 0.18, top_y),
					Vector2(width * 0.18, top_y),
					Vector2(center_x + width * 0.52, top_y + height),
					Vector2(center_x - width * 0.52, top_y + height),
				])
				draw_colored_polygon(cone, Color(1.0, 0.9, 0.25, 0.14 * pulse))
				draw_texture_rect_region(tex, dst, src, Color(1.0, 1.0, 1.0, 0.92))
				return
		# Procedural fallback if DISKRAY texture is absent.
		var w := 46.0
		for i in 4:
			var frac := fmod(float(i) / 4.0 - _age * 0.85 + 4.0, 1.0)
			var rx := lerpf(w * 0.22, w * 0.52, frac)
			var ry := rx * 0.45
			var cy := top_y + height * frac
			var cx := lerpf(0.0, delta_screen.x, frac)
			var pts := PackedVector2Array()
			for k in 21:
				var ang := TAU * float(k) / 20.0
				pts.append(Vector2(cx + cos(ang) * rx, cy + sin(ang) * ry))
			draw_polyline(pts, Color(1.0, 0.94, 0.15, 0.9), 2.2, true)
