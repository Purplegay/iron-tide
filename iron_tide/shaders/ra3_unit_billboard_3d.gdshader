shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_disabled, unshaded;
#define PASSIVE_STAGE_MESH
#include "res://shaders/stage_status.gdshaderinc"

// 3D world-space camera-aligned billboard shader for 2D RA2/YR pixel buildings & units inside Ra3World3DStage.
// Uses full camera-facing orientation anchored at ground base so 2D RA2 buildings/tanks keep 100% of their
// classic isometric building aspect ratio (ZERO vertical pitch squashing!) while standing natively inside
// the shared 3D depth buffer of the perspective RA3 world.
uniform sampler2D sprite_tex : source_color, filter_nearest, repeat_disable;
uniform vec4 region_uv = vec4(0.0, 0.0, 1.0, 1.0); // (u0, v0, du, dv)
uniform vec4 tint_color : source_color = vec4(1.0, 1.0, 1.0, 1.0);
uniform vec4 house_color = vec4(0.3411764706, 0.6588235294, 1.0, 1.0); // sRGB target house color
uniform bool apply_house_remap = false;
uniform float hit_flash = 0.0;
uniform float dim_factor = 1.0;
uniform float alpha_scale = 1.0;
// Base-to-center offsets along camera-right/up in quad size units (derived from RA2Art foot anchor).
uniform float anchor_x = 0.0;
uniform float anchor_y = 0.34;
// Forward depth-clearance toward camera in world units; negative falls back to legacy sy * 0.28.
uniform float dock_push = 0.0;
uniform float forward_bias = -1.0;
// Slight push toward camera (e.g. for tank turret layer above hull) in world units
uniform float cam_z_bias = 0.0;

vec3 linear_to_srgb_approx(vec3 c) {
	return pow(max(c, vec3(0.0)), vec3(1.0 / 2.2));
}

vec3 srgb_to_linear_approx(vec3 c) {
	return pow(max(c, vec3(0.0)), vec3(2.2));
}

void vertex() {
	vec3 cam_right = normalize(INV_VIEW_MATRIX[0].xyz);
	vec3 cam_up = normalize(INV_VIEW_MATRIX[1].xyz);
	vec3 cam_back = normalize(INV_VIEW_MATRIX[2].xyz);
	float sx = length(MODEL_MATRIX[0].xyz);
	float sy = length(MODEL_MATRIX[1].xyz);
	float sz = length(MODEL_MATRIX[2].xyz);
	// Shift slightly toward camera so a camera-aligned billboard tilted at 38-52 deg never sinks its
	// lower visible pixels beneath sloped 3D terrain Z-buffer, without magnifying transparent canvas padding.
	float forward_clear = (forward_bias >= 0.0 ? forward_bias : sy * 0.28) + cam_z_bias;
	vec3 world_origin = MODEL_MATRIX[3].xyz + cam_right * (sx * anchor_x) + cam_up * (sy * anchor_y) + cam_back * forward_clear;
	mat4 bb = mat4(
		vec4(cam_right * sx, 0.0),
		vec4(cam_up * sy, 0.0),
		vec4(cam_back * sz, 0.0),
		vec4(world_origin, 1.0)
	);
	MODELVIEW_MATRIX = VIEW_MATRIX * bb;
	// Scale view-space coordinates together so perspective division preserves screen XY.
	if (dock_push > 0.0) {
		float ratio = max(0.01, 1.0 - dock_push / max(0.001, -MODELVIEW_MATRIX[3].z));
		MODELVIEW_MATRIX[0].xyz *= ratio;
		MODELVIEW_MATRIX[1].xyz *= ratio;
		MODELVIEW_MATRIX[3].xyz *= ratio;
	}
	if (fracture_side != 0.0) {
		MODELVIEW_MATRIX[3].xy += fracture_offset(MODELVIEW_MATRIX[3].z, PROJECTION_MATRIX[1][1], VIEWPORT_SIZE.y);
	}
}

void fragment() {
	vec2 uv = region_uv.xy + UV * region_uv.zw;
	vec4 c = texture(sprite_tex, uv);
	if (c.a < 0.25) {
		discard;
	}
	if (alpha_scale < 0.99) {
		ivec2 p = ivec2(mod(FRAGCOORD.xy, 4.0));
		int idx = p.y * 4 + p.x;
		float bayer = 0.0;
		if (idx == 0) bayer = 0.0625;
		else if (idx == 1) bayer = 0.5625;
		else if (idx == 2) bayer = 0.1875;
		else if (idx == 3) bayer = 0.6875;
		else if (idx == 4) bayer = 0.8125;
		else if (idx == 5) bayer = 0.3125;
		else if (idx == 6) bayer = 0.9375;
		else if (idx == 7) bayer = 0.4375;
		else if (idx == 8) bayer = 0.25;
		else if (idx == 9) bayer = 0.75;
		else if (idx == 10) bayer = 0.125;
		else if (idx == 11) bayer = 0.625;
		else if (idx == 12) bayer = 1.0;
		else if (idx == 13) bayer = 0.5;
		else if (idx == 14) bayer = 0.875;
		else bayer = 0.375;
		if (alpha_scale < bayer) {
			discard;
		}
	}
	vec3 rgb = c.rgb;
	if (apply_house_remap) {
		// 1:1 match with shaders/house_remap.gdshader: match baked Allied Blue (#57a8ff) in sRGB space.
		// In gl_compatibility (OUTPUT_IS_SRGB), source_color textures are sampled directly in sRGB.
		vec3 srgb = OUTPUT_IS_SRGB ? rgb : linear_to_srgb_approx(rgb);
		vec3 base_col = vec3(0.3411764706, 0.6588235294, 1.0);
		float bb = dot(base_col, base_col);
		vec3 bn = base_col * inversesqrt(bb);
		float slen = length(srgb);
		if (slen > 0.10) {
			float sim = dot(srgb / slen, bn);
			if (sim >= 0.992) {
				float lv = dot(srgb, base_col) / bb;
				rgb = OUTPUT_IS_SRGB ? (house_color.rgb * lv) : srgb_to_linear_approx(house_color.rgb * lv);
			}
		}
	}
	rgb *= tint_color.rgb * dim_factor;
	rgb = mix(rgb, vec3(1.0, 0.85, 0.65), clamp(hit_flash, 0.0, 1.0) * 0.55);
	ALBEDO = rgb;
	if (stage_status != vec4(0.0)) {
		float rim = 0.0;
		if ((int(stage_status.w) & 2) != 0) {
			vec2 d = 2.0 / vec2(textureSize(sprite_tex, 0));
			rim = 1.0 - min(min(texture(sprite_tex, uv + vec2(d.x, 0.0)).a, texture(sprite_tex, uv - vec2(d.x, 0.0)).a),
				min(texture(sprite_tex, uv + vec2(0.0, d.y)).a, texture(sprite_tex, uv - vec2(0.0, d.y)).a));
		}
		ALBEDO = status_color(ALBEDO, FRAGCOORD.xy, rim);
	}
}
