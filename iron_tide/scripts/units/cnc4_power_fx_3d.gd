class_name Cnc4PowerFx3D
extends RefCounted

const GroundProjection = preload("res://scripts/world/ground_projection.gd")
## EA C&C4 GDI 指挥官援助与轨道离子炮原版 3D 演出与贴地贴花系统：
## - C4GDI_DROPPOD_SML (GDI_DROPPOD_SML_SKN): 小型空降舱 3D 骨骼动画 + 3 反推喷口 + 落地冲击波
## - C4GDI_ION_STRIKE (FXIONCANNONEXPLOSION): 原版 17 子网格 225 帧 3D 轨道离子炮收敛与主光柱
## - scout_drone (GDIAIRCRAFTZ): 原版 3D 侦察无人机高空盘旋 + 航迹
## - C4GDI_FIREHAWK (GUAircraftM_SKN): 原版 3D 火鹰编队超音速掠过 + 投弹
## - gdi_mine (GDIMINE): 原版 3D EMP 地雷空投抛洒与地面实体
## - levelup_rays (FXLEVELUPRAYS) / healing_sphere (FXHEALINGSPHERE): 原版 3D 治疗/晋升光柱与治疗罩
## - GroundDecalNode: 原版 512x512 TargetingDecal* 与 FXTiberium_Blast_Cracks 贴地投影（2D 等距 & 3D 舞台双路）

const DECAL_DIR := "res://assets/cnc4/gdi/fx/decals/"
const FX3D_DIR := "res://assets/cnc4/gdi/fx3d/"
const DROPPOD_SML_DIR := "res://assets/cnc4/gdi/C4GDI_DROPPOD_SML/"
const ION_STRIKE_DIR := "res://assets/cnc4/gdi/C4GDI_ION_STRIKE/"
const FIREHAWK_DIR := "res://assets/cnc4/gdi/C4GDI_FIREHAWK/"

const POWER_DECALS := {
	"SpecialPower_GDI_ScoutDrone": "TargetingDecalReconDrone",
	"SpecialPower_GDI_RepairZone": "TargetingDecalFieldRepairs",
	"SpecialPower_GDI_Restoration": "TargetingDecalStatusReboot",
	"SpecialPower_GDI_EnhanceConstruction": "TargetingDecalFieldRepairs",
	"SpecialPower_GDI_RapidFire": "TargetingDecalOverkill",
	"SpecialPower_GDI_EngineerElite": "TargetingDecalTechSupport",
	"SpecialPower_GDI_EMPMineDrop": "TargetingDecalEMPMineDrop",
	"SpecialPower_GDI_PersonalShields": "TargetingDecalPointDefenceShields",
	"SpecialPower_GDI_SupplyDrop": "TargetingDecalSupplyDrop",
	"SpecialPower_GDI_MirrorCoat": "TargetingDecalMirrorCoat",
	"SpecialPower_GDI_MassPromotion": "TargetingDecalBattleHardening",
	"SpecialPower_GDI_Resonance": "TargetingDecalDisplacementField",
	"SpecialPower_GDI_SonicArtillery": "TargetingDecalSonicArtillery",
	"SpecialPower_GDI_FirehawkStrike": "TargetingDecalFireHawkAirstrike",
	"SpecialPower_GDI_SeismicDisturbance": "TargetingDecalSeismicDisturbance",
	"SpecialPower_GDI_IonCannon": "TargetingDecalIonCannonStrike",
}

static var _decal_cache: Dictionary = {}
static var _rig_cache: Dictionary = {}
static var _static_icon_vps: Dictionary = {}
static var _glow_shader: Shader = null
static var _exhaust_shader: Shader = null
static var _viewport_add_mat: ShaderMaterial = null

## 纯加色 3D SubViewport 离屏合成材质（2D 等距与 RA3 3D 舞台共用）：
## 直接将离屏 RGB 按顶点颜色/淡出系数做 blend_add，不二次乘以视口 Alpha，数学上彻底杜绝黑边。
static func viewport_add_material() -> ShaderMaterial:
	if _viewport_add_mat != null:
		return _viewport_add_mat
	var sh := Shader.new()
	sh.code = """
shader_type canvas_item;
render_mode unshaded, blend_add;
void fragment() {
	vec3 rgb = texture(TEXTURE, UV).rgb * COLOR.rgb * COLOR.a;
	COLOR = vec4(rgb, 1.0);
}
"""
	_viewport_add_mat = ShaderMaterial.new()
	_viewport_add_mat.shader = sh
	return _viewport_add_mat

static func decal_texture(name: String) -> Texture2D:
	if name.is_empty():
		return null
	if _decal_cache.has(name):
		return _decal_cache[name]
	var path := DECAL_DIR + name + ".png"
	var tex: Texture2D = load(path) if ResourceLoader.exists(path) else null
	_decal_cache[name] = tex
	return tex

static func power_decal_texture(power_id: String) -> Texture2D:
	var nm := str(POWER_DECALS.get(power_id, ""))
	return decal_texture(nm) if not nm.is_empty() else null

static func _get_glow_shader() -> Shader:
	if _glow_shader != null:
		return _glow_shader
	var sh := Shader.new()
	sh.code = """
shader_type spatial;
render_mode unshaded, cull_disabled, blend_add, depth_draw_never;
uniform sampler2D albedo_tex : source_color, filter_linear_mipmap;
uniform vec4 tint : source_color = vec4(1.0);
uniform float boost = 1.65;
uniform float scroll_v = 0.0;
void fragment() {
	vec2 uv = UV + vec2(0.0, scroll_v);
	vec4 c = texture(albedo_tex, uv);
	float luma = max(c.r, max(c.g, c.b));
	float mask = smoothstep(0.04, 0.22, luma) * c.a;
	if (mask < 0.01) {
		discard;
	}
	vec3 energy = c.rgb * tint.rgb * (boost * mask * tint.a);
	float a = clamp(max(energy.r, max(energy.g, energy.b)), 0.0, 1.0);
	if (a < 0.004) {
		discard;
	}
	ALBEDO = energy / max(a, 0.0001);
	ALPHA = a;
}
"""
	_glow_shader = sh
	return sh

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

static func _load_rig(folder: String) -> Dictionary:
	if _rig_cache.has(folder):
		return _rig_cache[folder]
	var skin_path := folder + "skin.json"
	if not AssetIO.has_json(skin_path):
		return {}
	var skin_doc: Dictionary = AssetIO.load_json(skin_path, {})
	var anim_path := folder + "animations.json"
	var anim_doc: Dictionary = AssetIO.load_json(anim_path, {}) if AssetIO.has_json(anim_path) else {}
	var meshes: Array[ArrayMesh] = []
	for part: Dictionary in skin_doc.get("meshes", []):
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		var verts := PackedVector3Array()
		var norms := PackedVector3Array()
		var uv := PackedVector2Array()
		var vsrc: Array = part.vertices
		var nsrc: Array = part.normals
		for j in range(0, vsrc.size(), 3):
			verts.append(Vector3(float(vsrc[j]), float(vsrc[j + 1]), float(vsrc[j + 2])))
			norms.append(Vector3(float(nsrc[j]), float(nsrc[j + 1]), float(nsrc[j + 2])).normalized())
		var uvsrc: Array = part.uv
		for j in range(0, uvsrc.size(), 2):
			uv.append(Vector2(float(uvsrc[j]), float(uvsrc[j + 1])))
		var indices := PackedInt32Array()
		var isrc: Array = part.indices
		for j in range(0, isrc.size(), 3):
			indices.append_array([int(isrc[j]), int(isrc[j + 2]), int(isrc[j + 1])])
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
	var out := {"skin": skin_doc, "clips": anim_doc, "meshes": meshes}
	_rig_cache[folder] = out
	return out

static func _build_fx3d_mesh(piece: Dictionary) -> ArrayMesh:
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	var verts := PackedVector3Array()
	var norms := PackedVector3Array()
	var uv := PackedVector2Array()
	var vsrc: Array = piece.vertices
	var nsrc: Array = piece.normals
	for j in range(0, vsrc.size(), 3):
		verts.append(Vector3(float(vsrc[j]), float(vsrc[j + 1]), float(vsrc[j + 2])))
		norms.append(Vector3(float(nsrc[j]), float(nsrc[j + 1]), float(nsrc[j + 2])).normalized())
	var uvsrc: Array = piece.uv
	for j in range(0, uvsrc.size(), 2):
		uv.append(Vector2(float(uvsrc[j]), float(uvsrc[j + 1])))
	var indices := PackedInt32Array()
	var isrc: Array = piece.indices
	for j in range(0, isrc.size(), 3):
		indices.append_array([int(isrc[j]), int(isrc[j + 2]), int(isrc[j + 1])])
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = norms
	arrays[Mesh.ARRAY_TEX_UV] = uv
	var uv2 := PackedVector2Array()
	uv2.resize(verts.size())
	uv2.fill(Vector2.ZERO)
	arrays[Mesh.ARRAY_TEX_UV2] = uv2
	arrays[Mesh.ARRAY_INDEX] = indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	var st := SurfaceTool.new()
	st.create_from(mesh, 0)
	st.generate_tangents()
	return st.commit()

## 共享离屏 3D 渲染纹理缓存（用于地面 3D GDIMine、3D FXLEVELUPRAYS、3D FXHEALINGSPHERE）
static func shared_prop_texture(host: Node, prop_id: String) -> Texture2D:
	if DisplayServer.get_name() == "headless" or host == null or not is_instance_valid(host):
		return null
	var existing = _static_icon_vps.get(prop_id)
	if existing != null and is_instance_valid(existing):
		return (existing as SubViewport).get_texture()
	var json_path := FX3D_DIR + prop_id + ".json"
	if not AssetIO.has_json(json_path):
		return null
	var doc: Dictionary = AssetIO.load_json(json_path, {})
	var pieces: Array = doc.get("pieces", [])
	if pieces.is_empty():
		return null
	var vp := SubViewport.new()
	vp.size = Vector2i(128, 128) if prop_id == "gdi_mine" else Vector2i(192, 192)
	vp.transparent_bg = true
	vp.own_world_3d = true
	vp.msaa_3d = Viewport.MSAA_4X if prop_id == "gdi_mine" else Viewport.MSAA_DISABLED
	vp.render_target_update_mode = SubViewport.UPDATE_ONCE
	host.add_child(vp)
	var world := Node3D.new()
	vp.add_child(world)
	var bounds := AABB()
	var has_bounds := false
	for p: Dictionary in pieces:
		var mi := MeshInstance3D.new()
		mi.mesh = _build_fx3d_mesh(p)
		var mat_dict: Dictionary = p.get("material", {})
		var sh_name := str(p.get("shader", "")).to_lower()
		var mat := ShaderMaterial.new()
		if mat_dict.has("DiffuseTexture") and not sh_name.contains("defaultw3d"):
			Cnc4BuildingModel.setup_cnc4_surface(mat, {"material": mat_dict, "native_material": {"shader": sh_name, "constants": p.get("constants", {})}}, FX3D_DIR, Color(0.94, 0.71, 0.16, 1.0), false)
		else:
			mat.shader = _get_glow_shader()
			var tfile := str(mat_dict.get("Texture_0", mat_dict.get("DiffuseTexture", "")))
			if not tfile.is_empty():
				mat.set_shader_parameter("albedo_tex", Cnc4BuildingModel.load_mip_texture(FX3D_DIR + tfile))
			var tint := Color(0.45, 1.0, 0.72, 0.95) if prop_id == "healing_sphere" else Color(1.0, 0.92, 0.45, 0.98)
			mat.set_shader_parameter("tint", tint)
			mat.set_shader_parameter("boost", 1.75)
		mi.material_override = mat
		world.add_child(mi)
		bounds = mi.get_aabb() if not has_bounds else bounds.merge(mi.get_aabb())
		has_bounds = true
	var light_root := Node3D.new()
	world.add_child(light_root)
	preload("res://scripts/units/ra3_lighting.gd").install(light_root)
	var cam := Camera3D.new()
	world.add_child(cam)
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	var center := bounds.get_center()
	var span := maxf(2.0, bounds.size.length())
	cam.size = span * (1.05 if prop_id == "gdi_mine" else 1.15)
	cam.position = center + Vector3(0.0, 0.75, 1.18).normalized() * maxf(120.0, span * 2.5)
	cam.look_at(center)
	_static_icon_vps[prop_id] = vp
	return vp.get_texture()

static func _sample_rig_frame(rig: Skeleton3D, rests: Array[Transform3D], clip_data: Dictionary, frame: float, mesh_bones: Array[int] = [], mesh_nodes: Array[MeshInstance3D] = []) -> void:
	if rig == null or clip_data.is_empty():
		return
	rig.reset_bone_poses()
	var pos_offsets: Dictionary = {}
	var vis_by_bone: Dictionary = {}
	for ch: Dictionary in clip_data.get("channels", []):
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
		var ctype := str(ch.type)
		if ctype == "Visibility":
			vis_by_bone[b] = float(values[lo]) > 0.5
		elif ctype == "Orientation":
			var q := Ra3BoneAnimation.quaternion(values[lo]).slerp(Ra3BoneAnimation.quaternion(values[hi]), frac)
			rig.set_bone_pose_rotation(b, (rests[b].basis.get_rotation_quaternion() * Quaternion(q.x, q.z, -q.y, q.w)).normalized())
		else:
			var amount := lerpf(float(values[lo]), float(values[hi]), frac)
			var off: Vector3 = pos_offsets.get(b, Vector3.ZERO)
			match ctype:
				"XTranslation": off.x += amount
				"YTranslation": off.z -= amount
				"ZTranslation": off.y += amount
			pos_offsets[b] = off
	for b_key in pos_offsets.keys():
		var bi := int(b_key)
		rig.set_bone_pose_position(bi, rests[bi].origin + rests[bi].basis * (pos_offsets[b_key] as Vector3))
	rig.force_update_all_bone_transforms()
	if not vis_by_bone.is_empty() and not mesh_nodes.is_empty():
		for i in mesh_nodes.size():
			var bi: int = mesh_bones[i] if i < mesh_bones.size() else -1
			if bi >= 0 and vis_by_bone.has(bi):
				mesh_nodes[i].visible = bool(vis_by_bone[bi])


# ================================================================== 1. 原版小型 3D 空降舱 (GDI_DROPPOD_SML_SKN)
class SmallDropPodNode:
	extends Node2D
	const RESOLUTION := Vector2i(384, 768)
	const FRAME_SIZE := Vector2(210.0, 420.0)
	const POD_SCALE := 0.54
	const CAM_Y_FOCUS := 135.0
	const LAND_TIME := 0.62
	const TOTAL_TIME := 1.48

	var viewport: SubViewport
	var hull: Node3D
	var rig: Skeleton3D
	var rests: Array[Transform3D] = []
	var exhaust_bones: Array[int] = []
	var exhaust_cones: Array[MeshInstance3D] = []
	var thrust_light: OmniLight3D
	var clip_data: Dictionary = {}
	var _age := 0.0
	var _landed := false
	var _smoke_acc := 0.0
	var _kind := "engineer"
	var _world_pos := Vector2.ZERO

	func setup(world_pos: Vector2, kind := "engineer", house_col := Color(0.94, 0.71, 0.16, 1.0)) -> bool:
		_world_pos = world_pos
		_kind = kind
		position = world_pos
		if DisplayServer.get_name() == "headless":
			return true
		var data := Cnc4PowerFx3D._load_rig(Cnc4PowerFx3D.DROPPOD_SML_DIR)
		if data.is_empty():
			return false
		clip_data = data.clips.get("DROP", {})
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
		hull.rotation.y = Iso.eff_angle() - PI * 0.25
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
			Cnc4BuildingModel.setup_cnc4_surface(mat, part, Cnc4PowerFx3D.DROPPOD_SML_DIR, house_col, false)
			var mi := MeshInstance3D.new()
			mi.mesh = data.meshes[i]
			mi.material_override = mat
			hull.add_child(mi)
			mi.skin = nskin
			mi.skeleton = mi.get_path_to(rig)
		exhaust_cones.clear()
		for _bi in exhaust_bones:
			var cone := CylinderMesh.new()
			cone.top_radius = 9.0
			cone.bottom_radius = 1.2
			cone.height = 78.0
			cone.radial_segments = 14
			cone.rings = 5
			var emat := ShaderMaterial.new()
			emat.shader = Cnc4PowerFx3D._get_exhaust_shader()
			var cmi := MeshInstance3D.new()
			cmi.mesh = cone
			cmi.material_override = emat
			cmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			hull.add_child(cmi)
			exhaust_cones.append(cmi)
		thrust_light = OmniLight3D.new()
		thrust_light.omni_range = 190.0
		thrust_light.light_color = Color(1.0, 0.72, 0.28)
		thrust_light.light_energy = 4.5
		hull.add_child(thrust_light)
		var light_root := Node3D.new()
		world.add_child(light_root)
		var lrig = preload("res://scripts/units/ra3_lighting.gd").install(light_root)
		if lrig != null and not lrig.lights.is_empty():
			var sun: DirectionalLight3D = lrig.lights[0]
			sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
			sun.directional_shadow_max_distance = 320.0
			sun.shadow_enabled = true
		var cam := Camera3D.new()
		world.add_child(cam)
		cam.projection = Camera3D.PROJECTION_ORTHOGONAL
		cam.size = FRAME_SIZE.y / 1.5
		cam.near = 1.0
		cam.far = 2000.0
		cam.position = Vector3(0.0, CAM_Y_FOCUS + 220.0, 381.0512)
		cam.rotation_degrees.x = -30.0
		_update_pose(36.0)
		return true

	func _update_pose(frame: float) -> void:
		if rig == null:
			return
		Cnc4PowerFx3D._sample_rig_frame(rig, rests, clip_data, frame)
		var burn := clampf(1.0 - maxf(0.0, (frame - 42.0) / 3.0), 0.0, 1.0)
		var pulse := 0.86 + 0.24 * sin(_age * 46.0)
		var avg := Vector3.ZERO
		for i in exhaust_cones.size():
			var cone := exhaust_cones[i]
			var pose := rig.get_bone_global_pose(exhaust_bones[i])
			avg += pose.origin
			cone.visible = burn > 0.03
			if cone.visible:
				cone.position = pose.origin + Vector3(0.0, -34.0 * burn * pulse, 0.0)
				cone.scale = Vector3(0.85 + 0.2 * pulse, burn * pulse, 0.85 + 0.2 * pulse)
				var sm := cone.material_override as ShaderMaterial
				if sm != null:
					sm.set_shader_parameter("flow_time", _age)
					sm.set_shader_parameter("intensity", burn * 1.25)
		if thrust_light != null:
			if not exhaust_bones.is_empty():
				thrust_light.position = avg / float(exhaust_bones.size()) + Vector3(0.0, -16.0, 0.0)
			thrust_light.light_energy = 4.6 * burn * pulse

	func _process(delta: float) -> void:
		if get_tree().paused:
			return
		var nd := BattleClock.native_visual_delta(delta)
		_age += nd
		if _age >= TOTAL_TIME:
			queue_free()
			return
		var frame := lerpf(36.0, 43.0, clampf(_age / LAND_TIME, 0.0, 1.0)) if _age < LAND_TIME else lerpf(43.0, 49.0, clampf((_age - LAND_TIME) / maxf(0.1, TOTAL_TIME - LAND_TIME), 0.0, 1.0))
		if rig != null:
			_update_pose(frame)
		_smoke_acc += nd
		if _age < LAND_TIME and _smoke_acc >= 0.06:
			_smoke_acc = 0.0
			var layer := Cnc4GdiFx._layer()
			if layer != null:
				var lift := -lerpf(210.0, 12.0, clampf(_age / LAND_TIME, 0.0, 1.0))
				layer.spawn_sprite("FXSmokeBallA", _world_pos, 18.0, 44.0, 0.46, Color(0.82, 0.78, 0.72, 0.42), false, 1.0, 1, 1, randf() * TAU, Vector2(0, -18.0), lift)
				layer.spawn_sprite("FXGDICannonFlash", _world_pos, 22.0, 34.0, 0.14, Color(1.0, 0.76, 0.34, 0.90), true, 1.45, 1, 1, PI * 0.5, Vector2.ZERO, lift + 10.0)
		if not _landed and _age >= LAND_TIME:
			_landed = true
			Cnc4GdiFx.spawn_droppod_sml_impact(_world_pos, _kind)
		if viewport != null:
			viewport.render_target_update_mode = SubViewport.UPDATE_ONCE
		queue_redraw()

	func fade_alpha() -> float:
		return clampf((TOTAL_TIME - _age) / 0.38, 0.0, 1.0) if _age > TOTAL_TIME - 0.38 else 1.0

	func _draw() -> void:
		if viewport == null:
			return
		Iso.begin(self)
		draw_texture_rect(viewport.get_texture(), Rect2(-FRAME_SIZE.x * 0.5, -FRAME_SIZE.y * 0.80, FRAME_SIZE.x, FRAME_SIZE.y), false, Color(1.0, 1.0, 1.0, fade_alpha()))


# ================================================================== 2. 原版 3D 轨道离子炮打击 (FXIONCANNONEXPLOSION)
class IonCannonStrike3DNode:
	extends Node2D
	const RESOLUTION := Vector2i(560, 760)
	const BASE_FRAME_SIZE := Vector2(560.0, 760.0)
	const MODEL_SCALE := 0.92
	const CAM_Y_FOCUS := 175.0
	const CAM_DIV := 1.35
	# 3D 地面 (0, 0, 0) 在正交 -30° 相机下的精确纵向归一化锚点：0.5 + CAM_Y_FOCUS * cos(30°) / (BASE_FRAME_SIZE.y / CAM_DIV)
	const GROUND_ANCHOR_Y := 0.5 + (CAM_Y_FOCUS * 0.8660254) / (BASE_FRAME_SIZE.y / CAM_DIV)
	const CONVERGE_TIME := 2.40
	const TOTAL_TIME := 4.35

	var viewport: SubViewport
	var hull: Node3D
	var rig: Skeleton3D
	var rests: Array[Transform3D] = []
	var mesh_bones: Array[int] = []
	var mesh_nodes: Array[MeshInstance3D] = []
	var beam_mats: Array[ShaderMaterial] = []
	var clip_data: Dictionary = {}
	var _age := 0.0
	var _radius := 240.0
	var _radius_scale := 1.0

	func frame_size() -> Vector2:
		return BASE_FRAME_SIZE * _radius_scale

	func setup(world_pos: Vector2, radius := 240.0, converge_dur := 2.4) -> bool:
		position = world_pos
		_radius = radius
		_radius_scale = clampf(radius / 240.0, 0.72, 1.35)
		material = Cnc4PowerFx3D.viewport_add_material()
		if DisplayServer.get_name() == "headless":
			return true
		var data := Cnc4PowerFx3D._load_rig(Cnc4PowerFx3D.ION_STRIKE_DIR)
		if data.is_empty():
			return false
		clip_data = data.clips.get("STRIKE", {})
		var skin_doc: Dictionary = data.skin
		viewport = SubViewport.new()
		viewport.size = RESOLUTION
		viewport.transparent_bg = true
		viewport.own_world_3d = true
		viewport.msaa_3d = Viewport.MSAA_DISABLED
		viewport.render_target_update_mode = SubViewport.UPDATE_ONCE
		add_child(viewport)
		var world := Node3D.new()
		viewport.add_child(world)
		hull = Node3D.new()
		hull.scale = Vector3.ONE * MODEL_SCALE
		hull.rotation.y = Iso.eff_angle()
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
		mesh_bones.clear()
		mesh_nodes.clear()
		beam_mats.clear()
		for i in skin_doc.meshes.size():
			var part: Dictionary = skin_doc.meshes[i]
			var mat := ShaderMaterial.new()
			mat.shader = Cnc4PowerFx3D._get_glow_shader()
			var mdict: Dictionary = part.get("material", {})
			var tfile := str(mdict.get("Texture_0", mdict.get("DiffuseTexture", "FXIonCannon.png")))
			mat.set_shader_parameter("albedo_tex", Cnc4BuildingModel.load_mip_texture(Cnc4PowerFx3D.ION_STRIKE_DIR + tfile))
			var is_glow := str(part.get("name", "")).to_upper().contains("GLOW")
			mat.set_shader_parameter("tint", Color(0.55, 0.94, 1.0, 0.92) if is_glow else Color(0.48, 0.92, 1.0, 1.0))
			mat.set_shader_parameter("boost", 1.75 if not is_glow else 1.45)
			# EA skin.json: 仅光柱网格 (TexCoordMapper_0=1) 沿 V 滚动，地面 6 角星芒 (GLOW, TexCoordMapper_0=0) 禁止滚动以免截断回绕。
			if not is_glow:
				beam_mats.append(mat)
			var mi := MeshInstance3D.new()
			mi.mesh = data.meshes[i]
			mi.material_override = mat
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			hull.add_child(mi)
			mi.skin = nskin
			mi.skeleton = mi.get_path_to(rig)
			mesh_bones.append(int(part.get("bone", 0)))
			mesh_nodes.append(mi)
		var cam := Camera3D.new()
		world.add_child(cam)
		cam.projection = Camera3D.PROJECTION_ORTHOGONAL
		cam.size = BASE_FRAME_SIZE.y / CAM_DIV
		cam.near = 1.0
		cam.far = 2600.0
		cam.position = Vector3(0.0, CAM_Y_FOCUS + 310.0, 536.935)
		cam.rotation_degrees.x = -30.0
		if converge_dur > 0.0:
			Cnc4PowerFx3D._sample_rig_frame(rig, rests, clip_data, 0.0, mesh_bones, mesh_nodes)
		return true

	func _process(delta: float) -> void:
		if get_tree().paused:
			return
		var nd := BattleClock.native_visual_delta(delta)
		_age += nd
		if _age >= TOTAL_TIME:
			queue_free()
			return
		var frame := 0.0
		if _age < CONVERGE_TIME:
			frame = lerpf(0.0, 163.0, clampf(_age / CONVERGE_TIME, 0.0, 1.0))
		else:
			frame = lerpf(169.0, 223.0, clampf((_age - CONVERGE_TIME) / maxf(0.1, TOTAL_TIME - CONVERGE_TIME), 0.0, 1.0))
		if rig != null:
			Cnc4PowerFx3D._sample_rig_frame(rig, rests, clip_data, frame, mesh_bones, mesh_nodes)
			for bm in beam_mats:
				bm.set_shader_parameter("scroll_v", -_age * 2.4)
		if viewport != null:
			viewport.render_target_update_mode = SubViewport.UPDATE_ONCE
		queue_redraw()

	func fade_alpha() -> float:
		return clampf((TOTAL_TIME - _age) / 0.55, 0.0, 1.0) if _age > TOTAL_TIME - 0.55 else 1.0

	func _draw() -> void:
		if viewport == null:
			return
		var fsz := frame_size()
		Iso.begin(self)
		draw_texture_rect(viewport.get_texture(), Rect2(-fsz.x * 0.5, -fsz.y * GROUND_ANCHOR_Y, fsz.x, fsz.y), false, Color(1.0, 1.0, 1.0, fade_alpha()))


# ================================================================== 3. 原版 3D 侦察无人机 (GDIAIRCRAFTZ)
class ScoutDrone3DNode:
	extends Node2D
	const RESOLUTION := Vector2i(160, 160)
	const FRAME_SIZE := Vector2(88.0, 88.0)
	const ORBIT_LIFT := 120.0

	var viewport: SubViewport
	var hull: Node3D
	var _center := Vector2.ZERO
	var _orbit_r := 95.0
	var _age := 0.0
	var _duration := 25.0
	var _trail_acc := 0.0
	var _heading := 0.0

	func setup(center: Vector2, radius: float, duration: float, house_col := Color(0.94, 0.71, 0.16, 1.0)) -> bool:
		_center = center
		_orbit_r = clampf(radius * 0.36, 54.0, 118.0)
		_duration = maxf(1.0, duration)
		position = center + Vector2(_orbit_r, 0.0)
		if DisplayServer.get_name() == "headless":
			return true
		var json_path := Cnc4PowerFx3D.FX3D_DIR + "scout_drone.json"
		if not AssetIO.has_json(json_path):
			return false
		var doc: Dictionary = AssetIO.load_json(json_path, {})
		var pieces: Array = doc.get("pieces", [])
		if pieces.is_empty():
			return false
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
		world.add_child(hull)
		for p: Dictionary in pieces:
			var mi := MeshInstance3D.new()
			mi.mesh = Cnc4PowerFx3D._build_fx3d_mesh(p)
			var mat := ShaderMaterial.new()
			Cnc4BuildingModel.setup_cnc4_surface(mat, {"material": p.get("material", {}), "native_material": {"shader": str(p.get("shader", "")), "constants": p.get("constants", {})}}, Cnc4PowerFx3D.FX3D_DIR, house_col, false)
			mi.material_override = mat
			hull.add_child(mi)
		var light_root := Node3D.new()
		world.add_child(light_root)
		preload("res://scripts/units/ra3_lighting.gd").install(light_root)
		var cam := Camera3D.new()
		world.add_child(cam)
		cam.projection = Camera3D.PROJECTION_ORTHOGONAL
		cam.size = 76.0
		cam.position = Vector3(0.0, 100.0, 173.205)
		cam.rotation_degrees.x = -30.0
		return true

	func current_lift() -> float:
		return ORBIT_LIFT

	func _process(delta: float) -> void:
		if get_tree().paused:
			return
		var nd := BattleClock.native_visual_delta(delta)
		_age += nd
		if _age >= _duration:
			queue_free()
			return
		var ang := _age * 1.45
		var next_pos := _center + Vector2.from_angle(ang) * _orbit_r
		var vel := next_pos - position
		if vel.length_squared() > 0.001:
			_heading = vel.angle()
		position = next_pos
		if hull != null:
			hull.rotation.y = Iso.eff_angle() - _heading
			hull.rotation.x = 0.24
		_trail_acc += nd
		if _trail_acc >= 0.07:
			_trail_acc = 0.0
			var layer := Cnc4GdiFx._layer()
			if layer != null:
				var back := -Vector2.from_angle(_heading) * 14.0
				layer.spawn_sprite("FXMissileStreak", position + back, 18.0, 6.0, 0.38, Color(0.55, 0.90, 1.0, 0.72), true, 1.40, 1, 1, Cnc4GdiFx._iso_angle(Vector2.from_angle(_heading)), Vector2.ZERO, -ORBIT_LIFT)
		if viewport != null:
			viewport.render_target_update_mode = SubViewport.UPDATE_ONCE
		queue_redraw()

	func _draw() -> void:
		if viewport == null:
			return
		Iso.begin(self)
		var lift_v := Vector2(0.0, -ORBIT_LIFT)
		# Soft ground shadow beneath flying recon drone
		draw_colored_polygon(Iso.ell(Vector2.ZERO, 16.0, 10.0, 16), Color(0.02, 0.04, 0.08, 0.26))
		draw_texture_rect(viewport.get_texture(), Rect2(lift_v - FRAME_SIZE * 0.5, FRAME_SIZE), false)


# ================================================================== 4. 原版 3D 火鹰空袭编队机 (GUAircraftM_SKN)
class FirehawkStrike3DNode:
	extends Node2D
	const RESOLUTION := Vector2i(224, 224)
	const FRAME_SIZE := Vector2(132.0, 132.0)
	const CRUISE_LIFT := 135.0

	var viewport: SubViewport
	var hull: Node3D
	var rig: Skeleton3D
	var rests: Array[Transform3D] = []
	var clip_data: Dictionary = {}
	var _from := Vector2.ZERO
	var _to := Vector2.ZERO
	var _drop_pt := Vector2.ZERO
	var _duration := 1.65
	var _age := 0.0
	var _trail_acc := 0.0
	var _dropped := false
	var _heading := 0.0

	func setup(from_pos: Vector2, to_pos: Vector2, drop_pt: Vector2, duration: float, house_col := Color(0.94, 0.71, 0.16, 1.0)) -> bool:
		_from = from_pos
		_to = to_pos
		_drop_pt = drop_pt
		_duration = maxf(0.4, duration)
		_heading = from_pos.angle_to_point(to_pos)
		position = from_pos
		if DisplayServer.get_name() == "headless":
			return true
		var data := Cnc4PowerFx3D._load_rig(Cnc4PowerFx3D.FIREHAWK_DIR)
		if data.is_empty():
			return false
		clip_data = data.clips.get("FLYA", data.clips.get("IDLA", {}))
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
		hull.rotation.y = Iso.eff_angle() - _heading
		hull.rotation.z = -0.08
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
			if str(part.get("name", "")).to_upper().contains("FXSTROBE"):
				continue
			var mat := ShaderMaterial.new()
			Cnc4BuildingModel.setup_cnc4_surface(mat, part, Cnc4PowerFx3D.FIREHAWK_DIR, house_col, false)
			var mi := MeshInstance3D.new()
			mi.mesh = data.meshes[i]
			mi.material_override = mat
			hull.add_child(mi)
			mi.skin = nskin
			mi.skeleton = mi.get_path_to(rig)
		var light_root := Node3D.new()
		world.add_child(light_root)
		preload("res://scripts/units/ra3_lighting.gd").install(light_root)
		var cam := Camera3D.new()
		world.add_child(cam)
		cam.projection = Camera3D.PROJECTION_ORTHOGONAL
		cam.size = 112.0
		cam.position = Vector3(0.0, 150.0, 259.8076)
		cam.rotation_degrees.x = -30.0
		Cnc4PowerFx3D._sample_rig_frame(rig, rests, clip_data, 0.0)
		return true

	func current_lift() -> float:
		var t := clampf(_age / _duration, 0.0, 1.0)
		# Supersonic dive near center & climb out (EA ParabolicUpdate CruiseHeight 300 -> AttackHeight 200)
		return CRUISE_LIFT - sin(t * PI) * 28.0

	func _process(delta: float) -> void:
		if get_tree().paused:
			return
		var nd := BattleClock.native_visual_delta(delta)
		_age += nd
		if _age >= _duration:
			queue_free()
			return
		var t := clampf(_age / _duration, 0.0, 1.0)
		position = _from.lerp(_to, t)
		if rig != null and not clip_data.is_empty():
			var nframes := maxf(1.0, float(clip_data.get("frames", 1)) - 1.0)
			Cnc4PowerFx3D._sample_rig_frame(rig, rests, clip_data, fposmod(_age * 30.0, nframes))
		if hull != null:
			hull.rotation.x = 0.22 * sin(t * PI * 2.0)
		var lift := current_lift()
		_trail_acc += nd
		if _trail_acc >= 0.045:
			_trail_acc = 0.0
			var layer := Cnc4GdiFx._layer()
			if layer != null:
				var fwd := Vector2.from_angle(_heading)
				var side := fwd.orthogonal() * 14.0
				for s in [-1.0, 1.0]:
					var ep: Vector2 = position - fwd * 18.0 + side * s
					layer.spawn_sprite("FXAlienBlood", ep, 16.0, 6.0, 0.16, Color(1.0, 0.72, 0.30, 0.92), true, 1.55, 1, 1, Cnc4GdiFx._iso_angle(fwd), -fwd * 32.0, -lift)
					layer.spawn_sprite("FXMissileStreak", ep, 24.0, 8.0, 0.42, Color(0.85, 0.90, 0.98, 0.56), true, 1.25, 1, 1, Cnc4GdiFx._iso_angle(fwd), Vector2.ZERO, -lift)
		if not _dropped and t >= 0.46:
			_dropped = true
			Cnc4GdiFx.spawn_firehawk_salvo_fx(position, _drop_pt, lift)
		if viewport != null:
			viewport.render_target_update_mode = SubViewport.UPDATE_ONCE
		queue_redraw()

	func _draw() -> void:
		if viewport == null:
			return
		Iso.begin(self)
		var lift_v := Vector2(0.0, -current_lift())
		draw_colored_polygon(Iso.ell(Vector2.ZERO, 24.0, 14.0, 18), Color(0.02, 0.04, 0.08, 0.28))
		draw_texture_rect(viewport.get_texture(), Rect2(lift_v - FRAME_SIZE * 0.5, FRAME_SIZE), false)


# ================================================================== 5. 原版 3D EMP 地雷空中抛洒动画 (FX_GDI_MineDrop)
class MineScatter3DNode:
	extends Node2D
	var _mines: Array[Dictionary] = []
	var _age := 0.0
	var _dur := 0.78

	func setup(center: Vector2, spread := 96.0, count := 12) -> void:
		position = center
		_mines.clear()
		for i in count:
			var ang := TAU * float(i) / float(maxi(1, count)) + randf_range(-0.22, 0.22)
			var dist := spread * randf_range(0.18, 0.95)
			_mines.append({
				"dst": Vector2.from_angle(ang) * dist,
				"h0": randf_range(95.0, 155.0),
				"rot": randf() * TAU,
				"spin": randf_range(-9.0, 9.0),
				"delay": randf_range(0.0, 0.14),
			})

	func _process(delta: float) -> void:
		if get_tree().paused:
			return
		_age += BattleClock.native_visual_delta(delta)
		if _age >= _dur:
			queue_free()
			return
		queue_redraw()

	func _draw() -> void:
		var layer := Cnc4GdiFx._layer()
		var tex := Cnc4PowerFx3D.shared_prop_texture(layer, "gdi_mine") if layer != null else null
		Iso.begin(self)
		for m in _mines:
			var t := clampf((_age - float(m.delay)) / maxf(0.15, _dur - float(m.delay)), 0.0, 1.0)
			if t <= 0.0:
				continue
			var off: Vector2 = (m.dst as Vector2) * t
			var lift := float(m.h0) * (1.0 - t * t)
			var p := Iso.dir(off) + Vector2(0.0, -lift)
			if tex != null:
				draw_texture_rect(tex, Rect2(p - Vector2(11.0, 11.0), Vector2(22.0, 22.0)), false, Color(1.0, 1.0, 1.0, clampf((1.0 - t) * 4.0, 0.4, 1.0)))
			else:
				draw_circle(p, 4.0, Color(0.45, 0.90, 1.0, 0.92))

	func draw_projected(stage, canvas: Control, scale: float) -> void:
		var layer := Cnc4GdiFx._layer()
		var tex := Cnc4PowerFx3D.shared_prop_texture(layer, "gdi_mine") if layer != null else null
		var sz := maxf(10.0, 22.0 * scale)
		for m in _mines:
			var t := clampf((_age - float(m.delay)) / maxf(0.15, _dur - float(m.delay)), 0.0, 1.0)
			if t <= 0.0:
				continue
			var wp: Vector2 = global_position + (m.dst as Vector2) * t
			var lift_3d := float(m.h0) * (1.0 - t * t) / maxf(0.01, float(stage.world_px_per_3d))
			var p3: Vector3 = stage.world_2d_to_3d(wp, true, lift_3d)
			if stage._camera_3d != null and stage._camera_3d.is_position_behind(p3):
				continue
			var sp: Vector2 = stage.world_3d_to_screen(p3)
			if tex != null:
				canvas.draw_texture_rect(tex, Rect2(sp - Vector2(sz, sz) * 0.5, Vector2(sz, sz)), false)
			else:
				canvas.draw_circle(sp, maxf(2.5, 4.0 * scale), Color(0.45, 0.90, 1.0, 0.92))


# ================================================================== 6. 原版贴地瞄准/裂地贴花节点 (TargetingDecal* / FXTiberium_Blast_Cracks)
class GroundDecalNode:
	extends Node2D
	var decal_name := ""
	var _tex: Texture2D = null
	var _radius := 120.0
	var _dur := 2.4
	var _fade_in := 0.35
	var _fade_out := 0.55
	var _peak_alpha := 0.72
	var _tint := Color.WHITE
	var _additive := false
	var _rot := 0.0
	var _rot_speed := 0.0
	var _age := 0.0

	func setup(world_pos: Vector2, p_decal_name: String, radius: float, duration: float, peak_alpha := 0.72, tint := Color.WHITE, additive := false, fade_in := 0.35, fade_out := 0.55, rot_speed := 0.0) -> bool:
		decal_name = p_decal_name
		_tex = Cnc4PowerFx3D.decal_texture(p_decal_name)
		if _tex == null:
			_tex = Cnc4GdiFx._tex(p_decal_name)
		position = world_pos
		_radius = maxf(24.0, radius)
		_dur = maxf(0.25, duration)
		_peak_alpha = peak_alpha
		_tint = tint
		_additive = additive
		_fade_in = maxf(0.05, fade_in)
		_fade_out = maxf(0.05, fade_out)
		_rot_speed = rot_speed
		if additive:
			material = Cnc4GdiFx._add_material(Color.WHITE, 1.35)
		return _tex != null

	func current_alpha() -> float:
		var a := _peak_alpha
		if _age < _fade_in:
			a *= clampf(_age / _fade_in, 0.0, 1.0)
		elif _age > _dur - _fade_out:
			a *= clampf((_dur - _age) / _fade_out, 0.0, 1.0)
		return clampf(a, 0.0, 1.0)

	func _process(delta: float) -> void:
		if get_tree().paused:
			return
		var nd := BattleClock.native_visual_delta(delta)
		_age += nd
		_rot += _rot_speed * nd
		if _age >= _dur:
			queue_free()
			return
		queue_redraw()

	func _draw() -> void:
		if _tex == null:
			return
		var a := current_alpha()
		if a <= 0.004:
			return
		Iso.begin(self)
		var r := _radius
		var corners := [Vector2(-r, -r), Vector2(r, -r), Vector2(r, r), Vector2(-r, r)]
		var pts := PackedVector2Array()
		for c: Vector2 in corners:
			pts.append(Iso.dir(c.rotated(_rot)))
		var uvs := PackedVector2Array([Vector2(0.0, 0.0), Vector2(1.0, 0.0), Vector2(1.0, 1.0), Vector2(0.0, 1.0)])
		var col := Color(_tint.r, _tint.g, _tint.b, _tint.a * a)
		draw_polygon(pts, PackedColorArray([col, col, col, col]), uvs, _tex)

	func draw_projected_3d(stage, canvas: Control, feedback) -> void:
		if _tex == null:
			return
		var a := current_alpha()
		if a <= 0.004:
			return
		Cnc4PowerFx3D.draw_3d_ground_decal(stage, canvas, feedback, global_position, _radius, _tex, Color(_tint.r, _tint.g, _tint.b, _tint.a * a), _rot, _additive)


## 通用 3D 舞台贴地贴花网格投影（4x4 细分紧密贴合地形高度，支持 TargetingDecal* & FXTiberium_Blast_Cracks）
static func draw_3d_ground_decal(stage, canvas: Control, feedback, center: Vector2, radius: float, tex: Texture2D, col: Color, rot := 0.0, additive := false) -> void:
	if tex == null or stage == null or stage._camera_3d == null or radius <= 1.0 or col.a <= 0.004:
		return
	var cam: Camera3D = stage._camera_3d
	var vp_rect: Rect2 = stage._vp_container.get_global_rect()
	var vp_size: Vector2i = stage._viewport.size
	var has_scale := vp_size.x > 0 and vp_size.y > 0
	var vp_scale := vp_rect.size / Vector2(vp_size) if has_scale else Vector2.ONE
	var vp_pos := vp_rect.position if has_scale else Vector2.ZERO
	var water_y: float = float(stage.water_y_3d)
	var item: RID = feedback._glow_layer(canvas, Cnc4GdiFx._add_material(Color.WHITE, 1.30)) if (additive and feedback != null and feedback.has_method("_glow_layer")) else canvas.get_canvas_item()
	const DIV := 4
	var grid_sp := PackedVector2Array()
	var grid_ok: Array[bool] = []
	grid_sp.resize((DIV + 1) * (DIV + 1))
	grid_ok.resize((DIV + 1) * (DIV + 1))
	for gy in DIV + 1:
		var v := float(gy) / float(DIV)
		var ly := lerpf(-radius, radius, v)
		for gx in DIV + 1:
			var u := float(gx) / float(DIV)
			var lx := lerpf(-radius, radius, u)
			var wp := center + Vector2(lx, ly).rotated(rot)
			var xz: Vector2 = stage.world_2d_to_3d_xz(wp)
			var y3 := maxf(float(stage.get_height_at(xz.x, xz.y)), water_y) + 0.14
			var p3 := Vector3(xz.x, y3, xz.y)
			var idx := gy * (DIV + 1) + gx
			if cam.is_position_behind(p3):
				grid_ok[idx] = false
			else:
				var vp_p := cam.unproject_position(p3)
				grid_sp[idx] = vp_pos + vp_p * vp_scale if has_scale else vp_p
				grid_ok[idx] = true
	GroundProjection.draw_grid(item, grid_sp, grid_ok, DIV, col, tex)
