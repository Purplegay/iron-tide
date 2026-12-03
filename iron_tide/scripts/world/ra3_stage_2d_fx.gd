extends RefCounted
## Unified 3D-stage projected renderer for all 2D RA2/YR combat, death, building & superweapon VFX
## that live outside C&C4/RA3 pipelines when Ra3World3DStage hides the legacy 2D Battle tree.

const YrDeathFx = preload("res://scripts/core/yr_death_fx.gd")
const YrVehicleDebris = preload("res://scripts/core/yr_vehicle_debris.gd")
const YrMagneticWave = preload("res://scripts/core/yr_magnetic_wave.gd")
const YuriSupport = preload("res://scripts/world/yuri_support.gd")
const DiskDrain = preload("res://scripts/units/disk_drain.gd")
const ShieldBreakWave = preload("res://scripts/core/shield_break_wave.gd")
const ShockPulse = preload("res://scripts/core/shock_pulse.gd")
const EliteCannonFx = preload("res://scripts/core/elite_cannon_fx.gd")
const CommandoShotFx = preload("res://scripts/units/commando_shot_fx.gd")
const WeaponLook = preload("res://scripts/core/weapon_look.gd")
const BlueArcFx = preload("res://scripts/core/blue_arc_fx.gd")
const YrSignatureFx = preload("res://scripts/core/yr_signature_fx.gd")
const QuietSonar = preload("res://scripts/core/quiet_sonar.gd")
const RifleBatch = preload("res://scripts/core/rifle_fx_batch.gd")
const DamageFire = preload("res://scripts/buildings/building_damage_fire.gd")
const RepairIndicator = preload("res://scripts/buildings/building_repair_indicator.gd")
const BuildingSaleFx = preload("res://scripts/buildings/building_sale_fx.gd")
const BuildingRubble = preload("res://scripts/buildings/building_rubble.gd")
const StormPresentation = preload("res://scripts/world/storm_presentation.gd")
const SovietSpecials = preload("res://scripts/units/soviet_specials.gd")
const AmericanParadrop = preload("res://scripts/world/american_paradrop.gd")
const MindLink = preload("res://scripts/core/yr_mind_control_link.gd")
const AttackRangePreview = preload("res://scripts/world/attack_range_preview.gd")

static func draw(fb, stage, canvas: Control, world) -> int:
	var count := 0
	if not is_instance_valid(world):
		return 0
	var tree: SceneTree = world.get_tree()
	# 0. Attack range & ability cast range rings on 3D terrain
	count += _draw_tactical_ranges(fb, stage, canvas, world)
	# 1. Persistent ruins & reverse-buildup sale animations
	if tree != null:
		for n in tree.get_nodes_in_group(&"yr_building_rubble"):
			if is_instance_valid(n) and not n.is_queued_for_deletion() and n.visible and n is BuildingRubble and n.world == world:
				count += _draw_building_rubble(fb, stage, canvas, world, n)
		if stage == null or not stage.has_method("_sync_sale_proxies"):
			for n in tree.get_nodes_in_group(&"building_sale_visuals"):
				if is_instance_valid(n) and not n.is_queued_for_deletion() and n.visible and n is BuildingSaleFx and n.world == world:
					count += _draw_building_sale(fb, stage, canvas, world, n)
	# 2. Building damage fire, repair wrench, Boris laser, Ivan/C4 bombs & mind control links
	var px_to_3d := 1.10 / maxf(0.01, float(stage.world_px_per_3d))
	var cam: Camera3D = stage._camera_3d
	var cam_axes: Basis = cam.global_basis if cam != null else Basis.IDENTITY
	var now_ms := Time.get_ticks_msec()
	var now_sec := float(now_ms) * 0.001
	var beacons: Dictionary = YuriSupport.active_beacons(world)
	var has_beacons := not beacons.is_empty()
	for b in world.buildings:
		if not is_instance_valid(b) or b._dead or not world.actor_visible_to("ally", b):
			continue
		if b._damage_fire != null and b._damage_fire.visible:
			count += _draw_building_fire(fb, stage, canvas, b, b._damage_fire, cam, cam_axes, px_to_3d)
		if b._repair_indicator != null and b._repair_indicator.visible:
			count += _draw_repair_indicator(stage, canvas, b, b._repair_indicator)
		if not b.special.is_empty():
			if b.special.has("airstrike_mark"):
				count += _draw_boris_laser(fb, stage, canvas, b)
			if b.special.has("ivan_bomb") or float(b.special.get("c4_left", 0.0)) > 0.0:
				count += _draw_actor_bomb(fb, stage, canvas, b, true)
			if b.special.has("controller") or b.special.has("dominator_source") or (has_beacons and b.special.has("head_games_wing")):
				count += _draw_mind_control_link(fb, stage, canvas, world, b, beacons, now_ms)
	# 3. 2D Unit damage smoke, Tesla EMP, airborne shadows, parachutes, squid grip, Ivan bombs & mind control
	for u in world.units:
		if not is_instance_valid(u) or u._dead or u.embarked_in != null or not world.actor_visible_to("ally", u):
			continue
		var vis_pos: Vector2 = stage.actor_visual_position(u)
		var extra_y: float = stage._unit_extra_y(u)
		if u._ra3_model == null and not u.data.has("cnc4_model") and extra_y > 0.6 and not u.uses_missile_pitch():
			count += _draw_air_shadow(fb, stage, canvas, vis_pos, u.radius, extra_y)
		if u.special.has("para_height") and not u.special.has("t1_flight"):
			count += _draw_parachute(fb, stage, canvas, u, vis_pos, extra_y)
		if u.special.get("squid") != null:
			count += _draw_squid_grip(fb, stage, canvas, u, vis_pos)
		if u.special.has("ivan_bomb"):
			count += _draw_actor_bomb(fb, stage, canvas, u, false)
		if u.special.has("controller") or u.special.has("dominator_source") or (has_beacons and u.special.has("head_games_wing")):
			count += _draw_mind_control_link(fb, stage, canvas, world, u, beacons, now_ms)
		if u._stun_timer > 0.0 and u.has_buff("tesla_emp"):
			count += _draw_unit_emp(fb, stage, canvas, u, now_sec)
		if u._ra3_model == null and not u.data.has("cnc4_model") and not u.is_naval and u.hp < u.max_hp * 0.42:
			count += _draw_unit_smoke(fb, stage, canvas, u, now_sec)
	# 4. Soviet Nuclear Missiles (ascending & descending)
	if not world.allied_state.get("soviet_nukes", []).is_empty():
		count += _draw_soviet_nukes(fb, stage, canvas, world)
	# 5. Psychic Sensor warning rings & enemy order prediction lines
	if tree != null and tree.has_group(&"psychic_sensors"):
		count += _draw_psychic_sensor_orders(fb, stage, canvas, world, now_sec)
	# 6. Lightning Storm dark clouds
	var storm_node = world.get_node_or_null("StormPresentation")
	if is_instance_valid(storm_node) and storm_node is StormPresentation:
		count += _draw_storm_clouds(fb, stage, canvas, world)
	# 7. Any Ra2Fx or RifleBatch parented directly on Battle instead of effects_root
	for child in world.get_children():
		if not (child is Node2D) or not child.visible or child.is_queued_for_deletion():
			continue
		if child is Ra2Fx and child.anim.get("tex") != null:
			if world.position_visible_to("ally", child.global_position):
				count += _draw_ra2_fx(fb, stage, canvas, child)
		elif child is RifleBatch:
			count += _draw_rifle_batch(fb, stage, canvas, world, child)
	return count

static func draw_effect_node(fb, stage, canvas: Control, world, fx: Node2D) -> int:
	if fx is YrDeathFx:
		return _draw_yr_death_fx(fb, stage, canvas, world, fx)
	if fx is YrVehicleDebris:
		return _draw_yr_vehicle_debris(fb, stage, canvas, world, fx)
	if fx is YrMagneticWave:
		return _draw_magnetic_wave(fb, stage, canvas, world, fx)
	if fx is YuriSupport.YuriSuperFx:
		return _draw_yuri_super_fx(fb, stage, canvas, world, fx)
	if fx is DiskDrain.DiskRayFx:
		return _draw_disk_ray(fb, stage, canvas, world, fx)
	if fx is ShieldBreakWave:
		return _draw_shield_break(fb, stage, canvas, world, fx)
	if fx is ShockPulse:
		return _draw_shock_pulse(fb, stage, canvas, world, fx)
	if fx is EliteCannonFx:
		return _draw_elite_cannon(fb, stage, canvas, world, fx)
	if fx is CommandoShotFx:
		return _draw_commando_shot(fb, stage, canvas, world, fx)
	if fx is WeaponLook:
		return _draw_weapon_look(fb, stage, canvas, world, fx)
	if fx is BlueArcFx:
		return _draw_blue_arc(fb, stage, canvas, world, fx)
	if fx is YrSignatureFx:
		return _draw_yr_signature(fb, stage, canvas, world, fx)
	if fx is QuietSonar:
		return _draw_quiet_sonar(fb, stage, canvas, world, fx)
	return 0

static func _draw_ra2_fx(fb, stage, canvas: Control, fx: Ra2Fx) -> int:
	var scale: float = fb.pixel_scale(stage, fx.global_position)
	var screen: Vector2 = fb.surface(stage, fx.global_position, 1.0)
	var dim: Vector2 = fx.anim.cell * fx.node_scale * scale
	var dst := Rect2(screen + fx.draw_offset * scale - dim * 0.5, dim)
	var src: Rect2 = RA2Art.fx_rect(fx.anim, fx.frame)
	if src.size == Vector2.ZERO and fx.anim.cell != Vector2.ZERO:
		src = Rect2(Vector2.ZERO, fx.anim.cell)
	if fx.material != null:
		var ritem: RID = fb._glow_layer(canvas, fx.material)
		RenderingServer.canvas_item_add_texture_rect_region(ritem, dst, fx.anim.tex.get_rid(), src, fx.tint)
	else:
		canvas.draw_texture_rect_region(fx.anim.tex, dst, src, fx.tint)
	return 1

static func _draw_rifle_batch(fb, stage, canvas: Control, world, fx: RifleBatch) -> int:
	var ritem: RID = fb._glow_layer(canvas, fx.material) if fx.material != null else RID()
	var drawn := 0
	for e in fx.entries:
		if not e.visible or not world.position_visible_to("ally", e.point):
			continue
		var size: Vector2 = e.anim.cell * e.scale * fb.pixel_scale(stage, e.point)
		var dst := Rect2(fb.surface(stage, e.point, 1.0) - size * 0.5, size)
		var src: Rect2 = RA2Art.fx_rect(e.anim, e.frame)
		if ritem.is_valid():
			RenderingServer.canvas_item_add_texture_rect_region(ritem, dst, e.anim.tex.get_rid(), src, Color.WHITE)
		else:
			canvas.draw_texture_rect_region(e.anim.tex, dst, src)
		drawn += 1
	return drawn

static func _draw_yr_death_fx(fb, stage, canvas: Control, world, fx: YrDeathFx) -> int:
	if fx.retiring or fx.texture == null or fx.art.is_empty():
		return 0
	var rects: Array = fx.art.get("rects", [])
	if fx.frame < 0 or fx.frame >= rects.size():
		return 0
	if not world.position_visible_to("ally", fx.global_position):
		return 0
	var rect: Dictionary = rects[fx.frame]
	var cell: Array = fx.art.get("cell", [0, 0])
	var sc: float = fb.pixel_scale(stage, fx.global_position)
	var draw_size := Vector2(float(cell[0]), float(cell[1])) * fx.sprite_scale * sc
	if draw_size.x < 0.5 or draw_size.y < 0.5:
		return 0
	var lift_3d := 0.8 + maxf(0.0, fx.lift / maxf(0.01, float(stage.world_px_per_3d)))
	var sp: Vector2 = fb.surface(stage, fx.global_position, lift_3d)
	var src := Rect2(float(rect.x), float(rect.y), float(rect.w), float(rect.h))
	canvas.draw_texture_rect_region(fx.texture, Rect2(sp - draw_size * 0.5, draw_size), src)
	return 1

static func _draw_yr_vehicle_debris(fb, stage, canvas: Control, world, fx: YrVehicleDebris) -> int:
	var states_var = world.allied_state.get(YrVehicleDebris.KEY)
	if states_var == null or not (states_var is Array) or states_var.is_empty():
		return 0
	var drawn := 0
	var px_per_3d := maxf(0.01, float(stage.world_px_per_3d))
	for state in states_var:
		var pt: Vector2 = state.point
		if not world.position_visible_to("ally", pt):
			continue
		var shp: bool = state.get("kind", "vxl") == "shp"
		var sid := str(state.id)
		var meta: Dictionary = fx._meta_for(sid, shp)
		var texture: Texture2D = fx.textures.get(sid)
		if texture == null:
			var path := "res://assets/ra2/death/" + sid + ".png"
			if ResourceLoader.exists(path):
				texture = load(path)
				fx.textures[sid] = texture
		if texture == null:
			continue
		var rects: Array = meta.get("rects", [])
		if rects.is_empty():
			continue
		var pose := posmod(int((float(state.phase) + float(state.spin) * float(state.age)) / TAU * 8.0), 8)
		var frame := posmod(int(float(state.age) * float(state.fps)), maxi(1, int(meta.count))) if shp else pose * 16 + int(state.facing)
		if frame < 0 or frame >= rects.size():
			continue
		var rect: Dictionary = rects[frame]
		var sc: float = fb.pixel_scale(stage, pt)
		var gsp: Vector2 = fb.surface(stage, pt, 0.12)
		canvas.draw_circle(gsp, maxf(1.5, 3.0 * sc), Color(0.0, 0.0, 0.0, 0.22))
		var lift_3d := 0.25 + maxf(0.0, float(state.lift)) / px_per_3d
		var sp: Vector2 = fb.surface(stage, pt, lift_3d)
		var size: Vector2 = (meta.size as Vector2) * sc
		var origin: Vector2 = (meta.origin as Vector2) * sc
		canvas.draw_texture_rect_region(texture, Rect2(sp - origin, size), Rect2(float(rect.x), float(rect.y), float(rect.w), float(rect.h)))
		drawn += 1
	return drawn

static func _draw_building_fire(fb, stage, canvas: Control, b: Building, df: DamageFire, cam: Camera3D, cam_axes: Basis, px_to_3d: float) -> int:
	var n := df.active_count()
	if n <= 0 or cam == null:
		return 0
	var rec: Dictionary = stage._building_proxies.get(b.get_instance_id(), {})
	var has_proxy: bool = not rec.is_empty() and is_instance_valid(rec.get("root")) and rec.root.visible
	var root_pos: Vector3 = rec.root.position if has_proxy else stage.world_2d_to_3d(b.global_position, b._on_water, 0.0)
	var fbias: float = float(rec.get("forward_bias", 0.6)) + 0.18
	var sc: float = fb.pixel_scale(stage, b.global_position) * 1.10
	var bscale := maxf(0.01, float(b.RA2_SPRITE_SCALE))
	var types: Array = DamageFire.config.types
	if types.is_empty():
		return 0
	var drawn := 0
	for index in n:
		var anim := RA2Art.fx(str(types[index % types.size()]))
		if anim.is_empty() or anim.get("tex") == null:
			continue
		var fpos_px := df.fire_position(index) / bscale
		var p3 := root_pos + cam_axes.x * (fpos_px.x * px_to_3d) + cam_axes.y * (-fpos_px.y * px_to_3d) + cam_axes.z * fbias
		if cam.is_position_behind(p3):
			continue
		var sp: Vector2 = stage.world_3d_to_screen(p3)
		var frame := int(floor(df.elapsed * float(anim.fps) + index * 11)) % maxi(1, int(anim.count))
		var sz: Vector2 = anim.cell * b.RA2_SPRITE_SCALE * sc
		canvas.draw_texture_rect_region(anim.tex, Rect2(sp - sz * 0.5, sz), RA2Art.fx_rect(anim, frame))
		drawn += 1
	return drawn

static func _draw_repair_indicator(stage, canvas: Control, b: Building, ri: RepairIndicator) -> int:
	if not ri.active() or RepairIndicator.textures.is_empty():
		return 0
	var sp: Vector2 = stage.world_2d_to_screen(b.global_position, 6.2)
	if sp.x < -100.0:
		return 0
	var frame := ri.frame_index()
	var offset: Array = RepairIndicator.metadata.frames[frame].offset
	var at := (sp + Vector2(-20.0, -40.0)).round()
	canvas.draw_texture(RepairIndicator.textures[frame], at + Vector2(float(offset[0]) - 12.0, float(offset[1]) - 7.0))
	if b.repair_waiting_funds:
		canvas.draw_string(ThemeDB.fallback_font, at + Vector2(43, 22), "等待资金", HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color(1, 0.82, 0.3))
	return 1

static func _draw_building_sale(fb, stage, canvas: Control, world, fx: BuildingSaleFx) -> int:
	if fx.frame < 0 or fx.art.is_empty() or not world.position_visible_to("ally", fx.global_position):
		return 0
	var tex: Texture2D = fx.art.get("detail_tex") if fx.art.get("detail_tex") != null else fx.art.get("tex")
	if tex == null:
		return 0
	var count := int(fx.art.get("count", 0))
	if count <= 0:
		return 0
	var anchor := RA2Art.anchor(fx.art, [count - 1])
	var fsz := RA2Art.frame_size(fx.art)
	var base := Vector2(-anchor.x, fx.radius * 0.35 - anchor.y)
	var sc: float = fb.pixel_scale(stage, fx.global_position) * 1.10
	var sp: Vector2 = fb.surface(stage, fx.global_position, 0.15)
	var src := RA2Art.src_rect(fx.art, fx.frame)
	var dsc := float(fx.art.get("detail_scale", 2.0 if fx.art.get("detail_tex") != null else 1.0))
	if dsc != 1.0:
		src = Rect2(src.position * dsc, src.size * dsc)
	canvas.draw_texture_rect_region(tex, Rect2(sp + base * sc, fsz * sc), src)
	return 1

static func _draw_building_rubble(fb, stage, canvas: Control, _world, fx: BuildingRubble) -> int:
	if fx.art.is_empty():
		return 0
	var anchor := RA2Art.anchor(fx.art, [0])
	var base := Vector2(-anchor.x, fx.radius * 0.35 - anchor.y)
	var sc: float = fb.pixel_scale(stage, fx.global_position) * 1.10
	var sp: Vector2 = fb.surface(stage, fx.global_position, 0.08)
	if fx.rubble_texture != null:
		var rsz := fx.rubble_texture.get_size() * sc
		canvas.draw_texture_rect(fx.rubble_texture, Rect2(sp + base * sc, rsz), false)
		return 1
	var tex: Texture2D = fx.art.get("detail_tex") if fx.art.get("detail_tex") != null else fx.art.get("tex")
	if tex == null:
		return 0
	var src := RA2Art.src_rect(fx.art, fx.frame)
	var dsc := float(fx.art.get("detail_scale", 2.0 if fx.art.get("detail_tex") != null else 1.0))
	if dsc != 1.0:
		src = Rect2(src.position * dsc, src.size * dsc)
	canvas.draw_texture_rect_region(tex, Rect2(sp + base * sc, RA2Art.frame_size(fx.art) * sc), src)
	return 1

static func _draw_storm_clouds(fb, stage, canvas: Control, world) -> int:
	var drawn := 0
	var cloud_lift := 110.0 / maxf(0.01, float(stage.world_px_per_3d))
	for state in LightningStorm.storms(world):
		for cloud in state.get("clouds", []):
			if not world.position_visible_to("ally", cloud.point):
				continue
			var art := RA2Art.fx(str(cloud.id))
			var texture: Texture2D = art.get("tex")
			if texture == null:
				continue
			var frame := mini(int(art.get("count", 1)) - 1, maxi(0, int((state.time - cloud.born) * float(art.get("fps", 6.25)))))
			var sc: float = fb.pixel_scale(stage, cloud.point)
			var size: Vector2 = art.get("cell", Vector2.ZERO) * sc
			var sp: Vector2 = fb.surface(stage, cloud.point, cloud_lift)
			canvas.draw_texture_rect_region(texture, Rect2(sp - size * 0.5, size), RA2Art.fx_rect(art, frame))
			drawn += 1
	return drawn

static func _draw_magnetic_wave(fb, stage, canvas: Control, world, fx: YrMagneticWave) -> int:
	var end := fx.head()
	var start := fx.tail()
	if end <= start:
		return 0
	if not world.position_visible_to("ally", fx.first) and not world.position_visible_to("ally", fx.last):
		return 0
	var a_w := fx.first.lerp(fx.last, start)
	var b_w := fx.first.lerp(fx.last, end)
	var p0: Vector2 = fb.surface(stage, a_w, 1.8)
	var p1: Vector2 = fb.surface(stage, b_w, 1.5)
	var span := p1 - p0
	var slen := span.length()
	if slen < 2.0:
		return 0
	var dir := span / slen
	var perp := dir.orthogonal()
	var sc: float = fb.pixel_scale(stage, a_w.lerp(b_w, 0.5))
	var hw := maxf(3.0, 9.0 * sc)
	var poly := PackedVector2Array([p0 - perp * hw, p1 - perp * hw, p1 + perp * hw, p0 + perp * hw])
	canvas.draw_colored_polygon(poly, Color(0.58, 0.34, 1.0, 0.24))
	var segs := clampi(int(slen / 14.0), 4, 18)
	var wave_pts := PackedVector2Array()
	for i in segs + 1:
		var t := float(i) / float(segs)
		var osc := sin(t * TAU * 3.0 - fx.tick_age * 0.75) * hw * 0.55
		wave_pts.append(p0.lerp(p1, t) + perp * osc)
	canvas.draw_polyline(wave_pts, Color(0.75, 0.55, 1.0, 0.85), maxf(1.8, 2.8 * sc), true)
	canvas.draw_line(p0, p1, Color(0.92, 0.86, 1.0, 0.65), maxf(1.2, 1.6 * sc), true)
	return 1

static func _draw_yuri_super_fx(fb, stage, canvas: Control, world, fx: YuriSupport.YuriSuperFx) -> int:
	if not world.position_visible_to("ally", fx.global_position):
		return 0
	var t := clampf(fx.age / maxf(0.01, fx.duration), 0.0, 1.0)
	var fade := 1.0 - t
	var sp: Vector2 = fb.surface(stage, fx.global_position, 0.3)
	var sc: float = fb.pixel_scale(stage, fx.global_position)
	match fx.kind:
		"dominator":
			var beam_alpha := clampf(1.0 - t * 2.2, 0.0, 1.0)
			if beam_alpha > 0.0:
				var w := lerpf(42.0, 8.0, t * 2.2) * sc
				canvas.draw_line(sp + Vector2(0, -680.0 * sc), sp, Color(0.68, 0.25, 1.0, beam_alpha * 0.45), w)
				canvas.draw_line(sp + Vector2(0, -680.0 * sc), sp, Color(0.95, 0.78, 1.0, beam_alpha * 0.85), w * 0.32)
			for wave in 3:
				var wt := clampf((t - wave * 0.14) / 0.72, 0.0, 1.0)
				if wt <= 0.0 or wt >= 1.0:
					continue
				var wr := fx.radius * (0.12 + 0.88 * pow(wt, 0.65))
				var wa := (1.0 - wt) * (0.85 - wave * 0.15)
				fb.draw_ring(stage, canvas, fx.global_position, wr, Color(0.86, 0.48, 1.0, wa))
			if fx.inner_radius > 0.0:
				var core_r := fx.inner_radius * (0.6 + 0.45 * sin(minf(1.0, t * 1.8) * PI * 0.5))
				fb.draw_ring(stage, canvas, fx.global_position, core_r, Color(1.0, 0.78, 1.0, fade * 0.95))
			for pt in fx.sub_points:
				fb.draw_ring(stage, canvas, pt, 18.0 + t * 28.0, Color(0.95, 0.55, 1.0, fade * 0.9))
		"mutator":
			var beam_alpha := clampf(1.0 - t * 2.0, 0.0, 1.0)
			if beam_alpha > 0.0:
				var w := lerpf(36.0, 6.0, t * 2.0) * sc
				canvas.draw_line(sp + Vector2(0, -640.0 * sc), sp, Color(0.22, 0.95, 0.38, beam_alpha * 0.42), w)
				canvas.draw_line(sp + Vector2(0, -640.0 * sc), sp, Color(0.82, 1.0, 0.72, beam_alpha * 0.85), w * 0.3)
			for wave in 2:
				var wt := clampf((t - wave * 0.18) / 0.82, 0.0, 1.0)
				if wt <= 0.0 or wt >= 1.0:
					continue
				var wr := fx.radius * (0.15 + 0.85 * pow(wt, 0.7))
				fb.draw_ring(stage, canvas, fx.global_position, wr, Color(0.55, 1.0, 0.52, (1.0 - wt) * 0.85))
			for pt in fx.sub_points:
				fb.draw_ring(stage, canvas, pt, 14.0 + t * 34.0, Color(0.32, 1.0, 0.42, fade * 0.85))
		"reveal":
			fb.draw_ring(stage, canvas, fx.global_position, fx.radius * (0.1 + 0.9 * t), Color(0.75, 0.45, 1.0, fade * 0.85))
		_:
			fb.draw_ring(stage, canvas, fx.global_position, fx.radius * (0.2 + 0.8 * t), Color(0.85, 0.5, 1.0, fade * 0.8))
	return 1

static func _draw_disk_ray(fb, stage, canvas: Control, _world, fx: DiskDrain.DiskRayFx) -> int:
	if not is_instance_valid(fx.disc) or not is_instance_valid(fx.target):
		return 0
	var p0: Vector2 = fb.surface(stage, fx.disc.global_position, 7.0)
	var p1: Vector2 = fb.surface(stage, fx.target.global_position, 1.2)
	var sc: float = fb.pixel_scale(stage, fx.target.global_position)
	var height := maxf(24.0, p1.y - p0.y)
	var tex: Texture2D = fx.anim.get("tex")
	if tex != null:
		var src := RA2Art.fx_rect(fx.anim, fx.frame)
		if src.size != Vector2.ZERO:
			var width := src.size.x * maxf(sc, height / maxf(1.0, src.size.y) * 0.85)
			var cx := lerpf(p0.x, p1.x, 0.5)
			var pulse := 0.85 + 0.15 * sin(fx._age * TAU * 2.2)
			var cone := PackedVector2Array([
				p0 + Vector2(-width * 0.18, 0.0),
				p0 + Vector2(width * 0.18, 0.0),
				Vector2(p1.x + width * 0.52, p1.y),
				Vector2(p1.x - width * 0.52, p1.y),
			])
			canvas.draw_colored_polygon(cone, Color(1.0, 0.9, 0.25, 0.16 * pulse))
			canvas.draw_texture_rect_region(tex, Rect2(Vector2(cx - width * 0.5, p0.y), Vector2(width, height)), src, Color(1.0, 1.0, 1.0, 0.92))
			return 1
	var w := 46.0 * sc
	for i in 4:
		var frac := fmod(float(i) / 4.0 - fx._age * 0.85 + 4.0, 1.0)
		var rx := lerpf(w * 0.22, w * 0.52, frac)
		var c := p0.lerp(p1, frac)
		canvas.draw_arc(c, rx, 0.0, TAU, 20, Color(1.0, 0.94, 0.15, 0.9), 2.2, true)
	return 1

static func _draw_shield_break(fb, stage, canvas: Control, world, fx: ShieldBreakWave) -> int:
	if not world.position_visible_to("ally", fx.global_position):
		return 0
	var alpha := 1.0 - smoothstep(ShieldBreakWave.EXPAND, ShieldBreakWave.LIFE, fx.age)
	if alpha <= 0.01:
		return 0
	for i in 2:
		var delay := float(i) * 0.12
		if fx.age < delay:
			continue
		var r := fx.radius * ShieldBreakWave.front(fx.age - delay) * (1.0 - float(i) * 0.08)
		if r >= 1.0:
			fb.draw_ring(stage, canvas, fx.global_position, r, Color(0.55, 0.95, 1.0, alpha * (1.0 - float(i) * 0.3)))
	return 1

static func _draw_shock_pulse(fb, stage, canvas: Control, world, fx: ShockPulse) -> int:
	if not world.position_visible_to("ally", fx.global_position):
		return 0
	var alpha := fx.fade()
	if alpha <= 0.01:
		return 0
	for i in 3:
		var delay := float(i) * 0.16
		if fx.age < delay:
			continue
		var r := fx.radius * fx.wave_fraction(delay) * (1.0 - float(i) * 0.055)
		if r >= 1.0:
			fb.draw_ring(stage, canvas, fx.global_position, r, Color(0.45, 0.9, 1.0, alpha * (1.0 - float(i) * 0.25)))
	return 1

static func _draw_elite_cannon(fb, stage, canvas: Control, world, fx: EliteCannonFx) -> int:
	if not world.position_visible_to("ally", fx.global_position):
		return 0
	var p3: Vector3 = stage.world_2d_to_3d(fx.global_position, true, 1.5)
	var sp: Vector2 = stage.world_3d_to_screen(p3)
	var sc: float = fb.pixel_scale(stage, fx.global_position)
	var dir_s: Vector2 = fb._project_dir_2d(stage, p3, fx.axis)
	var ax := dir_s.normalized() if dir_s.length_squared() > 0.0001 else fx.axis.normalized()
	var side := ax.orthogonal()
	var flash := 1.0 - clampf(fx.age / 0.095, 0.0, 1.0)
	if flash > 0.0:
		var tip := ax * ((17.0 + 12.0 * (1.0 - flash)) * sc)
		canvas.draw_colored_polygon(PackedVector2Array([sp, sp + (ax * 4.0 - side * 5.0) * sc, sp + tip, sp + (ax * 4.0 + side * 5.0) * sc]), Color(1.0, 0.43, 0.12, flash * 0.72))
		canvas.draw_line(sp, sp + tip * 0.67, Color(1.0, 0.91, 0.64, flash), 2.8 * sc, true)
		canvas.draw_circle(sp, 3.2 * sc, Color(1.0, 0.72, 0.31, flash * 0.85))
	var progress := fx.age / EliteCannonFx.LIFE
	for ember: Vector2 in EliteCannonFx.EMBERS:
		var p := sp + (ax * ember.x + side * ember.y) * ((0.32 + progress) * sc)
		canvas.draw_line(p - ax * (3.0 * (1.0 - progress) * sc), p, Color(1.0, 0.59, 0.23, (1.0 - progress) * 0.8), 1.25 * sc, true)
	return 1

static func _draw_commando_shot(fb, stage, canvas: Control, world, fx: CommandoShotFx) -> int:
	var end_w := fx.global_position + fx.offset
	if not world.position_visible_to("ally", fx.global_position) and not world.position_visible_to("ally", end_w):
		return 0
	var p0: Vector2 = fb.surface(stage, fx.global_position, 1.3)
	var p1: Vector2 = fb.surface(stage, end_w, 1.3)
	var sc: float = fb.pixel_scale(stage, fx.global_position)
	var t := clampf(fx.age / maxf(0.01, fx.lifetime), 0.0, 1.0)
	var fade := 1.0 - t
	if fx.style == CommandoShotFx.LASER:
		var pink := Color(1.0, 0.1, 0.6, fade)
		var cyan := Color(0.22, 1.0, 0.98, fade)
		if not fx.burst:
			var span := p1 - p0
			if span.length_squared() > 1.0:
				var rim := span.normalized().orthogonal() * ((1.6 + 1.4 * t) * sc)
				canvas.draw_line(p0, p1, Color(0.85, 0.06, 0.66, 0.35 * fade), (7.5 * fade + 1.0) * sc, true)
				canvas.draw_line(p0 + rim, p1 + rim * 0.2, pink, 2.0 * sc, true)
				canvas.draw_line(p0 - rim, p1, cyan, 2.0 * sc, true)
				canvas.draw_line(p0, p1, Color(1.0, 1.0, 1.0, fade), 1.1 * sc, true)
				canvas.draw_circle(p0, 3.5 * fade * sc, cyan)
		else:
			for i in 6:
				var axis := Vector2.from_angle(0.32 + float(i) * TAU / 6.0)
				var radius := (11.0 if i % 2 else 17.0) * (0.45 + t) * sc
				canvas.draw_line(p0 + axis * (radius * t), p0 + axis * radius, pink if i % 2 else cyan, (1.7 * fade + 0.4) * sc, true)
			canvas.draw_circle(p0, 4.2 * fade * sc, Color(1.0, 0.94, 1.0, fade))
		return 1
	if fx.burst:
		for i in 8:
			var drift := Vector2.from_angle(float(i) * TAU / 8.0 + 0.23) * (3.0 + t * (9.0 + float(i % 3) * 4.0)) * sc
			var c := p0 + drift + Vector2.UP * (8.0 * t * t * sc)
			var sz := (1.6 + float(i % 3) * 0.85) * sc
			canvas.draw_circle(c, sz, Color(0.29, 0.93, 0.89, 0.24 * fade))
			canvas.draw_arc(c, sz, 0.0, TAU, 12, Color(0.43, 1.0, 0.96, 0.9 * fade), 1.1, true)
	else:
		var span := p1 - p0
		var side := span.normalized().orthogonal() if span.length_squared() > 1.0 else Vector2.UP
		var count := clampi(ceili(span.length() / maxf(4.0, 13.0 * sc)), 4, 16)
		for i in count:
			var step := clampf((float(i) + 0.5) / float(count) + t * 0.60 - 0.11, 0.0, 1.0)
			if step <= 0.0 or step >= 1.0:
				continue
			var wave := sin(float(i) * 2.4 + t * 4.0) * minf(4.5 * sc, span.length() * 0.05)
			var c := p0 + span * step + side * wave + Vector2.UP * (t * t * 5.0 * sc)
			var sz := (1.65 + fposmod(float(i) * 1.31, 2.6)) * sc
			canvas.draw_circle(c, sz, Color(0.29, 0.93, 0.89, 0.24 * fade))
			canvas.draw_arc(c, sz, 0.0, TAU, 12, Color(0.43, 1.0, 0.96, 0.9 * fade), 1.1, true)
	return 1

static func _draw_weapon_look(fb, stage, canvas: Control, world, fx: WeaponLook) -> int:
	if not world.position_visible_to("ally", fx.global_position):
		return 0
	var sp: Vector2 = fb.surface(stage, fx.global_position, 1.1)
	var sc: float = fb.pixel_scale(stage, fx.global_position)
	if fx.style == "love_peace":
		var t := clampf(fx.age / WeaponLook.LOVE_INTRO_SECONDS, 0.0, 1.0)
		var alpha := 1.0 - smoothstep(0.68, 1.0, t)
		var tex: Texture2D = WeaponLook.BIG_HEART
		var sz := tex.get_size() * (0.45 + 0.55 * t) * sc
		canvas.draw_texture_rect(tex, Rect2(sp - sz * 0.5, sz), false, Color(1.0, 1.0, 1.0, alpha))
		return 1
	var t := clampf(fx.age / 0.32, 0.0, 1.0)
	var fade := 1.0 - smoothstep(0.62, 1.0, t)
	var blast := fx.style == "pixel_blast"
	var tex: Texture2D = WeaponLook.BLAST if blast else WeaponLook.POINTER
	var sz := tex.get_size() * lerpf(0.43, 0.73, smoothstep(0.0, 0.42, t)) * sc
	canvas.draw_texture_rect(tex, Rect2(sp - sz * 0.5, sz), false, Color(1.0, 1.0, 1.0, fade))
	return 1

static func _draw_blue_arc(fb, stage, canvas: Control, world, fx: BlueArcFx) -> int:
	if fx.age < 0.0 or not world.position_visible_to("ally", fx.global_position):
		return 0
	var sp: Vector2 = fb.surface(stage, fx.global_position, 1.2)
	var sc: float = fb.pixel_scale(stage, fx.global_position)
	var item: RID = fb._glow_layer(canvas, Ra2Fx.additive_material())
	if fx.muzzle:
		var t := clampf(fx.age / BlueArcFx.FLAME_SECONDS, 0.0, 1.0)
		var flare := 1.0 - smoothstep(0.23, 0.94, t)
		if flare > 0.0:
			var sz := Vector2(80.0, 55.0) * sc * (0.7 + 0.4 * flare)
			RenderingServer.canvas_item_add_texture_rect(item, Rect2(sp - sz * 0.5, sz), BlueArcFx.FLARE.get_rid(), false, Color(BlueArcFx.BLUE, 0.88 * flare))
		return 1
	var it := clampf(fx.age / BlueArcFx.IMPACT_LIFE, 0.0, 1.0)
	if it < 1.0:
		var alpha := 1.0 - smoothstep(0.35, 1.0, it)
		var sz := Vector2.ONE * (lerpf(28.0, 88.0, it) * sc)
		RenderingServer.canvas_item_add_texture_rect(item, Rect2(sp - sz * 0.5, sz), BlueArcFx.FLARE.get_rid(), false, Color(BlueArcFx.CYAN, alpha))
		fb.draw_ring(stage, canvas, fx.global_position, BlueArcFx.GROUND_RADIUS * (0.25 + 0.75 * it), Color(BlueArcFx.BLUE, alpha * 0.75))
		return 1
	return 0

static func _draw_yr_signature(fb, stage, canvas: Control, world, fx: YrSignatureFx) -> int:
	if not world.position_visible_to("ally", fx.global_position):
		return 0
	var sp: Vector2 = fb.surface(stage, fx.global_position, 1.1)
	var sc: float = fb.pixel_scale(stage, fx.global_position)
	var t := clampf(float(fx.get("age")) / 0.55, 0.0, 1.0)
	var fade := 1.0 - t
	var col := YrSignatureFx.GOLD if str(fx.get("style")) == "molten_gold" else YrSignatureFx.EMBER
	var item: RID = fb._glow_layer(canvas, Ra2Fx.additive_material())
	var sz := Vector2.ONE * (lerpf(20.0, 56.0, t) * sc)
	RenderingServer.canvas_item_add_texture_rect(item, Rect2(sp - sz * 0.5, sz), YrSignatureFx.GLOW.get_rid(), false, Color(col, fade))
	return 1

static func _draw_quiet_sonar(fb, stage, canvas: Control, world, fx: QuietSonar) -> int:
	if not world.position_visible_to("ally", fx.global_position):
		return 0
	var dur := QuietSonar.LAUNCH_SECONDS if fx.launch else QuietSonar.IMPACT_SECONDS
	var t := clampf(float(fx.get("age")) / maxf(0.05, dur), 0.0, 1.0)
	var fade := 1.0 - t
	var r := lerpf(10.0, 68.0 if fx.launch else 110.0, t)
	fb.draw_ring(stage, canvas, fx.global_position, r, Color(QuietSonar.AQUA, fade * 0.85))
	fb.draw_ring(stage, canvas, fx.global_position, r * 0.62, Color(QuietSonar.VIOLET, fade * 0.6))
	return 1

static func _draw_unit_emp(fb, stage, canvas: Control, u: Unit, now_sec: float) -> int:
	var vis_pos: Vector2 = stage.actor_visual_position(u)
	var sp: Vector2 = fb.surface(stage, vis_pos, 7.2 if u.is_air else 1.5)
	var sc: float = fb.pixel_scale(stage, vis_pos)
	var r := maxf(10.0, u.radius * 0.9) * sc
	var step := floorf(now_sec * 12.0) + float(u.get_instance_id() % 17)
	for i in 3:
		var a0 := fmod(step * 1.37 + float(i) * (TAU / 3.0), TAU)
		var a1 := a0 + 1.45
		var p0 := sp + Vector2(cos(a0) * r, sin(a0) * r * 0.65)
		var p2 := sp + Vector2(cos(a1) * r, sin(a1) * r * 0.65)
		var pm := p0.lerp(p2, 0.5) + Vector2(sin(step * 2.1 + i) * 5.0, cos(step * 1.9 + i) * 5.0) * sc
		canvas.draw_polyline(PackedVector2Array([p0, pm, p2]), Color(0.55, 0.88, 1.0, 0.88), 2.0, true)
		canvas.draw_polyline(PackedVector2Array([p0, pm, p2]), Color(0.95, 0.99, 1.0, 0.92), 1.0, true)
	return 1

static func _draw_unit_smoke(fb, stage, canvas: Control, u: Unit, now_sec: float) -> int:
	var vis_pos: Vector2 = stage.actor_visual_position(u)
	var sp: Vector2 = fb.surface(stage, vis_pos, 7.2 if u.is_air else 1.5)
	var sc: float = fb.pixel_scale(stage, vis_pos)
	var hp_frac := clampf(u.hp / maxf(1.0, u.max_hp), 0.0, 1.0)
	var puff_count := 3 if hp_frac < 0.22 else 2
	var seed := float(u.get_instance_id() % 97) * 0.13
	for i in puff_count:
		var t := fmod(now_sec * 1.15 + seed + float(i) / float(puff_count), 1.0)
		var rise := Vector2(sin((now_sec + float(i) * 1.7 + seed) * 2.2) * 4.5, -(6.0 + t * 24.0)) * sc
		var rad := (3.5 + t * 6.5) * sc
		var alpha := (1.0 - t) * (0.48 if hp_frac < 0.22 else 0.34)
		canvas.draw_circle(sp + rise, rad, Color(0.18, 0.18, 0.20, alpha))
	return 1

static func _draw_tactical_ranges(fb, stage, canvas: Control, world) -> int:
	var drawn := 0
	var ranges := AttackRangePreview.ranges(world)
	for entry: Dictionary in ranges:
		var col: Color = AttackRangePreview.DEPLOY if entry.get("deploy_preview", false) else (AttackRangePreview.READY if entry.get("active", true) else AttackRangePreview.INACTIVE)
		if ranges.size() > 1:
			col.a *= 0.65
		fb.draw_ring(stage, canvas, entry.center, float(entry.radius), col)
		var min_r := float(entry.get("minimum", 0.0))
		if min_r > 1.0:
			fb.draw_ring(stage, canvas, entry.center, min_r, AttackRangePreview.BLIND)
		drawn += 1
	var slot: int = world.cast_slot if world.cast_slot >= 0 else world.hover_ability
	if slot >= 0 and not world.selected_units.is_empty():
		var leader = world.selected_units[0]
		if is_instance_valid(leader) and leader is Unit and not leader._dead:
			var ab: Ability = leader.ability_at(slot)
			if ab != null and not Cnc4GdiAbilities.handles_id(ab.id):
				var cr := float(ab.cast_range)
				if cr > 0.0:
					fb.draw_ring(stage, canvas, stage.actor_visual_position(leader), cr, Color(0.35, 0.88, 1.0, 0.72))
					drawn += 1
				var aoe := float(ab.aoe_radius)
				if world.cast_slot >= 0 and aoe > 0.0:
					var mp: Vector2 = stage.screen_to_world_2d(stage._last_mouse_screen)
					if mp.is_finite():
						fb.draw_ring(stage, canvas, mp, aoe, Color(1.0, 0.72, 0.28, 0.82))
						drawn += 1
	return drawn

static func _draw_air_shadow(fb, stage, canvas: Control, pos_2d: Vector2, radius: float, extra_y: float) -> int:
	var gsp: Vector2 = fb.surface(stage, pos_2d, 0.14)
	if gsp.x < -100.0:
		return 0
	var sc: float = fb.pixel_scale(stage, pos_2d)
	var shrink := clampf(1.0 - extra_y * 0.035, 0.48, 0.95)
	var rx := maxf(4.0, radius * 0.95 * shrink * sc)
	var ry := rx * 0.56
	var pts := PackedVector2Array()
	pts.resize(16)
	for i in 16:
		var a := TAU * float(i) / 16.0
		pts[i] = gsp + Vector2(cos(a) * rx, sin(a) * ry)
	canvas.draw_colored_polygon(pts, Color(0.0, 0.0, 0.0, 0.30 * shrink))
	return 1

static func _draw_parachute(fb, stage, canvas: Control, u: Unit, vis_pos: Vector2, extra_y: float) -> int:
	var spec := AmericanParadrop.profile()
	var art := RA2Art.art(spec.chute)
	var tex: Texture2D = art.get("detail_tex") if art.get("detail_tex") != null else art.get("tex")
	if tex == null:
		return 0
	var frame := int(float(u.special.get("para_age", 0.0)) * float(spec.fps))
	var loop_end := int(spec.loop_end)
	var loop_start := int(spec.loop_start)
	if frame > loop_end and loop_end >= loop_start:
		frame = loop_start + posmod(frame - loop_start, loop_end - loop_start + 1)
	var fsz := RA2Art.frame_size(art)
	var sc: float = fb.pixel_scale(stage, vis_pos) * 1.08
	var sp: Vector2 = fb.surface(stage, vis_pos, extra_y + maxf(1.0, u.radius / maxf(0.01, float(stage.world_px_per_3d))))
	var src := RA2Art.src_rect(art, frame)
	var dsc := float(art.get("detail_scale", 2.0 if art.get("detail_tex") != null else 1.0))
	if dsc != 1.0:
		src = Rect2(src.position * dsc, src.size * dsc)
	var dst_sz := fsz * sc
	canvas.draw_texture_rect_region(tex, Rect2(sp - Vector2(dst_sz.x * 0.5, dst_sz.y * 0.85), dst_sz), src)
	return 1

static func _draw_squid_grip(fb, stage, canvas: Control, u: Unit, vis_pos: Vector2) -> int:
	var squid = u.special.get("squid")
	if not AlliedAbilities.alive(squid):
		return 0
	var art := RA2Art.fx(SovietSpecials.grip_image(u, squid))
	var tex: Texture2D = art.get("tex")
	if tex == null:
		return 0
	var frame := SovietSpecials.grip_frame(float(u.special.get("grip_age", 0.0)), art)
	var sc: float = fb.pixel_scale(stage, vis_pos) * 1.08
	var sp: Vector2 = fb.surface(stage, vis_pos, 1.0)
	var sz: Vector2 = art.cell * sc
	canvas.draw_texture_rect_region(tex, Rect2(sp - sz * 0.5, sz), RA2Art.fx_rect(art, frame))
	return 1

static func _draw_boris_laser(fb, stage, canvas: Control, b: Building) -> int:
	var spotter = SovietSpecials.visible_designator(b)
	if spotter == null:
		return 0
	var p0: Vector2 = fb.surface(stage, stage.actor_visual_position(spotter), 1.4)
	var p1: Vector2 = fb.surface(stage, b.global_position, 2.6)
	canvas.draw_line(p0, p1, Color(spotter._col.r, spotter._col.g, spotter._col.b, 0.35), 4.0, true)
	canvas.draw_line(p0, p1, spotter._col, 1.6, true)
	return 1

static func _draw_actor_bomb(fb, stage, canvas: Control, actor, is_building: bool) -> int:
	var left := 0.0
	var is_ivan: bool = actor.special.has("ivan_bomb")
	if is_ivan:
		left = float(actor.special.ivan_bomb.left)
	else:
		left = float(actor.special.get("c4_left", 0.0))
	if left <= 0.0:
		return 0
	var pos_2d: Vector2 = actor.global_position if is_building else stage.actor_visual_position(actor)
	var sp: Vector2 = fb.surface(stage, pos_2d, 2.8 if is_building else (stage._unit_extra_y(actor) + 1.8))
	var sc: float = fb.pixel_scale(stage, pos_2d)
	var label_at := sp + Vector2(6.0, 5.0)
	if is_ivan:
		var art := RA2Art.fx("BOMBCURS")
		if not art.is_empty() and art.get("tex") != null:
			var sz: Vector2 = art.cell * sc
			canvas.draw_texture_rect_region(art.tex, Rect2(sp - sz * 0.5, sz), RA2Art.fx_rect(art, SovietSpecials.bomb_frame(left, art.count)))
			label_at.x += sz.x * 0.5
	var seconds := ceili(left)
	var label := "%d秒" % seconds
	var color := Color.TOMATO if seconds <= 5 else Color.GOLD
	if is_building or not is_ivan:
		canvas.draw_string_outline(ThemeDB.fallback_font, label_at, label, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, 4, Color.BLACK)
		canvas.draw_string(ThemeDB.fallback_font, label_at, label, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, color)
	return 1

static func _draw_soviet_nukes(fb, stage, canvas: Control, world) -> int:
	var art := RA2Art.fx("SILO_MISSILES")
	var tex: Texture2D = art.get("tex")
	if tex == null:
		return 0
	var px_per_3d := maxf(0.01, float(stage.world_px_per_3d))
	var drawn := 0
	for launch in world.allied_state.get("soviet_nukes", []):
		var pose: Dictionary = SovietSpecials.missile_pose(launch)
		if not bool(pose.get("show", false)) or not world.position_visible_to("ally", pose.point):
			continue
		var rising: bool = str(pose.image) == "NKMSLUP"
		var frame := 0 if rising else 2
		var house: Color = launch.get("house", HouseColor.color_for_side(str(launch.side), "#ff5b4a"))
		var lift_3d := maxf(0.0, float(pose.lift)) / px_per_3d
		var sp: Vector2 = fb.surface(stage, pose.point, lift_3d)
		var sc: float = fb.pixel_scale(stage, pose.point) * 1.10
		var sz: Vector2 = art.cell * sc
		var rect := Rect2(sp - Vector2(sz.x * 0.5, sz.y), sz)
		canvas.draw_texture_rect_region(tex, rect, RA2Art.fx_rect(art, frame))
		canvas.draw_texture_rect_region(tex, rect, RA2Art.fx_rect(art, frame + 1), house)
		drawn += 1
	return drawn

static func _draw_mind_control_link(fb, stage, canvas: Control, world, target, beacons: Dictionary, clock_ms: int) -> int:
	var source = YuriSupport.visible_control_source(world, target, beacons)
	if source == null:
		return 0
	var from_2d: Vector2 = source.global_position if source is Building else stage.actor_visual_position(source)
	var to_2d: Vector2 = target.global_position if target is Building else stage.actor_visual_position(target)
	var from_y: float = 3.2 if source is Building else (stage._unit_extra_y(source) + 1.8)
	var to_y: float = 2.8 if target is Building else (stage._unit_extra_y(target) + 1.6)
	var p0_3d: Vector3 = stage.world_2d_to_3d(from_2d, stage._actor_uses_water_surface(source), from_y)
	var p1_3d: Vector3 = stage.world_2d_to_3d(to_2d, stage._actor_uses_water_surface(target), to_y)
	var arch_h := (MindLink.ARCH_LEPTONS * MindLink.HEIGHT) / maxf(0.01, float(stage.world_px_per_3d))
	var pts := PackedVector2Array()
	pts.resize(MindLink.SEGMENTS + 1)
	for i in range(MindLink.SEGMENTS + 1):
		var t := float(i) / float(MindLink.SEGMENTS)
		var centered := 2.0 * t - 1.0
		var p3 := p0_3d.lerp(p1_3d, t) + Vector3(0.0, arch_h * (1.0 - centered * centered), 0.0)
		pts[i] = stage.world_3d_to_screen(p3)
	var colors := MindLink.link_colors(source._col, clock_ms)
	if colors.size() >= pts.size():
		canvas.draw_polyline_colors(pts, colors.slice(0, pts.size()), 2.0, true)
	else:
		canvas.draw_polyline(pts, source._col, 2.0, true)
	return 1

static func _draw_psychic_sensor_orders(fb, stage, canvas: Control, world, now_sec: float) -> int:
	var pulse := 0.5 + 0.5 * sin(now_sec * 4.0)
	var drawn := 0
	for sensor in world.get_tree().get_nodes_in_group(&"psychic_sensors"):
		if not is_instance_valid(sensor) or not world.is_ancestor_of(sensor) or not BattleRequest.friendly(sensor.side, "ally") or not sensor.is_operational():
			continue
		fb.draw_ring(stage, canvas, sensor.global_position, 52.0 + pulse * 14.0, Color(0.88, 0.45, 0.96, 0.30 + 0.18 * pulse))
		drawn += 1
		for unit in world.neighborhood.nearby(sensor.global_position, YuriSupport.SENSOR_RANGE):
			if not (unit is Unit) or not world.actor_alive(unit) or BattleRequest.friendly(unit.side, "ally") or not YuriSupport.senses(sensor, unit.global_position):
				continue
			if unit.embarked_in != null or not world.actor_visible_to("ally", unit):
				continue
			var u_pos: Vector2 = stage.actor_visual_position(unit)
			var target = unit.attack_target
			if world.actor_alive(target) and BattleRequest.friendly(target.side, "ally"):
				var seg: Dictionary = fb.project_segment(stage, stage.world_2d_to_3d(u_pos, true, 0.5), stage.world_2d_to_3d(target.global_position, true, 0.5))
				if not seg.is_empty():
					canvas.draw_line(seg.a, seg.b, Color(0.96, 0.34, 0.94, 0.78), 1.8, true)
					drawn += 1
			elif unit.has_move_order and unit.move_target.is_finite() and unit.global_position.distance_squared_to(unit.move_target) > 400.0:
				var seg_m: Dictionary = fb.project_segment(stage, stage.world_2d_to_3d(u_pos, true, 0.5), stage.world_2d_to_3d(unit.move_target, true, 0.5))
				if not seg_m.is_empty():
					canvas.draw_line(seg_m.a, seg_m.b, Color(0.84, 0.52, 0.95, 0.45), 1.2, true)
					drawn += 1
	return drawn
