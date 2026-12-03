shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, diffuse_lambert, specular_schlick_ggx;

#include "res://shaders/ra3_ground_layers.gdshaderinc"
uniform sampler2D depth_map : filter_linear, repeat_disable;
uniform bool use_wet_shore = false;
uniform bool clip_mirror_seabed = false;
uniform float water_level = -1.0;

varying vec3 v_world_pos;

void vertex() {
	v_world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	if (clip_mirror_seabed && (CAMERA_VISIBLE_LAYERS & 131072u) != 0u && v_world_pos.y < water_level) {
		discard;
	}
	vec4 col_spec;
	vec3 nrm;
	float crevice_ao, steepness;
	// Disable triplanar cliff_uv on submerged seabeds: EA Terrain.fx uses planar cell UVs underwater,
	// avoiding horizontal wood-plank striping along underwater canyon slopes.
	bool enable_cliff_uv = (!use_wet_shore) || (v_world_pos.y >= water_level - 0.15);
	ground_layers(UV, v_world_pos, enable_cliff_uv, col_spec, nrm, crevice_ao, steepness);
	// True unaltered EA retail terrain albedo + authentic per-pixel specularIntensity (Alpha)
	vec3 albedo = col_spec.rgb;
	float spec_mask = col_spec.a;

	// Natural rocky toning on exposed sheer cliff mesh faces so no bright yellow grass lip bleeds through
	albedo = mix(albedo, albedo * vec3(0.76, 0.78, 0.80), smoothstep(0.32, 0.80, steepness) * 0.55);

	albedo = ground_weather(albedo, v_world_pos, TIME);
	AO = crevice_ao;
	// Subtle wave-washed wet sand edge strictly along ocean waterline (dry grass/dirt stays 100% matte!)
	float wetness = 0.0;
	if (use_wet_shore) {
		vec4 wd = texture(depth_map, UV);
		float d_sea = wd.r;
		float sh_band = wd.g;
		float tide_pulse = 0.88 + 0.12 * sin(TIME * 2.0 + v_world_pos.x * 0.08 + v_world_pos.z * 0.06);
		wetness = smoothstep(0.42, 0.90, sh_band) * (1.0 - smoothstep(0.015, 0.09, d_sea)) * (1.0 - steepness) * tide_pulse;
		albedo *= mix(1.0, 0.84, wetness * 0.65);
	}


	ALBEDO = albedo;
	NORMAL_MAP = nrm;
	NORMAL_MAP_DEPTH = mix(normal_strength, normal_strength * 2.25, smoothstep(0.14, 0.58, steepness));
	// Authentic EA Terrain.fx matte ground response (grass/dirt spec_mask ~0.01 -> 100% matte!)
	ROUGHNESS = mix(mix(0.96, 0.46, spec_mask), 0.24, wetness);
	METALLIC = 0.0;
	SPECULAR = mix(clamp(spec_mask * 0.55, 0.0, 0.45), 0.65, wetness);
}
