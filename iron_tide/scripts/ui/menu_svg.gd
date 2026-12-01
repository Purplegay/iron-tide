extends RefCounted
## 主界面专用极简 SVG 矢量工厂与悬停流光动效：单色细线图标、大卡淡水印与 GL Compatibility 兼容的边框/扫光流光 Shader。

const ICON_PATHS := {
	"credits": '<rect x="3" y="6" width="18" height="12" rx="2"/><circle cx="12" cy="12" r="3"/><line x1="6.5" y1="9" x2="6.5" y2="15"/><line x1="17.5" y1="9" x2="17.5" y2="15"/>',
	"cores": '<polygon points="12,2 20.5,7 20.5,17 12,22 3.5,17 3.5,7"/><polygon points="12,7.5 16,12 12,16.5 8,12"/>',
	"diamonds": '<polygon points="6,4 18,4 22,10 12,21 2,10"/><line x1="2" y1="10" x2="22" y2="10"/><polyline points="8.5,4 12,10 15.5,4"/><line x1="12" y1="10" x2="12" y2="21"/>',
	"load_save": '<path d="M3 19 V5 H10 L12.5 8 H21 V19 Z"/><line x1="7" y1="13.5" x2="17" y2="13.5"/>',
	"settings": '<line x1="4" y1="8" x2="20" y2="8"/><circle cx="9" cy="8" r="2.2" fill="#121a26"/><line x1="4" y1="16" x2="20" y2="16"/><circle cx="15" cy="16" r="2.2" fill="#121a26"/>',
}

const WATERMARK_PATHS := {
	"campaign": '<polygon points="64,10 78,48 118,50 85,74 97,114 64,90 31,114 43,74 10,50 50,48" stroke-width="2.2"/><circle cx="64" cy="64" r="54" stroke-dasharray="5 7" stroke-width="1.4"/>',
	"skirmish": '<circle cx="64" cy="64" r="46" stroke-width="2.2"/><circle cx="64" cy="64" r="22" stroke-width="2"/><line x1="64" y1="6" x2="64" y2="30" stroke-width="2.2"/><line x1="64" y1="98" x2="64" y2="122" stroke-width="2.2"/><line x1="6" y1="64" x2="30" y2="64" stroke-width="2.2"/><line x1="98" y1="64" x2="122" y2="64" stroke-width="2.2"/>',
	"expedition": '<circle cx="64" cy="64" r="48" stroke-width="2"/><polygon points="64,20 76,64 64,108 52,64" stroke-width="2"/><circle cx="64" cy="64" r="4" stroke-width="2"/>',
	"warzone": '<polygon points="16,96 16,28 48,18 82,32 112,22 112,90 82,104 48,90" stroke-width="2"/><polyline points="32,74 54,50 76,64 96,40" stroke-width="2.2"/>',
	"chronicles": '<polyline points="18,74 64,26 110,74" stroke-width="2.6"/><polyline points="28,100 64,62 100,100" stroke-width="2.4"/>',
	"garden": '<path d="M18 104 V34 H38 V52 H56 V34 H72 V52 H90 V34 H110 V104 Z" stroke-width="2.2"/><path d="M48 104 V78 Q64 58 80 78 V104" stroke-width="2.2"/>',
}

const HOVER_SHEEN_SHADER_CODE := """
shader_type canvas_item;

uniform vec4 tint : source_color = vec4(0.42, 0.76, 1.0, 1.0);
uniform float hover_mix : hint_range(0.0, 1.0) = 0.0;
uniform float sweep_phase : hint_range(-0.6, 1.8) = -0.6;
uniform vec2 card_size = vec2(400.0, 140.0);
uniform float corner_radius = 6.0;
uniform float strength = 1.0;

void fragment() {
	if (hover_mix <= 0.002) {
		COLOR = vec4(0.0);
	} else {
		vec2 sz = max(card_size, vec2(8.0));
		vec2 p = UV * sz;
		vec2 half_sz = sz * 0.5;
		float r = min(corner_radius, min(half_sz.x, half_sz.y));
		vec2 q = abs(p - half_sz) - (half_sz - vec2(r));
		float dist = length(max(q, vec2(0.0))) + min(max(q.x, q.y), 0.0) - r;
		if (dist > 0.5) {
			COLOR = vec4(0.0);
		} else {
			// 1. 鼠标移入时利落的斜向金属流光扫过
			float diag = UV.x * 0.84 + UV.y * 0.34;
			float sweep_band = exp(-pow((diag - sweep_phase) * 7.2, 2.0));

			// 2. 停留期间极柔缓的次级流光游走
			float idle_pos = fract(TIME * 0.24) * 1.9 - 0.42;
			float idle_band = exp(-pow((diag - idle_pos) * 5.0, 2.0)) * 0.34;

			// 3. 沿圆角边缘流动的双段能量光弧
			float edge_mask = smoothstep(-2.4, -0.4, dist) * (1.0 - smoothstep(-0.3, 0.6, dist));
			vec2 centered = UV - vec2(0.5);
			float ang = atan(centered.y, centered.x);
			float flow = 0.5 + 0.5 * sin(ang * 2.0 - TIME * 3.4);
			float border_glow = edge_mask * (0.28 + 0.72 * pow(flow, 2.2));

			// 4. 顶缘柔和镜面高光
			float top_sheen = exp(-UV.y * 5.2) * 0.08;

			float alpha = (sweep_band * 0.26 + idle_band * 0.14 + border_glow * 0.72 + top_sheen) * hover_mix * strength;
			vec3 col = mix(tint.rgb, vec3(1.0), clamp(sweep_band * 0.48 + border_glow * 0.35, 0.0, 0.78));
			COLOR = vec4(col, clamp(alpha, 0.0, 0.88));
		}
	}
}
"""

static var _cache: Dictionary = {}
static var _sheen_shader: Shader = null

static func brand_emblem(px: int = 44) -> Texture2D:
	var key := "brand:%d" % px
	if _cache.has(key):
		return _cache[key]
	var svg := '<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 40 44" width="%d" height="%d"><path d="M20 2 L37 9.5 V23.5 C37 33 29.5 38.5 20 42 C10.5 38.5 3 33 3 23.5 V9.5 Z" fill="#132236" stroke="#5ea8f5" stroke-width="1.8" stroke-linejoin="round"/><path d="M20 11.5 L22.8 18.6 L30.4 19.2 L24.5 23.8 L26.5 31.2 L20 27 L13.5 31.2 L15.5 23.8 L9.6 19.2 L17.2 18.6 Z" fill="none" stroke="#ffd166" stroke-width="1.6" stroke-linejoin="round"/></svg>' % [px, int(round(px * 1.1))]
	var tex := _render_svg(svg)
	_cache[key] = tex
	return tex

static func icon(id: String, color_hex: String = "8fb8e0", px: int = 18) -> Texture2D:
	var key := "icon:%s:%s:%d" % [id, color_hex, px]
	if _cache.has(key):
		return _cache[key]
	var body: String = ICON_PATHS.get(id, "")
	if body.is_empty():
		return null
	var render_px := px * 2
	var svg := '<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 24 24" width="%d" height="%d" fill="none" stroke="#%s" stroke-width="1.7" stroke-linecap="round" stroke-linejoin="round">%s</svg>' % [render_px, render_px, color_hex, body]
	var tex := _render_svg(svg)
	_cache[key] = tex
	return tex

static func watermark(id: String, color_hex: String = "7bc0ff", px: int = 120) -> Texture2D:
	var key := "wm:%s:%s:%d" % [id, color_hex, px]
	if _cache.has(key):
		return _cache[key]
	var body: String = WATERMARK_PATHS.get(id, "")
	if body.is_empty():
		return null
	var svg := '<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 128 128" width="%d" height="%d" fill="none" stroke="#%s" stroke-linecap="round" stroke-linejoin="round">%s</svg>' % [px, px, color_hex, body]
	var tex := _render_svg(svg)
	_cache[key] = tex
	return tex

static func hover_sheen_shader() -> Shader:
	if _sheen_shader == null:
		_sheen_shader = Shader.new()
		_sheen_shader.code = HOVER_SHEEN_SHADER_CODE
	return _sheen_shader

static func attach_hover_sheen(
	btn: Button,
	tint: Color,
	corner_radius: float = 6.0,
	strength: float = 1.0,
	wm_rect: TextureRect = null,
	wm_base: float = 0.11,
	wm_hover: float = 0.25,
	accent_bar: ColorRect = null
) -> ColorRect:
	var mat := ShaderMaterial.new()
	mat.shader = hover_sheen_shader()
	mat.set_shader_parameter("tint", tint)
	mat.set_shader_parameter("hover_mix", 0.0)
	mat.set_shader_parameter("sweep_phase", -0.45)
	mat.set_shader_parameter("corner_radius", corner_radius)
	mat.set_shader_parameter("strength", strength)
	mat.set_shader_parameter("card_size", btn.custom_minimum_size.max(Vector2(100.0, 34.0)))

	var fx := ColorRect.new()
	fx.name = "HoverSheenFX"
	fx.color = Color.WHITE
	fx.material = mat
	fx.mouse_filter = Control.MOUSE_FILTER_IGNORE
	fx.set_anchors_preset(Control.PRESET_FULL_RECT)
	fx.z_index = 0
	btn.add_child(fx)

	var btn_ref: WeakRef = weakref(btn)
	var wm_ref: WeakRef = weakref(wm_rect) if wm_rect != null else null
	var bar_ref: WeakRef = weakref(accent_bar) if accent_bar != null else null

	var sync_size := func():
		var b: Button = btn_ref.get_ref()
		if b != null and is_instance_valid(b) and is_instance_valid(mat) and b.size.x > 2.0 and b.size.y > 2.0:
			mat.set_shader_parameter("card_size", b.size)
	btn.resized.connect(sync_size)
	sync_size.call_deferred()

	var base_bar_col := accent_bar.color if accent_bar != null else Color.WHITE
	var hover_bar_col := base_bar_col.lightened(0.28) if accent_bar != null else Color.WHITE

	var kill_prev := func(b: Button):
		if b.has_meta("_sheen_tween"):
			var prev = b.get_meta("_sheen_tween")
			if prev is Tween and is_instance_valid(prev):
				prev.kill()

	var on_enter := func():
		var b: Button = btn_ref.get_ref()
		if b == null or not is_instance_valid(b) or b.disabled:
			return
		kill_prev.call(b)
		sync_size.call()
		mat.set_shader_parameter("sweep_phase", -0.35)
		var tw := b.create_tween()
		tw.set_parallel(true)
		tw.tween_property(mat, "shader_parameter/hover_mix", 1.0, 0.18).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		tw.tween_property(mat, "shader_parameter/sweep_phase", 1.55, 0.62).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		if wm_ref != null:
			var w: TextureRect = wm_ref.get_ref()
			if w != null and is_instance_valid(w):
				tw.tween_property(w, "modulate:a", wm_hover, 0.22).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		if bar_ref != null:
			var ab: ColorRect = bar_ref.get_ref()
			if ab != null and is_instance_valid(ab):
				tw.tween_property(ab, "color", hover_bar_col, 0.18)
		b.set_meta("_sheen_tween", tw)

	var on_exit := func():
		var b: Button = btn_ref.get_ref()
		if b == null or not is_instance_valid(b):
			return
		kill_prev.call(b)
		var tw := b.create_tween()
		tw.set_parallel(true)
		tw.tween_property(mat, "shader_parameter/hover_mix", 0.0, 0.24).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		if wm_ref != null:
			var w: TextureRect = wm_ref.get_ref()
			if w != null and is_instance_valid(w):
				tw.tween_property(w, "modulate:a", wm_base, 0.24).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		if bar_ref != null:
			var ab: ColorRect = bar_ref.get_ref()
			if ab != null and is_instance_valid(ab):
				tw.tween_property(ab, "color", base_bar_col, 0.22)
		b.set_meta("_sheen_tween", tw)

	btn.mouse_entered.connect(on_enter)
	btn.mouse_exited.connect(on_exit)
	return fx

static func _render_svg(svg: String) -> Texture2D:
	var image := Image.new()
	if image.load_svg_from_string(svg) != OK:
		return null
	return ImageTexture.create_from_image(image)
