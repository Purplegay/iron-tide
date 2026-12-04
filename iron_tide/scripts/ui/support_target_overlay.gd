class_name SupportTargetOverlay
extends RefCounted

const GroundProjection = preload("res://scripts/world/ground_projection.gd")
## 统一渲染所有战略支援（C&C4 指挥官支援/离子炮、RA3 机密协议、RA2/RA3 超级武器）的
## 释放瞄准预览 UI 与活跃场域/预警 UI，同时支持 2D 等距战场（hp_overlay）与 3D 舞台（Ra3World3DStage）。

const SovietSpecials = preload("res://scripts/units/soviet_specials.gd")
const Ra3Protocols = preload("res://scripts/rules/ra3_soviet_protocols.gd")
const ProtocolMapBridge = preload("res://scripts/rules/ra3_protocol_map_bridge.gd")
const ChronoPreview = preload("res://scripts/ui/chrono_target_preview.gd")
const StormPreview = preload("res://scripts/ui/storm_target_preview.gd")
const AmericanParadrop = preload("res://scripts/world/american_paradrop.gd")

const SPY_PLANE_PREVIEW_RADIUS := 300.0
const PARADROP_PREVIEW_RADIUS := 110.0

static var _test_screen_mouse := Vector2.INF
static var last_3d_aim_drawn := false
static var last_3d_skip_reason := ""
static var _unit_circle: PackedVector2Array = PackedVector2Array()

static func _get_unit_circle() -> PackedVector2Array:
	if _unit_circle.is_empty():
		_unit_circle.resize(65)
		for i in 65:
			_unit_circle[i] = Vector2.from_angle(TAU * float(i) / 64.0)
	return _unit_circle

static func _v2(raw) -> Vector2:
	if raw is Vector2:
		return raw
	if raw is Array and raw.size() >= 2:
		return Vector2(float(raw[0]), float(raw[1]))
	if raw is Dictionary:
		return Vector2(float(raw.get("x", 0.0)), float(raw.get("y", 0.0)))
	return Vector2.ZERO

static func _in_map(battle, point: Vector2) -> bool:
	if battle == null or not point.is_finite():
		return false
	var ms := float(battle.map_size)
	return point.x >= 0.0 and point.y >= 0.0 and point.x <= ms and point.y <= ms

## 只读查询当前瞄准中的支援快照（供 UI 提示、光标与无头回归测试复用）
static func preview_snapshot(battle, point: Vector2, screen_pos := Vector2.INF) -> Dictionary:
	if battle == null or not point.is_finite():
		return {}
	if "cnc4_pending_power" in battle and not str(battle.cnc4_pending_power).is_empty():
		var pid := str(battle.cnc4_pending_power)
		var sp := Cnc4PlayerPowers.spec_of(pid)
		if sp.is_empty():
			return {}
		var rad := float(sp.get("radius", 160.0))
		var target_mode := str(sp.get("target", "area"))
		var col := Color(str(sp.get("color", "#4ce6ff")))
		var valid := _in_map(battle, point) and Cnc4PlayerPowers.cast_reason(battle, "ally", pid).is_empty()
		var hit_allies := _collect_affected(battle, point, rad, target_mode, true)
		var hit_enemies := _collect_affected(battle, point, rad, target_mode, false)
		return {
			"kind": "cnc4_power",
			"id": pid,
			"name": str(sp.get("name", pid)),
			"short": str(sp.get("short", "")),
			"cost": int(sp.get("cost", 0)),
			"radius": rad,
			"color": col,
			"target": target_mode,
			"cursor": str(sp.get("cursor", "attack")),
			"valid": valid,
			"point": point,
			"sub_points": Cnc4PlayerPowers.preview_sub_points(pid, point),
			"affected_allies": hit_allies,
			"affected_enemies": hit_enemies,
		}
	if battle.command_mode == "ra3_protocol":
		var slot := str(battle._armed_protocol_slot)
		if slot.is_empty() or not Ra3Protocols.can_cast_slot(battle, "ally", slot):
			return {}
		var entry: Dictionary = Ra3Protocols.active_node_for_slot(battle, "ally", slot)
		var id := str(entry.get("id", ""))
		var m: Dictionary = Ra3Protocols.meta(id)
		var col := Color(str(m.get("color", "#73e8ff")))
		var target_kind := str(entry.get("target", "LOCATION"))
		var is_3d := ProtocolMapBridge.is_ra3_3d_map(battle)
		var valid := ProtocolMapBridge.ra3_point_in_bounds(battle, point) if is_3d else ProtocolMapBridge.ra2_point_in_bounds(battle, point)
		var obj_target = null
		if target_kind == "OBJECT":
			obj_target = ProtocolMapBridge.ra3_pick_irradiate_target(battle, point, 44.0, "ally", screen_pos) if is_3d else ProtocolMapBridge.ra2_pick_irradiate_target(battle, point, 44.0, "ally")
			valid = valid and obj_target != null
		var rad := maxf(30.0, float(m.get("pull_radius", entry.get("radius", 120.0))))
		if target_kind == "OBJECT":
			rad = maxf(24.0, float(obj_target.radius) + 10.0) if obj_target != null else 28.0
		return {
			"kind": "ra3_protocol",
			"id": id,
			"slot": slot,
			"name": str(m.get("name", slot)),
			"radius": rad,
			"color": col,
			"target": target_kind,
			"object_target": obj_target,
			"cursor": "power" if target_kind == "OBJECT" else "nuke",
			"valid": valid,
			"point": obj_target.global_position if obj_target != null else point,
		}
	if battle.command_mode == "superweapon" and battle.owns_superweapon(battle._armed_superweapon) and battle._armed_superweapon.sw_ready():
		var src = battle._armed_superweapon
		var sw_type := str(src.sw_type())
		var valid := _in_map(battle, point)
		var rad := 150.0 if str(src.building_id) == "R3S_IRON" else SovietSpecials.target_radius(sw_type)
		var col := _superweapon_color(sw_type)
		if sw_type == "SpyPlane":
			rad = SPY_PLANE_PREVIEW_RADIUS
		elif sw_type in ["AmerParaDrop", "ParaDrop"]:
			rad = PARADROP_PREVIEW_RADIUS
			valid = valid and AmericanParadrop.valid_zone(battle, point)
		elif sw_type.to_lower() == "chronosphere":
			var ca := ChronoPreview.areas(battle, point)
			valid = not ca.is_empty() and bool(ca.get("can_confirm", true))
		elif sw_type == "LightningStorm":
			valid = _in_map(battle, point)
		elif sw_type != "PsychicReveal":
			valid = valid and SovietSpecials.can_aim_at(src, point)
		return {
			"kind": "superweapon",
			"id": sw_type,
			"name": str(src.sw_label()),
			"radius": rad,
			"color": col,
			"valid": valid,
			"point": point,
			"source": src,
		}
	return {}

# 施法距离与命中半径分开，定点技按结算位置预览。
static func unit_preview(u, id: String, mouse: Vector2, aiming: bool) -> Dictionary:
	var origin: Vector2 = u.global_position
	var reach := float(Cnc4GdiAbilities.spec(id, u).get("range", 0.0))
	var point := mouse if aiming and reach > 0.0 else origin
	var valid := true
	var radius := 0.0
	var parts: Array[Dictionary] = []
	if id in ["allied_cnc4_jump", "allied_cnc4_jugg_mines", "allied_cnc4_stasis_field"]:
		point = origin + (point - origin).limit_length(reach)
	elif reach > 0.0:
		valid = origin.distance_to(point) <= reach
	match id:
		"allied_cnc4_jump":
			if aiming:
				var world = u._battle_world()
				if world.path_service != null:
					point = world.path_service.nearest_reachable(point, origin)
				valid = origin.distance_to(mouse) >= 24.0 and point.is_finite() and origin.distance_to(point) >= 20.0
				if not point.is_finite(): point = mouse
				radius = float(u.radius)
		"allied_cnc4_satchel":
			if aiming:
				var world = u._battle_world()
				var best := INF
				valid = false
				for candidate in world.buildings + world.units:
					if not Cnc4GdiAbilities.Native.target_ok(u, candidate) or not world.actor_visible_to(u.side, candidate): continue
					var distance: float = candidate.global_position.distance_to(mouse)
					if distance <= candidate.radius + 12.0 and distance < best:
						best = distance
						point = candidate.global_position
						radius = float(candidate.radius)
						valid = origin.distance_to(point) <= reach + radius
		"allied_cnc4_dampen": radius = 200.0
		"allied_cnc4_electrolysis": radius = 100.0
		"allied_cnc4_stasis_field": radius = 160.0
		"allied_cnc4_c4_blast": radius = 130.0
		"allied_cnc4_taunt_shield": radius = 280.0
		"allied_cnc4_depth_charge": radius = 180.0
		"allied_cnc4_purge_debuff": radius = float(Cnc4GdiAbilities.spec(id, u).area)
		"allied_cnc4_mass_repair": radius = 280.0 if Cnc4GdiAbilities.Native.legacy() else 300.0
		"allied_cnc4_armor_up":
			if not Cnc4GdiAbilities.Native.legacy(): radius = 250.0
		"allied_cnc4_paladin_pd": radius = 260.0
		"allied_cnc4_arch_buff", "allied_cnc4_arch_debuff": radius = float(u.weapon.get("range", 310.0))
		"allied_cnc4_lancer_deploy": radius = 380.0
		"allied_cnc4_rhino_deploy": radius = 780.0
		"allied_cnc4_depth_salvo":
			for row in Cnc4Progression.Commander.rules().units[u.unit_id].depth_offsets:
				parts.append({"pos":origin + Vector2(row.x,row.y).rotated(u.hull_angle), "radius":50.0})
		"allied_cnc4_lay_mines", "allied_cnc4_jugg_mines":
			var local := id == "allied_cnc4_lay_mines"
			if local: point += Vector2.from_angle(u.hull_angle) * 32.0
			if local or aiming:
				var count := 3 if local else 4
				for i in count:
					var r := 0.0 if i == 0 else (65.0 if local else 90.0) * 0.58
					parts.append({"pos":point + Vector2.from_angle(i * TAU / count) * r, "radius":52.0})
	if reach > 0.0 and not aiming: radius = 0.0
	return {"origin":origin, "point":point, "reach":reach, "radius":radius, "valid":valid, "parts":parts}

static func _unit_disc(canvas, stage, pos: Vector2, radius: float, col: Color, alpha: float) -> void:
	if radius <= 0.0: return
	if stage != null:
		_draw_3d_ground_disc(stage, canvas, pos, radius, Color(col, alpha), col, 2.2)
	else:
		var ring := Iso.ell(Iso.dir(pos), radius, radius, 72)
		canvas.draw_colored_polygon(ring, Color(col, alpha))
		Iso.outline(canvas, ring, col, 2.2)

static func _draw_mining(canvas, battle, stage) -> void:
	var station = Cnc4Progression.Mining.selected_station(battle)
	if station != null:
		_unit_disc(canvas, stage, station.global_position, Cnc4Progression.Mining.RANGE, Color.GOLD, 0.055)
		var mining: Dictionary = station.special.get("cnc4_mining", {})
		if mining.has("priority"): _unit_disc(canvas, stage, mining.priority, 19.0, Color.GOLD, 0.25)

const RetailAim = preload("res://scripts/ui/ra3_targeting.gd")

static func _ra3_point(stage, p: Vector2) -> Vector2:
	return _project_surface(stage,p) if stage != null else Iso.dir(p)

static func _ra3_preview(canvas,battle,stage,ab,mouse: Vector2,over_world: bool) -> void:
	var u = battle.selected_skill_unit()
	if not is_instance_valid(u): return
	var origin: Vector2 = u.global_position
	var reach: float = ab.radius
	if ab.id == "allied_soviet_r3reaper": reach = 300.0
	if ab.id == Ra3Expansion.BEAM: reach = Ra3Expansion.RIOT.range_limit()
	_unit_disc(canvas,stage,origin,reach,Color(0.55,0.88,1,0.62),0.035)
	if battle.cast_slot < 0 or not over_world or not mouse.is_finite(): return
	var ok := RetailAim.valid(battle,ab,mouse)
	var ink := Color.WHITE if ok else Color(1,0.24,0.2)
	match ab.id:
		"t1_R3S_FROG":
			var corners := PackedVector2Array()
			for offset in [Vector2(-90,-90),Vector2(90,-90),Vector2(90,90),Vector2(-90,90)]:
				corners.append(_ra3_point(stage,mouse+offset))
			ink.a = 0.8+0.1*sin(Time.get_ticks_msec()*TAU/1000.0)
			canvas.draw_polygon(corners,PackedColorArray([ink]),PackedVector2Array([Vector2.ZERO,Vector2.RIGHT,Vector2.ONE,Vector2.DOWN]),RetailAim.decal())
		"t1_R3S_ENG","allied_soviet_r3reaper":
			var builder: bool = ab.id == "t1_R3S_ENG"
			var center: Vector2 = battle.snap_build_pos(mouse) if builder else RetailAim.Leap.landing_position(u,mouse,origin)
			if not center.is_finite(): center = mouse
			var shape := Building.placement_poly(GameData.get_building("R3S_BUNKER" if builder else "R3REAPERTURRET"))
			var points := PackedVector2Array()
			for v in shape: points.append(_ra3_point(stage,center+v))
			if points.size() >= 3:
				points.append(points[0])
				canvas.draw_polyline(points,ink,2.0,true)
		"t1_R3S_AKULA":
			var dir := origin.direction_to(mouse)
			if dir.is_zero_approx(): return
			for lane in [-12.0,12.0]:
				var start: Vector2 = origin + dir.orthogonal()*lane
				canvas.draw_line(_ra3_point(stage,start),_ra3_point(stage,start+dir*675.0),ink,1.5,true)
		"t1_R3S_NAT":
			var v = RetailAim.T1.Tech.pilot_target(battle,u,mouse)
			if is_instance_valid(v): _unit_disc(canvas,stage,v.global_position,v.radius+4.0,ink,0.1)
		"t1_R3S_SICKLE":
			_unit_disc(canvas,stage,mouse,u.radius,ink,0.1)
		"allied_ra3_riot":
			canvas.draw_line(_ra3_point(stage,origin),_ra3_point(stage,mouse),ink,1.5,true)

static func _draw_unit_preview(canvas, battle, stage, mouse: Vector2, over_world: bool) -> void:
	if not battle.cnc4_pending_power.is_empty() or not battle.command_mode.is_empty() or not battle.armed_build.is_empty(): return
	var ab: Ability = battle._range_preview_ability()
	if ab != null and ab.id in RetailAim.TARGETS:
		_ra3_preview(canvas,battle,stage,ab,mouse,over_world)
		return
	if ab == null or not Cnc4GdiAbilities.handles_id(ab.id): return
	var aiming: bool = battle.cast_slot >= 0 and over_world and mouse.is_finite()
	var snap := unit_preview(battle.selected_skill_unit(), ab.id, mouse, aiming)
	var col: Color = Color("#4ce6ff") if snap.reach > 0.0 else battle._ability_color(ab.target)
	_unit_disc(canvas, stage, snap.origin, snap.reach, Color(col, 0.65), 0.05)
	if not snap.valid: col = Color(1.0, 0.30, 0.28, 0.94)
	_unit_disc(canvas, stage, snap.point, snap.radius, col, 0.13)
	for part in snap.parts:
		_unit_disc(canvas, stage, part.pos, part.radius, col, 0.13)
		if ab.id in ["allied_cnc4_lay_mines", "allied_cnc4_jugg_mines"]:
			_unit_disc(canvas, stage, part.pos, 34.0, Color(col, 0.75), 0.05)
	if aiming:
		if stage != null:
			_draw_3d_ground_line(stage, canvas, snap.origin, snap.point, col, 1.5)
			_draw_crosshair(canvas, _project_surface(stage, snap.point), 10.0, col)
		else:
			canvas.draw_line(Iso.dir(snap.origin), Iso.dir(snap.point), col, 1.5)
			_draw_crosshair(canvas, Iso.dir(snap.point), 10.0, col)

static func _superweapon_color(sw_type: String) -> Color:
	match sw_type:
		"IronCurtain": return Color("#f64e50")
		"ForceShield": return Color("#5ce8ff")
		"PsychicDominator", "PsychicReveal": return Color("#d45eff")
		"GeneticConverter": return Color("#5cff7a")
		"SpyPlane": return Color("#55e3ff")
		"AmerParaDrop", "ParaDrop": return Color("#68f09c")
		"LightningStorm": return Color(0.55, 0.75, 1.0, 0.95)
		"Chronosphere", "ChronoSphere": return Color(0.35, 0.9, 1.0, 0.95)
	return Color("#ffb435")

static func _collect_affected(battle, center: Vector2, radius: float, target_mode: String, want_ally: bool) -> Array:
	var out: Array = []
	if battle == null:
		return out
	var check_units := false
	var check_blds := false
	if want_ally:
		check_units = target_mode in ["ally", "ally_unit", "both"]
		check_blds = target_mode in ["ally", "ally_bld"]
	else:
		check_units = target_mode in ["enemy", "both"]
		check_blds = target_mode in ["enemy"]
	if not check_units and not check_blds:
		return out
	if check_units:
		for u in battle.units:
			if not AlliedAbilities.alive(u) or u.embarked_in != null:
				continue
			var is_friend := BattleRequest.friendly(u.side, "ally")
			if is_friend != want_ally:
				continue
			if not want_ally and not battle.actor_visible_to("ally", u):
				continue
			if u.global_position.distance_to(center) <= radius + float(u.radius):
				out.append(u)
	if check_blds:
		for b in battle.buildings:
			if not AlliedAbilities.alive(b):
				continue
			var is_friend := BattleRequest.friendly(b.side, "ally")
			if is_friend != want_ally:
				continue
			if not want_ally and not battle.actor_visible_to("ally", b):
				continue
			if b.global_position.distance_to(center) <= radius + float(b.radius):
				out.append(b)
	return out

static func _cnc4_caption_lines(snap: Dictionary) -> PackedStringArray:
	var lines := PackedStringArray()
	var cost := int(snap.get("cost", 0))
	var title := str(snap.get("name", "支援技能"))
	if cost > 0:
		title += " · 能量 %d" % cost
	lines.append(title)
	var allies: Array = snap.get("affected_allies", [])
	var enemies: Array = snap.get("affected_enemies", [])
	var tmode := str(snap.get("target", "area"))
	var detail := ""
	if not bool(snap.get("valid", true)):
		detail = "目标超出战场或当前不可释放"
	elif tmode == "both":
		detail = "友军 %d · 敌军 %d  |  左键释放 · 右键/Esc 取消" % [allies.size(), enemies.size()]
	elif tmode in ["ally", "ally_unit", "ally_bld"]:
		detail = "预计强化 %d 友军  |  左键释放 · 右键/Esc 取消" % allies.size() if not allies.is_empty() else "选择友军区域  |  左键释放 · 右键/Esc 取消"
	elif tmode == "enemy":
		detail = "锁定 %d 敌方目标  |  左键释放 · 右键/Esc 取消" % enemies.size() if not enemies.is_empty() else "选择打击区域  |  左键释放 · 右键/Esc 取消"
	elif tmode == "drop":
		detail = "选择轨道空投坐标  |  左键释放 · 右键/Esc 取消"
	else:
		detail = "半径 %d  |  左键释放 · 右键/Esc 取消" % int(round(float(snap.get("radius", 0.0))))
	lines.append(detail)
	return lines

static func _draw_screen_badge(canvas: CanvasItem, screen_pos: Vector2, lines: PackedStringArray, accent: Color, viewport_size: Vector2) -> void:
	var font := ThemeDB.fallback_font
	if font == null or lines.is_empty():
		return
	var pad_x := 10.0
	var pad_y := 6.0
	var max_w := 0.0
	var title_sz := font.get_string_size(lines[0], HORIZONTAL_ALIGNMENT_LEFT, -1, 13)
	max_w = maxf(max_w, title_sz.x)
	var sub_h := 0.0
	if lines.size() > 1:
		var sub_sz := font.get_string_size(lines[1], HORIZONTAL_ALIGNMENT_LEFT, -1, 11)
		max_w = maxf(max_w, sub_sz.x)
		sub_h = 16.0
	var box_size := Vector2(max_w + pad_x * 2.0, pad_y * 2.0 + 16.0 + sub_h)
	var pos := screen_pos + Vector2(20.0, -box_size.y - 18.0)
	if viewport_size.x > 64.0 and viewport_size.y > 64.0:
		pos.x = clampf(pos.x, 12.0, maxf(12.0, viewport_size.x - box_size.x - 12.0))
		pos.y = clampf(pos.y, 56.0, maxf(56.0, viewport_size.y - box_size.y - 12.0))
	var rect := Rect2(pos, box_size)
	canvas.draw_rect(rect, Color(0.04, 0.07, 0.11, 0.90), true)
	canvas.draw_rect(Rect2(pos.x, pos.y, 3.0, box_size.y), accent, true)
	canvas.draw_rect(rect, Color(accent.r, accent.g, accent.b, 0.78), false, 1.4)
	canvas.draw_string(font, pos + Vector2(pad_x, pad_y + 12.0), lines[0], HORIZONTAL_ALIGNMENT_LEFT, -1, 13, accent.lightened(0.28))
	if lines.size() > 1:
		canvas.draw_string(font, pos + Vector2(pad_x, pad_y + 28.0), lines[1], HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color(0.84, 0.90, 0.96, 0.95))

static func _draw_screen_pill(canvas: CanvasItem, screen_pos: Vector2, text: String, accent: Color) -> void:
	var font := ThemeDB.fallback_font
	if font == null or text.is_empty():
		return
	var sz := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 11)
	var rect := Rect2(screen_pos.x - sz.x * 0.5 - 6.0, screen_pos.y - 10.0, sz.x + 12.0, 18.0)
	canvas.draw_rect(rect, Color(0.04, 0.07, 0.11, 0.82), true)
	canvas.draw_rect(rect, Color(accent.r, accent.g, accent.b, 0.72), false, 1.0)
	canvas.draw_string(font, Vector2(rect.position.x + 6.0, rect.position.y + 13.0), text, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, accent.lightened(0.22))

# ================================================================== 2D 等距层（hp_overlay）绘制

## 在 battle.hp_overlay（已进入 Iso.begin）中绘制 C&C4 活跃场域与瞄准预览
static func draw_2d_overlay(canvas: CanvasItem, battle) -> void:
	if not is_instance_valid(canvas) or battle == null:
		return
	var now_s := float(Time.get_ticks_msec()) * 0.001
	_draw_mining(canvas, battle, null)
	var canvas_xf := canvas.get_global_transform_with_canvas()
	var vp_size: Vector2 = battle.get_viewport_rect().size
	var badges: Array[Dictionary] = []

	# 1. C&C4 已释放的持续区域、延迟打击预警、EMP 地雷、残骸与斯巴达炮塔
	if Cnc4PlayerPowers.has_active_overlay(battle):
		var st := Cnc4PlayerPowers._state(battle)
		for z in st.get("zones", []):
			var pos: Vector2 = _v2(z.get("pos", Vector2.ZERO))
			var rad := float(z.get("radius", 180.0))
			var kind := str(z.get("kind", ""))
			var left := maxf(0.0, float(z.get("left", 0.0)))
			var col := _zone_color(kind)
			var ring := Iso.ell(Iso.dir(pos), rad, rad, 64)
			canvas.draw_colored_polygon(ring, Color(col.r, col.g, col.b, 0.09))
			Iso.outline(canvas, ring, Color(0.04, 0.06, 0.09, 0.72), 3.6)
			Iso.outline(canvas, ring, Color(col.r, col.g, col.b, 0.85), 2.0)
			var pulse_r := rad * (0.45 + 0.45 * fmod(now_s * 0.65, 1.0))
			Iso.outline(canvas, Iso.ell(Iso.dir(pos), pulse_r, pulse_r, 48), Color(col.r, col.g, col.b, 0.35), 1.4)
			if kind == "scout":
				var scan_ang := fmod(now_s * 2.1, TAU)
				canvas.draw_line(Iso.dir(pos), Iso.dir(pos + Vector2.from_angle(scan_ang) * rad), Color(col.r, col.g, col.b, 0.65), 1.8, true)
			badges.append({"pos": canvas_xf * pos + Vector2(0.0, -14.0), "text": "%s %.0fs" % [_zone_label(kind), ceil(left)], "color": col})
		for sk in st.get("strikes", []):
			var pos: Vector2 = _v2(sk.get("pos", Vector2.ZERO))
			var rad := float(sk.get("radius", 120.0))
			var left := maxf(0.0, float(sk.get("left", 0.0)))
			var frac := clampf(left / maxf(0.1, float(sk.get("total", 1.0))), 0.0, 1.0)
			var kind := str(sk.get("kind", ""))
			var col := Color(0.38, 0.94, 1.0, 0.95) if kind == "ion_cannon" else Color(1.0, 0.45, 0.25, 0.95)
			var outer := Iso.ell(Iso.dir(pos), rad, rad, 56)
			canvas.draw_colored_polygon(outer, Color(col.r, col.g, col.b, 0.10 + 0.08 * (1.0 - frac)))
			Iso.outline(canvas, outer, Color(0.06, 0.03, 0.02, 0.82), 4.0)
			Iso.outline(canvas, outer, col, 2.4)
			var inner_r := maxf(10.0, rad * frac)
			Iso.outline(canvas, Iso.ell(Iso.dir(pos), inner_r, inner_r, 40), col.lightened(0.25), 2.0)
			var c := Iso.dir(pos)
			canvas.draw_line(c - Vector2(10, 0), c + Vector2(10, 0), col, 2.0, true)
			canvas.draw_line(c - Vector2(0, 10), c + Vector2(0, 10), col, 2.0, true)
			badges.append({"pos": canvas_xf * pos + Vector2(0.0, -16.0), "text": "%s %.1fs" % [_strike_label(kind), left], "color": col})
		var mine_tex_2d := Cnc4PowerFx3D.shared_prop_texture(Cnc4GdiFx._layer(), "gdi_mine")
		for m in st.get("mines", []):
			var pos: Vector2 = _v2(m.get("pos", Vector2.ZERO))
			var c := Iso.dir(pos)
			var blink := 0.55 + 0.45 * sin(now_s * 6.5)
			Iso.outline(canvas, Iso.ell(c, 11.0, 11.0, 16), Color(0.45, 0.92, 1.0, 0.72 * blink), 1.4)
			if mine_tex_2d != null:
				canvas.draw_texture_rect(mine_tex_2d, Rect2(c - Vector2(12.0, 13.0), Vector2(24.0, 24.0)), false)
			else:
				canvas.draw_colored_polygon(Iso.ell(c, 10.0, 10.0, 16), Color(0.28, 0.82, 1.0, 0.28))
				canvas.draw_circle(c, 3.2, Color(0.65, 0.95, 1.0, 0.95))
		for h in st.get("husks", []):
			var pos: Vector2 = _v2(h.get("pos", Vector2.ZERO))
			var r := float(h.get("radius", 24.0))
			var c := Iso.dir(pos)
			canvas.draw_colored_polygon(Iso.ell(c, r * 0.92, r * 0.92, 24), Color(0.18, 0.16, 0.14, 0.72))
			Iso.outline(canvas, Iso.ell(c, r, r, 28), Color(0.96, 0.78, 0.25, 0.92), 2.2)
			var prog := float(h.get("capture_prog", 0.0))
			if prog > 0.01:
				var segs := maxi(3, int(round(24.0 * prog)))
				var arc_pts := PackedVector2Array()
				for si in segs + 1:
					var a := -PI * 0.5 + TAU * prog * (float(si) / float(segs))
					arc_pts.append(Iso.dir(pos + Vector2.from_angle(a) * (r + 6.0)))
				canvas.draw_polyline(arc_pts, Color(0.35, 1.0, 0.55, 0.96), 3.0, true)
			badges.append({"pos": canvas_xf * pos + Vector2(0.0, -24.0), "text": "残骸[工兵接管]", "color": Color(1.0, 0.88, 0.42)})
		for t in st.get("spartan_turrets", []):
			var pos: Vector2 = _v2(t.get("pos", Vector2.ZERO))
			var ang := float(t.get("angle", 0.0))
			var c := Iso.dir(pos)
			canvas.draw_colored_polygon(Iso.ell(c, 16.0, 16.0, 20), Color(0.22, 0.34, 0.46, 0.88))
			Iso.outline(canvas, Iso.ell(c, 17.0, 17.0, 20), Color(0.45, 0.85, 1.0, 0.92), 2.0)
			canvas.draw_line(c, Iso.dir(pos + Vector2.from_angle(ang) * 24.0), Color(0.85, 0.94, 1.0), 3.0, true)

	if battle.cast_slot >= 0 or battle.hover_ability >= 0:
		_draw_unit_preview(canvas, battle, null, battle.world_mouse_pos(), not battle._pointer_over_ui())
	# 2. C&C4 指挥官支援瞄准预览
	var aim_badge: Dictionary = {}
	if "cnc4_pending_power" in battle and not str(battle.cnc4_pending_power).is_empty():
		if battle.world_input_enabled() and not battle._pointer_over_ui() and battle.get_viewport_rect().has_point(battle.get_viewport().get_mouse_position()):
			var point: Vector2 = battle.world_mouse_pos()
			var snap := preview_snapshot(battle, point)
			if not snap.is_empty():
				var valid := bool(snap.get("valid", false))
				var col: Color = snap.color if valid else Color(1.0, 0.30, 0.28, 0.92)
				var rad := float(snap.radius)
				var pulse := 0.55 + 0.45 * sin(now_s * 6.0)
				var boundary := Iso.ell(Iso.dir(point), rad, rad, 72)
				canvas.draw_colored_polygon(boundary, Color(col.r, col.g, col.b, 0.13 if valid else 0.09))
				Iso.outline(canvas, boundary, Color(0.04, 0.06, 0.09, 0.82), 4.2)
				Iso.outline(canvas, boundary, col, 2.4)
				# 内圈呼吸波
				var inner_r := rad * (0.62 + 0.06 * pulse)
				Iso.outline(canvas, Iso.ell(Iso.dir(point), inner_r, inner_r, 48), Color(col.r, col.g, col.b, 0.42 + 0.22 * pulse), 1.6)
				# 技能专属辅助几何（雷达扫描 / 子落点 / 空袭航线）
				_draw_2d_cnc4_extras(canvas, snap, col, now_s)
				# 范围内受影响单位/建筑高亮环
				for a in snap.get("affected_allies", []):
					if is_instance_valid(a):
						var ar := float(a.radius) + 7.0
						Iso.outline(canvas, Iso.ell(Iso.dir(a.global_position), ar, ar, 28), Color(0.42, 1.0, 0.65, 0.92), 2.2)
				for e in snap.get("affected_enemies", []):
					if is_instance_valid(e):
						var er := float(e.radius) + 7.0
						Iso.outline(canvas, Iso.ell(Iso.dir(e.global_position), er, er, 28), Color(1.0, 0.36, 0.30, 0.94), 2.2)
				# 中心准星
				var c := Iso.dir(point)
				Iso.outline(canvas, Iso.ell(c, 12.0, 12.0, 20), col, 1.8)
				canvas.draw_line(c - Vector2(14, 0), c + Vector2(14, 0), col, 2.0, true)
				canvas.draw_line(c - Vector2(0, 14), c + Vector2(0, 14), col, 2.0, true)
				aim_badge = {
					"pos": canvas_xf * point,
					"lines": _cnc4_caption_lines(snap),
					"color": col,
				}

	# 3. 切到屏幕空间绘制清晰正立标签，结束后恢复 Iso.begin(canvas)
	if not badges.is_empty() or not aim_badge.is_empty():
		canvas.draw_set_transform_matrix(canvas_xf.affine_inverse())
		for b in badges:
			_draw_screen_pill(canvas, b.pos, b.text, b.color)
		if not aim_badge.is_empty():
			_draw_screen_badge(canvas, aim_badge.pos, aim_badge.lines, aim_badge.color, vp_size)
		Iso.begin(canvas)

static func _draw_2d_cnc4_extras(canvas: CanvasItem, snap: Dictionary, col: Color, now_s: float) -> void:
	var pid := str(snap.get("id", ""))
	var center: Vector2 = snap.point
	var rad := float(snap.radius)
	# EA 原版 512x512 贴地瞄准贴花 (TargetingDecal*)
	var decal_tex := Cnc4PowerFx3D.power_decal_texture(pid)
	if decal_tex != null:
		var dr := rad * 0.92
		var corners := [Vector2(-dr, -dr), Vector2(dr, -dr), Vector2(dr, dr), Vector2(-dr, dr)]
		var dpts := PackedVector2Array()
		for c_off: Vector2 in corners:
			dpts.append(Iso.dir(center + c_off))
		var duvs := PackedVector2Array([Vector2(0.0, 0.0), Vector2(1.0, 0.0), Vector2(1.0, 1.0), Vector2(0.0, 1.0)])
		var dcol := Color(1.0, 1.0, 1.0, 0.72) if bool(snap.get("valid", true)) else Color(1.0, 0.35, 0.30, 0.65)
		canvas.draw_polygon(dpts, PackedColorArray([dcol, dcol, dcol, dcol]), duvs, decal_tex)
	if pid == "SpecialPower_GDI_ScoutDrone":
		var ang := fmod(now_s * 2.4, TAU)
		canvas.draw_line(Iso.dir(center), Iso.dir(center + Vector2.from_angle(ang) * rad), Color(col.r, col.g, col.b, 0.8), 2.0, true)
	elif pid == "SpecialPower_GDI_IonCannon":
		var shrink := rad * (1.0 - fmod(now_s * 0.9, 1.0))
		Iso.outline(canvas, Iso.ell(Iso.dir(center), maxf(16.0, shrink), maxf(16.0, shrink), 40), col.lightened(0.35), 2.0)
	elif pid == "SpecialPower_GDI_SeismicDisturbance":
		for w in 2:
			var wave_r := rad * fmod(now_s * 0.55 + float(w) * 0.5, 1.0)
			if wave_r > 18.0:
				Iso.outline(canvas, Iso.ell(Iso.dir(center), wave_r, wave_r, 48), Color(col.r, col.g, col.b, 0.55 * (1.0 - wave_r / rad)), 2.0)
	var subs: Array = snap.get("sub_points", [])
	for sub in subs:
		var sp: Vector2 = sub.pos
		var sr := float(sub.radius)
		if pid == "SpecialPower_GDI_EMPMineDrop": _unit_disc(canvas, null, sp, 52.0, Color(col, 0.55), 0.04)
		var ring := Iso.ell(Iso.dir(sp), sr, sr, 28)
		canvas.draw_colored_polygon(ring, Color(col.r, col.g, col.b, 0.12))
		Iso.outline(canvas, ring, Color(col.r, col.g, col.b, 0.85), 1.8)
	if pid == "SpecialPower_GDI_FirehawkStrike" and subs.size() >= 2:
		var a := Iso.dir(subs[0].pos - Vector2(55.0, 18.0))
		var b := Iso.dir(subs[-1].pos + Vector2(55.0, 18.0))
		canvas.draw_dashed_line(a, b, Color(col.r, col.g, col.b, 0.85), 2.2, 8.0, true)

# ================================================================== 3D 舞台（Ra3World3DStage）绘制

static func draw_3d_overlay(stage, canvas: Control, battle, feedback) -> void:
	if not is_instance_valid(stage) or not is_instance_valid(canvas) or not is_instance_valid(battle):
		return
	var cam: Camera3D = stage._camera_3d
	if cam == null or stage._vp_container == null or stage._viewport == null:
		return
	var now_s := float(Time.get_ticks_msec()) * 0.001
	var vp_size: Vector2 = battle.get_viewport_rect().size

	# 1. C&C4 活跃支援场域、延迟打击预警、EMP 地雷、残骸、斯巴达自动炮塔
	if Cnc4PlayerPowers.has_active_overlay(battle):
		var st := Cnc4PlayerPowers._state(battle)
		for z in st.get("zones", []):
			var pos: Vector2 = _v2(z.get("pos", Vector2.ZERO))
			var rad := float(z.get("radius", 180.0))
			var kind := str(z.get("kind", ""))
			var left := maxf(0.0, float(z.get("left", 0.0)))
			var col := _zone_color(kind)
			_draw_3d_ground_disc(stage, canvas, pos, rad, Color(col.r, col.g, col.b, 0.10), Color(col.r, col.g, col.b, 0.88), 2.2)
			var pulse_r := rad * (0.45 + 0.45 * fmod(now_s * 0.65, 1.0))
			feedback.draw_ring(stage, canvas, pos, pulse_r, Color(col.r, col.g, col.b, 0.36))
			if kind == "scout":
				var scan_ang := fmod(now_s * 2.1, TAU)
				_draw_3d_ground_line(stage, canvas, pos, pos + Vector2.from_angle(scan_ang) * rad, Color(col.r, col.g, col.b, 0.72), 2.0)
			var sp := _project_surface(stage, pos, 0.8)
			if sp.x > -9000.0:
				_draw_screen_pill(canvas, sp + Vector2(0.0, -14.0), "%s %.0fs" % [_zone_label(kind), ceil(left)], col)
		for sk in st.get("strikes", []):
			var pos: Vector2 = _v2(sk.get("pos", Vector2.ZERO))
			var rad := float(sk.get("radius", 120.0))
			var left := maxf(0.0, float(sk.get("left", 0.0)))
			var frac := clampf(left / maxf(0.1, float(sk.get("total", 1.0))), 0.0, 1.0)
			var kind := str(sk.get("kind", ""))
			var col := Color(0.38, 0.94, 1.0, 0.95) if kind == "ion_cannon" else Color(1.0, 0.45, 0.25, 0.95)
			_draw_3d_ground_disc(stage, canvas, pos, rad, Color(col.r, col.g, col.b, 0.11 + 0.09 * (1.0 - frac)), col, 2.6)
			feedback.draw_ring(stage, canvas, pos, maxf(10.0, rad * frac), col.lightened(0.25))
			var sp := _project_surface(stage, pos, 0.5)
			if sp.x > -9000.0:
				_draw_crosshair(canvas, sp, 11.0, col)
				_draw_screen_pill(canvas, sp + Vector2(0.0, -18.0), "%s %.1fs" % [_strike_label(kind), left], col)
		var mine_tex_3d := Cnc4PowerFx3D.shared_prop_texture(Cnc4GdiFx._layer(), "gdi_mine")
		for m in st.get("mines", []):
			var pos: Vector2 = _v2(m.get("pos", Vector2.ZERO))
			var blink := 0.55 + 0.45 * sin(now_s * 6.5)
			feedback.draw_ring(stage, canvas, pos, 11.0, Color(0.45, 0.92, 1.0, 0.72 * blink))
			var sp := _project_surface(stage, pos, 0.25)
			if sp.x > -9000.0:
				if mine_tex_3d != null:
					var msz := maxf(14.0, 24.0 * feedback.pixel_scale(stage, pos))
					canvas.draw_texture_rect(mine_tex_3d, Rect2(sp - Vector2(msz, msz) * 0.5, Vector2(msz, msz)), false)
				else:
					canvas.draw_circle(sp, 3.2, Color(0.65, 0.95, 1.0, 0.95))
		for h in st.get("husks", []):
			var pos: Vector2 = _v2(h.get("pos", Vector2.ZERO))
			var r := float(h.get("radius", 24.0))
			_draw_3d_ground_disc(stage, canvas, pos, r, Color(0.18, 0.16, 0.14, 0.45), Color(0.96, 0.78, 0.25, 0.94), 2.2)
			var sp := _project_surface(stage, pos, 1.2)
			if sp.x > -9000.0:
				var prog := float(h.get("capture_prog", 0.0))
				if prog > 0.01:
					canvas.draw_arc(sp, 18.0, -PI * 0.5, -PI * 0.5 + TAU * prog, 24, Color(0.35, 1.0, 0.55, 0.96), 3.0, true)
				_draw_screen_pill(canvas, sp + Vector2(0.0, -18.0), "残骸[工兵接管]", Color(1.0, 0.88, 0.42))
		for t in st.get("spartan_turrets", []):
			var pos: Vector2 = _v2(t.get("pos", Vector2.ZERO))
			var ang := float(t.get("angle", 0.0))
			_draw_3d_ground_disc(stage, canvas, pos, 17.0, Color(0.22, 0.34, 0.46, 0.65), Color(0.45, 0.85, 1.0, 0.92), 2.0)
			_draw_3d_ground_line(stage, canvas, pos, pos + Vector2.from_angle(ang) * 24.0, Color(0.85, 0.94, 1.0), 3.0)

	_draw_mining(canvas, battle, stage)
	# 2. 当前瞄准中的支援预览（C&C4 支援 / RA3 机密协议 / RA2&RA3 超武）
	last_3d_aim_drawn = false
	last_3d_skip_reason = ""
	var using_test_mouse := _test_screen_mouse.is_finite()
	var mouse_sp: Vector2 = _test_screen_mouse if using_test_mouse else battle.get_viewport().get_mouse_position()
	var input_ok: bool = (not battle.paused and not battle.ended and not battle.get_tree().paused) if using_test_mouse else battle.world_input_enabled()
	if not input_ok:
		last_3d_skip_reason = "input_disabled"
		return
	if not battle.get_viewport_rect().has_point(mouse_sp):
		last_3d_skip_reason = "out_of_vp:" + str(mouse_sp)
		return
	if battle.cast_slot >= 0 or battle.hover_ability >= 0:
		_draw_unit_preview(canvas, battle, stage, stage.screen_to_world_2d(mouse_sp), not stage._point_over_hud(mouse_sp))
	if stage._point_over_hud(mouse_sp):
		last_3d_skip_reason = "over_hud:" + str(mouse_sp)
		return
	var point: Vector2 = stage.screen_to_world_2d(mouse_sp)
	var snap := preview_snapshot(battle, point, mouse_sp)
	if snap.is_empty():
		last_3d_skip_reason = "empty_snap:" + str(point)
		return
	var kind := str(snap.get("kind", ""))
	if kind == "cnc4_power":
		_draw_3d_cnc4_aim(stage, canvas, feedback, snap, now_s, vp_size)
		last_3d_aim_drawn = true
	elif kind == "ra3_protocol":
		_draw_3d_ra3_protocol_aim(stage, canvas, feedback, snap, now_s, vp_size)
		last_3d_aim_drawn = true
	elif kind == "superweapon":
		_draw_3d_superweapon_aim(stage, canvas, battle, feedback, snap, now_s, vp_size)
		last_3d_aim_drawn = true

static func _draw_3d_cnc4_aim(stage, canvas: Control, feedback, snap: Dictionary, now_s: float, vp_size: Vector2) -> void:
	var valid := bool(snap.get("valid", false))
	var col: Color = snap.color if valid else Color(1.0, 0.30, 0.28, 0.94)
	var point: Vector2 = snap.point
	var rad := float(snap.radius)
	var pulse := 0.55 + 0.45 * sin(now_s * 6.0)
	_draw_3d_ground_disc(stage, canvas, point, rad, Color(col.r, col.g, col.b, 0.14 if valid else 0.09), col, 2.6)
	feedback.draw_ring(stage, canvas, point, rad * (0.62 + 0.06 * pulse), Color(col.r, col.g, col.b, 0.44 + 0.22 * pulse))
	var pid := str(snap.get("id", ""))
	# EA 原版 512x512 贴地瞄准贴花 (TargetingDecal*) 4x4 地形网格贴地投影
	var decal_tex := Cnc4PowerFx3D.power_decal_texture(pid)
	if decal_tex != null:
		var dcol := Color(1.0, 1.0, 1.0, 0.72) if valid else Color(1.0, 0.35, 0.30, 0.65)
		Cnc4PowerFx3D.draw_3d_ground_decal(stage, canvas, feedback, point, rad * 0.92, decal_tex, dcol, 0.0, false)
	if pid == "SpecialPower_GDI_ScoutDrone":
		var ang := fmod(now_s * 2.4, TAU)
		_draw_3d_ground_line(stage, canvas, point, point + Vector2.from_angle(ang) * rad, Color(col.r, col.g, col.b, 0.85), 2.2)
	elif pid == "SpecialPower_GDI_IonCannon":
		var shrink := rad * (1.0 - fmod(now_s * 0.9, 1.0))
		feedback.draw_ring(stage, canvas, point, maxf(16.0, shrink), col.lightened(0.35))
	elif pid == "SpecialPower_GDI_SeismicDisturbance":
		for w in 2:
			var wave_r := rad * fmod(now_s * 0.55 + float(w) * 0.5, 1.0)
			if wave_r > 18.0:
				feedback.draw_ring(stage, canvas, point, wave_r, Color(col.r, col.g, col.b, 0.58 * (1.0 - wave_r / rad)))
	var subs: Array = snap.get("sub_points", [])
	for sub in subs:
		if pid == "SpecialPower_GDI_EMPMineDrop": _unit_disc(canvas, stage, sub.pos, 52.0, Color(col, 0.55), 0.04)
		_draw_3d_ground_disc(stage, canvas, sub.pos, float(sub.radius), Color(col.r, col.g, col.b, 0.12), Color(col.r, col.g, col.b, 0.86), 1.8)
	if pid == "SpecialPower_GDI_FirehawkStrike" and subs.size() >= 2:
		_draw_3d_ground_line(stage, canvas, subs[0].pos - Vector2(55.0, 18.0), subs[-1].pos + Vector2(55.0, 18.0), Color(col.r, col.g, col.b, 0.88), 2.4)
	for a in snap.get("affected_allies", []):
		if is_instance_valid(a):
			var aring: Dictionary = stage.actor_selection_ring(a)
			feedback.draw_ring(stage, canvas, aring.center, float(aring.radius) + 2.0, Color(0.42, 1.0, 0.65, 0.94))
	for e in snap.get("affected_enemies", []):
		if is_instance_valid(e):
			var ering: Dictionary = stage.actor_selection_ring(e)
			feedback.draw_ring(stage, canvas, ering.center, float(ering.radius) + 2.0, Color(1.0, 0.36, 0.30, 0.96))
	var sp := _project_surface(stage, point, 0.25)
	if sp.x > -9000.0:
		_draw_crosshair(canvas, sp, 14.0, col)
		_draw_screen_badge(canvas, sp, _cnc4_caption_lines(snap), col, vp_size)

static func _draw_3d_ra3_protocol_aim(stage, canvas: Control, feedback, snap: Dictionary, now_s: float, vp_size: Vector2) -> void:
	var valid := bool(snap.get("valid", false))
	var col: Color = snap.color if valid else Color(1.0, 0.32, 0.28, 0.92)
	var point: Vector2 = snap.point
	var rad := float(snap.radius)
	var slot := str(snap.get("slot", ""))
	var decal := Ra3ProtocolNativeFx.slot_decal(slot)
	var alpha_pulse := 0.8 + 0.1 * sin(now_s * TAU)
	if decal != null:
		var dtint := Color(1.0, 1.0, 1.0, alpha_pulse) if valid else Color(1.0, 0.32, 0.28, alpha_pulse * 0.85)
		Ra3ProtocolNativeFx.draw_3d_ground_decal(stage, canvas, feedback, point, maxf(rad, 36.0), decal, dtint, 0.0)
	else:
		var pulse := 0.55 + 0.45 * sin(now_s * 6.0)
		_draw_3d_ground_disc(stage, canvas, point, rad, Color(col.r, col.g, col.b, 0.15 if valid else 0.09), col, 2.5)
		feedback.draw_ring(stage, canvas, point, rad * (0.65 + 0.05 * pulse), Color(col.r, col.g, col.b, 0.45))
	var sp := _project_surface(stage, point, 0.25)
	if sp.x > -9000.0:
		var lines := PackedStringArray([
			"机密协议 · %s" % str(snap.get("name", "")),
			"左键确认部署 · 右键/Esc 取消" if valid else "请选择有效友军载具或地图区域",
		])
		_draw_screen_badge(canvas, sp, lines, col, vp_size)

static func _draw_3d_superweapon_aim(stage, canvas: Control, battle, feedback, snap: Dictionary, now_s: float, vp_size: Vector2) -> void:
	var sw_type := str(snap.get("id", ""))
	var point: Vector2 = snap.point
	var valid := bool(snap.get("valid", false))
	var col: Color = snap.color if valid else Color(1.0, 0.30, 0.28, 0.94)
	if sw_type.to_lower() == "chronosphere":
		var ca := ChronoPreview.areas(battle, point)
		if ca.is_empty():
			return
		var src_rect: Rect2 = ca.source
		_draw_3d_ground_rect(stage, canvas, src_rect, ChronoPreview.SOURCE_COLOR, 3)
		var sp_src := _project_surface(stage, src_rect.get_center(), 0.25)
		if ca.locked:
			var dst_rect: Rect2 = ca.target
			var dst_col := ChronoPreview.TARGET_COLOR if bool(ca.can_confirm) else Color(1.0, 0.3, 0.3, 0.95)
			_draw_3d_ground_line(stage, canvas, src_rect.get_center(), dst_rect.get_center(), Color(ChronoPreview.TARGET_COLOR, 0.72), 2.0)
			_draw_3d_ground_rect(stage, canvas, dst_rect, dst_col, 3)
			var sp_dst := _project_surface(stage, dst_rect.get_center(), 0.25)
			if sp_dst.x > -9000.0:
				_draw_crosshair(canvas, sp_dst, 12.0, dst_col)
				_draw_screen_badge(canvas, sp_dst, PackedStringArray(["超时空传送 · 目的地 3×3", "左键确认传送 · 右键/Esc 取消" if bool(ca.can_confirm) else "目的地不可施放"]), dst_col, vp_size)
		elif sp_src.x > -9000.0:
			_draw_crosshair(canvas, sp_src, 12.0, ChronoPreview.SOURCE_COLOR)
			_draw_screen_badge(canvas, sp_src, PackedStringArray(["超时空传送 · 选择单位 3×3", "左键锁定来源区域 · 右键/Esc 取消"]), ChronoPreview.SOURCE_COLOR, vp_size)
		return
	if sw_type == "LightningStorm":
		var area := StormPreview.footprint(battle, point)
		if area.has_area():
			_draw_3d_ground_rect(stage, canvas, area, col, 1)
			var sp_s := _project_surface(stage, point, 0.25)
			if sp_s.x > -9000.0:
				_draw_crosshair(canvas, sp_s, 13.0, col)
				_draw_screen_badge(canvas, sp_s, PackedStringArray(["闪电风暴 · 落雷区域", "左键确认施放 · 右键/Esc 取消"]), col, vp_size)
		return
	var rad := float(snap.radius)
	if rad <= 0.0:
		return
	var pulse := 0.55 + 0.45 * sin(now_s * 6.5)
	_draw_3d_ground_disc(stage, canvas, point, rad, Color(col.r, col.g, col.b, 0.14 if valid else 0.09), col, 2.5)
	if sw_type == "IronCurtain":
		feedback.draw_ring(stage, canvas, point, rad * 0.62, Color(1.0, 0.36, 0.32, 0.45 + 0.25 * pulse))
	elif sw_type == "PsychicDominator":
		var inner_r := preload("res://scripts/world/yuri_support.gd").DOMINATOR_MIND_RADIUS
		_draw_3d_ground_disc(stage, canvas, point, inner_r, Color(Color("#ff66f5"), 0.16), Color("#ff8cff"), 2.2)
	else:
		feedback.draw_ring(stage, canvas, point, rad * (0.64 + 0.05 * pulse), Color(col.r, col.g, col.b, 0.45))
	var sp := _project_surface(stage, point, 0.25)
	if sp.x > -9000.0:
		_draw_crosshair(canvas, sp, 13.0, col)
		var lines := PackedStringArray([
			"战略支援 · %s" % str(snap.get("name", sw_type)),
			"左键确认释放 · 右键/Esc 取消" if valid else "目标区域不可释放（需已探索陆地/地图内）",
		])
		_draw_screen_badge(canvas, sp, lines, col, vp_size)

static func _draw_crosshair(canvas: CanvasItem, sp: Vector2, arm: float, col: Color) -> void:
	canvas.draw_arc(sp, arm * 0.72, 0.0, TAU, 24, Color(0.04, 0.06, 0.09, 0.8), 3.4, true)
	canvas.draw_arc(sp, arm * 0.72, 0.0, TAU, 24, col, 1.8, true)
	canvas.draw_line(sp - Vector2(arm, 0.0), sp + Vector2(arm, 0.0), col, 1.9, true)
	canvas.draw_line(sp - Vector2(0.0, arm), sp + Vector2(0.0, arm), col, 1.9, true)

static func _project_surface(stage, point_2d: Vector2, lift := 0.18) -> Vector2:
	var cam: Camera3D = stage._camera_3d
	if cam == null:
		return Vector2(-10000.0, -10000.0)
	var p3: Vector3 = stage.world_2d_to_3d(point_2d, true, lift)
	if cam.is_position_behind(p3):
		return Vector2(-10000.0, -10000.0)
	return stage.world_3d_to_screen(p3)

static func _draw_3d_ground_line(stage, canvas: Control, a: Vector2, b: Vector2, col: Color, width := 2.0) -> void:
	var steps := 12
	var pts := PackedVector2Array()
	for i in steps + 1:
		var sp := _project_surface(stage, a.lerp(b, float(i) / float(steps)), 0.18)
		if sp.x > -9000.0:
			pts.append(sp)
		else:
			if pts.size() >= 2:
				canvas.draw_polyline(pts, col, width, true)
			pts.clear()
	if pts.size() >= 2:
		canvas.draw_polyline(pts, col, width, true)

static func _draw_3d_ground_disc(stage, canvas: Control, center: Vector2, radius: float, fill_col: Color, stroke_col: Color, stroke_width := 2.2) -> void:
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
	var unit_pts := _get_unit_circle()
	var all_front := true
	var poly := PackedVector2Array()
	var seg := PackedVector2Array()
	var outline_col := Color(0.03, 0.05, 0.08, stroke_col.a * 0.78)
	for i in 65:
		var u := unit_pts[i]
		var px := center_xz.x + u.x * r3
		var pz := center_xz.y + u.y * r3
		var gy := maxf(float(stage.get_height_at(px, pz)), water_y) + 0.16
		var p3 := Vector3(px, gy, pz)
		if cam.is_position_behind(p3):
			all_front = false
			if seg.size() >= 2:
				canvas.draw_polyline(seg, outline_col, stroke_width + 2.0, true)
				canvas.draw_polyline(seg, stroke_col, stroke_width, true)
			seg.clear()
			continue
		var vp_p := cam.unproject_position(p3)
		var sp := vp_pos + vp_p * vp_scale if has_scale else vp_p
		if i < 64:
			poly.append(sp)
		seg.append(sp)
	if all_front and poly.size() >= 3:
		if fill_col.a > 0.005:
			var center_y := maxf(float(stage.get_height_at(center_xz.x, center_xz.y)), water_y) + 0.16
			var origin := Vector3(center_xz.x, center_y, center_xz.y)
			if not cam.is_position_behind(origin):
				poly.append(vp_pos + cam.unproject_position(origin) * vp_scale)
				var indices := GroundProjection.disc_indices(poly)
				if not indices.is_empty():
					RenderingServer.canvas_item_add_triangle_array(canvas.get_canvas_item(), indices, poly, PackedColorArray([fill_col]))
		if seg.size() >= 2:
			canvas.draw_polyline(seg, outline_col, stroke_width + 2.0, true)
			canvas.draw_polyline(seg, stroke_col, stroke_width, true)
	elif seg.size() >= 2:
		canvas.draw_polyline(seg, outline_col, stroke_width + 2.0, true)
		canvas.draw_polyline(seg, stroke_col, stroke_width, true)

static func _draw_3d_ground_rect(stage, canvas: Control, rect: Rect2, col: Color, grid_divs := 1) -> void:
	var corners := [
		rect.position,
		Vector2(rect.end.x, rect.position.y),
		rect.end,
		Vector2(rect.position.x, rect.end.y),
	]
	var poly := PackedVector2Array()
	var all_front := true
	var edge_steps := 8
	for ci in 4:
		var a: Vector2 = corners[ci]
		var b: Vector2 = corners[(ci + 1) % 4]
		for si in edge_steps:
			var sp := _project_surface(stage, a.lerp(b, float(si) / float(edge_steps)), 0.16)
			if sp.x <= -9000.0:
				all_front = false
			else:
				poly.append(sp)
	if all_front and poly.size() >= 3:
		canvas.draw_colored_polygon(poly, Color(col.r, col.g, col.b, 0.12))
		var closed := poly.duplicate()
		closed.append(poly[0])
		canvas.draw_polyline(closed, Color(0.03, 0.05, 0.08, 0.85), 4.0, true)
		canvas.draw_polyline(closed, col, 2.2, true)
	else:
		for ci in 4:
			_draw_3d_ground_line(stage, canvas, corners[ci], corners[(ci + 1) % 4], col, 2.2)
	if grid_divs > 1:
		for g in range(1, grid_divs):
			var t := float(g) / float(grid_divs)
			_draw_3d_ground_line(stage, canvas, Vector2(lerpf(rect.position.x, rect.end.x, t), rect.position.y), Vector2(lerpf(rect.position.x, rect.end.x, t), rect.end.y), Color(col.r, col.g, col.b, 0.5), 1.2)
			_draw_3d_ground_line(stage, canvas, Vector2(rect.position.x, lerpf(rect.position.y, rect.end.y, t)), Vector2(rect.end.x, lerpf(rect.position.y, rect.end.y, t)), Color(col.r, col.g, col.b, 0.5), 1.2)

static func _zone_color(kind: String) -> Color:
	match kind:
		"repair": return Color(0.32, 0.94, 0.56, 0.92)
		"scout": return Color(0.35, 0.88, 1.0, 0.92)
		"resonance": return Color(0.42, 0.72, 1.0, 0.92)
		"enhance": return Color(0.98, 0.82, 0.30, 0.92)
	return Color(0.45, 0.85, 1.0, 0.92)

static func _zone_label(kind: String) -> String:
	match kind:
		"repair": return "维修区域"
		"scout": return "侦察无人机"
		"resonance": return "声波共鸣场"
		"enhance": return "强化建造"
	return "支援场域"

static func _strike_label(kind: String) -> String:
	match kind:
		"ion_cannon": return "轨道离子炮"
		"firehawk_bomb": return "火鹰空袭"
		"seismic": return "地震冲击波"
		"sonic_shell": return "声波火炮"
	return "支援打击"
