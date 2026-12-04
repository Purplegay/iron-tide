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
const SovietProtocols = preload("res://scripts/rules/ra3_soviet_protocols.gd")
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
					_draw_wreck_ra3_map(fb, stage, canvas, n)
					count += 1
	# 3. Mirage Tank cloak/disguise field & damage smoke/fire overlays attached to live RA3 units
	for u in stage._frame_vis_units:
		if not is_instance_valid(u) or u._dead or u.embarked_in != null:
			continue
		if u._ra3_model == null:
			continue
		var is_mirage: bool = u.unit_id == Ra3Mirage.ID
		var has_dmg_state: bool = not is_mirage and ("damage_state" in u._ra3_model) and is_instance_valid(u._ra3_model.damage_state)
		if not is_mirage and not has_dmg_state:
			continue
		if is_mirage:
			var mfx := u.get_node_or_null("Ra3MirageFx") as Ra3MirageFx
			if mfx != null and mfx.visible and mfx.viewport != null:
				_draw_mirage_field_ra3_map(fb, stage, canvas, u, mfx)
				count += 1
			if is_instance_valid(u._ra3_model.damage_visual):
				count += _draw_mirage_damage(fb, stage, canvas, u, u._ra3_model.damage_visual)
		elif has_dmg_state:
			count += _draw_expansion_damage(fb, stage, canvas, u, u._ra3_model.damage_state)
	# 4. RA3 3D 地图独立驱动的苏军机密协议（含真空内爆弹、鱼雷尾迹与目标头顶状态标），不依赖 2D effects_root/Ra3ProtocolFx 节点
	count += draw_protocols(fb, stage, canvas, world)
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
		return 0
	if fx is Ra3SovietWeaponFx.Ra3SovietStreamFx:
		return _draw_soviet_stream(fb, stage, canvas, world, fx)
	if fx is ReaperHeat:
		return _draw_reaper_heat(fb, stage, canvas, world, fx)
	return 0

static func _draw_wreck_ra3_map(fb, stage, canvas: Control, n: Ra3Wreck) -> void:
	var wsc: float = fb.pixel_scale(stage, n.global_position)
	var wsp: Vector2 = fb.surface(stage, n.global_position, 0.2) + (n.rect.position + n.falling_offset) * wsc
	canvas.draw_texture_rect(n.viewport.get_texture(), Rect2(wsp, n.rect.size * wsc), false, Color(1, 1, 1, n.opacity()))

static func _draw_mirage_field_ra3_map(fb, stage, canvas: Control, u: Unit, mfx: Ra3MirageFx) -> void:
	var sc: float = fb.pixel_scale(stage, u.global_position)
	var sp: Vector2 = fb.surface(stage, u.global_position, 0.4)
	var half_sz := 220.0 * Ra3Mirage.WORLD_SCALE * sc
	var dst := Rect2(sp - Vector2.ONE * half_sz, Vector2.ONE * (half_sz * 2.0))
	var item: RID = fb._glow_layer(canvas, mfx.material) if mfx.material != null else canvas.get_canvas_item()
	RenderingServer.canvas_item_add_texture_rect(item, dst, mfx.viewport.get_texture().get_rid(), false, Color.WHITE)

static func _draw_projectile_subviewports(fb, stage, canvas: Control, pr: Projectile) -> int:
	var drawn := 0
	var sc: float = fb.pixel_scale(stage, pr.global_position)
	# Reaper 3D rocket / grenade SubViewport
	var reaper_vis = pr.get_node_or_null("ReaperRound")
	if reaper_vis != null and reaper_vis.viewport != null:
		_draw_reaper_ra3_map(fb, stage, canvas, pr, reaper_vis, sc)
		drawn += 1
	# FutureTank neutron flight 3D SubViewport
	var flight_vis = pr.get_node_or_null("NativeFlightFx")
	if flight_vis != null and flight_vis.visible and flight_vis.viewport != null:
		_draw_flight_ra3_map(fb, stage, canvas, pr, flight_vis, sc)
		drawn += 1
	# FutureTank neutron impact node / Harbinger proton collider shell 3D SubViewport
	var native_vis = pr.get_node_or_null("NativeFx")
	if native_vis != null and native_vis.visible and native_vis.viewport != null:
		_draw_impact_ra3_map(fb, stage, canvas, pr, native_vis, sc)
		drawn += 1
	return drawn

static func _draw_reaper_ra3_map(fb, stage, canvas: Control, pr: Projectile, reaper_vis, sc: float) -> void:
	var lift_3d := 1.4 + maxf(0.0, float(pr.splinters.get("reaper_height", 0.0)) / maxf(0.01, float(stage.world_px_per_3d)))
	var sp: Vector2 = fb.surface(stage, pr.global_position, lift_3d)
	var sz := float(reaper_vis.SIZE) * sc
	canvas.draw_texture_rect(reaper_vis.viewport.get_texture(), Rect2(sp - Vector2.ONE * (sz * 0.5), Vector2.ONE * sz), false)

static func _draw_flight_ra3_map(fb, stage, canvas: Control, pr: Projectile, flight_vis, sc: float) -> void:
	var flift := 1.8 + maxf(0.0, float(pr.splinters.get("flight_height", 0.0)) / maxf(0.01, float(stage.world_px_per_3d)))
	var sp_f: Vector2 = fb.surface(stage, pr.global_position, flift)
	var sz_f := float(flight_vis.draw_size) * sc
	var item_f: RID = fb._glow_layer(canvas, flight_vis.material) if flight_vis.material != null else canvas.get_canvas_item()
	RenderingServer.canvas_item_add_texture_rect(item_f, Rect2(sp_f - Vector2.ONE * (sz_f * 0.5), Vector2.ONE * sz_f), flight_vis.viewport.get_texture().get_rid(), false, Color.WHITE)

static func _draw_impact_ra3_map(fb, stage, canvas: Control, pr: Projectile, native_vis, sc: float) -> void:
	var is_shell := str(pr.splinters.get("ra3_expansion", "")) == "shell"
	var nlift := 1.2
	if is_shell:
		nlift = 1.6 + maxf(0.0, float(pr.splinters.get("shell_height", 0.0)) / maxf(0.01, float(stage.world_px_per_3d)))
	var anchor_2d: Vector2 = pr.global_position if is_shell else pr.target_point
	var sp_n: Vector2 = fb.surface(stage, anchor_2d, nlift)
	var sz_n := float(native_vis.draw_size if "draw_size" in native_vis else native_vis.size) * sc
	var item_n: RID = fb._glow_layer(canvas, native_vis.material) if native_vis.material != null else canvas.get_canvas_item()
	RenderingServer.canvas_item_add_texture_rect(item_n, Rect2(sp_n - Vector2.ONE * (sz_n * 0.5), Vector2.ONE * sz_n), native_vis.viewport.get_texture().get_rid(), false, Color.WHITE)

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
		p0 = _actor_muzzle_screen(fb, stage, fx.source_ref, "FX_WEAPON", fx.origin_ground, 1.8)
	var victim = fx.target_ref.get_ref() if fx.target_ref != null else null
	var hit: Vector3 = fx.get_meta(&"stage_hit", stage.world_2d_to_3d(fx.target_ground, true, 1.4))
	if is_instance_valid(victim):
		hit = stage.projectile_layer.legacy.anchor(stage, victim, fx.target_ground, false)
		fx.set_meta(&"stage_hit", hit)
	var p1: Vector2 = stage.world_3d_to_screen(hit)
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
	var target = fx.target.get_ref() if fx.target != null and fx.follow_target else null
	var hit: Vector3 = fx.get_meta(&"stage_hit", stage.world_2d_to_3d(fx.end_point, true, 1.5))
	if is_instance_valid(target):
		hit = stage.projectile_layer.legacy.anchor(stage, target, fx.end_point, false)
		fx.set_meta(&"stage_hit", hit)
	var p1: Vector2 = stage.world_3d_to_screen(hit)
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

static var _flash_indices := PackedInt32Array([0, 1, 2, 0, 2, 3])

# Screen-space rounding can merge corners even when the unrounded span has area.
static func _valid_flash_quad(pts: PackedVector2Array) -> bool:
	var a := (pts[1] - pts[0]).cross(pts[2] - pts[0])
	var b := (pts[2] - pts[0]).cross(pts[3] - pts[0])
	return is_finite(a) and is_finite(b) and absf(a) >= 0.02 and absf(b) >= 0.02 and signf(a) == signf(b)

static func _draw_tank_muzzle(fb, stage, canvas: Control, world, fx: TankMuzzle) -> int:
	if fx.texture == null or not world.position_visible_to("ally", fx.global_position):
		return 0
	if fx.anchor_pending_sync and fx.source_ref != null:
		fx.anchor_pending_sync = false
		var src = fx.source_ref.get_ref()
		if is_instance_valid(src):
			var pose: Transform3D = stage.actor_muzzle_pose_3d(src.get_instance_id(), fx.muzzle_bone, -1)
			if pose != Transform3D.IDENTITY:
				fx.anchor_pos_3d = pose.origin
				fx.has_anchor_3d = true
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
			var pts := PackedVector2Array([start - span, start + span, end + span, end - span])
			if _valid_flash_quad(pts):
				RenderingServer.canvas_item_add_triangle_array(item, _flash_indices, pts, PackedColorArray([col, col, col, col]), uv, PackedInt32Array(), PackedFloat32Array(), fx.texture.get_rid())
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
	if (fx.anchor_follow or fx.anchor_pending_sync) and fx.anchor_actor_id != 0:
		if fx.anchor_pending_sync:
			fx.anchor_pending_sync = false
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
				p.y += 0.5 * grav * t * t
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
	fx.start_pos = fx.current_origin()
	if not world.position_visible_to("ally", fx.start_pos) and not world.position_visible_to("ally", fx.end_pos):
		return 0
	var p0 := _actor_muzzle_screen(fb, stage, fx.source_ref, fx.muzzle_bone, fx.start_pos, 1.5)
	var p1: Vector2 = fb.surface(stage, fx.end_pos, 1.0)
	var sc: float = fb.pixel_scale(stage, fx.start_pos.lerp(fx.end_pos, 0.5))
	fx.draw_stream(fb._transient_layer(canvas, fx.stream_mat), p0, p1, sc)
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
	var origin_3d := Vector3.INF
	if (fx.anchor_follow or fx.anchor_pending_sync) and fx.anchor_actor_id != 0:
		if fx.anchor_pending_sync:
			fx.anchor_pending_sync = false
		var pose: Transform3D = stage.actor_muzzle_pose_3d(fx.anchor_actor_id, fx.anchor_bone, -1)
		if pose != Transform3D.IDENTITY:
			origin_3d = pose.origin
			fx.anchor_pos_3d = pose.origin
			fx.has_anchor_3d = true
	if not origin_3d.is_finite() and fx.has_anchor_3d:
		origin_3d = fx.anchor_pos_3d
	var sp: Vector2
	var sc: float
	if origin_3d.is_finite():
		if stage._camera_3d != null and stage._camera_3d.is_position_behind(origin_3d):
			return 0
		sp = stage.world_3d_to_screen(origin_3d)
		sc = _point_pixel_scale(fb, stage, origin_3d, fx.global_position)
	else:
		sc = fb.pixel_scale(stage, fx.global_position)
		sp = fb.surface(stage, fx.global_position, 0.6)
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

static func draw_protocols(fb, stage, canvas: Control, world) -> int:
	if not is_instance_valid(world): return 0
	var protocol_clock: float = float(stage.protocol_fx_clock)
	var sc_3d := 1.5 / maxf(0.01, float(stage.world_px_per_3d))
	var drawn := 0
	for shot in world.allied_state.get("ra3_torpedoes", []):
		for n in 4:
			var wake: Vector2 = shot.pos - shot.dir * (float(n) * 9.0)
			if not world.position_visible_to("ally", wake): continue
			fb.draw_ring(stage, canvas, wake, maxf(2.0, 6.0 - float(n)), Color(0.65, 0.96, 1.0, 0.95 - 0.2 * float(n)))
			drawn += 1
	var has_glow: bool = canvas != null and fb != null and fb.has_method("_glow_layer")
	var events: Array = world.allied_state.get(ProtocolFx.EVENTS_KEY, [])
	if not events.is_empty():
		var glow_item: RID = fb._glow_layer(canvas, Ra3ProtocolNativeFx.additive_2d_material()) if has_glow else RID()
		var streak_tex := Ra3ProtocolNativeFx.fx_tex("FXMissileStreak")
		var ring_tex := Ra3ProtocolNativeFx.fx_tex("FXRing01")
		for ev in events:
			var pt: Vector2 = ev.get("pos", Vector2.ZERO)
			if not SovietProtocols.event_visible_to_ally(world, ev): continue
			var kind := str(ev.get("kind", ""))
			var r := float(ev.get("radius", 60.0))
			match kind:
				"bounty_pulse":
					var t := clampf(float(ev.age) / maxf(0.1, float(ev.duration)), 0.0, 1.0)
					var dtex := Ra3ProtocolNativeFx.slot_decal("kickbacks")
					if dtex != null and Ra3ProtocolNativeFx.draw_3d_ground_decal(stage, canvas, fb, pt, r * (0.35 + 0.72 * t), dtex, Color(1.0, 0.92, 0.42, (1.0 - t) * 0.9), t * 0.6):
						drawn += 1
				"toxic_hit":
					var t := clampf(float(ev.age) / maxf(0.1, float(ev.duration)), 0.0, 1.0)
					var dtex := Ra3ProtocolNativeFx.slot_decal("irradiate")
					if dtex != null:
						Ra3ProtocolNativeFx.draw_3d_ground_decal(stage, canvas, fb, pt, r * (0.45 + 0.75 * t), dtex, Color(0.55, 1.0, 0.30, (1.0 - t) * 0.95), t * 0.8)
					drawn += 1
				"radiation_field":
					var dur := maxf(0.1, float(ev.duration))
					var fade := clampf(float(ev.age) / 0.55, 0.0, 1.0) * clampf((dur - float(ev.age)) / 2.5, 0.0, 1.0)
					var subtype := str(ev.get("subtype", "bomb"))
					var pulse := 0.85 + 0.15 * sin(protocol_clock * 3.5 + pt.x * 0.02)
					var dtex := Ra3ProtocolNativeFx.decal_texture("FXToxicDecal" if subtype == "trail" else "EXToxicDecal")
					if dtex != null and Ra3ProtocolNativeFx.draw_3d_ground_decal(stage, canvas, fb, pt, r, dtex, Color(0.32, 1.0, 0.18, (0.72 if subtype == "trail" else 0.84) * fade * pulse), pt.x * 0.013):
						drawn += 1
				"desolator_strike":
					var age := float(ev.age)
					var delay := maxf(0.1, float(ev.delay))
					if age < delay:
						var dtex := Ra3ProtocolNativeFx.slot_decal("desolator")
						var pulse := 0.7 + 0.25 * sin(protocol_clock * TAU)
						if dtex != null and Ra3ProtocolNativeFx.draw_3d_ground_decal(stage, canvas, fb, pt, r, dtex, Color(0.75, 1.0, 0.45, pulse), 0.0):
							drawn += 1
					var t_rel := age - delay
					if t_rel >= -2.0 and t_rel <= 2.2:
						var dir: Vector2 = ev.get("dir", Vector2(0.866, 0.5))
						var offsets: Array = ev.get("offsets", [Vector2.ZERO])
						for oi in offsets.size():
							var tgt: Vector2 = pt + (offsets[oi] as Vector2)
							var local_t := t_rel - (0.22 * float(oi) if offsets.size() == 2 else 0.0)
							if local_t < -1.95 or local_t > 2.15: continue
							drawn += 1
							if streak_tex == null or not glow_item.is_valid(): continue
							var p_now := Ra3ProtocolNativeFx.bomber_pose(tgt, local_t, dir, 50.0 if oi % 2 == 0 else -50.0)
							var p_prev := Ra3ProtocolNativeFx.bomber_pose(tgt, local_t - 0.35, dir, 0.0)
							var perp := (p_now.dir as Vector2).orthogonal()
							var sc_d: float = fb.pixel_scale(stage, p_now.pos)
							for wing in [-24.0, 24.0]:
								var pa: Vector2 = fb.surface(stage, (p_now.pos as Vector2) + perp * wing, float(p_now.height) * sc_3d)
								var pb: Vector2 = fb.surface(stage, (p_prev.pos as Vector2) + perp * wing, float(p_prev.height) * sc_3d)
								if pa.x < -9000.0 or pb.x < -9000.0: continue
								var span := pb - pa
								if span.length_squared() < 2.0: continue
								var nrm := span.normalized().orthogonal() * maxf(1.8, 3.0 * sc_d)
								RenderingServer.canvas_item_add_polygon(glow_item, PackedVector2Array([pa - nrm, pa + nrm, pb + nrm, pb - nrm]), PackedColorArray([Color(0.85, 0.92, 0.85, 0.52), Color(0.85, 0.92, 0.85, 0.52), Color(0.85, 0.92, 0.85, 0.0), Color(0.85, 0.92, 0.85, 0.0)]), PackedVector2Array([Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)]), streak_tex.get_rid())
				"orbital_strike":
					var age := float(ev.age)
					var delay := maxf(0.1, float(ev.delay))
					if age < delay:
						var dtex := Ra3ProtocolNativeFx.slot_decal("orbital")
						var pulse := 0.72 + 0.25 * sin(protocol_clock * TAU)
						if dtex != null and Ra3ProtocolNativeFx.draw_3d_ground_decal(stage, canvas, fb, pt, r, dtex, Color(1.0, 0.82, 0.58, pulse), 0.0):
							drawn += 1
					for fb_body: Dictionary in ev.get("falling_bodies", []):
						if bool(fb_body.get("hit", false)): continue
						var t0 := float(fb_body.get("start_age", 0.0))
						var t1 := float(fb_body.get("impact_age", 1.0))
						if age < t0 or age > t1: continue
						drawn += 1
						if streak_tex == null or not glow_item.is_valid(): continue
						var p_now := Ra3ProtocolNativeFx.orbital_body_pose(fb_body, age)
						var p_prev := Ra3ProtocolNativeFx.orbital_body_pose(fb_body, maxf(t0, age - 0.16))
						var pa: Vector2 = fb.surface(stage, p_now.pos, float(p_now.height) * sc_3d)
						var pb: Vector2 = fb.surface(stage, p_prev.pos, float(p_prev.height) * sc_3d)
						if pa.x < -9000.0 or pb.x < -9000.0: continue
						var span := pb - pa
						if span.length_squared() < 2.0: continue
						var sc_o: float = fb.pixel_scale(stage, p_now.pos)
						var w := (12.0 if str(fb_body.get("kind", "")) == "sat3" else (6.5 if bool(fb_body.get("major", false)) else 4.0)) * sc_o
						var nrm := span.normalized().orthogonal() * maxf(2.5, w)
						var c_head := Color(1.0, 0.85, 0.45, 0.88)
						var c_tail := Color(1.0, 0.42, 0.12, 0.0)
						RenderingServer.canvas_item_add_polygon(glow_item, PackedVector2Array([pa - nrm, pa + nrm, pb + nrm, pb - nrm]), PackedColorArray([c_head, c_head, c_tail, c_tail]), PackedVector2Array([Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)]), streak_tex.get_rid())
				"orbital_blast":
					var t := clampf(float(ev.age) / maxf(0.1, float(ev.duration)), 0.0, 1.0)
					if ring_tex != null:
						var ring_r := r * (0.22 + 0.92 * t)
						var a := (1.0 - t) * (0.85 if bool(ev.get("major", true)) else 0.55)
						if Ra3ProtocolNativeFx.draw_3d_ground_decal(stage, canvas, fb, pt, ring_r, ring_tex, Color(1.0, 0.72, 0.35, a), 0.0):
							drawn += 1
				"reactor_nuke_blast":
					var t := clampf(float(ev.age) / maxf(0.1, float(ev.duration)), 0.0, 1.0)
					var a := 1.0 - t
					var ring_r := r * (0.14 + 0.92 * pow(t, 0.65))
					var inner_r := r * (0.08 + 0.56 * pow(t, 0.78))
					fb.draw_disc(stage, canvas, pt, ring_r, Color(1.0, 0.52, 0.14, 0.28 * a * a), Color(1.0, 0.88, 0.42, 0.96 * a), 4.0)
					fb.draw_ring(stage, canvas, pt, inner_r, Color(1.0, 0.56, 0.16, 0.84 * a))
					if canvas != null and t < 0.58:
						var core_a := 1.0 - t / 0.58
						var sc_n: float = fb.pixel_scale(stage, pt)
						var gsp_n: Vector2 = fb.surface(stage, pt, 1.0 + t * 1.5)
						var cap_n: Vector2 = fb.surface(stage, pt, lerpf(2.2, 16.5, t / 0.58))
						if gsp_n.x > -9000.0:
							canvas.draw_circle(gsp_n, maxf(10.0, r * 0.28 * (1.0 - t * 0.35) * sc_n), Color(1.0, 0.97, 0.82, 0.90 * core_a))
						if cap_n.x > -9000.0:
							canvas.draw_circle(cap_n, maxf(8.0, r * (0.18 + 0.14 * t) * sc_n), Color(1.0, 0.62, 0.18, 0.62 * core_a))
							canvas.draw_circle(cap_n, maxf(5.0, r * 0.13 * sc_n), Color(1.0, 0.96, 0.78, 0.82 * core_a * core_a))
					drawn += 1
				"magnetic_satellite":
					var age := float(ev.age)
					var delay := float(ev.get("delay", 2.0))
					var pr := float(ev.get("pull_radius", 45.0))
					if age < delay:
						var dtex := Ra3ProtocolNativeFx.slot_decal("magsat")
						if dtex != null and Ra3ProtocolNativeFx.draw_3d_ground_decal(stage, canvas, fb, pt, maxf(pr, 60.0), dtex, Color(0.65, 0.95, 1.0, 0.72 + 0.22 * sin(protocol_clock * TAU)), 0.0):
							drawn += 1
					else:
						drawn += 1
				"magnetic_singularity":
					var age := float(ev.age)
					var delay := float(ev.get("delay", 5.0))
					var dur := maxf(0.1, float(ev.get("duration", 10.0)))
					if ev.get("vacuum", false):
						preload("res://scripts/units/ra3_vacuum_seed.gd").draw_stage(canvas, stage, fb, ev)
						if has_glow:
							var v_glow: RID = fb._glow_layer(canvas, preload("res://scripts/render/native_assets.gd").additive(Color.WHITE, 1.15))
							ProtocolFx.vacuum_art_layers(canvas.get_canvas_item(), v_glow, fb.surface(stage, pt, 0.8), r * fb.pixel_scale(stage, pt), ev)
						drawn += 1
						continue
					if age < delay:
						var dtex := Ra3ProtocolNativeFx.slot_decal("singularity")
						if dtex != null and Ra3ProtocolNativeFx.draw_3d_ground_decal(stage, canvas, fb, pt, r, dtex, Color(0.75, 0.85, 1.0, 0.72 + 0.24 * sin(protocol_clock * TAU)), 0.0):
							drawn += 1
					else:
						var active_t := clampf((age - delay) / dur, 0.0, 1.0)
						var fade := clampf((1.0 - active_t) * 6.0, 0.0, 1.0)
						if ring_tex != null:
							Ra3ProtocolNativeFx.draw_3d_ground_decal(stage, canvas, fb, pt, r * (0.95 - 0.55 * fposmod(protocol_clock * 0.7, 1.0)), ring_tex, Color(0.55, 0.78, 1.0, 0.55 * fade), 0.0)
						var sc_s: float = fb.pixel_scale(stage, pt)
						var core_sp: Vector2 = fb.surface(stage, pt, 18.0 * sc_3d)
						var arm_targets: Array = ev.get("arm_targets", [])
						var arm_count := maxi(6, arm_targets.size())
						var clips := ["A", "B", "C"]
						for ai in arm_count:
							var yaw: float
							var stretch: float
							if ai < arm_targets.size():
								var to_t: Vector2 = (arm_targets[ai] as Vector2) - pt
								yaw = to_t.angle()
								stretch = clampf(to_t.length() / 220.0, 0.35, 1.15)
							else:
								yaw = protocol_clock * 0.45 + float(ai) * TAU / float(arm_count)
								stretch = 0.72
							var bones := Ra3ProtocolNativeFx.sample_singularity_arm_points(clips[ai % 3], active_t, stretch)
							var spts := PackedVector2Array()
							if core_sp.x > -9000.0:
								spts.append(core_sp)
							if bones.is_empty():
								var ep: Vector2 = fb.surface(stage, pt + Vector2.from_angle(yaw) * (r * 0.65 * stretch), 1.0)
								if ep.x > -9000.0: spts.append(ep)
							else:
								for bp: Vector3 in bones:
									var planar := Vector2(bp.x, bp.z).rotated(yaw) * 1.5
									var sp_b: Vector2 = fb.surface(stage, pt + planar, maxf(0.4, (bp.y + 18.0) * sc_3d))
									if sp_b.x > -9000.0:
										spts.append(sp_b)
							Ra3ProtocolNativeFx.draw_lightning_chain(glow_item, spts, maxf(6.0, 14.0 * sc_s), Color(0.72, 0.86, 1.0, 0.92 * fade), -protocol_clock * 2.4 + float(ai) * 0.31)
						drawn += 1
	var active_actors: Dictionary = SovietProtocols.active_status_actors(world)
	for aid in active_actors:
		var actor = active_actors[aid]
		if not is_instance_valid(actor) or actor._dead: continue
		var sp: Dictionary = actor.special
		if sp.is_empty(): continue
		var has_bomb: bool = (actor is Unit) and sp.has("bomb_target")
		var has_bounty: bool = sp.has("r3p_bounty")
		var has_irr: bool = sp.has("r3p_irradiated")
		if not has_bomb and not has_bounty and not has_irr: continue
		if not stage.actor_ally_visible(actor): continue
		if has_bomb and world.actor_alive(sp.bomb_target) and stage.actor_ally_visible(sp.bomb_target):
			var aim: Vector2 = sp.bomb_target.global_position
			var lp0: Vector2 = _actor_muzzle_screen(fb, stage, weakref(actor), "FX_Laser", actor.global_position, 1.5)
			var lp1: Vector2 = fb.surface(stage, aim, 1.4)
			var ltex := Ra3SovietWeaponFx.tex("FXObeliskLaser")
			if ltex != null and has_glow and lp0.distance_squared_to(lp1) > 2.0:
				var sc_l: float = fb.pixel_scale(stage, actor.global_position.lerp(aim, 0.5))
				var nrm := lp0.direction_to(lp1).orthogonal() * maxf(2.0, 4.0 * sc_l)
				var litem: RID = fb._glow_layer(canvas, preload("res://scripts/render/native_assets.gd").additive(Color.WHITE, 1.4))
				var lcol := Color(1.0, 0.20, 0.16, 0.95)
				RenderingServer.canvas_item_add_polygon(litem, PackedVector2Array([lp0 - nrm, lp1 - nrm, lp1 + nrm, lp0 + nrm]), PackedColorArray([lcol, lcol, lcol, lcol]), PackedVector2Array([Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)]), ltex.get_rid())
			elif canvas != null:
				canvas.draw_line(lp0, lp1, Color(1, 0.18, 0.1, 0.84), 1.6, true)
			fb.draw_ring(stage, canvas, aim, 10.0 + float(sp.bomb_delay) * 7.0, Color(1, 0.4, 0.15))
			drawn += 1
		if has_bounty:
			drawn += 1
		if has_irr and stage.actor_in_view(actor):
			var iring: Dictionary = stage.actor_selection_ring(actor)
			var pulse_i := 0.65 + 0.30 * sin(protocol_clock * 6.5)
			var dtex := Ra3ProtocolNativeFx.decal_texture("FXToxicDecal")
			if dtex != null and Ra3ProtocolNativeFx.draw_3d_ground_decal(stage, canvas, fb, iring.center, maxf(24.0, float(iring.radius) * 1.45), dtex, Color(0.42, 1.0, 0.22, 0.65 * pulse_i), protocol_clock * 0.4):
				drawn += 1
	return drawn
