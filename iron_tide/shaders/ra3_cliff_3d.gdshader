shader_type spatial;
render_mode ambient_light_disabled, specular_disabled, cull_back;
#include "res://shaders/ra3_cloud_uv.gdshaderinc"

uniform sampler2D cliff_color : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D cliff_normal : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D cliff_spec : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D macro_tex : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D cloud_tex : source_color, filter_linear_mipmap, repeat_enable;
uniform vec3 macro_basis;
uniform float normal_strength;
uniform vec3 ambient;
uniform vec3 dir0;
uniform vec3 dir1;
uniform vec3 dir2;
uniform vec3 rgb0;
uniform vec3 rgb1;
uniform vec3 rgb2;
varying vec3 world_pos;
varying vec3 fill;
varying vec3 half_eye;
varying vec3 sun_view;
varying vec3 shadowable;
varying vec3 point_base;

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec3 n = normalize(MODEL_NORMAL_MATRIX * NORMAL);
	half_eye = normalize(dir0 + normalize(INV_VIEW_MATRIX[3].xyz - world_pos));
	sun_view = mat3(VIEW_MATRIX) * dir0;
	fill = (ambient + rgb1 * max(0.0, dot(n, dir1)) + rgb2 * max(0.0, dot(n, dir2))) * COLOR.rgb;
}

void fragment() {
	vec4 rock = texture(cliff_color, UV);
	// Feathered caps overlap the height field. Only the solid core casts a shadow.
	float coverage_cutoff = IN_SHADOW_PASS ? 0.98 : 96.0 / 255.0;
	if (rock.a * COLOR.a < coverage_cutoff) {
		discard;
	}
	vec3 detail = texture(cliff_normal, UV).rgb * 2.0 - 1.0;
	detail.xy *= normal_strength;
	NORMAL = normalize(mat3(TANGENT, BINORMAL, NORMAL) * detail);
	vec3 n = mat3(INV_VIEW_MATRIX) * NORMAL;
	float incidence = max(0.0, dot(n, dir0));
	float highlight = incidence > 0.0 ? pow(max(0.0, dot(n, half_eye)), 50.0) : 0.0;
	float mask = texture(cliff_spec, UV).r;
	vec3 macro = texture(macro_tex, macro_basis.xy + world_pos.xz * macro_basis.z).rgb;
	vec3 cloud = texture(cloud_tex, retail_cloud_uv(world_pos, TIME)).rgb;
	vec3 base = rock.rgb;
	if (OUTPUT_IS_SRGB) {
		base = pow(base, vec3(2.2));
		macro = pow(macro, vec3(2.2));
		cloud = pow(cloud, vec3(2.2));
	}
	vec3 indirect = base * fill * macro;
	vec3 full = indirect + rgb0 * cloud * macro * (base * incidence + vec3(highlight * mask));
	if (OUTPUT_IS_SRGB) {
		indirect = pow(indirect, vec3(1.0 / 2.2));
		full = pow(full, vec3(1.0 / 2.2));
	}
	ALBEDO = vec3(1.0);
	EMISSION = indirect;
	shadowable = full - indirect;
	point_base = rock.rgb * macro;
}

void light() {
	if (LIGHT_IS_DIRECTIONAL && dot(LIGHT, sun_view) > 0.9999) {
		DIFFUSE_LIGHT += shadowable * ATTENUATION;
	} else if (!LIGHT_IS_DIRECTIONAL) {
		DIFFUSE_LIGHT += point_base * LIGHT_COLOR * ATTENUATION * max(0.0, dot(NORMAL, LIGHT)) / PI;
	}
}
