shader_type canvas_item;
// 战区小地图进出全息光学渐变过渡着色器（无硬切、无糊屏烟雾，丝滑径向光学显影！）

uniform float progress : hint_range(0.0, 1.0) = 0.0;
uniform float focus_u : hint_range(0.0, 1.0) = 0.5;
uniform float focus_v : hint_range(0.0, 1.0) = 0.5;

void fragment() {
	vec2 p = UV - vec2(focus_u, focus_v);
	p.x *= 1.6;
	float dist = length(p);

	// 柔和径向光学渐晕：边缘先柔暗，中心最后合拢/最先显影
	float edge_bias = smoothstep(0.0, 1.15, dist) * 0.36;
	float alpha = clamp(progress * 1.18 + edge_bias * sin(progress * 3.14159265), 0.0, 0.96);

	// 中心微弱全息青蓝光学环，增强纵深显影质感
	float ring_r = mix(1.05, 0.08, progress);
	float ring = exp(-pow((dist - ring_r) * 9.5, 2.0)) * sin(progress * 3.14159265) * 0.42;

	vec3 base_col = mix(vec3(0.015, 0.042, 0.085), vec3(0.032, 0.088, 0.165), smoothstep(0.9, 0.0, dist));
	vec3 col = base_col + vec3(0.22, 0.76, 0.98) * ring;
	COLOR = vec4(col, alpha);
}
