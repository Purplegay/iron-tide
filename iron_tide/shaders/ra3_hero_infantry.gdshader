shader_type spatial;
render_mode ambient_light_disabled, specular_disabled, cull_disabled;
#define PASSIVE_STAGE_MESH
#include "res://shaders/stage_status.gdshaderinc"

// Grounded 3D Hero Infantry PBR Shader with crisp key-vs-shadow contrast,
// controlled metallic specular lobes, real directional self-shadowing & ACES tonemapping.
// - diffuse_map (1024px): RGB albedo, Alpha = RA3 house-color paint mask
// - normal_map (1024px): tangent-space bump/normal detail
// - spm_map (1024px): R = metallic/spec mask, G = gloss/clearcoat sharpness, B = emissive mask
uniform sampler2D diffuse_map : filter_linear_mipmap_anisotropic;
uniform sampler2D normal_map : hint_normal, filter_linear_mipmap_anisotropic;
uniform sampler2D spm_map : filter_linear_mipmap_anisotropic;
uniform bool has_normal_map = false;
uniform sampler2D gear_surface : filter_linear_mipmap_anisotropic, repeat_enable;
uniform bool has_gear_surface = false;
uniform bool has_spm_map = false;
uniform float normal_strength = 1.0;
uniform float emissive_boost = 2.0;
uniform vec4 emissive_tint : source_color = vec4(1.0, 1.0, 1.0, 1.0);
uniform samplerCube environment_map : filter_linear;
uniform vec4 house_color : source_color = vec4(0.85, 0.22, 0.22, 1.0);
uniform float team_blend = 0.88;
uniform mat3 world_to_map;
uniform vec3 ambient_light;
#include "res://shaders/stage_lighting.gdshaderinc"
uniform vec3 stage_sun;
uniform vec3 stage_sun_rgb;
uniform float stage_scale = 0.0;
uniform vec3 light_directions[3];
uniform vec3 light_colors[3];
uniform float occluded_light = 0.22;
uniform float rim_boost = 0.14;
uniform vec3 rim_color = vec3(0.88, 0.80, 0.72);
uniform float skin_sss = 0.0;

varying vec3 shadowable_light;
varying vec3 sun_view;
varying float v_height;
uniform int patch_id = 0;
uniform vec3 patch_center;
uniform vec3 patch_size = vec3(1.0);
varying vec3 patch_pos;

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
	patch_pos = (VERTEX - patch_center) / patch_size;
	if (fracture_side != 0.0) {
		MODELVIEW_MATRIX[3].xy += fracture_offset(MODELVIEW_MATRIX[3].z, PROJECTION_MATRIX[1][1], VIEWPORT_SIZE.y);
	}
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

	bool in_stage = stage_scale > 0.0 && PROJECTION_MATRIX[3][3] == 0.0;
	mat3 view_to_map = mat3(INV_VIEW_MATRIX);
	float cloud = 1.0;
	if (in_stage) {
		cloud = stage_cloud_light((INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz, TIME);
	} else {
		view_to_map = world_to_map * view_to_map;
	}
	if (in_stage && has_gear_surface) {
		vec4 gear = texture(gear_surface, UV * 1.5);
		float hard = smoothstep(0.28, 0.62, spec_mask) * (1.0 - skin_w);
		vec2 relief = gear.rg * 2.0 - 1.0;
		n = normalize(n + (TANGENT * relief.x + BINORMAL * relief.y) * hard * 0.72);
		gloss = clamp(gloss + hard * (0.66 - gear.a), 0.0, 1.0);
		base *= mix(1.0, 0.56 + 0.88 * gear.b, hard);
		if (patch_id > 0) {
			// Local equipment markings stay attached to the original animated gear.
			float y = patch_pos.y;
			float z = abs(patch_pos.z);
			float stripe = abs(y - 0.16);
			if (patch_id == 1) stripe = abs(y - 0.62 * z + 0.12);
			if (patch_id == 2) stripe = abs(abs(y) - 0.18);
			if (patch_id == 3) stripe = abs(abs(y) + z - 0.32);
			if (patch_id == 4) stripe = abs(y + 0.4 * z - 0.13);
			float aa = clamp(fwidth(stripe), 0.012, 0.09);
			float ink = 1.0 - smoothstep(0.036, 0.036 + aa, stripe);
			vec3 tint = patch_id == 2 || patch_id == 4 ? vec3(0.90, 0.38, 0.035) : vec3(0.55, 0.82, 0.94);
			base = mix(base, tint, ink * 0.74 * (1.0 - emissive_mask));
		}
	}
	vec3 map_n = normalize(view_to_map * n);
	vec3 view_dir = normalize(VIEW);
	float ndv = max(dot(n, view_dir), 0.0);

	// 1. Directional Sun Key Light (crisp terminator on armor; soft wrap + warm SSS blood-band on human skin!)
	vec3 sun = in_stage ? stage_sun : normalize(light_directions[0]);
	float ndl_raw = dot(map_n, sun);
	float ndl = max(ndl_raw, 0.0);
	float ndl_wrap = clamp((ndl_raw + 0.34) / 1.34, 0.0, 1.0);
	float key_term = mix(pow(ndl, 0.92), pow(ndl_wrap, 0.86), skin_w);
	vec3 sun_col = in_stage ? stage_sun_rgb : light_colors[0] * 0.88;
	// Pre-integrated subsurface scattering warm red-terracotta band right across the shadow terminator
	float sss_band = exp(-pow((ndl_raw - 0.04) * 3.2, 2.0)) * skin_w;
	vec3 sss_glow = base * vec3(0.76, 0.22, 0.08) * sun_col * sss_band * 0.48;

	// 2. Grounded Cool Shadow Hemisphere on Armor vs Warm Sun-Kissed Shadow Hemisphere on Skin
	float sky_factor = clamp(map_n.y * 0.5 + 0.5, 0.0, 1.0);
	vec3 hemi_armor = mix(vec3(0.055, 0.062, 0.088), vec3(0.20, 0.23, 0.30), sky_factor);
	vec3 hemi_skin = mix(vec3(0.11, 0.058, 0.042), vec3(0.22, 0.16, 0.13), sky_factor);
	vec3 hemi_shadow = mix(hemi_armor, hemi_skin, skin_w);
	if (in_stage) {
		hemi_shadow = mix(hemi_shadow, stage_ambient, mix(0.35, 0.20, skin_w));
		sss_glow *= cloud * 0.72;
	}
	vec3 fill_sum = vec3(0.0);
	for (int i = 1; i < 3; i++) {
		fill_sum += light_colors[i] * max(dot(map_n, normalize(light_directions[i])), 0.0) * mix(0.16, 0.18, skin_w);
	}
	// Subtle vertical height AO: feet & lower legs sit grounded, shoulders/head catch cleaner sky light
	float height_ao = mix(0.76, 1.06, clamp(v_height / 20.0, 0.0, 1.0));
	vec3 shadow_base = base * diffuse_albedo_scale * (hemi_shadow + (in_stage ? stage_ambient : ambient_light) * 0.07 + fill_sum) * height_ao;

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

	if (in_stage) {
		float polished = metallic * (1.0 - skin_w) * (0.24 + 0.76 * gloss);
		env_refl += env_sample * polished * (0.09 + 0.32 * fresnel_metal);
		spec_key += sun_col * polished * pow(ndh, 24.0) * lit_gate * 0.24;
		shadow_base *= mix(0.74, 0.96, skin_w);
	}

	// 5. Crisp Silhouette Rim Light (soft warm skin grazing rim on skin, crisp edge on armor)
	float fresnel_rim = pow(1.0 - ndv, mix(3.8, 3.0, skin_w)) * smoothstep(-0.2, 0.7, map_n.y);
	vec3 rim_tint = mix(rim_color, vec3(1.0, 0.72, 0.52), skin_w * 0.75);
	vec3 rim = rim_tint * fresnel_rim * (rim_boost * mix(0.65, 0.55, skin_w) + metallic * 0.08);

	// 6. Self-Luminous Accents (goggles, neon rails, furnace core, C4 readout)
	vec3 glow = base * pow(max(emissive_tint.rgb, vec3(0.0)), vec3(2.2)) * emissive_mask * emissive_boost;

	// Combine shadowed (occluded) vs full direct sunlight contributions, then ACES tonemap
	if (in_stage) {
		float distant = smoothstep(45.0, 145.0, -VERTEX.z);
		rim += rim_tint * fresnel_rim * (0.035 + 0.085 * distant) * (1.0 - skin_w);
		spec_key *= mix(1.0, 0.76, skin_w);
	}
	vec3 direct_lit = base * diffuse_albedo_scale * sun_col * cloud * key_term * height_ao + sss_glow + spec_key + env_refl * 0.65;
	float eff_occluded = mix(in_stage ? 0.12 : occluded_light, 0.34, skin_w);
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
	if (stage_status != vec4(0.0)) {
		float rim = pow(1.0 - clamp(abs(dot(normalize(NORMAL), VIEW)), 0.0, 1.0), 2.0);
		EMISSION = status_color(EMISSION, FRAGCOORD.xy, rim);
	}
}

void light() {
	if (LIGHT_IS_DIRECTIONAL && dot(LIGHT, sun_view) > 0.995) {
		DIFFUSE_LIGHT += shadowable_light * ATTENUATION;
	}
}
