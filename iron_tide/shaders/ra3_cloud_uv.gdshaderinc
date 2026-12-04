// WorldPositionMultiplier_XYZZ and CurrentOffsetUV in Uprising Common.fxh.
// Disabled for model previews and other stages that have no retail map binding.
uniform vec4 retail_cloud_basis = vec4(0.0);
uniform vec2 retail_cloud_origin = vec2(0.0);

vec2 retail_cloud_uv(vec3 pos, float seconds) {
	if (retail_cloud_basis.x == 0.0) {
		return pos.xz / 140.0 + seconds * 0.007 * vec2(1.0, 0.65);
	}
	return retail_cloud_origin + pos.xz * retail_cloud_basis.xy
		- pos.y * retail_cloud_basis.zw + fract(seconds * vec2(-0.03, -0.02));
}
