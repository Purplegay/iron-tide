shader_type canvas_item;
render_mode unshaded, blend_disabled;

// 1:1 port of EA Red Alert 3: Uprising OceanDisplacement.fx -> PS_Blur (BlurU / BlurV).
// 21-tap separable Gerstner-like wave particle convolution (kernelSize = 10):
// produces both longitudinal horizontal push (x, y) and bell-shaped vertical wave height (z).
// Uses per-channel full-range scaling + 16-bit split (B=high, A=low) for height z on final pass
// to completely eliminate 8-bit contour stair-stepping in wave normal finite differences.

uniform vec2 blur_dir = vec2(1.0, 0.0);
uniform float tex_size = 512.0;
uniform bool pack_height_16 = false;

void fragment() {
	const float pi = 3.14159265;
	const float radius = 10.0;
	// Input range: xy in [-0.14, +0.14], z in [-0.14, +0.14]
	const vec3 in_scale = vec3(0.14, 0.14, 0.14);
	vec3 result = vec3(0.0);
	for (int i = -10; i <= 10; i++) {
		float fi = float(i);
		float phase = pi * fi / radius;
		float transversal = 0.5 * (cos(phase) + 1.0);
		float longitudinal = -sin(phase) * radius;
		vec3 factor = vec3(mix(vec2(1.0), vec2(longitudinal), blur_dir), 1.0) * transversal;
		vec2 tc = clamp(UV + blur_dir * (fi / tex_size), vec2(0.001), vec2(0.999));
		vec3 val = (texture(TEXTURE, tc).rgb * 2.0 - vec3(1.0)) * in_scale;
		result += val * factor;
	}
	result /= 21.0;
	result.xy *= 0.5;

	if (pack_height_16) {
		// Final BlurV pass: xy in [-0.14, +0.14], z in [-0.045, +0.045] packed into 16-bit (B=hi, A=lo)
		vec2 enc_xy = clamp(result.xy / 0.14 * 0.5 + 0.5, vec2(0.0), vec2(1.0));
		float z_norm = clamp(result.z / 0.045 * 0.5 + 0.5, 0.0, 1.0);
		float z_scaled = z_norm * 255.0;
		float z_hi = floor(z_scaled) / 255.0;
		float z_lo = fract(z_scaled);
		COLOR = vec4(enc_xy.x, enc_xy.y, z_hi, z_lo);
	} else {
		vec3 enc = clamp(result / 0.14 * 0.5 + 0.5, vec3(0.0), vec3(1.0));
		COLOR = vec4(enc, 1.0);
	}
}
