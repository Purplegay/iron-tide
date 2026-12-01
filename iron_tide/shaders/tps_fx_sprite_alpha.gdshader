shader_type spatial;
render_mode unshaded, cull_disabled, blend_mix, depth_draw_never;

uniform sampler2D tex : source_color, filter_linear, repeat_disable;
uniform vec4 region_uv = vec4(0.0, 0.0, 1.0, 1.0);
uniform float brightness = 1.18;
uniform float alpha_mult = 1.0;
uniform vec4 tint = vec4(1.0, 1.0, 1.0, 1.0);

void vertex() {
	// 面向摄像机的全向广告牌（保留缩放）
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
	vec2 uv = region_uv.xy + UV * region_uv.zw;
	vec4 c = texture(tex, uv);
	float a = c.a * alpha_mult * tint.a;
	if (a < 0.02) {
		discard;
	}
	ALBEDO = c.rgb * tint.rgb * brightness;
	ALPHA = a;
}
