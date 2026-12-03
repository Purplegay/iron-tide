shader_type spatial;
render_mode blend_add, depth_draw_never, cull_disabled, unshaded;

// EA C&C4 FXSHIELDLARGEB (GSX_CrawlerA_FXShield):
// Translucent holographic Fresnel energy dome — crystal-clear center so the 3D Crawler armor stays sharp,
// crisp cyan-blue rim + scrolling hex/energy bands + vivid impact flash.
uniform sampler2D env_tex : filter_linear_mipmap, repeat_enable;
uniform sampler2D shield_tex : filter_linear_mipmap, repeat_enable;
uniform float flow_time = 0.0;
uniform float shield_alpha = 0.72;
uniform float hit_flash = 0.0;
uniform vec4 tint : source_color = vec4(0.24, 0.72, 1.0, 1.0);
uniform float map_model_scale = 0.0;
uniform float ground_clip_y = -0.5;

varying float v_world_y;

void vertex() {
	v_world_y = map_model_scale > 0.0 ? VERTEX.y * map_model_scale : (MODEL_MATRIX * vec4(VERTEX, 1.0)).y;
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
	float fresnel = pow(1.0 - clamp(ndv, 0.0, 1.0), 2.65);
	float rim_edge = smoothstep(0.45, 0.98, 1.0 - clamp(ndv, 0.0, 1.0));
	vec3 pattern = c1 * (0.45 + c0 * 0.75);
	float luma = max(pattern.r, max(pattern.g, pattern.b));
	// Center stays ultra-clean (~4% tint + crisp energy grid lines) so unit/Crawler armor stays 100% sharp;
	// Fresnel rim and energy bands preserve vivid hue without whiteout clipping in 8-bit SubViewport.
	float ndv_c = clamp(ndv, 0.0, 1.0);
	float rim_f = pow(1.0 - ndv_c, 2.8);
	float rim_sharp = smoothstep(0.58, 0.98, 1.0 - ndv_c);
	float grid_band = smoothstep(0.18, 0.78, luma);
	float body_glow = (0.012 + grid_band * 0.115) * (1.0 - rim_f * 0.45);
	float flash_mask = hit_flash * (0.14 + grid_band * 0.28 + rim_f * 0.42);
	float rim_glow = rim_f * 0.48 + rim_sharp * 0.30 + flash_mask;
	vec3 deep_col = tint.rgb * (0.62 + pattern * 0.72);
	vec3 rim_hi = clamp(tint.rgb * 1.12 + vec3(0.16), vec3(0.0), vec3(1.0));
	vec3 col = mix(deep_col, rim_hi, clamp(rim_f * 0.55 + hit_flash * 0.22, 0.0, 0.78));
	float a = (body_glow + rim_glow) * shield_alpha;
	if (a < 0.015) {
		discard;
	}
	ALBEDO = clamp(col * (0.82 + rim_sharp * 0.24 + hit_flash * 0.22), vec3(0.0), vec3(1.0));
	ALPHA = clamp(a, 0.0, 0.62);
}
