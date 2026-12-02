shader_type spatial;
render_mode cull_disabled, depth_draw_opaque;

uniform sampler2D diffuse_map : source_color, filter_linear_mipmap_anisotropic;
uniform sampler2D normal_map : hint_normal, filter_linear_mipmap_anisotropic;
uniform sampler2D surface_map : filter_linear_mipmap_anisotropic;
uniform bool has_normal = false;
uniform bool has_surface = false;
uniform bool use_alpha_scissor = true;
uniform float alpha_scissor_threshold = 0.45;
uniform vec4 house_color : source_color = vec4(1.0, 0.36, 0.29, 1.0);
uniform float ground_clip_y = -999.0;
uniform float weld_pulse = 0.0;
uniform vec3 weld_color : source_color = vec3(1.0, 0.72, 0.28);

varying float v_world_y;

void vertex() {
	v_world_y = (MODEL_MATRIX * vec4(VERTEX, 1.0)).y;
}

void fragment() {
	if (v_world_y < ground_clip_y) {
		discard;
	}
	vec4 diff = texture(diffuse_map, UV);
	if (use_alpha_scissor && diff.a < alpha_scissor_threshold) {
		discard;
	}
	// 与主建筑保持同一 Filmic 提亮基线，并保留围挡警示条纹与钢架明暗层次
	vec3 base = clamp(pow(max(diff.rgb, vec3(0.0001)), vec3(0.84)) * 1.18, vec3(0.0), vec3(1.0));
	vec3 surf = has_surface ? texture(surface_map, UV).rgb : vec3(0.42, 0.0, 0.0);
	float house_mask = surf.b;
	vec3 col = clamp(base * mix(vec3(1.0), house_color.rgb * 1.65, house_mask), vec3(0.0), vec3(1.0));

	ALBEDO = col;
	if (has_normal) {
		NORMAL_MAP = texture(normal_map, UV).rgb;
		NORMAL_MAP_DEPTH = 0.78;
	}
	ROUGHNESS = mix(0.82, 0.38, surf.r);
	METALLIC = surf.r * (1.0 - house_mask) * 0.22;
	SPECULAR = 0.42;

	float rim_h = smoothstep(0.35, 0.0, max(0.0, v_world_y - ground_clip_y));
	vec3 em = col * 0.10 + base * surf.g * 0.55;
	em += weld_color * (clamp(weld_pulse, 0.0, 1.0) * 0.24 + rim_h * 0.14);
	EMISSION = em;
}
