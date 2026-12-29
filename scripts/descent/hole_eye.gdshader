shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

// What looks up out of a hole. It is only a flat window deep down in there, but the eye lies still
// deeper, so whoever walks around the hole sees another part of it. See HoleEye.

#include "res://scripts/descent/great_eye.gdshaderinc"

uniform vec3 color : source_color = vec3(0.72, 0.9, 0.84);
// Where its middle is, how far it goes on to its sides, and where its upper lid is, as x and z.
uniform vec3 place = vec3(0.0, -5.0, 0.0);
uniform float reach = 4.0;
uniform vec2 up = vec2(0.0, -1.0);
// How far its lids are apart, from 0 to 1, where it looks, from -1 to 1, and how bright it is.
uniform float open = 1.0;
uniform vec2 looks = vec2(0.0);
uniform float power = 1.0;

// Close to the walls of the hole nothing is sharp any more.
const float SOFT = 0.14;

varying vec3 spot;

void vertex() {
	spot = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec3 ray = spot - CAMERA_POSITION_WORLD;
	vec2 from = (spot.xz + ray.xz * (place.y - spot.y) / min(ray.y, -0.01) - place.xz) / reach;
	vec2 edge = smoothstep(vec2(0.0), vec2(SOFT), 0.5 - abs(UV - 0.5));
	ALBEDO = color * power * edge.x * edge.y * great_eye(vec2(dot(from, vec2(-up.y, up.x)), dot(from, up)), looks, open).x;
}
