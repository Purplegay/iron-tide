shader_type canvas_item;
render_mode unshaded, blend_disabled;
uniform int pass_kind;
uniform sampler2D lower : filter_linear, repeat_disable;

void fragment() {
	vec2 d = TEXTURE_PIXEL_SIZE;
	vec3 rgb;
	if (pass_kind < 2) {
		rgb = (texture(TEXTURE, UV+d).rgb + texture(TEXTURE, UV-d).rgb
			+ texture(TEXTURE, UV+vec2(d.x,-d.y)).rgb + texture(TEXTURE, UV+vec2(-d.x,d.y)).rgb) * 0.25;
		if (pass_kind == 0) {
			rgb = pow(rgb, vec3(2.2));
			float l = dot(rgb,vec3(0.3));
			float h = max(l-0.11,0.0);
			rgb *= h*h/(l+0.0001);
		}
	} else if (pass_kind == 2) {
		rgb = texture(TEXTURE, UV).rgb + texture(lower, UV).rgb;
	} else {
		vec2 axis = pass_kind == 3 ? vec2(d.x,0.0) : vec2(0.0,d.y);
		rgb = texture(TEXTURE,UV).rgb * 252.0;
		rgb += (texture(TEXTURE,UV+axis*1.65).rgb+texture(TEXTURE,UV-axis*1.65).rgb)*120.0;
		rgb += (texture(TEXTURE,UV+axis*3.55).rgb+texture(TEXTURE,UV-axis*3.55).rgb)*10.0;
		rgb /= 512.0;
	}
	COLOR = vec4(rgb,1.0);
}
