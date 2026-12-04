shader_type spatial;
render_mode blend_mix, unshaded, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

// Screen-space constant-width silhouette outline next_pass for 2D RA2/YR billboards inside Ra3World3DStage.
// Drawn slightly behind body/turret quads so hardware Z-test automatically removes hull/turret inner seams.
uniform sampler2D sprite_tex : source_color, filter_nearest, repeat_disable;
uniform vec4 region_uv = vec4(0.0, 0.0, 1.0, 1.0);
uniform vec4 outline_color : source_color = vec4(1.0, 0.85, 0.1, 1.0);
uniform float anchor_x = 0.0;
uniform float anchor_y = 0.34;
uniform float dock_push = 0.0;
uniform float forward_bias = -1.0;
uniform float outline_z_bias = -0.06;
uniform float border_px = 1.6;

void vertex() {
	vec3 cam_right = normalize(INV_VIEW_MATRIX[0].xyz);
	vec3 cam_up = normalize(INV_VIEW_MATRIX[1].xyz);
	vec3 cam_back = normalize(INV_VIEW_MATRIX[2].xyz);
	float sx = length(MODEL_MATRIX[0].xyz);
	float sy = length(MODEL_MATRIX[1].xyz);
	float sz = length(MODEL_MATRIX[2].xyz);
	float forward_clear = (forward_bias >= 0.0 ? forward_bias : sy * 0.28) + outline_z_bias;
	vec3 world_origin = MODEL_MATRIX[3].xyz + cam_right * (sx * anchor_x) + cam_up * (sy * anchor_y) + cam_back * forward_clear;

	mat4 bb = mat4(
		vec4(cam_right * sx, 0.0),
		vec4(cam_up * sy, 0.0),
		vec4(cam_back * sz, 0.0),
		vec4(world_origin, 1.0)
	);
	MODELVIEW_MATRIX = VIEW_MATRIX * bb;
	// Scale view-space coordinates together so perspective division preserves screen XY.
	if (dock_push > 0.0) {
		float ratio = max(0.01, 1.0 - dock_push / max(0.001, -MODELVIEW_MATRIX[3].z));
		MODELVIEW_MATRIX[0].xyz *= ratio;
		MODELVIEW_MATRIX[1].xyz *= ratio;
		MODELVIEW_MATRIX[3].xyz *= ratio;
	}
}

float sample_alpha(vec2 lu) {
	if (lu.x < 0.0 || lu.y < 0.0 || lu.x > 1.0 || lu.y > 1.0) {
		return 0.0;
	}
	vec2 uv = region_uv.xy + clamp(lu, vec2(0.0), vec2(1.0)) * region_uv.zw;
	return texture(sprite_tex, uv).a;
}

void fragment() {
	vec2 v_uv_step = fwidth(UV) * border_px;
	if (outline_color.a <= 0.01) {
		discard;
	}
	if (sample_alpha(UV) >= 0.25) {
		discard;
	}
	float hit = 0.0;
	for (int i = 0; i < 8; i++) {
		float a = float(i) * 0.78539816339;
		vec2 off = vec2(cos(a), sin(a)) * v_uv_step;
		hit = max(hit, sample_alpha(UV + off));
	}
	if (hit < 0.25) {
		discard;
	}
	ALBEDO = outline_color.rgb;
	ALPHA = outline_color.a;
}
