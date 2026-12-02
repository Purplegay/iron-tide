shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never;

// Real-Time 3D Luminous Energy FX Shader (vivid on both dark battlefield terrain and bright gallery backdrops!)
// Shares the 3D SubViewport depth buffer with the vehicle hull for automatic pixel-exact 3D occlusion!
uniform vec4 tint_core : source_color = vec4(0.68, 0.94, 1.0, 1.0);
uniform vec4 tint_edge : source_color = vec4(0.24, 0.56, 1.0, 1.0);
uniform float intensity = 2.0;
uniform float scroll_speed = 2.5;
uniform float scan_freq = 0.0;
uniform float fresnel_power = 0.0;
uniform float phase = 0.0;
uniform float fade_ends = 0.0;

void fragment() {
	float v_grad = 1.0;
	if (fade_ends > 0.01) {
		v_grad = smoothstep(0.0, fade_ends, UV.y) * smoothstep(1.0, 1.0 - fade_ends, UV.y);
	}
	float pulse = 0.86 + 0.14 * sin(phase * 6.0 + UV.x * 12.56637);
	float scroll = 0.72 + 0.28 * sin((UV.x * 3.0 - phase * scroll_speed) * 6.28318);
	float scan = 1.0;
	if (scan_freq > 0.1) {
		scan = 0.62 + 0.38 * sin(UV.y * scan_freq + phase * 5.0);
	}
	float ndv = abs(dot(normalize(NORMAL), normalize(VIEW)));
	float rim = fresnel_power > 0.01 ? pow(1.0 - clamp(ndv, 0.0, 1.0), fresnel_power) : 0.0;
	vec3 col = mix(tint_core.rgb, tint_edge.rgb, clamp(rim * 0.72 + (1.0 - scroll) * 0.42, 0.0, 1.0));
	float alpha = tint_core.a * v_grad * pulse * scroll * scan * (fresnel_power > 0.01 ? (0.38 + 0.78 * rim) : 1.0);
	ALBEDO = col * clamp(intensity * 0.62, 0.85, 2.2);
	ALPHA = clamp(alpha, 0.0, 0.96);
}
