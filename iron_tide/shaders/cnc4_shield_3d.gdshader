shader_type spatial;
render_mode blend_add, depth_draw_never, cull_disabled, unshaded;

// EA C&C4 FXSHIELDLARGEB (GSX_CrawlerA_FXShield):
// Dual scrolling FXAbaloneEnv3 x FXShieldBlue energy dome with Fresnel rim & hit flash.
uniform sampler2D env_tex : filter_linear_mipmap, repeat_enable;
uniform sampler2D shield_tex : filter_linear_mipmap, repeat_enable;
uniform float flow_time = 0.0;
uniform float shield_alpha = 0.72;
uniform float hit_flash = 0.0;
uniform vec4 tint : source_color = vec4(0.32, 0.76, 1.0, 1.0);
uniform float ground_clip_y = -0.5;

varying float v_world_y;

void vertex() {
	v_world_y = (MODEL_MATRIX * vec4(VERTEX, 1.0)).y;
}

void fragment() {
	if (v_world_y < ground_clip_y) {
		discard;
	}
	vec2 uv0 = UV + vec2(0.05, 0.10) * flow_time;
	vec2 uv1 = UV + vec2(-0.05, -0.20) * flow_time;
	vec3 c0 = texture(env_tex, uv0).rgb;
	vec3 c1 = texture(shield_tex, uv1).rgb;
	float ndv = abs(dot(normalize(NORMAL), normalize(VIEW)));
	float fresnel = pow(1.0 - clamp(ndv, 0.0, 1.0), 1.85);
	vec3 pattern = c1 * (0.55 + c0 * 0.95);
	float luma = max(pattern.r, max(pattern.g, pattern.b));
	vec3 col = mix(tint.rgb * (0.45 + pattern * 1.45), vec3(0.82, 0.96, 1.0), fresnel * 0.65 + hit_flash * 0.55);
	float a = (0.14 + fresnel * 0.58 + luma * 0.38 + hit_flash * 0.45) * shield_alpha;
	if (a < 0.03) {
		discard;
	}
	ALBEDO = col * (1.25 + hit_flash * 1.1);
	ALPHA = clamp(a, 0.0, 0.92);
}
