class_name Cnc4DropPod3D
extends Node2D
## EA C&C4 native 3D Orbital Drop Pod (GDI_CRAWLER_DP_SKN + GDI_CRAWLER_DP_MOVC 107 frames)
## Full true-3D rendering inside a tall MSAA_4X SubViewport (zero 2D drop_lift faking):
##   - 0.00s..0.90s (MOVC f10..f28): true 3D orbital descent with 3x 3D thruster exhaust cones + retro light
##   - 0.90s..1.90s (MOVC f28..f58): impact touchdown, 40+ 3D petal/armor panels blow open around Crawler
##   - 1.90s..3.55s (MOVC f58..f106): top carrier re-ignites 3x 3D thrusters & rockets back to orbit

const FOLDER := "res://assets/cnc4/gdi/C4GDI_DROPPOD/"
const RESOLUTION := Vector2i(512, 1024)
const FRAME_SIZE := Vector2(360, 720)
const POD_SCALE := 0.68
const CAM_Y_FOCUS := 180.0
const DROP_SECONDS := 0.65
const TOTAL_SECONDS := 3.30

static var _cache: Dictionary = {}

var viewport: SubViewport
var hull: Node3D
var rig: Skeleton3D
var rests: Array[Transform3D] = []
var materials: Array[ShaderMaterial] = []
var thrust_light: OmniLight3D
var exhaust_bones: Array[int] = []
var exhaust_cones: Array[MeshInstance3D] = []
var clip_data: Dictionary = {}
var _age := 0.0
var _landed := false
var _smoke_acc := 0.0
var _crawler_class := "offense"
var _house_col := Color(0.94, 0.71, 0.16, 1.0)
var _world_pos := Vector2.ZERO

static func _load_cache() -> Dictionary:
	if not _cache.is_empty():
		return _cache
	var skin_path := FOLDER + "skin.json"
	if not AssetIO.has_json(skin_path):
		return {}
	var skin_doc: Dictionary = AssetIO.load_json(skin_path, {})
	var anim_path := FOLDER + "animations.json"
	var anim_doc: Dictionary = AssetIO.load_json(anim_path, {}) if AssetIO.has_json(anim_path) else {}
	var meshes: Array = []
	for part: Dictionary in skin_doc.get("meshes", []):
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		var verts := PackedVector3Array()
		var norms := PackedVector3Array()
		var uv := PackedVector2Array()
		for j in range(0, part.vertices.size(), 3):
			verts.append(Vector3(part.vertices[j], part.vertices[j + 1], part.vertices[j + 2]))
			norms.append(Vector3(part.normals[j], part.normals[j + 1], part.normals[j + 2]).normalized())
		for j in range(0, part.uv.size(), 2):
			uv.append(Vector2(part.uv[j], part.uv[j + 1]))
		var indices := PackedInt32Array()
		for j in range(0, part.indices.size(), 3):
			indices.append_array([int(part.indices[j]), int(part.indices[j + 2]), int(part.indices[j + 1])])
		arrays[Mesh.ARRAY_VERTEX] = verts
		arrays[Mesh.ARRAY_NORMAL] = norms
		arrays[Mesh.ARRAY_TEX_UV] = uv
		var uv2 := PackedVector2Array()
		uv2.resize(verts.size())
		uv2.fill(Vector2.ZERO)
		arrays[Mesh.ARRAY_TEX_UV2] = uv2
		arrays[Mesh.ARRAY_INDEX] = indices
		arrays[Mesh.ARRAY_BONES] = PackedInt32Array(part.bones)
		arrays[Mesh.ARRAY_WEIGHTS] = PackedFloat32Array(part.weights)
		var mesh := ArrayMesh.new()
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		var st := SurfaceTool.new()
		st.create_from(mesh, 0)
		st.generate_tangents()
		meshes.append(st.commit())
	_cache = {"skin": skin_doc, "clips": anim_doc, "meshes": meshes}
	return _cache

static var _exhaust_shader: Shader = null

static func _get_exhaust_shader() -> Shader:
	if _exhaust_shader != null:
		return _exhaust_shader
	var sh := Shader.new()
	sh.code = """
shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never;
uniform float flow_time = 0.0;
uniform float intensity = 1.0;
void fragment() {
	// UV.y = 0 at nozzle top, 1 at tail tip
	float v = clamp(UV.y, 0.0, 1.0);
	float axial = pow(1.0 - v, 1.45) * smoothstep(0.0, 0.08, v);
	float streak = 0.78 + 0.22 * sin(UV.x * 37.7 + flow_time * 32.0 - v * 14.0);
	float rim = pow(clamp(abs(dot(NORMAL, VIEW)), 0.0, 1.0), 0.75);
	float mask = axial * streak * rim * intensity;
	if (mask < 0.04) {
		discard;
	}
	vec3 core = mix(vec3(1.0, 0.96, 0.82), vec3(1.0, 0.56, 0.14), smoothstep(0.08, 0.65, v));
	vec3 energy = core * (2.4 * mask);
	float a = clamp(max(energy.r, max(energy.g, energy.b)) * 0.65, 0.0, 0.95);
	ALBEDO = energy / max(a, 0.0001);
	ALPHA = a;
}
"""
	_exhaust_shader = sh
	return sh

func _make_exhaust_cone() -> MeshInstance3D:
	var cone := CylinderMesh.new()
	cone.top_radius = 13.5
	cone.bottom_radius = 1.5
	cone.height = 108.0
	cone.radial_segments = 16
	cone.rings = 6
	var mat := ShaderMaterial.new()
	mat.shader = _get_exhaust_shader()
	var mi := MeshInstance3D.new()
	mi.mesh = cone
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi

func setup(world_pos: Vector2, crawler_class := "offense", house_col := Color(0.94, 0.71, 0.16, 1.0), world_angle := PI * 0.5) -> bool:
	if DisplayServer.get_name() == "headless":
		return false
	var data := _load_cache()
	if data.is_empty():
		return false
	_world_pos = world_pos
	_crawler_class = crawler_class
	_house_col = house_col
	position = world_pos
	clip_data = data.clips.get("MOVC", {})
	var skin_doc: Dictionary = data.skin

	viewport = SubViewport.new()
	viewport.size = RESOLUTION
	viewport.transparent_bg = true
	viewport.own_world_3d = true
	viewport.msaa_3d = Viewport.MSAA_4X
	viewport.render_target_update_mode = SubViewport.UPDATE_ONCE
	add_child(viewport)

	var world := Node3D.new()
	viewport.add_child(world)
	hull = Node3D.new()
	hull.scale = Vector3.ONE * POD_SCALE
	hull.rotation.y = Iso.eff_angle() - world_angle
	world.add_child(hull)
	rig = Skeleton3D.new()
	hull.add_child(rig)
	var nskin := Skin.new()
	var globals: Array[Transform3D] = []
	exhaust_bones.clear()
	for i in skin_doc.bones.size():
		var b: Dictionary = skin_doc.bones[i]
		var rest := Transform3D(Basis(Ra3BoneAnimation.quaternion(b.rotation)), Ra3BoneAnimation.vector(b.position))
		rests.append(rest)
		rig.add_bone(str(b.name))
		rig.set_bone_parent(i, int(b.parent))
		rig.set_bone_rest(i, rest)
		var g := globals[int(b.parent)] * rest if int(b.parent) >= 0 else rest
		globals.append(g)
		nskin.add_bind(i, g.affine_inverse())
		if str(b.name).to_upper().begins_with("FXEXHAUST"):
			exhaust_bones.append(i)
	rig.reset_bone_poses()

	for i in skin_doc.meshes.size():
		var part: Dictionary = skin_doc.meshes[i]
		var mat := ShaderMaterial.new()
		Cnc4BuildingModel.setup_cnc4_surface(mat, part, FOLDER, _house_col, false)
		materials.append(mat)
		var mi := MeshInstance3D.new()
		mi.mesh = data.meshes[i]
		mi.material_override = mat
		hull.add_child(mi)
		mi.skin = nskin
		mi.skeleton = mi.get_path_to(rig)

	# 3x True-3D rocket exhaust flame cones attached to EA FXExhaust01/02/03 bones
	exhaust_cones.clear()
	for _bi in exhaust_bones:
		var cone := _make_exhaust_cone()
		hull.add_child(cone)
		exhaust_cones.append(cone)

	thrust_light = OmniLight3D.new()
	thrust_light.omni_range = 240.0
	thrust_light.light_color = Color(1.0, 0.70, 0.26)
	thrust_light.light_energy = 5.5
	thrust_light.position = Vector3(0.0, 20.0, 0.0)
	hull.add_child(thrust_light)

	var lighting_rig = preload("res://scripts/units/ra3_lighting.gd").install(world)
	if lighting_rig != null and not lighting_rig.lights.is_empty():
		var sun: DirectionalLight3D = lighting_rig.lights[0]
		sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
		sun.directional_shadow_max_distance = 420.0
		sun.shadow_bias = 0.014
		sun.shadow_normal_bias = 1.25
		sun.shadow_blur = 0.65
		sun.shadow_enabled = true
	var cam := Camera3D.new()
	world.add_child(cam)
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.size = FRAME_SIZE.y / 1.5
	cam.near = 1.0
	cam.far = 2000.0
	# Strictly aligned to Iron Tide isometric -30 deg view, framing ground (0,0,0) at lower 20% and 450+ 3D units of sky above.
	cam.position = Vector3(0.0, CAM_Y_FOCUS + 250.0, 433.0127)
	cam.rotation_degrees.x = -30.0

	_sample_frame(14.0)
	_sync_thrusters(14.0)
	return true

func _sample_frame(frame: float) -> void:
	if rig == null or clip_data.is_empty():
		return
	rig.reset_bone_poses()
	var pos_offsets: Dictionary = {}
	for ch: Dictionary in clip_data.get("channels", []):
		if str(ch.type) == "Visibility":
			continue
		var b := int(ch.bone)
		if b < 0 or b >= rests.size():
			continue
		var values: Array = ch.frames
		if values.is_empty():
			continue
		var cursor := clampf(frame, 0.0, float(values.size() - 1))
		var lo := int(cursor)
		var hi := mini(lo + 1, values.size() - 1)
		var frac := cursor - float(lo)
		if str(ch.type) == "Orientation":
			var q := Ra3BoneAnimation.quaternion(values[lo]).slerp(Ra3BoneAnimation.quaternion(values[hi]), frac)
			rig.set_bone_pose_rotation(b, (rests[b].basis.get_rotation_quaternion() * Quaternion(q.x, q.z, -q.y, q.w)).normalized())
		else:
			var amount := lerpf(float(values[lo]), float(values[hi]), frac)
			var off: Vector3 = pos_offsets.get(b, Vector3.ZERO)
			match str(ch.type):
				"XTranslation": off.x += amount
				"YTranslation": off.z -= amount
				"ZTranslation": off.y += amount
			pos_offsets[b] = off
	for b_key in pos_offsets.keys():
		var bi := int(b_key)
		rig.set_bone_pose_position(bi, rests[bi].origin + rests[bi].basis * (pos_offsets[b_key] as Vector3))
	rig.force_update_all_bone_transforms()

func _sync_thrusters(frame: float) -> void:
	if rig == null:
		return
	# Thrusters burn during retro-descent (f10..f28) and carrier liftoff (f56..f106), dim while resting on pad (f29..f55).
	var burn := 0.0
	if frame < 28.5:
		burn = lerpf(1.0, 0.75, clampf((frame - 10.0) / 18.0, 0.0, 1.0))
	elif frame >= 56.0:
		burn = clampf((frame - 56.0) / 8.0, 0.0, 1.0)
	var pulse := 0.86 + 0.24 * sin(_age * 46.0)
	var avg_pos := Vector3.ZERO
	for i in exhaust_cones.size():
		var cone := exhaust_cones[i]
		var bi := exhaust_bones[i]
		var bpose := rig.get_bone_global_pose(bi)
		cone.visible = burn > 0.05
		if cone.visible:
			# Hang flame cone downward along the exhaust nozzle's world-down (-Y) vector
			var len_scale := burn * pulse * (1.28 if frame >= 56.0 else 1.0)
			cone.position = bpose.origin + Vector3(0.0, -54.0 * len_scale, 0.0)
			cone.scale = Vector3(0.75 + 0.35 * burn, len_scale, 0.75 + 0.35 * burn)
			var sm := cone.material_override as ShaderMaterial
			if sm != null:
				sm.set_shader_parameter("flow_time", _age)
				sm.set_shader_parameter("intensity", burn * pulse)
		avg_pos += bpose.origin
	if thrust_light != null:
		thrust_light.visible = burn > 0.05
		if not exhaust_bones.is_empty():
			thrust_light.position = avg_pos / float(exhaust_bones.size()) + Vector3(0.0, -24.0, 0.0)
		thrust_light.light_energy = 5.5 * burn * pulse

func _process(delta: float) -> void:
	if get_tree().paused:
		return
	var step := BattleClock.native_visual_delta(delta)
	_age += step
	if _age >= TOTAL_SECONDS:
		queue_free()
		return
	var total_f := maxf(1.0, float(clip_data.get("frames", 107)) - 1.0)
	# Phase 1 (0..0.90s): MOVC f14..f28 true-3D retro descent from sky edge -> touchdown
	# Phase 2 (0.90..3.55s): MOVC f28..f106 petal blow-open + top carrier 3D rocket liftoff
	var frame := 14.0
	if _age <= DROP_SECONDS:
		frame = lerpf(14.0, 28.0, clampf(_age / DROP_SECONDS, 0.0, 1.0))
	else:
		if not _landed:
			_landed = true
		frame = lerpf(28.0, total_f, clampf((_age - DROP_SECONDS) / maxf(0.1, TOTAL_SECONDS - DROP_SECONDS), 0.0, 1.0))
	_sample_frame(frame)
	_sync_thrusters(frame)
	# Emit subtle exhaust smoke trail during 3D descent & carrier liftoff
	_smoke_acc += step
	if _smoke_acc >= 0.09 and (frame < 28.0 or (frame >= 58.0 and frame < 96.0)):
		_smoke_acc = 0.0
		var layer := Cnc4GdiFx._layer()
		if layer != null and not exhaust_bones.is_empty():
			var top_pos := rig.get_bone_global_pose(exhaust_bones[0]).origin * POD_SCALE
			var screen_h := -top_pos.y * 0.8660254 * 1.5
			layer.spawn_sprite("FXSmoke4x", _world_pos + Vector2(randf_range(-24.0, 24.0), randf_range(-16.0, 16.0)), 22.0, 56.0, 0.65, Color(0.32, 0.30, 0.28, 0.42), false, 1.0, 2, 2, randf() * TAU, Vector2(0, 18.0), screen_h)
	for m in materials:
		m.set_shader_parameter("flow_time", _age)
	if viewport != null:
		viewport.render_target_update_mode = SubViewport.UPDATE_ONCE
	queue_redraw()

func _draw() -> void:
	if viewport == null:
		return
	var alpha := 1.0
	if _age > TOTAL_SECONDS - 0.60:
		alpha = clampf((TOTAL_SECONDS - _age) / 0.60, 0.0, 1.0)
	Iso.begin(self)
	var tex := viewport.get_texture()
	# Exact anchor: world (0,0,0) projects to (FRAME_SIZE.x * 0.5, FRAME_SIZE.y * 0.5 + CAM_Y_FOCUS * sqrt(0.75) * 1.5)
	var origin_y := FRAME_SIZE.y * 0.5 + CAM_Y_FOCUS * sqrt(0.75) * 1.5
	var rect := Rect2(Vector2(-FRAME_SIZE.x * 0.5, -origin_y + 22.0), FRAME_SIZE)
	draw_texture_rect(tex, rect, false, Color(1.0, 1.0, 1.0, alpha))
