shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never;

uniform vec4 smoke_color : source_color = vec4(0.16, 0.16, 0.18, 0.82);
uniform float seed_offset = 0.0;
uniform float softness = 1.65;

float hash21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	float a = hash21(i);
	float b = hash21(i + vec2(1.0, 0.0));
	float c = hash21(i + vec2(0.0, 1.0));
	float d = hash21(i + vec2(1.0, 1.0));
	return mix(mix(a, b, f.x), mix(c, d, f.x), f.y);
}

void vertex() {
	vec3 sx = vec3(length(MODEL_MATRIX[0].xyz), length(MODEL_MATRIX[1].xyz), length(MODEL_MATRIX[2].xyz));
	mat4 bb = mat4(
		vec4(INV_VIEW_MATRIX[0].xyz * sx.x, 0.0),
		vec4(INV_VIEW_MATRIX[1].xyz * sx.y, 0.0),
		vec4(INV_VIEW_MATRIX[2].xyz * sx.z, 0.0),
		MODEL_MATRIX[3]
	);
	MODELVIEW_MATRIX = VIEW_MATRIX * bb;
}

void fragment() {
	vec2 uv_c = UV * 2.0 - 1.0;
	float r = length(uv_c);
	if (r > 1.0) {
		discard;
	}
	float n = vnoise(UV * 4.5 + vec2(seed_offset, seed_offset * 1.7)) * 0.65
		+ vnoise(UV * 9.0 + vec2(seed_offset * 2.1, -seed_offset)) * 0.35;
	float radial = clamp(1.0 - pow(r, softness), 0.0, 1.0);
	float density = smoothstep(0.14, 0.82, radial * (0.62 + n * 0.68));
	float alpha = density * smoke_color.a;
	if (alpha < 0.02) {
		discard;
	}
	// 轻微模拟烟团上部受光、底部偏暗的体积层次
	float shade = mix(0.76, 1.18, clamp(1.0 - UV.y * 0.85 + n * 0.25, 0.0, 1.0));
	ALBEDO = smoke_color.rgb * shade;
	ALPHA = alpha;
}
