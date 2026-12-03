shader_type spatial;
render_mode unshaded, fog_disabled, cull_disabled, depth_draw_never, depth_test_disabled, shadows_disabled;
uniform sampler2D scene_depth : hint_depth_texture, repeat_disable, filter_nearest;
uniform sampler2D sight : filter_linear, repeat_disable;
uniform vec3 fog_u;
uniform vec3 fog_v;
uniform float sea;

void vertex() {
	POSITION = vec4(VERTEX.xy, 1.0, 1.0);
}

void fragment() {
	float d = texture(scene_depth, SCREEN_UV).r;
	vec4 w = INV_VIEW_MATRIX * INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, mix(CLIP_SPACE_FAR, 1.0, d), 1.0);
	vec3 p = w.xyz / w.w;
	vec3 eye = INV_VIEW_MATRIX[3].xyz;
	// Transparent water may leave the seabed in the depth buffer.
	if (p.y < sea && eye.y > sea) {
		p = mix(eye, p, (eye.y - sea) / (eye.y - p.y));
	}
	vec3 xz = vec3(p.xz, 1.0);
	vec2 uv = vec2(dot(fog_u, xz), dot(fog_v, xz));
	vec2 t = vec2(0.85) / vec2(textureSize(sight, 0));
	float a = texture(sight, uv).a * 0.5;
	a += 0.125 * (texture(sight, uv + t).a + texture(sight, uv - t).a
		+ texture(sight, uv + vec2(t.x, -t.y)).a + texture(sight, uv + vec2(-t.x, t.y)).a);
	ALBEDO = vec3(0.006, 0.010, 0.018);
	ALPHA = any(notEqual(uv, clamp(uv, vec2(0.0), vec2(1.0)))) ? 1.0 : a;
}
