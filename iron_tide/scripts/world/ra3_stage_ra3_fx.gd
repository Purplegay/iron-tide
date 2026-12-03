extends RefCounted
## Unified 3D-stage projected renderer for all RA3 unit attack & ability VFX:
## - R3MIRAGE: Ra3WeaponFx (Prism beams + hit flash/fire) & Ra3MirageFx (Cloak field)
## - R3TESLA & R3APOC: ra3_tank_beam (Tesla lightning & Magnetic Harpoon), ra3_tank_muzzle, ra3_tank_fx, ra3_apocalypse_grind
## - R3REAPER: ra3_reaper_round (3D rocket/grenade SubViewport), ra3_reaper_particles
## - R3FUTURE: ra3_neutron_projectile (3D bolt), ra3_future_particles / ra3_expansion_fx (neutron field), ra3_future_beam (Riot Beams)
## - R3HARBINGER: ra3_expansion_fx (proton shell), ra3_gunship_impact (3D blast), ra3_gunship_tracer, ra3_gunship_bullet_hit, ra3_crash_fx
## - R3S_* (Soviet T1): ra3_soviet_feedback (Molotov fire, Magnetic Mine, Stingray Tesla surge, Bear roar)

const TankBeam = preload("res://scripts/units/ra3_tank_beam.gd")
const TankMuzzle = preload("res://scripts/units/ra3_tank_muzzle.gd")
const CrashFx = preload("res://scripts/units/ra3_crash_fx.gd")
const ApocGrind = preload("res://scripts/units/ra3_apocalypse_grind.gd")
const FutureBeam = preload("res://scripts/units/ra3_future_beam.gd")
const GunshipImpact = preload("res://scripts/units/ra3_gunship_impact.gd")
const GunshipTracer = preload("res://scripts/units/ra3_gunship_tracer.gd")
const GunshipBulletHit = preload("res://scripts/units/ra3_gunship_bullet_hit.gd")
const SovietFeedback = preload("res://scripts/units/ra3_soviet_feedback.gd")
const ProtocolFx = preload("res://scripts/units/ra3_protocol_fx.gd")
const YurikoPowerFx = preload("res://scripts/units/yuriko_power_fx.gd")
const ReaperDecal = preload("res://scripts/units/ra3_reaper_decal.gd")
const ReaperHeat = preload("res://scripts/units/ra3_reaper_heat.gd")

static func draw(fb, stage, canvas: Control, world) -> int:
	var count := 0
	if not is_instance_valid(world):
		return 0
	# 1. RA3 projectiles carrying native 3D SubViewport visuals (FutureTank, Harbinger, Reaper)
	var proot = world.projectiles_root
	if is_instance_valid(proot):
		for pr in proot.get_children():
			if not is_instance_valid(pr) or not (pr is Projectile) or pr.is_queued_for_deletion() or not pr.visible:
				continue
			if not world.position_visible_to("ally", pr.global_position):
				continue
			count += _draw_projectile_subviewports(fb, stage, canvas, pr)
	# 2. Battle-root RA3 FX groups (FutureTank Riot Beams, Gunship Impacts/Tracers/BulletHits, Crash FX)
	var tree: SceneTree = world.get_tree()
	if tree != null:
		for n in tree.get_nodes_in_group(&"ra3_future_beams"):
			if is_instance_valid(n) and not n.is_queued_for_deletion() and world.is_ancestor_of(n) and n is FutureBeam:
				count += _draw_future_beam(fb, stage, canvas, n)
		for n in tree.get_nodes_in_group(&"ra3_gunship_impacts"):
			if is_instance_valid(n) and not n.is_queued_for_deletion() and world.is_ancestor_of(n) and n is GunshipImpact:
				count += _draw_gunship_impact(fb, stage, canvas, world, n)
		for n in tree.get_nodes_in_group(&"ra3_gunship_tracers"):
			if is_instance_valid(n) and not n.is_queued_for_deletion() and world.is_ancestor_of(n) and n is GunshipTracer:
				count += _draw_gunship_tracer(fb, stage, canvas, world, n)
		for n in tree.get_nodes_in_group(&"ra3_gunship_bullet_hits"):
			if is_instance_valid(n) and not n.is_queued_for_deletion() and world.is_ancestor_of(n) and n is GunshipBulletHit:
				count += _draw_gunship_bullet_hit(fb, stage, canvas, world, n)
		for n in tree.get_nodes_in_group(&"ra3_crash_fx"):
			if is_instance_valid(n) and not n.is_queued_for_deletion() and world.is_ancestor_of(n) and n is CrashFx:
				count += _draw_crash_particles(fb, stage, canvas, world, n)
		for n in tree.get_nodes_in_group(&"reaper_particles"):
			if is_instance_valid(n) and not n.is_queued_for_deletion() and world.is_ancestor_of(n) and n is ReaperDecal:
				count += _draw_reaper_decal(fb, stage, canvas, world, n)
		for n in tree.get_nodes_in_group(&"ra3_wrecks"):
			if is_instance_valid(n) and not n.is_queued_for_deletion() and world.is_ancestor_of(n) and n is Ra3Wreck:
				# Building collapses live under world.effects_root (drawn by ra3_stage_feedback.draw_fx);
				# unit wrecks live directly under world and must be projected here.
				if n.get_parent() != world.effects_root and n.visible and n.viewport != null and world.position_visible_to("ally", n.global_position):
					var wsc: float = fb.pixel_scale(stage, n.global_position)
					var wsp: Vector2 = fb.surface(stage, n.global_position, 0.2) + (n.rect.position + n.falling_offset) * wsc
					canvas.draw_texture_rect(n.viewport.get_texture(), Rect2(wsp, n.rect.size * wsc), false, Color(1, 1, 1, n.opacity()))
					count += 1
	# 3. Mirage Tank cloak/disguise field & damage smoke/fire overlays attached to live RA3 units
	for u in world.units:
		if not is_instance_valid(u) or u._dead or u.embarked_in != null:
			continue
		if u._ra3_model == null:
			continue
		if not world.actor_visible_to("ally", u):
			continue
		if u.unit_id == Ra3Mirage.ID:
			var mfx := u.get_node_or_null("Ra3MirageFx") as Ra3MirageFx
			if mfx != null and mfx.visible and mfx.viewport != null:
				var sc: float = fb.pixel_scale(stage, u.global_position)
				var sp: Vector2 = fb.surface(stage, u.global_position, 0.4)
				var half_sz := 220.0 * Ra3Mirage.WORLD_SCALE * sc
				var dst := Rect2(sp - Vector2.ONE * half_sz, Vector2.ONE * (half_sz * 2.0))
				var item: RID = fb._glow_layer(canvas, mfx.material) if mfx.material != null else canvas.get_canvas_item()
				RenderingServer.canvas_item_add_texture_rect(item, dst, mfx.viewport.get_texture().get_rid(), false, Color.WHITE)
				count += 1
			if is_instance_valid(u._ra3_model.damage_visual):
				count += _draw_mirage_damage(fb, stage, canvas, u, u._ra3_model.damage_visual)
		elif "damage_state" in u._ra3_model and is_instance_valid(u._ra3_model.damage_state):
			count += _draw_expansion_damage(fb, stage, canvas, u, u._ra3_model.damage_state)
	return count

static func draw_effect_node(fb, stage, canvas: Control, world, fx: Node2D) -> int:
	if fx is Ra3WeaponFx:
		return _draw_mirage_prism(fb, stage, canvas, world, fx)
	if fx is TankBeam:
		return _draw_tank_beam(fb, stage, canvas, world, fx)
	if fx is TankMuzzle:
		return _draw_tank_muzzle(fb, stage, canvas, world, fx)
	if fx is GunshipImpact:
		return _draw_gunship_impact(fb, stage, canvas, world, fx)
	if fx is YurikoPowerFx and fx.marker:
		return _draw_yuriko_marker(fb, stage, canvas, world, fx)
	if fx is CrashFx:
		return _draw_crash_particles(fb, stage, canvas, world, fx)
	if fx is ApocGrind:
		return _draw_apoc_grind(fb, stage, canvas, world, fx)
	if fx is SovietFeedback:
		return _draw_soviet_feedback(fb, stage, canvas, world, fx)
	if fx is ProtocolFx:
		return _draw_protocol_fx(fb, stage, canvas, world, fx)
	if fx is Ra3SovietWeaponFx.Ra3SovietStreamFx:
		return _draw_soviet_stream(fb, stage, canvas, world, fx)
	if fx is ReaperHeat:
		return _draw_reaper_heat(fb, stage, canvas, world, fx)
	return 0

static func _draw_projectile_subviewports(fb, stage, canvas: Control, pr: Projectile) -> int:
	var drawn := 0
	var sc: float = fb.pixel_scale(stage, pr.global_position)
	# Reaper 3D rocket / grenade SubViewport
	var reaper_vis = pr.get_node_or_null("ReaperRound")
	if reaper_vis != null and reaper_vis.viewport != null:
		var lift_3d := 1.4 + maxf(0.0, float(pr.splinters.get("reaper_height", 0.0)) / maxf(0.01, float(stage.world_px_per_3d)))
		var sp: Vector2 = fb.surface(stage, pr.global_position, lift_3d)
		var sz := float(reaper_vis.SIZE) * sc
		canvas.draw_texture_rect(reaper_vis.viewport.get_texture(), Rect2(sp - Vector2.ONE * (sz * 0.5), Vector2.ONE * sz), false)
		drawn += 1
	# FutureTank neutron flight 3D SubViewport
	var flight_vis = pr.get_node_or_null("NativeFlightFx")
	if flight_vis != null and flight_vis.visible and flight_vis.viewport != null:
		var flift := 1.8 + maxf(0.0, float(pr.splinters.get("flight_height", 0.0)) / maxf(0.01, float(stage.world_px_per_3d)))
		var sp_f: Vector2 = fb.surface(stage, pr.global_position, flift)
		var sz_f := float(flight_vis.draw_size) * sc
		var item_f: RID = fb._glow_layer(canvas, flight_vis.material) if flight_vis.material != null else canvas.get_canvas_item()
		RenderingServer.canvas_item_add_texture_rect(item_f, Rect2(sp_f - Vector2.ONE * (sz_f * 0.5), Vector2.ONE * sz_f), flight_vis.viewport.get_texture().get_rid(), false, Color.WHITE)
		drawn += 1
	# FutureTank neutron impact node / Harbinger proton collider shell 3D SubViewport
	var native_vis = pr.get_node_or_null("NativeFx")
	if native_vis != null and native_vis.visible and native_vis.viewport != null:
		var is_shell := str(pr.splinters.get("ra3_expansion", "")) == "shell"
		var nlift := 1.2
		if is_shell:
			nlift = 1.6 + maxf(0.0, float(pr.splinters.get("shell_height", 0.0)) / maxf(0.01, float(stage.world_px_per_3d)))
		var anchor_2d: Vector2 = pr.global_position if is_shell else pr.target_point
		var sp_n: Vector2 = fb.surface(stage, anchor_2d, nlift)
		var sz_n := float(native_vis.draw_size if "draw_size" in native_vis else native_vis.size) * sc
		var item_n: RID = fb._glow_layer(canvas, native_vis.material) if native_vis.material != null else canvas.get_canvas_item()
		RenderingServer.canvas_item_add_texture_rect(item_n, Rect2(sp_n - Vector2.ONE * (sz_n * 0.5), Vector2.ONE * sz_n), native_vis.viewport.get_texture().get_rid(), false, Color.WHITE)
		drawn += 1
	return drawn

static func _actor_muzzle_screen(fb, stage, actor_ref: WeakRef, bone_name: String, fallback_2d: Vector2, fallback_lift := 1.8) -> Vector2:
	var actor = actor_ref.get_ref() if actor_ref != null else null
	if is_instance_valid(actor):
		var pose: Transform3D = stage.actor_muzzle_pose_3d(actor.get_instance_id(), bone_name, -1)
		if pose != Transform3D.IDENTITY:
			return stage.world_3d_to_screen(pose.origin)
	return fb.surface(stage, fallback_2d, fallback_lift)

static func _draw_mirage_prism(fb, stage, canvas: Control, world, fx: Ra3WeaponFx) -> int:
	if not world.position_visible_to("ally", fx.origin_ground) and not world.position_visible_to("ally", fx.target_ground):
		return 0
	var p0: Vector2
	if fx.scatter:
		p0 = fb.surface(stage, fx.origin_ground, 1.5)
	else:
		p0 = _actor_muzzle_screen(fb, stage, fx.source_ref, "FX_WEAPON_01", fx.origin_ground, 1.8)
	var p1: Vector2 = fb.surface(stage, fx.target_ground, 1.4)
	var mid := fx.origin_ground.lerp(fx.target_ground, 0.5)
	var sc: float = fb.pixel_scale(stage, mid)
	var drawn := 0
	if fx.beam_opacity() > 0.0 and fx.beam_material != null:
		var span := p1 - p0
		if span.length_squared() > 1.0:
			var normal := span.normalized().orthogonal() * maxf(2.0, fx.beam_width() * 0.5 * sc)
			var pts := PackedVector2Array([p0 + normal, p0 - normal, p1 - normal, p1 + normal])
			var uvs := PackedVector2Array([Vector2(0, 1), Vector2(1, 1), Vector2(1, 0), Vector2(0, 0)])
			var cols := PackedColorArray([Color.WHITE, Color.WHITE, Color.WHITE, Color.WHITE])
			var bitem: RID = fb._transient_layer(canvas, fx.beam_material)
			RenderingServer.canvas_item_add_polygon(bitem, pts, cols, uvs, Ra3WeaponFx.BEAM.get_rid())
			drawn += 1
	var glow_item: RID = fb._glow_layer(canvas, preload("res://scripts/render/native_assets.gd").additive(Color.WHITE, 1.35))
	var tint: Color = Ra3WeaponFx.particle_color("AlliedPrismHitFlash", fx.age)
	var rad := (18.0 if fx.scatter else 32.0) * sc
	if tint != Color.BLACK:
		RenderingServer.canvas_item_add_texture_rect(glow_item, Rect2(p1 - Vector2.ONE * rad, Vector2.ONE * (rad * 2.0)), Ra3WeaponFx.FLASH.get_rid(), false, tint)
		drawn += 1
	if not fx.scatter:
		var mtint: Color = Ra3WeaponFx.particle_color("AlliedPrismFireFlash_Vet" if fx.elite else "AlliedPrismFireFlash", fx.age)
		if mtint != Color.BLACK:
			var mrad := 16.0 * sc
			RenderingServer.canvas_item_add_texture_rect(glow_item, Rect2(p0 - Vector2.ONE * mrad, Vector2.ONE * (mrad * 2.0)), Ra3WeaponFx.FLASH.get_rid(), false, mtint)
			drawn += 1
	var ftint: Color = Ra3WeaponFx.particle_color("AlliedPrismHitFIre", fx.age)
	if ftint != Color.BLACK:
		for i in 2:
			var center := p1 + Vector2((i * 2 - 1) * 6.0, -fx.age * 12.0) * sc
			var fsz := Vector2(28.0, 40.0) * sc
			RenderingServer.canvas_item_add_texture_rect(glow_item, Rect2(center - fsz * 0.5, fsz), Ra3WeaponFx.FIRE.get_rid(), false, Color(ftint, 0.65))
		drawn += 1
	return drawn

static func _draw_tank_beam(fb, stage, canvas: Control, world, fx: TankBeam) -> int:
	if not world.position_visible_to("ally", fx.global_position) and not world.position_visible_to("ally", fx.end_point):
		return 0
	var p0 := _actor_muzzle_screen(fb, stage, fx.source, fx.muzzle_name, fx.global_position, 1.9)
	var p1: Vector2 = fb.surface(stage, fx.end_point, 1.5)
	var span := p1 - p0
	var slen := span.length()
	if slen < 1.0:
		return 0
	var sc: float = fb.pixel_scale(stage, fx.global_position.lerp(fx.end_point, 0.5))
	var fwd := span / slen
	var perp := fwd.orthogonal()
	var drawn := 0
	for row: Dictionary in fx.layers:
		var line: Line2D = row.line
		if not is_instance_valid(line) or not line.visible:
			continue
		if fx.harpoon:
			var hw := maxf(2.0, line.width * 0.5 * sc)
			var pts := PackedVector2Array([p0 - perp * hw, p1 - perp * hw, p1 + perp * hw, p0 + perp * hw])
			var uvs := PackedVector2Array([Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)])
			var bcol := Color(1.0, 1.0, 1.0, clampf(line.modulate.a, 0.0, 1.0))
			var cols := PackedColorArray([bcol, bcol, bcol, bcol])
			var item: RID = fb._transient_layer(canvas, line.material) if line.material != null else canvas.get_canvas_item()
			var tex_rid := line.texture.get_rid() if line.texture != null else RID()
			RenderingServer.canvas_item_add_polygon(item, pts, cols, uvs, tex_rid)
			drawn += 1
		else:
			var src_pts: PackedVector2Array = line.points
			if src_pts.size() < 2:
				continue
			var src_end: Vector2 = src_pts[-1]
			var src_len := maxf(1.0, src_end.length())
			var src_fwd := src_end / src_len
			var src_perp := src_fwd.orthogonal()
			var mapped := PackedVector2Array()
			mapped.resize(src_pts.size())
			for i in src_pts.size():
				var sp := src_pts[i]
				var u := sp.dot(src_fwd) / src_len
				var v := sp.dot(src_perp) * sc
				mapped[i] = p0 + span * u + perp * v
			var col := line.default_color
			col.r = minf(col.r, 1.5); col.g = minf(col.g, 1.5); col.b = minf(col.b, 1.5); col.a = 1.0
			var w_px := maxf(1.6, line.width * 0.45 * sc)
			var item_l: RID = fb._glow_layer(canvas, line.material if line.material != null else Ra2Fx.additive_material())
			for i in range(mapped.size() - 1):
				var a := mapped[i]
				var b := mapped[i + 1]
				var seg := b - a
				if seg.length_squared() < 0.01:
					continue
				var nrm := seg.normalized().orthogonal() * (w_px * 0.5)
				var u0 := float(i) / float(mapped.size() - 1)
				var u1 := float(i + 1) / float(mapped.size() - 1)
				var qpts := PackedVector2Array([a - nrm, b - nrm, b + nrm, a + nrm])
				var quvs := PackedVector2Array([Vector2(u0, 0), Vector2(u1, 0), Vector2(u1, 1), Vector2(u0, 1)])
				var qcols := PackedColorArray([col, col, col, col])
				var trid := line.texture.get_rid() if line.texture != null else RID()
				RenderingServer.canvas_item_add_polygon(item_l, qpts, qcols, quvs, trid)
			drawn += 1
	if fx.leech_mode:
		var glow := TankBeam.leech_glow_texture()
		if glow != null:
			var gitem: RID = fb._glow_layer(canvas, preload("res://scripts/render/native_assets.gd").additive(Color.WHITE, 1.35))
			var fade := clampf((fx.custom_duration - fx.age) / minf(0.18, maxf(0.05, fx.custom_duration * 0.3)), 0.0, 1.0) if fx.custom_duration > 0.0 else 1.0
			var pulse := 1.0 + 0.22 * sin(fx.age * 18.0)
			# Sov_Leech_Glow02 target impact halo + emitter flare + 3 green energy siphon beads flowing target -> Hammer
			var r_end := 22.0 * pulse * sc
			RenderingServer.canvas_item_add_texture_rect(gitem, Rect2(p1 - Vector2.ONE * r_end, Vector2.ONE * (r_end * 2.0)), glow.get_rid(), false, Color(0.28, 1.0, 0.42, 0.92 * fade))
			var r_core := 12.0 * sc
			RenderingServer.canvas_item_add_texture_rect(gitem, Rect2(p1 - Vector2.ONE * r_core, Vector2.ONE * (r_core * 2.0)), glow.get_rid(), false, Color(0.75, 1.0, 0.80, 0.95 * fade))
			var r_start := 13.5 * (1.0 + 0.16 * cos(fx.age * 20.0)) * sc
			RenderingServer.canvas_item_add_texture_rect(gitem, Rect2(p0 - Vector2.ONE * r_start, Vector2.ONE * (r_start * 2.0)), glow.get_rid(), false, Color(0.42, 1.0, 0.52, 0.88 * fade))
			for i in 3:
				var u := 1.0 - fposmod(fx.age * 1.65 + float(i) / 3.0, 1.0)
				var bp := p0.lerp(p1, u)
				var orb := 8.5 * (0.65 + 0.5 * sin(u * PI)) * sc
				RenderingServer.canvas_item_add_texture_rect(gitem, Rect2(bp - Vector2.ONE * orb, Vector2.ONE * (orb * 2.0)), glow.get_rid(), false, Color(0.60, 1.0, 0.72, 0.88 * fade))
			drawn += 1
	return drawn

static func _draw_tank_muzzle(fb, stage, canvas: Control, world, fx: TankMuzzle) -> int:
	if fx.texture == null or not world.position_visible_to("ally", fx.global_position):
		return 0
	var p3: Vector3 = fx.anchor_pos_3d if fx.has_anchor_3d else stage.world_2d_to_3d(fx.global_position, true, 1.8)
	if stage._camera_3d != null and stage._camera_3d.is_position_behind(p3):
		return 0
	var origin: Vector2 = stage.world_3d_to_screen(p3)
	var sc: float = _point_pixel_scale(fb, stage, p3, fx.global_position)
	var dir_s: Vector2 = fb._project_dir_2d(stage, p3, Vector2.from_angle(fx.heading))
	if dir_s.length_squared() < 0.0001:
		return 0
	var fwd := dir_s.normalized()
	var side := fwd.orthogonal()
	var uv := PackedVector2Array([Vector2(0, 0), Vector2(0, 1), Vector2(1, 1), Vector2(1, 0)])
	var item: RID = fb._glow_layer(canvas, preload("res://scripts/render/native_assets.gd").additive(Color.WHITE, 1.35))
	var drawn := 0
	for f: Dictionary in fx.flashes:
		var t: float = fx.age - float(f.start)
		if t <= 0.0 or t >= float(f.life):
			continue
		var sz: Vector3 = f.size
		for axis in 3:
			sz[axis] = maxf(0.01, sz[axis] + f.rate[axis] * GunshipImpact.integral(t, f.damping[axis]))
		var col: Color = GunshipImpact.color_at(fx.data, t / float(f.life) * 100.0) * float(f.color_scale)
		col.a = GunshipImpact.alpha_at(fx.data, t / float(f.life) * 100.0)
		var start := origin - fwd * (7.5 * sc)
		var end := start + fwd * (sz.x * 1.5 * sc)
		for n in 2:
			var roll: float = float(f.roll) + PI * n * 0.5
			var span := (side * cos(roll) * sz.z + Vector2.UP * sin(roll) * sz.y * sqrt(0.75)) * (0.75 * sc)
			if absf(span.cross(end - start)) < 0.01:
				continue
			var pts := PackedVector2Array([start - span, start + span, end + span, end - span])
			RenderingServer.canvas_item_add_polygon(item, pts, PackedColorArray([col, col, col, col]), uv, fx.texture.get_rid())
		drawn += 1
	return drawn

static func _point_pixel_scale(fb, stage, p3: Vector3, fallback_2d: Vector2) -> float:
	if stage._camera_3d == null:
		return fb.pixel_scale(stage, fallback_2d)
	var s0: Vector2 = stage.world_3d_to_screen(p3)
	var s1: Vector2 = stage.world_3d_to_screen(p3 + stage._camera_3d.global_basis.x)
	if s0.x < -9000.0 or s1.x < -9000.0:
		return fb.pixel_scale(stage, fallback_2d)
	return s0.distance_to(s1) / maxf(0.01, float(stage.world_px_per_3d))

static func _draw_crash_particles(fb, stage, canvas: Control, world, fx: CrashFx) -> int:
	if fx.rows.is_empty() or not world.position_visible_to("ally", fx.global_position):
		return 0
	var origin_3d: Vector3
	if fx.anchor_follow and fx.anchor_actor_id != 0 and not fx.anchor_bone.is_empty():
		var pose: Transform3D = stage.actor_muzzle_pose_3d(fx.anchor_actor_id, fx.anchor_bone, -1)
		if pose != Transform3D.IDENTITY:
			origin_3d = pose.origin
			fx.anchor_pos_3d = pose.origin
			fx.has_anchor_3d = true
		elif fx.has_anchor_3d:
			origin_3d = fx.anchor_pos_3d
		else:
			origin_3d = stage.world_2d_to_3d(fx.global_position, true, 0.9)
	elif fx.has_anchor_3d:
		origin_3d = fx.anchor_pos_3d
	else:
		origin_3d = stage.world_2d_to_3d(fx.global_position, true, 0.9)
	var base: Vector2 = stage.world_3d_to_screen(origin_3d)
	var sc: float = _point_pixel_scale(fb, stage, origin_3d, fx.global_position)
	var sage_to_3d := 1.5 / maxf(0.01, float(stage.world_px_per_3d))
	var drawn := 0
	for row: Dictionary in fx.rows:
		if row.get("light", false):
			continue
		var sp: Sprite2D = row.get("sprite")
		if sp == null or not is_instance_valid(sp) or not sp.visible or sp.texture == null:
			continue
		if row.has("trail") and sp.self_modulate.a <= 0.01:
			var tline: Line2D = row.trail
			if is_instance_valid(tline) and tline.visible and tline.points.size() >= 2:
				var pa := base + tline.points[0] * sc
				var pb := base + tline.points[1] * sc
				var tspan := pb - pa
				if tspan.length_squared() > 0.25:
					var tnrm := tspan.normalized().orthogonal() * maxf(1.0, tline.width * 0.5 * sc)
					var titem: RID = fb._glow_layer(canvas, Ra2Fx.additive_material())
					var tcol := sp.modulate
					var trid := sp.texture.get_rid()
					RenderingServer.canvas_item_add_polygon(titem, PackedVector2Array([pa - tnrm, pb - tnrm, pb + tnrm, pa + tnrm]), PackedColorArray([tcol, tcol, tcol, tcol]), PackedVector2Array([Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)]), trid)
					drawn += 1
			continue
		var tex: Texture2D = sp.texture
		var w := float(tex.get_width()) * absf(sp.scale.x) * sc
		var h := float(tex.get_height()) * absf(sp.scale.y) * sc
		if w < 0.5 or h < 0.5:
			continue
		var pos: Vector2
		if fx.offsets_in_stage_3d:
			var t := maxf(0.0, fx.age - float(row.start))
			var p: Vector3 = row.origin + row.velocity * GunshipImpact.integral(t, row.drag) + row.drift * t
			var grav := float(row.get("gravity", 0.0))
			if grav != 0.0:
				p.y -= 0.5 * grav * t * t
			var p3: Vector3 = origin_3d + p * sage_to_3d
			if stage._camera_3d != null and stage._camera_3d.is_position_behind(p3):
				continue
			pos = stage.world_3d_to_screen(p3)
		else:
			if stage._camera_3d != null and stage._camera_3d.is_position_behind(origin_3d):
				continue
			pos = base + sp.position * sc
		var item: RID = fb._transient_layer(canvas, sp.material) if sp.material != null else canvas.get_canvas_item()
		var xf := Transform2D(sp.rotation, Vector2.ONE, 0.0, pos)
		RenderingServer.canvas_item_add_set_transform(item, xf)
		RenderingServer.canvas_item_add_texture_rect(item, Rect2(-w * 0.5, -h * 0.5, w, h), tex.get_rid(), false, sp.modulate)
		RenderingServer.canvas_item_add_set_transform(item, Transform2D.IDENTITY)
		drawn += 1
	return drawn

static func _draw_apoc_grind(fb, stage, canvas: Control, world, fx: ApocGrind) -> int:
	if not world.position_visible_to("ally", fx.global_position):
		return 0
	var sc: float = fb.pixel_scale(stage, fx.global_position)
	var center: Vector2 = fb.surface(stage, fx.global_position, 1.3)
	var frac := clampf(fx.age / maxf(1.0, fx.end_frame), 0.0, 1.0)
	var a := 1.0 - frac
	var spark_tex := Ra3SovietWeaponFx.tex("FXStreak")
	if spark_tex != null:
		var item: RID = fb._glow_layer(canvas, preload("res://scripts/render/native_assets.gd").additive(Color.WHITE, 1.4))
		var col := Color(1.0, 0.74, 0.30, a * 0.95)
		var uvs := PackedVector2Array([Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)])
		for i in 6:
			var ang := float(i) * (TAU / 6.0) + fx.age * 0.25
			var d := Vector2.from_angle(ang)
			var nrm := d.orthogonal() * (1.8 * sc)
			var p0 := center + d * (4.0 * sc)
			var p1 := center + d * ((14.0 + frac * 18.0) * sc)
			RenderingServer.canvas_item_add_polygon(item, PackedVector2Array([p0 - nrm, p1 - nrm, p1 + nrm, p0 + nrm]), PackedColorArray([col, col, col, col]), uvs, spark_tex.get_rid())
		return 1
	for i in 6:
		var ang := float(i) * (TAU / 6.0) + fx.age * 0.25
		var d := Vector2.from_angle(ang)
		canvas.draw_line(center + d * (4.0 * sc), center + d * ((14.0 + frac * 18.0) * sc), Color(1.0, 0.72, 0.28, a * 0.9), 2.0, true)
	return 1

static func _draw_soviet_stream(fb, stage, canvas: Control, world, fx: Ra3SovietWeaponFx.Ra3SovietStreamFx) -> int:
	if fx.stream_tex == null:
		return 0
	if not world.position_visible_to("ally", fx.start_pos) and not world.position_visible_to("ally", fx.end_pos):
		return 0
	var p0 := _actor_muzzle_screen(fb, stage, fx.source_ref, fx.muzzle_bone, fx.start_pos, 1.5)
	var p1: Vector2 = fb.surface(stage, fx.end_pos, 1.0)
	var span := p1 - p0
	var slen := span.length()
	if slen < 2.0:
		return 0
	var sc: float = fb.pixel_scale(stage, fx.start_pos.lerp(fx.end_pos, 0.5))
	var fade := clampf(1.0 - maxf(0.0, fx.age - fx.duration * 0.7) / maxf(0.01, fx.duration * 0.3), 0.0, 1.0)
	var segs := 14
	var arch := minf(42.0 * sc, slen * 0.14)
	var pts := PackedVector2Array()
	pts.resize(segs + 1)
	for i in segs + 1:
		var u := float(i) / float(segs)
		pts[i] = p0.lerp(p1, u) + Vector2.UP * (sin(u * PI) * arch)
	var item: RID = fb._transient_layer(canvas, fx.stream_mat) if fx.stream_mat != null else fb._glow_layer(canvas, preload("res://scripts/render/native_assets.gd").additive(Color.WHITE, 1.35))
	var col := Color(0.32, 0.96, 0.20, 0.85 * fade)
	for i in segs:
		var a := pts[i]
		var b := pts[i + 1]
		var d := b - a
		if d.length_squared() < 0.01:
			continue
		var u0 := float(i) / float(segs)
		var u1 := float(i + 1) / float(segs)
		var w0 := lerpf(2.2, 6.8, u0) * (0.45 + 0.55 * sin(u0 * PI)) * sc
		var w1 := lerpf(2.2, 6.8, u1) * (0.45 + 0.55 * sin(u1 * PI)) * sc
		var c0 := Color(col.r, col.g, col.b, col.a * clampf(sin(u0 * PI) * 2.2, 0.25, 1.0))
		var c1 := Color(col.r, col.g, col.b, col.a * clampf(sin(u1 * PI) * 2.2, 0.25, 1.0))
		var nrm := d.normalized().orthogonal()
		var quad := PackedVector2Array([a - nrm * w0, b - nrm * w1, b + nrm * w1, a + nrm * w0])
		var uvs := PackedVector2Array([Vector2(u0, 0.0), Vector2(u1, 0.0), Vector2(u1, 1.0), Vector2(u0, 1.0)])
		RenderingServer.canvas_item_add_polygon(item, quad, PackedColorArray([c0, c1, c1, c0]), uvs, fx.stream_tex.get_rid())
	return 1

static func _draw_future_beam(fb, stage, canvas: Control, fx: FutureBeam) -> int:
	var shot = fx.shot_ref.get_ref() if fx.shot_ref != null else null
	var active: bool = is_instance_valid(shot) and fx.age < 1.0 and not shot.splinters.get("riot_stopped", false) and not shot.splinters.get("riot_suspended", false)
	var drawn := 0
	if active and fx.endpoints.size() >= 2:
		var source = shot._credit_source.get_ref() if shot._credit_source != null else null
		var src_ref: WeakRef = weakref(source) if is_instance_valid(source) else null
		for i in 2:
			var poly: Polygon2D = fx.beams[i]
			if not is_instance_valid(poly) or not poly.visible or poly.texture == null or poly.material == null:
				continue
			var bone := "FX_WEAPON_0%d" % (i + 1)
			var p0 := _actor_muzzle_screen(fb, stage, src_ref, bone, shot.splinters.muzzles[i], 2.0)
			var p1: Vector2 = fb.surface(stage, fx.endpoints[i], 0.5)
			var span := p1 - p0
			if span.length_squared() < 1.0:
				continue
			var sc: float = fb.pixel_scale(stage, fx.endpoints[i])
			var normal := span.normalized().orthogonal() * (15.0 * sc)
			var pts := PackedVector2Array([p0 - normal, p0 + normal, p1 + normal, p1 - normal])
			var uvs := PackedVector2Array([Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)])
			var cols := PackedColorArray([Color.WHITE, Color.WHITE, Color.WHITE, Color.WHITE])
			var bitem: RID = fb._transient_layer(canvas, poly.material)
			RenderingServer.canvas_item_add_polygon(bitem, pts, cols, uvs, poly.texture.get_rid())
			drawn += 1
	if not fx.glows.is_empty() and fx.flare != null:
		var counts := fx.glow_counts()
		var gitem: RID = fb._glow_layer(canvas, preload("res://scripts/render/native_assets.gd").additive(Color.WHITE, 1.25))
		for g: Dictionary in fx.glows:
			var pt: Vector2 = g.point
			var sc_g: float = fb.pixel_scale(stage, pt)
			var sp_g: Vector2 = fb.surface(stage, pt, 0.8)
			var t := fx.age - float(g.born)
			var sz := (float(g.size) + float(g.rate) * GunshipImpact.integral(t * 30.0, float(g.damping))) * 1.5 * sc_g
			var tint: Color = fx.glow_tint(g, counts)
			RenderingServer.canvas_item_add_texture_rect(gitem, Rect2(sp_g - Vector2.ONE * (sz * 0.5), Vector2.ONE * sz), fx.flare.get_rid(), false, tint)
			drawn += 1
	return drawn

static func _draw_gunship_impact(fb, stage, canvas: Control, world, fx: GunshipImpact) -> int:
	if fx.viewport == null or not world.position_visible_to("ally", fx.global_position):
		return 0
	var sc: float = fb.pixel_scale(stage, fx.global_position)
	var sp: Vector2 = fb.surface(stage, fx.global_position, 0.6)
	var sz := float(fx.draw_size) * sc
	var item: RID = fb._glow_layer(canvas, fx.material) if fx.material != null else canvas.get_canvas_item()
	RenderingServer.canvas_item_add_texture_rect(item, Rect2(sp - Vector2.ONE * (sz * 0.5), Vector2.ONE * sz), fx.viewport.get_texture().get_rid(), false, Color.WHITE)
	return 1

static func _draw_gunship_tracer(fb, stage, canvas: Control, world, fx: GunshipTracer) -> int:
	if fx.texture == null or not world.position_visible_to("ally", fx.global_position):
		return 0
	var sc: float = fb.pixel_scale(stage, fx.global_position)
	var p0: Vector2 = fb.surface(stage, fx.global_position, 5.5)
	var item: RID = fb._glow_layer(canvas, preload("res://scripts/render/native_assets.gd").additive(Color.WHITE, 1.35))
	var drawn := 0
	for streak: Dictionary in fx.streaks:
		var t: float = fx.age - float(streak.start)
		if t < 0.0:
			continue
		var p1: Vector2 = fb.surface(stage, streak.point, 0.9)
		var span := p1 - p0
		var dist := maxf(1.0, span.length())
		var head: float = t * float(streak.speed) * sc
		var slen: float = float(streak.length) * sc
		if head > dist + slen:
			continue
		var dir := span / dist
		var a := p0 + dir * maxf(0.0, head - slen)
		var b := p0 + dir * minf(dist, head)
		var side := dir.orthogonal() * maxf(1.5, fx.width * 0.5 * sc)
		var pts := PackedVector2Array([a - side, b - side, b + side, a + side])
		var cols := PackedColorArray([fx.tail_color, fx.head_color, fx.head_color, fx.tail_color])
		var uvs := PackedVector2Array([Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)])
		RenderingServer.canvas_item_add_polygon(item, pts, cols, uvs, fx.texture.get_rid())
		drawn += 1
	return drawn

static func _draw_gunship_bullet_hit(fb, stage, canvas: Control, world, fx: GunshipBulletHit) -> int:
	if fx.rows.is_empty() or not world.position_visible_to("ally", fx.global_position):
		return 0
	var base: Vector2 = fb.surface(stage, fx.global_position, 0.9)
	var sc: float = fb.pixel_scale(stage, fx.global_position)
	var item: RID = fb._glow_layer(canvas, preload("res://scripts/render/native_assets.gd").additive(Color.WHITE, 1.35))
	var drawn := 0
	for row: Dictionary in fx.rows:
		if not row.get("active", false):
			continue
		var elapsed: float = fx.age * 30.0 - float(row.start)
		if row.trail:
			var a := base + fx._point(row, maxf(0.0, elapsed - float(row.trail_life))) * sc
			var b := base + fx._point(row, elapsed) * sc
			var side := a.direction_to(b).orthogonal() * maxf(1.0, float(row.size) * 0.75 * sc)
			var col: Color = GunshipImpact.color_at(row.data, elapsed / float(row.life) * 100.0)
			RenderingServer.canvas_item_add_polygon(item, PackedVector2Array([a - side, b - side, b + side, a + side]), PackedColorArray([col, col, col, col]), PackedVector2Array([Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)]), row.texture.get_rid())
			drawn += 1
		else:
			var sp: Sprite2D = row.get("sprite")
			if sp == null or not is_instance_valid(sp) or not sp.visible or sp.texture == null:
				continue
			var w := float(sp.texture.get_width()) * absf(sp.scale.x) * sc
			var h := float(sp.texture.get_height()) * absf(sp.scale.y) * sc
			var pos := base + sp.position * sc
			var sitem: RID = fb._transient_layer(canvas, sp.material) if sp.material != null else item
			RenderingServer.canvas_item_add_texture_rect(sitem, Rect2(pos.x - w * 0.5, pos.y - h * 0.5, w, h), sp.texture.get_rid(), false, sp.modulate)
			drawn += 1
	return drawn

static func _draw_soviet_feedback(fb, stage, canvas: Control, world, fx: SovietFeedback) -> int:
	var pt := fx.global_position
	if not world.position_visible_to("ally", pt):
		return 0
	var t := clampf(fx.age / maxf(0.01, fx.duration), 0.0, 1.0)
	var sc: float = fb.pixel_scale(stage, pt)
	var sp: Vector2 = fb.surface(stage, pt, 0.6)
	if fx.kind == "fire":
		var item: RID = fb._glow_layer(canvas, preload("res://scripts/render/native_assets.gd").additive(Color.WHITE, 1.25))
		for i in 3:
			var off := Vector2((i - 1) * 14.0, -12.0 - t * 20.0 + i * 2.0) * sc
			_draw_sheet(item, SovietFeedback.FIRE, 6, clampf(t * 1.15 - i * 0.07, 0.0, 1.0), sp + off, (48.0 + i * 5.0) * sc, 1.0 - t * t)
		_draw_sheet(item, SovietFeedback.FLAME, 4, t, sp + Vector2.UP * (14.0 + 10.0 * t) * sc, 53.0 * sc, 1.0 - t)
		_draw_sheet(item, SovietFeedback.EMBERS, 2, t, sp + Vector2.UP * (12.0 + 45.0 * t) * sc, 64.0 * sc, 1.0 - t)
		return 1
	if fx.kind == "mine":
		return 0 # Retail FX_SOV_FlakTrooper_MagneticMineExplosion renders the blast.
	var electric := fx.kind == "ray"
	if electric:
		var radius := 262.5 * t
		var pts := PackedVector2Array()
		for i in 81:
			var a := TAU * i / 80.0
			var off := sin(a * 23.0 + t * 53.0) * 5.0 + sin(a * 37.0 - t * 75.0) * 3.0
			pts.append(fb.surface(stage, pt + Vector2.from_angle(a) * maxf(0.0, radius + off), 0.3))
		canvas.draw_polyline(pts, Color(0.08, 0.45, 1.0, 0.35 * (1.0 - t)), 7.0, true)
		canvas.draw_polyline(pts, Color(0.76, 0.98, 1.0, 1.0 - t), 2.2, true)
		return 1
	for i in 3:
		var phase := t - i * 0.12
		if phase <= 0.0:
			continue
		fb.draw_ring(stage, canvas, pt, phase * 150.0, Color(1.0, 0.9, 0.65, 1.0 - t))
	return 1

static func _draw_sheet(item: RID, tex: Texture2D, grid: int, t: float, center: Vector2, sz: float, opacity: float) -> void:
	if tex == null or sz <= 0.5:
		return
	var cell := tex.get_size() / float(grid)
	var frame := mini(grid * grid - 1, int(t * grid * grid))
	var src := Rect2(Vector2(frame % grid, floori(float(frame) / float(grid))) * cell, cell)
	var dst := Rect2(center - Vector2.ONE * (sz * 0.5), Vector2.ONE * sz)
	RenderingServer.canvas_item_add_texture_rect_region(item, dst, tex.get_rid(), src, Color(1.55, 1.28, 1.12, opacity))

static func _draw_mirage_damage(fb, stage, canvas: Control, u: Unit, dv: Node2D) -> int:
	if dv.rows.is_empty():
		return 0
	var base: Vector2 = fb.surface(stage, u.global_position, 0.9)
	var sc: float = fb.pixel_scale(stage, u.global_position)
	var alpha_mul := float(dv.modulate.a)
	var drawn := 0
	for row: Dictionary in dv.rows:
		var sp: Sprite2D = row.get("sprite")
		if sp == null or not is_instance_valid(sp) or not sp.visible or sp.texture == null:
			continue
		var w := float(sp.texture.get_width()) * absf(sp.scale.x) * sc
		var h := float(sp.texture.get_height()) * absf(sp.scale.y) * sc
		if w < 0.5 or h < 0.5:
			continue
		var pos := base + sp.position * sc
		var col := sp.modulate
		col.a *= alpha_mul
		var item: RID = fb._transient_layer(canvas, sp.material) if sp.material != null else canvas.get_canvas_item()
		var xf := Transform2D(sp.rotation, Vector2.ONE, 0.0, pos)
		RenderingServer.canvas_item_add_set_transform(item, xf)
		RenderingServer.canvas_item_add_texture_rect(item, Rect2(-w * 0.5, -h * 0.5, w, h), sp.texture.get_rid(), false, col)
		RenderingServer.canvas_item_add_set_transform(item, Transform2D.IDENTITY)
		drawn += 1
	return drawn

static func _draw_expansion_damage(fb, stage, canvas: Control, u: Unit, ds: Node2D) -> int:
	if ds.rows.is_empty():
		return 0
	var lift := (maxf(0.0, u._visual_lift() / maxf(0.01, float(stage.world_px_per_3d))) + 0.6) if u.is_air else 0.9
	var base: Vector2 = fb.surface(stage, u.global_position, lift)
	var sc: float = fb.pixel_scale(stage, u.global_position)
	var drawn := 0
	for row: Dictionary in ds.rows:
		var sp: Sprite2D = row.get("sprite")
		if sp == null or not is_instance_valid(sp) or not sp.visible or sp.texture == null:
			continue
		var w := float(sp.texture.get_width()) * absf(sp.scale.x) * sc
		var h := float(sp.texture.get_height()) * absf(sp.scale.y) * sc
		if w < 0.5 or h < 0.5:
			continue
		var pos := base + sp.position * sc
		var item: RID = fb._transient_layer(canvas, sp.material) if sp.material != null else canvas.get_canvas_item()
		var xf := Transform2D(sp.rotation, Vector2.ONE, 0.0, pos)
		RenderingServer.canvas_item_add_set_transform(item, xf)
		RenderingServer.canvas_item_add_texture_rect(item, Rect2(-w * 0.5, -h * 0.5, w, h), sp.texture.get_rid(), false, sp.modulate)
		RenderingServer.canvas_item_add_set_transform(item, Transform2D.IDENTITY)
		drawn += 1
	return drawn

static func _draw_reaper_heat(fb, stage, canvas: Control, world, fx: ReaperHeat) -> int:
	if not world.position_visible_to("ally", fx.global_position):
		return 0
	var sc: float = fb.pixel_scale(stage, fx.global_position)
	var center: Vector2 = fb.surface(stage, fx.global_position, 1.4)
	var progress := fposmod(fx.pulse, ReaperHeat.LIFETIME) / ReaperHeat.LIFETIME
	var opacity := 1.0 - smoothstep(0.55, 1.0, fx.age / ReaperHeat.LIFETIME)
	var hot := Color(1.0, 0.64, 0.16, opacity)
	var rim := Color(1.0, 0.33, 0.05, (1.0 - progress) * opacity)
	if not fx.card_label.is_empty():
		match fx.card_label:
			"Echo": hot = Color(0.77, 0.95, 1.0, opacity)
			"Flux": hot = Color(0.84, 0.70, 1.0, opacity)
			"Tag", "Ping": hot = Color(0.48, 1.0, 0.84, opacity)
			"Burst": hot = Color(1.0, 0.75, 0.62, opacity)
		rim = Color(hot.darkened(0.12), (1.0 - progress) * opacity)
	var sz := fx.radius * (0.65 + 0.60 * progress) * sc
	if (fx.mark == ReaperHeat.MARK and fx.card_label.is_empty()) or fx.card_label == "Flux":
		hot = Color(preload("res://scripts/ui/talent_stack_indicator.gd").layer_color(fx.stacks - 1), opacity)
		rim = Color(hot, (1.0 - progress) * opacity)
	if fx.mark == ReaperHeat.SPLIT_MARK:
		rim = Color(0.12, 0.77, 1.0, (1.0 - progress) * opacity)
		for side in [-1.0, 1.0]:
			var tip := center + Vector2(side * (sz + 3.0 * sc), 0.0)
			canvas.draw_polyline(PackedVector2Array([tip + Vector2(-side * 4.0, -5.0) * sc, tip, tip + Vector2(-side * 4.0, 5.0) * sc]), rim, 2.0, true)
	else:
		canvas.draw_arc(center, sz, 0.0, TAU, 32, rim, 1.6, true)
		for i in 8:
			var d := Vector2.from_angle(TAU * float(i) / 8.0 + 0.2)
			canvas.draw_line(center + d * (sz + 1.0 * sc), center + d * (sz + 4.5 * sc), rim, 1.6, true)
	return 1

static func _draw_reaper_decal(fb, stage, canvas: Control, world, mark: ReaperDecal) -> int:
	if mark.texture == null or not mark.visible or not world.position_visible_to("ally", mark.position):
		return 0
	var sc: float = fb.pixel_scale(stage, mark.position)
	var sp: Vector2 = fb.surface(stage, mark.position, 0.1)
	var w := float(mark.texture.get_width()) * absf(mark.scale.x) * sc
	var h := float(mark.texture.get_height()) * absf(mark.scale.y) * sc * 0.65
	if w < 1.0 or h < 1.0:
		return 0
	canvas.draw_texture_rect(mark.texture, Rect2(sp - Vector2(w * 0.5, h * 0.5), Vector2(w, h)), false, mark.modulate)
	return 1

static func _draw_yuriko_marker(fb, stage, canvas: Control, world, fx: YurikoPowerFx) -> int:
	if not fx.visible:
		return 0
	var guard = fx.anchor.get_ref() if fx.anchor != null else null
	if not is_instance_valid(guard) or not world.actor_visible_to("ally", guard):
		return 0
	var sc: float = fb.pixel_scale(stage, guard.global_position)
	var gp: Vector2 = fb.surface(stage, guard.global_position, 1.5)
	canvas.draw_arc(gp, maxf(6.0, 11.0 * sc), 0.0, TAU, 36, Color(0.72, 0.62, 1.0, 0.85), 1.8, true)
	var caster = fx.caster_ref.get_ref() if fx.caster_ref != null else null
	if is_instance_valid(caster) and world.actor_visible_to("ally", caster):
		var cp: Vector2 = fb.surface(stage, caster.global_position, 1.8)
		canvas.draw_line(cp, gp, Color(0.69, 0.64, 1.0, 0.72), 1.8, true)
	return 1

static func _draw_protocol_fx(fb, stage, canvas: Control, world, fx: ProtocolFx) -> int:
	if not is_instance_valid(world): return 0
	var drawn := 0
	var events: Array = world.allied_state.get(ProtocolFx.EVENTS_KEY, [])
	for ev in events:
		var pt: Vector2 = ev.get("pos", Vector2.ZERO)
		if not world.position_visible_to("ally", pt): continue
		var kind := str(ev.get("kind", ""))
		var r := float(ev.get("radius", 60.0))
		match kind:
			"bounty_pulse":
				var t := clampf(float(ev.age) / maxf(0.1, float(ev.duration)), 0.0, 1.0)
				fb.draw_ring(stage, canvas, pt, r * (0.25 + 0.75 * t), Color(1.0, 0.88, 0.3, 1.0 - t))
				drawn += 1
			"toxic_hit":
				var t := clampf(float(ev.age) / maxf(0.1, float(ev.duration)), 0.0, 1.0)
				fb.draw_ring(stage, canvas, pt, r * (0.3 + 0.85 * t), Color(0.68, 1.0, 0.35, 1.0 - t))
				drawn += 1
			"radiation_field":
				var dur := maxf(0.1, float(ev.duration))
				var fade := clampf(float(ev.age) / 0.45, 0.0, 1.0) * clampf((dur - float(ev.age)) / 2.5, 0.0, 1.0)
				fb.draw_ring(stage, canvas, pt, r, Color(0.62, 1.0, 0.28, 0.78 * fade))
				fb.draw_ring(stage, canvas, pt, r * 0.58, Color(0.45, 0.96, 0.22, 0.45 * fade))
				drawn += 1
			"desolator_strike":
				var age := float(ev.age)
				var delay := maxf(0.1, float(ev.delay))
				if age < delay:
					fb.draw_ring(stage, canvas, pt, r, Color(0.55, 1.0, 0.28, 0.7))
					fb.draw_ring(stage, canvas, pt, r * (1.0 - age / delay), Color(0.95, 1.0, 0.4, 0.85))
					drawn += 1
				var fly_t := (age - (delay - 1.5)) / 3.1
				if fly_t >= 0.0 and fly_t <= 1.0:
					for off in ev.get("offsets", [Vector2.ZERO]):
						var target: Vector2 = pt + (off as Vector2)
						var plane: Vector2 = (target + Vector2(-460.0, -260.0)).lerp(target + Vector2(460.0, 260.0), fly_t)
						var psp: Vector2 = fb.surface(stage, plane, 12.0)
						var shsp: Vector2 = fb.surface(stage, plane, 0.15)
						var sc_d: float = fb.pixel_scale(stage, plane)
						canvas.draw_circle(shsp, 14.0 * sc_d, Color(0.02, 0.04, 0.02, 0.35))
						var psp2: Vector2 = fb.surface(stage, plane + Vector2(46.0, 26.0), 12.0)
						var fwd_d := (psp2 - psp).normalized() if psp2.distance_squared_to(psp) > 0.1 else Vector2.RIGHT
						var rgt_d := fwd_d.orthogonal()
						var hull := PackedVector2Array([psp + fwd_d * 22.0 * sc_d, psp - fwd_d * 14.0 * sc_d + rgt_d * 24.0 * sc_d, psp - fwd_d * 8.0 * sc_d, psp - fwd_d * 14.0 * sc_d - rgt_d * 24.0 * sc_d])
						canvas.draw_colored_polygon(hull, Color(0.32, 0.36, 0.34, 0.92))
						canvas.draw_polyline(hull, Color(0.75, 1.0, 0.45, 0.9), 1.6, true)
						drawn += 1
			"orbital_strike":
				var age := float(ev.age)
				var delay := maxf(0.1, float(ev.delay))
				if age < delay:
					fb.draw_ring(stage, canvas, pt, r, Color(1.0, 0.42, 0.18, 0.85))
					fb.draw_ring(stage, canvas, pt, maxf(8.0, r * (1.0 - age / delay)), Color(1.0, 0.82, 0.32, 0.95))
					if delay - age <= 0.85:
						var fall := clampf(1.0 - (delay - age) / 0.85, 0.0, 1.0)
						var gp_o: Vector2 = fb.surface(stage, pt, 0.5)
						var sky_o: Vector2 = fb.surface(stage, pt + Vector2(-90.0, -90.0), 28.0)
						var met := sky_o.lerp(gp_o, fall)
						var sc_o: float = fb.pixel_scale(stage, pt)
						canvas.draw_line(met + (sky_o - gp_o).normalized() * (95.0 * sc_o), met, Color(1.0, 0.55, 0.18, 0.72), 6.0 * sc_o, true)
						canvas.draw_circle(met, (10.0 + float(ev.get("rank", 1)) * 3.0) * sc_o, Color(1.0, 0.92, 0.62, 0.95))
					drawn += 1
			"orbital_blast":
				var t := clampf(float(ev.age) / maxf(0.1, float(ev.duration)), 0.0, 1.0)
				fb.draw_ring(stage, canvas, pt, r * (0.2 + 0.95 * t), Color(1.0, 0.72, 0.25, 1.0 - t))
				drawn += 1
			"magnetic_satellite":
				var age := float(ev.age)
				var delay := float(ev.get("delay", 2.0))
				var pr := float(ev.get("pull_radius", 45.0))
				fb.draw_ring(stage, canvas, pt, pr, Color(0.6, 0.94, 1.0, 0.9))
				if age >= delay:
					var gp: Vector2 = fb.surface(stage, pt, 0.2)
					var tp: Vector2 = fb.surface(stage, pt, 22.0)
					var sc_m: float = fb.pixel_scale(stage, pt)
					canvas.draw_line(tp, gp, Color(0.32, 0.82, 1.0, 0.42), maxf(10.0, pr * sc_m * 0.6), true)
					canvas.draw_line(tp, gp, Color(0.85, 0.98, 1.0, 0.85), maxf(4.0, pr * sc_m * 0.2), true)
					for i in 5:
						var hf := fmod(fx._clock * 0.85 + float(i) * 0.2, 1.0)
						var rp := gp.lerp(tp, hf)
						var rr := maxf(4.0, pr * lerpf(0.85, 0.28, hf) * sc_m)
						canvas.draw_arc(rp, rr, 0.0, TAU, 24, Color(0.68, 0.96, 1.0, 0.72 * (1.0 - hf * 0.5)), 1.8, true)
				drawn += 1
			"magnetic_singularity":
				var age := float(ev.age)
				var delay := float(ev.get("delay", 5.0))
				if ev.get("vacuum",false):
					var v_glow: RID = fb._glow_layer(canvas, preload("res://scripts/render/native_assets.gd").additive(Color.WHITE, 1.15))
					ProtocolFx.vacuum_art_layers(canvas.get_canvas_item(), v_glow, fb.surface(stage, pt, 0.8), r * fb.pixel_scale(stage, pt), ev)
					drawn+=1
					continue
				fb.draw_ring(stage, canvas, pt, r, Color(0.76, 0.5, 1.0, 0.85))
				if age >= delay:
					var gp: Vector2 = fb.surface(stage, pt, 0.8)
					var sc: float = fb.pixel_scale(stage, pt)
					for i in 4:
						var ring_f := 1.0 - fmod(fx._clock * 0.65 + float(i) * 0.25, 1.0)
						fb.draw_ring(stage, canvas, pt, r * ring_f, Color(0.62, 0.82, 1.0, 0.62 * ring_f))
					for i in 6:
						var base_ang := fx._clock * 2.2 + float(i) * TAU / 6.0
						var tpts := PackedVector2Array()
						for seg in 10:
							var frac := float(seg) / 9.0
							var ang := base_ang + frac * 1.15 + sin(fx._clock * 14.0 + float(seg)) * 0.08
							tpts.append(fb.surface(stage, pt + Vector2.from_angle(ang) * (r * 0.92 * frac), 0.7))
						canvas.draw_polyline(tpts, Color(0.75, 0.65, 1.0, 0.78), 2.2, true)
					canvas.draw_circle(gp, maxf(10.0, 18.0 * sc), Color(0.15, 0.05, 0.3, 0.9))
					canvas.draw_arc(gp, maxf(12.0, 22.0 * sc), 0.0, TAU, 32, Color(0.8, 0.9, 1.0, 0.92), 2.5, true)
				drawn += 1
	for actor in world.units + world.buildings:
		if not world.actor_alive(actor) or not world.actor_visible_to("ally", actor): continue
		var sp: Dictionary = actor.special
		if sp.has("bomb_target") and world.actor_alive(sp.bomb_target) and world.actor_visible_to("ally",sp.bomb_target):
			var aim:Vector2=sp.bomb_target.global_position
			var lp0: Vector2 = _actor_muzzle_screen(fb, stage, weakref(actor), "FX_Laser", actor.global_position, 1.5)
			var lp1: Vector2 = fb.surface(stage, aim, 1.4)
			var ltex := Ra3SovietWeaponFx.tex("FXObeliskLaser")
			if ltex != null and lp0.distance_squared_to(lp1) > 2.0:
				var sc_l: float = fb.pixel_scale(stage, actor.global_position.lerp(aim, 0.5))
				var nrm := lp0.direction_to(lp1).orthogonal() * maxf(2.0, 4.0 * sc_l)
				var litem: RID = fb._glow_layer(canvas, preload("res://scripts/render/native_assets.gd").additive(Color.WHITE, 1.4))
				var lcol := Color(1.0, 0.20, 0.16, 0.95)
				RenderingServer.canvas_item_add_polygon(litem, PackedVector2Array([lp0 - nrm, lp1 - nrm, lp1 + nrm, lp0 + nrm]), PackedColorArray([lcol, lcol, lcol, lcol]), PackedVector2Array([Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)]), ltex.get_rid())
			else:
				canvas.draw_line(lp0, lp1, Color(1, 0.18, 0.1, 0.84), 1.6, true)
			fb.draw_ring(stage,canvas,aim,10.0+float(sp.bomb_delay)*7.0,Color(1,0.4,0.15))
			drawn+=1
		if sp.has("r3p_bounty"):
			var bring: Dictionary = stage.actor_selection_ring(actor)
			fb.draw_ring(stage, canvas, bring.center, float(bring.radius) + 2.0, Color(1.0, 0.86, 0.25, 0.85))
			var bsc: float = fb.pixel_scale(stage, bring.center)
			var up_b: Vector2 = fb.surface(stage, bring.center, 2.8) + Vector2(0.0, (-22.0 - 3.0 * sin(fx._clock * 4.5)) * bsc)
			canvas.draw_circle(up_b, 7.0 * bsc, Color(0.15, 0.12, 0.03, 0.88))
			canvas.draw_arc(up_b, 7.0 * bsc, 0.0, TAU, 20, Color(1.0, 0.86, 0.25, 0.95), 1.6, true)
			canvas.draw_line(up_b + Vector2(0, -4.5) * bsc, up_b + Vector2(0, 4.5) * bsc, Color(1.0, 0.92, 0.45), 1.5, true)
			canvas.draw_line(up_b + Vector2(-3.0, -2.0) * bsc, up_b + Vector2(3.0, -2.0) * bsc, Color(1.0, 0.92, 0.45), 1.2, true)
			canvas.draw_line(up_b + Vector2(-3.0, 2.0) * bsc, up_b + Vector2(3.0, 2.0) * bsc, Color(1.0, 0.92, 0.45), 1.2, true)
			drawn += 1
		if sp.has("r3p_irradiated"):
			var iring: Dictionary = stage.actor_selection_ring(actor)
			fb.draw_ring(stage, canvas, iring.center, float(iring.radius) + 3.0, Color(0.62, 1.0, 0.28, 0.9))
			var isc: float = fb.pixel_scale(stage, iring.center)
			var ir_rad: float = maxf(12.0, float(iring.radius) * 0.65)
			for i in 3:
				var ang := fx._clock * 2.5 + float(i) * TAU / 3.0
				var rise := 0.8 + fmod(fx._clock * 1.4 + float(i) * 0.55, 1.6)
				var bp: Vector2 = fb.surface(stage, iring.center + Vector2.from_angle(ang) * ir_rad, rise)
				canvas.draw_circle(bp, 2.8 * isc, Color(0.7, 1.0, 0.35, 0.8))
			drawn += 1
	return drawn
