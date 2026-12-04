shader_type spatial;
render_mode ambient_light_disabled, specular_disabled, cull_disabled;
#define PASSIVE_STAGE_MESH
#include "res://shaders/stage_status.gdshaderinc"

// Real-Time 3D Hero Vehicle Rolled-Steel Military PBR Shader (modeled on RA3 3D pipeline):
// - Triplanar grain with independent panel normals, cavity and roughness
// - Matte anti-glare military paint flats vs chipped bare-steel bevel edges (ZERO plastic clearcoat!)
// - Conductor-tinted outdoor battlefield horizon IBL + real directional self-shadowing
// - Up to 3 real-time 3D dynamic FX point lights (Tesla arcs, railgun plasma, molten furnace, thrusters!)
// - ACES Filmic tonemapping
uniform sampler2D armor_tex : filter_linear_mipmap_anisotropic, repeat_enable;
uniform samplerCube environment_map : filter_linear;
uniform vec4 house_color : source_color = vec4(0.34, 0.66, 1.0, 1.0);
uniform sampler2D panel_map : filter_linear_mipmap_anisotropic, repeat_enable;
uniform bool has_panels = false;
uniform int mark_style = 0;
uniform vec3 insignia = vec3(0.0);
uniform float tex_scale = 24.0;
uniform float bump_strength = 0.55;
uniform float emissive_boost = 2.2;
uniform float power_level = 1.0;
uniform bool offline = false;
uniform mat3 world_to_map;
uniform vec3 ambient_light;
#include "res://shaders/stage_lighting.gdshaderinc"
uniform vec3 stage_sun;
uniform vec3 stage_sun_rgb;
uniform float stage_scale = 0.0;
uniform vec3 light_directions[3];
uniform vec3 light_colors[3];
uniform float occluded_light = 0.22;

// Real-time 3D dynamic FX point lights in model-world space (glows reflect authentically on hull steel!)
uniform int fx_light_count = 0;
uniform vec4 fx_light_pos_rad[3];
uniform vec4 stage_fx_pos_rad[3];
uniform bool stage_aircraft = false;
uniform vec3 fx_light_col[3];

varying vec3 v_mpos;
varying vec3 v_mnrm;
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

void vertex() {
	v_mpos = VERTEX;
	v_mnrm = NORMAL;
	v_wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	if (fracture_side != 0.0) {
		MODELVIEW_MATRIX[3].xy += fracture_offset(MODELVIEW_MATRIX[3].z, PROJECTION_MATRIX[1][1], VIEWPORT_SIZE.y);
	}
}

void fragment() {
	vec3 base_srgb = COLOR.rgb;
	float wear = clamp(COLOR.a, 0.0, 1.0);
	float metal_in = clamp(UV.x, 0.0, 1.0);
	float rough_in = clamp(UV.y, 0.06, 0.96);
	float flag = UV2.x;
	float tex_str = clamp(UV2.y, 0.0, 1.0);

	bool is_lamp = (flag > 0.50 && flag < 0.82);
	bool is_team = (flag > 0.18 && flag <= 0.50);
	bool is_lens = (flag >= 0.82);

	vec3 n = normalize(NORMAL);
	vec3 view_dir = normalize(VIEW);
	float ndv = max(dot(n, view_dir), 0.05);

	// 1. Self-Luminous Lamps / Plasma Coils / Furnace Cores
	if (is_lamp) {
		float core = pow(ndv, 0.65);
		vec3 glow_lin = pow(max(base_srgb, vec3(0.0)), vec3(2.2)) * (0.65 + 0.55 * core);
		float pwr = offline ? 0.06 : (emissive_boost * power_level);
		vec3 out_tm = aces_tonemap(glow_lin * pwr);
		if (OUTPUT_IS_SRGB) out_tm = pow(max(out_tm, vec3(0.0)), vec3(1.0 / 2.2));
		EMISSION = out_tm;
		ALBEDO = vec3(0.0);
		shadowable_light = vec3(0.0);
		sun_view = vec3(0.0, 1.0, 0.0);
	} else {
		// 2. Model-Space Triplanar Military Armor Texture + 3-Tap Gradient Bump
		vec3 mn_abs = abs(normalize(v_mnrm));
		vec3 tex_mul = vec3(1.0);
		float seam_ao = 1.0;
		float tex_h = 0.62;
		float panel_rough = 0.54;
		float wear_mask = 0.0;
		bool panels = has_panels && stage_scale > 0.0 && PROJECTION_MATRIX[3][3] == 0.0;
		if (tex_str > 0.02) {
			vec4 smp = triplanar_sample(v_mpos, mn_abs, tex_scale);
			tex_h = smp.a;
			// Neutral-centered modulation (keeps calibrated armor palette intact while etching crisp welds & seams)
			tex_mul = clamp(vec3(1.0) + (smp.rgb - vec3(0.55)) * 1.45 * tex_str, vec3(0.45), vec3(1.38));
			seam_ao = mix(1.0, smoothstep(0.14, 0.52, tex_h), 0.52 * tex_str);
			if (panels) {
				vec3 w = pow(mn_abs, vec3(6.0));
				w /= max(dot(w, vec3(1.0)), 0.001);
				vec3 p = v_mpos / (tex_scale * 1.4);
				vec4 sx = texture(panel_map, p.zy);
				vec4 sy = texture(panel_map, p.xz);
				vec4 sz = texture(panel_map, p.xy);
				vec4 panel = sx * w.x + sy * w.y + sz * w.z;
				vec2 dx = sx.rg * 2.0 - 1.0;
				vec2 dy = sy.rg * 2.0 - 1.0;
				vec2 dz = sz.rg * 2.0 - 1.0;
				vec3 relief = vec3(0.0, dx.y, dx.x) * w.x + vec3(dy.x, 0.0, dy.y) * w.y + vec3(dz, 0.0) * w.z;
				vec3 axis_n = normalize(v_mnrm);
				relief -= axis_n * dot(axis_n, relief);
				vec3 local_n = normalize(axis_n + relief * bump_strength * 1.65);
				n = normalize(mat3(VIEW_MATRIX) * MODEL_NORMAL_MATRIX * local_n);
				ndv = max(dot(n, view_dir), 0.05);
				seam_ao *= mix(0.46, 1.0, smoothstep(0.10, 0.49, panel.b));
				tex_mul *= 0.60 + 0.8 * panel.b;
				wear_mask = smoothstep(0.53, 0.82, panel.b);
				panel_rough = panel.a;
			} else if (bump_strength > 0.01) {
				float eps = 0.38;
				float hx = triplanar_sample(v_mpos + vec3(eps, 0.0, 0.0), mn_abs, tex_scale).a - tex_h;
				float hy = triplanar_sample(v_mpos + vec3(0.0, eps, 0.0), mn_abs, tex_scale).a - tex_h;
				float hz = triplanar_sample(v_mpos + vec3(0.0, 0.0, eps), mn_abs, tex_scale).a - tex_h;
				vec3 m_grad = vec3(hx, hy, hz);
				vec3 v_grad = mat3(VIEW_MATRIX) * mat3(MODEL_MATRIX) * m_grad;
				n = normalize(n - v_grad * (bump_strength * tex_str * 4.5));
				ndv = max(dot(n, view_dir), 0.05);
			}
		}

		// 3. Team Color Remap vs Metallic/Painted Steel Albedo
		vec3 alb_srgb = base_srgb * tex_mul;
		if (is_team) {
			float lum = dot(base_srgb, vec3(0.299, 0.587, 0.114));
			alb_srgb = house_color.rgb * (0.14 + lum * 0.96) * tex_mul;
		}
		// Mirrored unit markings on upper panels, with a dark keyline on pale paint.
		if (panels && insignia.z > 0.0 && v_mnrm.y > 0.55) {
			vec2 q = (vec2(v_mpos.x, abs(v_mpos.z)) - insignia.xy) / insignia.z;
			float line = abs(abs(q.x + abs(q.y) * 0.58) - 0.34);
			if (mark_style == 1) line = abs(abs(q.x) + abs(q.y) - 0.69);
			if (mark_style == 2) line = abs(q.x + abs(q.y) * 0.92);
			if (mark_style == 3) line = abs(q.x - q.y * 0.45 + 0.26 * sign(q.y));
			if (mark_style == 4) line = abs(abs(q.x) - 0.30);
			if (mark_style == 5) line = abs(length(q) - 0.60);
			if (mark_style == 6) line = abs(abs(q.x - q.y * 0.48) - 0.36);
			float outline = (1.0 - smoothstep(0.18, 0.25, line)) * (1.0 - smoothstep(0.82, 0.92, abs(q.y)));
			alb_srgb = mix(alb_srgb, vec3(0.045, 0.065, 0.10), outline * 0.88);
			float stamp = (1.0 - smoothstep(0.10, 0.16, line)) * (1.0 - smoothstep(0.74, 0.83, abs(q.y)));
			alb_srgb = mix(alb_srgb, (mark_style == 0 || mark_style == 6 ? vec3(0.96, 0.75, 0.28) : vec3(0.83, 0.94, 1.0)), stamp * seam_ao * 0.88);
		}
		if (offline) {
			alb_srgb *= 0.68;
		}
		vec3 base = pow(max(alb_srgb, vec3(0.0)), vec3(2.2));

		// Dual-phase military steel: matte anti-glare paint flats vs chipped bare-steel bevel edges!
		float edge_bare = smoothstep(0.32, 0.78, wear * (0.55 + 0.60 * smoothstep(0.28, 0.72, tex_h)));
		float eff_metal = clamp(is_team ? (metal_in * 0.45 + edge_bare * 0.45) : (metal_in + edge_bare * (1.0 - metal_in) * 0.62), 0.0, 1.0);
		float matte_floor = (1.0 - eff_metal) * 0.18;
		float rough = clamp(rough_in + matte_floor - edge_bare * 0.14 + (0.65 - tex_h) * 0.14, 0.14, 0.92);
		if (panels) {
			eff_metal = mix(eff_metal, 0.86, wear_mask * 0.76);
			rough = clamp(rough * 0.78 + (panel_rough - 0.5) * 0.48, 0.21, 0.86);
		}
		float alpha2 = rough * rough * rough * rough;

		bool in_stage = stage_scale > 0.0 && PROJECTION_MATRIX[3][3] == 0.0;
		mat3 view_to_map = mat3(INV_VIEW_MATRIX);
		float cloud = 1.0;
		if (in_stage) {
			cloud = stage_cloud_light((INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz, TIME);
		} else {
			view_to_map = world_to_map * view_to_map;
		}
		// Keep the dark armor readable after the map's Filmic exposure.
		if (in_stage) {
			float dark_paint = 1.0 - smoothstep(0.04, 0.38, max(base.r, max(base.g, base.b)));
			base += (0.26 + 0.20 * dark_paint) * (sqrt(base) - base);
		}
		vec3 map_n = normalize(view_to_map * n);
		vec3 map_v = normalize(view_to_map * view_dir);

		// 4. Key Sunlight + Grounded Cool Shadow Hemisphere + Height AO
		vec3 sun = in_stage ? stage_sun : normalize(light_directions[0]);
		float ndl = max(dot(map_n, sun), 0.0);
		vec3 sun_col = in_stage ? stage_sun_rgb : light_colors[0] * 0.96;

		float sky_factor = clamp(map_n.y * 0.5 + 0.5, 0.0, 1.0);
		vec3 hemi_shadow = mix(vec3(0.045, 0.052, 0.074), vec3(0.16, 0.19, 0.25), sky_factor);
		if (in_stage) hemi_shadow = mix(hemi_shadow, stage_ambient, 0.35);
		vec3 fill_sum = vec3(0.0);
		for (int i = 1; i < 3; i++) {
			fill_sum += light_colors[i] * max(dot(map_n, normalize(light_directions[i])), 0.0) * 0.15;
		}
		float ground_ao = mix(0.66, 1.0, smoothstep(0.0, 9.5, v_mpos.y));
		if (in_stage) {
			ground_ao = stage_aircraft ? 1.0 : mix(0.53, 1.0, smoothstep(0.0, 6.5, v_mpos.y));
			hemi_shadow += stage_ambient * (0.08 + 0.12 * sky_factor);
		}
		float diff_scale = 1.0 - eff_metal * 0.62;

		// 5. GGX Specular + Conductor-Tinted Outdoor Horizon IBL (zero white plastic wash!)
		vec3 half_v = normalize(sun + map_v);
		float ndh = max(dot(map_n, half_v), 0.0);
		float d_den = ndh * ndh * (alpha2 - 1.0) + 1.0;
		float ggx = alpha2 / (3.14159265 * d_den * d_den + 0.0002);
		float fresnel = pow(1.0 - ndv, 4.6);
		float f0_s = mix(0.04, 0.86, eff_metal);
		float F = f0_s + (1.0 - f0_s) * fresnel;
		float lit_gate = smoothstep(0.02, 0.22, ndl);
		float spec_val = min(1.6, ggx * ndl * F * mix(0.18, 0.52, eff_metal)) * lit_gate;
		float edge_glint = edge_bare * pow(ndh, 88.0) * 0.45 * lit_gate;
		vec3 spec_tint = mix(vec3(0.92, 0.95, 1.0), base * 1.48 + vec3(0.08), eff_metal * 0.86);

		// Outdoor horizon IBL sample
		vec3 axis = normalize(cross(sun, vec3(1.0, 0.0, 0.0)));
		vec3 ray = view_to_map * reflect(-view_dir, n);
		vec3 light_space = vec3(dot(ray, axis), dot(ray, cross(sun, axis)), dot(ray, sun));
		float horizon_band = smoothstep(-0.08, 0.45, ray.y);
		vec3 env_raw = texture(environment_map, light_space).rgb * mix(0.22, 1.05, horizon_band);
		vec3 env_metal = env_raw * (base * 1.65 + vec3(0.04)) * eff_metal * (0.28 + 0.42 * (1.0 - rough)) * seam_ao;
		vec3 env_paint = env_raw * (1.0 - eff_metal) * 0.045 * (1.0 - rough * 0.72) * fresnel;
		vec3 env_total = (env_metal + env_paint) * ground_ao;
		if (panels) {
			float polish = (1.0 - rough) * (0.32 + 0.68 * eff_metal);
			vec3 sky = mix(stage_ambient * 0.28, sun_col, smoothstep(-0.15, 0.36, ray.y));
			env_total += (env_raw * 0.19 + sky * 0.045) * polish * (0.48 + fresnel) * ground_ao * seam_ao;
			spec_val += pow(ndh, 34.0) * polish * 0.52 * lit_gate;
		}
		if (in_stage) {
			env_total += fresnel * (0.025 + 0.055 * eff_metal) * mix(stage_ambient, sun_col, 0.22) * ground_ao;
		}

		// Optical glass lens override
		if (is_lens) {
			float l_glint = pow(ndh, 64.0) * 1.6 * lit_gate;
			vec3 l_col = base * (0.35 + 0.65 * ndl) + vec3(0.75, 0.92, 1.0) * (l_glint + fresnel * 0.35);
			if (panels) l_col += env_raw * (0.16 + 0.70 * fresnel);
			vec3 out_l = aces_tonemap(l_col);
			if (OUTPUT_IS_SRGB) out_l = pow(max(out_l, vec3(0.0)), vec3(1.0 / 2.2));
			EMISSION = out_l;
			ALBEDO = vec3(0.0);
			shadowable_light = vec3(0.0);
			sun_view = vec3(0.0, 1.0, 0.0);
		} else {
			// 6. Real-Time Dynamic 3D FX Point Lights (Tesla arcs, railgun plasma, molten claw illuminate hull!)
			vec3 fx_add = vec3(0.0);
			if (!offline) {
				for (int li = 0; li < 3; li++) {
					if (li >= fx_light_count) break;
					vec4 light_data = in_stage ? stage_fx_pos_rad[li] : fx_light_pos_rad[li];
					vec3 lpos = light_data.xyz;
					float lrad = max(in_stage ? 0.001 : 1.0, light_data.w);
					vec3 lvec = lpos - v_wpos;
					float dist = length(lvec);
					float att = clamp(1.0 - dist / lrad, 0.0, 1.0);
					att = att * att;
					vec3 ldir_w = lvec / max(0.001, dist);
					vec3 ldir_v = normalize(mat3(VIEW_MATRIX) * ldir_w);
					float l_ndl = max(dot(n, ldir_v), 0.0);
					vec3 l_half = normalize(ldir_v + view_dir);
					float l_spec = pow(max(dot(n, l_half), 0.0), mix(18.0, 72.0, 1.0 - rough)) * mix(0.15, 0.75, eff_metal);
					fx_add += fx_light_col[li] * att * (base * diff_scale * l_ndl + spec_tint * l_spec) * seam_ao;
				}
			}

			vec3 shadow_base = base * diff_scale * (hemi_shadow + (in_stage ? stage_ambient : ambient_light) * 0.06 + fill_sum) * seam_ao * ground_ao;
			vec3 direct_lit = (base * diff_scale * sun_col * cloud * ndl * seam_ao + spec_tint * (spec_val + edge_glint) * sun_col) * ground_ao + env_total * 0.58;
			if (panels) shadow_base *= 0.66;
			vec3 indirect_lin = shadow_base + direct_lit * (panels ? 0.09 : occluded_light) + env_total * 0.42 + fx_add;
			vec3 full_lin = shadow_base + direct_lit + env_total * 0.42 + fx_add;

			if (panels) {
				// Use one RGB gain for bright paint so the panel lines retain contrast.
				indirect_lin = stage_highlights(indirect_lin, false);
				full_lin = stage_highlights(full_lin, false);
			}
			vec3 indirect_tm = aces_tonemap(indirect_lin * 1.06);
			vec3 full_tm = aces_tonemap(full_lin * 1.06);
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
