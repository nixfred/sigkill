// SIGKILL ruins water (M6) and core sea of heat (M7): the drowned plain under the deepest ruins (RuinsSet.water),
// one plane as wide as the void. Analytic multi-wave + capillary ripple normals in fragment space (no coarse-grid
// vertex aliasing) unlock real Forward+ SSR breakup, specular glints, and Fresnel; seam-free 3x3 cellular rain rings
// perturb the water normal and catch neon highlights; the district's lamps stretch from each lamp's mirror point
// (far * h / (h + eye)) broken up by the live ripples. Black ICE dims it once smoothly without pop-off. When
// glow_color is non-black (M7 sea of heat), transforms into a convecting volcanic-obsidian and molten-magma energy sea.
shader_type spatial;
render_mode cull_back, depth_draw_opaque;

#include "res://shaders/ruins_common.gdshaderinc"

uniform vec4 deep_color : source_color = vec4(0.004, 0.012, 0.045, 1.0);
uniform vec4 rim_color : source_color = vec4(0.45, 0.4, 1.0, 1.0);
// Its own light (M7, the core's sea of heat): black for water that only holds the lamps.
uniform vec4 glow_color : source_color = vec4(0.0, 0.0, 0.0, 1.0);
const int MAX_LAMPS = 16;
// xyz a lamp's place (world), w its energy; its colour.
uniform vec4 lamps[MAX_LAMPS];
uniform vec4 lamp_colors[MAX_LAMPS];
uniform int lamp_count = 0;
uniform float streak_gain = 0.18;
// False when ruins_world uploads pre-dimmed light.light_energy (avoids arena_light^2 double dimming);
// set true if caller uploads base un-dimmed lamp energy.
uniform bool lamps_undimmed = false;

varying vec3 world_pos;

void vertex() {
	// Keep the vast plane flat in vertex space (zero Nyquist aliasing on sparse vertices);
	// all swell, capillary ripple, and raindrop surface tilt lives analytically in fragment().
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

// Multi-directional analytic wave slope (dH/dx, dH/dz) plus height scalar for reflective water breakup.
vec3 water_waves(vec2 p, float t) {
	vec2 d1 = vec2(0.84, 0.54);
	vec2 d2 = vec2(-0.46, 0.89);
	vec2 d3 = vec2(0.92, -0.39);
	vec2 d4 = vec2(-0.78, -0.62);
	float ph1 = dot(p, d1) * 0.42 + t * 1.05;
	float ph2 = dot(p, d2) * 0.68 - t * 1.35;
	float ph3 = dot(p, d3) * 1.55 + t * 2.15;
	float ph4 = dot(p, d4) * 2.85 - t * 3.10;
	float h = sin(ph1) * 0.40 + sin(ph2) * 0.30 + sin(ph3) * 0.18 + sin(ph4) * 0.12;
	vec2 grad = d1 * (cos(ph1) * 0.42 * 0.085)
		+ d2 * (cos(ph2) * 0.68 * 0.065)
		+ d3 * (cos(ph3) * 1.55 * 0.036)
		+ d4 * (cos(ph4) * 2.85 * 0.020);
	return vec3(grad.x, grad.y, h * 0.5 + 0.5);
}

// Seam-free 3x3 cellular rain rings: returns vec3(grad.x, grad.z, ring_glow) using continuous p_fw.
vec3 rain_rings(vec2 p, float t, float p_fw, float cell_m, float rate, int salt) {
	vec2 uv = p / cell_m;
	ivec2 base_c = ivec2(floor(uv));
	vec2 base_f = fract(uv);
	float rw = max(0.024, (p_fw / cell_m) * 1.6);
	vec2 grad = vec2(0.0);
	float ring = 0.0;
	for (int oy = -1; oy <= 1; oy++) {
		for (int ox = -1; ox <= 1; ox++) {
			ivec2 nc = base_c + ivec2(ox, oy);
			if (ruins_hash(nc.x, nc.y, salt + 1) <= 0.52) {
				continue;
			}
			vec2 jitter = vec2(ruins_hash(nc.x, nc.y, salt + 2), ruins_hash(nc.x, nc.y, salt + 3)) * 0.68 + 0.16;
			vec2 diff = base_f - (vec2(float(ox), float(oy)) + jitter);
			float dist = length(diff);
			float age = fract(t * rate + ruins_hash(nc.x, nc.y, salt));
			float target_r = age * 0.52;
			float delta = dist - target_r;
			float life = (1.0 - age) * (1.0 - smoothstep(0.46, 0.58, dist));
			float band = (1.0 - smoothstep(rw * 0.5, rw * 1.6, abs(delta))) * life;
			ring = max(ring, band);
			if (dist > 0.0005 && band > 0.001) {
				float slope = -sin(clamp(delta / max(rw * 1.8, 0.01), -1.0, 1.0) * 3.14159265) * life;
				grad += (diff / dist) * slope * 0.16;
			}
		}
	}
	return vec3(grad.x, grad.y, ring);
}

void fragment() {
	vec2 p = world_pos.xz;
	float p_fw = max(length(fwidth(p)), 0.00001);
	float t = arena_clock;
	float core_mode = clamp(max(glow_color.r, max(glow_color.g, glow_color.b)) * 2.5, 0.0, 1.0);

	// Analytic multi-wave surface normals + two staggered octaves of seam-free raindrop ripples.
	vec3 wave = water_waves(p, t);
	vec3 drop_a = rain_rings(p, t, p_fw, 1.25, 0.78, 41);
	vec3 drop_b = rain_rings(p + vec2(3.7, 5.1), t + 0.37, p_fw, 0.82, 1.05, 67);
	float ring = max(drop_a.z, drop_b.z * 0.72) * (1.0 - core_mode * 0.7);
	vec2 slope = wave.xy + (drop_a.xy + drop_b.xy * 0.7) * (1.0 - core_mode * 0.8);

	// Fade normal micro-perturbation gently in the far distance so distant reflections never sparkle-alias.
	float dist_fade = 1.0 - smoothstep(45.0, 180.0, distance(world_pos, CAMERA_POSITION_WORLD));
	vec3 world_n = normalize(vec3(-slope.x * dist_fade, 1.0, -slope.y * dist_fade));
	NORMAL = normalize((VIEW_MATRIX * vec4(world_n, 0.0)).xyz);

	float ripple = clamp(wave.z * 0.55 + ruins_noise(p * 0.35 + vec2(t * 0.25, 0.0)) * 0.30 + ruins_noise(p * 0.9 - vec2(0.0, t * 0.4)) * 0.15, 0.0, 1.0);

	// District lamp reflections anchored at each lamp's mirror point, broken up by analytic wave tilt.
	vec3 lamp_glow = vec3(0.0);
	vec2 cam = CAMERA_POSITION_WORLD.xz;
	for (int i = 0; i < MAX_LAMPS; i++) {
		if (i >= lamp_count) {
			break;
		}
		vec2 l = lamps[i].xz;
		float h = max(lamps[i].y - world_pos.y, 0.5);
		float eye = max(CAMERA_POSITION_WORLD.y - world_pos.y, 0.5);
		vec2 to_cam = cam - l;
		float far = max(length(to_cam), 0.001);
		vec2 axis = to_cam / far;
		vec2 rel = p - l;
		float along = dot(rel, axis);
		float perp = dot(rel, vec2(-axis.y, axis.x));
		// Distort reflection offset using the live wave slope for glistening liquid breakup.
		float wave_jit = dot(slope, vec2(-axis.y, axis.x)) * (2.2 + 0.08 * far);
		float perp_w = perp + wave_jit;
		// Mirror point between lamp foot and viewer (pinned by tests/visor_test.gd).
		float share = along / far;
		float centre = far * h / (h + eye);
		float reach = 1.0 + 0.34 * centre;
		float width = 0.42 + 0.032 * max(along, 0.0);
		float streak = exp(-perp_w * perp_w / (2.0 * width * width)) * exp(-(along - centre) * (along - centre) / (2.0 * reach * reach)) * (1.0 - smoothstep(0.9, 1.0, share)) * smoothstep(-0.02, 0.02, share);
		float glint = 0.55 + 0.45 * ruins_noise(vec2(along * 0.55, perp * 1.8) + vec2(t * 0.4, -t * 0.2));
		streak *= glint * (1.0 + 0.45 * ring);
		// Smooth energy fade down to 0 (no 0.2 pop-off floor).
		float lamp_e = clamp(lamps[i].w / 7.0, 0.0, 1.4);
		lamp_glow += lamp_colors[i].rgb * streak * lamp_e * streak_gain;
	}
	lamp_glow = lamp_glow / (1.0 + 0.8 * (lamp_glow.r + lamp_glow.g + lamp_glow.b));

	float fres = pow(max(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 0.0), 4.0);
	vec3 rim_glow = rim_color.rgb * (fres * (0.08 + 0.09 * ripple) + ring * 0.38);

	// High-heat / M7 core mode: convecting volcanic-obsidian crust split by glowing molten fissures.
	vec3 core_emission = vec3(0.0);
	vec3 base_albedo = deep_color.rgb * (0.78 + 0.42 * ripple);
	float rough = clamp(0.06 + 0.07 * (1.0 - ripple) - 0.03 * ring, 0.03, 0.18);
	float metal = 0.35;
	if (core_mode > 0.001) {
		vec2 warp = vec2(ruins_fbm(p * 0.09 + vec2(t * 0.05, -t * 0.04)), ruins_fbm(p * 0.09 + vec2(-t * 0.04 + 5.3, t * 0.06))) - 0.5;
		vec2 mp = p * 0.14 + warp * 1.65;
		float crack_big = ruins_crack(mp + vec2(t * 0.02, -t * 0.015));
		float crack_fine = ruins_crack(mp * 2.3 - vec2(t * 0.03, t * 0.025));
		float fissure = (1.0 - smoothstep(0.02, 0.24, crack_big)) + 0.55 * (1.0 - smoothstep(0.01, 0.16, crack_fine));
		float convect = ruins_fbm(p * 0.06 - vec2(0.0, t * 0.04) + warp * 0.8);
		float heat_pulse = 0.82 + 0.18 * sin(t * 1.4 + convect * 6.2831853);
		float hot_core = smoothstep(0.55, 1.25, fissure * (0.65 + 0.65 * convect));
		vec3 molten_ember = mix(glow_color.rgb * 0.45, glow_color.rgb * 1.75, clamp(fissure, 0.0, 1.0));
		vec3 white_amber = mix(glow_color.rgb, vec3(1.0, 0.62, 0.22), 0.72);
		vec3 crust_glow = glow_color.rgb * (0.06 + 0.14 * convect * convect);
		core_emission = (crust_glow + molten_ember * clamp(fissure, 0.0, 1.0) * 1.15 + white_amber * hot_core * 1.35) * heat_pulse;
		// Cooled volcanic obsidian plates between molten channels give high contrast and depth.
		float crust = 1.0 - clamp(fissure * 0.85, 0.0, 1.0);
		vec3 obsidian = vec3(0.016, 0.007, 0.008) * (0.65 + 0.7 * convect);
		base_albedo = mix(base_albedo, obsidian, core_mode * crust);
		rough = mix(rough, mix(0.14, 0.62, crust), core_mode);
		metal = mix(metal, 0.15, core_mode);
	}

	ALBEDO = base_albedo;
	ROUGHNESS = rough;
	METALLIC = metal;
	SPECULAR = 0.9;
	float lamp_scale = lamps_undimmed ? arena_light : 1.0;
	EMISSION = lamp_glow * lamp_scale + (rim_glow + core_emission * core_mode) * arena_light;
}
