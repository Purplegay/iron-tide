extends RefCounted
## Native TERROR SHP infantry legs/motion + 6 high-detail 256px AI-painted PBR metallic stickers
## for Soviet Hero "Sparkcore (燃芯)":
##   - Heavy riveted dark-iron breastplate, twin pauldrons, glowing copper shoulder conduits & Soviet red trenchcoat (front & back!)
##   - Triple thermobaric pressurized backpack canisters (yellow/black hazard bands, coiled heating filaments, pressure gauge)
##   - Curved battle-scarred EOD steel blast shield with copper rivets
##   - Red-star welded blast helmet with glowing molten-orange goggles & respirator
##   - Copper-banded heavy steel directional breach launcher
## Plus crisp live metallic specular sweep highlights on breastplate, helmet & shield!

const TORSO_FRONT := preload("res://assets/cosmetics/heroes/sparkcore_torso_front.png")
const TORSO_BACK := preload("res://assets/cosmetics/heroes/sparkcore_torso_back.png")
const PACK_TEX := preload("res://assets/cosmetics/heroes/sparkcore_pack.png")
const SHIELD_TEX := preload("res://assets/cosmetics/heroes/sparkcore_shield.png")
const HELMET_TEX := preload("res://assets/cosmetics/heroes/sparkcore_helmet.png")
const LAUNCHER_TEX := preload("res://assets/cosmetics/heroes/sparkcore_launcher.png")

var model_3d: Ra3HeroInfantryModel
var original_filter: int = CanvasItem.TEXTURE_FILTER_PARENT_NODE
var clock := 0.0

const SKIN_3D_KEYS := {
	"E1": "sentinel",
	"E2": "ember",
	"TANY": "tanya",
	"BORIS": "boris",
}

static func hero_key_for(actor) -> String:
	if actor == null:
		return ""
	var uid := str(actor.unit_id)
	var sp: Dictionary = actor.special
	if uid == "TERROR" and sp.get("academy_hero") == "TERROR" and sp.has("sparkcore") and (BattleRequest.extensions_enabled() or actor.has_method("cosmetic_preview_travel")):
		return "sparkcore"
	if SKIN_3D_KEYS.has(uid) and sp.get("academy_hero") == uid and bool(sp.get("hero_skin", false)):
		if uid in ["E1", "E2"] and bool(sp.get("hero_skin_pixel", false)):
			return ""
		return str(SKIN_3D_KEYS[uid])
	return ""

static func handles(actor) -> bool:
	return not hero_key_for(actor).is_empty()

static func clear_if_needed(actor) -> void:
	if actor == null:
		return
	var script_ref = load("res://scripts/units/sparkcore_art.gd")
	if actor.hero_art != null and actor.hero_art.get_script() == script_ref:
		actor.texture_filter = actor.hero_art.original_filter
		actor.hero_art = null
	var old_m: Node = actor.get_node_or_null("Ra3HeroInfantryModel")
	if old_m != null:
		actor.remove_child(old_m)
		old_m.queue_free()

static func configure(actor, color: Color) -> void:
	if DisplayServer.get_name() == "headless":
		return
	var key := hero_key_for(actor)
	if key.is_empty():
		clear_if_needed(actor)
		return
	var script_ref = load("res://scripts/units/sparkcore_art.gd")
	if actor.hero_art == null or actor.hero_art.get_script() != script_ref:
		var inst = script_ref.new()
		inst.original_filter = actor.texture_filter
		actor.hero_art = inst
	var art = actor.hero_art
	art.model_3d = Ra3HeroInfantryModel.attach(actor, key)
	if art.model_3d != null:
		art.model_3d.set_house_color(color)
		# SubViewportTexture already includes full RA3 3D shading + 12-house remap; clear 2D remap shader
		actor.material = null
		actor.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		art.model_3d.tick_model(0.0)

func tick(actor, dt: float) -> void:
	if is_instance_valid(model_3d):
		model_3d.tick_model(dt)

func draw_on(actor) -> void:
	if not is_instance_valid(model_3d):
		return
	var alpha: float = preload("res://scripts/units/ra3_cloak_visual.gd").opacity(actor) * cloak_factor(actor)
	var lift: float = float(actor._visual_lift()) + arc_lift(actor)
	model_3d.draw_on(actor, alpha, lift)
	actor._art_frame = 0
	actor._turret_draw_rect = Rect2()

func muzzle(actor) -> Vector2:
	var dir := Vector2.from_angle(actor.hull_angle)
	var prone: bool = actor != null and actor.has_method("is_prone") and bool(actor.is_prone())
	return actor.global_position + dir * (18.0 if prone else 14.0) + RA2Art.art_dir(Vector2(0.0, -6.0 if prone else -14.0))

func center(actor) -> Vector2:
	var prone: bool = actor != null and actor.has_method("is_prone") and bool(actor.is_prone())
	return actor.global_position + RA2Art.art_dir(Vector2(0.0, -7.5 if prone else -16.0))

func hits(actor, world_point: Vector2) -> bool:
	var local := Iso.dir(world_point - actor.presentation_position())
	if actor._body_bounds.has_area():
		return actor._body_bounds.grow(4.0).has_point(local)
	return world_point.distance_to(actor.global_position) <= actor.radius + 10.0

func view_bounds() -> Rect2:
	return Rect2(-26.0, -48.0, 52.0, 56.0)

static func install_preview(actor) -> void:
	actor.special.academy_hero = "TERROR"
	actor.special.sparkcore = {"escape_cd": 0.0, "shield_hp": 120.0, "reserve_ready": true, "side": actor.side}
	actor.refresh_house_color()

static func preview_material() -> ShaderMaterial:
	return null

static func arc_lift(actor) -> float:
	if actor == null or actor.unit_id != "TERROR" or not actor.special.has("sparkcore"):
		return 0.0
	var state: Dictionary = actor.special.get("sparkcore", {})
	var leap_left := float(state.get("leap_left", 0.0))
	if leap_left > 0.0:
		var lt := clampf(leap_left / maxf(0.01, float(state.get("leap_dur", 0.42))), 0.0, 1.0)
		return sin(lt * PI) * 18.0
	return 0.0

static func cloak_factor(actor) -> float:
	if actor == null or actor.unit_id != "TERROR" or not actor.special.has("sparkcore"):
		return 1.0
	var state: Dictionary = actor.special.get("sparkcore", {})
	return 0.52 if float(state.get("stealth_left", 0.0)) > 0.0 else 1.0

static func draw_layer(actor, anchor: Vector2, facing: float, behind: bool, opacity: float) -> void:
	var state: Dictionary = actor.special.get("sparkcore", {})
	var alpha := opacity * cloak_factor(actor)
	var shade := Color(1.0, 1.0, 1.0, alpha)
	var transform: Transform2D = actor.body_draw_transform()
	var forward := Vector2.UP.rotated(-facing * TAU / RA2Art.INFANTRY_FACINGS)
	var left_shoulder := Vector2(forward.y, -forward.x)
	var right_shoulder := -left_shoulder
	var dashing := float(state.get("dash_left", 0.0)) > 0.0
	var leaping := float(state.get("leap_left", 0.0)) > 0.0
	var shield_hp := float(state.get("shield_hp", 0.0))
	var hot := bool(state.get("reserve_ready", false)) or dashing or int(state.get("run_stacks", 0)) > 0
	var t_anim := float(actor._anim) if "_anim" in actor else 0.0
	var uid_seed := float(actor.get_instance_id() % 17) * 0.43
	var pulse := 0.52 + 0.48 * sin(t_anim * 5.0 + uid_seed)
	var fast_p := 0.5 + 0.5 * sin(t_anim * 11.0 + uid_seed)
	var glint := pow(maxf(0.0, sin(t_anim * 2.2 + uid_seed)), 5.0)
	var facing_back := forward.y < -0.15

	# 0. Subtle warm thermobaric ground aura under boots (never muddies torso armor!)
	if behind and (hot or shield_hp > 1.0 or leaping):
		var ground_p := anchor + Vector2(0.0, 23.0)
		actor.draw_set_transform_matrix(transform * Transform2D(Vector2(1.0, 0.0), Vector2(0.0, 0.52), ground_p))
		actor.draw_circle(Vector2.ZERO, 13.5 + 1.8 * pulse, Color(1.0, 0.42, 0.08, 0.14 * pulse * alpha))
		actor.draw_arc(Vector2.ZERO, 12.2 + 1.2 * pulse, 0.0, TAU, 20, Color(1.0, 0.58, 0.16, (0.42 if hot else 0.25) * pulse * alpha), 1.35, true)
		actor.draw_set_transform_matrix(transform)

	# 1. Triple thermobaric backpack canisters (strict depth ordering: behind torso when facing front, on top when facing back)
	var pack_off := -forward * 4.8
	var pack_behind := pack_off.y < -0.05
	if pack_behind and behind:
		var pack_mount := anchor + Vector2(pack_off.x, pack_off.y * 0.44 + 7.0)
		var pack_w := lerpf(0.84, 1.02, absf(forward.y))
		var pack_mirror := -1.0 if forward.x < -0.1 else 1.0
		actor.draw_set_transform_matrix(transform * Transform2D(Vector2(pack_w * pack_mirror, 0.0), Vector2(0.0, 1.0), pack_mount))
		# Soft molten backlight halo hugging the canister edges so it radiates from behind the shoulders
		actor.draw_circle(Vector2(0.0, -1.5), 11.2 + 1.5 * pulse, Color(1.0, 0.42, 0.08, (0.24 if hot else 0.14) * pulse * alpha))
		actor.draw_texture_rect(PACK_TEX, Rect2(-7.8, -10.8, 15.6, 21.6), false, shade)
		# Crisp glowing coil tips peeking over shoulders
		for cx in [-4.5, 4.5]:
			actor.draw_circle(Vector2(cx, -4.2), 3.6, Color(1.0, 0.52, 0.12, (0.34 if hot else 0.20) * pulse * alpha))
			actor.draw_circle(Vector2(cx, -4.2), 1.35, Color(1.0, 0.90, 0.52, (0.72 if hot else 0.45) * pulse * alpha))

	# 2. Heavy dark-iron EOD breastplate, twin pauldrons, copper shoulder conduits & Soviet red trenchcoat!
	#    Layered cleanly over the native TERROR upper body while letting original running boots animate below!
	if not behind:
		var torso_mount := anchor + Vector2(forward.x * 0.5, 11.8)
		var torso_mirror := -1.0 if forward.x < -0.12 else 1.0
		var torso_w := lerpf(0.86, 1.04, absf(forward.y))
		actor.draw_set_transform_matrix(transform * Transform2D(Vector2(torso_w * torso_mirror, 0.0), Vector2(0.0, 1.0), torso_mount))
		var torso_tex: Texture2D = TORSO_BACK if facing_back else TORSO_FRONT
		actor.draw_texture_rect(torso_tex, Rect2(-10.8, -9.2, 21.6, 22.8), false, shade)
		# Glowing thermal pulse along the twin copper shoulder conduit tubes + crisp metallic specular glint
		for sx in [-4.2, 4.2]:
			actor.draw_circle(Vector2(sx, -6.2), 2.8, Color(1.0, 0.56, 0.14, 0.26 * pulse * alpha))
			actor.draw_circle(Vector2(sx, -6.2), 1.0, Color(1.0, 0.88, 0.46, 0.60 * pulse * alpha))
		if glint > 0.08 and not facing_back:
			var sp_col := Color(0.96, 0.98, 1.0, 0.55 * glint * alpha)
			actor.draw_line(Vector2(-3.2, -3.5), Vector2(2.6, -1.6), sp_col, 1.15, true)
			actor.draw_circle(Vector2(-5.4, -4.6), 1.4, Color(0.95, 0.98, 1.0, 0.46 * glint * alpha))

	# 3. Backpack drawn ON TOP of back armor when Sparkcore faces away from camera
	if (not pack_behind) and (not behind):
		var pack_mount := anchor + Vector2(pack_off.x, pack_off.y * 0.42 + 8.6)
		var pack_w := lerpf(0.86, 1.04, absf(forward.y))
		var pack_mirror := -1.0 if forward.x < -0.1 else 1.0
		actor.draw_set_transform_matrix(transform * Transform2D(Vector2(pack_w * pack_mirror, 0.0), Vector2(0.0, 1.0), pack_mount))
		actor.draw_circle(Vector2(0.0, 0.0), 11.4 + 1.5 * pulse, Color(1.0, 0.44, 0.08, (0.26 if hot else 0.16) * pulse * alpha))
		actor.draw_texture_rect(PACK_TEX, Rect2(-7.8, -10.8, 15.6, 21.6), false, shade)
		# Dual glowing thermobaric heating coil filaments (soft molten bloom + crisp golden core)
		for cx in [-4.4, 4.4]:
			actor.draw_circle(Vector2(cx, 0.0), 4.6, Color(1.0, 0.48, 0.10, (0.34 if hot else 0.22) * pulse * alpha))
			actor.draw_line(Vector2(cx, -2.6), Vector2(cx, 2.6), Color(1.0, 0.86, 0.42, (0.78 if hot else 0.48) * pulse * alpha), 1.5, true)

	# 4. Curved heavy EOD blast shield on left forearm
	var shield_push := 3.6 if (dashing or shield_hp > 1.0) else 2.2
	var shield_off := left_shoulder * 6.8 + forward * shield_push
	var shield_behind := shield_off.y < -0.18
	if shield_behind == behind:
		var shield_mount := anchor + Vector2(shield_off.x, shield_off.y * 0.50 + 13.0)
		var sh_w := lerpf(0.76, 1.06, absf(left_shoulder.y) * 0.55 + absf(forward.y) * 0.45)
		if dashing:
			sh_w *= 1.14
		var sh_mirror := -1.0 if left_shoulder.x < -0.15 else 1.0
		actor.draw_set_transform_matrix(transform * Transform2D(Vector2(sh_w * sh_mirror, 0.0), Vector2(0.0, 1.0), shield_mount))
		actor.draw_texture_rect(SHIELD_TEX, Rect2(-5.8, -9.6, 11.6, 19.2), false, shade)
		# Warm molten orange reflection in the blast shield top view-slit
		actor.draw_line(Vector2(-1.6, -4.4), Vector2(2.4, -4.4), Color(1.0, 0.68, 0.24, 0.45 * pulse * alpha), 1.2, true)
		if glint > 0.05:
			actor.draw_line(Vector2(-3.2, -7.2), Vector2(2.4, -3.4), Color(0.95, 0.98, 1.0, 0.52 * glint * alpha), 1.15, true)
		if shield_hp > 1.0 or dashing:
			# Layered glowing thermal deflection energy barrier arc in front of blast shield!
			actor.draw_arc(Vector2(0.8, 0.0), 10.6, -PI * 0.48, PI * 0.48, 18, Color(1.0, 0.48, 0.12, 0.34 * pulse * alpha), 4.2, true)
			actor.draw_arc(Vector2(0.8, 0.0), 10.6, -PI * 0.48, PI * 0.48, 18, Color(1.0, 0.86, 0.46, (0.72 + 0.24 * fast_p) * alpha), 1.45, true)
			actor.draw_arc(Vector2(1.4, 0.0), 13.2, -PI * 0.36, PI * 0.36, 14, Color(1.0, 0.62, 0.20, 0.42 * pulse * alpha), 1.0, true)

	# 5. Directional demolition breach launcher on right hand
	var gun_off := right_shoulder * 5.8 + forward * 3.0
	var gun_behind := gun_off.y < -0.22
	if gun_behind == behind:
		var gun_mount := anchor + Vector2(gun_off.x, gun_off.y * 0.48 + 13.4)
		var aim_dir := Vector2(forward.x, forward.y * 0.56).normalized()
		if aim_dir.length_squared() < 0.01:
			aim_dir = Vector2.RIGHT
		var flip_y := -1.0 if aim_dir.x < -0.12 else 1.0
		actor.draw_set_transform_matrix(transform * Transform2D(aim_dir.angle(), Vector2(1.0, flip_y), 0.0, gun_mount))
		actor.draw_texture_rect(LAUNCHER_TEX, Rect2(-5.4, -6.2, 16.4, 12.8), false, shade)
		# Crisp layered molten muzzle glow + hot white core + tiny dancing ember sparks!
		var mz_p := Vector2(9.6, -0.3 * flip_y)
		var mz_str := (1.0 if (hot or leaping or dashing) else 0.68) * alpha
		actor.draw_circle(mz_p, 5.8 + 1.4 * pulse, Color(1.0, 0.42, 0.08, 0.26 * mz_str * pulse))
		actor.draw_circle(mz_p, 3.0 + 0.7 * pulse, Color(1.0, 0.68, 0.22, 0.56 * mz_str * pulse))
		actor.draw_circle(mz_p, 1.35 + 0.35 * fast_p, Color(1.0, 0.96, 0.74, 0.92 * mz_str))
		if hot or dashing:
			for si in 2:
				var sp_t := fposmod(t_anim * 2.6 + float(si) * 0.52 + uid_seed, 1.0)
				var sp_pos := mz_p + Vector2(3.0 + sp_t * 6.5, sin(sp_t * 9.0 + float(si) * 2.5) * 2.6)
				actor.draw_circle(sp_pos, (1.15 - sp_t * 0.7), Color(1.0, 0.82, 0.32, (1.0 - sp_t) * 0.88 * alpha))

	# 6. Soviet red-star welded EOD helmet + glowing molten-orange goggles + rising hot embers (always foreground)
	if not behind:
		var helm_mount := anchor + Vector2(forward.x * 0.6, 3.0 + forward.y * 0.35)
		var helm_mirror := -1.0 if forward.x < -0.15 else 1.0
		actor.draw_set_transform_matrix(transform * Transform2D(Vector2(helm_mirror, 0.0), Vector2(0.0, 1.0), helm_mount))
		actor.draw_texture_rect(HELMET_TEX, Rect2(-5.6, -6.6, 11.2, 13.0), false, shade)
		# Crisp specular crown highlight on welded steel dome
		if glint > 0.06:
			actor.draw_arc(Vector2(-0.6, -2.4), 3.0, -PI * 0.85, -PI * 0.25, 8, Color(1.0, 1.0, 1.0, 0.62 * glint * alpha), 1.05, true)
		# Glowing molten-orange tactical visor bloom + sharp golden gleam bar!
		if forward.y >= -0.20:
			var visor_c := Vector2(0.7, 0.6)
			actor.draw_circle(visor_c, 4.4 + 0.7 * pulse, Color(1.0, 0.46, 0.08, 0.30 * pulse * alpha))
			actor.draw_line(Vector2(-1.6, 0.6), Vector2(2.8, 0.6), Color(1.0, 0.76, 0.26, 0.80 * alpha), 2.2, true)
			actor.draw_line(Vector2(-1.0, 0.5), Vector2(2.2, 0.5), Color(1.0, 0.96, 0.74, (0.72 + 0.24 * fast_p) * alpha), 0.95, true)

		# 3 delicate rising molten ember sparks drifting up from the thermobaric backpack canisters!
		actor.draw_set_transform_matrix(transform)
		var ember_origin := anchor + Vector2(-forward.x * 3.8, 2.5)
		for ei in 3:
			var et := fposmod(t_anim * 0.85 + float(ei) * 0.333 + uid_seed * 0.2, 1.0)
			var ex := ember_origin.x + sin(et * 6.5 + float(ei) * 2.1) * 4.5 + (float(ei) - 1.0) * 3.2
			var ey := ember_origin.y - et * 15.0
			var ea := sin(et * PI) * (0.90 if hot else 0.58) * alpha
			var er := (1.35 - et * 0.55)
			actor.draw_circle(Vector2(ex, ey), er * 2.1, Color(1.0, 0.45, 0.10, ea * 0.34))
			actor.draw_circle(Vector2(ex, ey), er, Color(1.0, 0.92, 0.54, ea))

	actor.draw_set_transform_matrix(transform)

static func draw_preview(canvas, foot: Vector2, width: float, frame: int, tint: Color, pose_idx := 0) -> void:
	var ra2: Dictionary = RA2Art.art("TERROR")
	var facing_8 := posmod(roundi(float(frame) / 4.0), 8)
	var sc := maxf(1.2, width / 26.0)
	var lift := 10.0 * sc if pose_idx == 3 else 0.0
	var origin := foot - Vector2(0.0, lift)
	var forward := Vector2.UP.rotated(-float(facing_8) * TAU / 8.0)
	var left_shoulder := Vector2(forward.y, -forward.x)
	var right_shoulder := -left_shoulder
	var anchor := origin + Vector2(0.0, -18.0 * sc)
	var facing_back := forward.y < -0.15
	var pack_off := -forward * 4.8 * sc
	var pack_behind := pack_off.y < -0.05
	var shield_off := (left_shoulder * 6.8 + forward * (3.6 if pose_idx == 3 else 2.2)) * sc
	var gun_off := (right_shoulder * 5.8 + forward * 3.0) * sc

	# 1. Behind backpack / shield / gun
	if pack_behind:
		var pm := anchor + Vector2(pack_off.x, pack_off.y * 0.44 + 7.0 * sc)
		var pw := lerpf(0.84, 1.02, absf(forward.y)) * sc
		var pmir := -1.0 if forward.x < -0.1 else 1.0
		canvas.draw_set_transform_matrix(Transform2D(Vector2(pw * pmir, 0.0), Vector2(0.0, sc), pm))
		canvas.draw_texture_rect(PACK_TEX, Rect2(-7.8, -10.8, 15.6, 21.6), false, tint)
	if shield_off.y < -0.18:
		var sm := anchor + Vector2(shield_off.x, shield_off.y * 0.50 + 13.0 * sc)
		var sw := lerpf(0.76, 1.06, absf(left_shoulder.y) * 0.55 + absf(forward.y) * 0.45) * sc
		var smir := -1.0 if left_shoulder.x < -0.15 else 1.0
		canvas.draw_set_transform_matrix(Transform2D(Vector2(sw * smir, 0.0), Vector2(0.0, sc), sm))
		canvas.draw_texture_rect(SHIELD_TEX, Rect2(-5.8, -9.6, 11.6, 19.2), false, tint)
	if gun_off.y < -0.22:
		var gm := anchor + Vector2(gun_off.x, gun_off.y * 0.48 + 13.4 * sc)
		var ad := Vector2(forward.x, forward.y * 0.56).normalized()
		if ad.length_squared() < 0.01: ad = Vector2.RIGHT
		var fy := -1.0 if ad.x < -0.12 else 1.0
		canvas.draw_set_transform_matrix(Transform2D(ad.angle(), Vector2(sc, sc * fy), 0.0, gm))
		canvas.draw_texture_rect(LAUNCHER_TEX, Rect2(-5.4, -6.2, 16.4, 12.8), false, tint)
	canvas.draw_set_transform_matrix(Transform2D.IDENTITY)

	# 2. Original native TERROR SHP body/legs underneath
	if not ra2.is_empty() and ra2.get("tex") != null:
		var seq: Dictionary = ra2.get("seq", {})
		var nm := "Walk" if (pose_idx == 1 or pose_idx == 2) else "Guard"
		var fidx := RA2Art.seq_frame(seq, nm, facing_8, pose_idx % 6)
		if fidx < 0: fidx = facing_8
		var src := RA2Art.src_rect(ra2, fidx)
		var sz := RA2Art.frame_size(ra2)
		var a := RA2Art.span_anchor(ra2, Vector4i(0, 8, 0, 0))
		var dscale := 0.88 * sc
		var rect := Rect2(origin + Vector2(-a.x * dscale, 3.0 * sc - a.y * dscale), sz * dscale)
		canvas.draw_texture_rect_region(ra2.tex, rect, src, tint)

	# 3. Front torso armor (dark-iron breastplate + pauldrons + red trenchcoat), front pack/shield/gun & red-star helmet
	var tm := anchor + Vector2(forward.x * 0.5 * sc, 11.8 * sc)
	var tmir := -1.0 if forward.x < -0.12 else 1.0
	var tw := lerpf(0.86, 1.04, absf(forward.y)) * sc
	canvas.draw_set_transform_matrix(Transform2D(Vector2(tw * tmir, 0.0), Vector2(0.0, sc), tm))
	canvas.draw_texture_rect(TORSO_BACK if facing_back else TORSO_FRONT, Rect2(-10.8, -9.2, 21.6, 22.8), false, tint)

	if not pack_behind:
		var pm := anchor + Vector2(pack_off.x, pack_off.y * 0.42 + 8.6 * sc)
		var pw := lerpf(0.86, 1.04, absf(forward.y)) * sc
		var pmir := -1.0 if forward.x < -0.1 else 1.0
		canvas.draw_set_transform_matrix(Transform2D(Vector2(pw * pmir, 0.0), Vector2(0.0, sc), pm))
		canvas.draw_texture_rect(PACK_TEX, Rect2(-7.8, -10.8, 15.6, 21.6), false, tint)
	if shield_off.y >= -0.18:
		var sm := anchor + Vector2(shield_off.x, shield_off.y * 0.50 + 13.0 * sc)
		var sw := lerpf(0.76, 1.06, absf(left_shoulder.y) * 0.55 + absf(forward.y) * 0.45) * sc
		var smir := -1.0 if left_shoulder.x < -0.15 else 1.0
		canvas.draw_set_transform_matrix(Transform2D(Vector2(sw * smir, 0.0), Vector2(0.0, sc), sm))
		canvas.draw_texture_rect(SHIELD_TEX, Rect2(-5.8, -9.6, 11.6, 19.2), false, tint)
	if gun_off.y >= -0.22:
		var gm := anchor + Vector2(gun_off.x, gun_off.y * 0.48 + 13.4 * sc)
		var ad := Vector2(forward.x, forward.y * 0.56).normalized()
		if ad.length_squared() < 0.01: ad = Vector2.RIGHT
		var fy := -1.0 if ad.x < -0.12 else 1.0
		canvas.draw_set_transform_matrix(Transform2D(ad.angle(), Vector2(sc, sc * fy), 0.0, gm))
		canvas.draw_texture_rect(LAUNCHER_TEX, Rect2(-5.4, -6.2, 16.4, 12.8), false, tint)

	var hm := anchor + Vector2(forward.x * 0.6 * sc, (3.0 + forward.y * 0.35) * sc)
	var hmir := -1.0 if forward.x < -0.15 else 1.0
	canvas.draw_set_transform_matrix(Transform2D(Vector2(sc * hmir, 0.0), Vector2(0.0, sc), hm))
	canvas.draw_texture_rect(HELMET_TEX, Rect2(-5.6, -6.6, 11.2, 13.0), false, tint)
	canvas.draw_set_transform_matrix(Transform2D.IDENTITY)
