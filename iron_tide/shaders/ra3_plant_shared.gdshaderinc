// Uprising TreeSway.fx uses COLOR0.a as displacement weight, never opacity.
uniform sampler2D albedo_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
#include "res://shaders/stage_lighting.gdshaderinc"
uniform bool cut_back_faces = false;
uniform bool use_vertex_color = false;
uniform bool use_cloud = false;
uniform bool alpha_test = true;
uniform vec3 emissive;
#ifdef OBJECT_PLANT
uniform sampler2D normal_tex : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D spec_tex : filter_linear_mipmap_anisotropic, repeat_enable;
uniform samplerCube env_tex : filter_linear;
uniform float bump;
#endif
varying vec3 world_pos;
uniform vec3 sage_origin;
uniform float scale_3d;
uniform vec3 sway;
uniform vec3 ambient;
uniform vec3 dir0;
uniform vec3 dir1;
uniform vec3 dir2;
uniform vec3 rgb0;
uniform vec3 rgb1;
uniform vec3 rgb2;
varying vec3 fill;
varying vec3 key;
varying vec3 shadowable;
varying vec3 sun_view;

void vertex() {
	vec3 world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	// HLSL assigns sin(float2) to a scalar, retaining X, then adds it to all SAGE axes.
	float phase = fract(sage_origin.x + world.x / scale_3d) * sway.y + sway.z * TIME;
	float displacement = sin(phase) * sway.x * COLOR.a * scale_3d;
	VERTEX += transpose(mat3(MODEL_MATRIX)) * vec3(displacement, displacement, -displacement);
	vec3 n = normalize(MODEL_NORMAL_MATRIX * NORMAL);
	world_pos = world;
	sun_view = mat3(VIEW_MATRIX) * dir0;
	key = rgb0 * max(0.0, dot(n, dir0));
	fill = ambient + rgb2 * max(0.0, dot(n, dir2));
#ifndef OBJECT_PLANT
	fill += rgb1 * max(0.0, dot(n, dir1));
#endif
}

void fragment() {
	if (cut_back_faces && !FRONT_FACING) {
		discard;
	}
	vec4 texel = texture(albedo_tex, UV);
	if (use_vertex_color) {
		texel.a *= COLOR.a;
	}
	if (alpha_test && texel.a < 96.0 / 255.0) {
		discard;
	}
	#ifdef TRANSLUCENT_PLANT
	ALPHA = texel.a;
#endif
	vec3 base = OUTPUT_IS_SRGB ? pow(texel.rgb, vec3(2.2)) : texel.rgb;
	if (use_vertex_color) {
		base *= COLOR.rgb;
	}
	float cloud = use_cloud ? stage_cloud_light(world_pos, TIME) : 1.0;
	#ifdef OBJECT_PLANT
	vec3 normal_sample = texture(normal_tex, UV).rgb * 2.0 - 1.0;
	normal_sample.xy *= bump;
	vec3 n = normalize(mat3(TANGENT, BINORMAL, NORMAL) * normal_sample);
	NORMAL = n;
	vec3 world_n = mat3(INV_VIEW_MATRIX) * n;
	vec3 reflected = mat3(INV_VIEW_MATRIX) * reflect(-VIEW, n);
	vec3 env = texture(env_tex, vec3(reflected.x, -reflected.z, reflected.y)).rgb;
	vec3 indirect = base * (fill + rgb1 * max(0.0, dot(world_n, dir1)));
	vec3 full = indirect + rgb0 * (base * max(0.0, dot(world_n, dir0)) * cloud + env * texture(spec_tex, UV).r);
#else
	vec3 indirect = base * (fill + emissive);
	vec3 full = base * (fill + emissive + key * cloud);
#endif
	if (OUTPUT_IS_SRGB) {
		indirect = pow(indirect, vec3(1.0 / 2.2));
		full = pow(full, vec3(1.0 / 2.2));
	}
	ALBEDO = vec3(1.0);
	EMISSION = indirect;
	shadowable = full - indirect;
}

void light() {
	if (LIGHT_IS_DIRECTIONAL && dot(LIGHT, sun_view) > 0.9999) {
		DIFFUSE_LIGHT += shadowable * ATTENUATION;
	} else if (!LIGHT_IS_DIRECTIONAL) {
		DIFFUSE_LIGHT += texture(albedo_tex, UV).rgb * LIGHT_COLOR * ATTENUATION * max(0.0, dot(NORMAL, LIGHT)) / PI;
	}
}
