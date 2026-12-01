class_name ChroniclesNativeMaterials
extends RefCounted
## 干净统一的 Godot 原生程序化 PBR 表面材质库（不拆用任何《红警3：起义时刻》散装贴图去贴方块！）：
##   - 凡涉及《红警3：起义时刻》资产，一律通过 ChroniclesRa3Props 将「完整 3D 模型 + 其原装绑定贴图」整套拿进来使用；
##   - 本文件仅提供干净柔和的 Godot 原生程序化地表/木/砖/金属基础 PBR 材质，彻底杜绝方块贴纸乱套。

static var _mat_cache: Dictionary = {}
static var _noise_cache: Dictionary = {}

static func _noise_tex(key: String, freq: float, col_a: Color, col_b: Color, sz: int = 128) -> Texture2D:
	if _noise_cache.has(key):
		return _noise_cache[key]
	var noise := FastNoiseLite.new()
	noise.frequency = freq
	noise.fractal_octaves = 3
	var grad := Gradient.new()
	grad.set_color(0, col_a)
	grad.set_color(1, col_b)
	var ntex := NoiseTexture2D.new()
	ntex.width = sz
	ntex.height = sz
	ntex.seamless = true
	ntex.noise = noise
	ntex.color_ramp = grad
	_noise_cache[key] = ntex
	return ntex

static func _build_proc(
	key: String,
	col_a: Color,
	col_b: Color,
	freq: float,
	uv_scale: Vector3,
	rough: float = 0.88,
	metallic: float = 0.04
) -> StandardMaterial3D:
	if _mat_cache.has(key):
		return _mat_cache[key]
	var m := StandardMaterial3D.new()
	m.albedo_color = Color.WHITE
	m.albedo_texture = _noise_tex(key, freq, col_a, col_b)
	m.roughness = rough
	m.metallic = metallic
	m.uv1_triplanar = true
	m.uv1_world_triplanar = true
	m.uv1_scale = uv_scale
	_mat_cache[key] = m
	return m

static func _build_solid(key: String, col: Color, rough: float = 0.78, metallic: float = 0.06) -> StandardMaterial3D:
	if _mat_cache.has(key):
		return _mat_cache[key]
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.roughness = rough
	m.metallic = metallic
	_mat_cache[key] = m
	return m

static func snow() -> StandardMaterial3D:
	return _build_proc("snow", Color(0.74, 0.81, 0.90), Color(0.90, 0.94, 0.99), 0.06, Vector3(0.18, 0.18, 0.18), 0.90, 0.03)

static func frozen_road() -> StandardMaterial3D:
	return _build_proc("frozen_road", Color(0.32, 0.35, 0.40), Color(0.46, 0.49, 0.54), 0.11, Vector3(0.28, 0.28, 0.28), 0.88, 0.08)

static func grass() -> StandardMaterial3D:
	return _build_proc("grass", Color(0.24, 0.44, 0.20), Color(0.38, 0.59, 0.28), 0.08, Vector3(0.20, 0.20, 0.20), 0.92, 0.02)

static func stone() -> StandardMaterial3D:
	return _build_proc("stone", Color(0.58, 0.56, 0.52), Color(0.74, 0.72, 0.67), 0.14, Vector3(0.35, 0.35, 0.35), 0.88, 0.04)

static func stone_dark() -> StandardMaterial3D:
	return _build_proc("stone_dark", Color(0.30, 0.32, 0.34), Color(0.44, 0.46, 0.48), 0.14, Vector3(0.35, 0.35, 0.35), 0.90, 0.06)

static func soil() -> StandardMaterial3D:
	return _build_proc("soil", Color(0.34, 0.24, 0.16), Color(0.48, 0.36, 0.24), 0.12, Vector3(0.32, 0.32, 0.32), 0.95, 0.02)

static func sandbag() -> StandardMaterial3D:
	return _build_proc("sandbag", Color(0.62, 0.56, 0.42), Color(0.76, 0.69, 0.54), 0.16, Vector3(0.45, 0.45, 0.45), 0.94, 0.02)

static func wood() -> StandardMaterial3D:
	return _build_solid("wood", Color(0.52, 0.35, 0.20), 0.84, 0.03)

static func wood_light() -> StandardMaterial3D:
	return _build_solid("wood_light", Color(0.72, 0.55, 0.35), 0.80, 0.02)

static func wood_dark() -> StandardMaterial3D:
	return _build_solid("wood_dark", Color(0.34, 0.22, 0.13), 0.86, 0.03)

static func plank_floor() -> StandardMaterial3D:
	return _build_proc("plank_floor", Color(0.58, 0.42, 0.25), Color(0.70, 0.52, 0.33), 0.14, Vector3(0.25, 0.25, 0.75), 0.78, 0.04)

static func brick() -> StandardMaterial3D:
	return _build_solid("brick", Color(0.66, 0.30, 0.23), 0.86, 0.03)

static func roof_tile() -> StandardMaterial3D:
	return _build_solid("roof_tile", Color(0.70, 0.25, 0.19), 0.76, 0.06)

static func wall_cream() -> StandardMaterial3D:
	return _build_solid("wall_cream", Color(0.92, 0.87, 0.78), 0.88, 0.02)

static func soviet_steel() -> StandardMaterial3D:
	return _build_solid("soviet_steel", Color(0.28, 0.32, 0.36), 0.46, 0.55)

static func soviet_red_armor() -> StandardMaterial3D:
	return _build_solid("soviet_red_armor", Color(0.72, 0.19, 0.16), 0.48, 0.34)

static func pine_foliage(bright: bool = false) -> StandardMaterial3D:
	var key := "pine_bright" if bright else "pine_dark"
	return _build_solid(key, Color(0.34, 0.58, 0.32) if bright else Color(0.20, 0.38, 0.22), 0.90, 0.02)

static func steam_quad_mat(alpha: float = 0.42) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_color = Color(0.98, 0.96, 0.92, alpha)
	return m

static func fire_quad_mat() -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.albedo_color = Color(1.0, 0.76, 0.34, 0.92)
	return m
