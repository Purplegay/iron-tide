shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never;

// One mesh per outlet. Use the model's native clock so pause and speed match the unit.
uniform sampler2D sprite : repeat_disable;
uniform sampler2D distortion : repeat_enable;
uniform bool vent;
uniform float clock_frames;
uniform float seed;
varying float fade;
varying float life_fraction;

float noise1(float k) {
	return fract(sin(k * 17.17 + 2.63) * 4375.73);
}

void vertex() {
	float index = float(VERTEX_ID / 6);
	float burst = floor(index / (vent ? 4.0 : 3.0));
	float period = vent ? 10.0 : 12.0;
	float elapsed = clock_frames - burst * (vent ? 1.0 : 2.0);
	float key = index + seed + floor(elapsed / period) * 47.0;
	float life = 5.0 + noise1(key) * 5.0;
	float age = mod(elapsed, period);
	float f = clamp(age / life, 0.0, 1.0);
	life_fraction = f;
	float peak = vent ? 0.15 : 0.2;
	fade = elapsed < 0.0 ? 0.0 : min(f / peak, (1.0-f)/(1.0-peak));
	float size = mix(5.0,10.0,noise1(key+2.0)) - age * mix(0.1,0.15,noise1(key+3.0));
	vec3 offset = vec3(-age, age * 3.0, 0.0);
	if (vent) {
		float damp = mix(0.85,0.99,noise1(key+4.0));
		offset = vec3(-2.0 - mix(2.0,4.0,noise1(key+3.0)) * (1.0-pow(damp,age))/(1.0-damp), -2.0, 0.0);
		size = 20.0 + age;
	}
	float angle = mix(-7.0,7.0,noise1(key+5.0));
	vec2 corner = mat2(vec2(cos(angle),sin(angle)),vec2(-sin(angle),cos(angle))) * VERTEX.xy;
	vec4 center = MODELVIEW_MATRIX * vec4(offset,1.0);
	center.xy += corner * size * length(MODEL_MATRIX[0].xyz);
	POSITION = PROJECTION_MATRIX * center;
}

void fragment() {
	vec2 shift = texture(distortion, UV + vec2(0.1,vent ? 0.1 : 0.07) * life_fraction).rg - vec2(0.5);
	vec4 texel = texture(sprite,UV + shift * (vent ? 0.1 : 0.25));
	float brightness = max(texel.r,max(texel.g,texel.b));
	vec3 tint = vent ? vec3(0.722,0.643,0.478) : vec3(0.733,0.675,0.584);
	ALBEDO = texel.rgb * tint * (vent ? 0.34 : 1.65);
	ALPHA = texel.a * smoothstep(0.07,0.46,brightness) * fade;
}
