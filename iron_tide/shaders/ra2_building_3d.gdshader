shader_type spatial;
render_mode ambient_light_disabled, specular_disabled, cull_disabled;
#define PASSIVE_STAGE_MESH
#include "res://shaders/stage_status.gdshaderinc"

// High-Detail Real-Time 3D RA2 Building Military PBR Shader for RA3 3D Stage:
// - Material-aware triplanar micro-detail: gritty concrete slabs & weathering vs brushed/riveted steel vs brick masonry
// - Procedural vertical rain-streaking grime & strong ground-contact AO so structures sit heavily on terrain
// - Baked panel normal relief, cavity wear, conductor-tinted IBL, directional self-shadowing & cloud shadow
// - House-color remap, self-luminous plasma/lamps (offline dimming), damage scorching & construction scan-slice
uniform sampler2D armor_tex : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D panel_map : filter_linear_mipmap_anisotropic, repeat_enable;
uniform samplerCube environment_map : filter_linear;
uniform bool has_panels = true;
uniform bool has_pbr_maps = false;
uniform sampler2D pbr_albedo_tex : filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D pbr_normal_tex : filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D pbr_orm_tex : filter_linear_mipmap_anisotropic, repeat_disable;
uniform vec4 house_color : source_color = vec4(0.34, 0.66, 1.0, 1.0);
uniform float tex_scale = 26.0;
uniform float bump_strength = 0.68;
uniform float emissive_boost = 2.45;
uniform float power_level = 1.0;
uniform bool offline = false;
uniform float damage_ratio = 0.0;

// Universal construction / sell vertical reveal transition (model space Y)
uniform float build_progress = 1.0;
uniform float build_base_y = 3.0;
uniform float build_max_y = 64.0;
uniform vec3 build_glow_col = vec3(0.38, 0.84, 1.0);
// Optional world-space floor clip (used by rising underground silo missile so it never pokes below pad)
uniform float world_clip_min_y = -100000.0;

#include "res://shaders/stage_lighting.gdshaderinc"
uniform vec3 stage_sun = vec3(0.55, 0.72, 0.42);
uniform vec3 stage_sun_rgb = vec3(1.0, 0.96, 0.90);
uniform float stage_scale = 1.0;

varying vec3 v_mpos;
varying vec3 v_mnrm;
varying vec3 v_vpos;
varying vec3 v_wpos;
varying vec3 shadowable_light;
varying vec3 sun_view;

vec3 aces_tonemap(vec3 x) {
	const float a = 2.51;
	const float b = 0.03;
	const float c = 2.43;
	const float d = 0.59;
	const float e = 0.14;
	return clamp((x * (a * x + b)) / (x * (c * x + d) + e), vec3(0.0), vec3(1.0));
}

vec4 triplanar_sample(vec3 p, vec3 n_abs, float sc) {
	vec3 w = pow(max(n_abs, vec3(0.001)), vec3(4.0));
	w /= (w.x + w.y + w.z);
	vec3 sx = texture(armor_tex, p.zy / sc).rgb;
	vec3 sy = texture(armor_tex, p.xz / sc).rgb;
	vec3 sz = texture(armor_tex, p.xy / sc).rgb;
	vec3 col = sx * w.x + sy * w.y + sz * w.z;
	float h = dot(col, vec3(0.299, 0.587, 0.114));
	return vec4(col, h);
}

float hash31(vec3 p) {
	p = fract(p * 0.1031);
	p += dot(p, p.yzx + 33.33);
	return fract((p.x + p.y) * p.z);
}

float noise3(vec3 p) {
	vec3 i = floor(p);
	vec3 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	float n000 = hash31(i + vec3(0.0, 0.0, 0.0));
	float n100 = hash31(i + vec3(1.0, 0.0, 0.0));
	float n010 = hash31(i + vec3(0.0, 1.0, 0.0));
	float n110 = hash31(i + vec3(1.0, 1.0, 0.0));
	float n001 = hash31(i + vec3(0.0, 0.0, 1.0));
	float n101 = hash31(i + vec3(1.0, 0.0, 1.0));
	float n011 = hash31(i + vec3(0.0, 1.0, 1.0));
	float n111 = hash31(i + vec3(1.0, 1.0, 1.0));
	float nx00 = mix(n000, n100, f.x);
	float nx10 = mix(n010, n110, f.x);
	float nx01 = mix(n001, n101, f.x);
	float nx11 = mix(n011, n111, f.x);
	return mix(mix(nx00, nx10, f.y), mix(nx01, nx11, f.y), f.z);
}

float fbm3(vec3 p) {
	float v = 0.0;
	v += noise3(p) * 0.56;
	v += noise3(p * 2.13 + vec3(4.1, 1.7, 2.9)) * 0.28;
	v += noise3(p * 4.47 + vec3(1.3, 6.2, 5.1)) * 0.16;
	return v;
}

void vertex() {
	v_mpos = VERTEX;
	v_mnrm = NORMAL;
	v_wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	if (fracture_side != 0.0) {
		MODELVIEW_MATRIX[3].xy += fracture_offset(MODELVIEW_MATRIX[3].z, PROJECTION_MATRIX[1][1], VIEWPORT_SIZE.y);
	}
	v_vpos = (MODELVIEW_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

mat3 cotangent_frame(vec3 N, vec3 p, vec2 uv) {
	vec3 dp1 = dFdx(p);
	vec3 dp2 = dFdy(p);
	vec2 duv1 = dFdx(uv);
	vec2 duv2 = dFdy(uv);
	vec3 dp2perp = cross(dp2, N);
	vec3 dp1perp = cross(N, dp1);
	vec3 T = dp2perp * duv1.x + dp1perp * duv2.x;
	vec3 B = dp2perp * duv1.y + dp1perp * duv2.y;
	float invmax = inversesqrt(max(dot(T, T), dot(B, B)) + 1e-6);
	T *= invmax;
	B *= invmax;
	// Ensure consistent tangent orientation regardless of dFdy screen-down / UV flip
	float det = duv1.x * duv2.y - duv1.y * duv2.x;
	if (det < 0.0) {
		T = -T;
		B = -B;
	}
	return mat3(T, B, N);
}

void fragment() {
	if (v_wpos.y < world_clip_min_y) {
		discard;
	}
	// Construction / sell scan-line slice reveal (works uniformly regardless of mesh winding!)
	float build_edge = 0.0;
	if (build_progress < 0.998) {
		float prog = clamp(build_progress, 0.0, 1.0);
		float cut_y = mix(build_base_y, build_max_y + 2.5, prog);
		if (v_mpos.y > cut_y) {
			discard;
		}
		float dist = cut_y - v_mpos.y;
		float band = max(2.8, (build_max_y - build_base_y) * 0.11);
		build_edge = (1.0 - smoothstep(0.0, band, dist)) * smoothstep(0.0, 0.08, prog);
		float grid_line = 0.65 + 0.35 * sin(v_mpos.y * 1.8 - TIME * 12.0);
		build_edge *= grid_line;
	}

	vec3 base_srgb = COLOR.rgb;
	float wear = clamp(COLOR.a, 0.0, 1.0);
	float metal_in = clamp(UV.x, 0.0, 1.0);
	float rough_in = clamp(UV.y, 0.06, 0.96);
	float flag = UV2.x;
	float tex_str = clamp(UV2.y, 0.0, 1.0);

	bool is_lamp = (!has_pbr_maps) && (flag > 0.50 && flag < 0.82);
	bool is_team = (!has_pbr_maps) && (flag > 0.18 && flag <= 0.50);
	bool is_lens = (!has_pbr_maps) && (flag >= 0.82);

	vec3 n = normalize(NORMAL);
	vec3 view_dir = normalize(VIEW);
	float ndv = max(dot(n, view_dir), 0.05);

	// Procedural battle-damage soot & blistering
	float dmg = clamp(damage_ratio, 0.0, 1.0);
	float soot = 0.0;
	if (dmg > 0.12) {
		float n_macro = noise3(v_mpos * 0.085 + vec3(1.7, 3.1, 2.3));
		float n_fine = noise3(v_mpos * 0.24 + vec3(7.2, 1.4, 5.8));
		float mask = n_macro * 0.68 + n_fine * 0.32;
		soot = smoothstep(0.86 - dmg * 0.62, 0.98 - dmg * 0.38, mask) * smoothstep(0.12, 0.65, dmg);
	}

	if (is_lamp) {
		float core = pow(ndv, 0.58);
		float pulse = 0.92 + 0.08 * sin(TIME * 3.2 + v_mpos.y * 0.35);
		float dmg_flicker = (dmg > 0.45) ? (0.72 + 0.28 * sin(TIME * 19.0 + v_mpos.x * 0.7)) : 1.0;
		vec3 glow_lin = pow(max(base_srgb, vec3(0.0)), vec3(2.2)) * (0.68 + 0.58 * core);
		float pwr = offline ? 0.06 : (emissive_boost * power_level * pulse * mix(1.0, 0.58, dmg) * dmg_flicker);
		vec3 out_tm = aces_tonemap(glow_lin * pwr + build_glow_col * build_edge * 2.4);
		if (OUTPUT_IS_SRGB) out_tm = pow(max(out_tm, vec3(0.0)), vec3(1.0 / 2.2));
		EMISSION = out_tm;
		ALBEDO = vec3(0.0);
		shadowable_light = vec3(0.0);
		sun_view = vec3(0.0, 1.0, 0.0);
	} else {
		vec3 axis_n = normalize(v_mnrm);
		vec3 mn_abs = abs(axis_n);
		bool is_masonry = (metal_in < 0.12 && rough_in > 0.76 && !is_team);

		vec3 tex_mul = vec3(1.0);
		float seam_ao = 1.0;
		float tex_h = 0.62;
		float panel_rough = 0.54;
		float wear_mask = 0.0;

		// Subtle multi-scale architectural weathering (clean military finish, never noisy cow-spots!)
		float grime_macro = fbm3(v_mpos * 0.075);
		float rain_streak = noise3(vec3(v_mpos.x * 0.42, v_mpos.y * 0.065, v_mpos.z * 0.42));
		float wall_factor = 1.0 - smoothstep(0.45, 0.85, mn_abs.y);
		float grime_dark = mix(0.92, 1.06, grime_macro) * mix(1.0, mix(0.92, 1.03, rain_streak), wall_factor * 0.55);
		vec3 alb_srgb;
		float eff_metal;
		float rough;
		float edge_bare = 0.0;
		float pbr_tmask = 0.0;
		float dust_band = (1.0 - smoothstep(1.0, 6.5, v_mpos.y)) * smoothstep(0.32, 0.75, grime_macro);

		if (has_pbr_maps) {
			vec4 pbr_alb = texture(pbr_albedo_tex, UV);
			vec3 pbr_orm = texture(pbr_orm_tex, UV).rgb;
			vec3 pbr_nmap = texture(pbr_normal_tex, UV).xyz * 2.0 - 1.0;
			pbr_nmap.xy *= 1.10;
			mat3 tbn = cotangent_frame(n, v_vpos, UV);
			n = normalize(tbn * normalize(pbr_nmap));
			ndv = max(dot(n, view_dir), 0.05);

			pbr_tmask = pbr_alb.a;
			float lum = dot(pbr_alb.rgb, vec3(0.299, 0.587, 0.114));
			// Deep, saturated military satin paint (zero pastel/pink washout!)
			vec3 team_rgb = house_color.rgb * (0.05 + pow(clamp(lum, 0.0, 1.0), 1.12) * 1.04);
			alb_srgb = mix(pbr_alb.rgb, team_rgb, pbr_tmask) * base_srgb;
			alb_srgb = mix(alb_srgb, vec3(0.42, 0.38, 0.32), dust_band * 0.10);
			if (offline) {
				alb_srgb *= 0.72;
			}
			if (soot > 0.001) {
				alb_srgb = mix(alb_srgb, vec3(0.055, 0.052, 0.050), soot * 0.84);
			}
			// Respect Tripo's exact metallic map + upper steel brackets while keeping concrete matte and paint deeply saturated!
			float raw_m = smoothstep(0.14, 0.44, pbr_orm.b);
			float raw_r = smoothstep(0.36, 0.78, pbr_orm.g);
			float upper_steel = smoothstep(8.5, 13.5, v_mpos.y);
			float bare_metal = max(raw_m, upper_steel * (1.0 - pbr_tmask) * mix(0.55, 0.92, 1.0 - raw_r));

			// Painted armor stays true dielectric satin paint (eff_metal ~0.06..0.14) so hue stays rich & deep!
			eff_metal = mix(bare_metal * 0.95, mix(0.06, 0.16, raw_m), pbr_tmask);
			eff_metal *= (1.0 - soot * 0.85) * (1.0 - dust_band * 0.30);

			float concrete_rough = mix(0.78, 0.92, raw_r);
			float steel_rough = mix(0.18, 0.30, raw_r);
			float paint_rough = mix(0.26, 0.40, raw_r);
			float non_team_rough = mix(concrete_rough, steel_rough, smoothstep(0.18, 0.55, bare_metal));
			rough = mix(non_team_rough, paint_rough, pbr_tmask);
			rough = clamp(rough + soot * 0.32 + dust_band * 0.12, 0.16, 0.94);

			// Crisp crevice AO from roughness & base luminance so bolts & recesses read deeply
			seam_ao = mix(0.62, 1.0, pbr_orm.r * (0.65 + 0.35 * (1.0 - raw_r)));
			is_masonry = (eff_metal < 0.14 && rough > 0.68);
		} else {
			if (tex_str > 0.02) {
				float eff_scale = is_masonry ? (tex_scale * 0.82) : (tex_scale * 1.15);
				vec4 smp = triplanar_sample(v_mpos, mn_abs, eff_scale);
				tex_h = smp.a;
				// Keep texture modulation crisp & subtle so walls/pillars never turn blotchy
				tex_mul = clamp(vec3(1.0) + (smp.rgb - vec3(0.54)) * 0.58 * tex_str, vec3(0.84), vec3(1.16));
				seam_ao = mix(1.0, smoothstep(0.08, 0.45, tex_h), 0.22 * tex_str);

				if (is_masonry) {
					// Concrete slab joint lines & clean micro-aggregate relief
					float grain = fbm3(v_mpos * 0.55);
					float gx = abs(fract(v_mpos.x / 15.0) - 0.5);
					float gz = abs(fract(v_mpos.z / 15.0) - 0.5);
					float gy = abs(fract(v_mpos.y / 9.0) - 0.5);
					float slab_seam = smoothstep(0.46, 0.496, max(gx, gz)) * smoothstep(0.55, 0.85, mn_abs.y);
					float wall_joint = smoothstep(0.465, 0.496, gy) * wall_factor;
					float joint = max(slab_seam, wall_joint);
					seam_ao *= mix(1.0, 0.72, joint);
					tex_mul *= mix(0.92, 1.08, grain) * mix(1.0, 0.86, joint);

					// Procedural stone/concrete bump perturbation
					float eps = 0.35;
					float g0 = grain;
					float dgx = fbm3((v_mpos + vec3(eps, 0.0, 0.0)) * 0.55) - g0;
					float dgy = fbm3((v_mpos + vec3(0.0, eps, 0.0)) * 0.55) - g0;
					float dgz = fbm3((v_mpos + vec3(0.0, 0.0, eps)) * 0.55) - g0;
					vec3 m_relief = vec3(dgx, dgy, dgz);
					m_relief -= axis_n * dot(axis_n, m_relief);
					vec3 local_n = normalize(axis_n - m_relief * 1.9);
					n = normalize(mat3(VIEW_MATRIX) * MODEL_NORMAL_MATRIX * local_n);
					ndv = max(dot(n, view_dir), 0.05);
				} else if (has_panels) {
					vec3 w = pow(mn_abs, vec3(6.0));
					w /= max(dot(w, vec3(1.0)), 0.001);
					vec3 p = v_mpos / (tex_scale * 1.35);
					vec4 sx = texture(panel_map, p.zy);
					vec4 sy = texture(panel_map, p.xz);
					vec4 sz = texture(panel_map, p.xy);
					vec4 panel = sx * w.x + sy * w.y + sz * w.z;
					vec2 dx = sx.rg * 2.0 - 1.0;
					vec2 dy = sy.rg * 2.0 - 1.0;
					vec2 dz = sz.rg * 2.0 - 1.0;
					vec3 relief = vec3(0.0, dx.y, dx.x) * w.x + vec3(dy.x, 0.0, dy.y) * w.y + vec3(dz, 0.0) * w.z;
					relief -= axis_n * dot(axis_n, relief);
					vec3 local_n = normalize(axis_n + relief * bump_strength * (0.45 + 0.55 * tex_str));
					n = normalize(mat3(VIEW_MATRIX) * MODEL_NORMAL_MATRIX * local_n);
					ndv = max(dot(n, view_dir), 0.05);
					// Gentle panel line shading without crushing metal pillars into black/white blotches
					seam_ao *= mix(0.80, 1.0, smoothstep(0.08, 0.45, panel.b));
					tex_mul *= 0.88 + 0.22 * panel.b;
					wear_mask = smoothstep(0.58, 0.86, panel.b) * max(metal_in, 0.20) * 0.35;
					panel_rough = panel.a;
				}
			}

			alb_srgb = base_srgb * tex_mul * grime_dark;
			if (is_team) {
				float lum = dot(base_srgb, vec3(0.299, 0.587, 0.114));
				alb_srgb = house_color.rgb * (0.16 + lum * 0.96) * tex_mul * grime_dark;
			}
			// Subtle warm battlefield dust accumulation along lower skirts & foundation
			alb_srgb = mix(alb_srgb, vec3(0.44, 0.40, 0.34), dust_band * 0.28);

			if (offline) {
				alb_srgb *= 0.72;
			}
			if (soot > 0.001) {
				alb_srgb = mix(alb_srgb, vec3(0.055, 0.052, 0.050), soot * 0.84);
			}
			edge_bare = smoothstep(0.36, 0.82, wear * (0.55 + 0.45 * smoothstep(0.28, 0.72, tex_h)));
			eff_metal = is_masonry ? 0.04 : clamp(is_team ? (metal_in * 0.36 + edge_bare * 0.26) : (metal_in * 0.85 + edge_bare * (1.0 - metal_in) * 0.34), 0.0, 0.88);
			eff_metal *= (1.0 - soot * 0.85) * (1.0 - dust_band * 0.45);
			float matte_floor = (1.0 - eff_metal) * 0.16;
			rough = clamp(rough_in + matte_floor - edge_bare * 0.12 + (0.60 - tex_h) * 0.10 + soot * 0.30 + dust_band * 0.12, 0.18, 0.94);
			if (!is_masonry && has_panels && tex_str > 0.02) {
				eff_metal = mix(eff_metal, 0.74, wear_mask * 0.42 * (1.0 - soot));
				rough = clamp(rough * 0.86 + (panel_rough - 0.5) * 0.28, 0.22, 0.88);
			}
		}
		vec3 base = pow(max(alb_srgb, vec3(0.0)), vec3(2.2));
		float alpha2 = rough * rough * rough * rough;

		mat3 view_to_map = mat3(INV_VIEW_MATRIX);
		float cloud = stage_cloud_light((INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz, TIME);
		// Keep metallic & white steel grounded (only gently lift very dark charcoal paint)
		float dark_paint = 1.0 - smoothstep(0.03, 0.22, max(base.r, max(base.g, base.b)));
		base += (0.04 + 0.12 * dark_paint) * (sqrt(base) - base);

		vec3 map_n = normalize(view_to_map * n);
		vec3 map_v = normalize(view_to_map * view_dir);
		vec3 sun = normalize(stage_sun);
		float ndl = max(dot(map_n, sun), 0.0);
		vec3 sun_col = stage_sun_rgb;

		// Grounded outdoor lighting: clear readable shadows without washing light metals out to pure white
		float sky_factor = clamp(map_n.y * 0.5 + 0.5, 0.0, 1.0);
		vec3 hemi_shadow = mix(vec3(0.14, 0.16, 0.20), vec3(0.28, 0.31, 0.36), sky_factor);
		hemi_shadow = mix(hemi_shadow, max(stage_ambient, vec3(0.18, 0.20, 0.24)), 0.28) + stage_ambient * (0.09 + 0.10 * sky_factor);
		vec3 back_fill = vec3(0.10, 0.12, 0.16) * (1.0 - ndl) * (0.55 + 0.45 * sky_factor);
		float ground_ao = mix(0.74, 1.0, smoothstep(0.0, 7.0, v_mpos.y));
		float diff_scale = has_pbr_maps ? (1.0 - eff_metal * 0.92) : (1.0 - eff_metal * 0.62);

		vec3 half_v = normalize(sun + map_v);
		float ndh = max(dot(map_n, half_v), 0.0);
		float d_den = ndh * ndh * (alpha2 - 1.0) + 1.0;
		float ggx = alpha2 / (3.14159265 * d_den * d_den + 0.0002);
		float fresnel = pow(1.0 - ndv, 4.4);
		float f0_s = mix(0.045, has_pbr_maps ? 0.94 : 0.86, eff_metal);
		float F = f0_s + (1.0 - f0_s) * fresnel;
		float lit_gate = smoothstep(0.04, 0.24, ndl);
		float spec_val = has_pbr_maps
			? (min(3.50, ggx * ndl * F * mix(0.24, 1.85, eff_metal)) * lit_gate)
			: (min(0.95, ggx * ndl * F * mix(0.10, 0.44, eff_metal)) * lit_gate);
		// Tight glossy sun specular ONLY along peak reflection curves (NEVER washes painted armor pastel!)
		float clearcoat = has_pbr_maps
			? ((pow(ndh, 64.0) * 0.42 * pbr_tmask + pow(ndh, 120.0) * 0.85 * eff_metal) * lit_gate * (1.0 - soot) * (is_masonry ? 0.0 : 1.0))
			: 0.0;
		float edge_glint = edge_bare * pow(ndh, 96.0) * 0.34 * lit_gate * (1.0 - soot) * (is_masonry ? 0.10 : 1.0);
		vec3 spec_tint = mix(vec3(0.96, 0.98, 1.0), base * 1.12 + vec3(0.04), eff_metal);

		// Authentic 3-band metallic horizon reflection (bright cool sky / dark horizon dip / warm ground bounce)
		vec3 axis = normalize(cross(sun, vec3(1.0, 0.0, 0.0)));
		vec3 ray = view_to_map * reflect(-view_dir, n);
		vec3 light_space = vec3(dot(ray, axis), dot(ray, cross(sun, axis)), dot(ray, sun));
		float horizon_dip = has_pbr_maps
			? (1.0 - 0.85 * exp(-pow((ray.y - 0.02) / 0.18, 2.0)))
			: (1.0 - 0.58 * exp(-pow((ray.y - 0.03) / 0.18, 2.0)));
		vec3 env_tint = mix(vec3(0.46, 0.42, 0.36), vec3(0.68, 0.82, 1.0), smoothstep(-0.12, 0.34, ray.y));
		vec3 env_raw = texture(environment_map, light_space).rgb * env_tint * horizon_dip * mix(0.42, 0.88, smoothstep(-0.20, 0.45, ray.y));
		vec3 env_metal;
		if (has_pbr_maps) {
			// True dark-studio + narrow HDR strip-softbox IBL (exact match to Tripo's brushed stainless steel look!):
			// 70% of reflection sphere stays DEEP DARK GUNMETAL so the two crisp bright strip-softboxes carve
			// gleaming bright-silver-to-dark-steel metallic gradients across every cylinder, cheek & barrel!
			float gloss = clamp(1.0 - rough, 0.0, 1.0);
			vec3 rdir = normalize(ray);
			// Narrow high-intensity key strip aligned with map sun
			vec3 key_dir = normalize(sun + vec3(0.0, 0.18, 0.0));
			float sb_key = pow(max(dot(rdir, key_dir), 0.0), mix(12.0, 26.0, gloss));
			// Narrow secondary cool studio rim strip on opposite flank
			vec3 fill_dir = normalize(vec3(-sun.x, 0.42, -sun.z));
			float sb_fill = pow(max(dot(rdir, fill_dir), 0.0), mix(10.0, 22.0, gloss));
			// Subtle warm lower-hemisphere desert/terrain bounce
			float gnd_b = smoothstep(-0.10, -0.60, rdir.y) * 0.28;
			// Deep charcoal metallic reflection floor (keeps shadows rich dark steel!)
			vec3 dark_floor = mix(vec3(0.05, 0.06, 0.08), max(stage_ambient, vec3(0.12)) * 0.45, 0.40);

			vec3 key_col = mix(vec3(0.95, 0.98, 1.0), sun_col * 1.15, 0.55);
			vec3 fill_col = vec3(0.66, 0.78, 0.96);
			vec3 hdr_ibl = dark_floor
				+ key_col * (sb_key * 3.80)
				+ fill_col * (sb_fill * 2.10)
				+ vec3(0.42, 0.35, 0.26) * gnd_b;

			// Bare steel uses full HDR dark-to-bright metallic reflection; painted armor stays clean & saturated!
			env_metal = hdr_ibl * base * eff_metal * (0.85 + 0.95 * gloss) * seam_ao;
			// Razor-crisp Fresnel grazing metallic highlight on steel bevels (very subtle on paint so zero white wash!)
			env_metal += (base * 1.35 + vec3(0.12)) * pow(1.0 - ndv, 4.8) * (0.65 * eff_metal + 0.08 * pbr_tmask) * (0.4 + 0.6 * gloss) * seam_ao;
		} else {
			env_metal = env_raw * (base * 0.95 + vec3(0.03)) * eff_metal * (0.28 + 0.56 * (1.0 - rough)) * seam_ao;
		}
		vec3 env_paint = env_raw * (1.0 - eff_metal) * (has_pbr_maps ? 0.04 : 0.035) * (1.0 - rough * 0.72) * fresnel;
		vec3 env_total = (env_metal + env_paint) * ground_ao;
		if (!is_masonry) {
			float polish = (1.0 - rough) * (0.22 + 0.78 * eff_metal);
			if (!has_pbr_maps) {
				env_total += env_raw * 0.12 * polish * (0.35 + fresnel * 0.65) * ground_ao * seam_ao;
				env_total += fresnel * (0.016 + 0.042 * eff_metal) * vec3(0.62, 0.78, 1.0) * ground_ao;
			}
		}

		if (is_lens) {
			// True deep chrome / tinted sci-fi glass (crisp sky/horizon/ground contrast + pinpoint specular, never blown-out white!)
			vec3 refl_sky = mix(vec3(0.20, 0.24, 0.28), vec3(0.48, 0.72, 1.0), smoothstep(0.04, 0.48, ray.y));
			vec3 refl_gnd = mix(vec3(0.16, 0.14, 0.12), vec3(0.32, 0.27, 0.21), smoothstep(-0.55, -0.05, ray.y));
			vec3 chrome_env = mix(refl_gnd, refl_sky, smoothstep(-0.08, 0.08, ray.y)) * horizon_dip;
			vec3 lens_refl = mix(chrome_env, env_raw * 0.85, 0.40);
			float l_glint = pow(ndh, 128.0) * 1.45 * lit_gate;
			vec3 l_col = base * (0.20 + 0.42 * ndl * cloud)
				+ lens_refl * (0.26 + 0.78 * fresnel) * mix(vec3(0.55, 0.78, 1.0), base * 1.15 + vec3(0.12), metal_in)
				+ vec3(0.82, 0.93, 1.0) * (l_glint + fresnel * 0.24);
			l_col = mix(l_col, vec3(0.05), soot * 0.65);
			vec3 out_l = aces_tonemap(l_col * 0.96 + build_glow_col * build_edge * 2.4);
			if (OUTPUT_IS_SRGB) out_l = pow(max(out_l, vec3(0.0)), vec3(1.0 / 2.2));
			EMISSION = out_l;
			ALBEDO = vec3(0.0);
			shadowable_light = vec3(0.0);
			sun_view = vec3(0.0, 1.0, 0.0);
		} else {
			vec3 shadow_base = base * diff_scale * (hemi_shadow + back_fill) * seam_ao * ground_ao;
			vec3 direct_lit = (base * diff_scale * sun_col * cloud * ndl * seam_ao + (spec_tint * (spec_val + edge_glint) + vec3(0.95, 0.97, 1.0) * clearcoat) * sun_col) * ground_ao;
			vec3 edge_emissive = build_glow_col * build_edge * 2.6;
			vec3 indirect_lin = shadow_base + direct_lit * 0.22 + env_total * 0.72 + edge_emissive;
			vec3 full_lin = shadow_base + direct_lit + env_total + edge_emissive;

			indirect_lin = stage_highlights(indirect_lin, true);
			full_lin = stage_highlights(full_lin, true);
			vec3 indirect_tm = aces_tonemap(indirect_lin * 0.96);
			vec3 full_tm = aces_tonemap(full_lin * 0.96);
			if (OUTPUT_IS_SRGB) {
				indirect_tm = pow(max(indirect_tm, vec3(0.0)), vec3(1.0 / 2.2));
				full_tm = pow(max(full_tm, vec3(0.0)), vec3(1.0 / 2.2));
			}
			sun_view = transpose(view_to_map) * sun;
			shadowable_light = full_tm - indirect_tm;
			EMISSION = indirect_tm;
			ALBEDO = vec3(1.0);
		}
	}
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
