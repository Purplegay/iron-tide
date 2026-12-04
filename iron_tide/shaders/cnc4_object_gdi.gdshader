shader_type spatial;
render_mode ambient_light_disabled, specular_disabled, cull_disabled;
#define PASSIVE_STAGE_MESH
#include "res://shaders/stage_status.gdshaderinc"
#include "res://shaders/stage_lighting.gdshaderinc"

// Faithful & physically-calibrated Godot port of EA C&C4 Tiberian Twilight CNC4_Object_GDI.fx + Objects.fxh + DeferredLighting.fx:
// - DiffuseTexture (GammaToLinear sRGB -> linear) with crisp negative LOD bias (-0.65) for isometric sharpness
// - NormalMap (BumpScale = 1.5, negative LOD bias) preserving rivets, seams & armor bevels
// - Full 3-light DeferredLighting parity (key sun + cool sky fill + bounce, all diffuse & specular) + hemisphere cool-sky ambient
// - Dual metallic specular & environment reflection:
//     * SpecMap.r: sharp Blinn-Phong sun/fill specular (exp 50) + broad metallic sheen (exp 16) + HDR light-space metallic env (EVDefault) + cool sky Fresnel (GDI_ENV_cube)
//     * SpecMap.g: cockpit/visor mirror reflection via GDI_ENV_cube (full RGB cool sky reflection)
//     * SpecMap.b: CalculateHouseColor scrolling energy strips (HouseColor * GDI_Scroll.png)
// - Directional self-shadowing (ATTENUATION) + full 3D dynamic OmniLight3D support (muzzle flash, damage fire, hangar glow, thruster burn)

uniform sampler2D diffuse_map : filter_linear_mipmap_anisotropic;
uniform sampler2D normal_map : filter_linear_mipmap_anisotropic;
uniform sampler2D surface_map : filter_linear_mipmap_anisotropic;
uniform sampler2D scroll_map : filter_linear_mipmap, repeat_enable;
uniform samplerCube environment_map : filter_linear_mipmap;
uniform samplerCube metal_env_map : filter_linear;

uniform bool has_normal_map = true;
uniform bool has_surface_map = true;
uniform bool alpha_test = false;
uniform sampler2D damage_map : filter_linear_mipmap_anisotropic;
uniform sampler2D damaged_diffuse_map : filter_linear_mipmap_anisotropic;
uniform sampler2D mirror_noise : filter_linear_mipmap, repeat_enable;
uniform bool has_damage_map = false;
uniform bool has_damaged_diffuse = false;
uniform float damage_amount = 0.0;
uniform float collapse_darken = 0.0;
uniform bool mirror_plating = false;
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
uniform vec3 map_sun = vec3(0.0);
uniform vec3 map_sun_rgb = vec3(1.0);
uniform float map_model_scale = 0.0;
uniform float ground_clip_y = -9999.0;

varying vec3 v_sun_view;
varying vec3 v_shadow_delta;
varying vec3 v_base_lin;
varying vec3 v_n_view;
varying float v_spec_strength;
varying float v_world_y;

// Gentle highlight shoulder: preserves full midtone/shadow contrast while preventing harsh whiteout clipping.
vec3 soft_shoulder(vec3 c) {
	vec3 excess = max(c - vec3(0.88), vec3(0.0));
	return min(c, vec3(0.88)) + excess / (vec3(1.0) + excess * 0.75);
}

void vertex() {
	v_world_y = map_model_scale > 0.0 ? VERTEX.y * map_model_scale : (MODEL_MATRIX * vec4(VERTEX, 1.0)).y;
	if (fracture_side != 0.0) {
		MODELVIEW_MATRIX[3].xy += fracture_offset(MODELVIEW_MATRIX[3].z, PROJECTION_MATRIX[1][1], VIEWPORT_SIZE.y);
	}
}

uniform bool power_offline = false;

void fragment() {
	if (v_world_y < ground_clip_y) {
		discard;
	}
	vec2 uv = UV + vec2(is_tread ? tread_offset : 0.0, 0.0);
	// Negative LOD bias keeps isometric armor rivets, panel lines and stenciling crisp on oblique faces.
	vec4 paint = texture(diffuse_map, uv, -0.65);
	float scorch_mask = 0.0;
	if (has_damaged_diffuse && damage_amount > 0.08) {
		vec4 dmg_paint = texture(damaged_diffuse_map, uv, -0.65);
		float dmg_blend = smoothstep(0.08, 0.52, damage_amount);
		paint.rgb = mix(paint.rgb, dmg_paint.rgb, dmg_blend);
		scorch_mask = dmg_blend * 0.45;
	}
	if (has_damage_map && damage_amount > 0.0) {
		vec4 holes = texture(damage_map, UV2);
		vec4 wear = mix(vec4(1.0), holes, damage_amount);
		if (wear.a < 96.0 / 255.0) { discard; }
		paint.rgb *= wear.rgb;
		scorch_mask = max(scorch_mask, damage_amount * clamp(1.0 - wear.r, 0.0, 1.0));
	} else if (!has_damaged_diffuse && damage_amount > 0.15) {
		float n1 = texture(scroll_map, uv * 2.7 + vec2(0.17, 0.43)).r;
		float n2 = texture(scroll_map, uv * 5.9 - vec2(0.31, 0.19)).g;
		float blotch = smoothstep(0.28, 0.78, n1 * 0.62 + n2 * 0.38);
		float w = smoothstep(0.15, 0.85, damage_amount);
		scorch_mask = w * (0.28 + 0.55 * blotch);
		paint.rgb *= mix(1.0, 0.34, scorch_mask);
	}
	if (collapse_darken > 0.0) {
		paint.rgb *= mix(1.0, 0.28, clamp(collapse_darken, 0.0, 1.0));
	}
	if (alpha_test && paint.a * COLOR.a < 96.0 / 255.0) {
		discard;
	}

	vec3 spec_mask = has_surface_map ? texture(surface_map, uv, -0.65).rgb : vec3(0.28, 0.0, 0.0);
	float spec_strength = spec_mask.r * (1.0 - clamp(scorch_mask * 0.60 + collapse_darken * 0.75, 0.0, 0.85));
	float env_strength = spec_mask.g;
	float emissive_mask = spec_mask.b;

	// Tangent-space normal (Objects.fxh MATERIAL_PARAMS_GDI)
	vec3 n_view = normalize(NORMAL);
	float micro_bevel = 0.0;
	if (has_normal_map) {
		vec3 bump = texture(normal_map, uv, -0.65).xyz * 2.0 - 1.0;
		micro_bevel = clamp(length(bump.xy), 0.0, 1.0);
		bump.xy *= 1.5;
		n_view = normalize(mat3(TANGENT, BINORMAL, NORMAL) * bump);
	}

	mat3 view_to_map = world_to_map * mat3(INV_VIEW_MATRIX);
	vec3 map_n = normalize(view_to_map * n_view);
	vec3 view_dir_map = normalize(view_to_map * normalize(VIEW));
	float ndv = clamp(dot(map_n, view_dir_map), 0.0, 1.0);
	float fresnel = pow(1.0 - ndv, 3.8);

	// Objects.fxh: GammaToLinear(baseTexture.xyz)
	vec3 base = pow(max(paint.rgb, vec3(0.0)), vec3(2.2));

	// Physically balanced hemisphere ambient: crisp dark chassis recesses with cool sky fill on shadowed steel.
	float hemi = map_n.y * 0.5 + 0.5;
	vec3 sky_ambient = mix(vec3(0.05, 0.06, 0.08), vec3(0.16, 0.22, 0.30), hemi);
	// The animated mesh also renders in an orthographic preview with its own rig.
	bool in_stage = map_model_scale > 0.0 && PROJECTION_MATRIX[3][3] == 0.0;
	vec3 indirect_light = (in_stage ? stage_ambient : ambient_light) * 0.16 + sky_ambient;
	vec3 spec_indirect = vec3(0.0);

	// DeferredLighting.fx parity: DirectionalLight_1 (cool blue fill) & DirectionalLight_2 (rim bounce) at full strength.
	for (int i = 1; i < 3; i++) {
		vec3 ld = normalize(light_directions[i]);
		float ndl_i = max(dot(map_n, ld), 0.0);
		indirect_light += light_colors[i] * ndl_i * 1.15;
		vec3 hi = normalize(ld + view_dir_map);
		float ndh_i = max(dot(map_n, hi), 0.0);
		spec_indirect += light_colors[i] * (pow(ndh_i, 42.0) * 1.15 + pow(ndh_i, 14.0) * 0.22) * spec_strength;
	}

	// Primary sun directional light (clean daylight key + dual-lobe metallic specular matching RA3 punch)
	vec3 sun_dir = normalize(in_stage ? world_to_map * map_sun : light_directions[0]);
	vec3 sun_col = in_stage ? map_sun_rgb : light_colors[0] * 1.54;
	// C&C4 DeferredLighting.fx applies the same cloud to main diffuse and specular.
	if (in_stage) {
		vec3 cloud_pos = (INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz;
		sun_col *= stage_cloud_light(cloud_pos, TIME);
	}
	float ndl_sun = max(dot(map_n, sun_dir), 0.0);
	vec3 half_sun = normalize(sun_dir + view_dir_map);
	float ndh_sun = max(dot(map_n, half_sun), 0.0);
	float blinn_sharp = pow(ndh_sun, 50.0);
	float blinn_broad = pow(ndh_sun, 16.0);
	vec3 key_diffuse = base * sun_col * ndl_sun;

	// Light-space metallic environment reflection (same HDR cubemap pipeline that gives RA3 crisp cold-steel sheen)
	// combined with C&C4 Blinn-Phong specular so armor plates read as machined steel rather than flat matte clay.
	vec3 sun_axis = normalize(cross(sun_dir, vec3(1.0, 0.0, 0.0)));
	vec3 refl_map = reflect(-view_dir_map, map_n);
	vec3 light_space_ray = vec3(dot(refl_map, sun_axis), dot(refl_map, cross(sun_dir, sun_axis)), dot(refl_map, sun_dir));
	vec3 metal_hdr = texture(metal_env_map, light_space_ray).rgb;
	// Metallic specular tint blends cool steel highlight with slight base paint reflection
	vec3 spec_tint = mix(vec3(0.92, 0.96, 1.0), paint.rgb + vec3(0.35), 0.28);
	vec3 key_spec = sun_col * spec_tint * (blinn_sharp * 1.85 + blinn_broad * 0.30) * spec_strength
		+ metal_hdr * sun_col * spec_strength * (0.72 + fresnel * 0.58);

	// Cool sky cubemap reflection (GDI_ENV_cube.dds):
	// 1) Crisp subtle steel grazing sheen on SpecMap.r metallic faces & beveled edges
	// 2) Full mirror canopy reflection on SpecMap.g visor/window faces (full RGB sky, no yellowing .xyx bug)
	vec3 env_col = pow(max(texture(environment_map, refl_map).rgb, vec3(0.0)), vec3(1.8));
	vec3 steel_env = env_col * (spec_strength * (0.28 + fresnel * 0.85) + micro_bevel * 0.08 * (0.35 + spec_strength));
	float emask = env_strength * clamp(env_mult, 0.5, 1.5);

	vec3 lit_indirect = base * indirect_light + spec_indirect + steel_env * 0.75;
	vec3 lit_key = key_diffuse + key_spec + steel_env * 0.45;

	vec3 full_color = lit_indirect + lit_key;
	vec3 shadow_color = lit_indirect + lit_key * occluded_light;

	// Cockpit/visor mirror reflection strictly masked by SpecMap.g
	full_color += (full_color * env_col * 0.85 + env_col * 0.24) * emask;
	shadow_color += (shadow_color * env_col * 0.65 + env_col * 0.16) * emask;

	// Objects.fxh MATERIAL_PARAMS_GDI faction tint.
	const vec3 FACTION_TINT = vec3(1.0, 0.956, 0.752);
	full_color *= FACTION_TINT;
	shadow_color *= FACTION_TINT;

	// Objects.fxh CalculateHouseColor: crisp scrolling GDI faction energy strips
	vec2 scroll_uv = uv + vec2(flow_time * 0.08);
	vec3 scroll_tex = texture(scroll_map, scroll_uv).rgb;
	vec3 hc_lin = pow(max(house_color.rgb, vec3(0.0)), vec3(2.2));
	vec3 house_glow = power_offline ? vec3(0.0) : hc_lin * scroll_tex * bloom_intensity * (1.0 - clamp(collapse_darken * 1.25, 0.0, 1.0));
	full_color = mix(full_color, house_glow, emissive_mask);
	shadow_color = mix(shadow_color, house_glow, emissive_mask);

	if (mirror_plating) {
		// Objects.fxh CalculateBuff_MirrorPlating. Retail filtered_noise, rotated faction cubemap.
		vec3 r = refl_map;
		r.xy += texture(mirror_noise, uv * vec2(0.5, 0.25) + flow_time * vec2(0.03, 0.1)).xy * 2.0 - 1.0;
		float c = cos(flow_time);
		float s = sin(flow_time);
		r.xy = mat2(vec2(c, s), vec2(-s, c)) * vec2(r.x + r.z, r.y);
		vec3 sky = texture(environment_map, r).rgb * env_mult;
		vec3 glow = 0.6 * sky + vec3(0.02, 0.14, 0.20);
		full_color += 2.0 * full_color * sky.xyx + glow;
		shadow_color += 2.0 * shadow_color * sky.xyx + glow;
	}
	if (in_stage && OUTPUT_IS_SRGB) {
		full_color = stage_highlights(full_color, false);
		shadow_color = stage_highlights(shadow_color, false);
	} else {
		full_color = soft_shoulder(full_color);
		shadow_color = soft_shoulder(shadow_color);
	}

	// Objects.fxh: CorrectForFrameBufferGamma (linear -> sRGB)
	if (OUTPUT_IS_SRGB) {
		full_color = pow(max(full_color, vec3(0.0)), vec3(1.0 / 2.2));
		shadow_color = pow(max(shadow_color, vec3(0.0)), vec3(1.0 / 2.2));
	}

	v_sun_view = transpose(view_to_map) * sun_dir;
	if (power_offline) {
		full_color *= 0.48;
		shadow_color *= 0.48;
	}
	v_shadow_delta = max(full_color - shadow_color, vec3(0.0));
	v_base_lin = base;
	v_n_view = n_view;
	v_spec_strength = spec_strength;
	EMISSION = shadow_color;
	ALBEDO = vec3(1.0);
	if (stage_status != vec4(0.0)) {
		float rim = pow(1.0 - clamp(abs(dot(normalize(NORMAL), VIEW)), 0.0, 1.0), 2.0);
		EMISSION = status_color(EMISSION, FRAGCOORD.xy, rim);
	}
}

void light() {
	if (LIGHT_IS_DIRECTIONAL) {
		if (dot(LIGHT, v_sun_view) > 0.99) {
			DIFFUSE_LIGHT += v_shadow_delta * ATTENUATION;
		}
	} else {
		// Dynamic 3D OmniLight3D support (muzzle flash, damage fire, crawler hangar glow, titan charge, drop pod thrusters)
		vec3 n = normalize(v_n_view);
		float ndl = max(dot(n, LIGHT), 0.0);
		vec3 h = normalize(LIGHT + normalize(VIEW));
		float spec = pow(max(dot(n, h), 0.0), 32.0) * (0.25 + v_spec_strength * 1.35);
		vec3 dyn_lin = LIGHT_COLOR * ATTENUATION * (v_base_lin * ndl * 0.55 + vec3(spec) * 0.35);
		vec3 dyn_out = OUTPUT_IS_SRGB ? pow(max(dyn_lin, vec3(0.0)), vec3(1.0 / 2.2)) * 0.62 : dyn_lin;
		DIFFUSE_LIGHT += dyn_out;
	}
}
