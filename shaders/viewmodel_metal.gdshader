// SIGKILL viewmodel metal (A1, upgraded WP-VP-03): the machined body of a weapon held in first person.
// Brushed anodized gunmetal with machined panel lines or hex cells in model space, directional brushed
// micro-grain, a synthetic top-front studio key/hemisphere catchlight, normal-derivative bevel sheen, and
// a crisp weapon-neon silhouette rim so viewmodels read with solid tactile mass against dark arena floors
// AND preserve readable contrast even under light themes like Catppuccin Latte.
shader_type spatial;

uniform vec4 base_color : source_color = vec4(0.047, 0.063, 0.078, 1.0);
uniform vec4 neon : source_color = vec4(0.098, 0.827, 0.773, 1.0);
uniform float metallic_amount : hint_range(0.0, 1.0) = 0.75;
uniform float roughness_amount : hint_range(0.0, 1.0) = 0.32;
uniform float rim_energy : hint_range(0.0, 16.0) = 0.06;
uniform float rim_power : hint_range(0.5, 8.0) = 3.0;
uniform float seam_energy : hint_range(0.0, 16.0) = 0.05;
uniform float cell_m : hint_range(0.005, 0.5) = 0.045;
uniform float line_m : hint_range(0.0005, 0.02) = 0.0016;
uniform bool hex_cells = false;

varying vec3 model_pos;
varying vec3 model_normal;

void vertex() {
	model_pos = VERTEX;
	model_normal = NORMAL;
}

// Distance to the nearest cell border, in cells: square panels, or hexagons of unit width.
float border(vec2 p) {
	if (hex_cells) {
		const vec2 r = vec2(1.0, 1.7320508);
		vec2 a = mod(p, r) - r * 0.5;
		vec2 b = mod(p - r * 0.5, r) - r * 0.5;
		vec2 g = dot(a, a) < dot(b, b) ? a : b;
		vec2 q = abs(g);
		return 0.5 - max(dot(q, vec2(0.5, 0.8660254)), q.x);
	}
	vec2 f = abs(fract(p) - 0.5);
	return 0.5 - max(f.x, f.y);
}

float brush_hash(float x) {
	return fract(sin(x * 127.1) * 43758.5453);
}

void fragment() {
	// The face's plane picks the two axes the lines run along, so every face gets a grid.
	vec3 mn = normalize(model_normal);
	vec3 n = abs(mn);
	vec2 plane = (n.x > n.y && n.x > n.z) ? model_pos.zy : ((n.y > n.z) ? model_pos.xz : model_pos.xy);
	float d = border(plane / cell_m) * cell_m; // metres to the nearest line
	float fw = max(fwidth(d), 0.00001);
	float seam = 1.0 - smoothstep(line_m * 0.5 - fw, line_m * 0.5 + fw, d);

	// Directional brushed-metal micro-grain along the receiver axis.
	float grain_coord = floor(plane.y * 220.0) + floor(plane.x * 18.0) * 0.13;
	float brush = brush_hash(grain_coord) * 0.65 + brush_hash(grain_coord * 2.3 + 7.1) * 0.35;
	float grain = mix(0.88, 1.14, brush);

	// Normal-derivative machined bevel sheen along sharp edges and panel chamfers.
	float bevel = clamp(length(fwidth(mn)) * 1.9, 0.0, 1.0);

	// Synthetic top-front studio key + hemisphere specular in view space so gunmetal gleams even in black rooms.
	vec3 vn = normalize(NORMAL);
	vec3 vv = normalize(VIEW);
	vec3 key_dir = normalize(vec3(0.32, 0.78, 0.54));
	vec3 half_vec = normalize(key_dir + vv);
	float ndotl = clamp(dot(vn, key_dir), 0.0, 1.0);
	float spec_lobe = pow(max(dot(vn, half_vec), 0.0), 28.0);
	float hemi = clamp(vn.y * 0.5 + 0.5, 0.0, 1.0);

	// Lift near-black gunmetal slightly and tint metallic catchlights with cool steel + subtle weapon neon
	// so facets separate from pitch-black floors and preserve chroma contrast in light themes.
	vec3 lifted_base = max(base_color.rgb * 1.38, base_color.rgb + vec3(0.012, 0.017, 0.023));
	vec3 steel_sheen = mix(vec3(0.34, 0.44, 0.56), neon.rgb, 0.24);
	ALBEDO = lifted_base * grain * (1.0 - 0.58 * seam);
	METALLIC = clamp(metallic_amount * 0.82, 0.0, 1.0);
	ROUGHNESS = clamp(roughness_amount * mix(0.86, 1.08, brush) + 0.32 * seam - 0.08 * bevel, 0.14, 1.0);
	SPECULAR = 0.72;

	float facing = clamp(dot(vn, vv), 0.0, 1.0);
	float rim = pow(max(1.0 - facing, 0.0), min(rim_power, 2.6));
	float eff_rim = max(rim_energy, 0.32);
	float eff_seam = max(seam_energy, 0.18);
	vec3 studio = steel_sheen * (0.045 * hemi + 0.095 * ndotl + 0.24 * spec_lobe * grain + 0.18 * bevel) * (1.0 - 0.65 * seam);
	EMISSION = neon.rgb * (eff_rim * rim + eff_seam * seam) + studio;
}
