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
uniform float caustics_gain = 1.85;
uniform float sage_units_per_3d = 10.0;

void vertex() {
	POSITION = vec4(VERTEX.xy, 1.0, 1.0);
}

void fragment() {
	float d = texture(scene_depth, SCREEN_UV).r;
	if (d >= 0.9999) {
		discard;
	}
	vec4 w = INV_VIEW_MATRIX * INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, mix(CLIP_SPACE_FAR, 1.0, d), 1.0);
	vec3 p = w.xyz / w.w;

	// EA UnderwaterDeferred.fx: clip(WaterLevel - worldPosition.z)
	if (p.y >= water_level) {
		discard;
	}

	float depth_sage = (water_level - p.y) * sage_units_per_3d;
	// EA CommonUnderwater.fxh: depthLutTexCoord = (1 - worldPosition.z + WaterLevel) / WaterLevel (WaterLevel = 200)
	// FXDepthLut is a 128x128 RGBA texture whose depth gradient runs along V (vertical axis).
	float lut_v = clamp((1.0 + depth_sage) / 200.0, 0.004, 0.996);
	vec4 lut = texture(depth_lut, vec2(0.5, lut_v));

	vec3 base = texture(scene_color, SCREEN_UV).rgb;
	vec3 tinted = base * lut.rgb;

	vec3 l_world = normalize(sun_dir_world);
	// Avoid half-res depth-buffer dFdx/dFdy quantization bands; use sun elevation + lit seabed luminance
	// (which already carries full terrain/prop normal lighting & shadows from the opaque pass).
	float seabed_lit = smoothstep(0.03, 0.35, dot(base, vec3(0.299, 0.587, 0.114)));
	float main_light_falloff = clamp(l_world.y, 0.25, 1.0) * mix(0.35, 1.0, seabed_lit);

	// EA CommonUnderwater.fxh: GetCausticsColor (isFullColor = true, UltraHigh chromatic dispersion)
	// Convert Godot Y-up (x, y, z) to SAGE Z-up (x*10, -z*10, 200 - depth_sage)
	vec3 wp_sage = vec3(p.x * sage_units_per_3d, -p.z * sage_units_per_3d, 200.0 - depth_sage);
	vec3 l_sage = vec3(l_world.x, -l_world.z, max(0.25, l_world.y));
	vec2 caustic_uv = (wp_sage.xy - wp_sage.z * l_sage.xy / l_sage.z) * 0.004;

	// 66-degree diverging rotation matrix
	const float c66 = 0.40673664;
	const float s66 = 0.91354546;
	mat2 rot66 = mat2(vec2(c66, s66), vec2(-s66, c66));
	mat2 rot66_t = mat2(vec2(c66, -s66), vec2(s66, c66));

	vec2 uv_div = rot66 * caustic_uv + vec2(TIME * 0.12, 0.0);
	vec2 uv_inv = rot66_t * caustic_uv + vec2(TIME * 0.12, 0.0);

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

	ALBEDO = tinted + caustics;
	ALPHA = 1.0;
}
