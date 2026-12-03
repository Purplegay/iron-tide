class_name ChroniclesRa2Structures3D
extends Node3D
## 英雄列传 FPS/TPS 高清真 3D RA3 建筑与防御塔渲染器：
##   - 直读正版《红警3：起义时刻》干净 3D 网格 + 原版骨骼蒙皮动画（建造 *_BLD / 待机 *_IDLA / 开火 *_ATKA / 产兵门 *_DOOR / 机械吊臂 *_GAG / 卸料臂 *_ARM）
##   - 5 座防御建筑按原版骨骼精准拆分独立旋转炮塔/俯仰炮管/真实炮口 + 原版蓄能光壳（磁暴 SSBaseDefenseAdvanced_Charge / 光谱塔 ATTACKGLOW + PATK/ATK）
##   - 全 12 座建筑绑定原版 DamagedTexture（SBBuilding_Holes / ABBuilding_Holes）实现战损焦裂破洞退化 + 阵营色（HouseColor）+ 高光法线

const ASSET_ROOT := "res://assets/ra3/chronicles_animated/"
const FX_TEX_ROOT := "res://assets/ra3/chronicles_animated/_fx/"
const SCAFFOLD_ROOT := "res://assets/ra3/chronicles_animated/_scaffolds/"
const STRUCT_SHADER := preload("res://shaders/tps_ra3_structure.gdshader")
const SCAFFOLD_SHADER := preload("res://shaders/tps_ra3_scaffold.gdshader")
const BEAM_FX_SHADER := preload("res://shaders/tps_ra3_beam_fx.gdshader")

## 原版《红警3：起义时刻》建筑工地脚手架分级映射（small=SSBaseDefenseAdvanced_Scaffold / medium=SBPowerPlant_Scaffold / large=SBPowerPlantAdvanced_Scaffold）
const SCAFFOLD_TIERS := {
	"sb_sentry": "small",
	"sb_flak": "small",
	"sb_tesla": "small",
	"ab_pillbox": "small",
	"ab_prism": "small",
	"sb_power": "medium",
	"ab_power": "medium",
	"ab_barracks": "large",
	"ab_warfactory": "large",
	"ab_refinery": "large",
	"ab_airfield": "large",
	"ab_conyard": "large",
}

const KIND_SPECS := {
	"ENEMY_PILLBOX": {"folder": "ab_pillbox", "target_span": 4.4, "yaw_offset_deg": 0.0, "rotates_whole": false},
	"ENEMY_BARRACKS": {"folder": "ab_barracks", "target_span": 7.4, "yaw_offset_deg": 0.0, "rotates_whole": false},
	"ENEMY_WARFACTORY": {"folder": "ab_warfactory", "target_span": 8.8, "yaw_offset_deg": 0.0, "rotates_whole": false},
	"ENEMY_CONYARD": {"folder": "ab_conyard", "target_span": 11.4, "yaw_offset_deg": 0.0, "rotates_whole": false},
	"ENEMY_POWER": {"folder": "ab_power", "target_span": 6.4, "yaw_offset_deg": 0.0, "rotates_whole": false},
	"ENEMY_PRISM": {"folder": "ab_prism", "target_span": 4.8, "yaw_offset_deg": 0.0, "rotates_whole": false},
	"ENEMY_REFINERY": {"folder": "ab_refinery", "target_span": 9.8, "yaw_offset_deg": 0.0, "rotates_whole": false},
	"ENEMY_AIRFIELD": {"folder": "ab_airfield", "target_span": 10.6, "yaw_offset_deg": 0.0, "rotates_whole": false},
	"SENTRY": {"folder": "sb_sentry", "target_span": 3.4, "yaw_offset_deg": 0.0, "rotates_whole": false},
	"FLAK_TOWER": {"folder": "sb_flak", "target_span": 3.8, "yaw_offset_deg": 0.0, "rotates_whole": false},
	"TESLA_COIL": {"folder": "sb_tesla", "target_span": 3.6, "yaw_offset_deg": 0.0, "rotates_whole": false},
	"POWER_PLANT": {"folder": "sb_power", "target_span": 4.6, "yaw_offset_deg": 0.0, "rotates_whole": false},
}

## 原版 RA3 SDK XML 精确炮塔/俯仰/炮口拆件定义（严格对应各防御建筑的 <Turret> 与骨骼树）
const TURRET_SPLITS := {
	"sb_sentry": {
		"turret_bone": "turret",
		"pitch_bone": "GUN",
		"muzzle_bones": ["FXMUZZLEFLASH_01", "FXMUZZLEFLASH_02", "FXMUZZLEFLASH_03"],
		"recoil_units": 3.2,
	},
	"sb_flak": {
		"turret_bone": "Bone_Contact_Point_02",
		"pitch_bone": "BONE_CONTACT_POINT_01",
		"muzzle_bones": ["FX_WEAPON_01", "FX_Weapon_02"],
		"recoil_units": 4.2,
	},
	"ab_pillbox": {
		"turret_bone": "TURRET",
		"pitch_bone": "Turret_Pitch",
		"mesh_part_override": {
			"BASEDEFENSE": "base",
			"UPGRADE_TURRET": "turret",
			"UPGRADE_MACHINEGUN": "pitch",
		},
		"muzzle_model_points": [
			{"pos": Vector3(17.6, 14.4, -1.1), "part": "pitch"},
			{"pos": Vector3(17.6, 14.4, 1.1), "part": "pitch"},
		],
		"recoil_units": 2.8,
	},
	"ab_prism": {
		"turret_bone": "TURRET",
		"pitch_bone": "",
		"muzzle_bones": ["FX_WeaponA"],
		"recoil_units": 0.0,
	},
	"sb_tesla": {
		"turret_bone": "",
		"pitch_bone": "",
		"muzzle_bones": ["BONE_CONTACT_POINT_04"],
		"recoil_units": 0.0,
	},
}

const ALPHA_SCISSOR_TEXTURES := {
	"ABBarracks.png": 0.45,
	"ABBuilding_Metal.png": 0.45,
	"SBPowerPlant.png": 0.45,
	"SB_ConstructionFence.png": 0.45,
	"SB_ScaffholdingSet.png": 0.45,
}

static var _cache: Dictionary = {} # folder -> packed resource dictionary
static var _scaffold_cache: Dictionary = {} # tier_id -> packed native RA3 scaffold dictionary
static var _fx_tex_cache: Dictionary = {}

var kind: String = "ENEMY_PILLBOX"
var _folder_id: String = "ab_pillbox"
var rig_holder: Node3D
var main_visual_root: Node3D
var skeleton: Skeleton3D
var native_skin: Skin
var turret_pivot: Node3D
var pitch_pivot: Node3D
var recoil_holder: Node3D
var _muzzle_nodes: Array[Node3D] = []
var _muzzle_cursor: int = 0
var _recoil_units: float = 0.0
var _bone_rests: Array[Transform3D] = []
var _bone_globals: Array[Transform3D] = []
var _turret_bone: int = -1
var _pitch_bone: int = -1
var _rotates_whole: bool = false
var _is_holo: bool = false
var _powered: bool = true
var house_color: Color = Color("#57a8ff")
var _shader_mats: Array = []
var _holo_mats: Array = []
var charge_orb: MeshInstance3D
var _charge_ring: MeshInstance3D
var _charge_ring_mat: StandardMaterial3D
var _attack_glow_nodes: Array[MeshInstance3D] = []
var _attack_glow_mats: Array[ShaderMaterial] = []
var _tesla_charge_node: Node3D = null
var _tesla_charge_mats: Array[ShaderMaterial] = []
var _operator_mesh: MeshInstance3D = null
var _operator_clip_name: String = "idle"
var _operator_anim_time: float = 0.0
var _hit_flash_timer: float = 0.0
var _damage_ratio: float = 0.0
var _charge_level: float = 0.0
var _recoil: float = 0.0
var _turret_yaw: float = 0.0
var _barrel_pitch: float = 0.0
var _anim_clock: float = 0.0
var model_height: float = 3.0
var _model_span: float = 3.6
var _model_scale: float = 1.0
var _rig_base_pos: Vector3 = Vector3.ZERO
var _local_aabb: AABB = AABB(Vector3(-1, 0, -1), Vector3(2, 2, 2))

# 主骨架与子模块原版 RA3 动画运行时状态
var _uses_skinned_main: bool = false
var _anim_slots: Dictionary = {}
var _anim_clips: Dictionary = {}
var _active_clip_name: String = ""
var _active_clip_time: float = 0.0
var _attack_anim_timer: float = 0.0
var _attack_anim_duration: float = 0.0
var _extra_modules: Dictionary = {} # slot -> {root, skeleton, rests, clip, time, playing, loop, fx_additive, mats}

# 建筑真 3D 建造动画状态（原版 RA3 起义建筑工地脚手架 *_Scaffold + 原版骨骼建造动画 *_BLD / *_BLD_SKN / AUMCV_TRANS）
var _build_active: bool = false
var _build_manual_mode: bool = false
var _build_elapsed: float = 0.0
var _build_duration: float = 2.65
var _build_progress: float = 1.0
var _build_glow_color: Color = Color(1.0, 0.68, 0.24)
var _build_scaffold: Node3D = null
var _scaffold_skel: Skeleton3D = null
var _scaffold_rests: Array[Transform3D] = []
var _scaffold_clip: Dictionary = {}
var _scaffold_mats: Array[ShaderMaterial] = []
var _scaffold_tier: String = ""
var _scaffold_source: String = ""
var _build_scan_ring: MeshInstance3D = null
var _build_scan_mat: StandardMaterial3D = null
var _build_pillars: Array[MeshInstance3D] = []
var _build_pillar_dirs: Array[Vector3] = []
var _ext_build_root: Node3D = null
var _ext_build_skel: Skeleton3D = null
var _ext_build_rests: Array[Transform3D] = []
var _ext_build_clip: Dictionary = {}
var _ext_build_mats: Array = []
var _ext_build_is_soviet: bool = false

static func _load_fx_tex(filename: String) -> Texture2D:
	if _fx_tex_cache.has(filename):
		return _fx_tex_cache[filename] as Texture2D
	var p := FX_TEX_ROOT + filename
	var tex: Texture2D = load(p) as Texture2D if ResourceLoader.exists(p) else null
	_fx_tex_cache[filename] = tex
	return tex

static func _is_bone_descendant(bones_list: Array, bi: int, ancestor: int) -> bool:
	if ancestor < 0 or bi < 0:
		return false
	var cur := bi
	var guard := 0
	while cur >= 0 and cur < bones_list.size() and guard < 64:
		if cur == ancestor:
			return true
		cur = int((bones_list[cur] as Dictionary).get("parent", -1))
		guard += 1
	return false

static func _compute_bone_globals(bones_list: Array) -> Array[Transform3D]:
	var globals: Array[Transform3D] = []
	for i in bones_list.size():
		var b: Dictionary = bones_list[i]
		var bp: Array = b.get("position", [0.0, 0.0, 0.0])
		var br: Array = b.get("rotation", [0.0, 0.0, 0.0, 1.0])
		var q := Quaternion(float(br[0]), float(br[1]), float(br[2]), float(br[3])).normalized()
		var rest := Transform3D(Basis(q), Vector3(float(bp[0]), float(bp[1]), float(bp[2])))
		var par := int(b.get("parent", -1))
		var g_rest := globals[par] * rest if (par >= 0 and par < globals.size()) else rest
		globals.append(g_rest)
	return globals

static func _commit_submesh(
	verts: PackedVector3Array,
	norms: PackedVector3Array,
	uvs: PackedVector2Array,
	tri_indices: PackedInt32Array,
	pivot_offset: Vector3
) -> ArrayMesh:
	if tri_indices.is_empty():
		return null
	var remap: Dictionary = {}
	var sub_v := PackedVector3Array()
	var sub_n := PackedVector3Array()
	var sub_u := PackedVector2Array()
	var sub_i := PackedInt32Array()
	sub_i.resize(tri_indices.size())
	for k in tri_indices.size():
		var old_idx := tri_indices[k]
		var new_idx: int
		if remap.has(old_idx):
			new_idx = int(remap[old_idx])
		else:
			new_idx = sub_v.size()
			remap[old_idx] = new_idx
			sub_v.append(verts[old_idx] - pivot_offset)
			sub_n.append(norms[old_idx])
			sub_u.append(uvs[old_idx])
		sub_i[k] = new_idx

	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = sub_v
	arrays[Mesh.ARRAY_NORMAL] = sub_n
	arrays[Mesh.ARRAY_TEX_UV] = sub_u
	arrays[Mesh.ARRAY_INDEX] = sub_i

	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	var st := SurfaceTool.new()
	st.create_from(mesh, 0)
	st.generate_tangents()
	return st.commit()

static func _commit_skinned_mesh(
	verts: PackedVector3Array,
	norms: PackedVector3Array,
	uvs: PackedVector2Array,
	tri_indices: PackedInt32Array,
	bones_raw: Array,
	weights_raw: Array,
	bone_count: int
) -> ArrayMesh:
	if tri_indices.is_empty() or verts.is_empty():
		return null
	var v_count := verts.size()
	var b_arr := PackedInt32Array()
	var w_arr := PackedFloat32Array()
	b_arr.resize(v_count * 4)
	w_arr.resize(v_count * 4)
	var max_b := maxi(0, bone_count - 1)
	var has_bw := bones_raw.size() >= v_count * 4 and weights_raw.size() >= v_count * 4
	for vi in v_count:
		var wsum := 0.0
		for j in 4:
			var idx := vi * 4 + j
			var bi := clampi(int(bones_raw[idx]), 0, max_b) if has_bw else 0
			var wj := maxf(0.0, float(weights_raw[idx])) if has_bw else (1.0 if j == 0 else 0.0)
			b_arr[idx] = bi
			w_arr[idx] = wj
			wsum += wj
		if wsum <= 0.0001:
			b_arr[vi * 4] = 0
			w_arr[vi * 4] = 1.0
			for j in range(1, 4):
				b_arr[vi * 4 + j] = 0
				w_arr[vi * 4 + j] = 0.0
		else:
			for j in 4:
				w_arr[vi * 4 + j] /= wsum

	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = norms
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_BONES] = b_arr
	arrays[Mesh.ARRAY_WEIGHTS] = w_arr
	arrays[Mesh.ARRAY_INDEX] = tri_indices

	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	var st := SurfaceTool.new()
	st.create_from(mesh, 0)
	st.generate_tangents()
	return st.commit()

static func _build_rig_meshes(raw_meshes: Array, bones_list: Array, dir_path: String, folder_id: String, use_skinned: bool) -> Dictionary:
	var meshes_res: Array = []
	var has_bounds := false
	var min_v := Vector3(INF, INF, INF)
	var max_v := Vector3(-INF, -INF, -INF)
	var default_holes := "SBBuilding_Holes.png" if folder_id.begins_with("sb_") else "ABBuilding_Holes.png"
	var fallback_dmg_tex := _load_fx_tex(default_holes)

	for m_raw in raw_meshes:
		var part: Dictionary = m_raw
		var part_name_raw := str(part.get("name", "Mesh"))
		var part_name_up := part_name_raw.to_upper()
		if "_FILL" in part_name_up:
			continue
		var v_arr: Array = part.get("vertices", [])
		var n_arr: Array = part.get("normals", [])
		var uv_arr: Array = part.get("uv", [])
		var idx_arr: Array = part.get("indices", [])
		var b_arr: Array = part.get("bones", [])
		var w_arr: Array = part.get("weights", [])
		if v_arr.is_empty() or idx_arr.is_empty():
			continue

		var verts := PackedVector3Array()
		var norms := PackedVector3Array()
		var uvs := PackedVector2Array()
		var v_count := v_arr.size() / 3
		verts.resize(v_count)
		norms.resize(v_count)
		uvs.resize(v_count)
		for i in v_count:
			var p := Vector3(float(v_arr[i * 3]), float(v_arr[i * 3 + 1]), float(v_arr[i * 3 + 2]))
			verts[i] = p
			if not has_bounds:
				min_v = p
				max_v = p
				has_bounds = true
			else:
				min_v = min_v.min(p)
				max_v = max_v.max(p)
			if i * 3 + 2 < n_arr.size():
				norms[i] = Vector3(float(n_arr[i * 3]), float(n_arr[i * 3 + 1]), float(n_arr[i * 3 + 2])).normalized()
			else:
				norms[i] = Vector3.UP
			if i * 2 + 1 < uv_arr.size():
				uvs[i] = Vector2(float(uv_arr[i * 2]), float(uv_arr[i * 2 + 1]))

		var raw_indices := PackedInt32Array()
		raw_indices.resize(idx_arr.size())
		for j in range(0, idx_arr.size(), 3):
			raw_indices[j] = int(idx_arr[j])
			raw_indices[j + 1] = int(idx_arr[j + 2])
			raw_indices[j + 2] = int(idx_arr[j + 1])
		var indices := ChroniclesRa3Props._dedupe_same_facing_indices(verts, raw_indices)
		if indices.is_empty():
			continue

		var mat_info: Dictionary = part.get("material", {})
		var diff_name := str(mat_info.get("DiffuseTexture", ""))
		var norm_name := str(mat_info.get("NormalMap", ""))
		var spec_name := str(mat_info.get("SpecMap", ""))
		var dmg_name := str(mat_info.get("DamagedTexture", ""))
		var diff_tex: Texture2D = load(dir_path + diff_name) if (not diff_name.is_empty() and ResourceLoader.exists(dir_path + diff_name)) else null
		var norm_tex: Texture2D = load(dir_path + norm_name) if (not norm_name.is_empty() and ResourceLoader.exists(dir_path + norm_name)) else null
		var spec_tex: Texture2D = load(dir_path + spec_name) if (not spec_name.is_empty() and ResourceLoader.exists(dir_path + spec_name)) else null
		var dmg_tex: Texture2D = load(dir_path + dmg_name) if (not dmg_name.is_empty() and ResourceLoader.exists(dir_path + dmg_name)) else fallback_dmg_tex
		var alpha_test := bool(part.get("alpha_test", false)) or ALPHA_SCISSOR_TEXTURES.has(diff_name)
		var is_attack_glow := bool(part.get("attack_glow", false))

		var fm: ArrayMesh = null
		if use_skinned and not bones_list.is_empty() and b_arr.size() >= v_count * 4 and w_arr.size() >= v_count * 4:
			fm = _commit_skinned_mesh(verts, norms, uvs, indices, b_arr, w_arr, bones_list.size())
		else:
			fm = _commit_submesh(verts, norms, uvs, indices, Vector3.ZERO)
		if fm != null:
			meshes_res.append({
				"name": part_name_raw,
				"part": "base",
				"mesh": fm,
				"skinned": use_skinned and not bones_list.is_empty() and b_arr.size() >= v_count * 4,
				"diff_tex": diff_tex,
				"norm_tex": norm_tex,
				"spec_tex": spec_tex,
				"dmg_tex": dmg_tex,
				"diff_name": diff_name,
				"alpha_test": alpha_test,
				"alpha_house_mask": bool(part.get("alpha_house_mask", false)),
				"skinned_operator": bool(part.get("skinned_operator", false)),
				"attack_glow": is_attack_glow,
			})
	var aabb := AABB(min_v, max_v - min_v) if has_bounds else AABB(Vector3(-1, 0, -1), Vector3(2, 2, 2))
	return {"meshes_res": meshes_res, "aabb": aabb}

static func _load_scaffold_pack(tier_id: String) -> Dictionary:
	if _scaffold_cache.has(tier_id):
		return _scaffold_cache[tier_id]
	var spath := SCAFFOLD_ROOT + tier_id + ".json"
	if not FileAccess.file_exists(spath):
		_scaffold_cache[tier_id] = {}
		return {}
	var parsed = JSON.parse_string(FileAccess.get_file_as_string(spath))
	if not (parsed is Dictionary):
		_scaffold_cache[tier_id] = {}
		return {}
	var src: Dictionary = parsed
	var sbones: Array = src.get("bones", [])
	var sbuilt := _build_rig_meshes(src.get("meshes", []), sbones, SCAFFOLD_ROOT, "sb_scaffold", true)
	var pack := {}
	if not (sbuilt.meshes_res as Array).is_empty():
		pack = {
			"source": str(src.get("source", "")),
			"bones": sbones,
			"meshes_res": sbuilt.meshes_res,
			"aabb": sbuilt.aabb,
			"clip": src.get("clip", {}),
		}
	_scaffold_cache[tier_id] = pack
	return pack

static func _load_pack(folder_id: String) -> Dictionary:
	if _cache.has(folder_id):
		return _cache[folder_id]
	var dir_path := ASSET_ROOT + folder_id + "/"
	var skin_path := dir_path + "skin.json"
	if not AssetIO.has_json(skin_path):
		return {}
	var parsed = AssetIO.load_json(skin_path, null)
	if not (parsed is Dictionary):
		return {}
	var src: Dictionary = parsed
	var bones_list: Array = src.get("bones", [])
	var bone_globals := _compute_bone_globals(bones_list)
	var bone_by_name: Dictionary = {}
	for i in bones_list.size():
		var bname := str((bones_list[i] as Dictionary).get("name", "")).to_upper()
		if not bname.is_empty() and not bone_by_name.has(bname):
			bone_by_name[bname] = i

	# 读取 animations.json
	var anim_slots: Dictionary = {}
	var anim_clips: Dictionary = {}
	var anim_path := dir_path + "animations.json"
	if AssetIO.has_json(anim_path):
		var aparsed = AssetIO.load_json(anim_path, null)
		if aparsed is Dictionary:
			anim_slots = aparsed.get("slots", {})
			anim_clips = aparsed.get("clips", {})

	var has_transform_clips := false
	for ck in anim_clips.keys():
		var cdict: Dictionary = anim_clips[ck]
		for ch_raw in cdict.get("channels", []):
			if str((ch_raw as Dictionary).get("type", "")) != "Visibility":
				has_transform_clips = true
				break
		if has_transform_clips:
			break

	var split_cfg: Dictionary = TURRET_SPLITS.get(folder_id, {})
	var tur_name := str(split_cfg.get("turret_bone", "")).to_upper()
	var pit_name := str(split_cfg.get("pitch_bone", "")).to_upper()
	var tur_idx := int(bone_by_name.get(tur_name, -1)) if not tur_name.is_empty() else -1
	var pit_idx := int(bone_by_name.get(pit_name, -1)) if not pit_name.is_empty() else -1
	var turret_pivot_pos := bone_globals[tur_idx].origin if (tur_idx >= 0 and tur_idx < bone_globals.size()) else Vector3.ZERO
	var pitch_pivot_pos := bone_globals[pit_idx].origin if (pit_idx >= 0 and pit_idx < bone_globals.size()) else turret_pivot_pos
	var mesh_overrides: Dictionary = split_cfg.get("mesh_part_override", {})
	var has_split_rig := tur_idx >= 0 or pit_idx >= 0
	var use_skinned_main := (not has_split_rig) and has_transform_clips and not bones_list.is_empty()

	var muzzle_specs: Array = []
	for mb_raw in split_cfg.get("muzzle_bones", []):
		var mb_name := str(mb_raw).to_upper()
		if bone_by_name.has(mb_name):
			var bi := int(bone_by_name[mb_name])
			var mpart := "base"
			if _is_bone_descendant(bones_list, bi, pit_idx):
				mpart = "pitch"
			elif _is_bone_descendant(bones_list, bi, tur_idx):
				mpart = "turret"
			muzzle_specs.append({"pos": bone_globals[bi].origin, "part": mpart, "name": str(mb_raw), "bone_idx": bi})
	for mp_raw in split_cfg.get("muzzle_model_points", []):
		if mp_raw is Dictionary:
			muzzle_specs.append({
				"pos": mp_raw.get("pos", Vector3.ZERO),
				"part": str(mp_raw.get("part", "pitch" if pit_idx >= 0 else ("turret" if tur_idx >= 0 else "base"))),
				"name": "MuzzleCustom",
				"bone_idx": -1,
			})

	var raw_meshes: Array = src.get("meshes", [])
	var meshes_res: Array = []
	var has_bounds := false
	var min_v := Vector3(INF, INF, INF)
	var max_v := Vector3(-INF, -INF, -INF)
	var default_holes := "SBBuilding_Holes.png" if folder_id.begins_with("sb_") else "ABBuilding_Holes.png"
	var fallback_dmg_tex := _load_fx_tex(default_holes)

	if use_skinned_main:
		var built := _build_rig_meshes(raw_meshes, bones_list, dir_path, folder_id, true)
		meshes_res = built.meshes_res
		var aabb_s: AABB = built.aabb
		min_v = aabb_s.position
		max_v = aabb_s.position + aabb_s.size
		has_bounds = true
	else:
		for m_raw in raw_meshes:
			var part: Dictionary = m_raw
			var part_name_raw := str(part.get("name", "Mesh"))
			var part_name_up := part_name_raw.to_upper()
			if "_FILL" in part_name_up:
				continue
			var v_arr: Array = part.get("vertices", [])
			var n_arr: Array = part.get("normals", [])
			var uv_arr: Array = part.get("uv", [])
			var idx_arr: Array = part.get("indices", [])
			var b_arr: Array = part.get("bones", [])
			var w_arr: Array = part.get("weights", [])
			if v_arr.is_empty() or idx_arr.is_empty():
				continue

			var verts := PackedVector3Array()
			var norms := PackedVector3Array()
			var uvs := PackedVector2Array()
			var v_count := v_arr.size() / 3
			verts.resize(v_count)
			norms.resize(v_count)
			uvs.resize(v_count)
			var is_attack_glow := bool(part.get("attack_glow", false))
			var is_operator := bool(part.get("skinned_operator", false))
			var is_alpha_house := bool(part.get("alpha_house_mask", false))
			for i in v_count:
				var p := Vector3(float(v_arr[i * 3]), float(v_arr[i * 3 + 1]), float(v_arr[i * 3 + 2]))
				verts[i] = p
				if not is_attack_glow and not is_operator:
					if not has_bounds:
						min_v = p
						max_v = p
						has_bounds = true
					else:
						min_v = min_v.min(p)
						max_v = max_v.max(p)
				if i * 3 + 2 < n_arr.size():
					norms[i] = Vector3(float(n_arr[i * 3]), float(n_arr[i * 3 + 1]), float(n_arr[i * 3 + 2])).normalized()
				else:
					norms[i] = Vector3.UP
				if i * 2 + 1 < uv_arr.size():
					uvs[i] = Vector2(float(uv_arr[i * 2]), float(uv_arr[i * 2 + 1]))

			var raw_indices := PackedInt32Array()
			raw_indices.resize(idx_arr.size())
			for j in range(0, idx_arr.size(), 3):
				raw_indices[j] = int(idx_arr[j])
				raw_indices[j + 1] = int(idx_arr[j + 2])
				raw_indices[j + 2] = int(idx_arr[j + 1])
			var indices := ChroniclesRa3Props._dedupe_same_facing_indices(verts, raw_indices)
			if indices.is_empty():
				continue

			var mat_info: Dictionary = part.get("material", {})
			var diff_name := str(mat_info.get("DiffuseTexture", ""))
			var norm_name := str(mat_info.get("NormalMap", ""))
			var spec_name := str(mat_info.get("SpecMap", ""))
			var dmg_name := str(mat_info.get("DamagedTexture", ""))
			var diff_tex: Texture2D = load(dir_path + diff_name) if (not diff_name.is_empty() and ResourceLoader.exists(dir_path + diff_name)) else null
			var norm_tex: Texture2D = load(dir_path + norm_name) if (not norm_name.is_empty() and ResourceLoader.exists(dir_path + norm_name)) else null
			var spec_tex: Texture2D = load(dir_path + spec_name) if (not spec_name.is_empty() and ResourceLoader.exists(dir_path + spec_name)) else null
			var dmg_tex: Texture2D = load(dir_path + dmg_name) if (not dmg_name.is_empty() and ResourceLoader.exists(dir_path + dmg_name)) else fallback_dmg_tex
			var alpha_test := false if is_alpha_house else (bool(part.get("alpha_test", false)) or ALPHA_SCISSOR_TEXTURES.has(diff_name))

			if is_operator:
				var om := _commit_skinned_mesh(verts, norms, uvs, indices, b_arr, w_arr, bones_list.size())
				if om != null:
					meshes_res.append({
						"name": part_name_raw,
						"part": "operator",
						"mesh": om,
						"skinned": true,
						"skinned_operator": true,
						"alpha_house_mask": is_alpha_house,
						"diff_tex": diff_tex,
						"norm_tex": norm_tex,
						"spec_tex": spec_tex,
						"dmg_tex": null,
						"diff_name": diff_name,
						"alpha_test": false,
						"attack_glow": false,
					})
				continue

			if is_attack_glow:
				var glow_part := "turret" if tur_idx >= 0 else "base"
				var glow_piv := turret_pivot_pos if glow_part == "turret" else Vector3.ZERO
				var gm := _commit_submesh(verts, norms, uvs, indices, glow_piv)
				if gm != null:
					meshes_res.append({
						"name": part_name_raw,
						"part": glow_part,
						"mesh": gm,
						"skinned": false,
						"diff_tex": diff_tex,
						"norm_tex": null,
						"spec_tex": null,
						"dmg_tex": null,
						"diff_name": diff_name,
						"alpha_test": false,
						"attack_glow": true,
					})
				continue

			var sub_key := part_name_up.get_slice(".", 1) if "." in part_name_up else part_name_up
			if has_split_rig and mesh_overrides.has(sub_key):
				var forced_part := str(mesh_overrides[sub_key])
				var piv := pitch_pivot_pos if forced_part == "pitch" else (turret_pivot_pos if forced_part == "turret" else Vector3.ZERO)
				var fm := _commit_submesh(verts, norms, uvs, indices, piv)
				if fm != null:
					meshes_res.append({
						"name": part_name_raw,
						"part": forced_part,
						"mesh": fm,
						"skinned": false,
						"diff_tex": diff_tex,
						"norm_tex": norm_tex,
						"spec_tex": spec_tex,
						"dmg_tex": dmg_tex,
						"diff_name": diff_name,
						"alpha_test": alpha_test,
						"attack_glow": false,
					})
			elif has_split_rig and b_arr.size() == v_count * 4 and w_arr.size() == v_count * 4:
				var v_parts := PackedInt32Array() # 0=base, 1=turret, 2=pitch
				v_parts.resize(v_count)
				for vi in v_count:
					var best_b := int(b_arr[vi * 4])
					var best_w := float(w_arr[vi * 4])
					for j in range(1, 4):
						var wj := float(w_arr[vi * 4 + j])
						if wj > best_w:
							best_w = wj
							best_b = int(b_arr[vi * 4 + j])
					if _is_bone_descendant(bones_list, best_b, pit_idx):
						v_parts[vi] = 2
					elif _is_bone_descendant(bones_list, best_b, tur_idx):
						v_parts[vi] = 1
					else:
						v_parts[vi] = 0

				var buckets: Dictionary = {
					"base": PackedInt32Array(),
					"turret": PackedInt32Array(),
					"pitch": PackedInt32Array(),
				}
				for t in range(0, indices.size(), 3):
					var i0 := indices[t]
					var i1 := indices[t + 1]
					var i2 := indices[t + 2]
					var pcode := maxi(v_parts[i0], maxi(v_parts[i1], v_parts[i2]))
					var pname := "pitch" if pcode == 2 else ("turret" if pcode == 1 else "base")
					var arr_b: PackedInt32Array = buckets[pname]
					arr_b.append(i0)
					arr_b.append(i1)
					arr_b.append(i2)
					buckets[pname] = arr_b

				for pname in ["base", "turret", "pitch"]:
					var tri_b: PackedInt32Array = buckets[pname]
					if tri_b.is_empty():
						continue
					var piv := pitch_pivot_pos if pname == "pitch" else (turret_pivot_pos if pname == "turret" else Vector3.ZERO)
					var fm := _commit_submesh(verts, norms, uvs, tri_b, piv)
					if fm != null:
						meshes_res.append({
							"name": "%s_%s" % [part_name_raw, pname],
							"part": pname,
							"mesh": fm,
							"skinned": false,
							"diff_tex": diff_tex,
							"norm_tex": norm_tex,
							"spec_tex": spec_tex,
							"dmg_tex": dmg_tex,
							"diff_name": diff_name,
							"alpha_test": alpha_test,
							"attack_glow": false,
						})
			else:
				var fm := _commit_submesh(verts, norms, uvs, indices, Vector3.ZERO)
				if fm != null:
					meshes_res.append({
						"name": part_name_raw,
						"part": "base",
						"mesh": fm,
						"skinned": false,
						"diff_tex": diff_tex,
						"norm_tex": norm_tex,
						"spec_tex": spec_tex,
						"dmg_tex": dmg_tex,
						"diff_name": diff_name,
						"alpha_test": alpha_test,
						"attack_glow": false,
					})

	# 读取独立建造展开模型（build_anim.json，盟军 8 座建筑）
	var ext_build_pack: Dictionary = {}
	var bpath := dir_path + "build_anim.json"
	if FileAccess.file_exists(bpath):
		var bparsed = JSON.parse_string(FileAccess.get_file_as_string(bpath))
		if bparsed is Dictionary:
			var bbones: Array = bparsed.get("bones", [])
			var bbuilt := _build_rig_meshes(bparsed.get("meshes", []), bbones, dir_path, folder_id, true)
			if not (bbuilt.meshes_res as Array).is_empty():
				ext_build_pack = {
					"bones": bbones,
					"meshes_res": bbuilt.meshes_res,
					"clip": bparsed.get("clip", {}),
				}

	# 为拆件炮塔式苏联建筑（sb_sentry / sb_flak）额外构建完整蒙皮建造版网格，使建造期间也能 100% 播放原版 *_BLD 骨骼拔地而起动画
	var soviet_build_pack: Dictionary = {}
	if ext_build_pack.is_empty() and not use_skinned_main and anim_slots.has("build"):
		var bclip_name := str(anim_slots["build"])
		var bclip_dict: Dictionary = anim_clips.get(bclip_name, {})
		if not bclip_dict.is_empty():
			var sbuilt_main := _build_rig_meshes(src.get("meshes", []), bones_list, dir_path, folder_id, true)
			if not (sbuilt_main.meshes_res as Array).is_empty():
				var sb_clip := bclip_dict.duplicate()
				sb_clip["name"] = bclip_name
				soviet_build_pack = {
					"bones": bones_list,
					"meshes_res": sbuilt_main.meshes_res,
					"clip": sb_clip,
				}

	# 读取独立动态子件（extras.json：door / gag / arm / charge）
	var extras_pack: Dictionary = {}
	var epath := dir_path + "extras.json"
	if AssetIO.has_json(epath):
		var eparsed = AssetIO.load_json(epath, null)
		if eparsed is Dictionary:
			for slot_key in eparsed.keys():
				var edata: Dictionary = eparsed[slot_key]
				var ebones: Array = edata.get("bones", [])
				var is_fx_add := bool(edata.get("fx_additive", false))
				var ebuilt := _build_rig_meshes(edata.get("meshes", []), ebones, dir_path, folder_id, not is_fx_add)
				if not (ebuilt.meshes_res as Array).is_empty():
					var ab_name := str(edata.get("attach_bone", "")).to_upper()
					var attach_pos := Vector3.ZERO
					if not ab_name.is_empty() and bone_by_name.has(ab_name):
						attach_pos = bone_globals[int(bone_by_name[ab_name])].origin
					extras_pack[slot_key] = {
						"bones": ebones,
						"meshes_res": ebuilt.meshes_res,
						"clip": edata.get("clip", null),
						"fx_additive": is_fx_add,
						"attach_pos": attach_pos,
					}

	var aabb := AABB(min_v, max_v - min_v) if has_bounds else AABB(Vector3(-1, 0, -1), Vector3(2, 2, 2))
	var pack := {
		"bones": bones_list,
		"bone_globals": bone_globals,
		"meshes_res": meshes_res,
		"aabb": aabb,
		"turret_bone_idx": tur_idx,
		"pitch_bone_idx": pit_idx,
		"turret_pivot_pos": turret_pivot_pos,
		"pitch_pivot_pos": pitch_pivot_pos,
		"muzzle_specs": muzzle_specs,
		"recoil_units": float(split_cfg.get("recoil_units", 0.0)),
		"use_skinned_main": use_skinned_main,
		"anim_slots": anim_slots,
		"anim_clips": anim_clips,
		"ext_build": ext_build_pack,
		"soviet_build": soviet_build_pack,
		"extras": extras_pack,
	}
	_cache[folder_id] = pack
	return pack

static func _build_skeleton_and_skin(parent: Node3D, bones_list: Array, skel_name: String) -> Dictionary:
	var skel := Skeleton3D.new()
	skel.name = skel_name
	parent.add_child(skel)
	var skin := Skin.new()
	var rests: Array[Transform3D] = []
	var globals: Array[Transform3D] = []
	for i in bones_list.size():
		var b: Dictionary = bones_list[i]
		var bname := str(b.get("name", "bone_%d" % i))
		var bp: Array = b.get("position", [0.0, 0.0, 0.0])
		var br: Array = b.get("rotation", [0.0, 0.0, 0.0, 1.0])
		var q := Quaternion(float(br[0]), float(br[1]), float(br[2]), float(br[3])).normalized()
		var rest := Transform3D(Basis(q), Vector3(float(bp[0]), float(bp[1]), float(bp[2])))
		rests.append(rest)
		skel.add_bone(bname)
		var par := int(b.get("parent", -1))
		skel.set_bone_parent(i, par)
		skel.set_bone_rest(i, rest)
		var g_rest := globals[par] * rest if (par >= 0 and par < globals.size()) else rest
		globals.append(g_rest)
		skin.add_bind(i, g_rest.affine_inverse())
	skel.reset_bone_poses()
	return {"skeleton": skel, "skin": skin, "rests": rests, "globals": globals}

## 统一 RA3 W3X 关键帧动画采样器（严格转换 W3X 局部增量至 Godot 右手系并按骨头合并 X/Y/Z 平移通道，同时返回 Visibility 权重）
static func _apply_clip_to_skeleton(skel: Skeleton3D, rests: Array[Transform3D], clip: Dictionary, seconds: float, loop: bool = true) -> Dictionary:
	var result := {"vis_avg": 0.0, "has_vis": false, "frame": 0.0}
	if clip.is_empty():
		return result
	var nframes := maxi(1, int(clip.get("frames", 1)))
	var fps := maxf(1.0, float(clip.get("fps", 30.0)))
	var frame_f: float
	if loop and nframes > 1:
		frame_f = fposmod(maxf(0.0, seconds) * fps, float(nframes - 1))
	else:
		frame_f = clampf(maxf(0.0, seconds) * fps, 0.0, float(nframes - 1))
	result.frame = frame_f

	var channels: Array = clip.get("channels", [])
	if channels.is_empty():
		return result

	var lower := clampi(int(floor(frame_f)), 0, nframes - 1)
	var upper := mini(lower + 1, nframes - 1)
	var frac := frame_f - float(lower)

	var pos_offsets: Dictionary = {} # bone_idx -> Vector3
	var vis_sum := 0.0
	var vis_cnt := 0

	if skel != null:
		skel.reset_bone_poses()

	for ch_raw in channels:
		var ch: Dictionary = ch_raw
		var ctype := str(ch.get("type", ""))
		var values: Array = ch.get("frames", [])
		if values.is_empty():
			continue
		var lo := mini(lower, values.size() - 1)
		var hi := mini(upper, values.size() - 1)
		if ctype == "Visibility":
			var v_val := lerpf(float(values[lo]), float(values[hi]), frac)
			vis_sum += clampf(v_val, 0.0, 1.0)
			vis_cnt += 1
			continue
		if skel == null:
			continue
		var b := int(ch.get("bone", -1))
		if b < 0 or b >= rests.size():
			continue
		if ctype == "Orientation":
			var q0_a: Array = values[lo]
			var q1_a: Array = values[hi]
			var q0 := Quaternion(float(q0_a[0]), float(q0_a[1]), float(q0_a[2]), float(q0_a[3])).normalized()
			var q1 := Quaternion(float(q1_a[0]), float(q1_a[1]), float(q1_a[2]), float(q1_a[3])).normalized()
			var q := q0.slerp(q1, frac)
			var converted := Quaternion(q.x, q.z, -q.y, q.w).normalized()
			skel.set_bone_pose_rotation(b, (rests[b].basis.get_rotation_quaternion() * converted).normalized())
		else:
			var amt := lerpf(float(values[lo]), float(values[hi]), frac)
			var off: Vector3 = pos_offsets.get(b, Vector3.ZERO)
			match ctype:
				"XTranslation":
					off.x += amt
				"YTranslation":
					off.z -= amt
				"ZTranslation":
					off.y += amt
			pos_offsets[b] = off

	if skel != null:
		for b_key in pos_offsets.keys():
			var bi := int(b_key)
			# W3D 平移通道位于骨骼 Bind Pose 局部坐标系，需经 rest.basis 变换
			skel.set_bone_pose_position(bi, rests[bi].origin + rests[bi].basis * (pos_offsets[b_key] as Vector3))
		skel.force_update_all_bone_transforms()

	if vis_cnt > 0:
		result.has_vis = true
		result.vis_avg = vis_sum / float(vis_cnt)
	return result

func _create_structure_material(m_entry: Dictionary) -> ShaderMaterial:
	var smat := ShaderMaterial.new()
	smat.shader = STRUCT_SHADER
	if m_entry.get("diff_tex") != null:
		smat.set_shader_parameter("diffuse_map", m_entry.diff_tex)
	if m_entry.get("norm_tex") != null:
		smat.set_shader_parameter("normal_map", m_entry.norm_tex)
		smat.set_shader_parameter("has_normal", true)
	if m_entry.get("spec_tex") != null:
		smat.set_shader_parameter("surface_map", m_entry.spec_tex)
		smat.set_shader_parameter("has_surface", true)
	if m_entry.get("dmg_tex") != null:
		smat.set_shader_parameter("damaged_map", m_entry.dmg_tex)
		smat.set_shader_parameter("has_damaged", true)
	var is_alpha_house := bool(m_entry.get("alpha_house_mask", false))
	smat.set_shader_parameter("use_alpha_house_mask", is_alpha_house)
	smat.set_shader_parameter("use_alpha_scissor", false if is_alpha_house else bool(m_entry.get("alpha_test", false)))
	smat.set_shader_parameter("alpha_scissor_threshold", float(ALPHA_SCISSOR_TEXTURES.get(str(m_entry.get("diff_name", "")), 0.45)))
	smat.set_shader_parameter("house_color", house_color)
	smat.set_shader_parameter("powered_mult", 1.0 if _powered else 0.50)
	smat.set_shader_parameter("hit_flash", 0.0)
	smat.set_shader_parameter("damage_ratio", _damage_ratio)
	smat.set_shader_parameter("build_progress", 1.0)
	smat.set_shader_parameter("build_base_y", 0.0)
	smat.set_shader_parameter("build_height", model_height)
	smat.set_shader_parameter("build_glow_color", Vector3(_build_glow_color.r, _build_glow_color.g, _build_glow_color.b))
	return smat

func setup(p_kind: String, p_house_hex: String = "#57a8ff", p_holo: bool = false) -> void:
	kind = p_kind.to_upper()
	_is_holo = p_holo
	_powered = true
	_damage_ratio = 0.0
	_charge_level = 0.0
	var cfg: Dictionary = KIND_SPECS.get(kind, KIND_SPECS["ENEMY_PILLBOX"])
	_folder_id = str(cfg.get("folder", "ab_pillbox"))
	var target_span := float(cfg.get("target_span", 4.0))
	_rotates_whole = bool(cfg.get("rotates_whole", false))
	house_color = Color(p_house_hex)

	var pack := _load_pack(_folder_id)
	if pack.is_empty():
		model_height = 2.8
		return

	var aabb: AABB = pack.aabb
	_local_aabb = aabb
	var horiz_span := maxf(0.05, maxf(aabb.size.x, aabb.size.z))
	var sc := target_span / horiz_span
	_model_scale = sc
	_model_span = target_span
	model_height = maxf(1.8, aabb.size.y * sc)
	_recoil_units = float(pack.get("recoil_units", 0.0))
	_uses_skinned_main = bool(pack.get("use_skinned_main", false))
	_anim_slots = (pack.get("anim_slots", {}) as Dictionary).duplicate()
	_anim_clips = pack.get("anim_clips", {}) as Dictionary

	rig_holder = Node3D.new()
	rig_holder.name = "Ra3StructRig_" + _folder_id
	rig_holder.scale = Vector3.ONE * sc
	_rig_base_pos = Vector3(
		-(aabb.position.x + aabb.size.x * 0.5) * sc,
		-aabb.position.y * sc,
		-(aabb.position.z + aabb.size.z * 0.5) * sc
	)
	rig_holder.position = _rig_base_pos
	add_child(rig_holder)

	main_visual_root = Node3D.new()
	main_visual_root.name = "MainVisualRoot"
	rig_holder.add_child(main_visual_root)

	var built_skel := _build_skeleton_and_skin(main_visual_root, pack.bones as Array, "StructSkeleton")
	skeleton = built_skel.skeleton as Skeleton3D
	native_skin = built_skel.skin as Skin
	_bone_rests = built_skel.rests
	_bone_globals = built_skel.globals
	_turret_bone = int(pack.get("turret_bone_idx", -1))
	_pitch_bone = int(pack.get("pitch_bone_idx", -1))

	# 构建真实物理拆件层级：main_visual_root -> TurretPivot -> PitchPivot -> GunRecoilHolder
	var tur_pos: Vector3 = pack.get("turret_pivot_pos", Vector3.ZERO)
	var pit_pos: Vector3 = pack.get("pitch_pivot_pos", tur_pos)
	turret_pivot = null
	pitch_pivot = null
	recoil_holder = null
	if _turret_bone >= 0:
		turret_pivot = Node3D.new()
		turret_pivot.name = "TurretPivot"
		turret_pivot.position = tur_pos
		main_visual_root.add_child(turret_pivot)
	if _pitch_bone >= 0:
		pitch_pivot = Node3D.new()
		pitch_pivot.name = "PitchPivot"
		if turret_pivot != null:
			pitch_pivot.position = pit_pos - tur_pos
			turret_pivot.add_child(pitch_pivot)
		else:
			pitch_pivot.position = pit_pos
			main_visual_root.add_child(pitch_pivot)
		recoil_holder = Node3D.new()
		recoil_holder.name = "GunRecoilHolder"
		pitch_pivot.add_child(recoil_holder)

	_attack_glow_nodes.clear()
	_attack_glow_mats.clear()
	_operator_mesh = null
	_operator_clip_name = "idle"
	_operator_anim_time = 0.0
	for m_entry_raw in (pack.meshes_res as Array):
		var m_entry: Dictionary = m_entry_raw
		var is_glow := bool(m_entry.get("attack_glow", false))
		var is_op := bool(m_entry.get("skinned_operator", false))
		if is_glow and _is_holo:
			continue
		var mi := MeshInstance3D.new()
		mi.name = str(m_entry.name)
		mi.mesh = m_entry.mesh
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF if (_is_holo or is_glow) else GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		if is_op:
			mi.extra_cull_margin = 16.0
			_operator_mesh = mi
		if is_glow:
			var gmat := ShaderMaterial.new()
			gmat.shader = BEAM_FX_SHADER
			var beam_tex := _load_fx_tex("FXAlliedPrismBeam.png")
			if beam_tex == null and m_entry.get("diff_tex") != null:
				beam_tex = m_entry.diff_tex
			if beam_tex != null:
				gmat.set_shader_parameter("fx_tex", beam_tex)
			gmat.set_shader_parameter("tint_color", Color(0.62, 0.90, 1.0, 1.0))
			gmat.set_shader_parameter("scroll_speed_1", Vector2(0.25, -1.6))
			gmat.set_shader_parameter("scroll_speed_2", Vector2(-0.22, 1.2))
			gmat.set_shader_parameter("intensity", 2.4)
			gmat.set_shader_parameter("alpha_mult", 0.0)
			mi.material_override = gmat
			mi.visible = false
			_attack_glow_nodes.append(mi)
			_attack_glow_mats.append(gmat)
		elif _is_holo:
			var hmat := StandardMaterial3D.new()
			hmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			hmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			hmat.cull_mode = BaseMaterial3D.CULL_BACK
			hmat.albedo_color = Color(0.26, 0.98, 0.62, 0.56)
			hmat.emission_enabled = true
			hmat.emission = Color(0.26, 0.98, 0.62)
			hmat.emission_energy_multiplier = 1.2
			mi.material_override = hmat
			_holo_mats.append(hmat)
		else:
			var smat := _create_structure_material(m_entry)
			mi.material_override = smat
			_shader_mats.append(smat)

		var part_slot := str(m_entry.get("part", "base"))
		var target_parent: Node3D = main_visual_root
		if part_slot == "pitch" and recoil_holder != null:
			target_parent = recoil_holder
		elif part_slot == "turret" and turret_pivot != null:
			target_parent = turret_pivot
		target_parent.add_child(mi)
		if bool(m_entry.get("skinned", false)) and skeleton != null and native_skin != null:
			mi.skeleton = mi.get_path_to(skeleton)
			mi.skin = native_skin

	# 挂载独立动态子件（extras.json：兵营/战车场/机场门、战车场龙门吊、矿厂卸料臂、磁暴线圈电弧充能壳）
	_extra_modules.clear()
	_tesla_charge_node = null
	_tesla_charge_mats.clear()
	if not _is_holo:
		var extras_pack: Dictionary = pack.get("extras", {})
		for slot_key in extras_pack.keys():
			_mount_extra_module(str(slot_key), extras_pack[slot_key] as Dictionary)

	# 挂载原版真实炮口节点（随炮塔旋转、俯仰、后坐实时联动）
	_muzzle_nodes.clear()
	_muzzle_cursor = 0
	var muzzle_specs: Array = pack.get("muzzle_specs", [])
	for idx in muzzle_specs.size():
		var ms: Dictionary = muzzle_specs[idx]
		var mnode := Node3D.new()
		mnode.name = "MuzzlePoint_%d" % idx
		var mpos: Vector3 = ms.get("pos", Vector3.ZERO)
		var mpart := str(ms.get("part", "base"))
		if mpart == "pitch" and recoil_holder != null:
			mnode.position = mpos - pit_pos
			recoil_holder.add_child(mnode)
		elif mpart == "turret" and turret_pivot != null:
			mnode.position = mpos - tur_pos
			turret_pivot.add_child(mnode)
		else:
			mnode.position = mpos
			main_visual_root.add_child(mnode)
		_muzzle_nodes.append(mnode)

	# 磁暴线圈 / 盟军光谱塔顶端叠加高能发光脉冲核心球与蓄能聚焦环
	if (kind == "TESLA_COIL" or kind == "ENEMY_PRISM") and not _is_holo:
		charge_orb = MeshInstance3D.new()
		charge_orb.name = "TeslaChargeOrb" if kind == "TESLA_COIL" else "PrismChargeOrb"
		var sm := SphereMesh.new()
		sm.radius = 0.28 if kind == "TESLA_COIL" else 0.34
		sm.height = sm.radius * 2.0
		charge_orb.mesh = sm
		charge_orb.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var omat := StandardMaterial3D.new()
		omat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		if kind == "ENEMY_PRISM":
			omat.albedo_color = Color(0.86, 0.96, 1.0)
			omat.emission_enabled = true
			omat.emission = Color(0.45, 0.82, 1.0)
			omat.emission_energy_multiplier = 1.75
		else:
			omat.albedo_color = Color(0.74, 0.95, 1.0)
			omat.emission_enabled = true
			omat.emission = Color(0.36, 0.86, 1.0)
			omat.emission_energy_multiplier = 1.55
		charge_orb.material_override = omat
		var orb_local := Vector3(0.0, model_height - (0.22 if kind == "TESLA_COIL" else 0.32), 0.0)
		if not _muzzle_nodes.is_empty():
			var m_ref: Node3D = _muzzle_nodes[0]
			orb_local = rig_holder.position + (tur_pos if kind == "ENEMY_PRISM" else m_ref.position) * sc
		charge_orb.position = orb_local
		add_child(charge_orb)

		_charge_ring = MeshInstance3D.new()
		_charge_ring.name = "ChargeFocusRing"
		var rtm := TorusMesh.new()
		rtm.inner_radius = 0.42
		rtm.outer_radius = 0.54
		rtm.rings = 24
		rtm.ring_segments = 8
		_charge_ring.mesh = rtm
		_charge_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_charge_ring_mat = StandardMaterial3D.new()
		_charge_ring_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_charge_ring_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		var rc := Color(0.55, 0.88, 1.0, 0.0) if kind == "ENEMY_PRISM" else Color(0.38, 0.72, 1.0, 0.0)
		_charge_ring_mat.albedo_color = rc
		_charge_ring_mat.emission_enabled = true
		_charge_ring_mat.emission = Color(rc.r, rc.g, rc.b)
		_charge_ring_mat.emission_energy_multiplier = 3.4
		_charge_ring.material_override = _charge_ring_mat
		_charge_ring.position = orb_local
		_charge_ring.visible = false
		add_child(_charge_ring)

	# 默认进入原版待机动画（若有），并首帧将操炮手落座握枪杜绝 T-pose（含全息预览）
	if _anim_slots.has("idle"):
		_active_clip_name = str(_anim_slots["idle"])
	elif _anim_slots.has("bored"):
		_active_clip_name = str(_anim_slots["bored"])
	if _operator_mesh != null and skeleton != null and _anim_slots.has("idle"):
		var idl_clip: Dictionary = _anim_clips.get(str(_anim_slots["idle"]), {})
		if not idl_clip.is_empty():
			_apply_clip_to_skeleton(skeleton, _bone_rests, idl_clip, 0.0, true)

func _mount_extra_module(slot_key: String, edata: Dictionary) -> void:
	var eroot := Node3D.new()
	eroot.name = "ExtraMod_" + slot_key
	var attach_pos: Vector3 = edata.get("attach_pos", Vector3.ZERO)
	eroot.position = attach_pos
	main_visual_root.add_child(eroot)

	var is_fx_add := bool(edata.get("fx_additive", false))
	var skel: Skeleton3D = null
	var skin: Skin = null
	var rests: Array[Transform3D] = []
	if not is_fx_add:
		var bs := _build_skeleton_and_skin(eroot, edata.get("bones", []) as Array, "ExtraSkeleton_" + slot_key)
		skel = bs.skeleton as Skeleton3D
		skin = bs.skin as Skin
		rests = bs.rests

	var fx_mats: Array[ShaderMaterial] = []
	for m_raw in (edata.get("meshes_res", []) as Array):
		var m_entry: Dictionary = m_raw
		var mi := MeshInstance3D.new()
		mi.name = str(m_entry.name)
		mi.mesh = m_entry.mesh
		if is_fx_add:
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			var fmat := ShaderMaterial.new()
			fmat.shader = BEAM_FX_SHADER
			var ltex := _load_fx_tex("FXLightning.png")
			if ltex == null and m_entry.get("diff_tex") != null:
				ltex = m_entry.diff_tex
			if ltex != null:
				fmat.set_shader_parameter("fx_tex", ltex)
			fmat.set_shader_parameter("tint_color", Color(0.42, 0.78, 1.0, 1.0))
			fmat.set_shader_parameter("scroll_speed_1", Vector2(0.35, -2.6))
			fmat.set_shader_parameter("scroll_speed_2", Vector2(-0.45, 2.1))
			fmat.set_shader_parameter("intensity", 3.2)
			fmat.set_shader_parameter("alpha_mult", 0.0)
			mi.material_override = fmat
			fx_mats.append(fmat)
			_tesla_charge_mats.append(fmat)
		else:
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
			var smat := _create_structure_material(m_entry)
			mi.material_override = smat
			_shader_mats.append(smat)
		eroot.add_child(mi)
		if bool(m_entry.get("skinned", false)) and skel != null and skin != null:
			mi.skeleton = mi.get_path_to(skel)
			mi.skin = skin

	var clip_raw = edata.get("clip", null)
	var clip_dict: Dictionary = clip_raw if clip_raw is Dictionary else {}
	var is_loop_mod := slot_key in ["gag", "arm"]
	if is_fx_add:
		eroot.visible = false
		_tesla_charge_node = eroot
	elif not clip_dict.is_empty() and skel != null:
		_apply_clip_to_skeleton(skel, rests, clip_dict, 0.0, is_loop_mod)

	_extra_modules[slot_key] = {
		"root": eroot,
		"skeleton": skel,
		"rests": rests,
		"clip": clip_dict,
		"time": 0.0,
		"playing": is_loop_mod,
		"loop": is_loop_mod,
		"fx_additive": is_fx_add,
		"mats": fx_mats,
	}

func has_split_turret() -> bool:
	return turret_pivot != null

func has_split_pitch() -> bool:
	return pitch_pivot != null

func has_operator_mesh() -> bool:
	return _operator_mesh != null and is_instance_valid(_operator_mesh)

func get_operator_mesh() -> MeshInstance3D:
	return _operator_mesh

func get_folder_id() -> String:
	return _folder_id

func get_model_scale() -> float:
	return _model_scale

func get_rig_base_pos() -> Vector3:
	return _rig_base_pos

func is_building() -> bool:
	return _build_active

func build_progress_ratio() -> float:
	return _build_progress

func set_damage_ratio(ratio: float) -> void:
	var clamped := clampf(ratio, 0.0, 1.0)
	if is_equal_approx(_damage_ratio, clamped):
		return
	_damage_ratio = clamped
	if _is_holo:
		return
	for m_raw in _shader_mats:
		var sm := m_raw as ShaderMaterial
		if sm != null:
			sm.set_shader_parameter("damage_ratio", _damage_ratio)
	for m_raw in _ext_build_mats:
		var sm := m_raw as ShaderMaterial
		if sm != null:
			sm.set_shader_parameter("damage_ratio", _damage_ratio)

func get_damage_ratio() -> float:
	return _damage_ratio

## 设置磁暴线圈/盟军光谱塔的预攻击充能进度（0.0 = 闲置，1.0 = 即将开火释放）
func set_charge_level(level: float) -> void:
	_charge_level = clampf(level, 0.0, 1.0)

func get_charge_level() -> float:
	return _charge_level

## 触发防御塔开火原版骨骼/光效动画（哨戒炮 ATKA / 光谱塔 ATK+ATTACKGLOW / 磁暴线圈电弧爆发）
func trigger_attack_animation() -> void:
	if _anim_slots.has("attack"):
		var cname := str(_anim_slots["attack"])
		var cdict: Dictionary = _anim_clips.get(cname, {})
		if not cdict.is_empty():
			var dur := float(maxi(1, int(cdict.get("frames", 24)))) / maxf(1.0, float(cdict.get("fps", 30.0)))
			_attack_anim_duration = clampf(dur, 0.35, 1.20)
			_attack_anim_timer = _attack_anim_duration
			_active_clip_name = cname
			_active_clip_time = 0.0
			_operator_clip_name = "attack"
			_operator_anim_time = 0.0
			return
	_attack_anim_duration = 0.42
	_attack_anim_timer = 0.42

## 触发兵营/战车场/机场出兵开门原版动画（ABBarracks_DOOR / ABWarFactory_Door / ABAirfield_DOOR_OPN）
func trigger_production_animation() -> bool:
	if not _extra_modules.has("door"):
		return false
	var mod: Dictionary = _extra_modules["door"]
	mod.playing = true
	mod.time = 0.0
	return true

## 返回建筑多处结构损伤冒烟/喷火世界坐标（基于真实 AABB 分布在屋顶与侧壁）
func get_damage_fx_world_points() -> Array[Vector3]:
	var pts: Array[Vector3] = []
	var half_x := maxf(0.6, _model_span * 0.28)
	var half_z := maxf(0.6, _model_span * 0.28)
	var h := maxf(1.6, model_height)
	var offsets := [
		Vector3(-half_x * 0.65, h * 0.58, half_z * 0.45),
		Vector3(half_x * 0.60, h * 0.72, -half_z * 0.40),
		Vector3(0.0, h * 0.85, 0.0),
		Vector3(half_x * 0.45, h * 0.42, half_z * 0.60),
	]
	for off in offsets:
		pts.append(global_position + off)
	return pts

func get_active_anim_clip() -> String:
	if _build_active:
		if not _ext_build_clip.is_empty():
			return str(_ext_build_clip.get("name", "build_ext"))
		if _anim_slots.has("build"):
			return str(_anim_slots["build"])
		return "build_procedural"
	return _active_clip_name

func get_anim_state_snapshot() -> Dictionary:
	var extra_playing: Array = []
	for k in _extra_modules.keys():
		var m: Dictionary = _extra_modules[k]
		if bool(m.get("playing", false)) or (bool(m.get("fx_additive", false)) and is_instance_valid(m.get("root")) and (m.get("root") as Node3D).visible):
			extra_playing.append(str(k))
	return {
		"folder": _folder_id,
		"skinned_main": _uses_skinned_main,
		"active_clip": get_active_anim_clip(),
		"clip_time": _active_clip_time,
		"slots": _anim_slots.keys(),
		"extras": _extra_modules.keys(),
		"extras_active": extra_playing,
		"damage_ratio": _damage_ratio,
		"charge_level": _charge_level,
		"attack_anim_active": _attack_anim_timer > 0.0,
		"has_attack_glow": not _attack_glow_nodes.is_empty(),
		"has_tesla_charge": _tesla_charge_node != null,
		"ext_build_active": _ext_build_root != null,
		"soviet_skinned_build": _ext_build_root != null and _ext_build_is_soviet,
		"native_scaffold_active": _scaffold_skel != null and is_instance_valid(_build_scaffold),
		"scaffold_tier": _scaffold_tier,
		"scaffold_source": _scaffold_source,
	}

## 返回建造工地内施工扬尘/电焊闪光的世界锚点（用于 RA3 Con_Tiny / Con_Med / Con_Flash / Con_Lights 特效）
func get_construction_fx_points() -> Dictionary:
	var base_pos := global_position if is_inside_tree() else position
	var r := maxf(1.2, _model_span * 0.48)
	var cur_h := maxf(0.45, model_height * clampf(_build_progress * 1.05, 0.16, 0.96))
	var ang := randf() * TAU
	var ring_r := r * randf_range(0.68, 1.08)
	var dust_pos := base_pos + Vector3(cos(ang) * ring_r, randf_range(0.14, 0.55), sin(ang) * ring_r)
	var ang2 := randf() * TAU
	var weld_r := r * randf_range(0.22, 0.72)
	var weld_pos := base_pos + Vector3(cos(ang2) * weld_r, randf_range(0.35, cur_h), sin(ang2) * weld_r)
	return {
		"center": base_pos,
		"dust_pos": dust_pos,
		"weld_pos": weld_pos,
		"span": _model_span,
		"height": model_height,
		"progress": _build_progress,
	}

func start_build_animation(duration: float = 2.65, glow_color: Color = Color(1.0, 0.68, 0.24), manual_progress: bool = false) -> void:
	if _is_holo:
		return
	_clear_build_scaffold()
	_clear_ext_build_rig()
	_build_active = true
	_build_manual_mode = manual_progress
	_build_elapsed = 0.0
	_build_duration = maxf(0.15, duration)
	_build_progress = 0.02
	_build_glow_color = glow_color
	_spawn_build_scaffold()

	var pack := _load_pack(_folder_id)
	var ext_b: Dictionary = pack.get("ext_build", {})
	var sov_b: Dictionary = pack.get("soviet_build", {})
	if not ext_b.is_empty() and rig_holder != null:
		# 盟军建筑：挂载原版 *_BLD_SKN / AUMCV_TRANS 骨骼建造展开模型 + 原版起义建筑工地脚手架
		_ext_build_is_soviet = false
		_spawn_ext_build_rig(ext_b)
		if main_visual_root != null:
			main_visual_root.visible = false
		rig_holder.position = _rig_base_pos
	elif not sov_b.is_empty() and rig_holder != null:
		# 苏联拆分炮塔防御建筑（哨戒炮 / 防空炮）：建造期挂接完整蒙皮态，100% 播放原版 *_BLD 从地基拔地而起骨骼动画
		_ext_build_is_soviet = true
		_spawn_ext_build_rig(sov_b)
		if main_visual_root != null:
			main_visual_root.visible = false
		rig_holder.position = _rig_base_pos
	else:
		# 苏联主蒙皮建筑（磁暴线圈 / 磁能反应炉）：直接播放主骨架原版 *_BLD 骨骼建造动画 + 地基零穿模裁切
		_ext_build_is_soviet = false
		if main_visual_root != null:
			main_visual_root.visible = true
		rig_holder.position = _rig_base_pos
		if _anim_slots.has("build"):
			var bname := str(_anim_slots["build"])
			var bclip: Dictionary = _anim_clips.get(bname, {})
			if not bclip.is_empty() and skeleton != null:
				_apply_clip_to_skeleton(skeleton, _bone_rests, bclip, 0.0, false)
	_apply_build_pose(_build_progress)
	if charge_orb != null:
		charge_orb.visible = false
	if _charge_ring != null:
		_charge_ring.visible = false

## 外部手动同步施工工地进度（0.0 -> 1.0），供第三/四幕盟军建造厂长周期 AI 施工实时驱动原版 500 帧脚手架与建筑组装动画
func set_manual_build_progress(pct: float, dt: float = 0.0) -> void:
	if not _build_active:
		return
	_anim_clock += maxf(0.0, dt)
	_build_progress = clampf(pct, 0.0, 1.0)
	_apply_build_pose(_build_progress)

func _spawn_ext_build_rig(ext_b: Dictionary) -> void:
	_ext_build_root = Node3D.new()
	_ext_build_root.name = "NativeBuildAnimRig"
	rig_holder.add_child(_ext_build_root)
	var bs := _build_skeleton_and_skin(_ext_build_root, ext_b.get("bones", []) as Array, "BuildAnimSkeleton")
	_ext_build_skel = bs.skeleton as Skeleton3D
	var bskin := bs.skin as Skin
	_ext_build_rests = bs.rests
	_ext_build_clip = ext_b.get("clip", {}) as Dictionary
	_ext_build_mats.clear()

	for m_raw in (ext_b.get("meshes_res", []) as Array):
		var m_entry: Dictionary = m_raw
		if bool(m_entry.get("attack_glow", false)):
			continue
		var mi := MeshInstance3D.new()
		mi.name = str(m_entry.name)
		mi.mesh = m_entry.mesh
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		if bool(m_entry.get("skinned_operator", false)):
			mi.extra_cull_margin = 16.0
		var smat := _create_structure_material(m_entry)
		smat.set_shader_parameter("build_progress", 1.0)
		smat.set_shader_parameter("clip_below_base", true)
		mi.material_override = smat
		_ext_build_mats.append(smat)
		_ext_build_root.add_child(mi)
		if bool(m_entry.get("skinned", false)) and _ext_build_skel != null and bskin != null:
			mi.skeleton = mi.get_path_to(_ext_build_skel)
			mi.skin = bskin

	if not _ext_build_clip.is_empty() and _ext_build_skel != null:
		_apply_clip_to_skeleton(_ext_build_skel, _ext_build_rests, _ext_build_clip, 0.0, false)

func _clear_ext_build_rig() -> void:
	if is_instance_valid(_ext_build_root):
		if _ext_build_root.get_parent() != null:
			_ext_build_root.get_parent().remove_child(_ext_build_root)
		_ext_build_root.queue_free()
	_ext_build_root = null
	_ext_build_skel = null
	_ext_build_rests.clear()
	_ext_build_clip = {}
	_ext_build_mats.clear()
	_ext_build_is_soviet = false

func complete_build_animation_immediately() -> void:
	if not _build_active:
		return
	_finish_build_animation()

func _create_scaffold_material(m_entry: Dictionary) -> ShaderMaterial:
	var smat := ShaderMaterial.new()
	smat.shader = SCAFFOLD_SHADER
	if m_entry.get("diff_tex") != null:
		smat.set_shader_parameter("diffuse_map", m_entry.diff_tex)
	if m_entry.get("norm_tex") != null:
		smat.set_shader_parameter("normal_map", m_entry.norm_tex)
		smat.set_shader_parameter("has_normal", true)
	if m_entry.get("spec_tex") != null:
		smat.set_shader_parameter("surface_map", m_entry.spec_tex)
		smat.set_shader_parameter("has_surface", true)
	smat.set_shader_parameter("use_alpha_scissor", true)
	smat.set_shader_parameter("alpha_scissor_threshold", 0.45)
	smat.set_shader_parameter("house_color", house_color)
	var base_y := global_position.y if is_inside_tree() else position.y
	smat.set_shader_parameter("ground_clip_y", base_y - 0.04)
	smat.set_shader_parameter("weld_pulse", 0.0)
	smat.set_shader_parameter("weld_color", Vector3(_build_glow_color.r, _build_glow_color.g, _build_glow_color.b))
	return smat

func _spawn_build_scaffold() -> void:
	_build_scaffold = Node3D.new()
	_build_scaffold.name = "BuildScaffoldRig"
	add_child(_build_scaffold)

	_scaffold_skel = null
	_scaffold_rests.clear()
	_scaffold_clip = {}
	_scaffold_mats.clear()
	_build_pillars.clear()
	_build_pillar_dirs.clear()

	_scaffold_tier = str(SCAFFOLD_TIERS.get(_folder_id, "small"))
	var spack := _load_scaffold_pack(_scaffold_tier)
	var half_r := maxf(1.25, _model_span * 0.56)

	if not spack.is_empty():
		# 挂载正版《红警3：起义时刻》真实 3D 建筑工地（SB_ConstructionFence 警示围挡 + SB_ScaffholdingSet 钢管脚手架 + 500 帧搭设/拆架动画）
		_scaffold_source = str(spack.get("source", ""))
		var native_root := Node3D.new()
		native_root.name = "NativeScaffoldRig"
		var saabb: AABB = spack.get("aabb", AABB(Vector3(-20, 0, -20), Vector3(40, 40, 40)))
		var scaf_horiz := maxf(1.0, maxf(saabb.size.x, saabb.size.z))
		var is_soviet_native := _folder_id.begins_with("sb_")
		var sc_xz: float
		var sc_y: float
		if is_soviet_native:
			# 苏联建筑原配脚手架天生与主建筑同 W3X 比例，微微外扩 1.04x 确保围栏完整包裹塔基不穿模
			sc_xz = _model_scale * 1.04
			sc_y = _model_scale * 1.04
		else:
			sc_xz = (_model_span * 1.32) / scaf_horiz
			var target_h := maxf(2.4, model_height * 1.08)
			sc_y = clampf(target_h / maxf(1.0, saabb.size.y), sc_xz * 0.72, sc_xz * 1.38)
		native_root.scale = Vector3(sc_xz, sc_y, sc_xz)
		native_root.position = Vector3(
			-(saabb.position.x + saabb.size.x * 0.5) * sc_xz,
			-0.02,
			-(saabb.position.z + saabb.size.z * 0.5) * sc_xz
		)
		_build_scaffold.add_child(native_root)

		var bs := _build_skeleton_and_skin(native_root, spack.get("bones", []) as Array, "NativeScaffoldSkeleton")
		_scaffold_skel = bs.skeleton as Skeleton3D
		var sskin := bs.skin as Skin
		_scaffold_rests = bs.rests
		_scaffold_clip = spack.get("clip", {}) as Dictionary

		for m_raw in (spack.get("meshes_res", []) as Array):
			var m_entry: Dictionary = m_raw
			var mi := MeshInstance3D.new()
			mi.name = "ScaffoldMesh_" + str(m_entry.name)
			mi.mesh = m_entry.mesh
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
			mi.extra_cull_margin = 14.0
			var smat := _create_scaffold_material(m_entry)
			mi.material_override = smat
			_scaffold_mats.append(smat)
			native_root.add_child(mi)
			if bool(m_entry.get("skinned", false)) and _scaffold_skel != null and sskin != null:
				mi.skeleton = mi.get_path_to(_scaffold_skel)
				mi.skin = sskin
		half_r = maxf(half_r, scaf_horiz * 0.5 * sc_xz)
	else:
		# 资源缺失时降级为四柱钢架
		_scaffold_source = "procedural_fallback"
		var pillar_h := maxf(2.2, model_height * 1.05)
		var pmat := StandardMaterial3D.new()
		pmat.albedo_color = Color(0.24, 0.26, 0.28)
		pmat.metallic = 0.62
		pmat.roughness = 0.45
		var pillar_mesh := BoxMesh.new()
		pillar_mesh.size = Vector3(0.14, pillar_h, 0.14)
		var corners := [
			Vector3(1.0, 0.0, 1.0).normalized(),
			Vector3(-1.0, 0.0, 1.0).normalized(),
			Vector3(-1.0, 0.0, -1.0).normalized(),
			Vector3(1.0, 0.0, -1.0).normalized(),
		]
		for idx in corners.size():
			var dir: Vector3 = corners[idx]
			var post := MeshInstance3D.new()
			post.name = "ScaffoldPost_%d" % idx
			post.mesh = pillar_mesh
			post.material_override = pmat
			post.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			post.position = Vector3(dir.x * half_r, pillar_h * 0.5, dir.z * half_r)
			_build_scaffold.add_child(post)
			_build_pillars.append(post)
			_build_pillar_dirs.append(dir)

	# 地面工地边界指示环（柔和贴地环，既标注施工范围又与原版脚手架融为一体，同时兼容既有回归校验）
	_build_scan_ring = MeshInstance3D.new()
	_build_scan_ring.name = "BuildScanRing"
	var tm := TorusMesh.new()
	tm.inner_radius = maxf(1.15, half_r * 0.94)
	tm.outer_radius = maxf(1.28, half_r * 1.02)
	tm.rings = 32
	tm.ring_segments = 8
	_build_scan_ring.mesh = tm
	_build_scan_mat = StandardMaterial3D.new()
	_build_scan_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_build_scan_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_build_scan_mat.albedo_color = Color(_build_glow_color.r, _build_glow_color.g, _build_glow_color.b, 0.52)
	_build_scan_mat.emission_enabled = true
	_build_scan_mat.emission = _build_glow_color
	_build_scan_mat.emission_energy_multiplier = 1.65
	_build_scan_ring.material_override = _build_scan_mat
	_build_scan_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_build_scan_ring.position = Vector3(0.0, 0.05, 0.0)
	_build_scaffold.add_child(_build_scan_ring)

func _clear_build_scaffold() -> void:
	if is_instance_valid(_build_scaffold):
		if _build_scaffold.get_parent() != null:
			_build_scaffold.get_parent().remove_child(_build_scaffold)
		_build_scaffold.queue_free()
	_build_scaffold = null
	_scaffold_skel = null
	_scaffold_rests.clear()
	_scaffold_clip = {}
	_scaffold_mats.clear()
	_scaffold_tier = ""
	_scaffold_source = ""
	_build_scan_ring = null
	_build_scan_mat = null
	_build_pillars.clear()
	_build_pillar_dirs.clear()

func _apply_build_shader_state(shader_prog: float, clip_below: bool = false) -> void:
	var base_y := global_position.y if is_inside_tree() else position.y
	var glow_v := Vector3(_build_glow_color.r, _build_glow_color.g, _build_glow_color.b)
	for m_raw in _shader_mats:
		var sm := m_raw as ShaderMaterial
		if sm != null:
			sm.set_shader_parameter("build_progress", shader_prog)
			sm.set_shader_parameter("build_base_y", base_y)
			sm.set_shader_parameter("build_height", model_height)
			sm.set_shader_parameter("clip_below_base", clip_below)
			sm.set_shader_parameter("build_glow_color", glow_v)
	for m_raw in _ext_build_mats:
		var sm := m_raw as ShaderMaterial
		if sm != null:
			sm.set_shader_parameter("build_progress", shader_prog if _ext_build_is_soviet else 1.0)
			sm.set_shader_parameter("build_base_y", base_y)
			sm.set_shader_parameter("build_height", model_height)
			sm.set_shader_parameter("clip_below_base", clip_below)
			sm.set_shader_parameter("build_glow_color", glow_v)

func finish_build_animation() -> void:
	if _build_active:
		_finish_build_animation()

func _finish_build_animation() -> void:
	_build_active = false
	_build_manual_mode = false
	_build_elapsed = _build_duration
	_build_progress = 1.0
	_clear_ext_build_rig()
	if main_visual_root != null:
		main_visual_root.visible = true
	if rig_holder != null:
		rig_holder.position = _rig_base_pos
	if skeleton != null:
		skeleton.reset_bone_poses()
		skeleton.force_update_all_bone_transforms()
	_apply_build_shader_state(1.0, false)
	_clear_build_scaffold()
	if charge_orb != null:
		charge_orb.visible = _powered
		charge_orb.scale = Vector3.ONE

func _apply_build_pose(raw_t: float) -> void:
	var base_y := global_position.y if is_inside_tree() else position.y
	# 主建筑在 0.04..0.88 阶段内完成拔地而起/展开，留出最后 12% 清晰呈现工地脚手架与围栏拆撤落地
	var bld_t := clampf((raw_t - 0.04) / 0.84, 0.0, 1.0)
	var weld_t := clampf(raw_t / 0.84, 0.0, 1.0)

	if _ext_build_root != null and _ext_build_skel != null and not _ext_build_clip.is_empty():
		var clip_dur := float(maxi(1, int(_ext_build_clip.get("frames", 45)) - 1)) / maxf(1.0, float(_ext_build_clip.get("fps", 30.0)))
		_apply_clip_to_skeleton(_ext_build_skel, _ext_build_rests, _ext_build_clip, bld_t * clip_dur, false)
		var ext_shader_prog := lerpf(0.08, 1.0, weld_t) if (_ext_build_is_soviet and raw_t < 0.84) else 1.0
		_apply_build_shader_state(ext_shader_prog, true)
	else:
		if rig_holder != null:
			rig_holder.position = _rig_base_pos
		var shader_prog := lerpf(0.08, 1.0, weld_t) if raw_t < 0.84 else 1.0
		_apply_build_shader_state(shader_prog, true)
		if _anim_slots.has("build") and skeleton != null:
			var bclip: Dictionary = _anim_clips.get(str(_anim_slots["build"]), {})
			if not bclip.is_empty():
				var bdur := float(maxi(1, int(bclip.get("frames", 100)) - 1)) / maxf(1.0, float(bclip.get("fps", 30.0)))
				_apply_clip_to_skeleton(skeleton, _bone_rests, bclip, bld_t * bdur, false)

	# 驱动正版 RA3 起义 500 帧建筑工地脚手架动画（开工首帧即露头竖围挡 -> 中段满架施工 -> 尾段拆架缩回地基）
	if _scaffold_skel != null and not _scaffold_clip.is_empty():
		var scaf_dur := float(maxi(1, int(_scaffold_clip.get("frames", 500)) - 1)) / maxf(1.0, float(_scaffold_clip.get("fps", 30.0)))
		var scaf_t := lerpf(0.06, 0.995, raw_t)
		_apply_clip_to_skeleton(_scaffold_skel, _scaffold_rests, _scaffold_clip, scaf_t * scaf_dur, false)
		var weld_active := 1.0 if (raw_t > 0.08 and raw_t < 0.88) else 0.0
		var wpulse := weld_active * (0.45 + 0.55 * absf(sin(_anim_clock * 19.0)))
		for smat in _scaffold_mats:
			if smat != null:
				smat.set_shader_parameter("ground_clip_y", base_y - 0.04)
				smat.set_shader_parameter("weld_pulse", wpulse)

	var retract_t := clampf((raw_t - 0.84) / 0.16, 0.0, 1.0)
	if is_instance_valid(_build_scan_ring):
		_build_scan_ring.position.y = 0.05
		var ring_scale := lerpf(1.0, 1.08, retract_t) * (1.0 + 0.015 * sin(_anim_clock * 10.0))
		_build_scan_ring.scale = Vector3(ring_scale, 1.0, ring_scale)
		if _build_scan_mat != null:
			_build_scan_mat.albedo_color.a = lerpf(0.52, 0.0, retract_t)

	if not _build_pillars.is_empty():
		var half_r := maxf(1.25, _model_span * 0.56)
		var pillar_h := maxf(2.2, model_height * 1.05)
		for i in _build_pillars.size():
			var post := _build_pillars[i]
			if not is_instance_valid(post):
				continue
			var dir := _build_pillar_dirs[i]
			var r_cur := half_r + retract_t * 0.55
			var y_scale := maxf(0.04, 1.0 - retract_t * 0.96)
			post.scale = Vector3(1.0, y_scale, 1.0)
			post.position = Vector3(dir.x * r_cur, pillar_h * 0.5 * y_scale, dir.z * r_cur)

	if charge_orb != null:
		if raw_t >= 0.78 and _powered:
			var orb_t := clampf((raw_t - 0.78) / 0.22, 0.0, 1.0)
			charge_orb.visible = true
			charge_orb.scale = Vector3.ONE * lerpf(0.20, 1.0, orb_t)
		else:
			charge_orb.visible = false

func _step_build_animation(dt: float) -> void:
	if _build_manual_mode:
		_apply_build_pose(_build_progress)
		return
	_build_elapsed += dt
	var raw_t := clampf(_build_elapsed / maxf(0.01, _build_duration), 0.0, 1.0)
	_build_progress = raw_t
	_apply_build_pose(raw_t)
	if _build_elapsed >= _build_duration:
		_finish_build_animation()

func get_muzzle_world_pos() -> Vector3:
	if not _muzzle_nodes.is_empty():
		var mnode := _muzzle_nodes[_muzzle_cursor % _muzzle_nodes.size()]
		_muzzle_cursor = (_muzzle_cursor + 1) % _muzzle_nodes.size()
		if is_instance_valid(mnode) and mnode.is_inside_tree():
			return mnode.global_position
	if kind == "TESLA_COIL" or kind == "ENEMY_PRISM":
		return global_position + Vector3(0.0, model_height - 0.35, 0.0)
	return global_position + Vector3(0.0, model_height * 0.65, 0.0)

func set_house_color(col: Color) -> void:
	house_color = col
	_build_glow_color = col
	if _is_holo:
		return
	for m_raw in _shader_mats:
		var sm := m_raw as ShaderMaterial
		if sm != null:
			sm.set_shader_parameter("house_color", house_color)
			sm.set_shader_parameter("build_glow_color", Vector3(col.r, col.g, col.b))
	for m_raw in _ext_build_mats:
		var sm := m_raw as ShaderMaterial
		if sm != null:
			sm.set_shader_parameter("house_color", house_color)
			sm.set_shader_parameter("build_glow_color", Vector3(col.r, col.g, col.b))
	for smat in _scaffold_mats:
		if smat != null:
			smat.set_shader_parameter("house_color", house_color)
	if _build_scan_mat != null:
		_build_scan_mat.albedo_color = Color(col.r, col.g, col.b, 0.52)
		_build_scan_mat.emission = col

func get_house_color() -> Color:
	return house_color

func set_powered(p_on: bool) -> void:
	_powered = p_on
	if charge_orb != null:
		charge_orb.visible = _powered and not _build_active
	if not _powered:
		_charge_level = 0.0
		if _charge_ring != null:
			_charge_ring.visible = false
		if _tesla_charge_node != null:
			_tesla_charge_node.visible = false
		for gn in _attack_glow_nodes:
			gn.visible = false
	if _is_holo:
		return
	var pm := 1.0 if _powered else 0.50
	for m_raw in _shader_mats:
		var sm := m_raw as ShaderMaterial
		if sm != null:
			sm.set_shader_parameter("powered_mult", pm)

func trigger_hit_flash(duration: float = 0.08) -> void:
	_hit_flash_timer = maxf(_hit_flash_timer, minf(duration, 0.085))

func trigger_recoil(amount: float = 0.24) -> void:
	_recoil = maxf(_recoil, clampf(amount, 0.0, 1.0))
	trigger_attack_animation()

func set_holo_color(col: Color, alpha: float) -> void:
	for m_raw in _holo_mats:
		var m := m_raw as StandardMaterial3D
		if m != null:
			m.albedo_color = Color(col.r, col.g, col.b, clampf(alpha, 0.30, 0.78))
			m.emission = col
			m.emission_energy_multiplier = 1.15

func _step_native_animations(dt: float) -> void:
	if _is_holo or _build_active:
		return

	# 1. 攻击动画倒计时（哨戒炮 ATKA / 光谱塔 ATK / 磁暴爆发）
	if _attack_anim_timer > 0.0:
		_attack_anim_timer = maxf(0.0, _attack_anim_timer - dt)
		if _attack_anim_timer <= 0.0:
			_operator_clip_name = "idle"
			_operator_anim_time = 0.0

	# 2. 主骨架动画选择与推进
	var target_clip := ""
	var clip_loop := true
	if _attack_anim_timer > 0.0 and _anim_slots.has("attack"):
		target_clip = str(_anim_slots["attack"])
		clip_loop = false
		_operator_clip_name = "attack"
	elif _charge_level > 0.05 and _anim_slots.has("preattack"):
		target_clip = str(_anim_slots["preattack"])
		clip_loop = false
	elif _anim_slots.has("idle"):
		target_clip = str(_anim_slots["idle"])
		clip_loop = true
		_operator_clip_name = "idle"
	elif _anim_slots.has("bored"):
		target_clip = str(_anim_slots["bored"])
		clip_loop = true
		_operator_clip_name = "idle"

	var vis_pulse := 0.0
	if not target_clip.is_empty() and _anim_clips.has(target_clip):
		if _active_clip_name != target_clip:
			_active_clip_name = target_clip
			_active_clip_time = 0.0
		var speed_mult := 1.0 if (_powered or _operator_mesh != null) else 0.0
		var cdict: Dictionary = _anim_clips[target_clip]
		if target_clip == str(_anim_slots.get("preattack", "")) and _charge_level > 0.05:
			var dur := float(maxi(1, int(cdict.get("frames", 41)) - 1)) / maxf(1.0, float(cdict.get("fps", 30.0)))
			_active_clip_time = _charge_level * dur
		else:
			_active_clip_time += dt * speed_mult
		# 主蒙皮建筑或带原版蒙皮操炮手的防御塔（sb_sentry）均真实驱动 Skeleton3D
		var skel_to_drive: Skeleton3D = skeleton if (_uses_skinned_main or _operator_mesh != null or _turret_bone < 0) else null
		var sampled := _apply_clip_to_skeleton(skel_to_drive, _bone_rests, cdict, _active_clip_time, clip_loop)
		if bool(sampled.has_vis):
			vis_pulse = float(sampled.vis_avg)

	# 3. 推进所有独立动态子件（door / gag / arm）
	for slot_key in _extra_modules.keys():
		var mod: Dictionary = _extra_modules[slot_key]
		if bool(mod.get("fx_additive", false)):
			continue
		if not bool(mod.get("playing", false)):
			continue
		var cdict: Dictionary = mod.get("clip", {})
		var skel: Skeleton3D = mod.get("skeleton", null)
		if cdict.is_empty() or skel == null:
			continue
		var is_loop := bool(mod.get("loop", false))
		var speed := 1.0 if (_powered or not is_loop) else 0.0
		mod.time = float(mod.time) + dt * speed
		var dur := float(maxi(1, int(cdict.get("frames", 30)) - 1)) / maxf(1.0, float(cdict.get("fps", 30.0)))
		if not is_loop and float(mod.time) >= dur:
			mod.time = 0.0
			mod.playing = false
			_apply_clip_to_skeleton(skel, mod.rests, cdict, 0.0, false)
		else:
			_apply_clip_to_skeleton(skel, mod.rests, cdict, float(mod.time), is_loop)

	# 4. 光谱塔原版 ATTACKGLOW + PATK/ATK 聚能发光与磁暴线圈原版 SSBaseDefenseAdvanced_Charge 充能电弧壳
	var atk_flash := clampf(_attack_anim_timer / maxf(0.05, _attack_anim_duration), 0.0, 1.0)
	var energy_level := maxf(_charge_level, maxf(atk_flash, vis_pulse)) if _powered else 0.0

	if not _attack_glow_nodes.is_empty():
		var show_glow := energy_level > 0.05 and _powered
		for i in _attack_glow_nodes.size():
			var gn := _attack_glow_nodes[i]
			gn.visible = show_glow
			if show_glow and i < _attack_glow_mats.size():
				var gmat := _attack_glow_mats[i]
				gmat.set_shader_parameter("alpha_mult", clampf(energy_level * 1.15, 0.0, 1.0))
				gmat.set_shader_parameter("intensity", lerpf(1.8, 4.2, energy_level))
				var gc := house_color.lerp(Color(0.85, 0.96, 1.0), 0.55)
				gmat.set_shader_parameter("tint_color", Color(gc.r, gc.g, gc.b, 1.0))

	if _tesla_charge_node != null:
		var show_tesla := energy_level > 0.05 and _powered
		_tesla_charge_node.visible = show_tesla
		if show_tesla:
			_tesla_charge_node.rotation.y += dt * lerpf(2.8, 9.5, energy_level)
			var sc_t := lerpf(0.72, 1.16, energy_level)
			_tesla_charge_node.scale = Vector3(sc_t, lerpf(0.60, 1.12, energy_level), sc_t)
			for tmat in _tesla_charge_mats:
				tmat.set_shader_parameter("alpha_mult", clampf(energy_level * 1.15, 0.0, 1.0))
				tmat.set_shader_parameter("intensity", lerpf(2.0, 4.8, energy_level))

	if _charge_ring != null and _charge_ring_mat != null:
		var show_ring := energy_level > 0.08 and _powered
		_charge_ring.visible = show_ring
		if show_ring:
			var r_sc := lerpf(1.65, 0.52, _charge_level) if _charge_level > 0.08 else lerpf(0.65, 1.85, 1.0 - atk_flash)
			_charge_ring.scale = Vector3.ONE * r_sc
			_charge_ring.rotation.y += dt * 5.2
			_charge_ring.rotation.x = sin(_anim_clock * 6.5) * 0.35
			_charge_ring_mat.albedo_color.a = clampf(energy_level * 0.92, 0.0, 0.95)
			_charge_ring_mat.emission_energy_multiplier = lerpf(2.2, 5.4, energy_level)

func update_pose(dt: float, aim_dir: Vector3 = Vector3(0, 0, -1), pitch_rad: float = 0.0) -> void:
	_anim_clock += dt
	if _build_active:
		_step_build_animation(dt)
	else:
		_step_native_animations(dt)

	if not _is_holo and _hit_flash_timer > 0.0:
		_hit_flash_timer = maxf(0.0, _hit_flash_timer - dt)
		var f := pow(clampf(_hit_flash_timer / 0.085, 0.0, 1.0), 1.6)
		for m_raw in _shader_mats:
			var sm := m_raw as ShaderMaterial
			if sm != null:
				sm.set_shader_parameter("hit_flash", f)
		for m_raw in _ext_build_mats:
			var sm := m_raw as ShaderMaterial
			if sm != null:
				sm.set_shader_parameter("hit_flash", f)
	elif not _is_holo:
		for m_raw in _shader_mats:
			var sm := m_raw as ShaderMaterial
			if sm != null and float(sm.get_shader_parameter("hit_flash")) > 0.0:
				sm.set_shader_parameter("hit_flash", 0.0)
		for m_raw in _ext_build_mats:
			var sm := m_raw as ShaderMaterial
			if sm != null and float(sm.get_shader_parameter("hit_flash")) > 0.0:
				sm.set_shader_parameter("hit_flash", 0.0)

	if _recoil > 0.0:
		_recoil = maxf(0.0, _recoil - dt * 3.8)

	var flat := Vector3(aim_dir.x, 0.0, aim_dir.z)
	if flat.length_squared() > 0.0004:
		var target_yaw := atan2(-flat.z, flat.x)
		_turret_yaw = target_yaw if dt >= 0.99 else lerp_angle(_turret_yaw, target_yaw, minf(1.0, dt * 12.0))
	var clamped_pitch := clampf(pitch_rad, -0.35, 1.05)
	if _build_active:
		var deploy_t := clampf((_build_progress - 0.35) / 0.55, 0.0, 1.0)
		clamped_pitch = lerpf(-0.30, clamped_pitch, deploy_t)
	_barrel_pitch = clamped_pitch if dt >= 0.99 else lerpf(_barrel_pitch, clamped_pitch, minf(1.0, dt * 10.0))

	# 哨戒炮开火 ATKA 高频机械微震动叠加（保持主瞄准精度同时展现枪管震颤）
	var fire_jitter := 0.0
	if kind == "SENTRY" and _attack_anim_timer > 0.0 and not _build_active:
		fire_jitter = sin(_anim_clock * 52.0) * 0.025 * clampf(_attack_anim_timer / 0.35, 0.0, 1.0)

	if turret_pivot != null:
		turret_pivot.rotation.y = _turret_yaw
	if pitch_pivot != null:
		pitch_pivot.rotation.z = _barrel_pitch + fire_jitter
	if recoil_holder != null:
		recoil_holder.position.x = -_recoil * _recoil_units
	elif _rotates_whole and rig_holder != null:
		rotation.y = _turret_yaw

	if _turret_bone >= 0 and skeleton != null and _turret_bone < _bone_rests.size() and not _build_active:
		var yaw_q := Quaternion(Vector3.UP, _turret_yaw)
		skeleton.set_bone_pose_rotation(_turret_bone, (yaw_q * _bone_rests[_turret_bone].basis.get_rotation_quaternion()).normalized())
		if _pitch_bone >= 0 and _pitch_bone < _bone_rests.size():
			var pitch_q := Quaternion(Vector3.BACK, _barrel_pitch + fire_jitter)
			skeleton.set_bone_pose_rotation(_pitch_bone, (_bone_rests[_pitch_bone].basis.get_rotation_quaternion() * pitch_q).normalized())
		skeleton.force_update_all_bone_transforms()

	if charge_orb != null and _powered and not _build_active:
		var boost := maxf(_charge_level, clampf(_attack_anim_timer / maxf(0.05, _attack_anim_duration), 0.0, 1.0))
		var pulse := (1.0 + boost * 0.65) + sin(_anim_clock * lerpf(7.5, 22.0, boost)) * (0.10 + boost * 0.12)
		charge_orb.scale = Vector3.ONE * pulse
		var omat := charge_orb.material_override as StandardMaterial3D
		if omat != null:
			var base_em := 1.75 if kind == "ENEMY_PRISM" else 1.55
			omat.emission_energy_multiplier = lerpf(base_em, base_em * 2.4, boost)
