shader_type spatial;
render_mode unshaded, cull_disabled, blend_add, depth_draw_never;

// RA3 建筑蓄能与激光/电弧双层 UV 滚动加法着色器（复刻 Laser.fx / FXLightning.fx）
uniform sampler2D fx_tex : source_color, filter_linear_mipmap;
uniform vec4 tint_color : source_color = vec4(0.45, 0.82, 1.0, 1.0);
uniform vec2 scroll_speed_1 = vec2(0.0, -1.8);
uniform vec2 scroll_speed_2 = vec2(0.35, 1.1);
uniform vec2 uv_tile = vec2(1.0, 1.0);
uniform float intensity = 2.2;
uniform float alpha_mult = 1.0;

void fragment() {
	vec2 uv1 = UV * uv_tile + scroll_speed_1 * TIME;
	vec2 uv2 = UV * uv_tile * 1.15 + scroll_speed_2 * TIME;
	vec4 s1 = texture(fx_tex, uv1);
	vec4 s2 = texture(fx_tex, uv2);
	vec3 combined = s1.rgb * 0.72 + s2.rgb * 0.58;
	float luma = max(combined.r, max(combined.g, combined.b));
	ALBEDO = combined * tint_color.rgb * intensity;
	ALPHA = clamp(luma * tint_color.a * alpha_mult, 0.0, 1.0);
}
