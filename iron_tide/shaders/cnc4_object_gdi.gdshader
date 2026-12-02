shader_type spatial;
render_mode ambient_light_disabled, specular_disabled, cull_disabled;

// Faithful Godot port of EA C&C4 Tiberian Twilight CNC4_Object_GDI.fx + Objects.fxh:
// - DiffuseTexture (GammaToLinear sRGB -> linear)
// - NormalMap (BumpScale = 1.5, gated by has_normal_map for infantry meshes without NRM)
// - SpecMap.r: Sharp Blinn-Phong specular highlight (SpecularExponent = 50.0, SpecularColor = 1.0)
// - SpecMap.g: FactionEnvCube (GDI_ENV_cube.dds) reflection: (color * env.xyx + 0.1 * env) * specMap.g
// - FactionTintColor = (1.0, 0.956, 0.752)
// - SpecMap.b: EmissiveMask -> CalculateHouseColor scrolling HouseColor * GDI_Scroll.png energy strips
// - Directional self-shadowing via Godot DirectionalLight3D ATTENUATION

uniform sampler2D diffuse_map : filter_linear_mipmap_anisotropic;
uniform sampler2D normal_map : filter_linear_mipmap_anisotropic;
uniform sampler2D surface_map : filter_linear_mipmap_anisotropic;
uniform sampler2D scroll_map : filter_linear_mipmap, repeat_enable;
uniform samplerCube environment_map : filter_linear_mipmap;

uniform bool has_normal_map = true;
uniform bool has_surface_map = true;
uniform bool alpha_test = false;
uniform bool is_tread = false;
uniform float tread_offset = 0.0;
uniform float env_mult = 1.0;
uniform float bloom_intensity = 1.55;
uniform float flow_time = 0.0;

uniform vec4 house_color = vec4(0.94, 0.71, 0.16, 1.0);
uniform mat3 world_to_map;
uniform vec3 ambient_light = vec3(0.45, 0.47, 0.52);
uniform vec3 light_directions[3];
uniform vec3 light_colors[3];
uniform float occluded_light = 0.48;
uniform float ground_clip_y = -9999.0;

varying vec3 v_sun_view;
varying vec3 v_shadow_delta;
varying float v_world_y;

void vertex() {
	v_world_y = (MODEL_MATRIX * vec4(VERTEX, 1.0)).y;
}

void fragment() {
	if (v_world_y < ground_clip_y) {
		discard;
	}
	vec2 uv = UV + vec2(is_tread ? tread_offset : 0.0, 0.0);
	vec4 paint = texture(diffuse_map, uv);
	if (alpha_test && paint.a * COLOR.a < 96.0 / 255.0) {
		discard;
	}

	vec3 spec_mask = has_surface_map ? texture(surface_map, uv).rgb : vec3(0.25, 0.0, 0.0);
	float spec_strength = spec_mask.r;
	float env_strength = spec_mask.g;
	float emissive_mask = spec_mask.b;

	// Tangent-space normal (Objects.fxh: BumpScale = 1.5, guarded for meshes without NormalMap)
	vec3 n_view = normalize(NORMAL);
	if (has_normal_map) {
		vec3 bump = texture(normal_map, uv).xyz * 2.0 - 1.0;
		bump.xy *= 1.5;
		n_view = normalize(mat3(TANGENT, BINORMAL, NORMAL) * bump);
	}

	mat3 view_to_map = world_to_map * mat3(INV_VIEW_MATRIX);
	vec3 map_n = normalize(view_to_map * n_view);
	vec3 view_dir_map = normalize(view_to_map * normalize(VIEW));

	// Objects.fxh: GammaToLinear(baseTexture.xyz)
	vec3 base = pow(max(paint.rgb, vec3(0.0)), vec3(2.2));

	// Objects.fxh GDI: AmbientColor = (0.3, 0.3, 0.3) / 2.0 -> crisp dark crevices, zero gray washout
	vec3 indirect_light = ambient_light * 0.15;
	vec3 spec_indirect = vec3(0.0);
	for (int i = 1; i < 3; i++) {
		vec3 ld = normalize(light_directions[i]);
		float ndl_i = max(dot(map_n, ld), 0.0);
		indirect_light += light_colors[i] * ndl_i * 0.85;
		vec3 hi = normalize(ld + view_dir_map);
		spec_indirect += light_colors[i] * pow(max(dot(map_n, hi), 0.0), 50.0) * spec_strength * 0.65;
	}

	// Primary sun directional light + sharp Blinn-Phong specular (SpecularExponent = 50.0)
	vec3 sun_dir = normalize(light_directions[0]);
	vec3 sun_col = light_colors[0] * 1.15;
	float ndl_sun = max(dot(map_n, sun_dir), 0.0);
	vec3 half_sun = normalize(sun_dir + view_dir_map);
	float blinn_sun = pow(max(dot(map_n, half_sun), 0.0), 50.0);
	vec3 key_diffuse = base * sun_col * ndl_sun;
	vec3 key_spec = sun_col * blinn_sun * 1.85 * spec_strength;

	vec3 lit_indirect = base * indirect_light + spec_indirect;
	vec3 lit_key = key_diffuse + key_spec;

	vec3 full_color = lit_indirect + lit_key;
	vec3 shadow_color = lit_indirect + lit_key * occluded_light;

	// Objects.fxh line 1295: FactionEnvCube reflection strictly masked by SpecMap.g
	vec3 refl_map = reflect(-view_dir_map, map_n);
	vec3 env_col = pow(max(texture(environment_map, refl_map).rgb, vec3(0.0)), vec3(2.0));
	float emask = env_strength * clamp(env_mult, 0.5, 1.5);
	full_color += (full_color * env_col.xyx * emask) + (0.10 * env_col * emask);
	shadow_color += (shadow_color * env_col.xyx * emask) + (0.07 * env_col * emask);

	// Objects.fxh line 357 & 1308: FactionTintColor = float3(1.0, 0.956, 0.752)
	const vec3 FACTION_TINT = vec3(1.0, 0.956, 0.752);
	full_color *= FACTION_TINT;
	shadow_color *= FACTION_TINT;

	// Objects.fxh line 648-670: CalculateHouseColor (vivid scrolling faction strips without whiteout)
	vec2 scroll_uv = uv + vec2(0.0, -flow_time * 0.08);
	vec3 scroll_tex = pow(max(texture(scroll_map, scroll_uv).rgb, vec3(0.0)), vec3(1.4));
	vec3 hc_lin = pow(max(house_color.rgb, vec3(0.0)), vec3(2.2));
	vec3 house_glow = hc_lin * mix(vec3(0.55), scroll_tex * 1.35, 0.72) * bloom_intensity;
	full_color = mix(full_color, house_glow, emissive_mask);
	shadow_color = mix(shadow_color, house_glow, emissive_mask);

	// Objects.fxh: CorrectForFrameBufferGamma (direct linear -> sRGB, preserving full contrast)
	if (OUTPUT_IS_SRGB) {
		full_color = pow(max(full_color, vec3(0.0)), vec3(1.0 / 2.2));
		shadow_color = pow(max(shadow_color, vec3(0.0)), vec3(1.0 / 2.2));
	}

	v_sun_view = transpose(view_to_map) * sun_dir;
	v_shadow_delta = max(full_color - shadow_color, vec3(0.0));
	EMISSION = shadow_color;
	ALBEDO = vec3(1.0);
}

void light() {
	if (LIGHT_IS_DIRECTIONAL && dot(LIGHT, v_sun_view) > 0.99) {
		DIFFUSE_LIGHT += v_shadow_delta * ATTENUATION;
	}
}
