// xy = impact center, z = seconds since onset, w = coordinate units per map pixel.
uniform int implosion_count = 0;
uniform vec4 implosions[4];

// A damped radial wave packet. Return height and its spatial gradient together.
vec3 implosion_wave(vec2 p) {
	vec3 field = vec3(0.0);
	for (int i = 0; i < 4; i++) {
		if (i >= implosion_count) break;
		vec4 src = implosions[i];
		vec2 offset = (p - src.xy) / max(src.w, 0.00001);
		float r = length(offset);
		float t = src.z;
		float front = 18.0 + 82.5 * t;
		if (r > front + 180.0) continue;
		float x = r - front;
		float phase = x * 0.043;
		float envelope = exp(-x*x/15000.0 - 0.19*t) * smoothstep(0.0,0.28,t) * (1.0-smoothstep(6.8,8.0,t));
		float amplitude = 16.0 * envelope;
		float slope = amplitude * (0.043*cos(phase) - x/7500.0*sin(phase));
		field += vec3(src.w * amplitude * sin(phase), slope * offset / max(1.0,r));
	}
	return field;
}
