shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, fog_disabled;

// One screen-facing capsule per emitter, expanded in view space. Depth testing stays on.
uniform vec3 neon_tint;
uniform float energy = 1.0;
varying vec2 cell;
varying float half_line;
varying float intensity;

void vertex() {
	vec3 center = (MODELVIEW_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float radius = length(MODELVIEW_MATRIX[0].xyz) * UV2.x;
	vec2 projected = MODELVIEW_MATRIX[0].xy;
	float len = length(projected);
	vec2 along = len > 0.0001 ? projected / len : vec2(1.0, 0.0);
	float projected_radius = radius * abs(PROJECTION_MATRIX[1][1]) * VIEWPORT_SIZE.y / max(0.01, -2.0 * center.z);
	float expand = clamp(11.0 / max(projected_radius, 0.1), 1.0, 1.65);
	half_line = UV2.y * len / max(radius * expand, 0.0001);
	cell = (UV * 2.0 - 1.0) * vec2(1.0 + half_line, 1.0);
	center.xy += (along * cell.x + vec2(-along.y, along.x) * cell.y) * radius * expand;
	intensity = energy * smoothstep(1.0, 4.5, projected_radius) / sqrt(expand);
	POSITION = PROJECTION_MATRIX * vec4(center, 1.0);
}

void fragment() {
	vec2 d = vec2(max(abs(cell.x) - half_line, 0.0), cell.y);
	float r2 = dot(d, d);
	float halo = exp(-4.8 * r2) * (1.0 - smoothstep(0.55, 1.0, r2));
	float core = exp(-105.0 * r2);
	ALBEDO = neon_tint * (0.56 * halo + 0.74 * exp(-24.0 * r2)) + mix(neon_tint, vec3(1.0), 0.46) * core;
	ALPHA = clamp(intensity, 0.0, 1.0);
}
