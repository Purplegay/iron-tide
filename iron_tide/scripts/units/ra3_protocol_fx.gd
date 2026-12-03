extends Node2D
## RA3 苏联指挥官机密协议的 2D 战场视觉呈现层。
## 状态完全由 Ra3SovietProtocols 驱动（存储在 world.allied_state 与 actor.special），本节点仅负责绘制，不持有关键玩法计时。

const EVENTS_KEY := "ra3_protocol_events"
var world
var _clock := 0.0
var _had_draw := false
var _glow_item: RID = RID()

func _ready() -> void:
	add_to_group("ra3_protocol_fx")
	z_index = 4
	_glow_item = RenderingServer.canvas_item_create()
	RenderingServer.canvas_item_set_parent(_glow_item, get_canvas_item())
	RenderingServer.canvas_item_set_material(_glow_item, preload("res://scripts/render/native_assets.gd").additive(Color.WHITE, 1.15).get_rid())

func _exit_tree() -> void:
	if _glow_item.is_valid():
		RenderingServer.free_rid(_glow_item)
		_glow_item = RID()

func _process(delta: float) -> void:
	if not is_instance_valid(world):
		queue_free()
		return
	_clock += delta
	var active := _has_visible_content()
	if active or _had_draw:
		queue_redraw()
	_had_draw = active

func _has_visible_content() -> bool:
	if world.allied_state.has("ra3_torpedoes"): return true
	if not (world.allied_state.get(EVENTS_KEY, []) as Array).is_empty():
		return true
	for a in world.units:
		if is_instance_valid(a) and not a._dead and (a.special.has("bomb_target") or a.special.has("r3p_bounty") or a.special.has("r3p_irradiated")):
			return true
	for b in world.buildings:
		if is_instance_valid(b) and not b._dead and (b.special.has("r3p_bounty") or b.special.has("r3p_irradiated")):
			return true
	return false

func _draw() -> void:
	if _glow_item.is_valid():
		RenderingServer.canvas_item_clear(_glow_item)
	if not is_instance_valid(world): return
	for shot in world.allied_state.get("ra3_torpedoes", []):
		for n in 4:
			var wake: Vector2 = shot.pos - shot.dir * (n * 9.0)
			if not world.position_visible_to("ally", wake): continue
			var tint := Color(0.65, 0.96, 1.0, 0.95 - 0.2 * n)
			Iso.outline(self, Iso.ground_circle(wake, 6.0 - n, 12), tint, 1.8)
	var events: Array = world.allied_state.get(EVENTS_KEY, [])
	for ev in events:
		var pos: Vector2 = ev.get("pos", Vector2.ZERO)
		if not world.position_visible_to("ally", pos): continue
		var kind := str(ev.get("kind", ""))
		match kind:
			"bounty_pulse":
				_draw_bounty_pulse(ev)
			"toxic_hit":
				_draw_toxic_hit(ev)
			"radiation_field":
				_draw_radiation_field(ev)
			"desolator_strike":
				_draw_desolator_strike(ev)
			"orbital_strike":
				_draw_orbital_strike(ev)
			"orbital_blast":
				_draw_orbital_blast(ev)
			"magnetic_satellite":
				_draw_magnetic_satellite(ev)
			"magnetic_singularity":
				_draw_magnetic_singularity(ev)
	# 目标头顶状态光环（现金悬赏、毒素腐蚀）
	for actor in world.units + world.buildings:
		if not world.actor_alive(actor) or not world.actor_visible_to("ally", actor): continue
		var sp: Dictionary = actor.special
		if sp.has("bomb_target") and world.actor_alive(sp.bomb_target) and world.actor_visible_to("ally",sp.bomb_target):
			var aim:Vector2=sp.bomb_target.global_position
			draw_line(actor.global_position,aim,Color(1,0.18,0.1,0.84),1.6,true)
			Iso.outline(self,Iso.ground_circle(aim,10.0+float(sp.bomb_delay)*7.0,32),Color(1,0.4,0.15),2.0)
		if sp.has("r3p_bounty"):
			_draw_bounty_tag(actor)
		if sp.has("r3p_irradiated"):
			_draw_irradiated_tag(actor)

func _draw_bounty_pulse(ev: Dictionary) -> void:
	var t := clampf(float(ev.age) / maxf(0.1, float(ev.duration)), 0.0, 1.0)
	var pos: Vector2 = ev.pos
	var r := float(ev.radius) * (0.25 + 0.75 * t)
	var a := 1.0 - t
	draw_colored_polygon(Iso.ground_circle(pos, r, 48), Color(1.0, 0.85, 0.25, 0.14 * a))
	Iso.outline(self, Iso.ground_circle(pos, r, 48), Color(1.0, 0.88, 0.3, 0.9 * a), 2.5)

func _draw_bounty_tag(actor) -> void:
	var pos: Vector2 = actor.global_position
	var r := maxf(14.0, float(actor.radius) + 4.0)
	var pulse := 0.75 + 0.25 * sin(_clock * 6.0)
	Iso.outline(self, Iso.ground_circle(pos, r, 24), Color(1.0, 0.85, 0.22, 0.78 * pulse), 2.0)
	var up := pos + RA2Art.art_dir(Vector2(0.0, -24.0 - 3.0 * sin(_clock * 4.5)))
	draw_circle(up, 7.0, Color(0.15, 0.12, 0.03, 0.88))
	draw_arc(up, 7.0, 0.0, TAU, 20, Color(1.0, 0.86, 0.25, 0.95), 1.6, true)
	draw_line(up + Vector2(0, -4.5), up + Vector2(0, 4.5), Color(1.0, 0.92, 0.45), 1.5, true)
	draw_line(up + Vector2(-3.0, -2.0), up + Vector2(3.0, -2.0), Color(1.0, 0.92, 0.45), 1.2, true)
	draw_line(up + Vector2(-3.0, 2.0), up + Vector2(3.0, 2.0), Color(1.0, 0.92, 0.45), 1.2, true)

func _draw_toxic_hit(ev: Dictionary) -> void:
	var t := clampf(float(ev.age) / maxf(0.1, float(ev.duration)), 0.0, 1.0)
	var pos: Vector2 = ev.pos
	var r := float(ev.radius) * (0.3 + 0.85 * t)
	var a := 1.0 - t
	draw_colored_polygon(Iso.ground_circle(pos, r, 32), Color(0.42, 0.98, 0.22, 0.25 * a))
	Iso.outline(self, Iso.ground_circle(pos, r, 32), Color(0.68, 1.0, 0.35, 0.9 * a), 2.2)

func _draw_irradiated_tag(actor) -> void:
	var pos: Vector2 = actor.global_position
	var r := maxf(15.0, float(actor.radius) + 5.0)
	var pulse := 0.65 + 0.35 * sin(_clock * 8.0)
	draw_colored_polygon(Iso.ground_circle(pos, r, 24), Color(0.35, 0.95, 0.18, 0.2 * pulse))
	Iso.outline(self, Iso.ground_circle(pos, r, 24), Color(0.62, 1.0, 0.28, 0.9 * pulse), 2.2)
	for i in 3:
		var ang := _clock * 2.5 + float(i) * TAU / 3.0
		var pt := pos + Vector2.from_angle(ang) * (r * 0.65) + RA2Art.art_dir(Vector2(0.0, -8.0 - fmod(_clock * 18.0 + float(i) * 7.0, 16.0)))
		draw_circle(pt, 2.8, Color(0.7, 1.0, 0.35, 0.8))

func _draw_radiation_field(ev: Dictionary) -> void:
	var pos: Vector2 = ev.pos
	var r := float(ev.radius)
	var age := float(ev.age)
	var dur := maxf(0.1, float(ev.duration))
	var fade := clampf(age / 0.45, 0.0, 1.0) * clampf((dur - age) / 2.5, 0.0, 1.0)
	var subtype := str(ev.get("subtype", "bomb"))
	var base_alpha := 0.22 if subtype == "trail" else 0.18
	var pulse := 0.88 + 0.12 * sin(_clock * 4.5 + pos.x * 0.02)
	draw_colored_polygon(Iso.ground_circle(pos, r, 48), Color(0.32, 0.92, 0.16, base_alpha * fade * pulse))
	draw_colored_polygon(Iso.ground_circle(pos, r * 0.62, 36), Color(0.55, 1.0, 0.24, base_alpha * 1.15 * fade))
	Iso.outline(self, Iso.ground_circle(pos, r, 48), Color(0.65, 1.0, 0.3, 0.72 * fade), 2.0)
	var bubbles := 4 if subtype == "trail" else 10
	for i in bubbles:
		var seed_a := float(i) * 2.39996 + pos.x * 0.013
		var rr := r * (0.18 + 0.68 * fmod(float(i) * 0.31 + 0.17, 1.0))
		var rise := fmod(_clock * 22.0 + float(i) * 5.7, 22.0)
		var pt := pos + Vector2.from_angle(seed_a + _clock * 0.25) * rr + RA2Art.art_dir(Vector2(0.0, -rise))
		draw_circle(pt, 3.2 if subtype != "trail" else 2.2, Color(0.72, 1.0, 0.35, 0.68 * fade * (1.0 - rise / 22.0)))

func _draw_desolator_strike(ev: Dictionary) -> void:
	var pos: Vector2 = ev.pos
	var r := float(ev.radius)
	var age := float(ev.age)
	var delay := maxf(0.1, float(ev.delay))
	if age < delay:
		var prog := clampf(age / delay, 0.0, 1.0)
		var blink := 0.55 + 0.45 * sin(_clock * 12.0)
		Iso.outline(self, Iso.ground_circle(pos, r, 48), Color(0.55, 1.0, 0.28, 0.65 * blink), 2.2)
		Iso.outline(self, Iso.ground_circle(pos, r * (1.0 - prog), 36), Color(0.95, 1.0, 0.4, 0.85), 2.0)
		draw_circle(pos, 7.0, Color(0.6, 1.0, 0.25, 0.9 * blink))
	# 轰炸机进场与飞离阴影（delay-1.5s 到 delay+1.6s）
	var fly_t := (age - (delay - 1.5)) / 3.1
	if fly_t >= 0.0 and fly_t <= 1.0:
		for off in ev.get("offsets", [Vector2.ZERO]):
			var target: Vector2 = pos + (off as Vector2)
			var start := target + Vector2(-460.0, -260.0)
			var finish := target + Vector2(460.0, 260.0)
			var plane := start.lerp(finish, fly_t)
			var shadow := plane + RA2Art.art_dir(Vector2(0.0, 68.0))
			draw_circle(shadow, 14.0, Color(0.02, 0.04, 0.02, 0.35))
			var fwd := (finish - start).normalized()
			var right := fwd.orthogonal()
			var hull := PackedVector2Array([plane + fwd * 22.0, plane - fwd * 14.0 + right * 24.0, plane - fwd * 8.0, plane - fwd * 14.0 - right * 24.0])
			draw_colored_polygon(hull, Color(0.32, 0.36, 0.34, 0.92))
			draw_polyline(hull, Color(0.75, 1.0, 0.45, 0.9), 1.6, true)

func _draw_orbital_strike(ev: Dictionary) -> void:
	var pos: Vector2 = ev.pos
	var r := float(ev.radius)
	var age := float(ev.age)
	var delay := maxf(0.1, float(ev.delay))
	if age < delay:
		var prog := clampf(age / delay, 0.0, 1.0)
		var blink := 0.55 + 0.45 * sin(_clock * 14.0)
		draw_colored_polygon(Iso.ground_circle(pos, r, 48), Color(1.0, 0.32, 0.14, 0.09 * blink))
		Iso.outline(self, Iso.ground_circle(pos, r, 48), Color(1.0, 0.42, 0.18, 0.85 * blink), 2.4)
		Iso.outline(self, Iso.ground_circle(pos, maxf(8.0, r * (1.0 - prog)), 40), Color(1.0, 0.82, 0.32, 0.95), 2.2)
		# 最后 0.85 秒画出灼热坠落陨石尾迹
		if delay - age <= 0.85:
			var fall := clampf(1.0 - (delay - age) / 0.85, 0.0, 1.0)
			var sky := pos + RA2Art.art_dir(Vector2(-120.0, -480.0))
			var meteor := sky.lerp(pos, fall)
			draw_line(meteor + RA2Art.art_dir(Vector2(-32.0, -125.0)), meteor, Color(1.0, 0.55, 0.18, 0.72), 6.0, true)
			draw_circle(meteor, 10.0 + float(ev.get("rank", 1)) * 3.0, Color(1.0, 0.92, 0.62, 0.95))

func _draw_orbital_blast(ev: Dictionary) -> void:
	var t := clampf(float(ev.age) / maxf(0.1, float(ev.duration)), 0.0, 1.0)
	var pos: Vector2 = ev.pos
	var r := float(ev.radius)
	var a := 1.0 - t
	var ring_r := r * (0.2 + 0.95 * t)
	draw_colored_polygon(Iso.ground_circle(pos, ring_r, 48), Color(1.0, 0.45, 0.12, 0.32 * a * a))
	Iso.outline(self, Iso.ground_circle(pos, ring_r, 48), Color(1.0, 0.78, 0.3, 0.95 * a), 3.4 if bool(ev.get("major", true)) else 2.0)
	if t < 0.45:
		var core_a := 1.0 - t / 0.45
		draw_circle(pos, r * 0.35 * (1.0 - t * 0.4), Color(1.0, 0.96, 0.78, 0.85 * core_a))

func _draw_magnetic_satellite(ev: Dictionary) -> void:
	var pos: Vector2 = ev.pos
	var age := float(ev.age)
	var delay := float(ev.get("delay", 2.0))
	var dur := maxf(0.1, float(ev.get("duration", 8.0)))
	var r := float(ev.get("pull_radius", 45.0))
	if age < delay:
		var prog := clampf(age / maxf(0.1, delay), 0.0, 1.0)
		Iso.outline(self, Iso.ground_circle(pos, r, 40), Color(0.45, 0.88, 1.0, 0.7), 2.0)
		Iso.outline(self, Iso.ground_circle(pos, r * (1.0 - prog), 32), Color(0.8, 0.98, 1.0, 0.9), 2.0)
		return
	var active_t := clampf((age - delay) / dur, 0.0, 1.0)
	var fade := clampf((1.0 - active_t) * 6.0, 0.0, 1.0)
	draw_colored_polygon(Iso.ground_circle(pos, r, 44), Color(0.28, 0.78, 1.0, 0.22 * fade))
	Iso.outline(self, Iso.ground_circle(pos, r, 44), Color(0.7, 0.96, 1.0, 0.92 * fade), 2.6)
	# 从天空倾泻的磁力引力光柱
	var top := pos + RA2Art.art_dir(Vector2(0.0, -340.0))
	draw_line(top, pos, Color(0.32, 0.82, 1.0, 0.36 * fade), r * 0.85, true)
	draw_line(top, pos, Color(0.84, 0.98, 1.0, 0.82 * fade), r * 0.28, true)
	# 上升螺旋光环
	for i in 5:
		var h_frac := fmod(_clock * 0.85 + float(i) * 0.2, 1.0)
		var ring_pos := pos.lerp(top, h_frac)
		var rr := r * lerpf(1.0, 0.35, h_frac)
		Iso.outline(self, Iso.ground_circle(ring_pos, rr, 28), Color(0.68, 0.96, 1.0, 0.72 * fade * (1.0 - h_frac * 0.5)), 1.8)

func _draw_magnetic_singularity(ev: Dictionary) -> void:
	if ev.get("vacuum",false):
		vacuum_art_layers(get_canvas_item(), _glow_item if _glow_item.is_valid() else get_canvas_item(), ev.pos, ev.radius, ev)
		return
	var pos: Vector2 = ev.pos
	var age := float(ev.age)
	var delay := float(ev.get("delay", 5.0))
	var dur := maxf(0.1, float(ev.get("duration", 10.0)))
	var r := float(ev.get("radius", 300.0))
	if age < delay:
		var prog := clampf(age / maxf(0.1, delay), 0.0, 1.0)
		var blink := 0.55 + 0.45 * sin(_clock * 12.0)
		Iso.outline(self, Iso.ground_circle(pos, r, 56), Color(0.72, 0.42, 1.0, 0.75 * blink), 2.4)
		Iso.outline(self, Iso.ground_circle(pos, maxf(12.0, r * (1.0 - prog)), 44), Color(0.88, 0.7, 1.0, 0.95), 2.2)
		return
	var active_t := clampf((age - delay) / dur, 0.0, 1.0)
	var fade := clampf((1.0 - active_t) * 6.0, 0.0, 1.0)
	draw_colored_polygon(Iso.ground_circle(pos, r, 64), Color(0.32, 0.12, 0.62, 0.2 * fade))
	Iso.outline(self, Iso.ground_circle(pos, r, 64), Color(0.76, 0.5, 1.0, 0.88 * fade), 2.8)
	# 向心收缩漩涡环
	for i in 4:
		var ring_f := 1.0 - fmod(_clock * 0.65 + float(i) * 0.25, 1.0)
		Iso.outline(self, Iso.ground_circle(pos, r * ring_f, 48), Color(0.62, 0.82, 1.0, 0.62 * fade * ring_f), 2.0)
	# 6 条电磁触手弧线
	for i in 6:
		var base_ang := _clock * 2.2 + float(i) * TAU / 6.0
		var pts := PackedVector2Array()
		for seg in 10:
			var frac := float(seg) / 9.0
			var ang := base_ang + frac * 1.15 + sin(_clock * 14.0 + float(seg)) * 0.08
			pts.append(pos + Vector2.from_angle(ang) * (r * 0.92 * frac))
		draw_polyline(pts, Color(0.75, 0.65, 1.0, 0.78 * fade), 2.2, true)
	draw_circle(pos, 18.0 + 4.0 * sin(_clock * 10.0), Color(0.12, 0.04, 0.25, 0.95 * fade))
	draw_arc(pos, 22.0, 0.0, TAU, 32, Color(0.78, 0.92, 1.0, 0.95 * fade), 2.8, true)

const VACUUM_TARGET = preload("res://assets/ra3/t1_soviet/support/Target_Soviet_VacuumImploder.png")
const VACUUM_RAYS = preload("res://assets/ra3/t1_soviet/support/FXLightRays01.png")
const VACUUM_DUST = preload("res://assets/ra3/t1_soviet/support/FXFire04.png")
const VACUUM_SPARK = preload("res://assets/ra3/t1_soviet/support/FXStreak.png")

const VACUUM_FLASH = preload("res://assets/ra3/t1_soviet/support/FXFireGrid.png")
const VACUUM_LIGHT = preload("res://assets/ra3/t1_soviet/support/FXLenzFlare01.png")
const VACUUM_RING = preload("res://assets/ra3/t1_soviet/support/FXRing01.png")

static func _atlas_item(item: RID, texture: Texture2D, cols: int, phase: float, size: float, alpha: float) -> void:
	var frame := clampi(int(phase * cols * cols), 0, cols * cols - 1)
	var cell := texture.get_size() / float(cols)
	var uv := Rect2(Vector2(frame % cols, floori(float(frame) / float(cols))) * cell, cell)
	RenderingServer.canvas_item_add_texture_rect_region(item, Rect2(-Vector2.ONE * size * 0.5, Vector2.ONE * size), texture.get_rid(), uv, Color(1, 1, 1, alpha))

const MIST = preload("res://assets/ra3/t1_soviet/support/FXWaterFall.png")
const SMOKE = preload("res://assets/ra3/t1_soviet/support/FXFactorySmoke01.png")

static func _water_burst_layers(alpha_item: RID, glow_item: RID, center: Vector2, radius: float, frame: float, fade: float) -> void:
	# Wavefront 8..15, 50..60 units/s. FXRing01 is black-backed additive; mist/smoke carry real alpha.
	for i in 5:
		var age := fposmod(frame - i * 21.0, 105.0)
		if frame < i * 21.0: continue
		var r: float = radius * (8.0 + 1.75 * i + age * (50.0 + 2.5 * i) / 30.0) / 200.0
		RenderingServer.canvas_item_add_set_transform(glow_item, Transform2D(0.0, Vector2(1.0, 0.62), 0.0, center))
		RenderingServer.canvas_item_add_texture_rect(glow_item, Rect2(-Vector2.ONE * r, Vector2.ONE * r * 2.0), VACUUM_RING.get_rid(), false, Color(0.62, 0.9, 1.0, 0.6 * (1.0 - age / 105.0) * fade))
	RenderingServer.canvas_item_add_set_transform(glow_item, Transform2D.IDENTITY)
	for i in 44:
		var smoke := i >= 32
		var life := float(20 + i % 12 * 5) if smoke else 100.0
		var born := 10.0 + (i % 5) if smoke else floorf((frame - i * 3.0) / 100.0) * 100.0 + i * 3.0
		var phase := (frame - born) / life
		if born < 0 or born >= 200 or phase < 0 or phase >= 1: continue
		var dir := Vector2.from_angle(i * 2.4)
		var offset := dir * Vector2(1, 0.55) * (0.12 + 0.48 * phase) - Vector2(0, phase * (0.6 if smoke else 0.25))
		var extent := radius * (0.05 + 0.26 * phase if smoke else 0.15 + 0.05 * (i % 4) / 3.0)
		RenderingServer.canvas_item_add_set_transform(alpha_item, Transform2D(dir.angle() + phase, Vector2.ONE, 0.0, center + offset * radius))
		RenderingServer.canvas_item_add_texture_rect(alpha_item, Rect2(-Vector2.ONE * extent, Vector2.ONE * 2.0 * extent), (SMOKE if smoke else MIST).get_rid(), false, Color(0.8, 0.93, 1.0, sin(phase * PI) * 0.46 * fade))
	RenderingServer.canvas_item_add_set_transform(alpha_item, Transform2D.IDENTITY)

static func vacuum_art_layers(alpha_item: RID, glow_item: RID, center: Vector2, radius: float, ev: Dictionary) -> void:
	var t := float(ev.age) - float(ev.get("delay", 3.0))
	if t < 0:
		RenderingServer.canvas_item_add_texture_rect(glow_item, Rect2(center - Vector2.ONE * radius, Vector2.ONE * radius * 2.0), VACUUM_TARGET.get_rid(), false, Color(1, 1, 1, 0.7 + 0.25 * cos(t * 10.0)))
		return
	# SDK particle times use 30 fps. Route black-backed textures strictly to glow_item (additive).
	var frame := t * 30.0
	var fade := clampf((float(ev.get("duration", 8.0)) - t) * 2.0, 0.0, 1.0)
	if ev.get("over_water", false):
		_water_burst_layers(alpha_item, glow_item, center, radius, frame, fade)
	if frame >= 10.0 and frame < 130.0:
		RenderingServer.canvas_item_add_set_transform(glow_item, Transform2D(t * 0.7, Vector2.ONE, 0.0, center))
		var extent := Vector2.ONE * radius * 0.68
		RenderingServer.canvas_item_add_texture_rect(glow_item, Rect2(-extent, extent * 2.0), VACUUM_RAYS.get_rid(), false, Color(1, 0.85, 0.65, minf(1.0, (130.0 - frame) / 20.0)))
	for i in 48:
		var dust := i < 24
		var life := 30.0 if dust else 10.0 + float(i % 11)
		var age := frame - (20.0 if dust else 30.0)
		var born := floorf(age / life - fposmod(i * 0.618, 1.0)) * life + life * fposmod(i * 0.618, 1.0)
		if born < 0 or born >= (100.0 if dust else 150.0): continue
		var phase := (age - born) / life
		var angle := i * 2.4 + phase * 0.45
		var distance := maxf(0.0, 200.0 - born - (1.0 + i % 5) * life * phase)
		var xf := Transform2D(angle, Vector2.ONE, 0.0, center + Vector2.from_angle(angle) * radius * distance / 200.0)
		if dust:
			RenderingServer.canvas_item_add_set_transform(alpha_item, xf)
			_atlas_item(alpha_item, VACUUM_DUST, 6, phase, (30.0 + i % 11) * radius / 200.0, minf(1.0, 2.0 * (1.0 - phase)))
		else:
			RenderingServer.canvas_item_add_set_transform(glow_item, xf)
			var size := Vector2(0.19, 0.012) * radius
			RenderingServer.canvas_item_add_texture_rect(glow_item, Rect2(-size * 0.5, size), VACUUM_SPARK.get_rid(), false, Color(1, 0.78, 0.55, sin(phase * PI)))
	var flash := frame - 150.0
	if flash >= 0.0 and flash < 80.0:
		for i in 20:
			var phase := (flash - i) / (30.0 + i % 11 * 3.0)
			if phase < 0.0 or phase >= 1.0: continue
			var angle := i * 2.4
			RenderingServer.canvas_item_add_set_transform(glow_item, Transform2D(angle, Vector2.ONE, 0.0, center + Vector2.from_angle(angle) * radius * (10.0 + i * 6.0) / 200.0))
			_atlas_item(glow_item, VACUUM_FLASH, 4, phase, radius * (20.0 + i % 11) / 200.0, 1.0 - phase)
		RenderingServer.canvas_item_add_set_transform(glow_item, Transform2D(0.0, Vector2.ONE, 0.0, center))
		var ring := Vector2.ONE * radius * minf(1.0, flash / 30.0)
		RenderingServer.canvas_item_add_texture_rect(glow_item, Rect2(-ring, ring * 2.0), VACUUM_RING.get_rid(), false, Color(1, 0.78, 0.5, exp(-flash / 15.0)))
	RenderingServer.canvas_item_add_set_transform(glow_item, Transform2D(0.0, Vector2.ONE, 0.0, center))
	var glow := Vector2.ONE * radius * (0.22 + 0.45 * exp(-absf(flash) / 7.0))
	RenderingServer.canvas_item_add_texture_rect(glow_item, Rect2(-glow, glow * 2.0), VACUUM_LIGHT.get_rid(), false, Color(1, 0.84, 0.65, fade))
	RenderingServer.canvas_item_add_set_transform(glow_item, Transform2D.IDENTITY)
	RenderingServer.canvas_item_add_set_transform(alpha_item, Transform2D.IDENTITY)

static func vacuum_art(canvas: CanvasItem, center: Vector2, radius: float, ev: Dictionary) -> void:
	vacuum_art_layers(canvas.get_canvas_item(), canvas.get_canvas_item(), center, radius, ev)
