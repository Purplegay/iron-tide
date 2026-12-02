shader_type canvas_item;
render_mode blend_add, unshaded;

// 1:1 Godot port of EA C&C4 Tiberian Twilight Shaders/Laser.fx:
//   Output.Color = tex2D(Texture1, UV0) * tex2D(Texture2, UV1);
//   Output.Color.xyz *= ColorEmissive;
//   Output.Color.w *= Opacity;
//   SrcBlend = SrcAlpha; DestBlend = One; (blend_add)
uniform sampler2D tex1 : filter_linear, repeat_enable;
uniform sampler2D tex2 : filter_linear, repeat_enable;
uniform float v_tile1 = 0.8;
uniform float v_tile2 = 0.25;
uniform float v_scroll1 = 0.0;
uniform float v_scroll2 = -1.6;
uniform float elapsed = 0.0;
uniform float opacity = 1.0;
uniform float emissive = 1.35;
uniform vec4 tint : source_color = vec4(1.0, 1.0, 1.0, 1.0);

void fragment() {
	// Quad UV: UV.x runs along beam length (0=muzzle -> 1=target), UV.y spans beam width (0..1).
	// Native C&C4 laser strips are 64x256 vertical (U=across beam, V=along beam).
	vec2 uv1 = vec2(clamp(UV.y, 0.01, 0.99), UV.x * v_tile1 + elapsed * v_scroll1);
	vec2 uv2 = vec2(clamp(UV.y, 0.01, 0.99), UV.x * v_tile2 + elapsed * v_scroll2);
	vec4 c1 = texture(tex1, uv1);
	vec4 c2 = texture(tex2, uv2);
	float end_fade = smoothstep(0.0, 0.02, UV.x) * smoothstep(1.0, 0.96, UV.x);
	// Pure EA Laser.fx multiplication preserving FXGDILaser's deep cobalt-blue halo & crisp core
	vec4 prod = c1 * c2;
	float luma = max(prod.r, max(prod.g, prod.b));
	float lum_mask = smoothstep(0.02, 0.10, luma);
	vec3 rgb = prod.rgb * tint.rgb * emissive * end_fade * opacity * lum_mask;
	float a = clamp(prod.a * opacity * tint.a * end_fade * lum_mask, 0.0, 1.0);
	COLOR = vec4(rgb, a);
}
