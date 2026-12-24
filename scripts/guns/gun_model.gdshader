shader_type spatial;
render_mode unshaded;
// See body_seen_through.gdshader.
stencil_mode write, 1;

// One plain colour. Sides are darker than tops, so the shapes can be told apart
// without any lights.

uniform vec3 color : source_color = vec3(0.5);
// Above 0 for the gun in your own hands: how much bigger it is drawn than the
// camera would. It then also stays in front of every wall.
instance uniform float close_up = 0.0;

const vec3 LIGHT_FROM = vec3(-0.35, 0.9, 0.25);

varying float light;

void vertex() {
	vec3 facing = normalize(mat3(MODEL_MATRIX) * NORMAL);
	light = 0.78 + 0.24 * dot(facing, normalize(LIGHT_FROM));
	POSITION = PROJECTION_MATRIX * (MODELVIEW_MATRIX * vec4(VERTEX, 1.0));
	if (close_up > 0.0) {
		POSITION.xy *= close_up;
		// The nearest depth is 1 and the furthest 0.
		POSITION.z = mix(POSITION.w, POSITION.z, 0.05);
	}
}

void fragment() {
	ALBEDO = color * light;
}
