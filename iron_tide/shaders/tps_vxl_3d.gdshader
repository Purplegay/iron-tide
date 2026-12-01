shader_type spatial;
render_mode cull_disabled, depth_draw_opaque;

uniform vec4 house_color : source_color = vec4(0.34117647, 0.65882353, 1.0, 1.0);
uniform float remap_enabled = 1.0;
uniform float hit_flash = 0.0;
uniform float burnt_ratio = 0.0;
uniform float alpha_fade = 1.0;
uniform float roughness_val = 0.44;
uniform float metallic_val = 0.38;

void fragment() {
	// 严禁写入 ALPHA，避免 Godot 4 将不透明体素载具强制送入透明渲染队列引发深度错乱与外壳透视；
	// 仅在阵亡渐隐（alpha_fade < 0.995）时使用 4x4 屏幕空间 Bayer 抖动 discard，始终保持不透明深度遮挡。
	if (alpha_fade < 0.995) {
		int px = int(mod(floor(FRAGCOORD.x), 4.0));
		int py = int(mod(floor(FRAGCOORD.y), 4.0));
		int idx = py * 4 + px;
		float bayer = 0.0;
		if (idx == 0) bayer = 0.0;
		else if (idx == 1) bayer = 8.0;
		else if (idx == 2) bayer = 2.0;
		else if (idx == 3) bayer = 10.0;
		else if (idx == 4) bayer = 12.0;
		else if (idx == 5) bayer = 4.0;
		else if (idx == 6) bayer = 14.0;
		else if (idx == 7) bayer = 6.0;
		else if (idx == 8) bayer = 3.0;
		else if (idx == 9) bayer = 11.0;
		else if (idx == 10) bayer = 1.0;
		else if (idx == 11) bayer = 9.0;
		else if (idx == 12) bayer = 15.0;
		else if (idx == 13) bayer = 7.0;
		else if (idx == 14) bayer = 13.0;
		else bayer = 5.0;
		if (alpha_fade <= (bayer + 0.5) / 16.0) {
			discard;
		}
	}

	vec3 rgb = COLOR.rgb;
	bool is_remap = (remap_enabled > 0.5 && COLOR.a > 0.5);
	// COLOR.a > 0.5 标记原版 RA2 unittem.pal 16..31 号阵营色重映射体素（原版调色板为纯红阶 R∈[0.125..1.0], G=B=0）。
	// 直接提取最大通道作为原版 16 级明暗阶，避免按 luma 权重乘 R 导致阵营色被压黑至 ~17%。
	if (is_remap) {
		float ramp = clamp(max(rgb.r, max(rgb.g, rgb.b)), 0.12, 1.0);
		float lum = clamp(0.22 + ramp * 0.90, 0.22, 1.02);
		rgb = clamp(house_color.rgb * lum, vec3(0.0), vec3(0.98));
	}
	// 适度收敛高光与自发光，让体素载具在柔和光照下层次分明不过曝
	rgb = mix(rgb, rgb * vec3(0.24, 0.20, 0.18), clamp(burnt_ratio, 0.0, 1.0));
	float hf = clamp(hit_flash, 0.0, 1.0);
	rgb = mix(rgb, vec3(1.0, 0.58, 0.32), hf * 0.24);
	ALBEDO = rgb;
	METALLIC = mix(is_remap ? metallic_val * 0.40 : metallic_val * 0.80, 0.12, burnt_ratio);
	ROUGHNESS = mix(is_remap ? max(roughness_val, 0.58) : max(roughness_val, 0.50), 0.88, burnt_ratio);
	SPECULAR = 0.38;
	vec3 base_em = rgb * (is_remap ? 0.07 : 0.03) * (1.0 - clamp(burnt_ratio, 0.0, 1.0));
	EMISSION = base_em + vec3(1.0, 0.45, 0.20) * hf * 0.20;
}
