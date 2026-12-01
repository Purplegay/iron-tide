shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, diffuse_burley, specular_schlick_ggx;

uniform sampler2D albedo_atlas : source_color, filter_linear_mipmap, repeat_disable;
uniform sampler2D normal_atlas : hint_normal, filter_linear_mipmap, repeat_disable;
uniform sampler2D splat_map : filter_nearest, repeat_disable;
uniform vec2 map_tiles = vec2(105.0, 105.0);
uniform float tile_repeat = 0.25;
uniform vec4 tint_color : source_color = vec4(0.92, 0.95, 1.0, 1.0);
uniform float normal_strength : hint_range(0.0, 1.5) = 0.72;
uniform float roughness_base : hint_range(0.2, 1.0) = 0.92;

vec2 atlas_uv_for_slot(float slot_f, vec2 local_uv) {
	float s = clamp(floor(slot_f + 0.001), 0.0, 15.0);
	float col = mod(s, 4.0);
	float row = floor(s * 0.25);
	// Leave safe margin inside each 1/4 cell to eliminate seam bleeding
	vec2 inner = fract(local_uv) * 0.242 + 0.004;
	return vec2(col, row) * 0.25 + inner;
}

void eval_cell_from_splat(vec4 sp, vec2 local_uv, vec2 dux, vec2 duy, out vec3 col, out vec3 nrm) {
	float s0 = floor(sp.r * 16.0);
	float s1 = floor(sp.g * 16.0);
	float w1 = sp.b * 0.45;

	vec2 uv0 = atlas_uv_for_slot(s0, local_uv);
	col = textureGrad(albedo_atlas, uv0, dux, duy).rgb;
	nrm = textureGrad(normal_atlas, uv0, dux, duy).rgb;
	if (w1 > 0.01 && abs(s1 - s0) > 0.5) {
		vec2 uv1 = atlas_uv_for_slot(s1, local_uv);
		vec3 col1 = textureGrad(albedo_atlas, uv1, dux, duy).rgb;
		vec3 nrm1 = textureGrad(normal_atlas, uv1, dux, duy).rgb;
		col = mix(col, col1, w1);
		nrm = mix(nrm, nrm1, w1);
	}
}

void fragment() {
	vec2 grid_pos = UV * map_tiles - vec2(0.5);
	vec2 base_cell = floor(grid_pos);
	vec2 f = clamp(fract(grid_pos), vec2(0.0), vec2(1.0));
	// Smoothstep softens grid borders into organic RA3 terrain transitions
	vec2 sf = f * f * (3.0 - 2.0 * f);

	vec2 local_uv = UV * map_tiles * tile_repeat;
	vec2 dux = dFdx(local_uv) * 0.242;
	vec2 duy = dFdy(local_uv) * 0.242;

	vec2 max_cell = map_tiles - vec2(1.0);
	vec2 inv_tiles = vec2(1.0) / map_tiles;
	vec4 sp00 = texture(splat_map, (clamp(base_cell + vec2(0.0, 0.0), vec2(0.0), max_cell) + vec2(0.5)) * inv_tiles);
	vec4 sp10 = texture(splat_map, (clamp(base_cell + vec2(1.0, 0.0), vec2(0.0), max_cell) + vec2(0.5)) * inv_tiles);
	vec4 sp01 = texture(splat_map, (clamp(base_cell + vec2(0.0, 1.0), vec2(0.0), max_cell) + vec2(0.5)) * inv_tiles);
	vec4 sp11 = texture(splat_map, (clamp(base_cell + vec2(1.0, 1.0), vec2(0.0), max_cell) + vec2(0.5)) * inv_tiles);

	vec3 albedo;
	vec3 nrm;
	// 像素级等价快路径：当 2x2 四个相邻格 splat 完全一致（绝大多数平坦基地/雪地/道路像素）时，
	// 仅执行 1 次 albedo + normal 图集采样，彻底省去 75% 重复 4K 纹理采样
	bool same_10 = all(lessThan(abs(sp10.rgb - sp00.rgb), vec3(0.004)));
	bool same_01 = all(lessThan(abs(sp01.rgb - sp00.rgb), vec3(0.004)));
	bool same_11 = all(lessThan(abs(sp11.rgb - sp00.rgb), vec3(0.004)));
	if (same_10 && same_01 && same_11) {
		eval_cell_from_splat(sp00, local_uv, dux, duy, albedo, nrm);
	} else {
		vec3 c00; vec3 n00;
		eval_cell_from_splat(sp00, local_uv, dux, duy, c00, n00);

		vec3 c10; vec3 n10;
		if (same_10) {
			c10 = c00; n10 = n00;
		} else {
			eval_cell_from_splat(sp10, local_uv, dux, duy, c10, n10);
		}

		vec3 c01; vec3 n01;
		if (same_01) {
			c01 = c00; n01 = n00;
		} else if (all(lessThan(abs(sp01.rgb - sp10.rgb), vec3(0.004)))) {
			c01 = c10; n01 = n10;
		} else {
			eval_cell_from_splat(sp01, local_uv, dux, duy, c01, n01);
		}

		vec3 c11; vec3 n11;
		if (same_11) {
			c11 = c00; n11 = n00;
		} else if (all(lessThan(abs(sp11.rgb - sp10.rgb), vec3(0.004)))) {
			c11 = c10; n11 = n10;
		} else if (all(lessThan(abs(sp11.rgb - sp01.rgb), vec3(0.004)))) {
			c11 = c01; n11 = n01;
		} else {
			eval_cell_from_splat(sp11, local_uv, dux, duy, c11, n11);
		}

		albedo = mix(mix(c00, c10, sf.x), mix(c01, c11, sf.x), sf.y);
		nrm = mix(mix(n00, n10, sf.x), mix(n01, n11, sf.x), sf.y);
	}

	ALBEDO = albedo * tint_color.rgb;
	NORMAL_MAP = nrm;
	NORMAL_MAP_DEPTH = normal_strength;
	ROUGHNESS = roughness_base;
	METALLIC = 0.02;
	SPECULAR = 0.22;
}
