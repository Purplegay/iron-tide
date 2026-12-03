shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, fog_disabled;

// Solid-color silhouette pass rendered exclusively into Ra3World3DStage's OUTLINE_MASK_LAYER SubViewport.
// The screen-space overlay extracts only the exterior border pixels, keeping 3D model interiors 100% untouched.
uniform vec4 outline_color : source_color = vec4(1.0, 0.85, 0.1, 1.0);

void fragment() {
	ALBEDO = outline_color.rgb;
}
