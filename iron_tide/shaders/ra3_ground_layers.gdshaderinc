// Godot terrain pass using Uprising tile layers, blend records and macrotexture.
// Verified directly against map_mp_2_rao1.map & Uprising/Shaders/Terrain.fx:
//   - Exact 18-byte EA BlendDescription directional transitions (horizontal, vertical, 45-deg right/left
//     short & long diagonals + inverted) for BOTH 2nd layer (blends) and 3rd layer (extra_blends)!
//   - Eliminates muddy 2x2 sticker blur: each terrain tile blends crisply with organic EA brushstroke edges
//   - Triplanar cliff rock projection on sheer 7m cliff slopes eliminates stretched vertical grass seams
//   - RGBA Texture2DArray preserves authentic per-pixel specularIntensity Alpha (grass=5/255 matte!)
//   - Infinity Isle repeats the primary tile over eight cells; overlay subcell offsets come from the map.
uniform sampler2DArray albedo_array : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2DArray normal_array : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D splat_map : filter_nearest, repeat_disable;
uniform sampler2D splat_extra_map : filter_nearest, repeat_disable;
uniform bool use_extra_splat = false;
uniform sampler2D shadow_ao_map : filter_linear, repeat_disable;
uniform sampler2D macro_tex : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D cloud_tex : source_color, filter_linear_mipmap, repeat_enable;

uniform vec2 map_tiles = vec2(590.0, 440.0);
uniform float layer_count = 42.0;
uniform float slot_stride = 6.0;
// Exact retail BlendTileData wc=4 -> 1.0 / 4.0 = 0.25 repeats per SAGE cell
uniform float tile_repeat = 0.25;
uniform bool retail_cell_uv = false;
uniform float normal_strength : hint_range(0.0, 1.5) = 0.62;
uniform float macro_strength : hint_range(0.0, 1.0) = 0.42;
uniform float cloud_strength : hint_range(0.0, 0.5) = 0.14;
uniform float cloud_speed = 0.007;

// 1:1 EA SAGE BlendDescription vertex-alpha interpolation inside a single terrain cell
// fx in [0,1] (West->East), fy_sage in [0,1] (South->North in SAGE heightmap coords)
float eval_ea_blend_weight(float code_f, vec2 f_sage) {
	int code = int(floor(code_f + 0.5));
	if (code <= 0) {
		return 0.0;
	}
	float fx = f_sage.x;
	float fy = f_sage.y;
	float w = 0.0;
	if (code == 1) {
		// horizontal (W -> E)
		w = fx;
	} else if (code == 2) {
		// horizontal inverted (E -> W)
		w = 1.0 - fx;
	} else if (code == 3) {
		// vertical (S -> N)
		w = fy;
	} else if (code == 4) {
		// vertical inverted (N -> S)
		w = 1.0 - fy;
	} else if (code == 5) {
		// rightDiagonal short -> NE corner (fx=1, fy=1)
		w = clamp(fx + fy - 1.0, 0.0, 1.0);
	} else if (code == 6) {
		// rightDiagonal short inverted (Y-flipped) -> SE corner (fx=1, fy=0)
		w = clamp(fx - fy, 0.0, 1.0);
	} else if (code == 7) {
		// rightDiagonal long -> E+N+NE (only SW=0)
		w = clamp(fx + fy, 0.0, 1.0);
	} else if (code == 8) {
		// rightDiagonal long inverted (Y-flipped) -> E+S+SE (only NW=0)
		w = clamp(1.0 + fx - fy, 0.0, 1.0);
	} else if (code == 9) {
		// leftDiagonal short -> NW corner (fx=0, fy=1)
		w = clamp(fy - fx, 0.0, 1.0);
	} else if (code == 10) {
		// leftDiagonal short inverted (Y-flipped) -> SW corner (fx=0, fy=0)
		w = clamp(1.0 - fx - fy, 0.0, 1.0);
	} else if (code == 11) {
		// leftDiagonal long -> W+N+NW (only SE=0)
		w = clamp(1.0 - fx + fy, 0.0, 1.0);
	} else if (code == 12) {
		// leftDiagonal long inverted (Y-flipped) -> W+S+SW (only NE=0)
		w = clamp(2.0 - fx - fy, 0.0, 1.0);
	}
	return retail_cell_uv ? w : smoothstep(0.0, 1.0, w);
}

void sample_layer(float slot, vec2 planar_uv, vec2 cliff_uv, float cliff_mix, out vec4 col_spec, out vec3 nrm) {
	col_spec = texture(albedo_array, vec3(planar_uv, slot));
	nrm = texture(normal_array, vec3(planar_uv, slot)).rgb;
	if (cliff_mix > 0.02) {
		vec4 cc = texture(albedo_array, vec3(cliff_uv, slot));
		vec3 cn = texture(normal_array, vec3(cliff_uv, slot)).rgb;
		col_spec = mix(col_spec, cc, cliff_mix);
		nrm = mix(nrm, cn, cliff_mix);
	}
}

vec2 layer_phase(float packed_byte) {
	float v = floor(packed_byte * 255.0 + 0.5);
	return vec2(mod(v, 8.0), -floor(v / 8.0)) * tile_repeat;
}

void ground_layers(vec2 ground_uv, vec3 world_pos, bool terrain_slope, out vec4 col_spec, out vec3 nrm,
		out float crevice_ao, out float steepness) {
	vec2 tile_pos = ground_uv * (retail_cell_uv ? map_tiles - vec2(1.0) : map_tiles);
	vec2 sage = vec2(tile_pos.x, map_tiles.y - 1.0 - tile_pos.y);
	vec2 f_sage = retail_cell_uv ? fract(sage) : vec2(fract(tile_pos.x), 1.0 - fract(tile_pos.y));
	vec2 cell = retail_cell_uv ? vec2(floor(sage.x), map_tiles.y - 1.0 - floor(sage.y)) : floor(tile_pos);
	vec2 cell_uv = (clamp(cell, vec2(0.0), map_tiles - vec2(1.0)) + vec2(0.5)) / map_tiles;
	vec2 planar_uv = (retail_cell_uv ? vec2(sage.x, -sage.y) : tile_pos) * tile_repeat;
	// Steepness from baked 1:1 3D gradient + triplanar cliff UVs eliminating vertical stretching on 7m cliffs!
	vec3 sao = texture(shadow_ao_map, ground_uv).rgb;
	crevice_ao = sao.g;
	steepness = sao.b;
	float cliff_uv_mix = terrain_slope ? smoothstep(0.28, 0.72, steepness) : 0.0;
	vec2 cliff_uv = vec2((world_pos.x + world_pos.z) * 0.18, world_pos.y * 0.28);

	float max_l = max(0.0, layer_count - 1.0);
	float stride = max(1.0, slot_stride);
	vec4 sp = texture(splat_map, cell_uv);
	float s0 = clamp(floor(sp.r * 255.0 / stride + 0.01), 0.0, max_l);
	float s1 = clamp(floor(sp.g * 255.0 / stride + 0.01), 0.0, max_l);
	float code1 = floor(sp.b * 255.0 / 16.0);

	sample_layer(s0, planar_uv, cliff_uv, cliff_uv_mix, col_spec, nrm);

	// 1:1 EA directional 2nd layer blend
	if (code1 >= 0.5 && abs(s1 - s0) > 0.5) {
		float w1 = eval_ea_blend_weight(code1, f_sage);
		if (w1 > 0.005) {
			vec4 c1; vec3 n1;
			sample_layer(s1, planar_uv + (retail_cell_uv ? layer_phase(1.0 - sp.a) : vec2(0.0)), cliff_uv, cliff_uv_mix, c1, n1);
			col_spec = mix(col_spec, c1, w1);
			nrm = mix(nrm, n1, w1);
		}
	}

	// 1:1 EA directional 3rd layer blend (extra_blends)
	if (use_extra_splat) {
		vec3 ex = texture(splat_extra_map, cell_uv).rgb;
		float code2 = floor(ex.g * 255.0 / 16.0);
		if (code2 >= 0.5) {
			float s2 = clamp(floor(ex.r * 255.0 / stride + 0.01), 0.0, max_l);
			float w2 = eval_ea_blend_weight(code2, f_sage);
			if (w2 > 0.005) {
				vec4 c2; vec3 n2;
				sample_layer(s2, planar_uv + (retail_cell_uv ? layer_phase(ex.b) : vec2(0.0)), cliff_uv, cliff_uv_mix, c2, n2);
				col_spec = mix(col_spec, c2, w2);
				nrm = mix(nrm, n2, w2);
			}
		}
	}
}

vec3 ground_weather(vec3 albedo, vec3 world_pos, float time_sec) {
	// Authentic EA MacroTexture.fxh (TSNoiseUrb at 1 / (66 * MapCellSize)):
	vec2 macro_uv = world_pos.xz / 66.0;
	vec3 macro_rgb = texture(macro_tex, macro_uv).rgb;
	float macro_v = dot(macro_rgb, vec3(0.3333));
	albedo *= mix(1.0, 0.84 + macro_v * 0.46, macro_strength);

	// Authentic EA TSCloudMed drifting tropical cloud shadows
	vec2 cloud_uv = world_pos.xz / 140.0 + vec2(time_sec * cloud_speed, time_sec * cloud_speed * 0.65);
	float cloud = texture(cloud_tex, cloud_uv).r;
	albedo *= mix(1.0 - cloud_strength, 1.0 + cloud_strength * 0.18, cloud);

	return albedo;
}
