shader_type canvas_item;
render_mode blend_add, unshaded;

// Additive C&C4 flipbook & muzzle flash shader (black background becomes transparent light).
uniform vec4 tint : source_color = vec4(1.0, 1.0, 1.0, 1.0);
uniform float boost = 1.25;

void fragment() {
	vec4 tex = texture(TEXTURE, UV);
	float alpha_fade = COLOR.a * tint.a;
	float luma = max(max(tex.r, tex.g), tex.b);
	// Clip dark/black compression noise in EA additive PNGs so zero black edges ever bleed onto terrain
	float lum_mask = smoothstep(0.035, 0.16, luma);
	float key = min(tex.a, lum_mask);
	vec3 rgb = tex.rgb * COLOR.rgb * tint.rgb * boost * alpha_fade * key;
	float a = clamp(key * alpha_fade, 0.0, 1.0);
	COLOR = vec4(rgb, a);
}
