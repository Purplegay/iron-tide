shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_back, unshaded;
#include "res://shaders/ra3_water_transparency.gdshaderinc"

// Faithful EA Red Alert 3 / Uprising FXOceanRA3 (Ocean.fx) optical water model:
// Direct energy-accurate water shading (no double Lambert darkening) combining:
//   1. Authentic EA art\terrain\lutdepthtint.tga depth-tinted crystal shoals -> turquoise -> RA3 azure ocean
//   2. 3-octave normal ripples from authentic EA Texture:Octave3_NRM (1024x1024)
//   3. Glossy RA3 jelly-water wave face shading + sunlit sky/cloud Fresnel reflection
//   4. Crisp pin-point sun specular glints + broad glossy highlight
//   5. Clean lacy rolling surf from authentic EA Texture:OceanFoam (512x512)
#include "res://shaders/ra3_cloud_uv.gdshaderinc"
uniform sampler2D depth_map : filter_linear, repeat_disable;
uniform sampler2D lut_depth_tint : source_color, filter_linear, repeat_disable;
uniform sampler2D octave_nrm : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D foam_tex : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D cloud_tex : source_color, filter_linear_mipmap, repeat_enable;

uniform vec3 sun_dir_world = vec3(-0.616, 0.726, -0.308);
uniform vec3 sun_color : source_color = vec3(1.0, 0.96, 0.88);
uniform float spec_exponent = 160.0;
uniform float spec_mult = 1.15;

varying vec3 v_world_pos;

void vertex() {
	v_world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

vec2 rot2d(vec2 p, float a) {
	float c = cos(a);
	float s = sin(a);
	return vec2(p.x * c - p.y * s, p.x * s + p.y * c);
}

void fragment() {
	vec4 dsample = texture(depth_map, UV);
	float depth = dsample.r;   // 0 at shoreline -> 1 in deep ocean
	float land_m = dsample.b;  // 1 on dry land

	if (land_m > 0.64 && depth < 0.008) {
		discard;
	}

	vec2 wp = v_world_pos.xz;
	float t = TIME;

	// EA FXOceanRA3 3-octave normal sampling from authentic Octave3_NRM (1024x1024)
	vec2 uv1a = rot2d(wp * 0.068, 0.35) + vec2(t * 0.032, t * 0.017);
	vec2 uv1b = rot2d(wp * 0.074, -0.35) + vec2(-t * 0.025, t * 0.021);
	vec2 uv2a = rot2d(wp * 0.028, 0.16) + vec2(t * 0.020, -t * 0.013);
	vec2 uv2b = rot2d(wp * 0.024, -0.18) + vec2(-t * 0.016, -t * 0.018);
	vec2 uv3  = rot2d(wp * 0.0085, 0.22) + vec2(t * 0.007, t * 0.005);

	vec3 n1 = (texture(octave_nrm, uv1a).rgb + texture(octave_nrm, uv1b).rgb) * 0.5 * 2.0 - 1.0;
	vec3 n2 = (texture(octave_nrm, uv2a).rgb + texture(octave_nrm, uv2b).rgb) * 0.5 * 2.0 - 1.0;
	vec3 n3 = texture(octave_nrm, uv3).rgb * 2.0 - 1.0;

	// Pronounced RA3 sculpted jelly-wave surface normal (Y = up)
	vec2 wave_xy = n1.xy * 0.55 + n2.xy * 0.68 + n3.xy * 0.24;
	vec3 world_n = normalize(vec3(wave_xy.x, 1.0, wave_xy.y));

	// Authentic EA LUTDepthTint lookup: crystal turquoise shoals -> rich vibrant RA3 sapphire-teal ocean
	float lut_u = clamp(pow(depth, 0.78) * 0.90, 0.02, 0.96);
	vec3 lut_col = texture(lut_depth_tint, vec2(lut_u, 0.5)).rgb;

	// Add iconic RA3 tropical turquoise subsurface glow in shallow & mid reefs
	vec3 shallow_turq = vec3(0.14, 0.78, 0.82);
	float shallow_w = (1.0 - smoothstep(0.02, 0.34, depth));
	vec3 water_body = mix(lut_col * vec3(0.95, 1.12, 1.24), shallow_turq, shallow_w * 0.44);

	// Directional wave-slope shading (sunlit glossy crests vs rich sapphire troughs)
	vec3 l_dir = normalize(sun_dir_world);
	float ndotl = dot(world_n, l_dir);
	float wave_lit = clamp(0.74 + (ndotl - 0.56) * 1.55, 0.42, 1.38);
	// Subtle subsurface scattering on sunlit wave crests
	float sss = pow(clamp(wave_xy.x * 0.7 + wave_xy.y * 0.7 + 0.5, 0.0, 1.0), 2.0) * (0.35 + 0.65 * shallow_w);
	vec3 water_col = water_body * wave_lit + vec3(0.06, 0.38, 0.44) * sss * 0.40;

	// Bright sunlit caustics shimmering in shallow turquoise water
	float caustic = pow(clamp((n1.x * 0.6 + n2.y * 0.6) + 0.55, 0.0, 1.0), 2.6);
	water_col += vec3(0.24, 0.52, 0.58) * caustic * shallow_w * 0.38;

	// Iconic RA3 glossy tropical sky & cloud Fresnel reflection
	vec3 view_world = normalize((INV_VIEW_MATRIX * vec4(VIEW, 0.0)).xyz);
	float ndotv = clamp(dot(world_n, view_world), 0.0, 1.0);
	float fresnel = pow(1.0 - ndotv, 2.2) * 0.58 + 0.12;
	vec3 refl_dir = reflect(-view_world, world_n);
	vec3 sky_zenith = vec3(0.10, 0.50, 0.90);
	vec3 sky_horizon = vec3(0.66, 0.90, 1.00);
	vec3 sky_refl = mix(sky_horizon, sky_zenith, clamp(refl_dir.y * 1.2, 0.0, 1.0));
	// Soft sunlit cumulus clouds mirrored on glossy wave facets
	vec2 refl_cloud_uv = wp / 115.0 + refl_dir.xz * 0.28 + vec2(t * 0.008, t * 0.005);
	float refl_cloud = texture(cloud_tex, refl_cloud_uv).r;
	sky_refl = mix(sky_refl, vec3(0.95, 0.99, 1.0), smoothstep(0.60, 0.92, refl_cloud) * 0.45);
	water_col = mix(water_col, sky_refl, fresnel * 0.40);

	// Crisp RA3 pin-point sun specular sparkles + glossy sunlit sheen across Octave3_NRM ripples
	vec3 h_vec = normalize(l_dir + view_world);
	float ndoth = max(0.0, dot(world_n, h_vec));
	float spec_sparkle = pow(ndoth, 95.0) * 1.35 + pow(ndoth, 280.0) * 1.80;
	float spec_gloss = pow(ndoth, 22.0) * 0.36;
	water_col += sun_color * (spec_sparkle + spec_gloss);

	// Crisp lacy shore foam from authentic OceanFoam (512x512) — no muddy solid white band!
	vec2 f_uv1 = wp * 0.055 + vec2(t * 0.020, -t * 0.013);
	vec2 f_uv2 = wp * 0.036 + vec2(-t * 0.015, t * 0.018);
	float foam_a = texture(foam_tex, f_uv1).r;
	float foam_b = texture(foam_tex, f_uv2).r;
	float lacy = smoothstep(0.24, 0.78, foam_a * 0.65 + foam_b * 0.55);

	float coast_mask = (1.0 - smoothstep(0.42, 0.72, land_m));
	float wave_band = smoothstep(0.11, 0.005, depth) * coast_mask;
	float roll_crest = pow(sin(depth * 62.0 - t * 2.6 + wave_xy.x * 2.5) * 0.5 + 0.5, 2.2);
	float shore_foam = wave_band * (0.18 + 0.82 * roll_crest) * lacy * 0.88;
	// Thin delicate foam lace right at water's edge
	shore_foam += smoothstep(0.018, 0.0, depth) * coast_mask * (0.35 + 0.65 * lacy) * 0.68;
	// Sparse open-sea whitecaps on steep wave peaks
	float crest_foam = smoothstep(0.68, 0.92, lacy) * smoothstep(0.22, 0.65, depth) * smoothstep(0.16, 0.42, length(wave_xy)) * 0.35;
	float total_foam = clamp(shore_foam + crest_foam, 0.0, 0.90);
	water_col = mix(water_col, vec3(0.95, 0.99, 1.0), total_foam);

	// Subtle drifting cloud shadow modulation on ocean
	vec2 cloud_uv = retail_cloud_uv(v_world_pos, t);
	float cloud = texture(cloud_tex, cloud_uv).r;
	water_col *= mix(0.91, 1.04, cloud);

	// Crystal-clear shallow water revealing 3D coral & sandbars -> lush glossy RA3 ocean depth
	float alpha = mix(0.16, 0.72, smoothstep(0.0, 0.22, depth));
	alpha = mix(alpha, 0.90, smoothstep(0.20, 0.65, depth));
	alpha = max(alpha, total_foam * 0.88);
	alpha *= smoothstep(0.72, 0.16, land_m);

	ALBEDO = water_col;
	ALPHA = clamp(alpha, 0.0, 0.94) * map_water_opacity(depth);
}
