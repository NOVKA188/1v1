shader_type spatial;
render_mode unshaded, cull_front, world_vertex_coords, shadows_disabled;

// The same line as in body_outline.gdshader, around somebody who was cut in two.

const float WIDTH = 0.0024;

// As in cut_skin.gdshader.
instance uniform vec4 side : instance_index(4) = vec4(0.0, 1.0, 0.0, -1000.0);

varying float inside;

void vertex() {
	inside = dot((inverse(MODEL_MATRIX) * vec4(VERTEX, 1.0)).xyz, side.xyz) - side.w;
	if (!IN_SHADOW_PASS) {
		VERTEX += normalize(NORMAL) * WIDTH * distance(VERTEX, CAMERA_POSITION_WORLD);
	}
}

void fragment() {
	if (inside < 0.0) {
		discard;
	}
	ALBEDO = vec3(1.0);
}
