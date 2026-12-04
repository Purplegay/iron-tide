class_name Ra3ProtocolNativeFx
extends RefCounted

const GroundProjection = preload("res://scripts/world/ground_projection.gd")
## RA3 苏联指挥官机密协议（Top Secret Protocols）起义时刻原版 3D 模型、骨骼动画、
## _COL 物理残骸、FXList/ParticleSystem 粒子库与瞄准/毒液贴地贴花核心管线。
## 资产来源：tools/ra3_mirage/import_soviet_protocol_fx.py（直提自 Steam RA3 Uprising 1.1）。
##
## 双路渲染职责：
## - RA3 3D 地图：sync_stage_3d() 将全部原版 3D 模型直接挂载到 Ra3World3DStage._root_3d，
##   接入真实透视相机、景深遮挡与地图光照；贴地加性贴花与骨骼闪电链由 Ra3StageFx.draw_protocols() 投射。
## - RA2 2D 等距地图：Ra3ProtocolFx 复用本模块的模型/动画/材质/粒子/贴花接口，通过离屏
##   SubViewport(MSAA_4X, transparent_bg=true) 渲染同源 3D 模型并绘制等距贴花与闪电链。

const ROOT_FX := "res://assets/ra3/soviet/protocol_fx/"
const SUPPORT_BASE := "res://assets/ra3/t1_soviet/support/"
const DECAL_DIR := ROOT_FX + "decals/"
const COLLAPSE_DIR := ROOT_FX + "collapse/"

const TankFX := preload("res://scripts/units/ra3_tank_fx.gd")
const SupportModels := preload("res://scripts/world/ra3_support_models.gd")
const NativeAssets := preload("res://scripts/render/native_assets.gd")
const Surface := preload("res://scripts/render/ra3_surface.gd")
const SovietProtocols := preload("res://scripts/rules/ra3_soviet_protocols.gd")

const SLOT_DECALS := {
	"kickbacks": "Target_Soviet_CashBounty",
	"irradiate": "Target_Soviet_Irradiate",
	"orbital": "Target_Soviet_OrbitalDump3",
	"desolator": "Target_Soviet_DesolatorAirstrike3",
	"magsat": "Target_Soviet_MagneticSatellite3",
	"singularity": "Target_Soviet_MagneticSingularity",
}

static var _bank: Dictionary = {}
static var _tex_cache: Dictionary = {}
static var _decal_cache: Dictionary = {}
static var _rig_cache: Dictionary = {}        # key -> {skin, clips, meshes, folder}
static var _glow_shader: Shader = null
static var _core_shader: Shader = null
static var _distort_shader: Shader = null
static var _additive_2d_mat: CanvasItemMaterial = null
static var _singularity_arm_bones: Dictionary = {} # key -> Array[Vector3] (in 3D stage coords or local SAGE coords)

# ================================================================== 数据与贴图缓存

static func bank() -> Dictionary:
	if _bank.is_empty():
		var path := ROOT_FX + "source.json"
		if FileAccess.file_exists(path):
			var parsed = JSON.parse_string(FileAccess.get_file_as_string(path))
			if parsed is Dictionary:
				_bank = parsed
	return _bank

static func fx_tex(name: String) -> Texture2D:
	if name.is_empty(): return null
	if _tex_cache.has(name): return _tex_cache[name]
	var fn := name if name.ends_with(".png") else (name + ".png")
	var full := ROOT_FX + fn
	var t: Texture2D = load(full) if ResourceLoader.exists(full) else null
	_tex_cache[name] = t
	return t

static func decal_texture(name: String) -> Texture2D:
	if name.is_empty(): return null
	if _decal_cache.has(name): return _decal_cache[name]
	var full := DECAL_DIR + name + ".png"
	var t: Texture2D = load(full) if ResourceLoader.exists(full) else null
	_decal_cache[name] = t
	return t

static func slot_decal(slot: String) -> Texture2D:
	return decal_texture(str(SLOT_DECALS.get(slot, "")))

static func additive_2d_material() -> CanvasItemMaterial:
	if _additive_2d_mat == null:
		_additive_2d_mat = CanvasItemMaterial.new()
		_additive_2d_mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	return _additive_2d_mat

# ================================================================== 原版 FXList / ParticleSystem 发射

static func spawn_fx_list(world, point: Vector2, fx_id: String, heading := 0.0, world_pos_3d := Vector3.INF) -> void:
	if DisplayServer.get_name() == "headless" or not is_instance_valid(world): return
	var b := bank()
	if b.is_empty() or not b.get("effects", {}).has(fx_id): return
	TankFX.event_from(world, point, fx_id, b, ROOT_FX, heading, null, "", false, false, Vector3.INF, world_pos_3d)

static func spawn_particles(world, point: Vector2, ps_ids: Array, heading := 0.0, single_burst := true, world_pos_3d := Vector3.INF) -> void:
	if DisplayServer.get_name() == "headless" or not is_instance_valid(world) or ps_ids.is_empty(): return
	var b := bank()
	if b.is_empty(): return
	var entries: Array = []
	var particles: Dictionary = b.get("particles", {})
	for pid in ps_ids:
		var key := str(pid)
		if particles.has(key):
			entries.append({"tag": "ParticleSystem", "attrs": {"Particle": key, "OrientToObject": "true"}})
	if entries.is_empty(): return
	TankFX.emit_entries_from(world, point, entries, b, ROOT_FX, heading, single_burst, null, "", false, false, Vector3.INF, world_pos_3d)

static func spawn_satellite_wreck(world, rank: int, point: Vector2, heading := 0.0, vel := Vector2.ZERO) -> void:
	if DisplayServer.get_name() == "headless" or not is_instance_valid(world): return
	var stem := "SUSATELITEC" if rank >= 3 else ("SUSATELITEB" if rank == 2 else "SUSATELITEA")
	var folder := COLLAPSE_DIR + stem + "/"
	Ra3Wreck.spawn_custom_collapse(world, folder, "proto_" + stem, point, heading, vel)

# ================================================================== 3D 发光/扭曲/核心球着色器

static func _get_glow_shader() -> Shader:
	if _glow_shader != null: return _glow_shader
	var sh := Shader.new()
	sh.code = """
shader_type spatial;
render_mode unshaded, cull_disabled, blend_add, depth_draw_never;
uniform sampler2D albedo_tex : source_color, filter_linear_mipmap;
uniform vec4 tint : source_color = vec4(1.0);
uniform float boost = 1.65;
uniform float use_alpha = 0.0;
uniform float scroll_v = 0.0;
void fragment() {
	vec2 uv = UV + vec2(0.0, scroll_v);
	vec4 c = texture(albedo_tex, uv);
	float luma = max(c.r, max(c.g, c.b));
	float mask = use_alpha > 0.5 ? c.a : smoothstep(0.04, 0.22, luma) * c.a;
	if (mask < 0.015) {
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

static func _get_core_shader() -> Shader:
	if _core_shader != null: return _core_shader
	var sh := Shader.new()
	sh.code = """
shader_type spatial;
render_mode unshaded, cull_disabled, blend_add, depth_draw_never;
uniform sampler2D lightning_tex : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;
uniform vec4 tint : source_color = vec4(0.62, 0.72, 1.0, 1.0);
uniform float boost = 2.2;
void fragment() {
	vec2 n = texture(noise_tex, UV * 1.8 + vec2(TIME * 0.28, -TIME * 0.22)).rg * 2.0 - 1.0;
	vec4 c1 = texture(lightning_tex, UV * 1.4 + vec2(TIME * 0.55, TIME * 0.35) + n * 0.08);
	vec4 c2 = texture(lightning_tex, UV * 2.1 + vec2(-TIME * 0.42, TIME * 0.61) - n * 0.06);
	vec3 col = max(c1.rgb, c2.rgb * 0.85);
	float luma = max(col.r, max(col.g, col.b));
	float fresnel = pow(1.0 - clamp(abs(dot(NORMAL, VIEW)), 0.0, 1.0), 1.45);
	float mask = clamp(smoothstep(0.06, 0.28, luma) + fresnel * 0.55, 0.0, 1.0);
	if (mask < 0.02) {
		discard;
	}
	vec3 glow = mix(tint.rgb, vec3(0.92, 0.96, 1.0), clamp(luma * 0.85, 0.0, 1.0));
	vec3 energy = glow * (mask * boost * tint.a);
	float a = clamp(max(energy.r, max(energy.g, energy.b)), 0.0, 1.0);
	ALBEDO = energy / max(a, 0.0001);
	ALPHA = a;
}
"""
	_core_shader = sh
	return sh

static func _get_distort_shader() -> Shader:
	if _distort_shader != null: return _distort_shader
	var sh := Shader.new()
	sh.code = """
shader_type spatial;
render_mode unshaded, cull_disabled, blend_add, depth_draw_never;
uniform sampler2D distort_tex : source_color, filter_linear_mipmap;
uniform vec4 tint : source_color = vec4(0.42, 0.88, 1.0, 0.55);
void fragment() {
	vec4 c = texture(distort_tex, UV);
	float edge = length(c.rg * 2.0 - 1.0) * c.a;
	float mask = clamp(edge * 0.9 + c.a * 0.35, 0.0, 1.0);
	if (mask < 0.02) {
		discard;
	}
	vec3 energy = tint.rgb * (1.25 * mask * tint.a);
	float a = clamp(max(energy.r, max(energy.g, energy.b)), 0.0, 1.0);
	ALBEDO = energy / max(a, 0.0001);
	ALPHA = a;
}
"""
	_distort_shader = sh
	return sh

# ================================================================== 原版 3D 模型加载与挂载

static func _resolve_model_folder(model_id: String) -> String:
	if model_id in ["SUSUPPORTBOMBER", "SUSUPPORTBOMBERBOMB"]:
		return SUPPORT_BASE + model_id + "/"
	var p := ROOT_FX + model_id + "/"
	if AssetIO.has_json(p + "skin.json"):
		return p
	# 支持轨道库吸上去的真实单位模型（苏联 T1/Tech/Expansion）
	var udata: Dictionary = GameData.get_unit(model_id)
	var mpath := str(udata.get("cnc4_model", ""))
	if not mpath.is_empty() and AssetIO.has_json(mpath + "skin.json"):
		return mpath
	var sov := "res://assets/ra3/soviet/" + model_id + "/"
	if AssetIO.has_json(sov + "skin.json"):
		return sov
	var t1 := "res://assets/ra3/t1_soviet/" + model_id + "/"
	if AssetIO.has_json(t1 + "skin.json"):
		return t1
	return ""

static func load_model_pack(model_id: String) -> Dictionary:
	if _rig_cache.has(model_id):
		return _rig_cache[model_id]
	var folder := _resolve_model_folder(model_id)
	if folder.is_empty():
		_rig_cache[model_id] = {}
		return {}
	var skin_doc: Dictionary = AssetIO.load_json(folder + "skin.json", {})
	var anim_doc: Dictionary = AssetIO.load_json(folder + "animations.json", {}) if AssetIO.has_json(folder + "animations.json") else {}
	var meshes: Array = []
	for part: Dictionary in skin_doc.get("meshes", []):
		var has_bones := part.has("bones") and part.has("weights") and not (part.bones as Array).is_empty()
		var st := SurfaceTool.new()
		if has_bones:
			st.set_skin_weight_count(SurfaceTool.SKIN_4_WEIGHTS)
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		var vsrc: Array = part.vertices
		var nsrc: Array = part.normals
		var uvsrc: Array = part.uv
		var bsrc: Array = part.get("bones", [])
		var wsrc: Array = part.get("weights", [])
		for i in range(0, vsrc.size(), 3):
			var vi := i / 3
			var j := vi * 2
			if has_bones:
				var k := vi * 4
				st.set_bones(PackedInt32Array([int(bsrc[k]), int(bsrc[k + 1]), int(bsrc[k + 2]), int(bsrc[k + 3])]))
				st.set_weights(PackedFloat32Array([float(wsrc[k]), float(wsrc[k + 1]), float(wsrc[k + 2]), float(wsrc[k + 3])]))
			st.set_uv(Vector2(float(uvsrc[j]), float(uvsrc[j + 1])))
			st.set_normal(Vector3(float(nsrc[i]), float(nsrc[i + 1]), float(nsrc[i + 2])).normalized())
			st.add_vertex(Vector3(float(vsrc[i]), float(vsrc[i + 1]), float(vsrc[i + 2])))
		var isrc: Array = part.indices
		for i in range(0, isrc.size(), 3):
			st.add_index(int(isrc[i]))
			st.add_index(int(isrc[i + 2]))
			st.add_index(int(isrc[i + 1]))
		st.generate_tangents()
		meshes.append({"mesh": st.commit(), "part": part})
	var pack := {"folder": folder, "skin": skin_doc, "clips": anim_doc, "meshes": meshes}
	_rig_cache[model_id] = pack
	return pack

static func _make_material(model_id: String, part: Dictionary, folder: String, stage, tint: Color) -> Material:
	var mat_map: Dictionary = part.get("material", {})
	var sh_name := str(part.get("native_material", {}).get("shader", "")).to_lower()
	if model_id == "FXTESLASINGULARITYCORE":
		var sm := ShaderMaterial.new()
		sm.shader = _get_core_shader()
		var t0 := load(folder + str(mat_map.get("Texture_0", "FXLightningMecha.png")))
		var t1 := load(folder + str(mat_map.get("Texture_1", "FXFracTileNRM.png")))
		if t0 != null: sm.set_shader_parameter("lightning_tex", t0)
		if t1 != null: sm.set_shader_parameter("noise_tex", t1)
		sm.set_shader_parameter("tint", Color(0.55, 0.72, 1.0, 1.0))
		sm.set_shader_parameter("boost", 2.35)
		return sm
	if model_id == "FXMAGNETICSATELLITEDISTORT" or sh_name == "distortingobject.fx":
		var dm := ShaderMaterial.new()
		dm.shader = _get_distort_shader()
		var tn := load(folder + str(mat_map.get("NormalMap", "FXMagneticSatelliteDistort.png")))
		if tn != null: dm.set_shader_parameter("distort_tex", tn)
		dm.set_shader_parameter("tint", Color(0.38, 0.88, 1.0, 0.52))
		return dm
	if model_id == "FXPRODUCTIONKICKBACK":
		var km := ShaderMaterial.new()
		km.shader = _get_glow_shader()
		var tk := load(folder + str(mat_map.get("Texture_0", "FXProductionKickback.png")))
		if tk != null: km.set_shader_parameter("albedo_tex", tk)
		km.set_shader_parameter("tint", Color(1.0, 0.92, 0.42, 0.98))
		km.set_shader_parameter("boost", 1.55)
		km.set_shader_parameter("use_alpha", 1.0)
		return km
	if model_id == "SUTOXICCORROSIONSATELLITE":
		var tm := ShaderMaterial.new()
		tm.shader = _get_glow_shader()
		var tt := load(folder + str(mat_map.get("Texture_0", "SUToxicCorrosion.png")))
		if tt != null: tm.set_shader_parameter("albedo_tex", tt)
		tm.set_shader_parameter("tint", Color(0.58, 1.0, 0.28, 0.98))
		tm.set_shader_parameter("boost", 2.15)
		tm.set_shader_parameter("use_alpha", 1.0)
		return tm
	if model_id == "FXMAGNETICSATELLITE":
		var mm := ShaderMaterial.new()
		mm.shader = _get_glow_shader()
		var mt := load(folder + str(mat_map.get("Texture_0", "FXIronCurtain.png")))
		if mt != null: mm.set_shader_parameter("albedo_tex", mt)
		mm.set_shader_parameter("tint", Color(0.35, 0.88, 1.0, 0.86))
		mm.set_shader_parameter("boost", 2.1)
		mm.set_shader_parameter("use_alpha", 0.0)
		return mm
	if model_id == "FXMAGNETICSATELLITECURSOR":
		var cm := ShaderMaterial.new()
		cm.shader = _get_glow_shader()
		var ct := load(folder + str(mat_map.get("Texture_0", "FXRefinery_Hint.png")))
		if ct != null: cm.set_shader_parameter("albedo_tex", ct)
		cm.set_shader_parameter("tint", Color(0.32, 0.92, 1.0, 0.92))
		cm.set_shader_parameter("boost", 1.75)
		cm.set_shader_parameter("use_alpha", 0.0)
		return cm
	if mat_map.has("DiffuseTexture"):
		var sm := ShaderMaterial.new()
		Surface.setup_ra3_surface(sm, part, folder, tint)
		if stage != null and stage.has_method("_bind_object_lighting"):
			stage._bind_object_lighting(sm, 1.0)
		return sm
	if mat_map.has("Texture_0"):
		var t0_name := str(mat_map.Texture_0)
		if t0_name.to_upper().begins_with("FX"):
			var gm := ShaderMaterial.new()
			gm.shader = _get_glow_shader()
			var gt := load(folder + t0_name)
			if gt != null: gm.set_shader_parameter("albedo_tex", gt)
			gm.set_shader_parameter("tint", Color.WHITE)
			gm.set_shader_parameter("boost", 1.55)
			return gm
		var std := StandardMaterial3D.new()
		std.albedo_texture = load(folder + t0_name)
		std.cull_mode = BaseMaterial3D.CULL_DISABLED
		return std
	var fallback := StandardMaterial3D.new()
	fallback.albedo_color = tint
	return fallback

static func mount_model(root: Node3D, model_id: String, scale_factor: float, stage, tint := Color(0.88, 0.22, 0.18)) -> bool:
	if model_id in ["SUSUPPORTBOMBER", "SUSUPPORTBOMBERBOMB"]:
		SupportModels.mount(root, model_id, scale_factor, stage, tint)
		return true
	var pack := load_model_pack(model_id)
	if pack.is_empty():
		return false
	var skin_doc: Dictionary = pack.skin
	var clips: Dictionary = pack.clips
	var folder: String = pack.folder
	var use_rig := not clips.is_empty() and (skin_doc.get("bones", []) as Array).size() > 1
	var rig: Ra3BoneAnimation = null
	if use_rig:
		rig = Ra3BoneAnimation.new()
		rig.build(root, skin_doc)
		rig.skeleton.scale = Vector3.ONE * scale_factor
		root.set_meta(&"proto_rig", rig)
		root.set_meta(&"proto_clips", clips)
		root.set_meta(&"proto_model_id", model_id)
	for entry: Dictionary in pack.meshes:
		var part: Dictionary = entry.part
		var mi := MeshInstance3D.new()
		mi.mesh = entry.mesh
		mi.material_override = _make_material(model_id, part, folder, stage, tint)
		if model_id == "FXTESLASINGULARITY_SKN":
			# 奇点触手臂的几何底座 CYLINDER01 在原版位于地下，可见主体为 FX_BONE01..06 串联的闪电链
			mi.visible = false
		if rig != null:
			mi.scale = Vector3.ONE
			rig.skeleton.add_child(mi)
			mi.skeleton = NodePath("..")
			mi.skin = rig.skin
		else:
			mi.scale = Vector3.ONE * scale_factor
			root.add_child(mi)
	return true

static func sample_model_anim(root: Node3D, clip_key: String, seconds: float, loop := true) -> void:
	if not root.has_meta(&"proto_rig"):
		return
	var rig: Ra3BoneAnimation = root.get_meta(&"proto_rig")
	var clips: Dictionary = root.get_meta(&"proto_clips")
	if clips.is_empty(): return
	var clip: Dictionary = clips.get(clip_key, {})
	if clip.is_empty():
		clip = clips.values()[0]
	var fps := maxf(1.0, float(clip.get("fps", 30.0)))
	var total := maxf(1.0 / fps, float(maxi(1, int(clip.get("frames", 1)) - 1)) / fps)
	var t := fposmod(seconds, total) if loop else clampf(seconds, 0.0, total)
	rig.sample_channels(clip, t)

## 计算磁力奇点单条触手臂（FXTESLASINGULARITY_SKN）的 6 根骨骼局部偏移（SAGE 坐标 -> Godot 3D）。
static func sample_singularity_arm_points(clip_key: String, active_frac: float, scale_len: float) -> Array[Vector3]:
	var pack := load_model_pack("FXTESLASINGULARITY_SKN")
	if pack.is_empty(): return []
	var clips: Dictionary = pack.clips
	var clip: Dictionary = clips.get(clip_key, clips.values()[0] if not clips.is_empty() else {})
	var bones: Array = pack.skin.get("bones", [])
	if clip.is_empty() or bones.size() < 7: return []
	var frame_f := clampf(active_frac * float(maxi(1, int(clip.frames) - 1)), 0.0, float(maxi(0, int(clip.frames) - 1)))
	var a := int(frame_f)
	var b := mini(a + 1, int(clip.frames) - 1)
	var u := frame_f - float(a)
	var locals: Array[Transform3D] = []
	locals.resize(bones.size())
	for i in bones.size():
		var bd: Dictionary = bones[i]
		locals[i] = Transform3D(Basis(Ra3BoneAnimation.quaternion(bd.rotation)), Ra3BoneAnimation.vector(bd.position))
	for ch: Dictionary in clip.get("channels", []):
		var bi := int(ch.bone)
		if bi < 0 or bi >= locals.size(): continue
		var vf: Array = ch.frames
		if a >= vf.size() or b >= vf.size(): continue
		match str(ch.type):
			"XTranslation": locals[bi].origin.x += lerpf(float(vf[a]), float(vf[b]), u)
			"YTranslation": locals[bi].origin.z -= lerpf(float(vf[a]), float(vf[b]), u)
			"ZTranslation": locals[bi].origin.y += lerpf(float(vf[a]), float(vf[b]), u)
			"Orientation":
				var qa := Ra3BoneAnimation.quaternion(vf[a])
				var qb := Ra3BoneAnimation.quaternion(vf[b])
				var q := qa.slerp(qb, u)
				locals[bi].basis = Basis(Quaternion(q.x, q.z, -q.y, q.w).normalized())
	var globals: Array[Transform3D] = []
	globals.resize(bones.size())
	for i in bones.size():
		var pi := int(bones[i].parent)
		globals[i] = globals[pi] * locals[i] if pi >= 0 and pi < i else locals[i]
	var pts: Array[Vector3] = []
	for i in range(1, mini(7, globals.size())):
		pts.append(globals[i].origin * scale_len)
	return pts

# ================================================================== 共享运动学（2D 与 3D 同源）

## 按原版 OCL_SpecialPower_DesolatorBomb_Level* ParabolicCurve 计算轰炸机俯冲与侧倾拉升姿态。
## t_rel = age - delay（0.0 时位于目标正上方投弹点，-2.0..0.0 进场俯冲，0.0..2.2 拉升侧倾飞离）。
static func bomber_pose(target: Vector2, t_rel: float, dir: Vector2, leave_roll_deg := 50.0) -> Dictionary:
	var n_dir := dir.normalized() if dir.length_squared() > 0.001 else Vector2(0.866, 0.5)
	var ratio := t_rel / (2.0 if t_rel < 0.0 else 2.2)
	# CruiseHeight=500, AttackHeight=100（SAGE 单位）
	var height := 100.0 + 360.0 * ratio * ratio
	var slope := 720.0 * ratio / (520.0 if t_rel < 0.0 else 640.0)
	var roll := deg_to_rad(leave_roll_deg) * clampf(t_rel / 1.4, 0.0, 1.0) if t_rel > 0.0 else 0.0
	var speed_px := 460.0
	return {
		"pos": target + n_dir * (t_rel * speed_px),
		"height": height,
		"pitch": atan(slope),
		"roll": roll,
		"dir": n_dir,
	}

## 原版 SovietDesolatorBombProjectile（Lifetime=0.45s，从轰炸机投弹点抛落至地面目标）。
static func desolator_bomb_pose(target: Vector2, t_rel: float, dir: Vector2) -> Dictionary:
	var drop := clampf((t_rel + 0.45) / 0.45, 0.0, 1.0)
	var release := bomber_pose(target, -0.45, dir, 0.0)
	var pos: Vector2 = (release.pos as Vector2).lerp(target, drop)
	var height: float = float(release.height) * (1.0 - drop * drop)
	return {
		"pos": pos,
		"height": maxf(0.0, height),
		"pitch": -0.85 * drop - 0.35,
		"dir": dir.normalized(),
	}

## 原版 OrbitalRefuseSatteliteDebris / OrbitalRefuseRandomDebris / OrbitalRefuseMeteor 轨迹采样。
static func orbital_body_pose(body: Dictionary, age: float) -> Dictionary:
	var t0 := float(body.get("start_age", 0.0))
	var t1 := float(body.get("impact_age", 1.0))
	var dur := maxf(0.1, t1 - t0)
	var frac := clampf((age - t0) / dur, 0.0, 1.0)
	var from_p: Vector2 = body.get("from_pos", Vector2.ZERO)
	var to_p: Vector2 = body.get("target_pos", Vector2.ZERO)
	var h0 := float(body.get("start_h", 520.0))
	# 高重力俯冲加速（原版 GravityMultiplier=100/60）
	var pos := from_p.lerp(to_p, frac)
	var h := h0 * (1.0 - frac * (0.45 + 0.55 * frac))
	var dir := from_p.direction_to(to_p) if from_p.distance_squared_to(to_p) > 1.0 else Vector2(0.25, 0.96)
	return {
		"frac": frac,
		"pos": pos,
		"height": maxf(0.0, h),
		"dir": dir,
		"elapsed": maxf(0.0, age - t0),
	}

# ================================================================== 贴地加性贴花（2D 等距 & 3D 舞台）

static func draw_2d_ground_decal(glow_item: RID, center: Vector2, radius: float, tex: Texture2D, tint := Color.WHITE, angle := 0.0) -> void:
	if tex == null or not glow_item.is_valid() or radius <= 1.0:
		return
	var corners := [Vector2(-radius, -radius), Vector2(radius, -radius), Vector2(radius, radius), Vector2(-radius, radius)]
	var pts := PackedVector2Array()
	for c: Vector2 in corners:
		pts.append(Iso.dir(center + (c.rotated(angle) if angle != 0.0 else c)))
	var uvs := PackedVector2Array([Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)])
	var cols := PackedColorArray([tint, tint, tint, tint])
	RenderingServer.canvas_item_add_polygon(glow_item, pts, cols, uvs, tex.get_rid())

static func draw_2d_additive_overlay(parent: CanvasItem, center: Vector2, radius: float, tex: Texture2D, tint := Color.WHITE) -> void:
	if not is_instance_valid(parent): return
	var item: RID = parent.get_meta(&"ra3_proto_aim_rid", RID())
	if not item.is_valid():
		item = RenderingServer.canvas_item_create()
		RenderingServer.canvas_item_set_parent(item, parent.get_canvas_item())
		RenderingServer.canvas_item_set_material(item, additive_2d_material().get_rid())
		parent.set_meta(&"ra3_proto_aim_rid", item)
	RenderingServer.canvas_item_clear(item)
	if tex != null and radius > 1.0:
		draw_2d_ground_decal(item, center, radius, tex, tint, 0.0)

static func clear_2d_additive_overlay(parent: CanvasItem) -> void:
	if not is_instance_valid(parent): return
	var item: RID = parent.get_meta(&"ra3_proto_aim_rid", RID())
	if item.is_valid():
		RenderingServer.canvas_item_clear(item)

static func draw_3d_ground_decal(stage, canvas: Control, fb, center: Vector2, radius: float, tex: Texture2D, tint := Color.WHITE, angle := 0.0) -> bool:
	if tex == null or stage == null or radius <= 1.0:
		return false
	if fb != null and fb.has_method("draw_protocol_decal"):
		fb.draw_protocol_decal(stage, canvas, center, radius, tex, tint, angle)
		return true
	if canvas == null or fb == null or not fb.has_method("_glow_layer") or stage._camera_3d == null:
		return false
	var cam: Camera3D = stage._camera_3d
	var vp_rect: Rect2 = stage._vp_container.get_global_rect()
	var vp_size: Vector2i = stage._viewport.size
	if vp_size.x <= 0 or vp_size.y <= 0:
		return false
	var vp_scale := vp_rect.size / Vector2(vp_size)
	var vp_pos := vp_rect.position
	var water_y: float = float(stage.water_y_3d)
	var divs := 4
	var grid_pts := PackedVector2Array()
	var grid_ok: Array[bool] = []
	grid_pts.resize((divs + 1) * (divs + 1))
	grid_ok.resize((divs + 1) * (divs + 1))
	for gy in divs + 1:
		var v := float(gy) / float(divs)
		var ly := lerpf(-radius, radius, v)
		for gx in divs + 1:
			var u := float(gx) / float(divs)
			var lx := lerpf(-radius, radius, u)
			var off := Vector2(lx, ly)
			if angle != 0.0:
				off = off.rotated(angle)
			var xz: Vector2 = stage.world_2d_to_3d_xz(center + off)
			var h := maxf(float(stage.get_height_at(xz.x, xz.y)), water_y) + 0.18
			var p3 := Vector3(xz.x, h, xz.y)
			var idx := gy * (divs + 1) + gx
			if cam.is_position_behind(p3):
				grid_ok[idx] = false
				grid_pts[idx] = Vector2.ZERO
			else:
				grid_ok[idx] = true
				grid_pts[idx] = vp_pos + cam.unproject_position(p3) * vp_scale
	var item: RID = fb._glow_layer(canvas, additive_2d_material())
	return GroundProjection.draw_grid(item, grid_pts, grid_ok, divs, tint, tex)

# ================================================================== 原版闪电带绘制（FXLightningMJ01）

static func draw_lightning_chain(glow_item: RID, pts: PackedVector2Array, width: float, tint: Color, scroll := 0.0) -> void:
	if pts.size() < 2 or not glow_item.is_valid():
		return
	var ltex := fx_tex("FXLightningMJ01")
	if ltex == null:
		return
	var trid := ltex.get_rid()
	var cols := PackedColorArray([tint, tint, tint, tint])
	var n_seg := pts.size() - 1
	for i in n_seg:
		var a := pts[i]
		var b := pts[i + 1]
		var span := b - a
		if span.length_squared() < 1.0:
			continue
		var nrm := span.normalized().orthogonal() * (width * 0.5)
		var v0 := fposmod(float(i) / float(n_seg) + scroll, 1.0)
		var v1 := v0 + 1.0 / float(n_seg)
		var qpts := PackedVector2Array([a - nrm, a + nrm, b + nrm, b - nrm])
		var quvs := PackedVector2Array([Vector2(0, v0), Vector2(1, v0), Vector2(1, v1), Vector2(0, v1)])
		RenderingServer.canvas_item_add_polygon(glow_item, qpts, cols, quvs, trid)

# ================================================================== RA3 3D 舞台真 3D 协议模型同步

static func _side_tint(world, side: String) -> Color:
	if is_instance_valid(world) and world.has_method("side_color"):
		return world.side_color(side)
	return Color(0.88, 0.22, 0.18) if side == "ally" else Color(0.28, 0.56, 0.96)

static func _ensure_3d_node(stage, nodes: Dictionary, alive: Dictionary, key: String, model_id: String, sc: float, tint: Color) -> Node3D:
	alive[key] = true
	if nodes.has(key):
		var rec: Dictionary = nodes[key]
		if str(rec.get("proto_model", "")) == model_id and is_instance_valid(rec.get("root")):
			return rec.root
		if is_instance_valid(rec.get("root")):
			rec.root.queue_free()
		nodes.erase(key)
	var body := Node3D.new()
	body.name = "Proto3D_" + key.validate_node_name()
	stage._root_3d.add_child(body)
	if not mount_model(body, model_id, sc, stage, tint):
		body.queue_free()
		return null
	nodes[key] = {"root": body, "proto_model": model_id}
	return body

static func sync_stage_3d(stage, nodes: Dictionary, alive: Dictionary) -> void:
	var world = stage.battle
	if not is_instance_valid(world) or not world.is_inside_tree():
		return
	var sc := 1.5 / maxf(0.01, float(stage.world_px_per_3d))
	var clock: float = float(stage.protocol_fx_clock)
	var events: Array = world.allied_state.get(SovietProtocols.EVENTS_KEY, [])
	for idx in events.size():
		var ev: Dictionary = events[idx]
		if not SovietProtocols.event_visible_to_ally(world, ev):
			continue
		var kind := str(ev.get("kind", ""))
		var uid := str(ev.get("uid", idx))
		var side := str(ev.get("side", "ally"))
		var tint := _side_tint(world, side)
		var pt: Vector2 = ev.get("pos", Vector2.ZERO)
		match kind:
			"orbital_strike":
				var age := float(ev.age)
				var delay := float(ev.get("delay", 3.0))
				# 预警信号弹 3D 模型 GPFLAREGEO
				if age < delay:
					var fkey := "proto_flare_%s" % uid
					var flare := _ensure_3d_node(stage, nodes, alive, fkey, "GPFLAREGEO", sc * 2.2, tint)
					if flare != null:
						flare.position = stage.world_2d_to_3d(pt, true, 0.2)
				# 全部空中下坠的卫星、空间站、被吸载具真 3D 模型
				for b_i in (ev.get("falling_bodies", []) as Array).size():
					var fb_body: Dictionary = ev.falling_bodies[b_i]
					if bool(fb_body.get("hit", false)): continue
					var t0 := float(fb_body.get("start_age", 0.0))
					var t1 := float(fb_body.get("impact_age", 1.0))
					if age < t0 or age > t1 + 0.05: continue
					var bkind := str(fb_body.get("kind", ""))
					if bkind == "meteor": continue # 流星由粒子火球与拖尾表现
					var mid := "SUSATELITEA"
					var msc := sc
					if bkind == "sat2": mid = "SUSATELITEB"
					elif bkind == "sat3": mid = "SUSATELITEC"
					elif bkind == "stored_unit":
						var su := str(fb_body.get("unit_id", ""))
						mid = su if not _resolve_model_folder(su).is_empty() else "SUSATELITEA"
					var pinfo := orbital_body_pose(fb_body, age)
					var okey := "proto_orb_%s_%d" % [uid, b_i]
					var body3 := _ensure_3d_node(stage, nodes, alive, okey, mid, msc, tint)
					if body3 != null:
						body3.position = stage.world_2d_to_3d(pinfo.pos, true, float(pinfo.height) * sc)
						var rseed := float(fb_body.get("rot_seed", float(b_i) * 1.7))
						var el := float(pinfo.elapsed)
						var yaw := Iso.ANGLE - (pinfo.dir as Vector2).angle()
						if bkind == "stored_unit":
							body3.rotation = Vector3(el * 3.2 + rseed, yaw + el * 1.8, el * 2.6 + rseed * 0.5)
						else:
							body3.rotation = Vector3(el * 2.4 + rseed, yaw, -0.58 + sin(el * 1.9 + rseed) * 0.25)
			"desolator_strike":
				var age := float(ev.age)
				var delay := float(ev.get("delay", 5.0))
				if age < delay:
					var bf := _ensure_3d_node(stage, nodes, alive, "proto_desflare_%s" % uid, "GPFLAREGEO", sc * 2.2, tint)
					if bf != null:
						bf.position = stage.world_2d_to_3d(pt, true, 0.2)
				var t_rel := age - delay
				if t_rel >= -2.1 and t_rel <= 2.3:
					var offsets: Array = ev.get("offsets", [Vector2.ZERO])
					var dir: Vector2 = ev.get("dir", Vector2(0.866, 0.5))
					for oi in offsets.size():
						var tgt: Vector2 = pt + (offsets[oi] as Vector2)
						var stagger := 0.22 * float(oi) if offsets.size() == 2 else 0.0
						var local_t := t_rel - stagger
						if local_t < -2.0 or local_t > 2.2: continue
						var roll_deg := 50.0 if (oi % 2 == 0) else -50.0
						var bpose := bomber_pose(tgt, local_t, dir, roll_deg)
						var bkey := "proto_bomber_%s_%d" % [uid, oi]
						var bnode := _ensure_3d_node(stage, nodes, alive, bkey, "SUSUPPORTBOMBER", sc, tint)
						if bnode != null:
							bnode.position = stage.world_2d_to_3d(bpose.pos, true, float(bpose.height) * sc)
							bnode.rotation = Vector3(float(bpose.roll), Iso.ANGLE - (bpose.dir as Vector2).angle(), float(bpose.pitch))
							SupportModels.animate(bnode, maxf(0.0, local_t + 2.0), sc)
						# 投弹阶段（local_t in [-0.45, 0.02]）：原版 3D 辐射弹 SUSUPPORTBOMBERBOMB
						if local_t >= -0.45 and local_t <= 0.02:
							var dpose := desolator_bomb_pose(tgt, local_t, dir)
							var dkey := "proto_dbomb_%s_%d" % [uid, oi]
							var dnode := _ensure_3d_node(stage, nodes, alive, dkey, "SUSUPPORTBOMBERBOMB", sc * 1.15, tint)
							if dnode != null:
								dnode.position = stage.world_2d_to_3d(dpose.pos, true, float(dpose.height) * sc)
								dnode.rotation = Vector3(0.0, Iso.ANGLE - (dpose.dir as Vector2).angle(), float(dpose.pitch))
			"toxic_hit":
				# 原版 3D SUToxicCorrosionSatellite 22 帧打击光束
				var age := float(ev.age)
				var dur := float(ev.get("duration", 1.0))
				if age <= dur:
					var tnode := _ensure_3d_node(stage, nodes, alive, "proto_toxic_%s" % uid, "SUTOXICCORROSIONSATELLITE", sc, tint)
					if tnode != null:
						tnode.position = stage.world_2d_to_3d(pt, true, 0.2)
						tnode.rotation = Vector3(0.0, Iso.ANGLE, 0.0)
						sample_model_anim(tnode, "SUTOXICCORROSIONSATELLITE", age, false)
			"magnetic_satellite":
				var age := float(ev.age)
				var delay := float(ev.get("delay", 2.0))
				var dur := float(ev.get("duration", 8.0))
				if age < delay:
					var mf := _ensure_3d_node(stage, nodes, alive, "proto_mflare_%s" % uid, "GPFLAREGEO", sc * 2.2, tint)
					if mf != null:
						mf.position = stage.world_2d_to_3d(pt, true, 0.2)
				elif age <= delay + dur:
					var rank := int(ev.get("rank", 1))
					var r_scale := 1.0 if rank == 1 else (1.33 if rank == 2 else 1.67)
					# 地面旋转 3D 光标 FXMAGNETICSATELLITECURSOR
					var cnode := _ensure_3d_node(stage, nodes, alive, "proto_mcur_%s" % uid, "FXMAGNETICSATELLITECURSOR", sc * r_scale, tint)
					if cnode != null:
						cnode.position = stage.world_2d_to_3d(pt, true, 0.15)
						sample_model_anim(cnode, "FXMAGNETICSATELLITECURSOR", age - delay, true)
					# 5 层上升旋转的原版 3D 引力环 FXMAGNETICSATELLITE + 扭曲环 FXMAGNETICSATELLITEDISTORT
					var active_t := age - delay
					for ri in 5:
						var phase := fposmod(active_t * 0.6 + float(ri) * 0.2, 1.0)
						var h_sage := (phase * 95.0 + phase * phase * 185.0)
						var ring_sc := sc * r_scale * lerpf(1.45, 0.85, phase)
						var rnode := _ensure_3d_node(stage, nodes, alive, "proto_mring_%s_%d" % [uid, ri], "FXMAGNETICSATELLITE", ring_sc, tint)
						if rnode != null:
							rnode.position = stage.world_2d_to_3d(pt, true, h_sage * sc)
							rnode.rotation = Vector3(0.0, active_t * (1.8 if ri % 2 == 0 else -1.5) + float(ri) * 1.25, 0.0)
						if ri < 3:
							var dnode := _ensure_3d_node(stage, nodes, alive, "proto_mdist_%s_%d" % [uid, ri], "FXMAGNETICSATELLITEDISTORT", sc * r_scale * (1.35 + phase * 0.35), tint)
							if dnode != null:
								dnode.position = stage.world_2d_to_3d(pt, true, h_sage * 0.8 * sc)
								dnode.rotation = Vector3(0.0, -active_t * 2.2 + float(ri) * 2.1, 0.0)
			"magnetic_singularity":
				if ev.get("vacuum", false): continue
				var age := float(ev.age)
				var delay := float(ev.get("delay", 5.0))
				var dur := float(ev.get("duration", 10.0))
				if age < delay:
					var sf := _ensure_3d_node(stage, nodes, alive, "proto_sflare_%s" % uid, "GPFLAREGEO", sc * 2.2, tint)
					if sf != null:
						sf.position = stage.world_2d_to_3d(pt, true, 0.2)
				elif age <= delay + dur:
					var active_t := age - delay
					var fade := clampf((dur - active_t) * 2.0, 0.0, 1.0) * clampf(active_t * 3.0, 0.0, 1.0)
					var pulse := (0.9 + 0.15 * sin(clock * 9.0)) * maxf(0.15, fade)
					var core := _ensure_3d_node(stage, nodes, alive, "proto_singcore_%s" % uid, "FXTESLASINGULARITYCORE", sc * 1.35 * pulse, tint)
					if core != null:
						core.position = stage.world_2d_to_3d(pt, true, 18.0 * sc)
						core.rotation = Vector3(clock * 1.3, clock * 2.1, clock * 0.9)
	# 现金悬赏被标记单位/建筑头顶的原版 3D FXPRODUCTIONKICKBACK 循环标志
	var active_actors: Dictionary = preload("res://scripts/rules/ra3_soviet_protocols.gd").active_status_actors(world)
	for aid_k in active_actors:
		var actor = active_actors[aid_k]
		if not is_instance_valid(actor) or actor._dead or actor.special.is_empty() or not actor.special.has("r3p_bounty"): continue
		if not world.actor_alive(actor) or not stage.actor_ally_visible(actor): continue
		var aid: int = actor.get_instance_id()
		var kkey := "proto_bounty_%d" % aid
		var knode := _ensure_3d_node(stage, nodes, alive, kkey, "FXPRODUCTIONKICKBACK", sc * 0.95, Color(1.0, 0.88, 0.3))
		if knode != null:
			var extra_y: float = (float(stage._unit_extra_y(actor)) + 0.5) if actor is Unit else 1.2
			knode.position = stage.world_2d_to_3d(stage.actor_visual_position(actor), true, extra_y)
			knode.rotation = Vector3(0.0, Iso.ANGLE + clock * 1.6, 0.0)
			sample_model_anim(knode, "FXPRODUCTIONKICKBACK", clock, true)
