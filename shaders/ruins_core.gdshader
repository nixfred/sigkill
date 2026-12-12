// SIGKILL Mission 6 breach core sea (WP-VP-01): dedicated procedural convecting molten heat sea beneath the
// deepest ruins breach. Dark volcanic-obsidian crust split by slow-convecting Voronoi + fBM crimson-amber magma
// fissures, radial heat concentration beneath the breach center, and warm AgX-friendly peak emission so the
// cliffhanger reveal reads as a churning living core instead of a flat red plane.
shader_type spatial;
render_mode cull_back, depth_draw_opaque;

#include "res://shaders/ruins_common.gdshaderinc"

uniform vec4 core_color : source_color = vec4(1.0, 0.071, 0.188, 1.0);
uniform vec4 hot_color : source_color = vec4(1.0, 0.62, 0.20, 1.0);
uniform vec4 crust_color : source_color = vec4(0.018, 0.007, 0.009, 1.0);
uniform float heat : hint_range(0.0, 4.0) = 1.0;
uniform vec2 core_center = vec2(0.0, 0.0);
uniform float core_radius = 28.0;

varying vec3 world_pos;

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 p = world_pos.xz;
	float t = arena_clock;
	vec2 warp = vec2(
		ruins_fbm(p * 0.08 + vec2(t * 0.055, -t * 0.035)),
		ruins_fbm(p * 0.08 + vec2(-t * 0.04 + 4.7, t * 0.05))
	) - 0.5;
	vec2 mp = p * 0.16 + warp * 1.8;
	float crack_major = ruins_crack(mp + vec2(t * 0.022, -t * 0.018));
	float crack_minor = ruins_crack(mp * 2.4 - vec2(t * 0.032, t * 0.026));
	float convect = ruins_fbm(p * 0.055 + warp * 0.9 - vec2(0.0, t * 0.045));

	float radial_d = length(p - core_center) / max(core_radius, 1.0);
	float focus = mix(0.45, 1.25, exp(-(radial_d * radial_d) * 0.85));

	float major_vein = 1.0 - smoothstep(0.015, 0.26, crack_major);
	float minor_vein = 1.0 - smoothstep(0.010, 0.16, crack_minor);
	float fissure = clamp(major_vein + 0.52 * minor_vein, 0.0, 1.35);
	float hot_pool = smoothstep(0.58, 1.18, fissure * (0.65 + 0.65 * convect));

	// Analytic normal tilt along crust edges so overhead lights catch molten ridges.
	float n_dx = ruins_noise(mp * 2.2 + vec2(0.08, 0.0)) - ruins_noise(mp * 2.2 - vec2(0.08, 0.0));
	float n_dz = ruins_noise(mp * 2.2 + vec2(0.0, 0.08)) - ruins_noise(mp * 2.2 - vec2(0.0, 0.08));
	vec3 world_n = normalize(vec3(-n_dx * 0.45, 1.0, -n_dz * 0.45));
	NORMAL = normalize((VIEW_MATRIX * vec4(world_n, 0.0)).xyz);

	float crust = 1.0 - clamp(fissure * 0.85, 0.0, 1.0);
	float breathe = 0.84 + 0.16 * sin(t * 1.6 + convect * 6.2831853);
	vec3 magma = core_color.rgb * (0.08 + 0.16 * convect * convect + fissure * 1.18)
		+ hot_color.rgb * hot_pool * 1.25;

	ALBEDO = crust_color.rgb * (0.6 + 0.7 * convect) * crust;
	ROUGHNESS = mix(0.16, 0.68, crust);
	METALLIC = 0.18 * crust;
	SPECULAR = 0.65;
	EMISSION = magma * heat * focus * breathe;
}
