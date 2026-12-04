extends RefCounted
const NativeDebris = preload("res://scripts/render/native_debris.gd")
const NativeFx = preload("res://scripts/render/native_fx.gd")

const Preview = preload("res://scripts/world/movement_order_preview.gd")
const RifleBatch = preload("res://scripts/core/rifle_fx_batch.gd")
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
	# On the 3D stage, resolve actor endpoints directly in 3D space instead of
	# projecting 2D isometric art_center() offsets onto the terrain plane.
	var orders := Preview.routes(world, not world.paused, false)
	var actor_points_3d := {}
	for order in orders:
		var points: PackedVector2Array = order.points
		var actors: Array = order.get("actors", [])
		var first_actor: Node = actors[0] if not actors.is_empty() else null
		var ground_origin := not bool(order.attack)
		var start: Vector3 = _order_point_3d(stage, first_actor, points[0], ground_origin, actor_points_3d)
		for i in range(1, points.size()):
			var pt_actor: Node = actors[i] if i < actors.size() else null
			var end: Vector3 = _order_point_3d(stage, pt_actor, points[i], false, actor_points_3d)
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

static func _order_point_3d(stage, actor: Node, fallback_2d: Vector2, ground_origin: bool, cache: Dictionary) -> Vector3:
	if actor == null or not is_instance_valid(actor):
		return stage.world_2d_to_3d(fallback_2d, true, 0.12)
	if ground_origin:
		return stage.actor_order_point_3d(actor, fallback_2d, true)
	var aid := actor.get_instance_id()
	if cache.has(aid):
		return cache[aid]
	var pt: Vector3 = stage.actor_order_point_3d(actor, fallback_2d, false)
	cache[aid] = pt
	return pt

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

func draw_dashed_ring(stage, canvas: Control, center: Vector2, radius: float, color := GREEN, width := 2.0) -> void:
	var cam: Camera3D = stage._camera_3d
	if cam == null or stage._vp_container == null or stage._viewport == null or radius <= 0.5:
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
	var outline_col := Color(0.015, 0.035, 0.045, color.a * 0.55)
	var drew := false
	for i in range(0, 64, 2):
		var u0 := unit_pts[i]
		var u1 := unit_pts[i + 1]
		var p0 := Vector3(center_xz.x + u0.x * r3, maxf(float(stage.get_height_at(center_xz.x + u0.x * r3, center_xz.y + u0.y * r3)), water_y) + 0.12, center_xz.y + u0.y * r3)
		var p1 := Vector3(center_xz.x + u1.x * r3, maxf(float(stage.get_height_at(center_xz.x + u1.x * r3, center_xz.y + u1.y * r3)), water_y) + 0.12, center_xz.y + u1.y * r3)
		if cam.is_position_behind(p0) or cam.is_position_behind(p1):
			continue
		var s0 := cam.unproject_position(p0)
		var s1 := cam.unproject_position(p1)
		if has_scale:
			s0 = vp_pos + s0 * vp_scale
			s1 = vp_pos + s1 * vp_scale
		var seg := PackedVector2Array([s0, s1])
		canvas.draw_polyline(seg, outline_col, width + 1.8, true)
		canvas.draw_polyline(seg, color, width, true)
		drew = true
	if drew:
		rings += 1

func draw_disc(stage, canvas: Control, center: Vector2, radius: float, fill_color: Color, outline_color: Color = Color.TRANSPARENT, width: float = 2.2) -> void:
	var cam: Camera3D = stage._camera_3d
	if cam == null or stage._vp_container == null or stage._viewport == null or radius <= 0.5:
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
	var poly := PackedVector2Array()
	var all_front := true
	for i in 64:
		var u := unit_pts[i]
		var px := center_xz.x + u.x * r3
		var pz := center_xz.y + u.y * r3
		var gy := maxf(float(stage.get_height_at(px, pz)), water_y) + 0.14
		var p3 := Vector3(px, gy, pz)
		if cam.is_position_behind(p3):
			all_front = false
			break
		var vp_p := cam.unproject_position(p3)
		poly.append(vp_pos + vp_p * vp_scale if has_scale else vp_p)
	if all_front and poly.size() >= 3:
		if fill_color.a > 0.004:
			canvas.draw_colored_polygon(poly, fill_color)
		if outline_color.a > 0.004:
			var closed := poly.duplicate()
			closed.append(poly[0])
			canvas.draw_polyline(closed, Color(0.02, 0.06, 0.04, outline_color.a * 0.65), width + 1.8, true)
			canvas.draw_polyline(closed, outline_color, width, true)
		rings += 1
	elif outline_color.a > 0.004:
		draw_ring(stage, canvas, center, radius, outline_color)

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
	if rec.is_empty():
		return Vector2.INF
	if rec.has("ra2_3d"):
		var orb_w := Ra2Building3DStage.muzzle_world_pos(rec.ra2_3d)
		if orb_w.is_finite():
			return stage.world_3d_to_screen(orb_w)
	if not rec.has("body_art"): return Vector2.INF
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
	if fx.has_meta(&"stage_a"):
		start_shift = stage.world_3d_to_screen(fx.get_meta(&"stage_a")) - surface(stage, fx.from, 1.6)
		end_shift = stage.world_3d_to_screen(fx.get_meta(&"stage_b")) - surface(stage, fx.to, 1.6)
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
			if fx.coil_id != 0 or fx.has_meta(&"stage_a"):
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

func draw_projectiles(stage, _canvas: Control, _world) -> void:
	var legacy = stage.projectile_layer.legacy
	projectile_visuals += legacy.shots
	ra2_fx_visuals += legacy.flashes
	visuals += legacy.shots + legacy.flashes

func _draw_drop_ra3_map(stage, canvas: Control, fx, point: Vector2, scale: float) -> void:
	var da: float = 1.0 if fx._age <= fx.TOTAL_SECONDS - 0.60 else clampf((fx.TOTAL_SECONDS - fx._age) / 0.60, 0.0, 1.0)
	var origin_y: float = fx.FRAME_SIZE.y * 0.5 + fx.CAM_Y_FOCUS * sqrt(0.75) * 1.5
	var drect := Rect2(surface(stage, point, 0.0) + Vector2(-fx.FRAME_SIZE.x * 0.5, -origin_y + 22.0) * scale, fx.FRAME_SIZE * scale)
	canvas.draw_texture_rect(fx.viewport.get_texture(), drect, false, Color(1.0, 1.0, 1.0, da))

func _draw_wreck_ra3_map(stage, canvas: Control, fx, point: Vector2, scale: float) -> void:
	var debris_rect := Rect2(surface(stage,point,0.2)+fx.rect.position*scale,fx.rect.size*scale)
	canvas.draw_texture_rect(fx.viewport.get_texture(),debris_rect,false,Color(1,1,1,fx.opacity()))

func _draw_debris_ra3_map(stage, canvas: Control, fx, point: Vector2, scale: float) -> void:
	if fx._root != null:
		fx._root.rotation.y = Iso.eff_angle() + stage.cam_yaw - fx._heading
	var wf := 1.0 if fx._age < fx._life * 0.75 else clampf(1.0 - (fx._age - fx._life * 0.75) / maxf(0.1, fx._life * 0.25), 0.0, 1.0)
	var wrect := Rect2(surface(stage, point, 0.2) + fx._rect.position * scale, fx._rect.size * scale)
	canvas.draw_texture_rect(fx._viewport.get_texture(), wrect, false, Color(0.68, 0.65, 0.62, wf))

func _draw_death_ra3_map(stage, canvas: Control, fx, point: Vector2, scale: float) -> void:
	if (fx is NativeFx.Cnc4UnitDeathNode or fx is NativeFx.Cnc4BuildingDeathNode) and fx._stage_3d_rendered:
		return
	if fx is NativeFx.Cnc4UnitDeathNode and fx._model.has_method("sync_death_yaw"):
		fx._model.sync_death_yaw(fx._heading, stage.cam_yaw)
	var dr: Rect2 = fx._model.draw_rect
	var dpos := surface(stage, point, 0.2) + dr.position * scale
	var dtint: Color = fx.render_tint() if fx.has_method("render_tint") else Color(0.65, 0.62, 0.58, 0.92)
	canvas.draw_texture_rect(fx._model.viewport.get_texture(), Rect2(dpos, dr.size * scale), false, dtint)

func draw_fx(stage, canvas: Control, root: Node) -> void:
	if not is_instance_valid(root): return
	var is_cnc4_layer := root is NativeFx.Cnc4FxLayer
	var cam_x: Vector3 = stage._camera_3d.global_basis.x if stage._camera_3d != null else Vector3.RIGHT
	var inv_px: float = 1.0 / maxf(0.001, float(stage.world_px_per_3d))
	var has_aabb: bool = stage._frame_has_aabb_2d
	var aabb: Rect2 = stage._frame_view_aabb_2d
	var battle = stage.battle
	for fx in root.get_children():
		if not fx is Node2D or not fx.visible or fx.is_queued_for_deletion(): continue
		if is_cnc4_layer:
			if fx is NativeFx.Cnc4FlipSprite:
				var point: Vector2 = fx.global_position
				if has_aabb and not aabb.has_point(point): continue
				if not battle.position_visible_to("ally", point): continue
				var p3: Vector3 = stage.world_2d_to_3d(point, true, 1.0)
				var screen: Vector2 = stage.world_3d_to_screen(p3)
				if screen.x < -260.0: continue
				var scale: float = screen.distance_to(stage.world_3d_to_screen(p3 + cam_x)) * inv_px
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
					var f2 := _project_dir_2d(stage, p3, fx.world_dir)
					if f2.length_squared() > 0.0001:
						angle_delta = f2.angle() - fx.bore_angle
				fx.draw_projected(item, screen, scale, angle_delta)
				visuals += 1
				continue
			if fx is NativeFx.Cnc4LaserNode:
				_draw_cnc4_laser(stage, canvas, fx)
				continue
		else:
			if fx is NativeFx.Cnc4FxLayer:
				draw_fx(stage, canvas, fx)
				continue
			if fx is RifleBatch or fx is Ra2Fx: continue
			if fx is Effects.ElectricBolt:
				_draw_electric_bolt(stage, canvas, fx)
				continue
			if fx is Effects.Beam or fx is Effects.Sparks or fx is Effects.Impact or fx is Effects.Flash:
				continue
			if fx is NativeFx.Cnc4LaserNode:
				_draw_cnc4_laser(stage, canvas, fx)
				continue
			if fx is Ra3StageFx.ProtocolFx:
				# RA3 3D 地图协议特效由 Ra3StageFx.draw_protocols() 独立直驱，不再经由 2D effects_root 节点中转。
				continue
			if fx is Ra3WeaponFx or fx is Ra3StageFx.TankBeam or fx is Ra3SovietWeaponFx.Ra3SovietStreamFx or (fx is Ra3StageFx.YurikoPowerFx and fx.marker):
				var multi_ra3 := Ra3StageFx.draw_effect_node(self, stage, canvas, battle, fx)
				if multi_ra3 > 0:
					ra3_fx_visuals += multi_ra3
					visuals += multi_ra3
				continue
			if fx is Ra3Stage2dFx.YrVehicleDebris or fx is Ra3Stage2dFx.YrMagneticWave or fx is Ra3Stage2dFx.DiskDrain.DiskRayFx or fx is Ra3Stage2dFx.CommandoShotFx:
				var multi_n := Ra3Stage2dFx.draw_effect_node(self, stage, canvas, battle, fx)
				if multi_n > 0:
					ra2_fx_visuals += multi_n
					visuals += multi_n
				continue
		var point: Vector2 = fx.global_position
		if not stage.point_in_view(point, false, 0.0, 260.0) or not battle.position_visible_to("ally", point): continue
		var p3_g: Vector3 = stage.world_2d_to_3d(point, true, 1.0)
		var screen: Vector2 = stage.world_3d_to_screen(p3_g)
		var scale: float = screen.distance_to(stage.world_3d_to_screen(p3_g + cam_x)) * inv_px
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
				var f2 := _project_dir_2d(stage, p3_g, fx.world_dir)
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
			_draw_drop_ra3_map(stage, canvas, fx, point, scale)
		elif fx is Cnc4PowerFx3D.GroundDecalNode:
			fx.draw_projected_3d(stage, canvas, self)
		elif fx is Cnc4PowerFx3D.SmallDropPodNode and fx.viewport != null:
			var sp_dp := surface(stage, point, 0.0)
			var dsz: Vector2 = fx.FRAME_SIZE * scale
			canvas.draw_texture_rect(fx.viewport.get_texture(), Rect2(sp_dp + Vector2(-dsz.x * 0.5, -dsz.y * 0.80), dsz), false, Color(1.0, 1.0, 1.0, fx.fade_alpha()))
		elif fx is Cnc4PowerFx3D.IonCannonStrike3DNode and fx.viewport != null:
			var sp_ion := surface(stage, point, 0.0)
			var isz: Vector2 = fx.frame_size() * scale
			var ion_item := _glow_layer(canvas, Cnc4PowerFx3D.viewport_add_material())
			RenderingServer.canvas_item_add_texture_rect(ion_item, Rect2(sp_ion + Vector2(-isz.x * 0.5, -isz.y * fx.GROUND_ANCHOR_Y), isz), fx.viewport.get_texture().get_rid(), false, Color(1.0, 1.0, 1.0, fx.fade_alpha()))
		elif fx is Cnc4PowerFx3D.ScoutDrone3DNode and fx.viewport != null:
			var lift_sc: float = fx.current_lift() / maxf(0.01, float(stage.world_px_per_3d))
			var sp_sc := surface(stage, point, lift_sc)
			var ssz: Vector2 = fx.FRAME_SIZE * scale
			canvas.draw_texture_rect(fx.viewport.get_texture(), Rect2(sp_sc - ssz * 0.5, ssz), false)
		elif fx is Cnc4PowerFx3D.FirehawkStrike3DNode and fx.viewport != null:
			var lift_fh: float = fx.current_lift() / maxf(0.01, float(stage.world_px_per_3d))
			var sp_fh := surface(stage, point, lift_fh)
			var fsz: Vector2 = fx.FRAME_SIZE * scale
			canvas.draw_texture_rect(fx.viewport.get_texture(), Rect2(sp_fh - fsz * 0.5, fsz), false)
		elif fx is Cnc4PowerFx3D.MineScatter3DNode:
			fx.draw_projected(stage, canvas, scale)
		elif fx is Ra3Wreck and fx.viewport != null:
			_draw_wreck_ra3_map(stage, canvas, fx, point, scale)
		elif fx is NativeDebris and fx._viewport != null:
			_draw_debris_ra3_map(stage, canvas, fx, point, scale)
		elif (fx is NativeFx.Cnc4UnitDeathNode or fx is NativeFx.Cnc4BuildingDeathNode) and fx._model != null and fx._model.viewport != null:
			_draw_death_ra3_map(stage, canvas, fx, point, scale)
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
