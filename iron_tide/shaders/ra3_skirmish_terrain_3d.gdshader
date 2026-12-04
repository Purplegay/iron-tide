shader_type spatial;
render_mode ambient_light_disabled, specular_disabled, cull_back;

#include "res://shaders/ra3_ground_layers.gdshaderinc"
uniform bool clip_mirror_seabed = false;
uniform float water_level = -1.0;
uniform vec3 ambient;
uniform vec3 dir0;
uniform vec3 dir1;
uniform vec3 dir2;
uniform vec3 rgb0;
uniform vec3 rgb1;
uniform vec3 rgb2;
varying vec3 world_pos;
varying vec3 fill;
varying vec3 sun_tangent;
varying vec3 half_tangent;
varying vec3 sun_view;
varying vec3 shadowable;
varying vec3 point_base;

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec3 n = normalize(MODEL_NORMAL_MATRIX * NORMAL);
	// Terrain.fx VS_Default transforms into (-binormal, -tangent, normal), SAGE Y = -Godot Z.
	mat3 frame = mat3(cross(n, vec3(0.0,0.0,1.0)), cross(n, vec3(1.0,0.0,0.0)), n);
	vec3 eye = normalize(INV_VIEW_MATRIX[3].xyz - world_pos);
	sun_tangent = transpose(frame) * dir0;
	half_tangent = normalize(transpose(frame) * (dir0 + eye));
	sun_view = mat3(VIEW_MATRIX) * dir0;
	fill = ambient + rgb1 * max(0.0, dot(n, dir1)) + rgb2 * max(0.0, dot(n, dir2));
}

void fragment() {
	if (clip_mirror_seabed && (CAMERA_VISIBLE_LAYERS & 131072u) != 0u && world_pos.y < water_level) {
		discard;
	}
	vec4 tile;
	vec3 encoded;
	float ao, slope;
	ground_layers(UV, world_pos, false, tile, encoded, ao, slope);
	vec3 n = encoded * 2.0 - 1.0;
	n.xy *= normal_strength;
	n = normalize(n);
	float incidence = max(0.0, dot(n, sun_tangent));
	float highlight = incidence > 0.0 ? pow(max(0.0, dot(n, half_tangent)), 40.0) : 0.0;
	vec3 macro = texture(macro_tex, macro_basis.xy + world_pos.xz * macro_basis.z).rgb;
	vec3 cloud = texture(cloud_tex, retail_cloud_uv(world_pos, TIME)).rgb;
	vec3 base = tile.rgb;
	if (OUTPUT_IS_SRGB) {
		base = pow(base, vec3(2.2));
		macro = pow(macro, vec3(2.2));
		cloud = pow(cloud, vec3(2.2));
	}
	vec3 indirect = base * fill * macro;
	vec3 full = indirect + rgb0 * cloud * macro * (base * incidence + vec3(2.0 * highlight * tile.a));
	if (OUTPUT_IS_SRGB) {
		indirect = pow(indirect, vec3(1.0 / 2.2));
		full = pow(full, vec3(1.0 / 2.2));
	}
	ALBEDO = vec3(1.0);
	EMISSION = indirect;
	shadowable = full - indirect;
	point_base = tile.rgb * macro;
}

void light() {
	if (LIGHT_IS_DIRECTIONAL && dot(LIGHT, sun_view) > 0.9999) {
		DIFFUSE_LIGHT += shadowable * ATTENUATION;
	} else if (!LIGHT_IS_DIRECTIONAL) {
		DIFFUSE_LIGHT += point_base * LIGHT_COLOR * ATTENUATION * max(0.0, dot(NORMAL, LIGHT)) / PI;
	}
}
