extends RefCounted

const MindLink = preload("res://scripts/core/yr_mind_control_link.gd")
const DOMINATOR_MIND_RADIUS := 110.0
const DOMINATOR_BLAST_RADIUS := 385.0
const MUTATOR_RADIUS := 275.0
const REVEAL_RADIUS := 825.0

class YuriSuperFx extends Node2D:
	var kind: String = ""
	var origin: Vector2 = Vector2.ZERO
	var radius: float = 200.0
	var inner_radius: float = 0.0
	var age: float = 0.0
	var duration: float = 1.6
	var sub_points: Array[Vector2] = []

	func _ready() -> void:
		z_index = DepthLayers.FX + 4

	func _process(delta: float) -> void:
		age += delta
		if age >= duration:
			queue_free()
			return
		queue_redraw()

	func _draw() -> void:
		var t := clampf(age / maxf(0.01, duration), 0.0, 1.0)
		var fade := 1.0 - t
		Iso.begin(self)
		match kind:
			"dominator":
				# Vertical violet psychic beam from sky + expanding dual shockwaves
				var beam_alpha := clampf(1.0 - t * 2.2, 0.0, 1.0)
				if beam_alpha > 0.0:
					var w := lerpf(42.0, 8.0, t * 2.2)
					draw_line(Vector2(0, -680), Vector2.ZERO, Color(0.68, 0.25, 1.0, beam_alpha * 0.45), w)
					draw_line(Vector2(0, -680), Vector2.ZERO, Color(0.95, 0.78, 1.0, beam_alpha * 0.85), w * 0.32)
				for wave in 3:
					var wt := clampf((t - wave * 0.14) / 0.72, 0.0, 1.0)
					if wt <= 0.0 or wt >= 1.0: continue
					var wr := radius * (0.12 + 0.88 * pow(wt, 0.65))
					var wa := (1.0 - wt) * (0.85 - wave * 0.15)
					var ring := Iso.ell(Vector2.ZERO, wr, wr, 72)
					draw_colored_polygon(ring, Color(0.58, 0.16, 0.92, wa * 0.12))
					Iso.outline(self, ring, Color(0.86, 0.48, 1.0, wa), 4.0 - wave * 0.8)
				if inner_radius > 0.0:
					var core_r := inner_radius * (0.6 + 0.45 * sin(minf(1.0, t * 1.8) * PI * 0.5))
					var core := Iso.ell(Vector2.ZERO, core_r, core_r, 48)
					draw_colored_polygon(core, Color(0.92, 0.35, 1.0, fade * 0.22))
					Iso.outline(self, core, Color(1.0, 0.78, 1.0, fade * 0.95), 3.0)
				for pt in sub_points:
					var local := Iso.dir(pt - global_position)
					var pr := 18.0 + t * 28.0
					Iso.outline(self, Iso.ell(local, pr, pr, 24), Color(0.95, 0.55, 1.0, fade * 0.9), 2.5)
			"mutator":
				var beam_alpha := clampf(1.0 - t * 2.0, 0.0, 1.0)
				if beam_alpha > 0.0:
					var w := lerpf(36.0, 6.0, t * 2.0)
					draw_line(Vector2(0, -640), Vector2.ZERO, Color(0.22, 0.95, 0.38, beam_alpha * 0.42), w)
					draw_line(Vector2(0, -640), Vector2.ZERO, Color(0.82, 1.0, 0.72, beam_alpha * 0.85), w * 0.3)
				for wave in 2:
					var wt := clampf((t - wave * 0.18) / 0.82, 0.0, 1.0)
					if wt <= 0.0 or wt >= 1.0: continue
					var wr := radius * (0.15 + 0.85 * pow(wt, 0.7))
					var wa := (1.0 - wt) * 0.85
					var ring := Iso.ell(Vector2.ZERO, wr, wr, 64)
					draw_colored_polygon(ring, Color(0.24, 0.88, 0.34, wa * 0.14))
					Iso.outline(self, ring, Color(0.55, 1.0, 0.52, wa), 3.5)
				for pt in sub_points:
					var local := Iso.dir(pt - global_position)
					var pr := 14.0 + t * 34.0
					var bio := Iso.ell(local, pr, pr, 24)
					draw_colored_polygon(bio, Color(0.32, 1.0, 0.42, fade * 0.28))
					Iso.outline(self, bio, Color(0.75, 1.0, 0.65, fade * 0.95), 2.5)
			"reveal":
				for wave in 2:
					var wt := clampf((t - wave * 0.22) / 0.78, 0.0, 1.0)
					if wt <= 0.0 or wt >= 1.0: continue
					var wr := radius * pow(wt, 0.8)
					var wa := (1.0 - wt) * 0.72
					var ring := Iso.ell(Vector2.ZERO, wr, wr, 80)
					draw_colored_polygon(ring, Color(0.76, 0.34, 0.96, wa * 0.06))
					Iso.outline(self, ring, Color(0.92, 0.56, 1.0, wa), 2.5)
				var sweep_angle := t * TAU * 1.5
				var tip := Vector2.from_angle(sweep_angle) * radius * minf(1.0, t * 2.2)
				draw_line(Vector2.ZERO, tip, Color(0.96, 0.68, 1.0, fade * 0.85), 2.5)
			"force_shield":
				var wr := radius * (0.35 + 0.65 * pow(t, 0.55))
				var ring := Iso.ell(Vector2.ZERO, wr, wr, 64)
				draw_colored_polygon(ring, Color(0.35, 0.86, 1.0, fade * 0.16))
				Iso.outline(self, ring, Color(0.68, 0.95, 1.0, fade * 0.95), 3.5)
			"clone":
				var wr := lerpf(10.0, 38.0, t)
				var ring := Iso.ell(Vector2.ZERO, wr, wr, 28)
				draw_colored_polygon(ring, Color(0.32, 0.95, 0.68, fade * 0.22))
				Iso.outline(self, ring, Color(0.68, 1.0, 0.85, fade * 0.9), 2.5)
				draw_line(Vector2(0, -48.0 * (1.0 - t * 0.5)), Vector2.ZERO, Color(0.55, 1.0, 0.82, fade * 0.75), 4.0)
			"bio_reactor":
				var wr := lerpf(16.0, 62.0, t)
				var ring := Iso.ell(Vector2.ZERO, wr, wr, 32)
				draw_colored_polygon(ring, Color(0.35, 0.95, 0.42, fade * 0.18))
				Iso.outline(self, ring, Color(0.72, 1.0, 0.58, fade * 0.9), 2.5)
			"psychic_capture":
				var wr := lerpf(12.0, 44.0, t)
				var ring := Iso.ell(Vector2.ZERO, wr, wr, 28)
				Iso.outline(self, ring, Color(0.94, 0.42, 1.0, fade * 0.95), 3.0)
				if origin.is_finite():
					var src := Iso.dir(origin - global_position)
					draw_line(src, Vector2.ZERO, Color(0.92, 0.45, 1.0, fade * 0.85), 2.5)

static func spawn_yuri_fx(world, kind: String, point: Vector2, radius: float, duration: float, inner := 0.0, origin := Vector2.INF, sub_points: Array[Vector2] = []) -> void:
	if world == null or not is_instance_valid(world.effects_root): return
	if not world.position_visible_to("ally", point) and kind not in ["dominator", "mutator", "reveal"]: return
	var fx := YuriSuperFx.new()
	fx.kind = kind
	fx.position = point
	fx.radius = radius
	fx.inner_radius = inner
	fx.duration = duration
	fx.origin = origin
	fx.sub_points = sub_points
	world.effects_root.add_child(fx)

static func play_building_fx(world, kind: String, point: Vector2, aux := Vector2.INF, value := 0.0) -> void:
	if world == null: return
	match kind:
		"grinder":
			if world.position_visible_to("ally", point):
				Effects.spawn_sparks(point, 12, Color(1.0, 0.76, 0.36))
				Effects.spawn_flash(point, 30.0, Color(1.0, 0.58, 0.24))
				if value > 0.0:
					Effects.spawn_text(point, "+$%d" % roundi(value), Color(0.55, 1.0, 0.58), Vector2(0, -18))
			if not Ra2Sfx.play("EnterTransport", point):
				Ra2Sfx.play("Bonus", point)
		"bio_reactor":
			spawn_yuri_fx(world, "bio_reactor", point, 58.0, 0.65)
			if world.position_visible_to("ally", point):
				Effects.spawn_text(point, "+%d 电力" % roundi(value if value > 0.0 else 100.0), Color(0.56, 1.0, 0.62), Vector2(0, -24))
			Ra2Sfx.play("PowerOn", point)
		"bunker_enter":
			if world.position_visible_to("ally", point):
				Effects.spawn_sparks(point, 8, Color(0.85, 0.9, 0.96))
			Ra2Sfx.play("EnterTransport", point)
		"force_shield":
			spawn_yuri_fx(world, "force_shield", point, value if value > 0.0 else 220.0, 0.95)
			if world.position_visible_to("ally", point):
				Effects.spawn_flash(point, 56.0, Color(0.52, 0.92, 1.0))
			Ra2Sfx.play("IronCurtainDeflect", point)
		"psychic_capture":
			spawn_yuri_fx(world, "psychic_capture", point, 44.0, 0.55, 0.0, aux)
			if world.position_visible_to("ally", point):
				Ra2Fx.play(world.effects_root, point, "YURICNTL", 1.0, true)

static func clone_infantry(world, factory, unit) -> void:
	if not AlliedAbilities.infantry(unit) or unit.unit_id in GameData.UNIQUE_HERO_TYPES: return
	var owner: String = cloning_house(world, factory)
	for vat in world._warm_owner_buildings(factory.side):
		if not is_instance_valid(vat) or vat.building_id != "NACLON" or vat.side != factory.side or not vat.is_operational(): continue
		# Campaigns can represent multiple distinct houses on the same combat side.
		if cloning_house(world, vat) != owner: continue
		var exit: Vector2 = vat._spawn_point(unit.unit_id)
		if exit.is_finite() and world.spawn_unit(unit.unit_id, factory.side, exit, vat, true) != null:
			spawn_yuri_fx(world, "clone", exit, 38.0, 0.65)
			if not Ra2Sfx.play("CloningVatsCreate", vat.position):
				Ra2Sfx.play("PowerOn", vat.position)

static func cloning_house(world, building) -> String:
	if building.side == "enemy":
		match world.mission.get("id", ""):
			"yr_hollywood": return str(building.special.get("hollywood_house", ""))
			"yr_allied_first": return str(building.special.get("allied_first_room", ""))
			"yr_allied_finale": return str(building.special.get("allied_finale_room", ""))
			"yr_deja_vu": return str(building.special.get("deja_vu_room", ""))
	return world.economy_owner(building)

const SENSOR_RANGE := 15.0 * 55.0

static func senses(sensor, point: Vector2) -> bool:
	return sensor.is_operational() and sensor.position.distance_squared_to(point) <= SENSOR_RANGE * SENSOR_RANGE

static func reveals(world, observer: String, point: Vector2) -> bool:
	for sensor in world.get_tree().get_nodes_in_group(&"psychic_sensors"):
		if world.is_ancestor_of(sensor) and BattleRequest.friendly(sensor.side,observer) and senses(sensor,point): return true
	return false

static func active_beacons(world) -> Dictionary:
	var beacons := {}
	if world.mission.get("id") == "yr_head_games":
		for site in world.buildings:
			if not world.actor_alive(site) or not site.special.has("head_games_beacon"): continue
			var wing: int = site.special.head_games_beacon
			if not world.allied_state.has("head_games_freed_%d" % wing): beacons[wing] = site
	return beacons

static func control_source(target, beacons: Dictionary):
	var source = target.special.get("controller")
	if not AlliedAbilities.alive(source): source = target.special.get("dominator_source")
	if not AlliedAbilities.alive(source): source = beacons.get(target.special.get("head_games_wing", -1))
	if AlliedAbilities.alive(source) and source.side == target.side: return source
	return null

static func visible_control_source(world, target, beacons: Dictionary):
	var source = control_source(target, beacons)
	if source == null or (source is Unit and source.embarked_in != null) or (target is Unit and target.embarked_in != null): return null
	# Keep the control relation visible without selection or the retail attack-line timeout.
	if not world.actor_visible_to("ally", source) or not world.actor_visible_to("ally", target): return null
	return source

static func draw_control(world, overlay, target, beacons: Dictionary) -> void:
	var source = visible_control_source(world, target, beacons)
	if source == null: return
	# Mission beacons and the permanent dominator use project-specific links, not CaptureManager.
	var managed: bool = source == target.special.get("controller")
	MindLink.draw_link(overlay, MindLink.endpoints(source, target, managed), source._col, Time.get_ticks_msec())

static func draw_orders(world, overlay) -> void:
	var pulse := 0.5 + 0.5 * sin(float(Time.get_ticks_msec()) * 0.004)
	for sensor in world.get_tree().get_nodes_in_group(&"psychic_sensors"):
		if not world.is_ancestor_of(sensor) or not BattleRequest.friendly(sensor.side,"ally") or not sensor.is_operational(): continue
		var sensor_ring := Iso.ell(Iso.dir(sensor.position), 52.0 + pulse * 14.0, 52.0 + pulse * 14.0, 32)
		Iso.outline(overlay, sensor_ring, Color(0.88, 0.45, 0.96, 0.28 + 0.16 * pulse), 1.5)
		for unit in world.neighborhood.nearby(sensor.position,SENSOR_RANGE):
			if not unit is Unit or not world.actor_alive(unit) or BattleRequest.friendly(unit.side,"ally") or not senses(sensor,unit.position): continue
			if unit.embarked_in != null or not world.actor_visible_to("ally",unit): continue
			var target = unit.attack_target
			if world.actor_alive(target) and BattleRequest.friendly(target.side,"ally"):
				overlay.draw_line(Iso.dir(unit.position), Iso.dir(target.position), Color(0.96,0.34,0.94,0.78), 1.8)
			elif unit.has_move_order and unit.move_target.is_finite() and unit.position.distance_squared_to(unit.move_target) > 400.0:
				overlay.draw_line(Iso.dir(unit.position), Iso.dir(unit.move_target), Color(0.84,0.52,0.95,0.42), 1.2)

static func launch(source, point: Vector2) -> bool:
	var world = source.battle
	if source.sw_type() == "PsychicReveal":
		if not Rect2(Vector2.ZERO,Vector2.ONE*world.map_size).has_point(point): return false
		if world.fog != null: world.fog._reveal(source.side,point,REVEAL_RADIUS,5.0)
		spawn_yuri_fx(world, "reveal", point, REVEAL_RADIUS, 1.5)
		if is_instance_valid(world.effects_root):
			var ring := Ra2Fx.play(world.effects_root, point, "RING1", 1.8, true) as Ra2Fx
			if ring != null: ring.tint = Color(0.88, 0.48, 1.0, 0.9)
		Ra2Sfx.play("YuriDeploy", point)
		Events.emit_radar_ping(point,"friendly_support")
		return true
	if not preload("res://scripts/units/soviet_specials.gd").can_aim_at(source, point): return false
	if source.sw_type() == "GeneticConverter":
		var converted_points: Array[Vector2] = []
		for victim in world.units.duplicate():
			if not world.actor_alive(victim) or victim.embarked_in != null or not AlliedAbilities.infantry(victim): continue
			if victim.position.distance_to(point) > MUTATOR_RADIUS: continue
			if victim.special.get("expedition_mission_unit", false): continue
			if victim.unit_id == "BRUTE":
				if BattleRequest.friendly(source.side, victim.side): victim.heal(victim.max_hp, source)
				continue
			var pos: Vector2 = victim.position
			converted_points.append(pos)
			AlliedAbilities.consume(victim)
			world.spawn_unit("BRUTE", source.side, pos)
		spawn_yuri_fx(world, "mutator", point, MUTATOR_RADIUS, 1.65, 0.0, Vector2.INF, converted_points)
		if is_instance_valid(world.effects_root):
			Effects.spawn_flash(source.art_center(), 54.0, Color(0.45, 1.0, 0.55))
			Effects.spawn_flash(point, 96.0, Color(0.38, 1.0, 0.48))
			for idx in 5:
				var offset := Vector2.from_angle(idx * TAU / 5.0) * (MUTATOR_RADIUS * 0.42)
				var gas := Ra2Fx.play(world.effects_root, point + offset, "TXGASG" if idx % 2 == 0 else "VIRUSD", 1.15, true) as Ra2Fx
				if gas != null: gas.tint = Color(0.45, 1.0, 0.45, 0.85)
		Ra2Sfx.play("YuriDeploy", point)
		Ra2Sfx.play("ChronosphereMove", point)
	else:
		var converted_points: Array[Vector2] = []
		var converted_units: Dictionary = {}
		for victim in world.units.duplicate():
			if not world.actor_alive(victim) or victim.embarked_in != null or victim.is_air or victim.position.distance_to(point) > DOMINATOR_MIND_RADIUS: continue
			if victim.special.get("expedition_mission_unit", false): continue
			if not BattleRequest.friendly(source.side,victim.side) and not AlliedAbilities.flag(victim,"ImmuneToPsionics"):
				if not victim.special.has("dominator_original_side"):
					victim.special.dominator_original_side = str(victim.special.get("original_side", victim.side))
				AlliedAbilities.change_side(victim, source.side, true, false, source)
				victim.special.dominator_source = source
				converted_units[victim] = true
				converted_points.append(victim.position)
				if is_instance_valid(world.effects_root):
					Ra2Fx.play(world.effects_root, victim.position, "MINDANIM", 1.0, true)
		for victim in world.units.duplicate():
			if not world.actor_alive(victim) or victim.embarked_in != null or victim.is_air or converted_units.has(victim): continue
			if BattleRequest.friendly(source.side, victim.side): continue
			var dist: float = victim.position.distance_to(point)
			if dist <= DOMINATOR_BLAST_RADIUS:
				var falloff := clampf(1.0 - dist / (DOMINATOR_BLAST_RADIUS * 1.15), 0.25, 1.0)
				victim.receive_hit(350.0 * falloff, "shell", {}, source)
		for site in world.buildings.duplicate():
			if not world.actor_alive(site): continue
			var bdist: float = site.position.distance_to(point)
			if bdist <= DOMINATOR_BLAST_RADIUS:
				var bdmg := Ra2Damage.target_damage(1000.0, "DominatorWH", site, bdist)
				if bdmg > 0.0:
					site.receive_hit(bdmg, "shell", {}, source, "DominatorWH")
		spawn_yuri_fx(world, "dominator", point, DOMINATOR_BLAST_RADIUS, 1.85, DOMINATOR_MIND_RADIUS, Vector2.INF, converted_points)
		if is_instance_valid(world.effects_root):
			Effects.spawn_flash(source.art_center(), 64.0, Color(0.86, 0.48, 1.0))
			Effects.spawn_flash(point, 128.0, Color(0.88, 0.42, 1.0))
			Effects.spawn_sparks(point, 20, Color(0.92, 0.56, 1.0))
			var ring := Ra2Fx.play(world.effects_root, point, "RING1", 2.2, true) as Ra2Fx
			if ring != null: ring.tint = Color(0.88, 0.42, 1.0, 0.95)
			for i in 3:
				var bolt_at := point + Vector2.from_angle(i * TAU / 3.0) * 95.0
				var bolt := Ra2Fx.play(world.effects_root, bolt_at, "WCLBOLT%d" % ((i % 3) + 1), 1.0, true) as Ra2Fx
				if bolt != null:
					bolt.draw_offset = Vector2(0, -50)
					bolt.tint = Color(0.86, 0.42, 1.0, 0.95)
		Ra2Sfx.play("YuriMindControl")
		Ra2Sfx.play("NukeExplosion", point)
	Events.emit_radar_ping(point, "alert")
	return true
