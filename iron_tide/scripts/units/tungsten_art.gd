extends RefCounted
## High-detail 32-facing x 2-pose (mobile / braced spades) PBR sprite renderer for Allied Hero "Tungsten Edge (钨锋)".
const PATH := "res://assets/cosmetics/heroes/tungsten_rail_model32"
const SHADER := preload("res://shaders/hero_pair6_pbr.gdshader")
const MODEL_SCALE := 1.48
const ISO_CE := 0.8660254037844386     # sqrt(0.75) matching tungsten_model.mjs
const BARREL_Z := 18.9
const BARREL_BREECH_X := 26.8
const BARREL_TIP_X := 43.2
const OPT_LENS_X := 0.6                # optX (-4.2) + 4.8
const OPT_LENS_Z := 28.8               # optZ (25.8) + 3.0
static var texture: Texture2D
static var pixels: Image
static var data: Dictionary = {}
static var scale_cache: Dictionary = {}
var surface: ShaderMaterial
var model_3d: HeroVehicle3DModel
var original_filter: int
var clock := 0.0
var body_rect := Rect2()
var source_rect := Rect2()

static func handles(actor) -> bool:
	return actor.unit_id == "TNKD" and actor.special.get("academy_hero") == "TNKD" and actor.special.has("tungsten") and (BattleRequest.extensions_enabled() or actor.has_method("cosmetic_preview_travel"))

static func install_preview(actor) -> void:
	actor.special.academy_hero = "TNKD"
	actor.special.tungsten = {"braced": true, "still": 3.0, "marks": {}, "gauge_hits": 0, "gauge_ready": false, "side": actor.side}
	actor.refresh_house_color()

static func preview_material() -> ShaderMaterial:
	ensure_asset()
	var result := ShaderMaterial.new()
	result.shader = SHADER
	result.set_shader_parameter("house_color", HouseColor.color_for_side("ally", "#3c8cff"))
	result.set_shader_parameter("atlas_texel", Vector2.ONE / Vector2(texture.get_size()))
	return result

static func draw_preview(canvas, foot: Vector2, width: float, frame: int, tint: Color, braced := true) -> void:
	ensure_asset()
	frame = posmod(frame, 32)
	var factor := width / maxf(1.0, float(data.preview_width))
	var tile := float(data.tile)
	var pose_row := 4 if braced else 0
	var rect := Rect2(foot - point(data.anchors[frame]) * factor, Vector2.ONE * tile * factor)
	var src := Rect2(Vector2(frame % 8, pose_row + (frame / 8)) * tile, Vector2.ONE * tile)
	canvas.draw_texture_rect_region(texture, rect, src, tint)

static func configure(actor, color: Color) -> void:
	if not handles(actor):
		return
	ensure_asset()
	var script_res = load("res://scripts/units/tungsten_art.gd")
	if actor.hero_art == null or actor.hero_art.get_script() != script_res:
		var prior_filter: int = actor.hero_art.original_filter if actor.hero_art != null else actor.texture_filter
		actor.hero_art = script_res.new()
		actor.hero_art.original_filter = prior_filter
		actor.hero_art.surface = ShaderMaterial.new()
		actor.hero_art.surface.shader = SHADER
	actor.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	actor.hero_art.surface.set_shader_parameter("house_color", color)
	actor.hero_art.surface.set_shader_parameter("atlas_texel", Vector2.ONE / Vector2(texture.get_size()))
	if HeroVehicle3DModel.available("tnkd"):
		actor.hero_art.model_3d = HeroVehicle3DModel.attach(actor, "tnkd")
		if actor.hero_art.model_3d != null:
			actor.hero_art.model_3d.set_house_color(color)
			actor.material = null
		else:
			actor.material = actor.hero_art.surface
	else:
		actor.material = actor.hero_art.surface
	actor.hero_art.tick(actor, 0.0)

static func ensure_asset() -> void:
	if texture != null:
		return
	texture = load(PATH + ".png")
	data = JSON.parse_string(FileAccess.get_file_as_string(PATH + ".json"))

static func frame_for(actor) -> int:
	# tungsten_model.mjs bakes frame f at ground-plane angle ang = -PI/2 - (f / 32) * TAU.
	# Align it with Iso.dir(Vector2.from_angle(actor.hull_angle)) whose angle is (hull_angle - Iso.eff_angle()).
	var a_eff: float = float(actor.hull_angle) - Iso.eff_angle()
	return posmod(roundi((-PI * 0.5 - a_eff) / TAU * 32.0), 32)

static func frame_angle(frame: int) -> float:
	return -PI * 0.5 - (float(frame) / 32.0) * TAU

static func eff_scale() -> float:
	return MODEL_SCALE * float(data.get("tile", 256)) / 128.0

static func project_model(p: Vector3, cs: float, sn: float, origin: Vector2, body_pos: Vector2, factor: float) -> Vector2:
	var rx := p.x * cs - p.y * sn
	var ry := p.x * sn + p.y * cs
	var es := eff_scale()
	var tile_p := Vector2(origin.x + rx * es, origin.y + (ry * 0.5 - p.z * ISO_CE) * es)
	return body_pos + tile_p * factor

static func scale_for(actor) -> float:
	ensure_asset()
	if not scale_cache.has(actor.radius):
		var native := RA2Art.art("TNKD")
		var width := 0.0
		var custom := 0.0
		var count := int(native.get("facings", 32))
		var rect := RA2Art.draw_rect(native, actor.radius, range(count), 0, actor.RA2_SPRITE_SCALE)
		for i in 8:
			width += RA2Art.visible_sprite_rect(native, rect, RA2Art.src_rect(native, i * count / 8)).size.x
			custom += float(data.bounds[i * 4][2])
		scale_cache[actor.radius] = 1.08 * width / maxf(custom, 1.0)
	return scale_cache[actor.radius]

static func point(values: Array) -> Vector2:
	return Vector2(float(values[0]), float(values[1]))

static func pose(actor) -> Dictionary:
	var factor := scale_for(actor)
	var frame := frame_for(actor)
	var tile := float(data.tile)
	var state: Dictionary = actor.special.get("tungsten", {})
	var braced: bool = bool(state.get("braced", false)) or float(state.get("lance_charge", 0.0)) > 0.0
	var pose_row := 4 if braced else 0
	var rect := Rect2(-point(data.anchors[frame]) * factor - Vector2(0.0, actor._visual_lift()), Vector2.ONE * tile * factor)
	var src := Rect2(Vector2(frame % 8, pose_row + (frame / 8)) * tile, Vector2.ONE * tile)
	var muzzle := rect.position + point(data.muzzles[frame]) * factor
	return {"frame": frame, "scale": factor, "rect": rect, "source": src, "muzzle": muzzle, "braced": braced}

func tick(actor, dt: float) -> void:
	clock = fposmod(clock + maxf(0.0, dt), 600.0)
	var state: Dictionary = actor.special.get("tungsten", {})
	var active_glow: bool = bool(state.get("braced", false)) or bool(state.get("gauge_ready", false)) or float(state.get("lance_charge", 0.0)) > 0.0
	surface.set_shader_parameter("active_glow", active_glow)
	surface.set_shader_parameter("phase", clock)
	if is_instance_valid(model_3d):
		model_3d.tick_model(dt)
	elif actor.is_visible_in_tree() and not actor._dead:
		actor.queue_redraw()

static func _draw_iso_disc(actor, center: Vector2, rx: float, ry: float, segs: int, col: Color) -> void:
	var pts := PackedVector2Array()
	pts.resize(segs)
	for i in segs:
		var a := float(i) / float(segs) * TAU
		pts[i] = center + Vector2(cos(a) * rx, sin(a) * ry)
	actor.draw_colored_polygon(pts, col)

static func _draw_iso_arc(actor, center: Vector2, rx: float, ry: float, a0: float, a1: float, segs: int, col: Color, width: float) -> void:
	var pts := PackedVector2Array()
	pts.resize(segs + 1)
	for i in segs + 1:
		var a := lerpf(a0, a1, float(i) / float(segs))
		pts[i] = center + Vector2(cos(a) * rx, sin(a) * ry)
	actor.draw_polyline(pts, col, width, true)

static func _draw_barrel_ring_arc(actor, cx: float, radius: float, cs: float, sn: float, origin: Vector2, body_pos: Vector2, factor: float, a0: float, a1: float, segs: int, glow_col: Color, core_col: Color, glow_w: float, core_w: float) -> void:
	var pts := PackedVector2Array()
	pts.resize(segs + 1)
	for i in segs + 1:
		var th := lerpf(a0, a1, float(i) / float(segs))
		pts[i] = project_model(Vector3(cx, cos(th) * radius, BARREL_Z + sin(th) * radius), cs, sn, origin, body_pos, factor)
	actor.draw_polyline(pts, glow_col, glow_w, true)
	actor.draw_polyline(pts, core_col, core_w, true)

func _draw_holo_fan(actor, cs: float, sn: float, origin: Vector2, body_pos: Vector2, factor: float, braced: bool, alpha: float) -> void:
	var holo_a := (0.76 if braced else 0.44) * alpha
	var r_in := 3.0
	var r_out := 16.0 if braced else 12.0
	var r_mid := r_out * 0.68
	var half_span := 0.56
	var steps := 12
	# Translucent 3D horizontal wedge projected forward from the roof optical lenses
	var poly := PackedVector2Array()
	poly.resize((steps + 1) * 2)
	for i in steps + 1:
		var a := lerpf(-half_span, half_span, float(i) / float(steps))
		poly[i] = project_model(Vector3(OPT_LENS_X + cos(a) * r_out, sin(a) * r_out, OPT_LENS_Z), cs, sn, origin, body_pos, factor)
	for i in steps + 1:
		var a := lerpf(half_span, -half_span, float(i) / float(steps))
		poly[steps + 1 + i] = project_model(Vector3(OPT_LENS_X + cos(a) * r_in, sin(a) * r_in, OPT_LENS_Z), cs, sn, origin, body_pos, factor)
	actor.draw_colored_polygon(poly, Color(0.24, 0.88, 1.0, holo_a * 0.14))

	var outer_arc := PackedVector2Array()
	var mid_arc := PackedVector2Array()
	outer_arc.resize(steps + 1)
	mid_arc.resize(steps + 1)
	for i in steps + 1:
		var t := float(i) / float(steps)
		var a_out := lerpf(-half_span, half_span, t)
		var a_mid := lerpf(-half_span * 0.85, half_span * 0.85, t)
		outer_arc[i] = project_model(Vector3(OPT_LENS_X + cos(a_out) * r_out, sin(a_out) * r_out, OPT_LENS_Z), cs, sn, origin, body_pos, factor)
		mid_arc[i] = project_model(Vector3(OPT_LENS_X + cos(a_mid) * r_mid, sin(a_mid) * r_mid, OPT_LENS_Z), cs, sn, origin, body_pos, factor)
	actor.draw_polyline(outer_arc, Color(0.28, 0.90, 1.0, holo_a * 0.35), 3.4, true)
	actor.draw_polyline(outer_arc, Color(0.55, 0.98, 1.0, holo_a), 1.3, true)
	actor.draw_polyline(mid_arc, Color(0.55, 0.98, 1.0, holo_a * 0.55), 0.9, true)

	var scan_a := sin(clock * 2.9) * (half_span * 0.84)
	var scan_from := project_model(Vector3(OPT_LENS_X + cos(scan_a) * (r_in + 1.5), sin(scan_a) * (r_in + 1.5), OPT_LENS_Z), cs, sn, origin, body_pos, factor)
	var scan_tip := project_model(Vector3(OPT_LENS_X + cos(scan_a) * r_out, sin(scan_a) * r_out, OPT_LENS_Z), cs, sn, origin, body_pos, factor)
	actor.draw_line(scan_from, scan_tip, Color(0.80, 1.0, 1.0, holo_a * 0.92), 1.15, true)
	actor.draw_circle(scan_tip, 1.6, Color(0.88, 1.0, 1.0, holo_a))

func _draw_muzzle_halos(actor, cs: float, sn: float, origin: Vector2, body_pos: Vector2, factor: float, pulse: float, alpha: float, front_pass: bool) -> void:
	# Depth along a YZ barrel ring is delta_d(th) = R * hypot(cs * ISO_CE, 0.5) * cos(th - phi).
	# Front half: [phi - PI/2, phi + PI/2] (closer to camera than barrel centerline).
	# Back half:  [phi + PI/2, phi + 3*PI/2] (behind barrel centerline -> occluded by sprite!).
	var phi := atan2(0.5, cs * ISO_CE)
	var a0 := (phi - PI * 0.5) if front_pass else (phi + PI * 0.5)
	var a1 := (phi + PI * 0.5) if front_pass else (phi + PI * 1.5)
	var stations: Array[float] = [40.4, 43.4, 46.2]
	var base_radii: Array[float] = [3.7, 4.9, 6.1]
	for ri in 3:
		var cx: float = stations[ri]
		var rr: float = base_radii[ri] + (0.35 + float(ri) * 0.10) * sin(clock * 5.2 - float(ri) * 1.1)
		var ra := (0.68 - float(ri) * 0.16) * pulse * alpha
		var glow_col := Color(0.32, 0.94, 1.0, ra * 0.40)
		var core_col := Color(0.70, 0.99, 1.0, ra)
		if ri == 2:
			# Outermost ring sits ahead of the barrel tip: behind barrel tip when facing away (sn < 0),
			# fully in front of barrel tip when facing toward camera (sn >= 0).
			var ahead_in_front := sn >= 0.0
			if front_pass == ahead_in_front:
				_draw_barrel_ring_arc(actor, cx, rr, cs, sn, origin, body_pos, factor, 0.0, TAU, 24, glow_col, core_col, 2.6, 1.0)
		else:
			_draw_barrel_ring_arc(actor, cx, rr, cs, sn, origin, body_pos, factor, a0, a1, 14, glow_col, core_col, 2.6, 1.05)

func draw_on(actor) -> void:
	var value := pose(actor)
	var factor: float = value.scale
	body_rect = value.rect
	source_rect = value.source
	var alpha: float = preload("res://scripts/units/ra3_cloak_visual.gd").opacity(actor)
	var state: Dictionary = actor.special.get("tungsten", {})
	if is_instance_valid(model_3d):
		model_3d.draw_on(actor, alpha, float(actor._visual_lift()))
		actor._art_frame = 0
		actor._turret_draw_rect = Rect2()
		# Keep world-space W-skill targeting laser line when charging across battlefield
		if not actor._dead and float(state.get("lance_charge", 0.0)) > 0.0 and state.has("lance_dir"):
			var dir: Vector2 = state.lance_dir
			var frac := clampf(1.0 - float(state.lance_charge) / 0.65, 0.0, 1.0)
			var iso_end: Vector2 = value.muzzle + Iso.dir(dir * (9.0 * Ra2Damage.PX_PER_CELL))
			var col := Color(0.35, 0.92, 1.0, (0.40 + 0.55 * frac) * alpha).lerp(Color(1.0, 0.88, 0.48, 0.98 * alpha), frac * frac)
			actor.draw_line(value.muzzle, iso_end, Color(col.r, col.g, col.b, col.a * 0.35), 4.5 + 4.0 * frac, true)
			actor.draw_line(value.muzzle, iso_end, col, 1.3 + 2.4 * frac, true)
			actor.draw_circle(value.muzzle, 3.0 + 4.2 * frac, Color(0.90, 0.99, 1.0, 0.95 * alpha))
		return
	var origin := point(data.anchors[value.frame])
	var ang := frame_angle(value.frame)
	var cs := cos(ang)
	var sn := sin(ang)
	var pulse := 0.58 + 0.42 * sin(clock * 4.4)
	var fast_pulse := 0.5 + 0.5 * sin(clock * 11.5)
	var holo_behind := sn < -0.15
	var muzzle_away := sn < -0.20
	var gauge_ready := bool(state.get("gauge_ready", false))

	Iso.shadow(actor, Vector2(actor.radius * 0.14, actor.radius * 0.18), actor.radius * 1.18, 0.30 * alpha)

	# --- BACK PASS (drawn BEFORE tank sprite so hull, turret, tracks & barrel pixel-perfectly occlude them!) ---
	if not actor._dead:
		# 1. Dual deployed stabilizer spade magnetic ground-lock glow rings (flat 2:1 ground ellipses).
		#    Drawing before the opaque vehicle sprite automatically occludes the far-side spade behind the hull/turret
		#    and passes the back arc of the near-side ring cleanly behind the armored footpad and leg!
		if value.braced:
			var model_px := eff_scale() * factor
			var rx_main := 5.6 * model_px
			var ry_main := rx_main * 0.5
			var rx_outer := 7.4 * model_px
			var ry_outer := rx_outer * 0.5
			for sp in data.spades[value.frame]:
				var pt: Vector2 = body_rect.position + point(sp) * factor
				_draw_iso_disc(actor, pt, rx_outer * 1.06, ry_outer * 1.06, 22, Color(0.20, 0.88, 1.0, 0.16 * pulse * alpha))
				_draw_iso_arc(actor, pt, rx_main, ry_main, 0.0, TAU, 24, Color(0.28, 0.92, 1.0, 0.44 * pulse * alpha), 3.0)
				_draw_iso_arc(actor, pt, rx_main, ry_main, 0.0, TAU, 24, Color(0.75, 1.0, 1.0, 0.78 * pulse * alpha), 1.15)
				_draw_iso_arc(actor, pt, rx_outer, ry_outer, clock * 1.8, clock * 1.8 + PI * 1.3, 18, Color(0.36, 0.96, 1.0, 0.52 * alpha), 1.1)

		# 2. Holographic targeting fan when tank faces away from camera (optical turret sits in front of fan base)
		if holo_behind:
			_draw_holo_fan(actor, cs, sn, origin, body_rect.position, factor, value.braced, alpha)

		# 3. Back halves of the 3D muzzle accelerator halo rings (and full outer ring when facing away)
		if value.braced:
			_draw_muzzle_halos(actor, cs, sn, origin, body_rect.position, factor, pulse, alpha, false)

		# 4. Soft muzzle plasma outer bloom & Precision Gauge back halo when barrel points away from camera
		if muzzle_away:
			var mz_glow_r := (5.8 if value.braced else 4.0) + 1.1 * pulse
			actor.draw_circle(value.muzzle, mz_glow_r * 1.25, Color(0.22, 0.88, 1.0, (0.09 if value.braced else 0.05) * pulse * alpha))
			actor.draw_circle(value.muzzle, mz_glow_r * 0.78, Color(0.32, 0.94, 1.0, (0.18 if value.braced else 0.11) * pulse * alpha))
			if gauge_ready:
				var phi_g := atan2(0.5, cs * ISO_CE)
				_draw_barrel_ring_arc(actor, BARREL_TIP_X + 0.4, 4.6 + sin(clock * 8.0) * 0.6, cs, sn, origin, body_rect.position, factor, phi_g + PI * 0.5, phi_g + PI * 1.5, 14, Color(0.42, 0.98, 1.0, 0.40 * alpha), Color(0.42, 0.98, 1.0, 0.88 * alpha), 2.4, 1.3)
				_draw_barrel_ring_arc(actor, BARREL_TIP_X + 0.4, 6.8 + cos(clock * 6.0) * 0.6, cs, sn, origin, body_rect.position, factor, 0.0, TAU, 22, Color(1.0, 0.88, 0.44, 0.24 * alpha), Color(1.0, 0.88, 0.44, 0.52 * alpha), 2.0, 1.0)

	# --- MAIN OPAQUE VEHICLE SPRITE ---
	actor.draw_texture_rect_region(texture, body_rect, source_rect, Color(1, 1, 1, alpha))
	preload("res://scripts/ui/unit_selection_outline.gd").capture(actor, texture, body_rect, source_rect, alpha)
	var box: Array = data.bounds[value.frame]
	actor._body_bounds = Rect2(body_rect.position + Vector2(box[0], box[1]) * factor, Vector2(box[2], box[3]) * factor)
	actor._art_frame = 0
	actor._turret_draw_rect = Rect2()

	# --- FRONT PASS (drawn AFTER tank sprite: strictly in front of hull/barrel or inside open top rail slot) ---
	if not actor._dead:
		# 1. Holographic targeting fan when facing sideways or toward camera
		if not holo_behind:
			_draw_holo_fan(actor, cs, sn, origin, body_rect.position, factor, value.braced, alpha)

		# 2. Live crackling ice-cyan plasma lightning arc locked strictly inside the open twin-rail channel!
		var breech_p := project_model(Vector3(BARREL_BREECH_X, 0.0, BARREL_Z), cs, sn, origin, body_rect.position, factor)
		var tip_p := project_model(Vector3(BARREL_TIP_X, 0.0, BARREL_Z), cs, sn, origin, body_rect.position, factor)
		var rail_vec := tip_p - breech_p
		var rail_perp := Vector2(-rail_vec.y, rail_vec.x).normalized() if rail_vec.length_squared() > 0.01 else Vector2.UP
		var arc_pts := PackedVector2Array()
		var segs := 6
		var arc_amp := (1.45 if value.braced else 0.90) * (0.75 + 0.5 * fast_pulse)
		for k in segs + 1:
			var frac := float(k) / float(segs)
			var base_p := breech_p.lerp(tip_p, frac)
			var jitter := 0.0 if (k == 0 or k == segs) else sin(clock * 24.0 + float(k) * 2.7 + float(actor.get_instance_id() % 11)) * arc_amp
			arc_pts.append(base_p + rail_perp * jitter)
		var arc_alpha := (0.85 if value.braced else 0.52) * alpha
		actor.draw_polyline(arc_pts, Color(0.22, 0.86, 1.0, arc_alpha * 0.36), 3.6, true)
		actor.draw_polyline(arc_pts, Color(0.76, 0.99, 1.0, arc_alpha), 1.2, true)

		# 3. Muzzle glowing electromagnetic plasma core + front halves of 3D triple accelerator halo rings
		var mz_glow_r := (5.8 if value.braced else 4.0) + 1.1 * pulse
		if not muzzle_away:
			actor.draw_circle(value.muzzle, mz_glow_r * 1.25, Color(0.22, 0.88, 1.0, (0.09 if value.braced else 0.05) * pulse * alpha))
			actor.draw_circle(value.muzzle, mz_glow_r * 0.78, Color(0.32, 0.94, 1.0, (0.18 if value.braced else 0.11) * pulse * alpha))
		var core_scale := 0.40 if muzzle_away else 0.50
		actor.draw_circle(value.muzzle, mz_glow_r * core_scale, Color(0.80, 0.99, 1.0, (0.52 if value.braced else 0.32) * pulse * alpha))
		if value.braced:
			_draw_muzzle_halos(actor, cs, sn, origin, body_rect.position, factor, pulse, alpha, true)

		# 5. Glowing golden-cyan star flare at muzzle when Precision Gauge round is loaded
		if gauge_ready:
			actor.draw_circle(value.muzzle, 8.0, Color(1.0, 0.86, 0.36, (0.16 if muzzle_away else 0.22) * alpha))
			actor.draw_circle(value.muzzle, 2.8, Color(1.0, 0.95, 0.70, 0.90 * alpha))
			var phi_g := atan2(0.5, cs * ISO_CE)
			if muzzle_away:
				_draw_barrel_ring_arc(actor, BARREL_TIP_X + 0.4, 4.6 + sin(clock * 8.0) * 0.6, cs, sn, origin, body_rect.position, factor, phi_g - PI * 0.5, phi_g + PI * 0.5, 14, Color(0.42, 0.98, 1.0, 0.40 * alpha), Color(0.42, 0.98, 1.0, 0.88 * alpha), 2.4, 1.3)
			else:
				_draw_barrel_ring_arc(actor, BARREL_TIP_X + 0.4, 4.6 + sin(clock * 8.0) * 0.6, cs, sn, origin, body_rect.position, factor, 0.0, TAU, 22, Color(0.42, 0.98, 1.0, 0.36 * alpha), Color(0.42, 0.98, 1.0, 0.90 * alpha), 2.4, 1.35)
				_draw_barrel_ring_arc(actor, BARREL_TIP_X + 0.4, 6.8 + cos(clock * 6.0) * 0.6, cs, sn, origin, body_rect.position, factor, 0.0, TAU, 22, Color(1.0, 0.88, 0.44, 0.24 * alpha), Color(1.0, 0.88, 0.44, 0.52 * alpha), 2.0, 1.0)
			var star_len := 7.0 + 2.0 * fast_pulse
			actor.draw_line(value.muzzle - Vector2(star_len, 0.0), value.muzzle + Vector2(star_len, 0.0), Color(0.92, 1.0, 1.0, 0.78 * alpha), 1.1, true)
			actor.draw_line(value.muzzle - Vector2(0.0, star_len * 0.75), value.muzzle + Vector2(0.0, star_len * 0.75), Color(0.92, 1.0, 1.0, 0.78 * alpha), 1.1, true)

		# 6. Laser calibration targeting beam during W Tungsten Lance windup (0.65s)
		if float(state.get("lance_charge", 0.0)) > 0.0 and state.has("lance_dir"):
			var dir: Vector2 = state.lance_dir
			var frac := clampf(1.0 - float(state.lance_charge) / 0.65, 0.0, 1.0)
			var iso_end: Vector2 = value.muzzle + Iso.dir(dir * (9.0 * Ra2Damage.PX_PER_CELL))
			var col := Color(0.35, 0.92, 1.0, (0.40 + 0.55 * frac) * alpha).lerp(Color(1.0, 0.88, 0.48, 0.98 * alpha), frac * frac)
			actor.draw_line(value.muzzle, iso_end, Color(col.r, col.g, col.b, col.a * 0.35), 4.5 + 4.0 * frac, true)
			actor.draw_line(value.muzzle, iso_end, col, 1.3 + 2.4 * frac, true)
			actor.draw_circle(value.muzzle, 3.0 + 4.2 * frac, Color(0.90, 0.99, 1.0, 0.95 * alpha))

func muzzle(actor) -> Vector2:
	return actor.global_position + RA2Art.art_dir(pose(actor).muzzle)

func hits(actor, world_point: Vector2) -> bool:
	if not body_rect.has_area():
		return world_point.distance_to(actor.global_position) <= actor.radius + 10.0
	var local := Iso.dir(world_point - actor.presentation_position())
	if actor._rock_t > 0.0:
		local = actor.rocking_pose().affine_inverse() * local
	if not body_rect.has_point(local):
		return false
	if pixels == null:
		pixels = texture.get_image()
		if pixels != null and pixels.is_compressed():
			pixels.decompress()
	if pixels == null:
		return true
	var pixel := Vector2i(source_rect.position + (local - body_rect.position) / body_rect.size * source_rect.size)
	return pixels.get_pixelv(pixel.clamp(Vector2i.ZERO, pixels.get_size() - Vector2i.ONE)).a > 0.15
