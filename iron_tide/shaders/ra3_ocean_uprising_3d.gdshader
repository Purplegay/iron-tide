shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_back, unshaded;
#include "res://shaders/ra3_water_transparency.gdshaderinc"
#include "res://shaders/ra3_implosion_wave.gdshaderinc"

// 1:1 port of EA Red Alert 3: Uprising Ocean.fx (VS_HIGH + PS_ULTRAHIGH) + W3DMesh:FXOCEANRA3 constants:
//   - Live OceanDisplacementTexture (StaticDisplacement from Octave3_NRM.a + BlurU + BlurV) for
//     3D vertex wave displacement (worldPos += waveDisp * 300 SAGE) and pixel height-gradient normals
//   - Exact 55-deg diverging Octave3_NRM fine wave normal blend -> sculpted wave crests (Nn = normalize(nDisp * 50 + up))
//   - Live WaterRefractionTexture (already shaded by UnderwaterDeferred FXDepthLut + chromatic FXCaustics)
//     with original colorDelta edge-bleed rejection
//   - Live black-cleared planar WaterReflectionTexture (* 0.5 additive, no sky dome washout)
//   - Authentic HDR FXOceanCubeMap rotated into directional light space (RotateEnvironmentMap.fx)
//     modulated by Fresnel & sun color (GammaToLinear * sun_color * fresnel * 2.0)
//   - Authentic FXOceanRA3 OceanFoam dual counter-scrolling crest foam (FoamHeight=-2.8, FoamBlend=2.0,
//     Foam1Scalar=2.82, Foam2Scalar=1.0, FoamSpeed=1.0) + soft shoreline contact feathering

#include "res://shaders/ra3_cloud_uv.gdshaderinc"
uniform sampler2D refraction_scene : filter_linear, repeat_disable;
uniform sampler2D reflection_scene : filter_linear, repeat_disable;
uniform sampler2D disp_tex : filter_nearest, repeat_disable;
uniform sampler2D depth_map : filter_linear, repeat_disable;
uniform sampler2D octave_nrm : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D foam_tex : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D ocean_cubemap_strip : filter_linear, repeat_disable;
uniform sampler2D cloud_tex : source_color, filter_linear_mipmap, repeat_enable;

uniform vec2 disp_origin_xz = vec2(-90.0, -90.0);
uniform float disp_span_world = 180.0;
uniform float disp_tex_size = 512.0;
uniform float sage_units_per_3d = 10.0;

uniform vec3 sun_dir_world = vec3(-0.742, 0.517, -0.382);
uniform vec3 sun_color : source_color = vec3(1.0, 0.95, 0.86);

varying vec3 v_world_pos;
varying vec4 v_disp_uv;
varying vec4 v_foam_uv;

vec3 decode_disp(vec2 uv) {
	vec4 s = textureLod(disp_tex, clamp(uv, vec2(0.002), vec2(0.998)), 0.0);
	vec2 xy = (s.rg * 2.0 - vec2(1.0)) * 0.14;
	float z_norm = s.b + s.a / 255.0;
	float z = (z_norm * 2.0 - 1.0) * 0.045;
	return vec3(xy, z);
}

float sample_disp_height(vec2 uv) {
	// Nearest-pixel 16-bit decode with manual bilinear interpolation so high/low byte boundaries never spike!
	vec2 tex_pos = clamp(uv, vec2(0.002), vec2(0.998)) * disp_tex_size - vec2(0.5);
	vec2 f = fract(tex_pos);
	vec2 base = (floor(tex_pos) + vec2(0.5)) / disp_tex_size;
	float step_uv = 1.0 / disp_tex_size;
	vec4 s00 = textureLod(disp_tex, base, 0.0);
	vec4 s10 = textureLod(disp_tex, base + vec2(step_uv, 0.0), 0.0);
	vec4 s01 = textureLod(disp_tex, base + vec2(0.0, step_uv), 0.0);
	vec4 s11 = textureLod(disp_tex, base + vec2(step_uv, step_uv), 0.0);
	float h00 = s00.b + s00.a / 255.0;
	float h10 = s10.b + s10.a / 255.0;
	float h01 = s01.b + s01.a / 255.0;
	float h11 = s11.b + s11.a / 255.0;
	float h = mix(mix(h00, h10, f.x), mix(h01, h11, f.x), f.y);
	return (h * 2.0 - 1.0) * 0.045;
}

vec3 sample_fx_ocean_cubemap(vec3 dir_light_space) {
	vec3 a = abs(dir_light_space);
	float face = 0.0;
	float sc = 0.0;
	float tc = 0.0;
	float ma = 1.0;
	if (a.x >= a.y && a.x >= a.z) {
		ma = max(a.x, 1e-5);
		if (dir_light_space.x >= 0.0) {
			face = 0.0; sc = -dir_light_space.z; tc = -dir_light_space.y;
		} else {
			face = 1.0; sc = dir_light_space.z; tc = -dir_light_space.y;
		}
	} else if (a.y >= a.x && a.y >= a.z) {
		ma = max(a.y, 1e-5);
		if (dir_light_space.y >= 0.0) {
			face = 2.0; sc = dir_light_space.x; tc = dir_light_space.z;
		} else {
			face = 3.0; sc = dir_light_space.x; tc = -dir_light_space.z;
		}
	} else {
		ma = max(a.z, 1e-5);
		if (dir_light_space.z >= 0.0) {
			face = 4.0; sc = dir_light_space.x; tc = -dir_light_space.y;
		} else {
			face = 5.0; sc = -dir_light_space.x; tc = -dir_light_space.y;
		}
	}
	// Clamp inside 128x128 face tile so bilinear filtering never bleeds across strip faces.
	float u = clamp(0.5 * (sc / ma + 1.0), 0.5 / 128.0, 127.5 / 128.0);
	float v = clamp(0.5 * (tc / ma + 1.0), 0.5 / 128.0, 127.5 / 128.0);
	vec4 rgbm = texture(ocean_cubemap_strip, vec2((face + u) / 6.0, v));
	vec3 hdr_gamma = rgbm.rgb * (rgbm.a * 2.0);
	// Under Godot GL Compatibility (unshaded output without separate HDR->sRGB bloom pass),
	// keep authentic FXOceanCubeMap sky sheen visible (like Ocean.fx PS_MEDIUM) while letting
	// the +Z solar core peak sharply.
	vec3 sky_sheen = pow(max(hdr_gamma, vec3(0.0)), vec3(1.15));
	vec3 sun_core = pow(max(hdr_gamma - vec3(0.24), vec3(0.0)), vec3(1.8)) * 2.6;
	return sky_sheen + sun_core;
}

varying vec2 implosion_slope;
void vertex() {
	vec3 wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float t = TIME;

	// EA VS_HIGH dynamic wave vertex displacement (damped cleanly right at beach shoreline)
	float d_shore = textureLod(depth_map, UV, 0.0).r;
	float shore_damp = smoothstep(0.015, 0.14, d_shore);
	vec2 duv = (wp.xz - disp_origin_xz) / disp_span_world;
	vec2 edge = min(duv, vec2(1.0) - duv);
	float win_mask = smoothstep(0.0, 0.06, min(edge.x, edge.y));

	vec3 wave_disp = decode_disp(duv);
	wave_disp = min(wave_disp, vec3(0.13));
	wave_disp.x *= -1.0;
	// SAGE scale_3d_per_sage = 0.1 -> waveDisplacement * 300 SAGE = * 30.0 in 3D units (damped slightly for 512 grid stability)
	vec3 disp_3d = vec3(wave_disp.x, wave_disp.z, -wave_disp.y) * (24.0 * shore_damp * win_mask);
	vec3 impulse = implosion_wave(wp.xz) * shore_damp;
	implosion_slope = impulse.yz;
	disp_3d.y += impulse.x;
	VERTEX += disp_3d;

	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_world_pos = wp;

	// Convert to SAGE horizontal coordinates (wx, wy) = (x * 10, -z * 10)
	vec2 wp_sage = vec2(wp.x * sage_units_per_3d, -wp.z * sage_units_per_3d);

	// Exact FXOceanRA3 Foam UVs (Foam1Scalar=2.82*0.005, Foam2Scalar=1.0*0.004, FoamSpeed=1.0*0.011)
	float f_spd = t * 0.011;
	v_foam_uv = vec4(
		wp_sage * (2.82 * 0.005) + vec2(f_spd, 0.0),
		wp_sage * (1.00 * 0.004) - vec2(f_spd, 0.0)
	);

	// Exact EA Ocean.fx 55-deg OctaveDivergenceAngle + FXOceanRA3 Octave3Speed=0.55, DivergenceSpeed=0.25
	const float c55 = 0.57357644;
	const float s55 = 0.81915204;
	mat2 rot55 = mat2(vec2(c55, s55), vec2(-s55, c55));
	mat2 rot55_t = mat2(vec2(c55, -s55), vec2(s55, c55));
	vec2 base_uv = wp_sage * 0.0025;
	float oct_spd = t * (0.55 * 0.015);
	vec2 uv_a = rot55 * base_uv + vec2(oct_spd * (1.0 + 0.25), 0.0);
	vec2 uv_b = rot55_t * base_uv + vec2(oct_spd * (1.0 - 0.25), 0.0);
	v_disp_uv = vec4(uv_a, uv_b);
}

void fragment() {
	vec4 dsample = texture(depth_map, UV);
	float depth = dsample.r;   // 0 at shoreline -> 1 in deep ocean
	float land_m = dsample.b;  // 1 on dry land

	if (land_m > 0.68 && depth < 0.006) {
		discard;
	}

	// 1. EA Ocean.fx PS_ULTRAHIGH two-level normal:
	//    Dynamic displacement height gradient (BlurU+BlurV) + diverging 55-deg Octave3_NRM fine ripples
	vec3 static_disp = (texture(octave_nrm, v_disp_uv.xy).rgb * 2.0 - 1.0)
		+ (texture(octave_nrm, v_disp_uv.zw).rgb * 2.0 - 1.0);

	vec2 duv = (v_world_pos.xz - disp_origin_xz) / disp_span_world;
	vec2 edge = min(duv, vec2(1.0) - duv);
	float win_mask = smoothstep(0.0, 0.05, min(edge.x, edge.y));
	float texel = 1.0 / disp_tex_size;

	float h_center = sample_disp_height(duv) * win_mask;
	float h_l = sample_disp_height(duv - vec2(texel, 0.0)) * win_mask;
	float h_r = sample_disp_height(duv + vec2(texel, 0.0)) * win_mask;
	float h_u = sample_disp_height(duv - vec2(0.0, texel)) * win_mask;
	float h_d = sample_disp_height(duv + vec2(0.0, texel)) * win_mask;

	// Central-difference gradient (eliminates half-pixel bias & stair-stepping); +V in disp_tex = +Z Godot = -Y SAGE
	float dh_dx = (h_r - h_l) * 0.5;
	float dh_dy_sage = -(h_d - h_u) * 0.5;

	// EA Ocean.fx:484-490 sculpted 3D wave normal: combine blurred Gerstner swell slope + diverging Octave3_NRM ripples
	vec3 n_disp = vec3(dh_dx * 4.5, dh_dy_sage * 4.5, 0.01) * 50.0;
	n_disp = normalize(n_disp + vec3(static_disp.xy * 0.95, static_disp.z * 0.22));
	vec3 nn_sage = normalize(n_disp * 50.0 + vec3(0.0, 0.0, 1.0));
	// Convert SAGE Z-up normal to Godot Y-up normal: (nx, nz, -ny)
	vec3 world_n = normalize(vec3(nn_sage.x, nn_sage.z, -nn_sage.y) - vec3(implosion_slope.x,0.0,implosion_slope.y));

	// 2. EA Ocean.fx:523-544 Refraction of UnderwaterDeferred-shaded seabed/coral/wrecks
	vec2 bend = (mat3(VIEW_MATRIX) * vec3(world_n.x, 0.0, world_n.z)).xy;
	float shore_bend = smoothstep(0.0, 0.05, depth);
	vec2 refr_uv = clamp(SCREEN_UV + bend * (0.042 * shore_bend), vec2(0.002), vec2(0.998));
	vec3 base_col = texture(refraction_scene, SCREEN_UV).rgb;
	vec3 refr_col = texture(refraction_scene, refr_uv).rgb;
	// Original ngavalas edge-bleed rejection (smoothstep around 0.10 to prevent hard pixel stairsteps)
	float reject = smoothstep(0.08, 0.16, distance(refr_col, base_col));
	vec3 water_color = mix(refr_col, base_col, reject);

	// 3. EA Ocean.fx:496-499 + WaterReflection.scrapeh (black-cleared planar reflection, additive * 0.5)
	vec2 mirror_uv = vec2(SCREEN_UV.x, 1.0 - SCREEN_UV.y) + bend * 0.055;
	vec3 refl_col = texture(reflection_scene, clamp(mirror_uv, vec2(0.002), vec2(0.998))).rgb;

	// 4. EA Ocean.fx:493, 502-506, 518 + RotateEnvironmentMap.fx (HDR FXOceanCubeMap in light space)
	vec3 view_world = normalize((INV_VIEW_MATRIX * vec4(VIEW, 0.0)).xyz);
	float ndotv = clamp(dot(view_world, world_n), 0.0, 1.0);
	float fresnel = pow(1.0 - ndotv, 1.35);
	vec3 refl_vec = reflect(-view_world, world_n);

	// Rotate refl_vec into light space (RotateEnvironmentMap.fx:59-63, SAGE Z-up convention)
	vec3 l_world = normalize(sun_dir_world);
	vec3 l_sage = normalize(vec3(l_world.x, -l_world.z, l_world.y));
	vec3 r_sage = vec3(refl_vec.x, -refl_vec.z, refl_vec.y);
	vec3 ref_axis = abs(l_sage.x) < 0.95 ? vec3(1.0, 0.0, 0.0) : vec3(0.0, 1.0, 0.0);
	vec3 l_cross = normalize(cross(l_sage, ref_axis));
	vec3 l_cross2 = cross(l_sage, l_cross);
	vec3 cube_dir = vec3(dot(l_cross, r_sage), dot(l_cross2, r_sage), dot(l_sage, r_sage));

	// Tint open-ocean FXOceanCubeMap reflection with subtle RA3 cerulean sky reflection and wave-slope contrast
	float wave_face = clamp(0.76 + (dot(world_n, l_world) - l_world.y) * 1.15, 0.52, 1.28);
	vec3 deep_tint = mix(vec3(0.75, 0.92, 1.0), vec3(0.42, 0.72, 1.0), smoothstep(0.08, 0.55, depth));
	vec3 env_color = sample_fx_ocean_cubemap(cube_dir) * sun_color * deep_tint * (fresnel * 1.35 + 0.10);
	water_color *= mix(1.0, wave_face, smoothstep(0.02, 0.20, depth));

	// 5. EA Ocean.fx:471-472, 510-517 + FXOceanRA3 constants (FoamHeight=-2.8, FoamBlend=2.0)
	vec3 foam_raw = texture(foam_tex, v_foam_uv.xy).rgb * texture(foam_tex, v_foam_uv.zw).rgb;
	float h_blend = h_center * (300.0 / 2.0) + (2.8 / 2.0 - 1.0);
	vec3 crest_foam = (foam_raw * foam_raw) * clamp(h_blend * 0.22, 0.015, 2.2) * sun_color * smoothstep(0.06, 0.22, depth);

	// Delicate natural lacy foam line right where water meets sand
	float coast_edge = (1.0 - smoothstep(0.0, 0.026, depth)) * (1.0 - smoothstep(0.42, 0.68, land_m));
	float foam_lace = smoothstep(0.22, 0.74, texture(foam_tex, v_foam_uv.xy * 0.45).r);
	vec3 shore_foam = vec3(0.86, 0.94, 0.98) * sun_color * (coast_edge * foam_lace * 0.30);

	// Subtle drifting cloud modulation matching terrain weather
	vec2 cloud_uv = retail_cloud_uv(v_world_pos, TIME);
	float cloud = texture(cloud_tex, cloud_uv).r;
	float cloud_mod = mix(0.92, 1.04, cloud);

	// 6. EA Ocean.fx:546 final composition: waterColor + ((reflectionColor * 0.5) + FoamSamp + envcolor)
	vec3 final_col = water_color + ((refl_col * 0.5) + crest_foam + shore_foam + env_color) * cloud_mod;

	// Smooth alpha feather only on dry shoreline pixels; open ocean is 100% opaque (matching AlphaBlendEnable=false)
	float alpha = 1.0 - smoothstep(0.20, 0.68, land_m);
	ALBEDO = mix(base_col, final_col, map_water_opacity(depth));
	ALPHA = clamp(alpha, 0.0, 1.0);
}
