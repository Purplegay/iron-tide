shader_type canvas_item;
render_mode unshaded, blend_mul;

// Stream.fx technique 0 uses zero and inverse source color.
uniform float seconds;
varying float fade;
void vertex() {
	fade = COLOR.a;
}
void fragment() {
	vec3 a = texture(TEXTURE, UV + vec2(seconds)).rgb;
	vec3 b = texture(TEXTURE, UV * 0.5 + vec2(-seconds, seconds)).rgb;
	vec3 mask = pow(clamp(a * b, vec3(0.0), vec3(1.0)), vec3(2.2));
	COLOR = vec4(vec3(1.0) - mask * fade, 1.0);
}
