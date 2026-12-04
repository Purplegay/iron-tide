shader_type canvas_item;
render_mode unshaded, blend_add;
uniform float pixel_scale;
varying float amplitude;
void vertex() {
	// Approximate the 150-frame SAGE particle lifetime at 30 Hz.
	float age = fract(TIME / 5.0 + COLOR.b);
	vec2 tangent = COLOR.rg * 2.0 - 1.0;
	VERTEX += vec2(-tangent.y,tangent.x) * (COLOR.a + 0.5) * age * 150.0 * pixel_scale;
	amplitude = 0.2 * (1.0 - abs(2.0 * age - 1.0));
	COLOR = vec4(1.0);
}
void fragment() {
	// Add into the existing [-0.14,0.14] encoded displacement target.
	COLOR = vec4(texture(TEXTURE, UV).rgb * amplitude / 0.28, 1.0);
}
