// SIGKILL arena sky (A3, upgraded WP-VP-07): the void round the arena. Black overhead, deepening to a dark
// teal haze at the horizon with a thin glowing band and subtle atmospheric city-glow shafts rising from it,
// and below the horizon an abyss a shade darker; overhead, crisp anti-aliased radial star/data pinpoints
// (replacing raw blocky voxel squares) and a whisper-faint celestial grid near the horizon. No TIME, so its
// radiance is baked once and never re-evaluated every frame. Every hash is an integer PCG hash of small ints.
// Defaults only mirror scripts/palette.gd so the material previews in the editor; palette.gd sets every value.
shader_type sky;

uniform vec4 zenith_color : source_color = vec4(0.0, 0.0, 0.0, 1.0);
uniform vec4 horizon_color : source_color = vec4(0.012, 0.063, 0.071, 1.0);
uniform vec4 abyss_color : source_color = vec4(0.004, 0.016, 0.02, 1.0);
uniform vec4 glow_color : source_color = vec4(0.098, 0.827, 0.773, 1.0);
uniform vec4 point_color : source_color = vec4(0.49, 1.0, 0.812, 1.0);
uniform vec4 alert_color : source_color = vec4(1.0, 0.2, 0.333, 1.0);
uniform float haze_height : hint_range(0.01, 1.0) = 0.35;
uniform float glow_energy : hint_range(0.0, 8.0) = 0.35;
uniform float glow_width : hint_range(0.001, 0.5) = 0.03;
uniform float point_cells : hint_range(10.0, 2000.0) = 360.0;
uniform float point_share : hint_range(0.0, 0.2) = 0.004;
uniform float point_energy : hint_range(0.0, 8.0) = 0.9;

uint pcg(uint v) {
	uint state = v * 747796405u + 2891336453u;
	uint word = ((state >> ((state >> 28u) + 4u)) ^ state) * 277803737u;
	return (word >> 22u) ^ word;
}

float hash2_u(int x, int y, int salt) {
	uint h = pcg(uint(x & 0x3ff) | (uint(y & 0x3ff) << 10u) | (uint(salt & 0x3ff) << 20u));
	return float(h & 0xffffu) / 65535.0;
}

void sky() {
	vec3 d = normalize(EYEDIR);
	vec3 rgb;
	if (d.y >= 0.0) {
		rgb = mix(horizon_color.rgb, zenith_color.rgb, smoothstep(0.0, haze_height, d.y));
	} else {
		rgb = mix(horizon_color.rgb, abyss_color.rgb, smoothstep(0.0, haze_height * 0.5, -d.y));
	}
	float az = atan(d.z, d.x);
	float az_u = az / 6.2831853 + 0.5;
	// Layered horizon band + subtle vertical city-glow atmospheric shafts.
	float horizon_band = exp(-abs(d.y) / max(glow_width, 0.001));
	float shafts = 0.55 + 0.45 * sin(az * 7.0 + 0.4) * sin(az * 13.0 - 1.1);
	float upper_haze = exp(-max(d.y, 0.0) / max(glow_width * 4.5, 0.02)) * smoothstep(-0.02, 0.04, d.y);
	rgb += glow_color.rgb * glow_energy * (horizon_band + upper_haze * 0.22 * shafts);

	// Whisper-faint distant celestial horizon grid echoing cyberpunk megacity depth.
	if (d.y > 0.005 && d.y < 0.38) {
		float gx = abs(fract(az_u * 48.0) - 0.5) * 2.0;
		float gy = abs(fract(d.y * 18.0) - 0.5) * 2.0;
		float grid = max(smoothstep(0.955, 0.995, gx), smoothstep(0.955, 0.995, gy));
		float grid_fade = smoothstep(0.005, 0.06, d.y) * (1.0 - smoothstep(0.14, 0.36, d.y));
		rgb += glow_color.rgb * (0.045 * glow_energy * grid * grid_fade);
	}

	// Crisp anti-aliased radial pinpoints on a spherical dome grid (no blocky 3D voxel confetti).
	if (d.y > 0.08) {
		float elev = asin(clamp(d.y, -1.0, 1.0)) / 1.5707963;
		float ring_scale = max(round(point_cells * 0.45 * cos(elev * 1.5707963)), 12.0);
		float lat_scale = max(round(point_cells * 0.22), 12.0);
		vec2 grid_uv = vec2(az_u * ring_scale, elev * lat_scale);
		ivec2 cell = ivec2(floor(grid_uv));
		vec2 f = fract(grid_uv);
		int wrap_x = int(mod(float(cell.x), ring_scale));
		float roll = hash2_u(wrap_x, cell.y, 19);
		float thresh = min(point_share * 4.2, 0.35);
		if (roll < thresh) {
			vec2 star_pos = vec2(0.22 + 0.56 * hash2_u(wrap_x, cell.y, 37), 0.22 + 0.56 * hash2_u(wrap_x, cell.y, 53));
			vec2 delta = f - star_pos;
			float r2 = dot(delta, delta);
			// Soft radial Gaussian pinpoint + faint pinpoint halo, zero hard pixel square edges.
			float core = exp(-r2 * 64.0) + 0.22 * exp(-r2 * 16.0);
			float pick = hash2_u(wrap_x, cell.y, 71);
			vec3 ink = pick > 0.94 ? alert_color.rgb : mix(glow_color.rgb, point_color.rgb, 0.65);
			float bright = 0.35 + 0.65 * (1.0 - roll / max(thresh, 0.0001));
			rgb += ink * point_energy * bright * core * smoothstep(0.08, 0.26, d.y);
		}
	}
	COLOR = rgb;
}
