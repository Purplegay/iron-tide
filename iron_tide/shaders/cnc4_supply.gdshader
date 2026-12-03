shader_type spatial;
render_mode cull_disabled;
uniform sampler2D paint : source_color, filter_linear_mipmap;
uniform sampler2D normal_tex : hint_normal, filter_linear_mipmap;
uniform sampler2D surface_tex : filter_linear_mipmap;
uniform sampler2D fill_a : repeat_enable;
uniform sampler2D fill_b : repeat_enable;
uniform vec3 emission_tint;
void fragment() {
	vec4 base = texture(paint,UV);
	vec3 surface = texture(surface_tex,UV).rgb;
	NORMAL_MAP = texture(normal_tex,UV).rgb;
	SPECULAR = surface.r;
	ROUGHNESS = 0.32;
	vec3 fills = texture(fill_a,UV+SCREEN_UV+TIME*vec2(0.06,0.025)).rgb * texture(fill_b,UV+SCREEN_UV-TIME*vec2(0.075,0.04)).rgb;
	float mask = length(emission_tint)>0.0 ? surface.b : 0.0;
	ALBEDO = base.rgb*(1.0-mask);
	EMISSION = emission_tint*base.rgb*(20.0*sin(TIME*6.0)+25.0)*fills*mask;
}

