extends RefCounted
const NativeDebris = preload("res://scripts/render/native_debris.gd")
const NativeFx = preload("res://scripts/render/native_fx.gd")

const Preview = preload("res://scripts/world/movement_order_preview.gd")
const RifleBatch = preload("res://scripts/core/rifle_fx_batch.gd")
const ProjVisual = preload("res://scripts/units/projectile_visual.gd")
const ProjTail = preload("res://scripts/units/projectile_tail.gd")
const Ra3StageFx = preload("res://scripts/world/ra3_stage_ra3_fx.gd")
const Ra3Stage2dFx = preload("res://scripts/world/ra3_stage_2d_fx.gd")
const GREEN := Color(0.38, 1.0, 0.52, 0.96)
var paths := 0
var rings := 0
var visuals := 0
var laser_visuals := 0
var projectile_visuals := 0
var ra3_fx_visuals := 0
var ra2_fx_visuals := 0

# One persistent canvas item per shared cached material (C&C4 additive cache, Ra2Fx additive),
# plus per-instance transient canvas items (e.g. per-beam Cnc4LaserNode ShaderMaterial) GC'd cleanly.
var _glow_layers: Dictionary = {}        # Material -> RID
var _transient_layers: Dictionary = {}   # int(material_instance_id) -> {item: RID, mat: Material, used: bool}

func _glow_layer(canvas: Control, material: Material) -> RID:
	if not _glow_layers.has(material):
		var item := RenderingServer.canvas_item_create()
		RenderingServer.canvas_item_set_parent(item, canvas.get_canvas_item())
		RenderingServer.canvas_item_set_draw_behind_parent(item, true)
		RenderingServer.canvas_item_set_material(item, material.get_rid())
		_glow_layers[material] = item
	return _glow_layers[material]

func _transient_layer(canvas: Control, material: Material) -> RID:
	var mid := material.get_instance_id()
	if _transient_layers.has(mid):
		var rec: Dictionary = _transient_layers[mid]
		rec.used = true
		return rec.item
	var item := RenderingServer.canvas_item_create()
	RenderingServer.canvas_item_set_parent(item, canvas.get_canvas_item())
	RenderingServer.canvas_item_set_draw_behind_parent(item, true)
	RenderingServer.canvas_item_set_material(item, material.get_rid())
	_transient_layers[mid] = {"item": item, "mat": material, "used": true}
	return item

func clear_glows() -> void:
	for item in _glow_layers.values():
		RenderingServer.canvas_item_clear(item)
	for mid in _transient_layers.keys():
		var rec: Dictionary = _transient_layers[mid]
		if not bool(rec.used):
			RenderingServer.free_rid(rec.item)
			_transient_layers.erase(mid)
		else:
			RenderingServer.canvas_item_clear(rec.item)
			rec.used = false

func release_glows() -> void:
	for item in _glow_layers.values():
		RenderingServer.free_rid(item)
	_glow_layers.clear()
	for rec in _transient_layers.values():
		RenderingServer.free_rid(rec.item)
	_transient_layers.clear()

func draw(stage, canvas: Control, world) -> void:
	paths = 0
	rings = 0
	visuals = 0
	laser_visuals = 0
	projectile_visuals = 0
	ra3_fx_visuals = 0
	ra2_fx_visuals = 0
	# Only command endpoints belong in the preview, never navigation cells.
	var orders := Preview.routes(world, not world.paused)
	for order in orders:
		var points: PackedVector2Array = order.points
		var start: Vector3 = stage.world_2d_to_3d(points[0], true, 0.12)
		for i in range(1, points.size()):
			var end: Vector3 = stage.world_2d_to_3d(points[i], true, 0.12)
			var segment := project_segment(stage, start, end)
			start = end
			if segment.is_empty(): continue
			var ink := Preview.ATTACK_MOVE if order.attack_move else Preview.MOVE
			if i == 1 and order.attack: ink = Preview.ATTACK
			if orders.size() > 8: ink.a *= 0.65
			Preview.paint_segment(canvas, segment.a, segment.b, ink, segment.mark_target)
		if not order.attack: paths += 1
	for mark in world._order_marks:
		var fade := clampf(float(mark.t) / 0.75, 0.0, 1.0)
		var color := Color.SALMON if mark.kind == "attack" else GREEN
		if mark.kind == "attack_move": color = Preview.ATTACK_MOVE
		draw_ring(stage, canvas, mark.pos, 18.0 + (1.0 - fade) * 26.0, Color(color, fade))
	if world.command_mode=="ra3_crane_repair" and is_instance_valid(world.selected_building):
		draw_ring(stage,canvas,world.selected_building.global_position,preload("res://scripts/buildings/ra3_soviet_commands.gd").RANGE,GREEN)
	draw_projectiles(stage, canvas, world)
	draw_fx(stage, canvas, world.effects_root)
	var ra2_cnt := Ra3Stage2dFx.draw(self, stage, canvas, world)
	ra2_fx_visuals += ra2_cnt
	visuals += ra2_cnt
	var ra3_cnt := Ra3StageFx.draw(self, stage, canvas, world)
	ra3_fx_visuals += ra3_cnt
	visuals += ra3_cnt

# Clip each original leg independently. A clipped end is never a waypoint.
static func project_segment(stage, a: Vector3, b: Vector3) -> Dictionary:
	var cam: Camera3D = stage._camera_3d
	if cam == null: return {}
	var pose := cam.get_camera_transform()
	var forward := -pose.basis.z
	var da := forward.dot(a - pose.origin) - cam.near
	var db := forward.dot(b - pose.origin) - cam.near
	if da < 0.0 and db < 0.0: return {}
	if da < 0.0:
		a = a.lerp(b, da / (da - db))
	elif db < 0.0:
		b = b.lerp(a, db / (db - da))
	# Already clipped. A second behind-camera test can reject the near-plane
	# intersection after float rounding and return the offscreen sentinel.
	var rect: Rect2 = stage._vp_container.get_global_rect()
	var viewport_size: Vector2i = stage._viewport.size
	if viewport_size.x <= 0 or viewport_size.y <= 0: return {}
	var scale := rect.size / Vector2(viewport_size)
	var p := rect.position + cam.unproject_position(a) * scale
	var q := rect.position + cam.unproject_position(b) * scale
	if not p.is_finite() or not q.is_finite(): return {}
	# Bound the textured quad even for points projected far outside the viewport.
	var bounds := rect.grow(7.0)
	var delta := q - p
	var lo := 0.0
	var hi := 1.0
	for axis in 2:
		if delta[axis] == 0.0:
			if p[axis] < bounds.position[axis] or p[axis] > bounds.end[axis]: return {}
			continue
		var t0 := (bounds.position[axis] - p[axis]) / delta[axis]
		var t1 := (bounds.end[axis] - p[axis]) / delta[axis]
		lo = maxf(lo, minf(t0, t1))
		hi = minf(hi, maxf(t0, t1))
		if lo > hi: return {}
	return {"a": p + delta * lo, "b": q if hi == 1.0 else p + delta * hi,
		"mark_target": db >= 0.0 and rect.has_point(q)}

static var _ring_unit_circle: PackedVector2Array = PackedVector2Array()

static func _get_ring_unit_circle() -> PackedVector2Array:
	if _ring_unit_circle.is_empty():
		_ring_unit_circle.resize(65)
		for i in 65:
			_ring_unit_circle[i] = Vector2.from_angle(TAU * float(i) / 64.0)
	return _ring_unit_circle

static func surface(stage, point: Vector2, lift := 0.12) -> Vector2:
	return stage.world_3d_to_screen(stage.world_2d_to_3d(point, true, lift))

static func _project_dir_2d(stage, origin_3d: Vector3, world_dir: Vector2) -> Vector2:
	var d2 := world_dir.rotated(-Iso.ANGLE)
	var d3 := Vector3(d2.x, 0.0, d2.y)
	var p0: Vector2 = stage.world_3d_to_screen(origin_3d)
	var p1: Vector2 = stage.world_3d_to_screen(origin_3d + d3)
	return p1 - p0

func draw_ring(stage, canvas: Control, center: Vector2, radius: float, color := GREEN) -> void:
	var cam: Camera3D = stage._camera_3d
	if cam == null or stage._vp_container == null or stage._viewport == null:
		return
	var center_xz: Vector2 = stage.world_2d_to_3d_xz(center)
	var r3 := radius / maxf(0.01, float(stage.world_px_per_3d))
	var water_y: float = float(stage.water_y_3d)
	var vp_rect: Rect2 = stage._vp_container.get_global_rect()
	var vp_size: Vector2i = stage._viewport.size
	var has_scale := vp_size.x > 0 and vp_size.y > 0
	var vp_scale := vp_rect.size / Vector2(vp_size) if has_scale else Vector2.ONE
	var vp_pos := vp_rect.position if has_scale else Vector2.ZERO
	var unit_pts := _get_ring_unit_circle()
	var line := PackedVector2Array()
	var outline_col := Color(0.02, 0.08, 0.03, color.a * 0.75)
	var drew := false
	for i in 65:
		var u := unit_pts[i]
		var px := center_xz.x + u.x * r3
		var pz := center_xz.y + u.y * r3
		var gy := maxf(float(stage.get_height_at(px, pz)), water_y) + 0.12
		var p3 := Vector3(px, gy, pz)
		if cam.is_position_behind(p3):
			if line.size() >= 2:
				canvas.draw_polyline(line, outline_col, 4.0, true)
				canvas.draw_polyline(line, color, 2.0, true)
				drew = true
			line.clear()
			continue
		var vp_p := cam.unproject_position(p3)
		line.append(vp_pos + vp_p * vp_scale if has_scale else vp_p)
	if line.size() >= 2:
		canvas.draw_polyline(line, outline_col, 4.0, true)
		canvas.draw_polyline(line, color, 2.0, true)
		drew = true
	if drew:
		rings += 1

static func pixel_scale(stage, point: Vector2) -> float:
	var p: Vector3 = stage.world_2d_to_3d(point, true)
	return stage.world_3d_to_screen(p).distance_to(stage.world_3d_to_screen(p + stage._camera_3d.global_basis.x)) / stage.world_px_per_3d

func beam(stage, canvas: Control, a: Vector2, b: Vector2, color: Color, width: float) -> void:
	if stage.battle.fog != null:
		var steps := maxi(1, ceili(a.distance_to(b) / (stage.battle.fog.CELL * 0.25)))
		var first := -1
		for i in steps + 1:
			var point := a.lerp(b, float(i) / steps)
			if stage.battle.position_visible_to("ally", point):
				if first < 0: first = i
			else:
				if first >= 0 and i - first > 1:
					_draw_beam(stage, canvas, a.lerp(b, float(first) / steps), a.lerp(b, float(i - 1) / steps), color, width)
				first = -1
		if first >= 0 and first < steps:
			_draw_beam(stage, canvas, a.lerp(b, float(first) / steps), b, color, width)
		return
	_draw_beam(stage, canvas, a, b, color, width)

func _draw_beam(stage, canvas: Control, a: Vector2, b: Vector2, color: Color, width: float) -> void:
	var start := surface(stage, a, 1.8)
	var end := surface(stage, b, 1.25)
	canvas.draw_line(start, end, Color(color, color.a * 0.4), width * 2.5, true)
	canvas.draw_line(start, end, color.lightened(0.35), width, true)
	visuals += 1

func _draw_cnc4_laser(stage, canvas: Control, fx: NativeFx.Cnc4LaserNode) -> void:
	if fx._mat == null or fx._tex1 == null:
		return
	var vis_a: bool = stage.battle.position_visible_to("ally", fx._sight_from)
	var vis_b: bool = stage.battle.position_visible_to("ally", fx._sight_to)
	if not vis_a and not vis_b:
		return
	var end_2d: Vector2 = fx.global_position + fx._world_delta
	var p0_3d: Vector3
	if fx.sky_lift > 0.0:
		p0_3d = stage.world_2d_to_3d(fx._sight_from, true, fx.sky_lift)
	elif fx.anchor_actor_id != 0:
		var pose: Transform3D = stage.actor_muzzle_pose_3d(fx.anchor_actor_id, fx.anchor_bone, fx.anchor_barrel)
		p0_3d = pose.origin if pose != Transform3D.IDENTITY else stage.world_2d_to_3d(fx.global_position, true, 1.8)
	else:
		p0_3d = stage.world_2d_to_3d(fx.global_position, true, 1.8)
	var p1_3d: Vector3 = stage.world_2d_to_3d(end_2d, true, fx.target_lift)
	if stage._camera_3d != null:
		var cam: Camera3D = stage._camera_3d
		var b0 := cam.is_position_behind(p0_3d)
		var b1 := cam.is_position_behind(p1_3d)
		if b0 and b1:
			return
		if b0 or b1:
			var cam_pos := cam.global_position
			var cam_fwd := -cam.global_transform.basis.z
			var d0 := (p0_3d - cam_pos).dot(cam_fwd)
			var d1 := (p1_3d - cam_pos).dot(cam_fwd)
			var near_z := maxf(0.6, cam.near + 0.25)
			var denom := d1 - d0
			if absf(denom) < 0.001:
				return
			var t_clip := clampf((near_z - d0) / denom, 0.0, 1.0)
			var clipped := p0_3d.lerp(p1_3d, t_clip)
			if b0:
				p0_3d = clipped
			else:
				p1_3d = clipped
	var p0: Vector2 = stage.world_3d_to_screen(p0_3d)
	var p1: Vector2 = stage.world_3d_to_screen(p1_3d)
	var mid_2d := fx.global_position.lerp(end_2d, 0.5)
	var scale := pixel_scale(stage, mid_2d)
	var item := _transient_layer(canvas, fx._mat)
	fx.draw_projected(item, p0, p1, scale)
	visuals += 1
	laser_visuals += 1

# 透视战场的塔身是面向相机的贴图。把球心映射到实际绘制矩形，避免将高度当作地面距离。
static func coil_screen_point(stage, id: int) -> Vector2:
	var rec: Dictionary = stage._building_proxies.get(id, {})
	if rec.is_empty() or not rec.has("body_art"): return Vector2.INF
	var bounds: Rect2 = stage._proxy_billboard_rect(rec)
	var size := RA2Art.frame_size(rec.body_art)
	if not bounds.has_area() or size.x <= 0 or size.y <= 0: return Vector2.INF
	var point := preload("res://scripts/units/tesla_support.gd").sphere_pixel(rec.body_frame)
	return bounds.position + bounds.size * (point / size)

static func charger_screen_point(stage, id: int) -> Vector2:
	var rec: Dictionary = stage._unit_proxies.get(id, {})
	if rec.is_empty() or not rec.has("body_art") or not is_instance_id_valid(id): return Vector2.INF
	var unit := instance_from_id(id) as Unit
	if unit == null or unit.unit_id != "SHK": return Vector2.INF
	var bounds: Rect2 = stage._proxy_billboard_rect(rec)
	var points: Array = unit._weapon_art.get("muzzles", [])
	if not bounds.has_area() or points.is_empty(): return Vector2.INF
	var facing: int = stage._projected_facing(rec.root.position, stage.unit_visual_turret(unit), rec.body_art, unit._ra2_facings)
	if facing < 0 or facing >= points.size(): return Vector2.INF
	var pixel := Vector2(points[facing][0], points[facing][1])
	return bounds.position + bounds.size * (pixel / RA2Art.frame_size(rec.body_art))

static func projected_strands(stage, fx: Effects.ElectricBolt) -> Array[PackedVector2Array]:
	var start_shift := Vector2.ZERO
	var end_shift := Vector2.ZERO
	if fx.coil_id != 0:
		var sphere := coil_screen_point(stage, fx.coil_id)
		if fx.charger_id != 0:
			var muzzle := charger_screen_point(stage, fx.charger_id)
			if muzzle.is_finite(): start_shift = muzzle - surface(stage, fx.from, 1.6)
			if sphere.is_finite(): end_shift = sphere - surface(stage, fx.to, 1.6)
		elif sphere.is_finite():
			start_shift = sphere - surface(stage, fx.from, 1.6)
	var result: Array[PackedVector2Array] = []
	for i in fx.strands.size():
		var strand: PackedVector2Array = fx.strands[i]
		var pts := PackedVector2Array()
		for j in strand.size():
			var point := surface(stage, fx.global_position + strand[j], 1.6)
			if fx.coil_id != 0:
				point += start_shift.lerp(end_shift, float(j) / (strand.size() - 1))
			pts.append(point)
		result.append(pts)
	return result

func _draw_electric_bolt(stage, canvas: Control, fx: Effects.ElectricBolt) -> void:
	if not stage.battle.position_visible_to("ally", fx.sight_from) and not stage.battle.position_visible_to("ally", fx.sight_to):
		return
	var opacity := clampf(1.0 - fx.t / maxf(0.01, fx.duration), 0.0, 1.0)
	if opacity <= 0.01:
		return
	if fx.strands.is_empty():
		beam(stage, canvas, fx.from, fx.to, Color(fx.color, opacity), fx.thickness)
		return
	var strands := projected_strands(stage, fx)
	for i in strands.size():
		var pts := strands[i]
		if pts.size() < 2: continue
		var tint := Color(0.99, 0.99, 0.99, opacity) if i == 2 else Color(fx.color, opacity)
		canvas.draw_polyline(pts, Color(tint.r, tint.g, tint.b, opacity * 0.35), fx.thickness * 2.4, true)
		canvas.draw_polyline(pts, tint, maxf(1.2, fx.thickness), true)
	visuals += 1

func _draw_effects_beam(stage, canvas: Control, fx: Effects.Beam) -> void:
	if not stage.battle.position_visible_to("ally", fx.sight_from) and not stage.battle.position_visible_to("ally", fx.sight_to):
		return
	var k := clampf(1.0 - fx.t / maxf(0.01, fx.duration), 0.0, 1.0)
	if k <= 0.01:
		return
	if fx.kind == "tesla" and fx._jag.size() >= 2:
		var pts := PackedVector2Array()
		for p in fx._jag:
			pts.append(surface(stage, p, 1.6))
		canvas.draw_polyline(pts, Color(fx.color.r, fx.color.g, fx.color.b, 0.32 * k), fx.thickness * 3.2, true)
		canvas.draw_polyline(pts, Color(1.0, 1.0, 1.0, 0.60 * k), fx.thickness * 1.5, true)
		canvas.draw_polyline(pts, Color(fx.color.r, fx.color.g, fx.color.b, k), fx.thickness, true)
		visuals += 1
		return
	if fx.kind == "rail":
		var p0 := surface(stage, fx.from, 1.6)
		var p1 := surface(stage, fx.to, 1.3)
		var span := p1 - p0
		var dist := span.length()
		if dist > 1.0:
			var dir := span / dist
			var nrm := dir.orthogonal()
			canvas.draw_line(p0, p1, Color(fx.color, k * 0.8), fx.thickness * 0.6, true)
			var step := 9.0
			var d := 0.0
			while d < dist:
				var c := p0 + dir * d
				var spread := nrm * (2.0 + (1.0 - k) * 4.0)
				canvas.draw_line(c - spread, c + spread, Color(fx.color, k * 0.5), 1.2, true)
				d += step
			visuals += 1
		return
	if fx.kind == "rad":
		var p0 := surface(stage, fx.from, 1.6)
		var p1 := surface(stage, fx.to, 1.3)
		var span := p1 - p0
		var n := maxi(2, int(span.length() / 16.0))
		canvas.draw_line(p0, p1, Color(fx.color.r, fx.color.g, fx.color.b, 0.30 * k), fx.thickness * 2.2)
		for i in n + 1:
			var f := float(i) / float(n)
			canvas.draw_circle(p0 + span * f, fx.thickness * 0.75, Color(fx.color.r, fx.color.g, fx.color.b, k))
		visuals += 1
		return
	beam(stage, canvas, fx.from, fx.to, Color(fx.color.r, fx.color.g, fx.color.b, fx.color.a * k), fx.thickness)

func _draw_projected_trail(stage, canvas: Control, points: Array[Vector2], trail_kind: String, color: Color, decrement: float, tail_color: Color, fade_ticks := 0.0) -> void:
	if points.size() < 2 or trail_kind.is_empty():
		return
	var fog_check: bool = stage.battle.fog != null
	if trail_kind == "line":
		var remaining := 1.0 / maxf(0.001, decrement) - fade_ticks
		if remaining <= 0.0:
			return
		var first := maxi(0, points.size() - 1 - ceili(remaining))
		var run := PackedVector2Array()
		var halo := PackedColorArray()
		var core := PackedColorArray()
		for i in range(first, points.size()):
			if fog_check and not stage.battle.position_visible_to("ally", points[i]):
				if run.size() >= 2:
					canvas.draw_polyline_colors(run, halo, 3.0, true)
					canvas.draw_polyline_colors(run, core, 1.3, true)
				run.clear(); halo.clear(); core.clear()
				continue
			var sp := surface(stage, points[i], 1.5)
			if not run.is_empty() and run[-1].is_equal_approx(sp):
				continue
			run.append(sp)
			var age := float(points.size() - 1 - i) + fade_ticks
			var alpha := clampf(1.0 - age * decrement, 0.0, 1.0)
			halo.append(Color(color, alpha * 0.22))
			core.append(Color(color, alpha * 0.90))
		if run.size() >= 2:
			canvas.draw_polyline_colors(run, halo, 3.0, true)
			canvas.draw_polyline_colors(run, core, 1.3, true)
		return
	for i in range(1, points.size()):
		var age := float(points.size() - i - 1) + fade_ticks
		var alpha := clampf(1.0 - age * decrement, 0.0, 1.0)
		if alpha <= 0.0:
			continue
		if fog_check and not stage.battle.position_visible_to("ally", points[i]):
			continue
		var a := surface(stage, points[i - 1], 1.4)
		var b := surface(stage, points[i], 1.4)
		match trail_kind:
			"wake":
				canvas.draw_line(a, b, Color(0.65, 0.85, 1.0, alpha * 0.42), 2.0, true)
			"smoke":
				if i % 2 == 0:
					canvas.draw_circle(b, 2.0 + age * 0.14, Color(0.68, 0.68, 0.70, alpha * 0.45))
			"fallback":
				if age < 6.0:
					canvas.draw_circle(b, 2.0, Color(tail_color, (1.0 - age / 6.0) * 0.45))

func draw_projectiles(stage, canvas: Control, world) -> void:
	var proot = world.projectiles_root if is_instance_valid(world) else null
	if proot == null:
		return
	for node in proot.get_children():
		if not is_instance_valid(node) or node.is_queued_for_deletion() or not node.visible:
			continue
		if node is ProjTail:
			var pt := node as ProjTail
			_draw_projected_trail(stage, canvas, pt.points, "line", pt.color, pt.decrement, pt.color, pt.age * 15.0)
			visuals += 1
			projectile_visuals += 1
			continue
		if not (node is Projectile):
			continue
		var pr := node as Projectile
		if not stage.battle.position_visible_to("ally", pr.global_position):
			continue
		if pr.is_sonic:
			var endpoint: Vector2 = pr.target.global_position if is_instance_valid(pr.target) else pr.target_point
			var a := surface(stage, pr._sonic_origin, 1.2)
			var b := surface(stage, pr.global_position, 1.2)
			var span := b - a
			if span.length_squared() > 4.0:
				var perp := span.normalized().orthogonal() * (10.0 * pixel_scale(stage, pr.global_position))
				var s_pts := PackedVector2Array([a - perp * 0.4, b - perp, b + perp, a + perp * 0.4])
				canvas.draw_polygon(s_pts, PackedColorArray([Color(0.55, 0.90, 1.0, 0.15), Color(0.80, 0.96, 1.0, 0.55), Color(0.80, 0.96, 1.0, 0.55), Color(0.55, 0.90, 1.0, 0.15)]))
				visuals += 1
				projectile_visuals += 1
			continue
		if pr.ra2_inviso or not str(pr.cnc4_fx).is_empty() or pr.splinters.has("ra3_sov_fx") or pr.splinters.has("ra3_hit_delay") or pr.splinters.has("soviet_round") or pr.splinters.has("ra3_expansion"):
			continue
		# Draw real RA2/YR trail + SHP sprite (e.g. IFV DRAGON missile, 120MM tank shell, V3, SUBT, ZBOMB)
		var trail_kind := ProjVisual.kind(pr)
		if not trail_kind.is_empty() and not pr._trail.is_empty():
			var art := ProjVisual.spec(pr.ra2_image)
			var tcol: Color = GameData._ra2_rgb(art.get("LineTrailColor", "216,216,255"))
			var tdec := maxf(1.0, float(art.get("LineTrailColorDecrement", 12))) / 255.0
			var tpts: Array[Vector2] = pr._trail.duplicate()
			tpts.append(pr.global_position)
			_draw_projected_trail(stage, canvas, tpts, trail_kind, tcol, tdec, pr.tail_color)
		var lift_3d := 1.4 + maxf(0.0, pr.presentation_lift(1.0) / maxf(0.01, float(stage.world_px_per_3d)))
		var p3: Vector3 = stage.world_2d_to_3d(pr.global_position, true, lift_3d)
		var sp: Vector2 = stage.world_3d_to_screen(p3)
		var sc := pixel_scale(stage, pr.global_position)
		if pr.splinters.get("bomb_drop", false) or pr.ra2_image == "SUBT":
			var model := RA2Art.art("SUBT" if pr.ra2_image == "SUBT" else "ZBOMB")
			var tex: Texture2D = model.get("detail_tex") if model.get("detail_tex") != null else model.get("tex")
			if tex != null:
				var fsz := RA2Art.frame_size(model) * sc
				var count := maxi(1, int(model.get("facings", 1)))
				var dir_s := _project_dir_2d(stage, p3, pr._heading)
				var frame := posmod(RA2Art.screen_facing(dir_s.x, dir_s.y, count) + int(model.get("facing_offset", 0)), count)
				var src := RA2Art.src_rect(model, frame)
				var dsc := float(model.get("detail_scale", 2.0 if model.get("detail_tex") != null else 1.0))
				if dsc != 1.0:
					src = Rect2(src.position * dsc, src.size * dsc)
				canvas.draw_texture_rect_region(tex, Rect2(sp - fsz * 0.5, fsz), src)
				visuals += 1
				projectile_visuals += 1
			continue
		if not str(pr.ra2_image).is_empty():
			var m: Dictionary = RA2Art.fx(pr.ra2_image)
			var tex: Texture2D = m.get("tex")
			if tex != null:
				var count := maxi(1, int(m.get("count", 1)))
				var frame := 0
				if count >= 32 and GameData._ra2_flag(ProjVisual.spec(pr.ra2_image).get("Rotates")):
					var dir_s := _project_dir_2d(stage, p3, pr._heading)
					frame = posmod(int(round((-dir_s.angle() - PI * 0.5) * 32.0 / TAU)), 32)
				var dim: Vector2 = m.get("cell", Vector2(16, 16)) * sc * 1.15
				var src: Rect2 = RA2Art.fx_rect(m, frame)
				canvas.draw_texture_rect_region(tex, Rect2(sp - dim * 0.5, dim), src)
				visuals += 1
				projectile_visuals += 1

func draw_fx(stage, canvas: Control, root: Node) -> void:
	if not is_instance_valid(root): return
	for fx in root.get_children():
		if not fx is Node2D or not fx.visible or fx.is_queued_for_deletion(): continue
		if fx is NativeFx.Cnc4FxLayer:
			draw_fx(stage, canvas, fx)
			continue
		if fx is RifleBatch:
			var ritem := _glow_layer(canvas, fx.material) if fx.material != null else RID()
			for e in fx.entries:
				if not e.visible or not stage.battle.position_visible_to("ally", e.point): continue
				var size: Vector2 = e.anim.cell * e.scale * pixel_scale(stage, e.point)
				var dst := Rect2(surface(stage, e.point, 1.0) - size * 0.5, size)
				var src := RA2Art.fx_rect(e.anim, e.frame)
				if ritem.is_valid():
					RenderingServer.canvas_item_add_texture_rect_region(ritem, dst, e.anim.tex.get_rid(), src, Color.WHITE)
				else:
					canvas.draw_texture_rect_region(e.anim.tex, dst, src)
				visuals += 1
			continue
		if fx is Effects.ElectricBolt:
			_draw_electric_bolt(stage, canvas, fx)
			continue
		if fx is Effects.Beam:
			_draw_effects_beam(stage, canvas, fx)
			continue
		if fx is NativeFx.Cnc4LaserNode:
			_draw_cnc4_laser(stage, canvas, fx)
			continue
		if fx is Ra3Stage2dFx.YrVehicleDebris or fx is Ra3Stage2dFx.YrMagneticWave or fx is Ra3Stage2dFx.DiskDrain.DiskRayFx or fx is Ra3Stage2dFx.CommandoShotFx:
			var multi_n := Ra3Stage2dFx.draw_effect_node(self, stage, canvas, stage.battle, fx)
			if multi_n > 0:
				ra2_fx_visuals += multi_n
				visuals += multi_n
			continue
		var point: Vector2 = fx.global_position
		if not stage.battle.position_visible_to("ally", point): continue
		var scale := pixel_scale(stage, point)
		var screen := surface(stage, point, 1.0)
		if fx is NativeFx.Cnc4FlipSprite:
			var item := _glow_layer(canvas, fx.material) if fx.material != null else canvas.get_canvas_item()
			var angle_delta := 0.0
			if fx.hunter_id != 0:
				var bore: Transform3D = stage.actor_muzzle_pose_3d(fx.hunter_id, fx.anchor_bone, fx.anchor_barrel)
				if bore != Transform3D.IDENTITY:
					var tip: Vector2 = stage.world_3d_to_screen(bore.origin)
					var forward: Vector2 = _project_dir_2d(stage, bore.origin, fx.world_dir) if not fx.world_dir.is_zero_approx() else (stage.world_3d_to_screen(bore.origin + bore.basis.x.normalized()) - tip)
					if forward.length_squared() > 0.0001:
						screen = tip + forward.normalized() * fx.bore_distance * scale
						angle_delta = forward.angle() - fx.bore_angle
					else:
						screen = tip
			elif not fx.world_dir.is_zero_approx():
				var p3: Vector3 = stage.world_2d_to_3d(point, true, 1.0)
				var f2 := _project_dir_2d(stage, p3, fx.world_dir)
				if f2.length_squared() > 0.0001:
					angle_delta = f2.angle() - fx.bore_angle
			fx.draw_projected(item, screen, scale, angle_delta)
		elif fx is NativeFx.Cnc4HealRing:
			var k := clampf(fx._age / maxf(0.05, fx._dur), 0.0, 1.0)
			var r := lerpf(fx._radius * 0.25, fx._radius, 1.0 - pow(1.0 - k, 2.0))
			var a: float = fx._col.a * (1.0 - k)
			draw_ring(stage, canvas, point, r, Color(fx._col.r, fx._col.g, fx._col.b, a))
			draw_ring(stage, canvas, point, r * 0.72, Color(fx._col.r, fx._col.g, fx._col.b, a * 0.45))
		elif fx is Cnc4GdiFx.Cnc4MissPopupNode:
			var km := clampf(fx._age / fx._DUR, 0.0, 1.0)
			var am := 1.0 if km < 0.55 else clampf(1.0 - (km - 0.55) / 0.45, 0.0, 1.0)
			var mp := surface(stage, point, 2.4) + Vector2(-18.0, (-18.0 - km * 26.0) * scale)
			var font := ThemeDB.fallback_font
			canvas.draw_string(font, mp + Vector2(1.0, 1.0), "MISS", HORIZONTAL_ALIGNMENT_CENTER, 38.0, 13, Color(0.05, 0.08, 0.14, am * 0.85))
			canvas.draw_string(font, mp, "MISS", HORIZONTAL_ALIGNMENT_CENTER, 38.0, 13, Color(0.86, 0.92, 1.0, am))
		elif fx is Cnc4GdiFx.Cnc4ArcOrdnanceNode:
			var lift_3d := maxf(0.4, fx.current_lift() / maxf(0.01, float(stage.world_px_per_3d)))
			var sp_arc := surface(stage, point, lift_3d)
			fx.draw_projected(canvas, sp_arc, scale)
		elif fx is Effects.FloatText:
			var kt := clampf(1.0 - fx.t / maxf(0.01, fx.duration), 0.0, 1.0)
			var tp: Vector2 = surface(stage, point, 2.4) + fx.art_offset * scale + Vector2(-10.0, -14.0 * scale)
			var font_t := ThemeDB.fallback_font
			canvas.draw_string(font_t, tp + Vector2(1.0, 1.0), fx.text, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color(0.0, 0.0, 0.0, kt * 0.8))
			canvas.draw_string(font_t, tp, fx.text, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color(fx.color.r, fx.color.g, fx.color.b, kt))
		elif fx is Effects.IronDeflectRing:
			var ki := clampf(fx.t / maxf(0.01, fx.duration), 0.0, 1.0)
			var fi := 1.0 - ki
			var ri: float = fx.max_radius * (0.42 + (1.0 - pow(1.0 - ki, 2.2)) * 0.72) * scale
			canvas.draw_arc(screen, ri, 0.0, TAU, 28, Color(1.0, 0.16, 0.12, 0.88 * fi), 2.8 * fi + 1.0, true)
			canvas.draw_arc(screen, ri * 0.65, 0.0, TAU, 24, Color(1.0, 0.58, 0.44, 0.75 * fi), 1.8 * fi + 0.6, true)
		elif fx is Cnc4DropPod3D and fx.viewport != null:
			var da := 1.0 if fx._age <= fx.TOTAL_SECONDS - 0.60 else clampf((fx.TOTAL_SECONDS - fx._age) / 0.60, 0.0, 1.0)
			var origin_y: float = fx.FRAME_SIZE.y * 0.5 + fx.CAM_Y_FOCUS * sqrt(0.75) * 1.5
			var drect := Rect2(surface(stage, point, 0.0) + Vector2(-fx.FRAME_SIZE.x * 0.5, -origin_y + 22.0) * scale, fx.FRAME_SIZE * scale)
			canvas.draw_texture_rect(fx.viewport.get_texture(), drect, false, Color(1.0, 1.0, 1.0, da))
		elif fx is Ra3Wreck and fx.viewport != null:
			var debris_rect := Rect2(surface(stage,point,0.2)+fx.rect.position*scale,fx.rect.size*scale)
			canvas.draw_texture_rect(fx.viewport.get_texture(),debris_rect,false,Color(1,1,1,fx.opacity()))
		elif fx is NativeDebris and fx._viewport != null:
			var wf := 1.0 if fx._age < fx._life * 0.75 else clampf(1.0 - (fx._age - fx._life * 0.75) / maxf(0.1, fx._life * 0.25), 0.0, 1.0)
			var wrect := Rect2(surface(stage, point, 0.2) + fx._rect.position * scale, fx._rect.size * scale)
			canvas.draw_texture_rect(fx._viewport.get_texture(), wrect, false, Color(0.68, 0.65, 0.62, wf))
		elif (fx is NativeFx.Cnc4UnitDeathNode or fx is NativeFx.Cnc4BuildingDeathNode) and fx._model != null and fx._model.viewport != null:
			if fx is NativeFx.Cnc4UnitDeathNode and fx._stage_3d_rendered:
				continue
			if fx is NativeFx.Cnc4UnitDeathNode and fx._model.has_method("sync_death_yaw"):
				fx._model.sync_death_yaw(fx._heading, stage.cam_yaw)
			var dr: Rect2 = fx._model.draw_rect
			var dpos := surface(stage, point, 0.2) + dr.position * scale
			var dtint: Color = fx.render_tint() if fx.has_method("render_tint") else Color(0.65, 0.62, 0.58, 0.92)
			canvas.draw_texture_rect(fx._model.viewport.get_texture(), Rect2(dpos, dr.size * scale), false, dtint)
		elif fx is Ra2Fx and fx.anim.get("tex") != null:
			var dim: Vector2 = fx.anim.cell * fx.node_scale * scale
			var dst := Rect2(screen + fx.draw_offset * scale - dim * 0.5, dim)
			var src := RA2Art.fx_rect(fx.anim, fx.frame)
			if src.size == Vector2.ZERO and fx.anim.cell != Vector2.ZERO:
				src = Rect2(Vector2.ZERO, fx.anim.cell)
			if fx.material != null:
				var ritem := _glow_layer(canvas, fx.material)
				RenderingServer.canvas_item_add_texture_rect_region(ritem, dst, fx.anim.tex.get_rid(), src, fx.tint)
			else:
				canvas.draw_texture_rect_region(fx.anim.tex, dst, src, fx.tint)
			ra2_fx_visuals += 1
		elif fx is Effects.Sparks:
			var k_s := clampf(1.0 - float(fx.t) / maxf(0.01, fx.duration), 0.0, 1.0)
			var spread := (1.0 + (1.0 - k_s) * 1.6) * scale
			for i in fx._dirs.size():
				var a: Vector2 = fx._dirs[i] * fx._lens[i] * spread
				canvas.draw_line(screen + a * 0.25, screen + a, Color(fx.color.r, fx.color.g, fx.color.b, k_s), 1.6 * k_s + 0.6, true)
			ra2_fx_visuals += 1
		elif fx is Effects.Impact:
			var k_i := clampf(float(fx.t) / maxf(0.01, fx.duration), 0.0, 1.0)
			var r_i := maxf(1.0, fx.max_radius * (0.35 + k_i * 0.65) * scale)
			canvas.draw_arc(screen, r_i, 0.0, TAU, 18, Color(fx.color.r, fx.color.g, fx.color.b, 1.0 - k_i), 2.0, true)
			canvas.draw_circle(screen, maxf(1.0, fx.max_radius * 0.5 * (1.0 - k_i) * scale), Color(fx.color.r, fx.color.g, fx.color.b, 0.35 * (1.0 - k_i)))
			ra2_fx_visuals += 1
		elif fx is Effects.Flash:
			var k_f := clampf(float(fx.t) / maxf(0.01, fx.duration), 0.0, 1.0)
			var pos_f: Vector2 = screen + fx.visual_offset * scale
			var r_f := maxf(1.0, fx.max_radius * (0.5 + k_f * 0.5) * scale)
			canvas.draw_circle(pos_f, r_f, Color(fx.color.r, fx.color.g, fx.color.b, 0.42 * (1.0 - k_f)))
			canvas.draw_circle(pos_f, r_f * 0.45, Color(1.0, 1.0, 1.0, 0.50 * (1.0 - k_f)))
			ra2_fx_visuals += 1
		else:
			var ra2_n := Ra3Stage2dFx.draw_effect_node(self, stage, canvas, stage.battle, fx)
			if ra2_n > 0:
				ra2_fx_visuals += ra2_n
				visuals += ra2_n
				continue
			var ra3_n := Ra3StageFx.draw_effect_node(self, stage, canvas, stage.battle, fx)
			if ra3_n > 0:
				ra3_fx_visuals += ra3_n
				visuals += ra3_n
			continue
		visuals += 1
