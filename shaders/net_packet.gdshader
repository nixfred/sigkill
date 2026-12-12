// The packet tracer's packets (W5, scripts/packets/packet_net.gd): every packet streaming down the links (one MultiMesh,
// its colour in each instance's custom data) and the one the player rides (`single.a > 0.0`).
// Upgraded (BUG-VP-03 + WP-VP-05): the ridden slab right under the camera renders as a sleek dark cyber-deck with crisp
// glowing outer rails and a controlled header chevron that never crosses the bloom threshold into a white viewport-blinding
// rectangle; distant streaming packets keep vibrant glowing readability without over-blooming to white mush.
shader_type spatial;
render_mode unshaded, shadows_disabled;

uniform vec4 single : source_color = vec4(0.0, 0.0, 0.0, 0.0);
uniform float boost = 1.0;

varying vec4 tint;
varying vec3 local;
varying float is_rider;

void vertex() {
	is_rider = single.a > 0.0 ? 1.0 : 0.0;
	tint = single.a > 0.0 ? single : INSTANCE_CUSTOM;
	local = VERTEX;
}

void fragment() {
	float head = smoothstep(0.2, 0.3, -local.z);
	vec2 a = abs(local.xz) * 2.0;
	float edge = smoothstep(0.84, 0.96, max(a.x, a.y));
	float payload = step(abs(local.z), 0.14) * step(abs(local.x), 0.38);

	if (is_rider > 0.5) {
		// Ridden slab: dark glass interior deck with crisp perimeter rail and controlled forward chevron,
		// strictly capped so even during burst (boost = 1.6) it never blinds the lower viewport with HDR bloom.
		float burst_k = 1.0 + 0.24 * clamp(boost - 1.0, 0.0, 1.0);
		vec2 deck_grid = abs(fract(local.xz * vec2(4.0, 6.0)) - 0.5);
		float grid_line = 1.0 - smoothstep(0.42, 0.48, max(deck_grid.x, deck_grid.y));
		float inner_rail = smoothstep(0.72, 0.80, max(a.x, a.y)) * (1.0 - edge);
		float interior = (0.14 + 0.08 * (1.0 - grid_line) + 0.14 * inner_rail) * (1.0 - 0.35 * payload);
		float nose = head * (0.28 + 0.32 * edge);
		float rim = edge * 0.68;
		vec3 deck_col = tint.rgb * clamp((interior + nose + rim) * burst_k, 0.0, 0.84);
		ALBEDO = deck_col;
	} else {
		float b = clamp(boost, 0.0, 1.6);
		ALBEDO = tint.rgb * (0.85 + 1.35 * head + 1.05 * edge) * (1.0 - 0.55 * payload) * b;
	}
}
