shader_type canvas_item;
render_mode unshaded;

// Screen-space exterior silhouette edge extractor over Ra3World3DStage's 3D outline mask SubViewport.
uniform float border_px = 1.6;

void fragment() {
	vec4 center = texture(TEXTURE, UV);
	if (center.a >= 0.5) {
		discard;
	}
	vec2 step_uv = TEXTURE_PIXEL_SIZE * border_px;
	vec4 hit = vec4(0.0);
	for (int i = 0; i < 8; i++) {
		float a = float(i) * 0.78539816339;
		vec4 s = texture(TEXTURE, UV + vec2(cos(a), sin(a)) * step_uv);
		if (s.a > hit.a) {
			hit = s;
		}
	}
	if (hit.a < 0.5) {
		discard;
	}
	COLOR = vec4(hit.rgb, 0.95);
}
