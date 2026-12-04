shader_type canvas_item;
render_mode unshaded, blend_add;
void fragment() {
	// HotSpringsWake wavefront. Convert radial SAGE distance to signed target units.
	float r = length(UV - 0.5) * 160.0;
	float travel = mod(r - 12.5 - TIME * 27.5, 24.0);
	float ring = exp(-pow(abs(travel - 12.0) * 0.42, 2.0));
	float fade = smoothstep(0.0,12.5,r) * (1.0-smoothstep(30.0,80.0,r));
	COLOR = vec4(vec3(ring * fade * 0.054),1.0);
}
