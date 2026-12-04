shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled;

uniform sampler2D base_tex : filter_linear_mipmap, repeat_enable;
uniform sampler2D second_tex : filter_linear_mipmap, repeat_enable;
uniform vec4 coord0;
uniform vec4 coord1;
uniform vec3 tint;
uniform float opacity;
uniform float edge_fade;
uniform float second_gain;
uniform float age;

void fragment() {
	vec4 texel = texture(base_tex, UV * coord0.xy + age * coord0.zw);
	vec3 rgb = pow(texel.rgb, vec3(2.2)) * COLOR.rgb * tint;
	if (second_gain > 0.0) {
		vec3 second = texture(second_tex, UV2 * coord1.xy + age * coord1.zw).rgb;
		rgb *= pow(second, vec3(2.2)) * second_gain;
	}
	if (edge_fade > 0.0) {
		rgb *= smoothstep(0.0, edge_fade, abs(dot(normalize(NORMAL), VIEW)));
	}
	float alpha = opacity;
	if (OUTPUT_IS_SRGB) {
		rgb = pow(max(rgb, vec3(0.0)), vec3(1.0 / 2.2));
	}
	vec3 energy = rgb * alpha;
	float peak = max(energy.r, max(energy.g, energy.b));
	if (peak < 0.015) { discard; }
	float out_alpha = clamp(peak, 0.0, 1.0);
	ALBEDO = energy / max(out_alpha, 0.0001);
	ALPHA = out_alpha;
}
