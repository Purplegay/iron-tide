shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_disabled, diffuse_lambert_wrap, specular_schlick_ggx;

// Ultra High RA3 Uprising 3D Tropical Foliage Shader (Palms, Grass Tufts, Shrubs)
// - Dual-frequency ocean breeze vertex sway (roots anchored tightly at local y=0, fronds sway smoothly)
// - Crisp alpha-scissor leaf silhouettes + anisotropic mipmaps + normal mapping
// - Sunlit emerald leaf translucency (subsurface backlight wrap) matching RA3 Uprising Ultra High
uniform sampler2D albedo_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D normal_tex : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform bool has_normal = false;
uniform vec4 tint_color : source_color = vec4(0.92, 1.0, 0.86, 1.0);
uniform float alpha_scissor : hint_range(0.1, 0.9) = 0.42;
uniform float wind_strength = 0.16;
uniform float wind_speed = 1.75;
uniform float height_scale = 2.0;

varying vec3 v_world_pos;

void vertex() {
	vec3 inst_pos = (MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
	// Weight sway smoothly by local height above root so trunks/grass roots never detach from terrain
	float h_w = clamp(VERTEX.y / max(0.35, height_scale), 0.0, 1.6);
	float bend = h_w * h_w;
	float phase = inst_pos.x * 0.19 + inst_pos.z * 0.13 + TIME * wind_speed;
	float gust = sin(phase) * 0.65 + sin(phase * 1.93 + VERTEX.x * 0.8) * 0.35;
	float sway_z = cos(phase * 0.82 + inst_pos.z * 0.11) * 0.55;
	VERTEX.x += gust * wind_strength * bend;
	VERTEX.z += sway_z * wind_strength * 0.72 * bend;
	v_world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec4 c = texture(albedo_tex, UV);
	if (c.a < alpha_scissor) {
		discard;
	}
	vec3 col = c.rgb * tint_color.rgb;
	// Natural earthy foliage (zero plastic specular glare)
	float luma = dot(col, vec3(0.299, 0.587, 0.114));
	col = mix(vec3(luma), col, 1.06);
	ALBEDO = col;
	if (has_normal) {
		NORMAL_MAP = texture(normal_tex, UV).rgb;
		NORMAL_MAP_DEPTH = 0.75;
	}
	ROUGHNESS = 0.90;
	METALLIC = 0.0;
	SPECULAR = 0.08;
	// Soft natural sunlight translucency
	BACKLIGHT = vec3(0.16, 0.24, 0.09);
}
