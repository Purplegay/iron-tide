extends RefCounted
## Native TANY/BORIS outfit SHP animations + 256px AI-painted PBR metallic equipment stickers
## matching approved concepts:
##   - tanya-neon-breaker-v1.png (Cyberpunk spine-pack, leather/titanium jacket, 00:30 C4, holo visor)
##   - boris-red-surf-v1.png (Soviet field radio/tank pack, tactical carbine, red-star beret, MiG holo watch)

const SPINE := preload("res://assets/cosmetics/heroes/tanya_spine.png")
const TANYA_TORSO := preload("res://assets/cosmetics/heroes/tanya_torso.png")
const TANYA_C4 := preload("res://assets/cosmetics/heroes/tanya_c4.png")
const TANYA_VISOR := preload("res://assets/cosmetics/heroes/tanya_visor.png")

const BOTTLE := preload("res://assets/cosmetics/heroes/boris_pack.png")
const BLASTER := preload("res://assets/cosmetics/heroes/boris_rifle.png")
const BORIS_BERET := preload("res://assets/cosmetics/heroes/boris_beret.png")
const BORIS_WATCH := preload("res://assets/cosmetics/heroes/boris_watch.png")

const BODIES := {"TANY": preload("res://assets/cosmetics/skins/tany_outfit.png"), "BORIS": preload("res://assets/cosmetics/skins/boris_outfit.png")}
const TILE := Vector2(100, 80)
const NO_SOCKET: Array = []
const SOCKET_FILES := {
	"TANY": "res://assets/cosmetics/skins/tany_rig_sockets.json",
	"BORIS": "res://assets/cosmetics/skins/boris_rig_sockets.json",
}
# Single-facing idle sequences turn independently of the commanded direction.
const IDLE_FACINGS := {
	"TANY": [3,3,3,3,3,3,3,3,3,3,4,4,4,4,4, 5,5,5,5,5,5,5,5,5,5,5,5,5,5,5],
	"BORIS": [3,3,3,4,4,4,4,4,4,4,4,4,4,3,3, 5,5,5,5,5,4,4,4,4,4,4,4,4,4,4,4,4,5,5,5],
}
static var sockets: Dictionary = {}
static var star := PackedVector2Array()

static func draw_star(actor, head: Vector2) -> void:
	if star.is_empty():
		for i in 11:
			star.append(Vector2.UP.rotated(i * TAU / 10.0) * (4.8 if i % 2 == 0 else 2.1))
	var bar: Rect2 = actor.hp_bar_rect()
	var center := head + Vector2.UP * 12.0
	if actor.selected or actor.hp < actor.max_hp or actor._hp_flash > 0 or actor.shield_readout_amount() > 0:
		if absf(center.y - bar.get_center().y) < 9.0:
			center.y = bar.position.y - 7.0
	var pose := Transform2D(0.0, center)
	actor.draw_set_transform_matrix(actor.body_draw_transform() * pose)
	actor.draw_polyline(star, Color("#302518"), 3.2, true)
	actor.draw_polyline(star, Color("#ffe28b"), 1.5, true)
	actor.draw_set_transform_matrix(actor.body_draw_transform())

static func socket(id: String, frame: int) -> Array:
	if not sockets.has(id):
		sockets[id] = JSON.parse_string(FileAccess.get_file_as_string(SOCKET_FILES[id]))
	var frames: Array = sockets[id]
	return frames[frame] if frame >= 0 and frame < frames.size() else []

static func shot_origin(actor, fallback: Vector2) -> Vector2:
	if actor.embarked_in != null or actor._ra2.is_empty():
		return fallback
	var facing := RA2Art.facing_index(actor.hull_angle, 8)
	var frame := RA2Art.seq_frame(actor._seq, actor._fire_sequence(), facing, 0)
	var pins := socket(actor.unit_id, frame)
	if pins.is_empty():
		return fallback
	var body := RA2Art.draw_rect(actor._ra2, actor.radius, range(8), actor._visual_lift()).position
	var front := Vector2.UP.rotated(-facing * TAU / 8)
	var gun := Vector2(front.x * 14 + front.y * 2.4, front.y * 9 + 2.8)
	return actor.global_position + RA2Art.art_dir(body + Vector2(pins[0], pins[1]) + gun)

static func draw_body(actor, base: Vector2, frame: int, grade: Color) -> void:
	var cell := Vector2(frame % 16, frame / 16) * TILE
	actor.draw_texture_rect_region(BODIES[actor.unit_id], Rect2(base, TILE), Rect2(cell, TILE), grade)

static func draw_layer(actor, base: Vector2, pins: Array, frame: int, facing: int, behind: bool, opacity: float) -> void:
	var id: String = actor.unit_id
	var anchor := base + Vector2(pins[0], pins[1])
	var tanya := id == "TANY"
	var bearing := facing
	if frame >= 56 and frame < 56 + IDLE_FACINGS[id].size():
		bearing = IDLE_FACINGS[id][frame - 56]
	elif tanya and frame >= 292 and frame < 322:
		bearing = 3 if frame < 307 else 5
	elif actor._seq.has("Paradrop") and frame == int(actor._seq.Paradrop.start):
		bearing = 4
	var front := Vector2.UP.rotated(-bearing * TAU / 8.0)
	var wet := tanya and frame >= 292 and frame < 602
	var prone: bool = actor.is_prone()
	var transform: Transform2D = actor.body_draw_transform()
	var white := Color(1.0, 1.0, 1.0, opacity)
	var t_anim := float(actor._anim) if "_anim" in actor else 0.0
	var pulse := 0.55 + 0.45 * sin(t_anim * 5.2 + float(actor.get_instance_id() % 13) * 0.4)
	var mirror_x := -1.0 if front.x < -0.1 else 1.0
	var pack_behind := front.y > 0.0

	# 1. High-detail 256px PBR Back Equipment (Cyberpunk Spine+C4 Belt / Soviet Radio+Tank Pack)
	if behind == pack_behind:
		var mount := anchor - Vector2(front.x * 4.2, front.y * 2.2)
		var width := lerpf(0.72, 1.0, absf(front.y)) * mirror_x
		var height := 0.62 if wet else (0.78 if prone else 1.0)
		var rig := Transform2D(Vector2(width, 0.0), Vector2(0.0, height), mount)
		actor.draw_set_transform_matrix(transform * rig)
		if tanya:
			actor.draw_circle(Vector2(0.0, 0.0), 7.2, Color(0.98, 0.24, 0.72, 0.16 * pulse * opacity))
			actor.draw_texture_rect(SPINE, Rect2(-6.6, -6.8, 13.2, 15.0), false, white)
			if actor._fire_anim_time >= 0 or actor.special.has("c4_stage"):
				actor.draw_circle(Vector2(0.0, -0.5), 1.8, Color(0.55, 1.0, 0.94, 0.85 * pulse * opacity))
		else:
			actor.draw_texture_rect(BOTTLE, Rect2(-5.8, -8.4, 11.6, 16.8), false, white)
	else:
		# Front torso overlay: Tanya's cyberpunk leather-titanium jacket + glowing C4 hip pack / Boris's tactical strap & holo watch
		var chest := anchor + Vector2(front.x * 1.4, front.y * 1.2)
		var chest_w := lerpf(0.84, 1.0, absf(front.y)) * mirror_x
		var chest_h := 0.72 if wet else (0.82 if prone else 1.0)
		actor.draw_set_transform_matrix(transform * Transform2D(Vector2(chest_w, 0.0), Vector2(0.0, chest_h), chest))
		if tanya:
			actor.draw_texture_rect(TANYA_TORSO, Rect2(-7.2, -5.6, 14.4, 11.8), false, white)
			actor.draw_texture_rect(TANYA_C4, Rect2(2.0, 1.2, 5.2, 5.2), false, white)
			actor.draw_circle(Vector2(4.6, 3.6), 2.2, Color(1.0, 0.22, 0.68, 0.34 * pulse * opacity))
		else:
			var strap := Color(0.14, 0.16, 0.18, opacity)
			var offset := Vector2(2.8 * absf(front.y), 2.8)
			actor.draw_line(-offset, offset, strap, 2.2, true)
			actor.draw_texture_rect(BORIS_WATCH, Rect2(-6.2, 0.4, 5.4, 5.4), false, white)
			actor.draw_circle(Vector2(-3.5, 2.8), 2.6, Color(1.0, 0.24, 0.18, 0.34 * pulse * opacity))

	# 2. Boris's High-detail 256px PBR Customized Soviet Carbine / Laser Designator
	if not tanya and behind == (front.y < -0.1):
		var hand := anchor + Vector2(front.x * 3.8 + front.y * 2.4, 2.8 + front.y * 2.0)
		var barrel := Vector2(front.x, front.y * 0.55 + 0.08)
		var length_scale := lerpf(0.62, 1.0, absf(front.x))
		var axis := barrel.normalized() * length_scale
		var up := Vector2(0.0, 1.0) if absf(axis.x) > 0.34 else Vector2(1.0, 0.0)
		actor.draw_set_transform_matrix(transform * Transform2D(axis, up, hand))
		actor.draw_texture_rect(BLASTER, Rect2(-4.5, -5.0, 18.5, 10.0), false, white)
		if actor._fire_anim_time >= 0:
			actor.draw_circle(Vector2(13.8, -0.4), 2.2, Color(1.0, 0.36, 0.18, 0.72 * pulse * opacity))

	# 3. Headgear (Tanya's 256px Neon Holo-Visor / Boris's 256px Crimson Red-Star Beret + Radio Headset)
	if not behind:
		var head := base + Vector2(pins[2], pins[3])
		actor.draw_set_transform_matrix(transform * Transform2D(Vector2(mirror_x, 0.0), Vector2(0.0, 1.0), head))
		if tanya:
			actor.draw_texture_rect(TANYA_VISOR, Rect2(-4.6, -2.6, 9.2, 5.4), false, white)
			if front.y >= -0.1:
				actor.draw_circle(Vector2(1.1, 0.2), 2.1, Color(0.98, 0.24, 0.72, 0.36 * pulse * opacity))
				actor.draw_circle(Vector2(1.4, 0.2), 1.05, Color(0.55, 1.0, 0.94, 0.78 * pulse * opacity))
		else:
			actor.draw_texture_rect(BORIS_BERET, Rect2(-5.0, -5.2, 10.0, 9.2), false, white)
	actor.draw_set_transform_matrix(transform)
