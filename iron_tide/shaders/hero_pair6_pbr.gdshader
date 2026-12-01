shader_type canvas_item;
#include "res://shaders/mechanical_glow.gdshaderinc"
uniform vec4 house_color : source_color = vec4(0.22, 0.54, 1.0, 1.0);
uniform vec2 atlas_texel;
uniform bool active_glow = false;
uniform float phase = 0.0;
varying vec4 vertex_tint;
void vertex() { vertex_tint = COLOR; }

void fragment() {
	vec4 color = COLOR;
	if (distance(TEXTURE_PIXEL_SIZE, atlas_texel) < 0.000001) {
		vec3 rgb = color.rgb;
		float peak = max(max(rgb.r, rgb.g), rgb.b);
		vec3 hue = rgb / max(0.001, peak);
		// Pure crimson red channel remaps cleanly to owner house_color.
		// Pearl-white, graphite, champagne-gold/copper (g-b high), and cyan/amber lamps stay untouched!
		float paint = smoothstep(0.14, 0.28, hue.r - hue.g) * (1.0 - smoothstep(0.04, 0.15, hue.g - hue.b));
		paint *= smoothstep(0.08, 0.22, peak);
		float paint_spec = smoothstep(0.72, 0.96, peak) * 0.28;
		vec3 painted = house_color.rgb * (0.14 + peak * 0.86) + vec3(paint_spec);
		color.rgb = mix(rgb, painted, paint);

		// Live metallic specular sweep & rim glint on bright titanium / champagne-gold bevels
		vec2 tile_uv = fract(UV * 8.0);
		float sweep_pos = fract(phase * 0.22) * 2.4 - 0.7;
		float diag = tile_uv.x * 0.72 + tile_uv.y * 0.68;
		float sweep = exp(-pow((diag - sweep_pos) * 9.5, 2.0));
		float metal_mask = smoothstep(0.42, 0.82, peak) * (1.0 - smoothstep(0.0, 0.05, abs(rgb.b - rgb.r) - 0.35));
		float gold_mask = smoothstep(0.10, 0.26, hue.r - hue.b) * smoothstep(0.08, 0.22, hue.g - hue.b);
		vec3 glint_col = mix(vec3(0.88, 0.96, 1.0), vec3(1.0, 0.92, 0.64), gold_mask);
		color.rgb += glint_col * sweep * (0.14 * metal_mask + 0.26 * gold_mask) * color.a;

		// Vivid ice-cyan plasma core boost + smooth multi-tap soft bloom on railgun, drum, radiator & side strips
		vec3 emission = mechanical_emission(vec4(rgb, 1.0), false);
		float cyan_px = smoothstep(0.14, 0.34, rgb.b - rgb.r) * smoothstep(0.10, 0.28, rgb.g - rgb.r) * smoothstep(0.45, 0.78, peak);
		float lamp = max(max(max(emission.r, emission.g), emission.b), cyan_px);
		float pulse = (0.92 + 0.18 * sin(phase * 3.6)) * (active_glow ? 1.42 : 1.14);
		color.rgb += vec3(0.10, 0.42, 0.56) * cyan_px * pulse * 0.48 * color.a;
		color.rgb *= mix(1.0, min(1.38, pulse), lamp);

		vec2 h1 = TEXTURE_PIXEL_SIZE * 2.5;
		vec2 h2 = TEXTURE_PIXEL_SIZE * 5.0;
		color = mechanical_halo(
			texture(TEXTURE, UV + vec2(h1.x, 0.0)), texture(TEXTURE, UV - vec2(h1.x, 0.0)),
			texture(TEXTURE, UV + vec2(0.0, h1.y)), texture(TEXTURE, UV - vec2(0.0, h1.y)),
			color, pulse * (active_glow ? 1.75 : 1.12), vertex_tint.a, false);
		color = mechanical_halo(
			texture(TEXTURE, UV + vec2(h2.x, h2.y)), texture(TEXTURE, UV - vec2(h2.x, h2.y)),
			texture(TEXTURE, UV + vec2(h2.x, -h2.y)), texture(TEXTURE, UV - vec2(h2.x, -h2.y)),
			color, pulse * (active_glow ? 1.05 : 0.62), vertex_tint.a, false);
	}
	COLOR = color;
}
