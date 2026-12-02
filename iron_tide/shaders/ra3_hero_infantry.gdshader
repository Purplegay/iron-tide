shader_type spatial;
render_mode ambient_light_disabled, specular_disabled, cull_disabled;

// Grounded 3D Hero Infantry PBR Shader with crisp key-vs-shadow contrast,
// controlled metallic specular lobes, real directional self-shadowing & ACES tonemapping.
// - diffuse_map (1024px): RGB albedo, Alpha = RA3 house-color paint mask
// - normal_map (1024px): tangent-space bump/normal detail
// - spm_map (1024px): R = metallic/spec mask, G = gloss/clearcoat sharpness, B = emissive mask
uniform sampler2D diffuse_map : filter_linear_mipmap_anisotropic;
uniform sampler2D normal_map : hint_normal, filter_linear_mipmap_anisotropic;
uniform sampler2D spm_map : filter_linear_mipmap_anisotropic;
uniform bool has_normal_map = false;
uniform bool has_spm_map = false;
uniform float normal_strength = 1.0;
uniform float emissive_boost = 2.0;
uniform vec4 emissive_tint : source_color = vec4(1.0, 1.0, 1.0, 1.0);
uniform samplerCube environment_map : filter_linear;
uniform vec4 house_color : source_color = vec4(0.85, 0.22, 0.22, 1.0);
uniform float team_blend = 0.88;
uniform mat3 world_to_map;
uniform vec3 ambient_light;
uniform vec3 light_directions[3];
uniform vec3 light_colors[3];
uniform float occluded_light = 0.22;
uniform float rim_boost = 0.14;
uniform vec3 rim_color = vec3(0.88, 0.80, 0.72);
uniform float skin_sss = 0.0;

varying vec3 shadowable_light;
varying vec3 sun_view;
varying float v_height;

vec3 aces_tonemap(vec3 x) {
	const float a = 2.51;
	const float b = 0.03;
	const float c = 2.43;
	const float d = 0.59;
	const float e = 0.14;
	return clamp((x * (a * x + b)) / (x * (c * x + d) + e), vec3(0.0), vec3(1.0));
}

void vertex() {
	v_height = VERTEX.y;
}

void fragment() {
	vec4 paint = texture(diffuse_map, UV);
	float team_mask = clamp(paint.a, 0.0, 1.0);
	float lum = dot(paint.rgb, vec3(0.299, 0.587, 0.114));
	// Deep, saturated team tinting that preserves fold contrast & never washes out to pastel
	vec3 house_tinted = house_color.rgb * (0.10 + lum * 0.92);
	vec3 albedo_srgb = mix(paint.rgb, house_tinted, team_mask * team_blend);
	vec3 base = pow(max(albedo_srgb, vec3(0.0)), vec3(2.2));

	// Tangent-space normal mapping (clamped to keep crisp form shading)
	vec3 n = normalize(NORMAL);
	if (has_normal_map) {
		vec3 tn = texture(normal_map, UV).xyz * 2.0 - 1.0;
		tn.xy *= normal_strength * 0.85;
		vec3 t = normalize(TANGENT);
		vec3 b = normalize(BINORMAL);
		n = normalize(t * tn.x + b * tn.y + n * max(0.15, tn.z));
	}

	float spec_mask = mix(0.28, 0.04, team_mask);
	float gloss = mix(0.40, 0.12, team_mask);
	float emissive_mask = 0.0;
	if (has_spm_map) {
		vec3 spm = texture(spm_map, UV).rgb;
		spec_mask = spm.r;
		gloss = spm.g;
		emissive_mask = spm.b;
	}

	// Separate true metallic surfaces from matte cloth/skin/polymer so matte surfaces NEVER glare!
	float metallic = smoothstep(0.45, 0.92, spec_mask);
	float diffuse_albedo_scale = mix(1.0, 0.62, metallic * 0.75);
	// Organic human skin mask (only active when skin_sss > 0, targeting dedicated SPM R range 0.27..0.39)
	float skin_w = skin_sss * smoothstep(0.22, 0.28, spec_mask) * (1.0 - smoothstep(0.39, 0.44, spec_mask)) * (1.0 - team_mask);

	mat3 view_to_map = world_to_map * mat3(INV_VIEW_MATRIX);
	vec3 map_n = normalize(view_to_map * n);
	vec3 view_dir = normalize(VIEW);
	float ndv = max(dot(n, view_dir), 0.0);

	// 1. Directional Sun Key Light (crisp terminator on armor; soft wrap + warm SSS blood-band on human skin!)
	vec3 sun = normalize(light_directions[0]);
	float ndl_raw = dot(map_n, sun);
	float ndl = max(ndl_raw, 0.0);
	float ndl_wrap = clamp((ndl_raw + 0.34) / 1.34, 0.0, 1.0);
	float key_term = mix(pow(ndl, 0.92), pow(ndl_wrap, 0.86), skin_w);
	vec3 sun_col = light_colors[0] * 0.88;
	// Pre-integrated subsurface scattering warm red-terracotta band right across the shadow terminator
	float sss_band = exp(-pow((ndl_raw - 0.04) * 3.2, 2.0)) * skin_w;
	vec3 sss_glow = base * vec3(0.76, 0.22, 0.08) * sun_col * sss_band * 0.48;

	// 2. Grounded Cool Shadow Hemisphere on Armor vs Warm Sun-Kissed Shadow Hemisphere on Skin
	float sky_factor = clamp(map_n.y * 0.5 + 0.5, 0.0, 1.0);
	vec3 hemi_armor = mix(vec3(0.055, 0.062, 0.088), vec3(0.20, 0.23, 0.30), sky_factor);
	vec3 hemi_skin = mix(vec3(0.11, 0.058, 0.042), vec3(0.22, 0.16, 0.13), sky_factor);
	vec3 hemi_shadow = mix(hemi_armor, hemi_skin, skin_w);
	vec3 fill_sum = vec3(0.0);
	for (int i = 1; i < 3; i++) {
		fill_sum += light_colors[i] * max(dot(map_n, normalize(light_directions[i])), 0.0) * mix(0.16, 0.18, skin_w);
	}
	// Subtle vertical height AO: feet & lower legs sit grounded, shoulders/head catch cleaner sky light
	float height_ao = mix(0.76, 1.06, clamp(v_height / 20.0, 0.0, 1.0));
	vec3 shadow_base = base * diffuse_albedo_scale * (hemi_shadow + ambient_light * 0.07 + fill_sum) * height_ao;

	// 3. Tight, Focused Specular Highlight (metal/cloth) + Soft Sun-Beach Skin Sheen (dual-lobe organic sweat gloss)
	vec3 map_v = normalize(view_to_map * view_dir);
	vec3 half_v = normalize(sun + map_v);
	float ndh = max(dot(map_n, half_v), 0.0);
	float shininess = mix(32.0, 220.0, gloss * gloss);
	float lit_gate = smoothstep(0.02, 0.26, ndl);
	float spec_strength = mix(0.04, 0.62, metallic) * (0.25 + 0.75 * gloss);
	float spec_lobe = pow(ndh, shininess) * spec_strength * lit_gate;
	vec3 spec_tint = mix(vec3(0.95, 0.97, 1.0), base * 1.45 + vec3(0.14), metallic * 0.82);
	vec3 skin_sheen = vec3(0.98, 0.84, 0.72) * (pow(ndh, 22.0) * 0.085 + pow(ndh, 64.0) * 0.055) * smoothstep(-0.04, 0.34, ndl_raw) * skin_w;
	vec3 spec_key = (spec_tint * spec_lobe * (1.0 - skin_w) + skin_sheen) * sun_col;

	// 4. Restrained Fresnel IBL Reflection (disabled on skin so skin never looks metallic/plastic!)
	vec3 axis = normalize(cross(sun, vec3(1.0, 0.0, 0.0)));
	vec3 ray = view_to_map * reflect(-view_dir, n);
	vec3 light_space = vec3(dot(ray, axis), dot(ray, cross(sun, axis)), dot(ray, sun));
	float fresnel_metal = 0.12 + 0.88 * pow(1.0 - ndv, 3.6);
	vec3 env_sample = texture(environment_map, light_space).rgb;
	vec3 env_refl = env_sample * spec_tint * metallic * (0.04 + 0.11 * gloss) * fresnel_metal * (0.22 + 0.78 * lit_gate) * (1.0 - skin_w);

	// 5. Crisp Silhouette Rim Light (soft warm skin grazing rim on skin, crisp edge on armor)
	float fresnel_rim = pow(1.0 - ndv, mix(3.8, 3.0, skin_w)) * smoothstep(-0.2, 0.7, map_n.y);
	vec3 rim_tint = mix(rim_color, vec3(1.0, 0.72, 0.52), skin_w * 0.75);
	vec3 rim = rim_tint * fresnel_rim * (rim_boost * mix(0.65, 0.55, skin_w) + metallic * 0.08);

	// 6. Self-Luminous Accents (goggles, neon rails, furnace core, C4 readout)
	vec3 glow = base * pow(max(emissive_tint.rgb, vec3(0.0)), vec3(2.2)) * emissive_mask * emissive_boost;

	// Combine shadowed (occluded) vs full direct sunlight contributions, then ACES tonemap
	vec3 direct_lit = base * diffuse_albedo_scale * sun_col * key_term * height_ao + sss_glow + spec_key + env_refl * 0.65;
	float eff_occluded = mix(occluded_light, 0.34, skin_w);
	vec3 indirect_lin = shadow_base + direct_lit * eff_occluded + env_refl * 0.35 + rim + glow;
	vec3 full_lin = shadow_base + direct_lit + env_refl * 0.35 + rim + glow;

	vec3 indirect_tm = aces_tonemap(indirect_lin * 1.12);
	vec3 full_tm = aces_tonemap(full_lin * 1.12);

	if (OUTPUT_IS_SRGB) {
		indirect_tm = pow(max(indirect_tm, vec3(0.0)), vec3(1.0 / 2.2));
		full_tm = pow(max(full_tm, vec3(0.0)), vec3(1.0 / 2.2));
	}
	sun_view = transpose(view_to_map) * sun;
	shadowable_light = full_tm - indirect_tm;
	EMISSION = indirect_tm;
	ALBEDO = vec3(1.0);
}

void light() {
	if (LIGHT_IS_DIRECTIONAL && dot(LIGHT, sun_view) > 0.995) {
		DIFFUSE_LIGHT += shadowable_light * ATTENUATION;
	}
}
