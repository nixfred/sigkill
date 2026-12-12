// SIGKILL hitscan impact shock ring (CRAFT-01): crisp oriented impact quad shared by every hitscan
// weapon via per-instance uniforms. Renders a rapid expanding shock ring, a tight incandescent core dot,
// and subtle directional star flare that snaps out cleanly without bloating into a white sphere blob.
shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled;

instance uniform vec4 impact_color : source_color, instance_index(0) = vec4(0.49, 1.0, 0.812, 1.0);
instance uniform float age : instance_index(1) = 0.0;
instance uniform float energy : instance_index(2) = 2.4;

void fragment() {
	float a = clamp(age, 0.0, 1.0);
	float fade = 1.0 - a;
	vec2 p = (UV - 0.5) * 2.0;
	float r = length(p);
	if (r > 1.0) {
		discard;
	}
	// Rapidly expanding crisp shock ring.
	float ring_r = mix(0.16, 0.92, sqrt(a));
	float ring_w = mix(0.09, 0.03, a);
	float ring = (1.0 - smoothstep(ring_w * 0.4, ring_w * 1.6, abs(r - ring_r))) * fade;

	// Tight incandescent core flash that collapses quickly so enemy silhouettes stay sharp.
	float core_r = r / max(0.28 * (1.0 - a * 0.55), 0.02);
	float core = exp(-(core_r * core_r)) * fade * fade;

	// Subtle four-point cross flare during the first half of the impact.
	vec2 q = abs(p);
	float cross_arm = exp(-min(q.x, q.y) * 26.0) * (1.0 - smoothstep(0.15, 0.85, r)) * fade * fade;

	vec3 hot = mix(impact_color.rgb, vec3(1.0, 0.97, 0.92), 0.75);
	float edge_fade = 1.0 - smoothstep(0.88, 1.0, r);
	float gain = min(energy, 3.2);
	ALBEDO = (hot * (core * 1.4 + cross_arm * 0.65) + impact_color.rgb * (ring * 1.25)) * gain * edge_fade;
}
