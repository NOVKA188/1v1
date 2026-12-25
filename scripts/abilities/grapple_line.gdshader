shader_type spatial;
render_mode unshaded, world_vertex_coords, shadows_disabled;

// A thread that is about equally thin on the screen near and far away.

uniform vec3 color : source_color = vec3(1.0);

// Metres for each metre of distance.
const float WIDTH = 0.0013;

void vertex() {
	VERTEX += normalize(NORMAL) * WIDTH * distance(VERTEX, CAMERA_POSITION_WORLD);
}

void fragment() {
	ALBEDO = color;
}
