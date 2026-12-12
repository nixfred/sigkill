// SIGKILL floor (A3, upgraded SHAD-08 + CRAFT-04): dark metal deck plates in world space, so every floor
// block shares one continuous deck. Plates (plate_m square) are parted by thin seams with a faint teal
// glint in them, each plate a shade lighter or darker than the next with brushed roughness/specular
// micro-variation and faint major-seam micro-bevels so Forward+ SSR and arena lights break up with real
// architectural tactility. Every fwidth() is hoisted out of dynamic branches for clean quad-uniform AA.
// Colour defaults only mirror scripts/palette.gd so the material previews in the editor.
shader_type spatial;

// Black ICE (I3) dims it: arena_light, the arena's light level (1 normal, its lights_low while it is out),
// a shader global set by scripts/ice/blackout.gd.
global uniform float arena_light;

uniform vec4 base_color : source_color = vec4(0.0196, 0.0314, 0.0392, 1.0);
uniform vec4 minor_color : source_color = vec4(0.098, 0.827, 0.773, 1.0);
uniform vec4 major_color : source_color = vec4(0.490, 1.0, 0.812, 1.0);
uniform float cell_size : hint_range(0.1, 10.0) = 1.0;
uniform float major_every : hint_range(1.0, 32.0) = 8.0;
uniform float minor_width : hint_range(0.001, 0.2) = 0.02;
uniform float major_width : hint_range(0.001, 0.4) = 0.05;
uniform float minor_energy : hint_range(0.0, 16.0) = 0.05;
uniform float major_energy : hint_range(0.0, 16.0) = 2.2;
uniform float plate_m : hint_range(0.25, 16.0) = 2.0;
uniform float seam_m : hint_range(0.001, 0.2) = 0.03;
uniform float seam_energy : hint_range(0.0, 8.0) = 0.1;
uniform float plate_tone : hint_range(0.0, 1.0) = 0.6;
uniform float plate_glow : hint_range(0.0, 1.0) = 0.008;
uniform float inset_m : hint_range(0.01, 1.0) = 0.16;
uniform float inset_share : hint_range(0.0, 1.0) = 0.4;
uniform float inset_energy : hint_range(0.0, 8.0) = 0.07;
uniform float vent_share : hint_range(0.0, 1.0) = 0.06;
uniform float vent_slot_m : hint_range(0.01, 0.5) = 0.09;
uniform float vent_energy : hint_range(0.0, 8.0) = 0.12;
uniform float gloss : hint_range(0.0, 1.0) = 0.18;
uniform float specular_amount : hint_range(0.0, 1.0) = 0.5;

varying vec3 world_pos;

uint pcg(uint v) {
	uint state = v * 747796405u + 2891336453u;
	uint word = ((state >> ((state >> 28u) + 4u)) ^ state) * 277803737u;
	return (word >> 22u) ^ word;
}

// A hash of a plate's index and a salt, from 0 to 1.
float plate_hash(ivec2 plate, int salt) {
	return float(pcg(uint(plate.x & 0x3ff) | (uint(plate.y & 0x3ff) << 10u) | (uint(salt & 0x3ff) << 20u)) & 0xffffu) / 65535.0;
}

// Smooth low-frequency world noise for brushed/scuffed floor roughness breakup.
float floor_noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	ivec2 c = ivec2(i);
	float a = plate_hash(c, 51);
	float b = plate_hash(c + ivec2(1, 0), 51);
	float d = plate_hash(c + ivec2(0, 1), 51);
	float e = plate_hash(c + ivec2(1, 1), 51);
	return mix(mix(a, b, u.x), mix(d, e, u.x), u.y);
}

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

// Anti-aliased coverage of a periodic line along one axis using a precomputed derivative.
float grid_mask_fw(float coord, float width_cells, float fw) {
	float safe_fw = max(fw, 0.00001);
	float dist = abs(fract(coord - 0.5) - 0.5);
	float half_w = width_cells * 0.5;
	float cover = 1.0 - smoothstep(half_w - safe_fw, half_w + safe_fw, dist);
	return cover * min(1.0, width_cells / safe_fw);
}

// Coverage of a line `width` wide at distance `d` (metres) from it using a precomputed derivative.
float line_at_fw(float d, float width, float fw) {
	float safe_fw = max(fw, 0.00001);
	return (1.0 - smoothstep(width * 0.5 - safe_fw, width * 0.5 + safe_fw, d)) * min(1.0, width / safe_fw);
}

void fragment() {
	// Hoist all world-space derivatives out of dynamic branches (SHAD-08).
	vec2 fw_world = max(fwidth(world_pos.xz), vec2(0.00001));
	float fw_m = max(fw_world.x, fw_world.y);

	float major_cell = cell_size * major_every;
	vec2 minor_uv = world_pos.xz / cell_size;
	vec2 major_uv = world_pos.xz / major_cell;
	float minor_line = max(grid_mask_fw(minor_uv.x, minor_width / cell_size, fw_world.x / cell_size), grid_mask_fw(minor_uv.y, minor_width / cell_size, fw_world.y / cell_size));
	float major_line = max(grid_mask_fw(major_uv.x, major_width / major_cell, fw_world.x / major_cell), grid_mask_fw(major_uv.y, major_width / major_cell, fw_world.y / major_cell));
	// Faint machined micro-bevel alongside the 8m major light strips for architectural depth.
	float major_bevel = max(grid_mask_fw(major_uv.x, (major_width * 3.2) / major_cell, fw_world.x / major_cell), grid_mask_fw(major_uv.y, (major_width * 3.2) / major_cell, fw_world.y / major_cell)) * (1.0 - major_line);

	vec2 in_plate = world_pos.xz / plate_m;
	ivec2 plate = ivec2(floor(in_plate));
	vec2 edge = (0.5 - abs(fract(in_plate) - 0.5)) * plate_m; // metres to the plate's edge on each axis
	float to_edge = min(edge.x, edge.y);
	float seam = line_at_fw(to_edge, seam_m * 2.0, fw_m);
	float tone = 1.0 + (plate_hash(plate, 1) - 0.5) * plate_tone;
	float inset = step(plate_hash(plate, 2), inset_share) * line_at_fw(abs(to_edge - inset_m), seam_m, fw_m);
	float vent = 0.0;
	if (plate_hash(plate, 3) < vent_share && to_edge > inset_m) {
		vent = 1.0 - line_at_fw(abs(fract(world_pos.x / vent_slot_m) - 0.5) * vent_slot_m, vent_slot_m * 0.45, fw_world.x);
	}

	// World-space brushed/scuffed roughness & metallic micro-contrast so SSR and omni lights break up across tiles.
	float scuff = floor_noise(world_pos.xz * 0.16) * 0.65 + floor_noise(world_pos.xz * 0.52 + 7.3) * 0.35;
	float plate_wear = plate_hash(plate, 7);
	float brush_axis = (plate_hash(plate, 9) > 0.5) ? world_pos.x : world_pos.z;
	float micro_grain = 0.94 + 0.12 * floor_noise(vec2(brush_axis * 4.5, (world_pos.x + world_pos.z) * 0.4));
	float tile_rough = clamp(gloss + (scuff * 0.18 + plate_wear * 0.08) * (1.0 - major_bevel * 0.5), gloss * 0.85, min(gloss + 0.26, 0.52));

	ALBEDO = base_color.rgb * tone * micro_grain * (1.0 - 0.6 * seam) * (1.0 - 0.5 * vent) + minor_color.rgb * (0.012 * major_bevel);
	METALLIC = mix(0.32, 0.55, 1.0 - scuff) * (1.0 - max(seam, vent));
	ROUGHNESS = mix(tile_rough, 1.0, max(seam, vent));
	SPECULAR = clamp(specular_amount * (0.85 + 0.3 * (1.0 - scuff)), 0.0, 1.0);
	EMISSION = minor_color.rgb * (minor_energy * minor_line + seam_energy * seam + inset_energy * inset + vent_energy * vent * 0.5 + plate_glow * tone * tone + major_bevel * 0.06)
		+ major_color.rgb * (major_energy * major_line);
	EMISSION *= arena_light;
}
