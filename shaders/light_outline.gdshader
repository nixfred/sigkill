shader_type spatial;
// A light theme's outline (P2, W3's Latte zombie; upgraded in SHAD-06 + CRAFT-05): drawn as a mesh's
// material_overlay by scripts/themes/light_outline.gd on a zombie's every piece while a light theme shows.
// Includes daemon_glitch.gdshaderinc so vertex displacement matches the underlying daemon 1:1 during hit recoil,
// respawn, and SIGHUP glitching, honours INSTANCE_CUSTOM.z presence so broken/fading shards never draw ghost
// outlines, keeps zero-scale unposed parts collapsed, and extrudes along normal-dominant directions with smooth
// distance scaling so elongated limbs stay razor-sharp without skewing at both 4m and 35m.

render_mode unshaded, cull_front, shadows_disabled, world_vertex_coords;

#include "res://shaders/daemon_glitch.gdshaderinc"

// The rim's colour before the grade (set by light_outline.gd: a saturated red, the grade's way to the theme's red).
uniform vec4 ink : source_color = vec4(1.0, 0.05, 0.1, 1.0);
// The rim's angular thickness (0.004: about three pixels at 1080p), distance-compensated across combat ranges.
uniform float width = 0.004;
// Presence cell dissolve density matching daemon_armor.gdshader.
uniform float cells_per_m : hint_range(1.0, 100.0) = 28.0;
// True for MultiMesh daemons (honours INSTANCE_CUSTOM.z); set false when applying to plain MeshInstance3D viewmodels.
uniform bool check_presence = true;

varying vec4 part;
varying vec3 world_pos;

void vertex() {
	part = INSTANCE_CUSTOM;
	vec3 out_from = VERTEX - MODEL_MATRIX[3].xyz;
	float out_len = length(out_from);
	// Keep unposed/collapsed zero-scale parts collapsed to a point so no ghost specks appear.
	if (out_len > 0.0001) {
		float g;
		VERTEX += glitch_offset(VERTEX, part, INV_VIEW_MATRIX[0].xyz, g);
		float n_len = length(NORMAL);
		vec3 radial = out_from / out_len;
		// Normal-dominant extrusion avoids limb skew while a light radial blend keeps hard cube corners sealed.
		vec3 push_dir = n_len > 0.0001 ? normalize(mix(NORMAL / n_len, radial, 0.28)) : radial;
		float cam_dist = length(VERTEX - CAMERA_POSITION_WORLD);
		float push_m = width * clamp(cam_dist, 1.8, 36.0) * clamp(cam_dist * 0.12, 0.72, 1.65) / max(cam_dist * 0.12, 0.72);
		VERTEX += push_dir * push_m;
	}
	world_pos = VERTEX;
}

void fragment() {
	if (check_presence) {
		if (clamp(part.z, 0.0, 1.0) <= 0.001) {
			discard;
		}
		if (part.z < 0.999) {
			ivec3 cell = ivec3(floor(world_pos * cells_per_m));
			float roll = hash2(cell.x * 7 + cell.y * 131 + int(part.x * 997.0), cell.z * 3 + int(seed * 997.0));
			if (roll > part.z * 1.1) {
				discard;
			}
		}
	}
	ALBEDO = ink.rgb;
}
