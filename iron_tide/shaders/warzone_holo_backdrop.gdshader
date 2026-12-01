shader_type canvas_item;

uniform float time_sec = 0.0;
uniform vec2 radar_center = vec2(0.42, 0.50);
uniform vec3 accent_col = vec3(0.18, 0.68, 0.96);

float hash21(vec2 p) {
	p = fract(p * vec2(234.34, 435.345));
	p += dot(p, p + 34.23);
	return fract(p.x * p.y);
}

void fragment() {
	vec2 uv = UV;
	vec2 aspect = vec2(1.7778, 1.0);
	vec2 d = (uv - radar_center) * aspect;
	float dist = length(d);

	// 1) 深海全息指挥舰桥径向基底（中心柔亮深蓝 -> 边缘电影暗角）
	vec3 col = mix(vec3(0.036, 0.095, 0.165), vec3(0.012, 0.025, 0.048), smoothstep(0.0, 0.95, dist));

	// 2) 极细全息经纬坐标网（若隐若现不抢沙盘主体）
	vec2 grid = abs(fract(uv * vec2(24.0, 14.0) - 0.5) - 0.5) / vec2(0.02, 0.02);
	float g_line = 1.0 - min(min(grid.x, grid.y), 1.0);
	col += accent_col * g_line * 0.045 * (1.0 - smoothstep(0.25, 1.05, dist));

	// 3) 360 度缓慢旋转的低轨全息雷达扫描扇面与同心测距环
	float ang = atan(d.y, d.x);
	float sweep_ang = mod(time_sec * 0.42, 6.2831853) - 3.1415926;
	float diff = mod(sweep_ang - ang + 6.2831853, 6.2831853);
	float sector = smoothstep(0.85, 0.0, diff) * smoothstep(0.95, 0.05, dist);
	col += accent_col * sector * 0.11;

	float rings = smoothstep(0.004, 0.0, abs(fract(dist * 4.5 - time_sec * 0.05) - 0.5) - 0.485);
	col += accent_col * rings * 0.06 * smoothstep(0.92, 0.1, dist);

	// 4) 缓慢漂移的高科技星尘数据光点
	vec2 star_uv = uv * vec2(32.0, 18.0) + vec2(time_sec * 0.06, -time_sec * 0.04);
	vec2 cell = floor(star_uv);
	vec2 f = fract(star_uv) - 0.5;
	float h = hash21(cell);
	if (h > 0.86) {
		float blink = 0.5 + 0.5 * sin(time_sec * 2.2 + h * 40.0);
		float dot_g = smoothstep(0.16, 0.0, length(f)) * blink;
		col += vec3(0.55, 0.88, 1.0) * dot_g * 0.28;
	}

	// 5) 细微水平全息扫描纹 + 电影级暗角
	float scan = 0.96 + 0.04 * sin(uv.y * 540.0 + time_sec * 2.0);
	float vig = smoothstep(1.22, 0.25, dist);
	col *= scan * mix(0.62, 1.0, vig);

	COLOR = vec4(col, 1.0);
}
