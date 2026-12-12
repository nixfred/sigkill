// SIGKILL hitscan weapon energy beam (CRAFT-01): layered unshaded additive energy beam shared by every
// hitscan shot (Terminal Cannon, SIGTERM scatter, SIGKILL rail) via per-instance uniforms so shots never
// allocate materials. Renders a hot white-tinted inner core spine wrapped in a Fresnel-faded outer color
// sheath, a fast directional energy packet pulse racing from muzzle to impact, smooth longitudinal end
// tapers so beams never clip bluntly into the camera or wall, and spaced shock rings for SIGKILL rail shots.
shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled;

instance uniform vec4 beam_color : source_color, instance_index(0) = vec4(0.49, 1.0, 0.812, 1.0);
instance uniform float age : instance_index(1) = 0.0;
instance uniform float energy : instance_index(2) = 2.5;
instance uniform float length_m : instance_index(3) = 12.0;
// 0.0 = pulse/cannon, 1.0 = SIGKILL rail (lingering shock rings), 2.0 = tight pellet dart
instance uniform float style : instance_index(4) = 0.0;

void fragment() {
	float a = clamp(age, 0.0, 1.0);
	float life = 1.0 - a;
	float facing = clamp(abs(dot(normalize(NORMAL), normalize(VIEW))), 0.0, 1.0);

	// CylinderMesh UV.y runs 0 -> 1 along its length (0 near finish, 1 near muzzle after QUARTER_TURN).
	float u = clamp(1.0 - UV.y, 0.0, 1.0);
	float meters = u * max(length_m, 0.1);

	// Smooth longitudinal taper at muzzle and impact ends so the cylinder never shows hard caps.
	float taper = clamp(0.35 / max(length_m, 0.1), 0.002, 0.08);
	float end_taper = smoothstep(0.0, taper, u) * (1.0 - smoothstep(1.0 - taper, 1.0, u));

	// Tight white-hot spine inside a softer Fresnel energy sheath; core shrinks faster than sheath as it fades.
	float core_w = mix(3.5, 9.0, a);
	float core = pow(max(facing, 0.0), core_w) * life * life;
	float sheath = pow(max(facing, 0.0), 1.45) * life;

	// Fast directional energy packet racing from muzzle (u=0) toward target (u=1) over the beam's first half.
	float packet_d = (u - clamp(a * 2.4, 0.0, 1.25)) / 0.12;
	float packet = exp(-(packet_d * packet_d)) * life;

	// High-energy railgun harmonic rings pulsing down the lingering beam.
	float rail_k = smoothstep(0.4, 0.9, style) * (1.0 - smoothstep(1.1, 1.6, style));
	float rings = 0.0;
	if (rail_k > 0.01) {
		float ring_wave = fract(meters * 0.45 - a * 3.8);
		rings = (1.0 - smoothstep(0.0, 0.14, abs(ring_wave - 0.5) * 2.0)) * life * (0.45 + 0.55 * facing);
	}

	// Keep peak emission rich and crisp under AgX without white-mushing targets.
	float gain = min(energy, 3.6);
	vec3 hot_core = mix(beam_color.rgb, vec3(1.0, 0.98, 0.94), 0.78);
	vec3 rgb = hot_core * (core * 1.45 + packet * 0.95 + rings * 0.9 * rail_k)
		+ beam_color.rgb * (sheath * 0.85 + rings * 1.1 * rail_k);
	ALBEDO = rgb * gain * end_taper;
}
