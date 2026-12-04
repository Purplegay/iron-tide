extends Node
## 无头回归：核对轨道离子炮、RA3 协议离屏加色合成、混合视口发光线性辐射能量与 C&C4 多格序列帧图集契约。

const NativeFx = preload("res://scripts/render/native_fx.gd")
const ProtocolFx = preload("res://scripts/units/ra3_protocol_fx.gd")
const StageFeedback = preload("res://scripts/world/ra3_stage_feedback.gd")

var _checks := 0
var _fails := 0

func _check(cond: bool, msg: String) -> void:
	_checks += 1
	if not cond:
		_fails += 1
		push_error("FX_REGRESSION FAIL: " + msg)
		print("FAIL: " + msg)

func _ready() -> void:
	# 1. Cnc4PowerFx3D 纯加色视口材质与 IonCannonStrike3DNode 契约
	var add_mat := Cnc4PowerFx3D.viewport_add_material()
	_check(add_mat != null and add_mat.shader != null and add_mat.shader.code.contains("blend_add"), "viewport_add_material uses blend_add")
	_check(add_mat.shader.code.contains("COLOR.rgb * COLOR.a"), "viewport_add_material supports fade_alpha tint")
	var ion := Cnc4PowerFx3D.IonCannonStrike3DNode.new()
	_check(ion.setup(Vector2(100, 100), 240.0, 2.4), "IonCannonStrike3DNode setup succeeds")
	_check(ion.material == add_mat, "IonCannonStrike3DNode binds additive viewport material")
	_check(absf(ion.GROUND_ANCHOR_Y - (0.5 + (ion.CAM_Y_FOCUS * sqrt(0.75)) / (ion.BASE_FRAME_SIZE.y / ion.CAM_DIV))) < 0.001, "IonCannonStrike3DNode GROUND_ANCHOR_Y matches orthogonal projection")
	_check(ion.frame_size() == Vector2(560.0, 760.0), "IonCannonStrike3DNode base frame_size is 560x760")
	ion.free()

	var ion_big := Cnc4PowerFx3D.IonCannonStrike3DNode.new()
	_check(ion_big.setup(Vector2.ZERO, 300.0, 2.4), "IonCannonStrike3DNode scaled setup succeeds")
	_check(absf(ion_big.frame_size().x - 560.0 * (300.0 / 240.0)) < 0.1, "IonCannonStrike3DNode frame_size scales with radius")
	ion_big.free()

	# 核对 C4GDI_ION_STRIKE 骨骼资产中 GLOW 子网格与光柱子网格分离（9 光柱 + 8 星芒）
	var ion_skin: Dictionary = AssetIO.load_json(Cnc4PowerFx3D.ION_STRIKE_DIR + "skin.json", {})
	var glow_cnt := 0
	var beam_cnt := 0
	for part: Dictionary in ion_skin.get("meshes", []):
		if str(part.get("name", "")).to_upper().contains("GLOW"):
			glow_cnt += 1
		else:
			beam_cnt += 1
	_check(glow_cnt == 8 and beam_cnt == 9, "C4GDI_ION_STRIKE splits 8 glow flares and 9 beam meshes")

	# 核对 RA3 3D 舞台反馈路径对 IonCannonStrike3DNode 也走 viewport_add_material + GROUND_ANCHOR_Y
	var fb_src := FileAccess.get_file_as_string("res://scripts/world/ra3_stage_feedback.gd")
	_check(fb_src.contains("Cnc4PowerFx3D.viewport_add_material()") and fb_src.contains("fx.GROUND_ANCHOR_Y"), "ra3_stage_feedback composites IonCannonStrike3DNode additively with GROUND_ANCHOR_Y")

	# 2. 3D 发光与反推尾焰着色器线性辐射能量归一化（防雪地/亮地暗圈）
	_check(Cnc4PowerFx3D._get_glow_shader().code.contains("ALBEDO = energy / max(a, 0.0001);"), "Cnc4PowerFx3D glow shader normalizes ALBEDO")
	_check(Cnc4PowerFx3D._get_exhaust_shader().code.contains("ALBEDO = energy / max(a, 0.0001);"), "Cnc4PowerFx3D exhaust shader normalizes ALBEDO")
	_check(Cnc4DropPod3D._get_exhaust_shader().code.contains("ALBEDO = energy / max(a, 0.0001);"), "Cnc4DropPod3D exhaust shader normalizes ALBEDO")
	var mfx: Shader = load("res://shaders/cnc4_mesh_fx.gdshader")
	_check(mfx != null and mfx.code.contains("ALBEDO = energy / max(out_alpha, 0.0001);"), "cnc4_mesh_fx.gdshader normalizes ALBEDO")

	# 3. RA3 协议 2D 离屏纯加色模型清单与 3D 着色器
	for mid in ["SUTOXICCORROSIONSATELLITE", "FXMAGNETICSATELLITE", "FXMAGNETICSATELLITECURSOR", "FXTESLASINGULARITYCORE", "FXPRODUCTIONKICKBACK", "FXMAGNETICSATELLITEDISTORT"]:
		_check(ProtocolFx.ADDITIVE_MODELS.has(mid), "ProtocolFx.ADDITIVE_MODELS covers " + mid)
	_check(Ra3ProtocolNativeFx._get_glow_shader().code.contains("ALBEDO = energy / max(a, 0.0001);"), "Ra3ProtocolNativeFx glow shader normalizes ALBEDO")
	_check(Ra3ProtocolNativeFx._get_core_shader().code.contains("ALBEDO = energy / max(a, 0.0001);"), "Ra3ProtocolNativeFx core shader normalizes ALBEDO")
	_check(Ra3ProtocolNativeFx._get_distort_shader().code.contains("ALBEDO = energy / max(a, 0.0001);"), "Ra3ProtocolNativeFx distort shader normalizes ALBEDO")

	# 4. C&C4 多格序列帧/变体图集自动网格纠正（即使调用方传 1x1/2x2）
	var layer := NativeFx.Cnc4FxLayer.new()
	add_child(layer)
	var cases := [
		["FXSmokeBallA", 6, 6, "seq"],
		["FXSmokeBallB", 6, 6, "seq"],
		["FXBullethitAlien", 4, 4, "seq"],
		["FXSmoke4x", 4, 4, "row"],
		["FXEmbersLight", 8, 8, "row"],
		["FXEmbersLight_Blue", 8, 8, "row"],
		["FXRocks", 2, 2, "single"],
		["FX_Debris01", 4, 4, "single"],
	]
	for c in cases:
		layer.spawn_sprite(c[0], Vector2.ZERO, 20.0, 40.0, 0.5, Color.WHITE, false, 1.0, 1, 1)
		var sp = layer.get_child(layer.get_child_count() - 1)
		_check(sp._cols == c[1] and sp._rows == c[2], "%s auto-grid %dx%d" % [c[0], c[1], c[2]])
		if c[3] == "row":
			_check(sp._fixed_row >= 0 and sp._fixed_row < c[2] and sp._fixed_frame == -1, "%s uses row-animated mode" % c[0])
		elif c[3] == "single":
			_check(sp._fixed_frame >= 0 and sp._fixed_frame < c[1] * c[2] and sp._fixed_row == -1, "%s uses random-single-cell mode" % c[0])
		else:
			_check(sp._fixed_row == -1 and sp._fixed_frame == -1, "%s uses full-sequence mode" % c[0])
	layer.queue_free()

	print("FX_ADDITIVE_ATLAS_REGRESSION checks=%d failed=%d" % [_checks, _fails])
	get_tree().quit(0 if _fails == 0 else 1)
