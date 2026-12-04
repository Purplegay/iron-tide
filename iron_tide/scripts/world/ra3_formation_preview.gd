extends RefCounted
## Perspective 3D world-stage formation move preview (RA3 / C&C4 LMB+RMB chord).
## Renders real 3D translucent green hologram models (for RA3/C&C4/Hero 3D units)
## and projected green hologram billboards (for RA2 sprite units) directly inside
## Ra3World3DStage._root_3d, plus terrain-conforming slot rings & facing arrow on _overlay_2d.

const Preview = preload("res://scripts/world/movement_order_preview.gd")
const UiKit = preload("res://scripts/ui/ui_kit.gd")

const _HOLO_3D_SHADER_CODE := """shader_type spatial;
render_mode blend_mix, depth_draw_always, cull_disabled, unshaded, fog_disabled;

uniform vec4 base_color : source_color = vec4(0.10, 0.92, 0.42, 0.42);
uniform vec4 rim_color : source_color = vec4(0.45, 1.0, 0.65, 0.96);

void fragment() {
	vec3 n = normalize(NORMAL);
	vec3 v = normalize(VIEW);
	float ndv = clamp(abs(dot(n, v)), 0.0, 1.0);
	float rim = pow(1.0 - ndv, 2.5);
	ALBEDO = mix(base_color.rgb, rim_color.rgb, clamp(0.18 + rim * 1.65, 0.0, 1.0));
	ALPHA = clamp(base_color.a + rim * 0.52, 0.0, 0.94);
}
"""

const _HOLO_BB_SHADER_CODE := """shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled, unshaded, fog_disabled;

uniform sampler2D sprite_tex : source_color, filter_nearest, repeat_disable;
uniform vec4 region_uv = vec4(0.0, 0.0, 1.0, 1.0);
uniform float anchor_x = 0.0;
uniform float anchor_y = 0.34;
uniform float forward_bias = 0.45;

void vertex() {
	vec3 cam_right = normalize(INV_VIEW_MATRIX[0].xyz);
	vec3 cam_up = normalize(INV_VIEW_MATRIX[1].xyz);
	vec3 cam_back = normalize(INV_VIEW_MATRIX[2].xyz);
	float sx = length(MODEL_MATRIX[0].xyz);
	float sy = length(MODEL_MATRIX[1].xyz);
	float sz = length(MODEL_MATRIX[2].xyz);
	vec3 world_origin = MODEL_MATRIX[3].xyz + cam_right * (sx * anchor_x) + cam_up * (sy * anchor_y) + cam_back * forward_bias;
	mat4 bb = mat4(
		vec4(cam_right * sx, 0.0),
		vec4(cam_up * sy, 0.0),
		vec4(cam_back * sz, 0.0),
		vec4(world_origin, 1.0)
	);
	MODELVIEW_MATRIX = VIEW_MATRIX * bb;
}

void fragment() {
	vec2 uv = region_uv.xy + UV * region_uv.zw;
	vec4 c = texture(sprite_tex, uv);
	if (c.a < 0.25) {
		discard;
	}
	float shade = dot(c.rgb, vec3(0.25, 0.55, 0.20));
	float g = clamp(0.28 + 0.78 * shade, 0.0, 1.0);
	ALBEDO = vec3(0.08 * g, g, 0.16 + 0.26 * g);
	ALPHA = c.a * 0.72;
}
"""

static var _holo_3d_mat: ShaderMaterial = null
static var _holo_bb_shader: Shader = null
static var _quad_mesh: QuadMesh = null

var _host_3d: Node3D = null
var _entries: Dictionary = {} # unit instance_id -> {root, body, kind, scale_factor, quad, mat, tur_quad, tur_mat}

static func _get_holo_3d_mat() -> ShaderMaterial:
	if _holo_3d_mat == null:
		var sh := Shader.new()
		sh.code = _HOLO_3D_SHADER_CODE
		_holo_3d_mat = ShaderMaterial.new()
		_holo_3d_mat.shader = sh
	return _holo_3d_mat

static func _get_holo_bb_shader() -> Shader:
	if _holo_bb_shader == null:
		_holo_bb_shader = Shader.new()
		_holo_bb_shader.code = _HOLO_BB_SHADER_CODE
	return _holo_bb_shader

static func _get_quad_mesh() -> QuadMesh:
	if _quad_mesh == null:
		_quad_mesh = QuadMesh.new()
		_quad_mesh.size = Vector2.ONE
	return _quad_mesh

func clear() -> void:
	for rec in _entries.values():
		var root: Node3D = rec.get("root")
		if is_instance_valid(root):
			root.hide()
			root.queue_free()
	_entries.clear()
	if is_instance_valid(_host_3d):
		_host_3d.hide()
		_host_3d.queue_free()
	_host_3d = null

func _ensure_host(stage) -> Node3D:
	if not is_instance_valid(_host_3d):
		_host_3d = Node3D.new()
		_host_3d.name = "FormationPreview3DHost"
		stage._root_3d.add_child(_host_3d)
	_host_3d.visible = true
	return _host_3d

func _resolve_unit_model(u: Unit):
	if u._ra3_model != null and is_instance_valid(u._ra3_model.hull):
		return u._ra3_model
	var hero = HeroVehicle3DModel.current(u)
	if hero != null and is_instance_valid(hero.hull):
		return hero
	if u.hero_art != null and "model_3d" in u.hero_art:
		var infantry = u.hero_art.model_3d
		if is_instance_valid(infantry) and infantry is Ra3HeroInfantryModel and not infantry.is_queued_for_deletion() and is_instance_valid(infantry.hull):
			return infantry
	return null

func _build_static_skeleton(hull: Node3D, source: Skeleton3D, model) -> Skeleton3D:
	var sk := Skeleton3D.new()
	sk.transform = hull.global_transform.affine_inverse() * source.global_transform
	var turret_set := {}
	if "turret_bones" in model:
		for tb in model.turret_bones:
			turret_set[int(tb)] = true
	for b in source.get_bone_count():
		sk.add_bone(source.get_bone_name(b))
		sk.set_bone_parent(b, source.get_bone_parent(b))
		sk.set_bone_rest(b, source.get_bone_rest(b))
		var pose: Transform3D = source.get_bone_pose(b)
		if turret_set.has(b) or "TURRET" in str(source.get_bone_name(b)).to_upper():
			pose = source.get_bone_rest(b)
			if is_instance_valid(model.actor) and model.actor.unit_id == "R3REAPER":
				var reaper = preload("res://scripts/units/ra3_reaper_pose.gd")
				for mount in reaper.definitions.grenade_mounts:
					if StringName(mount.turret) == source.get_bone_name(b):
						pose.basis = pose.basis.rotated(Vector3.UP, -reaper.natural_heading(mount))
						break
		sk.set_bone_pose(b, pose)
	return sk

func _copy_3d_meshes(src_parent: Node3D, dst_parent: Node3D, root_hull: Node3D, model, skeletons: Dictionary, mat: ShaderMaterial, use_body_mask: bool) -> int:
	var count := 0
	for child in src_parent.get_children():
		if not (child is Node3D) or not child.visible:
			continue
		if child is Skeleton3D or child is Light3D or child is Camera3D:
			continue
		if child is MeshInstance3D:
			var mi_src := child as MeshInstance3D
			if mi_src.mesh == null or (mi_src.layers & 1) == 0:
				continue
			if use_body_mask and "BODY_MASK_LAYER" in model and (mi_src.layers & int(model.BODY_MASK_LAYER)) == 0:
				continue
			var mi := MeshInstance3D.new()
			mi.mesh = mi_src.mesh
			mi.transform = mi_src.transform
			mi.material_override = mat
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			dst_parent.add_child(mi)
			if mi_src.skin != null:
				var src_sk := mi_src.get_node_or_null(mi_src.skeleton) as Skeleton3D
				if src_sk != null:
					var sk_id := src_sk.get_instance_id()
					var dst_sk: Skeleton3D = skeletons.get(sk_id)
					if dst_sk == null:
						dst_sk = _build_static_skeleton(root_hull, src_sk, model)
						dst_parent.add_child(dst_sk)
						skeletons[sk_id] = dst_sk
					mi.skin = mi_src.skin
					mi.skeleton = mi.get_path_to(dst_sk)
			count += 1
		else:
			var holder := Node3D.new()
			holder.transform = child.transform
			dst_parent.add_child(holder)
			var sub := _copy_3d_meshes(child, holder, root_hull, model, skeletons, mat, use_body_mask)
			if sub == 0:
				holder.queue_free()
			count += sub
	return count

func _spawn_entry(stage, u: Unit) -> Dictionary:
	var host := _ensure_host(stage)
	var root := Node3D.new()
	root.name = "FormGhost_%d" % u.get_instance_id()
	host.add_child(root)
	var model = _resolve_unit_model(u)
	if model != null:
		var body := Node3D.new()
		root.add_child(body)
		var skeletons := {}
		var mat := _get_holo_3d_mat()
		var use_mask := model is Ra3UnitModel
		var added := _copy_3d_meshes(model.hull, body, model.hull, model, skeletons, mat, use_mask)
		if added == 0 and use_mask:
			added = _copy_3d_meshes(model.hull, body, model.hull, model, skeletons, mat, false)
		if added > 0:
			var scale_factor := 1.5 / maxf(0.01, stage.world_px_per_3d)
			var hero_model := model is HeroVehicle3DModel or model is Ra3HeroInfantryModel
			if hero_model and is_instance_valid(model.camera):
				scale_factor = model.frame_size.y / maxf(model.camera.size, 0.01) / maxf(0.01, stage.world_px_per_3d)
			return {
				"root": root,
				"body": body,
				"kind": "model3d",
				"hull_scale": model.hull.scale,
				"scale_factor": scale_factor,
			}
		body.queue_free()
	var bb_mat := ShaderMaterial.new()
	bb_mat.shader = _get_holo_bb_shader()
	var quad := MeshInstance3D.new()
	quad.mesh = _get_quad_mesh()
	quad.material_override = bb_mat
	quad.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(quad)
	var tur_mat := ShaderMaterial.new()
	tur_mat.shader = _get_holo_bb_shader()
	var tur_quad := MeshInstance3D.new()
	tur_quad.mesh = _get_quad_mesh()
	tur_quad.material_override = tur_mat
	tur_quad.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	tur_quad.visible = false
	root.add_child(tur_quad)
	return {
		"root": root,
		"kind": "billboard",
		"quad": quad,
		"mat": bb_mat,
		"tur_quad": tur_quad,
		"tur_mat": tur_mat,
	}

func _sync_billboard_entry(stage, rec: Dictionary, u: Unit, pos3: Vector3, heading: float) -> void:
	var art: Dictionary = u._ra2
	var tex: Texture2D = art.get("detail_tex") if art.get("detail_tex") != null else u._ra2_tex
	var fsz: Vector2 = u._ra2_sz
	var quad: MeshInstance3D = rec.quad
	var tur_quad: MeshInstance3D = rec.tur_quad
	if tex == null or fsz.x <= 0.0 or fsz.y <= 0.0:
		quad.visible = false
		tur_quad.visible = false
		return
	var facings := maxi(1, u._ra2_facings)
	var fidx: int = stage._projected_facing(pos3, heading, art, facings, u.unit_id in ["DLPH", "SQD"])
	var frame := fidx
	var foot_px := Vector2.ZERO
	if u._seq.has("Guard"):
		var guard: Dictionary = u._seq.Guard
		var gf: int = stage._projected_facing(pos3, heading, art, maxi(1, int(guard.facings)))
		frame = RA2Art.seq_frame(u._seq, "Guard", gf, 0)
		var gstart := int(guard.start)
		var glen := int(guard.per) * int(guard.facings)
		foot_px = RA2Art.span_anchor(art, Vector4i(gstart, glen, 0, 0))
	else:
		foot_px = RA2Art.span_anchor(art, Vector4i(0, facings, 0, 0))
	var frect: Rect2 = RA2Art.src_rect(art, frame)
	var tsz := tex.get_size()
	if tsz.x <= 0.0 or tsz.y <= 0.0 or frect.size.x <= 0.0:
		quad.visible = false
		tur_quad.visible = false
		return
	var sc := float(art.get("detail_scale", 2.0 if art.get("detail_tex") != null else 1.0))
	var base_px := Vector2(-foot_px.x, u.radius * 0.35 - foot_px.y) if foot_px != Vector2.ZERO else Vector2(-fsz.x * 0.5, -fsz.y * 0.84)
	var ax := (base_px.x + fsz.x * 0.5) / fsz.x
	var ay := -(base_px.y + fsz.y * 0.5) / fsz.y
	var w3 := maxf(0.5, (fsz.x / stage.world_px_per_3d) * 1.08)
	var h3 := maxf(0.5, (fsz.y / stage.world_px_per_3d) * 1.08)
	var region := Vector4((frect.position.x * sc) / tsz.x, (frect.position.y * sc) / tsz.y, (frect.size.x * sc) / tsz.x, (frect.size.y * sc) / tsz.y)
	var mat: ShaderMaterial = rec.mat
	mat.set_shader_parameter("sprite_tex", tex)
	mat.set_shader_parameter("region_uv", region)
	mat.set_shader_parameter("anchor_x", ax)
	mat.set_shader_parameter("anchor_y", ay)
	mat.set_shader_parameter("forward_bias", 0.55)
	quad.scale = Vector3(w3, h3, 1.0)
	quad.visible = true
	var tur_art: Dictionary = u._ra2_tur
	var tur_tex: Texture2D = tur_art.get("detail_tex") if tur_art.get("detail_tex") != null else tur_art.get("tex")
	if tur_tex != null and not tur_art.is_empty():
		var tfac := maxi(1, int(tur_art.get("facings", facings)))
		var tidx: int = stage._projected_facing(pos3, heading, tur_art, tfac)
		var trect: Rect2 = RA2Art.src_rect(tur_art, tidx)
		var ttsz := tur_tex.get_size()
		if ttsz.x > 0.0 and ttsz.y > 0.0 and trect.size.x > 0.0:
			var tsc := float(tur_art.get("detail_scale", 2.0 if tur_art.get("detail_tex") != null else 1.0))
			var tfsz: Vector2 = RA2Art.frame_size(tur_art)
			var toff: Array = tur_art.get("draw_offset", [0, 0])
			var tbase := base_px + Vector2(float(toff[0]), float(toff[1]))
			var tax := (tbase.x + tfsz.x * 0.5) / maxf(1.0, tfsz.x)
			var tay := -(tbase.y + tfsz.y * 0.5) / maxf(1.0, tfsz.y)
			var tw3 := maxf(0.4, (tfsz.x / stage.world_px_per_3d) * 1.08)
			var th3 := maxf(0.4, (tfsz.y / stage.world_px_per_3d) * 1.08)
			var treg := Vector4((trect.position.x * tsc) / ttsz.x, (trect.position.y * tsc) / ttsz.y, (trect.size.x * tsc) / ttsz.x, (trect.size.y * tsc) / ttsz.y)
			var tmat: ShaderMaterial = rec.tur_mat
			tmat.set_shader_parameter("sprite_tex", tur_tex)
			tmat.set_shader_parameter("region_uv", treg)
			tmat.set_shader_parameter("anchor_x", tax)
			tmat.set_shader_parameter("anchor_y", tay)
			tmat.set_shader_parameter("forward_bias", 0.72)
			tur_quad.scale = Vector3(tw3, th3, 1.0)
			tur_quad.visible = true
			return
	tur_quad.visible = false

func sync(stage, world) -> void:
	if not is_instance_valid(world) or world.formation_gesture == null or world.formation_gesture.held == 0 or world.formation_gesture.assigned.is_empty():
		if not _entries.is_empty() or _host_3d != null:
			clear()
		return
	if stage._root_3d == null or stage._camera_3d == null:
		return
	var g = world.formation_gesture
	var heading: float = g.heading
	var seen := {}
	for u in g.assigned:
		if not is_instance_valid(u) or not (u is Unit):
			continue
		var id: int = u.get_instance_id()
		seen[id] = true
		var rec: Dictionary = _entries.get(id, {})
		if rec.is_empty():
			rec = _spawn_entry(stage, u)
			_entries[id] = rec
		var slot: Vector2 = g.assigned[u]
		var on_water: bool = stage._actor_uses_water_surface(u)
		var extra_y: float = stage._unit_extra_y(u) if u.is_air else 0.0
		var pos3: Vector3 = stage.world_2d_to_3d(slot, on_water, extra_y)
		var root: Node3D = rec.root
		root.position = pos3
		root.visible = true
		if rec.kind == "model3d":
			var body: Node3D = rec.body
			var yaw := Iso.ANGLE - heading
			var axes := Basis(Vector3.UP, yaw)
			if not u.is_air and not u.is_naval:
				var xz := Vector2(pos3.x, pos3.z)
				var gy: float = stage.get_height_at(xz.x, xz.y)
				if not (on_water and gy < stage.water_y_3d):
					var extent := maxf(0.25, float(u.radius) / maxf(0.01, stage.world_px_per_3d) * 0.7)
					var sx: float = stage._footprint_gradient(xz, Vector2(axes.x.x, axes.x.z), extent)
					var sz: float = stage._footprint_gradient(xz, Vector2(axes.z.x, axes.z.z), extent)
					var up := (Vector3.UP - axes.x * sx - axes.z * sz).normalized()
					var tangent := axes.x.slide(up).normalized()
					axes = Basis(tangent, up, tangent.cross(up))
			var total_scale: Vector3 = rec.hull_scale * float(rec.scale_factor)
			body.transform = Transform3D(axes.scaled_local(total_scale), Vector3.ZERO)
		else:
			_sync_billboard_entry(stage, rec, u, pos3, heading)
	for id in _entries.keys():
		if not seen.has(id):
			var dead_rec: Dictionary = _entries[id]
			var root: Node3D = dead_rec.get("root")
			if is_instance_valid(root):
				root.hide()
				root.queue_free()
			_entries.erase(id)

func draw_overlay(stage, canvas: Control, world) -> void:
	if not is_instance_valid(world) or world.formation_gesture == null or world.formation_gesture.held == 0 or world.formation_gesture.assigned.is_empty():
		return
	var g = world.formation_gesture
	const RING_COL := Color(0.32, 1.0, 0.50, 0.88)
	const FILL_COL := Color(0.16, 0.92, 0.42, 0.16)
	const LINE_COL := Color(0.45, 0.96, 0.52, 0.42)
	const ARROW_COL := Color(0.46, 1.0, 0.58, 0.96)
	const ARROW_OUTLINE := Color(0.03, 0.14, 0.06, 0.90)
	for u in g.assigned:
		if not is_instance_valid(u):
			continue
		var slot: Vector2 = g.assigned[u]
		var r := maxf(14.0, float(u.radius) * 0.95)
		stage.feedback.draw_disc(stage, canvas, slot, r, FILL_COL, RING_COL, 1.8)
		var from3: Vector3 = stage.world_2d_to_3d(stage.actor_visual_position(u), stage._actor_uses_water_surface(u), 0.14)
		var to3: Vector3 = stage.world_2d_to_3d(slot, stage._actor_uses_water_surface(u), 0.14)
		var seg: Dictionary = stage.feedback.project_segment(stage, from3, to3)
		if not seg.is_empty():
			Preview.paint_segment(canvas, seg.a, seg.b, LINE_COL, false)
	# Forward-facing directional arrow projected onto 3D terrain at formation anchor
	var fwd := Vector2.from_angle(g.heading)
	var side := fwd.orthogonal()
	var rows := ceili(float(g.assigned.size()) / float(maxi(1, g.columns)))
	var shaft_len := maxf(36.0, 22.0 + float(rows) * 14.0)
	var p_base: Vector2 = g.anchor
	var p_tip: Vector2 = g.anchor + fwd * shaft_len
	var p_head: Vector2 = p_tip + fwd * 14.0
	var p_left: Vector2 = p_tip - fwd * 4.0 + side * 11.0
	var p_right: Vector2 = p_tip - fwd * 4.0 - side * 11.0
	var s_base: Vector2 = stage.world_2d_to_screen(p_base, 0.25)
	var s_tip: Vector2 = stage.world_2d_to_screen(p_tip, 0.25)
	var s_head: Vector2 = stage.world_2d_to_screen(p_head, 0.25)
	var s_left: Vector2 = stage.world_2d_to_screen(p_left, 0.25)
	var s_right: Vector2 = stage.world_2d_to_screen(p_right, 0.25)
	if s_base.x > -5000.0 and s_tip.x > -5000.0 and s_head.x > -5000.0 and s_left.x > -5000.0 and s_right.x > -5000.0:
		canvas.draw_line(s_base, s_tip, ARROW_OUTLINE, 5.2, true)
		canvas.draw_line(s_base, s_tip, ARROW_COL, 2.8, true)
		var poly := PackedVector2Array([s_head, s_left, s_right])
		canvas.draw_colored_polygon(poly, ARROW_COL)
		canvas.draw_polyline(PackedVector2Array([s_head, s_left, s_right, s_head]), ARROW_OUTLINE, 1.8, true)
		# Compact formation width/facing badge
		var font := ThemeDB.fallback_font
		if font != null:
			var text := "阵型 · %d列" % g.columns if g.assigned.size() > 1 else "朝向预览"
			var tsz := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 13)
			var pos := (s_base + Vector2(-tsz.x * 0.5, 22.0)).floor()
			var bg := Rect2(pos - Vector2(7.0, tsz.y + 3.0), tsz + Vector2(14.0, 8.0))
			canvas.draw_rect(bg, Color(0.04, 0.09, 0.06, 0.82), true)
			canvas.draw_rect(bg, Color(0.32, 0.96, 0.52, 0.78), false, 1.2)
			canvas.draw_string(font, pos, text, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color(0.76, 1.0, 0.84, 0.98))
