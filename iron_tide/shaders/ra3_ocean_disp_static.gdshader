shader_type canvas_item;
render_mode unshaded, blend_disabled;

// 1:1 port of EA Red Alert 3: Uprising OceanDisplacement.fx -> PS_StaticDisplacement.
// Samples Texture:Octave3_NRM Alpha channel (wave height field) at +/-75 degrees divergence.
// Encodes signed displacement in [-0.14, +0.14] across full [0, 1] range for maximum precision.

uniform sampler2D octave_nrm : filter_linear_mipmap, repeat_enable;
uniform vec2 disp_origin_xz = vec2(-90.0, -90.0);
uniform float disp_span_world = 180.0;
uniform float sage_units_per_3d = 10.0;

void fragment() {
	vec2 world_xz = disp_origin_xz + UV * disp_span_world;
	// Godot (x, z) -> SAGE (wx, wy) = (x * 10, -z * 10)
	vec2 wp_sage = vec2(world_xz.x * sage_units_per_3d, -world_xz.y * sage_units_per_3d);

	// EA OceanDisplacement.fx: StaticDispDivergenceAngle = 75, StaticDispScalar = 2, Speed = Time * 45
	const float c75 = 0.25881905;
	const float s75 = 0.96592583;
	mat2 rot75 = mat2(vec2(c75, s75), vec2(-s75, c75));
	mat2 rot75_t = mat2(vec2(c75, -s75), vec2(s75, c75));

	vec2 scaled = wp_sage * 2.0;
	float spd = TIME * 45.0;
	vec2 uv_a = (rot75 * scaled + vec2(spd, 0.0)) / 2000.0;
	vec2 uv_b = (rot75_t * scaled + vec2(spd, 0.0)) / 2000.0;

	// Combine EA StaticDisplacement (Octave3_NRM.a) with ocean swell energy matching
	// retail renderWaterDisplacement ambient wave particles before BlurU + BlurV.
	float sd = (texture(octave_nrm, uv_a).a * 2.0 - 1.0) + (texture(octave_nrm, uv_b).a * 2.0 - 1.0);
	vec2 uv_swell_a = (rot75 * (wp_sage * 0.85) + vec2(TIME * 26.0, -TIME * 11.0)) / 2000.0;
	vec2 uv_swell_b = (rot75_t * (wp_sage * 0.72) + vec2(TIME * 19.0, TIME * 15.0)) / 2000.0;
	float swell = (texture(octave_nrm, uv_swell_a).a * 2.0 - 1.0) + (texture(octave_nrm, uv_swell_b).a * 2.0 - 1.0);
	float disp = sd * 0.055 + swell * 0.045;

	// Full-range encoding: [-0.14, +0.14] -> [0, 1]
	float enc = clamp(disp / 0.14 * 0.5 + 0.5, 0.0, 1.0);
	COLOR = vec4(enc, enc, enc, 1.0);
}
