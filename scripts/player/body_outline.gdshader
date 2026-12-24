shader_type spatial;
render_mode unshaded, cull_front, world_vertex_coords, shadows_disabled;

// A thin white line around a fighter, so they stand out from walls of their own
// colour. Drawn as a slightly bigger copy of which only the far side shows.

// Metres for each metre of distance, so the line is equally thin near and far.
const float WIDTH = 0.0024;

void vertex() {
	if (!IN_SHADOW_PASS) {
		VERTEX += normalize(NORMAL) * WIDTH * distance(VERTEX, CAMERA_POSITION_WORLD);
	}
}

void fragment() {
	ALBEDO = vec3(1.0);
}
