shader_type spatial;
render_mode blend_mix, unshaded, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

// Screen-space constant-width silhouette outline next_pass for 2D RA2/YR billboards inside Ra3World3DStage.
// Drawn slightly behind body/turret quads so hardware Z-test automatically removes hull/turret inner seams.
uniform sampler2D sprite_tex : source_color, filter_nearest, repeat_disable;
uniform vec4 region_uv = vec4(0.0, 0.0, 1.0, 1.0);
uniform vec4 outline_color : source_color = vec4(1.0, 0.85, 0.1, 1.0);
uniform float anchor_x = 0.0;
uniform float anchor_y = 0.34;
uniform float forward_bias = -1.0;
uniform float outline_z_bias = -0.06;
uniform float border_px = 1.6;

varying vec2 v_uv_step;
varying vec2 v_local_uv;

void vertex() {
	vec3 cam_right = normalize(INV_VIEW_MATRIX[0].xyz);
	vec3 cam_up = normalize(INV_VIEW_MATRIX[1].xyz);
	vec3 cam_back = normalize(INV_VIEW_MATRIX[2].xyz);
	float sx = length(MODEL_MATRIX[0].xyz);
	float sy = length(MODEL_MATRIX[1].xyz);
	float sz = length(MODEL_MATRIX[2].xyz);
	float forward_clear = (forward_bias >= 0.0 ? forward_bias : sy * 0.28) + outline_z_bias;
	vec3 world_origin = MODEL_MATRIX[3].xyz + cam_right * (sx * anchor_x) + cam_up * (sy * anchor_y) + cam_back * forward_clear;

	vec3 view_origin = (VIEW_MATRIX * vec4(world_origin, 1.0)).xyz;
	float cam_dist = max(-view_origin.z, 1.0);
	float world_per_px = (2.0 * cam_dist) / max(PROJECTION_MATRIX[1][1] * VIEWPORT_SIZE.y, 1.0);
	float pad_world = world_per_px * (border_px + 1.0);
	float ex = sx + pad_world * 2.0;
	float ey = sy + pad_world * 2.0;

	v_uv_step = vec2(world_per_px * border_px / max(sx, 0.001), world_per_px * border_px / max(sy, 0.001));
	vec2 pad_uv = vec2(pad_world / max(sx, 0.001), pad_world / max(sy, 0.001));
	v_local_uv = mix(-pad_uv, vec2(1.0) + pad_uv, UV);

	mat4 bb = mat4(
		vec4(cam_right * ex, 0.0),
		vec4(cam_up * ey, 0.0),
		vec4(cam_back * sz, 0.0),
		vec4(world_origin, 1.0)
	);
	MODELVIEW_MATRIX = VIEW_MATRIX * bb;
}

float sample_alpha(vec2 lu) {
	if (lu.x < 0.0 || lu.y < 0.0 || lu.x > 1.0 || lu.y > 1.0) {
		return 0.0;
	}
	vec2 uv = region_uv.xy + clamp(lu, vec2(0.0), vec2(1.0)) * region_uv.zw;
	return texture(sprite_tex, uv).a;
}

void fragment() {
	if (outline_color.a <= 0.01) {
		discard;
	}
	if (sample_alpha(v_local_uv) >= 0.25) {
		discard;
	}
	float hit = 0.0;
	for (int i = 0; i < 8; i++) {
		float a = float(i) * 0.78539816339;
		vec2 off = vec2(cos(a), sin(a)) * v_uv_step;
		hit = max(hit, sample_alpha(v_local_uv + off));
	}
	if (hit < 0.25) {
		discard;
	}
	ALBEDO = outline_color.rgb;
	ALPHA = outline_color.a;
}
