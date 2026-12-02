shader_type spatial;
render_mode ambient_light_disabled, specular_disabled, cull_disabled;

// Real-Time 3D Hero Vehicle Rolled-Steel Military PBR Shader (modeled on RA3 3D pipeline):
// - Model-space triplanar AI armor texture (welds, bolts, panel seams) + live 3-tap gradient normal bump
// - Matte anti-glare military paint flats vs chipped bare-steel bevel edges (ZERO plastic clearcoat!)
// - Conductor-tinted outdoor battlefield horizon IBL + real directional self-shadowing
// - Up to 3 real-time 3D dynamic FX point lights (Tesla arcs, railgun plasma, molten furnace, thrusters!)
// - ACES Filmic tonemapping
uniform sampler2D armor_tex : filter_linear_mipmap_anisotropic, repeat_enable;
uniform samplerCube environment_map : filter_linear;
uniform vec4 house_color : source_color = vec4(0.34, 0.66, 1.0, 1.0);
uniform float tex_scale = 24.0;
uniform float bump_strength = 0.55;
uniform float emissive_boost = 2.2;
uniform float power_level = 1.0;
uniform bool offline = false;
uniform mat3 world_to_map;
uniform vec3 ambient_light;
uniform vec3 light_directions[3];
uniform vec3 light_colors[3];
uniform float occluded_light = 0.22;

// Real-time 3D dynamic FX point lights in model-world space (glows reflect authentically on hull steel!)
uniform int fx_light_count = 0;
uniform vec4 fx_light_pos_rad[3];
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
		if (tex_str > 0.02) {
			vec4 smp = triplanar_sample(v_mpos, mn_abs, tex_scale);
			tex_h = smp.a;
			// Neutral-centered modulation (keeps calibrated armor palette intact while etching crisp welds & seams)
			tex_mul = clamp(vec3(1.0) + (smp.rgb - vec3(0.55)) * 1.45 * tex_str, vec3(0.45), vec3(1.38));
			seam_ao = mix(1.0, smoothstep(0.14, 0.52, tex_h), 0.52 * tex_str);
			if (bump_strength > 0.01) {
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
		if (offline) {
			alb_srgb *= 0.68;
		}
		vec3 base = pow(max(alb_srgb, vec3(0.0)), vec3(2.2));

		// Dual-phase military steel: matte anti-glare paint flats vs chipped bare-steel bevel edges!
		float edge_bare = smoothstep(0.32, 0.78, wear * (0.55 + 0.60 * smoothstep(0.28, 0.72, tex_h)));
		float eff_metal = clamp(is_team ? (metal_in * 0.45 + edge_bare * 0.45) : (metal_in + edge_bare * (1.0 - metal_in) * 0.62), 0.0, 1.0);
		float matte_floor = (1.0 - eff_metal) * 0.18;
		float rough = clamp(rough_in + matte_floor - edge_bare * 0.14 + (0.65 - tex_h) * 0.14, 0.14, 0.92);
		float alpha2 = rough * rough * rough * rough;

		mat3 view_to_map = world_to_map * mat3(INV_VIEW_MATRIX);
		vec3 map_n = normalize(view_to_map * n);
		vec3 map_v = normalize(view_to_map * view_dir);

		// 4. Key Sunlight + Grounded Cool Shadow Hemisphere + Height AO
		vec3 sun = normalize(light_directions[0]);
		float ndl = max(dot(map_n, sun), 0.0);
		vec3 sun_col = light_colors[0] * 0.96;

		float sky_factor = clamp(map_n.y * 0.5 + 0.5, 0.0, 1.0);
		vec3 hemi_shadow = mix(vec3(0.045, 0.052, 0.074), vec3(0.16, 0.19, 0.25), sky_factor);
		vec3 fill_sum = vec3(0.0);
		for (int i = 1; i < 3; i++) {
			fill_sum += light_colors[i] * max(dot(map_n, normalize(light_directions[i])), 0.0) * 0.15;
		}
		float ground_ao = mix(0.66, 1.0, smoothstep(0.0, 9.5, v_mpos.y));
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

		// Optical glass lens override
		if (is_lens) {
			float l_glint = pow(ndh, 64.0) * 1.6 * lit_gate;
			vec3 l_col = base * (0.35 + 0.65 * ndl) + vec3(0.75, 0.92, 1.0) * (l_glint + fresnel * 0.35);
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
					vec3 lpos = fx_light_pos_rad[li].xyz;
					float lrad = max(1.0, fx_light_pos_rad[li].w);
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

			vec3 shadow_base = base * diff_scale * (hemi_shadow + ambient_light * 0.06 + fill_sum) * seam_ao * ground_ao;
			vec3 direct_lit = (base * diff_scale * sun_col * ndl * seam_ao + spec_tint * (spec_val + edge_glint) * sun_col) * ground_ao + env_total * 0.58;
			vec3 indirect_lin = shadow_base + direct_lit * occluded_light + env_total * 0.42 + fx_add;
			vec3 full_lin = shadow_base + direct_lit + env_total * 0.42 + fx_add;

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
}

void light() {
	if (LIGHT_IS_DIRECTIONAL && dot(LIGHT, sun_view) > 0.995) {
		DIFFUSE_LIGHT += shadowable_light * ATTENUATION;
	}
}
