shader_type spatial;
render_mode unshaded;
// See body_seen_through.gdshader.
stencil_mode write, 1;

// One plain colour. Sides are darker than tops, so the shapes can be told apart
// without any lights.

#include "res://scripts/paint/paint.gdshaderinc"

uniform vec3 color : source_color = vec3(0.5);
// A blade may turn into two more colours on its way from the top of its sheet to the
// bottom.
uniform bool fades = false;
uniform vec3 halfway : source_color = vec3(0.5);
uniform vec3 at_the_end : source_color = vec3(0.5);
// Above 0 for the gun in your own hands: how much bigger it is drawn than the
// camera would. It then also stays in front of every wall.
instance uniform float close_up = 0.0;
// White, except where it is so dark that nobody could see the gun this well.
global uniform vec4 light_around : source_color;
// Light runs along a blade, and is that far down its sheet right now.
instance uniform float shine = -1.0;

const vec3 LIGHT_FROM = vec3(-0.35, 0.9, 0.25);

varying float light;

void vertex() {
	vec3 facing = normalize(mat3(MODEL_MATRIX) * NORMAL);
	light = 0.78 + 0.24 * dot(facing, normalize(LIGHT_FROM));
	paint_at = paint_place(VERTEX);
	paint_facing = NORMAL;
	POSITION = PROJECTION_MATRIX * (MODELVIEW_MATRIX * vec4(VERTEX, 1.0));
	if (close_up > 0.0) {
		POSITION.xy *= close_up;
		// The nearest depth is 1 and the furthest 0.
		POSITION.z = mix(POSITION.w, POSITION.z, 0.05);
	}
}

void fragment() {
	vec3 plain = color;
	if (fades) {
		plain = mix(mix(color, halfway, smoothstep(0.0, 0.5, UV.y)), at_the_end, smoothstep(0.45, 1.0, UV.y));
	}
	float lit = max(1.0 - abs(UV.y - shine) * 5.0, 0.0);
	ALBEDO = mix(painted(plain) * light, vec3(1.0), lit * lit) * light_around.rgb;
}
