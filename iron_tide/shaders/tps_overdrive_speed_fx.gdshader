shader_type canvas_item;
render_mode blend_mix, unshaded;

// 英雄列传 FPS/TPS 战地肾上腺素（过载）全屏边缘速度线与赤红疾速光效着色器
// 特点：中心视区 100% 透亮无遮挡；外围双层极坐标流光速度线 + 激活冲刺波 + 呼吸赤红边缘张力，在雪地亮景与夜战暗景均清晰锐利。

uniform float intensity : hint_range(0.0, 1.0) = 0.0;
uniform float burst : hint_range(0.0, 1.0) = 0.0;
uniform float speed_boost : hint_range(0.0, 1.0) = 0.0;
uniform float fx_time = 0.0;
uniform float aspect = 1.7777;
uniform float ending_pulse : hint_range(0.0, 1.0) = 0.0;

float hash11(float n) {
	return fract(sin(n * 127.1 + 311.7) * 43758.5453123);
}

// 无接缝整数扇区极坐标速度线层（angle01 ∈ [0, 1)）
float speed_layer(float angle01, float r_edge, float sectors, float seed, float speed_mult, float inner_start, float clock_t) {
	float cell_f = angle01 * sectors;
	float id = mod(floor(cell_f), sectors);
	float local_a = fract(cell_f) - 0.5;

	float h1 = hash11(id + seed);
	float h2 = hash11(id * 1.73 + 13.7 + seed);
	float h3 = hash11(id * 2.91 + 41.3 + seed);

	// 约 42% 扇区空出形成疏密错落的手绘疾速感
	float active_ray = step(0.36, h1);

	// 每条速度线起始半径随机交错，越接近屏幕外缘越粗越亮
	float ray_start = inner_start + h2 * 0.24;
	float radial_env = smoothstep(ray_start, ray_start + 0.34, r_edge);

	// 尖端向中心收窄、外缘略宽的锐利速度针
	float half_w = mix(0.035, 0.24, radial_env) * mix(0.55, 1.20, h3);
	float needle = 1.0 - smoothstep(half_w * 0.22, half_w, abs(local_a));

	// 高速向外飞掠的脉冲段 + 轻薄常驻边缘针，杜绝闪烁断层
	float flow = fract(r_edge * mix(1.5, 2.8, h3) - clock_t * speed_mult * mix(0.85, 1.40, h2) + h1 * 9.0);
	float streak = smoothstep(0.06, 0.28, flow) * (1.0 - smoothstep(0.68, 0.96, flow));
	float pulse = 0.38 + 0.62 * streak;

	return active_ray * radial_env * needle * pulse;
}

void fragment() {
	if (intensity <= 0.001) {
		COLOR = vec4(0.0);
	} else {
		// 椭圆归一化坐标：保证 16:9 / 超宽屏四边安全区均匀贴合
		vec2 p = (UV - vec2(0.5)) * 2.0;
		float r_edge = length(p);
		// 仅计算角度时按宽高比校正，使 360° 速度线像素宽度一致
		vec2 p_ang = vec2(p.x * max(0.5, aspect), p.y);
		float angle01 = fract(atan(p_ang.y, p_ang.x) / 6.283185307 + 0.5);

		float dyn_speed = 1.0 + speed_boost * 0.65 + burst * 0.85;
		float inner_pull = burst * 0.12 + speed_boost * 0.05;

		// 第 1 层：主高速赤红粗速度线（56 扇区）
		float l_main = speed_layer(angle01, r_edge, 56.0, 3.1, 3.6 * dyn_speed, 0.58 - inner_pull, fx_time);
		// 第 2 层：细密高频疾速白红针刺线（112 扇区）
		float l_fine = speed_layer(angle01, r_edge, 112.0, 29.7, 5.4 * dyn_speed, 0.64 - inner_pull * 0.8, fx_time + 1.37);
		// 第 3 层：外角强化动感线（72 扇区，仅靠外框）
		float l_rim = speed_layer(angle01, r_edge, 72.0, 71.3, 4.2 * dyn_speed, 0.78 - inner_pull * 0.5, fx_time * 1.15);

		float lines = clamp(l_main * 0.82 + l_fine * 0.68 + l_rim * 0.55, 0.0, 1.35);

		// 边缘赤红肾上腺素能量暗晕（中心完全清透，靠四边/四角增强雪地与暗景对比度）
		float vig_outer = smoothstep(0.64 - inner_pull * 0.5, 1.38, r_edge);
		float vig_corner = smoothstep(0.84, 1.42, r_edge);
		float breath = 0.88 + 0.12 * sin(fx_time * 9.5);
		// 结束前 1.2 秒轻微呼吸闪烁提示即将退出过载
		float end_flicker = 1.0 - ending_pulse * (0.24 * (0.5 + 0.5 * sin(fx_time * 28.0)));

		// 激活瞬间的径向扩散冲击环（0.4s 内从视野中圈掠向边缘）
		float shock_r = mix(0.42, 1.48, 1.0 - burst);
		float shock_band = (1.0 - smoothstep(0.0, 0.18, abs(r_edge - shock_r))) * burst * smoothstep(0.35, 0.55, r_edge);

		// 色彩层次：深绯红衬底 + 炽红主速度线 + 亮红橙/白金高速针芯
		vec3 col_vig = mix(vec3(0.72, 0.06, 0.06), vec3(0.96, 0.14, 0.08), vig_corner);
		vec3 col_line = mix(vec3(1.0, 0.16, 0.10), vec3(1.0, 0.68, 0.44), clamp(l_fine * 0.75 + burst * 0.35, 0.0, 1.0));
		vec3 col_shock = vec3(1.0, 0.42, 0.24);

		float vig_a = vig_outer * (0.22 + 0.16 * burst + 0.08 * speed_boost) * breath;
		float line_a = clamp(lines * (0.52 + 0.24 * burst + 0.14 * speed_boost), 0.0, 0.82);
		float shock_a = shock_band * 0.42;

		float total_a = clamp(vig_a + line_a + shock_a, 0.0, 0.86) * intensity * end_flicker;
		// 强制中心 0.46 内绝对零像素，确保准星与主角完全清晰
		total_a *= smoothstep(0.44, 0.56, r_edge);

		vec3 rgb = (col_vig * vig_a + col_line * line_a + col_shock * shock_a) / max(0.001, vig_a + line_a + shock_a);
		COLOR = vec4(rgb, total_a);
	}
}
