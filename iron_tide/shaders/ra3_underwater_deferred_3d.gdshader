shader_type spatial;
render_mode unshaded, fog_disabled, cull_disabled, depth_draw_never, depth_test_disabled, shadows_disabled;

// 1:1 port of EA Red Alert 3: Uprising UnderwaterDeferred.fx + CommonUnderwater.fxh.
// Runs exclusively inside the refraction SubViewport (UNDERWATER_DEFERRED_LAYER) before Ocean.fx:
//   Pass 1 (Tint):     Multiply underwater scene pixels by Texture:FXDepthLut (128x128 RGBA, V=depth).
//   Pass 2 (Caustics): Add 66-deg diverging sun-projected chromatic caustics from Texture:FXCaustics
//                      weighted by FXDepthLut.a depth falloff and surface slope facing the sun.

uniform sampler2D scene_color : hint_screen_texture, repeat_disable, filter_nearest;
uniform sampler2D scene_depth : hint_depth_texture, repeat_disable, filter_nearest;
uniform sampler2D depth_lut : source_color, filter_linear, repeat_disable;
uniform sampler2D caustics_tex : filter_linear_mipmap, repeat_enable;

uniform float water_level = -1.0;
uniform vec3 sun_dir_world = vec3(-0.742, 0.517, -0.382);
uniform vec3 sun_color : source_color = vec3(1.0, 0.95, 0.86);
uniform float caustics_gain = 5.0;
uniform vec3 sage_origin = vec3(0.0, 0.0, 210.0);
uniform float sage_units_per_3d = 10.0;

void vertex() {
	POSITION = vec4(VERTEX.xy, 1.0, 1.0);
}

void fragment() {
	float d = texture(scene_depth, SCREEN_UV).r;
	if (d <= 0.0) {
		discard;
	}
	vec4 w = INV_VIEW_MATRIX * INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, mix(CLIP_SPACE_FAR, 1.0, d), 1.0);
	vec3 p = w.xyz / w.w;

	// EA UnderwaterDeferred.fx: clip(WaterLevel - worldPosition.z)
	if (p.y >= water_level) {
		discard;
	}

	// CommonUnderwater.fxh uses absolute altitude even where the mesh is at 195.
	vec3 wp_sage = sage_origin + vec3(p.x, -p.z, p.y) * sage_units_per_3d;
	float lut_v = clamp((201.0 - wp_sage.z) / 200.0, 0.0, 1.0);
	vec4 lut = textureLod(depth_lut, vec2(lut_v), 0.0);

	vec3 base = texture(scene_color, SCREEN_UV).rgb;
	vec3 tinted = base * lut.rgb;
	if (OUTPUT_IS_SRGB) {
		tinted = pow(max(tinted, vec3(0.0)), vec3(2.2));
	}

	vec3 l_world = normalize(sun_dir_world);
	// Reconstruct the visible surface normal. Orient it toward the camera on either backend.
	vec3 n = cross(dFdy(p), dFdx(p));
	n *= inversesqrt(max(dot(n, n), 1e-16));
	if (dot(n, INV_VIEW_MATRIX[3].xyz - p) < 0.0) {
		n = -n;
	}
	float main_light_falloff = max(0.0, dot(n, l_world));

	// EA CommonUnderwater.fxh: GetCausticsColor (isFullColor = true, UltraHigh chromatic dispersion)
	vec3 l_sage = vec3(l_world.x, -l_world.z, max(0.0001, l_world.y));
	vec2 caustic_uv = (wp_sage.xy - wp_sage.z * l_sage.xy / l_sage.z) * 0.004;

	// 66-degree diverging rotation matrix
	const float c66 = 0.40673664;
	const float s66 = 0.91354546;
	mat2 rot66 = mat2(vec2(c66, s66), vec2(-s66, c66));
	mat2 rot66_t = mat2(vec2(c66, -s66), vec2(s66, c66));

	vec2 uv_div = rot66_t * caustic_uv + vec2(TIME * 0.12, 0.0);
	vec2 uv_inv = rot66 * caustic_uv + vec2(TIME * 0.12, 0.0);

	vec2 distort = (texture(caustics_tex, uv_div).rg + texture(caustics_tex, uv_inv).rg - vec2(1.0)) * 0.3;

	vec3 c1 = vec3(
		texture(caustics_tex, uv_div + distort * 0.9).a,
		texture(caustics_tex, uv_div + distort).a,
		texture(caustics_tex, uv_div + distort * 1.1).a
	);
	vec3 c2 = vec3(
		texture(caustics_tex, -uv_inv - distort * 0.9).a,
		texture(caustics_tex, -uv_inv - distort).a,
		texture(caustics_tex, -uv_inv - distort * 1.1).a
	);
	vec3 caustic_samp = c1 * c2;
	caustic_samp *= caustic_samp;

	vec3 caustics = caustic_samp * lut.a * mix(sun_color, vec3(1.0), 0.75) * main_light_falloff * caustics_gain;

	vec3 combined = tinted + pow(max(caustics, vec3(0.0)), vec3(2.2));
	ALBEDO = OUTPUT_IS_SRGB ? pow(combined, vec3(0.45454545)) : combined;
	ALPHA = 1.0;
}
