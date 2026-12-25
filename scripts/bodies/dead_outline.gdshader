shader_type spatial;
render_mode unshaded, cull_front, shadows_disabled, skip_vertex_transform;

// The same line as in body_outline.gdshader, around somebody who was killed.

#include "res://scripts/bodies/dead_body.gdshaderinc"

const float WIDTH = 0.0024;

varying vec3 spot;
varying vec3 was;
varying float width;
varying float high;

void vertex() {
	VERTEX = push_together(VERTEX);
	spot = VERTEX;
	was = place_then(VERTEX);
	vec3 world = melt((MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz, was);
	high = dot(world, ground.xyz) - ground.w;
	width = WIDTH * distance(world, CAMERA_POSITION_WORLD);
	world += normalize(MODEL_NORMAL_MATRIX * NORMAL) * width;
	VERTEX = (VIEW_MATRIX * vec4(world, 1.0)).xyz;
}

void fragment() {
	// It also goes around every hole.
	if (to_cut(measure(spot), was) < 0.0 || min(to_hole(was), to_fire(was)) < -width || high < -0.03) {
		discard;
	}
	ALBEDO = vec3(1.0);
}
