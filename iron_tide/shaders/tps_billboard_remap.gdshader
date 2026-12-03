shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_opaque;

uniform sampler2D tex : source_color, filter_nearest, repeat_disable;
uniform vec4 region_uv = vec4(0.0, 0.0, 1.0, 1.0); // (u0, v0, du, dv)
uniform vec4 house_color : source_color = vec4(0.34117647, 0.65882353, 1.0, 1.0);
uniform float remap_enabled = 0.0;
uniform float hit_flash = 0.0;
uniform float tint_alpha = 1.0;
uniform vec3 ambient_tint : source_color = vec3(0.98, 0.98, 0.98);
uniform float billboard_y = 1.0;
uniform float strip_pure_black = 0.0;
uniform vec2 quad_offset = vec2(0.0, 0.0);

vec3 linear_to_srgb_approx(vec3 lin) {
	vec3 c = max(lin, vec3(0.0));
	return mix(c * 12.92, 1.055 * pow(c, vec3(1.0 / 2.4)) - 0.055, step(vec3(0.0031308), c));
}

vec3 srgb_to_linear_approx(vec3 srgb) {
	vec3 c = max(srgb, vec3(0.0));
	return mix(c / 12.92, pow((c + 0.055) / 1.055, vec3(2.4)), step(vec3(0.04045), c));
}

void vertex() {
	if (billboard_y > 0.5) {
		vec3 cam_forward = normalize(vec3(INV_VIEW_MATRIX[2].x, 0.0, INV_VIEW_MATRIX[2].z));
		vec3 up = vec3(0.0, 1.0, 0.0);
		vec3 right = normalize(cross(up, cam_forward));
		vec3 scale_vec = vec3(
			length(MODEL_MATRIX[0].xyz),
			length(MODEL_MATRIX[1].xyz),
			length(MODEL_MATRIX[2].xyz)
		);
		mat4 bb = mat4(
			vec4(right * scale_vec.x, 0.0),
			vec4(up * scale_vec.y, 0.0),
			vec4(cam_forward * scale_vec.z, 0.0),
			MODEL_MATRIX[3] + vec4(right * quad_offset.x + up * quad_offset.y, 0.0)
		);
		MODELVIEW_MATRIX = VIEW_MATRIX * bb;
	}
}

void fragment() {
	vec2 uv = region_uv.xy + UV * region_uv.zw;
	vec4 c = texture(tex, uv);
	if (c.a < 0.35) {
		discard;
	}
	// Strip RA2 infantry SHP baked palette-index-1 pure-black ground shadow pixels
	// (real boots/outlines use >= 12/255 dark gray); 3D billboard already has shadow_mesh.
	if (strip_pure_black > 0.5 && max(c.r, max(c.g, c.b)) < 0.002) {
		discard;
	}
	vec3 rgb = c.rgb;
	if (remap_enabled > 0.5) {
		// 与主战场 house_remap.gdshader 同源：在 sRGB 空间按归一化方向精准匹配烘焙盟军蓝 #57a8ff 16 级房色阶
		vec3 srgb = linear_to_srgb_approx(rgb);
		vec3 base_srgb = vec3(0.3411764706, 0.6588235294, 1.0);
		float bb = dot(base_srgb, base_srgb);
		vec3 bn = base_srgb * inversesqrt(bb);
		float slen = length(srgb);
		if (slen > 0.08) {
			float sim = dot(srgb / slen, bn);
			if (sim >= 0.992) {
				float lv = clamp(dot(srgb, base_srgb) / bb, 0.0, 1.0);
				vec3 target_srgb = linear_to_srgb_approx(house_color.rgb);
				rgb = srgb_to_linear_approx(clamp(target_srgb * lv, vec3(0.0), vec3(1.0)));
			}
		}
	}
	rgb *= ambient_tint;
	rgb = mix(rgb, vec3(1.0, 0.52, 0.30), clamp(hit_flash, 0.0, 1.0) * 0.32);
	ALBEDO = rgb;
	ALPHA = c.a * tint_alpha;
}
