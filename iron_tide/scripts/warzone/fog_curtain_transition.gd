extends CanvasLayer
## 《铁潮：无缝大世界》电影级「左右迷雾拉开」无损转场层（真墙钟驱动，彻底免疫暂停与 Engine.time_scale 死锁！）

signal _anim_done

var _rect: ColorRect
var _mat: ShaderMaterial
var _title_label: Label
var _openness: float = 1.0
var _time_acc: float = 0.0

var _anim_active: bool = false
var _anim_from: float = 1.0
var _anim_to: float = 1.0
var _anim_start_usec: int = 0
var _anim_dur_sec: float = 0.25

func _ready() -> void:
	layer = 75
	process_mode = Node.PROCESS_MODE_ALWAYS

	var shader := Shader.new()
	shader.code = """
shader_type canvas_item;

uniform float openness : hint_range(0.0, 1.0) = 1.0;
uniform float time_val = 0.0;

float hash21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	float a = hash21(i);
	float b = hash21(i + vec2(1.0, 0.0));
	float c = hash21(i + vec2(0.0, 1.0));
	float d = hash21(i + vec2(1.0, 1.0));
	return mix(mix(a, b, f.x), mix(c, d, f.x), f.y);
}

float fbm(vec2 p) {
	float v = 0.0;
	float a = 0.5;
	for (int i = 0; i < 4; i++) {
		v += a * vnoise(p);
		p *= 2.04;
		a *= 0.5;
	}
	return v;
}

void fragment() {
	vec2 uv = UV;
	float dist_center = abs(uv.x - 0.5);
	float swirl = fbm(vec2(uv.x * 5.0 + sign(uv.x - 0.5) * time_val * 0.25, uv.y * 6.5 - time_val * 0.14));
	float edge_wobble = (swirl - 0.5) * 0.16;

	float split_pos = openness * 0.68 - 0.08;
	float mask = smoothstep(split_pos - 0.11, split_pos + 0.08, dist_center + edge_wobble);

	float rim = smoothstep(split_pos - 0.13, split_pos + 0.02, dist_center + edge_wobble) * (1.0 - smoothstep(split_pos + 0.02, split_pos + 0.16, dist_center + edge_wobble));
	vec3 deep_shroud = vec3(0.015, 0.024, 0.038);
	vec3 mist_col = vec3(0.16, 0.30, 0.44) * (0.65 + 0.55 * swirl);
	vec3 col = mix(deep_shroud, mist_col, clamp(rim * 1.15 + swirl * 0.22, 0.0, 1.0));

	COLOR = vec4(col, clamp(mask * 0.985, 0.0, 0.99));
}
"""
	_mat = ShaderMaterial.new()
	_mat.shader = shader
	_mat.set_shader_parameter("openness", 1.0)
	_mat.set_shader_parameter("time_val", 0.0)

	_rect = ColorRect.new()
	_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_rect.material = _mat
	_rect.visible = false
	add_child(_rect)

	_title_label = UiKit.make_label("", 20, UiKit.COL_GOLD)
	_title_label.set_anchors_preset(Control.PRESET_CENTER)
	_title_label.offset_left = -380
	_title_label.offset_right = 380
	_title_label.offset_top = -22
	_title_label.offset_bottom = 22
	_title_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_title_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_title_label.visible = false
	add_child(_title_label)

func _process(delta: float) -> void:
	if is_instance_valid(_rect) and _rect.visible:
		_time_acc += clampf(delta, 0.0, 0.05)
		_mat.set_shader_parameter("time_val", _time_acc)
	if _anim_active:
		var elapsed := float(Time.get_ticks_usec() - _anim_start_usec) / 1000000.0
		var t := clampf(elapsed / maxf(0.01, _anim_dur_sec), 0.0, 1.0)
		# Cubic ease-out 丝滑拉开
		var eased := 1.0 - pow(1.0 - t, 3.0) if _anim_to > _anim_from else (t * t * (3.0 - 2.0 * t))
		set_openness(lerpf(_anim_from, _anim_to, eased))
		if t >= 1.0:
			_anim_active = false
			set_openness(_anim_to)
			_anim_done.emit()

func set_openness(val: float) -> void:
	_openness = clampf(val, 0.0, 1.0)
	if is_instance_valid(_mat):
		_mat.set_shader_parameter("openness", _openness)
	if is_instance_valid(_rect):
		_rect.visible = _openness < 0.995
		_rect.mouse_filter = Control.MOUSE_FILTER_STOP if _openness < 0.85 else Control.MOUSE_FILTER_IGNORE

func get_openness() -> float:
	return _openness

func play_close(caption: String = "") -> void:
	if is_instance_valid(_title_label):
		_title_label.text = caption
		_title_label.visible = not caption.is_empty()
	if DisplayServer.get_name() == "headless":
		set_openness(0.0)
		await get_tree().process_frame
		return
	_rect.visible = true
	_anim_from = _openness
	_anim_to = 0.0
	_anim_dur_sec = 0.22
	_anim_start_usec = Time.get_ticks_usec()
	_anim_active = true
	await _anim_done

func play_open() -> void:
	if is_instance_valid(_title_label):
		_title_label.visible = false
	if DisplayServer.get_name() == "headless":
		set_openness(1.0)
		await get_tree().process_frame
		return
	_anim_from = _openness
	_anim_to = 1.0
	_anim_dur_sec = 0.50
	_anim_start_usec = Time.get_ticks_usec()
	_anim_active = true
	await _anim_done
	set_openness(1.0)
