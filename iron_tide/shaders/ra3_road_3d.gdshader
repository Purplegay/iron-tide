shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_back, diffuse_lambert, specular_schlick_ggx;

// Authentic 1:1 EA Red Alert 3: Uprising 3D Conforming Spline Road Shader
// - Uses authentic YU_DirtRoad01 (RGBA with soft feathery grass/pebble margins) + YU_DirtRoad01_NRM
// - Paired with 5-column terrain-conforming crowned 3D road mesh + proper generated tangents
// - Synchronized with terrain_shadow_ao.png, drifting TSCloudMed shadows, Shroud & HDRColorRange daylight
uniform sampler2D albedo_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D normal_tex : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform bool has_normal = false;
uniform sampler2D specular_tex : filter_linear_mipmap_anisotropic, repeat_enable;
uniform bool has_specular = false;
uniform sampler2D shadow_ao_map : filter_linear, repeat_disable;
uniform sampler2D cloud_tex : source_color, filter_linear_mipmap, repeat_enable;

uniform vec2 map_span = vec2(589.0, 439.0);
uniform float normal_strength : hint_range(0.0, 2.0) = 1.15;
uniform float cloud_strength : hint_range(0.0, 0.5) = 0.14;
uniform float cloud_speed = 0.007;

varying vec3 v_world_pos;
varying vec2 v_map_uv;

void vertex() {
	v_world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_map_uv = clamp((v_world_pos.xz + map_span * 0.5) / map_span, vec2(0.0), vec2(1.0));
}

void fragment() {
	vec4 tex = texture(albedo_tex, UV);
	float alpha = tex.a * COLOR.a;
	if (alpha < 0.03) {
		discard;
	}

	vec3 albedo = tex.rgb;
	// Drifting tropical cloud shadow matching terrain seamlessly
	vec2 cloud_uv = v_world_pos.xz / 140.0 + vec2(TIME * cloud_speed, TIME * cloud_speed * 0.65);
	float cloud = texture(cloud_tex, cloud_uv).r;
	albedo *= mix(1.0 - cloud_strength, 1.0 + cloud_strength * 0.18, cloud);

	// 1:1 Terrain ray-marched cliff shadow & crevice AO
	vec3 sao = texture(shadow_ao_map, v_map_uv).rgb;
	AO = sao.g;


	ALBEDO = albedo;
	ALPHA = clamp(alpha, 0.0, 1.0);
	if (has_normal) {
		NORMAL_MAP = texture(normal_tex, UV).rgb;
		NORMAL_MAP_DEPTH = normal_strength;
	}
	float spec = has_specular ? texture(specular_tex, UV).r : 0.05;
	ROUGHNESS = mix(0.96, 0.48, spec);
	METALLIC = 0.0;
	SPECULAR = spec;
}
