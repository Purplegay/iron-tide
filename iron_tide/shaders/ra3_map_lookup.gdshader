shader_type canvas_item;
render_mode unshaded;

// D3D volume lookup on the resolved battle color. Each lossless strip row-group
// is one B slice; bilinear filtering supplies R and G, then interpolate B.
uniform sampler2D lookup_strip : filter_linear, repeat_disable;
uniform float edge = 32.0;
uniform float blend_factor = 0.0;
uniform float exposure_ev = 0.0;

void fragment() {
	vec4 scene = COLOR;
	scene.rgb *= exp2(-exposure_ev / 2.2);
	if (blend_factor > 0.0) {
		vec3 p = clamp(scene.rgb * edge - 0.5, vec3(0.0), vec3(edge - 1.0));
		vec2 size = vec2(edge, edge * edge);
		vec2 uv = (p.xy + 0.5 + vec2(0.0, floor(p.z) * edge)) / size;
		vec3 a = texture(lookup_strip, uv).rgb;
		vec3 b = texture(lookup_strip, uv + vec2(0.0, 1.0 / edge)).rgb;
		scene.rgb = mix(scene.rgb, mix(a, b, fract(p.z)), blend_factor);
	}
	COLOR = scene;
}
