shader_type spatial;
render_mode ambient_light_disabled, specular_disabled, cull_disabled;
#define PASSIVE_STAGE_MESH
#include "res://shaders/stage_status.gdshaderinc"

// ObjectsAllied / ObjectsAlliedTread / ObjectsSoviet, high path. Lights are in Godot map axes.
uniform sampler2D diffuse_map : filter_linear_mipmap_anisotropic;
uniform sampler2D normal_map : filter_linear_mipmap_anisotropic;
uniform sampler2D surface_map : filter_linear_mipmap_anisotropic;
uniform samplerCube environment_map : filter_linear;
uniform vec4 house_color = vec4(1.0);
uniform vec4 custom_body : source_color = vec4(0.0);
uniform vec4 custom_weapon : source_color = vec4(0.0);
uniform bool alpha_test;
uniform bool has_normal_map = true;
uniform bool has_surface_map = true;
uniform bool infantry = false;
uniform bool recolor_enabled = true;
uniform bool architecture = false;
uniform bool cull_building_interior = false;
uniform bool building_surface = false;
uniform bool damage_fill = false;
uniform bool damaged = false;
uniform sampler2D damaged_map : filter_linear_mipmap_anisotropic;
uniform float ground_clip_y = -9999.0;
uniform float env_mult = 1.0;
varying float local_height;
uniform bool is_tread;
uniform vec2 track_phase = vec2(0.0);
uniform mat3 world_to_map;
uniform vec3 ambient_light;
uniform vec3 light_directions[3];
uniform vec3 light_colors[3];
uniform int muzzle_light_count;
uniform vec4 muzzle_positions_ranges[2];
uniform vec3 muzzle_colors[2];

varying vec3 shadowable_light;
// Map and orthographic preview share animated material parameters.
uniform vec3 stage_sun = vec3(0.0);
uniform vec3 stage_sun_rgb = vec3(0.0);
#include "res://shaders/stage_lighting.gdshaderinc"
uniform float stage_scale = 0.0;
varying vec3 sun_view;
uniform float occluded_light = 0.5;
void vertex() {
	local_height = VERTEX.y;
	if (is_tread) { UV.x += VERTEX.z < 0.0 ? track_phase.x : track_phase.y; }
	if (fracture_side != 0.0) {
		MODELVIEW_MATRIX[3].xy += fracture_offset(MODELVIEW_MATRIX[3].z, PROJECTION_MATRIX[1][1], VIEWPORT_SIZE.y);
	}
}

uniform bool power_offline = false;

void fragment() {
	vec2 uv = UV;
	// Retail Buildings shaders cull back faces. Interior metal otherwise covers
	// intact roofs and facades. Other users of this material remain two-sided.
	if (cull_building_interior && !FRONT_FACING) { discard; }
	if (local_height < ground_clip_y || (damage_fill && !damaged)) { discard; }
	// Preserve the authored sheet. Avoid amplifying subpixel detail on pitched roofs.
	float mip_bias = architecture ? 0.0 : -0.35;
	vec4 paint = texture(diffuse_map, uv, mip_bias);
	if (building_surface && damaged) {
		vec4 holes = texture(damaged_map, UV2);
		if (!damage_fill && holes.a < 0.38) { discard; }
		paint.rgb *= holes.rgb;
	}
	if (alpha_test && paint.a * COLOR.a < 96.0 / 255.0) { discard; }
	// Uprising Objects.fxh PS_H uses red for reflected light and blue for house paint.
	vec3 masks = has_surface_map ? texture(surface_map, uv, mip_bias).rgb : vec3(0.0);
	masks.b = infantry ? paint.a : (recolor_enabled ? masks.b : 0.0);
	vec3 team = house_color.rgb * 2.0;
	if (architecture) {
		// Keep the original blue-channel coverage and hue while retaining paint detail.
		team = mix(vec3(1.0), team, 0.86);
	}
	vec3 tint = mix(vec3(1.0), team, masks.b);
	vec4 dye = mix(custom_body, custom_weapon, UV2.x);
	paint.rgb = mix(paint.rgb, dye.rgb * dot(paint.rgb, vec3(0.299,0.587,0.114)) * 1.7, dye.a * (1.0-masks.b) * 0.78);
	vec3 base = pow(max(paint.rgb * tint, vec3(0.0)), vec3(2.2));
	vec3 bump = has_normal_map ? texture(normal_map, uv, mip_bias).xyz * 2.0 - 1.0 : vec3(0.0,0.0,1.0);
	bump.xy *= 1.5;
	vec3 n = normalize(mat3(TANGENT, BINORMAL, NORMAL) * bump);
	NORMAL = n;
	bool in_stage = stage_scale > 0.0 && PROJECTION_MATRIX[3][3] == 0.0;
	mat3 view_to_map = mat3(INV_VIEW_MATRIX);
	if (!in_stage) { view_to_map = world_to_map * view_to_map; }
	vec3 map_n = normalize(view_to_map * n);
	vec3 light_sum = (in_stage ? stage_ambient : ambient_light) * 0.1 * COLOR.rgb;
	for (int i = 1; i < 3; i++) {
		light_sum += light_colors[i] * max(dot(map_n, light_directions[i]), 0.0);
	}
	// The skinned hull and gun meshes share the muzzle bones' model space.
	for (int i = 0; i < muzzle_light_count; i++) {
		vec4 light = muzzle_positions_ranges[i];
		vec3 delta = (VIEW_MATRIX * MODEL_MATRIX * vec4(light.xyz, 1.0)).xyz - VERTEX;
		float distance_to_light = length(delta);
		float attenuation = clamp(1.0 - distance_to_light / (light.w * (in_stage ? stage_scale : 1.0)), 0.0, 1.0);
		float facing = max(dot(n, delta / max(0.0001, distance_to_light)), 0.0);
		light_sum += muzzle_colors[i] * (attenuation * attenuation * facing);
	}
	vec3 sun = in_stage ? stage_sun : light_directions[0];
	vec3 key_color = in_stage ? stage_sun_rgb : light_colors[0];
	vec3 axis = normalize(cross(sun, vec3(1.0, 0.0, 0.0)));
	vec3 ray = view_to_map * reflect(-VIEW, n);
	vec3 light_space = vec3(dot(ray, axis), dot(ray, cross(sun, axis)), dot(ray, sun));
	vec3 reflection = texture(environment_map, light_space).rgb * masks.r * key_color * env_mult;
	// Uprising Objects.fxh applies cloud transmittance only to the main diffuse light.
	float cloud = 1.0;
	if (in_stage) {
		vec3 cloud_pos = (INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz;
		cloud = stage_cloud_light(cloud_pos, TIME);
	}
	vec3 key = base * key_color * max(dot(map_n, sun), 0.0) * cloud + reflection;
	// Preserve skylight on self-shadowed roofs. Roll highlights off in linear space.
	// Retain a diffuse sky contribution on faces turned away from the key.
	if (architecture) {
		light_sum += vec3(0.055) * (1.0 - max(dot(map_n, sun), 0.0));
	}
	float visibility = architecture ? mix(occluded_light, 1.0, 0.34) : occluded_light;
	vec3 indirect = base * light_sum + key * visibility;
	vec3 full = base * light_sum + key;
	if (in_stage && OUTPUT_IS_SRGB) {
		indirect = stage_highlights(indirect, architecture);
		full = stage_highlights(full, architecture);
	} else if (architecture) {
		vec3 excess = max(full - 0.68, vec3(0.0));
		vec3 gain = (min(full, vec3(0.68)) + 0.32 * excess / (0.32 + excess)) / max(full, vec3(0.00001));
		full *= gain;
		indirect *= gain;
	}
	if (OUTPUT_IS_SRGB) {
		indirect = pow(max(indirect, vec3(0.0)), vec3(1.0 / 2.2));
		full = pow(max(full, vec3(0.0)), vec3(1.0 / 2.2));
	}
	sun_view = transpose(view_to_map) * sun;
	if (power_offline) {
		full *= 0.48;
		indirect *= 0.48;
	}
	shadowable_light = full - indirect;
	EMISSION = indirect;
	ALBEDO = vec3(1.0);
	if (stage_status != vec4(0.0)) {
		float rim = pow(1.0 - clamp(abs(dot(normalize(NORMAL), VIEW)), 0.0, 1.0), 2.0);
		EMISSION = status_color(EMISSION, FRAGCOORD.xy, rim);
	}
}

void light() {
	if (LIGHT_IS_DIRECTIONAL && dot(LIGHT, sun_view) > 0.995) {
		DIFFUSE_LIGHT += shadowable_light * ATTENUATION;
	} else if (!LIGHT_IS_DIRECTIONAL && muzzle_light_count == 0) {
		float incidence = max(dot(NORMAL, LIGHT), 0.0);
		DIFFUSE_LIGHT += texture(diffuse_map, UV).rgb * LIGHT_COLOR * ATTENUATION * incidence / PI;
	}
}
