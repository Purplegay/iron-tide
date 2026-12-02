class_name ChroniclesFxPool
extends Node3D
## 3D 战斗全武器弹道与真·红警立体复合爆炸特效管理：
##   - 分级立体复合爆炸（原版 RA2 爆炸序列帧动画 + 瞬态 OmniLight3D 爆闪 + 翻滚黑烟柱 + 抛物线重力火星碎片 + 冲击波 + 地面焦黑弹坑 + 建筑连锁殉爆）
##   - 真实高速飞行曳光弹丸、坦克重炮穿甲弹（带 warhead）、实体火箭弹、起义迫击炮摩托 3D 燃烧瓶 [G]（原版 SUMOLOTOV + FX_Soviet_MolCocktailBIGHit + 地面残火灼烧）
##   - 防空高射炮黑烟空爆、磁暴锯齿闪电、光棱双层激光、幻影热能、狙击穿透、超时空波纹

signal rocket_impacted(pos: Vector3, radius: float, damage: float, warhead: String)
signal shell_impacted(pos: Vector3, radius: float, damage: float, friendly: bool, warhead: String)
signal grenade_exploded(pos: Vector3, radius: float, damage: float)
signal molotov_burn_tick(pos: Vector3, radius: float, damage: float)
signal danmaku_hit_player(pos: Vector3, src_pos: Vector3, damage: float, warhead: String)
signal danmaku_hit_friendly(pos: Vector3, damage: float, warhead: String)
signal danmaku_hit_enemy(pos: Vector3, damage: float, warhead: String)
signal boss_hazard_detonated(pos: Vector3, radius: float, damage: float, warhead: String)
signal boss_shockwave_reached_player(origin: Vector3, ring_height: float, damage: float, warhead: String)
signal boss_shockwave_hit_friendly(pos: Vector3, damage: float, warhead: String)

const FX_SPRITE_SHADER := preload("res://shaders/tps_fx_sprite.gdshader")
const FX_SPRITE_ALPHA_SHADER := preload("res://shaders/tps_fx_sprite_alpha.gdshader")
const SMOKE_SHADER := preload("res://shaders/tps_smoke_billboard.gdshader")
const RA3_BEAM_SHADER := preload("res://shaders/tps_ra3_beam_fx.gdshader")
const RA3_FX_ROOT := "res://assets/ra3/chronicles_animated/_fx/"
const UPRISING_FX_ROOT := "res://assets/ra3/expansion/fx/"
const RA3_GUNSHIP_MATERIAL := preload("res://scripts/units/ra3_gunship_material.gd")
const RA3_EXPANSION_FX_SHADER := preload("res://shaders/ra3_expansion_fx.gdshader")

const MOLOTOV_ROOT := "res://assets/ra3/uprising_molotov/"
const MOLOTOV_MODEL_PATH := MOLOTOV_ROOT + "model/skin.json"
const MOLOTOV_TEX_PATH := MOLOTOV_ROOT + "model/SUAntiInfantryInfantry.png"
const MOLOTOV_AUDIO_MANIFEST := MOLOTOV_ROOT + "audio_manifest.json"
const MOLOTOV_FX_FIRE_SCROLL := MOLOTOV_ROOT + "fx/FXFireScroll.png"
const MOLOTOV_FX_FIRE01 := MOLOTOV_ROOT + "fx/FXFire01.png"
const MOLOTOV_FX_FIRE02 := MOLOTOV_ROOT + "fx/FXFire02.png"
const MOLOTOV_FX_EMBERS := MOLOTOV_ROOT + "fx/FXEmbersLight.png"
const MOLOTOV_TARGET_HEIGHT := 0.56

static var _molotov_mesh_cache: Dictionary = {}
static var _molotov_fx_tex_cache: Dictionary = {}
static var _molotov_audio_cache: Dictionary = {}
static var _ra3_fx_tex_cache: Dictionary = {}
static var _uprising_fx_cache: Dictionary = {}
static var _danmaku_core_mesh: SphereMesh = null
static var _danmaku_halo_mesh: SphereMesh = null
static var _hazard_fill_mesh: CylinderMesh = null
static var _hazard_beam_mesh: CylinderMesh = null

var ground_height_fn: Callable = Callable()

var _tracers: Array = []        # [{node, ttl, max_ttl, base_alpha, mat}]
var _ra3_beams: Array = []      # [{node, ttl, max_ttl, base_alpha, mat}]（RA3 建筑原版贴图流动光束/电弧带）
var _ra3_quads: Array = []      # [{node, ttl, max_ttl, base_scale, grow, rise, mat}]（RA3 建筑原版炮口星焰/爆闪贴图）
var _collapses: Array = []      # Array[ChroniclesRa3StructureCollapse]（RA3 12 座建筑原版 *_COL 物理坍塌碎块）
var _bolts: Array = []          # [{node, from, to, dir, speed, dist, traveled, arc_h, hit_col, hit_scale, impact_anim, impact_size, impact_add}]
var _electric_bolts: Array = [] # [{root, segments, from, to, ttl, max_ttl, reshape_cd, color_main, color_core}]
var _rad_beams: Array = []      # [{root, rings, ttl, max_ttl, mat}]
var _rings: Array = []          # [{node, ttl, max_ttl, max_radius, mat}]
var _puffs: Array = []          # [{node, ttl, max_ttl, base_scale, rise_speed, mat}]
var _sparks: Array = []         # [{node, vel, ttl, max_ttl, mat}]
var _lights: Array = []         # [{node, ttl, max_ttl, base_energy}]
var _anim_sprites: Array = []   # [{node, mat, anim, age, fps, count, rise}]
var _grid_sprites: Array = []   # [{node, mat, age, delay, fps, cols, rows, count, rise, grow, base_scale, alpha_peak}]
var _fire_zones: Array = []     # [{pos, radius, ttl, max_ttl, tick_cd, burn_dps, flames, light, smoke_cd}]
var _scorches: Array = []       # [{node, ttl, max_ttl, mat}]
var _delayed_blasts: Array = [] # [{timer, pos, tier, radius}]
var _rockets: Array = []        # [{node, vel, damage, ttl, smoke_cd, trail_cd, prev_trail_pos, friendly, radius, is_shell, warhead, dragon_anim, dragon_mat}]
var _grenades: Array = []       # [{node, spin_node, flame_node, flame_mat, flame_age, vel, damage, radius, ttl, smoke_cd, spin_axis}]
var _danmaku_orbs: Array = []   # [{node, fx_node, fx_mat, fx_style, vel, radius, damage, warhead, ttl, age, src_pos, color, spin_speed}]（起义 3D 中子球/质子重炮弹可躲避弹幕）
var _hazard_zones: Array = []   # [{node, fill_node, beam_node, outer_mat, fill_mat, beam_mat, pos, radius, ttl, max_ttl, damage, warhead, color}]（定点红圈天基危机）
var _shockwaves: Array = []     # [{node, sw_node, ground_node, sw_mat, ground_mat, edge_mat, origin, radius, max_radius, speed, ring_height, damage, warhead, age, player_checked, hit_friendlies}]（起义原版质子冲击波环）
var _uprising_bursts: Array = [] # [{node, core_node, core_mat, ring_node, ring_mat, age, ttl, max_ttl, start_radius, max_radius}]（起义质子爆裂球核瞬态演出）
var _sfx_players: Array[AudioStreamPlayer] = []
var _sfx_cursor: int = 0

var fx_spawn_counts: Dictionary = {}
var ra2_anim_counts: Dictionary = {}

func _ground_y_at(pos: Vector3) -> float:
	if ground_height_fn.is_valid():
		return float(ground_height_fn.call(pos.x, pos.z))
	return 0.0

func _take_molotov_sfx_player() -> AudioStreamPlayer:
	if _sfx_players.size() < 6:
		var p := AudioStreamPlayer.new()
		p.bus = &"UnitSfx" if AudioServer.get_bus_index(&"UnitSfx") >= 0 else &"Master"
		add_child(p)
		_sfx_players.append(p)
		return p
	var p := _sfx_players[_sfx_cursor % _sfx_players.size()]
	_sfx_cursor = (_sfx_cursor + 1) % _sfx_players.size()
	return p

static func _load_molotov_fx_tex(path: String) -> Texture2D:
	if _molotov_fx_tex_cache.has(path):
		return _molotov_fx_tex_cache[path] as Texture2D
	var tex: Texture2D = null
	if ResourceLoader.exists(path):
		tex = load(path) as Texture2D
	_molotov_fx_tex_cache[path] = tex
	return tex

static func _load_ra3_fx_tex(filename: String) -> Texture2D:
	if _ra3_fx_tex_cache.has(filename):
		return _ra3_fx_tex_cache[filename] as Texture2D
	var p := filename if filename.begins_with("res://") else (RA3_FX_ROOT + filename)
	var tex: Texture2D = load(p) as Texture2D if ResourceLoader.exists(p) else null
	_ra3_fx_tex_cache[filename] = tex
	return tex

static func _load_molotov_audio() -> Dictionary:
	if not _molotov_audio_cache.is_empty():
		return _molotov_audio_cache
	var out := {"throw": [], "explosion": []}
	if FileAccess.file_exists(MOLOTOV_AUDIO_MANIFEST):
		var parsed = JSON.parse_string(FileAccess.get_file_as_string(MOLOTOV_AUDIO_MANIFEST))
		if parsed is Dictionary:
			for key in ["throw", "explosion"]:
				var arr: Array = []
				for row_raw in parsed.get(key, []):
					if row_raw is Dictionary:
						var p := str(row_raw.get("path", ""))
						if not p.is_empty() and ResourceLoader.exists(p):
							var s := load(p) as AudioStream
							if s != null:
								arr.append(s)
				out[key] = arr
	_molotov_audio_cache = out
	return _molotov_audio_cache

## 播放起义原版燃烧瓶投掷音效（SOV_Conscript_MolotovCocktailThrow，PitchShift -5%..+5%）
func play_molotov_throw_sfx() -> bool:
	_record_fx("molotov_throw_sfx")
	var bank := _load_molotov_audio()
	var clips: Array = bank.get("throw", [])
	if clips.is_empty():
		return Ra2Sfx.play("ConscriptAttack", Vector2.INF)
	var p := _take_molotov_sfx_player()
	p.stream = clips[randi() % clips.size()] as AudioStream
	p.pitch_scale = randf_range(0.95, 1.05)
	p.volume_db = -3.0
	p.play()
	return true

## 播放起义原版燃烧瓶爆燃音效（SOV_Conscript_MolotovCocktailExplosion，PitchShift +60%..+70%）
func play_molotov_explosion_sfx() -> bool:
	_record_fx("molotov_explosion_sfx")
	var bank := _load_molotov_audio()
	var clips: Array = bank.get("explosion", [])
	if clips.is_empty():
		return Ra2Sfx.play("Explosion13", Vector2.INF)
	var p := _take_molotov_sfx_player()
	p.stream = clips[randi() % clips.size()] as AudioStream
	p.pitch_scale = randf_range(1.60, 1.70)
	p.volume_db = -2.0
	p.play()
	return true

## 懒加载并缓存《红警3：起义时刻》原版 3D 燃烧瓶网格（SUMOLOTOV）与玻璃高光材质
static func _load_molotov_model() -> Dictionary:
	if not _molotov_mesh_cache.is_empty():
		return _molotov_mesh_cache
	if not FileAccess.file_exists(MOLOTOV_MODEL_PATH):
		return {}
	var parsed = JSON.parse_string(FileAccess.get_file_as_string(MOLOTOV_MODEL_PATH))
	if not (parsed is Dictionary):
		return {}
	var meshes_raw: Array = parsed.get("meshes", [])
	if meshes_raw.is_empty():
		return {}
	var part: Dictionary = meshes_raw[0]
	var v_raw: Array = part.get("vertices", [])
	var n_raw: Array = part.get("normals", [])
	var uv_raw: Array = part.get("uv", [])
	var idx_raw: Array = part.get("indices", [])
	if v_raw.is_empty() or idx_raw.is_empty():
		return {}

	var verts := PackedVector3Array()
	var norms := PackedVector3Array()
	var uvs := PackedVector2Array()
	var aabb := AABB()
	var first := true
	for i in range(0, v_raw.size(), 3):
		var v := Vector3(float(v_raw[i]), float(v_raw[i + 1]), float(v_raw[i + 2]))
		verts.append(v)
		if first:
			aabb = AABB(v, Vector3.ZERO)
			first = false
		else:
			aabb = aabb.expand(v)
		if i + 2 < n_raw.size():
			norms.append(Vector3(float(n_raw[i]), float(n_raw[i + 1]), float(n_raw[i + 2])).normalized())
		else:
			norms.append(Vector3.UP)
	for i in range(0, uv_raw.size(), 2):
		uvs.append(Vector2(float(uv_raw[i]), float(uv_raw[i + 1])))
	var indices := PackedInt32Array()
	for i in range(0, idx_raw.size(), 3):
		indices.append_array([int(idx_raw[i]), int(idx_raw[i + 2]), int(idx_raw[i + 1])])

	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = norms
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_INDEX] = indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)

	# 原版墨绿玻璃伏特加燃烧瓶材质（注意原版 Alpha 通道为 HouseColor 遮罩而非透明镂空，必须不透明渲染并做玻璃高光优化）
	var mat := StandardMaterial3D.new()
	if ResourceLoader.exists(MOLOTOV_TEX_PATH):
		mat.albedo_texture = load(MOLOTOV_TEX_PATH) as Texture2D
	mat.transparency = BaseMaterial3D.TRANSPARENCY_DISABLED
	mat.cull_mode = BaseMaterial3D.CULL_BACK
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	mat.albedo_color = Color(1.45, 1.32, 1.15)
	mat.roughness = 0.20
	mat.metallic = 0.14
	mat.metallic_specular = 0.85
	mat.emission_enabled = true
	mat.emission = Color(0.55, 0.24, 0.06)
	mat.emission_energy_multiplier = 0.45

	var sc := MOLOTOV_TARGET_HEIGHT / maxf(0.01, aabb.size.y)
	var center := aabb.position + aabb.size * 0.5
	# 瓶口火焰挂点（严格源自原版 SUMOLOTOV 骨骼 FXBone01 顶部位置）
	var neck_local := Vector3(0.0, (aabb.position.y + aabb.size.y - center.y) * sc, 0.0)
	var bones_arr: Array = parsed.get("bones", [])
	if bones_arr.size() >= 3:
		var b1: Dictionary = bones_arr[1]
		var b2: Dictionary = bones_arr[2]
		var p1: Array = b1.get("position", [0.0, 0.0, 0.0])
		var p2: Array = b2.get("position", [0.0, 2.89, 0.0])
		var fx_world := Vector3(float(p1[0]) + float(p2[0]), float(p1[1]) + float(p2[1]), float(p1[2]) + float(p2[2]))
		neck_local = (fx_world - center) * sc

	_molotov_mesh_cache = {
		"mesh": mesh,
		"mat": mat,
		"scale": sc,
		"center": center,
		"neck_local": neck_local,
		"aabb": aabb,
	}
	return _molotov_mesh_cache

static func _set_grid_uv(mat: ShaderMaterial, frame: int, cols: int, rows: int) -> void:
	var c := frame % cols
	var r := int(frame / cols) % rows
	var inv_c := 1.0 / float(cols)
	var inv_r := 1.0 / float(rows)
	mat.set_shader_parameter("region_uv", Vector4(float(c) * inv_c, float(r) * inv_r, inv_c, inv_r))

## 播放起义原生规则网格序列帧特效（FXFire01 6x6 / FXFire02 6x6 / FXFireScroll 4x4 / FXEmbersLight 2x2）
func spawn_grid_fx_billboard(
	tex_path: String,
	pos: Vector3,
	cols: int,
	rows: int,
	world_size: float = 3.2,
	additive: bool = true,
	fps: float = 24.0,
	tint: Color = Color.WHITE,
	brightness: float = 1.65,
	rise_speed: float = 0.0,
	grow_rate: float = 0.0,
	delay: float = 0.0
) -> bool:
	var tex := _load_molotov_fx_tex(tex_path)
	if tex == null:
		return false
	var mi := MeshInstance3D.new()
	var qm := QuadMesh.new()
	qm.size = Vector2(world_size, world_size)
	mi.mesh = qm
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var mat := ShaderMaterial.new()
	mat.shader = FX_SPRITE_SHADER if additive else FX_SPRITE_ALPHA_SHADER
	mat.set_shader_parameter("tex", tex)
	mat.set_shader_parameter("brightness", brightness)
	mat.set_shader_parameter("alpha_mult", 1.0)
	mat.set_shader_parameter("tint", tint)
	_set_grid_uv(mat, 0, cols, rows)
	mi.material_override = mat
	mi.visible = delay <= 0.0
	add_child(mi)
	mi.global_position = pos
	_grid_sprites.append({
		"node": mi,
		"mat": mat,
		"age": 0.0,
		"delay": delay,
		"fps": fps,
		"cols": cols,
		"rows": rows,
		"count": cols * rows,
		"rise": rise_speed,
		"grow": grow_rate,
		"base_scale": 1.0,
		"alpha_peak": tint.a,
	})
	return true

func _record_fx(style: String) -> void:
	fx_spawn_counts[style] = int(fx_spawn_counts.get(style, 0)) + 1

func _record_ra2_anim(anim_id: String) -> void:
	var key := anim_id.to_upper()
	ra2_anim_counts[key] = int(ra2_anim_counts.get(key, 0)) + 1

static func _quad_size_for_ra2_anim(anim: Dictionary, world_size: float) -> Vector2:
	var cell: Vector2 = anim.get("cell", Vector2.ZERO)
	if cell.x > 0.5 and cell.y > 0.5:
		var m := maxf(cell.x, cell.y)
		return Vector2(world_size * (cell.x / m), world_size * (cell.y / m))
	return Vector2(world_size, world_size)

## 播放原版 RA2 序列帧特效（additive=true 走发光叠色，additive=false 走 Alpha 混合用于黑烟/尘土/弹体）
func spawn_ra2_fx_billboard(
	anim_id: String,
	pos: Vector3,
	world_size: float = 3.2,
	additive: bool = true,
	fps_override: float = 0.0,
	tint: Color = Color.WHITE,
	brightness_override: float = -1.0,
	rise_speed: float = 0.0
) -> bool:
	var anim: Dictionary = RA2Art.fx(anim_id)
	if anim.is_empty():
		return false
	var tex: Texture2D = anim.get("tex", null)
	if tex == null:
		return false
	_record_ra2_anim(anim_id)
	var mi := MeshInstance3D.new()
	var qm := QuadMesh.new()
	qm.size = _quad_size_for_ra2_anim(anim, world_size)
	mi.mesh = qm
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var mat := ShaderMaterial.new()
	mat.shader = FX_SPRITE_SHADER if additive else FX_SPRITE_ALPHA_SHADER
	mat.set_shader_parameter("tex", tex)
	var bright := brightness_override if brightness_override > 0.0 else (1.75 if additive else 1.08)
	mat.set_shader_parameter("brightness", bright)
	mat.set_shader_parameter("alpha_mult", 1.0)
	mat.set_shader_parameter("tint", tint)
	mi.material_override = mat
	add_child(mi)
	mi.global_position = pos

	var count := maxi(1, int(anim.get("count", 1)))
	var fps := fps_override if fps_override > 0.0 else maxf(14.0, float(anim.get("fps", 15.0)))
	_apply_fx_frame(mat, anim, 0)
	_anim_sprites.append({
		"node": mi,
		"mat": mat,
		"anim": anim,
		"age": 0.0,
		"fps": fps,
		"count": count,
		"rise": rise_speed,
	})
	return true

## 创建静态/单帧可动态换帧的 RA2 SHP 公告板（用于 120MM 炮弹、DRAGON 32 向导弹等原版实弹贴图）
func _create_ra2_sprite_billboard(anim_id: String, world_size: float, additive: bool = false, tint: Color = Color.WHITE, brightness: float = 1.15) -> Dictionary:
	var anim: Dictionary = RA2Art.fx(anim_id)
	if anim.is_empty():
		return {}
	var tex: Texture2D = anim.get("tex", null)
	if tex == null:
		return {}
	_record_ra2_anim(anim_id)
	var mi := MeshInstance3D.new()
	var qm := QuadMesh.new()
	qm.size = _quad_size_for_ra2_anim(anim, world_size)
	mi.mesh = qm
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var mat := ShaderMaterial.new()
	mat.shader = FX_SPRITE_SHADER if additive else FX_SPRITE_ALPHA_SHADER
	mat.set_shader_parameter("tex", tex)
	mat.set_shader_parameter("brightness", brightness)
	mat.set_shader_parameter("alpha_mult", 1.0)
	mat.set_shader_parameter("tint", tint)
	_apply_fx_frame(mat, anim, 0)
	mi.material_override = mat
	return {"node": mi, "mat": mat, "anim": anim}

## 根据 3D 水平方向挑选 RA2 原版 8 方向机枪枪口火焰（MGUN-N..NW）
func _spawn_mgun_muzzle(pos: Vector3, dir: Vector3, world_size: float = 0.72, tint: Color = Color(1.0, 0.94, 0.78)) -> void:
	const MGUN_DIRS := ["MGUN-N", "MGUN-NE", "MGUN-E", "MGUN-SE", "MGUN-S", "MGUN-SW", "MGUN-W", "MGUN-NW"]
	var flat := Vector2(dir.x, -dir.z)
	var idx := 0
	if flat.length_squared() > 0.0001:
		# 0 = 北 (-Z)，顺时针每 45° 一格
		var ang := atan2(flat.x, flat.y)
		idx = posmod(int(round(ang / (TAU / 8.0))), 8)
	if not spawn_ra2_fx_billboard(MGUN_DIRS[idx], pos, world_size, true, 24.0, tint, 1.85):
		spawn_muzzle_flash(pos, Color(tint.r, tint.g * 0.88, tint.b * 0.55), world_size * 0.55)

## 计算 DRAGON 32 方向导弹在当前 3D 摄像机平面上的原版 SHP 帧号（0=上/北，逆时针 8=左，16=下，24=右）
func _dragon_frame_for_dir(vel: Vector3) -> int:
	if vel.length_squared() < 0.0001:
		return 0
	var cam := get_viewport().get_camera_3d() if get_viewport() != null else null
	var sx := vel.x
	var sy := -vel.z
	if cam != null:
		var right := cam.global_transform.basis.x
		var up := cam.global_transform.basis.y
		sx = vel.dot(right)
		sy = vel.dot(up)
	if absf(sx) < 0.0001 and absf(sy) < 0.0001:
		return 0
	# 原版 DRAGON.SHP：帧 0 朝上(屏幕北)，帧 8 朝左(西)，帧 16 朝下(南)，帧 24 朝右(东)
	var ang := atan2(-sx, sy) # 0=上，+PI/2=左，PI=下，-PI/2=右
	return posmod(int(round(ang * 32.0 / TAU)), 32)

func _apply_fx_frame(mat: ShaderMaterial, anim: Dictionary, frame: int) -> void:
	var tex: Texture2D = anim.get("tex", null)
	if tex == null:
		return
	var tw := maxf(1.0, float(tex.get_width()))
	var th := maxf(1.0, float(tex.get_height()))
	var r: Rect2 = RA2Art.fx_rect(anim, frame)
	if not r.has_area():
		return
	mat.set_shader_parameter("region_uv", Vector4(
		r.position.x / tw,
		r.position.y / th,
		r.size.x / tw,
		r.size.y / th
	))

## 瞬态 3D 爆炸点光源（上限 2 盏循环复用，避免团战爆闪击穿 OpenGL 8 光源红线触发全屏 Multi-Pass）
const MAX_ACTIVE_FLASH_LIGHTS := 2

func spawn_flash_light(pos: Vector3, color: Color, energy: float = 2.6, range_m: float = 11.0, duration: float = 0.28) -> void:
	# 清理已失效节点并统计当前活跃爆闪光
	var reusable_idx := -1
	var min_ttl := INF
	for i in range(_lights.size() - 1, -1, -1):
		var lt: Dictionary = _lights[i]
		if not is_instance_valid(lt.get("node")):
			_lights.remove_at(i)
			continue
		var cur_ttl := float(lt.get("ttl", 0.0))
		if cur_ttl < min_ttl:
			min_ttl = cur_ttl
			reusable_idx = i
	if _lights.size() >= MAX_ACTIVE_FLASH_LIGHTS and reusable_idx >= 0:
		var slot: Dictionary = _lights[reusable_idx]
		var l_reuse := slot.node as OmniLight3D
		l_reuse.global_position = pos
		l_reuse.light_color = color
		l_reuse.light_energy = energy
		l_reuse.omni_range = range_m
		slot.ttl = duration
		slot.max_ttl = duration
		slot.base_energy = energy
		return
	var l := OmniLight3D.new()
	l.light_color = color
	l.light_energy = energy
	l.omni_range = range_m
	l.omni_attenuation = 1.85
	l.shadow_enabled = false
	add_child(l)
	l.global_position = pos
	_lights.append({
		"node": l,
		"ttl": duration,
		"max_ttl": duration,
		"base_energy": energy,
	})

## 抛物线重力飞溅火星与炽热碎块
func spawn_sparks_burst(pos: Vector3, count: int = 10, color: Color = Color(1.0, 0.74, 0.24), speed_min: float = 5.5, speed_max: float = 14.0, ttl_max: float = 0.65) -> void:
	for _i in count:
		var mi := MeshInstance3D.new()
		var bm := BoxMesh.new()
		var sz := randf_range(0.06, 0.14)
		bm.size = Vector3(sz, sz, sz * 2.4)
		mi.mesh = bm
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var mat := StandardMaterial3D.new()
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.albedo_color = color
		mat.emission_enabled = true
		mat.emission = color
		mat.emission_energy_multiplier = 1.85
		mi.material_override = mat
		add_child(mi)
		mi.global_position = pos + Vector3(randf_range(-0.25, 0.25), randf_range(0.0, 0.35), randf_range(-0.25, 0.25))
		var ang := randf() * TAU
		var spd := randf_range(speed_min, speed_max)
		var vel := Vector3(cos(ang) * spd, randf_range(3.5, speed_max * 0.85), sin(ang) * spd)
		var life := randf_range(ttl_max * 0.45, ttl_max)
		_sparks.append({
			"node": mi,
			"vel": vel,
			"ttl": life,
			"max_ttl": life,
			"mat": mat,
		})

## 地面焦黑弹坑贴花（爆炸留痕，缓慢淡出）
func spawn_scorch(pos: Vector3, radius: float = 2.0, duration: float = 14.0) -> void:
	if _scorches.size() >= 28:
		var old: Dictionary = _scorches[0]
		if is_instance_valid(old.get("node")):
			(old.get("node") as Node).queue_free()
		_scorches.remove_at(0)
	var mi := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = radius
	cm.bottom_radius = radius
	cm.height = 0.025
	cm.radial_segments = 16
	mi.mesh = cm
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color = Color(0.07, 0.06, 0.06, 0.72)
	mi.material_override = mat
	add_child(mi)
	mi.global_position = Vector3(pos.x, _ground_y_at(pos) + 0.035, pos.z)
	_scorches.append({
		"node": mi,
		"ttl": duration,
		"max_ttl": duration,
		"mat": mat,
	})

## 分级立体复合红警爆炸主入口：
##   tier = "flak" | "flak_ground" | "ap_shell" | "he_missile" | "small" | "medium" | "large" | "structure"
func spawn_explosion(pos: Vector3, tier: String = "medium", radius: float = 3.6) -> void:
	_record_fx("explosion")
	_record_fx("explosion_" + tier)
	match tier:
		"flak":
			# 原版 FlakWH / FlakGuyWH：AnimList=SMKPUFF（20 帧浓黑防空空爆烟团）+ 核心破片微爆闪
			if not spawn_ra2_fx_billboard("SMKPUFF", pos, 2.75, false, 18.0, Color.WHITE, 1.0, 0.45):
				spawn_puff(pos, Color(0.11, 0.11, 0.13, 0.94), 1.9, 0.62, 0.6)
			spawn_ra2_fx_billboard("S_CLSN16", pos, 1.35, true, 24.0, Color(1.0, 0.86, 0.52), 1.65)
			spawn_sparks_burst(pos, 4, Color(1.0, 0.68, 0.22), 3.6, 8.2, 0.28)
		"flak_ground":
			# 原版 FlakTWH（防空兵/防空车对地）：AnimList=HTRKPUFF（15 帧灰黑爆裂烟）
			if not spawn_ra2_fx_billboard("HTRKPUFF", pos + Vector3(0.0, 0.45, 0.0), 2.35, false, 18.0, Color.WHITE, 1.05, 0.55):
				spawn_puff(pos + Vector3(0.0, 0.4, 0.0), Color(0.18, 0.18, 0.20, 0.88), 1.65, 0.55, 0.7)
			spawn_ra2_fx_billboard("S_CLSN16", pos + Vector3(0.0, 0.35, 0.0), 1.15, true, 22.0)
			spawn_sparks_burst(pos + Vector3(0.0, 0.25, 0.0), 4, Color(1.0, 0.72, 0.28), 3.5, 7.8, 0.30)
		"ap_shell":
			# 原版 AP 穿甲炮弹（灰熊 105mm / 犀牛 120mm）：AnimList=S_CLSN16, S_CLSN22 + 灰烟 + 焦黑小弹坑
			var ap_anim := "S_CLSN22" if randf() < 0.65 else "S_CLSN16"
			if not spawn_ra2_fx_billboard(ap_anim, pos + Vector3(0.0, 0.75, 0.0), 3.1, true, 18.0):
				spawn_puff(pos + Vector3(0.0, 0.6, 0.0), Color(1.0, 0.58, 0.18, 0.94), 1.8, 0.42, 0.9)
			spawn_ra2_fx_billboard("XGRYSML1", pos + Vector3(0.0, 0.85, 0.0), 2.4, false, 16.0, Color.WHITE, 1.0, 0.75)
			spawn_flash_light(pos + Vector3(0.0, 1.1, 0.0), Color(1.0, 0.68, 0.24), 1.9, 9.5, 0.22)
			spawn_sparks_burst(pos + Vector3(0.0, 0.4, 0.0), 9, Color(1.0, 0.76, 0.26), 5.2, 12.5, 0.48)
			if pos.y <= 1.8:
				spawn_scorch(pos, clampf(radius * 0.42, 1.1, 2.2))
		"he_missile":
			# 原版 HE 导弹/火箭（GGI MissileLauncher / FV HoverMissile）：AnimList=EXPLOSML/EXPLOMED/XGRYMED1
			var he_anim := "EXPLOMED" if randf() < 0.60 else "EXPLOSML"
			if not spawn_ra2_fx_billboard(he_anim, pos + Vector3(0.0, 0.95, 0.0), 3.8, true, 18.0):
				spawn_puff(pos + Vector3(0.0, 0.8, 0.0), Color(1.0, 0.48, 0.14, 0.95), 2.1, 0.45, 1.0)
			spawn_ra2_fx_billboard("XGRYMED1", pos + Vector3(0.0, 1.05, 0.0), 3.2, false, 15.0, Color.WHITE, 1.0, 0.95)
			spawn_flash_light(pos + Vector3(0.0, 1.3, 0.0), Color(1.0, 0.60, 0.18), 2.3, 11.0, 0.26)
			spawn_sparks_burst(pos + Vector3(0.0, 0.45, 0.0), 10, Color(1.0, 0.72, 0.24), 5.5, 13.5, 0.56)
			spawn_ring(Vector3(pos.x, maxf(0.18, pos.y + 0.12), pos.z), Color(1.0, 0.66, 0.22, 0.86), maxf(2.4, radius * 0.85), 0.34)
			if pos.y <= 1.8:
				spawn_scorch(pos, clampf(radius * 0.50, 1.3, 2.5))
		"small":
			if not spawn_ra2_fx_billboard("EXPLOSML", pos + Vector3(0.0, 0.55, 0.0), 2.5, true, 18.0):
				spawn_puff(pos + Vector3(0.0, 0.45, 0.0), Color(1.0, 0.54, 0.16, 0.94), 1.5, 0.36, 0.8)
			spawn_flash_light(pos + Vector3(0.0, 0.9, 0.0), Color(1.0, 0.62, 0.22), 1.5, 7.5, 0.20)
			spawn_ra2_fx_billboard("XGRYSML1", pos + Vector3(0.0, 0.75, 0.0), 2.1, false, 15.0, Color.WHITE, 1.0, 0.7)
			spawn_sparks_burst(pos + Vector3(0.0, 0.35, 0.0), 6, Color(1.0, 0.76, 0.28), 4.5, 10.0, 0.45)
		"medium":
			var anim_name := "TWLT050" if randf() < 0.55 else "EXPLOMED"
			if not spawn_ra2_fx_billboard(anim_name, pos + Vector3(0.0, 1.05, 0.0), 4.2, true, 18.0):
				spawn_puff(pos + Vector3(0.0, 0.85, 0.0), Color(1.0, 0.48, 0.14, 0.95), 2.2, 0.45, 1.0)
			spawn_flash_light(pos + Vector3(0.0, 1.4, 0.0), Color(1.0, 0.60, 0.18), 2.5, 11.5, 0.28)
			spawn_ra2_fx_billboard("XGRYMED1", pos + Vector3(0.0, 1.1, 0.0), 3.4, false, 15.0, Color.WHITE, 1.0, 0.9)
			for k in 2:
				var off := Vector3(randf_range(-0.9, 0.9), 0.7 + float(k) * 0.45, randf_range(-0.9, 0.9))
				spawn_puff(pos + off, Color(0.14, 0.14, 0.16, 0.76), 1.8 + float(k) * 0.35, 0.85 + float(k) * 0.15, 1.6)
			spawn_sparks_burst(pos + Vector3(0.0, 0.5, 0.0), 12, Color(1.0, 0.72, 0.24), 6.0, 14.5, 0.62)
			spawn_ring(Vector3(pos.x, maxf(0.18, pos.y + 0.12), pos.z), Color(1.0, 0.66, 0.22, 0.90), maxf(2.6, radius), 0.36)
			if pos.y <= 1.8:
				spawn_scorch(pos, clampf(radius * 0.55, 1.4, 2.8))
		"large":
			var big_anim := "TWLT070" if randf() < 0.55 else "APOCEXP"
			if not spawn_ra2_fx_billboard(big_anim, pos + Vector3(0.0, 1.55, 0.0), 6.2, true, 17.0):
				spawn_puff(pos + Vector3(0.0, 1.2, 0.0), Color(1.0, 0.46, 0.12, 0.96), 3.1, 0.55, 1.2)
			spawn_ra2_fx_billboard("EXPLOMED", pos + Vector3(randf_range(-0.8, 0.8), 0.9, randf_range(-0.8, 0.8)), 3.6, true, 20.0)
			spawn_flash_light(pos + Vector3(0.0, 1.8, 0.0), Color(1.0, 0.64, 0.20), 3.4, 15.5, 0.36)
			for k in 5:
				var off := Vector3(randf_range(-1.4, 1.4), 0.8 + float(k) * 0.55, randf_range(-1.4, 1.4))
				spawn_puff(pos + off, Color(0.12, 0.12, 0.14, 0.86), 2.4 + float(k) * 0.4, 1.05 + float(k) * 0.18, 2.2)
			spawn_sparks_burst(pos + Vector3(0.0, 0.6, 0.0), 18, Color(1.0, 0.78, 0.26), 7.5, 17.5, 0.78)
			spawn_ring(Vector3(pos.x, maxf(0.20, pos.y + 0.15), pos.z), Color(1.0, 0.76, 0.28, 0.94), maxf(4.2, radius), 0.44)
			spawn_ring(Vector3(pos.x, maxf(0.24, pos.y + 0.25), pos.z), Color(1.0, 0.42, 0.14, 0.84), maxf(2.6, radius * 0.62), 0.32)
			if pos.y <= 2.4:
				spawn_scorch(pos, clampf(radius * 0.62, 2.2, 4.2))
		"structure":
			# 建筑/路障彻底摧毁：主爆 + 两波连锁次生殉爆
			spawn_explosion(pos, "large", maxf(6.5, radius))
			spawn_ra2_fx_billboard("TWLT100", pos + Vector3(0.0, 2.2, 0.0), 7.8, true, 16.0)
			_delayed_blasts.append({"timer": 0.17, "pos": pos + Vector3(-1.8, 0.8, 1.1), "tier": "large", "radius": maxf(4.5, radius * 0.7)})
			_delayed_blasts.append({"timer": 0.34, "pos": pos + Vector3(1.9, 1.0, -1.2), "tier": "medium", "radius": maxf(3.8, radius * 0.6)})
		_:
			spawn_explosion(pos, "medium", radius)

## RA3 原版 3D 建筑毁坏坍塌主入口（全部 12 座战场建筑直读 *_COL 多碎片刚体 + 官方 DynamicsDraw 物理参数）
func spawn_structure_collapse(
	building_kind: String,
	world_pos: Vector3,
	model_scale: float,
	rig_base_pos: Vector3,
	house_col: Color,
	blast_radius: float = 6.8
) -> bool:
	var k := building_kind.to_upper()
	var cfg: Dictionary = ChroniclesRa2Structures3D.KIND_SPECS.get(k, {})
	var folder_id := str(cfg.get("folder", ""))
	if folder_id.is_empty():
		return false

	# 控制并发坍塌数量上限，避免连续爆破大量碎片拖慢帧率
	while _collapses.size() >= 8:
		var old_c = _collapses[0]
		if is_instance_valid(old_c):
			(old_c as Node).queue_free()
		_collapses.remove_at(0)

	var col := ChroniclesRa3StructureCollapse.new()
	col.name = "Ra3Collapse_" + folder_id
	add_child(col)
	var gy := _ground_y_at(world_pos)
	var ok := col.setup(folder_id, world_pos, model_scale, rig_base_pos, house_col, gy)
	if not ok:
		col.queue_free()
		return false
	_collapses.append(col)
	_record_fx("structure_collapse")
	_record_fx("collapse_" + folder_id)

	# 坍塌瞬间叠加 RA3 废墟残焰、冲击尘环与焦黑废墟印记
	spawn_scorch(Vector3(world_pos.x, gy, world_pos.z), clampf(blast_radius * 0.56, 2.2, 5.2), 20.0)
	var fire_count := 4 if k == "ENEMY_CONYARD" else 2
	for idx in fire_count:
		var ang := (TAU * float(idx) / float(fire_count)) + randf_range(-0.35, 0.35)
		var dist := randf_range(0.4, minf(2.4, blast_radius * 0.32))
		var fp := Vector3(world_pos.x + cos(ang) * dist, gy + 0.85, world_pos.z + sin(ang) * dist)
		spawn_grid_fx_billboard(
			MOLOTOV_FX_FIRE01, fp, 6, 6, randf_range(2.6, 3.9), false,
			22.0, Color(1.0, 0.92, 0.84, 0.94), 1.25, 1.05, 0.35, float(idx) * 0.08
		)
	return true

## 生成双十字交叉 3D 滚动贴图光束（用于 RA3 光谱塔 FXAlliedPrismBeam / 磁暴线圈 FXLightning / 哨戒炮 FXTracer）
func spawn_ra3_textured_beam(
	from_pos: Vector3,
	to_pos: Vector3,
	tex_name: String,
	tint: Color,
	width: float = 0.42,
	duration: float = 0.30,
	scroll_v: float = -3.2,
	intensity: float = 2.8
) -> bool:
	var delta := to_pos - from_pos
	var dist := delta.length()
	if dist < 0.20:
		return false
	var tex := _load_ra3_fx_tex(tex_name)
	if tex == null:
		return false
	var root := Node3D.new()
	add_child(root)
	root.global_position = from_pos.lerp(to_pos, 0.5)
	var dir := delta / dist
	if absf(dir.dot(Vector3.UP)) > 0.98:
		root.look_at(to_pos, Vector3.RIGHT)
	else:
		root.look_at(to_pos, Vector3.UP)

	var mat := ShaderMaterial.new()
	mat.shader = RA3_BEAM_SHADER
	mat.set_shader_parameter("fx_tex", tex)
	mat.set_shader_parameter("tint_color", tint)
	mat.set_shader_parameter("scroll_speed_1", Vector2(0.0, scroll_v))
	mat.set_shader_parameter("scroll_speed_2", Vector2(0.18, -scroll_v * 0.65))
	mat.set_shader_parameter("uv_tile", Vector2(1.0, clampf(dist * 0.22, 1.0, 6.0)))
	mat.set_shader_parameter("intensity", intensity)
	mat.set_shader_parameter("alpha_mult", 1.0)

	# 十字正交双面光带，任意第一/第三人称机位均饱满可见
	var qm := QuadMesh.new()
	qm.size = Vector2(width, dist)
	for rot_z in [0.0, PI * 0.5]:
		var mi := MeshInstance3D.new()
		mi.mesh = qm
		mi.material_override = mat
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.rotation = Vector3(PI * 0.5, 0.0, rot_z)
		root.add_child(mi)

	_ra3_beams.append({
		"node": root,
		"ttl": duration,
		"max_ttl": duration,
		"base_alpha": 1.0,
		"mat": mat,
	})
	_record_fx("ra3_beam_" + tex_name.get_basename())
	return true

## 生成单帧 RA3 原版贴图 3D 公告板闪光/烟团（FXMuzzleSoviet01 / FXMuzzleAllies01 / FXMuzzleSovietTank / FXPrismMuzzle02 / FXLightningTeslaHit / FXSmoke01）
func spawn_ra3_fx_quad(
	tex_name: String,
	pos: Vector3,
	size: float,
	tint: Color,
	duration: float = 0.14,
	intensity: float = 2.4,
	rise: float = 0.0,
	grow: float = 0.35
) -> bool:
	var tex := _load_ra3_fx_tex(tex_name)
	if tex == null:
		return false
	var mi := MeshInstance3D.new()
	var qm := QuadMesh.new()
	qm.size = Vector2(size, size)
	mi.mesh = qm
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var mat := ShaderMaterial.new()
	mat.shader = FX_SPRITE_SHADER
	mat.set_shader_parameter("tex", tex)
	mat.set_shader_parameter("region_uv", Vector4(0.0, 0.0, 1.0, 1.0))
	mat.set_shader_parameter("brightness", intensity)
	mat.set_shader_parameter("alpha_mult", 1.0)
	mat.set_shader_parameter("tint", tint)
	mi.material_override = mat
	add_child(mi)
	mi.global_position = pos
	_ra3_quads.append({
		"node": mi,
		"ttl": duration,
		"max_ttl": duration,
		"base_scale": 1.0,
		"grow": grow,
		"rise": rise,
		"mat": mat,
	})
	_record_fx("ra3_quad_" + tex_name.get_basename())
	return true

## 生成原版《红警3：起义时刻》建筑工地施工特效（Con_Tiny/Con_Med FXDustAnim 3x3 扬尘 + Con_Flash FXLenzflareHDR01 电焊弧光 + Con_Lights FXLenzFlare01 工地灯闪 + 飞溅焊花）
func spawn_construction_site_fx(
	center: Vector3,
	span: float,
	height: float,
	progress: float,
	accent_color: Color = Color(1.0, 0.72, 0.28),
	burst_stage: String = "loop"
) -> void:
	_record_fx("ra3_construction_site")
	var rad := maxf(1.35, span * 0.48)
	var cur_h := maxf(0.42, height * clampf(progress * 1.05, 0.14, 0.96))
	var dust_tex := RA3_FX_ROOT + "FXDustAnim.png"

	if burst_stage == "start":
		# 破土开工：围挡四周翻滚升起一圈原版 3x3 施工尘雾 + 启动电焊闪光
		var ring_cnt := 4
		for i in ring_cnt:
			var a := float(i) / float(ring_cnt) * TAU + randf_range(-0.3, 0.3)
			var dp := center + Vector3(cos(a) * rad * 0.92, 0.22, sin(a) * rad * 0.92)
			if spawn_grid_fx_billboard(dust_tex, dp, 3, 3, clampf(span * 0.56, 1.8, 4.6), false, 10.5, Color(0.76, 0.72, 0.66, 0.72), 1.08, 0.55, 0.42, float(i) * 0.04):
				_record_fx("ra3_dust_FXDustAnim")
		spawn_ra3_fx_quad("FXLenzflareHDR01.png", center + Vector3(0.0, 0.65, 0.0), clampf(span * 0.55, 1.4, 3.6), accent_color, 0.20, 2.2, 0.0, 0.25)
		spawn_sparks_burst(center + Vector3(0.0, 0.45, 0.0), 8, accent_color, 2.8, 6.8, 0.42)
		return

	if burst_stage == "finish":
		# 拆架落成：脚手架退收后散开完工尘雾与落锁闪光
		for i in 3:
			var a := float(i) / 3.0 * TAU + randf_range(-0.4, 0.4)
			var dp := center + Vector3(cos(a) * rad * 0.95, 0.28, sin(a) * rad * 0.95)
			if spawn_grid_fx_billboard(dust_tex, dp, 3, 3, clampf(span * 0.60, 2.0, 4.8), false, 11.0, Color(0.80, 0.76, 0.70, 0.62), 1.05, 0.62, 0.48, 0.0):
				_record_fx("ra3_dust_FXDustAnim")
		spawn_ra3_fx_quad("FXLenzFlare01.png", center + Vector3(0.0, height * 0.55, 0.0), clampf(span * 0.70, 1.8, 4.4), accent_color, 0.26, 2.4, 0.0, 0.32)
		spawn_sparks_burst(center + Vector3(0.0, height * 0.50, 0.0), 10, accent_color, 3.2, 7.6, 0.45)
		return

	# 施工中持续演出（0.0 -> 1.0）
	var dust_ang := randf() * TAU
	var dust_r := rad * randf_range(0.65, 1.08)
	var dust_pos := center + Vector3(cos(dust_ang) * dust_r, randf_range(0.18, minf(1.2, cur_h * 0.45)), sin(dust_ang) * dust_r)
	var dust_sz := clampf(span * randf_range(0.42, 0.62), 1.5, 4.4)
	if spawn_grid_fx_billboard(dust_tex, dust_pos, 3, 3, dust_sz, false, randf_range(8.5, 11.5), Color(0.74, 0.71, 0.65, 0.68), 1.05, 0.48, 0.36, 0.0):
		_record_fx("ra3_dust_FXDustAnim")

	# 电焊弧光闪耀（Con_Flash: FXLenzflareHDR01）+ 飞溅焊花（在 0.08..0.88 主体组装期最密集）
	if progress > 0.06 and progress < 0.90:
		var weld_ang := randf() * TAU
		var weld_r := rad * randf_range(0.24, 0.78)
		var weld_pos := center + Vector3(cos(weld_ang) * weld_r, randf_range(0.32, cur_h), sin(weld_ang) * weld_r)
		var weld_tint := Color(0.92, 0.74, 0.46, 0.95).lerp(accent_color, 0.45)
		spawn_ra3_fx_quad("FXLenzflareHDR01.png", weld_pos, clampf(span * 0.38, 1.1, 2.8), weld_tint, 0.14, 2.6, 0.0, 0.18)
		spawn_sparks_burst(weld_pos, 4, Color(1.0, 0.76, 0.30).lerp(accent_color, 0.30), 2.4, 6.2, 0.36)
		if randf() < 0.55:
			var light_ang := randf() * TAU
			var light_pos := center + Vector3(cos(light_ang) * rad * 0.86, clampf(cur_h * 0.72, 0.45, height * 0.92), sin(light_ang) * rad * 0.86)
			spawn_ra3_fx_quad("FXLenzFlare01.png", light_pos, clampf(span * 0.45, 1.3, 3.2), Color(0.95, 0.72, 0.38, 0.92).lerp(accent_color, 0.40), 0.18, 2.2, 0.0, 0.22)

## 抛射防御机枪塔黄铜弹壳粒（复刻 FX_MuzzleSovietSentryGun BulletShells）
func spawn_shell_casings(pos: Vector3, right_dir: Vector3, count: int = 2) -> void:
	for _i in count:
		var mi := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(0.04, 0.04, 0.11)
		mi.mesh = bm
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var mat := StandardMaterial3D.new()
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.albedo_color = Color(1.0, 0.84, 0.38, 0.95)
		mat.emission_enabled = true
		mat.emission = Color(0.95, 0.72, 0.24)
		mat.emission_energy_multiplier = 1.4
		mi.material_override = mat
		add_child(mi)
		mi.global_position = pos
		var vel := right_dir * randf_range(2.2, 4.4) + Vector3(randf_range(-0.8, 0.8), randf_range(2.6, 4.8), randf_range(-0.8, 0.8))
		var life := randf_range(0.32, 0.52)
		_sparks.append({
			"node": mi,
			"vel": vel,
			"ttl": life,
			"max_ttl": life,
			"mat": mat,
		})

## 5 座 RA3 防御建筑原版攻击特效总入口（保留原武器特效基础上叠加 RA3 建筑专属炮口焰/抛壳/流动光束/电弧光带）
func spawn_building_attack_fx(
	building_kind: String,
	weapon_style: String,
	from_pos: Vector3,
	to_pos: Vector3,
	is_friendly: bool
) -> void:
	spawn_weapon_fx(weapon_style, from_pos, to_pos, is_friendly, false)
	var k := building_kind.to_upper()
	_record_fx("bldg_atk_" + k)
	var delta := to_pos - from_pos
	var dir := delta.normalized() if delta.length_squared() > 0.0001 else Vector3(0.0, 0.0, -1.0)
	var right_dir := dir.cross(Vector3.UP)
	if right_dir.length_squared() < 0.01:
		right_dir = Vector3.RIGHT
	else:
		right_dir = right_dir.normalized()

	match k:
		"SENTRY":
			# SovietBaseDefenseGround: FX_MuzzleSovietSentryGun + TracerModelDraw (FXTracer) + BulletShells
			spawn_ra3_fx_quad("FXMuzzleSoviet01.png", from_pos, 1.15, Color(1.0, 0.86, 0.48, 1.0), 0.10, 2.6, 0.0, 0.25)
			spawn_ra3_textured_beam(from_pos, to_pos, "FXTracer.png", Color(1.0, 0.84, 0.42, 0.92), 0.16, 0.11, -6.0, 2.8)
			spawn_shell_casings(from_pos - dir * 0.35 + right_dir * 0.22, right_dir, 2)
		"ENEMY_PILLBOX":
			# AlliedBaseDefense: 双联重机枪炮口星焰 + 曳光 + 抛壳
			spawn_ra3_fx_quad("FXMuzzleAllies01.png", from_pos, 1.05, Color(1.0, 0.90, 0.56, 1.0), 0.10, 2.5, 0.0, 0.25)
			spawn_ra3_textured_beam(from_pos, to_pos, "FXTracer.png", Color(0.96, 0.90, 0.62, 0.88), 0.14, 0.10, -5.8, 2.4)
			spawn_shell_casings(from_pos - dir * 0.30 + right_dir * 0.20, right_dir, 2)
		"FLAK_TOWER":
			# SovietBaseDefenseAir: FX_SovBatteryFire (FireFlash + FireLight + FireSmoke)
			spawn_ra3_fx_quad("FXMuzzleSovietTank.png", from_pos, 1.48, Color(1.0, 0.80, 0.36, 1.0), 0.13, 2.8, 0.0, 0.35)
			spawn_ra3_fx_quad("FXSmoke01.png", from_pos + dir * 0.35, 1.35, Color(0.86, 0.88, 0.92, 0.65), 0.36, 1.0, 1.2, 0.95)
		"TESLA_COIL":
			# SovietBaseDefenseAdvanced: FX_TeslaBoatFire (FXLightning 双层电弧带 + 起弧爆闪 + 命中电花)
			spawn_ra3_textured_beam(from_pos, to_pos, "FXLightning.png", Color(0.54, 0.82, 1.0, 0.96), 0.58, 0.32, -5.2, 3.6)
			spawn_ra3_fx_quad("FXLightningTeslaHit.png", from_pos, 1.75, Color(0.62, 0.88, 1.0, 1.0), 0.22, 3.2, 0.0, 0.55)
			spawn_ra3_fx_quad("FXLightningHitMJ01.png", to_pos, 2.45, Color(0.70, 0.92, 1.0, 1.0), 0.26, 3.4, 0.2, 0.65)
		"ENEMY_PRISM":
			# AlliedBaseDefenseAdvanced: FX_AlliedPrismTowerFire + LaserDraw (FXAlliedPrismBeam 宽光棱主束)
			var hcol := ChroniclesCatalog.enemy_house_color()
			spawn_ra3_fx_quad("FXPrismMuzzle02.png", from_pos, 2.15, Color(0.85, 0.96, 1.0, 1.0), 0.26, 3.6, 0.0, 0.65)
			spawn_ra3_textured_beam(from_pos, to_pos, "FXAlliedPrismBeam.png", hcol.lerp(Color(0.88, 0.97, 1.0), 0.55), 0.68, 0.44, -2.4, 3.8)
			spawn_ra3_fx_quad("FXPrismMuzzle02.png", to_pos, 2.35, Color(0.90, 0.98, 1.0, 1.0), 0.28, 3.4, 0.1, 0.75)

## 统一按武器风格分发 RA2/YR 原版对齐 3D 枪口焰、弹道与命中特效
func spawn_weapon_fx(style: String, from_pos: Vector3, to_pos: Vector3, is_friendly: bool = false, is_elite: bool = false) -> void:
	_record_fx(style)
	var dir := (to_pos - from_pos).normalized() if from_pos.distance_squared_to(to_pos) > 0.0001 else Vector3(0.0, 0.0, -1.0)
	match style:
		"bullet":
			# 原版步兵轻武器（E2 M1Carbine / E1 M60 & Para）：Inviso 实弹 + MGUN 枪口焰 + PIFFPIFF 命中尘星（无科幻粗激光条）
			var col := Color(1.0, 0.42, 0.18) if (is_friendly and is_elite) else Color(1.0, 0.92, 0.68)
			_spawn_mgun_muzzle(from_pos, dir, 0.62 if is_elite else 0.52)
			spawn_bullet_projectile(from_pos, to_pos, col, 96.0, 0.032 if not is_elite else 0.044, 0.95)
			spawn_ra2_fx_billboard("PIFFPIFF", to_pos, 0.92 if is_elite else 0.78, false, 20.0, Color(1.0, 0.96, 0.88), 1.25)
		"overdrive_bullet":
			# 战地肾上腺素过载专属高速炽红实弹：赤红枪口焰 + 炽红加长高速弹头 + 瞬闪赤红曳光轨迹 + 炽红命中火花
			var od_core := Color(1.0, 0.10, 0.07)
			var od_trail := Color(1.0, 0.18, 0.12)
			_spawn_mgun_muzzle(from_pos, dir, 0.76 if is_elite else 0.68, Color(1.0, 0.30, 0.22))
			spawn_bullet_projectile(from_pos, to_pos, od_core, 116.0, 0.062 if is_elite else 0.054, 1.85, 4.6)
			spawn_tracer(from_pos, to_pos, od_trail, 0.028 if is_elite else 0.024, 0.075, 0.72)
			spawn_ra2_fx_billboard("PIFFPIFF", to_pos, 1.02 if is_elite else 0.90, false, 22.0, Color(1.0, 0.34, 0.24), 1.48)
			spawn_sparks_burst(to_pos, 3, Color(1.0, 0.18, 0.12), 2.8, 6.4, 0.18)
		"mg_turret":
			# 原版机枪防御塔（NALASR Vulcan / GAPILL Vulcan2）：8 方向 MGUN 重机枪焰 + 高速黄白曳光微闪 + PIFFPIFF
			var col := Color(1.0, 0.88, 0.56)
			_spawn_mgun_muzzle(from_pos, dir, 0.92)
			spawn_flash_light(from_pos, Color(1.0, 0.78, 0.36), 0.90, 4.8, 0.07)
			spawn_bullet_projectile(from_pos, to_pos, col, 102.0, 0.038, 1.15)
			spawn_ra2_fx_billboard("PIFFPIFF", to_pos, 0.95, false, 20.0, Color.WHITE, 1.25)
		"seal_smg":
			# 原版海豹突击队 MP5（Inviso + HollowPoint -> PIFF）：紧凑机枪焰 + 高速黄白双发点射 + PIFF 穿甲尘星
			var col := Color(1.0, 0.86, 0.48) if is_elite else Color(1.0, 0.93, 0.72)
			_spawn_mgun_muzzle(from_pos, dir, 0.64)
			for _i in 2:
				var off := Vector3(randf_range(-0.14, 0.14), randf_range(-0.10, 0.10), randf_range(-0.14, 0.14))
				spawn_bullet_projectile(from_pos, to_pos + off, col, 104.0, 0.032, 0.90)
			spawn_ra2_fx_billboard("PIFF", to_pos, 0.82, false, 20.0, Color.WHITE, 1.25)
		"laser_air":
			# 原版火箭飞行兵 20mm 实弹机炮（Proj=Invisible3, WH=SSA -> PIFFPIFF，非激光！）
			var col := Color(1.0, 0.90, 0.58)
			_spawn_mgun_muzzle(from_pos, dir, 0.68)
			spawn_bullet_projectile(from_pos, to_pos, col, 96.0, 0.042, 1.15)
			spawn_ra2_fx_billboard("PIFFPIFF", to_pos, 0.88, false, 20.0, Color.WHITE, 1.25)
		"sniper":
			# 原版盟军狙击手 AWP（Proj=InvisibleLow, WH=HollowPoint -> PIFF，无紫色激光！）
			spawn_ra2_fx_billboard("GUNFIRE", from_pos, 0.48, true, 28.0, Color(1.0, 0.95, 0.82), 1.35)
			spawn_tracer(from_pos, to_pos, Color(0.95, 0.97, 1.0), 0.020, 0.14, 0.36)
			spawn_ra2_fx_billboard("PIFF", to_pos, 0.95, false, 20.0, Color.WHITE, 1.30)
		"flak":
			# 原版对空防空炮/防空兵/防空车（FlakProj Inviso=yes, Anim=GUNFIRE, WH=FlakWH -> SMKPUFF 浓黑空爆）
			spawn_ra2_fx_billboard("GUNFIRE", from_pos, 1.15, true, 22.0, Color(1.0, 0.88, 0.55), 1.45)
			spawn_flash_light(from_pos, Color(1.0, 0.72, 0.28), 1.05, 5.5, 0.08)
			# 还原原版 FlakScatter 空爆轻微散布
			var burst_pos := to_pos + Vector3(randf_range(-0.55, 0.55), randf_range(-0.35, 0.45), randf_range(-0.55, 0.55))
			spawn_explosion(burst_pos, "flak", 2.2)
		"flak_ground":
			# 原版防空步兵/防空履带车对地（FlakTProj Image=120MM, Arcing=yes, Anim=GUNFIRE, WH=FlakTWH -> HTRKPUFF）
			spawn_ra2_fx_billboard("GUNFIRE", from_pos, 0.92, true, 22.0, Color(1.0, 0.86, 0.50), 1.40)
			spawn_flash_light(from_pos, Color(1.0, 0.70, 0.26), 0.85, 5.0, 0.08)
			spawn_ra2_sprite_projectile(from_pos, to_pos, "120MM", 36.0, 0.42, clampf(from_pos.distance_to(to_pos) * 0.08, 0.45, 2.2), "flak_ground")
		"tesla":
			# 原版磁暴电弧（SHK ElectricBolt / TTNK TankBolt / TESLA CoilBolt）：IsElectricBolt=true 三股 15Hz 抖动电弧 + TSTIMPCT
			spawn_flash_light(from_pos, Color8(110, 130, 255), 1.45, 6.8, 0.14)
			spawn_tesla_arc(from_pos, to_pos, is_elite)
			spawn_ra2_fx_billboard("TSTIMPCT", to_pos, 2.15, true, 18.0, Color(0.86, 0.92, 1.0), 1.45)
			spawn_flash_light(to_pos, Color8(95, 120, 255), 1.95, 8.8, 0.22)
			spawn_sparks_burst(to_pos, 7, Color8(135, 165, 255), 4.5, 10.0, 0.32)
		"prism":
			# 原版光棱坦克 Comet（IsLaser=true, IsHouseColor=true, LaserDuration=15, Shrapnel=CometFragment×5, WH=CometWH）
			var house_col := ChroniclesCatalog.ally_house_color() if is_friendly else ChroniclesCatalog.enemy_house_color()
			spawn_prism_beam(from_pos, to_pos, house_col, false, true)
		"prism_tower":
			# 原版盟军光谱塔 PrismShot（IsLaser=true, IsHouseColor=true, LaserDuration=15，更粗更耀眼的聚能光棱束）
			var house_col := ChroniclesCatalog.ally_house_color() if is_friendly else ChroniclesCatalog.enemy_house_color()
			spawn_prism_beam(from_pos, to_pos, house_col, true, false)
		"mirage":
			# 原版幻影坦克 MirageGun（Anim=VTMUZZLE, Inviso=yes 无激光！WH=MirageWH -> IRONFX + CLDisableBlue/Green 赤红热爆）
			spawn_ra2_fx_billboard("VTMUZZLE", from_pos, 1.75, true, 20.0, Color(1.0, 0.72, 0.36), 1.45)
			spawn_flash_light(from_pos, Color(1.0, 0.56, 0.18), 1.50, 7.0, 0.14)
			if not spawn_ra2_fx_billboard("IRONFX", to_pos + Vector3(0.0, 0.45, 0.0), 2.85, true, 18.0, Color(1.0, 0.24, 0.14), 1.55):
				spawn_explosion(to_pos, "small", 1.8)
			spawn_ra2_fx_billboard("INITFIRE", to_pos + Vector3(0.0, 0.55, 0.0), 1.75, true, 20.0, Color(1.0, 0.52, 0.20), 1.40, 0.65)
			spawn_flash_light(to_pos + Vector3(0.0, 0.7, 0.0), Color(1.0, 0.22, 0.12), 2.35, 10.0, 0.26)
			spawn_sparks_burst(to_pos + Vector3(0.0, 0.35, 0.0), 8, Color(1.0, 0.42, 0.14), 4.2, 9.5, 0.40)
		"chrono":
			# 原版超时空军团兵 NeutronRifle（IsRadBeam=yes, ChronoBeam RGB(128,200,255) 点串波环 + CHRONOTG）
			spawn_chrono_rad_beam(from_pos, to_pos)
		"cannon":
			# 备用直算坦克炮（105mm / 120mm）：原版 GUNFIRE + 120MM 抛物线炮弹 + AP 穿甲爆
			spawn_ra2_fx_billboard("GUNFIRE", from_pos, 1.35, true, 20.0, Color(1.0, 0.90, 0.62), 1.85)
			spawn_ra2_fx_billboard("SGRYSMK1", from_pos, 1.30, false, 14.0, Color(0.92, 0.92, 0.94, 0.78), 1.0, 0.65)
			spawn_ra2_sprite_projectile(from_pos, to_pos, "120MM", 42.0, 0.48, clampf(from_pos.distance_to(to_pos) * 0.06, 0.35, 1.8), "ap_shell")
		"melee":
			# 原版军犬 BadTeeth：紧凑 PIFF 尘星，无科幻火花
			spawn_ra2_fx_billboard("PIFF", to_pos, 0.65, false, 20.0, Color.WHITE, 1.15)
		_:
			var fallback_col := Color(1.0, 0.90, 0.64)
			_spawn_mgun_muzzle(from_pos, dir, 0.55)
			spawn_bullet_projectile(from_pos, to_pos, fallback_col, 92.0, 0.034, 0.95)
			spawn_ra2_fx_billboard("PIFFPIFF", to_pos, 0.78, false, 20.0, Color.WHITE, 1.25)

func spawn_muzzle_flash(pos: Vector3, color: Color, scale_size: float = 0.42) -> void:
	spawn_puff(pos, Color(color.r, color.g, color.b, 0.92), scale_size, 0.10, 0.0)

func spawn_bullet_projectile(from_pos: Vector3, to_pos: Vector3, color: Color, speed: float = 92.0, width: float = 0.036, bolt_len: float = 1.0, emission_energy: float = 3.2) -> void:
	var delta := to_pos - from_pos
	var dist := delta.length()
	if dist < 0.25:
		return
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(width, width, minf(bolt_len, dist))
	mi.mesh = bm
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Color(minf(1.0, color.r + 0.18), minf(1.0, color.g + 0.16), minf(1.0, color.b + 0.14))
	mat.emission_enabled = true
	mat.emission = color
	mat.emission_energy_multiplier = emission_energy
	mi.material_override = mat
	add_child(mi)
	mi.global_position = from_pos
	var dir := delta / dist
	if absf(dir.dot(Vector3.UP)) > 0.99:
		mi.look_at(to_pos, Vector3.RIGHT)
	else:
		mi.look_at(to_pos, Vector3.UP)
	_bolts.append({
		"node": mi,
		"from": from_pos,
		"to": to_pos,
		"dir": dir,
		"speed": maxf(24.0, speed),
		"dist": dist,
		"traveled": 0.0,
		"arc_h": 0.0,
		"hit_col": color,
		"color": color,
		"hit_scale": 0.0,
		"impact_tier": "",
	})

## 发射原版 RA2 SHP 抛射体（如 120MM 弧线炮弹）飞抵目标后触发对应原版爆炸分级
func spawn_ra2_sprite_projectile(
	from_pos: Vector3,
	to_pos: Vector3,
	anim_id: String,
	speed: float = 36.0,
	world_size: float = 0.44,
	arc_height: float = 0.85,
	impact_tier: String = "flak_ground"
) -> void:
	var delta := to_pos - from_pos
	var dist := delta.length()
	if dist < 0.25:
		if not impact_tier.is_empty():
			spawn_explosion(to_pos, impact_tier, 2.2)
		return
	var holder := Node3D.new()
	add_child(holder)
	holder.global_position = from_pos
	var sp := _create_ra2_sprite_billboard(anim_id, world_size, false, Color(1.0, 0.96, 0.86), 1.35)
	if not sp.is_empty():
		holder.add_child(sp.node as Node3D)
	else:
		var fallback := MeshInstance3D.new()
		var sm := SphereMesh.new()
		sm.radius = world_size * 0.32
		sm.height = world_size * 0.64
		fallback.mesh = sm
		var fmat := StandardMaterial3D.new()
		fmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		fmat.albedo_color = Color(1.0, 0.86, 0.52)
		fallback.material_override = fmat
		holder.add_child(fallback)
	_bolts.append({
		"node": holder,
		"from": from_pos,
		"to": to_pos,
		"dir": delta / dist,
		"speed": maxf(16.0, speed),
		"dist": dist,
		"traveled": 0.0,
		"arc_h": arc_height,
		"hit_col": Color(1.0, 0.8, 0.4),
		"hit_scale": 0.0,
		"impact_tier": impact_tier,
	})

## 原版 RA2 光棱束（Comet / PrismShot）：纯白极亮内芯 + 房色外晕 + 光棱坦克 4~5 道 CometFragment 折射分支
func spawn_prism_beam(from_pos: Vector3, to_pos: Vector3, house_col: Color, is_tower: bool = false, with_fragments: bool = true) -> void:
	var dur := 0.28 if is_tower else 0.25  # LaserDuration=15 @ 60Hz ≈ 0.25s
	var core_w := 0.12 if is_tower else 0.085
	var outer_w := 0.30 if is_tower else 0.21
	spawn_flash_light(from_pos, Color(0.86, 0.95, 1.0), 2.0 if is_tower else 1.5, 8.8, 0.16)
	spawn_tracer(from_pos, to_pos, Color(1.0, 1.0, 1.0), core_w, dur, 0.98)
	spawn_tracer(from_pos, to_pos, house_col, outer_w, dur * 0.94, 0.56)
	spawn_ra2_fx_billboard("RING1", to_pos, 2.9 if is_tower else 2.2, true, 16.0, Color(0.85, 0.95, 1.0), 1.45)
	spawn_ra2_fx_billboard("EXPLOSML", to_pos + Vector3(0.0, 0.25, 0.0), 2.4 if is_tower else 1.9, true, 20.0)
	if with_fragments:
		spawn_ra2_fx_billboard("XGRYSML1", to_pos + Vector3(0.0, 0.4, 0.0), 2.0, false, 16.0, Color.WHITE, 1.0, 0.65)
		# 原版 LargeCometP：ShrapnelWeapon=CometFragment, ShrapnelCount=5
		var frag_count := 4
		for k in frag_count:
			var ang := (TAU * float(k) / float(frag_count)) + randf_range(-0.35, 0.35)
			var flen := randf_range(2.8, 5.4)
			var fx_x := to_pos.x + cos(ang) * flen
			var fx_z := to_pos.z + sin(ang) * flen
			var f_end := Vector3(fx_x, maxf(_ground_y_at(Vector3(fx_x, 0.0, fx_z)) + 0.35, to_pos.y + randf_range(-0.5, 0.7)), fx_z)
			spawn_tracer(to_pos, f_end, Color(1.0, 1.0, 1.0), 0.045, dur * 0.85, 0.92)
			spawn_tracer(to_pos, f_end, house_col, 0.11, dur * 0.78, 0.48)
			spawn_ra2_fx_billboard("EXPLOSML", f_end, 1.05, true, 24.0)
	spawn_flash_light(to_pos, Color(0.82, 0.96, 1.0), 2.5 if is_tower else 2.0, 10.5, 0.24)
	spawn_sparks_burst(to_pos, 7, Color(0.82, 0.96, 1.0), 4.5, 10.0, 0.34)

## 原版 RA2 超时空 RadBeam（NeutronRifle, ChronoBeam RGB(128,200,255) 脉冲波环串 + CHRONOTG）
func spawn_chrono_rad_beam(from_pos: Vector3, to_pos: Vector3) -> void:
	var chrono_col := Color(128.0 / 255.0, 200.0 / 255.0, 1.0)
	var delta := to_pos - from_pos
	var dist := delta.length()
	if dist < 0.2:
		return
	var dur := 0.26
	spawn_flash_light(from_pos, chrono_col, 1.25, 6.0, 0.15)
	spawn_tracer(from_pos, to_pos, chrono_col, 0.036, dur, 0.55)
	var root := Node3D.new()
	add_child(root)
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color = Color(chrono_col.r, chrono_col.g, chrono_col.b, 0.90)
	mat.emission_enabled = true
	mat.emission = chrono_col
	mat.emission_energy_multiplier = 1.65
	var count := clampi(int(dist / 1.45), 4, 14)
	var rings: Array = []
	var dir := delta / dist
	var up_ref := Vector3.RIGHT if absf(dir.dot(Vector3.UP)) > 0.98 else Vector3.UP
	var tm := TorusMesh.new()
	tm.inner_radius = 0.10
	tm.outer_radius = 0.19
	tm.rings = 14
	tm.ring_segments = 6
	for i in range(1, count + 1):
		var frac := float(i) / float(count + 1)
		var ring_node := MeshInstance3D.new()
		ring_node.mesh = tm
		ring_node.material_override = mat
		ring_node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(ring_node)
		var p := from_pos.lerp(to_pos, frac)
		ring_node.global_position = p
		ring_node.look_at(p + dir, up_ref)
		# TorusMesh 默认环面在 XZ 平面，绕局部 X 旋转 90° 让环口正对射线轴
		ring_node.rotate_object_local(Vector3.RIGHT, PI * 0.5)
		rings.append({"node": ring_node, "frac": frac})
	_rad_beams.append({
		"root": root,
		"rings": rings,
		"ttl": dur,
		"max_ttl": dur,
		"mat": mat,
	})
	spawn_ra2_fx_billboard("CHRONOTG", to_pos, 2.2, true, 18.0, chrono_col, 1.45)
	spawn_flash_light(to_pos, chrono_col, 1.65, 7.8, 0.22)

## 原版 YR EBolt：3 股独立电弧（2 股 PALETTE.PAL#10 电蓝 80,80,252 + 1 股 #15 纯白 252,252,252），8 段锯齿，15Hz 动态重塑
func spawn_tesla_arc(from_pos: Vector3, to_pos: Vector3, alt_color: bool = false) -> void:
	var delta := to_pos - from_pos
	var dist := delta.length()
	if dist < 0.2:
		return
	var root := Node3D.new()
	add_child(root)
	var col_main := Color8(252, 252, 84) if alt_color else Color8(80, 80, 252)
	var col_core := Color8(252, 252, 252)
	var seg_count := 8
	var strands_data: Array = []
	var mats: Array = []
	for s_idx in 3:
		var is_core := (s_idx == 2)
		var tint := col_core if is_core else col_main
		var mat := StandardMaterial3D.new()
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.albedo_color = Color(tint.r, tint.g, tint.b, 0.96 if is_core else 0.86)
		mat.emission_enabled = true
		mat.emission = tint
		mat.emission_energy_multiplier = 4.2 if is_core else 3.2
		mats.append(mat)
		var seg_nodes: Array = []
		var w := 0.055 if is_core else 0.088
		var bm := BoxMesh.new()
		bm.size = Vector3(w, w, 1.0)
		for _i in seg_count:
			var mi := MeshInstance3D.new()
			mi.mesh = bm
			mi.material_override = mat
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			root.add_child(mi)
			seg_nodes.append(mi)
		strands_data.append(seg_nodes)
	var bolt := {
		"root": root,
		"strands": strands_data,
		"mats": mats,
		"from": from_pos,
		"to": to_pos,
		"ttl": 0.30,
		"max_ttl": 0.30,
		"reshape_cd": 1.0 / 15.0,
		"seg_count": seg_count,
	}
	_reshape_electric_bolt(bolt)
	_electric_bolts.append(bolt)

func _reshape_electric_bolt(bolt: Dictionary) -> void:
	var from_pos: Vector3 = bolt.from
	var to_pos: Vector3 = bolt.to
	var delta := to_pos - from_pos
	var dist := delta.length()
	if dist < 0.05:
		return
	var dir := delta / dist
	var side_a := dir.cross(Vector3.UP)
	if side_a.length_squared() < 0.01:
		side_a = Vector3.RIGHT
	side_a = side_a.normalized()
	var side_b := dir.cross(side_a).normalized()
	var seg_count := int(bolt.seg_count)
	var spread := clampf(dist * 0.075, 0.22, 1.25)

	# 与原版 ElectricBolt 一致：先生成公共弯曲趋势，3 股再各自叠独立高频抖动
	var bends_a: PackedFloat32Array = PackedFloat32Array()
	var bends_b: PackedFloat32Array = PackedFloat32Array()
	bends_a.resize(seg_count + 1)
	bends_b.resize(seg_count + 1)
	for i in range(1, seg_count):
		bends_a[i] = randf_range(-1.0, 1.0)
		bends_b[i] = randf_range(-0.75, 0.75)

	var strands: Array = bolt.strands
	for s_idx in strands.size():
		var seg_nodes: Array = strands[s_idx]
		var pts: Array[Vector3] = [from_pos]
		for i in range(1, seg_count):
			var f := float(i) / float(seg_count)
			var env := sin(f * PI) * spread
			var off_a := (bends_a[i] + randf_range(-0.65, 0.65)) * env
			var off_b := (bends_b[i] + randf_range(-0.55, 0.55)) * env
			pts.append(from_pos.lerp(to_pos, f) + side_a * off_a + side_b * off_b)
		pts.append(to_pos)
		for i in seg_count:
			var a: Vector3 = pts[i]
			var b: Vector3 = pts[i + 1]
			var seg_v := b - a
			var seg_len := maxf(0.05, seg_v.length())
			var mi: MeshInstance3D = seg_nodes[i]
			mi.global_position = a.lerp(b, 0.5)
			mi.scale = Vector3(1.0, 1.0, seg_len)
			var nd := seg_v / seg_len
			if absf(nd.dot(Vector3.UP)) > 0.99:
				mi.look_at(b, Vector3.RIGHT)
			else:
				mi.look_at(b, Vector3.UP)

func spawn_tracer(from_pos: Vector3, to_pos: Vector3, color: Color, width: float = 0.045, duration: float = 0.10, base_alpha: float = 0.88) -> void:
	var delta := to_pos - from_pos
	var length := delta.length()
	if length < 0.05:
		return
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(width, width, length)
	mi.mesh = bm
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color = Color(color.r, color.g, color.b, base_alpha)
	mat.emission_enabled = true
	mat.emission = color
	mat.emission_energy_multiplier = 1.65
	mi.material_override = mat
	add_child(mi)
	mi.global_position = from_pos.lerp(to_pos, 0.5)
	if absf(delta.normalized().dot(Vector3.UP)) > 0.99:
		mi.look_at(to_pos, Vector3.RIGHT)
	else:
		mi.look_at(to_pos, Vector3.UP)
	_tracers.append({"node": mi, "ttl": duration, "max_ttl": duration, "base_alpha": base_alpha, "mat": mat})

func spawn_ring(origin: Vector3, color: Color, max_radius: float, duration: float = 0.36) -> void:
	var mi := MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = 0.72
	tm.outer_radius = 1.0
	mi.mesh = tm
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color = color
	mat.emission_enabled = true
	mat.emission = Color(color.r, color.g, color.b)
	mat.emission_energy_multiplier = 1.45
	mi.material_override = mat
	add_child(mi)
	mi.global_position = origin
	_rings.append({"node": mi, "ttl": duration, "max_ttl": duration, "max_radius": max_radius, "mat": mat})

var _iron_deflect_last_sfx_ms: int = 0

func spawn_iron_deflect_fx(pos: Vector3, scale: float = 1.0, tint: Color = Color(1.0, 0.28, 0.20), play_sfx: bool = true) -> void:
	var sc := clampf(scale, 0.55, 2.5)
	# 1) 原版 IRONFX 序列帧叠加发光公告牌
	spawn_ra2_fx_billboard("IRONFX", pos, 2.35 * sc, true, 20.0, tint, 1.65)
	# 2) 双层能量偏折扩散环（外环主色 + 内环高光）
	spawn_ring(pos, Color(tint.r, tint.g, tint.b, 0.94), 2.75 * sc, 0.30)
	var inner_col := tint.lerp(Color(1.0, 0.88, 0.82), 0.45)
	spawn_ring(pos + Vector3(0.0, 0.14, 0.0), Color(inner_col.r, inner_col.g, inner_col.b, 0.88), 1.75 * sc, 0.22)
	# 3) 瞬时偏折点光源 + 弹反火星
	spawn_flash_light(pos, tint, 2.1 * sc, 9.2, 0.20)
	spawn_sparks_burst(pos, 7, inner_col, 4.0, 10.5, 0.34)
	# 4) 节流播原版 IronCurtainDeflect 金属能量弹反音效
	if play_sfx:
		var now_ms := Time.get_ticks_msec()
		if now_ms - _iron_deflect_last_sfx_ms >= 150:
			_iron_deflect_last_sfx_ms = now_ms
			Ra2Sfx.play("IronCurtainDeflect", Vector2.INF)

func spawn_shield_burst(origin: Vector3, max_radius: float) -> void:
	spawn_ring(origin, Color(1.0, 0.82, 0.24, 0.94), max_radius, 0.44)
	spawn_ring(origin + Vector3(0, 0.25, 0), Color(0.46, 0.88, 0.96, 0.88), max_radius * 0.72, 0.34)
	spawn_flash_light(origin + Vector3(0, 1.0, 0), Color(1.0, 0.80, 0.28), 2.8, 12.0, 0.32)
	spawn_sparks_burst(origin + Vector3(0, 0.5, 0), 16, Color(1.0, 0.84, 0.30), 6.5, 15.0, 0.55)
	spawn_ra2_fx_billboard("RING1", origin + Vector3(0, 0.65, 0), max_radius * 0.85, true, 20.0)

func spawn_puff(pos: Vector3, color: Color, base_scale: float = 0.8, duration: float = 0.36, rise_speed: float = 0.6) -> void:
	var mi := MeshInstance3D.new()
	var qm := QuadMesh.new()
	qm.size = Vector2(1.0, 1.0)
	mi.mesh = qm
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var mat := ShaderMaterial.new()
	mat.shader = SMOKE_SHADER
	mat.set_shader_parameter("smoke_color", color)
	mat.set_shader_parameter("seed_offset", randf() * 100.0)
	mat.set_shader_parameter("softness", 1.75)
	mi.material_override = mat
	add_child(mi)
	mi.global_position = pos
	mi.scale = Vector3.ONE * (base_scale * 0.65)
	_puffs.append({
		"node": mi,
		"ttl": duration,
		"max_ttl": duration,
		"base_scale": base_scale,
		"base_color": color,
		"rise_speed": rise_speed,
		"mat": mat,
	})

## 原版 RA2 导弹（GGI MissileLauncher / FV HoverMissile）：DRAGON 32 向 SHP 导弹 + LineTrailColor(216,216,255) 淡蓝白拉丝尾迹
func spawn_enemy_rocket(from_pos: Vector3, dir: Vector3, damage: float, warhead: String = "AP") -> void:
	_record_fx("rocket")
	spawn_ra2_fx_billboard("SGRYSMK1", from_pos, 1.05, false, 16.0, Color(0.92, 0.94, 0.98, 0.82), 1.0, 0.55)
	spawn_flash_light(from_pos, Color(1.0, 0.64, 0.24), 1.15, 5.5, 0.10)
	var holder := Node3D.new()
	add_child(holder)
	holder.global_position = from_pos
	var n_dir := dir.normalized()
	if n_dir.length_squared() < 0.001:
		n_dir = Vector3(0, 0, 1)
	var vel := n_dir * 18.5

	var dragon_anim: Dictionary = {}
	var dragon_mat: ShaderMaterial = null
	var sp := _create_ra2_sprite_billboard("DRAGON", 0.95, false, Color.WHITE, 1.25)
	if not sp.is_empty():
		holder.add_child(sp.node as Node3D)
		dragon_anim = sp.anim as Dictionary
		dragon_mat = sp.mat as ShaderMaterial
		_apply_fx_frame(dragon_mat, dragon_anim, _dragon_frame_for_dir(vel))
	else:
		var body := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = 0.05
		cm.bottom_radius = 0.08
		cm.height = 0.65
		body.mesh = cm
		body.rotation.x = PI * 0.5
		var mat := StandardMaterial3D.new()
		mat.albedo_color = Color(0.86, 0.88, 0.92)
		body.material_override = mat
		holder.add_child(body)

	# 导弹尾焰微小橙白喷口点
	var flame := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.09
	sm.height = 0.18
	flame.mesh = sm
	var fmat := StandardMaterial3D.new()
	fmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	fmat.albedo_color = Color(1.0, 0.82, 0.42)
	fmat.emission_enabled = true
	fmat.emission = Color(1.0, 0.56, 0.16)
	fmat.emission_energy_multiplier = 3.2
	flame.material_override = fmat
	flame.position = -n_dir * 0.28
	holder.add_child(flame)

	_rockets.append({
		"node": holder,
		"vel": vel,
		"damage": damage,
		"ttl": 3.6,
		"smoke_cd": 0.0,
		"trail_cd": 0.0,
		"prev_trail_pos": from_pos,
		"friendly": false,
		"radius": 3.2,
		"is_shell": false,
		"warhead": warhead,
		"dragon_anim": dragon_anim,
		"dragon_mat": dragon_mat,
	})

## 原版 RA2 坦克主炮（灰熊 105mm / 犀牛 120mm）：Anim=GUNFIRE + 120MM SHP 抛物线炮弹 + AP 穿甲爆
func spawn_tank_shell(from_pos: Vector3, dir: Vector3, damage: float, friendly: bool = false, warhead: String = "AP") -> void:
	_record_fx("cannon")
	var col := Color(1.0, 0.82, 0.36) if friendly else Color(1.0, 0.74, 0.30)
	spawn_ra2_fx_billboard("GUNFIRE", from_pos, 1.45, true, 20.0, Color(1.0, 0.92, 0.68), 1.45)
	spawn_flash_light(from_pos, col, 1.55, 7.0, 0.12)
	spawn_ra2_fx_billboard("SGRYSMK1", from_pos, 1.35, false, 14.0, Color(0.92, 0.92, 0.94, 0.78), 1.0, 0.75)
	var holder := Node3D.new()
	add_child(holder)
	holder.global_position = from_pos
	var n_dir := dir.normalized()
	if n_dir.length_squared() < 0.001:
		n_dir = Vector3(0, 0, -1)

	var sp := _create_ra2_sprite_billboard("120MM", 0.56, false, Color(1.0, 0.96, 0.84), 1.40)
	if not sp.is_empty():
		holder.add_child(sp.node as Node3D)
	else:
		var body := MeshInstance3D.new()
		var sm := SphereMesh.new()
		sm.radius = 0.14
		sm.height = 0.28
		body.mesh = sm
		var mat := StandardMaterial3D.new()
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.albedo_color = Color(1.0, 0.90, 0.58)
		mat.emission_enabled = true
		mat.emission = col
		mat.emission_energy_multiplier = 3.0
		body.material_override = mat
		holder.add_child(body)

	_rockets.append({
		"node": holder,
		"vel": n_dir * 34.0,
		"damage": damage,
		"ttl": 2.4,
		"smoke_cd": 0.0,
		"trail_cd": 0.0,
		"prev_trail_pos": from_pos,
		"friendly": friendly,
		"radius": 3.8,
		"is_shell": true,
		"warhead": warhead,
		"dragon_anim": {},
		"dragon_mat": null,
	})

## 起义迫击炮摩托大号燃烧瓶爆燃特效（完整复刻 FX_Soviet_MolCocktailBIGHit 四层原版特效 + 地面残火灼烧池）：
##   1. Soviet_Mol_Large_Balls   -> FXFire01.png (6x6 Alpha) 5 团环绕翻涌汽油大火球
##   2. Soviet_Mol_Large_Fire02  -> FXFire02.png (6x6 Alpha) 4 团延迟升腾黑烟烈焰柱
##   3. Soviet_Mol_Large_Fire01  -> FXFireScroll.png (4x4 Add) 8 簇贴地泼洒燃烧火舌
##   4. Soviet_Mol_Large_Embers  -> FXEmbersLight.png (2x2 Add) 飞升炽热余烬 + 3D 重力火星 + 暖橙火光 + 焦黑残迹
##   5. 地面持续燃烧残火区（3.5s 跳动烈焰与持续灼烧判定）
func spawn_molotov_explosion(pos: Vector3, radius: float = 6.5, burn_dps: float = 42.0, burn_duration: float = 3.5) -> void:
	_record_fx("explosion")
	_record_fx("explosion_large")
	_record_fx("molotov_explosion")
	var gy := _ground_y_at(pos)
	var base := Vector3(pos.x, maxf(gy + 0.08, pos.y), pos.z)
	var ground_base := Vector3(pos.x, gy + 0.08, pos.z)

	# 层 1：Soviet_Mol_Large_Balls（FXFire01 6x6 Alpha，5 团超大烈焰黑烟火球）
	for k in 5:
		var ang := (TAU * float(k) / 5.0) + randf_range(-0.35, 0.35)
		var dist := 0.0 if k == 0 else randf_range(0.75, minf(2.2, radius * 0.34))
		var off := Vector3(cos(ang) * dist, 1.05 + randf_range(0.0, 0.75), sin(ang) * dist)
		var sz := randf_range(3.9, 5.4) if k == 0 else randf_range(3.2, 4.6)
		if not spawn_grid_fx_billboard(
			MOLOTOV_FX_FIRE01, base + off, 6, 6, sz, false,
			randf_range(24.0, 30.0), Color(1.0, 0.94, 0.86, 0.96), 1.32,
			randf_range(0.75, 1.35), randf_range(0.32, 0.55), 0.0
		):
			spawn_puff(base + off, Color(1.0, 0.46, 0.12, 0.95), sz * 0.65, 0.65, 1.2)

	# 层 2：Soviet_Mol_Large_Fire02（FXFire02 6x6 Alpha，延迟 0.06s 升腾黑烟烈火柱）
	for k in 4:
		var ang := (TAU * float(k) / 4.0) + randf_range(-0.3, 0.3)
		var dist := randf_range(0.35, 1.45)
		var off := Vector3(cos(ang) * dist, 1.25 + float(k) * 0.25, sin(ang) * dist)
		spawn_grid_fx_billboard(
			MOLOTOV_FX_FIRE02, base + off, 6, 6, randf_range(3.8, 5.1), false,
			randf_range(20.0, 26.0), Color(0.95, 0.90, 0.85, 0.92), 1.18,
			randf_range(1.6, 2.5), randf_range(0.45, 0.75), 0.06 + float(k) * 0.03
		)

	# 层 3：Soviet_Mol_Large_Fire01（FXFireScroll 4x4 Add，8 簇贴地泼洒燃烧火舌）
	for k in 8:
		var ang := (TAU * float(k) / 8.0) + randf_range(-0.22, 0.22)
		var dist := randf_range(0.5, minf(3.0, radius * 0.48))
		var fx_x := ground_base.x + cos(ang) * dist
		var fx_z := ground_base.z + sin(ang) * dist
		var fx_pos := Vector3(fx_x, _ground_y_at(Vector3(fx_x, 0.0, fx_z)) + 0.82, fx_z)
		spawn_grid_fx_billboard(
			MOLOTOV_FX_FIRE_SCROLL, fx_pos, 4, 4, randf_range(2.1, 3.1), true,
			randf_range(16.0, 22.0), Color(1.0, 0.76, 0.36, 0.95), 1.45,
			randf_range(0.45, 0.95), 0.22, randf_range(0.0, 0.09)
		)

	# 层 4：Soviet_Mol_Large_Embers（FXEmbersLight 2x2 Add 橙金余烬 + 3D 飞溅火星 + 爆闪暖光 + 燃烧冲击波 + 焦黑残迹）
	for k in 3:
		var e_off := Vector3(randf_range(-1.1, 1.1), 1.1 + float(k) * 0.4, randf_range(-1.1, 1.1))
		spawn_grid_fx_billboard(
			MOLOTOV_FX_EMBERS, base + e_off, 2, 2, randf_range(3.2, 4.6), true,
			8.0, Color(1.0, 0.72, 0.24, 0.98), 1.65,
			randf_range(2.2, 3.4), -0.12, 0.0
		)
	spawn_flash_light(base + Vector3(0.0, 1.9, 0.0), Color(1.0, 0.56, 0.14), 3.6, 15.0, 0.45)
	spawn_sparks_burst(base + Vector3(0.0, 0.55, 0.0), 22, Color(1.0, 0.68, 0.18), 6.5, 16.5, 0.88)
	spawn_ring(Vector3(ground_base.x, ground_base.y + 0.10, ground_base.z), Color(1.0, 0.52, 0.12, 0.94), maxf(4.4, radius * 0.88), 0.46)
	spawn_ring(Vector3(ground_base.x, ground_base.y + 0.22, ground_base.z), Color(1.0, 0.82, 0.32, 0.88), maxf(2.8, radius * 0.56), 0.32)
	spawn_scorch(ground_base, clampf(radius * 0.65, 2.4, 4.4), 16.0)

	# 层 5：地面燃烧残火池（持续 3.5s，每 0.5s 灼烧池内敌军与敌方建筑）
	_spawn_molotov_fire_zone(ground_base, maxf(3.2, radius * 0.72), burn_dps, burn_duration)

func _spawn_molotov_fire_zone(pos: Vector3, burn_radius: float, burn_dps: float, duration: float) -> void:
	if _fire_zones.size() >= 6:
		var old: Dictionary = _fire_zones[0]
		_free_fire_zone(old)
		_fire_zones.remove_at(0)
	var flame_tex := _load_molotov_fx_tex(MOLOTOV_FX_FIRE_SCROLL)
	var flames: Array = []
	var count := 6
	for k in count:
		var ang := (TAU * float(k) / float(count)) + randf_range(-0.25, 0.25)
		var dist := 0.25 if k == 0 else randf_range(burn_radius * 0.26, burn_radius * 0.72)
		var fx_x := pos.x + cos(ang) * dist
		var fx_z := pos.z + sin(ang) * dist
		var fpos := Vector3(fx_x, _ground_y_at(Vector3(fx_x, 0.0, fx_z)) + 0.68, fx_z)
		var mi := MeshInstance3D.new()
		var qm := QuadMesh.new()
		var sz := randf_range(1.65, 2.35) if k == 0 else randf_range(1.30, 1.95)
		qm.size = Vector2(sz, sz * 1.15)
		mi.mesh = qm
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var fmat: Material = null
		if flame_tex != null:
			var smat := ShaderMaterial.new()
			smat.shader = FX_SPRITE_SHADER
			smat.set_shader_parameter("tex", flame_tex)
			smat.set_shader_parameter("brightness", 1.95)
			smat.set_shader_parameter("alpha_mult", 0.92)
			smat.set_shader_parameter("tint", Color(1.0, 0.78, 0.36, 1.0))
			_set_grid_uv(smat, randi() % 16, 4, 4)
			fmat = smat
		else:
			var fallback := StandardMaterial3D.new()
			fallback.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			fallback.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			fallback.albedo_color = Color(1.0, 0.52, 0.14, 0.85)
			fmat = fallback
		mi.material_override = fmat
		add_child(mi)
		mi.global_position = fpos
		flames.append({
			"node": mi,
			"mat": fmat,
			"age": randf_range(0.0, 1.0),
			"fps": randf_range(14.0, 19.0),
		})
	# 最多仅保留 1 个火池点光（其余由自发光 FXFireScroll 火焰承担），避免多个燃烧池叠加占满点光源槽位
	var fl: OmniLight3D = null
	var existing_fz_lights := 0
	for prev_fz in _fire_zones:
		if is_instance_valid(prev_fz.get("light")):
			existing_fz_lights += 1
	if existing_fz_lights < 1:
		fl = OmniLight3D.new()
		fl.light_color = Color(1.0, 0.50, 0.14)
		fl.light_energy = 1.65
		fl.omni_range = maxf(7.5, burn_radius * 2.0)
		fl.omni_attenuation = 1.8
		fl.shadow_enabled = false
		add_child(fl)
		fl.global_position = pos + Vector3(0.0, 1.1, 0.0)
	_fire_zones.append({
		"pos": pos,
		"radius": burn_radius,
		"ttl": duration,
		"max_ttl": duration,
		"tick_cd": 0.45,
		"burn_dps": burn_dps,
		"flames": flames,
		"light": fl,
		"smoke_cd": 0.18,
	})

func _free_fire_zone(fz: Dictionary) -> void:
	for fl_raw in fz.get("flames", []):
		if fl_raw is Dictionary and is_instance_valid(fl_raw.get("node")):
			(fl_raw.get("node") as Node).queue_free()
	if is_instance_valid(fz.get("light")):
		(fz.get("light") as Node).queue_free()

## 生成《红警3：起义时刻》迫击炮摩托原版 3D 燃烧瓶投射物（SUMOLOTOV + 瓶口 FXFireScroll 跳动烈焰）
func spawn_grenade(from_pos: Vector3, vel: Vector3, damage: float, radius: float = 6.5) -> void:
	_record_fx("grenade")
	_record_fx("molotov")
	var holder := Node3D.new()
	holder.name = "UprisingMolotovBottle"
	add_child(holder)
	holder.global_position = from_pos

	var spin_node := Node3D.new()
	spin_node.name = "BottleSpin"
	holder.add_child(spin_node)

	var model_info := _load_molotov_model()
	var neck_local := Vector3(0.0, 0.28, 0.0)
	if not model_info.is_empty():
		var mi := MeshInstance3D.new()
		mi.name = "SUMolotovMesh"
		mi.mesh = model_info.mesh as ArrayMesh
		mi.material_override = model_info.mat as StandardMaterial3D
		var sc: float = float(model_info.scale)
		var center: Vector3 = model_info.center
		mi.scale = Vector3.ONE * sc
		mi.position = -center * sc
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		spin_node.add_child(mi)
		neck_local = model_info.neck_local as Vector3
	else:
		# 资源缺失时优雅回退为简易瓶形而非纯红球
		var mi := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = 0.055
		cm.bottom_radius = 0.11
		cm.height = 0.46
		mi.mesh = cm
		var mat := StandardMaterial3D.new()
		mat.albedo_color = Color(0.24, 0.36, 0.34)
		mat.roughness = 0.22
		mat.metallic = 0.14
		mat.emission_enabled = true
		mat.emission = Color(1.0, 0.45, 0.12)
		mat.emission_energy_multiplier = 0.65
		mi.material_override = mat
		spin_node.add_child(mi)

	# 瓶口原版 FXBone01 火焰（Soviet_Mol_BottleFX -> FXFireScroll 4x4 循环烈焰）
	var flame_node := MeshInstance3D.new()
	flame_node.name = "BottleNeckFlame"
	var qm := QuadMesh.new()
	qm.size = Vector2(0.52, 0.62)
	flame_node.mesh = qm
	flame_node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	flame_node.position = neck_local + Vector3(0.0, 0.06, 0.0)
	var flame_tex := _load_molotov_fx_tex(MOLOTOV_FX_FIRE_SCROLL)
	var flame_mat: ShaderMaterial = null
	if flame_tex != null:
		flame_mat = ShaderMaterial.new()
		flame_mat.shader = FX_SPRITE_SHADER
		flame_mat.set_shader_parameter("tex", flame_tex)
		flame_mat.set_shader_parameter("brightness", 1.50)
		flame_mat.set_shader_parameter("alpha_mult", 1.0)
		flame_mat.set_shader_parameter("tint", Color(1.0, 0.80, 0.42, 1.0))
		_set_grid_uv(flame_mat, 0, 4, 4)
		flame_node.material_override = flame_mat
	else:
		var fmat := StandardMaterial3D.new()
		fmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		fmat.albedo_color = Color(1.0, 0.62, 0.18)
		flame_node.material_override = fmat
	spin_node.add_child(flame_node)

	# 飞行瓶口暖橙火光（单枚燃烧瓶短暂飞行约 1~2s，仅占 1 槽且烘托雪夜投掷层次）
	var bottle_light := OmniLight3D.new()
	bottle_light.name = "BottleFlameLight"
	bottle_light.light_color = Color(1.0, 0.56, 0.16)
	bottle_light.light_energy = 1.15
	bottle_light.omni_range = 4.8
	bottle_light.omni_attenuation = 1.8
	bottle_light.shadow_enabled = false
	bottle_light.position = neck_local
	spin_node.add_child(bottle_light)

	# 沿投掷方向对齐端对端翻滚轴
	var horiz := Vector3(vel.x, 0.0, vel.z)
	var spin_axis := Vector3(1.0, 0.0, 0.24).normalized()
	if horiz.length_squared() > 0.04:
		var fwd := horiz.normalized()
		spin_axis = fwd.cross(Vector3.UP).normalized()
		if spin_axis.length_squared() < 0.01:
			spin_axis = Vector3.RIGHT

	_grenades.append({
		"node": holder,
		"spin_node": spin_node,
		"flame_node": flame_node,
		"flame_mat": flame_mat,
		"flame_age": 0.0,
		"vel": vel,
		"damage": damage,
		"radius": radius,
		"ttl": 2.4,
		"smoke_cd": 0.0,
		"spin_axis": spin_axis,
	})

func active_danmaku_count() -> int:
	return _danmaku_orbs.size()

func active_hazard_count() -> int:
	return _hazard_zones.size()

func active_shockwave_count() -> int:
	return _shockwaves.size()

static func _ensure_boss_fx_meshes() -> void:
	if _danmaku_core_mesh == null:
		_danmaku_core_mesh = SphereMesh.new()
		_danmaku_core_mesh.radius = 0.52
		_danmaku_core_mesh.height = 1.04
		_danmaku_core_mesh.radial_segments = 10
		_danmaku_core_mesh.rings = 6
	if _danmaku_halo_mesh == null:
		_danmaku_halo_mesh = SphereMesh.new()
		_danmaku_halo_mesh.radius = 1.0
		_danmaku_halo_mesh.height = 2.0
		_danmaku_halo_mesh.radial_segments = 12
		_danmaku_halo_mesh.rings = 6
	if _hazard_fill_mesh == null:
		_hazard_fill_mesh = CylinderMesh.new()
		_hazard_fill_mesh.top_radius = 1.0
		_hazard_fill_mesh.bottom_radius = 1.0
		_hazard_fill_mesh.height = 0.06
		_hazard_fill_mesh.radial_segments = 24
	if _hazard_beam_mesh == null:
		_hazard_beam_mesh = CylinderMesh.new()
		_hazard_beam_mesh.top_radius = 0.14
		_hazard_beam_mesh.bottom_radius = 0.24
		_hazard_beam_mesh.height = 22.0
		_hazard_beam_mesh.radial_segments = 8

static func _basis_x_aligned(dir: Vector3) -> Basis:
	var d := dir.normalized()
	if d.length_squared() < 0.0001:
		return Basis.IDENTITY
	if d.dot(Vector3.RIGHT) < -0.999:
		return Basis(Vector3.UP, PI)
	return Basis(Quaternion(Vector3.RIGHT, d))

const UPRISING_FUTURE_FX_ROOT := "res://assets/ra3/expansion/future/fx/"
const UPRISING_TANK_FX_ROOT := "res://assets/ra3/soviet/tank_fx/"
static var _uprising_future_pres_cache: Dictionary = {}

## 懒加载并缓存《红警3：起义时刻》原版 3D 特效网格（支持默认 expansion/fx、future:<model> 与 tank_fx:<id>）
static func load_uprising_fx_asset(asset_id: String) -> Dictionary:
	var key := asset_id.to_lower().strip_edges()
	if key.is_empty():
		return {}
	if _uprising_fx_cache.has(key):
		return _uprising_fx_cache[key] as Dictionary
	var parsed: Dictionary = {}
	var tex_root := UPRISING_FX_ROOT
	if key.begins_with("future:"):
		var mname := key.substr(7)
		tex_root = UPRISING_FUTURE_FX_ROOT
		if _uprising_future_pres_cache.is_empty():
			var ppath := UPRISING_FUTURE_FX_ROOT + "presentation.json"
			if FileAccess.file_exists(ppath):
				var p_raw = JSON.parse_string(FileAccess.get_file_as_string(ppath))
				if p_raw is Dictionary:
					_uprising_future_pres_cache = p_raw as Dictionary
		var models: Dictionary = _uprising_future_pres_cache.get("models", {})
		var m_rec = models.get(mname, null)
		if m_rec is Dictionary:
			var parts: Array = (m_rec as Dictionary).get("parts", [])
			if not parts.is_empty() and parts[0] is Dictionary:
				parsed = parts[0] as Dictionary
	elif key.begins_with("tank_fx:"):
		var tname := key.substr(8)
		tex_root = UPRISING_TANK_FX_ROOT
		var tpath := UPRISING_TANK_FX_ROOT + tname + ".json"
		if FileAccess.file_exists(tpath):
			var t_raw = JSON.parse_string(FileAccess.get_file_as_string(tpath))
			if t_raw is Dictionary:
				parsed = t_raw as Dictionary
	else:
		var path := UPRISING_FX_ROOT + key + ".json"
		if FileAccess.file_exists(path):
			var p_raw = JSON.parse_string(FileAccess.get_file_as_string(path))
			if p_raw is Dictionary:
				parsed = p_raw as Dictionary
	if parsed.is_empty():
		_uprising_fx_cache[key] = {}
		return {}
	var mesh: ArrayMesh = RA3_GUNSHIP_MATERIAL.make_mesh(parsed)
	var rec := {
		"id": key,
		"source": parsed,
		"mesh": mesh,
		"aabb": mesh.get_aabb() if mesh != null else AABB(),
		"tex_root": tex_root,
	}
	_uprising_fx_cache[key] = rec
	return rec

## 构建《红警3：起义时刻》原版 3D 特效着色器材质（未来坦克 fxshield.fx 与先驱者/质子撞击炮/闪电环 FXLightning/fxprotoncollider.fx）
static func create_uprising_fx_material(
	asset_id: String,
	tint_override: Color = Color(-1.0, -1.0, -1.0, -1.0),
	emissive_scale: float = 1.0
) -> ShaderMaterial:
	var asset := load_uprising_fx_asset(asset_id)
	if asset.is_empty():
		return null
	var key := str(asset.get("id", ""))
	var tex_root := str(asset.get("tex_root", UPRISING_FX_ROOT))
	var source: Dictionary = asset.get("source", {})
	var native_mat: Dictionary = source.get("material", {})
	var textures: Dictionary = source.get("textures", {})
	var constants: Dictionary = native_mat.get("constants", {})
	var shader_name := str(native_mat.get("shader", "")).to_lower()
	if key == "neutron" or shader_name == "fxshield.fx":
		var mat := ShaderMaterial.new()
		mat.shader = RA3_EXPANSION_FX_SHADER
		mat.set_shader_parameter("shield", true)
		for pair in [["Texture_0", "diffuse_map"], ["Texture_1", "noise_map"], ["Texture_2", "mask_map"], ["TextureFadeOut", "fade_map"]]:
			if textures.has(pair[0]):
				var tpath := tex_root + str(textures[pair[0]])
				if not ResourceLoader.exists(tpath):
					tpath = UPRISING_FX_ROOT + str(textures[pair[0]])
				if ResourceLoader.exists(tpath):
					mat.set_shader_parameter(pair[1], load(tpath))
		for pair in [["EmissiveHDRMultipler", "emissive"], ["DisplaceScalar", "noise_scale"], ["DisplaceAmp", "amplitude"], ["DisplaceDivergenceAngle", "divergence"], ["DisplaceSpeed", "speed"]]:
			if constants.has(pair[0]):
				var val := float(constants[pair[0]][0])
				if pair[1] == "emissive":
					val *= emissive_scale
				mat.set_shader_parameter(pair[1], val)
		var coord_raw: Array = constants.get("DiffuseCoordOffset", [0.1, 0.1, 1.5, 1.5])
		mat.set_shader_parameter("coord", Vector4(float(coord_raw[0]), float(coord_raw[1]), float(coord_raw[2]), float(coord_raw[3])))
		if tint_override.r >= 0.0:
			mat.set_shader_parameter("tint", Vector3(tint_override.r, tint_override.g, tint_override.b))
		else:
			var col_raw: Array = constants.get("ColorDiffuseKey1", constants.get("ColorDiffuse", [0.65, 0.63, 1.0]))
			mat.set_shader_parameter("tint", Vector3(float(col_raw[0]), float(col_raw[1]), float(col_raw[2])))
		mat.set_shader_parameter("opacity", 1.0)
		return mat
	var gmat: ShaderMaterial = RA3_GUNSHIP_MATERIAL.create(native_mat, textures, tex_root)
	if gmat != null:
		if tint_override.r >= 0.0:
			gmat.set_shader_parameter("tint", Vector3(tint_override.r, tint_override.g, tint_override.b))
		if not is_equal_approx(emissive_scale, 1.0) and constants.has("EmissiveHDRMultipler"):
			gmat.set_shader_parameter("emissive", float(constants["EmissiveHDRMultipler"][0]) * emissive_scale)
		gmat.set_shader_parameter("opacity", 1.0)
	return gmat

## 3D 东方可躲避弹幕（支持一阶段 neutron/shell 与二阶段未来坦克 future_orb/future_star 及半空裂变母弹）
func spawn_danmaku_orb(
	origin: Vector3,
	vel: Vector3,
	radius: float = 0.44,
	col: Color = Color(0.32, 0.88, 1.0),
	damage: float = 16.0,
	warhead: String = "CometWH",
	ttl: float = 4.6,
	src_pos: Vector3 = Vector3.INF,
	style: String = "neutron",
	split_after: float = 0.0,
	split_count: int = 0
) -> void:
	_record_fx("danmaku_orb")
	_ensure_boss_fx_meshes()
	if _danmaku_orbs.size() >= 160:
		var old: Dictionary = _danmaku_orbs[0]
		if is_instance_valid(old.get("node")):
			(old.get("node") as Node).queue_free()
		_danmaku_orbs.remove_at(0)

	var root := Node3D.new()
	root.position = origin
	add_child(root)

	var resolved_style := style.to_lower()
	var asset_key := "neutron"
	match resolved_style:
		"neutron", "shell", "shell_vet":
			asset_key = resolved_style
		"future_orb":
			asset_key = "future:fxfutureprojectile"
		"future_orb_vet":
			asset_key = "future:fxfutureprojectile_vet"
		"future_star":
			asset_key = "future:fxfutureprojectile02"
		"future_star_vet":
			asset_key = "future:fxfutureprojectile02_vet"
		_:
			resolved_style = "neutron"
			asset_key = "neutron"

	var fx_asset := load_uprising_fx_asset(asset_key)
	var fx_node: MeshInstance3D = null
	var fx_mat: ShaderMaterial = null
	var spin_speed := 0.0

	if not fx_asset.is_empty() and fx_asset.get("mesh") is ArrayMesh:
		_record_fx("uprising_danmaku_" + resolved_style)
		fx_node = MeshInstance3D.new()
		fx_node.name = "UprisingDanmakuMesh"
		fx_node.mesh = fx_asset.get("mesh") as ArrayMesh
		fx_node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if resolved_style == "neutron":
			# 未来坦克原版 3D 中子电弧球（半径 13.612405），按弹幕旋臂颜色染色
			fx_mat = create_uprising_fx_material("neutron", col, 0.70)
			var n_sc := (radius * 1.38) / 13.612405
			fx_node.scale = Vector3.ONE * n_sc
			spin_speed = 2.8 if col.b >= col.r else -2.8
		elif resolved_style.begins_with("future_"):
			# 二阶段专属：起义未来坦克 3D 高能环刃电浆弹 / 星芒分裂弹（按自身 AABB 精准归一化至弹幕视觉半径）
			fx_mat = create_uprising_fx_material(asset_key, col, 0.95)
			var aabb_f: AABB = fx_asset.get("aabb", AABB())
			var max_ext := maxf(1.0, maxf(aabb_f.size.x, maxf(aabb_f.size.y, aabb_f.size.z)) * 0.5)
			var f_sc := (radius * (1.75 if resolved_style.begins_with("future_orb") else 1.55)) / max_ext
			fx_node.scale = Vector3.ONE * f_sc
			spin_speed = 5.2 if resolved_style.ends_with("_vet") else -4.6
			if fx_mat != null:
				fx_mat.set_shader_parameter("source_origin", Vector3(origin.x, -origin.z, origin.y))
		else:
			# 先驱者武装炮艇原版 3D 星芒质子重炮弹（沿 +X，半长 11.276，径向 3.906）
			fx_mat = create_uprising_fx_material(resolved_style, Color(-1.0, -1.0, -1.0, -1.0), 1.15)
			var local_sc := Vector3((radius * 2.25) / 11.276, (radius * 1.52) / 3.906, (radius * 1.52) / 3.906)
			fx_node.basis = _basis_x_aligned(vel).scaled_local(local_sc)
			if fx_mat != null:
				fx_mat.set_shader_parameter("source_origin", Vector3(origin.x, -origin.z, origin.y))
		fx_node.material_override = fx_mat
		root.add_child(fx_node)
	else:
		# 资源缺失时回退到基础辉光球
		var halo := MeshInstance3D.new()
		halo.name = "FallbackDanmakuHalo"
		halo.mesh = _danmaku_halo_mesh
		halo.scale = Vector3.ONE * radius
		halo.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var hmat := StandardMaterial3D.new()
		hmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		hmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		hmat.albedo_color = Color(col.r, col.g, col.b, 0.72)
		hmat.emission_enabled = true
		hmat.emission = col
		hmat.emission_energy_multiplier = 3.2
		halo.material_override = hmat
		root.add_child(halo)

	# 紧凑高对比灼热内核：防止第四幕雪地亮景下纯叠加发白导致弹幕中心难以读清
	var core := MeshInstance3D.new()
	core.name = "DanmakuCore"
	core.mesh = _danmaku_core_mesh
	core.scale = Vector3.ONE * (radius * (0.68 if resolved_style == "neutron" else 0.56))
	core.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var cmat := StandardMaterial3D.new()
	cmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	cmat.albedo_color = col.lerp(Color(1.0, 0.98, 0.94), 0.58)
	cmat.emission_enabled = true
	cmat.emission = col.lerp(Color(1.0, 0.96, 0.88), 0.45)
	cmat.emission_energy_multiplier = 3.6
	core.material_override = cmat
	root.add_child(core)

	_danmaku_orbs.append({
		"node": root,
		"fx_node": fx_node,
		"fx_mat": fx_mat,
		"core_mat": cmat,
		"fx_style": resolved_style,
		"vel": vel,
		"radius": radius,
		"damage": damage,
		"warhead": warhead,
		"ttl": ttl,
		"age": 0.0,
		"src_pos": src_pos if src_pos.is_finite() else origin,
		"color": col,
		"spin_speed": spin_speed,
		"split_after": split_after,
		"split_count": split_count,
		"friendly": false,
	})

## 炉火凹窝锅盖弹反：将半径内敌方飞行导弹、坦克炮弹与 Boss 3D 弹幕全部翻转归属为友方并加速反打回去！
func parry_projectiles_in_radius(origin: Vector3, radius: float, aim_dir: Vector3) -> Array:
	var parried: Array = []
	var aim_n := aim_dir.normalized() if aim_dir.length_squared() > 0.001 else Vector3(0.0, 0.0, -1.0)
	for rk_raw in _rockets:
		var rk: Dictionary = rk_raw
		if bool(rk.get("friendly", false)):
			continue
		var node: Node3D = rk.get("node", null)
		if not is_instance_valid(node):
			continue
		var p: Vector3 = node.global_position
		if p.distance_to(origin) <= radius:
			var old_vel: Vector3 = rk.get("vel", Vector3.ZERO)
			var spd := maxf(old_vel.length() * 1.45, 30.0)
			var back_dir := (-old_vel.normalized()) if old_vel.length_squared() > 0.01 else aim_n
			# 结合玩家准星与原路反向，保证弹反手感精准且必能顺着准星或原路反杀
			var refl_dir := (aim_n * 0.65 + back_dir * 0.35).normalized()
			rk["friendly"] = true
			rk["vel"] = refl_dir * spd
			rk["damage"] = float(rk.get("damage", 24.0)) * 1.85
			rk["ttl"] = maxf(float(rk.get("ttl", 1.5)), 3.2)
			var is_shell_rk := bool(rk.get("is_shell", false))
			spawn_tracer(p, p + refl_dir * 3.2, Color(1.0, 0.88, 0.32), 0.10, 0.20, 0.95)
			spawn_sparks_burst(p, 8, Color(1.0, 0.88, 0.32), 4.0, 9.5, 0.28)
			parried.append({
				"kind": "炮弹反弹" if is_shell_rk else "导弹反弹",
				"pos": p,
				"damage": float(rk.get("damage", 24.0)),
			})
	for orb_raw in _danmaku_orbs:
		var orb: Dictionary = orb_raw
		if bool(orb.get("friendly", false)):
			continue
		var onode: Node3D = orb.get("node", null)
		if not is_instance_valid(onode):
			continue
		var op: Vector3 = onode.global_position
		var orad := float(orb.get("radius", 0.5))
		if op.distance_to(origin) <= radius + orad:
			var src_p: Vector3 = orb.get("src_pos", op + aim_n * 18.0)
			var to_src := (src_p + Vector3(0.0, 1.6, 0.0)) - op
			var refl_dir := to_src.normalized() if to_src.length_squared() > 2.0 else aim_n
			var old_v: Vector3 = orb.get("vel", Vector3.ZERO)
			var spd := maxf(old_v.length() * 1.65, 24.0)
			orb["friendly"] = true
			orb["split_count"] = 0
			orb["vel"] = refl_dir * spd
			orb["damage"] = float(orb.get("damage", 16.0)) * 2.2
			orb["ttl"] = maxf(float(orb.get("ttl", 2.0)), 3.8)
			orb["age"] = 0.0
			orb["color"] = Color(1.0, 0.86, 0.28)
			var cmat = orb.get("core_mat", null)
			if cmat is StandardMaterial3D:
				(cmat as StandardMaterial3D).albedo_color = Color(1.0, 0.96, 0.65)
				(cmat as StandardMaterial3D).emission = Color(1.0, 0.84, 0.26)
				(cmat as StandardMaterial3D).emission_energy_multiplier = 4.6
			spawn_tracer(op, op + refl_dir * 3.0, Color(1.0, 0.88, 0.30), 0.11, 0.22, 0.95)
			spawn_sparks_burst(op, 7, Color(1.0, 0.88, 0.30), 3.8, 9.0, 0.26)
			parried.append({
				"kind": "弹幕反打",
				"pos": op,
				"damage": float(orb.get("damage", 16.0)),
			})
	return parried

## 定点危机：地面红圈倒计时填充预警 + 天基光棱打击（完全可走位/冲刺/翻滚躲避）
func spawn_boss_hazard_zone(
	pos: Vector3,
	radius: float = 3.6,
	warning_duration: float = 1.50,
	damage: float = 34.0,
	col: Color = Color(1.0, 0.24, 0.16),
	warhead: String = "CometWH"
) -> void:
	_record_fx("boss_hazard_zone")
	_ensure_boss_fx_meshes()
	var gy := _ground_y_at(pos)
	var gpos := Vector3(pos.x, gy + 0.06, pos.z)

	var root := Node3D.new()
	root.position = gpos
	add_child(root)

	var outer := MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = maxf(0.4, radius - 0.22)
	tm.outer_radius = radius
	tm.rings = 28
	tm.ring_segments = 8
	outer.mesh = tm
	outer.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var omat := StandardMaterial3D.new()
	omat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	omat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	omat.albedo_color = Color(col.r, col.g, col.b, 0.94)
	omat.emission_enabled = true
	omat.emission = col
	omat.emission_energy_multiplier = 3.2
	outer.material_override = omat
	root.add_child(outer)

	var fill := MeshInstance3D.new()
	fill.mesh = _hazard_fill_mesh
	fill.scale = Vector3(radius * 0.08, 1.0, radius * 0.08)
	fill.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var fmat := StandardMaterial3D.new()
	fmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	fmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	fmat.albedo_color = Color(col.r, col.g * 0.65, col.b * 0.45, 0.26)
	fmat.emission_enabled = true
	fmat.emission = col
	fmat.emission_energy_multiplier = 1.6
	fill.material_override = fmat
	root.add_child(fill)

	var beam := MeshInstance3D.new()
	beam.mesh = _hazard_beam_mesh
	beam.position = Vector3(0.0, 11.0, 0.0)
	beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var bmat := StandardMaterial3D.new()
	bmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	bmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	bmat.albedo_color = Color(col.r, col.g, col.b, 0.34)
	bmat.emission_enabled = true
	bmat.emission = col
	bmat.emission_energy_multiplier = 2.6
	beam.material_override = bmat
	root.add_child(beam)

	var dur := maxf(0.35, warning_duration)
	_hazard_zones.append({
		"node": root,
		"fill_node": fill,
		"beam_node": beam,
		"outer_mat": omat,
		"fill_mat": fmat,
		"beam_mat": bmat,
		"pos": gpos,
		"radius": radius,
		"ttl": dur,
		"max_ttl": dur,
		"damage": damage,
		"warhead": warhead,
		"color": col,
	})

## 地面高速扩张冲击波（采用《红警3：起义时刻》质子撞击炮原版 3D 冲击波 fxalliedprotoncolliderhitshockwave + 贴地螺旋波纹 hit01，按 [Space] 起跳或 [Alt/V] 翻滚越波！）
func spawn_boss_shockwave(
	origin: Vector3,
	start_radius: float = 3.2,
	max_radius: float = 30.0,
	speed: float = 13.5,
	ring_height: float = 0.82,
	damage: float = 24.0,
	col: Color = Color(1.0, 0.46, 0.18),
	warhead: String = "CometWH",
	variant: String = "normal"
) -> void:
	_record_fx("boss_shockwave")
	var gy := _ground_y_at(origin)
	var v_low := variant.to_lower()
	var is_lightning := v_low == "lightning"
	var is_vet := (v_low == "veteran") or (v_low == "normal" and col.g < 0.40)
	var sw_asset_id := "tank_fx:exlightningring" if is_lightning else ("fxalliedprotoncolliderhitshockwavev" if is_vet else "fxalliedprotoncolliderhitshockwave")
	var ground_asset_id := "fxalliedprotoncolliderhit03v" if is_lightning else ("fxalliedprotoncolliderhit01v" if is_vet else "fxalliedprotoncolliderhit01")
	var sw_asset := load_uprising_fx_asset(sw_asset_id)
	var ground_asset := load_uprising_fx_asset(ground_asset_id)

	var root := Node3D.new()
	root.position = Vector3(origin.x, gy + 0.08, origin.z)
	root.scale = Vector3(start_radius, 1.0, start_radius)
	add_child(root)

	var sw_node: MeshInstance3D = null
	var sw_mat: ShaderMaterial = null
	var ground_node: MeshInstance3D = null
	var ground_mat: ShaderMaterial = null
	var edge_mat: StandardMaterial3D = null

	if not sw_asset.is_empty() and sw_asset.get("mesh") is ArrayMesh:
		_record_fx("uprising_shockwave_" + ("lightning" if is_lightning else ("vet" if is_vet else "std")))
		sw_node = MeshInstance3D.new()
		sw_node.name = "UprisingShockwaveMesh"
		sw_node.mesh = sw_asset.get("mesh") as ArrayMesh
		sw_node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if is_lightning:
			# 起义原版 3D 高压电弧风暴环（exlightningring），按 AABB 精确归一化至贴地水平扩张环
			var laabb: AABB = sw_asset.get("aabb", AABB())
			var l_rad := maxf(1.0, maxf(laabb.size.x, laabb.size.z) * 0.5)
			var l_h := maxf(1.0, laabb.size.y)
			sw_node.position = Vector3(0.0, ring_height * 0.35, 0.0)
			sw_node.scale = Vector3(1.0 / l_rad, (ring_height * 1.45) / l_h, 1.0 / l_rad)
			sw_mat = create_uprising_fx_material(sw_asset_id, col, 1.35)
		else:
			# 原版冲击波对称轴为 +X（x∈[0.62,27.95]）、圆周在 YZ 平面（半径 27.87）；绕 Z 旋 +PI/2 后贴地水平扩张且高度对齐 ring_height
			sw_node.rotation = Vector3(0.0, 0.0, PI * 0.5)
			sw_node.scale = Vector3((ring_height * 2.15) / 27.945, 1.0 / 27.869, 1.0 / 27.869)
			sw_mat = create_uprising_fx_material(sw_asset_id, Color(-1.0, -1.0, -1.0, -1.0), 1.15)
		sw_node.material_override = sw_mat
		root.add_child(sw_node)
	else:
		# 资源缺失时回退到基础环形波
		var fallback := MeshInstance3D.new()
		fallback.name = "FallbackShockwaveRing"
		var tm := TorusMesh.new()
		tm.inner_radius = 0.90
		tm.outer_radius = 1.02
		tm.rings = 36
		tm.ring_segments = 10
		fallback.mesh = tm
		fallback.position = Vector3(0.0, ring_height * 0.40, 0.0)
		fallback.scale = Vector3(1.0, ring_height * 2.2, 1.0)
		fallback.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var fb_mat := StandardMaterial3D.new()
		fb_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		fb_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		fb_mat.albedo_color = Color(col.r, col.g, col.b, 0.88)
		fb_mat.emission_enabled = true
		fb_mat.emission = col
		fb_mat.emission_energy_multiplier = 3.6
		fallback.material_override = fb_mat
		root.add_child(fallback)
		edge_mat = fb_mat

	# 叠加起义原版贴地螺旋质子波纹（fxalliedprotoncolliderhit01，半径 64.0），强化地面能量流动感
	if not ground_asset.is_empty() and ground_asset.get("mesh") is ArrayMesh:
		ground_node = MeshInstance3D.new()
		ground_node.name = "UprisingShockwaveGround"
		ground_node.mesh = ground_asset.get("mesh") as ArrayMesh
		ground_node.position = Vector3(0.0, 0.06, 0.0)
		ground_node.scale = Vector3(1.0 / 64.0, 1.0, 1.0 / 64.0)
		ground_node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		ground_mat = create_uprising_fx_material(ground_asset_id, Color(-1.0, -1.0, -1.0, -1.0), 1.05)
		if ground_mat != null:
			ground_mat.set_shader_parameter("source_origin", Vector3(origin.x, -origin.z, origin.y))
		ground_node.material_override = ground_mat
		root.add_child(ground_node)

	# 细窄高对比地面起跳提示边，保证第四幕纯白雪地上也能精准读出冲击波波前位置
	if edge_mat == null:
		var edge := MeshInstance3D.new()
		edge.name = "ShockwaveContrastEdge"
		var em := TorusMesh.new()
		em.inner_radius = 0.965
		em.outer_radius = 1.005
		em.rings = 36
		em.ring_segments = 6
		edge.mesh = em
		edge.position = Vector3(0.0, 0.14, 0.0)
		edge.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		edge_mat = StandardMaterial3D.new()
		edge_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		edge_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		var edge_col := Color(1.0, 0.24, 0.14, 0.78) if is_vet else Color(1.0, 0.52, 0.18, 0.76)
		edge_mat.albedo_color = edge_col
		edge_mat.emission_enabled = true
		edge_mat.emission = Color(edge_col.r, edge_col.g, edge_col.b)
		edge_mat.emission_energy_multiplier = 2.6
		edge.material_override = edge_mat
		root.add_child(edge)

	_shockwaves.append({
		"node": root,
		"sw_node": sw_node,
		"ground_node": ground_node,
		"sw_mat": sw_mat,
		"ground_mat": ground_mat,
		"edge_mat": edge_mat,
		"origin": Vector3(origin.x, gy, origin.z),
		"radius": start_radius,
		"max_radius": max_radius,
		"speed": speed,
		"ring_height": ring_height,
		"damage": damage,
		"warhead": warhead,
		"age": 0.0,
		"player_checked": false,
		"hit_friendlies": {},
	})

## 起义原版质子撞击炮 3D 瞬态爆裂核（定点危机天基落雷 / Boss 破盾与转阶段使用）
func spawn_uprising_proton_burst(
	pos: Vector3,
	max_radius: float = 5.5,
	duration: float = 0.58,
	veteran: bool = true
) -> void:
	var core_id := "fxalliedprotoncolliderhitcorev" if veteran else "fxalliedprotoncolliderhitcore"
	var sw_id := "fxalliedprotoncolliderhitshockwavev" if veteran else "fxalliedprotoncolliderhitshockwave"
	var core_asset := load_uprising_fx_asset(core_id)
	var sw_asset := load_uprising_fx_asset(sw_id)
	if core_asset.is_empty() and sw_asset.is_empty():
		return
	_record_fx("uprising_proton_burst")
	var gy := _ground_y_at(pos)
	var root := Node3D.new()
	root.position = Vector3(pos.x, maxf(pos.y, gy + 0.12), pos.z)
	add_child(root)

	var core_node: MeshInstance3D = null
	var core_mat: ShaderMaterial = null
	if not core_asset.is_empty() and core_asset.get("mesh") is ArrayMesh:
		core_node = MeshInstance3D.new()
		core_node.name = "UprisingProtonCore"
		core_node.mesh = core_asset.get("mesh") as ArrayMesh
		core_node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		core_mat = create_uprising_fx_material(core_id, Color(-1.0, -1.0, -1.0, -1.0), 0.45)
		core_node.material_override = core_mat
		var s0 := maxf(0.35, max_radius * 0.22) / 71.293
		core_node.scale = Vector3.ONE * s0
		root.add_child(core_node)

	var ring_node: MeshInstance3D = null
	var ring_mat: ShaderMaterial = null
	if not sw_asset.is_empty() and sw_asset.get("mesh") is ArrayMesh:
		ring_node = MeshInstance3D.new()
		ring_node.name = "UprisingProtonRing"
		ring_node.mesh = sw_asset.get("mesh") as ArrayMesh
		ring_node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		ring_node.rotation = Vector3(0.0, 0.0, PI * 0.5)
		ring_mat = create_uprising_fx_material(sw_id, Color(-1.0, -1.0, -1.0, -1.0), 1.0)
		ring_node.material_override = ring_mat
		var r0 := maxf(0.6, max_radius * 0.25)
		ring_node.scale = Vector3(1.15 / 27.945, r0 / 27.869, r0 / 27.869)
		root.add_child(ring_node)

	var dur := maxf(0.20, duration)
	_uprising_bursts.append({
		"node": root,
		"core_node": core_node,
		"core_mat": core_mat,
		"ring_node": ring_node,
		"ring_mat": ring_mat,
		"age": 0.0,
		"ttl": dur,
		"max_ttl": dur,
		"start_radius": maxf(0.5, max_radius * 0.22),
		"max_radius": max_radius,
	})

## 二阶段专属起义特效：未来坦克 X-1 原版 3D 中子聚能塔柱（exfuturetankcharge，用于转场觉醒与大招聚能）
func spawn_uprising_future_charge(pos: Vector3, max_radius: float = 7.0, duration: float = 1.65, col: Color = Color(0.68, 0.42, 1.0)) -> void:
	var chg_asset := load_uprising_fx_asset("future:exfuturetankcharge")
	if chg_asset.is_empty() or not (chg_asset.get("mesh") is ArrayMesh):
		return
	_record_fx("uprising_future_charge")
	var gy := _ground_y_at(pos)
	var root := Node3D.new()
	root.position = Vector3(pos.x, maxf(pos.y, gy + 0.15), pos.z)
	add_child(root)
	var c_node := MeshInstance3D.new()
	c_node.name = "UprisingFutureChargePillar"
	c_node.mesh = chg_asset.get("mesh") as ArrayMesh
	c_node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var c_mat := create_uprising_fx_material("future:exfuturetankcharge", col, 0.65)
	c_node.material_override = c_mat
	var aabb_c: AABB = chg_asset.get("aabb", AABB())
	var ref_r := maxf(1.0, maxf(aabb_c.size.x, aabb_c.size.z) * 0.5)
	c_node.scale = Vector3.ONE * ((max_radius * 0.45) / ref_r)
	root.add_child(c_node)
	var dur := maxf(0.25, duration)
	_uprising_bursts.append({
		"node": root,
		"core_node": c_node,
		"core_mat": c_mat,
		"core_ref_r": ref_r,
		"ring_node": null,
		"ring_mat": null,
		"age": 0.0,
		"ttl": dur,
		"max_ttl": dur,
		"start_radius": maxf(1.0, max_radius * 0.45),
		"max_radius": max_radius * 1.35,
	})

## 二阶段专属起义特效：质子撞击炮 3D 立体裂变光柱（fxalliedprotoncolliderhit03v + hit05v）
func spawn_uprising_fission_pillar(pos: Vector3, max_radius: float = 4.6, duration: float = 0.72) -> void:
	var p3 := load_uprising_fx_asset("fxalliedprotoncolliderhit03v")
	var p5 := load_uprising_fx_asset("fxalliedprotoncolliderhit05v")
	if p3.is_empty() and p5.is_empty():
		spawn_uprising_proton_burst(pos, max_radius, duration, true)
		return
	_record_fx("uprising_fission_pillar")
	var gy := _ground_y_at(pos)
	var root := Node3D.new()
	root.position = Vector3(pos.x, maxf(pos.y, gy + 0.10), pos.z)
	add_child(root)
	var c_node: MeshInstance3D = null
	var c_mat: ShaderMaterial = null
	var ref_r := 40.0
	if not p3.is_empty() and p3.get("mesh") is ArrayMesh:
		c_node = MeshInstance3D.new()
		c_node.name = "UprisingFissionPillar"
		c_node.mesh = p3.get("mesh") as ArrayMesh
		c_node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		c_mat = create_uprising_fx_material("fxalliedprotoncolliderhit03v", Color(0.86, 0.34, 1.0), 1.15)
		c_node.material_override = c_mat
		var aabb3: AABB = p3.get("aabb", AABB())
		ref_r = maxf(1.0, maxf(aabb3.size.x, aabb3.size.z) * 0.5)
		c_node.scale = Vector3.ONE * ((max_radius * 0.45) / ref_r)
		root.add_child(c_node)
	var r_node: MeshInstance3D = null
	var r_mat: ShaderMaterial = null
	if not p5.is_empty() and p5.get("mesh") is ArrayMesh:
		r_node = MeshInstance3D.new()
		r_node.name = "UprisingFissionDome"
		r_node.mesh = p5.get("mesh") as ArrayMesh
		r_node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		r_mat = create_uprising_fx_material("fxalliedprotoncolliderhit05v", Color(1.0, 0.32, 0.62), 0.95)
		r_node.material_override = r_mat
		var aabb5: AABB = p5.get("aabb", AABB())
		var r5 := maxf(1.0, maxf(aabb5.size.x, aabb5.size.z) * 0.5)
		r_node.scale = Vector3.ONE * ((max_radius * 0.55) / r5)
		root.add_child(r_node)
	var dur := maxf(0.25, duration)
	_uprising_bursts.append({
		"node": root,
		"core_node": c_node,
		"core_mat": c_mat,
		"core_ref_r": ref_r,
		"ring_node": r_node,
		"ring_mat": r_mat,
		"ring_uniform_ref": 42.0,
		"age": 0.0,
		"ttl": dur,
		"max_ttl": dur,
		"start_radius": maxf(0.8, max_radius * 0.35),
		"max_radius": max_radius * 1.45,
	})

## 二阶段专属起义特效：未来坦克双联离子切割激光束（FXAlliedFutureLaser.png + FXAlliedFutureElec.png）
func spawn_uprising_future_laser(from_pos: Vector3, to_pos: Vector3, col: Color = Color(0.54, 0.88, 1.0, 0.96), width: float = 0.52, ttl: float = 0.14) -> void:
	_record_fx("uprising_future_laser")
	spawn_ra3_textured_beam(from_pos, to_pos, UPRISING_FUTURE_FX_ROOT + "FXAlliedFutureLaser.png", col, width, ttl, -14.0, 3.6)
	spawn_ra3_textured_beam(from_pos, to_pos, UPRISING_FUTURE_FX_ROOT + "FXAlliedFutureElec.png", Color(0.96, 0.54, 1.0, 0.85), width * 0.68, ttl, 18.0, 3.0)

func clear_all() -> void:
	for arr in [_tracers, _ra3_beams, _ra3_quads, _bolts, _rings, _puffs, _sparks, _lights, _anim_sprites, _grid_sprites, _scorches, _rockets, _grenades, _danmaku_orbs, _hazard_zones, _shockwaves, _uprising_bursts]:
		for item in arr:
			if item is Dictionary and is_instance_valid(item.get("node")):
				(item.get("node") as Node).queue_free()
		arr.clear()
	for col_raw in _collapses:
		if is_instance_valid(col_raw):
			(col_raw as Node).queue_free()
	_collapses.clear()
	for eb in _electric_bolts:
		if eb is Dictionary and is_instance_valid(eb.get("root")):
			(eb.get("root") as Node).queue_free()
	_electric_bolts.clear()
	for rb in _rad_beams:
		if rb is Dictionary and is_instance_valid(rb.get("root")):
			(rb.get("root") as Node).queue_free()
	_rad_beams.clear()
	for fz in _fire_zones:
		if fz is Dictionary:
			_free_fire_zone(fz)
	_fire_zones.clear()
	_delayed_blasts.clear()
	for sp in _sfx_players:
		if is_instance_valid(sp):
			sp.stop()

func step_fx(dt: float, player_pos: Vector3, radio_pos: Vector3, has_radio_target: bool = true, extra_targets: Array = [], friendly_hit_pts: Array = [], player_height_stand: float = 1.68) -> void:
	# 建筑多段连锁殉爆调度
	for i in range(_delayed_blasts.size() - 1, -1, -1):
		var db: Dictionary = _delayed_blasts[i]
		db.timer = float(db.timer) - dt
		if float(db.timer) <= 0.0:
			spawn_explosion(db.pos as Vector3, str(db.tier), float(db.radius))
			Ra2Sfx.play("Explosion09", Vector2.INF)
			_delayed_blasts.remove_at(i)

	for i in range(_anim_sprites.size() - 1, -1, -1):
		var sp: Dictionary = _anim_sprites[i]
		var node: Node3D = sp.node
		if not is_instance_valid(node):
			_anim_sprites.remove_at(i)
			continue
		sp.age = float(sp.age) + dt
		var f := int(floor(float(sp.age) * float(sp.fps)))
		var cnt := int(sp.count)
		if f >= cnt:
			node.queue_free()
			_anim_sprites.remove_at(i)
		else:
			_apply_fx_frame(sp.mat as ShaderMaterial, sp.anim as Dictionary, f)
			var tail := 1.0 - maxf(0.0, (float(f) / maxf(1.0, float(cnt)) - 0.65) / 0.35)
			(sp.mat as ShaderMaterial).set_shader_parameter("alpha_mult", clampf(tail, 0.0, 1.0))
			var sp_rise := float(sp.get("rise", 0.0))
			if absf(sp_rise) > 0.001:
				node.global_position.y += sp_rise * dt

	# 起义原版规则网格序列帧特效推进（FXFire01 / FXFire02 / FXFireScroll / FXEmbersLight）
	for i in range(_grid_sprites.size() - 1, -1, -1):
		var gs: Dictionary = _grid_sprites[i]
		var gnode_s: Node3D = gs.node
		if not is_instance_valid(gnode_s):
			_grid_sprites.remove_at(i)
			continue
		var dly := float(gs.delay)
		if dly > 0.0:
			gs.delay = dly - dt
			if float(gs.delay) > 0.0:
				continue
			gnode_s.visible = true
		gs.age = float(gs.age) + dt
		var f := int(floor(float(gs.age) * float(gs.fps)))
		var cnt := int(gs.count)
		if f >= cnt:
			gnode_s.queue_free()
			_grid_sprites.remove_at(i)
		else:
			var smat := gs.mat as ShaderMaterial
			_set_grid_uv(smat, f, int(gs.cols), int(gs.rows))
			var prog := float(f) / maxf(1.0, float(cnt))
			var tail := 1.0 - maxf(0.0, (prog - 0.70) / 0.30)
			smat.set_shader_parameter("alpha_mult", clampf(tail, 0.0, 1.0))
			var rise := float(gs.rise)
			if absf(rise) > 0.001:
				gnode_s.global_position.y += rise * dt
			var grow := float(gs.grow)
			if absf(grow) > 0.001:
				var sc := maxf(0.25, float(gs.base_scale) + grow * float(gs.age))
				gnode_s.scale = Vector3.ONE * sc

	# 燃烧瓶地面残火池更新（跳动火舌 + 火光摇曳 + 黑烟 + 持续灼烧伤害 Tick）
	for i in range(_fire_zones.size() - 1, -1, -1):
		var fz: Dictionary = _fire_zones[i]
		fz.ttl = float(fz.ttl) - dt
		if float(fz.ttl) <= 0.0:
			_free_fire_zone(fz)
			_fire_zones.remove_at(i)
			continue
		var life_ratio := clampf(float(fz.ttl) / maxf(0.01, float(fz.max_ttl)), 0.0, 1.0)
		var fade := clampf(life_ratio / 0.28, 0.0, 1.0)
		for fl_raw in fz.get("flames", []):
			if not (fl_raw is Dictionary):
				continue
			var fn: Node3D = fl_raw.get("node")
			if not is_instance_valid(fn):
				continue
			fl_raw.age = float(fl_raw.age) + dt
			var fmat = fl_raw.get("mat")
			if fmat is ShaderMaterial:
				var frame_idx := int(floor(float(fl_raw.age) * float(fl_raw.fps))) % 16
				_set_grid_uv(fmat as ShaderMaterial, frame_idx, 4, 4)
				(fmat as ShaderMaterial).set_shader_parameter("alpha_mult", 0.92 * fade)
			fn.scale = Vector3.ONE * lerpf(0.55, 1.0, fade)
		var fz_light: OmniLight3D = fz.get("light")
		if is_instance_valid(fz_light):
			var flicker := 0.85 + 0.15 * sin(float(fz.ttl) * 23.0)
			fz_light.light_energy = 1.65 * fade * flicker
		fz.smoke_cd = float(fz.smoke_cd) - dt
		if float(fz.smoke_cd) <= 0.0:
			fz.smoke_cd = 0.26
			var fz_pos: Vector3 = fz.pos
			var rad_f: float = float(fz.radius) * 0.55
			var s_off := Vector3(randf_range(-rad_f, rad_f), 0.9, randf_range(-rad_f, rad_f))
			spawn_puff(fz_pos + s_off, Color(0.14, 0.13, 0.14, 0.52 * fade), 1.35, 0.85, 1.45)
		fz.tick_cd = float(fz.tick_cd) - dt
		if float(fz.tick_cd) <= 0.0:
			fz.tick_cd = 0.50
			molotov_burn_tick.emit(fz.pos as Vector3, float(fz.radius), float(fz.burn_dps) * 0.50)

	for i in range(_lights.size() - 1, -1, -1):
		var lt: Dictionary = _lights[i]
		var lnode: OmniLight3D = lt.node
		lt.ttl -= dt
		if float(lt.ttl) <= 0.0 or not is_instance_valid(lnode):
			if is_instance_valid(lnode):
				lnode.visible = false
				lnode.light_energy = 0.0
				lnode.queue_free()
			_lights.remove_at(i)
		else:
			var r := clampf(float(lt.ttl) / maxf(0.001, float(lt.max_ttl)), 0.0, 1.0)
			lnode.light_energy = float(lt.base_energy) * (r * r)

	for i in range(_sparks.size() - 1, -1, -1):
		var sk: Dictionary = _sparks[i]
		var snode: Node3D = sk.node
		sk.ttl -= dt
		if float(sk.ttl) <= 0.0 or not is_instance_valid(snode):
			if is_instance_valid(snode):
				snode.queue_free()
			_sparks.remove_at(i)
			continue
		var v: Vector3 = sk.vel
		v.y -= 24.0 * dt
		var np := snode.global_position + v * dt
		if np.y < 0.08:
			np.y = 0.08
			v.y = absf(v.y) * 0.32
			v.x *= 0.62
			v.z *= 0.62
		sk.vel = v
		snode.global_position = np
		if v.length_squared() > 0.2:
			var target_l := np + v
			if absf(v.normalized().dot(Vector3.UP)) < 0.98:
				snode.look_at(target_l, Vector3.UP)
		var r := clampf(float(sk.ttl) / maxf(0.001, float(sk.max_ttl)), 0.0, 1.0)
		(sk.mat as StandardMaterial3D).albedo_color.a = r

	for i in range(_scorches.size() - 1, -1, -1):
		var sc: Dictionary = _scorches[i]
		var scnode: Node3D = sc.node
		sc.ttl -= dt
		if float(sc.ttl) <= 0.0 or not is_instance_valid(scnode):
			if is_instance_valid(scnode):
				scnode.queue_free()
			_scorches.remove_at(i)
		elif float(sc.ttl) < 3.0:
			(sc.mat as StandardMaterial3D).albedo_color.a = clampf(float(sc.ttl) / 3.0, 0.0, 1.0) * 0.72

	# 原版 YR 三股 15Hz 抖动电弧（EBolt）推进
	for i in range(_electric_bolts.size() - 1, -1, -1):
		var eb: Dictionary = _electric_bolts[i]
		eb.ttl = float(eb.ttl) - dt
		var root_eb: Node3D = eb.get("root")
		if float(eb.ttl) <= 0.0 or not is_instance_valid(root_eb):
			if is_instance_valid(root_eb):
				root_eb.queue_free()
			_electric_bolts.remove_at(i)
			continue
		eb.reshape_cd = float(eb.reshape_cd) - dt
		if float(eb.reshape_cd) <= 0.0:
			eb.reshape_cd = 1.0 / 15.0
			_reshape_electric_bolt(eb)
		var eb_ratio := clampf(float(eb.ttl) / maxf(0.001, float(eb.max_ttl)), 0.0, 1.0)
		var eb_mats: Array = eb.get("mats", [])
		for m_idx in eb_mats.size():
			var em := eb_mats[m_idx] as StandardMaterial3D
			if em != null:
				em.albedo_color.a = eb_ratio * (0.96 if m_idx == 2 else 0.86)

	# 原版超时空 RadBeam 脉动波环串推进
	for i in range(_rad_beams.size() - 1, -1, -1):
		var rb: Dictionary = _rad_beams[i]
		rb.ttl = float(rb.ttl) - dt
		var root_rb: Node3D = rb.get("root")
		if float(rb.ttl) <= 0.0 or not is_instance_valid(root_rb):
			if is_instance_valid(root_rb):
				root_rb.queue_free()
			_rad_beams.remove_at(i)
			continue
		var prog := 1.0 - clampf(float(rb.ttl) / maxf(0.001, float(rb.max_ttl)), 0.0, 1.0)
		var rb_mat := rb.get("mat") as StandardMaterial3D
		if rb_mat != null:
			rb_mat.albedo_color.a = (1.0 - prog) * 0.90
		for rr_raw in rb.get("rings", []):
			var rnode := rr_raw.get("node") as Node3D
			if is_instance_valid(rnode):
				var phase_wave := 0.85 + 0.55 * sin((prog * 2.5 + float(rr_raw.get("frac", 0.0))) * TAU)
				var sc_r := clampf(phase_wave * (0.8 + prog * 0.7), 0.4, 2.2)
				rnode.scale = Vector3(sc_r, 1.0, sc_r)

	# RA3 建筑原版贴图流动光束推进（FXAlliedPrismBeam / FXLightning / FXTracer）
	for i in range(_ra3_beams.size() - 1, -1, -1):
		var rb_s: Dictionary = _ra3_beams[i]
		rb_s.ttl = float(rb_s.ttl) - dt
		var bnode: Node3D = rb_s.node
		if float(rb_s.ttl) <= 0.0 or not is_instance_valid(bnode):
			if is_instance_valid(bnode):
				bnode.queue_free()
			_ra3_beams.remove_at(i)
		elif rb_s.mat is ShaderMaterial:
			var r_b := clampf(float(rb_s.ttl) / maxf(0.001, float(rb_s.max_ttl)), 0.0, 1.0)
			(rb_s.mat as ShaderMaterial).set_shader_parameter("alpha_mult", r_b * float(rb_s.base_alpha))

	# RA3 建筑原版炮口闪焰/爆花贴图推进
	for i in range(_ra3_quads.size() - 1, -1, -1):
		var rq: Dictionary = _ra3_quads[i]
		rq.ttl = float(rq.ttl) - dt
		var qnode: Node3D = rq.node
		if float(rq.ttl) <= 0.0 or not is_instance_valid(qnode):
			if is_instance_valid(qnode):
				qnode.queue_free()
			_ra3_quads.remove_at(i)
		else:
			var r_q := clampf(float(rq.ttl) / maxf(0.001, float(rq.max_ttl)), 0.0, 1.0)
			if rq.mat is ShaderMaterial:
				(rq.mat as ShaderMaterial).set_shader_parameter("alpha_mult", r_q)
			var age_q := float(rq.max_ttl) - float(rq.ttl)
			qnode.scale = Vector3.ONE * (float(rq.base_scale) + float(rq.grow) * age_q)
			if absf(float(rq.rise)) > 0.001:
				qnode.global_position.y += float(rq.rise) * dt

	# RA3 原版 12 座建筑 3D 物理坍塌碎块演出推进
	for i in range(_collapses.size() - 1, -1, -1):
		var col := _collapses[i] as ChroniclesRa3StructureCollapse
		if not is_instance_valid(col) or not col.step_collapse(dt, self):
			if is_instance_valid(col):
				col.queue_free()
			_collapses.remove_at(i)

	for i in range(_tracers.size() - 1, -1, -1):
		var t: Dictionary = _tracers[i]
		t.ttl -= dt
		if t.ttl <= 0.0 or not is_instance_valid(t.node):
			if is_instance_valid(t.node):
				t.node.queue_free()
			_tracers.remove_at(i)
		elif t.has("mat") and t.mat != null:
			var ratio := clampf(float(t.ttl) / maxf(0.001, float(t.max_ttl)), 0.0, 1.0)
			(t.mat as StandardMaterial3D).albedo_color.a = ratio * float(t.get("base_alpha", 0.88))

	for i in range(_bolts.size() - 1, -1, -1):
		var b: Dictionary = _bolts[i]
		var node: Node3D = b.node
		if not is_instance_valid(node):
			_bolts.remove_at(i)
			continue
		b.traveled = float(b.traveled) + float(b.speed) * dt
		if float(b.traveled) >= float(b.dist):
			var impact_tier := str(b.get("impact_tier", ""))
			if not impact_tier.is_empty():
				spawn_explosion(b.to as Vector3, impact_tier, 2.2)
			elif float(b.get("hit_scale", 0.0)) > 0.01:
				var hc: Color = b.hit_col
				spawn_puff(b.to as Vector3, Color(hc.r, hc.g, hc.b, 0.72), float(b.hit_scale), 0.14, 0.35)
			node.queue_free()
			_bolts.remove_at(i)
		else:
			var frac := clampf(float(b.traveled) / maxf(0.01, float(b.dist)), 0.0, 1.0)
			var pos_b := (b.from as Vector3) + (b.dir as Vector3) * float(b.traveled)
			var arc_h := float(b.get("arc_h", 0.0))
			if arc_h > 0.001:
				pos_b.y += sin(frac * PI) * arc_h
			node.global_position = pos_b

	for i in range(_rings.size() - 1, -1, -1):
		var r: Dictionary = _rings[i]
		r.ttl -= dt
		if r.ttl <= 0.0 or not is_instance_valid(r.node):
			if is_instance_valid(r.node):
				r.node.queue_free()
			_rings.remove_at(i)
		else:
			var p := 1.0 - float(r.ttl) / float(r.max_ttl)
			var sc := lerpf(0.6, float(r.max_radius), p)
			r.node.scale = Vector3(sc, 1.0, sc)
			(r.mat as StandardMaterial3D).albedo_color.a = (1.0 - p) * 0.92

	for i in range(_puffs.size() - 1, -1, -1):
		var pf: Dictionary = _puffs[i]
		pf.ttl -= dt
		if pf.ttl <= 0.0 or not is_instance_valid(pf.node):
			if is_instance_valid(pf.node):
				pf.node.queue_free()
			_puffs.remove_at(i)
		else:
			var p := 1.0 - float(pf.ttl) / maxf(0.001, float(pf.max_ttl))
			var sc := float(pf.base_scale) * (0.65 + p * 1.45)
			pf.node.scale = Vector3.ONE * sc
			(pf.node as Node3D).global_position.y += float(pf.get("rise_speed", 0.6)) * dt
			var base_col: Color = pf.get("base_color", Color(0.16, 0.16, 0.18, 0.82))
			var cur_a := (1.0 - p) * base_col.a
			if pf.mat is ShaderMaterial:
				(pf.mat as ShaderMaterial).set_shader_parameter("smoke_color", Color(base_col.r, base_col.g, base_col.b, cur_a))
			elif pf.mat is StandardMaterial3D:
				(pf.mat as StandardMaterial3D).albedo_color.a = cur_a

	for i in range(_rockets.size() - 1, -1, -1):
		var rk: Dictionary = _rockets[i]
		rk.ttl -= dt
		var node: Node3D = rk.node
		if not is_instance_valid(node):
			_rockets.remove_at(i)
			continue
		var prev_pos: Vector3 = node.global_position
		var vel: Vector3 = rk.vel
		if bool(rk.get("is_shell", false)):
			vel.y -= 3.2 * dt
			rk.vel = vel
		var next_pos: Vector3 = prev_pos + vel * dt
		node.global_position = next_pos
		var is_shell_rk := bool(rk.get("is_shell", false))
		if not is_shell_rk:
			# 原版 DRAGON 导弹：实时按摄像机视角更新 32 方向 SHP 帧 + LineTrailColor(216,216,255) 淡蓝白拉丝尾迹
			var d_mat = rk.get("dragon_mat", null)
			var d_anim: Dictionary = rk.get("dragon_anim", {})
			if d_mat is ShaderMaterial and not d_anim.is_empty():
				_apply_fx_frame(d_mat as ShaderMaterial, d_anim, _dragon_frame_for_dir(vel))
			rk.trail_cd = float(rk.get("trail_cd", 0.0)) - dt
			if float(rk.trail_cd) <= 0.0:
				rk.trail_cd = 0.032
				var p_tail: Vector3 = rk.get("prev_trail_pos", prev_pos)
				if p_tail.distance_squared_to(next_pos) > 0.02:
					spawn_tracer(p_tail, next_pos, Color8(216, 216, 255), 0.055, 0.34, 0.72)
					rk.prev_trail_pos = next_pos
		rk.smoke_cd = float(rk.get("smoke_cd", 0.0)) - dt
		if float(rk.smoke_cd) <= 0.0:
			rk.smoke_cd = 0.065 if is_shell_rk else 0.075
			if is_shell_rk:
				spawn_puff(prev_pos, Color(0.76, 0.78, 0.82, 0.36), 0.36, 0.22, 0.35)
			else:
				spawn_puff(prev_pos, Color(0.84, 0.86, 0.94, 0.42), 0.42, 0.26, 0.45)

		var is_friendly := bool(rk.get("friendly", false))
		var ground_h := _ground_y_at(next_pos)
		var hit: bool = float(rk.ttl) <= 0.0 or next_pos.y <= ground_h + 0.22
		if not hit and not is_friendly:
			hit = (
				next_pos.distance_to(player_pos + Vector3(0, 1.0, 0)) <= 1.25
				or (has_radio_target and next_pos.distance_to(radio_pos + Vector3(0, 1.0, 0)) <= 1.85)
			)
			if not hit and not friendly_hit_pts.is_empty():
				for fpos_raw in friendly_hit_pts:
					var fpos: Vector3 = fpos_raw
					if next_pos.distance_to(fpos) <= 1.65:
						hit = true
						break
		if not hit and is_friendly and not extra_targets.is_empty():
			for tpos_raw in extra_targets:
				var tpos: Vector3 = tpos_raw.get("pos", Vector3.ZERO) if (tpos_raw is Dictionary) else (tpos_raw as Vector3)
				var trad: float = float(tpos_raw.get("radius", 1.45)) if (tpos_raw is Dictionary) else 1.45
				if next_pos.distance_to(tpos) <= trad:
					hit = true
					break
		if not hit and get_world_3d() != null:
			var col_mask := 1 if is_friendly else (1 | 8)
			var q := PhysicsRayQueryParameters3D.create(prev_pos, next_pos, col_mask)
			var rh := get_world_3d().direct_space_state.intersect_ray(q)
			if not rh.is_empty():
				next_pos = rh.position
				hit = true
		if hit:
			var is_shell := bool(rk.get("is_shell", false))
			var rad := float(rk.get("radius", 3.2))
			var wh := str(rk.get("warhead", "AP"))
			spawn_explosion(next_pos, "ap_shell" if is_shell else "he_missile", rad)
			Ra2Sfx.play("Explosion13" if is_shell else "Explosion09", Vector2.INF)
			if is_shell or is_friendly:
				shell_impacted.emit(next_pos, rad, float(rk.damage), is_friendly, wh)
			else:
				rocket_impacted.emit(next_pos, rad, float(rk.damage), wh)
			node.queue_free()
			_rockets.remove_at(i)

	for i in range(_grenades.size() - 1, -1, -1):
		var g: Dictionary = _grenades[i]
		g.ttl -= dt
		var gnode: Node3D = g.node
		if not is_instance_valid(gnode):
			_grenades.remove_at(i)
			continue
		var vel_g: Vector3 = g.vel
		vel_g.y -= 19.5 * dt
		var prev_g := gnode.global_position
		var next_g := prev_g + vel_g * dt

		# 瓶身沿投掷方向高速端对端翻滚 + 瓶口 FXBone01 火焰跳动
		var spin_node: Node3D = g.get("spin_node")
		if is_instance_valid(spin_node):
			var axis: Vector3 = g.get("spin_axis", Vector3.RIGHT)
			spin_node.rotate(axis, 9.5 * dt)
		var flame_mat = g.get("flame_mat")
		if flame_mat is ShaderMaterial:
			g.flame_age = float(g.get("flame_age", 0.0)) + dt
			var f_idx := int(floor(float(g.flame_age) * 20.0)) % 16
			_set_grid_uv(flame_mat as ShaderMaterial, f_idx, 4, 4)

		var gy := _ground_y_at(next_g)
		var explode := float(g.ttl) <= 0.0
		var impact_pos := next_g

		# 燃烧瓶落地/撞斜坡即碎瓶爆燃（不再像铁壳手雷反复弹跳）
		if not explode and next_g.y <= gy + 0.16:
			impact_pos = Vector3(next_g.x, gy + 0.08, next_g.z)
			explode = true

		# 撞击墙体、掩体、敌方建筑（Layer 1）或敌军碰撞体（Layer 4）即碎瓶爆燃
		if not explode and get_world_3d() != null and prev_g.distance_squared_to(next_g) > 0.0001:
			var qg := PhysicsRayQueryParameters3D.create(prev_g, next_g, 1 | 4)
			var rhg := get_world_3d().direct_space_state.intersect_ray(qg)
			if not rhg.is_empty():
				impact_pos = rhg.position
				explode = true

		# 邻近敌军或目标中心点直击碎瓶爆燃
		if not explode and not extra_targets.is_empty():
			for tpos_raw in extra_targets:
				var g_tpos: Vector3 = tpos_raw.get("pos", Vector3.ZERO) if (tpos_raw is Dictionary) else (tpos_raw as Vector3)
				var g_trad: float = float(tpos_raw.get("radius", 1.45)) if (tpos_raw is Dictionary) else 1.45
				if next_g.distance_to(g_tpos) <= g_trad:
					impact_pos = next_g
					explode = true
					break

		g.vel = vel_g
		gnode.global_position = impact_pos if explode else next_g

		if not explode:
			g.smoke_cd = float(g.get("smoke_cd", 0.0)) - dt
			if float(g.smoke_cd) <= 0.0:
				g.smoke_cd = 0.042
				var fn_w: Node3D = g.get("flame_node")
				var trail_pos := fn_w.global_position if is_instance_valid(fn_w) else next_g
				if not spawn_grid_fx_billboard(
					MOLOTOV_FX_FIRE_SCROLL, trail_pos, 4, 4, 0.48, true,
					28.0, Color(1.0, 0.72, 0.28, 0.82), 1.85, 0.45, 0.35, 0.0
				):
					spawn_puff(trail_pos, Color(1.0, 0.56, 0.22, 0.68), 0.38, 0.22, 0.4)
		else:
			var r_val := float(g.radius)
			spawn_molotov_explosion(impact_pos, r_val, 42.0, 3.5)
			play_molotov_explosion_sfx()
			grenade_exploded.emit(impact_pos, r_val, float(g.damage))
			gnode.queue_free()
			_grenades.remove_at(i)

	# 3D 东方可躲避弹幕步进（起义未来坦克中子电弧球 / 先驱者质子重炮弹流光动画 + 走位/翻滚/掩体判定）
	var p_seg_a := player_pos + Vector3(0.0, 0.34, 0.0)
	var p_seg_b := player_pos + Vector3(0.0, maxf(0.85, player_height_stand), 0.0)
	var world_3d := get_world_3d()
	for i in range(_danmaku_orbs.size() - 1, -1, -1):
		var orb: Dictionary = _danmaku_orbs[i]
		var onode: Node3D = orb.node
		if not is_instance_valid(onode):
			_danmaku_orbs.remove_at(i)
			continue
		orb.ttl = float(orb.ttl) - dt
		orb.age = float(orb.age) + dt
		var prev_o: Vector3 = onode.global_position
		var vel_o: Vector3 = orb.vel
		var next_o: Vector3 = prev_o + vel_o * dt
		onode.global_position = next_o
		var orad := float(orb.radius)
		var pulse_o := 1.0 + 0.06 * sin(float(orb.age) * 14.0)
		onode.scale = Vector3.ONE * pulse_o
		var fx_mat_o = orb.get("fx_mat", null)
		if fx_mat_o is ShaderMaterial:
			var sm_o := fx_mat_o as ShaderMaterial
			sm_o.set_shader_parameter("age", float(orb.age))
			var o_style := str(orb.get("fx_style", "neutron"))
			if o_style == "neutron":
				var fade_o := clampf(float(orb.ttl) / 0.25, 0.0, 1.0)
				sm_o.set_shader_parameter("opacity", fade_o)
			else:
				sm_o.set_shader_parameter("source_origin", Vector3(next_o.x, -next_o.z, next_o.y))
		var fx_node_o = orb.get("fx_node", null)
		var spin_o := float(orb.get("spin_speed", 0.0))
		if absf(spin_o) > 0.001 and is_instance_valid(fx_node_o):
			(fx_node_o as Node3D).rotation.y += spin_o * dt

		var consumed := float(orb.ttl) <= 0.0 or next_o.y < _ground_y_at(next_o) - 0.15
		# 二阶段起义未来坦克母弹半空裂变：飞至 split_after 秒后原地爆裂并朝水平 360° 释放星芒子弾环！
		var sp_after := float(orb.get("split_after", 0.0))
		var sp_cnt := int(orb.get("split_count", 0))
		if not consumed and sp_after > 0.0 and sp_cnt > 0 and float(orb.age) >= sp_after:
			orb["split_count"] = 0
			spawn_sparks_burst(next_o, 6, orb.color as Color, 3.2, 6.8, 0.26)
			var base_a := atan2(vel_o.z, vel_o.x)
			var child_spd := clampf(vel_o.length() * 0.92, 10.5, 15.5)
			for ci in sp_cnt:
				var ang_c := base_a + TAU * float(ci) / float(sp_cnt)
				var cdir := Vector3(cos(ang_c), 0.0, sin(ang_c))
				spawn_danmaku_orb(
					next_o + cdir * 0.45,
					cdir * child_spd,
					maxf(0.34, orad * 0.78),
					Color(1.0, 0.46, 0.86) if (ci % 2 == 0) else Color(0.36, 0.92, 1.0),
					float(orb.damage) * 0.82,
					str(orb.warhead),
					3.4,
					orb.src_pos as Vector3,
					"future_star_vet" if (ci % 2 == 0) else "future_star"
				)
			consumed = true
		if not consumed and float(orb.age) > 0.14 and world_3d != null and prev_o.distance_squared_to(next_o) > 0.0001:
			var qd := PhysicsRayQueryParameters3D.create(prev_o, next_o, 1)
			var rhd := world_3d.direct_space_state.intersect_ray(qd)
			if not rhd.is_empty():
				spawn_sparks_burst(rhd.position, 3, orb.color as Color, 2.0, 5.0, 0.18)
				consumed = true

		var is_friendly_orb := bool(orb.get("friendly", false))
		if not consumed and is_friendly_orb and not extra_targets.is_empty():
			for tpos_raw in extra_targets:
				var tpos: Vector3 = tpos_raw.get("pos", Vector3.ZERO) if (tpos_raw is Dictionary) else (tpos_raw as Vector3)
				var trad: float = float(tpos_raw.get("radius", 1.45)) if (tpos_raw is Dictionary) else 1.45
				if next_o.distance_to(tpos) <= orad + trad:
					danmaku_hit_enemy.emit(next_o, float(orb.damage), str(orb.warhead))
					spawn_sparks_burst(next_o, 8, Color(1.0, 0.86, 0.28), 3.6, 8.8, 0.28)
					spawn_ring(next_o, Color(1.0, 0.86, 0.28, 0.92), 2.4, 0.26)
					consumed = true
					break

		if not consumed and not is_friendly_orb:
			var closest_y := clampf(next_o.y, p_seg_a.y, p_seg_b.y)
			var closest_p := Vector3(player_pos.x, closest_y, player_pos.z)
			if next_o.distance_to(closest_p) <= orad + 0.42:
				danmaku_hit_player.emit(next_o, orb.src_pos as Vector3, float(orb.damage), str(orb.warhead))
				spawn_sparks_burst(next_o, 4, orb.color as Color, 2.4, 5.8, 0.20)
				consumed = true

		if not consumed and not is_friendly_orb and not friendly_hit_pts.is_empty():
			for fpos_raw in friendly_hit_pts:
				var fpos: Vector3 = fpos_raw
				if next_o.distance_to(fpos) <= orad + 0.88:
					danmaku_hit_friendly.emit(fpos, float(orb.damage) * 0.55, str(orb.warhead))
					spawn_sparks_burst(next_o, 3, orb.color as Color, 2.0, 5.0, 0.18)
					consumed = true
					break

		if consumed:
			onode.queue_free()
			_danmaku_orbs.remove_at(i)

	# 定点危机红圈预警倒计时 + 天基光棱打击引爆（叠加起义原版质子爆裂球核）
	for i in range(_hazard_zones.size() - 1, -1, -1):
		var hz: Dictionary = _hazard_zones[i]
		var hnode: Node3D = hz.node
		if not is_instance_valid(hnode):
			_hazard_zones.remove_at(i)
			continue
		hz.ttl = float(hz.ttl) - dt
		var max_t := maxf(0.1, float(hz.max_ttl))
		var prog := clampf(1.0 - float(hz.ttl) / max_t, 0.0, 1.0)
		var hrad := float(hz.radius)
		var fill_n: Node3D = hz.fill_node
		if is_instance_valid(fill_n):
			var cur_r := lerpf(hrad * 0.10, hrad, prog)
			fill_n.scale = Vector3(cur_r, 1.0, cur_r)
		var urgent := float(hz.ttl) <= 0.40
		var blink := 0.55 + 0.45 * absf(sin(prog * (34.0 if urgent else 14.0)))
		var hcol: Color = hz.color
		if hz.outer_mat is StandardMaterial3D:
			var om := hz.outer_mat as StandardMaterial3D
			om.albedo_color = Color(1.0, 0.92, 0.72, 0.98) if (urgent and blink > 0.78) else Color(hcol.r, hcol.g, hcol.b, 0.86 + 0.14 * blink)
		if hz.fill_mat is StandardMaterial3D:
			(hz.fill_mat as StandardMaterial3D).albedo_color.a = lerpf(0.20, 0.52, prog) * blink
		if hz.beam_mat is StandardMaterial3D:
			(hz.beam_mat as StandardMaterial3D).albedo_color.a = lerpf(0.20, 0.78, prog) * blink
		if float(hz.ttl) <= 0.0:
			var impact_hz: Vector3 = hz.pos
			var is_fission := hcol.b >= 0.45
			if is_fission:
				spawn_uprising_future_laser(impact_hz + Vector3(0.0, 32.0, 0.0), impact_hz, Color(0.76, 0.42, 1.0, 0.98), 0.78, 0.32)
				spawn_uprising_fission_pillar(impact_hz + Vector3(0.0, 0.15, 0.0), hrad * 1.25, 0.72)
			else:
				spawn_prism_beam(impact_hz + Vector3(0.0, 32.0, 0.0), impact_hz, hcol, true, true)
				spawn_uprising_proton_burst(impact_hz + Vector3(0.0, 0.20, 0.0), hrad * 1.35, 0.58, true)
			spawn_explosion(impact_hz + Vector3(0.0, 0.25, 0.0), "large", hrad)
			spawn_scorch(impact_hz, hrad * 0.82, 10.0)
			Ra2Sfx.play("PrismTowerAttack", Vector2.INF)
			boss_hazard_detonated.emit(impact_hz, hrad, float(hz.damage), str(hz.warhead))
			hnode.queue_free()
			_hazard_zones.remove_at(i)

	# 地面扩张起义原版质子冲击波步进（按 [Space] 起跳或 [Alt/V] 翻滚无敌帧越过即可完美闪避！）
	for i in range(_shockwaves.size() - 1, -1, -1):
		var sw: Dictionary = _shockwaves[i]
		var snode: Node3D = sw.node
		if not is_instance_valid(snode):
			_shockwaves.remove_at(i)
			continue
		sw.age = float(sw.get("age", 0.0)) + dt
		var cur_r := float(sw.radius) + float(sw.speed) * dt
		sw.radius = cur_r
		var max_r := float(sw.max_radius)
		var frac_s := clampf(cur_r / maxf(1.0, max_r), 0.0, 1.0)
		snode.scale = Vector3(cur_r, 1.0, cur_r)
		snode.rotation.y += dt * 0.65
		var orig_s: Vector3 = sw.origin
		var alpha_s := clampf(1.0 - maxf(0.0, (frac_s - 0.70) / 0.30), 0.0, 1.0)
		var sw_mat = sw.get("sw_mat", null)
		if sw_mat is ShaderMaterial:
			var sm_sw := sw_mat as ShaderMaterial
			sm_sw.set_shader_parameter("age", float(sw.age))
			sm_sw.set_shader_parameter("opacity", alpha_s)
		var g_mat = sw.get("ground_mat", null)
		if g_mat is ShaderMaterial:
			var sm_g := g_mat as ShaderMaterial
			sm_g.set_shader_parameter("age", float(sw.age))
			# fxprotoncollider.fx 中 opacity 控制 mask 滚动，前段保持高亮显露、尾段自然淡出
			sm_g.set_shader_parameter("opacity", lerpf(0.32, 0.92, alpha_s))
		var g_node = sw.get("ground_node", null)
		if is_instance_valid(g_node):
			(g_node as Node3D).rotation.y -= dt * 1.45
		var e_mat = sw.get("edge_mat", null)
		if e_mat is StandardMaterial3D:
			(e_mat as StandardMaterial3D).albedo_color.a = 0.78 * alpha_s

		var band := maxf(0.95, float(sw.speed) * dt * 1.25)
		if not bool(sw.player_checked):
			var p_hdist := Vector2(player_pos.x - orig_s.x, player_pos.z - orig_s.z).length()
			if absf(p_hdist - cur_r) <= band:
				sw.player_checked = true
				boss_shockwave_reached_player.emit(orig_s, float(sw.ring_height), float(sw.damage), str(sw.warhead))

		if not friendly_hit_pts.is_empty():
			var hit_map: Dictionary = sw.hit_friendlies
			for f_idx in friendly_hit_pts.size():
				if hit_map.has(f_idx):
					continue
				var fpos: Vector3 = friendly_hit_pts[f_idx]
				var f_hdist := Vector2(fpos.x - orig_s.x, fpos.z - orig_s.z).length()
				if absf(f_hdist - cur_r) <= band:
					hit_map[f_idx] = true
					boss_shockwave_hit_friendly.emit(fpos, float(sw.damage) * 0.50, str(sw.warhead))

		if cur_r >= max_r:
			snode.queue_free()
			_shockwaves.remove_at(i)

	# 起义原版质子撞击炮 3D 瞬态爆裂核步进
	for i in range(_uprising_bursts.size() - 1, -1, -1):
		var ub: Dictionary = _uprising_bursts[i]
		var unode: Node3D = ub.node
		ub.ttl = float(ub.ttl) - dt
		ub.age = float(ub.age) + dt
		if float(ub.ttl) <= 0.0 or not is_instance_valid(unode):
			if is_instance_valid(unode):
				unode.queue_free()
			_uprising_bursts.remove_at(i)
			continue
		var prog_u := clampf(float(ub.age) / maxf(0.01, float(ub.max_ttl)), 0.0, 1.0)
		var ease_u := 1.0 - pow(1.0 - prog_u, 2.2)
		var fade_u := clampf(1.0 - maxf(0.0, (prog_u - 0.35) / 0.65), 0.0, 1.0)
		var cur_ru := lerpf(float(ub.start_radius), float(ub.max_radius), ease_u)
		var cnode = ub.get("core_node", null)
		if is_instance_valid(cnode):
			var c_ref := float(ub.get("core_ref_r", 71.293))
			var c_sc := (cur_ru * 0.72) / maxf(1.0, c_ref)
			(cnode as Node3D).scale = Vector3.ONE * c_sc
			(cnode as Node3D).rotation.y += dt * 1.8
		var cmat = ub.get("core_mat", null)
		if cmat is ShaderMaterial:
			(cmat as ShaderMaterial).set_shader_parameter("age", float(ub.age))
			(cmat as ShaderMaterial).set_shader_parameter("opacity", fade_u)
		var rnode_u = ub.get("ring_node", null)
		if is_instance_valid(rnode_u):
			var uni_ref := float(ub.get("ring_uniform_ref", 0.0))
			if uni_ref > 0.5:
				(rnode_u as Node3D).scale = Vector3.ONE * ((cur_ru * 0.85) / uni_ref)
				(rnode_u as Node3D).rotation.y -= dt * 2.2
			else:
				(rnode_u as Node3D).scale = Vector3(1.15 / 27.945, cur_ru / 27.869, cur_ru / 27.869)
		var rmat_u = ub.get("ring_mat", null)
		if rmat_u is ShaderMaterial:
			(rmat_u as ShaderMaterial).set_shader_parameter("age", float(ub.age))
			(rmat_u as ShaderMaterial).set_shader_parameter("opacity", fade_u)
