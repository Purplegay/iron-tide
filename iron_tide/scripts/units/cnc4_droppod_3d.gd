class_name Cnc4DropPod3D
extends Node2D
## EA C&C4 native 3D Orbital Drop Pod (GDI_CRAWLER_DP_SKN + GDI_CRAWLER_DP_MOVC 107 frames)
## rendered in an isolated MSAA_4X SubViewport with cnc4_object_gdi.gdshader.

const FOLDER := "res://assets/cnc4/gdi/C4GDI_DROPPOD/"
const RESOLUTION := Vector2i(512, 512)
const FRAME_SIZE := Vector2(310, 310)

static var _cache: Dictionary = {}

var viewport: SubViewport
var hull: Node3D
var rig: Skeleton3D
var rests: Array[Transform3D] = []
var materials: Array[ShaderMaterial] = []
var thrust_light: OmniLight3D
var clip_data: Dictionary = {}
var _age := 0.0
var _duration := 2.45
var _landed := false
var _crawler_class := "offense"
var _house_col := Color(0.94, 0.71, 0.16, 1.0)
var _world_pos := Vector2.ZERO

static func _load_cache() -> Dictionary:
	if not _cache.is_empty():
		return _cache
	var skin_path := FOLDER + "skin.json"
	if not FileAccess.file_exists(skin_path):
		return {}
	var skin_doc: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(skin_path))
	var anim_path := FOLDER + "animations.json"
	var anim_doc: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(anim_path)) if FileAccess.file_exists(anim_path) else {}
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

func setup(world_pos: Vector2, crawler_class := "offense", house_col := Color(0.94, 0.71, 0.16, 1.0)) -> bool:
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
	hull.scale = Vector3.ONE * 0.92
	hull.rotation.y = Iso.eff_angle() + PI * 0.25
	world.add_child(hull)
	rig = Skeleton3D.new()
	hull.add_child(rig)
	var nskin := Skin.new()
	var globals: Array[Transform3D] = []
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

	thrust_light = OmniLight3D.new()
	thrust_light.omni_range = 160.0
	thrust_light.light_color = Color(1.0, 0.72, 0.28)
	thrust_light.light_energy = 5.0
	thrust_light.position = Vector3(0.0, 12.0, 0.0)
	hull.add_child(thrust_light)

	preload("res://scripts/units/ra3_lighting.gd").install(world)
	var cam := Camera3D.new()
	world.add_child(cam)
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.size = FRAME_SIZE.y / 1.4
	cam.position = Vector3(0, 72, 108)
	cam.rotation_degrees.x = -30

	_sample_frame(0.0)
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

func _process(delta: float) -> void:
	if get_tree().paused:
		return
	_age += delta
	if _age >= _duration:
		queue_free()
		return
	var total_f := maxf(1.0, float(clip_data.get("frames", 107)) - 1.0)
	# Frame 0..26 in first 0.55s (touchdown synced with Crawler orbital drop), then 26..106 petal open & fade
	var frame := 0.0
	if _age <= 0.55:
		frame = lerpf(0.0, 26.0, clampf(_age / 0.55, 0.0, 1.0))
	else:
		if not _landed:
			_landed = true
			if thrust_light != null:
				thrust_light.light_energy = 1.2
		frame = lerpf(26.0, total_f, clampf((_age - 0.55) / maxf(0.1, _duration - 0.55), 0.0, 1.0))
	_sample_frame(frame)
	for m in materials:
		m.set_shader_parameter("flow_time", _age)
	if viewport != null:
		viewport.render_target_update_mode = SubViewport.UPDATE_ONCE
	queue_redraw()

func _draw() -> void:
	if viewport == null:
		return
	var alpha := 1.0
	if _age > 1.45:
		alpha = clampf(1.0 - (_age - 1.45) / maxf(0.1, _duration - 1.45), 0.0, 1.0)
	var drop_lift := 0.0
	if _age < 0.55:
		var f := 1.0 - clampf(_age / 0.55, 0.0, 1.0)
		drop_lift = f * f * 260.0
	Iso.begin(self)
	var tex := viewport.get_texture()
	var rect := Rect2(-FRAME_SIZE * 0.5 + Vector2(0.0, -32.0 - drop_lift), FRAME_SIZE)
	draw_texture_rect(tex, rect, false, Color(1.0, 1.0, 1.0, alpha))
