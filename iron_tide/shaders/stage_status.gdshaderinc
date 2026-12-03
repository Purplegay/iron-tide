// Per proxy: progress + 1, phase, C4 intensity, red/lift/sapper bits.
#ifdef PASSIVE_STAGE_MESH
const vec4 stage_status = vec4(0.0);
const float fracture_side = 0.0;
#else
uniform vec4 stage_status = vec4(0.0);
uniform float fracture_side = 0.0;
#endif

vec2 fracture_offset(float view_z, float scale_y, float height) {
	float p = stage_status.x - 1.0;
	float spread = (4.0 + 7.0 * sin(3.141593 * p)) * (1.0 - smoothstep(0.65, 0.98, p));
	return vec2(1.0, 0.26) * fracture_side * spread * (-2.0 * view_z) / (height * scale_y);
}

vec3 status_color(vec3 rgb, vec2 pixel, float rim) {
	int flags = int(stage_status.w);
	if ((flags & 1) != 0) {
		int r = int(clamp(rgb.r, 0.0, 1.0) * 31.0 + 0.5);
		rgb.r = min(1.0, rgb.r + float((r | 24) - r) / 31.0);
	}
	if (stage_status.x > 0.0) {
		float p = stage_status.x - 1.0;
		// Screen-door fade keeps opaque depth and self-occlusion.
		float noise = fract(52.982 * fract(dot(floor(pixel), vec2(0.06711056, 0.00583715))));
		float l = dot(rgb, vec3(0.299, 0.587, 0.114));
		if (fracture_side != 0.0) {
			if (noise >= 0.76 * (1.0 - p)) { discard; }
			vec3 ink = vec3(fracture_side < 0.0 ? 0.45 : 0.82, 0.96, 1.0);
			return mix(ink * 0.55, vec3(0.94, 1.0, 1.0), smoothstep(0.18, 0.72, l));
		}
		if (noise < p * 0.9) { discard; }
		float band = 0.5 + 0.5 * sin(pixel.y * 0.65 + stage_status.y);
		rgb = mix(rgb, vec3(0.502, 0.784, 1.0) * (0.4 + l * 0.75 + band * 0.12), 0.85);
	}
	if (stage_status.z > 0.0) {
		float l = dot(rgb, vec3(0.299, 0.587, 0.114));
		rgb = mix(rgb, vec3(0.45 + l * 0.7, l * 0.12, l * 0.07), stage_status.z * 0.85);
	}
	if ((flags & 4) != 0) { rgb = min(rgb * 1.5, vec3(1.0)); }
	if ((flags & 2) != 0) { rgb += vec3(0.22, 0.32, 1.0) * rim; }
	return rgb;
}
