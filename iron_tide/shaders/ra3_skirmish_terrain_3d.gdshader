shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, diffuse_lambert_wrap, specular_schlick_ggx;

// Faithful EA Red Alert 3 / Uprising Terrain.fxh + MacroTexture.fxh + TSCloudMed
// Uses native sampler2DArray so every RA3 terrain TGA has independent mipmaps & hardware repeat
// (zero cross-tile atlas bleeding, zero vertical stripes, crisp native texture detail).
uniform sampler2DArray albedo_array : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2DArray normal_array : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D splat_map : filter_nearest, repeat_disable;
uniform sampler2D macro_tex : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D cloud_tex : source_color, filter_linear_mipmap, repeat_enable;

uniform vec2 map_tiles = vec2(590.0, 440.0);
uniform float layer_count = 36.0;
// Native RA3 terrain TGA covers ~6 tiles per repeat (crisp grass blades & sand grains)
uniform float tile_repeat = 0.165;
uniform float normal_strength : hint_range(0.0, 1.5) = 0.85;
uniform float macro_strength : hint_range(0.0, 1.0) = 0.16;
uniform float cloud_strength : hint_range(0.0, 0.5) = 0.10;
uniform float cloud_speed = 0.007;

varying vec3 v_world_pos;

void vertex() {
	v_world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void eval_cell_from_splat(vec4 sp, vec2 local_uv, out vec3 col, out vec3 nrm) {
	float max_l = max(0.0, layer_count - 1.0);
	float s0 = clamp(floor(sp.r * 255.0 / 7.0 + 0.01), 0.0, max_l);
	float s1 = clamp(floor(sp.g * 255.0 / 7.0 + 0.01), 0.0, max_l);
	float w1 = sp.b * 0.50;

	col = texture(albedo_array, vec3(local_uv, s0)).rgb;
	nrm = texture(normal_array, vec3(local_uv, s0)).rgb;
	if (w1 > 0.01 && abs(s1 - s0) > 0.5) {
		vec3 col1 = texture(albedo_array, vec3(local_uv, s1)).rgb;
		vec3 nrm1 = texture(normal_array, vec3(local_uv, s1)).rgb;
		col = mix(col, col1, w1);
		nrm = mix(nrm, nrm1, w1);
	}
}

void fragment() {
	vec2 grid_pos = UV * map_tiles - vec2(0.5);
	vec2 base_cell = floor(grid_pos);
	vec2 f = clamp(fract(grid_pos), vec2(0.0), vec2(1.0));
	vec2 sf = f * f * (3.0 - 2.0 * f);

	vec2 local_uv = UV * map_tiles * tile_repeat;

	vec2 max_cell = map_tiles - vec2(1.0);
	vec2 inv_tiles = vec2(1.0) / map_tiles;
	vec4 sp00 = texture(splat_map, (clamp(base_cell + vec2(0.0, 0.0), vec2(0.0), max_cell) + vec2(0.5)) * inv_tiles);
	vec4 sp10 = texture(splat_map, (clamp(base_cell + vec2(1.0, 0.0), vec2(0.0), max_cell) + vec2(0.5)) * inv_tiles);
	vec4 sp01 = texture(splat_map, (clamp(base_cell + vec2(0.0, 1.0), vec2(0.0), max_cell) + vec2(0.5)) * inv_tiles);
	vec4 sp11 = texture(splat_map, (clamp(base_cell + vec2(1.0, 1.0), vec2(0.0), max_cell) + vec2(0.5)) * inv_tiles);

	vec3 albedo;
	vec3 nrm;
	bool same_10 = all(lessThan(abs(sp10.rgb - sp00.rgb), vec3(0.004)));
	bool same_01 = all(lessThan(abs(sp01.rgb - sp00.rgb), vec3(0.004)));
	bool same_11 = all(lessThan(abs(sp11.rgb - sp00.rgb), vec3(0.004)));
	if (same_10 && same_01 && same_11) {
		eval_cell_from_splat(sp00, local_uv, albedo, nrm);
	} else {
		vec3 c00; vec3 n00;
		eval_cell_from_splat(sp00, local_uv, c00, n00);
		vec3 c10; vec3 n10;
		if (same_10) { c10 = c00; n10 = n00; } else { eval_cell_from_splat(sp10, local_uv, c10, n10); }
		vec3 c01; vec3 n01;
		if (same_01) { c01 = c00; n01 = n00; } else if (all(lessThan(abs(sp01.rgb - sp10.rgb), vec3(0.004)))) { c01 = c10; n01 = n10; } else { eval_cell_from_splat(sp01, local_uv, c01, n01); }
		vec3 c11; vec3 n11;
		if (same_11) { c11 = c00; n11 = n00; } else if (all(lessThan(abs(sp11.rgb - sp10.rgb), vec3(0.004)))) { c11 = c10; n11 = n10; } else if (all(lessThan(abs(sp11.rgb - sp01.rgb), vec3(0.004)))) { c11 = c01; n11 = n01; } else { eval_cell_from_splat(sp11, local_uv, c11, n11); }
		albedo = mix(mix(c00, c10, sf.x), mix(c01, c11, sf.x), sf.y);
		nrm = mix(mix(n00, n10, sf.x), mix(n01, n11, sf.x), sf.y);
	}

	// Subtle EA MacroTexture.fxh breakup (centered around 1.0 so it never washes out grass)
	vec2 macro_uv = v_world_pos.xz / 66.0;
	float macro_v = texture(macro_tex, macro_uv).r;
	albedo *= mix(1.0, 0.84 + macro_v * 0.32, macro_strength);

	// Gentle EA TSCloudMed drifting tropical cloud shadows
	vec2 cloud_uv = v_world_pos.xz / 140.0 + vec2(TIME * cloud_speed, TIME * cloud_speed * 0.65);
	float cloud = texture(cloud_tex, cloud_uv).r;
	albedo *= mix(1.0 - cloud_strength, 1.0 + cloud_strength * 0.20, cloud);

	// RA3 Uprising LUSaturateColors grade: fresh vibrant emerald tropical grass, clean ivory sand, crisp micro-contrast
	float luma = dot(albedo, vec3(0.299, 0.587, 0.114));
	albedo = mix(vec3(luma), albedo, 1.34);
	// Shift mossy/yellowish olive toward fresh RA3 tropical emerald green while keeping neutral white beach sand clean
	float grass_mask = clamp((albedo.g - albedo.b) * 2.8, 0.0, 1.0) * (1.0 - smoothstep(0.62, 0.85, luma));
	albedo = mix(albedo, albedo * vec3(0.80, 1.14, 0.88), grass_mask * 0.52);
	// Crisp sunny punch without muddying shadows or clipping beach highlights
	albedo = pow(max(albedo, vec3(0.001)), vec3(0.98)) * 1.06;

	ALBEDO = albedo;
	NORMAL_MAP = nrm;
	NORMAL_MAP_DEPTH = normal_strength;
	ROUGHNESS = 0.78;
	METALLIC = 0.0;
	SPECULAR = 0.34;
}
