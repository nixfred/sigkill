// SIGKILL hitscan muzzle star flash (WP-VP-03 + CRAFT-01): shared unshaded additive flash shader drawn on
// a cached crossed-fin directional star mesh at the barrel tip, driven via per-instance uniforms so firing
// allocates zero materials and never blooms into a flat opaque white sphere.
shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled;

instance uniform vec4 flash_color : source_color, instance_index(0) = vec4(0.49, 1.0, 0.812, 1.0);
instance uniform float age : instance_index(1) = 0.0;
instance uniform float energy : instance_index(2) = 2.6;

void fragment() {
	float a = clamp(age, 0.0, 1.0);
	float fade = (1.0 - a) * (1.0 - a);
	vec2 p = (UV - 0.5) * 2.0;
	float r = length(p);
	if (r > 1.0) {
		discard;
	}
	vec2 q = abs(p);
	// Crisp directional four-point muzzle star + tight incandescent core, capped for AgX clarity.
	float core_d = r / 0.30;
	float core = exp(-(core_d * core_d));
	float spike_x = exp(-q.y * 14.0) * (1.0 - smoothstep(0.05, 0.96, q.x));
	float spike_y = exp(-q.x * 14.0) * (1.0 - smoothstep(0.05, 0.96, q.y));
	float star = max(spike_x, spike_y) * (1.0 - smoothstep(0.85, 1.0, r));
	vec3 hot = mix(flash_color.rgb, vec3(1.0, 0.97, 0.92), 0.72);
	float gain = min(energy, 3.0);
	ALBEDO = (hot * core * 1.15 + flash_color.rgb * star * 1.05) * gain * fade;
}
