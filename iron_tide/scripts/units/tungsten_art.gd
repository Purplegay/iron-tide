extends RefCounted
## High-detail 32-facing x 2-pose (mobile / braced spades) PBR sprite renderer for Allied Hero "Tungsten Edge (钨锋)".
const PATH := "res://assets/cosmetics/heroes/tungsten_rail_model32"
const SHADER := preload("res://shaders/hero_pair6_pbr.gdshader")
static var texture: Texture2D
static var pixels: Image
static var data: Dictionary = {}
static var scale_cache: Dictionary = {}
var surface: ShaderMaterial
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
	actor.material = actor.hero_art.surface
	actor.material.set_shader_parameter("house_color", color)
	actor.material.set_shader_parameter("atlas_texel", Vector2.ONE / Vector2(texture.get_size()))
	actor.hero_art.tick(actor, 0.0)

static func ensure_asset() -> void:
	if texture != null:
		return
	texture = load(PATH + ".png")
	data = JSON.parse_string(FileAccess.get_file_as_string(PATH + ".json"))

static func frame_for(actor) -> int:
	return posmod(roundi((actor.hull_angle - Iso.eff_angle()) / TAU * 32.0), 32)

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
	if actor.is_visible_in_tree() and not actor._dead:
		actor.queue_redraw()

func draw_on(actor) -> void:
	var value := pose(actor)
	var factor: float = value.scale
	body_rect = value.rect
	source_rect = value.source
	var alpha: float = preload("res://scripts/units/ra3_cloak_visual.gd").opacity(actor)
	Iso.shadow(actor, Vector2(actor.radius * 0.14, actor.radius * 0.18), actor.radius * 1.18, 0.30 * alpha)
	actor.draw_texture_rect_region(texture, body_rect, source_rect, Color(1, 1, 1, alpha))
	preload("res://scripts/ui/unit_selection_outline.gd").capture(actor, texture, body_rect, source_rect, alpha)
	var box: Array = data.bounds[value.frame]
	actor._body_bounds = Rect2(body_rect.position + Vector2(box[0], box[1]) * factor, Vector2(box[2], box[3]) * factor)
	actor._art_frame = 0
	actor._turret_draw_rect = Rect2()

	var state: Dictionary = actor.special.get("tungsten", {})
	var aim_screen: Vector2 = Iso.dir(Vector2.from_angle(actor.hull_angle))
	if aim_screen.length_squared() < 0.001:
		aim_screen = Vector2.RIGHT
	var aim_dir := aim_screen.normalized()
	var aim_perp := Vector2(-aim_dir.y, aim_dir.x)
	var aim_ang := aim_dir.angle()
	var pulse := 0.58 + 0.42 * sin(clock * 4.4)
	var fast_pulse := 0.5 + 0.5 * sin(clock * 11.5)

	if not actor._dead:
		# 1. Translucent Ice-Cyan Holographic Targeting Fan projected from roof optical turret!
		var holo_center: Vector2 = body_rect.position + (point(data.anchors[value.frame]) + Vector2(0.0, -34.0)) * factor
		var holo_a := (0.76 if value.braced else 0.44) * alpha
		var arc_r := (20.0 if value.braced else 15.0) * factor * 2.2
		var half_span := 0.58
		# Soft translucent wedge glow fill
		var fan_pts := PackedVector2Array([holo_center])
		for si in 11:
			var a_i := aim_ang - half_span + (2.0 * half_span) * (float(si) / 10.0)
			fan_pts.append(holo_center + Vector2.from_angle(a_i) * arc_r)
		actor.draw_colored_polygon(fan_pts, Color(0.24, 0.88, 1.0, holo_a * 0.14))
		# Outer soft bloom + crisp holo arcs + sweeping laser needle
		actor.draw_arc(holo_center, arc_r, aim_ang - half_span, aim_ang + half_span, 18, Color(0.28, 0.90, 1.0, holo_a * 0.35), 3.6, true)
		actor.draw_arc(holo_center, arc_r, aim_ang - half_span, aim_ang + half_span, 18, Color(0.55, 0.98, 1.0, holo_a), 1.35, true)
		actor.draw_arc(holo_center, arc_r * 0.68, aim_ang - half_span * 0.85, aim_ang + half_span * 0.85, 14, Color(0.55, 0.98, 1.0, holo_a * 0.55), 0.9, true)
		var scan_ang := aim_ang + sin(clock * 2.9) * (half_span * 0.84)
		var scan_tip := holo_center + Vector2.from_angle(scan_ang) * arc_r
		actor.draw_line(holo_center + Vector2.from_angle(scan_ang) * (arc_r * 0.30), scan_tip, Color(0.80, 1.0, 1.0, holo_a * 0.92), 1.15, true)
		actor.draw_circle(scan_tip, 1.8, Color(0.88, 1.0, 1.0, holo_a))

		# 2. Live crackling ice-cyan plasma lightning arc running down the open twin rails!
		var breech_p: Vector2 = value.muzzle - aim_dir * (18.5 * factor * 2.1)
		var arc_pts := PackedVector2Array()
		var segs := 6
		var arc_amp := (2.2 if value.braced else 1.25) * (0.75 + 0.5 * fast_pulse)
		for k in segs + 1:
			var frac := float(k) / float(segs)
			var base_p := breech_p.lerp(value.muzzle, frac)
			var jitter := 0.0 if (k == 0 or k == segs) else sin(clock * 24.0 + float(k) * 2.7 + float(actor.get_instance_id() % 11)) * arc_amp
			arc_pts.append(base_p + aim_perp * jitter)
		var arc_alpha := (0.85 if value.braced else 0.52) * alpha
		actor.draw_polyline(arc_pts, Color(0.22, 0.86, 1.0, arc_alpha * 0.36), 4.2, true)
		actor.draw_polyline(arc_pts, Color(0.76, 0.99, 1.0, arc_alpha), 1.25, true)

		# 3. Muzzle glowing electromagnetic plasma aura + concept triple accelerator halo rings!
		var mz_glow_r := (6.5 if value.braced else 4.5) + 1.4 * pulse
		actor.draw_circle(value.muzzle, mz_glow_r * 1.45, Color(0.22, 0.88, 1.0, (0.20 if value.braced else 0.12) * pulse * alpha))
		actor.draw_circle(value.muzzle, mz_glow_r * 0.55, Color(0.80, 0.99, 1.0, (0.58 if value.braced else 0.34) * pulse * alpha))
		if value.braced:
			for ri in 3:
				var ring_p: Vector2 = value.muzzle - aim_dir * (float(ri) * 3.8 - 1.5)
				var rr := (4.2 + float(ri) * 1.9) + 0.7 * sin(clock * 5.2 - float(ri) * 1.1)
				var ra := (0.68 - float(ri) * 0.16) * pulse * alpha
				actor.draw_arc(ring_p, rr, 0.0, TAU, 18, Color(0.32, 0.94, 1.0, ra * 0.40), 2.8, true)
				actor.draw_arc(ring_p, rr, 0.0, TAU, 18, Color(0.70, 0.99, 1.0, ra), 1.05, true)

		# 4. Dual deployed stabilizer spade magnetic ground-lock glow rings + soft cyan ground bounce
		if value.braced:
			for sp in data.spades[value.frame]:
				var pt: Vector2 = body_rect.position + point(sp) * factor
				var r0 := 5.6 * factor * 1.65
				actor.draw_circle(pt, r0 * 1.25, Color(0.20, 0.88, 1.0, 0.16 * pulse * alpha))
				actor.draw_arc(pt, r0, 0.0, TAU, 18, Color(0.28, 0.92, 1.0, 0.42 * pulse * alpha), 3.0, true)
				actor.draw_arc(pt, r0, 0.0, TAU, 18, Color(0.75, 1.0, 1.0, 0.78 * pulse * alpha), 1.15, true)
				actor.draw_arc(pt, r0 * 1.42, clock * 1.8, clock * 1.8 + PI * 1.3, 14, Color(0.36, 0.96, 1.0, 0.46 * alpha), 1.0, true)

		# 5. Glowing golden-cyan star flare at muzzle when Precision Gauge round is loaded
		if bool(state.get("gauge_ready", false)):
			actor.draw_circle(value.muzzle, 8.5, Color(1.0, 0.86, 0.36, 0.22 * alpha))
			actor.draw_circle(value.muzzle, 3.0, Color(1.0, 0.95, 0.70, 0.90 * alpha))
			actor.draw_arc(value.muzzle, 5.8 + sin(clock * 8.0) * 1.1, 0.0, TAU, 18, Color(0.42, 0.98, 1.0, 0.90 * alpha), 1.45, true)
			actor.draw_arc(value.muzzle, 9.0 + cos(clock * 6.0) * 1.0, 0.0, TAU, 18, Color(1.0, 0.88, 0.44, 0.48 * alpha), 1.05, true)
			var star_len := 7.2 + 2.0 * fast_pulse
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
