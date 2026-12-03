// Shared by perspective battle models. Cloud UVs follow ra3_ground_layers.gdshaderinc.
uniform vec3 stage_ambient;
uniform sampler2D stage_cloud : hint_default_white, filter_linear_mipmap, repeat_enable;

float stage_cloud_light(vec2 world_xz, float time_sec) {
	vec2 uv = world_xz / 140.0 + time_sec * 0.007 * vec2(1.0, 0.65);
	return pow(texture(stage_cloud, uv).r, 2.2);
}

// Keep midtones intact. Most of the highlight roll-off uses a single RGB gain
// so bright team paint and colored metal reflections retain their hue.
vec3 stage_highlights(vec3 rgb, bool ra3_building) {
	float knee = ra3_building ? 0.50 : 0.40;
	float headroom = ra3_building ? 0.50 : 0.275;
	vec3 excess = max(rgb - knee, vec3(0.0));
	vec3 mapped = min(rgb, vec3(knee)) + excess / (1.0 + excess / headroom);
	float peak = max(rgb.r, max(rgb.g, rgb.b));
	float mapped_peak = max(mapped.r, max(mapped.g, mapped.b));
	float gain = peak > knee ? mapped_peak / peak : 1.0;
	return mix(mapped, rgb * gain, 0.80);
}
