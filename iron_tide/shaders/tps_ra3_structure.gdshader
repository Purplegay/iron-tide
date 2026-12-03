shader_type spatial;
render_mode cull_back, depth_draw_opaque;
#define PASSIVE_STAGE_MESH
#include "res://shaders/stage_status.gdshaderinc"

uniform sampler2D diffuse_map : source_color, filter_linear_mipmap_anisotropic;
uniform sampler2D normal_map : hint_normal, filter_linear_mipmap_anisotropic;
uniform sampler2D surface_map : filter_linear_mipmap_anisotropic;
uniform sampler2D damaged_map : source_color, filter_linear_mipmap_anisotropic;
uniform bool has_normal = false;
uniform bool has_surface = false;
uniform bool has_damaged = false;
uniform bool use_alpha_scissor = false;
uniform float alpha_scissor_threshold = 0.45;
uniform bool use_alpha_house_mask = false;
uniform vec4 house_color : source_color = vec4(1.0, 0.36, 0.29, 1.0);
uniform float powered_mult = 1.0;
uniform float hit_flash = 0.0;
uniform float damage_ratio = 0.0;
uniform float build_progress = 1.0;
uniform float build_base_y = 0.0;
uniform float build_height = 3.0;
uniform bool clip_below_base = false;
uniform vec3 build_glow_color : source_color = vec3(1.0, 0.68, 0.24);

varying float v_world_y;

void vertex() {
	v_world_y = (MODEL_MATRIX * vec4(VERTEX, 1.0)).y;
	if (fracture_side != 0.0) {
		MODELVIEW_MATRIX[3].xy += fracture_offset(MODELVIEW_MATRIX[3].z, PROJECTION_MATRIX[1][1], VIEWPORT_SIZE.y);
	}
}

void fragment() {
	if (clip_below_base && v_world_y < build_base_y - 0.02) {
		discard;
	}
	float build_edge = 0.0;
	if (build_progress < 0.999) {
		float h_norm = clamp((v_world_y - build_base_y) / max(0.05, build_height), 0.0, 1.0);
		if (h_norm > build_progress) {
			discard;
		}
		build_edge = smoothstep(0.16, 0.0, build_progress - h_norm);
	}
	vec4 diff = texture(diffuse_map, UV);
	if (use_alpha_scissor && !use_alpha_house_mask && diff.a < alpha_scissor_threshold) {
		discard;
	}
	// RA3 原版非 PBR 漫反射贴图在线性空间均值仅 ~0.06~0.09，按 Filmic 光照基线温和提亮
	vec3 base = clamp(pow(max(diff.rgb, vec3(0.0001)), vec3(0.84)) * 1.15, vec3(0.0), vec3(1.0));
	vec3 surf = has_surface ? texture(surface_map, UV).rgb : vec3(use_alpha_house_mask ? 0.22 : 0.35, 0.0, 0.0);
	// RA3 建筑 SpecMap.b 或 Infantry.fx 漫反射 Alpha 通道为阵营色遮罩
	float house_mask = use_alpha_house_mask ? diff.a : surf.b;
	vec3 col = clamp(base * mix(vec3(1.0), house_color.rgb * (use_alpha_house_mask ? 1.65 : 1.75), house_mask), vec3(0.0), vec3(1.0));
	col *= powered_mult;

	// 原版 RA3 建筑战损焦裂与破洞退化（DamagedTexture: SBBuilding_Holes / ABBuilding_Holes）
	float dmg = use_alpha_house_mask ? 0.0 : clamp(damage_ratio, 0.0, 1.0);
	float ember_edge = 0.0;
	if (dmg > 0.02) {
		vec4 holes = has_damaged ? texture(damaged_map, UV * 2.15) : vec4(0.5, 0.5, 0.5, 0.5);
		float hole_luma = dot(holes.rgb, vec3(0.299, 0.587, 0.114));
		float char_mask = clamp((1.0 - hole_luma) * 1.35 * dmg, 0.0, 0.85);
		// 焦黑炭化压暗建筑表面，同时保留清晰结构与残漆轮廓
		col = mix(col, col * vec3(0.22, 0.18, 0.16), char_mask * 0.78);
		// 严重受损（>55% 掉血）在破洞边缘透出暗红余烬灼光
		float edge_band = smoothstep(0.18, 0.45, hole_luma) * smoothstep(0.72, 0.44, hole_luma);
		ember_edge = edge_band * smoothstep(0.45, 0.95, dmg);
	}

	float hf = clamp(hit_flash, 0.0, 1.0);
	col = mix(col, vec3(1.0, 0.54, 0.28), hf * 0.24);
	ALBEDO = col;
	if (has_normal) {
		NORMAL_MAP = texture(normal_map, UV).rgb;
		NORMAL_MAP_DEPTH = 0.72;
	}
	ROUGHNESS = mix(mix(0.84, 0.44, surf.r), 0.92, dmg * 0.55);
	// 降低金属度避免暗夜天空下无反射探针导致金属面发黑，保留高光质感
	METALLIC = surf.r * (1.0 - house_mask) * 0.14 * (1.0 - dmg * 0.6);
	SPECULAR = 0.38 * (1.0 - dmg * 0.35);
	// 复刻原版 RA3 occluded_luminance_scale 暗部保底反射，兼顾 Filmic 光照柔和度
	vec3 em = col * 0.08 * powered_mult + base * surf.g * 0.55 * powered_mult * (1.0 - dmg * 0.45);
	em += vec3(1.0, 0.38, 0.10) * ember_edge * 0.95;
	em += vec3(1.0, 0.42, 0.18) * hf * 0.24;
	em += build_glow_color * build_edge * 1.85;
	EMISSION = em;
	if (stage_status != vec4(0.0)) {
		float rim = pow(1.0 - clamp(abs(dot(normalize(NORMAL), VIEW)), 0.0, 1.0), 2.0);
		ALBEDO = status_color(ALBEDO, FRAGCOORD.xy, rim);
	}
}
