// Water.TransparentWaterDepth and Water.MinWaterOpacity are per-map bindings.
// Linear interpolation is IronTide's adaptation. The exported red channel is depth / 115.
uniform float transparent_water_depth = 3.0;
uniform float min_water_opacity = 1.0;

float map_water_opacity(float depth) {
	if (transparent_water_depth <= 0.0) {
		return 1.0;
	}
	return mix(min_water_opacity, 1.0, clamp(depth * 115.0 / transparent_water_depth, 0.0, 1.0));
}
