shader_type canvas_item;
render_mode unshaded;
uniform sampler2D background : hint_screen_texture, repeat_disable, filter_linear;
uniform float columns = 1.0;
uniform float frames = 1.0;
uniform float frame = 0.0;
varying vec4 tint;

void vertex() {
	tint = COLOR;
}

void fragment() {
	// RA3 passes a full sprite sheet. GDI submits a frame region directly.
	float cell = floor(mod(frame, frames));
	vec2 uv = (UV + vec2(mod(cell, columns), floor(cell / columns))) / columns;
	vec4 sample_n = texture(TEXTURE, uv);
	vec3 bump = sample_n.rgb * 2.0 - 1.0;
	vec2 gradient = bump.xy / max(length(bump), 0.001);
	vec2 strength = clamp(tint.rg, vec2(0.0), vec2(1.0)) * 2.0 - 1.0;
	float coverage = clamp(sample_n.a * tint.a, 0.0, 1.0);
	// Both PostFX_Distortion.fx versions specify maxOffset = 0.08.
	vec2 shift = gradient * strength * coverage * 0.08;
	if (dot(shift, shift) < 1e-12) { discard; }
	COLOR = vec4(texture(background, SCREEN_UV + shift).rgb, 1.0);
}
