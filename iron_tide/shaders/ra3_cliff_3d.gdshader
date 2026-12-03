shader_type spatial;
render_mode depth_draw_opaque, cull_back, diffuse_lambert, specular_schlick_ggx;
#include "res://shaders/ra3_ground_layers.gdshaderinc"

uniform sampler2D cliff_color : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D cliff_normal : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D cliff_spec : filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec2 terrain_span;
uniform bool yucatan_cap = false;
uniform bool ice_cap = false;
varying vec3 world_pos;
varying float local_height;
varying float upness;

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	local_height = VERTEX.y;
	upness = (MODEL_NORMAL_MATRIX * NORMAL).y;
}

void fragment() {
	vec4 rock = texture(cliff_color, UV);
	// ObjectsTerrain.fx uses DEFAULT_ALPHATEST_THRESHOLD and a separate specular mask.
	if (rock.a < 96.0 / 255.0) {
		discard;
	}
	float mask = texture(cliff_spec, UV).r;
	vec3 detail = texture(cliff_normal, UV).rgb;
	vec3 base = rock.rgb;
	float ao = 1.0;
	// Yucatan meshes have their local origin on the lip. Never project grass down the wall.
	float cap = smoothstep(-0.52, -0.04, local_height) * smoothstep(0.46, 0.88, upness);
	// Keep raised stones and the neutral stone flecks painted into these two ochre atlases.
	cap *= 1.0 - smoothstep(0.03, 0.105, local_height);
	float ochre = (min(rock.r, rock.g) - rock.b) / max(0.001, max(rock.r, rock.g));
	if (ice_cap) {
		// Blend only the upward snow lip. Preserve exposed stone and the vertical ice face.
		cap = smoothstep(-0.28, -0.04, local_height) * smoothstep(0.76, 0.96, upness)
			* (1.0 - smoothstep(0.03, 0.12, local_height)) * smoothstep(0.28, 0.62, min(rock.r, min(rock.g, rock.b)));
	} else {
		cap *= yucatan_cap ? smoothstep(0.10, 0.35, ochre) : 0.0;
	}
	if (cap > 0.001) {
		vec2 ground_uv = world_pos.xz / terrain_span + vec2(0.5);
		vec4 ground;
		vec3 grass_normal;
		float ground_ao, steep;
		// The heightfield below the overhang can already be vertical. Keep the cap planar.
		ground_layers(ground_uv, world_pos, false, ground, grass_normal, ground_ao, steep);
		float weight = cap;
		base = mix(base, ground.rgb, weight);
		mask = mix(mask, ground.a, weight);
		ao = mix(1.0, ground_ao, weight * (1.0 - smoothstep(0.18, 0.65, steep)));
		// Rotate the terrain normal from the world-aligned ground frame into the mesh frame.
		vec3 axis = mat3(VIEW_MATRIX) * vec3(1.0, 0.0, 0.0);
		vec3 tx = normalize(axis - NORMAL * dot(NORMAL, axis));
		vec2 slope = grass_normal.xy * 2.0 - 1.0;
		vec3 delta = tx * slope.x + cross(NORMAL, tx) * slope.y;
		detail.xy = mix(detail.xy, vec2(dot(delta, TANGENT), dot(delta, BINORMAL)) * 0.5 + 0.5, weight);
	}
	ALBEDO = ground_weather(base, world_pos, TIME);
	NORMAL_MAP = detail;
	NORMAL_MAP_DEPTH = mix(1.0, normal_strength, cap);
	AO = ao;
	ROUGHNESS = mix(0.96, 0.46, mask);
	METALLIC = 0.0;
	SPECULAR = clamp(mask * 0.55, 0.0, 0.45);
}
